//! `LARP_JOIN_WAKE=report|1|all` (off unless set; unset, `0` or empty:
//! nothing placed, behaviour unchanged): when the title's main thread enters
//! a task-graph join (`TaskGraph_WaitAndReset`, title+0x5098940 in build
//! 1.0.2.1) whose graph is not done, sleeping job workers are woken for the
//! work queued in their pools, instead of leaving that work to the workers
//! the title happened to signal.
//!
//! Ported from GIMZZY's larp V4 (`crates/larp-hle/src/joinwake.rs`;
//! Modifications Copyright (C) 2026 GIMZZY, GPL-3.0-or-later; source as
//! mirrored by XSEmu, GimzzyLarpV4-Src.zip, SHA-256 ef2dbbd7...). Adapted to
//! this fork: places from `larp_game::hooks` (`JobPools`), its own entry
//! hook on the join (GIMZZY shares one with its `LARP_GRAPH_NODES`), times
//! by `Instant`, counts every 30 s.
//!
//! Why (GIMZZY's notes): about 60 % of frame jumps were the main thread
//! parked 20-40 ms in a join whose last node *started* late. The title's
//! wake rule (`Job_PoolSignalPending` -> `Job_PoolWakeWorkers`) wakes
//! `min(ceil(weight / 16), workers) - (workers whose busy flag is set)`;
//! the flag is set at the `SetEvent`, so a worker Windows has not run yet
//! covers a queued job while others sleep, and nothing looks again while
//! the main thread waits.
//!
//! Values:
//! - `report`: nothing is woken; counts what the joins found (queued jobs,
//!   flag-clear workers), what `1` would wake, and how long joins lasted.
//! - `1`: at the join's start, for pools 0 and 1, the title's own wake loop
//!   is asked for `min(busy + queued, workers)` (it signals that less the
//!   busy ones, among workers whose flag is clear), and pool 0's demand
//!   above its workers goes to its linked pool (+0x28), where the title's
//!   own signal spills it. Nothing is woken when nothing is queued.
//! - `all`: every worker of pools 0 and 1 is asked for (a worker woken for
//!   nothing finds no job and sleeps again).
//! - `LARP_JOIN_WAKE_MS` (default 12, 1-1000): the mark the join lengths
//!   are counted under / over.
//!
//! Only the title's main thread acts (learned at its world join, by the
//! call's return address); joins made by job workers are not touched. No
//! job runs that would not, no order or dependency changes: only how many
//! of the same workers are awake when the main thread starts to wait.
//!
//! Every byte is compared before anything is written: the join's entry and
//! end (hooked), and the pool code the layout is read from (read only, the
//! wake loop whole, as it is called).

use std::sync::OnceLock;
use std::sync::atomic::Ordering::Relaxed;
use std::sync::atomic::{AtomicBool, AtomicU32, AtomicU64, AtomicUsize};
use std::time::{Duration, Instant};

use larp_loader::callhook::{self, Regs};

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
enum Mode {
    Off,
    Report,
    Queued,
    All,
}

impl Mode {
    fn text(self) -> &'static str {
        match self {
            Mode::Off => "0",
            Mode::Report => "report",
            Mode::Queued => "1",
            Mode::All => "all",
        }
    }
}

fn parse(value: Option<&str>) -> Result<Mode, String> {
    match value.map(str::trim) {
        None | Some("") | Some("0") => Ok(Mode::Off),
        Some(v) if v.eq_ignore_ascii_case("report") => Ok(Mode::Report),
        Some("1") => Ok(Mode::Queued),
        Some(v) if v.eq_ignore_ascii_case("all") => Ok(Mode::All),
        Some(other) => Err(other.to_owned()),
    }
}

static MODE: AtomicU32 = AtomicU32::new(0);
static BASE: AtomicUsize = AtomicUsize::new(0);
static POOLS: AtomicUsize = AtomicUsize::new(0);
static WAKE: AtomicUsize = AtomicUsize::new(0);
static MAIN_RETURN: AtomicU64 = AtomicU64::new(0);
static MAIN_TID: AtomicU32 = AtomicU32::new(0);
static MARK_MS: AtomicU64 = AtomicU64::new(12);
/// Pools 0 / 1 seen made (after that, one unreadable is counted).
static SEEN_MADE: [AtomicBool; 2] = [AtomicBool::new(false), AtomicBool::new(false)];
/// The main thread's open join: graph, start (ns since [`epoch`]), 1 if woken.
static OPEN: [AtomicU64; 3] = [AtomicU64::new(0), AtomicU64::new(0), AtomicU64::new(0)];

