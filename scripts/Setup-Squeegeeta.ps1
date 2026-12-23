<#
Squeegeeta setup for a new PC (2026-12-23). Gets everything Squeegeeta needs and opens the launcher:

  1. Git (to get and update Squeegeeta), through winget, else Git for Windows' signed installer
  2. Squeegeeta itself, into a folder of your choice (default: your user folder\Squeegeeta)
  3. Rust and Microsoft's C++ build tools (to build larp.exe), each only when missing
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
    [string]$Folder = (Join-Path $env:USERPROFILE 'Squeegeeta'),
    [string]$Branch = 'rtx3080-baseline',
    [string]$Repo = 'https://github.com/b20vsedan-collab/squeegeeta.git',
    # Only the check, no installing (what Check my PC shows, in this window).
    [switch]$CheckOnly
)
# (Not 'Stop': git writes its progress to stderr, which Windows PowerShell 5.1 can turn into a terminating error. Each
# step checks its own result instead.)
$ErrorActionPreference = 'Continue'
function Say([string]$t, [string]$c = 'Gray') { Write-Host $t -ForegroundColor $c }
function Ask([string]$q) { (Read-Host "$q [Y/n]").Trim() -notmatch '^(n|no)$' }
function Refresh-Path {
    $env:Path = (@([Environment]::GetEnvironmentVariable('Path', 'Machine'), [Environment]::GetEnvironmentVariable('Path', 'User'),
        (Join-Path $env:USERPROFILE '.cargo\bin')) | Where-Object { $_ }) -join ';'
}

Say ''
Say 'Squeegeeta setup' 'Cyan'
Say "Folder: $Folder"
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
    if (Test-Path -LiteralPath (Join-Path $Folder '.git')) {
        Say 'Squeegeeta is there already: getting the latest...' 'Cyan'
        & git -C $Folder fetch --quiet origin $Branch
        & git -C $Folder checkout --quiet $Branch
        & git -C $Folder merge --ff-only --quiet "origin/$Branch"
    } elseif ((Test-Path -LiteralPath $Folder) -and (Get-ChildItem -LiteralPath $Folder -Force | Select-Object -First 1)) {
        Say "$Folder exists and is not a Squeegeeta folder. Run again with -Folder pointing at an empty or new folder." 'Red'; Read-Host 'Press Enter to close'; exit 1
    } else {
        Say 'Downloading Squeegeeta...' 'Cyan'
        & git clone --branch $Branch $Repo $Folder
        if ($LASTEXITCODE -ne 0) { Say 'The download failed (offline?). Run this again.' 'Red'; Read-Host 'Press Enter to close'; exit 1 }
    }
}
$module = Join-Path $Folder 'scripts\SetupCheck.ps1'
if (-not (Test-Path -LiteralPath $module)) { Say "No Squeegeeta in $Folder." 'Red'; Read-Host 'Press Enter to close'; exit 1 }
. $module

# ---- 3. Build tools, 4. game and runtime
$settingsFile = Join-Path $env:LOCALAPPDATA 'squeegeeta\settings.json'
$settings = $null
if (Test-Path -LiteralPath $settingsFile) { try { $settings = Get-Content -LiteralPath $settingsFile -Raw | ConvertFrom-Json } catch { } }
$hw = Get-SqHardware
$checks = Get-SqChecks $Folder $settings $hw
if (-not $CheckOnly) {
    foreach ($action in 'rust', 'buildtools') {
        $item = $checks | Where-Object { $_.Action -eq $action -and $_.Status -eq 'fail' } | Select-Object -First 1
        if (-not $item) { continue }
        try { [void](Invoke-SqFix $action $Folder $settings ${function:Say}) } catch { Say "$($item.Name): $($_.Exception.Message)" 'Red' }
    }
    if ($checks | Where-Object { $_.Action -eq 'gamepath' -and $_.Status -eq 'fail' }) {
        Say 'Pick your game_scarlett_master.exe (your own copy of the game)...' 'Cyan'
        [void](Invoke-SqFix 'gamepath' $Folder $settings ${function:Say})
    }
    if ($checks | Where-Object { $_.Action -eq 'runtime-import' }) {
        Say ''
        Say 'larp''s runtime folder is missing. Its public download was taken down on 2026-12-15.' 'Yellow'
        Say 'On a PC that plays Squeegeeta: launcher > Check my PC > Export runtime makes squeegeeta-runtime.zip.' 'Yellow'
        if (Ask 'Do you have squeegeeta-runtime.zip here to pick now?') { [void](Invoke-SqFix 'runtime-import' $Folder $settings ${function:Say}) }
    }
    if (-not (Test-Path -LiteralPath (Join-Path ([Environment]::GetFolderPath('Desktop')) 'Squeegeeta.lnk'))) {
        [void](Invoke-SqFix 'shortcut' $Folder $settings ${function:Say})
    }
    $checks = Get-SqChecks $Folder $settings $hw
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
$blocking = @($checks | Where-Object { $_.Status -eq 'fail' })
Say ''
if ($blocking.Count) { Say "$($blocking.Count) thing(s) above still need fixing (FIX). The launcher's Check my PC shows them again." 'Yellow' }
else { Say 'Ready. The first Play builds larp.exe (10-30 minutes), then the game starts.' 'Green' }
if ($CheckOnly) { Read-Host 'Press Enter to close'; exit 0 }
Say 'Opening the launcher. In it, Tune for my PC sets the picture for this hardware.' 'Cyan'
Start-Process -FilePath (Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe') `
    -ArgumentList '-NoProfile', '-ExecutionPolicy', 'Bypass', '-WindowStyle', 'Hidden', '-File', "`"$(Join-Path $Folder 'scripts\Squeegeeta.ps1')`""
