<# The launcher's Screen size: the sizes the player has, Match my monitor, ultrawide screens. Starts nothing. #>
$ErrorActionPreference = 'Stop'
$scripts = Split-Path -Parent $PSScriptRoot; $here = Split-Path -Parent $scripts
. (Join-Path $scripts 'SetupCheck.ps1')
$n = 0
function Check($Got, $Want, $What) { if ([string]$Got -ne [string]$Want) { throw "${What}: '$Got', not '$Want'" }; $script:n++ }
$real = Get-SqScreenSize; if ($real[0] -lt 640 -or $real[1] -lt 480) { throw "This screen: $real" }
"This screen: $($real[0])x$($real[1]), match = $(Get-SqResolution 'match')"
# Each size is one the player takes.
$rust = [IO.File]::ReadAllText((Join-Path $here 'crates\larp-game\src\settings.rs'))
foreach ($z in $SqSizes) { if (-not $rust.Contains("c(`"$($z.W)x$($z.H)`", size($($z.W), $($z.H))),")) { throw "$($z.Text) is not in the player" }; $n++ }
# Screens that are sold, and what they get: on our engine, on the others.
foreach ($x in @('1920x1080', '1080p', '1080p'), @('2560x1440', '1440p', '1440p'), @('3840x2160', '4k', '4k'), @('5120x2880', '4k', '4k'), @('1366x768', '720p', '720p'),
    @('1920x1200', '1080p', '1080p'), @('2560x1600', '1440p', '1440p'),
    @('2560x1080', '2560x1080', '3440x1440'), @('3440x1440', '3440x1440', '3440x1440'), @('3840x1600', '3840x1600', '3440x1440'), @('5120x2160', '3440x1440', '3440x1440'),
    @('3840x1080', '3840x1080', '5120x1440'), @('5120x1440', '5120x1440', '5120x1440'), @('7680x2160', '5120x1440', '5120x1440'), @('3840x1200', '3840x1200', '3840x1200')) {
    $script:w, $script:h = $x[0] -split 'x' | ForEach-Object { [int]$_ }
    function Get-SqScreenWidth { $script:w }
    function Get-SqScreenHeight { $script:h }
    Check (Get-SqResolution 'match') $x[1] "Match on $($x[0])"
    Check (Get-SqResolution 'match' $true) $x[2] "Match on $($x[0]), another engine"
    # The hardware profile: an ultrawide picture on an ultrawide screen for every card, and as before on any other.
    $wide = $script:w / $script:h -gt 2
    foreach ($g in @($SqGpus | ForEach-Object { $_.Key }) + 'other') {
        $new = Get-SqGpuValues $g $script:h -ScreenWidth $script:w; $old = Get-SqGpuValues $g $script:h
        if ($wide) { $z = $SqSizes | Where-Object { $_.Value -eq $new.Resolution }; if (-not $z -or [Math]::Abs(($z.W / $z.H) / ($script:w / $script:h) - 1) -gt 0.03) { throw "$g on $($x[0]): $($new.Resolution)" }; $n++ }
        else { Check $new.Resolution $old.Resolution "$g on $($x[0])"; Check $new.Quality4 $old.Quality4 "$g on $($x[0]), quality" }
    }
}
foreach ($v in '', '1080p', '1440p', '4k', '3440x1440') { Check (Get-SqResolution $v) $v 'Kept'; Check (Get-SqResolution $v $true) $v 'Kept, another engine' }
$script:w = 3440; $script:h = 1440
foreach ($g in @($SqGpus | ForEach-Object { $_.Key }) + 'other') { $v = Get-SqGpuValues $g 1440 -ScreenWidth 3440; "  $g on 3440x1440: $($v.Resolution) $($v.Quality4)" }
"$n checks passed"
