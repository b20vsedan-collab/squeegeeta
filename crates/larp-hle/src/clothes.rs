//! Loose clothes follow a pose a mod gives the player, build 1.0.2.1 only.
//!
//! The title moves a shirt or a pair of shorts (cloth, not bones) in a job of
//! its own, from the ped's animation frame, BEFORE it makes the skeleton
//! from that frame. VISE writes a mod's pose into the frame only when the
//! skeleton is made. So the clothes hung round the title's own animation (the
//! seated rider) while the body stood on the seat or sat on the tank.
//!
//! Here the pose is handed to the clothes as well:
//! - Around the making of the player's skeleton the frame is read before and
//!   after: what differs is what VISE wrote ([`Row`]s, by bone).
//! - Before the next clothes job those rows are put into its frame, one frame
//!   old, and what stood there is kept.
//! - Before the skeleton is made from that frame, what stood there is put back
//!   ([`put_back`]), so VISE blends from the title's animation as without us
//!   and a pose that ends does not feed itself. The body is not changed by
//!   anything here.
//!
//! Only while a wheelie's pose is published ([`crate::wheelie_view::posing`]),
//! only the local player. Every address read or written goes through
//! [`memcheck`].
//!
//! How the clothes are fed was found by the VI Emotes contributors
//! (skicarver522/VI-Emotes, `poseplug/src/plugin.cpp`, MIT, Copyright (c) 2026
//! VI Emotes Contributors) and written down in VISE's
//! `docs/re-deep/skeleton-pose-1.0.2.1.md`; the jobs' layouts are theirs, the
//! code is not.

use std::cell::RefCell;
use std::sync::atomic::{AtomicU32, AtomicUsize, Ordering};
use std::sync::{Mutex, PoisonError};
use std::time::{Duration, Instant};

use larp_loader::callhook::{self, Regs};

use crate::{memcheck, vehicle, wheelie_view};

/// `lea rcx, [clothes job]`: the one place that names the job.
const CLOTH_JOB_NAMED: usize = 0x04f8_33d3;
const CLOTH_JOB: usize = 0x048b_0590;
/// The four calls that make a skeleton `(state, frame, records, defaults)`.
const EVAL_POSE_CALLS: [usize; 4] = [0x0032_9761, 0x02bb_4564, 0x048a_b436, 0x04da_56c3];
const EVAL_POSE: usize = 0x04da_5740;
/// `(ped) -> skeleton state or null`; its first bytes.
const PED_SKELETON: usize = 0x04e2_58a0;
const PED_SKELETON_STARTS: [u8; 10] = [0x56, 0x48, 0x83, 0xEC, 0x20, 0x48, 0x89, 0xCE, 0xE8, 0x43];
/// Which component of an entity is its skeleton.
const SKELETON_COMPONENT: usize = 0x0ab7_f600;

const MOST_BONES: usize = 4096;
/// A pose older than this is not given to the clothes.
const FRESH: Duration = Duration::from_millis(150);
/// The clothes start afresh in a pose this far from the last one, degrees, once it moves
/// no more than [`AT_REST`] a frame: cloth the legs went through stays caught otherwise.
const FAR: f32 = 35.0;
const AT_REST: f32 = 0.7;

type Bits = [u32; 4];

/// One thing VISE wrote: a bone's position (0), rotation (1) or scale (2).
#[derive(Clone, Copy, Debug, PartialEq)]
struct Row {
    bone: u16,
    kind: u8,
    bits: Bits,
}

/// One thing we put into a frame, and what was there.
#[derive(Clone, Copy, Debug, PartialEq)]
struct Given {
    frame: usize,
    index: usize,
    ours: Bits,
    was: Bits,
}

struct Feed {
    rows: Vec<Row>,
    at: Option<Instant>,
    given: Vec<Given>,
    /// The rows the clothes last started afresh in, and how often they have.
    anchor: Vec<Row>,
    afresh: u32,
    done: Vec<(usize, u8)>,
}

