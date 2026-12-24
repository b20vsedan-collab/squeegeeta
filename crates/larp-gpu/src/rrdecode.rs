//! The decode of DLSS Ray Reconstruction's guides that `crate::rr`'s conversion pass (`rr/convert.rs`)
//! records on the evaluation's list: the shared HLSL, and its math again in Rust (test only) to check it.
//! Keep the two alike.
//!
//! - **Hit distance** (`DLSSD.SpecularHitDistance`, R16F, render size): written every frame
//!   (`P1-RR1`), never left as last frame's or unwritten. Rough surfaces (roughness [`ROUGH_CUTOFF`] and
//!   up), the sky and every texel without a snapshot hold a steady [`SKY_HIT`] metres, so wide stochastic
//!   rays shimmer no history away. Glossy ones take a 5x5 harmonic mean of `abs(hit)` of the active
//!   [`crate::rrhit`] snapshot around them, the centre weighted 3, neighbours on another depth left out (a
//!   linear-depth step over [`DEPTH_EDGE`] of the centre's, at least [`DEPTH_EDGE_MIN`] m), faded in from
//!   [`ROUGH_CUTOFF`] to [`FADE_START`]. The snapshot is the active region only (a half-resolution GI-High
//!   guide is not stretched from a quarter frame), mapped by `uv` so half- and full-resolution guides line
//!   up with the render in all four quadrants.
//! - **Sanitization**: albedo, normals and specular albedo with a NaN, an infinity or a negative value
//!   are taken as zero (albedo, specular) or as a rough surface facing the camera (normals) before NGX sees
//!   them: one bad texel no longer seeds a pink/white blob in RR's history.
//!
//! Ported from larp-more-better v0.6.3 (GPL-3.0-or-later, `crates/larp-gpu/src/rrdecode.rs`), its hit
//! distance fill after rickestrickster/larp's (GPL-3.0-or-later).

use windows::Win32::Graphics::Dxgi::Common::*;

/// Roughness from which a surface's hit distance is the steady [`SKY_HIT`].
pub(crate) const ROUGH_CUTOFF: f32 = 0.48;
/// Roughness below which a glossy surface takes its filtered hit distance whole.
pub(crate) const FADE_START: f32 = 0.36;
/// The hit distance of the sky, of rough surfaces and of texels without a guide, in metres.
pub(crate) const SKY_HIT: f32 = 64.0;
/// The shortest hit distance a tap counts as, in metres.
pub(crate) const MIN_HIT: f32 = 0.12;
/// A neighbour whose linear depth is off the centre's by more than this share is left out.
pub(crate) const DEPTH_EDGE: f32 = 0.04;
/// ... or by more than this many metres, where that is more.
pub(crate) const DEPTH_EDGE_MIN: f32 = 0.08;

/// Constant flags of the conversion pass (`flags`): a hit distance snapshot is bound.
pub(crate) const FLAG_HIT: u32 = 1 << 0;
/// The colour is bound (the reactive mask is made).
pub(crate) const FLAG_REACTIVE: u32 = 1 << 1;
/// The depth is bound (the hit filter stops at depth edges).
pub(crate) const FLAG_DEPTH: u32 = 1 << 2;
/// The depth is inverted (1 near).
pub(crate) const FLAG_DEPTH_INVERTED: u32 = 1 << 3;

/// The HLSL the conversion pass includes: sanitizers and the hit distance filter. Resources are
/// passed in (fxc inlines them), constants as plain values.
pub(crate) const HLSL: &str = r#"
float larp_valid(float value, float fallback)
{
    return isfinite(value) && value >= 0.0 ? value : fallback;
}

float3 larp_valid3(float3 v)
{
    return float3(larp_valid(v.x, 0.0), larp_valid(v.y, 0.0), larp_valid(v.z, 0.0));
}

float larp_linear_depth(float d, bool inverted, float near_plane, float far_plane)
{
    float rz = inverted ? d : 1.0 - d;
    if (!(rz > 1e-6) || !isfinite(rz))
        return 0.0;
    return (near_plane * far_plane) / (near_plane + rz * (far_plane - near_plane));
}

