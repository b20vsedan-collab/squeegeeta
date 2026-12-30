# The Controls tab's Truekeys half (2026-12-25, user: "at the top of controls it should ask which 'engine' you want to use
# either Squeegeeta ... or Truekeys, and selecting that option then allows the keybinds to also be updated below").
# Truekeys' key file has one line per key, "Key = ACTIONS", in sections; an action's key is changed by giving its line
# another key, so each row here names the lines that go together. Everything else in the file stays as it is.
# Dot-sourced by Squeegeeta.ps1 after StoryMods.ps1.

# Group, then its rows: label, lines ("section:pattern of what the line does"; the first says which key is shown, the others
# go along when they are on that key), "~section" where a "key:<old>" is to name the new key too, and a word of help.
$script:tkGroups = [ordered]@{
    'On foot' = @(
        @('Forward', @('foot:@LS_UP')), @('Back', @('foot:@LS_DOWN')), @('Left', @('foot:@LS_LEFT', 'aim:@LS_LEFT')), @('Right', @('foot:@LS_RIGHT', 'aim:@LS_RIGHT')),
        @('Sprint', @('native:SPRINT')), @('Jump', @('native:JUMP')), @('Crouch', @('native:DUCK')), @('Take cover', @('native:COVER')),
        @('Interact', @('common:key:F22', 'foot:hold:key:F22', 'vehicle:layer:talk', 'heli:key:F22', 'plane:key:F22'), 'Pick up, talk, loot, carry. In a car: held, it looks at a person.'),
        @('Greet / yes', @('foot:INTERACT_LOCKON_POS')), @('Taunt / no', @('foot:INTERACT_LOCKON_NEG', 'vehicle:INTERACT_LOCKON_NEG')))
    'Weapons' = @(
        @('Reload / gun melee', @('native:RELOAD', 'foot:key:F23')), @('Weapon wheel', @('native:OPEN_WHEEL_MENU', 'common:key:F13', '~foot')), @('Holster', @('foot:tap:key:\S+')),
        @('Quick throw', @('native:QUICK_THROW')), @('Detonate', @('native:DETONATE')), @('Aim down the sight', @('aim:key:F19'), 'While aiming.'), @('Switch shoulder', @('aim:key:F16'), 'While aiming.'))
    'Driving' = @(
        @('Get in / out', @('native:ENTER', 'native:VEH_EXIT')),
        @('Accelerate', @('vehicle:VEH_ACCELERATE\*level', 'native:VEH_BOAT_ACCELERATE', 'bicycle:VEH_PUSHBIKE_PEDAL'), 'Cars, bikes and boats, and the throttle of helicopters and planes.'),
        @('Brake / reverse', @('native:VEH_BRAKE', 'vehicle:LOCKPICK_LEFT_UD')),
        @('Steer left', @('vehicle:@STEER_LEFT', 'boat:VEH_BOAT_TURN_LEFT_ONLY', 'heli:$', 'plane:$', 'passenger:$')),
        @('Steer right', @('vehicle:@STEER_RIGHT', 'boat:VEH_BOAT_TURN_RIGHT_ONLY', 'heli:$', 'plane:$', 'passenger:$')),
        @('Handbrake', @('native:VEH_HANDBRAKE')), @('Horn', @('native:VEH_HORN')), @('Headlights', @('native:VEH_HEADLIGHT_NEXT')), @('Boost', @('native:VEH_CAR_BOOST')), @('Duck', @('native:VEH_DUCK')),
        @('Radio menu', @('vehicle:toggle:layer:radio')), @('Last station', @('vehicle:tap\(350-470\):HUD_QUICK_SELECT_AUDIO_SELECTION_PREV')), @('Next station', @('vehicle:tap\(350-470\):HUD_QUICK_SELECT_AUDIO_SELECTION_NEXT')))
    'Camera, phone and map' = @(
        @('Change camera', @('common:key:F20')), @('Look behind', @('native:LOOK_BEHIND', '~foot')), @('Focus', @('native:SPECIAL_ABILITY', 'common:key:F14')),
        @('Phone', @('native:PHONE')), @('Minimap', @('native:SELECT_RADAR_MODE'), 'Tap: the minimap. Hold: places nearby.'), @('Ping', @('native:PING')), @('Map', @('native:MAP')), @('Pause', @('common:key:Esc'), 'Esc always works too.'))
}
$script:tkNamed = 'Mouse1', 'Mouse2', 'Mouse3', 'Mouse4', 'Mouse5', 'WheelUp', 'WheelDown', 'Backspace', 'Tab', 'Enter', 'Pause', 'CapsLock', 'Esc', 'Space', 'PageUp', 'PageDown', 'End', 'Home', 'Left', 'Up', 'Right', 'Down', 'Insert', 'Delete', 'NumMul', 'NumAdd', 'NumSub', 'NumDecimal', 'NumDiv', 'LShift', 'RShift', 'LCtrl', 'RCtrl', 'LAlt', 'RAlt', 'Semicolon', 'Equals', 'Comma', 'Minus', 'Period', 'Slash', 'Grave', 'LBracket', 'Backslash', 'RBracket', 'Quote'
# Windows' name of a pressed key to Truekeys' (the rest are the same in both).
$script:tkPressed = @{ Back = 'Backspace'; Return = 'Enter'; Capital = 'CapsLock'; Escape = 'Esc'; PageUp = 'PageUp'; Prior = 'PageUp'; Next = 'PageDown'; Multiply = 'NumMul'; Add = 'NumAdd'; Subtract = 'NumSub'; Decimal = 'NumDecimal'; Divide = 'NumDiv'
    ShiftKey = 'LShift'; ControlKey = 'LCtrl'; Menu = 'LAlt'; OemSemicolon = 'Semicolon'; Oem1 = 'Semicolon'; Oemplus = 'Equals'; Oemcomma = 'Comma'; OemMinus = 'Minus'; OemPeriod = 'Period'; OemQuestion = 'Slash'; Oem2 = 'Slash'
    Oemtilde = 'Grave'; Oem3 = 'Grave'; OemOpenBrackets = 'LBracket'; Oem4 = 'LBracket'; OemPipe = 'Backslash'; Oem5 = 'Backslash'; OemCloseBrackets = 'RBracket'; Oem6 = 'RBracket'; OemQuotes = 'Quote'; Oem7 = 'Quote' }
