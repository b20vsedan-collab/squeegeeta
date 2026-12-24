# The Trainer's and Wasteland's session graphics (trainer\Runtime.ps1), on files of its own in the temp folder.
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\..\trainer\Runtime.ps1')
$t = Join-Path ([IO.Path]::GetTempPath()) ("sq-session-" + [guid]::NewGuid().ToString('N'))
function Is($Name, $Got, $Want) { if ([string]$Got -ne [string]$Want) { throw "${Name}: got '$Got', want '$Want'" } }
try {
    $story = Join-Path $t 'story'; $mine = Join-Path $t 'mine'
    [void](New-Item -ItemType Directory -Force $story, $mine)
    $json = Join-Path $t 'settings.json'
    '{"Quality4":"dlaa","Crowd":"0.85","Traffic":"0.5","GameDetail2":"smart","FullReflections":"1","RayRecon":"max","Overlay":"mini"}' | Set-Content $json -Encoding UTF8
    $defaults = [ordered]@{ NewOne = 'b' }
    $s = [ordered]@{ TrainerMode = '1'; Quality4 = 'balanced'; Crowd = '1'; Traffic = '1'; GameDetail2 = 'off'; FullReflections = '0'; RayRecon = 'off'; Overlay = 'off'; NewOne = 'a' }
    $from = Get-StorySettings $json $s $defaults
    Is 'own overlay' $from.ContainsKey('Overlay') $false
    $o = Get-SessionGraphics $s @{} $false $from
    Is 'no mods quality' $o.Quality4 'dlaa'; Is 'no mods reflections' $o.FullReflections '1'; Is 'new setting' $o.NewOne 'b'; Is 'no mods rays' $o.RayRecon 'max'
    $o = Get-SessionGraphics $s @{ Cars = $true } $false $from
    Is 'mods quality' $o.Quality4 'quality'; Is 'mods crowd' $o.Crowd '0.7'; Is 'mods traffic' $o.Traffic '0.5'
    Is 'mods rays' $o.RayRecon 'on'
    Is 'mods detail' $o.GameDetail2 'lighter'; Is 'mods reflections' $o.FullReflections '0'
    Is 'lighter off' (Get-SessionGraphics $s @{ Cars = $true; Lighter = $false } $false $from).Quality4 'dlaa'
    Is 'wasteland crowd' (Get-SessionGraphics $s @{} $true $from).Crowd '0'
    Is 'its own' (Get-SessionGraphics $s @{} $false $null).Count 0
    Is 'no story file' ($null -eq (Get-StorySettings (Join-Path $t 'none') $s $defaults)) $true
    "[picture]`nlocal_shadow_quality = high ; lamps`nreflection_quality = high`ntaa = 0" | Set-Content "$story\settings.ini" -Encoding UTF8
    'keys = story' | Set-Content "$story\controls.ini"; 'taa = mine' | Set-Content "$mine\settings.ini"
    Set-SessionFiles $story $mine $true $true
    Is 'lighter file' ((Get-Content "$mine\settings.ini") -join '|') '[picture]|local_shadow_quality = default ; lamps|reflection_quality = default|taa = 0'
    Set-SessionFiles $story $mine $true $false
    Is 'story file' ((Get-Content "$mine\settings.ini") -join '|') '[picture]|local_shadow_quality = high ; lamps|reflection_quality = high|taa = 0'
    Is 'keys' (Get-Content "$mine\controls.ini") 'keys = story'
    'keys = mine' | Set-Content "$mine\controls.ini"; (Get-Item "$mine\controls.ini").LastWriteTimeUtc = [DateTime]::UtcNow.AddMinutes(1)
    Set-SessionFiles $story $mine $false $true
    Is 'own back' (Get-Content "$mine\settings.ini") 'taa = mine'; Is 'own keys kept' (Get-Content "$mine\controls.ini") 'keys = mine'
    'Session graphics: all passed.'
} finally { Remove-Item -LiteralPath $t -Recurse -Force -ErrorAction SilentlyContinue }
