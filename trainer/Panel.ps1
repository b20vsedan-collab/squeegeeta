$script:catalog=Get-Content "$PSScriptRoot\Options.json" -Raw -Encoding UTF8 | ConvertFrom-Json
$script:initialValues=Read-Startup $home_ $script:catalog.fields
$script:trainerControls=@{}
$trainerPages=New-Object Windows.Forms.TabControl
$trainerPages.Dock='Fill'
$script:page.Controls.Add($trainerPages)
function Start-TrainerPage($title) {
    $script:page=New-Object Windows.Forms.TabPage
    $script:page.Text=$title
    $script:page.BackColor=$pageBack
    $script:page.AutoScroll=$true
    $script:colY=@(12,12)
    $script:col=0
    [void]$trainerPages.TabPages.Add($script:page)
}
Start-TrainerPage 'Setup and saves'
Add-Section 'Story mode' 'Off skips all mods and keeps using the trainer save.'
$trainerRow=Add-Choice 'Trainer' @((Item 'On - ViceMenu' '1'),(Item 'Off - no mods' '0')) $settings.TrainerMode 'First enabled Play downloads ViceHook.'
Add-Section 'Open in game' 'RB / R1 + D-pad Right or F4. D-pad moves and changes options. A / Cross selects. B / Circle goes back.'
Add-Section 'Story progress' 'Copy your regular progress into the trainer. The old trainer profile is backed up. Regular saves stay untouched.'
$copyButton=New-Object Windows.Forms.Button
$copyButton.Text='Copy regular progress'
$copyButton.Width=210
$copyButton.Height=28
Add-Row 'Refresh saves' $copyButton
$copyButton.Add_Click({
    try {
        if ([Windows.Forms.MessageBox]::Show('Back up the trainer profile and replace its progress with your regular saves?','Refresh trainer saves','YesNo','Question') -eq 'Yes') {
            $message=Copy-Progress $home_ (Join-Path $larpRoot 'data\7952987A')
            [void][Windows.Forms.MessageBox]::Show($message,'Trainer saves')
        }
    } catch { [void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'Could not refresh') }
})
Add-Section 'Before you play' 'Save keeps edits for the next enabled launch. Play saves and applies them. Close the game before editing.'
$resetTrainer=New-Object Windows.Forms.Button
$resetTrainer.Text='Restore defaults'
$resetTrainer.Width=210
$resetTrainer.Height=28
Add-Row 'Trainer options' $resetTrainer
$resetTrainer.Add_Click({
    foreach ($key in $script:trainerControls.Keys) {
        $script:trainerControls[$key].SelectedIndex=$script:catalog.fields.$key.default
    }
})
Add-Section 'Squeegeeta tools' 'ViceMenu > Lua mods > Squeegeeta. Custom settings are starting values. In-game changes last for this session.'
Add-Section 'Controller shortcuts' 'Highlight an action in ViceMenu and press Home to assign a hotkey. Y / Triangle marks spawn favourites.'
foreach ($category in $script:catalog.groups.PSObject.Properties) {
    Start-TrainerPage $category.Name
    foreach ($section in $category.Value.PSObject.Properties) {
        Add-Section $section.Name
        foreach ($key in $section.Value.Split(' ')) {
            $field=$script:catalog.fields.$key
            $choices=@(for ($index=0;$index -lt $field.options.Count;$index++) { Item $field.options[$index] ([string]$index) })
            $tip=switch ($key) {
                'wanted' {'Selects the level for the in-game Set wanted action.'}
                'model' {'Selects a vehicle for Spawn ahead. Use the action in game.'}
                'slot' {'Selects a save or return slot. Does not teleport on startup.'}
                'weather' {'Choose Keep this weather to hold your selection.'}
                'runRate' {'Enable Fast run to use this speed.'}
                'repair' {'Custom repair loop. Avoid enabling both auto repair options.'}
                'recording' {'Records speed and location. Toggle off in game to flush the final segment.'}
                'saveWarning' {'Available in ViceMenu 0.24 or later.'}
                default { "$($field.label) | Default $($field.options[$field.default])" }
            }
            $script:trainerControls[$key]=Add-Choice $field.label $choices ([string]$script:initialValues[$key]) $tip
        }
    }
}
Start-TrainerPage 'In-game actions'
$guide=New-Object Windows.Forms.TextBox
$guide.Multiline=$true
$guide.ReadOnly=$true
$guide.ScrollBars='Vertical'
$guide.BackColor=$pageBack
$guide.BorderStyle='None'
$guide.Dock='Fill'
$guide.Text=([IO.File]::ReadAllText("$PSScriptRoot\Actions.txt") -replace '\r?\n',[Environment]::NewLine)
$script:page.Controls.Add($guide)
