# The story launcher's Mods tab without the game or its window (Windows; needs GitHub): installs Wheelies for real and
# Real cars with small stand-ins for its big files, makes the session's folder, switches the mods off, uninstalls.
#   powershell -NoProfile -ExecutionPolicy Bypass -File scripts\tests\Test-StoryMods.ps1
$ErrorActionPreference = 'Stop'
$here = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$t = Join-Path ([IO.Path]::GetTempPath()) "sq-mods-$PID"
$failed = 0
function Check($what, $ok) { if ($ok) { "ok    $what" } else { $script:failed++; "WRONG $what" } }
try {
    $home_ = "$t\launcher"; $game = "$t\game"; $src = "$t\src"; $rel = "$t\release"
    foreach ($d in $home_, $game, $src, "$rel\D3D12", "$t\pack\mods", "$t\pack\vodka", "$t\data\7952987A\saves") { [void][IO.Directory]::CreateDirectory($d) }
    foreach ($n in 'squeegta.exe', 'SDL3.dll', 'D3D12\D3D12Core.dll') { Set-Content "$rel\$n" $n }
    Set-Content "$t\data\7952987A\saves\one" 'save'
    [IO.File]::WriteAllText("$game\levels.rpf", 'levels archive half'); Set-Content "$game\packs.rpf" 'packs archive'
    $before = (Get-FileHash "$game\levels.rpf").Hash
    # The pack in small: the worker reads StoryMods.ps1 itself, so a copy of the scripts with the small sizes is used.
    [IO.File]::WriteAllText("$src\levels.o6tail.part1", 'first half,'); [IO.File]::WriteAllText("$src\levels.o6tail.part2", 'second half')
    $meta = New-Object byte[] 168; [Array]::Copy([Text.Encoding]::ASCII.GetBytes('O6LITE1'), $meta, 7)
    [IO.File]::WriteAllBytes("$t\pack\mods\levels.o6meta", $meta); [IO.File]::WriteAllBytes("$t\pack\mods\packs.o6meta", $meta)
    foreach ($n in 'packs.o6tail', 'e60.engine') { Set-Content "$t\pack\mods\$n" $n }
    # Two cars in archive AA with a shared line, one in BB with its own, packs' shared line, one addition.
    Set-Content "$t\pack\mods\opensix-lite.txt" '# list','redirect AA one','redirect AA two','redirect AA shared','redirect BB three','redirect BB shared','redirect A9B657435D1E6DE1 all','add CC new'
    Set-Content "$t\pack\vodka\xinput1_4.dll" 'loader'
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    [IO.Compression.ZipFile]::CreateFromDirectory("$t\pack", "$src\pack-extras.zip")
    $size = { param($f) (Get-Item -LiteralPath $f).Length }; $sha = { param($f) (Get-FileHash -LiteralPath $f).Hash }
    $x = "`r`n`$script:sqCars.Url = 'file:///$($src.Replace('\', '/'))'"
    0, 1 | ForEach-Object { $f = "$src\levels.o6tail.part$($_ + 1)"; $x += "`r`n`$script:sqCars.Parts[$_].Size = $(& $size $f); `$script:sqCars.Parts[$_].Sha = '$(& $sha $f)'" }
    $x += "`r`n`$script:sqCars.Extras.Size = $(& $size "$src\pack-extras.zip"); `$script:sqCars.Extras.Sha = '$(& $sha "$src\pack-extras.zip")'; `$script:sqCars.Loader = '$(& $sha "$t\pack\vodka\xinput1_4.dll")'"
    $x += "`r`n`$script:sqCars.Files['levels.o6tail'] = 22; `$script:sqCars.Trailer = 5; `$script:sqCars.PacksTrailer = 5"
    foreach ($n in 'packs.o6tail', 'opensix-lite.txt', 'e60.engine') { $x += "`r`n`$script:sqCars.Files['$n'] = $(& $size "$t\pack\mods\$n")" }
    $x += "`r`n`$script:sqCars.List = '$(& $sha "$t\pack\mods\opensix-lite.txt")'"
    foreach ($n in 'levels.rpf', 'packs.rpf') { $x += "`r`n`$script:sqCars.Game['$n'] = $(& $size "$game\$n")" }
    # (The engine here is not one: what it would make of a list that needs everything. crates/larp-logos tests the rest.)
    $x += @'

function Invoke-SqCarFiles([string]$Engine, [object[]]$Say) {
    $a = @{}; $Say = @($Say | ForEach-Object { $_ }); for ($i = 1; $i -lt $Say.Length - 1; $i += 2) { $a[[string]$Say[$i]] = $Say[$i + 1] }
    $own = $(if ($a['--own']) { $o = [IO.File]::ReadAllText($a['--own']); $o.Substring(0, $o.Length - 5) })
    [IO.File]::WriteAllText($a['--out'], [IO.File]::ReadAllText($a['--pack']) + $own + [IO.File]::ReadAllText($a['--logos']) + ' half')
    [IO.File]::Copy($a['--list'], $a['--lines'], $true); $script:sqFitted++
    "fitted $((Get-Item -LiteralPath $a['--out']).Length) $((Get-FileHash -LiteralPath $a['--out']).Hash) 1 0"
}
'@
    $repo = $here; $here = "$t\repo"
    [void][IO.Directory]::CreateDirectory("$here\scripts"); Copy-Item "$repo\trainer" "$here\trainer" -Recurse; Copy-Item "$repo\scripts\dashboard" "$here\scripts\dashboard" -Recurse; Copy-Item "$repo\scripts\mods" "$here\scripts\mods" -Recurse; Copy-Item "$repo\scripts\truekeys.ini", "$repo\scripts\own-car-names.luau", "$repo\scripts\ModsView.ps1", "$repo\scripts\ModUpdates.ps1", "$repo\scripts\VisfSession.ps1", "$repo\scripts\TrueKeysTab.ps1" "$here\scripts"
    [IO.File]::WriteAllText("$here\scripts\StoryMods.ps1", [IO.File]::ReadAllText("$repo\scripts\StoryMods.ps1") + $x)
    Set-Content "$here\scripts\story-cars.txt" '# table','Bikes|One|one|Real One|1','Bikes|Two|two|Real Two|2','Super|Schafter|schafter3|Real Three|4'
    . "$here\scripts\StoryMods.ps1"
    $say = { param($m) if ($m -ne $script:lastSaid) { $script:lastSaid = $m; Write-Host "      $m" } }
    $engine = "$rel\squeegta.exe"
    $s = @{ RealCars = '0'; CarPicks = ''; Wheelies = '0' }
    $list = { (Get-Content "$game\mods\opensix-lite.txt" | Where-Object { $_[0] -ne '#' } | ForEach-Object { $_ -replace '^\w+ ' }) -join '; ' }
    Check 'both off: the engine as built' ((Use-SqMods $s $home_ $engine "$game\game.exe" "$t\data" $say) -eq $engine -and -not (Test-Path "$home_\mods-session"))
    $s.RealCars = '1'
    Check 'on with nothing picked: the engine as built' ((Use-SqMods $s $home_ $engine "$game\game.exe" "$t\data" $say) -eq $engine)
    # A model of the player's own: in place of the tail's last 5 bytes, its line and its archive's table are the whole list
    # (nothing of the pack's own cars since batch 147).
    [void][IO.Directory]::CreateDirectory("$home_\own-cars"); [IO.File]::WriteAllText("$home_\own-cars\own.bin", 'MY BIKE half')
    Set-Content "$home_\own-cars\own-cars.txt" "one`tk1`tMine`tredirect AA 11 22 mine 02 aa", "one`tk2`tMine 2`tredirect AA 11 22 mine2 02 aa", "two`tk3`tOther`tredirect AA 12 22 other 02 aa", "*AA`tk1`t`tredirect AA shared 33 table 03 aa", "*AA`tk2`t`tredirect AA shared 33 table2 03 aa", "*AA`tk2+k3`t`tredirect AA shared 33 table23 03 aa"
    $s.CarPicks = 'one=own.k1'; $s.Wheelies = '1'
    $exe = Use-SqMods $s $home_ $engine "$game\game.exe" "$t\data" $say
    $bin = "$home_\mods-session\bin"
    Check 'the session''s own engine' ($exe -eq "$bin\squeegta.exe" -and (Test-Path $exe) -and (Test-Path "$bin\D3D12\D3D12Core.dll") -and (Test-Path "$bin\SDL3.dll"))
    Check 'the parts joined in order' ([IO.File]::ReadAllText("$game\mods\levels.o6tail") -eq 'first half,secondMY BIKE half')
    Check 'the archive''s date written' ([BitConverter]::ToInt64([IO.File]::ReadAllBytes("$game\mods\levels.o6meta"), 16) -eq (Get-Item "$game\levels.rpf").LastWriteTimeUtc.ToFileTimeUtc())
    Check 'the archive itself as it was' ((Get-FileHash "$game\levels.rpf").Hash -eq $before)
    Check 'the pack''s loader as a mod' ((Test-Path "$bin\mods\opensix_lite.dll") -and -not (Test-Path "$home_\mods-session\packages\RealCars"))
    $want = 'xinput1_4.dll', 'vise_core.dll', 'profiles\1.0.2.1.json', 'plugins\vise-luau.asi', 'scripts\lib\ui_kit.luau', 'scripts\TwelveOClock.luau', 'scripts\lib\TwelveCrew.luau'
    $miss = @($want | Where-Object { -not (Test-Path "$bin\$_") })
    Check "VISE and the script there $miss" (-not $miss)
    $twelve = "$bin\scripts\TwelveOClock.luau"; $made = "$home_\mods-session\packages\Wheelies"
    $vendor = @(Get-ChildItem $made -Recurse -Filter TwelveOClock.luau)[0].FullName; $was = & $sha $vendor
    Check 'Twelve O''Clock alone: the author''s script as it came' ((& $sha $twelve) -eq $was -and -not (Test-Path "$bin\scripts\lib\wheelie_stance.luau"))
    $s.StuntzMode = '1'; [void](Use-SqMods $s $home_ $engine "$game\game.exe" "$t\data" $say)
    Check 'StuntzMode on: on the session''s copy, the download untouched' ([IO.File]::ReadAllText($twelve).Contains('StuntzMode: ready') -and (Test-Path "$bin\scripts\lib\wheelie_stance.luau") -and (& $sha $vendor) -eq $was)
    $ahead = Get-Item "$bin\scripts\lib\ui_kit.luau"; $ahead.LastWriteTimeUtc = [DateTime]::UtcNow.AddHours(7)
    $s.RealStuntz = '1'; [void](Use-SqMods $s $home_ $engine "$game\game.exe" "$t\data" $say)
    Check 'no script dated in the future' (-not @(Get-ChildItem "$bin\scripts" -Recurse -Filter *.luau | Where-Object { $_.LastWriteTimeUtc -gt [DateTime]::UtcNow }).Count)
    $ours = "$bin\scripts\realstuntz.luau", "$bin\scripts\lib\realstuntz_balance.luau", "$bin\scripts\lib\realstuntz_easy.luau", "$bin\plugins\realstuntz_fov.asi"
    Check 'RealStuntz on: its scripts, Twelve O''Clock away' (-not @($ours | Where-Object { -not (Test-Path $_) }).Count -and -not (Test-Path $twelve))
    $addon = "$bin\scripts\lib\realstuntz_addon.luau"
    Check 'StuntzMode plugged into RealStuntz, its values filled in' ((Test-Path "$bin\scripts\lib\wheelie_stance.luau") -and (Test-Path $addon) -and -not [IO.File]::ReadAllText($addon).Contains('__SQ_'))
    $s.StuntzMode = '0'; [void](Use-SqMods $s $home_ $engine "$game\game.exe" "$t\data" $say)
    Check 'RealStuntz without StuntzMode: no poses' (-not (Test-Path $addon) -and -not (Test-Path "$bin\scripts\lib\wheelie_stance.luau") -and -not @($ours | Where-Object { -not (Test-Path $_) }).Count)
    $s.StuntzMode = '1'; [void](Use-SqMods $s $home_ $engine "$game\game.exe" "$t\data" $say)
    $s.RealStuntz = '0'; [void](Use-SqMods $s $home_ $engine "$game\game.exe" "$t\data" $say)
    Check 'RealStuntz off: its scripts gone, Twelve O''Clock back' (-not @(@($ours) + $addon | Where-Object { Test-Path $_ }).Count -and (Test-Path $twelve))
    $s.StuntzMode = '0'; [void](Use-SqMods $s $home_ $engine "$game\game.exe" "$t\data" $say)
    Check 'StuntzMode off again: the author''s script' ((& $sha $twelve) -eq $was -and -not (Test-Path "$bin\scripts\lib\wheelie_stance.luau"))
    Check 'VISE''s file overrides and menu left out' (-not (Test-Path "$bin\plugins\vise-vfs.asi") -and -not (Test-Path "$bin\plugins\vise-menu.asi"))
    Check 'nothing goes into the saves' ([IO.File]::ReadAllText("$bin\vise.ini") -match '(?s)enable_save_blob = false.*enable_luau_watch = true')
    Check 'the saves backed up' (@(Get-ChildItem "$home_\save-backups" -Recurse -File).Count -ge 1)
    Check "one car: only it and its archive's shared line ($(& $list))" ((& $list) -eq 'AA 11 22 mine 02 aa; AA shared 33 table 03 aa')
    $m = [IO.File]::ReadAllBytes("$game\mods\packs.o6meta"); $h = ([BitConverter]::ToString($m, 72, 32)).Replace('-', '')
    Check 'the list''s checksum with it' ($h -eq (& $sha "$game\mods\opensix-lite.txt"))
    Check 'no engine sound without its car' (-not (Test-Path "$game\mods\e60.engine"))
    Check 'still installed' (Test-SqCars $game "$home_\mods-session")
    $s.CarPicks = 'one=pack'; [void](Use-SqMods $s $home_ $engine "$game\game.exe" "$t\data" $say)
    Check 'a pick of the pack''s counts for nothing' (-not (Test-Path "$bin\mods\opensix_lite.dll"))
    $s.CarPicks = 'one=own.k1,schafter3=pack'; [void](Use-SqMods $s $home_ $engine "$game\game.exe" "$t\data" $say)
    Check "own model ($(& $list))" ((& $list) -eq 'AA 11 22 mine 02 aa; AA shared 33 table 03 aa')
    $m = [IO.File]::ReadAllBytes("$game\mods\levels.o6meta"); $h = ([BitConverter]::ToString($m, 40, 32)).Replace('-', '')
    Check 'own model''s data in the tail' ([IO.File]::ReadAllText("$game\mods\levels.o6tail") -eq 'first half,secondMY BIKE half' -and [BitConverter]::ToInt64($m, 32) -eq 29 -and $h -eq (& $sha "$game\mods\levels.o6tail"))
    Check 'still installed with it' (Test-SqCars $game "$home_\mods-session")
    $s.CarPicks = 'two=own.k3,one=own.k2'; [void](Use-SqMods $s $home_ $engine "$game\game.exe" "$t\data" $say)
    Check "two own models with their table ($(& $list))" ((& $list) -eq 'AA 11 22 mine2 02 aa; AA 12 22 other 02 aa; AA shared 33 table23 03 aa')
    # The real logos, as making them leaves them: on what is left on default, behind own.bin's 32 bytes (2 places of 16).
    $lg = "$home_\mods-session\logos"; [void][IO.Directory]::CreateDirectory("$lg\data\ttdb\vehicles")
    foreach ($n in 'ttdb_vehicles', 'ttdb_vehicles_loose_0_1', 'ttdb_vehicles_loose_1_1') { Set-Content "$lg\data\ttdb\vehicles\$n.ttpf" $n }
    [IO.File]::WriteAllText("$home_\own-cars\own.bin", ('MY BIKE ' * 4) + ' half'); [IO.File]::WriteAllText("$lg\models.bin", 'LOGOS')
    $rec = { param($at) ('0' * 24) + $at + '0A000000' }
    Set-Content "$lg\models.txt" "one_hi.zft`tredirect DD 1 9 $(& $rec 'FF000000') 02 aa", "onexl_hi.zft`tredirect DD 2 9 $(& $rec '00010000') 02 aa", "gone_mid.zft`tredirect AA shared 9 $(& $rec '00000000') 02 aa", "five.zft`tredirect DD 3 9 $(& $rec 'FFFFFF00') 02 aa"
    [IO.File]::WriteAllText("$lg\made.txt", $script:sqLogos.Sha); $s.RealLogos = '1'; $s.CarPicks = 'one=own.k1'
    [void](Use-SqMods $s $home_ $engine "$game\game.exe" "$t\data" $say)
    $two = "DD 2 9 $(& $rec '02010000') 02 aa"; $three = "DD 3 9 $(& $rec '01000001') 02 aa"
    Check "logos: not on the picked car or a line already there ($(& $list))" ((& $list) -eq "AA 11 22 mine 02 aa; AA shared 33 table 03 aa; $two; $three")
    $m = [IO.File]::ReadAllBytes("$game\mods\levels.o6meta"); $h = ([BitConverter]::ToString($m, 40, 32)).Replace('-', '')
    Check 'logos: in the tail behind the own models, the trailer last' ([IO.File]::ReadAllText("$game\mods\levels.o6tail") -eq "first half,second$('MY BIKE ' * 4)LOGOS half" -and $h -eq (& $sha "$game\mods\levels.o6tail"))
    $m = [IO.File]::ReadAllBytes("$game\mods\levels.o6meta")
    Check 'logos: the pack kept beside it, the list''s checksum and the size with it' ((Test-SqCars $game "$home_\mods-session") -and [IO.File]::ReadAllText("$game\mods\levels.pack") -eq 'first half,second' -and ([BitConverter]::ToString($m, 72, 32)).Replace('-', '') -eq (& $sha "$game\mods\opensix-lite.txt") -and [BitConverter]::ToInt64($m, 32) -eq (& $size "$game\mods\levels.o6tail"))
    [void](Use-SqMods $s $home_ $engine "$game\game.exe" "$t\data" $say)
    Check 'logos: not made again for the same cars' ($script:sqFitted -eq 1)
    $s.RealLogos = '0'; $s.CarPicks = 'one=own.k1'; [void](Use-SqMods $s $home_ $engine "$game\game.exe" "$t\data" $say)
    Check 'logos off, own model on: the tail as without them' ([IO.File]::ReadAllText("$game\mods\levels.o6tail") -eq "first half,second$('MY BIKE ' * 4) half" -and -not (Test-Path "$game\mods\levels.pack") -and (& $list) -eq 'AA 11 22 mine 02 aa; AA shared 33 table 03 aa')
    $s.RealLogos = '1'; $s.CarPicks = 'one=own.k1'; [void](Use-SqMods $s $home_ $engine "$game\game.exe" "$t\data" $say)
    $s.RealCars = '0'; [void](Use-SqMods $s $home_ $engine "$game\game.exe" "$t\data" $say)
    Check "logos with modded cars off: on every car, nothing of the pack ($(& $list))" ((& $list) -eq "DD 1 9 $(& $rec '01010000') 02 aa; $two; AA shared 9 $(& $rec '02000000') 02 aa; $three" -and (Test-Path "$bin\mods\opensix_lite.dll"))
    $s.RealLogos = '0'; [void](Use-SqMods $s $home_ $engine "$game\game.exe" "$t\data" $say)
    Check 'cars off, wheelies on' (-not (Test-Path "$bin\mods\opensix_lite.dll") -and (Test-Path "$bin\vise_core.dll"))
    $s.RealCars = '1'; $s.Wheelies = '0'; [void](Use-SqMods $s $home_ $engine "$game\game.exe" "$t\data" $say)
    Check 'cars on, wheelies off' ((Test-Path "$bin\mods\opensix_lite.dll") -and -not (Test-Path "$bin\vise_core.dll") -and -not (Test-Path "$bin\xinput1_4.dll"))
    [void][IO.Directory]::CreateDirectory("$bin\mods"); Set-Content "$bin\mods\vi_radio.dll" 'the radio before'
    $s.RealCars = '0'; $s.CustomRadio = '1'; $s.Dashboard = '1'; $exe = Use-SqMods $s $home_ $engine "$game\game.exe" "$t\data" $say
    $radio = "$bin\plugins\gta6-custom-radio"
    Check 'Custom radio: its plugin, folder and VISE; the older radio gone' ($exe -eq "$bin\squeegta.exe" -and (Test-Path "$bin\plugins\gta6-custom-radio.asi") -and (Test-Path "$radio\radio.ini") -and (Test-Path "$bin\vise_core.dll") -and -not (Test-Path "$bin\mods\vi_radio.dll") -and -not (Test-Path "$bin\scripts\TwelveOClock.luau"))
    Check 'Dashboard: its script and pictures' ((Test-Path "$bin\scripts\painel_carro.luau") -and @(Get-ChildItem "$bin\scripts\painel_carro" -File).Count -eq @(Get-ChildItem "$here\scripts\dashboard\painel_carro" -File).Count)
    [IO.File]::WriteAllText("$bin\vise.log", "loaded plugin 'gta6-custom-radio.asi'`n")
    $said = Get-SqModResult @{ Settings = $s; Engine = 'squeegeeta'; Started = (Get-Date).AddMinutes(-1) } $home_ $game
    Check "each judged by itself ($said)" ($said -match 'Custom radio worked\. Dashboard did not start\.')
    $s.CustomRadio = '0'; $s.Dashboard = '0'; $s.RealCars = '1'; [void](Use-SqMods $s $home_ $engine "$game\game.exe" "$t\data" $say)
    Check 'and off again, the radio''s folder kept' (-not (Test-Path "$bin\plugins\gta6-custom-radio.asi") -and -not (Test-Path "$bin\scripts\painel_carro.luau") -and (Test-Path "$radio\radio.ini"))
    # Emotes without its 0.6 GB: what the install leaves, in small.
    $em = "$home_\mods-session\emotes"; [void][IO.Directory]::CreateDirectory($em); [void][IO.Directory]::CreateDirectory("$bin\scripts\vi_emotes\poses")
    Set-Content "$em\vi_emotes.luau" 'emotes'; Set-Content "$em\vi-emotes-pose.asi" 'poses'; $script:sqEmotes.Asi = & $sha "$em\vi-emotes-pose.asi"; [IO.File]::WriteAllText("$em\installed.txt", $script:sqEmotes.Sha)
    $s.RealCars = '0'; $s.Emotes = '1'; [void](Use-SqMods $s $home_ $engine "$game\game.exe" "$t\data" $say)
    Check 'Emotes: its script, plugin and the smaller party' ((Test-Path "$bin\scripts\vi_emotes.luau") -and (Test-Path "$bin\plugins\vi-emotes-pose.asi") -and [IO.File]::ReadAllText("$bin\scripts\.data\vi_emotes.json") -match '"sync_max":40')
    $s.Emotes = '0'
    $s.RealCars = '0'; $s.Homestead = '1'; $s.TrueKeys = '1'; $exe = Use-SqMods $s $home_ $engine "$game\game.exe" "$t\data" $say
    $tk = "$home_\mods-session\truekeys"
    Check 'Homestead and its data' ((Test-Path "$bin\mods\homestead.dll") -and @(Get-ChildItem "$bin\mods\Homestead" -Recurse -File).Count -gt 3400 -and -not (Test-Path "$home_\mods-session\homestead\homestead.zip"))
    $ini = [IO.File]::ReadAllText("$tk\truekeys.ini")
    Check 'truekeys: its runtime, pictures and bindings' ((Test-SqTrueKeys "$home_\mods-session") -and $ini.StartsWith('# truekeys.ini:') -and $ini -match '(?m)^log = on' -and $ini -match '(?m)^\[mouse\]')
    Check 'truekeys: nothing in the game''s folder' (-not (Test-Path "$game\amd_fidelityfx_loader_xbox.dll") -and -not (Test-Path "$game\truekeys.ini") -and (Get-SqTrueKeysEnv $home_).LARP_TRUEKEYS -eq $tk)
    [IO.File]::WriteAllText("$bin\mods\Homestead\homestead.log", "homestead 0.4.0 (a) loaded into process 1`nHomestead stopped: x`nhomestead 0.4.0 (a) loaded into process 2`nsigns: 3")
    [IO.File]::WriteAllText("$tk\truekeys-status.txt", "# truekeys status`nversion 0.6.2`nloads 1`nproblems 0`n")
    $said = Get-SqModResult @{ Settings = $s; Engine = 'squeegeeta'; Started = (Get-Date).AddMinutes(-1) } $home_ $game
    Check "their results ($said)" ($said -match 'Homestead worked\. Truekeys worked\.')
    [IO.File]::WriteAllText("$tk\truekeys.ini", 'my keys')
    $s.Homestead = '0'; $s.RealCars = '1'; [void](Use-SqMods $s $home_ $engine "$game\game.exe" "$t\data" $say)
    Check 'Homestead off, truekeys on' (-not (Test-Path "$bin\mods\homestead.dll") -and [IO.File]::ReadAllText("$tk\truekeys.ini") -eq 'my keys')
    # Extended shops and Better GPS, downloaded for real.
    $s.RealCars = '0'; $s.TrueKeys = '0'; $s.ExtendedShops = '1'; $s.BetterGps = '1'; [void](Use-SqMods $s $home_ $engine "$game\game.exe" "$t\data" $say)
    $es = "$bin\plugins\ExtendedShops"
    $miss = @("$es.asi", "$es\logo.png", "$es\converter\esconvert.exe", "$es\converter\convert_models.txt", "$bin\scripts\ExtendedShops_pause_icon.luau", "$bin\scripts\ExtendedShops\pause_icon.png", "$bin\mods\x3GPS.dll", "$bin\ViceHook.dll" | Where-Object { -not (Test-Path $_) })
    Check "Extended shops and Better GPS there $miss" (-not $miss -and -not @(Get-ChildItem $home_ -Recurse -Filter 'ExtendedShops-Setup*'))
    Check 'the game''s folder told, save data on for it' ([IO.File]::ReadAllText("$es\ExtendedShops.ini") -eq "[Convert]`r`ngame_folder=$game\`r`n[ExtendedShops]`r`nshop_grid=0`r`n" -and [IO.File]::ReadAllText("$bin\vise.ini") -match 'enable_save_blob = true')
    [IO.File]::WriteAllText("$es\ExtendedShops.ini", "[ExtendedShops]`r`ncheck_updates=1`r`nupdate_check_minutes=30`r`n[Convert]`r`ngame_folder=X`r`n"); [void][IO.Directory]::CreateDirectory("$es\data"); Set-Content "$es\data\KeptStyles.txt" 'bought'
    [void](Use-SqMods $s $home_ $engine "$game\game.exe" "$t\data" $say)
    Check 'its update question off, the rest of its settings kept' ([IO.File]::ReadAllText("$es\ExtendedShops.ini") -eq "[ExtendedShops]`r`nshop_grid=0`r`ncheck_updates=0`r`nupdate_check_minutes=30`r`n[Convert]`r`ngame_folder=X`r`n")
    [IO.File]::WriteAllText("$es\ExtendedShops.ini", "[ExtendedShops]`r`nshop_grid=3`r`n"); [void](Use-SqMods $s $home_ $engine "$game\game.exe" "$t\data" $say)
    Check 'a chosen shop layout kept' ([IO.File]::ReadAllText("$es\ExtendedShops.ini") -eq "[ExtendedShops]`r`nshop_grid=3`r`n")
    [IO.File]::WriteAllText("$bin\vise.log", "loaded plugin 'ExtendedShops'`n"); [IO.File]::WriteAllText("$bin\mods\x3gps.log", "x3GPS 0.3.3: improving waypoint routes, with ViceHook's tick`n")
    $said = Get-SqModResult @{ Settings = $s; Engine = 'squeegeeta'; Started = (Get-Date).AddMinutes(-1) } $home_ $game
    Check "both judged ($said)" ($said -match 'Extended shops worked\. Better GPS worked\.')
    $s.BetterGps = '0'; $s.ExtendedShops = '0'; $s.Dashboard = '1'; [void](Use-SqMods $s $home_ $engine "$game\game.exe" "$t\data" $say); $s.Dashboard = '0'
    Check 'off again, save data too' (-not (Test-Path "$es.asi") -and -not (Test-Path "$bin\mods\x3GPS.dll") -and -not (Test-Path "$bin\ViceHook.dll") -and [IO.File]::ReadAllText("$bin\vise.ini") -match 'enable_save_blob = false')
    # Knee Down: from the player's own download, its settings kept, a missing or another version said.
    $stage = "$home_\mods-session"
    $said = try { Install-SqKnee $stage @{} "$t\nowhere"; '' } catch { $_.Exception.Message }
    Check "no Knee Down zip said ($said)" ($said -match 'downloaded by hand: get its zip from https://libertycity')
    [void][IO.Directory]::CreateDirectory("$t\dl\x\Knee Down v1.0\scripts"); Set-Content "$t\dl\x\Knee Down v1.0\scripts\bike_camera.luau" 'other'; Add-Type -AssemblyName System.IO.Compression.FileSystem
    [IO.Compression.ZipFile]::CreateFromDirectory("$t\dl\x", "$t\dl\realistic-bike-cam-knee-down-v9.zip")
    $said = try { Install-SqKnee $stage @{} "$t\dl"; '' } catch { $_.Exception.Message }
    Check "another version refused ($said)" ($said -match 'is not version 1\.0' -and -not (Test-SqKnee $stage))
    if (Get-ChildItem -Path (Join-Path (Get-SqDownloads) $script:sqKnee.Zip) -ErrorAction SilentlyContinue) {
        $s.KneeDown = '1'; [void](Use-SqMods $s $home_ $engine "$game\game.exe" "$t\data" $say); $f = "$bin\scripts\bike_camera.luau"
        $text = [IO.File]::ReadAllText($f)
        Check 'Knee Down there, its every-frame log lines stopped, the kept file as its author made it' ((Test-SqFile (Get-SqKneeFile $stage) $script:sqKnee.Sha) -and $text.Contains('last_veh = if vise') -and -not $text.Contains('then last_veh = nil end') -and (Test-Path "$bin\plugins\vise-luau.asi"))
        [IO.File]::AppendAllText($f, "`n-- mine"); [void](Use-SqMods $s $home_ $engine "$game\game.exe" "$t\data" $say)
        Check 'its changed settings kept' ([IO.File]::ReadAllText($f).EndsWith('-- mine'))
        $r = Read-SqKneeTune $stage
        Check "every setting the launcher offers is in the real script" (-not @($script:sqKneeTune.Keys | Where-Object { $null -eq $r[$_] }))
        Set-SqKneeTune $stage @{ REST_LOOK_DOWN = '6' }; [void](Use-SqMods $s $home_ $engine "$game\game.exe" "$t\data" $say)
        Check 'a setting from the launcher is there at the next Play' ([IO.File]::ReadAllText($f) -match 'local REST_LOOK_DOWN = 6' -and (Read-SqKneeTune $stage).REST_LOOK_DOWN -eq '6')
        [IO.File]::WriteAllText("$bin\vise.log", "bike_camera: loaded`n")
        $said = Get-SqModResult @{ Settings = $s; Engine = 'squeegeeta'; Started = (Get-Date).AddMinutes(-1) } $home_ $game
        Check "judged ($said)" ($said -match 'Knee Down worked\.')
        $s.KneeDown = '0'; $s.Dashboard = '1'; [void](Use-SqMods $s $home_ $engine "$game\game.exe" "$t\data" $say); $s.Dashboard = '0'
        Check 'off again, settings kept for the next time' (-not (Test-Path $f) -and [IO.File]::ReadAllText((Get-SqKneeFile $stage)).EndsWith('-- mine'))
    } else { 'Knee Down: no zip in Downloads, its session not tried.' }
    # The names of the player's own models, and Real Florida's car names only with the real logos.
    $nb = "$t\names\mods-session"; $nc = "$nb\bin\scripts\lib\real_brands_vi_config.luau"; $nf = "$nb\bin\scripts\squeegta_car_names.luau"; $no = "$t\names\own-cars"
    [void][IO.Directory]::CreateDirectory((Split-Path -Parent $nc)); [void][IO.Directory]::CreateDirectory($no); [IO.File]::WriteAllText("$no\own.bin", 'x')
    Set-Content "$no\own-cars.txt" "double`tcbr`tHonda CBR600RR (2007), white lines`tredirect AA 11 22 x"
    $was = "    car_makes = true,  -- a`n    clothes_and_shops = true,`n    vehicle_names = true,`n        { orig = `"Double-T`", name = `"VFR1200F`", hashes = { 0x9C669788 } },`n        { orig = `"X`", hashes = { 0x11111111 } },`n"; [IO.File]::WriteAllText($nc, $was)
    Set-SqCarNames $nb @('double=own.cbr') $false $true; $c1 = [IO.File]::ReadAllText($nc); $n1 = [IO.File]::ReadAllText($nf)
    Set-Content "$no\own-names.txt" "cbr`t9DAE7FEA`tMy part", "cbr`t04B3CE25`tFor one car`t2C2AED8CDC208C27", "cbr`t@3E8D7A0A`tBy item`t2C2AED8CDC208C27", "other`t11111111`tNot mine"; Set-SqCarNames $nb @('double=own.cbr') $false $true; $n2 = [IO.File]::ReadAllText($nf)
    Check 'own parts'' names: the chosen model''s only' ($n2.Contains('{ 0x9DAE7FEA, "My part" }') -and $n2.Contains('{ 0x04B3CE25, "For one car", "2C2AED8CDC208C27" }') -and $n2.Contains('{ false, "By item", "2C2AED8CDC208C27", 0x3E8D7A0A }') -and $n2.Contains('vise.on_tick') -and -not $n2.Contains('Not mine')); Remove-Item "$no\own-names.txt"
    # Hidden pieces: the data in place of packs.o6tail's last 5 bytes, the archive's own end behind it; the line for the mix only.
    $pg = "$t\packs"; $ps = "$t\names\mods-session"; [void][IO.Directory]::CreateDirectory("$pg\mods"); [void][IO.Directory]::CreateDirectory("$ps\cars"); $pw = $script:sqCars.Files['packs.o6tail']; $script:sqCars.Files['packs.o6tail'] = 10
    [IO.File]::WriteAllText("$pg\packs.rpf", 'game PEND.'); [IO.File]::WriteAllText("$pg\mods\packs.o6tail", 'TAIL.PEND.'); [IO.File]::WriteAllText("$no\own-packs.bin", 'HIDE PEND.')
    Set-Content "$no\own-packs.txt" "cbr`tredirect P 1 2 one 02 aa", "crx`tredirect P 1 2 two 02 aa", "cbr+crx`tredirect P 1 2 both 02 aa", "cbr+crx`tredirect P 3 4 colours 02 aa"
    $l1 = Set-SqOwnPacks $pg $ps @('crx', 'none', 'cbr'); $l2 = Set-SqOwnPacks $pg $ps @('cbr'); $l3 = Set-SqOwnPacks $pg $ps @('none'); $pt = [IO.File]::ReadAllText("$pg\mods\packs.o6tail")
    Check 'own hidden pieces: their data, and the mix''s line' ($pt -ceq 'TAIL.HIDE PEND.' -and $l1 -match ' both ' -and $l1 -match ' colours ' -and @($l1 -split "`r`n").Count -eq 2 -and $l2 -match ' one ' -and $l2 -notmatch ' colours ' -and -not $l3)
    Remove-Item "$no\own-packs.bin"; [void](Set-SqOwnPacks $pg $ps @('cbr')); Check 'and without them the pack''s own again' ([IO.File]::ReadAllText("$pg\mods\packs.o6tail") -ceq 'TAIL.PEND.'); $script:sqCars.Files['packs.o6tail'] = $pw
    # Painted designs: the game's sticker file with some bytes changed and some added; the logos' copy gets its own back, its length too.
    function Pic([string]$Name, [int]$Size, [object[]]$Runs) {
        $w = New-Object IO.BinaryWriter ([IO.File]::Create("$no\own-picture.bin")); $w.Write([Text.Encoding]::ASCII.GetBytes("SQPIC1`0`0" + $Name.PadRight(64, [char]0))); $w.Write([long]$Size); $w.Write([long]$Runs.Count)
        foreach ($x in $Runs) { $w.Write([long]$x[0]); $w.Write([long]$x[1].Length); $w.Write([Text.Encoding]::ASCII.GetBytes($x[1])) }; $w.Dispose()
    }
    $pv = 'data\ttdb\vehicles'; foreach ($d in "$pg\$pv", "$ps\logos\$pv") { [void][IO.Directory]::CreateDirectory($d); [IO.File]::WriteAllText("$d\a.ttpf", '0123456789'); [IO.File]::WriteAllText("$d\b.ttpf", 'abcdefghij') }
    Pic 'a.ttpf' 10 @(, @(2, 'XY')); [void](Set-SqOwnPicture $ps $pg $true $true); $p1 = [IO.File]::ReadAllText("$ps\logos\$pv\a.ttpf"); $d1 = Set-SqOwnPicture $ps $pg $true $false; $p2 = [IO.File]::ReadAllText("$ps\own-picture\$pv\a.ttpf")
    Pic 'b.ttpf' 10 @(@(0, 'ZZ'), @(10, 'more')); [void](Set-SqOwnPicture $ps $pg $true $true); $p3 = [IO.File]::ReadAllText("$ps\logos\$pv\a.ttpf") + [IO.File]::ReadAllText("$ps\logos\$pv\b.ttpf")
    [void](Set-SqOwnPicture $ps $pg $true $false); $p4 = [IO.File]::ReadAllText("$ps\own-picture\$pv\b.ttpf"); $gone = -not (Test-Path "$ps\own-picture\$pv\a.ttpf"); $off = Set-SqOwnPicture $ps $pg $false $true; $p5 = [IO.File]::ReadAllText("$ps\logos\$pv\b.ttpf")
    Check 'own designs: changed bytes, added ones, another file, and the logos'' own again' ($p1 -ceq '01XY456789' -and $p2 -ceq $p1 -and $d1 -ceq "$ps\own-picture" -and $p3 -ceq '0123456789ZZcdefghijmore' -and $p4 -ceq 'ZZcdefghijmore' -and $gone -and -not $off -and $p5 -ceq 'abcdefghij' -and [IO.File]::ReadAllText("$pg\$pv\b.ttpf") -ceq 'abcdefghij')
    # A run of a length below 0: what follows goes down by that much first; the logos' copy gets it back up.
    $w = New-Object IO.BinaryWriter ([IO.File]::Create("$no\own-picture.bin")); $w.Write([Text.Encoding]::ASCII.GetBytes("SQPIC1`0`0" + 'a.ttpf'.PadRight(64, [char]0))); $w.Write([long]10); $w.Write([long]3); $w.Write([long]4); $w.Write([long]-3)
    foreach ($x in @(3, 'TABL'), @(13, 'end')) { $w.Write([long]$x[0]); $w.Write([long]$x[1].Length); $w.Write([Text.Encoding]::ASCII.GetBytes($x[1])) }; $w.Dispose()
    [void](Set-SqOwnPicture $ps $pg $true $true); $m1 = [IO.File]::ReadAllText("$ps\logos\$pv\a.ttpf"); [void](Set-SqOwnPicture $ps $pg $true $false); $m2 = [IO.File]::ReadAllText("$ps\own-picture\$pv\a.ttpf"); [void](Set-SqOwnPicture $ps $pg $false $true)
    Check 'own designs: what follows a longer table moved down, and up again' ($m1 -ceq '012TABL456789end' -and $m2 -ceq $m1 -and [IO.File]::ReadAllText("$ps\logos\$pv\a.ttpf") -ceq '0123456789')
    Remove-Item "$no\own-picture.bin", "$ps\logos", "$ps\own-picture" -Recurse
    Check 'own names: with the maker, and without' ($n1.Contains('{ 0x476DDB38, "Honda CBR600RR" }') -and $n1.Contains('{ 0x9C669788, "CBR600RR" }') -and $n1.Contains('{ 0xFB64CD11, "CBR600RR" }'))
    Check 'no real logos: the game''s own car names, its clothes real' ($c1.Contains('car_makes = false,') -and $c1.Contains('vehicle_names = false,') -and $c1.Contains('clothes_and_shops = true,') -and $c1.Contains('--sq         { orig = "Double-T"') -and $c1 -match '(?m)^        \{ orig = "X"')
    Set-SqCarNames $nb @() $true $true
    Check 'real logos, no own model: its list as it came' ([IO.File]::ReadAllText($nc) -ceq $was -and -not (Test-Path $nf))
    # The R34 has a manufacturer label and two short labels (including the phone/garage label).
    Add-Content "$no\own-cars.txt" "elegy`tr34`tNissan Skyline GT-R V-Spec II (R34) V4`tredirect AA 11 22 x"
    $elegyNames = @(
        '        { orig = "Annis Elegy", hashes = { 0x6C96B42C } },'
        '        { orig = "Elegy", hashes = { 0x0BBA2261 } },'
        '        { orig = "Elegy", hashes = { 0xF856EFDB } },'
    ) -join "`n"
    $allNames = $was + $elegyNames + "`n"; [IO.File]::WriteAllText($nc, $allNames)
    Set-SqCarNames $nb @('double=own.cbr','elegy=own.r34') $true $true
    $n3 = [IO.File]::ReadAllText($nf); $c3 = [IO.File]::ReadAllText($nc)
    Check 'R34: all three native Elegy label hashes, existing Double-T unchanged' ($n3.Contains('{ 0x6C96B42C, "Nissan R34 Skyline" }') -and $n3.Contains('{ 0x0BBA2261, "R34 Skyline" }') -and $n3.Contains('{ 0xF856EFDB, "R34 Skyline" }') -and $n3.Contains('{ 0x9C669788, "CBR600RR" }'))
    Check 'R34: Real Florida conflicting labels suppressed only while selected' (@($c3 -split "`n" | Where-Object { $_ -match '^--sq .*0x(6C96B42C|0BBA2261|F856EFDB)' }).Count -eq 3)
    # The SFB 1000's three names (the last is the Scooter Bros app's) and the story's own one.
    Add-Content "$no\own-cars.txt" "sfb1000`tfireblade`tHonda CBR1000RR (Fireblade)`tredirect AA 11 22 x"
    Set-SqCarNames $nb @('sfb1000=own.fireblade') $true $true; $n4 = [IO.File]::ReadAllText($nf)
    Check 'Fireblade: CBR1000RR-R on every SFB 1000 label, the phone''s too' ($n4.Contains('{ 0xDB32E778, "Honda CBR1000RR-R" }') -and $n4.Contains('{ 0x0881C14E, "CBR1000RR-R" }') -and $n4.Contains('{ 0x4E4EFE36, "CBR1000RR-R" }') -and $n4.Contains('{ 0xC18D5CFB, "KD''s CBR1000RR-R" }'))
    Add-Content "$no\own-cars.txt" "alvinov1`trsv4`tAprilia RSV4 X-Trenta`tredirect AA 11 22 x"
    Set-SqCarNames $nb @('alvinov1=own.rsv4') $true $true; $n5 = [IO.File]::ReadAllText($nf)
    Check 'RSV4 on every Alvino V1 label' ($n5.Contains('{ 0x37526505, "Aprilia RSV4 X-Trenta" }') -and $n5.Contains('{ 0xAA04CA1B, "Aprilia RSV4 X-Trenta" }') -and $n5.Contains('{ 0x2D6D913B, "RSV4 X-Trenta" }') -and $n5.Contains('{ 0xB4B2C12F, "RSV4 X-Trenta" }') -and $n5.Contains('{ 0x3CAF4E67, "Giorgio''s RSV4 X-Trenta" }'))
    # Two models for one vehicle: each picked by its own key, the other's name not used.
    Add-Content "$no\own-cars.txt" @("carbonrs`tzx6r`tKawasaki Ninja ZX-6R (2005)`tredirect AA 11 22 x", "carbonrs`tzx636`tKawasaki Ninja ZX-6R 636 (2020)`tredirect AA 11 22 y")
    Set-SqCarNames $nb @('carbonrs=own.zx636') $true $true; $n6 = [IO.File]::ReadAllText($nf)
    Set-SqCarNames $nb @('carbonrs=own.zx6r') $true $true; $n7 = [IO.File]::ReadAllText($nf)
    Check 'Carbon RS: both ZX-6Rs, one at a time' ($n6.Contains('{ 0x780A94AF, "Kawasaki Ninja ZX-6R 636" }') -and $n6.Contains('{ 0x00ABB0C0, "Ninja ZX-6R 636" }') -and -not $n6.Contains('ZX-6R" }') -and $n7.Contains('{ 0x780A94AF, "Kawasaki Ninja ZX-6R" }') -and -not $n7.Contains('636'))
    $picked = [regex]::Match([IO.File]::ReadAllText((Join-Path $PSScriptRoot '..\Squeegeeta.ps1')), "-match '(\^\(double=own[^']+)'").Groups[1].Value
    Check 'both ZX-6Rs get their pictures' ($picked -and 'carbonrs=own.zx636' -match $picked -and 'carbonrs=own.zx6r' -match $picked -and 'carbonrs=own.zx6' -notmatch $picked)
    Check 'every own bike with pictures gets them at Play' ([IO.File]::ReadAllText((Join-Path $PSScriptRoot '..\Squeegeeta.ps1')) -match 'alvinov1=own\\\.rsv4\)')
    Set-SqCarNames $nb @('double=own.cbr') $true $true
    Check 'stock Elegy: no R34 names when the swap is unselected' (-not [IO.File]::ReadAllText($nf).Contains('R34 Skyline') -and -not ([IO.File]::ReadAllText($nc) -match '(?m)^--sq .*0x(6C96B42C|0BBA2261|F856EFDB)'))
    Set-SqCarNames $nb @('elegy=own.r34') $false $false
    Check 'no VISE: the generated name override is absent' (-not (Test-Path $nf))

    # Real Florida: moved in and out of the session, its badges never, the vehicles' pictures not beside Real logos.
    $s.RealFlorida = '1'; [void](Use-SqMods $s $home_ $engine "$game\game.exe" "$t\data" $say); $tx = "$bin\mods\textures"
    $n = @(Get-ChildItem "$bin\mods\stream", $tx -Recurse -File).Count
    Check "Real Florida there ($n files)" ($n -gt 4900 -and (Test-Path "$bin\plugins\vise-vfs.asi") -and (Test-Path "$bin\scripts\lib\real_brands_vi_config.luau") -and (Test-Path "$tx\real-miami\plates") -and -not (Test-Path "$stage\florida\florida.zip"))
    Check 'without its car badges' (-not (Test-Path "$tx\real-brands\badges") -and -not (Test-Path "$stage\florida\mods\textures\real-brands\badges"))
    Set-SqFlorida $stage $true $true
    Check 'beside Real logos: no vehicle pictures' (-not (Test-Path "$tx\real-miami\plates") -and -not (Test-Path "$tx\real-brands\vehicles") -and (Test-Path "$tx\real-miami\billboards") -and (Test-SqFlorida $stage))
    Set-Content "$bin\mods\stream\mine.zdr" 'mine'
    $s.RealFlorida = '0'; $s.Dashboard = '1'; [void](Use-SqMods $s $home_ $engine "$game\game.exe" "$t\data" $say); $s.Dashboard = '0'
    Check 'off: all of it out of the session, a file of the player kept' (-not (Test-Path $tx) -and @(Get-ChildItem "$bin\mods\stream" -Recurse -File).Count -eq 1 -and -not (Test-Path "$bin\scripts\the_big_w.luau") -and -not (Test-Path "$bin\plugins\vise-vfs.asi") -and (Test-SqFlorida $stage))
    # The Controls tab's Truekeys keys, on a key file as it came.
    . "$here\scripts\TrueKeysTab.ps1"
    $keys = Read-TkLines "$t\none.ini"; $binds = @(Get-TkBinds $keys); $rows = @($script:tkGroups.Values | ForEach-Object { $_ })
    $none = @($rows | Where-Object { -not (Find-TkKey $binds $_) } | ForEach-Object { $_[0] })
    Check "every key's row finds its line $none $(@(Get-TkNewClashes $keys) -join '; ')" ($rows.Count -eq 39 -and -not $none -and -not @(Get-TkNewClashes $keys))
    $two = Set-TkKey $keys ($rows | Where-Object { $_[0] -eq 'Crouch' }) 'Space'; Check "two on one key are told ($(@(Get-TkNewClashes $two) -join '; '))" (@(Get-TkNewClashes $two).Count -eq 1)
    $odd = @(foreach ($r in $rows) { $to = Set-TkKey $keys $r 'F11'; $b = @(Get-TkBinds $to); if ((Find-TkKey $b $r) -ne 'F11' -or @(Get-TkBinds $to).Count -ne $binds.Count) { $r[0] } })
    Check "each can be moved to another key $odd" (-not $odd)
    $jump = $rows | Where-Object { $_[0] -eq 'Jump' }; $was = Find-TkKey $binds $jump
    $back = Set-TkKey (Set-TkKey $keys $jump 'F11') $jump $was
    Check 'and back, the file as it was' (($back -join "`n") -ceq ($keys -join "`n"))
    $m = Set-TkOption $keys 'sensitivity' '1.5'; Check 'mouse speed' ((Get-TkOption @(Get-TkBinds $m) 'sensitivity') -eq '1.5' -and $m.Length -eq $keys.Length)
    Set-Content "$game\mods\mine.txt" 'not the pack''s'
    Remove-SqMods $home_ $game
    Check 'uninstalled, a file of the player''s kept' (-not (Test-Path "$home_\mods-session") -and @(Get-ChildItem "$game\mods").Name -eq 'mine.txt' -and (Test-Path "$home_\save-backups") -and [IO.File]::ReadAllText("$home_\truekeys.ini") -eq 'my keys' -and (Test-Path "$home_\extended-shops\data\KeptStyles.txt"))
    [IO.File]::WriteAllText("$src\levels.o6tail.part2", 'second hALF')
    $message = ''; try { Invoke-SqModSetup $home_ $game $true @() $false $say } catch { $message = "$_" }
    Check "a changed download refused ($message)" ($message -match 'damaged or changed' -and -not (Test-Path "$game\mods\levels.o6tail"))
} finally { Remove-Item -LiteralPath $t -Recurse -Force -ErrorAction SilentlyContinue }
if ($failed) { "$failed WRONG"; exit 1 } else { 'Story mods: all passed.' }
