//! The title's `Sleep`, passed to the host with the call's place in the
//! title noted for the frame's waits (`larp_gpu::framewaits`): its
//! polls sleep where its render thread ends a frame and where one of its
//! pools has run out, and only the place tells those apart.
//!
//! Squeegeeta, `LARP_QUICK_POLLS=1`: the title's polls of its objects
//! (`WaitForSingleObject(Ex)` with a zero timeout, not alertable) are
//! answered without a system call where nothing can have signalled the
//! object since a real poll found it unsignalled: that poll was at most
//! [`QUICK_WINDOW`] ago, and none of the title's `SetEvent`,
//! `ReleaseSemaphore`, `ReleaseMutex` or `PulseEvent` on that handle has
//! returned since. An object something else signals (the system's I/O, a
//! timer, a thread's end, the layer itself) is seen at most that much later
//! than the system would say. On the console such a poll costs next to
//! nothing; here each was a system call: in an open-world profile (Ryzen 5
//! 5600X) the title's job workers sat in `NtWaitForSingleObject` from two
//! places, 93-97 % of their samples, and still took 12-23 % of a core each.
//! Every 30 s the log counts the waits (`title waits:`).
//!
//! The optional `LARP_WAIT_SPIN_US` setting lets all title-imported non-alertable single-object waits poll briefly
//! before blocking; it has no caller-RVA filter. It is off by default; see the FAQ before enabling it.
#![allow(non_snake_case)]

use std::ffi::c_void;
use std::hint::spin_loop;
use std::sync::OnceLock;
use std::sync::atomic::{AtomicI64, AtomicU8, AtomicU64, Ordering};
use std::time::{Duration, Instant};

use windows_sys::Win32::Foundation::{HANDLE, WAIT_OBJECT_0, WAIT_TIMEOUT};
use windows_sys::Win32::System::Threading::{
    WaitForSingleObject as host_wait_for_single_object,
    WaitForSingleObjectEx as host_wait_for_single_object_ex,
};

use crate::{HleModule, hle_export, runtime};

/// `Sleep(ms)`: the return address is the place, and it is on the stack
/// only here, before any frame of ours.
#[unsafe(naked)]
extern "system" fn Sleep(_ms: u32) {
    core::arch::naked_asm!("mov rdx, [rsp]", "jmp {from}", from = sym sleep_from)
}

/// `Sleep(ms)` called from `caller`.
extern "system" fn sleep_from(ms: u32, caller: usize) {
    // An offset past the image's end is a caller above the title, and
    // reads as one.
    let place = runtime::main_image()
        .and_then(|base| caller.checked_sub(base))
        .unwrap_or(0);
    // Squeegeeta (2026-12-11): the title's polling loops that wait with Sleep(2) (+0x43ae2ad 5-7 a frame,
    // +0x1e951bb 8-11 a frame, 1.2-2.8 ms each) sleep 1 ms instead, so they see their work done sooner.
    let ms = if ms == 2 && short_sleeps() { 1 } else { ms };
    // SAFETY: plain wait.
    larp_gpu::framewaits::title_sleep(place, ms, || unsafe {
        windows_sys::Win32::System::Threading::Sleep(ms)
    });
}

/// Squeegeeta, `LARP_SLEEP_SHORT=1`: the title's Sleep(2) is Sleep(1)
/// ([`sleep_from`]). `LARP_AB_SLEEP_SHORT=<s>` flips it every that many
/// seconds (10-600), starting on, each flip logged as
/// `sleep short A/B: ... on=true|false`.
fn short_sleeps() -> bool {
    use std::sync::atomic::{AtomicBool, Ordering::Relaxed};
    static ON: AtomicBool = AtomicBool::new(false);
    static STARTED: std::sync::Once = std::sync::Once::new();
    STARTED.call_once(|| {
        let on = std::env::var("LARP_SLEEP_SHORT").is_ok_and(|v| matches!(v.trim(), "1" | "on" | "true"));
        ON.store(on, Relaxed);
        if !on {
            return;
        }
        tracing::info!("title sleeps: Sleep(2) made Sleep(1) (LARP_SLEEP_SHORT)");
        let Some(secs) = std::env::var("LARP_AB_SLEEP_SHORT")
            .ok()
            .and_then(|v| v.trim().parse::<u64>().ok())
            .map(|s| s.clamp(10, 600))
        else {
            return;
        };
        let _ = std::thread::Builder::new().name("larp-sleep-ab".into()).spawn(move || {
            let mut short = true;
            loop {
                ON.store(short, Relaxed);
                tracing::info!(on = short, secs, "sleep short A/B: Sleep(2) {} for the next {secs} s", if short { "as Sleep(1)" } else { "as asked" });
                std::thread::sleep(std::time::Duration::from_secs(secs));
                short = !short;
            }
        });
    });
    ON.load(Relaxed)
}

/// Maximum spin window accepted from the environment. Longer windows
/// have already shown diminishing returns and can steal time from workers.
const MAX_WAIT_SPIN_US: u32 = 200;

/// Poll cadence while the title's wait is in its short spin window.
const WAIT_POLL_INTERVAL: Duration = Duration::from_micros(1);

/// Parse the opt-in spin window, keeping malformed values and unset values off.
fn parse_wait_spin_us(raw: Option<&str>) -> u32 {
    raw.and_then(|value| value.trim().parse::<u32>().ok())
        .unwrap_or(0)
        .min(MAX_WAIT_SPIN_US)
}

/// The spin window is fixed at module initialization, before title imports are resolved.
fn wait_spin_us() -> u32 {
    static SPIN_US: OnceLock<u32> = OnceLock::new();
    *SPIN_US.get_or_init(|| {
        let raw = std::env::var("LARP_WAIT_SPIN_US").ok();
        let requested = raw
            .as_deref()
            .and_then(|value| value.trim().parse::<u32>().ok());
        let spin_us = parse_wait_spin_us(raw.as_deref());

        if let Some(requested) = requested {
            if requested > MAX_WAIT_SPIN_US {
                tracing::warn!(
                    requested_us = requested,
                    max_us = MAX_WAIT_SPIN_US,
                    "LARP_WAIT_SPIN_US was clamped"
                );
            }
        } else if raw.is_some() {
            tracing::warn!("invalid LARP_WAIT_SPIN_US; wait polling remains disabled");
        }

        if spin_us != 0 {
            tracing::info!(
                spin_us,
                "opt-in title wait polling enabled (non-alertable single-object waits)"
            );
        }
        spin_us
    })
}

