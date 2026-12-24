param([switch]$CheckOnly,[switch]$NoUpdate,[switch]$Wasteland)
# (12-23, user: three launchers) -Wasteland (Wasteland.ps1) makes the Wasteland launcher from the same code: the
# Trainer's mods and data, its own save copy and settings, the empty city set at the engine. Without it, the Trainer
# (no zombie options).
$env:SQ_WASTELAND=$(if ($Wasteland) { '1' } else { '0' })
$ErrorActionPreference='Stop'
# (12-23) Run from the repository's trainer\ folder, so it updates with the launcher; an older installed copy outside
# the repository still finds the repository at its old place.
$repo=Split-Path -Parent $PSScriptRoot
if (!(Test-Path "$repo\scripts\Squeegeeta.ps1")) { $repo='D:\GTA6\Squeegeeta\squeegeeta' }
# (12-23, parity with the launcher) The latest of the branch at opening, as the launcher's own check does: git fetch
# with 15 s at most, a fast-forward only (local changes or a diverged branch are left alone), then this script again
# from the updated files. The note goes to the window's foot.
$env:SQ_TRAINER_UPDATE_NOTE=''
if (!$CheckOnly -and !$NoUpdate -and (Get-Command git -ErrorAction SilentlyContinue)) {
    $eap=$ErrorActionPreference; $ErrorActionPreference='Continue'
    try {
        $fetch=Start-Process -FilePath git -ArgumentList '-C',"`"$repo`"",'fetch','--quiet','origin','rtx3080-baseline' -WindowStyle Hidden -PassThru
        $null=$fetch.Handle
        if (!$fetch.WaitForExit(15000)) { try { $fetch.Kill() } catch { }; $env:SQ_TRAINER_UPDATE_NOTE='Update check timed out: playing the build here.' }
        elseif ($fetch.ExitCode) { $env:SQ_TRAINER_UPDATE_NOTE='Update check failed (offline?): playing the build here.' }
        elseif ([int](& git -C $repo rev-list --count 'HEAD..FETCH_HEAD' 2>$null) -gt 0) {
            $out=& git -C $repo merge --ff-only --quiet FETCH_HEAD 2>&1 | ForEach-Object { "$_" }
            if ($LASTEXITCODE -eq 0) { $ErrorActionPreference=$eap; & $PSCommandPath -NoUpdate -Wasteland:$Wasteland; return }
            $env:SQ_TRAINER_UPDATE_NOTE="Update not applied ($(($out | Select-Object -Last 1))): playing the build here."
        } else { $env:SQ_TRAINER_UPDATE_NOTE='Up to date.' }
    } catch { $env:SQ_TRAINER_UPDATE_NOTE="Update check failed: $($_.Exception.Message)" }
    finally { $ErrorActionPreference=$eap }
} elseif ($NoUpdate) { $env:SQ_TRAINER_UPDATE_NOTE='Updated to the latest build.' }
. "$repo\scripts\SetupCheck.ps1"
. "$PSScriptRoot\Runtime.ps1"
. "$PSScriptRoot\Profiles.ps1"
$game=Get-SqGameExe $repo
if (!$game) { throw 'No game found: pick game_scarlett_master.exe in the regular launcher (Check my PC) first.' }
Check-Game $game
$src=Get-Content "$repo\scripts\Squeegeeta.ps1" -Raw -Encoding UTF8
function Patch([string]$old,[string]$new) {
    if ([regex]::Matches($script:src,[regex]::Escape($old)).Count -ne 1) { throw "Launcher changed. Cannot safely locate $old" }
    $script:src=$script:src.Replace($old,$new)
}
Patch '$here = (Resolve-Path (Join-Path $PSScriptRoot ''..'')).Path' @"
`$here = '$repo'
. "`$PSScriptRoot\Runtime.ps1"
. "`$PSScriptRoot\Profiles.ps1"
"@
# The launcher's check module from the repository (the generated script runs from trainer\).
Patch ". (Join-Path `$PSScriptRoot 'SetupCheck.ps1')" ". (Join-Path `$here 'scripts\SetupCheck.ps1')"
# Its own settings, saves and mods: squeegeeta-data\trainer once moved there, else where they were.
Patch "`$home_ = Join-Path `$dataRoot 'launcher'" "`$home_ = `$(if (Test-Path (Join-Path `$dataRoot 'trainer')) { Join-Path `$dataRoot 'trainer' } else { Join-Path `$env:LOCALAPPDATA 'SqueegeetaTrainer' })"
# The optimized build's counts are the regular launcher's (one build for both).
Patch '$pgoDir = Join-Path $home_ ''pgo''' '$pgoDir = Join-Path $dataRoot ''launcher\pgo'''
Patch '$gameDir = Join-Path $larpRoot' '$gameDir = Join-Path $home_'
Patch '$cache = Join-Path $larpRoot ''cache''; $data = Join-Path $larpRoot ''data''' @'
$cache = Join-Path $larpRoot 'cache'; $data = Join-Path $home_ 'data'
        if ($s.TrainerMode -eq '1') {
            & $Say 'Preparing ViceHook and verifying files. First download may take a minute...'
            if (!$script:modPrefs.Wasteland -and $script:modPrefs.Weather -and $script:trainerControls.holdWeather.SelectedIndex -eq 1) {
                throw 'Turn off Keep this weather in Trainer > World before enabling dynamic weather.'
            }
            $engineExe = Prepare-Engine $home_ $larpExe $game $script:modPrefs
            Run-ModSetup $false
            Set-WastelandSession $home_ $false
            Apply-Startup $home_ $script:catalog.fields
            if ($script:modPrefs.Wasteland) {
                Set-WastelandSession $home_ $true
                $data="$home_\wasteland\data"
                if (!(Test-Path "$data\7952987A\saves")) { [void](Copy-Progress "$home_\wasteland" "$home_\data\7952987A") }
            }
        }
        Set-SessionFiles (Join-Path $larpRoot 'data\7952987A') (Join-Path $data '7952987A') ($null -ne $script:storyNow) `
            (Test-LighterSession $s $script:modPrefs ($env:SQ_WASTELAND -eq '1'))
'@
Patch 'function Start-Game($s, [scriptblock]$Say) {' @'
function Start-Game($s, [scriptblock]$Say) {
    if ($s.Engine2 -ne 'squeegeeta' -or $s.Pgo3 -eq 'train') { throw 'Use Squeegeeta without PGO training for this profile.' }
    if (!(Test-Path "$home_\data\7952987A\saves")) { throw 'Trainer data missing' }
    # (12-23, user) Graphics for the session: story mode's (12-24), lighter with mods on (input lag back), the empty
    # city for Wasteland.
    # For this launch only: Save-Settings writes the player's own values back (below).
    $script:profileSession = $s
    $script:profileKeep = @{}
    $script:storyNow = $(if ($script:modPrefs.StoryGraphics -ne $false) { Get-StorySettings (Join-Path $dataRoot 'launcher\settings.json') $s $defaults } else { $null })
    $over = Get-SessionGraphics $s $script:modPrefs ($env:SQ_WASTELAND -eq '1') $script:storyNow
    foreach ($k in $over.Keys) { $script:profileKeep[$k] = $s[$k]; $s[$k] = $over[$k] }
    if ($over.Count) { & $Say ('Session graphics: ' + (($over.Keys | Sort-Object | ForEach-Object { $_ } | Where-Object { $_ -ne 'PictureWritten' } | ForEach-Object { "$_ $($over[$_])" }) -join ', ')) }
'@
Patch '    ([pscustomobject]$s) | ConvertTo-Json | Set-Content -LiteralPath $settingsFile -Encoding UTF8' @'
    $out = [ordered]@{}
    foreach ($k in $s.Keys) { $out[$k] = $(if ([object]::ReferenceEquals($s, $script:profileSession) -and $script:profileKeep.Contains($k)) { $script:profileKeep[$k] } else { $s[$k] }) }
    ([pscustomobject]$out) | ConvertTo-Json | Set-Content -LiteralPath $settingsFile -Encoding UTF8
'@
Patch '        LARP_DATA_DIR = $data' @'
        LARP_DATA_DIR = $data
        LARP_NO_MODS = $(if ($s.TrainerMode -eq '1') {'0'} else {'1'})
'@
# (12-23, user) No FPS counter in the Trainer unless chosen: F9 still brings it up in game.
Patch "Overlay = 'mini'" "Overlay = 'off'"
Patch '$defaults = [ordered]@{' @'
$defaults = [ordered]@{
    TrainerMode = '1'
'@
if ($Wasteland) {
    Patch '$form.Text = ''SqueeGTA VI | Story mode''' '$form.Text = ''SqueeGTA VI Wasteland | Its own save'''
    Patch "Add-Button 'Play' 15 -Primary {" "Add-Button 'Wasteland' 15 -Primary {"
    Patch "`$settingsFile = Join-Path `$home_ 'settings.json'" "`$settingsFile = Join-Path `$home_ 'wasteland-settings.json'"
} else {
    Patch '$form.Text = ''SqueeGTA VI | Story mode''' '$form.Text = ''SqueeGTA VI Trainer | Its own saves'''
}
Patch "New-Page 'Picture'" @'
New-Page 'Trainer'
. "$PSScriptRoot\Panel.ps1"
if ($env:SQ_WASTELAND -eq '1') {
    # The Trainer tab's Wasteland settings (safehouses, where a session starts), a Wasteland tab with the mode's own
    # settings, and the mods on their own tab beside it.
    . "$PSScriptRoot\WastelandTrainer.ps1"
    New-Page 'Wasteland'
    . "$PSScriptRoot\WastelandPanel.ps1"
}
New-Page 'Mods'
. "$PSScriptRoot\ModPanel.ps1"
New-Page 'Picture'
if ($script:modPrefs.StoryGraphics -ne $false) {
    Add-Section 'Using story mode''s graphics' 'Play here takes the Picture and Quality choices of the SqueeGTA VI launcher. To use the ones on these tabs, set Graphics from to Its own on the Mods tab.'
}
'@
Patch '$s.Engine2 = $engine.SelectedItem.Value' @'
$s.Engine2 = $engine.SelectedItem.Value
    $s.TrainerMode = $trainerRow.SelectedItem.Value
'@
Patch '        $script:run = Start-Game $s $say' @'
        Save-Startup
        Save-ModChoices
        if (Get-Command Save-WastelandChoices -ErrorAction SilentlyContinue) { Save-WastelandChoices }
        $script:run = Start-Game $s $say
'@
Patch 'Save-Settings (Get-Chosen); & $say "Saved to $settingsFile"' 'try { Save-Startup; Save-ModChoices; if (Get-Command Save-WastelandChoices -ErrorAction SilentlyContinue) { Save-WastelandChoices }; Save-Settings (Get-Chosen); & $say "Settings saved for next launch." } catch { & $say $_.Exception.Message }'
# Update + reload as in the launcher (it reopens the Trainer, which regenerates from the updated launcher), and the
# Trainer's own folder beside it.
# (12-23, user) Tabs: the Trainer opens on Trainer, then Mods, then Engine (the launcher's Play page, renamed: it holds
# the engine's choices); Wasteland opens on Wasteland, then Trainer and Engine, with no Mods tab (the Trainer sets the
# mods up; Wasteland uses them).
Patch '[void]$form.ShowDialog()' @'
Add-Button 'Trainer files' 675 { Start-Process explorer.exe -ArgumentList ('"'+$home_+'"') }
# (Rebuilt in order, not TabPages.Insert: before the window is shown, Insert drops the page; 12-23 every moved tab was
# gone.)
$all = @($tabs.TabPages)
foreach ($pg in $all) { if ($pg.Text -eq 'Play') { $pg.Text = 'Engine' } }
$first = $(if ($env:SQ_WASTELAND -eq '1') { @('Wasteland','Mods','Trainer','Engine') } else { @('Trainer','Mods','Engine') })
$ordered = @()
foreach ($name in $first) { $ordered += @($all | Where-Object { $_.Text -eq $name }) }
$ordered += @($all | Where-Object { $first -notcontains $_.Text })
$tabs.TabPages.Clear()
$tabs.TabPages.AddRange([Windows.Forms.TabPage[]]$ordered)
$tabs.SelectedIndex = 0
Set-SqSkin $form
[void]$form.ShowDialog()
'@
# (One line, so a checkout with CRLF line ends matches too.)
Patch "    & `$PSCommandPath -Updated" "    & (Join-Path `$PSScriptRoot 'Trainer.ps1') -NoUpdate -Wasteland:(`$env:SQ_WASTELAND -eq '1')"
Patch "`$script:updateNote = 'Updated to the latest build.'" "`$script:updateNote = `$env:SQ_TRAINER_UPDATE_NOTE"
if (!$src.Contains('New-SqueegeetaShortcuts') -and $src.Contains("'Squeegeeta.lnk'")) {
    Patch "'Squeegeeta.lnk'" "'Squeegeeta Trainer.lnk'"
}
$src=$src.Replace('A "Squeegeeta" shortcut','A "Squeegeeta Trainer" shortcut')
$src=$src.Replace(' -File `"$PSCommandPath`""',' -File `"$PSScriptRoot\Trainer.ps1`""')
$errors=$null
[void][Management.Automation.Language.Parser]::ParseInput($src,[ref]$null,[ref]$errors)
if ($errors) { throw ($errors | Out-String) }
if ($CheckOnly) { Write-Host 'Game, launcher anchors and generated PowerShell syntax passed.'; return }
# The one data folder (squeegeeta-data beside the repository) once the launcher has moved things there, else the old.
$dataRoot=Get-SqDataRoot $repo
function Pick-Folder($new,$old) { if (Test-Path -LiteralPath $new) { $new } else { $old } }
$root=Pick-Folder "$dataRoot\trainer" (Join-Path $env:LOCALAPPDATA 'SqueegeetaTrainer')
$original=Join-Path (Pick-Folder "$dataRoot\larp" (Join-Path $env:LOCALAPPDATA 'squeegeeta-test\larp')) 'data\7952987A'
$launcherHome=Pick-Folder "$dataRoot\launcher" (Join-Path $env:LOCALAPPDATA 'squeegeeta')
if (!(Test-Path "$root\data\7952987A\saves")) { [void](Copy-Progress $root $original) }
if (!(Test-Path "$root\settings.json")) {
    Copy-Item "$launcherHome\settings.json" "$root\settings.json"
    # The launcher's settings, but the Trainer starts with its FPS counter off.
    try {
        $first = Get-Content "$root\settings.json" -Raw -Encoding UTF8 | ConvertFrom-Json
        $first | Add-Member -NotePropertyName Overlay -NotePropertyValue 'off' -Force
        Set-Content -LiteralPath "$root\settings.json" -Value ($first | ConvertTo-Json -Depth 10) -Encoding UTF8
    } catch { }
}
# Wasteland's own settings start as the Trainer's.
if ($Wasteland -and !(Test-Path "$root\wasteland-settings.json")) { Copy-Item "$root\settings.json" "$root\wasteland-settings.json" }
Copy-Item "$repo\scripts\launcher-menu.json" $PSScriptRoot -Force
$path=$(if ($Wasteland) { "$PSScriptRoot\Wasteland.generated.ps1" } else { "$PSScriptRoot\Trainer.generated.ps1" })
Set-Content -LiteralPath $path -Value $src -Encoding UTF8
& $path -Updated

