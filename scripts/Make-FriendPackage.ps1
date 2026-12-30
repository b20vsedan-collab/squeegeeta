<#
Makes a ZIP that sets this launcher up on a friend's PC (2026-12-30). Run it on the PC that plays:

  powershell -NoProfile -ExecutionPolicy Bypass -File scripts\Make-FriendPackage.ps1

In it: the setup (Setup-Squeegeeta.ps1, which gets the launcher itself from GitHub, so that it updates like any other), larp's
runtime (its public download is gone), the converted cars and bikes of the Cars tab, the mods that are downloaded by hand, and
the friend's PC's name with its first settings. Not in it: saves, settings, logs, the game's files or anything of its folder.
Nothing on this PC is changed. For new cars later: make it again, the friend runs Install.cmd of the new one. ASCII only.
#>
param(
    [string]$Name = 'friend-5080', [string]$Gpu = '5080', [string]$Cpu = 'r7-7800x3d',
    [string]$To = '', [string]$Cars = '', [string]$Runtime = ''
)
$ErrorActionPreference = 'Stop'
$here = Split-Path -Parent $PSScriptRoot
. (Join-Path $PSScriptRoot 'SetupCheck.ps1')
if ($Gpu -notin $SqGpus.Key -or $Cpu -notin $SqCpus.Key) { throw 'Card or processor not in SetupCheck.ps1.' }
$key = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders'
$down = (Get-ItemProperty -LiteralPath $key -ErrorAction SilentlyContinue).'{374DE290-123F-4565-9164-39C4925E467B}'
$down = $(if ($down) { [Environment]::ExpandEnvironmentVariables($down) } else { "$env:USERPROFILE\Downloads" })
if (-not $To) { $To = Join-Path $down 'SqueeGTA-Launcher.zip' }
if (-not $Runtime) { $Runtime = Get-SqRuntimeRoot $here }
if (-not $Cars) { $Cars = Join-Path (Get-SqDataRoot $here) 'launcher\own-cars' }
if (-not (Get-ChildItem -LiteralPath $Runtime -Recurse -Directory -Filter 'shader-replace' -ErrorAction SilentlyContinue | Select-Object -First 1)) { throw "No larp runtime in $Runtime" }
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem
$first = [ordered]@{ GpuPick = $Gpu; CpuPick = $Cpu }
if ((Get-SqGpuValues $Gpu 1080).Quality4 -eq 'dlaa') { $first.SlantedTextures = '1' }   # (a card with room to spare)
$tmp = "$To.tmp"; if (Test-Path -LiteralPath $tmp) { Remove-Item -LiteralPath $tmp -Force }
$zip = [IO.Compression.ZipFile]::Open($tmp, 'Create'); $top = 'SqueeGTA-Launcher'
function Add-File([string]$From, [string]$As) { [void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip, $From, "$top/$As", 'Fastest') }
function Add-Text([string]$Text, [string]$As) {
    $w = New-Object IO.StreamWriter ($zip.CreateEntry("$top/$As").Open()), (New-Object Text.UTF8Encoding $false)
    try { $w.Write(($Text -replace "`r?`n", "`r`n")) } finally { $w.Dispose() }
}
try {
    Add-Text "@echo off`npowershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File `"%~dp0Setup-Squeegeeta.ps1`"`npause`n" 'Install.cmd'
    Add-File (Join-Path $PSScriptRoot 'Setup-Squeegeeta.ps1') 'Setup-Squeegeeta.ps1'
    Add-Text (([ordered]@{ name = $Name; first = $first }) | ConvertTo-Json) 'files/pc.json'
    $logo = Join-Path $down 'gta-vi-logo.ico'   # (the desktop shortcut's picture)
    if (Test-Path -LiteralPath $logo) { Add-File $logo 'files/gta-vi-logo.ico' } else { Write-Warning "No gta-vi-logo.ico in ${down}: the shortcut gets the Trainer's picture." }
    $root = (Resolve-Path -LiteralPath $Runtime).Path.TrimEnd('\')
    foreach ($f in Get-ChildItem -LiteralPath $root -Recurse -File) { Add-File $f.FullName ('files/runtime/' + $f.FullName.Substring($root.Length + 1).Replace('\', '/')) }
    # (Only the files the launcher knows: nothing else that may lie there.)
    foreach ($n in 'own-cars.txt', 'own-names.txt', 'own-packs.bin', 'own-packs.txt', 'own-picture.bin', 'own-seats.txt', 'own.bin') {
        $f = Join-Path $Cars $n; if (Test-Path -LiteralPath $f) { Add-File $f "files/own-cars/$n" } else { Write-Warning "No $n in $Cars" }
    }
    foreach ($n in 'VISF-v0.1.33-wip.zip', 'SpotifyAppMod-v1-3-0-with-VISE-0-9-8.zip', 'realistic-bike-cam-knee-down*.zip') {
        $f = Get-ChildItem -LiteralPath $down -Filter $n -File | Sort-Object LastWriteTime -Descending | Select-Object -First 1
        if ($f) { Add-File $f.FullName "files/downloads/$($f.Name)" } else { Write-Warning "$n is not in $down`: that mod's button will ask the friend for it." }
    }
    Add-Text @'
