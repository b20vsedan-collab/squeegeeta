# The Wasteland launcher's own tab (dot-sourced by the generated Wasteland script, on the page New-Page 'Wasteland'
# made); the mods' optional settings follow it on the same tab (ModPanel.ps1). Its choices go to squeegeeta-data\trainer\wasteland-mode.json, and at Play to the Lua mod's settings.txt
# (Runtime.ps1 Set-WastelandSession), which wins at the start of a session; the F3 menu in game changes things for that
# session. Features added to the mode get their settings here.
# (wlPrefs, wlRows and Add-WlChoice come from WastelandTrainer.ps1, dot-sourced first on the Trainer tab.)
Add-Section 'The run' 'Get from a start, through goals done in order, to an evacuation point one leg past the last. Each session is a new run: die or quit and it is lost; reach the evacuation and you are out. The dog waits at the first goal.'
Add-WlChoice runMode 'Mode' @((Item 'Story: a bat, then arm yourself, find wheels, call for help, bring medicine, get out' '2'),(Item 'Free run: your loadout, goals of your choosing' '1'),(Item 'Endless survival' '0')) '2' 'Story starts weak and gets stronger; Start and the settings below apply to it except where they say Free run.'
Add-WlChoice startAt 'Start' @((Item 'Random' '0'),(Item 'Vice Beach' '1'),(Item 'Hamlet' '2'),(Item 'Belville' '3'),(Item 'Port Gellhorn' '4'),(Item 'Grassrivers' '5'),(Item 'Kalaga' '6')) '0' 'You are taken there when a run starts.'
Add-WlChoice legs 'Distance between goals (Free run)' @((Item 'Short: 200-350 m' '1'),(Item 'Medium: 300-500 m' '2'),(Item 'Long: 500-900 m' '3')) '2' 'The evacuation is one more leg past the last goal. 4 goals at Medium is about 2-3 km.'
Add-WlChoice goals 'Goals on the way (Free run)' @((Item '2' '2'),(Item '3' '3'),(Item '4' '4'),(Item '5' '5'),(Item '6' '6')) '4' 'Gas stations (fuel), shops (supplies), points of interest (hold out and signal).'
Add-WlChoice kit 'Starting kit' @((Item 'None (what you carry)' '0'),(Item 'Survivor: machete, pistol' '1'),(Item 'Scavenger: bat, shotgun' '2'),(Item 'Soldier: knife, pistol, rifle' '3'),(Item 'Rampage: machete, SMG, shotgun' '4')) '0' 'Free run (and Endless survival, each session). Story starts with a bat.'
Add-WlChoice startAmmo 'Starting ammo' @((Item 'What the kit comes with' '0'),(Item 'Full for every gun' '1'),(Item 'Infinite' '2')) '0' ''
Add-WlChoice startCar 'Starting vehicle' @((Item 'None' '0'),(Item 'Dirt bike' '1'),(Item 'Quad' '2'),(Item 'Rusty pickup' '3'),(Item 'Off-roader' '4'),(Item 'Wastelander' '5')) '0' 'Left beside you at the start.'
Add-WlChoice rewards 'Rewards at goals' @((Item 'On: a vehicle and a weapon, rarer each goal' '1'),(Item 'Off' '0')) '1' 'Dirt bikes and quads first, then buggies, then armoured vans; the last goal leaves an APC or a hypercar.'
Add-WlChoice freeAim 'Aiming' @((Item 'Free aim: no lock-on, also when firing without aiming' '1'),(Item 'The game''s own setting' '0')) '1' 'Wasteland only; your story settings stay as they are.'
Add-Section 'The dead' 'They come out of the fog 40 to 65 m away. Each one near you is AI the game runs every frame: more of them costs frames.'
Add-WlChoice density 'Zombies at once' @((Item 'Low: 10 by day, 14 at dusk, 18 at night' '1'),(Item 'Normal: 16, 22, 28' '2'),(Item 'High: 22, 30, 38' '3')) '2' 'Hunting you at once by day, dusk and night (a calm: 6 stragglers), and 16, 24 or 32 more lurking in packs.'
Add-WlChoice toughness 'Toughness' @((Item 'Weak (200 health)' '1'),(Item 'Normal (260)' '2'),(Item 'Tough (400)' '3')) '2' 'Head shots put any of them down fastest.'
Add-WlChoice voices 'Voices' @((Item 'On' '1'),(Item 'Off' '0')) '1' 'Groans, and yells when they are on you.'
Add-Section 'Hordes' 'A calm to move, loot and get to a safehouse, a 30-second siren, then a horde.'
Add-WlChoice calm 'Calm' @((Item '2 minutes' '2'),(Item '3 minutes' '3'),(Item '5 minutes' '5'),(Item '8 minutes' '8')) '3' ''
Add-WlChoice horde 'Horde' @((Item '3 minutes' '3'),(Item '4 minutes' '4'),(Item '6 minutes' '6')) '4' ''
Add-WlChoice crates 'Supply crates each calm' @((Item '2' '2'),(Item '3' '3'),(Item '5' '5')) '3' 'Yellow on the map: ammo (sometimes a weapon). Green: medical.'
Add-Section 'World' 'The city is empty at the engine (crowds and traffic 0): no cost a frame.'
Add-WlChoice time 'Time' @((Item 'Dusk, held' '1'),(Item 'Clock runs (day, dusk, night)' '2')) '1' 'With the clock running, nights bring more and faster zombies.'
Add-WlChoice weather 'Weather' @((Item 'Rotate: heavy fog 12 min, lighter gloom 8 min' '1'),(Item 'Heavy fog only' '2'),(Item 'Lighter gloom only' '3')) '1' ''
Add-Section 'You' 'In a run the dog is found at the first goal (in Endless survival, it starts with you). It follows, rides along in cars and fights for you; it cannot be hurt.'
Add-WlChoice pet 'Dog' @((Item 'Rottweiler' '1'),(Item 'Doberman' '2'),(Item 'Pit bull' '3'),(Item 'German shepherd' '4'),(Item 'Malinois' '5')) '1' ''
Add-Section 'In game' 'F3, or hold View on a pad: the Wasteland menu (the game pauses): loadout, vehicle, character, dog, world, safehouses, stats.'

function Save-WastelandChoices {
    foreach ($k in $script:wlRows.Keys) { $script:wlPrefs[$k]=[int]$script:wlRows[$k].SelectedItem.Value }
    Write-ProfileText "$home_\wasteland-mode.json" ($script:wlPrefs|ConvertTo-Json)
    # Start over is for one launch: saved as asked, the choice goes back to Keep.
}
