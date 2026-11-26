# Squeegeeta agent handoff

Read this file at the start of each task. Update it in the same change whenever you modify the repository. Keep it brief and replace stale status with current evidence. Record what changed, the revision and commands actually tested when known, any unresolved failures, and the next concrete step. Also update it when the user reports a result that changes the next step.

## Target and workflow

- Squeegeeta is a VIctory fork for Windows x64 and Direct3D 12. The target PC has an NVIDIA GeForce RTX 3080 12 GB, Ryzen 5 5600X, and 64 GB RAM. The installed GeForce Game Ready Driver is 621.40 (released November 24, 2026). The crash log reports Windows 10.0.26200.
- The user's Windows checkout is `D:\GTA6\Squeegeeta\squeegeeta`. The game executable is `D:\GTA6\game_scarlett_master.exe`, and the shader archive is `D:\GTA6\shaders.rpf`. Keep game files and generated caches outside the checkout.
- Push updates intended for the user to `origin/rtx3080-baseline`, then provide the new single-line PowerShell command to sync, build, or run as appropriate.
- Send Windows PowerShell commands as individual one-line blocks. The user observed reversed multiline pasting. If the prompt shows `>>`, use Ctrl+C to return to the normal prompt before entering a command.
- Linux Codex Cloud supports source work and portable checks. Windows builds, shader validation, and GPU performance measurements belong on the target PC. Use the existing checkout.

## Last verified state

- At onboarding, `squeegeeta/main` matched upstream `Marvisak/VIctory` at `63bcca4`. Linux passed 87 tests across five portable packages and the asset-policy check. The full Linux build failed on Windows-only symbols in `victory-gpu`.
- The user's screenshot confirmed a successful `cargo build --release --locked -p victory` on Windows. The Windows workspace test result is still unknown.
- The Windows `translate --cache` run completed for `shaders.rpf` and `game_scarlett_master.exe`: 25,603 translated, 301 refused, 258.5 seconds, and a 1,334 MB shader cache. The RTX 3080 pipeline prebuild finished in 1,422.2 seconds. The pack reported 28,164 records, with 23,057 made and 3,607 already in the library. The skip summary included 395 host refusals. The release launch opened a black Americas window and then exited before menus. The log reports D3D12 device removal after submitting one command list (0x887A0004, device reason DXGI_ERROR_INVALID_CALL 0x887A0001, no breadcrumbs). The preceding depth-texture writable-twin line is context. Baseline frame times are unverified.

- The pasted crash excerpt starts mid-run with descriptor slots past the host heap (slot 1240759, capacity 934464). It also shows a format 115 host texture creation failure (0x80070057) before the device removal. Neither warning is confirmed as the cause. The excerpt lacks device initialization and a debug-layer validation message. Capture stdout and stderr from process start.

- The next diagnostic capture confirms the D3D12 debug layer could not load. The run logged a frame presentation, window setup, and a loaded pipeline library before descriptor heap capacity warnings. The user saw a black screen. The capture ends at the warnings and gives no terminal outcome. Install Windows Graphics Tools and retry with the existing cache.

- The diagnostic excerpt after Graphics Tools shows D3D12 validation working. Before device removal it reports an invalid B5G5R5A1_UNORM allocation info query with unordered access (message 599), an unsupported typed UAV in that format (342), and B4G4R4A4_UNORM render-target resource and clear-value errors (599 and 817). The excerpt also shows frames being presented, an earlier SetComputeRootSignature descriptor-heap ordering message, and CreateDescriptorHeap messages before the fault. Cloud revision `63bcca4` includes `bac1364` and `ea488a9`, upstream fixes for the allocation query and typed UAV cases. The user confirmed the Windows checkout was `66d9dc3` on the remote default branch `fix/tests-without-gpu`. Git ancestry confirms it lacks both fixes. Build from `origin/main` (`63bcca4` at verification) for the next Windows run.

- The user reports a later RTX 3080 run reached the player selection, intro, and completed first-run setup including Navigation Experience. Screenshots show about 30 FPS in setup. Transition toward the main menu ended in DXGI_ERROR_DEVICE_HUNG (0x887A0006, Windows TDR). The screenshot shows recent command-list entries including compute 4c0ac499ad613809, but does not establish the faulting command. Check a run with DRED on and debug, GPU-based validation, and per-list timing off. Keep the warmed cache.

- The user reported that saved setup settings let the next launch go straight to loading, where it crashed again. The menu-transition upload exceeded the 32 MiB transfer limit, so its terminal error is unverified. Applied the cool_fox packed-target fallback for formats 86 and 115 in the cloud checkout, using adapter format support and propagating the chosen format to resources, optimized clears, descriptors, graphics pipeline targets, and resolves. Packed/expanded raw copies are skipped where a conversion would be needed. Windows-target diagnostics and GPU tests type-check with blake3/pure on Linux. Runtime validation on the RTX 3080 is pending. The baseline already uses the 72-byte retail PresentX stride.

- After the sync/build/run command was provided, the user reported another failure loading the menu. The screenshot shows device removal with DXGI_ERROR_DEVICE_HUNG (0x887A0006), followed by a mesh pipeline rejection after removal. The screenshot starts inside the command dump, so the breadcrumb progress and faulting command are still unknown. Get the latest report from the title data folder's crashes.log.

