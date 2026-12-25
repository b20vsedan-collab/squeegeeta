//! One file for the car loader (OpenSix Lite) with only what a session's list points at. The loader refuses the whole
//! of `levels.o6tail` past 4 GB, and the car pack, the player's own models and the real logos come to more (Dec 25: no
//! modded car at all). So the pieces the list needs are copied behind each other, and their lines pointed at the new
//! places.

use crate::rpf9::{archive::Archive, exe::Exe};
use anyhow::{ensure, Context, Result};
use sha2::{Digest, Sha256};
use std::collections::HashMap;
use std::fs::File;
use std::io::{BufWriter, Read, Seek, SeekFrom, Write};
use std::path::{Path, PathBuf};

/// The loader keeps the size in 32 bits.
pub const MOST: u64 = u32::MAX as u64;

/// The columns that say where an entry is: a resource's (20 bytes) and any other file's (24).
const LOCATIONS: [&str; 2] = ["BA180AFB232D1B4B=", "33F70DFAF2C50989="];

/// A file and how many of its bytes count (without a trailer it ends with).
pub type Part = (PathBuf, u64);

#[derive(Debug, PartialEq)]
pub struct Fitted {
    pub size: u64,
    pub sha: String,
    pub kept: usize,
    /// lines left out because their data did not fit
    pub dropped: usize,
}

/// Where each archive inside `levels.rpf` begins, by its ID (and the file's own, at 0).
pub fn bases(game: &Path) -> Result<HashMap<u64, u64>> {
    let exe = Exe::load(&game.join("game_scarlett_master.exe"))?;
    let top = Archive::open(&exe, &game.join("levels.rpf"))?;
    let mut all = HashMap::from([(top.header.id(), 0)]);
    for e in top.entries.iter().filter(|e| top.is_archive(e)) {
        let head = top.src.read_at(top.base + e.offset, 0x40)?;
        all.insert(u64::from_le_bytes(head[0x10..0x18].try_into().unwrap()), top.base + e.offset);
    }
    Ok(all)
}

/// The place (from its archive's beginning) and length a line's record holds, and the record with another place.
fn place(record: &[u8]) -> Result<(u64, u64)> {
    let word = |at: usize| u64::from(u32::from_le_bytes(record[at..at + 4].try_into().unwrap()));
    match record.len() {
        // a resource's
        20 => Ok((word(12) << 4, word(8) << 4)),
        // any other file's: 40 bits of place, then its type
        24 => Ok(((word(0) | (word(4) & 0xFF) << 32) << 4, (word(8) | word(12) << 32) << 4)),
        n => anyhow::bail!("a record of {n} bytes"),
    }
}
fn moved(record: &mut [u8], to: u64) -> Result<()> {
    ensure!(to % 16 == 0, "a place that is no multiple of 16");
    let to = to >> 4;
    if record.len() == 20 {
        record[12..16].copy_from_slice(&u32::try_from(to)?.to_le_bytes());
    } else {
        ensure!(to < 1 << 40, "a place past the record's 40 bits");
        record[..5].copy_from_slice(&to.to_le_bytes()[..5]);
    }
    Ok(())
}