static BASE: AtomicUsize = AtomicUsize::new(0);
static AFTER_POSE: AtomicUsize = AtomicUsize::new(0);
static AFTER_CLOTH: AtomicUsize = AtomicUsize::new(0);
/// The player's skeleton while posed (0: nothing to do).
static PLAYER: AtomicUsize = AtomicUsize::new(0);
static FEED: Mutex<Feed> =
    Mutex::new(Feed { rows: Vec::new(), at: None, given: Vec::new(), anchor: Vec::new(), afresh: 0, done: Vec::new() });
static FED: AtomicU32 = AtomicU32::new(0);
static MISSED: AtomicU32 = AtomicU32::new(0);

struct Making {
    ret: u64,
    frame: usize,
    records: Vec<u16>,
    before: Vec<u32>,
}
thread_local! {
    static MAKING: RefCell<Vec<Making>> = const { RefCell::new(Vec::new()) };
    /// Clothes jobs under way: `(real return, solver to put back or 0)`.
    static SEWING: RefCell<Vec<(u64, usize)>> = const { RefCell::new(Vec::new()) };
}

/// The place in the frame `records` give a bone's position, rotation or scale; none for
/// the stand-in all bones without a track share (VISE leaves that alone too).
fn index_of(records: &[u16], bone: u16, kind: u8) -> Option<usize> {
    let raw = *records.get(bone as usize * 6 + kind as usize)?;
    (raw & 0x8000 == 0 && raw & 3 == 0).then_some(raw as usize)
}

/// How many words of a frame `records` reach.
fn span(records: &[u16]) -> usize {
    records.chunks_exact(6).flat_map(|r| &r[..3]).filter(|r| **r & 0x8000 == 0).map(|r| *r as usize + 4).max().unwrap_or(0)
}

fn at(words: &[u32], index: usize) -> Option<Bits> {
    words.get(index..index + 4)?.try_into().ok()
}

/// What was written between two readings of a frame.
fn written(records: &[u16], before: &[u32], after: &[u32]) -> Vec<Row> {
    let mut rows = Vec::new();
    for bone in 0..(records.len() / 6) as u16 {
        for kind in 0..3u8 {
            if let Some(i) = index_of(records, bone, kind)
                && let (Some(a), Some(b)) = (at(before, i), at(after, i))
                && a != b
                && b.iter().all(|w| f32::from_bits(*w).is_finite())
            {
                rows.push(Row { bone, kind, bits: b });
            }
        }
    }
    rows
}

/// What to put back into `frame`: `(index, bits)` where our own value still stands.
fn put_back(given: &[Given], frame: usize, now: impl Fn(usize) -> Option<Bits>) -> Vec<(usize, Bits)> {
    let mut back: Vec<(usize, Bits)> = Vec::new();
    let same = given.iter().filter(|g| g.frame == frame);
    // The clothes may have worked on another copy of the frame.
    for g in same.chain(given.iter().filter(|g| g.frame != frame)) {
        if now(g.index) == Some(g.ours) && !back.iter().any(|b| b.0 == g.index) {
            back.push((g.index, g.was));
        }
    }
    back
}

/// The widest turn of one bone between two poses, degrees; a bone in one only counts as far.
fn apart(a: &[Row], b: &[Row]) -> f32 {
    let mut most = 0.0f32;
    let mut from = 0;
    for x in b.iter().filter(|r| r.kind == 1) {
        // Both are in the order of the bones.
        while from < a.len() && (a[from].bone < x.bone || (a[from].bone == x.bone && a[from].kind < 1)) {
            from += 1;
        }
        let Some(y) = a.get(from).filter(|y| y.bone == x.bone && y.kind == 1) else {
            return 180.0;
        };
        let d: f32 = (0..4).map(|i| f32::from_bits(x.bits[i]) * f32::from_bits(y.bits[i])).sum();
        most = most.max(2.0 * d.abs().min(1.0).acos().to_degrees());
    }
    most
}

fn read_words(from: usize, n: usize) -> Option<Vec<u32>> {
    let mut bytes = vec![0u8; n * 4];
    // SAFETY: the title's memory, named by the job being hooked; a fault only fails the copy.
    unsafe { memcheck::read_bytes(from, &mut bytes) }
        .then(|| bytes.chunks_exact(4).map(|b| u32::from_le_bytes([b[0], b[1], b[2], b[3]])).collect())
}

