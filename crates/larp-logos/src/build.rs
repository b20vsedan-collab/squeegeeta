//! What the car loader needs to show the real logos: the changed models, stored as the title stores its own, one
//! after the other in one file, and a redirect line for each (its format: OpenSix's `Rpf9Redirect.cs`). And whole
//! copies of the three sticker files with the changed pictures in them, which the engine opens in the originals'
//! place. The player's files are only read.
//!
//! The names (`data.rpf`, and the vehicle descriptions in `packs.rpf` that refer to them) are left the title's: the
//! loader has no way to change `data.rpf`.

use crate::pack::{apply, sha, text, Pack};
use crate::rpf9::archive::{align, chunk_word, Archive, Chunk, Entry};
use crate::rpf9::{exe::Exe, hash};
use anyhow::{bail, ensure, Context, Result};
use serde_json::Value;
use std::io::{Read, Seek, SeekFrom, Write};
use std::path::Path;
use std::sync::atomic::{AtomicUsize, Ordering};
use std::sync::Mutex;

/// The bytes ahead of a resource's chunks, kept as the original's.
const LEAD: usize = 16;
/// Redirect lines count places in a table from here.
const TABLE_AT: usize = 0x40;
/// How large a piece of a resource's block is under a format 2 chunk table.
const PIECE: usize = 0x200_0000;
pub const MODELS: &str = "models.bin";
pub const LINES: &str = "models.txt";
pub const STICKERS: &str = "data/ttdb/vehicles";

fn hex(b: &[u8]) -> String {
    b.iter().map(|x| format!("{x:02X}")).collect()
}

/// The pieces a block of `len` bytes is stored in: whole ones, the rest's whole 64 KB, then what remains.
fn pieces(mut len: usize, out: &mut Vec<usize>) {
    while len >= PIECE {
        out.push(PIECE);
        len -= PIECE;
    }
    out.extend([len & !0xFFFF, len & 0xFFFF].into_iter().filter(|&n| n != 0));
}

/// A resource as the title stores it: the original's lead, then each piece deflated and padded to 16; and the chunk
/// table that describes them.
fn stored(lead: &[u8], bytes: &[u8], virt: usize) -> Result<(Vec<u8>, Vec<u8>)> {
    let mut sizes = Vec::new();
    pieces(virt, &mut sizes);
    pieces(bytes.len() - virt, &mut sizes);
    let (mut out, mut table, mut at) = (lead.to_vec(), Vec::new(), 0);
    for size in sizes {
        let mut z = flate2::write::ZlibEncoder::new(Vec::new(), flate2::Compression::best());
        z.write_all(&bytes[at..at + size])?;
        let z = z.finish()?;
        at += size;
        let pad = align(z.len(), 16) - z.len();
        let chunk = Chunk { stored: z.len() as u32, pad: pad as u32, size: size as u32, codec: 3 };
        table.extend_from_slice(&chunk_word(&chunk, 2, 0)?.to_le_bytes());
        out.extend_from_slice(&z);
        out.resize(out.len() + pad, 0);
    }
    Ok((out, table))
}

/// The entry named as in the pack: name without its extension, and that extension's type.
fn find<'a>(exe: &Exe, a: &'a Archive, name: &str) -> Result<&'a Entry> {
    let lower = name.to_ascii_lowercase();
    let (stem, ext) = lower.rsplit_once('.').context("a name without its type")?;
    let ty = (0..=255u8).find(|&t| exe.ext(t) == Some(ext));
    let h = hash::name64(stem);
    a.entries.iter().find(|e| e.name == h && e.ty == ty).with_context(|| format!("{}: {name} is not there", a.label))
}

struct Job {
    archive: usize,
    entry: Value,
    name: String,
}

struct Made {
    name: String,
    archive: usize,
    /// the changed record, less its offset
    record: Vec<u8>,
    record_at: usize,
    row_at: usize,
    table: Vec<u8>,
    data: Vec<u8>,
}

