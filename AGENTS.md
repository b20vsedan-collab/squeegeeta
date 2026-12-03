# Squeegeeta agent handoff

Read this file at the start of each task. Update it in the same change whenever you modify the repository. Keep it
brief and replace stale status with current evidence: what changed, the revision and commands actually tested, any
unresolved failures, and the next concrete step.

## What this is

Squeegeeta runs the Xbox Series build of GTA VI on one Windows PC. Since 2026-12-02 it is
[readmet3xt-lab/foxhound](https://github.com/readmet3xt-lab/foxhound) (GPL-3.0-or-later, a VIctory fork tuned for
NVIDIA RTX) plus the commits on top of it here; the code is foxhound `94c3c5f` with our changes (the update to
foxhound `7dbcdcb` was tried and rolled back the same day, see below). Foxhound
rewrote its history after `94c3c5f`, so updates are applied as the diff between its old and new commits
(`git diff --binary <old> <new> | git apply -3 --index`), not merged; then compare our code with theirs
(`git diff <new> -- crates apps`) and drop our changes they made too. The engine before that, a VIctory/cool_fox merge, is kept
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

## Run of 2026-12-02 at `8e930a0` (ZIP `squeegeeta-test-squeegeeta-20261202-084501`)

- Rebuild at the same path: the warm-up took itself as done (0 to make) and nothing was made in game ("being made"
  0 all run). The driver's cache survives a rebuild at the same path: updates need no new warm-up; a new folder or
  a new driver does.
- Every dropped draw is on purpose: 440-710 a frame "shades ray-tracing hits without BVH" (the title's ray-traced
  passes, ray tracing being off) and about 2 named in `VICTORY_LEAVE_OUT` (decal heap defragmentation, heat haze).
  No missing-picture bug behind the drop count.
- Heavy window (5,165 draws, 89.5 ms/frame, 11.2 fps): the PC's CPU 89 % busy over all 12 threads (typeperf), the
  card 76 % (nvidia-smi), the card idle 22 ms a frame behind the submitting thread. The submitting thread 77 ms:
  15.7 asking the write watch, 36.0 in the lists' steps (21.4 refreshes, 7,435 of 8,531 known to copy nothing),
  13.5 copies in the card's memory. The eight list-translation threads (`VICTORY_THIN`) 347 ms of CPU a frame
  (42,698 calls), about four of the twelve hardware threads. Descriptor records 25.5 ms. The 5600X is saturated:
  gains have to come from less CPU work, not more threads.
- `Test-Fork.ps1 -Set 'VICTORY_X=v,...'` passes extra settings to the launcher (recorded in run.json). First
  experiment: `VICTORY_THIN_THREADS` (default 8) at 4 and 6, against this run.

## CPU profile in release builds (2026-12-02)

The sampling profiler (`VICTORY_PROFILE`, `crates/victory-loader/src/profile.rs`) was compiled into diagnostics
builds only; a diagnostics build is another executable path and so another 30-minute warm-up. It is now in every
Windows build (idle unless set; frame phase 0 without diagnostics). `Test-Fork.ps1 -CpuProfile` sets 30-second
windows back to back from 60 s to 1,800 s (each written when it ends, `profile-NNNN.txt` in the ZIP, seconds since
the layer started) and adds `victory.exe` and `victory.pdb` (our build, no game data) to the ZIP. Symbolize here with
`llvm-symbolizer --obj=victory.exe` (installed in the cloud container), addresses as image base 0x140000000 + rva
if the executable keeps its preferred base. Clippy clean for Windows, release and diagnostics, in a scratch copy.

## First CPU profile (2026-12-02, `faa5b65`, ZIP `squeegeeta-test-squeegeeta-20261202-085719`)

Release build, 30-second windows 90-240 s, 6 symbolized (`llvm-symbolizer --obj=victory.exe`, base 0x140000000).
Heavy frames over the run: median 72 ms (13.8 fps) at 4,200 draws, 55-58 ms (17 fps) under 3,200 draws.

- CPU per window: about 8.5 of 12 hardware threads; the title's threads 3.5, the eight list threads 2.0-2.9, other
  layer threads about 1.9, the submitting thread (`victory-submit`) only about 0.5.
- The list threads are idle 67 % of their samples (waiting for work in `thin::start`): translation is not the wall,
  eight threads are more than needed. The title's threads wait 84 % of their samples (in Windows, from their code).
- The submitting thread is the critical path and mostly waits: 13 % in `AskedFirst::wait` (host.rs:7004, the
  write-watch asking begun on `victory-ask`, which asks a few thousand ranges one after another with
  `GetWriteWatch`), 9 % in `relay_wait` (host.rs:6897, flights landing whose writes it reads), 8 % in the
  refreshes' wide wait (host.rs:10055), 4.5 % submit itself, 3.5 % `victory_safe_copy_at` reading title memory.