fn read<T: memcheck::Plain>(from: usize) -> Option<T> {
    // SAFETY: as in `read_words`.
    unsafe { memcheck::read(from) }
}

fn read_records(from: usize, bones: usize) -> Option<Vec<u16>> {
    if bones == 0 || bones > MOST_BONES {
        return None;
    }
    Some(read_words(from, bones * 3)?.iter().flat_map(|w| [*w as u16, (*w >> 16) as u16]).collect())
}

/// A skeleton's bones: its groups' added up.
fn bones_of(state: usize) -> Option<usize> {
    let groups = read::<u32>(state + 0x14)? as usize;
    if groups == 0 || groups > 64 {
        return None;
    }
    let mut n = 0;
    for g in 0..groups {
        n += read::<u16>(read::<usize>(state + 0x18 + 8 * g)? + 0x6c)? as usize;
    }
    Some(n)
}

/// The title's hash that ties a frame's layout and a skeleton to their records.
fn records_key(layout: u64, skeleton: u64) -> u64 {
    const K: u64 = 0x9DDF_EA08_EB38_2D69;
    let a = ((layout.wrapping_add(0x651E_95C4_D06F_BFB1)) ^ skeleton).wrapping_mul(K);
    let a = ((a >> 47) ^ skeleton ^ a).wrapping_mul(K);
    ((a >> 47) ^ a).wrapping_mul(K)
}

struct ClothJob {
    frame: usize,
    words: usize,
    records: Vec<u16>,
    solver: Option<(usize, u8)>,
}

/// The skeleton a clothes job is for.
fn job_state(base: usize, owner: usize) -> Option<usize> {
    let parts = read::<usize>(owner + 0x98)?;
    let which = read::<u8>(base + SKELETON_COMPONENT)? as usize;
    let slot = read::<u8>(parts + 0xc0 + which)?;
    if slot == 0xff {
        return None;
    }
    read::<usize>(read::<usize>(parts + 0x10 + slot as usize * 8)? + 0x60)
}

fn job_of(job: usize, owner: usize, state: usize) -> Option<ClothJob> {
    let frame = read::<usize>(job + 0x28)?;
    let layout = read::<usize>(job + 0x30)?;
    let words = read::<u32>(layout + 0x34)? as usize / 4;
    let holder = read::<usize>(owner + 0x88)?;
    // Records of another layout (the detail just changed) would put a bone in another's place.
    if frame & 15 != 0
        || !(4..=0x8000).contains(&words)
        || read::<u64>(holder)? != records_key(read(layout + 0x28)?, read(state + 0x1b8)?)
    {
        return None;
    }
    let records = read_records(holder + 0x20, read::<u32>(holder + 0x18)? as usize / 12)?;
    let solver = read::<usize>(job + 0x40)
        .filter(|s| read::<usize>(s + 0x60).is_some_and(|p| p > 0xffff))
        .and_then(|s| Some((s, read::<u8>(owner + 0xd2)?)));
    Some(ClothJob { frame, words, records, solver })
}

/// Before the clothes job `(rcx = job)`.
unsafe extern "C" fn clothes(regs: *mut Regs) {
    let player = PLAYER.load(Ordering::Acquire);
    if player == 0 {
        return;
    }
    // SAFETY: `callhook`'s saved registers.
    let regs = unsafe { &mut *regs };
    if let Ok(Some(solver)) = std::panic::catch_unwind(|| dress(player, regs.rcx as usize)) {
        SEWING.with(|s| s.borrow_mut().push((regs.ret, solver)));
        regs.ret = AFTER_CLOTH.load(Ordering::Relaxed) as u64;
    }
}

