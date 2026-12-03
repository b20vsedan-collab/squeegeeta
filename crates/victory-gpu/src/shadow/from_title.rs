//! What the title's CPU wrote into a big copy in the card's memory goes up
//! straight out of title memory (`VICTORY_CARD_FROM_TITLE=1`; off by default).
//!
//! A copy in the card's memory ([`super::cards`]) has a CPU side: a refresh
//! reads every page part the title wrote, compares it with the CPU side, puts
//! the dwords that changed there, and a send takes them out again into
//! memory of the submission's own (`crate::host::send`). For the title's
//! 174 MB graphics heap that was 60-75 MB read and 43 MB changed a frame, 20
//! to 30 ms of the submitting thread's 62 on a Ryzen 5 5600X whose twelve
//! threads were 92 % busy (Series S, renderer port 1 off, 2026-12-03).
//!
//! Here, for a copy of [`min`] bytes or more on a 64 KiB line, the title
//! memory under it is opened as a host heap through a view of ours
//! (`crate::port::place_in`, the same pages), and the parts the title wrote
//! are copied by the card from there into the card's side, in the list that
//! sends what changed ahead of the submission: no byte is read or written on
//! the CPU for them. Those parts are hashed again like any sent up.
//!
//! What sending only the changed dwords was for (`super::send_changed`): a
//! page the title wrote may hold bytes shaders wrote that title memory does
//! not have yet, and a whole part sent up goes over them. So this is done
//! only for the 64 KiB pieces no shader was ever seen to write: a piece a
//! merge finds written ([`Shadow::from_title_written`]) is slow from then on,
//! and remembered across runs (`card-shader-pieces.txt` beside the pipeline
//! library). For the first [`after`] seconds every piece is slow-path, so
//! that what shaders write is seen before anything goes up from title memory.
//!
//! The CPU side of a piece sent up from title memory is not current. Where
//! that piece goes back to the CPU's way (slow from now on, or the source is
//! gone), it is taken again whole from title memory and sent up whole
//! ([`Shadow::from_title_route`]): no shader writes it, so nothing is lost.
//! Where a merge finds that shaders wrote such a piece after all, the card's
//! bytes are taken for the piece: title memory and the CPU side get them
//! (a write of the title's since the piece last went up is lost: the first
//! time only, for that piece).
//!
//! Timing: the card reads title memory when the list runs, not when the
//! submission was prepared, as renderer port 1 does for all of it (and as
//! the console does).

use std::sync::atomic::{AtomicU64, Ordering};
use std::sync::{Mutex, OnceLock};

use windows::Win32::Graphics::Direct3D12::ID3D12Resource;

use super::{PAGE, Shadow, TOUCHED, push_dirty_runs};

/// A piece shaders were seen to write (or that went up again on request):
/// the CPU's way only.
const SLOW: u8 = 1;
/// A piece that went up from title memory since its CPU side last held it.
const FAST: u8 = 2;

/// `VICTORY_CARD_FROM_TITLE=1`: on.
pub(crate) fn on() -> bool {
    static ON: OnceLock<bool> = OnceLock::new();
    *ON.get_or_init(|| std::env::var("VICTORY_CARD_FROM_TITLE").is_ok_and(|v| v.trim() == "1"))
}

/// The smallest copy done so (`VICTORY_CARD_FROM_TITLE_MIN_MB`, 64).
fn min() -> u64 {
    static MIN: OnceLock<u64> = OnceLock::new();
    *MIN.get_or_init(|| {
        std::env::var("VICTORY_CARD_FROM_TITLE_MIN_MB").ok().and_then(|v| v.trim().parse::<u64>().ok()).unwrap_or(64) << 20
    })
}

/// Seconds from the first refresh before anything goes up from title memory
/// (`VICTORY_CARD_FROM_TITLE_AFTER`, 60).
fn after() -> std::time::Duration {
    static AFTER: OnceLock<u64> = OnceLock::new();
    std::time::Duration::from_secs(
        *AFTER.get_or_init(|| std::env::var("VICTORY_CARD_FROM_TITLE_AFTER").ok().and_then(|v| v.trim().parse().ok()).unwrap_or(60)),
    )
}

