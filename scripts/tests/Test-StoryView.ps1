# Offline smoke test. Runs the story UI off screen with disposable data. Never starts the engine.
param([switch]$WithLocalZip,[string]$Out)
$ErrorActionPreference='Stop'
$testRoot=Join-Path $env:TEMP ('story-view-'+[guid]::NewGuid())
$repo=(Resolve-Path "$PSScriptRoot\..\..").Path
$dir="$testRoot\repo\scripts"
[void][IO.Directory]::CreateDirectory($dir)
Copy-Item "$repo\scripts\*" $dir -Recurse
$file="$dir\Squeegeeta.ps1"
$src=[IO.File]::ReadAllText($file)
$src=$src.Replace('$moves = @(Get-SqLegacyMoves $here)','$moves = @()').Replace('$trainerLink = Join-Path ([Environment]::GetFolderPath(''Desktop''))','$trainerLink = Join-Path $env:TEMP')
$src=$src.Replace('$dataRoot = Get-SqDataRoot $here','$dataRoot = Join-Path $testRoot ''data''')
$verify=@'
$form.StartPosition='Manual'
$form.Location=New-Object Drawing.Point(-6500,0)
$form.ShowInTaskbar=$false
$form.Show()
$script:sqNewsSeen=$true   # (offline: no asking the mods' pages)
$tabs.SelectedTab=$script:sqModsPage
[Windows.Forms.Application]::DoEvents()
function Capture-ModPage($name) {
    if (!$Out) { return }
    [Windows.Forms.Application]::DoEvents()
    $image=New-Object Drawing.Bitmap($form.Width,$form.Height)
    $form.DrawToBitmap($image,(New-Object Drawing.Rectangle(0,0,$form.Width,$form.Height)))
    $image.Save((Join-Path $Out "$name.png"))
    $image.Dispose()
}
if ($help.Visible -or $script:sqTitles.Count -ne 12 -or $script:sqSession.SelectedIndex -ne 0) { throw 'Initial view' }
foreach ($id in $script:sqTitles.Keys) {
    $script:sqTitles[$id].PerformClick()
    if ($script:sqTitle.Text -ne $script:sqCards[$id][0]) { throw "Wrong help for $id" }
    $script:modSwitch[$id].SelectedIndex=1
    if ((Get-Chosen).$id -ne '1') { throw "Readback failed for $id" }
    $script:modSwitch[$id].SelectedIndex=0
}
$keys=@($script:sqCards.Keys)
if ([array]::IndexOf($keys,'SpotifyApp') -ne ([array]::IndexOf($keys,'CustomRadio') + 1)) { throw 'Spotify card order' }
$script:modSwitch.CustomRadio.SelectedIndex=1
$script:modSwitch.SpotifyApp.SelectedIndex=1
if ((Get-Chosen).CustomRadio -ne '0' -or (Get-Chosen).SpotifyApp -ne '1' -or $script:sqTitle.Text -ne 'Spotify App') { throw 'Spotify must turn Custom Radio off' }
$script:modSwitch.CustomRadio.SelectedIndex=1
if ((Get-Chosen).CustomRadio -ne '1' -or (Get-Chosen).SpotifyApp -ne '0') { throw 'Custom Radio must turn Spotify off' }
$script:modSwitch.CustomRadio.SelectedIndex=0
foreach ($id in 'CustomRadio','Homestead','RealFlorida','KneeDown','BetterGps','Emotes') { $script:modSwitch[$id].SelectedIndex=1 }
$script:sqTitles.CustomRadio.PerformClick()
if (!$script:sqMusic.Visible) { throw 'Music folder missing' }
$script:modSwitch.Wheelies.SelectedIndex=0; $script:modSwitch.StuntzMode.SelectedIndex=1
if ($script:modSwitch.StuntzMode.Enabled -or (Get-SqModsOn (Get-Chosen)) -contains 'StuntzMode') { throw 'StuntzMode without Twelve O''Clock' }
Capture-ModPage 'stuntz-needs'
$script:modSwitch.Wheelies.SelectedIndex=1
if (!$script:modSwitch.StuntzMode.Enabled -or (Get-SqModsOn (Get-Chosen)) -notcontains 'StuntzMode') { throw 'StuntzMode with Twelve O''Clock' }
$script:sqTitles.StuntzMode.PerformClick(); Capture-ModPage 'stuntz'; $script:sqTitles.CustomRadio.PerformClick()
Capture-ModPage 'story'
$script:modSwitch.RealStuntz.SelectedIndex=1
if ((Get-Chosen).Wheelies -ne '0' -or !$script:modSwitch.StuntzMode.Enabled -or (Get-SqModsOn (Get-Chosen)) -notcontains 'RealStuntz' -or (Get-SqModsOn (Get-Chosen)) -notcontains 'StuntzMode') { throw 'RealStuntz must turn Twelve O''Clock off and keep StuntzMode' }
$script:sqTitles.RealStuntz.PerformClick(); Capture-ModPage 'realstuntz'
$script:modSwitch.Wheelies.SelectedIndex=1
if ((Get-Chosen).RealStuntz -ne '0') { throw 'Twelve O''Clock must turn RealStuntz off' }
# An Update button stands in for "Installed" when a newer release is known, and is gone in the VISF view.
$keepTest=$script:sqMods.BetterGps.Test; $script:sqMods.BetterGps.Test={ $true }
$script:sqNews.BetterGps=[pscustomobject]@{Id='BetterGps';Version='99.1';Url='';Size=1;Sha='';Notes=''}
Show-SqModState
if (!$script:sqNewsButtons.BetterGps.Visible -or $script:sqBadges.BetterGps.Visible -or $script:sqNewsButtons.BetterGps.Text -ne 'Update 99.1') { throw 'Update button missing' }
if ($script:sqNewsButtons.Emotes.Visible -or $script:sqNewsButtons.Contains('KneeDown') -or $script:sqNewsButtons.Contains('Wheelies')) { throw 'Update button where none belongs' }
$script:sqTitles.BetterGps.PerformClick(); if ($script:sqBack.Visible) { throw 'Back button without an update' }
$script:sqGps.Updated='99.1'; Show-SqBack; if (!$script:sqBack.Visible -or $script:sqBack.Text -ne 'Back to 0.3.3') { throw 'Back button' }
Capture-ModPage 'update'
$script:sqMods.BetterGps.Test=$keepTest; $script:sqNews.Remove('BetterGps'); Show-SqModState
if ($script:sqNewsButtons.BetterGps.Visible -or !$script:sqBadges.BetterGps.Visible) { throw 'Update button stayed' }
$script:sqTitles.CustomRadio.PerformClick()
# Knee Down's settings: first person width without the mod, then the mod's own lines in both copies of a stand-in script.
$script:sqTitles.KneeDown.PerformClick()
if (!$script:sqTune.Visible -or $script:sqMusic.Visible) { throw 'Knee Down button' }
Capture-ModPage 'knee'
$script:kneeStage=Get-SqStage $modsHome
function Set-Pick($rows,$n,$v) { $c=$rows[$n][0]; $hit=$false; for ($i=0;$i -lt $c.Items.Count;$i++) { if ($c.Items[$i].Value -eq $v) { $c.SelectedIndex=$i; $hit=$true } }; if (!$hit) { throw "$n has no $v" } }
Show-SqKneeTune { param($f,$rows,$save,$reset)
    if ($rows.STRENGTH[0].Enabled -or $rows.FOV[0].SelectedItem.Value -ne '120') { throw 'Not installed: width only, at what Play starts with' }
    Set-Pick $rows FOV 100; & $save }
