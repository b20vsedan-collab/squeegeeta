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
use std::sync::atomic::{AtomicU8, AtomicU64, Ordering};
use std::time::{Duration, Instant};

use windows_sys::Win32::Foundation::{HANDLE, WAIT_TIMEOUT};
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
    // SAFETY: plain wait.
    larp_gpu::framewaits::title_sleep(place, ms, || unsafe {
        windows_sys::Win32::System::Threading::Sleep(ms)
    });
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
}

static QUICK: [Quick; QUICK_SLOTS] = [const {
    Quick {
        sets: AtomicU64::new(0),
        cleared_at: AtomicU64::new(u64::MAX),
        checked: AtomicU64::new(0),
        kind: AtomicU8::new(0),
    }
}; QUICK_SLOTS];

/// The kinds of object the title's blocking waits are counted by.
const KINDS: [&str; 4] = ["other", "auto-reset event", "manual-reset event", "semaphore"];
/// A blocking wait that came back within this was not slept.
const AT_ONCE: Duration = Duration::from_micros(20);
/// Per kind: blocking waits back at once, slept then woken, timed out;
/// signals the title gave (counted at our exports).
static BLOCKING_BY: [[AtomicU64; 4]; 4] = [const { [const { AtomicU64::new(0) }; 4] }; 4];

fn kind_of(handle: HANDLE) -> usize {
    slot(handle).map_or(0, |q| usize::from(q.kind.load(Ordering::Relaxed)))
}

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
    if timeout_ms != 0 {
        count(BLOCKING);
        let began = Instant::now();
        let r = wait_with_spin(timeout_ms, wait_spin_us(), wait);
        let how = if r == WAIT_TIMEOUT { 2 } else if began.elapsed() < AT_ONCE { 0 } else { 1 };
        BLOCKING_BY[kind_of(handle)][how].fetch_add(1, Ordering::Relaxed);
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

/// The title's WaitForSingleObject.
extern "system" fn WaitForSingleObject(handle: HANDLE, timeout_ms: u32) -> u32 {
    title_wait(handle, timeout_ms, |timeout| unsafe { host_wait_for_single_object(handle, timeout) })
}

/// The title's WaitForSingleObjectEx; alertable waits go straight through.
extern "system" fn WaitForSingleObjectEx(handle: HANDLE, timeout_ms: u32, alertable: i32) -> u32 {
    if alertable != 0 {
        count(ALERTABLE);
        return wait_ex_with_spin(timeout_ms, wait_spin_us(), alertable, |timeout, alertable| unsafe {
            host_wait_for_single_object_ex(handle, timeout, alertable)
        });
    }
    title_wait(handle, timeout_ms, |timeout| unsafe { host_wait_for_single_object_ex(handle, timeout, 0) })
}

extern "system" fn SetEvent(handle: HANDLE) -> i32 {
    // SAFETY: the title's call, passed on.
    let r = unsafe { windows_sys::Win32::System::Threading::SetEvent(handle) };
    signalled(handle);
    r
}

extern "system" fn PulseEvent(handle: HANDLE) -> i32 {
    // SAFETY: the title's call, passed on.
    let r = unsafe { windows_sys::Win32::System::Threading::PulseEvent(handle) };
    signalled(handle);
    r
}

extern "system" fn ReleaseSemaphore(handle: HANDLE, count: i32, previous: *mut i32) -> i32 {
    // SAFETY: the title's call, passed on with its pointer.
    let r = unsafe { windows_sys::Win32::System::Threading::ReleaseSemaphore(handle, count, previous) };
    signalled(handle);
    r
}

extern "system" fn ReleaseMutex(handle: HANDLE) -> i32 {
    // SAFETY: the title's call, passed on.
    let r = unsafe { windows_sys::Win32::System::Threading::ReleaseMutex(handle) };
    signalled(handle);
    r
}

pub(crate) fn module() -> HleModule {
    let mut exports = vec![hle_export!(Sleep)];
    // The wait hooks only when asked for: polls answered here, or polling
    // before a block.
    if wait_spin_us() != 0 || quick_polls() {
        exports.push(hle_export!(WaitForSingleObject));
        exports.push(hle_export!(WaitForSingleObjectEx));
        report_waits();
    }
    if quick_polls() {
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