- The latest crashes.log confirmed four device hangs at the same DRED-marked in-flight dispatch: compute `00167d58cc5a78d7`, groups 16×16×16, opcode 6. Three reports stopped at 8/11 commands and the most recent at 126/129. `4c0ac499ad613809` was in later listed work. No match for the stalled hash in the reviewed cool_fox source or docs. Run one control with only `VICTORY_SKIP_PIPELINES=00167d58cc5a78d7` and the same profile and cache. Use the resulting menu state or fresh breadcrumb to choose the next code change.

- The user confirmed the run reached the title/intro credits, with apparent progress around 1 FPS. Gameplay, title-bar timing, and whether the single-shader skip was active are unconfirmed. Record whether the credits finish and the prologue becomes controllable.

- The intro/credits run eventually ended in another DXGI_ERROR_DEVICE_HUNG (0x887A0006). Its screenshot shows the tail of a 26-list submission, including draw and barrier details, but omits the DRED breadcrumb summary and stopped command. Get the beginning of the newest crashes.log entry before deciding whether the fault moved. The screenshot does not confirm whether the shader skip was active.

## Fast Windows test loop

- Run focused tests first, for example `cargo test --locked -p victory-gpu --lib` for a GPU change. Cargo tests do not require the game files or the full pipeline prebuild. Run the full workspace suite before handing off a substantial change.
- For gameplay checks, rebuild with `cargo build --release --locked -p victory` in the same checkout and keep the same cache directory. Launch directly into the same short test route. VIctory makes missing shaders and pipelines on demand and saves them. After a cache miss or relevant code change, warm the route once and rerun it before timing.
- The shader namespace depends on translator sources, its build inputs (including Cargo.lock and rustc), shader-cache implementation, and the loop limit. The pipeline prebuild index also depends on the saved library and pipeline host/library code. D3D12 can reject a library from a different adapter or driver. Keep these checks intact and compare runs with the same driver and cache state.
- Use `translate --cache --pipelines` for full coverage or a deliberately fully prebuilt baseline. A compatible saved library and matching prebuild index let the command skip already completed entries.

## NVIDIA reference fork

- Use [cool_fox](https://github.com/codec-d/cool_fox) as an NVIDIA reference alongside upstream VIctory. Reviewed source at `f4b48ad`. It advertises GPL-3.0-or-later for its code and shares ancestor `ffe310e` with the Squeegeeta baseline. At review it had 414 commits unique to its side and Squeegeeta had 479. Inspect individual changes and their dependencies. Keep the baseline separate for comparison.
- If the invalid packed render-target formats persist on the updated Windows baseline, inspect its `resource::target_format` and associated pipeline, view, clear-value, and copy handling. It queries host format support and substitutes RGBA8 for unsupported B5G5R5A1 and B4G4R4A4 render/write targets. Copies between substituted targets and packed textures were a known limitation. Trace the original changes to fxceless (`578d459`, `4e17478`).
- For a Series S black screen with valid startup, inspect `1ad6e67` and its two-plane compositor dependencies. For shader issues or memory pressure after startup, inspect the individual changes in `8cc31ab`, `18bdf79`, and `ab75ac3`. The published RTX measurements are on a 5090, so measure the 3080 separately. The fork's `warm --used` is a reference for warming only previously drawn pipelines.

- Evidence review at `f4b48ad`: the bug journal reports 135 seconds after hitting the high-draw threshold in an opening-save run on RTX 5090 with 32 GiB system RAM. Median was 54.3 ms per frame (~18.4 FPS) across 120 title-bar intervals. Separate runs sampled 17.45–19.12 GiB whole-adapter peak use. The checkout contains no 3080 benchmark or evidence for 80% story completion. The inherited README performance table describes a 7900 XTX in Series X mode.
- Its Pareto launcher runs Series S with a separate cache and multiple rendering and streaming switches. Our launch used the default Series X profile. Compare profiles explicitly before attributing an improvement to code. The startup screenshot's compute hash `4c0ac499ad613809` has no match in the reviewed fork's Rust source or Markdown. Wait for DRED breadcrumbs or a repeatable command before choosing a shader change. Port a narrow descriptor-lifetime or residency change only if the logs show that bottleneck.

## Next steps

1. Apply the packed-target patch on the Windows baseline and rebuild diagnostics. Run `cargo test --locked -p victory-gpu --lib packed_color_targets_use_supported_host_formats` on the RTX 3080, then reproduce the saved-settings loading transition with DRED and the existing cache. Get a filtered excerpt if the crash returns. The Windows workspace suite result is pending.
2. With a warmed cache, record where the game boots or stops. If it reaches the world, measure frame times, GPU utilization, and VRAM in a repeatable scene. Keep the console output and `crashes.log` for failures.
3. Use the measured bottleneck to evaluate changes from `avatarmanz/VIctory-7900XTX`, `fxceless/victory-fork`, and `xcl-dev/xcl`. Test one change at a time with the same scene, settings, and cache state. XCL is GPL-2.0-only and VIctory is GPL-3.0-or-later. Verify licensing before importing code.
