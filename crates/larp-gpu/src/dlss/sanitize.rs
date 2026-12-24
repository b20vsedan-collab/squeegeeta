//! Clean copies of the colour and the motion vectors DLSS reads (from Tequila,
//! 0.4.3 to c877cad). A NaN or an infinity in either is spread by DLSS over its
//! block and kept in its history: it shows as small black squares that fade
//! over a few frames (near the sun, on car paint, on glass). The title's own
//! textures are never written: a pooled float texture of the same format gets
//! every texel of the render area, with each non-finite component replaced by 0
//! (and, for the colour, each negative one by 0), and DLSS reads that copy.
//!
//! A colour with a non-finite component takes the mean of the finite ones
//! around it instead: black, in the brightest place of the picture, is a dark
//! dot that DLSS keeps. `LARP_DLSS_SANITIZE_FILL=0` puts the black back. A
//! motion vector has no such mean and stays 0.
//!
//! Only float formats are copied; a unorm input cannot hold a NaN and is passed
//! through. `LARP_DLSS_SANITIZE=0` binds the title's textures as before, with
//! nothing recorded, made or looked up.
//!
//! The copies are ours alone and move by legacy transitions, as frame
//! generation's own textures do (`crate::dlssfg`).

use std::ffi::c_void;
use std::sync::atomic::{AtomicUsize, Ordering::Relaxed};
use std::sync::{Mutex, OnceLock};

use windows::Win32::Graphics::Direct3D12::*;
use windows::Win32::Graphics::Dxgi::Common::*;
use windows::core::{Interface, s};

const GROUP: u32 = 8;
/// Copies per kind: more than the frames that can be in flight, so that no
/// frame cleans into a copy DLSS still reads on another queue.
const RING: usize = 4;
const HEAPS: usize = 16;
/// Colour SRV + UAV, then motion vectors SRV + UAV.
const VIEWS: u32 = 4;
/// Views a pass's table spans.
const PASS_VIEWS: usize = 2;
const REST: D3D12_RESOURCE_STATES = D3D12_RESOURCE_STATE_NON_PIXEL_SHADER_RESOURCE;
const NON_NEGATIVE: u32 = 1;
/// A broken colour takes the mean of those around it ([`fill`]).
const FILL: u32 = 2;

const ROOT: &str = "RootConstants(num32BitConstants=3, b0), DescriptorTable(SRV(t0, numDescriptors=1), UAV(u0, numDescriptors=1))";

const SOURCE: &str = r#"
cbuffer Constants : register(b0)
{
    uint width;
    uint height;
    uint flags;
};
Texture2D<float4> source_in : register(t0);
RWTexture2D<float4> clean_out : register(u0);

[RootSignature(LARP_SANITIZE_ROOT)]
[numthreads(8, 8, 1)]
void larp_dlss_sanitize(uint3 id : SV_DispatchThreadID)
{
    if (id.x >= width || id.y >= height)
        return;
    float4 v = larp_texel(source_in, int2(id.xy), int2(width, height), (flags & 2u) != 0u);
    clean_out[id.xy] = larp_clean(v, (flags & 1u) != 0u);
}
"#;

/// The cleaning of one texel.
const CLEAN_HLSL: &str = r#"
float clean(float v, bool non_negative)
{
    if (!isfinite(v))
        return 0.0;
    return non_negative ? max(v, 0.0) : v;
}
float4 larp_clean(float4 v, bool non_negative)
{
    return float4(clean(v.x, non_negative), clean(v.y, non_negative),
                  clean(v.z, non_negative), clean(v.w, non_negative));
}

