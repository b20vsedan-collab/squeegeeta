//! The submit path's zones in the profiler (builds that are its client,
//! `larp_tracy::ON`; nothing otherwise): the title's queue calls and
//! present, the frame event wait, the layer's places around a submission
//! ([`enter`]), the stages of a submission one after another inside it
//! ([`submission`], [`to`]), and the waits and host calls inside those
//! ([`within`], [`host`]).
//!
//! A place entered is a zone until its guard goes; a stage is a zone from
//! its [`to`] until the next one or the end of the place it is in. A place
//! entered inside a stage is a zone inside the stage's, its own stages end
//! with it, and the stage goes on after it: zones end in the order they
//! began.
//! A reader of the trace finds the frames by "the title's present".

use std::cell::{Cell, RefCell};
use std::sync::atomic::{AtomicU64, Ordering};
use std::time::Instant;

use larp_tracy::Zone;

/// A place or stage that has a zone.
#[derive(Clone, Copy, PartialEq, Eq)]
pub(crate) enum Place {
    // `Host::submit`, stage by stage.
    /// Waiting for the submission lock.
    Lock,
    /// `plan_card_order`.
    Plan,
    /// `late_blocked` and the settle or wait it asks for.
    Blocked,
    /// The sweep, with the settle made for it.
    Sweep,
    /// `make_waiting`, `shadow::preparing`.
    Begin,
    /// The one write-watch asking, its rechecks and the settles they ask for.
    AskOnce,
    /// `run_deferred` of each list (with its planned fills' wait).
    Steps,
    /// `prelude` of each list.
    Preludes,
    /// `Batch::flush`.
    Flush,
    /// `ask_once_end`, `take_snapshots`, the settle for card results.
    Snapshots,
    PiecesSend,
    TextureSend,
    SmallSend,
    CardBefore,
    /// The host's `ExecuteCommandLists` of the lists, its `Signal`, the
    /// card clock's signal.
    Execute,
    /// After the send: the ranges the flight declares, until the return.
    After,
    /// A submission that is waited for: from its execute to the return.
    Sync,
    // Outside `Host::submit`.
    /// The title's `ExecuteCommandLists`, outside what is below.
    Queue,
    /// `execute_late` around its submission: joining the line of flights.
    Join,
    /// `execute_late` after the join: the settle or wait it asks for
    /// (fewer than 256 lists in the air; bottom-of-pipe writes).
    Most,
    /// `land`: landed flights' lists reset and kept.
    Land,
    /// `queue::release_held`, outside the submissions it makes.
    Release,
    /// The title's present, outside the above.
    Present,
    /// The title's queue `Signal`.
    Signal,
    /// The title's queue `Wait`.
    Wait,
    /// The frame event wait (`frame::wait`, sleeping to the tick).
    FrameWait,
    // Squeegeeta: `texture_send`'s parts.
    /// `mips_send`: the mip handles' uploads and copies, their slots made again.
    TexMips,
    /// `texture_drain`: the texture events' uploads, lingers and mirrors.
    TexDrain,
    /// The due held slots made again (`descriptor::mirror_now`).
    TexDue,
    /// The lingered slots made null.
    TexLinger,
    /// `mips_send`: the kept textures' trim (`mips::submission`).
    MipsTrim,
    /// `mips_send`: the uploads and copies recorded and sent.
    MipsRecord,
    /// `mips_send`: the slots showing the handles made again.
    MipsRemake,
    /// `list::recycle`: the draw states cleared (`State::clear_for_recycle`).
    LandStates,
    /// `list::recycle`: the host lists given back (what they held, their allocators).
    LandLists,
    /// `list::recycle`: the upload memory the lists named let go.
    LandUploads,
}

/// A wait or host call inside a place ([`within`]).
#[derive(Clone, Copy)]
pub(crate) enum Kind {
    /// Waiting for flights to land, or for the card.
    Landings,
    /// Waiting for the submission lock outside a submission.
    Lock,
    /// A host call of the layer's own: list resets and closes,
    /// `ExecuteCommandLists`, `UpdateTileMappings`, signals.
    Host,
}

