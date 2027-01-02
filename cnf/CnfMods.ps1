<#
CNF Mods: the window. Installs, updates and switches mods and replacement cars for CNF 2.0. CNF itself still starts by its own launch.cmd, with
nothing in between. What it does is in CnfCore.ps1; the colours are SqueeGTA's (LauncherTheme.ps1).
-Shot <png>: draws the window into a picture and ends, for a look without a screen.
#>
param([string]$Shot)
. "$PSScriptRoot\CnfCore.ps1"
$theme = @("$PSScriptRoot\LauncherTheme.ps1", "$PSScriptRoot\..\scripts\LauncherTheme.ps1") | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
. $theme
[System.Windows.Forms.Application]::EnableVisualStyles()
$script:s = Get-CmSettings
$first = -not (Test-Path -LiteralPath "$script:cmData\settings.json")
if ($first) { $script:s.On = @('Vise', 'Homestead', 'BetterGps', 'TrueKeys', 'RealStuntz', 'Dashboard', 'Spotify'); $script:s.Cars = @(Get-CmSqueegtaPicks $script:s) }
$script:busy = $false; $script:news = @{}; $script:rows = @{}; $script:filling = $false

$form = New-Object System.Windows.Forms.Form
$form.Text = 'CNF MODS | mods and cars for CNF 2.0'; $form.Font = New-Object Drawing.Font('Segoe UI', 9.5); $form.ClientSize = New-Object Drawing.Size(880, 690)
$form.FormBorderStyle = 'FixedSingle'; $form.MaximizeBox = $false; $form.StartPosition = 'CenterScreen'; $form.AllowDrop = $true
Set-SqWindowSkin $form
function Add-CmWidget($parent, $type, $text, $x, $y, $w, $h) {
    $c = New-Object "System.Windows.Forms.$type"; $c.SetBounds($x, $y, $w, $h); $c.Text = $text; $c.ForeColor = [SqSkin]::Text
    if ($type -eq 'Label') { $c.UseMnemonic = $false; $c.TextAlign = 'MiddleLeft' }
    $parent.Controls.Add($c); return $c
}
$header = New-Object SqHeader; $form.Controls.Add($header)
$all = Add-CmWidget $form CheckBox '' 16 60 180 36; $all.Appearance = 'Button'; $all.FlatStyle = 'Flat'; $all.TextAlign = 'MiddleCenter'; $all.Font = New-Object Drawing.Font('Segoe UI', 10.5, [Drawing.FontStyle]::Bold)
$where = Add-CmWidget $form Label '' 210 60 430 36; $where.ForeColor = [SqSkin]::Muted
$find = Add-CmWidget $form Button 'Find CNF' 650 62 100 32
$play = Add-CmWidget $form Button 'Play CNF' 760 62 104 32; $play.Tag = 'primary'
$tabs = New-Object SqTabs; $tabs.SetBounds(12, 106, 856, 500); $tabs.ItemSize = New-Object Drawing.Size(120, 32); $tabs.SizeMode = 'Fixed'; $form.Controls.Add($tabs)
$pages = @{}; foreach ($n in 'Mods', 'Cars', 'Extras') { $p = New-Object System.Windows.Forms.TabPage $n; $p.AutoScroll = $true; $tabs.TabPages.Add($p); $pages[$n] = $p }
$status = Add-CmWidget $form Label '' 16 612 690 66; $status.ForeColor = [SqSkin]::Teal
$check = Add-CmWidget $form Button 'Check for updates' 720 626 144 34

function Say-Cm([string]$text, [bool]$bad) { $status.ForeColor = $(if ($bad) { [Drawing.Color]::FromArgb(255, 112, 128) } else { [SqSkin]::Teal }); $status.Text = $text }

