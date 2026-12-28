//! Samplers as the host describes them, from the console's sampler
//! description (`CreateSamplerX`), which names the hardware's sampler
//! fields. (Immediate samplers in shader code come decoded with the
//! translation.)

use std::sync::OnceLock;

use windows::Win32::Graphics::Direct3D12::*;

/// The fields both forms share.
#[derive(Debug, Clone, Copy, PartialEq)]
struct Fields {
    /// Point 0, bilinear 1, anisotropic point 2, anisotropic bilinear 3.
    mag: u32,
    min: u32,
    /// None 0, point 1, linear 2.
    mip: u32,
    /// Plain 0, minimum 1, maximum 2.
    mode: u32,
    /// Host address modes.
    address: [u32; 3],
    anisotropy: u32,
    /// Host comparison function.
    compare: u32,
    min_lod: f32,
    max_lod: f32,
    bias: f32,
    border: [f32; 4],
}

impl Fields {
    fn host(&self) -> D3D12_SAMPLER_DESC {
        let linear = |f: u32| u32::from(f == 1 || f == 3);
        let aniso = self.mag >= 2 || self.min >= 2;
        // The console compares when the instruction says so, with the
        // sampler's function; the host needs a comparison sampler for that.
        // A sampler given a real test (less ... greater-or-equal) is one;
        // never, always and none are plain samplers.
        const LESS: u32 = 2;
        const GREATER_EQUAL: u32 = 7;
        let compares = (LESS..=GREATER_EQUAL).contains(&self.compare);
        let reduction = match self.mode {
            1 => 2,
            2 => 3,
            _ => u32::from(compares),
        };
        let filter = if aniso {
            0x55
        } else {
            linear(self.min) << 4 | linear(self.mag) << 2 | u32::from(self.mip == 2)
        };
        D3D12_SAMPLER_DESC {
            Filter: D3D12_FILTER((reduction << 7 | filter) as i32),
            AddressU: D3D12_TEXTURE_ADDRESS_MODE(self.address[0] as i32),
            AddressV: D3D12_TEXTURE_ADDRESS_MODE(self.address[1] as i32),
            AddressW: D3D12_TEXTURE_ADDRESS_MODE(self.address[2] as i32),
            MipLODBias: self.bias,
            MaxAnisotropy: if aniso {
                self.anisotropy.clamp(1, 16)
            } else {
                1
            },
            ComparisonFunc: D3D12_COMPARISON_FUNC(self.compare.max(1) as i32),
            BorderColor: self.border,
            MinLOD: self.min_lod,
            // Without a mip filter the console samples mip 0 only.
            MaxLOD: if self.mip == 0 {
                self.min_lod
            } else {
                self.max_lod
            },
        }
    }
}

/// The console's sampler description (27 words): flags, magnification,
/// minification, mip and depth filters, filter mode, three address modes,
/// minimum and maximum LOD, LOD bias, secondary bias, anisotropy, its bias
/// and threshold, comparison, border color, then tuning words.
pub(crate) fn console(words: &[u32; 27]) -> D3D12_SAMPLER_DESC {
    static ASKED: OnceLock<(bool, u32)> = OnceLock::new();
    let &(upscaler_bias, texels) = ASKED.get_or_init(|| {
        let var = |name| std::env::var(name).ok();
        let asked = (
            var("LARP_UPSCALER_MIP_BIAS").is_some_and(|v| v.trim() == "1"),
            var("LARP_ANISO").and_then(|v| v.trim().parse::<u32>().ok()).unwrap_or(0).min(16),
        );
        tracing::info!(
            "samplers: the level the title adds for its upscaler {}; {} texels at least for surfaces seen at a slant",
            if asked.0 { "counts" } else { "is left out" },
            asked.1
        );
        asked
    });
    slanted(with_upscaler_bias(plain(words), if upscaler_bias { f32::from_bits(words[12]) } else { 0.0 }), texels)
}