fn mode() -> Mode {
    match MODE.load(Relaxed) {
        1 => Mode::Report,
        2 => Mode::Queued,
        3 => Mode::All,
        _ => Mode::Off,
    }
}

/// Squeegeeta, `LARP_AB_JOIN_WAKE=<seconds>` (10-600): an in-run A/B. The
/// mode alternates between the one asked and `report` (counted, nothing
/// woken) every that many seconds, each change said in a `join wake A/B:`
/// line, so the frame lines of the two halves of one session (same route,
/// same scenes) can be set side by side. Comparisons between sessions of
/// different routes spread more than the 5-15 % being looked for.
fn ab(asked: Mode) {
    let Some(secs) = std::env::var("LARP_AB_JOIN_WAKE")
        .ok()
        .and_then(|v| v.trim().parse::<u64>().ok())
        .map(|s| s.clamp(10, 600))
    else {
        return;
    };
    let on = match asked {
        Mode::Queued => 2,
        Mode::All => 3,
        _ => return,
    };
    let _ = std::thread::Builder::new()
        .name("larp-join-wake-ab".into())
        .spawn(move || {
            let mut wake = true;
            loop {
                MODE.store(if wake { on } else { 1 }, Relaxed);
                tracing::info!(
                    on = wake,
                    secs,
                    "join wake A/B: {} for the next {secs} s",
                    if wake { "waking" } else { "report only (nothing woken)" }
                );
                std::thread::sleep(std::time::Duration::from_secs(secs));
                wake = !wake;
            }
        });
}

fn epoch() -> Instant {
    static EPOCH: OnceLock<Instant> = OnceLock::new();
    *EPOCH.get_or_init(Instant::now)
}

fn now_ns() -> u64 {
    epoch().elapsed().as_nanos() as u64
}

/// Counters (indices in [`c`]).
const N: usize = 18;
mod c {
    pub const JOINS: usize = 0;
    pub const QUEUED0: usize = 1;
    pub const QUEUED_ANY: usize = 2;
    pub const COULD_HELP: usize = 3;
    pub const WAKE_CALLS: usize = 4;
    pub const WOKEN0: usize = 5;
    pub const WOKEN1: usize = 6;
    pub const WOKEN_SPILL: usize = 7;
    pub const WOULD_WAKE: usize = 8;
    pub const UNDER_WOKE: usize = 9;
    pub const OVER_WOKE: usize = 10;
    pub const UNDER_NOT: usize = 11;
    pub const OVER_NOT: usize = 12;
    pub const NS: usize = 13;
    pub const ENDED: usize = 14;
    pub const BAD_POOL: usize = 15;
    pub const BAD_LINK: usize = 16;
    pub const NESTED: usize = 17;
}
static C: [AtomicU64; N] = [const { AtomicU64::new(0) }; N];
static LONGEST_NS: AtomicU64 = AtomicU64::new(0);
static BEFORE_MAIN: AtomicU64 = AtomicU64::new(0);

fn add(i: usize, n: u64) {
    C[i].fetch_add(n, Relaxed);
}

/// A pool's state: workers, busy flags set, jobs queued (all levels).
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq)]
struct PoolState {
    n: u32,
    busy: u32,
    queued: u32,
}

const POOL_STRIDE: usize = 0x40;

fn pool_addr(i: usize) -> usize {
    POOLS.load(Relaxed) + i * POOL_STRIDE
}

/// Jobs queued from each level's (push, pop) cursors (a pair read out of
/// order, or past the ring's 2048, counts nothing).
fn queued_from(cursors: &[(u32, u32)]) -> u32 {
    cursors
        .iter()
        .map(|&(push, pop)| push.wrapping_sub(pop))
        .filter(|&d| d <= 2048)
        .sum()
}

