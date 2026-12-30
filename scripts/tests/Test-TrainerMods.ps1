<#
Story mode's mods in a Trainer session, on scratch folders (nothing is started but a small program made here): the switches
shared, the folder both kinds of mods are loaded from, Vice Living's part put in and taken out again.
#>
$ErrorActionPreference = 'Stop'
$here = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
. "$here\scripts\StoryMods.ps1"
. "$here\trainer\Runtime.ps1"
$t = Join-Path ([IO.Path]::GetTempPath()) ('sq-join-' + [guid]::NewGuid().ToString('N')); $n = 0
function Is($Name, $Got, $Want) { if ([string]$Got -cne [string]$Want) { throw "${Name}: got '$Got', want '$Want'" }; $script:n++ }
try {
    $root = "$t\trainer"; $stage = "$t\launcher\mods-session"; $bin = "$stage\bin"; $live = "$root\livingbin"
    foreach ($d in "$root\mods", "$root\data", "$bin\mods", "$bin\scripts\lib", "$live\plugins", "$live\scripts\lib", "$live\D3D12") { [void][IO.Directory]::CreateDirectory($d) }
    # The switches: story mode's file only, only these keys.
    $file = "$t\launcher\settings.json"
    '{"RealCars":"1","CarPicks":"double=own.cbr600rr","Homestead":"0","VisfSolo":"1","Crowd":"0.85","AudioDeviceName":"T\u00f6ne"}' | Set-Content $file -Encoding UTF8
    $defaults = @{ Wheelies = '0'; RealLogos = '0' }; $s = [ordered]@{ TrainerMode = '1'; RealCars = '0'; Homestead = '1'; VisfSolo = '1'; Crowd = '0.5' }
    Read-StoryMods $file $s $defaults
    Is 'read cars' $s.RealCars '1'; Is 'read pick' $s.CarPicks 'double=own.cbr600rr'; Is 'read off' $s.Homestead '0'; Is 'read not saved yet' $s.Wheelies '0'; Is 'VISF stays out' $s.VisfSolo '0'; Is 'own crowd' $s.Crowd '0.5'
    $s.Wheelies = '1'; Save-StoryMods $file $s
    $j = Get-Content $file -Raw -Encoding UTF8 | ConvertFrom-Json
    Is 'saved' $j.Wheelies '1'; Is 'VISF choice kept' $j.VisfSolo '1'; Is 'crowd kept' $j.Crowd '0.85'; Is 'name kept' $j.AudioDeviceName "T$([char]0xf6)ne"; Is 'nothing new' ($null -eq $j.PSObject.Properties['TrainerMode']) $true
    Is 'on together' (Get-SessionGraphics $s @{} $null).Count 0
    $o = Get-SessionGraphics $s @{ StoryMods = $false } $null; Is 'left out' "$($o.RealCars)$($o.Wheelies)" '00'
    $s.TrainerMode = '0'; $o = Get-SessionGraphics $s @{} $null; Is 'Trainer off' "$($o.RealCars)$($o.Wheelies)" '00'
    # The folder. The program says which path Windows gives it, as larp asks for its own.
    Add-Type -OutputType ConsoleApplication -OutputAssembly "$bin\squeegta.exe" -TypeDefinition 'using System; using System.Text; using System.Runtime.InteropServices; class P { [DllImport("kernel32", CharSet = CharSet.Unicode)] static extern uint GetModuleFileName(IntPtr m, StringBuilder b, uint n); static void Main() { var b = new StringBuilder(999); GetModuleFileName(IntPtr.Zero, b, 999); Console.Write(b); } }'
    Set-Content "$bin\vise.ini" 'story'; Set-Content "$bin\ViceHook.dll" 'second'; Set-Content "$bin\scripts\lib\ui.luau" 'story'; Set-Content "$bin\mods\opensix_lite.dll" 'cars'
    Set-Content "$root\mods\ViceHook.dll" 'first'
    foreach ($f in 'vise.ini', 'vise_core.dll', 'plugins\ViceLivingLink.asi', 'plugins\link.ini', 'scripts\lib\ui.luau', 'scripts\phone.luau', 'larp.exe', 'D3D12\D3D12Core.dll') { Set-Content "$live\$f" 'living' }
    Is 'no story mods: as before' (Join-StorySession $root $stage "$live\larp.exe" 'C:\e\squeegta.exe' 'C:\e\squeegta.exe' @{ Living = $true }) "$live\larp.exe"
    foreach ($round in 1, 2) {
        $exe = Join-StorySession $root $stage "$live\larp.exe" "$bin\squeegta.exe" 'C:\e\squeegta.exe' @{ Living = $true }
        Is 'program' $exe "$root\storybin\larp.exe"
        Is 'its own path' (& $env:ComSpec /d /c "`"$exe`"") $exe
        Is 'both mods folders' ((Test-Path "$(Split-Path (Split-Path $exe))\mods\ViceHook.dll") -and (Test-Path "$(Split-Path $exe)\mods\opensix_lite.dll")) $true
        Is 'one ViceHook' (Test-Path "$bin\ViceHook.dll") $false
        Is 'story file stays' "$(Get-Content "$bin\vise.ini")$(Get-Content "$bin\scripts\lib\ui.luau")" 'storystory'
        Is 'Living in' (@('vise_core.dll', 'plugins\ViceLivingLink.asi', 'scripts\phone.luau' | Where-Object { Test-Path "$bin\$_" }).Count) 3
        Set-Content "$bin\plugins\link.ini" "changed $round"; (Get-Item "$bin\plugins\link.ini").LastWriteTimeUtc = [DateTime]::UtcNow.AddMinutes($round)
        Clear-SqTrainerFiles $stage
        Is 'Living out' (@(Get-ChildItem $bin -Recurse -File | ForEach-Object Name | Sort-Object) -join ' ') 'larp.exe opensix_lite.dll squeegta.exe ui.luau vise.ini'
        Is 'its settings kept' (Get-Content "$live\plugins\link.ini") "changed $round"
    }
    # The mods folder moved or uninstalled: the link follows, nothing behind it is deleted with it.
    [IO.Directory]::Move("$t\launcher", "$t\moved"); $bin = "$t\moved\mods-session\bin"
    $exe = Join-StorySession $root "$t\moved\mods-session" "$live\larp.exe" "$bin\squeegta.exe" 'x' @{}
    Is 'link follows' (& $env:ComSpec /d /c "`"$exe`"") $exe; Is 'nothing lost' (Test-Path "$bin\mods\opensix_lite.dll") $true
    "Trainer with story mods: $n checks passed."
} finally {
    if (Test-Path "$t\trainer\storybin") { [IO.Directory]::Delete("$t\trainer\storybin") }
    Remove-Item -LiteralPath $t -Recurse -Force -ErrorAction SilentlyContinue
}
