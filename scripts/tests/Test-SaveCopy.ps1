# The save button's functions on made-up folders (12-30). Starts nothing, touches no real save.
$ErrorActionPreference = 'Stop'
. (Join-Path (Split-Path -Parent $PSScriptRoot) 'SaveCopy.ps1')
$top = Join-Path $env:TEMP ('sqsave-' + [guid]::NewGuid()); $n = 0; $keep = $env:LOCALAPPDATA
function Get-Process { }   # (a game that runs has nothing to do with these folders)
function Check($Ok, $What) { if (-not $Ok) { throw $What }; $script:n++ }
function New-Save([string]$Data, [string]$Mark, [int]$Version = 3) {
    $v = "$Data\7952987A\saves\0009000000000001\scid\slot~0011\v$Version"; [void][IO.Directory]::CreateDirectory($v); [void][IO.Directory]::CreateDirectory("$Data\7952987A\storage\sub")
    foreach ($f in 'manifest', '0') { [IO.File]::WriteAllText("$v\$f", $Mark) }; [IO.File]::WriteAllText("$Data\7952987A\storage\sub\a", $Mark)
}
function Read-Mark([string]$Profile_) { (Get-ChildItem -LiteralPath $Profile_ -Recurse -File | Where-Object Name -in '0', 'manifest', 'a' | ForEach-Object { [IO.File]::ReadAllText($_.FullName) } | Sort-Object -Unique) -join ',' }
try {
    $env:LOCALAPPDATA = "$top\local"; $lh = "$top\sq\launcher"; $ours = "$top\sq\larp\data\7952987A"; [void][IO.Directory]::CreateDirectory($lh)
    New-Save "$top\local\vodka\data" 'vodka' 9; New-Save "$top\games\a\VODKA v1\data" 'zip'; [IO.File]::WriteAllText("$top\games\a\VODKA v1\vodka.exe", ''); [void][IO.Directory]::CreateDirectory("$top\games\b\data\7952987A\saves")
    $f = Find-SqSaves $ours $lh @("$top\games"); Check ($f.Count -eq 2) "found $($f.Count)"; Check (@($f.Name) -ccontains 'VODKA') 'name'
    # Onto nothing: no backup. Then another: ours is kept and offered, and nothing of ours is mixed in.
    Check ((Copy-SqSave "$top\local\vodka\data\7952987A" $ours $lh) -eq '') 'no backup'; Check ((Read-Mark $ours) -eq 'vodka') 'first'
    [IO.File]::WriteAllText("$ours\settings.ini", 'mine')
    $b = Copy-SqSave "$top\games\a\VODKA v1\data\7952987A" $ours $lh; Check ((Read-Mark $ours) -eq 'zip') 'second, not mixed'; Check ((Read-Mark $b) -eq 'vodka') 'backup'
    Check ([IO.File]::ReadAllText("$ours\settings.ini") -eq 'mine') 'settings stay'; Check ((Read-Mark "$top\local\vodka\data\7952987A") -eq 'vodka') 'source stays'
    $f = Find-SqSaves $ours $lh @("$top\games"); $back = @($f | Where-Object Name -like 'Your own*'); Check ($back.Count -eq 1) 'backup offered'
    Start-Sleep -Milliseconds 1100; [void](Copy-SqSave $back[0].Path $ours $lh); Check ((Read-Mark $ours) -eq 'vodka') 'back again'
    # Picked by hand: every folder that makes sense leads to the profile.
    foreach ($d in "$top\games\a\VODKA v1", "$top\games\a\VODKA v1\data", "$top\games\a\VODKA v1\data\7952987A", "$top\games\a\VODKA v1\data\7952987A\saves") { Check ((Resolve-SqSaveProfile $d) -eq "$top\games\a\VODKA v1\data\7952987A") $d }
    Check ($null -eq (Resolve-SqSaveProfile "$top\games\b")) 'empty'
    # No storage, or a file held open: a no, and everything as it was.
    Remove-Item -LiteralPath "$top\games\a\VODKA v1\data\7952987A\storage" -Recurse; $said = ''; try { Copy-SqSave "$top\games\a\VODKA v1\data\7952987A" $ours $lh } catch { $said = $_.Exception.Message }; Check ($said -like '*storage*') 'no storage'
    New-Save "$top\games\a\VODKA v1\data" 'zip'; $h = [IO.File]::Open("$ours\storage\sub\a", 'Open', 'Read', 'None'); $said = ''
    try { Copy-SqSave "$top\games\a\VODKA v1\data\7952987A" $ours $lh } catch { $said = $_.Exception.Message } finally { $h.Dispose() }
    Check ($said -like 'Your save is as it was*') "held open: $said"; Check ((Read-Mark $ours) -eq 'vodka') 'as it was'; Check (-not (Test-Path -Path "$ours\*.new")) 'nothing left'
} finally { $env:LOCALAPPDATA = $keep; Remove-Item -LiteralPath $top -Recurse -Force }
"$n checks passed"
