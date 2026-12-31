//! Three holes in the title's texture streaming, closed.
//!
//! A big texture is loaded in parts, coarse to fine. The title keeps lists
//! of textures that want another number of parts than they had. Every tick
//! it walks each list, puts a command in a batch for every entry it can
//! serve, and counts them; then it hands the batch over and takes that many
//! entries off the list again.
//!
//! - **The parts wanted are the parts asked for already.** The list's entry
//!   is out of date, but the title makes a command of no size: with every
//!   part wanted it reads the page table at index -1 and ends at
//!   `+0xfd193` (seen twice in the vehicle shop, scrolling through
//!   liveries, 30 and 31 December 2026). Answering "0 pages" there only
//!   moved the end to the next hole. The entry is served without a command
//!   now, as the title does itself for one that knows it is up to date.
//! - **The list is shorter than the count.** The title takes an entry off
//!   an empty list, a null pointer, and ends at `+0x3e439b4` (seen 31
//!   December). Why it runs short is not known. The rest of the count is
//!   passed over now.
//!
//! - **The list of open textures is full.** Every texture in use has a place
//!   in a pool of fixed size, from the title's own configuration; with none
//!   left the title stops itself at `+0x3e425da` (seen 31 December, on a
//!   fast ride after a lot of scrolling through liveries). The pool has twice
//!   the places now. A place is 16 bytes, and the one array sized after it
//!   (`SLOTS`, the pool and 4096 more) reads its size from the pool.
//!
//! How often each happened, and how full the pool got, goes to the log, so a report says if they matter.

use std::sync::atomic::{AtomicU32, Ordering};

use larp_loader::callhook;

/// The first build whose places are known, 1.0.2.1 (as in `fov`).
const BUILD_1_0_2_1: &str = "b99f876b74d4a77f";

/// The routine that puts a command in the batch: `rdx` the texture's entry
/// (`+6` its slot's number), `r8b` the parts wanted; 0 in `eax` is "served".
const REQUEST: usize = 0xFCFB0;
/// `push r15; push r14; push r13`.
const REQUEST_BYTES: [u8; 6] = [0x41, 0x57, 0x41, 0x56, 0x41, 0x55];
/// Where the title keeps the address of the slots, 16 bytes each; `+0xd` is
/// the number of parts last asked for.
const SLOTS: usize = 0x9C3E108;

/// `cmove rcx, r14; mov eax, [rcx+4]`: `rcx` is the list's first entry, and
/// becomes 0 (`r14`) if the title's test before it found none.
const TAKE: usize = 0x3E439B0;
const TAKE_BYTES: [u8; 7] = [0x49, 0x0F, 0x44, 0xCE, 0x8B, 0x41, 0x04];

/// `mov rcx, rdi; mov edx, esi; mov r8d, 16`: before the call that makes the
/// pool of open textures; `esi` is the number of places the title wants.
const POOL_SIZE: usize = 0x5DC104F;
const POOL_SIZE_BYTES: [u8; 11] = [0x48, 0x89, 0xF9, 0x89, 0xF2, 0x41, 0xB8, 0x10, 0, 0, 0];
/// Where the title keeps the pool's address; `+0xc` its places, `+0x10` those taken.
const POOL: usize = 0x98D26A0;
/// The most places: a texture's number is 16 bits wide, and 4096 more slots than places are made.
const MOST_PLACES: u32 = 0xE000;

static TITLES_PLACES: AtomicU32 = AtomicU32::new(0);
static UP_TO_DATE: AtomicU32 = AtomicU32::new(0);
static SHORT: AtomicU32 = AtomicU32::new(0);