/// Every model the pack changes in `levels.rpf`, as `out/models.bin`, and `out/models.txt`: a line each with the
/// entry's name, a tab and its redirect. Offsets are as if the file began at `at` in the archive. Returns how many
/// there are and how many entries were left alone (no model: the loader needs none of them).
pub fn models(game: &Path, pak: &Path, out: &Path, at: u64) -> Result<(usize, usize)> {
    ensure!(at % 16 == 0, "a place in the archive is a multiple of 16");
    let exe = Exe::load(&game.join("game_scarlett_master.exe"))?;
    let pack = Pack::open(pak)?;
    let patches = pack.head["patches"].as_array().context("logos.pak lists nothing")?.clone();
    let top = Archive::open(&exe, &game.join("levels.rpf"))?;
    let (mut archives, mut jobs, mut left) = (Vec::new(), Vec::new(), 0);
    for p in patches.iter().filter(|p| p["archive"] == "levels.rpf") {
        let [nested] = &p["nested"].as_array().context("no archive named")?[..] else { bail!("an archive deeper than one") };
        let nested = nested.as_str().context("no archive named")?;
        let entry = find(&exe, &top, nested)?.clone();
        let a = top.nested(&exe, &entry, nested)?;
        // The table, plain, once: the records below are read from it.
        let toc = a.raw_toc(&exe)?.0;
        for e in p["entries"].as_array().context("no entries")? {
            let name = text(e, "name")?.to_owned();
            if e["virt"].is_null() {
                left += 1;
                continue;
            }
            jobs.push(Job { archive: archives.len(), entry: e.clone(), name });
        }
        archives.push((a, toc));
    }
    let (next, pack, made) = (AtomicUsize::new(0), Mutex::new(pack), Mutex::new(Vec::new()));
    let threads = std::thread::available_parallelism().map_or(4, |n| n.get()).min(jobs.len().max(1));
    std::thread::scope(|s| {
        let each: Vec<_> = (0..threads)
            .map(|_| {
                s.spawn(|| -> Result<()> {
                    while let Some(job) = jobs.get(next.fetch_add(1, Ordering::Relaxed)) {
                        let (a, toc) = &archives[job.archive];
                        let one = make(&exe, a, toc, &pack, job).with_context(|| job.name.clone())?;
                        made.lock().unwrap().push(one);
                    }
                    Ok(())
                })
            })
            .collect();
        each.into_iter().try_for_each(|t| t.join().expect("a logo worker panicked"))
    })?;
    let mut made = made.into_inner().unwrap();
    made.sort_by(|a, b| (a.archive, &a.name).cmp(&(b.archive, &b.name)));
    let mut file = std::io::BufWriter::new(std::fs::File::create(out.join(MODELS))?);
    let (mut to, mut lines) = (at, String::new());
    for m in &mut made {
        let a = &archives[m.archive].0;
        let offset = u32::try_from(to.checked_sub(a.base).context("an archive after its models")? >> 4)
            .context("too far from its archive")?;
        m.record[12..16].copy_from_slice(&offset.to_le_bytes());
        file.write_all(&m.data)?;
        to += m.data.len() as u64;
        lines += &format!(
            "{}\tredirect {:016X} {:X} {:X} {} 02 {}\n",
            m.name, a.header.id(), m.record_at - TABLE_AT, m.row_at - TABLE_AT, hex(&m.record), hex(&m.table)
        );
    }
    file.into_inner()?.sync_all()?;
    std::fs::write(out.join(LINES), lines)?;
    Ok((made.len(), left))
}