// What stands in for the broken colour at `at`: the mean of the finite ones
// around it, one texel away, else two, else four; 0 where all of them are
// broken. The brightest of three or more is left out, so a lone spark beside it
// is not made wider; it never goes into the sum, where it would round the
// colours of a dark place away. `size` texels of `from` are in use.
float3 larp_around(Texture2D<float4> from, int2 at, int2 size)
{
    float4 sum = 0.0;
    [loop] for (int reach = 1; reach <= 4 && sum.w == 0.0; reach *= 2)
    {
        float3 top = 0.0;
        [loop] for (uint i = 0; i < 9; i++)
        {
            int2 beside = at + reach * (int2(i % 3, i / 3) - 1);
            if (all(beside >= 0) && all(beside < size))
            {
                float3 v = from.Load(int3(beside, 0)).rgb;
                if (all(isfinite(v)))
                {
                    v = max(v, 0.0);
                    bool brighter = dot(v, 1.0) > dot(top, 1.0);
                    sum += float4(brighter ? top : v, 1.0);
                    top = brighter ? v : top;
                }
            }
        }
        sum += sum.w > 2.0 ? float4(0.0, 0.0, 0.0, -1.0) : float4(top, 0.0);
    }
    return sum.rgb / max(sum.w, 1.0);
}

// The texel at `at`; with `fill`, a broken colour takes those around it.
float4 larp_texel(Texture2D<float4> from, int2 at, int2 size, bool fill)
{
    float4 v = from.Load(int3(at, 0));
    [branch] if (fill && !all(isfinite(v.rgb)))
        v.rgb = larp_around(from, at, size);
    return v;
}
"#;

/// What is cleaned: the colour (no negatives) or the motion vectors (signed).
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
enum Kind {
    Color,
    Vectors,
}

fn by_default(name: &str) -> bool {
    !std::env::var(name).is_ok_and(|v| matches!(v.trim().to_ascii_lowercase().as_str(), "0" | "off" | "false" | "no"))
}

/// Whether the copies are made (`LARP_DLSS_SANITIZE`, default on).
fn enabled() -> bool {
    static ON: OnceLock<bool> = OnceLock::new();
    *ON.get_or_init(|| {
        let on = by_default("LARP_DLSS_SANITIZE");
        tracing::info!(on, "DLSS: broken colour and motion vector texels are cleaned before DLSS (LARP_DLSS_SANITIZE)");
        on
    })
}

/// Whether a broken colour takes the mean of those around it, and not black
/// (`LARP_DLSS_SANITIZE_FILL`, default on).
fn fill() -> bool {
    static ON: OnceLock<bool> = OnceLock::new();
    *ON.get_or_init(|| by_default("LARP_DLSS_SANITIZE_FILL"))
}

/// The pass's flags for an input of `kind`.
fn flags(kind: Kind, fill: bool) -> u32 {
    match kind {
        Kind::Color => NON_NEGATIVE | if fill { FILL } else { 0 },
        Kind::Vectors => 0,
    }
}

fn source() -> String {
    format!("#define LARP_SANITIZE_ROOT \"{ROOT}\"\n{CLEAN_HLSL}{SOURCE}")
}

struct Pass {
    root: ID3D12RootSignature,
    pso: ID3D12PipelineState,
}
// SAFETY: D3D12 objects are free-threaded.
unsafe impl Send for Pass {}
// SAFETY: as above.
unsafe impl Sync for Pass {}

static MADE: OnceLock<Option<Pass>> = OnceLock::new();

fn make_for_device(device: &ID3D12Device) -> Option<Pass> {
    let code = match crate::host::compile(&source(), s!("larp_dlss_sanitize"), s!("cs_5_1")) {
        Ok(code) => code,
        Err(e) => {
            tracing::warn!(error = %e, "DLSS: input cleaning shader did not compile; inputs are bound as they are");
            return None;
        }
    };
    make_pass(device, &code)
}

fn make_pass(device: &ID3D12Device, code: &[u8]) -> Option<Pass> {
    // SAFETY: bytecode contains its root signature.
    let made = unsafe {
        device.CreateRootSignature::<ID3D12RootSignature>(0, code).and_then(|root| {
            let desc = D3D12_COMPUTE_PIPELINE_STATE_DESC {
                pRootSignature: std::mem::transmute_copy(&root),
                CS: D3D12_SHADER_BYTECODE { pShaderBytecode: code.as_ptr().cast(), BytecodeLength: code.len() },
                ..Default::default()
            };
            let pso = device.CreateComputePipelineState::<ID3D12PipelineState>(&desc)?;
            Ok(Pass { root, pso })
        })
    };
    match made {
        Ok(pass) => Some(pass),
        Err(e) => {
            tracing::warn!(error = %e, "DLSS: input processing PSO was not made");
            None
        }
    }
}

