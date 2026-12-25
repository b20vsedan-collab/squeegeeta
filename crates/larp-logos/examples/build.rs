// By hand, on the player's PC: the logos made and read back. build <game> <logos.pak> <out folder> <place>
use larp_logos::build;
use std::path::Path;
fn main() -> anyhow::Result<()> {
    let a: Vec<String> = std::env::args().collect();
    let (game, pak, out, at) = (Path::new(&a[1]), Path::new(&a[2]), Path::new(&a[3]), a[4].parse()?);
    let t = std::time::Instant::now();
    println!("{:?} models in {:?}", build::models(game, pak, out, at)?, t.elapsed());
    println!("{} read back as they should be", build::check(game, pak, out, at)?);
    println!("{} sticker files, {:?}", build::stickers(game, pak, out)?, t.elapsed());
    Ok(())
}
