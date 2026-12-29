# Exercises the updater's state transitions without network, repository writes or a launcher window.
$ErrorActionPreference = 'Stop'
$launcher = Join-Path (Split-Path -Parent $PSScriptRoot) 'Squeegeeta.ps1'
$tokens = $null; $errors = $null
$ast = [System.Management.Automation.Language.Parser]::ParseFile($launcher,[ref]$tokens,[ref]$errors)
if ($errors.Count) { throw "Launcher parser errors: $errors" }
foreach ($name in 'Stop-SqStartupFetch','Complete-SqStartupFetch') {
    $fn = $ast.Find({ param($node) $node -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq $name },$true)
    . ([scriptblock]::Create($fn.Extent.Text))
}
function Assert($condition,[string]$name) {
    if (-not $condition) { throw "FAIL: $name" }
    Write-Host "PASS: $name"
}
function git {
    if ($args -contains 'rev-list') { $global:LASTEXITCODE = 0; return $script:behind }
    if ($args -contains 'merge') { $script:merged++; $global:LASTEXITCODE = $script:mergeCode; return 'test merge' }
    throw "Unexpected git call: $args"
}
function Reset-Fetch([bool]$Exited,[int]$Code,[int]$Elapsed,[int]$Behind = 0) {
    $script:runUpdated = $false; $script:updateNote = 'Checking for updates...'
    $script:behind = $Behind; $script:merged = 0; $script:mergeCode = 0
    $script:startupFetchClock = [pscustomobject]@{ElapsedMilliseconds=$Elapsed}
    $script:startupFetch = [pscustomobject]@{HasExited=$Exited;ExitCode=$Code;Killed=$false;Disposed=$false;Waited=0}
    $script:startupFetch | Add-Member ScriptMethod WaitForExit { param($ms) $this.Waited=$ms; return $this.HasExited }
    $script:startupFetch | Add-Member ScriptMethod Kill { $this.Killed=$true; $this.HasExited=$true }
    $script:startupFetch | Add-Member ScriptMethod Dispose { $this.Disposed=$true }
    $script:fake = $script:startupFetch
}
Reset-Fetch $false 0 1000
Assert ((Complete-SqStartupFetch -AllowMerge) -eq $false -and $script:fake.Waited -eq 0 -and -not $script:fake.Disposed) 'Pending GUI fetch never waits'
Reset-Fetch $true 0 1000
Assert ((Complete-SqStartupFetch -AllowMerge) -eq $true -and $script:updateNote -eq 'Up to date.' -and $script:fake.Disposed) 'Current build; clean process disposal'
Reset-Fetch $false 0 15000
Assert ((Complete-SqStartupFetch) -eq $true -and $script:fake.Killed -and $script:updateNote -match 'timed out') 'Timeout terminates pending fetch'
Reset-Fetch $true 1 1000
Assert ((Complete-SqStartupFetch) -eq $true -and $script:updateNote -match 'failed' -and $script:merged -eq 0) 'Failed fetch never merges'
Reset-Fetch $true 0 1000 1
Assert ((Complete-SqStartupFetch) -eq $true -and -not $script:runUpdated -and $script:merged -eq 0 -and $script:updateNote -match 'Update available') 'Interacted GUI defers the update'
Reset-Fetch $true 0 1000 1
Assert ((Complete-SqStartupFetch -AllowMerge) -eq $true -and $script:runUpdated -and $script:merged -eq 1) 'Idle GUI applies fast-forward'
Reset-Fetch $true 0 1000 1
$script:mergeCode = 1
Assert ((Complete-SqStartupFetch -AllowMerge) -eq $true -and -not $script:runUpdated -and $script:updateNote -match 'not applied') 'Diverged or dirty checkout keeps existing build'
Reset-Fetch $false 0 14000
Assert ((Complete-SqStartupFetch -Wait -AllowMerge) -eq $true -and $script:fake.Waited -eq 1000 -and $script:fake.Killed) 'Headless Play wait is bounded'
Reset-Fetch $false 0 1000
Stop-SqStartupFetch
Assert ($script:fake.Killed -and $script:fake.Disposed -and $null -eq $script:startupFetch) 'Closing cancels initial fetch'