/// Pool `i`'s state, if it is made and looks as the title makes it (its
/// index at +0x10 is `i`, 1-64 workers, 0-15 levels, both arrays set).
fn state(i: usize) -> Option<PoolState> {
    if POOLS.load(Relaxed) == 0 || i > 3 {
        return None;
    }
    let p = pool_addr(i);
    // SAFETY: the pool objects are in the image's .data (layout checked by
    // the code compared at install); the arrays they point to are the
    // title's, made once at its start and kept.
    unsafe {
        let workers = (p as *const usize).read_volatile();
        let queues = ((p + 8) as *const usize).read_volatile();
        let index = ((p + 0x10) as *const u32).read_volatile();
        let n = ((p + 0x14) as *const u32).read_volatile();
        let levels = ((p + 0x18) as *const i32).read_volatile();
        if workers == 0
            || queues == 0
            || index as usize != i
            || !(1..=64).contains(&n)
            || !(0..16).contains(&levels)
        {
            return None;
        }
        let busy = (0..n as usize)
            .map(|k| {
                ((workers + k * 0x40 + 0x10) as *const u32)
                    .read_volatile()
                    .min(1)
            })
            .sum();
        let mut cursors = [(0u32, 0u32); 16];
        let levels = levels as usize + 1;
        for (l, c) in cursors.iter_mut().enumerate().take(levels) {
            let q = queues + l * 0x6008;
            *c = (
                (q as *const u32).read_volatile(),
                ((q + 4) as *const u32).read_volatile(),
            );
        }
        Some(PoolState {
            n,
            busy,
            queued: queued_from(&cursors[..levels]),
        })
    }
}

/// What a join asks of the title's wake loop: (pool object, workers asked
/// for), at most three; the woken count of each into its counter.
fn plan(
    m: Mode,
    s: [Option<PoolState>; 2],
    linked: impl Fn() -> Option<(usize, Option<PoolState>)>,
) -> [(usize, u32); 3] {
    let mut plan = [(0usize, 0u32); 3];
    for (i, p) in s.iter().enumerate() {
        let Some(p) = *p else { continue };
        let ask = match m {
            Mode::All => p.n,
            _ => (p.busy + p.queued).min(p.n),
        };
        let wake = ask.saturating_sub(p.busy);
        if m == Mode::Report {
            add(
                c::WOULD_WAKE,
                u64::from((p.busy + p.queued).min(p.n).saturating_sub(p.busy)),
            );
        } else if wake > 0 {
            plan[i] = (pool_addr(i), ask);
            add(c::WOKEN0 + i, u64::from(wake));
        }
    }
    // Pool 0's demand above its workers, to its linked pool (as the title's
    // signal spills it).
    if m == Mode::Queued
        && let Some(p) = s[0]
    {
        let excess = (p.busy + p.queued).saturating_sub(p.n);
        if excess > 0 {
            match linked() {
                None => {}
                Some((_, None)) => add(c::BAD_POOL, 1),
                Some((k, Some(q))) => {
                    let ask = (q.busy + excess).min(q.n);
                    let wake = ask.saturating_sub(q.busy);
                    if wake > 0 {
                        if k == 1 && plan[1].0 != 0 {
                            plan[1].1 = plan[1].1.max(ask);
                        } else {
                            plan[2] = (pool_addr(k), ask);
                        }
                        add(c::WOKEN_SPILL, u64::from(wake));
                    }
                }
            }
        }
    }
    plan
}

/// Pool 0's linked pool (+0x28): its number and state; `None` when none
/// or pool 0 itself.
fn linked_pool() -> Option<(usize, Option<PoolState>)> {
    // SAFETY: pool 0's object (made: checked by `state` just before).
    let link = unsafe { ((pool_addr(0) + 0x28) as *const usize).read_volatile() };
    if link == 0 {
        return None;
    }
    match (0..4).find(|&k| pool_addr(k) == link) {
        Some(0) => None,
        Some(k) => Some((k, state(k))),
        None => {
            add(c::BAD_LINK, 1);
            None
        }
    }
}

type WakeFn = unsafe extern "C" fn(u64, u32);

