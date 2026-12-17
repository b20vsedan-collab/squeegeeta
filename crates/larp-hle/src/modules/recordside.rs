//! `LARP_RECORD_SIDE=priority|report` (off unless set; unset, `0` or empty:
//! nothing of this runs, no behaviour change): the priority of the title's
//! recording side against its job pools.
//!
//! The title asks highest for its job workers (pools 0 to 3), above normal
//! for its render thread and normal for its recording threads (main and
//! submit time critical). On a full 6-core processor (the title's threads
//! use 8-9 of the 12 logical processors) the ~20 job workers then starve
//! the threads that record each frame.
//!
//! - `priority`: the render thread and the recording threads at the job
//!   pools' level (highest), set at their creation (before they run) and
//!   held at every later `SetThreadPriority` of the title on them (a call
//!   asking another level is counted, and given highest).
//! - `report`: the threads are sorted and counted, nothing is changed.
//!
//! Either way a `record side:` line every 30 s: each class of title thread
//! with its count, the base priorities its live threads have now, and the
//! title's priority calls on it.
//!
//! Ported from GIMZZY's larp V4 (`crates/larp-hle/src/modules/recordside.rs`,
//! its `priority` part only, no core reservation; Modifications Copyright
//! (C) 2026 GIMZZY, GPL-3.0-or-later; source as mirrored by XSEmu,
//! GimzzyLarpV4-Src.zip, SHA-256 ef2dbbd7...). Adapted to this fork: the
//! title's entries from `larp_game::hooks` (`TitleThreads`), its threads
//! sorted in `placement`'s `CreateThread`, `SetThreadPriority` taken only
//! while the switch is set.
//!
//! How a thread is told apart: every title thread of the frame is created
//! by one function that hands `CreateThread` the same start (a trampoline)
//! and a block {entry, argument, ...}; the entry names the thread (render,
//! recording, submit, job worker), and a job worker's argument is its
//! record, whose pool (+8) holds the pool's number (+0x10).
#![allow(non_snake_case)]
#![allow(clippy::not_unsafe_ptr_arg_deref)]

use std::collections::{BTreeMap, HashMap};
use std::ffi::c_void;
use std::sync::atomic::AtomicU64;
use std::sync::atomic::Ordering::Relaxed;
use std::sync::{Mutex, OnceLock};

use crate::modules::files::host;

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
enum Mode {
    Off,
    Report,
    Priority,
}

fn parse(value: Option<&str>) -> Result<Mode, String> {
    match value.map(str::trim) {
        None | Some("") | Some("0") => Ok(Mode::Off),
        Some(v) if v.eq_ignore_ascii_case("report") => Ok(Mode::Report),
        Some(v) if v.eq_ignore_ascii_case("priority") => Ok(Mode::Priority),
        Some(other) => Err(other.to_owned()),
    }
}

fn mode() -> Mode {
    static MODE: OnceLock<Mode> = OnceLock::new();
    *MODE.get_or_init(|| {
        parse(std::env::var("LARP_RECORD_SIDE").ok().as_deref()).unwrap_or_else(|other| {
            tracing::warn!(
                "record side: LARP_RECORD_SIDE={other} is neither priority nor report; off"
            );
            Mode::Off
        })
    })
}

/// Whether the switch is set.
pub(crate) fn on() -> bool {
    mode() != Mode::Off
}

/// Whether it is set and the title's threads are known ([`install`]): the
/// title's new threads are then sorted.
pub(crate) fn active() -> bool {
    TITLE.get().is_some()
}

fn mode_text() -> &'static str {
    match mode() {
        Mode::Off => "unset",
        Mode::Report => "report",
        Mode::Priority => "priority",
    }
}

const THREAD_PRIORITY_HIGHEST: i32 = 2;
const THREAD_PRIORITY_TIME_CRITICAL: i32 = 15;

/// Squeegeeta, `LARP_RECORD_SIDE_LEVEL=highest|time_critical` (default
/// highest, the job pools' level): the level `priority` gives the render and
/// recording threads; time_critical puts them above the job pools. In one
/// open-world session's A/B (2026-12-08) highest against the title's own was
/// ~13 % faster at equal draws (39.9/44.1 against 46.0/50.3 ms at 5k/7k).
static LEVEL: std::sync::atomic::AtomicI32 = std::sync::atomic::AtomicI32::new(THREAD_PRIORITY_HIGHEST);

