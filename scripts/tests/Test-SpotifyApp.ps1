# Local import regression test: never runs plugins, touches the game, or downloads anything.
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\..\StoryMods.ps1"
$stage = Join-Path $env:TEMP ('sq-spotify-' + [guid]::NewGuid())
$shared = @{ message = ''; cancel = $false }
function Assert($Condition, $Message) { if (-not $Condition) { throw $Message } }
try {
    $zip = Get-SqSpotifyZip
    Assert (Test-SqFile $zip $script:sqSpotify.Sha) 'Expected original ZIP in Downloads'
    Assert (-not (Test-SqSpotify $stage)) 'Empty stage reported installed'
    [void][IO.Directory]::CreateDirectory("$stage\spotify-app\plugins")
    [IO.File]::WriteAllText("$stage\spotify-app\plugins\spotify_phone.asi",'previous-version')
    Assert (-not (Test-SqSpotify $stage)) 'Previous installation incorrectly considered current'

    Install-SqSpotify $stage $shared
    Assert (Test-SqSpotify $stage) 'Import not complete'
    $files = @(Get-ChildItem "$stage\spotify-app" -File -Recurse)
    Assert (-not ($files | Where-Object Name -in 'vise_core.dll','xinput1_4.dll','vise-luau.asi','vise.ini','phone_app.luau')) 'Shared VISE files imported'
    Assert (Test-Path "$stage\spotify-app\licenses\SpotifyAppMod-LICENSE.txt") 'License missing'
    $time = (Get-Item "$stage\spotify-app\plugins\spotify_phone.asi").LastWriteTimeUtc
    Install-SqSpotify $stage $shared
    Assert ((Get-Item "$stage\spotify-app\plugins\spotify_phone.asi").LastWriteTimeUtc -eq $time) 'Repeated installation changed the files'
    $s = @{ SpotifyApp='1'; CustomRadio='1'; Wheelies='1' }
    Assert ((Get-SqModsOn $s) -contains 'SpotifyApp' -and (Get-SqModsOn $s) -notcontains 'CustomRadio' -and (Get-SqModsOn $s) -contains 'Wheelies') 'Conflicting settings not resolved'
    $s.SpotifyApp='0'
    Assert ((Get-SqModsOn $s) -contains 'CustomRadio' -and (Get-SqModsOn $s) -notcontains 'SpotifyApp') 'Custom Radio lost'
    [void][IO.Directory]::CreateDirectory("$stage\bin\plugins\gta6-custom-radio\music")
    [IO.File]::WriteAllText("$stage\bin\plugins\gta6-custom-radio\music\placeholder.txt",'keep')
    [IO.File]::WriteAllText("$stage\bin\plugins\vise-luau.asi",'shared')
    Set-SqSpotifySession $stage $true
    $locale = [IO.File]::ReadAllText((Join-Path $script:sqScripts 'mods\spotify-english.json')) | ConvertFrom-Json
    foreach ($name in $script:sqSpotify.Files.Keys) {
        $hash = if ($name -eq 'scripts/spotify_phone.luau') { $locale.runtimeSha256 } else { $script:sqSpotify.Files[$name] }
        Assert (Test-SqFile (Join-Path "$stage\bin" $name) $hash) "Session missing $name"
    }
    $english = [IO.File]::ReadAllText("$stage\bin\scripts\spotify_phone.luau")
    foreach ($label in 'NOW PLAYING','Your Library','Liked Songs','Sign in','Search','Play all','Put your earbuds or the car radio on the Spotify station') {
        Assert ($english.Contains($label)) "Missing English label: $label"
    }
    Assert ($english.Contains('local lang = "en"') -and $english.Contains('local function bridge_text(')) 'Official English UI/default missing'
    Assert ($english.Contains('gameui.phone.app_add("spotify_phone", "Spotify", tile_icon, stock)') -and $english.Contains('spotify:screen') -and $english.Contains('spotify:glass')) 'Native renderer protocol or cloned phone page missing'
    Assert ($english.Contains('if visible or clock - last_closed_at < 0.3 then return end') -and $english.Contains('open_input_ready = true')) 'Duplicate open/input-release guard missing'
    Assert ($english.Contains('vise.input.just_pressed("F8")')) 'Standalone recovery missing' 
    Assert ((Get-SqViseConfig @('SpotifyApp','Wheelies')) -match 'frame_gen_compat = off') 'In-process overlay not forced'
    Assert ((Get-SqViseConfig @('Wheelies')) -notmatch 'frame_gen_compat') 'Other sessions affected'
    $englishTime=(Get-Item "$stage\bin\scripts\spotify_phone.luau").LastWriteTimeUtc
    [IO.File]::WriteAllText("$stage\bin\plugins\vi_radio.toml",'auto_update = on')
    Set-SqSpotifySession $stage $true
    Assert ((Get-Content "$stage\bin\plugins\vi_radio.toml" -Raw) -match 'auto_update\s*=\s*off') 'Companion updater was not disabled'
    Assert ((Get-Item "$stage\bin\scripts\spotify_phone.luau").LastWriteTimeUtc -eq $englishTime) 'English script was unnecessarily rewritten'
    Set-SqSpotifySession $stage $false
    foreach ($name in $script:sqSpotify.Files.Keys) {
        Assert (-not (Test-Path (Join-Path "$stage\bin" $name))) "Session still has $name"
    }
    Assert ((Get-Content "$stage\bin\plugins\gta6-custom-radio\music\placeholder.txt") -eq 'keep') 'Custom Radio data lost'
    Assert ((Get-Content "$stage\bin\plugins\vise-luau.asi") -eq 'shared') 'VISE overwritten'
    Assert (Test-SqSpotify $stage) 'Staged download lost'
    Assert (Test-SqFile $zip $script:sqSpotify.Sha) 'Original ZIP changed'
    'PASS: Spotify v1.3 native renderer/English, stale upgrade, input guard, overlay fallback, import, isolation, exclusivity, disable.'
} finally {
    if (Test-Path -LiteralPath $stage) {
        $resolved = (Resolve-Path -LiteralPath $stage).Path
        $temp = (Resolve-Path -LiteralPath $env:TEMP).Path
        if ($resolved.StartsWith($temp.TrimEnd('\')+'\sq-spotify-', [StringComparison]::OrdinalIgnoreCase)) {
            Remove-Item -LiteralPath $resolved -Recurse -Force
        }
    }
}
