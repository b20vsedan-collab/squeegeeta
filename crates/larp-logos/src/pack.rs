//! `logos.pak` of robin00795's "Vrais Logos Voitures": which entries of which archives change, and how, as
//! differences to the player's own files. Read as its installer reads it.

use anyhow::{ensure, Context, Result};
use serde_json::Value;
use sha2::{Digest, Sha256};
use std::io::{Read, Seek, SeekFrom};
use std::path::Path;

pub fn sha(b: &[u8]) -> String {
    Sha256::digest(b).iter().map(|x| format!("{x:02x}")).collect()
}

pub fn text<'a>(v: &'a Value, k: &str) -> Result<&'a str> {
    v[k].as_str().with_context(|| format!("\"{k}\" is missing in logos.pak"))
}

pub struct Pack {
    pub head: Value,
    file: std::fs::File,
    blob: u64,
}

impl Pack {
    pub fn open(path: &Path) -> Result<Pack> {
        let mut file = std::fs::File::open(path).with_context(|| format!("opening {}", path.display()))?;
        let mut start = [0u8; 16];
        file.read_exact(&mut start)?;
        let n = u64::from_le_bytes(start[8..].try_into().unwrap());
        ensure!(&start[..8] == b"LOGOPAK1" && n < 1 << 28, "{} is damaged", path.display());
        let mut head = vec![0; n as usize];
        file.read_exact(&mut head)?;
        Ok(Pack { head: serde_json::from_slice(&head)?, file, blob: 16 + n })
    }

    /// The differences of an entry, unpacked.
    pub fn unpacked(&mut self, entry: &Value) -> Result<Vec<u8>> {
        let (at, len) = (entry["at"].as_u64().context("at")?, entry["len"].as_u64().context("len")?);
        ensure!(len < 1 << 30, "logos.pak is damaged");
        let mut z = vec![0; len as usize];
        self.file.seek(SeekFrom::Start(self.blob + at))?;
        self.file.read_exact(&mut z)?;
        let mut out = Vec::new();
        flate2::read::ZlibDecoder::new(&z[..]).read_to_end(&mut out)?;
        Ok(out)
    }
}

fn number(b: &[u8], at: &mut usize) -> Result<u64> {
    let (mut v, mut s) = (0u64, 0);
    loop {
        let x = *b.get(*at).context("differences cut short")?;
        *at += 1;
        ensure!(s < 64, "bad number");
        v |= u64::from(x & 127) << s;
        if x < 128 {
            return Ok(v);
        }
        s += 7;
    }
}

/// `old` with the differences: runs of new bytes, and copies of `old` whose place is told from where the last one
/// ended.
pub fn apply(old: &[u8], d: &[u8]) -> Result<Vec<u8>> {
    let mut at = 0;
    let size = number(d, &mut at)? as usize;
    let nops = number(d, &mut at)? as usize;
    ensure!(nops <= d.len() - at && size < 1 << 30, "differences cut short");
    let (ops, mut new) = (&d[at..at + nops], &d[at + nops..]);
    let (mut p, mut follow, mut out) = (0usize, 0usize, Vec::with_capacity(size));
    loop {
        let n = number(ops, &mut p)? as usize;
        ensure!(n <= new.len(), "differences cut short");
        out.extend_from_slice(&new[..n]);
        new = &new[n..];
        if p >= ops.len() {
            break;
        }
        let z = number(ops, &mut p)?;
        let delta = (z >> 1) as i64 ^ -((z & 1) as i64);
        let o = usize::try_from((follow + n) as i64 + delta).context("bad place")?;
        let l = number(ops, &mut p)? as usize;
        out.extend_from_slice(old.get(o..o.checked_add(l).context("bad place")?).context("bad place")?);
        follow = o + l;
    }
    ensure!(out.len() == size && new.is_empty(), "differences do not add up");
    Ok(out)
}
