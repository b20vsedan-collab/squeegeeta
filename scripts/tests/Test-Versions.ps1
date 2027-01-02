# Stable, Beta and Alpha with a repository and a data folder of its own; nothing of the real ones is touched.
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\Versions.ps1')
function Check([string]$What, [bool]$Ok) { if (-not $Ok) { throw "FAIL: $What" }; "PASS: $What" }
function G([string]$At) { $r = Invoke-SqGit $At @($args); if (-not $r.Ok) { throw "git $args : $($r.Lines)" }; $r.Text }
function Put([string]$File, [string]$Text) { [void][IO.Directory]::CreateDirectory((Split-Path -Parent $File)); [IO.File]::WriteAllText($File, $Text) }
function Has([string]$File) { if (Test-Path -LiteralPath $File) { [IO.File]::ReadAllText($File) } else { '' } }
function Get-Process { $script:open }
$script:open = $null
$t = Join-Path ([IO.Path]::GetTempPath()) "sq [v] $([guid]::NewGuid())"; $src = "$t\src"; $pc = "$t\pc"; $d = "$t\data"; $l = "$d\launcher"
try {
    [void][IO.Directory]::CreateDirectory($src)
    [void](G $src 'init' '-q' '-b' 'rtx3080-baseline'); [void](G $src 'config' 'user.name' 'x'); [void](G $src 'config' 'user.email' 'x@x'); [void](G $src 'config' 'commit.gpgsign' 'false')
    function Push([string]$Branch, [string]$Text) { [void](G $src 'checkout' '-q' $Branch); Put "$src\what.txt" $Text; [void](G $src 'add' '-A'); [void](G $src 'commit' '-q' '-m' $Text) }
    Put "$src\what.txt" 'old'; [void](G $src 'add' '-A'); [void](G $src 'commit' '-q' '-m' 'old'); [void](G $src 'branch' 'alpha')
    Put "$src\scripts\Versions.ps1" 'x'; Push 'rtx3080-baseline' 'stable 1'; [void](G $src 'branch' 'beta'); Push 'beta' 'beta 1'
    [void](G $src 'clone' '-q' '-b' 'rtx3080-baseline' $src $pc)
    Put "$l\settings.json" 'S'; Put "$l\own-cars\own-cars.txt" 'cars S'; Put "$l\own-cars-before-v1\a" '1'; Put "$l\mods-session\one.applied" 'S'; Put "$l\pc.json" 'friend'
    Put "$d\larp\data\7952987A\settings.ini" 'ini S'; Put "$d\larp\data\7952987A\saves\save" 'save S'

    Check 'starts on Stable, any other branch counts as it' ((Get-SqVersion $pc) -eq 'stable' -and (Get-SqVersionBranch $pc) -eq 'rtx3080-baseline')
    $e = ''; try { Switch-SqVersion $pc $d 'alpha' } catch { $e = "$_" }
    Check 'a test from before the picker is refused' ($e -match 'nothing to test' -and (Has "$pc\what.txt") -eq 'stable 1' -and -not (Test-Path -LiteralPath "$d\versions"))
    $script:open = 1; $e = ''; try { Switch-SqVersion $pc $d 'beta' } catch { $e = "$_" }; $script:open = $null
    Check 'not while the game runs' ($e -match 'running' -and (Get-SqVersion $pc) -eq 'stable')
    Put "$pc\what.txt" 'by hand'; $e = ''; try { Switch-SqVersion $pc $d 'beta' } catch { $e = "$_" }
    Check 'files changed by hand are left alone' ($e -match 'by hand' -and (Has "$pc\what.txt") -eq 'by hand'); [void](G $pc 'checkout' '-q' '--' '.')

    Switch-SqVersion $pc $d 'beta'
    Check 'to Beta: its files, the settings as they were' ((Has "$pc\what.txt") -eq 'beta 1' -and (Get-SqVersionBranch $pc) -eq 'beta' -and (Has "$l\settings.json") -eq 'S')
    # What a test does: other settings, a new car with its backup folder, a marker, progress in the game.
    function Use-Test { Put "$l\settings.json" 'T'; if (-not (Test-Path -LiteralPath "$l\own-cars-before-v2")) { Move-Item -LiteralPath "$l\own-cars" "$l\own-cars-before-v2" }; Put "$l\own-cars\own-cars.txt" 'cars T'; Put "$l\mods-session\two.applied" 'T'; Put "$d\larp\data\7952987A\settings.ini" 'ini T'; Put "$d\larp\data\7952987A\saves\save" 'save T' }
    function Test-Stable { (Has "$l\settings.json") -eq 'S' -and (Has "$l\own-cars\own-cars.txt") -eq 'cars S' -and (Has "$d\larp\data\7952987A\settings.ini") -eq 'ini S' -and (Has "$l\mods-session\one.applied") -eq 'S' -and
        -not (Test-Path -LiteralPath "$l\mods-session\two.applied") -and -not (Test-Path -LiteralPath "$l\own-cars-before-v2") -and (Has "$l\own-cars-before-v1\a") -eq '1' -and (Has "$l\pc.json") -eq 'friend' }
    Use-Test; Push 'rtx3080-baseline' 'stable 2'
    $hold = [IO.File]::Open("$l\own-cars\own-cars.txt", 'Open', 'Read', 'None'); $e = ''; try { Switch-SqVersion $pc $d 'stable' } catch { $e = "$_" } finally { $hold.Dispose() }
    if ($env:OS -eq 'Windows_NT') { Check 'a file in use: still on Beta, with all of its own' ($e -match 'nothing was changed' -and (Get-SqVersion $pc) -eq 'beta' -and (Has "$pc\what.txt") -eq 'beta 1' -and (Has "$l\settings.json") -eq 'T' -and (Has "$l\own-cars\own-cars.txt") -eq 'cars T' -and (Test-Path -LiteralPath "$l\own-cars-before-v2")) }
    if ((Get-SqVersion $pc) -ne 'stable') { Switch-SqVersion $pc $d 'stable' }
    Check 'back to Stable: its newest files, settings and cars as they were' ((Has "$pc\what.txt") -eq 'stable 2' -and (Test-Stable))
    Check 'game progress stays, the test''s own is kept aside' ((Has "$d\larp\data\7952987A\saves\save") -eq 'save T' -and (Has "$d\versions\last-test\launcher\settings.json") -eq 'T' -and (Has "$d\versions\last-test\launcher\own-cars-before-v2\own-cars.txt") -eq 'cars S' -and -not (Test-Path -LiteralPath "$d\versions\stable"))

    [void](G $src 'checkout' '-q' 'alpha'); [void](G $src 'merge' '-q' 'rtx3080-baseline'); Push 'alpha' 'alpha 1'; Push 'beta' 'beta 2'
    Switch-SqVersion $pc $d 'beta'; Check 'Beta again: its newest' ((Has "$pc\what.txt") -eq 'beta 2'); Use-Test
    Switch-SqVersion $pc $d 'alpha'; Check 'Beta to Alpha: starts from Stable''s settings, not Beta''s' ((Has "$pc\what.txt") -eq 'alpha 1' -and (Test-Stable)); Use-Test
    $bin = "$l\mods-session\bin"; foreach ($f in $script:sqAlphaFiles) { Put "$bin\$f" 'RS' }; Put "$bin\scripts\other.luau" 'theirs'; Put "$bin\plugins\other.asi" 'theirs'
    Switch-SqVersion $pc $d 'stable'; Check 'and Stable is as it was' (Test-Stable)
    Check 'RealStuntz does not come along to Stable, other mods stay' (-not @(Get-ChildItem -LiteralPath $bin -Recurse -File -Filter 'realstuntz*').Count -and (Has "$bin\scripts\other.luau") -eq 'theirs' -and (Has "$bin\plugins\other.asi") -eq 'theirs')
    [void](G $pc 'checkout' '-q' 'beta'); Put "$l\settings.json" 'newer'; Switch-SqVersion $pc $d 'stable'
    Check 'a branch checked out by hand brings no old settings back' ((Has "$l\settings.json") -eq 'newer')
    [void](G $pc 'remote' 'set-url' 'origin' "$t\gone"); $e = ''; try { Switch-SqVersion $pc $d 'beta' } catch { $e = "$_" }
    Check 'offline: stays' ($e -match 'internet' -and (Get-SqVersion $pc) -eq 'stable')
    'All checks passed.'
} finally { if (Test-Path -LiteralPath $t) { Remove-Item -LiteralPath $t -Recurse -Force } }
