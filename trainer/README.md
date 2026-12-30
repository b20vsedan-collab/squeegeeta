# Squeegeeta Trainer 0.3

Since 2026-12-23 the Trainer runs from this folder of the repository (the desktop shortcut SqueeGTA VI Trainer starts
`trainer\Trainer.ps1`), so it updates with the launcher. Its settings, saves, mods and downloaded packages live in
`squeegeeta-data\trainer` beside the repository (moved once from `%LOCALAPPDATA%\SqueegeetaTrainer`, which stays as a
link). Mod archives are unpacked without their scripts and programs (a mod's install.ps1 is never needed: the Trainer
copies the mod's files itself).

Close both launchers and the game. Run InstallShortcuts.cmd once to update the desktop trainer. Select Trainer mods > City for Vice Living, Persistent Cars, Dynamic Weather & Seasons and Simple Camera. All extras start off. Keep Trainer on. Turn off Trainer > World > Keep this weather. Play fetches missing packages. Install / update enabled checks GitHub for new releases. Downloads require a published SHA-256 digest. Check mod-error.txt in Trainer files for setup errors.

| Feature | Controls and notes |
|---|---|
| [Vice Living](https://github.com/pictoe/vice-living) | D-pad Up opens the phone. Check the last page. The private livingbin runner includes [VISE](https://github.com/letilav0/VISE) for the apps. Requires WebView2. |
| [Persistent Cars](https://github.com/affifuddin-hazam/persistent-cars) | F2 sets parking slots and keeps a car. Avoid assigning the same car to multiple garages. |
| [Dynamic Weather & Seasons](https://github.com/kGierek/dynamic-weather-seasons) | F12 or RB + Left. Avoid overlapping weather overrides. |
| [Simple Camera](https://github.com/crxhvrd/simplecameraVI) | F1 or LB + Right. Built from pinned eff001642 with a controller mapping change. Needs Git and Visual Studio C++ tools. |
| [Leonida Undead](https://github.com/ssyst3mfr/leonida-undead) | F4 opens the menu. Choose a map and Start for solo play. Uses a separate runner, bundled hook and one-time copy of trainer progress under undead. Turn it off to resume your trainer character and selected mods. |

The launcher keeps packages under packages and copies approved runtime files into the private trainer folders. Trainer only removes managed extras from the active mod list on next enabled Play. It retains their settings and downloads. Close the game before changing profiles. Version labels show installed releases, not confirmation of successful in-game loading.

Run InstallShortcuts.cmd to refresh the installed launcher. Open SqueeGTA VI Trainer from the desktop. Trainer > Setup and saves > Copy regular progress takes a verified snapshot of saves and storage. The prior trainer profile stays under backups. No automatic refresh after the initial copy.

The Trainer subpages expose 53 startup settings. Save stages changes. Enabled Play applies them after the runtime has been installed. ViceMenu reads the edited settings from ViceMenu.ini. The built-in Time mod reads its own store, and Squeegeeta reads startup.txt. The in-game actions page lists commands requiring a running session. A disabled Lua mod or older runtime may ignore its settings.

Close the game. Run Start.cmd on this PC. Use the Trainer tab, then Play in offline story mode. First enabled Play downloads the official ViceHook release from GitHub. The installer checks the manifest checksum, game version, ZIP size and SHA-256 and each binary before installation. Checksums come from the same release and do not independently authenticate the publisher. No binaries are included here.

The launcher reads the local Squeegeeta source on each start. Update the performance build through the normal launcher. This profile shares that build and shader cache. Its settings, logs, runtime copy and game data live in %LOCALAPPDATA%\SqueegeetaTrainer. Saves are seeded once. There is no sync back. Off disables mods on the next Play and keeps the trainer save. Use your regular launcher for normal progress. Avoid overlapping game sessions. The Shortcut button creates a separate trainer shortcut.

## Controls

Open with RB + D-pad Right or F4. D-pad moves and changes options. A selects, B returns and Y favorites a spawn. On PlayStation use R1, Cross, Circle and Triangle. Use ViceMenu for god mode, weapons, vehicles, peds, world and time. Lua mods > Squeegeeta opens the extra tools. Continuous custom effects start off. Actions such as spawning take effect once. Turning off the menu does not undo spawned objects or mission changes.

Save road locations while parked on open ground. Stop before jumping. Undo holds one position per session. Avoid jumps during missions and cutscenes. The timer uses real elapsed time from rolling off a stop. Pausing affects results. Recording writes ten-minute segments and saves last-drive.csv on toggle off or Lua unload in mods\scripts\Squeegeeta. Turn recording off before exit. Speed is sampled at up to 10 Hz. These are route data, not frame-time measurements.

## Integration notes

- https://github.com/0x000NULL/vicehook provides ViceMenu, controller input and the Lua API. The project uses the release bundle interface in docs/LAUNCHERS.md.
- Reviewed https://github.com/ACDevkit/Kerosene, https://github.com/trustxix/gta6-mod-worldsmith and https://github.com/Keel62155/VIctoryTrainer as alternatives. Only one menu owns the controller. No third-party code or game assets are packaged.
- Run Test.ps1 in a fresh Windows PowerShell process for a disposable launcher and archive test. test_lua.py uses this PC's OBS LuaJIT with mock natives. Neither launches the game.
