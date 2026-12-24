//! `LARP_FULL_REFLECTIONS=1`: reflections traced on the full grid at every
//! level of the title's global illumination quality, as its Ultra does.
//!
//! The title's table of those levels has three switches a level, one for
//! each kind of reflecting surface, that trace reflections on half the grid;
//! only Ultra ships without them. This takes that one choice of Ultra's for
//! the levels below it: none of its other costs, no title code and no shader
//! changed. All levels alike, so a change of level in play never goes
//! between the two grids.
//!
//! From VODKA (951d032, #5090; the switches were found by Beer and came by
//! way of larp-more-better and @freyandere).

/// The build the table's place is known for (`larp_game`'s only one).
const BUILD: &str = "b99f876b74d4a77f03af5f878223b27bd647b5c35a79d5decd9f716504239e93";
/// The table's offset in the image: four levels, `ROW` bytes each.
const TABLE: usize = 0x06b4_d760;
const ROW: usize = 0x100;
const SIZE: usize = ROW * 4;
const HALF_GRID: usize = 0x20;
const HALF: [u8; 12] = [1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0];
const FULL: [u8; 12] = [0; 12];

/// The places in `table` to write [`FULL`] over [`HALF`]: every level below
/// Ultra. None if a level is not as shipped.
fn half_grids(table: &[u8]) -> Option<[usize; 3]> {
    let at = |row: usize| row * ROW + HALF_GRID;
    let is = |row: usize, grid: [u8; 12]| table.get(at(row)..at(row) + grid.len()) == Some(&grid[..]);
    ((0..3).all(|row| is(row, HALF)) && is(3, FULL)).then_some([at(0), at(1), at(2)])
}

/// Changes the table of the title mapped at `base`, if asked for and the
/// title is the one we know. Call before any of the title's threads runs.
pub fn install(hash: &str, base: usize) {
    if !matches!(std::env::var("LARP_FULL_REFLECTIONS").as_deref(), Ok("1" | "on" | "true")) {
        return;
    }
    if hash != BUILD {
        tracing::warn!("reflections: full detail is not known for this game version");
        return;
    }
    let start = base + TABLE;
    // SAFETY: the hash names the image the table's place is known for, mapped whole; nothing writes it.
    let Some(places) = half_grids(unsafe { std::slice::from_raw_parts(start as *const u8, SIZE) }) else {
        tracing::warn!("reflections: unrecognized quality table, left as it is");
        return;
    };
    // SAFETY: as above; no thread of the title's runs yet. One level alone may change: each is whole by itself.
    match places.iter().try_for_each(|at| unsafe { larp_loader::patch(start + at, &HALF, &FULL) }) {
        Ok(()) => {
            larp_hle::set_full_res_reflections(true);
            tracing::info!("reflections: full detail at every quality level");
        }
        Err(e) => tracing::warn!("reflections: full detail not set at every level: {e}"),
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn only_the_half_grids_below_ultra_of_a_table_as_shipped() {
        let mut table = [0xa5; SIZE];
        assert_eq!(half_grids(&table), None);
        for row in 0..4 {
            let at = row * ROW + HALF_GRID;
            table[at..at + 12].copy_from_slice(if row < 3 { &HALF } else { &FULL });
        }
        assert_eq!(half_grids(&table), Some([0x20, 0x120, 0x220]));
        assert_eq!(half_grids(&table[..SIZE - ROW]), None);
        for row in 0..4 {
            let mut other = table;
            other[row * ROW + HALF_GRID + 4] ^= 1;
            assert_eq!(half_grids(&other), None, "level {row}");
        }
    }
}
