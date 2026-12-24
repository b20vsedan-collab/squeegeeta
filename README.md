# Squeegeeta

A GPL-3.0-or-later compatibility layer that runs an Xbox Series
title on Windows, tuned for one game: the Xbox Series master build of GTA VI (`game_scarlett_master.exe`, BLAKE3
`b99f876b...`). You need your own copy of the game; nothing from it is downloaded. Tuned and tested on a GeForce RTX
3080 12 GB, a Ryzen 7 5800X3D and 64 GB of memory, with Resizable BAR on.

RTX 3080 w/ Ryzen 5800X3D (No Frame Gen) Results:
29+ FPS in Downtown
35+ FPS outside of Downtown

## Start

- **A new PC:** [docs/setup-new-pc.md](docs/setup-new-pc.md). One script installs what is missing (Git, Rust,
  Microsoft's C++ build tools), gets this repository and opens the launcher.
- **The launcher:** `scripts\Squeegeeta.ps1` (the desktop shortcut opens it). Play builds `squeegta.exe` when needed and
  starts the game. **Check my PC** lists what this PC still needs, and **Hardware
  profile** on the Play tab picks settings for your card and processor (by itself the first time).

## Folders

Everything sits in one folder, so one antivirus exception (plus the game's folder) covers it:

```
Squeegeeta\
  squeegeeta\          this repository (launcher scripts, source, target\ with squeegta.exe)
  squeegeeta-data\
    launcher\          settings.json, logs, saved runs, the optimized build's counts
    larp\              saves and the game's settings (data\), shader cache (cache\), runtime\
```

squeegta loads the game into its own memory and patches it, which behaviour-based antivirus (such as Bitdefender's
Advanced Threat Defense) can mistake for malware; Check my PC says which exceptions to add.

## For whoever works on this

Notes on every change and measurement: [AGENTS.md](AGENTS.md) (larp's own rules in
[docs/larp-AGENTS.md](docs/larp-AGENTS.md)); other forks compared in [docs/fork-survey.md](docs/fork-survey.md).
Earlier engines: branches `squeegeeta-darner`, `squeegeeta-foxhound`, `squeegeeta-legacy`.