fn level_named(v: &str) -> Option<i32> {
    match v.trim().to_ascii_lowercase().as_str() {
        "highest" | "2" => Some(THREAD_PRIORITY_HIGHEST),
        "time_critical" | "time-critical" | "15" => Some(THREAD_PRIORITY_TIME_CRITICAL),
        _ => None,
    }
}

fn level_name(level: i32) -> &'static str {
    if level == THREAD_PRIORITY_TIME_CRITICAL { "time critical" } else { "highest" }
}
const THREAD_PRIORITY_ERROR_RETURN: i32 = 0x7fff_ffff;
const STILL_ACTIVE: u32 = 259;
const DUPLICATE_SAME_ACCESS: u32 = 2;

/// A title thread's class.
#[derive(Clone, Copy, PartialEq, Eq, Hash, Debug, PartialOrd, Ord)]
enum Class {
    Render,
    Recorder,
    Submit,
    Pool0,
    Pool1,
    PoolLow,
    Pool3,
    /// Another thread of the trampoline (audio, streaming, pollers...).
    Other,
    /// A thread a title image starts with its own start.
    Direct,
    /// A trampoline thread whose block could not be read, or a job worker
    /// of a pool number not known.
    Unknown,
}

const CLASSES: [Class; 10] = [
    Class::Render,
    Class::Recorder,
    Class::Submit,
    Class::Pool0,
    Class::Pool1,
    Class::PoolLow,
    Class::Pool3,
    Class::Other,
    Class::Direct,
    Class::Unknown,
];

impl Class {
    fn name(self) -> &'static str {
        match self {
            Class::Render => "render",
            Class::Recorder => "recording",
            Class::Submit => "submit",
            Class::Pool0 => "pool0",
            Class::Pool1 => "pool1",
            Class::PoolLow => "pool2 (low)",
            Class::Pool3 => "pool3",
            Class::Other => "other title",
            Class::Direct => "title direct",
            Class::Unknown => "unrecognised",
        }
    }

    /// What `priority` sets: the job pools' level.
    fn mapped(self) -> Option<i32> {
        matches!(self, Class::Render | Class::Recorder).then(|| LEVEL.load(Relaxed))
    }
}

/// The title's image and its thread entries, from [`install`].
struct Title {
    base: usize,
    t: larp_game::hooks::TitleThreads,
}
static TITLE: OnceLock<Title> = OnceLock::new();

/// Reads `N` bytes of this process at `at`, or `None` where they cannot be read.
fn read<const N: usize>(at: usize) -> Option<[u8; N]> {
    if at == 0 {
        return None;
    }
    let rpm = host!("kernel32.dll", "ReadProcessMemory": extern "system" fn(*mut c_void, *const c_void, *mut c_void, usize, *mut usize) -> i32);
    let mut buf = [0u8; N];
    let mut got = 0usize;
    (rpm(
        process(),
        at as *const c_void,
        buf.as_mut_ptr().cast(),
        N,
        &mut got,
    ) != 0
        && got == N)
        .then_some(buf)
}

fn read_usize(at: usize) -> Option<usize> {
    read::<8>(at).map(usize::from_le_bytes)
}

fn process() -> *mut c_void {
    host!("kernel32.dll", "GetCurrentProcess": extern "system" fn() -> *mut c_void)()
}