function Get-TkKeyName([string]$Windows) {
    if ($script:tkPressed[$Windows]) { return $script:tkPressed[$Windows] }
    if ($Windows -match '^D(\d)$') { return $Matches[1] }
    if ($Windows -match '^NumPad(\d)$') { return "Num$($Matches[1])" }
    if ($Windows -match '^([A-Z]|F([1-9]|1[0-2]))$' -or $Windows -in $script:tkNamed) { return $Windows }
}

# Where the player's key file is: with Truekeys installed in its folder, before that in the launcher's (the install takes it).
function Get-TkFile([string]$LauncherHome) {
    $live = Join-Path (Get-SqStage $LauncherHome) 'truekeys\truekeys.ini'
    if (Test-Path -LiteralPath $live) { return $live }
    return Join-Path $LauncherHome 'truekeys.ini'
}
function Read-TkLines([string]$File) {
    if (-not (Test-Path -LiteralPath $File)) { $File = Join-Path $script:sqScripts 'truekeys.ini' }
    , [string[]][IO.File]::ReadAllLines($File)
}
# Every "Key = what" line: number, section, key, what (without its comment).
function Get-TkBinds([string[]]$Lines) {
    $sec = ''
    for ($i = 0; $i -lt $Lines.Length; $i++) {
        $l = $Lines[$i]
        if ($l -match '^\s*\[\s*(\w+)') { $sec = $Matches[1]; continue }
        if ($l -match '^\s*(\w+)\s*=\s*([^#]*)') { [pscustomobject]@{ At = $i; Section = $sec; Key = $Matches[1]; Does = $Matches[2].Trim() } }
    }
}
function Test-TkBind($Bind, [string]$Pattern) {
    $sec, $what = $Pattern.Split(':', 2)
    if ($Bind.Section -ne $sec) { return $false }
    if ($what -eq '$') { return -not $Bind.Does }
    return $Bind.Does -cmatch "(^|\s)$what(\s|$)"
}
function Find-TkKey($Binds, $Row) { foreach ($b in $Binds) { if (Test-TkBind $b $Row[1][0]) { return $b.Key } } }

