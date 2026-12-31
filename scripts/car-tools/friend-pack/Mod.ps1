# The installer of every vehicle mod for a friend: the same file in all of them, never changed for one. data\pack.txt says which mod it is.
# How it works, how to make a pack and how to test one: docs/friend-packs.md in Squeegeeta's repository.
# Check     : reads only, says what is there
# Install   : puts this mod's data into <game>\mods\friend-mods\<id>, then makes everything the mods share again
# Uninstall : takes that folder away, then the same. The last one out puts back what was there before
# What the mods share (the loader's list and data, the game's sticker file) is never edited in place: it is made whole, from the mods
# that are there, beside the old one, and then put in its place. So the order they go in and out in makes no difference.
param([ValidateSet('Check', 'Install', 'Uninstall')][string]$Mode = 'Check', [string]$Game = '', [string]$LauncherDir = '', [switch]$Yes)
$ErrorActionPreference = 'Stop'
$data = Join-Path $PSScriptRoot 'data'
$saved = Join-Path $PSScriptRoot 'my-folders.txt'
$sizes = [ordered]@{ levels = 76155065056L; packs = 4798213264L }
$trailers = @{ levels = 119520; packs = 7312 }
$names = 'levels.o6tail', 'packs.o6tail', 'levels.o6meta', 'packs.o6meta', 'opensix-lite.txt'
$part = 'levels.bin', 'packs.bin', 'lines.txt', 'levels.o6meta', 'packs.o6meta', 'pack.txt'
$exes = 'larp.exe', 'vodka.exe', 'loserways.exe'
$stickerSize = 890206208L; $stickerSum = 'A3AAE83237FEDD1F7C32E8AB2ADC8BF9A87D8B019A2242C5181547714B00F8CC'
$script:started = $false; $script:kept2 = $false

