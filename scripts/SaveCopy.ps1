# "Copy save from VODKA or LARP" (12-30): their saves into this launcher's. They keep saves as larp does (crates/larp-hle
# xgamesave.rs, storage.rs): <data>\7952987A\saves\<player>\... and storage\, the same player number in all of them. Both
# folders belong together and are never mixed with ours: a slot takes its highest version, and the other would be deleted.
# Theirs are only read. What was here goes whole into launcher\save-backups, and is offered in the same list to go back to.
$script:sqSavePlayer = '0009000000000001'

# A folder somebody picked, or one found, to the profile in it: 7952987A itself, data, the launcher's folder.
function Resolve-SqSaveProfile([string]$Dir) {
    if (-not $Dir) { return $null }
    foreach ($d in $Dir, "$Dir\7952987A", "$Dir\data\7952987A", "$Dir\bin\data\7952987A", (Split-Path -Parent $Dir)) {
        if ($d -and (Test-Path -LiteralPath "$d\saves\$($script:sqSavePlayer)")) { return (Get-Item -LiteralPath $d).FullName.TrimEnd('\') }
    }
    return $null
}
# Why a profile can't be taken, or ''. A save is a folder v<number> with its manifest.
function Test-SqSaveProfile([string]$Dir) {
    if (-not (Test-Path -LiteralPath "$Dir\saves\$($script:sqSavePlayer)")) { return 'There is no save of the story in that folder.' }
    if (-not (Test-Path -LiteralPath "$Dir\storage")) { return 'Its storage folder is missing. The game needs both, so nothing was copied.' }
    $good = Get-ChildItem -LiteralPath "$Dir\saves" -Recurse -File -Filter 'manifest' -ErrorAction SilentlyContinue | Where-Object { $_.Directory.Name -match '^v\d+$' } | Select-Object -First 1
    if (-not $good) { return 'The saves there are not in the form this launcher reads.' }
    return ''
}
function Get-SqSaveTime([string]$Dir) {
    $f = Get-ChildItem -LiteralPath "$Dir\saves" -Recurse -File -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending | Select-Object -First 1
    if ($f) { return $f.LastWriteTime } else { return [datetime]::MinValue }
}
# Where they are on this PC: the two launchers' own places, their unzipped folders near the usual spots, our backups.
function Find-SqSaves([string]$Ours, [string]$LauncherHome, [string[]]$Roots = @()) {
    $seen = @{}; $found = New-Object 'Collections.Generic.List[object]'
    $mine = $Ours.TrimEnd('\')
    $add = {
        param($Name, $Dir)
        $p = Resolve-SqSaveProfile $Dir
        if (-not $p -or $p -eq $mine -or $seen[$p.ToLower()]) { return }
        $seen[$p.ToLower()] = $true
        # (An old path that leads to our own folder is ours too.)
        $a = Join-Path $p 'saves'; $b = Join-Path $mine 'saves'
        if ((Test-Path -LiteralPath $b) -and (Get-SqSaveTime $p) -eq (Get-SqSaveTime $mine) -and $p -match 'squeegeeta') { return }
        $why = Test-SqSaveProfile $p
        if (-not $why) { $found.Add([pscustomobject]@{ Name = $Name; Path = $p; Time = (Get-SqSaveTime $p) }) }
    }
    if ($env:LOCALAPPDATA) { foreach ($n in 'vodka', 'larp', 'loserways', 'victory', 'darner') { & $add $n.ToUpper() "$env:LOCALAPPDATA\$n\data" } }
    & $add 'VODKA (played from this launcher)' (Join-Path $LauncherHome 'vodka\data')
    if (-not $Roots) {
        $Roots = @("$env:USERPROFILE\Downloads", "$env:USERPROFILE\Desktop", "$env:USERPROFILE\Documents", [Environment]::GetFolderPath('Desktop')) +
            @([IO.DriveInfo]::GetDrives() | Where-Object { $_.IsReady -and $_.DriveType -eq 'Fixed' } | ForEach-Object { $_.RootDirectory.FullName })
    }
    $skip = '^(Windows|Program Files.*|ProgramData|Users|\$.*|System Volume Information|Recovery|PerfLogs|node_modules|squeegeeta.*|target)$'
    foreach ($root in $Roots | Where-Object { $_ } | Select-Object -Unique) {
        $level = @($root)
        foreach ($depth in 1..3) {
            $next = foreach ($d in $level) {
                try { foreach ($c in [IO.Directory]::GetDirectories($d)) { if ([IO.Path]::GetFileName($c) -notmatch $skip) { $c } } } catch { }
            }
            $level = @($next)
            foreach ($c in $level) {
                if (-not [IO.Directory]::Exists("$c\data\7952987A\saves")) { continue }
                $name = [IO.Path]::GetFileName($c)
                foreach ($e in 'vodka', 'larp', 'loserways') { if ([IO.File]::Exists("$c\$e.exe") -or [IO.File]::Exists("$c\bin\$e.exe")) { $name = $e.ToUpper() } }
                & $add $name $c
            }
            if ($level.Count -gt 4000) { break }
        }
    }
    foreach ($b in Get-ChildItem -LiteralPath (Join-Path $LauncherHome 'save-backups') -Directory -Filter 'before-copy-*' -ErrorAction SilentlyContinue | Sort-Object Name -Descending | Select-Object -First 5) {
        & $add 'Your own save from before a copy' $b.FullName
    }
    return @($found | Sort-Object Time -Descending)
}
# Copies the two folders beside ours, checks them, then swaps. Returns the backup's folder, or '' if there was no save here.
function Copy-SqSave([string]$From, [string]$Ours, [string]$LauncherHome) {
    if (Get-Process squeegta, larp, vodka, loserways, game_scarlett_master -ErrorAction SilentlyContinue) { throw 'Close the game and VODKA or LARP first.' }
    $why = Test-SqSaveProfile $From; if ($why) { throw $why }
    if ($From.TrimEnd('\') -eq $Ours.TrimEnd('\')) { throw 'That is the save this launcher already uses.' }
    $both = 'saves', 'storage'; $utf = New-Object Text.UTF8Encoding $false
    [void][IO.Directory]::CreateDirectory($Ours)
    try {
        foreach ($n in $both) {
            if (Test-Path -LiteralPath "$Ours\$n.new") { Remove-Item -LiteralPath "$Ours\$n.new" -Recurse -Force }
            Copy-Item -LiteralPath "$From\$n" -Destination "$Ours\$n.new" -Recurse -Force -ErrorAction Stop
            $list = { param($d) $l = (Get-Item -LiteralPath $d).FullName.Length; @(Get-ChildItem -LiteralPath $d -Recurse -File -Force | ForEach-Object { "$($_.FullName.Substring($l)) $((Get-FileHash -LiteralPath $_.FullName).Hash)" } | Sort-Object) -join "`n" }
            if ((& $list "$From\$n") -ne (& $list "$Ours\$n.new")) { throw 'The copy is not complete.' }
        }
    } catch {
        foreach ($n in $both) { Remove-Item -LiteralPath "$Ours\$n.new" -Recurse -Force -ErrorAction SilentlyContinue }
        throw "Nothing was changed: $($_.Exception.Message)"
    }
    $backup = ''; $moved = @(); $placed = @()
    try {
        foreach ($n in $both) {
            if (-not (Test-Path -LiteralPath "$Ours\$n")) { continue }
            if (-not $backup) { $backup = Join-Path $LauncherHome ('save-backups\before-copy-{0:yyyyMMdd-HHmmss}' -f (Get-Date)); [void][IO.Directory]::CreateDirectory($backup) }
            [IO.Directory]::Move("$Ours\$n", "$backup\$n"); $moved += $n
        }
        foreach ($n in $both) { [IO.Directory]::Move("$Ours\$n.new", "$Ours\$n"); $placed += $n }
    } catch {
        $e = $_.Exception.Message
        foreach ($n in $placed) { Remove-Item -LiteralPath "$Ours\$n" -Recurse -Force -ErrorAction SilentlyContinue }
        foreach ($n in $moved) { [IO.Directory]::Move("$backup\$n", "$Ours\$n") }
        foreach ($n in $both) { Remove-Item -LiteralPath "$Ours\$n.new" -Recurse -Force -ErrorAction SilentlyContinue }
        throw "Your save is as it was: $e"
    }
    return $backup
}
# The window: what was found, newest first, or a folder of the player's choice. Returns the profile's folder or $null.
function Select-SqSave($Found, $Owner) {
    $f = New-Object System.Windows.Forms.Form
    $f.Text = 'Copy save from VODKA or LARP'; $f.StartPosition = 'CenterParent'; $f.Font = $Owner.Font; $f.ClientSize = New-Object System.Drawing.Size(760, 330)
    $f.FormBorderStyle = 'FixedDialog'; $f.MaximizeBox = $false; $f.MinimizeBox = $false
    $t = New-Object System.Windows.Forms.Label
    $t.SetBounds(16, 12, 728, 62)
    $t.Text = $(if ($Found) { 'Pick the save to play with here. The newest is on top.' } else { 'No save was found by itself. Press Other folder and pick the VODKA or LARP folder.' }) +
        "`nYour current save is backed up first and shows up in this list later, so you can go back. The other launcher keeps its save."
    $l = New-Object System.Windows.Forms.ListBox
    $l.SetBounds(16, 82, 728, 190); $l.IntegralHeight = $false; $l.HorizontalScrollbar = $true
    foreach ($x in $Found) { [void]$l.Items.Add(('{0:MMM d, HH:mm}   {1}   {2}' -f $x.Time, $x.Name, $x.Path)) }
    if ($Found) { $l.SelectedIndex = 0 }
    $script:sqSavePick = $null
    $ok = New-Object System.Windows.Forms.Button; $ok.Text = 'Copy this save'; $ok.Tag = 'primary'; $ok.SetBounds(16, 284, 150, 32); $ok.Enabled = [bool]$Found
    $ok.Add_Click({ if ($l.SelectedIndex -ge 0) { $script:sqSavePick = @($Found)[$l.SelectedIndex].Path; $f.Close() } })
    $other = New-Object System.Windows.Forms.Button; $other.Text = 'Other folder...'; $other.SetBounds(176, 284, 130, 32)
    $other.Add_Click({
        $d = New-Object System.Windows.Forms.FolderBrowserDialog; $d.Description = 'The folder of VODKA or LARP (the one with vodka.exe or larp.exe), or its data folder'
        if ($d.ShowDialog($f) -ne 'OK') { return }
        $p = Resolve-SqSaveProfile $d.SelectedPath; $why = $(if ($p) { Test-SqSaveProfile $p } else { 'There is no save of the story in that folder.' })
        if ($why) { [void][System.Windows.Forms.MessageBox]::Show($f, $why, 'Copy save'); return }
        $script:sqSavePick = $p; $f.Close()
    })
    $no = New-Object System.Windows.Forms.Button; $no.Text = 'Cancel'; $no.SetBounds(634, 284, 110, 32); $no.Add_Click({ $f.Close() }); $f.CancelButton = $no
    $f.Controls.AddRange(@($t, $l, $ok, $other, $no))
    Set-SqWindowSkin $f; Set-SqSkin $f
    [void]$f.ShowDialog($Owner); $f.Dispose()
    return $script:sqSavePick
}