# Gives a row's lines another key. Where a section (not [native], whose keys may do several things) has that key already,
# the line there takes the old one: a section reads a key once.
function Set-TkKey([string[]]$Lines, $Row, [string]$New) {
    $binds = @(Get-TkBinds $Lines); $old = Find-TkKey $binds $Row
    if (-not $old -or $old -eq $New) { return , $Lines }
    $move = @{}
    foreach ($p in $Row[1]) {
        if ($p[0] -eq '~') { continue }
        foreach ($b in $binds) { if ($b.Key -eq $old -and (Test-TkBind $b $p)) { $move[$b.At] = $b } }
    }
    $sections = @($move.Values | Where-Object Section -ne 'native' | ForEach-Object Section | Select-Object -Unique)
    $out = [string[]]$Lines.Clone()
    foreach ($b in $binds) { if (-not $move[$b.At] -and $b.Key -eq $New -and $b.Section -in $sections) { $out[$b.At] = $out[$b.At] -replace '^(\s*)\w+', "`${1}$old" } }
    foreach ($b in $move.Values) { $out[$b.At] = $out[$b.At] -replace '^(\s*)\w+', "`${1}$New" }
    foreach ($p in $Row[1]) {
        if ($p[0] -ne '~') { continue }
        foreach ($b in $binds) { if ($b.Section -eq $p.Substring(1)) { $out[$b.At] = $out[$b.At] -creplace "(?<=\s(tap:)?key:)$old(?=\s|$)", $New } }
    }
    return , $out
}
# [mouse]'s settings.
function Get-TkOption($Binds, [string]$Key) { foreach ($b in $Binds) { if ($b.Section -eq 'mouse' -and $b.Key -eq $Key) { return $b.Does } } }
function Set-TkOption([string[]]$Lines, [string]$Key, [string]$Value) {
    $out = [string[]]$Lines.Clone()
    foreach ($b in Get-TkBinds $Lines) { if ($b.Section -eq 'mouse' -and $b.Key -eq $Key) { $out[$b.At] = "$Key = $Value" } }
    return , $out
}
# Rows of the same part of the game on one key: 'Jump and Crouch are both on Space'.
function Get-TkClashes($Binds) {
    foreach ($part in @('On foot', 'Weapons', 'Camera, phone and map'), @('Driving', 'Camera, phone and map')) {
        $on = @{}
        foreach ($g in $part) { foreach ($r in $script:tkGroups[$g]) { if ($r[0] -in 'Aim down the sight', 'Switch shoulder') { continue }; $k = Find-TkKey $Binds $r; if ($k) { $on[$k] = @($on[$k]) + $r[0] | Where-Object { $_ } } } }
        foreach ($k in $on.Keys) { if (@($on[$k]).Count -gt 1) { "$($on[$k] -join ' and ') are both on $k" } }
    }
}

# Its own keys share two (Greet and Quick throw; Boost and Ping): only what the player's changes add is told.
function Get-TkNewClashes([string[]]$Lines) {
    $own = @(Get-TkClashes @(Get-TkBinds ([IO.File]::ReadAllLines((Join-Path $script:sqScripts 'truekeys.ini')))))
    Get-TkClashes @(Get-TkBinds $Lines) | Where-Object { $_ -notin $own }
}