/// Puts the pose into the job's frame. The solver told to start afresh, to be put back.
fn dress(player: usize, job: usize) -> Option<usize> {
    let owner = read::<usize>(job + 0x38)?;
    if job_state(BASE.load(Ordering::Acquire), owner)? != player {
        return None;
    }
    let mut feed = FEED.lock().unwrap_or_else(PoisonError::into_inner);
    if feed.rows.is_empty() || feed.at.is_none_or(|t| t.elapsed() > FRESH) {
        return None;
    }
    let Some(job) = job_of(job, owner, player) else {
        MISSED.fetch_add(1, Ordering::Relaxed);
        return None;
    };
    let Feed { rows, given, .. } = &mut *feed;
    let mut put = 0u32;
    for row in rows.iter() {
        let Some(index) = index_of(&job.records, row.bone, row.kind).filter(|i| i + 4 <= job.words) else {
            continue;
        };
        let place = job.frame + index * 4;
        let Some(now) = read::<Bits>(place) else { continue };
        let known = given.iter().position(|g| g.frame == job.frame && g.index == index);
        // A second job on the same frame finds our own value: what was there is known.
        let was = known.filter(|k| given[*k].ours == now).map_or(now, |k| given[k].was);
        // SAFETY: the animation frame the title made for this job, which runs on this thread.
        if !unsafe { memcheck::write(place, row.bits) } {
            continue;
        }
        let g = Given { frame: job.frame, index, ours: row.bits, was };
        match known {
            Some(k) => given[k] = g,
            None if given.len() < 4 * MOST_BONES => given.push(g),
            None => {}
        }
        put += 1;
    }
    if put > 0 {
        FED.fetch_add(1, Ordering::Relaxed);
    }
    let solver = job.solver.filter(|_| feed.afresh > 0)?;
    if feed.done.contains(&solver) {
        return None;
    }
    feed.done.push(solver);
    let flags = read::<u8>(solver.0 + 0x207)?;
    // SAFETY: the job's own solver; the title sets this bit itself to start its cloth afresh.
    (flags & 0x10 == 0 && unsafe { memcheck::write(solver.0 + 0x207, flags | 0x10) }).then_some(solver.0)
}

unsafe extern "C" fn clothes_done(_rax: u64, slot: *mut u64) {
    let Some((ret, solver)) = SEWING.with(|s| s.borrow_mut().pop()) else {
        crate::hook_return_lost("the clothes hook (clothes)");
    };
    // SAFETY: the after stub's return-address slot on the stack.
    unsafe { *slot = ret };
    let _ = std::panic::catch_unwind(|| {
        if let Some(flags) = read::<u8>(solver + 0x207) {
            // SAFETY: as in `dress`.
            unsafe { memcheck::write(solver + 0x207, flags & !0x10) };
        }
    });
}

/// Before a skeleton is made `(rcx = state, rdx = frame, r8 = records)`.
unsafe extern "C" fn making(regs: *mut Regs) {
    // SAFETY: `callhook`'s saved registers.
    let regs = unsafe { &mut *regs };
    let player = PLAYER.load(Ordering::Acquire);
    if player == 0 || regs.rcx as usize != player {
        return;
    }
    let (frame, records) = (regs.rdx as usize, regs.r8 as usize);
    if let Ok(Some((records, before))) = std::panic::catch_unwind(|| undress(player, frame, records)) {
        MAKING.with(|m| m.borrow_mut().push(Making { ret: regs.ret, frame, records, before }));
        regs.ret = AFTER_POSE.load(Ordering::Relaxed) as u64;
    }
}

fn undress(player: usize, frame: usize, records: usize) -> Option<(Vec<u16>, Vec<u32>)> {
    {
        let mut feed = FEED.lock().unwrap_or_else(PoisonError::into_inner);
        for (index, was) in put_back(&feed.given, frame, |i| read(frame + i * 4)) {
            // SAFETY: the frame the title made for this skeleton, on this thread.
            unsafe { memcheck::write(frame + index * 4, was) };
        }
        feed.given.clear();
    }
    let records = read_records(records, bones_of(player)?)?;
    let before = read_words(frame, span(&records))?;
    Some((records, before))
}

