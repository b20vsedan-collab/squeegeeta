# The Update buttons' work (ModUpdates.ps1) offline: made-up releases, mods and folders. Nothing of the real ones is touched.
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\..\..\trainer\Profiles.ps1"; . "$PSScriptRoot\..\..\trainer\Mods.ps1"; . "$PSScriptRoot\..\StoryMods.ps1"
Add-Type -AssemblyName System.IO.Compression; Add-Type -AssemblyName System.IO.Compression.FileSystem
$n = 0; function Check([string]$What, [bool]$Ok) { if (-not $Ok) { throw "FAIL: $What" }; $script:n++ }
function Fails([scriptblock]$Do) { try { & $Do | Out-Null; '' } catch { "$_" } }
function Zip([string]$File, $Files) { [void][IO.Directory]::CreateDirectory((Split-Path -Parent $File)); if (Test-Path -LiteralPath $File) { Remove-Item -LiteralPath $File }; $z = [IO.Compression.ZipFile]::Open($File, 'Create'); try { foreach ($k in $Files.Keys) { $w = New-Object IO.StreamWriter ($z.CreateEntry($k).Open()); $w.Write($Files[$k]); $w.Dispose() } } finally { $z.Dispose() } }
function Sha([string]$Text) { $s = [Security.Cryptography.SHA256]::Create(); ([BitConverter]::ToString($s.ComputeHash([Text.Encoding]::UTF8.GetBytes($Text))) -replace '-') }
$t = Join-Path ([IO.Path]::GetTempPath()) "sq [u] $([guid]::NewGuid())"; $stage = "$t\mods-session"; $shared = @{ cancel = $false; message = '' }
$script:served = @{}
$script:vise = 0; function Install-SqPackage { $script:vise++ }   # (offline)
# What the pages would send: files by address. (The real Get-SqFile, when the ZIP is there already, does the rest.)
$real = ${function:Get-SqFile}
function Get-SqFile($Url, $To, $Size, $Sha, $What, $Shared) { if ($script:served[$Url] -and -not (Test-Path -LiteralPath $To)) { Copy-Item -LiteralPath $script:served[$Url] -Destination $To }; & $real $Url $To $Size $Sha $What $Shared }
function Release([string]$Id, [string]$Version, [string]$Name, $Files) {
    $f = "$t\pages\$Name"; Zip $f $Files; $u = $script:sqUpdates[$Id]; $url = "https://$(if ($u.Host) { $u.Host } else { 'github.com' })/$($u.Repo)/releases/download/v$Version/$Name"; $script:served[$url] = $f
    [pscustomobject]@{ tag_name = "v$Version"; body = "## New`n- **faster**"; assets = @([pscustomobject]@{ name = $Name; size = (Get-Item -LiteralPath $f).Length; digest = 'sha256:' + (Get-FileHash -LiteralPath $f).Hash.ToLower(); browser_download_url = $url }) }
}
try {
    [void][IO.Directory]::CreateDirectory($stage)
    # Every mod's entry: its own version reads, and its name for the ZIP fits the one the launcher has now.
    foreach ($k in $script:sqTried.Keys) { $e = $script:sqTried[$k]; Check "$k version" ("$(Get-SqModVersion $stage $k)" -match '^\d+\.\d+'); Check "$k file name" ($e.Url.Split('/')[-1] -match $script:sqUpdates[$k].Asset); Check "$k page" ($e.Url -match [regex]::Escape("$($script:sqUpdates[$k].Repo)/releases/download/")) }
    # A small Better GPS and Custom radio as the tried ones.
    $gps1 = Release 'BetterGps' '1.0' 'x3GPS-v1.0.zip' @{ 'x3GPS.dll' = 'gps one' }
    $base = 'GTA6-Custom-Radio/plugins/gta6-custom-radio'; $rad1 = Release 'CustomRadio' '1.0' 'GTA6-Custom-Radio.zip' @{ "$base.asi" = 'radio one'; "$base/radio.ini" = 'fresh'; "$base/host.js" = 'one' }
    foreach ($x in @('BetterGps', $gps1, @{ Dll = (Sha 'gps one') }), @('CustomRadio', $rad1, @{ Asi = (Sha 'radio one') })) {
        $a = $x[1].assets[0]; $e = @{ Url = $a.browser_download_url; Size = [long]$a.size; Sha = $a.digest.Substring(7).ToUpper() }; foreach ($h in $x[2].Keys) { $e[$h] = $x[2][$h] }; $script:sqTried[$x[0]] = $e
    }
    Use-SqUpdates $stage; Install-SqGps $stage $shared; Install-SqRadio $stage $shared
    $ini = "$(Get-SqRadioFolder $stage)\radio.ini"; [IO.File]::WriteAllText($ini, 'mine')
    Check 'installed' ((Test-SqGps $stage) -and (Test-SqRadio $stage) -and (Get-SqModVersion $stage 'BetterGps') -eq '1.0')
    $same = ConvertTo-SqNews 'BetterGps' $gps1; Check 'the same is not new' (-not (Test-SqNewer $stage $same))

    $gps = ConvertTo-SqNews 'BetterGps' (Release 'BetterGps' '1.10' 'x3GPS-v1.10.zip' @{ 'x3GPS.dll' = 'gps two' })
    Check 'newer, also past 1.9' ((Test-SqNewer $stage $gps) -and $gps.Notes -eq "New`n- faster")
    Install-SqModUpdate $stage 'BetterGps' $gps $shared
    Check 'updated' ((Test-SqGps $stage) -and [IO.File]::ReadAllText("$stage\gps\x3GPS.dll") -eq 'gps two' -and (Get-SqModVersion $stage 'BetterGps') -eq '1.10' -and -not (Test-SqNewer $stage $gps) -and -not (Test-Path -LiteralPath "$stage\mod-update"))
    $rad = ConvertTo-SqNews 'CustomRadio' (Release 'CustomRadio' '1.1' 'GTA6-Custom-Radio.zip' @{ "$base.asi" = 'radio two'; "$base/radio.ini" = 'fresh 2'; "$base/host.js" = 'two' })
    Install-SqModUpdate $stage 'CustomRadio' $rad $shared; Check 'VISE along with what runs on it' ($script:vise -eq 1)
    Check 'both, the player''s settings kept' ((Test-SqRadio $stage) -and (Test-SqGps $stage) -and [IO.File]::ReadAllText($ini) -eq 'mine' -and [IO.File]::ReadAllText("$(Split-Path $ini)\host.js") -eq 'two')
    # Another start of the launcher reads them again.
    foreach ($k in 'BetterGps', 'CustomRadio') { Set-Variable -Scope Script -Name $script:sqUpdates[$k].Var -Value $script:sqTried[$k] }; Check 'without the note: not it' (-not (Test-SqGps $stage)); Use-SqUpdates $stage; Check 'noted for next time' ((Test-SqGps $stage) -and (Test-SqRadio $stage))

    $odd = ConvertTo-SqNews 'BetterGps' (Release 'BetterGps' '2.0' 'x3GPS-v2.0.zip' @{ 'bin/other.dll' = 'x' })
    Check 'laid out differently: nothing changes' ((Fails { Install-SqModUpdate $stage 'BetterGps' $odd $shared }) -match 'laid out differently' -and (Test-SqGps $stage) -and (Get-SqModVersion $stage 'BetterGps') -eq '1.10')
    $bad = ConvertTo-SqNews 'BetterGps' (Release 'BetterGps' '2.1' 'x3GPS-v2.1.zip' @{ 'x3GPS.dll' = 'x' }); $bad.Sha = 'A' * 64
    Check 'wrong checksum: nothing changes' ((Fails { Install-SqModUpdate $stage 'BetterGps' $bad $shared }) -match 'damaged' -and (Test-SqGps $stage))
    $r = Release 'BetterGps' '2.2' 'x3GPS-v2.2.zip' @{ 'x3GPS.dll' = 'x' }; $r.assets[0].browser_download_url = 'https://example.org/x3GPS-v2.2.zip'; Check 'another page' ((Fails { ConvertTo-SqNews 'BetterGps' $r }) -match 'not on its own page')
    $r = Release 'BetterGps' '2.2' 'x3GPS-v2.2.zip' @{ 'x3GPS.dll' = 'x' }; $r.assets[0].digest = $null; Check 'no checksum' ((Fails { ConvertTo-SqNews 'BetterGps' $r }) -match 'no checksum')
    # An install that stops half way (here: its place is taken) goes back to the version before.
    $gps3 = ConvertTo-SqNews 'BetterGps' (Release 'BetterGps' '3.0' 'x3GPS-v3.0.zip' @{ 'x3GPS.dll' = 'gps three' })
    $hold = [IO.File]::Open("$stage\gps\x3GPS.dll", 'Open', 'Read', 'Read'); try { $e = Fails { Install-SqModUpdate $stage 'BetterGps' $gps3 $shared } } finally { $hold.Dispose() }
    if ($env:OS -eq 'Windows_NT') { Check 'stopped half way' ($e -match 'You keep Better GPS 1.10' -and (Test-SqGps $stage) -and (Get-SqModVersion $stage 'BetterGps') -eq '1.10') }
    Check 'held back' ((Fails { Install-SqModUpdate $stage 'Wheelies' $null $shared }) -match 'StuntzMode')

    Install-SqModUpdate $stage 'BetterGps' $null $shared
    Check 'back to the tried one' ((Test-SqGps $stage) -and [IO.File]::ReadAllText("$stage\gps\x3GPS.dll") -eq 'gps one' -and (Get-SqModVersion $stage 'CustomRadio') -eq '1.1')
    # A launcher that has it as new itself: its own counts.
    $script:sqTried['CustomRadio'].Url = $script:sqTried['CustomRadio'].Url.Replace('/v1.0/', '/v1.2/'); Use-SqUpdates $stage; Check 'the launcher caught up' ((Get-SqModVersion $stage 'CustomRadio') -eq '1.2' -and -not $script:sqRadio.Updated)

    # Real Florida: whole, nothing left of the one before.
    $f1 = Release 'RealFlorida' '1.0' 'Real-Florida-Overhaul-Lite-v1.0.zip' @{ 'bin/mods/textures/real-x/a/one.dgtex' = '1'; 'bin/mods/textures/real-x/gone/old.dgtex' = '1'; 'bin/scripts/rf.luau' = '1' }
    $a = $f1.assets[0]; $script:sqTried['RealFlorida'] = @{ Url = $a.browser_download_url; Size = [long]$a.size; Sha = $a.digest.Substring(7).ToUpper(); Shared = '^none$' }; Use-SqUpdates $stage
    if ((New-Object IO.DriveInfo ([IO.Path]::GetPathRoot($stage))).AvailableFreeSpace -gt 4GB) {
        Install-SqFlorida $stage $shared; Set-SqFlorida $stage $true $false; Check 'Real Florida in the session' (Test-Path -LiteralPath "$stage\bin\mods\textures\real-x\gone\old.dgtex")
        $f2 = ConvertTo-SqNews 'RealFlorida' (Release 'RealFlorida' '1.1' 'Real-Florida-Overhaul-Lite-v1.1.zip' @{ 'bin/mods/textures/real-x/a/one.dgtex' = '2'; 'bin/scripts/rf.luau' = '2'; 'bin/mods/stream/s/a.zdr.needs' = '2'; 'bin/mods/stream/s/b.zmt' = '2' })
        Install-SqModUpdate $stage 'RealFlorida' $f2 $shared; Set-SqFlorida $stage $true $false
        Check 'Real Florida new' ((Test-SqFlorida $stage) -and [IO.File]::ReadAllText("$stage\bin\mods\textures\real-x\a\one.dgtex") -eq '2' -and -not (Test-Path -LiteralPath "$stage\bin\mods\textures\real-x\gone") -and -not (Test-Path -LiteralPath "$stage\florida-before"))
        Check 'its lists and materials' ((Test-Path -LiteralPath "$stage\bin\mods\stream\s\a.zdr.needs") -and (Test-Path -LiteralPath "$stage\bin\mods\stream\s\b.zmt"))
    }
    # Homestead: no checksum on its page (taken as it comes, then held to), and its three picture folders make way.
    $h1 = Release 'Homestead' '1.0' 'Homestead-1.0.zip' @{ 'homestead.dll' = 'h1'; 'Homestead/furnishings.tsv' = '1'; 'Homestead/pictures/a.png' = '1' }
    $a = $h1.assets[0]; $script:sqTried['Homestead'] = @{ Url = $a.browser_download_url; Size = [long]$a.size; Sha = $a.digest.Substring(7).ToUpper(); Dll = (Sha 'h1') }; Use-SqUpdates $stage; Install-SqHomestead $stage $shared
    $h = "$stage\bin\mods\Homestead"; [IO.File]::WriteAllText("$h\homes.txt", 'mine')
    $r = Release 'Homestead' '1.1' 'Homestead-1.1.zip' @{ 'homestead.dll' = 'h2'; 'Homestead/furnishings.tsv' = '2'; 'Homestead/pictures.pack' = '2' }; $r.assets[0].digest = $null
    $n2 = ConvertTo-SqNews 'Homestead' $r; Check 'Homestead: none given' ($n2.Sha -eq '')
    function Invoke-WebRequest($Url, [switch]$UseBasicParsing, $OutFile, $TimeoutSec) { Copy-Item -LiteralPath $script:served[$Url] -Destination $OutFile }
    Install-SqModUpdate $stage 'Homestead' $n2 $shared
    Check 'Homestead new' ((Test-SqHomestead $stage) -and (Get-SqModVersion $stage 'Homestead') -eq '1.1' -and -not (Test-Path -LiteralPath "$h\pictures") -and (Test-Path -LiteralPath "$stage\homestead\before\pictures\a.png") -and [IO.File]::ReadAllText("$h\homes.txt") -eq 'mine')
    Install-SqModUpdate $stage 'Homestead' $null $shared; Check 'Homestead back' ((Test-SqHomestead $stage) -and (Test-Path -LiteralPath "$h\pictures\a.png"))
    "Mod updates: $n checks passed."
} finally { if (Test-Path -LiteralPath $t) { Remove-Item -LiteralPath $t -Recurse -Force } }
