# Asks the mods' real pages what their newest releases are, as the Mods tab does (needs the internet; changes nothing).
# -Stage: a mods-session folder to compare with.
param([string]$Stage = '')
$ErrorActionPreference = 'Stop'; $ProgressPreference = 'SilentlyContinue'; [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
. "$PSScriptRoot\..\..\trainer\Profiles.ps1"; . "$PSScriptRoot\..\..\trainer\Mods.ps1"; . "$PSScriptRoot\..\StoryMods.ps1"
foreach ($k in $script:sqUpdates.Keys) {
    $now = if ($Stage -or $script:sqUpdates[$k].Var) { Get-SqModVersion $Stage $k }
    try { $n = Get-SqNews $k; "{0,-14} has {1,-8} newest {2,-8} {3,12:N0} bytes, checksum {4}{5}" -f $k, $now, $n.Version, $n.Size, $(if ($n.Sha) { 'yes' } else { 'no' }), $(if ($now -and (Test-SqNewer $Stage $n)) { '  <- newer' }) } catch { "{0,-14} has {1,-8} {2}" -f $k, $now, $_.Exception.Message }
}
