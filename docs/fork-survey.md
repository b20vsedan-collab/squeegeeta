# Other public forks, compared (2026-12-02)

Read on 2026-12-02 to find work worth taking. Frame rates below are what each project reports for its own PC;
none of them has been measured on this fork's RTX 3080 yet. `scripts\Test-Fork.ps1` runs foxhound and mandy here
at the commits named below, with the same settings as this fork, to measure them.

## Where they come from

Nearly every fork descends from [Marvisak/VIctory](https://github.com/Marvisak/VIctory) through
fxceless/victory-fork. The hub of the fast NVIDIA work is **trustno1-coder/VIctory-NVIDIA**, which has since left
GitHub; an anonymous copy is at `anonymous.4open.science/r/nvidia-DC11`, and XSEmu carries it unmodified
(`core/`, at `v2026.11.29.04`, with its history). Mandy merged it, Leila patches it, and foxhound and VIctory-NVIDIA
exchanged fixes in both directions. Squeegeeta shares the base but not this NVIDIA line: its NVIDIA work is
ports of single commits.

| Project | Commit read | What it is | Licence | Reported speed (its own PC) |
|---|---|---|---|---|
| [ProjectLeonida/mandy](https://github.com/ProjectLeonida/mandy) | `4b67b07` | Leonida: the VIctory-NVIDIA runtime renamed (`d3d12/`, `leonida.exe`, `LEONIDA_*` switches; `VICTORY_*` still read) with many fixes from other forks, plus a launcher, mods, a separate Vulkan runtime and tools. Very active (about 450 commits in a week) | GPL-3.0+ | **16-18 fps** open world, Series X, 1080-1440 dynamic, RTX 4060 Ti 16 GB + Ryzen 5 7600X; 14-16 fps RX 6800 |
| [readmet3xt-lab/foxhound](https://github.com/readmet3xt-lab/foxhound) | `94c3c5f` | A VIctory fork tuned for NVIDIA RTX: DLSS, frame generation, native 1440p, fewer stalls at scene cuts. Standalone and readable; same crate layout and `VICTORY_*` switches as this fork | GPL-3.0+ | **about 30 fps** at 1440p on RTX 4070 SUPER + Ryzen 7 7800X3D; 16-21 fps in heavy scenes. A user report: **RTX 3080 12 GB + Ryzen 7 5700X, about 15 fps** |
| VIctory-NVIDIA (anonymous copy) | README of 2026-12-02 | The NVIDIA hub: DLSS, frame generation (DLSS on RTX 40+, FSR 3 on RTX 20/30), F1 menu, F3 panel, memory compares on the card | GPL-3.0+ | **26-30 fps** opening rooms, Series X 1440p DLSS Quality, RTX 5070 + Ryzen 7 9800X3D |
| [tshadofr/Leila](https://github.com/tshadofr/Leila) | `9f22c1a` | A launcher (Tauri) plus 32 patches applied to VIctory-NVIDIA at `9300875`, built by `engine/build.ps1` | GPL-3.0 | 8-15 fps on RTX 2060 SUPER + i5-14400F |
| [n-romanovich/NVIctory](https://github.com/n-romanovich/NVIctory) | `5a4f6d3` | A separate VIctory fork for NVIDIA, Wave32-focused | GPL-3.0+ | 5.5-6 fps prologue, RTX 5060 Ti + i5-11600KF, at 4K |
| [zortos293/XSEmu](https://github.com/zortos293/XSEmu) | `d3810b1` | A Qt launcher for several runners; its own core is a fork of XCL (a different layer, run for other titles), and it ships VIctory-NVIDIA as the GTA VI runner | GPL-3.0+ (XCL GPL-2.0-only before 2026-11-27) | no claims of its own for this title |

## What this means for Squeegeeta

- **The gap is large.** This fork runs the intro at 2-4 fps on the RTX 3080. The VIctory-NVIDIA line runs 15-30 fps
  on comparable cards, and one RTX 3080 user reports about 15 fps on foxhound.
- **The CPU decides most of it.** All of them report that one thread of the layer (preparing and submitting the
  title's work, and copying memory the CPU and GPU would share on the console) limits the frame rate. A Ryzen 5
  5600X has slower cores and less cache than the 7800X3D and 9800X3D the 30 fps figures come from. Expect roughly
  15-20 rendered fps on this PC from the best fork today. 30 rendered fps here needs further work on that thread;
  FSR 3 frame generation (VIctory-NVIDIA, mandy `-FsrFrameGen`) can show twice the frames but does not make the
  game react faster.
- **Porting piece by piece has not worked.** Squeegeeta took single commits from foxhound and others; the
  RTX 3080 runs got no faster and some were worse (AGENTS.md). The fast forks' gains come from many changes that
  depend on each other (submission threads, card-side compares, descriptor handling, texture queues).
- **Measured on 2026-12-01 and acted on:** foxhound ran about twice as fast as Squeegeeta on the RTX 3080 (about 10 fps against 4-5 in the heavy intro shots), with clean textures. Squeegeeta moved onto foxhound on 2026-12-02 (AGENTS.md).

## Points to keep in mind

- **Running other people's code.** The two forks `Test-Fork.ps1` runs are pinned to the commits read here. Their
  launchers build from source and do not download anything. Mandy's `Get-NVIDIA-DLSS.cmd` and VIctory-NVIDIA's
  `get-dlss` fetch NVIDIA's Streamline from NVIDIA's GitHub. Leila, foxhound and XSEmu also offer prebuilt
  executables; build from source instead.
- **Settings are not portable between forks.** A switch with the same name can mean something else in another
  fork, and translated shaders and pipeline caches belong to one build. Each fork gets its own cache folder.
- **Licences.** Everything above is GPL-3.0(-or-later) and can be merged here with credit. XCL code from before
  2026-11-27 is GPL-2.0-only and cannot be. NVIDIA's DLSS/Streamline files and AMD's FidelityFX DLLs are
  downloaded by the user and never committed.
- **The Xbox GDK is not needed.** Microsoft's public GDK documentation is enough for what these projects
  implement (mandy keeps notes in `docs/gdk_public_reference.md`). The console-only parts of the GDK are under NDA
  and must not come into this repository (see asset-policy.md).

## 2026-12-24 review

GitHub copies of many forks are gone; git.gtahub.st carries mirrors. Read as source only, nothing run.

| Fork | At | For an RTX 3080 |
|---|---|---|
| VODKA (git.gtahub.st/skuza/vodka) | v0.9.2, Dec 23 | Closest hardware (RTX 3070 figures). Promoted bindings (60e4ffd, v0.7.2): 13-15 % less card time claimed, marked preliminary; part of a translator rewrite. Shadow-tile fix 2d97892, local-shadow fix 951bb66 |
| Darner (git.gtahub.st/TrustNo1/Darner) | Dec 22 | 285f460c five faster programs (tiled cascade shadows, four lighting passes); 90e1f1c5 driver at maximum performance |
| Tequila | 0.5.2 | ~30 more replacement shaders, many unmeasured; 8632a93 took 8 back as slower, two of them (34fb51b8, f0c91b4d) also in Darner's five |
| larp-more-better | v0.8.1, Dec 21 | No replacement shaders; memory and Ray Reconstruction work |
| VIctory Bogdy (Radicle, iris.radicle.network) | 2.7.0, Dec 19 | AMD work; its notes say its NVIDIA items have not run on an NVIDIA card |
| PengVIn (git.gtahub.st/joshdude/PengVIn) | 0.3.0, Dec 18 | Linux only, by its README; NVIDIA "later". A GitHub "PengVIn" with a Windows download is not this project |

## 2026-12-30 review (changes since December 26)

Read as source only; nothing run, nothing brought over yet. Gains are the authors' own figures.

| Fork | At | For an RTX 3080 |
|---|---|---|
| Vodka Continued (git.gtahub.st/ClemEsBot1/vodka-continued) | 1.1.4, Dec 29 | VODKA's successor. "Native" (the title made into a Windows program) is its default now; the old way is "Legacy". Its own figures: 4K flight, RTX 4070 SUPER, Native as fast as Legacy with ~0.5 GB more card memory; NVIDIA cards that stop after 20 to 50 minutes, cause unknown |
| Tequila (github.com/recompdev/tequila) | 1.0.0, Dec 30 | Classic stays its default. Classic work that fits ours: 8720379 (far trees and water at dusk, in 34fb51b8a0312e82, which we have), 497c2db (power cables under upscalers), ae7d99a (weather fades), 07fdd6c (crash guards; we have 0x2279daa already) |
| Darner (git.gtahub.st/TrustNo1/Darner) | Dec 29 | Native only now. Portable by program: 312967f63 (ab5455fc6abb804f by hand, 0.56 to 0.18 ms on an RTX 3060 Ti; ours is still translated), 9b25fa7a3 (hair strands one pixel wide with DLSS; not seen in the game by its author), 01fd6663e (light behind a moving car). 986d7e624 (hair in the sun's shadow) is what our batch 134 switched off for looks |
| Clancy (ka1qux/clancy-larp) | 3.1.10, Dec 30 | Native; the same hair change; abcfd73 four crash guards |
| larp-more-better | 0.9.1, Dec 26 | Native port ("Moonshot") |
| VODKA (skuza) | not reachable | |
| larp (gamingwithhomie, larpcity), foxhound, mandy, delusionfix, VISF, vodka-rdna | not reachable | GitHub copies ask for a sign-in |
| PengVIn, Leila, NVIctory, SandBar, XSEmu, victory-lowend, port-gellhorn | | nothing for this card |

- 8 recording threads with async compute off (Tequila f95d06f, 43.8 to 51.1 fps on a 7800X3D) is what we run already.
- Mods we pin that moved: Truekeys (0.6.2, many key fixes since), x3GPS 0.3.3 to 0.4.0, Extended Shops 1.3.2 to 1.3.4, Custom Radio 2.0.4 to
  2.1.0 (wants VISE 1.2.0), Real Car Logos 1.9 to 2.3, Real Florida Lite 2.9.6 to 3.2.3, VISE to 1.2.2, ViceHook to 0.38.0.
- New mods looked at (readme only): DriveHUD 3.0.0, First Person Enhanced 2.1.1 (would meet our own first person view), Rotating Quicksave
  0.1.12, VI-CopBlips, Two-Car Garages 1.1.9 (changes saves), Epilogue VI 0.4.2 (early), Leaveret's QoL 2.8.0.