// The hit distance at `id` of a `size` scene of roughness `rough` (see `crate::rrdecode`).
float larp_hit_distance(Texture2D<float> hit_tex, Texture2D<float> depth_tex, uint2 id, uint2 size, uint2 hit_size,
    float rough, bool has_hit, bool has_depth, bool inverted, float near_plane, float far_plane)
{
    float hit = LARP_SKY_HIT;
    if (!has_hit || !(rough < LARP_ROUGH_CUTOFF) || hit_size.x == 0u || hit_size.y == 0u)
        return hit;
    int2 hit_max = int2(int(hit_size.x) - 1, int(hit_size.y) - 1);
    int2 full_max = int2(int(size.x) - 1, int(size.y) - 1);
    float2 uv = (float2(id) + 0.5) / float2(size);
    int2 hc = clamp(int2(floor(uv * float2(hit_size))), int2(0, 0), hit_max);
    float zc = has_depth ? larp_linear_depth(depth_tex[id], inverted, near_plane, far_plane) : 0.0;
    float eps = zc > 0.0 ? max(zc * LARP_DEPTH_EDGE, LARP_DEPTH_EDGE_MIN) : 1e9;
    float inv_sum = 0.0;
    float w_sum = 0.0;
    [unroll] for (int dy = -2; dy <= 2; ++dy)
    {
        [unroll] for (int dx = -2; dx <= 2; ++dx)
        {
            int2 q = clamp(hc + int2(dx, dy), int2(0, 0), hit_max);
            float raw = hit_tex.Load(int3(q, 0));
            float d = abs(raw);
            if (!isfinite(raw) || d <= 0.001)
                continue;
            float w = (dx == 0 && dy == 0) ? 3.0 : 1.0 / (1.0 + 0.5 * float(dx * dx + dy * dy));
            if (has_depth && zc > 0.0 && (dx != 0 || dy != 0))
            {
                int2 dq = clamp(int2(((2u * uint2(q) + 1u) * size - 1u) / (2u * hit_size)), int2(0, 0), full_max);
                float zq = larp_linear_depth(depth_tex.Load(int3(dq, 0)), inverted, near_plane, far_plane);
                if (zq <= 0.0 || abs(zq - zc) > eps)
                    continue;
            }
            inv_sum += w / clamp(d, LARP_MIN_HIT, LARP_SKY_HIT);
            w_sum += w;
        }
    }
    if (inv_sum > 0.0)
        hit = lerp(LARP_SKY_HIT, clamp(w_sum / inv_sum, LARP_MIN_HIT, LARP_SKY_HIT),
            saturate((LARP_ROUGH_CUTOFF - rough) / (LARP_ROUGH_CUTOFF - LARP_FADE_START)));
    return hit;
}

"#;

/// The `#define`s [`HLSL`] reads, from the constants above.
pub(crate) fn defines() -> String {
    format!(
        "#define LARP_SKY_HIT {SKY_HIT:?}\n#define LARP_ROUGH_CUTOFF {ROUGH_CUTOFF:?}\n#define LARP_FADE_START {FADE_START:?}\n\
         #define LARP_MIN_HIT {MIN_HIT:?}\n#define LARP_DEPTH_EDGE {DEPTH_EDGE:?}\n#define LARP_DEPTH_EDGE_MIN {DEPTH_EDGE_MIN:?}\n"
    )
}

/// A depth texture's format as a compute shader reads its depth; `None` for one it cannot. A
/// fully typed depth format (`D32_FLOAT`, `D24_UNORM_S8_UINT`, ...) takes no colour view: only its
/// typeless family or a colour format is read (the filter then runs without depth).
pub(crate) fn depth_view_format(format: DXGI_FORMAT) -> Option<DXGI_FORMAT> {
    Some(match format {
        DXGI_FORMAT_R32G8X24_TYPELESS => DXGI_FORMAT_R32_FLOAT_X8X24_TYPELESS,
        DXGI_FORMAT_R32_TYPELESS | DXGI_FORMAT_R32_FLOAT => DXGI_FORMAT_R32_FLOAT,
        DXGI_FORMAT_R24G8_TYPELESS => DXGI_FORMAT_R24_UNORM_X8_TYPELESS,
        DXGI_FORMAT_R16_TYPELESS | DXGI_FORMAT_R16_UNORM => DXGI_FORMAT_R16_UNORM,
        _ => return None,
    })
}