- `VICTORY_ASK_THREADS` (one `ask_ahead`'s runs on several threads) was tried and removed: same scenes, heavy
  windows only, the submitting thread's wait for the asking went from 6.7 % to 13.8 % of its time with 3 threads
  (frames 100 vs 95 ms, noise). The kernel answers one process's write-watch askings one at a time.
- The user's short A/B of `VICTORY_THIN_THREADS` 4 vs 6 (12 heavy samples each) was noise; the user felt 4 better.

## A/B of 2026-12-02 (ZIPs `...-091247` THIN_THREADS=4, `...-092446` plus ASK_THREADS=3; same scenes, user)

Heavy frames (3,000+ draws, 315-333 five-second lines): 95-100 ms. The card was busy about 64 ms of each frame
(idle 36 ms: 26-33 behind the submitting thread, 3-8 waiting for the title). So 30 fps needs the card's work cut as
well as the CPU's: at native 2560x1440 these scenes cannot pass about 15 fps on the RTX 3080 however fast the CPU
side gets. `play-foxhound.ps1` now runs 4 list threads (`VICTORY_THIN_THREADS=4`). `Test-Fork.ps1 -Dlss <mode>`
runs DLSS Super Resolution (works on RTX 30) with NVIDIA's Streamline SDK found under `-Streamline` (default
`D:\GTA6\streamline`); next: DLSS quality/balanced/performance against off, same scenes.

## DLSS and foxhound update (2026-12-02)

- Same scenes, heavy frames: native 1440p 95-100 ms; DLSS Quality 72 ms (about 14 fps, card about 47 ms busy, idle
  20 ms behind the submitting thread); DLSS Performance 74 ms and looked worse (user). The card's remaining work is
  mostly not resolution-bound, and the CPU side is the wall again. `Test-Fork.ps1` now defaults to `-Dlss quality`
  (off, with a warning, when no Streamline is found).
- Submitting thread in DLSS Quality heavy frames: 57.6 ms; 31.8 in the lists' steps (18.8 refreshes, 7,546 a frame in
  40 flushes, 6,683 known to copy nothing), 10.9 asking the write watch, 6.1 copies in the card's memory.
- Applied foxhound `94c3c5f..7dbcdcb` (565 commits). Foxhound made two of our changes itself the same day: the
  warm-up fingerprint with the executable's path, and the release log's drop reasons; ours were dropped for theirs.
  Our code difference from foxhound is now only the sampling profiler in release builds (loader `lib.rs`, `run.rs`)
  and `VICTORY_THIN_THREADS=4` in `play-foxhound.ps1`. Clippy clean for Windows, both builds. The translator
  changed upstream: the next start translates shaders again and warms up all pipelines (about 30 min, once).

## Foxhound `7dbcdcb` rolled back (2026-12-02, ZIP `squeegeeta-test-squeegeeta-20261202-105407`)

Its translator left 469 shaders untranslated against 224 before, 239 of them "malformed shader: no DXIL part"
(2 before): their draws are lost, and the user saw textures missing. The run was slower (heavy frames about
104 ms against 72, few samples) and looked worse. Our shader code was byte for byte foxhound's, so the regression is
upstream's. The code is back at `49efb19` (foxhound `94c3c5f` plus ours); scripts and notes kept. The old
translator's shader cache and warm-up fingerprint (`6d846bb8eaad7cdf`) are still on the PC; whether the driver's
disk cache kept the old pipelines after 88,572 new ones is unknown (pipelines "being made" during play would say
it did not). Before taking a foxhound update again: run the launcher's shader pass on it and compare the "do not
translate" count with 224, and read the "no DXIL part" cases.

## Faces (2026-12-02, ZIP `squeegeeta-test-squeegeeta-20261202-115404`)

The rollback run was the fastest yet (heavy frames 64 ms, 15.6 fps, DLSS Quality) but nobody had a face: eyes,
teeth, hair and glasses only (user's screenshot, prison cell). Two causes, both fixed in this change:
- The translator bounds every program's LDS to its header's size (`VICTORY_LDS_BOUNDS`, on), and the face programs
  use more than that: bounded, their results are zeros. `shader_cache.rs` now exempts the 25 face programs
  (`FACE_PROGRAMS`, VIctory-NVIDIA 9eb44fa6 via mandy; same hash scheme as ours, one of them seen in our logs);
  `VICTORY_LDS_BOUNDS_EXEMPT=<hashes>|0` overrides. The list is in the translator's cache key, so every shader is
  translated again once and the warm-up runs again in full (fingerprint changes). The flag is a scoped thread-local
  (`victory_shader::emit::with_lds_unbounded`, unit test `the_lds_bound_is_lifted_for_one_translation_only`).
- At world entry 3,267 draws a frame were dropped as "being made" (0 in the earlier good runs): the driver's disk
  cache had lost much of the old build's pipelines after the update's 88,572 new ones, though `warm-done.txt` said
  made. Face pipelines (any pipeline with a face program) are now made at first use and waited for whole
  (`pipeline/make.rs`, after foxhound a8f6c5a), so a cold cache cannot cost a face for the scene. The full warm-up
  this change forces rebuilds the rest. NVIDIA Control Panel's Shader Cache Size should be raised (Unlimited or
  100 GB) so the driver keeps them.
