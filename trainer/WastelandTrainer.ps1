# The Wasteland launcher's settings on the Trainer tab (dot-sourced after Panel.ps1, on that page): the mode's own
# places and what the trainer does in it. The Trainer's spawning and startup options above work in Wasteland as in the
# Trainer (F4 opens ViceMenu). Choices go to wasteland-mode.json with the Wasteland tab's (WastelandPanel.ps1).
$script:wlPrefs=Read-ObjectFile "$home_\wasteland-mode.json"
$script:wlRows=[ordered]@{}
function Add-WlChoice($key,$title,$items,$default,$note) {
    $current=if ($null -ne $script:wlPrefs[$key]) { [string]$script:wlPrefs[$key] } else { $default }
    $script:wlRows[$key]=Add-Choice $title $items $current $note
}
# The safehouses the mode keeps (main.lua's store, kept between sessions in wasteland\store.json).
function Get-WlStore { Read-ObjectFile "$home_\wasteland\store.json" }
function Get-WlSafehouseText {
    $list=@((Get-WlStore).safehouses)
    if (!$list -or !$list.Count) { return 'None yet: the first is where you start.' }
    ($list | ForEach-Object -Begin { $i=0 } -Process { $i++; 'Safehouse {0}: {1:N0}, {2:N0}' -f $i,$_.x,$_.y }) -join '   '
}
Add-Section 'Wasteland: places' 'Safehouses: none spawn within 70 m, you heal inside, safe in a calm. Claim, visit or give them up in game (F3 > Safehouses).'
Add-WlChoice start 'Start each session' @((Item 'Where the save left you' '0'),(Item 'At safehouse 1' '1')) '0' 'Safehouse 1 is where your first Wasteland session began.'
$wlSafeLabel=New-Object Windows.Forms.Label
$wlSafeLabel.Width=420
$wlSafeLabel.Height=36
$wlSafeLabel.Text=Get-WlSafehouseText
Add-Row 'Your safehouses' $wlSafeLabel
$wlClear=New-Object Windows.Forms.Button
$wlClear.Text='Clear safehouses'
$wlClear.Width=214
$wlClear.Height=29
Add-Row 'Start over on places' $wlClear 'The next session makes where you start your first safehouse again. Days and kills stay.'
$wlClear.Add_Click({
    if (Get-Process squeegta, larp -ErrorAction SilentlyContinue) { return [void][Windows.Forms.MessageBox]::Show('Close the game first.','Wasteland') }
    $store=Get-WlStore
    if ($store.ContainsKey('safehouses')) {
        $store.Remove('safehouses')
        Write-ProfileText "$home_\wasteland\store.json" ($store|ConvertTo-Json -Depth 6)
    }
    $wlSafeLabel.Text=Get-WlSafehouseText
    & $say 'Safehouses cleared for the next Wasteland session.'
})
Add-Section 'Wasteland: trainer' 'F4 opens ViceMenu in Wasteland too: spawn vehicles, weapons, props or people. Spawned people are not zombies.'
Add-WlChoice godStart 'Start invincible' @((Item 'No' '0'),(Item 'Yes (for building and testing)' '1')) '0' 'The same as F3 > Character > Invincible, from the start.'
