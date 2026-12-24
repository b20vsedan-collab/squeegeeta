use std::sync::OnceLock;

use windows::Win32::Graphics::Direct3D12::{D3D12_SHADER_RESOURCE_VIEW_DESC, ID3D12Resource};
use windows::Win32::Graphics::Dxgi::Common::*;

use super::energy::{
    ComputePass, OutputState, PACKING, PackedTarget, Prepared, ReadView, WriteView, cached_pass,
    check_extent, check_texture, groups, packed_outputs, tint_flags, title_view,
};

#[derive(Clone, Copy)]
pub(crate) enum Layer {
    Water,
    Alpha,
}

pub(crate) struct Inputs<'a> {
    pub samples: &'a ID3D12Resource,
    pub sample_format: DXGI_FORMAT,
    pub sample_srv: Option<D3D12_SHADER_RESOURCE_VIEW_DESC>,
    pub owners: &'a ID3D12Resource,
    pub owner_srv: Option<D3D12_SHADER_RESOURCE_VIEW_DESC>,
}

const ROOT: &str = "RootConstants(num32BitConstants=4, b0), DescriptorTable(SRV(t0, numDescriptors=2), UAV(u0, numDescriptors=2))";
static PASS: OnceLock<Result<ComputePass, &'static str>> = OnceLock::new();

fn pass() -> Result<&'static ComputePass, &'static str> {
    cached_pass(&PASS, ROOT, PACKING, SOURCE)
}

pub(crate) fn prepare() -> Result<(), &'static str> {
    pass().map(|_| ())
}

/// Inputs must be compute-readable and both output bindings must be in unordered-access state.
pub(crate) fn plan<'a>(
    layer: Layer,
    inputs: Inputs<'a>,
    targets: [PackedTarget<'a>; 2],
    extent: [u32; 2],
    keep_mask: u16,
    tint: f32,
) -> Result<Prepared<'a, 2, 2, 4>, &'static str> {
    let (reads, writes, words) = bindings(layer, inputs, targets, extent, keep_mask, tint)?;
    pass()?.plan(reads, writes, words, groups(extent, 8), OutputState::Uav)
}

pub(crate) struct ColorPass<'a> {
    pub inputs: Inputs<'a>,
    pub targets: [PackedTarget<'a>; 2],
    pub extent: [u32; 2],
}

pub(crate) struct ColorPlan<'a> {
    pub opaque: super::energy::Plan<'a>,
    pub water: Option<Prepared<'a, 2, 2, 4>>,
    pub alpha: Option<Prepared<'a, 2, 2, 4>>,
}

/// Reserves the available color passes together, so they can record at their respective resolve sites.
pub(crate) fn plan_color<'a>(
    opaque_inputs: super::energy::Inputs<'a>,
    opaque_targets: [PackedTarget<'a>; 2],
    opaque_extent: [u32; 2],
    params: super::energy::Params<'a>,
    count_words: Option<u64>,
    water: Option<ColorPass<'a>>,
    alpha: Option<ColorPass<'a>>,
) -> Result<ColorPlan<'a>, &'static str> {
    let keep_mask = params.keep_mask;
    let tint = params.tint;
    let opaque = super::energy::plan(
        opaque_inputs,
        opaque_targets,
        opaque_extent,
        params,
        count_words,
    )?;
    let layer = |kind, pass: ColorPass<'a>| {
        plan(
            kind,
            pass.inputs,
            pass.targets,
            pass.extent,
            keep_mask,
            tint,
        )
    };
    let water = water.map(|pass| layer(Layer::Water, pass)).transpose()?;
    let alpha = alpha.map(|pass| layer(Layer::Alpha, pass)).transpose()?;
    Ok(ColorPlan {
        opaque,
        water,
        alpha,
    })
}

fn bindings<'a>(
    layer: Layer,
    inputs: Inputs<'a>,
    targets: [PackedTarget<'a>; 2],
    extent: [u32; 2],
    keep_mask: u16,
    tint: f32,
) -> Result<([ReadView<'a>; 2], [WriteView<'a>; 2], [u32; 4]), &'static str> {
    let tint = tint_flags(tint, 1)?;
    check_extent(extent)?;
    if !matches!(
        inputs.sample_format,
        DXGI_FORMAT_R11G11B10_FLOAT
            | DXGI_FORMAT_R16G16B16A16_FLOAT
            | DXGI_FORMAT_R32G32B32A32_FLOAT
    ) {
        return Err("raw reflection layer sample format is invalid");
    }
    if inputs.sample_srv.is_none() {
        check_texture(inputs.samples, extent, inputs.sample_format)?;
    }
    let sample_srv = inputs.sample_srv.map(|mut view| {
        view.Format = inputs.sample_format;
        view
    });
    check_texture(inputs.owners, extent, DXGI_FORMAT_R32_UINT)?;
    let owner_srv = inputs.owner_srv.map(|mut view| {
        view.Format = DXGI_FORMAT_R32_UINT;
        view
    });
    let shift = match layer {
        Layer::Water => 8,
        Layer::Alpha => 4,
    };
    let flags = u32::from(matches!(layer, Layer::Water))
        | tint
        | (u32::from(targets[0].resource != targets[1].resource) << 2);
    let reads = [
        title_view(inputs.samples, extent, sample_srv)?,
        if owner_srv.is_some() {
            title_view(inputs.owners, extent, owner_srv)?
        } else {
            ReadView::texture(inputs.owners, DXGI_FORMAT_R32_UINT)
        },
    ];
    let writes = packed_outputs(targets, extent)?;
    Ok((
        reads,
        writes,
        [
            extent[0],
            extent[1],
            u32::from((keep_mask >> shift) & 7),
            flags,
        ],
    ))
}

const SOURCE: &str = r#"
cbuffer Set : register(b0) {
    uint2 extent;
    uint count;
    uint flags;
};
Texture2D<float4> samples : register(t0);
Texture2D<uint> owners : register(t1);
RWTexture2D<uint> lit : register(u0);
RWTexture2D<uint> second_lit : register(u1);

[RootSignature(RS)]
[numthreads(8, 8, 1)]
void main(uint3 id : SV_DispatchThreadID) {
    if (any(id.xy >= extent)) return;

    uint word = owners[id.xy];
    bool filled = (word & (1u << 29u)) != 0u;
    if (word == 0xffffffffu || (filled && count == 0u && (flags & 1u) != 0u)) return;

    float3 color = samples[id.xy].rgb;
    // Only infinities and NaN are dropped: a daytime sky is brighter than 48 and has to stay lit.
    if (!all(color > -65000.0 && color <= 65504.0)) color = 0.0;
    float scale = 1.0;
    if ((word & (1u << 31u)) != 0u) {
        uint tag = (word >> 24u) & 3u;
        if (filled && count != 0u && count != 4u) {
            scale = 0.0;
        } else if (count == 7u) {
            scale = 4.0 / float(tag + 1u);
        } else if (count >= 5u) {
            scale = exp2(float(4u - tag));
        } else if (count != 0u) {
            scale = 4.0 / float(count);
        }
    }
    color *= scale;
    float peak = max(color.r, max(color.g, color.b));
    if (scale > 1.0 && peak > 24.0) color *= 24.0 / peak;
    color.r = (flags & 2u) != 0u ? color.r * tint_scale(flags) : color.r;

    uint packed = pack_title_rgb9e5(color);
    lit[id.xy] = packed;
    if ((flags & 4u) != 0u) second_lit[id.xy] = packed;
}
"#;