- The launcher's shader pass scans the whole folder above the title's exe (`D:\GTA6`), which now holds the forks'
  checkouts and NVIDIA's Streamline: the "malformed shader: no DXIL part" failures (2 before Streamline, 59, then
  203-239) are those files, not the title's. The 7dbcdcb rollback note above blamed them wrongly; the update was
  still slower and the rollback still stands.
victory-shader lib tests 206 passed; Clippy clean for Windows, release and diagnostics, in a scratch copy.

## Faces confirmed (2026-12-02, `42f21fe`, ZIP `squeegeeta-test-squeegeeta-20261202-123049`)

Faces drawn (user). NVIDIA Shader Cache Size was set to Unlimited before the previous run; the full warm-up (new
translation fingerprint) took 379 s instead of 1,937-2,333 (88,572 made, median 3.2 ms each), the driver keeping
its compiled code. Heavy frames 72 ms (13.8 fps) at a median 5,716 draws, DLSS Quality; at most 10 draws a frame
"being made"; the card 66 % busy, idle 21 ms behind the submitting thread. `Test-Fork.ps1 -FsrFrameGen` now fetches
AMD's DLLs itself (through `Get-FidelityFX.ps1`) when they are missing.

## FSR 3 frame generation parked (2026-12-02, `9a9ac55`, ZIP `squeegeeta-test-squeegeeta-20261202-133819`)

With `-FsrFrameGen` (DLSS Quality) AMD's DLLs loaded with valid signatures and the frame interpolation swap chain was
made (API 4.0.0), then the title died 84 s in, entering the world: 0xc0000005 reading 0x2c at title+0x164a298 on
the title's main thread (stack title+0x35f08f0, +0x256fbdf, +0x221c29c); its own report says frame 639, "Paused:
Yes". The one change from the run before. Foxhound has since changed FSR frame generation a dozen times, among
them "frame generation runs only while the title's own frames hold 30 a second" (f911e3e): from about 14 rendered
fps it is not worth having. Parked; the game would not react faster anyway.

## Title memory in place (2026-12-02, next)

`crates/victory-gpu/src/inplace.rs` (foxhound's) opens title memory as a host heap
(`OpenExistingHeapFromAddress[1]`) so shaders read the title's bytes with no host copy and no refresh: the CPU
side's largest work. `VICTORY_INPLACE=1` covers windows outside buffers; `=2` title buffers too, documented as
unsafe with `VICTORY_LATE_WAIT`, which the launcher's settings use. `VICTORY_INPLACE_PROBE=1` tests what this
PC's driver allows on memory of its own and takes a census of the title memory that could be opened (logs "in place
probe" at start, 30 s and 150 s; changes nothing). Run it before any work on stage 2.

## In-place probe result (2026-12-02, `3e3380c`, ZIP `squeegeeta-test-squeegeeta-20261202-134547`)

The RTX 3080's driver allows it all: ID3D12Device3 and Device13; `OpenExistingHeapFromAddress` and `...1` ok; the
GPU reads and writes title bytes in place, the CPU sees GPU writes; a committed section opens (a reserved one, as
the page pool is made today, is refused). The card copies 64 MB out of such a heap in 3.9 ms, as from today's
shared buffers. Census at 150 s: 4,099 title buffers of 1,068 MB, of them 3,961 (388 MB) private memory committed
whole (openable), 116 (232 MB) one run of a view, 22 (447 MB) scattered view pages; the page pool's three sections
(710, 185, 6,236 MB) reserved. The user found the run looked better than the last (DLSS Quality, same build).
Stage 2 (`VICTORY_INPLACE=2`) is documented unsafe with late wait, which the launcher uses and which is what lets
the CPU run ahead. First test instead: renderer port 1 (`VICTORY_PORT_CONSTANTS=1`, `port.rs`), the title's 32-bit
graphics heap (185 MB, the constants ring and the skinning buffer) in place, made for late wait. Foxhound measured
it slower overall on its GPU-bound PC (frame 34.3 -> 37.2 ms, submitting thread 31.5 -> 27.5, constant fills
4,693 -> 68 a frame); this PC's card idles 21 ms a frame behind the submitting thread, so it may gain here.

## Port 1 on (2026-12-02, `77245dd`, ZIP `squeegeeta-test-squeegeeta-20261202-152016`)

`VICTORY_PORT_CONSTANTS=1`, DLSS Quality: the 185 MB graphics heap opened in place (one region, one buffer). Heavy
frames 69-71 ms (about 14 fps) against 72, at 4,900 draws; the card 97 % busy and idle 2 ms a frame (before: 66 %,
21 ms idle behind the submitting thread). The CPU side is no longer the wall: the card is, its time grown by about
what the CPU saved (constants read over PCIe). The user found it better overall. Now on by default in
`play-foxhound.ps1`. Next: whether the card's time is resolution-bound (DLSS Balanced) or the PCIe reads.

## The card is stalled, not busy (2026-12-02, ZIPs `...-152016` port 1, `...-153046` DLSS Balanced)

- DLSS Balanced with port 1: 72 ms, as Quality (69-71); the card 93 % busy. The user saw lighting break further
  into the game (Balanced or the farther progress: unknown). Quality stays the default.
- nvidia-smi over the heavy parts of both the port 1 run and the run before it: graphics clock 2,010 MHz (full),
  utilization 100 %, but about 165 W drawn of the 3080's 320-350: the card waits (PCIe reads, chains of small
  dependent work), it does not run out of shading. Port 1 added about 20 ms of card time a frame (47 -> 67 ms busy).
