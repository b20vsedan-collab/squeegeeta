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

## Next steps

1. First run of this base as `-Fork squeegeeta -SeriesS` (a new build path: shaders made at the start), then a
   second for timing; look at missing textures against foxhound-base (the user's main complaint about Darner).
2. Port the card-side refresh onto Darner's `shadow.rs` behind `DARNER_CARD_FROM_TITLE` (off), with the fixes
   above; test it against the plain base.