/// Pieces made slow together (`VICTORY_CARD_FROM_TITLE_SPREAD_KB`, 1024):
/// a piece found shader-written takes the aligned block around it with it.
/// The first run (2026-12-03) found 18 pieces late, and the user saw
/// flicker and objects popping where the player's character touched
/// another: what shaders write lies in stretches (skinning, collision),
/// not in single pieces.
fn spread() -> usize {
    static SPREAD: OnceLock<usize> = OnceLock::new();
    *SPREAD.get_or_init(|| {
        let kb = std::env::var("VICTORY_CARD_FROM_TITLE_SPREAD_KB").ok().and_then(|v| v.trim().parse::<usize>().ok()).unwrap_or(1024);
        (kb * 1024 / PAGE).max(1)
    })
}

/// Pieces `[p0, p1)` widened to [`spread`]'s blocks, cut to `n` pieces.
fn widened(p0: usize, p1: usize, n: usize) -> (usize, usize) {
    let s = spread();
    ((p0 / s) * s, p1.div_ceil(s).saturating_mul(s).min(n))
}

static START: OnceLock<std::time::Instant> = OnceLock::new();

/// Since the last line: bytes and runs that went up from title memory,
/// pieces taken again whole, pieces shaders were found to write after going
/// up so; since the start: sources opened, refused.
static STATS: [AtomicU64; 6] = [const { AtomicU64::new(0) }; 6];

/// Title memory under a copy, opened in place for the card to copy from.
pub(super) struct Source {
    pub(super) buffer: ID3D12Resource,
    /// Bytes from the buffer's first byte to the copy's first.
    pub(super) bias: u64,
}

/// What a copy in the card's memory keeps for this.
#[derive(Default)]
pub(super) struct FromTitle {
    source: OnceLock<Option<Source>>,
    /// [`SLOW`] and [`FAST`] for each 64 KiB piece, from the copy's first.
    pieces: Mutex<Vec<u8>>,
    /// Offsets of the copy to go up from title memory with the next send.
    fast: Mutex<Vec<(usize, usize)>>,
}

/// Pieces found shader-written that were said in the log.
static LOGGED: AtomicU64 = AtomicU64::new(0);

/// 64 KiB pieces shaders were seen to write: the copy's size and the piece's
/// offset in it, as read from and added to `card-shader-pieces.txt`. Not the
/// title address: the heap lies elsewhere in every run (`0x16d60000` in one,
/// about `0x21000000` the next), and the first file (`card-shader-pages.txt`,
/// addresses) marked unrelated pieces slow in the next run (2026-12-03).
static LEARNED: Mutex<Option<std::collections::BTreeSet<(u64, usize)>>> = Mutex::new(None);

fn learned_file() -> Option<std::path::PathBuf> {
    crate::pipeline::cache_folder().map(|dir| dir.join("card-shader-pieces.txt"))
}

fn with_learned<T>(f: impl FnOnce(&mut std::collections::BTreeSet<(u64, usize)>) -> T) -> T {
    let mut learned = LEARNED.lock().unwrap_or_else(|e| e.into_inner());
    let set = learned.get_or_insert_with(|| {
        let text = learned_file().and_then(|f| std::fs::read_to_string(f).ok()).unwrap_or_default();
        let hex = |w: &str| u64::from_str_radix(w.trim_start_matches("0x"), 16).ok();
        text.lines()
            .filter_map(|l| {
                let mut words = l.split_whitespace();
                Some((hex(words.next()?)?, hex(words.next()?)? as usize))
            })
            .collect()
    });
    f(set)
}

fn learn(len: u64, offset: usize) {
    let new = with_learned(|set| set.insert((len, offset)));
    if new && let Some(file) = learned_file() {
        use std::io::Write;
        if let Ok(mut f) = std::fs::OpenOptions::new().create(true).append(true).open(file) {
            let _ = writeln!(f, "{len:#x} {offset:#x}");
        }
    }
}

/// The 5-second line, from the frame line's writer (`frames` since the last).
pub(crate) fn log(frames: f64) {
    if !on() {
        return;
    }
    let s: Vec<f64> = STATS[..4].iter().map(|n| n.swap(0, Ordering::Relaxed) as f64 / frames.max(1.0)).collect();
    tracing::info!(
        "copies in the card's memory from title memory per frame (VICTORY_CARD_FROM_TITLE): {:.1} MB in {:.0} runs went up \
         straight from title memory; {:.2} pieces taken again whole; {:.2} pieces found written by shaders after going up \
         so; sources opened {}, refused {}",
        s[0] / 1e6,
        s[1],
        s[2],
        s[3],
        STATS[4].load(Ordering::Relaxed),
        STATS[5].load(Ordering::Relaxed),
    );
}

