//! The graphics driver's shader compiler threads in this process
//! (Squeegeeta): NVIDIA's are named "D3D Background Thread <n>".
//!
//! A profile of the open world on a 6-core PC (12 logical) showed four of
//! them running NVIDIA's compiler (`nvgpucomp64.dll`) at about 1.7 cores
//! for the whole session while the title's threads wanted every core. Every
//! 30 s the log gets how much processor time they took since the last line
//! (`driver compile:`), so it can be told whether that work ends after the
//! start or goes on. `LARP_DRIVER_COMPILE_PRIORITY=low` (or `idle`) puts
//! them below the title's threads (`below normal` or `lowest`), so the
//! compiling takes what the title leaves; `normal` or unset leaves them.

use std::collections::HashMap;
use std::time::Duration;

use windows_sys::Win32::Foundation::{CloseHandle, FILETIME, HANDLE};
use windows_sys::Win32::System::Threading::{
    GetThreadPriority, GetThreadTimes, OpenThread, SetThreadPriority, THREAD_PRIORITY_BELOW_NORMAL,
    THREAD_PRIORITY_LOWEST, THREAD_QUERY_INFORMATION, THREAD_SET_INFORMATION,
};

use crate::crash::locate;
use crate::stacks::{name_of, other_threads, start_of};

/// Title threads whose start routine is the layer's wrapper (`larp-hle`'s
/// `fpmode`): their start address is ours, so they say so here.
static WRAPPED_TITLE: std::sync::Mutex<Vec<u32>> = std::sync::Mutex::new(Vec::new());

/// Called on a title thread started through a wrapper of the layer, so the
/// title's processor time counts it.
pub fn title_thread_wrapped() {
    // SAFETY: no arguments; the calling thread's id.
    let id = unsafe { windows_sys::Win32::System::Threading::GetCurrentThreadId() };
    WRAPPED_TITLE.lock().unwrap_or_else(|e| e.into_inner()).push(id);
}

fn wrapped_title(id: u32) -> bool {
    WRAPPED_TITLE.lock().unwrap_or_else(|e| e.into_inner()).contains(&id)
}

/// How often new threads are looked for, and how often the log is written.
const LOOK: Duration = Duration::from_secs(5);
const SAY_EVERY: u32 = 6;

fn cpu(thread: HANDLE) -> u64 {
    let (kernel, user) = times(thread);
    kernel + user
}

/// A thread's kernel and user processor time, 100 ns.
fn times(thread: HANDLE) -> (u64, u64) {
    // SAFETY: zeroed is a valid FILETIME, and the call writes them.
    let mut t: [FILETIME; 4] = unsafe { std::mem::zeroed() };
    let [a, b, c, d] = &mut t;
    // SAFETY: an open thread; the pointers are to the structures above.
    unsafe { GetThreadTimes(thread, a, b, c, d) };
    let of = |f: &FILETIME| u64::from(f.dwHighDateTime) << 32 | u64::from(f.dwLowDateTime);
    (of(&t[2]), of(&t[3]))
}

/// Squeegeeta: every 30 s, the processor time of the threads the title's
/// image started, kernel and user apart (`title threads:`). In an
/// open-world profile the title's job workers took ~31 % of a core each
/// while 91-96 % of their samples stood in `NtWaitForSingleObject`.
struct TitleThreads {
    /// id -> (handle, kernel, user at the last line); ids looked at that are no title thread.
    known: HashMap<u32, (HANDLE, u64, u64)>,
    others: std::collections::HashSet<u32>,
    /// Every thread of the process: id -> (handle, cycles at the last line,
    /// what it is: its name, else where it started).
    cycles: HashMap<u32, (HANDLE, u64, String)>,
}

/// The processor cycles a thread has used (`QueryThreadCycleTime`): exact,
/// where `GetThreadTimes` counts whole clock ticks (~15.6 ms), which misreads
/// threads that run in short bursts thousands of times a second.
fn cycles(thread: HANDLE) -> u64 {
    let mut c = 0u64;
    // SAFETY: an open thread; writes `c`.
    unsafe { windows_sys::Win32::System::WindowsProgramming::QueryThreadCycleTime(thread, &mut c) };
    c
}

