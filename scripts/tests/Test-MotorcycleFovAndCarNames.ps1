# Offline regression check for the camera preference and stable car names (no game files changed).
$ErrorActionPreference = 'Stop'
$here = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
function Import-TestFunction([string]$file, [string]$name) {
    $tokens = $null; $errors = $null
    $ast = [System.Management.Automation.Language.Parser]::ParseFile($file, [ref]$tokens, [ref]$errors)
    if ($errors) { throw "$file : $errors" }
    $fn = $ast.Find({ param($node) $node -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq $name }, $true)
    if (-not $fn) { throw "Missing $name" }
    return $fn.Extent.Text
}
$story = Join-Path $here 'scripts\StoryMods.ps1'
foreach ($name in 'Get-SqOwnFolder', 'Get-SqOwnCars', 'Resolve-SqCrxChoice', 'Set-SqMotorcycleFovOnce') {
    . ([scriptblock]::Create((Import-TestFunction $story $name)))
}
. ([scriptblock]::Create((Import-TestFunction (Join-Path $here 'scripts\Squeegeeta.ps1') 'Set-KeyLines')))
function Check([string]$what, [bool]$ok) { if (-not $ok) { throw "FAIL: $what" }; "PASS: $what" }
$t = Join-Path ([IO.Path]::GetTempPath()) ("sq-camera-names-" + [guid]::NewGuid())
try {
$stage = Join-Path $t 'launcher\mods-session'
$data = Join-Path $t 'data'
$ini = Join-Path $data '7952987A\settings.ini'
[void][IO.Directory]::CreateDirectory((Split-Path $ini))
[void][IO.Directory]::CreateDirectory((Join-Path $t 'launcher\own-cars'))
[IO.File]::WriteAllText($ini, "[picture]`nfov_first_vehicle = 105`nfov_third_vehicle = 95`n[other]`nfov_first_vehicle = 85`n")
Set-SqMotorcycleFovOnce $stage $data
$txt = [IO.File]::ReadAllText($ini)
Check '105 to 120, third person and other section untouched' ($txt -match 'fov_first_vehicle = 120' -and $txt -match 'fov_third_vehicle = 95' -and $txt -match 'fov_first_vehicle = 85')
Set-KeyLines $ini 'picture' @{ fov_first_vehicle = '118' }
$hash = (Get-FileHash $ini).Hash
Set-SqMotorcycleFovOnce $stage $data
Check 'subsequent manual FOV choice stays' ((Get-FileHash $ini).Hash -eq $hash)
Set-SqMotorcycleFovOnce (Join-Path $t 'other-stage') $data
Check 'existing custom FOV is preserved' ((Get-FileHash $ini).Hash -eq $hash)
Set-KeyLines $ini 'picture' @{ fov_first_vehicle = 'default' }
Set-SqMotorcycleFovOnce (Join-Path $t 'fresh-stage') $data
Check 'default migrated to 120' ([IO.File]::ReadAllText($ini) -match 'fov_first_vehicle = 120')
$prior = Join-Path $t 'prior-stage'
[void][IO.Directory]::CreateDirectory($prior)
[IO.File]::WriteAllText((Join-Path $prior 'motorcycle-fov.applied'), 'Motorcycle camera preference: 110 degrees; manual F10 values preserved.')
Set-KeyLines $ini 'picture' @{ fov_first_vehicle = '110' }
Set-SqMotorcycleFovOnce $prior $data
Check '110 migrated to 120 even with old preference marker' ([IO.File]::ReadAllText($ini) -match 'fov_first_vehicle = 120')
$prior = Join-Path $t 'prior-115'
[void][IO.Directory]::CreateDirectory($prior)
[IO.File]::WriteAllText((Join-Path $prior 'motorcycle-fov-115.applied'), 'x')
Set-KeyLines $ini 'picture' @{ fov_first_vehicle = '115' }
Set-SqMotorcycleFovOnce $prior $data
Check '115 of the last preference migrated to 120' ([IO.File]::ReadAllText($ini) -match 'fov_first_vehicle = 120')

$dir = Join-Path $t 'launcher\own-cars'
[IO.File]::WriteAllText((Join-Path $dir 'own.bin'), 'fixture')
$list = Join-Path $dir 'own-cars.txt'
$line = 'redirect AA 11 22 fixture 02 aa'
$rows = @("elegy`tr34`tNissan Skyline GT-R V-Spec II (R34) V5`t$line", "blista2`tcrx91`tHonda CR-X SiR (1991) Forza V35`t$line", "double`tcbr600rr`tHonda CBR600RR (2007)`t$line")
[IO.File]::WriteAllLines($list, $rows)
$hash = (Get-FileHash $list).Hash
$cars = @(Get-SqOwnCars $stage)
Check 'R34 name preserves V-Spec and drops build suffix' (($cars | Where-Object Key -eq 'r34').Name -eq 'Nissan Skyline GT-R V-Spec II (R34)')
Check 'CRX stable name and original year preserved' (($cars | Where-Object Key -eq 'crx91').Name -eq 'Honda CR-X SiR (1991)')
Check 'CBR name unchanged' (($cars | Where-Object Key -eq 'cbr600rr').Name -eq 'Honda CBR600RR (2007)')
Check 'old CRX choice migrated by stable key' ((Resolve-SqCrxChoice $stage @('blista2=own.crxhybrid','elegy=own.r34')) -join ',' -eq 'blista2=own.crx91,elegy=own.r34')
Check 'pack list hash, redirects and keys unmodified' ((Get-FileHash $list).Hash -eq $hash -and ($cars.Key -join ',') -eq 'r34,crx91,cbr600rr' -and @($cars | Where-Object Line -ne $line).Count -eq 0)
'All checks passed.'
} finally {
    if (Test-Path -LiteralPath $t) {
        $resolved = (Resolve-Path -LiteralPath $t).Path
        $base = (Resolve-Path -LiteralPath ([IO.Path]::GetTempPath())).Path.TrimEnd('\')
        if ($resolved.StartsWith($base + '\sq-camera-names-', [StringComparison]::OrdinalIgnoreCase)) {
            Remove-Item -LiteralPath $resolved -Recurse -Force
        }
    }
}