/// `REQUEST_BYTES`, but served at once if the slot has what is wanted.
fn request_guarded(slots: usize, count: usize) -> Vec<u8> {
    let mut c = vec![0x0F, 0xB7, 0x42, 0x06]; // movzx eax, word [rdx+6]
    c.extend([0xC1, 0xE0, 0x04]); // shl eax, 4
    c.extend([0x49, 0xBA]); // mov r10, slots
    c.extend((slots as u64).to_le_bytes());
    c.extend([0x49, 0x03, 0x02]); // add rax, [r10]
    c.extend([0x44, 0x3A, 0x40, 0x0D]); // cmp r8b, [rax+0xd]
    c.extend([0x75, 0x11]); // jne on
    c.extend([0x49, 0xBA]); // mov r10, count
    c.extend((count as u64).to_le_bytes());
    c.extend([0xF0, 0x41, 0xFF, 0x02]); // lock inc dword [r10]
    c.extend([0x31, 0xC0, 0xC3]); // xor eax, eax; ret
    c.extend(REQUEST_BYTES); // on:
    c
}

/// `TAKE_BYTES`, but with an empty list `rcx` is an entry on the stack (in
/// the routine's own unused 8 bytes) that says it is on list 5 already, the
/// one the title is about to move it to: it leaves such an entry alone.
fn take_guarded(count: usize) -> Vec<u8> {
    let mut c = vec![0x75, 0x1A]; // jne some
    c.extend([0x48, 0xB8]); // mov rax, count
    c.extend((count as u64).to_le_bytes());
    c.extend([0xF0, 0xFF, 0x00]); // lock inc dword [rax]
    c.extend([0xC7, 0x44, 0x24, 0x20, 0x00, 0x00, 0x00, 0xA0]); // mov dword [rsp+0x20], 5 << 29
    c.extend([0x48, 0x8D, 0x4C, 0x24, 0x1C]); // lea rcx, [rsp+0x1c]
    c.extend([0x8B, 0x41, 0x04]); // some: mov eax, [rcx+4]
    c
}

/// `POOL_SIZE_BYTES`, but with twice the places (at most `MOST_PLACES`, never fewer than wanted).
fn places_doubled(wanted: usize) -> Vec<u8> {
    let mut c = vec![0x48, 0xB8]; // mov rax, wanted
    c.extend((wanted as u64).to_le_bytes());
    c.extend([0x89, 0x30]); // mov [rax], esi
    c.extend([0x8D, 0x14, 0x36]); // lea edx, [rsi+rsi]
    c.push(0xB8); // mov eax, most
    c.extend(MOST_PLACES.to_le_bytes());
    c.extend([0x39, 0xC2, 0x0F, 0x47, 0xD0]); // cmp edx, eax; cmova edx, eax
    c.extend([0x39, 0xF2, 0x0F, 0x42, 0xD6]); // cmp edx, esi; cmovb edx, esi
    c.extend([0x48, 0x89, 0xF9, 0x41, 0xB8, 0x10, 0, 0, 0]); // mov rcx, rdi; mov r8d, 16
    c
}

