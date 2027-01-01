<#
Makes the zip that brings this PC's converted cars and bikes (launcher\own-cars) to a friend who has the SqueeGTA launcher.
Model files are never in the repository, so an update of the launcher does not bring them. The zip always has the whole set.

  powershell -NoProfile -ExecutionPolicy Bypass -File Make-VehicleUpdate.ps1 -Spec spec.json -Cars <launcher\own-cars> -To "<Downloads>\...\X.zip"

spec.json: title, question (asked once, may be empty), picks [{ id, pick, instead }], retired (id=own.key of vehicles an
earlier set had and this one leaves out on purpose), readme (lines). Reads only. ASCII only.
#>
param([Parameter(Mandatory)][string]$Spec, [Parameter(Mandatory)][string]$To, [Parameter(Mandatory)][string]$Cars)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression; Add-Type -AssemblyName System.IO.Compression.FileSystem
$s = Get-Content -LiteralPath $Spec -Raw | ConvertFrom-Json; $top = [IO.Path]::GetFileNameWithoutExtension($To)
$files = @(foreach ($n in 'own-cars.txt', 'own-names.txt', 'own-packs.bin', 'own-packs.txt', 'own-picture.bin', 'own-seats.txt', 'own.bin') {
    [ordered]@{ name = $n; sha256 = (Get-FileHash -LiteralPath (Join-Path $Cars $n) -Algorithm SHA256).Hash }
})
# Every pick is a vehicle of the set.
$has = @{}; foreach ($l in [IO.File]::ReadLines((Join-Path $Cars 'own-cars.txt'))) { $p = $l.Split([char]9); $has["$($p[0])=own.$($p[1])"] = 1 }
foreach ($p in $s.picks) { if (-not $has["$($p.id)=$($p.pick)"]) { throw "$($p.id)=$($p.pick) is not in this set" } }
[void][IO.Directory]::CreateDirectory((Split-Path -Parent $To))
$tmp = "$To.tmp"; if (Test-Path -LiteralPath $tmp) { Remove-Item -LiteralPath $tmp -Force }
$zip = [IO.Compression.ZipFile]::Open($tmp, 'Create')
function Add-Text([string]$Text, [string]$As) { $w = New-Object IO.StreamWriter ($zip.CreateEntry("$top/$As").Open()), (New-Object Text.UTF8Encoding $false); try { $w.Write(($Text -replace "`r?`n", "`r`n")) } finally { $w.Dispose() } }
try {
    Add-Text "@echo off`npowershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File `"%~dp0files\Install.ps1`"`n" 'Install.cmd'
    Add-Text (($s.readme -join "`n") + "`n") 'README.txt'
    Add-Text ([IO.File]::ReadAllText((Join-Path $PSScriptRoot 'Install.ps1'))) 'files/Install.ps1'
    Add-Text ([IO.File]::ReadAllText((Join-Path $PSScriptRoot '..\..\VehiclePack.ps1'))) 'files/VehiclePack.ps1'
    Add-Text ([ordered]@{ kind = 'squeegeeta-vehicles'; format = 1; title = $s.title; question = $s.question; picks = @($s.picks); retired = @($s.retired | Where-Object { $_ }); files = $files } | ConvertTo-Json -Depth 5) 'files/pack.json'
    foreach ($f in $files) { [void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip, (Join-Path $Cars $f.name), "$top/files/$($f.name)", 'Optimal') }
} finally { $zip.Dispose() }
Move-Item -LiteralPath $tmp -Destination $To -Force
"{0}: {1:N0} MB" -f $To, ((Get-Item -LiteralPath $To).Length / 1MB)
