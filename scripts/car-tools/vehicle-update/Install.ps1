<#
New cars and bikes for a SqueeGTA launcher on another PC (2027-01-01), made by Make-VehicleUpdate.ps1. Finds the launcher,
checks the files of the zip, and puts them where the Cars tab reads them, in Stable's set as well while a test is on. The set
that was there is kept beside it. All of it or nothing. No saves, no game files. ASCII only; Windows PowerShell 5.1.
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
# The picks of the Cars tab with the pack's new ones: each only where the launcher has nothing, or the one it takes the place of.
function Set-Picks([string]$File, $Want) {
    if (-not (Test-Path -LiteralPath $File)) { return }
    $raw = [IO.File]::ReadAllText($File); $s = $raw | ConvertFrom-Json
    $have = [ordered]@{}; foreach ($p in "$($s.CarPicks)" -split ',') { if ($p -match '^(\w+)=(own\.\w+)$') { $have[$Matches[1]] = $Matches[2] } }
    foreach ($w in $Want) { if (-not $have.Contains($w.id) -or $have[$w.id] -eq $w.instead) { $have[$w.id] = $w.pick } }
    $text = @($have.Keys | ForEach-Object { "$_=$($have[$_])" }) -join ','
    $s | Add-Member -NotePropertyName CarPicks -NotePropertyValue $text -Force
    $tmp = "$File.new"; $s | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $tmp -Encoding UTF8
    [void](Get-Content -LiteralPath $tmp -Raw | ConvertFrom-Json)
    Move-Item -LiteralPath $tmp -Destination $File -Force
}
try {
    $from = $PSScriptRoot   # (files\ of the zip, with this script in it)
    if (-not (Test-Path -LiteralPath (Join-Path $from 'pack.json'))) { throw 'The files are missing. Right-click the zip, choose Extract All, then run this from the extracted folder.' }
    $pack = Get-Content -LiteralPath (Join-Path $from 'pack.json') -Raw | ConvertFrom-Json
    Say ''; Say $pack.title 'Cyan'; Say ''
    $data = Find-Data
    if (-not $data) { throw 'Your SqueeGTA launcher was not found. Nothing was changed.' }
    Say "Launcher: $(Split-Path -Parent $data)"
    while ((Get-Process squeegta, larp, game_scarlett_master -ErrorAction SilentlyContinue) -or (Get-LauncherProcess)) {
        if ($Quiet) { throw 'The game or the launcher is open.' }
        Say 'The game or the SqueeGTA launcher is still open. Close it.' 'Yellow'; [void](Read-Host 'Then press Enter')
    }
    Say 'Checking the files...'
    $size = 0L
    foreach ($f in $pack.files) {
        $at = Join-Path $from $f.name
        if (-not (Test-Path -LiteralPath $at) -or (Get-FileHash -LiteralPath $at -Algorithm SHA256).Hash -ne $f.sha256) { throw "$($f.name) is missing or damaged. Download the zip again and extract all of it. Nothing was changed." }
        $size += (Get-Item -LiteralPath $at).Length
    }
    $home_ = Join-Path $data 'launcher'; $keep = Join-Path $data 'versions\stable\files\launcher'
    $sets = @($home_); if (Test-Path -LiteralPath (Join-Path $data 'versions\stable\list.json')) { $sets += $keep }
    $todo = @($sets | Where-Object {
        $dir = Join-Path $_ 'own-cars'
        @($pack.files | Where-Object { $p = Join-Path $dir $_.name; -not (Test-Path -LiteralPath $p) -or (Get-FileHash -LiteralPath $p -Algorithm SHA256).Hash -ne $_.sha256 }).Count
    })
    $root = [IO.Path]::GetPathRoot($data); $free = (New-Object IO.DriveInfo $root).AvailableFreeSpace
    if ($todo -and $free -lt $size * $todo.Count + 1GB) { throw "Not enough room on ${root}: $([Math]::Ceiling(($size * $todo.Count + 1GB) / 1GB)) GB is needed. Nothing was changed." }
    # Copied first, then swapped: a failure puts back what was there.
    $undo = New-Object Collections.ArrayList
    try {
        foreach ($s in $todo) {
            Say $(if ($s -eq $home_) { 'Putting in the new vehicles...' } else { 'And into Stable, so they stay when you switch back...' })
            $to = Join-Path $s 'own-cars'; $new = "$to.new"
            if (Test-Path -LiteralPath $new) { Remove-Item -LiteralPath $new -Recurse -Force }
            [void][IO.Directory]::CreateDirectory($new)
            foreach ($f in $pack.files) { Copy-Item -LiteralPath (Join-Path $from $f.name) -Destination $new }
        }
        $stamp = Get-Date -Format yyyyMMdd-HHmmss
        foreach ($s in $todo) {
            $to = Join-Path $s 'own-cars'; $old = Join-Path $s "own-cars-before-$stamp"
            if (Test-Path -LiteralPath $to) { [IO.Directory]::Move($to, $old); [void]$undo.Insert(0, @($old, $to)) }
            [IO.Directory]::Move("$to.new", $to); [void]$undo.Insert(0, @($to, "$to.new"))
        }
    } catch {
        foreach ($u in $undo) { [IO.Directory]::Move($u[0], $u[1]) }
        foreach ($s in $todo) { $n = Join-Path $s 'own-cars.new'; if (Test-Path -LiteralPath $n) { Remove-Item -LiteralPath $n -Recurse -Force } }
        throw
    }
    if ($todo) { Say 'The new vehicles are in.' 'Green' } else { Say 'The new vehicles were in already.' 'Green' }
    if ($pack.question) {
        Say ''; Say $pack.question 'Cyan'
        if (-not $Answer) { $Answer = $(if ($Quiet) { 'n' } else { Read-Host 'Y for yes, N for no (Enter is yes)' }) }
        if ($Answer.Trim() -notmatch '^(n|no)$') {
            foreach ($s in $sets) { Set-Picks (Join-Path $s 'settings.json') $pack.picks }
            Say 'Done: they are picked.' 'Green'
        } else { Say 'Left as it was. Pick them on the launcher''s Cars tab any time.' }
    }
    Say ''; Say 'All done. Open the SqueeGTA launcher and press Play.' 'Green'; Say ''
    Done 0
} catch { Say ''; Say $_.Exception.Message 'Red'; Say ''; Done 1 }
