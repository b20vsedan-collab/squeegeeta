# Microsoft Edge WebView2, which Vice Living's phone host draws its apps with (Windows 11 has it; Windows 10 may not).
function Test-WebView2 {
    foreach ($k in 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\EdgeUpdate\Clients\{F3017226-FE2A-4295-8BDF-00C3A9A7E4C5}',
                   'HKCU:\SOFTWARE\Microsoft\EdgeUpdate\Clients\{F3017226-FE2A-4295-8BDF-00C3A9A7E4C5}') {
        $v=(Get-ItemProperty $k -Name pv -ErrorAction SilentlyContinue).pv
        if ($v -and $v -ne '0.0.0.0') { return $true }
    }
    return $false
}
function Check-Game($Game) {
    $reader = [IO.BinaryReader]::new([IO.File]::OpenRead($Game))
    try {
        $reader.BaseStream.Position = 60
        $reader.BaseStream.Position = $reader.ReadInt32() + 8
        if ($reader.ReadUInt32() -ne 1794606036) { throw 'Unsupported game timestamp' }
    } finally { $reader.Dispose() }
    $xml = [xml](Get-Content (Join-Path (Split-Path $Game) 'AppxManifest.xml') -Raw)
    if ($xml.Package.Identity.Version -ne '1.0.2.1') { throw 'Unsupported game version' }
}
function Check-Asset($Path,$Entry) {
    if ((Get-Item -LiteralPath $Path).Length -ne [long]$Entry.size -or
        (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash -ne $Entry.sha256) {
        throw "Size or SHA-256 mismatch for $Path"
    }
}
function Expand-Verified($Bundle,$Archive,$Out) {
    if ($Bundle.schema -ne 1 -or $Bundle.name -ne 'ViceHook' -or
        $Bundle.game_builds -notcontains '1.0.2.1' -or [version]$Bundle.version -lt [version]'0.16.0') {
        throw 'Unsupported ViceHook release or game build'
    }
    Check-Asset $Archive $Bundle.zip
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $zip = [IO.Compression.ZipFile]::OpenRead($Archive)
    try {
        $allowed = @('ViceHook.dll','ViceMenu.asi','ViceLua.asi','ViceLuau.asi')
        $seen = @()
        foreach ($f in $Bundle.files) {
            $file = [IO.Path]::GetFileName($f.path)
            if ($file -notin $allowed -or $file -in $seen -or $f.path -ne "bin/$file" -or $f.to -ne "mods/$file") { throw 'Unexpected bundle entry' }
            $entry = $zip.GetEntry($f.path)
            if (!$entry) { $entry = $zip.GetEntry($f.path.Replace('/','\')) }
            if (!$entry -or $entry.Length -ne $f.size -or $entry.Length -gt 100MB) { throw 'Invalid ZIP entry' }
            $dest = Join-Path $Out $file
            [IO.Compression.ZipFileExtensions]::ExtractToFile($entry,$dest)
            Check-Asset $dest $f
            $seen += $file
        }
        if ('ViceHook.dll' -notin $seen -or 'ViceMenu.asi' -notin $seen) { throw 'Missing trainer binaries' }
    } finally { $zip.Dispose() }
}
# (12-23) A newer ViceHook release replaces the installed one, at most once in 12 hours and never blocking Play (offline,
# GitHub down, a check that fails: the installed one stays; the reason is in vicehook-update.txt). Same checks as the
# first install (bundle SHA-256, release URL, each file's size and SHA-256). Only ViceHook's own four files change;
# ViceMenu.ini, scripts and other mods stay.
function Update-Menu($Root) {
    $mods = Join-Path $Root 'mods'
    $stamp = Join-Path $Root 'vicehook-checked.txt'
    if ((Test-Path $stamp) -and ((Get-Date) - (Get-Item $stamp).LastWriteTime).TotalHours -lt 12) { return }
    $installed = Get-Content "$mods\bundle.json" -Raw -Encoding UTF8 | ConvertFrom-Json
    $stage = Join-Path $Root ([guid]::NewGuid().ToString())
    try {
        New-Item -ItemType Directory -Force "$stage\mods" | Out-Null
        $ProgressPreference = 'SilentlyContinue'
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        $url = 'https://github.com/0x000NULL/vicehook/releases/latest/download/vicehook-bundle.json'
        Invoke-WebRequest -UseBasicParsing $url -OutFile "$stage\bundle.json" -TimeoutSec 20
        Invoke-WebRequest -UseBasicParsing "$url.sha256" -OutFile "$stage\hash" -TimeoutSec 20
        if ((Get-Content "$stage\hash" -Raw).Trim().Split(' ')[0] -ne (Get-FileHash "$stage\bundle.json").Hash) { throw 'Manifest checksum mismatch' }
        $bundle = Get-Content "$stage\bundle.json" -Raw -Encoding UTF8 | ConvertFrom-Json
        Set-Content -LiteralPath $stamp -Value "checked: latest $($bundle.version), installed $($installed.version)"
        if ([version]$bundle.version -le [version]$installed.version) { return }
        if ($bundle.zip.url -cnotmatch '^https://github\.com/0x000NULL/vicehook/releases/download/v[0-9.]+/[a-zA-Z0-9._-]+\.zip$') { throw 'Unexpected release URL' }
        Invoke-WebRequest -UseBasicParsing $bundle.zip.url -OutFile "$stage\release.zip" -TimeoutSec 150
        Expand-Verified $bundle "$stage\release.zip" "$stage\mods"
        foreach ($f in $bundle.files) { $file = [IO.Path]::GetFileName($f.path); Copy-Item -LiteralPath "$stage\mods\$file" -Destination "$mods\$file" -Force }
        Copy-Item "$stage\bundle.json" "$mods\bundle.json" -Force
        Set-Content -LiteralPath (Join-Path $Root 'vicehook-update.txt') -Value "$(Get-Date -Format s): ViceHook $($installed.version) -> $($bundle.version)"
    } finally { Remove-Item -LiteralPath $stage -Recurse -Force -ErrorAction SilentlyContinue }
}
function Install-Menu($Root) {
    $mods = Join-Path $Root 'mods'
    if (Test-Path "$mods\bundle.json") {
        try { Update-Menu $Root } catch { Set-Content -LiteralPath (Join-Path $Root 'vicehook-update.txt') -Value "$(Get-Date -Format s): update not applied: $($_.Exception.Message)" }
    }
    if (!(Test-Path $mods)) {
        $stage = Join-Path $Root ([guid]::NewGuid().ToString())
        $outDir = New-Item -ItemType Directory -Path "$stage\mods" -Force
        $ProgressPreference = 'SilentlyContinue'
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        $url = 'https://github.com/0x000NULL/vicehook/releases/latest/download/vicehook-bundle.json'
        Invoke-WebRequest -UseBasicParsing $url -OutFile "$stage\bundle.json" -TimeoutSec 45
        Invoke-WebRequest -UseBasicParsing "$url.sha256" -OutFile "$stage\hash" -TimeoutSec 45
        if ((Get-Content "$stage\hash" -Raw).Trim().Split(' ')[0] -ne (Get-FileHash "$stage\bundle.json").Hash) { throw 'Manifest checksum mismatch' }
        $bundle = Get-Content "$stage\bundle.json" -Raw -Encoding UTF8 | ConvertFrom-Json
        if ($bundle.zip.url -cnotmatch '^https://github\.com/0x000NULL/vicehook/releases/download/v[0-9.]+/[a-zA-Z0-9._-]+\.zip$') { throw 'Unexpected release URL' }
        Invoke-WebRequest -UseBasicParsing $bundle.zip.url -OutFile "$stage\release.zip" -TimeoutSec 150
        Expand-Verified $bundle "$stage\release.zip" $outDir.FullName
        Copy-Item "$stage\bundle.json" "$stage\mods\bundle.json"
        [IO.Directory]::Move($outDir.FullName,$mods)
        Remove-Item -LiteralPath "$stage\release.zip"
    }
    $bundle = Get-Content "$mods\bundle.json" -Raw -Encoding UTF8 | ConvertFrom-Json
    foreach ($f in $bundle.files) { Check-Asset (Join-Path $mods ([IO.Path]::GetFileName($f.path))) $f }
    $lua = New-Item -ItemType Directory -Force "$mods\scripts\Squeegeeta"
    foreach ($file in 'main.lua','manifest.ini') { Copy-Item -LiteralPath (Join-Path $PSScriptRoot $file) -Destination $lua.FullName -Force }
}
# (12-23) ViceHook draws its menus in a window kept above the game, even with the menu closed. A window over a
# borderless game stops Windows from showing the game's frames directly (composited instead): a frame more of input
# delay and less even pacing (the user's first Trainer drive felt sluggish at ~30 fps: frame-to-frame change p95 14.8
# ms against 10.4-12.6 without mods). ViceHook's own option `[overlay] in_frame=1` (its docs/wiki/vicehook-ini.md, since
# 0.14.0) draws them into the game's picture instead and goes back to its window by itself when it sees no frames.
# Set where ViceHook.ini has no in_frame of its own; a value someone wrote stays.
function Set-ViceHookInFrame($Mods) {
    if (!(Test-Path -LiteralPath (Join-Path $Mods 'ViceHook.dll'))) { return }
    $ini = Join-Path $Mods 'ViceHook.ini'
    $text = if (Test-Path -LiteralPath $ini) { [IO.File]::ReadAllText($ini) } else { "; ViceHook.ini (the Squeegeeta Trainer set [overlay] in_frame)`r`n" }
    if ($text -match '(?im)^\s*in_frame\s*=') { return }
    $section = '(?im)^([ \t]*\[overlay\][ \t]*)(?=\r?$)'
    if ($text -match $section) { $text = ([regex]$section).Replace($text, "`$1`r`nin_frame=1", 1) }
    else { $text = $text.TrimEnd() + "`r`n`r`n[overlay]`r`nin_frame=1`r`n" }
    # ASCII: a UTF-8 mark in front would make Windows misread the file's first line (ViceHook's docs).
    [IO.File]::WriteAllText($ini, $text, [Text.Encoding]::ASCII)
}
# (12-24, user: the launchers in parity.) Story mode is the one that gets tuned: the Trainer takes
# its launcher settings and in-game graphics at every Play (Mods tab, Graphics from: Story mode), for that launch only.
# Left out: what is each launcher's own (FPS counter, sound, engine and build choices, one-time marks, test recordings).
$script:storyKeepOwn = 'TrainerMode','Overlay','AudioDeviceId','AudioDeviceName','Volume','Engine2','Pgo3','Profile',
    'ProfileKey','Profile101','Capture102','City102','Trial104','AbTest13','ZipLogs','SettingsReset1','LampShadows1',
    'VodkaNvProfile1','NvProfile1','NvProfile2','RecordThreadsLast','VisfSolo','SpotifyApp','RealCars','CarPicks','RealLogos','Wheelies','StuntzMode','RealStuntz','CustomRadio','Dashboard','Emotes','Homestead','ExtendedShops','BetterGps','RealFlorida','KneeDown','TrueKeys'
function Get-StorySettings($File, $s, $Defaults) {
    if (!(Test-Path -LiteralPath $File)) { return $null }
    try { $saved = Get-Content -LiteralPath $File -Raw -Encoding UTF8 | ConvertFrom-Json } catch { return $null }
    if (!$saved) { return $null }
    $o = @{}
    foreach ($k in @($s.Keys)) {
        if ($k -in $script:storyKeepOwn) { continue }
        # A setting newer than story mode's file: the launcher's default, as story mode itself would use.
        $v = if ($saved.PSObject.Properties[$k]) { [string]$saved.$k } elseif ($Defaults -and $Defaults.Contains($k)) { [string]$Defaults[$k] } else { continue }
        if ([string]$s[$k] -ne $v) { $o[$k] = $v }
    }
    return $o
}
# (12-23, user: "give me back my input lag" with mods on.) What a session
# changes of the player's settings, for that launch only: story mode's ($Story, from Get-StorySettings), and with the
# trainer and any mod on (and the Mods tab left at Lighter): upscaler Quality for Ultra quality or DLAA, crowds and
# traffic at most 70 %, game detail Lighter, reflections at the game's own size. Trainer alone: story mode's as they
# are.
# (12-30, user: the Trainer and its mods in parity with story mode.) One set of story mods for both launchers: their switches
# are in story mode's settings.json, the Trainer reads and writes them there. Only these keys, nothing else of that file.
$script:storyModKeys = 'RealCars','CarPicks','RealLogos','Wheelies','StuntzMode','RealStuntz','CustomRadio','SpotifyApp','Dashboard','Emotes','Homestead','ExtendedShops','BetterGps','RealFlorida','KneeDown','TrueKeys','Vignette','ColorTint'
function Read-StoryMods($File, $s, $Defaults) {
    $s.VisfSolo = '0'   # (a session of its own, without the Trainer)
    if (!(Test-Path -LiteralPath $File)) { return }
    try { $saved = Get-Content -LiteralPath $File -Raw -Encoding UTF8 | ConvertFrom-Json } catch { return }
    if (!$saved) { return }
    foreach ($k in $script:storyModKeys) { $s[$k] = $(if ($saved.PSObject.Properties[$k]) { [string]$saved.$k } else { [string]$Defaults[$k] }) }
}
function Save-StoryMods($File, $s) {
    if (!(Test-Path -LiteralPath $File)) { return }
    try { $saved = Get-Content -LiteralPath $File -Raw -Encoding UTF8 | ConvertFrom-Json } catch { return }
    if (!$saved) { return }
    $changed = $false
    foreach ($k in $script:storyModKeys) {
        if ($null -eq $s[$k] -or ($saved.PSObject.Properties[$k] -and [string]$saved.$k -ceq [string]$s[$k])) { continue }
        $saved | Add-Member -NotePropertyName $k -NotePropertyValue ([string]$s[$k]) -Force; $changed = $true
    }
    if ($changed) { $saved | ConvertTo-Json | Set-Content -LiteralPath $File -Encoding UTF8 }
}
# The program for a Trainer session with story mode's mods in it. $Story is what Use-SqMods made ready; it is $Plain with none on,
# and the Trainer's own folder ($Own) is used as always. larp loads <folder above>\mods and <its folder>\mods, so story
# mode's folder is started through trainer\storybin, a link to it: above it are the Trainer's mods and saves, in it story
# mode's. Vice Living's part for VISE goes beside story mode's, and is noted (StoryMods.ps1 Clear-SqTrainerFiles).
function Join-StorySession([string]$Root, [string]$Stage, [string]$Own, [string]$Story, [string]$Plain, $Prefs) {
    if ($Story -eq $Plain) { return $Own }
    $bin = Split-Path $Story; $link = "$Root\storybin"
    $item = Get-Item -LiteralPath $link -Force -ErrorAction SilentlyContinue
    if ($item) {
        if (!($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) { throw "$link is in the way: move it elsewhere." }
        [IO.Directory]::Delete($link)   # (the link alone)
    }
    [void](New-Item -ItemType Junction -Path $link -Target $bin)
    # (larp.exe: the name ViceHook knows. Its own ViceHook.dll is in the Trainer's mods; a second one would be another copy.)
    Copy-SqNewer $Story "$bin\larp.exe"
    if (Test-Path -LiteralPath "$bin\ViceHook.dll") { Remove-Item -LiteralPath "$bin\ViceHook.dll" -Force }
    if ($Prefs.Living) {
        $from = "$Root\livingbin"; $notes = @()
        foreach ($f in Get-ChildItem -LiteralPath $from -Recurse -File) {
            $rel = $f.FullName.Substring($from.Length + 1)
            if ($rel -notmatch '^(xinput1_4\.dll|vise_core\.dll|vise\.ini|(profiles|plugins|scripts)\\.+)$' -or (Test-Path -LiteralPath "$bin\$rel")) { continue }
            $notes += "$($f.FullName)`t$rel"
        }
        # (Noted first: a stop half way leaves nothing behind that is not known.)
        [IO.File]::WriteAllLines("$Stage\trainer-files.txt", [string[]]$notes)
        foreach ($n in $notes) { $p = $n.Split("`t"); Copy-SqNewer $p[0] "$bin\$($p[1])" }
    }
    return "$link\larp.exe"
}
function Test-LighterSession($s, $prefs) {
    if ($s.TrainerMode -ne '1') { return $false }
    return [bool](($prefs.Living -or $prefs.Cars -or $prefs.Weather -or $prefs.Camera) -and $prefs.Lighter -ne $false)
}
function Get-SessionGraphics($s, $prefs, $Story) {
    $o = @{}
    # Trainer off means no mods; or story mode's left out of the Trainer.
    if ($s.TrainerMode -ne '1' -or $prefs.StoryMods -eq $false) { foreach ($k in $script:storyModKeys) { if ($k -notin 'CarPicks','Vignette','ColorTint' -and $s[$k] -eq '1') { $o[$k] = '0' } } }
    if ($Story) { foreach ($k in $Story.Keys) { $o[$k] = $Story[$k] } }
    if (Test-LighterSession $s $prefs) {
        $now = { param($k) if ($o.ContainsKey($k)) { $o[$k] } else { $s[$k] } }
        if ((& $now 'Quality4') -in 'ultraquality','dlaa') { $o.Quality4 = 'quality' }
        foreach ($k in 'Crowd','Traffic') { $v = & $now $k; if (!$v -or [double]$v -gt 0.7) { $o[$k] = '0.7' } }
        if ((& $now 'GameDetail2') -in 'smart','') { $o.GameDetail2 = 'lighter' }
        if ((& $now 'FullReflections') -eq '1') { $o.FullReflections = '0' }
        if ((& $now 'RayRecon') -eq 'max') { $o.RayRecon = 'on' }
    }
    return $o
}
# Story mode's in-game graphics (settings.ini) for this session's data folder. The folder's own file is kept beside it
# (settings.own.ini) and comes back when the choice is Its own. Lighter: lamp shadows and reflections back to the
# game's own quality. controls.ini: story mode's while it is the newer one.
function Set-SessionFiles($StoryDir, $Dir, [bool]$FromStory, [bool]$Lighter) {
    $file = Join-Path $Dir 'settings.ini'; $own = Join-Path $Dir 'settings.own.ini'; $from = Join-Path $StoryDir 'settings.ini'
    if (!$FromStory) {
        if (Test-Path -LiteralPath $own) { Move-Item -LiteralPath $own -Destination $file -Force }
    } elseif (Test-Path -LiteralPath $from) {
        [void](New-Item -ItemType Directory -Force $Dir)
        if ((Test-Path -LiteralPath $file) -and !(Test-Path -LiteralPath $own)) { Copy-Item -LiteralPath $file -Destination $own }
        $lines = @(Get-Content -LiteralPath $from -Encoding UTF8)
        if ($Lighter) { $lines = @($lines | ForEach-Object { $_ -replace '^(\s*(?:local_shadow_quality|reflection_quality)\s*=\s*)[^;#]*?(\s*[;#].*)?$', '${1}default${2}' }) }
        Set-Content -LiteralPath $file -Value $lines -Encoding UTF8
    }
    $keys = Join-Path $StoryDir 'controls.ini'; $mine = Join-Path $Dir 'controls.ini'
    if ((Test-Path -LiteralPath $keys) -and (Test-Path -LiteralPath $Dir) -and
        (!(Test-Path -LiteralPath $mine) -or (Get-Item -LiteralPath $keys).LastWriteTimeUtc -gt (Get-Item -LiteralPath $mine).LastWriteTimeUtc)) {
        Copy-Item -LiteralPath $keys -Destination $mine -Force
    }
}
# (12-23, user: pop-ups at the bottom about mods.) ViceHook's own update check off ([updates] check=0): the launcher
# keeps ViceHook up to date itself (Update-Menu), so its in-game notice only repeats that.
function Set-ViceHookQuiet($Mods) {
    $ini = Join-Path $Mods 'ViceHook.ini'
    if (!(Test-Path -LiteralPath $ini)) { return }
    $text = [IO.File]::ReadAllText($ini)
    $quiet = [regex]::Replace($text, '(?im)^([ \t]*check[ \t]*=[ \t]*)1', '${1}0')
    if ($quiet -ne $text) { [IO.File]::WriteAllText($ini, $quiet, [Text.Encoding]::ASCII) }
}
function Prepare-Engine($Root,$Exe,$Game,$prefs) {
    Check-Game $Game
    if (Get-Process -Name squeegta, larp -ErrorAction SilentlyContinue) { throw 'Close the running game first.' }
    if (Get-ChildItem "$env:LOCALAPPDATA\larp\mods" -File -Filter *.dll -ErrorAction SilentlyContinue) { throw 'Global larp mods detected. Resolve the conflict before launching.' }
    if (!$prefs.Zombies) { Install-Menu $Root }
    foreach ($m in "$Root\mods","$Root\undead\mods") { Set-ViceHookInFrame $m; Set-ViceHookQuiet $m }
    $dest=if ($prefs.Zombies) { "$Root\undead\bin" } elseif ($prefs.Living) { "$Root\livingbin" } else { "$Root\bin" }
    $bin = New-Item -ItemType Directory -Force $dest
    $source = Split-Path $Exe
    # Named larp.exe here: ViceHook finds the save folder by the program's name and knows that one, not squeegta.exe.
    Copy-Item -LiteralPath $Exe -Destination "$dest\larp.exe" -Force
    Get-ChildItem -LiteralPath $source -Filter *.dll -File | Where-Object Name -Match '^(msvcp140|vcruntime140(_1)?|SDL3|D3D12Core|dxil|dxcompiler)\.dll$' | Copy-Item -Destination $bin.FullName -Force
    if (Test-Path "$source\D3D12") {
        $agility = New-Item -ItemType Directory -Force "$dest\D3D12"
        Copy-Item -Path "$source\D3D12\*" -Destination $agility.FullName -Recurse -Force
    }
    return "$dest\larp.exe"
}