unsafe extern "C" fn made(_rax: u64, slot: *mut u64) {
    let Some(m) = MAKING.with(|m| m.borrow_mut().pop()) else {
        crate::hook_return_lost("the skeleton hook (clothes)");
    };
    // SAFETY: the after stub's return-address slot on the stack.
    unsafe { *slot = m.ret };
    let _ = std::panic::catch_unwind(|| {
        let Some(after) = read_words(m.frame, m.before.len()) else { return };
        let rows = written(&m.records, &m.before, &after);
        let mut feed = FEED.lock().unwrap_or_else(PoisonError::into_inner);
        if !rows.is_empty() && apart(&feed.rows, &rows) < AT_REST && apart(&feed.anchor, &rows) > FAR {
            feed.anchor.clone_from(&rows);
            feed.afresh += 1;
            feed.done.clear();
        }
        let (n, afresh) = (rows.len(), feed.afresh);
        feed.rows = rows;
        feed.at = Some(Instant::now());
        drop(feed);
        report(n, afresh);
    });
}

/// Every few seconds of a pose, what happened: the log's proof that the clothes are fed.
fn report(rows: usize, afresh: u32) {
    static LAST: Mutex<Option<Instant>> = Mutex::new(None);
    if rows == 0 {
        return;
    }
    let Ok(mut last) = LAST.try_lock() else { return };
    if last.is_some_and(|t| t.elapsed() < Duration::from_secs(5)) {
        return;
    }
    *last = Some(Instant::now());
    let (fed, missed) = (FED.swap(0, Ordering::Relaxed), MISSED.swap(0, Ordering::Relaxed));
    tracing::info!(rows, fed, missed, afresh, "clothes: the pose's bones given to the clothes");
}

/// Whose clothes, once a frame from the camera's thread (where the player's vehicle is read too).
pub(crate) fn note_player() {
    static FOUND: Mutex<Option<Instant>> = Mutex::new(None);
    static IDLE: AtomicU32 = AtomicU32::new(0);
    let base = BASE.load(Ordering::Acquire);
    if base == 0 {
        return;
    }
    if !wheelie_view::posing() {
        // Kept for a moment: what stands in a frame now still has to be put back.
        if PLAYER.load(Ordering::Acquire) != 0 && IDLE.fetch_add(1, Ordering::Relaxed) >= 60 {
            IDLE.store(0, Ordering::Relaxed);
            PLAYER.store(0, Ordering::Release);
            let mut feed = FEED.lock().unwrap_or_else(PoisonError::into_inner);
            feed.rows.clear();
            feed.anchor.clear();
            feed.given.clear();
        }
        return;
    }
    IDLE.store(0, Ordering::Relaxed);
    let mut found = FOUND.lock().unwrap_or_else(PoisonError::into_inner);
    if PLAYER.load(Ordering::Acquire) != 0 && found.is_some_and(|t| t.elapsed() < Duration::from_millis(200)) {
        return;
    }
    *found = Some(Instant::now());
    let Some(ped) = vehicle::local_player() else { return };
    // SAFETY: the title's own look-up, its first bytes checked at the install, of its live local player.
    let state = unsafe {
        let skeleton: unsafe extern "C" fn(usize) -> usize = std::mem::transmute(base + PED_SKELETON);
        skeleton(ped)
    };
    PLAYER.store(state, Ordering::Release);
}

