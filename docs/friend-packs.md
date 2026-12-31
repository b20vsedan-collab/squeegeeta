# Packs for a friend: how to make one that doesn't break

A friend pack is one converted vehicle in a zip, for somebody who does **not** have our launcher: unzip, double-click `1-Install.cmd`, play. This is how to make
one after a conversion. For the conversion itself: [vehicle-modding.md](vehicle-modding.md), [motorcycle-modding.md](motorcycle-modding.md).

The tools are in `scripts/car-tools/friend-pack`. No model, texture, game file or loader goes into git: those stay on the PC.

## The rules

1. **Never pack by hand and never patch one pack.** Add the vehicle to `packs.json` and make *all* packs again with `make-pack.py`. Packs made together know each other.
2. **Nothing is sent before `test-pack.py` says `ALL GOOD`.** "The files are in the zip" and "it installs" prove nothing: the pack of December 29 passed both and crashed the game.
3. **Whatever else of ours is in stays in.** An installer adds its own vehicle and takes none away, whichever version the others are.
   **Any order.** The friend may put the mods in and take them out in any order, twice, half, over an old version. No instruction may say "first this one, then that one". If one is needed, the installer is wrong.
4. **One installer.** `Mod.ps1` is the same file in every pack. What differs is in `data\pack.txt`. A fix goes into the one file, and all packs are made again.
5. **When one pack changes, send all of them again**, or at least every one the friend has. Same file names, so tell them to delete the old zips.
6. **The friend's PC is not ours.** No car pack in front, no renamed shop entries, no VISE scripts, no launcher of ours. Whatever the vehicle needs from those must be in the pack or in its readme.
7. Say what was tested and what wasn't. The test is no game: until the friend has driven it, it is "not seen in a real game".

## Making one, step by step

On the PC, in `Documents\ChatGPT\SqueeGTA` (the work folder). `friend-pack` there has the tools, `template` (the loader and two small loader files), `designs`, `out`.

1. The vehicle is finished and seen in the game by the user, in our launcher.
2. Its launcher pack folder (`own-cars.txt`, `own.bin`, `own-packs.txt`, `own-packs.bin`) must hold **all** vehicles that have a friend pack, with a version of the shared tables for every mix of them.
   Put that folder in `packs.json` as `source`.
3. Add the vehicle to `mods` in `packs.json`:

   | Field | What |
   | --- | --- |
   | `id` | short, small letters and digits, never changed again: it is the folder on the friend's PC |
   | `key` | the vehicle's key in `own-cars.txt` |
   | `title`, `donor`, `spawn` | the real name, the game's vehicle it replaces, the **exact** spawn name (`blista2`, not `blista`; `double`, not `doublet`) |
   | `folder` | name of the folder and the zip |
   | `stickers`, `designs` | only with painted liveries: the ids whose designs are in the file, and the file. **The newest must hold all the earlier ones' too** |

4. Write `readme/<id>.txt`. Copy one of the others: the parts about installing and about the other mods are the same in all.
5. Take the newest tools, then:

   ```bash
   python -I friend-pack/tools/make-pack.py . D:/GTA6 friend-pack/out
   ```

   It stops by itself if a line points outside its data, an archive doesn't start where we think, or any set of the mods gives other data than our launcher.
6. Close the game (the installers refuse while it runs) and test. The real game folder is only read:

   ```bash
   python -I friend-pack/tools/test-pack.py friend-pack/out D:/GTA6 friend-pack/scratch friend-pack/before-dec30 friend-pack/before-fireblade-downloads zx6r/share/old
   ```

   With three mods about 20 minutes and 6 GB on the drive, with four three times as many steps. Nothing may run that is called squeegta, larp or vodka. The last folders have older packs, as many as there are: **keep a copy of every version that went to a friend** and add its folder here. `open` at the end: the game may run meanwhile. `rest`: without the orders (two tests can run at once, in two scratch folders).
7. `ALL GOOD`: copy the folders from `out` to `Downloads`. Keep pictures (`caps`) that are there. Then the text for the friend, below.

## What the friend has to be told

```text
1. Close the game and your launcher
2. Delete the old folder and zip of this mod, if you have one, and extract the new zip (don't run it from inside the zip)
3. Double-click 1-Install.cmd. If it asks, paste the path of your launcher's folder (the one with larp.exe, vodka.exe or loserways.exe)
4. Start the game and spawn <SPAWN NAME>

Take it out: 2-Uninstall.cmd     Look: 3-Check.cmd
You can install and uninstall my mods in any order. Uninstall before you verify or repair the game.
```