/// The title's wake loop (`Job_PoolWakeWorkers`, rcx = pool, edx = the
/// workers asked for, busy ones included).
fn title_wake(pool: usize, ask: u32) {
    // SAFETY: the function was compared whole at install; `pool` is a made
    // pool object (checked by `state` just before).
    unsafe {
        let f = std::mem::transmute::<usize, WakeFn>(WAKE.load(Relaxed));
        f(pool as u64, ask);
    }
}

fn current_tid() -> u32 {
    // SAFETY: a plain query.
    unsafe { windows_sys::Win32::System::Threading::GetCurrentThreadId() }
}

/// The join's entry (rcx = the graph).
unsafe extern "C" fn entered(regs: *mut Regs) {
    // SAFETY: `callhook`'s saved registers.
    let (graph, ret) = unsafe { ((*regs).rcx, (*regs).ret) };
    if graph == 0 {
        return;
    }
    let tid = current_tid();
    let main = MAIN_TID.load(Relaxed);
    // SAFETY: the graph the title is about to read +0x48 of; +0xb0 is in
    // the same object (graphs are 0x5b8 bytes and more).
    let (count, nodes) = unsafe {
        (
            ((graph + 0x48) as *const u32).read_volatile(),
            ((graph + 0xb0) as *const u32).read_volatile(),
        )
    };
    if main == 0 {
        if ret.wrapping_sub(BASE.load(Relaxed) as u64) == MAIN_RETURN.load(Relaxed) {
            MAIN_TID.store(tid, Relaxed);
            raise_main();
        } else {
            if count != 0 && nodes != 0 {
                BEFORE_MAIN.fetch_add(1, Relaxed);
            }
            return;
        }
    } else if main != tid {
        return;
    }
    if count == 0 || nodes == 0 {
        return;
    }
    let m = mode();
    add(c::JOINS, 1);
    if OPEN[0].load(Relaxed) != 0 {
        add(c::NESTED, 1);
    }
    let s = [state(0), state(1)];
    for (i, p) in s.iter().enumerate() {
        if p.is_some() {
            SEEN_MADE[i].store(true, Relaxed);
        } else if SEEN_MADE[i].load(Relaxed) {
            add(c::BAD_POOL, 1);
        }
    }
    if s[0].is_some_and(|p| p.queued > 0) {
        add(c::QUEUED0, 1);
    }
    if s.iter().flatten().any(|p| p.queued > 0) {
        add(c::QUEUED_ANY, 1);
    }
    if s.iter().flatten().any(|p| p.queued > 0 && p.busy < p.n) {
        add(c::COULD_HELP, 1);
    }
    let mut woke = 0u64;
    if m != Mode::Report {
        for &(pool, ask) in plan(m, s, linked_pool).iter().filter(|p| p.0 != 0) {
            add(c::WAKE_CALLS, 1);
            title_wake(pool, ask);
            woke = 1;
        }
    } else {
        plan(m, s, linked_pool);
    }
    OPEN[1].store(now_ns(), Relaxed);
    OPEN[2].store(woke, Relaxed);
    OPEN[0].store(graph, Relaxed);
}

/// The join's end (rcx = the graph), any thread: only the main thread's
/// open join counts.
unsafe extern "C" fn ended(regs: *mut Regs) {
    // SAFETY: `callhook`'s saved registers.
    let graph = unsafe { (*regs).rcx };
    if graph == 0 || OPEN[0].load(Relaxed) != graph || MAIN_TID.load(Relaxed) != current_tid() {
        return;
    }
    OPEN[0].store(0, Relaxed);
    let d = now_ns().saturating_sub(OPEN[1].load(Relaxed));
    let over = d >= MARK_MS.load(Relaxed) * 1_000_000;
    add(
        match (OPEN[2].load(Relaxed) != 0, over) {
            (true, false) => c::UNDER_WOKE,
            (true, true) => c::OVER_WOKE,
            (false, false) => c::UNDER_NOT,
            (false, true) => c::OVER_NOT,
        },
        1,
    );
    add(c::ENDED, 1);
    add(c::NS, d);
    LONGEST_NS.fetch_max(d, Relaxed);
}

fn refused(asked: Mode, why: &str) {
    tracing::warn!(
        "join wake (LARP_JOIN_WAKE={}): refused: {why}; nothing placed (the title's wake rule is unchanged)",
        asked.text()
    );
}