/// Poll a waitable object briefly before making the requested blocking wait.
///
/// A zero-timeout wait is not a peek: if the object is signaled, the call
/// performs the normal acquisition/auto-reset and that result belongs to
/// the caller. Only WAIT_TIMEOUT is safe to retry. If the object is signaled
/// after the last poll, it remains signaled for the final blocking wait.
///
/// A finite timeout can be extended by the spin window plus one in-flight poll;
/// INFINITE remains infinite because internal WAIT_TIMEOUT results are never returned.
#[inline]
fn wait_with_spin(timeout_ms: u32, spin_us: u32, mut wait: impl FnMut(u32) -> u32) -> u32 {
    if timeout_ms == 0 || spin_us == 0 {
        return wait(timeout_ms);
    }

    let deadline = Instant::now() + Duration::from_micros(u64::from(spin_us));
    let mut first_poll = true;
    loop {
        if !first_poll && Instant::now() >= deadline {
            break;
        }
        first_poll = false;

        let result = wait(0);
        if result != WAIT_TIMEOUT {
            return result;
        }

        let now = Instant::now();
        if now >= deadline {
            break;
        }

        let next_poll = now + WAIT_POLL_INTERVAL;
        while {
            let now = Instant::now();
            now < next_poll && now < deadline
        } {
            spin_loop();
        }
    }

    wait(timeout_ms)
}

/// Alertable waits are passed straight through so APC delivery remains exactly
/// the host API's responsibility.
#[inline]
fn wait_ex_with_spin(
    timeout_ms: u32,
    spin_us: u32,
    alertable: i32,
    mut wait: impl FnMut(u32, i32) -> u32,
) -> u32 {
    if alertable != 0 {
        return wait(timeout_ms, alertable);
    }

    wait_with_spin(timeout_ms, spin_us, |timeout| wait(timeout, alertable))
}

/// `LARP_QUICK_POLLS=1` (see the module's notes).
fn quick_polls() -> bool {
    static ON: OnceLock<bool> = OnceLock::new();
    *ON.get_or_init(|| {
        let on = std::env::var("LARP_QUICK_POLLS").is_ok_and(|v| matches!(v.trim(), "1" | "on" | "true"));
        if on {
            tracing::info!(window_us = QUICK_WINDOW.as_micros() as u64, "title waits: polls answered without a system call where nothing can have signalled the object (LARP_QUICK_POLLS)");
        }
        on
    })
}

/// How long a real poll's "unsignalled" answers the title's next polls of
/// that handle at most.
const QUICK_WINDOW: Duration = Duration::from_micros(200);
/// Handles kept: their value / 4 below this.
const QUICK_SLOTS: usize = 1 << 16;

/// Per handle (by its value / 4): signals the title made through our
/// exports (counted after the system call returned); the count a real poll
/// read before it found the object unsignalled (`u64::MAX`: none); when that
/// poll was, in [`clock`] ticks.
struct Quick {
    sets: AtomicU64,
    cleared_at: AtomicU64,
    checked: AtomicU64,
    /// What the title created at this handle ([`KINDS`]), 0 if not seen.
    kind: AtomicU8,
    /// User-mode event state ([`adopted`]): whether it is one, and its count.
    adopt: AtomicU8,
    count: AtomicI64,
    /// [`Quick::sets`] as the flusher last saw it.
    flushed_sets: AtomicU64,
}

static QUICK: [Quick; QUICK_SLOTS] = [const {
    Quick {
        sets: AtomicU64::new(0),
        cleared_at: AtomicU64::new(u64::MAX),
        checked: AtomicU64::new(0),
        kind: AtomicU8::new(0),
        adopt: AtomicU8::new(0),
        count: AtomicI64::new(0),
        flushed_sets: AtomicU64::new(0),
    }
}; QUICK_SLOTS];

// ---- User-mode auto-reset events (Squeegeeta, `LARP_USER_EVENTS=1`) ------------------------------------------
//
// The title's job workers each wait on an auto-reset event it signals with
// `SetEvent`, ~28,700 signals a second in an open-world run: ~15,600 waits a
// second found the event already set and ~13,000 slept. Every one of those
// was a system call on both sides, and the workers took ~31 % of a core each
// while 91-96 % of their samples stood in `NtWaitForSingleObject`. Here the
// event's state lives in user mode, as a count: 1 is set, 0 is clear, -n is
// n waiters committed to the system's wait. A `SetEvent` with no waiter and
// a wait on a set event touch no system call; the system's event is set
// only to wake a committed waiter. Anything that waits on the event outside
// the title's single-object waits (several objects at once, the layer, the
// system) sees a signal at most a few milliseconds late: a flusher hands a
// set state left untaken that long to the system's event.
//
// Only auto-reset events are taken (asked of the system, `NtQueryEvent`), at
// their first wait or signal; a pending set of the system's at that moment
// becomes the count's.

const ADOPT_UNKNOWN: u8 = 0;
const ADOPT_BUSY: u8 = 1;
const ADOPT_ON: u8 = 2;
const ADOPT_OFF: u8 = 3;

fn user_events() -> bool {
    static ON: OnceLock<bool> = OnceLock::new();
    *ON.get_or_init(|| {
        let on = std::env::var("LARP_USER_EVENTS").is_ok_and(|v| matches!(v.trim(), "1" | "on" | "true"));
        if on {
            tracing::info!("title waits: the title's auto-reset events kept in user mode (LARP_USER_EVENTS)");
        }
        on
    })
}

/// Since the last line: waits taken in user mode, waits that went to the
/// system, sets kept in user mode, sets that woke a waiter through the
/// system, sets handed to the system by the flusher or before another wait.
static USER: [AtomicU64; 5] = [const { AtomicU64::new(0) }; 5];
/// Slots taken as user-mode events, for the flusher.
static ADOPTED: std::sync::Mutex<Vec<usize>> = std::sync::Mutex::new(Vec::new());

/// The slot of `handle` if it is a user-mode event, taking it at first sight.
fn adopted(handle: HANDLE) -> Option<&'static Quick> {
    if !user_events() {
        return None;
    }
    let q = slot(handle)?;
    match q.adopt.load(Ordering::Acquire) {
        ADOPT_ON => Some(q),
        ADOPT_UNKNOWN => adopt(handle, q),
        _ => None,
    }
}

