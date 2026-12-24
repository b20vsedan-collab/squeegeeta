use std::sync::OnceLock;

use windows::Win32::Graphics::Direct3D12::ID3D12Resource;
use windows::Win32::Graphics::Dxgi::Common::*;

use crate::host::HostList;

use super::super::distance::depth_view;
use super::super::energy::{
    ComputePass, Constants, OutputState, Prepared, ReadView, cached_pass, check_extent, groups,
    texture_desc, validate_slice,
};
use super::super::hit::Camera;
use super::{SURFACE, Targets, ray_views, view_words};

pub(crate) const BIAS_AT: u32 = 0x264;
const ROOT: &str = "RootConstants(num32BitConstants=18, b0), DescriptorTable(SRV(t0, numDescriptors=6), UAV(u0, numDescriptors=3))";
static PASS: OnceLock<Result<ComputePass, &'static str>> = OnceLock::new();

pub(crate) struct Inputs<'a> {
    pub surface: &'a ID3D12Resource,
    pub surface_depth: &'a ID3D12Resource,
    pub scene_depth: &'a ID3D12Resource,
    pub distance: &'a ID3D12Resource,
    pub owners: Option<&'a ID3D12Resource>,
    pub grid: [u32; 2],
    pub roughness_bias: Constants<'a, f32>,
}

fn pass() -> Result<&'static ComputePass, &'static str> {
    cached_pass(&PASS, ROOT, SURFACE, SOURCE)
}

pub(crate) fn prepare() -> Result<(), &'static str> {
    pass().map(|_| ())
}

/// Guide targets stay in their decode read state outside the dispatch.
pub(crate) fn record(
    list: &HostList,
    inputs: Inputs<'_>,
    targets: Targets<'_>,
    render: [u32; 2],
    camera: &Camera,
) -> Result<(), &'static str> {
    plan(inputs, targets, render, camera)?.record(list);
    Ok(())
}

pub(crate) fn plan<'a>(
    inputs: Inputs<'a>,
    targets: Targets<'a>,
    render: [u32; 2],
    camera: &Camera,
) -> Result<Prepared<'a, 6, 3, 18>, &'static str> {
    check_extent(render)?;
    let surface = texture_desc(inputs.surface, render)?;
    if !matches!(
        surface.Format,
        DXGI_FORMAT_R8G8B8A8_UNORM | DXGI_FORMAT_R8G8B8A8_TYPELESS
    ) {
        return Err("raw reflection water surface format is invalid");
    }
    let [distance, owners] = ray_views(inputs.distance, inputs.owners, render, inputs.grid)?;
    let (frame, bias_bits, gpu_bias) = match inputs.roughness_bias {
        Constants::Cpu(value) => (ReadView::Raw(None), value.to_bits(), 0),
        Constants::Gpu(slice) => {
            validate_slice(&slice, BIAS_AT + 4)?;
            (ReadView::Raw(Some(slice)), BIAS_AT, 1)
        }
    };
    let words = words(
        camera,
        render,
        inputs.grid,
        bias_bits,
        gpu_bias | (u32::from(inputs.owners.is_some()) << 1),
    );
    let reads = [
        ReadView::texture(inputs.surface, DXGI_FORMAT_R8G8B8A8_UNORM),
        depth_view(inputs.surface_depth, render)?,
        depth_view(inputs.scene_depth, render)?,
        distance,
        owners,
        frame,
    ];
    pass()?.plan(
        reads,
        targets.views(render)?,
        words,
        groups(render, 8),
        OutputState::Read,
    )
}

fn words(
    camera: &Camera,
    render: [u32; 2],
    grid: [u32; 2],
    bias_bits: u32,
    flags: u32,
) -> [u32; 18] {
    let mut words = [0; 18];
    words[..4].copy_from_slice(&[render[0], render[1], 0, bias_bits]);
    words[4..16].copy_from_slice(&view_words(camera));
    words[15] = flags;
    words[16..].copy_from_slice(&grid);
    words
}

const SOURCE: &str = r#"
cbuffer Constants : register(b0) {
    uint2 size;
    uint unused;
    uint rough_bias_bits;
    float3 right;
    float scale_x;
    float3 up;
    float scale_y;
    float3 back;
    uint flags;
    uint2 grid;
};
Texture2D<float4> water_in : register(t0);
Texture2D<float> water_depth_in : register(t1);
Texture2D<float> depth_in : register(t2);
Texture2D<float2> water_hit_in : register(t3);
Texture2D<uint> water_owner_in : register(t4);
ByteAddressBuffer frame_in : register(t5);
RWTexture2D<float4> specular_out : register(u0);
RWTexture2D<float4> normals_out : register(u1);
RWTexture2D<float> hit_out : register(u2);

bool water_surface(float4 water) {
    return any(water.rgb) && ((uint(round(saturate(water.a) * 255.0))) & 63u) != 0u;
}

bool water_traced(uint2 p) {
    if ((flags & 2u) == 0u) return true;
    uint word = water_owner_in[p];
    return word != 0xffffffffu && (word & 0x20000000u) == 0u;
}

[RootSignature(RS)]
[numthreads(8, 8, 1)]
void main(uint3 id : SV_DispatchThreadID) {
    if (any(id.xy >= size)) return;
    float4 water = water_in[id.xy];
    float water_depth = water_depth_in[id.xy];
    if (!water_surface(water) || !(water_depth > 0.0) || water_depth < depth_in[id.xy] * 0.999) return;

    uint3 b = uint3(round(saturate(water.rgb) * 255.0));
    float3 n = unpack_normal(b.x | (b.y << 8u) | (b.z << 16u), false);
    float bias = asfloat((flags & 1u) != 0u ? frame_in.Load(rough_bias_bits) : rough_bias_bits);
    bias = isfinite(bias) ? bias : 0.0;
    uint mask = uint(round(saturate(water.a) * 255.0)) & 63u;
    float roughness = saturate(float(mask) / 63.0 + bias);
    float2 ndc = (float2(id.xy) + 0.5) / float2(size) * float2(2.0, -2.0) + float2(-1.0, 1.0);
    float3 ray = normalize(ndc.x / scale_x * right + ndc.y / scale_y * up - back);
    float ndotv = saturate(dot(n, -ray));

    bool full = all(grid == size);
    int stride = full ? 1 : 2;
    int2 center = int2(id.xy / stride);
    float distance = water_hit_in[center].x;
    if (!water_traced(center) || !isfinite(distance) || distance == 0.0) {
        distance = 0.0;
        float best = 16.0;
        [loop]
        for (uint i = 0u; i < 24u; ++i) {
            if (i == 8u && distance != 0.0) break;
            int2 tap = center + neighbors[i];
            if (any(tap < 0) || any(tap >= int2(grid))) continue;
            if (!water_traced(tap)) continue;
            float d = water_hit_in[tap].x;
            if (!isfinite(d) || d == 0.0) continue;
            int2 at = int2(id.xy) + neighbors[i] * stride;
            if (any(at < 0) || any(at >= int2(size)) || !water_surface(water_in[at])) continue;
            float separation = dot(float2(neighbors[i]), float2(neighbors[i]));
            if (separation < best) {
                distance = d;
                best = separation;
            }
        }
    }
    specular_out[id.xy] = float4(env_brdf(0.02, roughness * roughness, ndotv), 1.0);
    normals_out[id.xy] = float4(n, roughness);
    hit_out[id.xy] = guide_distance(distance);
}
"#;

