# The vehicles zip (VehiclePack.ps1, car-tools\vehicle-update) with small made-up files and a data folder of its own.
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\VehiclePack.ps1')
$n = 0; function Check([string]$What, [bool]$Ok) { if (-not $Ok) { throw "FAIL: $What" }; $script:n++ }
function Put([string]$File, [string]$Text) { [void][IO.Directory]::CreateDirectory((Split-Path -Parent $File)); [IO.File]::WriteAllText($File, $Text) }
function Fails([scriptblock]$Do) { try { & $Do | Out-Null; '' } catch { "$_" } }
$t = Join-Path ([IO.Path]::GetTempPath()) "sq [v] $([guid]::NewGuid())"; $d = "$t\squeegeeta-data"; $l = "$d\launcher"; $k = "$d\versions\stable\files\launcher"
$make = Join-Path $PSScriptRoot '..\car-tools\vehicle-update\Make-VehicleUpdate.ps1'; $tab = [string][char]9
function Cars([string]$Dir, [string[]]$Rows, [string]$Mark) {
    Put "$Dir\own-cars.txt" ((@($Rows | ForEach-Object { $p = $_ -split ':'; ($p[0], $p[1], "Name $($p[1])", 'redirect a b c') -join $tab }) + (('*A', 'x+y', '', 'redirect a b c') -join $tab)) -join "`r`n")
    foreach ($f in 'own-names.txt', 'own-packs.bin', 'own-packs.txt', 'own-picture.bin', 'own.bin') { Put "$Dir\$f" "$Mark $f" }; Put "$Dir\own-seats.txt" ''
}
function State { (Get-ChildItem -LiteralPath $d -Recurse -File | Sort-Object FullName | ForEach-Object { $_.FullName + [IO.File]::ReadAllText($_.FullName) }) -join '|' }
try {
    Cars "$t\new" 'bike:old', 'bike:fresh', 'van:one' 'N'; Cars "$l\own-cars" 'bike:old', 'bike:twin' 'O'; Cars "$k\own-cars" 'bike:old' 'O'
    foreach ($s in $l, $k) { Put "$s\settings.json" '{"Traffic":"0.9","RealCars":"1","CarPicks":"bike=own.old,car=own.x"}' }; Put "$d\versions\stable\list.json" '{}'
    Put "$t\spec.json" '{"title":"T","question":"Use?","picks":[{"id":"bike","pick":"own.fresh","instead":"own.old"},{"id":"van","pick":"own.one","instead":""}],"retired":["bike=own.twin"],"readme":["a"]}'
    & $make -Spec "$t\spec.json" -Cars "$t\new" -To "$t\Pack One.zip" | Out-Null
    $was = State
    Put "$t\other.zip" 'nope'; Check 'not a zip' ((Fails { Open-SqVehiclePack "$t\other.zip" }) -match 'can''t be opened')
    Add-Type -AssemblyName System.IO.Compression.FileSystem; [IO.Compression.ZipFile]::CreateFromDirectory("$t\new", "$t\mod.zip"); Check 'another zip' ((Fails { Open-SqVehiclePack "$t\mod.zip" }) -match 'not a vehicles zip')
    [IO.Compression.ZipFile]::ExtractToDirectory("$t\Pack One.zip", "$t\out"); $x = "$t\out\Pack One"
    Put "$x\files\own.bin" 'broken'; [IO.Compression.ZipFile]::CreateFromDirectory("$t\out", "$t\bad.zip")
    $p = Open-SqVehiclePack "$t\bad.zip"; try { Check 'damaged' ((Fails { Install-SqVehiclePack $p $d }) -match 'damaged') } finally { Close-SqVehiclePack $p }
    Check 'all as it was' ((State) -eq $was)
    $p = Open-SqVehiclePack "$t\Pack One.zip"
    try {
        $hold = [IO.File]::Open("$k\own-cars\own.bin", 'Open', 'Read', 'None'); try { $e = Fails { Install-SqVehiclePack $p $d } } finally { $hold.Dispose() }
        if ($env:OS -eq 'Windows_NT') { Check 'a file in use: all as it was' ($e -and (State) -eq $was) }
        Check 'asks' (Test-SqVehicleAsk $p $d)
        Check 'put in' (Install-SqVehiclePack $p $d)
        foreach ($s in $l, $k) { Check 'both sets' ([IO.File]::ReadAllText("$s\own-cars\own.bin") -eq 'N own.bin' -and (Get-SqVehicleNames "$s\own-cars\own-cars.txt").Count -eq 3); Check 'the old one kept' (@(Get-ChildItem -LiteralPath $s -Directory -Filter 'own-cars-before-*').Count -eq 1) }
        Set-SqVehiclePicks $p $d
        foreach ($s in $l, $k) { $j = Get-Content -LiteralPath "$s\settings.json" -Raw | ConvertFrom-Json; Check 'picks' ($j.CarPicks -eq 'bike=own.fresh,car=own.x,van=own.one' -and $j.Traffic -eq '0.9') }
        Check 'nothing twice' (-not (Install-SqVehiclePack $p $d) -and -not (Test-SqVehicleAsk $p $d))
    } finally { Close-SqVehiclePack $p }
    Cars "$l\own-cars" 'bike:old', 'bike:fresh', 'van:one', 'car:later' 'L'; $was = State; $p = Open-SqVehiclePack "$t\Pack One.zip"
    try { Check 'an older zip takes nothing away' ((Fails { Install-SqVehiclePack $p $d }) -match 'no Name later' -and (State) -eq $was) } finally { Close-SqVehiclePack $p }
    # Install.cmd's way, on another launcher. (Not while this PC's own launcher or game is open: it waits for those.)
    Remove-Item -LiteralPath $x -Recurse -Force; [IO.Compression.ZipFile]::ExtractToDirectory("$t\Pack One.zip", "$t\out2"); $e2 = "$t\two\squeegeeta-data\launcher"
    Cars "$e2\own-cars" 'bike:old' 'O'; Put "$e2\settings.json" '{"RealCars":"1","CarPicks":"bike=own.old"}'
    $o = & powershell.exe -NoProfile -ExecutionPolicy Bypass -File "$t\out2\Pack One\files\Install.ps1" -Launcher "$t\two" -Quiet -Answer y
    if ("$o" -match 'launcher is open') { 'Install.cmd: waits for an open launcher, rest not checked now' } else { Check "Install.cmd: $o" ((Get-Content -LiteralPath "$e2\settings.json" -Raw) -match 'bike=own.fresh,van=own.one' -and [IO.File]::ReadAllText("$e2\own-cars\own.bin") -eq 'N own.bin') }
    "Vehicles zip: $n checks passed."
} finally { if (Test-Path -LiteralPath $t) { Remove-Item -LiteralPath $t -Recurse -Force } }