SqueeGTA VI launcher

YOU NEED
- your own copy of GTA VI, the Xbox Series version with game_scarlett_master.exe (it is not in here, and is never changed)
- Windows 10 or 11, 64-bit, an RTX card, and about 30 GB free (Microsoft's build tools 6 GB, the launcher's build and
  shader cache, and up to 6 GB for the mods)
- Resizable BAR on in the BIOS. Without it the game is much slower.

INSTALL
1. Extract the zip to where the launcher can stay, for example D:\SqueeGTA-Launcher. Not into the game's folder or OneDrive.
   Everything of the launcher lives in that folder: engine, saves, settings, mods.
2. Add that folder to your antivirus exceptions, and the folder of your game too (modded cars need a loader there).
3. If you have my CBR600RR, CR-X or ZX-6R zip installed, run its 2-Uninstall.cmd. They are in this launcher, on the Cars tab.
4. Double-click Install.cmd. It installs Git, Rust and Microsoft's C++ build tools if they are missing (Windows asks for
   permission), gets the launcher, asks for your game_scarlett_master.exe, checks your PC and opens the launcher.
5. In the launcher press Check my PC and fix what it lists.
6. Press Play. The first time it builds the engine, 10 to 30 minutes. After that the game starts right away.
   From then on use the SqueeGTA VI icon on the desktop. The Desktop shortcut button at the bottom makes it again.

SETTINGS
The launcher picks settings for your card, processor and screen by itself. Change anything you like: it is saved on your PC, and
updates leave it alone. Play tab > Hardware profile brings the picked ones back.

UPDATES
It updates itself every time you open it. If something is wrong, close it and open it again after I pushed a fix.
New cars come as a new zip: extract it over this folder and run Install.cmd again. Your saves and settings stay.

OUTSIDE THIS FOLDER
Git, Rust and Microsoft's build tools (ordinary Windows programs), two desktop shortcuts, three mod zips in Downloads, and the
"mods" folder in your game's folder while modded cars are in.

YOUR SAVE
Copy save from VODKA or LARP, at the bottom, brings your story save over. Your old launcher keeps its own.

MODS
Turn them on in the Mods and Cars tabs, then press Install / update. They are off to begin with. The cars download 3.6 GB once
and add a "mods" folder beside the game's files. The game's own files are never changed. Uninstall all mods takes it away.

ANTIVIRUS
The two exceptions above are all it needs, for scans and for behaviour protection. Check my PC > Antivirus exceptions shows them.
If a problem stays: pick the session on the launcher's Logs tab, save it, and send me the zip from your desktop.
'@ 'README.txt'
} finally { $zip.Dispose() }
if (Test-Path -LiteralPath $To) { Remove-Item -LiteralPath $To -Force }
Move-Item -LiteralPath $tmp -Destination $To
$read = [IO.Compression.ZipFile]::OpenRead($To)
try { $read.Entries | Group-Object { ($_.FullName -split '/')[1..2] -join '/' } | ForEach-Object { '{0,8:N1} MB  {1} ({2} files)' -f (($_.Group | Measure-Object Length -Sum).Sum / 1MB), $_.Name, $_.Count } } finally { $read.Dispose() }
"Ready: $To ($([Math]::Round((Get-Item -LiteralPath $To).Length / 1MB)) MB)"
