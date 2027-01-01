//! Four holes in the title's texture streaming, closed.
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
//! - **A list goes round in a circle.** The entries are linked both ways by
//!   their numbers. With a wrong link the walk never ends: the title stood
//!   still in it, at `+0x4f9a470`, until its own watchdog ended it 30 s later
//!   (seen 31 December). Who spoils the link is not known; a list shorter than
//!   its count may be the same damage. Each list is looked through before it
//!   is walked now, and put together again if a link is wrong ([`mend`]).
//!
//! How often each happened, and how full the pool got, goes to the log, so a report says if they matter.

use std::sync::atomic::{AtomicU32, AtomicUsize, Ordering};

use larp_loader::callhook::{self, Regs};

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

/// The lists' ends: first and last entry of each (numbers from 1, 0 none), 2 bytes each.
const ENDS: usize = 0x98D26A8;
/// The four calls that walk a list `(count, batch, list, _)`, and the walk.
const WALKS: [usize; 4] = [0x1B2C36, 0x1B2C4D, 0x1B2C64, 0x1B2C7B];
const WALK: usize = 0x4F9A3D0;
/// The call that gives back the textures on list 4 `()`, and what it calls.
const CLEARS: usize = 0x1B2B37;
const CLEAR: usize = 0x5074180;

static BASE: AtomicUsize = AtomicUsize::new(0);
static MENDED: AtomicU32 = AtomicU32::new(0);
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

/// The pool of open textures as the lists see it. An entry, 16 bytes: the
/// number before it (+0) and after it (+2), and in the top three bits of the
/// word at +4 the list it is on (5: none).
struct Pool {
    entries: *mut u8,
    places: u32,
    /// A bit for each place, 1 while it is taken.
    used: *const u8,
}

impl Pool {
    fn holds(&self, n: u16) -> bool {
        n != 0 && u32::from(n) <= self.places
    }
    /// # Safety
    /// `n` is held ([`Self::holds`]) and the pool is the title's, or whole.
    unsafe fn at(&self, n: u16, offset: usize) -> *mut u16 {
        // SAFETY: the caller's.
        unsafe { self.entries.add((usize::from(n) - 1) * 16 + offset).cast::<u16>() }
    }
    /// # Safety
    /// As [`Self::at`].
    unsafe fn is_on(&self, n: u16, list: u8) -> bool {
        let i = usize::from(n) - 1;
        // SAFETY: the caller's.
        unsafe { self.at(n, 6).read_volatile() >> 13 == u16::from(list) && self.used.add(i / 8).read_volatile() >> (i % 8) & 1 == 1 }
    }
}

/// Looks through a list (`ends`: its first and last) and, if a link is wrong, puts it together
/// again: what can be reached from its start, in that order, then whatever else says it is on
/// it. Says if it had to.
///
/// A list in which every entry names the one it was reached from, and the first names none, has
/// no circle, so the look ends.
///
/// # Safety
/// `pool` and `ends` are the title's (or whole), and nobody else changes the lists meanwhile.
unsafe fn mend(pool: &Pool, ends: *mut u16, list: u8) -> bool {
    // SAFETY: the caller's; every number is checked before it is used.
    unsafe {
        let (first, last) = (ends.read_volatile(), ends.add(1).read_volatile());
        let (mut before, mut n) = (0, first);
        while pool.holds(n) && pool.at(n, 0).read_volatile() == before && pool.is_on(n, list) {
            before = n;
            n = pool.at(n, 2).read_volatile();
        }
        if n == 0 && before == last {
            return false;
        }
        let mut kept = Vec::new();
        let mut seen = vec![false; pool.places as usize + 1];
        n = first;
        while pool.holds(n) && !seen[usize::from(n)] && pool.is_on(n, list) {
            seen[usize::from(n)] = true;
            kept.push(n);
            n = pool.at(n, 2).read_volatile();
        }
        // A place on list 4 may be one just taken, which still says so from its last use.
        if list < 4 {
            let all = 1..=u16::try_from(pool.places).unwrap_or(u16::MAX);
            kept.extend(all.filter(|n| !seen[usize::from(*n)] && pool.is_on(*n, list)));
        }
        for (i, n) in kept.iter().enumerate() {
            pool.at(*n, 0).write_volatile(if i == 0 { 0 } else { kept[i - 1] });
            pool.at(*n, 2).write_volatile(kept.get(i + 1).copied().unwrap_or(0));
        }
        ends.write_volatile(kept.first().copied().unwrap_or(0));
        ends.add(1).write_volatile(kept.last().copied().unwrap_or(0));
    }
    true
}

fn mend_titles(list: u8) {
    let base = BASE.load(Ordering::Acquire);
    if base == 0 || list > 4 {
        return;
    }
    // SAFETY: the title's own places; it holds its lock of the lists' walk around these calls.
    unsafe {
        let pool = ((base + POOL) as *const usize).read_volatile();
        if pool == 0 {
            return;
        }
        let pool = Pool {
            entries: (pool as *const *mut u8).read_volatile(),
            places: ((pool + 0xC) as *const u32).read_volatile(),
            used: ((pool + 0x28) as *const *const u8).read_volatile(),
        };
        if !pool.entries.is_null() && !pool.used.is_null() && mend(&pool, ((base + ENDS) as *mut u16).add(usize::from(list) * 2), list) {
            MENDED.fetch_add(1, Ordering::Relaxed);
        }
    }
}

