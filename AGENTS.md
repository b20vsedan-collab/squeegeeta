# Squeegeeta agent handoff

Read this file at the start of each task. Update it in the same change whenever you modify the repository. Keep it
brief and replace stale status with current evidence: what changed, the revision and commands actually tested, any
unresolved failures, and the next concrete step.

## What this is

Squeegeeta runs the Xbox Series build of GTA VI on one Windows PC. Since 2026-12-03 it is
[TrustNo1/Darner](https://codefloe.com/TrustNo1/Darner) (GPL-3.0, trustno1's successor to VIctory-NVIDIA; switches
are `DARNER_*`, the app is `darner.exe`, crates `darner-*`) at `de8d420`, plus the commits on top of it here. The
base commit is a merge whose first parent is Darner's `de8d420` and whose second is this fork's previous history.
Darner's own notes are in `docs/darner-AGENTS.md`: their rules about Darner's issue tracker and pull requests are
for Darner's repository, not this one; nothing is posted to codefloe from here.

Earlier engines, kept on branches: `squeegeeta-foxhound` (`98785d2`, foxhound `94c3c5f` plus ours, 2026-12-02 to
2026-12-03; its AGENTS.md holds every run of those days), `squeegeeta-legacy` (`5ce0e0c`, November 2026).
Darner updates: it is a normal git history on codefloe (`git fetch` from
https://codefloe.com/TrustNo1/Darner.git works from the cloud container). Read new commits before taking them; run
them as `-Fork darner` at a new pin first when in doubt.

## Target and workflow

- Target PC: GeForce RTX 3080 12 GB (driver 621.40), Ryzen 5 5600X (6 cores, 12 threads), 64 GB RAM, Windows 11
  26200, **Resizable BAR on since 2026-12-03** (Darner logs "card memory the CPU maps supported=true"). No DLSS
  frame generation on RTX 30 cards. NVIDIA Shader Cache Size: Unlimited.
- The user's checkout is `D:\GTA6\Squeegeeta\squeegeeta`; the game is `D:\GTA6\game_scarlett_master.exe`; NVIDIA
  Streamline under `D:\GTA6\streamline`. Game files, caches and saves stay outside the checkout
  (docs/asset-policy.md, `cargo xtask policy`).
- The user tests from PowerShell with one-line commands, one per code block (multi-line pastes arrive reversed),
  and one test at a time: wait for the ZIP before giving the next. Every test goes through `scripts\Test-Fork.ps1`,
  which builds, runs and zips logs, CPU/GPU samples and the user's note to the Desktop. Ask for that ZIP.
- `Test-Fork.ps1 -Fork squeegeeta` now builds `-p darner` here and starts Darner's own `scripts\play-nvidia.ps1
  -NoMenu -Res 1440 -Dlss <mode> [-SeriesS]` (`-Set 'DARNER_X=v,...'` adds switches; cache, saves and logs under
  `%LOCALAPPDATA%\darner`). `-Fork darner` is Darner as it comes at the pin; `-Fork foxhound-base` the previous
  engine. The user's usual run: `-Fork squeegeeta -SeriesS` (DLSS Quality is the default).
- Darner makes every shader at the first start of a new build path (its window says so); a rebuild at the same
  path reuses the driver's cache. The first run of a new path is not comparable: time the second.
- Cloud sessions are Linux: source work and portable checks only. Type-check for Windows in a scratch worktree:
  `cargo clippy -p darner --target x86_64-pc-windows-msvc` (release and `--features diagnostics`, `-D warnings`).
  If MSVC-only crates break the check (blake3 `pure`, mimalloc), swap them in the scratch copy only, as on foxhound.

## Status (2026-12-03)

Same PC, Series S profile, DLSS Quality, warm pipelines, Resizable BAR on; median frame of the 5-second lines under
120 ms, by draws a frame:

| Build | ~3,000 draws | ~4,000 | ~5,000 | 5,500+ | Submitting thread preparing |
|---|---|---|---|---|---|
| **Darner `de8d420`** (ZIP `squeegeeta-test-darner-20261202-202655`) | **41 ms (24 fps)** | 50 | 57 | 83 | 28-37 ms |
| foxhound base + ours (`93c4574`, ZIP `...-squeegeeta-20261202-205319`) | 48 | 60 | 74 | 84 | 40-47 ms |

Darner with Resizable BAR off (first run): 49 / 57 / 57 / 67 ms. The user: Darner "way better fps", ours "visually
better ... less missing textures". The user chose Darner as the base plus our fixes.

## What carries over from the foxhound period (details: branch `squeegeeta-foxhound`, AGENTS.md)

- **The heap's refresh on the card** (`VICTORY_CARD_FROM_TITLE`, foxhound-base `crates/victory-gpu/src/shadow/
  from_title.rs`): the page parts the title writes in its 174 MB graphics heap went up by `CopyBufferRegion`
  straight from the title memory opened in place (`port::place_in`; xmem must lay the 32-bit graphics pages out in
  section order, `arrange`), only for 64 KiB pieces no merge found shader-written, learned pieces kept by the
  copy's size and offset (the heap's address changes every run) and widened to 1 MB; a fast piece later found
  shader-written takes the card's bytes. Measured there: submitting thread 61.8 -> 49.8 ms, heavy frames 68 -> 55
  ms. Darner's `shadow.rs` differs (`DirtyRanges`, `pagebuf::Plan`, `card_dirty_runs`): a port, not a cherry-pick.
  Darner has its own experiment for the same heap (`DARNER_HEAP_TWIN`, off; needs BAR): read it first.
- Port 1 (graphics heap in place) is slower on RTX 30 here, as Darner found; leave it off.
- Faces: Darner has its own face handling (`facewatch.rs`, `shader_cache.rs`); check faces in the first runs.
- FSR 3 frame generation crashed foxhound here entering the world; Darner has its own (F1, FRAME GEN TYPE).
- Mandy's renderer port 2 (descriptor marks; heap sync was 12.9 ms a frame of a helper thread on foxhound) and
  mandy's measured simulation steps: candidates; check whether Darner has equivalents first.

## First run of this base (2026-12-03, `aa06ed2`, ZIP `squeegeeta-test-squeegeeta-20261202-211013`)

A new test scene: the user now starts from a save past the prologue (the prologue's numbers above are not
comparable with it). First start of this build path (pipelines made in play, up to 2,093 at once; 7 frames over
150 ms). Frames under 120 ms: 3,500-4,500 draws 52 ms (19 fps, 31 samples), 5,500+ 60 ms (28 samples); submitting
thread in heavy frames 45.9 ms: lists' steps 20.8 (refreshes 8.9, fills 3.4), copies in the card's memory 7.8,
asking 5.6, waiting for the submission lock 5.7, sending 2.7. Card 65 % busy, idle 15 ms behind the submitting
thread.

**The card-side refresh port is dropped:** Darner's play defaults turn on `DARNER_HEAP_TWIN=1` (`heap_twin.rs`):
with Resizable BAR the title's graphics heap is private write-watched memory with a twin in mapped card memory,
the CPU writes the changed 4 KiB parts straight into it, shaders use the twin, nothing is compared. Here about
0.3 ms a frame on the submitting thread plus 5.8 ms on its own thread in heavy play: what `VICTORY_CARD_FROM_TITLE`
did, done better. (It relies on shaders' writes in the heap never being needed by the CPU, and on the CPU not
writing a 4 KiB part shaders wrote: watch for the NPC-contact flicker seen with ours.)

## Baseline in the new scene (2026-12-03, `aa06ed2`, ZIP `squeegeeta-test-squeegeeta-20261202-215818`)

Second start, 5.5 minutes, still up to 730 pipelines being made at once in places (not fully warm). Frames under
120 ms: 4,500-5,500 draws 54 ms (10 samples, prep 36.7), 5,500+ 70 ms (4); one hitch. Submitting thread in heavy
frames 46.5 ms (as the first run). Card 75 % busy, idle 10.5 ms behind it. The user: "some flickering in the
distance as i moved ... a brief flash like textures loading or unloading". The log: 6,175 textures picked by index
waiting for upload, "neutral shown 78,392" (the gray stand-in, white on lit surfaces, until a texture's upload
runs), no evictions, the card at 9.5 of 10.8 GB. `DARNER_NO_NEUTRAL` (off by default; `descriptor/noneutral.rs`):
1 shows instead the upload ahead of the draw, a tiny CPU-made copy of the right texture, or what the slot showed.

## `DARNER_NO_NEUTRAL=1` dropped (2026-12-03, ZIP `squeegeeta-test-squeegeeta-20261202-230532`)

About 2 fps in the world (334-763 ms frames at 4,000-10,800 draws), nothing being made: its tiny copies of the
right textures, detiled on the CPU, were made 9,799 a minute and cost 300,611 ms in all (the longest 78 ms).
Unusable here. Alternatives not tried: `DARNER_KEEP_SHOWN=2` or `3` (keep the slot's earlier texture of the same
dimension; 3 also hurries the slot's upload), which covers only part of the stand-ins (in the baseline run, of
78,392 shown, 54,231 slots had shown nothing before).

## Baseline attempt (2026-12-03, `2e2d3dc`, ZIP `squeegeeta-test-squeegeeta-20261202-232414`)

Only about 85 s in the world (loading took most of the 5.5 minutes), at a heavier spot: 8,200-10,600 draws, frames
69-85 ms (about 72 ms, 14 fps), preparing 38-50 ms (submitting thread 52 ms: lists' steps 24.9, refreshes 11.1,
copies in the card's memory 8.4, submission lock 5.6, asking 5.7). Card 75 % busy (about 54 ms), idle 10.5 ms
behind the submitting thread and 8 ms waiting for the title. At ~10,000 draws both sides are near their wall.
The user: "flickering persists". `Test-Fork.ps1 -CpuProfile` now works for squeegeeta and darner too
(`DARNER_PROFILE`, same schedule as foxhound's; the ZIP's `victory.exe`/`victory.pdb` are then darner's).

## Baseline in the new scene, 7 minutes (2026-12-03, `57b8115`, ZIP `squeegeeta-test-squeegeeta-20261203-081516`)

108 five-second lines in the world, frames under 150 ms by draws: 1,000-3,000 53 ms (7 lines, prep 32),
3,000-5,000 61 (6, prep 35), 5,000-7,000 70 (31, prep 41), 7,000-9,000 77 (38, prep 41), 9,000+ 81 (20, prep 47);
6 hitches over 150 ms; at most 10 pipelines being made. Card 60 % busy, idle 17.4 ms a frame behind the submitting
thread and 12.2 ms waiting for the title (the title's own threads hold the frame too). **No profile was written**: Darner compiles its sampler (`profile`, `stacks`) and the
unwind it uses (`crash::unwind_copy`) only into diagnostics builds. Now in every Windows build and started in
release from `run.rs` (`profile_on_schedule(|| 0)`), as on foxhound. Clippy clean for Windows, release and
diagnostics, `-D warnings` (scratch copy with blake3 `pure` and `std::alloc::System` for mimalloc). The ZIP was
40 MB (darner.exe and its PDB): `Test-Fork.ps1` now also writes 25 MB parts when over 28 MB.

## Next steps

1. The profile run again (`-Fork squeegeeta -SeriesS -CpuProfile`); symbolize with the ZIP's `victory.exe`/`.pdb`
   (darner's, by the script's naming).
2. Then the submitting thread's largest parts and Darner's own switches marked as faster but off; mandy's port 2
   if Darner has none. The distant flashes: `DARNER_KEEP_SHOWN=3`, or more texture upload time a pass, later.