fn pass(device: &ID3D12Device) -> Option<&'static Pass> {
    MADE.get_or_init(|| make_for_device(device)).as_ref()
}

/// The float view format of a texture that can hold a NaN, or `None`.
fn float_format(format: DXGI_FORMAT) -> Option<DXGI_FORMAT> {
    Some(match format {
        DXGI_FORMAT_R11G11B10_FLOAT => DXGI_FORMAT_R11G11B10_FLOAT,
        DXGI_FORMAT_R16G16B16A16_TYPELESS | DXGI_FORMAT_R16G16B16A16_FLOAT => DXGI_FORMAT_R16G16B16A16_FLOAT,
        DXGI_FORMAT_R32G32B32A32_TYPELESS | DXGI_FORMAT_R32G32B32A32_FLOAT => DXGI_FORMAT_R32G32B32A32_FLOAT,
        DXGI_FORMAT_R16G16_TYPELESS | DXGI_FORMAT_R16G16_FLOAT => DXGI_FORMAT_R16G16_FLOAT,
        DXGI_FORMAT_R32G32_TYPELESS | DXGI_FORMAT_R32G32_FLOAT => DXGI_FORMAT_R32G32_FLOAT,
        DXGI_FORMAT_R16_TYPELESS | DXGI_FORMAT_R16_FLOAT => DXGI_FORMAT_R16_FLOAT,
        DXGI_FORMAT_R32_TYPELESS | DXGI_FORMAT_R32_FLOAT => DXGI_FORMAT_R32_FLOAT,
        _ => return None,
    })
}

#[derive(Clone, Copy, PartialEq, Eq)]
struct Key {
    kind: Kind,
    format: DXGI_FORMAT,
    size: [u32; 2],
}

struct Slot {
    key: Key,
    next: usize,
    textures: Vec<ID3D12Resource>,
}
// SAFETY: D3D12 resources are free-threaded.
unsafe impl Send for Slot {}

static POOL: Mutex<Vec<Slot>> = Mutex::new(Vec::new());
struct Heaps(Vec<ID3D12DescriptorHeap>);
// SAFETY: D3D12 descriptor heaps are free-threaded; slots are handed out round-robin.
unsafe impl Send for Heaps {}
static HEAP_LIST: Mutex<Heaps> = Mutex::new(Heaps(Vec::new()));
static NEXT_HEAP: AtomicUsize = AtomicUsize::new(0);

/// Retires the pooled copies through the host fence (the upscaler context went).
pub(super) fn clear() {
    let old = std::mem::take(&mut *POOL.lock().unwrap_or_else(|e| e.into_inner()));
    if !old.is_empty() {
        crate::host::retire(old);
    }
}

fn make_texture(device: &ID3D12Device, size: [u32; 2], format: DXGI_FORMAT) -> Option<ID3D12Resource> {
    let desc = D3D12_RESOURCE_DESC {
        Dimension: D3D12_RESOURCE_DIMENSION_TEXTURE2D,
        Width: u64::from(size[0]),
        Height: size[1],
        DepthOrArraySize: 1,
        MipLevels: 1,
        Format: format,
        SampleDesc: DXGI_SAMPLE_DESC { Count: 1, Quality: 0 },
        Flags: D3D12_RESOURCE_FLAG_ALLOW_UNORDERED_ACCESS,
        ..Default::default()
    };
    let heap = D3D12_HEAP_PROPERTIES { Type: D3D12_HEAP_TYPE_DEFAULT, ..Default::default() };
    let mut made: Option<ID3D12Resource> = None;
    let _zone = larp_tracy::zone!("driver: sanitize texture made");
    // SAFETY: plain committed resource creation in REST.
    unsafe { device.CreateCommittedResource(&heap, D3D12_HEAP_FLAG_NONE, &desc, REST, None, &mut made) }.ok()?;
    let made = made?;
    crate::hostmem::committed(crate::hostmem::Pool::Sharpen, &heap, &made);
    // Rewritten every frame before DLSS reads it: no reason to outrank the
    // title's own geometry and textures when Windows trims a full card.
    crate::residency::set_resource(device, &made, crate::residency::Priority::Elevated);
    Some(made)
}