/// Takes the title's thread entries for the build with this hash, and
/// checks the trampoline's first bytes (as in the exe, or with its TLS
/// load redirected by the loader: `call thunk; nop4`). Without them the
/// switch says so and changes nothing.
pub fn install(blake3_hex: &str, base: usize) {
    if !on() {
        return;
    }
    let Some(t) = larp_game::hooks::hooks(blake3_hex).and_then(|h| h.title_threads) else {
        tracing::warn!(
            "record side (LARP_RECORD_SIDE={}): no title thread entries for this build; nothing changed",
            mode_text()
        );
        return;
    };
    let want = t.trampoline_bytes;
    let found = read::<21>(base + t.trampoline);
    let as_exe = |b: &[u8; 21]| b[..] == *want;
    let tls_redirected = |b: &[u8; 21]| {
        want.len() == 21
            && b[..5] == want[..5]
            && b[5] == 0xE8
            && b[10..14] == [0x0F, 0x1F, 0x40, 0x00]
            && b[14..] == want[14..]
    };
    match found {
        Some(b) if as_exe(&b) || tls_redirected(&b) => {}
        other => {
            tracing::warn!(
                "record side (LARP_RECORD_SIDE={}): the title's thread trampoline at title+{:#x} is {:02x?}, expected {want:02x?}; nothing changed",
                mode_text(),
                t.trampoline,
                other
            );
            return;
        }
    }
    if let Some(l) = std::env::var("LARP_RECORD_SIDE_LEVEL").ok().as_deref().and_then(level_named) {
        LEVEL.store(l, Relaxed);
    }
    let _ = TITLE.set(Title { base, t });
    tracing::info!(
        "record side (LARP_RECORD_SIDE={}): {}; a `record side:` line every 30 s",
        mode_text(),
        match mode() {
            Mode::Priority => {
                "the title's render and recording threads at the job pools' level (highest), set at their creation and held at the \
                 title's later SetThreadPriority calls"
            }
            _ => "the title's threads are sorted and counted; nothing is changed",
        }
    );
    cores();
    ab();
    cap_ab();
    let _ = std::thread::Builder::new()
        .name("larp-record-side".into())
        .spawn(|| {
            loop {
                std::thread::sleep(std::time::Duration::from_secs(30));
                tracing::info!("{}", line());
            }
        });
}

/// The class of a thread a title image creates with `start` and `parameter`.
fn classify(start: usize, parameter: usize) -> Class {
    let Some(title) = TITLE.get() else {
        return Class::Unknown;
    };
    let t = &title.t;
    if start != title.base + t.trampoline {
        return Class::Direct;
    }
    let Some(entry) = read_usize(parameter) else {
        return Class::Unknown;
    };
    match entry.wrapping_sub(title.base) {
        rva if rva == t.render => Class::Render,
        rva if rva == t.recorder => Class::Recorder,
        rva if rva == t.submit => Class::Submit,
        rva if rva == t.job_worker => {
            let pool = read_usize(parameter + 8)
                .and_then(|record| read_usize(record + 8))
                .and_then(|pool| read::<4>(pool + 0x10))
                .map(u32::from_le_bytes);
            match pool {
                Some(0) => Class::Pool0,
                Some(1) => Class::Pool1,
                Some(2) => Class::PoolLow,
                Some(3) => Class::Pool3,
                _ => Class::Unknown,
            }
        }
        _ => Class::Other,
    }
}

/// A thread sorted: its class, a handle of ours to read it, and whether
/// the title's call at its creation (`Thread_CreateWithPriorityAffinity`
/// sets the priority right after `CreateThread`) is yet to come.
struct Known {
    class: Class,
    handle: usize,
    creation_call: bool,
    /// The level the title last asked for it (normal until it asks).
    asked: i32,
}

/// Squeegeeta, `LARP_AB_RECORD_SIDE=<seconds>` (10-600, with
/// `LARP_RECORD_SIDE=priority`): an in-run A/B. Whether the mapped classes
/// get their level now; flipped every that many seconds, each flip applied
/// to every known render and recording thread (the level, or the title's own
/// last ask) and said in a `record side A/B:` line.
static AB_ON: std::sync::atomic::AtomicBool = std::sync::atomic::AtomicBool::new(true);

/// Squeegeeta, `LARP_RECORD_SIDE_CORES=<n>` (1-3, with `LARP_RECORD_SIDE`
/// set): the render, recording and submit threads on the host's last `n`
/// physical cores (both hardware threads of each, from the host's core map),
/// every other title thread on the rest. Unbound title threads otherwise
/// float over every processor (`placement` binds nothing on a host whose
/// cores are all alike). `LARP_AB_RECORD_SIDE_CORES=<seconds>` flips the
/// reservation on and off in one session (`record cores A/B:` lines).
static RESERVE: AtomicU64 = AtomicU64::new(0);
static ALL: AtomicU64 = AtomicU64::new(0);
static RESERVING: std::sync::atomic::AtomicBool = std::sync::atomic::AtomicBool::new(false);

fn recording_side(class: Class) -> bool {
    matches!(class, Class::Render | Class::Recorder | Class::Submit)
}

/// The mask `class` gets now (0: leave it).
fn mask_for(class: Class) -> u64 {
    let (reserve, all) = (RESERVE.load(Relaxed), ALL.load(Relaxed));
    if reserve == 0 || all == 0 {
        return 0;
    }
    if !RESERVING.load(Relaxed) {
        return all;
    }
    if recording_side(class) { reserve } else { all & !reserve }
}

