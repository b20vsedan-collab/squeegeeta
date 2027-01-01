<#
New cars and bikes for a SqueeGTA launcher on another PC (2027-01-01), made by Make-VehicleUpdate.ps1. Finds the launcher,
waits until it is closed, and puts the vehicles in with VehiclePack.ps1, as the launcher's own button does (Cars tab, Install
vehicles zip). No saves, no game files. ASCII only; Windows PowerShell 5.1.
#>
param([string]$Launcher = '', [string]$Answer = '', [switch]$Quiet)
$ErrorActionPreference = 'Stop'
function Say([string]$t, [string]$c = 'Gray') { Write-Host $t -ForegroundColor $c }
function Done([int]$Code) { if (-not $Quiet) { [void](Read-Host 'Press Enter to close') }; exit $Code }
function Get-LauncherProcess { @(Get-CimInstance Win32_Process -Filter "Name='powershell.exe' OR Name='pwsh.exe'" -ErrorAction SilentlyContinue | Where-Object { $_.CommandLine -match '(?i)[\\/](Squeegeeta|SqueeTrainer|Trainer)\.ps1' }) }
# The data folder that belongs to a launcher's Squeegeeta.ps1, or to a folder that holds squeegeeta-data.
function Get-DataOf([string]$At) {
    if (-not $At) { return }
    try {
        if ($At -match '(?i)\.ps1$') { $At = Split-Path -Parent (Split-Path -Parent (Split-Path -Parent $At)) }
        foreach ($d in $At, (Split-Path -Parent $At)) {
            if ($d -and (Test-Path -LiteralPath (Join-Path $d 'squeegeeta-data\launcher'))) { return (Get-Item -LiteralPath (Join-Path $d 'squeegeeta-data')).FullName }
        }
    } catch { }
}
function Find-Data {
    if ($Launcher) { return (Get-DataOf $Launcher) }
    $ps1 = '(?i)([a-z]:\\[^"]*?\\scripts\\Squeegeeta\.ps1)'
    foreach ($p in Get-LauncherProcess) { if ($p.CommandLine -match $ps1) { $d = Get-DataOf $Matches[1]; if ($d) { return $d } } }
    try {
        $shell = New-Object -ComObject WScript.Shell
        $links = foreach ($f in [Environment]::GetFolderPath('Desktop'), [Environment]::GetFolderPath('Programs'), (Join-Path $env:APPDATA 'Microsoft\Internet Explorer\Quick Launch\User Pinned\TaskBar')) {
            if ($f) { Get-ChildItem -LiteralPath $f -Filter '*quee*.lnk' -File -ErrorAction SilentlyContinue }
        }
        foreach ($l in $links) { $s = $shell.CreateShortcut($l.FullName); if ("$($s.TargetPath) $($s.Arguments)" -match $ps1) { $d = Get-DataOf $Matches[1]; if ($d) { return $d } } }
    } catch { }
    $near = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
    foreach ($f in @($PSScriptRoot, $near, (Join-Path $env:USERPROFILE 'Squeegeeta')) + @(Get-ChildItem -LiteralPath $near -Directory -Filter '*quee*' -ErrorAction SilentlyContinue | ForEach-Object { $_.FullName; Join-Path $_.FullName $_.Name })) {
        $d = Get-DataOf $f; if ($d) { return $d }
    }
    if ($Quiet) { return }
    Add-Type -AssemblyName System.Windows.Forms
    $pick = New-Object Windows.Forms.FolderBrowserDialog
    $pick.Description = 'Pick your SqueeGTA launcher''s folder: the one that has "squeegeeta" and "squeegeeta-data" in it.'
    if ($pick.ShowDialog() -eq 'OK') { return (Get-DataOf $pick.SelectedPath) }
}
$pack = $null
try {
    if (-not (Test-Path -LiteralPath (Join-Path $PSScriptRoot 'pack.json')) -or -not (Test-Path -LiteralPath (Join-Path $PSScriptRoot 'VehiclePack.ps1'))) { throw 'The files are missing. Right-click the zip, choose Extract All, then run this from the extracted folder.' }
    . (Join-Path $PSScriptRoot 'VehiclePack.ps1')
    $pack = Open-SqVehiclePack $PSScriptRoot
    Say ''; Say $pack.Info.title 'Cyan'; Say ''
    $data = Find-Data
    if (-not $data) { throw 'Your SqueeGTA launcher was not found. Nothing was changed.' }
    Say "Launcher: $(Split-Path -Parent $data)"
    while ((Get-Process squeegta, larp, game_scarlett_master -ErrorAction SilentlyContinue) -or (Get-LauncherProcess)) {
        if ($Quiet) { throw 'The game or the launcher is open.' }
        Say 'The game or the SqueeGTA launcher is still open. Close it.' 'Yellow'; [void](Read-Host 'Then press Enter')
    }
    if (Install-SqVehiclePack $pack $data { param($t) Say $t }) { Say 'The new vehicles are in.' 'Green' } else { Say 'The new vehicles were in already.' 'Green' }
    if (Test-SqVehicleAsk $pack $data) {
        Say ''; Say $pack.Info.question 'Cyan'
        if (-not $Answer) { $Answer = $(if ($Quiet) { 'n' } else { Read-Host 'Y for yes, N for no (Enter is yes)' }) }
        if ($Answer.Trim() -notmatch '^(n|no)$') { Set-SqVehiclePicks $pack $data; Say 'Done: they are picked.' 'Green' }
        else { Say 'Left as it was. Pick them on the launcher''s Cars tab any time.' }
    }
    Say ''; Say 'All done. Open the SqueeGTA launcher and press Play.' 'Green'; Say ''
    Done 0
} catch { Say ''; Say $_.Exception.Message 'Red'; Say ''; Done 1 }
