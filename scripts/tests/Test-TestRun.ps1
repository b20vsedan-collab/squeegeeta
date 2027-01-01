<#
The Test run button's parts (January 1), on a scratch folder: the card's readings come in, a run that ended gives them in its ZIP.
Starts no game. The ZIP goes to the scratch folder, not the desktop. Without an NVIDIA card only the parts that need none are checked.
#>
$ErrorActionPreference = 'Stop'
$scripts = Split-Path -Parent $PSScriptRoot; $here = Split-Path -Parent $scripts
. (Join-Path $scripts 'SetupCheck.ps1')
$ast = [Management.Automation.Language.Parser]::ParseFile((Join-Path $scripts 'Squeegeeta.ps1'), [ref]$null, [ref]$null)
$n = 0; function Check($Got, $Want, $What) { if ([string]$Got -ne [string]$Want) { throw "${What}: '$Got', not '$Want'" }; $script:n++ }
$home_ = Join-Path $env:TEMP ('sqtest-' + [guid]::NewGuid()); [void][IO.Directory]::CreateDirectory("$home_\logs"); $larpExe = 'none'
function Get-SqVersion { 'test' }
try {
    foreach ($f in 'Step-Run', 'Step-CardLog', 'Copy-Shared', 'Save-Run', 'Set-TestRun', 'Test-SqWindowOld') {
        $def = $ast.Find({ param($a) $a -is [Management.Automation.Language.FunctionDefinitionAst] -and $a.Name -eq $f }.GetNewClosure(), $true)
        . ([scriptblock]::Create($def.Extent.Text.Replace("[Environment]::GetFolderPath('Desktop')", '$home_')))
    }
    $fields = $ast.Find({ param($a) $a -is [Management.Automation.Language.AssignmentStatementAst] -and $a.Left.Extent.Text -eq '$cardFields' }, $true); . ([scriptblock]::Create($fields.Extent.Text))
    'log' | Set-Content "$home_\logs\play.log"
    $shell = Start-Process powershell.exe -ArgumentList '-NoProfile', '-Command', 'Start-Sleep 4' -WindowStyle Hidden -PassThru; [void]$shell.Handle
    $run = [pscustomobject]@{ Shell = $shell; Larp = $null; Log = "$home_\logs\play.log"; Started = (Get-Date); Stamp = 'x'; Settings = @{}; Cache = "$home_\c"; Data = "$home_\d"
        Maximize = $false; Maximized = $false; Env = @{}; Done = $false; Profile = ''; Test = $true; CardLog = "$home_\logs\card-x.csv"; CardAsk = $null; CardNext = (Get-Date) }
    $steps = 0; while (-not (Step-Run $run) -and $steps -lt 120) { Start-Sleep -Milliseconds 250; $steps++ }
    Check $shell.HasExited $true 'Ended'
    $zip = Save-Run $run 'Test run'; Add-Type -AssemblyName System.IO.Compression.FileSystem
    $z = [IO.Compression.ZipFile]::OpenRead($zip); $names = @($z.Entries | ForEach-Object Name); $z.Dispose()
    Check ($names -contains '01-play.log') $true 'Log in the ZIP'; Check ($names -contains 'run.json') $true 'run.json in the ZIP'
    if (Get-SqNvidiaSmi) {
        Check ($names -contains '02-card-x.csv') $true 'Card in the ZIP'
        $rows = @(Get-Content $run.CardLog | ConvertFrom-Csv); Check ($rows.Count -ge 1) $true 'Card rows'
        Check ($rows[0].'clocks.gr' -match '^\d+ MHz$') $true "Clock ($($rows[0].'clocks.gr'))"; Check ($rows[0].'power.draw' -match ' W$') $true 'Power'; Check ($rows[0].'clocks_throttle_reasons.active' -match '^0x') $true 'Reasons'
    }
    # What the run is started with: recorded over before the end, the options ones the game has, their halves all different.
    $e = @{ LARP_SQ_LOW_PROFILE = '1' }; Set-TestRun $e 'C:\x\p.txt' $true
    Check $e.LARP_PROFILE '0,240,20,C:\x\p.txt' 'Recording'; Check $e.ContainsKey('LARP_SQ_LOW_PROFILE') $false 'No other recording'; Check $e.LARP_CARD_TIMES '1' 'Card timing'
    $known = Get-Content -LiteralPath (Join-Path $here 'crates\larp-game\src\settings.rs') -Raw
    $abs = @($e.LARP_AB_SETTING -split ','); foreach ($x in $abs) { Check ($known -match "untested\(`"$(($x -split ':')[0])`".*When::Now\)") $true "Changes at once: $x" }
    Check @($abs | ForEach-Object { ($_ -split ':')[3] } | Select-Object -Unique).Count $abs.Count 'Halves'
    # A window from before the files that are there now.
    if (Get-Command git -ErrorAction SilentlyContinue) {
        $g = Join-Path $home_ 'repo'; [void][IO.Directory]::CreateDirectory("$g\scripts"); $ErrorActionPreference = 'Continue'
        $save = { param($f, $t) $t | Set-Content "$g\$f"; & git -C $g add -A 2>$null; & git -C $g -c user.name=t -c user.email=t@t -c commit.gpgsign=false commit -qm x 2>$null; & git -C $g rev-parse HEAD }
        & git -C $g init -q 2>$null; $one = & $save 'scripts\a.ps1' '1'; $two = & $save 'engine.rs' '2'; $ErrorActionPreference = 'Stop'
        Check (Test-SqWindowOld $g $two) $false 'The same'; Check (Test-SqWindowOld $g $one) $false 'Only the engine is newer'
        $ErrorActionPreference = 'Continue'; [void](& $save 'scripts\a.ps1' '3'); $ErrorActionPreference = 'Stop'
        Check (Test-SqWindowOld $g $two) $true 'The launcher is newer'; Check (Test-SqWindowOld $g '') $false 'Not known'
    }
    # An ordinary run asks the card nothing.
    $run.Test = $false; $run.CardAsk = $null; $run.CardNext = Get-Date; [void](Step-Run $run); Check ($null -eq $run.CardAsk) $true 'Play asks nothing'
} finally { Remove-Item -LiteralPath $home_ -Recurse -Force }
"$n checks passed"