fn adopt(handle: HANDLE, q: &'static Quick) -> Option<&'static Quick> {
    if q.adopt.compare_exchange(ADOPT_UNKNOWN, ADOPT_BUSY, Ordering::AcqRel, Ordering::Acquire).is_err() {
        return (q.adopt.load(Ordering::Acquire) == ADOPT_ON).then_some(q);
    }
    let auto_reset = type_name(handle).as_deref() == Some("Event") && event_type(handle) == Some(1);
    if !auto_reset {
        q.adopt.store(ADOPT_OFF, Ordering::Release);
        return None;
    }
    // A set the system holds now becomes the count's.
    // SAFETY: a zero wait on the title's handle.
    let was_set = unsafe { host_wait_for_single_object(handle, 0) } == WAIT_OBJECT_0;
    q.count.store(i64::from(was_set), Ordering::Release);
    q.flushed_sets.store(q.sets.load(Ordering::Acquire), Ordering::Relaxed);
    ADOPTED.lock().unwrap_or_else(|e| e.into_inner()).push(handle as usize / 4);
    q.adopt.store(ADOPT_ON, Ordering::Release);
    flusher();
    Some(q)
}

/// `NtQueryEvent`'s event type: 0 manual reset, 1 auto reset.
fn event_type(handle: HANDLE) -> Option<u32> {
    type Query = unsafe extern "system" fn(HANDLE, u32, *mut c_void, u32, *mut u32) -> i32;
    static QUERY: OnceLock<Option<Query>> = OnceLock::new();
    let query = (*QUERY.get_or_init(|| {
        // SAFETY: ntdll is loaded in every process; a plain lookup.
        unsafe {
            let ntdll = windows_sys::Win32::System::LibraryLoader::GetModuleHandleA(c"ntdll.dll".as_ptr().cast());
            windows_sys::Win32::System::LibraryLoader::GetProcAddress(ntdll, c"NtQueryEvent".as_ptr().cast())
                .map(|f| std::mem::transmute::<unsafe extern "system" fn() -> isize, Query>(f))
        }
    }))?;
    // EVENT_BASIC_INFORMATION: the type, then the state.
    let mut info = [0u32; 2];
    let mut len = 0u32;
    // SAFETY: our buffer and its size; EventBasicInformation = 0.
    let status = unsafe { query(handle, 0, info.as_mut_ptr().cast(), 8, &mut len) };
    (status >= 0).then_some(info[0])
}

/// The set state, if the count holds one, handed to the system's event
/// (for a wait that is not ours, or one left untaken).
fn push(handle: HANDLE, q: &Quick) {
    if q.count.compare_exchange(1, 0, Ordering::AcqRel, Ordering::Acquire).is_ok() {
        USER[4].fetch_add(1, Ordering::Relaxed);
        // SAFETY: the title's handle.
        unsafe { windows_sys::Win32::System::Threading::SetEvent(handle) };
    }
}

/// Every millisecond or so: a set left untaken since the last look goes to
/// the system's event, so a waiter that is not ours sees it.
fn flusher() {
    static STARTED: std::sync::Once = std::sync::Once::new();
    STARTED.call_once(|| {
        let _ = std::thread::Builder::new().name("larp-event-flusher".into()).spawn(|| {
            loop {
                std::thread::sleep(Duration::from_millis(1));
                let slots = ADOPTED.lock().unwrap_or_else(|e| e.into_inner()).clone();
                for i in slots {
                    let q = &QUICK[i];
                    if q.adopt.load(Ordering::Acquire) != ADOPT_ON {
                        continue;
                    }
                    let sets = q.sets.load(Ordering::Acquire);
                    if q.count.load(Ordering::Acquire) == 1 && q.flushed_sets.load(Ordering::Relaxed) == sets {
                        push((i * 4) as HANDLE, q);
                    }
                    q.flushed_sets.store(sets, Ordering::Relaxed);
                }
            }
        });
    });
}

/// `SetEvent` of a user-mode event.
fn user_set(handle: HANDLE, q: &Quick) -> i32 {
    q.sets.fetch_add(1, Ordering::AcqRel);
    let mut c = q.count.load(Ordering::Acquire);
    loop {
        if c >= 1 {
            USER[2].fetch_add(1, Ordering::Relaxed);
            return 1;
        }
        match q.count.compare_exchange_weak(c, c + 1, Ordering::AcqRel, Ordering::Acquire) {
            Ok(_) => break,
            Err(now) => c = now,
        }
    }
    if c < 0 {
        // A waiter is committed to the system's wait: wake one.
        USER[3].fetch_add(1, Ordering::Relaxed);
        // SAFETY: the title's handle.
        unsafe { windows_sys::Win32::System::Threading::SetEvent(handle) }
    } else {
        USER[2].fetch_add(1, Ordering::Relaxed);
        1
    }
}

/// A single-object wait on a user-mode event; `wait` is the system's.
fn user_wait(q: &Quick, timeout_ms: u32, mut wait: impl FnMut(u32) -> u32) -> u32 {
    let take = |q: &Quick| {
        let mut c = q.count.load(Ordering::Acquire);
        while c > 0 {
            match q.count.compare_exchange_weak(c, c - 1, Ordering::AcqRel, Ordering::Acquire) {
                Ok(_) => return true,
                Err(now) => c = now,
            }
        }
        false
    };
    if take(q) {
        USER[0].fetch_add(1, Ordering::Relaxed);
        return WAIT_OBJECT_0;
    }
    if timeout_ms == 0 {
        // A set someone else gave the system's event directly.
        return wait(0);
    }
    let spin = signal_spin();
    if !spin.is_zero() {
        let until = Instant::now() + spin;
        while Instant::now() < until {
            if take(q) {
                USER[0].fetch_add(1, Ordering::Relaxed);
                SPINS[0].fetch_add(1, Ordering::Relaxed);
                return WAIT_OBJECT_0;
            }
            spin_loop();
        }
        SPINS[1].fetch_add(1, Ordering::Relaxed);
    }
    if q.count.fetch_sub(1, Ordering::AcqRel) > 0 {
        USER[0].fetch_add(1, Ordering::Relaxed);
        return WAIT_OBJECT_0;
    }
    USER[1].fetch_add(1, Ordering::Relaxed);
    let r = wait(timeout_ms);
    if r != WAIT_TIMEOUT {
        return r;
    }
    // Timed out: give the commitment back, unless a set already counted us
    // in, in which case its system set is ours to take.
    let mut c = q.count.load(Ordering::Acquire);
    loop {
        if c < 0 {
            match q.count.compare_exchange_weak(c, c + 1, Ordering::AcqRel, Ordering::Acquire) {
                Ok(_) => return WAIT_TIMEOUT,
                Err(now) => c = now,
            }
        } else {
            return wait(u32::MAX);
        }
    }
}

/// Before a wait that is not ours on `handles`: their user-mode set states
/// handed to the system's events.
fn push_all(handles: &[HANDLE]) {
    for &h in handles {
        if let Some(q) = adopted(h) {
            push(h, q);
        }
    }
}

/// The kinds of object the title's blocking waits are counted by.
const KINDS: [&str; 6] = [
    "other",
    "auto-reset event",
    "manual-reset event",
    "semaphore",
    "event (created elsewhere)",
    "semaphore (created elsewhere)",
];
/// A kind slot's value before the system was asked ([`kind_of`]), and
/// after it was asked and the object is neither event nor semaphore.
const KIND_UNASKED: u8 = 0;
const KIND_OTHER: u8 = 255;
/// A blocking wait that came back within this was not slept.
const AT_ONCE: Duration = Duration::from_micros(20);
/// Per kind: blocking waits back at once, slept then woken, timed out;
/// signals the title gave (counted at our exports).
static BLOCKING_BY: [[AtomicU64; 4]; 6] = [const { [const { AtomicU64::new(0) }; 4] }; 6];

/// The object's kind ([`KINDS`]): as the title created it through us, else
/// asked of the system once (`NtQueryObject`, its type's name).
fn kind_of(handle: HANDLE) -> usize {
    let Some(q) = slot(handle) else { return 0 };
    let k = q.kind.load(Ordering::Relaxed);
    if k == KIND_OTHER {
        return 0;
    }
    if k != KIND_UNASKED {
        return usize::from(k);
    }
    let asked = match type_name(handle).as_deref() {
        Some("Event") => 4,
        Some("Semaphore") => 5,
        _ => KIND_OTHER,
    };
    q.kind.store(asked, Ordering::Relaxed);
    if asked == KIND_OTHER { 0 } else { usize::from(asked) }
}

/// The name of the object type of `handle` (`NtQueryObject`,
/// `ObjectTypeInformation`).
fn type_name(handle: HANDLE) -> Option<String> {
    type Query = unsafe extern "system" fn(HANDLE, u32, *mut c_void, u32, *mut u32) -> i32;
    static QUERY: OnceLock<Option<Query>> = OnceLock::new();
    let query = (*QUERY.get_or_init(|| {
        // SAFETY: ntdll is loaded in every process; a plain lookup.
        unsafe {
            let ntdll = windows_sys::Win32::System::LibraryLoader::GetModuleHandleA(c"ntdll.dll".as_ptr().cast());
            windows_sys::Win32::System::LibraryLoader::GetProcAddress(ntdll, c"NtQueryObject".as_ptr().cast())
                .map(|f| std::mem::transmute::<unsafe extern "system" fn() -> isize, Query>(f))
        }
    }))?;
    // PUBLIC_OBJECT_TYPE_INFORMATION: a UNICODE_STRING first, then more.
    #[repr(C, align(8))]
    struct Buffer([u8; 1024]);
    let mut buffer = Buffer([0; 1024]);
    let mut len = 0u32;
    // SAFETY: our buffer and its size; ObjectTypeInformation = 2.
    let status = unsafe { query(handle, 2, buffer.0.as_mut_ptr().cast(), buffer.0.len() as u32, &mut len) };
    if status < 0 {
        return None;
    }
    // SAFETY: the system wrote a UNICODE_STRING (length in bytes, then the
    // pointer) at the start, its text inside the buffer.
    unsafe {
        let bytes = u16::from_ne_bytes([buffer.0[0], buffer.0[1]]) as usize;
        let text = *(buffer.0.as_ptr().add(8) as *const *const u16);
        (!text.is_null()).then(|| String::from_utf16_lossy(std::slice::from_raw_parts(text, bytes / 2)))
    }
}

/// Squeegeeta, `LARP_WAIT_SIGNAL_SPIN_US` (0-100, default 0): a blocking
/// wait that finds its object unsignalled first watches, for at most that
/// long and with no system call, the count of the title's signals of that
/// handle ([`signalled`]); a signal there sends it to the system's wait at
/// once, where it is mostly taken without sleeping. In an open-world run the
/// title's job workers slept and were woken ~20,000 times a second, each a
/// pair of context switches.
fn signal_spin() -> Duration {
    static SPIN: OnceLock<Duration> = OnceLock::new();
    *SPIN.get_or_init(|| {
        let us = std::env::var("LARP_WAIT_SIGNAL_SPIN_US").ok().and_then(|v| v.trim().parse::<u64>().ok()).unwrap_or(0).min(100);
        if us != 0 {
            tracing::info!(us, "title waits: a wait watches the title's signals before it sleeps (LARP_WAIT_SIGNAL_SPIN_US)");
        }
        Duration::from_micros(us)
    })
}

/// Since the last line: signal spins that saw a signal, that did not; and
/// the slept waits by how long they slept (<100 us, <500 us, <2 ms, more).
static SPINS: [AtomicU64; 2] = [const { AtomicU64::new(0) }; 2];
static SLEPT: [AtomicU64; 4] = [const { AtomicU64::new(0) }; 4];
/// The title's signals by call: SetEvent, ReleaseSemaphore, ReleaseMutex, PulseEvent.
static SIGNAL_CALLS: [AtomicU64; 4] = [const { AtomicU64::new(0) }; 4];

fn created(handle: HANDLE, kind: u8) {
    if let Some(q) = slot(handle) {
        q.kind.store(kind, Ordering::Relaxed);
        q.cleared_at.store(u64::MAX, Ordering::Release);
    }
}

fn slot(handle: HANDLE) -> Option<&'static Quick> {
    let h = handle as usize;
    // Pseudo-handles (-1, -2, ...) and handles past the table: not kept.
    (h != 0 && h.is_multiple_of(4)).then(|| QUICK.get(h / 4)).flatten()
}

