<#
Stable, Beta and Alpha (12-30, user: testing something must not reach the friend's PC). The branch that is checked out
is the choice, so nothing can disagree with it; any other branch than the tests' follows Stable's, as it always did.
A test starts from this PC's Stable settings and cars. They are kept in squeegeeta-data\versions\stable and come back
with Stable; the test's own go to versions\last-test. Game saves are shared by all. Tested by scripts/tests/Test-Versions.ps1.
#>
$script:sqVersions = [ordered]@{
    stable = @{ Name = 'Stable'; Branch = 'rtx3080-baseline' }
    beta   = @{ Name = 'Beta'; Branch = 'beta' }
    alpha  = @{ Name = 'Alpha'; Branch = 'alpha' }
}
# What an update may change in squeegeeta-data and Stable must find as it was. (No game saves.)
$script:sqVersionFiles = @(
    'launcher\settings.json', 'launcher\own-cars', 'trainer\settings.json'
    'larp\data\*\settings.ini', 'larp\data\*\controls.ini', 'larp\data\*\menu_style.ini'
    'launcher\mods-session\*.applied', 'launcher\mods-session\kneedown\*.applied', 'launcher\mods-session\kneedown\*.luau'
    'launcher\mods-session\truekeys\*.ini', 'launcher\mods-session\bin\scripts\.data\TwelveOClock.json'
)
function Invoke-SqGit([string]$Repo, [string[]]$Do) {
    $ErrorActionPreference = 'Continue'
    $out = @(& git -C $Repo @Do 2>&1 | ForEach-Object { "$_" })
    [pscustomobject]@{ Ok = ($LASTEXITCODE -eq 0); Text = [string]($out | Select-Object -Last 1); Lines = $out }
}
function Get-SqVersion([string]$Repo) {
    $at = (Invoke-SqGit $Repo @('rev-parse', '--abbrev-ref', 'HEAD')).Text
    foreach ($k in $script:sqVersions.Keys) { if ($script:sqVersions[$k].Branch -eq $at) { return $k } }
    return 'stable'
}
function Get-SqVersionBranch([string]$Repo) { $script:sqVersions[(Get-SqVersion $Repo)].Branch }

# What of that is there now, as paths below the data folder.
function Get-SqVersionList([string]$Data) {
    $root = (Get-Item -LiteralPath $Data).FullName.TrimEnd('\', '/')
    foreach ($p in $script:sqVersionFiles) {
        $at = Join-Path $root $p
        if ($p -notmatch '\*') { if (Test-Path -LiteralPath $at) { $p }; continue }
        Get-ChildItem -Path (Join-Path ([WildcardPattern]::Escape($root)) $p) -File -ErrorAction SilentlyContinue | ForEach-Object { $_.FullName.Substring($root.Length + 1) }
    }
}
function Get-SqVersionBackups([string]$Data) { @(Get-ChildItem -LiteralPath (Join-Path $Data 'launcher') -Directory -Filter 'own-cars-before-*' -ErrorAction SilentlyContinue | ForEach-Object { $_.Name }) }
function Copy-SqVersionItem([string]$From, [string]$To) {
    [void][IO.Directory]::CreateDirectory((Split-Path -Parent $To))
    Copy-Item -LiteralPath $From -Destination $To -Recurse -Force -ErrorAction Stop
}
function Save-SqStable([string]$Data) {
    $keep = Join-Path $Data 'versions\stable'; $new = "$keep.new"
    if (Test-Path -LiteralPath $new) { Remove-Item -LiteralPath $new -Recurse -Force }
    [void][IO.Directory]::CreateDirectory("$new\files")
    $files = @(Get-SqVersionList $Data)
    foreach ($f in $files) { Copy-SqVersionItem (Join-Path $Data $f) (Join-Path "$new\files" $f) }
    # Written last: without it the copy is not a whole one.
    @{ files = $files; backups = @(Get-SqVersionBackups $Data) } | ConvertTo-Json | Set-Content -LiteralPath "$new\list.json" -Encoding UTF8
    if (Test-Path -LiteralPath $keep) { Remove-Item -LiteralPath $keep -Recurse -Force }
    Move-Item -LiteralPath $new -Destination $keep -ErrorAction Stop
}
# Stable's files back in their places. All of it or, when one can't be moved, none.
function Restore-SqStable([string]$Data) {
    $keep = Join-Path $Data 'versions\stable'
    if (-not (Test-Path -LiteralPath "$keep\list.json")) { return $false }
    $list = Get-Content -LiteralPath "$keep\list.json" -Raw -Encoding UTF8 | ConvertFrom-Json
    $ready = Join-Path $Data 'versions\ready'; $aside = Join-Path $Data 'versions\last-test'; $aside2 = "$aside.new"
    foreach ($d in $ready, $aside2) { if (Test-Path -LiteralPath $d) { Remove-Item -LiteralPath $d -Recurse -Force } }
    foreach ($f in $list.files) { Copy-SqVersionItem (Join-Path "$keep\files" $f) (Join-Path $ready $f) }
    # (A backup folder a test made would keep Stable from installing that car later: Install-SqCrxLocal.)
    $out = @(Get-SqVersionList $Data) + @(Get-SqVersionBackups $Data | Where-Object { $_ -notin @($list.backups) } | ForEach-Object { "launcher\$_" })
    $undo = New-Object System.Collections.ArrayList
    try {
        $moves = @($out | ForEach-Object { , @((Join-Path $Data $_), (Join-Path $aside2 $_)) }) + @($list.files | ForEach-Object { , @((Join-Path $ready $_), (Join-Path $Data $_)) })
        foreach ($m in $moves) {
            [void][IO.Directory]::CreateDirectory((Split-Path -Parent $m[1]))
            if ([IO.Directory]::Exists($m[0])) { [IO.Directory]::Move($m[0], $m[1]) } else { [IO.File]::Move($m[0], $m[1]) }
            [void]$undo.Insert(0, $m)
        }
    } catch {
        foreach ($m in $undo) { if ([IO.Directory]::Exists($m[1])) { [IO.Directory]::Move($m[1], $m[0]) } else { [IO.File]::Move($m[1], $m[0]) } }
        throw
    }
    if (Test-Path -LiteralPath $aside) { Remove-Item -LiteralPath $aside -Recurse -Force }
    if (Test-Path -LiteralPath $aside2) { Move-Item -LiteralPath $aside2 -Destination $aside }
    if (Test-Path -LiteralPath $ready) { Remove-Item -LiteralPath $ready -Recurse -Force }
    return $true
}

# RealStuntz is on Alpha alone. The game loads every script it finds in the mods' folder, which all versions share, and the
# others' launchers do not know these files: left there, RealStuntz went on running on Stable (January 2, user).
$script:sqAlphaFiles = 'scripts\realstuntz.luau', 'scripts\lib\realstuntz_balance.luau', 'scripts\lib\realstuntz_easy.luau', 'scripts\lib\realstuntz_addon.luau', 'scripts\lib\realstuntz_camera.luau', 'plugins\realstuntz_fov.asi'
function Clear-SqAlphaFiles([string]$Data) {
    foreach ($f in $script:sqAlphaFiles) { $at = Join-Path $Data "launcher\mods-session\bin\$f"; if (Test-Path -LiteralPath $at) { Remove-Item -LiteralPath $at -Force -ErrorAction Stop } }
}

# To another version. Throws with a sentence for the player, everything as it was.
function Switch-SqVersion([string]$Repo, [string]$Data, [string]$To, [scriptblock]$Say = { }) {
    $ErrorActionPreference = 'Stop'
    $want = $script:sqVersions[$To]; $from = Get-SqVersion $Repo
    if (-not $want) { throw "There is no version named $To." }
    if ($To -eq $from) { throw "You are on $($want.Name) already." }
    if (Get-Process squeegta, larp, vodka, game_scarlett_master -ErrorAction SilentlyContinue) { throw 'The game is running: switch after it ends.' }
    if ((Invoke-SqGit $Repo @('status', '--porcelain', '--untracked-files=no')).Lines) { throw 'Files of the launcher were changed by hand on this PC, so it stays on this version.' }
    & $Say "Getting $($want.Name)..."
    $b = $want.Branch
    if (-not (Invoke-SqGit $Repo @('fetch', '--quiet', 'origin', $b)).Ok) { throw "$($want.Name) could not be downloaded. Check the internet connection and try again." }
    $new = (Invoke-SqGit $Repo @('rev-parse', 'FETCH_HEAD')).Text
    # (A version from before this file could not switch back.)
    if (-not (Invoke-SqGit $Repo @('cat-file', '-e', "${new}:scripts/Versions.ps1")).Ok) { throw "$($want.Name) has nothing to test right now." }
    if ($from -eq 'stable') { & $Say 'Keeping a copy of your Stable settings and cars...'; Save-SqStable $Data }
    $old = (Invoke-SqGit $Repo @('rev-parse', '--abbrev-ref', 'HEAD')).Text
    if ($old -eq 'HEAD') { $old = (Invoke-SqGit $Repo @('rev-parse', 'HEAD')).Text }
    # (Before the switch: one that can't go stops it. On Alpha the next Play puts them back.)
    if ($from -eq 'alpha') { try { Clear-SqAlphaFiles $Data } catch { throw "RealStuntz could not be taken out, so this stays on Alpha: $($_.Exception.Message)" } }
    & $Say "Switching to $($want.Name)..."
    if ((Invoke-SqGit $Repo @('rev-parse', '--verify', '--quiet', "refs/heads/$b")).Ok) {
        $r = Invoke-SqGit $Repo @('checkout', '--quiet', $b, '--')
        if ($r.Ok) { $r = Invoke-SqGit $Repo @('merge', '--ff-only', '--quiet', $new) }
    } else { $r = Invoke-SqGit $Repo @('checkout', '--quiet', '--no-track', '-b', $b, $new) }
    try {
        if (-not $r.Ok) { throw $r.Text }
        if ($from -ne 'stable') { & $Say 'Putting your Stable settings and cars back...'; [void](Restore-SqStable $Data) }
    } catch {
        $why = $_.Exception.Message
        [void](Invoke-SqGit $Repo @('checkout', '--quiet', $old, '--'))
        throw "Could not switch to $($want.Name), nothing was changed: $why"
    }
    # (Kept while on a test only: an old copy must never come back over newer settings.)
    if ($To -eq 'stable') { $keep = Join-Path $Data 'versions\stable'; if (Test-Path -LiteralPath $keep) { try { Remove-Item -LiteralPath $keep -Recurse -Force } catch { } } }
}
