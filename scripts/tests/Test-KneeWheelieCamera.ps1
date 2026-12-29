# Read-only input: the user's installed Knee Down v1.0 file (not shipped in this repository).
param([Parameter(Mandatory)][string]$KneeSource, [string]$LuaCommand)
$ErrorActionPreference = 'Stop'
$story = Join-Path (Split-Path -Parent $PSScriptRoot) 'StoryMods.ps1'
$tokens = $null; $errors = $null
$ast = [System.Management.Automation.Language.Parser]::ParseFile($story,[ref]$tokens,[ref]$errors)
if ($errors.Count) { throw "StoryMods parser errors: $errors" }
foreach ($name in 'Set-SqKneeWheelieCamera','Repair-SqKnee') {
    $fn = $ast.Find({param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq $name},$true)
    if (-not $fn) { throw "Missing $name" }
    . ([scriptblock]::Create($fn.Extent.Text))
}
function Check([bool]$ok,[string]$what) {
    if (-not $ok) { throw "FAIL: $what" }
    "PASS: $what"
}
$original = [IO.File]::ReadAllText((Resolve-Path -LiteralPath $KneeSource).Path)
$patched = Set-SqKneeWheelieCamera $original
$marker = '-- Squeegeeta: first-person wheelie horizon'
Check ($patched.Contains($marker)) 'Actual local v1.0 file patched'
Check ((Set-SqKneeWheelieCamera $patched) -ceq $patched) 'Repeat apply is byte-identical as text'
Check ($patched.Substring(0,$patched.IndexOf('local g_on = false')) -ceq $original.Substring(0,$original.IndexOf('local g_on = false'))) 'All user camera settings are untouched'
$gate = 'if not sq_game_camera_allowed(fp_mode, faded_in, t < blocked_until, fp_ok, g_on, fail_time, OFF_DELAY) then'
Check ($patched.Contains('local fp_mode = MODE == "game" and call("CAMERA::_IS_IN_FULL_FIRST_PERSON_MODE", "->b") == true') -and $patched.Contains($gate) -and $patched.IndexOf($gate) -lt $patched.IndexOf('local WSET =')) 'Explicit first-person native gates camera writes'
Check ($patched.Contains('call("VEHICLE::IS_VEHICLE_ON_ALL_WHEELS", "h->b", veh_h)') -and $patched.Contains('local set_pitch = clamp(gaze_pitch + g_look_pitch + want_pitch')) 'Lifted wheel detection and corrected camera target'
Check ($patched.Contains('g_look_pitch += ry * math.rad(LOOK_SPEED * 0.6) * dt')) 'Normal controller look is preserved'
$unsupported = $original.Replace('local bike_pitch = num(_rpitch)','local bike_pitch = 0')
$rejected = $false
try { [void](Set-SqKneeWheelieCamera $unsupported) } catch { $rejected = $true }
Check $rejected 'Unknown script is rejected instead of partially patching'
$tempRoot = [IO.Path]::GetTempPath()
$stage = Join-Path $tempRoot ('sq-knee-wheelie-' + [guid]::NewGuid())
try {
    $script:sqKnee = @{File='bike_camera.luau'}
    $kept = Join-Path $stage 'kneedown\bike_camera.luau'
    $session = Join-Path $stage 'bin\scripts\bike_camera.luau'
    foreach($f in $kept,$session) {
        [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($f))
        [IO.File]::WriteAllText($f,$original)
    }
    $time = [DateTime]::UtcNow.AddDays(-1)
    [IO.File]::SetLastWriteTimeUtc($session,$time)
    Repair-SqKnee $stage
    Check (([IO.File]::ReadAllText($session)).Contains($marker) -and ([IO.File]::ReadAllText($kept) -ceq $original)) 'Session script only; retained source untouched'
    Check ([IO.File]::GetLastWriteTimeUtc($session) -eq $time) 'Session timestamp preserved for user-settings sync'
    $hash = (Get-FileHash -LiteralPath $session).Hash
    Repair-SqKnee $stage
    Check ((Get-FileHash -LiteralPath $session).Hash -eq $hash) 'Repeated Play does not accumulate edits'
    if ($LuaCommand) {
        $a = $patched.IndexOf('local function sq_game_camera_allowed(')
        $b = $patched.IndexOf('-- Head hiding',$a)
        $helper = $patched.Substring($a,$b-$a)
        $math = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'Test-KneeWheelieMath.lua'))
        $test = Join-Path $stage 'math.lua'
        [IO.File]::WriteAllText($test,$helper+[Environment]::NewLine+$math)
        & $LuaCommand $test
        if ($LASTEXITCODE -ne 0) { throw 'Lua wheelie math tests failed.' }
    }
} finally {
    if (Test-Path -LiteralPath $stage) {
        $resolved = (Resolve-Path -LiteralPath $stage).Path
        if ($resolved.StartsWith($tempRoot,[StringComparison]::OrdinalIgnoreCase) -and (Split-Path -Leaf $resolved) -like 'sq-knee-wheelie-*') {
            Remove-Item -LiteralPath $resolved -Recurse -Force
        }
    }
}