/// Before a list is walked: `r8b` its number.
unsafe extern "C" fn walking(regs: *mut Regs) {
    // SAFETY: `callhook`'s saved registers.
    let list = unsafe { (*regs).r8 as u8 };
    let _ = std::panic::catch_unwind(|| mend_titles(list));
}

/// Before the textures on list 4 are given back.
unsafe extern "C" fn clearing(_regs: *mut Regs) {
    let _ = std::panic::catch_unwind(|| mend_titles(4));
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
    // SAFETY: as above.
    let walks = unsafe {
        WALKS
            .iter()
            .try_for_each(|site| callhook::redirect_call(base + site, base + WALK, walking))
            .and_then(|()| callhook::redirect_call(base + CLEARS, base + CLEAR, clearing))
    };
    match walks {
        Ok(()) => {
            BASE.store(base, Ordering::Release);
            tracing::info!("texture streaming: the lists are looked through before each walk");
        }
        Err(e) => tracing::warn!(error = %e, "texture streaming: lists not looked through; one that goes round in a circle stops the title"),
    }
    let watch = std::thread::Builder::new().name("texstream".into()).spawn(move || {
        let mut most = 0;
        let mut told = (0u32, 0u32);
        let mut told_mended = 0;
        loop {
            std::thread::sleep(std::time::Duration::from_secs(5));
            let now = (UP_TO_DATE.load(Ordering::Relaxed), SHORT.load(Ordering::Relaxed));
            // A few lines at most: at the first one, then at every doubling. A short list always.
            if now.1 != told.1 || now.0 > told.0.saturating_mul(2) {
                tracing::info!(up_to_date = now.0, short_lists = now.1, "texture streaming: requests passed over so far");
                told = now;
            }
            let mended = MENDED.load(Ordering::Relaxed);
            if mended > told_mended * 2 {
                tracing::warn!(mended, "texture streaming: a list with a wrong link was put together again");
                told_mended = mended;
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

    /// Eight places, all taken but the last; `links` are (before, after, list) from place 1 on.
    fn mended(links: &[(u16, u16, u16)], first: u16, last: u16) -> (bool, Vec<u16>, [u16; 2]) {
        let mut entries = vec![[0u16; 8]; 8];
        for e in &mut entries {
            e[3] = 5 << 13;
        }
        for (e, (before, after, list)) in entries.iter_mut().zip(links) {
            (e[0], e[1], e[3]) = (*before, *after, list << 13 | 0x123);
        }
        let used = [0x7Fu8];
        let mut ends = [first, last];
        let pool = Pool { entries: entries.as_mut_ptr().cast(), places: 8, used: used.as_ptr() };
        // SAFETY: whole, and ours alone.
        let (did, again) = unsafe { (mend(&pool, ends.as_mut_ptr(), 1), mend(&pool, ends.as_mut_ptr(), 1)) };
        assert!(!again, "still wrong");
        let (mut order, mut n) = (vec![], ends[0]);
        while n != 0 {
            order.push(n);
            n = entries[usize::from(n) - 1][1];
        }
        assert!(entries.iter().zip(links).all(|(e, l)| e[3] == l.2 << 13 | 0x123));
        (did, order, ends)
    }

    #[test]
    fn a_list_in_order_is_left_alone_and_one_in_a_circle_put_together() {
        assert_eq!(mended(&[(0, 3, 1), (3, 0, 1), (1, 2, 1)], 1, 2), (false, vec![1, 3, 2], [1, 2]));
        assert_eq!(mended(&[], 0, 0), (false, vec![], [0, 0]));
        // 1, 3, 2 and back to 3.
        assert_eq!(mended(&[(0, 3, 1), (3, 3, 1), (1, 2, 1)], 1, 2), (true, vec![1, 3, 2], [1, 2]));
        // An entry that names itself, and one nobody names.
        assert_eq!(mended(&[(1, 1, 1), (0, 0, 1)], 1, 1), (true, vec![1, 2], [1, 2]));
        // On into an entry of another list: that one keeps its own links.
        assert_eq!(mended(&[(0, 2, 1), (1, 3, 2), (2, 0, 1)], 1, 3), (true, vec![1, 3], [1, 3]));
        // An empty start with an end, a number there is no place for, a place given back.
        assert_eq!(mended(&[(0, 0, 1)], 0, 1), (true, vec![1], [1, 1]));
        assert_eq!(mended(&[(0, 900, 1)], 1, 1), (true, vec![1], [1, 1]));
        let free = [(0, 8, 1), (0, 0, 5), (0, 0, 5), (0, 0, 5), (0, 0, 5), (0, 0, 5), (0, 0, 5), (1, 0, 1)];
        assert_eq!(mended(&free, 1, 8), (true, vec![1], [1, 1]));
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