/// Places the join's hooks when `LARP_JOIN_WAKE` asks for them and the
/// image is a build whose places are known (`larp_game::hooks`).
///
/// # Safety
/// `base` is the mapped title image and no title thread runs yet.
pub unsafe fn install(blake3_hex: &str, base: usize) {
    let asked = match parse(std::env::var("LARP_JOIN_WAKE").ok().as_deref()) {
        Ok(Mode::Off) => return,
        Ok(m) => m,
        Err(other) => {
            tracing::warn!(
                "join wake (LARP_JOIN_WAKE={other}): not report, 1 or all; nothing placed"
            );
            return;
        }
    };
    let Some(p) = larp_game::hooks::hooks(blake3_hex).and_then(|h| h.job_pools) else {
        refused(asked, "no places for this build");
        return;
    };
    for &(off, want) in p
        .evidence
        .iter()
        .chain([(p.join_end + p.join_end_bytes.len(), p.join_end_after)].iter())
    {
        // SAFETY: inside the mapped image (the caller's promise; the table is for this image's hash).
        let found = unsafe { std::slice::from_raw_parts((base + off) as *const u8, want.len()) };
        if found != want {
            refused(
                asked,
                &format!(
                    "title+{off:#x} is {found:02x?}, expected {want:02x?}: the job pools' code is not the known bytes"
                ),
            );
            return;
        }
    }
    if let Some(v) = std::env::var("LARP_JOIN_WAKE_MS")
        .ok()
        .and_then(|v| v.trim().parse::<u64>().ok())
    {
        MARK_MS.store(v.clamp(1, 1000), Relaxed);
    }
    BASE.store(base, Relaxed);
    POOLS.store(base + p.pools, Relaxed);
    WAKE.store(base + p.wake_workers, Relaxed);
    MAIN_RETURN.store(p.main_join_return as u64, Relaxed);
    epoch();
    // SAFETY: the caller's promise; each hook compares the bytes it replaces.
    if let Err(e) = unsafe { callhook::hook_entry(base + p.join_end, p.join_end_bytes, ended) } {
        refused(
            asked,
            &format!("the join's end at title+{:#x} not hooked ({e})", p.join_end),
        );
        return;
    }
    MODE.store(
        match asked {
            Mode::Report => 1,
            Mode::Queued => 2,
            Mode::All => 3,
            Mode::Off => 0,
        },
        Relaxed,
    );
    // SAFETY: as above. (The end hook alone does nothing: no join opens.)
    if let Err(e) = unsafe { callhook::hook_entry(base + p.join.rva, p.join.entry, entered) } {
        MODE.store(0, Relaxed);
        refused(
            asked,
            &format!(
                "the join's entry at title+{:#x} not hooked ({e})",
                p.join.rva
            ),
        );
        return;
    }
    tracing::info!(
        "join wake (LARP_JOIN_WAKE={}, mark {} ms): placed at the join title+{:#x} and its end title+{:#x}; {}; the title's main thread only \
         (learned at the world join); a `join wake:` line every 30 s",
        asked.text(),
        MARK_MS.load(Relaxed),
        p.join.rva,
        p.join_end,
        match asked {
            Mode::Report => "report only: nothing is woken",
            Mode::Queued => {
                "at a join whose graph is not done, pools 0 and 1 ask the title's wake loop for min(busy + queued, workers), pool 0's \
                 excess to its linked pool"
            }
            _ =>
                "at a join whose graph is not done, every sleeping worker of pools 0 and 1 is signalled (the title's wake loop)",
        }
    );
    ab(asked);
    let _ = std::thread::Builder::new()
        .name("larp-join-wake".into())
        .spawn(|| {
            let mut before = [0u64; N];
            loop {
                std::thread::sleep(Duration::from_secs(30));
                let now: [u64; N] = std::array::from_fn(|i| C[i].load(Relaxed));
                let d: [u64; N] = std::array::from_fn(|i| now[i].wrapping_sub(before[i]));
                before = now;
                line(&d, &now);
            }
        });
}