if ((Read-KeyFile $gameIni)['fov_first_vehicle'] -ne '100') { throw 'Width not written' }
Set-SqMotorcycleFovOnce $script:kneeStage (Split-Path (Split-Path $gameIni))
if ((Read-KeyFile $gameIni)['fov_first_vehicle'] -ne '100') { throw 'Play put its own width over the chosen one' }
$kept=Get-SqKneeFile $script:kneeStage; $live="$script:kneeStage\bin\scripts\bike_camera.luau"
$lua=@($script:sqKneeTune.Keys | ForEach-Object { "local $_ = $($script:sqKneeTune[$_][2]) -- note 9" }) -join "`n"
$lua=$lua -replace 'SPEED_WOBBLE = 0 ','SPEED_WOBBLE = 1.0 ' -replace 'LOOK_AHEAD = 0.45','LOOK_AHEAD = 0.44'
foreach ($k in $kept,$live) { [void][IO.Directory]::CreateDirectory((Split-Path $k)) }
[IO.File]::WriteAllText($kept,$lua); [IO.File]::WriteAllText($live,$lua+"`n-- session")
[IO.File]::SetLastWriteTimeUtc($live,[IO.File]::GetLastWriteTimeUtc($kept))
Show-SqKneeTune { param($f,$rows,$save,$reset)
    if ($rows.Count -ne $script:sqKneeTune.Count+1) { throw 'A setting has no row' }
    if ($rows.LOOK_AHEAD[0].SelectedItem.Value -ne '0.44' -or $rows.SPEED_WOBBLE[0].SelectedItem.Value -ne '0') { throw 'Values shown' }
    if ($Out) { $f.StartPosition='Manual'; $f.Location=New-Object Drawing.Point(-6500,0); $f.ShowInTaskbar=$false; $f.Show(); [Windows.Forms.Application]::DoEvents(); $i=New-Object Drawing.Bitmap($f.Width,$f.Height); $f.DrawToBitmap($i,(New-Object Drawing.Rectangle(0,0,$f.Width,$f.Height))); $i.Save((Join-Path $Out 'knee-settings.png')); $i.Dispose() }
    Set-Pick $rows REST_LOOK_DOWN 4; Set-Pick $rows FOV 110; & $save }