/// Squeegeeta, from Darner 578f8db65 (Zenka; GPL-3.0-or-later): the title gives a sampler a second number to add to its
/// level (word 12), `log2(drawn / output) - 1` for its materials' while an upscaler makes the picture larger, 0 for all
/// others. Without it every texture under DLSS or FSR is read up to two levels too coarse, and the rays of the reflections
/// take a window's glass for solid. (`LARP_UPSCALER_MIP_BIAS=1`; the console's card has it from -2 to 31/16.)
fn with_upscaler_bias(mut d: D3D12_SAMPLER_DESC, second: f32) -> D3D12_SAMPLER_DESC {
    if second.is_finite() && second != 0.0 {
        d.MipLODBias =
            (d.MipLODBias + second.clamp(-2.0, 31.0 / 16.0)).clamp(D3D12_MIP_LOD_BIAS_MIN, D3D12_MIP_LOD_BIAS_MAX);
    }
    d
}

/// Squeegeeta, from Darner 261a761c5 (GPL-3.0-or-later): `texels` samples at least (`LARP_ANISO`; under 2 none) where a
/// sampler mixes texels and levels, so that signs and roads seen from the side stay sharp. Not where one compares, takes the
/// least or greatest, or reads one level: those are for calculations.
fn slanted(mut d: D3D12_SAMPLER_DESC, texels: u32) -> D3D12_SAMPLER_DESC {
    let filter = d.Filter.0;
    let looks = filter >> 7 == 0 && d.ComparisonFunc.0 <= 1 && d.MinLOD < d.MaxLOD;
    if texels >= 2 && looks && (filter & 0x40 != 0 || filter & 0x15 == 0x15) {
        d.Filter = D3D12_FILTER_ANISOTROPIC;
        d.MaxAnisotropy = d.MaxAnisotropy.max(texels).min(16);
    }
    d
}

fn plain(words: &[u32; 27]) -> D3D12_SAMPLER_DESC {
    let f = |i: usize| f32::from_bits(words[i]);
    Fields {
        mag: words[1],
        min: words[2],
        mip: words[3],
        mode: words[5],
        address: [words[6], words[7], words[8]],
        min_lod: f(9),
        max_lod: f(10),
        bias: f(11),
        anisotropy: words[13],
        compare: words[16],
        border: [f(17), f(18), f(19), f(20)],
    }
    .host()
}

#[cfg(test)]
mod tests {
    use super::*;

    fn described(filters: [u32; 3], mode: u32, compare: u32) -> [u32; 27] {
        let mut w = [0; 27];
        w[1..4].copy_from_slice(&filters);
        (w[5], w[16]) = (mode, compare);
        w[6..9].copy_from_slice(&[1, 2, 3]);
        (w[10], w[11], w[13]) = (8f32.to_bits(), (-0.5f32).to_bits(), 1);
        w
    }

    #[test]
    fn the_upscalers_level_is_added_as_far_as_the_consoles_card_can() {
        let level = |second: f32| with_upscaler_bias(plain(&described([1, 1, 2], 0, 0)), second).MipLODBias;
        assert_eq!([level(-1.75), level(0.0), level(f32::NAN), level(-9.0)], [-2.25, -0.5, -0.5, -2.5]);
    }

    #[test]
    fn slanted_surfaces_are_read_with_more_texels() {
        let of = |filters, mode, compare, texels| {
            let d = slanted(plain(&described(filters, mode, compare)), texels);
            (d.Filter, d.MaxAnisotropy)
        };
        assert_eq!(of([1, 1, 2], 0, 0, 0), (D3D12_FILTER_MIN_MAG_MIP_LINEAR, 1));
        assert_eq!(of([1, 1, 2], 0, 0, 8), (D3D12_FILTER_ANISOTROPIC, 8));
        assert_eq!(of([3, 3, 2], 0, 0, 16), (D3D12_FILTER_ANISOTROPIC, 16));
        assert_eq!(of([1, 1, 2], 0, 4, 8), (D3D12_FILTER_COMPARISON_MIN_MAG_MIP_LINEAR, 1));
        assert_eq!(of([3, 3, 2], 2, 0, 8), (D3D12_FILTER_MAXIMUM_ANISOTROPIC, 1));
        assert_eq!(of([3, 3, 0], 0, 0, 8).1, 1, "one level");
        assert_eq!(of([0, 0, 1], 0, 0, 8).1, 1, "no mixing");
    }
}
