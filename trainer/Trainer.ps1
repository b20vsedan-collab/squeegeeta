param([switch]$CheckOnly)
$ErrorActionPreference='Stop'
$repo='D:\GTA6\Squeegeeta\squeegeeta'
. "$PSScriptRoot\Runtime.ps1"
. "$PSScriptRoot\Profiles.ps1"
Check-Game 'D:\GTA6\game_scarlett_master.exe'
$src=Get-Content "$repo\scripts\Squeegeeta.ps1" -Raw -Encoding UTF8
function Patch([string]$old,[string]$new) {
    if ([regex]::Matches($script:src,[regex]::Escape($old)).Count -ne 1) { throw "Launcher changed. Cannot safely locate $old" }
    $script:src=$script:src.Replace($old,$new)
}
Patch '$here = (Resolve-Path (Join-Path $PSScriptRoot ''..'')).Path' @'
$here = 'D:\GTA6\Squeegeeta\squeegeeta'
. "$PSScriptRoot\Runtime.ps1"
. "$PSScriptRoot\Profiles.ps1"
'@
Patch '$home_ = Join-Path $env:LOCALAPPDATA ''squeegeeta''' '$home_ = Join-Path $env:LOCALAPPDATA ''SqueegeetaTrainer'''
Patch '$pgoDir = Join-Path $home_ ''pgo''' '$pgoDir = Join-Path $env:LOCALAPPDATA ''squeegeeta\pgo'''
Patch '$gameDir = Join-Path $larpRoot' '$gameDir = Join-Path $home_'
Patch '$cache = Join-Path $larpRoot ''cache''; $data = Join-Path $larpRoot ''data''' @'
$cache = Join-Path $larpRoot 'cache'; $data = Join-Path $home_ 'data'
        if ($s.TrainerMode -eq '1') {
            & $Say 'Preparing ViceHook and verifying files. First download may take a minute...'
            if (!$script:modPrefs.Zombies -and $script:modPrefs.Weather -and $script:trainerControls.holdWeather.SelectedIndex -eq 1) {
                throw 'Turn off Keep this weather in Trainer > World before enabling dynamic weather.'
            }
            $engineExe = Prepare-Engine $home_ $larpExe $game $script:modPrefs
            Run-ModSetup $false
            if ($script:modPrefs.Zombies) {
                $data="$home_\undead\data"
                if (!(Test-Path "$data\7952987A\saves")) { [void](Copy-Progress "$home_\undead" "$home_\data\7952987A") }
            } else { Apply-Startup $home_ $script:catalog.fields }
        }
'@
Patch 'function Start-Game($s, [scriptblock]$Say) {' @'
function Start-Game($s, [scriptblock]$Say) {
    if ($s.Engine2 -ne 'squeegeeta' -or $s.Pgo3 -eq 'train') { throw 'Use Squeegeeta without PGO training for this profile.' }
    if (!(Test-Path "$home_\data\7952987A\saves")) { throw 'Trainer data missing' }
'@
Patch '        LARP_DATA_DIR = $data' @'
        LARP_DATA_DIR = $data
        LARP_NO_MODS = $(if ($s.TrainerMode -eq '1') {'0'} else {'1'})
'@
Patch '$defaults = [ordered]@{' @'
$defaults = [ordered]@{
    TrainerMode = '1'
'@
Patch '$form.Text = ''SqueeGTA IV''' '$form.Text = ''Squeegeeta Trainer 0.3 | Separate story saves'''
Patch "New-Page 'Picture'" @'
New-Page 'Trainer'
. "$PSScriptRoot\Panel.ps1"
. "$PSScriptRoot\ModPanel.ps1"
New-Page 'Picture'
'@
Patch '$s.Engine2 = $engine.SelectedItem.Value' @'
$s.Engine2 = $engine.SelectedItem.Value
    $s.TrainerMode = $trainerRow.SelectedItem.Value
'@
Patch '        $script:run = Start-Game $s $say' @'
        Save-Startup
        Save-ModChoices
        $script:run = Start-Game $s $say
'@
Patch 'Save-Settings (Get-Chosen); & $say "Saved to $settingsFile"' 'try { Save-Startup; Save-ModChoices; Save-Settings (Get-Chosen); & $say "Trainer settings saved for next launch." } catch { & $say $_.Exception.Message }'
$start=$src.IndexOf("Add-Button 'Update + reload' 455 {")
$end=$src.IndexOf("`n}",$start)
if ($start -lt 0 -or $end -le $start) { throw 'Cannot locate update control' }
$src=$src.Remove($start,$end+2-$start).Insert($start,'Add-Button ''Trainer files'' 455 { Start-Process explorer.exe -ArgumentList (''"''+$home_+''"'') }')
if (!$src.Contains('New-SqueegeetaShortcuts')) {
    Patch "'Squeegeeta.lnk'" "'Squeegeeta Trainer.lnk'"
}
$src=$src.Replace('Updated to the latest build.','Trainer uses the local build.').Replace('A "Squeegeeta" shortcut','A "Squeegeeta Trainer" shortcut')
$src=$src.Replace(' -File `"$PSCommandPath`""',' -File `"$PSScriptRoot\Trainer.ps1`""')
$errors=$null
[void][Management.Automation.Language.Parser]::ParseInput($src,[ref]$null,[ref]$errors)
if ($errors) { throw ($errors | Out-String) }
if ($CheckOnly) { Write-Host 'Game, launcher anchors and generated PowerShell syntax passed.'; return }
$root=Join-Path $env:LOCALAPPDATA 'SqueegeetaTrainer'
$original=Join-Path $env:LOCALAPPDATA 'squeegeeta-test\larp\data\7952987A'
if (!(Test-Path "$root\data\7952987A\saves")) { [void](Copy-Progress $root $original) }
if (!(Test-Path "$root\settings.json")) { Copy-Item "$env:LOCALAPPDATA\squeegeeta\settings.json" "$root\settings.json" }
Copy-Item "$repo\scripts\launcher-menu.json" $PSScriptRoot -Force
$path="$PSScriptRoot\Trainer.generated.ps1"
Set-Content -LiteralPath $path -Value $src -Encoding UTF8
& $path -Updated

