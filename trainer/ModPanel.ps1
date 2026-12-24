$script:modRows=@{}
$script:modLabels=@{}
# (12-23) Wasteland keeps its own mod choices (wasteland-mods.json), first the Trainer's with Persistent Cars off (its
# kept cars would wait beside you); the Trainer's mods.json is not touched by it.
$script:modsFile=$(if ($env:SQ_WASTELAND -eq '1') { "$home_\wasteland-mods.json" } else { "$home_\mods.json" })
if ($env:SQ_WASTELAND -eq '1' -and !(Test-Path $script:modsFile)) {
    $first=Read-ObjectFile "$home_\mods.json"
    $first.Cars=$false
    Write-ProfileText $script:modsFile ($first|ConvertTo-Json)
}
$script:modPrefs=Read-ObjectFile $script:modsFile
# (12-23) Zombie mode is gone from the Trainer; Wasteland is its own launcher (Wasteland.ps1).
$script:modPrefs.Zombies=$false
$script:modPrefs.Wasteland=($env:SQ_WASTELAND -eq '1')
function Add-ModRow($key,$title,$note) {
    $v=if ($script:modPrefs[$key]) {'1'} else {'0'}
    $script:modRows[$key]=Add-Choice $title @((Item 'Off' '0'),(Item 'On' '1')) $v $note
    $label=New-Object Windows.Forms.Label
    $label.Width=210
    $label.ForeColor=$muted
    $label.Text='Not installed'
    Add-Row 'Installed version' $label $note
    $script:modLabels[$key]=$label
}
function Show-ModVersions {
    foreach ($id in $script:modLabels.Keys) {
        $rec=Read-ObjectFile "$home_\packages\$id\installed.json"
        $script:modLabels[$id].Text=if ($rec.version) { $rec.version } else { 'Not installed' }
    }
}
function Save-ModChoices {
    foreach ($id in $script:modRows.Keys) {
        $script:modPrefs[$id]=$script:modRows[$id].SelectedItem.Value -eq '1'
    }
    Write-ProfileText $script:modsFile ($script:modPrefs|ConvertTo-Json)
}
function Run-ModSetup([bool]$refresh) {
    $script:modMessage.Text='Checking packages...'
    $shared=[hashtable]::Synchronized(@{message='Checking packages...'})
    $worker=[PowerShell]::Create()
    $form.Enabled=$false
    try {
        [void]$worker.AddScript({
            param($dir,$root,$prefs,$refresh,$shared)
            $ErrorActionPreference='Stop'
            . "$dir\Profiles.ps1"
            . "$dir\Mods.ps1"
            Sync-Mods $root $prefs $refresh { param($msg) $shared.message=$msg }
        }).AddArgument($PSScriptRoot).AddArgument($home_).AddArgument($script:modPrefs).AddArgument($refresh).AddArgument($shared)
        $task=$worker.BeginInvoke()
        while (!$task.IsCompleted) {
            $script:modMessage.Text=$shared.message
            & $say $shared.message
            Start-Sleep -Milliseconds 125
        }
        [void]$worker.EndInvoke($task)
        if ($worker.HadErrors) { throw $worker.Streams.Error[0] }
        $script:modMessage.Text='Ready for next launch'
        # (12-23) Vice Living's phone apps are drawn with WebView2: without it they stay dark, with nothing said.
        if ($script:modPrefs.Living -and !(Test-WebView2)) {
            $script:modMessage.Text='Phone apps need WebView2'
            $answer=[Windows.Forms.MessageBox]::Show('Vice Living''s phone apps need Microsoft Edge WebView2, which this PC does not have. Open its download page now?','Vice Living','YesNo','Information')
            if ($answer -eq 'Yes') { Start-Process 'https://developer.microsoft.com/microsoft-edge/webview2/' }
        }
    } catch {
        $script:modMessage.Text='Setup failed'
        [IO.File]::WriteAllText("$home_\mod-error.txt",$_.Exception.Message)
        throw
    } finally {
        $worker.Dispose()
        $form.Enabled=$true
        Show-ModVersions
    }
}
Add-Section 'City life' 'Vice Living adds phone apps via VISE. Open the phone with D-pad Up. Use F2 for parking slots and saved vehicles.'
Add-ModRow Living 'Vice Living' 'Requires VISE and WebView2 (checked at setup). If phone apps stay dark, your antivirus may have stopped ViceLivingPhone.exe: Check my PC names the exceptions.'
Add-ModRow Cars 'Persistent Cars' 'Use F2. Avoid storing the same car in two garages.'
Add-Section 'World and camera' 'F12 or RB + Left for weather. F1 or LB + Right for free camera. ViceMenu keeps RB + Right.'
Add-ModRow Weather 'Weather and seasons' 'Turn off Keep this weather on the Trainer World tab.'
Add-ModRow Camera 'Simple Camera' 'Built on first use with Visual Studio C++ tools. Pinned build with remapped controller shortcut.'
Add-Section 'Graphics' 'Story mode: every Play uses the settings and keyboard keys of the SqueeGTA VI launcher, so all three stay the same.'
$script:modRows['StoryGraphics']=Add-Choice 'Graphics from' @((Item 'Story mode (recommended)' '1'),(Item 'Its own' '0')) $(if ($script:modPrefs['StoryGraphics'] -eq $false) {'0'} else {'1'}) 'Its own: the Picture and Quality tabs here.'
if ($env:SQ_WASTELAND -ne '1') {
Add-Section 'Graphics with mods' 'Mods add work on the game''s own threads. Lighter takes some of it back for that session: upscaler Quality, crowds and traffic 70 %, game detail Lighter, reflections and lamp shadows at the game''s own quality. Your saved settings stay as they are.'
$script:modRows['Lighter']=Add-Choice 'With mods on' @((Item 'Lighter (recommended)' '1'),(Item 'Story-mode settings' '0')) $(if ($script:modPrefs['Lighter'] -eq $false) {'0'} else {'1'}) 'Lighter means less input lag. With no mods on, your story-mode settings are always used.'
}
if ($env:SQ_WASTELAND -eq '1') { Add-Section 'Mods in Wasteland' 'The ones you want on in Wasteland; they install as in the Trainer. Graphics are always the lighter mods profile, with the city empty at the engine.' }
Add-Section 'Manage packages' 'Save keeps your choices. Play installs missing packages. Update checks enabled releases. Camera stays pinned.'
$modInstall=New-Object Windows.Forms.Button
$modInstall.Text='Install / update enabled'
$modInstall.Width=214
$modInstall.Height=29
Add-Row 'GitHub releases' $modInstall
$modRemove=New-Object Windows.Forms.Button
$modRemove.Text='Uninstall mods'
$modRemove.Width=214
$modRemove.Height=29
Add-Row 'Start over' $modRemove 'Removes every installed mod and download, as on a new PC. Saves, Trainer settings and the ViceMenu trainer stay; mod data (homes, garages, seasons) moves to backups.'
$modGuide=New-Object Windows.Forms.Button
$modGuide.Text='How to use the mods'
$modGuide.Width=214
$modGuide.Height=29
$modGuide.Add_Click({ Start-Process notepad.exe -ArgumentList ('"'+(Join-Path $PSScriptRoot 'MODS.md')+'"') })
Add-Row 'In game' $modGuide 'Keys, controller buttons and what each mod does (trainer\MODS.md).'
$script:modMessage=New-Object Windows.Forms.Label
$script:modMessage.Width=218
$script:modMessage.Text='Trainer must be on to play mods'
Add-Row 'Status' $script:modMessage
Add-Section 'Quick selection' 'City enables Living, Cars, Weather and Camera. Trainer only turns them all off. Press Save or Play to apply.'
$cityMods=New-Object Windows.Forms.Button
$cityMods.Text='City'
$cityMods.Width=210
$cityMods.Height=27
Add-Row 'Four mods' $cityMods
$cityMods.Add_Click({
    foreach ($id in 'Living','Cars','Weather','Camera') { $script:modRows[$id].SelectedIndex=1 }
})
$clearMods=New-Object Windows.Forms.Button
$clearMods.Text='Trainer only'
$clearMods.Width=210
$clearMods.Height=27
Add-Row 'Disable extras' $clearMods
$clearMods.Add_Click({ foreach ($id in 'Living','Cars','Weather','Camera') { $script:modRows[$id].SelectedIndex=0 } })
$modInstall.Add_Click({
    try {
        Save-ModChoices
        if (!(Test-Path "$home_\mods\bundle.json")) { Install-Menu $home_ }
        Run-ModSetup $true
        & $say 'Mod setup complete. Press Play to launch.'
    } catch { [void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'Mod setup failed') }
})
$modRemove.Add_Click({
    $answer=[Windows.Forms.MessageBox]::Show(("Remove every installed mod (Vice Living, Persistent Cars, Weather and seasons, Simple Camera, " +
        "Leonida Undead), VISE and all downloaded packages?`n`nYour saves, Trainer settings and the ViceMenu trainer stay. What the mods kept " +
        "(homes, garages, seasons) moves to the backups folder. Install / update enabled, or Play, installs them again from scratch."),
        'Uninstall mods','YesNo','Warning')
    if ($answer -ne 'Yes') { return }
    try {
        # (Mods.ps1 is loaded for the setup's worker only: here as well, for this.)
        . "$PSScriptRoot\Mods.ps1"
        $r=Remove-Mods $home_
        Show-ModVersions
        $script:modMessage.Text='Mods removed'
        & $say $(if ($r.Backup) { "Mods removed. Their data: $($r.Backup)" } else { 'Mods removed (nothing of theirs to keep).' })
    } catch { [void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'Uninstall mods') }
})
$script:modMessage.Text='Trainer must be on to play mods'
Show-ModVersions
