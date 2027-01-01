<#
Settings of one PC stay out of the others' way (12-30). Runs the launcher's own functions on a scratch folder, starts nothing.
Fails when a value in $defaults changed or a key went or came under a new name: a wish for one PC belongs in scripts/pc-changes.json.
A really new setting (off, or as the launcher was without it) is added to settings-defaults.json with it.
#>
$ErrorActionPreference = 'Stop'
$scripts = Split-Path -Parent $PSScriptRoot; $here = Split-Path -Parent $scripts
. (Join-Path $scripts 'SetupCheck.ps1')
function Get-SqScreenHeight { 1440 }
function Get-SqScreenWidth { 2560 }
$ast = [Management.Automation.Language.Parser]::ParseFile((Join-Path $scripts 'Squeegeeta.ps1'), [ref]$null, [ref]$null)
$text = $ast.Extent.Text
$a = $text.IndexOf('$defaults = [ordered]@{'); $b = $text.IndexOf('# ---- Playing ---'); if ($a -lt 0 -or $b -lt $a) { throw 'Settings part not found.' }
$home_ = Join-Path $env:TEMP ('sqpc-' + [guid]::NewGuid()); [void][IO.Directory]::CreateDirectory($home_); $modsHome = $home_; $settingsFile = Join-Path $home_ 'settings.json'
$part = [scriptblock]::Create($text.Substring($a, $b - $a)); $n = 0
function Check($Got, $Want, $What) { if ([string]$Got -ne [string]$Want) { throw "${What}: '$Got', not '$Want'" }; $script:n++ }
try {
    . $part
    $snap = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'settings-defaults.json') -Raw | ConvertFrom-Json
    foreach ($p in $snap.PSObject.Properties) { if (-not $defaults.Contains($p.Name)) { throw "Setting $($p.Name) is gone or renamed: every PC would lose its choice." }; Check $defaults[$p.Name] $p.Value "Default of $($p.Name) changed for every PC" }
    foreach ($k in $defaults.Keys) { if ($null -eq $snap.PSObject.Properties[$k]) { throw "New setting ${k}: add it to settings-defaults.json (and see that its default changes nothing)." } }
    # The main PC: as before.
    $s = Read-Settings; Check $pcName 'main' 'Name'; foreach ($k in $defaults.Keys) { if ($k -ne 'PcChanges' -and $s.PcChanges -eq '') { Check $s[$k] $defaults[$k] $k } }
    # The friend's: first settings from the package, then its card and processor.
    '{"name":"friend-5080","first":{"GpuPick":"5080","CpuPick":"r7-7800x3d","SlantedTextures":"1"}}' | Set-Content -LiteralPath (Join-Path $home_ 'pc.json')
    . $part; $s = Read-Settings
    foreach ($x in @('GpuPick', '5080'), @('CpuPick', 'r7-7800x3d'), @('SlantedTextures', '1'), @('Resolution', '1440p'), @('Quality4', 'ultraquality'), @('StreamBudget2', '8000'), @('Crowd', '1'), @('Traffic', '1'), @('GameDetail2', ''), @('RealCars', '0')) { Check $s[$x[0]] $x[1] $x[0] }
    # What the friend chose stays, also over a change for the main PC. One for the friend's PC comes once, and can be undone.
    $s.Quality4 = 'balanced'; $s.Crowd = '0.5'; $s.SlantedTextures = '0'; Save-Settings $s
    $real = $here; $here = $home_; [void][IO.Directory]::CreateDirectory("$home_\scripts")
    '{"changes":[{"id":"a","pc":"main","set":{"Crowd":"0.7"}},{"id":"b","pc":"friend-5080","set":{"Traffic":"0.6"}}]}' | Set-Content -LiteralPath "$home_\scripts\pc-changes.json"
    $s = Read-Settings; Check $s.Quality4 'balanced' 'Saved'; Check $s.Crowd '0.5' 'Change for main'; Check $s.SlantedTextures '0' 'Saved over first'; Check $s.Traffic '0.6' 'Change for the friend'; Check (@($s.PcChanges -split ',' | Where-Object { $_ -in 'a', 'b' }) -join ',') 'b' 'Applied'
    $s.Traffic = '0.9'; Save-Settings $s; Check (Read-Settings).Traffic '0.9' 'Only once'
    # The game's own settings: once, only there, the rest of the file as it was; a later choice stays.
    $fn = $text.IndexOf('function Set-KeyLines('); $fe = $text.IndexOf("`n}", $fn) + 2; . ([scriptblock]::Create($text.Substring($fn, $fe - $fn)))
    '{"changes":[{"id":"a","pc":"main","set":{"Crowd":"0.7"}},{"id":"g","pc":"friend-5080","set":{},"game":{"picture":{"hdr_peak_nits":"default"}}},{"id":"h","pc":"main","set":{},"game":{"picture":{"gamma":"9"}}}]}' | Set-Content -LiteralPath "$home_\scripts\pc-changes.json"
    $gi = "$home_\game.ini"; "[picture]`r`nhdr = on`r`nhdr_peak_nits = 2000 ; note`r`ngamma = 5`r`n[untested]`r`ndesired_fps = 60" | Set-Content -LiteralPath $gi -Encoding UTF8
    Set-PcGameSettings $s $gi; Check ((Get-Content -LiteralPath $gi) -join '|') '[picture]|hdr = on|hdr_peak_nits = default ; note|gamma = 5|[untested]|desired_fps = 60' 'Game setting'
    (Get-Content -LiteralPath $gi) -replace 'default', '1000' | Set-Content -LiteralPath $gi -Encoding UTF8; $s = Read-Settings; Set-PcGameSettings $s $gi; Check ((Get-Content -LiteralPath $gi)[2]) 'hdr_peak_nits = 1000 ; note' 'Game setting only once'
    # A key that comes new later: the friend's gets its own hardware's value, not the main PC's.
    $j = Get-Content -LiteralPath $settingsFile -Raw | ConvertFrom-Json; $j.PSObject.Properties.Remove('StreamBudget2'); $j | ConvertTo-Json | Set-Content -LiteralPath $settingsFile
    Check (Read-Settings).StreamBudget2 '8000' 'New key'
    Remove-Item -LiteralPath (Join-Path $home_ 'pc.json'); . $part; Check (Read-Settings).StreamBudget2 '6500' 'New key on the main PC'; Check (Read-Settings).Crowd '0.7' 'Change for main on main'
} finally { Remove-Item -LiteralPath $home_ -Recurse -Force }
"$n checks passed"