fn pixels(size: [u32; 2]) -> u64 {
    u64::from(size[0]) * u64::from(size[1])
}

/// Whether copies of size `have` can stand for an input of size `source`:
/// they hold all of it (DLSS reads the render area from the top left) and are
/// at most twice its texels, so a smaller input reuses them instead of making
/// textures mid-frame, and a much smaller one does not hold the larger VRAM.
fn reusable(have: [u32; 2], source: [u32; 2]) -> bool {
    have[0] >= source[0] && have[1] >= source[1] && pixels(have) <= 2 * pixels(source)
}

fn acquire_output(device: &ID3D12Device, key: Key) -> Option<ID3D12Resource> {
    let mut pool = POOL.lock().unwrap_or_else(|e| e.into_inner());
    if let Some(slot) = pool
        .iter_mut()
        .find(|s| s.key.kind == key.kind && s.key.format == key.format && reusable(s.key.size, key.size))
    {
        let tex = slot.textures[slot.next % slot.textures.len()].clone();
        slot.next = slot.next.wrapping_add(1);
        return Some(tex);
    }
    // A new size or format for this kind: retire the old copies of the kind.
    let (old, kept): (Vec<Slot>, Vec<Slot>) = std::mem::take(&mut *pool).into_iter().partition(|s| s.key.kind == key.kind);
    *pool = kept;
    if !old.is_empty() {
        crate::host::retire(old);
    }
    let textures = (0..RING).map(|_| make_texture(device, key.size, key.format)).collect::<Option<Vec<_>>>()?;
    let first = textures[0].clone();
    pool.push(Slot { key, next: 1, textures });
    Some(first)
}

fn acquire_heap(device: &ID3D12Device) -> Option<ID3D12DescriptorHeap> {
    let mut heaps = HEAP_LIST.lock().unwrap_or_else(|e| e.into_inner());
    while heaps.0.len() < HEAPS {
        // SAFETY: plain shader-visible CBV/SRV/UAV descriptor heap creation.
        let made = unsafe {
            device.CreateDescriptorHeap::<ID3D12DescriptorHeap>(&D3D12_DESCRIPTOR_HEAP_DESC {
                Type: D3D12_DESCRIPTOR_HEAP_TYPE_CBV_SRV_UAV,
                NumDescriptors: VIEWS,
                Flags: D3D12_DESCRIPTOR_HEAP_FLAG_SHADER_VISIBLE,
                NodeMask: 0,
            })
        }
        .ok()?;
        heaps.0.push(made);
    }
    Some(heaps.0[NEXT_HEAP.fetch_add(1, Relaxed) % HEAPS].clone())
}

/// The area cleaned: the render size, inside the source texture.
fn area(render: [u32; 2], source: [u32; 2]) -> [u32; 2] {
    [render[0].min(source[0]), render[1].min(source[1])]
}

/// One input to clean: the title's texture, its pooled copy and the view
/// format and area of the pass.
struct Job {
    source: ID3D12Resource,
    out: ID3D12Resource,
    format: DXGI_FORMAT,
    words: [u32; 3],
}

/// One dispatch's copies: the colour's, then the motion vectors'; `None`
/// where that input is bound as it is.
struct Pair([Option<Job>; 2]);

impl Pair {
    /// What DLSS binds in place of the colour and the motion vectors.
    fn copies(&self) -> (Option<*mut c_void>, Option<*mut c_void>) {
        let [color, vectors] = &self.0;
        let raw = |job: &Option<Job>| job.as_ref().map(|job| job.out.as_raw());
        (raw(color), raw(vectors))
    }

    /// The copies from their resting state to unordered access, or back.
    fn barriers(&self, back: bool) -> impl Iterator<Item = D3D12_RESOURCE_BARRIER> {
        let ua = D3D12_RESOURCE_STATE_UNORDERED_ACCESS;
        let (from, to) = if back { (ua, REST) } else { (REST, ua) };
        self.0.iter().flatten().map(move |job| crate::host::transition(&job.out, from, to))
    }

    /// `list` holds the copies until it has run.
    fn kept_on(&self, list: &crate::host::HostList) {
        for job in self.0.iter().flatten() {
            list.keep(&job.out);
        }
    }
}

