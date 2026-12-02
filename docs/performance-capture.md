# Performance capture

From the repository root on the Windows test PC, run `scripts\Capture-Performance.ps1 -GameDir 'D:\GTA6'` in PowerShell. It builds VIctory, launches the normal Series X preset, and uses the existing `VICTORY_CACHE_DIR` and `VICTORY_DATA_DIR` overrides or the Squeegeeta DoubleGhosty directories. The default buffer settings match the 640 MiB cap, 128 MiB large-buffer reserve, 1 MiB minimum, streaming snapshots, and tree hashing disabled. The manifest records the effective launcher settings. Close the game after the in-engine intro segment you want to compare. A crash also ends the capture. The script prints the path to one ZIP in `%TEMP%\squeegeeta-captures`.

Standard captures default to 2560×1440. Pass `-GameResolution 1920x1080` or `-GameResolution 2560x1440` to select the title output size for that run. The manifest records `VICTORY_OUTPUT`, and the width and height in `frames.csv` report the actual presented size.

| File | What it measures |
| --- | --- |
| `run.json` | Commit, build profile and executable hash, settings and cache paths, CPU and adapters, launch and exit times, and exit code |
| `frames.csv` | One row for each host Present call, with title frame, UTC milliseconds, monotonic interval, draw count, output size, call duration, and HRESULT |
| `windows.csv` | Exact frame range and elapsed time for each completed meter window, process VRAM and shared-memory usage and budgets, RAM and commit availability, process working set, and cumulative user and kernel CPU time |
| `victory.log` | Startup, warnings, crashes and the renderer's window summaries for submission prep, waits, copies, readback, texture uploads and residency, and skipped pipelines |
| `gpu.csv` | NVIDIA adapter utilization, memory use, clocks, temperature and power at one-second intervals when `nvidia-smi` is present |
| `crash-*.log` | Crash-report entries added during this launch, when present |

The first frame has an empty interval because there is no preceding Present. The CSV writers flush at each completed window. A final partial window can lack its summary or lose buffered samples if the process exits abruptly. Correlate GPU samples with frame UTC times after interpreting the `nvidia-smi` timestamps in the time zone in `run.json`. Treat GPU utilization as adapter-wide and the memory budget counters as process-specific. Inspect Present results, draw counts and timing together.

Use the same in-engine intro segment and warmed cache for both builds. Record visible events such as the first title card or the return to playable control so similar windows can be compared. Report median and p95 frame intervals, frame counts and workload. Group by `window` for renderer comparisons, and use the `performance capture window` marker in `victory.log` to associate the text counters with that row. Some renderer counters are emitted only when they have activity. Preparation, worker durations, GPU work and wait times can overlap. Rising totals from both worker and GPU counters do not establish that either one delayed Present.

For call stacks and the queue's critical path, add `-DetailAt <seconds>` to the same script. It builds the diagnostics profile, enables light DRED, takes a bounded ten-second CPU stack sample, then records a three-frame CPU and GPU timeline starting about two seconds later. It writes the stack report, timeline JSON and timeline summary into the same ZIP if those windows complete. Compare performance medians using release captures. The detailed run adds profiling overhead and uses a different build. The trace implementation follows the same per-frame approach reviewed in the [fxceless fork](https://github.com/fxceless/victory-fork/tree/e4245f3c).

For a repeatable bad draw or an isolated GPU timing question, the existing replay recorder captures GPU work and memory for replay. Its size and synchronization cost make it a separate local debugging tool. The performance ZIP contains textual diagnostics and CSVs and can include local file paths in logs. [Replay workflow](replay.md)

## NVIDIA reference comparison

> **Unavailable since 2026-12-02:** trustno1-coder/VIctory-NVIDIA is no longer on GitHub, so `-NvidiaReference` stops with a message. Compare against other forks with `scripts\Test-Fork.ps1 -Fork foxhound` or `-Fork mandy` (see [fork-survey.md](fork-survey.md)).

On the RTX 3080, run the capture script with `-NvidiaReference -GameResolution 2560x1440`. It builds VIctory-NVIDIA release `v2026.11.28.03` from the pinned source, fetches DLSS with the fork's own command if missing, and launches its public Series X profile at 1440p with DLSS Quality and frame generation disabled. The first launch may build shaders and show first-run setup. The fork keeps separate cache and game data under `%LOCALAPPDATA%\squeegeeta\nvidia-reference`.

Close the game after the same in-engine intro section used in prior 4K captures. The upstream fork reports rendered FPS, frame time, and draw counts in periodic host log lines. Compare those windows with Squeegeeta's host log lines, which use the same units. Check startup output, cache activity, and comparable draw loads before interpreting the difference. Treat the first reference run as qualification if pipeline creation is still active in the measured section.
