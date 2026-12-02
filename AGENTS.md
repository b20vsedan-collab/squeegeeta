# Squeegeeta agent handoff

Read this file at the start of each task. Update it in the same change whenever you modify the repository. Keep it
brief and replace stale status with current evidence: what changed, the revision and commands actually tested, any
unresolved failures, and the next concrete step.

## What this is

Squeegeeta runs the Xbox Series build of GTA VI on one Windows PC. Since 2026-12-02 it is
[readmet3xt-lab/foxhound](https://github.com/readmet3xt-lab/foxhound) at `94c3c5f` (GPL-3.0-or-later, a VIctory fork
tuned for NVIDIA RTX) plus the commits on top of it here. The engine before that, a VIctory/cool_fox merge, is kept
on the branch `squeegeeta-legacy` (`5ce0e0c`); its AGENTS.md holds the run history of November 2026.
`README.md` below the Squeegeeta section is foxhound's own and describes foxhound's releases and launcher.

## Target and workflow

- Target PC: GeForce RTX 3080 12 GB (driver 621.40), Ryzen 5 5600X (6 cores), 64 GB RAM, Windows 11 26200.
  No DLSS frame generation on RTX 30 cards.
- The user's checkout is `D:\GTA6\Squeegeeta\squeegeeta`; the game is `D:\GTA6\game_scarlett_master.exe`. Game files,
  caches and saves stay outside the checkout (docs/asset-policy.md).
- The user tests from PowerShell with one-line commands, one per code block (multi-line pastes arrive reversed).
  Every test run goes through `scripts\Test-Fork.ps1`, which builds, runs and zips logs, CPU/GPU samples, crash
  reports and the user's note to the Desktop. Ask for that ZIP, not screenshots.
- Cloud sessions are Linux: source work and portable checks only. Builds, GPU tests and timing happen on the PC.
- Compare runs only at the same settings and on a warm cache: a fork's first trip through the intro makes its
  pipelines while it plays (slow, black or missing objects). Time the second run.

## Status (2026-12-02)

Second-round comparison, intro cutscene, Series X, 2560x1440 native, no DLSS, warm caches, frames of 1,000+ draws:

| Build | Frame | Per frame |
|---|---|---|
| foxhound `94c3c5f` | **96-101 ms (about 10 fps)** at about 6,900 draws | 59-66 ms preparing, 15-21 ms copying back 1 MB, 14-17 ms GPU |
| Squeegeeta legacy `5ce0e0c` | 190-260 ms (4-5 fps) at 4,900-6,100 draws | 105-128 ms preparing, 52-60 ms copying back 29-33 MB |
| mandy `4b67b07` | not comparable: it made pipelines during the run | |

The user: foxhound "over 10 fps and all textures were clean and smooth and present". The frame is CPU-bound: the
submitting thread's preparation is about 60 of the 96 ms. Foxhound still drops about 300-360 draws a frame "without
a host pipeline (0 being made)" and leaves out about 600 ray-tracing passes on purpose.

Known problem in every build: at the start screen ("PLAYER (A)") a wired Xbox pad connected before the start is not
seen; unplugging and replugging it at that screen works. Enter is A when the window has focus.

## Next steps

1. User confirms `foxhound-base` (this branch) runs as foxhound did with `Test-Fork.ps1 -Fork squeegeeta`; then it
   replaces `rtx3080-baseline` and the old branch is kept as `squeegeeta-legacy`.
2. Fix the start-screen controller problem (`crates/victory-hle/src/modules/gameinput.rs`; check what changes when
   the pad is replugged).
3. Performance on the 5600X: find where the 60 ms of preparation goes (`victory_gpu::host` lines), and what the
   300+ dropped draws are (refused pipelines). Try FSR 3 frame generation for RTX 30 later; it shows frames, it does
   not make the game react faster.
4. Merge foxhound's newer commits when they help; read them before moving the pin.
