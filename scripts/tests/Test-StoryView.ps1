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
if ($help.Visible -or $script:sqTitles.Count -ne 11 -or $script:sqSession.SelectedIndex -ne 0) { throw 'Initial view' }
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
