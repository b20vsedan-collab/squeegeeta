# Squeegeeta

A personal fork of [VIctory](https://github.com/Marvisak/VIctory), the compatibility layer that runs the Xbox
Series build of Grand Theft Auto VI natively on Windows from files you supply. It is tuned and tested on one PC:
GeForce RTX 3080 12 GB, Ryzen 5 5600X, 64 GB RAM, Windows 11.

**This repository contains no game files, code or assets.** You need your own copy of the game, kept outside
this folder. Not affiliated with or endorsed by the game's developer, publisher, Microsoft or NVIDIA.

## Where it stands (2026-12-02)

| | |
|---|---|
| Boot, first-run screens, menus | work, about 30 fps |
| Intro cutscene and prison prologue | drawn and controllable, **2 to 4 fps** at 2560x1440 (Series X profile) |
| Goal | a steady 30 fps |

Other public forks are much faster on similar PCs (16 to 30 fps, see [docs/fork-survey.md](docs/fork-survey.md)).
The next step is to measure them on this PC with `scripts\Test-Fork.ps1` and decide whether to move this fork
onto the fastest one.

## Requirements

Windows 10/11 x64, a CPU with AVX2, a Direct3D 12 GPU with shader model 6.6 and mesh shaders,
[Rust](https://rustup.rs) (the pinned toolchain in `rust-toolchain.toml` installs itself), and Visual Studio
Build Tools with *Desktop development with C++*.

## Run it

From PowerShell in the checkout:

```powershell
cargo build --release --locked -p victory
$env:VICTORY_GAME_DIR = 'D:\GTA6'; .\Play-VIctory.cmd
```

`Play-VIctory.cmd` holds the settings this fork is played with (each line says why). Shaders are translated
the first time a pipeline needs them and kept in the cache (`%LOCALAPPDATA%\VIctory\cache-pareto`), so the
first run of a new build stutters while it fills.

## Test a build and send the logs

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\Test-Fork.ps1 -Fork squeegeeta
```

It builds, starts the game, and when you close it writes one ZIP to the Desktop with the run's logs, a row per
frame (`frames.csv`), GPU and CPU samples, crash reports and your one-line note. `-Fork foxhound` or
`-Fork mandy` run those forks at pinned, reviewed commits with the same settings, for comparison.
`scripts\Capture-Performance.ps1` is the older capture script.

## Repository

| Where | What |
|---|---|
| `crates/`, `apps/victory` | the layer (see [docs/architecture.md](docs/architecture.md)) |
| `Play-VIctory.cmd`, `Play-VIctory-4GB.cmd` | launchers with this fork's settings |
| `scripts/` | test and capture scripts |
| `AGENTS.md` | working notes: what was tried on this PC and what happened |
| [docs/fork-survey.md](docs/fork-survey.md) | the other public forks, compared |
| [docs/asset-policy.md](docs/asset-policy.md) | what may never be committed (rule #1) |
| `docs/inherited/` | notes that came with merged forks, measured on other people's PCs |

Every `VICTORY_...` switch is described in a comment where the code reads it.

## Credits

This is a tree of other people's work. The history is kept, and commits taken from elsewhere name their source.

- [VIctory](https://github.com/Marvisak/VIctory) by Marvisak and its contributors: the loader, runtime services,
  Direct3D 12 back end and shader recompiler.
- [fxceless/victory-fork](https://github.com/fxceless/victory-fork), [DoubleGhosty/cool_fox](https://github.com/DoubleGhosty/cool_fox)
  and codec-d's cool_fox, [avatarmanz/VIctory-7900XTX](https://github.com/avatarmanz/VIctory-7900XTX),
  [DexNom/VIctory](https://github.com/DexNom/VIctory), [Belobug/VIctory-Belobug-AMD](https://github.com/Belobug/VIctory-Belobug-AMD),
  [myokex/victory-amd](https://github.com/myokex/victory-amd), [readmet3xt-lab/foxhound](https://github.com/readmet3xt-lab/foxhound),
  and the people whose pull requests they carry.

## License

GPL-3.0-or-later, as VIctory. See [LICENSE](LICENSE); the one file it does not cover is named in
[docs/asset-policy.md](docs/asset-policy.md).
