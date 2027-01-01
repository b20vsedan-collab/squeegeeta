# Verifies the original installed script in a disposable staging directory.
param([Parameter(Mandatory)][string]$TwelveSource)
$ErrorActionPreference = 'Stop'
$root=Split-Path -Parent $PSScriptRoot
$script:sqScripts=$root
$script:sqStuntzFiles='bike_seats.luau','wheelie_pose_math.luau','wheelie_stance.luau'
function Check([bool]$ok,[string]$what) { if (-not $ok) { throw "FAIL: $what" }; "PASS: $what" }
foreach ($file in 'StoryMods.ps1','Squeegeeta.ps1') {
    $tokens=$null; $errors=$null
    $ast=[System.Management.Automation.Language.Parser]::ParseFile((Join-Path $root $file),[ref]$tokens,[ref]$errors)
    Check ($errors.Count -eq 0) "$file parses"
    if ($file -eq 'StoryMods.ps1') {
        foreach ($name in 'Set-SqTwelveStance','Repair-SqTwelveStance','Copy-SqNewer') {
            $fn=$ast.Find({param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq $name},$true)
            . ([scriptblock]::Create($fn.Extent.Text))
        }
    }
}
$source=(Resolve-Path -LiteralPath $TwelveSource).Path
$original=[IO.File]::ReadAllText($source)
$hash=(Get-FileHash -LiteralPath $source).Hash
$text=Set-SqTwelveStance $original $true
$vendorPart = $text.Substring(0, $text.IndexOf('-- sq-wheelie-stance begin')).TrimEnd()
$vendorPart = $vendorPart.Replace('local STANDARD = { on = true, stances = true, height =', 'local STANDARD = { on = true, height =')
$vendorPart = [regex]::Replace($vendorPart, '\r?\n                toggle\("StuntzMode", "stances", [^\r\n]+\),', '')
$free='if dial.button == 1 or up ~= nil and dial.stances == true then'
Check ($vendorPart.Contains($free)) 'R1 does not drop the bike while the wheel is up'
$vendorPart = $vendorPart.Replace($free, 'if dial.button == 1 then')
$held=' if up ~= nil and up.sqGas then gas = up.sqGas end'
Check ($vendorPart.Contains('= controls()'+$held) -and $text.Contains('if up then up.sqGas = gas end')) 'The clutch holds the gas the assist goes by'
$vendorPart = $vendorPart.Replace($held, '')
Check ($vendorPart -ceq $original.TrimEnd()) 'Vendor physics and settings unchanged except the stance toggle, R1 and the clutch'
Check ($text.Contains('stances = true') -and $text.Contains('toggle("StuntzMode", "stances",') -and $text.Contains('vise.log("StuntzMode: ready")') -and $text.Contains('dial.on and dial.stances == true and not fault')) 'StuntzMode persists in vendor settings and gates all pose updates'
Check ($text.Contains('up ~= nil, true, dial.height)')) 'Camera enabled only at requested patch site'
Check ($text.Contains('sqPose.bind_ui(UI, function()')) 'Contextual HUD registered through existing vendor UI tick'
Check ((Set-SqTwelveStance $text $true) -ceq $text) 'Patch is idempotent'
$legacy=[regex]::Replace($text,'(?<="stances", ")[^"\r\n]*','Enables manual Circle/B knee-knocker or Square/X stand-up. Sitting uses the stock animation.')
Check ($legacy -cne $text) 'An older help text is what gets migrated'
Check ((Set-SqTwelveStance $legacy.Replace('toggle("StuntzMode"','toggle("Rider Stances"') $true) -ceq $text) 'The row''s name of before is replaced'
Check ((Set-SqTwelveStance $legacy $true) -ceq $text) 'Legacy auto-stance help text migrates without duplicate settings'

$off=Set-SqTwelveStance $text $false
Check ($off.Contains('up ~= nil, false, dial.height)') -and ([regex]::Matches($off,'-- sq-wheelie-stance begin').Count -eq 1)) 'Knee Down disabled: no camera offset; one stance controller'
$with=Set-SqTwelveStance $text $true 'double=own.cbr600rr,x="),os.exit(,carbonrs=own.zx6r'
Check ($with.Contains('sqPose.bikes("double=own.cbr600rr,carbonrs=own.zx6r")') -and $text.Contains('sqPose.bikes("")')) 'Picked bikes reach the poses, and nothing else does'
$seats=[IO.File]::ReadAllText((Join-Path $root 'mods\stuntzmode\bike_seats.luau'))
Check ($seats.Contains('["own.cbr600rr"]') -and $seats.Contains('["own.zx6r"]') -and $seats.Contains('["own.zx636"]') -and $seats.Contains('["own.fireblade"]') -and $seats.Contains('["own.rsv4"]')) 'Every converted bike has measured seats'
$rejected=$false; try { Set-SqTwelveStance 'unknown' $true } catch { $rejected=$true }
Check $rejected 'Unknown vendor revision rejected'
$stance=[IO.File]::ReadAllText((Join-Path $root 'mods\stuntzmode\wheelie_stance.luau'))
Check (-not $stance.Contains('coroutine.create') -and -not $stance.Contains('coroutine.resume')) 'Restricted VISE sandbox needs no coroutine API'
Check ($stance.Contains('pad_just_pressed("Y")') -and $stance.Contains('"VEH_EXIT"') -and $stance.Contains('"ENTER"')) 'Triangle is a pose, not a jump off the bike'
Check ($stance.Contains('pad_just_pressed("B")') -and $stance.Contains('pad_just_pressed("X")') -and $stance.Contains('pad_just_pressed("A")') -and $stance.Contains('pad_just_pressed("RS")')) 'Circle/B, Square/X, Cross/A and R3 context'
$tmp=[IO.Path]::GetTempPath()
$stage=Join-Path $tmp ('sq-wheelie-stance-'+[guid]::NewGuid())
try {
    $file=Join-Path $stage 'bin\scripts\TwelveOClock.luau'
    [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($file))
    [IO.File]::WriteAllText($file,$original)
    $time=[DateTime]::UtcNow.AddDays(-1); [IO.File]::SetLastWriteTimeUtc($file,$time)
    Repair-SqTwelveStance $stage $true
    Check ([IO.File]::ReadAllText($file) -ceq $text) 'Session staged correctly'
    Check ([IO.File]::GetLastWriteTimeUtc($file) -eq $time) 'Vendor timestamp preserved'
    foreach ($name in 'bike_seats.luau','wheelie_pose_math.luau','wheelie_stance.luau') {
        Check ((Get-FileHash (Join-Path $stage "bin\scripts\lib\$name")).Hash -eq (Get-FileHash (Join-Path $root "mods\stuntzmode\$name")).Hash) "$name staged through existing launcher"
    }
    Repair-SqTwelveStance $stage $true
    Check ([IO.File]::ReadAllText($file) -ceq $text) 'Repeated Play does not duplicate callbacks'
    Check ((Get-FileHash -LiteralPath $source).Hash -eq $hash) 'Installed source untouched'
} finally {
    if (Test-Path -LiteralPath $stage) {
        $resolved=(Resolve-Path -LiteralPath $stage).Path
        if ($resolved.StartsWith($tmp,[StringComparison]::OrdinalIgnoreCase) -and (Split-Path -Leaf $resolved) -like 'sq-wheelie-stance-*') { Remove-Item -LiteralPath $resolved -Recurse -Force }
    }
}