fn line(d: &[u64; N], total: &[u64; N]) {
    let m = mode();
    let mark = MARK_MS.load(Relaxed);
    let wakes = match m {
        Mode::Report => format!("report only: `1` would signal {} workers", d[c::WOULD_WAKE]),
        _ => format!(
            "wake calls {}, workers woken {} (pool 0 {}, pool 1 {}, spilled to the linked pool {})",
            d[c::WAKE_CALLS],
            d[c::WOKEN0] + d[c::WOKEN1] + d[c::WOKEN_SPILL],
            d[c::WOKEN0],
            d[c::WOKEN1],
            d[c::WOKEN_SPILL]
        ),
    };
    let mean = if d[c::ENDED] > 0 {
        d[c::NS] as f64 / d[c::ENDED] as f64 / 1e6
    } else {
        0.0
    };
    tracing::info!(
        "join wake (LARP_JOIN_WAKE={}, mark {mark} ms), last 30 s: main-thread joins with the graph not done {} (pool 0 had queued jobs \
         at the start in {}, pool 0 or 1 in {}, queued while a worker's flag was clear in {} = a wake could help); {wakes}; joins ended \
         under {mark} ms {} / over {} (with a wake {} / {}, without {} / {}), mean {mean:.2} ms; since the start: joins {}, longest {:.1} ms; \
         must be zero: pool not as made {}, linked pool unknown {}, join inside another {}; joins before the main thread was known {}",
        m.text(),
        d[c::JOINS],
        d[c::QUEUED0],
        d[c::QUEUED_ANY],
        d[c::COULD_HELP],
        d[c::UNDER_WOKE] + d[c::UNDER_NOT],
        d[c::OVER_WOKE] + d[c::OVER_NOT],
        d[c::UNDER_WOKE],
        d[c::OVER_WOKE],
        d[c::UNDER_NOT],
        d[c::OVER_NOT],
        total[c::JOINS],
        LONGEST_NS.load(Relaxed) as f64 / 1e6,
        total[c::BAD_POOL],
        total[c::BAD_LINK],
        total[c::NESTED],
        BEFORE_MAIN.load(Relaxed),
    );
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn values() {
        assert_eq!(parse(None), Ok(Mode::Off));
        assert_eq!(parse(Some("")), Ok(Mode::Off));
        assert_eq!(parse(Some("0")), Ok(Mode::Off));
        assert_eq!(parse(Some(" report ")), Ok(Mode::Report));
        assert_eq!(parse(Some("1")), Ok(Mode::Queued));
        assert_eq!(parse(Some("ALL")), Ok(Mode::All));
        assert!(parse(Some("yes")).is_err());
    }

    #[test]
    fn queued_counts_in_order_pairs_within_the_ring() {
        assert_eq!(queued_from(&[(5, 2), (10, 10)]), 3);
        // Wrapped cursors.
        assert_eq!(queued_from(&[(1, u32::MAX)]), 2);
        // Read out of order (pop past push): nothing.
        assert_eq!(queued_from(&[(2, 5)]), 0);
    }
}

/// Squeegeeta (12-15): the title's main thread (its world update, which
/// waits for each frame's task graph here) to THREAD_PRIORITY_HIGHEST, the
/// level the render and recording threads and the job pools already run at
/// (`recordside`). It ran at the title's ask, beneath ~20 threads at highest
/// on a 6-core CPU the title keeps full, and every frame waits for it.
/// Called once, on the main thread, when it is learned.
/// `LARP_MAIN_PRIORITY=0` leaves it as the title asked.
fn raise_main() {
    if std::env::var("LARP_MAIN_PRIORITY").is_ok_and(|v| v.trim() == "0") {
        return;
    }
    #[cfg(windows)]
    {
        use windows_sys::Win32::System::Threading::{
            GetCurrentThread, GetThreadPriority, SetThreadPriority, THREAD_PRIORITY_HIGHEST,
        };
        // SAFETY: this thread's own pseudo handle.
        let (was, set) = unsafe {
            let was = GetThreadPriority(GetCurrentThread());
            let set = was < THREAD_PRIORITY_HIGHEST && SetThreadPriority(GetCurrentThread(), THREAD_PRIORITY_HIGHEST) != 0;
            (was, set)
        };
        tracing::info!(was, raised = set, "join wake: the title's main thread raised to highest (LARP_MAIN_PRIORITY=0 leaves it)");
    }
}