/// The title's two plane distances (in its order) as `[near, far]`, if they can linearize depth.
pub(crate) fn planes(planes: [f32; 2]) -> Option<[f32; 2]> {
    let near = planes[0].min(planes[1]);
    let far = planes[0].max(planes[1]);
    (near.is_finite() && far.is_finite() && near > 0.0 && far > near).then_some([near, far])
}

#[cfg(test)]
pub(crate) mod reference {
    //! The shader's math, in Rust.
    use super::*;

    pub(crate) fn linear_depth(d: f32, inverted: bool, near: f32, far: f32) -> f32 {
        let rz = if inverted { d } else { 1.0 - d };
        if !(rz > 1e-6) || !rz.is_finite() {
            return 0.0;
        }
        near * far / (near + rz * (far - near))
    }

    /// The active guide texel of full-resolution pixel `pixel` (`hc`).
    pub(crate) fn hit_sample_coord(pixel: [u32; 2], full: [u32; 2], hit: [u32; 2]) -> [u32; 2] {
        std::array::from_fn(|i| {
            let uv = (pixel[i] as f32 + 0.5) / full[i] as f32;
            ((uv * hit[i] as f32).floor() as i32).clamp(0, hit[i] as i32 - 1) as u32
        })
    }

    /// The full-resolution depth pixel a guide texel is compared at (`dq`).
    pub(crate) fn depth_tap_coord(q: [u32; 2], full: [u32; 2], hit: [u32; 2]) -> [u32; 2] {
        std::array::from_fn(|i| {
            (((2 * u64::from(q[i]) + 1) * u64::from(full[i]) - 1) / (2 * u64::from(hit[i]))).min(u64::from(full[i] - 1)) as u32
        })
    }

    /// [`super::HLSL`]'s `larp_hit_distance`: `hit(x, y)` and `depth(x, y)` read the textures.
    #[allow(clippy::too_many_arguments)]
    pub(crate) fn hit_distance(
        hit: impl Fn(u32, u32) -> f32,
        depth: Option<&dyn Fn(u32, u32) -> f32>,
        id: [u32; 2],
        size: [u32; 2],
        hit_size: [u32; 2],
        rough: f32,
        inverted: bool,
        planes: [f32; 2],
    ) -> f32 {
        if !(rough < ROUGH_CUTOFF) || hit_size[0] == 0 || hit_size[1] == 0 {
            return SKY_HIT;
        }
        let hc = hit_sample_coord(id, size, hit_size);
        let zc = depth.map_or(0.0, |d| linear_depth(d(id[0], id[1]), inverted, planes[0], planes[1]));
        let eps = if zc > 0.0 { (zc * DEPTH_EDGE).max(DEPTH_EDGE_MIN) } else { 1e9 };
        let (mut inv_sum, mut w_sum) = (0.0f32, 0.0f32);
        for dy in -2i32..=2 {
            for dx in -2i32..=2 {
                let q = [
                    (hc[0] as i32 + dx).clamp(0, hit_size[0] as i32 - 1) as u32,
                    (hc[1] as i32 + dy).clamp(0, hit_size[1] as i32 - 1) as u32,
                ];
                let raw = hit(q[0], q[1]);
                let d = raw.abs();
                if !raw.is_finite() || d <= 0.001 {
                    continue;
                }
                let w = if dx == 0 && dy == 0 { 3.0 } else { 1.0 / (1.0 + 0.5 * (dx * dx + dy * dy) as f32) };
                if let Some(depth) = depth
                    && zc > 0.0
                    && (dx != 0 || dy != 0)
                {
                    let dq = depth_tap_coord(q, size, hit_size);
                    let zq = linear_depth(depth(dq[0], dq[1]), inverted, planes[0], planes[1]);
                    if zq <= 0.0 || (zq - zc).abs() > eps {
                        continue;
                    }
                }
                inv_sum += w / d.clamp(MIN_HIT, SKY_HIT);
                w_sum += w;
            }
        }
        if inv_sum > 0.0 {
            let t = ((ROUGH_CUTOFF - rough) / (ROUGH_CUTOFF - FADE_START)).clamp(0.0, 1.0);
            SKY_HIT + ((w_sum / inv_sum).clamp(MIN_HIT, SKY_HIT) - SKY_HIT) * t
        } else {
            SKY_HIT
        }
    }
}