# Work runs beside the window, so that it never stands still. $Do gets the settings and tells how far it is with $Say.
function Start-Cm([string]$Do, $With, [scriptblock]$Then) {
    if ($script:busy) { return }
    $script:busy = $true; $tabs.Enabled = $false; $all.Enabled = $false; $check.Enabled = $false; $play.Enabled = $false; $find.Enabled = $false
    $shared = [hashtable]::Synchronized(@{ Say = 'Working...' }); $script:shared = $shared; $script:then = $Then
    $script:worker = [PowerShell]::Create()
    [void]$script:worker.AddScript({ param($core, $do, $settings, $with, $shared)
        . $core
        $say = { param($t) $shared.Say = $t }.GetNewClosure()
        & ([scriptblock]::Create($do)) $settings $with $say
    }).AddArgument("$PSScriptRoot\CnfCore.ps1").AddArgument($Do).AddArgument($script:s).AddArgument($With).AddArgument($shared)
    $script:run = $script:worker.BeginInvoke(); $timer.Start()
}
$timer = New-Object System.Windows.Forms.Timer; $timer.Interval = 150
$timer.Add_Tick({
    if (-not $script:run.IsCompleted) { if ($status.Text -ne $script:shared.Say) { Say-Cm $script:shared.Say } ; return }
    $timer.Stop(); $wrong = ''; $out = $null
    try { $out = $script:worker.EndInvoke($script:run) } catch { $e = $_.Exception; while ($e.InnerException) { $e = $e.InnerException }; $wrong = $e.Message }
    $script:worker.Dispose(); $script:busy = $false
    $tabs.Enabled = $true; $all.Enabled = $true; $check.Enabled = $true; $play.Enabled = $true; $find.Enabled = $true
    & $script:then $out $wrong
    Show-Cm
})
# A switch was moved: kept, and put in place at once. When that fails everything goes back to how it was.
function Use-CmSwitch([scriptblock]$Change, [string]$Done) {
    if ($script:filling) { return }
    if ($script:busy) { Show-Cm; return }
    if (Test-CmRunning) { Say-Cm 'CNF is running. Close the game first, then change mods.' $true; Show-Cm; return }
    $script:before = @{ All = $script:s.All; On = @($script:s.On); Cars = @($script:s.Cars); Touchpad = $script:s.Touchpad }; $script:done = $Done
    & $Change
    Start-Cm 'param($s, $with, $say) Set-CmSession $s $say; Save-CmSettings $s' $null {
        param($out, $wrong)
        if ($wrong) { foreach ($k in $script:before.Keys) { $script:s[$k] = $script:before[$k] }; Say-Cm $wrong $true } else { Say-Cm $script:done }
    }
}

function Add-CmRow($page, [string]$key, [int]$y, [string]$title, [string]$text, [scriptblock]$flip) {
    $r = @{}
    $r.Switch = Add-CmWidget $page CheckBox '' 14 ($y + 8) 62 30; $r.Switch.Appearance = 'Button'; $r.Switch.FlatStyle = 'Flat'; $r.Switch.TextAlign = 'MiddleCenter'; $r.Switch.Tag = $key
    $r.Title = Add-CmWidget $page Label $title 90 ($y + 2) 300 22; $r.Title.Font = New-Object Drawing.Font('Segoe UI', 10.5, [Drawing.FontStyle]::Bold)
    $r.State = Add-CmWidget $page Label '' 392 ($y + 2) 208 22; $r.State.ForeColor = [SqSkin]::Muted; $r.State.TextAlign = 'MiddleRight'
    $r.Text = Add-CmWidget $page Label $text 90 ($y + 23) 510 32; $r.Text.ForeColor = [SqSkin]::Muted; $r.Text.TextAlign = 'TopLeft'; $r.Text.Font = New-Object Drawing.Font('Segoe UI', 8.5)
    $r.Switch.Add_CheckedChanged($flip)
    $script:rows[$key] = $r; return $r
}
$flipMod = { $id = $this.Tag; $on = $this.Checked; $name = $script:rows[$id].Title.Text
    Use-CmSwitch { $script:s.On = @($script:s.On | Where-Object { $_ -ne $id }) + $(if ($on) { $id }) } "$name is $(if ($on) { 'on' } else { 'off' }). Start CNF as always." }
$flipCar = { $pick = $this.Tag; $on = $this.Checked; $name = $script:rows[$pick].Title.Text; $id = $pick.Split('=')[0]
    Use-CmSwitch { $script:s.Cars = @($script:s.Cars | Where-Object { $_.Split('=')[0] -ne $id }) + $(if ($on) { $pick }) } "$name is $(if ($on) { 'on' } else { 'off' }). The next start takes a bit longer once, while CNF fills its caches." }
$update = { $id = $this.Tag
    Start-Cm 'param($s, $with, $say) Assert-CmClosed; Install-CmMod $s $with $say; Set-CmSession $s $say' $id { param($out, $wrong) if ($wrong) { Say-Cm $wrong $true } else { $script:news.Remove($script:last); Say-Cm "$($script:cmMods[$script:last].Name) is up to date." } }; $script:last = $id }
