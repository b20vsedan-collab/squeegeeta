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
    Set-Content "$game\levels.rpf" 'levels archive'; Set-Content "$game\packs.rpf" 'packs archive'
    $before = (Get-FileHash "$game\levels.rpf").Hash
    # The pack in small: the worker reads StoryMods.ps1 itself, so a copy of the scripts with the small sizes is used.
    [IO.File]::WriteAllText("$src\levels.o6tail.part1", 'first half,'); [IO.File]::WriteAllText("$src\levels.o6tail.part2", 'second half')
    $meta = New-Object byte[] 168; [Array]::Copy([Text.Encoding]::ASCII.GetBytes('O6LITE1'), $meta, 7)
    [IO.File]::WriteAllBytes("$t\pack\mods\levels.o6meta", $meta); [IO.File]::WriteAllBytes("$t\pack\mods\packs.o6meta", $meta)
    foreach ($n in 'packs.o6tail', 'opensix-lite.txt', 'e60.engine') { Set-Content "$t\pack\mods\$n" $n }
    Set-Content "$t\pack\vodka\xinput1_4.dll" 'loader'
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    [IO.Compression.ZipFile]::CreateFromDirectory("$t\pack", "$src\pack-extras.zip")
    $size = { param($f) (Get-Item -LiteralPath $f).Length }; $sha = { param($f) (Get-FileHash -LiteralPath $f).Hash }
    $x = "`r`n`$script:sqCars.Url = 'file:///$($src.Replace('\', '/'))'"
    0, 1 | ForEach-Object { $f = "$src\levels.o6tail.part$($_ + 1)"; $x += "`r`n`$script:sqCars.Parts[$_].Size = $(& $size $f); `$script:sqCars.Parts[$_].Sha = '$(& $sha $f)'" }
    $x += "`r`n`$script:sqCars.Extras.Size = $(& $size "$src\pack-extras.zip"); `$script:sqCars.Extras.Sha = '$(& $sha "$src\pack-extras.zip")'; `$script:sqCars.Loader = '$(& $sha "$t\pack\vodka\xinput1_4.dll")'"
    $x += "`r`n`$script:sqCars.Files['levels.o6tail'] = 22"
    foreach ($n in 'packs.o6tail', 'opensix-lite.txt', 'e60.engine') { $x += "`r`n`$script:sqCars.Files['$n'] = $(& $size "$t\pack\mods\$n")" }
    foreach ($n in 'levels.rpf', 'packs.rpf') { $x += "`r`n`$script:sqCars.Game['$n'] = $(& $size "$game\$n")" }
    $repo = $here; $here = "$t\repo"
    [void][IO.Directory]::CreateDirectory("$here\scripts"); Copy-Item "$repo\trainer" "$here\trainer" -Recurse
    [IO.File]::WriteAllText("$here\scripts\StoryMods.ps1", [IO.File]::ReadAllText("$repo\scripts\StoryMods.ps1") + $x)
    . "$here\scripts\StoryMods.ps1"
    $say = { param($m) if ($m -ne $script:lastSaid) { $script:lastSaid = $m; Write-Host "      $m" } }
    $engine = "$rel\squeegta.exe"
    $s = @{ RealCars = '0'; Wheelies = '0' }
    Check 'both off: the engine as built' ((Use-SqMods $s $home_ $engine "$game\game.exe" "$t\data" $say) -eq $engine -and -not (Test-Path "$home_\mods-session"))
    $s.RealCars = '1'; $s.Wheelies = '1'
    $exe = Use-SqMods $s $home_ $engine "$game\game.exe" "$t\data" $say
    $bin = "$home_\mods-session\bin"
    Check 'the session''s own engine' ($exe -eq "$bin\squeegta.exe" -and (Test-Path $exe) -and (Test-Path "$bin\D3D12\D3D12Core.dll") -and (Test-Path "$bin\SDL3.dll"))
    Check 'the parts joined in order' ([IO.File]::ReadAllText("$game\mods\levels.o6tail") -eq 'first half,second half')
    Check 'the archive''s date written' ([BitConverter]::ToInt64([IO.File]::ReadAllBytes("$game\mods\levels.o6meta"), 16) -eq (Get-Item "$game\levels.rpf").LastWriteTimeUtc.ToFileTimeUtc())
    Check 'the archive itself as it was' ((Get-FileHash "$game\levels.rpf").Hash -eq $before)
    Check 'the pack''s loader as a mod' ((Test-Path "$bin\mods\opensix_lite.dll") -and -not (Test-Path "$home_\mods-session\packages\RealCars"))
    $want = 'xinput1_4.dll', 'vise_core.dll', 'profiles\1.0.2.1.json', 'plugins\vise-luau.asi', 'scripts\lib\ui_kit.luau', 'scripts\TwelveOClock.luau', 'scripts\lib\TwelveCrew.luau'
    $miss = @($want | Where-Object { -not (Test-Path "$bin\$_") })
    Check "VISE and the script there $miss" (-not $miss)
    Check 'VISE''s file overrides and menu left out' (-not (Test-Path "$bin\plugins\vise-vfs.asi") -and -not (Test-Path "$bin\plugins\vise-menu.asi"))
    Check 'nothing goes into the saves' ([IO.File]::ReadAllText("$bin\vise.ini") -match 'enable_save_blob = false')
    Check 'the saves backed up' (@(Get-ChildItem "$home_\save-backups" -Recurse -File).Count -eq 1)
    $s.RealCars = '0'; [void](Use-SqMods $s $home_ $engine "$game\game.exe" "$t\data" $say)
    Check 'cars off, wheelies on' (-not (Test-Path "$bin\mods\opensix_lite.dll") -and (Test-Path "$bin\vise_core.dll"))
    $s.RealCars = '1'; $s.Wheelies = '0'; [void](Use-SqMods $s $home_ $engine "$game\game.exe" "$t\data" $say)
    Check 'cars on, wheelies off' ((Test-Path "$bin\mods\opensix_lite.dll") -and -not (Test-Path "$bin\vise_core.dll") -and -not (Test-Path "$bin\xinput1_4.dll"))
    Set-Content "$game\mods\mine.txt" 'not the pack''s'
    Remove-SqMods $home_ $game
    Check 'uninstalled, a file of the player''s kept' (-not (Test-Path "$home_\mods-session") -and @(Get-ChildItem "$game\mods").Name -eq 'mine.txt' -and (Test-Path "$home_\save-backups"))
    [IO.File]::WriteAllText("$src\levels.o6tail.part2", 'second hALF')
    $message = ''; try { Invoke-SqModSetup $home_ $game $true $false $false $say } catch { $message = "$_" }
    Check "a changed download refused ($message)" ($message -match 'damaged or changed' -and -not (Test-Path "$game\mods\levels.o6tail"))
} finally { Remove-Item -LiteralPath $t -Recurse -Force -ErrorAction SilentlyContinue }
if ($failed) { "$failed WRONG"; exit 1 } else { 'Story mods: all passed.' }
