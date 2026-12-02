[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$GameDir,
    [ValidateRange(0, 86400)][int]$DetailAt,
    [string]$OutputDir = (Join-Path ([IO.Path]::GetTempPath()) 'squeegeeta-captures'),
    [ValidateSet('1920x1080', '2560x1440', '3840x2160')][string]$GameResolution,
    [switch]$NvidiaReference,
    [switch]$NvidiaDlssOff,
    [switch]$NvidiaCompatibleLists,
    [switch]$KeepLargeGpuWrites,
    [switch]$OnDemandMips,
    [ValidateRange(1, 1000)][int]$TextureStageMs
)

$ErrorActionPreference = 'Stop'
$repo = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$runId = [DateTime]::UtcNow.ToString('yyyyMMdd-HHmmss') + '-' + [Guid]::NewGuid().ToString('N').Substring(0, 8)
$capture = (New-Item -ItemType Directory -Path (Join-Path $OutputDir "squeegeeta-$runId") -Force).FullName
$archive = "$capture.zip"
$manifest = [ordered]@{ schema = 1; created_utc = [DateTime]::UtcNow.ToString('o') }

function Get-CrashLogs([string]$DataRoot) {
    if (Test-Path -LiteralPath $DataRoot -PathType Container) {
        foreach ($title in (Get-ChildItem -LiteralPath $DataRoot -Directory)) {
            $log = Join-Path $title.FullName 'crashes.log'
            if ($title.Name -match '^[0-9a-fA-F]{8}$' -and (Test-Path -LiteralPath $log -PathType Leaf)) {
                Get-Item -LiteralPath $log
            }
        }
    }
}

function Save-NewCrashes([string]$DataRoot, [hashtable]$Before) {
    foreach ($log in (Get-CrashLogs $DataRoot)) {
        $offset = 0L
        if ($Before.ContainsKey($log.FullName) -and $log.Length -ge $Before[$log.FullName]) {
            $offset = $Before[$log.FullName]
        }
        if ($log.Length -eq $offset) { continue }
        $newLog = Join-Path $capture "crash-$($log.Directory.Name).log"
        $source = [IO.File]::Open($log.FullName, 'Open', 'Read', 'ReadWrite')
        try {
            $source.Position = $offset
            $destination = [IO.File]::Create($newLog)
            try { $source.CopyTo($destination) } finally { $destination.Dispose() }
        } finally { $source.Dispose() }
    }
}

function Start-GpuSampler {
    $smi = Get-Command nvidia-smi.exe -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($smi) { $smiPath = $smi.Source }
    elseif ($env:ProgramFiles) { $smiPath = Join-Path $env:ProgramFiles 'NVIDIA Corporation\NVSMI\nvidia-smi.exe' }
    if ($smiPath -and (Test-Path -LiteralPath $smiPath -PathType Leaf)) {
        $fields = 'timestamp,index,pci.bus_id,name,driver_version,utilization.gpu,utilization.memory,memory.total,memory.used,clocks.current.graphics,clocks.current.memory,temperature.gpu,power.draw'
        return Start-Process -FilePath $smiPath -ArgumentList "--query-gpu=$fields --format=csv,nounits --loop=1" `
            -RedirectStandardOutput (Join-Path $capture 'gpu.csv') -RedirectStandardError (Join-Path $capture 'gpu-sampler.log') `
            -NoNewWindow -PassThru
    }
}

function Get-NvidiaReference([string]$Root) {
    # trustno1-coder/VIctory-NVIDIA left GitHub (checked 2026-12-02); compare with Test-Fork.ps1 -Fork foxhound or mandy.
    throw 'The pinned NVIDIA reference is no longer on GitHub. Use scripts\Test-Fork.ps1 -Fork foxhound or -Fork mandy to compare.'
    $revision = 'f4608f0c5d139e0da4f9a47ecfd4be833d264a39'
    $source = Join-Path $Root $revision
    if (-not (Test-Path -LiteralPath (Join-Path $source '.git'))) {
        [void](New-Item -ItemType Directory -Path $source -Force)
        & git -C $source init --quiet
        if ($LASTEXITCODE -ne 0) { throw 'Could not initialize the NVIDIA reference checkout.' }
    }
    $current = & git -C $source rev-parse --quiet --verify HEAD
    if ($LASTEXITCODE -ne 0) {
        & git -C $source fetch --depth 1 https://github.com/trustno1-coder/VIctory-NVIDIA.git $revision
        if ($LASTEXITCODE -ne 0) { throw 'Could not fetch the pinned NVIDIA reference.' }
        & git -C $source checkout --quiet --detach FETCH_HEAD
        if ($LASTEXITCODE -ne 0) { throw 'Could not check out the NVIDIA reference.' }
        $current = & git -C $source rev-parse HEAD
    }
    if ($current -ne $revision -or (& git -C $source status --porcelain)) {
        throw "The NVIDIA reference checkout must match $revision with a clean worktree."
    }
    $source
}