/// # Safety
/// `base` is the mapped title image of build 1.0.2.1 and no title thread runs yet.
pub(crate) unsafe fn install(base: usize) {
    // SAFETY: the caller's; each place is checked for the bytes expected before it is written.
    let done = unsafe {
        let start = std::slice::from_raw_parts((base + PED_SKELETON) as *const u8, PED_SKELETON_STARTS.len());
        if start != PED_SKELETON_STARTS {
            tracing::warn!("clothes: not this build's code, they keep to the title's own animation");
            return;
        }
        callhook::after_stub(made).and_then(|pose| {
            AFTER_POSE.store(pose, Ordering::Relaxed);
            AFTER_CLOTH.store(callhook::after_stub(clothes_done)?, Ordering::Relaxed);
            for site in EVAL_POSE_CALLS {
                callhook::redirect_call(base + site, base + EVAL_POSE, making)?;
            }
            callhook::redirect_named(base + CLOTH_JOB_NAMED, base + CLOTH_JOB, clothes)
        })
    };
    match done {
        Ok(()) => {
            BASE.store(base, Ordering::Release);
            tracing::info!("clothes: hook installed, they follow the poses of a wheelie");
        }
        Err(e) => tracing::warn!(error = %e, "clothes: not hooked, they keep to the title's own animation"),
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    const REST: Bits = [0, 0, 0, 0x3f80_0000];

    fn turned(degrees: f32) -> Bits {
        let half = degrees.to_radians() / 2.0;
        [half.sin(), 0.0, 0.0, half.cos()].map(f32::to_bits)
    }

    /// Three bones: position, rotation, scale of each, four words apart; the last has no track.
    fn records() -> Vec<u16> {
        vec![0, 4, 0x8018, 0, 0, 0, 8, 12, 0x8018, 0, 0, 0, 0x8018, 0x8018, 0x8018, 0, 0, 0]
    }

    #[test]
    fn only_what_was_written_is_taken_and_never_the_shared_stand_in() {
        let records = records();
        assert_eq!(span(&records), 16);
        let before = vec![0u32; 32];
        let mut after = before.clone();
        after[12..16].copy_from_slice(&REST);
        after[24..28].copy_from_slice(&REST);
        assert_eq!(written(&records, &before, &after), [Row { bone: 1, kind: 1, bits: REST }]);
        assert!(written(&records, &before, &before).is_empty());
        after[12] = f32::NAN.to_bits();
        assert!(written(&records, &before, &after).is_empty());
    }

    #[test]
    fn a_bone_outside_the_records_or_the_frame_has_no_place() {
        assert_eq!(index_of(&records(), 1, 1), Some(12));
        assert_eq!(index_of(&records(), 3, 1), None);
        assert_eq!(index_of(&records(), 2, 0), None);
        assert_eq!(at(&[0; 6], 4), None);
    }

    #[test]
    fn what_stood_there_comes_back_unless_the_title_wrote_since() {
        let (ours, was) = (turned(40.0), turned(5.0));
        let given = [
            Given { frame: 1, index: 4, ours, was: REST },
            Given { frame: 2, index: 4, ours, was },
            Given { frame: 2, index: 8, ours, was },
        ];
        let now = |i: usize| Some(if i == 4 { ours } else { turned(70.0) });
        assert_eq!(put_back(&given, 2, now), [(4, was)]);
        assert_eq!(put_back(&given, 1, now), [(4, REST)]);
    }

    #[test]
    fn a_pose_far_from_the_last_is_told_from_a_bob() {
        let pose = |a: f32| vec![Row { bone: 3, kind: 0, bits: REST }, Row { bone: 3, kind: 1, bits: turned(a) }];
        assert!(apart(&pose(10.0), &pose(12.0)) < FAR);
        assert!((apart(&pose(10.0), &pose(70.0)) - 60.0).abs() < 0.1);
        assert!(apart(&pose(10.0), &pose(10.3)) < AT_REST);
        assert_eq!(apart(&[], &pose(10.0)), 180.0);
        // The same turn written with the other sign is no turn.
        let mut other = pose(10.0);
        other[1].bits = other[1].bits.map(|w| (-f32::from_bits(w)).to_bits());
        assert!(apart(&pose(10.0), &other) < 0.1);
    }

    /// A block of memory laid out by hand, never given back.
    struct Block(usize);
    impl Block {
        fn new() -> Self {
            Self(Vec::leak(vec![0u128; 256]).as_mut_ptr() as usize)
        }
        fn put<T: memcheck::Plain>(&self, at: usize, value: T) -> &Self {
            // SAFETY: inside our leaked block, which nothing refers to.
            assert!(unsafe { memcheck::write(self.0 + at, value) });
            self
        }
    }

    /// The whole round on a job, a frame and a skeleton laid out as the title's.
    #[test]
    fn the_clothes_get_the_pose_and_the_skeleton_finds_the_titles_frame() {
        let [image, job, owner, layout, holder, parts, component, state, group, frame, solver] =
            std::array::from_fn(|_| Block::new());
        let records = records();
        // Which component the skeleton is: 5, in slot 2.
        image.put(0, 5u8);
        BASE.store(image.0 - SKELETON_COMPONENT, Ordering::Release);
        job.put(0x28, frame.0).put(0x30, layout.0).put(0x38, owner.0).put(0x40, solver.0);
        owner.put(0x98, parts.0).put(0x88, holder.0);
        layout.put(0x34, 28 * 4u32).put(0x28, 77u64);
        parts.put(0xc0 + 5, 2u8).put(0x10 + 2 * 8, component.0);
        component.put(0x60, state.0);
        state.put(0x14, 1u32).put(0x18, group.0).put(0x1b8, 99u64);
        group.put(0x6c, 3u16);
        solver.put(0x60, frame.0).put(0x207, 1u8);
        holder.put(0, records_key(77, 99)).put(0x18, 36u32);
        for (i, r) in records.iter().enumerate() {
            holder.put(0x20 + i * 2, *r);
        }
        let (rotation, idle, pose) = (frame.0 + 12 * 4, turned(5.0), turned(60.0));
        let stands = || read::<Bits>(rotation).unwrap();
        // SAFETY: our block.
        let set = |bits: Bits| assert!(unsafe { memcheck::write(rotation, bits) });
        let (stub, returned) = (0x1234u64, 0x5678u64);
        AFTER_POSE.store(stub as usize, Ordering::Relaxed);
        let regs = |rcx: usize| Regs {
            r11: 0,
            r10: 0,
            r9: 0,
            r8: (holder.0 + 0x20) as u64,
            rdx: frame.0 as u64,
            rcx: rcx as u64,
            rax: 0,
            flags: 0,
            ret: returned,
        };
        let sew = || {
            let mut r = regs(job.0);
            // SAFETY: registers of ours.
            unsafe { clothes(&mut r) };
            if r.ret != returned {
                assert_eq!(read::<u8>(solver.0 + 0x207), Some(0x11), "not told to start afresh");
                let mut slot = 0;
                // SAFETY: a slot of ours.
                unsafe { clothes_done(0, &mut slot) };
                assert_eq!((slot, read::<u8>(solver.0 + 0x207)), (returned, Some(1)));
                return true;
            }
            false
        };
        let skeleton = |posed: Option<Bits>| {
            let mut r = regs(state.0);
            // SAFETY: registers of ours.
            unsafe { making(&mut r) };
            let found = stands();
            assert_eq!(r.ret, stub);
            if let Some(posed) = posed {
                set(posed);
            }
            let mut slot = 0;
            // SAFETY: a slot of ours.
            unsafe { made(0, &mut slot) };
            assert_eq!(slot, returned);
            found
        };
        // Not posed: nothing is touched.
        set(idle);
        assert!(!sew());
        assert_eq!(stands(), idle);
        PLAYER.store(state.0, Ordering::Release);
        // First frame: the clothes know no pose yet, the skeleton shows one.
        assert!(!sew());
        assert_eq!(skeleton(Some(pose)), idle);
        // From then on the clothes get it, two jobs on one frame too, and the skeleton
        // still finds what the title made. At rest and far from before: afresh, once.
        let mut starts = 0;
        for _ in 0..4 {
            set(idle);
            starts += sew() as u32 + sew() as u32;
            assert_eq!(stands(), pose);
            assert_eq!(skeleton(Some(pose)), idle);
        }
        assert_eq!(starts, 1);
        // The pose ends: one frame later nothing is left of it.
        set(idle);
        sew();
        assert_eq!(skeleton(None), idle);
        assert!(!sew());
        assert_eq!(stands(), idle);
        // Records of another layout are left alone.
        assert_eq!(skeleton(Some(pose)), idle);
        set(idle);
        holder.put(0, 1u64);
        assert!(!sew());
        assert_eq!(stands(), idle);
        PLAYER.store(0, Ordering::Release);
    }
}