/// The processor's cycles per second, measured once over 200 ms.
fn cycles_per_second() -> f64 {
    static RATE: std::sync::OnceLock<f64> = std::sync::OnceLock::new();
    *RATE.get_or_init(|| {
        let mut a = 0u64;
        let mut b = 0u64;
        // SAFETY: plain counters of this thread.
        unsafe {
            let me = windows_sys::Win32::System::Threading::GetCurrentThread();
            windows_sys::Win32::System::WindowsProgramming::QueryThreadCycleTime(me, &mut a);
            let t = std::time::Instant::now();
            while t.elapsed() < Duration::from_millis(200) {
                std::hint::spin_loop();
            }
            windows_sys::Win32::System::WindowsProgramming::QueryThreadCycleTime(me, &mut b);
            (b - a) as f64 / t.elapsed().as_secs_f64()
        }
    })
}

impl TitleThreads {
    fn look(&mut self) {
        for id in other_threads() {
            if let std::collections::hash_map::Entry::Vacant(e) = self.cycles.entry(id) {
                // SAFETY: opens a thread of our own process; kept open while watched.
                let handle = unsafe { OpenThread(THREAD_QUERY_INFORMATION, 0, id) };
                if !handle.is_null() {
                    let name = name_of(handle);
                    let what = if !name.is_empty() {
                        name
                    } else if wrapped_title(id) {
                        "larp-image (title thread)".to_owned()
                    } else {
                        locate(start_of(handle))
                    };
                    e.insert((handle, cycles(handle), what));
                }
            }
            if self.known.contains_key(&id) || self.others.contains(&id) {
                continue;
            }
            // SAFETY: opens a thread of our own process; kept open while watched.
            let handle = unsafe { OpenThread(THREAD_QUERY_INFORMATION, 0, id) };
            if handle.is_null() {
                self.others.insert(id);
                continue;
            }
            if !wrapped_title(id) && !locate(start_of(handle)).starts_with("larp-image") {
                // SAFETY: opened above.
                unsafe { CloseHandle(handle) };
                self.others.insert(id);
                continue;
            }
            let (k, u) = times(handle);
            self.known.insert(id, (handle, k, u));
        }
    }

    fn say(&mut self, span: u64) {
        let (mut kernel, mut user) = (0u64, 0u64);
        for (handle, k0, u0) in self.known.values_mut() {
            let (k, u) = times(*handle);
            kernel += k.saturating_sub(*k0);
            user += u.saturating_sub(*u0);
            (*k0, *u0) = (k, u);
        }
        let cores = |t: u64| format!("{:.2}", t as f64 / 1e7 / span as f64);
        // By cycles: every thread, the busiest named, and by group.
        let rate = cycles_per_second() * span as f64;
        let mut by: Vec<(u64, String, u32)> = self
            .cycles
            .iter_mut()
            .map(|(id, (h, last, what))| {
                let now = cycles(*h);
                let used = now.saturating_sub(*last);
                *last = now;
                (used, what.clone(), *id)
            })
            .collect();
        by.sort_unstable_by_key(|a| std::cmp::Reverse(a.0));
        let group = |w: &str| -> &'static str {
            if w.starts_with("larp-image") {
                "title"
            } else if w.starts_with("D3D") || w.starts_with("nv") {
                "driver"
            } else {
                "larp and the rest"
            }
        };
        let mut groups: HashMap<&'static str, u64> = HashMap::new();
        for (used, what, _) in &by {
            *groups.entry(group(what)).or_default() += used;
        }
        let top: Vec<String> = by
            .iter()
            .take(12)
            .map(|(used, what, id)| format!("{id} {} {:.2}", what.chars().take(40).collect::<String>(), *used as f64 / rate))
            .collect();
        tracing::info!(
            title = format!("{:.2}", groups.get("title").copied().unwrap_or(0) as f64 / rate),
            driver = format!("{:.2}", groups.get("driver").copied().unwrap_or(0) as f64 / rate),
            rest = format!("{:.2}", groups.get("larp and the rest").copied().unwrap_or(0) as f64 / rate),
            cycles_per_s = cycles_per_second() as u64,
            "threads by processor cycles (cores) in the last {span} s; the busiest: {}",
            top.join("; ")
        );
        tracing::info!(
            threads = self.known.len(),
            kernel_cores = cores(kernel),
            user_cores = cores(user),
            "title threads: the processor time of the threads the title started in the last {span} s, kernel and user"
        );
    }
}