fn set_mask(thread: *mut c_void, mask: u64) {
    if mask != 0 {
        host!("kernel32.dll", "SetThreadAffinityMask": extern "system" fn(*mut c_void, usize) -> usize)(
            thread,
            mask as usize,
        );
    }
}

/// Reads `LARP_RECORD_SIDE_CORES` and the host's cores; starts the A/B if asked.
fn cores() {
    let Some(n) = std::env::var("LARP_RECORD_SIDE_CORES")
        .ok()
        .and_then(|v| v.trim().parse::<usize>().ok())
        .filter(|n| (1..=3).contains(n))
    else {
        return;
    };
    let Ok(mut found) = super::placement::classed_cores() else {
        tracing::warn!("record side cores (LARP_RECORD_SIDE_CORES={n}): the host's cores are not known; nothing bound");
        return;
    };
    found.sort_unstable_by_key(|core| core.1.trailing_zeros());
    let all = found.iter().fold(0u64, |m, core| m | core.1);
    if found.len() < n + 2 {
        tracing::warn!("record side cores (LARP_RECORD_SIDE_CORES={n}): {} cores; too few to reserve {n}", found.len());
        return;
    }
    let reserve = found[found.len() - n..].iter().fold(0u64, |m, core| m | core.1);
    RESERVE.store(reserve, Relaxed);
    ALL.store(all, Relaxed);
    RESERVING.store(true, Relaxed);
    tracing::info!(
        "record side cores (LARP_RECORD_SIDE_CORES={n}): render, recording and submit threads on processors {reserve:#x}, the \
         title's other threads on {:#x} (of {all:#x})",
        all & !reserve
    );
    let Some(secs) = std::env::var("LARP_AB_RECORD_SIDE_CORES")
        .ok()
        .and_then(|v| v.trim().parse::<u64>().ok())
        .map(|s| s.clamp(10, 600))
    else {
        return;
    };
    let _ = std::thread::Builder::new()
        .name("larp-record-cores-ab".into())
        .spawn(move || {
            let mut on = true;
            loop {
                RESERVING.store(on, Relaxed);
                let mut applied = 0u32;
                {
                    let threads = THREADS.lock().unwrap_or_else(|e| e.into_inner());
                    for k in threads.iter().flat_map(|t| t.values()).filter(|k| k.handle != 0) {
                        set_mask(k.handle as *mut c_void, mask_for(k.class));
                        applied += 1;
                    }
                }
                tracing::info!(
                    on,
                    secs,
                    threads = applied,
                    "record cores A/B: {} for the next {secs} s",
                    if on { "recording side on its own cores" } else { "every thread on every processor" }
                );
                std::thread::sleep(std::time::Duration::from_secs(secs));
                on = !on;
            }
        });
}

fn raised() -> bool {
    mode() == Mode::Priority && AB_ON.load(Relaxed)
}

fn ab() {
    let Some(secs) = std::env::var("LARP_AB_RECORD_SIDE")
        .ok()
        .and_then(|v| v.trim().parse::<u64>().ok())
        .map(|s| s.clamp(10, 600))
    else {
        return;
    };
    if mode() != Mode::Priority {
        return;
    }
    // `LARP_AB_RECORD_SIDE_VS=<level>`: the halves are that level (on) and the
    // usual one (off), not the raised level and the title's own.
    let base = LEVEL.load(Relaxed);
    let vs = std::env::var("LARP_AB_RECORD_SIDE_VS").ok().as_deref().and_then(level_named);
    let _ = std::thread::Builder::new()
        .name("larp-record-side-ab".into())
        .spawn(move || {
            let mut on = true;
            loop {
                match vs {
                    Some(v) => LEVEL.store(if on { v } else { base }, Relaxed),
                    None => AB_ON.store(on, Relaxed),
                }
                let mut applied = 0u32;
                {
                    let threads = THREADS.lock().unwrap_or_else(|e| e.into_inner());
                    for k in threads.iter().flat_map(|t| t.values()) {
                        if let Some(level) = k.class.mapped()
                            && k.handle != 0
                        {
                            let to = if vs.is_some() || on { level } else { k.asked };
                            set_priority(k.handle as *mut c_void, to);
                            applied += 1;
                        }
                    }
                }
                tracing::info!(
                    on,
                    secs,
                    threads = applied,
                    "record side A/B: {} for the next {secs} s",
                    match (vs, on) {
                        (Some(_), _) => level_name(LEVEL.load(Relaxed)),
                        (None, true) => "raised",
                        (None, false) => "the title's own levels",
                    }
                );
                std::thread::sleep(std::time::Duration::from_secs(secs));
                on = !on;
            }
        });
}

