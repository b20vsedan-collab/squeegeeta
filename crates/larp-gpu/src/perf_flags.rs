//! Environment-variable feature flags for GPU CPU-overhead optimizations.
//! Every optimization defaults to ON; set `<FLAG>=0` or `<FLAG>=off` to
//! disable it for A/B testing without rebuilding.

use std::sync::OnceLock;

#[inline]
pub(crate) fn env_bool(cell: &OnceLock<bool>, var: &str, label: &str) -> bool {
    *cell.get_or_init(|| {
        let on = flag_on(std::env::var_os(var).as_deref());
        tracing::info!(on, "perf: {label} ({var})");
        on
    })
}

/// Whether a flag's value leaves its optimization on: unset, or anything but
/// `0` / `off`. The value is trimmed first: `set LARP_OPT_COPY_BATCH=0 ` in a
/// `.cmd` keeps the space, and the switch must still turn the path off.
fn flag_on(value: Option<&std::ffi::OsStr>) -> bool {
    value
        .and_then(|v| v.to_str())
        .map(str::trim)
        .is_none_or(|v| v != "0" && !v.eq_ignore_ascii_case("off"))
}

#[inline]
pub(crate) fn fast_heap_tables() -> bool {
    static ON: OnceLock<bool> = OnceLock::new();
    env_bool(&ON, "LARP_FAST_HEAP_TABLES", "fast heap table cache")
}

#[inline]
pub(crate) fn opt_copy_batch() -> bool {
    static ON: OnceLock<bool> = OnceLock::new();
    env_bool(&ON, "LARP_OPT_COPY_BATCH", "copy-upload batching & coalescing")
}

#[inline]
pub(crate) fn opt_view_mirror() -> bool {
    static ON: OnceLock<bool> = OnceLock::new();
    env_bool(&ON, "LARP_OPT_VIEW_MIRROR", "descriptor view mirror fast path")
}

#[inline]
pub(crate) fn opt_list_reuse() -> bool {
    static ON: OnceLock<bool> = OnceLock::new();
    env_bool(&ON, "LARP_OPT_LIST_REUSE", "command-list reset/recycle fast path")
}

#[inline]
pub(crate) fn opt_release_held() -> bool {
    static ON: OnceLock<bool> = OnceLock::new();
    env_bool(
        &ON,
        "LARP_OPT_RELEASE_HELD",
        "non-blocking release_held + bounded COM reaper",
    )
}

/// Whether to install the title's native fence wait detour on supported builds.
pub fn opt_fence_wait() -> bool {
    static ON: OnceLock<bool> = OnceLock::new();
    env_bool(&ON, "LARP_OPT_FENCE_WAIT", "title fence wait")
}

#[inline]
pub(crate) fn opt_skip_untouched_lists() -> bool {
    static ON: OnceLock<bool> = OnceLock::new();
    env_bool(
        &ON,
        "LARP_OPT_SKIP_UNTOUCHED_LISTS",
        "skip submitting untouched title command lists",
    )
}

// ---------------------------------------------------------------------------
// larpcity/larp pull request #424 (kirksw, 592fe49, GPL-3.0-or-later), ported
// to Squeegeeta: six switches that cut the CPU cost of preparing submissions.
// Upstream turns them on by default; here they are OFF unless set
// (`<FLAG>=1`, `on` or `true`) or flipped by the in-run A/B
// (`LARP_AB_OPT_424=<seconds>`). Unlike the flags above they are read from
// one atomic, not a `OnceLock`, so the A/B can flip all six together.
// ---------------------------------------------------------------------------

use std::sync::atomic::{AtomicU8, AtomicU64, Ordering};

/// `LARP_OPT_ASYNC_COPY`: copy-queue recording and submission on a worker
/// thread of its own (`larp-copy`), contiguous heap-feed uploads coalesced.
const ASYNC_COPY: u8 = 1 << 0;
/// `LARP_OPT_FAST_BIND`: only changed roots bound again, list views and
/// command signatures cached, a pipeline not kept twice per list, the heap
/// buffer views pass published once per heap and frame.
const FAST_BIND: u8 = 1 << 1;
/// `LARP_OPT_FAST_STAND`: descriptor tables compared and decoded in one read,
/// table lists packed into one scratch block.
const FAST_STAND: u8 = 1 << 2;
/// `LARP_OPT_FAST_VIEWS`: views mirrored from the record just written,
/// buffer-view changes marked without a lock, descriptor copies by run.
const FAST_VIEWS: u8 = 1 << 3;
/// `LARP_OPT_ASYNC_RESET`: command allocators reset, and finished lists'
/// objects released, on worker threads.
const ASYNC_RESET: u8 = 1 << 4;
/// `LARP_OPT_TEX_POOL`: texture events' 32 MiB upload arenas pooled, the
/// reaper paced at normal priority, loose copies made outside their lock.
const TEX_POOL: u8 = 1 << 5;
/// The six the A/B flips together.
const SIX: u8 = ASYNC_COPY | FAST_BIND | FAST_STAND | FAST_VIEWS | ASYNC_RESET | TEX_POOL;
/// `LARP_OPT_ASYNC_WORLD_PSOS` (not in the A/B: it trades pop-in for hitches).
const ASYNC_WORLD_PSOS: u8 = 1 << 6;
/// Set once the switches were read from the environment.
const READY: u8 = 1 << 7;