# ---- The window. Both halves are panels under the picker; only the chosen one shows.
function Add-ControlsPicker($Settings) {
    if (-not $script:modSwitch) { $script:modSwitch = @{} }
    Add-Section 'Keyboard and mouse engine'
    $script:modSwitch.TrueKeys = Add-Choice 'Use' @((Item 'Squeegeeta' '0'), (Item 'Truekeys' '1')) $Settings.TrueKeys "Squeegeeta: keys press controller buttons.`nTruekeys (by FiveNine, a 3.6 MB download at the next Play): every key does its own action, the mouse aims 1:1 and works the menus, and prompts show keys.`nThe keys below are the chosen one's. A controller works with both."
    $script:modSwitch.TrueKeys.Add_SelectedIndexChanged({ Show-ControlsHalf })
}
# Once the rows both share are there.
function Set-ControlsTop {
    $script:ctlPage = $script:page; $top = [Math]::Max($script:colY[0], $script:colY[1])
    $script:ctlHalves = foreach ($i in 0, 1) {
        $p = New-Object System.Windows.Forms.Panel
        $p.Location = New-Object System.Drawing.Point(0, $top); $p.BackColor = $pageBack; $p.Visible = $false
        $script:ctlPage.Controls.Add($p); $p
    }
}
function Enter-ControlsHalf([int]$Which) { $script:page = $script:ctlHalves[$Which]; $script:colY = @(12, 12); $script:col = 0 }
function Exit-ControlsHalf { $script:page.Size = New-Object System.Drawing.Size((2 * $colW + 60), ([Math]::Max($script:colY[0], $script:colY[1]) + 12)); $script:page = $script:ctlPage }
function Show-ControlsHalf {
    $on = [int]$script:modSwitch.TrueKeys.SelectedItem.Value
    $script:ctlPage.AutoScrollPosition = New-Object System.Drawing.Point(0, 0)
    $script:ctlHalves[1 - $on].Visible = $false; $script:ctlHalves[$on].Visible = $true
}

