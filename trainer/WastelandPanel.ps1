# The Wasteland launcher's own tab (dot-sourced by the generated Wasteland script, on the page New-Page 'Wasteland'
# made). Its choices go to squeegeeta-data\trainer\wasteland-mode.json, and at Play to the Lua mod's settings.txt
# (Runtime.ps1 Set-WastelandSession), which wins at the start of a session; the F3 menu in game changes things for that
# session. Features added to the mode get their settings here.
$script:wlPrefs=Read-ObjectFile "$home_\wasteland-mode.json"
$script:wlRows=[ordered]@{}
function Add-WlChoice($key,$title,$items,$default,$note) {
    $current=if ($null -ne $script:wlPrefs[$key]) { [string]$script:wlPrefs[$key] } else { $default }
    $script:wlRows[$key]=Add-Choice $title $items $current $note
}
Add-Section 'The dead' 'They come out of the fog 40 to 65 m away. Each one near you is AI the game runs every frame: more of them costs frames.'
Add-WlChoice density 'Zombies at once' @((Item 'Low: 6 by day, 9 at dusk, 12 at night' '1'),(Item 'Normal: 10, 14, 18' '2'),(Item 'High: 14, 20, 26' '3')) '2' 'Day, dusk and night counts. In a calm only 3 stragglers.'
Add-WlChoice toughness 'Toughness' @((Item 'Weak (200 health)' '1'),(Item 'Normal (260)' '2'),(Item 'Tough (400)' '3')) '2' 'Head shots put any of them down fastest.'
Add-WlChoice voices 'Voices' @((Item 'On' '1'),(Item 'Off' '0')) '1' 'Groans, and yells when they are on you.'
Add-Section 'Hordes' 'A calm to move, loot and get to a safehouse, a 30-second siren, then a horde.'
Add-WlChoice calm 'Calm' @((Item '2 minutes' '2'),(Item '3 minutes' '3'),(Item '5 minutes' '5'),(Item '8 minutes' '8')) '3' ''
Add-WlChoice horde 'Horde' @((Item '3 minutes' '3'),(Item '4 minutes' '4'),(Item '6 minutes' '6')) '4' ''
Add-WlChoice crates 'Supply crates each calm' @((Item '2' '2'),(Item '3' '3'),(Item '5' '5')) '3' 'Yellow on the map: ammo (sometimes a weapon). Green: medical.'
Add-Section 'World' 'The city is empty at the engine (crowds and traffic 0): no cost a frame.'
Add-WlChoice time 'Time' @((Item 'Dusk, held' '1'),(Item 'Clock runs (day, dusk, night)' '2')) '1' 'With the clock running, nights bring more and faster zombies.'
Add-WlChoice weather 'Weather' @((Item 'Rotate: heavy fog 12 min, lighter gloom 8 min' '1'),(Item 'Heavy fog only' '2'),(Item 'Lighter gloom only' '3')) '1' ''
Add-Section 'You' 'Your dog follows, rides along in cars and fights for you. It cannot be hurt.'
Add-WlChoice pet 'Dog' @((Item 'Rottweiler' '1'),(Item 'Doberman' '2'),(Item 'Pit bull' '3'),(Item 'German shepherd' '4'),(Item 'Malinois' '5')) '1' ''
Add-WlChoice kit 'Starting kit' @((Item 'None (what you carry)' '0'),(Item 'Survivor: machete, pistol' '1'),(Item 'Scavenger: bat, shotgun' '2'),(Item 'Soldier: knife, pistol, rifle' '3'),(Item 'Rampage: machete, SMG, shotgun' '4')) '0' 'Given a few seconds after you load.'
Add-WlChoice reset 'Next launch' @((Item 'Keep my progress' '0'),(Item 'Start over: days, kills, safehouses' '1')) '0' 'Start over applies to the next launch only.'
Add-Section 'In game' 'F3, or hold View on a pad: the Wasteland menu (the game pauses): loadout, vehicle, character, dog, world, safehouses, stats.'

function Save-WastelandChoices {
    foreach ($k in $script:wlRows.Keys) { $script:wlPrefs[$k]=[int]$script:wlRows[$k].SelectedItem.Value }
    Write-ProfileText "$home_\wasteland-mode.json" ($script:wlPrefs|ConvertTo-Json)
    # Start over is for one launch: saved as asked, the choice goes back to Keep.
    if ($script:wlRows.reset.SelectedIndex -ne 0) { $script:wlRows.reset.SelectedIndex=0 }
}
