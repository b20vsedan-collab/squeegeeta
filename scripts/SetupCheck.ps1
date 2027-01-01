<#
Squeegeeta's PC check (2026-12-23): what a PC needs to build and play Squeegeeta, read without changing anything, and
the fixes for what is missing. Dot-sourced by the launcher (Check my PC, the hardware profile) and by Setup-Squeegeeta.ps1.
Windows PowerShell 5.1; ASCII only.

  Get-SqHardware                 the PC as far as it can be read (OS, CPU, RAM, cards, NVIDIA BAR1)
  Get-SqChecks $repo $s          a list of checks: Name, Status (ok / warn / fail / info), Detail, Fix, Action
  Invoke-SqFix $action $repo     installs or sets what an Action names (git, rust, buildtools, hags, nvprofile, ...)
  Get-SqGpuValues, Get-SqCpuValues   starting settings for a card and a processor (the Play tab's hardware profile)
#>

$script:SqGameBlake3 = 'b99f876b74d4a77f03af5f878223b27bd647b5c35a79d5decd9f716504239e93'

# ---- One folder (2026-12-23): everything of Squeegeeta's beside its repository, so one antivirus exception (the folder
# holding both) and the game's folder cover it. Beside, not inside: no git command can touch the saves.
#   <parent>\squeegeeta            the repository (scripts, source, target\ with squeegta.exe)
#   <parent>\squeegeeta-data\launcher  settings.json, logs, runs, the optimized build's counts, VODKA / GIMZZY copies
#   <parent>\squeegeeta-data\larp      larp's data (saves, the game's settings), cache (shaders), runtime
#   <parent>\squeegeeta-data\trainer   the Trainer's own settings, saves, mods and downloaded mod packages
function Get-SqDataRoot([string]$Repo) { Join-Path (Split-Path -Parent $Repo) 'squeegeeta-data' }
function Get-SqRuntimeRoot([string]$Repo) { Join-Path (Get-SqDataRoot $Repo) 'larp\runtime' }

# The folders before 2026-12-23, and where each goes: only those still real folders (a moved one is left behind as a
# junction to its new place, so the Trainer and anything else reading the old path still finds it).
function Get-SqLegacyMoves([string]$Repo) {
    $data = Get-SqDataRoot $Repo
    @(
        @{ From = (Join-Path $env:LOCALAPPDATA 'squeegeeta'); To = (Join-Path $data 'launcher') },
        @{ From = (Join-Path $env:LOCALAPPDATA 'squeegeeta-test\larp'); To = (Join-Path $data 'larp') },
        @{ From = (Join-Path $env:LOCALAPPDATA 'SqueegeetaTrainer'); To = (Join-Path $data 'trainer') }
    ) | Where-Object { (Test-Path -LiteralPath $_.From) -and -not (Get-Item -LiteralPath $_.From -Force).LinkType }
}

function Set-SqJunction([string]$From, [string]$To) {
    # (A junction needs no administrator, unlike a symbolic link.)
    # A junction that cannot be made only leaves the old path empty: the move itself is done either way.
    try { if (-not (Test-Path -LiteralPath $From)) { New-Item -ItemType Junction -Path $From -Target $To -ErrorAction Stop | Out-Null } } catch { }
}

function Get-SqFolderBytes([string]$Path) {
    $sum = 0L
    foreach ($f in Get-ChildItem -LiteralPath $Path -Recurse -File -Force -ErrorAction SilentlyContinue) { $sum += $f.Length }
    return $sum
}

# Moves the old folders into the data folder. A move on one drive is a rename; across drives robocopy copies each file
# and only then deletes it, so an interruption leaves every file in one place or the other and the next start goes on.
# Returns the moves still not done (none: the data folder is in use); the launcher uses the old folders for those.
function Move-SqLegacyData([string]$Repo, [scriptblock]$Say = { param($t) Write-Host $t }) {
    $left = @()
    foreach ($m in Get-SqLegacyMoves $Repo) {
        $toEmpty = -not (Test-Path -LiteralPath $m.To) -or -not (Get-ChildItem -LiteralPath $m.To -Force -ErrorAction SilentlyContinue | Select-Object -First 1)
        try {
            New-Item -ItemType Directory -Force (Split-Path -Parent $m.To) | Out-Null
            $sameDrive = [IO.Path]::GetPathRoot($m.From).ToUpperInvariant() -eq [IO.Path]::GetPathRoot($m.To).ToUpperInvariant()
            if ($sameDrive -and $toEmpty) {
                if (Test-Path -LiteralPath $m.To) { Remove-Item -LiteralPath $m.To -Force }
                Move-Item -LiteralPath $m.From -Destination $m.To
                Set-SqJunction $m.From $m.To
                continue
            }
            $need = Get-SqFolderBytes $m.From
            $free = (New-Object IO.DriveInfo ([IO.Path]::GetPathRoot($m.To))).AvailableFreeSpace
            if ($free -lt $need + 2GB) { & $Say "Not enough free space to move $($m.From) ($([Math]::Round($need / 1GB, 1)) GB): it stays where it is."; $left += $m; continue }
            $total = [Math]::Round($need / 1GB, 1)
            & $Say "Moving $total GB from $($m.From) to $($m.To) (once)..."
            # In the background, with what has arrived said every few seconds (12-23: 30 GB across drives took long
            # enough to look stuck). Closing the window midway is safe: each file is copied before it is deleted.
            $before = $(if (Test-Path -LiteralPath $m.To) { Get-SqFolderBytes $m.To } else { 0 })
            $rc = Start-Process -FilePath 'robocopy.exe' -WindowStyle Hidden -PassThru -ArgumentList @(
                "`"$($m.From)`"", "`"$($m.To)`"", '/E', '/MOVE', '/XO', '/R:1', '/W:1', '/NFL', '/NDL', '/NJH', '/NJS', '/NP')
            $null = $rc.Handle
            $began = Get-Date
            while (-not $rc.WaitForExit(4000)) {
                $done = [Math]::Max(0, (Get-SqFolderBytes $m.To) - $before)
                $mins = ((Get-Date) - $began).TotalMinutes
                $eta = $(if ($done -gt 0 -and $mins -gt 0.2) { " - about $([Math]::Ceiling(($need - $done) / ($done / $mins))) min left" } else { '' })
                & $Say ("Moving into one folder (once): {0:N1} of {1:N1} GB{2}`n{3}`n-> {4}" -f ($done / 1GB), $total, $eta, $m.From, $m.To)
            }
            if ($rc.ExitCode -ge 8) { & $Say "The move of $($m.From) stopped (robocopy $($rc.ExitCode)): the rest stays there."; $left += $m; continue }
            # (/XO leaves a file the data folder has newer; it stays in the old folder, which then stays.)
            if (Test-Path -LiteralPath $m.From) {
                if (-not (Get-ChildItem -LiteralPath $m.From -Recurse -File -Force -ErrorAction SilentlyContinue | Select-Object -First 1)) { Remove-Item -LiteralPath $m.From -Recurse -Force -ErrorAction SilentlyContinue }
            }
            if (-not (Test-Path -LiteralPath $m.From)) { Set-SqJunction $m.From $m.To }
        } catch { & $Say "The move of $($m.From) failed: $($_.Exception.Message)"; $left += $m }
    }
    return $left
}

# PowerShell runs scripts on disk for this user (the setting developers use: RemoteSigned, CurrentUser), so the
# launcher starts without -ExecutionPolicy Bypass. False when a policy of the machine or the organisation forbids it.
# The policy a new PowerShell (a shortcut's) starts under: the first set of the group policies, CurrentUser and
# LocalMachine. Not Get-ExecutionPolicy alone, which also counts this process's own -ExecutionPolicy Bypass (12-23: a
# launcher started from an old shortcut read "Bypass" and made shortcuts without the flag that a Restricted PC needs).
function Get-SqScriptPolicy {
    $list = Get-ExecutionPolicy -List
    foreach ($scope in 'MachinePolicy', 'UserPolicy', 'CurrentUser', 'LocalMachine') {
        $p = [string]($list | Where-Object { [string]$_.Scope -eq $scope } | Select-Object -First 1).ExecutionPolicy
        if ($p -and $p -ne 'Undefined') { return $p }
    }
    return 'Restricted'   # Windows' own default on desktop Windows
}
function Test-SqScriptPolicy { (Get-SqScriptPolicy) -in 'RemoteSigned', 'Unrestricted', 'Bypass' }
function Set-SqScriptPolicy {
    if (Test-SqScriptPolicy) { return $true }
    try { Set-ExecutionPolicy -Scope CurrentUser -ExecutionPolicy RemoteSigned -Force -ErrorAction Stop } catch { }
    return (Test-SqScriptPolicy)
}

# The folders an antivirus should leave alone for Squeegeeta, with what is in each.
function Get-SqExceptionFolders([string]$Repo) {
    $gx = Get-SqGameExe $Repo
    @(
        [pscustomobject]@{ Name = 'Exception: Squeegeeta folder'; Path = (Split-Path -Parent $Repo)
            Why = 'squeegta.exe and its build, the launcher and Trainer scripts, the Trainer''s mods (ViceHook, Vice Living''s phone program), saves, settings and the shader cache' },
        [pscustomobject]@{ Name = 'Exception: game folder'; Path = $(if ($gx) { Split-Path -Parent $gx } else { '(pick the game first)' })
            Why = 'the game''s files, which larp loads and patches in memory' }
    )
}

# What to tell the player about antivirus: where the files are, what may be flagged, how to add exceptions.
function Get-SqAntivirusHelp([string]$Repo) {
    $ex = Get-SqExceptionFolders $Repo
    $av = Get-SqAntivirus
    $lines = @(
        'Antivirus and Squeegeeta',
        '',
        'larp loads the game into its own memory and patches it, and the Trainer''s mods load into the game. Behaviour-based',
        'antivirus (Bitdefender''s Advanced Threat Defense, for example) can mistake that for malware, quarantine a file and',
        'stop the game or a mod with "access denied" or a crash. Files that may be flagged:',
        '  - squeegta.exe (built on this PC, so no antivirus has seen it before)',
        '  - the launcher and Trainer PowerShell scripts',
        '  - mod files: ViceHook.dll, .asi mods, VISE (vise_core.dll, xinput1_4.dll), ViceLivingPhone.exe, gta6-custom-radio.asi, vi-emotes-pose.asi, opensix_lite.dll (Real cars), homestead.dll, ExtendedShops.asi (with its esconvert.exe), x3GPS.dll, truekeys''s amd_fidelityfx_loader_xbox.dll',
        '',
        'Add these two folders as exceptions (both the antivirus scan and any behaviour or threat-defense feature):'
    )
    foreach ($e in $ex) { $lines += "  $($e.Path)"; $lines += "      ($($e.Why))" }
    $lines += ''
    $lines += 'Bitdefender: Protection > Antivirus > Settings > Manage exceptions > Add an exception: paste a folder and turn on'
    $lines += '  both Antivirus and Advanced Threat Defense for it (Online Threat Prevention is not needed).'
    $lines += 'Windows Security: Virus & threat protection > Manage settings > Exclusions > Add an exclusion > Folder.'
    $lines += "Detected here: $(if ($av) { $av -join ', ' } else { 'none reported' })."
    $lines += 'If something was already quarantined: restore it from the antivirus''s quarantine, then Play again.'
    return ($lines -join "`r`n")
}

# The antivirus products Windows knows of (Security Center), by name.
function Get-SqAntivirus {
    @(Get-CimInstance -Namespace 'root/SecurityCenter2' -ClassName AntiVirusProduct -ErrorAction SilentlyContinue | ForEach-Object { $_.displayName } | Select-Object -Unique)
}

function Update-SqPath {
    # Programs installed a moment ago are on the machine's and the user's PATH, not on this process's yet.
    $machine = [Environment]::GetEnvironmentVariable('Path', 'Machine')
    $user = [Environment]::GetEnvironmentVariable('Path', 'User')
    $cargoBin = Join-Path $env:USERPROFILE '.cargo\bin'
    $env:Path = (@($machine, $user, $cargoBin) | Where-Object { $_ }) -join ';'
}

function Test-SqCommand([string]$Name) { [bool](Get-Command $Name -ErrorAction SilentlyContinue) }

function Get-SqVsTools {
    # The MSVC compiler and linker Rust's Windows target needs (Visual Studio or its Build Tools, C++ workload).
    $vswhere = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio\Installer\vswhere.exe'
    if (-not (Test-Path -LiteralPath $vswhere)) { return $null }
    $path = & $vswhere -latest -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath 2>$null
    if ($path) { return ($path | Select-Object -First 1) }
    return $null
}

# The Visual Studio installs that are not usable yet: one waiting for a restart, or Build Tools put in without C++.
function Get-SqVsHalf {
    $vswhere = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio\Installer\vswhere.exe'
    if (-not (Test-Path -LiteralPath $vswhere)) { return $null }
    try { $all = @(((& $vswhere -all -products * -format json 2>$null) -join "`n" | ConvertFrom-Json) | ForEach-Object { $_ }) } catch { return $null }
    $bt = $all | Where-Object { $_.productId -eq 'Microsoft.VisualStudio.Product.BuildTools' } | Select-Object -First 1
    [pscustomobject]@{ Restart = [bool]($all | Where-Object { $_.isRebootRequired }); BuildTools = $(if ($bt) { [string]$bt.installationPath }) }
}

# Before Play builds: what is missing for it, in a line, or ''. (A PC that built the engine once has a linker, wherever it is.)
function Get-SqBuildNeed([string]$Built) {
    if ((Test-Path -LiteralPath $Built) -or $env:VCINSTALLDIR -or (Get-SqVsTools)) { return '' }
    $half = Get-SqVsHalf
    if ($half -and $half.Restart) { return 'the C++ build tools are waiting for a restart. Restart the PC, then press Play again.' }
    return 'the C++ build tools are missing. Press Check my PC, then Install missing software (about 6 GB, once), then Play again.'
}

function Get-SqNvidiaSmi {
    foreach ($p in @((Join-Path $env:SystemRoot 'System32\nvidia-smi.exe'), (Join-Path $env:ProgramFiles 'NVIDIA Corporation\NVSMI\nvidia-smi.exe'))) {
        if (Test-Path -LiteralPath $p) { return $p }
    }
    return $null
}

function Test-SqAvx2 {
    # larp is built for x86-64-v3 (AVX2, BMI, FMA): a processor without AVX2 cannot run it.
    if (-not ('SqNative.SqCpu' -as [type])) {
        Add-Type -Namespace 'SqNative' -Name 'SqCpu' -MemberDefinition '[DllImport("kernel32.dll")] public static extern bool IsProcessorFeaturePresent(uint feature);'
    }
    return [SqNative.SqCpu]::IsProcessorFeaturePresent(40)   # PF_AVX2_INSTRUCTIONS_AVAILABLE
}

function Get-SqHardware {
    $cv = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -ErrorAction SilentlyContinue
    $build = 0; [void][int]::TryParse([string]$cv.CurrentBuild, [ref]$build)
    $cpu = Get-CimInstance Win32_Processor -ErrorAction SilentlyContinue | Select-Object -First 1
    $cs = Get-CimInstance Win32_ComputerSystem -ErrorAction SilentlyContinue
    $gpus = @()
    # The cards' memory from the display class's registry keys (WMI's AdapterRAM stops at 4 GB).
    $classKey = 'HKLM:\SYSTEM\CurrentControlSet\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}'
    foreach ($k in Get-ChildItem $classKey -ErrorAction SilentlyContinue | Where-Object { $_.PSChildName -match '^\d{4}$' }) {
        $p = Get-ItemProperty $k.PSPath -ErrorAction SilentlyContinue
        if (-not $p.DriverDesc) { continue }
        $mem = [uint64]0
        if ($p.'HardwareInformation.qwMemorySize') { $mem = [uint64]$p.'HardwareInformation.qwMemorySize' }
        elseif ($p.'HardwareInformation.MemorySize' -is [int] -or $p.'HardwareInformation.MemorySize' -is [long]) { $mem = [uint64]$p.'HardwareInformation.MemorySize' }
        $name = [string]$p.DriverDesc
        if ($name -match 'Microsoft Basic|Remote Display|Virtual') { continue }
        $vendor = $(if ($name -match 'NVIDIA|GeForce|RTX|GTX') { 'nvidia' } elseif ($name -match 'AMD|Radeon') { 'amd' } elseif ($name -match 'Intel') { 'intel' } else { 'other' })
        $gpus += [pscustomobject]@{ Name = $name; Vendor = $vendor; VramMB = [int]($mem / 1MB); Driver = [string]$p.DriverVersion }
    }
    $gpus = @($gpus | Sort-Object VramMB -Descending)
    $nv = [pscustomobject]@{ Present = $false; Name = ''; VramMB = 0; Driver = ''; Bar1MB = 0 }
    $smi = Get-SqNvidiaSmi
    if ($smi) {
        try {
            $line = (& $smi --query-gpu=name,memory.total,driver_version --format=csv,noheader,nounits 2>$null | Select-Object -First 1)
            if ($line) {
                $f = $line -split ',\s*'
                $nv.Present = $true; $nv.Name = $f[0]; $nv.VramMB = [int]$f[1]; $nv.Driver = $f[2]
            }
            # Resizable BAR: with it the CPU sees the card's whole memory (BAR1 as large as the card), without it 256 MB.
            $q = & $smi -q -d MEMORY 2>$null
            $inBar = $false
            foreach ($l in $q) {
                if ($l -match 'BAR1 Memory Usage') { $inBar = $true; continue }
                if ($inBar -and $l -match 'Total\s*:\s*(\d+)\s*MiB') { $nv.Bar1MB = [int]$Matches[1]; break }
            }
        } catch { }
    }
    $ramGB = $(if ($cs.TotalPhysicalMemory) { [int][Math]::Round($cs.TotalPhysicalMemory / 1GB) } else { 0 })
    [pscustomobject]@{
        Build      = $build
        OsName     = [string]$cv.ProductName
        Display    = [string]$cv.DisplayVersion
        Cpu        = $(if ($cpu) { ([string]$cpu.Name).Trim() } else { '' })
        Cores      = $(if ($cpu) { [int]$cpu.NumberOfCores } else { 0 })
        Threads    = $(if ($cpu) { [int]$cpu.NumberOfLogicalProcessors } else { [Environment]::ProcessorCount })
        Avx2       = (Test-SqAvx2)
        RamGB      = $ramGB
        Gpus       = $gpus
        Nvidia     = $nv
    }
}

function New-SqCheck([string]$Area, [string]$Name, [string]$Status, [string]$Detail, [string]$Fix = '', [string]$Action = '') {
    [pscustomobject]@{ Area = $Area; Name = $Name; Status = $Status; Detail = $Detail; Fix = $Fix; Action = $Action }
}

function Get-SqGameExe([string]$Repo) {
    $file = Join-Path $Repo 'game-path.txt'
    foreach ($c in @((Get-Content -LiteralPath $file -ErrorAction SilentlyContinue | Select-Object -First 1), 'D:\GTA6\game_scarlett_master.exe')) {
        if ($c -and (Test-Path -LiteralPath $c)) { return (Resolve-Path -LiteralPath $c).Path }
    }
    return $null
}

function Get-SqLarpExe([string]$Repo) {
    foreach ($p in @('target\pgo-use\release\squeegta.exe', 'target\release\squeegta.exe')) {
        $f = Join-Path $Repo $p
        if (Test-Path -LiteralPath $f) { return $f }
    }
    return $null
}

function Get-SqChecks([string]$Repo, $Settings, $Hw = $null) {
    if (-not $Hw) { $Hw = Get-SqHardware }
    Update-SqPath
    $c = @()

    # ---- Windows
    # (The registry's ProductName still says Windows 10 on Windows 11: the build tells them apart.)
    $osName = $(if ($Hw.Build -ge 22000) { $Hw.OsName -replace 'Windows 10', 'Windows 11' } else { $Hw.OsName })
    $os = "$osName $($Hw.Display) (build $($Hw.Build))"
    if ($Hw.Build -ge 26100) { $c += New-SqCheck 'Windows' 'Windows version' 'ok' $os }
    elseif ($Hw.Build -ge 22000) { $c += New-SqCheck 'Windows' 'Windows version' 'warn' $os 'Update to Windows 11 24H2 or newer (Settings > Windows Update): the fast GPU upload path needs it.' }
    else { $c += New-SqCheck 'Windows' 'Windows version' 'warn' $os 'Windows 11 24H2 or newer is recommended: on Windows 10 the fast GPU upload path is not available.' }
    $hags = (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers' -Name HwSchMode -ErrorAction SilentlyContinue).HwSchMode
    if ($hags -eq 2) { $c += New-SqCheck 'Windows' 'Hardware-accelerated GPU scheduling' 'ok' 'On' }
    else { $c += New-SqCheck 'Windows' 'Hardware-accelerated GPU scheduling' 'warn' 'Off' 'Turn it on: DLSS frame generation (RTX 40 and newer) needs it, and it can help frame pacing with FSR frame generation. Restart after.' 'hags' }
    $scheme = (& powercfg /getactivescheme 2>$null) -join ' '
    if ($scheme -match 'a1841308-3541-4fab-bc81-f71556f20b4a') { $c += New-SqCheck 'Windows' 'Power plan' 'warn' 'Power saver' 'Pick Balanced or High performance in Power options.' }
    else { $c += New-SqCheck 'Windows' 'Power plan' 'ok' (($scheme -replace '.*\(', '' -replace '\).*', '').Trim()) }

    # ---- Processor and memory
    $cpuText = "$($Hw.Cpu): $($Hw.Cores) cores, $($Hw.Threads) threads"
    if (-not $Hw.Avx2) { $c += New-SqCheck 'Hardware' 'Processor' 'fail' "$cpuText, no AVX2" 'This build needs a processor with AVX2 (Ryzen, or Intel from 2013 on).' }
    elseif ($Hw.Threads -lt 12) { $c += New-SqCheck 'Hardware' 'Processor' 'warn' $cpuText 'Fewer than 12 threads: expect low FPS in the city.' }
    else { $c += New-SqCheck 'Hardware' 'Processor' 'ok' $cpuText }
    # (32 GB sticks read as 31: Windows leaves out what the hardware keeps.)
    if ($Hw.RamGB -ge 30) { $c += New-SqCheck 'Hardware' 'Memory' 'ok' "$($Hw.RamGB) GB" }
    elseif ($Hw.RamGB -ge 16) { $c += New-SqCheck 'Hardware' 'Memory' 'warn' "$($Hw.RamGB) GB" '32 GB is recommended; with 16 GB close other programs.' }
    else { $c += New-SqCheck 'Hardware' 'Memory' 'fail' "$($Hw.RamGB) GB" 'At least 16 GB of memory is needed.' }

    # ---- Graphics card
    $g = $Hw.Gpus | Select-Object -First 1
    if (-not $g) { $c += New-SqCheck 'Graphics' 'Graphics card' 'fail' 'None found' 'A DirectX 12 card (NVIDIA RTX recommended) and its driver are needed.' }
    else {
        $vram = $(if ($Hw.Nvidia.Present) { $Hw.Nvidia.VramMB } else { $g.VramMB })
        $text = "$($g.Name), $([Math]::Round($vram / 1024)) GB"
        if ($g.Vendor -eq 'nvidia' -and $vram -ge 10000) { $c += New-SqCheck 'Graphics' 'Graphics card' 'ok' $text }
        elseif ($g.Vendor -eq 'nvidia') { $c += New-SqCheck 'Graphics' 'Graphics card' 'warn' $text 'Less than 10 GB: use 3 GB texture streaming (the hardware profile does).' }
        else { $c += New-SqCheck 'Graphics' 'Graphics card' 'warn' $text 'Squeegeeta is tuned and tested on NVIDIA RTX; other cards are untested.' }
        if ($Hw.Nvidia.Present) {
            $c += New-SqCheck 'Graphics' 'NVIDIA driver' 'info' $Hw.Nvidia.Driver 'Keep it current (NVIDIA app or nvidia.com/drivers); RTX 50 cards need a recent driver.'
            if ($Hw.Nvidia.Bar1MB -gt 256) { $c += New-SqCheck 'Graphics' 'Resizable BAR' 'ok' "On (the CPU sees $([Math]::Round($Hw.Nvidia.Bar1MB / 1024)) GB of the card)" }
            elseif ($Hw.Nvidia.Bar1MB -gt 0) {
                $c += New-SqCheck 'Graphics' 'Resizable BAR' 'fail' 'Off (256 MB window)' ('Turn on Resizable BAR in the BIOS: enable "Above 4G Decoding" and "Re-Size BAR Support", ' +
                    'and turn CSM off (needs Windows installed in UEFI mode). A BIOS update can turn it off again. Without it frames are much slower.') 'rebar'
            } else { $c += New-SqCheck 'Graphics' 'Resizable BAR' 'warn' 'Could not be read' 'Check NVIDIA Control Panel > System Information > Resizable BAR.' 'rebar' }
        } elseif ($g.Vendor -eq 'amd') {
            $c += New-SqCheck 'Graphics' 'Resizable BAR' 'info' 'Not readable for AMD here' 'Make sure Smart Access Memory / Resizable BAR is on in the BIOS (Adrenalin > Performance > Tuning shows it).' 'rebar'
        }
    }

    # ---- Scripts and antivirus
    if (Test-SqScriptPolicy) { $c += New-SqCheck 'Windows' 'PowerShell scripts' 'ok' "Allowed ($(Get-SqScriptPolicy))" }
    else { $c += New-SqCheck 'Windows' 'PowerShell scripts' 'warn' "Blocked ($(Get-SqScriptPolicy))" 'Allow local scripts for this user (RemoteSigned): the shortcut then needs no bypass flag.' 'execpolicy' }
    $av = Get-SqAntivirus
    $ex = Get-SqExceptionFolders $Repo
    $avText = $(if ($av) { $av -join ', ' } else { 'None reported' })
    $thirdParty = [bool]($av | Where-Object { $_ -notmatch 'Windows Defender|Microsoft Defender' })
    $avFix = 'Add the two folders below as exceptions (Antivirus exceptions button). larp loads and patches the game in memory, and ' +
        'mods load into it, which behaviour checks can mistake for malware.'
    $c += New-SqCheck 'Antivirus' 'Antivirus' $(if ($thirdParty) { 'warn' } else { 'info' }) $avText $avFix 'antivirus'
    foreach ($e in $ex) { $c += New-SqCheck 'Antivirus' $e.Name 'info' $e.Path "Exception: $($e.Why)" 'antivirus' }

    # ---- Software to build Squeegeeta
    if (Test-SqCommand git) { $c += New-SqCheck 'Software' 'Git' 'ok' ((& git --version 2>$null) -replace 'git version ', '') }
    else { $c += New-SqCheck 'Software' 'Git' 'fail' 'Not installed' 'Install Git (gets and updates Squeegeeta).' 'git' }
    if (Test-SqCommand cargo) { $c += New-SqCheck 'Software' 'Rust' 'ok' ((& rustc --version 2>$null) -replace 'rustc ', '') }
    else { $c += New-SqCheck 'Software' 'Rust' 'fail' 'Not installed' 'Install Rust (rustup): it builds squeegta.exe.' 'rust' }
    $vs = Get-SqVsTools
    if ($vs) { $c += New-SqCheck 'Software' 'C++ build tools' 'ok' $vs }
    else {
        $half = Get-SqVsHalf
        if ($half -and $half.Restart) { $c += New-SqCheck 'Software' 'C++ build tools' 'fail' 'Restart needed' 'Its install is waiting for Windows. Restart the PC, then Check again.' 'buildtools' }
        elseif ($half -and $half.BuildTools) { $c += New-SqCheck 'Software' 'C++ build tools' 'fail' 'Build Tools are there, C++ is not' 'Press Fix selected: it adds "Desktop development with C++" (about 6 GB, one admin prompt).' 'buildtools' }
        else { $c += New-SqCheck 'Software' 'C++ build tools' 'fail' 'Not installed' 'Press Fix selected: it installs Microsoft''s compiler (about 6 GB, one admin prompt). The C++ Redistributable is something else and does not count.' 'buildtools' }
    }
    if (-not (Test-SqCommand winget)) {
        $c += New-SqCheck 'Software' 'winget' 'warn' 'Not found' 'Install "App Installer" from the Microsoft Store so missing software can install by itself.' 'winget'
    }

    # ---- Disk
    foreach ($d in @(@{ Name = 'Disk space (Squeegeeta folder)'; Path = $Repo; Need = 60 })) {
        try {
            $root = [IO.Path]::GetPathRoot((Resolve-Path -LiteralPath $d.Path).Path)
            $free = [Math]::Round((New-Object IO.DriveInfo $root).AvailableFreeSpace / 1GB)
            $status = $(if ($free -ge $d.Need) { 'ok' } else { 'warn' })
            $c += New-SqCheck 'Disk' $d.Name $status "$free GB free on $root" $(if ($status -eq 'warn') { "Free at least $($d.Need) GB there." } else { '' })
        } catch { }
    }

    # ---- Squeegeeta itself
    $gameExe = Get-SqGameExe $Repo
    $larp = Get-SqLarpExe $Repo
    if (-not $gameExe) { $c += New-SqCheck 'Game' 'Game files' 'fail' 'game_scarlett_master.exe not found' 'Point Squeegeeta at your own copy of the game (the folder with game_scarlett_master.exe).' 'gamepath' }
    elseif (-not $larp) { $c += New-SqCheck 'Game' 'Game files' 'info' $gameExe 'Its version is checked once squeegta.exe is built (press Play once).' 'gamepath' }
    else {
        $hash = ''
        try { $hash = ((& $larp inspect $gameExe 2>$null) | Where-Object { $_ -match '^blake3\s+([0-9a-f]{64})' } | Select-Object -First 1) -replace '^blake3\s+', '' } catch { }
        if ($hash -eq $script:SqGameBlake3) { $c += New-SqCheck 'Game' 'Game files' 'ok' "$gameExe (the supported version)" '' 'gamepath' }
        elseif ($hash) { $c += New-SqCheck 'Game' 'Game files' 'fail' "$gameExe is another version ($($hash.Substring(0, 12)))" 'Squeegeeta only supports the Xbox Series master build (b99f876b...). Pick that copy.' 'gamepath' }
        else { $c += New-SqCheck 'Game' 'Game files' 'warn' $gameExe 'Its version could not be read.' 'gamepath' }
    }
    $rt = Get-ChildItem -LiteralPath (Get-SqRuntimeRoot $Repo) -Recurse -Directory -Filter 'shader-replace' -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($rt) { $c += New-SqCheck 'Game' 'larp runtime folder' 'ok' $rt.Parent.FullName }
    else {
        $c += New-SqCheck 'Game' 'larp runtime folder' 'fail' 'Missing' ('Its download source (larp community releases) was taken down on 2026-12-15. On a PC that has it, ' +
            'Check my PC > Export runtime makes a ZIP; here, Import runtime puts it in place.') 'runtime-import'
    }
    if ($larp) { $c += New-SqCheck 'Game' 'squeegta.exe' 'ok' $larp }
    else { $c += New-SqCheck 'Game' 'squeegta.exe' 'info' 'Not built yet' 'Play builds it the first time (10-30 minutes).' }
    if ($Hw.Nvidia.Present) {
        if ($Settings -and $Settings.NvProfile2 -eq '1') { $c += New-SqCheck 'Game' 'NVIDIA shader heap setting' 'ok' 'Set (2 GB for squeegta.exe)' '' 'nvprofile' }
        elseif ($larp) { $c += New-SqCheck 'Game' 'NVIDIA shader heap setting' 'warn' 'Not set on this PC' 'Set the driver profile for squeegta.exe (one admin prompt): fewer pipeline rebuilds while playing.' 'nvprofile' }
        else { $c += New-SqCheck 'Game' 'NVIDIA shader heap setting' 'info' 'After the first build' 'Set once squeegta.exe is built.' }
    }
    $desk = [Environment]::GetFolderPath('Desktop')
    $lnk = @((Join-Path $desk 'Squeegeeta.lnk'), (Join-Path $desk 'SqueeGTA VI.lnk')) | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
    if ($lnk) { $c += New-SqCheck 'Game' 'Desktop shortcut' 'ok' $lnk '' 'shortcut' }
    else { $c += New-SqCheck 'Game' 'Desktop shortcut' 'info' 'None' 'Make one to open the launcher.' 'shortcut' }
    return $c
}

function Join-SqArguments([string[]]$List) { @($List | ForEach-Object { if ($_ -match '\s') { "`"$_`"" } else { $_ } }) -join ' ' }
function Invoke-SqWinget([string]$Id, [string[]]$Extra = @()) {
    $args_ = @('install', '--id', $Id, '-e', '--source', 'winget', '--accept-package-agreements', '--accept-source-agreements') + $Extra
    # (A window of its own: the launcher's console is hidden, and a long install would look frozen without its progress.)
    # (Windows PowerShell joins the list with spaces and quotes nothing: a value with a space arrived in pieces.)
    $p = Start-Process -FilePath 'winget' -ArgumentList (Join-SqArguments $args_) -Wait -PassThru
    Update-SqPath
    return ($p.ExitCode -eq 0 -or $p.ExitCode -eq -1978335189)   # 0x8A15002B: already installed
}

function Invoke-SqDownloadRun([string]$Url, [string]$Name, [string[]]$Arguments, [switch]$Elevate, [string]$Sha256Url = '') {
    $dir = Join-Path $env:TEMP 'squeegeeta-setup'
    New-Item -ItemType Directory -Force $dir | Out-Null
    $file = Join-Path $dir $Name
    $old = $ProgressPreference; $ProgressPreference = 'SilentlyContinue'
    try { Invoke-WebRequest -UseBasicParsing -Uri $Url -OutFile $file } finally { $ProgressPreference = $old }
    # Run only a file its publisher signed, or one matching the SHA-256 the publisher gives beside it.
    $sig = Get-AuthenticodeSignature -FilePath $file
    if ($sig.Status -ne 'Valid') {
        if (-not $Sha256Url) { throw "$Name from $Url is not validly signed ($($sig.Status)); not run." }
        $raw = (Invoke-WebRequest -UseBasicParsing -Uri $Sha256Url).Content
        if ($raw -is [byte[]]) { $raw = [Text.Encoding]::ASCII.GetString($raw) }
        $want = ([string]$raw -split '\s+')[0].Trim().ToUpperInvariant()
        if ((Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash -ne $want) { throw "$Name does not match its published SHA-256; not run." }
    }
    $p = $(if ($Elevate) { Start-Process -FilePath $file -ArgumentList $Arguments -Verb RunAs -Wait -PassThru } else { Start-Process -FilePath $file -ArgumentList $Arguments -Wait -PassThru })
    Update-SqPath
    $script:sqSetupExit = $p.ExitCode
    return ($p.ExitCode -in 0, 3010)
}

function Invoke-SqFix([string]$Action, [string]$Repo, $Settings, [scriptblock]$Say = { param($t) Write-Host $t }) {
    $hasWinget = Test-SqCommand winget
    switch ($Action) {
        'git' {
            & $Say 'Installing Git...'
            if ($hasWinget) { return (Invoke-SqWinget 'Git.Git' @('--silent')) }
            $rel = Invoke-RestMethod -UseBasicParsing 'https://api.github.com/repos/git-for-windows/git/releases/latest'
            $asset = $rel.assets | Where-Object { $_.name -match '^Git-.*-64-bit\.exe$' } | Select-Object -First 1
            return (Invoke-SqDownloadRun $asset.browser_download_url $asset.name @('/VERYSILENT', '/NORESTART') -Elevate)
        }
        'rust' {
            & $Say 'Installing Rust (rustup)...'
            if ($hasWinget) { $ok = Invoke-SqWinget 'Rustlang.Rustup' @('--silent') }
            else {
                $u = 'https://static.rust-lang.org/rustup/dist/x86_64-pc-windows-msvc/rustup-init.exe'
                $ok = Invoke-SqDownloadRun $u 'rustup-init.exe' @('-y', '--default-toolchain', 'stable', '--profile', 'minimal') -Sha256Url "$u.sha256"
            }
            Update-SqPath
            if (Test-SqCommand rustup) { & rustup default stable 2>$null | Out-Null }
            return $ok
        }
        'buildtools' {
            & $Say 'Installing Visual Studio Build Tools with C++ (about 6 GB; Windows asks for permission once; this takes a while)...'
            # Microsoft's own installer, with its progress window. (Not through winget: that call failed at once on every PC,
            # its options in pieces, and where Build Tools are already there winget has nothing to do.)
            $vsArgs = '--passive --norestart --add Microsoft.VisualStudio.Workload.VCTools --includeRecommended'
            $half = Get-SqVsHalf; $setup = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio\Installer\setup.exe'
            if ($half -and $half.Restart) { throw 'its install is waiting for a restart. Restart the PC, then Check again.' }
            if ($half -and $half.BuildTools -and (Test-Path -LiteralPath $setup)) {
                $p = Start-Process -FilePath $setup -ArgumentList "modify --installPath `"$($half.BuildTools)`" $vsArgs" -Verb RunAs -Wait -PassThru
                $script:sqSetupExit = $p.ExitCode
            } else { [void](Invoke-SqDownloadRun 'https://aka.ms/vs/17/release/vs_BuildTools.exe' 'vs_BuildTools.exe' @("--wait $vsArgs") -Elevate) }
            if ($script:sqSetupExit -eq 3010) { & $Say 'C++ is installed. Restart the PC, then Check again.'; return $true }
            if (Get-SqVsTools) { & $Say 'C++ is installed.'; return $true }
            throw "the installer ended without C++ (code $script:sqSetupExit). Restart the PC and try again, or get Build Tools from visualstudio.microsoft.com/visual-cpp-build-tools and tick `"Desktop development with C++`"."
        }
        'antivirus' {
            # The explanation, with both folders on the clipboard (one per line) to paste into the antivirus.
            $paths = (Get-SqExceptionFolders $Repo | ForEach-Object { $_.Path }) -join "`r`n"
            try { Add-Type -AssemblyName System.Windows.Forms; [System.Windows.Forms.Clipboard]::SetText($paths) } catch { }
            & $Say 'The two folders are on the clipboard.'
            try { [void][System.Windows.Forms.MessageBox]::Show((Get-SqAntivirusHelp $Repo) + "`r`n`r`n(The two folders are on the clipboard.)", 'Antivirus exceptions') } catch { Write-Host (Get-SqAntivirusHelp $Repo) }
            return $false
        }
        'execpolicy' {
            if (Set-SqScriptPolicy) { & $Say "Local scripts allowed for this user ($(Get-SqScriptPolicy))."; return $true }
            & $Say 'A policy of this PC or your organisation keeps scripts blocked: the shortcut keeps the bypass flag.'
            return $false
        }
        'winget' {
            Start-Process 'ms-windows-store://pdp/?productid=9NBLGGH4NNS1'
            & $Say 'The Microsoft Store opened at App Installer: install or update it, then Check again.'
            return $false
        }
        'hags' {
            & $Say 'Turning on hardware-accelerated GPU scheduling (Windows asks for permission; restart afterwards)...'
            $cmd = "Set-ItemProperty -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers' -Name HwSchMode -Value 2 -Type DWord"
            $p = Start-Process -FilePath 'powershell.exe' -ArgumentList '-NoProfile', '-Command', $cmd -Verb RunAs -Wait -PassThru
            if ($p.ExitCode -eq 0) { & $Say 'Done: restart the PC for it to take effect.'; return $true }
            return $false
        }
        'rebar' {
            Start-Process 'https://www.nvidia.com/en-us/geforce/news/geforce-rtx-30-series-resizable-bar-support/'
            & $Say 'Resizable BAR is a BIOS setting: enable Above 4G Decoding and Re-Size BAR, turn CSM off, save and restart. The page that opened shows how.'
            return $false
        }
        'nvprofile' {
            $larp = Get-SqLarpExe $Repo
            if (-not $larp) { & $Say 'Play once first: squeegta.exe is not built yet.'; return $false }
            & $Say 'Setting NVIDIA''s shader heap for squeegta.exe (Windows asks for permission)...'
            $p = Start-Process -FilePath $larp -ArgumentList 'nv-profile', '--mb', '2048', '--exe', 'vodka.exe' -Verb RunAs -Wait -PassThru
            return ($p.ExitCode -eq 0)
        }
        'gamepath' {
            Add-Type -AssemblyName System.Windows.Forms
            $pick = New-Object System.Windows.Forms.OpenFileDialog
            $pick.Title = 'Find your game_scarlett_master.exe'
            $pick.Filter = 'game_scarlett_master.exe|game_scarlett_master.exe|Programs (*.exe)|*.exe'
            if ($pick.ShowDialog() -ne 'OK') { return $false }
            Set-Content -LiteralPath (Join-Path $Repo 'game-path.txt') -Value $pick.FileName
            return $true
        }
        'runtime-import' {
            Add-Type -AssemblyName System.Windows.Forms
            $pick = New-Object System.Windows.Forms.OpenFileDialog
            $pick.Title = 'Pick the runtime ZIP made by Export runtime on another PC'
            $pick.Filter = 'ZIP|*.zip'
            if ($pick.ShowDialog() -ne 'OK') { return $false }
            & $Say 'Unpacking the runtime...'
            $runtime = Get-SqRuntimeRoot $Repo
            New-Item -ItemType Directory -Force $runtime | Out-Null
            Expand-Archive -LiteralPath $pick.FileName -DestinationPath $runtime -Force
            $ok = [bool](Get-ChildItem -LiteralPath $runtime -Recurse -Directory -Filter 'shader-replace' -ErrorAction SilentlyContinue | Select-Object -First 1)
            if (-not $ok) { & $Say 'That ZIP has no shader-replace folder: not a runtime ZIP.' }
            return $ok
        }
        'runtime-export' {
            $runtime = Get-SqRuntimeRoot $Repo
            if (-not (Test-Path -LiteralPath $runtime)) { & $Say 'No runtime folder on this PC to export.'; return $false }
            $zip = Join-Path ([Environment]::GetFolderPath('Desktop')) 'NOT-LOGS-runtime-for-another-PC.zip'
            & $Say 'Zipping the runtime folder (a minute)...'
            if (Test-Path -LiteralPath $zip) { Remove-Item -LiteralPath $zip -Force }
            Compress-Archive -Path (Join-Path $runtime '*') -DestinationPath $zip
            & $Say "Runtime ZIP: $zip (for setting up another PC: there, Check my PC > Import runtime). No logs in it: those are on the Logs tab."
            return $true
        }
        'shortcut' {
            # With the Trainer (its scripts in this repository's trainer\ since 12-23), its own shortcuts: SqueeGTA VI and
            # SqueeGTA VI Trainer. Otherwise the launcher's.
            $toolsDir = Join-Path $Repo 'trainer'
            if (Test-Path -LiteralPath (Join-Path $toolsDir 'Shortcuts.ps1')) {
                . (Join-Path $toolsDir 'Shortcuts.ps1')
                New-SqueegeetaShortcuts $Repo $toolsDir ([Environment]::GetFolderPath('Desktop'))
                & $Say 'SqueeGTA VI and SqueeGTA VI Trainer shortcuts are on the desktop.'
                return $true
            }
            $shell = New-Object -ComObject WScript.Shell
            $link = $shell.CreateShortcut((Join-Path ([Environment]::GetFolderPath('Desktop')) 'Squeegeeta.lnk'))
            $link.TargetPath = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
            # No hidden window and no policy bypass where scripts are allowed (those two flags together are how
            # malware starts PowerShell, and antivirus watches for them): the window starts minimized instead.
            $bypass = $(if (Set-SqScriptPolicy) { '' } else { '-ExecutionPolicy Bypass ' })
            $link.Arguments = "-NoProfile $bypass-File `"$(Join-Path $Repo 'scripts\Squeegeeta.ps1')`""
            $link.WindowStyle = 7
            $link.WorkingDirectory = $Repo
            $link.IconLocation = "$env:SystemRoot\System32\shell32.dll,137"
            $link.Save()
            & $Say 'A Squeegeeta shortcut is on the desktop.'
            return $true
        }
        default { return $false }
    }
}

# ---- Hardware profiles (2026-12-24): starting points from the PC the settings were measured on.
# Speed: the card's against the RTX 3080 12 GB in ordinary games (published reviews, rounded; estimates for this game).
# Everything in Check my PC is taken as done (Resizable BAR above all): nothing is held back for it (user).
# Nothing slower than the RTX 3080 is listed (user's choice), and no AMD or Intel cards: this build is untested on them.
$SqGpus = @(
    [pscustomobject]@{ Key = '3080-10';  Name = 'GeForce RTX 3080 (10 GB)';     Speed = 0.95; VramGB = 10; Match = 'RTX 3080$' }
    [pscustomobject]@{ Key = '3080-12';  Name = 'GeForce RTX 3080 (12 GB)';     Speed = 1.00; VramGB = 12; Match = 'RTX 3080$' }
    [pscustomobject]@{ Key = '3080ti';   Name = 'GeForce RTX 3080 Ti';          Speed = 1.07; VramGB = 12; Match = 'RTX 3080 Ti$' }
    [pscustomobject]@{ Key = '3090';     Name = 'GeForce RTX 3090';             Speed = 1.08; VramGB = 24; Match = 'RTX 3090$' }
    [pscustomobject]@{ Key = '3090ti';   Name = 'GeForce RTX 3090 Ti';          Speed = 1.17; VramGB = 24; Match = 'RTX 3090 Ti$' }
    [pscustomobject]@{ Key = '4070';     Name = 'GeForce RTX 4070';             Speed = 1.00; VramGB = 12; Match = 'RTX 4070$' }
    [pscustomobject]@{ Key = '4070s';    Name = 'GeForce RTX 4070 SUPER';       Speed = 1.15; VramGB = 12; Match = 'RTX 4070 SUPER$' }
    [pscustomobject]@{ Key = '4070ti';   Name = 'GeForce RTX 4070 Ti';          Speed = 1.17; VramGB = 12; Match = 'RTX 4070 Ti$' }
    [pscustomobject]@{ Key = '4070tis';  Name = 'GeForce RTX 4070 Ti SUPER';    Speed = 1.30; VramGB = 16; Match = 'RTX 4070 Ti SUPER$' }
    [pscustomobject]@{ Key = '4080';     Name = 'GeForce RTX 4080 / SUPER';     Speed = 1.52; VramGB = 16; Match = 'RTX 4080( SUPER)?$' }
    [pscustomobject]@{ Key = '4090';     Name = 'GeForce RTX 4090';             Speed = 1.75; VramGB = 24; Match = 'RTX 4090$' }
    [pscustomobject]@{ Key = '5070';     Name = 'GeForce RTX 5070';             Speed = 1.12; VramGB = 12; Match = 'RTX 5070$' }
    [pscustomobject]@{ Key = '5070ti';   Name = 'GeForce RTX 5070 Ti';          Speed = 1.45; VramGB = 16; Match = 'RTX 5070 Ti$' }
    [pscustomobject]@{ Key = '5080';     Name = 'GeForce RTX 5080';             Speed = 1.65; VramGB = 16; Match = 'RTX 5080$' }
    [pscustomobject]@{ Key = '5090';     Name = 'GeForce RTX 5090';             Speed = 2.10; VramGB = 32; Match = 'RTX 5090$' }
)
# Level: the game keeps about 9 to 11 threads busy, so cores count as much as gaming speed. 'mid' is the Ryzen 7 5800X3D
# (measured), 'light' what the Ryzen 5 5600X (measured before it) needed, 'high' is clearly past both.
$SqCpus = @(
    [pscustomobject]@{ Key = 'r5-5600';    Name = 'Ryzen 5 5600 / 5600X';          Level = 'light'; Match = 'Ryzen 5 5600X?\b' }
    [pscustomobject]@{ Key = 'r7-5700x';   Name = 'Ryzen 7 5700X / 5800X';         Level = 'light'; Match = 'Ryzen 7 5(700X|800X)\b' }
    [pscustomobject]@{ Key = 'r7-5800x3d'; Name = 'Ryzen 7 5700X3D / 5800X3D';     Level = 'mid';   Match = 'Ryzen 7 5(700|800)X3D' }
    [pscustomobject]@{ Key = 'r9-5900x';   Name = 'Ryzen 9 5900X / 5950X';         Level = 'mid';   Match = 'Ryzen 9 59[05]0X' }
    [pscustomobject]@{ Key = 'r5-7600';    Name = 'Ryzen 5 7500F / 7600 / 7600X';  Level = 'mid';   Match = 'Ryzen 5 7(500F|600X?)\b' }
    [pscustomobject]@{ Key = 'r7-7700';    Name = 'Ryzen 7 7700 / 7700X';          Level = 'mid';   Match = 'Ryzen 7 7700X?\b' }
    [pscustomobject]@{ Key = 'r7-7800x3d'; Name = 'Ryzen 7 7800X3D';               Level = 'high';  Match = 'Ryzen 7 7[78]00X3D' }
    [pscustomobject]@{ Key = 'r9-7900';    Name = 'Ryzen 9 7900X / 7950X / X3D';   Level = 'high';  Match = 'Ryzen 9 79[05]0' }
    [pscustomobject]@{ Key = 'r5-9600x';   Name = 'Ryzen 5 9600X';                 Level = 'mid';   Match = 'Ryzen 5 9600' }
    [pscustomobject]@{ Key = 'r7-9700x';   Name = 'Ryzen 7 9700X';                 Level = 'mid';   Match = 'Ryzen 7 9700' }
    [pscustomobject]@{ Key = 'r7-9800x3d'; Name = 'Ryzen 7 9800X3D / 9850X3D';     Level = 'high';  Match = 'Ryzen 7 98[05]0X3D' }
    [pscustomobject]@{ Key = 'r9-9900';    Name = 'Ryzen 9 9900X / 9950X / X3D';   Level = 'high';  Match = 'Ryzen 9 99[05]0' }
    [pscustomobject]@{ Key = 'i5-12400';   Name = 'Core i5-12400 / 13400 / 14400'; Level = 'light'; Match = 'i5-1[234]400' }
    [pscustomobject]@{ Key = 'i5-12600k';  Name = 'Core i5-12600K';                Level = 'light'; Match = 'i5-12600K' }
    [pscustomobject]@{ Key = 'i7-12700k';  Name = 'Core i7-12700 / 12700K';        Level = 'mid';   Match = 'i7-12700' }
    [pscustomobject]@{ Key = 'i9-12900k';  Name = 'Core i9-12900K';                Level = 'mid';   Match = 'i9-12900' }
    [pscustomobject]@{ Key = 'i5-13600k';  Name = 'Core i5-13600K / 14600K';       Level = 'mid';   Match = 'i5-1[34]600K' }
    [pscustomobject]@{ Key = 'i7-13700k';  Name = 'Core i7-13700K / 14700K';       Level = 'high';  Match = 'i7-1[34]700K' }
    [pscustomobject]@{ Key = 'i9-13900k';  Name = 'Core i9-13900K / 14900K';       Level = 'high';  Match = 'i9-1[34]900K' }
    [pscustomobject]@{ Key = 'u5-245k';    Name = 'Core Ultra 5 245K';             Level = 'mid';   Match = 'Ultra 5 (processor )?245K' }
    [pscustomobject]@{ Key = 'u7-265k';    Name = 'Core Ultra 7 265K';             Level = 'high';  Match = 'Ultra 7 (processor )?265K' }
    [pscustomobject]@{ Key = 'u9-285k';    Name = 'Core Ultra 9 285K';             Level = 'high';  Match = 'Ultra 9 (processor )?285K' }
)
# The most NVIDIA's own frame generation (DLSS) can show of each real frame: 4 on an RTX 50, 2 on an RTX 40, 0 on the
# rest, whose cards it does not start on. Laptop cards count too. (The engine does up to 6; more than 4 is not offered.)
function Get-SqDlssFrameGen([string[]]$Names) {
    if ($Names -match 'RTX\s*50[5-9]0') { return 4 }
    if ($Names -match 'RTX\s*40[5-9]0') { return 2 }
    return 0
}
# Whether "Max ray tracing" is offered: a fast RTX card with 16 GB or more (the engine's raw reflection rays take about
# 2.5 GB more). Laptop cards have less of both.
function Get-SqMaxRays([string[]]$Names) {
    return [bool](@($Names) -match 'RTX\s*(3090|4070\s*Ti\s*SUPER|4080|4090|5070\s*Ti|5080|5090)(?!.*Laptop)')
}
# The listed part a PC's own name stands for, or 'other'. (Laptop parts are other: slower than the desktop ones.)
function Find-SqGpu([string]$Name, [int]$VramMB) {
    $n = ($Name -replace '\s*\d+\s*GB$', '').Trim()
    if ($n -match 'Laptop|Max-Q|Mobile') { return 'other' }
    $g = @($SqGpus | Where-Object { $n -match $_.Match })
    if (-not $g) { return 'other' }
    if ($g.Count -gt 1) { $g = @($g | Sort-Object { [Math]::Abs($_.VramGB * 1024 - $VramMB) }) }
    return $g[0].Key
}
function Find-SqCpu([string]$Name) {
    $n = ($Name -replace '\((R|TM)\)', '') -replace '\s+', ' '
    if ($n -match '\d(H|HX|HS|U|P)\b|HX3D') { return 'other' }
    $c = $SqCpus | Where-Object { $n -match $_.Match } | Select-Object -First 1
    if ($c) { return $c.Key }
    return 'other'
}
# What the card decides: how big the game is drawn and shown, and the memory for textures.
# Frame generation stays off on every card: the picture is picked to hold about 30 real frames in the busiest streets,
# and made-up frames on top of so few feel slow to steer. It is there to pick for who wants it.
# From sessions on the RTX 3080 12 GB at 7,000 draws a frame, the card the limit: 32.0 ms with Quality at 1920x1080, 35.5
# with Ultra quality (1.33 times the pixels), so about 21.5 ms whatever the size and 10.5 ms for Quality's pixels. Each
# picture below as that card would take it; a card gets the best one its speed brings under 33.3 ms, 30 fps.
# (Only the first two are measured.) 'other': the lightest that still looks like the game.
# An ultrawide screen (width given) gets an ultrawide picture on every card: a 16:9 one would leave black bars.
function Get-SqGpuValues([string]$Key, [int]$ScreenHeight, [int]$VramMB = 0, [string]$Name = '', [int]$ScreenWidth = 0) {
    $wide = @(Get-SqWideSizes $ScreenWidth $ScreenHeight)
    $v = [ordered]@{ Console = 'series-s'; Resolution = ''; Upscaler = 'dlss'; Quality4 = 'quality'; DlssModel = 'auto'; FullReflections = '1'; FrameGen2 = 'off'; Reflex = 'on' }
    $g = $SqGpus | Where-Object { $_.Key -eq $Key } | Select-Object -First 1
    if ($g) {
        $steps = @(@{ R = ''; Q = 'quality'; Ms = 32.0 }, @{ R = ''; Q = 'ultraquality'; Ms = 35.5 })
        if ($ScreenHeight -ge 2160) { $steps += @{ R = '1440p'; Q = 'quality'; Ms = 41.7 }, @{ R = '4k'; Q = 'performance'; Ms = 49.0 }, @{ R = '4k'; Q = 'quality'; Ms = 67.0 } }
        elseif ($ScreenHeight -ge 1440) { $steps += @{ R = '1440p'; Q = 'quality'; Ms = 41.7 }, @{ R = '1440p'; Q = 'ultraquality'; Ms = 47.9 } }
        else { $steps += @{ R = ''; Q = 'dlaa'; Ms = 45.0 } }
        if ($wide) {
            # The times above as a line over the pixels drawn (1 = Quality at 1920x1080), the lightest first.
            $steps = @(foreach ($z in $wide) { foreach ($q in @('performance', 0.5), @('balanced', 0.58), @('quality', (2 / 3)), @('ultraquality', 0.77)) {
                @{ R = $z.Value; Q = $q[0]; Ms = 20.0 + 11.7 * $z.W * $z.H * $q[1] * $q[1] / (1280 * 720) }
            } }) | Sort-Object { $_.Ms }
            $v.Resolution = $steps[0].R; $v.Quality4 = $steps[0].Q
        }
        foreach ($st in $steps) { if ($st.Ms / $g.Speed -le 33.3) { $v.Resolution = $st.R; $v.Quality4 = $st.Q } }
        $gb = $g.VramGB
    } else {
        $gb = [Math]::Round($VramMB / 1024)
        $v.Quality4 = 'balanced'; $v.FullReflections = '0'
        if ($wide) { $v.Resolution = $wide[0].Value }
        if ($Name -and $Name -notmatch 'RTX') { $v.Upscaler = 'fsr'; $v.Reflex = $(if ($Name -match 'NVIDIA|GeForce') { 'on' } else { 'off' }) }
    }
    $v.StreamBudget2 = $(if ($gb -ge 20) { '10000' } elseif ($gb -ge 15) { '8000' } elseif ($gb -ge 11) { '6500' } elseif ($gb -ge 10) { '5000' } else { '3000' })
    return $v
}
# What the processor decides: how much city there is to run, and the frame rate worth asking for.
function Get-SqCpuValues([string]$Key) {
    $c = $SqCpus | Where-Object { $_.Key -eq $Key } | Select-Object -First 1
    switch ($(if ($c) { $c.Level } else { 'light' })) {
        'high'  { return [ordered]@{ Crowd = '1'; Traffic = '1'; GameDetail2 = ''; Governor5 = '30'; FrameRate3 = '60' } }
        'mid'   { return [ordered]@{ Crowd = '0.85'; Traffic = '0.85'; GameDetail2 = 'smart'; Governor5 = '30'; FrameRate3 = '60' } }
        default { return [ordered]@{ Crowd = '0.7'; Traffic = '0.7'; GameDetail2 = 'smart'; Governor5 = '30'; FrameRate3 = '30' } }
    }
}
# The picture sizes the player has (crates/larp-game/src/settings.rs `resolution`), as the launcher keeps and shows them.
# Old: the other engines (VODKA, GIMZZY) have it too.
$SqSizes = @(
    @{ Value = '720p'; W = 1280; H = 720; Old = $true; Text = '1280 x 720 (lightest)' }
    @{ Value = '936p'; W = 1664; H = 936; Old = $true; Text = '1664 x 936' }
    @{ Value = '1080p'; W = 1920; H = 1080; Old = $true; Text = '1920 x 1080' }
    @{ Value = '1440p'; W = 2560; H = 1440; Old = $true; Text = '2560 x 1440' }
    @{ Value = '4k'; W = 3840; H = 2160; Old = $true; Text = '3840 x 2160 (4K)' }
    @{ Value = '2560x1080'; W = 2560; H = 1080; Old = $false; Text = '2560 x 1080 (ultrawide 21:9)' }
    @{ Value = '3440x1440'; W = 3440; H = 1440; Old = $true; Text = '3440 x 1440 (ultrawide 21:9)' }
    @{ Value = '3840x1600'; W = 3840; H = 1600; Old = $false; Text = '3840 x 1600 (ultrawide 24:10)' }
    @{ Value = '3840x1080'; W = 3840; H = 1080; Old = $false; Text = '3840 x 1080 (ultrawide 32:9)' }
    @{ Value = '3840x1200'; W = 3840; H = 1200; Old = $true; Text = '3840 x 1200 (ultrawide 32:10)' }
    @{ Value = '5120x1440'; W = 5120; H = 1440; Old = $true; Text = '5120 x 1440 (ultrawide 32:9)' }
)
# The size for a screen: its own, else of the sizes shaped like it (within 1%, else the nearest shape) the biggest that
# is not over it. 5120x2160 gets 3440x1440 and 7680x2160 gets 5120x1440: the same shape, made bigger to fill the screen.
function Get-SqFitSize([int]$Width, [int]$Height, [switch]$OldOnly) {
    if ($Width -lt 1 -or $Height -lt 1) { return $null }
    $all = @($SqSizes | Where-Object { $_.Old -or -not $OldOnly })
    $off = { param($z) [Math]::Abs(($z.W / $z.H) / ($Width / $Height) - 1) }
    $least = ($all | ForEach-Object { & $off $_ } | Measure-Object -Minimum).Minimum
    $like = @($all | Where-Object { (& $off $_) -le [Math]::Max(0.01, $least + 0.0001) } | Sort-Object { $_.W * $_.H })
    $in = @($like | Where-Object { $_.W -le $Width -and $_.H -le $Height })
    if ($in) { return $in[-1] }
    return $like[0]
}
# The sizes for an ultrawide screen, the smallest first; none for any other screen.
function Get-SqWideSizes([int]$Width, [int]$Height) {
    $fit = Get-SqFitSize $Width $Height
    if (-not $fit -or $fit.W / $fit.H -lt 2) { return }
    $SqSizes | Where-Object { $_.W -le $fit.W -and [Math]::Abs(($_.W / $_.H) / ($fit.W / $fit.H) - 1) -le 0.02 } | Sort-Object { $_.W * $_.H }
}
# What LARP_RESOLUTION gets for the launcher's Screen size: 'match' is this PC's screen, and an engine without a size
# gets the nearest shape it has.
function Get-SqResolution([string]$Value, [bool]$OldOnly = $false) {
    if (-not $Value) { return '' }
    if ($Value -eq 'match') { $w = Get-SqScreenWidth; $h = Get-SqScreenHeight }
    else {
        $z = $SqSizes | Where-Object { $_.Value -eq $Value } | Select-Object -First 1
        if (-not $z -or $z.Old -or -not $OldOnly) { return $Value }
        $w = $z.W; $h = $z.H
    }
    $fit = Get-SqFitSize $w $h -OldOnly:$OldOnly
    if ($fit) { return $fit.Value }
    return ''
}
# The main screen in real pixels (Windows' display scaling aside).
function Get-SqScreenSize {
    try {
        if (-not ('SqScreen' -as [type])) {
            Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public static class SqScreen {
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern bool EnumDisplaySettingsW(string device, int mode, byte[] into);
    // DEVMODEW: 220 bytes, dmSize at 68, dmPelsWidth at 172, dmPelsHeight at 176; -1 is the mode in use, null the main screen.
    public static int[] Size() {
        var m = new byte[220]; m[68] = 220;
        if (!EnumDisplaySettingsW(null, -1, m)) return new int[] { 0, 0 };
        return new int[] { BitConverter.ToInt32(m, 172), BitConverter.ToInt32(m, 176) };
    }
}
'@
        }
        $z = [SqScreen]::Size()
        if ($z[0] -gt 0 -and $z[1] -gt 0) { return $z }
    } catch { }
    $c = Get-CimInstance Win32_VideoController -ErrorAction SilentlyContinue | Where-Object { $_.CurrentVerticalResolution -gt 0 } | Sort-Object { [int]$_.CurrentVerticalResolution } -Descending | Select-Object -First 1
    if ($c) { return @([int]$c.CurrentHorizontalResolution, [int]$c.CurrentVerticalResolution) }
    return @(1920, 1080)
}
function Get-SqScreenWidth { (Get-SqScreenSize)[0] }
function Get-SqScreenHeight { (Get-SqScreenSize)[1] }