$uninstall = { $id = $this.Tag; $name = $script:rows[$id].Title.Text
    if ([System.Windows.Forms.MessageBox]::Show($form, "Uninstall $name from CNF? Its settings stay. SqueeGTA is not touched.", 'CNF Mods', 'YesNo', 'Question') -ne 'Yes') { return }
    Start-Cm 'param($s, $with, $say) Uninstall-CmMod $s $with $say' $id { param($out, $wrong) $script:s = Get-CmSettings; if ($wrong) { Say-Cm $wrong $true } else { Say-Cm 'Uninstalled.' }; Build-CmMods } }

function Build-CmMods {
    $page = $pages.Mods; $page.SuspendLayout(); $page.AutoScrollPosition = New-Object Drawing.Point(0, 0)
    foreach ($c in @($page.Controls)) { $page.Controls.Remove($c); $c.Dispose() }
    $y = 6
    $list = @($script:cmMods.Keys | Where-Object { -not $script:cmMods[$_].Hidden } | ForEach-Object { @{ Id = $_; Name = $script:cmMods[$_].Name; Text = $script:cmMods[$_].Text } }) + @(Get-CmOwnMods | ForEach-Object { @{ Id = $_.Id; Name = $_.Name; Text = "Added by you: $($_.Note)." } })
    foreach ($m in $list) {
        $r = Add-CmRow $page $m.Id $y $m.Name $m.Text $flipMod
        $r.Update = Add-CmWidget $page Button 'Update' 612 ($y + 10) 92 30; $r.Update.Tag = $m.Id; $r.Update.Add_Click($update)
        $r.Gone = Add-CmWidget $page Button 'Uninstall' 712 ($y + 10) 100 30; $r.Gone.Tag = $m.Id; $r.Gone.Add_Click($uninstall)
        $y += 58
    }
    $note = Add-CmWidget $page Label 'To add another mod, drop its .zip, .dll, .asi or .luau anywhere on this window.' 90 ($y + 2) 560 34; $note.ForeColor = [SqSkin]::Orange
    $pick = Add-CmWidget $page Button 'Add a mod...' 690 ($y + 4) 122 30
    $pick.Add_Click({ $d = New-Object System.Windows.Forms.OpenFileDialog; $d.Filter = 'Mods|*.zip;*.dll;*.asi;*.luau'; if ($d.ShowDialog($form) -eq 'OK') { Add-CmOwn $d.FileName } })
    Set-SqSkin $page; $page.ResumeLayout()
}
function Build-CmCars {
    $page = $pages.Cars; foreach ($c in @($page.Controls)) { $page.Controls.Remove($c); $c.Dispose() }
    $y = 6; $cars = @(Get-CmCars $script:s)
    if (-not $cars) { $l = Add-CmWidget $page Label 'The replacement cars come from SqueeGTA on this PC, and it was not found.' 16 14 780 40; $l.ForeColor = [SqSkin]::Muted; return }
    foreach ($c in $cars) { $r = Add-CmRow $page $c.Pick $y $c.Name "In place of the $($c.Stock). In game you call it, buy it and drive it as that one." $flipCar; $r.Title.Width = 510; $y += 58 }
    $l = Add-CmWidget $page Label 'CNF has its own copy of the cars (about 5 GB). What you change here does not change SqueeGTA, and the other way round.' 90 ($y + 2) 700 34; $l.ForeColor = [SqSkin]::Muted
    Set-SqSkin $page
}
function Build-CmExtras {
    $page = $pages.Extras
    [void](Add-CmRow $page 'Touchpad' 6 'PS4 / PS5 touchpad button' 'CNF leaves out the touchpad''s click. With this it is the View button, as on the other launchers.' { $on = $this.Checked; Use-CmSwitch { $script:s.Touchpad = $on } "The touchpad button is $(if ($on) { 'on' } else { 'off' })." })
    $b = Add-CmWidget $page Button 'What loaded last time' 90 74 190 32; $b.Add_Click({ Show-CmText 'What loaded last time' (Get-CmReport $script:s) })
    $b = Add-CmWidget $page Button 'Save backups' 290 74 130 32; $b.Add_Click({ $d = "$script:cmData\save backups"; [void][IO.Directory]::CreateDirectory($d); Start-Process explorer.exe "`"$d`"" })
    $b = Add-CmWidget $page Button 'CNF''s folder' 430 74 130 32; $b.Add_Click({ if ($script:s.Cnf) { Start-Process explorer.exe "`"$($script:s.Cnf)`"" } })
    $script:appUpdate = Add-CmWidget $page Button 'Update this app' 570 74 150 32; $script:appUpdate.Add_Click({ Start-Cm 'param($s, $with, $say) Update-CmApp $say' $null { param($out, $wrong) if ($wrong) { Say-Cm $wrong $true } else { Start-Process -FilePath "$PSScriptRoot\CNF Mods.cmd" -WindowStyle Hidden; $form.Close() } } })
    $l = Add-CmWidget $page Label ("Your saves are copied before each change here (the newest ten are kept).`r`n`r`nCNF's own settings (F11 in game: picture, FOV, frame limit) and the game's menu settings are not touched.`r`n`r`nIf the game does not start: press the big button at the top so it says MODS OFF, and CNF is as you downloaded it. Then turn mods on one by one.") 90 120 700 150
    $l.ForeColor = [SqSkin]::Muted; $l.TextAlign = 'TopLeft'; Set-SqSkin $page
}
function Show-CmText([string]$title, [string]$text) {
    $f = New-Object System.Windows.Forms.Form; $f.Text = $title; $f.ClientSize = New-Object Drawing.Size(900, 560); $f.StartPosition = 'CenterParent'; $f.Font = $form.Font; Set-SqWindowSkin $f
    $t = New-Object System.Windows.Forms.TextBox; $t.Multiline = $true; $t.ReadOnly = $true; $t.ScrollBars = 'Both'; $t.WordWrap = $false; $t.Dock = 'Fill'; $t.BorderStyle = 'None'; $t.Font = New-Object Drawing.Font('Consolas', 9.5); $t.Text = $text
    $f.Controls.Add($t); Set-SqSkin $f; $t.Select(0, 0); [void]$f.ShowDialog($form); $f.Dispose()
}
function Set-CmSwitch($c, [bool]$on, [string]$yes, [string]$no) {
    $c.Checked = $on; $c.Text = $(if ($on) { $yes } else { $no }); $c.ForeColor = $(if ($on) { [Drawing.Color]::White } else { [SqSkin]::Muted })
    $c.BackColor = $(if ($on) { [SqSkin]::Play } else { [SqSkin]::Field }); $c.FlatAppearance.CheckedBackColor = [SqSkin]::Play; $c.FlatAppearance.MouseOverBackColor = $(if ($on) { [Drawing.Color]::FromArgb(232, 52, 134) } else { [SqSkin]::Hover }); $c.FlatAppearance.BorderColor = $(if ($on) { [SqSkin]::Pink } else { [SqSkin]::Border })
}
# The window as the settings have it.
function Show-Cm {
    $script:filling = $true
    try {
        Set-CmSwitch $all $script:s.All 'MODS ON' 'MODS OFF'
        $where.Text = $(if ($script:s.Cnf) { "$($script:s.Cnf)$(if (-not $script:s.All) { '   everything is out: CNF as downloaded' })" } else { 'CNF was not found. Press Find CNF and pick the folder with launch.cmd in it.' })
        $needed = @(Get-CmActive $script:s)
        foreach ($k in $script:rows.Keys) {
            $r = $script:rows[$k]
            if ($k -eq 'Touchpad') { Set-CmSwitch $r.Switch $script:s.Touchpad 'ON' 'OFF'; continue }
            if ($k -like '*=own.*') { Set-CmSwitch $r.Switch ($k -in $script:s.Cars) 'ON' 'OFF'; continue }
            $on = $k -in $script:s.On; $have = Get-CmInstalled $k; Set-CmSwitch $r.Switch $on 'ON' 'OFF'
            $r.State.Text = $(if (-not $have) { 'not installed yet' } elseif ($script:news[$k]) { "$($have.Shown)  >  $($script:news[$k])" } elseif (-not $on -and $k -in $needed) { "$($have.Shown), in use by others" } else { $have.Shown })
            $r.State.ForeColor = $(if ($script:news[$k]) { [SqSkin]::Orange } else { [SqSkin]::Muted })
            $r.Update.Visible = [bool]$script:news[$k]; $r.Gone.Visible = [bool]$have
        }
        $script:appUpdate.Visible = [bool]$script:news.App
    } finally { $script:filling = $false }
}
function Add-CmOwn([string]$path) {
    if ($script:busy) { return }
    if (Test-CmRunning) { Say-Cm 'CNF is running. Close the game first, then add mods.' $true; return }
    Start-Cm 'param($s, $with, $say) & $say "Adding it..."; $r = Install-CmOwn $s $with; $s.On = @($s.On | Where-Object { $_ -ne $r.Id }) + $r.Id; Set-CmSession $s $say; Save-CmSettings $s; $r.Note' $path {
        param($out, $wrong) if ($wrong) { $script:s = Get-CmSettings; Say-Cm $wrong $true } else { Say-Cm "Added and on. $(@($out)[-1])" }; Build-CmMods }
}
$form.Add_DragEnter({ if ($_.Data.GetDataPresent([System.Windows.Forms.DataFormats]::FileDrop)) { $_.Effect = 'Copy' } })
$form.Add_DragDrop({ $f = @($_.Data.GetData([System.Windows.Forms.DataFormats]::FileDrop)); if ($f.Count -gt 1) { Say-Cm 'One mod at a time, please.' $true } else { Add-CmOwn $f[0] } })
$all.Add_CheckedChanged({ $on = $this.Checked; Use-CmSwitch { $script:s.All = $on } $(if ($on) { 'Mods are on again, as you had them.' } else { 'Everything is out. CNF is as you downloaded it; your choices are kept.' }) })
$find.Add_Click({ $d = New-Object System.Windows.Forms.FolderBrowserDialog; $d.Description = 'The folder of CNF 2.0 (launch.cmd is in it)'
    if ($d.ShowDialog($form) -eq 'OK') { $p = $d.SelectedPath; if (-not (Test-CmCnf $p) -and (Test-CmCnf (Split-Path -Parent $p))) { $p = Split-Path -Parent $p }; if (Test-CmCnf $p) { $script:s.Cnf = $p; Save-CmSettings $script:s; Say-Cm 'Found.'; Show-Cm } else { Say-Cm 'There is no CNF in that folder.' $true } } })
$play.Add_Click({ if (Test-CmRunning) { Say-Cm 'CNF is already running.' $true } elseif ($script:s.Cnf) { Start-Process -FilePath "$($script:s.Cnf)\launch.cmd" -WorkingDirectory $script:s.Cnf; Say-Cm 'CNF is starting. This window can be closed.' } })
$check.Add_Click({ Start-Cm 'param($s, $with, $say) & $say "Looking for updates..."; Find-CmUpdates' $null { param($out, $wrong) $script:news = $(if ($out) { @($out)[-1] } else { @{} }); if ($wrong) { Say-Cm $wrong $true } elseif ($script:news.Count) { Say-Cm "$($script:news.Count) update$(if ($script:news.Count -gt 1) { 's' }) found. Press Update beside $(if ($script:news.Count -eq 1 -and $script:news.App) { 'this app on Extras' } else { 'each mod you want it for' })." } else { Say-Cm 'Everything is up to date.' } } })

Build-CmMods; Build-CmCars; Build-CmExtras
Set-SqSkin $form
Show-Cm
$placed = Test-Path -LiteralPath "$script:cmData\placed.json"
Say-Cm $(if (-not $placed) { 'Setting everything up the first time takes a few minutes (downloads, and 5 GB of cars).' } else { 'Move a switch and it is done. CNF has to be closed for that.' })
$form.Add_Shown({ if (-not $placed -and $script:s.Cnf -and -not $Shot) { $form.Activate(); Use-CmSwitch { } 'All set. Start CNF the way you always do.' } })
$form.Add_FormClosing({ if ($script:busy) { $_.Cancel = $true; Say-Cm 'Still working. Wait a moment, then close.' } })
if ($Shot) {
    $form.ShowInTaskbar = $false; $form.StartPosition = 'Manual'; $form.Location = New-Object Drawing.Point(-3000, -3000); $form.Show()
    foreach ($n in 0..2) { $tabs.SelectedIndex = $n; [System.Windows.Forms.Application]::DoEvents(); $b = New-Object Drawing.Bitmap($form.Width, $form.Height); $form.DrawToBitmap($b, (New-Object Drawing.Rectangle(0, 0, $form.Width, $form.Height))); $b.Save(($Shot -replace '\.png$', "-$n.png")); $b.Dispose() }
    $form.Close(); return
}
[void]$form.ShowDialog()
