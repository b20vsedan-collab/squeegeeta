//! A hole in the title's texture streaming, closed.
//!
//! A big texture is loaded in parts, coarse to fine. When the title takes
//! back a request, it counts the pages of the parts between the one wanted
//! and the one asked for before, and for that reads where the part one finer
//! than the wanted one begins. If the finest part is wanted, was asked for
//! already and has not arrived yet, there is no finer one: the title reads
//! at index -1 (as an unsigned 32-bit number: 8 GB behind the table) and
//! ends at `+0xfd193`. Seen twice in the vehicle shop, scrolling through
//! liveries of 4096 x 4096 (30 and 31 December 2026).
//!
//! The parts between a part and itself are none, so the count is 0 then. In
//! every other case the title's own two instructions run as they were.

use larp_loader::callhook;

/// The first build whose place is known, 1.0.2.1 (as in `fov`).
const BUILD_1_0_2_1: &str = "b99f876b74d4a77f";
/// `lea r8d, [r14-1]; sub r9w, [r15+r8*2+0x18]`: the title's only jump near goes behind them.
const COUNT: usize = 0xFD18F;
const COUNT_BYTES: [u8; 10] = [0x45, 0x8D, 0x46, 0xFF, 0x66, 0x47, 0x2B, 0x4C, 0x47, 0x18];
/// The same, and 0 pages when `r14d` (the wanted part, 0 the finest) is 0.
const COUNT_GUARDED: [u8; 20] = [
    0x45, 0x85, 0xF6, // test r14d, r14d
    0x74, 0x0C, // jz none
    0x45, 0x8D, 0x46, 0xFF, 0x66, 0x47, 0x2B, 0x4C, 0x47, 0x18, // the title's
    0xEB, 0x03, // jmp on
    0x45, 0x31, 0xC9, // none: xor r9d, r9d
];

/// Closes the hole, if the image is build 1.0.2.1 (`blake3_hex`).
///
/// # Safety
/// `base` is the mapped title image and no title thread runs yet.
pub unsafe fn install(blake3_hex: &str, base: usize) {
    if !blake3_hex.to_ascii_lowercase().starts_with(BUILD_1_0_2_1) {
        return;
    }
    // SAFETY: the caller's promise; the bytes are checked first, and nothing jumps between them.
    match unsafe { callhook::replace_code(base + COUNT, &COUNT_BYTES, &COUNT_GUARDED) } {
        Ok(()) => tracing::info!("texture streaming: a full-size texture asked for twice no longer ends the title"),
        Err(e) => tracing::warn!(error = %e, "texture streaming: not guarded; quick scrolling through liveries may end the title"),
    }
}

#[cfg(all(test, windows, target_arch = "x86_64"))]
mod tests {
    use super::*;
    use windows_sys::Win32::System::Memory::{MEM_COMMIT, MEM_RESERVE, PAGE_EXECUTE_READWRITE, VirtualAlloc};

    #[test]
    fn the_finest_part_has_no_pages_above_it_and_the_others_count_as_before() {
        // push r14; push r15; mov r14d, ecx; mov r9d, edx; mov r15, r8 | the title's two | movzx eax, r9w; pop r15; pop r14; ret
        let mut code = vec![0x41, 0x56, 0x41, 0x57, 0x41, 0x89, 0xCE, 0x41, 0x89, 0xD1, 0x4D, 0x89, 0xC7];
        let at = code.len();
        code.extend(COUNT_BYTES);
        code.extend([0x41, 0x0F, 0xB7, 0xC1, 0x41, 0x5F, 0x41, 0x5E, 0xC3]);
        // SAFETY: a fresh page of ours.
        let page = unsafe { VirtualAlloc(std::ptr::null(), 4096, MEM_COMMIT | MEM_RESERVE, PAGE_EXECUTE_READWRITE) } as usize;
        assert_ne!(page, 0);
        // SAFETY: as above.
        unsafe { std::ptr::copy_nonoverlapping(code.as_ptr(), page as *mut u8, code.len()) };
        // SAFETY: our page, not running; the bytes differ, so nothing is changed.
        assert!(unsafe { callhook::replace_code(page + at + 1, &COUNT_BYTES, &COUNT_GUARDED) }.is_err());
        // SAFETY: our page, not running.
        unsafe { callhook::replace_code(page + at, &COUNT_BYTES, &COUNT_GUARDED) }.unwrap();
        // The table of a 4096 x 4096 texture of ours: each part's first page from +0x18, finest first.
        let mut table = [0u16; 0x1C];
        table[0xC..0x10].copy_from_slice(&[1376, 352, 96, 0]);
        // SAFETY: our executable page with that three-argument Win64 routine.
        let f: extern "C" fn(u32, u32, *const u16) -> u32 = unsafe { std::mem::transmute(page) };
        assert_eq!(f(0, 5472, table.as_ptr()), 0);
        assert_eq!(f(1, 5472, table.as_ptr()), 5472 - 1376);
        assert_eq!(f(3, 5472, table.as_ptr()), 5472 - 96);
        assert_eq!(f(2, 352, table.as_ptr()), 0);
    }
}
