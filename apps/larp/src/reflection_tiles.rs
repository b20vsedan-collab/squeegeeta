//! The second list of tiles for the reflections keeps buffers of its own.
//!
//! The engine makes its reflections' pictures and buffers anew whenever a quality changes, each from the object its slot holds (+0x1eea9e0). Light
//! gathered at the screen's size (the finest quality) needs only one of the two lists of tiles, and the second one's slots get the first one's
//! buffers and views (+0x1eece61). At the next lower quality the engine made the second list from what its slots held, which was the first one's: both
//! lists in one buffer, or the first one's given up under it, and reflections broke into squares until the next start. So before the engine makes
//! them, the second list gets back what it had of its own.
//!
//! Ported from VODKA 0.9.0 (`apps/larp/src/hooks.rs`, `reflection_tiles`), found and made there by man4red; GPL-3.0-or-later. By way of Darner 3f0ebed80.
use std::sync::OnceLock;
use std::sync::atomic::{AtomicUsize, Ordering::*};

use larp_game::hooks::ReflectionTiles;

type Slots = [AtomicUsize; ReflectionTiles::KINDS];

/// The engine's function that makes them.
static SETUP: AtomicUsize = AtomicUsize::new(0);
/// Where the slots are: of the first list and of the second, buffers and then views.
static AT: OnceLock<[(usize, usize); 2]> = OnceLock::new();
/// What the second list has of its own while its slots hold what is the first one's.
static OWN: [Slots; 2] = [const { [const { AtomicUsize::new(0) }; ReflectionTiles::KINDS] }; 2];

/// Runs `setup` with every slot of `second` that holds the object of the same slot of `first` given back what it held before that, or nothing. What
/// `setup` takes out of `second` for the first one's goes to `own`. How many were shared.
fn with_own(lists: &[(&Slots, &Slots, &Slots)], setup: impl FnOnce()) -> usize {
    let each = || lists.iter().flat_map(|&(first, second, own)| first.iter().zip(second).zip(own));
    let shares = |a: &AtomicUsize, b: &AtomicUsize| {
        let object = b.load(Relaxed);
        object != 0 && object == a.load(Relaxed)
    };
    let mut shared = 0;
    for ((a, b), own) in each() {
        if shares(a, b) {
            b.store(own.swap(0, Relaxed), Relaxed);
            shared += 1;
        }
    }
    let before: Vec<usize> = each().map(|((_, b), _)| b.load(Relaxed)).collect();
    setup();
    for (((a, b), own), before) in each().zip(before) {
        if before != 0 && shares(a, b) {
            own.store(before, Relaxed);
        }
    }
    shared
}

extern "system" fn made(reset: usize) {
    // SAFETY: the function whose place this took, with its own argument.
    let engines: extern "system" fn(usize) = unsafe { std::mem::transmute(SETUP.load(Acquire)) };
    let Some(at) = AT.get() else { return engines(reset) };
    // SAFETY: pointers of the engine's own data, `KINDS` side by side, which only this function of its writes, on the thread that is here.
    let slots = |address: usize| unsafe { &*(address as *const Slots) };
    let lists = [0, 1].map(|i| (slots(at[i].0), slots(at[i].1), &OWN[i]));
    let shared = with_own(&lists, || engines(reset));
    if shared != 0 {
        tracing::info!("reflections: {shared} slots of the reflections' second list of tiles got their own objects back");
    }
}

/// Before any of the title's code runs. (`hash` names the image mapped at `base`.)
pub fn install(hash: &str, base: usize) {
    let Some(tiles) = larp_game::hooks::hooks(hash).and_then(|h| h.reflection_tiles.as_ref()) else { return };
    if AT.set(tiles.slots.map(|(first, second)| (base + first, base + second))).is_err() {
        return;
    }
    let f = &tiles.setup;
    // SAFETY: the table is for this exact image, mapped at `base`, and no title code runs yet; the function takes one pointer
    // and answers nothing.
    match unsafe { larp_loader::detour(base + f.rva, f.entry, f.rip_relative, made as *const () as usize, &SETUP) } {
        Ok(()) => tracing::debug!("hook: the reflections' lists of tiles at title+{:#x} keep buffers of their own", f.rva),
        Err(e) => tracing::warn!("hook: the reflections' lists of tiles at title+{:#x} not placed: {e}", f.rva),
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn slots() -> Slots {
        [const { AtomicUsize::new(0) }; ReflectionTiles::KINDS]
    }

    fn values(of: &Slots) -> [usize; ReflectionTiles::KINDS] {
        of.each_ref().map(|v| v.load(Relaxed))
    }

    /// The engine's: each list from the object in its slot or a new one; at the screen's size the second slots get what the first ones have.
    fn engine(first: &Slots, second: &Slots, full: bool, next: &AtomicUsize) {
        for (a, b) in first.iter().zip(second) {
            for slot in [a, b] {
                if slot.load(Relaxed) == 0 && !(full && std::ptr::eq(slot, b)) {
                    slot.store(next.fetch_add(0x10, Relaxed), Relaxed);
                }
            }
            if full {
                b.store(a.load(Relaxed), Relaxed);
            }
        }
    }

    #[test]
    fn the_second_list_keeps_its_own_over_a_quality_that_needs_one() {
        let (first, second, own, next) = (slots(), slots(), slots(), AtomicUsize::new(0x100));
        let run = |full| with_own(&[(&first, &second, &own)], || engine(&first, &second, full, &next));
        assert_eq!(run(false), 0);
        let (a, b) = (values(&first), values(&second));
        assert!(a.iter().all(|v| !b.contains(v)));
        for _ in 0..3 {
            assert_eq!(run(true), 0);
            assert_eq!((values(&second), values(&own)), (a, b));
            // Once more at the same quality.
            assert_eq!(run(true), 3);
            assert_eq!((values(&second), values(&own)), (a, b));
            assert_eq!(run(false), 3);
            assert_eq!((values(&first), values(&second), values(&own)), (a, b, [0; 3]));
        }
        // None was made or lost on the way.
        assert_eq!(next.load(Relaxed), 0x100 + 6 * 0x10);
    }

    #[test]
    fn a_start_at_the_finest_quality_gets_a_second_list_after_it() {
        let (first, second, own, next) = (slots(), slots(), slots(), AtomicUsize::new(0x100));
        let run = |full| with_own(&[(&first, &second, &own)], || engine(&first, &second, full, &next));
        assert_eq!(run(true), 0);
        assert_eq!(run(false), 3);
        assert!(values(&first).iter().zip(values(&second)).all(|(a, b)| *a != b));
    }
}