/// Nanoseconds since the first call.
fn clock() -> u64 {
    static START: OnceLock<Instant> = OnceLock::new();
    START.get_or_init(Instant::now).elapsed().as_nanos() as u64
}

/// Since the last line: polls, polls answered here, real polls that found
/// the object unsignalled, blocking waits (finite or infinite), alertable.
static WAIT_COUNTS: [AtomicU64; 5] = [const { AtomicU64::new(0) }; 5];
const POLLS: usize = 0;
const ANSWERED: usize = 1;
const REAL_UNSIGNALLED: usize = 2;
const BLOCKING: usize = 3;
const ALERTABLE: usize = 4;

fn count(i: usize) {
    WAIT_COUNTS[i].fetch_add(1, Ordering::Relaxed);
}

/// Every 30 s, the counts in the log.
fn report_waits() {
    static STARTED: std::sync::Once = std::sync::Once::new();
    STARTED.call_once(|| {
        let _ = std::thread::Builder::new().name("larp-wait-counts".into()).spawn(|| {
            loop {
                std::thread::sleep(Duration::from_secs(30));
                let [p, a, u, b, al] = [POLLS, ANSWERED, REAL_UNSIGNALLED, BLOCKING, ALERTABLE]
                    .map(|i| WAIT_COUNTS[i].swap(0, Ordering::Relaxed) / 30);
                let by: Vec<String> = KINDS
                    .iter()
                    .enumerate()
                    .map(|(i, k)| {
                        let [a, b, c, d] = [0, 1, 2, 3].map(|j| BLOCKING_BY[i][j].swap(0, Ordering::Relaxed) / 30);
                        format!("{k}: {a} at once, {b} slept, {c} timed out, {d} signals")
                    })
                    .collect();
                tracing::info!("title waits by object, per second: {}", by.join("; "));
                let [hit, miss] = [0, 1].map(|i| SPINS[i].swap(0, Ordering::Relaxed) / 30);
                let [s0, s1, s2, s3] = [0, 1, 2, 3].map(|i| SLEPT[i].swap(0, Ordering::Relaxed) / 30);
                let [se, rs, rm, pe] = [0, 1, 2, 3].map(|i| SIGNAL_CALLS[i].swap(0, Ordering::Relaxed) / 30);
                let [uw, kw, us, ks, fl] = [0, 1, 2, 3, 4].map(|i| USER[i].swap(0, Ordering::Relaxed) / 30);
                let cycles = WAIT_CYCLES.swap(0, Ordering::Relaxed);
                let timed = WAITS_TIMED.swap(0, Ordering::Relaxed);
                tracing::info!(
                    cycles_in_waits_per_s = cycles / 30,
                    waits_per_s = timed / 30,
                    cycles_per_wait = cycles.checked_div(timed).unwrap_or(0),
                    "title waits: processor cycles the title's threads spent inside the system's waits (divide by the \
                     cycle rate of `threads by processor cycles` for cores)"
                );
                if user_events() {
                    tracing::info!(
                        waits_in_user_mode = uw,
                        waits_to_the_system = kw,
                        sets_in_user_mode = us,
                        sets_waking_through_the_system = ks,
                        sets_handed_on = fl,
                        events = ADOPTED.lock().unwrap_or_else(|e| e.into_inner()).len(),
                        "title waits, per second: user-mode events"
                    );
                }
                tracing::info!(
                    spin_caught_signal = hit,
                    spin_missed = miss,
                    slept_under_100us = s0,
                    slept_100_500us = s1,
                    slept_500us_2ms = s2,
                    slept_longer = s3,
                    set_event = se,
                    release_semaphore = rs,
                    release_mutex = rm,
                    pulse_event = pe,
                    "title waits, per second: signal spins, slept waits by how long, signals by call"
                );
                tracing::info!(
                    polls_per_s = p,
                    answered_here_per_s = a,
                    real_polls_unsignalled_per_s = u,
                    blocking_waits_per_s = b,
                    alertable_per_s = al,
                    quick = quick_polls(),
                    "title waits: single-object waits of the title, per second"
                );
            }
        });
    });
}