impl Shadow {
    /// The copy's first 64 KiB page, and its number of pieces.
    fn title_src_span(&self) -> (usize, usize) {
        let first = self.start as usize / PAGE;
        (first, (self.start + self.len).div_ceil(PAGE as u64) as usize - first)
    }

    /// Whether this copy is done so at all.
    fn title_src_kind(&self) -> bool {
        on() && self.card.is_some() && self.place.is_none() && self.len >= min() && self.start.is_multiple_of(PAGE as u64)
    }

    /// Whether what the title wrote may go up from title memory now: the
    /// source is opened (at the first call after [`after`]).
    fn title_src_ready(&self) -> bool {
        let Some(card) = &self.card else {
            return false;
        };
        if START.get_or_init(std::time::Instant::now).elapsed() < after() || crate::port::forgotten() {
            return false;
        }
        card.from_title
            .source
            .get_or_init(|| {
                let host = host_device()?;
                match crate::port::place_in(&host, self.start, self.len) {
                    Ok(placed) => {
                        STATS[4].fetch_add(1, Ordering::Relaxed);
                        tracing::info!(
                            start = format_args!("{:#x}", self.start),
                            len = self.len,
                            "a copy in the card's memory takes what the title writes straight from title memory \
                             (VICTORY_CARD_FROM_TITLE)"
                        );
                        Some(Source { buffer: placed.buffer, bias: placed.bias })
                    }
                    Err((_, why)) => {
                        STATS[5].fetch_add(1, Ordering::Relaxed);
                        tracing::warn!(
                            start = format_args!("{:#x}", self.start),
                            len = self.len,
                            why,
                            "a copy in the card's memory cannot take what the title writes from title memory: \
                             it goes up as before"
                        );
                        None
                    }
                }
            })
            .is_some()
    }

