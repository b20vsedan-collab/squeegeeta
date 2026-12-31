<#
Pictures of every tab of a launcher's window, without starting anything: for checking its look and text.
  powershell -NoProfile -ExecutionPolicy Bypass -File scripts\tests\Show-LauncherPages.ps1 -Out <folder> [-Script <file>]
Run it from a copy of the repository, not the one played from. The launcher runs up to its window with the update check
off and no data moved or shortcut touched; the window opens off screen and closes again. Nothing is saved.
-TitleBar: only the window as the screen shows it (its title bar too, which the other pictures draw in an old style): it
opens on screen for two seconds, once in front and once without the focus.
#>
param([Parameter(Mandatory)][string]$Out, [string]$Script, [switch]$PcCheck, [switch]$TitleBar)
$ErrorActionPreference = 'Stop'
if (-not $Script) { $Script = Join-Path $PSScriptRoot '..\Squeegeeta.ps1' }
New-Item -ItemType Directory -Force $Out | Out-Null
$file = (Resolve-Path $Script).Path
$src = [IO.File]::ReadAllText($file)
function Swap([string]$old, [string]$new) {
    if (([regex]::Matches($script:src, [regex]::Escape($old))).Count -ne 1) { throw "Not found once: $old" }
    $script:src = $script:src.Replace($old, $new)
}
Swap '$moves = @(Get-SqLegacyMoves $here)' '$moves = @()'
Swap '$trainerLink = Join-Path ([Environment]::GetFolderPath(''Desktop''))' '$trainerLink = Join-Path $env:TEMP'
$shots = @'
if ($env:SQ_SHOTS_BAR -eq '1') {
    $form.TopMost = $true; $form.Show(); $form.Activate()
    $other = New-Object System.Windows.Forms.Form; $other.Size = New-Object System.Drawing.Size(200, 80); $other.StartPosition = 'Manual'; $other.Location = New-Object System.Drawing.Point(0, 0)
    foreach ($n in 'front', 'behind') {
        if ($n -eq 'behind') { $other.Show(); $other.Activate() }
        for ($i = 0; $i -lt 20; $i++) { [System.Windows.Forms.Application]::DoEvents(); Start-Sleep -Milliseconds 50 }
        $b = New-Object System.Drawing.Bitmap($form.Width, $form.Height)
        $g = [System.Drawing.Graphics]::FromImage($b); $g.CopyFromScreen($form.Location, (New-Object System.Drawing.Point(0, 0)), $form.Size); $g.Dispose()
        "title bar ($n): $($b.GetPixel([int]($b.Width / 2), 14)), focus $($form.ContainsFocus)"
        $b.Save((Join-Path $env:SQ_SHOTS "window-$n.png")); $b.Dispose()
    }
    $other.Close(); $form.Close(); return
}
$form.StartPosition = 'Manual'; $form.Location = New-Object System.Drawing.Point(-6000, 0); $form.ShowInTaskbar = $false
$form.Show(); [System.Windows.Forms.Application]::DoEvents()
function Save-Shot([string]$Name) {
    [System.Windows.Forms.Application]::DoEvents()
    $b = New-Object System.Drawing.Bitmap($form.Width, $form.Height)
    $form.DrawToBitmap($b, (New-Object System.Drawing.Rectangle(0, 0, $form.Width, $form.Height)))
    $b.Save((Join-Path $env:SQ_SHOTS "$Name.png")); $b.Dispose()
}
function Save-Pages($Strip, [string]$Name) {
    for ($i = 0; $i -lt $Strip.TabPages.Count; $i++) {
        $Strip.SelectedIndex = $i; $p = $Strip.TabPages[$i]
        $n = "$Name$('{0:00}' -f $i)-$($p.Text -replace '\W', '')"
        $inner = @($p.Controls | Where-Object { $_ -is [System.Windows.Forms.TabControl] })
        if ($inner) { Save-Pages $inner[0] "$n-"; continue }
        # (The Controls tab's other half first.)
        if ($p -eq $script:ctlPage -and $script:modSwitch.TrueKeys) {
            $use = $script:modSwitch.TrueKeys; $was = $use.SelectedIndex; $use.SelectedIndex = 1 - $was
            $all = $p.DisplayRectangle.Height; $at = 0; $k = 0
            do { $p.AutoScrollPosition = New-Object System.Drawing.Point(0, $at); Save-Shot "$n-other$k"; $at += $p.ClientSize.Height - 30; $k++ } while ($at -lt $all - 30 -and $k -lt 8)
            $use.SelectedIndex = $was
        }
        # A whole page in as many pictures as it takes.
        $all = $p.DisplayRectangle.Height; $at = 0; $k = 0
        do { $p.AutoScrollPosition = New-Object System.Drawing.Point(0, $at); Save-Shot "$n-$k"; $at += $p.ClientSize.Height - 30; $k++ } while ($at -lt $all - 30 -and $k -lt 8)
        foreach ($c in $p.Controls) {
            if ($c -is [System.Windows.Forms.Label] -and $c.AutoEllipsis -and [System.Windows.Forms.TextRenderer]::MeasureText($c.Text, $c.Font).Width -gt $c.Width) { "label cut: $($p.Text): $($c.Text)" }
            if ($c -is [System.Windows.Forms.ComboBox]) { foreach ($item in $c.Items) { if ([System.Windows.Forms.TextRenderer]::MeasureText("$item", $c.Font).Width -gt $c.Width - 26) { "choice cut: $($p.Text): $item" } } }
            if ($c.Tag -is [string[]] -and [System.Windows.Forms.TextRenderer]::MeasureText($c.Tag[1], $helpText.Font, (New-Object System.Drawing.Size($helpText.Width, 2000)), [System.Windows.Forms.TextFormatFlags]::WordBreak).Height -gt $helpText.Height) { "about cut: $($c.Tag[0])" }
        }
    }
}
$c = $quality; if ($c) { $helpName.Text = $c.Tag[0]; $helpText.Text = $c.Tag[1] }
Save-Pages $tabs ''
# As Save and Play read the window (no choice was changed, so the game's files are not written).
$read = Get-Chosen
"settings read: $($read.Count), empty of a value: $((@($read.Keys | Where-Object { $null -eq $read[$_] }) -join ', '))"
"picks: Quality4 $($quality.SelectedItem.Value), Governor5 $($governorRow.SelectedItem.Value), DlssModel $($modelRow.SelectedItem.Value), FrameRate3 $($fps.SelectedItem.Value)"
# Every hardware profile, picked as a player does: each value must be one its row offers.
if ($script:hwRows) {
    "status: $($status.Text)"; "help: $($helpName.Text): $($helpText.Text)"
    $bad = 0
    foreach ($part in 'Gpu', 'Cpu') {
        $row = $script:hwRows[$part]; $start = $row.SelectedIndex
        for ($i = $row.Items.Count - 1; $i -ge 1; $i--) {
            $row.SelectedIndex = $i; $key = $row.Items[$i].Value
            if ($key -eq 'other') { continue }
            $want = $(if ($part -eq 'Gpu') { Get-SqGpuValues $key $script:hwScreen -ScreenWidth $script:hwWide } else { Get-SqCpuValues $key })
            foreach ($k in $want.Keys) { $t = $script:hwTargets[$k]; if ($t -and [string]$t.SelectedItem.Value -ne [string]$want[$k]) { $bad++; "profile $key, ${k}: row has '$($t.SelectedItem.Value)', want '$($want[$k])'" } }
        }
        $row.SelectedIndex = 0
        foreach ($k in $script:hwTargets.Keys) { if ($want.Contains($k) -and [string]$script:hwTargets[$k].SelectedItem.Value -ne $script:hwOwn[$k]) { $bad++; "own setting $k not put back" } }
        $row.SelectedIndex = $start
    }
    "hardware profiles: $bad wrong; screen $($script:hwScreen)"
}
if ($env:SQ_SHOTS_PC -eq '1') {
    $shotTimer = New-Object System.Windows.Forms.Timer; $shotTimer.Interval = 1500
    $shotTimer.Add_Tick({
        $w = @([System.Windows.Forms.Application]::OpenForms | Where-Object { $_.Text -eq 'Check my PC' })[0]
        if (-not $w -or -not $script:pcChecks) { return }
        $shotTimer.Stop()
        $b = New-Object System.Drawing.Bitmap($w.Width, $w.Height)
        $w.DrawToBitmap($b, (New-Object System.Drawing.Rectangle(0, 0, $w.Width, $w.Height)))
        $b.Save((Join-Path $env:SQ_SHOTS 'check-my-pc.png')); $b.Dispose(); $w.Close()
    })
    $shotTimer.Start(); Show-PcCheck
}
$form.Close()
return
'@
Swap '[void]$form.ShowDialog()' $shots
$env:SQ_SHOTS = (Resolve-Path $Out).Path; $env:SQ_SHOTS_PC = $(if ($PcCheck) { '1' } else { '0' }); $env:SQ_SHOTS_BAR = $(if ($TitleBar) { '1' } else { '0' })
$copy = Join-Path (Split-Path $file) 'pages.shots.ps1'
[IO.File]::WriteAllText($copy, $src)
try { & $copy -Updated } finally { Remove-Item -LiteralPath $copy -Force }