/// A wait on `handle` for `timeout_ms`: polls go through [`slot`]'s rule,
/// the rest to `wait`.
#[inline]
fn title_wait(handle: HANDLE, timeout_ms: u32, mut wait: impl FnMut(u32) -> u32) -> u32 {
    if let Some(q) = adopted(handle) {
        count(if timeout_ms == 0 { POLLS } else { BLOCKING });
        return user_wait(q, timeout_ms, wait);
    }
    if timeout_ms != 0 {
        count(BLOCKING);
        let kind = kind_of(handle);
        let spin = signal_spin();
        if !spin.is_zero()
            && let Some(q) = slot(handle)
        {
            // Taken at once if it is signalled: no spin then.
            let seen = q.sets.load(Ordering::Acquire);
            let r = wait(0);
            if r != WAIT_TIMEOUT {
                BLOCKING_BY[kind][0].fetch_add(1, Ordering::Relaxed);
                return r;
            }
            let until = Instant::now() + spin;
            let mut caught = false;
            while Instant::now() < until {
                if q.sets.load(Ordering::Acquire) != seen {
                    caught = true;
                    break;
                }
                spin_loop();
            }
            SPINS[usize::from(!caught)].fetch_add(1, Ordering::Relaxed);
        }
        let began = Instant::now();
        let r = wait_with_spin(timeout_ms, wait_spin_us(), wait);
        let took = began.elapsed();
        let how = if r == WAIT_TIMEOUT { 2 } else if took < AT_ONCE { 0 } else { 1 };
        if how == 1 {
            let bucket = match took.as_micros() {
                0..100 => 0,
                100..500 => 1,
                500..2000 => 2,
                _ => 3,
            };
            SLEPT[bucket].fetch_add(1, Ordering::Relaxed);
        }
        BLOCKING_BY[kind][how].fetch_add(1, Ordering::Relaxed);
        return r;
    }
    count(POLLS);
    let Some(q) = slot(handle).filter(|_| quick_polls()) else {
        let r = wait(0);
        if r == WAIT_TIMEOUT {
            count(REAL_UNSIGNALLED);
        }
        return r;
    };
    quick_poll(q, || wait(0))
}

/// A poll by [`slot`]'s rule: answered here, or by `wait` (a real zero
/// timeout wait), whose answer is noted.
fn quick_poll(q: &Quick, wait: impl FnOnce() -> u32) -> u32 {
    let sets = q.sets.load(Ordering::Acquire);
    if q.cleared_at.load(Ordering::Acquire) == sets
        && clock().saturating_sub(q.checked.load(Ordering::Relaxed)) < QUICK_WINDOW.as_nanos() as u64
    {
        count(ANSWERED);
        return WAIT_TIMEOUT;
    }
    let now = clock();
    let r = wait();
    if r == WAIT_TIMEOUT {
        count(REAL_UNSIGNALLED);
        q.checked.store(now, Ordering::Relaxed);
        q.cleared_at.store(sets, Ordering::Release);
    } else {
        q.cleared_at.store(u64::MAX, Ordering::Release);
    }
    r
}

