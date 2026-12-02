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

This tree, `fa284c5` (foxhound plus docs and scripts), matched foxhound on its second, warm run (ZIP
`squeegeeta-test-squeegeeta-20261201-191523`): 98-108 ms (9-10 fps) at 5,200-6,700 draws, 60-100 ms preparing,
about 1 MB copied back. Its first run was slow (about 3 fps) because the new executable's pipelines were still
being made during the intro: after any new build, warm up once and time the second run. It became
`rtx3080-baseline` on 2026-12-02 through a merge that keeps this tree and records the previous engine's history as
its second parent.

Start screen ("PLAYER (A)"): on 2026-12-01 no build saw the wired Xbox pad until it was replugged. The user reports
it does not recur on later starts and suspects Windows, not the layer. Replugging, or Enter with the window focused,
gets past it. Investigate only if it comes back.

## Pipelines made ahead (2026-12-02)

foxhound records every pipeline the title creates (`known-pipelines.bin`, about 88,600 after the first session:
practically the whole game) and the launcher's `victory warm` makes them in child processes before the start, so
the driver's disk cache has them. `warm-done.txt` marks each as made under a fingerprint of translator, driver and
sampler order. The driver keeps its cache per program path, but the fingerprint did not include the path: the
first run from the user's checkout (a new path after `fork-foxhound`) took the warm-up as done (about 20 s instead
of 15 min) and made every pipeline while it played (about 3 fps). The fingerprint now includes the executable's
path (`pipeline/known.rs`), so a new path warms up again. Whether a rebuild at the same path also empties the
driver's cache is unknown: if a run after a rebuild shows many pipelines made while playing, add the executable's
identity too. `Test-Fork.ps1` now saves the launcher's console (`console.log`, the warm-up's counts and times),
the warm-up's bad and slow lists, and warm-done counts per fingerprint (run.json).
Type-checked for Windows on Linux in a scratch copy with blake3/pure and mimalloc swapped for the system heap
(both need MSVC); not built or run on Windows yet.

## Run of 2026-12-02 at `17c62a5` (ZIP `squeegeeta-test-squeegeeta-20261201-193322`)

- The warm-up made all 88,566 known pipelines for the new fingerprint in 1,937 s (22 without a host pipeline, none
  crashed; median 3 ms each, p99 3.8 s, longest 43 s). During play "being made" stayed 0: nothing was compiled in game.
- The user waited about 21 minutes on the start screen (13 draws/frame), then about 90 s of the intro. Heavy frames
  (4,200-6,600 draws): 67-89 ms, 11-15 fps, against 96-108 ms before. 42-76 ms preparing, about 1 MB copied back.
- Still 300-600 draws a frame dropped "without a host pipeline (0 being made)". Their reasons were counted only in
  diagnostics builds; `pipeline::note_drop` now counts them in every build, and the release 5-second line names the
  eight most frequent (`dropped N/frame without a host pipeline: <reason>`). Clippy clean for Windows (release and
  diagnostics, `-D warnings`) in a scratch copy; not built on Windows yet.
- The next run is also the test of whether a rebuild at the same path keeps the driver's cache: the warm-up will
  take itself as done; if pipelines are "being made" during play, the fingerprint needs the executable's identity.

## Next steps

1. Read the dropped-draw reasons from the next run and fix the largest group. Then the 5600X: find where the
   40-75 ms of preparation goes (`victory_gpu::host` lines). Try FSR 3 frame generation for RTX 30 later; it shows frames, it does
   not make the game react faster.
2. Merge foxhound's newer commits when they help; read them before moving the pin.