/// What `LARP_DRIVER_COMPILE_PRIORITY` asks for: a thread priority, or none.
fn asked(value: Option<&str>) -> Option<i32> {
    match value?.trim().to_ascii_lowercase().as_str() {
        "low" | "below" | "below normal" => Some(THREAD_PRIORITY_BELOW_NORMAL),
        "idle" | "lowest" => Some(THREAD_PRIORITY_LOWEST),
        _ => None,
    }
}

/// Starts the thread that watches (and, if asked, lowers) the driver's
/// compiler threads. Call once, before the title runs.
pub fn watch_driver_threads() {
    let priority = asked(std::env::var("LARP_DRIVER_COMPILE_PRIORITY").ok().as_deref());
    // Squeegeeta (12-23): the title's threads' processor time (every thread opened and kept, read every 30 s) only
    // for a measured session: `LARP_THREAD_REPORT=1`, or while a profile is asked for (`LARP_PROFILE`). Opening and
    // watching every thread of the process is what debuggers and injectors do, and behaviour-based antivirus
    // watches for it; the driver's compiler threads are still found and lowered either way.
    let report = std::env::var("LARP_THREAD_REPORT").is_ok_and(|v| v.trim() == "1") || std::env::var_os("LARP_PROFILE").is_some();
    tracing::info!(report, "threads: the title's processor time every 30 s (LARP_THREAD_REPORT=1, or with a profile)");
    let _ = std::thread::Builder::new().name("larp-driver-watch".into()).spawn(move || {
        // id -> (handle, processor time at the last line)
        let mut known: HashMap<u32, (HANDLE, u64)> = HashMap::new();
        let mut seen: Vec<u32> = Vec::new();
        let mut round = 0u32;
        let mut title =
            TitleThreads { known: HashMap::new(), others: std::collections::HashSet::new(), cycles: HashMap::new() };
        loop {
            std::thread::sleep(LOOK);
            if report {
                title.look();
            }
            for id in other_threads() {
                if known.contains_key(&id) || seen.contains(&id) {
                    continue;
                }
                seen.push(id);
                // SAFETY: opens a thread of our own process; kept open while watched.
                let handle = unsafe { OpenThread(THREAD_QUERY_INFORMATION | THREAD_SET_INFORMATION, 0, id) };
                if handle.is_null() {
                    continue;
                }
                if !name_of(handle).starts_with("D3D Background Thread") {
                    // SAFETY: opened above.
                    unsafe { CloseHandle(handle) };
                    continue;
                }
                if let Some(p) = priority {
                    // SAFETY: an open thread of ours.
                    let was = unsafe { GetThreadPriority(handle) };
                    if was > p {
                        // SAFETY: as above.
                        unsafe { SetThreadPriority(handle, p) };
                    }
                }
                known.insert(id, (handle, cpu(handle)));
            }
            round += 1;
            if report && round.is_multiple_of(SAY_EVERY) {
                title.say((LOOK * SAY_EVERY).as_secs());
            }
            if round.is_multiple_of(SAY_EVERY) && !known.is_empty() {
                let mut ms = 0;
                for (handle, last) in known.values_mut() {
                    let now = cpu(*handle);
                    ms += now.saturating_sub(*last) / 10_000;
                    *last = now;
                }
                let span = (LOOK * SAY_EVERY).as_secs();
                tracing::info!(
                    threads = known.len(),
                    cpu_ms = ms,
                    cores = format!("{:.2}", ms as f64 / 1000.0 / span as f64),
                    lowered = priority.is_some(),
                    "driver compile: the graphics driver's compiler threads in the last {span} s"
                );
            }
        }
    });
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn the_priority_is_read_or_left() {
        assert_eq!(asked(Some(" Low ")), Some(THREAD_PRIORITY_BELOW_NORMAL));
        assert_eq!(asked(Some("idle")), Some(THREAD_PRIORITY_LOWEST));
        assert_eq!(asked(Some("normal")), None);
        assert_eq!(asked(None), None);
    }
}
