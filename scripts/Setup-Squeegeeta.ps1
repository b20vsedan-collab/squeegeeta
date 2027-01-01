<#
Squeegeeta setup for a new PC (2026-12-23). Gets everything Squeegeeta needs and opens the launcher:

  1. Git (to get and update Squeegeeta), through winget, else Git for Windows' signed installer
  2. Squeegeeta itself into a folder of your choice (default: your user folder\Squeegeeta): the repository in its
     squeegeeta\ subfolder, saves, settings and caches beside it in squeegeeta-data\ (one antivirus exception)
  3. Rust and Microsoft's C++ build tools (to build squeegta.exe), each only when missing
  4. your game folder, the larp runtime (from a ZIP made on a PC that has it), a desktop shortcut
  5. a check of the PC (Resizable BAR, Windows, driver, memory, disk) and the launcher

Run it in PowerShell (no administrator needed; installers ask Windows for permission themselves):

  $f = "$env:TEMP\Setup-Squeegeeta.ps1"
  Invoke-WebRequest -UseBasicParsing https://raw.githubusercontent.com/b20vsedan-collab/squeegeeta/rtx3080-baseline/scripts/Setup-Squeegeeta.ps1 -OutFile $f
  powershell -NoProfile -ExecutionPolicy Bypass -File $f

Running it again is safe: what is there already is kept, and what is missing is added. No game files are downloaded:
the game must be your own copy. ASCII only; Windows PowerShell 5.1.
#>
[CmdletBinding()]
param(
    # The folder for everything: the repository goes in its squeegeeta\ subfolder, the data beside it.
    [string]$Folder = '',
    [string]$Branch = 'rtx3080-baseline',
    [string]$Repo = 'https://github.com/b20vsedan-collab/squeegeeta.git',
    # What a package from another PC brings along (scripts/Make-FriendPackage.ps1): the folder files\ beside this script.
    [string]$Package = '',
    # Only the check, no installing (what Check my PC shows, in this window).
    [switch]$CheckOnly
)
# (Not 'Stop': git writes its progress to stderr, which Windows PowerShell 5.1 can turn into a terminating error. Each
# step checks its own result instead.)
$ErrorActionPreference = 'Continue'
if (-not $Package -and $PSScriptRoot) { $Package = Join-Path $PSScriptRoot 'files' }   # (empty while the parameters are read)
# From a package everything stays in the folder it was extracted to: one antivirus exception, made before the install.
$packed = [bool]($Package -and (Test-Path -LiteralPath (Join-Path $Package 'pc.json')))
if (-not $Folder) { $Folder = $(if ($packed) { $PSScriptRoot } else { Join-Path $env:USERPROFILE 'Squeegeeta' }) }
function Say([string]$t, [string]$c = 'Gray') { Write-Host $t -ForegroundColor $c }
function Ask([string]$q) { (Read-Host "$q [Y/n]").Trim() -notmatch '^(n|no)$' }
function Refresh-Path {
    $env:Path = (@([Environment]::GetEnvironmentVariable('Path', 'Machine'), [Environment]::GetEnvironmentVariable('Path', 'User'),
        (Join-Path $env:USERPROFILE '.cargo\bin')) | Where-Object { $_ }) -join ';'
}