/// Closes the holes, if the image is build 1.0.2.1 (`blake3_hex`).
///
/// # Safety
/// `base` is the mapped title image and no title thread runs yet.
pub unsafe fn install(blake3_hex: &str, base: usize) {
    if !blake3_hex.to_ascii_lowercase().starts_with(BUILD_1_0_2_1) {
        return;
    }
    let request = request_guarded(base + SLOTS, UP_TO_DATE.as_ptr() as usize);
    let take = take_guarded(SHORT.as_ptr() as usize);
    // SAFETY: the caller's promise; the bytes are checked first, and nothing jumps between them.
    let done = unsafe {
        callhook::replace_code(base + REQUEST, &REQUEST_BYTES, &request)
            .and_then(|()| callhook::replace_code(base + TAKE, &TAKE_BYTES, &take))
    };
    match done {
        Ok(()) => tracing::info!("texture streaming: textures asked for twice and short lists no longer end the title"),
        Err(e) => {
            tracing::warn!(error = %e, "texture streaming: not guarded; quick scrolling through liveries may end the title");
            return;
        }
    }
    let places = places_doubled(TITLES_PLACES.as_ptr() as usize);
    // SAFETY: as above.
    if let Err(e) = unsafe { callhook::replace_code(base + POOL_SIZE, &POOL_SIZE_BYTES, &places) } {
        tracing::warn!(error = %e, "texture streaming: the list of open textures keeps the title's size");
    }
    let watch = std::thread::Builder::new().name("texstream".into()).spawn(move || {
        let mut most = 0;
        let mut told = (0u32, 0u32);
        loop {
            std::thread::sleep(std::time::Duration::from_secs(5));
            let now = (UP_TO_DATE.load(Ordering::Relaxed), SHORT.load(Ordering::Relaxed));
            // A few lines at most: at the first one, then at every doubling. A short list always.
            if now.1 != told.1 || now.0 > told.0.saturating_mul(2) {
                tracing::info!(up_to_date = now.0, short_lists = now.1, "texture streaming: requests passed over so far");
                told = now;
            }
            // SAFETY: the title's own place for the pool's address, mapped for as long as it runs.
            let pool = unsafe { ((base + POOL) as *const usize).read_volatile() };
            if pool != 0 {
                // SAFETY: the pool is made whole before its address is written, and never freed.
                let (places, taken) =
                    unsafe { (((pool + 0xC) as *const u32).read_volatile(), ((pool + 0x10) as *const u32).read_volatile()) };
                // At the first look, then each time it is a sixteenth of the pool fuller than ever.
                if most == 0 || taken > most + places / 16 {
                    let titles = TITLES_PLACES.load(Ordering::Relaxed);
                    tracing::info!(taken, places, titles, "texture streaming: open textures");
                    most = taken.max(1);
                }
            }
        }
    });
    if let Err(e) = watch {
        tracing::warn!(error = %e, "texture streaming: no thread to count with");
    }
}

#[cfg(all(test, windows, target_arch = "x86_64"))]
mod tests {
    use super::*;
    use windows_sys::Win32::System::Memory::{MEM_COMMIT, MEM_RESERVE, PAGE_EXECUTE_READWRITE, VirtualAlloc};

    /// `code` in an executable page of its own.
    fn page(code: &[u8]) -> usize {
        // SAFETY: a fresh page of ours, larger than the code.
        unsafe {
            let page = VirtualAlloc(std::ptr::null(), 4096, MEM_COMMIT | MEM_RESERVE, PAGE_EXECUTE_READWRITE);
            assert!(!page.is_null());
            std::ptr::copy_nonoverlapping(code.as_ptr(), page.cast::<u8>(), code.len());
            page as usize
        }
    }

    #[test]
    fn a_request_for_what_was_asked_for_already_is_served_without_a_command() {
        // The routine's start, then: pop r13; pop r14; pop r15; mov eax, 7; ret (7: it went on).
        let mut code = REQUEST_BYTES.to_vec();
        code.extend([0x41, 0x5D, 0x41, 0x5E, 0x41, 0x5F, 0xB8, 7, 0, 0, 0, 0xC3]);
        let at = page(&code);
        let mut slots = [0u8; 48];
        slots[2 * 16 + 0xD] = 4;
        let slots_at = slots.as_ptr() as usize;
        let count = AtomicU32::new(0);
        let new = request_guarded(&raw const slots_at as usize, count.as_ptr() as usize);
        // SAFETY: our page, not running; the bytes differ, so nothing is changed.
        assert!(unsafe { callhook::replace_code(at + 1, &REQUEST_BYTES, &new) }.is_err());
        // SAFETY: our page, not running.
        unsafe { callhook::replace_code(at, &REQUEST_BYTES, &new) }.unwrap();
        // SAFETY: our page with a Win64 routine of these arguments.
        let f: extern "C" fn(usize, *const u16, u8, u8) -> u32 = unsafe { std::mem::transmute(at) };
        let entry = |slot: u16| [0u16, 0, 0, slot];
        assert_eq!(f(0, entry(2).as_ptr(), 4, 0), 0);
        assert_eq!(count.load(Ordering::Relaxed), 1);
        assert_eq!(f(0, entry(2).as_ptr(), 3, 0), 7);
        assert_eq!(f(0, entry(1).as_ptr(), 4, 0), 7);
        assert_eq!(f(0, entry(1).as_ptr(), 0, 0), 0);
        assert_eq!(count.load(Ordering::Relaxed), 2);
    }

