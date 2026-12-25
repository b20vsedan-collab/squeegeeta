//! `LARP_WHOLE_FADES=1`: an object the title fades in or out by leaving out
//! pixels in a dot pattern is drawn whole or not at all.
//!
//! The title fades objects (near and far versions swapping, small things at
//! the end of their distance) by enabling 0 to 4 pixels of each 2 x 2 quad.
//! Which ones comes from a table of four versions, one a frame, and only
//! while its `taa` is above 0; at 0 it is always the first, and the dots
//! stand still. The version goes by the frame's number, and so does the
//! camera's shift DLSS and FSR build their detail from: over four frames both
//! come round together, and the pixels' depth jumps between the object and
//! what is behind it, for which an upscaler drops what it knew of them. Seen
//! as hatching on trunks, poles, wires and fences (12-25).
//!
//! Two small functions give every draw its pixels, by how far the object is
//! faded in (0 to 255) and whether the opposite pixels are wanted. Both are
//! replaced: from 128 all pixels, below it none. Of two versions of an object
//! that swap, one is always there and never both.

/// The build the functions' places are known for.
const BUILD: &str = "b99f876b74d4a77f03af5f878223b27bd647b5c35a79d5decd9f716504239e93";

/// `(level: u32, opposite: bool) -> u64`: sixteen bits for each pixel.
const MASK: usize = 0x04e5_8060;
/// `(level: u32, opposite: bool) -> u8`: one bit for each pixel.
const BITS: usize = 0x0557_cd00;

#[rustfmt::skip]
const MASK_WAS: [u8; 67] = [
    0x56, 0x57, 0x53, 0x48, 0x83, 0xec, 0x20, 0x89, 0xd3, 0x89, 0xce, 0xe8, 0x80, 0x00, 0x00, 0x00,
    0x31, 0xc9, 0x89, 0xf2, 0x89, 0xc7, 0xe8, 0x45, 0x00, 0x00, 0x00, 0x40, 0xf6, 0xc7, 0x10, 0x74,
    0x0e, 0xe8, 0x2a, 0x00, 0x00, 0x00, 0x89, 0xc1, 0x89, 0xf2, 0xe8, 0x31, 0x00, 0x00, 0x00, 0x0f,
    0xb6, 0xcb, 0x48, 0xf7, 0xd9, 0x48, 0x31, 0xc1, 0x48, 0x89, 0xc8, 0x48, 0x83, 0xc4, 0x20, 0x5b,
    0x5f, 0x5e, 0xc3,
];
#[rustfmt::skip]
const BITS_WAS: [u8; 82] = [
    0x56, 0x53, 0x48, 0x83, 0xec, 0x28, 0x89, 0xd3, 0x89, 0xce, 0xe8, 0xe1, 0xb3, 0x8d, 0xff, 0xa8,
    0x10, 0x74, 0x35, 0xe8, 0x98, 0xb3, 0x8d, 0xff, 0x83, 0xe0, 0x03, 0x81, 0xfe, 0xff, 0x00, 0x00,
    0x00, 0xb9, 0xff, 0x00, 0x00, 0x00, 0x48, 0x8d, 0x15, 0xd3, 0x44, 0xf8, 0x00, 0x0f, 0x42, 0xce,
    0xc1, 0xe0, 0x05, 0xc1, 0xe9, 0x03, 0x48, 0x01, 0xc2, 0x0f, 0xb6, 0x04, 0x11, 0x84, 0xdb, 0x75,
    0x0b, 0x48, 0x83, 0xc4, 0x28, 0x5b, 0x5e, 0xc3, 0x31, 0xc0, 0xeb, 0xcf, 0xf6, 0xd0, 0x24, 0x0f,
    0xeb, 0xef,
];

/// cmp ecx, 128; sbb rax, rax; not rax; movzx edx, dl; neg rdx; xor rax, rdx; ret
const MASK_NOW: [u8; 22] =
    [0x81, 0xf9, 0x80, 0x00, 0x00, 0x00, 0x48, 0x19, 0xc0, 0x48, 0xf7, 0xd0, 0x0f, 0xb6, 0xd2, 0x48, 0xf7, 0xda, 0x48, 0x31, 0xd0, 0xc3];
/// cmp ecx, 128; sbb eax, eax; not eax; and eax, 15; test dl, dl; jz +3; xor eax, 15; ret
const BITS_NOW: [u8; 21] =
    [0x81, 0xf9, 0x80, 0x00, 0x00, 0x00, 0x19, 0xc0, 0xf7, 0xd0, 0x83, 0xe0, 0x0f, 0x84, 0xd2, 0x74, 0x03, 0x83, 0xf0, 0x0f, 0xc3];

/// Replaces both functions of the title mapped at `base`, if asked for and
/// the title is the one we know. Call before any of the title's threads runs.
pub fn install(hash: &str, base: usize) {
    if std::env::var("LARP_WHOLE_FADES").as_deref() != Ok("1") {
        return;
    }
    if hash != BUILD {
        tracing::warn!("fades: whole objects are not known for this game version");
        return;
    }
    for (at, was, now) in [(MASK, &MASK_WAS[..], &MASK_NOW[..]), (BITS, &BITS_WAS[..], &BITS_NOW[..])] {
        // SAFETY: the hash names the image these places are known for, mapped whole; no thread of the title's
        // runs yet, and the bytes there are checked first.
        if let Err(e) = unsafe { larp_loader::callhook::patch_bytes(base + at, was, now) } {
            tracing::warn!("fades: left in dots: {e}");
            return;
        }
    }
    tracing::info!("fades: objects drawn whole, no dot pattern");
}

#[cfg(test)]
mod tests {
    use super::*;

    /// Runs `code`, a function of the title's calling convention.
    #[cfg(target_arch = "x86_64")]
    fn run(code: &[u8], level: u32, opposite: bool) -> u64 {
        use windows_sys::Win32::System::Memory::{MEM_COMMIT, MEM_RELEASE, PAGE_EXECUTE_READWRITE, VirtualAlloc, VirtualFree};
        // SAFETY: a page of ours holding whole functions that touch nothing but registers.
        unsafe {
            let page = VirtualAlloc(std::ptr::null(), 4096, MEM_COMMIT, PAGE_EXECUTE_READWRITE);
            assert!(!page.is_null());
            std::ptr::copy_nonoverlapping(code.as_ptr(), page.cast::<u8>(), code.len());
            let f: extern "system" fn(u32, bool) -> u64 = std::mem::transmute(page);
            let got = f(level, opposite);
            VirtualFree(page, 0, MEM_RELEASE);
            got
        }
    }

    #[test]
    fn an_object_is_whole_or_not_there_and_one_of_two_that_swap_always_is() {
        for level in [0, 1, 64, 127, 128, 200, 255] {
            let whole = level >= 128;
            assert_eq!(run(&MASK_NOW, level, false), if whole { u64::MAX } else { 0 });
            assert_eq!(run(&MASK_NOW, level, true), if whole { 0 } else { u64::MAX });
            assert_eq!(run(&BITS_NOW, level, false) as u8, if whole { 15 } else { 0 });
            assert_eq!(run(&BITS_NOW, level, true) as u8, if whole { 0 } else { 15 });
            assert_ne!(run(&MASK_NOW, level, false), run(&MASK_NOW, 255 - level, false));
        }
    }

    #[test]
    fn the_new_code_fits_the_old() {
        assert!(MASK_NOW.len() <= MASK_WAS.len() && BITS_NOW.len() <= BITS_WAS.len());
    }
}