thread_local! {
    /// The zone of the stage this thread is in.
    static STAGE: RefCell<Option<Zone>> = const { RefCell::new(None) };
    /// Squeegeeta, [`timed`]: the place or stage this thread is in, since when.
    static NOW: Cell<Option<(Place, Instant)>> = const { Cell::new(None) };
}

/// How many [`Place`]s there are.
const PLACES: usize = Place::LandUploads as usize + 1;

/// Squeegeeta: nanoseconds spent in each place or stage, its own time (a
/// place entered inside it is its own), since the last line ([`line`]);
/// then the layer's host calls (`host`), inside whatever place.
static NS: [AtomicU64; PLACES + 1] = [const { AtomicU64::new(0) }; PLACES + 1];

/// Squeegeeta: whether the submit path's places are timed into the log
/// (`LARP_CARD_TIMES`), with no profiler.
fn timed() -> bool {
    // (Squeegeeta, 2026-12-11: its own switch too, `LARP_SUBMIT_TIMES`: a clock read per stage, far cheaper
    // than the card's timestamps, which cost the card ~0.8 ms a frame and the title's threads ~0.7 %.)
    static ON: std::sync::OnceLock<bool> = std::sync::OnceLock::new();
    *ON.get_or_init(|| crate::cardzones::times() || larp_core::switch::on("LARP_SUBMIT_TIMES"))
}

/// Charges the time since this thread entered its place to it, and puts it
/// in `next` from now.
fn charge(next: Option<Place>) {
    let now = Instant::now();
    NOW.with(|c| {
        if let Some((place, since)) = c.get() {
            NS[place as usize].fetch_add(now.duration_since(since).as_nanos() as u64, Ordering::Relaxed);
        }
        c.set(next.map(|p| (p, now)));
    });
}

/// The place this thread is in ([`timed`]).
fn current() -> Option<Place> {
    NOW.with(|c| c.get().map(|(p, _)| p))
}

