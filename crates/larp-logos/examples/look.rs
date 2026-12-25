// By hand, on the player's PC: what logos.pak changes besides models, as text. look <game> <logos.pak> [<folder for the one changed file that is no resource>]
use larp_logos::pack::{apply, text, Pack};
use larp_logos::rpf9::{archive::Archive, exe::Exe, hash};
use std::path::Path;

fn strings(b: &[u8]) -> Vec<String> {
    b.split(|c| !(32..127).contains(c)).filter(|s| s.len() > 3).map(|s| String::from_utf8_lossy(s).into()).collect()
}

fn main() -> anyhow::Result<()> {
    let a: Vec<String> = std::env::args().collect();
    let game = Path::new(&a[1]);
    let exe = Exe::load(&game.join("game_scarlett_master.exe"))?;
    let mut pack = Pack::open(Path::new(&a[2]))?;
    for p in pack.head["patches"].as_array().unwrap().clone() {
        let Some(n) = p["nested"].as_array().and_then(|n| n.first()) else { continue };
        if p["archive"] == "data.rpf" {
            continue;
        }
        let n = n.as_str().unwrap();
        let top = Archive::open(&exe, &game.join(text(&p, "archive")?))?;
        let h = hash::name64(n.trim_end_matches(".rpf"));
        let e = top.entries.iter().find(|e| e.name == h && e.ty == Some(0)).unwrap().clone();
        let ar = top.nested(&exe, &e, n)?;
        for e in p["entries"].as_array().unwrap().iter().filter(|e| e["virt"].is_null()) {
            let name = text(e, "name")?;
            let h = hash::name64(name.trim_end_matches(".zmt"));
            let Some(en) = ar.entries.iter().find(|x| x.name == h) else { println!("{name}: ?"); continue };
            let old = ar.read(&exe, en)?;
            let new = apply(&old, &pack.unpacked(e)?)?;
            if let (Some(to), 0) = (a.get(3), en.rsc_at) {
                std::fs::write(Path::new(to).join("old.psin"), &old)?;
                std::fs::write(Path::new(to).join("new.psin"), &new)?;
            }
            let (o, w) = (strings(&old), strings(&new));
            let gone: Vec<_> = o.iter().filter(|s| !w.contains(s)).take(4).collect();
            let come: Vec<_> = w.iter().filter(|s| !o.contains(s)).take(6).collect();
            println!("{n} {name} resource {} chunks {} {} -> {}: {gone:?} -> {come:?}", en.rsc_at != 0, en.chunk_fmt, old.len(), new.len());
        }
    }
    Ok(())
}