There is no version menu, no write option and no `backup.dat`: texts of other installers don't fit this one. `CREDITS.txt` is not in the zips (the user took it out).

## If it goes wrong at the friend's

Ask for a picture of the installer's window (3-Check.cmd) and VODKA's **Copy diagnostics**, then look here:

| What is seen | What it is |
| --- | --- |
| `archive="levels.rpf" ... read=0 hr=0x80070026`, then `0xC0000005` | The game read past the end: wrong places in the pack (the mistake of December 29), or the loader isn't running while its list is. Compare `offset` with the pack's lines |
| Game starts, vehicle is the game's own | Loader not loaded: antivirus took `opensix_lite.dll`, or native mods are off in the launcher. `opensix-mods.log` must say `Lite: active` and `Lite: packs active` |
| `levels validation failed, leaving stock data in use` | The game's files have a new date (moved, repaired): 1-Install.cmd again. Or all data together is over 4 GB |
| "Another mod changed the game's vehicle stickers" | Another livery mod is in. Take it out or repair the game's files. Nothing was changed |
| "don't know each other yet" | Packs made at different times: send all of them, made together |
| One of my vehicles is gone after another went in | An installer from before December 31 took out an older copy. Run the newest 1-Install.cmd of the one that is gone |
| "The ZFT version of one of these mods is in" | Both kinds at once. ZFT for all, or installers for all |
| "change the same vehicle" | Two mods for one donor. Only one can be in |
| "Close the game and its launcher first" | It is still running, perhaps in the background |

## How it works, and why

**Places.** The loader (OpenSix Lite) acts as if `levels.rpf` and `packs.rpf` went on behind their end: there it gives the game the data of `mods\*.o6tail`. A line of `opensix-lite.txt` says where an
entry's data is, counted in 16s **from the start of its own archive** inside the .rpf (`START` in `friendpack.py`; the archive has `9FPR` there and its id 16 bytes on, always on a 4K boundary).
Our launcher has the real-cars pack's data in front (3,581,126,640 bytes in levels, 131,084,112 in packs: `front` in `packs.json`); a friend has nothing in front. Lines copied as they are point 3.58 GB too far.
In a pack every line is written as if its mod were alone; the installer moves it on by what stands in front.

**One result for each set of mods.** What the mods share is never edited, only made again: from the folders in `<game>\mods\friend-mods`, sorted by id, beside the old files, then put in their place. So the
result depends on which mods are there and not on how they came there. Until everything is ready nothing is touched ("Nothing was changed" is true), and `made.txt` says `not finished` while files are swapped: any
installer or uninstaller run after that mends it.

**Shared tables.** Some entries belong to several mods: the parts list `F7E8` in packs (all of them) and the size table `73A8` of the sport bikes. Two lines for one entry must never be in the list. Their lines carry
a tag: `@cbr,crx,zx6r:cbr+zx6r` counts if of those three exactly these two are there. If several fit, the one that knows the most mods counts. So an older pack works with a newer one, in any order; the newer one brings the tables.
`*` always counts.

**Painted liveries** go into the game's own sticker file (`ttdb_vehicles_loose_1_1.ttpf`, 890 MB): the game's is kept whole (`stickers-original.ttpf`, checked by checksum), designs go into a fresh copy, never into one that has been changed.
Uninstalling puts the original back. A file changed by somebody else is never overwritten.

**What was there comes back.** Another pack for the same loader goes to `friend-mods\before` after a question and comes back with the last mod out. The same for another build of the loader.