/// Squeegeeta: the submit path's time by place, per frame over `frames`
/// frames, as a line (`LARP_CARD_TIMES`); the counts start again.
pub(crate) fn line(frames: f64) {
    if !timed() || frames <= 0.0 {
        return;
    }
    let mut parts: Vec<(f64, &'static str)> = (0..PLACES)
        .map(|i| (NS[i].swap(0, Ordering::Relaxed) as f64 / 1e6 / frames, name(PLACES_ALL[i])))
        .filter(|(ms, _)| *ms >= 0.005)
        .collect();
    let host = NS[PLACES].swap(0, Ordering::Relaxed) as f64 / 1e6 / frames;
    parts.sort_by(|a, b| b.0.total_cmp(&a.0));
    let total: f64 = parts.iter().map(|p| p.0).sum();
    let list = parts.iter().map(|(ms, n)| format!("{n} {ms:.2}")).collect::<Vec<_>>().join("; ");
    let (objects, bytes) = crate::shadow::objects_direct_counts();
    let stale = crate::draw::HEAP_PASS_STALE.swap(0, Ordering::Relaxed) as f64 / frames;
    tracing::info!(
        "the submit path's time by place (LARP_SUBMIT_TIMES), ms a frame over {frames:.0} frames, all threads: {total:.2} in \
         all; {list}; of it the layer's host calls {host:.2}; buffer objects in card memory the CPU maps since the \
         start {objects}, {:.0} MB written there; binds that took the last heap pass rather than wait {stale:.1} a frame",
        bytes as f64 / 1e6
    );
}

const PLACES_ALL: [Place; PLACES] = [
    Place::Lock,
    Place::Plan,
    Place::Blocked,
    Place::Sweep,
    Place::Begin,
    Place::AskOnce,
    Place::Steps,
    Place::Preludes,
    Place::Flush,
    Place::Snapshots,
    Place::PiecesSend,
    Place::TextureSend,
    Place::SmallSend,
    Place::CardBefore,
    Place::Execute,
    Place::After,
    Place::Sync,
    Place::Queue,
    Place::Join,
    Place::Most,
    Place::Land,
    Place::Release,
    Place::Present,
    Place::Signal,
    Place::Wait,
    Place::FrameWait,
    Place::TexMips,
    Place::TexDrain,
    Place::TexDue,
    Place::TexLinger,
    Place::MipsTrim,
    Place::MipsRecord,
    Place::MipsRemake,
    Place::LandStates,
    Place::LandLists,
    Place::LandUploads,
];

fn of(place: Place) -> Zone {
    use larp_tracy::location as at;
    if !larp_tracy::connected() {
        return Zone::off();
    }
    Zone::at(match place {
        Place::Lock => at!("submit: the submission lock"),
        Place::Plan => at!("submit: plan_card_order"),
        Place::Blocked => at!("submit: late_blocked"),
        Place::Sweep => at!("submit: sweep"),
        Place::Begin => at!("submit: make_waiting"),
        Place::AskOnce => at!("submit: the write-watch asking"),
        Place::Steps => at!("submit: steps (copies, refreshes, fills)"),
        Place::Preludes => at!("submit: preludes"),
        Place::Flush => at!("submit: flushes"),
        Place::Snapshots => at!("submit: snapshots"),
        Place::PiecesSend => at!("submit: pieces_send"),
        Place::TextureSend => at!("submit: texture_send"),
        Place::SmallSend => at!("submit: small_send"),
        Place::CardBefore => at!("submit: card_before"),
        Place::Execute => at!("submit: execute and signal"),
        Place::After => at!("submit: after the send"),
        Place::Sync => at!("submit: waited-for submission"),
        Place::Queue => at!("the title's ExecuteCommandLists"),
        Place::Join => at!("execute_late: join the line"),
        Place::Most => at!("execute_late: the wait under 256 lists"),
        Place::Land => at!("land: lists reset"),
        Place::Release => at!("release_held"),
        Place::Present => at!("the title's present"),
        Place::Signal => at!("the title's queue Signal"),
        Place::Wait => at!("the title's queue Wait"),
        Place::FrameWait => at!("frame event wait"),
        Place::TexMips => at!("texture_send: mip handles"),
        Place::TexDrain => at!("texture_send: the drain"),
        Place::TexDue => at!("texture_send: due slots made"),
        Place::TexLinger => at!("texture_send: lingered slots nulled"),
        Place::MipsTrim => at!("mip handles: kept textures trimmed"),
        Place::MipsRecord => at!("mip handles: copies recorded and sent"),
        Place::MipsRemake => at!("mip handles: slots made again"),
        Place::LandStates => at!("land: draw states cleared"),
        Place::LandLists => at!("land: host lists given back"),
        Place::LandUploads => at!("land: upload memory let go"),
    })
}

fn name(place: Place) -> &'static str {
    match place {
        Place::Lock => "submit: the submission lock",
        Place::Plan => "submit: plan_card_order",
        Place::Blocked => "submit: late_blocked",
        Place::Sweep => "submit: sweep",
        Place::Begin => "submit: make_waiting",
        Place::AskOnce => "submit: the write-watch asking",
        Place::Steps => "submit: steps (copies, refreshes, fills)",
        Place::Preludes => "submit: preludes",
        Place::Flush => "submit: flushes",
        Place::Snapshots => "submit: snapshots",
        Place::PiecesSend => "submit: pieces_send",
        Place::TextureSend => "submit: texture_send",
        Place::SmallSend => "submit: small_send",
        Place::CardBefore => "submit: card_before",
        Place::Execute => "submit: execute and signal",
        Place::After => "submit: after the send",
        Place::Sync => "submit: waited-for submission",
        Place::Queue => "the title's ExecuteCommandLists",
        Place::Join => "execute_late: join the line",
        Place::Most => "execute_late: the wait under 256 lists",
        Place::Land => "land: lists reset",
        Place::Release => "release_held",
        Place::Present => "the title's present",
        Place::Signal => "the title's queue Signal",
        Place::Wait => "the title's queue Wait",
        Place::FrameWait => "frame event wait",
        Place::TexMips => "texture_send: mip handles",
        Place::TexDrain => "texture_send: the drain",
        Place::TexDue => "texture_send: due slots made",
        Place::TexLinger => "texture_send: lingered slots nulled",
        Place::MipsTrim => "mip handles: kept textures trimmed",
        Place::MipsRecord => "mip handles: copies recorded and sent",
        Place::MipsRemake => "mip handles: slots made again",
        Place::LandStates => "land: draw states cleared",
        Place::LandLists => "land: host lists given back",
        Place::LandUploads => "land: upload memory let go",
    }
}