    #[test]
    fn an_empty_list_gives_an_entry_the_title_leaves_alone() {
        // push r14; sub rsp, 0x28; xor r14d, r14d; mov eax, edx; test eax, eax | the title's two |
        // the title's way to the list's number: lea edx, [rax*8]; and eax, 0xe3ffffff; and edx, 0x1c000000; or eax, edx;
        // mov [rcx+4], eax; then add rsp, 0x28; pop r14; ret
        let mut code = vec![0x41, 0x56, 0x48, 0x83, 0xEC, 0x28, 0x45, 0x31, 0xF6, 0x89, 0xD0, 0x85, 0xC0];
        let at = code.len();
        code.extend(TAKE_BYTES);
        code.extend([0x8D, 0x14, 0xC5, 0, 0, 0, 0, 0x25, 0xFF, 0xFF, 0xFF, 0xE3, 0x81, 0xE2, 0, 0, 0, 0x1C, 0x09, 0xD0]);
        code.extend([0x89, 0x41, 0x04, 0x48, 0x83, 0xC4, 0x28, 0x41, 0x5E, 0xC3]);
        let start = page(&code);
        let count = AtomicU32::new(0);
        // SAFETY: our page, not running.
        unsafe { callhook::replace_code(start + at, &TAKE_BYTES, &take_guarded(count.as_ptr() as usize)) }.unwrap();
        // SAFETY: our page with a Win64 routine of these arguments.
        let f: extern "C" fn(*mut u32, u32) -> u32 = unsafe { std::mem::transmute(start) };
        // An entry on list 1 that wants 3 (bits 23 to 25) and had 4 (bits 26 to 28): it has 3 then.
        let mut entry = [0u32, 1 << 29 | 4 << 26 | 3 << 23 | 9];
        assert_eq!(f(entry.as_mut_ptr(), 5), 1 << 29 | 3 << 26 | 3 << 23 | 9);
        assert_eq!(entry[1], 1 << 29 | 3 << 26 | 3 << 23 | 9);
        assert_eq!(count.load(Ordering::Relaxed), 0);
        // None: the entry on the stack, on list 5, with nothing else set.
        assert_eq!(f(std::ptr::null_mut(), 0), 5 << 29);
        assert_eq!(count.load(Ordering::Relaxed), 1);
    }

    #[test]
    fn the_pool_has_twice_the_places_within_sixteen_bits() {
        // push rsi; push rdi; mov rdi, rcx; mov esi, edx | the title's three | mov eax, edx;
        // cmp rcx, rdi; jne bad; cmp r8d, 16; je good; bad: xor eax, eax; good: pop rdi; pop rsi; ret
        let mut code = vec![0x56, 0x57, 0x48, 0x89, 0xCF, 0x89, 0xD6];
        let at = code.len();
        code.extend(POOL_SIZE_BYTES);
        code.extend([0x89, 0xD0, 0x48, 0x39, 0xF9, 0x75, 0x06, 0x41, 0x83, 0xF8, 0x10, 0x74, 0x02, 0x31, 0xC0, 0x5F, 0x5E, 0xC3]);
        let start = page(&code);
        let wanted = AtomicU32::new(0);
        // SAFETY: our page, not running.
        unsafe { callhook::replace_code(start + at, &POOL_SIZE_BYTES, &places_doubled(wanted.as_ptr() as usize)) }.unwrap();
        // SAFETY: our page with a Win64 routine of these arguments.
        let f: extern "C" fn(usize, u32) -> u32 = unsafe { std::mem::transmute(start) };
        assert_eq!(f(0x1234_5678_9ABC, 20_000), 40_000);
        assert_eq!(wanted.load(Ordering::Relaxed), 20_000);
        assert_eq!(f(1, 40_000), MOST_PLACES);
        assert_eq!(f(1, 60_000), 60_000);
    }
}