static THREADS: Mutex<Option<HashMap<u32, Known>>> = Mutex::new(None);
static SEEN: [AtomicU64; 10] = [const { AtomicU64::new(0) }; 10];
static CALLS: [AtomicU64; 10] = [const { AtomicU64::new(0) }; 10];
/// The title's later calls asking a mapped class for another level (given highest).
static HELD: AtomicU64 = AtomicU64::new(0);
/// Must be zero: priority sets the host refused.
static REFUSED: AtomicU64 = AtomicU64::new(0);
/// The title's calls on threads not sorted (made before, or not by, its `CreateThread`).
static UNSORTED_CALLS: AtomicU64 = AtomicU64::new(0);

fn thread_id(thread: *mut c_void) -> u32 {
    host!("kernel32.dll", "GetThreadId": extern "system" fn(*mut c_void) -> u32)(thread)
}

fn set_priority(thread: *mut c_void, level: i32) -> i32 {
    host!("kernel32.dll", "SetThreadPriority": extern "system" fn(*mut c_void, i32) -> i32)(
        thread, level,
    )
}

/// From `placement`'s `CreateThread`, with the new thread still suspended:
/// sorts it, and under `priority` gives a mapped class its level before it
/// runs.
pub(crate) fn created(thread: *mut c_void, start: usize, parameter: usize) {
    let class = classify(start, parameter);
    let id = thread_id(thread);
    if id == 0 {
        return;
    }
    SEEN[class as usize].fetch_add(1, Relaxed);
    let duplicate = host!("kernel32.dll", "DuplicateHandle": extern "system" fn(*mut c_void, *mut c_void, *mut c_void, *mut *mut c_void, u32, i32, u32) -> i32);
    let mut handle: *mut c_void = std::ptr::null_mut();
    if duplicate(
        process(),
        thread,
        process(),
        &mut handle,
        0,
        0,
        DUPLICATE_SAME_ACCESS,
    ) == 0
    {
        handle = std::ptr::null_mut();
    }
    set_mask(thread, mask_for(class));
    if raised()
        && let Some(level) = class.mapped()
        && set_priority(thread, level) == 0
    {
        REFUSED.fetch_add(1, Relaxed);
    }
    let mut threads = THREADS.lock().unwrap_or_else(|e| e.into_inner());
    let old = threads.get_or_insert_with(HashMap::new).insert(
        id,
        Known {
            class,
            handle: handle as usize,
            creation_call: true,
            asked: 0,
        },
    );
    if let Some(old) = old.filter(|old| old.handle != 0) {
        host!("kernel32.dll", "CloseHandle": extern "system" fn(*mut c_void) -> i32)(
            old.handle as *mut c_void,
        );
    }
}

/// The title's `SetThreadPriority` (taken only while the switch is set):
/// counted by class; under `priority` a mapped class gets its level
/// whatever was asked.
pub extern "system" fn SetThreadPriority(thread: *mut c_void, asked: i32) -> i32 {
    // (Background mode begin/end is no level: as asked.)
    let level = !matches!(asked, 0x10000 | 0x20000);
    let id = thread_id(thread);
    let found = {
        let mut threads = THREADS.lock().unwrap_or_else(|e| e.into_inner());
        threads
            .as_mut()
            .and_then(|t| t.get_mut(&id))
            .map(|k| {
                if level {
                    k.asked = asked;
                }
                (k.class, std::mem::replace(&mut k.creation_call, false))
            })
    };
    let Some((class, creation)) = found else {
        UNSORTED_CALLS.fetch_add(1, Relaxed);
        return set_priority(thread, asked);
    };
    CALLS[class as usize].fetch_add(1, Relaxed);
    match class.mapped().filter(|_| raised() && level) {
        Some(p) => {
            if asked != p && !creation {
                HELD.fetch_add(1, Relaxed);
            }
            let done = set_priority(thread, p);
            if done == 0 {
                REFUSED.fetch_add(1, Relaxed);
            }
            done
        }
        None => {
            let floored = floored(class, asked).filter(|_| level);
            if floored.is_some() {
                FLOORED.fetch_add(1, Relaxed);
            }
            let to = floored.unwrap_or(asked);
            set_priority(thread, if level { capped(to) } else { to })
        }
    }
}

