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
    foreach ($name in $script:sqSpotify.Files.Keys) {
        Assert (Test-SqFile (Join-Path "$stage\bin" $name) $script:sqSpotify.Files[$name]) "Session missing $name"
    }
    [IO.File]::WriteAllText("$stage\bin\plugins\vi_radio.toml",'auto_update = on')
    Set-SqSpotifySession $stage $true
    Assert ((Get-Content "$stage\bin\plugins\vi_radio.toml" -Raw) -match 'auto_update\s*=\s*off') 'Companion updater was not disabled'
    Set-SqSpotifySession $stage $false
    foreach ($name in $script:sqSpotify.Files.Keys) {
        Assert (-not (Test-Path (Join-Path "$stage\bin" $name))) "Session still has $name"
    }
    Assert ((Get-Content "$stage\bin\plugins\gta6-custom-radio\music\placeholder.txt") -eq 'keep') 'Custom Radio data lost'
    Assert ((Get-Content "$stage\bin\plugins\vise-luau.asi") -eq 'shared') 'VISE overwritten'
    Assert (Test-SqSpotify $stage) 'Staged download lost'
    Assert (Test-SqFile $zip $script:sqSpotify.Sha) 'Original ZIP changed'
    'PASS: Spotify import, isolation, exclusivity, re-enable, disable, original archive unchanged.'
} finally {
    if (Test-Path -LiteralPath $stage) {
        $resolved = (Resolve-Path -LiteralPath $stage).Path
        $temp = (Resolve-Path -LiteralPath $env:TEMP).Path
        if ($resolved.StartsWith($temp.TrimEnd('\')+'\sq-spotify-', [StringComparison]::OrdinalIgnoreCase)) {
            Remove-Item -LiteralPath $resolved -Recurse -Force
        }
    }
}