**An install never takes another of these mods out.** Packs from before December 30, 2026 (folder `friend-cars`) are taken over: their vehicles' data is the same as now, so only the lists around it are made
again, from `data\older\<id>` (tags in today's way, the designs, checksums of the two data files it is good for). `make-older.py` made those once, into the work folder's `friend-pack/older`; `make-pack.py` puts
them in every pack. Only a copy whose data isn't known can't stay; the installer says so. (Until December 31 the new installer removed all of them, the repaired ones from late December 29 too: a friend's
working ZX-6R went when he put in a CBR, with one line of text about it.)

**The ZFT (stream) version beside it.** Both kinds bring their own version of the same tables. If one of our folders is in the launcher's `packages`, `1-Install.cmd` says no and changes nothing (`streams` in `pack.txt`).

## What the test does

It unzips the finished zips into a scratch game folder (the big archives have only their first and last bytes and take no room), starts a small program named `vodka.exe` that loads the pack's own loader, and reads every entry through it, at the
place the game would. It compares with the data that was packed. It does that after:

- every step between two sets of mods, in and out: that covers every order. The files must be the same bytes each time a set comes back, and nothing may be left when all are out
- twice in, twice out, out without having been in
- an install stopped half way, mended by any of the others
- another car pack and another loader there first
- the game repaired with the mods in; the loader taken by an antivirus
- another mod in the sticker file, before and after ours
- older packs in five mixes, under each new one, for any number of folders with older packs (also of today's kind, made at another time): all others stay, and the uninstaller takes only its own
- an old installer over new packs; an older copy that isn't known; the ZFT version beside it

It can't see: how the vehicle looks, whether the friend's launcher loads native mods, and anything in the game itself.

Lessons of its making: the loader serves only reads on an ordinary (synchronous) handle that name their place; reads on an overlapped handle pass it by and look like a broken pack. It wants the archives' real first bytes.
A test that uses the same wrong number as the pack finds everything right (that hid the December 29 mistake), so `friendpack.py` has the choosing rule a second time, apart from `Mod.ps1`, and the places come from the game's own files.
Python's `truncate` fills a file with real zeros on Windows, 76 GB of them: `seek` and write the end instead.

**Changing `Mod.ps1`:** if the way of tagging or the folder changes, raise `format` in `pack.txt`: an installer refuses a mod of another format instead of guessing. Then make and test all packs again, with the packs before it as old ones.

## Stream versions (VISE, no loader)

`make-stream.py` turns the finished packs into one VISE package folder each: `packages/<id>/` with `stream/`, `textures/`, `tables/` and
`vise.mod.json`. No OpenSix Lite, no installer, and no file of the game is changed or shipped. Needs VISE 1.2.2 (the first with `tables/`).

| In the pack | In the stream version |
| --- | --- |
| Models (`.zft`, `.zdr`) by redirect | the same data as loose files under their own names. In front: `RSC8`, the version, both sizes |
| `vehicles_*.psin`, the liveries' palette file | `tables/*.s21diff`: only the bytes that differ from the game's |
| `lights_and_vehicleinfo` | the same. A diff must keep the size, so nothing is added at the end: a list of hidden bones points at the same set somewhere else in the block, or is written over the list it replaces, if no other record reads that |
| Pictures added to the sticker file | `textures/*.dgtex` (add). A new picture's name must sort after the pool's last one, so they get new names, also in the palette file |

- **A table several mods change:** `vehicles_motorbikes.psin` ends in a checksum, and VISE only makes it again for the tables it knows. Each
  bike's changes there are two blocks of its own (sizes). `quiet` sets the lowest byte of the last six sizes of a block (a millionth of each)
  so that the running sum leaves the block as the game's own does. So the game's checksum is right with any set of bikes, and a new bike
  needs nothing. (Until the Fireblade a pair of filler bytes did it, for two bikes only.)
- **All stream packs are made and sent together.** The pictures get their new names in one go, and the versions from before the Fireblade (morning
  of December 30, 2026) have the other checksum trick: old and new can't be mixed. The readmes say so.
- **One zip has both:** in `Downloads` the ZFT zip (`<name>-ZFT Install.zip`) lies beside the installer's zip and also inside it, next to the
  installer's folder. The friend uses one of the two, never both. `to-downloads.py` in the PC's `friend-pack` folder puts it all there (after `ALL GOOD`).
- **Lists that grew** need room: the game's same list elsewhere, the replaced one's place, or two such places with a one-word list between them,
  which is then read from its copy ("moves aside"). A traffic bike whose list only gains the default sticker keeps the game's.
- **Entries whose name isn't known** (`00f08010`, `018c8010`: names from OpenSix, not the game's) go by number, with the number of the
  archive they are in.
- Make them: `names.cs` (names, kinds and numbers of the packs' entries, and the game's own tables, which stay on the PC), then
  `make-stream.py`. It checks every set of the mods: tables, lists, checksums.
- `vise-test.cpp` runs VISE's own code (its source on the include path) on the result and the game's files: packages, names, versions,
  merged tables, picture pool. All right for each and for the three together, and for the Fireblade alone and all four, with 1.2.2 (December 30, 2026). Not yet seen in the game.