/// Squeegeeta (12-17, after Clancy a598869 / 31e1334, measured there on a 6-core PC: frames over 50 ms 13-28 %
/// with the title's priorities as asked, 2 % held): the title's asks of highest (and the levels only a realtime
/// class has) for its threads other than render and recording (job pools, others) held at above normal while
/// [`CAP_ON`]. On the console each such thread has cores set apart; on 12 hardware threads ~13 job workers at
/// highest take the processor from the render and recording threads a frame waits on (those stay raised).
/// Time critical (the title's mixer, submit thread, main thread) passes as asked. `LARP_TITLE_PRIORITY_CAP=1` on,
/// unset or `0` off; `LARP_AB_TITLE_CAP=<seconds>` flips it in the run (`title cap A/B:` lines).
static CAP_ON: std::sync::atomic::AtomicBool = std::sync::atomic::AtomicBool::new(false);
static CAP_READ: std::sync::Once = std::sync::Once::new();

fn capped(level: i32) -> i32 {
    CAP_READ.call_once(|| {
        let on = std::env::var("LARP_TITLE_PRIORITY_CAP").is_ok_and(|v| v.trim() == "1");
        CAP_ON.store(on, Relaxed);
        tracing::info!(on, "title priority cap (LARP_TITLE_PRIORITY_CAP): the title's highest asks held at above normal, render and recording threads left raised");
    });
    if CAP_ON.load(Relaxed) && (2..=14).contains(&level) { 1 } else { level }
}

/// What a thread of `class` that last asked `asked` runs at now, outside the mapped classes.
fn effective(class: Class, asked: i32) -> i32 {
    capped(floored(class, asked).unwrap_or(asked))
}

/// `LARP_AB_TITLE_CAP=<seconds>` (10-600): [`CAP_ON`] flipped every that many seconds, applied to every known
/// thread of the title outside the mapped classes, said in a `title cap A/B:` line.
fn cap_ab() {
    let Some(secs) = std::env::var("LARP_AB_TITLE_CAP").ok().and_then(|v| v.trim().parse::<u64>().ok()).map(|s| s.clamp(10, 600)) else {
        return;
    };
    let _ = capped(0);
    let _ = std::thread::Builder::new().name("larp-title-cap-ab".into()).spawn(move || {
        let mut on = true;
        loop {
            CAP_ON.store(on, Relaxed);
            let mut applied = 0u32;
            {
                let threads = THREADS.lock().unwrap_or_else(|e| e.into_inner());
                for k in threads.iter().flat_map(|t| t.values()) {
                    if k.class.mapped().is_none() && k.handle != 0 {
                        set_priority(k.handle as *mut c_void, effective(k.class, k.asked));
                        applied += 1;
                    }
                }
            }
            tracing::info!(on, secs, threads = applied, "title cap A/B: {} for the next {secs} s", if on { "held at above normal" } else { "as the title asks" });
            std::thread::sleep(std::time::Duration::from_secs(secs));
            on = !on;
        }
    });
}

/// Squeegeeta (12-12): the title's streaming and other background threads
/// (`Other`, `Direct`, the low job pool) that it sets below normal (lowest
/// or below normal) run at normal. On the console those threads still have
/// cores to themselves; on a 6-core PC whose 12 hardware threads the title
/// keeps busy, beneath ~20 render, recording and job threads at highest they
/// ran only when Windows' starvation boost let them (textures loading late
/// at speed). Idle-priority threads are left as asked.
/// `LARP_TITLE_PRIORITY_FLOOR=0` keeps every ask as it is.
static FLOORED: AtomicU64 = AtomicU64::new(0);

///
/// The title's order is kept (12-12, input felt laggier with the floor
/// alone): its threads asked normal, among them those that take input and
/// run the game, go above normal, so the background threads raised to
/// normal do not share their turns. `LARP_TITLE_PRIORITY_FLOOR=flat` raises
/// the background ones only.
fn floored(class: Class, asked: i32) -> Option<i32> {
    static MODE: std::sync::OnceLock<u8> = std::sync::OnceLock::new();
    let mode = *MODE.get_or_init(|| match std::env::var("LARP_TITLE_PRIORITY_FLOOR").as_deref().map(str::trim) {
        Ok("0") => 0,
        Ok("flat") => 1,
        _ => 2,
    });
    if mode == 0 || !matches!(class, Class::Other | Class::Direct | Class::PoolLow) {
        return None;
    }
    match asked {
        -2 | -1 => Some(0),
        0 if mode == 2 => Some(1),
        _ => None,
    }
}