/// Copies what `list` needs of `parts` (as if they stood behind each other from `start` in `levels.rpf`) to `out`,
/// with `trailer` last, and returns the list for it. Lines for other archives (`packs.rpf`'s) and for the title's own
/// data stay as they are. A line whose data would take the file past `most` is left out: the least wanted come last.
pub fn fit(bases: &HashMap<u64, u64>, start: u64, parts: &[Part], trailer: &[u8], list: &str, out: &Path, most: u64) -> Result<(String, Fitted)> {
    let mut files = Vec::new();
    for (path, len) in parts {
        let f = File::open(path).with_context(|| format!("opening {}", path.display()))?;
        ensure!(f.metadata()?.len() >= *len && len % 16 == 0, "{} is not whole", path.display());
        files.push((f, *len));
    }
    let mut to = BufWriter::with_capacity(1 << 22, File::create(out).with_context(|| format!("writing {}", out.display()))?);
    let (mut sum, mut size, mut lines) = (Sha256::new(), 0u64, String::new());
    let (mut kept, mut dropped, mut there) = (0, 0, HashMap::new());
    let mut buf = Vec::new();
    for line in list.lines() {
        let f: Vec<&str> = line.split(' ').collect();
        let base = f.get(1).and_then(|id| u64::from_str_radix(id, 16).ok()).and_then(|id| bases.get(&id));
        let (Some(base), true) = (base, matches!(f[0], "redirect" | "add")) else {
            lines += line;
            lines += "\r\n";
            continue;
        };
        // A changed entry's record is its fifth word; a new one's (the pack's new pictures) is a column's value.
        let (which, before) = if f[0] == "redirect" {
            ensure!(f.len() == 7, "a line of another kind: {line:.60}");
            (4, "")
        } else {
            let found: Vec<_> = f.iter().enumerate().filter_map(|(i, w)| Some((i, LOCATIONS.iter().copied().find(|c| w.starts_with(c))?))).collect();
            ensure!(found.len() == 1, "a new entry with {} places: {line:.60}", found.len());
            found[0]
        };
        let hex = &f[which][before.len()..];
        ensure!(hex.len() % 2 == 0 && hex.is_ascii(), "a line of another kind: {line:.60}");
        let mut record = (0..hex.len() / 2).map(|i| u8::from_str_radix(&hex[i * 2..i * 2 + 2], 16)).collect::<Result<Vec<u8>, _>>()?;
        let (at, len) = place(&record)?;
        if base + at >= start {
            let from = base + at - start;
            let new = match there.get(&(from, len)) {
                Some(&new) => new,
                None if size + len + trailer.len() as u64 > most => {
                    dropped += 1;
                    continue;
                }
                None => {
                    let mut skip = from;
                    let (file, _) = files
                        .iter_mut()
                        .find(|(_, n)| {
                            let here = skip < *n;
                            if !here {
                                skip -= *n;
                            }
                            here
                        })
                        .with_context(|| format!("outside the files: {line:.60}"))?;
                    buf.resize(usize::try_from(len)?, 0);
                    file.seek(SeekFrom::Start(skip))?;
                    file.read_exact(&mut buf).with_context(|| format!("outside its file: {line:.60}"))?;
                    to.write_all(&buf)?;
                    sum.update(&buf);
                    there.insert((from, len), size);
                    size += len;
                    size - len
                }
            };
            moved(&mut record, start + new - base)?;
        }
        kept += 1;
        let new = record.iter().fold(before.to_string(), |s, b| s + &format!("{b:02X}"));
        let words: Vec<&str> = f.iter().enumerate().map(|(i, w)| if i == which { &new } else { *w }).collect();
        lines += &words.join(" ");
        lines += "\r\n";
    }
    to.write_all(trailer)?;
    sum.update(trailer);
    to.into_inner().map_err(|e| e.into_error())?.sync_all()?;
    size += trailer.len() as u64;
    let sha = sum.finalize().iter().map(|b| format!("{b:02X}")).collect();
    Ok((lines, Fitted { size, sha, kept, dropped }))
}

/// `fit` for the player's game: the pack's part (without its trailer), own.bin (with it) and the logos' models.
pub fn run(game: &Path, pack: &Path, own: Option<&Path>, logos: &Path, trailer: u64, list: &Path, lines: &Path, out: &Path) -> Result<Fitted> {
    let len = |p: &Path| Ok::<u64, anyhow::Error>(std::fs::metadata(p).with_context(|| format!("opening {}", p.display()))?.len());
    let mut parts = vec![(pack.to_path_buf(), len(pack)?)];
    if let Some(own) = own {
        parts.push((own.to_path_buf(), len(own)?.checked_sub(trailer).context("own.bin is too short")?));
    }
    parts.push((logos.to_path_buf(), len(logos)?));
    let mut levels = File::open(game.join("levels.rpf"))?;
    let start = levels.metadata()?.len().checked_sub(trailer).context("levels.rpf is too short")?;
    levels.seek(SeekFrom::Start(start))?;
    let mut end = Vec::new();
    levels.read_to_end(&mut end)?;
    let (text, done) = fit(&bases(game)?, start, &parts, &end, &std::fs::read_to_string(list)?, out, MOST)?;
    std::fs::write(lines, text)?;
    Ok(done)
}