/// The copy for `input`, or `None` (bind `input` as it is) for a format with
/// no NaN, or on any failure.
fn plan(
    device: &ID3D12Device,
    input: *mut c_void,
    kind: Kind,
    render: [u32; 2],
) -> Option<Job> {
    if input.is_null() || render[0] == 0 || render[1] == 0 {
        return None;
    }
    // SAFETY: a live host resource the caller named; borrowed, not released.
    let source = unsafe { ID3D12Resource::from_raw_borrowed(&input) }?.clone();
    // SAFETY: a live D3D12 resource.
    let desc = unsafe { source.GetDesc() };
    if desc.Dimension != D3D12_RESOURCE_DIMENSION_TEXTURE2D
        || desc.SampleDesc.Count != 1
        || desc.Width == 0
        || desc.Width > u64::from(u32::MAX)
        || desc.Height == 0
        || (desc.Flags & D3D12_RESOURCE_FLAG_DENY_SHADER_RESOURCE) != D3D12_RESOURCE_FLAG_NONE
    {
        return None;
    }
    let format = float_format(desc.Format)?;
    let size = [desc.Width as u32, desc.Height];
    let out = acquire_output(device, Key { kind, format, size })?;
    let [width, height] = area(render, size);
    let words = [width, height, flags(kind, fill())];
    Some(Job { source, out, format, words })
}

/// The copies of the colour and the motion vectors for a dispatch on `list`,
/// nothing recorded yet; `None` when neither is copied.
fn plan_pair(
    color: *mut c_void,
    color_render: [u32; 2],
    vectors: *mut c_void,
    vector_render: [u32; 2],
) -> Option<Pair> {
    // `LARP_DLSS_SANITIZE=0`: one cached load, nothing else.
    if !enabled() || (color.is_null() && vectors.is_null()) {
        return None;
    }
    let device = &crate::host::host()?.device;
    pass(device)?;
    let jobs = [
        plan(device, color, Kind::Color, color_render),
        plan(device, vectors, Kind::Vectors, vector_render),
    ];
    jobs.iter().any(Option::is_some).then_some(Pair(jobs))
}

/// Records the cleaning of the colour and the motion vectors (each in
/// `NON_PIXEL_SHADER_RESOURCE`) into pooled copies left in
/// `NON_PIXEL_SHADER_RESOURCE`, in one pass over both, and returns the copies;
/// `None` for one means bind that input as it is (a format with no NaN, or
/// any failure). `color_render` and `vector_render` are the areas DLSS reads.
pub(super) fn record_pair(
    list: &crate::host::HostList,
    state: &mut crate::draw::State,
    color: *mut c_void,
    color_render: [u32; 2],
    vectors: *mut c_void,
    vector_render: [u32; 2],
) -> (Option<*mut c_void>, Option<*mut c_void>) {
    match plan_pair(color, color_render, vectors, vector_render) {
        Some(pair) if record(list, state, &pair) => pair.copies(),
        _ => (None, None),
    }
}