/// A place's zone and the stage it interrupts, until the guard goes.
#[must_use]
pub(crate) struct Opened {
    zone: Option<Zone>,
    outer: Option<Zone>,
    /// [`timed`]: the place this thread was in before (`Some(None)`: none).
    timed_outer: Option<Option<Place>>,
}

/// In `place` until the guard goes.
pub(crate) fn enter(place: Place) -> Opened {
    let timed_outer = timed().then(|| {
        let outer = current();
        charge(Some(place));
        outer
    });
    if !larp_tracy::ON {
        return Opened { zone: None, outer: None, timed_outer };
    }
    let zone = of(place);
    let outer = STAGE.with(|s| s.take());
    Opened { zone: Some(zone), outer, timed_outer }
}

/// `Host::submit` until the guard goes: its first stage is the lock.
pub(crate) fn submission() -> Opened {
    let timed_outer = timed().then(|| {
        let outer = current();
        charge(Some(Place::Lock));
        outer
    });
    if !larp_tracy::ON {
        return Opened { zone: None, outer: None, timed_outer };
    }
    let zone = larp_tracy::zone!("submission");
    let outer = STAGE.with(|s| s.replace(Some(of(Place::Lock))));
    Opened { zone: Some(zone), outer, timed_outer }
}

impl Drop for Opened {
    fn drop(&mut self) {
        if let Some(outer) = self.timed_outer.take() {
            charge(outer);
        }
        if !larp_tracy::ON {
            return;
        }
        // Its last stage, then itself, then the stage it interrupted
        // goes on: zones end in the order they began.
        drop(STAGE.with(|s| s.take()));
        drop(self.zone.take());
        let outer = self.outer.take();
        STAGE.with(|s| *s.borrow_mut() = outer);
    }
}

/// The next stage of a submission (or the next part of a place).
pub(crate) fn to(place: Place) {
    if timed() && current().is_some() {
        charge(Some(place));
    }
    if !larp_tracy::ON {
        return;
    }
    drop(STAGE.with(|s| s.take()));
    let next = of(place);
    STAGE.with(|s| *s.borrow_mut() = Some(next));
}

/// A wait or host call, a zone until it goes.
pub(crate) fn within(kind: Kind) -> Zone {
    use larp_tracy::location as at;
    if !larp_tracy::connected() {
        return Zone::off();
    }
    Zone::at(match kind {
        Kind::Landings => at!("wait: landings or the card"),
        Kind::Lock => at!("wait: the submission lock"),
        Kind::Host => at!("host call"),
    })
}

/// `f`, a host call of the layer's own ([`Kind::Host`]).
pub(crate) fn host<R>(f: impl FnOnce() -> R) -> R {
    let _host = within(Kind::Host);
    if timed() {
        let since = Instant::now();
        let r = f();
        NS[PLACES].fetch_add(since.elapsed().as_nanos() as u64, Ordering::Relaxed);
        return r;
    }
    f()
}
