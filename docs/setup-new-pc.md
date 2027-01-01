# Playing Squeegeeta on a new PC

You need your own copy of the game (the Xbox Series build with `game_scarlett_master.exe`), a 64-bit Windows 10 or 11
PC with an AVX2 processor, 16 GB of memory or more, and a DirectX 12 graphics card (NVIDIA RTX recommended). Nothing
from the game is downloaded.

## A ZIP for a friend

`powershell -NoProfile -ExecutionPolicy Bypass -File scripts\Make-FriendPackage.ps1` on the PC that plays makes `SqueeGTA-Launcher.zip` in Downloads: the setup below
with larp's runtime, the converted vehicles, the mods that are downloaded by hand, and first settings for the friend's card and processor (`-Gpu`, `-Cpu`: keys in
`SetupCheck.ps1`; `-Name`: that PC's name for `scripts/pc-changes.json`). No game files, saves or settings of this PC. The friend extracts it, runs `Install.cmd`, and
everything stays in that folder; the launcher itself comes from GitHub, so it updates at every opening. Converted vehicles don't come with updates: make a new ZIP.

## 1. Run the setup

Open **PowerShell** (Start menu, type PowerShell) and paste these three lines:

```powershell
$f = "$env:TEMP\Setup-Squeegeeta.ps1"
Invoke-WebRequest -UseBasicParsing https://raw.githubusercontent.com/b20vsedan-collab/squeegeeta/rtx3080-baseline/scripts/Setup-Squeegeeta.ps1 -OutFile $f
powershell -NoProfile -ExecutionPolicy Bypass -File $f
```

It installs what is missing (Git, Rust, Microsoft's C++ build tools: Windows asks for permission for each installer),
downloads Squeegeeta into `%USERPROFILE%\Squeegeeta\squeegeeta`, allows local PowerShell scripts for your user account
(so the launcher starts without special flags), asks for your `game_scarlett_master.exe`, makes a desktop shortcut,
checks the PC and opens the launcher. Running it again is safe.

## Antivirus

larp loads the game into its own memory and patches it, which behaviour-based antivirus can mistake for malware. Add
two exceptions, and nothing else is needed:

- `%USERPROFILE%\Squeegeeta` (Squeegeeta, its saves, settings and shader cache all live in it)
- the folder that holds `game_scarlett_master.exe`

In Bitdefender: Protection > Antivirus > Settings > Manage exceptions > Add an exception, with both Antivirus and
Advanced Threat Defense turned on for it. Check my PC lists the two folders for your PC, and its **Antivirus
exceptions** button explains what may be flagged and copies both paths.

## 2. The larp runtime folder

larp's runtime (Microsoft's Agility SDK, NVIDIA's and AMD's upscaler DLLs, larp's replacement shaders) used to download
by itself. Its source was taken down on 2026-12-15, so copy it from a PC that has it:

- on that PC: launcher > **Check my PC** > **Export runtime** (makes `NOT-LOGS-runtime-for-another-PC.zip` on the desktop);
- on the new PC: launcher > **Check my PC** > **Import runtime**, and pick that ZIP (the setup also offers it).

## 3. Check my PC and the hardware profile

- **Check my PC** lists what the PC has and what it still needs, each with what to do; **Fix selected** fixes what it
  can (installs, the NVIDIA shader heap setting, the game folder, the shortcut).
- **Resizable BAR** matters most: without it frames are much slower. It is a BIOS setting (enable Above 4G Decoding and
  Re-Size BAR, CSM off) and a BIOS update can switch it off again.
- **Hardware profile** (Play tab, under Sound) picks starting settings for your card and processor. The launcher does it
  by itself the first time; after that, choose the parts from the lists or press **Detect my hardware**. The RTX 3080
  12 GB, the Ryzen 7 5800X3D and the Ryzen 5 5600X were measured, everything else is an estimate from them. It counts on
  Check my PC being done, Resizable BAR above all. Cards slower than an RTX 3080, and AMD or Intel cards, are not
  recommended.

## 4. Play

The first **Play** builds larp.exe (10 to 30 minutes), then the game starts. Later Plays update and rebuild in
seconds to minutes. When the game ends, the launcher can zip the logs to send.