fn make(exe: &Exe, a: &Archive, toc: &[u8], pack: &Mutex<Pack>, job: &Job) -> Result<Made> {
    let e = find(exe, a, &job.name)?;
    ensure!(e.cipher.is_none() && e.rsc_at != 0 && e.row_at != 0 && e.chunk_fmt == 2, "not stored as the title's models are");
    let old = a.read(exe, e)?;
    ensure!(sha(&old) == text(&job.entry, "old")?, "this is not the file the logos were made for");
    let d = pack.lock().unwrap().unpacked(&job.entry)?;
    let new = apply(&old, &d)?;
    ensure!(sha(&new) == text(&job.entry, "new")?, "the changed file is not as the logos' maker has it");
    let virt = job.entry["virt"].as_u64().context("virt")? as usize;
    ensure!(virt > 0 && virt <= new.len() && virt % 16 == 0 && new.len() % 16 == 0, "blocks that are no multiple of 16");
    let lead = a.read_raw(e)?.get(..LEAD).context("cut short")?.to_vec();
    let (data, table) = stored(&lead, &new, virt)?;
    let mut record = toc.get(e.rsc_at..e.rsc_at + 20).context("no record")?.to_vec();
    let word = |r: &[u8], at: usize| u32::from_le_bytes(r[at..at + 4].try_into().unwrap());
    let (w0, w1) = (word(&record, 0), word(&record, 4));
    record[..4].copy_from_slice(&((w0 & 0x8000_000F) | virt as u32).to_le_bytes());
    record[4..8].copy_from_slice(&((w1 & 0xF) | (new.len() - virt) as u32).to_le_bytes());
    record[8..12].copy_from_slice(&((data.len() >> 4) as u32).to_le_bytes());
    let row = toc.get(e.row_at..e.row_at + 8).context("no chunk row")?;
    ensure!(row[6] == 8 && row[7] == 2, "a chunk row of another kind");
    Ok(Made { name: job.name.clone(), archive: job.archive, record, record_at: e.rsc_at, row_at: e.row_at, table, data })
}

/// Copies of the sticker files with the changed pictures in them, under `out/data/ttdb/vehicles`.
pub fn stickers(game: &Path, pak: &Path, out: &Path) -> Result<usize> {
    let mut pack = Pack::open(pak)?;
    let patches = pack.head["patches"].as_array().context("logos.pak lists nothing")?.clone();
    let mut done = 0;
    for p in patches.iter().filter(|p| !p["places"].is_null()) {
        let file = text(p, "archive")?;
        let name = file.strip_prefix(STICKERS).and_then(|n| n.strip_prefix('/')).context("a file elsewhere")?;
        ensure!(!name.contains(['/', '\\', ':']) && name.ends_with(".ttpf"), "a file elsewhere");
        let places: Vec<(u64, u64)> = serde_json::from_value(p["places"].clone())?;
        let mixed = pack.unpacked(&p["entries"][0])?;
        let from = game.join(file);
        let size = std::fs::metadata(&from).with_context(|| format!("opening {}", from.display()))?.len();
        ensure!(p["size"].as_u64() == Some(size), "{name}: this is not the file the logos were made for");
        std::fs::create_dir_all(out.join(STICKERS))?;
        let to = out.join(file);
        // Whole under a name of its own first: a copy cut short is never found under the real one.
        let part = to.with_extension("part");
        std::fs::copy(&from, &part).with_context(|| format!("copying {name}"))?;
        // (A copy of a read-only file is read-only.)
        #[allow(clippy::permissions_set_readonly_false)]
        {
            let mut rights = std::fs::metadata(&part)?.permissions();
            rights.set_readonly(false);
            std::fs::set_permissions(&part, rights)?;
        }
        let mut f = std::fs::File::options().read(true).write(true).open(&part)?;
        // The patch as its maker's installer writes it, to check the outcome against the maker's own sum.
        let mut sum = Sum::new(size, places.len());
        let (mut used, mut end) = (0, 0);
        for &(at, len) in &places {
            ensure!(len > 0 && at >= end && at + len <= size, "a bad place");
            end = at + len;
            let mix = mixed.get(used..used + len as usize).context("pictures cut short")?;
            used += len as usize;
            let mut old = vec![0; len as usize];
            f.seek(SeekFrom::Start(at))?;
            f.read_exact(&mut old)?;
            let new: Vec<u8> = old.iter().zip(mix).map(|(a, b)| a ^ b).collect();
            sum.place(at, &old, &new);
            f.seek(SeekFrom::Start(at))?;
            f.write_all(&new)?;
        }
        ensure!(used == mixed.len(), "pictures too long");
        ensure!(sum.end() == text(p, "sha")?, "{name}: this is not the file the logos were made for");
        f.sync_all()?;
        drop(f);
        std::fs::rename(&part, &to)?;
        done += 1;
    }
    Ok(done)
}