#[cfg(test)]
mod tests {
    use super::*;

    fn resource(at: u32, len: u32) -> String {
        [7, 9, len / 16, at / 16, 3].iter().flat_map(|w: &u32| w.to_le_bytes()).map(|b| format!("{b:02X}")).collect()
    }

    #[test]
    fn only_what_the_list_needs() {
        let dir = std::env::temp_dir().join(format!("sq-tail-{}", std::process::id()));
        std::fs::create_dir_all(&dir).unwrap();
        let file = |name: &str, bytes: &[u8]| {
            std::fs::write(dir.join(name), bytes).unwrap();
            dir.join(name)
        };
        let block = |c: u8| [c; 16];
        // The files begin at 0x1000; archive AA at 0x400, BB at 0x800.
        let parts = vec![
            (file("pack", &[block(b'a'), block(b'b'), block(b'c')].concat()), 48),
            (file("own", &[&block(b'd')[..], b"end"].concat()), 16),
            (file("logos", &[block(b'e'), block(b'f')].concat()), 32),
        ];
        let bases = HashMap::from([(0xAA, 0x400), (0xBB, 0x800)]);
        // (the 40-bit kind, its upper bytes kept: archive AA's 0xC10 is "b")
        let table = "C100000000AB01020100000000000000AABBCCDDEEFF0011";
        let list = format!(
            "# kept\r\nredirect AA 1 2 {} 02 aa\r\nredirect AA 3 4 {table} 03 bb\r\nredirect BB 5 6 {} 02 cc\r\nredirect BB 5 7 {} 02 cc\r\nredirect CC 7 8 xx 02 dd\r\nadd CC 02 ee\r\nredirect BB 9 A {} 02 ff\r\nadd BB 02 ee 73=01 BA180AFB232D1B4B={} D0=02\r\n",
            resource(0xC20, 16), resource(0x830, 16), resource(0x850, 16), resource(0x10, 16), resource(0x800, 16)
        );
        let out = dir.join("out");
        let (lines, done) = fit(&bases, 0x1000, &parts, b"end", &list, &out, MOST).unwrap();
        assert_eq!(std::fs::read(&out).unwrap(), [&block(b'c')[..], &block(b'b'), &block(b'd'), &block(b'f'), &block(b'a'), b"end"].concat());
        let want = format!(
            "# kept\r\nredirect AA 1 2 {} 02 aa\r\nredirect AA 3 4 {table} 03 bb\r\nredirect BB 5 6 {} 02 cc\r\nredirect BB 5 7 {} 02 cc\r\nredirect CC 7 8 xx 02 dd\r\nadd CC 02 ee\r\nredirect BB 9 A {} 02 ff\r\nadd BB 02 ee 73=01 BA180AFB232D1B4B={} D0=02\r\n",
            resource(0xC00, 16), resource(0x820, 16), resource(0x830, 16), resource(0x10, 16), resource(0x840, 16)
        );
        assert_eq!(lines, want);
        assert_eq!((done.size, done.kept, done.dropped), (83, 6, 0));
        assert_eq!(done.sha, Sha256::digest(std::fs::read(&out).unwrap()).iter().map(|b| format!("{b:02X}")).collect::<String>());
        // Room for three: the last that points there is left out.
        let (lines, done) = fit(&bases, 0x1000, &parts, b"end", &list, &out, 60).unwrap();
        assert_eq!((done.size, done.kept, done.dropped), (51, 4, 2));
        assert!(!lines.contains("redirect BB 5 7"));
        // Data outside the files is an error, not a wrong car.
        let past = format!("redirect BB 5 6 {} 02 cc", resource(0x900, 16));
        assert!(fit(&bases, 0x1000, &parts, b"end", &past, &out, MOST).is_err());
        std::fs::remove_dir_all(&dir).unwrap();
    }
}
