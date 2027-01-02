# Squeegeeta agent handoff

Read this file at the start of each task. Update it in the same change whenever you modify the repository. Keep it
brief and replace stale status with current evidence: what changed, the revision and commands actually tested, any
unresolved failures, and the next concrete step.

## Stable, Beta, Alpha: where to push (30 December, from the user; for every session)

- **Stable is `rtx3080-baseline`: the user's friend plays on it. Beta is the branch `beta`, Alpha is `alpha`.** The user picks one on the launcher's Testing tab ("Launcher version", "Switch and reload"), per PC.
- **Bug fixes and everyday work go straight to Stable (`rtx3080-baseline`, what the user calls "main"), also when not yet seen in the game (user, 31 December; this replaces "tests go to Beta first").** `beta` is for optimizing the
  friend's build, `alpha` for a test the user asks to keep apart. **Not certain which branch? Ask before pushing.** Say which one it is on.
- **What story mode's Beta and Alpha are for (user): simple mods that do not break the story. No cheats, no save edits there.** Model conversions and scripts found elsewhere are tried there too; the user watches which build is on and
  keeps out of missions with an untried script. So say with every test whether it is safe in a mission or only for free roam.
- **Tuning the friend's PC happens on `beta`, with the friend on Beta (user), so it never reaches the user's Stable.** While that goes on, the user's own tests go to `alpha`: both PCs on Beta would get each other's. When it is done, what is only
  for that PC reaches Stable as `friend-5080` lines in `scripts/pc-changes.json` or behind a setting that is off for `main`. (Settings changed by hand on Beta do not come along to Stable.) No extra save backup at a switch: the user said not needed.
- **Friends the user helps are far less technical than the user (user, January 1): make it automatic.** What we can set, we push (`scripts/pc-changes.json`, once per change, only their PC); never a list of settings for them to change by hand.
  What is left for them: open the launcher, play, send one ZIP. Steps that stay: few, by the exact words on the buttons. One thing they must decide gets one clear question in the launcher, the safe answer the default.
- Before pushing a test: `git merge origin/rtx3080-baseline` into it, so a test is Stable plus the test. Promote with a merge of the test into `rtx3080-baseline`, then bring the other test up to it. All three only ever go forward:
  no force push, no rebase, no deleting (the launcher takes fast-forwards only). An idle test is brought up to Stable now and then.
- The choice is the branch checked out (`scripts/Versions.ps1`; any other branch follows Stable). Going to a test keeps Stable's settings, cars, picture and mod settings in `squeegeeta-data\versions\stable`; leaving it puts them back and the
  test's own into `versions\last-test`, with the `own-cars-before-*` folders it made (one left behind would keep Stable from installing that car later). Saves are shared. **A new kind of file that an update changes there goes into `$sqVersionFiles`.**
- It refuses while the game runs, with files of the checkout changed by hand, and for a branch without `Versions.ps1`. `run.json` has `version`; the build line at the bottom right names it, orange on a test. The Trainer and Setup follow it.
- `scripts/tests/Test-Versions.ps1` (own repository and data folder). Not yet used by the user.

## CBR1000RR (Fireblade) V1 on the SFB 1000 (Batch 213)

A fresh conversion; the first Fireblade pack (`fbshop`) and the separate `cbr1000rrr` entry are gone. One entry, key `fireblade`, "Honda CBR1000RR (Fireblade)". Work folder on the user's PC: `SqueeGTA\fireblade-v1`
(`build.py` makes `packs`; `packs6` is V1.5: V1.4's with the picture file of `v15/pics15.sh`; `build.py` still copies the old picture file). How and what was learned: docs/motorcycle-modding.md, "A third bike".

- `scripts/CrxLocal.ps1`: two rows, from the first Fireblade pack and from ZX-6R V2, backup `own-cars-before-cbr1000rr`, one from V1 (`...-v11`), one from V1.1 (`...-v12`) one from V1.2 (`...-v13`), one from V1.3 (`...-v14`) and one from V1.4 (`...-v15`), all to `fireblade-v1\packs6`. A live older pack whose upgrade is missing keeps its own hash at Play.
- 117 shop part files: three exhausts, tail tidy, mirror delete, everything else moved. Six designs (sprayed with black lettering, 2024 Fireblade, Fireblade 2020, matte black RR-R, white lettering, plain) and 12 in the player's own colours.
- Tested: all 120 files read back from the pack, every other vehicle's model identical to ZX-6R V2's; meshlet numbers right; renders of four designs with different shop parts; grips, dash and lamps against the donor's;
  both upgrades in scratch folders; the sticker file on, off, swapped, with and without the real logos; Test-StoryMods, Test-TrainerMods, Test-WheelieStance, Test-MotorcycleFovAndCarNames.
- **V1.1 (30 December):** the user's game crashed in the shop while choosing a lettering colour (V1 looked fine till then). 19 pictures of one colour (the 12 colours, the plain design, masks, also three of the ZX-6R's) were
  4096 x 4096 and streamed in parts; they are 64 x 64 now. Only `own-picture.bin` differs, folder `fireblade-v1\packs2`, backup `own-cars-before-cbr1000rr-v11`. How it was found: docs/motorcycle-modding.md, "A third bike".
  The user went through the shop with it, no crash. If it crashes again at `+0xfd193`, work out the texture's number the same way first.
- **V1.2 (30 December), after the user's video of the shop:** every SFB 1000 wears the white lettering ("Doodle Rouge") over its paint until another livery is chosen: all 15 traffic presets, the random spawns (they took one of the 12
  patterns) and, through the stock default sticker, bikes that have no livery. The customizable liveries turned the bike black; they have index pictures of their own now, in three tones. The other curated liveries are as they were.
  Tested: pack built, lists read back, pictures read back from the sticker file, renders, all three upgrades, sticker file on, off, swapped, Test-StoryMods, Test-TrainerMods. **Not tried in the game.**
- **V1.3 (30 December), after the user tried V1.2:** bikes without a livery were plain, and a respray took the lettering off the spawned ones. The user wants it **in the model, on every bike without another livery, never as a livery
  item**. The letters' own faces have paint IDs 200 (white) and 201 (grey) now, which no shop entry repaints, in all bodies and levels; liveries draw over them. No spawned bike is given a livery for it: the patterns are gone from
  presets and from the random pick, the four curated traffic bikes are the game's again. "Finish Line" is transparent and shows the lettering.
  Tested: 120 of 120 models read back, the table and the lists read back, renders of every level and of the curated liveries, upgrades. **Not tried in the game.**
- **V1.4 (30 December):** the user had V1.3 in the game: lettering on every bike, liveries over it, all as wanted, but HONDA, RR and CBR shone silver (IDs 1 and 3 are car paints). They are **flat black under every spray** now:
  `id200=126 id201=126`, the black plastic. Only `own-packs.bin` and `.txt` differ from V1.3. Doodle Rouge is the white lettering still. **V1.4 not seen in the game yet.**
- **V1.5 (30 December), after two pictures from the user's shop (V1.4 seen, lettering not remarked on):** the 2020 livery had the spray for its red; it is painted in now (one full sheet, as the 2024's: mask all 255), so any respray leaves it
  red. Both reds are (177, 5, 23), the 2024's was (186, 6, 41): matched to the shop's **Cherry Pie**, by the tint of the user's two pictures at equal brightness (its own number was not found: the label is 7032E3FE, the paint list that has
  it, data `1D069CD59C27ED5D`, has no reader). Only `own-picture.bin` differs from V1.4. `v15/red15.py`, `v15/final15.py` (render over a green spray: no green left on the body). Shop parts still take the spray. **Not seen in the game.**
- **Names:** the SFB 1000 has a third label, 4E4EFE36, which the Scooter Bros app and "Jason's ..." in the shop use (found with `textfind`); it was not in `$sqCarLabels`. All of them say **CBR1000RR-R** now, "KD's SFB 1000" too.
  The Cars tab keeps "Honda CBR1000RR (Fireblade)". Tested in Test-StoryMods. **Not seen in the game.**
- **Friend packs with the Fireblade (30 December):** source `fireblade-v1/packs6` now (V1.5: of the four packs only the Fireblade's contents changed), four mods made together (installer and stream version). The ZX-6R's designs file is made again: three of its masks were big pictures of one colour,
  the kind that crashed the shop. All four: ALL GOOD on December 30 (71 steps between sets, old packs too), in Downloads with both installs in one zip. Names: `friend-pack/names/names4.txt`, `names/stock4`; stream output `stream-out5`. V1.5: ALL GOOD again (`out5`, `test5.log`), only the Fireblade's replaced in Downloads (`to-downloads5.py`; the user's README there has no "Private copy" line: keep it so). See docs/friend-packs.md.
- **Still to look at in the game:** the lettering without a livery and after a respray, under each livery, the customizable colours, traffic colours, flames, shadow, dash.
- Open: the Carbon RS's 12 patterns still have the game's pictures on the ZX-6R; traffic may show them as patches.

## Wheelie launch after 8be40b19
Staged Lua matched. Log sampled 18.98 degrees after timeout. Require 42 degrees or 35 after 1.1s, block INPUT_MELEE_ATTACK during Circle reservation, sweep boot around pillion. Test-WheelieStanceRuntime covers low pitch, low foot, melee timing and sweep. Both Lua tests and 900 geometry cases passed. Verify actual kick and rendered clearance in game. Camera unchanged.

## Wheelie first lift after 27efeebf
First recorded lift had 200 mm ankle height mismatch and 230 mm fitted head lift vs 380 mm later. Retry before capture above 90 mm bike-space mismatch. Reserve INPUT_CONTEXT_B plus duck at 2.4 seconds when knee ready, still require visible prompt to select. Lua runtime mock covers launch foot and first HUD frame. Verify real Circle kick and dash clearance in game.

## Wheelie support after e4739b1
Knee fit favors hips over the pillion at riding pitch, earlier leg plant, and reactive pivot. Gaze correction shared across three neck joints and skull. Single absolute batch preserved. Lua Test-WheelieStanceRuntime and Test-WheelieStance passed, two local recorded rigs solved 900/900 samples including reach fallback. Verify neck, seat alignment and transitions in game. Camera unchanged.

## Wheelie clearance and camera after 1677749
Primary standing targets require 175 mm bike-local upward shift and limit forward travel direction to 60 degrees. Earlier fallback and coordinated prompt readiness, bounded common foot/root correction (35 mm max), higher folded shin and fixed toe orientation. Preserve single absolute batch. Standing eye translation anchored in level heading frame, optional VISE event to Knee Down for 2 degrees down with timeout. Verify event delivery, tank clearance and Square on first-person starts in game. Runtime regression includes simulated 25 mm peg drift. Two recorded geometry replays passed 900 combinations, staging and camera tests passed. Solver tests cannot verify visible contact.

## Wheelie recovery after e2790689
Live mixed absolute body and additive neck publication produced gross limb errors (brake foot ~0.74 m, hands ~0.37 m). Restore single absolute batch including all neck joints from 354d6654. Never infer per-row modes from mock results. Abort on two major contact errors against previous full-weight pose. Keep primary first fit, reuse verified root across clean lifts, handle vendor cancellation and prevent recovery weight rebound. Runtime mock passes including corruption injection, 73800 max simulated instructions. Camera tests and Rust mailbox passed. Live verification still required, especially accessories.

## Wheelie rider motion and accessories (latest)
Supersedes the historical seated-lean/auto-stance notes below. Native seated wheelie animation has **zero pose overrides or mailbox offset** (grounded identity warmup only); Circle knee-knocker and Square stand-up remain contextual manual choices after 2.5 s. Keep the existing first-person camera, FOV, wheelie physics, brake, and launcher vehicle selection unchanged. Elevated stand fit ranks real leg extension with extra hip reach and head clearance, no invented pegs. Filter actual bike pitch, pitch rate, roll and vertical bump; solve smooth leg extension/hip pivot about the knee, upper-body response and distributed neck/gaze with reachable contacts. No periodic sway. If dynamic fit fails, retry known contact fit next tick, retaining bounded TTL. Watch_Root (tag 21713, SKEL_ROOT child in both inspected body rigs) samples the actual worn wrist/forearm relation; only active watch near a wrist is corrected, not parked root or Watch_Case. Measured gross hair root drift repaired without freezing strands; one settled attachment refresh even if locals read correctly; log available ponytail helper and watch target error. No full-body native sample at first lift. Offline: timing test, actual vendor patch/staging test, synthetic runtime test including parked/worn watch, no seated rows, reactive leg stretch, head motion, contact, transitions and rearm; maximum mocked callback 73,900 instructions (proxy for VISE budget). Recorded live female rider geometry: 450/450 dynamic combinations (pitch 35-80, rate/bump and cross-style blends), pinned hands/brake within 1 mm and knee target error below 1 mm. Three saved skeleton/vehicle fixtures passed. Rendered hair/watch, naturalness and first-lift hitch still require in-game verification; do not claim visual confirmation. No game asset files or Rust camera edits.

## Knee Down + Twelve O'Clock first-person wheelie view

Session-only patch to the user's installed Knee Down v1.0 game-camera script (no additional camera writer, third-party script redistribution, vehicle geometry, or wheelie physics edits). The installed VISE first-person native's underlying mode test reads +0x98 == 2 through the same view-state accessor as the emulator's F7 hook; also handles the title's own first-person flag. Game-camera writes now require that native to report true, screen visible and F7 transition finished. Existing distance grace applies only while true; mode-off resets state immediately. A nose-up bike with rear contact and lifted front wheel triggers smooth pitch compensation (8-30 degree rise, 0.10s blend, ~4 degree base before existing rest-look/acceleration effects). Both wheels grounded and normal climbing are unchanged; manual stick/mouse and yaw preserved, inherited pitch excluded from mouse delta during wheelies. First-person switch mid-wheelie initializes road-facing; landing eases back. One activation log per run. Original mod and session timestamps preserved; repeat patch is idempotent. Tested actual local v1.0 via scripts/tests/Test-KneeWheelieCamera.ps1 (ten checks), and the actual injected Lua helper via offline Lua 5.5 (30/60/120 FPS, mid-wheelie F7, jump, missing contact, inherited/manual pitch). User confirmed the first-person wheelie correction feels good in-game. Keep that correction unchanged. Keep the launcher startup fix and stable vehicle names intact.

### Seated head lean and knee-knocker wheelies
Twelve O'Clock 1.1.0 is patched in the launcher session only; its vendor file, riding task/physics, brake controls and settings are unchanged. Own modules in scripts/mods calibrate the rider skeleton using native bone axes and seat anchors; the batch pose service in VISE 0.9.10 documents binary handles, bone names, shared TTL and clear_all scoped to the script. The original constrained solver leans the seated head left, then after 2.5 seconds of uplift automatically blends over 0.42 s to left knee on the rear seat, right foot pinned/animated for LT brake, both hands pinned to the measured grip positions. After unlock, a contextual Circle/B hint at bottom right alternates SIT DOWN and KNEE-KNOCKER. Reuses the vendor UI kit's existing HUD callback and shapes (PlayStation Circle or Xbox B), not an extra UI renderer or world interaction. A new press is accepted only while the hint is drawn and the lifted bike is eligible; only the default driving duck/crouch actions are disabled in that context. R3/look-back and L3/nitrous remain untouched. Pose returns to seated on sustained descent/landing, releases on interruptions, avoids knee-knocker with an occupied/unreachable rear seat, expires the pose in 130 ms if interrupted. Actual live log from e3b53bf: VISE FK bridge and batch pose accepted, then at 1.6 s 'attempt to index nil with create' because the sandbox has no coroutine global; the controller disabled itself before 2.5 s. Replaced coroutine with an explicit bounded begin_fit/advance_fit cursor, preserving the solver and splitting work over ticks. The previous game's native first-person horizon correction and 115-degree preference remain unchanged. With both mods on, an opt-in worker consumes the bounded actual solved head displacement from TwelveOClock's own atomic VISE store; the verified viewport-copy translation at +0x30 is eased only in the existing F7 first-person driver view, never in menus/cinematics/third person. No extra camera, render-thread file reads, runtime engine physics changes or modified game assets. Expiry and fresh-session checks reject stale samples.
Offline evidence: cargo check --offline -p larp-hle, three standalone Rust mailbox tests, scripts/tests/Test-WheelieStance.ps1 against the installed vendor script (16 checks), Test-WheelieStance.lua (timing at 30/60/120 Hz, stance toggle, balance/landing/IK primitive), and Test-WheelieStanceRuntime.lua (synthetic skeleton, actual controller/runtime modules with coroutine=nil; tests early Circle ignored, PS/Xbox HUD, auto 2.5 s, both toggle directions, cinematic guard, camera switch, landing and input release). Local read-only source data: both player rigs, sport/dirt reference poses and Double T/Sanchez seat anchors at 30/45/60/78 degrees; 176 solved blend samples pinned hands/brake foot within 1 mm, left knee target within 6 mm at full stance, stationary limb offsets within 1 mm. Added native head-position readback at settled poses (compares measured vs solved displacement; batch acceptance alone is not proof that it rendered). Live VISE calibration/pose acceptance already logged, but post-fix actual stance appearance, Circle prompt and CBR fit remain unverified in game; next play check the new fit/transition/readback logs and Circle prompt. Steering/grip fit and native first-person head movement/occlusion still need the in-game check. If no named grip anchors exist the captured grip points remain the anchors; do not claim these tests verify dynamic hand placement on every motorcycle.

## Launcher startup responsiveness

Moved the opening Git fetch off the GUI's critical path. It starts concurrently with page construction and is polled by a WinForms timer, still with a 15-second deadline. Idle windows apply fast-forward updates and reload; active users get an Update + reload prompt instead. Direct Play retains its bounded pre-game update. Exact known V29-or-newer car manifests skip superseded installers, while old/unknown manifests retain their original path; current CrxLocal hash-guarded updates remain unchanged. Batched page layout/row construction without changing choices. Offline profile originally reached window-ready in 6.4 seconds (subsequent runs varied from 10 to 15 seconds), **before** any network wait. Removed up to 15 seconds of additional blocking; actual network and user-visible timing not verified on the installed build. `scripts/tests/Test-LauncherStartup.ps1` passed all nine mocked fetch cases. Full window construction against current settings succeeded offline; installed pack manifest matches R34 V5. No gameplay assets, car packs, or emulator changes.

## Motorcycle FOV and stable launcher vehicle names

Twelve O'Clock has no independent camera FOV. The first-person vehicle FOV shared by Knee Down and ordinary driving moves from 110 to 115 horizontal degrees (one supported step; prior 105 and default also migrate), on next Play with either motorcycle mod on, outside VISF. A new once-per-stage preference marker supersedes the old 110 marker and respects subsequent F10 choices and other existing custom FOV values. No change to wheelie physics / camera wobble / third person. Launcher reads legacy modded car names without their trailing build numbers, retaining model years, V-Spec II, model keys and exact own-cars.txt file hashes; older CR-X picks resolve by stable key. Future conversions update the existing selection under its canonical name, not a numbered choice; hash-guarded rollback remains internal. Offline `scripts/tests/Test-MotorcycleFovAndCarNames.ps1` passed ten checks using scratch INIs and pack-list fixtures, including migration with the old marker; 115 remains to be checked in-game. No vehicle geometry or V5 pack bytes changed.

## R34 V5 vehicle update

Local pack `r34-v5/packs` follows V4; all seven input and output hashes guarded in `scripts/CrxLocal.ps1`. Reused original engine-bay cap perimeter for fitted lower tray, firewall and wheelhouse returns (cap remains removed); retained all 70 stock-source trunk liner triangles and closed rear floor seam. Compiled open-compartment top renders checked, engine not hidden. Driver/passenger anchor moved 80 mm rearward, steering-wheel distance matches the original Elegy; symmetric cushion support and 0.770 m headroom checked. Both aftermarket spoiler models at 3 LODs restored to native part-local rigid slot-33 records, OEM tall R34 wing rigidly bound to spoiler bone rather than saturated donor patch 149 (wing itself will not bend; trunk deformation unchanged). All 50 collision solids exactly identical, suspension delta zero, 0/5346 cage sign failures. 291 non-R34 redirects and payload bytes identical; shared tables/pictures unchanged. Scratch seven-file install/backup/repeat/session hash passed. V5 own.bin SHA256 `051F398337CB2CAC29FA6350706C7109F33D32246AEE5BB7A473D50D51AD1AD1`. No runtime patch or model files in git. Close game then normal launcher Update; in-game open hood/trunk, occupant pose and wing movement still need confirmation. See conversion markdown.

## R34 V4 vehicle update

Local pack `r34-v4/packs` follows V3 and is guarded on all seven exact input hashes in `scripts/CrxLocal.ps1`. Fixed aggressive splitter outer amber vs inner dark vents, recessed core and grille backing, centered original front badge components, rear lamp chrome trim, exact center-only roof mask, 38 covering engine-bay triangles, and collapsed hood UV streams 28â€“31 using native Elegy layout. Top/face renders verified center mask, exposed engine and symmetrical lamps; carbon texture still requires an in-game check. Native suspension transforms unchanged, 21 changed shop resources have unchanged collision bounds, 0/5346 sampled cage sign failures. All 291 non-R34 redirects/payloads and V3 shared configuration/picture bytes unchanged. Seven-file update/backup/repeat/session hash passed in scratch. New own.bin SHA256 `C88E8F3CA684C6DED707F11F0FE3424F75B7AD4FCDBA1D4C29394361F70DB8AF`. No model files in git, no runtime patches or gameplay scripts. See `docs/vehicle-modding.md` for exact source-face and UV analysis. Close game then normal launcher Update; confirm actual visuals/damage before claiming game-tested. CBR/CRX/wheelie untouched.

### R34 V4 name-only update

Added the three native Elegy label hashes to existing selected-car names (long Nissan R34 Skyline, short R34 Skyline). Scratch tests using actual installed V4 list, CBR coexistence, reverting stock selection and Real Florida suppression passed. No pack or save/vehicle ID changed. Phone appearance still to be confirmed in game.

## Desktop shortcuts (based on 829201a9)

Shortcut creates SqueeGTA VI and SqueeGTA VI Trainer via local SqueegeetaTrainer\launcher\Shortcuts.ps1. InstallShortcuts.ps1 installs the companion files. Tested with disposable .lnk files. Gameplay unverified. No performance changes.

## What this is

Squeegeeta runs the Xbox Series build of GTA VI on one Windows PC. Since 2026-12-07 it is
[gamingwithhomie/larp](https://github.com/gamingwithhomie/larp) (GPL-3.0-or-later; the community fork of CNF's larp,
VIctory line; switches `LARP_*`, the app `larp.exe`, crates `larp-*`) at v1.2.2 `3a4c0c7`, plus the commits on top of
it here. The base commit is a merge whose first parent is larp's `3a4c0c7` and whose second is this fork's previous
history. larp's own rules are in `docs/larp-AGENTS.md`: they are for larp's repository (its issues, PRs and
milestones), not this one; nothing is posted there from here. larp updates: `git fetch` from
https://github.com/gamingwithhomie/larp.git works from the cloud container; read new commits before taking them, or
run them first as `-Fork larp` at a new pin. larp's Cargo profile is thin LTO.

Earlier engines, on branches with their own AGENTS.md: `squeegeeta-darner` (Darner `de8d420` plus ours, 2026-12-03 to
2026-12-07), `squeegeeta-foxhound` (foxhound `94c3c5f` plus ours, 2026-12-02 to 03), `squeegeeta-legacy` (November).

## Target and workflow

- Target PC: GeForce RTX 3080 12 GB (driver 621.40), Ryzen 7 5800X3D (8 cores, 16 threads since Dec 19, formerly 5600X), 64 GB RAM, Windows 11
  build 26300, Resizable BAR on (since 2026-12-03). NVIDIA Shader Cache Size: Unlimited. larp's shader-heap driver
  setting raised for `larp.exe` (`larp.exe nv-profile --mb 2048`, administrator, 2026-12-07): without it the first
  larp run ended in a device removal.
- The user's checkout is `D:\GTA6\Squeegeeta\squeegeeta`; the game is `D:\GTA6\game_scarlett_master.exe`. Game files,
  caches and saves stay outside the checkout.
- The user tests from PowerShell with one-line commands, one per code block (multi-line pastes arrive reversed),
  and one test at a time: wait for the ZIP before giving the next. The user wants real progress, not a string of
  small switch tests: look at the other forks for big steps first (`docs/fork-survey.md`, XSEmu's
  `runners/catalog.json` lists the known runners).
- `scripts\Test-Fork.ps1 -Fork squeegeeta -SeriesS` builds `-p larp` here and runs `larp.exe run <exe> --console
  series-s --execute` with `LARP_*` paths; larp's runtime folder (bin\dlss, bin\fsr, bin\shader-replace: no game files)
  comes once from its release ZIP (`larp-v1.2.2-windows-FULL.zip`) into `%LOCALAPPDATA%\squeegeeta-test\larp\runtime`,
  shared with `-Fork larp` (same cache and saves). `LARP_UPSCALER_SCALE=0.667` (DLSS Quality's size; larp's own
  default is 0.5). Its console log is UTF-16 with wrapped lines: decode, then join records on timestamps.
- `scripts\Squeegeeta.ps1` is the user's settings window and launcher (below).
- Cloud sessions are Linux: source work and portable checks only (`cargo clippy -p larp --target
  x86_64-pc-windows-msvc`, with MSVC-only crates swapped in a scratch copy if they fail to build here).

## Status (2026-12-07)

Same PC, Series S, DLSS at Quality's size, warm pipelines, Resizable BAR on; median frame of the five-second lines
under 150 ms by draws a frame:

| Build | 1,000-3,000 | 3,000-5,000 | 5,000-7,000 | 7,000-9,000 | Preparing |
|---|---|---|---|---|---|
| **larp v1.2.2** (ZIP `squeegeeta-test-larp-20261206-205941`, shader heap raised) | **36 ms** | **43** | **48** | **59** | 4-9 ms |
| larp, first run (`...-193730`, device removal at the end) | 40 | 48 | 58 | 63 | 5-9 ms |
| Darner + ours (`squeegeeta-darner`, 7-min baseline) | 53 | 61 | 70 | 77 | 32-47 ms |

No frame over 150 ms in either larp run; the card 63-77 % busy; hardware ray tracing on (larp turns it on whenever the
card has DXR tier 1.1; no switch). The larp runs played the prologue (larp's own saves), the Darner one a later scene.
The user: "holy way better", "almost playable even i wanted to keep going".

## Settings window (2026-12-07)

`scripts\Squeegeeta.ps1`: a Windows Forms window that keeps its choices in `%LOCALAPPDATA%\squeegeeta\settings.json`
and plays: console (Series S/X), upscaler and its scale, display mode (borderless, windowed, windowed maximized by
the launcher), frame rate cap, controls, and the **audio output device**. Buttons: Save, Play, Shader-heap fix
(administrator), desktop shortcut. Play runs `cargo build -p larp` (a no-op when up to date) and uses the same runtime
folder and home as Test-Fork.

- First run on the PC: the choices reached the game, but the **sound stayed on the Windows default**. The first
  version set Windows' per-app output (`AudioPolicyConfig`, as EarTrumpet) for `larp.exe`; that did nothing. Now the
  device id goes to larp as `LARP_AUDIO_DEVICE`, and `crates/larp-hle/src/audio_device.rs` replaces
  `IMMDeviceEnumerator::GetDefaultAudioEndpoint` (slot 4 of mmdevapi's shared method table, before the title runs)
  to answer playback with `GetDevice(id)`, falling back to the default when the device is unplugged. Its log lines
  start `audio:`: "the title's sound goes to the device chosen" means the title asked and got it; "asked for the
  Windows default" means no device was chosen; no line at all means the title opens its output another way
  (`ActivateAudioInterfaceAsync`?), which is the next thing to cover.
- Second run: fixed; the log shows `audio: the title's sound goes to the device chosen`. Then a **volume slider**
  (0-100 %): `LARP_AUDIO_VOLUME`, set in the same hook on the device the title gets, as the process's default
  session volume (`IAudioSessionManager::GetSimpleAudioVolume(NULL)`, the Volume mixer's slider for it).
- The first version also only wrote a play log: a crash left no ZIP. Now a timer watches `larp.exe`; when it ends
  (closed or crashed, also when the window was closed first) the launcher asks for a note and writes
  `Desktop\squeegeeta-<time>.zip` (play log, larp's `crashes.log` and other logs written since the start, settings,
  env, exit code) with 25 MB parts when over 28 MB, as Test-Fork.

## Speed (2026-12-07)

Launcher run with sound and volume right (commit 07665e4, Series S, DLSS Quality, borderless): 40/47/49 ms at
1-3k/3-5k/5-7k draws (about 21-25 fps), preparing 4.5-8 ms, card 55-78 % busy. So neither our preparing nor the card
is the whole frame; the title's own loop is a large part.

- Merged larp upstream to a8d0dee (64 commits after v1.2.2: descriptor spin budget, object fast paths, shader cache
  miss coalescing, xasync use-after-free races, F9 overlay fixes, `tools/measure`). Clean merge; Windows clippy clean.
- Launcher: frame generation (`LARP_FRAME_GENERATOR` fsr|mvfg with `LARP_FRAME_GENERATION` 2x/3x; DLSS's needs RTX
  40+), FPS overlay (`LARP_PERF_OVERLAY`, default small, so fullscreen shows FPS), Reflex on|boost|off.

- First profile (open world, ~9 min, 15-24 fps; the launcher trimmed the 67 MB profile to its two ends, now
  copied whole): the process kept ~8.3 of the 12 logical cores busy. Game threads ~5.9 (job workers spend much of
  it entering and leaving waits; render threads are ~35 % larp recording, ~17 % NVIDIA's driver, ~5-10 % blocked on
  `global_table_bound_gfx`/`heapfeed::written` locks, which serialize table rewrites for correctness). **NVIDIA's
  "D3D Background Thread" 0-3 ran `nvgpucomp64.dll` (the shader compiler) at ~1.7 cores the whole session**, and
  pipelines larp made "from blob" in play took 340-1516 ms in the driver (`from_blob_driver_ms`), i.e. compiled:
  compiled. Not the cache size: the user's NVIDIA shader cache was already Unlimited. Blob loads in play by run:
  the second larp run of 2026-12-07 (same larp.exe as the first) 2150 in 16.9 s (7.8 ms each, longest 168 ms);
  today's runs, each on a newly built larp.exe, 69-90 ms each, longest 0.6-2.3 s. Likely the driver's cache does
  not carry over to a rebuilt larp.exe, so every rebuild recompiles (and the ~6,000 pipelines loaded at the start
  compile in the driver's background threads for minutes). Test: two runs on the same build.

- Second profile, same larp.exe as the first (12 min): the D3D Background Threads again 906 s of CPU, blob loads
  in play 66 in 9.3 s, longest 1.7 s. So not the rebuild either; cause still unknown.
- `crates/larp-loader/src/driver_threads.rs`: every 30 s the log says how much CPU the driver's compiler threads
  ("D3D Background Thread *") took (`driver compile:`), and `LARP_DRIVER_COMPILE_PRIORITY=low|idle` sets them below
  normal (lowest). Launcher row "Driver compiling", default low.

- Other repos checked 2026-12-07: larp merged again to 54f922c (16 CPU-side perf commits: lock-free heapfeed,
  regions and buffer-object paths, copy coalescing, WDDM residency priorities; `LARP_KEEP_WORLD_LOAD`, which the
  launcher sets). Darner: larp ports and bench tooling. SandBar: title-thread placement by a cores model (on its
  Victory base, not a drop-in). XSEmu: warm-up reads kept pipelines back once per executable and driver so the
  driver's own cache holds them (#658) - fits the NVIDIA recompiles here, unconfirmed.

- Run on 4000304 (larp 54f922c, driver compile threads lowered, world-load keep), 16 min: 40/46/55/65 ms at
  2-4k/4-6k/6-9k/9k+ draws (r_sq6 44/49/54/66, profiled), "felt the same". `driver compile:` lines: bursts of
  0.5-2 cores all through play (not falling off after the start), with only 71 pipelines made in play. In the
  profile, ~10 % of the game threads' time in NVIDIA's driver is pipeline creation, the rest ordinary recording
  (execute_indirect, bind, copies, list open/close; lists and allocators are pooled). What feeds the driver's
  background compiler is not visible from our side.

- Batch 1 (user: "do 1 and 2, batch them"), from the second profile's render threads (10 threads, 1615 s CPU;
  busy time 40 % larp, 17 % title, 15 % NVIDIA, 18 % blocked on locks): `global_table_bound` held one lock for
  every block's first bind of a frame, 16.6 % of the render threads' busy time waiting behind it (~5 waiters per
  holder; inside: 45 % larp descriptor copies, 30 % title code). Now 64 striped locks by block index; a nested bind
  waits at most 4 ms for its stripe and goes on without it (no deadlock). Plus larp upstream to 0a1635a (zero-copy
  pipeline catalog, shared GraphicsState). Left for later: the heap pass's walk over every watched range per frame
  (`draw.rs` `by_watch` x `meets`, ~1.2 %), the in-place copies (`safecopy`, bandwidth), Opus decoding on the
  title's audio thread (the busiest thread, ~70 % of a core, a quarter of it `opus_pure`).

- Batch 1 run (profiled, 6 min, "ran the sameish"): render threads' lock waits 18 % -> 14 % of busy time, the
  global tables' share 16.6 % -> ~5 %; the rest moved to `heapfeed::written` (over half of what is left). Frame
  times unchanged (43/55/66 ms at 2-4k/4-6k/6-9k draws; profiled r_sq7 43/49/64). Why: the CPU is full. Profiled
  runs average 7.8-8.5 of 12 logical processors busy (6 cores with SMT), so a thread that stops waiting competes
  for the same cores. By CPU time (r_sq7, approximate): kernel (waits entered and left, mostly the title's job
  workers) ~2.1 cores, title code ~1.7, NVIDIA's compiler ~1.4, larp graphics ~1-1.5, NVIDIA driver ~0.65, larp
  audio (XMA + Opus) ~0.5, dstorage inflate small. No DXR state objects (larp's RT is compute); the compiler's
  pipelines are ordinary ones. Waits need less work, not less waiting.
- Batch 2: `heapfeed::written` queues a range's slot under the lock and takes its bytes (>= 256) after letting the
  lock go; a range meeting a copy in flight waits for it and is taken under the lock (order of the same bytes kept);
  `send`/`take_for_send` wait for copies in flight before taking the queue (`Feed::settle`).

- User: "stop finding excuses ... larp is thinking outside the box, making up new processes". Batch 3, processes
  replaced rather than tuned:
  - Quick polls (`LARP_QUICK_POLLS=1`, launcher row "Game thread polling", default on;
    `crates/larp-hle/src/modules/waits.rs`): the title's job workers sat in `NtWaitForSingleObject` (via
    `KERNELBASE+0x1427f`, from title+0x221c3c2 and +0x43c421e) 93-97 % of their samples yet took 12-23 % of a core
    each: polls, a system call each here and nearly free on the console. A zero-timeout, non-alertable poll is now
    answered "unsignalled" in user mode when a real poll found that handle unsignalled at most 200 us ago and none
    of the title's SetEvent/PulseEvent/ReleaseSemaphore/ReleaseMutex (now ours, passed on) on it has returned
    since; anything else signalling it is seen at most 200 us late. `title waits:` lines every 30 s count polls,
    polls answered here, real unsignalled polls, blocking and alertable waits.
  - `pipelines: first used ...` beside each frame line: whether the driver's compiling (`driver compile:`) follows
    pipelines' first uses (then: use each once during the load hold, so the driver compiles there).

- Batch 3 run (38f4fdc, 17 min, "felt a little better"): 34/41/46/58 ms at 2-4k/4-6k/6-9k/9k+ draws against
  40/46/55/65 on 4000304 (unprofiled both): 13-15 % faster, card 69-76 % busy (was 56-70). From batches 1-2 (the
  profiled batch-1 run hid it); quick polls answered nothing in play: polls ~35/s, **blocking waits 25,000-40,000/s**
  (the kernel churn is real sleeps and wakes, not polls). `driver compile:` follows `first used`: 30-700 ms of
  compile per 30 s where almost no pipeline was used for the first time (16:11-16:14), 25-58 s per 30 s where
  ~200 were (~230 ms each), though they were made at the start: NVIDIA compiles at first use.
- Batch 4: `LARP_PREUSE=hold|background|off` (`pipeline/make.rs` `preuse_all`; launcher row "Driver shader warm-up",
  default hold): every made pipeline is bound once (root signature + SetPipelineState) on lists of ours, closed and
  never run, on up to 8 threads, while the title is still held (or after, beside it). Log line `pipelines
  (LARP_PREUSE): ...`. If binding does not start the driver's compile (only running would), the `driver compile:`
  lines at the hold stay low and in play stay as before.

- Batch 4 run (55438c4, 11 min, "about the same"): binding 6,660 made pipelines took 1 s at the hold and did not
  start the driver's compile (it still follows first uses in play; 11 s of compile per 30 s against 18 on batch
  3, route-dependent). 38/42/50/54 ms, as batch 3 within noise.
- Batch 5: the warm-up's lists are run on a direct queue of ours (state only, no draw or dispatch; each waited for
  on a fence before its allocator is reset; `lists_run` in the log line). The title's waits classified: the
  title's CreateEventW/ExW and CreateSemaphoreW/ExW are ours (passed on) to note each handle's kind, and every 30 s
  `title waits by object` counts per kind the blocking waits back within 20 us, slept then woken, timed out, and
  the title's signals.

- Batch 5 run (8e8f357, 8 min, "about the same fps, but less hitching and hiccups"): the warm-up's 32 lists ran
  (6,694 pipelines, 1 s). Waits: objects the title did not create through CreateEventW/ExW or
  CreateSemaphoreW/ExW ("other") take 27-34k signals/s and ~20k slept + 8-10k at-once waits/s, no timeouts (one
  wake per job); its own semaphores only 1-2k/s.
- Batch 6: `kind_of` asks `NtQueryObject` (type name) once per handle not created through us; signals counted by
  call; slept waits by duration (<100 us, <500 us, <2 ms, more). `LARP_WAIT_SIGNAL_SPIN_US` (0-100; launcher row
  "Game thread wake-ups", default 20; needs the wait hooks, so the launcher sets `LARP_QUICK_POLLS=1` with it): a
  blocking wait that finds its object unsignalled (a real zero wait first) watches the handle's count of the
  title's signals for up to that long, no system call, then makes the system's wait (mostly taken without sleeping
  if the signal came). `spin_caught_signal`/`spin_missed` in the log.

- Batch 6 run (2d74668, 15 min, "didn't see any hitching really, same frames"): driver compile 5 s per 30 s
  (18 on batch 3); 36/40/57/57 ms (6-9k from 16 samples). The objects are auto-reset events created elsewhere
  (NtQueryObject: Event), ~28.7k SetEvent/s; ~15.6k waits/s find them set, ~13k sleep (<100 us 4.6k, 100-500 us
  3.5k, 0.5-2 ms 0.9k, longer 1.2k). The 20 us signal spin caught ~40 %; about even. The earlier "~2 cores of
  kernel" estimate was inflated (it gave waiting threads' processor time to the kernel); the sleeps cost more like
  0.2-0.4 cores, so a user-mode event would save little. The title's audio thread is the busiest (~83 % of a core).
- Other repos checked again (user: before the next test): larp merged to 7c24b49 (64 commits, 16 perf: DSP
  convolution 1024-pt real FFT, mimalloc as the global allocator, shader translation -27/-34 %, fixed-function state
  dedup, empty lists not submitted, present fast path, small GPU-owned copies in shared heaps, pipeline warm
  manifest; xasync races fixed). Conflicts: AGENTS.md (ours kept, upstream's into docs/larp-AGENTS.md) and
  `pipeline.rs` (our `log_first_uses` beside their `mod manifest`). Windows clippy clean (scratch copy swaps mimalloc
  for the system allocator: its C build needs MSVC). XSEmu: launcher/Linux work, warm-up builds what feeds the
  present first. Darner, SandBar, NVIctory, mandy, foxhound, Leila: nothing new.

- Profile on the merged build (ae4df45, profiled, "same-ish"): 44/51/60/59 ms (profiled r_sq9 43/55/66/77). The
  driver's compiler 0.19 cores (1.44 before the warm-up). 7.2 logical cores busy, 6.4 of them title threads; ~20
  job workers (start title+0x2215ea0) at ~30 % of a core each with 91-96 % of samples in `NtWaitForSingleObject`
  from title+0x221c3c2 through our WaitForSingleObject, 3-6 % in title code: the CPU goes into waiting and waking
  (wait/wake round trips look far dearer than usual on this PC; Windows 11 build 26300, maybe VBS/HVCI). The
  earlier correction ("0.2-0.4 cores") was wrong.
- Batch 7: `title threads:` every 30 s (`driver_threads.rs`): the title-started threads' kernel and user cores.
  `LARP_USER_EVENTS=1` (launcher row "Game wake-up events", default on; `waits.rs`): the title's auto-reset events
  (NtQueryEvent type 1), taken at first wait or signal, keep their state as a count (1 set, 0 clear, -n committed
  waiters): SetEvent with no waiter and a wait on a set event make no system call; the system's event is set only
  to wake a committed waiter. Waits not ours (WaitForMultipleObjects(Ex), SignalObjectAndWait, alertable) get the
  set handed to the system first; a flusher hands on a set left untaken for ~1-2 ms; CloseHandle drops the state.
  A unit test covers set/take, double set, timeout, cross-thread wake and hand-on (Windows only, not run here).

- Batch 7 run (4ac48ce, 23 min, "only 2 hitches i saw", no hang): 37/42/53/52 ms (as batches 3-6). User-mode
  events: ~160 events taken, ~45 % of waits and sets in user mode (12-15k/s), the rest through the system
  (committed waiters), sets handed on ~0. `title threads:` by GetThreadTimes: **kernel 0.95 cores, user 7.35**:
  the waiting was never the main cost; the profiler's "95 % of samples in NtWaitForSingleObject" contradicts the
  user time. GetThreadTimes counts whole clock ticks (~15.6 ms) and misreads threads that run in short bursts.
- Batch 8 (measurement only, keeps batch 7): every 30 s every thread of the process by `QueryThreadCycleTime`
  (exact cycles, at a rate measured once): cores by group (title, driver, larp and the rest) and the 12 busiest
  threads by name or start (`threads by processor cycles`).

- Batch 8 run (79ad820, 19 min, "same-ish"): by cycles, title-started threads 8-9 logical processors of 12
  (driver ~0.05-1.2 in bursts, larp and the rest ~0.3-1.1); the audio thread ~0.8-1.0; ~20 job workers (start
  title+0x2215ea0) 0.38-0.45 each, nearly alike: busy-waiting in the title, or costly waits (VBS/HVCI?), not told
  apart yet; the sampling profiler cannot see it (their samples sit in the system's wait).
- Batch 9 (measurement): `title waits: processor cycles ... inside the system's waits` (QueryThreadCycleTime around
  each single-object wait of the title) and `cycles_per_s` on the cycles line, to set against the workers' cycles.

- Batch 9 run (8077fd7, 17 min): cycles inside the title's single-object waits ~150-180 M/s at 3.69 G/s =
  **0.05 cores** (~8,300 cycles, 2.2 us a wait, ~20k waits/s): waiting is cheap, no VBS cost. The title-started
  threads' 8-9 logical processors are their code (the title's, or ours called from it). The sampling profiler was
  biased: at normal priority on a full processor it ran only when a core freed, when a thread went to wait.
- Batch 10: the profiler's thread runs at THREAD_PRIORITY_TIME_CRITICAL; the launcher samples every 10 ms.

- Batch 10 profile (8850c69, time-critical sampler): the job workers' samples now show title code 14-19 % (was
  4-6 %). Their title code is spread thin: the hottest 4 KB page 2.3 % of their busy samples, the top call chain
  1 %: real work over many systems, not a spin loop. Ours on them: draw recording (bind/stage_lists ~7 %), in-place
  copies 2 %, and `Instant::now` 1.6 % from the signal spin. So the title's own simulation fills the 6 cores.
- Batch 11 (launcher only): "Game detail (CPU)" writes the title's own settings into
  `data\7952987A\settings.ini` `[untested]` (larp-game/src/settings.rs; values by their choice names): lighter =
  object_detail_distance 0.75, grass_lod 0.5, small_cull_threshold 1, rt_dynamic_shadows off, particle and grass
  shadows off/low, hair, water and wave simulation low; lightest adds 0.5 / 0.25 / 2, particles, trees, imposters,
  fur low. Default lighter. Signal spin off by default (setting renamed SignalSpin2).

- Batch 11 run (1afc2c8, lighter, but profiled: the box stayed ticked; "felt worse all around"): median 49 ms at
  6,350 draws against the last profiled run's 50.7 at 6,049: no change. Only 8 of the 9 lighter settings took:
  the user's settings.ini, written by an older larp, still had `lod_scale = default` (RENAMED_KEYS: the old name of
  object_detail_distance) further down, which overrode 0.75. The title's own values (log): grass_lod 0.8, hair low,
  small cull 1, ray-traced moving shadows on, particle shadows on, water and wave simulation medium.
- Batch 12 (launcher): `lod_scale` cleared with our keys; the profile box starts unticked every time.

- Batch 12 run (56cde48, lighter, unprofiled, 21 min, "felt better than before"; a stretch of minigames at 30+
  fps): all 9 applied (object_detail_distance 0.75 against the title's 1). By draw band, against batches 7-9
  (game's own detail): 34/40/45 ms at 2-4k/4-6k/6-9k against 37-39/42-45/53-54: 8-15 % faster at the same draws,
  15 % in the 6-9k band (91 samples); median draws 4,750 against 5,400-6,100.

- Repos checked 2026-12-08: larp +191 (mostly fixes; five small perf: host float forms opt-in, frame interval
  reuse, joined ranges compacted, dstorage capacity, lock-free drive mask); SandBar, XSEmu (launcher), Darner,
  NVIctory, mandy, foxhound, Leila: nothing to port. New: **GIMZZY's larp V4** (no public Git; package and GPL source
  mirrored by XSEmu at pub-da8e4edb40894fb6b3e26e9cdffb1688.r2.dev/gimzzy/4.0.0/, source sha256 ef2dbbd7..., checked).
  A different line (CNF larp + DILIH + Darner + larp-weather-fix): ~190 switches and ~100 files ours lacks, ~40
  switches on by default after timed laps (apps/larp/src/defaults.rs), among them LARP_JOIN_WAKE (wakes sleeping job
  workers for queued work when main enters a task-graph join: their notes put ~60 % of frame jumps on main parked
  20-40 ms in joins whose last node started late) and LARP_RECORD_SIDE=priority (the title gives its job pools
  highest priority and its recording threads normal). Source unpacked in the scratchpad (gimzzy/src).
- Batch 13 (launcher): "Engine" row, Squeegeeta or GIMZZY's V4: the package downloaded once to
  %LOCALAPPDATA%\squeegeeta\gimzzy, checked against XSEmu's SHA-256 (zip b2a7af31..., larp.exe f504e29c...), run
  as XSEmu's runner does (LARP_OWNED=none, LARP_MFG_UNLOCKER=off, its own shader-replace), its own cache and data
  (ours copied in once; ours never written by it). Same settings, log capture and ZIP.

- Batch 14 (user: port both, each behind a switch, off unless set): GIMZZY's two, ported from its source
  (GPL-3.0-or-later; file headers keep "Modifications Copyright (C) 2026 GIMZZY", the notice of its
  COPYRIGHT-GIMZZY.txt, which has no other 7(b) term; neither file credits DILIH). Places in `larp_game::hooks`
  (`JobPools`, `TitleThreads`; same image hash as GIMZZY's, bytes compared against its arrays by script).
  - `LARP_JOIN_WAKE=report|1|all` (`crates/larp-hle/src/joinwake.rs`, installed in `run.rs` before the title runs):
    entry hook on `TaskGraph_WaitAndReset` (title+0x5098940) and its end (+0x5098990); the pool code
    (`Job_CreatePoolN`, `Job_PoolPop`, queue tests, `Job_PoolSignalPending`, `Job_PoolWakeWorkers` whole) compared
    first, else refused with a WARN. Only the main thread (learned by the world join's return, +0x67b779), only
    joins whose graph is not done: pools 0/1 ask the title's wake loop for min(busy + queued, workers), pool 0's
    excess to its linked pool; `all` every worker. `join wake:` line every 30 s (joins, queued, woken, joins
    under/over `LARP_JOIN_WAKE_MS` (12) with and without a wake, mean, longest, must-be-zero counts).
  - `LARP_RECORD_SIDE=priority|report` (`crates/larp-hle/src/modules/recordside.rs`): placement's `CreateThread`
    sorts the title's threads by the trampoline (title+0x2215ea0) block's entry (render, recording, submit, job
    worker by pool) while still suspended; `priority` gives render and recording threads highest (the pools'
    level) before they run, and the title's own `SetThreadPriority` (exported only while the switch is set) is
    held at highest for them. `record side:` line every 30 s: per class live/seen, base priorities now, the
    title's calls, calls held, refused sets (must be zero), "NOT WORKING" if no render/recording thread sorted.
  - Launcher rows "Wake workers at joins" (off | 1 | all | report) and "Recording priority" (off | priority |
    report), both default off; ours gets nothing set when off. GIMZZY's engine turns both on by its own defaults,
    so it is told the row's choice either way (`0`, or its `1` + `LARP_RECORD_SIDE_PARTS=priority`). Window 920 px.
  - Checked: Windows clippy clean in the changed files, tests included (`-p larp-hle -p larp --tests`, scratch copy:
    mimalloc -> system allocator, larp-gpu's D3D12MA and the dxc step left out, `CARGO_FEATURE_PURE=1` for blake3's
    asm). Not run on Windows yet; the launcher not parsed by PowerShell here.

- A/B 2026-12-08, game's own detail, warm caches (GIMZZY's first start compiled ~30 min at the menu and ~18 more
  at the world's load): **ours + JOIN_WAKE=1 + RECORD_SIDE=priority** (a75a767, 6 min, "no hitches, looked great,
  better FPS than ever"): 34/38/44 ms at 2-4k/4-6k/6-9k draws, median 38.2 ms (26.2 fps) at 4,921 draws, against
  ours before 37-38/42/53 ms (median 43.6-46.5): 8-17 % faster, 17 % in the 6-9k band. GIMZZY's V4 (5 min,
  "hitchy, laggy, looks great"): 62/53/59/76 ms at 2-4k/4-6k/6-9k/9k+, median 61 ms (16.4 fps) at 7,572 draws: it
  draws more (looks better) and is slower on this 6-core CPU. Launcher defaults now JoinWake 1, RecordSide
  priority (4e86d7d).

- 2026-12-08, user: game detail back to the game's own ("lighter looked like shit compared to the game"), no
  confirmation runs; check repos, keep changing and fixing. Batch 15:
  - larp merged to 447b9cb (209 commits: dstorage archive reads ~4x faster with a file handle per worker,
    copyback and buffer-object scratch reuse, ~200 fixes, the spatial audio fallback; the project is now called
    LarpCity, repository larpcity/larp). Conflicts: AGENTS.md (upstream's into docs/larp-AGENTS.md), README.md
    (our header over their new title), run.rs (their spatial_audio_init beside our audio_device::install; the
    fallback only runs when the title's spatial init fails and starts from the device the title got). Windows
    clippy clean. Darner, GIMZZY (still 4.0.0) and the rest: nothing new to port.
  - **Bug (ours, since the launcher): our larp.exe ran from target\release with none of the runtime's files
    beside it**: "no D3D12\D3D12Core.dll beside larp.exe" (Windows' own D3D12: no ID3D12Device15, buffer views by
    element, `device15=false`) and "SDL3.dll not loaded" (no DualSense/DualShock through SDL). The launcher now
    copies the runtime's bin\D3D12\ contents and its top-level DLLs beside target\release\larp.exe before
    each start.
  - Launcher default game detail: the game's own.
  - GIMZZY defaults read and left: PATCH_WAITS (console instructions the 5600X has), ONE_MAKER/COPY_SLABS
    (100-420 ms hitches, gone here). SEND_AS_PREPARED (lists sent per prepared group) is a candidate of its own.

- Batch 15 run (bc103af, 65 min, "did not feel as good, definitely a regression"): Agility loaded (device15=true);
  SDL3 still not found (the v1.2.2 runtime's bin\ has none at its top). The merge's translator change re-translated
  every shader (translating_s 3,393) and 19,066 pipelines were compiled anew: menu ready at 19:56, the world at
  20:19, the window closed at 20:21: ~2 min of play right after a full rebuild, 18 samples at 6-9k draws (51 ms
  against 44 on a75a767), median draws 7,421 against 4,921. Not separable from a cold start. Launcher row "D3D12
  runtime" (LARP_AGILITY=0 for Windows' own) so the user can A/B it.

- Run on d8430d5 (warm, Agility on, 7 min; user: read the ZIPs, no more feel reports): 34/45/52 ms at
  2-4k/4-6k/6-9k against a75a767's 34/38/44; preparing at 6-9k 15.1 ms against 10.5, card 80 % busy against 90: a
  larp-side regression of ~15-18 % from the merge (447b9cb) or the Agility runtime (byte-offset views). Launcher
  default back to Windows' own runtime (setting renamed Agility2 so the saved '1' is not kept) to isolate it.

- Run on 124900e (Agility off: device15=false, 7 min): preparing 15.8 ms at 6-9k, so not the runtime. Normalised
  (linear fit over draws): frame at 7k draws 50.5/51.4 (long pre-merge runs sq15/sq16), 44.0 (a75a767, 6 min),
  52.6 (post-merge, Agility on), 53.5 (post-merge, off); preparing per 1,000 draws 1.36-1.84 pre-merge, 1.99-2.07
  post. Agility makes no difference; the merge costs ~3-5 % against the long pre-merge runs, inside the spread
  between routes; the 6-minute a75a767 run was a lighter route, not a better build. 58a733cb's LOD hold acts only on
  the old `lod_scale` key (`o.def.key == "lod_scale"`; the file key is now object_detail_distance), never here.
  Agility back as the default (setting Agility3): it is larp's intended runtime and avoids the >4 GiB view refusal.

- Batch 16: `LARP_AB_JOIN_WAKE=<s>` (joinwake.rs `ab`; launcher row "In-run A/B test"): the join wake mode
  alternates between the one asked and report every <s> seconds in one session, each switch in a `join wake A/B:`
  line; the scratchpad's tools/ab.py splits the frame lines by phase (first line after a switch left out, only
  lines with nothing compiling) and compares by draw band and per-1k-draws fit.

- Join wake A/B (320bc07, 80 min, ~800 frame lines in play, one route): on 43.3/48.1 ms at 5k/7k draws, report-only
  43.3/47.9: **no effect on frame time**. It works (4,923 workers woken per 30 s; the main thread's joins mean
  2.10 -> 1.55 ms), but joins here average ~2 ms, not GIMZZY's 20-40 ms. Kept on (harmless). The earlier "8-17 %"
  from a75a767 was route spread, which this harness rules out.
- Batch 17: `LARP_AB_RECORD_SIDE=<s>` (recordside.rs `ab`, with LARP_RECORD_SIDE=priority): the render and recording
  threads flip between highest and the title's own last ask (kept per thread in `Known::asked`) every <s> seconds,
  each flip applied to every known thread and logged (`record side A/B:`). Launcher row "In-run A/B test" now
  recording priority or join wake (setting AbTest). tools/ab.py reads both kinds of switch line.

- Batch 18: GIMZZY's `LARP_SEND_AS_PREPARED=report|1` (`crates/larp-gpu/src/host/sendprep.rs`, from its source
  above, 723 lines; header keeps its "Modifications Copyright (C) 2026 GIMZZY" notice): the lists of one title call
  that run at once (`queue.rs` `submit_cut`) are cut at title-list boundaries into groups (`_PARTS`, 2-8, default 3,
  aimed at a quarter/quarter/half by weight) and each group goes through `Host::execute_late` as a submission of its
  own, so every "ahead of the submission" step (refresh batch flush, snapshots, card copies, small and fed-heap
  copies, tile mappings, the copy-queue wait) stays ahead of that group's lists. A cut is made only where nothing
  later has a `Run` step, a title buffer copy over what earlier lists read, or a CPU read (refresh of another copy,
  fill, host read, copy) of what earlier lists' shaders, read-backs or card copies write; no list named twice.
  Hooks at the same places as GIMZZY's in larpcity's `Host::submit`: `begin` on entry, `blocked` at each flight
  wait or settle (late_blocked, recheck_plan, stale_under_flights, fill wait, card_results_low), `prepared` after
  each list's `run_deferred` (skipped untouched lists included), `sent` once the closed ranges are gathered (takes
  `back`/`closed` instead of gathering them again); `title_signal` in `queue.rs` `signal`. Must-be-zero counters in
  the 5 s `send as prepared` line: order_violations, fence_before_last_group, sent_with_unsent_dependency. No
  at-exit summary (our `stall` has no `on_exit`). `LARP_AB_SEND_AS_PREPARED=<s>` (10-600, with `=1`): live and the
  old path (calls sent whole, no planning: `execute` returns false) alternate every <s> s, each flip
  `send as prepared A/B: ... on=true|false`; a flip takes effect at the next call (a call being split keeps its
  plan). Unset: one `OnceLock` read per hook, behaviour unchanged. Launcher "In-run A/B test" gains "Send lists as
  prepared" (`sendprep`: sets both, ours only). Windows clippy clean (`-p larp-gpu --tests`, scratch copy as
  batch 14). Not run on Windows yet. The A/B analysis script (tools/ab.py) lived in an earlier session's
  scratchpad and is gone; it read frame lines and the `on=` field of `... A/B:` lines.

- Batch 18 (another session, 23dc955 on rtx3080-baseline): GIMZZY's SEND_AS_PREPARED ported with its A/B; Windows
  clippy clean here. Batch 19 (launcher): the due A/B runs both recording priority (60 s) and send as prepared
  (90 s) in one session (setting AbTest3, default record+sendprep); tools/ab.py now takes several switches at once
  (each frame line tagged with every switch's half; per switch, its halves side by side).

- Record+sendprep A/B (6228a74, 21 min, 181 frame lines in play): **recording priority raised: 39.9/44.1 ms at
  5k/7k draws, card 80 %, against the title's own 46.0/50.3, card 68 %: ~13 % faster**, in every draw band (35.5
  vs 40.3, 39.4 vs 44.8, 45.3 vs 50.9). Send as prepared: 43.0/47.9 against 43.1/47.1, none: stays off.
- Batch 20: `LARP_RECORD_SIDE_LEVEL=highest|time_critical` (recordside.rs `LEVEL`; default highest) and
  `LARP_AB_RECORD_SIDE_VS=<level>` (the A/B's halves are that level and the usual one). Launcher due test:
  highest vs time critical (setting AbTest4, default recordlevel).

- Highest vs time critical A/B (30e7687, 30 min, ~150 frame lines each): 38.1/41.9 against 38.1/41.7 ms at 5k/7k:
  none; the level stays highest. Fastest session so far overall (33 ms at 2-4k draws).
- Batch 21: `LARP_RECORD_SIDE_CORES=<n>` (1-3; recordside.rs `cores`, the host's core map from placement's
  `classed_cores`, now pub(crate)): render, recording and submit threads on the last n physical cores, the title's
  other threads on the rest; `LARP_AB_RECORD_SIDE_CORES=<s>` flips it (`record cores A/B:`). Launcher due test:
  2 cores, 60 s (setting AbTest5, default recordcores).

- 2026-12-09, user: "I'm going to finish the game by the time you're done doing this just for 2 FPS." Measured gains
  so far on this PC: ~13 % from batches 1-2 (striped table locks, unlocked heap-feed copies), ~13 % from recording
  priority (A/B), hitches mostly gone (warm-up at the menu); best sessions ~33 ms at 2-4k draws, ~42 ms at 7k. The
  title's own simulation fills the 6 cores (8-9 of 12 logical processors by cycles), so further layer-side work is
  worth single-digit percents per change. In-run A/B then opt-in (setting AbTest6, default off; AbTest7 since batch 22); the record-cores
  test (batch 21) stays available, unmeasured. Recommended to the user: FSR 2x frame generation for smoothness, a
  5700X3D/5800X3D for real frames.

- Repos 2026-12-09: larp merged to 038c34e (3 commits: NVIDIA black and flickering objects from stale user data
  in mesh-shader pipelines #2811, descriptor stage sweep outside the submit lock #3986, aircraft throttle keys);
  clean, Windows clippy clean. Darner v2026.12.08.01 (distant RT shadow passes left out by default for striping,
  ReBAR upload heaps, in-place RT) and SandBar (arena page placement) are their own bases: nothing to port.
  GIMZZY still 4.0.0; XSEmu, NVIctory, mandy, foxhound, Leila: nothing.

- 2026-12-09: FSR 2x frame generation run (608381c, 40 min): ghosting; base 20.8 fps at ~7,900 draws, card 81 %.
  User: no frame generation; the goal is 25+ real fps. Launcher frame generation off by default (setting
  FrameGen2). Remaining levers named to the user: DLSS Balanced (the card is 80-85 % busy in heavy scenes now),
  the unmeasured record-cores change (batch 21), a CPU with more cores.

- 2026-12-09 run (f9f10c4, DLSS Balanced, the user changing F10 settings live): **the title's own frame cap is 30**:
  the previous session (30e7687) had 117 of 330 frame lines at exactly 30 fps and none above, so every light area
  ran capped; the launcher's "game's own" frame rate kept it. Default now 60 (setting FrameRate2), as larp's own
  launch.ps1 and GIMZZY's. 38 transient `larp_gpu::regions` ERRORs (GPU-owned buffer read through title memory)
  within ~90 s after settings that apply at the title's frame reset (shadow, subsurface quality); none after.

- Fork search 2026-12-09 (GitHub search; dozens of new forks): most useful **port-gellhorn** (luannzin, larp
  1.2.3-amd.2 dfb8574 + one 98-file patch, on a 2016 14-core Xeon: city 19.5 -> 25.5 fps from "ported CPU cuts, the
  upload dedup and the held world detail"; presets/larp-rx7600.txt gives each switch with its reason). The core of
  it is **larpcity/larp PR #424** (kirksw, 592fe49, one commit: LARP_OPT_ASYNC_COPY, FAST_BIND, FAST_STAND,
  FAST_VIEWS, ASYNC_RESET, TEX_POOL; submission preparation 7.1-10.3 -> 1.8-2.2 ms on an i7-12700K), never merged
  upstream; ours prepares 8-15 ms a frame. A trial cherry-pick onto larp-base conflicts in 12 files, 46 hunks
  (~1,300 lines: draw.rs, host.rs, shadow.rs, perf_flags.rs, descriptor*, fence, heapfeed, make, queue, staging):
  queued as a task for a dedicated session, with an in-run A/B. port-gellhorn's other cuts are Intel-only (SSE4a,
  clzero, mwaitx traps; the 5600X has them) or already here (LOD hold upstream, wait spin).
  Also seen: DelusionFix (DelusionalWizard, 298*, low-VRAM and bug fixes), VIctory-LowEnd (i7-4770),
  m0-mod-menu ("auto-tuning DX12"), larp-amd forks, LeoTux (Linux), larp-weather-fix.
- **The title's frame cap**: see above; the launcher's default is now 60.

- **Batch 22: larpcity/larp PR #424 ported** (592fe49, kirksw, GPL-3.0-or-later; cherry-picked onto 3dbf8f2 and
  resolved onto upstream's newer code where both changed it). Seven opt-in switches in `perf_flags.rs`, all off
  unless set (`1`/`on`/`true`): `LARP_OPT_ASYNC_COPY`, `FAST_BIND`, `FAST_STAND`, `FAST_VIEWS`, `ASYNC_RESET`,
  `TEX_POOL`, and `ASYNC_WORLD_PSOS` (not in the A/B: pop-in for fewer hitches). They read one `AtomicU8`
  (`PR424`), not a `OnceLock`. `LARP_AB_OPT_424=<s>` (10-600) flips the six together every <s> s, starting on,
  each flip logged `pr424 A/B: ... on=true|false`; the flip bumps `PR424_GEN` before it stores the bits (Release),
  and `draw::State::sample_modes` loads the bits, an Acquire fence, then the generation, dropping its kept fast-path
  state on a change. A `draw::State` operation samples the switches once (`Mode`, pinned through an indirect
  execution's bind). Turning FAST_BIND off lets go of every heap's cached spans at once (`draw::fast_bind_off`).
  - Fixed at start (the A/B leaves them as without the switches in both halves): TEX_POOL's 256 stripes of
    `HostHeap::made` (`stripes::LOW_256`; a held slot's stripe must not move) and ASYNC_RESET's lander left
    unplaced (`frame_thread` is called once per thread).
  - Off path kept as before (gated where the PR changed code unconditionally): `small_and_heap_send`'s sync branch
    retires with upstream's `retire_release` (window and token scheme); `retire_release_at(submission)` is only the
    `larp-copy` worker's (counts `RETIRED_QUEUED`, rechecks `FINISHED` under the lock); `signal_copies` drains the
    worker (one atomic load when idle) and reserves with `fetch_add`; the reaper is below normal unless TEX_POOL
    (checked per job); `heap_buffers` without FAST_BIND is upstream's once-a-frame pass on the list that runs it,
    with the WHOLE throttle; the draw memo is 64 slots (256 with FAST_STAND); table records are read in place
    (the PR's whole-record and striped read only with FAST_STAND); root UAV slots are revalidated against
    `stage::seq` only with FAST_BIND; `raw_at` reports a refusal only with FAST_VIEWS; the heap-span scan at submit
    is skipped until a list has kept spans; queue latches and the lock-free waiting count only with ASYNC_RESET;
    `loose_unlocked` only with TEX_POOL; heap-feed coalescing and unrounded pieces only with ASYNC_COPY.
  - ASYNC_COPY needs `LARP_OPT_COPY_BATCH` (on by default): the worker is on the batched path only.
  - Kept ours: striped global-table locks, heap-feed bytes outside the lock, the pipeline warm-up, send-as-prepared.
    Upstream's `copy_stream`, `HEAP_PICKS` forgetting at the title heap's drop (now by the heap's number, as the
    PR keys it), the descriptor copy memo and `bind_root_if_changed` kept, the PR's changes put on top.
  - Launcher: "In-run A/B test" gains "larp PR #424 speed-ups on/off every 60 s" (`pr424`, ours only); setting
    renamed AbTest6 -> AbTest7, default `pr424` (the user asked for it as the due test).
  - Checked: Windows clippy clean in the changed code (`-p larp-gpu --tests` and `-p larp`, scratch copy:
    mimalloc -> system allocator, larp-gpu's D3D12MA and apps/larp's dxc step stubbed, `CARGO_FEATURE_PURE=1`);
    the warnings left in the changed files were there before. Tests not run (Windows-only crates do not build for
    Linux); not run on Windows yet; the launcher not parsed by PowerShell here.

- Batch 22 (another session): larp PR #424 ported (3f4e24f, 09e2a3d); ours kept intact (warm-up, heap feed,
  send-as-prepared hooks, striped locks, recording priority); Windows clippy clean incl. larp-gpu tests.
  **PR #424 A/B** (30 min, Balanced, ~145 lines each): preparing **8.2 -> 4.4 ms** a frame, card **80 -> 96 %**
  busy; frame time 38.0/43.7 against 38.7/44.4 ms at 5k/7k: the card is now the limit. No new warnings.
- Batch 23 (launcher): PR #424's six switches on by default (setting PR424); A/B off (AbTest8). Upscaler quality
  back to Quality by default (Quality2). One-time reset (SettingsReset1) of every [picture]/[untested] value of
  larp's settings.ini to `default` (the user's 17 F10 changes; the user asked for the earlier look back);
  [layer] and controls kept; the frame cap stays 60 through LARP_FRAME_RATE.

- Batch 24 (launcher, user: "F10 doesn't let me adjust upscaler quality"): a LARP_* variable wins over the F10 menu
  and locks its row ("environment"). Upscaler, upscaler_mode (by name: native, quality, balanced, performance, ultra
  performance), frame_rate, frame_generation, frame_generator and reflex now go into [picture] of settings.ini
  (`Set-Picture`), each only when the launcher's choice changed since it last wrote it (setting PictureWritten), so
  an F10 change stays until the launcher's own choice changes. Not passed as variables any more.

- 2026-12-09, user: "so you're just done? giving up?" The card is the limit now (96 % busy at 1280x720 inside):
  the frontier moved to the card's work. Batch 25: `LARP_RT_FAST_TRACE=1|all` (rt.rs `fast_trace`, from GIMZZY's
  renderfast.rs): top levels and never-updated bottom levels built PREFER_FAST_TRACE in place of PREFER_FAST_BUILD
  (same geometry); fixed per session (a prebuild and its build must agree, so no in-run A/B). Launcher: larp's
  per-pass card timing on by default (`LARP_CARD_TIMES=1`, cardzones.rs, sums with the frame line) to rank the
  card's work; row "Ray-tracing structures" (setting RtFastTrace, default off for the baseline session).

- Card times, two sessions (54474df; fast trace on 25 min "felt the best so far", off 64 min): graphics queue
  ~27-28 ms of work-and-wait a frame in play; **~11.5-11.7 ms a frame stood behind waits for the copy queue** (~8.8
  waits a frame, ~1.4 ms each) while the copy queue carried ~0.13 MB a frame in one list: the cost is the queues'
  hand-over, not the copies. Draws ~5.5-5.9 ms and compute ~3.2-3.5 ms among the listed heaviest. Fast trace:
  38.2/43.9 against 38.9/45.0 ms at 5k/7k (~2 %), on by default now (RtFastTrace2).
- Batch 26: `LARP_COPY_ON_GRAPHICS=1` (host.rs `copy_on_graphics`): the copies ahead of a submission are recorded
  into direct lists (own pool COPY_LISTS_DIRECT) and executed on the graphics queue ahead of its lists; the copy
  fence is signalled there; `behind_copies` puts no wait on the graphics queue (same queue, in order), the compute
  queue still waits for the fence; the `larp-copy` worker and the copy queue's tile wait are passed over. Fixed per
  session (no fence signalled from two queues). Launcher row "Uploads to the card", default on.

- Batch 26 played (a26f6da, 43 min): **worse**, 44.0/49.0 ms at 5k/7k against 38.0-38.8/44.1-45.0; preparing
  4.5-4.9 â†’ 11.0 ms, "a submission not yet sent" 1.4-1.7 â†’ 13.9 ms, ExecuteCommandLists 8.9 ms a frame inside: the
  copies were recorded on the submitting thread (the `larp-copy` worker passed over). And the copy queue in play
  carries **~27 MB a frame of the fed heap in ~5750 copies (~111 blocks), +11 MB buffer objects, +5 MB taken
  buffers** in ~8.6 lists: the 0.13 MB a frame read before was the menu's. The copy engine does real work alongside;
  the graphics queue's waits for it are for that work. Off by default (CopyOnGraphics2 '0').

- Batch 27: `LARP_FED_DIRECT=1` (heapfeed.rs `direct_on`): the fed heap's card buffer is placed in a
  `D3D12_HEAP_TYPE_GPU_UPLOAD` heap (`Host::uav_buffer_in_heap_as`, mapped=true; this PC logs "card memory the CPU
  maps supported=true way=GPU_UPLOAD") and mapped once; every announcement's bytes are taken from title memory
  straight into it (a SeqCst fence after each take empties write-combining), so the ~27 MB/5750 copies a frame
  never touch upload memory or the copy queue, and no queue waits for them. Big takes still run unlocked and a
  submission settles them. Same ordering as before (the copy queue never waited for the card's earlier work; the
  console's card sees CPU writes as made). Falls back to the copy queue if the heap cannot be made or mapped.
  Launcher row "Game data to the card", default on.

- Batch 27 played (e77aec9, 54 min, clean exit): 39.3/44.9 ms at 5k/7k against 38.8/45.0: **no frame change**.
  The card's side moved: "behind a wait for the copy queue" 11.4 â†’ 7.4 ms a frame (the rest is buffer objects ~24
  MB and taken buffers ~5 MB still by copy), the card 97 â†’ 86 % busy, and "a submission not yet sent" 1.6 â†’ 7.5
  ms: the card now waits for the CPU. Preparing 4.5 â†’ 5.4 ms; the title's threads 8.8 â†’ 9.5 cores of 12 (the
  direct takes write over the bus on the announcing threads). The frame is the CPU's: ExecuteCommandLists 9.2 ms a
  frame in the layer on the submitting thread. Kept on (the card has room now).
- Batch 28 (measurement): `the submit path's time by place` (submitzones.rs `line`, LARP_CARD_TIMES, no profiler):
  each place and stage of `Host::submit` and the title's queue calls, its own time in ms a frame, all threads, and
  the layer's host calls in it.

- Batch 27 again (e77aec9, 68 min, batch 28 not pulled): 38.1/45.2 ms at 5k/7k, card 83 % busy, "not yet sent"
  8.7 ms. **Every run since batch 24 rendered at 960x544** (DLSS perf_quality=0, `upscaler`/`upscaler_mode` at
  default in settings.ini): the one-time reset (SettingsReset1) put them back after Set-Picture wrote them, and
  PictureWritten said they were written. Set-Picture now also writes a key the file holds at default or not at
  all; a value F10 set stays until the launcher's own changes. The launcher's "Quality" now takes (1280x720 at
  1080p, ~1.8x the pixels: the card, 83 % busy, may become the limit again).
- Launcher window: three columns of titled sections (Picture, Sound and controls | Game (processor), Graphics
  driver | Graphics card, Testing), the buttons and status under them.

- Repos checked 2026-12-09 (user: "check the repos"): **larp merged to 6e83378** (79 commits after 038c34e; their
  v1.3.0 into main). For us: `25234f61` the title's fence spin at +0x4FB0AD0 waits with WaitOnAddress after a short
  spin (on by default, `LARP_OPT_FENCE_WAIT=0` off; our logs had the title's `Sleep(0)` at +0x4fb0c27 15.5 a frame
  there), `1243a7b0` pipeline workers stop compiling a new shader twice, shader optimizer passes (`3cc15173` CFG
  simplification, `c63f5980`), DStorage priority kept, `adeaab51`/`fe21e45c` (a crash: a table list built from a
  list before short of records, words or places; issue 3844), `fab4a9d7`. Conflicts: draw.rs kept ours (PR #424's
  span cache) with the three fixes applied by hand, and from `549b0dfc` only its lock-free once-a-frame whole
  refresh (`Shadow::whole_due` in place of the WHOLE mutex, held over every recording thread's refreshes); fence.rs
  imports. Windows clippy clean. GIMZZY: no release after 4.0.0. Darner (rebar branch, a3665a6, 12-09): "ReBAR
  stage 3" `DARNER_REBAR_POOLS`, the title's write-combined heap made a GPU_UPLOAD heap at its address, buffers in
  it placed there, no copies at all (off by default there; a large port: xmem steering, pool registry).

- Merge run (42c6743, 140 min, clean exit): **DLSS now Quality, 1280x720** (perf_quality=2; the launcher fix took)
  at 39.0/44.3 ms at 5k/7k, against 38.1-39.3/44.9-45.2 at 960x544: the card's room took the 1.8x pixels (90 %
  busy, its queue 30.8 ms a frame, "not yet sent" 5.2). Title fence wait: ~140k wakes, 89k timeouts (its own
  bounded waits), no fallbacks; title threads 8.7 cores (9.5 before). Submit path by place (ms a frame, all
  threads, 4544 lines): `land: lists reset` 10.3 (the larp-land thread, off the submitting path; host calls 7.2 in
  all), **texture_send 3.8**, execute 1.4, present 1.35, the title's ECL 0.9, preludes 0.9, plan 0.7, make_waiting
  0.65, steps 0.55, small_send 0.35: ~10.6 ms on the submitting thread.
- Batch 29 (measurement): texture_send split in the same line: mip handles, the drain, due slots made, lingered
  slots nulled.

- Batch 29 run (60ddc38, 90 min): 38.6/44.0 ms at 5k/7k, card 90 % busy. texture_send's parts: mip handles 1.9 ms a
  frame, the drain 0.55, due/linger small; "submit: texture_send" itself 1.6 (the stage runs on past texture_send:
  barriers::submitted and the lists' open uses). The card: 4.9 ms a frame behind waits for the copy queue, 5.6
  "not yet sent", 2.35 after "uploads into texture objects", DLSS 1.8.
- Batch 30: `LARP_OBJECTS_DIRECT=1` (shadow.rs `objects_direct`): buffer objects' copies made with
  `card_mapped_buffer_as` (GPU_UPLOAD) and every upload (first use, a write lock's close) read from title memory
  straight into the copy under OWNED_SENDS (later bytes win as before), a SeqCst fence after; nothing queued, no
  upload memory (`first_sends` cuts none for such a copy). Counts on the submit-path line. Launcher: setting
  FedDirect2 '1' (heap and objects), 'heap', '0'. Game window caption: "SqueeGTA IV" alone, set once (the user's
  ask; was " | LarpCity <build> <fps> fps ..." after the title's caption).

- Batch 30 played (1a8d8ea, 67 min, clean): **slower**, 42.0/47.2 ms at 5k/7k against 38.6/44.0. The copy queue
  lost its ~24 MB a frame of buffer objects (2.2 TB written direct over the run), and the card's wait behind it
  stayed 5.1 ms a frame (4.9 before), with ~6 MB a frame left (taken buffers 4.6, pieces ~1) in ~4.7 lists: **the
  cost is the queues' hand-over (~1 ms each), not the bytes**. Title threads 9.6 â†’ 10.3 cores, "not yet sent" 5.6 â†’
  8.9 ms: the direct writes over the bus cost the CPU. Objects direct off by default.
- Batch 31 (launcher only): `LARP_COPY_ON_GRAPHICS=1` on again with the fed heap direct: batch 26 lost because the
  ~5800 heap copies a frame were recorded on the submitting thread; ~70 copies a frame are left now. Settings
  FedDirect3 'heap', CopyOnGraphics3 '1'.

- larp merged to e080d50 (23 commits after 6e83378: fixes; `3fe1d518` retired staged descriptors cleared before
  their slots go back, `15e1720e` pipeline cache writes synced, `caa414f8` a blank start variable leaves the F10
  menu its choice). No conflicts; Windows clippy clean. Darner 12-09 evening: menus, download offers, a compile
  memory guard, "ray tracing off" stand-ins; nothing for speed.
- Launcher: the FPS counter ("FPS counter" row) goes into `data\7952987A\menu_style.ini` `perf_overlay`
  (0/mini/1), not LARP_PERF_OVERLAY, so the in-game menu's row is not locked; F9 in play cycles it, F10 > HUD >
  Panels too.

- Batch 31 played (3eae737, 159 min, clean): **37.3/42.8 ms at 5k/7k** (best yet; 38.6/44.0 before), DLSS
  quality. The card's wait behind the copy queue **gone** (4.9 â†’ 0; "sent and not begun" 5.2 â†’ 2.0); its idle now
  "a submission not yet sent" 8.2 ms a frame: the card waits for the CPU. Title threads 8.9 cores. Submitting
  thread: mip handles 1.6, texture_send 1.4, small_send 1.3 (the copies recorded there now), execute 1.2, present
  0.9; larp-land 8.3 on its own thread.

- Batch 32: with `LARP_COPY_ON_GRAPHICS` the `larp-copy` worker records and sends the copies again (on the graphics
  queue; its tile wait passed over, the copy fence signalled there); `behind_copies` drains the worker before any
  list goes to the graphics queue, so the copies stay ahead. Batch 31 had them recorded on the submitting thread
  (small_send 0.35 â†’ 1.3 ms a frame). mips_send split in the submit-path line: kept textures trimmed, copies
  recorded and sent, slots made again.

- Run 12-09 21:54 (3eae737 again: batch 32 not pulled; started from the desktop shortcut, which pulls nothing):
  39.6/45.4 ms at 5k/7k against the same build's 37.3/42.8, title threads 9.9 against 8.9 cores: **run to run the
  same build differs ~6 %** (where one plays). Judge single changes by the card's and the submitting thread's
  own numbers, not the frame fit alone.
- Launcher: Play runs `git pull --ff-only origin rtx3080-baseline` first (git present, not a detached head; a
  failure plays what is here), so the shortcut plays the latest.

- Batch 32 played (b7a2845, 35 min): 38.1/43.4 ms at 5k/7k (within run-to-run of 37.3-39.6). small_send 1.30 â†’
  0.59 ms and preparing 5.7 â†’ 4.6, but "submit: execute and signal" 1.2 â†’ **11.6 ms a frame**: the drain of
  `larp-copy` in `behind_copies` waited for a normal-priority thread on a full processor. mip handles: copies
  recorded and sent 1.26, trim 0.11, slots small.
- Batch 33: `larp-copy` at THREAD_PRIORITY_TIME_CRITICAL with the copies on the graphics queue (short bursts).

- Batch 33 played (3908eb8, 3 h): 42.9/48.7 ms at 5k/7k, title threads 10.1 cores; "execute and signal" 2.7 ms
  (the drain), and every stage of the submitting thread ~1.5-2x batch 32's (mip copies 2.36, the drain 0.79): a
  heavier place, or the time-critical worker taking the submitting thread's processor. Batches 32-33 showed no
  gain over 31 (37.3): the copies with `copy_on_graphics` are recorded on the submitting thread again, as in 31.
- First person: F7 already switches it, menu open or not (`settings::menu` FIRST_PERSON); F8 is the vehicle
  camera's auto-center cycle (mouse.rs), so no second key.

- Batch 34 played (42387be, 2.5 h): 42.2/51.0 ms at 5k/7k, the same path as batch 31's 37.3; same settings, other
  processes 0.5 cores, title 8.9 cores: run-to-run (route) spread ~5 ms. Small changes cannot be judged by a run.
- **larp merged to cc87ef8** (454 commits after e080d50; 80 GitHub PRs brought over). Conflicts: draw.rs and
  heapfeed.rs ours (PR #424's forms of upstream's #2776 scratch-packed lists, #4219 clean-state skip, #5664 heap
  pass; fed heap direct past #936); `State::mark_used`/`clear_for_recycle` added for upstream's list.rs;
  allocators.rs upstream's (#5573 thread-affine allocators, replacing PR #424's background reset); host.rs takes
  `with_queue` (#5673) and the batched mip slots (#5399), our scratch; PR #424's pooled upload buffers retired
  one by one (`retire_each_upload_buffer`). Windows clippy clean.
- **Batch 35: Darner's thin recording** (`LARP_THIN=1`, Darner 036700d, 91010fb, 2d78381, 83c3afb, 5015491 on
  its port of upstream cc87ef8; renamed): the title's list calls only write their arguments down;
  `larp-list-N` threads (half the logical processors, 2-8; `LARP_THIN_THREADS`) translate them through the list
  methods onto lists of ours; `queue.rs` execute waits for a submission's recordings (`thin::submitted`) and sends
  ours in their places; DLSS (Darner's dispatch without its stretch fallback), FSR and host ray tracing record
  through `list::external`; the heap pass's refreshes ordered (`heap_order`) in the non-fast-bind pass (with
  `opt_fast_bind` each list carries its own). Ours: translation threads at THREAD_PRIORITY_HIGHEST
  (`LARP_THIN_PRIORITY=normal` as Darner). Launcher row "Draw recording", default thin.

- Launcher: "Update + reload" button: settings saved, `git pull --ff-only origin rtx3080-baseline`, the launcher
  opened again from the updated script and this window closed (the game not started).

- Launcher window rebuilt (user: tabs like the in-game menu, its settings before the start, compact, "SqueeGTA
  IV"): tabs Play (the launcher's picture, sound, input, FPS counter rows; the in-game keys), Picture and Quality
  (every enumerable option of the game's settings.ini [picture]/[untested], read from its comments at opening:
  title, description as a tooltip, "Values:"; ranges expanded; the launcher-managed picture keys left out), Controls
  (larp's menu rows for mouse, camera, controller from `scripts/launcher-menu.json`, made from extra.rs STARTS and
  locales/en.json; key bindings written to data\7952987A\controls.ini, begun from docs/controls.example.ini,
  passed as LARP_CONTROLS_INI), HUD (panel rows, menu_style.ini; a default value's line removed as larp does),
  Performance (Squeegeeta's switches, memory budgets, [layer]) and Testing. Changed rows written at Save and Play
  (`Save-GameFiles`). Two-column sections, Segoe UI, tooltips; buttons and status under the tabs.

- Batch 35 played (210d7cd, thin on, 34 min): "textures were flickering in and out and it seemed overall laggier
  with input". 41.6/57.9 ms at 5k/7k (10 samples), card 76 % busy, "not yet sent" 15.9 ms. Thin line in play:
  ~24k calls a frame translated in 93 ms of all threads (65.7 ms on a processor), 203 lists, the submitting thread
  waited 5.2 ms a frame and translated ~9 lists itself. New: 8+ `rt` refusals "an update with no structure, a full
  build" (host size > the title's range; none in any run before): order of ray-tracing builds disturbed. **Thin off
  by default** (ThinRecording2 '0'); the code stays (LARP_THIN).

- Tree flicker (12-11, thin off, user: "after it updated shaders"): upstream eba0bf25 (in the cc87ef8 merge) has
  translated pure-table shaders decode raw-view shifts from `t252` bits 28..29 (no `t253`), packed there by
  upstream's draw.rs; our draw.rs (PR #424) was kept and does not pack them, so those shaders read wrong shifts.
  **crates/larp-shader restored to 42387be** (the last run with no flicker; reads `t253`). larp-gpu keeps the merge
  (`HostHeap::shift_of` unused; shader_replace's t253 guard harmless). Before taking upstream's translator again,
  port the t252 shift packing into our draw.rs.

- Run 12-10 17:37 (9c0f8cd, shader translator back to 42387be, thin off, 78 min, no note): 42.4/47.4 ms at
  5k/7k (42387be: 42.2/51.0), title 8.7 cores, card idle "not yet sent" 15.5 ms. `land: lists reset` 12.8 ms a
  frame (10.8 before the merge's thread-affine allocators). Thin not retried: it lost on its own numbers (5 ms
  submit waits, 57.9 ms at 7k, the rt order refusals, none without it).
- Batch 36: `larp-land` at THREAD_PRIORITY_BELOW_NORMAL (`LARP_LAND_PRIORITY=normal` as before): nothing waits for
  it. `list::recycle` split in the submit-path line: draw states cleared, host lists given back (their allocators'
  resets), upload memory let go.

- Batch 36 run (99a186d): 42.2/48.0 ms at 5k/7k, title 10.1 cores. Land parts (wall time, now below normal):
  host lists given back 8.3 ms a frame, draw states cleared 5.7, the rest ~2.
- **CPU profile** (99a186d, 16 min, time-critical sampler, larp.pdb): the title's 59 threads running 25 % of their
  samples; of running time **title code 60 %, larp 26 %, driver 9 %** (nearly all under larp), VCRUNTIME 3 %.
  larp inclusive of running: `State::bind` 14.2 %, `execute_indirect` 10.6, `stage_lists` 7.9, `prepare_with` 6.8,
  `dispatch` 4.6, **audio `XApuEnqueueCommand` â†’ Opus decode 4.2**, `list_entry_read` 3.3, the submit path ~2.5,
  `heapfeed::written` 2.1, `larp_read_in_place_at` 2.1. Asleep on contended locks: **`HEAP_PICKS` in
  `heap_buffers` (bind) 1.9 % of all title samples** (each frame's binds behind the one thread sweeping ~80k views:
  upstream #5664's stall, in our draw.rs), the FEED lock in `heapfeed::written` 1.1 % (direct takes of small
  ranges under the lock), `global_table_lock` 0.15 %.
- Batch 37: `heap_buffers` try-locks HEAP_PICKS; while the frame's pass runs elsewhere a list takes the last
  completed pass's spans (`HeapPass::latest`, a frame late; counted on the submit-path line;
  `LARP_HEAP_PASS_WAIT=1` as before). heapfeed: with the fed heap direct every range is taken unlocked.

- Batch 37 played (e1c1d7a, 24 min, no note): **40.8/47.7 ms at 5k/7k** (42.2-42.4 before), card idle "not yet
  sent" 11.0 ms (13.4-14.4), median frame 41.9 (44.7-45.3); ~9.8 binds a frame took the last heap pass.
- Batch 38: audio (`apu.rs`): commands checked at `XApuEnqueueCommand` (stream, queue full, kind) under a lock of
  their own (`Meta`), then run on a `larp-apu` thread per connection (above normal) in order; the result queued
  and the event set when done (`PENDING_RESULTS` till then). `LARP_APU_ASYNC=0` runs them at the call; the tests
  run them at the call. Disconnect joins the thread first.

- Batch 38 played (ff8c961, 25 min, no note): 42.1/48.2 ms at 5k/7k (40.8 the run before: within run-to-run),
  card idle "not yet sent" 10.3 ms (11.0), audio decoded on larp-apu, no complaint.
- Profile, inside `bind` (14.2 % of the title's running time): `stage_lists` 7.9 (spread thin: its own 2.2,
  `list_entry_read`, `readable`, `stage::quick`, `Seen::ready`, `take_entry_of`...), the driver 1.9, its own 1.5,
  `heap_pass` 1.0, `used_pipeline` 0.4, `cardzones::marked` 0.3. Measuring itself: cardzones 0.7 % of the title's
  running time, and ~0.8 ms of the card a frame (timestamp read-backs).
- Batch 39: **card times off by default** (launcher CardTimes2 '0', a Testing row "Graphics card timing"); the
  submit-path line has its own switch `LARP_SUBMIT_TIMES` (the launcher sets it always). Without card times the
  card-zone lines and the copy-queue lines are at debug: fit by the frame-rate lines.

- Batch 39 played (81fcff1, 45 min, card times off): 42.3/46.2 ms at 5k/7k. User: "felt good although there was
  some texture quality loss when my vehicle was going really fast". Log: `pager: 64400 refusals of 9012.8 MB ...
  in the last 60 s (in use 3221.3 MB of a 3977.0 MB budget, the title's own)`, 0 for room in the arena; the card
  ~9.0 GB of a ~10.9 GB budget. One `regions` stale read (shadow.rs `copy`, frame 40209), none in earlier runs.
- Batch 40: `pager::lower_budget` raises the title's pool budget (and its category budgets in ratio) when the
  launch asks for more than the title's (`--stream-budget`), capped at the pager's arena; lowering as before. The
  launcher passes `--stream-budget` from a Play-tab row "Texture streaming", default 5000 MB (Series S's ~3977).

- Batch 40 played (a3729a0, 51 min): pool raised 3977 â†’ 5000 MB (the arena 16384 MB); **no refusal lines at all**;
  **37.6/42.5 ms at 5k/7k** (42.3/46.2): the refused loads' retries had cost the CPU. The card ~8.9 GB in use. User:
  "textures were better but still blurred at really high speeds". The title's own (Series S) values:
  texture_upgrades_a_frame=5, texture_streaming_quality=low.
- Launcher: with Texture streaming set, `texture_upgrades_a_frame = 20` written into [untested] where the file
  holds default (`Set-KeyLines` at Play).

- **larp merged to upstream 2026-12-11 14:33** (134 commits after cc87ef8): `c726e095` subrender zero-lock TLS
  caches (#2697; `subrender::run_phases` was 3 % of the title's running time), `ce8bda10` table-constant fills'
  region checks batched at close, `13d9b4f1` mip lock let go before reading upload memory, `8e8c8aaf` buffer
  objects' uploaded copies placed in card heaps with zeroed tails (#5119), `0427db34` mapped pipeline catalogs,
  `ebd92b72` budgeted pipeline waits, fixes. Kept ours: crates/larp-shader (42387be's translation; three orphan
  by_hash files and tests from later merges sit unused), draw.rs (list.rs's indirect call adapted back to a bool),
  host.rs (with #5119's zero tails in our copy paths). Taken upstream's: fsr.rs (thin's FSR hook dropped; thin
  is off), mips.rs with PR #424's `UploadBuffer`, make.rs with ASYNC_WORLD_PSOS and the warm-up kept.
  Windows clippy clean. Darner since 12-10: thin threads as frame threads, console instruction patches; nothing new
  for draw setup.

- Run 12-11 08:29 (11758e2, upgrades a frame 20; the launcher's update check read every fetch as failed: a
  -PassThru process's ExitCode stays empty unless its handle is taken, fixed in 14782ce): 40.6/47.4 ms, no
  refusals. Run 12-11 10:40 (**14782ce, the 12-11 upstream merge**, 50 min, clean): **36.2/42.0 ms at 5k/7k**,
  prep 6.0 ms, card 86 % busy, no refusals, no new warnings. The card is near being a limit too.

- Batch 41: `LARP_SLEEP_SHORT=1` (waits.rs `short_sleeps`): the title's Sleep(2) is Sleep(1) (+0x43ae2ad 5-7
  a frame and 13-19 ms asleep, +0x1e951bb 8-11 a frame and 11-13 ms, in 12-11 card-time runs: polling loops).
  `LARP_AB_SLEEP_SHORT=<s>` flips it in the run (`sleep short A/B: ... on=`; tools/ab.py knows it). Launcher row
  "Game polling sleeps", default 'ab' for the first run.

- Batch 41 A/B (c5558f8, 55 min, 53 flips): Sleep(1) half 40.2/45.1 ms at 5k/7k (n=266), Sleep(2) half
  39.7/44.9 (n=268): **no gain**; those polls are off the frame's path. Off by default (SleepShort2 '0').
- Launcher (1b164c8): after an update the new script runs in the same process (a started powershell.exe died
  with its parent under Windows Terminal: the shortcut's first opening showed nothing); Add-Type once.

- Batch 42 (user: "steady 25+ frames even through the city"): **the detail governor** (settings.rs `governor`,
  `LARP_DETAIL_GOVERNOR=<target ms>`, `LARP_DETAIL_GOVERNOR_FLOOR`): every 0.5 s the frame time from
  `larp_gpu::frame::current`'s frames (a smoothed mean; under 4 frames in the half second is skipped); over the
  target +1 ms the factor falls 0.03 to the floor, under the target -5 ms it rises 0.02 to 1; `lod_scale_once`
  holds base x factor (base: what `object_detail_distance` asks, else the title's 1.0) while the governor runs. A
  minute's line: average, lowest, now, frame ms. Launcher Play row "Steady frame rate": 25 (38 ms, floor 0.8,
  default), 30 (32 ms, 0.7), off. Web search (12-11): GTA VI PC guides mostly speculative; city load is crowds and
  traffic on the CPU, which the title's settings do not expose; frame generation and upscaling do not help a CPU
  limit.

- Batch 42 played (e7aa2b8, 84 min): the governor drew the distance in and out as meant, but sat at the 0.8 floor
  in the heaviest minutes with frames still 40-49 ms; frame lines at <=0.82 had median 41.6 ms at 5814 draws, at
  >=0.98 35.1 ms at 5202 (confounded: it cuts where it is busy). Over 40 ms: 39 % of the frame lines (z45 50 %,
  z47 26 %, z48 73 %). The distance scale may change the objects' models more than their number.
- Batch 43: the governor in levels: 1 = `small_cull_threshold` 1 -> 2 ("size under which small objects are not
  drawn": the draws themselves), 2 = and distance 0.9, 3 = and the floor; up after 1 s over the target, down
  after 3 s under it by 5 ms. The cull size is given to the title for the run alone (`queue_for_run`: the
  option's queued pick, the manager's next update; the file untouched; not where a variable fixes it). A
  minute's line: the share of time at each level.

- Batch 43 played (314a037, 87 min; user: "it felt smoother and looked the same"): the cull given each time
  (`small_cull_threshold=2` / `=1` lines). Frame lines over 40 ms **17 %** (z47 26, z49 39, z48 73), p90 41.7 ms
  (44.7-52.7), median 36.6, draws median 4705 and p90 6198 (5230-6894 / 7179-9149 before). Minutes mostly at the
  last level: 38.3 ms; mostly at level 0: 33.2.
- Batch 44: levels in tenths of distance down to the floor (1.0, cull; 0.9, 0.8, ..., floor); launcher floor 0.7
  for 25 fps, 0.6 for 30.

- **VODKA** (github.com/skuza-oss/vodka, skuza, GPL-3.0-or-later; larp fork for NVIDIA, 0.6.0 on 12-11; same
  title build b99f876b...): its README claims city 30.4 fps against LarpCity's 25.4 and, for 0.3.0, Fat LTO + PGO
  halving CPU frame prep. Ported (batch 45): **its population hooks** (225e47f: `larp_hle::population`, the five
  density getters `ped_desired_scale` +0x40580, `ped_density` +0x4ed4f00, `ped_scenario_density` +0xe9f40,
  `vehicle_density` +0x513f300, `vehicle_parked_density` +0x4f566a0 detoured to multiply their xmm0 return;
  `apps/larp` `hooks.rs` `population`, called after `lod_scale` in run.rs), with `LARP_CROWD_DENSITY` /
  `LARP_TRAFFIC_DENSITY` at the start (launcher Play rows Crowds and Traffic, 100 % default), and the detail
  governor's last levels crowd and traffic x0.85 and x0.7 (`LARP_DETAIL_GOVERNOR_CROWD_FLOOR`, 1 leaves them).
  Also: release `lto = "fat"` and Windows `target-cpu=x86-64-v3` (.cargo/config.toml), as VODKA's release. Not
  ported: its PGO, frame warp (Reflex 2), launcher (WebView2), thin-recording scheduling.

- Batch 45 played (7096990, 5 min city driving, first run after the full rebuild): population hooked (crowd and
  traffic 1.0, both hooks placed), the governor at its last level (0.7 x 0.70 people) most of the time; frames
  45.8 ms median, **preparing 11.7 ms at 5-7.5k draws against 6.2-7.7 in every run before**. The build change is
  the suspect (fat LTO + x86-64-v3); reverted to thin LTO and the default target (batch 46). Population kept.

## Next steps

2. Batch 38: sound right (music, voices, effects; no stutter or drift), frame against 40.8 at 5k; then
   `bind`/`execute_indirect` (25 % of the title's running time).
2. (was) Batch 35's first run: no crash, the picture right (DLSS, shadows, RT); `list calls translated by threads of
   ours` line (translation ms, thin_wait_ms); then frame against 37.3-42.2 at 5k.
2. The submitting thread (the card waits 8.2 ms a frame for it): mip handles 1.6, small_send 1.3 (record the
   copies on `larp-copy` and only execute them on the graphics queue in order), texture_send 1.4.
2. (was) Batch 30's card times: "behind a wait for the copy queue" from 4.9 ms a frame toward ~1 (taken buffers, pieces
   remain); mip handles (1.9 ms on the submitting thread) next.
2. Darner's ReBAR stage 3 (the title writes the card's memory itself: the ~24 MB a frame of buffer objects and
   the fed heap's 27 MB memcpy gone from the CPU) once batch 28's numbers are in.
2. Batch 28's submit-path line: which stage of the ~9 ms a frame inside the title's ExecuteCommandLists to
   cut, the submitting thread being what the card waits for now.
2. Batch 27's card times: "behind a wait for the copy queue" should fall from ~11.5 ms a frame (buffer objects,
   taken buffers and pieces, ~17 MB, still go by copy); fit against 38-39/44-45 ms at 5k/7k.
2. Time the copy queue itself (timestamps on copy lists, `CopyQueueTimestampQueriesSupported`): its 27 MB/5750
   copies a frame against the graphics queue's ~11.5 ms behind it â€” the engine's time, or the hand-over.

- Batch 47: in-place title-memory reads (`crates/larp-gpu/src/safecopy.rs`) take a 128-byte-a-turn AVX2 copy for
  ranges of 512 bytes or more (after VODKA's safecopy); the vectored handler catches a fault anywhere in its copy
  range. `LARP_READ_AVX2=0` keeps `rep movsb` for everything. Not ported: VODKA's widening of in-place reads to
  writable view memory (read_only_why 4), which trades safety for reach.
- Batch 48 (12-12): the 95-minute run on be90c137 (median 38.5 ms, 44% of lines under 25 fps) showed the title's
  threads at ~11 of the 12 logical CPUs with the card ~75% busy: CPU-bound on the 5600X. Cost per draw held steady
  over the run (no slow-down with time). The launcher's `RecordThreads` (default `alternate`) now runs 8 and 6
  recording threads by turns, one per session (`RecordThreadsLast`), so ordinary play compares them; compare the
  frame lines' fit by "recording threads: N" in each log.
- Batch 49 (12-12): 6 vs 8 recording threads (runs 225542 / 230027, both short, same area): fit 42.1 ms at 5k
  either way; `RecordThreads2` defaults back to 8. Texture loading at speed reported worse: the title's background
  threads it sets below normal (record side line: other title 6x2 7x8, title direct 6x4, pool2 6) sat beneath ~20
  threads at highest on a saturated 6-core CPU. `recordside::floored` now runs those asks (-1/-2, classes Other,
  Direct, PoolLow) at normal; idle ones stay. `LARP_TITLE_PRIORITY_FLOOR=0` turns it off; count in the record side line.
- Batch 50 (12-12): VODKA's wider standing-table path (abd2817) in our `State::bind` (draw.rs): a standing list
  with staged slots unmoved takes the moved-count marking in place (as `stand` does) and stands without `stand`
  when no entry the stage reads is owed. Same result as `stand`'s standing branch; saves the Built swap and call on
  most binds. `LARP_WIDE_STAND=0` keeps the narrow path (counts equal, nothing owed).
- Batch 51 (12-12): motorcycle engine sound choppy at speed (long-standing, user 12-12). Both our decoders (XMA
  decoder thread, `LARP_XMA_PRIORITY`, and the XApu workers) ran above normal, beneath the title's ~20 threads at
  highest on a full 6-core CPU; both now time critical (`LARP_XMA_PRIORITY=1` gives the old level for XMA).
- Batch 52 (12-12): run 231302 (dac200f, floor + wide stand): "looked the best, felt the best", textures better,
  but a small new input lag. Only the priority floor could add it (wide stand is CPU only; audio change not in it):
  background threads raised to normal shared turns with the title's normal threads (input, game logic). Now the
  order is kept: Other/Direct/PoolLow asks of normal go above normal, below-normal ones to normal
  (`LARP_TITLE_PRIORITY_FLOOR=flat` the 12-12 floor alone, `0` off). 22.5 fps median there, fit 42.0 at 5k as
  the two runs before it in the same area.
- Batch 53 (12-12): run 232220 (aca2242): "best build so far visually and smoothness, input lag better". Submit
  path at heavy frames: mip handles' copies 6.5 ms (was ~2-3 at 95-min run). The host texture each upload goes into
  is now made on the detiling worker after its detile (`mips::premake`, `LARP_MIPS_PREMAKE=0` off), not on first
  sight in `Host::mips_send` on the submit thread.
- Batch 54 (12-12): the profiled run 103748 sampled minutes 2-15 while the game sat on a menu (11 draws a frame;
  play began at 19 min). `LARP_PROFILE_PLAYING=1` (launcher sets it, with `LARP_PROFILE=0,900,...`) samples only
  while the last frame-rate line had 1000+ draws (`larp_gpu::frame::LAST_DRAWS`, phase 1), the end moved later by
  time out of play. `ProfileNext2` re-arms the one-time profile. `LARP_PROFILE*` no longer in the warm manifest's
  identity (a profiled run threw the manifest away). 103748's own figures: fit 40.8 / 45.6 ms, prep 6.1.
- Batch 55 (12-12): first profile of play (112653, d1b4267, 6.4 min sampled, all phase 1). Title threads' running
  time: title 59.4 %, larp 26.5 %, driver 10.5 %. larp inclusive: bind 16.2 % (stage_lists 9.3 %, of it
  list_entry_read 4.0 %; driver under bind 2.5 %), execute_indirect 12.3 % (prepare_with->bind), dispatch 5.0 %,
  in-place reads 2.8 % (58 % from shadow::owned_upload of objects, 30 % heapfeed::written). Tools:
  scratchpad tools/leaf.py, callers.py, callees.py. Host pipelines' names are now `Arc<str>` and a list's
  pipeline set shares them (`used_pipeline_shared`; the String copy per first bind in a list was ~3 % of bind).
- Batch 56 (12-12): profile-guided optimisation, the launcher's "Optimize PC" button (`Pgo`: off | train | on).
  train: built with `RUSTFLAGS=-Cprofile-generate=%LOCALAPPDATA%\squeegeeta\pgo`, `--features pgo-gen`, into
  target\pgo-gen (build-time .profraw deleted after the build); `LLVM_PROFILE_FILE=pgo\larp-%m.profraw`;
  `apps/larp/src/pgo.rs` writes and resets the counts every 30 s (the process ends by TerminateProcess, so the
  runtime's exit write never runs). At the run's end `llvm-profdata merge` (rustup llvm-tools, installed when
  missing) makes pgo\larp.profdata and Pgo becomes on: builds then use `-Cprofile-use=... -Cllvm-args=
  -pgo-warn-mismatch=false` into target\pgo-use. A failed PGO build plays the plain one and sets Pgo off.
- Batch 57 (12-12): the first optimized build failed after a good training run (120551; its error was lost:
  the plain build overwrote build.log). Likely: llvm-profdata was found by `rustc --print sysroot` outside the
  repository, i.e. not the pinned 1.98.1 toolchain, so its .profdata did not match the build's LLVM. Now looked
  up (and llvm-tools added) inside the repository, the tool recorded in pgo\merged-by.txt and the counts merged
  again when it differs; the optimized build logs to logs\build-pgo.log, which goes in the run's ZIP. Setting
  renamed `Pgo2` ('' = on when training counts are kept), so the kept counts are tried again without training.
- Batch 58 (12-12): build-pgo.log: rustc 1.98.1's LLVM has no `-pgo-warn-mismatch` (it is `-no-pgo-warn-mismatch`);
  the llvm-arg is dropped (mismatches only warn). Optimized builds use `-Cprofile-use=` alone.
- Batch 59 (12-12): Optimized build row on the Performance tab (`Pgo3`: on/off/train; 122149 on PGO: 67 min, median
  27.0 fps, 38 % under 25, but by draws band the same as 095053, within noise; user: "optimized felt the best").
  Contended locks in 112653's profile: heapfeed::written ~9.5k samples asleep (~3.7 % of running), mostly from
  written_back and drawpacket_built. With the fed heap direct, a range that met a copy in flight is now taken
  unlocked too (after `wait_meeting`), not under the feed's lock.
- Batch 60 (12-12): with the fed heap direct (the user's FedDirect3=heap), announcements take no feed lock:
  `heapfeed::written_direct` (cards' own ranges under a reader lock `CARDS_OWN`, takes in flight by 64 KiB block
  in 32 `SHARDS`, same wait-for-meeting rule; `Feed::settle` also drains the shards). `LARP_HEAPFEED_SHARDS=0`
  keeps the one lock. Watch for: geometry or textures flickering/garbled (ordering), which this would cause if wrong.
- Batch 61 (12-12): looked again at the other repos. VODKA 0.6.1-0.7.0 (texture streaming, aim hitches, Tequila's
  CPU work) and recompdev/tequila v0.2.0 (scratchpad tequila/, rebased on VODKA 0.6.3). Ported from Tequila:
  process opted out of EcoQoS execution-speed throttling too (runtime.rs `use_console_timers`), and the
  DirectStorage read-ahead (`dstorage/prefetch.rs`: next read of the queue in the same file prefetched while one
  decodes; `LARP_DSTORAGE_PREFETCH=0` off). Next to look at: VODKA 0.6.2's aim-zoom texture reuse
  (texevents/mips "recently decoded textures", "rendering threads not waiting on unrelated texture updates").
- Batch 62 (12-12): upstream larp main had 587 commits past our 12-11 merge; a full merge was 22 files in conflict
  (~55 hunks, plus larp-shader which stays pinned), so perf commits were taken one by one instead: #3635 banded
  detiles on 4 threads, #6276 GPU memory let go after locks, #2903 APU unity-pitch batching, #4991
  QueryWorkingSetEx first, #3784 fast-bcpack decoder (decoded-result store refills once), and from #2416 the
  list's own List7 for mesh dispatches and the indirect budget's zeroing (no QueryInterface per call). Skipped:
  #3326 (split late submissions: the same idea as our GIMZZY sendprep, which measured no gain here), and the
  conflicting #389ef420 / #2905 / #6050 for now.
- Batch 63 (12-12, user: retry the one worth trying and apply the skipped ports): the optimized build (Pgo3=on)
  now also builds with `CARGO_PROFILE_RELEASE_LTO=fat` and `-Ctarget-cpu=x86-64-v3`, into target\pgo-use-v3 (the
  old target\pgo-use removed). Upstream ports: #6050 scratch 1 MiB tier (in our `scratch_at`), 389ef420 idle
  shadow release batches (our `retire_release_many` holds the batch as one entry), #2905 pipeline key subtree
  hashing, and #3326 split late submissions: upstream's `host/sendprep.rs` replaces GIMZZY's (its hooks
  begin/blocked/prepared/sent/title_signal removed; LARP_SEND_AS_PREPARED gone), on by default, PARTS 2,
  MIN_WEIGHT 96, `LARP_SENDPREP=0` off; `Host::submit` split into `submit`/`submit_locked`, `execute_late` into
  `send_late`/`execute_late_locked` as upstream. queue.rs kept ours apart from the call. Run 143636 (a83b0cb, 5 min)
  too short to read.
- Batch 64 (12-12; run 152511 on 193f87d: "nothing flickering, looked better, slight input lag, milder than the
  earlier one"; 10 min, frames as before). More upstream ports: #6124 BLAS slab dedupe, #3056 dstorage wait
  samples bounded, #2436 haptics runs, #6123 no device init on early CPU fence waits, and #4774's SSE2 leaf for
  in-place reads (ours: under 512 bytes; AVX2 from 512). Looked at and left: aabc535d/3df281fe (frame-generation
  pacer, handheld UMA), 4b281624 (pager refusal spin: no refusals here), 608a6c70 (in already as 1243a7b0),
  79781057 (superseded by fast-bcpack), VODKA 0.7.0 descriptor changes (correctness, Radeon), mimalloc purge
  preset (memory, not speed).
- Batch 65 (12-13; run 155056 on 11129c1, 10 min): with upstream's sendprep on, "the title's ExecuteCommandLists"
  in the submit-path line went from ~0.9 to 1.7-2.5 ms a frame (on the input-to-screen path; user felt a little
  more input lag): sendprep now off unless `LARP_SENDPREP=1` (launcher Performance row "Split frame submissions",
  SplitSubmit '0'; LARP_SENDPREP out of the warm manifest's identity). larp-land in 112653's profile (~0.2 core):
  list::recycle -> HostList::release 44 %, State::clear 40 % (Built::reuse, memset, mi_free): `BUILT_KEEP_BYTES`
  4 KiB -> 32 KiB, so tables over ~1,000 entries keep their vectors instead of being regrown by the recording
  threads every frame.
- Batch 66 (12-13): run 160946 (081af1c, 40 min, split submissions off): **slower** than thin PGO 122149 at every
  draw band (38.6/40.9/46.5/47.5 against 34.7/35.5/42.8/45.2 ms at 3/4/5/6k), the title's threads 9.4 user cores
  against 8.6-8.9, cycles/s the same. "The title's ExecuteCommandLists" averages ~0.9-1.1 ms in every run, split
  on or off: batch 65's reading (from a few heavy lines) does not hold. Fat LTO + x86-64-v3 reverted on the PGO
  build (second slow showing); target\pgo-use again, pgo-use-v3 removed. If the next run is still slow, the next
  suspects are the other 12-12 ports on title threads (List7, SSE2 small reads, BUILT_KEEP, wide stand is older).
- Batch 67 (12-13, user: "I want to play at 30 fps"): launcher governor default 30 (setting Governor2: 32 ms,
  distance floor 0.6, crowd/traffic floor 0.5, `LARP_DETAIL_GOVERNOR_CROWD_FLOOR`), crowd levels in 0.15 steps
  (0.85, 0.7, 0.55, floor). The governor's variables and LARP_CROWD/TRAFFIC_DENSITY are out of the warm manifest's
  identity (changing them threw the manifest away). Stale PGO note: profile-use counts predate ~12 changes; new
  hot code (written_direct, wide stand, small reads) is compiled as cold until "Record again".
- Batch 68 (12-13): run 165742 (81e8e55, governor 30, 13 min): **18.7 fps median, 55 ms at 5-7k**, the governor at
  its last level (0.6 distance, 0.5 people) the whole session; "larp and the rest" 3.5-3.9 cores against ~1.0 (12
  dstorage workers ~0.14 each in one line): the distance changes make the title stream other models, which costs
  more CPU than the distance saves. Default back to 25 (setting Governor3). The warm manifest is "not used, written
  anew" at every run after a rebuild (its identity includes the build), as in every run of 12-12.
- Batch 69 (12-13): **correction**: run 165742 was the PGO *training* build (log: target\pgo-gen, "a training
  build"), slow by design; batch 68's reading and its revert of the governor were wrong. Governor default 30 again
  (setting Governor4). The launcher no longer rewrites a training run's own settings to 'on' before its ZIP (its
  run.json said Pgo3 "on"). Always check the exe path (pgo-gen = training) before reading a run.
- Batch 70 (12-15, repos after 2 days): upstream larp's GitHub (larpcity/larp, and the gamingwithhomie mirror) asks
  for a login now, and its Radicle mirror stops on 12-12: nothing newer reachable. VODKA 0.7.2-0.7.4 (103 commits;
  big waves: promoted bindings, subrender LPT splits, lock-free heaps, pager rewrite, codegen-units=1). XSEmu: runner
  pins only (VODKA 0.7.5, GIMZZY V4.8). Tequila, Darner, others: nothing new. Ported: dstorage workers at most 6 on
  <=12 logical processors (VODKA's 6C guard keeps 2 + 2 burst; 12-12 logs had twelve decoding at once), and a yield
  every 512 spins in `descriptor::read_record` before its 1 ms sleep (VODKA 4d323f0's idea, our loop).
- Batch 71 (12-15, user: "feel good at 30fps"): VODKA 0.7.3's AVX2/FMA XMA kernels (FFT late stages, window
  overlap; bit-exact with scalar, its tests ported and passing here; `LARP_XMA_SIMD=0` scalar). Frame cap default 30
  (setting FrameRate3; was 60) for even pacing. The governor knows the cap (`LARP_DETAIL_GOVERNOR_CAP_MS` 33.4): at
  30 capped its target is 34 (lighten over 35 ms), frames at the cap count as fast, and detail returns after 10 s of
  them, not 3 (each step makes the title stream; 165742 was the training build, but the churn is real).
- Batch 72 (12-15, user: "do the magic", big ports fine since a build can be reverted): `apps/larp/src/subrender.rs`
  is now VODKA's (origin 0.7.4, 4531 lines: GPL-3.0-or-later, its Dynamic LPT / lighting / P11 work adapted from
  larp-more-better / cuddlyblanket/larp-frontier): Dynamic LPT render-phase scheduling with ready-aware pop, the
  lighting phase split 2/3/4-way, phase 11 split, critical-path boost (ABOVE_NORMAL, never lowers), byte-checked
  call-site patches at retail 1.0.2.1 RVAs (skipped when bytes differ). Ours differed from VODKA's base only in its
  TLS caches. Only change: `effective_frame_threads` -> available_parallelism. Launcher Performance row
  "Render-phase scheduler" (PhaseScheduler '1'; '0' sets LARP_SUBRENDER_LPT, LIGHTING_SPLIT/BOOST, P11_SPLIT,
  RT_PHASE_BOOST, LPT_DYNAMIC_POP to 0); those prefixes are out of the warm manifest's identity. Revert point before
  it: de7f3814. Watch the log for "subrender:" / "perf:" lines saying what installed.
- Batch 73 (12-15): VODKA's promoted bindings not ported (needs its whole larp-shader, ~30k lines; ours is pinned).
  titleviews (lock-free in VODKA) is under 0.3 % of the title's running time here: left. Allocations on title
  threads ~2.7 % (112653 profile): heapfeed::written's `Arc<AtomicBool>` a range the most (~1,100 samples), then
  used_pipeline's String (fixed in eeb0447b). The direct path's done flags now come from a per-thread pool of 16
  (`heapfeed::done_flag`, reused once no shard holds them).
- Batch 74 (12-15, user: "if their translator gives them big gains, why not take it?"): rather than swap our pinned
  translator blind, the launcher's Engine row has "VODKA v0.7.5" (published vodka-win64.zip, SHA-256 7470b853...
  from its SHA256SUMS.txt, into %LOCALAPPDATA%\squeegeeta\vodka\v0.7.5): larp's runtime (Agility D3D12, DLLs,
  DLSS) copied beside vodka.exe, its own shader-replace folder, its own data (a copy of ours the first time) and
  cache; crowds/traffic and --stream-budget given, none of our own switches (`$gimzzy` now means "another
  project's larp"). Same log, ZIP and frame lines: the two can be set side by side by draw band.
- Batch 75 (12-15): VODKA v0.7.5 on this PC (runs 124659 cold, 131042 warm-ish, 4-9 min each): user: "road texture
  low quality and slow to sharpen, hitched a lot, input lag horrible; not faster in game". Its preparing 12-19 ms a
  frame against our 6-9; frame times by band within noise of ours on 20-30 lines. Not adopted; engine setting
  renamed Engine2 so the launcher is back on ours (VODKA stays a choice).
- Batch 76 (12-15, user: "no workaround because it's my cores?"): whole-process profile (112653): title code 52 %,
  larp 31 %, NVIDIA driver 10 %, audio ~4 % (larp-apu 2.9, XMA 0.9); the title's own time spread thin (hottest 64 KiB
  region 6 %, its job system the top entry). Two changes: (1) launcher Game detail default "smart" (GameDetail2):
  water_simulation_quality and water_surface_wave_sim_quality low, shadow_particle_shadows off; distance, grass,
  cull and moving shadows the game's own (Series S mode already has hair low). (2) The title's main thread (learned
  by joinwake at its world join) raised to THREAD_PRIORITY_HIGHEST (`joinwake::raise_main`, LARP_MAIN_PRIORITY=0
  off): it was under ~20 threads at highest. Log line "join wake: the title's main thread raised".
- Batch 77 (12-15): run 132434 (f18dc57, 6 min; user: "similar to the stable build, more hitching, road quality
  lower when moving fast, weird hiccups at the end"): with VODKA's scheduler on, frames by draw band 2-4 ms faster
  (6k: 43.2 against 45-47.5) but the present-interval p95 57.8 ms against 43-51: uneven. The main thread was already
  at time critical (log: was=15), so raise_main did nothing. Launcher: PhaseScheduler2 '0' by default (off installs
  none of its patches: "subrender LPT/splits: all features disabled by environment").
- Batch 78 (12-15): run 133357 (2eb334b, scheduler off, 27 min, only 31 frame lines in play at 500+ draws): user
  "best build so far". By draw band 39.7 / 42.8 ms at 5k / 6k (earlier builds 40.6-46.5 / 44.5-47.5), present p95 51.3.
  This is the reference build: frame cap 30, governor 25 (user's pick), smart detail, scheduler off, PGO on.
- Batch 79 (12-15): **launcher bug since its tabs**: Read-KeyFile and Set-KeyLines had a literal U+FEFF in their
  patterns; the script has no BOM, so Windows PowerShell 5.1 reads it as ANSI and the pattern wanted "Ã¯Â»" before
  every key: no line ever matched. So texture_upgrades_a_frame = 20 was appended to [untested] at every start (45
  lines in 133357's settings.ini) while the file's own `texture_upgrades_a_frame = default` further down won: the
  game logged 13 options set, without it (Series S default 5 upgrades a frame since the 12-09 reset). The tabs'
  writes (Save-GameFiles) failed the same way. Now `ï»¿` / `â€™` escapes (the script is pure ASCII), and
  Set-KeyLines keeps the first of duplicate keys. 133357's frame cap 60 was the user's own pick (FrameRate3 60).
- Batch 80 (12-15, the four asked): (1) DLSS "ultra quality" (0.77 a side) the launcher default (Quality3): the card
  ran ~78 % busy (p90 85) in play at quality. (2) Audio: larp-apu is Opus decoding (opus_pure, one decode a command
  into the title's buffer, nothing done twice) and the XMA decoder: left. (3) VODKA's BVH scratch: `bvh::packed_indices`
  reads block records into a per-thread buffer (kept up to 256 KiB). VODKA's card-copy barrier scoping (7e11294)
  targets functions ours lacks; rt.rs too far apart. (4) Texture upgrades: see batch 79 (20 now actually reaches the
  file the game reads; it had been the Series S default 5).
- Batch 81 (12-15): run 152159 (c4fec7f, 8 min; user: "best build yet"): settings now reach the game (14 options set,
  texture_upgrades_a_frame=20 among them, one line in the file), DLSS ultra quality 1472x832 -> 1920x1080. Frames by
  band as 133357 (5k 39.8, 6k 42.5, 7k 44.6 ms), card 83 % busy (p90 89): the sharper picture cost no frames.
  New reference build: c4fec7f.
- Batch 82 (12-15): texture streaming pool default 6.5 GB (StreamBudget2 '6500'; the pager's arena is 16 GB, the card
  ~9 of 12 GB in play at 5 GB); texture_upgrades_a_frame 40 (written over the launcher's earlier 20 or default only).
  If stutter appears when turning fast in the city (card memory), back to 5 GB.
- Batch 83 (12-16): runs 160109 (100 % people) and 160630 (85 %) on 5362e61 (pool 6.5 GB, 40 upgrades): both 3-5 ms
  slower by draw band than 152159 (20 upgrades, 5 GB) with the submit path unchanged; the title's threads 11.0 cores
  at 100 % against 10.4 in 152159 and 10.5 at 85 %. Read as: 40 upgrades a frame costs the title's streamer CPU;
  85 % people takes some back. Upgrades back to 20 (the launcher's 40 is rewritten); pool 6.5 GB kept; crowd and
  traffic default 85 % (the user's pick, "felt slightly better").
- Batch 84 (12-15 evening): run 185943 (d80ebef, re-tuned PGO from the 165652 training run, people 85 %, 20 upgrades,
  pool 6.5 GB, ultra quality, cap 60, governor 25; 22 min, 223 frame lines in play): **best measured session**:
  median 28.8 fps, 13 % of lines under 25 fps, by band 32.3/34.4/36.5/37.5/42.8 ms at 3/4/5/6/7k, present p95 42.5;
  title 9.7 cores, card 84 % (p90 90). The governor spent much of the busy minutes at its last levels (distance 0.7,
  people x0.7 on top of 85 %). (171632, the same build, had only 52 lines in play.)
- Batch 85 (12-16, repos): VODKA 0.7.6 (18 commits), Tequila 0.3.0-0.4.3 (86), vodka-rdna (13, AMD). Ported:
  VODKA 6fe66ca's split-scheduler fixes into our (VODKA's) subrender.rs as is (Past46 sync default, producers ahead
  of Part C: the "LPT wait convoys" behind 132434's hitches; the scheduler stays off by default until tried), and
  from 19c68e6 (#1896 driving stalls) the idea of raising a streaming read: a dstorage worker runs a read of a
  high/real-time queue, or one with 8+ reads waiting, at normal priority (`LARP_DSTORAGE_BOOST=0` off). Not ported:
  a40d8cf DXCache warm-map (no in-play pipeline waits in our runs; long frames only at load), 3f1f5ef (draw/host
  rewrite), the thin-recording parts, Tequila's VRAM/mip policies and launcher work.
- Batch 86 (12-16, repos): VODKA nothing new; Tequila README; vodka-rdna 14 (AMD, Zen 5 build, VRAM paging). XSEmu's
  catalog: Darner moved to git.gtahub.st/TrustNo1/Darner (remote `gtahub` in /home/user/forks/Darner; ~1,500 commits
  since codefloe's 12-02), Clancy (ka1qux/clancy-larp, from larp AMD), jaxe (AMD only). Ported from Darner 1b498fa8:
  `larp_hle::fpmode`: MXCSR FTZ|DAZ (0x8040) on every title-created thread (placement's CreateThread starts it in
  `title_start`, which sets the mode and calls the title's routine; recordside still sorts by the original start) and
  on every thread that calls `placement::title_thread` (title-main, xasync and other layer threads running title
  code), as the console runs title code. `LARP_DENORMALS=0` off. Darner items still to read: 8ab56ade buffer views
  ahead on a worker, 698373f4 fewer locks/allocations/barriers, adcd2c6a pacing spin, 22636b30 record48 deferral.
- Batch 87 (12-16, Darner 698373f4 / adcd2c6a): the frame wait (`frame::wait`) sleeps to 1.5 ms before its deadline
  and spins the rest (`sleep_then_spin`, deadline from the clock sample before `next_tick`; `LARP_PACE_SPIN=0` plain
  sleep): Windows' sleep overshot by up to a tick when the title ran ahead of its cap. `SetEventOnCompletion` answers
  a completed fence before taking the waiters' lock.
- Batch 88 (12-16, Darner 8ab56ade): `crate::bufahead` (`LARP_BUFFER_AHEAD=0` off): a buffer view record the title
  writes and leaves for the draw hands its range to one below-normal worker (`larp-bufahead`) that calls
  `shadow::find`, so the host copy is made there and not inside a draw on a recording thread. Bounds 32 MB / 32 copies
  a frame, none while 128 MB made ahead are undrawn; fed-heap ranges skipped. Debug line every 5 s with the counts.
- Batch 89 (12-16, Darner 22636b30 / 31fd6961): `record_rebuilt` (heap_events.rs) no longer lets the title write a
  48-byte record at address 0 when its record pool's free list is at the end mark (0x1FFFF): the set keeps its record
  and rebuilds later (larp#6419; warns at powers of two). The title's `SetProcessPriorityBoost` /
  `SetThreadPriorityBoost` calls asking the wake boost off are answered done and not passed on (placement.rs,
  `LARP_PRIORITY_BOOST=0` passes them on): woken threads, the layer's included, run at once again. Darner a7a11d71
  (D3D background threads at idle) is already the launcher's driver compile priority setting.
- Run 160511 (0229f4c6, 6.7 min, scheduler off by the saved setting): slower than 185943 at the same draws (fit 5k
  42.3 vs 35.3 ms, 7k 47.9 vs 39.5; preparing 8.2 vs 6.4 ms; card 79%). Five unplayed changes were in it at once, so
  the three that move scheduling or add drawing-thread work now default OFF (`=1` turns each on): `LARP_BUFFER_AHEAD`,
  `LARP_PRIORITY_BOOST`, `LARP_DSTORAGE_BOOST`. Denormals, pacing spin/fence and the record48 guard stay on. The
  fpmode start wrapper hid title threads from driver_threads' title count (`title threads=0`, busiest all at
  larp.exe+wrapper): wrapped threads now register (`larp_loader::title_thread_wrapped`) and count as title.
- Run 161647 (41f3c3c7, 4.6 min): fit 5k 43.2 / 7k 50.3 ms, about as 160511. Short runs are not comparable to whole
  sessions: the first 5 min of earlier good builds fit 39-43 / 45-47 ms (152159, 160630, 171632) and only 185943 started
  at 33.6 / 38.0. So 160511's "regression" was mostly the short run; at 7k these two are 2-4 ms slower than earlier
  starts, within noise for 30 lines. Compare a short run with the same first minutes of earlier runs (cut/ logs), not
  with a whole session. The three switches stay off until a full session says otherwise.
- Batch 90 (12-17, user: "keep looking, think creatively"): run 161647's log: main thread at ~180 joins/s, mean 3.5
  ms (~60 % of its time waiting for the job graph; long joins all without an idle worker to wake: workers saturated).
  Submit path: land "draw states cleared" / "host lists given back" 6.9 / 7.2 ms a frame (185943: 3.6 / 3.1; wall
  time on a below-normal thread). 112653's profile: Bitdefender's bdhkm64.dll hooks inside the process, ~1.7 % of
  running samples inclusive (OpenThread/VirtualQuery callers: driver watch, pieces::go_up, bvh) - told the user an
  exclusion for D:\GTA6 and the Squeegeeta folder may help. Changes: kept staged views let go after 16 idle frames
  while under 3/4 of the staging slots are held, else 4 (after Tequila f0f053e; `LARP_VIEW_IDLE_FRAMES`). Tequila
  de0a09b (buffer_seq) needs nothing here: our stage::changed() is buffer-only already. Launcher ProfileNext3 '1':
  the next run is profiled once (the last profile, 112653, predates ~30 changes).
- 12-17: user added Bitdefender exclusions for D:\GTA6 and the squeegeeta-test data folder. Runs from here on may
  differ for that reason too; bdhkm64.dll may still be injected (hooks are separate from scanning exclusions).
- Run 164209 (57dc4633, 20 min, profiled, Bitdefender exclusion): fit 43.6 / 47.8 ms at 5k / 7k against 185943's
  35.3 / 39.5, and 37 ms against 27 at ~1.9k draws: the short-run explanation of 160511/161647 was wrong. Profile
  against 112653: the title's own code 65.0 % of its threads' running time (53.6), larp 18.0 (24.7), driver 7.0
  (8.2); the extra title time spread thin over its code (no page over +0.4 %). Settings and env as 185943; subrender
  off in both. Active since 185943 then: fpmode (FTZ/DAZ + start wrapper), pace spin, fence fast path, record48
  guard, c2d283e6 (off by env), view idle frames. fpmode and pace spin now default OFF (`LARP_DENORMALS=1`,
  `LARP_PACE_SPIN=1` on); frame::wait was 0.02 % of samples. bdhkm64.dll gone from the profile (0 frames; 1157 in
  112653) after the exclusion. Title threads in profiles start at larp.exe+title_start while fpmode is on
  (scratchpad tools/cmp.py takes the wrapper's address as the title's).
- Run 170832 (d3a77f4e, 93 min, fpmode and pace spin off): fit 41.0 / 47.4 ms at 5k / 7k, 30 ms at ~1.7k draws;
  presents in play median 38.2 ms, p95 45.0, frame-to-frame change p95 10.9 (the smoothest measured; 185943 34.6 /
  42.5 / 12.2, 171632 41.6 / 54.6 / 19.7). Lesson: 185943 and 171632 are the same build (d80ebefa) and differ by ~6 ms
  at 5k/7k, so session against session cannot settle a few ms; 185943 was the outlier, not the baseline. The
  160511-164209 "regressions" were judged against it and may be noise too (fpmode is not proven guilty). Judge
  small changes with an in-run A/B (launcher AbTest8, tools/ab.py), not across sessions.
- Batch 91 (12-17, user: "find more fixes"): 164209's profile, user-mode CPU only (ntdll syscall-stub leaves
  0x160000-0x170000 are waits, not work): title threads 88 %, larp-apu 3.2, larp-land 2.4, dstorage ~4 together,
  XMA 0.5, driver compile ~1.2. On title threads larp's own leaves 19.7 % spread thin (in-place reads 2.6: 59 %
  shadow::owned_upload, 40 % heapfeed; stage_lists 2.2; bind 1.2); the title's own code flat (hottest 256 B 0.76 %),
  no spin loop. So the lever left is what the title is asked to do. New: setting A/B (settings.rs `setting_ab`,
  `LARP_AB_SETTING=<key>`, `_ON`/`_OFF` choice texts, `_SECS`): a When::Now option flipped through queue_for_run
  every 60 s, `setting A/B: ... on=` lines (tools/ab.py knows them). Launcher AbTest9 (renamed so it applies) defaults
  to 'rtshadows' (rt_dynamic_shadows on/off). `LARP_AB_` is runtime-only in the warm manifest (every A/B switch
  used to throw the manifest away).
- Run 185049 (7bbeb190, 109 min, rt_dynamic_shadows live A/B, applied 109 times): no measurable cost. ON n=448:
  35.9 / 40.7 / 47.6 ms at 2-4k / 4-6k / 6k+; OFF n=476: 34.2 / 40.5 / 47.2; fit at 5k/7k 41.7/48.8 vs 41.8/49.2;
  card 85 % both. Kept on. Batch 92: setting A/B takes several options (`key:on:off:secs`, comma-joined, a thread
  each; lines `setting <key> A/B: ... on=`); launcher AbTest10 default 'detail3': particle_quality medium/low 60 s,
  decal_quality high/medium 90 s, vehicle_lod_bias 0/0.5 150 s ("on" = the current choice).
- Batch 93 (12-17, user: "keep tuning"): stage_lists' hot lines in 164209 (llvm-symbolizer --inlines on the
  profile's larp.exe): the table loop head (draw.rs 6260), the owing/reads bit test (6363), viewed_scratch's filter
  (6405), each ~0.1 % of title time; no single win. 185049's card was 85 % busy, so the card is near its limit too:
  detail3 now also flips lighting_quality medium/low (210 s) and ssro_sample_count 2/1 (330 s).
- Run 210211 (2daf6f7e, 19 min, five-option setting A/B, ~80 frame lines a half): fit at 5k / 7k, ON vs OFF:
  decal 38.1/42.9 vs 36.3/42.3; lighting 37.9/43.2 vs 35.5/41.9; particles 36.8/42.7 vs 37.8/42.6; ssro 37.8/42.5 vs
  36.4/42.6 (4 flips only); vehicle bias 37.6/42.5 vs 36.9/42.8. At 6k+ every option within 0.5 ms: no big lever
  among them; 4-6k hints (ssro 1, lighting low, decals medium) too few to call. Session fit 38.3/42.6, among the
  better ones. Pool later detail3 runs before deciding.
- Batch 94 (12-17, user: "turn it off, find more engine stuff, check everyone's repos"): setting A/B off by default
  (AbTest11 then 12). Repos since last look: Darner gtahub 0 new (its mirror's 529 are menus/startup screen);
  Tequila 0; VODKA 50 (Wave 1-3 perf; draw.rs 16.5k lines against our 9.6k, ports would be rewrites);
  vodka-rdna 10 (AMD); victory-bogdy (aclaudet25 GitHub copy, home git.victorybogdy.com/victory-bogdy/victory-bogdy):
  V2.5.0 AMD-targeted, NVIDIA switches untested by them, no CPU-side engine change. Tried VODKA's libopus (larp-opus
  + third-party/opus-1.5.2): bit-identical to opus-pure but 1.05-1.07x on a Linux x86-64-v3 bench, reverted (3.4 MB
  of C for <0.3 % of CPU). Clancy (ka1qux/clancy-larp) small-processor series: a598869 / 31e1334 title priorities
  held at above normal on <=12 logical processors (6-core PC: frames over 50 ms 13-28 % -> 2 %), recording threads
  kept raised (5b0fbe4), six recording threads (b8f2f284), three world pipeline workers (1070ab8c), audio decoders
  above normal (7e6e241). Ported the first: recordside.rs `capped` (`LARP_TITLE_PRIORITY_CAP=1`; 2..=14 -> 1 for
  classes other than render/recording; time critical passes), `LARP_AB_TITLE_CAP=<s>` live A/B re-applying every
  known thread (`title cap A/B:` lines). 210211's priorities: 23 threads at highest (render, 8 recording, 13 pool
  workers, ...), 6 at time critical. Launcher AbTest12 default 'titlecap'.
- Run 214007 (c1e0f572, 23 min, title cap live A/B applied to 49 threads a flip): no difference. ON n=106 / OFF n=96
  frame lines: fit 40.2/46.2 vs 39.8/47.3 at 5k/7k; presents (101 / 97 lines, ~12.9k frames each): median 41.2 vs
  40.4, p95 49.4 both, p99 53.7 both, change p95 11.2 both, lines with p99 > 60 ms 39 % vs 35 %. Clancy's gain does
  not carry over (our render/recording raise and background floor already order the threads). Cap stays off;
  launcher AbTest13 '0'. scratchpad tools/abp.py: present-interval metrics per A/B half.
- Batch 95 (12-17, user chose "deeper engine work"): 164209's profile under bind (11.2 % of title user time):
  stage_lists 6.3 (list_entry_read 2.6: take_quicked 0.64, quick_keeping 0.36, readable 0.36, raw_at 0.26; stand's
  closure 0.85), driver 1.9, heap_pass 0.55, Stage::translated 0.31, used_pipeline_shared 0.31, keep_pair 0.26
  (scratchpad tools/tree.py). Step 1, measuring: tablefill and stage::ways counts (always counted) reported at info
  every 30 s in every build (host.rs meter; no longer behind LARP_CARD_TIMES), to see how many tables a frame stand,
  skip, or are walked and how many entries, before redesigning. Launcher ProfileNext4 '1': the next run profiled.
- Batch 96 (12-17, user testing, "check the repos"): new since the morning: VODKA 0, Tequila 0, victory-bogdy 0;
  Darner 50 (UI, pads, achievements; 6eeff73e turned its DARNER_RECORD_SIDE off for crackling in busy scenes - ours
  has had no complaint); vodka-rdna 53 (8758b53: 64 descriptor record stripes put records 2 KiB apart on one stripe;
  4096 with the slot's page mixed in - ported, descriptor.rs `stripe`; its reader parking not taken, ours yields every
  512 spins); Clancy 137 (shader translator hoisting / loop-invariant heap handles / dominated loads, all off by
  default there; longest-ready-phase-first ordering like VODKA's LPT; nothing measured on a 6-core).
- 12-17: the user ordered a Ryzen 7 5800X3D (8 cores / 16 threads, 96 MB L3) to replace the 5600X. Runs after the
  swap start a new baseline: do not compare them with the 6-core runs. Tuning sized by
  available_parallelism adapts by itself (dstorage's 6-worker cap applies only at <= 12 logical, pipeline workers,
  shadow and texture workers); the 6-core-specific choices to revisit then: recordside priorities and floor, audio
  priorities (audio.rs), RecordThreads2 8, the detail governor target, crowd/traffic 0.85.
- Run 131206 (39d804f2: 4096 descriptor stripes + 30 s table report, no A/B, profiled, 8 min; user: "definitely the
  best build yet ... no hitching at high speeds, the street loading in properly"): fit 38.5 / 42.8 ms at 5k / 7k
  (170832 41.0/47.4, 185049 41.8/48.7, 214007 40.3/46.5); presents median 40.8, p95 51.2 (50 lines only, profiler on).
  Short: not proof that the stripes did it. The table report printed zeros: tablefill::add and stage::ways::add
  counted only with diagnostics or card times; now counted in every build. Profile: bind 15.9 % of title user time
  (stage_lists 9.5, list_entry_read 3.9, driver 2.25, heap_pass 1.13), execute_indirect 12.6; read_record 0.42.
- Run 133100 (9f648c65, 15 min, no A/B, not profiled; user: "definitely the best build"): fit 36.2 / 40.7 ms at
  5k / 7k; presents median 34.8, p95 41.6, p99 46.2, change p95 12.0, no 5 s stretch with a frame over 100 ms (185943:
  34.6 / 42.5 / 12.2). First real table counts, per frame at ~6k draws: 8866 transient fills, 8008 transient lists
  built (+72 persistent) holding 66820 entries (21498 named by bytes' place); binds of standing lists 9276 (5051 with
  nothing read), 4211 binds that made 19293 entries readable; 5413 lists built from the fill before at their root slot
  (22118 entries carried), only 304 unchanged; root args sent/not: tables 1635/8464, views 5696/9309, constants
  9699/400; placed buffer views 10201 as fed-heap bytes, 145 made. Next: most of the list building is per fill with ~8
  entries each; a fill equal to an earlier fill of the frame (not only the slot's last) could reuse its list -
  measure how many fills repeat by content before building that.
- Batch 97 (12-17, draw path rework step 2, measure): tablefill::repeat - every transient list built hashes its layout
  and records (multiply-rotate fold) and its words; a lossy 64 Ki-slot table keyed by content with the frame mixed in
  counts builds that repeat an earlier build of the frame (any thread), those with equal words, and those on the same
  host list (N::Repeats / RepeatsSameWords / RepeatsSameList, in the 30 s table line). A lower bound (collisions
  overwrite). Decides whether a content-addressed list cache is worth building, and whether it must cross host lists.
- Run 135639 (6e3ea936, 20 min, no A/B; user: "again feels great"): fit 33.6 / 36.7 ms at 5k / 7k, the best measured
  (185943 35.3/39.5, 133100 36.2/40.7); presents median 33.7, p95 41.5, p99 46.2, change p95 12.6, 1 % of 5 s
  stretches with a frame over 100 ms; preparing 3.6 ms. Repeat measure, per 30 s line in play: 5-13k transient lists
  built a frame (55-104k entries); repeats of an earlier build of the frame 7-13 % (same words nearly all), same host
  list 3-9 %. A content-addressed list cache would skip at most ~10 % of list builds: not worth its complexity. Next
  step instead: the per-entry work (list_entry_read and the stand loop), which every build pays.
- 12-17 launcher: ZipLogs ('1' default; checkbox "Ask for a note and zip the logs when the game ends"): '0' skips the
  note and the ZIP at the game's end (window, closed-window and -Play paths) and says where the log is; the
  'Zip last run' button zips the last run that ended in this window ($script:lastRun).
- Batch 98 (12-19, "check all the repos"): new: Tequila 275, vodka-rdna 115, Clancy 47, Darner 36, XSEmu 6,
  victory-bogdy 5 (launcher), ReVIctory-RU 3, VODKA 0, Allan 0. New source: larp-more-better
  (github.com/larp-more-better/larp-more-better; CuddlyBlanket's larp-frontier lineage; GIMZZY V5 builds on it;
  squashed release snapshots, v0.6.3 and tag v0.7.0-experimental). Checked and not taken:
  Tequila 6995186 (LMB's TTAS lock / MPMC pop / job futex / frame-heap patches of title code at +0x4B40,
  +0x4D9DA60, +0x221C3B9, +0x4DA4240, +0x31E30): leaf time at those sites 1.14 % (164209) and 0.78 % (131206) of
  title user time, too little for ~1.5k lines of title patching. Tequila 8232027 (SetBackgroundProcessingMode
  DISABLE_BACKGROUND_WORK): driver compile in play averages 0.02-0.08 cores here, and it needs Developer Mode.
  Clancy 36fe69f root-signature deny flags (changes every pipeline's identity: full cache rebuild, no measured gain)
  and driver-cache warm (no first-pipeline hitch seen). Tequila ae6837e "AMD X3D" CPU profile = 8 subrender workers,
  async compute off: what we run already.


## Batch 99 (2026-12-20) - 5800X3D experiments

Base 67698f9d. Runs 135656 and 145144 on pgo-use. 135656 stopped 14:44:13 Pacific, system
boot time 14:44:25, user reports power outage. No crash inferred. A separate check build ran
during part of 135656. At 6-8k draws, after 60 s, both sessions showed median 36.5 ms in the
five-second reports at review. No conclusion about the new switches until tested.

Experiments tab, all off by default. Save or Play after resetting. First compare copy memo alone,
then stable watch/entry indexes, adaptive range scan and dense slot sorting separately. Tequila
6edf4e9 and 29c6767 informed this work. No parallel writes or new pool. DLSS phase ceiling
(Darner #949) and preset requests are independent. Compare 80% draw distance floor with the
25 fps governor on a matched drive. Profile-key option fingerprints the merged profile in RUSTFLAGS.
Recover a previous log creates a log-only ZIP, without guessing a commit or exit status.
Checked with cargo check --offline --locked -p larp -j 2, isolated slot/reference tests, launcher
parser and flag checks. Needs hardware measurements after update.

Fork locations for later checks:
- https://github.com/skuza-oss/vodka
- https://radicle.network/nodes/iris.radicle.network/rad%3AzAcnoYcDAjaT2pVwiEwrtdHZ2DRk (unverified mirror)
- https://github.com/VGLALALA/vodka-rdna
- https://github.com/larp-more-better/larp-more-better
- https://github.com/recompdev/tequila
- https://git.gtahub.st/TrustNo1/Darner

## Batch 100 (2026-12-20) - Vice City CPU profile

Base 2374f921. Run 192958, Chapter 3 transition per user, exact location unknown.
30/225 five-second samples below 25 FPS in the 3500-9999 draw band after warmup.
Median reported GPU busy 84% in those slow samples. The user liked the picture.
Keep 70% governor floor, 14-phase DLSS at 1472 to 1920, 8 workers and Batch 99 CPU
switches. No graphics changes. New experiments off for the baseline. The Testing
checkbox arms the first Squeegeeta run on this build via ProfileNext100, cleared
on successful process detection. No PGO training. Sample 900 s of gameplay and log
mean heap phase timings per 256 passes. Match profile and play files by timestamp.
Check pauses, low GPU intervals, CPU hot stacks and resolve vs collection costs
before introducing parallel writes. Compare Reuse slot storage and Single-pass
ranges individually, then 7 recording threads if needed. No performance claims yet.

Verified cargo check --offline --locked -p larp, isolated cursor, slot recycling,
dense sort and watch refresh tests and mocked launcher settings/one-shot behavior.
cargo test -p larp-gpu --lib blocked by existing HostList::scratch_words references
in host.rs and pipeline/blobs/hardware_test.rs. No tests disabled. Hardware run pending.

## Batch 101 - automatic slow gameplay capture

Base 6f5c5a24, 5800X3D. Run 202659: 35/804 five-second gameplay intervals below
25 base FPS, 34 after the 900 s CPU capture. Mean resolve 1118 us vs 51 collect,
3 sort and 96 spans per pass. Separate 5331 ms pipeline wait at 21:56:19 Pacific,
pso 729ed15f40ecfb74, loaded from blob. No pipeline or graphics changes here.
User is open to 2x frame generation once responsiveness and sustained 25-30 real
FPS are established. Prior FSR 2x test showed ghosting at 20.8 base FPS. Leave
it off pending evidence. Check responsiveness in game with the user.

Testing > CPU profile once defaults to Auto on this update (Profile101).
Two consecutive seconds below 26 FPS at >=1000 draws arm sampling, two at >=28
pause it. A long gap expires the signal. Up to 900 s sampled. Look for Squeegeeta
base FPS and low FPS window messages in play logs. Auto may produce no profile
if nothing triggers. Loading and menus detected by draw count are excluded.
Keep eight workers and Batch 99 settings. Single descriptor read on for this
test, Skip sorted lists off. Both can be disabled. Performance includes 7/8
alternation. Check geometry, low-window stacks, frame pacing and heap time before
testing the next change. Parallel writes and pipeline changes deferred.
Passed offline locked cargo check -p larp, isolated gate/record/sort tests,
PowerShell parsing and mocked launcher flags and profile lifecycle. Hardware
validation pending. Existing GPU suite scratch_words issue from batch 100 remains.

## Batch 102 (Dec 21) - Vice City driving, 5800X3D

Player confirmed the sustained lows were city driving. Batch 101 play-20261220-223226
had 170/1015 five-second gameplay windows under 25, longest stretch about 75.5 s
at 22.8 FPS. The low-only CPU sample budget ran out well before exit. Leave
graphics unchanged and FG off until city drives hold at least 25-30 real FPS
and feel responsive. Compare time below 25, longest stretch, frame pacing and
heap timings on similar drives. No hardware win established yet.

Launcher defaults City102=1 and Capture102=series. Four separate plays override
workers and Entry101 (single entry read) in order 7/on, 7/off, 8/off, 8/on.
After clean exit with 300 logged seconds at 1000+ draws the next step is saved.
Manual after step four, no auto winner. Short or failed runs repeat. Use the
same 10-15 minute city drive and leave other switches fixed. Series sets
LARP_SQ_LOW_PROFILE and LARP_SQ_ROLL_PROFILE with 25 ms sampling and a new
file every 300 sampled seconds, including -part002 and later in log zips.
Check disk space on very long runs. Series stops profiling in manual mode.

Independent launcher experiments default on, raw env flags opt in with 1.
Parallel102 / LARP_SQ_PARALLEL_INDEX splits immutable release lookup from
watching at 512+ releases and 128+ changes. Check thread creation overhead.
Stage102 / LARP_SQ_INDEXED_STAGE combines owed mask refresh with table marking
and uses validated position hints before fallback. Feed102 / LARP_SQ_INLINE_FEED
keeps the first deferred copy inline, preserving submission order.
Checked cargo check --locked --offline -p larp, PS parsing, 384 flag combinations,
mocked city sequence/short/crash and 25 synthetic serial vs parallel scans.
Existing scratch_words GPU test blocker remains. Next verify real logs and feel.

## Batch 103 (Dec 21) - dense city driving

Batch 102 b49af730 complete. Player felt little difference and run 4 was less
city-heavy. In order 7/on, 7/off, 8/off, 8/on, time below 25 was 11.6, 22.5,
13.3, 6.0 percent. At 7000-7999 draws it was 17.3, 65.9, 24.7, 19.0 percent.
Keep 8/on provisionally. No causal ranking from mixed drives. Run 4's 24.5 s
drop averaged 8526 draws. Matched PGO PDB shows stage_lists leading larp.exe
leaf samples across all four low profiles, concentrated at the stand call site.

Carry103 (LARP_SQ_FAST_CARRY) skips re-flagging verified identical in-place
carried records with no new invalidation. Delta103 (LARP_SQ_DELTA_OWED)
updates standing pending bits incrementally. Both default on in launcher,
independent, raw flags opt in with 1. Completed city series migrates to rolling
low capture once. Preserve graphics and FG off. Next compare city-heavy runs,
5s+ dips and draw bands against 080508 and 101223. Hardware gains unverified.
Checked cargo check --locked --offline -p larp -j 4, Windows PS parse, 384
flag combinations, four toggle pairs and capture reset with copied settings,
704 standalone pending bitmap comparisons. Existing GPU suite blocker above.

## Batch 104 (Dec 21) - descriptor work and bindings

Batch 103 4e9f5210 drive 110319: 2634 measured seconds, 30.75 FPS, 8.66%
below 25, 4.96% in 5s+ dips, longest 20.4s. At 7k/8k/9k+ draws averaged
27.19/25.83/24.79, with 21/38/60 percent below 25. The last band had 43s.
Matched PDB stage_lists led executable leaf samples. AVX2 reads were mainly
heapfeed deferred uploads and shadow uploads. Keep those copies coherent.

City test tab, five independent defaults on (raw LARP_SQ_ flags opt in with 1).
Layout104 LAYOUT_CACHE compares exact transient layout images in 8 slots per
scratch context. Read104 RETAKE_READ reuses a synchronized whole record for
a moved slot. Srv104 KNOWN_SRV passes the normalized placed SRV to a forced
remake with live key validation. Bind104 DENSE_BIND skips clearing overwritten
prefixes while preserving padding. Hash104 SKIP_REPEAT_HASH bypasses only
diagnostic repeat counts. Restore counting before comparing repeat rates.
Completed series with capture off migrates once to rolling low profiling.
Trial104 defaults off, optional FSR 2x for one launch with FG normally off,
upscaling enabled, city comparison off. Base FPS logged. Defer until stable
25-30 real FPS and acceptable input response. Keep 8 workers, single read,
DLSS Ultra Quality and current graphics. Compare dense drives to 110319.

Passed cargo check --locked --offline -p larp -j 4, Windows PS parse, 384
legacy and 32 new toggle sets, copied settings, profile reset, mock INI
off/2x/off, isolated layout cache and dense/sparse binding comparisons.
Filtered GPU cargo test still cannot compile two ignored device tests calling
missing scratch_words. No in-game validation of 104 yet.

## Batch 105 (Dec 21) - high-speed downtown highway

Player confirmed the 33.6 s dip in Batch 104 a8d731dd play-20261221-121235
was high speed downtown highway. 20:40:45-20:41:19 UTC, 23.72 FPS at 8689
draws. Mean small_send 6.47 vs 3.29 ms/frame elsewhere, texture drain 1.25
vs 0.50, mip copies 1.23 vs 0.49, card busy 85%. Three heap timing reports
averaged 3965 us resolve vs 1559 elsewhere. Correlation only. Separate highway
stress from ordinary play. Next compare sustained dips, submission times,
texture stability, GPU busy and draw bands on a similar drive.

City test tab, all four switches default on. Raw LARP_SQ_ flags opt in at 1.
Texture105 TEXTURE_MATH memoizes immutable layout math in 16 slots per thread.
Mip105 MIP_BITS tracks completed levels inline for six slices, exact set beyond.
Clock105 VIEW_CLOCK preserves newer staged view use stamps with fetch_max.
Upload105 UPLOAD_BATCH reuses ordinary send vectors and validates sorted
disjoint copies once, preserving fallback for overlaps. If submission time
worsens compare this off first (extra sort on failed proof). No graphics,
upscaler, pacing, worker count or FG changes. Rolling low capture armed once
on upgrade for the user's manual run. FSR trial remains off.

Fork pass Dec 21, selective review, no bulk merge. Ideas adapted locally from
skuza-oss/vodka a389ba2b (PengVIn 92932246), a39824e1 (fantastic-candy
60dae478), and recompdev/tequila 8451a731 (keep exact timestamps here).
VODKA da4549a7, Tequila 109f766b, VGLALALA/vodka-rdna d1d41b3c (802c39c0
tight-budget geometry), larp-more-better 82a3657a (camera/FG), XSEmu 9f9e1112.
Darner git.gtahub.st/TrustNo1/Darner bb5fbbd targets older Windows, host 26300.
Also surveyed available heads for Clancy, Allan, ReVIctory-RU, PengVIn,
Leila, NVIctory, GIMZZY mirror and victory-bogdy. No verified live history
from Radicle, gamingwithhomie/larp, VIctory, Foxhound or Mandy.

Passed cargo check --locked --offline -p larp -j 4, isolated copy planner,
level tracking and frame clock tests on/off, layout comparisons, Windows PS
parse, 16 toggle combinations and 384 legacy flag checks with copied settings.
Existing GPU suite scratch_words blocker unchanged. Hardware validation pending.

## Batch 106 (Dec 21) - automatic pacing comparison after ReBAR restored

ReBAR went from GPU_UPLOAD available to unavailable across the Dec 19 CPU
swap on identical 67698f9d binaries. Now back. Same 17cad2c5 before/after
132822 vs 140830 at 7k+ draws: medians of five-second samples 26.85 vs 29.1
FPS, small_send 6.60 vs 0.73 ms, prep 9.30 vs 3.45 ms. Player felt a big
improvement. Use the restored path as baseline. Verify actual startup log,
not just LARP_FED_DIRECT request. Launcher checks startup for fallback.
No more timed route chores. User prefers ordinary play.

City test Local106 (LARP_SQ_LOCAL_FOUND) keeps first 64 descriptor found bits
local with larger slots still in the bitmap. Default on. Pace106 once
(LARP_SQ_PACE_COMPARE) compares the pre-tick Reflex wait with skipping it,
preserving markers. No FG or training during comparison. Eight eligible
seconds per block, ABBA four times, first two excluded per block, returns
to normal after 128 eligible seconds. Bypass expires without fresh presents.
Launcher summary weights each 1k draw bin by lesser exposure, 4 samples each
minimum and 12 seconds overlap overall. Compare sample=true rows, sustained
dips and player feedback, not just FPS. No direct input latency measurement.
One rolling low capture after upgrade, graphics unchanged, optional FSR trial
separate and off. Do not enable FG by default. Check 106 in-game logs next.

Passed cargo check --locked --offline -p larp -j 4, isolated pacing and
bitmap equivalence tests, launcher PS parse, legacy flags, copied settings,
FG exclusion, profile/compare reset, synthetic summary and both actual
ReBAR logs. GPU suite scratch_words issue from prior batches still open.

## Batch 107 (Dec 21, based on 1d08e9a7)
106 direct uploads verified, 33.2 base FPS in active samples, one 14.2s dip
at ~95% GPU busy. Keep normal Reflex and graphics. Finish107 reuses a valid
table borrow. Place107 skips scratch for unmodified lists. Disable both and
leave FG off to compare with 106. Existing manual setup gets a single FSR
2x trial with rolling low capture. Persistent FG remains off. Compare base
FPS and responsiveness on ordinary play. No in-game 107 results yet.
Passed cargo check --offline -p larp and copied-settings launcher tests for
four flag combinations, FSR selection, profiling and one-shot reset.

## Batch 108 (Dec 21, based on c8f7be77cd45)
162236 run, FG off at 16:28:18-21 Pacific, highway minimum 23.1 FPS,
peak 12233 draws/frame. Five-second host window 24.1 FPS, 88% GPU busy,
8 ms prep. Whole-session CPU samples led by stage_lists. FSR ghosted,
MVFG rejected, Ditto unavailable. No automatic FG trial. Normal Reflex.
Reset108 skips unbound table resets and discarded box trims. Record108
shortcuts equal whole transient records under existing fast carry guards.
Both can be switched off. One rolling low profile for manual settings.
cargo check --locked --offline -p larp -j 4 passed. Copied launcher settings
passed all switch pairs and one-shot reset. GPU lib test build blocked by
two stale scratch_words hardware tests. With those temporarily excluded in
test copy only, draw:: passed 23, ignored 2 both on and off. No FPS claim
until measured. Compare 9k+ draw windows with 107 FG-off mean 25.65 FPS.

## Batch 109 (Dec 21, based on 1bf777cebd87)
108 native 9k+ draw samples averaged 26.34 FPS, 31.83% below 25.
Texture drain and mip recording medians rose from 0.49/0.43 to 0.81/0.79 ms
in slower samples. These are all-thread times. Index109 starts indexing after
64 unique textures. Set109 keeps first-seen order. Upload109 and Barrier109
reuse empty storage, Range109 checks exact records in 32-entry masks on
stable transient fills only. Probe109 logs peak mip sizes and lock waits
per 4096 submissions. Look for Batch 109 in the play log. All six on.
Handoff109 (8 bounded lock attempts) and Mesh109 (local trailing mesh
output specialization with ABI check and PSO fallback) experimental, off.
No new queue ordering. City test has eight switches. Manual upgrade arms
one rolling low profile, normal Reflex unchanged, FG and trial off.
cargo check --locked --offline -p larp -j 4 passed. Launcher copied-settings
test all 256 combinations and one-shot reset passed. Extracted loop tests
4386 descriptor cases and 20513 mip operations. draw:: and pipeline::manifest::
38 passed / 2 ignored each on/off in test copy excluding the two stale
scratch_words hardware tests only. Two existing mesh tests passed, no
hardware validation of specialization or gameplay measurements yet.

## Batch 110 (based on fb6fcdbc37fa)
109 ordinary play only. The largest batch (3688) preceded first base FPS
by 19s. No highway win established. Warn about shader warm-up on updates.
City test switches default on. Retire110 keeps all owners in a single
retirement for 8+ uploads. Mips110 recycles bounded pointer maps. Root110
indexes larger table sets, Bytes110 masks low byte slots on retake. Lock110
reports cumulative acquisition counts, total/max nanoseconds and >=100us
on direct, deferred, own and settle. Probe109 adds 256-drain mip windows.
Manual setup arms one rolling profile, FG off, existing picture unchanged.
Check route logs and correlate mip windows with normal driving. No timed run.
Passed cargo check --locked --offline -p larp -j 4 and 32 copied settings
combinations with reset. GPU subset 41 passed, 2 ignored each on/off incl.
first-slot and retirement lifetime tests. Excluded two obsolete scratch_words
hardware tests only in temporary copy, restored. No live FPS results yet.

## Batch 111 (based on 2238a1d2bb09)
110 21:03 event was explosions, not a highway reference. No lock bottleneck.
Manual City test defaults on, one rolling low profile, FG off, graphics kept.
Warn about shader warm-up. Async111 uses an idle helper with no backlog,
Steal111 works from the back before waiting. Upload order stays unchanged.
Fold111 suppresses adjacent matching writes, Stream111 removes temporary
copy lists, Tail111 checks the last destination, Shape111 caches one exact
shape per thread. Check texture window pending/handed/folded and mip
skipped_mips. Disable Async/Steal if hitching or Fold if visual problems.
Direct111 and Once111 adapted from GPL VODKA with tests:
https://github.com/skuza-oss/vodka/commit/7971c019
https://github.com/skuza-oss/vodka/commit/3377e4e9
Reviewed VODKA da4549a7, RDNA db1ed58b, Tequila d2f9bf17, larp-more-better
82a3657a. Darner shader option 128 separate. Radicle, Foxhound, Mandy and
gamingwithhomie not verified. No measured FPS claim before ordinary play.
cargo check --locked --offline -p larp -j 4 passed. 256 launcher combinations
and copied settings reset passed. GPU subset 54 pass/2 ignored, storage 2
pass in each mode. Excluded two stale scratch_words hardware tests from
test copy only, restored. No GPU play or hardware concurrency validation.

## Batch 112 (Dec 23, Claude) - setting up another PC, Check my PC, Tune for my PC

Reviewed Astra's Batches 99-106 (Windows clippy clean). Astra's 107-111 came later from the user's PC as branch
astra-local (1a4b1562) and were merged after this. The "Squeegeeta Trainer 0.3" (Mods tab) is not in this repo: it
lives in %LOCALAPPDATA%\SqueegeetaTrainer (its launcher\Shortcuts.ps1 makes the SqueeGTA VI shortcuts).

- scripts/SetupCheck.ps1 (dot-sourced by the launcher and the setup): Get-SqHardware (registry for VRAM past WMI's 4 GB,
  nvidia-smi for name, VRAM, driver and BAR1 total: > 256 MiB = Resizable BAR on), Get-SqChecks (Windows build, 24H2 for
  GPU_UPLOAD; HAGS; power plan; AVX2 (larp is x86-64-v3); RAM; card; ReBAR; Git, Rust, VS C++ tools via vswhere; winget;
  disk; game exe and its BLAKE3 via `larp.exe inspect` against b99f876b...; larp runtime; larp.exe; NVIDIA shader heap
  profile (setting NvProfile1); shortcut), Invoke-SqFix (winget installs, else signed or SHA-256-checked installers;
  HAGS via an elevated registry set; nv-profile; game path; runtime export/import; shortcut), Get-SqTuning (GPU tier by
  name/VRAM, CPU tier: 'mid' is the 5800X3D the defaults were measured on, 'high' only Zen 4/5 X3D, 12-16 core parts,
  Intel's top tiers or 24+ threads; Series X only when both are high).
- scripts/Setup-Squeegeeta.ps1: new-PC bootstrap (Git, clone into %USERPROFILE%\Squeegeeta, Rust, Build Tools, game
  path, runtime import, shortcut, report, launcher). docs/setup-new-pc.md has the three-line start.
- Launcher: bottom row Play, Save, Check my PC, Tune for my PC, Update + reload, Zip last run. Shader fix and Shortcut
  became Check my PC fixes; Optimize PC was the Optimized build row's "Record again". Texture streaming adds 10 GB
  (24 GB+ cards; the pager's arena is 16 GB). Get-LarpRuntime explains the missing runtime: gamingwithhomie/larp
  (larpcity/larp) was taken down 2026-12-15 (XSEmu's catalog), so a new PC needs Export/Import runtime.
- All three scripts parse in PowerShell 7.7 (pwsh from packages.microsoft.com) and pass psb.py; tuning tested on four
  hardware mocks. Not run on Windows: the registry, nvidia-smi, winget and WinForms parts are untested.
- The Trainer's Mods error (ExtractToFile access denied on packages\Living\...\payload\install.ps1) was Bitdefender
  quarantining pictoe/vice-living's install.ps1 (CMD:Heur.BZC.PZQ.Pantera, heuristic). The repo's install.ps1 (146
  lines) only copies the mod's files with hash checks and edits two mod scripts with backups: likely a false positive.
  The mod's .asi and ViceLivingPhone.exe are unaudited native code either way.
- RTX 50 (Blackwell): Clancy dc046a0 ported for the friend's RTX 50: after the depth of field temporal resolve's dispatch
  (CS_SceneColorTemporalResolveDualOutputDOFAware, c89f7bd38af4f529) on native Windows NVIDIA Blackwell, a global
  barrier compute UAV -> all shading SRV (barriers::Wait::BlackwellDofAfter, draw.rs native_nvidia_blackwell, uses
  Host::is_nvidia_blackwell; LARP_BLACKWELL_DOF_BARRIER=0 off). No effect on the RTX 3080. Windows clippy clean.

## Batch 113 (Dec 23, Claude) - fewer antivirus triggers, one folder, repo cleanup

- One folder: launcher data and larp's data/cache/runtime in `squeegeeta-data` beside the repository
  (SetupCheck.ps1 Get-SqDataRoot; launcher\ and larp\). Move-SqLegacyData moves %LOCALAPPDATA%\squeegeeta and
  %LOCALAPPDATA%\squeegeeta-test\larp there once (rename on one drive, robocopy /MOVE /XO across drives after a free
  space check), leaves a junction at each old path (the Trainer and Test-Fork-era paths keep working), and a move that
  cannot be done leaves that folder in use for the session. Tested with pwsh on temp folders (same-drive path only).
  VODKA/GIMZZY copies under launcher\. PGO's profile path moves: one full rebuild after the update.
- Launcher start without `-WindowStyle Hidden -ExecutionPolicy Bypass`: Set-SqScriptPolicy sets CurrentUser
  RemoteSigned (bypass kept only where a machine policy blocks it); the shortcut starts minimized (WindowStyle 7).
  Check my PC: PowerShell scripts row (fix execpolicy) and an Antivirus row (Security Center's products) naming the
  two exceptions to add (the Squeegeeta folder and the game folder).
- larp-loader driver_threads: the title threads' per-thread CPU report (opening and keeping every thread) only with
  LARP_THREAD_REPORT=1 or LARP_PROFILE; the driver compiler threads are still found and lowered. LARP_THREAD_REPORT is
  runtime-only in the warm manifest.
- Repo cleanup: removed upstream .github (Radicle mirror every 6 h, stale-issue job daily, CI on branches we do not
  use), linux/ and the Nix files, CONTRIBUTING/SECURITY, scripts/Test-Fork.ps1; README rewritten for Squeegeeta, larp's
  own README kept as docs/larp-README.md; game-path.txt ignored.
- Found: shaders/replace/*.hlsl (upstream larp's replacement shaders, decompiled from the game's programs and edited)
  are in this public repository and build.rs compiles them into target/shader-replace with dxc; the launcher points
  LARP_SHADER_REPLACE at the old runtime's pack instead. The rest of the runtime is redistributable DLLs (Agility SDK,
  DLSS, SDL3, FSR): fetching those from their publishers (pins and hashes as XSEmu's catalog.json) plus our own
  compiled shaders would remove Export/Import runtime. Not done yet.
- Trainer (still outside the repo, %LOCALAPPDATA%\SqueegeetaTrainer): copying mod files itself instead of extracting
  and running install.ps1 waits for its code.

## Batch 114 (Dec 23, Claude) - the Trainer in the repository, from the repository

User pushed the Trainer's scripts (7cf35035, trainer/). The first one-folder move ran on the user's PC: 30.7 GB from
%LOCALAPPDATA%\squeegeeta-test\larp to D:\GTA6\Squeegeeta\squeegeeta-data\larp took long enough to look stuck.

- Move-SqLegacyData: robocopy in the background with "x of y GB, about n min left" every 4 s in the move window.
  Third move: %LOCALAPPDATA%\SqueegeetaTrainer -> squeegeeta-data\trainer (junction left).
- Trainer runs from repo trainer\ (Trainer.ps1 finds the repository as its parent, the game through game-path.txt via
  SetupCheck's Get-SqGameExe, its data via Get-SqDataRoot with the old folders as fallback). Patches updated for the
  current launcher: SetupCheck dot-sourced from $here\scripts, $home_ = squeegeeta-data\trainer (else the old folder),
  pgo from squeegeeta-data\launcher\pgo, the Squeegeeta.lnk patch only when present. `Trainer.ps1 -CheckOnly` with the
  game check stubbed passes in pwsh. Trainer.generated.ps1 and the launcher-menu.json copy are git-ignored outputs.
- trainer/Shortcuts.ps1: no -WindowStyle Hidden / -ExecutionPolicy Bypass (CurrentUser RemoteSigned set; bypass only
  where policy blocks it), minimized window. The launcher remakes both SqueeGTA VI shortcuts at start when the Trainer
  one still points into %LOCALAPPDATA%\SqueegeetaTrainer\launcher or carries WindowStyle Hidden. Check my PC's
  shortcut fix uses repo trainer\Shortcuts.ps1.
- trainer/Mods.ps1 Expand-ModZip: scripts and programs (ps1, cmd, bat, vbs, js, wsf, lnk, msi, reg, exe) are never
  unpacked (Copy-ModTree never deployed them); an access-denied unpack says the antivirus blocked which file.
  Note: Copy-ModTree has always skipped .exe, so Vice Living's ViceLivingPhone.exe (its phone host) is not deployed;
  the phone apps may need it.
- Batch 114b (first Check my PC on the user's PC): the script policy row read "Allowed (Bypass)" from this process's
  own -ExecutionPolicy Bypass (an old shortcut started it), so the shortcuts the launcher remade had no bypass flag and
  CurrentUser was never set: they could not start on a Restricted PC. Get-SqScriptPolicy now reads the policy a new
  PowerShell starts under (MachinePolicy, UserPolicy, CurrentUser, LocalMachine; default Restricted); Shortcuts.ps1 the
  same; the launcher sets CurrentUser RemoteSigned at start (when the Trainer shortcut exists) and remakes the
  shortcuts with the flag where a policy forbids it. User told to run Set-ExecutionPolicy -Scope CurrentUser
  RemoteSigned once. OS name: the registry's "Windows 10" ProductName shown as Windows 11 from build 22000.

## Batch 115 (Dec 23, Claude) - the Trainer's mod setup on any PC, launcher parity

Running the Trainer's own Sync-Mods on the user's PC (read for diagnosis, not a fix): VISE, Living (v1.18), Cars and
Weather installed once scripts were no longer unpacked; Camera failed. Fixes, all in the Trainer's code:
- Camera: vcvars64.bat calls vswhere.exe by name and Build Tools do not put Visual Studio\Installer on PATH
  (BuildCamera.cmd adds it); Windows PowerShell 5.1 under ErrorActionPreference Stop turned that stderr line into a
  terminating error through `> log 2>&1` (the build runs through cmd.exe /c with cmd's own redirection now, git under
  Continue, judged by exit codes). Exit codes 2/3 (no VS C++ tools) say to use Check my PC > Install missing software.
- Vice Living's phone host mods\ViceLiving\phone\ViceLivingPhone.exe was never deployed (Copy-ModTree has skipped every
  .exe since the Trainer began): allowed by exact path ($script:allowedPrograms), nothing else. Packages carry
  layout=2; older records are unpacked again once. WebView2 (the phone host draws with it) checked after setup
  (Runtime.ps1 Test-WebView2) with a link to Microsoft's download.
- Parity: the Trainer checks for updates when it opens (Trainer.ps1, 15 s fetch, fast-forward only, then itself again
  with -NoUpdate; the note reaches the window's foot), keeps Update + reload (reopens Trainer.ps1) and adds Trainer
  files as an extra button. Patches stay single-line so a CRLF checkout matches (tested both ways in pwsh).
- Batch 115b: Mods > "Uninstall mods" (Mods.ps1 Remove-Mods): the five mods' .asi and data folders, Leonida Undead's
  mods, VISE and livingbin's plugins/scripts/profiles go to backups\mods-<time>; packages\ and mod-error.txt are
  deleted; saves, settings, mods.json, livingbin\larp.exe and the ViceMenu trainer stay. Labels go back to
  "Not installed". Tested on a mock folder in pwsh. For testing the setup as on a new PC.
- Batch 115c: Check my PC: Antivirus row a warning when a non-Microsoft antivirus is installed; two rows with the
  exact exception folders and what each holds (Get-SqExceptionFolders: the folder holding repo and data, the game's
  folder); an "Antivirus exceptions" button (Invoke-SqFix antivirus) shows Get-SqAntivirusHelp (what may be flagged:
  larp.exe, the scripts, ViceHook/.asi/VISE/ViceLivingPhone.exe; Bitdefender and Windows Security steps) and puts both
  paths on the clipboard. Setup-Squeegeeta prints the same text. The Trainer inherits it (generated from the launcher).
- Batch 115d (first Trainer play with mods on the user's PC): ViceHook 0.30.0 loaded all of them (ViceLiving,
  PersistentCars, DynamicWeatherSeasons, SimpleCamera, ViceMenu, ViceLua/ViceLuau; VISE up, Living's checks passed,
  WebView2 present). The phone apps stayed blank: ViceLivingPhone.log "cannot read sdk\vl-phone.js": the 115 unpack
  filter skipped .js, which the phone pages need. .js no longer skipped (only what Windows runs: ps1, psm1, cmd, bat,
  vbs, wsf, lnk, msi, reg, exe); package layout 3, so Play re-unpacks once. ViceHook.log also says ViceHook v0.31.0
  is out (installed 0.30.0): the Trainer's Install-Menu only installs it when missing; no update path yet.
- Batch 115e (user: the first Trainer drive felt sluggish at ~30 fps): nothing extra ran (no profile, no A/B, frame
  generation off, thread report off; same settings as the regular launcher). Frames the same (median 32.6 ms) but less
  even: frame-to-frame change p95 14.8 ms against 10.4 / 12.0 / 12.6 in the last three regular runs (only 32 five-second
  lines, so indicative). ViceHook draws in its own topmost window over the borderless game, always present, which
  takes the game off Windows' direct path (composited: a frame more of delay, less even pacing). Runtime.ps1
  Set-ViceHookInFrame writes ViceHook.ini [overlay] in_frame=1 (ViceHook's own option since 0.14.0: menus drawn into
  the game's picture; falls back to its window when it sees no frames for 2 s) unless the file sets in_frame itself;
  run at each Trainer Play (mods\ and undead\mods\). Not measured yet.
- Batch 116 (Dec 23): **Wasteland**, our own zombie mode (user's own use): trainer\wasteland\main.lua (ViceMenu Lua,
  min ViceHook 0.31.0). Its own session and save copy (wasteland\data, like Zombie mode's undead\data). Runtime.ps1
  Set-WastelandSession swaps in ViceMenu settings for it (weather 5 heavy fog held, traffic/peds 0, no cops, trains,
  boats, never wanted) over ViceMenu.story.ini, parks DynamicWeatherSeasons.asi, deploys mods\scripts\Wasteland; off
  restores all three (round trip tested byte for byte). The mod: density 0 every frame; zombies spawned 40-65 m out
  from Leonida Undead's three models with its setup (combat attributes 7/23/43, no ragdoll, go-to then combat at 7 m),
  caps by density/day/night, despawn at 140 m or stuck; a dog (npc library, friend) that fights zombies within 14 m;
  days (dawn) and kills in vh.store. Tested in lua5.4 against a stubbed vh, not yet in game. Install-Menu now updates
  ViceHook (Update-Menu, at most every 12 h, same checks, non-blocking; vicehook-update.txt says what happened).
  Not done: ambient peds already present at load (Lua can't list peds), city ambience audio, doors, mission markers.
- Batch 116b: Wasteland holds the clock at 19:00 (dusk) by default (SET_CLOCK_TIME + PAUSE_CLOCK, released on unload or by menu > Time); caps and runner share per phase (day / dusk / night); with the clock held a day survived is 30 minutes alive.
- Batch 117 (Dec 23, user: no "psycho", breaks between waves, loot, safehouses; document what we can reach).
  Wasteland 0.3: calm 3 min (3 stragglers; 3 supply crates per calm, ammo crate or medical box with a map marker,
  E / A to search: ammo +2 magazines per weapon, 35% a weapon, or full health), 30 s warning, horde 4 min (+10%
  runners). Safehouses: the session's start point plus 2 claimed from the menu; no spawns within 70 m, heal inside,
  zombies turned away there in a calm only (a horde can break in). Menu: claim/give up, skip to the next horde.
  WastelandCore.asi (trainer\wasteland\WastelandCore.cpp, no ViceHook SDK: scriptRegister/scriptWait/getGameBase by
  GetProcAddress) locks both leads' criminal profile with Leonida Undead's four functions, byte-checked; no unlock on
  unload (unsafe there; the save is Wasteland's own). Built by the Trainer (Get-WastelandCore, BuildWasteland.cmd) only
  for Wasteland sessions; MSVC build checked on the user's PC (150 KB, exit 0), MinGW here. Lua tested 10 simulated
  minutes against a stub. docs/integration-reference.md (the four ways in, by area, with status) and
  docs/game-functions.md (all 6,868 Lua-callable natives, generated from ViceHook's luanatives.h, CC BY 4.0 names).
- Batch 117b (user: cars driving at the start killed the immersion): the density settings stop new traffic, not the cars and people the save loads with. Wasteland 0.4 sweeps a 41-point grid out to 160 m with VEHICLE::GET_CLOSEST_VEHICLE (pos, 30 m, model 0, flags 127) and PED::GET_CLOSEST_PED (out buffer entity): a vehicle with a driver that isn't the player, or moving, goes with its driver; a human that isn't the player, the dog or a mission entity (zombies) goes. Whole grid each frame for the first 120 frames (and after a respawn), then 12 points every 500 ms; ViceHook.log gets a count every 30 s. Flags 127 and the GET_CLOSEST_PED booleans follow GTA V and are untested in this build: the log line says whether it finds anything. Also: 20.7 ms/frame warning only once at load (first spawns). Morality lock worked (Lucia -78.0, Jason -20.5 held).
- Batch 117c (user: still cars; the dog attacked them getting out of the car; FPS counter off in the Trainer; HUD over the health bar). Log: sweep cleared 0 cars, 1 person: flags 127 were wrong; 70 is what ViceMenu (menu.cpp) and Kerosene (tested 2026-11-30) pass, 0 as a fallback (Simple Camera tries both); GET_CLOSEST_PED's last four booleans false as ViceMenu. Sweep starts 1 s after the player exists (the closest-queries fault while loading, Kerosene). The dog rebuilt on Vice Living's pets.cpp: mission entity, invincible, events blocked, shielded from and put in the player's relationship group, FLOCK tuning 44/32/74 and config flag 154, rides hidden attached to the player's car (the game won't seat animals) and is put beside them on exit, back when 35 m off; npc library dropped. HUD at the top centre. Trainer: Overlay default off (patched default, and set off when settings.json is first copied from the launcher).
- Batch 117d (user: still a bunch of cars; Jason comes when phoned, in a car; the look is great but should rotate to a lighter gloom). Log: the Lua grid sweep cleared 0-1 per 30 s. The clearing moved to WastelandCore.asi, ported from Leonida Undead's sweep: ViceHook's worldGetAll (VH_WORLD_VEHICLES/PEDS; misses traffic without a script handle, cpp-world.md), the item-set entities-near-point query (600 m cars, 300 m people; argument order found at run time as Leonida), and GET_PED_NEARBY_VEHICLES/PEDS read from the game's array (Kerosene's layout) for the player and up to 24 found peds. Occupied or player-free cars go with occupants, people on foot go; mission entities and population type 7 stay; parked empty cars stay. Every 150 ms for 20 s from 1 s after the player exists, then every 500 ms; a fault turns the sweep off (MSVC __try). Natives by ViceHook's nativeInit/nativePush64/nativeCall; all 27 ids checked against natives.txt (SET_ENTITY_COORDS is 0xF9F5FD94F97BC258 here, not GTA V's). The other lead (VI_GET_SECONDARY_PLAYER_PED, as ViceMenu) within 250 m and above -100 m is put at z -180 frozen (the game keeps the absent lead below -100, per ViceMenu's switch code) and its car deleted. Weather: ViceMenu holdWeather 0 in Wasteland; Lua holds it with ViceMenu's SET_WEATHER_TYPE(joaat, T,T,T,0,T,F): am_fog 12 min, then am_misty_au/fog/am_drizzle 8 min, toasts at the switch; menu: rotate, heavy fog only, lighter only. Lua sweep removed (the 20-26 ms frame warnings at load were likely it).
- Batch 117e (user: a car still seen now and then; zombies act like people; a pause menu with the mode's own options). Sweep radius 1,500 m cars / 500 m people (Leonida's cars figure). Voices: 12 groans, 5 yells, a siren, made from nothing by trainer/wasteland/tools/make_sounds.py (glottal pulse with jitter, shimmer and fry through three drifting formants, breath through the tract, tanh drive; spectrograms checked: harmonic stacks with formant bands, not hiss after a first try that was mostly noise); Leonida's own voices aren't in its release and have no stated source, so not copied. vh.audio.play_at from each zombie, at most 10 at once (ViceHook allows 16 per mod), a yell 40% under 5 m. Walkers SET_PED_MOVE_RATE_OVERRIDE 0.78 every frame, runners 1.1. Gait: GTA VI has emotional presets (_REQUEST_PED_EMOTIONAL_PRESET, _PED_EMOTIONAL_PRESET_LOCO_MOTION) with unknown names: the first zombie tries injuredextreme, drunkextreme, semiconscious ... (also with ep_ and emotional_preset_ prefixes, after the face@face_human@gen_male@moods@base clip names) and ViceHook.log says which loads. Pause menu in Lua: F3 or View held 0.6 s, MISC::SET_TIME_SCALE 0, vh.draw.blur, input blocked; tabs Loadout/Vehicle/Character/Dog/World/Safehouses/Stats; timers (horde, weather, day) shifted by the time it was open; loops paused while open. Spawned vehicles are mission entities so the sweep leaves them. Simulated against the stub (tabs, choices, kit equip, pause of timers).
- Batch 118 (Dec 23, user: stop brute-forcing; three launchers; Trainer graphics for mods; story mode left alone). The 0.6-0.7 street sweep (three searches out to 1.5 km twice a second) is gone, likely the hitching. Wasteland's empty city comes from the engine's population hooks (LARP_CROWD_DENSITY/LARP_TRAFFIC_DENSITY, crates/larp-hle/src/population.rs, clamp 0..1.5): 0 for a Wasteland session (Runtime.ps1 Get-SessionGraphics); ViceMenu traffic/peds and the Lua per-frame density calls dropped. WastelandCore.asi: the morality lock and the other lead sent below the map, checked once a second. Launchers: SqueeGTA VI unchanged; the Trainer without Zombie mode or Wasteland, tabs Trainer, Mods, Engine (the launcher's Play page renamed), opening on Trainer; SqueeGTA VI Wasteland = trainer\Wasteland.ps1 -> Trainer.ps1 -Wasteland (SQ_WASTELAND=1): Wasteland.generated.ps1, wasteland-settings.json (starts as the Trainer's), tabs Wasteland, Trainer, Engine, no Mods tab (mods set up in the Trainer), first run copies the Trainer shortcut as SqueeGTA VI Wasteland.lnk. Wasteland tab (WastelandPanel.ps1 -> wasteland-mode.json -> settings.txt read by main.lua at load: density, toughness, voices, calm, horde, crates, time, weather, pet, kit, reset for one launch). Progress (store.json) kept in trainer\wasteland\store.json between sessions. Trainer graphics: Get-SessionGraphics with the trainer on and any mod on (Mods tab 'With mods on: Lighter', default): Quality3 quality for ultraquality/dlaa, Crowd and Traffic at most 0.7, GameDetail2 lighter; trainer alone: none. For that launch only: Start-Game changes $s and the patched Save-Settings writes the player's values when saving that object (reference check). Tested: patcher both modes, session round trip with settings and progress, profile cases, Lua with settings in the stub.
- Batch 118b (user's screenshot: the Wasteland launcher showed no Wasteland, Trainer or Engine tab). TabPages.Insert drops a page before the window is shown (checked in WinForms on the user's PC: Insert left Picture, Quality; Clear + AddRange gave Wasteland, Trainer, Engine, Picture, Quality): tabs are rebuilt in order. Wasteland: the start button is 'Wasteland'; the Wasteland tab holds the mode's settings and then the mods' (ModPanel on the same page, its graphics choice hidden: always the lighter profile); the Trainer tab keeps the Trainer with a Wasteland section (WastelandTrainer.ps1: start at the save's place or safehouse 1, the safehouses listed from wasteland\store.json and a Clear button, start invincible), in wasteland-mode.json -> settings.txt (start, godStart).
- Batch 118c (user's screenshot: the F3 menu hard to read; a controller combo). ViceHook colours are 0xRRGGBBAA (lua-drawing.md); the menu and HUD used 0xAARRGGBB (grey came out pink and half see-through, the backdrop invisible). Menu redrawn: solid dark panel, white text, tabs in two rows of four, chosen tab and row as solid red bars, a help line per row (kits list their weapons), hints for the pad in use (vh.pad().kind) or the keyboard. Opens with F3, View held, or LB + RB + d-pad down (not right: RB + right is ViceMenu's, LB + right the camera's). Layout checked by rendering the stub's draw calls.
- Batch 119 (Dec 23, user: a purpose: start, goals in order, an end, hordes going ham by the end; one bus drove by; only useful markers). Runs (main.lua 0.9): STARTS (6 towns), ENDS (VCIA, Mile Zero Air Station, Corsair Key, Bonanza) and goals from places.lua (tools/make_places.py from ViceHook's menu/placelist.h: 50 towns, 175 gas stations, 578 shops, 66 points of interest, 44 properties; names are generic, no hospitals/police/gun shops to tell apart). Goals spaced along the start-end line (nearest place of the kind to a point near it, 700 m apart), kinds gas/shop/poi/shop/gas/property; done by staying within 35-45 m for 25-75 s (paused when away), which counts as a horde; each raises the threat (cap x1+0.3 per goal, runners +6 %, calm -20 s); the evacuation (60 m, 180 s) x2.2 and 45 % runners; caps limited 18/28/40 by density. Start: placeAt (400 m up, frozen, ground probed until loaded). Run kept in vh.store; a new run on the tab's one-shot newRun, F3 > Run, or when none/won; safehouses restart from the run's start. Objective line via vh.hud.objective with distance; goal marker 'objective' gold, evacuation green, crates 'friendly'. Stray scripted traffic (a bus): GET_CLOSEST_VEHICLE 150 m every 2 s, occupied and not a mission entity -> deleted. The game's own map icons (shops etc.) are not hidden yet: no way found (vh.map_sprite_swap would need our own blank texture dictionary). Simulated a whole run (3 goals + evacuation) against the stub, with paused functions resumed.
- Batch 119b (user: the starting loadout in the run settings, no trainer needed; helpful things at goals: rare cars, dirt bikes). The run section has kit, starting ammo (kit's / full / infinite) and starting vehicle (sanchez, blazer4, rebel, kamacho, wastelander), applied when a run starts (Endless survival: kit each session). Goal rewards (rewards=1): a vehicle beside the player, mission entity, light-blue marker for 90 s, from four tiers by goal position (bikes/quads; bandito, outlaw, wastelander, dominatorbuggy; riot, stockade, patriot3, ridgway, zombieb; apc, zorrusso, emerus, thrax; rhino left out), and pistol/shotgun/SMG/rifle by tier. All model names checked against ViceHook's spawn list; a 4-goal run simulated.
- Batch 119c (user: spawned in the air and fell; pop-ups about mods; hordes already around that can be drawn; tabs cluttered). placeAt: invincible, held at 150 m, REQUEST_COLLISION_AT_COORD each 150 ms, placed when two probes in a row agree (up to 24 s), invincible 8 s more. Pop-ups were ViceMenu's 'Saving with mods on' at each autosave (saveWarning 0 in the Wasteland ViceMenu values), ViceHook's update check (Set-ViceHookQuiet: [updates] check=0; the launcher's Update-Menu keeps it current) and a one-time 'takes 5.7 ms' note; the safehouse toast now only on entering. The gait test found 'injuredextreme' in game (ViceHook.log): every zombie gets it. Lurkers: packs of 3-5 at 55-110 m, TASK_WANDER_IN_AREA 7 m, kept at 6/10/14 by density (apart from the wave count), woken by the player within 20 m, IS_PED_SHOOTING within 60 m, or a health drop; the pack within 15 m wakes together with a yell; gone past 160 m. Wasteland launcher tabs: Wasteland, Mods, Trainer, Engine (mods on their own tab).
- Batch 119d (user: zombies hit with a car don't fall; they ride on the hood). Zombies stay unable to ragdoll (body shots don't drop them); while the player drives over 4 m/s, a zombie within 8 m touching the car (IS_ENTITY_TOUCHING_ENTITY) gets SET_PED_CAN_RAGDOLL true + CLEAR_RAGDOLL_BLOCKING_FLAGS for 2.5 s, an impulse away from the car by speed (APPLY_FORCE_TO_ENTITY type 1, up to 40, a third upwards) and speed x 12 damage (APPLY_DAMAGE_TO_PED); a lurker hit wakes its pack. No SET_PED_TO_RAGDOLL in this build's table. Simulated. Queued (agreed in chat, not built): goal objects at ground level with hold-to-use, the wreck rule (cars not yours undriveable), Slim Jim and key cloner items, own fuel meter, two-plan steps, free aim for Wasteland, separate Wasteland mod choices (Persistent Cars off).
- Batch 119e (user: my car still spawns beside me; the loadout didn't come; the dog as the first goal's reward; extraction-style runs; free aim without lock-on even when hip-firing). Runs last one session: a new run at every load, none kept; stats reset at the run's start; dying ends it (runsLost, 'YOU DIED', a new run 6 s later); F3 > Run: give up and start a new one. With a kit chosen, carried weapons are removed first (_REMOVE_PED_WEAPONS_OF_TYPE classes 3,2,1,4,0,5, as Leonida) - the loadout didn't come before because the run carried on (it was only given to a new run). The dog appears at the first goal done (endless: at the start). An empty mission-entity car within 40 m not tagged Wasteland (the character's own car, Persistent Cars' kept cars) is deleted by the 2 s check; Wasteland has its own mod choices (wasteland-mods.json, first the Trainer's with Cars off). Free aim: PLAYER::SET_PLAYER_TARGETING_MODE(3, true) every 10 s (3 is free aim in GTA V's numbering; not documented for VI; logged once). The game's own menu settings are in binary storage files (storage/GA4xx_*), not editable. Simulated: a run, a death, a new run won.
- Batch 119f (user: hitching hard; cars at hand with a key cloner make it easy; make found cars empty or nearly). Play log: frames median ~27 ms but ~200 ms frames 2-3 times every 5 s (99th percentile 205-216 ms). Removed both GET_CLOSEST_VEHICLE searches (40 m and 150 m, every 2 s, the likely stall; the stray-bus and kept-car checks go with them); lurking packs build one zombie per 1.2 s tick at the same spot instead of 3-5 at once; every part of the 500 ms loop and both spawners timed, over 15 ms named in ViceHook.log ('Wasteland: slow: X took N ms', once a minute each). Fuel (the game exposes none): decided when the player first uses a vehicle (Wasteland-owned 100, else 70 % empty, else 5-20 %), 1 % per 60 m, at 0 SET_VEHICLE_ENGINE_ON false + SET_VEHICLE_UNDRIVEABLE; jerry cans +40 % (F3 > Loadout), 2 at the start, 2 per fuel goal, 50 % in ammo crates; FUEL and JERRY CANS on the HUD while driving. No save editing needed for the key cloner: cloned cars have no fuel.
- Batch 119g (user: still hitching every ~5 s; fuel rarer; car alarms should draw a horde). The per-part timing showed the mod's loop at most 16-31 ms (the first pack 157 ms at load), yet ~200 ms frames kept coming; across 16 Trainer/Wasteland play logs the freezes (5-s lines with a 99th percentile over 150 ms) were 0-1 a session through 22:24 with crowds and traffic already 0 (so not the engine's population), then 8 and 19 from 22:39 (0.13): the new periodic call was SET_PLAYER_TARGETING_MODE every 10 s, likely reloading the control settings in the game's frame. Now set once (load, respawn, menu close). Fuel: 80 % empty, 17 % 1-6 %, 3 % 15-25 %. Car alarms: 1.5 s after the player gets into a car not Wasteland's, IS_VEHICLE_ALARM_ACTIVATED -> lurkers within 150 m woken and the run threat counts as a horde for 45 s. Not yet confirmed in game that the freezes are gone.
- Batch 119h (user: still hitching every ~5 s with free aim set once). The big frames fell (19 of 31 five-second lines to 2 of 116) but stayed. Play logs: 11,396 (12 s of play), 30,129 and 80,586 'first-chance exception 0xc0000005 at ViceHook.dll+0x188aed' (read of reserved memory, called from ViceMenu.asi: ViceHook's own caught probes, ~814 a second, ~27 a frame), against 0-2 in the sessions without hitching. crates/larp-loader/src/crash.rs reported every first-chance access violation with a 40-frame unwind and a log write (11-75 MB logs). Now first_chance_turn: per faulting address (lock-free 256-slot table) reported the first 5 times, then at powers of two with the count (80,586 faults -> 19 reports in a unit test); a full table falls back to full reports; unhandled exceptions still go through report_unhandled. Windows clippy clean. Which Lua call makes ViceHook probe ~27 times a frame is not known yet (per-zombie natives each frame is the likeliest: walkers' SET_PED_MOVE_RATE_OVERRIDE): next if the hitch remains.
- Batch 120 (user: hitching gone (the crash-report throttle); dynamic scenes still spawn; shorter runs, loot on the way, a more digestible UI). Scenes: no native turns them off; ViceHook's scriptList (C++) gives running scripts' name hashes, not names: WastelandCore logs scripts started/ended each second with the player's position ('scripts: started 0x... at x, y') and ends any on WastelandBlock.txt (empty; filled once the log shows which start where scenes appear; TERMINATE_THREAD). Runs: a chain of legs from the start (Wasteland tab: 350-550 / 450-800 / 800-1300 m), each goal the nearest place of its kind to the leg's end, turning +/-40 degrees; the evacuation one leg past the last goal at the nearest point of interest/property/town, 'out by' a helicopter/boat/convoy/bus; the fixed ENDS list and endAt are gone. Loot ahead: every 4 s up to 4 crates within 350 m, new ones 90-220 m out within 50 degrees of the way to the goal, ones 450 m behind removed. HUD: vh.hud.objective gone (a subtitle once per new goal); one panel top right (goal n/N or EVACUATION, distance, an arrow from CAM::GET_GAMEPLAY_CAM_ROT, the task, a hold bar, horde clock + kills + SAFE, fuel + jerry cans). Simulated (runs of 2.8-3.9 km), panel rendered from its draw calls.
- Batch 120b (user: a 'gas station' goal led to an EV charger; the vehicle should already be there; goals should push; zombies of varying speed; more of them; shots should draw packs). Station goals: 'Fuel up the vehicle left at the service station in X': within 200 m the reward vehicle (tier by goal position) is spawned at the goal, Wasteland's, tank 0 (stalled); holding the goal sets it to 100. Other goals: a weapon; a car only as the last goal's prize. Paces: run (TASK_COMBAT_PED, rate 1.05-1.25), jog (go-to speed 2.0, 0.9-1.0), walk (1.0, 0.65-0.9); runner share by phase (10/22/35 %) + horde 10 % + threat + 25 % while holding a goal (max 60 %), joggers 30 %. Holding a goal (pushing): spawns 25-40 m, two per spawner tick. Lurkers 10/16/24, packs 4-7 at 55-160 m, dropped past 220 m. Noise: IS_PED_SHOOTING each frame (acted on every 1.5 s) wakes packs within 120 m and pushes as a horde 20 s (alarmUntil). No horn native in the table. Simulated a full run.
- Batch 120c (user: a traffic stop scene appeared; zombies killed the cops, took their guns and shot back; bicycles shouldn't need fuel). The script log had 23 starts in the run, names unknown, no time for the scene: not blocked blindly. Instead WastelandCore clears scene people: every 2 s worldGetAll(VH_WORLD_PEDS) (a pool read, no area search), each human within 400 m that isn't the player, the other lead or tagged Wasteland (entityOwnerGet; Lua's vh.entity_owner shares the list) is deleted, with the vehicle they're in (unless Wasteland's) and its other occupants; a count logged every 30 s. With the engine's crowds at 0, any such person came with a scene. Bicycles: no fuel for aphid, bmx, cruiser, crusher, lombike, nimbe, scorcher, tribike, wheelchair (by vh.model_name; mobilityscooter, eboost, erode keep fuel).
- Batch 120d (user: too much running, not enough zombies, not enough loot). Legs 200-350 / 300-500 / 500-900 m (runs of 2.2-2.8 km with 4 goals at Medium); hunters 10/14/18, 16/22/28, 22/30/38 by density (day/dusk/night), CPU caps 26/40/56, calm stragglers 6, lurkers 16/24/32. Loot: up to 7 crates kept within 350 m (every 2.5 s, 60-180 m ahead), 3 crates about each goal when reached, 12.5 % of kills drop a crate at the body, ammo crates hold a weapon 50 % of the time; CRATES_MAX 14. Simulated: 170-190 kills a run, 109 crates.
- Batch 121 (user: not enough loot or zombies; the starting shotgun one-taps everything; start weak, get stronger; a story; boring off the jump). The Story run (runMode 2, the default; 1 free run, 0 endless; inRun()): a bat only (weapons removed), DAY ZERO hint; steps (STORY): arm yourself (shop/property 150-250 m, hold 15 s: pistol + machete), find wheels (gas 200-350 m, the tier-1 vehicle waiting dry, 25 s: fuelled + 2 jerry cans), call for help (poi/property 600-900 m, 60 s: shotgun), medicine (shop 400-700 m, 30 s: SMG + full health), the evacuation (400-700 m, 180 s); each done step's radio line 6 s later leads to the next. Crate weapons by run stage (machete/bat/pistol early ... SMG/rifle late). Zombies spawn 30-55 m (was 40-65), lurker packs 45-130 m. Simulated two story runs (182 kills to evacuation).
- Batch 121b (user: goal dots underground; the top panel flickers and covers the game's weapon info; zombies slow to chase; the dog straggles then appears in front). Goals: map marker moved to ground height once within 400 m (groundAt, cached in g.gz); in the world via require('debugdraw') (0.31.0; shown on): an 80 m gold beacon line from the ground (green for the evacuation), a marker + distance at debugdraw.project, the reach ring within 150 m. HUD: panel at the top left (0.012, 0.02), recorded into a layer (vh.layer_begin/end) every 500 ms and drawn with vh.draw.layer each frame; only the arrow is live. Paces: run 1.1-1.25, jog 45 % at 1.0-1.1 (go-to speed 2), walk 0.85-1.0. Dog: move rate 1.25, sprint follow past 5 m (re-tasked every 2.5 s), brought back only past 70 m, to 4 m behind. main.lua hit Lua's 200 top-level locals: HUD state in a table H, the story's guns in GUN, the pause menu's names inside do ... end.
- Batch 121c (user's screenshot: the goal's debugdraw sphere, three upright wireframe circles 30 m across through the buildings). Replaced with a flat ring of 24 debugdraw lines at the goal's ground height, from 60 m; the beacon line thinner (0.0022).
- Batch 121d (user's screenshot: the debugdraw ring floated at head height, on an awning; world drawing looks bad and costs frames; make it obvious what to do there; put a prop there). No debugdraw. Within 150 m props are spawned once at the goal (GOAL_PROPS by kind: ammo crate + work light at shops, jerry cans by the vehicle, prop_am_antenna_radio_01a for the radio mast, first-aid station for the medicine, barrier hut + floodlights + flares at the evacuation), ground found from 4 m above the player (not 500 m: roofs), frozen, Wasteland's; removed 60 s after the goal, all on a new run. One DRAW_LIGHT_WITH_RANGE a frame within 200 m (gold; green at the evacuation). Within 1.6x reach: a bar at the bottom centre with the step's verb (SEARCHING THE SHOP, FUELLING, TRANSMITTING..., GATHERING MEDICINE, HOLDING THE EVACUATION POINT), seconds left, red 'PAUSED: get back in the area' outside; DONE flash. Arrival line a subtitle. Panel moved to x 0.035 (the game's icon covered the G); its small bar dropped.
- Batch 121e (user: centre the goal panel at the top; no status text at the bottom). Panel centred (0.5 - 0.12, y 0.015). say() logs only; every toast and subtitle goes to say except the radio lines; on screen only the DAY ZERO opening, RADIO lines, the goal bar, YOU DIED / EVACUATED. ViceMenu's 'Lua mod takes X ms a frame' notice can't be switched off (luahost kSlowMs 5 ms, once a session); it comes from one-off spikes (first model loads in spawnPack/lootAhead).
- Batch 122 (Dec 24, user: Wasteland parked; review the forks; the main launcher to a 30 fps average; a dark launcher,
  settings easier to read). **Where story mode stood** (19 sessions Dec 21-22, ultra quality, median ms by draws): 3k 27.9,
  4k 30.6, 5k 32.4, 6k 33.8, 7k 35.5, 8k 37.0, 9k 38.5; the card 92-95 % busy, the CPU preparing 2.4-4.8 ms: the card is
  the limit. Wasteland sessions at Quality ran 25.4 / 27.2 / 28.3 / 27.5 / 31.4 ms at 3k-7k (same engine, but an empty
  city: a hint, not an A/B). **Picks:** Quality4 'quality' (was ultra quality), Governor5 '30' (was 25), DlssModel 'auto'
  (LARP_DLSS_PRESET K on RTX 20/30, M else; M needs FP8 the RTX 30 lacks, reviewers saw ~20 % less fps with M on
  those; our own DLSS pass: 1.8 ms on Dec 10). New keys, so saved old recommendations move once; other saved picks are
  kept (Read-Settings). Not yet measured in game. PhaseScheduler3 stays off in the user's settings (their pick 12-16).
  **Look:** scripts/LauncherTheme.ps1 (SqTabs, SqCombo, SqHeader, Set-SqSkin; the Trainer and Wasteland get it too), a
  help panel in place of tooltips, scripts/launcher-text.json (plain names/texts for settings.ini and menu rows), City
  test's switches sorted by topic on "Speed tweaks", one-time tests on Testing, "Turn all off" covers Experiments and
  one-time tests only. The mouse wheel no longer changes a closed list. Fixed: PS 5.1 passes a JSON array on as one
  object, so every launcher-menu.json row listed all rows' choices. Check a change with
  scripts/tests/Show-LauncherPages.ps1 (pictures of every tab, cut-off text listed) from a temp clone, not the live copy.
  **Next for the card, if needed:** one CardTimes2 run, then Darner's five shaders (285f460c; ~0.7 ms of passes in all;
  needs LARP_SHADER_REPLACE at target\shader-replace). VODKA's promoted bindings (13-15 % less card time claimed,
  "preliminary") need its translator: not ported.
- Batch 123 (Dec 24, user: best build yet; but shadows from strong lamps and headlights look pixelated, worse when
  moving, and spoil fog). Two causes. (1) The seven local-shadow programs (96ccb14e, 0e64f14f, 002e93a6, 07c93bfb,
  dbdbf362, b1eb5db3, c0782359) kept the console's atlas byte (class << 6 | value), which the tiled lighting reads as
  byte / 255: a fully shadowed class 3 pixel came out 75 % lit, in 8x8 blocks. Now value << 2 | class in all of them and
  in the two translated writers (by_hash/code.rs, larp issue #2806, from VODKA and Darner); the denoisers average their
  nine samples before packing (VODKA #4057); 8x8 tiles are judged by both 32-lane waves (VODKA 2d97892, #1601). Tests:
  crates/larp-shader/tests/shadow_atlas.rs. (2) **The launcher pointed LARP_SHADER_REPLACE at larp 1.2.2's packaged
  shaders, so no change in shaders/replace since Dec 7 had reached the game** (larp's Dec 9-11 ray-tracing speedups too).
  Get-ShaderPack now uses target\shader-replace; 'Shader set' on Testing (ShaderPack ours | larp) goes back. Look
  confirmed in game: not yet.
  **Correction (same day, user's picture: ragged headlight shadow edges on the new build):** the title runs
  rt_local_shadows = low, and the atlas fix above is for medium and up, so it is probably not what the user saw. At low,
  lamps and headlights use shadow maps, and the title sets local_shadow_quality = low too. Set-LampShadows
  (LampShadows1, once, only where the file says default) makes it high, as Tequila recommends. Frame cost and look: not
  yet measured. If it stays ragged: compare with Shader set = Original at the same spot; then VODKA's road material fixes
  under headlights (1951ae2 rings, 643a8c3 speckles; d4f7cbbbf181e452), not ported.
- Batch 124 (Dec 24): the user's pad: Cross (A) sprint, Square (X) jump, Circle (B) reload, L3 crouch, R3 look behind
  (**confirmed by the user, more than once: do not ask again**). larp's docs and its
  Classic PC preset assume A jump, L3 sprint, B crouch, so its default keys are wrong for that layout. The Controls tab's
  labels name the pad button each key presses. And a controls.ini made by the launcher from larp's example became Custom
  at the first changed key, without keyboard_driving and the flight keys (W / S no longer drove): Save-GameFiles adds them.
- Batch 125 (Dec 24, user: "i want my engine to be squeegta.exe not larp.exe"; black dots on the road under headlights).
  **Name:** the program's Cargo target is `squeegta` (packages, folders, LARP_ variables and `-p larp` keep larp's names,
  so its changes still merge; credit and GPL-3.0-or-later stay). NVIDIA's shader heap profile goes by the exe's name:
  NvProfile2, set once at Play where NvProfile1 was. The Trainer and Wasteland run their own copy, **still named
  larp.exe**: ViceHook tells the save folder by the names it knows (darner, victory, larp, vodka, ...).
  **Road:** shaders/replace/d4f7cbbbf181e452.pixel.hlsl from VODKA (1951ae2 rings, 31f7b40; its gradients are #1566's
  speckle fix), on view_heap_layout.hlsli so both heap sizes have it; a replaced pixel program's draws with a quad
  sample mask now run the translation's variant (pipeline.rs). A replacement, not VODKA's opt.rs pass: opt.rs is in the
  shader cache's key, so touching it rebuilds every shader. Checked on the user's PC with their own container
  (created-shaders.bin holds it): validated, interface accepted, pipeline created. Look in game: not yet seen.
- Batch 126 (Dec 24, user's pictures: brown smears and a straight brightness seam on a car's hood and roof, with
  Reflection quality already High). Below Ultra global illumination the title traces reflections on half the grid; the
  level comes from global_illumination_quality, not reflection_quality. Ported VODKA's switch (951d032):
  LARP_FULL_REFLECTIONS, setting FullReflections, Quality tab > Lighting and reflections > Full-size reflections, off by
  default. That it cures the smears, and its frame cost: not yet seen in game. VODKA's tile-list fix (f00685b) is only
  for leaving Ultra in play, not ported. User on the same day: Reflection quality High looks clean; soft shadow edges
  Ultra looks smooth on the road; ragged sun shadows on her back still open (next try: Sun shadows High).
- Batch 127 (Dec 24, user: "nothing else other repos have can help? ... with the overall build in general"; dark
  specks and flicker under headlights, grainy ground). Read VODKA to 0.9.2 and Tequila to 0.6.0 (520ac57). Taken from
  Tequila: (1) e314476: on Series S the title adds -1.5 levels to every texture beside the upscaler's -1.58; the user's
  log has texture_level_bias=-1.5 with DLSS 1280x720 -> 1920x1080. Held at 0 under DLSS/FSR (crates/larp-hle settings
  `applying`), a player's value stays. **The best-founded cause so far of the specks; the road replacement of batch 125
  takes back only the upscaler's part.** (2) 659c43d hair in the sun's hair tiles at rt_local_shadows low. (3) ba9b126
  the sun shadow's edge averaged over angles, only 191ecaed66eea3b1 (the other three need promoted-view contracts we
  have not). **Not taken:** 145ce87 (depth bias x256 for D16_S8, "headlights ripple"): all 1,166 pipelines of format
  118 in the user's created-pipelines.bin have bias 0, so it does nothing here. Next candidates: Tequila's
  dlss/sanitize.rs (NaN texels cleaned before DLSS), the pause-menu wake (accf510), draw distance (827e112), lamp
  shadow 8x8 fix (have it, batch 123).
- Batch 128 (Dec 24, user: "Bring those over"). From Tequila: (1) crates/larp-gpu/src/dlss/sanitize.rs (0.4.3 to
  c877cad): DLSS reads clean copies of colour and motion vectors, a broken colour filled from its neighbours; legacy
  transitions on our own copies, a ring of 4, no Ray Reconstruction folding. FSR's path is not cleaned. (2) cardawake.rs
  (accf510) with `lift`/`give_lift` in reflex.rs: clocks held behind menus and black screens. LIGHT is 1,300 draws here,
  not 500: the user's log has menu-like stretches at 730 to 1,160. Both run on the user's RTX 3080 in a standalone
  harness (debug layer on): all picture checks passed at 3 sizes, core 2,025 MHz on a mimicked black screen against
  210 to 375 idle. **Not yet seen in play**; NVIDIA's boost call itself was not in the harness.
- Batch 129 (Dec 24, user's picture with Full-size reflections on: columns of coloured dots on car paint and glass).
  The switch (batch 126) came without what it needs: the title's reflection filters and temporal resolves keep caches
  and tiles laid out for half size (8 entries a column). From larp-more-better 82a3657: 50 rules in
  crates/larp-shader/src/emit/by_hash/code.rs for 71883e40620a567a, 34992f2b65a789a5, 63381c3250b287fa,
  ff6fdf23ce0b9048, 9a33a94e28209a2f, and by_hash/lds_bytes.rs (more thread-group memory for two of them; digest tag 9),
  with their tests reflection_{cache,filter,water}.rs. At half size they do as the title's code. Checked on the user's
  own containers: all 50 rules match by code key, all five validate and make pipelines on the RTX 3080. **Not yet seen
  in play.** by_hash.rs and lower.rs changed: every shader is translated once more at the next start. Lesson: before
  porting a switch, read what the fork's shader rules (`git grep <feature>` in crates/larp-shader) do for it.
- Batch 130 (Dec 24, user: no Ray Reconstruction; "finish up with all the other changes from other repos").
  (1) shaders/replace: `precise` taken off 95,940 float declarations in our own files, only where VODKA's file has the
  same name without it (Tequila and Bogdy do the same). Our files stay the base: they are ahead of VODKA's (float16
  conversions, Load4 reads, wave ballots). NaN guards of c4183d3cbee28e8e and b96880482a17f632 (decals); 4 new:
  0908c3a85098c08c, a25ed0e3d4d521ba, b1317a69b11072be, eae3498e6553afa8. VODKA writes our NULL_SLOT, HEAP_VIEW_SLOT
  and TITLE_LIMIT as numbers (999999, 606783, 606782): put the names back when porting.
  (2) `LARP_DSTORAGE_FIFO` (VODKA e06be48): real-time reads oldest first, polled ones before them. VODKA on an RTX 3070:
  about 30 % less late texture detail per km downtown; its highway fps was 3.5 % lower in one isolated comparison.
  (3) `LARP_SCRIPT_GUARD` (VODKA 1d09592): crates/larp-loader/src/script_guard.rs. (4) A save's rename is tried again
  for 1 s (Tequila a6f7b60). (5) SDL polled every 16 ms while no pad is open (VODKA 6c92d6c).
  Checks on the user's PC: tests of (2)-(5); all 91 replacements match the title's programs, validate and make
  pipelines on the RTX 3080, 0 refused. **Not measured or seen in play.** larp-gpu's lib tests do not compile
  (hardware_test.rs, scratch_words), as before.
  Left out: the 14 shaders of VODKA's retired_shaders.rs (exploding plants, black objects, red foliage, bright fog
  blocks; Tequila and Bogdy still carry their files); all with .cbvs/.srvs files (promoted bindings, a rewrite of the
  translator); 34fb51b8 and f0c91b4d (Tequila found them slower); 9-bit tile columns (d43fc84, over 4096 pixels wide,
  needs translator rules); 6f225b64 (needs the tile lists of 1aa247ed's revision); 0aa79340 (Linux); AMD, HDR, ultrawide,
  frame generation, Ray Reconstruction; Tequila's freeze, weather and heap fixes (large, tied to its engine, and
  nothing in the user's logs asks for them); reader priority (aac6d77: `LARP_DSTORAGE_BOOST` was slower here).
- Batch 131 (Dec 24, user: full-size reflections "was the fix" for the reflection blur; "default it to on"). The
  launcher's FullReflections is '1' by default (On first in the list). Saved settings keep their value; larp's own
  default stays off.
- Batch 132 (Dec 24, user: "make sure all 3 of my launchers are in parity graphics settings wise"; downtune with mods).
  They had drifted: the Trainer's and Wasteland's settings.json, settings.ini and controls.ini were copied from story
  mode once. Now every Play there takes story mode's (Runtime.ps1 Get-StorySettings, Set-SessionFiles; Mods tab,
  Graphics from: Story mode | Its own, mods.json `StoryGraphics`), for that launch only; the folder's own settings.ini
  is kept as settings.own.ini and comes back with Its own. controls.ini is copied while story mode's is newer. Not
  shared: $storyKeepOwn. A new launcher setting is shared by itself. Lighter (mods on, always in Wasteland) now also
  turns off full-size reflections and puts local_shadow_quality and reflection_quality at default. Not played yet.
  Figures before: Dec 22 Trainer sessions with mods, before Lighter, about 29-30 fps at 5,000-6,500 draws, story
  about 34 at 5,000; the card 93-96 % busy in both.
- Batch 133 (Dec 24, user: hardware profiles on the Play tab under Sound, a card and a processor list; nothing slower
  than the RTX 3080; Check my PC taken as done; "Tune for my PC" done by itself for others, and explained). SetupCheck.ps1
  $SqGpus, $SqCpus, Get-SqGpuValues, Get-SqCpuValues (Get-SqTuning and its button are gone); Squeegeeta.ps1 "Hardware
  profile". Card model: 21.5 ms + 10.5 ms per 1280x720 drawn at 7k draws on the 3080 12 GB (measured: Quality 32.0, Ultra
  quality 35.5; the rest extrapolated), over the card's speed in published reviews, best picture under 33.3 ms, by screen
  height. Processors in three levels: 5600X (light) and 5800X3D (mid) measured, the rest judged by gaming speed and
  threads (the title keeps 9-11 busy). First start with no settings.json: Invoke-HardwareDetect, saved. Each button at
  the foot now says what it does in the help panel. **Defaults for a new PC were not the ones played with**: city
  comparison, pacing test, recording and ZIP question on, five speed tweaks off, cap 30, phase scheduler on. Now as the
  user plays. reflection_quality goes low -> high once (ReflectionsHigh1), as lamp shadows did.
- Batch 134 (Dec 24, user: daytime picture grainier than last evening, hair worst, "when we re did some of the shaders").
  Settings, DLSS size, model K and jitter were the same in the good session (bcd6440c) and the bad one (af6e4d05). Taken
  back: (1) LARP_HAIR_TILE_SHADOWS off by default: it sends all sunlit hair to the title's hair tile shadows, which
  Series S does not use; on in every session since batch 127, and the user's picture shows flat woven hair. (2) the 75
  replacements that lost `precise` in batch 130 and its 4 new ones: no gain in fps was measured. (3) 191ecaed's edge
  averaging (batch 127). Shaders are now bcd6440c's plus the NaN guards in c4183d3cbee28e8e and b96880482a17f632. Kept:
  the texture bias of 0, cleaning before DLSS, full-size reflections. **(1) is the best founded; (2) and (3) are a
  return to what looked good, not a proven cause.** If the grain stays: the texture bias (LARP_TITLE_MIP_BIAS=1) and
  LARP_DLSS_SANITIZE=0 are what is left. apps/larp/build.rs now deletes compiled replacements whose source is gone (they kept loading). Bridge concrete has real grooves; do not compare it with asphalt. Lesson: a
  look change from a fork goes in one at a time, and is seen by day before the next.
- Batch 135 (Dec 24, user on batch 134: "game is looking better except these shadows", pictures of ragged sun shadow
  edges). 191ecaed's edge averaging (batch 127) is back: with it the edges in the user's picture of af6e4d05 are smooth,
  without it they are ragged. So keep it; batch 134's (1) and (2) stay as they are. That the other three cascade
  programs still have the title's edge is known (batch 127).
- Batch 136 (Dec 24, user: batch 135 "back to looking good" = the reference build for looks; options for better cards
  than theirs, not switched on for them). Frame generation: NVIDIA DLSS 2x on RTX 40, up to 4x on RTX 50
  (SetupCheck.ps1 Get-SqDlssFrameGen; `dlss-Nx` in FrameGen2, the engine's own NGX path, nvngx_dlssg.dll is in the
  runtime). Other cards do not see it. Off in every profile. **Never run by us: no such card here.** DLSS model M is
  already automatic on RTX 40/50. Not in the engine: Ray Reconstruction and Tequila's Max Ray Tracing (Beer RR, from
  larp-more-better): rr*.rs and rrraw/ are over 900 KB of source plus raw shaders and hooks; a port of its own, and it
  runs on RTX 20/30 too, so the user's 3080 could test it. Look changes: one at a time, seen by day.
- Batch 137 (Dec 24, user: "Port ray tracing mod"). First of its two layers: DLSS Ray Reconstruction (`rr.rs`, `rr/`,
  `rrhit.rs`, `rrdecode.rs` from Tequila 0.6.0, hooked up in `dlss.rs` dispatch and `draw.rs` observe_rr_dispatch /
  targets_viewed). Launcher: Ray Reconstruction (`RayRecon`: off | on | raw), **off by default and in every profile**.
  `raw` also sets LARP_RR_GAME_BLUR=0 (run.rs raw_reflections: two places of the title's own blur). Left out: water,
  cut guides, shared hit reads, title-settings switch. Memory is counted under Sharpen's pool. A log with it on says
  "Ray Reconstruction: frames so far" with the shares that had ray distances and a camera. With it off nothing of it
  runs. Second layer, not here: Beer RR's own raw rays (rrraw/, about 15,000 lines, title patches, shader siblings).
- Batch 138 (Dec 24, user: "Port second part now"). The second layer: Beer's raw reflection rays, `LARP_RR_RAW_TITLE=beer`
  (larp-gpu `rrraw.rs`, `rrraw/`; larp-shader `by_hash/rr_raw.rs`, `lower/rr_raw.rs`; larp-hle `rrtitle.rs`; from Tequila
  0.6.0). Launcher: Ray Reconstruction, "Max ray tracing (experimental)" (`RayRecon` = max), offered only on RTX cards with
  16 GB and speed (SetupCheck.ps1 Get-SqMaxRays); not on the user's 3080. Off everywhere, in no profile. When asked for:
  render targets share no memory (`poolheap::shared()`, about 2.5 GB more), reflection_quality held at Ultra, seven places
  of the title written (`arm_at_boot`), and run.rs then skips `raw_reflections` and `full_reflections`, which write the
  same places. A refusal leaves the title stock; the log's lines start LARP_RR_RAW. With it off the engine asks `armed()`
  only. Left out: raw_shadows, Tequila's camera hook (the title's view of the frame stands in). **Never run in the game.**
- Batch 139 (Dec 24, user: "sup with these shadows", then "Smooth the shadows"; picture: grain in a tree's soft shadow on a
  white car door and trousers). Not a regression: the same grain is in batch 135. 191ecaed takes few samples at an angle
  that turns by pixel and frame, and DLSS does not average a wide edge clean. Wide edges found mixed at both angles now
  take the two between them too (eight samples of the ring in place of four). Simulated on leaf clumps: 28 to 40 percent
  less grain, the mean light within 0.0002. Narrow edges as before. Not covered: ab5455fc6abb804f (tiles under casters that
  tint the light; Tequila has a replacement on promoted views we lack). The two CB versions are for checkerboarded 4K.
  Cost not measured in play.
- Batch 140 (Dec 25, user: "i wanna make this cooler", two mods in the story launcher "with toggles"). scripts/StoryMods.ps1:
  the Mods tab, story launcher only (the Trainer too since Batch 209). Both off: nothing
  changes, the engine starts from where it was built. On: a copy of its folder in launcher\mods-session\bin, still named
  squeegta.exe (the NVIDIA heap goes by the name). **Real cars** (Politohh/gta6-real-vehicles-pack v1.0.0-wip, pinned by
  checksum: its loader is a third party's DLL): OpenSix Lite in bin\mods\opensix_lite.dll, not as xinput1_4.dll (VISE's
  name; as the proxy it called itself, the pack's issue 7); its files in game\mods, the archives' dates written into the
  .o6meta at every start. It names larp itself (LARP_GAME_DIR, larp-image-*) and hooks the reads our DirectStorage uses;
  the decoded store keys by file size, so entries with and without the pack stay apart. **Wheelies** (ywsav/twelve-oclock, all rights
  reserved) on VISE, with enable_save_blob off (VISE otherwise can write into story saves) and without vise-vfs and
  vise-menu. Neither mod's files may be in this repository. Test: scripts/tests/Test-StoryMods.ps1.
  **Never run in the game yet:** the log lines to look for are `Lite: packs active` (opensix-mods.log) and
  `Twelve O'Clock ... | ready` (vise.log).
- Batch 141 (Dec 25, user: batch 139 made shadows "worse looking than before and it doesnt look like shadows was ever the
  issue"; picture: branches as dashes, wires as dots, a fence as a dot grid). Batch 139 taken back: 191ecaed is batch
  135's again. The picture is thin detail not averaged over frames, everywhere, not a shadow fault. DLSS ran (720p to
  1080p, K, 18 phases). `taa = 0` (the title's own is 2) is in the user's settings.ini since Dec 8, so also in the
  sessions that looked good: not a proven cause. Release logs now say the jitter DLSS was given, at 600 and 6000 frames
  ("the camera's shift from frame to frame"). Zero there: the title does not jitter, look at taa. Not zero: look at motion vectors.

- Batch 142 (Dec 25). (a) Dotted wires, branches and fences: the player's `taa = 0`. At 0 the title stops its sub-pixel
  camera shift, which DLSS/FSR need; larp-more-better and Tequila ignore it under an upscaler too. Now settings.rs
  `with_camera_shift` does (dlss.rs `needs_camera_shift`). (b) Cars tab (user: per car, by the game's name, a dropdown
  "default" or the modded car, by kind, room for more mods of one car). Settings RealCars (switch) and CarPicks
  ("id=pack,..."). The pack's mods\opensix-lite.txt is a list of `redirect <archive> ...` lines; a car left out stays the
  game's own. scripts/story-cars.txt says which lines are whose: 3 (name, _hi, _mid) + 3 for a pickup's bed + 0-1 in
  packs. The original list and e60.engine are kept in mods-session\cars; Set-SqCarList writes the picked one, and its
  SHA-256 goes into both .o6meta at byte 72 (the loader checks it). Lines of kind 03 are one PSIN table an archive, 56
  bytes an entry for every vehicle there, replaced or not (light positions, not proven): with the pack's one, a stock car
  of the same archive may have its glow off. Making one from stock and pack entries would end that.
- Batch 143 (Dec 25). (a) The player's own vehicles in the Cars tab ("put in our own models", bikes and cars they own;
  the pack's Double-T has red and grey patches on forks and engine). scripts/car-tools, run by hand on the PC, everything in
  squeegeeta-data\car-tools (data folder, Blender user folder and Sollumz 2.9.1 + szio of its own; never PyMateria, whose
  licence is an agreement with Take-Two): `gtav2xml` (CodeWalker.Core, built from its source there, not redistributed) turns
  a folder or dlc.rpf into .yft.xml + .dds; mybugga/OpenSix (b93455ff, GPL-3.0) with `opensix-xml.patch` (and `opensix-materials.patch`, below) reads that,
  `vehicle-port <folder> --donor <game id> --pack-only`; `squeecars keys <game>` once, then `squeecars build` writes
  launcher\own-cars\{own.bin,own-cars.txt}. CarPicks takes `id=own.key`, listed first as "YOURS: ...", the pack's as "Pack: ..." where both exist (several models per vehicle, a shared table per mix); Set-SqOwnTail puts own.bin where levels.o6tail's
  119,520 byte trailer was, and size and SHA-256 go into levels.o6meta at 32 and 40. No model may be in this repository.
  Made: double (CBR600RR), sfb1000 (CBR1000RR-R SP HRC and [JGM], both), blista2 (CRX SiR, 20 percent longer: the Blista's wheelbase).
  **Not seen in the game yet.** Shop parts and liveries stay the donor's. First seen Dec 25
  00:11, and the game crashed 70 s in at title +0xe9c0c: `CloneShader` put a copied material's texture pointers apart from
  its values, but they are one block (size at +3A of the record) that the title copies whole at 0x4f96570 for a vehicle
  up close, so it took other memory for textures. In all five models, in none of the pack's bikes.
  `opensix-materials.patch` keeps them together; all rebuilt and every slot checked. **The fix not seen in the game yet.** (b) Wheelies never loaded: vise.ini had
  enable_luau_watch = false, without which VISE runs no script. Its page is F12. (c) The player prefers `taa = 0` under
  DLSS ("looked better before"): batch 142's override is out, 0 is used as set. The shift's sign was checked against the
  camera matrix (rrraw/hit.rs): right, do not negate. With taa on, wires looked like rope at 720p + K; the sessions that
  looked good were 1472x832 + M (Dec 23's 30 fps change took both down). The log now has 40 shifts in a row.
  (d) Spotify radio (Mods tab, SpotifyRadio): c4k3ss/GTA-VI-Spotify-Radio v0.3.4 (MIT, tested on larp 1.3.0), pinned by
  checksum, as bin\mods\vi_radio.dll (not .asi: apps/larp/src/mods.rs may leave an .asi to a host beside it), its
  updating off in vi_radio.toml. Read before: network only for its updates, records only Spotify's process. Compared:
  AuxVI (whole library in the wheel, AGPL, needs VISE and a Spotify developer login), dazacode's (Keystone + ScriptHook
  VI, VODKA only).
  (e) Screen filters (Mods tab: Dark edges, Color tint; user asked for libertycity's NoFilter, a VISE script with no
  licence): larp's `vignette` row was there already but not in the player's older settings.ini, so the launcher never
  listed it; the tint is new, `color_tint` (screenfx.rs): postfx_correct_col_r/g/b, variables 0x2a7..0x2a9 of the
  title's table (names by their hashes, defaults .451 .478 .443), read by the hooked builder at 0x162f01f; each made
  their mean, postfx_shift_col (0x2ab..0x2ad) 0. Not seen in the game yet.
  (f) Homestead 0.4.0 (Mods tab, Homestead; seven, git.gtahub.st; free for one's own play, may not be passed on): from its
  own release, pinned; bin\mods\homestead.dll and its data beside it, records in the saves folder. Its cost was not
  measured: no figures given, furniture and pets are real objects near an owned home. (g) truekeys 0.6.2 (Mods tab,
  TrueKeys; FiveNine, GPL-3.0; the player prefers keyboard and mouse). Its installer renames the game's
  amd_fidelityfx_loader_xbox.dll; here LARP_TRUEKEYS names a folder and larp-loader maps its runtime in that DLL's
  place, `..._original` being the game's own (windows.rs `path_with`), so the game's folder is untouched. Its icons and ini
  are cut out of its release program by offset (a new version needs new ones: build its icon library, find it in the exe).
  With it LARP_CONTROLS=auto (never pad: the mouse comes through our raw input) and LARP_PROMPTS=xbox; controls.ini is not
  used. DLSS still answers the four FidelityFX imports. Neither has been seen in the game yet.
  (h) Cross hatching on distant things (trunks, poles, wires; "lots of things at a distance"): the title's object fades.
  It enables 0..4 pixels of each 2 x 2 quad from a table at 0x6500dc0 (four versions, 32 levels), the version by the
  frame number, only with `taa` above 0; at 0 it is version 0 for good, so (c) above is wrong as a cure: 0 makes the dots
  stand. The upscaler's camera shift goes by the same count, so the two come round together. Simulated: a quarter of the
  pattern is left with K's long memory, half with a short one; a reordered version sequence is only a little better. So
  `LARP_WHOLE_FADES=1` (whole_fades.rs, setting WholeFades, Play tab, Distant objects, on by default) replaces the two
  functions that give a draw its pixels (0x4e58060, 0x557cd00): all from level 128, none below, near and far version never
  both nor neither. Shaders with dithers of their own are not touched. Not seen in the game yet: watch for popping.
  (i) Custom radio (kunaiss 2.0.4, a VISE plugin: links, own songs, Spotify) replaces (d). Dashboard: Valenza.dev's
  Painel do Carro 1.0.0 (MIT), its text put in English, in scripts/dashboard. Emotes: VI Emotes 2.0.1 (0.6 GB, fetched),
  party of 40 at first. All on VISE ($script:sqViseMods). (j) truekeys is an engine choice at the top of Controls
  (TrueKeysTab.ps1): each half has its own keys; a row rewrites its lines in truekeys.ini, read live by the running game.
  (k) Harley (Street Glide Special) on the Sovereign, which the pack has no model for (a story-cars.txt row without a real
  one shows only with a model of the player's own). The converter turns reflectivePower / 0.45 x gloss above 0.65 into
  chrome: seat and inner fairing came out silver until lowered in the .yft.xml. (l) VISF (explicit scenes) was declined.
  (Real logos) Cars tab, RealLogos (robin00795/gta6-real-car-logos 1.9, no licence: fetched from its page, pinned; its
  carswap.dll and installer never used). logos.pak holds differences to the player's own files. `squeegta real-logos`
  (crates/larp-logos; its rpf9 is vicerpf-core, MIT) makes from them 898 models of levels.rpf as models.bin and a redirect
  line each in models.txt, reads every one back against the maker's checksum, and makes changed copies of the three
  data/ttdb/vehicles .ttpf. The models go through Politohh's loader: Set-SqOwnTail puts pack + own.bin + models.bin +
  trailer in levels.o6tail, Get-SqLogoLines moves the lines by own.bin's length and leaves out every picked vehicle's
  entries (name up to `_` or `.`) and any record the pack or an own model has. With no car picked none of the pack's
  lines are written. The .ttpf copies are opened in the title's own ones' place (files.rs `logos`, LARP_REAL_LOGOS);
  they are shared sheets, so they cannot go by vehicle, and most motorcycle badges are there. Left out: data.rpf's names
  (the loader cannot change that archive) with packs.rpf's 132 descriptions that point at them, and
  vehicles_cars_sport.psin, which only registers one more vehicle that is not in the download. 1.4 GB of models twice
  (models.bin and the tail) and 1.9 GB of sheets. **Not seen in the game yet.**

- Batch 144 (Dec 25). The CRX SiR on blista2 ("the whole model just seems off", pale blotched paint, chrome tail lamps,
  rear wheel sticking out). The session in the pictures had the pack's CR-X Si (CarPicks changed after it), but the same
  faults were in ours: `scripts/car-tools/opensix-cars.patch` (after the other two). (1) Vertex slot 24 is RGB wear + the
  material ID; the port gave every painted vertex the shell's commonest value, blista2's edge wear FEFEFE00, so the
  whole car was as worn as a chipped edge. Now 000000 + ID (the bikes' donors had that already). (2) The model was
  stretched 1.20 along to the donor's axles; now the donor is made as long as the model (`Gta6VehicleResize.Lengthen`,
  manifest `along`, and the light table in squeecars), moved so the seats agree, with the model's wheel sizes on all four
  corners. OPENSIX_LENGTH=donor is the old way. Far body: the donor's far rig keeps its own wheel places. (3) Pieces
  behind a surface (over 0.3 mm) were lifted through it, and 2 mm a layer bent the tail lamps' edges: 0.7 mm now. (4) Evenly see-through lamp covers are lenses of their own colour, not opaque
  trim. (5) A big pane is a lens only within 5 cm of a lamp. Renders match the source; **not seen in the game yet**.

- Batch 145 (Dec 25). Real logos on: no modded car at all, and off again did not help. OpenSix Lite refuses levels.o6tail
  past 0xFFFFFFFF bytes as a whole ("levels validation failed, leaving stock data in use" in
  `mods-session/bin/opensix-mods.log`: look there first when cars are missing); pack + own.bin + logos were 5.1 GB. Now
  `squeegta car-files` (crates/larp-logos `tail.rs`) copies only what the session's list points at (redirect and add
  lines) into levels.o6tail and rewrites the places: 1.56 GB with the user's picks, 3 s. The pack waits as
  `mods/levels.pack`; logos off puts it back (Set-SqOwnTail). Lines past the limit are left out, logos last. Checked on
  the PC: all 1,310 pieces equal to the originals, and the loader itself says "active" with it. **Not seen in game yet.**
  Lesson: a changed car file is to be loaded by the loader before publishing (a small LoadLibrary host with LARP_GAME_DIR
  on a folder of hard links does it without the game).

- Batch 146 (Dec 25). The CRX SiR in the game: no rims, driver through the roof, black trim red, corner lens the wrong way
  round, hatch glass clear, a light bump opened everything. `docs/vehicle-modding.md` has each fault, its cause and how sure
  we are (the user wants a skill of it, with mod shop parts, wraps and GTA V tuning files: keep it up). Rims were the
  launcher's fault and not the CRX's alone (Set-SqCarList: the pack's shared files name the pack's rims for 134 cars).
  Converter: `scripts/car-tools/opensix-fit.patch`, after the other three. The new CRX is on the user's PC, loaded by the
  loader; **not seen in the game yet**. The README night's graphics settings are back (Game detail smart, whole fades off,
  taa 0, reflection_quality high).

- Batch 147 (Dec 25). CRX in the game after 146: corner lamps right, rims, height, seat and screen still wrong. 146 was wrong
  twice: the driver goes with the seat *bone* (moving the whole vehicle moved both), and the missing rims came with our own
  wheel sizes, not from the pack's shared file. Now the donor's wheel row stays, and seat, steering wheel, pedals and the four
  corners go to the model's bones (`opensix-fit.patch`, `docs/vehicle-modding.md`). Collision of lamps and glass compared
  piece by piece with blista2's: as deep behind the bumpers as its own. **Not seen in the game yet.** Cars tab: the pack's
  cars are gone from it (user: "i either want it to be default, or something we install"), every car listed, own models by
  name; an old `id=pack` pick counts for nothing. The pack is still downloaded: the loader and its data are in it.
- Batch 148 (Dec 25). (a) Mods tab: **Extended shops** (iMex6K's ExtendedShops 1.3.2; PolyForm Strict: fetched from its release, never
  copied here or changed; its Setup left out) and **Better GPS** (Alexr03's x3GPS 0.3.3, MIT), both off by default. The first
  needs VISE's save data, so `enable_save_blob` is true with it alone; its game folder is written into its ini (its search
  goes up five folders, D:\GTA6 is the sixth), its update question is switched off, its settings and record of bought
  styles outlive an uninstall. The second gets VISE's own ViceHook.dll beside VISE. Test-StoryMods covers both. **Neither seen in
  the game.** VISF stays declined (explicit scenes; asked again 12-25).
  (b) Own cars, on the user's PC only (own-9): CBR600RR in two versions (black design, white lines) with every part on the
  shop's paint areas; wrap layout on SiR, Civic, Integra and '88; Integra's rear bench 5.5 cm lower. Loader test passed;
  **not seen in the game.** How: `docs/vehicle-modding.md` (the user's checklist for every conversion is there),
  `scripts/car-tools/prep`, `opensix-paint.patch` (after the other four).
- Batch 149 (Dec 25). (a) Mods tab: **Knee Down** (mrbobmac 1.0, no licence, download by hand: the launcher takes the zip from the
  player's Downloads, checks the script's hash, keeps their edits of it) and **Real Florida** (ZBGC's Overhaul Lite 2.9.6 from its
  release: 5,006 files *moved* between `mods-session\florida` and the session by units.txt; badges always left out; with Real
  logos on, everything in the `ttdb_vehicles` pools too, since the game then reads our copies of those files). It alone brings
  vise-vfs.asi, which hooks the game's RegisterStreamingFile and GetDevice; OpenSix Lite hooks NtReadFile. `VISE_GAME_DIR` is set
  for it. Its author's Real Brands VI 1.11.0 is in it but for badges and a radio: not added. Extended shops starts with
  `shop_grid=0` (user: "it cant be a list in this way"). Test-StoryMods covers all of it. **None seen in the game.**
  Looked at and left out: "DLSS 5" for larp (ReShade + GITC Uplift + NVIDIA's neural rendering: single-digit fps reported on a
  3080) and frame-generation-but-better (sets up OptiScaler for Vodka RDNA only).
  (b) Paint areas on all nine own models, CBR600RR subframe no longer chrome, seats of both CR-Xs lower (own-11, on the user's PC,
  loader test passed). **Not seen in the game.** `docs/vehicle-modding.md`, `opensix-areas.patch`.
- Batch 150 (Dec 26). From the user's session: (a) CR-X '88 "tf is this": stripes in its side windows, from the model's texture
  coordinates on the glass (`BlankGlass`, all four cars, own-12, on the user's PC, loader test passed); no rims and off-road tyres
  come from what is saved on that car (its wheel row is the game's). (b) Real Florida renamed every car ("they arent even
  accurate", the Double-T a "vfr1200"): its car names only with Real logos on now, and the Cars tab's own models get their own names
  (`Set-SqCarNames`, `squeegta_car_names.luau`, through VISE). (c) Knee Down's head movement calmed in the user's kept copy.
  **Not seen in the game.** Extended shops: clothes and styles that came from it do not show without it (its wiki).
- Batch 151 (Dec 26, user: "scrap wasteland, delete the launcher"). Wasteland is out of the repo (trainer\wasteland, Wasteland*.ps1,
  its parts of Trainer.ps1, Runtime.ps1, ModPanel.ps1) and off the user's PC (Recycle Bin); two launchers are left, story mode and
  the Trainer. Batches 115 to 121 above are its history. Leonida Undead's data (trainer\undead) is not ours and was left.
- Batch 152 (Dec 26, from the user's session). (a) All own cars: hit shape within the model's box ("just using the car makes it break"),
  paint wear data as the game's cars have it (thought to be the chromy look in the shop, no proof), CR-X '88 driver lower, seats the shop can
  swap, white reverse lamps. (b) The CR-X '88's SiR parts in the shop, linked as the user asked: "SiR front end" (bumper, headlights,
  corner lamps, fenders), "SiR rear bumper and tail lights", "SiR hood", in place of `bumf_offr_04a`, `bumr_offr_02`, `bonnet_01`. The car's own
  pieces go through the part's list of hidden bones, in a file of packs.rpf: `Set-SqOwnPacks` puts it into packs.o6tail (own-packs.bin/.txt),
  `Set-SqCarNames` the names (own-names.txt). own-14 is on the user's PC, loader test passed (both archives active, 31 lines).
  **Not seen in the game.** Carbon fibre on the hood: it has the hood's own paint area; whether the shop offers carbon there isn't known.
- Batch 153 (Dec 26, after the user's play with own-14: collision fixed; tail lamps clear, head through the roof, shop paint still chrome, bumpers
  not for sale, hood invisible, names not shown). own-15: covers on lamp bones are lenses again, interior all black, wear 0 and the paint on the
  donor's blank texel (all four own cars), SIR parts on the CRX's own part files, sold as splitter 02 and diffuser 08, the full kit D61AFB58 as
  "JDM SIR Conversion" (its upgrades, exhaust and wheels kept, spoiler and skirts out), names in both of VISE's stores, drivers 10 cm lower through
  VISE (`own-car-seats.luau`). Details in docs/vehicle-modding.md. **Not seen in the game.** Next: the car-conversion skill, its first test the
  R34 (Downloads) in place of the Elegy; GTA V handling only as a reference where a car feels wrong.
- Batch 154 (Dec 26, after the user's play with own-15). User: the '88's tail lamps and shop paint are good, "the whole 88 version i think is accurate";
  the head "a little better"; the SIR front invisible, the SIR rear's lamps wrong, names still the game's. own-16: seat mounts at the donor's place
  (all four cars; the drivers were 6 to 18 cm off), the SIR front without dangling bone names and with its own sphere, the SIR rear's lamps in
  the real car's order (red panel, grey-white reverse, red, amber, red), shop names by the texts' real keys and only while in that car
  (`scripts/own-car-names.luau`, own-names.txt has a fourth column: the car's model number). `own-car-seats.luau` is gone. The hood's and full kit's
  keys aren't known. **Not seen in the game.** Next as in batch 153.
- Batch 155 (Dec 26, after the user's play with own-16: shop names and tail colours right, the SIR front shows; a gap round the tail, the wings
  stand in at the doors). own-17: the SIR parts get the port's own scale and move, and are fitted to the '88's wings, lamps, bumper and bonnet
  (docs/vehicle-modding.md). On the user's PC, loader test passed. **Not seen in the game.** The driver's height wasn't reported yet.

## Story Mods UI and VISF (based on 786c4b08)

ModsView.ps1 groups story switches, keeps their settings, and shows controls for one item at a time. VisfSolo selects the local VISF-v0.1.33-wip.zip standalone package. It shares story saves with the usual pre-launch backup, runs under mods-session/visf-0133, and pauses VISE, Truekeys, OpenSix and all other managed extras. Return to Story mods to use the saved choices. No game patches. See scripts/tests/Test-StoryView.ps1 for offline checks. Gameplay unverified.

User confirms the 1988 USDM CR-X base can swap the linked 1991 JDM SiR front end (splitter), hood separately, and rear bumper plus tails (diffuser). Use these as regression cases. Next conversion research includes independent frame/fairing materials on bikes, metallic finishes, and documenting tested donor-slot visibility, paint areas and persistence rules for a repeatable skill. Do not assume every vehicle shares the same slots.

## Batch 156 - CR-X V2 local upgrade (base 5209699c)
Story Cars offers a verified local own-17 to crx91 upgrade. Keeps own-cars-before-crx91. No models in git. Tested staged PowerShell install and selection redirects (29 on, zero off). Check fit, lights, seats and damage in game. Only two shop labels mapped.

## Batch 157 - local CR-X Si V3 (10e6354d)
Story Cars automatically upgrades a verified local V2 pack from Documents/ChatGPT/SqueeGTA/CRX-V3/pack3 and keeps own-cars-before-crx-v3. Same crx91 key. No vehicle data in Git. Tested Install-SqCrxV3 twice on a disposable V2 copy, verified both SHA256 hashes and ran Set-SqCarList with 73 compact redirects. Check head clearance, door damage, plate and street hoods in game. Integra unchanged.

## Batch 158 - CR-X V4 (247aa870)
Story Cars migrates the verified V3 pack from Documents/ChatGPT/SqueeGTA/CRX-V4/pack4 with a V3 backup. V3 user reports door stretching and curb damage. Its 85 mm seat drop put bounds 26 and 28 below ground. Restored full collision rebuild, V1 rig and seat movers on the 1991 Forza body. phys.py compared 1207 collision vertices and 58 local extents with V1. Only plate placement differs among child transforms. SiR lens materials and original Forza SiR mesh, V1 Honda and CRX meshes. Verified local migration twice and Set-SqCarList (73 compact redirects). Gameplay pending for doors, curbs, seating and rear trim. Integra deferred.

## Batch 159 - CR-X V5 (8d27d4a6)
Story Cars migrates the verified V4 pack to V5 using Documents/ChatGPT/SqueeGTA/CRX-V5/pack5 with a V4 backup. V4 still damaged at driveways and head clipped at stock height. Restored Forza cushions +65 mm and moved occupant anchors only 65 mm down and 18 mm back after HoldSeats. Raised low internal bounds independently. Local posecheck5.py verified all three rigs and rest5.py inspected collision. Forza wing replacements, OEM accessory fallbacks, black trim and amber front lenses. Tested local migration twice and Set-SqCarList with 133 compact redirects. Check seat height before and after curb contact, smoke and shop slots in game. Emotes unchanged.

## Batch 160 - CR-X V6 (e63a039b)
Story Cars upgrades verified V5 from Documents/ChatGPT/SqueeGTA/CRX-V6/pack6 with backup. V5 was seated correctly until contact. Rechecked V4 vs crx88, same local collision vertices. V6 bounds individual collision meshes including arch liner, doors and roof in XYZ, raises wheels 32 mm relative to body, keeps V5 seat records, fits front panes to crx88 extents, adds inset underside faces to painted upper panels as a shadow experiment. Local qa6.py checked three rigs, test6.ps1 ran twice with 133 compact redirects. In-game curb damage, post-impact pose, glass, stance and shadows unverified. No renderer changes or assets in Git.

## Batch 161 - verify the active CR-X pack (fbba0ffb)
The fbba0ffb play log coincided with V5 still installed and staged (7391ADBD). The Cars page was the only V6 hook. Set-SqCarList now upgrades selected crx91 before reading redirects and checks the resulting archive stamp. Use-SqMods displays the version. Local test161.ps1 twice on a V5 copy without Cars UI produced 133 compact redirects, V6 stamp 9B3E1DCD and V5 backup. Confirm-SqCrxSession rejected wrong hash. Check mods-session/cars/crx-session.log before diagnosing parking-stop damage. No new model or physics changes. In-game V6 behavior unverified.

## Batch 162 - CR-X choices (4a88f5df)
V1 means the 1988 US base with linked SiR panels (crx88). Do not confuse with standalone crxsir. Verified V6 in log, user reports severe bump damage. Keep both plus crx91 Forza V6 and separate crxhybrid V7 using standalone SiR rig, interior and lamps, garnet surround, +16 mm wheel centers, internal clearance, Blista inertia and adapted shop parts. Local CRX-V7/combo7, V6 backup, no models in git. Launcher on rtx3080-baseline. Local testCombo.ps1 checked 4/13/133/133 redirects, 133 on reselect. sync7.py compared all three 354-bone rigs against crx5, reconciled chassis box position. Check driveway damage, detached trim, doors, lamp seams and head position in game. No handling override.

## Batch 163 - Forza CR-X only (76660c74)
User direction supersedes 162. Forza crx91 is the sole CR-X base. No hybrid, new choices or merged shell. V1 (88 with linked SiR panels) supplies rig/collision reference. Local CRX-V8/pack8 from forza8, shop8, core8. Launcher on rtx3080-baseline maps previous CR-X selections to crx91 for this pack. Original backups verified. test8.ps1 ran V6 and V7 migrations, 4 keys each, 172 compact redirects, B970D02C. 168 shop resources including both Forza rear bumpers. 16 mm stance adjustment. Independent panel and exhaust deformation families, internal seat/exhaust clearance. Far blista2 still warns on seat bases, steering wheel and exhaust. Verify curb damage, doors, rear trim, lighting and traffic in game. No renderer/handling override. No models in Git.

## Batch 164 - Forza CR-X V9 (81062c29)
Read docs/crx-conversion-notes.md before vehicle conversion. V9 local upgrade 2BF0DA19. Four staged choices pass. Impact tuning and glass need game verification. Shadows unresolved. Preserve V8 rear and stance. No model files in Git.

## Batch 165 - Forza CR-X V10 (2a711a95)
Read docs/crx-conversion-notes.md. V10 local pack B51C47A6. Four launcher selections passed. Verify amber, mirror and trim paint, glass, exhaust and shadows in game. Keep models local.

## Batch 166 - Forza CR-X V11 (b1991440)
Read docs/crx-conversion-notes.md. V11 local pack 864D8743. All four selections passed. Preserve V10 windows. Verify engine, lights, exhaust, trim and shop seating. Rider lift after damage and missing shadows remain open. Keep models local.

## Batch 167 - Forza CR-X V12 (a5335376)
Read docs/crx-conversion-notes.md. V12 local pack 7BD75AB0. Preserve V11 approved exterior and steering. Verify smoke, rider, lamps, flames and cabin. Models remain local.

## Batch 168 - Forza CR-X V13 (6ee6b589)
Read docs/crx-conversion-notes.md. V13 local pack 8CAFB222. Indexed transform reconciliation and exhaust addon emitter changes. Check driving separately from shop preview. Models remain local.

## Batch 169 - Forza CR-X V14 (cf168587)
Read docs/crx-conversion-notes.md. Local pack D9DF9DC1. test14.ps1 passed all four choices. Check seat before and after impact, engine smoke and corners in game. Models remain local.

## Batch 170 - Forza CR-X V15 (291ce09a)
Read docs/crx-conversion-notes.md. Local pack 4AD131E1. test15.ps1 passed all four choices. Verify interior controls, body shadows, damage and driving exhaust. Do not propagate experimental geometry to other vehicles. Models remain local.

## Batch 171 - Forza CR-X V16 (d6a5a27b)
Read docs/crx-conversion-notes.md. Local pack 5DF93990. test16.ps1 and mocked sim16.py passed. Inspect [crx16] in vise.log for pose and impact evidence before further changes. Models remain local.

## Batch 172 - Forza CR-X V17 (bed5c1b9)
Read docs/crx-conversion-notes.md. Local pack 08A5E3DA. test17.ps1, doors17.py and simulated sim17.py passed. Verify bump, door and engine readback in game. Partial shadows open. Models remain local.

## Batch 173 - Forza CR-X V18 (4600e409)
Read docs/crx-conversion-notes.md. Local pack 340FAFB4. test18.ps1 and simulated sim18.py passed. Check door after impact, lamp appearance and [crx18] pose logs. Models remain local.

## Batch 174 - Forza CR-X V19 (487cb858)
Read docs/crx-conversion-notes.md. Local pack 82EB20F3. acceptance19.py, masks19.py, test19.ps1 passed. Check [crx19] and visible response in game. Models remain local.

## Batch 175 - Forza CR-X V20 (04e7a7b9)
Read docs/crx-conversion-notes.md. Local pack E386D557. Gameplay unverified. Models remain local.

## Batch 176 - CR-X V21
No runtime workarounds. Use vehicle data only. Read docs/crx-conversion-notes.md. Local pack 6523FBA3. Gameplay unverified.

## Batch 177 - CR-X V22
Vehicle data only. See docs/crx-conversion-notes.md for the offline mass checks and case fit. Local pack 34737DDB. Gameplay unverified.

## Batch 178 - CR-X V23
No runtime overrides. V22 failed in game. V23 static geometry corrections only, see docs/crx-conversion-notes.md. Pack 033FC794. Do not claim gameplay fixed.

## Batch 179 - CR-X V24
Local test pack D0C64BA9. V23 failed in game. Refit two front bumper variants, diffuser 21 and splitter 33 in three detail levels. Routed lower chassis surfaces through the existing ID 12 body material. Preserved V23 physics corrections. No runtime changes. All four aliases passed 181 redirects each. Bump damage and shadow coverage in game remain unverified.

## Batch 180 - CR-X V25
Local test pack E700017F. Explicitly set SQ_CRX_FLOOR=1 and SQ_UNUSED_POSE=1 before vehicle-port. V24 omitted both. V25 keeps V24 body geometry and shop refits. All three final rigs and child bounds match V23. Checked 8,840 lamp vertex records across detail levels against rigid bone IDs. All four launcher aliases passed 181 redirects. No emulator changes. Bump damage and shadows remain unverified in game.

## Batch 181 - CR-X V26 from e8bb7256

Local pack 3B44DE95. Triangle bits 21 through 31 must store the meshlet index for the RT decoder. Sequential decoding missed this defect. Rechecked all body levels and 177 shop resources. Rigid front indicators 128 and 132. Refit front bumper and towing 06, diffuser 08 and 25 collision bounds. fit26.py checked 249 attachment bounds at 80 mm compression and 0.035 pitch slope. test26.ps1 passed 181 redirects for all four aliases. Verify shadows and bump damage in game. No runtime correction.

## Batch 182 - Double T and CR-X V27 from f57d5b64

User confirmed V26 CR-X shadow fixed in game. Bump damage continued. Preserve triangle owner bits 21 through 31 on all exports. bike27.py corrected both CBR600RR variants and checked indexed triangle lookup at every level. fit27.py refit 54 skirt collision children and tested four wheel positions through 120 mm travel and 25 degrees steering. This removes a measured overlap on accessory skirts. Actual impact source unknown. test27.ps1 verified both bike choices and 181 CR-X redirects for each alias. Local pack BAADD426. Check bike shadows and front impact behavior in game.

## Batch 183 - CR-X V28 from d2e1f81c

Local pack 0A4510DB. Corrected four bumper deformation cluster boxes, 1,652 engine assembly owner assignments and rigid slot 33 vehicle-space XYZ records on the body and accessories. Preserve RT triangle ownership. test28.ps1 passed all four aliases and both Double T variants. inspection/live28.py matched all 180 active model resources after decompression in the staged install. Check panel motion and actual engine health loss separately over bumps. In-game result pending. No emulator changes.

## Batch 184 - CR-X V29 from 7a89f72c

Local pack 6B30E7D3. Rebuilt SiR with four complete Blista suspension assemblies translated to CR-X track and wheelbase. Removed 16 mm wheel lift and preserved donor link lengths, wheel and disc offsets. verify29.py validated all 128 suspension bones and all 55 stock damage groups at three detail levels and unchanged 177 fitted parts. test29.ps1 passed V28 upgrade, four aliases and both Double T variants. inspection/live29.py matched all 180 decompressed resources. No emulator changes. Check bump damage, corner lenses and stance in game. Runtime result pending.


## Batch 185 - CR-X V30: shop parts' solid shapes, and a recorder

**What the comparison of builds shows** (V29, V4, the '88 of own-12 to own-17 and stock, all three detail levels):

- V4 (which took damage) has the same solid body, groups, masses, inertia and bones as own-17's '88, bar the rear plate, exhaust and lamps. The body's
  collision is therefore not what tells them apart, and V5 to V29 mostly reworked it. Before reshaping the body again, compare with V4 and own-17.
- The one confirmed fix (own-12 to own-13/14) was solid shape standing out past the nose: the chassis reached 2.16 m, the body 1.91.
- Shop parts are fragments with a solid shape of their own. Most of V29's are 10 to 18 vertex stand-ins, drawn as nothing, with the donor's
  full shape. Placed by their real mounts: splitters 02/24 18 cm past the nose and lowest at the front, splitter 33 11 cm, canards 10 cm, rear plates
  of `bumr_offr` 35 cm behind the tail, exhausts 2 to 4 cm below the floor. The Sport and SiR bumpers' (`dmg_mod_bumper_f_002/003`) number plate shape was made
  for the mount `bumper_f`; `attach` hung them on the chassis, so it stood behind the right front wheel, 9 cm out of the body.
  V4 to V23 did that to splitters 24 and 33 as well (`attach CE82C05E/BC9C6687`): a 1.6 m slab from the middle of the car to 76 cm out of its right side.
- Earlier checks (contacts.py, fit26.py) only looked at height over the ground. **Rule: a part's solid shape is checked in the car's space, by its real mount
  after `attach`, against the body on all six sides and against the wheels, steered too.** A re-hung part needs its solid shape moved too.

**V30** (own.bin 89F713C6, `fit30.py`): uniform scale and shift of 108 shapes (36 parts, three levels) so each is inside the body (x 0.76, y -1.72 to 1.76,
z from -0.14), front ones ahead of the wheels, rear ones between them. Roof parts and spoilers as they were. The car's file is V29's byte for byte.
`scripts/CrxLocal.ps1` puts it in (one row a version from now on). Which parts were on the car when it broke is not known (the save is encrypted), so that this
is the cause is **not proven**; the next session's log says.

**Recorder** (`scripts/car-hit-log.luau`, staged while VISE runs and the CR-X is picked): reads only. `vise.log`, `[hits]`: every loss of engine or body
health of the car being driven, speed before and after, and the CR-X's fitted parts. Ctrl+F9 on an empty flat road: drop test of `blista2` (three, the game picks
their parts) against stock `elegy`, `jugular`, `sugoi`, same heights and speeds. It never writes to the player's own car.

## Batch 186 - CR-X V31: the engine's damage point, and the first pane's invalid numbers

**Recorder's first session (V30, no shop parts fitted):** a curb at 12.4 m/s, speed lost 0.5 m/s: engine 1.000 to 0.414, body 1.000 to 0.986. The
drop test on flat ground: `blista2` as good as `elegy`, `jugular`, `sugoi`. So V30's shop parts were a real defect but not the cause, and landing hard is fine.

- `data.rpf/data/damage/vehicle_damage_info` (opensix `gta6 meta-export`) holds the rules. Cars take definition `995ABCA3` ("car"): its rule `BCA5CEBE` damages
  `engine` from hits in a box of FIXED size about the bone `engineblock`: 35 cm to each side, 40 back, 45 ahead, 25 down, 35 up. It does not scale with the car.
- Gap from that box to the nose, 22 stock cars: 11 to 58 cm, mostly about 30, stock Blista 28. The CR-X: 8, the least of all, since the port scaled the bone's
  place with the body (0.84) and not the box. The body was raised later and the bone was not: it stood at the floor, stock 9 cm above.
- Compared with stock and NOT different: wheels against arches, engine solid's cover, weights, groups, records of the damage model (all only sized or moved).
- `+F0` ("VGWH", the breakable panes' matrices): the resize divided by zero in the first pane, whose matrix is empty in the game's own file: four NaN, in every
  build since the '88 and at all three levels.

**V31** (`fit31.py`, own.bin A7769C89): bone `engineblock` 22 cm back and 10 up, `engine` 18 back (default and inverse matrices too), children and the solid shape
compensated so nothing drawn or solid moves; the four NaN are 0 as in stock. **Rule for conversions: after a resize, put `engineblock` so that nose minus bone is as in
the donor (0.75 m or more), and check +F0 for NaN.** Not verified in the game yet: that the box is centred on the bone is read from the rule's numbers.

**Height:** the body is not lifted. The tyres are the Blista's (0.65 m; the car's own are about 0.59) and stand 1 to 2 cm under the arches, so the body cannot go down
before the tyres are smaller. Open. **Corner lamp flat after a hit:** owners of lens, case and lamp are right (each its own bone); not explained further.

## Batch 187 - CR-X V32: the damage cage, and the 1.6 s freezes

User on V31: "same issue in game btw"; "when it spawns in or takes damage the game hitches hard".

- **Damage:** at the first damage the game rebuilds solids and bones from a cage whose numbers were still the donor's. Proof, layout, the tool
  (`scripts/car-tools/prep/damagecage.py`) and what was ruled out: `docs/vehicle-modding.md`, "The damage cage". V32 (own.bin C1E1A4C1) = V31 with it run on
  `blista2`; `_mid` and `_hi` unchanged. **Confirmed by the user (12-27): curbs no longer wreck it.** Run it on the Civic and the Integra too when they are next built.
- **Freezes: our own recorder** (`car-hit-log.luau`, batch 185). Its list of fitted shop parts took 1.6 s, on entering the CR-X, on every hit and in the drop test
  (1609.7 and 1603.3 ms in the play log, at those moments). Taken out; the rest of the recorder stays.
- Knee Down took any car for a new one every frame (3 calls and 2 log lines each). `Repair-SqKnee` puts that line right in the session's copy only; the player's file and
  its settings stay as they are.
- Tested: V31 to V32 upgrade, 181 redirects; `Test-StoryMods.ps1`; the tool gives V32 back to rounding.

## Batch 188 - CR-X V33: the cabin as Forza has it

User: "all of the stock interior plastics, dash, board, etc is all solid dull gray ... i just want it to look accurate color-wise"; "the center dash vent looks rhd still".

- Cabin colours, dials and symbols from Forza's own materials and textures; centre stack and console turned for left-hand drive, pedals moved from the passenger's side, the
  solid panel over the dials gone. Rules for the next car: `docs/vehicle-modding.md`, "The cabin's own colours". V33 (own.bin 97897E3A), from V29's port input through all later steps.
- Dash, doors' plastics, console and pillars no longer follow the shop's interior colour (they did through IDs 41 to 45, 49, 55); seats and the doors' cloth (46 to 48, 54) do.
- The dials are a picture: the needles do not move. The speedometer is in km/h, as in Forza.
- Tested: renders of the close and mid files, solids and damage cage as in V32, V32 to V33 upgrade. **Confirmed by the user (12-27): "you got the car right".**

## Batch 189 - Darner's picture fixes, a switch each

User: "ill test while you add the darner stuff". Five things from Darner (GPL-3.0-or-later), checked against our own code first:

- **Texture sharpness** (`sampler.rs`, `LARP_UPSCALER_MIP_BIAS`; **on**): the sampler's second number (word 12) was never read, so under DLSS textures came up to two levels
  too coarse. Not the same as `LARP_TITLE_MIP_BIAS` (the -1.5 by hand on Series S, still left out).
- **Textures at an angle** (`LARP_ANISO=16`), **tree shadows** (`LARP_SUN_LEAVES`), **leaves at night** (`LARP_NIGHT_LEAVES`): **off**, so that the user looks at one at a time.
- **Reflections' second list of tiles** (`reflection_tiles.rs`): always on. Only matters when global illumination leaves Ultra during play.
- Shaders: the changes sit in the same sources under a define (`shaders/replace/README.md`); without it all 20 sun programs compile to the same bytes as before. The shaders
  are all compiled once more at the update, but the normal ones do not change.
- Left out: Darner's "Sharper textures" (ac46af5b4; more video memory, never measured by them).
- Rows by "Distant objects" on the picture page, in both launchers (one script). Tested here: cargo check for Windows, 42 shader variants compiled, unit tests. **Not seen in the game.**

## Batch 190 - CR-X V34: doors with an inside, damage coordinates that stay on their patch

User, with pictures: the inner door panel out of place with the door open on a whole car, and trim pulled into strips after a hit. "make sure youre updating the conversion markdown with new
info ... so we can cleanly convert these forza models without 30 versions".

- **Out of place:** nothing was. Forza's doors never open, so there was a skin, a card and no door between. `scripts/car-tools/prep/forza-doors.py` builds the edge and the window frame's inside.
- **Strips:** the converter let damage coordinates run past 65535 and start at 0 again. Stopped at the edge in `scripts/car-tools/opensix-crx.patch` (which also holds all converter changes made for V17 to
  V29, until now only on the PC); `prep/damagewrap.py` counts and mends finished files (70 of the shop parts).
- `docs/vehicle-modding.md` now starts with a checklist with numbers, the build order and the converter's switches. **Keep it up to date with every find about vehicles** (standing wish of the user).
- V34 = own.bin 3E3B3F9C. Tested: door rendered open and shut, cage and seats as V33, V33 to V34 upgrade with 181 redirects. **Confirmed by the user (12-27): "looks and feels great".**

## Batch 191 - CR-X V35: seat colours, side marker, black behind the grille

User, with pictures: "could you map the interior stock seats a little better so they line up"; the fender's marker "has a weird colored piece to it following 'trim'"; with the sport bumper,
"the black behind the grill ... goes all red too"; "the back of the custom bumpers and grills should remain black whenever 'trim' is selected".

- All three were paint areas set by place instead of by material. `scripts/car-tools/prep/forza-areas.py`; rules in `docs/vehicle-modding.md`, "Which face gets which paint".
- V35 = own.bin 201CDCFC. Tested: renders by ID, cage and seats as V34, only six shop files differ, V34 to V35 upgrade. **Not seen in the game yet.**
- V34's first start stayed black after loading (1 draw a frame, the title paused, 3 minutes); the next start was fine. Never seen before in 12 starts. Cause not known; look here if it comes back.

## Batch 192 - CBR600RR reviewed against the CR-X's rules (nothing built)

Review only; the bike in the game is unchanged. Results in `docs/vehicle-modding.md`, "Bikes: what differs from cars" and "Wraps and liveries". The user's three asks:
1. Fairings and design by their photos: engine covers and frame rail are painted as fairing now; the tank's band should run into the fairing, not end in a ball at the cap.
2. Shop parts that swap (mirrors, exhaust, seats, screen, tank, handguards, mudguards), moved to fit the CBR; what doesn't fit looks stock; a plate option without the plate.
3. The design only with the livery "Dinka Racer", with the black front panel, HONDA on tank and belly, and "CBR Racing" on the black panel beside the engine. Without it the bike is one colour.
   Needs: which mask value gives which paint (two pictures of that livery on the CBR in the shop would show it).

## Batch 193 - Knee Down comfort preferences

User requested speed wobble 0, wind pressure 0.25 and first-person vehicle FOV 105. One-time launcher settings change in both local script copies and picture INI; future edits stay. Tested exact changes using installed file copies, verified one-time behavior and parsed launcher scripts. User confirms CR-X V35 now fully works with all mods. Next conversion follows the updated guide in docs/vehicle-modding.md. No vehicle files changed.

## Batch 194 - CBR600RR V2: shop parts, one entry, Dinka Racer as its own design

The user's three asks of batch 192, "theres only 1 double t option", and "a seperate vehicle conversion markdown for motorcycles". On top of ChatGPT's R34 V1 (its 60 files and every other car byte for byte the same).

- **No livery ever showed on the CBR** (seen by the user): all paint was in the frame's material. Fixed in the converter, `opensix-livery.patch`, switch `OPENSIX_LIVERY_PAINT`.
- Dinka Racer = the 600RR design (red and black, HONDA on tank and belly, CBR Racing on the black panel, 600RR on the tail). Without it one colour, the front panel too. The entry that was tribal shows Dinka's old picture.
- The pieces are on the bones the shop hides; mirrors, screens, exhausts, caps, handguards and plate mounts moved to fit; third plate mount = tail tidy without plate; the seats look stock.
- `CBR600RR V2` in `scripts/CrxLocal.ps1` (pack local, `cbr-v2/packs`, own.bin 63540659, goes on R34 V1); the white variant is gone. `Set-SqOwnPicture` puts the design into a copy of the sticker file at Play.
- Guides: new `docs/motorcycle-modding.md`; liveries rewritten in `docs/vehicle-modding.md`.
- Tested: renders of both sides, front and top; every moved part drawn on the bike; R34 V1 to V2 upgrade, design on, off, with and without the real logos (hashes) in a scratch folder. **Not seen in the game yet.**
- Open: the bike's balance point still the donor's (2.7 cm low); far model without livery not looked at; livery material on the other donors.

## 2026-12-28 â€” R34 V3 exterior detail and paint (built; not in-game tested)

User feedback: solid grille and black badge, missing front-mount intercooler and street fog lamps, roof material did not work, front indicators grey, tail glow pink, rear bumper lamps should be white/red. All four front options and rear bumper alternatives rebuilt locally with correct IDs and original grille/core detail. R34 roof separated to ID 4; native Elegy-specific variation dependency patched (five tables) for six fixed paint IDs 225â€“230, verified by readback. StoryMods now accepts multiple redirects for the same selected mix. See docs/vehicle-modding.md.

Pack `r34-v3/packs` installs only on exact V2 seven-file hashes; own.bin EE8D28C32B43D41F60426E5C4C4A4C8E26D240CF8CFFE41FDE5FF2B5EF1ACA71; launcher update makes an atomic verified backup. The CRX, CBR and other vehicles' 291 redirects/payloads, independent metadata and picture file are unchanged. 21 changed bumper resources have V2's exact collision bounds; suspension anchors unchanged; no cage inversions. Front material-ID projections checked, not yet observed in game. The shop lenses are opaque shader approximations; verify actual lamp appearance, light behavior and tail glow in game.


## 2026-12-28 - Spotify App story launcher
- Spotify App appears directly below Custom Radio, off by default. Enabling either turns the other off; stale dual-on settings favor Spotify at install/session construction. Both remain independent of other story mods and VISF.
- Import the player's exact local Downloads ZIP (SHA-256 pinned); never upload or redistribute its contents. The five required files are spotify_phone.asi, the author's patched vi_radio.asi and vi_radio.toml, spotify_phone.luau and its icon. Keep the normal VISE core, proxy, Luau plugin, profiles and common libraries. The companion vi_radio updater must remain off. Only the five runtime files are copied/removed during switching; Custom Radio data is retained.
- Local package documentation and license notices retained. Original package is French, but the session now applies the English localization below. Requires desktop Spotify/Premium; optional account linking for library/search. Author notes the Spotify developer terms restrictions. No Spotify playback, plugin execution, or game launch was performed during testing.
- Test-SpotifyApp.ps1 verified actual local ZIP hashes, exact staged assets, idempotence, companion updater setting, isolation from VISE and Custom Radio data, and exclusion. Test-StoryView.ps1 covers the UI order, both directions of exclusivity and settings readback. Game/runtime compatibility remains to be verified by the player.

### Follow-up: English UI, Spotify renderer and wheelie execution budget
- User's live log from 7cff6de confirms Spotify native plugin ready, companion loaded as plain ASI, station inserted, tile landed, and repeated phone requests received. VISE reported frame generation safe mode, skipping in-process DX12 hooks even though FrameGen2=off (DLSS upscaler on). Spotify needs this renderer for the phone screen. Spotify-only session config explicitly sets enable_overlay=true and frame_gen_compat=off, following VISE's own diagnostic. If FG or its trial is configured on, Play gives a clear incompatibility instead of silently changing settings. Other sessions keep their existing VISE config. Runtime renderer fix still needs a game launch.
- English patch (scripts/mods/spotify-english.json) is deterministic and verified by original/runtime SHA-256. Translates player, library, search, login, controls, generated Liked Songs and native plugin error messages at display time. Native .asi files, original ZIP, credentials, song/user playlist names, and protocol keys unchanged; external account-linking webpage stays in its compiled French.
- Same live log shows wheelie FK accepted, seated displacement measured, then TwelveOClock.luau:593 exceeded VISE's 120000-step callback budget while fitting/validating. VISE stopped the vendor tick. Replaced the nested 32-candidate work block and 11-solve validation burst with one candidate or one blend sample per tick; begin early and reject unreachable legs before expensive arm solve. Separate rig calibration and IK callbacks. Head orientation now uses measured live bone orientation with bounded relative pitch/roll, not an assumed absolute axis orientation (user saw a 180-degree snap).
- Offline PUC Lua instrumented synthetic runtime: worst callback fell from 904500 to 71000 instructions including mocked native/FK work, with 30/60 Hz auto-stand, Circle/B, landing/rearm and head-angle assertions. PUC count is a proxy, not Luau's exact count. The 16 local real skeleton/seat/pitch fixtures validate all 11 blend poses, 12-67 fit work ticks (under 2.5 s at >=30 FPS after calibration); no live game assets committed. Test-SpotifyApp verifies original ZIP, translated copy, exact companion binaries, config and mutual exclusion. No live game files touched. Confirm phone rendering and actual stance in the next game run.

### 2026-12-28 - Rider Stances off switch
- User confirmed Circle/B toggles; requested a way to disable custom animations while the stance is being investigated. Added Rider Stances directly below Twelve O'Clock in its Wheelie tab, default on to preserve existing behavior, stored with the vendor's existing settings. Off gates the existing stance controller so its owned overrides and camera displacement are released, physics and first-person wheelie camera remain intact. The launcher patches only the existing default, one settings row and callback gate, with exact anchor checks and idempotent repair. No live install changed.

### 2026-12-29 - Spotify native handset renderer and latched input
- Supersedes the older French overlay-only package: import the player's exact local SpotifyAppMod-v1-3-0-with-VISE-0-9-8.zip, with the five plugin/script/icon/config hashes pinned. VISE 0.9.10 stays unchanged. The new plugin owns the handset renderer and its stock phone-app clone; preserve built-in English, and retain F8 fallback if the phone is closed. Stale installs upgrade at Play. Guard repeated phone callbacks and wait for the launch button release so Library/account-link screens remain open after a tap.
- Actual local ZIP import, upgrade, idempotence, exclusion, English defaults, input-release/repeat-callback regression and fallback passed offline. No plugin binaries or archive redistributed. Native phone rendering and controller behavior still require in-game confirmation; no game or live install touched.

### 2026-12-29 - Rider pose correction: native seated body and single-root knee-knocker
- User confirmed Circle/B worked but seated body and knee-knocker were wrong. Live readback previously reported ~0.19 m intended head lift vs -0.08 m measured. VISE 0.9.10 skips shared animation stand-ins (flag 0x8000); the earlier solver incorrectly tried to translate both sibling Pelvis and Spine_Root through those channels. Accepted batches were not proof of visible transforms.
- Seated now sends four additive neck/head rotations only; no limb, spine, pelvis or root rotation/position overrides. The first-person offset follows the measured head relative to the native upper spine. Standing fit changes one root position in ped-entity coordinates, keeps all child offsets untouched and moves torso at Spine0 rather than the shared roots. Left knee contacts rear seat, ankle lies rearward/outward and above the tail; native right foot contact and both grips remain pinned in the solve. Mode changes clear previously owned rows because set_many merges.
- Before auto-stand, a bounded 75 mm ROOT motion probe validates actual native bone displacement. If ignored, no limb overrides are issued; if settled native knee/hip/grip contact differs from the fit by over 120 mm, release to the stock seated body for the current lift. This protects against unmatched rig channels instead of leaving a distorted player. Keep the existing 2.5 s timer, contextual Circle/B, landing latch, and disable switch.
- Offline 16 real rig/seat/pitch fixtures validated child offsets (including both root siblings), knee and brake/grip constraints through 11 blend samples; synthetic native mock tested writable/shared root, distinct ped/bike axes, native seated bone equality, camera, controls, off switch, and landing, max 71,100 PUC Lua steps including mock natives. Actual game root writability and final visual pose still need in-game confirmation. Vendor Lua/physics, VISE core, cars and live installation untouched.

### 2026-12-29 - Wheelie follow-up: folded ankle, absolute contact targets, repeat lifts
- User saw a toe-drag-like pose and automatic stance disappearing after landing. Live VISE log confirms multiple successful 69-74 mm root probes and automatic attempts, then root error 78-114 mm and knee error 93-288 mm, causing the contact safeguard to drop subsequent poses. Early reference + additive standing rotations followed a moving wheelie clip instead of pinning the actual contacts. A short landing also lost its contact counter on immediate re-lift, leaving the landing latch set.
- Refresh reference once wheel-up; preserve the native seated neck-only approach. Standing now uses absolute root target converted through both vehicle and ped entity origins/bases, and absolute child rotations solved against the current ROOT/Pelvis/Spine_Root orientations and positions. Those shared sibling channels remain unwritten. Root capability probe now verifies absolute position before committing the limbs. Contact rejection requires three failed settled samples rather than a single transient frame; actual knee, boot, right foot and grips are monitored.
- Left shin folds up and rearward beside the pillion with real segment lengths and a pitch-dependent target; the sampled toe axis (tag 53081) aims rearward/upward, not toward the road. Knee is centered just above the rear seat, not below/toward the tire. Physical touchdown or released assist below road-level pitch re-arms the next lift even if ground contact lasted only one tick; a failed lift does not poison the next one. Keep 2.5s automatic timing, Circle/B and Rider Stances switch.
- Offline 16 player/seat/pitch fixtures check all blend samples, joint offsets and contact, and ankle/toe world height at 30/45/60/78 degrees. Mocked native regression includes 10 cm stock root drift, shared parent rotation, different entity origins/bases, pitch changes while raised, rapid consecutive lifts including a failed root probe, camera/controls/disable, 82,700 PUC Lua steps max. Actual native render and pose need in-game confirmation. No live installation, VISE binaries or vehicle files changed.

### 2026-12-29 - World-height knee-knocker and headgear attachment follow-up
- User's latest live log showed successful standing solve (joint contact errors only 9-24 mm), but screenshots still looked seated and hat/helmet lagged or stayed put. User's actual vendor Twelve O'Clock height setting was 78 degrees; previous fit was made near 55 degrees from an early 38-43 degree sample. Logged head local offsets e.g. -0.13 m forward axis, +0.30 m bike-up at 78 degrees are actually about -0.065 m WORLD vertical. The old solver was accurately solving the wrong target.
- Use the vendor's existing dial.height directly, no physics/settings changes. Refresh near the chosen balance angle; rank hip and torso candidates by world-vertical head/hip lift, not bike-local Z. Knee contacts the leading portion of the pillion (29% of the measured driver-to-rear seat separation, capped at 12 cm), straighten neck within 22 degrees, look toward world horizon using PH_Look's verified local axis, bounded head correction. Preserve both hands, brake foot, folded shin, existing transitions and controls. Live readback now records true world height as well as local contact targets.
- Both inspected player skeletons contain SKEL_Head > BM_Head (tag 15074) > PH_Hat (60761) > PH_Hat_loc (37762); PH_Head (57278) is also under BM_Head. Capture their native local transforms before pose. Refresh actual child attachments via the game's existing ENTITY::PROCESS_ENTITY_ATTACHMENTS(Entity), hash 0xB3184092721004CE; signature verified in the game's native map and ragetools/vi-natives. If a measured headgear helper loses its original local relationship, include just that native local transform in the pose batch and verify its readback; if unsupported, omit it safely. Never detach/recreate or move props as independent entities. No changes to VISE binaries or car models.
- Offline 16 real skeleton/seat/pitch fixtures pass contact/length/ankle checks: at 78 degrees the female sport-bike head gains 0.235 m world vertical and hip 0.150 m. Mock native tests additionally reproduce frozen BM_Head, a cached external hat, verify restore and attachment refresh, world-height/horizon gaze, quick touchdown and rearm, controls/camera, root probe, changing pitch/clip, max 83,000 PUC steps (proxy). Actual headgear behavior in game still needs confirmation; the VISE FK hook can skip shared channels. No live installation modified.

### 2026-12-29 - Restore automatic rider stance when the preferred fit is rejected
- Current live log shows two attempted calibrations (36.3 and 61.1 degrees) followed by 'no safely reachable rear seat; seated only'. No error, disabled setting or missed Circle edge; the new preferred fit itself rejected the seat/limb geometry and nulled rear for the whole lift. The previous live implementation had actually reached the pose.
- Restore the earlier successful wheel-up calibration timing (42 degrees or 1.1 s). Prefer the world-height target at the configured dial angle, but remove the unnecessary pelvis-plane/positive bike-Z gate when real segment reach allows world-height lift. If the high profile has no geometric candidates or spends 20 work items without a validated pose, try the previous proven rear-seat point (+15 mm forward) and original 55-degree-minimum sampled-angle candidate ordering, then a middle seat target. Keep actual knee, grips, brake contact and root verification. If refreshed sample fails, try the retained original lift reference once; if all fail, retry on significant clip-angle change. Never globally disable the stance because one profile is infeasible.
- Tests simulate both empty high-fit candidate sets and a nonempty but unworkable preferred search, then assert the real legacy fit activates on the same lift; repeated 30/60 Hz wheelies, toggle, headgear refresh, world height and root/limb checks continue passing (83,000 max PUC proxy). Both 16 real-fixture sets (preferred and legacy) validated offline. Live appearance and which fit this bike selects remain unverified; fallback may stand less tall than the preferred world-height fit. No live files edited.

### 2026-12-29 - Upright knee-knocker and initial wheel-up hitch
- Live 2845989 log selected the preferred height fit, not legacy; native contact errors were 9-35 mm but world head rise was only 0.15 m at the actual 59-degree pitch (78-degree configured height). The left calf was directed approximately horizontally behind the bike; accurate FK was reproducing the wrong geometry. CBR preview mesh measured the leading pillion surface at bike-local z ~0.50-0.52 and y -0.50 to -0.65; Double T rear anchor is y -0.720, z 0.484. Place the primary knee near that forward pillion zone (46% of seat span, capped at 0.20 m, 0.09 m over rear anchor) with left ankle folded upward in WORLD space (48-degree fold above horizontal, not 5-degree), while preserving actual length, brake foot and both grips.
- Unfold the six actual spine segments with FK, instead of rigidly rotating the native sport-bike crouch. Preserve bone offsets and solve arms against the new shoulder positions. Existing root probe, headgear correction, native seated neck-only stance, Circle/B, landing/rearm and settings retained. Allow 36 preferred search ticks before falling back, still only one work item per frame. Real female sport-bike fixture at fitted 78 degrees: +0.326 m world head lift; evaluating the same fit at live 59 degrees: +0.273 m head lift, head 0.309 m above grip, ankle 0.301 m above knee. These are local offline fixtures, not a claim about actual game rendering.
- User also observed a short hitch right when pulling the front wheel up. Initial synchronous whole-rig sample (28+ bone frames with four coordinate calls per frame) replaced by a five-frame neck-only sample (15 coordinate calls); defer full coherent rig sample until 0.45 s or later after the stock clip starts to settle, derive the third basis axis from measured X/Y after orthogonality validation, retain retries. No new thread, physics or camera modification. Benchmark wall time in actual game still requires confirmation.
- Log the true calibrated reference joints/seat and projected knee/ankle/hip/head heights once the pose settles, so an incorrect live fit can be replayed using its actual measurements rather than another guessed rig. Offline 16 male/female sport/dirt rig/pitch fixtures and transition samples pass; mock regression tests cover first-callback native read count, elevated ankle, upright head, contact, root/gear, repeat lifts and button/disable/camera (78,400 PUC steps proxy). Vendor patch and staging tests pass. No game install, car pack, VISE binaries or Spotify changes.

### 2026-12-29 - First-use FK warmup and native attachment processing
- New live ef66144 log confirms FK bridge lazily installs on its first set_many call, consistent with the user's remaining hitch occurring only on the first wheelie. Warm it once on a valid grounded sport/dirt bike using one identity additive head quaternion with existing 130 ms TTL, no visible motion or stance/camera/input changes. Do not warm while the stance switch is off, UI is open or player cannot use the bike.
- In the same log, sampled Head/BM_Head/PH_Hat/PH_Hat_loc/PH_Head transforms tracked their native parents (0.000 m, 0.0-1.2 degrees drift) despite visible hair/helmet glitches. Do not force PROCESS_ENTITY_ATTACHMENTS every tick or on every reset when the engine is already processing attachments. Retain a single delayed explicit refresh only after writing a helper whose measured local transform actually drifted; normal and dynamic hair bones remain native. This addresses a likely native-vs-FK refresh race, not proof of a visual fix.
- Log calibration in short <=230-character rows, paced at one row per frame, once per ped/bike pair. The earlier >256-character record was truncated by VISE and not sufficient to replay the user's actual live calibration. Tests assert a grounded one-shot identity, no manual refresh for intact gear helpers, exactly one refresh for an observed frozen helper, complete bounded diagnostic rows, and prior controls/contact/transition behavior. User is preparing a motion-reference clip; leave pose-angle refinements for that reference. No vehicle/launcher/physics/camera changes.

### 2026-12-29 - Three user-selected wheelie stances and actual bike-driven body bob
- User supplied the video reference (YouTube Short MeA_qhrRMk0), requested manual seated / Circle knee-knocker / Square stand-up instead of forcing automatic knee-knocker. The early seated pose is now default for the entire lift unless the player selects a contextual style after 2.5 s. Circle/B selects knee, Square/X selects stand, pressing the active stance button returns to seated, pressing the other transitions directly. Both prompts appear only for validated fits with the game camera, controller and HUD active. No R3/L3 or frontend bindings changed. Root probe is performed only on explicit first selection, not when waiting seated; if the channel cannot move, hide both elevated options and keep seated. The existing Rider Stances setting and landing/rearm latch remain.
- Staggered reference has different foot placement; the converted CBR/Double T model exposes rider/rear seat anchors but not a verified rear peg locator. Stand-up therefore uses both existing rider foot contacts and both grips, raising pelvis by a solved leg reach rather than inventing an anchor. Knee-knocker revised toward the reference (calf trails near tail in bike coordinates, ankle lower in world space, boot points downward/outboard); keep the rear seat knee, right brake contact and grip constraints. Relaxed seated upper-spine/arm fit keeps native pelvis/legs and grip positions, using a measured leftward neck chain and horizon gaze, falling back to neck-only when shoulder geometry cannot close. No body translations for seated. Direct cross-style transition blends targets then re-solves real limb lengths each frame, not interpolating incompatible absolute bone rows.
- User requested body bob matched to bike rather than wind: body posed in moving bike frame; additionally filter actual bike-origin vertical velocity to add bounded relative root compliance (max 18 mm), re-solve hands/feet and skip only the optional bob if reach is too tight. No periodic fake sway or changes to physics, camera configuration, or vendor script. Preserve prior grounded FK warm-up and conditional headgear locator correction.
- One fit work item per callback, interleaved independent knee and standing searches; bounded standing candidate set. Synthetic tests pass manual prompt gating, no unsolicited root motion, direct knee/stand exchange, same-button sit, all four foot/grip contacts when standing, knee contact, actual bike-bump response and settling, native seated lower body, upper-body grip contact, 30/60/120 Hz landing/rearm, controller/disable/camera and frozen gear helper; max 78,700 PUC Lua steps proxy. Local real male/female sport/dirt fixtures validate knee 30/45/60/78-degree fit and stand at 60/78 with 21 direct blend steps at live 45/59/78; seated female sport fixture lateral head shift ~0.10 m. Launcher patch/staging tests pass, no live installation modified. Actual appearance, controller action suppression for Square on the live default scheme, and animation timing need user gameplay verification.


### 2026-12-29 - Stance clearance, smooth blend, hair root and FP view follow-up
- Latest live 30fef66 log contained a complete 29-bone CBR/Lucia calibration and contact errors <62 mm. Replayed that exact local sample (not committed): prior stand fit placed the head only 0.029 m behind the grip at 59 degrees; new score uses sampled pitch, arm reach and rearward shoulder clearance. New stand head is 0.238 m behind grip and +0.322 m above stock at 59 degrees; both existing pegs and grips remain the IK contacts. Knee calf direction shortened rearwards and raised slightly in bike space (not a toe drag or heel kick). Seated head lean is modestly increased. Existing bike-driven bob remains.
- TrueKeys emulates XInput (live LARP_PROMPTS=xbox), so VISE's controller-family detection does not identify the user's PlayStation controller. Deliberately draw Circle/Square face glyphs regardless of the virtual device; raw B/X edges unchanged. Full-first-person native can qualify the contextual HUD even if the generic gameplay camera flag disagrees, excluding cinematics. Stand search is independently bounded, with smaller-lift fallback and a paced continuation if the player selected knee before stand was fitted. Either unavailable pose remains safely hidden.
- Manual blend is cubic, 0.82 s, direct exchange without clearing owned rows; final 22% of elevated stance also reduces native override weight to zero, then fades seated upper-body/neck back in. Descending uses a 0.48 s fade instead of clearing on a single touchdown callback; immediate re-lift resets the latch. Root capability probe eases up and down. Brief IK failure retains immutable last good solved rows; persistent failure fades to native seated instead of an immediate snap. No changes to riding physics, brakes, FOV or stance settings.
- The real female skeleton has Ponytail_Root under BM_Head and OH_Head under SKEL_Head. Sample these helpers if available; repair only measured >60 mm hair root positional drift, never freeze hair rotation or simulate hair manually. Other headgear repairs conditional as before. This does not prove the game's hair mesh/culling behavior is fixed; verify appearance with the user's helmet and hairstyle.
- Publish calibrated eye displacement continuously during an eligible lift; viewport alone decides first-person driver eligibility. Position follows solved head plus a measured forward-axis eye offset, with 0.6 m bound, eased handoff, refresh heartbeat even for unchanging values, no camera-angle writes, no third-person changes. One viewport-consumption log per run distinguishes script publication from actual application. Existing Knee Down horizon/normal look untouched. Tested offline standalone Rust mailbox (4 tests, including actual temporary-file poll and first-person gate), cargo check --offline -p larp-hle, 30/60/120 Hz state math and synthetic runtime including FP gameplay-flag disagreement, XInput PS glyphs, primary fit failure, direct transition/no clear, native handoff, transient IK failure, simulated frozen hair anchor, stationary mailbox heartbeat and contacts (max 78,700 mocked PUC steps, proxy). Real local fixture and actual live calibration replay passed; user gameplay still required to verify hair, camera visibility and final animation. No live files edited.

## Batch 195 - CBR600RR V3: the user's list after riding V2

On top of ChatGPT's R34 V5 (its 255 entries of other vehicles compared one by one: none different).

- **Liveries over the sprayed colour** (V2's painted the bike red whatever the spray): black and logos only, everything else is the paint. Dinka Racer with HONDA (belly in the font the user sent, wing logo in the tank's black),
  CBR Racing, now smaller, in the nook, 600RR on the tail and a black mark above the headlight; Grease Nation Racer the same without any logo. The tribal entry is the game's own again. Pictures are 4096 instead of 2048.
- **Paint:** frame, subframe, swingarm and passenger pegs are frame material; engine covers, headers, bolts and chain are engine material; calipers their own. Front mudguard goes with the body.
- **From the Double-T:** front and rear discs, chain, sprocket, kickstand, gas cap, the working dash.
- **Fixed:** flames at the pipes' mouths, blinkers stay with aftermarket mirrors, tail tidy without plate and without the square (it was the tail lamp's hidden lens), grips moved to the rider's hands.
- `CBR600RR V3` in `scripts/CrxLocal.ps1` (pack local, `cbr-v3/packs`, own.bin 3D19BF84). `Set-SqOwnPicture` takes pictures added behind the file's end, gives the logos' copy its old length back and clears the
  earlier design's copy when it was another file. `Test-StoryMods.ps1` covers that and has the wheelie scripts in its made-up launcher again.
- Tools: `opensix-keep.patch`, `prep/bike-parts.py`, `move-parts.cs`, `livery-pictures.cs`, `livery-records.cs`, `livery-bake.py`, `livery-double.json`.
- Tested: renders on red, white and blue; pictures and records read back; all launcher tests; R34 V5 to V3 upgrade in a scratch folder, the sticker file as made. **Not seen in the game yet.**

## Batch 196 - CBR600RR V4: dash, exhausts, one-piece vinyl, mirror names

The user's list after riding V3. On top of V3; ChatGPT's wheelie work merged, not touched.

- **Dash:** live on every detail level (V3 had it on `_hi` alone, the rider is shown `_mid`). `opensix-keep.patch`: `DashPart` by name, stray backing triangles left out.
- **Exhausts 03, 07, 09:** parallel to the tail's underside, the muffler narrowed (.9, .8, .85) and lowered, mouth in the opening.
- **Livery sides** redrawn after the user's own bike, both sides, with and without logos: one red band from the nose, split by a black wedge, running up the tank; black patch of the fairing and the tank's wedge meet as
  one piece (seam measured, `SEAM` in `livery-bake.py`); 600RR inside its patch; nothing black round the fuel cap (its collar is ID 108); flash on the mudguard; belly fairing 2 mm in front of the engine cover.
- **Mirrors:** the pointed ones (`double_mirror_*_sprtbk_02`) are shrunk away and named "Mirror Delete", "Stock Mirrors" is "OEM", on this bike only. New `@item` rows in `own-names.txt`: the script asks the game for the
  part's text key. Which of the game's names that entry had is not known; the log line `shop part 3E8D7A0A` tells after the first run.
- `CBR600RR V4` in `scripts/CrxLocal.ps1` (pack local, `cbr-v4/packs`, own.bin 0CDC523D). The 255 entries of other vehicles are the same.
- Tested: renders, parts and pictures read back, naming script against a made-up game, launcher tests, V3 to V4 in a scratch folder. **Not seen in the game yet.**
- Tools brought up to date: `opensix-keep.patch`, `prep/bike-parts.py`, `move-parts.cs` (`slim`, `thin`, `drop`), `livery-bake.py`; new `livery-design.py` (the drawing).

## Batch 197 - Wheelie stances reviewed against the user's two clips

"The pose locks things like neck into place and it looks stiff, the first time i press circle after a wheelie it will 'kick' before doing knee knocker."

- **The kick, two causes.** The action is `INPUT_VEHICLE_MELEE`, which nobody blocked (names and buttons: `truekeys-bindings-dump.tsv` in the session's `truekeys` folder; on the user's layout Circle has reload's actions, Square
  jump's, so the HANDBRAKE too). `STANCE_BUTTONS` are switched off from the wheel-up to the landing, and until a held button is let go. **Do not hide pad buttons in the player instead:** VISE reads the pad through our
  GameInput (seen with the user's DualShock 4), so the first version of this batch hid them from the stance script as well and Circle/Square did nothing. Second, the "root probe" moved the whole rider 7.5 cm out and
  back before the first pose: gone, the same check is made on the pose itself (`rootMisses`).
- **Poses** are ranked at 60 degrees (`M.RIDE`), not at the slider's 78, with leans measured from the reference clip: chest 27 degrees ahead of plumb, hips behind the pegs, knee on the back of the rider's seat, shin straight
  back over the tail. `M.reactive` keeps body and hips plumb in the world as the pitch changes. Legs run out softly.
- **Not stiff:** `M.live` is a set of springs pushed by the ride (climb, pitch rate, roll, stick, gas, brake); neck and head follow the camera's heading, else the stick. All rows stay one absolute batch.
- **Transitions** (.82 s): hips first, chest folds and opens (`late`, `fold`), the boot swings round the seat.
- **Sooner:** prompts from .9 s; a press before the poses are ready is remembered 2.5 s; a clean landing keeps the poses for the next lift on the same bike (`kept`).
- Checked: both lua tests with new cases, engine tests, poses and all six transitions drawn as stick figures from the rider rows in the user's `vise.log` ("SQ wheelie ref"), a 20 s rough ride at 42 to 78 degrees without a solve
  failing. **Seen in the game: "the animation is so much better".** The CBR's dash is still dead; its file is the same as the stock Double-T's, and the user
  confirmed stock dashes are dead too: a fault of the player (nothing is drawn on the dials' texture), not of the pack.

### Batch 198: the knee on the seat, first person from the rider's eyes, first-person view 120 (user's clip)

- **Knee:** it hung beside the bike because it was placed from the pillion's anchor, 19 cm above the rider's seat. Now `Pelvis.z - .07`, .045 left of the middle: 5 cm over the CBR's surface (measured on its mesh), shin over the
  raised pillion. Hip slightly outside the knee, so the body stays over the bike.
- **First person:** the game's camera is not at the rider's eyes but fixed to the bike, some 18 cm behind the seated head, so a wheelie turns it down behind the screen. The old offset (head movement only) was added to that place.
  `cameraBase` measures it (`GET_GAMEPLAY_CAM_COORD`, first person only, compared with the bike of this and of the last frame); the mailbox now holds the way from there to the solved eyes, up to 1.1 m, raised near balance to see
  over the nose. Eyes are smoothed in a level frame; the look tilts 3 degrees less up in both poses.
- **View:** `fov_first_vehicle` 115 to 120 once (`motorcycle-fov-120.applied`); a value the user set by hand stays. To go back: F10, or 115 in the settings.
- Blender decodes ShadowPlay files over 2 GB as black: use Windows' decoder (`MediaComposition.GetThumbnailAsync`). **Seen in the game: "actually really good changes i think its almost good".**

### Batch 199: third pose, both boots on the back seat, hair, first person (user's clip of 18:35 and a stunt clip)

- **"When i start in first person it doesnt always detect":** never, unless the poses were kept from before. First person holds the rider's feet at different heights on every bike, so "waiting for level rider pegs" waited until the
  view was changed (three times in the log, "reference refreshed" right after "game camera off"). Now .35 s of patience there (1.6 s otherwise), then the higher boot counts as the one on its peg and `M.mirror_leg` makes the other;
  such a guess (`rough`) is for that lift only. Fitted poses are remembered by rider and bike MODEL (`proven`), not by one clean landing. Second cause: a nose that dipped and was caught before the wheel touched stayed "landing"
  for the whole next wheelie (`s.again`). Wheelies held at 27 to 35 degrees unlock too, after 1.7 s.
- **Hair:** measured, not the hair's attachment (0.000 m off): seated, its root is 3 to 12 cm BEHIND the base of the neck; in both poses the neck followed the leaning chest and put it 6 to 7 cm in FRONT, so it fell past the
  throat (seen with the helmet's hair). The neck is now stood up under the head (`M.NECK` most degrees ahead of plumb, `M.CHIN`): 4 to 5 cm behind. Tested in the runtime test (`hairBehind`). The game has no hair natives.
- **Poses** (`M.begin_trick`): `seat`, both boots on the pillion pad, is Square's now; bikes without a pillion anchor get the old stand on the pegs. `spread`, sat back with both legs past the bar ends, is Triangle's. A pose carries
  its own legs (`L`, `R`: spot, knee side, boot direction, who goes first, way round the bike); no entry is a boot on its peg. `M.solve_poses` takes any mix of them, so a change interrupted half-way works. Knees are aimed by the
  side they point to, not at a spot (they flicked round); knee-knocker and spreader change over the seat.
- **Triangle jumps off the bike** (`VEH_EXIT`, `ENTER`): in `STANCE_BUTTONS`, from the wheel-up until landed and let go.
- **Steadier first person.** The horizon was the worst of it: the title hangs the camera on the bike, and up on the back wheel a slight lean threw the horizon 40 to 55 degrees within half a second. `fov.rs::hold_horizon` takes
  most of the lean out of the camera frame's axes in a pose (the mailbox's `r` field); a quarter, at most 10 degrees, stays. The axes' order (right, forward, up at +0x00, +0x10, +0x20) is not from the disassembly, so it is
  first proven on 90 of the title's own level frames, else nothing is done ("the camera's axes are as expected" in the log). Also: head sway three quarters off in first person, slower eyes once in a pose, .13 s look-ahead for
  the mailbox's delay, easing in two stages. Simulated with the player's delay, 5 degrees of rocking: eyes move 3.8 cm (7.0 before, the game's camera 12).
- `D.shape` has no triangle: drawn from thin `D.rect` bars.
- Checked: lua tests with new cases, 7 mailbox tests, Windows compile, 20 s of rough riding per pose at 42 to 76 degrees without a failed solve, all changes between poses under 4 cm a frame. Seen in the game: "they all look good and are smooth"; what was left is Batch 202.

## Batch 200 - Kawasaki Ninja ZX-6R (2005) in place of the Carbon RS

The user: "Convert the ZX6R to replace the Carbon RS model using as many mods as you can, mapping it off correctly for mods and collision." (RIDE 6 model; the SFB1000 and its models are another session's: not opened, not changed.)

- **Bike:** all levels, on the Carbon's own bones; bodywork, frame, engine, calipers and mirrors in their own paint entries; discs, chain, sprocket, kickstand and lit dash from the donor; plate on the bike's own hanger. Collision: 58 solids
  as in the donor, those of nose, tail, tank, mirrors and lamps fitted to the ZX; wheels, forks and swingarm unchanged.
- **Shop:** 126 files. The game's mirrors, screens, caps, seats, mudguards, forks, sprockets, handguards and tidies fitted; three exhausts from RIDE (l_01 Akrapovic, l_05 Mivv, l_06 Yoshimura, single pipe under the tail, flame at the mouth);
  fairing_r_05 is a tail tidy without plate. Look stock: the right-hand exhaust entries and the front caliper part.
- **Liveries:** five designs of its own (4096): CF1BBF55 and 60576138 the 2005 factory graphics over the sprayed colour, 7A3AD1AD, 90D67EE4, F163433D race fairings in black, green, blue. The other five entries are the game's.
- **Launcher:** `ZX-6R V1` in `scripts/CrxLocal.ps1` (pack local, `zx6r/packs`, own.bin 72B4C5E1, goes on CBR600RR V4); its names in `$sqCarLabels`; `Set-SqOwnPicture` is asked for with either bike and can move a sticker file's data
  down (`Move-SqTail`), as seven designs outgrow the file's table. All 336 entries of other vehicles are the same.
- **Found:** the exported triangles had no meshlet numbers (no shadow). Mended here with `prep/meshlet-owners.py`; **the installed CBR600RR V4 has the same fault, not touched.** `@item` names give nothing in the game (vise.log), so the
  new parts and designs still carry the game's names in the shop.
- Tools: `opensix-bike.patch` (on top of the others), `prep/reshape-parts.cs`, `prep/meshlet-owners.py`, `livery-pictures.cs`, `squeecars` (forks' slot). The fitting scripts of this bike stay with the model on the user's PC.
- Tested: renders of every level and shop part, pack read back (126 of 126), the sticker file with and without the real logos, on, off and swapped; CBR600RR V4 to ZX-6R V1 with a copy of the
  live pack in a scratch folder (right files, backup kept, a second start changes nothing); the bike's six name rows; the two design checks of `Test-StoryMods.ps1` alone. **The whole of that test doesn't run on the user's PC:** the antivirus
  takes VISE's file out of its temp folder, before the checks. **Not seen in the game yet.**

## Batch 201 - ZX-6R V2, after the user's clip from the shop

The user: "i see some clipping in the front mudguard (stock) with the front tire. Also you can change the "wire frame" mirrors to just be invisible so its more of a mirror delete." Seen in the clip as well: nose and tail stay black with
a plain spray, and a dark ghost "99" or "72" on the race designs' side fairing.

- **Front mudguard:** its shell 2 cm further from the wheel's axle, fading out by 20 cm from it, so the fork mounts stay. Inside radius now 326 to 333 mm in the middle (was 307 to 313; the Carbon's own guard 328 to 339). All levels.
- **Mirror delete:** `mirror_l/r_sprtbk_03` shrunk away; they still hide the stock mirrors. "Wire Mount Mirrors" (text key 7D00780D) reads "Mirror Delete" on this bike.
- **Paint:** nose and side strip (ID 0) and tail (ID 1) took the Carbon's second colour. Both are ID 4 now, the tank's. Liveries unaffected (4 is a livery ID).
- **Race numbers:** the game's designs carry number pieces beside their paint. New `.parts` line `liverydrop <design> <items>` in `squeecars`; used on 60576138, 7A3AD1AD, 90D67EE4.
- **Launcher:** `ZX-6R V2` in `scripts/CrxLocal.ps1` (`zx6r/packs2`, own.bin C24D0697, goes on V1). Only 9 of the pack's 462 entries differ: the body's three levels, those mirrors' six.
- **Seen in the clip (V1):** name, shadow, hands on the grips, lit dash, three exhausts with flame, plate positions, seats, caps, mirrors, frame, engine and chain colours, liveries. The clip's first 90 seconds don't decode, so windscreens and
  forks were not looked at.
- Tested: renders with a tyre in V1 and V2, distances to fork and fairing, pack read back (126 of 126), V1 to V2 with a copy of the live pack in a scratch folder. **V2 not seen in the game yet.**

## Batch 202 - Poses on the bike's real seats, the look on the road, Jason (user's clips of 29 December)

The user: knee not on the back seat (636, CBR matters most; "some sort of anchor point in common with each bike"), "feet are wierd on the stand up phase", "jump into the spreader position", "sitting on the gas tank not lower than it",
quicker transitions, "it takes a while for the camera to level out ... maintain focus on whats in front of them", Jason's shorts "deforming and locking into place even though his body was moving, didnt happen on lucia".

- **No common anchor in the game's data, measured:** the back seat's bone is 7 cm over the pad on the Carbon RS, on it on the 636, 4 cm under it on the CBR. The seated rider's hips differ by 12 cm between Lucia and Jason on one bike.
  VISE's shape test works but the collision hulls are up to 13 cm off the seat. So `scripts/mods/bike_seats.luau`: step, cushion, back seat, tank, read off the model with `prep/seat-shape.py`; a bike is known by its rear seat bone
  (a converted bike keeps the donor's) and the launcher's pick (`sqPose.bikes`). **A new converted bike needs its line there.** Any other bike: `M.shape`'s estimate from the bones, within 7 cm. vise.log says which ("seats of this bike").
- **Boots** (`M.planted`): the sole's plane is measured in the foot bone (both bodies). Standing: balls of the feet on the pad, toe joint flat, heel up, legs nearly straight, back bent at the waist. They lay along the tipped pad before, shins
  folded onto the boots. Re-planted as the bike's angle changes. Knee-knocker: the knee is on the pad's step, shin on the pad.
- **Spreader:** hips 10 cm over the tank's top (the hip joint; sat on it), a hop on the way up and down, legs along the tank and out past the bars. Matched to the cover picture of the user's Instagram post and the earlier short.
- **Times** (`M.TIME`): spreader .52 s, stand .60, knee .56, sitting down .40 to .48. Stand and spreader change over the seat, like knee and spreader (a leg can't swing from behind the rider to over the bars).
- **Poses let go of for nothing:** the log's "gross contact mismatch" was every limb off by the same 17 cm: the bike moves on between two reads of one tick. `steady` and `together` tell that from a real fault; a real one needs 4 ticks.
- **First person:** the horizon's share followed the pose's fade, so it was 0 while seated and swung at every button. It has its own ramp now (`levelled`), from 11 degrees of wheel-up, seated too, in a quarter second. `levelled` in
  `wheelie_view.rs` holds the look as well: free from 25 degrees down to 4 up, at most 10 up, however steep the bike.
- **Jason's shorts: this theory was wrong, see Batch 203 (the helpers do follow the thigh).** The cloth hangs on helper bones (`RB_*_Hip`, `_Thigh01..03`, `_ThighRoll`) that the game sets for its own riding pose. The script reads them seated and again in a settled stand or spreader:
  still where they were (under 3 degrees) while the thigh turned over 20 = carried along by the share of bend and twist seen seated (`M.follow`); else left alone. vise.log: "thigh moved N deg, its helpers: ...", "(carried)" when
  taken over. If the shorts still stick and none is carried, it is the cloth's own simulation, which no native reaches.
- `rotate` unrolled: the heaviest tick went from 84,800 to 69,900 VM steps (VISE stops at 120,000). A fit and a pose never share a tick.
- Checked: both bikes, Lucia and Jason, measured and estimated: every pose reachable at 42 to 76 degrees, every change between poses without a failed solve; lua tests, 8 view tests, Windows compile, launcher test. **Not seen in the game yet.**

## Batch 203 - Jason's clothes, the view that fell, the haze (user's daylight clip of 29 December, Batch 202)

The user on Batch 202: "it looks so much better", "the poses seemed accurate". Left: Jason's "pants, top half of his pants"; "after alot of up and downs eventually the camera started tweaking"; "weird haze clipping in my pov ... like arm hair".

- **(The clothes' cause below was wrong: Batch 204. The haze's too, and it was NOT gone: Batch 210. Never call a picture fixed from a log line.)**
- **Clothes:** the pelvis kept its seated lean in every pose, so standing legs were bent far back at the hip and spread ones 130 degrees forward; the shirt left the shorts at the back (knee and stand). vise.log of the clip: the helper bones
  follow the thigh, "(carried)" never came. Now ROOT turns about the hips (`hipTilt`): most of the way with the back, thighs within `HIP_BACK`..`HIP_FORWARD`, and in the knee pose on until the kneeling thigh is no longer behind the hips
  (at most `HOLLOW` more). ROOT's rotation was never written before: the script eases it in, reads it back and logs "hips turn with the pose" or "hips can't be turned; left as seated". If the shirt still gapes with the first of
  the two in the log, the rest is the cloth's own simulation.
- **The view that fell:** at 131.4 and 144.9 s of the clip the view dropped to the tank and came back within half a second, wheel still up, prompts gone meanwhile; the log has "this rider and bike are known" each time. Any short
  gap (bike off the ground for a moment, pitch over 89, basis unread) made `reset` clear the pose and the view. A hop of up to .9 s is part of the wheelie now, and `reset(true)` leaves the view for .4 s, waiting for the next lift.
  The bob was not touched (the user likes it).
- **The haze:** a speckled patch that keeps its place to the shoes, not to the scenery: hair or helmet, 6 to 13 cm from the eye by the rig. The title hides them round its own camera; ours is at the rider's eyes. `fov.rs` moves the nearest
  distance drawn to 20 cm in the title's local copy of the camera frame (+0x54, far at +0x58), only in a wheelie's first-person view and only if both numbers are plausible. larp's log: "nearest distance drawn at the rider's eyes".
- Tested: all rigs and changes between poses without a failed solve, hops and cut lifts in the runtime test, near-distance test, Windows compile. **Not seen in the game yet.**

## Batch 204 - Loose clothes follow the pose (user's picture of the spreader, 29 December)

The user, on Jason in the spreader: "HOW DOES THIS LOOK RIGHT TO YOU". The T-shirt hung as a sack behind the tank, over the tail; the shorts the same in all three poses. Lucia's tight clothes are bones only and were fine.

- **Cause:** a loose shirt or pair of shorts is cloth. The title moves it in a job of its own (`0x48b0590`) from the ped's animation frame, before it makes the skeleton (`eval_pose`, `0x4da5740`). VISE writes a pose into that frame only as the
  skeleton is made. So the cloth hung round the title's own seated rider. No native, helper bone or hip angle reaches it (Batches 202 and 203 tried).
- **Fix:** `crates/larp-hle/src/clothes.rs`, build 1.0.2.1, only with the Wheelies mod, only the local player, only while the script publishes a pose. The frame is read before and after the skeleton is made (= what VISE wrote), that is put
  into the next clothes job's frame, and what stood there is put back before the skeleton is made again: the body, VISE's blending and the bob are as before. The cloth lags the body by one frame. When a pose far from the last has come to rest,
  the title's own "start the cloth afresh" bit (`solver+0x207`, 0x10) is set for one job, so cloth the legs went through doesn't stay caught.
- `callhook::redirect_named`: points a `lea rcx,[function]` at a thunk; the job's own first bytes stay, so VI Emotes' plugin can still hook them. The four calls of `eval_pose` are redirected at the call, VISE's hook of its entry stays.
- **Credit:** the way and the jobs' layouts are from VI Emotes (skicarver522, MIT) and VISE's `docs/re-deep/skeleton-pose-1.0.2.1.md` (sections 3 and 6). The code is ours.
- larp's log: "clothes: hook installed", then every 5 s of a pose "the pose's bones given to the clothes" with `rows`, `fed` (jobs), `missed`, `afresh`. fed 0 = the job isn't reached; rows 0 is never logged.
- With the mod's own camera switched off the script still publishes (zeros), so the clothes work without it.
- Tested: unit tests on Windows (a whole round on a laid-out job, frame and skeleton; the thunk), script and launcher tests, Windows compile. **Not seen in the game yet.**

## Batch 205 - ZX-6R as a package of its own

The user: "package it up the same way you did the cbr in a folder in downloads". Same layout as the CBR600RR's: install, uninstall, check, readme, credits, data, zip. Built from V2's pack by `zx6r/share/make.py` on the user's PC; nothing of it is in git.

- **Two bikes, one table of sizes** (`73A8 1CD90` in 415B9E84B59548EB): each package brings its own version, and two lines for one entry must not stand together. The ZX-6R's installer marks the unused ones `-` and has a version for both bikes.
- **Stickers:** seven designs move the file's data, so the game's file is not patched in place. The original is kept whole in `mods` (checked by hash), a finished copy with both bikes' designs takes its place. Needs 2.2 GB for the install.
- Order: CBR first, then ZX-6R; the CBR's installer refuses the other way round and changes nothing. After taking the CBR out, install the ZX-6R again (its check says so).
- Tested in a scratch game folder with the CBR and CR-X packages: alone, together, each taken out first, a foreign sticker file. After the last uninstall the sticker file's hash is the game's own. **Not started in a game, and not on another PC.**

## Batch 206 - the three packages crashed the game: places made for the launcher's list

A friend's first start of the ZX-6R package (VODKA 0.9.1): `0xC0000005` after `archive="levels.rpf" offset=79749437568 ... read=0 hr=0x80070026` (end of file). Our fault, in all three packages (CBR600RR, CR-X, ZX-6R).

- **Cause:** a line's place counts from the start of its own archive, and the launcher's list is made behind the real-cars pack's data (3,581,126,640 bytes in `levels`, 131,084,112 in `packs`). A package has none of that in front, so every read went 3.58 GB past its data.
- **Fixed:** every line moved back by that much; installers unchanged. An installed old one is repaired by running the new 1-Install.cmd. Proof of the numbers: with them the three archives start on a 4K boundary with `9FPR`.
- **Why the tests missed it:** they read the files back with the packages' own wrong base. Now a small program named vodka.exe loads the real `opensix_lite.dll` on a scratch folder and reads every entry through it: old 0 of 129 with the friend's error code, new all of them, each package alone and together.
- **For such a test:** the loader wants the archives' first bytes and their ends (sparse files with both do), logs beside the program, and serves only reads on a synchronous handle that name their offset; overlapped handles go past it.
- Order: the CBR refuses to go in after the ZX-6R (it sees the sticker file changed). CBR first.
- **Not seen in a real game yet.** Tools stay on the PC (`zx6r/share`: `rebase.py`, `host.cs`, `loader-test.py`, `rigtest.ps1`).

## Batch 207 - Friend packs in any order, one installer, a guide (30 December)

The user: "write up a markdown to make these little packs ... so ... they dont break everytime", "installed or uninstalled in any order". Guide: [docs/friend-packs.md](docs/friend-packs.md). Tools:
`scripts/car-tools/friend-pack` (installer `Mod.ps1`, `make-pack.py`, `test-pack.py`, `host.cs`, `packs.json`). Supersedes Batches 205 and 206's order rules and tools.

- What the mods share (list, tails, sticker file) is made whole again from the set that is there; nothing is patched in place. Shared lines carry the group of mods they know.
- Tested on the PC through the real loader, all three packs: see the end of the guide for what the test covers. Not in a real game yet.

## Batch 208 - The launcher for a friend, settings per PC, saves from VODKA and LARP (30 December)

- **Two PCs now follow `rtx3080-baseline`: the user's (`main`) and a friend's (`friend-5080`, 7800X3D). RULE, from the user: an update for one must not change the other's settings.** Never change a value in
  `$defaults`, never rename a key so a new default takes over, no one-time change without a PC's name. A wish for one PC goes into `scripts/pc-changes.json`:
  `{"id": "2026-12-31-crowd", "pc": "main", "set": {"Crowd": "0.7"}}`, applied once there. `scripts/tests/Test-PcSettings.ps1` fails otherwise. New settings start as the launcher was without them.
- `pc.json` beside `settings.json` names a PC; without it `main`. On another PC a setting it has not saved yet comes from its own card and processor.
- `scripts/Make-FriendPackage.ps1` and `Setup-Squeegeeta.ps1` (its `files\` folder): [docs/setup-new-pc.md](docs/setup-new-pc.md). All of the launcher in the extracted folder (user: one antivirus exception).
- Button "Copy save from VODKA or LARP" (`scripts/SaveCopy.ps1`): `saves` and `storage` together, copied beside ours, compared, swapped; ours to `save-backups\before-copy-*`, offered in the same list.
- Modded cars refuse while a friend pack is in `<game>\mods` (same loader, same files). Spotify's ZIP is looked for in the real Downloads folder.
- Mod downloads checked by address and size on 30 December: all there. **VODKA's repository is taken down (451)**: that engine choice can't be downloaded any more; ours doesn't need it.
- Tested: package made and set up in an empty folder up to the build tools, all tabs drawn there, `Test-PcSettings` (297), `Test-SaveCopy` (19). **Not tested: the installs of Git, Rust and the build tools, a first
  build and the mods on the friend's PC, a real VODKA save.** Next: his first install; if something stops, ask for the window's text.
- Button "Desktop shortcut" (user; "Zip last run" moved to the Logs tab): the shortcuts of `trainer/Shortcuts.ps1`, again or repaired. The logo is not in this public repository: it comes with the friend's ZIP into `squeegeeta-data\launcher`, else from Downloads.

## Batch 209 - Story mode's mods in the Trainer too (30 December)

The user: "make sure trainer mode and the mods etc are in parity with story mode launcher".

- **The Trainer had not opened since 28 December**: the launcher's new update check (1ab63f05) has the line `& $PSCommandPath -Updated` twice, which Trainer.ps1 looked for once; and since Batch 208 it
  looked for SaveCopy.ps1 in `trainer\`. **After any change to `Squeegeeta.ps1` run `scripts/tests/Test-TrainerMods.ps1`**: it makes the Trainer from the launcher and fails when a place is gone.
- Mods and Cars tabs, Truekeys and logos in both launchers: one download (`launcher\mods-session`, `$modsHome`) and one set of switches, in story mode's settings.json (Runtime.ps1 `$storyModKeys`; a new story
  mod's key goes there too). VISF stays story mode only, a session of its own. The Trainer's own mods are on the tab Trainer mods, with "Story mods > Leave out of the Trainer".
- A session with both: `trainer\storybin` is a link to `mods-session\bin`, so larp finds the Trainer's `mods` above it and story mode's in it (apps/larp/src/mods.rs), as larp.exe for ViceHook. Vice Living's VISE files are put
  in beside, noted in `trainer-files.txt`, and taken out before the next session (`Clear-SqTrainerFiles`). One ViceHook.dll: the Trainer's. No story mod on: as before.
- Tested on scratch folders (33 checks, with a program that says its own path) and by drawing every tab. **Not seen in the game with both kinds of mods.** To watch: Better GPS on the Trainer's ViceHook, Homestead beside
  Vice Living, keys two mods share (trainer/MODS.md).

## Batch 210 - Wheelies: the neck, the knee-knocker, arm hair, first person seated (user's five-minute clip of 30 December)

The user: "my neck locks and tweaks out", "unable to do knee knocker and it bugs out for good", "you can see the haze alot i think its arm hair", in first person the buttons did not appear, and seated the view should be the game's own.
Batch 204's clothes were seen right in that clip (Jason, side views of every pose).

- **Knee-knocker and neck were one fault.** `advance_fit` threw away a good pose when the knee landed more than 6 mm from its mark; Jason on the CBR lands 9 mm off. All three seat profiles failed, or a fallback at the end of
  his reach was taken: it failed about once a second on the road and he folded onto the tank, face down, and came up again (195-203 s). Now 3 cm, and a knee pose must also solve at 40 and 80 degrees with the body pushed both
  ways. Every measured rider takes the first choice (16 tries); a failed solve is bridged .30 s.
- The head turns towards the camera at most 50 degrees and comes round to the road again as the camera goes further to the side.
- **Buttons gone in first person:** a body that was off for four ticks ended poses AND buttons for the lift and forgot the fitted poses; the switch of view (a cut) did it, and each lift after it was measured from the
  first-person clip. In first person, and 1 s after it, that is no reason any more, once the hips were seen to follow. From outside: seated at once, buttons stay, third time off for the lift. Why the body is off in
  first person is not known: look for "off by hands and right foot" in the log.
- **First person seated is the game's own spot**, only held level. The way to the eyes follows the pose's share: up with the pose, down with it, at once when switched to in a pose.
- **The haze is strand hair on the arms.** The title's camera frame is a global (RVA 0xA02CF40, 0xB0 bytes); about 50 functions read it, the viewport is made from a copy. We moved only the copy, so the hair stayed on the
  screen where the title's camera had the arm. `fov.rs` `Master` puts the same axes and position into the global, once it was seen equal to the copy for 60 ticks, and takes them back first if the title has not written it
  since. What writes it each tick was not found (nothing refers to it directly but a start-up copy at 0x5715807 and 0x5DB2BD0). The raised nearest distance of Batch 203 is gone: it cut the forearm.
- Tested: Lua tests with new cases, Rust units, Windows compile, 8 s of rough riding per pose for six measured riders. **Not seen in the game.** Look at: hair with the arm in view, shadows and sound in a first-person pose
  (they read the same frame), log lines "shared with the title's own camera frame" or "is not where it was".

## RealStuntz: our own wheelies, a try on ALPHA only (user, January 1)

The user: "this is all going to the alpha branch ... update and restart should be enough when you do code changes". Not for Stable or Beta until the user says so. For free roam, not for missions.

- Made in its own repository, `b20vsedan-collab/RealStuntz` (tests, plan, findings there). `scripts/mods/realstuntz` here is a **copy**: change it there, then copy the three scripts and the plugin over and push to `alpha`.
- Key `RealStuntz`, default '0'. On, Twelve O'Clock is out of that session (`Get-SqModsOn`) and its switch goes off on the tab. **StuntzMode works with either** (0.6.0): with RealStuntz nothing is patched, `Set-SqRealStuntzPoses` puts its files and `stuntzmode/realstuntz_addon.luau` (its plug, with the car picks and Knee Down filled in) into `scripts\lib`; `LARP_WHEELIE_VIEW_FILE` is then `realstuntz.json`. Poses on RealStuntz not seen in the game yet. VISE only. Rows on the Mods tab are 30 apart now, for the twelfth.
- Our own code, nothing copied. Twelve O'Clock may be looked at for its methods (user, January 1); read once for 0.3.1, findings in that repository's docs/findings.md. Knee Down's script is not opened.
- **Alpha only, never on Stable, Beta or `main`** (user, January 2: "stop pushing the damn app to main youre making alpha useless, take away realstuntz from the main launcher"). Its code was never on them, but its files stayed in `mods-session\bin` after a switch from Alpha, which all versions share, and VISE loads every script there: RealStuntz went on running on Stable. `Switch-SqVersion` takes them out when Alpha is left (`$script:sqAlphaFiles`; a new file of RealStuntz belongs in that list too). Tested on Windows by Test-Versions, **not seen on the user's launcher yet**.
- vise.log: "RealStuntz 0.12.0 | ready", and the ride log in lines starting with RS, with every script's ms a frame at each ride's end.
- 0.1 in the game (user, January 1): lifts well, would not hold, pulled left, first person of its own bad. 0.2: makes up for the game's pull, sits at the balance point without gas, holds its heading, F7 for first person.
- 0.2 in the game (user, January 1): bobs, runs off to either side, still choppy, one crash (null read in the game's code, +0x311EA1, no mod or VISE code on the thread's stack; once in 354 logs; cause not known). 0.3: answers no single tugs, no heading correction, its own key **F4** for the game's first person (must work in any launcher), a plug for StuntzMode (`lib/realstuntz_addon.luau`, see its README). 0.3.1: steps timed by the game's clock (`GET_GAME_TIMER`), as VISE's time between ticks can differ. The user rode 0.3.0 (January 1): smooth again, no crash, but yanks hard to a side with the front up: near the top what is told as lean comes out as turning the other way, and 0.3.0 learned a lean correction to its limit. 0.3.1 dropped that, 0.3.2 also steers the way of the stick there and logs every frame. 0.3.1 and 0.3.2 were not ridden.
- **0.4.0: version 1 acts like Twelve O'Clock with the wheel up** (user, January 1: "1:1 is fine for version 1 we dont need to go ham on realism until the basic mechanisms are in place"; no trial rounds on the basics). Its behaviour and strengths, our own code. The user: "feels way better, really close to 12 o clock", F4 works, still pulls left.
- **0.4.1** takes that pull away (a steady 2 degrees a second, learned slowly). **0.4.2**: its settings page sets first person's width in every vehicle (0.4.3: cars too, the user wants it there) with a VISE plugin of its own, `realstuntz_fov.asi` (source in that repository), so that it works for VODKA and larp players too (user: a slider for this launcher alone is no use). 0.4.1 had larp read it from a file (`LARP_REALSTUNTZ_FILE`): taken out again, `fov.rs` is Stable's. The plugin counts from the title's own number, so the F10 row does not add to it; "Game's Own" leaves the F10 row in charge. vise.log: "RealStuntz FOV 1.1 | ready", or why not. 0.4.2 and 0.4.3: VISE unloaded it (its info's size was left empty), fixed in 0.4.4: the user says "everything feels like 12 o clock and fov works great". **0.5.0**: too much gas loops, by how far the trigger is pulled and how high the front is, not by the stick. **0.5.1**: a window near the top (68 to 86 degrees) in which the front is nearly weightless, rumble near the loop, LT a rear brake by pressure that the stick does not work against; past the loop point nothing saves it. The user: "starting to feel nice". **0.6.0**: once up the gas sets the height, without gas it falls by speed and engine whatever the stick does; **Easy Mode** (off by default) is the ride of 0.4.4. The clutch-up will not be on L1, the user will explain. The user: "feeling really good actually", Easy Mode "still feels like 12 oclock"; steady 20% gas looped as speed picked up. **0.6.1**: a light gas settles at the top instead. The user: it slows to a stop in the air and never gains speed while chasing, the gas is twitchy at the balance. **0.7.0**: holding it up below the balance gains speed, the balance keeps it, slow fall out of it, the rear brake saves a loop, help up to 75 mph. Its settings are saved anew (`feel5`). **0.7.1**: that gain is strongest low down and evenly less the higher. The user: "does feel alot better", but still gains speed at the balance and has to be revved to stay there. **0.8.0**: no drive in the balance, comes back the slower the higher it is, a dab of the brake at the edge. The user: "actuallly realllly close now". **0.9.2**: slows down in the balance, L1 let go catches a fall. **0.9.1**: a clutch on L1, whose gun and weapon wheel are off on a motorcycle only (rolls, cuts a loop, pops the front up when let go with revs); `realstuntz_fov.asi` 1.2 opens the game's clutch for it, at the function `+0x5199b70` itself, so beside our own rev bomb, which hooks the call to it.  **0.9.3** (January 2, after the user's four clips of real riders; measurements in that repository): off the gas it slows harder the nearer the top, the chase gains less just below the balance. Not ridden yet, nor was 0.9.2. The user on 0.9.3: "didnt feel or look much different", and riders tap the brake 95% of the time. **0.10.0**: a real balance point (83 degrees): under it the front falls, over it it loops unless LT is tapped, full rumble at the edge; the clutch in no longer holds the front up (the clutch itself did open the engine: 6,700 revs on the recording). Dirt bikes, cruisers and tourers get a tuning of their own once sport bikes are right (user). The user: no rumble before a loop, L1 in the air does not rev (right: 2,900 revs, on the ground 13,000), too touchy; the clutch-up "looks really good". **0.11.0**: the balance point is where the forks are level (66 degrees), behind it it slows down and any gas takes it over; slow power-ups, soft gas and brake, a gentle roll-down; its speed is left alone with the clutch in. Settings saved anew (`feel7`). `realstuntz_fov.asi` 1.4 also runs the pad's motors (its own report to a PlayStation pad on USB, `XInputSetState` for others), beside this launcher's own pad code, which opens the pad shared. The user: "closer but still slightly off"; the clutch revs in the air and the rumble reaches the pad. **0.12.0**: off the gas it never gains speed, weightless around 66 degrees, slowing down from there to 12; a power-up takes all of the gas; a clutch-up is wild on full gas and settles on part of it; easier to loop; with the clutch in it rolls on its momentum. Settings saved anew (`feel8`). Not ridden yet.
- **Stops of 28 ms with VISE on** ("perf hitch: severe", top vise-luau; VISE logs one per 10 s at most): not `own-car-names.luau`, as first written here (one name a frame now all the same). VISE re-reads scripts dated in the future four times a second, and its ZIP's UTC times are unpacked as local: on January 1 the libraries were 7 hours ahead. `Set-SqScriptDates` sets them back at Play. Seen working on January 1 (one stop in the session, at the start; the user: "much smoother now, feels like its back to normal"). On Stable too: batch 247.

## Batch 211 - StuntzMode: our wheelie poses are a mod of their own (30 December)

The user: "seperate my addon from the wheelies mod ... include my mod with in my repo", named StuntzMode, under the wheelie mod by its real name, which it needs.

- The Mods tab lists **Twelve O'Clock** (setting key still `Wheelies`; never rename it) and under it **StuntzMode** (key `StuntzMode`, default '1': it counts only with Twelve O'Clock on, since January 1 also with RealStuntz, so nobody's game
  changed). Files moved from `scripts/mods/` to `scripts/mods/stuntzmode/`. Update + reload brings them; Install / update is only for Twelve O'Clock.
- It is still appended to the session's copy of Twelve O'Clock's script at Play (it reads that script's bike, stick and menu; VISE keeps scripts apart). Off: the author's script untouched, our library files
  removed, no `LARP_WHEELIE_VIEW_FILE`.
- **Twelve O'Clock is pinned to v1.1.0** with its checksum (`$script:packages['Wheelies']`, entries 4 and 5; `trainer/Mods.ps1` Get-ModRelease). A newer release would have refused our part. To move: read it, run
  `Test-WheelieStance.ps1` on it, then change tag and checksum.
- vise.log says "StuntzMode: ready"; the launcher's line after a session says whether each of the two worked.
- **No CR-X question any more:** the "CR-X V2" popup the user kept seeing was `Install-SqCrx91` (batch 156), asked whenever a launcher's data folder had no `own-cars-before-crx91`. In the user's own launcher
  that folder is there; `Test-StoryView.ps1` opens the launcher with an empty one, so every test run put it on their screen. Function and call removed. Tests that open the launcher must not raise a message box.

## Batch 212 - Knee Down's settings in the launcher; Check my PC could not install C++ (30 December)

- The user: settings for Knee Down outside the game, first person FOV too, "so my friend can adjust it if hed like without prompting an ai". Mods > Knee Down > **Change settings** (`Show-SqKneeTune`,
  `$script:sqKneeTune`): 28 settings written into the mod's own script (kept copy and session copy, one time stamp), which VISE reloads in a running game, and `fov_first_vehicle` in the game's settings.ini
  (the same row as the Picture tab; next Play, F10 for at once). No key in settings.json: the script and settings.ini stay the only place.
- A width the player picked is no longer put back to 120 at the first Play with Knee Down (`Set-SqMotorcycleFovOnce` alone decides, by its marker).
- **C++ build tools:** `Start-Process -ArgumentList` with a list quotes nothing in Windows PowerShell, so winget got `--override --quiet --wait ...` in pieces and refused (-1978335230) on every PC. Now
  Microsoft's bootstrapper with its progress window, `setup.exe modify` where Build Tools are there without C++, and the row says when a restart is needed. A failed fix's reason stays on the screen (the new
  list used to wipe it). 32 GB of memory reads as 31: no warning any more.
- Play says so and stops when the C++ tools are missing and nothing was ever built (`Get-SqBuildNeed`), instead of cargo's "link.exe not found".

### VISE 1.2.2 on the user's PC (December 30, 2026)

- Installed through the launcher's own `Install-SqPackage` (as Install / update does; it always takes the newest). 0.9.10 is kept outside the
  launcher's folders. **Not seen in the game yet.** The code was compared with 0.9.10: the pose engine is the same but for accepting a hooked
  entry, the scripts' step limit is still 120,000, `vise-textures` hooks nothing without `.dgtex` files, new intro skipping is off.
- The stream packs (docs/friend-packs.md) still can't run in our own launcher: it stages `vise-vfs.asi` only with Real Florida.

### Batch 213 - StuntzMode in first person: arms and legs flickered (user's clip of 12:08, December 30)

- The user: third person is good, in first person "the poses are accurate", the limbs in view flicker. Frame by frame: road, horizon and mudguard steady, the whole rider a few cm elsewhere every drawn frame,
  and fists off the bars. Seated with the wheel up: steady.
- **Cause:** in first person the game moves the rider later in the frame than the bike. Our tick runs in between: bike of this frame, ped entity (and its bones) of the last. `addRootRow` turned the hips'
  place on the bike into the ped's space with those two, so the body was drawn a frame's travel ahead of the bike, by an amount that changes with every frame. The "contact errors" of 0.34 / 0.46 / 0.30 m were
  that travel (10, 14 and 9 m/s by the map's distance), not limbs: ROOT and Pelvis were read before the rider was moved up, the rest after. This is also what batch 210's "why the body is off" was.
- **Fix:** `riderBase(p)`: of the bike's last three places the one the rider's entity is at now, told by the rider's spot on the bike (`seatSpot`, learnt at a standstill, `learnSeat`). Everything read from the
  ped is placed on that one; the hips' row uses ped and bike of the same frame. A torn read of the ped's axes is read again instead of ending the poses. Third person: rider and bike are of one frame, nothing changes.
- `Test-WheelieStanceRuntime.lua` rides at speed with the rider brought up late: old script 33 cm from frame to frame, now 0. **Not seen in the game.** vise.log's contact errors line now ends with
  "rider N frame(s) behind the bike, a frame is X m"; the errors must be a cm or so in first person too. If not, the cause above is incomplete.

### Batch 214 - First person limbs, the real cause; a jump into the spreader (user's clip of 14:14, December 30)

- **Batch 213's cause was wrong.** With its log line in the game: rider 0 frames behind the bike, and the limbs' errors are the same for a pose at any speed (stand 0.461 legs / 0.586 hands at 0.38 and at 0.60 m
  a frame; knee 0.456 / 0.50-0.53; spreader 0.21-0.26 both). A frame's travel would follow the speed.
- **What it is:** hips, spine, head and `Watch_Root` (a child of ROOT) are right; thighs and shoulders are attached elsewhere on the body, each limb whole and in shape (in the clip: fists in the sky over the bars).
  In first person the game moves the limbs' own place, by about as much as the pose moved the body. Our rows only turned these joints and left their place to the game. Inferred from the log and the clip; the
  game's code that does it was not found.
- **Fix** (`limbRows`, first person only): shoulders, arms, thighs, legs also get their place in the body. `checkHang` looks at the four joints once a pose is settled and writes "first person, joints off their
  place on the body by ... (good)". If they are still off by 5 cm it adds what is missing (up to 8 times, "correction N") and drops it with a line when the game does not take it. VISE skips a place whose channel
  is a shared stand-in: "does not take the joints' place" means that, and then the engine side is next.
- **Spreader:** `M.JUMP`: he loads .15 s, both boots leave together, .34 s in the air straight from the pose before (no longer by way of the seat), lands and gives. Up is the world's up. The user's two example
  shorts could not be played here (only their preview pictures), so the timing is ours.
- `Test-WheelieStanceRuntime.lua`: limbs hung elsewhere three ways, the jump from three poses at three pitches and three rates (`JUMP_HZ=60` for one rate, `SHOW=1` prints it). **User: "the flicker is gone".** No word on the jump yet.

### Batch 215 - All three poses offered in first person; the view stays on the road (user's clip of 14:51, December 30)

- **Missing buttons, two causes.** (1) A pose is searched for on two of three ticks in first person (the third is the view's), and whose turn it was came from a count to three as well: the two kept step and one
  pose lost EVERY turn until another was done. Now the next after the last that had one; the knee gets every second turn. (2) The body measured in first person sits askew (one leg is mirrored), so the knee landed
  3 to 5 cm beside its spot in every candidate and height, legacy and middle all gave up. `advance_fit` moves the hips by the miss (up to 3 times, under 16 cm) and checks the whole pose again. Replayed with the
  body measured in that clip: before none, after 28 steps (a good body: 16).
- **View drifting while rolling.** In the clip the picture turns off the road to the side within a second and stays there. The game's camera hangs on the bike, and near upright a slight lean turns it far to the side.
  The mailbox now also has `h<x>,<y>`, the way ridden (length = share: 0 seated, standing still, sliding or with the right stick moved, back a second after it); `along` in `wheelie_view.rs` turns the picture to it.
  Second, smaller: the camera's place was measured on while we held it elsewhere; if the game answers with OUR place the eyes end up 15 cm off (test). What was measured seated now stands (`guard.camTime`).
  That the game does answer so is not proven.
- An old player with the new script would take the longer mailbox line as nothing: both come with the same update.
- Tests: askew body, a knee that never fits, our own camera answered back, road and right stick in `Test-WheelieStanceRuntime.lua`; four new mailbox lines and `the_view_stays_on_the_road_while_the_bike_leans` in
  `wheelie_view.rs`. **Not seen in the game.**

### Batch 216 - Poses look down at the bike (user's clip of 17:10, December 30)

- The user: no drift and no flicker any more, but "i only see my front tire", the top of the bike should show at the bottom of the screen. In the clip the horizon is at 60% of the height (the look is held 4 to 10
  degrees up); the fairing starts about 11 degrees under the bottom edge standing and in the knee-knocker, the spreader has only its edge.
- `LOOK_DOWN=12` in `wheelie_stance.luau` (degrees), sent as `d<degrees>` at the end of the mailbox line by the pose's share, taken off in `levelled`. Seated 0. To change the amount only that number is needed
  (engine takes 0 to 30). By the clip's proportions the horizon comes to about half the height and the fairing into the bottom tenth to fifth. An old player takes the longer line as nothing; both come with one update.
- `actual_file_mailbox_updates_only_the_eligible_camera` fails about 1 run in 20, before this change too: the file is read between its emptying and its writing, both in one tick of the file clock. In the game the
  next heartbeat mends it.
- **Not seen in the game.**

### Batch 217 - Ultrawide screens (for the user's friend, December 31)

- The player had native ultrawide output (`uses_native_ultrawide` in `run.rs`), the launcher only offered 16:9. New in the player: 3840x1600, 3840x1080, 2560x1080. The launcher's Screen size lists all sizes
  (`$SqSizes`, SetupCheck.ps1) and `match` (the main screen, read at each start). `Test-ScreenSizes.ps1` compares the list with the player's.
- No size has more pixels than 3840x2160: the final gather's split (`SPLIT` in `indirect.rs`) holds no more. 5120x2160 screens get 3440x1440, 7680x2160 gets 5120x1440: the same shape, scaled up. 16:10 screens
  keep 16:9 with bars: a native 16:10 picture crops the sides of the menus (`interface_u_scale`).
- **Menus and HUD don't shrink with a bigger picture**: the title lays them out on 3840x2160 always (`legacy_ui_size`), scaled to the picture's height. Windows' display scaling plays no part in it.
- The hardware profile picked 16:9 by the screen's height; with the width it stays ultrawide on every card and lowers the quality instead. Times estimated from the 16:9 ones.
- VODKA and GIMZZY get the nearest shape larp had. **Not seen on an ultrawide screen.**

### Batch 218 - Spreader: legs that live, loose feet; first person looks down further (user's clip of 19:25, December 30)

- The user: the jump is "looking way better"; "once hes up his legs are completely stiff and his feet are at a weird stiff angle"; in first person still "just tire" instead of the bike's nose.
- **Stiff, measured** on the rider in vise.log (`Test-SpreaderLegs.lua`): 0.00 m/s, the boots were a fixed spot on the bike. And no toe direction in this pose: the foot kept its angle from the peg, 69 to 73 degrees
  off the shin's line.
- **Now** (`M.live` legL/legR, openL/openR, kneeL/kneeR, footL/footR; put on in `M.reactive`): each leg swings about its hip on a spring of its own (lags the nose, drops on a bump, some sideways with the roll), the
  feet follow looser. `leg.point`: toes 30 / 37 degrees off the shin's line, turned out 9 to 12. The legs stay up: at most 6 degrees under the rest. Amounts are the numbers in `M.live`.
- **View:** `LOOK_DOWN` is 28 (knee, spreader) and 32 (stand). At 12 the horizon stood at half height; the clip's lens (88 degrees high) puts the nose about 55 degrees under the horizon where the picture ended at 44.
  Standing it is lower yet, by an estimate. The horizon now comes to about a third from the top. The player takes up to 45.
- **Not seen in the game.**

### Batch 219 - Spreader after three clips of real ones (the user's: a tutorial from 7:13, two reels)

- Seen in them: the rider pops up, his **hips land first** with the legs still out wide and low, the legs swing up after that. Sat against the **back** of the tank, arms nearly straight, thighs along the tank;
  what dangles is the shin. Ours arrived all at once, sat on top of the tank folded over the bars, and swung the whole leg (and the hips, 1.5 cm on a bump): "bob up and down instead of stay against the tank".
- **Seat** (`begin_trick`): 17 cm behind the tank's top, the height between cushion and tank **estimated** from `bike_seats.luau` (no profile of the tank was read). **Legs** (`flung`): thigh and shin directions, `late` 0 = hanging,
  1 = up; about the hips as solved, not as planned (that alone moved the knee 7 cm). Thighs move 1.5 cm now, hips 1.
- **Jump:** `late` starts at 45 % of the flight and runs as a spring (`M.JUMP.trail`, `swing`); `high` .19; the back gives once on landing instead of a full wave.
- **First person in the spreader:** no lift over the nose (it was 27 cm: windscreen from above), looks 20 down: tank, bars, dash and his legs, the horizon a third from the top, as in the tutorial. Legs keep their full
  swing there. Knee and stand unchanged ("pretty damn nailed").
- The user's DVR clips can be broken at the front (stripes, `missing picture`) and fine later on: seek further in before giving up.
- `Test-SpreaderLegs.lua` holds hips, thighs, and the order landing -> legs. **Not seen in the game.**

### Batch 220 - From pose to pose: one foot always stands; the head no longer bows (user's clip of 20:43, December 30)

- The user: "our main uncanny part now is the transitions", then "a weird head twitch in between pose swaps". On Stable.
- **Head, seen frame by frame:** for the last 0.12 s of every change to seated, and the first 0.1 s of every change from it, the head dropped to the tank and snapped up. Those are the frames in which the rows were sent
  with a weight under 1. The pose service blends with the **bare riding clip**, which looks down; the game lifts the head itself only on a body without rows. So: **never fade a pose out by the service's weight.**
  The solve starts and ends in the seated body anyway and is sent whole (`service` = 1); only a failed pose is still faded. The head comes from, and returns to, where the game held it at the press (`guard.head`,
  turned with the pitch since then). `Test-WheelieStanceRuntime.lua` has such a bowing clip under the rows now.
- **Legs, measured** (`Test-PoseChanges.lua`, the CBR rider's rig): between knee and stand nothing stood under the rider for 0.47 of 0.60 s, both knees out at once (the sweeps round the bike of both poses added up).
  Now each leg has its own weights (`state.legs`) and its own part of the time (`M.STEPS`): up, hips push, left foot, then right; down, right foot to its peg, then left. From one place on the seat to the next there is
  no sweep. Two steps take .72 to .78 s, one step as before.
- **Out of the spreader** the body goes straight to the next pose and only the feet go by way of the pegs (`over_stand`, `over_knee`). Before, it stopped dead on the way to the seat (1.5 m/s in a frame at the head).
- The neck's limits are eased (`reach`, `ahead`): hard ones jerked the head in and out of the spreader. Settled poses are otherwise the same.
- Same script for both riders; the test also has a body of 94 %. `lua scripts/tests/Test-PoseChanges.lua <math file> <out file>` writes the joints of every change for drawing. **Not seen in the game.**

### Batch 221 - The body joins the game's own lean again (user's clip of 21:28, December 30)

- The user: "still a little twitchy and buggy but the transition animations are waaay better and more realistic". Seen: in the one frame where a pose begins or ends on the seat, the whole upper body jumped aside by up to
  15 cm. The game leans the seated body into a turn; since Batch 220 the pose began and ended whole on the seat measured earlier.
- **Now two weights** (`wheelie_stance.luau`): the body's rows by `poseWeight` (total 0 to .35), so it comes from and returns to the game's live body; the four neck rows apart and whole (`service`), worked out from where
  the chest really is, so the head does not bow with the bare riding clip. Never all by one weight: under 1 the head bows, at 1 the body jumps.
- `Test-WheelieStanceRuntime.lua` leans its rider 14 degrees both ways: shoulders 10.9 m/s in the last frame before, nothing now. Sitting down takes a little longer (.54, .68). **Not seen in the game.**

### Batch 222 - Elbows, the spreader's landing, and the finger on R1 (user's clip of 22:23, December 30)

- "Still some glitchiness that happens mid-pose", third person, from where the bag comes off. In the clip: torso, arms and legs jump from frame to frame on the way into and out of the spreader.
- **Elbows** (`arms`): an arm near its full length took the shoulder along in ten steps; each step popped the elbow by up to 7 cm (forearm 4,731 degrees/s into the spreader, 4,344 out of it). Now the shoulder's
  place is worked out exactly (law of cosines): 650 and 184. This was so in held spreader poses too.
- **Spreader:** flight .38 s, softer landing without the hard start of the crouch, legs swing up over 1.25 s; out of it `off` .62, `over_stand` 1.1, `over_knee` 1.0. A change to the seat turns the legs at 560 instead of 860 degrees/s.
- **R1 / RB = the finger**, a toggle, while sitting, standing or on the knee ("press it to flip off and press it again to return"); not in the spreader, not with L1 held (that shoots). It stays through a change
  between those poses and goes down for the spreader and at the landing. (First built as an arm and fingers of our own; replaced in Batch 223.)
- **Why holding R1 dropped the bike:** Twelve O'Clock's *Swerve Button* was on "Handbrake" (RB: over .15 s without steering drops the wheelie). `Set-SqTwelveStance` makes that the horn's job while the wheel is up
  and StuntzMode is on; the saved setting is left alone. The game's second handbrake (`VEH_HANDBRAKE_ALT`), also on RB, is switched off for the lift.

### Batch 223 - The finger is the game's own animation (user, December 30)

- "Flip off is so wrong. Why are you trying to recreate an animation when the animation already exists in game? Just activate the already existing flip off animation but keep it out." The flickering of Batch 222: "seems to be gone".
- **Rule: what the game can already do is switched on, not rebuilt.** Look for its action or animation first, before any pose of our own (also for the planned moves).
- `blockButtons`: while `guard.up`, `PAD::SET_CONTROL_VALUE_NEXT_FRAME(0, INPUT_INTERACT_MIDDLE_FINGER, 1.0)` every tick, as if R1 were held; with empty hands (`IS_PED_ARMED` false at the press) also `VEH_ATTACK` and
  `VEH_CAR_ATTACK`, on the same button. Armed, never those: it would shoot. An action held this way must not be disabled in the same tick.
- Seated no row of ours runs. In a pose the four left arm rows (clavicle to hand) fade out by `guard.off`, so the game's arm shows on our body; the watch follows the live forearm; the left hand is not counted as a lost grip.
- The log says .8 s after each press whether the game takes the button and how far the hand is from its grip. **Not seen in the game.**

### Batch 224 - One hander, no hander, flamingo (from the user's three clips, December 31)

- The clips: a red sport bike ("point, swing, let it hang"; at 14 s both hands off, left out, right up), a supermoto from behind (the left boot leaves the peg, goes out and back and hooks under it, THEN the hand lets go), a YZ450
  (standing: bicep flex; then on the left leg, the right one kicked back level, out to his right, crossed behind to the left, about 1.6 s a swing).
- **Cross = one hander**, a toggle, sitting, on the knee and standing: a loop until pressed again (`M.COMBO.sit`, `.stand` with the flex). Seated the boot braces first (.62 s), and goes back after the hand; not needed on the knee or feet (user).
- **R3 = no hander**, sitting only (user's choice of button; L1 stays aim, "may be hilarious content to be able to shoot cops"; look behind is off while the wheel is up). **Circle while standing = flamingo** instead of the knee-knocker
  (user); again puts the foot down, Square sits, Triangle spreader. The knee is reached from the seat only. Any button the user names may lose its normal job while the wheel is up (user).
- **How** (`wheelie_pose_math.luau`): arms and the free leg are directions as the rider sees them (`M.ARMS`, `M.LEGS`), turned with the elbow as a hinge, blended joint by joint (`letgo`), so nothing stretches and the same numbers fit both riders.
  To change a move, change those tables. In a pose they go through the solver (`hands.free`, `motion.solo`); seated the body stays the game's and only boot, arms, neck and watch are sent (`guard.sendSeated`).
- Before another pose from the seat, hands and boot go back first; from the flamingo the foot comes down first (without that the leg whipped at 7.8 m/s, now 5.5).
- **Open:** the log of Batch 223 shows the game's flip-off lifting the hand while sitting (.33 to .53 m off the grip), on the knee only .04: there it may not show. The user said "works well for now". **Not seen in the game.**

### Batch 225 - Aprilia RSV4 X-Trenta on the Alvino V1 (user, December 30)

- Cars tab: "Aprilia RSV4 X-Trenta", `alvinov1=own.rsv4`. Work folder `SqueeGTA\rsv4-v1` (`build.py` makes `packs`, `pics.sh` the pictures of all four bikes). Row in `CrxLocal.ps1` from Fireblade V1.5, backup `own-cars-before-rsv4`.
- Shop: three exhausts (SC-Project GP-22, Akrapovic Racing Line, SC-Project SC1-R), mirror option 1 deletes the mirrors, plate option 3 is the tail tidy without a plate, everything else of the Alvino's moved to fit. Liveries: X-Trenta, RSV4 lilac,
  black/red, tricolour, white/gold, black/gold, matte black, any colour with white lettering; 15 patterns in the player's colours. Without a livery: black Aprilia and RSV4 lettering that no respray changes.
- Checked: 576 files of the other vehicles identical to the live pack's, meshlet numbers, live dash on each near level, grips, lamps, renders with parts and liveries. **Not seen in the game.** How: docs/motorcycle-modding.md, "A fourth bike".
- The user's standing order for every bike is a checklist now: same file, "Every bike gets this". Next, asked for: the 2019 ZX-6R 636 from RIDE 6 (chassis315; no newer one in the game); which bike it replaces is still open.

### Batch 226 - Kawasaki Ninja ZX-6R 636 (2020) as a second Carbon RS model (user, December 31)

- The user: "I dont want to replace the 2005 ZX-6R, i want to add another option in the Carbon RS drop down"; "use the 2020/2019 model. follow all the same rules". Show such choices (which year) before making them.
- Cars tab: "Kawasaki Ninja ZX-6R 636 (2020)", `carbonrs=own.zx636`, beside the 2005 one, which is unchanged. Work folder `SqueeGTA\zx636-v1` (`build.py`, `pics.sh`). Row in `CrxLocal.ps1` from the RSV4's pack, backup `own-cars-before-zx636`.
- Shop: Akrapovic Racing Line, SC-Project GP70-R and Yoshimura Alpha T exhausts, mirror option 03 deletes the mirrors, plate option 05 is the tail tidy without a plate, all other Carbon RS parts moved to fit. Liveries: blue/black, white/grey, three race ones
  (blue, green, red, big "Ninja" on the sides), KRT lime, race black, matte black, any colour with white lettering; 24 patterns in the player's colours. Without a livery: black lettering that no respray changes.
- Checked: 708 files of the other vehicles identical to the live pack's, meshlet numbers, damage, paint numbers at every level, grips, renders with parts and liveries. **Not seen in the game.** `own-packs.bin` is 965 MB now (639 before).
- How and what was new: docs/motorcycle-modding.md, "A fifth bike".

### Batch 227 - The moves less stiff (user, December 31: "pretty close but still have a few stiff/unnatural parts to them")

- Seen in the user's clip: a dead-straight arm that swung out as one rod and stood still for 2 s; both hands off and on in the same moment; back, shoulders and hips that took no notice; a flex beside the helmet that read as a salute;
  a leg like a pendulum with frozen ends.
- **Arms and leg:** every joint is on its own spring (`chase`: later, a little past, settles), none quite still, short holds, elbow never straight. New stations `load`, `reach`, `higher`. No hander: left first, right about .2 s later, and back the
  other way round; the two loops never both stand straight out to the sides at first. Flex: forearm upright, elbow out, two pumps.
- **The rest of him** (`M.react`): leans away from what is out, turns after it, the shoulder goes up with the arm; less in first person (.3). Standing it goes through the solver (`motion.react`, `hands.lift`), the standing knee gives.
  Seated the back (Spine0 to Spine6, collar bones) is now ours while a hand is off (`M.upper`, from how it sat before), with its own sway; hands stay on their grips and the head on the road. If the game does not take those rows, only the arms move, as before.
- `guard.limb` holds the springs, `guard.react` what the body does; both end 1.5 s after the last move. The heaviest frame in the test: 89,100 of 90,000 (VISE stops at 120,000): the next addition needs savings first.
- **Not seen in the game.**

### Batch 237 - StuntzMode: L1 / LB is a move's while the wheel is up (user, December 31; L1 is the rev bomb since Batch 241)

- The user: "take over the LB/L1 key from gun/shooting but only while the wheel is up ... another move option slot for each position". First move, sitting: **the left hand drags on the ground**. Knee, standing, spreader: slot open, the user names the moves.
  This replaces "L1 stays aim" of Batch 224.
- Done: `VEH_AIM`, `VEH_CAR_AIM`, `VEH_TOGGLE_HOLSTER` (not all that L1 does on a bike: see Batch 241) are off from the wheel-up to the landing; R1 is the finger with L1 held too. Nothing happens on L1 yet, and no prompt shows.
- **For the press:** Twelve O'Clock's own D-pad right + L1 (crew) and D-pad down + L1 (settings) stay its: no move while the D-pad is held.
- **Reach, estimated** (636, axle -.66/-.22, tyre .315, arm with fingers about .70 m): sitting, the hips are 1.04 m over the road with the wheel at 60 degrees, .98 at 70, .90 at 80, the shoulder 1.35, 1.25, 1.12. So the arm alone is 65 to 40 cm short:
  he has to hang off to the left, the back 50 to 30 degrees past lying flat, or slide the hips off the seat, with the right hand still on its grip. To look at in the reference: where the hips and the right arm are, how steep and how far over the bike is.
  The road under the hand: `GET_GROUND_Z_AND_NORMAL_FOR_3D_COORD` or the rear tyre's contact; neither tried. Twelve O'Clock goes to 82 degrees at most.
- **Not seen in the game.**

### StuntzMode's buttons: the user's plan (December 31, newest; it replaces the older tree below where they differ)

| Button | Sitting | Knee | Standing | Spreader |
|---|---|---|---|---|
| Circle | knee | sit | **staggered** (new) | knee |
| Square | stand | stand | sit | stand |
| Triangle | spreader | spreader | spreader | sit |
| Cross | one hander | one hander | one hander + flex | **high chair** (new) |
| R1 | finger | finger | finger | open |
| R3 | no hander | open | flamingo | open |
| L1 (held) | rev bomb | rev bomb | rev bomb | open |

- Bold = not built, waits for the user's reference. The user: "high chair and spreader should both have a 'stand up' option so that high chair doesnt have to go back through spreader to stand up", and that way out has to look clean.
  Square in the high chair = stand, straight there, never by way of the spreader.
- **L1 = rev bomb since Batch 241.** Hand on the ground, pat the bike and the one-legged high chair, which were to be on L1, have **no button now**: ask the user when one of them is built.
- Done: flamingo moved from Circle to R3; Circle while standing is the knee (and from the flamingo) until the staggered stand is there. **Not seen in the game.**
- **Tiers (user):** sitting, knee, standing, spreader are tier 1; what starts from one of them is tier 2 (staggered, high chair, flamingo ...). A tier 2 move must also lead on to tier 1 moves it did not come from, "without going backwards".
  Give every new one its exits when it is built and test each way out: staggered to stand (Square) and to the knee, high chair to stand (Square). The user's own examples of chains were "just examples", not button changes: the table holds.
- Not answered by the user: keep spreader from the knee (Triangle) and knee from the spreader (Circle)? They stay until then.

### Planned - StuntzMode as a tree of moves (the user's, December 30; NOT started)

- Done in Batches 224 and 227: one hander, no hander, flamingo. Left: pat the bike, high chair (each with a reference from the user first).
- **Do not build yet:** first the user finishes testing the poses with Jason and Lucia, then sends reference clips for each new move. "Dont assume anything based on these descriptions."
- Each pose offers only its own moves, and only those are in the prompts. Circle knee knocker, Square stand, Triangle spreader, Cross the pose's own fourth; the button of the pose one is in sits down.
  - Sitting: knee, stand, spreader, **one hander**. Knee: sit, stand, **one hander**; no spreader. Stand: knee, sit, spreader, **pat the bike**. Spreader: knee, stand, sit (stays, "that animation looks fine"), **high chair**.
- One hander: left hand off the grip and out for a few seconds, then back. Pat: only from standing, left hand pats the top of the bike like an animal's head, then back to the grip. High chair: from the spreader, the legs come together
  and rest on top of the bike. A toe drag was only an example (needs ground contact and the bike's own swing).
- High chair goes to the spreader (Triangle), stand (Square) or sitting (Circle, as there is no knee knocker from here; my choice of buttons). Its Cross stays open for a later move (user).
- Cross on a bike is the e-brake (user). `STANCE_BUTTONS` already switches `VEH_HANDBRAKE` off from the wheel-up to the landing, so it is free there. A Cross held from before the lift must not start a move: only a fresh press.

### Batch 228 - RSV4 V2, the 636's own designs, and the shop crash (user, December 31, after both bikes in the game)

- The user on the RSV4: "the headlights are in the wrong spot (the light itself not the housing), some letters on the aprilia design arent visible/cut off". On the 636: "it crashed scrolling through customizable liveries... the bottom of the list
  crashed it", "most of the customizable ones did work but a few looked off".
- **Crash:** the game's own texture streaming reads at index -1 when a full-size picture is asked for again while it loads (`+0xfd193`, the same place as the Fireblade's crash on December 30). Closed in the loader for every vehicle:
  `crates/larp-hle/src/texstream.rs`, new `callhook::replace_code`. Checked: bytes and jumps of the build, a unit test of the replaced instructions (`cargo test -p larp-hle --lib texstream`), `cargo check -p larp`. If it comes back, look for the
  "texture streaming:" line at the start of the play log first.
- **Lights:** the glow points of the RSV4's headlights, high beams, day lights, front indicators and tail lamp lie in its lenses now (`light` lines in `rsv4.parts`; read back from the built table). The high beams glowed on the nose between the lamps.
- **Letters:** "aprilia" whole on the tank (black/red/purple and the pattern made from it) and on the belly (lilac, black/red, black/gold), the big "a" whole on white/gold, X-Trenta's right belly, stray specks gone. The X-Trenta's very large letters on
  nose and wings run off the panels by design and stay.
- **636 patterns:** six carried two of the game's overlays (stripes, arrows, symbols) over ours; taken out. That these are the ones that "looked off" is a guess.
- Pack: `SqueeGTA\rsv4-v2` (`build.py`, `pics.sh`), row in `CrxLocal.ps1` from the 636's, backup `own-cars-before-rsv4-v2`. All 834 model files are the 636 pack's, byte for byte. **Not seen in the game.**
- Room: the picture file is at page 1.98 of 2.09 million. A bike takes 60,000 to 140,000: the next one needs smaller pictures (2048, as the game's own patterns are) or fewer.

### Batch 229 - 636 V2: the plate off the tail tidy, and the shop crash again (user, December 31)

- The user: "one of the 636 customizable liveries crashed again but i got through more this time. also could you actually delete the plate completely from the tail tidy option". The RSV4 V2 was not tested because of the crash.
- **Crash:** Batch 228's guard worked (its line is in the play log) and the game ended one step on, at `+0x3e439b4`: it took a request off an empty list. `texstream.rs` is now two guards in place of that one: a request for parts that were asked
  for already is served without a command, and a count longer than its list is passed over. **Why the list runs short is not known**, so this may not be the last of it. The play log counts both ("requests passed over so far"); on the next
  report read that line and `larp\data\7952987A\crashes.log` first. Two unit tests with the title's own instructions, `cargo check -p larp`.
- **Plate:** the tidy's own hook (`mod_plate_r`) is inside the tank now, at every level. Three files of 834 differ from the pack before.
- **Pictures:** the player's-own-colours designs of the Fireblade, RSV4 and 636 are 2048 like the game's own, a quarter of the data to load while scrolling; page 1.85 of 2.09 million.
- Pack `SqueeGTA\zx636-v2`, row in `CrxLocal.ps1` from `rsv4-v2`'s, backup `own-cars-before-zx636-v2`. **Not seen in the game.** Open: which of the 24 patterns "looked off" (renders of all three drawn shapes look right).

### Batch 230 - RSV4 and 636: every livery checked in the user's two clips (user, December 31)

- The user: "i recorded 2 videos one of the 636 in the shop going through parts. one of the rsv4, check the liveries make sure they look accurate." The clips also show the crash guard at work: 7 requests passed over, the whole 636 list scrolled, no crash.
- **636 race designs:** "Kawasaki" on the belly was cut at the lower edge with half a Pirelli sticker behind it: whole and higher now, sticker gone. White one side and coloured the other side of the nose, and the steep "Ninja" on the left, are the source's own.
- **RSV4:** white/gold and lilac/red had a ragged edge at the nose; white/gold also dark specks, screws and a stray "1"; tricolour had scraps of cut stripes. Redrawn. Black/red got the nose edge too, black/gold is made from it.
- **Player's-own-colours designs, both bikes:** names stood twice (the source livery's under the bodywork's black ones), stickers were blank rectangles. Taken out; a thin rim keeps the black letters readable. X-Trenta's large "a", "LIMITED" and wing words stay.
- Red mirrors or fork feet under another livery are the sprayed colour of the shop's Mirror and Fork Material, not a livery fault.
- Work: `fix3.py` in `rsv4-v1` and `zx636-v1` (before: `liv-v2`), pack `SqueeGTA\bikes-v3`, row in `CrxLocal.ps1` from `zx636-v2`'s, backup `own-cars-before-bikes-v3`. Only `own-picture.bin` differs. **Not seen in the game.**

### Batch 231 - RSV4 and 636: the black names back on the player's-own-colours designs (user, December 31)

- The user recorded a clip of all liveries of both bikes with Batch 230. **Seen in game and right:** all finished liveries of both, "Kawasaki" on the 636's belly, the clean nose of the white/gold RSV4, no doubled names; the scroll gave no crash (one request passed over).
- **Wrong, from Batch 230:** it put number 0 under the black letters everywhere, but the number that leaves the sprayed colour bare differs per design. "RSV4" was a solid white bar on Ultimate Rogue and both Streamline Racers, gone on Torpedo Shark; "ZX-6R" and "Kawasaki" were gone on the 636's race shapes.
- Now each design has its own number (`fix3.py`: RSV4 dc, 49, 4e, 24 = 1, aa, 57 = 0, 1a = 4; 636 the number of the tank), read off the clips with the bike sprayed red and yellow. RSV4 `8c` isn't in the shop's list; not known, no rim there.
- Pack `SqueeGTA\bikes-v4`, row in `CrxLocal.ps1` from `bikes-v3`'s, backup `own-cars-before-bikes-v4`. Only `own-picture.bin` differs. **This fix not seen in the game yet.**

### Batch 232 - The crash in the wheelie; hands, wrists and feet (user, December 31: "some times the arms/wrists/feet look unnatural")

- **Crash (`+0x3e425da`, 13:31):** not the moves. The game's list of open textures has a fixed number of places and none was left, after 3 minutes of scrolling liveries and then a fast ride. `texstream.rs` gives the pool twice the places
  (`POOL_SIZE`, 16 bytes each, never over 0xE000). The play log says "texture streaming: open textures", with `taken`, `places` and `titles` (what the game wanted; 0 = the change came too late), at the start and each time it gets a sixteenth fuller.
  **Why places are not given back is not known**; if `taken` only ever climbs, something leaks and this only puts the end off.
- **Seen in the clip (Lucia, 636):** hands stayed the fist of the grip in every move; wrist and elbow came apart in quick swings; the flamingo's shin and foot looked twisted.
- **Hands:** the fingers open by station (`M.OPEN`: flat for point and up, loose for hanging, a fist for the flex) and close on the way back. Bones `SKEL_[LR]_Finger<0-4><0-2>`; their numbers are the game's hash of the name
  (`guard.tag`: ELF hash of the capitals, mod 65167, plus 368; matches every number we had). Read once on the grip, a batch of their own: if the game refuses them the hands stay fists and nothing else is lost
  (log: "10 of 10 fingers can open", "fingers not taken").
- **Arms:** elbow and wrist are sprung on the joint before them, not in the world. Most the hand turned off its forearm in the drawings: 99 degrees before, 7 now.
- **Flamingo:** the thigh comes across with the shin; the ankle points as the leg goes back and draws up as it swings out (`solo.toe`).
- Test: half of what it charged a tick was its own button check, now made once a name. The heaviest tick stays 89,100 of 90,000 (a pose being fitted). **Not seen in the game.**

### Batch 233 - RSV4 and 636: liveries sharp close up (user, December 31)

- The user: "when i get close to the bike in first person the quality really looks not good... the cbrs and other bikes we modded dont have this". Seen at the end of the clip of 14:57, on foot beside the RSV4, the Fireblade and the 636.
- **Cause:** the designs in the player's own colours were cut to 2048 by taking every second dot (Batch 229), so every edge was a staircase; the baked liveries had hard edges and specks too. On two RSV4 designs the big "a" on the tank had a
  notch: the box that takes out the small "aprilia" reached into it.
- **Now:** all 17 liveries and 24 own-colour designs of both bikes go through `prep/smooth-designs.py`, the own-colour ones at full 4096 (`.idx4`). The "a" is whole. The Fireblade's own-colour designs are still 2048 with hard edges.
- **Watch for the shop crash:** full size is back because the loader's guards (Batches 228, 229, 232) held in the user's last clips. If it returns, read the "texture streaming" lines first; `.idx` instead of `.idx4` goes back to 2048.
- **It is back, in the ride (user, January 1, 23:44, on the 636; the same place as on January 1, 02:15): `+0x311eb4` / `+0x311ea1`, null read on a subrender worker, a texture that is not there.** The guard mended the lists 2, 24, 83 and 199 times in the minute before;
  of all play logs only four say "put together again", two of them ended so. The user is sure it is the made-up liveries and wants the cause fixed, not another guard ("a band aid instead of fixing it"). **Not proven.**
- **A real fault of ours found (January 2):** the description is right (`like` is BC7, the same as the game's own). The *blocks* are not: each of our 61 pictures of 4096 kept its largest level in one block of 4096 pages (16 MB). The game has no block over
  1024 pages (4 MB): none of 1,014,499 in its 46 files, and its own 4096 picture is cut into four. The full-colour designs and masks were always 4096, which fits crashes with both the 2048 and the 4096 index pictures. That it is what breaks the lists is
  likely, **not proven**: nobody has watched the game unpack one. `opensix-blocks.patch` (not compiled yet: no .NET here) and a check in `livery-pictures.cs` for new ones; `prep/recut-picture.py` for the file that is there.
- **Done on the PC (January 2, with the user's yes):** `own-cars\own-picture.bin` is E3916A48309C9232B6AAFAC1139383B7C543C966C3206BF71D7AF761DF0F6638 now: 61 blocks cut, every picture the same, `Set-SqOwnPicture` builds the expected file from it. The old one (C8802208...) is in `own-cars-before-recut`. **Not seen in the game.** The next row in `CrxLocal.ps1` needs this hash in `FromFiles` (the car list is the same as `bikes-v7`'s). The friend's set has the same fault: a new zip after the user's test.
- Not changed: the engine. Close up the game shows the `_mid` body, about 12,900 triangles there on the RSV4, 10,500 on the 636, 17,900 on the Fireblade (`_hi`: 39,400, 31,600, 44,000).
- Pack `SqueeGTA\bikes-v5`, row in `CrxLocal.ps1` from `bikes-v4`'s, backup `own-cars-before-bikes-v5`. Only `own-picture.bin` differs; page 1.94 of 2.09 million: the next bike needs smaller pictures or fewer. **Not seen in the game.**

### Batch 234 - The boot hooks the peg, open hands, a no hander that lies back (user, December 31: "it doesnt hook the peg and looks floating")

- **Boot, from the clip:** matched to the model (camera worked out from mirrors, grips and exhaust, 5 px), the boot hung beside and behind the peg, and was up to 5 cm further out than asked with the toes turned out. Why the game does that is not known.
- **`M.hook`:** the peg lies across the instep, in the crook of the ankle; toes 47 degrees down (level, with the wheel up), 2 cm clear of the frame. The way there goes round the end of the peg (toes up and back first, then down behind it): straight there they went through it.
  The peg is measured per bike (`peg` in `bike_seats.luau`: the middle of the rider's peg, y and z); without it, 3.5 cm under the ball of the seated foot, which was within 1 cm on the Fireblade.
- **`guard.seeHook` / `M.miss`:** the real boot is read a few times a second and what it misses by is added, at most 12 cm and 35 degrees, eased in. It gives up if that does not help. Log: "boot under the peg: ... m off at first, ... m now".
- **Fingers:** the claw was ours: 11/17/11 degrees a joint plus 3 for each finger made 66 at the little one, and the thumb stayed around a grip that was not there. Now 6/11/6 plus 1.5, and the thumb comes up out of the palm (the way the middle finger bends tells where that is).
- **No hander:** an arm straight up and one straight out, both held, was a scarecrow. Now he lies back 10 degrees, elbows loose (`wing`), one arm rises while the other sinks, both down in between.
- Leaning away from a free arm is less (4.2 to 2.6 degrees): he hung to the right.
- **Found on the way:** standing with one hand off, the wheel at 60 degrees or lower, the whole lean took the other hand out of reach on Lucia's measurements: no solution, and he would sit down. The lean is smaller there, and goes away if a pose fails.
- **Not seen in the game.**

### Batch 235 - RSV4: every design in the player's colours takes the picked colour (user, December 31: "is that how you intended custom liveries to change colors?")

- **From the clip of 15:57 (off-white spray):** right on Ultimate Rogue, Moto-Racer Sponsored 1 to 3, Oilu Racer 1 and 2, Machina 2. **Dead:** both Streamline Racers (white band, nothing picked) and Torpedo Shark (no shape; 1 did nothing, 2 painted everything).
- **Now** those four records have the colours of Moto-Racer 1 and 2 (`@` in `livery-records.cs`): FA73085C and CAFDDCAA as B1C5F66C, 3F1164D0 and E08462FD as 8A69F66C. Pictures: 4e in three numbers, 24 the shape of the factory livery f1 (8c has the same one, but the shop doesn't list it).
- Read back from the built records: colours, picture, own id. Models, names and car list are byte for byte the ones before; `own-packs` and `own-picture.bin` differ. Pack `SqueeGTA\bikes-v6` (`built.py` there is the full recipe now), backup `own-cars-before-bikes-v6`.
- **The 636 is not checked:** none of the clips shows its customizable list with colours being picked. Its records for 1EF4, 631D, 315F, F1D4 and 8B00 look like the RSV4's dead ones (mask 790E, own fixed colours), so look there first.
- **New crash, once, cause not known:** 16:13:35, riding the 636 in first person, not in the shop: `+0x17cf30f`, read of 0x18, called from `+0x17cbae7`. Not the texture streaming ones. Open textures were far from the limit at the last count (19,961 of 57,344, seven minutes before).
- **Not seen in the game.**

### Batch 236 - Crash on a texture that is not loaded yet (user, December 31: "game crashed again though")

- **`+0x17cf30f`, reading 0x18, 16:13, on the 636, 65 things streaming:** the title writes the texture list of a layered material (`+0x17cbb00`, up to 8 layers of 7). A slot that names no texture gets a stand-in of the title's; a texture that is named but has no view
  (`texture+0x28` null: not loaded yet, or given back) is not checked for, and it reads through null. Not the poses: the last wheelie move had ended, and no mod code is in the stack.
- **Fix:** `script_guard.rs`, the third null object: the slot's own stand-in goes there and the same read runs again, at all eight reads of that routine. Shows as one layer plain until the texture is in. Off with the rest by `LARP_SCRIPT_GUARD=0`.
  Log: "script guard: ... textures not there yet replaced N times".
- **Not known:** whose material it was, and why it was drawn without its texture. About 100 other routines of the title read views the same way; only this one has been seen to fail. If N is large in a log, look for the cause.
- `opensix-mods.log` lists reads only at 1, 2, 4 ... 512: the last one before a crash says nothing about the crash.

### Batch 238 - Jason's sleeves in the seated moves; the game stood still (user, December 31: "his shirt sleeves lock in place when doing one and no hander")

- **Sleeves, seen in the clip of 18:25** (seated one and no hander; right while standing and on the knee): a loose shirt gets our pose only while the script publishes (Batch 204, `wheelie_view::posing`). Seated in third person it published nothing,
  so the shirt stayed on the game's rider, both hands on the grips. Lucia's tight clothes are bones and never showed it.
- **Fix:** `guard.hush` in `wheelie_stance.luau`: with a hand or the boot off he publishes zeros (no view asked for). Also, standing up straight out of a no hander had a gap of four ticks (the 65 ms throttle after a pause): published at once now.
- The runtime test now checks all poses, moves and changes, in both views: whatever moves the body (fingers aside), the clothes hear of it within three ticks. **Any new move must keep that.**
- **The game stood still, 18:34, after a crash in first person:** not the view. All threads waited for one that walked a list of textures still to load (`+0x4f9a3d0`, caught at `+0x4f9a470`); 30 s later the title's watchdog ended it (`+0x23cf683`).
  That the list went round in a circle is concluded from the code and where it was caught; the title's `.dmp` is the one of December 15 (it never replaces it), so the links were not seen. Our guard for textures asked for twice had counted 2 in the same
  seconds, but it had 1 and 7 in other runs without this. **What spoils the list is not known.**
- **Fix:** `texstream.rs`, `mend`: each list is looked through before the title walks it and put together again if a link is wrong, also list 4 (textures given back). Log: "the lists are looked through before each walk", and
  "a list with a wrong link was put together again" with the count. Unit test on the PC; the five calls checked against the build's bytes.
- Open textures: 13,204 at 18:20, 17,388 and 21,429 within ten seconds just before it stood still, of 57,344.
- **Neither seen in the game yet.**

### Batch 239 - The picture broke when a vehicle was called in (user, December 31: "the game is tweakin now when i called in my fireblade too i think its not model related")

- **Not the models**, as the user thought. Log of 19:46: `dynamic descriptor slots: no free run`, 20:35:17-31 and 20:42:42-43:13, over 800,000 refusals, up to 1,130 draws and 2,390 indirect executions a frame dropped.
- **Cause:** `larp-land` gives finished lists back, with the slots and memory they hold. Since batch 36 it ran below normal, while the title's recording and job threads run at the highest level. With every processor full it hardly
  ran: 50-115 ms a frame (usually 5-8; its plain memory work stretched as much as the rest), the lists piled up (the process +4.6 GB, the PC's shared memory +2.9 GB) until the 131,072 slots were gone.
  How many lists waited was not in the log; it is now.
- **Fix:** `landpace.rs`: from 192 waiting lists the thread runs at the title's level, from 512 or with under a quarter of the slots left above it, back down at 48. With 1,024 waiting, or few slots left, a submission waits for it,
  24 ms at most. Log: "landed lists: the thread ... fell behind", and the refusal line now names `free` and `lists_waiting`.
- Also seen: the PC's commit stood at 79,431 of 79,865 MB just before the second time (Windows then made the page file larger). Not the cause of the first.
- Unit test passes by itself; `cargo check -p larp` fine on the PC. `cargo test -p larp-gpu --lib` does not build (`scratch_words` missing in ten test lines of `host.rs` and `hardware_test.rs`, from before this).
  **Not seen in the game yet.**

### Batch 240 - RSV4: the name on the tank in every style of a custom design (user, December 31: "was missing something from the tank or something")

- **Seen in the clip of 20:31** (readable from 200 s on): on Moto-Racer Sponsored 2 in Lava over red, and on 3, a solid blob lies where "aprilia" belongs. The body's black letters show only through the **sprayed** number; the three styles share one
  picture but each sprays another number (1: 0, 2: 2, 3: 1), so the plate of 0 under the letters was right for style 1 alone.
- **Now** the designs have the letters themselves (`T='draw'` in the work folder's `common.py`): number 1, on a thin rim of 0 (on the tank 0 on 1 where the ground is mostly 1). Readable whichever number is sprayed. Moto-Racer, both Streamline, Torpedo Shark, Oilu,
  Machina, and the unlisted one. Ultimate Rogue has one style and keeps its plate. Frayed stripe edges on the tank are straight, also on the finished black/red/purple livery.
- **Compared with RIDE's originals, right as they are:** the finished black/red (f2), tricolour (f1), X-Trenta (its name runs across the front of the tank).
- Only `own-picture.bin` differs. Pack `SqueeGTA\bikes-v7`, backup `own-cars-before-bikes-v7`. **Not seen in the game.**
- **636, open:** the clip of 20:41 is damaged for its first 80 s, the whole shop visit; the user will record again once the game runs well. They see "just a couple more issues", and "RS Sports" always has a brass sheen: cause not known yet. The 636's designs still
  use the plate under the letters, so its second styles may have the same blob: check there first.

## Batch 225 - Friend packs: installing one takes no other out (December 31)

The user: a friend installed the CBR and lost the ZX-6R; "these installers should work regardless of if others are installed or not from me".

- **Cause (most likely, not confirmed on the friend's PC):** `Remove-Old` in `Mod.ps1` took out every pack of the `friend-cars` kind, with one line of text. The ones sent late on December 29 were already repaired and worked.
- **Now** they are taken over (`Add-Older`, `data/older`, `make-older.py`). ZFT folder of ours in `packages`: the installer says no and changes nothing. Vehicles' data in the packs unchanged.
- How it works and what the test covers now: docs/friend-packs.md. Work folder: `tools7`, `out7`, `older`; what was in Downloads: `before-dec31-downloads`.
- **For later:** keep a copy of every version that went out and give its folder to `test-pack.py`.

### Batch 241 - StuntzMode: rev bomb on L1 (user, December 31: "hold down L1 i can also rev and rev bomb R2 without it forcing my bike down from the wheelie instantly")

- Held, sitting, on the knee and standing; not in the spreader, not with the D-pad held (Twelve O'Clock's crew and settings). No animation (user). Prompt: L1 REV BOMB.
- **Two halves.** The bike: `crates/larp-hle/src/clutch.rs` opens the clutch of the bike the player drives. The front: Twelve O'Clock reads R2 as "up or down", so while L1 is held its `gas` is a steady 0.5
  (`up.sqGas`, one line after `controls()`, `Set-SqTwelveStance`). Stick, brake and R1's swerve work as before; with the stick let go the front comes down as it does on a held gas, and with no drive the bike rolls out.
- The word from the script: `sq_wheelie_clutch` = `@time` in the same file as `sq_wheelie_view`, four times a second, gone at once on release; the program forgets it after 700 ms.
- **The title's engine and gears** (build 1.0.2.1, RVAs): step `0x519b420`, called at `0x5190ac6` by the vehicle step `0x5190540`. Transmission: +0 the vehicle (handle at +0x9c), +0x50 kind, +0x54 clutch pedal, +0x58 plates (0 open, 1 closed),
  +0x60 where the clutch is going, +0x6c slips, +0xc4 / +0xcc gear now / wanted, +0xe4 the last gear down. `0x519c470` works out the clutch, `0x5199b70` the torque through it (none while it slips), `0x519da80` the throttle: **cut by the clutch as long as +0x58 and +0x60 differ**,
  so all three have to be 0 or the engine does not rev. Our hook is the call at `0x519b7a7`, after the clutch is worked out and before the torque. The title's e-brake (X / A) opens the same clutch AND brakes the wheel: that is what slammed the bike down.
- Checked: unit tests, the stance runtime test, the patch test on the real script, the program compiles. In the log: `rev bomb: ready` and `rev bomb: the clutch of the player's bike is open` in the log.
  Open: how the revs sound, whether the title shifts while they are up, how the bike takes the gear again on release.
- **First ride (user, January 1): "L1 is how the weapon wheel gets brought up".** The log had the clutch open; the wheel came up over it. Now off as well while the wheel is up: `OPEN_WHEEL_MENU` (the weapon wheel), `TOGGLE_HOLSTER`, `QUICK_EQUIP_ITEM`.
  **In `truekeys-bindings-dump.tsv` L1 has TWO codes, `3008` and `9`** (Batch 237 looked at the first only): look for both, and the same for other buttons. **User, January 1: "rev bomb works now".**

### Batch 242 - Grain in the sun's soft shadows (user, December 31: "prominent shadow issue ... grainyness ... especially at faster speeds")

- **Seen in the clip of 23:05** (a tree's wide shadow on a white wall, 720p to 1080p, DLSS K, `taa` the title's own 2, camera shift right): speckle in the half shadow, another in each frame, in motion most.
- **Cause:** `191ecaed66eea3b1` takes its samples at angles turned by blue noise. With four evenly spaced angles over a whole turn only four times the noise, cut at 1, counts: clumps, no blue noise. Batch 139's eight had it worse: between frames the
  pattern moved by a twentieth only (8 x 0.618 = 4.94), so nothing averaged it. That may be why it looked worse to the user; `taa` was 0 then too.
- **Now:** twelve angles, the noise turns them within a twelfth of a turn, another pair first in each pixel and frame; pixels where two pairs find only light or only shadow stop there. Simulated with the title's tables on leaf clumps: grain in one frame
  0.076 to 0.030, after eight frames averaged 0.0256 to 0.0065, mean light nearer the title's than before (off by 0.001, was 0.006). Samples in a half-shadow pixel: 180, were 60; elsewhere 60, were 30.
- **Second clip (23:50, user: "didnt change i dont think ... under the bike as im moving"):** the new program was loaded. Another thing is seen there: after sunset, a fringe of dark specks some 10 to 40 pixels wide round tyre, shoe and exhaust on the road, all
  sides, in motion only; clean when the bike stands. Not this program's edge. The sun's screen-space shadows are the title's 0, so not those. **Suspected, not shown:** the corner shading `ssro_sample_count`, 2 by the title on the Series S (1, 2, 4, 8; takes effect at once):
  too few samples where the road was just hidden and has no history. To be tried by the user in F10 at 8; 1 against 2 cost about nothing (run 210211), 8 is not measured. Next if it changes nothing: `rt_dynamic_shadows` off.
  **Answer: 8 changes nothing** (run 235552; the log has it taken at 07:58:29 UTC, with some ten seconds of play after it). `rt_dynamic_shadows` was not tried in that run. Now suspected, not shown: the indirect light's one ray a pixel
  (`DeferredGather_*`), which finds the black tyre from the road next to it. Asked for: one clip with `rt_dynamic_shadows` off, then `global_illumination_quality` ultra, flipped in F10 (the log times each flip). The card was 84 to 93 % busy on the ride, so ultra is a test, no cure.
  **Answer: neither changes it** (the log has both flips; GI ultra by a frame reset). Instead of more guesses, **Testing > Save a frame with F11** (`FrameSave1`, off; larp's key was F7, which switches first person: user): the launcher builds `--profile diag --features diagnostics` into `target\diag` and sets
  `LARP_CAPTURE` to `launcher\frames`; F11 saves one frame: every target as a PNG (whole size now, was half) and `frame-<n>-ops.txt` with the programs in order. The targets are read at the frame's end, so in that build with a capture folder the pool's textures
  do not share memory (`poolheap::shared`, about 2.5 GB more of the card). Find the first target that has the specks, then its program.
- **Third clip (00:07 on January 1, its end, 290.5 s; GI just put back ultra > high > medium): the specks are the indirect light from the screen probes.** Behind a truck that drives off, the revealed wall, grass and pavement are black but for a regular grid of
  lit, blue-noise-edged dots some 50 output pixels (33 rendered) apart, which fills in within about half a second. So a pixel with no history takes its light from a probe picked with noise, and most probes there have none yet. The ring round the tyre is the same on a small
  scale: road just revealed. Likely cure: where a pixel has no history, leave out probes without light and weigh the rest. The program is not identified yet (not in `shaders/replace`; the title's translation runs); the F11 frame is to name it.
  More GI quality does not help (ultra tried), which fits.
- **Found in four saved frames (F11, January 1): the program that gathers the indirect light over the frames, 34fb51b8a0312e82.** FinalGather (2dc364df5d3278b8, 940c2635dc1312f4) writes for each point how many frames its light may be kept (the low four
  bits of the R8_UINT target, `gbufRoughTex` in our source) and a contact shading (three bits; a change of it also drops the history). Near what moves the first is 1, so one frame's few rays are shown as they are. The user: it is all
  indirect shade, worst at speed. The frames agree: 10 to 50 % of the points of every kind of surface had two frames or fewer.
- **`LARP_STEADY_LIGHT`** (`shaders/replace/light_steady.hlsli`; Picture > "Grain in shaded areas", **on**): a point with fewer than 8 frames takes the mean of this frame's light in the 5 x 5 round it (same kind, plane, direction), the more the fewer
  frames it has; diffuse light and the probes' reflections. Keeping more frames instead leaves a trail behind what moves (simulated), so the frames stay the title's. It runs Darner's source of the program, where the title's translation ran before.
  The dots' grid right after a change of GI level is wider than 5 x 5 and may still show for half a second.
- **First clip with it (00:54 on January 1; the log has the program in use):** the user sees little change. Measured by eye in brightened frames: the ring of sharp black specks is down to a few dots at the tyre's edge, but the shade under the bike has a lumpy edge
  that changes each frame (the noise comes in lumps wider than 5 x 5). Second step: the last frame's light **of the same place on the screen** (`steady_still`), for the shade of a followed vehicle stands still there; only where the ground moves over the screen by
  more than a texel, same kind and distance, as far as it agrees. Simulated: flicker to a quarter; a passing car's trail 0.06 > 0.13. **The second step is not seen in the game.**
- **`cargo test -p larp-gpu --lib` compiles again** (blocked since about batch 100 by two hardware tests of `HostList::scratch_words`, which is gone: scratch memory is handed out on 256-byte lines by `scratch_view`, and the tests now ask that; both pass on the
  3080 with `--ignored`). 780 pass, one fails: `a_debug_second_leaves_the_host_uncreated` (a logged second of the meter makes the host device when there is none; in the game there always is one). Cause not looked for.
- Not covered: `ab5455fc6abb804f` (batch 139), and the two for checkerboarded 4K. **Not seen in the game; its frame cost is not measured.**
- If it costs too much: eight angles the same way (`q < 4u`, `% 4u`, `1.0f / 8.0f`) are 0.040 and 0.0077.

### Batch 243 - The runtime ZIP was sent for the logs (user, January 1: the friend "uploaded the whole squeegeeta runtime instead of his logs")

- Both ZIPs land on the desktop and both began with `squeegeeta-`. Check my PC > Export runtime now asks first and says where the logs are (No is the default), and its file is `NOT-LOGS-runtime-for-another-PC.zip`. Import takes any name, old ones too.
- The friend's logs come by Google Drive ("SqueeGTA logs"). The Drive connector here does not list files the friend owns: the user downloads them to Downloads.

### Batch 245 - New cars and bikes to a friend: a zip and a button (user, January 1)

- The user: the friend does not see the new 636. Model files are never in the repository, so neither Stable nor Beta brings them; the friend's set was the one of `SqueeGTA-Launcher.zip` (December 30). "build some sort of 'install' button thats on the cars page somewhere, where we can feed
  my launcher pre-formed zips from you ... totally fine if its only compatible with my launcher too".
- **Cars tab, `Install vehicles zip`** (`Start-SqVehicleZip` in StoryMods.ps1, the work in `scripts/VehiclePack.ps1`). The zip's `Install.cmd` carries a copy of the same file, for a launcher without the button. Only `kind` `squeegeeta-vehicles`; seven known file names, each by SHA-256; nothing of a zip is run.
  Everything or nothing, the old set stays as `own-cars-before-<time>`. On a test it goes into Stable's kept set too, or the vehicles would be gone after the switch back. Refused while the game runs, and for a zip that lacks a vehicle the PC has (`retired` names those dropped on purpose).
- **For each new vehicle from now on:** `scripts/car-tools/vehicle-update/Make-VehicleUpdate.ps1` with a `spec.json` (title, question, picks, retired, readme). Always the whole set. `instead` is the vehicle a pick replaces; every other choice of the friend stays. Work folder `SqueeGTA\vehicle-update`.
  Output: `Downloads\SqueeGTA-Launcher-New-Bikes\SqueeGTA-Launcher-New-Bikes.zip` (1.1 GB: 636, RSV4, newest Fireblade).
- Check: `scripts/tests/Test-VehiclePack.ps1`, and the real zip into a copy of the friend's December 30 set. **The button has not been pressed in the real launcher yet, and the friend has not installed the zip.**

### Batch 247 - Stutter from VISE 1.2.6's file dates, not from Alpha (user, January 1: "stuttering and sluggish in alpha, doesnt feel as smooth")

- Alpha's engine is Stable's: it differs in RealStuntz, launcher scripts and notes only. Settings equal but for the wheelie mods and `first_person`.
- **Play logs:** 013758 and 014039 are the same Alpha commit (9cf9272a). 95th percentile of the frame times 33 ms in the first, 60 to 72 ms in the second and in 020752, the median 30 to 33 in all. Between them VISE went from its earlier version to 1.2.6 (its folder: 01:40:29).
- **Cause:** 1.2.6's 49 library scripts are dated 09:13 that day (UTC unpacked as local), so until 09:13 VISE reads them again four times a second; vise.log: "perf hitch: severe", 28 to 34 ms, all of it vise-luau. The mods' folder is shared, so Stable had it too from then on.
- `Set-SqScriptDates` (found and written by the RealStuntz session on Alpha) is on Stable with this. In a later play log look at the 95th percentile: near 33 to 38 ms again. **Seen: play-20270101-022528 (Alpha 4c6e1393): 95th percentile mostly 36 to 47 ms, one hitch line instead of 26; the user: "its all smooth again".**

### Batch 248 - Update buttons on the Mods tab (user, January 1: "some sort of 'update' button next to the mods that have repos that are pullable from")
- `scripts/ModUpdates.ps1`. StoryMods.ps1 keeps the version of each mod that was tried here; `mods-session\mod-updates.json` holds the player's updates, used while newer than ours (`Use-SqUpdates`, called in the window, the setup worker and `Use-SqMods`). The button stands in the row in place of "Installed" only when a newer release exists; "Back to x.y" in the mod's panel takes it out again. Asked when the tab is first seen, at most every 6 hours (`mod-news.json`), or by "Check for updates".
- Before anything changes: own page, size, SHA-256 and the files being where the installer looks. Homestead's page (Forgejo) gives no checksum: taken over HTTPS, held to from then on.
- No button: Twelve O'Clock (StuntzMode is fitted to 1.1.0) and Truekeys (offsets of its key pictures): the row says "x.y is out"; a launcher update brings them. Ours, local ZIPs (Knee Down, Spotify App), cars and logos: nothing.
- Tried into a scratch folder that day, installed and verified, not yet played: Custom radio 2.1.0, Homestead 0.6.0, Extended shops 1.3.5, Better GPS 0.5.0, Real Florida Lite 3.2.5. Two things came up: Real Florida now has `.needs` and `.zmt` files (the installer dropped them), and a car model (`stream\real-brands-cars`, left out with Real logos on); Homestead wants pictures, properties and pets gone at an update.
- The mods' folder is shared by Stable, Beta and Alpha: a launcher without this file puts its own versions back at its next Play. Homestead and Extended shops keep things in the saves, so the older one may then not read them.
- Tests: `Test-ModUpdates.ps1` (offline), `Test-StoryView.ps1` (the buttons), `Show-ModNews.ps1` (asks the real pages, changes nothing).
