//! Squeegeeta: keeps the thread that gives landed lists back (`crate::host`'s `larp-land`) from falling behind.
//!
//! That thread runs below the title's threads, as nothing waits for it. With every processor full (a vehicle called
//! in, 2026-12-31 20:35 and 20:42) it hardly ran: its work took 50-115 ms a frame instead of 5, landed lists piled up
//! with the dynamic descriptor slots and the memory they hold, the view heap ran out of slots, and hundreds of draws
//! a frame were dropped. So its level now follows how many lists wait for it, and when they are far too many, or the
//! slots run low, the submitting thread waits a moment for it rather than draws going missing.

use std::sync::atomic::{AtomicU8, AtomicU32, AtomicU64, AtomicUsize, Ordering};

/// Landed lists that wait: from here on the thread runs at the title's own level.
const RAISE: usize = 192;
/// From here on above it.
const URGENT: usize = 512;
/// Down to here it goes back to its usual level.
const CALM: usize = 48;
/// From here on a submission waits for it.
const TOO_MANY: usize = 1024;
/// The longest a submission waits.
const WAIT_MS: u32 = 24;

/// Host lists landed and not given back yet.
static WAITING: AtomicUsize = AtomicUsize::new(0);
/// The level the thread runs at (0 usual, 1 raised, 2 urgent).
static LEVEL: AtomicU8 = AtomicU8::new(0);
/// The thread's id, once it runs.
static THREAD: AtomicU32 = AtomicU32::new(0);
/// The view heap whose free dynamic slots run low (its address; 0: none). Only that heap says when it is over.
static LOW: AtomicUsize = AtomicUsize::new(0);
static RAISES: AtomicU64 = AtomicU64::new(0);

/// The level for `waiting` lists, coming from `now`: up at once, down only once it is calm again.
fn level_for(now: u8, waiting: usize, low: bool) -> u8 {
    let asked = if waiting >= URGENT || low && waiting > 0 {
        2
    } else if waiting >= RAISE {
        1
    } else {
        0
    };
    if asked < now && waiting > CALM { now } else { asked }
}

fn set_level(level: u8) {
    let was = LEVEL.swap(level, Ordering::AcqRel);
    if was == level {
        return;
    }
    #[cfg(windows)]
    {
        use windows::Win32::Foundation::CloseHandle;
        use windows::Win32::System::Threading::{
            OpenThread, SetThreadPriority, THREAD_PRIORITY_BELOW_NORMAL, THREAD_PRIORITY_HIGHEST,
            THREAD_PRIORITY_NORMAL, THREAD_PRIORITY_TIME_CRITICAL, THREAD_SET_INFORMATION,
        };
        let id = THREAD.load(Ordering::Acquire);
        if id != 0 {
            let to = match level {
                2 => THREAD_PRIORITY_TIME_CRITICAL,
                1 => THREAD_PRIORITY_HIGHEST,
                _ if usual_is_normal() => THREAD_PRIORITY_NORMAL,
                _ => THREAD_PRIORITY_BELOW_NORMAL,
            };
            // SAFETY: a thread of this process, by its id; the handle is closed here.
            unsafe {
                if let Ok(thread) = OpenThread(THREAD_SET_INFORMATION, false, id) {
                    let _ = SetThreadPriority(thread, to);
                    let _ = CloseHandle(thread);
                }
            }
        }
    }
    if level > was {
        let n = RAISES.fetch_add(1, Ordering::Relaxed) + 1;
        if n <= 4 || n.is_multiple_of(256) {
            tracing::info!(
                n,
                waiting = WAITING.load(Ordering::Relaxed),
                slots_low = low(),
                level,
                "landed lists: the thread that gives them back fell behind and runs at a higher level until it has caught up"
            );
        }
    }
}

/// `LARP_LAND_PRIORITY=normal`: the usual level is normal, not below it.
fn usual_is_normal() -> bool {
    static NORMAL: std::sync::OnceLock<bool> = std::sync::OnceLock::new();
    *NORMAL.get_or_init(|| std::env::var("LARP_LAND_PRIORITY").is_ok_and(|v| v.trim().eq_ignore_ascii_case("normal")))
}

fn judge() {
    let now = LEVEL.load(Ordering::Acquire);
    let level = level_for(now, WAITING.load(Ordering::Acquire), low());
    if level != now {
        set_level(level);
    }
}

/// Called first by the thread itself.
pub(crate) fn begin() {
    #[cfg(windows)]
    {
        use windows::Win32::System::Threading::{
            GetCurrentThread, GetCurrentThreadId, SetThreadPriority, THREAD_PRIORITY_BELOW_NORMAL,
        };
        if !usual_is_normal() {
            // SAFETY: this thread's own pseudo handle.
            let _ = unsafe { SetThreadPriority(GetCurrentThread(), THREAD_PRIORITY_BELOW_NORMAL) };
        }
        // SAFETY: a plain query.
        THREAD.store(unsafe { GetCurrentThreadId() }, Ordering::Release);
    }
}

/// `n` more lists landed.
pub(crate) fn landed(n: usize) {
    WAITING.fetch_add(n, Ordering::AcqRel);
    judge();
}

/// `n` lists were given back.
pub(crate) fn given_back(n: usize) {
    WAITING.fetch_sub(n, Ordering::AcqRel);
    judge();
}

/// Lists that wait now.
pub(crate) fn waiting() -> usize {
    WAITING.load(Ordering::Relaxed)
}

fn low() -> bool {
    LOW.load(Ordering::Relaxed) != 0
}

/// View heap `heap` (its address) has `free` of `all` dynamic slots left. Cheap unless the answer changes.
pub(crate) fn slots_left(heap: usize, free: u32, all: u32) {
    let held = LOW.load(Ordering::Relaxed);
    let (from, to) = if held == 0 && free < all / 4 {
        (0, heap)
    } else if held == heap && free > all / 8 * 3 {
        (heap, 0)
    } else {
        return;
    };
    if LOW.compare_exchange(from, to, Ordering::AcqRel, Ordering::Relaxed).is_ok() {
        judge();
    }
}

/// On the submitting thread, after a submission: waits a moment for the lists to come back when far too many wait or
/// the slots run low. Never longer than [`WAIT_MS`].
pub(crate) fn hold_submission() {
    for _ in 0..WAIT_MS {
        let waiting = waiting();
        if waiting < TOO_MANY && !(low() && waiting > CALM) {
            return;
        }
        std::thread::sleep(std::time::Duration::from_millis(1));
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn the_level_follows_what_waits() {
        assert_eq!(level_for(0, 100, false), 0);
        assert_eq!(level_for(0, RAISE, false), 1);
        assert_eq!(level_for(1, URGENT, false), 2);
        // It stays up until it is calm again, not at the first step below.
        assert_eq!(level_for(2, RAISE - 1, false), 2);
        assert_eq!(level_for(1, CALM + 1, false), 1);
        assert_eq!(level_for(2, CALM, false), 0);
        // Few slots left: urgent at once, if giving lists back can help.
        assert_eq!(level_for(0, 1, true), 2);
        assert_eq!(level_for(0, 0, true), 0);
    }
}
