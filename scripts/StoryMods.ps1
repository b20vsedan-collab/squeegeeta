# Mods for the story-mode launcher (2026-12-25, user: "i want these 2 mods ... in story mode launcher with toggles"): the
# Mods tab, dot-sourced by Squeegeeta.ps1. Everything is off until switched on, and off is exactly the launcher as
# without mods: the mods live in their own copy of the engine's folder (squeegeeta-data\launcher\mods-session), and with
# both off Play starts the engine from where it was built, which loads none of it.
#
# Real cars (Politohh/gta6-real-vehicles-pack): the game's archives are never written. OpenSix Lite, the pack's own
# loader, answers the game's reads of levels.rpf and packs.rpf from game\mods\*.o6tail while the game runs. It is
# a program file from a third party, so one release is pinned here with its checksums. Loaded as a mod
# (mods\opensix_lite.dll), not as xinput1_4.dll: that name is VISE's, and as the proxy it called itself (the pack's
# issue 7). No licence is given, so nothing of it is in this repository: the player's PC fetches it from its own page.
#
# Twelve O'Clock (ywsav/twelve-oclock): wheelies, a VISE script (all rights reserved: fetched from its own page, never
# copied into this repository). VISE runs with enable_save_blob off, so it puts nothing in the story's saves; the script
# itself has no call that changes saves, money, wanted level or morality.
#
# GTA6 Custom Radio (kunaiss, GPL-3.0): the player's own music as a radio station: public YouTube and SoundCloud links, a
# folder of songs, Spotify. A VISE plugin, one release pinned. It took the place of c4k3ss's Spotify-only radio (user:
# "a better custom radio station option that just lets you use public links"). Its folder with the player's songs, links
# and settings is kept over an uninstall. Its Soloist program and installer are left out.
#
# Dashboard (Painel do Carro by Valenza.dev, MIT): a VISE script, in this repository (scripts\dashboard) with its words in
# English and keys nothing else has. VI Emotes (skicarver522, MIT): an emote wheel, a VISE script and plugin with 600 MB of
# animations by others, so it is fetched from its own release (pinned) and nothing of it is here.
#
# Homestead (seven, git.gtahub.st): homes and garages to buy and furnish. Its licence lets a player download it from its own
# page and forbids passing it on, so it is fetched from there and nothing of it is here. An engine mod (mods\homestead.dll)
# with its data folder; it keeps its records (homestead-*.tsv) in the saves folder, which is backed up before every session.
#
# truekeys (FiveNine, GPL-3.0): keyboard and mouse as the game's own actions, with key pictures in the prompts. Its own
# installer renames a file of the game's; here the engine maps it from the launcher's folder instead (LARP_TRUEKEYS,
# crates/larp-loader/src/windows.rs). Its pictures are read out of its release program, which is not run. Its key file is in
# scripts\truekeys.ini (GPL-3.0, as released), so the Controls tab can show and change the keys (TrueKeysTab.ps1).
#
# Extended shops (iMex6K's ExtendedShops, PolyForm Strict: free to play with, not to pass on or change): the people's hair,
# tattoos, nails and clothes in the game's shops, and playing as story characters. A VISE plugin, fetched from its own
# release (pinned; its Setup program is left out). What is bought with it is in the story's saves, and it needs VISE's save
# data for that, so enable_save_blob is on with it and only with it.
#
# Better GPS (Alexr03's x3GPS, MIT): shorter routes to the waypoint, arrows on the road, the minimap's zoom. An engine mod
# (mods\x3GPS.dll), pinned. Next to VISE it takes its turns from VISE's own ViceHook.dll, which is there only for it.
#
# Mods.ps1 (the Trainer's) does the GitHub releases: digest checked, scripts and programs never unpacked.

$script:sqCars = @{
    Version = 'v1.0.0-wip'
    Url = 'https://github.com/Politohh/gta6-real-vehicles-pack/releases/download/v1.0.0-wip'
    Parts = @(
        @{ Name = 'levels.o6tail.part1'; Size = 1790623080L; Sha = '852E4857CC4B3E60CC366B01DDA606D5C17666E8ED3079C587AF1BEF0970653A' },
        @{ Name = 'levels.o6tail.part2'; Size = 1790623080L; Sha = 'EDCF6A5B56037D62E33D402005CA5572BA1C914ED86ACA123B5851C8966619A8' }
    )
    Extras = @{ Name = 'pack-extras.zip'; Size = 128973936L; Sha = 'EDC24D148E3FE94E4DED4D342AB831C5E22DE7DC30016B6B9E344034C1A59424' }
    Loader = '7ED142F22DA804AE002C920D65F41547CD62F184FB153A77F12948701F5E8FB3'
    # What goes into game\mods, with its size.
    Files = [ordered]@{ 'levels.o6tail' = 3581246160L; 'packs.o6tail' = 131091424L; 'levels.o6meta' = 168L; 'packs.o6meta' = 168L; 'opensix-lite.txt' = 176560L; 'e60.engine' = 9008L }
    # Its list as downloaded: scripts\story-cars.txt counts lines in this one.
    List = '6FDB86F402C2D4ABB4E6EB7438D20C4F7782C7024B1D2C8A0C34589197DEB75A'
    # The end of levels.o6tail that has to stay its end (the archive's own trailer).
    Trailer = 119520
    # The same of packs.o6tail.
    PacksTrailer = 7312
    # The archives it was made for (Xbox Series 1.0.2.1).
    Game = @{ 'levels.rpf' = 76155065056L; 'packs.rpf' = 4798213264L }
}

$script:sqScripts = $PSScriptRoot
$script:sqRadio = @{
    Url = 'https://github.com/kunaiss/GTA-6-Custom-Radio-Station/releases/download/v2.0.4/GTA6-Custom-Radio.zip'
    Size = 1934366L; Sha = '6820D2230ACFD2649D3EE6687D415E18FB4AB9A56B3579170AAF3ED2AA0F1172'
    Asi = 'E54E7C130ECE9FA7D21E4E050F05D009131A9F4C3C150023DC95A1BCC82B9AAE'
}
$script:sqEmotes = @{
    Url = 'https://github.com/skicarver522/VI-Emotes/releases/download/v2.0.1/VI-Emotes-v2.0.1.zip'
    Size = 594091764L; Sha = '7812E1754D6A95B3B2E4D2173A0CD0E122DEA43DD109E8DB102C2D680005C652'
    Asi = '738B192578CED8EFC0F9926AD44B9C9A414E305B11A39F5825B60DFD535DE34E'
}
$script:sqHomestead = @{
    Url = 'https://git.gtahub.st/seven/homestead/releases/download/v0.4.0/Homestead-0.4.0.zip'
    Size = 92889524L; Sha = '0E594E0D3994F602B3F96B449F3374A27EB8366AA0C17A531710585A7F5B9F3A'
    Dll = '95D7EC3026A0ED2F8269CD111A2D1E612C7EC4A96BC8966E47A333ED2FF1DA0B'
}
$script:sqTrueKeys = @{
    Url = 'https://github.com/FiveNine/truekeys/releases/download/v0.6.2/truekeys-0.6.2-windows.zip'
    Size = 3623933L; Sha = '825A7727980AAEE9FAEB8F1825960881A99916BBBBA2D527D284FF4F1134C4FC'
    Dll = 'AB4BC6F80B43A7AE5D455F134F9271F3EE522858BE4AF313FFE02623A79FF879'
    # Where its program holds the key pictures: offset, length.
    Icons = 4942786, 577001
    IconsSha = '8FD8E6CAD027601CECC071FE74316EC555707FA398A717AE36FC4516F5391F88'
}
# Real logos (robin00795/gta6-real-car-logos, user 12-25: "just have it toggleable ... dont apply this mod to any car
# that is not using default car models"): the makers' names and badges on the game's own cars. The download holds only
# differences to the player's files; the engine (squeegta real-logos, crates/larp-logos) makes the models and the three
# sticker files from them, and the cars' loader shows them. Its own loader and installer are not used. No licence is
# given: fetched from its own page, nothing of it is here. The vehicles' names in menus stay the game's.
$script:sqLogos = @{
    Url = 'https://github.com/robin00795/gta6-real-car-logos/releases/download/v1.9/Vrais-Logos-Voitures-1.9.zip'
    Size = 328522826L; Sha = 'C7DB05D9AD3D111928397B310DE7B6101FFD0BBA53E35DA6434EEB014BAFCE2B'
    Pak = 'Vrais-Logos-Voitures-1.9/logos.pak'; PakSize = 327973254L
}
$script:sqShops = @{
    Url = 'https://github.com/iMex6K/ExtendedShops/releases/download/v1.3.2/ExtendedShops-1.3.2.zip'
    Size = 19544125L; Sha = 'AED6802DF1D093A3B9F1E59AD5809BD0085D0FAFED5C3ECCC8A5BF25CBFE71A2'
    Asi = '45DF1CBD889C1DEBBFC2E504C496C25F34510C30E3D7464EC2B38CE5E8DD0995'
    Fitter = '569592D58DE76403BB2D9DD3298AF323358665ED01D236A79A307B78D87B3B10'
}
$script:sqGps = @{
    Url = 'https://github.com/Alexr03/x3GPS/releases/download/v0.3.3/x3GPS-v0.3.3.zip'
    Size = 157205L; Sha = '61F3A4A352000DFFF1F002A14FE6DF6BED276A6003A0AE4440C8804492606C8F'
    Dll = '57EC4718E106BBD35FB405EA33F447DB3EEAF52DABB66AFFB2DDA21167D3403A'
}
# Knee Down (user 12-25: "i downloaded a mod called knee down ... can you add and put a toggler in"): one script, on the
# engine's own first-person view (F7). It comes only from its page, by hand, and gives no licence: nothing of it is here,
# the player's own download is taken from their Downloads folder.
$script:sqKnee = @{
    Page = 'https://libertycity.net/files/gta-6/250952-realistic-bike-cam-knee-down-v1-0.html'
    Zip = 'realistic-bike-cam-knee-down*.zip'; File = 'bike_camera.luau'; Entry = 'Knee Down v1.0/scripts/bike_camera.luau'
    Sha = 'FA162791A46B5AEE17E319716696349388749F3BD5C65B5BDA9E9DC692050ADB'
}
# Real Florida Overhaul Lite (user 12-25: "another cool toggleable add on in story mode"; ZBGC, MIT for its scripts, its
# edited game files are not ours to keep here). It holds all of the author's Real Brands but car badges and a radio; the
# badges are left out of this one too ("weve already done car badges"). Shared are what edits the vehicles' pictures: with
# Real logos on, whose own copies of those files the game then reads, those folders stay out.
$script:sqFlorida = @{
    Url = 'https://github.com/ZBGC/Real-Florida-Overhaul/releases/download/v2.9.6/Real-Florida-Overhaul-Lite-v2.9.6.zip'
    Size = 517601488L; Sha = 'FE4D8385503247D59BC05E403102A72B0D215D9785B975913C84A8DEB8AD3975'
    Shared = '^mods\\textures\\(real-brands\\vehicles|real-miami\\(plates|police|police-cars|transit|vehicles))$'
}
# The mods with a switch of their own (the cars are picked on the Cars tab): setting, name, whether it is installed.
$script:sqMods = [ordered]@{
    Wheelies = @{ Name = 'Wheelies'; Test = { param($Stage) Test-SqWheelies $Stage } }
    CustomRadio = @{ Name = 'Custom radio'; Test = { param($Stage) (Test-SqPackage $Stage 'VISE') -and (Test-SqRadio $Stage) } }
    Dashboard = @{ Name = 'Dashboard'; Test = { param($Stage) Test-SqPackage $Stage 'VISE' } }
    Emotes = @{ Name = 'Emotes'; Test = { param($Stage) (Test-SqPackage $Stage 'VISE') -and (Test-SqEmotes $Stage) } }
    Homestead = @{ Name = 'Homestead'; Test = { param($Stage) Test-SqHomestead $Stage } }
    ExtendedShops = @{ Name = 'Extended shops'; Test = { param($Stage) (Test-SqPackage $Stage 'VISE') -and (Test-SqShops $Stage) } }
    BetterGps = @{ Name = 'Better GPS'; Test = { param($Stage) Test-SqGps $Stage } }
    RealFlorida = @{ Name = 'Real Florida'; Test = { param($Stage) (Test-SqPackage $Stage 'VISE') -and (Test-SqFlorida $Stage) } }
    KneeDown = @{ Name = 'Knee Down'; Test = { param($Stage) (Test-SqPackage $Stage 'VISE') -and (Test-SqKnee $Stage) } }
    TrueKeys = @{ Name = 'Truekeys'; Test = { param($Stage) Test-SqTrueKeys $Stage } }
}
# These run on VISE, which is there while any of them is on.
$script:sqViseMods = 'Wheelies', 'CustomRadio', 'Dashboard', 'Emotes', 'ExtendedShops', 'KneeDown', 'RealFlorida'
function Get-SqModsOn($s) { @($script:sqMods.Keys | Where-Object { $s.$_ -eq '1' }) }
$script:sqCarsKept = 'opensix-lite.txt', 'e60.engine'

# The Cars tab's table: each car of the game that can be modded, its kinds, and its lines of the pack's list.
function Get-SqCarTable {
    foreach ($l in [IO.File]::ReadAllLines((Join-Path $here 'scripts\story-cars.txt'))) {
        if (-not $l -or $l[0] -eq '#') { continue }
        $p = $l.Split('|')
        [pscustomobject]@{ Kind = $p[0]; Name = $p[1]; Id = $p[2]; Real = $p[3]; Lines = [int[]]@($p[4].Split(' ') | Where-Object { $_ }) }
    }
}
# The chosen cars, from the setting's text "id=own.key". (12-25, user: "remove the "pack" options in the car menu for every
# car"; a pick of one from before counts for nothing.)
function Resolve-SqCrxChoice([string]$Stage, [string[]]$Picks) {
    if ($Picks -match '^blista2=own\.crx(sir|88|hybrid)$' -and
        (Get-SqOwnCars $Stage | Where-Object { $_.Key -eq 'crx91' } | Select-Object -First 1)) {
        return $Picks -replace '^blista2=own\.crx(sir|88|hybrid)$', 'blista2=own.crx91'
    }
    return $Picks
}
function Get-SqCarPicks([string]$Text) { @($Text -split ',' | Where-Object { $_ -match '^\w+=own\.\w+$' }) }
function Test-SqCarsOn($s) { $s.RealCars -eq '1' -and @(Get-SqCarPicks $s.CarPicks).Count -gt 0 }

function Test-SqLogosOn($s) { $s.RealLogos -eq '1' }

# The player's own models (made on this PC by scripts\car-tools, never part of the download): launcher\own-cars has
# own-cars.txt (id, key, name, line of the list, tab between; an archive's shared table is there for every mix of its
# models, as *archive and the mix's keys with + between) and own.bin, the data the lines point at.
function Get-SqOwnFolder([string]$Stage) { Join-Path (Split-Path -Parent $Stage) 'own-cars' }
# Internal build suffixes are not vehicle names. Keep the key/redirect and all on-disk pack hashes intact.
function Get-SqOwnCars([string]$Stage) {
    $dir = Get-SqOwnFolder $Stage
    if (-not (Test-Path -LiteralPath "$dir\own.bin") -or -not (Test-Path -LiteralPath "$dir\own-cars.txt")) { return }
    foreach ($l in [IO.File]::ReadAllLines("$dir\own-cars.txt")) {
        $p = $l.Split("`t")
        if ($p.Length -eq 4 -and $p[3] -match '^redirect \w+ \w+ \w+ ') { [pscustomobject]@{ Id = $p[0]; Key = $p[1]; Name = ($p[2] -replace '(?i)\s+(?:Forza\s+)?V\d+(?:\.\d+)*\s* } }
    }
}

# Puts own.bin where levels.o6tail's trailer was, and the trailer behind it again (own.bin ends with the same one).
# Done again only when it changed. What is there is noted in cars\own-tail.txt: own.bin's checksum, the tail's size and
# checksum; 'writing' while it is not whole. (With the real logos on: Set-SqFitTail instead.)
function Set-SqOwnTail([string]$GameDir, [string]$Stage) {
    $tail = "$GameDir\mods\levels.o6tail"; $note = "$Stage\cars\own-tail.txt"; $own = Join-Path (Get-SqOwnFolder $Stage) 'own.bin'; $pack = "$GameDir\mods\levels.pack"
    if (Test-Path -LiteralPath $pack) {
        [IO.File]::WriteAllText($note, 'writing')
        if (Test-Path -LiteralPath $tail) { Remove-Item -LiteralPath $tail -Force }
        [IO.File]::Move($pack, $tail)
    }
    Write-SqTail $GameDir 'levels' $script:sqCars.Trailer $own $note
}
function Write-SqTail([string]$GameDir, [string]$Name, [long]$Trailer, [string]$Own, [string]$Note) {
    $tail = "$GameDir\mods\$Name.o6tail"
    $sum = $(if (Test-Path -LiteralPath $own) { (Get-FileHash -LiteralPath $own -Algorithm SHA256).Hash } else { '-' })
    $was = $(if (Test-Path -LiteralPath $note) { ([IO.File]::ReadAllText($note)).Split(' ') } else { @('') })
    if ($was.Length -eq 3 -and $was[0] -eq $sum -and (Get-Item -LiteralPath $tail).Length -eq [long]$was[1]) { return }
    [IO.File]::WriteAllText($note, 'writing')
    $out = [IO.File]::Open($tail, 'Open', 'ReadWrite')
    try {
        $out.SetLength($script:sqCars.Files["$Name.o6tail"] - $Trailer); [void]$out.Seek(0, 'End')
        if (Test-Path -LiteralPath $own) {
            $in = [IO.File]::OpenRead($own); try { $in.CopyTo($out, 4MB) } finally { $in.Dispose() }
            $out.SetLength($out.Length - $Trailer); [void]$out.Seek(0, 'End')
        }
        # (The trailer is the game's archive's own end.)
        $in = [IO.File]::OpenRead("$GameDir\$Name.rpf"); try { [void]$in.Seek(-$Trailer, 'End'); $in.CopyTo($out) } finally { $in.Dispose() }
        $size = $out.Length
    } finally { $out.Dispose() }
    [IO.File]::WriteAllText($note, "$sum $size $((Get-FileHash -LiteralPath $tail -Algorithm SHA256).Hash)")
}

# Shop parts of the player's own models that hide the car's own pieces (the CR-X's SiR bumper: also its lamps and front
# wings): the game keeps those lists in one file of packs.rpf for all its vehicles. own-packs.bin has it with theirs, for
# packs.o6tail as own.bin is for levels.o6tail; own-packs.txt a line for every mix of the models that have some (keys with
# + between, tab, line). Gives every matching redirect (hidden bones and optional model-specific variation tables).
function Set-SqOwnPacks([string]$GameDir, [string]$Stage, [string[]]$Keys) {
    $dir = Get-SqOwnFolder $Stage; $own = "$dir\own-packs.bin"; $note = "$Stage\cars\own-packs-tail.txt"; $there = (Test-Path -LiteralPath $own) -and (Test-Path -LiteralPath "$dir\own-packs.txt")
    if ($there -or (Test-Path -LiteralPath $note)) { Write-SqTail $GameDir 'packs' $script:sqCars.PacksTrailer $own $note }
    if (-not $there) { return }
    $lines = @([IO.File]::ReadAllLines("$dir\own-packs.txt") | Where-Object { $_ -match '^[\w+]+\tredirect \w+ \w+ \w+ ' })
    $have = @($lines | ForEach-Object { $_.Split("`t")[0].Split('+') } | Sort-Object -Unique)
    $mix = @($Keys | Where-Object { $_ -in $have } | Sort-Object -Unique) -join '+'
    if ($mix) { @($lines | Where-Object { (@($_.Split("`t")[0].Split('+') | Sort-Object) -join '+') -eq $mix } | ForEach-Object { $_.Split("`t")[1] }) -join "`r`n" }
}

# With the real logos on: a levels.o6tail with only the data the list needs, made by the engine (squeegta car-files,
# crates/larp-logos tail.rs), which writes the list with the new places. The loader refuses the whole file past 4 GB, and
# the pack, own.bin and the logos are 5.1 GB together. The pack's data waits beside it as levels.pack, without its
# trailer; Set-SqOwnTail puts it back when the logos are off.
function Set-SqFitTail([string]$GameDir, [string]$Stage, [string]$Engine, [string]$List) {
    $mods = "$GameDir\mods"; $tail = "$mods\levels.o6tail"; $pack = "$mods\levels.pack"; $note = "$Stage\cars\own-tail.txt"; $own = Join-Path (Get-SqOwnFolder $Stage) 'own.bin'
    $all = "$Stage\cars\list-all.txt"; $fit = "$Stage\cars\list-fit.txt"
    [IO.File]::WriteAllText($all, $List, [Text.Encoding]::ASCII)
    $sum = @($all, $own, "$Stage\logos\models.txt" | ForEach-Object { if (Test-Path -LiteralPath $_) { (Get-FileHash -LiteralPath $_ -Algorithm SHA256).Hash } else { '-' } }) -join '+'
    $was = $(if (Test-Path -LiteralPath $note) { ([IO.File]::ReadAllText($note)).Split(' ') } else { @('') })
    if (-not ($was.Length -eq 3 -and $was[0] -eq $sum -and (Test-Path -LiteralPath $pack) -and (Test-Path -LiteralPath $fit) -and (Test-Path -LiteralPath $tail) -and (Get-Item -LiteralPath $tail).Length -eq [long]$was[1])) {
        [IO.File]::WriteAllText($note, 'writing')
        if (-not (Test-Path -LiteralPath $pack)) {
            $f = [IO.File]::Open($tail, 'Open', 'ReadWrite'); try { $f.SetLength($script:sqCars.Files['levels.o6tail'] - $script:sqCars.Trailer) } finally { $f.Dispose() }
            [IO.File]::Move($tail, $pack)
        }
        $done = Invoke-SqCarFiles $Engine @('car-files', '--game', $GameDir, '--pack', $pack, '--logos', "$Stage\logos\models.bin", '--trailer', $script:sqCars.Trailer, '--list', $all, '--lines', $fit, '--out', $tail, $(if (Test-Path -LiteralPath $own) { '--own', $own }))
        if ($done -notmatch '(?m)^fitted (\d+) ([0-9A-F]{64}) \d+ (\d+)') { throw 'Real logos: the car files could not be put together.' }
        [IO.File]::WriteAllText($note, "$sum $($Matches[1]) $($Matches[2])")
    }
    Copy-Item -LiteralPath $fit -Destination "$mods\opensix-lite.txt" -Force
}
function Invoke-SqCarFiles([string]$Engine, [object[]]$Say) {
    $psi = New-Object Diagnostics.ProcessStartInfo
    $psi.FileName = $Engine; $psi.Arguments = @($Say | ForEach-Object { $_ } | Where-Object { $null -ne $_ } | ForEach-Object { "`"$_`"" }) -join ' '
    $psi.UseShellExecute = $false; $psi.CreateNoWindow = $true; $psi.RedirectStandardError = $true; $psi.RedirectStandardOutput = $true
    $p = [Diagnostics.Process]::Start($psi)
    try {
        $why = $p.StandardError.ReadToEndAsync(); $out = $p.StandardOutput.ReadToEnd(); $p.WaitForExit()
        if ($p.ExitCode -ne 0) { throw "Real logos: the car files could not be put together. $("$($why.Result)".Trim())" }
        return $out
    } finally { $p.Dispose() }
}

# The real logos' lines (logos\models.txt: entry, tab, line) for every vehicle left on its default. Their places are
# counted as if the models stood right behind the pack; own.bin is before them when there is one.
function Get-SqLogoLines([string]$Stage, [string[]]$Picked, $Taken) {
    $own = Join-Path (Get-SqOwnFolder $Stage) 'own.bin'; $shift = 0L
    if (Test-Path -LiteralPath $own) { $shift = ((Get-Item -LiteralPath $own).Length - $script:sqCars.Trailer) / 16 }
    # An entry is a vehicle's by its name: growler_hi.zft, growler_bonnet_01_mid.zft. (sandkingxt is not sandking.)
    $not = $(if ($Picked) { '^(' + (@($Picked | ForEach-Object { [regex]::Escape($_) }) -join '|') + ')[_.]' })
    foreach ($l in [IO.File]::ReadAllLines("$Stage\logos\models.txt")) {
        $name, $line = $l.Split("`t"); $f = $line.Split(' ')
        if (($not -and $name -match $not) -or $Taken["$($f[1]) $($f[2])"]) { continue }
        # The record's place: 4 bytes at 12, low byte first, in 16s.
        $h = $f[4]; $at = [Convert]::ToInt64($h.Substring(30, 2) + $h.Substring(28, 2) + $h.Substring(26, 2) + $h.Substring(24, 2), 16) + $shift
        $f[4] = $h.Substring(0, 24) + [BitConverter]::ToString([BitConverter]::GetBytes([uint32]$at)).Replace('-', '') + $h.Substring(32)
        $f -join ' '
    }
}

# Writes game\mods' list with the chosen models only, and each archive's shared table made for them (its cars' size and lamp
# glow). Nothing of the pack's own cars: its shared files name the pack's rims, and a car without the pack's parts file has
# none of them (134 cars lost theirs).
function Set-SqCarList([string]$GameDir, [string]$Stage, [string[]]$Cars, [bool]$Logos, [string]$Engine) {
    $crxPick = $Cars | Where-Object { $_ -in @('blista2=own.crx91','blista2=own.crxsir','blista2=own.crx88','blista2=own.crxhybrid') } | Select-Object -First 1
    $crxSelected = [bool]$crxPick
    if ($crxSelected) {
        . (Join-Path $PSScriptRoot 'CrxV6.ps1')
        $crxExpected = Update-SqCrxSession $Stage
        . (Join-Path $PSScriptRoot 'CrxV8.ps1')
        $crxExpected = Update-SqCrxV8Session $Stage $crxExpected
        . (Join-Path $PSScriptRoot 'CrxV9.ps1')
        $crxExpected = Update-SqCrxV9Session $Stage $crxExpected
        . (Join-Path $PSScriptRoot 'CrxV10.ps1')
        $crxExpected = Update-SqCrxV10Session $Stage $crxExpected
        . (Join-Path $PSScriptRoot 'CrxV11.ps1')
        $crxExpected = Update-SqCrxV11Session $Stage $crxExpected
        . (Join-Path $PSScriptRoot 'CrxV12.ps1')
        $crxExpected = Update-SqCrxV12Session $Stage $crxExpected
        . (Join-Path $PSScriptRoot 'CrxV13.ps1')
        $crxExpected = Update-SqCrxV13Session $Stage $crxExpected
        . (Join-Path $PSScriptRoot 'CrxV14.ps1')
        $crxExpected = Update-SqCrxV14Session $Stage $crxExpected
        . (Join-Path $PSScriptRoot 'CrxV15.ps1')
        $crxExpected = Update-SqCrxV15Session $Stage $crxExpected
        . (Join-Path $PSScriptRoot 'CrxV16.ps1')
        $crxExpected = Update-SqCrxV16Session $Stage $crxExpected
        . (Join-Path $PSScriptRoot 'CrxV17.ps1')
        $crxExpected = Update-SqCrxV17Session $Stage $crxExpected
        . (Join-Path $PSScriptRoot 'CrxV18.ps1')
        $crxExpected = Update-SqCrxV18Session $Stage $crxExpected
        . (Join-Path $PSScriptRoot 'CrxV19.ps1')
        $crxExpected = Update-SqCrxV19Session $Stage $crxExpected
        . (Join-Path $PSScriptRoot 'CrxV20.ps1')
        $crxExpected = Update-SqCrxV20Session $Stage $crxExpected
        $crxExpected = Update-SqCrxV21Session $Stage $crxExpected
        $crxExpected = Update-SqCrxV22Session $Stage $crxExpected
        $crxExpected = Update-SqCrxV23Session $Stage $crxExpected
        $crxExpected = Update-SqCrxV24Session $Stage $crxExpected
        $crxExpected = Update-SqCrxV25Session $Stage $crxExpected
        $crxExpected = Update-SqCrxV26Session $Stage $crxExpected
        $crxExpected = Update-SqCrxV27Session $Stage $crxExpected
        $crxExpected = Update-SqCrxV28Session $Stage $crxExpected
        $crxExpected = Update-SqCrxV29Session $Stage $crxExpected
        . (Join-Path $PSScriptRoot 'CrxLocal.ps1')
        $crxExpected = Update-SqCrxLocalSession $Stage $crxExpected
        $Cars = @(Resolve-SqCrxChoice $Stage $Cars)
        $crxPick = $Cars | Where-Object { $_ -like 'blista2=own.crx*' } | Select-Object -First 1
    }
    $ownPicks = @($Cars | Where-Object { $_ -like '*=own.*' })
    foreach ($n in $script:sqCarsKept) {
        if (-not (Test-Path -LiteralPath "$Stage\cars\$n")) { Copy-Item -LiteralPath "$GameDir\mods\$n" -Destination "$Stage\cars\$n" }
    }
    $kept = "$Stage\cars\opensix-lite.txt"
    if ((Get-FileHash -LiteralPath $kept -Algorithm SHA256).Hash -ne $script:sqCars.List) { throw 'Modded cars: the pack''s list was changed. Uninstall mods, then Install.' }
    $lines = [IO.File]::ReadAllLines($kept)
    $ownAll = @(Get-SqOwnCars $Stage)
    $mine = @($ownAll | Where-Object { "$($_.Id)=own.$($_.Key)" -in $ownPicks }); $own = @($mine | ForEach-Object Line)
    $tables = @{}
    if (-not $Logos -and ($own -or (Test-Path -LiteralPath "$GameDir\mods\levels.pack"))) { Set-SqOwnTail $GameDir $Stage }
    if ($own) {
        foreach ($a in $mine | Group-Object { $_.Line.Split(' ')[1] }) {
            $mix = @($a.Group | ForEach-Object Key | Sort-Object -Unique) -join '+'
            $c = @($ownAll | Where-Object { $_.Id -eq "*$($a.Name)" -and (@($_.Key.Split('+') | Sort-Object) -join '+') -eq $mix })
            if (-not $c) { throw "Modded cars: launcher\own-cars has no table for $mix. Make it again with squeecars build." }
            $f = $c[0].Line.Split(' '); $tables["$($f[1]) $($f[2])"] = $c[0].Line
        }
    }
    $out = New-Object Text.StringBuilder
    foreach ($l in $lines) { if ($l -notmatch '^(redirect|add) ') { [void]$out.Append($l).Append("`r`n") } }
    foreach ($l in @($own) + @($tables.Values)) { if ($l) { [void]$out.Append($l).Append("`r`n") } }
    if ($Logos) {
        # The pack's and the player's own lines go first: an entry one of them has gets no logo.
        $taken = @{}; foreach ($l in $out.ToString() -split "`r`n") { $f = $l.Split(' '); if ($f[0] -eq 'redirect') { $taken["$($f[1]) $($f[2])"] = 1 } }
        foreach ($l in Get-SqLogoLines $Stage @($Cars | Where-Object { $_ } | ForEach-Object { $_.Split('=')[0] }) $taken) { [void]$out.Append($l).Append("`r`n") }
    }
    if ($Logos) { Set-SqFitTail $GameDir $Stage $Engine $out.ToString() }
    else { [IO.File]::WriteAllText("$GameDir\mods\opensix-lite.txt", $out.ToString(), [Text.Encoding]::ASCII) }
    $line = Set-SqOwnPacks $GameDir $Stage @($mine | ForEach-Object Key)
    if ($line) { [IO.File]::AppendAllText("$GameDir\mods\opensix-lite.txt", "$line`r`n", [Text.Encoding]::ASCII) }
    if ($crxSelected) { Confirm-SqCrxSession $Stage $crxExpected ($crxPick.Split('.')[-1]) }
    if (Test-Path -LiteralPath "$GameDir\mods\e60.engine") { Remove-Item -LiteralPath "$GameDir\mods\e60.engine" -Force }
}

function Get-SqStage([string]$LauncherHome) { Join-Path $LauncherHome 'mods-session' }

# Every file of the pack there, at its size.
function Test-SqCars([string]$GameDir, [string]$Stage) {
    if (-not (Test-Path -LiteralPath (Join-Path $Stage 'cars\opensix_lite.dll'))) { return $false }
    foreach ($n in $script:sqCars.Files.Keys) {
        $at = Join-Path $GameDir "mods\$n"
        # (With the real logos in use the pack's data is beside it: Set-SqFitTail.)
        $pack = Get-Item -LiteralPath (Join-Path $GameDir 'mods\levels.pack') -ErrorAction SilentlyContinue
        if ($n -eq 'levels.o6tail' -and $pack -and $pack.Length -eq $script:sqCars.Files[$n] - $script:sqCars.Trailer) { continue }
        # (These two change with the Cars tab's choices: the originals are kept with the loader.)
        if ($n -in $script:sqCarsKept -and (Test-Path -LiteralPath "$Stage\cars\$n")) { $at = "$Stage\cars\$n" }
        $f = Get-Item -LiteralPath $at -ErrorAction SilentlyContinue
        # (With the player's own models in it the tail has another size: Set-SqOwnTail sees to it.)
        if ($f -and $n -eq 'levels.o6tail' -and (Test-Path -LiteralPath "$Stage\cars\own-tail.txt") -and $f.Length -ge $script:sqCars.Files[$n] - $script:sqCars.Trailer) { continue }
        if ($f -and $n -eq 'packs.o6tail' -and (Test-Path -LiteralPath "$Stage\cars\own-packs-tail.txt") -and $f.Length -ge $script:sqCars.Files[$n] - $script:sqCars.PacksTrailer) { continue }
        if (-not $f -or $f.Length -ne $script:sqCars.Files[$n]) { return $false }
    }
    return $true
}
function Test-SqPackage([string]$Stage, [string]$Id) {
    $rec = Join-Path $Stage "packages\$Id\installed.json"
    if (-not (Test-Path -LiteralPath $rec)) { return $false }
    $r = Get-Content -LiteralPath $rec -Raw | ConvertFrom-Json
    Test-Path -LiteralPath (Join-Path $Stage "packages\$Id\$($r.folder)\payload")
}
function Test-SqWheelies([string]$Stage) { (Test-SqPackage $Stage 'VISE') -and (Test-SqPackage $Stage 'Wheelies') }

# One file, resumed where an earlier try stopped, its size and checksum checked.
function Get-SqFile([string]$Url, [string]$To, [long]$Size, [string]$Sha, [string]$What, $Shared) {
    $have = { $f = Get-Item -LiteralPath $To -ErrorAction SilentlyContinue; if ($f) { $f.Length } else { 0L } }
    if ((& $have) -gt $Size) { Remove-Item -LiteralPath $To -Force }
    if ((& $have) -lt $Size) {
        $curl = Join-Path $env:SystemRoot 'System32\curl.exe'
        if (-not (Test-Path -LiteralPath $curl)) { throw 'Windows'' curl.exe is missing (it comes with Windows 10 and 11).' }
        $psi = New-Object Diagnostics.ProcessStartInfo
        $psi.FileName = $curl
        $psi.Arguments = "--fail --location --silent --retry 8 --retry-delay 3 --continue-at - --output `"$To`" `"$Url`""
        $psi.UseShellExecute = $false; $psi.CreateNoWindow = $true
        $p = [Diagnostics.Process]::Start($psi)
        try {
            while (-not $p.WaitForExit(500)) {
                if ($Shared.cancel) { $p.Kill(); $p.WaitForExit(); throw 'Stopped. It goes on from here next time.' }
                $Shared.message = '{0}: {1:N1} of {2:N1} GB' -f $What, ((& $have) / 1GB), ($Size / 1GB)
            }
            if ($p.ExitCode -ne 0) { throw "$What did not download (curl error $($p.ExitCode)). Try again: it goes on from where it stopped." }
        } finally { $p.Dispose() }
    }
    $Shared.message = "${What}: checking"
    if ((& $have) -ne $Size -or (Get-FileHash -LiteralPath $To -Algorithm SHA256).Hash -ne $Sha) {
        Remove-Item -LiteralPath $To -Force
        throw "$What came damaged or changed, and was deleted. Try again."
    }
}

function Install-SqCars([string]$GameDir, [string]$Stage, $Shared) {
    if (Test-SqCars $GameDir $Stage) { return }
    foreach ($n in $script:sqCars.Game.Keys) {
        $f = Get-Item -LiteralPath (Join-Path $GameDir $n) -ErrorAction SilentlyContinue
        if (-not $f -or $f.Length -ne $script:sqCars.Game[$n]) { throw "Modded cars is made for game version 1.0.2.1, and your $n is not that version's." }
    }
    $mods = Join-Path $GameDir 'mods'
    foreach ($n in 'opensix-redirects.txt', 'levels.rpf', 'packs.rpf') {
        if (Test-Path -LiteralPath (Join-Path $mods $n)) { throw "Another mod is already in $mods ($n). Move it away first." }
    }
    $load = Join-Path $Stage 'packages\RealCars'
    [void][IO.Directory]::CreateDirectory($load)
    # (Both parts, and the first grown by the second.)
    $needs = @(@($load, 4GB), @($GameDir, 4GB))
    if ([IO.Path]::GetPathRoot($load) -eq [IO.Path]::GetPathRoot($GameDir)) { $needs = @(, @($GameDir, 6GB)) }
    foreach ($need in $needs) {
        $drive = New-Object IO.DriveInfo ([IO.Path]::GetPathRoot($need[0]))
        if ($drive.AvailableFreeSpace -lt $need[1]) { throw "Modded cars needs $($need[1] / 1GB) GB free on $($drive.Name) to install (3.7 GB after)." }
    }
    $i = 0
    $parts = foreach ($p in $script:sqCars.Parts) {
        $i++; $to = Join-Path $load $p.Name
        Get-SqFile "$($script:sqCars.Url)/$($p.Name)" $to $p.Size $p.Sha "Modded cars, part $i of 3" $Shared
        $to
    }
    $x = $script:sqCars.Extras; $zip = Join-Path $load $x.Name
    Get-SqFile "$($script:sqCars.Url)/$($x.Name)" $zip $x.Size $x.Sha 'Modded cars, part 3 of 3' $Shared
    $Shared.message = 'Modded cars: putting the files together'
    $open = Join-Path $load 'open'
    if (Test-Path -LiteralPath $open) { Remove-Item -LiteralPath $open -Recurse -Force }
    Expand-ModZip $zip $open
    $dll = Join-Path $open 'vodka\xinput1_4.dll'
    if ((Get-FileHash -LiteralPath $dll -Algorithm SHA256).Hash -ne $script:sqCars.Loader) { throw 'Modded cars: its loader is not the one checked for this launcher.' }
    # The second part is written behind the first; stopped in the middle, the first is too long and is fetched again.
    $a = [IO.File]::Open($parts[0], 'Append', 'Write')
    try { $b = [IO.File]::OpenRead($parts[1]); try { $b.CopyTo($a, 4MB) } finally { $b.Dispose() } } finally { $a.Dispose() }
    [void][IO.Directory]::CreateDirectory($mods)
    foreach ($n in $script:sqCars.Files.Keys) {
        $from = if ($n -eq 'levels.o6tail') { $parts[0] } else { Join-Path $open "mods\$n" }
        Move-SqFile $from (Join-Path $mods $n)
    }
    foreach ($n in "$mods\levels.pack", "$Stage\cars\own-tail.txt", "$Stage\cars\own-packs-tail.txt") { if (Test-Path -LiteralPath $n) { Remove-Item -LiteralPath $n -Force } }
    [void][IO.Directory]::CreateDirectory((Join-Path $Stage 'cars'))
    foreach ($n in $script:sqCarsKept) { Copy-Item -LiteralPath "$mods\$n" -Destination "$Stage\cars\$n" -Force }
    Move-SqFile $dll (Join-Path $Stage 'cars\opensix_lite.dll')
    Remove-Item -LiteralPath $load -Recurse -Force
    if (-not (Test-SqCars $GameDir $Stage)) { throw 'Modded cars did not install completely. An antivirus may have removed a file: add the exceptions (Check my PC), then try again.' }
}
function Move-SqFile([string]$From, [string]$To) {
    if (Test-Path -LiteralPath $To) { Remove-Item -LiteralPath $To -Force }
    Move-Item -LiteralPath $From -Destination $To
}

# VISE or Twelve O'Clock: the newest release, its checksum checked.
function Install-SqPackage([string]$Stage, [string]$Id, [string[]]$Want, [string]$Saying, [bool]$Refresh, $Shared) {
    if ($Shared.cancel) { throw 'Stopped.' }
    $script:packages['Wheelies'] = @('ywsav/twelve-oclock', '^Twelve-OClock-[\d.]+\.zip$', 'TwelveOClock')
    $Shared.message = $Saying
    $record = Get-ModPackage $Stage $Id $Refresh
    $file = "$Stage\packages\$Id\installed.json"
    $old = Read-ObjectFile $file
    if ($old.folder -eq $record.folder) { return }
    $payload = "$Stage\packages\$Id\$($record.folder)\payload"
    foreach ($w in $Want) {
        if (@(Get-ChildItem -LiteralPath $payload -Recurse -File -Filter $w).Count -ne 1) { throw "${Id}: $w is not in the download as expected (antivirus, or a changed release)." }
    }
    Write-ProfileText $file ($record | ConvertTo-Json)
    if ($old.folder -match '^[0-9a-f-]{36}$') { Remove-Item -LiteralPath "$Stage\packages\$Id\$($old.folder)" -Recurse -Force -ErrorAction SilentlyContinue }
}

# Unpacks what $Where gives a place for (a file's path in the ZIP in, its place out or nothing); $Keep: never over what is there.
function Expand-SqZip([string]$Zip, [string]$What, $Shared, [scriptblock]$Where, [scriptblock]$Keep) {
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $z = [IO.Compression.ZipFile]::OpenRead($Zip)
    try {
        $n = 0
        foreach ($e in $z.Entries) {
            if ($Shared.cancel) { throw 'Stopped.' }
            if ((++$n) % 25 -eq 1) { $Shared.message = "${What}: unpacking, $n of $($z.Entries.Count)" }
            if (-not $e.Name -or $e.FullName -match '\.\.|:|^[\\/]') { continue }
            $to = & $Where $e.FullName
            if (-not $to -or ($Keep -and (& $Keep $e.FullName) -and (Test-Path -LiteralPath $to))) { continue }
            [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($to))
            [IO.Compression.ZipFileExtensions]::ExtractToFile($e, $to, $true)
        }
    } finally { $z.Dispose() }
}
function Test-SqFile([string]$File, [string]$Sha) { (Test-Path -LiteralPath $File) -and (Get-FileHash -LiteralPath $File -Algorithm SHA256).Hash -eq $Sha }

# Custom radio: its plugin in radio\, its folder (songs, links, settings) straight where the session has it.
function Get-SqRadioFolder([string]$Stage) { "$Stage\bin\plugins\gta6-custom-radio" }
function Test-SqRadio([string]$Stage) { (Test-SqFile "$Stage\radio\gta6-custom-radio.asi" $script:sqRadio.Asi) -and (Test-Path -LiteralPath "$(Get-SqRadioFolder $Stage)\radio.ini") }
function Install-SqRadio([string]$Stage, $Shared) {
    if (Test-SqRadio $Stage) { return }
    $dir = "$Stage\radio"; $zip = "$dir\radio.zip"; $data = Get-SqRadioFolder $Stage; [void][IO.Directory]::CreateDirectory($dir)
    # The player's own from before an uninstall first: what is there stays.
    $kept = Join-Path (Split-Path -Parent $Stage) 'custom-radio'
    if ((Test-Path -LiteralPath $kept) -and -not (Test-Path -LiteralPath $data)) { [void][IO.Directory]::CreateDirectory("$Stage\bin\plugins"); Move-Item -LiteralPath $kept -Destination $data }
    Get-SqFile $script:sqRadio.Url $zip $script:sqRadio.Size $script:sqRadio.Sha 'Custom radio' $Shared
    Expand-SqZip $zip 'Custom radio' $Shared {
        param($n)
        if ($n -eq 'GTA6-Custom-Radio/plugins/gta6-custom-radio.asi') { "$dir\gta6-custom-radio.asi" }
        elseif ($n -match '^GTA6-Custom-Radio/plugins/gta6-custom-radio/(?!linux-bridge/)(.+)$' -and $n -notmatch '\.(exe|py|cmd)$') { "$data\$($Matches[1].Replace('/', '\'))" }
    } { param($n) $n -match '/(radio\.ini|youtube\.txt|streams\.txt)$' }
    [void][IO.Directory]::CreateDirectory("$data\music")
    Remove-Item -LiteralPath $zip -Force
    if (-not (Test-SqRadio $Stage)) { throw 'Custom radio did not install completely. An antivirus may have removed it: add the exceptions (Check my PC), then try again.' }
}

# VI Emotes: its plugin and script in emotes\, its 600 MB of animations straight where the session has them (nothing reads
# them without the script). installed.txt comes last.
function Test-SqEmotes([string]$Stage) {
    $done = "$Stage\emotes\installed.txt"
    (Test-Path -LiteralPath $done) -and [IO.File]::ReadAllText($done) -eq $script:sqEmotes.Sha -and (Test-Path -LiteralPath "$Stage\bin\scripts\vi_emotes\poses") -and
        (Test-Path -LiteralPath "$Stage\emotes\vi_emotes.luau") -and (Test-SqFile "$Stage\emotes\vi-emotes-pose.asi" $script:sqEmotes.Asi)
}
function Install-SqEmotes([string]$Stage, $Shared) {
    if (Test-SqEmotes $Stage) { return }
    $dir = "$Stage\emotes"; $zip = "$dir\emotes.zip"; [void][IO.Directory]::CreateDirectory($dir)
    $drive = New-Object IO.DriveInfo ([IO.Path]::GetPathRoot($dir))
    if ($drive.AvailableFreeSpace -lt 2GB) { throw "Emotes needs 2 GB free on $($drive.Name) to install (0.6 GB after)." }
    Get-SqFile $script:sqEmotes.Url $zip $script:sqEmotes.Size $script:sqEmotes.Sha 'Emotes' $Shared
    Expand-SqZip $zip 'Emotes' $Shared {
        param($n)
        if ($n -in 'plugins/vi-emotes-pose.asi', 'scripts/vi_emotes.luau') { "$dir\$($n.Split('/')[-1])" }
        elseif ($n -match '^(plugins/vi-emotes-pose\.ini$|scripts/|vi_emotes/)' -and $n -notmatch '\.(exe|dll|ps1|cmd|bat|vbs)$') { "$Stage\bin\$($n.Replace('/', '\'))" }
    } { param($n) $n -match '\.ini$' }
    [IO.File]::WriteAllText("$dir\installed.txt", $script:sqEmotes.Sha)
    Remove-Item -LiteralPath $zip -Force
    if (-not (Test-SqEmotes $Stage)) { throw 'Emotes did not install completely. An antivirus may have removed it: add the exceptions (Check my PC), then try again.' }
}

# Homestead: its program in homestead\, its data straight where the session has it (95 MB in 3,400 small files, not copied
# again at every Play; without the program nothing reads it). installed.txt comes last.
function Test-SqHomestead([string]$Stage) {
    $f = "$Stage\homestead\homestead.dll"; $done = "$Stage\homestead\installed.txt"
    (Test-Path -LiteralPath $done) -and [IO.File]::ReadAllText($done) -eq $script:sqHomestead.Sha -and (Test-Path -LiteralPath "$Stage\bin\mods\Homestead\furnishings.tsv") -and
        (Test-Path -LiteralPath $f) -and (Get-FileHash -LiteralPath $f -Algorithm SHA256).Hash -eq $script:sqHomestead.Dll
}
function Install-SqHomestead([string]$Stage, $Shared) {
    if (Test-SqHomestead $Stage) { return }
    $dir = "$Stage\homestead"; $zip = "$dir\homestead.zip"; $mods = "$Stage\bin\mods"
    foreach ($d in $dir, $mods) { [void][IO.Directory]::CreateDirectory($d) }
    Get-SqFile $script:sqHomestead.Url $zip $script:sqHomestead.Size $script:sqHomestead.Sha 'Homestead' $Shared
    Expand-SqZip $zip 'Homestead' $Shared { param($n) if ($n -eq 'homestead.dll') { "$dir\homestead.dll" } elseif ($n -match '^Homestead/') { "$mods\$($n.Replace('/', '\'))" } }
    [IO.File]::WriteAllText("$dir\installed.txt", $script:sqHomestead.Sha)
    Remove-Item -LiteralPath $zip -Force
    if (-not (Test-SqHomestead $Stage)) { throw 'Homestead did not install completely. An antivirus may have removed it: add the exceptions (Check my PC), then try again.' }
}

# Extended shops: its plugin and script in shops\, its folder (settings, bought styles, fitting program) straight where the
# session has it.
function Get-SqShopsFolder([string]$Stage) { "$Stage\bin\plugins\ExtendedShops" }
function Test-SqShops([string]$Stage) {
    (Test-SqFile "$Stage\shops\ExtendedShops.asi" $script:sqShops.Asi) -and (Test-Path -LiteralPath "$Stage\shops\ExtendedShops_pause_icon.luau") -and
        (Test-SqFile "$(Get-SqShopsFolder $Stage)\converter\esconvert.exe" $script:sqShops.Fitter)
}
function Install-SqShops([string]$Stage, $Shared) {
    if (Test-SqShops $Stage) { return }
    $dir = "$Stage\shops"; $zip = "$dir\shops.zip"; $data = Get-SqShopsFolder $Stage; [void][IO.Directory]::CreateDirectory($dir)
    # The player's own from before an uninstall first.
    $kept = Join-Path (Split-Path -Parent $Stage) 'extended-shops'
    if ((Test-Path -LiteralPath $kept) -and -not (Test-Path -LiteralPath $data)) { [void][IO.Directory]::CreateDirectory("$Stage\bin\plugins"); Move-Item -LiteralPath $kept -Destination $data }
    Get-SqFile $script:sqShops.Url $zip $script:sqShops.Size $script:sqShops.Sha 'Extended shops' $Shared
    Expand-SqZip $zip 'Extended shops' $Shared {
        param($n)
        if ($n -match '^ExtendedShops-[\d.]+/bin/(?:plugins/(ExtendedShops\.asi)|scripts/(ExtendedShops_pause_icon\.luau))$') { "$dir\$($Matches[1])$($Matches[2])" }
        elseif ($n -match '^ExtendedShops-[\d.]+/(bin/(?:plugins|scripts)/ExtendedShops/.+)$') { "$Stage\$($Matches[1].Replace('/', '\'))" }
    }
    Remove-Item -LiteralPath $zip -Force
    if (-not (Test-SqShops $Stage)) { throw 'Extended shops did not install completely. An antivirus may have removed it: add the exceptions (Check my PC), then try again.' }
}
# Its settings before a session: where the game is (its own search stops short of this folder's place), and no questions about
# updates (this launcher has the version). A file with [Convert] alone counts as new there: it still asks how to play.
# shop_grid: without one the mod lays every shop out in rows of three, the vehicle mod shop too, where up and down then move
# in the list and no longer change a part's size or paint type. One row, as the game has it, unless the player chose.
function Set-SqShopsSettings([string]$Stage, [string]$GameDir) {
    $ini = "$(Get-SqShopsFolder $Stage)\ExtendedShops.ini"; $latin = [Text.Encoding]::GetEncoding(28591)
    if (-not (Test-Path -LiteralPath $ini)) {
        [IO.File]::WriteAllText($ini, "[Convert]`r`ngame_folder=$($GameDir.TrimEnd('\'))\`r`n[ExtendedShops]`r`nshop_grid=0`r`n", [Text.Encoding]::Default); return
    }
    $text = [IO.File]::ReadAllText($ini, $latin); $to = $text -replace '(?m)^(check_updates[ \t]*=[ \t]*)1', '${1}0'
    if ($to -notmatch '(?m)^[ \t]*shop_grid[ \t]*=') {
        if ($to -match '(?m)^\[ExtendedShops\]') { $to = $to -replace '(?m)^\[ExtendedShops\][ \t]*\r?$', "[ExtendedShops]`r`nshop_grid=0`r" }
        else { $to = $to.TrimEnd() + "`r`n[ExtendedShops]`r`nshop_grid=0`r`n" }
    }
    if ($to -cne $text) { [IO.File]::WriteAllText($ini, $to, $latin) }
}

# Real Florida: 5,000 files, 1.9 GB, that VISE loads from bin\mods and bin\scripts. They are in florida\ while off, and are moved
# (not copied) to the session while on, by the folders and files in units.txt; what the player changed in them goes along.
function Test-SqFlorida([string]$Stage) {
    $dir = "$Stage\florida"; $done = "$dir\installed.txt"
    if (-not (Test-Path -LiteralPath $done) -or [IO.File]::ReadAllText($done) -ne $script:sqFlorida.Sha) { return $false }
    -not @([IO.File]::ReadAllLines("$dir\units.txt") | Where-Object { -not (Test-Path -LiteralPath "$dir\$_") -and -not (Test-Path -LiteralPath "$Stage\bin\$_") }).Count
}
function Install-SqFlorida([string]$Stage, $Shared) {
    if (Test-SqFlorida $Stage) { return }
    $dir = "$Stage\florida"; $zip = "$dir\florida.zip"; [void][IO.Directory]::CreateDirectory($dir)
    $drive = New-Object IO.DriveInfo ([IO.Path]::GetPathRoot($dir))
    if ($drive.AvailableFreeSpace -lt 3GB) { throw "Real Florida needs 3 GB free on $($drive.Name) to install (2 GB after)." }
    Get-SqFile $script:sqFlorida.Url $zip $script:sqFlorida.Size $script:sqFlorida.Sha 'Real Florida' $Shared
    $units = New-Object 'Collections.Generic.SortedSet[string]'
    Expand-SqZip $zip 'Real Florida' $Shared {
        param($n)
        if ($n -notmatch '^bin/((mods/(stream|textures)|scripts)/.+\.(zdr|zdd|zft|ztyp|dgtex|luau|png|wav))$' -or $n -match '/real-brands/badges/') { return }
        $at = $Matches[1].Replace('/', '\')
        [void]$units.Add(($at -replace '^(mods\\stream\\[^\\]+|mods\\textures\\[^\\]+\\[^\\]+|scripts\\(?!lib\\)[^\\]+)\\.*$', '$1'))
        "$dir\$at"
    }
    [IO.File]::WriteAllLines("$dir\units.txt", [string[]]@($units)); [IO.File]::WriteAllText("$dir\installed.txt", $script:sqFlorida.Sha)
    Remove-Item -LiteralPath $zip -Force
    if (-not (Test-SqFlorida $Stage)) { throw 'Real Florida did not install completely. An antivirus may have removed it: add the exceptions (Check my PC), then try again.' }
}
function Move-SqTree([string]$From, [string]$To) {
    if (-not (Test-Path -LiteralPath $From)) { return }
    if (-not (Test-Path -LiteralPath $To)) { [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($To)); [IO.Directory]::Move($From, $To); return }
    if (-not [IO.Directory]::Exists($From)) { return }
    foreach ($e in [IO.Directory]::GetFileSystemEntries($From)) { Move-SqTree $e (Join-Path $To ([IO.Path]::GetFileName($e))) }
    if (-not [IO.Directory]::GetFileSystemEntries($From)) { [IO.Directory]::Delete($From) }
}
function Set-SqFlorida([string]$Stage, [bool]$On, [bool]$Logos) {
    $dir = "$Stage\florida"; $bin = "$Stage\bin"
    if (-not (Test-Path -LiteralPath "$dir\units.txt")) { return }
    foreach ($u in [IO.File]::ReadAllLines("$dir\units.txt")) {
        if ($On -and -not ($Logos -and $u -match $script:sqFlorida.Shared)) { Move-SqTree "$dir\$u" "$bin\$u" } else { Move-SqTree "$bin\$u" "$dir\$u" }
    }
    # (Empty folders, so that VISE hooks nothing for them.)
    foreach ($d in 'real-apps', 'real-brands', 'real-iphone', 'real-miami', 'real-south-florida', '', '..\stream') {
        $d = "$bin\mods\textures\$d".TrimEnd('\'); if ([IO.Directory]::Exists($d) -and -not [IO.Directory]::GetFileSystemEntries($d)) { [IO.Directory]::Delete($d) }
    }
    # Read once, so that Windows has the pictures at hand when the game asks for its first (its author's Prepare-Pictures).
    if ($On) {
        $b = New-Object byte[] 4MB
        foreach ($f in [IO.Directory]::GetFiles("$bin\mods\textures", '*.dgtex', 'AllDirectories')) { $r = [IO.File]::OpenRead($f); try { while ($r.Read($b, 0, $b.Length)) { } } finally { $r.Dispose() } }
    }
}

# Real Florida names the game's cars after real ones, which only fits with the real logos on them: without those, the game's
# own names (its clothes, guns and shops stay real). It knows nothing of the player's own models (the Double-T was a "VFR1200F").
function Set-SqFloridaCarNames([string]$File, [bool]$On, [string[]]$Taken) {
    if (-not (Test-Path -LiteralPath $File)) { return }
    $old = [IO.File]::ReadAllText($File); $text = $old -replace '(?m)^--sq ', ''
    foreach ($k in 'car_makes', 'car_models_iconic', 'car_models_expanded', 'vehicle_names') { $text = $text -replace "(?m)^(    $k = )(true|false),", "`${1}$("$On".ToLower())," }
    if ($Taken) { $text = $text -replace "(?mi)^(?=        \{ orig = .*(?:$($Taken -join '|')))", '--sq ' }
    if ($text -ne $old) { [IO.File]::WriteAllText($File, $text, (New-Object Text.UTF8Encoding $false)) }
}
# The player's own models under their own names, through VISE (when a mod of it is on): the labels of the vehicle each replaces,
# first the one with the maker's name, then those without.
$script:sqCarLabels = @{
    blista2 = '0x2EF0B157', '0x3DEE5EDA', '0x616AAD01'; chavosxs = '0xC089CE72', '0x16186345', '0x87A27C3B'; sugoi = '0x0F6B1440', '0x3ADB9758', '0xF0ED4BFC'
    double = '0x476DDB38', '0x9C669788', '0xFB64CD11'; sfb1000 = '0xDB32E778', '0x0881C14E'; sovereign107 = '0x0794A2F3', '0x0AAA8B43', '0xF703A778'
    elegy = '0x6C96B42C', '0x0BBA2261', '0xF856EFDB'
}
function Set-SqCarNames([string]$Stage, [string[]]$Cars, [bool]$Logos, [bool]$Vise) {
    $file = "$Stage\bin\scripts\squeegta_car_names.luau"; $rows = @(); $taken = @()
    foreach ($c in Get-SqOwnCars $Stage) {
        if ("$($c.Id)=own.$($c.Key)" -notin $Cars -or -not $script:sqCarLabels[$c.Id]) { continue }
        $long = $c.Name -replace '\s*[(,].*$', '' -replace '["\\]', ''; $short = $long -replace '^\S+\s+', ''
        if ($c.Id -eq 'elegy' -and $c.Key -eq 'r34') { $long = 'Nissan R34 Skyline'; $short = 'R34 Skyline' }
        $at = $script:sqCarLabels[$c.Id]; $taken += $at
        for ($i = 0; $i -lt $at.Count; $i++) { $rows += "    { $($at[$i]), `"$(if ($i) { $short } else { $long })`" }," }
    }
    # (And their shop parts' names, own-names.txt: key, label, name, the vehicle's model number, tab between.)
    $names = "$(Get-SqOwnFolder $Stage)\own-names.txt"
    if (Test-Path -LiteralPath $names) {
        foreach ($l in [IO.File]::ReadAllLines($names)) {
            if ($l -match '^(\w+)\t([0-9A-F]{8})\t([^"\\\t]+)(?:\t([0-9A-F]{16}))?$' -and @($Cars -like "*=own.$($Matches[1])")) { $rows += '    {{ 0x{0}, "{1}"{2} }},' -f $Matches[2], $Matches[3], $(if ($Matches[4]) { ', "' + $Matches[4] + '"' }) }
        }
    }
    Set-SqFloridaCarNames "$Stage\bin\scripts\lib\real_brands_vi_config.luau" $Logos @($taken | Select-Object -Unique)
    if (-not $Vise -or -not $rows) { if (Test-Path -LiteralPath $file) { Remove-Item -LiteralPath $file -Force }; return }
    $rows = @($rows | Select-Object -Unique)
    [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($file))
    $text = (@('-- Written by the launcher at every start.', 'local NAMES = {') + $rows + @('}', '') -join "`n") + [IO.File]::ReadAllText("$script:sqScripts\own-car-names.luau")
    [IO.File]::WriteAllText($file, $text, (New-Object Text.UTF8Encoding $false))
}

# Knee Down: its script in kneedown\, from the zip the player downloaded (checked to be the version read for this).
function Get-SqKneeFile([string]$Stage) { "$Stage\kneedown\$($script:sqKnee.File)" }
function Test-SqKnee([string]$Stage) { Test-Path -LiteralPath (Get-SqKneeFile $Stage) }
function Get-SqDownloads {
    $key = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders'
    $at = (Get-ItemProperty -LiteralPath $key -ErrorAction SilentlyContinue).'{374DE290-123F-4565-9164-39C4925E467B}'
    if ($at) { [Environment]::ExpandEnvironmentVariables($at) } else { "$env:USERPROFILE\Downloads" }
}
function Install-SqKnee([string]$Stage, $Shared, [string]$From = (Get-SqDownloads)) {
    if (Test-SqKnee $Stage) { return }
    $file = Get-SqKneeFile $Stage; $new = "$file.new"; $zips = @(Get-ChildItem -LiteralPath $From -Filter $script:sqKnee.Zip -File -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending)
    if (-not $zips) { throw "Knee Down has to be downloaded by hand: get its zip from $($script:sqKnee.Page), leave it in $From, then try again." }
    foreach ($z in $zips) {
        Expand-SqZip $z.FullName 'Knee Down' $Shared { param($n) if ($n.Replace('\', '/') -eq $script:sqKnee.Entry) { $new } }
        if (Test-SqFile $new $script:sqKnee.Sha) { Move-Item -LiteralPath $new -Destination $file -Force; return }
        if (Test-Path -LiteralPath $new) { Remove-Item -LiteralPath $new -Force }
    }
    throw "The Knee Down zip in $From is not version 1.0, the one this launcher knows. Get that one from $($script:sqKnee.Page)."
}
# Its settings are the first lines of the script itself, and it takes a change while the game runs: a session's changes are kept.
function Save-SqKneeSettings([string]$Stage) {
    $mine = Get-Item -LiteralPath "$Stage\bin\scripts\$($script:sqKnee.File)" -ErrorAction SilentlyContinue
    $kept = Get-Item -LiteralPath (Get-SqKneeFile $Stage) -ErrorAction SilentlyContinue
    if ($mine -and $kept -and $mine.Length -gt 0 -and $mine.LastWriteTimeUtc -gt $kept.LastWriteTimeUtc) { Copy-SqNewer $mine.FullName $kept.FullName }
}
# Its one slip, put right in the session's copy only: in anything but a bike it takes the vehicle for a new one every frame and
# writes two lines to vise.log each time (7,000 in a short drive). The time stays the kept file's, so that alone is no change to keep.
function Repair-SqKnee([string]$Stage) {
    $file = "$Stage\bin\scripts\$($script:sqKnee.File)"; $text = [IO.File]::ReadAllText($file)
    $fixed = $text.Replace('if not vise.native.handle_valid(veh) then last_veh = nil end', 'last_veh = if vise.native.handle_valid(veh) then veh else nil')
    if ($fixed -ceq $text) { return }
    $time = [IO.File]::GetLastWriteTimeUtc($file)
    [IO.File]::WriteAllText($file, $fixed); [IO.File]::SetLastWriteTimeUtc($file, $time)
}

# Better GPS: one program file, in gps\. (Its settings, x3gps.ini, it writes beside itself in the session.)
function Test-SqGps([string]$Stage) { Test-SqFile "$Stage\gps\x3GPS.dll" $script:sqGps.Dll }
function Install-SqGps([string]$Stage, $Shared) {
    if (Test-SqGps $Stage) { return }
    $dir = "$Stage\gps"; $zip = "$dir\gps.zip"; [void][IO.Directory]::CreateDirectory($dir)
    Get-SqFile $script:sqGps.Url $zip $script:sqGps.Size $script:sqGps.Sha 'Better GPS' $Shared
    Expand-SqZip $zip 'Better GPS' $Shared { param($n) if ($n -in 'x3GPS.dll', 'LICENSE.txt') { "$dir\$n" } }
    Remove-Item -LiteralPath $zip -Force
    if (-not (Test-SqGps $Stage)) { throw 'Better GPS did not install completely. An antivirus may have removed it: add the exceptions (Check my PC), then try again.' }
}

# truekeys: a folder with its runtime under the name the game asks for, its key pictures and its bindings.
function Test-SqTrueKeys([string]$Stage) {
    $d = "$Stage\truekeys"
    foreach ($f in @('amd_fidelityfx_loader_xbox.dll', $script:sqTrueKeys.Dll), @('input_icons_truekeys.gfx', $script:sqTrueKeys.IconsSha)) {
        if (-not (Test-Path -LiteralPath "$d\$($f[0])") -or (Get-FileHash -LiteralPath "$d\$($f[0])" -Algorithm SHA256).Hash -ne $f[1]) { return $false }
    }
    return Test-Path -LiteralPath "$d\truekeys.ini"
}
# (Its log on: the launcher reads there whether it worked.)
function Write-SqTrueKeysDefault([string]$To) {
    [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($To))
    [IO.File]::WriteAllText($To, ((([IO.File]::ReadAllLines("$script:sqScripts\truekeys.ini") -join "`r`n") + "`r`n") -replace '(?m)^log = off', 'log = on'), (New-Object Text.UTF8Encoding $false))
}
function Install-SqTrueKeys([string]$Stage, $Shared) {
    if (Test-SqTrueKeys $Stage) { return }
    $dir = "$Stage\truekeys"; $zip = "$dir\truekeys.zip"; [void][IO.Directory]::CreateDirectory($dir)
    Get-SqFile $script:sqTrueKeys.Url $zip $script:sqTrueKeys.Size $script:sqTrueKeys.Sha 'Truekeys' $Shared
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $z = [IO.Compression.ZipFile]::OpenRead($zip); $m = New-Object IO.MemoryStream
    try {
        [IO.Compression.ZipFileExtensions]::ExtractToFile($z.GetEntry('truekeys-0.6.2/truekeys.dll'), "$dir\amd_fidelityfx_loader_xbox.dll", $true)
        [IO.Compression.ZipFileExtensions]::ExtractToFile($z.GetEntry('truekeys-0.6.2/LICENSE.txt'), "$dir\LICENSE.txt", $true)
        $in = $z.GetEntry('truekeys-0.6.2/truekeys.exe').Open(); try { $in.CopyTo($m) } finally { $in.Dispose() }
    } finally { $z.Dispose() }
    $all = $m.ToArray(); $m.Dispose()
    $cut = { param($at) $b = New-Object byte[] $at[1]; [Array]::Copy($all, $at[0], $b, 0, $at[1]); , $b }
    [IO.File]::WriteAllBytes("$dir\input_icons_truekeys.gfx", (& $cut $script:sqTrueKeys.Icons))
    # The player's own bindings stay, also over an uninstall and from before the first install (the Controls tab).
    if (-not (Test-Path -LiteralPath "$dir\truekeys.ini")) {
        $kept = Join-Path (Split-Path -Parent $Stage) 'truekeys.ini'
        if (Test-Path -LiteralPath $kept) { Copy-Item -LiteralPath $kept -Destination "$dir\truekeys.ini" }
        else { Write-SqTrueKeysDefault "$dir\truekeys.ini" }
    }
    Remove-Item -LiteralPath $zip -Force
    if (-not (Test-SqTrueKeys $Stage)) { throw 'Truekeys did not install completely. An antivirus may have removed it: add the exceptions (Check my PC), then try again.' }
}
# What the engine is told with truekeys on: where it is, that its own keyboard half runs (the mouse comes through it, and
# a pad still takes over), and that the button pictures are truekeys'.
function Get-SqTrueKeysEnv([string]$LauncherHome) {
    @{ LARP_TRUEKEYS = Join-Path (Get-SqStage $LauncherHome) 'truekeys'; LARP_CONTROLS = 'auto'; LARP_PROMPTS = 'xbox' }
}


function Test-SqLogos([string]$Stage) {
    $dir = "$Stage\logos"
    if (-not (Test-Path -LiteralPath "$dir\made.txt") -or [IO.File]::ReadAllText("$dir\made.txt") -ne $script:sqLogos.Sha) { return $false }
    foreach ($n in 'models.txt', 'models.bin', 'data\ttdb\vehicles\ttdb_vehicles.ttpf', 'data\ttdb\vehicles\ttdb_vehicles_loose_0_1.ttpf', 'data\ttdb\vehicles\ttdb_vehicles_loose_1_1.ttpf') {
        if (-not (Test-Path -LiteralPath "$dir\$n")) { return $false }
    }
    return $true
}
# The download, and with an engine to do it, the logos made from the player's own game (about a minute).
function Install-SqLogos([string]$GameDir, [string]$Stage, [string]$Engine, $Shared) {
    if (Test-SqLogos $Stage) { return }
    $dir = "$Stage\logos"; [void][IO.Directory]::CreateDirectory($dir)
    $drive = New-Object IO.DriveInfo ([IO.Path]::GetPathRoot($dir))
    if ($drive.AvailableFreeSpace -lt 6GB) { throw "Real logos needs 6 GB free on $($drive.Name) to install (5 GB after)." }
    $pak = "$dir\logos.pak"
    if (-not (Test-Path -LiteralPath $pak) -or (Get-Item -LiteralPath $pak).Length -ne $script:sqLogos.PakSize) {
        $zip = "$dir\logos.zip"
        Get-SqFile $script:sqLogos.Url $zip $script:sqLogos.Size $script:sqLogos.Sha 'Real logos' $Shared
        Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem
        $z = [IO.Compression.ZipFile]::OpenRead($zip)
        try { [IO.Compression.ZipFileExtensions]::ExtractToFile($z.GetEntry($script:sqLogos.Pak), $pak, $true) } finally { $z.Dispose() }
        Remove-Item -LiteralPath $zip -Force
    }
    if (-not $Engine) { return }
    $Shared.message = 'Real logos: making them from your own game files (about a minute, once)'
    $at = $script:sqCars.Game['levels.rpf'] + $script:sqCars.Files['levels.o6tail'] - 2 * $script:sqCars.Trailer
    $psi = New-Object Diagnostics.ProcessStartInfo
    $psi.FileName = $Engine; $psi.Arguments = "real-logos --game `"$GameDir`" --pak `"$pak`" --out `"$dir`" --at $at"
    $psi.UseShellExecute = $false; $psi.CreateNoWindow = $true; $psi.RedirectStandardError = $true
    $p = [Diagnostics.Process]::Start($psi)
    try {
        $why = $p.StandardError.ReadToEndAsync()
        while (-not $p.WaitForExit(300)) { if ($Shared.cancel) { $p.Kill(); $p.WaitForExit(); throw 'Stopped.' } }
        $p.WaitForExit()
        if ($p.ExitCode -ne 0) { throw "Real logos could not be made: $("$($why.Result)".Trim())" }
    } finally { $p.Dispose() }
    [IO.File]::WriteAllText("$dir\made.txt", $script:sqLogos.Sha)
    Remove-Item -LiteralPath $pak -Force
}
# What the engine is told with the logos on: where its copies of the sticker files are (crates/larp-hle files.rs).
# A painted design of the player's own models (the CBR600RR's, in place of the shop's Dinka Racer): own-cars\own-picture.bin says
# which bytes of the game's sticker file change, and where. The engine opens a changed copy as it does for the real logos
# (LARP_REAL_LOGOS): the logos' own copy when those are on, else one of ours. The game's file is only read. With $On false the
# logos' copy gets its bytes back. Returns the folder for the engine, '' without a design.
function Set-SqOwnPicture([string]$Stage, [string]$GameDir, [bool]$On, [bool]$Logos) {
    $src = "$(Get-SqOwnFolder $Stage)\own-picture.bin"; $On = $On -and (Test-Path -LiteralPath $src)
    $r = $null; $name = 'ttdb_vehicles_loose_0_1.ttpf'
    try {
        if ($On) {
            $r = New-Object IO.BinaryReader ([IO.File]::OpenRead($src))
            if ([Text.Encoding]::ASCII.GetString($r.ReadBytes(6)) -ne 'SQPIC1') { throw 'own-picture.bin is damaged.' }
            [void]$r.ReadBytes(2); $name = [Text.Encoding]::ASCII.GetString($r.ReadBytes(64)).TrimEnd([char]0); $size = $r.ReadInt64(); $runs = $r.ReadInt64()
            if ($name -notmatch '^\w+\.ttpf$') { throw 'own-picture.bin is damaged.' }
        }
        $dir = $(if ($Logos) { "$Stage\logos" } else { "$Stage\own-picture" }); $file = "$dir\data\ttdb\vehicles\$name"; $mark = "$file.own"; $old = "$file.old"
        $want = $(if ($On) { (Get-FileHash -LiteralPath $src -Algorithm SHA256).Hash } else { '' }); $has = $(if (Test-Path -LiteralPath $mark) { [IO.File]::ReadAllText($mark) } else { '' })
        if ($Logos -and -not (Test-Path -LiteralPath $file)) { return '' }
        if ($has -and (Test-Path -LiteralPath $file) -and (($want -and $has -eq "$want $((Get-Item -LiteralPath $file).LastWriteTimeUtc.Ticks)") -or (-not $Logos -and -not $On))) { return $(if ($On) { $dir } else { '' }) }
        # What stood there before goes back first: another design, or none.
        if ($Logos -and (Test-Path -LiteralPath $old)) {
            $b = [IO.File]::ReadAllBytes($old); $at = 0; $w = [IO.File]::OpenWrite($file)
            try { while ($at -lt $b.Length) { $w.Position = [BitConverter]::ToInt64($b, $at); $n = [int][BitConverter]::ToInt64($b, $at + 8); $w.Write($b, $at + 16, $n); $at += 16 + $n } } finally { $w.Dispose() }
            Remove-Item -LiteralPath $old, $mark -Force -ErrorAction SilentlyContinue
        }
        if (-not $On) { return '' }
        $game = "$GameDir\data\ttdb\vehicles\$name"
        if (-not $Logos) {
            if ((Get-Item -LiteralPath $game).Length -ne $size) { throw "$name is not the file the design was made for." }
            [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($file)); Remove-Item -LiteralPath $mark -Force -ErrorAction SilentlyContinue
            [IO.File]::Copy($game, $file, $true); (Get-Item -LiteralPath $file).IsReadOnly = $false
        } elseif ((Get-Item -LiteralPath $file).Length -ne $size) { throw "$name is not the file the design was made for." }
        $f = [IO.File]::Open($file, 'Open', 'ReadWrite'); $keep = $(if ($Logos) { [IO.File]::Create($old) })
        try {
            for ($i = 0; $i -lt $runs; $i++) {
                $at = $r.ReadInt64(); $n = $r.ReadInt64(); $b = $r.ReadBytes([int]$n)
                if ($b.Length -ne $n -or $at -lt 0 -or $at + $n -gt $size) { throw 'own-picture.bin is damaged.' }
                if ($keep) { $was = New-Object byte[] $n; $f.Position = $at; [void]$f.Read($was, 0, $n); foreach ($x in [BitConverter]::GetBytes($at), [BitConverter]::GetBytes($n), $was) { $keep.Write($x, 0, $x.Length) } }
                $f.Position = $at; $f.Write($b, 0, $b.Length)
            }
        } finally { $f.Dispose(); if ($keep) { $keep.Dispose() } }
        [IO.File]::WriteAllText($mark, "$want $((Get-Item -LiteralPath $file).LastWriteTimeUtc.Ticks)")
        return $dir
    } finally { if ($r) { $r.Dispose() } }
}
function Get-SqLogosEnv([string]$LauncherHome) { @{ LARP_REAL_LOGOS = Join-Path (Get-SqStage $LauncherHome) 'logos' } }

# Installs what is asked for, beside the window (which stays alive). $Shared.cancel stops it. $Logos: '' without the real
# logos, 'get' to only download them, or the engine that makes them.
function Invoke-SqModSetup([string]$LauncherHome, [string]$GameDir, [bool]$Cars, [string[]]$Mods, [bool]$Refresh, [scriptblock]$Say, [string]$Logos) {
    if (Get-Process squeegta, larp -ErrorAction SilentlyContinue) { throw 'Close the game before changing mods.' }
    $script:sqSetup = [hashtable]::Synchronized(@{ message = 'Checking the mods...'; cancel = $false })
    $worker = [PowerShell]::Create()
    try {
        [void]$worker.AddScript({
            param($Scripts, $Stage, $GameDir, $Cars, $Mods, $Refresh, $Shared, $Logos)
            $ErrorActionPreference = 'Stop'; $ProgressPreference = 'SilentlyContinue'
            [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
            . "$Scripts\..\trainer\Profiles.ps1"
            . "$Scripts\..\trainer\Mods.ps1"
            . "$Scripts\StoryMods.ps1"
            if ($Mods | Where-Object { $_ -in $script:sqViseMods }) { Install-SqPackage $Stage 'VISE' @('vise_core.dll', 'xinput1_4.dll', 'vise-luau.asi') 'Getting VISE, which runs these mods' $Refresh $Shared }
            if ($Mods -contains 'Wheelies') { Install-SqPackage $Stage 'Wheelies' @('TwelveOClock.luau') 'Wheelies: getting Twelve O''Clock' $Refresh $Shared }
            if ($Mods -contains 'CustomRadio') { Install-SqRadio $Stage $Shared }
            if ($Mods -contains 'Emotes') { Install-SqEmotes $Stage $Shared }
            if ($Mods -contains 'TrueKeys') { Install-SqTrueKeys $Stage $Shared }
            if ($Mods -contains 'Homestead') { Install-SqHomestead $Stage $Shared }
            if ($Mods -contains 'ExtendedShops') { Install-SqShops $Stage $Shared }
            if ($Mods -contains 'BetterGps') { Install-SqGps $Stage $Shared }
            if ($Mods -contains 'RealFlorida') { Install-SqFlorida $Stage $Shared }
            if ($Mods -contains 'KneeDown') { Install-SqKnee $Stage $Shared }
            if ($Cars -or $Logos) { Install-SqCars $GameDir $Stage $Shared }
            if ($Logos) { Install-SqLogos $GameDir $Stage $(if ($Logos -ne 'get') { $Logos }) $Shared }
        }).AddArgument((Join-Path $here 'scripts')).AddArgument((Get-SqStage $LauncherHome)).AddArgument($GameDir).AddArgument($Cars).AddArgument($Mods).AddArgument($Refresh).AddArgument($script:sqSetup).AddArgument($Logos)
        $task = $worker.BeginInvoke(); $last = ''
        while (-not $task.IsCompleted) {
            if ($script:sqSetup.message -ne $last) { $last = $script:sqSetup.message; & $Say $last } else { & $Say $last }
            Start-Sleep -Milliseconds 100
        }
        try { [void]$worker.EndInvoke($task) } catch { throw $_.Exception.GetBaseException().Message }
        if ($worker.HadErrors -and $worker.Streams.Error.Count) { throw [string]$worker.Streams.Error[0] }
    } finally { $worker.Dispose(); $script:sqSetup = $null }
}

function Copy-SqNewer([string]$From, [string]$To) {
    $a = Get-Item -LiteralPath $From; $b = Get-Item -LiteralPath $To -ErrorAction SilentlyContinue
    if ($b -and $a.Length -eq $b.Length -and $a.LastWriteTimeUtc -eq $b.LastWriteTimeUtc) { return }
    [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($To))
    Copy-Item -LiteralPath $From -Destination $To -Force
}

# The saves as they are before a session with mods, the newest five kept.
function Backup-SqSaves([string]$Data, [string]$LauncherHome) {
    $saves = Join-Path $Data '7952987A\saves'
    if (-not (Test-Path -LiteralPath $saves)) { return }
    $all = Join-Path $LauncherHome 'save-backups'
    $to = Join-Path $all ('mods-{0:yyyyMMdd-HHmmss}' -f (Get-Date))
    [void][IO.Directory]::CreateDirectory($to)
    Copy-Item -LiteralPath $saves -Destination $to -Recurse -Force
    Get-ChildItem -LiteralPath $all -Directory | Where-Object Name -Match '^mods-\d{8}-\d{6}$' | Sort-Object Name -Descending |
        Select-Object -Skip 5 | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
}

# The engine's folder for a session with mods, holding only what is switched on; returns the program to start.
function Set-SqModSession([string]$LauncherHome, [string]$Engine, [string]$GameDir, [string[]]$Cars, [string[]]$Mods, [bool]$Logos) {
    $stage = Get-SqStage $LauncherHome; $bin = Join-Path $stage 'bin'; $source = Split-Path -Parent $Engine
    [void][IO.Directory]::CreateDirectory($bin)
    # (The same program name: NVIDIA's shader heap setting goes by it.)
    $exe = Join-Path $bin 'squeegta.exe'
    Copy-SqNewer $Engine $exe
    Get-ChildItem -LiteralPath $source -File -Filter *.dll | Where-Object Name -Match '^(msvcp140|vcruntime140(_1)?|SDL3|dxil|dxcompiler)\.dll$' |
        ForEach-Object { Copy-SqNewer $_.FullName (Join-Path $bin $_.Name) }
    if (Test-Path -LiteralPath "$source\D3D12") {
        Get-ChildItem -LiteralPath "$source\D3D12" -File | ForEach-Object { Copy-SqNewer $_.FullName (Join-Path $bin "D3D12\$($_.Name)") }
    }
    $dll = Join-Path $bin 'mods\opensix_lite.dll'
    if ($Cars -or $Logos) {
        Set-SqCarList $GameDir $stage $Cars $Logos $Engine
        $Cars = @(Resolve-SqCrxChoice $stage $Cars)
        # The pack asks for the archives' own dates, which differ from one copy of the game to the next, and for its
        # list's checksum.
        $sum = (Get-FileHash -LiteralPath "$GameDir\mods\opensix-lite.txt" -Algorithm SHA256).Hash
        $raw = { param($hex) $b = New-Object byte[] 32; for ($i = 0; $i -lt 32; $i++) { $b[$i] = [Convert]::ToByte($hex.Substring(2 * $i, 2), 16) }; , $b }
        $list = & $raw $sum
        $tail = $(if (Test-Path -LiteralPath "$stage\cars\own-tail.txt") { ([IO.File]::ReadAllText("$stage\cars\own-tail.txt")).Split(' ') })
        if ($tail -and $tail.Length -ne 3) { Set-SqOwnTail $GameDir $stage; $tail = ([IO.File]::ReadAllText("$stage\cars\own-tail.txt")).Split(' ') }
        $tails = @{ levels = $tail; packs = $(if (Test-Path -LiteralPath "$stage\cars\own-packs-tail.txt") { ([IO.File]::ReadAllText("$stage\cars\own-packs-tail.txt")).Split(' ') }) }
        foreach ($n in 'levels', 'packs') {
            $meta = Join-Path $GameDir "mods\$n.o6meta"
            $date = [BitConverter]::GetBytes((Get-Item -LiteralPath (Join-Path $GameDir "$n.rpf")).LastWriteTimeUtc.ToFileTimeUtc())
            $bytes = [IO.File]::ReadAllBytes($meta)
            if ($bytes.Length -ne 168 -or [Text.Encoding]::ASCII.GetString($bytes, 0, 7) -ne 'O6LITE1') { throw 'Modded cars: its files are damaged. Uninstall mods, then Install.' }
            [Array]::Copy($date, 0, $bytes, 16, 8); [Array]::Copy($list, 0, $bytes, 72, 32)
            # (The tail's size and checksum, when the player's own models are in it.)
            $tail = $tails[$n]
            if ($tail) { [Array]::Copy([BitConverter]::GetBytes([long]$tail[1]), 0, $bytes, 32, 8); [Array]::Copy((& $raw $tail[2]), 0, $bytes, 40, 32) }
            [IO.File]::WriteAllBytes($meta, $bytes)
        }
        if ((Get-FileHash -LiteralPath "$stage\cars\opensix_lite.dll" -Algorithm SHA256).Hash -ne $script:sqCars.Loader) { throw 'Modded cars: its loader was changed. Uninstall mods, then Install.' }
        Copy-SqNewer "$stage\cars\opensix_lite.dll" $dll
    } elseif (Test-Path -LiteralPath $dll) { Remove-Item -LiteralPath $dll -Force }
    $dll = Join-Path $bin 'mods\homestead.dll'
    if ($Mods -contains 'Homestead') {
        if (-not (Test-SqHomestead $stage)) { throw 'Homestead is not complete. Press Install / update on the Mods tab.' }
        Copy-SqNewer "$stage\homestead\homestead.dll" $dll
    } elseif (Test-Path -LiteralPath $dll) { Remove-Item -LiteralPath $dll -Force }
    $dll = Join-Path $bin 'mods\x3GPS.dll'
    if ($Mods -contains 'BetterGps') {
        if (-not (Test-SqGps $stage)) { throw 'Better GPS is not complete. Press Install / update on the Mods tab.' }
        Copy-SqNewer "$stage\gps\x3GPS.dll" $dll
    } elseif (Test-Path -LiteralPath $dll) { Remove-Item -LiteralPath $dll -Force }
    if ($Mods -contains 'TrueKeys' -and -not (Test-SqTrueKeys $stage)) { throw 'Truekeys is not complete. Press Install / update on the Mods tab.' }
    # (The radio before this one, from an older launcher.)
    if (Test-Path -LiteralPath "$bin\mods\vi_radio.dll") { Remove-Item -LiteralPath "$bin\mods\vi_radio.dll" -Force }
    $vise = [bool]@($Mods | Where-Object { $_ -in $script:sqViseMods })
    $payload = { param($id, $file) $r = Get-Content -LiteralPath "$stage\packages\$id\installed.json" -Raw | ConvertFrom-Json; (Get-ChildItem -LiteralPath "$stage\packages\$id\$($r.folder)\payload" -Recurse -File -Filter $file | Select-Object -First 1).DirectoryName }
    foreach ($m in $Mods) { if (-not (& $script:sqMods[$m].Test $stage)) { throw "$($script:sqMods[$m].Name) is not complete. Press Install / update on the Mods tab." } }
    if ($vise) {
        $from = & $payload 'VISE' 'vise_core.dll'
        if (-not $from) { throw 'VISE is not complete. Press Install / update on the Mods tab.' }
        # VISE without its file-override plugin (only Real Florida uses it), its own
        # trainer menu and its keyboard setup.
        foreach ($f in Get-ChildItem -LiteralPath $from -Recurse -File) {
            $rel = $f.FullName.Substring($from.Length + 1)
            if ($rel -match '^(xinput1_4\.dll|vise_core\.dll|vise-bundle\.json|profiles\\.*|plugins\\vise-(luau|textures)\.asi|scripts\\(lib|stdlib)\\.*)$') { Copy-SqNewer $f.FullName (Join-Path $bin $rel) }
        }
        if ($Mods -contains 'RealFlorida') { Copy-SqNewer "$from\plugins\vise-vfs.asi" (Join-Path $bin 'plugins\vise-vfs.asi') } elseif (Test-Path -LiteralPath "$bin\plugins\vise-vfs.asi") { Remove-Item -LiteralPath "$bin\plugins\vise-vfs.asi" -Force }
        # (VISE's own, for Better GPS alone.)
        if ($Mods -contains 'BetterGps') { Copy-SqNewer "$from\ViceHook.dll" (Join-Path $bin 'ViceHook.dll') } elseif (Test-Path -LiteralPath "$bin\ViceHook.dll") { Remove-Item -LiteralPath "$bin\ViceHook.dll" -Force }
        # enable_luau_watch: without it VISE loads no script at all (12-25: Wheelies never ran). enable_save_blob: VISE can keep scripts' data inside the story's saves. Only for Extended shops, which keeps there what each save bought.
        [IO.File]::WriteAllText((Join-Path $bin 'vise.ini'), "[vise]`r`ntick_hz = 60`r`ngame_tick = frame`r`nlog_level = info`r`nenable_save_blob = $(if ($Mods -contains 'ExtendedShops') { 'true' } else { 'false' })`r`nenable_luau_watch = true`r`nupdate_reminder = false`r`n", [Text.Encoding]::ASCII)
    } else {
        foreach ($n in 'xinput1_4.dll', 'vise_core.dll', 'ViceHook.dll') { if (Test-Path -LiteralPath "$bin\$n") { Remove-Item -LiteralPath "$bin\$n" -Force } }
    }
    Set-SqFlorida $stage ($Mods -contains 'RealFlorida') $Logos
    Set-SqCarNames $stage $Cars $Logos $vise
    # What hits the CR-X (it only reads and writes to vise.log): there while VISE runs and the CR-X is picked.
    $hits = Join-Path $stage 'bin\scripts\squeegta_car_hits.luau'
    if ($vise -and @($Cars -like 'blista2=own.*')) { Copy-SqNewer "$script:sqScripts\car-hit-log.luau" $hits }
    elseif (Test-Path -LiteralPath $hits) { Remove-Item -LiteralPath $hits -Force }
    # Retire only the old CR-X callbacks left in a persistent stage.
    foreach ($version in 16..20) {
        $obsolete = Join-Path $stage "bin\scripts\squeegta_crx$version.luau"
        if (Test-Path -LiteralPath $obsolete -PathType Leaf) { Remove-Item -LiteralPath $obsolete -ErrorAction Stop }
    }
    # (An older launcher's: the seats' height is the car file's own now.)
    Remove-Item -LiteralPath "$stage\bin\scripts\squeegta_car_seats.luau" -Force -ErrorAction SilentlyContinue
    Save-SqKneeSettings $stage
    # What starts each of them: there while its switch is on. (Their data stays: nothing else reads it.)
    $starts = [ordered]@{
        Wheelies = @($(if ($Mods -contains 'Wheelies') { "$(& $payload 'Wheelies' 'TwelveOClock.luau')\TwelveOClock.luau" }), 'scripts\TwelveOClock.luau')
        CustomRadio = @("$stage\radio\gta6-custom-radio.asi", 'plugins\gta6-custom-radio.asi')
        Dashboard = @("$script:sqScripts\dashboard\painel_carro.luau", 'scripts\painel_carro.luau')
        Emotes = @("$stage\emotes\vi_emotes.luau", 'scripts\vi_emotes.luau', "$stage\emotes\vi-emotes-pose.asi", 'plugins\vi-emotes-pose.asi')
        ExtendedShops = @("$stage\shops\ExtendedShops.asi", 'plugins\ExtendedShops.asi', "$stage\shops\ExtendedShops_pause_icon.luau", 'scripts\ExtendedShops_pause_icon.luau')
        KneeDown = @((Get-SqKneeFile $stage), "scripts\$($script:sqKnee.File)")
    }
    foreach ($m in $starts.Keys) {
        for ($i = 0; $i -lt $starts[$m].Count; $i += 2) {
            $to = Join-Path $bin $starts[$m][$i + 1]
            if ($Mods -contains $m) { Copy-SqNewer $starts[$m][$i] $to } elseif (Test-Path -LiteralPath $to) { Remove-Item -LiteralPath $to -Force }
        }
    }
    if ($Mods -contains 'KneeDown') { Repair-SqKnee $stage }
    if ($Mods -contains 'ExtendedShops') { Set-SqShopsSettings $stage $GameDir }
    if ($Mods -contains 'Wheelies') {
        $from = & $payload 'Wheelies' 'TwelveOClock.luau'
        foreach ($f in Get-ChildItem -LiteralPath $from -Recurse -File -Filter *.luau) { Copy-SqNewer $f.FullName (Join-Path $bin "scripts\$($f.FullName.Substring($from.Length + 1))") }
    }
    if ($Mods -contains 'Dashboard') { foreach ($f in Get-ChildItem -LiteralPath "$script:sqScripts\dashboard\painel_carro" -File) { Copy-SqNewer $f.FullName (Join-Path $bin "scripts\painel_carro\$($f.Name)") } }
    if ($Mods -contains 'Emotes') {
        # Party mode as its author has it moves up to 500 people within 500 m, which costs the processor a lot: 40 within 60 m
        # to begin with. Written once; the player's changes stay.
        $f = Join-Path $bin 'scripts\.data\vi_emotes.json'
        if (-not (Test-Path -LiteralPath $f)) { [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($f)); [IO.File]::WriteAllText($f, '{"settings":{"version":15,"sync_max":40,"sync_radius":60}}', [Text.Encoding]::ASCII) }
    }
    return $exe
}

# For Start-Game: the engine to start. Unchanged with no mod on.
function Use-SqMods($s, [string]$LauncherHome, [string]$Engine, [string]$Game, [string]$Data, [scriptblock]$Say) {
    if ($s.VisfSolo -eq '1') {
        & $Say 'Preparing the standalone VISF session...'
        return Start-SqVisfSession $LauncherHome $Engine $Data
    }
    $cars = Test-SqCarsOn $s; $logos = Test-SqLogosOn $s; $mods = @(Get-SqModsOn $s)
    if (-not $cars -and -not $logos -and -not $mods) { return $Engine }
    $gameDir = Split-Path -Parent $Game; $stage = Get-SqStage $LauncherHome
    try {
        $needCars = ($cars -or $logos) -and -not (Test-SqCars $gameDir $stage)
        $needLogos = $logos -and -not (Test-SqLogos $stage)
        $need = @($mods | Where-Object { -not (& $script:sqMods[$_].Test $stage) })
        if ($needCars -or $needLogos -or $need) { Invoke-SqModSetup $LauncherHome $gameDir $needCars $need $false $Say $(if ($needLogos) { $Engine }) }
        & $Say 'Setting up the mods for this session...'
        $exe = Set-SqModSession $LauncherHome $Engine $gameDir $(if ($cars) { Get-SqCarPicks $s.CarPicks }) $mods $logos
        if ($cars) {
            $resolved = @(Resolve-SqCrxChoice $stage (Get-SqCarPicks $s.CarPicks))
            $car = Get-SqOwnCars $stage | Where-Object { $_.Id -eq 'blista2' -and "blista2=own.$($_.Key)" -in $resolved } | Select-Object -First 1
            if ($car) { & $Say "Story Cars loaded $($car.Name)" }
        }
        Backup-SqSaves $Data $LauncherHome
        return $exe
    } catch { throw "Mods: $($_.Exception.Message) (Or turn it off on the Mods or Cars tab to play without.)" }
}

# Apply the requested camera preferences once, after the session script is staged.
# Subsequent edits to the script or the F10 FOV setting are kept.
function Set-SqKneeComfortOnce([string]$Stage, [string]$Data) {
    $marker = Join-Path $Stage 'kneedown\comfort-v1.applied'
    if (Test-Path -LiteralPath $marker) { return }
    $files = @((Get-SqKneeFile $Stage), (Join-Path $Stage "bin\scripts\$($script:sqKnee.File)"))
    $updates = @{}
    foreach ($file in $files) {
        $text = [IO.File]::ReadAllText($file)
        foreach ($entry in @(@('SPEED_WOBBLE', '0.0'), @('WIND_PRESSURE', '0.25'))) {
            $pattern = '(?m)^(local[ \t]+' + $entry[0] + '[ \t]*=[ \t]*)[0-9.]+'
            if ([regex]::Matches($text, $pattern).Count -ne 1) { throw "Knee Down setting not found: $($entry[0])" }
            $text = [regex]::Replace($text, $pattern, '${1}' + $entry[1])
        }
        $updates[$file] = $text
    }
    foreach ($file in $files) {
        [IO.File]::WriteAllText($file, $updates[$file])
    }
    # Both copies have the same time so Save-SqKneeSettings will only copy future user edits.
    $time = [DateTime]::UtcNow
    foreach ($file in $files) { [IO.File]::SetLastWriteTimeUtc($file, $time) }
    Set-KeyLines (Join-Path $Data '7952987A\settings.ini') 'picture' @{ fov_first_vehicle = '110' }
    [IO.File]::WriteAllText($marker, 'Applied speed wobble 0, wind 0.25, vehicle FOV 110.')
}

# Twelve O'Clock does not own a camera FOV: it shares the engine's first-person vehicle view
# with Knee Down. Migrate the previous 105-degree preference once, then leave F10 choices alone.
function Set-SqMotorcycleFovOnce([string]$Stage, [string]$Data) {
    $marker = Join-Path $Stage 'motorcycle-fov.applied'
    if (Test-Path -LiteralPath $marker) { return }
    $file = Join-Path $Data '7952987A\settings.ini'
    $value = ''; $section = ''
    if (Test-Path -LiteralPath $file) {
        foreach ($line in [IO.File]::ReadAllLines($file)) {
            if ($line -match '^\s*\[([^\]]+)\]') { $section = $Matches[1] }
            elseif ($section -eq 'picture' -and $line -match '^\s*fov_first_vehicle\s*=\s*([^;#]*?)\s*(?:[;#].*)? '' when none was on.
function Get-SqModResult($Run, [string]$LauncherHome, [string]$GameDir) {
    if ($Run.Settings.VisfSolo -eq '1') { return 'VISF standalone session. Other story mods were paused.' }
    $on = @(); if (Test-SqCarsOn $Run.Settings) { $on += 'Modded cars' }; if (Test-SqLogosOn $Run.Settings) { $on += 'Real logos' }; foreach ($m in Get-SqModsOn $Run.Settings) { $on += $script:sqMods[$m].Name }
    if (-not $on -or $Run.Engine -ne 'squeegeeta') { return '' }
    $bin = Join-Path (Get-SqStage $LauncherHome) 'bin'; $say = @()
    $what = @($on | Where-Object { $_ -in 'Modded cars', 'Real logos' }) -join ' and '
    if ($what) {
        $log = Get-SqCarsLog $LauncherHome $GameDir $Run.Started
        $text = $(if ($log) { Get-Content -LiteralPath $log -Raw } else { '' })
        if ($text -match 'Lite: packs active') { $say += "$what worked." }
        elseif ($text -match 'leaving [a-z ]*stock') { $say += "$what did not start: the game used its own cars." }
        elseif (-not $text) { $say += "$what left no log." }
    }
    $log = Get-Item -LiteralPath (Join-Path $bin 'vise.log') -ErrorAction SilentlyContinue
    $vise = $(if ($log -and $log.LastWriteTime -ge $Run.Started) { Get-Content -LiteralPath $log.FullName -Raw } else { '' })
    # What each of VISE's writes there once it runs.
    $ready = [ordered]@{ Wheelies = 'Twelve O''Clock [\d.]+ \| ready'; CustomRadio = "loaded plugin 'gta6-custom-radio\.asi'"; Dashboard = '\[dashboard\] ready'; Emotes = 'vi-emotes-pose: ready'; ExtendedShops = "loaded plugin 'ExtendedShops"; KneeDown = 'bike_camera: loaded'; RealFlorida = '\[RealBrandsVI\] v[\d.]+ .* loaded' }
    foreach ($m in $ready.Keys) { if ($Run.Settings.$m -eq '1') { $say += "$($script:sqMods[$m].Name) $(if ($vise -match $ready[$m]) { 'worked.' } else { 'did not start.' })" } }
    if ($Run.Settings.Homestead -eq '1') {
        $log = Get-Item -LiteralPath (Join-Path $bin 'mods\Homestead\homestead.log') -ErrorAction SilentlyContinue
        $text = $(if ($log -and $log.LastWriteTime -ge $Run.Started) { (Get-Content -LiteralPath $log.FullName -Raw) -replace '(?s)^.*(?=loaded into process )' })
        if ($text -match 'Homestead stopped: ([^\r\n]+)') { $say += "Homestead stopped: $($Matches[1])" }
        elseif ($text -match 'loaded into process ') { $say += 'Homestead worked.' } else { $say += 'Homestead did not start.' }
    }
    if ($Run.Settings.BetterGps -eq '1') {
        $log = Get-Item -LiteralPath (Join-Path $bin 'mods\x3gps.log') -ErrorAction SilentlyContinue
        $text = $(if ($log -and $log.LastWriteTime -ge $Run.Started) { Get-Content -LiteralPath $log.FullName -Raw } else { '' })
        $say += "Better GPS $(if ($text -match 'improving waypoint routes') { 'worked.' } else { 'did not start.' })"
    }
    if ($Run.Settings.TrueKeys -eq '1') {
        # (Written each time it reads its bindings, a few seconds into the game.)
        $f = Get-Item -LiteralPath (Join-Path (Get-SqStage $LauncherHome) 'truekeys\truekeys-status.txt') -ErrorAction SilentlyContinue
        $text = $(if ($f -and $f.LastWriteTime -ge $Run.Started) { Get-Content -LiteralPath $f.FullName -Raw } else { '' })
        if ($text -match '(?m)^problems 0\b') { $say += 'Truekeys worked.' }
        elseif ($text -match '(?m)^note ([^\r\n]+)') { $say += "Truekeys ran, but could not read a line of its bindings: $($Matches[1])" }
        else { $say += 'Truekeys did not start.' }
    }
    $exit = 0; try { $exit = $Run.Larp.ExitCode } catch { }
    if ($exit) { $say = @("The game stopped with an error, with $($on -join ' and ') on: try it with them off (Mods tab).") + $say }
    return ($say -join ' ')
}
function Get-SqCarsLog([string]$LauncherHome, [string]$GameDir, $Since) {
    $stage = Get-SqStage $LauncherHome
    foreach ($d in "$stage\logs", "$stage\bin\logs", "$stage\bin\mods\logs", "$stage\bin", "$stage\bin\mods", $stage, "$GameDir\logs", $GameDir) {
        $f = Get-Item -LiteralPath (Join-Path $d 'opensix-mods.log') -ErrorAction SilentlyContinue
        if ($f -and $f.LastWriteTime -ge $Since) { return $f.FullName }
    }
}

# Everything the Mods tab installed, taken out: the pack's six files in game\mods (nothing else there) and the session's folder.
function Remove-SqMods([string]$LauncherHome, [string]$GameDir) {
    if (Get-Process squeegta, larp -ErrorAction SilentlyContinue) { throw 'Close the game before removing mods.' }
    $mods = Join-Path $GameDir 'mods'; $stage = Get-SqStage $LauncherHome
    # (Only a pack this launcher put there: its loader's copy says so.)
    if (Test-Path -LiteralPath "$stage\cars") {
        foreach ($n in @($script:sqCars.Files.Keys) + 'levels.pack') { if (Test-Path -LiteralPath "$mods\$n") { Remove-Item -LiteralPath "$mods\$n" -Force } }
        if ((Test-Path -LiteralPath $mods) -and -not (Get-ChildItem -LiteralPath $mods -Force)) { Remove-Item -LiteralPath $mods -Force }
    }
    $keys = "$stage\truekeys\truekeys.ini"
    if (Test-Path -LiteralPath $keys) { Copy-Item -LiteralPath $keys -Destination (Join-Path $LauncherHome 'truekeys.ini') -Force }
    # The radio's songs, links and settings stay (what it fetched by itself does not).
    $radio = Get-SqRadioFolder $stage; $kept = Join-Path $LauncherHome 'custom-radio'
    if ((Test-Path -LiteralPath $radio) -and -not (Test-Path -LiteralPath $kept)) {
        foreach ($n in 'cache', 'tools') { if (Test-Path -LiteralPath "$radio\$n") { Remove-Item -LiteralPath "$radio\$n" -Recurse -Force } }
        Move-Item -LiteralPath $radio -Destination $kept
    }
    # Extended shops: its settings and the record of what was bought.
    $shops = Get-SqShopsFolder $stage; $kept = Join-Path $LauncherHome 'extended-shops'
    if (Test-Path -LiteralPath $shops) {
        [void][IO.Directory]::CreateDirectory($kept)
        foreach ($n in 'ExtendedShops.ini', 'data') { if (Test-Path -LiteralPath "$shops\$n") { Copy-Item -LiteralPath "$shops\$n" -Destination $kept -Recurse -Force } }
    }
    if (Test-Path -LiteralPath $stage) { Remove-Item -LiteralPath $stage -Recurse -Force }
}

# ---- The Mods tab (on the page New-Page made)
. (Join-Path $PSScriptRoot 'VisfSession.ps1')
. (Join-Path $PSScriptRoot 'ModsView.ps1')
function Add-SqModsPage($Settings) {
    Add-SqModLibrary $Settings
    $remove=$script:sqRemove
    Show-SqModState
    $script:modInstall.Add_Click({
        if ($script:sqSetup) { $script:sqSetup.cancel = $true; return }
        if ($script:run) { & $say 'Close the game before changing mods.'; return }
        $s = Get-Chosen; Save-Settings $s
        if ($s.VisfSolo -eq '1') {
            try {
                & $say 'Checking the local VISF release...'
                Install-SqVisf (Get-SqStage $home_)
                & $say 'VISF is installed. Press Play.'
            } catch { & $say $_.Exception.Message } finally { Update-SqModSummary }
            return
        }
        $mods = @(Get-SqModsOn $s)
        if (-not (Test-SqCarsOn $s) -and -not (Test-SqLogosOn $s) -and -not $mods) { & $say 'Turn a mod on first, or pick a car on the Cars tab.'; return }
        $script:modInstall.Text = 'Stop'
        try {
            Invoke-SqModSetup $home_ (Split-Path -Parent (Get-GameExe)) (Test-SqCarsOn $s) $mods $true $say $(if (Test-SqLogosOn $s) { 'get' })
            & $say 'The mods are installed. Press Play.'
        } catch { & $say "Mods: $($_.Exception.Message)" }
        finally { $script:modInstall.Text = 'Install / update'; Show-SqModState }
    })
    $remove.Add_Click({
        if ($script:sqSetup -or $script:run) { & $say 'Close the game, or stop the download, first.'; return }
        $answer = [System.Windows.Forms.MessageBox]::Show("Uninstall all story mods, including VISF and the Cars tab downloads? The original VISF ZIP stays in Downloads.`n`nYour saves, Homestead's homes beside them, your radio's songs and links, your Truekeys keys and the game's own files stay.", 'Uninstall mods', 'YesNo', 'Question')
        if ($answer -ne 'Yes') { return }
        try {
            Remove-SqMods $home_ (Split-Path -Parent (Get-GameExe))
            $script:sqSession.SelectedIndex=0
            $script:modCars.SelectedIndex = 0; $script:modLogos.SelectedIndex = 0; foreach ($c in $script:modSwitch.Values) { $c.SelectedIndex = 0 }
            Save-Settings (Get-Chosen)
            & $say 'The mods are gone. Play is the normal game.'
        } catch { & $say "Mods: $($_.Exception.Message)" }
        Show-SqModState
    })
    # Closing the window ends a download (it goes on from there next time).
    $form.Add_FormClosing({ if ($script:sqSetup) { $script:sqSetup.cancel = $true } })
}

# ---- The Cars tab: a page per kind, each car by its name in the game with what it can be.
# Local upgrade only. No models or executable content are downloaded.
function Install-SqCrx91([string]$LauncherHome, [string]$Source) {
    $ErrorActionPreference = 'Stop'
    $live = Join-Path $LauncherHome 'own-cars'
    $backup = Join-Path $LauncherHome 'own-cars-before-crx91'
    if ((Test-Path -LiteralPath $backup) -or !(Test-Path -LiteralPath "$Source\own.bin")) { return }
    $old = @{
        'own-cars.txt' = '8C49FF18E225A1DFCE8025DF5C4348E338D8AC8532FA1EB79A8EB1DA1452AC40'
        'own-names.txt' = '4294AF40A348A98AE2B814713330E0701A2E200BFD303DD5128C12CF4DBC575A'
        'own-packs.bin' = 'E4EB057500072EBADFABB2BC963DDBA00E5801789669448555BB0F21CCA2949E'
        'own-packs.txt' = 'DB20C09FDBC6CFEE0442D1A4B589560ED8253535F45289FB2E08796ACBEF5380'
        'own-seats.txt' = 'E3B0C44298FC1C149AFBF4C8996FB92427AE41E4649B934CA495991B7852B855'
        'own.bin' = 'ECC0C4F533834A194261243E5F5BB8F369D4E215B1D7DF2C04E38AFC49C8D3D0'
    }
    $new = @{
        'own-cars.txt' = '59EB7E6FF4E5DEF73D842C5DFABDED43CB0EE4B2AEBB8EB7C7BA3D809E5AFF37'
        'own-names.txt' = '2DB76461E09CE1E5A6C517C65497C3027BA08C3CD4A14903A397C399A83FC99F'
        'own-packs.bin' = 'B7BDAA4EA6C1DAA64BD822B4ED250B44F37285901E78B617E8F2E892606C3F30'
        'own-packs.txt' = '775FA9C34ECE77F7E6505A8D95A4A91578D041B479B7447C6A445C2A9D698CC7'
        'own-seats.txt' = 'E3B0C44298FC1C149AFBF4C8996FB92427AE41E4649B934CA495991B7852B855'
        'own.bin' = '8B2C83216B8E16D6197C0099D7880F4A547D88C8A687AE9A6B386A9968365E33'
    }
    function Check-Pack($dir,$expected) {
        foreach ($file in $expected.Keys) {
            if ((Get-FileHash -LiteralPath (Join-Path $dir $file) -Algorithm SHA256).Hash -ne $expected[$file]) {
                throw "Unexpected $file in $dir. The upgrade requires the original own-17 and CR-X V2 packs."
            }
        }
    }
    if (Get-Process squeegta,larp,game_scarlett_master -ErrorAction SilentlyContinue) { return }
    if ([Windows.Forms.MessageBox]::Show("Install the local 1991 Honda CR-X Si V2 pack? This replaces the 1988 option and backs up the current pack. Choose No to keep it and ask again next launch.",'CR-X V2','YesNo','Question') -ne 'Yes') { return }
    Check-Pack $live $old
    $temp = Join-Path $LauncherHome ('crx91-' + [guid]::NewGuid())
    [void][IO.Directory]::CreateDirectory($temp)
    try {
        foreach ($file in $new.Keys) { [IO.File]::Copy((Join-Path $Source $file),(Join-Path $temp $file)) }
        Check-Pack $temp $new
        if (Get-Process squeegta,larp,game_scarlett_master -ErrorAction SilentlyContinue) { throw 'Close the game before installing CR-X V2.' }
        [IO.Directory]::Move($live,$backup)
        try { [IO.Directory]::Move($temp,$live) }
        catch { [IO.Directory]::Move($backup,$live); throw }
    } finally {
        if ([IO.Directory]::Exists($temp)) {
            foreach ($file in $new.Keys) { [IO.File]::Delete((Join-Path $temp $file)) }
            [IO.Directory]::Delete($temp)
        }
    }
}

function Add-SqCarsPage($Settings) {
    try {
        . (Join-Path $here 'scripts\CrxV3.ps1')
        Install-SqCrxV3 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V3\pack3')
    } catch { [void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'CR-X V3 installation failed') }
    try {
        . (Join-Path $here 'scripts\CrxV4.ps1')
        Install-SqCrxV4 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V4\pack4')
    } catch { [void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'CR-X V4 installation failed') }
    try {
        . (Join-Path $here 'scripts\CrxV5.ps1')
        Install-SqCrxV5 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V5\pack5')
    } catch { [void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'CR-X V5 installation failed') }
    try {
        . (Join-Path $here 'scripts\CrxV6.ps1')
        Install-SqCrxV6 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V6\pack6')
    } catch { [void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'CR-X V6 installation failed') }
    try {
        . (Join-Path $here 'scripts\CrxV8.ps1')
        Install-SqCrxV8 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V8\pack8')
    } catch { [void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'CR-X V8 installation failed') }
    try {
        . (Join-Path $here 'scripts\CrxV9.ps1')
        Install-SqCrxV9 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V9\pack9')
    } catch { [void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'CR-X V9 installation failed') }
    try {
        . (Join-Path $here 'scripts\CrxV10.ps1')
        Install-SqCrxV10 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V10\pack10')
    } catch { [void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'CR-X V10 installation failed') }
    try {
        . (Join-Path $here 'scripts\CrxV11.ps1')
        Install-SqCrxV11 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V11\pack11')
    } catch { [void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'CR-X V11 installation failed') }
    try {
        . (Join-Path $here 'scripts\CrxV12.ps1')
        Install-SqCrxV12 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V12\pack12')
    } catch { [void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'CR-X V12 installation failed') }
    try {
        . (Join-Path $here 'scripts\CrxV13.ps1')
        Install-SqCrxV13 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V13\pack13')
    } catch { [void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'CR-X V13 installation failed') }
    try {
        . (Join-Path $here 'scripts\CrxV14.ps1')
        Install-SqCrxV14 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V14\pack14')
    } catch { [void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'CR-X V14 installation failed') }
    try {
        . (Join-Path $here 'scripts\CrxV15.ps1')
        Install-SqCrxV15 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V15\pack15')
    } catch { [void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'CR-X V15 installation failed') }
    try {
        . (Join-Path $here 'scripts\CrxV16.ps1')
        Install-SqCrxV16 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V16\pack16')
    } catch { [void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'CR-X V16 installation failed') }
    try {
        . (Join-Path $here 'scripts\CrxV17.ps1')
        Install-SqCrxV17 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V17\pack17')
    } catch { [void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'CR-X V17 installation failed') }
    try {
        . (Join-Path $here 'scripts\CrxV18.ps1')
        Install-SqCrxV18 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V18\pack18')
    } catch { [void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'CR-X V18 installation failed') }
    try {
        . (Join-Path $here 'scripts\CrxV19.ps1')
        Install-SqCrxV19 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V19\pack19')
    } catch { [void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'CR-X V19 installation failed') }
    try {
        . (Join-Path $here 'scripts\CrxV20.ps1')
        Install-SqCrxV20 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V20\pack20')
        Install-SqCrxV21 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V21\pack21')
        Install-SqCrxV22 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V22\pack22')
        Install-SqCrxV23 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V23\pack23')
        Install-SqCrxV24 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V24\pack24')
        Install-SqCrxV25 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V25\pack25')
        Install-SqCrxV26 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V26\pack26')
        Install-SqCrxV27 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V27\pack27')
        Install-SqCrxV28 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V28\pack28')
        Install-SqCrxV29 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V29\pack29')
    } catch { [void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'CR-X V20/V21/V22/V23/V24/V25/V26/V27/V28/V29 installation failed') }
    try {
        . (Join-Path $here 'scripts\CrxLocal.ps1')
        Install-SqCrxLocal $home_
    } catch { [void][Windows.Forms.MessageBox]::Show($_.Exception.Message, 'CR-X update failed') }
    # Retire only the old CR-X callbacks left in a persistent stage.
    foreach ($version in 16..20) {
        $obsolete = Join-Path (Get-SqStage $home_) "bin\scripts\squeegta_crx$version.luau"
        if (Test-Path -LiteralPath $obsolete -PathType Leaf) { Remove-Item -LiteralPath $obsolete -ErrorAction Stop }
    }
    $source91 = Join-Path $env:USERPROFILE 'Documents\Codex\2026-12-20\new-chat\crx91\pack2'
    try { Install-SqCrx91 $home_ $source91 }
    catch { [void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'CR-X V2 installation failed') }

    $outer = $script:page; $outer.AutoScroll = $false
    $labelW = 150   # (Add-Row's, narrower here: the real cars' names are long.)
    $picks = @(Resolve-SqCrxChoice (Get-SqStage $home_) (Get-SqCarPicks $Settings.CarPicks)); $own = @(Get-SqOwnCars (Get-SqStage $home_))
    $table = @(Get-SqCarTable)
    $kinds = New-Object SqTabs; $kinds.Dock = 'Fill'
    $bar = New-Object System.Windows.Forms.Panel; $bar.Dock = 'Top'; $bar.Height = 84; $bar.BackColor = $pageBack
    $outer.Controls.Add($kinds); $outer.Controls.Add($bar)
    $l = New-Object System.Windows.Forms.Label
    $l.Text = 'Modded cars'; $l.Font = $headFont; $l.ForeColor = $accent; $l.AutoSize = $true; $l.Location = New-Object System.Drawing.Point(16, 14)
    $script:modCars = New-Combo @((Item 'Off: the game''s own cars' '0'), (Item 'On: my picks below' '1')) $Settings.RealCars
    $script:modCars.Width = 210; $script:modCars.Location = New-Object System.Drawing.Point(140, 11)
    $ll = New-Object System.Windows.Forms.Label
    $ll.Text = 'Real logos'; $ll.Font = $headFont; $ll.ForeColor = $accent; $ll.AutoSize = $true; $ll.Location = New-Object System.Drawing.Point(16, 50)
    $script:modLogos = New-Combo @((Item 'Off: the game''s own badges' '0'), (Item 'On: cars left on Default' '1')) $Settings.RealLogos
    $script:modLogos.Width = 210; $script:modLogos.Location = New-Object System.Drawing.Point(140, 47)
    $ln = New-Object System.Windows.Forms.Label
    $ln.Text = 'Real makers'' badges on the game''s own cars. Modded ones are left alone.'; $ln.ForeColor = $muted; $ln.AutoSize = $true; $ln.Location = New-Object System.Drawing.Point(366, 51)
    foreach ($c in $ll, $script:modLogos) {
        $c.Tag = [string[]]@('Real logos', "The makers' own badges and stickers on every vehicle left on Default below, also with Modded cars off. By robin00795, 1.9. Names in menus stay the game's. Motorcycles take their badges from pictures all vehicles share. The first Play with it on downloads 0.3 GB, makes the logos from your own game files in about a minute and uses 5 GB of disk. It needs the modded cars' files too (3.6 GB, once).")
        $c.Add_MouseEnter($showAbout)
    }
    $script:modCarCount = New-Object System.Windows.Forms.Label
    $script:modCarCount.ForeColor = $muted; $script:modCarCount.AutoSize = $true; $script:modCarCount.Location = New-Object System.Drawing.Point(366, 15)
    $none = New-Object System.Windows.Forms.Button
    $none.Text = 'All back to default'; $none.Width = 170; $none.Height = 29; $none.Location = New-Object System.Drawing.Point(666, 10)
    foreach ($c in $l, $script:modCars) {
        $c.Tag = [string[]]@('Modded cars', "Off keeps your picks but plays with the game's own cars. The first Play with a pick downloads the car loader and its data (3.6 GB, once). If a car looks wrong, set it back to Default.")
        $c.Add_MouseEnter($showAbout)
    }
    $bar.Controls.AddRange(@($l, $script:modCars, $script:modCarCount, $none, $ll, $script:modLogos, $ln))
    $script:modCarPicks = [ordered]@{}
    foreach ($kind in $table | Select-Object -ExpandProperty Kind -Unique) {
        $p = New-Object System.Windows.Forms.TabPage
        $p.Text = $kind; $p.BackColor = $pageBack; $p.AutoScroll = $true
        [void]$kinds.TabPages.Add($p)
        $script:page = $p; $script:colY = @(14, 14)
        $cars = @($table | Where-Object Kind -eq $kind); $half = [Math]::Ceiling($cars.Count / 2)
        for ($i = 0; $i -lt $cars.Count; $i++) {
            $c = $cars[$i]; $script:col = [int]($i -ge $half)
            $items = @(Item 'Default' ''); $more = ''
            foreach ($o in $own | Where-Object Id -eq $c.Id | Sort-Object Key -Unique) { $items += Item $o.Name "own.$($o.Key)"; $more += " $($o.Name) is a model added on this PC." }
            if (-not $more) { $more = ' Nothing else is added for it yet.' }
            $now = "$(@($picks | Where-Object { $_ -like "$($c.Id)=*" }) -replace '^\w+=')"
            if ($now -like 'own.*' -and $now -notin @($items | ForEach-Object Value)) { $now = '' }
            $script:modCarPicks[$c.Id] = Add-Choice $c.Name $items "$now" "Default is the game's own $($c.Name).$more The choice changes every one of them in the city, from the next Play."
        }
    }
    $script:page = $outer
    foreach ($c in $script:modCarPicks.Values) {
        # (Picking a car is asking for it: the switch goes on by itself.)
        $c.Add_SelectedIndexChanged({ if ($this.SelectedItem.Value -and -not $script:modCarsQuiet) { $script:modCars.SelectedIndex = 1 }; Show-SqCarCount })
    }
    $none.Add_Click({
        $script:modCarsQuiet = $true
        try { foreach ($c in $script:modCarPicks.Values) { $c.SelectedIndex = 0 } } finally { $script:modCarsQuiet = $false }
        Show-SqCarCount
    })
    Show-SqCarCount
}
function Get-SqCarChoice { @($script:modCarPicks.Keys | Where-Object { $script:modCarPicks[$_].SelectedItem.Value } | ForEach-Object { "$_=$($script:modCarPicks[$_].SelectedItem.Value)" }) -join ',' }
function Show-SqCarCount {
    if ($script:modCarsQuiet) { return }
    $n = @($script:modCarPicks.Values | Where-Object { $_.SelectedItem.Value }).Count
    $script:modCarCount.Text = $(if ($n) { "$n of $($script:modCarPicks.Count) modded" } else { 'Nothing picked: all default' })
}

function Show-SqModState {
    # (Without Get-GameExe's file picker: this runs as the window opens.)
    $game = @((Get-Content -LiteralPath (Join-Path $here 'game-path.txt') -ErrorAction SilentlyContinue | Select-Object -First 1), 'D:\GTA6\game_scarlett_master.exe') |
        Where-Object { $_ -and (Test-Path -LiteralPath $_) } | Select-Object -First 1
    $cars = $false; try { if ($game) { $cars = Test-SqCars (Split-Path -Parent $game) (Get-SqStage $home_) } } catch { }
    $word = { param($b) if ($b) { 'installed' } else { 'not installed' } }
    $logos = $false; try { $logos = Test-SqLogos (Get-SqStage $home_) } catch { }

    foreach ($id in $script:sqBadges.Keys) {
        $there=$false
        try { $there=& $script:sqMods[$id].Test (Get-SqStage $home_) } catch {}
        $badge=$script:sqBadges[$id]
        $badge.Text=if ($there) {'Installed'} elseif ($id -eq 'KneeDown') {'Local ZIP'} else {'Not installed'}
        $badge.ForeColor=if ($there) {[SqSkin]::Teal} else {[SqSkin]::Muted}
    }
    $tk=$false
    try { $tk=Test-SqTrueKeys (Get-SqStage $home_) } catch {}
    $script:modState.Text="Car loader $(& $word $cars)  /  Logos $(& $word $logos)" + [Environment]::NewLine + "Truekeys $(& $word $tk)"
    Update-SqModSummary
}






, ''); Line = $p[3] } }
    }
}

# Puts own.bin where levels.o6tail's trailer was, and the trailer behind it again (own.bin ends with the same one).
# Done again only when it changed. What is there is noted in cars\own-tail.txt: own.bin's checksum, the tail's size and
# checksum; 'writing' while it is not whole. (With the real logos on: Set-SqFitTail instead.)
function Set-SqOwnTail([string]$GameDir, [string]$Stage) {
    $tail = "$GameDir\mods\levels.o6tail"; $note = "$Stage\cars\own-tail.txt"; $own = Join-Path (Get-SqOwnFolder $Stage) 'own.bin'; $pack = "$GameDir\mods\levels.pack"
    if (Test-Path -LiteralPath $pack) {
        [IO.File]::WriteAllText($note, 'writing')
        if (Test-Path -LiteralPath $tail) { Remove-Item -LiteralPath $tail -Force }
        [IO.File]::Move($pack, $tail)
    }
    Write-SqTail $GameDir 'levels' $script:sqCars.Trailer $own $note
}
function Write-SqTail([string]$GameDir, [string]$Name, [long]$Trailer, [string]$Own, [string]$Note) {
    $tail = "$GameDir\mods\$Name.o6tail"
    $sum = $(if (Test-Path -LiteralPath $own) { (Get-FileHash -LiteralPath $own -Algorithm SHA256).Hash } else { '-' })
    $was = $(if (Test-Path -LiteralPath $note) { ([IO.File]::ReadAllText($note)).Split(' ') } else { @('') })
    if ($was.Length -eq 3 -and $was[0] -eq $sum -and (Get-Item -LiteralPath $tail).Length -eq [long]$was[1]) { return }
    [IO.File]::WriteAllText($note, 'writing')
    $out = [IO.File]::Open($tail, 'Open', 'ReadWrite')
    try {
        $out.SetLength($script:sqCars.Files["$Name.o6tail"] - $Trailer); [void]$out.Seek(0, 'End')
        if (Test-Path -LiteralPath $own) {
            $in = [IO.File]::OpenRead($own); try { $in.CopyTo($out, 4MB) } finally { $in.Dispose() }
            $out.SetLength($out.Length - $Trailer); [void]$out.Seek(0, 'End')
        }
        # (The trailer is the game's archive's own end.)
        $in = [IO.File]::OpenRead("$GameDir\$Name.rpf"); try { [void]$in.Seek(-$Trailer, 'End'); $in.CopyTo($out) } finally { $in.Dispose() }
        $size = $out.Length
    } finally { $out.Dispose() }
    [IO.File]::WriteAllText($note, "$sum $size $((Get-FileHash -LiteralPath $tail -Algorithm SHA256).Hash)")
}

# Shop parts of the player's own models that hide the car's own pieces (the CR-X's SiR bumper: also its lamps and front
# wings): the game keeps those lists in one file of packs.rpf for all its vehicles. own-packs.bin has it with theirs, for
# packs.o6tail as own.bin is for levels.o6tail; own-packs.txt a line for every mix of the models that have some (keys with
# + between, tab, line). Gives every matching redirect (hidden bones and optional model-specific variation tables).
function Set-SqOwnPacks([string]$GameDir, [string]$Stage, [string[]]$Keys) {
    $dir = Get-SqOwnFolder $Stage; $own = "$dir\own-packs.bin"; $note = "$Stage\cars\own-packs-tail.txt"; $there = (Test-Path -LiteralPath $own) -and (Test-Path -LiteralPath "$dir\own-packs.txt")
    if ($there -or (Test-Path -LiteralPath $note)) { Write-SqTail $GameDir 'packs' $script:sqCars.PacksTrailer $own $note }
    if (-not $there) { return }
    $lines = @([IO.File]::ReadAllLines("$dir\own-packs.txt") | Where-Object { $_ -match '^[\w+]+\tredirect \w+ \w+ \w+ ' })
    $have = @($lines | ForEach-Object { $_.Split("`t")[0].Split('+') } | Sort-Object -Unique)
    $mix = @($Keys | Where-Object { $_ -in $have } | Sort-Object -Unique) -join '+'
    if ($mix) { @($lines | Where-Object { (@($_.Split("`t")[0].Split('+') | Sort-Object) -join '+') -eq $mix } | ForEach-Object { $_.Split("`t")[1] }) -join "`r`n" }
}

# With the real logos on: a levels.o6tail with only the data the list needs, made by the engine (squeegta car-files,
# crates/larp-logos tail.rs), which writes the list with the new places. The loader refuses the whole file past 4 GB, and
# the pack, own.bin and the logos are 5.1 GB together. The pack's data waits beside it as levels.pack, without its
# trailer; Set-SqOwnTail puts it back when the logos are off.
function Set-SqFitTail([string]$GameDir, [string]$Stage, [string]$Engine, [string]$List) {
    $mods = "$GameDir\mods"; $tail = "$mods\levels.o6tail"; $pack = "$mods\levels.pack"; $note = "$Stage\cars\own-tail.txt"; $own = Join-Path (Get-SqOwnFolder $Stage) 'own.bin'
    $all = "$Stage\cars\list-all.txt"; $fit = "$Stage\cars\list-fit.txt"
    [IO.File]::WriteAllText($all, $List, [Text.Encoding]::ASCII)
    $sum = @($all, $own, "$Stage\logos\models.txt" | ForEach-Object { if (Test-Path -LiteralPath $_) { (Get-FileHash -LiteralPath $_ -Algorithm SHA256).Hash } else { '-' } }) -join '+'
    $was = $(if (Test-Path -LiteralPath $note) { ([IO.File]::ReadAllText($note)).Split(' ') } else { @('') })
    if (-not ($was.Length -eq 3 -and $was[0] -eq $sum -and (Test-Path -LiteralPath $pack) -and (Test-Path -LiteralPath $fit) -and (Test-Path -LiteralPath $tail) -and (Get-Item -LiteralPath $tail).Length -eq [long]$was[1])) {
        [IO.File]::WriteAllText($note, 'writing')
        if (-not (Test-Path -LiteralPath $pack)) {
            $f = [IO.File]::Open($tail, 'Open', 'ReadWrite'); try { $f.SetLength($script:sqCars.Files['levels.o6tail'] - $script:sqCars.Trailer) } finally { $f.Dispose() }
            [IO.File]::Move($tail, $pack)
        }
        $done = Invoke-SqCarFiles $Engine @('car-files', '--game', $GameDir, '--pack', $pack, '--logos', "$Stage\logos\models.bin", '--trailer', $script:sqCars.Trailer, '--list', $all, '--lines', $fit, '--out', $tail, $(if (Test-Path -LiteralPath $own) { '--own', $own }))
        if ($done -notmatch '(?m)^fitted (\d+) ([0-9A-F]{64}) \d+ (\d+)') { throw 'Real logos: the car files could not be put together.' }
        [IO.File]::WriteAllText($note, "$sum $($Matches[1]) $($Matches[2])")
    }
    Copy-Item -LiteralPath $fit -Destination "$mods\opensix-lite.txt" -Force
}
function Invoke-SqCarFiles([string]$Engine, [object[]]$Say) {
    $psi = New-Object Diagnostics.ProcessStartInfo
    $psi.FileName = $Engine; $psi.Arguments = @($Say | ForEach-Object { $_ } | Where-Object { $null -ne $_ } | ForEach-Object { "`"$_`"" }) -join ' '
    $psi.UseShellExecute = $false; $psi.CreateNoWindow = $true; $psi.RedirectStandardError = $true; $psi.RedirectStandardOutput = $true
    $p = [Diagnostics.Process]::Start($psi)
    try {
        $why = $p.StandardError.ReadToEndAsync(); $out = $p.StandardOutput.ReadToEnd(); $p.WaitForExit()
        if ($p.ExitCode -ne 0) { throw "Real logos: the car files could not be put together. $("$($why.Result)".Trim())" }
        return $out
    } finally { $p.Dispose() }
}

# The real logos' lines (logos\models.txt: entry, tab, line) for every vehicle left on its default. Their places are
# counted as if the models stood right behind the pack; own.bin is before them when there is one.
function Get-SqLogoLines([string]$Stage, [string[]]$Picked, $Taken) {
    $own = Join-Path (Get-SqOwnFolder $Stage) 'own.bin'; $shift = 0L
    if (Test-Path -LiteralPath $own) { $shift = ((Get-Item -LiteralPath $own).Length - $script:sqCars.Trailer) / 16 }
    # An entry is a vehicle's by its name: growler_hi.zft, growler_bonnet_01_mid.zft. (sandkingxt is not sandking.)
    $not = $(if ($Picked) { '^(' + (@($Picked | ForEach-Object { [regex]::Escape($_) }) -join '|') + ')[_.]' })
    foreach ($l in [IO.File]::ReadAllLines("$Stage\logos\models.txt")) {
        $name, $line = $l.Split("`t"); $f = $line.Split(' ')
        if (($not -and $name -match $not) -or $Taken["$($f[1]) $($f[2])"]) { continue }
        # The record's place: 4 bytes at 12, low byte first, in 16s.
        $h = $f[4]; $at = [Convert]::ToInt64($h.Substring(30, 2) + $h.Substring(28, 2) + $h.Substring(26, 2) + $h.Substring(24, 2), 16) + $shift
        $f[4] = $h.Substring(0, 24) + [BitConverter]::ToString([BitConverter]::GetBytes([uint32]$at)).Replace('-', '') + $h.Substring(32)
        $f -join ' '
    }
}

# Writes game\mods' list with the chosen models only, and each archive's shared table made for them (its cars' size and lamp
# glow). Nothing of the pack's own cars: its shared files name the pack's rims, and a car without the pack's parts file has
# none of them (134 cars lost theirs).
function Set-SqCarList([string]$GameDir, [string]$Stage, [string[]]$Cars, [bool]$Logos, [string]$Engine) {
    $crxPick = $Cars | Where-Object { $_ -in @('blista2=own.crx91','blista2=own.crxsir','blista2=own.crx88','blista2=own.crxhybrid') } | Select-Object -First 1
    $crxSelected = [bool]$crxPick
    if ($crxSelected) {
        . (Join-Path $PSScriptRoot 'CrxV6.ps1')
        $crxExpected = Update-SqCrxSession $Stage
        . (Join-Path $PSScriptRoot 'CrxV8.ps1')
        $crxExpected = Update-SqCrxV8Session $Stage $crxExpected
        . (Join-Path $PSScriptRoot 'CrxV9.ps1')
        $crxExpected = Update-SqCrxV9Session $Stage $crxExpected
        . (Join-Path $PSScriptRoot 'CrxV10.ps1')
        $crxExpected = Update-SqCrxV10Session $Stage $crxExpected
        . (Join-Path $PSScriptRoot 'CrxV11.ps1')
        $crxExpected = Update-SqCrxV11Session $Stage $crxExpected
        . (Join-Path $PSScriptRoot 'CrxV12.ps1')
        $crxExpected = Update-SqCrxV12Session $Stage $crxExpected
        . (Join-Path $PSScriptRoot 'CrxV13.ps1')
        $crxExpected = Update-SqCrxV13Session $Stage $crxExpected
        . (Join-Path $PSScriptRoot 'CrxV14.ps1')
        $crxExpected = Update-SqCrxV14Session $Stage $crxExpected
        . (Join-Path $PSScriptRoot 'CrxV15.ps1')
        $crxExpected = Update-SqCrxV15Session $Stage $crxExpected
        . (Join-Path $PSScriptRoot 'CrxV16.ps1')
        $crxExpected = Update-SqCrxV16Session $Stage $crxExpected
        . (Join-Path $PSScriptRoot 'CrxV17.ps1')
        $crxExpected = Update-SqCrxV17Session $Stage $crxExpected
        . (Join-Path $PSScriptRoot 'CrxV18.ps1')
        $crxExpected = Update-SqCrxV18Session $Stage $crxExpected
        . (Join-Path $PSScriptRoot 'CrxV19.ps1')
        $crxExpected = Update-SqCrxV19Session $Stage $crxExpected
        . (Join-Path $PSScriptRoot 'CrxV20.ps1')
        $crxExpected = Update-SqCrxV20Session $Stage $crxExpected
        $crxExpected = Update-SqCrxV21Session $Stage $crxExpected
        $crxExpected = Update-SqCrxV22Session $Stage $crxExpected
        $crxExpected = Update-SqCrxV23Session $Stage $crxExpected
        $crxExpected = Update-SqCrxV24Session $Stage $crxExpected
        $crxExpected = Update-SqCrxV25Session $Stage $crxExpected
        $crxExpected = Update-SqCrxV26Session $Stage $crxExpected
        $crxExpected = Update-SqCrxV27Session $Stage $crxExpected
        $crxExpected = Update-SqCrxV28Session $Stage $crxExpected
        $crxExpected = Update-SqCrxV29Session $Stage $crxExpected
        . (Join-Path $PSScriptRoot 'CrxLocal.ps1')
        $crxExpected = Update-SqCrxLocalSession $Stage $crxExpected
        $Cars = @(Resolve-SqCrxChoice $Stage $Cars)
        $crxPick = $Cars | Where-Object { $_ -like 'blista2=own.crx*' } | Select-Object -First 1
    }
    $ownPicks = @($Cars | Where-Object { $_ -like '*=own.*' })
    foreach ($n in $script:sqCarsKept) {
        if (-not (Test-Path -LiteralPath "$Stage\cars\$n")) { Copy-Item -LiteralPath "$GameDir\mods\$n" -Destination "$Stage\cars\$n" }
    }
    $kept = "$Stage\cars\opensix-lite.txt"
    if ((Get-FileHash -LiteralPath $kept -Algorithm SHA256).Hash -ne $script:sqCars.List) { throw 'Modded cars: the pack''s list was changed. Uninstall mods, then Install.' }
    $lines = [IO.File]::ReadAllLines($kept)
    $ownAll = @(Get-SqOwnCars $Stage)
    $mine = @($ownAll | Where-Object { "$($_.Id)=own.$($_.Key)" -in $ownPicks }); $own = @($mine | ForEach-Object Line)
    $tables = @{}
    if (-not $Logos -and ($own -or (Test-Path -LiteralPath "$GameDir\mods\levels.pack"))) { Set-SqOwnTail $GameDir $Stage }
    if ($own) {
        foreach ($a in $mine | Group-Object { $_.Line.Split(' ')[1] }) {
            $mix = @($a.Group | ForEach-Object Key | Sort-Object -Unique) -join '+'
            $c = @($ownAll | Where-Object { $_.Id -eq "*$($a.Name)" -and (@($_.Key.Split('+') | Sort-Object) -join '+') -eq $mix })
            if (-not $c) { throw "Modded cars: launcher\own-cars has no table for $mix. Make it again with squeecars build." }
            $f = $c[0].Line.Split(' '); $tables["$($f[1]) $($f[2])"] = $c[0].Line
        }
    }
    $out = New-Object Text.StringBuilder
    foreach ($l in $lines) { if ($l -notmatch '^(redirect|add) ') { [void]$out.Append($l).Append("`r`n") } }
    foreach ($l in @($own) + @($tables.Values)) { if ($l) { [void]$out.Append($l).Append("`r`n") } }
    if ($Logos) {
        # The pack's and the player's own lines go first: an entry one of them has gets no logo.
        $taken = @{}; foreach ($l in $out.ToString() -split "`r`n") { $f = $l.Split(' '); if ($f[0] -eq 'redirect') { $taken["$($f[1]) $($f[2])"] = 1 } }
        foreach ($l in Get-SqLogoLines $Stage @($Cars | Where-Object { $_ } | ForEach-Object { $_.Split('=')[0] }) $taken) { [void]$out.Append($l).Append("`r`n") }
    }
    if ($Logos) { Set-SqFitTail $GameDir $Stage $Engine $out.ToString() }
    else { [IO.File]::WriteAllText("$GameDir\mods\opensix-lite.txt", $out.ToString(), [Text.Encoding]::ASCII) }
    $line = Set-SqOwnPacks $GameDir $Stage @($mine | ForEach-Object Key)
    if ($line) { [IO.File]::AppendAllText("$GameDir\mods\opensix-lite.txt", "$line`r`n", [Text.Encoding]::ASCII) }
    if ($crxSelected) { Confirm-SqCrxSession $Stage $crxExpected ($crxPick.Split('.')[-1]) }
    if (Test-Path -LiteralPath "$GameDir\mods\e60.engine") { Remove-Item -LiteralPath "$GameDir\mods\e60.engine" -Force }
}

function Get-SqStage([string]$LauncherHome) { Join-Path $LauncherHome 'mods-session' }

# Every file of the pack there, at its size.
function Test-SqCars([string]$GameDir, [string]$Stage) {
    if (-not (Test-Path -LiteralPath (Join-Path $Stage 'cars\opensix_lite.dll'))) { return $false }
    foreach ($n in $script:sqCars.Files.Keys) {
        $at = Join-Path $GameDir "mods\$n"
        # (With the real logos in use the pack's data is beside it: Set-SqFitTail.)
        $pack = Get-Item -LiteralPath (Join-Path $GameDir 'mods\levels.pack') -ErrorAction SilentlyContinue
        if ($n -eq 'levels.o6tail' -and $pack -and $pack.Length -eq $script:sqCars.Files[$n] - $script:sqCars.Trailer) { continue }
        # (These two change with the Cars tab's choices: the originals are kept with the loader.)
        if ($n -in $script:sqCarsKept -and (Test-Path -LiteralPath "$Stage\cars\$n")) { $at = "$Stage\cars\$n" }
        $f = Get-Item -LiteralPath $at -ErrorAction SilentlyContinue
        # (With the player's own models in it the tail has another size: Set-SqOwnTail sees to it.)
        if ($f -and $n -eq 'levels.o6tail' -and (Test-Path -LiteralPath "$Stage\cars\own-tail.txt") -and $f.Length -ge $script:sqCars.Files[$n] - $script:sqCars.Trailer) { continue }
        if ($f -and $n -eq 'packs.o6tail' -and (Test-Path -LiteralPath "$Stage\cars\own-packs-tail.txt") -and $f.Length -ge $script:sqCars.Files[$n] - $script:sqCars.PacksTrailer) { continue }
        if (-not $f -or $f.Length -ne $script:sqCars.Files[$n]) { return $false }
    }
    return $true
}
function Test-SqPackage([string]$Stage, [string]$Id) {
    $rec = Join-Path $Stage "packages\$Id\installed.json"
    if (-not (Test-Path -LiteralPath $rec)) { return $false }
    $r = Get-Content -LiteralPath $rec -Raw | ConvertFrom-Json
    Test-Path -LiteralPath (Join-Path $Stage "packages\$Id\$($r.folder)\payload")
}
function Test-SqWheelies([string]$Stage) { (Test-SqPackage $Stage 'VISE') -and (Test-SqPackage $Stage 'Wheelies') }

# One file, resumed where an earlier try stopped, its size and checksum checked.
function Get-SqFile([string]$Url, [string]$To, [long]$Size, [string]$Sha, [string]$What, $Shared) {
    $have = { $f = Get-Item -LiteralPath $To -ErrorAction SilentlyContinue; if ($f) { $f.Length } else { 0L } }
    if ((& $have) -gt $Size) { Remove-Item -LiteralPath $To -Force }
    if ((& $have) -lt $Size) {
        $curl = Join-Path $env:SystemRoot 'System32\curl.exe'
        if (-not (Test-Path -LiteralPath $curl)) { throw 'Windows'' curl.exe is missing (it comes with Windows 10 and 11).' }
        $psi = New-Object Diagnostics.ProcessStartInfo
        $psi.FileName = $curl
        $psi.Arguments = "--fail --location --silent --retry 8 --retry-delay 3 --continue-at - --output `"$To`" `"$Url`""
        $psi.UseShellExecute = $false; $psi.CreateNoWindow = $true
        $p = [Diagnostics.Process]::Start($psi)
        try {
            while (-not $p.WaitForExit(500)) {
                if ($Shared.cancel) { $p.Kill(); $p.WaitForExit(); throw 'Stopped. It goes on from here next time.' }
                $Shared.message = '{0}: {1:N1} of {2:N1} GB' -f $What, ((& $have) / 1GB), ($Size / 1GB)
            }
            if ($p.ExitCode -ne 0) { throw "$What did not download (curl error $($p.ExitCode)). Try again: it goes on from where it stopped." }
        } finally { $p.Dispose() }
    }
    $Shared.message = "${What}: checking"
    if ((& $have) -ne $Size -or (Get-FileHash -LiteralPath $To -Algorithm SHA256).Hash -ne $Sha) {
        Remove-Item -LiteralPath $To -Force
        throw "$What came damaged or changed, and was deleted. Try again."
    }
}

function Install-SqCars([string]$GameDir, [string]$Stage, $Shared) {
    if (Test-SqCars $GameDir $Stage) { return }
    foreach ($n in $script:sqCars.Game.Keys) {
        $f = Get-Item -LiteralPath (Join-Path $GameDir $n) -ErrorAction SilentlyContinue
        if (-not $f -or $f.Length -ne $script:sqCars.Game[$n]) { throw "Modded cars is made for game version 1.0.2.1, and your $n is not that version's." }
    }
    $mods = Join-Path $GameDir 'mods'
    foreach ($n in 'opensix-redirects.txt', 'levels.rpf', 'packs.rpf') {
        if (Test-Path -LiteralPath (Join-Path $mods $n)) { throw "Another mod is already in $mods ($n). Move it away first." }
    }
    $load = Join-Path $Stage 'packages\RealCars'
    [void][IO.Directory]::CreateDirectory($load)
    # (Both parts, and the first grown by the second.)
    $needs = @(@($load, 4GB), @($GameDir, 4GB))
    if ([IO.Path]::GetPathRoot($load) -eq [IO.Path]::GetPathRoot($GameDir)) { $needs = @(, @($GameDir, 6GB)) }
    foreach ($need in $needs) {
        $drive = New-Object IO.DriveInfo ([IO.Path]::GetPathRoot($need[0]))
        if ($drive.AvailableFreeSpace -lt $need[1]) { throw "Modded cars needs $($need[1] / 1GB) GB free on $($drive.Name) to install (3.7 GB after)." }
    }
    $i = 0
    $parts = foreach ($p in $script:sqCars.Parts) {
        $i++; $to = Join-Path $load $p.Name
        Get-SqFile "$($script:sqCars.Url)/$($p.Name)" $to $p.Size $p.Sha "Modded cars, part $i of 3" $Shared
        $to
    }
    $x = $script:sqCars.Extras; $zip = Join-Path $load $x.Name
    Get-SqFile "$($script:sqCars.Url)/$($x.Name)" $zip $x.Size $x.Sha 'Modded cars, part 3 of 3' $Shared
    $Shared.message = 'Modded cars: putting the files together'
    $open = Join-Path $load 'open'
    if (Test-Path -LiteralPath $open) { Remove-Item -LiteralPath $open -Recurse -Force }
    Expand-ModZip $zip $open
    $dll = Join-Path $open 'vodka\xinput1_4.dll'
    if ((Get-FileHash -LiteralPath $dll -Algorithm SHA256).Hash -ne $script:sqCars.Loader) { throw 'Modded cars: its loader is not the one checked for this launcher.' }
    # The second part is written behind the first; stopped in the middle, the first is too long and is fetched again.
    $a = [IO.File]::Open($parts[0], 'Append', 'Write')
    try { $b = [IO.File]::OpenRead($parts[1]); try { $b.CopyTo($a, 4MB) } finally { $b.Dispose() } } finally { $a.Dispose() }
    [void][IO.Directory]::CreateDirectory($mods)
    foreach ($n in $script:sqCars.Files.Keys) {
        $from = if ($n -eq 'levels.o6tail') { $parts[0] } else { Join-Path $open "mods\$n" }
        Move-SqFile $from (Join-Path $mods $n)
    }
    foreach ($n in "$mods\levels.pack", "$Stage\cars\own-tail.txt", "$Stage\cars\own-packs-tail.txt") { if (Test-Path -LiteralPath $n) { Remove-Item -LiteralPath $n -Force } }
    [void][IO.Directory]::CreateDirectory((Join-Path $Stage 'cars'))
    foreach ($n in $script:sqCarsKept) { Copy-Item -LiteralPath "$mods\$n" -Destination "$Stage\cars\$n" -Force }
    Move-SqFile $dll (Join-Path $Stage 'cars\opensix_lite.dll')
    Remove-Item -LiteralPath $load -Recurse -Force
    if (-not (Test-SqCars $GameDir $Stage)) { throw 'Modded cars did not install completely. An antivirus may have removed a file: add the exceptions (Check my PC), then try again.' }
}
function Move-SqFile([string]$From, [string]$To) {
    if (Test-Path -LiteralPath $To) { Remove-Item -LiteralPath $To -Force }
    Move-Item -LiteralPath $From -Destination $To
}

# VISE or Twelve O'Clock: the newest release, its checksum checked.
function Install-SqPackage([string]$Stage, [string]$Id, [string[]]$Want, [string]$Saying, [bool]$Refresh, $Shared) {
    if ($Shared.cancel) { throw 'Stopped.' }
    $script:packages['Wheelies'] = @('ywsav/twelve-oclock', '^Twelve-OClock-[\d.]+\.zip$', 'TwelveOClock')
    $Shared.message = $Saying
    $record = Get-ModPackage $Stage $Id $Refresh
    $file = "$Stage\packages\$Id\installed.json"
    $old = Read-ObjectFile $file
    if ($old.folder -eq $record.folder) { return }
    $payload = "$Stage\packages\$Id\$($record.folder)\payload"
    foreach ($w in $Want) {
        if (@(Get-ChildItem -LiteralPath $payload -Recurse -File -Filter $w).Count -ne 1) { throw "${Id}: $w is not in the download as expected (antivirus, or a changed release)." }
    }
    Write-ProfileText $file ($record | ConvertTo-Json)
    if ($old.folder -match '^[0-9a-f-]{36}$') { Remove-Item -LiteralPath "$Stage\packages\$Id\$($old.folder)" -Recurse -Force -ErrorAction SilentlyContinue }
}

# Unpacks what $Where gives a place for (a file's path in the ZIP in, its place out or nothing); $Keep: never over what is there.
function Expand-SqZip([string]$Zip, [string]$What, $Shared, [scriptblock]$Where, [scriptblock]$Keep) {
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $z = [IO.Compression.ZipFile]::OpenRead($Zip)
    try {
        $n = 0
        foreach ($e in $z.Entries) {
            if ($Shared.cancel) { throw 'Stopped.' }
            if ((++$n) % 25 -eq 1) { $Shared.message = "${What}: unpacking, $n of $($z.Entries.Count)" }
            if (-not $e.Name -or $e.FullName -match '\.\.|:|^[\\/]') { continue }
            $to = & $Where $e.FullName
            if (-not $to -or ($Keep -and (& $Keep $e.FullName) -and (Test-Path -LiteralPath $to))) { continue }
            [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($to))
            [IO.Compression.ZipFileExtensions]::ExtractToFile($e, $to, $true)
        }
    } finally { $z.Dispose() }
}
function Test-SqFile([string]$File, [string]$Sha) { (Test-Path -LiteralPath $File) -and (Get-FileHash -LiteralPath $File -Algorithm SHA256).Hash -eq $Sha }

# Custom radio: its plugin in radio\, its folder (songs, links, settings) straight where the session has it.
function Get-SqRadioFolder([string]$Stage) { "$Stage\bin\plugins\gta6-custom-radio" }
function Test-SqRadio([string]$Stage) { (Test-SqFile "$Stage\radio\gta6-custom-radio.asi" $script:sqRadio.Asi) -and (Test-Path -LiteralPath "$(Get-SqRadioFolder $Stage)\radio.ini") }
function Install-SqRadio([string]$Stage, $Shared) {
    if (Test-SqRadio $Stage) { return }
    $dir = "$Stage\radio"; $zip = "$dir\radio.zip"; $data = Get-SqRadioFolder $Stage; [void][IO.Directory]::CreateDirectory($dir)
    # The player's own from before an uninstall first: what is there stays.
    $kept = Join-Path (Split-Path -Parent $Stage) 'custom-radio'
    if ((Test-Path -LiteralPath $kept) -and -not (Test-Path -LiteralPath $data)) { [void][IO.Directory]::CreateDirectory("$Stage\bin\plugins"); Move-Item -LiteralPath $kept -Destination $data }
    Get-SqFile $script:sqRadio.Url $zip $script:sqRadio.Size $script:sqRadio.Sha 'Custom radio' $Shared
    Expand-SqZip $zip 'Custom radio' $Shared {
        param($n)
        if ($n -eq 'GTA6-Custom-Radio/plugins/gta6-custom-radio.asi') { "$dir\gta6-custom-radio.asi" }
        elseif ($n -match '^GTA6-Custom-Radio/plugins/gta6-custom-radio/(?!linux-bridge/)(.+)$' -and $n -notmatch '\.(exe|py|cmd)$') { "$data\$($Matches[1].Replace('/', '\'))" }
    } { param($n) $n -match '/(radio\.ini|youtube\.txt|streams\.txt)$' }
    [void][IO.Directory]::CreateDirectory("$data\music")
    Remove-Item -LiteralPath $zip -Force
    if (-not (Test-SqRadio $Stage)) { throw 'Custom radio did not install completely. An antivirus may have removed it: add the exceptions (Check my PC), then try again.' }
}

# VI Emotes: its plugin and script in emotes\, its 600 MB of animations straight where the session has them (nothing reads
# them without the script). installed.txt comes last.
function Test-SqEmotes([string]$Stage) {
    $done = "$Stage\emotes\installed.txt"
    (Test-Path -LiteralPath $done) -and [IO.File]::ReadAllText($done) -eq $script:sqEmotes.Sha -and (Test-Path -LiteralPath "$Stage\bin\scripts\vi_emotes\poses") -and
        (Test-Path -LiteralPath "$Stage\emotes\vi_emotes.luau") -and (Test-SqFile "$Stage\emotes\vi-emotes-pose.asi" $script:sqEmotes.Asi)
}
function Install-SqEmotes([string]$Stage, $Shared) {
    if (Test-SqEmotes $Stage) { return }
    $dir = "$Stage\emotes"; $zip = "$dir\emotes.zip"; [void][IO.Directory]::CreateDirectory($dir)
    $drive = New-Object IO.DriveInfo ([IO.Path]::GetPathRoot($dir))
    if ($drive.AvailableFreeSpace -lt 2GB) { throw "Emotes needs 2 GB free on $($drive.Name) to install (0.6 GB after)." }
    Get-SqFile $script:sqEmotes.Url $zip $script:sqEmotes.Size $script:sqEmotes.Sha 'Emotes' $Shared
    Expand-SqZip $zip 'Emotes' $Shared {
        param($n)
        if ($n -in 'plugins/vi-emotes-pose.asi', 'scripts/vi_emotes.luau') { "$dir\$($n.Split('/')[-1])" }
        elseif ($n -match '^(plugins/vi-emotes-pose\.ini$|scripts/|vi_emotes/)' -and $n -notmatch '\.(exe|dll|ps1|cmd|bat|vbs)$') { "$Stage\bin\$($n.Replace('/', '\'))" }
    } { param($n) $n -match '\.ini$' }
    [IO.File]::WriteAllText("$dir\installed.txt", $script:sqEmotes.Sha)
    Remove-Item -LiteralPath $zip -Force
    if (-not (Test-SqEmotes $Stage)) { throw 'Emotes did not install completely. An antivirus may have removed it: add the exceptions (Check my PC), then try again.' }
}

# Homestead: its program in homestead\, its data straight where the session has it (95 MB in 3,400 small files, not copied
# again at every Play; without the program nothing reads it). installed.txt comes last.
function Test-SqHomestead([string]$Stage) {
    $f = "$Stage\homestead\homestead.dll"; $done = "$Stage\homestead\installed.txt"
    (Test-Path -LiteralPath $done) -and [IO.File]::ReadAllText($done) -eq $script:sqHomestead.Sha -and (Test-Path -LiteralPath "$Stage\bin\mods\Homestead\furnishings.tsv") -and
        (Test-Path -LiteralPath $f) -and (Get-FileHash -LiteralPath $f -Algorithm SHA256).Hash -eq $script:sqHomestead.Dll
}
function Install-SqHomestead([string]$Stage, $Shared) {
    if (Test-SqHomestead $Stage) { return }
    $dir = "$Stage\homestead"; $zip = "$dir\homestead.zip"; $mods = "$Stage\bin\mods"
    foreach ($d in $dir, $mods) { [void][IO.Directory]::CreateDirectory($d) }
    Get-SqFile $script:sqHomestead.Url $zip $script:sqHomestead.Size $script:sqHomestead.Sha 'Homestead' $Shared
    Expand-SqZip $zip 'Homestead' $Shared { param($n) if ($n -eq 'homestead.dll') { "$dir\homestead.dll" } elseif ($n -match '^Homestead/') { "$mods\$($n.Replace('/', '\'))" } }
    [IO.File]::WriteAllText("$dir\installed.txt", $script:sqHomestead.Sha)
    Remove-Item -LiteralPath $zip -Force
    if (-not (Test-SqHomestead $Stage)) { throw 'Homestead did not install completely. An antivirus may have removed it: add the exceptions (Check my PC), then try again.' }
}

# Extended shops: its plugin and script in shops\, its folder (settings, bought styles, fitting program) straight where the
# session has it.
function Get-SqShopsFolder([string]$Stage) { "$Stage\bin\plugins\ExtendedShops" }
function Test-SqShops([string]$Stage) {
    (Test-SqFile "$Stage\shops\ExtendedShops.asi" $script:sqShops.Asi) -and (Test-Path -LiteralPath "$Stage\shops\ExtendedShops_pause_icon.luau") -and
        (Test-SqFile "$(Get-SqShopsFolder $Stage)\converter\esconvert.exe" $script:sqShops.Fitter)
}
function Install-SqShops([string]$Stage, $Shared) {
    if (Test-SqShops $Stage) { return }
    $dir = "$Stage\shops"; $zip = "$dir\shops.zip"; $data = Get-SqShopsFolder $Stage; [void][IO.Directory]::CreateDirectory($dir)
    # The player's own from before an uninstall first.
    $kept = Join-Path (Split-Path -Parent $Stage) 'extended-shops'
    if ((Test-Path -LiteralPath $kept) -and -not (Test-Path -LiteralPath $data)) { [void][IO.Directory]::CreateDirectory("$Stage\bin\plugins"); Move-Item -LiteralPath $kept -Destination $data }
    Get-SqFile $script:sqShops.Url $zip $script:sqShops.Size $script:sqShops.Sha 'Extended shops' $Shared
    Expand-SqZip $zip 'Extended shops' $Shared {
        param($n)
        if ($n -match '^ExtendedShops-[\d.]+/bin/(?:plugins/(ExtendedShops\.asi)|scripts/(ExtendedShops_pause_icon\.luau))$') { "$dir\$($Matches[1])$($Matches[2])" }
        elseif ($n -match '^ExtendedShops-[\d.]+/(bin/(?:plugins|scripts)/ExtendedShops/.+)$') { "$Stage\$($Matches[1].Replace('/', '\'))" }
    }
    Remove-Item -LiteralPath $zip -Force
    if (-not (Test-SqShops $Stage)) { throw 'Extended shops did not install completely. An antivirus may have removed it: add the exceptions (Check my PC), then try again.' }
}
# Its settings before a session: where the game is (its own search stops short of this folder's place), and no questions about
# updates (this launcher has the version). A file with [Convert] alone counts as new there: it still asks how to play.
# shop_grid: without one the mod lays every shop out in rows of three, the vehicle mod shop too, where up and down then move
# in the list and no longer change a part's size or paint type. One row, as the game has it, unless the player chose.
function Set-SqShopsSettings([string]$Stage, [string]$GameDir) {
    $ini = "$(Get-SqShopsFolder $Stage)\ExtendedShops.ini"; $latin = [Text.Encoding]::GetEncoding(28591)
    if (-not (Test-Path -LiteralPath $ini)) {
        [IO.File]::WriteAllText($ini, "[Convert]`r`ngame_folder=$($GameDir.TrimEnd('\'))\`r`n[ExtendedShops]`r`nshop_grid=0`r`n", [Text.Encoding]::Default); return
    }
    $text = [IO.File]::ReadAllText($ini, $latin); $to = $text -replace '(?m)^(check_updates[ \t]*=[ \t]*)1', '${1}0'
    if ($to -notmatch '(?m)^[ \t]*shop_grid[ \t]*=') {
        if ($to -match '(?m)^\[ExtendedShops\]') { $to = $to -replace '(?m)^\[ExtendedShops\][ \t]*\r?$', "[ExtendedShops]`r`nshop_grid=0`r" }
        else { $to = $to.TrimEnd() + "`r`n[ExtendedShops]`r`nshop_grid=0`r`n" }
    }
    if ($to -cne $text) { [IO.File]::WriteAllText($ini, $to, $latin) }
}

# Real Florida: 5,000 files, 1.9 GB, that VISE loads from bin\mods and bin\scripts. They are in florida\ while off, and are moved
# (not copied) to the session while on, by the folders and files in units.txt; what the player changed in them goes along.
function Test-SqFlorida([string]$Stage) {
    $dir = "$Stage\florida"; $done = "$dir\installed.txt"
    if (-not (Test-Path -LiteralPath $done) -or [IO.File]::ReadAllText($done) -ne $script:sqFlorida.Sha) { return $false }
    -not @([IO.File]::ReadAllLines("$dir\units.txt") | Where-Object { -not (Test-Path -LiteralPath "$dir\$_") -and -not (Test-Path -LiteralPath "$Stage\bin\$_") }).Count
}
function Install-SqFlorida([string]$Stage, $Shared) {
    if (Test-SqFlorida $Stage) { return }
    $dir = "$Stage\florida"; $zip = "$dir\florida.zip"; [void][IO.Directory]::CreateDirectory($dir)
    $drive = New-Object IO.DriveInfo ([IO.Path]::GetPathRoot($dir))
    if ($drive.AvailableFreeSpace -lt 3GB) { throw "Real Florida needs 3 GB free on $($drive.Name) to install (2 GB after)." }
    Get-SqFile $script:sqFlorida.Url $zip $script:sqFlorida.Size $script:sqFlorida.Sha 'Real Florida' $Shared
    $units = New-Object 'Collections.Generic.SortedSet[string]'
    Expand-SqZip $zip 'Real Florida' $Shared {
        param($n)
        if ($n -notmatch '^bin/((mods/(stream|textures)|scripts)/.+\.(zdr|zdd|zft|ztyp|dgtex|luau|png|wav))$' -or $n -match '/real-brands/badges/') { return }
        $at = $Matches[1].Replace('/', '\')
        [void]$units.Add(($at -replace '^(mods\\stream\\[^\\]+|mods\\textures\\[^\\]+\\[^\\]+|scripts\\(?!lib\\)[^\\]+)\\.*$', '$1'))
        "$dir\$at"
    }
    [IO.File]::WriteAllLines("$dir\units.txt", [string[]]@($units)); [IO.File]::WriteAllText("$dir\installed.txt", $script:sqFlorida.Sha)
    Remove-Item -LiteralPath $zip -Force
    if (-not (Test-SqFlorida $Stage)) { throw 'Real Florida did not install completely. An antivirus may have removed it: add the exceptions (Check my PC), then try again.' }
}
function Move-SqTree([string]$From, [string]$To) {
    if (-not (Test-Path -LiteralPath $From)) { return }
    if (-not (Test-Path -LiteralPath $To)) { [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($To)); [IO.Directory]::Move($From, $To); return }
    if (-not [IO.Directory]::Exists($From)) { return }
    foreach ($e in [IO.Directory]::GetFileSystemEntries($From)) { Move-SqTree $e (Join-Path $To ([IO.Path]::GetFileName($e))) }
    if (-not [IO.Directory]::GetFileSystemEntries($From)) { [IO.Directory]::Delete($From) }
}
function Set-SqFlorida([string]$Stage, [bool]$On, [bool]$Logos) {
    $dir = "$Stage\florida"; $bin = "$Stage\bin"
    if (-not (Test-Path -LiteralPath "$dir\units.txt")) { return }
    foreach ($u in [IO.File]::ReadAllLines("$dir\units.txt")) {
        if ($On -and -not ($Logos -and $u -match $script:sqFlorida.Shared)) { Move-SqTree "$dir\$u" "$bin\$u" } else { Move-SqTree "$bin\$u" "$dir\$u" }
    }
    # (Empty folders, so that VISE hooks nothing for them.)
    foreach ($d in 'real-apps', 'real-brands', 'real-iphone', 'real-miami', 'real-south-florida', '', '..\stream') {
        $d = "$bin\mods\textures\$d".TrimEnd('\'); if ([IO.Directory]::Exists($d) -and -not [IO.Directory]::GetFileSystemEntries($d)) { [IO.Directory]::Delete($d) }
    }
    # Read once, so that Windows has the pictures at hand when the game asks for its first (its author's Prepare-Pictures).
    if ($On) {
        $b = New-Object byte[] 4MB
        foreach ($f in [IO.Directory]::GetFiles("$bin\mods\textures", '*.dgtex', 'AllDirectories')) { $r = [IO.File]::OpenRead($f); try { while ($r.Read($b, 0, $b.Length)) { } } finally { $r.Dispose() } }
    }
}

# Real Florida names the game's cars after real ones, which only fits with the real logos on them: without those, the game's
# own names (its clothes, guns and shops stay real). It knows nothing of the player's own models (the Double-T was a "VFR1200F").
function Set-SqFloridaCarNames([string]$File, [bool]$On, [string[]]$Taken) {
    if (-not (Test-Path -LiteralPath $File)) { return }
    $old = [IO.File]::ReadAllText($File); $text = $old -replace '(?m)^--sq ', ''
    foreach ($k in 'car_makes', 'car_models_iconic', 'car_models_expanded', 'vehicle_names') { $text = $text -replace "(?m)^(    $k = )(true|false),", "`${1}$("$On".ToLower())," }
    if ($Taken) { $text = $text -replace "(?mi)^(?=        \{ orig = .*(?:$($Taken -join '|')))", '--sq ' }
    if ($text -ne $old) { [IO.File]::WriteAllText($File, $text, (New-Object Text.UTF8Encoding $false)) }
}
# The player's own models under their own names, through VISE (when a mod of it is on): the labels of the vehicle each replaces,
# first the one with the maker's name, then those without.
$script:sqCarLabels = @{
    blista2 = '0x2EF0B157', '0x3DEE5EDA', '0x616AAD01'; chavosxs = '0xC089CE72', '0x16186345', '0x87A27C3B'; sugoi = '0x0F6B1440', '0x3ADB9758', '0xF0ED4BFC'
    double = '0x476DDB38', '0x9C669788', '0xFB64CD11'; sfb1000 = '0xDB32E778', '0x0881C14E'; sovereign107 = '0x0794A2F3', '0x0AAA8B43', '0xF703A778'
    elegy = '0x6C96B42C', '0x0BBA2261', '0xF856EFDB'
}
function Set-SqCarNames([string]$Stage, [string[]]$Cars, [bool]$Logos, [bool]$Vise) {
    $file = "$Stage\bin\scripts\squeegta_car_names.luau"; $rows = @(); $taken = @()
    foreach ($c in Get-SqOwnCars $Stage) {
        if ("$($c.Id)=own.$($c.Key)" -notin $Cars -or -not $script:sqCarLabels[$c.Id]) { continue }
        $long = $c.Name -replace '\s*[(,].*$', '' -replace '["\\]', ''; $short = $long -replace '^\S+\s+', ''
        if ($c.Id -eq 'elegy' -and $c.Key -eq 'r34') { $long = 'Nissan R34 Skyline'; $short = 'R34 Skyline' }
        $at = $script:sqCarLabels[$c.Id]; $taken += $at
        for ($i = 0; $i -lt $at.Count; $i++) { $rows += "    { $($at[$i]), `"$(if ($i) { $short } else { $long })`" }," }
    }
    # (And their shop parts' names, own-names.txt: key, label, name, the vehicle's model number, tab between.)
    $names = "$(Get-SqOwnFolder $Stage)\own-names.txt"
    if (Test-Path -LiteralPath $names) {
        foreach ($l in [IO.File]::ReadAllLines($names)) {
            if ($l -match '^(\w+)\t([0-9A-F]{8})\t([^"\\\t]+)(?:\t([0-9A-F]{16}))?$' -and @($Cars -like "*=own.$($Matches[1])")) { $rows += '    {{ 0x{0}, "{1}"{2} }},' -f $Matches[2], $Matches[3], $(if ($Matches[4]) { ', "' + $Matches[4] + '"' }) }
        }
    }
    Set-SqFloridaCarNames "$Stage\bin\scripts\lib\real_brands_vi_config.luau" $Logos @($taken | Select-Object -Unique)
    if (-not $Vise -or -not $rows) { if (Test-Path -LiteralPath $file) { Remove-Item -LiteralPath $file -Force }; return }
    $rows = @($rows | Select-Object -Unique)
    [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($file))
    $text = (@('-- Written by the launcher at every start.', 'local NAMES = {') + $rows + @('}', '') -join "`n") + [IO.File]::ReadAllText("$script:sqScripts\own-car-names.luau")
    [IO.File]::WriteAllText($file, $text, (New-Object Text.UTF8Encoding $false))
}

# Knee Down: its script in kneedown\, from the zip the player downloaded (checked to be the version read for this).
function Get-SqKneeFile([string]$Stage) { "$Stage\kneedown\$($script:sqKnee.File)" }
function Test-SqKnee([string]$Stage) { Test-Path -LiteralPath (Get-SqKneeFile $Stage) }
function Get-SqDownloads {
    $key = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders'
    $at = (Get-ItemProperty -LiteralPath $key -ErrorAction SilentlyContinue).'{374DE290-123F-4565-9164-39C4925E467B}'
    if ($at) { [Environment]::ExpandEnvironmentVariables($at) } else { "$env:USERPROFILE\Downloads" }
}
function Install-SqKnee([string]$Stage, $Shared, [string]$From = (Get-SqDownloads)) {
    if (Test-SqKnee $Stage) { return }
    $file = Get-SqKneeFile $Stage; $new = "$file.new"; $zips = @(Get-ChildItem -LiteralPath $From -Filter $script:sqKnee.Zip -File -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending)
    if (-not $zips) { throw "Knee Down has to be downloaded by hand: get its zip from $($script:sqKnee.Page), leave it in $From, then try again." }
    foreach ($z in $zips) {
        Expand-SqZip $z.FullName 'Knee Down' $Shared { param($n) if ($n.Replace('\', '/') -eq $script:sqKnee.Entry) { $new } }
        if (Test-SqFile $new $script:sqKnee.Sha) { Move-Item -LiteralPath $new -Destination $file -Force; return }
        if (Test-Path -LiteralPath $new) { Remove-Item -LiteralPath $new -Force }
    }
    throw "The Knee Down zip in $From is not version 1.0, the one this launcher knows. Get that one from $($script:sqKnee.Page)."
}
# Its settings are the first lines of the script itself, and it takes a change while the game runs: a session's changes are kept.
function Save-SqKneeSettings([string]$Stage) {
    $mine = Get-Item -LiteralPath "$Stage\bin\scripts\$($script:sqKnee.File)" -ErrorAction SilentlyContinue
    $kept = Get-Item -LiteralPath (Get-SqKneeFile $Stage) -ErrorAction SilentlyContinue
    if ($mine -and $kept -and $mine.Length -gt 0 -and $mine.LastWriteTimeUtc -gt $kept.LastWriteTimeUtc) { Copy-SqNewer $mine.FullName $kept.FullName }
}
# Its one slip, put right in the session's copy only: in anything but a bike it takes the vehicle for a new one every frame and
# writes two lines to vise.log each time (7,000 in a short drive). The time stays the kept file's, so that alone is no change to keep.
function Repair-SqKnee([string]$Stage) {
    $file = "$Stage\bin\scripts\$($script:sqKnee.File)"; $text = [IO.File]::ReadAllText($file)
    $fixed = $text.Replace('if not vise.native.handle_valid(veh) then last_veh = nil end', 'last_veh = if vise.native.handle_valid(veh) then veh else nil')
    if ($fixed -ceq $text) { return }
    $time = [IO.File]::GetLastWriteTimeUtc($file)
    [IO.File]::WriteAllText($file, $fixed); [IO.File]::SetLastWriteTimeUtc($file, $time)
}

# Better GPS: one program file, in gps\. (Its settings, x3gps.ini, it writes beside itself in the session.)
function Test-SqGps([string]$Stage) { Test-SqFile "$Stage\gps\x3GPS.dll" $script:sqGps.Dll }
function Install-SqGps([string]$Stage, $Shared) {
    if (Test-SqGps $Stage) { return }
    $dir = "$Stage\gps"; $zip = "$dir\gps.zip"; [void][IO.Directory]::CreateDirectory($dir)
    Get-SqFile $script:sqGps.Url $zip $script:sqGps.Size $script:sqGps.Sha 'Better GPS' $Shared
    Expand-SqZip $zip 'Better GPS' $Shared { param($n) if ($n -in 'x3GPS.dll', 'LICENSE.txt') { "$dir\$n" } }
    Remove-Item -LiteralPath $zip -Force
    if (-not (Test-SqGps $Stage)) { throw 'Better GPS did not install completely. An antivirus may have removed it: add the exceptions (Check my PC), then try again.' }
}

# truekeys: a folder with its runtime under the name the game asks for, its key pictures and its bindings.
function Test-SqTrueKeys([string]$Stage) {
    $d = "$Stage\truekeys"
    foreach ($f in @('amd_fidelityfx_loader_xbox.dll', $script:sqTrueKeys.Dll), @('input_icons_truekeys.gfx', $script:sqTrueKeys.IconsSha)) {
        if (-not (Test-Path -LiteralPath "$d\$($f[0])") -or (Get-FileHash -LiteralPath "$d\$($f[0])" -Algorithm SHA256).Hash -ne $f[1]) { return $false }
    }
    return Test-Path -LiteralPath "$d\truekeys.ini"
}
# (Its log on: the launcher reads there whether it worked.)
function Write-SqTrueKeysDefault([string]$To) {
    [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($To))
    [IO.File]::WriteAllText($To, ((([IO.File]::ReadAllLines("$script:sqScripts\truekeys.ini") -join "`r`n") + "`r`n") -replace '(?m)^log = off', 'log = on'), (New-Object Text.UTF8Encoding $false))
}
function Install-SqTrueKeys([string]$Stage, $Shared) {
    if (Test-SqTrueKeys $Stage) { return }
    $dir = "$Stage\truekeys"; $zip = "$dir\truekeys.zip"; [void][IO.Directory]::CreateDirectory($dir)
    Get-SqFile $script:sqTrueKeys.Url $zip $script:sqTrueKeys.Size $script:sqTrueKeys.Sha 'Truekeys' $Shared
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $z = [IO.Compression.ZipFile]::OpenRead($zip); $m = New-Object IO.MemoryStream
    try {
        [IO.Compression.ZipFileExtensions]::ExtractToFile($z.GetEntry('truekeys-0.6.2/truekeys.dll'), "$dir\amd_fidelityfx_loader_xbox.dll", $true)
        [IO.Compression.ZipFileExtensions]::ExtractToFile($z.GetEntry('truekeys-0.6.2/LICENSE.txt'), "$dir\LICENSE.txt", $true)
        $in = $z.GetEntry('truekeys-0.6.2/truekeys.exe').Open(); try { $in.CopyTo($m) } finally { $in.Dispose() }
    } finally { $z.Dispose() }
    $all = $m.ToArray(); $m.Dispose()
    $cut = { param($at) $b = New-Object byte[] $at[1]; [Array]::Copy($all, $at[0], $b, 0, $at[1]); , $b }
    [IO.File]::WriteAllBytes("$dir\input_icons_truekeys.gfx", (& $cut $script:sqTrueKeys.Icons))
    # The player's own bindings stay, also over an uninstall and from before the first install (the Controls tab).
    if (-not (Test-Path -LiteralPath "$dir\truekeys.ini")) {
        $kept = Join-Path (Split-Path -Parent $Stage) 'truekeys.ini'
        if (Test-Path -LiteralPath $kept) { Copy-Item -LiteralPath $kept -Destination "$dir\truekeys.ini" }
        else { Write-SqTrueKeysDefault "$dir\truekeys.ini" }
    }
    Remove-Item -LiteralPath $zip -Force
    if (-not (Test-SqTrueKeys $Stage)) { throw 'Truekeys did not install completely. An antivirus may have removed it: add the exceptions (Check my PC), then try again.' }
}
# What the engine is told with truekeys on: where it is, that its own keyboard half runs (the mouse comes through it, and
# a pad still takes over), and that the button pictures are truekeys'.
function Get-SqTrueKeysEnv([string]$LauncherHome) {
    @{ LARP_TRUEKEYS = Join-Path (Get-SqStage $LauncherHome) 'truekeys'; LARP_CONTROLS = 'auto'; LARP_PROMPTS = 'xbox' }
}


function Test-SqLogos([string]$Stage) {
    $dir = "$Stage\logos"
    if (-not (Test-Path -LiteralPath "$dir\made.txt") -or [IO.File]::ReadAllText("$dir\made.txt") -ne $script:sqLogos.Sha) { return $false }
    foreach ($n in 'models.txt', 'models.bin', 'data\ttdb\vehicles\ttdb_vehicles.ttpf', 'data\ttdb\vehicles\ttdb_vehicles_loose_0_1.ttpf', 'data\ttdb\vehicles\ttdb_vehicles_loose_1_1.ttpf') {
        if (-not (Test-Path -LiteralPath "$dir\$n")) { return $false }
    }
    return $true
}
# The download, and with an engine to do it, the logos made from the player's own game (about a minute).
function Install-SqLogos([string]$GameDir, [string]$Stage, [string]$Engine, $Shared) {
    if (Test-SqLogos $Stage) { return }
    $dir = "$Stage\logos"; [void][IO.Directory]::CreateDirectory($dir)
    $drive = New-Object IO.DriveInfo ([IO.Path]::GetPathRoot($dir))
    if ($drive.AvailableFreeSpace -lt 6GB) { throw "Real logos needs 6 GB free on $($drive.Name) to install (5 GB after)." }
    $pak = "$dir\logos.pak"
    if (-not (Test-Path -LiteralPath $pak) -or (Get-Item -LiteralPath $pak).Length -ne $script:sqLogos.PakSize) {
        $zip = "$dir\logos.zip"
        Get-SqFile $script:sqLogos.Url $zip $script:sqLogos.Size $script:sqLogos.Sha 'Real logos' $Shared
        Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem
        $z = [IO.Compression.ZipFile]::OpenRead($zip)
        try { [IO.Compression.ZipFileExtensions]::ExtractToFile($z.GetEntry($script:sqLogos.Pak), $pak, $true) } finally { $z.Dispose() }
        Remove-Item -LiteralPath $zip -Force
    }
    if (-not $Engine) { return }
    $Shared.message = 'Real logos: making them from your own game files (about a minute, once)'
    $at = $script:sqCars.Game['levels.rpf'] + $script:sqCars.Files['levels.o6tail'] - 2 * $script:sqCars.Trailer
    $psi = New-Object Diagnostics.ProcessStartInfo
    $psi.FileName = $Engine; $psi.Arguments = "real-logos --game `"$GameDir`" --pak `"$pak`" --out `"$dir`" --at $at"
    $psi.UseShellExecute = $false; $psi.CreateNoWindow = $true; $psi.RedirectStandardError = $true
    $p = [Diagnostics.Process]::Start($psi)
    try {
        $why = $p.StandardError.ReadToEndAsync()
        while (-not $p.WaitForExit(300)) { if ($Shared.cancel) { $p.Kill(); $p.WaitForExit(); throw 'Stopped.' } }
        $p.WaitForExit()
        if ($p.ExitCode -ne 0) { throw "Real logos could not be made: $("$($why.Result)".Trim())" }
    } finally { $p.Dispose() }
    [IO.File]::WriteAllText("$dir\made.txt", $script:sqLogos.Sha)
    Remove-Item -LiteralPath $pak -Force
}
# What the engine is told with the logos on: where its copies of the sticker files are (crates/larp-hle files.rs).
# A painted design of the player's own models (the CBR600RR's, in place of the shop's Dinka Racer): own-cars\own-picture.bin says
# which bytes of the game's sticker file change, and where. The engine opens a changed copy as it does for the real logos
# (LARP_REAL_LOGOS): the logos' own copy when those are on, else one of ours. The game's file is only read. With $On false the
# logos' copy gets its bytes back. Returns the folder for the engine, '' without a design.
function Set-SqOwnPicture([string]$Stage, [string]$GameDir, [bool]$On, [bool]$Logos) {
    $src = "$(Get-SqOwnFolder $Stage)\own-picture.bin"; $On = $On -and (Test-Path -LiteralPath $src)
    $r = $null; $name = 'ttdb_vehicles_loose_0_1.ttpf'
    try {
        if ($On) {
            $r = New-Object IO.BinaryReader ([IO.File]::OpenRead($src))
            if ([Text.Encoding]::ASCII.GetString($r.ReadBytes(6)) -ne 'SQPIC1') { throw 'own-picture.bin is damaged.' }
            [void]$r.ReadBytes(2); $name = [Text.Encoding]::ASCII.GetString($r.ReadBytes(64)).TrimEnd([char]0); $size = $r.ReadInt64(); $runs = $r.ReadInt64()
            if ($name -notmatch '^\w+\.ttpf$') { throw 'own-picture.bin is damaged.' }
        }
        $dir = $(if ($Logos) { "$Stage\logos" } else { "$Stage\own-picture" }); $file = "$dir\data\ttdb\vehicles\$name"; $mark = "$file.own"; $old = "$file.old"
        $want = $(if ($On) { (Get-FileHash -LiteralPath $src -Algorithm SHA256).Hash } else { '' }); $has = $(if (Test-Path -LiteralPath $mark) { [IO.File]::ReadAllText($mark) } else { '' })
        if ($Logos -and -not (Test-Path -LiteralPath $file)) { return '' }
        if ($has -and (Test-Path -LiteralPath $file) -and (($want -and $has -eq "$want $((Get-Item -LiteralPath $file).LastWriteTimeUtc.Ticks)") -or (-not $Logos -and -not $On))) { return $(if ($On) { $dir } else { '' }) }
        # What stood there before goes back first: another design, or none.
        if ($Logos -and (Test-Path -LiteralPath $old)) {
            $b = [IO.File]::ReadAllBytes($old); $at = 0; $w = [IO.File]::OpenWrite($file)
            try { while ($at -lt $b.Length) { $w.Position = [BitConverter]::ToInt64($b, $at); $n = [int][BitConverter]::ToInt64($b, $at + 8); $w.Write($b, $at + 16, $n); $at += 16 + $n } } finally { $w.Dispose() }
            Remove-Item -LiteralPath $old, $mark -Force -ErrorAction SilentlyContinue
        }
        if (-not $On) { return '' }
        $game = "$GameDir\data\ttdb\vehicles\$name"
        if (-not $Logos) {
            if ((Get-Item -LiteralPath $game).Length -ne $size) { throw "$name is not the file the design was made for." }
            [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($file)); Remove-Item -LiteralPath $mark -Force -ErrorAction SilentlyContinue
            [IO.File]::Copy($game, $file, $true); (Get-Item -LiteralPath $file).IsReadOnly = $false
        } elseif ((Get-Item -LiteralPath $file).Length -ne $size) { throw "$name is not the file the design was made for." }
        $f = [IO.File]::Open($file, 'Open', 'ReadWrite'); $keep = $(if ($Logos) { [IO.File]::Create($old) })
        try {
            for ($i = 0; $i -lt $runs; $i++) {
                $at = $r.ReadInt64(); $n = $r.ReadInt64(); $b = $r.ReadBytes([int]$n)
                if ($b.Length -ne $n -or $at -lt 0 -or $at + $n -gt $size) { throw 'own-picture.bin is damaged.' }
                if ($keep) { $was = New-Object byte[] $n; $f.Position = $at; [void]$f.Read($was, 0, $n); foreach ($x in [BitConverter]::GetBytes($at), [BitConverter]::GetBytes($n), $was) { $keep.Write($x, 0, $x.Length) } }
                $f.Position = $at; $f.Write($b, 0, $b.Length)
            }
        } finally { $f.Dispose(); if ($keep) { $keep.Dispose() } }
        [IO.File]::WriteAllText($mark, "$want $((Get-Item -LiteralPath $file).LastWriteTimeUtc.Ticks)")
        return $dir
    } finally { if ($r) { $r.Dispose() } }
}
function Get-SqLogosEnv([string]$LauncherHome) { @{ LARP_REAL_LOGOS = Join-Path (Get-SqStage $LauncherHome) 'logos' } }

# Installs what is asked for, beside the window (which stays alive). $Shared.cancel stops it. $Logos: '' without the real
# logos, 'get' to only download them, or the engine that makes them.
function Invoke-SqModSetup([string]$LauncherHome, [string]$GameDir, [bool]$Cars, [string[]]$Mods, [bool]$Refresh, [scriptblock]$Say, [string]$Logos) {
    if (Get-Process squeegta, larp -ErrorAction SilentlyContinue) { throw 'Close the game before changing mods.' }
    $script:sqSetup = [hashtable]::Synchronized(@{ message = 'Checking the mods...'; cancel = $false })
    $worker = [PowerShell]::Create()
    try {
        [void]$worker.AddScript({
            param($Scripts, $Stage, $GameDir, $Cars, $Mods, $Refresh, $Shared, $Logos)
            $ErrorActionPreference = 'Stop'; $ProgressPreference = 'SilentlyContinue'
            [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
            . "$Scripts\..\trainer\Profiles.ps1"
            . "$Scripts\..\trainer\Mods.ps1"
            . "$Scripts\StoryMods.ps1"
            if ($Mods | Where-Object { $_ -in $script:sqViseMods }) { Install-SqPackage $Stage 'VISE' @('vise_core.dll', 'xinput1_4.dll', 'vise-luau.asi') 'Getting VISE, which runs these mods' $Refresh $Shared }
            if ($Mods -contains 'Wheelies') { Install-SqPackage $Stage 'Wheelies' @('TwelveOClock.luau') 'Wheelies: getting Twelve O''Clock' $Refresh $Shared }
            if ($Mods -contains 'CustomRadio') { Install-SqRadio $Stage $Shared }
            if ($Mods -contains 'Emotes') { Install-SqEmotes $Stage $Shared }
            if ($Mods -contains 'TrueKeys') { Install-SqTrueKeys $Stage $Shared }
            if ($Mods -contains 'Homestead') { Install-SqHomestead $Stage $Shared }
            if ($Mods -contains 'ExtendedShops') { Install-SqShops $Stage $Shared }
            if ($Mods -contains 'BetterGps') { Install-SqGps $Stage $Shared }
            if ($Mods -contains 'RealFlorida') { Install-SqFlorida $Stage $Shared }
            if ($Mods -contains 'KneeDown') { Install-SqKnee $Stage $Shared }
            if ($Cars -or $Logos) { Install-SqCars $GameDir $Stage $Shared }
            if ($Logos) { Install-SqLogos $GameDir $Stage $(if ($Logos -ne 'get') { $Logos }) $Shared }
        }).AddArgument((Join-Path $here 'scripts')).AddArgument((Get-SqStage $LauncherHome)).AddArgument($GameDir).AddArgument($Cars).AddArgument($Mods).AddArgument($Refresh).AddArgument($script:sqSetup).AddArgument($Logos)
        $task = $worker.BeginInvoke(); $last = ''
        while (-not $task.IsCompleted) {
            if ($script:sqSetup.message -ne $last) { $last = $script:sqSetup.message; & $Say $last } else { & $Say $last }
            Start-Sleep -Milliseconds 100
        }
        try { [void]$worker.EndInvoke($task) } catch { throw $_.Exception.GetBaseException().Message }
        if ($worker.HadErrors -and $worker.Streams.Error.Count) { throw [string]$worker.Streams.Error[0] }
    } finally { $worker.Dispose(); $script:sqSetup = $null }
}

function Copy-SqNewer([string]$From, [string]$To) {
    $a = Get-Item -LiteralPath $From; $b = Get-Item -LiteralPath $To -ErrorAction SilentlyContinue
    if ($b -and $a.Length -eq $b.Length -and $a.LastWriteTimeUtc -eq $b.LastWriteTimeUtc) { return }
    [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($To))
    Copy-Item -LiteralPath $From -Destination $To -Force
}

# The saves as they are before a session with mods, the newest five kept.
function Backup-SqSaves([string]$Data, [string]$LauncherHome) {
    $saves = Join-Path $Data '7952987A\saves'
    if (-not (Test-Path -LiteralPath $saves)) { return }
    $all = Join-Path $LauncherHome 'save-backups'
    $to = Join-Path $all ('mods-{0:yyyyMMdd-HHmmss}' -f (Get-Date))
    [void][IO.Directory]::CreateDirectory($to)
    Copy-Item -LiteralPath $saves -Destination $to -Recurse -Force
    Get-ChildItem -LiteralPath $all -Directory | Where-Object Name -Match '^mods-\d{8}-\d{6}$' | Sort-Object Name -Descending |
        Select-Object -Skip 5 | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
}

# The engine's folder for a session with mods, holding only what is switched on; returns the program to start.
function Set-SqModSession([string]$LauncherHome, [string]$Engine, [string]$GameDir, [string[]]$Cars, [string[]]$Mods, [bool]$Logos) {
    $stage = Get-SqStage $LauncherHome; $bin = Join-Path $stage 'bin'; $source = Split-Path -Parent $Engine
    [void][IO.Directory]::CreateDirectory($bin)
    # (The same program name: NVIDIA's shader heap setting goes by it.)
    $exe = Join-Path $bin 'squeegta.exe'
    Copy-SqNewer $Engine $exe
    Get-ChildItem -LiteralPath $source -File -Filter *.dll | Where-Object Name -Match '^(msvcp140|vcruntime140(_1)?|SDL3|dxil|dxcompiler)\.dll$' |
        ForEach-Object { Copy-SqNewer $_.FullName (Join-Path $bin $_.Name) }
    if (Test-Path -LiteralPath "$source\D3D12") {
        Get-ChildItem -LiteralPath "$source\D3D12" -File | ForEach-Object { Copy-SqNewer $_.FullName (Join-Path $bin "D3D12\$($_.Name)") }
    }
    $dll = Join-Path $bin 'mods\opensix_lite.dll'
    if ($Cars -or $Logos) {
        Set-SqCarList $GameDir $stage $Cars $Logos $Engine
        $Cars = @(Resolve-SqCrxChoice $stage $Cars)
        # The pack asks for the archives' own dates, which differ from one copy of the game to the next, and for its
        # list's checksum.
        $sum = (Get-FileHash -LiteralPath "$GameDir\mods\opensix-lite.txt" -Algorithm SHA256).Hash
        $raw = { param($hex) $b = New-Object byte[] 32; for ($i = 0; $i -lt 32; $i++) { $b[$i] = [Convert]::ToByte($hex.Substring(2 * $i, 2), 16) }; , $b }
        $list = & $raw $sum
        $tail = $(if (Test-Path -LiteralPath "$stage\cars\own-tail.txt") { ([IO.File]::ReadAllText("$stage\cars\own-tail.txt")).Split(' ') })
        if ($tail -and $tail.Length -ne 3) { Set-SqOwnTail $GameDir $stage; $tail = ([IO.File]::ReadAllText("$stage\cars\own-tail.txt")).Split(' ') }
        $tails = @{ levels = $tail; packs = $(if (Test-Path -LiteralPath "$stage\cars\own-packs-tail.txt") { ([IO.File]::ReadAllText("$stage\cars\own-packs-tail.txt")).Split(' ') }) }
        foreach ($n in 'levels', 'packs') {
            $meta = Join-Path $GameDir "mods\$n.o6meta"
            $date = [BitConverter]::GetBytes((Get-Item -LiteralPath (Join-Path $GameDir "$n.rpf")).LastWriteTimeUtc.ToFileTimeUtc())
            $bytes = [IO.File]::ReadAllBytes($meta)
            if ($bytes.Length -ne 168 -or [Text.Encoding]::ASCII.GetString($bytes, 0, 7) -ne 'O6LITE1') { throw 'Modded cars: its files are damaged. Uninstall mods, then Install.' }
            [Array]::Copy($date, 0, $bytes, 16, 8); [Array]::Copy($list, 0, $bytes, 72, 32)
            # (The tail's size and checksum, when the player's own models are in it.)
            $tail = $tails[$n]
            if ($tail) { [Array]::Copy([BitConverter]::GetBytes([long]$tail[1]), 0, $bytes, 32, 8); [Array]::Copy((& $raw $tail[2]), 0, $bytes, 40, 32) }
            [IO.File]::WriteAllBytes($meta, $bytes)
        }
        if ((Get-FileHash -LiteralPath "$stage\cars\opensix_lite.dll" -Algorithm SHA256).Hash -ne $script:sqCars.Loader) { throw 'Modded cars: its loader was changed. Uninstall mods, then Install.' }
        Copy-SqNewer "$stage\cars\opensix_lite.dll" $dll
    } elseif (Test-Path -LiteralPath $dll) { Remove-Item -LiteralPath $dll -Force }
    $dll = Join-Path $bin 'mods\homestead.dll'
    if ($Mods -contains 'Homestead') {
        if (-not (Test-SqHomestead $stage)) { throw 'Homestead is not complete. Press Install / update on the Mods tab.' }
        Copy-SqNewer "$stage\homestead\homestead.dll" $dll
    } elseif (Test-Path -LiteralPath $dll) { Remove-Item -LiteralPath $dll -Force }
    $dll = Join-Path $bin 'mods\x3GPS.dll'
    if ($Mods -contains 'BetterGps') {
        if (-not (Test-SqGps $stage)) { throw 'Better GPS is not complete. Press Install / update on the Mods tab.' }
        Copy-SqNewer "$stage\gps\x3GPS.dll" $dll
    } elseif (Test-Path -LiteralPath $dll) { Remove-Item -LiteralPath $dll -Force }
    if ($Mods -contains 'TrueKeys' -and -not (Test-SqTrueKeys $stage)) { throw 'Truekeys is not complete. Press Install / update on the Mods tab.' }
    # (The radio before this one, from an older launcher.)
    if (Test-Path -LiteralPath "$bin\mods\vi_radio.dll") { Remove-Item -LiteralPath "$bin\mods\vi_radio.dll" -Force }
    $vise = [bool]@($Mods | Where-Object { $_ -in $script:sqViseMods })
    $payload = { param($id, $file) $r = Get-Content -LiteralPath "$stage\packages\$id\installed.json" -Raw | ConvertFrom-Json; (Get-ChildItem -LiteralPath "$stage\packages\$id\$($r.folder)\payload" -Recurse -File -Filter $file | Select-Object -First 1).DirectoryName }
    foreach ($m in $Mods) { if (-not (& $script:sqMods[$m].Test $stage)) { throw "$($script:sqMods[$m].Name) is not complete. Press Install / update on the Mods tab." } }
    if ($vise) {
        $from = & $payload 'VISE' 'vise_core.dll'
        if (-not $from) { throw 'VISE is not complete. Press Install / update on the Mods tab.' }
        # VISE without its file-override plugin (only Real Florida uses it), its own
        # trainer menu and its keyboard setup.
        foreach ($f in Get-ChildItem -LiteralPath $from -Recurse -File) {
            $rel = $f.FullName.Substring($from.Length + 1)
            if ($rel -match '^(xinput1_4\.dll|vise_core\.dll|vise-bundle\.json|profiles\\.*|plugins\\vise-(luau|textures)\.asi|scripts\\(lib|stdlib)\\.*)$') { Copy-SqNewer $f.FullName (Join-Path $bin $rel) }
        }
        if ($Mods -contains 'RealFlorida') { Copy-SqNewer "$from\plugins\vise-vfs.asi" (Join-Path $bin 'plugins\vise-vfs.asi') } elseif (Test-Path -LiteralPath "$bin\plugins\vise-vfs.asi") { Remove-Item -LiteralPath "$bin\plugins\vise-vfs.asi" -Force }
        # (VISE's own, for Better GPS alone.)
        if ($Mods -contains 'BetterGps') { Copy-SqNewer "$from\ViceHook.dll" (Join-Path $bin 'ViceHook.dll') } elseif (Test-Path -LiteralPath "$bin\ViceHook.dll") { Remove-Item -LiteralPath "$bin\ViceHook.dll" -Force }
        # enable_luau_watch: without it VISE loads no script at all (12-25: Wheelies never ran). enable_save_blob: VISE can keep scripts' data inside the story's saves. Only for Extended shops, which keeps there what each save bought.
        [IO.File]::WriteAllText((Join-Path $bin 'vise.ini'), "[vise]`r`ntick_hz = 60`r`ngame_tick = frame`r`nlog_level = info`r`nenable_save_blob = $(if ($Mods -contains 'ExtendedShops') { 'true' } else { 'false' })`r`nenable_luau_watch = true`r`nupdate_reminder = false`r`n", [Text.Encoding]::ASCII)
    } else {
        foreach ($n in 'xinput1_4.dll', 'vise_core.dll', 'ViceHook.dll') { if (Test-Path -LiteralPath "$bin\$n") { Remove-Item -LiteralPath "$bin\$n" -Force } }
    }
    Set-SqFlorida $stage ($Mods -contains 'RealFlorida') $Logos
    Set-SqCarNames $stage $Cars $Logos $vise
    # What hits the CR-X (it only reads and writes to vise.log): there while VISE runs and the CR-X is picked.
    $hits = Join-Path $stage 'bin\scripts\squeegta_car_hits.luau'
    if ($vise -and @($Cars -like 'blista2=own.*')) { Copy-SqNewer "$script:sqScripts\car-hit-log.luau" $hits }
    elseif (Test-Path -LiteralPath $hits) { Remove-Item -LiteralPath $hits -Force }
    # Retire only the old CR-X callbacks left in a persistent stage.
    foreach ($version in 16..20) {
        $obsolete = Join-Path $stage "bin\scripts\squeegta_crx$version.luau"
        if (Test-Path -LiteralPath $obsolete -PathType Leaf) { Remove-Item -LiteralPath $obsolete -ErrorAction Stop }
    }
    # (An older launcher's: the seats' height is the car file's own now.)
    Remove-Item -LiteralPath "$stage\bin\scripts\squeegta_car_seats.luau" -Force -ErrorAction SilentlyContinue
    Save-SqKneeSettings $stage
    # What starts each of them: there while its switch is on. (Their data stays: nothing else reads it.)
    $starts = [ordered]@{
        Wheelies = @($(if ($Mods -contains 'Wheelies') { "$(& $payload 'Wheelies' 'TwelveOClock.luau')\TwelveOClock.luau" }), 'scripts\TwelveOClock.luau')
        CustomRadio = @("$stage\radio\gta6-custom-radio.asi", 'plugins\gta6-custom-radio.asi')
        Dashboard = @("$script:sqScripts\dashboard\painel_carro.luau", 'scripts\painel_carro.luau')
        Emotes = @("$stage\emotes\vi_emotes.luau", 'scripts\vi_emotes.luau', "$stage\emotes\vi-emotes-pose.asi", 'plugins\vi-emotes-pose.asi')
        ExtendedShops = @("$stage\shops\ExtendedShops.asi", 'plugins\ExtendedShops.asi', "$stage\shops\ExtendedShops_pause_icon.luau", 'scripts\ExtendedShops_pause_icon.luau')
        KneeDown = @((Get-SqKneeFile $stage), "scripts\$($script:sqKnee.File)")
    }
    foreach ($m in $starts.Keys) {
        for ($i = 0; $i -lt $starts[$m].Count; $i += 2) {
            $to = Join-Path $bin $starts[$m][$i + 1]
            if ($Mods -contains $m) { Copy-SqNewer $starts[$m][$i] $to } elseif (Test-Path -LiteralPath $to) { Remove-Item -LiteralPath $to -Force }
        }
    }
    if ($Mods -contains 'KneeDown') { Repair-SqKnee $stage }
    if ($Mods -contains 'ExtendedShops') { Set-SqShopsSettings $stage $GameDir }
    if ($Mods -contains 'Wheelies') {
        $from = & $payload 'Wheelies' 'TwelveOClock.luau'
        foreach ($f in Get-ChildItem -LiteralPath $from -Recurse -File -Filter *.luau) { Copy-SqNewer $f.FullName (Join-Path $bin "scripts\$($f.FullName.Substring($from.Length + 1))") }
    }
    if ($Mods -contains 'Dashboard') { foreach ($f in Get-ChildItem -LiteralPath "$script:sqScripts\dashboard\painel_carro" -File) { Copy-SqNewer $f.FullName (Join-Path $bin "scripts\painel_carro\$($f.Name)") } }
    if ($Mods -contains 'Emotes') {
        # Party mode as its author has it moves up to 500 people within 500 m, which costs the processor a lot: 40 within 60 m
        # to begin with. Written once; the player's changes stay.
        $f = Join-Path $bin 'scripts\.data\vi_emotes.json'
        if (-not (Test-Path -LiteralPath $f)) { [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($f)); [IO.File]::WriteAllText($f, '{"settings":{"version":15,"sync_max":40,"sync_radius":60}}', [Text.Encoding]::ASCII) }
    }
    return $exe
}

# For Start-Game: the engine to start. Unchanged with no mod on.
function Use-SqMods($s, [string]$LauncherHome, [string]$Engine, [string]$Game, [string]$Data, [scriptblock]$Say) {
    if ($s.VisfSolo -eq '1') {
        & $Say 'Preparing the standalone VISF session...'
        return Start-SqVisfSession $LauncherHome $Engine $Data
    }
    $cars = Test-SqCarsOn $s; $logos = Test-SqLogosOn $s; $mods = @(Get-SqModsOn $s)
    if (-not $cars -and -not $logos -and -not $mods) { return $Engine }
    $gameDir = Split-Path -Parent $Game; $stage = Get-SqStage $LauncherHome
    try {
        $needCars = ($cars -or $logos) -and -not (Test-SqCars $gameDir $stage)
        $needLogos = $logos -and -not (Test-SqLogos $stage)
        $need = @($mods | Where-Object { -not (& $script:sqMods[$_].Test $stage) })
        if ($needCars -or $needLogos -or $need) { Invoke-SqModSetup $LauncherHome $gameDir $needCars $need $false $Say $(if ($needLogos) { $Engine }) }
        & $Say 'Setting up the mods for this session...'
        $exe = Set-SqModSession $LauncherHome $Engine $gameDir $(if ($cars) { Get-SqCarPicks $s.CarPicks }) $mods $logos
        if ($cars) {
            $resolved = @(Resolve-SqCrxChoice $stage (Get-SqCarPicks $s.CarPicks))
            $car = Get-SqOwnCars $stage | Where-Object { $_.Id -eq 'blista2' -and "blista2=own.$($_.Key)" -in $resolved } | Select-Object -First 1
            if ($car) { & $Say "Story Cars loaded $($car.Name)" }
        }
        Backup-SqSaves $Data $LauncherHome
        return $exe
    } catch { throw "Mods: $($_.Exception.Message) (Or turn it off on the Mods or Cars tab to play without.)" }
}

# Apply the requested camera preferences once, after the session script is staged.
# Subsequent edits to the script or the F10 FOV setting are kept.
function Set-SqKneeComfortOnce([string]$Stage, [string]$Data) {
    $marker = Join-Path $Stage 'kneedown\comfort-v1.applied'
    if (Test-Path -LiteralPath $marker) { return }
    $files = @((Get-SqKneeFile $Stage), (Join-Path $Stage "bin\scripts\$($script:sqKnee.File)"))
    $updates = @{}
    foreach ($file in $files) {
        $text = [IO.File]::ReadAllText($file)
        foreach ($entry in @(@('SPEED_WOBBLE', '0.0'), @('WIND_PRESSURE', '0.25'))) {
            $pattern = '(?m)^(local[ \t]+' + $entry[0] + '[ \t]*=[ \t]*)[0-9.]+'
            if ([regex]::Matches($text, $pattern).Count -ne 1) { throw "Knee Down setting not found: $($entry[0])" }
            $text = [regex]::Replace($text, $pattern, '${1}' + $entry[1])
        }
        $updates[$file] = $text
    }
    foreach ($file in $files) {
        [IO.File]::WriteAllText($file, $updates[$file])
    }
    # Both copies have the same time so Save-SqKneeSettings will only copy future user edits.
    $time = [DateTime]::UtcNow
    foreach ($file in $files) { [IO.File]::SetLastWriteTimeUtc($file, $time) }
    Set-KeyLines (Join-Path $Data '7952987A\settings.ini') 'picture' @{ fov_first_vehicle = '105' }
    [IO.File]::WriteAllText($marker, 'Applied speed wobble 0, wind 0.25, vehicle FOV 105.')
}

# After a session with mods: one line on how they did, or '' when none was on.
function Get-SqModResult($Run, [string]$LauncherHome, [string]$GameDir) {
    if ($Run.Settings.VisfSolo -eq '1') { return 'VISF standalone session. Other story mods were paused.' }
    $on = @(); if (Test-SqCarsOn $Run.Settings) { $on += 'Modded cars' }; if (Test-SqLogosOn $Run.Settings) { $on += 'Real logos' }; foreach ($m in Get-SqModsOn $Run.Settings) { $on += $script:sqMods[$m].Name }
    if (-not $on -or $Run.Engine -ne 'squeegeeta') { return '' }
    $bin = Join-Path (Get-SqStage $LauncherHome) 'bin'; $say = @()
    $what = @($on | Where-Object { $_ -in 'Modded cars', 'Real logos' }) -join ' and '
    if ($what) {
        $log = Get-SqCarsLog $LauncherHome $GameDir $Run.Started
        $text = $(if ($log) { Get-Content -LiteralPath $log -Raw } else { '' })
        if ($text -match 'Lite: packs active') { $say += "$what worked." }
        elseif ($text -match 'leaving [a-z ]*stock') { $say += "$what did not start: the game used its own cars." }
        elseif (-not $text) { $say += "$what left no log." }
    }
    $log = Get-Item -LiteralPath (Join-Path $bin 'vise.log') -ErrorAction SilentlyContinue
    $vise = $(if ($log -and $log.LastWriteTime -ge $Run.Started) { Get-Content -LiteralPath $log.FullName -Raw } else { '' })
    # What each of VISE's writes there once it runs.
    $ready = [ordered]@{ Wheelies = 'Twelve O''Clock [\d.]+ \| ready'; CustomRadio = "loaded plugin 'gta6-custom-radio\.asi'"; Dashboard = '\[dashboard\] ready'; Emotes = 'vi-emotes-pose: ready'; ExtendedShops = "loaded plugin 'ExtendedShops"; KneeDown = 'bike_camera: loaded'; RealFlorida = '\[RealBrandsVI\] v[\d.]+ .* loaded' }
    foreach ($m in $ready.Keys) { if ($Run.Settings.$m -eq '1') { $say += "$($script:sqMods[$m].Name) $(if ($vise -match $ready[$m]) { 'worked.' } else { 'did not start.' })" } }
    if ($Run.Settings.Homestead -eq '1') {
        $log = Get-Item -LiteralPath (Join-Path $bin 'mods\Homestead\homestead.log') -ErrorAction SilentlyContinue
        $text = $(if ($log -and $log.LastWriteTime -ge $Run.Started) { (Get-Content -LiteralPath $log.FullName -Raw) -replace '(?s)^.*(?=loaded into process )' })
        if ($text -match 'Homestead stopped: ([^\r\n]+)') { $say += "Homestead stopped: $($Matches[1])" }
        elseif ($text -match 'loaded into process ') { $say += 'Homestead worked.' } else { $say += 'Homestead did not start.' }
    }
    if ($Run.Settings.BetterGps -eq '1') {
        $log = Get-Item -LiteralPath (Join-Path $bin 'mods\x3gps.log') -ErrorAction SilentlyContinue
        $text = $(if ($log -and $log.LastWriteTime -ge $Run.Started) { Get-Content -LiteralPath $log.FullName -Raw } else { '' })
        $say += "Better GPS $(if ($text -match 'improving waypoint routes') { 'worked.' } else { 'did not start.' })"
    }
    if ($Run.Settings.TrueKeys -eq '1') {
        # (Written each time it reads its bindings, a few seconds into the game.)
        $f = Get-Item -LiteralPath (Join-Path (Get-SqStage $LauncherHome) 'truekeys\truekeys-status.txt') -ErrorAction SilentlyContinue
        $text = $(if ($f -and $f.LastWriteTime -ge $Run.Started) { Get-Content -LiteralPath $f.FullName -Raw } else { '' })
        if ($text -match '(?m)^problems 0\b') { $say += 'Truekeys worked.' }
        elseif ($text -match '(?m)^note ([^\r\n]+)') { $say += "Truekeys ran, but could not read a line of its bindings: $($Matches[1])" }
        else { $say += 'Truekeys did not start.' }
    }
    $exit = 0; try { $exit = $Run.Larp.ExitCode } catch { }
    if ($exit) { $say = @("The game stopped with an error, with $($on -join ' and ') on: try it with them off (Mods tab).") + $say }
    return ($say -join ' ')
}
function Get-SqCarsLog([string]$LauncherHome, [string]$GameDir, $Since) {
    $stage = Get-SqStage $LauncherHome
    foreach ($d in "$stage\logs", "$stage\bin\logs", "$stage\bin\mods\logs", "$stage\bin", "$stage\bin\mods", $stage, "$GameDir\logs", $GameDir) {
        $f = Get-Item -LiteralPath (Join-Path $d 'opensix-mods.log') -ErrorAction SilentlyContinue
        if ($f -and $f.LastWriteTime -ge $Since) { return $f.FullName }
    }
}

# Everything the Mods tab installed, taken out: the pack's six files in game\mods (nothing else there) and the session's folder.
function Remove-SqMods([string]$LauncherHome, [string]$GameDir) {
    if (Get-Process squeegta, larp -ErrorAction SilentlyContinue) { throw 'Close the game before removing mods.' }
    $mods = Join-Path $GameDir 'mods'; $stage = Get-SqStage $LauncherHome
    # (Only a pack this launcher put there: its loader's copy says so.)
    if (Test-Path -LiteralPath "$stage\cars") {
        foreach ($n in @($script:sqCars.Files.Keys) + 'levels.pack') { if (Test-Path -LiteralPath "$mods\$n") { Remove-Item -LiteralPath "$mods\$n" -Force } }
        if ((Test-Path -LiteralPath $mods) -and -not (Get-ChildItem -LiteralPath $mods -Force)) { Remove-Item -LiteralPath $mods -Force }
    }
    $keys = "$stage\truekeys\truekeys.ini"
    if (Test-Path -LiteralPath $keys) { Copy-Item -LiteralPath $keys -Destination (Join-Path $LauncherHome 'truekeys.ini') -Force }
    # The radio's songs, links and settings stay (what it fetched by itself does not).
    $radio = Get-SqRadioFolder $stage; $kept = Join-Path $LauncherHome 'custom-radio'
    if ((Test-Path -LiteralPath $radio) -and -not (Test-Path -LiteralPath $kept)) {
        foreach ($n in 'cache', 'tools') { if (Test-Path -LiteralPath "$radio\$n") { Remove-Item -LiteralPath "$radio\$n" -Recurse -Force } }
        Move-Item -LiteralPath $radio -Destination $kept
    }
    # Extended shops: its settings and the record of what was bought.
    $shops = Get-SqShopsFolder $stage; $kept = Join-Path $LauncherHome 'extended-shops'
    if (Test-Path -LiteralPath $shops) {
        [void][IO.Directory]::CreateDirectory($kept)
        foreach ($n in 'ExtendedShops.ini', 'data') { if (Test-Path -LiteralPath "$shops\$n") { Copy-Item -LiteralPath "$shops\$n" -Destination $kept -Recurse -Force } }
    }
    if (Test-Path -LiteralPath $stage) { Remove-Item -LiteralPath $stage -Recurse -Force }
}

# ---- The Mods tab (on the page New-Page made)
. (Join-Path $PSScriptRoot 'VisfSession.ps1')
. (Join-Path $PSScriptRoot 'ModsView.ps1')
function Add-SqModsPage($Settings) {
    Add-SqModLibrary $Settings
    $remove=$script:sqRemove
    Show-SqModState
    $script:modInstall.Add_Click({
        if ($script:sqSetup) { $script:sqSetup.cancel = $true; return }
        if ($script:run) { & $say 'Close the game before changing mods.'; return }
        $s = Get-Chosen; Save-Settings $s
        if ($s.VisfSolo -eq '1') {
            try {
                & $say 'Checking the local VISF release...'
                Install-SqVisf (Get-SqStage $home_)
                & $say 'VISF is installed. Press Play.'
            } catch { & $say $_.Exception.Message } finally { Update-SqModSummary }
            return
        }
        $mods = @(Get-SqModsOn $s)
        if (-not (Test-SqCarsOn $s) -and -not (Test-SqLogosOn $s) -and -not $mods) { & $say 'Turn a mod on first, or pick a car on the Cars tab.'; return }
        $script:modInstall.Text = 'Stop'
        try {
            Invoke-SqModSetup $home_ (Split-Path -Parent (Get-GameExe)) (Test-SqCarsOn $s) $mods $true $say $(if (Test-SqLogosOn $s) { 'get' })
            & $say 'The mods are installed. Press Play.'
        } catch { & $say "Mods: $($_.Exception.Message)" }
        finally { $script:modInstall.Text = 'Install / update'; Show-SqModState }
    })
    $remove.Add_Click({
        if ($script:sqSetup -or $script:run) { & $say 'Close the game, or stop the download, first.'; return }
        $answer = [System.Windows.Forms.MessageBox]::Show("Uninstall all story mods, including VISF and the Cars tab downloads? The original VISF ZIP stays in Downloads.`n`nYour saves, Homestead's homes beside them, your radio's songs and links, your Truekeys keys and the game's own files stay.", 'Uninstall mods', 'YesNo', 'Question')
        if ($answer -ne 'Yes') { return }
        try {
            Remove-SqMods $home_ (Split-Path -Parent (Get-GameExe))
            $script:sqSession.SelectedIndex=0
            $script:modCars.SelectedIndex = 0; $script:modLogos.SelectedIndex = 0; foreach ($c in $script:modSwitch.Values) { $c.SelectedIndex = 0 }
            Save-Settings (Get-Chosen)
            & $say 'The mods are gone. Play is the normal game.'
        } catch { & $say "Mods: $($_.Exception.Message)" }
        Show-SqModState
    })
    # Closing the window ends a download (it goes on from there next time).
    $form.Add_FormClosing({ if ($script:sqSetup) { $script:sqSetup.cancel = $true } })
}

# ---- The Cars tab: a page per kind, each car by its name in the game with what it can be.
# Local upgrade only. No models or executable content are downloaded.
function Install-SqCrx91([string]$LauncherHome, [string]$Source) {
    $ErrorActionPreference = 'Stop'
    $live = Join-Path $LauncherHome 'own-cars'
    $backup = Join-Path $LauncherHome 'own-cars-before-crx91'
    if ((Test-Path -LiteralPath $backup) -or !(Test-Path -LiteralPath "$Source\own.bin")) { return }
    $old = @{
        'own-cars.txt' = '8C49FF18E225A1DFCE8025DF5C4348E338D8AC8532FA1EB79A8EB1DA1452AC40'
        'own-names.txt' = '4294AF40A348A98AE2B814713330E0701A2E200BFD303DD5128C12CF4DBC575A'
        'own-packs.bin' = 'E4EB057500072EBADFABB2BC963DDBA00E5801789669448555BB0F21CCA2949E'
        'own-packs.txt' = 'DB20C09FDBC6CFEE0442D1A4B589560ED8253535F45289FB2E08796ACBEF5380'
        'own-seats.txt' = 'E3B0C44298FC1C149AFBF4C8996FB92427AE41E4649B934CA495991B7852B855'
        'own.bin' = 'ECC0C4F533834A194261243E5F5BB8F369D4E215B1D7DF2C04E38AFC49C8D3D0'
    }
    $new = @{
        'own-cars.txt' = '59EB7E6FF4E5DEF73D842C5DFABDED43CB0EE4B2AEBB8EB7C7BA3D809E5AFF37'
        'own-names.txt' = '2DB76461E09CE1E5A6C517C65497C3027BA08C3CD4A14903A397C399A83FC99F'
        'own-packs.bin' = 'B7BDAA4EA6C1DAA64BD822B4ED250B44F37285901E78B617E8F2E892606C3F30'
        'own-packs.txt' = '775FA9C34ECE77F7E6505A8D95A4A91578D041B479B7447C6A445C2A9D698CC7'
        'own-seats.txt' = 'E3B0C44298FC1C149AFBF4C8996FB92427AE41E4649B934CA495991B7852B855'
        'own.bin' = '8B2C83216B8E16D6197C0099D7880F4A547D88C8A687AE9A6B386A9968365E33'
    }
    function Check-Pack($dir,$expected) {
        foreach ($file in $expected.Keys) {
            if ((Get-FileHash -LiteralPath (Join-Path $dir $file) -Algorithm SHA256).Hash -ne $expected[$file]) {
                throw "Unexpected $file in $dir. The upgrade requires the original own-17 and CR-X V2 packs."
            }
        }
    }
    if (Get-Process squeegta,larp,game_scarlett_master -ErrorAction SilentlyContinue) { return }
    if ([Windows.Forms.MessageBox]::Show("Install the local 1991 Honda CR-X Si V2 pack? This replaces the 1988 option and backs up the current pack. Choose No to keep it and ask again next launch.",'CR-X V2','YesNo','Question') -ne 'Yes') { return }
    Check-Pack $live $old
    $temp = Join-Path $LauncherHome ('crx91-' + [guid]::NewGuid())
    [void][IO.Directory]::CreateDirectory($temp)
    try {
        foreach ($file in $new.Keys) { [IO.File]::Copy((Join-Path $Source $file),(Join-Path $temp $file)) }
        Check-Pack $temp $new
        if (Get-Process squeegta,larp,game_scarlett_master -ErrorAction SilentlyContinue) { throw 'Close the game before installing CR-X V2.' }
        [IO.Directory]::Move($live,$backup)
        try { [IO.Directory]::Move($temp,$live) }
        catch { [IO.Directory]::Move($backup,$live); throw }
    } finally {
        if ([IO.Directory]::Exists($temp)) {
            foreach ($file in $new.Keys) { [IO.File]::Delete((Join-Path $temp $file)) }
            [IO.Directory]::Delete($temp)
        }
    }
}

function Add-SqCarsPage($Settings) {
    try {
        . (Join-Path $here 'scripts\CrxV3.ps1')
        Install-SqCrxV3 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V3\pack3')
    } catch { [void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'CR-X V3 installation failed') }
    try {
        . (Join-Path $here 'scripts\CrxV4.ps1')
        Install-SqCrxV4 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V4\pack4')
    } catch { [void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'CR-X V4 installation failed') }
    try {
        . (Join-Path $here 'scripts\CrxV5.ps1')
        Install-SqCrxV5 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V5\pack5')
    } catch { [void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'CR-X V5 installation failed') }
    try {
        . (Join-Path $here 'scripts\CrxV6.ps1')
        Install-SqCrxV6 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V6\pack6')
    } catch { [void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'CR-X V6 installation failed') }
    try {
        . (Join-Path $here 'scripts\CrxV8.ps1')
        Install-SqCrxV8 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V8\pack8')
    } catch { [void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'CR-X V8 installation failed') }
    try {
        . (Join-Path $here 'scripts\CrxV9.ps1')
        Install-SqCrxV9 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V9\pack9')
    } catch { [void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'CR-X V9 installation failed') }
    try {
        . (Join-Path $here 'scripts\CrxV10.ps1')
        Install-SqCrxV10 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V10\pack10')
    } catch { [void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'CR-X V10 installation failed') }
    try {
        . (Join-Path $here 'scripts\CrxV11.ps1')
        Install-SqCrxV11 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V11\pack11')
    } catch { [void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'CR-X V11 installation failed') }
    try {
        . (Join-Path $here 'scripts\CrxV12.ps1')
        Install-SqCrxV12 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V12\pack12')
    } catch { [void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'CR-X V12 installation failed') }
    try {
        . (Join-Path $here 'scripts\CrxV13.ps1')
        Install-SqCrxV13 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V13\pack13')
    } catch { [void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'CR-X V13 installation failed') }
    try {
        . (Join-Path $here 'scripts\CrxV14.ps1')
        Install-SqCrxV14 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V14\pack14')
    } catch { [void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'CR-X V14 installation failed') }
    try {
        . (Join-Path $here 'scripts\CrxV15.ps1')
        Install-SqCrxV15 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V15\pack15')
    } catch { [void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'CR-X V15 installation failed') }
    try {
        . (Join-Path $here 'scripts\CrxV16.ps1')
        Install-SqCrxV16 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V16\pack16')
    } catch { [void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'CR-X V16 installation failed') }
    try {
        . (Join-Path $here 'scripts\CrxV17.ps1')
        Install-SqCrxV17 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V17\pack17')
    } catch { [void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'CR-X V17 installation failed') }
    try {
        . (Join-Path $here 'scripts\CrxV18.ps1')
        Install-SqCrxV18 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V18\pack18')
    } catch { [void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'CR-X V18 installation failed') }
    try {
        . (Join-Path $here 'scripts\CrxV19.ps1')
        Install-SqCrxV19 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V19\pack19')
    } catch { [void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'CR-X V19 installation failed') }
    try {
        . (Join-Path $here 'scripts\CrxV20.ps1')
        Install-SqCrxV20 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V20\pack20')
        Install-SqCrxV21 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V21\pack21')
        Install-SqCrxV22 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V22\pack22')
        Install-SqCrxV23 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V23\pack23')
        Install-SqCrxV24 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V24\pack24')
        Install-SqCrxV25 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V25\pack25')
        Install-SqCrxV26 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V26\pack26')
        Install-SqCrxV27 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V27\pack27')
        Install-SqCrxV28 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V28\pack28')
        Install-SqCrxV29 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V29\pack29')
    } catch { [void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'CR-X V20/V21/V22/V23/V24/V25/V26/V27/V28/V29 installation failed') }
    try {
        . (Join-Path $here 'scripts\CrxLocal.ps1')
        Install-SqCrxLocal $home_
    } catch { [void][Windows.Forms.MessageBox]::Show($_.Exception.Message, 'CR-X update failed') }
    # Retire only the old CR-X callbacks left in a persistent stage.
    foreach ($version in 16..20) {
        $obsolete = Join-Path (Get-SqStage $home_) "bin\scripts\squeegta_crx$version.luau"
        if (Test-Path -LiteralPath $obsolete -PathType Leaf) { Remove-Item -LiteralPath $obsolete -ErrorAction Stop }
    }
    $source91 = Join-Path $env:USERPROFILE 'Documents\Codex\2026-12-20\new-chat\crx91\pack2'
    try { Install-SqCrx91 $home_ $source91 }
    catch { [void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'CR-X V2 installation failed') }

    $outer = $script:page; $outer.AutoScroll = $false
    $labelW = 150   # (Add-Row's, narrower here: the real cars' names are long.)
    $picks = @(Resolve-SqCrxChoice (Get-SqStage $home_) (Get-SqCarPicks $Settings.CarPicks)); $own = @(Get-SqOwnCars (Get-SqStage $home_))
    $table = @(Get-SqCarTable)
    $kinds = New-Object SqTabs; $kinds.Dock = 'Fill'
    $bar = New-Object System.Windows.Forms.Panel; $bar.Dock = 'Top'; $bar.Height = 84; $bar.BackColor = $pageBack
    $outer.Controls.Add($kinds); $outer.Controls.Add($bar)
    $l = New-Object System.Windows.Forms.Label
    $l.Text = 'Modded cars'; $l.Font = $headFont; $l.ForeColor = $accent; $l.AutoSize = $true; $l.Location = New-Object System.Drawing.Point(16, 14)
    $script:modCars = New-Combo @((Item 'Off: the game''s own cars' '0'), (Item 'On: my picks below' '1')) $Settings.RealCars
    $script:modCars.Width = 210; $script:modCars.Location = New-Object System.Drawing.Point(140, 11)
    $ll = New-Object System.Windows.Forms.Label
    $ll.Text = 'Real logos'; $ll.Font = $headFont; $ll.ForeColor = $accent; $ll.AutoSize = $true; $ll.Location = New-Object System.Drawing.Point(16, 50)
    $script:modLogos = New-Combo @((Item 'Off: the game''s own badges' '0'), (Item 'On: cars left on Default' '1')) $Settings.RealLogos
    $script:modLogos.Width = 210; $script:modLogos.Location = New-Object System.Drawing.Point(140, 47)
    $ln = New-Object System.Windows.Forms.Label
    $ln.Text = 'Real makers'' badges on the game''s own cars. Modded ones are left alone.'; $ln.ForeColor = $muted; $ln.AutoSize = $true; $ln.Location = New-Object System.Drawing.Point(366, 51)
    foreach ($c in $ll, $script:modLogos) {
        $c.Tag = [string[]]@('Real logos', "The makers' own badges and stickers on every vehicle left on Default below, also with Modded cars off. By robin00795, 1.9. Names in menus stay the game's. Motorcycles take their badges from pictures all vehicles share. The first Play with it on downloads 0.3 GB, makes the logos from your own game files in about a minute and uses 5 GB of disk. It needs the modded cars' files too (3.6 GB, once).")
        $c.Add_MouseEnter($showAbout)
    }
    $script:modCarCount = New-Object System.Windows.Forms.Label
    $script:modCarCount.ForeColor = $muted; $script:modCarCount.AutoSize = $true; $script:modCarCount.Location = New-Object System.Drawing.Point(366, 15)
    $none = New-Object System.Windows.Forms.Button
    $none.Text = 'All back to default'; $none.Width = 170; $none.Height = 29; $none.Location = New-Object System.Drawing.Point(666, 10)
    foreach ($c in $l, $script:modCars) {
        $c.Tag = [string[]]@('Modded cars', "Off keeps your picks but plays with the game's own cars. The first Play with a pick downloads the car loader and its data (3.6 GB, once). If a car looks wrong, set it back to Default.")
        $c.Add_MouseEnter($showAbout)
    }
    $bar.Controls.AddRange(@($l, $script:modCars, $script:modCarCount, $none, $ll, $script:modLogos, $ln))
    $script:modCarPicks = [ordered]@{}
    foreach ($kind in $table | Select-Object -ExpandProperty Kind -Unique) {
        $p = New-Object System.Windows.Forms.TabPage
        $p.Text = $kind; $p.BackColor = $pageBack; $p.AutoScroll = $true
        [void]$kinds.TabPages.Add($p)
        $script:page = $p; $script:colY = @(14, 14)
        $cars = @($table | Where-Object Kind -eq $kind); $half = [Math]::Ceiling($cars.Count / 2)
        for ($i = 0; $i -lt $cars.Count; $i++) {
            $c = $cars[$i]; $script:col = [int]($i -ge $half)
            $items = @(Item 'Default' ''); $more = ''
            foreach ($o in $own | Where-Object Id -eq $c.Id | Sort-Object Key -Unique) { $items += Item $o.Name "own.$($o.Key)"; $more += " $($o.Name) is a model added on this PC." }
            if (-not $more) { $more = ' Nothing else is added for it yet.' }
            $now = "$(@($picks | Where-Object { $_ -like "$($c.Id)=*" }) -replace '^\w+=')"
            if ($now -like 'own.*' -and $now -notin @($items | ForEach-Object Value)) { $now = '' }
            $script:modCarPicks[$c.Id] = Add-Choice $c.Name $items "$now" "Default is the game's own $($c.Name).$more The choice changes every one of them in the city, from the next Play."
        }
    }
    $script:page = $outer
    foreach ($c in $script:modCarPicks.Values) {
        # (Picking a car is asking for it: the switch goes on by itself.)
        $c.Add_SelectedIndexChanged({ if ($this.SelectedItem.Value -and -not $script:modCarsQuiet) { $script:modCars.SelectedIndex = 1 }; Show-SqCarCount })
    }
    $none.Add_Click({
        $script:modCarsQuiet = $true
        try { foreach ($c in $script:modCarPicks.Values) { $c.SelectedIndex = 0 } } finally { $script:modCarsQuiet = $false }
        Show-SqCarCount
    })
    Show-SqCarCount
}
function Get-SqCarChoice { @($script:modCarPicks.Keys | Where-Object { $script:modCarPicks[$_].SelectedItem.Value } | ForEach-Object { "$_=$($script:modCarPicks[$_].SelectedItem.Value)" }) -join ',' }
function Show-SqCarCount {
    if ($script:modCarsQuiet) { return }
    $n = @($script:modCarPicks.Values | Where-Object { $_.SelectedItem.Value }).Count
    $script:modCarCount.Text = $(if ($n) { "$n of $($script:modCarPicks.Count) modded" } else { 'Nothing picked: all default' })
}

function Show-SqModState {
    # (Without Get-GameExe's file picker: this runs as the window opens.)
    $game = @((Get-Content -LiteralPath (Join-Path $here 'game-path.txt') -ErrorAction SilentlyContinue | Select-Object -First 1), 'D:\GTA6\game_scarlett_master.exe') |
        Where-Object { $_ -and (Test-Path -LiteralPath $_) } | Select-Object -First 1
    $cars = $false; try { if ($game) { $cars = Test-SqCars (Split-Path -Parent $game) (Get-SqStage $home_) } } catch { }
    $word = { param($b) if ($b) { 'installed' } else { 'not installed' } }
    $logos = $false; try { $logos = Test-SqLogos (Get-SqStage $home_) } catch { }

    foreach ($id in $script:sqBadges.Keys) {
        $there=$false
        try { $there=& $script:sqMods[$id].Test (Get-SqStage $home_) } catch {}
        $badge=$script:sqBadges[$id]
        $badge.Text=if ($there) {'Installed'} elseif ($id -eq 'KneeDown') {'Local ZIP'} else {'Not installed'}
        $badge.ForeColor=if ($there) {[SqSkin]::Teal} else {[SqSkin]::Muted}
    }
    $tk=$false
    try { $tk=Test-SqTrueKeys (Get-SqStage $home_) } catch {}
    $script:modState.Text="Car loader $(& $word $cars)  /  Logos $(& $word $logos)" + [Environment]::NewLine + "Truekeys $(& $word $tk)"
    Update-SqModSummary
}






) { $value = $Matches[1].Trim() }
        }
    }
    if ($value -in '', 'default', '105') {
        Set-KeyLines $file 'picture' @{ fov_first_vehicle = '110' }
    }
    [void][IO.Directory]::CreateDirectory($Stage)
    [IO.File]::WriteAllText($marker, 'Motorcycle camera preference: 110 degrees; manual F10 values preserved.')
}

# After a session with mods: one line on how they did, or '' when none was on.
function Get-SqModResult($Run, [string]$LauncherHome, [string]$GameDir) {
    if ($Run.Settings.VisfSolo -eq '1') { return 'VISF standalone session. Other story mods were paused.' }
    $on = @(); if (Test-SqCarsOn $Run.Settings) { $on += 'Modded cars' }; if (Test-SqLogosOn $Run.Settings) { $on += 'Real logos' }; foreach ($m in Get-SqModsOn $Run.Settings) { $on += $script:sqMods[$m].Name }
    if (-not $on -or $Run.Engine -ne 'squeegeeta') { return '' }
    $bin = Join-Path (Get-SqStage $LauncherHome) 'bin'; $say = @()
    $what = @($on | Where-Object { $_ -in 'Modded cars', 'Real logos' }) -join ' and '
    if ($what) {
        $log = Get-SqCarsLog $LauncherHome $GameDir $Run.Started
        $text = $(if ($log) { Get-Content -LiteralPath $log -Raw } else { '' })
        if ($text -match 'Lite: packs active') { $say += "$what worked." }
        elseif ($text -match 'leaving [a-z ]*stock') { $say += "$what did not start: the game used its own cars." }
        elseif (-not $text) { $say += "$what left no log." }
    }
    $log = Get-Item -LiteralPath (Join-Path $bin 'vise.log') -ErrorAction SilentlyContinue
    $vise = $(if ($log -and $log.LastWriteTime -ge $Run.Started) { Get-Content -LiteralPath $log.FullName -Raw } else { '' })
    # What each of VISE's writes there once it runs.
    $ready = [ordered]@{ Wheelies = 'Twelve O''Clock [\d.]+ \| ready'; CustomRadio = "loaded plugin 'gta6-custom-radio\.asi'"; Dashboard = '\[dashboard\] ready'; Emotes = 'vi-emotes-pose: ready'; ExtendedShops = "loaded plugin 'ExtendedShops"; KneeDown = 'bike_camera: loaded'; RealFlorida = '\[RealBrandsVI\] v[\d.]+ .* loaded' }
    foreach ($m in $ready.Keys) { if ($Run.Settings.$m -eq '1') { $say += "$($script:sqMods[$m].Name) $(if ($vise -match $ready[$m]) { 'worked.' } else { 'did not start.' })" } }
    if ($Run.Settings.Homestead -eq '1') {
        $log = Get-Item -LiteralPath (Join-Path $bin 'mods\Homestead\homestead.log') -ErrorAction SilentlyContinue
        $text = $(if ($log -and $log.LastWriteTime -ge $Run.Started) { (Get-Content -LiteralPath $log.FullName -Raw) -replace '(?s)^.*(?=loaded into process )' })
        if ($text -match 'Homestead stopped: ([^\r\n]+)') { $say += "Homestead stopped: $($Matches[1])" }
        elseif ($text -match 'loaded into process ') { $say += 'Homestead worked.' } else { $say += 'Homestead did not start.' }
    }
    if ($Run.Settings.BetterGps -eq '1') {
        $log = Get-Item -LiteralPath (Join-Path $bin 'mods\x3gps.log') -ErrorAction SilentlyContinue
        $text = $(if ($log -and $log.LastWriteTime -ge $Run.Started) { Get-Content -LiteralPath $log.FullName -Raw } else { '' })
        $say += "Better GPS $(if ($text -match 'improving waypoint routes') { 'worked.' } else { 'did not start.' })"
    }
    if ($Run.Settings.TrueKeys -eq '1') {
        # (Written each time it reads its bindings, a few seconds into the game.)
        $f = Get-Item -LiteralPath (Join-Path (Get-SqStage $LauncherHome) 'truekeys\truekeys-status.txt') -ErrorAction SilentlyContinue
        $text = $(if ($f -and $f.LastWriteTime -ge $Run.Started) { Get-Content -LiteralPath $f.FullName -Raw } else { '' })
        if ($text -match '(?m)^problems 0\b') { $say += 'Truekeys worked.' }
        elseif ($text -match '(?m)^note ([^\r\n]+)') { $say += "Truekeys ran, but could not read a line of its bindings: $($Matches[1])" }
        else { $say += 'Truekeys did not start.' }
    }
    $exit = 0; try { $exit = $Run.Larp.ExitCode } catch { }
    if ($exit) { $say = @("The game stopped with an error, with $($on -join ' and ') on: try it with them off (Mods tab).") + $say }
    return ($say -join ' ')
}
function Get-SqCarsLog([string]$LauncherHome, [string]$GameDir, $Since) {
    $stage = Get-SqStage $LauncherHome
    foreach ($d in "$stage\logs", "$stage\bin\logs", "$stage\bin\mods\logs", "$stage\bin", "$stage\bin\mods", $stage, "$GameDir\logs", $GameDir) {
        $f = Get-Item -LiteralPath (Join-Path $d 'opensix-mods.log') -ErrorAction SilentlyContinue
        if ($f -and $f.LastWriteTime -ge $Since) { return $f.FullName }
    }
}

# Everything the Mods tab installed, taken out: the pack's six files in game\mods (nothing else there) and the session's folder.
function Remove-SqMods([string]$LauncherHome, [string]$GameDir) {
    if (Get-Process squeegta, larp -ErrorAction SilentlyContinue) { throw 'Close the game before removing mods.' }
    $mods = Join-Path $GameDir 'mods'; $stage = Get-SqStage $LauncherHome
    # (Only a pack this launcher put there: its loader's copy says so.)
    if (Test-Path -LiteralPath "$stage\cars") {
        foreach ($n in @($script:sqCars.Files.Keys) + 'levels.pack') { if (Test-Path -LiteralPath "$mods\$n") { Remove-Item -LiteralPath "$mods\$n" -Force } }
        if ((Test-Path -LiteralPath $mods) -and -not (Get-ChildItem -LiteralPath $mods -Force)) { Remove-Item -LiteralPath $mods -Force }
    }
    $keys = "$stage\truekeys\truekeys.ini"
    if (Test-Path -LiteralPath $keys) { Copy-Item -LiteralPath $keys -Destination (Join-Path $LauncherHome 'truekeys.ini') -Force }
    # The radio's songs, links and settings stay (what it fetched by itself does not).
    $radio = Get-SqRadioFolder $stage; $kept = Join-Path $LauncherHome 'custom-radio'
    if ((Test-Path -LiteralPath $radio) -and -not (Test-Path -LiteralPath $kept)) {
        foreach ($n in 'cache', 'tools') { if (Test-Path -LiteralPath "$radio\$n") { Remove-Item -LiteralPath "$radio\$n" -Recurse -Force } }
        Move-Item -LiteralPath $radio -Destination $kept
    }
    # Extended shops: its settings and the record of what was bought.
    $shops = Get-SqShopsFolder $stage; $kept = Join-Path $LauncherHome 'extended-shops'
    if (Test-Path -LiteralPath $shops) {
        [void][IO.Directory]::CreateDirectory($kept)
        foreach ($n in 'ExtendedShops.ini', 'data') { if (Test-Path -LiteralPath "$shops\$n") { Copy-Item -LiteralPath "$shops\$n" -Destination $kept -Recurse -Force } }
    }
    if (Test-Path -LiteralPath $stage) { Remove-Item -LiteralPath $stage -Recurse -Force }
}

# ---- The Mods tab (on the page New-Page made)
. (Join-Path $PSScriptRoot 'VisfSession.ps1')
. (Join-Path $PSScriptRoot 'ModsView.ps1')
function Add-SqModsPage($Settings) {
    Add-SqModLibrary $Settings
    $remove=$script:sqRemove
    Show-SqModState
    $script:modInstall.Add_Click({
        if ($script:sqSetup) { $script:sqSetup.cancel = $true; return }
        if ($script:run) { & $say 'Close the game before changing mods.'; return }
        $s = Get-Chosen; Save-Settings $s
        if ($s.VisfSolo -eq '1') {
            try {
                & $say 'Checking the local VISF release...'
                Install-SqVisf (Get-SqStage $home_)
                & $say 'VISF is installed. Press Play.'
            } catch { & $say $_.Exception.Message } finally { Update-SqModSummary }
            return
        }
        $mods = @(Get-SqModsOn $s)
        if (-not (Test-SqCarsOn $s) -and -not (Test-SqLogosOn $s) -and -not $mods) { & $say 'Turn a mod on first, or pick a car on the Cars tab.'; return }
        $script:modInstall.Text = 'Stop'
        try {
            Invoke-SqModSetup $home_ (Split-Path -Parent (Get-GameExe)) (Test-SqCarsOn $s) $mods $true $say $(if (Test-SqLogosOn $s) { 'get' })
            & $say 'The mods are installed. Press Play.'
        } catch { & $say "Mods: $($_.Exception.Message)" }
        finally { $script:modInstall.Text = 'Install / update'; Show-SqModState }
    })
    $remove.Add_Click({
        if ($script:sqSetup -or $script:run) { & $say 'Close the game, or stop the download, first.'; return }
        $answer = [System.Windows.Forms.MessageBox]::Show("Uninstall all story mods, including VISF and the Cars tab downloads? The original VISF ZIP stays in Downloads.`n`nYour saves, Homestead's homes beside them, your radio's songs and links, your Truekeys keys and the game's own files stay.", 'Uninstall mods', 'YesNo', 'Question')
        if ($answer -ne 'Yes') { return }
        try {
            Remove-SqMods $home_ (Split-Path -Parent (Get-GameExe))
            $script:sqSession.SelectedIndex=0
            $script:modCars.SelectedIndex = 0; $script:modLogos.SelectedIndex = 0; foreach ($c in $script:modSwitch.Values) { $c.SelectedIndex = 0 }
            Save-Settings (Get-Chosen)
            & $say 'The mods are gone. Play is the normal game.'
        } catch { & $say "Mods: $($_.Exception.Message)" }
        Show-SqModState
    })
    # Closing the window ends a download (it goes on from there next time).
    $form.Add_FormClosing({ if ($script:sqSetup) { $script:sqSetup.cancel = $true } })
}

# ---- The Cars tab: a page per kind, each car by its name in the game with what it can be.
# Local upgrade only. No models or executable content are downloaded.
function Install-SqCrx91([string]$LauncherHome, [string]$Source) {
    $ErrorActionPreference = 'Stop'
    $live = Join-Path $LauncherHome 'own-cars'
    $backup = Join-Path $LauncherHome 'own-cars-before-crx91'
    if ((Test-Path -LiteralPath $backup) -or !(Test-Path -LiteralPath "$Source\own.bin")) { return }
    $old = @{
        'own-cars.txt' = '8C49FF18E225A1DFCE8025DF5C4348E338D8AC8532FA1EB79A8EB1DA1452AC40'
        'own-names.txt' = '4294AF40A348A98AE2B814713330E0701A2E200BFD303DD5128C12CF4DBC575A'
        'own-packs.bin' = 'E4EB057500072EBADFABB2BC963DDBA00E5801789669448555BB0F21CCA2949E'
        'own-packs.txt' = 'DB20C09FDBC6CFEE0442D1A4B589560ED8253535F45289FB2E08796ACBEF5380'
        'own-seats.txt' = 'E3B0C44298FC1C149AFBF4C8996FB92427AE41E4649B934CA495991B7852B855'
        'own.bin' = 'ECC0C4F533834A194261243E5F5BB8F369D4E215B1D7DF2C04E38AFC49C8D3D0'
    }
    $new = @{
        'own-cars.txt' = '59EB7E6FF4E5DEF73D842C5DFABDED43CB0EE4B2AEBB8EB7C7BA3D809E5AFF37'
        'own-names.txt' = '2DB76461E09CE1E5A6C517C65497C3027BA08C3CD4A14903A397C399A83FC99F'
        'own-packs.bin' = 'B7BDAA4EA6C1DAA64BD822B4ED250B44F37285901E78B617E8F2E892606C3F30'
        'own-packs.txt' = '775FA9C34ECE77F7E6505A8D95A4A91578D041B479B7447C6A445C2A9D698CC7'
        'own-seats.txt' = 'E3B0C44298FC1C149AFBF4C8996FB92427AE41E4649B934CA495991B7852B855'
        'own.bin' = '8B2C83216B8E16D6197C0099D7880F4A547D88C8A687AE9A6B386A9968365E33'
    }
    function Check-Pack($dir,$expected) {
        foreach ($file in $expected.Keys) {
            if ((Get-FileHash -LiteralPath (Join-Path $dir $file) -Algorithm SHA256).Hash -ne $expected[$file]) {
                throw "Unexpected $file in $dir. The upgrade requires the original own-17 and CR-X V2 packs."
            }
        }
    }
    if (Get-Process squeegta,larp,game_scarlett_master -ErrorAction SilentlyContinue) { return }
    if ([Windows.Forms.MessageBox]::Show("Install the local 1991 Honda CR-X Si V2 pack? This replaces the 1988 option and backs up the current pack. Choose No to keep it and ask again next launch.",'CR-X V2','YesNo','Question') -ne 'Yes') { return }
    Check-Pack $live $old
    $temp = Join-Path $LauncherHome ('crx91-' + [guid]::NewGuid())
    [void][IO.Directory]::CreateDirectory($temp)
    try {
        foreach ($file in $new.Keys) { [IO.File]::Copy((Join-Path $Source $file),(Join-Path $temp $file)) }
        Check-Pack $temp $new
        if (Get-Process squeegta,larp,game_scarlett_master -ErrorAction SilentlyContinue) { throw 'Close the game before installing CR-X V2.' }
        [IO.Directory]::Move($live,$backup)
        try { [IO.Directory]::Move($temp,$live) }
        catch { [IO.Directory]::Move($backup,$live); throw }
    } finally {
        if ([IO.Directory]::Exists($temp)) {
            foreach ($file in $new.Keys) { [IO.File]::Delete((Join-Path $temp $file)) }
            [IO.Directory]::Delete($temp)
        }
    }
}

function Add-SqCarsPage($Settings) {
    try {
        . (Join-Path $here 'scripts\CrxV3.ps1')
        Install-SqCrxV3 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V3\pack3')
    } catch { [void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'CR-X V3 installation failed') }
    try {
        . (Join-Path $here 'scripts\CrxV4.ps1')
        Install-SqCrxV4 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V4\pack4')
    } catch { [void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'CR-X V4 installation failed') }
    try {
        . (Join-Path $here 'scripts\CrxV5.ps1')
        Install-SqCrxV5 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V5\pack5')
    } catch { [void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'CR-X V5 installation failed') }
    try {
        . (Join-Path $here 'scripts\CrxV6.ps1')
        Install-SqCrxV6 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V6\pack6')
    } catch { [void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'CR-X V6 installation failed') }
    try {
        . (Join-Path $here 'scripts\CrxV8.ps1')
        Install-SqCrxV8 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V8\pack8')
    } catch { [void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'CR-X V8 installation failed') }
    try {
        . (Join-Path $here 'scripts\CrxV9.ps1')
        Install-SqCrxV9 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V9\pack9')
    } catch { [void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'CR-X V9 installation failed') }
    try {
        . (Join-Path $here 'scripts\CrxV10.ps1')
        Install-SqCrxV10 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V10\pack10')
    } catch { [void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'CR-X V10 installation failed') }
    try {
        . (Join-Path $here 'scripts\CrxV11.ps1')
        Install-SqCrxV11 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V11\pack11')
    } catch { [void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'CR-X V11 installation failed') }
    try {
        . (Join-Path $here 'scripts\CrxV12.ps1')
        Install-SqCrxV12 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V12\pack12')
    } catch { [void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'CR-X V12 installation failed') }
    try {
        . (Join-Path $here 'scripts\CrxV13.ps1')
        Install-SqCrxV13 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V13\pack13')
    } catch { [void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'CR-X V13 installation failed') }
    try {
        . (Join-Path $here 'scripts\CrxV14.ps1')
        Install-SqCrxV14 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V14\pack14')
    } catch { [void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'CR-X V14 installation failed') }
    try {
        . (Join-Path $here 'scripts\CrxV15.ps1')
        Install-SqCrxV15 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V15\pack15')
    } catch { [void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'CR-X V15 installation failed') }
    try {
        . (Join-Path $here 'scripts\CrxV16.ps1')
        Install-SqCrxV16 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V16\pack16')
    } catch { [void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'CR-X V16 installation failed') }
    try {
        . (Join-Path $here 'scripts\CrxV17.ps1')
        Install-SqCrxV17 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V17\pack17')
    } catch { [void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'CR-X V17 installation failed') }
    try {
        . (Join-Path $here 'scripts\CrxV18.ps1')
        Install-SqCrxV18 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V18\pack18')
    } catch { [void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'CR-X V18 installation failed') }
    try {
        . (Join-Path $here 'scripts\CrxV19.ps1')
        Install-SqCrxV19 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V19\pack19')
    } catch { [void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'CR-X V19 installation failed') }
    try {
        . (Join-Path $here 'scripts\CrxV20.ps1')
        Install-SqCrxV20 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V20\pack20')
        Install-SqCrxV21 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V21\pack21')
        Install-SqCrxV22 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V22\pack22')
        Install-SqCrxV23 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V23\pack23')
        Install-SqCrxV24 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V24\pack24')
        Install-SqCrxV25 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V25\pack25')
        Install-SqCrxV26 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V26\pack26')
        Install-SqCrxV27 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V27\pack27')
        Install-SqCrxV28 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V28\pack28')
        Install-SqCrxV29 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V29\pack29')
    } catch { [void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'CR-X V20/V21/V22/V23/V24/V25/V26/V27/V28/V29 installation failed') }
    try {
        . (Join-Path $here 'scripts\CrxLocal.ps1')
        Install-SqCrxLocal $home_
    } catch { [void][Windows.Forms.MessageBox]::Show($_.Exception.Message, 'CR-X update failed') }
    # Retire only the old CR-X callbacks left in a persistent stage.
    foreach ($version in 16..20) {
        $obsolete = Join-Path (Get-SqStage $home_) "bin\scripts\squeegta_crx$version.luau"
        if (Test-Path -LiteralPath $obsolete -PathType Leaf) { Remove-Item -LiteralPath $obsolete -ErrorAction Stop }
    }
    $source91 = Join-Path $env:USERPROFILE 'Documents\Codex\2026-12-20\new-chat\crx91\pack2'
    try { Install-SqCrx91 $home_ $source91 }
    catch { [void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'CR-X V2 installation failed') }

    $outer = $script:page; $outer.AutoScroll = $false
    $labelW = 150   # (Add-Row's, narrower here: the real cars' names are long.)
    $picks = @(Resolve-SqCrxChoice (Get-SqStage $home_) (Get-SqCarPicks $Settings.CarPicks)); $own = @(Get-SqOwnCars (Get-SqStage $home_))
    $table = @(Get-SqCarTable)
    $kinds = New-Object SqTabs; $kinds.Dock = 'Fill'
    $bar = New-Object System.Windows.Forms.Panel; $bar.Dock = 'Top'; $bar.Height = 84; $bar.BackColor = $pageBack
    $outer.Controls.Add($kinds); $outer.Controls.Add($bar)
    $l = New-Object System.Windows.Forms.Label
    $l.Text = 'Modded cars'; $l.Font = $headFont; $l.ForeColor = $accent; $l.AutoSize = $true; $l.Location = New-Object System.Drawing.Point(16, 14)
    $script:modCars = New-Combo @((Item 'Off: the game''s own cars' '0'), (Item 'On: my picks below' '1')) $Settings.RealCars
    $script:modCars.Width = 210; $script:modCars.Location = New-Object System.Drawing.Point(140, 11)
    $ll = New-Object System.Windows.Forms.Label
    $ll.Text = 'Real logos'; $ll.Font = $headFont; $ll.ForeColor = $accent; $ll.AutoSize = $true; $ll.Location = New-Object System.Drawing.Point(16, 50)
    $script:modLogos = New-Combo @((Item 'Off: the game''s own badges' '0'), (Item 'On: cars left on Default' '1')) $Settings.RealLogos
    $script:modLogos.Width = 210; $script:modLogos.Location = New-Object System.Drawing.Point(140, 47)
    $ln = New-Object System.Windows.Forms.Label
    $ln.Text = 'Real makers'' badges on the game''s own cars. Modded ones are left alone.'; $ln.ForeColor = $muted; $ln.AutoSize = $true; $ln.Location = New-Object System.Drawing.Point(366, 51)
    foreach ($c in $ll, $script:modLogos) {
        $c.Tag = [string[]]@('Real logos', "The makers' own badges and stickers on every vehicle left on Default below, also with Modded cars off. By robin00795, 1.9. Names in menus stay the game's. Motorcycles take their badges from pictures all vehicles share. The first Play with it on downloads 0.3 GB, makes the logos from your own game files in about a minute and uses 5 GB of disk. It needs the modded cars' files too (3.6 GB, once).")
        $c.Add_MouseEnter($showAbout)
    }
    $script:modCarCount = New-Object System.Windows.Forms.Label
    $script:modCarCount.ForeColor = $muted; $script:modCarCount.AutoSize = $true; $script:modCarCount.Location = New-Object System.Drawing.Point(366, 15)
    $none = New-Object System.Windows.Forms.Button
    $none.Text = 'All back to default'; $none.Width = 170; $none.Height = 29; $none.Location = New-Object System.Drawing.Point(666, 10)
    foreach ($c in $l, $script:modCars) {
        $c.Tag = [string[]]@('Modded cars', "Off keeps your picks but plays with the game's own cars. The first Play with a pick downloads the car loader and its data (3.6 GB, once). If a car looks wrong, set it back to Default.")
        $c.Add_MouseEnter($showAbout)
    }
    $bar.Controls.AddRange(@($l, $script:modCars, $script:modCarCount, $none, $ll, $script:modLogos, $ln))
    $script:modCarPicks = [ordered]@{}
    foreach ($kind in $table | Select-Object -ExpandProperty Kind -Unique) {
        $p = New-Object System.Windows.Forms.TabPage
        $p.Text = $kind; $p.BackColor = $pageBack; $p.AutoScroll = $true
        [void]$kinds.TabPages.Add($p)
        $script:page = $p; $script:colY = @(14, 14)
        $cars = @($table | Where-Object Kind -eq $kind); $half = [Math]::Ceiling($cars.Count / 2)
        for ($i = 0; $i -lt $cars.Count; $i++) {
            $c = $cars[$i]; $script:col = [int]($i -ge $half)
            $items = @(Item 'Default' ''); $more = ''
            foreach ($o in $own | Where-Object Id -eq $c.Id | Sort-Object Key -Unique) { $items += Item $o.Name "own.$($o.Key)"; $more += " $($o.Name) is a model added on this PC." }
            if (-not $more) { $more = ' Nothing else is added for it yet.' }
            $now = "$(@($picks | Where-Object { $_ -like "$($c.Id)=*" }) -replace '^\w+=')"
            if ($now -like 'own.*' -and $now -notin @($items | ForEach-Object Value)) { $now = '' }
            $script:modCarPicks[$c.Id] = Add-Choice $c.Name $items "$now" "Default is the game's own $($c.Name).$more The choice changes every one of them in the city, from the next Play."
        }
    }
    $script:page = $outer
    foreach ($c in $script:modCarPicks.Values) {
        # (Picking a car is asking for it: the switch goes on by itself.)
        $c.Add_SelectedIndexChanged({ if ($this.SelectedItem.Value -and -not $script:modCarsQuiet) { $script:modCars.SelectedIndex = 1 }; Show-SqCarCount })
    }
    $none.Add_Click({
        $script:modCarsQuiet = $true
        try { foreach ($c in $script:modCarPicks.Values) { $c.SelectedIndex = 0 } } finally { $script:modCarsQuiet = $false }
        Show-SqCarCount
    })
    Show-SqCarCount
}
function Get-SqCarChoice { @($script:modCarPicks.Keys | Where-Object { $script:modCarPicks[$_].SelectedItem.Value } | ForEach-Object { "$_=$($script:modCarPicks[$_].SelectedItem.Value)" }) -join ',' }
function Show-SqCarCount {
    if ($script:modCarsQuiet) { return }
    $n = @($script:modCarPicks.Values | Where-Object { $_.SelectedItem.Value }).Count
    $script:modCarCount.Text = $(if ($n) { "$n of $($script:modCarPicks.Count) modded" } else { 'Nothing picked: all default' })
}

function Show-SqModState {
    # (Without Get-GameExe's file picker: this runs as the window opens.)
    $game = @((Get-Content -LiteralPath (Join-Path $here 'game-path.txt') -ErrorAction SilentlyContinue | Select-Object -First 1), 'D:\GTA6\game_scarlett_master.exe') |
        Where-Object { $_ -and (Test-Path -LiteralPath $_) } | Select-Object -First 1
    $cars = $false; try { if ($game) { $cars = Test-SqCars (Split-Path -Parent $game) (Get-SqStage $home_) } } catch { }
    $word = { param($b) if ($b) { 'installed' } else { 'not installed' } }
    $logos = $false; try { $logos = Test-SqLogos (Get-SqStage $home_) } catch { }

    foreach ($id in $script:sqBadges.Keys) {
        $there=$false
        try { $there=& $script:sqMods[$id].Test (Get-SqStage $home_) } catch {}
        $badge=$script:sqBadges[$id]
        $badge.Text=if ($there) {'Installed'} elseif ($id -eq 'KneeDown') {'Local ZIP'} else {'Not installed'}
        $badge.ForeColor=if ($there) {[SqSkin]::Teal} else {[SqSkin]::Muted}
    }
    $tk=$false
    try { $tk=Test-SqTrueKeys (Get-SqStage $home_) } catch {}
    $script:modState.Text="Car loader $(& $word $cars)  /  Logos $(& $word $logos)" + [Environment]::NewLine + "Truekeys $(& $word $tk)"
    Update-SqModSummary
}






, ''); Line = $p[3] } }
    }
}

# Puts own.bin where levels.o6tail's trailer was, and the trailer behind it again (own.bin ends with the same one).
# Done again only when it changed. What is there is noted in cars\own-tail.txt: own.bin's checksum, the tail's size and
# checksum; 'writing' while it is not whole. (With the real logos on: Set-SqFitTail instead.)
function Set-SqOwnTail([string]$GameDir, [string]$Stage) {
    $tail = "$GameDir\mods\levels.o6tail"; $note = "$Stage\cars\own-tail.txt"; $own = Join-Path (Get-SqOwnFolder $Stage) 'own.bin'; $pack = "$GameDir\mods\levels.pack"
    if (Test-Path -LiteralPath $pack) {
        [IO.File]::WriteAllText($note, 'writing')
        if (Test-Path -LiteralPath $tail) { Remove-Item -LiteralPath $tail -Force }
        [IO.File]::Move($pack, $tail)
    }
    Write-SqTail $GameDir 'levels' $script:sqCars.Trailer $own $note
}
function Write-SqTail([string]$GameDir, [string]$Name, [long]$Trailer, [string]$Own, [string]$Note) {
    $tail = "$GameDir\mods\$Name.o6tail"
    $sum = $(if (Test-Path -LiteralPath $own) { (Get-FileHash -LiteralPath $own -Algorithm SHA256).Hash } else { '-' })
    $was = $(if (Test-Path -LiteralPath $note) { ([IO.File]::ReadAllText($note)).Split(' ') } else { @('') })
    if ($was.Length -eq 3 -and $was[0] -eq $sum -and (Get-Item -LiteralPath $tail).Length -eq [long]$was[1]) { return }
    [IO.File]::WriteAllText($note, 'writing')
    $out = [IO.File]::Open($tail, 'Open', 'ReadWrite')
    try {
        $out.SetLength($script:sqCars.Files["$Name.o6tail"] - $Trailer); [void]$out.Seek(0, 'End')
        if (Test-Path -LiteralPath $own) {
            $in = [IO.File]::OpenRead($own); try { $in.CopyTo($out, 4MB) } finally { $in.Dispose() }
            $out.SetLength($out.Length - $Trailer); [void]$out.Seek(0, 'End')
        }
        # (The trailer is the game's archive's own end.)
        $in = [IO.File]::OpenRead("$GameDir\$Name.rpf"); try { [void]$in.Seek(-$Trailer, 'End'); $in.CopyTo($out) } finally { $in.Dispose() }
        $size = $out.Length
    } finally { $out.Dispose() }
    [IO.File]::WriteAllText($note, "$sum $size $((Get-FileHash -LiteralPath $tail -Algorithm SHA256).Hash)")
}

# Shop parts of the player's own models that hide the car's own pieces (the CR-X's SiR bumper: also its lamps and front
# wings): the game keeps those lists in one file of packs.rpf for all its vehicles. own-packs.bin has it with theirs, for
# packs.o6tail as own.bin is for levels.o6tail; own-packs.txt a line for every mix of the models that have some (keys with
# + between, tab, line). Gives every matching redirect (hidden bones and optional model-specific variation tables).
function Set-SqOwnPacks([string]$GameDir, [string]$Stage, [string[]]$Keys) {
    $dir = Get-SqOwnFolder $Stage; $own = "$dir\own-packs.bin"; $note = "$Stage\cars\own-packs-tail.txt"; $there = (Test-Path -LiteralPath $own) -and (Test-Path -LiteralPath "$dir\own-packs.txt")
    if ($there -or (Test-Path -LiteralPath $note)) { Write-SqTail $GameDir 'packs' $script:sqCars.PacksTrailer $own $note }
    if (-not $there) { return }
    $lines = @([IO.File]::ReadAllLines("$dir\own-packs.txt") | Where-Object { $_ -match '^[\w+]+\tredirect \w+ \w+ \w+ ' })
    $have = @($lines | ForEach-Object { $_.Split("`t")[0].Split('+') } | Sort-Object -Unique)
    $mix = @($Keys | Where-Object { $_ -in $have } | Sort-Object -Unique) -join '+'
    if ($mix) { @($lines | Where-Object { (@($_.Split("`t")[0].Split('+') | Sort-Object) -join '+') -eq $mix } | ForEach-Object { $_.Split("`t")[1] }) -join "`r`n" }
}

# With the real logos on: a levels.o6tail with only the data the list needs, made by the engine (squeegta car-files,
# crates/larp-logos tail.rs), which writes the list with the new places. The loader refuses the whole file past 4 GB, and
# the pack, own.bin and the logos are 5.1 GB together. The pack's data waits beside it as levels.pack, without its
# trailer; Set-SqOwnTail puts it back when the logos are off.
function Set-SqFitTail([string]$GameDir, [string]$Stage, [string]$Engine, [string]$List) {
    $mods = "$GameDir\mods"; $tail = "$mods\levels.o6tail"; $pack = "$mods\levels.pack"; $note = "$Stage\cars\own-tail.txt"; $own = Join-Path (Get-SqOwnFolder $Stage) 'own.bin'
    $all = "$Stage\cars\list-all.txt"; $fit = "$Stage\cars\list-fit.txt"
    [IO.File]::WriteAllText($all, $List, [Text.Encoding]::ASCII)
    $sum = @($all, $own, "$Stage\logos\models.txt" | ForEach-Object { if (Test-Path -LiteralPath $_) { (Get-FileHash -LiteralPath $_ -Algorithm SHA256).Hash } else { '-' } }) -join '+'
    $was = $(if (Test-Path -LiteralPath $note) { ([IO.File]::ReadAllText($note)).Split(' ') } else { @('') })
    if (-not ($was.Length -eq 3 -and $was[0] -eq $sum -and (Test-Path -LiteralPath $pack) -and (Test-Path -LiteralPath $fit) -and (Test-Path -LiteralPath $tail) -and (Get-Item -LiteralPath $tail).Length -eq [long]$was[1])) {
        [IO.File]::WriteAllText($note, 'writing')
        if (-not (Test-Path -LiteralPath $pack)) {
            $f = [IO.File]::Open($tail, 'Open', 'ReadWrite'); try { $f.SetLength($script:sqCars.Files['levels.o6tail'] - $script:sqCars.Trailer) } finally { $f.Dispose() }
            [IO.File]::Move($tail, $pack)
        }
        $done = Invoke-SqCarFiles $Engine @('car-files', '--game', $GameDir, '--pack', $pack, '--logos', "$Stage\logos\models.bin", '--trailer', $script:sqCars.Trailer, '--list', $all, '--lines', $fit, '--out', $tail, $(if (Test-Path -LiteralPath $own) { '--own', $own }))
        if ($done -notmatch '(?m)^fitted (\d+) ([0-9A-F]{64}) \d+ (\d+)') { throw 'Real logos: the car files could not be put together.' }
        [IO.File]::WriteAllText($note, "$sum $($Matches[1]) $($Matches[2])")
    }
    Copy-Item -LiteralPath $fit -Destination "$mods\opensix-lite.txt" -Force
}
function Invoke-SqCarFiles([string]$Engine, [object[]]$Say) {
    $psi = New-Object Diagnostics.ProcessStartInfo
    $psi.FileName = $Engine; $psi.Arguments = @($Say | ForEach-Object { $_ } | Where-Object { $null -ne $_ } | ForEach-Object { "`"$_`"" }) -join ' '
    $psi.UseShellExecute = $false; $psi.CreateNoWindow = $true; $psi.RedirectStandardError = $true; $psi.RedirectStandardOutput = $true
    $p = [Diagnostics.Process]::Start($psi)
    try {
        $why = $p.StandardError.ReadToEndAsync(); $out = $p.StandardOutput.ReadToEnd(); $p.WaitForExit()
        if ($p.ExitCode -ne 0) { throw "Real logos: the car files could not be put together. $("$($why.Result)".Trim())" }
        return $out
    } finally { $p.Dispose() }
}

# The real logos' lines (logos\models.txt: entry, tab, line) for every vehicle left on its default. Their places are
# counted as if the models stood right behind the pack; own.bin is before them when there is one.
function Get-SqLogoLines([string]$Stage, [string[]]$Picked, $Taken) {
    $own = Join-Path (Get-SqOwnFolder $Stage) 'own.bin'; $shift = 0L
    if (Test-Path -LiteralPath $own) { $shift = ((Get-Item -LiteralPath $own).Length - $script:sqCars.Trailer) / 16 }
    # An entry is a vehicle's by its name: growler_hi.zft, growler_bonnet_01_mid.zft. (sandkingxt is not sandking.)
    $not = $(if ($Picked) { '^(' + (@($Picked | ForEach-Object { [regex]::Escape($_) }) -join '|') + ')[_.]' })
    foreach ($l in [IO.File]::ReadAllLines("$Stage\logos\models.txt")) {
        $name, $line = $l.Split("`t"); $f = $line.Split(' ')
        if (($not -and $name -match $not) -or $Taken["$($f[1]) $($f[2])"]) { continue }
        # The record's place: 4 bytes at 12, low byte first, in 16s.
        $h = $f[4]; $at = [Convert]::ToInt64($h.Substring(30, 2) + $h.Substring(28, 2) + $h.Substring(26, 2) + $h.Substring(24, 2), 16) + $shift
        $f[4] = $h.Substring(0, 24) + [BitConverter]::ToString([BitConverter]::GetBytes([uint32]$at)).Replace('-', '') + $h.Substring(32)
        $f -join ' '
    }
}

# Writes game\mods' list with the chosen models only, and each archive's shared table made for them (its cars' size and lamp
# glow). Nothing of the pack's own cars: its shared files name the pack's rims, and a car without the pack's parts file has
# none of them (134 cars lost theirs).
function Set-SqCarList([string]$GameDir, [string]$Stage, [string[]]$Cars, [bool]$Logos, [string]$Engine) {
    $crxPick = $Cars | Where-Object { $_ -in @('blista2=own.crx91','blista2=own.crxsir','blista2=own.crx88','blista2=own.crxhybrid') } | Select-Object -First 1
    $crxSelected = [bool]$crxPick
    if ($crxSelected) {
        . (Join-Path $PSScriptRoot 'CrxV6.ps1')
        $crxExpected = Update-SqCrxSession $Stage
        . (Join-Path $PSScriptRoot 'CrxV8.ps1')
        $crxExpected = Update-SqCrxV8Session $Stage $crxExpected
        . (Join-Path $PSScriptRoot 'CrxV9.ps1')
        $crxExpected = Update-SqCrxV9Session $Stage $crxExpected
        . (Join-Path $PSScriptRoot 'CrxV10.ps1')
        $crxExpected = Update-SqCrxV10Session $Stage $crxExpected
        . (Join-Path $PSScriptRoot 'CrxV11.ps1')
        $crxExpected = Update-SqCrxV11Session $Stage $crxExpected
        . (Join-Path $PSScriptRoot 'CrxV12.ps1')
        $crxExpected = Update-SqCrxV12Session $Stage $crxExpected
        . (Join-Path $PSScriptRoot 'CrxV13.ps1')
        $crxExpected = Update-SqCrxV13Session $Stage $crxExpected
        . (Join-Path $PSScriptRoot 'CrxV14.ps1')
        $crxExpected = Update-SqCrxV14Session $Stage $crxExpected
        . (Join-Path $PSScriptRoot 'CrxV15.ps1')
        $crxExpected = Update-SqCrxV15Session $Stage $crxExpected
        . (Join-Path $PSScriptRoot 'CrxV16.ps1')
        $crxExpected = Update-SqCrxV16Session $Stage $crxExpected
        . (Join-Path $PSScriptRoot 'CrxV17.ps1')
        $crxExpected = Update-SqCrxV17Session $Stage $crxExpected
        . (Join-Path $PSScriptRoot 'CrxV18.ps1')
        $crxExpected = Update-SqCrxV18Session $Stage $crxExpected
        . (Join-Path $PSScriptRoot 'CrxV19.ps1')
        $crxExpected = Update-SqCrxV19Session $Stage $crxExpected
        . (Join-Path $PSScriptRoot 'CrxV20.ps1')
        $crxExpected = Update-SqCrxV20Session $Stage $crxExpected
        $crxExpected = Update-SqCrxV21Session $Stage $crxExpected
        $crxExpected = Update-SqCrxV22Session $Stage $crxExpected
        $crxExpected = Update-SqCrxV23Session $Stage $crxExpected
        $crxExpected = Update-SqCrxV24Session $Stage $crxExpected
        $crxExpected = Update-SqCrxV25Session $Stage $crxExpected
        $crxExpected = Update-SqCrxV26Session $Stage $crxExpected
        $crxExpected = Update-SqCrxV27Session $Stage $crxExpected
        $crxExpected = Update-SqCrxV28Session $Stage $crxExpected
        $crxExpected = Update-SqCrxV29Session $Stage $crxExpected
        . (Join-Path $PSScriptRoot 'CrxLocal.ps1')
        $crxExpected = Update-SqCrxLocalSession $Stage $crxExpected
        $Cars = @(Resolve-SqCrxChoice $Stage $Cars)
        $crxPick = $Cars | Where-Object { $_ -like 'blista2=own.crx*' } | Select-Object -First 1
    }
    $ownPicks = @($Cars | Where-Object { $_ -like '*=own.*' })
    foreach ($n in $script:sqCarsKept) {
        if (-not (Test-Path -LiteralPath "$Stage\cars\$n")) { Copy-Item -LiteralPath "$GameDir\mods\$n" -Destination "$Stage\cars\$n" }
    }
    $kept = "$Stage\cars\opensix-lite.txt"
    if ((Get-FileHash -LiteralPath $kept -Algorithm SHA256).Hash -ne $script:sqCars.List) { throw 'Modded cars: the pack''s list was changed. Uninstall mods, then Install.' }
    $lines = [IO.File]::ReadAllLines($kept)
    $ownAll = @(Get-SqOwnCars $Stage)
    $mine = @($ownAll | Where-Object { "$($_.Id)=own.$($_.Key)" -in $ownPicks }); $own = @($mine | ForEach-Object Line)
    $tables = @{}
    if (-not $Logos -and ($own -or (Test-Path -LiteralPath "$GameDir\mods\levels.pack"))) { Set-SqOwnTail $GameDir $Stage }
    if ($own) {
        foreach ($a in $mine | Group-Object { $_.Line.Split(' ')[1] }) {
            $mix = @($a.Group | ForEach-Object Key | Sort-Object -Unique) -join '+'
            $c = @($ownAll | Where-Object { $_.Id -eq "*$($a.Name)" -and (@($_.Key.Split('+') | Sort-Object) -join '+') -eq $mix })
            if (-not $c) { throw "Modded cars: launcher\own-cars has no table for $mix. Make it again with squeecars build." }
            $f = $c[0].Line.Split(' '); $tables["$($f[1]) $($f[2])"] = $c[0].Line
        }
    }
    $out = New-Object Text.StringBuilder
    foreach ($l in $lines) { if ($l -notmatch '^(redirect|add) ') { [void]$out.Append($l).Append("`r`n") } }
    foreach ($l in @($own) + @($tables.Values)) { if ($l) { [void]$out.Append($l).Append("`r`n") } }
    if ($Logos) {
        # The pack's and the player's own lines go first: an entry one of them has gets no logo.
        $taken = @{}; foreach ($l in $out.ToString() -split "`r`n") { $f = $l.Split(' '); if ($f[0] -eq 'redirect') { $taken["$($f[1]) $($f[2])"] = 1 } }
        foreach ($l in Get-SqLogoLines $Stage @($Cars | Where-Object { $_ } | ForEach-Object { $_.Split('=')[0] }) $taken) { [void]$out.Append($l).Append("`r`n") }
    }
    if ($Logos) { Set-SqFitTail $GameDir $Stage $Engine $out.ToString() }
    else { [IO.File]::WriteAllText("$GameDir\mods\opensix-lite.txt", $out.ToString(), [Text.Encoding]::ASCII) }
    $line = Set-SqOwnPacks $GameDir $Stage @($mine | ForEach-Object Key)
    if ($line) { [IO.File]::AppendAllText("$GameDir\mods\opensix-lite.txt", "$line`r`n", [Text.Encoding]::ASCII) }
    if ($crxSelected) { Confirm-SqCrxSession $Stage $crxExpected ($crxPick.Split('.')[-1]) }
    if (Test-Path -LiteralPath "$GameDir\mods\e60.engine") { Remove-Item -LiteralPath "$GameDir\mods\e60.engine" -Force }
}

function Get-SqStage([string]$LauncherHome) { Join-Path $LauncherHome 'mods-session' }

# Every file of the pack there, at its size.
function Test-SqCars([string]$GameDir, [string]$Stage) {
    if (-not (Test-Path -LiteralPath (Join-Path $Stage 'cars\opensix_lite.dll'))) { return $false }
    foreach ($n in $script:sqCars.Files.Keys) {
        $at = Join-Path $GameDir "mods\$n"
        # (With the real logos in use the pack's data is beside it: Set-SqFitTail.)
        $pack = Get-Item -LiteralPath (Join-Path $GameDir 'mods\levels.pack') -ErrorAction SilentlyContinue
        if ($n -eq 'levels.o6tail' -and $pack -and $pack.Length -eq $script:sqCars.Files[$n] - $script:sqCars.Trailer) { continue }
        # (These two change with the Cars tab's choices: the originals are kept with the loader.)
        if ($n -in $script:sqCarsKept -and (Test-Path -LiteralPath "$Stage\cars\$n")) { $at = "$Stage\cars\$n" }
        $f = Get-Item -LiteralPath $at -ErrorAction SilentlyContinue
        # (With the player's own models in it the tail has another size: Set-SqOwnTail sees to it.)
        if ($f -and $n -eq 'levels.o6tail' -and (Test-Path -LiteralPath "$Stage\cars\own-tail.txt") -and $f.Length -ge $script:sqCars.Files[$n] - $script:sqCars.Trailer) { continue }
        if ($f -and $n -eq 'packs.o6tail' -and (Test-Path -LiteralPath "$Stage\cars\own-packs-tail.txt") -and $f.Length -ge $script:sqCars.Files[$n] - $script:sqCars.PacksTrailer) { continue }
        if (-not $f -or $f.Length -ne $script:sqCars.Files[$n]) { return $false }
    }
    return $true
}
function Test-SqPackage([string]$Stage, [string]$Id) {
    $rec = Join-Path $Stage "packages\$Id\installed.json"
    if (-not (Test-Path -LiteralPath $rec)) { return $false }
    $r = Get-Content -LiteralPath $rec -Raw | ConvertFrom-Json
    Test-Path -LiteralPath (Join-Path $Stage "packages\$Id\$($r.folder)\payload")
}
function Test-SqWheelies([string]$Stage) { (Test-SqPackage $Stage 'VISE') -and (Test-SqPackage $Stage 'Wheelies') }

# One file, resumed where an earlier try stopped, its size and checksum checked.
function Get-SqFile([string]$Url, [string]$To, [long]$Size, [string]$Sha, [string]$What, $Shared) {
    $have = { $f = Get-Item -LiteralPath $To -ErrorAction SilentlyContinue; if ($f) { $f.Length } else { 0L } }
    if ((& $have) -gt $Size) { Remove-Item -LiteralPath $To -Force }
    if ((& $have) -lt $Size) {
        $curl = Join-Path $env:SystemRoot 'System32\curl.exe'
        if (-not (Test-Path -LiteralPath $curl)) { throw 'Windows'' curl.exe is missing (it comes with Windows 10 and 11).' }
        $psi = New-Object Diagnostics.ProcessStartInfo
        $psi.FileName = $curl
        $psi.Arguments = "--fail --location --silent --retry 8 --retry-delay 3 --continue-at - --output `"$To`" `"$Url`""
        $psi.UseShellExecute = $false; $psi.CreateNoWindow = $true
        $p = [Diagnostics.Process]::Start($psi)
        try {
            while (-not $p.WaitForExit(500)) {
                if ($Shared.cancel) { $p.Kill(); $p.WaitForExit(); throw 'Stopped. It goes on from here next time.' }
                $Shared.message = '{0}: {1:N1} of {2:N1} GB' -f $What, ((& $have) / 1GB), ($Size / 1GB)
            }
            if ($p.ExitCode -ne 0) { throw "$What did not download (curl error $($p.ExitCode)). Try again: it goes on from where it stopped." }
        } finally { $p.Dispose() }
    }
    $Shared.message = "${What}: checking"
    if ((& $have) -ne $Size -or (Get-FileHash -LiteralPath $To -Algorithm SHA256).Hash -ne $Sha) {
        Remove-Item -LiteralPath $To -Force
        throw "$What came damaged or changed, and was deleted. Try again."
    }
}

function Install-SqCars([string]$GameDir, [string]$Stage, $Shared) {
    if (Test-SqCars $GameDir $Stage) { return }
    foreach ($n in $script:sqCars.Game.Keys) {
        $f = Get-Item -LiteralPath (Join-Path $GameDir $n) -ErrorAction SilentlyContinue
        if (-not $f -or $f.Length -ne $script:sqCars.Game[$n]) { throw "Modded cars is made for game version 1.0.2.1, and your $n is not that version's." }
    }
    $mods = Join-Path $GameDir 'mods'
    foreach ($n in 'opensix-redirects.txt', 'levels.rpf', 'packs.rpf') {
        if (Test-Path -LiteralPath (Join-Path $mods $n)) { throw "Another mod is already in $mods ($n). Move it away first." }
    }
    $load = Join-Path $Stage 'packages\RealCars'
    [void][IO.Directory]::CreateDirectory($load)
    # (Both parts, and the first grown by the second.)
    $needs = @(@($load, 4GB), @($GameDir, 4GB))
    if ([IO.Path]::GetPathRoot($load) -eq [IO.Path]::GetPathRoot($GameDir)) { $needs = @(, @($GameDir, 6GB)) }
    foreach ($need in $needs) {
        $drive = New-Object IO.DriveInfo ([IO.Path]::GetPathRoot($need[0]))
        if ($drive.AvailableFreeSpace -lt $need[1]) { throw "Modded cars needs $($need[1] / 1GB) GB free on $($drive.Name) to install (3.7 GB after)." }
    }
    $i = 0
    $parts = foreach ($p in $script:sqCars.Parts) {
        $i++; $to = Join-Path $load $p.Name
        Get-SqFile "$($script:sqCars.Url)/$($p.Name)" $to $p.Size $p.Sha "Modded cars, part $i of 3" $Shared
        $to
    }
    $x = $script:sqCars.Extras; $zip = Join-Path $load $x.Name
    Get-SqFile "$($script:sqCars.Url)/$($x.Name)" $zip $x.Size $x.Sha 'Modded cars, part 3 of 3' $Shared
    $Shared.message = 'Modded cars: putting the files together'
    $open = Join-Path $load 'open'
    if (Test-Path -LiteralPath $open) { Remove-Item -LiteralPath $open -Recurse -Force }
    Expand-ModZip $zip $open
    $dll = Join-Path $open 'vodka\xinput1_4.dll'
    if ((Get-FileHash -LiteralPath $dll -Algorithm SHA256).Hash -ne $script:sqCars.Loader) { throw 'Modded cars: its loader is not the one checked for this launcher.' }
    # The second part is written behind the first; stopped in the middle, the first is too long and is fetched again.
    $a = [IO.File]::Open($parts[0], 'Append', 'Write')
    try { $b = [IO.File]::OpenRead($parts[1]); try { $b.CopyTo($a, 4MB) } finally { $b.Dispose() } } finally { $a.Dispose() }
    [void][IO.Directory]::CreateDirectory($mods)
    foreach ($n in $script:sqCars.Files.Keys) {
        $from = if ($n -eq 'levels.o6tail') { $parts[0] } else { Join-Path $open "mods\$n" }
        Move-SqFile $from (Join-Path $mods $n)
    }
    foreach ($n in "$mods\levels.pack", "$Stage\cars\own-tail.txt", "$Stage\cars\own-packs-tail.txt") { if (Test-Path -LiteralPath $n) { Remove-Item -LiteralPath $n -Force } }
    [void][IO.Directory]::CreateDirectory((Join-Path $Stage 'cars'))
    foreach ($n in $script:sqCarsKept) { Copy-Item -LiteralPath "$mods\$n" -Destination "$Stage\cars\$n" -Force }
    Move-SqFile $dll (Join-Path $Stage 'cars\opensix_lite.dll')
    Remove-Item -LiteralPath $load -Recurse -Force
    if (-not (Test-SqCars $GameDir $Stage)) { throw 'Modded cars did not install completely. An antivirus may have removed a file: add the exceptions (Check my PC), then try again.' }
}
function Move-SqFile([string]$From, [string]$To) {
    if (Test-Path -LiteralPath $To) { Remove-Item -LiteralPath $To -Force }
    Move-Item -LiteralPath $From -Destination $To
}

# VISE or Twelve O'Clock: the newest release, its checksum checked.
function Install-SqPackage([string]$Stage, [string]$Id, [string[]]$Want, [string]$Saying, [bool]$Refresh, $Shared) {
    if ($Shared.cancel) { throw 'Stopped.' }
    $script:packages['Wheelies'] = @('ywsav/twelve-oclock', '^Twelve-OClock-[\d.]+\.zip$', 'TwelveOClock')
    $Shared.message = $Saying
    $record = Get-ModPackage $Stage $Id $Refresh
    $file = "$Stage\packages\$Id\installed.json"
    $old = Read-ObjectFile $file
    if ($old.folder -eq $record.folder) { return }
    $payload = "$Stage\packages\$Id\$($record.folder)\payload"
    foreach ($w in $Want) {
        if (@(Get-ChildItem -LiteralPath $payload -Recurse -File -Filter $w).Count -ne 1) { throw "${Id}: $w is not in the download as expected (antivirus, or a changed release)." }
    }
    Write-ProfileText $file ($record | ConvertTo-Json)
    if ($old.folder -match '^[0-9a-f-]{36}$') { Remove-Item -LiteralPath "$Stage\packages\$Id\$($old.folder)" -Recurse -Force -ErrorAction SilentlyContinue }
}

# Unpacks what $Where gives a place for (a file's path in the ZIP in, its place out or nothing); $Keep: never over what is there.
function Expand-SqZip([string]$Zip, [string]$What, $Shared, [scriptblock]$Where, [scriptblock]$Keep) {
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $z = [IO.Compression.ZipFile]::OpenRead($Zip)
    try {
        $n = 0
        foreach ($e in $z.Entries) {
            if ($Shared.cancel) { throw 'Stopped.' }
            if ((++$n) % 25 -eq 1) { $Shared.message = "${What}: unpacking, $n of $($z.Entries.Count)" }
            if (-not $e.Name -or $e.FullName -match '\.\.|:|^[\\/]') { continue }
            $to = & $Where $e.FullName
            if (-not $to -or ($Keep -and (& $Keep $e.FullName) -and (Test-Path -LiteralPath $to))) { continue }
            [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($to))
            [IO.Compression.ZipFileExtensions]::ExtractToFile($e, $to, $true)
        }
    } finally { $z.Dispose() }
}
function Test-SqFile([string]$File, [string]$Sha) { (Test-Path -LiteralPath $File) -and (Get-FileHash -LiteralPath $File -Algorithm SHA256).Hash -eq $Sha }

# Custom radio: its plugin in radio\, its folder (songs, links, settings) straight where the session has it.
function Get-SqRadioFolder([string]$Stage) { "$Stage\bin\plugins\gta6-custom-radio" }
function Test-SqRadio([string]$Stage) { (Test-SqFile "$Stage\radio\gta6-custom-radio.asi" $script:sqRadio.Asi) -and (Test-Path -LiteralPath "$(Get-SqRadioFolder $Stage)\radio.ini") }
function Install-SqRadio([string]$Stage, $Shared) {
    if (Test-SqRadio $Stage) { return }
    $dir = "$Stage\radio"; $zip = "$dir\radio.zip"; $data = Get-SqRadioFolder $Stage; [void][IO.Directory]::CreateDirectory($dir)
    # The player's own from before an uninstall first: what is there stays.
    $kept = Join-Path (Split-Path -Parent $Stage) 'custom-radio'
    if ((Test-Path -LiteralPath $kept) -and -not (Test-Path -LiteralPath $data)) { [void][IO.Directory]::CreateDirectory("$Stage\bin\plugins"); Move-Item -LiteralPath $kept -Destination $data }
    Get-SqFile $script:sqRadio.Url $zip $script:sqRadio.Size $script:sqRadio.Sha 'Custom radio' $Shared
    Expand-SqZip $zip 'Custom radio' $Shared {
        param($n)
        if ($n -eq 'GTA6-Custom-Radio/plugins/gta6-custom-radio.asi') { "$dir\gta6-custom-radio.asi" }
        elseif ($n -match '^GTA6-Custom-Radio/plugins/gta6-custom-radio/(?!linux-bridge/)(.+)$' -and $n -notmatch '\.(exe|py|cmd)$') { "$data\$($Matches[1].Replace('/', '\'))" }
    } { param($n) $n -match '/(radio\.ini|youtube\.txt|streams\.txt)$' }
    [void][IO.Directory]::CreateDirectory("$data\music")
    Remove-Item -LiteralPath $zip -Force
    if (-not (Test-SqRadio $Stage)) { throw 'Custom radio did not install completely. An antivirus may have removed it: add the exceptions (Check my PC), then try again.' }
}

# VI Emotes: its plugin and script in emotes\, its 600 MB of animations straight where the session has them (nothing reads
# them without the script). installed.txt comes last.
function Test-SqEmotes([string]$Stage) {
    $done = "$Stage\emotes\installed.txt"
    (Test-Path -LiteralPath $done) -and [IO.File]::ReadAllText($done) -eq $script:sqEmotes.Sha -and (Test-Path -LiteralPath "$Stage\bin\scripts\vi_emotes\poses") -and
        (Test-Path -LiteralPath "$Stage\emotes\vi_emotes.luau") -and (Test-SqFile "$Stage\emotes\vi-emotes-pose.asi" $script:sqEmotes.Asi)
}
function Install-SqEmotes([string]$Stage, $Shared) {
    if (Test-SqEmotes $Stage) { return }
    $dir = "$Stage\emotes"; $zip = "$dir\emotes.zip"; [void][IO.Directory]::CreateDirectory($dir)
    $drive = New-Object IO.DriveInfo ([IO.Path]::GetPathRoot($dir))
    if ($drive.AvailableFreeSpace -lt 2GB) { throw "Emotes needs 2 GB free on $($drive.Name) to install (0.6 GB after)." }
    Get-SqFile $script:sqEmotes.Url $zip $script:sqEmotes.Size $script:sqEmotes.Sha 'Emotes' $Shared
    Expand-SqZip $zip 'Emotes' $Shared {
        param($n)
        if ($n -in 'plugins/vi-emotes-pose.asi', 'scripts/vi_emotes.luau') { "$dir\$($n.Split('/')[-1])" }
        elseif ($n -match '^(plugins/vi-emotes-pose\.ini$|scripts/|vi_emotes/)' -and $n -notmatch '\.(exe|dll|ps1|cmd|bat|vbs)$') { "$Stage\bin\$($n.Replace('/', '\'))" }
    } { param($n) $n -match '\.ini$' }
    [IO.File]::WriteAllText("$dir\installed.txt", $script:sqEmotes.Sha)
    Remove-Item -LiteralPath $zip -Force
    if (-not (Test-SqEmotes $Stage)) { throw 'Emotes did not install completely. An antivirus may have removed it: add the exceptions (Check my PC), then try again.' }
}

# Homestead: its program in homestead\, its data straight where the session has it (95 MB in 3,400 small files, not copied
# again at every Play; without the program nothing reads it). installed.txt comes last.
function Test-SqHomestead([string]$Stage) {
    $f = "$Stage\homestead\homestead.dll"; $done = "$Stage\homestead\installed.txt"
    (Test-Path -LiteralPath $done) -and [IO.File]::ReadAllText($done) -eq $script:sqHomestead.Sha -and (Test-Path -LiteralPath "$Stage\bin\mods\Homestead\furnishings.tsv") -and
        (Test-Path -LiteralPath $f) -and (Get-FileHash -LiteralPath $f -Algorithm SHA256).Hash -eq $script:sqHomestead.Dll
}
function Install-SqHomestead([string]$Stage, $Shared) {
    if (Test-SqHomestead $Stage) { return }
    $dir = "$Stage\homestead"; $zip = "$dir\homestead.zip"; $mods = "$Stage\bin\mods"
    foreach ($d in $dir, $mods) { [void][IO.Directory]::CreateDirectory($d) }
    Get-SqFile $script:sqHomestead.Url $zip $script:sqHomestead.Size $script:sqHomestead.Sha 'Homestead' $Shared
    Expand-SqZip $zip 'Homestead' $Shared { param($n) if ($n -eq 'homestead.dll') { "$dir\homestead.dll" } elseif ($n -match '^Homestead/') { "$mods\$($n.Replace('/', '\'))" } }
    [IO.File]::WriteAllText("$dir\installed.txt", $script:sqHomestead.Sha)
    Remove-Item -LiteralPath $zip -Force
    if (-not (Test-SqHomestead $Stage)) { throw 'Homestead did not install completely. An antivirus may have removed it: add the exceptions (Check my PC), then try again.' }
}

# Extended shops: its plugin and script in shops\, its folder (settings, bought styles, fitting program) straight where the
# session has it.
function Get-SqShopsFolder([string]$Stage) { "$Stage\bin\plugins\ExtendedShops" }
function Test-SqShops([string]$Stage) {
    (Test-SqFile "$Stage\shops\ExtendedShops.asi" $script:sqShops.Asi) -and (Test-Path -LiteralPath "$Stage\shops\ExtendedShops_pause_icon.luau") -and
        (Test-SqFile "$(Get-SqShopsFolder $Stage)\converter\esconvert.exe" $script:sqShops.Fitter)
}
function Install-SqShops([string]$Stage, $Shared) {
    if (Test-SqShops $Stage) { return }
    $dir = "$Stage\shops"; $zip = "$dir\shops.zip"; $data = Get-SqShopsFolder $Stage; [void][IO.Directory]::CreateDirectory($dir)
    # The player's own from before an uninstall first.
    $kept = Join-Path (Split-Path -Parent $Stage) 'extended-shops'
    if ((Test-Path -LiteralPath $kept) -and -not (Test-Path -LiteralPath $data)) { [void][IO.Directory]::CreateDirectory("$Stage\bin\plugins"); Move-Item -LiteralPath $kept -Destination $data }
    Get-SqFile $script:sqShops.Url $zip $script:sqShops.Size $script:sqShops.Sha 'Extended shops' $Shared
    Expand-SqZip $zip 'Extended shops' $Shared {
        param($n)
        if ($n -match '^ExtendedShops-[\d.]+/bin/(?:plugins/(ExtendedShops\.asi)|scripts/(ExtendedShops_pause_icon\.luau))$') { "$dir\$($Matches[1])$($Matches[2])" }
        elseif ($n -match '^ExtendedShops-[\d.]+/(bin/(?:plugins|scripts)/ExtendedShops/.+)$') { "$Stage\$($Matches[1].Replace('/', '\'))" }
    }
    Remove-Item -LiteralPath $zip -Force
    if (-not (Test-SqShops $Stage)) { throw 'Extended shops did not install completely. An antivirus may have removed it: add the exceptions (Check my PC), then try again.' }
}
# Its settings before a session: where the game is (its own search stops short of this folder's place), and no questions about
# updates (this launcher has the version). A file with [Convert] alone counts as new there: it still asks how to play.
# shop_grid: without one the mod lays every shop out in rows of three, the vehicle mod shop too, where up and down then move
# in the list and no longer change a part's size or paint type. One row, as the game has it, unless the player chose.
function Set-SqShopsSettings([string]$Stage, [string]$GameDir) {
    $ini = "$(Get-SqShopsFolder $Stage)\ExtendedShops.ini"; $latin = [Text.Encoding]::GetEncoding(28591)
    if (-not (Test-Path -LiteralPath $ini)) {
        [IO.File]::WriteAllText($ini, "[Convert]`r`ngame_folder=$($GameDir.TrimEnd('\'))\`r`n[ExtendedShops]`r`nshop_grid=0`r`n", [Text.Encoding]::Default); return
    }
    $text = [IO.File]::ReadAllText($ini, $latin); $to = $text -replace '(?m)^(check_updates[ \t]*=[ \t]*)1', '${1}0'
    if ($to -notmatch '(?m)^[ \t]*shop_grid[ \t]*=') {
        if ($to -match '(?m)^\[ExtendedShops\]') { $to = $to -replace '(?m)^\[ExtendedShops\][ \t]*\r?$', "[ExtendedShops]`r`nshop_grid=0`r" }
        else { $to = $to.TrimEnd() + "`r`n[ExtendedShops]`r`nshop_grid=0`r`n" }
    }
    if ($to -cne $text) { [IO.File]::WriteAllText($ini, $to, $latin) }
}

# Real Florida: 5,000 files, 1.9 GB, that VISE loads from bin\mods and bin\scripts. They are in florida\ while off, and are moved
# (not copied) to the session while on, by the folders and files in units.txt; what the player changed in them goes along.
function Test-SqFlorida([string]$Stage) {
    $dir = "$Stage\florida"; $done = "$dir\installed.txt"
    if (-not (Test-Path -LiteralPath $done) -or [IO.File]::ReadAllText($done) -ne $script:sqFlorida.Sha) { return $false }
    -not @([IO.File]::ReadAllLines("$dir\units.txt") | Where-Object { -not (Test-Path -LiteralPath "$dir\$_") -and -not (Test-Path -LiteralPath "$Stage\bin\$_") }).Count
}
function Install-SqFlorida([string]$Stage, $Shared) {
    if (Test-SqFlorida $Stage) { return }
    $dir = "$Stage\florida"; $zip = "$dir\florida.zip"; [void][IO.Directory]::CreateDirectory($dir)
    $drive = New-Object IO.DriveInfo ([IO.Path]::GetPathRoot($dir))
    if ($drive.AvailableFreeSpace -lt 3GB) { throw "Real Florida needs 3 GB free on $($drive.Name) to install (2 GB after)." }
    Get-SqFile $script:sqFlorida.Url $zip $script:sqFlorida.Size $script:sqFlorida.Sha 'Real Florida' $Shared
    $units = New-Object 'Collections.Generic.SortedSet[string]'
    Expand-SqZip $zip 'Real Florida' $Shared {
        param($n)
        if ($n -notmatch '^bin/((mods/(stream|textures)|scripts)/.+\.(zdr|zdd|zft|ztyp|dgtex|luau|png|wav))$' -or $n -match '/real-brands/badges/') { return }
        $at = $Matches[1].Replace('/', '\')
        [void]$units.Add(($at -replace '^(mods\\stream\\[^\\]+|mods\\textures\\[^\\]+\\[^\\]+|scripts\\(?!lib\\)[^\\]+)\\.*$', '$1'))
        "$dir\$at"
    }
    [IO.File]::WriteAllLines("$dir\units.txt", [string[]]@($units)); [IO.File]::WriteAllText("$dir\installed.txt", $script:sqFlorida.Sha)
    Remove-Item -LiteralPath $zip -Force
    if (-not (Test-SqFlorida $Stage)) { throw 'Real Florida did not install completely. An antivirus may have removed it: add the exceptions (Check my PC), then try again.' }
}
function Move-SqTree([string]$From, [string]$To) {
    if (-not (Test-Path -LiteralPath $From)) { return }
    if (-not (Test-Path -LiteralPath $To)) { [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($To)); [IO.Directory]::Move($From, $To); return }
    if (-not [IO.Directory]::Exists($From)) { return }
    foreach ($e in [IO.Directory]::GetFileSystemEntries($From)) { Move-SqTree $e (Join-Path $To ([IO.Path]::GetFileName($e))) }
    if (-not [IO.Directory]::GetFileSystemEntries($From)) { [IO.Directory]::Delete($From) }
}
function Set-SqFlorida([string]$Stage, [bool]$On, [bool]$Logos) {
    $dir = "$Stage\florida"; $bin = "$Stage\bin"
    if (-not (Test-Path -LiteralPath "$dir\units.txt")) { return }
    foreach ($u in [IO.File]::ReadAllLines("$dir\units.txt")) {
        if ($On -and -not ($Logos -and $u -match $script:sqFlorida.Shared)) { Move-SqTree "$dir\$u" "$bin\$u" } else { Move-SqTree "$bin\$u" "$dir\$u" }
    }
    # (Empty folders, so that VISE hooks nothing for them.)
    foreach ($d in 'real-apps', 'real-brands', 'real-iphone', 'real-miami', 'real-south-florida', '', '..\stream') {
        $d = "$bin\mods\textures\$d".TrimEnd('\'); if ([IO.Directory]::Exists($d) -and -not [IO.Directory]::GetFileSystemEntries($d)) { [IO.Directory]::Delete($d) }
    }
    # Read once, so that Windows has the pictures at hand when the game asks for its first (its author's Prepare-Pictures).
    if ($On) {
        $b = New-Object byte[] 4MB
        foreach ($f in [IO.Directory]::GetFiles("$bin\mods\textures", '*.dgtex', 'AllDirectories')) { $r = [IO.File]::OpenRead($f); try { while ($r.Read($b, 0, $b.Length)) { } } finally { $r.Dispose() } }
    }
}

# Real Florida names the game's cars after real ones, which only fits with the real logos on them: without those, the game's
# own names (its clothes, guns and shops stay real). It knows nothing of the player's own models (the Double-T was a "VFR1200F").
function Set-SqFloridaCarNames([string]$File, [bool]$On, [string[]]$Taken) {
    if (-not (Test-Path -LiteralPath $File)) { return }
    $old = [IO.File]::ReadAllText($File); $text = $old -replace '(?m)^--sq ', ''
    foreach ($k in 'car_makes', 'car_models_iconic', 'car_models_expanded', 'vehicle_names') { $text = $text -replace "(?m)^(    $k = )(true|false),", "`${1}$("$On".ToLower())," }
    if ($Taken) { $text = $text -replace "(?mi)^(?=        \{ orig = .*(?:$($Taken -join '|')))", '--sq ' }
    if ($text -ne $old) { [IO.File]::WriteAllText($File, $text, (New-Object Text.UTF8Encoding $false)) }
}
# The player's own models under their own names, through VISE (when a mod of it is on): the labels of the vehicle each replaces,
# first the one with the maker's name, then those without.
$script:sqCarLabels = @{
    blista2 = '0x2EF0B157', '0x3DEE5EDA', '0x616AAD01'; chavosxs = '0xC089CE72', '0x16186345', '0x87A27C3B'; sugoi = '0x0F6B1440', '0x3ADB9758', '0xF0ED4BFC'
    double = '0x476DDB38', '0x9C669788', '0xFB64CD11'; sfb1000 = '0xDB32E778', '0x0881C14E'; sovereign107 = '0x0794A2F3', '0x0AAA8B43', '0xF703A778'
    elegy = '0x6C96B42C', '0x0BBA2261', '0xF856EFDB'
}
function Set-SqCarNames([string]$Stage, [string[]]$Cars, [bool]$Logos, [bool]$Vise) {
    $file = "$Stage\bin\scripts\squeegta_car_names.luau"; $rows = @(); $taken = @()
    foreach ($c in Get-SqOwnCars $Stage) {
        if ("$($c.Id)=own.$($c.Key)" -notin $Cars -or -not $script:sqCarLabels[$c.Id]) { continue }
        $long = $c.Name -replace '\s*[(,].*$', '' -replace '["\\]', ''; $short = $long -replace '^\S+\s+', ''
        if ($c.Id -eq 'elegy' -and $c.Key -eq 'r34') { $long = 'Nissan R34 Skyline'; $short = 'R34 Skyline' }
        $at = $script:sqCarLabels[$c.Id]; $taken += $at
        for ($i = 0; $i -lt $at.Count; $i++) { $rows += "    { $($at[$i]), `"$(if ($i) { $short } else { $long })`" }," }
    }
    # (And their shop parts' names, own-names.txt: key, label, name, the vehicle's model number, tab between.)
    $names = "$(Get-SqOwnFolder $Stage)\own-names.txt"
    if (Test-Path -LiteralPath $names) {
        foreach ($l in [IO.File]::ReadAllLines($names)) {
            if ($l -match '^(\w+)\t([0-9A-F]{8})\t([^"\\\t]+)(?:\t([0-9A-F]{16}))?$' -and @($Cars -like "*=own.$($Matches[1])")) { $rows += '    {{ 0x{0}, "{1}"{2} }},' -f $Matches[2], $Matches[3], $(if ($Matches[4]) { ', "' + $Matches[4] + '"' }) }
        }
    }
    Set-SqFloridaCarNames "$Stage\bin\scripts\lib\real_brands_vi_config.luau" $Logos @($taken | Select-Object -Unique)
    if (-not $Vise -or -not $rows) { if (Test-Path -LiteralPath $file) { Remove-Item -LiteralPath $file -Force }; return }
    $rows = @($rows | Select-Object -Unique)
    [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($file))
    $text = (@('-- Written by the launcher at every start.', 'local NAMES = {') + $rows + @('}', '') -join "`n") + [IO.File]::ReadAllText("$script:sqScripts\own-car-names.luau")
    [IO.File]::WriteAllText($file, $text, (New-Object Text.UTF8Encoding $false))
}

# Knee Down: its script in kneedown\, from the zip the player downloaded (checked to be the version read for this).
function Get-SqKneeFile([string]$Stage) { "$Stage\kneedown\$($script:sqKnee.File)" }
function Test-SqKnee([string]$Stage) { Test-Path -LiteralPath (Get-SqKneeFile $Stage) }
function Get-SqDownloads {
    $key = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders'
    $at = (Get-ItemProperty -LiteralPath $key -ErrorAction SilentlyContinue).'{374DE290-123F-4565-9164-39C4925E467B}'
    if ($at) { [Environment]::ExpandEnvironmentVariables($at) } else { "$env:USERPROFILE\Downloads" }
}
function Install-SqKnee([string]$Stage, $Shared, [string]$From = (Get-SqDownloads)) {
    if (Test-SqKnee $Stage) { return }
    $file = Get-SqKneeFile $Stage; $new = "$file.new"; $zips = @(Get-ChildItem -LiteralPath $From -Filter $script:sqKnee.Zip -File -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending)
    if (-not $zips) { throw "Knee Down has to be downloaded by hand: get its zip from $($script:sqKnee.Page), leave it in $From, then try again." }
    foreach ($z in $zips) {
        Expand-SqZip $z.FullName 'Knee Down' $Shared { param($n) if ($n.Replace('\', '/') -eq $script:sqKnee.Entry) { $new } }
        if (Test-SqFile $new $script:sqKnee.Sha) { Move-Item -LiteralPath $new -Destination $file -Force; return }
        if (Test-Path -LiteralPath $new) { Remove-Item -LiteralPath $new -Force }
    }
    throw "The Knee Down zip in $From is not version 1.0, the one this launcher knows. Get that one from $($script:sqKnee.Page)."
}
# Its settings are the first lines of the script itself, and it takes a change while the game runs: a session's changes are kept.
function Save-SqKneeSettings([string]$Stage) {
    $mine = Get-Item -LiteralPath "$Stage\bin\scripts\$($script:sqKnee.File)" -ErrorAction SilentlyContinue
    $kept = Get-Item -LiteralPath (Get-SqKneeFile $Stage) -ErrorAction SilentlyContinue
    if ($mine -and $kept -and $mine.Length -gt 0 -and $mine.LastWriteTimeUtc -gt $kept.LastWriteTimeUtc) { Copy-SqNewer $mine.FullName $kept.FullName }
}
# Its one slip, put right in the session's copy only: in anything but a bike it takes the vehicle for a new one every frame and
# writes two lines to vise.log each time (7,000 in a short drive). The time stays the kept file's, so that alone is no change to keep.
function Repair-SqKnee([string]$Stage) {
    $file = "$Stage\bin\scripts\$($script:sqKnee.File)"; $text = [IO.File]::ReadAllText($file)
    $fixed = $text.Replace('if not vise.native.handle_valid(veh) then last_veh = nil end', 'last_veh = if vise.native.handle_valid(veh) then veh else nil')
    if ($fixed -ceq $text) { return }
    $time = [IO.File]::GetLastWriteTimeUtc($file)
    [IO.File]::WriteAllText($file, $fixed); [IO.File]::SetLastWriteTimeUtc($file, $time)
}

# Better GPS: one program file, in gps\. (Its settings, x3gps.ini, it writes beside itself in the session.)
function Test-SqGps([string]$Stage) { Test-SqFile "$Stage\gps\x3GPS.dll" $script:sqGps.Dll }
function Install-SqGps([string]$Stage, $Shared) {
    if (Test-SqGps $Stage) { return }
    $dir = "$Stage\gps"; $zip = "$dir\gps.zip"; [void][IO.Directory]::CreateDirectory($dir)
    Get-SqFile $script:sqGps.Url $zip $script:sqGps.Size $script:sqGps.Sha 'Better GPS' $Shared
    Expand-SqZip $zip 'Better GPS' $Shared { param($n) if ($n -in 'x3GPS.dll', 'LICENSE.txt') { "$dir\$n" } }
    Remove-Item -LiteralPath $zip -Force
    if (-not (Test-SqGps $Stage)) { throw 'Better GPS did not install completely. An antivirus may have removed it: add the exceptions (Check my PC), then try again.' }
}

# truekeys: a folder with its runtime under the name the game asks for, its key pictures and its bindings.
function Test-SqTrueKeys([string]$Stage) {
    $d = "$Stage\truekeys"
    foreach ($f in @('amd_fidelityfx_loader_xbox.dll', $script:sqTrueKeys.Dll), @('input_icons_truekeys.gfx', $script:sqTrueKeys.IconsSha)) {
        if (-not (Test-Path -LiteralPath "$d\$($f[0])") -or (Get-FileHash -LiteralPath "$d\$($f[0])" -Algorithm SHA256).Hash -ne $f[1]) { return $false }
    }
    return Test-Path -LiteralPath "$d\truekeys.ini"
}
# (Its log on: the launcher reads there whether it worked.)
function Write-SqTrueKeysDefault([string]$To) {
    [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($To))
    [IO.File]::WriteAllText($To, ((([IO.File]::ReadAllLines("$script:sqScripts\truekeys.ini") -join "`r`n") + "`r`n") -replace '(?m)^log = off', 'log = on'), (New-Object Text.UTF8Encoding $false))
}
function Install-SqTrueKeys([string]$Stage, $Shared) {
    if (Test-SqTrueKeys $Stage) { return }
    $dir = "$Stage\truekeys"; $zip = "$dir\truekeys.zip"; [void][IO.Directory]::CreateDirectory($dir)
    Get-SqFile $script:sqTrueKeys.Url $zip $script:sqTrueKeys.Size $script:sqTrueKeys.Sha 'Truekeys' $Shared
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $z = [IO.Compression.ZipFile]::OpenRead($zip); $m = New-Object IO.MemoryStream
    try {
        [IO.Compression.ZipFileExtensions]::ExtractToFile($z.GetEntry('truekeys-0.6.2/truekeys.dll'), "$dir\amd_fidelityfx_loader_xbox.dll", $true)
        [IO.Compression.ZipFileExtensions]::ExtractToFile($z.GetEntry('truekeys-0.6.2/LICENSE.txt'), "$dir\LICENSE.txt", $true)
        $in = $z.GetEntry('truekeys-0.6.2/truekeys.exe').Open(); try { $in.CopyTo($m) } finally { $in.Dispose() }
    } finally { $z.Dispose() }
    $all = $m.ToArray(); $m.Dispose()
    $cut = { param($at) $b = New-Object byte[] $at[1]; [Array]::Copy($all, $at[0], $b, 0, $at[1]); , $b }
    [IO.File]::WriteAllBytes("$dir\input_icons_truekeys.gfx", (& $cut $script:sqTrueKeys.Icons))
    # The player's own bindings stay, also over an uninstall and from before the first install (the Controls tab).
    if (-not (Test-Path -LiteralPath "$dir\truekeys.ini")) {
        $kept = Join-Path (Split-Path -Parent $Stage) 'truekeys.ini'
        if (Test-Path -LiteralPath $kept) { Copy-Item -LiteralPath $kept -Destination "$dir\truekeys.ini" }
        else { Write-SqTrueKeysDefault "$dir\truekeys.ini" }
    }
    Remove-Item -LiteralPath $zip -Force
    if (-not (Test-SqTrueKeys $Stage)) { throw 'Truekeys did not install completely. An antivirus may have removed it: add the exceptions (Check my PC), then try again.' }
}
# What the engine is told with truekeys on: where it is, that its own keyboard half runs (the mouse comes through it, and
# a pad still takes over), and that the button pictures are truekeys'.
function Get-SqTrueKeysEnv([string]$LauncherHome) {
    @{ LARP_TRUEKEYS = Join-Path (Get-SqStage $LauncherHome) 'truekeys'; LARP_CONTROLS = 'auto'; LARP_PROMPTS = 'xbox' }
}


function Test-SqLogos([string]$Stage) {
    $dir = "$Stage\logos"
    if (-not (Test-Path -LiteralPath "$dir\made.txt") -or [IO.File]::ReadAllText("$dir\made.txt") -ne $script:sqLogos.Sha) { return $false }
    foreach ($n in 'models.txt', 'models.bin', 'data\ttdb\vehicles\ttdb_vehicles.ttpf', 'data\ttdb\vehicles\ttdb_vehicles_loose_0_1.ttpf', 'data\ttdb\vehicles\ttdb_vehicles_loose_1_1.ttpf') {
        if (-not (Test-Path -LiteralPath "$dir\$n")) { return $false }
    }
    return $true
}
# The download, and with an engine to do it, the logos made from the player's own game (about a minute).
function Install-SqLogos([string]$GameDir, [string]$Stage, [string]$Engine, $Shared) {
    if (Test-SqLogos $Stage) { return }
    $dir = "$Stage\logos"; [void][IO.Directory]::CreateDirectory($dir)
    $drive = New-Object IO.DriveInfo ([IO.Path]::GetPathRoot($dir))
    if ($drive.AvailableFreeSpace -lt 6GB) { throw "Real logos needs 6 GB free on $($drive.Name) to install (5 GB after)." }
    $pak = "$dir\logos.pak"
    if (-not (Test-Path -LiteralPath $pak) -or (Get-Item -LiteralPath $pak).Length -ne $script:sqLogos.PakSize) {
        $zip = "$dir\logos.zip"
        Get-SqFile $script:sqLogos.Url $zip $script:sqLogos.Size $script:sqLogos.Sha 'Real logos' $Shared
        Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem
        $z = [IO.Compression.ZipFile]::OpenRead($zip)
        try { [IO.Compression.ZipFileExtensions]::ExtractToFile($z.GetEntry($script:sqLogos.Pak), $pak, $true) } finally { $z.Dispose() }
        Remove-Item -LiteralPath $zip -Force
    }
    if (-not $Engine) { return }
    $Shared.message = 'Real logos: making them from your own game files (about a minute, once)'
    $at = $script:sqCars.Game['levels.rpf'] + $script:sqCars.Files['levels.o6tail'] - 2 * $script:sqCars.Trailer
    $psi = New-Object Diagnostics.ProcessStartInfo
    $psi.FileName = $Engine; $psi.Arguments = "real-logos --game `"$GameDir`" --pak `"$pak`" --out `"$dir`" --at $at"
    $psi.UseShellExecute = $false; $psi.CreateNoWindow = $true; $psi.RedirectStandardError = $true
    $p = [Diagnostics.Process]::Start($psi)
    try {
        $why = $p.StandardError.ReadToEndAsync()
        while (-not $p.WaitForExit(300)) { if ($Shared.cancel) { $p.Kill(); $p.WaitForExit(); throw 'Stopped.' } }
        $p.WaitForExit()
        if ($p.ExitCode -ne 0) { throw "Real logos could not be made: $("$($why.Result)".Trim())" }
    } finally { $p.Dispose() }
    [IO.File]::WriteAllText("$dir\made.txt", $script:sqLogos.Sha)
    Remove-Item -LiteralPath $pak -Force
}
# What the engine is told with the logos on: where its copies of the sticker files are (crates/larp-hle files.rs).
# A painted design of the player's own models (the CBR600RR's, in place of the shop's Dinka Racer): own-cars\own-picture.bin says
# which bytes of the game's sticker file change, and where. The engine opens a changed copy as it does for the real logos
# (LARP_REAL_LOGOS): the logos' own copy when those are on, else one of ours. The game's file is only read. With $On false the
# logos' copy gets its bytes back. Returns the folder for the engine, '' without a design.
function Set-SqOwnPicture([string]$Stage, [string]$GameDir, [bool]$On, [bool]$Logos) {
    $src = "$(Get-SqOwnFolder $Stage)\own-picture.bin"; $On = $On -and (Test-Path -LiteralPath $src)
    $r = $null; $name = 'ttdb_vehicles_loose_0_1.ttpf'
    try {
        if ($On) {
            $r = New-Object IO.BinaryReader ([IO.File]::OpenRead($src))
            if ([Text.Encoding]::ASCII.GetString($r.ReadBytes(6)) -ne 'SQPIC1') { throw 'own-picture.bin is damaged.' }
            [void]$r.ReadBytes(2); $name = [Text.Encoding]::ASCII.GetString($r.ReadBytes(64)).TrimEnd([char]0); $size = $r.ReadInt64(); $runs = $r.ReadInt64()
            if ($name -notmatch '^\w+\.ttpf$') { throw 'own-picture.bin is damaged.' }
        }
        $dir = $(if ($Logos) { "$Stage\logos" } else { "$Stage\own-picture" }); $file = "$dir\data\ttdb\vehicles\$name"; $mark = "$file.own"; $old = "$file.old"
        $want = $(if ($On) { (Get-FileHash -LiteralPath $src -Algorithm SHA256).Hash } else { '' }); $has = $(if (Test-Path -LiteralPath $mark) { [IO.File]::ReadAllText($mark) } else { '' })
        if ($Logos -and -not (Test-Path -LiteralPath $file)) { return '' }
        if ($has -and (Test-Path -LiteralPath $file) -and (($want -and $has -eq "$want $((Get-Item -LiteralPath $file).LastWriteTimeUtc.Ticks)") -or (-not $Logos -and -not $On))) { return $(if ($On) { $dir } else { '' }) }
        # What stood there before goes back first: another design, or none.
        if ($Logos -and (Test-Path -LiteralPath $old)) {
            $b = [IO.File]::ReadAllBytes($old); $at = 0; $w = [IO.File]::OpenWrite($file)
            try { while ($at -lt $b.Length) { $w.Position = [BitConverter]::ToInt64($b, $at); $n = [int][BitConverter]::ToInt64($b, $at + 8); $w.Write($b, $at + 16, $n); $at += 16 + $n } } finally { $w.Dispose() }
            Remove-Item -LiteralPath $old, $mark -Force -ErrorAction SilentlyContinue
        }
        if (-not $On) { return '' }
        $game = "$GameDir\data\ttdb\vehicles\$name"
        if (-not $Logos) {
            if ((Get-Item -LiteralPath $game).Length -ne $size) { throw "$name is not the file the design was made for." }
            [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($file)); Remove-Item -LiteralPath $mark -Force -ErrorAction SilentlyContinue
            [IO.File]::Copy($game, $file, $true); (Get-Item -LiteralPath $file).IsReadOnly = $false
        } elseif ((Get-Item -LiteralPath $file).Length -ne $size) { throw "$name is not the file the design was made for." }
        $f = [IO.File]::Open($file, 'Open', 'ReadWrite'); $keep = $(if ($Logos) { [IO.File]::Create($old) })
        try {
            for ($i = 0; $i -lt $runs; $i++) {
                $at = $r.ReadInt64(); $n = $r.ReadInt64(); $b = $r.ReadBytes([int]$n)
                if ($b.Length -ne $n -or $at -lt 0 -or $at + $n -gt $size) { throw 'own-picture.bin is damaged.' }
                if ($keep) { $was = New-Object byte[] $n; $f.Position = $at; [void]$f.Read($was, 0, $n); foreach ($x in [BitConverter]::GetBytes($at), [BitConverter]::GetBytes($n), $was) { $keep.Write($x, 0, $x.Length) } }
                $f.Position = $at; $f.Write($b, 0, $b.Length)
            }
        } finally { $f.Dispose(); if ($keep) { $keep.Dispose() } }
        [IO.File]::WriteAllText($mark, "$want $((Get-Item -LiteralPath $file).LastWriteTimeUtc.Ticks)")
        return $dir
    } finally { if ($r) { $r.Dispose() } }
}
function Get-SqLogosEnv([string]$LauncherHome) { @{ LARP_REAL_LOGOS = Join-Path (Get-SqStage $LauncherHome) 'logos' } }

# Installs what is asked for, beside the window (which stays alive). $Shared.cancel stops it. $Logos: '' without the real
# logos, 'get' to only download them, or the engine that makes them.
function Invoke-SqModSetup([string]$LauncherHome, [string]$GameDir, [bool]$Cars, [string[]]$Mods, [bool]$Refresh, [scriptblock]$Say, [string]$Logos) {
    if (Get-Process squeegta, larp -ErrorAction SilentlyContinue) { throw 'Close the game before changing mods.' }
    $script:sqSetup = [hashtable]::Synchronized(@{ message = 'Checking the mods...'; cancel = $false })
    $worker = [PowerShell]::Create()
    try {
        [void]$worker.AddScript({
            param($Scripts, $Stage, $GameDir, $Cars, $Mods, $Refresh, $Shared, $Logos)
            $ErrorActionPreference = 'Stop'; $ProgressPreference = 'SilentlyContinue'
            [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
            . "$Scripts\..\trainer\Profiles.ps1"
            . "$Scripts\..\trainer\Mods.ps1"
            . "$Scripts\StoryMods.ps1"
            if ($Mods | Where-Object { $_ -in $script:sqViseMods }) { Install-SqPackage $Stage 'VISE' @('vise_core.dll', 'xinput1_4.dll', 'vise-luau.asi') 'Getting VISE, which runs these mods' $Refresh $Shared }
            if ($Mods -contains 'Wheelies') { Install-SqPackage $Stage 'Wheelies' @('TwelveOClock.luau') 'Wheelies: getting Twelve O''Clock' $Refresh $Shared }
            if ($Mods -contains 'CustomRadio') { Install-SqRadio $Stage $Shared }
            if ($Mods -contains 'Emotes') { Install-SqEmotes $Stage $Shared }
            if ($Mods -contains 'TrueKeys') { Install-SqTrueKeys $Stage $Shared }
            if ($Mods -contains 'Homestead') { Install-SqHomestead $Stage $Shared }
            if ($Mods -contains 'ExtendedShops') { Install-SqShops $Stage $Shared }
            if ($Mods -contains 'BetterGps') { Install-SqGps $Stage $Shared }
            if ($Mods -contains 'RealFlorida') { Install-SqFlorida $Stage $Shared }
            if ($Mods -contains 'KneeDown') { Install-SqKnee $Stage $Shared }
            if ($Cars -or $Logos) { Install-SqCars $GameDir $Stage $Shared }
            if ($Logos) { Install-SqLogos $GameDir $Stage $(if ($Logos -ne 'get') { $Logos }) $Shared }
        }).AddArgument((Join-Path $here 'scripts')).AddArgument((Get-SqStage $LauncherHome)).AddArgument($GameDir).AddArgument($Cars).AddArgument($Mods).AddArgument($Refresh).AddArgument($script:sqSetup).AddArgument($Logos)
        $task = $worker.BeginInvoke(); $last = ''
        while (-not $task.IsCompleted) {
            if ($script:sqSetup.message -ne $last) { $last = $script:sqSetup.message; & $Say $last } else { & $Say $last }
            Start-Sleep -Milliseconds 100
        }
        try { [void]$worker.EndInvoke($task) } catch { throw $_.Exception.GetBaseException().Message }
        if ($worker.HadErrors -and $worker.Streams.Error.Count) { throw [string]$worker.Streams.Error[0] }
    } finally { $worker.Dispose(); $script:sqSetup = $null }
}

function Copy-SqNewer([string]$From, [string]$To) {
    $a = Get-Item -LiteralPath $From; $b = Get-Item -LiteralPath $To -ErrorAction SilentlyContinue
    if ($b -and $a.Length -eq $b.Length -and $a.LastWriteTimeUtc -eq $b.LastWriteTimeUtc) { return }
    [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($To))
    Copy-Item -LiteralPath $From -Destination $To -Force
}

# The saves as they are before a session with mods, the newest five kept.
function Backup-SqSaves([string]$Data, [string]$LauncherHome) {
    $saves = Join-Path $Data '7952987A\saves'
    if (-not (Test-Path -LiteralPath $saves)) { return }
    $all = Join-Path $LauncherHome 'save-backups'
    $to = Join-Path $all ('mods-{0:yyyyMMdd-HHmmss}' -f (Get-Date))
    [void][IO.Directory]::CreateDirectory($to)
    Copy-Item -LiteralPath $saves -Destination $to -Recurse -Force
    Get-ChildItem -LiteralPath $all -Directory | Where-Object Name -Match '^mods-\d{8}-\d{6}$' | Sort-Object Name -Descending |
        Select-Object -Skip 5 | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
}

# The engine's folder for a session with mods, holding only what is switched on; returns the program to start.
function Set-SqModSession([string]$LauncherHome, [string]$Engine, [string]$GameDir, [string[]]$Cars, [string[]]$Mods, [bool]$Logos) {
    $stage = Get-SqStage $LauncherHome; $bin = Join-Path $stage 'bin'; $source = Split-Path -Parent $Engine
    [void][IO.Directory]::CreateDirectory($bin)
    # (The same program name: NVIDIA's shader heap setting goes by it.)
    $exe = Join-Path $bin 'squeegta.exe'
    Copy-SqNewer $Engine $exe
    Get-ChildItem -LiteralPath $source -File -Filter *.dll | Where-Object Name -Match '^(msvcp140|vcruntime140(_1)?|SDL3|dxil|dxcompiler)\.dll$' |
        ForEach-Object { Copy-SqNewer $_.FullName (Join-Path $bin $_.Name) }
    if (Test-Path -LiteralPath "$source\D3D12") {
        Get-ChildItem -LiteralPath "$source\D3D12" -File | ForEach-Object { Copy-SqNewer $_.FullName (Join-Path $bin "D3D12\$($_.Name)") }
    }
    $dll = Join-Path $bin 'mods\opensix_lite.dll'
    if ($Cars -or $Logos) {
        Set-SqCarList $GameDir $stage $Cars $Logos $Engine
        $Cars = @(Resolve-SqCrxChoice $stage $Cars)
        # The pack asks for the archives' own dates, which differ from one copy of the game to the next, and for its
        # list's checksum.
        $sum = (Get-FileHash -LiteralPath "$GameDir\mods\opensix-lite.txt" -Algorithm SHA256).Hash
        $raw = { param($hex) $b = New-Object byte[] 32; for ($i = 0; $i -lt 32; $i++) { $b[$i] = [Convert]::ToByte($hex.Substring(2 * $i, 2), 16) }; , $b }
        $list = & $raw $sum
        $tail = $(if (Test-Path -LiteralPath "$stage\cars\own-tail.txt") { ([IO.File]::ReadAllText("$stage\cars\own-tail.txt")).Split(' ') })
        if ($tail -and $tail.Length -ne 3) { Set-SqOwnTail $GameDir $stage; $tail = ([IO.File]::ReadAllText("$stage\cars\own-tail.txt")).Split(' ') }
        $tails = @{ levels = $tail; packs = $(if (Test-Path -LiteralPath "$stage\cars\own-packs-tail.txt") { ([IO.File]::ReadAllText("$stage\cars\own-packs-tail.txt")).Split(' ') }) }
        foreach ($n in 'levels', 'packs') {
            $meta = Join-Path $GameDir "mods\$n.o6meta"
            $date = [BitConverter]::GetBytes((Get-Item -LiteralPath (Join-Path $GameDir "$n.rpf")).LastWriteTimeUtc.ToFileTimeUtc())
            $bytes = [IO.File]::ReadAllBytes($meta)
            if ($bytes.Length -ne 168 -or [Text.Encoding]::ASCII.GetString($bytes, 0, 7) -ne 'O6LITE1') { throw 'Modded cars: its files are damaged. Uninstall mods, then Install.' }
            [Array]::Copy($date, 0, $bytes, 16, 8); [Array]::Copy($list, 0, $bytes, 72, 32)
            # (The tail's size and checksum, when the player's own models are in it.)
            $tail = $tails[$n]
            if ($tail) { [Array]::Copy([BitConverter]::GetBytes([long]$tail[1]), 0, $bytes, 32, 8); [Array]::Copy((& $raw $tail[2]), 0, $bytes, 40, 32) }
            [IO.File]::WriteAllBytes($meta, $bytes)
        }
        if ((Get-FileHash -LiteralPath "$stage\cars\opensix_lite.dll" -Algorithm SHA256).Hash -ne $script:sqCars.Loader) { throw 'Modded cars: its loader was changed. Uninstall mods, then Install.' }
        Copy-SqNewer "$stage\cars\opensix_lite.dll" $dll
    } elseif (Test-Path -LiteralPath $dll) { Remove-Item -LiteralPath $dll -Force }
    $dll = Join-Path $bin 'mods\homestead.dll'
    if ($Mods -contains 'Homestead') {
        if (-not (Test-SqHomestead $stage)) { throw 'Homestead is not complete. Press Install / update on the Mods tab.' }
        Copy-SqNewer "$stage\homestead\homestead.dll" $dll
    } elseif (Test-Path -LiteralPath $dll) { Remove-Item -LiteralPath $dll -Force }
    $dll = Join-Path $bin 'mods\x3GPS.dll'
    if ($Mods -contains 'BetterGps') {
        if (-not (Test-SqGps $stage)) { throw 'Better GPS is not complete. Press Install / update on the Mods tab.' }
        Copy-SqNewer "$stage\gps\x3GPS.dll" $dll
    } elseif (Test-Path -LiteralPath $dll) { Remove-Item -LiteralPath $dll -Force }
    if ($Mods -contains 'TrueKeys' -and -not (Test-SqTrueKeys $stage)) { throw 'Truekeys is not complete. Press Install / update on the Mods tab.' }
    # (The radio before this one, from an older launcher.)
    if (Test-Path -LiteralPath "$bin\mods\vi_radio.dll") { Remove-Item -LiteralPath "$bin\mods\vi_radio.dll" -Force }
    $vise = [bool]@($Mods | Where-Object { $_ -in $script:sqViseMods })
    $payload = { param($id, $file) $r = Get-Content -LiteralPath "$stage\packages\$id\installed.json" -Raw | ConvertFrom-Json; (Get-ChildItem -LiteralPath "$stage\packages\$id\$($r.folder)\payload" -Recurse -File -Filter $file | Select-Object -First 1).DirectoryName }
    foreach ($m in $Mods) { if (-not (& $script:sqMods[$m].Test $stage)) { throw "$($script:sqMods[$m].Name) is not complete. Press Install / update on the Mods tab." } }
    if ($vise) {
        $from = & $payload 'VISE' 'vise_core.dll'
        if (-not $from) { throw 'VISE is not complete. Press Install / update on the Mods tab.' }
        # VISE without its file-override plugin (only Real Florida uses it), its own
        # trainer menu and its keyboard setup.
        foreach ($f in Get-ChildItem -LiteralPath $from -Recurse -File) {
            $rel = $f.FullName.Substring($from.Length + 1)
            if ($rel -match '^(xinput1_4\.dll|vise_core\.dll|vise-bundle\.json|profiles\\.*|plugins\\vise-(luau|textures)\.asi|scripts\\(lib|stdlib)\\.*)$') { Copy-SqNewer $f.FullName (Join-Path $bin $rel) }
        }
        if ($Mods -contains 'RealFlorida') { Copy-SqNewer "$from\plugins\vise-vfs.asi" (Join-Path $bin 'plugins\vise-vfs.asi') } elseif (Test-Path -LiteralPath "$bin\plugins\vise-vfs.asi") { Remove-Item -LiteralPath "$bin\plugins\vise-vfs.asi" -Force }
        # (VISE's own, for Better GPS alone.)
        if ($Mods -contains 'BetterGps') { Copy-SqNewer "$from\ViceHook.dll" (Join-Path $bin 'ViceHook.dll') } elseif (Test-Path -LiteralPath "$bin\ViceHook.dll") { Remove-Item -LiteralPath "$bin\ViceHook.dll" -Force }
        # enable_luau_watch: without it VISE loads no script at all (12-25: Wheelies never ran). enable_save_blob: VISE can keep scripts' data inside the story's saves. Only for Extended shops, which keeps there what each save bought.
        [IO.File]::WriteAllText((Join-Path $bin 'vise.ini'), "[vise]`r`ntick_hz = 60`r`ngame_tick = frame`r`nlog_level = info`r`nenable_save_blob = $(if ($Mods -contains 'ExtendedShops') { 'true' } else { 'false' })`r`nenable_luau_watch = true`r`nupdate_reminder = false`r`n", [Text.Encoding]::ASCII)
    } else {
        foreach ($n in 'xinput1_4.dll', 'vise_core.dll', 'ViceHook.dll') { if (Test-Path -LiteralPath "$bin\$n") { Remove-Item -LiteralPath "$bin\$n" -Force } }
    }
    Set-SqFlorida $stage ($Mods -contains 'RealFlorida') $Logos
    Set-SqCarNames $stage $Cars $Logos $vise
    # What hits the CR-X (it only reads and writes to vise.log): there while VISE runs and the CR-X is picked.
    $hits = Join-Path $stage 'bin\scripts\squeegta_car_hits.luau'
    if ($vise -and @($Cars -like 'blista2=own.*')) { Copy-SqNewer "$script:sqScripts\car-hit-log.luau" $hits }
    elseif (Test-Path -LiteralPath $hits) { Remove-Item -LiteralPath $hits -Force }
    # Retire only the old CR-X callbacks left in a persistent stage.
    foreach ($version in 16..20) {
        $obsolete = Join-Path $stage "bin\scripts\squeegta_crx$version.luau"
        if (Test-Path -LiteralPath $obsolete -PathType Leaf) { Remove-Item -LiteralPath $obsolete -ErrorAction Stop }
    }
    # (An older launcher's: the seats' height is the car file's own now.)
    Remove-Item -LiteralPath "$stage\bin\scripts\squeegta_car_seats.luau" -Force -ErrorAction SilentlyContinue
    Save-SqKneeSettings $stage
    # What starts each of them: there while its switch is on. (Their data stays: nothing else reads it.)
    $starts = [ordered]@{
        Wheelies = @($(if ($Mods -contains 'Wheelies') { "$(& $payload 'Wheelies' 'TwelveOClock.luau')\TwelveOClock.luau" }), 'scripts\TwelveOClock.luau')
        CustomRadio = @("$stage\radio\gta6-custom-radio.asi", 'plugins\gta6-custom-radio.asi')
        Dashboard = @("$script:sqScripts\dashboard\painel_carro.luau", 'scripts\painel_carro.luau')
        Emotes = @("$stage\emotes\vi_emotes.luau", 'scripts\vi_emotes.luau', "$stage\emotes\vi-emotes-pose.asi", 'plugins\vi-emotes-pose.asi')
        ExtendedShops = @("$stage\shops\ExtendedShops.asi", 'plugins\ExtendedShops.asi', "$stage\shops\ExtendedShops_pause_icon.luau", 'scripts\ExtendedShops_pause_icon.luau')
        KneeDown = @((Get-SqKneeFile $stage), "scripts\$($script:sqKnee.File)")
    }
    foreach ($m in $starts.Keys) {
        for ($i = 0; $i -lt $starts[$m].Count; $i += 2) {
            $to = Join-Path $bin $starts[$m][$i + 1]
            if ($Mods -contains $m) { Copy-SqNewer $starts[$m][$i] $to } elseif (Test-Path -LiteralPath $to) { Remove-Item -LiteralPath $to -Force }
        }
    }
    if ($Mods -contains 'KneeDown') { Repair-SqKnee $stage }
    if ($Mods -contains 'ExtendedShops') { Set-SqShopsSettings $stage $GameDir }
    if ($Mods -contains 'Wheelies') {
        $from = & $payload 'Wheelies' 'TwelveOClock.luau'
        foreach ($f in Get-ChildItem -LiteralPath $from -Recurse -File -Filter *.luau) { Copy-SqNewer $f.FullName (Join-Path $bin "scripts\$($f.FullName.Substring($from.Length + 1))") }
    }
    if ($Mods -contains 'Dashboard') { foreach ($f in Get-ChildItem -LiteralPath "$script:sqScripts\dashboard\painel_carro" -File) { Copy-SqNewer $f.FullName (Join-Path $bin "scripts\painel_carro\$($f.Name)") } }
    if ($Mods -contains 'Emotes') {
        # Party mode as its author has it moves up to 500 people within 500 m, which costs the processor a lot: 40 within 60 m
        # to begin with. Written once; the player's changes stay.
        $f = Join-Path $bin 'scripts\.data\vi_emotes.json'
        if (-not (Test-Path -LiteralPath $f)) { [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($f)); [IO.File]::WriteAllText($f, '{"settings":{"version":15,"sync_max":40,"sync_radius":60}}', [Text.Encoding]::ASCII) }
    }
    return $exe
}

# For Start-Game: the engine to start. Unchanged with no mod on.
function Use-SqMods($s, [string]$LauncherHome, [string]$Engine, [string]$Game, [string]$Data, [scriptblock]$Say) {
    if ($s.VisfSolo -eq '1') {
        & $Say 'Preparing the standalone VISF session...'
        return Start-SqVisfSession $LauncherHome $Engine $Data
    }
    $cars = Test-SqCarsOn $s; $logos = Test-SqLogosOn $s; $mods = @(Get-SqModsOn $s)
    if (-not $cars -and -not $logos -and -not $mods) { return $Engine }
    $gameDir = Split-Path -Parent $Game; $stage = Get-SqStage $LauncherHome
    try {
        $needCars = ($cars -or $logos) -and -not (Test-SqCars $gameDir $stage)
        $needLogos = $logos -and -not (Test-SqLogos $stage)
        $need = @($mods | Where-Object { -not (& $script:sqMods[$_].Test $stage) })
        if ($needCars -or $needLogos -or $need) { Invoke-SqModSetup $LauncherHome $gameDir $needCars $need $false $Say $(if ($needLogos) { $Engine }) }
        & $Say 'Setting up the mods for this session...'
        $exe = Set-SqModSession $LauncherHome $Engine $gameDir $(if ($cars) { Get-SqCarPicks $s.CarPicks }) $mods $logos
        if ($cars) {
            $resolved = @(Resolve-SqCrxChoice $stage (Get-SqCarPicks $s.CarPicks))
            $car = Get-SqOwnCars $stage | Where-Object { $_.Id -eq 'blista2' -and "blista2=own.$($_.Key)" -in $resolved } | Select-Object -First 1
            if ($car) { & $Say "Story Cars loaded $($car.Name)" }
        }
        Backup-SqSaves $Data $LauncherHome
        return $exe
    } catch { throw "Mods: $($_.Exception.Message) (Or turn it off on the Mods or Cars tab to play without.)" }
}

# Apply the requested camera preferences once, after the session script is staged.
# Subsequent edits to the script or the F10 FOV setting are kept.
function Set-SqKneeComfortOnce([string]$Stage, [string]$Data) {
    $marker = Join-Path $Stage 'kneedown\comfort-v1.applied'
    if (Test-Path -LiteralPath $marker) { return }
    $files = @((Get-SqKneeFile $Stage), (Join-Path $Stage "bin\scripts\$($script:sqKnee.File)"))
    $updates = @{}
    foreach ($file in $files) {
        $text = [IO.File]::ReadAllText($file)
        foreach ($entry in @(@('SPEED_WOBBLE', '0.0'), @('WIND_PRESSURE', '0.25'))) {
            $pattern = '(?m)^(local[ \t]+' + $entry[0] + '[ \t]*=[ \t]*)[0-9.]+'
            if ([regex]::Matches($text, $pattern).Count -ne 1) { throw "Knee Down setting not found: $($entry[0])" }
            $text = [regex]::Replace($text, $pattern, '${1}' + $entry[1])
        }
        $updates[$file] = $text
    }
    foreach ($file in $files) {
        [IO.File]::WriteAllText($file, $updates[$file])
    }
    # Both copies have the same time so Save-SqKneeSettings will only copy future user edits.
    $time = [DateTime]::UtcNow
    foreach ($file in $files) { [IO.File]::SetLastWriteTimeUtc($file, $time) }
    Set-KeyLines (Join-Path $Data '7952987A\settings.ini') 'picture' @{ fov_first_vehicle = '105' }
    [IO.File]::WriteAllText($marker, 'Applied speed wobble 0, wind 0.25, vehicle FOV 105.')
}

# After a session with mods: one line on how they did, or '' when none was on.
function Get-SqModResult($Run, [string]$LauncherHome, [string]$GameDir) {
    if ($Run.Settings.VisfSolo -eq '1') { return 'VISF standalone session. Other story mods were paused.' }
    $on = @(); if (Test-SqCarsOn $Run.Settings) { $on += 'Modded cars' }; if (Test-SqLogosOn $Run.Settings) { $on += 'Real logos' }; foreach ($m in Get-SqModsOn $Run.Settings) { $on += $script:sqMods[$m].Name }
    if (-not $on -or $Run.Engine -ne 'squeegeeta') { return '' }
    $bin = Join-Path (Get-SqStage $LauncherHome) 'bin'; $say = @()
    $what = @($on | Where-Object { $_ -in 'Modded cars', 'Real logos' }) -join ' and '
    if ($what) {
        $log = Get-SqCarsLog $LauncherHome $GameDir $Run.Started
        $text = $(if ($log) { Get-Content -LiteralPath $log -Raw } else { '' })
        if ($text -match 'Lite: packs active') { $say += "$what worked." }
        elseif ($text -match 'leaving [a-z ]*stock') { $say += "$what did not start: the game used its own cars." }
        elseif (-not $text) { $say += "$what left no log." }
    }
    $log = Get-Item -LiteralPath (Join-Path $bin 'vise.log') -ErrorAction SilentlyContinue
    $vise = $(if ($log -and $log.LastWriteTime -ge $Run.Started) { Get-Content -LiteralPath $log.FullName -Raw } else { '' })
    # What each of VISE's writes there once it runs.
    $ready = [ordered]@{ Wheelies = 'Twelve O''Clock [\d.]+ \| ready'; CustomRadio = "loaded plugin 'gta6-custom-radio\.asi'"; Dashboard = '\[dashboard\] ready'; Emotes = 'vi-emotes-pose: ready'; ExtendedShops = "loaded plugin 'ExtendedShops"; KneeDown = 'bike_camera: loaded'; RealFlorida = '\[RealBrandsVI\] v[\d.]+ .* loaded' }
    foreach ($m in $ready.Keys) { if ($Run.Settings.$m -eq '1') { $say += "$($script:sqMods[$m].Name) $(if ($vise -match $ready[$m]) { 'worked.' } else { 'did not start.' })" } }
    if ($Run.Settings.Homestead -eq '1') {
        $log = Get-Item -LiteralPath (Join-Path $bin 'mods\Homestead\homestead.log') -ErrorAction SilentlyContinue
        $text = $(if ($log -and $log.LastWriteTime -ge $Run.Started) { (Get-Content -LiteralPath $log.FullName -Raw) -replace '(?s)^.*(?=loaded into process )' })
        if ($text -match 'Homestead stopped: ([^\r\n]+)') { $say += "Homestead stopped: $($Matches[1])" }
        elseif ($text -match 'loaded into process ') { $say += 'Homestead worked.' } else { $say += 'Homestead did not start.' }
    }
    if ($Run.Settings.BetterGps -eq '1') {
        $log = Get-Item -LiteralPath (Join-Path $bin 'mods\x3gps.log') -ErrorAction SilentlyContinue
        $text = $(if ($log -and $log.LastWriteTime -ge $Run.Started) { Get-Content -LiteralPath $log.FullName -Raw } else { '' })
        $say += "Better GPS $(if ($text -match 'improving waypoint routes') { 'worked.' } else { 'did not start.' })"
    }
    if ($Run.Settings.TrueKeys -eq '1') {
        # (Written each time it reads its bindings, a few seconds into the game.)
        $f = Get-Item -LiteralPath (Join-Path (Get-SqStage $LauncherHome) 'truekeys\truekeys-status.txt') -ErrorAction SilentlyContinue
        $text = $(if ($f -and $f.LastWriteTime -ge $Run.Started) { Get-Content -LiteralPath $f.FullName -Raw } else { '' })
        if ($text -match '(?m)^problems 0\b') { $say += 'Truekeys worked.' }
        elseif ($text -match '(?m)^note ([^\r\n]+)') { $say += "Truekeys ran, but could not read a line of its bindings: $($Matches[1])" }
        else { $say += 'Truekeys did not start.' }
    }
    $exit = 0; try { $exit = $Run.Larp.ExitCode } catch { }
    if ($exit) { $say = @("The game stopped with an error, with $($on -join ' and ') on: try it with them off (Mods tab).") + $say }
    return ($say -join ' ')
}
function Get-SqCarsLog([string]$LauncherHome, [string]$GameDir, $Since) {
    $stage = Get-SqStage $LauncherHome
    foreach ($d in "$stage\logs", "$stage\bin\logs", "$stage\bin\mods\logs", "$stage\bin", "$stage\bin\mods", $stage, "$GameDir\logs", $GameDir) {
        $f = Get-Item -LiteralPath (Join-Path $d 'opensix-mods.log') -ErrorAction SilentlyContinue
        if ($f -and $f.LastWriteTime -ge $Since) { return $f.FullName }
    }
}

# Everything the Mods tab installed, taken out: the pack's six files in game\mods (nothing else there) and the session's folder.
function Remove-SqMods([string]$LauncherHome, [string]$GameDir) {
    if (Get-Process squeegta, larp -ErrorAction SilentlyContinue) { throw 'Close the game before removing mods.' }
    $mods = Join-Path $GameDir 'mods'; $stage = Get-SqStage $LauncherHome
    # (Only a pack this launcher put there: its loader's copy says so.)
    if (Test-Path -LiteralPath "$stage\cars") {
        foreach ($n in @($script:sqCars.Files.Keys) + 'levels.pack') { if (Test-Path -LiteralPath "$mods\$n") { Remove-Item -LiteralPath "$mods\$n" -Force } }
        if ((Test-Path -LiteralPath $mods) -and -not (Get-ChildItem -LiteralPath $mods -Force)) { Remove-Item -LiteralPath $mods -Force }
    }
    $keys = "$stage\truekeys\truekeys.ini"
    if (Test-Path -LiteralPath $keys) { Copy-Item -LiteralPath $keys -Destination (Join-Path $LauncherHome 'truekeys.ini') -Force }
    # The radio's songs, links and settings stay (what it fetched by itself does not).
    $radio = Get-SqRadioFolder $stage; $kept = Join-Path $LauncherHome 'custom-radio'
    if ((Test-Path -LiteralPath $radio) -and -not (Test-Path -LiteralPath $kept)) {
        foreach ($n in 'cache', 'tools') { if (Test-Path -LiteralPath "$radio\$n") { Remove-Item -LiteralPath "$radio\$n" -Recurse -Force } }
        Move-Item -LiteralPath $radio -Destination $kept
    }
    # Extended shops: its settings and the record of what was bought.
    $shops = Get-SqShopsFolder $stage; $kept = Join-Path $LauncherHome 'extended-shops'
    if (Test-Path -LiteralPath $shops) {
        [void][IO.Directory]::CreateDirectory($kept)
        foreach ($n in 'ExtendedShops.ini', 'data') { if (Test-Path -LiteralPath "$shops\$n") { Copy-Item -LiteralPath "$shops\$n" -Destination $kept -Recurse -Force } }
    }
    if (Test-Path -LiteralPath $stage) { Remove-Item -LiteralPath $stage -Recurse -Force }
}

# ---- The Mods tab (on the page New-Page made)
. (Join-Path $PSScriptRoot 'VisfSession.ps1')
. (Join-Path $PSScriptRoot 'ModsView.ps1')
function Add-SqModsPage($Settings) {
    Add-SqModLibrary $Settings
    $remove=$script:sqRemove
    Show-SqModState
    $script:modInstall.Add_Click({
        if ($script:sqSetup) { $script:sqSetup.cancel = $true; return }
        if ($script:run) { & $say 'Close the game before changing mods.'; return }
        $s = Get-Chosen; Save-Settings $s
        if ($s.VisfSolo -eq '1') {
            try {
                & $say 'Checking the local VISF release...'
                Install-SqVisf (Get-SqStage $home_)
                & $say 'VISF is installed. Press Play.'
            } catch { & $say $_.Exception.Message } finally { Update-SqModSummary }
            return
        }
        $mods = @(Get-SqModsOn $s)
        if (-not (Test-SqCarsOn $s) -and -not (Test-SqLogosOn $s) -and -not $mods) { & $say 'Turn a mod on first, or pick a car on the Cars tab.'; return }
        $script:modInstall.Text = 'Stop'
        try {
            Invoke-SqModSetup $home_ (Split-Path -Parent (Get-GameExe)) (Test-SqCarsOn $s) $mods $true $say $(if (Test-SqLogosOn $s) { 'get' })
            & $say 'The mods are installed. Press Play.'
        } catch { & $say "Mods: $($_.Exception.Message)" }
        finally { $script:modInstall.Text = 'Install / update'; Show-SqModState }
    })
    $remove.Add_Click({
        if ($script:sqSetup -or $script:run) { & $say 'Close the game, or stop the download, first.'; return }
        $answer = [System.Windows.Forms.MessageBox]::Show("Uninstall all story mods, including VISF and the Cars tab downloads? The original VISF ZIP stays in Downloads.`n`nYour saves, Homestead's homes beside them, your radio's songs and links, your Truekeys keys and the game's own files stay.", 'Uninstall mods', 'YesNo', 'Question')
        if ($answer -ne 'Yes') { return }
        try {
            Remove-SqMods $home_ (Split-Path -Parent (Get-GameExe))
            $script:sqSession.SelectedIndex=0
            $script:modCars.SelectedIndex = 0; $script:modLogos.SelectedIndex = 0; foreach ($c in $script:modSwitch.Values) { $c.SelectedIndex = 0 }
            Save-Settings (Get-Chosen)
            & $say 'The mods are gone. Play is the normal game.'
        } catch { & $say "Mods: $($_.Exception.Message)" }
        Show-SqModState
    })
    # Closing the window ends a download (it goes on from there next time).
    $form.Add_FormClosing({ if ($script:sqSetup) { $script:sqSetup.cancel = $true } })
}

# ---- The Cars tab: a page per kind, each car by its name in the game with what it can be.
# Local upgrade only. No models or executable content are downloaded.
function Install-SqCrx91([string]$LauncherHome, [string]$Source) {
    $ErrorActionPreference = 'Stop'
    $live = Join-Path $LauncherHome 'own-cars'
    $backup = Join-Path $LauncherHome 'own-cars-before-crx91'
    if ((Test-Path -LiteralPath $backup) -or !(Test-Path -LiteralPath "$Source\own.bin")) { return }
    $old = @{
        'own-cars.txt' = '8C49FF18E225A1DFCE8025DF5C4348E338D8AC8532FA1EB79A8EB1DA1452AC40'
        'own-names.txt' = '4294AF40A348A98AE2B814713330E0701A2E200BFD303DD5128C12CF4DBC575A'
        'own-packs.bin' = 'E4EB057500072EBADFABB2BC963DDBA00E5801789669448555BB0F21CCA2949E'
        'own-packs.txt' = 'DB20C09FDBC6CFEE0442D1A4B589560ED8253535F45289FB2E08796ACBEF5380'
        'own-seats.txt' = 'E3B0C44298FC1C149AFBF4C8996FB92427AE41E4649B934CA495991B7852B855'
        'own.bin' = 'ECC0C4F533834A194261243E5F5BB8F369D4E215B1D7DF2C04E38AFC49C8D3D0'
    }
    $new = @{
        'own-cars.txt' = '59EB7E6FF4E5DEF73D842C5DFABDED43CB0EE4B2AEBB8EB7C7BA3D809E5AFF37'
        'own-names.txt' = '2DB76461E09CE1E5A6C517C65497C3027BA08C3CD4A14903A397C399A83FC99F'
        'own-packs.bin' = 'B7BDAA4EA6C1DAA64BD822B4ED250B44F37285901E78B617E8F2E892606C3F30'
        'own-packs.txt' = '775FA9C34ECE77F7E6505A8D95A4A91578D041B479B7447C6A445C2A9D698CC7'
        'own-seats.txt' = 'E3B0C44298FC1C149AFBF4C8996FB92427AE41E4649B934CA495991B7852B855'
        'own.bin' = '8B2C83216B8E16D6197C0099D7880F4A547D88C8A687AE9A6B386A9968365E33'
    }
    function Check-Pack($dir,$expected) {
        foreach ($file in $expected.Keys) {
            if ((Get-FileHash -LiteralPath (Join-Path $dir $file) -Algorithm SHA256).Hash -ne $expected[$file]) {
                throw "Unexpected $file in $dir. The upgrade requires the original own-17 and CR-X V2 packs."
            }
        }
    }
    if (Get-Process squeegta,larp,game_scarlett_master -ErrorAction SilentlyContinue) { return }
    if ([Windows.Forms.MessageBox]::Show("Install the local 1991 Honda CR-X Si V2 pack? This replaces the 1988 option and backs up the current pack. Choose No to keep it and ask again next launch.",'CR-X V2','YesNo','Question') -ne 'Yes') { return }
    Check-Pack $live $old
    $temp = Join-Path $LauncherHome ('crx91-' + [guid]::NewGuid())
    [void][IO.Directory]::CreateDirectory($temp)
    try {
        foreach ($file in $new.Keys) { [IO.File]::Copy((Join-Path $Source $file),(Join-Path $temp $file)) }
        Check-Pack $temp $new
        if (Get-Process squeegta,larp,game_scarlett_master -ErrorAction SilentlyContinue) { throw 'Close the game before installing CR-X V2.' }
        [IO.Directory]::Move($live,$backup)
        try { [IO.Directory]::Move($temp,$live) }
        catch { [IO.Directory]::Move($backup,$live); throw }
    } finally {
        if ([IO.Directory]::Exists($temp)) {
            foreach ($file in $new.Keys) { [IO.File]::Delete((Join-Path $temp $file)) }
            [IO.Directory]::Delete($temp)
        }
    }
}

function Add-SqCarsPage($Settings) {
    try {
        . (Join-Path $here 'scripts\CrxV3.ps1')
        Install-SqCrxV3 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V3\pack3')
    } catch { [void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'CR-X V3 installation failed') }
    try {
        . (Join-Path $here 'scripts\CrxV4.ps1')
        Install-SqCrxV4 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V4\pack4')
    } catch { [void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'CR-X V4 installation failed') }
    try {
        . (Join-Path $here 'scripts\CrxV5.ps1')
        Install-SqCrxV5 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V5\pack5')
    } catch { [void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'CR-X V5 installation failed') }
    try {
        . (Join-Path $here 'scripts\CrxV6.ps1')
        Install-SqCrxV6 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V6\pack6')
    } catch { [void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'CR-X V6 installation failed') }
    try {
        . (Join-Path $here 'scripts\CrxV8.ps1')
        Install-SqCrxV8 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V8\pack8')
    } catch { [void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'CR-X V8 installation failed') }
    try {
        . (Join-Path $here 'scripts\CrxV9.ps1')
        Install-SqCrxV9 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V9\pack9')
    } catch { [void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'CR-X V9 installation failed') }
    try {
        . (Join-Path $here 'scripts\CrxV10.ps1')
        Install-SqCrxV10 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V10\pack10')
    } catch { [void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'CR-X V10 installation failed') }
    try {
        . (Join-Path $here 'scripts\CrxV11.ps1')
        Install-SqCrxV11 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V11\pack11')
    } catch { [void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'CR-X V11 installation failed') }
    try {
        . (Join-Path $here 'scripts\CrxV12.ps1')
        Install-SqCrxV12 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V12\pack12')
    } catch { [void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'CR-X V12 installation failed') }
    try {
        . (Join-Path $here 'scripts\CrxV13.ps1')
        Install-SqCrxV13 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V13\pack13')
    } catch { [void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'CR-X V13 installation failed') }
    try {
        . (Join-Path $here 'scripts\CrxV14.ps1')
        Install-SqCrxV14 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V14\pack14')
    } catch { [void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'CR-X V14 installation failed') }
    try {
        . (Join-Path $here 'scripts\CrxV15.ps1')
        Install-SqCrxV15 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V15\pack15')
    } catch { [void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'CR-X V15 installation failed') }
    try {
        . (Join-Path $here 'scripts\CrxV16.ps1')
        Install-SqCrxV16 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V16\pack16')
    } catch { [void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'CR-X V16 installation failed') }
    try {
        . (Join-Path $here 'scripts\CrxV17.ps1')
        Install-SqCrxV17 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V17\pack17')
    } catch { [void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'CR-X V17 installation failed') }
    try {
        . (Join-Path $here 'scripts\CrxV18.ps1')
        Install-SqCrxV18 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V18\pack18')
    } catch { [void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'CR-X V18 installation failed') }
    try {
        . (Join-Path $here 'scripts\CrxV19.ps1')
        Install-SqCrxV19 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V19\pack19')
    } catch { [void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'CR-X V19 installation failed') }
    try {
        . (Join-Path $here 'scripts\CrxV20.ps1')
        Install-SqCrxV20 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V20\pack20')
        Install-SqCrxV21 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V21\pack21')
        Install-SqCrxV22 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V22\pack22')
        Install-SqCrxV23 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V23\pack23')
        Install-SqCrxV24 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V24\pack24')
        Install-SqCrxV25 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V25\pack25')
        Install-SqCrxV26 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V26\pack26')
        Install-SqCrxV27 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V27\pack27')
        Install-SqCrxV28 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V28\pack28')
        Install-SqCrxV29 $home_ (Join-Path $env:USERPROFILE 'Documents\ChatGPT\SqueeGTA\CRX-V29\pack29')
    } catch { [void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'CR-X V20/V21/V22/V23/V24/V25/V26/V27/V28/V29 installation failed') }
    try {
        . (Join-Path $here 'scripts\CrxLocal.ps1')
        Install-SqCrxLocal $home_
    } catch { [void][Windows.Forms.MessageBox]::Show($_.Exception.Message, 'CR-X update failed') }
    # Retire only the old CR-X callbacks left in a persistent stage.
    foreach ($version in 16..20) {
        $obsolete = Join-Path (Get-SqStage $home_) "bin\scripts\squeegta_crx$version.luau"
        if (Test-Path -LiteralPath $obsolete -PathType Leaf) { Remove-Item -LiteralPath $obsolete -ErrorAction Stop }
    }
    $source91 = Join-Path $env:USERPROFILE 'Documents\Codex\2026-12-20\new-chat\crx91\pack2'
    try { Install-SqCrx91 $home_ $source91 }
    catch { [void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'CR-X V2 installation failed') }

    $outer = $script:page; $outer.AutoScroll = $false
    $labelW = 150   # (Add-Row's, narrower here: the real cars' names are long.)
    $picks = @(Resolve-SqCrxChoice (Get-SqStage $home_) (Get-SqCarPicks $Settings.CarPicks)); $own = @(Get-SqOwnCars (Get-SqStage $home_))
    $table = @(Get-SqCarTable)
    $kinds = New-Object SqTabs; $kinds.Dock = 'Fill'
    $bar = New-Object System.Windows.Forms.Panel; $bar.Dock = 'Top'; $bar.Height = 84; $bar.BackColor = $pageBack
    $outer.Controls.Add($kinds); $outer.Controls.Add($bar)
    $l = New-Object System.Windows.Forms.Label
    $l.Text = 'Modded cars'; $l.Font = $headFont; $l.ForeColor = $accent; $l.AutoSize = $true; $l.Location = New-Object System.Drawing.Point(16, 14)
    $script:modCars = New-Combo @((Item 'Off: the game''s own cars' '0'), (Item 'On: my picks below' '1')) $Settings.RealCars
    $script:modCars.Width = 210; $script:modCars.Location = New-Object System.Drawing.Point(140, 11)
    $ll = New-Object System.Windows.Forms.Label
    $ll.Text = 'Real logos'; $ll.Font = $headFont; $ll.ForeColor = $accent; $ll.AutoSize = $true; $ll.Location = New-Object System.Drawing.Point(16, 50)
    $script:modLogos = New-Combo @((Item 'Off: the game''s own badges' '0'), (Item 'On: cars left on Default' '1')) $Settings.RealLogos
    $script:modLogos.Width = 210; $script:modLogos.Location = New-Object System.Drawing.Point(140, 47)
    $ln = New-Object System.Windows.Forms.Label
    $ln.Text = 'Real makers'' badges on the game''s own cars. Modded ones are left alone.'; $ln.ForeColor = $muted; $ln.AutoSize = $true; $ln.Location = New-Object System.Drawing.Point(366, 51)
    foreach ($c in $ll, $script:modLogos) {
        $c.Tag = [string[]]@('Real logos', "The makers' own badges and stickers on every vehicle left on Default below, also with Modded cars off. By robin00795, 1.9. Names in menus stay the game's. Motorcycles take their badges from pictures all vehicles share. The first Play with it on downloads 0.3 GB, makes the logos from your own game files in about a minute and uses 5 GB of disk. It needs the modded cars' files too (3.6 GB, once).")
        $c.Add_MouseEnter($showAbout)
    }
    $script:modCarCount = New-Object System.Windows.Forms.Label
    $script:modCarCount.ForeColor = $muted; $script:modCarCount.AutoSize = $true; $script:modCarCount.Location = New-Object System.Drawing.Point(366, 15)
    $none = New-Object System.Windows.Forms.Button
    $none.Text = 'All back to default'; $none.Width = 170; $none.Height = 29; $none.Location = New-Object System.Drawing.Point(666, 10)
    foreach ($c in $l, $script:modCars) {
        $c.Tag = [string[]]@('Modded cars', "Off keeps your picks but plays with the game's own cars. The first Play with a pick downloads the car loader and its data (3.6 GB, once). If a car looks wrong, set it back to Default.")
        $c.Add_MouseEnter($showAbout)
    }
    $bar.Controls.AddRange(@($l, $script:modCars, $script:modCarCount, $none, $ll, $script:modLogos, $ln))
    $script:modCarPicks = [ordered]@{}
    foreach ($kind in $table | Select-Object -ExpandProperty Kind -Unique) {
        $p = New-Object System.Windows.Forms.TabPage
        $p.Text = $kind; $p.BackColor = $pageBack; $p.AutoScroll = $true
        [void]$kinds.TabPages.Add($p)
        $script:page = $p; $script:colY = @(14, 14)
        $cars = @($table | Where-Object Kind -eq $kind); $half = [Math]::Ceiling($cars.Count / 2)
        for ($i = 0; $i -lt $cars.Count; $i++) {
            $c = $cars[$i]; $script:col = [int]($i -ge $half)
            $items = @(Item 'Default' ''); $more = ''
            foreach ($o in $own | Where-Object Id -eq $c.Id | Sort-Object Key -Unique) { $items += Item $o.Name "own.$($o.Key)"; $more += " $($o.Name) is a model added on this PC." }
            if (-not $more) { $more = ' Nothing else is added for it yet.' }
            $now = "$(@($picks | Where-Object { $_ -like "$($c.Id)=*" }) -replace '^\w+=')"
            if ($now -like 'own.*' -and $now -notin @($items | ForEach-Object Value)) { $now = '' }
            $script:modCarPicks[$c.Id] = Add-Choice $c.Name $items "$now" "Default is the game's own $($c.Name).$more The choice changes every one of them in the city, from the next Play."
        }
    }
    $script:page = $outer
    foreach ($c in $script:modCarPicks.Values) {
        # (Picking a car is asking for it: the switch goes on by itself.)
        $c.Add_SelectedIndexChanged({ if ($this.SelectedItem.Value -and -not $script:modCarsQuiet) { $script:modCars.SelectedIndex = 1 }; Show-SqCarCount })
    }
    $none.Add_Click({
        $script:modCarsQuiet = $true
        try { foreach ($c in $script:modCarPicks.Values) { $c.SelectedIndex = 0 } } finally { $script:modCarsQuiet = $false }
        Show-SqCarCount
    })
    Show-SqCarCount
}
function Get-SqCarChoice { @($script:modCarPicks.Keys | Where-Object { $script:modCarPicks[$_].SelectedItem.Value } | ForEach-Object { "$_=$($script:modCarPicks[$_].SelectedItem.Value)" }) -join ',' }
function Show-SqCarCount {
    if ($script:modCarsQuiet) { return }
    $n = @($script:modCarPicks.Values | Where-Object { $_.SelectedItem.Value }).Count
    $script:modCarCount.Text = $(if ($n) { "$n of $($script:modCarPicks.Count) modded" } else { 'Nothing picked: all default' })
}

function Show-SqModState {
    # (Without Get-GameExe's file picker: this runs as the window opens.)
    $game = @((Get-Content -LiteralPath (Join-Path $here 'game-path.txt') -ErrorAction SilentlyContinue | Select-Object -First 1), 'D:\GTA6\game_scarlett_master.exe') |
        Where-Object { $_ -and (Test-Path -LiteralPath $_) } | Select-Object -First 1
    $cars = $false; try { if ($game) { $cars = Test-SqCars (Split-Path -Parent $game) (Get-SqStage $home_) } } catch { }
    $word = { param($b) if ($b) { 'installed' } else { 'not installed' } }
    $logos = $false; try { $logos = Test-SqLogos (Get-SqStage $home_) } catch { }

    foreach ($id in $script:sqBadges.Keys) {
        $there=$false
        try { $there=& $script:sqMods[$id].Test (Get-SqStage $home_) } catch {}
        $badge=$script:sqBadges[$id]
        $badge.Text=if ($there) {'Installed'} elseif ($id -eq 'KneeDown') {'Local ZIP'} else {'Not installed'}
        $badge.ForeColor=if ($there) {[SqSkin]::Teal} else {[SqSkin]::Muted}
    }
    $tk=$false
    try { $tk=Test-SqTrueKeys (Get-SqStage $home_) } catch {}
    $script:modState.Text="Car loader $(& $word $cars)  /  Logos $(& $word $logos)" + [Environment]::NewLine + "Truekeys $(& $word $tk)"
    Update-SqModSummary
}