/// The title signalled `handle` through us (after the system call).
fn signalled(handle: HANDLE) {
    if let Some(q) = slot(handle) {
        q.sets.fetch_add(1, Ordering::AcqRel);
    }
    BLOCKING_BY[kind_of(handle)][3].fetch_add(1, Ordering::Relaxed);
}

extern "system" fn CreateEventW(attributes: *const c_void, manual: i32, initial: i32, name: *const u16) -> HANDLE {
    // SAFETY: the title's call, passed on with its pointers.
    let h = unsafe { windows_sys::Win32::System::Threading::CreateEventW(attributes.cast(), manual, initial, name) };
    created(h, if manual != 0 { 2 } else { 1 });
    h
}

extern "system" fn CreateEventExW(attributes: *const c_void, name: *const u16, flags: u32, access: u32) -> HANDLE {
    // SAFETY: as above.
    let h = unsafe { windows_sys::Win32::System::Threading::CreateEventExW(attributes.cast(), name, flags, access) };
    // CREATE_EVENT_MANUAL_RESET
    created(h, if flags & 1 != 0 { 2 } else { 1 });
    h
}

extern "system" fn CreateSemaphoreW(attributes: *const c_void, initial: i32, maximum: i32, name: *const u16) -> HANDLE {
    // SAFETY: as above.
    let h = unsafe { windows_sys::Win32::System::Threading::CreateSemaphoreW(attributes.cast(), initial, maximum, name) };
    created(h, 3);
    h
}

extern "system" fn CreateSemaphoreExW(
    attributes: *const c_void,
    initial: i32,
    maximum: i32,
    name: *const u16,
    flags: u32,
    access: u32,
) -> HANDLE {
    // SAFETY: as above.
    let h = unsafe {
        windows_sys::Win32::System::Threading::CreateSemaphoreExW(attributes.cast(), initial, maximum, name, flags, access)
    };
    created(h, 3);
    h
}

/// Squeegeeta: processor cycles the title's threads spent inside the
/// system's single-object waits (their own cycles, `QueryThreadCycleTime`,
/// read before and after each), since the last line. Set against the
/// threads' whole cycles (`threads by processor cycles`) it tells waiting
/// that costs (the wait and wake paths themselves) from work or spinning in
/// the title's code.
static WAIT_CYCLES: AtomicU64 = AtomicU64::new(0);
static WAITS_TIMED: AtomicU64 = AtomicU64::new(0);

fn own_cycles() -> u64 {
    let mut c = 0u64;
    // SAFETY: this thread's pseudo-handle; writes `c`.
    unsafe {
        windows_sys::Win32::System::WindowsProgramming::QueryThreadCycleTime(
            windows_sys::Win32::System::Threading::GetCurrentThread(),
            &mut c,
        )
    };
    c
}

/// A system wait with its cycles counted.
fn timed(wait: impl FnOnce() -> u32) -> u32 {
    let before = own_cycles();
    let r = wait();
    WAIT_CYCLES.fetch_add(own_cycles().saturating_sub(before), Ordering::Relaxed);
    WAITS_TIMED.fetch_add(1, Ordering::Relaxed);
    r
}

/// The title's WaitForSingleObject.
extern "system" fn WaitForSingleObject(handle: HANDLE, timeout_ms: u32) -> u32 {
    title_wait(handle, timeout_ms, |timeout| timed(|| unsafe { host_wait_for_single_object(handle, timeout) }))
}

/// The title's WaitForSingleObjectEx; alertable waits go straight through.
extern "system" fn WaitForSingleObjectEx(handle: HANDLE, timeout_ms: u32, alertable: i32) -> u32 {
    if alertable != 0 {
        count(ALERTABLE);
        push_all(&[handle]);
        return wait_ex_with_spin(timeout_ms, wait_spin_us(), alertable, |timeout, alertable| unsafe {
            host_wait_for_single_object_ex(handle, timeout, alertable)
        });
    }
    title_wait(handle, timeout_ms, |timeout| timed(|| unsafe { host_wait_for_single_object_ex(handle, timeout, 0) }))
}

extern "system" fn SetEvent(handle: HANDLE) -> i32 {
    SIGNAL_CALLS[0].fetch_add(1, Ordering::Relaxed);
    if let Some(q) = adopted(handle) {
        BLOCKING_BY[kind_of(handle)][3].fetch_add(1, Ordering::Relaxed);
        return user_set(handle, q);
    }
    // SAFETY: the title's call, passed on.
    let r = unsafe { windows_sys::Win32::System::Threading::SetEvent(handle) };
    signalled(handle);
    r
}

extern "system" fn PulseEvent(handle: HANDLE) -> i32 {
    SIGNAL_CALLS[3].fetch_add(1, Ordering::Relaxed);
    if let Some(q) = adopted(handle) {
        push(handle, q);
    }
    // SAFETY: the title's call, passed on.
    let r = unsafe { windows_sys::Win32::System::Threading::PulseEvent(handle) };
    signalled(handle);
    r
}

extern "system" fn ReleaseSemaphore(handle: HANDLE, count: i32, previous: *mut i32) -> i32 {
    SIGNAL_CALLS[1].fetch_add(1, Ordering::Relaxed);
    // SAFETY: the title's call, passed on with its pointer.
    let r = unsafe { windows_sys::Win32::System::Threading::ReleaseSemaphore(handle, count, previous) };
    signalled(handle);
    r
}

extern "system" fn ReleaseMutex(handle: HANDLE) -> i32 {
    SIGNAL_CALLS[2].fetch_add(1, Ordering::Relaxed);
    // SAFETY: the title's call, passed on.
    let r = unsafe { windows_sys::Win32::System::Threading::ReleaseMutex(handle) };
    signalled(handle);
    r
}

extern "system" fn ResetEvent(handle: HANDLE) -> i32 {
    if let Some(q) = adopted(handle) {
        let _ = q.count.compare_exchange(1, 0, Ordering::AcqRel, Ordering::Acquire);
    }
    // SAFETY: the title's call, passed on.
    unsafe { windows_sys::Win32::System::Threading::ResetEvent(handle) }
}

extern "system" fn CloseHandle(handle: HANDLE) -> i32 {
    // The value may name another object next: no longer a user-mode event.
    if let Some(q) = slot(handle) {
        if q.adopt.load(Ordering::Acquire) == ADOPT_ON {
            push(handle, q);
            ADOPTED.lock().unwrap_or_else(|e| e.into_inner()).retain(|&i| i != handle as usize / 4);
        }
        q.adopt.store(ADOPT_UNKNOWN, Ordering::Release);
        q.count.store(0, Ordering::Release);
        q.kind.store(KIND_UNASKED, Ordering::Relaxed);
        q.cleared_at.store(u64::MAX, Ordering::Release);
    }
    // SAFETY: the title's call, passed on.
    unsafe { windows_sys::Win32::Foundation::CloseHandle(handle) }
}

