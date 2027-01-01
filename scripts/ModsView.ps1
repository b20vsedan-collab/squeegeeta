# Story mods only. The same SqCombo values still feed Get-Chosen and the download worker.
function New-SqModWidget($parent,$type,$title,$x,$y,$w,$h) {
    $widget=New-Object "System.Windows.Forms.$type"
    $widget.SetBounds($x,$y,$w,$h)
    $widget.Text=$title
    $widget.ForeColor=[SqSkin]::Text
    if ($type -eq 'Label') { $widget.UseMnemonic=$false; $widget.TextAlign='MiddleLeft' }
    $parent.Controls.Add($widget)
    return $widget
}
function Show-SqModDetails($id) {
    $script:sqFocused=$id
    $info=$script:sqCards[$id]
    foreach ($key in $script:sqTitles.Keys) {
        $active=$key -eq $id
        $script:sqTitles[$key].BackColor=$(if ($active) { [SqSkin]::Pick } else { [SqSkin]::Field })
        $script:sqTitles[$key].FlatAppearance.BorderColor=$(if ($active) { [SqSkin]::Pink } else { [SqSkin]::Field })
    }
    $script:sqTitle.Text=$info[0]
    $script:sqIntro.Text=$info[1]
    $script:sqKeys.Text=$info[2].Replace('|',[Environment]::NewLine)
    $script:sqExtra.Text=$info[3]
    $script:sqMusic.Visible=$id -eq 'CustomRadio'
    $script:sqTune.Visible=$id -eq 'KneeDown'
    $script:sqExtra.Height=$(if ($id -in 'CustomRadio','KneeDown') {81} else {112})
}
# Knee Down's settings, and the width of the first-person view it is seen through. $Test: as built, for scripts\tests.
function Show-SqKneeTune([scriptblock]$Test) {
    $stage=Get-SqStage $modsHome
    $now=Read-SqKneeTune $stage
    $fov=Read-SqRideFov $stage $gameIni
    $f=New-Object System.Windows.Forms.Form
    $f.Text='Knee Down settings'; $f.StartPosition='CenterParent'; $f.Font=$form.Font; $f.ClientSize=New-Object Drawing.Size(836,652)
    $f.FormBorderStyle='FixedDialog'; $f.MaximizeBox=$false; $f.MinimizeBox=$false
    $f.BackColor=[SqSkin]::Page
    $note=New-SqModWidget $f Label '' 16 562 804 40
    $note.ForeColor=[SqSkin]::Muted
    $first=if ($null -eq $now) { 'Install Knee Down first (Install / update) to change the rest. First person width works already.' } else { 'Point at a setting to see what it does. Values marked * are the ones we start with.' }
    $note.Text=$first
    $rows=@{}
    $groups=[ordered]@{
        'View'='FOV','REST_LOOK_DOWN','STRENGTH'
        'Corners'='LOOK_INTO_TURN','LOOK_AHEAD','HANG_LOOK_DOWN','FULL_LEAN'
        'Throttle, brakes, bumps'='ACCEL_TILT','BRAKE_DIP','BUMPS'
        'Looking around'='LOOK_SPEED','LOOK_MAX_YAW','RECENTER_DELAY','RECENTER_TIME'
        'At speed'='WIND_PRESSURE','GAZE_LIFT','HIGH_SPEED_CALM'
        'Smoothness'='RESPONSE','SETTLE','REACT_DELAY','RAMP_SPEED'
        'Speed shake'='SPEED_WOBBLE','WOBBLE_FROM','WOBBLE_AT_TOP','WOBBLE_HZ_START','WOBBLE_HZ_TOP','BUZZ_SIZE','WEAVE_HZ','WEAVE_SIZE'
    }
    $x=16; $y=10
    foreach ($g in $groups.Keys) {
        if ($g -eq 'At speed') { $x=428; $y=10 }
        $h=New-SqModWidget $f Label $g $x $y 380 24
        $h.Font=$headFont; $h.ForeColor=[SqSkin]::Pink
        $y+=26
        foreach ($n in $groups[$g]) {
            if ($n -eq 'FOV') {
                $label='First person width (FOV)'; $about='How wide you see in first person on bikes and in cars. Higher shows more and feels faster. On foot is on the Picture tab.'
                $is=$fov; $start='120'
                $items=@(Item 'Game default' 'default')+@(80,85,90,95,100,105,110,115,120 | ForEach-Object { Item ("$_ deg"+$(if ($_ -eq 120) {' *'})) "$_" })
            } else {
                $t=$script:sqKneeTune[$n]; $label=$t[0]; $about=$t[4]; $start=$t[2]
                $is=if ($now) { $now[$n] } else { $start }
                $list=@($t[1] -split ' ')
                # (A value someone wrote by hand stays, in its place.)
                if ($is -and $list -notcontains $is) { $list=@(@($list)+$is | Sort-Object { [double]::Parse($_,[Globalization.CultureInfo]::InvariantCulture) }) }
                $items=@($list | ForEach-Object { Item ("$_ $($t[3])"+$(if ($_ -eq $start) {' *'})) $_ })
            }
            $l=New-SqModWidget $f Label $label $x $y 190 26
            $c=New-Combo $items $is
            $c.SetBounds(($x+194),$y,186,26); $c.AccessibleName=$label; $f.Controls.Add($c)
            foreach ($w in $l,$c) { $w.Tag="${label}: $about"; $w.Add_MouseEnter({ $note.Text=$this.Tag }.GetNewClosure()) }
            $c.Add_Enter({ $note.Text=$this.Tag }.GetNewClosure())
            if ($n -ne 'FOV') { $c.Enabled=($null -ne $now -and $null -ne $is) }
            $rows[$n]=@($c,$is,$start)
            $y+=30
        }
        $y+=6
    }
    $save={
        try {
            $change=@{}
            foreach ($n in $rows.Keys) { $v=$rows[$n][0].SelectedItem.Value; if ($n -ne 'FOV' -and $rows[$n][0].Enabled -and $v -ne $rows[$n][1]) { $change[$n]=$v } }
            $wide=$rows.FOV[0].SelectedItem.Value
            if ($change.Count) { Set-SqKneeTune $stage $change }
            if ($wide -ne $fov) {
                Set-SqRideFov $stage $gameIni $wide
                if ($script:run) { $script:sqFovWanted=$wide }
                # The Picture tab has the same setting: kept the same.
                foreach ($r in $script:fileRows) { if ($r[2] -eq 'fov_first_vehicle') { for ($i=0;$i -lt $r[3].Items.Count;$i++) { if ($r[3].Items[$i].Value -eq $wide) { $r[3].SelectedIndex=$i } }; $r[4]=$wide } }
            }
            $f.DialogResult='OK'; $f.Close()
            & $say $(if (!$change.Count -and $wide -eq $fov) { 'Knee Down: nothing changed.' }
                elseif ($script:run -and $wide -ne $fov) { 'Saved. The camera changes now; the first person width from the next Play (or F10 in the game).' }
                elseif ($script:run) { 'Saved. The camera changes now, in the running game.' } else { 'Knee Down settings saved for the next Play.' })
        } catch { $note.Text="Not saved: $($_.Exception.Message)" }
    }
    $reset={ foreach ($n in $rows.Keys) { $c=$rows[$n][0]; if ($c.Enabled) { for ($i=0;$i -lt $c.Items.Count;$i++) { if ($c.Items[$i].Value -eq $rows[$n][2]) { $c.SelectedIndex=$i } } } }; $note.Text='Back to the values we start with. Press Save to keep them.' }
    $ok=New-SqModWidget $f Button 'Save' 16 608 120 32; $ok.Tag='primary'; $ok.Add_Click({ & $save })
    $back=New-SqModWidget $f Button 'Reset all to *' 146 608 150 32; $back.Add_Click({ & $reset })
    $no=New-SqModWidget $f Button 'Cancel' 710 608 110 32; $f.CancelButton=$no
    Set-SqWindowSkin $f; Set-SqSkin $f
    if ($Test) { & $Test $f $rows $save $reset } else { [void]$f.ShowDialog($form) }
    $f.Dispose()
}
function Update-SqModSummary {
    $solo=$script:sqSession.SelectedIndex -eq 1
    $active=0
    $alone=$script:modSwitch['Wheelies'].SelectedIndex -ne 1 -and $script:modSwitch['RealStuntz'].SelectedIndex -ne 1
    foreach ($key in $script:sqTitles.Keys) {
        $idle=$key -eq 'StuntzMode' -and $alone   # an add-on, nothing without Twelve O'Clock or RealStuntz
        if ($script:modSwitch[$key].SelectedIndex -eq 1 -and !$idle) { $active++ }
        $script:modSwitch[$key].Enabled=!$solo -and !$idle
        $script:sqTitles[$key].Visible=!$solo
        if ($key -eq 'StuntzMode' -and $script:sqBadges[$key].Text) {
            $script:sqBadges[$key].Text=if ($idle) {'Needs wheelies'} else {'Installed'}
            $script:sqBadges[$key].ForeColor=if ($idle) {[SqSkin]::Muted} else {[SqSkin]::Teal}
        }
        $script:sqPaused[$key].Visible=$solo
    }
    $script:sqSummary.Text=if ($solo) { 'VISF only   /   Other mods paused' } else { "$active of $($script:sqCards.Count) extras on   /   Select a name for controls" }
    $script:sqInfo.Visible=!$solo
    $script:sqVisfBox.Visible=$solo
    $script:sqCarsLink.Visible=!$solo
    $script:sqKeysLink.Visible=!$solo
    $script:sqReturn.Visible=$solo
    $script:sqNote.Text=if ($solo) { 'Play uses the VISF loader and backs up your story saves. Other mod switches are remembered.' } elseif ($script:sqTrainer) { 'The same mods and choices as story mode: a change here counts there too. Trainer mods > Story mods leaves them out of the Trainer.' } else { 'Play installs enabled mods and backs up story saves. Changes apply next launch.' }
    if (!$script:sqSetup) { $script:modInstall.Text=if ($solo) {'Install VISF'} else {'Install / update'} }
    if ($solo) {
        $script:sqVisfStatus.Text=if (Test-SqVisf (Get-SqStage $modsHome)) { 'Installed locally' } elseif (Test-Path -LiteralPath (Get-SqVisfZip)) { 'Release ZIP found in Downloads' } else { 'Missing VISF-v0.1.33-wip.zip in Downloads' }
    }
}
function Add-SqModLibrary($Settings) {
    if (!$script:modSwitch) { $script:modSwitch=@{} }
    $script:sqTitles=@{}; $script:sqBadges=@{}; $script:sqPaused=@{}
    $script:sqCards=[ordered]@{
        Wheelies=@('Twelve O''Clock','Slow, controlled wheelies. Balance a bike, quad or bicycle on one wheel. Invite a crew to ride with you.','Lift   Stick back + gas or Ctrl + W|Swerve   Hold horn and flick the stick|Crew   Hold D-pad right and tap L1|Settings   F12 or D-pad down + L1','The wheelie mod itself, by ywsav. Install / update downloads it from its own page; uses VISE. StuntzMode below adds rider poses to it.')
        StuntzMode=@('StuntzMode','Rider poses for your wheelies, by SqueeGTA. An add-on: Twelve O''Clock or RealStuntz has to be on for it to work.','Circle   Knee-knocker|Square   Stand up on the back seat|Triangle   Spreader, up on the gas tank|Same button again   Sit back down','Use them once the wheel is up. The rider moves with the bike and watches the road. No kicking, braking or jumping off by accident until you land. With Knee Down on, first person follows your head. Nothing to download: it comes with Update + reload.')
        RealStuntz=@('RealStuntz','Our own wheelies, a test build. Motorcycles only. Turning it on turns Twelve O''Clock off: one of them has the bike.','Lift   Stick back + gas or Ctrl + W|Swerve   Horn + steer|F4   First person, the game''s own|Settings   F3, or Mods in the game','For free roam, not for missions yet. Brake brings the front down. The help fades from 45 mph. Once the wheel is up the gas sets the height, and without gas it falls. Easy Mode on its page rides like Twelve O''Clock. StuntzMode works with it. Nothing to download: it comes with Update + reload.')
        KneeDown=@('Knee Down','A first-person motorcycle camera that follows turns, braking, bumps and lean.','F7   Switch first and third person|Right stick   Look around','Manual download. Leave the Knee Down ZIP from libertycity.net in Downloads, then Install / update. The button below changes the view, head movement and shake, with the game open or closed. By mrbobmac.')
        BetterGps=@('Better GPS','Route guidance with road arrows, shorter routes and minimap zoom.','Home   Open navigation settings|Arrow keys   Move and adjust','Smart routing can send you against one-way traffic. Choose Legal to follow road rules. x3GPS by Alexr03.')
        Dashboard=@('Dashboard','Speed, revs, fuel and warning lights for the vehicle you are driving.','\   Edit or save layout|Arrows and J / K   Move and resize|L   Switch units in edit mode|J / K   Indicators    L   Lights    ]   Lock','Seat belt is apostrophe. Unbuckle before exiting. Semicolon turns on hazards. US keyboard bindings. By Valenza.dev.')
        Homestead=@('Homestead','Buy, furnish and sell homes and garages using story money. Save manually after buying.','H on foot   Open menu|Hold H or L3 + R3   Open wheel','Keep Large vehicle collection off. Loading without Homestead can lose cars beyond 38. Furnished homes add CPU work. By seven, 93 MB.')
        ExtendedShops=@('Extended shops','Adds clothes, hair, tattoos and more to existing shops. Purchases spend story money.','R3 + D-pad right or Ctrl + M   Menu|R3 + D-pad up   Random look|View or V   Next color|D-pad or arrows   Navigate','Before disabling permanently, remove all mod styles for both characters in Styles and save. Added outfits need this mod. By iMex6K, 20 MB.')
        RealFlorida=@('Real Florida','Replaces signs, stores, locations, phone apps and brands throughout the world.','Automatic in game|Cars tab   Set real vehicle logos separately','Vehicle names follow Real logos. Overlapping graphics are skipped. Uses up to 1 GB of memory. By ZBGC, 0.5 GB download and 2 GB installed.')
        CustomRadio=@('Custom radio','Play local music, public or unlisted links, or Spotify. Only one music mod can be active.','Radio wheel   Choose Custom|D-pad up / down   Change track|X / Square   Next source','Add links in Pause > Custom Radio Settings > Sources. First link downloads about 150 MB of tools. By kunaiss.')
        SpotifyApp=@('Spotify App','Spotify on the in-game phone. Only one music mod can be active: enabling this turns Custom Radio off.','Phone tile or F8   Open Spotify|Radio wheel   Choose Spotify','English phone UI. Keep ZIP in Downloads; open desktop Spotify. Premium; link account for library/search. Requires Frame generation off. By LimPack.')
        Emotes=@('Emotes','Pick a dance or emote on foot. Nearby people can join in party mode.','Hold B or D-pad left + R3   Wheel|L1 / R1   Change page|Y / Triangle   Party mode|Move   Stop','Party mode is capped at 40 people. Music may be muted on streams. By VI Emotes contributors, 0.6 GB.')
    }
    $outer=$script:page
    $script:sqModsPage=$outer
    $tabs.Add_SelectedIndexChanged({ $help.Visible=($tabs.SelectedTab -ne $script:sqModsPage) })
    $outer.AutoScroll=$true
    $box=New-SqModWidget $outer Panel '' 12 8 834 601
    $sessionLabel=New-SqModWidget $box Label 'Play with' 0 0 76 30
    $sessionLabel.Font=$headFont
    $script:sqSession=New-Combo $(if ($script:sqTrainer) { , @(Item 'Trainer and story mods' '0') } else { , @((Item 'Story mods' '0'),(Item 'VISF only' '1')) }) $Settings.VisfSolo
    $script:sqSession.SetBounds(83,2,200,28)
    $script:sqSession.AccessibleName='Play with'
    $box.Controls.Add($script:sqSession)
    $script:sqSummary=New-SqModWidget $box Label '' 299 0 530 30
    $script:sqSummary.ForeColor=[SqSkin]::Teal
    $y=41
    foreach ($key in $script:sqCards.Keys) {
        $group=switch ($key) { 'Wheelies' {'DRIVING'} 'Homestead' {'WORLD AND SHOPS'} 'CustomRadio' {'MUSIC AND EMOTES / ONE MUSIC MOD AT A TIME'} default {''} }
        if ($group) {
            $heading=New-SqModWidget $box Label $group 0 $y 400 26
            $heading.ForeColor=[SqSkin]::Pink
            $y+=27
        }
        # (An add-on stands in under the mod it needs.)
        $in=if ($key -eq 'StuntzMode') {16} else {0}
        $b=New-SqModWidget $box Button ('  '+$script:sqCards[$key][0]) $in $y (173-$in) 28
        $b.Tag=$key; $b.TextAlign='MiddleLeft'
        $b.Add_Click({ Show-SqModDetails $this.Tag })
        $script:sqTitles[$key]=$b
        $script:sqPaused[$key]=New-SqModWidget $box Label $script:sqCards[$key][0] (9+$in) $y (162-$in) 30
        $script:sqPaused[$key].ForeColor=[SqSkin]::Muted
        $script:sqBadges[$key]=New-SqModWidget $box Label '' 183 $y 110 30
        $c=New-Combo @((Item 'Off' '0'),(Item 'On' '1')) $Settings.$key
        $c.SetBounds(293,($y+2),96,26); $c.Tag=$key; $c.AccessibleName=$script:sqCards[$key][0]
        $box.Controls.Add($c)
        $script:modSwitch[$key]=$c
        $c.Add_Enter({ Show-SqModDetails $this.Tag })
        $c.Add_SelectedIndexChanged({
            $id=$this.Tag
            if ($this.SelectedIndex -eq 1) {
                $other=if ($id -eq 'SpotifyApp') {'CustomRadio'} elseif ($id -eq 'CustomRadio') {'SpotifyApp'} elseif ($id -eq 'RealStuntz') {'Wheelies'} elseif ($id -eq 'Wheelies') {'RealStuntz'}
                if ($other -and $script:modSwitch.ContainsKey($other) -and $script:modSwitch[$other].SelectedIndex -eq 1) {
                    $script:modSwitch[$other].SelectedIndex=0
                }
            }
            Show-SqModDetails $id
            Update-SqModSummary
        })
        $y+=30
    }
    $script:sqInfo=New-SqModWidget $box Panel '' 409 46 421 326
    $info=$script:sqInfo
    $info.BackColor=[SqSkin]::Field
    $script:sqTitle=New-SqModWidget $info Label '' 16 10 389 30
    $script:sqTitle.Font=New-Object Drawing.Font('Segoe UI Semibold',13)
    $script:sqIntro=New-SqModWidget $info Label '' 16 45 389 53
    $hint=New-SqModWidget $info Label 'IN GAME' 16 100 389 21
    $hint.ForeColor=[SqSkin]::Teal
    $script:sqKeys=New-SqModWidget $info Label '' 16 124 389 77
    $script:sqExtra=New-SqModWidget $info Label '' 16 202 389 81
    $script:sqExtra.ForeColor=[SqSkin]::Muted
    $script:sqMusic=New-SqModWidget $info Button 'Open music folder' 16 286 190 30
    $script:sqMusic.Add_Click({
        $dir=Join-Path (Get-SqRadioFolder (Get-SqStage $modsHome)) 'music'
        if (Test-Path -LiteralPath $dir) { Start-Process explorer.exe -ArgumentList ('"'+$dir+'"') } else { & $say 'Enable Custom radio and install it first.' }
    })
    $script:sqTune=New-SqModWidget $info Button 'Change settings...' 16 286 190 30
    $script:sqTune.Add_Click({ try { Show-SqKneeTune } catch { & $say "Knee Down: $($_.Exception.Message)" } })
    $script:sqVisfBox=New-SqModWidget $box Panel '' 409 46 421 326
    $solo=$script:sqVisfBox
    $solo.BackColor=[SqSkin]::Field
    $h=New-SqModWidget $solo Label 'VISF   /   0.1.33 WIP' 16 10 389 30
    $h.Font=$headFont
    $script:sqVisfStatus=New-SqModWidget $solo Label '' 16 46 389 32
    $script:sqVisfStatus.ForeColor=[SqSkin]::Teal
    $null=New-SqModWidget $solo Label 'Runs from its own folder with the local release ZIP. Play installs it. Use Pause > Mod Settings to configure VISF.' 16 82 389 67
    $warn=New-SqModWidget $solo Label 'Uses your story saves. Make a separate manual save before switching. Homestead cars beyond 38 can be lost and Extended Shops styles may disappear while those mods are paused.' 16 153 389 98
    $warn.ForeColor=[SqSkin]::Orange
    $null=New-SqModWidget $solo Label 'Choose Story mods to restore your cars, logos, Truekeys and other switches. Use Squeegeeta without build training.' 16 251 389 65
    $script:sqCarsLink=New-SqModWidget $box Button 'Cars and logos' 409 383 203 32
    $script:sqKeysLink=New-SqModWidget $box Button 'Controls and Truekeys' 622 383 208 32
    $script:sqReturn=New-SqModWidget $box Button 'Return to story mods' 409 383 421 32
    $script:sqReturn.Add_Click({ $script:sqSession.SelectedIndex=0 })
    $script:sqCarsLink.Add_Click({ $tabs.SelectedTab=($tabs.TabPages | Where-Object Text -eq 'Cars' | Select-Object -First 1) })
    $script:sqKeysLink.Add_Click({ $tabs.SelectedTab=($tabs.TabPages | Where-Object Text -eq 'Controls' | Select-Object -First 1) })
    $filter=@((Item 'Default' 'default'),(Item 'Off' 'off'))
    foreach ($k in 'Vignette','ColorTint') {
        $x=if ($k -eq 'Vignette') {409} else {622}
        $label=if ($k -eq 'Vignette') {'Dark edges'} else {'Color tint'}
        $null=New-SqModWidget $box Label $label $x 427 90 30
        $c=New-Combo $filter $Settings.$k
        $c.SetBounds(($x+91),430,112,26); $c.AccessibleName=$label; $box.Controls.Add($c)
        if ($k -eq 'Vignette') { $script:modEdges=$c } else { $script:modTint=$c }
    }
    $script:modState=New-SqModWidget $box Label '' 0 487 397 46
    $script:modState.ForeColor=[SqSkin]::Muted
    $script:sqNote=New-SqModWidget $box Label '' 0 534 828 25
    $script:sqNote.ForeColor=[SqSkin]::Muted
    $script:modInstall=New-SqModWidget $box Button 'Install / update' 0 564 172 33
    $script:modInstall.Tag='primary'
    $script:sqRemove=New-SqModWidget $box Button 'Uninstall all mods...' 650 564 180 33
    $script:sqSession.Add_SelectedIndexChanged({ Update-SqModSummary })
    $form.Add_Shown({ Show-SqModDetails 'Wheelies' })
    if ($script:modSwitch.SpotifyApp.SelectedIndex -eq 1 -and $script:modSwitch.CustomRadio.SelectedIndex -eq 1) {
        $script:modSwitch.CustomRadio.SelectedIndex=0
    }
    if ($script:modSwitch.RealStuntz.SelectedIndex -eq 1) { $script:modSwitch.Wheelies.SelectedIndex=0 }
    Show-SqModDetails 'Wheelies'
    Update-SqModSummary
}
