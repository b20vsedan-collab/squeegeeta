<#
A zip with new cars and bikes put into this launcher (2027-01-01): "Install vehicles zip" on the Cars tab, and the zip's own
Install.cmd, which carries a copy of this file. Only zips made by scripts/car-tools/vehicle-update are taken. Nothing in a zip
is run by the launcher: of it only the files named below are read, each checked against the zip's list. The whole set goes in
or nothing; what was there stays beside it. Tested by scripts/tests/Test-VehiclePack.ps1. ASCII only; PowerShell 5.1.
#>
$script:sqVehicleFiles = 'own-cars.txt', 'own-names.txt', 'own-packs.bin', 'own-packs.txt', 'own-picture.bin', 'own-seats.txt', 'own.bin'
# The pack, from a zip or from the folder one was extracted to. Close-SqVehiclePack after use.
function Open-SqVehiclePack([string]$Path) {
    $zip = $null; $at = @{}
    try {
        if (Test-Path -LiteralPath $Path -PathType Container) {
            foreach ($n in @($script:sqVehicleFiles) + 'pack.json') { $f = Join-Path $Path $n; if (Test-Path -LiteralPath $f) { $at[$n] = $f } }
        } else {
            Add-Type -AssemblyName System.IO.Compression; Add-Type -AssemblyName System.IO.Compression.FileSystem
            try { $zip = [IO.Compression.ZipFile]::OpenRead($Path) } catch { throw 'This zip can''t be opened. It may not have finished downloading.' }
            foreach ($e in $zip.Entries) { if ($e.FullName -match '^[^/\\]+[/\\]files[/\\]([a-z.-]+)$' -and $Matches[1] -in @($script:sqVehicleFiles) + 'pack.json') { $at[$Matches[1]] = $e } }
        }
        $pack = [pscustomobject]@{ Zip = $zip; At = $at; Info = $null; Hash = @{}; Size = 0L }
        if (-not $at['pack.json']) { throw 'This is not a vehicles zip for this launcher.' }
        $r = New-Object IO.StreamReader (Open-SqVehicleFile $pack 'pack.json'); try { $pack.Info = $r.ReadToEnd() | ConvertFrom-Json } finally { $r.Dispose() }
        if ($pack.Info.kind -ne 'squeegeeta-vehicles') { throw 'This is not a vehicles zip for this launcher.' }
        if ([int]$pack.Info.format -ne 1) { throw 'This zip needs a newer launcher. Close the launcher and open it again to update it, then try again.' }
        foreach ($n in $script:sqVehicleFiles) {
            $h = @($pack.Info.files | Where-Object { $_.name -eq $n })
            if (-not $at[$n] -or $h.Count -ne 1 -or $h[0].sha256 -notmatch '^[0-9A-F]{64}$') { throw 'Files are missing in this zip. Download it again.' }
            $pack.Hash[$n] = [string]$h[0].sha256; $pack.Size += $(if ($zip) { $at[$n].Length } else { (Get-Item -LiteralPath $at[$n]).Length })
        }
        return $pack
    } catch { if ($zip) { $zip.Dispose() }; throw }
}
function Open-SqVehicleFile($Pack, [string]$Name) { if ($Pack.Zip) { , $Pack.At[$Name].Open() } else { , [IO.File]::OpenRead($Pack.At[$Name]) } }
function Close-SqVehiclePack($Pack) { if ($Pack -and $Pack.Zip) { $Pack.Zip.Dispose() } }
function Get-SqVehicleNames([string]$List) {
    $has = @{}; if (Test-Path -LiteralPath $List) { foreach ($l in [IO.File]::ReadLines($List)) { $p = $l.Split([char]9); if ($p.Length -eq 4 -and $p[0] -notlike '`**') { $has["$($p[0])=own.$($p[1])"] = $p[2] } } }
    $has
}
# This launcher's set, and Stable's own while a test is on: it comes back at the switch (Versions.ps1).
function Get-SqVehicleSets([string]$Data) {
    Join-Path $Data 'launcher'
    if (Test-Path -LiteralPath (Join-Path $Data 'versions\stable\list.json')) { Join-Path $Data 'versions\stable\files\launcher' }
}
# True: put in. False: it was in already. Throws with a sentence for the player, everything as it was.
function Install-SqVehiclePack($Pack, [string]$Data, [scriptblock]$Say = { }, [scriptblock]$Tick = { }) {
    $ErrorActionPreference = 'Stop'
    $todo = @(foreach ($s in Get-SqVehicleSets $Data) {
        $same = $true
        foreach ($n in $script:sqVehicleFiles) {
            $f = Join-Path $s "own-cars\$n"
            if (-not (Test-Path -LiteralPath $f) -or (Get-FileHash -LiteralPath $f -Algorithm SHA256).Hash -ne $Pack.Hash[$n]) { $same = $false; break }
        }
        if (-not $same) { $s }
    })
    if (-not $todo) { return $false }
    $drive = [IO.Path]::GetPathRoot((Get-Item -LiteralPath $Data).FullName); $need = $Pack.Size * $todo.Count + 1GB
    if ((New-Object IO.DriveInfo $drive).AvailableFreeSpace -lt $need) { throw "Not enough room on ${drive}: $([Math]::Ceiling($need / 1GB)) GB is needed. Nothing was changed." }
    $first = Join-Path $todo[0] 'own-cars.new'; $undo = New-Object Collections.ArrayList
    try {
        foreach ($s in $todo) { $n = Join-Path $s 'own-cars.new'; if (Test-Path -LiteralPath $n) { Remove-Item -LiteralPath $n -Recurse -Force } }
        [void][IO.Directory]::CreateDirectory($first)
        $done = 0L; $shown = -1; $buf = New-Object byte[] (4MB)
        foreach ($n in $script:sqVehicleFiles) {
            $sha = [Security.Cryptography.SHA256CryptoServiceProvider]::new(); $in = Open-SqVehicleFile $Pack $n; $out = [IO.File]::Create((Join-Path $first $n))
            try {
                while (($k = $in.Read($buf, 0, $buf.Length)) -gt 0) {
                    $out.Write($buf, 0, $k); [void]$sha.TransformBlock($buf, 0, $k, $null, 0); $done += $k
                    $pct = [int](100 * $done / [Math]::Max(1, $Pack.Size)); if ($pct -ge $shown + 5) { $shown = $pct; & $Say "Putting in the new vehicles: $pct%" }; & $Tick
                }
                [void]$sha.TransformFinalBlock($buf, 0, 0)
            } finally { $in.Dispose(); $out.Dispose() }
            if (([BitConverter]::ToString($sha.Hash) -replace '-') -ne $Pack.Hash[$n]) { throw 'This zip is damaged. Download it again. Nothing was changed.' }
        }
        # A zip made before a vehicle that is here came out would take that one away. (`retired`: dropped on purpose.)
        $new = Get-SqVehicleNames (Join-Path $first 'own-cars.txt')
        foreach ($s in $todo) {
            $old = Get-SqVehicleNames (Join-Path $s 'own-cars\own-cars.txt')
            $gone = @($old.Keys | Where-Object { -not $new.ContainsKey($_) -and $_ -notin $Pack.Info.retired })
            if ($gone) { throw "This zip is older than what you have: it has no $($old[$gone[0]]). Nothing was changed." }
        }
        foreach ($s in $todo | Select-Object -Skip 1) { & $Say 'And into Stable, so they stay when you switch back...'; & $Tick; Copy-Item -LiteralPath $first -Destination (Join-Path $s 'own-cars.new') -Recurse }
        $stamp = Get-Date -Format yyyyMMdd-HHmmss
        foreach ($s in $todo) {
            $to = Join-Path $s 'own-cars'
            if (Test-Path -LiteralPath $to) { [IO.Directory]::Move($to, "$to-before-$stamp"); [void]$undo.Insert(0, @("$to-before-$stamp", $to)) }
            [IO.Directory]::Move("$to.new", $to); [void]$undo.Insert(0, @($to, "$to.new"))
        }
    } catch {
        foreach ($u in $undo) { [IO.Directory]::Move($u[0], $u[1]) }
        foreach ($s in $todo) { $n = Join-Path $s 'own-cars.new'; if (Test-Path -LiteralPath $n) { Remove-Item -LiteralPath $n -Recurse -Force } }
        throw
    }
    return $true
}
# Is there something to ask: a pick of the zip that this launcher does not have yet.
function Test-SqVehicleAsk($Pack, [string]$Data) {
    if (-not $Pack.Info.question) { return $false }
    $t = ''; try { $j = Get-Content -LiteralPath (Join-Path $Data 'launcher\settings.json') -Raw -ErrorAction Stop | ConvertFrom-Json; $t = "$($j.CarPicks)"; if ($j.RealCars -ne '1') { return $true } } catch { }
    @($Pack.Info.picks | Where-Object { "$($_.id)=$($_.pick)" -notin ($t -split ',') }).Count -gt 0
}
# The zip's picks for the Cars tab, each only where nothing is picked or the one it takes the place of; modded cars on with it.
function Set-SqVehiclePicks($Pack, [string]$Data) {
    foreach ($s in Get-SqVehicleSets $Data) {
        $file = Join-Path $s 'settings.json'; if (-not (Test-Path -LiteralPath $file)) { continue }
        $has = Get-SqVehicleNames (Join-Path $s 'own-cars\own-cars.txt')
        $j = Get-Content -LiteralPath $file -Raw | ConvertFrom-Json; $picks = [ordered]@{}
        foreach ($p in "$($j.CarPicks)" -split ',') { if ($p -match '^(\w+)=(own\.\w+)$') { $picks[$Matches[1]] = $Matches[2] } }
        foreach ($w in $Pack.Info.picks) { if ($has["$($w.id)=$($w.pick)"] -and (-not $picks.Contains($w.id) -or $picks[$w.id] -eq $w.instead)) { $picks[[string]$w.id] = [string]$w.pick } }
        $j | Add-Member -NotePropertyName CarPicks -NotePropertyValue (@($picks.Keys | ForEach-Object { "$_=$($picks[$_])" }) -join ',') -Force
        $j | Add-Member -NotePropertyName RealCars -NotePropertyValue '1' -Force
        $j | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath "$file.new" -Encoding UTF8
        [void](Get-Content -LiteralPath "$file.new" -Raw | ConvertFrom-Json); Move-Item -LiteralPath "$file.new" -Destination $file -Force
    }
}