/// Records the pass that writes `pair`'s copies; `false` (nothing recorded) on a failure.
fn record(list: &crate::host::HostList, state: &mut crate::draw::State, pair: &Pair) -> bool {
    let Some(host) = crate::host::host() else { return false };
    let device = &host.device;
    let Some(pass) = pass(device) else { return false };
    let Some(heap) = acquire_heap(device) else { return false };
    let jobs = &pair.0;
    crate::cardzones::own(list, "layer: DLSS input cleaning");
    // SAFETY: an open host list; each source is in NON_PIXEL_SHADER_RESOURCE
    // (the caller declared that use and the barriers are flushed); each copy
    // rests in REST. The two passes write different copies, so no UAV barrier
    // stands between them.
    unsafe {
        let step = device.GetDescriptorHandleIncrementSize(D3D12_DESCRIPTOR_HEAP_TYPE_CBV_SRV_UAV) as usize;
        let cpu = heap.GetCPUDescriptorHandleForHeapStart();
        let gpu = heap.GetGPUDescriptorHandleForHeapStart();
        let at = |i: usize| D3D12_CPU_DESCRIPTOR_HANDLE { ptr: cpu.ptr + i * step };
        for (i, job) in jobs.iter().enumerate() {
            let Some(job) = job else { continue };
            let srv = D3D12_SHADER_RESOURCE_VIEW_DESC {
                Format: job.format,
                ViewDimension: D3D12_SRV_DIMENSION_TEXTURE2D,
                Shader4ComponentMapping: D3D12_DEFAULT_SHADER_4_COMPONENT_MAPPING,
                Anonymous: D3D12_SHADER_RESOURCE_VIEW_DESC_0 {
                    Texture2D: D3D12_TEX2D_SRV { MipLevels: 1, ..Default::default() },
                },
            };
            device.CreateShaderResourceView(Some(&job.source), Some(&srv), at(i * PASS_VIEWS));
            let uav = D3D12_UNORDERED_ACCESS_VIEW_DESC {
                Format: job.format,
                ViewDimension: D3D12_UAV_DIMENSION_TEXTURE2D,
                Anonymous: D3D12_UNORDERED_ACCESS_VIEW_DESC_0 { Texture2D: D3D12_TEX2D_UAV { MipSlice: 0, PlaneSlice: 0 } },
            };
            device.CreateUnorderedAccessView(Some(&job.out), None::<&ID3D12Resource>, Some(&uav), at(i * PASS_VIEWS + 1));
        }

        let raw_list = &list.list;
        raw_list.ResourceBarrier(&pair.barriers(false).collect::<Vec<_>>());
        raw_list.SetDescriptorHeaps(&[Some(heap.clone())]);
        raw_list.SetComputeRootSignature(&pass.root);
        raw_list.SetPipelineState(&pass.pso);
        for (i, job) in jobs.iter().enumerate() {
            let Some(job) = job else { continue };
            let words = job.words;
            raw_list.SetComputeRoot32BitConstants(0, words.len() as u32, words.as_ptr().cast(), 0);
            let table = D3D12_GPU_DESCRIPTOR_HANDLE { ptr: gpu.ptr + (i * PASS_VIEWS * step) as u64 };
            raw_list.SetComputeRootDescriptorTable(1, table);
            raw_list.Dispatch(words[0].div_ceil(GROUP), words[1].div_ceil(GROUP), 1);
        }
        raw_list.ResourceBarrier(&pair.barriers(true).collect::<Vec<_>>());
    }
    state.after_foreign(list);
    list.keep(&heap);
    pair.kept_on(list);
    true
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn the_shader_compiles() {
        if let Err(e) = crate::host::compile(&source(), s!("larp_dlss_sanitize"), s!("cs_5_1")) {
            panic!("sanitize compile failed: {e}");
        }
    }

    #[test]
    fn only_float_formats_are_copied() {
        assert_eq!(float_format(DXGI_FORMAT_R11G11B10_FLOAT), Some(DXGI_FORMAT_R11G11B10_FLOAT));
        assert_eq!(float_format(DXGI_FORMAT_R16G16B16A16_TYPELESS), Some(DXGI_FORMAT_R16G16B16A16_FLOAT));
        assert_eq!(float_format(DXGI_FORMAT_R16G16_FLOAT), Some(DXGI_FORMAT_R16G16_FLOAT));
        assert_eq!(float_format(DXGI_FORMAT_R8G8B8A8_UNORM), None);
    }

    #[test]
    fn a_smaller_input_reuses_copies_but_not_far_larger_ones() {
        assert!(reusable([3840, 2160], [3840, 2160]));
        assert!(reusable([3840, 2160], [3440, 1440]));
        assert!(!reusable([2560, 1440], [3840, 2160]));
        assert!(!reusable([3840, 2160], [1280, 720]));
        assert_eq!(area([1280, 720], [1920, 1080]), [1280, 720]);
        assert_eq!(area([1920, 1080], [1280, 720]), [1280, 720]);
    }

    #[test]
    fn only_the_colour_loses_its_negatives_and_is_filled() {
        assert_eq!(flags(Kind::Color, true), NON_NEGATIVE | FILL);
        assert_eq!(flags(Kind::Color, false), NON_NEGATIVE);
        assert_eq!(flags(Kind::Vectors, true), 0);
    }
}