struct Sum(sha2::Sha256);

impl Sum {
    fn new(size: u64, places: usize) -> Sum {
        use sha2::Digest;
        let mut s = sha2::Sha256::new();
        s.update(b"CARPATCH");
        for v in [2u32, 0, places as u32, 0] {
            s.update(v.to_le_bytes());
        }
        s.update(size.to_le_bytes());
        Sum(s)
    }
    fn place(&mut self, at: u64, old: &[u8], new: &[u8]) {
        use sha2::Digest;
        for v in [at, old.len() as u64, new.len() as u64, 0] {
            self.0.update(v.to_le_bytes());
        }
        self.0.update(old);
        self.0.update(new);
    }
    fn end(self) -> String {
        use sha2::Digest;
        self.0.finalize().iter().map(|x| format!("{x:02x}")).collect()
    }
}

/// Reads every line of `out/models.txt` back as the title would, from the original archive's table with the line's
/// record and chunks in it, and compares with the maker's sums: what `models` wrote is what the title will get.
pub fn check(game: &Path, pak: &Path, out: &Path, at: u64) -> Result<usize> {
    let pack = Pack::open(pak)?;
    let mut sums = std::collections::HashMap::new();
    for p in pack.head["patches"].as_array().context("logos.pak lists nothing")?.iter().filter(|p| p["archive"] == "levels.rpf") {
        for e in p["entries"].as_array().context("no entries")? {
            sums.insert(text(e, "name")?.to_owned(), text(e, "new")?.to_owned());
        }
    }
    let exe = Exe::load(&game.join("game_scarlett_master.exe"))?;
    let top = Archive::open(&exe, &game.join("levels.rpf"))?;
    let mut bases = std::collections::HashMap::new();
    for p in pack.head["patches"].as_array().unwrap().iter().filter(|p| p["archive"] == "levels.rpf") {
        let nested = p["nested"][0].as_str().context("no archive named")?;
        let a = top.nested(&exe, &find(&exe, &top, nested)?.clone(), nested)?;
        bases.insert(a.header.id(), a.base);
    }
    let data = std::fs::read(out.join(MODELS))?;
    let mut n = 0;
    for line in std::fs::read_to_string(out.join(LINES))?.lines() {
        let (name, line) = line.split_once('\t').context("a line without its name")?;
        let f: Vec<&str> = line.split(' ').collect();
        ensure!(f.len() == 7 && f[0] == "redirect" && f[5] == "02", "{name}: a bad line");
        let bytes = |s: &str| (0..s.len() / 2).map(|i| u8::from_str_radix(&s[i * 2..i * 2 + 2], 16)).collect::<Result<Vec<u8>, _>>();
        let (record, table) = (bytes(f[4])?, bytes(f[6])?);
        let word = |at: usize| u64::from(u32::from_le_bytes(record[at..at + 4].try_into().unwrap()));
        let base = bases[&u64::from_str_radix(f[1], 16)?];
        let from = usize::try_from(base + (word(12) << 4) - at)?;
        let raw = data.get(from..from + (word(8) << 4) as usize).with_context(|| format!("{name}: outside the file"))?;
        let (mut p, mut new) = (LEAD, Vec::new());
        for item in table.chunks_exact(8) {
            let w = u64::from_le_bytes(item.try_into().unwrap());
            let (len, size) = (((w >> 32) as usize & 0xFF_FFFF) << 4, ((w & 0xFFFF_FFFF) as usize) << 4);
            let before = new.len();
            flate2::read::ZlibDecoder::new(&raw[p..p + len]).read_to_end(&mut new)?;
            ensure!(new.len() - before == size, "{name}: a chunk of another size");
            p += len;
        }
        ensure!(p == raw.len() && new.len() as u64 == (word(0) & 0x7FFF_FFF0) + (word(4) & 0xFFFF_FFF0), "{name}: sizes do not add up");
        ensure!(sums.get(name) == Some(&sha(&new)), "{name}: reads back different");
        n += 1;
    }
    Ok(n)
}