/// The PR #424 switches now (bits above), [`READY`] once read.
static PR424: AtomicU8 = AtomicU8::new(0);
/// The bits the environment set at the start (what the A/B's on half is
/// made of, with every unset one of the six added).
static PR424_START: AtomicU8 = AtomicU8::new(0);
/// Counts the A/B's flips: work kept under one setting of the switches is
/// dropped by its owner when this moves ([`toggle_gen`]).
static PR424_GEN: AtomicU64 = AtomicU64::new(0);

const NAMES: [(u8, &str); 7] = [
    (ASYNC_COPY, "LARP_OPT_ASYNC_COPY"),
    (FAST_BIND, "LARP_OPT_FAST_BIND"),
    (FAST_STAND, "LARP_OPT_FAST_STAND"),
    (FAST_VIEWS, "LARP_OPT_FAST_VIEWS"),
    (ASYNC_RESET, "LARP_OPT_ASYNC_RESET"),
    (TEX_POOL, "LARP_OPT_TEX_POOL"),
    (ASYNC_WORLD_PSOS, "LARP_OPT_ASYNC_WORLD_PSOS"),
];

/// Whether an opt-in flag's value turns it on: `1`, `on` or `true` (case
/// and surrounding spaces ignored); unset or anything else leaves it off.
fn opt_in(value: Option<&std::ffi::OsStr>) -> bool {
    value.and_then(|v| v.to_str()).map(str::trim).is_some_and(|v| {
        v == "1" || v.eq_ignore_ascii_case("on") || v.eq_ignore_ascii_case("true")
    })
}

#[inline]
fn pr424(bit: u8) -> bool {
    let now = PR424.load(Ordering::Relaxed);
    if now & READY == 0 {
        return pr424_init() & bit != 0;
    }
    now & bit != 0
}

#[cold]
fn pr424_init() -> u8 {
    static ONCE: std::sync::Once = std::sync::Once::new();
    ONCE.call_once(|| {
        let mut bits = 0;
        for (bit, var) in NAMES {
            if opt_in(std::env::var_os(var).as_deref()) {
                bits |= bit;
            }
        }
        PR424_START.store(bits, Ordering::Relaxed);
        PR424.store(bits | READY, Ordering::Release);
        let on: Vec<&str> = NAMES.iter().filter(|(b, _)| bits & b != 0).map(|(_, n)| *n).collect();
        tracing::info!(
            on = ?on,
            "perf: larp PR #424 switches (opt-in; off unless set): {}",
            if on.is_empty() { "none set" } else { "set" }
        );
        pr424_ab();
    });
    PR424.load(Ordering::Acquire)
}

/// `LARP_AB_OPT_424=<seconds>` (10-600): the six switches flip on and off
/// together every that many seconds in one session, starting on, each flip
/// in a `pr424 A/B: ... on=` line. What cannot change mid-run stays as the
/// start left it ([`fixed_at_start`]). Started once, from the first read of
/// any of the switches.
fn pr424_ab() {
    let Some(secs) = std::env::var("LARP_AB_OPT_424")
        .ok()
        .and_then(|v| v.trim().parse::<u64>().ok())
        .map(|s| s.clamp(10, 600))
    else {
        return;
    };
    let started = std::thread::Builder::new().name("larp-pr424-ab".into()).spawn(move || {
        let mut on = true;
        loop {
            set_six(on);
            tracing::info!(
                on,
                secs,
                "pr424 A/B: {} for the next {secs} s",
                if on {
                    "async copy, fast bind/stand/views, async reset and the texture pool on"
                } else {
                    "the six switches off, as without them"
                }
            );
            std::thread::sleep(std::time::Duration::from_secs(secs));
            on = !on;
        }
    });
    if let Err(e) = started {
        tracing::warn!(error = %e, "pr424 A/B: no thread; the switches stay as set");
    }
}

/// The six on (with what else the start set) or off (only what else the
/// start set). The generation moves before the switches: an owner that
/// sees a switch changed sees the generation moved too ([`toggle_gen`]).
fn set_six(on: bool) {
    let start = PR424_START.load(Ordering::Relaxed);
    let bits = if on { start | SIX } else { start & !SIX };
    let was = PR424.load(Ordering::Relaxed);
    PR424_GEN.fetch_add(1, Ordering::Relaxed);
    PR424.store(bits | READY, Ordering::Release);
    if was & FAST_BIND != 0 && bits & FAST_BIND == 0 {
        // What the fast bind kept of every heap's spans is let go now, not
        // at each heap's next pass.
        crate::draw::fast_bind_off();
    }
}