foreach ($k in $kept,$live) { $x=[IO.File]::ReadAllText($k); if (!$x.Contains('local REST_LOOK_DOWN = 4 -- note 9') -or !$x.Contains('SPEED_WOBBLE = 0 ') -or !$x.Contains('LOOK_AHEAD = 0.44')) { throw "Not written: $k" } }
if (![IO.File]::ReadAllText($live).EndsWith('-- session') -or [IO.File]::GetLastWriteTimeUtc($live) -ne [IO.File]::GetLastWriteTimeUtc($kept)) { throw 'Session copy or times' }
if ((Read-SqKneeTune $script:kneeStage).REST_LOOK_DOWN -ne '4' -or (Read-KeyFile $gameIni)['fov_first_vehicle'] -ne '110') { throw 'Readback' }
Show-SqKneeTune { param($f,$rows,$save,$reset) & $reset; & $save }
if ((Read-SqKneeTune $script:kneeStage).REST_LOOK_DOWN -ne '10' -or (Read-SqKneeTune $script:kneeStage).LOOK_AHEAD -ne '0.45' -or (Read-KeyFile $gameIni)['fov_first_vehicle'] -ne '120') { throw 'Reset' }
$script:sqSession.SelectedIndex=1
$s=Get-Chosen
if ($s.VisfSolo -ne '1' -or $script:modSwitch.CustomRadio.Enabled -or !$script:sqVisfBox.Visible) { throw 'VISF view' }
Save-Settings $s
if ((Read-Settings).VisfSolo -ne '1') { throw 'VISF setting lost' }
Capture-ModPage 'solo'
if ($WithLocalZip) {
    $stage=Get-SqStage $home_
    [void][IO.Directory]::CreateDirectory("$stage\bin")
    [IO.File]::WriteAllText("$stage\bin\xinput1_4.dll",'other')
    [void][IO.Directory]::CreateDirectory("$testRoot\dummy\D3D12")
    [IO.File]::WriteAllText("$testRoot\dummy\squeegta.exe",'stand-in')
    [void][IO.Directory]::CreateDirectory("$testRoot\data\7952987A\saves")
    [IO.File]::WriteAllText("$testRoot\data\7952987A\saves\test",'slot')
    $runner=Use-SqMods $s $home_ "$testRoot\dummy\squeegta.exe" 'test' "$testRoot\data" {param($message)}
    if ($runner -ne "$stage\visf-0133\bin\larp.exe" -or !(Test-SqVisf $stage)) { throw 'Wrong runner' }
    if ([IO.File]::ReadAllText("$stage\bin\xinput1_4.dll") -ne 'other') { throw 'Shared loader overwritten' }
    if (!(Get-ChildItem "$home_\save-backups" -Recurse -Filter test)) { throw 'Missing save backup' }
}
$script:sqReturn.PerformClick()
if ((Get-Chosen).CustomRadio -ne '1' -or !$script:modSwitch.CustomRadio.Enabled) { throw 'Selections lost' }
$script:sqCarsLink.PerformClick()
if ($tabs.SelectedTab.Text -ne 'Cars' -or !$help.Visible) { throw 'Cars navigation failed' }
$tabs.SelectedTab=$script:sqModsPage
$script:sqKeysLink.PerformClick()
if ($tabs.SelectedTab.Text -ne 'Controls') { throw 'Controls navigation failed' }
$form.Close()
Write-Host 'Story controls, save/readback, standalone switching and navigation passed.'
return
'@
if (!$src.Contains('[void]$form.ShowDialog()')) { throw 'Launcher changed' }
# (A question at start would open on the player's screen: the old CR-X V2 offer did, with this test's empty data folder.)
if ([IO.File]::ReadAllText("$dir\StoryMods.ps1") -match 'Install the local') { throw 'An install question at start' }
[IO.File]::WriteAllText($file,$src.Replace('[void]$form.ShowDialog()',$verify))
& $file -Updated