function Get-Sum([string]$Path) { (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash }
function Test-File([string]$Path) { return [IO.File]::Exists($Path) }
function Remove-File([string]$Path) { if ([IO.File]::Exists($Path)) { [IO.File]::SetAttributes($Path, 'Normal'); [IO.File]::Delete($Path) } }
function Remove-Folder([string]$Path) { if ([IO.Directory]::Exists($Path)) { [IO.Directory]::Delete($Path, $true) } }
function Move-Over([string]$From, [string]$To) { Remove-File $To; [IO.File]::Move($From, $To) }
function ConvertTo-Bytes([string]$Hex) { $b = New-Object byte[] ($Hex.Length / 2); for ($i = 0; $i -lt $b.Length; $i++) { $b[$i] = [Convert]::ToByte($Hex.Substring(2 * $i, 2), 16) }; , $b }
function Read-Pack([string]$Dir) {
    if (-not (Test-File "$Dir\pack.txt")) { throw "$Dir\pack.txt is missing. Unzip the whole folder again." }
    $p = @{ dir = $Dir; stickers = '' }
    foreach ($l in [IO.File]::ReadAllLines("$Dir\pack.txt")) { if ($l) { $k, $v = $l.Split('=', 2); $p[$k] = $v } }
    if ($p.format -ne '2') { throw "$($p.title) is made another way than this mod. Get the newest version of both." }
    return $p
}
function Test-Game([string]$Dir) {
    if (-not $Dir) { return $null }
    foreach ($d in $Dir, "$Dir\game") {
        $good = $true
        foreach ($n in $sizes.Keys) { $f = "$d\$n.rpf"; if (-not (Test-File $f) -or (New-Object IO.FileInfo $f).Length -ne $sizes[$n]) { $good = $false } }
        if ($good) { return $d.TrimEnd('\') }
    }
    return $null
}
function Test-Launcher([string]$Dir) {
    if (-not $Dir) { return $null }
    foreach ($d in $Dir, "$Dir\bin") { foreach ($e in $exes) { if (Test-File "$d\$e") { return $d.TrimEnd('\') } } }
    return $null
}
function Read-Folder([string]$Ask) { return (Read-Host $Ask).Trim().Trim('"').TrimEnd('\') }
function Confirm-Yes([string]$Ask) { if ($Yes) { return $true }; return (Read-Host "$Ask (Y/N)") -match '^\s*y' }
function Write-Note([string]$Text) { Write-Host $Text -ForegroundColor Yellow }

# The pack itself: every file as it was made.
function Test-Pack {
    foreach ($l in [IO.File]::ReadAllLines("$data\checksums.txt")) {
        if (-not $l) { continue }
        $sum, $n = $l.Split(' ', 2)
        if (-not (Test-File "$data\$n")) { throw "data\$n is missing. Unzip the whole folder again. (An antivirus may have taken opensix_lite.dll.)" }
        if ((Get-Sum "$data\$n") -ne $sum) { throw "data\$n is damaged. Unzip the whole folder again." }
    }
}
function Find-Folders([bool]$Must) {
    $old = @(if (Test-File $saved) { [IO.File]::ReadAllLines($saved) })
    $script:launcher = Test-Launcher $LauncherDir
    if ($LauncherDir -and -not $script:launcher) { throw "No larp.exe, vodka.exe or loserways.exe in $LauncherDir" }
    if (-not $script:launcher -and $old.Count -ge 2) { $script:launcher = Test-Launcher $old[1] }
    if (-not $script:launcher -and $Must) {
        Write-Host 'Which folder is your launcher in? It is the one with larp.exe, vodka.exe or loserways.exe.' -ForegroundColor Cyan
        $script:launcher = Test-Launcher (Read-Folder 'Paste the folder and press Enter')
        if (-not $script:launcher) { throw 'No larp.exe, vodka.exe or loserways.exe in that folder.' }
    }
    $script:gameDir = Test-Game $Game
    if ($Game -and -not $script:gameDir) { throw "$Game has no GTA VI files of the version this mod is made for (1.0.2.1)." }
    if (-not $script:gameDir) {
        $try = New-Object 'Collections.Generic.List[string]'
        if ($old.Count) { $try.Add($old[0]) }
        if ($script:launcher) {
            foreach ($d in $script:launcher, (Split-Path -Parent $script:launcher)) {
                if ($d -and (Test-File "$d\game-dir.txt")) { foreach ($l in [IO.File]::ReadAllLines("$d\game-dir.txt")) { $try.Add($l.Trim().Trim('"')) } }
                if ($d -and (Test-File "$d\launcher-config.json")) { try { $j = [IO.File]::ReadAllText("$d\launcher-config.json") | ConvertFrom-Json; if ($j.paths.gameDir) { $try.Add($j.paths.gameDir) } } catch { } }
            }
        }
        foreach ($d in [IO.DriveInfo]::GetDrives()) {
            if ($d.IsReady -and $d.DriveType -eq 'Fixed') { foreach ($s in 'GTA6', 'GTA VI', 'Grand Theft Auto VI', 'Games\GTA6', 'Games\GTA VI', 'Games\Grand Theft Auto VI') { $try.Add([IO.Path]::Combine($d.RootDirectory.FullName, $s)) } }
        }
        foreach ($t in $try) { $g = $null; try { $g = Test-Game $t } catch { }; if ($g) { $script:gameDir = $g; break } }
    }
    if (-not $script:gameDir -and $Must) {
        Write-Host 'Which folder is the game in? It is the one with levels.rpf.' -ForegroundColor Cyan
        $script:gameDir = Test-Game (Read-Folder 'Paste the folder and press Enter')
        if (-not $script:gameDir) { throw 'No GTA VI files of the version this mod is made for (1.0.2.1) in that folder.' }
    }
    if ($script:gameDir) {
        $script:mods = "$script:gameDir\mods"; $script:shelf = "$script:mods\friend-mods"; $script:out = "$script:shelf\.new"; $script:made = "$script:shelf\made.txt"
        $script:live = "$script:gameDir\data\ttdb\vehicles\ttdb_vehicles_loose_1_1.ttpf"; $script:kept = "$script:shelf\stickers-original.ttpf"; $script:ours = "$script:shelf\stickers.txt"
    }
}

# <game>\mods\friend-mods: a folder for each mod, 'before' with another car pack that was put aside, made.txt with the list's checksum.
function Get-Parts { if ([IO.Directory]::Exists($script:shelf)) { @(Get-ChildItem -LiteralPath $script:shelf -Directory | Where-Object { Test-File "$($_.FullName)\ready.txt" } | Sort-Object Name | ForEach-Object { Read-Pack $_.FullName }) } }
# '' nothing of ours, 'good', 'unfinished' (stopped half way: only making it again is needed), 'other' (another pack was put in over ours)
function Get-State {
    if (-not (Test-File $script:made)) { return '' }
    $m = [IO.File]::ReadAllText($script:made).Trim(); $list = "$script:mods\opensix-lite.txt"
    if ($m -eq 'not finished' -or -not (Test-File $list)) { return 'unfinished' }
    if ($m -eq (Get-Sum $list)) { return 'good' } else { return 'other' }
}
function Get-Date8([string]$Name) { return [IO.File]::GetLastWriteTimeUtc("$script:gameDir\$Name.rpf").ToFileTimeUtc() }
function Test-Dates {
    foreach ($n in $sizes.Keys) { $m = "$script:mods\$n.o6meta"; if (-not (Test-File $m) -or [BitConverter]::ToInt64([IO.File]::ReadAllBytes($m), 16) -ne (Get-Date8 $n)) { return $false } }
    return $true
}

# Which lines count for exactly these mods. A line's tag: '*' always, '@a,b,c:a+c' if of the mods a, b and c exactly a and c are there.
# Two lines for one entry must never stand in the list, so of several that fit, the one that knows the most mods counts.
function Select-Lines($Parts) {
    $here = @($Parts | ForEach-Object { $_.id }); $all = New-Object 'Collections.Generic.List[object]'; $byKey = @{}
    foreach ($p in $Parts) {
        foreach ($l in [IO.File]::ReadAllLines("$($p.dir)\lines.txt")) {
            if (-not $l) { continue }
            $n, $tag, $line = $l.Split("`t", 3); $w = $line.Split(' ')
            $x = [pscustomobject]@{ Part = $p; File = $n; Key = "$($w[1]) $($w[2])"; Line = $line; Always = $tag -eq '*'; Knows = @(); Fits = $true }
            if (-not $x.Always) {
                if ($tag -notmatch '^@([a-z0-9,]+):([a-z0-9+]+)$') { throw "$($p.title): lines.txt is damaged." }
                $x.Knows = @($Matches[1].Split(',')); $want = @($Matches[2].Split('+') | Sort-Object) -join '+'
                $x.Fits = (@($here | Where-Object { $x.Knows -contains $_ } | Sort-Object) -join '+') -eq $want
            }
            $all.Add($x); if (-not $byKey.ContainsKey($x.Key)) { $byKey[$x.Key] = New-Object 'Collections.Generic.List[object]' }; $byKey[$x.Key].Add($x)
        }
    }
    $take = New-Object 'Collections.Generic.HashSet[object]'
    foreach ($k in $byKey.Keys) {
        $of = $byKey[$k]; $from = @($of | ForEach-Object { $_.Part.id } | Select-Object -Unique)
        if ($of.Count -eq 1 -and $of[0].Always) { [void]$take.Add($of[0]); continue }
        $who = ($of | ForEach-Object { $_.Part.title } | Select-Object -Unique) -join ' and '
        if (@($of | Where-Object { $_.Always }).Count) { throw "$who change the same vehicle, so only one of them can be in. Take the other one out first." }
        $best = $of | Where-Object { $_.Fits } | Sort-Object { - $_.Knows.Count } | Select-Object -First 1
        if (-not $best -or @($from | Where-Object { $best.Knows -notcontains $_ }).Count) { throw "$who don't know each other yet. Get the newest version of each." }
        [void]$take.Add($best)
    }
    return @($all | Where-Object { $take.Contains($_) })
}
# A line's record says where its data is, as if its own mod were the only one. Another mod's data in front moves it on.
function Move-Line([string]$Line, [long]$By) {
    $w = $Line.Split(' '); $b = ConvertTo-Bytes $w[4]
    if ($b.Length -eq 20) { [Array]::Copy([BitConverter]::GetBytes([uint32]([BitConverter]::ToUInt32($b, 12) + $By / 16)), 0, $b, 12, 4) }
    elseif ($b.Length -eq 24) { [Array]::Copy([BitConverter]::GetBytes([uint64]([BitConverter]::ToUInt64($b, 0) + [uint64]($By / 16))), 0, $b, 0, 8) }
    else { throw 'lines.txt is damaged.' }
    $w[4] = [BitConverter]::ToString($b).Replace('-', ''); return $w -join ' '
}
# The loader's files for these mods, into the folder .new.
function New-List($Parts) {
    $at = @{ levels = 0L; packs = 0L }; $text = New-Object 'Collections.Generic.List[string]'; $text.Add('# ' + (($Parts | ForEach-Object { $_.id }) -join '+')); $take = Select-Lines $Parts
    foreach ($p in $Parts) {
        foreach ($x in $take) { if ($x.Part.id -eq $p.id) { $text.Add((Move-Line $x.Line $at[$x.File])) } }
        foreach ($n in $sizes.Keys) {
            $to = [IO.File]::Open("$script:out\$n.o6tail", 'Append', 'Write')
            try { $in = [IO.File]::OpenRead("$($p.dir)\$n.bin"); try { $in.CopyTo($to) } finally { $in.Dispose() }; $at[$n] = $to.Length } finally { $to.Dispose() }
        }
    }
    [IO.File]::WriteAllText("$script:out\opensix-lite.txt", (($text -join "`r`n") + "`r`n")); $list = ConvertTo-Bytes (Get-Sum "$script:out\opensix-lite.txt")
    foreach ($n in $sizes.Keys) {
        # The mods' data, then the end of the game's own archive, which has to stay the end.
        $to = [IO.File]::Open("$script:out\$n.o6tail", 'Append', 'Write')
        try {
            $in = [IO.File]::Open("$script:gameDir\$n.rpf", 'Open', 'Read', 'ReadWrite')
            try { [void]$in.Seek(-$trailers[$n], 'End'); $in.CopyTo($to) } finally { $in.Dispose() }
            if ($to.Length -gt 4294967295L) { throw 'All these mods together are too big for the loader (4 GB). Take one out first.' }
        } finally { $to.Dispose() }
        # The loader wants the archive's own date and the checksums of what is there.
        $b = [IO.File]::ReadAllBytes("$($Parts[0].dir)\$n.o6meta")
        [Array]::Copy([BitConverter]::GetBytes([long](Get-Date8 $n)), 0, $b, 16, 8)
        [Array]::Copy([BitConverter]::GetBytes([long](New-Object IO.FileInfo "$script:out\$n.o6tail").Length), 0, $b, 32, 8)
        [Array]::Copy((ConvertTo-Bytes (Get-Sum "$script:out\$n.o6tail")), 0, $b, 40, 32)
        [Array]::Copy($list, 0, $b, 72, 32)
        [IO.File]::WriteAllBytes("$script:out\$n.o6meta", $b)
    }
}

# Painted designs. The launcher reads the game's sticker file as it is, so they go into that file: always into a fresh copy of the
# game's own, which is kept whole in friend-mods. One mod's designs go in, and those hold the designs of every mod named in its 'stickers'.
function Read-Runs([string]$Path) {
    $r = New-Object IO.BinaryReader ([IO.File]::OpenRead($Path))
    try {
        [void]$r.ReadBytes(72); if ($r.ReadInt64() -ne $stickerSize) { throw 'The designs are damaged.' }
        $n = $r.ReadInt64(); for ($i = 0; $i -lt $n; $i++) { $at = $r.ReadInt64(); $len = $r.ReadInt64(); [pscustomobject]@{ At = $at; Down = $(if ($len -lt 0) { -$len } else { 0L }); Bytes = $(if ($len -gt 0) { $r.ReadBytes([int]$len) } else { New-Object byte[] 0 }) } }
    } finally { $r.Dispose() }
}
# A run with Down comes first: everything from there on goes down by that much, and the other runs are against that.
function Write-Runs([string]$Path, $Runs) {
    $s = [IO.File]::Open($Path, 'Open', 'ReadWrite')
    try {
        foreach ($x in $Runs) {
            if (-not $x.Down) { $s.Position = $x.At; $s.Write($x.Bytes, 0, $x.Bytes.Length); continue }
            $b = New-Object byte[] 8MB; $left = $s.Length - $x.At
            while ($left -gt 0) {
                $n = [int][Math]::Min($left, $b.Length); $s.Position = $x.At + $left - $n; $got = 0
                while ($got -lt $n) { $k = $s.Read($b, $got, $n - $got); if ($k -lt 1) { throw 'The sticker file ended early.' }; $got += $k }
                $s.Position = $x.At + $left - $n + $x.Down; $s.Write($b, 0, $n); $left -= $n
            }
        }
        $s.Flush($true)
    } finally { $s.Dispose() }
}
function Copy-Plain([string]$From, [string]$To) { [IO.File]::Copy($From, $To, $true); [IO.File]::SetAttributes($To, 'Normal') }
# 'game' the game's own, 'ours' one this installer made, 'gone', 'other' changed by something else
function Get-LiveState {
    if (-not (Test-File $script:live)) { return 'gone' }
    $s = Get-Sum $script:live; if ($s -eq $stickerSum) { return 'game' }
    # (stickers.txt: a line for each file made, its checksum and that of the designs in it)
    if (Test-File $script:ours) { foreach ($l in [IO.File]::ReadAllLines($script:ours)) { if ($l.StartsWith($s)) { $script:holds = $l.Substring($s.Length).Trim(); return 'ours' } } }
    return 'other'
}
# The sticker file for these mods, as .new\stickers.ttpf. Says what is to happen: 'none', 'put' (that one goes in), 'back' (the game's own does), 'leave'.
function New-Stickers($Parts) {
    $with = @($Parts | Where-Object { $_.stickers }); $have = Test-File $script:kept
    if (-not $with -and -not $have) { return 'none' }
    $is = Get-LiveState
    if (-not $with) { if ($is -eq 'other') { return 'leave' } else { return 'back' } }
    $best = $with | Where-Object { $k = $_.stickers.Split(','); -not @($with | Where-Object { $k -notcontains $_.id }).Count } | Sort-Object { - $_.stickers.Split(',').Count } | Select-Object -First 1
    if (-not $best) { throw "$(($with | ForEach-Object { $_.title }) -join ' and ') don't know each other's designs yet. Get the newest version of each." }
    if ($is -eq 'other') {
        # A mod without designs has no quarrel with that. One with them would destroy the other mod's work.
        if ($Mode -eq 'Install' -and $pack.stickers) { throw 'Another mod changed the game''s vehicle stickers (ttdb_vehicles_loose_1_1.ttpf). Take it out first, or repair the game''s files.' }
        return 'leave'
    }
    $script:from = Get-Sum "$($best.dir)\stickers.bin"
    if ($is -eq 'ours' -and $script:holds -eq $script:from -and $have) { return 'none' }
    if ($is -eq 'gone' -and -not $have) { throw "$script:live is missing. The game is not complete." }
    if ($have -and (Get-Sum $script:kept) -ne $stickerSum) { if ($is -ne 'game') { throw "$script:kept is damaged. Repair the game's files, then run this again." }; $have = $false }
    Write-Host 'Making the painted designs. This takes a minute.'
    if (-not $have) { Copy-Plain $script:live "$script:kept.tmp"; Move-Over "$script:kept.tmp" $script:kept }
    Copy-Plain $script:kept "$script:out\stickers.ttpf"; Write-Runs "$script:out\stickers.ttpf" @(Read-Runs "$($best.dir)\stickers.bin")
    return 'put'
}
function Set-Stickers([string]$Do) {
    if ($Do -eq 'put') {
        # Its checksum first: stopped right after, it is still known as ours.
        [IO.File]::AppendAllText($script:ours, (Get-Sum "$script:out\stickers.ttpf") + " $script:from`r`n"); $when = [IO.File]::GetLastWriteTimeUtc($script:kept)
        Move-Over "$script:out\stickers.ttpf" $script:live; [IO.File]::SetLastWriteTimeUtc($script:live, $when)
    } elseif ($Do -eq 'back') {
        if ((Get-LiveState) -eq 'game') { Remove-File $script:kept } elseif ((Get-Sum $script:kept) -ne $stickerSum) { throw "$script:kept is damaged. Repair the game's files, then run this again." } else { Move-Over $script:kept $script:live }
        Remove-File $script:ours
    } elseif ($Do -eq 'leave') { Write-Note "Another mod changed the game's vehicle stickers since, so they stay as they are now. (Repairing the game's files brings its own back.)" }
}

# The loader, in the launcher's mods folder. One that was there stays, or is put aside if it is another build. It goes with the last mod, from every launcher it was put in.
function Add-Loader {
    $dir = "$script:launcher\mods"; $to = "$dir\opensix_lite.dll"; $sum = Get-Sum "$data\opensix_lite.dll"
    foreach ($p in $to, "$script:launcher\xinput1_4.dll") { if ((Test-File $p) -and (Get-Sum $p) -eq $sum) { $sum = '' } }
    if ($sum) {
        [void][IO.Directory]::CreateDirectory($dir)
        if (Test-File $to) { Move-Over $to "$to.before" }
        [IO.File]::Copy("$data\opensix_lite.dll", $to); [IO.File]::WriteAllText("$dir\friend-mods-loader.txt", "opensix_lite.dll here was put in by a car mod`r`n")
    }
    $f = "$script:shelf\launchers.txt"; if (-not (Test-File $f) -or @([IO.File]::ReadAllLines($f)) -notcontains $script:launcher) { [IO.File]::AppendAllText($f, "$script:launcher`r`n") }
}
function Remove-Loader {
    $f = "$script:shelf\launchers.txt"
    foreach ($l in @($script:launcher) + @(if (Test-File $f) { [IO.File]::ReadAllLines($f) }) | Where-Object { $_ } | Select-Object -Unique) {
        $to = "$l\mods\opensix_lite.dll"; $mark = "$l\mods\friend-mods-loader.txt"
        if (-not (Test-File $mark)) { continue }
        Remove-File $to; if (Test-File "$to.before") { [IO.File]::Move("$to.before", $to) }; Remove-File $mark
        if (-not [IO.Directory]::GetFileSystemEntries("$l\mods")) { [IO.Directory]::Delete("$l\mods") }
    }
}

# An older version of another of these mods stays in: its vehicle's data is the same, only the lists around it are made anew (data\older).
# Says which ones it could keep. One that is there in the new way already stays as it is.
function Add-Older([string]$Was, $Ids) {
    foreach ($n in $Ids) {
        $o = "$data\older\$n"; $from = "$Was\$n"; $to = "$script:shelf\$n"; $new = "$script:out\$n"
        if (Test-File "$to\ready.txt") { $n; continue }
        if (-not (Test-File "$o\pack.txt") -or -not (Test-File "$from\levels.bin") -or -not (Test-File "$from\packs.bin")) { continue }
        $p = Read-Pack $o; if ((Get-Sum "$from\levels.bin") -ne $p.levels -or (Get-Sum "$from\packs.bin") -ne $p.packs) { continue }
        Remove-Folder $new; Remove-Folder $to; [void][IO.Directory]::CreateDirectory($new)
        foreach ($f in [IO.Directory]::GetFiles($o)) { [IO.File]::Copy($f, "$new\$([IO.Path]::GetFileName($f))") }
        foreach ($f in $sizes.Keys) { [IO.File]::Copy("$data\$f.o6meta", "$new\$f.o6meta"); [IO.File]::Copy("$from\$f.bin", "$new\$f.bin") }
        [IO.File]::WriteAllText("$new\ready.txt", 'older'); [IO.Directory]::Move($new, $to); $script:kept2 = $true; $n
    }
}
# Mods from before December 30, 2026 kept their files another way. This one is replaced, the others are taken over as they are.
function Remove-Old {
    $was = "$script:mods\friend-cars"; $first = Test-File "$script:mods\crx-mod.txt"; $keptOld = "$script:mods\zx6r-stickers-original.ttpf"; $undo = "$script:mods\cbr-stickers-undo.bin"
    if ($script:launcher) {
        $d = "$script:launcher\mods"
        if (Test-File "$d\opensix_lite.dll.before-crx") { Move-Over "$d\opensix_lite.dll.before-crx" "$d\opensix_lite.dll.before" }
        foreach ($m in 'crx-loader.txt', 'friend-cars-loader.txt') { if (Test-File "$d\$m") { Move-Over "$d\$m" "$d\friend-mods-loader.txt" } }
    }
    if (-not $first -and -not [IO.Directory]::Exists($was) -and -not (Test-File $keptOld) -and -not (Test-File $undo)) { return }
    Write-Host 'An older version of these mods is here. Bringing it up to date.'
    # The sticker file first: it can say no.
    if (Test-File $keptOld) {
        if ((Get-Sum $keptOld) -ne $stickerSum) { throw "$keptOld is damaged. Repair the game's files, delete that file, then run this again." }
        $script:started = $true; Move-Over $keptOld $script:live; Remove-File $undo
    } elseif (Test-File $undo) {
        if ((Test-File $script:live) -and (Get-Sum $script:live) -ne $stickerSum) {
            $t = "$script:mods\stickers.tmp"; Copy-Plain $script:live $t; Write-Runs $t @(Read-Runs $undo); $s = [IO.File]::Open($t, 'Open', 'ReadWrite'); try { $s.SetLength($stickerSize) } finally { $s.Dispose() }
            if ((Get-Sum $t) -ne $stickerSum) { Remove-File $t; throw 'Another mod changed the game''s vehicle stickers (ttdb_vehicles_loose_1_1.ttpf). Take it out first, or repair the game''s files.' }
            $when = [IO.File]::GetLastWriteTimeUtc($script:live); $script:started = $true; Move-Over $t $script:live; [IO.File]::SetLastWriteTimeUtc($script:live, $when)
        }
        Remove-File $undo
    }
    $script:started = $true; $title = @{ cbr = 'Honda CBR600RR'; crx = 'Honda CR-X SiR'; zx6r = 'Kawasaki Ninja ZX-6R' }; $out = @(if ($first) { 'crx' })
    if ([IO.Directory]::Exists($was)) { $out += @(Get-ChildItem -LiteralPath $was -Directory | Where-Object { $_.Name -ne 'before' } | ForEach-Object { $_.Name }) }
    $stay = @(Add-Older $was @($out | Where-Object { $_ -ne $pack.id }))
    # Another car pack that the older ones had put aside: aside still, if some of them stay.
    if ($stay -and -not (Test-File $script:made)) {
        $b = "$script:shelf\before"; if ([IO.Directory]::Exists("$was\before") -and -not [IO.Directory]::Exists($b)) { [IO.Directory]::Move("$was\before", $b) }
        [IO.File]::WriteAllText($script:made, 'not finished')
    }
    if ($first -or (Test-File "$was\made.txt")) { foreach ($n in $names) { Remove-File "$script:mods\$n" } }
    foreach ($b in "$was\before", "$script:mods\before-crx") { if ([IO.Directory]::Exists($b)) { foreach ($f in [IO.Directory]::GetFiles($b)) { Move-Over $f "$script:mods\$([IO.Path]::GetFileName($f))" }; Remove-Folder $b } }
    Remove-Folder $was; Remove-File "$script:mods\crx-mod.txt"
    $script:hadOld = $out -contains $pack.id
    $say = { param($l) (@($l | ForEach-Object { if ($title[$_]) { $title[$_] } else { $_ } }) -join ' and ') }; $lost = @($out | Where-Object { $_ -ne $pack.id -and $stay -notcontains $_ })
    if ($stay) { Write-Host "Kept: $(& $say $stay)" -ForegroundColor Green }
    if ($lost) { Write-Note "IMPORTANT: the $(& $say $lost) here was a copy that can't be kept, so it is out now. Run its newest 1-Install.cmd to have it back." }
    $script:started = [bool]$stay
}

# Everything the mods share, for exactly these mods. Until 'started' nothing that counts is touched.
function Update-Mods($Parts, [string]$Fresh, [string]$Gone) {
    $state = Get-State; $before = "$script:shelf\before"; $there = @($names | Where-Object { Test-File "$script:mods\$_" }); $aside = $false
    if ($Parts) {
        if ($state -eq 'other') { throw 'Another car pack was put in over these mods. Take that one out first.' }
        if ($state -eq '' -and $there) {
            Write-Note 'Another car pack for the same loader is installed. Only one can be on at a time.'
            if (-not (Confirm-Yes 'Put it aside while these mods are in? Taking the last of them out brings it back.')) { throw 'You said no.' }
            $aside = $true
        }
        $need = 100MB; foreach ($p in $Parts) { foreach ($n in $sizes.Keys) { $need += (New-Object IO.FileInfo "$($p.dir)\$n.bin").Length } }
        if (@($Parts | Where-Object { $_.stickers })) { $need += $(if (Test-File $script:kept) { 1GB } else { 2GB }) }
        if ((New-Object IO.DriveInfo ([IO.Path]::GetPathRoot($script:gameDir))).AvailableFreeSpace -lt $need) { throw "The game's drive needs $([Math]::Ceiling($need / 100MB) / 10) GB free." }
        New-List $Parts
    }
    $do = New-Stickers $Parts
    $script:started = $true
    if ($state -ne 'other') { [IO.File]::WriteAllText($script:made, 'not finished') }
    if ($aside) { [void][IO.Directory]::CreateDirectory($before); foreach ($n in $there) { Move-Over "$script:mods\$n" "$before\$n" } }
    if ($Fresh) { Remove-Folder "$script:shelf\$($pack.id)"; [IO.Directory]::Move($Fresh, "$script:shelf\$($pack.id)") }
    if ($Gone) { Remove-Folder $Gone }
    Set-Stickers $do
    if ($Parts) {
        foreach ($n in $names) { Move-Over "$script:out\$n" "$script:mods\$n" }
        if ($Fresh -or $script:kept2) { Add-Loader }
        [IO.File]::WriteAllText($script:made, (Get-Sum "$script:mods\opensix-lite.txt"))
    } else {
        Remove-Loader
        if ($state -eq 'other') { Write-Note 'Another car pack was put in over these mods. It stays.' }
        else { foreach ($n in $names) { Remove-File "$script:mods\$n" }; if ([IO.Directory]::Exists($before)) { foreach ($f in [IO.Directory]::GetFiles($before)) { Move-Over $f "$script:mods\$([IO.Path]::GetFileName($f))" } } }
        if (Test-File $script:kept) { Move-Over $script:kept "$script:mods\stickers-original.ttpf" }
        Remove-Folder $script:shelf
        if ([IO.Directory]::Exists($script:mods) -and -not [IO.Directory]::GetFileSystemEntries($script:mods)) { [IO.Directory]::Delete($script:mods) }
    }
}

$one = New-Object Threading.Mutex($false, 'friend-mods-installer'); $mineNow = $false
try {
    $pack = Read-Pack $data
    Write-Host ''; Write-Host "  $($pack.title) for GTA VI, in place of the $($pack.donor)" -ForegroundColor White; Write-Host ''
    try { $mineNow = $one.WaitOne(0) } catch [Threading.AbandonedMutexException] { $mineNow = $true }
    if (-not $mineNow) { throw 'Another of these installers is still running. Let it finish first.' }
    if ($Mode -ne 'Uninstall') { Test-Pack }
    if ($Mode -ne 'Check' -and (Get-Process larp, vodka, loserways, squeegta, game_scarlett_master -ErrorAction SilentlyContinue)) { throw 'Close the game and its launcher first.' }
    Find-Folders ($Mode -ne 'Check')
    Write-Host "Game:     $(if ($script:gameDir) { $script:gameDir } else { 'not found' })"
    Write-Host "Launcher: $(if ($script:launcher) { $script:launcher } else { 'not chosen yet' })"
    if ($Mode -ne 'Check') { try { [IO.File]::WriteAllLines($saved, [string[]]($script:gameDir, $script:launcher)) } catch { } }
    if ($Mode -eq 'Check') {
        $all = @(if ($script:gameDir) { Get-Parts }); $mine = $all | Where-Object { $_.id -eq $pack.id }
        if ($all) { Write-Host "In now:   $(($all | ForEach-Object { $_.title }) -join ', ')" }
        if ($script:gameDir -and [IO.Directory]::Exists("$script:mods\friend-cars")) { Write-Note 'An older version of these mods is installed. Run 1-Install.cmd: it puts this one in and keeps the others.' }
        elseif (-not $mine) { Write-Host 'Not installed. This folder is complete and ready.' -ForegroundColor Green }
        elseif ((Get-State) -eq 'other') { Write-Note 'Installed, but another car pack was put in over it. Take that one out, then run 1-Install.cmd again.' }
        elseif ((Get-State) -ne 'good') { Write-Note 'The last install or uninstall did not finish. Run 1-Install.cmd again.' }
        elseif ([IO.File]::ReadAllText("$($mine.dir)\ready.txt") -ne (Get-Sum "$data\checksums.txt")) { Write-Note 'Another version of this mod is installed. Run 1-Install.cmd to put this one in.' }
        elseif (-not (Test-Dates)) { Write-Note 'Installed, but the game''s files have a new date since. Run 1-Install.cmd again.' }
        elseif ($script:launcher -and -not (Test-File "$script:launcher\mods\opensix_lite.dll") -and -not (Test-File "$script:launcher\xinput1_4.dll")) { Write-Note 'The mod is there, but its loader is gone from the launcher (an antivirus?). Run 1-Install.cmd again.' }
        elseif ($pack.stickers -and (Get-LiveState) -ne 'ours') { Write-Note 'Installed, but the painted designs are gone (the game was repaired?). Run 1-Install.cmd again.' }
        else { Write-Host 'Installed.' -ForegroundColor Green }
        exit 0
    }
    # The other kind of these mods (packages\<name> beside the launcher) brings its own version of the same lists: with both, one vehicle is lost.
    if ($Mode -eq 'Install' -and $pack.streams) {
        $s = @($pack.streams.Split(',') | Where-Object { Test-File "$script:launcher\packages\$_\vise.mod.json" })
        if ($s) { throw "The ZFT version of one of these mods is in $script:launcher\packages ($($s -join ', ')). The two kinds can't be on together. Use the ZFT zip of this mod too, or delete that folder and use 1-Install.cmd for all of them." }
    }
    if ([IO.Directory]::Exists($script:shelf)) { Remove-Folder $script:out }
    Remove-Old
    $rest = @(Get-Parts | Where-Object { $_.id -ne $pack.id }); $dir = "$script:shelf\$($pack.id)"
    if ($Mode -eq 'Install') {
        foreach ($n in 'opensix-redirects.txt', 'levels.rpf', 'packs.rpf', 'levels.pack') { if (Test-File "$script:mods\$n") { throw "Another mod is in $script:mods ($n). It and this one cannot be there together." } }
        $new = "$script:out\$($pack.id)"; [void][IO.Directory]::CreateDirectory($new)
        foreach ($n in $part + @(if ($pack.stickers) { 'stickers.bin' })) { [IO.File]::Copy("$data\$n", "$new\$n") }
        [IO.File]::WriteAllText("$new\ready.txt", (Get-Sum "$data\checksums.txt"))
        Update-Mods @($rest + @(Read-Pack $new) | Sort-Object { $_.id }) $new ''
        Write-Host "Installed. Every $($pack.donor) in the game is now the $($pack.title) (spawn name: $($pack.spawn))." -ForegroundColor Green
    } elseif ([IO.Directory]::Exists($dir) -or (Test-File $script:made)) {
        $was = $script:hadOld -or [IO.Directory]::Exists($dir); [void][IO.Directory]::CreateDirectory($script:out)
        Update-Mods $rest '' $dir
        Write-Host $(if ($was) { "Removed. The $($pack.donor) is back." } else { 'It is not installed. Nothing to remove.' }) -ForegroundColor Green
    } elseif ($script:hadOld) { Remove-Loader; Write-Host "Removed. The $($pack.donor) is back." -ForegroundColor Green
    } else { Remove-Loader; Write-Host 'It is not installed. Nothing to remove.' -ForegroundColor Green }
    if ($rest) { Write-Host "Still in: $(($rest | ForEach-Object { $_.title }) -join ', ')" }
    exit 0
} catch {
    Write-Host "Stopped: $($_.Exception.Message)$(if (-not $script:started) { ' Nothing was changed.' } else { ' It stopped half way: run it again.' })" -ForegroundColor Red
    exit 1
} finally {
    try {
        if ($mineNow -and $script:shelf -and [IO.Directory]::Exists($script:shelf)) {
            Remove-Folder $script:out
            if (-not $script:started -and -not @(Get-ChildItem -LiteralPath $script:shelf -Directory) -and -not (Test-File $script:made)) { Remove-Folder $script:shelf; if (-not [IO.Directory]::GetFileSystemEntries($script:mods)) { [IO.Directory]::Delete($script:mods) } }
        }
    } catch { }
    if ($mineNow) { $one.ReleaseMutex() }
}