extern "system" fn WaitForMultipleObjects(count: u32, handles: *const HANDLE, all: i32, timeout_ms: u32) -> u32 {
    if !handles.is_null() {
        // SAFETY: the title's array of `count` handles.
        push_all(unsafe { std::slice::from_raw_parts(handles, count as usize) });
    }
    // SAFETY: the title's call, passed on.
    unsafe { windows_sys::Win32::System::Threading::WaitForMultipleObjects(count, handles, all, timeout_ms) }
}

extern "system" fn WaitForMultipleObjectsEx(
    count: u32,
    handles: *const HANDLE,
    all: i32,
    timeout_ms: u32,
    alertable: i32,
) -> u32 {
    if !handles.is_null() {
        // SAFETY: as above.
        push_all(unsafe { std::slice::from_raw_parts(handles, count as usize) });
    }
    // SAFETY: the title's call, passed on.
    unsafe {
        windows_sys::Win32::System::Threading::WaitForMultipleObjectsEx(count, handles, all, timeout_ms, alertable)
    }
}

extern "system" fn SignalObjectAndWait(signal: HANDLE, wait: HANDLE, timeout_ms: u32, alertable: i32) -> u32 {
    if let Some(q) = adopted(signal) {
        // Set it as the title's SetEvent would, then let the system see it.
        user_set(signal, q);
        push(signal, q);
    }
    push_all(&[wait]);
    // SAFETY: the title's call, passed on; a set of `signal` the count
    // already handed on is set again, which an event allows.
    unsafe { windows_sys::Win32::System::Threading::SignalObjectAndWait(signal, wait, timeout_ms, alertable) }
}

