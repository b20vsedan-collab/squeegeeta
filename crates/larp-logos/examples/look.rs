// By hand, on the player's PC: what logos.pak changes. look <game> <logos.pak> <out folder>
use larp_logos::rpf9::{archive::*, exe::Exe, hash};
use larp_logos::pack::*;
use std::path::Path;
fn main() -> anyhow::Result<()> {
    let a: Vec<String> = std::env::args().collect();
    let game = Path::new(&a[1]);
    let exe = Exe::load(&game.join("game_scarlett_master.exe"))?;
    let mut pack = Pack::open(Path::new(&a[2]))?;
    let list = pack.head["patches"].as_array().unwrap().clone();
    for p in &list {
        let out = text(p, "out")?;
        if !p["places"].is_null() { continue }
        let mut ar = Archive::open(&exe, &game.join(text(p, "archive")?))?;
        for n in p["nested"].as_array().unwrap() {
            let n = n.as_str().unwrap();
            let h = hash::name64(n.trim_end_matches(".rpf"));
            let e = ar.entries.iter().find(|e| e.name == h && e.ty == Some(0)).unwrap().clone();
            ar = ar.nested(&exe, &e, n)?;
        }
        let toc = ar.header.toc_size();
        let first = ar.entries.iter().map(|e| e.offset).min().unwrap();
        let mut dirs: Vec<u16> = ar.toc_chunks.iter().map(|c| c.0).collect(); dirs.sort();
        println!("{out} id {:016X} base {} toc {toc} first {first} entries {} crypt {:X} dir {:?} cols {:X?}", ar.header.id(), ar.base, ar.entries.len(), ar.header.crypt(), dirs, ar.columns);
        if out == "noms_american.carpatch" || out == "marques_fiches.carpatch" {
            for e in p["entries"].as_array().unwrap() {
                let name = text(e, "name")?;
                if out != "noms_american.carpatch" && !name.starts_with("lights") && !name.starts_with("sfb1000") { continue }
                let stem = name.trim_end_matches(".zmt");
                let h = hash::name64(stem);
                let en = ar.entries.iter().find(|x| x.name == h).unwrap();
                let old = ar.read(&exe, en)?;
                let new = apply(&old, &pack.unpacked(e)?)?;
                println!("  {name} old {} new {} ok {}", old.len(), new.len(), sha(&new) == text(e, "new")?);
                let f = name.replace('/', "_");
                std::fs::write(Path::new(&a[3]).join(format!("{f}.old")), &old)?;
                std::fs::write(Path::new(&a[3]).join(format!("{f}.new")), &new)?;
            }
        }
    }
    Ok(())
}