/// Whether `LARP_AB_OPT_424` asks for the A/B (read once).
pub(crate) fn pr424_ab_asked() -> bool {
    static ASKED: std::sync::OnceLock<bool> = std::sync::OnceLock::new();
    *ASKED.get_or_init(|| std::env::var("LARP_AB_OPT_424").is_ok_and(|v| v.trim().parse::<u64>().is_ok()))
}

/// For what PR #424 changes that cannot change mid-run (a number of lock
/// stripes, a thread placement made once): whether the environment set
/// `bit`'s switch at the start, the A/B aside. Under the A/B such a part
/// stays as without the switch in both halves, so the off half is the
/// build without the switches.
fn fixed_at_start(bit: u8) -> bool {
    pr424(READY);
    PR424_START.load(Ordering::Relaxed) & bit != 0 && !pr424_ab_asked()
}

/// Generation of the live switches: moves at each A/B flip (0 while never
/// flipped). Read after the switches, behind an acquire fence.
#[inline]
pub(crate) fn toggle_gen() -> u64 {
    PR424_GEN.load(Ordering::Relaxed)
}

/// Opt-in (`LARP_OPT_ASYNC_WORLD_PSOS=1`, default OFF; not in the A/B):
/// skips blocking `wait_for()` for newly-seen non-lasting graphics PSOs
/// during steady 3D world rendering (`>= 120` consecutive frames with
/// `>= 500` draws). Trades brief missing first draws / momentary pop-in
/// while background workers compile for much lower worst-frame hitches;
/// lasting/compute/LUT pipelines still wait synchronously.
#[inline]
pub(crate) fn opt_async_world_psos() -> bool {
    pr424(ASYNC_WORLD_PSOS)
}

#[inline]
pub(crate) fn opt_async_copy() -> bool {
    pr424(ASYNC_COPY)
}

#[inline]
pub(crate) fn opt_fast_bind() -> bool {
    pr424(FAST_BIND)
}

#[inline]
pub(crate) fn opt_async_reset() -> bool {
    pr424(ASYNC_RESET)
}

#[inline]
pub(crate) fn opt_tex_pool() -> bool {
    pr424(TEX_POOL)
}

#[inline]
pub(crate) fn opt_fast_stand() -> bool {
    pr424(FAST_STAND)
}

#[inline]
pub(crate) fn opt_fast_views() -> bool {
    pr424(FAST_VIEWS)
}

/// `LARP_OPT_TEX_POOL`'s fixed part: 256 stripes of `HostHeap::made`
/// instead of 64 (a slot's stripe must not change while it is held). Set
/// only by the environment at the start, not by the A/B.
pub(crate) fn tex_pool_stripes_at_start() -> bool {
    fixed_at_start(TEX_POOL)
}

/// `LARP_OPT_ASYNC_RESET`'s fixed part: the `larp-land` thread is not
/// placed (`frame_thread`), as upstream's switch has it. Set only by the
/// environment at the start, not by the A/B.
pub(crate) fn async_reset_lander_unplaced_at_start() -> bool {
    fixed_at_start(ASYNC_RESET)
}

#[cfg(test)]
mod tests {
    use super::flag_on;
    use std::ffi::OsStr;

    #[test]
    fn unset_or_other_values_leave_the_optimization_on() {
        assert!(flag_on(None));
        assert!(flag_on(Some(OsStr::new("1"))));
        assert!(flag_on(Some(OsStr::new("on"))));
        assert!(flag_on(Some(OsStr::new(""))));
    }

    #[test]
    fn zero_or_off_turn_it_off_even_with_spaces() {
        for v in ["0", "off", "OFF", "Off", "0 ", " 0", "off ", "\t0\r\n"] {
            assert!(
                !flag_on(Some(OsStr::new(v))),
                "{v:?} should turn the flag off"
            );
        }
    }

    #[test]
    fn pr424_switches_are_opt_in() {
        use super::opt_in;
        assert!(!opt_in(None));
        for v in ["", "0", "off", "no", "2"] {
            assert!(!opt_in(Some(OsStr::new(v))), "{v:?} should leave it off");
        }
        for v in ["1", "on", "ON", "true", " 1 ", "True\r\n"] {
            assert!(opt_in(Some(OsStr::new(v))), "{v:?} should turn it on");
        }
    }
}

/// Buffer views' host copies made on a worker thread ahead of the draw, at
/// the title's write of the view's record (`crate::bufahead`, from Darner).
/// `LARP_BUFFER_AHEAD=0` makes every copy at its first fetch as before.
#[inline]
pub(crate) fn buffer_ahead() -> bool {
    // Off by default since run 160511 (slower; `LARP_BUFFER_AHEAD=1` on).
    static ON: OnceLock<bool> = OnceLock::new();
    *ON.get_or_init(|| {
        let on = std::env::var("LARP_BUFFER_AHEAD").is_ok_and(|v| v.trim() == "1");
        tracing::info!(on, "perf: buffer view copies made ahead of the draw on a worker thread (LARP_BUFFER_AHEAD=1)");
        on
    })
}