- Foxhound after `94c3c5f` moved the title's knowledge (executable patches such as native 1440p, shader roles,
  leave-outs, bake shaders) into a title profile kept outside its repository; without one those features are off.
  That, not the "no DXIL part" count, is the likeliest reason its `7dbcdcb` ran worse here. Updates from foxhound
  now come by single commits, ported onto our base.
- `Test-Fork.ps1 -Diag`: the diagnostics build (`target\diag`), `VICTORY_GPU_TIMING=1` and `VICTORY_D3D12_DRED=1`:
  every command on the card timed and summed by pipeline (copystat, the 5-second lines). Timing runs each list on
  its own and waits for it, so the frame rate means nothing there; the per-pipeline sums do. Its executable is
  another path, so its first start warms every pipeline up.

## GPU timing: port 1's cost is the culling passes (2026-12-03, ZIPs `...-154905` port 1, `...-163523` without)

Diagnostics build, `VICTORY_GPU_TIMING=1` (each list run alone, so frame times mean nothing; per-pipeline sums do),
heavy blocks: about 60 ms of card time a frame in about 6,700 commands (4,100-4,700 indirect, 1,800 dispatches),
1,054 kinds, a long tail. With port 1 the top item is compute `17af15c4015cb4b6`, the title's **prop culling** pass
(`draw.rs` walls census: tree 55679a05..., grass 9209777e..., prop 17af15c4..., prop_nocull fdd56d97..., slod
1c4b3c05...): 6.06 ms a frame in about 2 dispatches; grass 1.84. Without port 1 neither reaches the listed top
(under 0.3 ms): these passes read and write, with atomics, through one view of the title's whole 174 MB heap
(`card_steps.rs` notes), which port 1 puts in the PC's memory, so every access crosses PCIe. Several indirect draws
reading that heap also cost 2-4x more with port 1. The user found the port-1-off run worse (textures late): the CPU
wall again. The constants ring the CPU writes (port 1's gain) and the culling passes' records (its cost) are in the
same 174 MB title buffer, which port 1 places as one buffer.
A split was proposed and then dropped before any code: port 1's CPU saving is not the constant fills (draw.rs
still fills every constant view per draw into list scratch, in place or not; descriptor/host.rs: "A constant
buffer's bytes are copied for each draw") but the coherence of that buffer's copy: write-watch asking, refreshes
up, relay fetches back, and the card-step fills of constants that depend on flights (`card_steps` 4,838 -> 65 a
frame). The culling passes' PCIe cost comes from the same absence of a copy. A copy for the culling views brings
all that coherence back; no copy keeps them on PCIe. Port 1 stays on (the user prefers it).

## Foxhound commits ported (2026-12-03)

Cherry-picked from foxhound `7dbcdcb`'s history (`git cherry-pick -x`, the commits keep their message and source):
- `d435205` write-watch askings joined within 512 KiB instead of 8 MiB (measured upstream: a call 0.3 us, a MiB
  walked 0.5-1.1 us); `VICTORY_ASK_NEAR=0` restores 8 MiB. Clean.
- The read-only skip series `a22f620`, `70abcab`, `20ee694`, `1cbf91b`, `d060d17`, `146119b`, `0ad96e4`: title
  memory the title asked for with a read-only GPU protection is left out of declared shader writes (no snapshot,
  compare, copy back or settle), with a guard that checks one range in 64 and turns the skip off if it ever sees a
  write. On by default (`VICTORY_GPU_RO_SKIP=0`, `VICTORY_GPU_RO_GUARD=0` turn them off). Upstream: waits for
  flights 13-18 ms a frame indoors -> 0.2. Conflicts resolved by hand (README ours; `lib.rs` export of
  `card_may_have_written` dropped, not in this tree; the merge's unused words-kept helpers removed).
- `9e0ed15` (card steps wait only for their copies' flights; upstream 17.5 -> 5.2 ms a frame) does not apply: it
  rests on about 380 lines of later `card_steps.rs` changes. Not ported.
Clippy clean for Windows, release and diagnostics. Not run on Windows yet. These cut the coherence work of title
buffers that have copies, so they matter most with port 1 off (the CPU-limited setup, card 47 ms): first test is
`-Set 'VICTORY_PORT_CONSTANTS=0'` against the 72 ms / card idle 21 ms of ZIP `...-123049`.

## Ports measured (2026-12-03, `64ae560`, ZIP `squeegeeta-test-squeegeeta-20261202-164705`, port 1 off)

No gain: heavy frames 74 ms (13.4 fps) at 5,770 draws against 72-73 before at 5,711; card idle 17.5 ms behind the
submitting thread. The guard: 0 declared ranges touched read-only memory (the title noted one 10 MB read-only
region), so the skip has nothing to skip in these scenes. Submitting thread in heavy frames, before -> after:
61.2 -> 63.9 ms; refreshes 19.9 -> 22.2, asking 11.8 -> 11.9, copies in the card's memory 6.3 -> 6.9. The user
felt it smoother for a while. The ports stay (harmless); port 1 stays on by default.

## Where the refreshes go, and the Series S profile (2026-12-03)

- Port 1 off (diagnostics run `...-163535`): of the submitting thread's refreshes (about 22 ms a frame in release),
  about 10 ms are one copy, the 174 MB graphics heap (`0x352a0000+0xae00000`), refreshed 14.4 times a frame (once
  every second submission), about 0.7 ms each, copying the few MB the title wrote since. Each of the ~55 refresh
  flushes a frame waits for its slowest item, and that is this one. Its pages are 64 KiB (2,784): the walk is cheap;
  the time is the copying itself. Port 1 removes exactly this, and costs the card the PCIe reads (see above).
- Foxhound's README reports a median of 27.9 fps on the **Series S profile** (RTX 4070, Ryzen 5 5600X, DLSS Quality
  and DLSS frame generation; dips to 16-22 in the heaviest shots). That profile (`play-foxhound.ps1 -SeriesS`,
  `--console series-s`) renders 1280x720 inside with the console's lighter settings: fewer draws for the CPU side and
  less for the card. Never run here. `Test-Fork.ps1 -SeriesS` passes it (run.json `console`); DLSS Quality
  upscales to 1920x1080 output. Pipelines it makes that the Series X runs did not are made in play the first time
  and recorded for the next warm-up.

## Series S run (2026-12-03, `763542a`, ZIP `squeegeeta-test-squeegeeta-20261202-165821`, port 1 on, DLSS Quality)

Heavy frames (3,200+ draws, median 4,583) 72 ms (14.0 fps), as Series X (69-72 at 4,900-5,700); frames of
1,000-3,200 draws 51 ms (19.8 fps). The card 88 % busy (idle 8 ms a frame, 6.7 behind the submitting thread) at
about 197 W and full clocks: still stalled, not shading-bound, so 720p inside saved it little. At most 12 draws a
frame "being made" on this first Series S run. The user: runs best, least texture loss, plainly lower quality; the
interface the right size (with native 1440p it is drawn for 4K and too big); eyes looked odd (eyelashes at 720p?).
Next: Series S with port 1 off, where the CPU side (fewer draws) is the wall and the card has room.

## Series S, port 1 off (2026-12-03, ZIP `squeegeeta-test-squeegeeta-20261202-170757`, DLSS Quality)

Heavy frames 68 ms (14.7 fps) at a median 5,178 draws (port 1 on: 72 at 4,583); 1,000-3,200 draws 70 ms (few
samples, other scenes). The card 63 % busy (about 43 ms), idle 23 ms a frame behind the submitting thread: the CPU
side is the wall again. The user: ran better and looked better than port 1 on. Submitting thread in heavy frames
61.8 ms: refreshes 23.0, asking 10.5, fills 7.5, copies in the card's memory 7.4. The refreshes read 60-75 MB of
title memory a frame at about 2 GB/s, and 43 MB of it really changed ("sent up per frame (VICTORY_SEND_OWN): 43.0
MB"): the title rewrites its constants ring that much. Sending whole pages instead of changed dwords is no way out
(`send_changed` notes: geometry exploded). Remaining levers on this side: a fused fault-safe compare of title memory
with the CPU's side (no read into a scratch page first; a few ms), or the card doing the heap's refresh itself
from the title's memory opened in place (copy written parts to the card, compare there): most of the 23 ms off the
CPU, but `Card::staging` is the reference the relay's merges compare with, so it is a redesign of that copy.

## The heap's refresh on the card (2026-12-03, `VICTORY_CARD_FROM_TITLE=1`, off by default)

The user chose the large change. `crates/victory-gpu/src/shadow/from_title.rs`: for a copy in the card's memory of
64 MB or more on a 64 KiB line (the 174 MB heap), the title memory under it is opened as a host heap through a view
of ours (`port::place_in`, as port 1 does, but the card keeps its copy), and the page parts the title wrote go up by
`CopyBufferRegion` from there in the send list ahead of the submission (`Host::card_record`, first, then rehashed
like any sent range): no CPU read, compare or send-take for them. Only for 64 KiB pieces no merge ever found shader
writes in: a merge that finds some marks the piece slow (CPU way) for good, appended to `card-shader-pages.txt` in
the cache folder and read at the next start; for the first 60 s (`VICTORY_CARD_FROM_TITLE_AFTER`) every piece goes
the CPU way so the shader-written ones are learned first. A piece that went up from title memory has a stale CPU
side: a merge that finds shader writes there takes the card's bytes whole for title memory and the CPU side
(`title_src_card_bytes`, in `card_merge`, `card_merge_relay`, `land_card`); a resend or a lost source takes it again
whole from title memory first. Refreshes under flights (`merge_under_writes`) route their fast pieces the same way.
The card reads title memory when the list runs (as port 1 and the console). The 5-second log line "copies in the
card's memory from title memory per frame" gives MB, runs, pieces taken again, pieces found shader-written after
going up so. Clippy clean for Windows, release and diagnostics; not run yet. Test: Series S, port 1 off, the switch
on, against ZIP `...-170757` (68 ms heavy, refreshes 23 ms, send-take about 6 ms, card idle 23 ms). Watch for
flicker, popping or broken geometry after the first minute.

## First from-title run (2026-12-03, `5f1de5a`, ZIP `squeegeeta-test-squeegeeta-20261202-172831`)

Nothing went up from title memory: both sources were refused, the heap (`0x16d60000`, 182,452,224 bytes) "not one
stretch of a section: Scattered", a 64 MB copy at `0x9cf310000` "None". With port 1 on, xmem gives the title's
32-bit graphics pages their section's slices in address order as they are mapped (`arrange`); that ran only for
`VICTORY_PORT_CONSTANTS=1`. Now it runs for `VICTORY_CARD_FROM_TITLE=1` too (`xmem.rs` `port_on`). The run itself
(the CPU way throughout): heavy frames 64 ms at 4,517 draws (other scenes than `...-170757`), card idle 22 ms.

## From-title works (2026-12-03, `ba6b700`, ZIP `squeegeeta-test-squeegeeta-20261202-174223`)

Series S, port 1 off, `VICTORY_CARD_FROM_TITLE=1`, DLSS Quality; 21 minutes, no crash. The heap's source opened
(the 64 MB copy at high memory still refused, as expected). In play about 31 MB a frame in about 490 runs went up
straight from title memory. Heavy frames (3,200+ draws, median 4,417, 78 five-second lines) **55 ms (18.3 fps)**
against 64-68 ms in the two runs before; card 71 % busy, idle 15 ms behind the submitting thread. Submitting
thread in heavy frames 49.8 ms (was 61.8): refreshes 16.3 (23.0), send-take 3.0 ms for 17.9 MB (6.4 for 43),
copies in the card's memory 4.2 (7.4), fills 5.5 (7.5), asking 9.6 (10.5). 17.7 pieces over the whole run were
found shader-written after going up from title memory (at most 7 in a 5-second line; card's bytes taken for them),
now in `card-shader-pages.txt` for the next start. The user: "a few flickers and pop ins whenever i clipped another
NPC with my character" (the run before did not say so). Read as shader writes in pieces not yet known as such (a
touch starts collision or cloth work in new places), sent over by the title's bytes before the merge found them.
Change: a piece found shader-written takes its aligned 1 MB block with it (`VICTORY_CARD_FROM_TITLE_SPREAD_KB`,
1024), also for pieces read from `card-shader-pages.txt`; each new piece is logged with its address ("found written
by shaders", first 64); `Test-Fork.ps1` puts `card-shader-pages.txt` into the ZIP. Clippy clean, both builds.

## Forks checked again (2026-12-03)

- foxhound: nothing after `7dbcdcb` (`next` is behind `main`; PRs #104 and #107 are November's).
- mandy (369 new commits to `d15e048a7`): renderer ports from Belobug/VIctory-Belobug-AMD (that repository is not
  reachable from here). Port 2 (`LEONIDA_PORT_DESCRIPTORS`, `port_descriptors.rs` 667 lines plus
  `leonida-loader/descriptor_sites.rs` and a wrap of the title's `memcpy`/`memmove` imports): six stores in the
  title's frame allocator are patched to mark the descriptor slots they write, so the heap sync reads only those
  instead of every slot on the write-watched pages, with a write-watch fallback every few frames. On by default in
  mandy's play-nvidia. Here the heap-sync thread spends 12.9 ms a frame in play (about 600 pages, 586,000 slots;
  run `...-174223`), off the submitting thread's path (it waits 0.01 ms) but on a CPU 92 % busy. Port 5
  (`LEONIDA_PORT_CBV`, constants read as raw bytes in place) needs port 1 on and a new translation: not for the
  port-1-off setup. Port 6 (guards' lock shared, refreshes planned beside the submitting thread) and port 7's
  journal parts: not in our tree. Also "Uncap D3D12 rendering and use measured simulation steps" (`ab3bf6ece`).
- XSEmu (110): a new core of its own; `20925590` (`VICTORY_LEAN_SUBMIT`: the sending thread also records
  preludes and refused askings; 5 of 42 ms there) is the one on a VIctory-shaped host.
- NVIctory (24): a few large bundled commits ("shadow sync, descriptors", "small UAV fast path, copy queue
  batching", "WORLD_ACTIVE throttling"), not separable without reading them whole.
- Leila: nothing new.

## Darner (2026-12-03)

The user pointed at https://codefloe.com/TrustNo1/Darner (GPL-3.0; trustno1's successor to VIctory-NVIDIA, same
lineage with `DARNER_` switches; 306 commits from 2026-12-01, `de8d420`, clones fine from here into
`/home/user/forks/Darner`). Its `docs/findings.md` measures 24-25 fps in steady 5,050-draw play on an RTX 3080
10 GB (driver 621.14), Series X, DLSS Performance, warm pipelines: submit-thread preparing 35-40 ms against our
50 ms. Also: its F1 menu, presets (MEDIUM = Series S 720p DLSS Quality), "CONSTANTS HEAP IN PLACE" (port 1) on by
default except on RTX 30 (measured slower there, as here), ReBAR uses (`DARNER_WINDOWS_BAR_MB`, `DARNER_WC_BAR`,
`DARNER_SCRATCH_CARD` -29 % submit time), a graphics-heap card twin that needs Resizable BAR, FSR 3 frame
generation for RTX 30. Whether this PC has Resizable BAR is unknown: our runs never ask (`mapped_card_memory`
logs "card memory the CPU maps" only when a BAR path is on). `Test-Fork.ps1 -Fork darner` clones it at the pin
beside the checkout (whole clone: codefloe gives branches, not single commits), builds `-p darner`, and starts its
`scripts\play-nvidia.ps1 -NoMenu -Res 1440 -Dlss <mode> [-SeriesS]` with `DARNER_STREAMLINE_DIR` from `-Streamline`;
`-Set` takes `DARNER_` pairs there. Logs from `%LOCALAPPDATA%\darner\logs`. Its first start makes every shader
first. Same question as with foxhound on 2026-12-02: if it is faster here as it comes, it may be the better base.

## Darner's first run here (2026-12-03, `de8d420`, ZIP `squeegeeta-test-darner-20261202-201107`)

Series S, DLSS Quality, `-NoMenu`, first start of the build (no preload, pipelines made in play). **This PC has
Resizable BAR off**: Darner logs "card memory the CPU maps supported=false" and warns (BIOS Above 4G Decoding and
Re-Size BAR); its graphics-heap card twin and card scratch need it. Steady frames at 4,400-5,500 draws 52-57 ms
(as ours with `VICTORY_CARD_FROM_TITLE`, 55 ms), 2,800-3,100 draws 47-50 ms; preparing 35-44 ms. Several
1.4-3.8 s frames: "a pass over the screen was waited for ms=3173" (pipelines being made on this first start).
The user: "fps was better in some areas, worse in others". Next: the user turns Resizable BAR on (checking first
that Windows boots in UEFI mode, since the BIOS needs CSM off for it), then Darner's second (warm) run.

## Resizable BAR on; Darner's second run (2026-12-03, ZIP `squeegeeta-test-darner-20261202-202655`)

The user turned Resizable BAR on in the BIOS ("card memory the CPU maps supported=true"). Darner `de8d420`, Series
S, DLSS Quality, warm: frames under 120 ms by draws: 2,500-3,500 **41 ms (24 fps)**, preparing 28.5; 3,500-4,500
50 ms (32.2); 4,500-5,500 57 ms (37.1); over 5,500 83 ms (42.6). Its first run (BAR off): 49, 57, 57, 67 ms. Ours
with `VICTORY_CARD_FROM_TITLE` (BAR off, `...-174223`): 54 ms at 3,500-4,500 and 56 at 4,500-5,500, preparing 43-44.
Six frames over 150 ms (the first a hitch while the PC was still starting, the user says). Card 62 % busy, idle 15 ms
behind the submitting thread. The user: "way better fps ... after it was smooth". Our build has not run with BAR
on yet (its card copies' sides are made in mapped card memory when it is there, `card_room_for`): that run decides.

## Ours with Resizable BAR on (2026-12-03, `43ebc12`, ZIP `squeegeeta-test-squeegeeta-20261202-203625`)

Series S, port 1 off, `VICTORY_CARD_FROM_TITLE=1`, DLSS Quality. Frames under 120 ms by draws: 2,500-3,500 50 ms
(prep 41.8), 3,500-4,500 69 (56.7), 4,500-5,500 64 (54.6), over 5,500 70 (49.9): slower than our BAR-off run
(54/56) and than Darner with BAR (41/50/57). One hitch. Card idle 26 ms behind the submitting thread. Heavy
frames: refreshes 20.8 ms (16.3 before), asking 12.6 (9.6); only 23.9 MB a frame went up from title memory (31.7).
Cause found: `card-shader-pages.txt` keeps **title addresses**, and the heap is at another address each run
(`0x16d60000` before, around `0x21000000` here): 388 stale addresses, each widened to 1 MB, made unrelated pieces
slow. Fixed: the pieces are kept as the copy's size and the piece's offset, in a new file `card-shader-pieces.txt`
(the old one is no longer read). No BAR use in our build showed in the log. The user:
ours "looks better, has better fidelity, less missing textures, but lower fps" than Darner.

## Ours again, learning file fixed (2026-12-03, `93c4574`, ZIP `squeegeeta-test-squeegeeta-20261202-205319`)

BAR on, Series S, port 1 off, from-title. Frames under 120 ms by draws: 2,500-3,500 48 ms (prep 39.9), 3,500-4,500
60 (47.0), 4,500-5,500 74 (47.4, 5 samples), over 5,500 84 (62.6); three hitches. 28.7 MB a frame from title
memory; 12.8 pieces found shader-written after going up so; 17 learned pieces now. Darner with BAR: 41/50/57/83,
preparing 28-37. The user: ours "visually better than darner still, probably slightly slower".

## Bigger levers (2026-12-02)

- FSR 3 frame generation (foxhound `streamline/fsr.rs`, port of VIctory-NVIDIA 29d8dbf7): `VICTORY_FSR_FRAMEGEN=1`
  with AMD's signed `amd_fidelityfx_loader_dx12.dll` and `amd_fidelityfx_framegeneration_dx12.dll` in
  `VICTORY_FIDELITYFX_DIR`. `scripts/Get-FidelityFX.ps1` fetches them from AMD's FidelityFX SDK v2.4.0 and checks the
  SHA-256 Leila pins (verified in the cloud 2026-12-02: E2191D3C..., E6843252...). `Test-Fork.ps1 -FsrFrameGen`.
  Shows about twice the frames; the game still reacts at the rendered rate. Untested on the PC.
- Not yet tried: the Series S profile (fewer draws would cut the CPU side, which grows with draws); mandy's
  `LEONIDA_SIM_MAX_STEP_MS` (the title's game step stops at 1/15 s a frame, so below 15 fps the world runs slower
  than the clock; `d3d12/crates/leonida-loader/src/hooks.rs` in ProjectLeonida/mandy, GPL-3.0).

## Next steps

0. The user chose one more round of both: ours again with the fixed learning file (BAR on, same `-Set`), against
   Darner's 41/50/57 ms; then decide the base (Darner plus our from-title change, or ours).
   Same run again with the 1 MB spread: do the NPC-contact flickers stay? The ZIP's `card-shader-pages.txt` and the
   log's addresses say where shaders write. If gone, make `VICTORY_CARD_FROM_TITLE=1` with port 1 off the default.
   Then port mandy's renderer port 2 (descriptor marks, section above) behind a switch.
1. The user chose more FPS. Port 1 off has the higher ceiling (card 47 ms against 67): cut the CPU side there,
   with foxhound's commits ported one by one (above). Test the ports with port 1 off. CPU-side work below matters again only once the card has room. On the submitting thread:
   relay waits (9 %) and the refreshes' wait (8 %). Then cut the submitting thread's work: refreshes that copy
   nothing (87 %), the write-watch asking (16 ms), descriptor records (25 ms). Try FSR 3 frame generation for RTX 30 later; it shows frames, it does
   not make the game react faster.
2. Merge foxhound's newer commits when they help; read them before moving the pin.