/// The process's base priority (its class), and a thread's base priority
/// from its relative one.
fn class_base() -> i32 {
    match host!("kernel32.dll", "GetPriorityClass": extern "system" fn(*mut c_void) -> u32)(
        process(),
    ) {
        0x40 => 4,
        0x4000 => 6,
        0x8000 => 10,
        0x80 => 13,
        0x100 => 24,
        _ => 8,
    }
}

fn base_priority(class_base: i32, relative: i32) -> i32 {
    let realtime = class_base >= 16;
    match relative {
        15 => {
            if realtime {
                31
            } else {
                15
            }
        }
        -15 => {
            if realtime {
                16
            } else {
                1
            }
        }
        r => class_base + r,
    }
}

/// The line: per class, live/seen threads, their base priorities now
/// (priority x threads), the title's priority calls.
fn line() -> String {
    let exit_code = host!("kernel32.dll", "GetExitCodeThread": extern "system" fn(*mut c_void, *mut u32) -> i32);
    let get = host!("kernel32.dll", "GetThreadPriority": extern "system" fn(*mut c_void) -> i32);
    let base = class_base();
    let mut now: BTreeMap<Class, (u32, BTreeMap<i32, u32>)> = BTreeMap::new();
    {
        let threads = THREADS.lock().unwrap_or_else(|e| e.into_inner());
        for k in threads.iter().flat_map(|t| t.values()) {
            let handle = k.handle as *mut c_void;
            let mut code = 0u32;
            if handle.is_null() || exit_code(handle, &mut code) == 0 || code != STILL_ACTIVE {
                continue;
            }
            let entry = now.entry(k.class).or_default();
            entry.0 += 1;
            let p = get(handle);
            if p != THREAD_PRIORITY_ERROR_RETURN {
                *entry.1.entry(base_priority(base, p)).or_default() += 1;
            }
        }
    }
    let mut text = format!(
        "record side (LARP_RECORD_SIDE={}): class live/seen, prio = base priorities now (process class base {base}) as priority x threads, \
         calls = the title's SetThreadPriority calls",
        mode_text()
    );
    for class in CLASSES {
        let (seen, calls) = (
            SEEN[class as usize].load(Relaxed),
            CALLS[class as usize].load(Relaxed),
        );
        if seen == 0 && calls == 0 {
            continue;
        }
        let empty = (0, BTreeMap::new());
        let (live, prios) = now.get(&class).unwrap_or(&empty);
        let prios = if prios.is_empty() {
            "-".to_owned()
        } else {
            prios
                .iter()
                .map(|(p, n)| format!("{p}x{n}"))
                .collect::<Vec<_>>()
                .join(" ")
        };
        text.push_str(&format!(
            "; {} {live}/{seen}: prio {prios}, calls {calls}",
            class.name()
        ));
    }
    text.push_str(&format!(
        "; calls on unsorted threads {}; later calls held at highest {}; background asks below normal run at normal, normal ones above normal {}; must be zero: refused priority sets {}{}",
        UNSORTED_CALLS.load(Relaxed),
        HELD.load(Relaxed),
        FLOORED.load(Relaxed),
        REFUSED.load(Relaxed),
        if SEEN[Class::Render as usize].load(Relaxed) == 0 || SEEN[Class::Recorder as usize].load(Relaxed) == 0 {
            ", NOT WORKING: no render or recording thread sorted yet"
        } else {
            ""
        }
    ));
    text
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn values() {
        assert_eq!(parse(None), Ok(Mode::Off));
        assert_eq!(parse(Some(" ")), Ok(Mode::Off));
        assert_eq!(parse(Some("0")), Ok(Mode::Off));
        assert_eq!(parse(Some("priority")), Ok(Mode::Priority));
        assert_eq!(parse(Some("Report")), Ok(Mode::Report));
        assert!(parse(Some("1")).is_err());
    }

    #[test]
    fn base_priorities() {
        assert_eq!(base_priority(8, 2), 10);
        assert_eq!(base_priority(8, 0), 8);
        assert_eq!(base_priority(8, 15), 15);
        assert_eq!(base_priority(24, -15), 16);
    }
}