function Initialize-NvidiaDlss([string]$Runner, [string]$Root) {
    $sdkHome = Join-Path $Root 'sdk-home'
    $streamline = Join-Path $sdkHome 'nvidia-sdk\Streamline\bin\x64'
    if (-not (Test-Path -LiteralPath (Join-Path $streamline 'sl.interposer.dll'))) {
        Write-Host 'Downloading DLSS through the NVIDIA reference launcher.'
        $setup = New-Object System.Diagnostics.ProcessStartInfo
        $setup.FileName = $Runner
        $setup.Arguments = 'get-dlss'
        $setup.UseShellExecute = $false
        $setup.EnvironmentVariables['VICTORY_HOME'] = $sdkHome
        $process = [Diagnostics.Process]::Start($setup)
        try {
            $process.WaitForExit()
            if ($process.ExitCode -ne 0) { throw "DLSS setup failed with exit code $($process.ExitCode)." }
        } finally { $process.Dispose() }
    }
    if (-not (Test-Path -LiteralPath (Join-Path $streamline 'sl.interposer.dll'))) {
        throw 'DLSS setup did not produce the Streamline runtime.'
    }
    $streamline
}

function Invoke-CaptureRun([switch]$Detailed) {
    if ($env:OS -ne 'Windows_NT') { throw 'Live performance capture requires Windows.' }
    $game = (Resolve-Path -LiteralPath $GameDir).Path
    $gameExe = Get-Item -LiteralPath (Join-Path $game 'game_scarlett_master.exe')
    $manifest.title_exe_bytes = $gameExe.Length
    $manifest.title_exe_modified_utc = $gameExe.LastWriteTimeUtc.ToString('o')
    $manifest.console = 'series-x'
    $manifest.time_zone = [TimeZoneInfo]::Local.Id
    $manifest.adapters = @(Get-CimInstance Win32_VideoController -ErrorAction SilentlyContinue | Select-Object Name, DriverVersion)
    $manifest.cpu = @(Get-CimInstance Win32_Processor -ErrorAction SilentlyContinue | Select-Object Name, NumberOfCores, NumberOfLogicalProcessors)
    $manifest.os = Get-CimInstance Win32_OperatingSystem -ErrorAction SilentlyContinue | Select-Object Caption, Version, BuildNumber, TotalVisibleMemorySize

    $source = $repo
    if (($NvidiaDlssOff -or $NvidiaCompatibleLists) -and -not $NvidiaReference) {
        throw 'NVIDIA launcher overrides require -NvidiaReference.'
    }
    if ($NvidiaReference -and ($KeepLargeGpuWrites -or $OnDemandMips -or $TextureStageMs)) {
        throw 'Texture and writeback overrides apply to the Squeegeeta build.'
    }
    if ($NvidiaReference) {
        $referenceRoot = Join-Path $env:LOCALAPPDATA 'squeegeeta\nvidia-reference'
        if ($Detailed -or ($GameResolution -and $GameResolution -ne '2560x1440')) {
            throw 'The NVIDIA reference comparison uses the 1440p release preset.'
        }
        $source = Get-NvidiaReference $referenceRoot
        $manifest.reference = 'trustno1-coder/VIctory-NVIDIA'
    }

    $buildProfile = 'release'
    $features = @()
    if ($NvidiaReference) { $features = @('--target-dir', (Join-Path $source 'target')) }
    if ($Detailed) {
        $buildProfile = 'diag'
        $features = @('--features', 'diagnostics')
        $manifest.detail_at_seconds = $DetailAt
    }
    $manifest.profile = $buildProfile
    $manifest.git_commit = & git -C $source rev-parse HEAD
    if ($LASTEXITCODE -ne 0) { throw 'Could not read the checked-out commit.' }
    $manifest.git_dirty = [bool](& git -C $source status --porcelain)
    Write-Host "Building the $buildProfile capture executable."
    Push-Location $source
    try {
        & cargo build --locked --profile $buildProfile -p victory @features
        if ($LASTEXITCODE -ne 0) { throw "Cargo build failed with exit code $LASTEXITCODE." }
    } finally { Pop-Location }

    $target = if ($NvidiaReference) { 'target' } else { $env:CARGO_TARGET_DIR }
    if (-not $target) { $target = 'target' }
    if (-not [IO.Path]::IsPathRooted($target)) { $target = Join-Path $source $target }
    $runner = (Resolve-Path -LiteralPath (Join-Path (Join-Path $target $buildProfile) 'victory.exe')).Path
    $manifest.runner_sha256 = (Get-FileHash -LiteralPath $runner -Algorithm SHA256).Hash
    $start = New-Object System.Diagnostics.ProcessStartInfo
    $start.FileName = $env:ComSpec
    $start.Arguments = '/d /c Play-VIctory.cmd > "%VICTORY_PERF_DIR%\victory.log" 2>&1'
    $start.WorkingDirectory = $source
    $start.UseShellExecute = $false
    $envVars = $start.EnvironmentVariables
    $envVars['NO_COLOR'] = '1'
    if ($KeepLargeGpuWrites) { $envVars['VICTORY_WC_NO_BACK'] = '1' }
    if ($OnDemandMips) { $envVars['VICTORY_LEVELS_ON_DEMAND'] = '1' }
    if ($TextureStageMs) {
        $envVars['VICTORY_TEXTURE_STAGE_MS'] = [string]$TextureStageMs
        $envVars['VICTORY_TEXTURE_CATCHUP'] = '0'
    }
    $envVars['VICTORY_GAME_DIR'] = $game
    $envVars['VICTORY_RUNNER'] = $runner
    $envVars['VICTORY_PERF_DIR'] = $capture
    if ($GameResolution) { $envVars['VICTORY_OUTPUT'] = $GameResolution }
    elseif (-not $NvidiaReference) { $envVars['VICTORY_OUTPUT'] = '2560x1440' }
    $envVars['VICTORY_LOG'] = 'warn,victory_gpu::host=info,victory_gpu::tiles=info,victory_gpu::land=info,victory_gpu::shadow=info,victory_gpu::queue=info,victory_gpu::residency=info,victory_gpu::descriptor=info,victory_gpu::pipeline=info,victory_gpu::texture=info'
    $root = Join-Path $env:LOCALAPPDATA 'squeegeeta\doubleghosty'
    $defaults = @{
        VICTORY_DATA_DIR = (Join-Path $root 'data')
        VICTORY_CACHE_DIR = (Join-Path $root 'cache')
        VICTORY_SNAPSHOT_STREAM = '1'
        VICTORY_CARD_BUFFERS_MIN_KB = '1024'
        VICTORY_CARD_BUFFERS_MB = '640'
        VICTORY_CARD_BUFFERS_LARGE_RESERVE_MB = '128'
        VICTORY_CARD_HASH_TREE = '0'
    }
    foreach ($key in $defaults.Keys) {
        if (-not $envVars[$key]) { $envVars[$key] = $defaults[$key] }
    }
    if ($NvidiaReference) {
        $dlssMode = if ($NvidiaDlssOff) { 'off' } else { 'quality' }
        $listOptions = if ($NvidiaCompatibleLists) { ' --set VICTORY_THIN=0 --set VICTORY_JOIN_PARTS=0' } else { '' }
        $start.Arguments = '/d /s /c ""%VICTORY_RUNNER%" play "%VICTORY_GAME_DIR%\game_scarlett_master.exe" --res 1440 --dlss {0} --no-framegen-ready --set VICTORY_MFG_UNLOCKER=0{1} < NUL > "%VICTORY_PERF_DIR%\victory.log" 2>&1"' -f $dlssMode, $listOptions
        $envVars['VICTORY_HOME'] = Join-Path $referenceRoot ('run-' + $runId)
        $envVars['VICTORY_DATA_DIR'] = Join-Path $referenceRoot 'data'
        $envVars['VICTORY_CACHE_DIR'] = Join-Path $referenceRoot 'cache'
        $envVars.Remove('VICTORY_CONFIG')
        $envVars.Remove('VICTORY_STREAMLINE_DIR')
        if (-not $NvidiaDlssOff) {
            $envVars['VICTORY_STREAMLINE_DIR'] = Initialize-NvidiaDlss $runner $referenceRoot
        }
        $manifest.requested_output = '2560x1440'
        $manifest.requested_dlss = $dlssMode
        $manifest.compatible_lists = [bool]$NvidiaCompatibleLists
        $manifest.frame_generation = 'off'
    }
    foreach ($key in @('VICTORY_GPU_TIMING','VICTORY_D3D12_DEBUG','VICTORY_D3D12_GBV','VICTORY_D3D12_DRED','VICTORY_PROFILE','VICTORY_TIMELINE','VICTORY_CAPTURE','VICTORY_RECORD','VICTORY_PANEL')) {
        $envVars.Remove($key)
    }
    if ($Detailed) {
        $envVars['VICTORY_D3D12_DRED'] = 'light'
        $envVars['VICTORY_PROFILE'] = "$DetailAt,$($DetailAt + 10),20,$(Join-Path $capture 'cpu-profile.txt')"
        $envVars['VICTORY_TIMELINE_AT'] = [string]($DetailAt + 12)
        $envVars['VICTORY_TIMELINE_FRAMES'] = '3'
        $envVars['VICTORY_TIMELINE'] = Join-Path $capture 'timeline.json'
    }
    $manifest.settings = [ordered]@{}
    $referenceSettings = @('VICTORY_DATA_DIR','VICTORY_CACHE_DIR','VICTORY_LOG','VICTORY_STREAMLINE_DIR')
    foreach ($key in ($envVars.Keys | Sort-Object)) {
        if ($key -match '^VICTORY_' -and $key -notin @('VICTORY_GAME_DIR','VICTORY_RUNNER','VICTORY_PERF_DIR') -and
            (-not $NvidiaReference -or $key -in $referenceSettings)) {
            $manifest.settings[$key] = $envVars[$key]
        }
    }
    if (-not $NvidiaReference) {
        foreach ($line in (Get-Content -LiteralPath (Join-Path $repo 'Play-VIctory.cmd'))) {
            if ($line -match '^if not defined (VICTORY_\w+) set "\1=(.*)"$' -and -not $envVars[$Matches[1]]) {
                $manifest.settings[$Matches[1]] = $Matches[2]
            }
        }
    }

    $offsets = @{}
    foreach ($log in (Get-CrashLogs $envVars['VICTORY_DATA_DIR'])) { $offsets[$log.FullName] = $log.Length }
    $sampler = $null
    $gameProcess = $null
    try {
        try { $sampler = Start-GpuSampler } catch { $manifest.gpu_sampler_error = $_.Exception.Message }
        $manifest.gpu_sampler = if ($sampler) { 'nvidia-smi at 1 Hz' } else { 'unavailable' }
        $manifest.launch_utc = [DateTime]::UtcNow.ToString('o')
        $launchLog = Join-Path $capture 'victory.log'
        Write-Host "Live log: $launchLog"
        Write-Host 'Capture is running. Close the game after the section you want to capture. A crash also ends the capture.'
        $gameProcess = [Diagnostics.Process]::Start($start)
        $gameProcess.WaitForExit()
        $manifest.exit_code = $gameProcess.ExitCode
        if ($manifest.exit_code -ne 0 -and (Test-Path -LiteralPath $launchLog)) {
            Write-Warning "Game exited with code $($manifest.exit_code). Last lines from the launch log:"
            Get-Content -LiteralPath $launchLog -Tail 12 | ForEach-Object { Write-Host $_ }
        }
    } finally {
        $manifest.ended_utc = [DateTime]::UtcNow.ToString('o')
        if ($gameProcess) { $gameProcess.Dispose() }
        if ($sampler) {
            try {
                if ($sampler.HasExited) { $manifest.gpu_sampler_exit_code = $sampler.ExitCode }
                else { $sampler.Kill() }
                [void]$sampler.WaitForExit(5000)
            } catch { $manifest.gpu_sampler_error = $_.Exception.Message }
            finally { $sampler.Dispose() }
        }
        if ($NvidiaReference) {
            $logDir = Join-Path $envVars['VICTORY_HOME'] 'logs'
            if (Test-Path -LiteralPath $logDir) {
                $log = Get-ChildItem -LiteralPath $logDir -File |
                    Where-Object { $_.LastWriteTimeUtc -ge [DateTime]::Parse($manifest.launch_utc).ToUniversalTime() } |
                    Sort-Object LastWriteTimeUtc -Descending | Select-Object -First 1
                if ($log) { Copy-Item -LiteralPath $log.FullName -Destination (Join-Path $capture 'nvidia-runtime.log') }
            }
        }
        Save-NewCrashes $envVars['VICTORY_DATA_DIR'] $offsets
    }
}

Push-Location $repo
try {
    Invoke-CaptureRun -Detailed:($PSBoundParameters.ContainsKey('DetailAt'))
} catch {
    $manifest.error = $_.Exception.Message
    Write-Warning $manifest.error
} finally {
    Pop-Location
    $manifest | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath (Join-Path $capture 'run.json') -Encoding UTF8
    Compress-Archive -Path (Join-Path $capture '*') -DestinationPath $archive -CompressionLevel Fastest
    Write-Host "Capture ZIP: $archive"
}
if ($manifest.error) { exit 1 }
if ($manifest.Contains('exit_code')) { exit $manifest.exit_code }