$RepoDir = Join-Path $Folder 'squeegeeta'
Say ''
Say 'Squeegeeta setup' 'Cyan'
Say "Folder: $Folder"
if ($packed) {
    if ($Folder -like "$env:TEMP*" -or $Folder -match '\\AppData\\Local\\Temp\\') { Say 'Extract the whole ZIP to a folder first, then run Install.cmd there.' 'Red'; Read-Host 'Press Enter to close'; exit 1 }
    $gameHere = $Folder; while ($gameHere) { if (Test-Path -LiteralPath (Join-Path $gameHere 'levels.rpf')) { Say 'This folder is inside the game''s own folder. Move it somewhere else first.' 'Red'; Read-Host 'Press Enter to close'; exit 1 }; $gameHere = Split-Path -Parent $gameHere }
}
Say ''
if (-not [Environment]::Is64BitOperatingSystem) { Say 'Squeegeeta needs 64-bit Windows.' 'Red'; Read-Host 'Press Enter to close'; exit 1 }
# (Windows PowerShell 5.1 can default to TLS 1.0, which GitHub refuses.)
[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
Refresh-Path

# ---- 1. Git
if (-not (Get-Command git -ErrorAction SilentlyContinue)) {
    if ($CheckOnly) { Say 'Git: not installed.' 'Yellow' }
    else {
        Say 'Installing Git...' 'Cyan'
        if (Get-Command winget -ErrorAction SilentlyContinue) {
            Start-Process winget -ArgumentList 'install', '--id', 'Git.Git', '-e', '--source', 'winget', '--silent', '--accept-package-agreements', '--accept-source-agreements' -Wait -NoNewWindow
        } else {
            $rel = Invoke-RestMethod -UseBasicParsing 'https://api.github.com/repos/git-for-windows/git/releases/latest'
            $asset = $rel.assets | Where-Object { $_.name -match '^Git-.*-64-bit\.exe$' } | Select-Object -First 1
            $exe = Join-Path $env:TEMP $asset.name
            Invoke-WebRequest -UseBasicParsing -Uri $asset.browser_download_url -OutFile $exe
            if ((Get-AuthenticodeSignature -FilePath $exe).Status -ne 'Valid') { Say 'The Git installer is not validly signed: stopped.' 'Red'; Read-Host 'Press Enter to close'; exit 1 }
            Start-Process -FilePath $exe -ArgumentList '/VERYSILENT', '/NORESTART' -Verb RunAs -Wait
        }
        Refresh-Path
        if (-not (Get-Command git -ErrorAction SilentlyContinue)) { Say 'Git did not install. Install it from https://git-scm.com and run this again.' 'Red'; Read-Host 'Press Enter to close'; exit 1 }
    }
}

# ---- 2. Squeegeeta
if (-not $CheckOnly) {
    if (Test-Path -LiteralPath (Join-Path $RepoDir '.git')) {
        Say 'Squeegeeta is there already: getting the latest...' 'Cyan'
        # (On a test, this folder stays on it: the launcher's Testing tab goes back to Stable, with Stable's settings.)
        $at = "$(& git -C $RepoDir rev-parse --abbrev-ref HEAD)"
        if (-not $PSBoundParameters.ContainsKey('Branch') -and $at -in 'beta', 'alpha') { $Branch = $at }
        & git -C $RepoDir fetch --quiet origin $Branch
        & git -C $RepoDir checkout --quiet $Branch
        & git -C $RepoDir merge --ff-only --quiet "origin/$Branch"
    } elseif ((Test-Path -LiteralPath $RepoDir) -and (Get-ChildItem -LiteralPath $RepoDir -Force | Select-Object -First 1)) {
        Say "$RepoDir exists and is not a Squeegeeta folder. Run again with -Folder pointing at an empty or new folder." 'Red'; Read-Host 'Press Enter to close'; exit 1
    } else {
        New-Item -ItemType Directory -Force $Folder | Out-Null
        Say 'Downloading Squeegeeta...' 'Cyan'
        & git clone --branch $Branch $Repo $RepoDir
        if ($LASTEXITCODE -ne 0) { Say 'The download failed (offline?). Run this again.' 'Red'; Read-Host 'Press Enter to close'; exit 1 }
    }
}
$module = Join-Path $RepoDir 'scripts\SetupCheck.ps1'
if (-not (Test-Path -LiteralPath $module)) { Say "No Squeegeeta in $RepoDir." 'Red'; Read-Host 'Press Enter to close'; exit 1 }
. $module

# ---- 3. Build tools, 4. game and runtime
# Saves and settings of an earlier layout (%LOCALAPPDATA%) moved beside the repository, as the launcher does.
if (-not $CheckOnly) { [void](Move-SqLegacyData $RepoDir ${function:Say}) }
# Local scripts allowed for this user (RemoteSigned), so the launcher starts without a policy bypass.
if (-not $CheckOnly -and -not (Set-SqScriptPolicy)) { Say 'A policy of this PC keeps PowerShell scripts blocked: the shortcut keeps the bypass flag.' 'Yellow' }
# The package's own part: the runtime, the converted vehicles, the mods that come only by hand, this PC's name and first
# settings. Run again with a newer package it brings what is newer; settings and saves are never touched.
if (-not $CheckOnly -and $packed) {
    $home_ = Join-Path (Get-SqDataRoot $RepoDir) 'launcher'; New-Item -ItemType Directory -Force $home_ | Out-Null
    if (Get-Process squeegta, larp, game_scarlett_master -ErrorAction SilentlyContinue) { Say 'Close the game first, then run this again.' 'Red'; Read-Host 'Press Enter to close'; exit 1 }
    try {
        $rt = Join-Path $Package 'runtime'; $to = Get-SqRuntimeRoot $RepoDir
        if ((Test-Path -LiteralPath $rt) -and -not (Test-Path -LiteralPath $to)) { Say 'Putting in the larp runtime...' 'Cyan'; New-Item -ItemType Directory -Force $to | Out-Null; Copy-Item -Path (Join-Path $rt '*') -Destination $to -Recurse -Force -ErrorAction Stop }
        $cars = Join-Path $Package 'own-cars'; $to = Join-Path $home_ 'own-cars'
        if (Test-Path -LiteralPath (Join-Path $cars 'own-cars.txt')) {
            $have = Join-Path $to 'own-cars.txt'
            if (-not (Test-Path -LiteralPath $have) -or (Get-FileHash -LiteralPath $have).Hash -ne (Get-FileHash -LiteralPath (Join-Path $cars 'own-cars.txt')).Hash) {
                Say 'Putting in the converted cars and bikes (Cars tab)...' 'Cyan'
                $new = "$to.new"; if (Test-Path -LiteralPath $new) { Remove-Item -LiteralPath $new -Recurse -Force }
                Copy-Item -LiteralPath $cars -Destination $new -Recurse -ErrorAction Stop
                if (Test-Path -LiteralPath $to) { Move-Item -LiteralPath $to -Destination "$to-before-$(Get-Date -Format yyyyMMdd-HHmmss)" -ErrorAction Stop }
                Move-Item -LiteralPath $new -Destination $to -ErrorAction Stop
            }
        }
        # (The launcher looks for these in Downloads, as if the player had fetched them.)
        $key = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders'
        $down = (Get-ItemProperty -LiteralPath $key -ErrorAction SilentlyContinue).'{374DE290-123F-4565-9164-39C4925E467B}'
        $down = $(if ($down) { [Environment]::ExpandEnvironmentVariables($down) } else { "$env:USERPROFILE\Downloads" })
        foreach ($z in Get-ChildItem -LiteralPath (Join-Path $Package 'downloads') -File -ErrorAction SilentlyContinue) {
            if (-not (Test-Path -LiteralPath (Join-Path $down $z.Name))) { Copy-Item -LiteralPath $z.FullName -Destination $down -ErrorAction Stop }
        }
        $logo = Join-Path $Package 'gta-vi-logo.ico'
        if (Test-Path -LiteralPath $logo) { Copy-Item -LiteralPath $logo -Destination $home_ -Force -ErrorAction Stop }
        if (-not (Test-Path -LiteralPath (Join-Path $home_ 'pc.json'))) { Copy-Item -LiteralPath (Join-Path $Package 'pc.json') -Destination $home_ -ErrorAction Stop }
    } catch { Say "The package could not be put in: $($_.Exception.Message)" 'Red'; Read-Host 'Press Enter to close'; exit 1 }
}
$settingsFile = Join-Path (Get-SqDataRoot $RepoDir) 'launcher\settings.json'
$settings = $null
if (Test-Path -LiteralPath $settingsFile) { try { $settings = Get-Content -LiteralPath $settingsFile -Raw | ConvertFrom-Json } catch { } }
$hw = Get-SqHardware
$checks = Get-SqChecks $RepoDir $settings $hw
if (-not $CheckOnly) {
    foreach ($action in 'rust', 'buildtools') {
        $item = $checks | Where-Object { $_.Action -eq $action -and $_.Status -eq 'fail' } | Select-Object -First 1
        if (-not $item) { continue }
        try { [void](Invoke-SqFix $action $RepoDir $settings ${function:Say}) } catch { Say "$($item.Name): $($_.Exception.Message)" 'Red' }
    }
    if ($checks | Where-Object { $_.Action -eq 'gamepath' -and $_.Status -eq 'fail' }) {
        Say 'Pick your game_scarlett_master.exe (your own copy of the game)...' 'Cyan'
        [void](Invoke-SqFix 'gamepath' $RepoDir $settings ${function:Say})
    }
    if ($checks | Where-Object { $_.Action -eq 'runtime-import' }) {
        Say ''
        Say 'larp''s runtime folder is missing. Its public download was taken down on 2026-12-15.' 'Yellow'
        Say 'On a PC that plays Squeegeeta: launcher > Check my PC > Export runtime makes NOT-LOGS-runtime-for-another-PC.zip.' 'Yellow'
        if (Ask 'Do you have that ZIP (older ones: squeegeeta-runtime.zip) here to pick now?') { [void](Invoke-SqFix 'runtime-import' $RepoDir $settings ${function:Say}) }
    }
    if (-not (Test-Path -LiteralPath (Join-Path ([Environment]::GetFolderPath('Desktop')) 'Squeegeeta.lnk'))) {
        [void](Invoke-SqFix 'shortcut' $RepoDir $settings ${function:Say})
    }
    $checks = Get-SqChecks $RepoDir $settings $hw
}

# ---- 5. The report
Say ''
Say 'Your PC' 'Cyan'
foreach ($c in $checks) {
    $color = switch ($c.Status) { 'ok' { 'Green' } 'warn' { 'Yellow' } 'fail' { 'Red' } default { 'Gray' } }
    $mark = switch ($c.Status) { 'ok' { 'OK  ' } 'warn' { 'WARN' } 'fail' { 'FIX ' } default { 'INFO' } }
    Say ("  {0}  {1}: {2}" -f $mark, $c.Name, $c.Detail) $color
    if ($c.Status -in 'warn', 'fail' -and $c.Fix) { Say ("        {0}" -f $c.Fix) 'DarkGray' }
}
Say ''
Say (Get-SqAntivirusHelp $RepoDir) 'Yellow'
$blocking = @($checks | Where-Object { $_.Status -eq 'fail' })
Say ''
if ($blocking.Count) { Say "$($blocking.Count) thing(s) above still need fixing (FIX). The launcher's Check my PC shows them again." 'Yellow' }
else { Say 'Ready. The first Play builds squeegta.exe (10-30 minutes), then the game starts.' 'Green' }
if ($CheckOnly) { Read-Host 'Press Enter to close'; exit 0 }
Say 'Opening the launcher. It picks settings for this hardware the first time (Play tab, Hardware profile).' 'Cyan'
# (No hidden window and no policy bypass where scripts are allowed: the pair is how malware starts PowerShell.)
$launchArgs = @('-NoProfile') + $(if (Test-SqScriptPolicy) { @() } else { @('-ExecutionPolicy', 'Bypass') }) + @('-File', "`"$(Join-Path $RepoDir 'scripts\Squeegeeta.ps1')`"")
Start-Process -FilePath (Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe') -ArgumentList $launchArgs -WindowStyle Minimized
