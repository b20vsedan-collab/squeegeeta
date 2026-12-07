<#
Runs one build of the layer (this checkout, or another fork at a reviewed commit) on your copy of the title,
then puts everything needed to review the run into one ZIP on your Desktop.

  powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\Test-Fork.ps1 -Fork squeegeeta
  powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\Test-Fork.ps1 -Fork foxhound
  powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\Test-Fork.ps1 -Fork mandy
  powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\Test-Fork.ps1 -Fork darner -SeriesS

-Fork        squeegeeta (this checkout: larp plus this fork's changes since 2026-12-07), darner-base (this fork on
             Darner, 2026-12-03 to 2026-12-07), darner (TrustNo1's Darner
             as it comes), sandbar (SandBar-developer/VIctory-SandBar: VIctory-NVIDIA with the title's memory in the
             card's memory over Resizable BAR), larp (gamingwithhomie/larp, the community fork of CNF's larp; its runtime
             folder comes from its release ZIP, larp.exe is built here), foxhound-base (this fork on foxhound, before 2026-12-03), foxhound, mandy or
             legacy (this fork before 2026-12-02), the others cloned beside this checkout at the commits pinned below
-GameDir     the folder holding game_scarlett_master.exe (default D:\GTA6)
-Dlss        DLSS mode for squeegeeta/foxhound (default quality; off without NVIDIA's Streamline SDK under -Streamline)
             (default D:\GTA6\streamline)
-FsrFrameGen FSR 3 frame generation (AMD's DLLs from scripts\Get-FidelityFX.ps1 in -FidelityFx, default D:\GTA6\fidelityfx)
-SeriesS     the Series S profile (1280x720 inside, lighter scenes), squeegeeta/foxhound; DLSS upscales to 1080p
-Diag        diagnostics build with per-pipeline GPU timing (slow run; first start warms pipelines up for it)
-CpuProfile  sample the layer's CPU time (30-second windows; play at least two minutes past loading)
-Set         extra settings for this run, 'NAME=value,NAME=value' (squeegeeta and foxhound only)
-Settings    fair (default): every fork at the same settings, Series X profile, 2560x1440 rendered and shown,
             no DLSS, no frame generation, so the frame rates compare. own: the fork's own launcher defaults.

Each fork keeps its own cache and saves under %LOCALAPPDATA%\squeegeeta-test\<fork> (squeegeeta shares
foxhound's; legacy uses %LOCALAPPDATA%\squeegeeta\doubleghosty, as Capture-Performance.ps1 did), so the first start of a fork
translates its shaders (minutes) and shows the first-run screens again, and its first trip through the intro makes
pipelines while it plays (slow, parts of the picture missing). Time the second run, not the first.
At the account prompt with no controller found, click in the game window and press Enter (A).
Play the same stretch each time (the in-engine intro), then close the game. The script then asks for a short note
on what you saw and writes the ZIP. Only logs are collected: nothing from the game's files, and no saves.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)][ValidateSet('squeegeeta', 'larp', 'darner-base', 'darner', 'sandbar', 'foxhound-base', 'foxhound', 'mandy', 'legacy')][string]$Fork,
    [string]$GameDir = 'D:\GTA6',
    [ValidateSet('fair', 'own')][string]$Settings = 'fair',
    # Extra VICTORY_ settings for this run (squeegeeta and foxhound), e.g. -Set 'VICTORY_THIN_THREADS=4'
    # or -Set 'VICTORY_THIN_THREADS=4,VICTORY_X=1'. They are recorded in run.json.
    [string]$Set = '',
    # Samples where the layer's CPU time goes (VICTORY_PROFILE), in 30-second windows from the first minute on,
    # and adds the build's symbols (victory.pdb, our own code) to the ZIP so the samples can be named.
    [switch]$CpuProfile,
    # DLSS for squeegeeta and foxhound (overrides 'fair''s off): off, dlaa, quality, balanced, performance. Needs
    # NVIDIA's Streamline SDK unpacked under -Streamline (the folder holding sl.interposer.dll is found in it).
    [ValidateSet('off', 'dlaa', 'quality', 'balanced', 'performance')][string]$Dlss = 'quality',
    [string]$Streamline = 'D:\GTA6\streamline',
    # FSR 3 frame generation (one frame generated between each two rendered; RTX 30 has no DLSS frame generation).
    # Needs AMD's DLLs in -FidelityFx: scripts\Get-FidelityFX.ps1 fetches and checks them.
    [switch]$FsrFrameGen,
    # The diagnostics build (target\diag) with every command on the card timed and summed by pipeline
    # (VICTORY_GPU_TIMING, VICTORY_D3D12_DRED): the frame rate of such a run means nothing, the sums do. Its own
    # executable, so its first start warms all pipelines up.
    [switch]$Diag,
    # The title's Series S profile (play-foxhound.ps1 -SeriesS): 1280x720 inside and the console's lighter settings,
    # fewer draws for the CPU side and less for the card. -Res is ignored with it.
    [switch]$SeriesS,
    [string]$FidelityFx = 'D:\GTA6\fidelityfx'
)

$ErrorActionPreference = 'Stop'
if ($env:OS -ne 'Windows_NT') { throw 'This script runs on Windows.' }

# Forks at the commits that were read before running them here. Moving a pin means reading the new commits first.
$pins = @{
    foxhound = @{ Url = 'https://github.com/readmet3xt-lab/foxhound.git'; Commit = '94c3c5f31748dbe11f7632b6f1e608f6c956a9f9' }
    mandy    = @{ Url = 'https://github.com/ProjectLeonida/mandy.git'; Commit = '4b67b070459544b34c5d4a21847684562cf0b065' }
    # Read 2026-12-03 (its notes: 24-25 fps in 5,000-draw play on an RTX 3080 10 GB, DLSS Performance, Series X).
    darner   = @{ Url = 'https://git.gtahub.st/TrustNo1/Darner.git'; Commit = 'de8d4200653806ef26af3999f703efc05b0d5b6e'; All = $true }
    # Read 2026-12-04 (its README: RTX 3080 10 GB with Resizable BAR, Ryzen 9 7900X3D: Series S 28.9 fps standing,
    # Series X DLSS Quality 23-24 fps).
    sandbar  = @{ Url = 'https://github.com/SandBar-developer/VIctory-SandBar.git'; Commit = '6f0c7751176e31814b5ec02c4062897757b88941' }
    # v1.2.2, read 2026-12-07 (its README: RTX 3070 Ti, +12 % median fps in v1.1.9, 20.9 -> 23.4).
    larp     = @{ Url = 'https://github.com/gamingwithhomie/larp.git'; Commit = '3a4c0c7829b8d07d7fb9cdcdf45763f685686468'; Tag = 'v1.2.2' }
    # This fork on foxhound, before the move onto Darner (2026-12-03), from this repository.
    'foxhound-base' = @{ Url = ''; Commit = '98785d29c9808cd0dff4e4c8a28995240e0a454a' }
    # This fork on Darner, before the move onto larp (2026-12-07), from this repository.
    'darner-base' = @{ Url = ''; Commit = '70e64dfcc0435c707722b63c1e5129c6193144da' }
    # The Squeegeeta engine before the move onto foxhound (2026-12-02), from this repository.
    legacy   = @{ Url = ''; Commit = '5ce0e0c5b915d572d570eaa70b3e658dc33c6e37' }
}

$here = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$game = (Resolve-Path -LiteralPath $GameDir).Path
$titleExe = Join-Path $game 'game_scarlett_master.exe'
if (-not (Test-Path -LiteralPath $titleExe)) { throw "No game_scarlett_master.exe in $game. Pass -GameDir." }

$started = Get-Date
$stamp = $started.ToString('yyyyMMdd-HHmmss')
$work = Join-Path ([IO.Path]::GetTempPath()) "squeegeeta-test-$Fork-$stamp"
New-Item -ItemType Directory -Force $work | Out-Null
$zip = Join-Path ([Environment]::GetFolderPath('Desktop')) "squeegeeta-test-$Fork-$stamp.zip"
$manifest = [ordered]@{ fork = $Fork; settings = $Settings; started = $started.ToString('o') }
$testRoot = Join-Path $env:LOCALAPPDATA "squeegeeta-test\$Fork"
$logDirs = @()    # folders whose new files of any log kind are collected
$dataDirs = @()   # folders whose new *.log files only are collected (saves live there too)

function Write-Step([string]$Text) { Write-Host ''; Write-Host "== $Text" -ForegroundColor Cyan }

function Invoke-Native([string]$File, [string[]]$Arguments) {
    # Windows PowerShell turns a native program's error output into a failure under 'Stop'; the exit code decides.
    $old = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
    try { & $File @Arguments | Out-Host } finally { $ErrorActionPreference = $old }
    if ($LASTEXITCODE -ne 0) { throw "$File $($Arguments -join ' ') failed ($LASTEXITCODE)" }
}

# The checkout to run: this one, or the fork's at its pinned commit beside it.
function Get-Checkout {
    if ($Fork -eq 'squeegeeta') { return $here }
    $pin = $pins[$Fork]
    if (-not $pin.Url) { $pin.Url = (& git -C $here remote get-url origin) }
    $dir = Join-Path (Split-Path $here -Parent) "fork-$Fork"
    if (-not (Test-Path (Join-Path $dir '.git'))) {
        Write-Step "Downloading $Fork (once)"
        if ($pin.All) { Invoke-Native 'git' @('clone', '--quiet', '--no-checkout', $pin.Url, $dir) }
        else { Invoke-Native 'git' @('clone', '--quiet', '--filter=blob:none', '--no-checkout', $pin.Url, $dir) }
    }
    $old = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
    $current = (& git -C $dir rev-parse --quiet --verify HEAD 2>$null)
    $ErrorActionPreference = $old
    # A fresh clone has no files checked out yet; both forks have a README.md at their root.
    if (($current -ne $pin.Commit) -or (-not (Test-Path (Join-Path $dir 'README.md')))) {
        # (A server that hands out only its branches: everything, then the commit.)
        if ($pin.All) { Invoke-Native 'git' @('-C', $dir, 'fetch', '--quiet', 'origin') }
        else { Invoke-Native 'git' @('-C', $dir, 'fetch', '--quiet', 'origin', $pin.Commit) }
        Invoke-Native 'git' @('-C', $dir, 'checkout', '--quiet', '--force', '--detach', $pin.Commit)
    }
    return $dir
}

function Invoke-Build([string]$Dir) {
    Write-Step "Building $Fork (minutes the first time, seconds after)"
    Push-Location $Dir
    try {
        $package = if ($Fork -in 'darner-base', 'darner') { 'darner' } elseif ($Fork -in 'squeegeeta', 'larp') { 'larp' } else { 'victory' }
        if ($Diag) { Invoke-Native 'cargo' @('build', '--locked', '--profile', 'diag', '-p', $package, '--features', 'diagnostics') }
        else { Invoke-Native 'cargo' @('build', '--locked', '--release', '-p', $package) }
    } finally { Pop-Location }
}

function Start-Samplers {
    $list = @()
    $smi = (Get-Command nvidia-smi.exe -ErrorAction SilentlyContinue | Select-Object -First 1)
    $smiPath = if ($smi) { $smi.Source } else { Join-Path $env:ProgramFiles 'NVIDIA Corporation\NVSMI\nvidia-smi.exe' }
    if (Test-Path -LiteralPath $smiPath) {
        $fields = 'timestamp,utilization.gpu,utilization.memory,memory.used,memory.total,clocks.current.graphics,temperature.gpu,power.draw'
        $list += Start-Process -FilePath $smiPath -ArgumentList "--query-gpu=$fields --format=csv,nounits --loop=1" `
            -RedirectStandardOutput (Join-Path $work 'gpu.csv') -RedirectStandardError (Join-Path $work 'gpu-sampler.err') `
            -WindowStyle Hidden -PassThru
    }
    try {
        $counters = '"\Processor(_Total)\% Processor Time" "\Memory\Available MBytes" "\Memory\% Committed Bytes In Use"'
        $list += Start-Process -FilePath 'typeperf.exe' -ArgumentList "$counters -si 1 -o `"$(Join-Path $work 'cpu.csv')`" -y" `
            -WindowStyle Hidden -PassThru
    } catch { }
    return $list
}

function Stop-Samplers($List) {
    foreach ($p in $List) { try { if (-not $p.HasExited) { $p.Kill() } } catch { } }
}

function Copy-Shared([IO.FileInfo]$File, [string]$To) {
    # Open for reading while another process may still hold the file. Very long logs keep their first and last 32 MB.
    $s = [IO.File]::Open($File.FullName, 'Open', 'Read', 'ReadWrite')
    try {
        $d = [IO.File]::Create($To)
        try {
            if ($File.Length -le 64MB) { $s.CopyTo($d); return }
            $buf = New-Object byte[] (32MB)
            $r = $s.Read($buf, 0, $buf.Length); $d.Write($buf, 0, $r)
            $mark = [Text.Encoding]::ASCII.GetBytes("`r`n[... middle of the log left out ...]`r`n"); $d.Write($mark, 0, $mark.Length)
            $s.Position = $File.Length - 32MB
            $r = $s.Read($buf, 0, $buf.Length); $d.Write($buf, 0, $r)
        } finally { $d.Dispose() }
    } finally { $s.Dispose() }
}

# Copies what the run wrote (changed since the start) from the folders the forks write their logs to.
function Save-Logs {
    $n = 0
    $picked = @()
    foreach ($dir in $logDirs) {
        if ($dir -and (Test-Path -LiteralPath $dir)) {
            $picked += Get-ChildItem -LiteralPath $dir -Recurse -File -ErrorAction SilentlyContinue |
                Where-Object { $_.LastWriteTime -ge $started -and $_.Extension -in '.log', '.txt', '.csv', '.json' }
        }
    }
    foreach ($dir in $dataDirs) {
        if ($dir -and (Test-Path -LiteralPath $dir)) {
            $picked += Get-ChildItem -LiteralPath $dir -Recurse -File -Filter '*.log' -ErrorAction SilentlyContinue |
                Where-Object { $_.LastWriteTime -ge $started }
        }
    }
    # The warm-up's records (pipeline keys and counts, nothing of the game): which pipelines `victory warm` made
    # for which fingerprint, and those it found slow or that ended its process; and the addresses of the pieces
    # shaders write in big copies (VICTORY_CARD_FROM_TITLE).
    if ($cache) {
        $pipes = Join-Path $cache 'pipelines'
        foreach ($name in 'warm-bad.txt', 'slow-pipelines.txt', 'early-pipelines.txt', 'card-shader-pieces.txt') {
            $p = Join-Path $pipes $name
            if (Test-Path -LiteralPath $p) { $picked += Get-Item -LiteralPath $p }
        }
        $done = Join-Path $pipes 'warm-done.txt'
        if (Test-Path -LiteralPath $done) {
            $counts = [ordered]@{}
            foreach ($line in [IO.File]::ReadLines($done)) {
                $fp = ($line -split ' ', 2)[0]
                if ($fp) { $counts[$fp] = 1 + [int]$counts[$fp] }
            }
            $manifest.warm_done_by_fingerprint = $counts
        }
    }
    foreach ($f in $picked) {
        $n++
        $name = '{0:D2}-{1}' -f $n, $f.Name
        if ($f.Name -eq 'crashes.log') { $name = '{0:D2}-crashes-{1}.log' -f $n, $f.Directory.Name }
        try { Copy-Shared $f (Join-Path $work $name) } catch { Write-Warning "Could not copy $($f.FullName): $($_.Exception.Message)" }
    }
}

try {
    $dir = Get-Checkout
    $manifest.checkout = $dir
    $manifest.commit = (& git -C $dir rev-parse HEAD)
    $manifest.dirty = [bool](& git -C $dir status --porcelain --untracked-files=no)

    # What each fork needs: build, launch command, log folders. "fair" puts all three at 1440p native, no DLSS.
    $console = Join-Path $work 'console.log'
    $envSet = @{}
    switch ($Fork) {
        'legacy' {
            Invoke-Build $dir
            $exe = Join-Path $dir 'target\release\victory.exe'
            $launchFile = $env:ComSpec
            $launchArgs = "/d /s /c `"`"$(Join-Path $dir 'Play-VIctory.cmd')`" > `"$console`" 2>&1`""
            $envSet.VICTORY_GAME_DIR = $game
            $envSet.VICTORY_RUNNER = $exe
            $envSet.VICTORY_PERF_DIR = $work   # frames.csv and windows.csv: one row per present and per window
            if ($Settings -eq 'fair') { $envSet.VICTORY_OUTPUT = '2560x1440' }
            $envSet.VICTORY_LOG = 'warn,victory_gpu::host=info,victory_gpu::host::prepare=info,victory_gpu::land=info,victory_gpu::tiles=info,victory_gpu::residency=info,victory_gpu::pipeline=info,victory_gpu::texture=info,victory_gpu::queue=info,victory_gpu::descriptor=info'
            # The warmed cache, saves and buffer settings of Capture-Performance.ps1, which every earlier RTX 3080
            # measurement used. Play-VIctory.cmd's own default cache (VIctory\cache-pareto) was empty here, and a
            # run on it spent its minutes making pipelines with the screen black (2026-12-01).
            $root = Join-Path $env:LOCALAPPDATA 'squeegeeta\doubleghosty'
            $cache = if ($env:VICTORY_CACHE_DIR) { $env:VICTORY_CACHE_DIR } else { Join-Path $root 'cache' }
            $data = if ($env:VICTORY_DATA_DIR) { $env:VICTORY_DATA_DIR } else { Join-Path $root 'data' }
            $envSet.VICTORY_CACHE_DIR = $cache
            $envSet.VICTORY_DATA_DIR = $data
            $envSet.VICTORY_SNAPSHOT_STREAM = '1'
            $envSet.VICTORY_CARD_BUFFERS_MIN_KB = '1024'
            $envSet.VICTORY_CARD_BUFFERS_MB = '640'
            $envSet.VICTORY_CARD_BUFFERS_LARGE_RESERVE_MB = '128'
            $envSet.VICTORY_CARD_HASH_TREE = '0'
            $dataDirs += $data
        }
        { $_ -in 'foxhound-base', 'foxhound' } {
            # Squeegeeta is foxhound plus this fork's changes since 2026-12-02: same launcher, and the same cache
            # and saves as the foxhound runs, so what those translated and made is used again.
            Invoke-Build $dir
            $exe = Join-Path $dir $(if ($Diag) { 'target\diag\victory.exe' } else { 'target\release\victory.exe' })
            $foxRoot = Join-Path $env:LOCALAPPDATA 'squeegeeta-test\foxhound'
            $cache = Join-Path $foxRoot 'cache'; $data = Join-Path $foxRoot 'data'
            $envSet.VICTORY_CACHE_DIR = $cache
            $envSet.VICTORY_DATA_DIR = $data
            $fair = if ($Settings -eq 'fair') { " -Res 1440 -Dlss $Dlss" } else { '' }
            if ($Dlss -ne 'off') {
                $sl = Get-ChildItem -LiteralPath $Streamline -Recurse -Filter 'sl.interposer.dll' -ErrorAction SilentlyContinue |
                    Where-Object { $_.DirectoryName -notmatch '\\(debug|development)\\?' } | Select-Object -First 1
                if ($sl) {
                    $envSet.VICTORY_STREAMLINE_DIR = $sl.DirectoryName
                } else {
                    Write-Warning "No NVIDIA Streamline SDK under $Streamline (no sl.interposer.dll): running without DLSS."
                    $fair = $fair -replace '-Dlss \w+', '-Dlss off'
                    $Dlss = 'off'
                }
            }
            $manifest.dlss = $Dlss
            if ($SeriesS) { $fair += ' -SeriesS'; $manifest.console = 'series-s' }
            $pairs = @()
            if ($Set) {
                foreach ($item in ($Set -split ',')) {
                    $kv = $item.Trim() -split '=', 2
                    if ($kv.Count -ne 2 -or $kv[0] -notmatch '^VICTORY_[A-Z0-9_]+$' -or $kv[1] -notmatch '^[A-Za-z0-9_.:-]*$') {
                        throw "-Set takes NAME=value pairs separated by commas, names starting VICTORY_: '$item'"
                    }
                    $pairs += "$($kv[0])='$($kv[1])'"
                }
                $manifest.extra_settings = $Set
            }
            if ($CpuProfile) {
                # Windows back to back: each one is written when it ends, so closing the game keeps the ones done.
                $windows = for ($t = 60; $t -lt 1800; $t += 30) { '{0},{1},20,{2}' -f $t, ($t + 30), (Join-Path $work ('profile-{0:D4}.txt' -f $t)) }
                $pairs += "VICTORY_PROFILE='$($windows -join ';')'"
                $manifest.profile = 'VICTORY_PROFILE: 30 s windows from 60 s, every 20 ms'
            }
            if ($FsrFrameGen) {
                if (-not (Test-Path -LiteralPath (Join-Path $FidelityFx 'amd_fidelityfx_framegeneration_dx12.dll'))) {
                    # AMD's DLLs fetched once, each kept only if its SHA-256 is the pinned one.
                    Write-Step "Fetching AMD's FidelityFX frame generation DLLs (once)"
                    & (Join-Path $here 'scripts\Get-FidelityFX.ps1') -To $FidelityFx
                }
                $pairs += "VICTORY_FSR_FRAMEGEN='1'"
                $pairs += "VICTORY_FIDELITYFX_DIR='$FidelityFx'"
                $manifest.fsr_frame_generation = $FidelityFx
            }
            if ($Diag) {
                $pairs += "VICTORY_GPU_TIMING='1'"
                $pairs += "VICTORY_D3D12_DRED='1'"
                $fair += ' -Build diag'
                $manifest.diagnostics = 'diag build, VICTORY_GPU_TIMING=1, VICTORY_D3D12_DRED=1'
            }
            if ($pairs) { $fair += " -More @{$($pairs -join ';')}" }
            # Its launcher writes the run's own log to %LOCALAPPDATA%\victory\logs\foxhound-*.log.
            # Through Tee-Object: what the launcher prints (the warm-up's counts and times) shows here and goes
            # into the ZIP as console.log.
            $launchFile = 'powershell.exe'
            $launchArgs = "-NoProfile -ExecutionPolicy Bypass -Command `"& '$(Join-Path $dir 'scripts\play-foxhound.ps1')' -Exe '$titleExe'$fair *>&1 | Tee-Object -FilePath '$console'`""
            $logDirs += Join-Path $env:LOCALAPPDATA 'victory\logs'
            $dataDirs += $data
        }
        { $_ -in 'darner-base', 'darner', 'sandbar' } {
            # SandBar is the same launcher under VICTORY_ names, its exe victory.exe; its home (cache, saves, logs) a
            # folder of its own so foxhound's %LOCALAPPDATA%\victory is left alone.
            $P = if ($Fork -eq 'sandbar') { 'VICTORY' } else { 'DARNER' }
            $exeName = if ($Fork -eq 'sandbar') { 'victory.exe' } else { 'darner.exe' }
            # Its own launcher (scripts\play-nvidia.ps1) with -NoMenu, so what its F1 menu saved does not change the
            # run. Its first start of a new build translates and makes every shader before the game's first frame
            # (it says so in its window): long the first time, once. Cache, saves and logs under
            # %LOCALAPPDATA%\darner, its default (no saves of the other forks there: the first-run screens again).
            Invoke-Build $dir
            $exe = Join-Path $dir $(if ($Diag) { "target\diag\$exeName" } else { "target\release\$exeName" })
            $darnerHome = if ($Fork -eq 'sandbar') { $testRoot } else { Join-Path $env:LOCALAPPDATA 'darner' }
            if ($Fork -eq 'sandbar') { $envSet.VICTORY_HOME = $darnerHome }
            $cache = Join-Path $darnerHome 'cache'; $data = Join-Path $darnerHome 'data'
            $fair = " -NoMenu -Res 1440 -Dlss $Dlss"
            if ($SeriesS) { $fair += ' -SeriesS'; $manifest.console = 'series-s' }
            if ($Diag) { $fair += ' -Build diag' }
            if ($Dlss -ne 'off') {
                $sl = Get-ChildItem -LiteralPath $Streamline -Recurse -Filter 'sl.interposer.dll' -ErrorAction SilentlyContinue |
                    Where-Object { $_.DirectoryName -notmatch '\\(debug|development)\\?' } | Select-Object -First 1
                if ($sl) { $envSet["${P}_STREAMLINE_DIR"] = $sl.DirectoryName }
            }
            $manifest.dlss = $Dlss
            $pairs = @()
            if ($Set) {
                foreach ($item in ($Set -split ',')) {
                    $kv = $item.Trim() -split '=', 2
                    if ($kv.Count -ne 2 -or $kv[0] -notmatch "^${P}_[A-Z0-9_]+$" -or $kv[1] -notmatch '^[A-Za-z0-9_.:-]*$') {
                        throw "-Set for $Fork takes NAME=value pairs separated by commas, names starting ${P}_: '$item'"
                    }
                    $pairs += "$($kv[0])='$($kv[1])'"
                }
                $manifest.extra_settings = $Set
            }
            if ($CpuProfile) {
                # Darner's sampler has the same schedule as foxhound's (crates\darner-loader\src\profile.rs).
                $windows = for ($t = 60; $t -lt 1800; $t += 30) { '{0},{1},20,{2}' -f $t, ($t + 30), (Join-Path $work ('profile-{0:D4}.txt' -f $t)) }
                $pairs += "${P}_PROFILE='$($windows -join ';')'"
                $manifest.profile = "${P}_PROFILE: 30 s windows from 60 s, every 20 ms"
            }
            if ($FsrFrameGen) {
                # Darner's own FSR 3 frame generation (2x; RTX 30 has no DLSS frame generation), with AMD's signed DLLs
                # (the same two files and hashes as its get-amd-fsr.ps1).
                if (-not (Test-Path -LiteralPath (Join-Path $FidelityFx 'amd_fidelityfx_framegeneration_dx12.dll'))) {
                    Write-Step "Fetching AMD's FidelityFX frame generation DLLs (once)"
                    & (Join-Path $here 'scripts\Get-FidelityFX.ps1') -To $FidelityFx
                }
                $envSet["${P}_FIDELITYFX_DIR"] = $FidelityFx
                $fair += ' -FrameGen -FgType fsr'
                $manifest.fsr_frame_generation = $FidelityFx
            }
            if ($pairs) { $fair += " -More @{$($pairs -join ';')}" }
            $launchFile = 'powershell.exe'
            $launchArgs = "-NoProfile -ExecutionPolicy Bypass -Command `"& '$(Join-Path $dir 'scripts\play-nvidia.ps1')' -Exe '$titleExe'$fair *>&1 | Tee-Object -FilePath '$console'`""
            $logDirs += Join-Path $darnerHome 'logs'
            $dataDirs += $data
        }
        { $_ -in 'squeegeeta', 'larp' } {
            # larp.exe built here at the pin; the rest of its runtime (bin\dlss, bin\fsr, bin\shader-replace: NVIDIA's and
            # AMD's DLLs and larp's replacement shaders, no game files) from the same tag's release ZIP, fetched once.
            Invoke-Build $dir
            # This fork and larp as it comes share one home (runtime folder, translations, saves): a save made in one
            # is there in the other.
            $larpRoot = Join-Path $env:LOCALAPPDATA 'squeegeeta-test\larp'
            $exe = Join-Path $dir 'target\release\larp.exe'
            $runtime = Join-Path $larpRoot 'runtime'
            $bin = Get-ChildItem -LiteralPath $runtime -Recurse -Directory -Filter 'shader-replace' -ErrorAction SilentlyContinue |
                Select-Object -First 1
            if (-not $bin) {
                Write-Step "Fetching larp's runtime folder from its $($pins.larp.Tag) release (once)"
                # The runtime folder (an UPDATE zip only replaces bin\larp.exe) from the pinned tag's release, else from the
                # newest releases that carry a full Windows NVIDIA package; the names seen are listed when none fits.
                $api = 'https://api.github.com/repos/gamingwithhomie/larp/releases'
                $releases = @()
                try { $releases += Invoke-RestMethod -UseBasicParsing "$api/tags/$($pins.larp.Tag)" } catch { }
                $releases += Invoke-RestMethod -UseBasicParsing "$api`?per_page=30"
                $fits = { param($n) $n -like '*.zip' -and $n -match 'full' -and $n -notmatch 'amd|linux|proton|update' }
                $asset = $null
                foreach ($r in $releases) {
                    $asset = $r.assets | Where-Object { & $fits $_.name } | Select-Object -First 1
                    if ($asset) { $manifest.larp_runtime = "$($r.tag_name) $($asset.name)"; break }
                }
                if (-not $asset) {
                    $seen = ($releases | ForEach-Object { $_.assets } | ForEach-Object { $_.name } | Select-Object -Unique) -join ', '
                    throw "no full Windows NVIDIA package among larp's releases; assets seen: $seen"
                }
                $zipPath = Join-Path $larpRoot $asset.name
                New-Item -ItemType Directory -Force $larpRoot | Out-Null
                Invoke-WebRequest -UseBasicParsing -Uri $asset.browser_download_url -OutFile $zipPath
                if ($asset.digest -match '^sha256:([0-9a-f]{64})$') {
                    $got = (Get-FileHash -LiteralPath $zipPath -Algorithm SHA256).Hash
                    if ($got -ne $Matches[1].ToUpper()) { Remove-Item -LiteralPath $zipPath; throw "larp's ZIP does not match GitHub's SHA-256" }
                }
                Expand-Archive -LiteralPath $zipPath -DestinationPath $runtime -Force
                $bin = Get-ChildItem -LiteralPath $runtime -Recurse -Directory -Filter 'shader-replace' | Select-Object -First 1
            }
            $binDir = $bin.Parent.FullName
            $cache = Join-Path $larpRoot 'cache'; $data = Join-Path $larpRoot 'data'
            New-Item -ItemType Directory -Force $cache, $data | Out-Null
            $envSet.LARP_GAME_DIR = $game; $envSet.LARP_CACHE_DIR = $cache; $envSet.LARP_DATA_DIR = $data
            $envSet.LARP_DLSS_PATH = Join-Path $binDir 'dlss'; $envSet.LARP_FSR_PATH = Join-Path $binDir 'fsr'
            $envSet.LARP_SHADER_REPLACE = $bin.FullName
            # As our other runs: DLSS Quality's scale (larp's own default is 0.5, Performance).
            $envSet.LARP_UPSCALER_SCALE = if ($Dlss -eq 'off') { '1' } elseif ($Dlss -eq 'balanced') { '0.58' } elseif ($Dlss -eq 'performance') { '0.5' } else { '0.667' }
            if ($Dlss -eq 'off') { $envSet.LARP_UPSCALER = 'off' }
            $manifest.dlss = $Dlss
            $console_ = if ($SeriesS) { 'series-s' } else { 'series-x' }
            $manifest.console = $console_
            if ($Set) {
                foreach ($item in ($Set -split ',')) {
                    $kv = $item.Trim() -split '=', 2
                    if ($kv.Count -ne 2 -or $kv[0] -notmatch '^LARP_[A-Z0-9_]+$' -or $kv[1] -notmatch '^[A-Za-z0-9_.:-]*$') {
                        throw "-Set for larp takes NAME=value pairs separated by commas, names starting LARP_: '$item'"
                    }
                    $envSet[$kv[0]] = $kv[1]
                }
                $manifest.extra_settings = $Set
            }
            $launchFile = 'powershell.exe'
            $launchArgs = "-NoProfile -ExecutionPolicy Bypass -Command `"& '$exe' run '$titleExe' --console $console_ --execute *>&1 | Tee-Object -FilePath '$console'`""
            # (Its log is what it prints: console.log.)
            $dataDirs += $data
        }
        'mandy' {
            # Its launcher builds its runtime (d3d12\, diagnostics profile) itself: -Rebuild runs that build every
            # start (seconds when nothing changed). -Log writes the run's log to %LOCALAPPDATA%\Leonida\logs.
            $exe = Join-Path $dir 'd3d12\target\diag\leonida.exe'
            $cache = Join-Path $testRoot 'cache-2'; $data = Join-Path $testRoot 'data'
            $fair = if ($Settings -eq 'fair') { ' -Resolution 1440 -NoDlss -NoFrameGen' } else { '' }
            $launchFile = 'powershell.exe'
            $launchArgs = "-NoProfile -ExecutionPolicy Bypass -File `"$(Join-Path $dir 'scripts\play-d3d12.ps1')`" -Game `"$game`" -Data `"$testRoot`" -Log -Rebuild$fair"
            $logDirs += Join-Path $env:LOCALAPPDATA 'Leonida\logs'
            $dataDirs += $data
        }
    }
    $manifest.cache_dir = $cache
    $manifest.data_dir = $data
    $manifest.launch = "$launchFile $launchArgs"
    $manifest.environment = $envSet

    $manifest.gpu = @(Get-CimInstance Win32_VideoController -ErrorAction SilentlyContinue | ForEach-Object { "$($_.Name) (driver $($_.DriverVersion))" })
    $manifest.cpu = @(Get-CimInstance Win32_Processor -ErrorAction SilentlyContinue | ForEach-Object { "$($_.Name), $($_.NumberOfCores) cores, $($_.NumberOfLogicalProcessors) threads" })
    $os = Get-CimInstance Win32_OperatingSystem -ErrorAction SilentlyContinue
    if ($os) { $manifest.os = "$($os.Caption) $($os.Version), RAM $([math]::Round($os.TotalVisibleMemorySize / 1MB, 1)) GB" }
    $manifest.title_exe_bytes = (Get-Item $titleExe).Length
    $manifest.title_exe_modified = (Get-Item $titleExe).LastWriteTimeUtc.ToString('o')

    # Leftover VICTORY_/LEONIDA_ settings in this window would change the run: they are left out of it.
    $psi = New-Object Diagnostics.ProcessStartInfo
    $psi.FileName = $launchFile
    $psi.Arguments = $launchArgs
    $psi.WorkingDirectory = $dir
    $psi.UseShellExecute = $false
    foreach ($k in @($psi.EnvironmentVariables.Keys)) {
        if ($k -match '^(VICTORY|LEONIDA|DARNER|LARP)_') { $psi.EnvironmentVariables.Remove($k) }
    }
    foreach ($k in $envSet.Keys) { $psi.EnvironmentVariables[$k] = [string]$envSet[$k] }
    $psi.EnvironmentVariables['NO_COLOR'] = '1'

    Write-Step "Starting $Fork ($Settings settings)"
    Write-Host 'The first start of a fork translates its shaders first (several minutes): that is not a hang.'
    Write-Host 'Play the in-engine intro (the same stretch every time), then close the game window.'
    if ($Fork -eq 'squeegeeta') { Write-Host "Live log: $console" }
    $samplers = Start-Samplers
    $manifest.launched = (Get-Date).ToString('o')
    $proc = [Diagnostics.Process]::Start($psi)
    try {
        $proc.WaitForExit()
        $manifest.exit_code = $proc.ExitCode
    } finally {
        $manifest.ended = (Get-Date).ToString('o')
        Stop-Samplers $samplers
        $proc.Dispose()
    }
    if (Test-Path $exe) { $manifest.executable_sha256 = (Get-FileHash $exe -Algorithm SHA256).Hash }
    $pdb = [IO.Path]::ChangeExtension($exe, 'pdb')
    if ($CpuProfile -and (Test-Path -LiteralPath $pdb)) {
        # Our own build and its symbols (no game data), so the sampled addresses can be named.
        Copy-Item -LiteralPath $pdb -Destination (Join-Path $work 'victory.pdb')
        Copy-Item -LiteralPath $exe -Destination (Join-Path $work 'victory.exe')
    }
    Write-Host "Exit code: $($manifest.exit_code)"
} catch {
    $manifest.error = $_.Exception.Message
    Write-Warning $manifest.error
} finally {
    Save-Logs
    Write-Host ''
    $manifest.note = Read-Host 'In a line: how far did you get, roughly what FPS did the title bar show, anything broken? (Enter to skip)'
    $manifest | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath (Join-Path $work 'run.json') -Encoding UTF8
    if (Test-Path $zip) { Remove-Item $zip }
    Compress-Archive -Path (Join-Path $work '*') -DestinationPath $zip -CompressionLevel Optimal
    # Over the 30 MB an upload to the assistant takes: parts of 25 MB beside it (.part0, .part1, ...), each sent
    # on its own and joined again on the other side.
    if ((Get-Item $zip).Length -gt 28MB) {
        $in = [IO.File]::OpenRead($zip)
        try {
            $buf = New-Object byte[] (25MB); $part = 0
            while (($read = $in.Read($buf, 0, $buf.Length)) -gt 0) {
                $out = [IO.File]::Create("$zip.part$part")
                try { $out.Write($buf, 0, $read) } finally { $out.Dispose() }
                $part++
            }
        } finally { $in.Dispose() }
        Write-Host "The ZIP is over 28 MB: send its $part parts ($zip.part0 ...) one after another instead." -ForegroundColor Yellow
    }
    Write-Host ''
    Write-Host "Logs: $zip" -ForegroundColor Green
}