function Add-TrueKeysRows {
    $script:tkRows = @(); $script:tkOpts = @()
    $binds = @(Get-TkBinds (Read-TkLines (Get-TkFile $modsHome)))
    Add-Section 'Mouse' 'Saving changes the running game within a second, keys too.'
    foreach ($o in @('sensitivity', 'Sensitivity', '1.0 is normal; 1.5 is half as fast again.'), @('aim_sensitivity', 'While aiming', 'Times the sensitivity above.'), @('vehicle_sensitivity', 'In vehicles', 'Times the sensitivity above.'), @('vertical_sensitivity', 'Up and down', '1.0: as fast as left and right.')) {
        $t = New-Object System.Windows.Forms.TextBox; $t.Text = Get-TkOption $binds $o[0]
        Add-Row $o[1] $t "$($o[2]) From 0.05 to 10."
        $script:tkOpts += , @($o[0], $t, $t.Text)
    }
    foreach ($o in @('invert_y', 'Invert up and down', @((Item 'Off' 'false'), (Item 'On' 'true')), 'Mouse up looks down.'), @('vehicle_auto_center', 'Camera behind the car', @((Item 'Stays where you look' 'off'), (Item 'Swings back' 'on'), (Item 'Swings back after a while' 'auto')), 'What the camera does while you drive and leave the mouse alone.')) {
        $c = Add-Choice $o[1] $o[2] (Get-TkOption $binds $o[0]) $o[3]
        $script:tkOpts += , @($o[0], $c, [string]$c.SelectedItem.Value)
    }
    Add-Section 'Changing a key' 'Click a box, then press the key or mouse button you want. Click elsewhere to leave it. Shoot and aim stay on the mouse buttons.'
    $reset = New-Object System.Windows.Forms.Button; $reset.Text = 'Put all keys back'; $reset.Width = 190; $reset.Height = 29
    Add-Row 'Start over' $reset "Truekeys' own keys and mouse settings again, at once."
    $open = New-Object System.Windows.Forms.Button; $open.Text = 'Open the whole key file'; $open.Width = 190; $open.Height = 29
    Add-Row 'Everything else' $open 'The full list in Notepad, with flying, menus and minigames. Close and open the launcher after changing it there.'
    foreach ($g in $script:tkGroups.Keys) {
        Add-Section $g
        foreach ($r in $script:tkGroups[$g]) {
            $t = New-Object System.Windows.Forms.TextBox; $t.ReadOnly = $true; $t.ShortcutsEnabled = $false; $t.Text = Find-TkKey $binds $r
            Add-Row $r[0] $t "$(if ($r[2]) { "$($r[2]) " })Click the box and press a key."
            $t.Add_PreviewKeyDown({ $_.IsInputKey = $true })
            $t.Add_KeyDown({ $_.Handled = $true; $_.SuppressKeyPress = $true; $k = Get-TkKeyName ([string]$_.KeyCode); if ($k) { $this.Text = $k } })
            # (The first click only picks the box: a left or right click is no key here.)
            $t.Add_MouseDown({ $k = switch ([string]$_.Button) { 'Middle' { 'Mouse3' } 'XButton1' { 'Mouse4' } 'XButton2' { 'Mouse5' } }; if ($k) { $this.Text = $k } })
            $script:tkRows += , @($r, $t, $t.Text)
        }
    }
    $open.Add_Click({
        $f = Get-TkFile $modsHome
        if (-not (Test-Path -LiteralPath $f)) { Write-SqTrueKeysDefault $f }
        Start-Process notepad.exe -ArgumentList "`"$f`""
    })
    $reset.Add_Click({
        if ([System.Windows.Forms.MessageBox]::Show("Put every Truekeys key and mouse setting back to how it came?", 'Truekeys', 'YesNo', 'Question') -ne 'Yes') { return }
        Write-SqTrueKeysDefault (Get-TkFile $modsHome); Update-TkRows
        & $say 'Truekeys has its own keys again.'
    })
}
function Update-TkRows {
    $binds = @(Get-TkBinds (Read-TkLines (Get-TkFile $modsHome)))
    foreach ($r in $script:tkRows) { $r[1].Text = Find-TkKey $binds $r[0]; $r[2] = $r[1].Text }
    foreach ($o in $script:tkOpts) {
        $v = Get-TkOption $binds $o[0]
        if ($o[1] -is [System.Windows.Forms.ComboBox]) { for ($i = 0; $i -lt $o[1].Items.Count; $i++) { if ($o[1].Items[$i].Value -eq $v) { $o[1].SelectedIndex = $i } } } else { $o[1].Text = $v }
        $o[2] = $v
    }
}
# With Save and Play: only what was changed here goes into the file.
function Save-TrueKeys {
    $file = Get-TkFile $modsHome; $lines = $null; $odd = @()
    foreach ($o in $script:tkOpts) {
        $v = $(if ($o[1] -is [System.Windows.Forms.ComboBox]) { [string]$o[1].SelectedItem.Value } else { $o[1].Text.Trim().Replace(',', '.') })
        if ($v -eq $o[2]) { continue }
        $n = 0.0
        if ($o[1] -isnot [System.Windows.Forms.ComboBox] -and -not ([double]::TryParse($v, 'Float', [Globalization.CultureInfo]::InvariantCulture, [ref]$n) -and $n -ge 0.05 -and $n -le 10)) { $odd += "'$v' is no mouse speed (0.05 to 10)"; continue }
        if ($null -eq $lines) { $lines = Read-TkLines $file }
        $lines = Set-TkOption $lines $o[0] $v
    }
    foreach ($r in $script:tkRows) {
        if ($r[1].Text -eq $r[2]) { continue }
        if ($null -eq $lines) { $lines = Read-TkLines $file }
        $lines = Set-TkKey $lines $r[0] $r[1].Text
    }
    if ($null -ne $lines) {
        # (Truekeys' log is where the launcher reads whether it worked.)
        [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($file))
        [IO.File]::WriteAllText($file, ((($lines -join "`r`n") + "`r`n") -replace '(?m)^log = off', 'log = on'), (New-Object Text.UTF8Encoding $false))
        Update-TkRows
        $odd += @(Get-TkNewClashes $lines)
    }
    if ($odd) { [void][System.Windows.Forms.MessageBox]::Show("Truekeys: $($odd -join ".`n").", 'Keys to look at', 'OK', 'Information') }
}