    /// The pieces' marks, sized and with what was learned in earlier runs.
    fn title_src_pieces<'a>(&self, card: &'a super::Card) -> std::sync::MutexGuard<'a, Vec<u8>> {
        let mut pieces = card.from_title.pieces.lock().unwrap_or_else(|e| e.into_inner());
        if pieces.is_empty() {
            let (_, n) = self.title_src_span();
            pieces.resize(n, 0);
            let len = self.len;
            with_learned(|set| {
                for &(_, offset) in set.range((len, 0)..=(len, usize::MAX)) {
                    let p = offset / PAGE;
                    if p < n {
                        let (a, b) = widened(p, p + 1, n);
                        pieces[a..b].fill(SLOW);
                    }
                }
            });
        }
        pieces
    }

    /// A refresh's runs (title addresses: from, to, taken before): the parts
    /// in pieces that may go up from title memory are noted to go so, and
    /// the rest returned for the CPU's way. A piece that went so before and
    /// may not now is taken again whole on the CPU's way first.
    pub(super) fn title_src_route(&self, runs: Vec<(usize, usize, bool)>) -> Vec<(usize, usize, bool)> {
        if !self.title_src_kind() {
            return runs;
        }
        let Some(card) = &self.card else {
            return runs;
        };
        let ready = self.title_src_ready();
        let start = self.start as usize;
        let (first, _) = self.title_src_span();
        let mut keep: Vec<(usize, usize, bool)> = Vec::with_capacity(runs.len());
        let mut fast: Vec<(usize, usize)> = Vec::new();
        let mut again: Vec<usize> = Vec::new();
        {
            let mut pieces = self.title_src_pieces(card);
            for (from, to, known) in runs {
                let mut at = from;
                while at < to {
                    let next = ((at / PAGE + 1) * PAGE).min(to);
                    let p = at / PAGE - first;
                    let marks = pieces.get(p).copied().unwrap_or(SLOW);
                    if ready && marks & SLOW == 0 {
                        pieces[p] |= FAST;
                        fast.push((at - start, next - start));
                    } else if marks & FAST != 0 {
                        pieces[p] &= !FAST;
                        again.push(p);
                    } else {
                        match keep.last_mut() {
                            Some(last) if last.1 == at && last.2 == known => last.1 = next,
                            _ => keep.push((at, next, known)),
                        }
                    }
                    at = next;
                }
            }
        }
        if !fast.is_empty() {
            let bytes: usize = fast.iter().map(|r| r.1 - r.0).sum();
            STATS[0].fetch_add(bytes as u64, Ordering::Relaxed);
            STATS[1].fetch_add(fast.len() as u64, Ordering::Relaxed);
            let mut pending = card.from_title.fast.lock().unwrap_or_else(|e| e.into_inner());
            push_dirty_runs(&mut pending, fast);
            drop(pending);
            self.title_src_touched(card);
        }
        if !again.is_empty() {
            again.dedup();
            // (Parts of those pieces left in `keep` find the CPU side current:
            // nothing more goes up for them.)
            let end = (self.start + self.len) as usize;
            for p in again {
                let (lo, hi) = (((first + p) * PAGE).max(start), ((first + p + 1) * PAGE).min(end));
                self.title_src_drop(lo - start, hi - start);
                // Whole, from title memory into the CPU side, and sent up
                // whole from there: no shader writes this piece.
                self.copy(lo, hi);
                STATS[2].fetch_add(1, Ordering::Relaxed);
            }
        }
        keep
    }

    /// Pages `stale` (title page numbers) of `[a, e)`, title memory changed
    /// in ranges shaders may be writing: those in pieces that may go up from
    /// title memory are noted to go so and left out of `stale`, with the
    /// asking `now` noted for those the range holds whole in `pages`.
    pub(super) fn title_src_under(&self, a: usize, e: usize, stale: &mut Vec<usize>, now: u64) {
        if !self.title_src_kind() || stale.is_empty() || !self.title_src_ready() {
            return;
        }
        let Some(card) = &self.card else {
            return;
        };
        let (start, end) = (self.start as usize, (self.start + self.len) as usize);
        let (first, _) = self.title_src_span();
        let base = start / PAGE;
        let mut fast: Vec<(usize, usize)> = Vec::new();
        {
            let mut pieces = self.title_src_pieces(card);
            let mut copied = self.copied.lock().unwrap_or_else(|e| e.into_inner());
            stale.retain(|&page| {
                let p = page - first;
                if pieces.get(p).is_none_or(|m| m & SLOW != 0) {
                    return true;
                }
                let (lo, hi) = ((page * PAGE).max(a), ((page + 1) * PAGE).min(e));
                if lo >= hi {
                    return true;
                }
                pieces[p] |= FAST;
                fast.push((lo - start, hi - start));
                if (page * PAGE).max(start) >= a
                    && ((page + 1) * PAGE).min(end) <= e
                    && let Some(at) = copied.pages.get_mut(page - base)
                {
                    *at = now;
                }
                false
            });
        }
        if !fast.is_empty() {
            let bytes: usize = fast.iter().map(|r| r.1 - r.0).sum();
            STATS[0].fetch_add(bytes as u64, Ordering::Relaxed);
            STATS[1].fetch_add(fast.len() as u64, Ordering::Relaxed);
            let mut pending = card.from_title.fast.lock().unwrap_or_else(|e| e.into_inner());
            push_dirty_runs(&mut pending, fast);
            drop(pending);
            self.title_src_touched(card);
        }
    }

    fn title_src_touched(&self, card: &super::Card) {
        if !card.touched.swap(true, Ordering::AcqRel)
            && let Some(me) = card.me.get()
        {
            TOUCHED.lock().unwrap_or_else(|e| e.into_inner()).push(me.clone());
        }
    }

    /// Offsets `[from, to)` no longer go up from title memory with the next send.
    fn title_src_drop(&self, from: usize, to: usize) {
        let Some(card) = &self.card else {
            return;
        };
        let mut pending = card.from_title.fast.lock().unwrap_or_else(|e| e.into_inner());
        if pending.iter().all(|&(a, b)| b <= from || a >= to) {
            return;
        }
        let mut kept = Vec::with_capacity(pending.len() + 1);
        for &(a, b) in pending.iter() {
            if b <= from || a >= to {
                kept.push((a, b));
                continue;
            }
            if a < from {
                kept.push((a, from));
            }
            if b > to {
                kept.push((to, b));
            }
        }
        *pending = kept;
    }

    /// A merge found that shaders wrote offsets `[from, to)`: its pieces take
    /// the CPU's way from now on, here and in later runs. Whether a piece of
    /// it had gone up from title memory since its CPU side last held it:
    /// then the CPU side is not what the card held, and the caller takes the
    /// card's bytes for the range.
    pub(super) fn title_src_written(&self, from: usize, to: usize) -> bool {
        if !self.title_src_kind() || from >= to {
            return false;
        }
        let Some(card) = &self.card else {
            return false;
        };
        let start = self.start as usize;
        let (first, _) = self.title_src_span();
        let (p0, p1) = ((start + from) / PAGE - first, (start + to).div_ceil(PAGE) - first);
        let mut was_fast = false;
        let mut new = Vec::new();
        {
            let mut pieces = self.title_src_pieces(card);
            let n = pieces.len();
            // The block around them goes the CPU's way too. A piece of it
            // that went up from title memory keeps that mark: the next
            // refresh of it takes it again whole, a merge the card's bytes.
            let (w0, w1) = widened(p0, p1, n);
            for p in w0..w1 {
                if p < p0 || p >= p1 {
                    pieces[p] |= SLOW;
                }
            }
            for p in p0..p1.min(n) {
                was_fast |= pieces[p] & FAST != 0;
                if pieces[p] & SLOW == 0 {
                    new.push((first + p) * PAGE);
                }
                pieces[p] = SLOW;
            }
        }
        for &address in &new {
            learn(self.len, address - first * PAGE);
            let n = LOGGED.fetch_add(1, Ordering::Relaxed);
            if n < 64 {
                tracing::info!(
                    address = format_args!("{address:#x}"),
                    after_going_up_so = was_fast,
                    "a piece of a copy in the card's memory found written by shaders: the CPU's way from now on \
                     (VICTORY_CARD_FROM_TITLE)"
                );
            }
        }
        if was_fast {
            let end = (self.start + self.len) as usize;
            let (lo, hi) = (((first + p0) * PAGE).max(start), ((first + p1) * PAGE).min(end));
            self.title_src_drop(lo - start, hi - start);
            STATS[3].fetch_add(1, Ordering::Relaxed);
        }
        was_fast
    }

    /// Offsets `[from, to)` go up again from the CPU side on request: its
    /// pieces take the CPU's way, taken again whole first if they went up
    /// from title memory.
    pub(super) fn title_src_resend(&self, from: usize, to: usize) {
        if !self.title_src_kind() || from >= to {
            return;
        }
        let Some(card) = &self.card else {
            return;
        };
        let start = self.start as usize;
        let end = (self.start + self.len) as usize;
        let (first, _) = self.title_src_span();
        let (p0, p1) = ((start + from) / PAGE - first, (start + to).div_ceil(PAGE) - first);
        let mut again = Vec::new();
        {
            let mut pieces = self.title_src_pieces(card);
            for p in p0..p1.min(pieces.len()) {
                if pieces[p] & FAST != 0 {
                    again.push(p);
                }
                pieces[p] = SLOW;
            }
        }
        for p in again {
            let (lo, hi) = (((first + p) * PAGE).max(start), ((first + p + 1) * PAGE).min(end));
            self.title_src_drop(lo - start, hi - start);
            self.copy(lo, hi);
            STATS[2].fetch_add(1, Ordering::Relaxed);
        }
    }

    /// What goes up from title memory with this send, taken: the source and
    /// the offsets.
    pub(crate) fn title_src_take(&self) -> Option<(ID3D12Resource, u64, Vec<(usize, usize)>)> {
        let card = self.card.as_ref()?;
        let mut pending = card.from_title.fast.lock().unwrap_or_else(|e| e.into_inner());
        if pending.is_empty() {
            return None;
        }
        let Some(Some(source)) = card.from_title.source.get() else {
            pending.clear();
            return None;
        };
        let runs = super::joined(std::mem::take(&mut *pending));
        Some((source.buffer.clone(), source.bias, runs))
    }
}

fn host_device() -> Option<windows::Win32::Graphics::Direct3D12::ID3D12Device> {
    Some(super::host()?.device.clone())
}