pub(crate) fn module() -> HleModule {
    let mut exports = vec![hle_export!(Sleep)];
    // The wait hooks only when asked for: polls answered here, or polling
    // before a block.
    if wait_spin_us() != 0 || quick_polls() || user_events() {
        exports.push(hle_export!(WaitForSingleObject));
        exports.push(hle_export!(WaitForSingleObjectEx));
        report_waits();
    }
    if user_events() {
        exports.push(hle_export!(ResetEvent));
        exports.push(hle_export!(CloseHandle));
        exports.push(hle_export!(WaitForMultipleObjects));
        exports.push(hle_export!(WaitForMultipleObjectsEx));
        exports.push(hle_export!(SignalObjectAndWait));
    }
    if quick_polls() || user_events() {
        exports.push(hle_export!(SetEvent));
        exports.push(hle_export!(PulseEvent));
        exports.push(hle_export!(ReleaseSemaphore));
        exports.push(hle_export!(ReleaseMutex));
        exports.push(hle_export!(CreateEventW));
        exports.push(hle_export!(CreateEventExW));
        exports.push(hle_export!(CreateSemaphoreW));
        exports.push(hle_export!(CreateSemaphoreExW));
    }

    HleModule {
        name: "waits",
        dlls: &["kernel32.dll", "kernelbase.dll", "api-ms-win-core-synch-*"],
        exports,
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use windows_sys::Win32::Foundation::{CloseHandle, WAIT_OBJECT_0, WAIT_TIMEOUT};
    use windows_sys::Win32::System::Threading::{
        CreateEventW, CreateMutexW, ReleaseMutex, SetEvent,
    };

    /// A user-mode event: a set is taken once, a timeout gives its
    /// commitment back, a committed waiter on another thread is woken, and a
    /// set handed on is seen by a plain system wait.
    #[test]
    fn a_user_mode_event_keeps_auto_reset_semantics() {
        // SAFETY: plain object calls on an event of this test's own.
        unsafe {
            let event = CreateEventW(std::ptr::null(), 0, 0, std::ptr::null());
            let q = slot(event).expect("a kept handle");
            assert!(adopt(event, q).is_some(), "an auto-reset event is taken");
            let sys = |t: u32| host_wait_for_single_object(event, t);
            assert_eq!(user_wait(q, 0, sys), WAIT_TIMEOUT);
            user_set(event, q);
            user_set(event, q);
            // Two sets of an auto-reset event are one.
            assert_eq!(user_wait(q, 0, sys), WAIT_OBJECT_0);
            assert_eq!(user_wait(q, 0, sys), WAIT_TIMEOUT);
            assert_eq!(user_wait(q, 5, sys), WAIT_TIMEOUT);
            assert_eq!(q.count.load(Ordering::Acquire), 0, "the timed-out waiter gave its commitment back");
            let h = event as usize;
            let waiter = std::thread::spawn(move || {
                let q = slot(h as HANDLE).unwrap();
                user_wait(q, 5_000, |t| host_wait_for_single_object(h as HANDLE, t))
            });
            while q.count.load(Ordering::Acquire) >= 0 {
                std::thread::yield_now();
            }
            user_set(event, q);
            assert_eq!(waiter.join().unwrap(), WAIT_OBJECT_0);
            assert_eq!(q.count.load(Ordering::Acquire), 0);
            user_set(event, q);
            push(event, q);
            assert_eq!(host_wait_for_single_object(event, 0), WAIT_OBJECT_0, "a set handed on is the system's");
            assert_eq!(q.count.load(Ordering::Acquire), 0);
            super::CloseHandle(event);
        }
    }

    /// A poll answered here never hides a signal the title made through us,
    /// and one made by anything else is seen once the window has passed.
    #[test]
    fn a_quick_poll_never_hides_a_signal_for_long() {
        // SAFETY: plain object calls on an event of this test's own.
        unsafe {
            let event = CreateEventW(std::ptr::null(), 0, 0, std::ptr::null());
            let q = slot(event).expect("a kept handle");
            let poll = |h: HANDLE| quick_poll(q, || host_wait_for_single_object(h, 0));
            assert_eq!(poll(event), WAIT_TIMEOUT);
            // Through the title's export: seen at once.
            super::SetEvent(event);
            assert_eq!(poll(event), WAIT_OBJECT_0);
            assert_eq!(poll(event), WAIT_TIMEOUT);
            // Behind our back: seen after the window at the latest.
            SetEvent(event);
            std::thread::sleep(QUICK_WINDOW * 2);
            assert_eq!(poll(event), WAIT_OBJECT_0);
            CloseHandle(event);
        }
    }

    #[test]
    fn spin_setting_is_off_by_default_and_bounded() {
        assert_eq!(parse_wait_spin_us(None), 0);
        assert_eq!(parse_wait_spin_us(Some("0")), 0);
        assert_eq!(parse_wait_spin_us(Some(" 50 ")), 50);
        assert_eq!(parse_wait_spin_us(Some("200")), 200);
        assert_eq!(parse_wait_spin_us(Some("201")), MAX_WAIT_SPIN_US);
        assert_eq!(parse_wait_spin_us(Some("not-a-number")), 0);
    }

    #[test]
    fn signaled_poll_result_is_returned_without_a_second_wait() {
        let mut calls = Vec::new();
        let result = wait_with_spin(100, 50, |timeout| {
            calls.push(timeout);
            WAIT_OBJECT_0
        });

        assert_eq!(result, WAIT_OBJECT_0);
        assert_eq!(calls, [0]);
    }

    #[test]
    fn zero_timeout_is_not_extended_by_the_spin_window() {
        let mut calls = Vec::new();
        let result = wait_with_spin(0, 50, |timeout| {
            calls.push(timeout);
            WAIT_TIMEOUT
        });

        assert_eq!(result, WAIT_TIMEOUT);
        assert_eq!(calls, [0]);
    }

    #[test]
    fn disabled_spin_uses_the_original_timeout_once() {
        let mut calls = Vec::new();
        let result = wait_with_spin(17, 0, |timeout| {
            calls.push(timeout);
            WAIT_TIMEOUT
        });

        assert_eq!(result, WAIT_TIMEOUT);
        assert_eq!(calls, [17]);
    }

    #[test]
    fn final_wait_keeps_the_callers_original_timeout() {
        for original_timeout in [17, u32::MAX] {
            let mut calls = Vec::new();
            let result = wait_with_spin(original_timeout, 1, |timeout| {
                calls.push(timeout);
                if timeout == 0 {
                    WAIT_TIMEOUT
                } else {
                    WAIT_OBJECT_0
                }
            });

            assert_eq!(result, WAIT_OBJECT_0);
            assert_eq!(calls.first(), Some(&0));
            assert_eq!(calls.last(), Some(&original_timeout));
        }
    }

    #[test]
    fn non_timeout_statuses_are_returned_without_retrying() {
        for status in [0x80, u32::MAX] {
            let mut calls = 0;
            let result = wait_with_spin(17, 50, |_| {
                calls += 1;
                status
            });

            assert_eq!(result, status);
            assert_eq!(calls, 1);
        }
    }

    #[test]
    fn alertable_waits_bypass_polling() {
        let mut calls = Vec::new();
        let result = wait_ex_with_spin(17, 50, 1, |timeout, alertable| {
            calls.push((timeout, alertable));
            WAIT_TIMEOUT
        });

        assert_eq!(result, WAIT_TIMEOUT);
        assert_eq!(calls, [(17, 1)]);
    }

    #[test]
    fn auto_reset_event_poll_consumes_the_signal_exactly_once() {
        // SAFETY: create and close an event owned by this test.
        let event = unsafe { CreateEventW(std::ptr::null(), 0, 0, std::ptr::null()) };
        assert!(!event.is_null());
        // SAFETY: event is valid and owned by this test.
        assert_ne!(unsafe { SetEvent(event) }, 0);

        let result = wait_ex_with_spin(u32::MAX, 50, 0, |timeout, alertable| unsafe {
            host_wait_for_single_object_ex(event, timeout, alertable)
        });
        assert_eq!(result, WAIT_OBJECT_0);

        // The successful poll was the caller's wait and consumed the auto-reset
        // signal; it must not be consumed a second time.
        // SAFETY: event remains valid until CloseHandle below.
        assert_eq!(
            unsafe { host_wait_for_single_object(event, 0) },
            WAIT_TIMEOUT
        );
        // SAFETY: close the handle created above.
        assert_ne!(unsafe { CloseHandle(event) }, 0);
    }

    #[test]
    fn abandoned_mutex_result_is_returned_and_ownership_is_granted_once() {
        // SAFETY: create and close a mutex owned by this test.
        let mutex = unsafe { CreateMutexW(std::ptr::null(), 0, std::ptr::null()) };
        assert!(!mutex.is_null());

        let mutex_handle = mutex as usize;
        let owner = std::thread::spawn(move || {
            // SAFETY: the parent keeps the mutex handle open until this thread joins.
            assert_eq!(
                unsafe { host_wait_for_single_object(mutex_handle as HANDLE, u32::MAX) },
                WAIT_OBJECT_0
            );
            // Exiting while owning the mutex deliberately makes it abandoned.
        });
        owner.join().expect("mutex owner thread");

        let mut calls = Vec::new();
        let result = wait_ex_with_spin(1_000, 50, 0, |timeout, alertable| {
            calls.push(timeout);
            // SAFETY: the mutex remains valid and is not owned by another thread.
            unsafe { host_wait_for_single_object_ex(mutex, timeout, alertable) }
        });

        assert_eq!(result, 0x80); // WAIT_ABANDONED_0
        assert_eq!(calls, [0]);
        // SAFETY: WAIT_ABANDONED granted ownership to this thread.
        assert_ne!(unsafe { ReleaseMutex(mutex) }, 0);
        // SAFETY: close the mutex created above.
        assert_ne!(unsafe { CloseHandle(mutex) }, 0);
    }

    #[test]
    fn signal_after_the_spin_window_is_seen_by_the_final_wait() {
        // SAFETY: create an event shared with the signaling test thread.
        let event = unsafe { CreateEventW(std::ptr::null(), 0, 0, std::ptr::null()) };
        assert!(!event.is_null());

        let signal_handle = event as usize;
        let signaler = std::thread::spawn(move || {
            std::thread::sleep(Duration::from_millis(5));
            // SAFETY: the parent keeps the event alive until this thread joins.
            assert_ne!(unsafe { SetEvent(signal_handle as HANDLE) }, 0);
        });

        let result = wait_ex_with_spin(1_000, 50, 0, |timeout, alertable| unsafe {
            host_wait_for_single_object_ex(event, timeout, alertable)
        });
        assert_eq!(result, WAIT_OBJECT_0);
        signaler.join().expect("event signaler thread");

        // SAFETY: close the handle created above after the signaler has joined.
        assert_ne!(unsafe { CloseHandle(event) }, 0);
    }
}
