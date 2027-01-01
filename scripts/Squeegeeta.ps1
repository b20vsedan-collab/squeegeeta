<#
Squeegeeta's settings window and launcher (larp underneath).

  powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\Squeegeeta.ps1

The window's look: LauncherTheme.ps1; plain words for the game's settings: launcher-text.json.
Choices are kept in squeegeeta-data\launcher\settings.json beside this repository. Play builds squeegta.exe (a no-op when up to date), fetches
larp's runtime folder once (its release ZIP: NVIDIA's and AMD's DLLs and larp's replacement shaders, no game files)
and starts the game with the choices as LARP_* settings. The audio output device goes to larp as LARP_AUDIO_DEVICE,
which answers the title's question for the default playback device with it. When the game closes or crashes, the
launcher asks for a note and writes Desktop\squeegeeta-<time>.zip (the log, larp's crash records, the settings).
Logs: squeegeeta-data\launcher\logs. Saves, caches and the runtime: squeegeeta-data\larp (moved from %LOCALAPPDATA% once).
#>
[CmdletBinding()]
param(
    # Start the game with the saved settings at once, without the window (for a desktop shortcut "Play").
    [switch]$Play,
    # Set by the launcher itself when it opens again after updating: no second check.
    [switch]$Updated,
    # With -Updated: go on with what was pressed in the window before ('play' or 'test').
    [string]$Then = ''
)
$ErrorActionPreference = 'Stop'
$here = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
# The commit this window was read from. Play gets the newest files: a window older than those opens again (see Test-SqWindowOld).
$script:windowAt = ''; $script:goOn = ''
if (-not $Play) { try { $script:windowAt = [string](& git -C $here rev-parse HEAD 2>$null) } catch { } }
. (Join-Path $here 'scripts\Versions.ps1')   # Stable, Beta, Alpha: the branch updates come from

# ---- Update at opening ---------------------------------------------------------------
# Start the fetch immediately, but let GUI construction proceed in parallel. The
# headless Play shortcut still waits for its bounded update before starting the game.
$script:updateNote = ''
$script:runUpdated = $false
$script:reloadAfter = $false
$script:startupFetch = $null
$script:startupFetchClock = $null
$script:startupTouched = $false
function Stop-SqStartupFetch {
    if ($script:startupFetch) {
        try { if (-not $script:startupFetch.HasExited) { $script:startupFetch.Kill() } } catch { }
        $script:startupFetch.Dispose()
        $script:startupFetch = $null
    }
}
function Complete-SqStartupFetch([switch]$Wait, [switch]$AllowMerge) {
    if (-not $script:startupFetch) { return $true }
    $oldEap = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
    try {
        $remaining = [Math]::Max(0, 15000 - [int]$script:startupFetchClock.ElapsedMilliseconds)
        if ($Wait -and $remaining -gt 0) { [void]$script:startupFetch.WaitForExit($remaining) }
        if (-not $script:startupFetch.HasExited) {
            if (-not $Wait -and $script:startupFetchClock.ElapsedMilliseconds -lt 15000) { return $false }
            Stop-SqStartupFetch
            $script:updateNote = 'Update check timed out; using this build.'
        } elseif ($script:startupFetch.ExitCode -ne 0) {
            $script:updateNote = 'Update check failed (offline?); using this build.'
        } else {
            $count = & git -C $here rev-list --count 'HEAD..FETCH_HEAD' 2>$null
            if ($LASTEXITCODE -ne 0) { throw 'Could not compare the fetched revision.' }
            if ([int]$count -gt 0) {
                if ($AllowMerge) {
                    $out = & git -C $here merge --ff-only --quiet FETCH_HEAD 2>&1 | ForEach-Object { "$_" }
                    if ($LASTEXITCODE -eq 0) {
                        $script:runUpdated = $true
                        $script:updateNote = 'Updated to the latest build.'
                    } else {
                        $script:updateNote = "Update not applied ($(($out | Select-Object -Last 1))); using this build."
                    }
                } else {
                    $script:updateNote = 'Update available: click Update + reload.'
                }
            } else { $script:updateNote = 'Up to date.' }
        }
    } catch { $script:updateNote = "Update check failed: $($_.Exception.Message)" }
    finally { $ErrorActionPreference = $oldEap }
    Stop-SqStartupFetch
    return $true
}
if (-not $Updated -and (Get-Command git -ErrorAction SilentlyContinue)) {
    $oldEap = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
    try {
        $branch = (& git -C $here rev-parse --abbrev-ref HEAD 2>$null)
        if ($branch -and $branch -ne 'HEAD') {
            $script:startupFetchClock = [Diagnostics.Stopwatch]::StartNew()
            $script:startupFetch = Start-Process -FilePath 'git' -ArgumentList '-C', "`"$here`"", 'fetch', '--quiet', 'origin', (Get-SqVersionBranch $here) -WindowStyle Hidden -PassThru
            # Windows PowerShell requires taking the process handle before exit to retain ExitCode.
            $null = $script:startupFetch.Handle
            $script:updateNote = 'Checking for updates...'
            if ($Play) { [void](Complete-SqStartupFetch -Wait -AllowMerge) }
        }
    } catch { Stop-SqStartupFetch; $script:updateNote = "Update check failed: $($_.Exception.Message)" }
    finally { $ErrorActionPreference = $oldEap }
} elseif ($Updated) { $script:updateNote = 'Updated to the latest build.' }
if ($script:runUpdated) {
    & $PSCommandPath -Updated -Play
    exit 0
}
# The PC check and hardware profiles (2026-12-23): Check my PC, the Play tab's profile, and Setup-Squeegeeta.ps1 for a new PC.
. (Join-Path $PSScriptRoot 'SetupCheck.ps1')
. (Join-Path $PSScriptRoot 'SaveCopy.ps1')
# One folder (2026-12-23, user: one antivirus exception): settings, logs, saves, shader cache and the runtime in
# squeegeeta-data beside this repository (SetupCheck.ps1 Get-SqDataRoot), moved there once from %LOCALAPPDATA%\squeegeeta
# and %LOCALAPPDATA%\squeegeeta-test\larp. A move that cannot be done now (no room, a file in use) leaves that folder
# where it was, used from there this time, and is tried again at the next opening.
$dataRoot = Get-SqDataRoot $here
$moves = @(Get-SqLegacyMoves $here)
$movesLeft = @()
if ($moves) {
    Add-Type -AssemblyName System.Windows.Forms
    $moving = New-Object System.Windows.Forms.Form
    $moving.Text = 'Squeegeeta'; $moving.StartPosition = 'CenterScreen'; $moving.FormBorderStyle = 'FixedDialog'
    $moving.ClientSize = New-Object System.Drawing.Size(680, 110); $moving.ControlBox = $false
    $movingText = New-Object System.Windows.Forms.Label
    $movingText.Dock = 'Fill'; $movingText.Padding = New-Object System.Windows.Forms.Padding(12)
    $movingText.Text = "Moving Squeegeeta's saves, settings and shader cache into one folder:`n$dataRoot`n(once; a few minutes across drives)"
    $moving.Controls.Add($movingText); $moving.Show(); [System.Windows.Forms.Application]::DoEvents()
    $movesLeft = @(Move-SqLegacyData $here { param($t) $movingText.Text = $t; [System.Windows.Forms.Application]::DoEvents() })
    $moving.Close()
}
$home_ = Join-Path $dataRoot 'launcher'
$larpRoot = Join-Path $dataRoot 'larp'
foreach ($m in $movesLeft) {
    if ($m.To -eq $home_) { $home_ = $m.From } elseif ($m.To -eq $larpRoot) { $larpRoot = $m.From }
}
$settingsFile = Join-Path $home_ 'settings.json'
# Story mode's folder, where the mods, the modded vehicles and this PC's name are. The Trainer (its own $home_) uses the same ones.
$modsHome = $home_
# (12-23) Desktop shortcuts made before today start a Trainer copy in %LOCALAPPDATA% (which no longer fits this
# launcher) with the hidden-window and bypass flags antivirus watches for: made again for the repository's trainer\.
$trainerTools = Join-Path $here 'trainer'
$trainerLink = Join-Path ([Environment]::GetFolderPath('Desktop')) 'SqueeGTA VI Trainer.lnk'
if ((Test-Path -LiteralPath $trainerLink) -and (Test-Path -LiteralPath (Join-Path $trainerTools 'Shortcuts.ps1'))) {
    try {
        $oldArgs = (New-Object -ComObject WScript.Shell).CreateShortcut($trainerLink).Arguments
        # (Also when scripts are not allowed for this user: shortcuts made by the 12-23 build read this process's own
        # Bypass as the PC's and left the flag off; allowed now, or made again with the flag where a policy forbids it.)
        $policyOk = Set-SqScriptPolicy
        if ($oldArgs -match 'SqueegeetaTrainer\\launcher|WindowStyle Hidden' -or (-not $policyOk -and $oldArgs -notmatch 'ExecutionPolicy')) {
            . (Join-Path $trainerTools 'Shortcuts.ps1')
            New-SqueegeetaShortcuts $here $trainerTools ([Environment]::GetFolderPath('Desktop'))
        }
    } catch { Write-Warning "Shortcuts not updated: $($_.Exception.Message)" }
}
$larpExe = Join-Path $here 'target\release\squeegta.exe'
# Profile-guided optimisation ("Optimize for my PC"): a training build that counts what runs, played once, then
# builds that use the counts. Each in its own target folder, so the plain build stays as it is.
$pgoDir = Join-Path $home_ 'pgo'
$pgoData = Join-Path $pgoDir 'larp.profdata'
$pgoTrainExe = Join-Path $here 'target\pgo-gen\release\squeegta.exe'
$pgoUseExe = Join-Path $here 'target\pgo-use\release\squeegta.exe'

# llvm-profdata of the Rust toolchain (rustup's llvm-tools), installed once when missing.
function Get-ProfData([scriptblock]$Say) {
    # In the repository: its rust-toolchain.toml picks the toolchain the build uses, whose LLVM must read the counts.
    Push-Location $here
    try { $sysroot = (& rustc --print sysroot 2>$null | Select-Object -First 1) } finally { Pop-Location }
    $tool = Join-Path $sysroot 'lib\rustlib\x86_64-pc-windows-msvc\bin\llvm-profdata.exe'
    if (-not (Test-Path -LiteralPath $tool) -and (Get-Command rustup -ErrorAction SilentlyContinue)) {
        & $Say 'Installing the Rust toolchain''s LLVM tools (once)...'
        $oldEap = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
        Push-Location $here
        try { & rustup component add llvm-tools 2>&1 | Out-Host } finally { $ErrorActionPreference = $oldEap; Pop-Location }
    }
    if (Test-Path -LiteralPath $tool) { return $tool }
    return $null
}

# After a training run: its counts merged into larp.profdata; the next builds use it.
function Complete-PgoTraining([scriptblock]$Say) {
    $raw = @(Get-ChildItem -LiteralPath $pgoDir -Filter '*.profraw' -File -ErrorAction SilentlyContinue)
    if (-not $raw) { & $Say 'Optimize for my PC: the training run wrote no counts (play at least a minute); try again.'; return $false }
    $tool = Get-ProfData $Say
    if (-not $tool) { & $Say 'Optimize for my PC: llvm-profdata is not available (rustup component add llvm-tools).'; return $false }
    $oldEap = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
    try { $out = & $tool merge -o $pgoData @($raw | ForEach-Object { $_.FullName }) 2>&1 | ForEach-Object { "$_" }; $code = $LASTEXITCODE }
    finally { $ErrorActionPreference = $oldEap }
    if ($code -ne 0) { & $Say "Optimize for my PC: the counts could not be merged: $(($out | Select-Object -Last 2) -join ' ')"; return $false }
    Set-Content -LiteralPath (Join-Path $pgoDir 'merged-by.txt') -Value $tool
    & $Say 'Optimize for my PC: done. The next Play builds the optimized squeegta.exe (several minutes, once per update).'
    return $true
}
# GIMZZY's larp V4 (GPL-3.0-or-later, built on CNF larp with DILIH's and Darner's work; ~40 tuned switches on by
# default, among them LARP_JOIN_WAKE and LARP_RECORD_SIDE): its author's package as XSEmu mirrors it, with the hashes
# XSEmu's runner catalog gives (runners/catalog.json, larp-gimzzy 4.0.0).
$gimzzyRoot = Join-Path $home_ 'gimzzy'
$gimzzyUrl = 'https://pub-da8e4edb40894fb6b3e26e9cdffb1688.r2.dev/gimzzy/4.0.0/GimzzyLarpV4.0.0-xsemu.zip'
$gimzzySha = 'B2A7AF31B7DB454D6EF60A36F5BD4942D52F3CF6C390DD503CDB6AB803DB23E7'
$gimzzyExeSha = 'F504E29C1908CF28B1495B0BB5BC071B02E81851592927A851A9BC174BE2CF35'
$gimzzyExe = Join-Path $gimzzyRoot 'Gimzzy-Larp1\bin\larp.exe'
# VODKA (skuza-oss/vodka, GPL-3.0-or-later), its published Windows build, checked against its SHA256SUMS.txt (12-15):
# a whole other larp (its own shader translator and draw path) to set beside ours on this PC.
$vodkaVersion = 'v0.7.5'
$vodkaRoot = Join-Path $home_ "vodka\$vodkaVersion"
$vodkaUrl = "https://github.com/skuza-oss/vodka/releases/download/$vodkaVersion/vodka-win64.zip"
$vodkaSha = '7470B853D01D175240AA90221274B3F174489D6C28A905CFE10DA053B3536607'
$vodkaExe = Join-Path $vodkaRoot 'vodka.exe'
# larp's release that the runtime folder comes from (the same as Test-Fork's pin).
$larpTag = 'v1.2.2'
New-Item -ItemType Directory -Force $home_, (Join-Path $home_ 'logs') | Out-Null

# (Once per process: the launcher's Update + reload runs the updated script in this same process, 12-11.)
if (-not ('SqItem' -as [type])) {
Add-Type -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;

public static class SqAudio
{
    [ComImport, Guid("A95664D2-9614-4F35-A746-DE8DB63617E6"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IMMDeviceEnumerator
    {
        [PreserveSig] int EnumAudioEndpoints(int dataFlow, uint stateMask, out IMMDeviceCollection devices);
        [PreserveSig] int GetDefaultAudioEndpoint(int dataFlow, int role, out IMMDevice device);
    }

    [ComImport, Guid("0BD7A1BE-7A1A-44DB-8397-CC5392387B5E"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IMMDeviceCollection
    {
        [PreserveSig] int GetCount(out uint count);
        [PreserveSig] int Item(uint index, out IMMDevice device);
    }

    [ComImport, Guid("D666063F-1587-4E43-81F1-B948E807363F"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IMMDevice
    {
        [PreserveSig] int Activate(ref Guid iid, uint context, IntPtr parameters, [MarshalAs(UnmanagedType.IUnknown)] out object iface);
        [PreserveSig] int OpenPropertyStore(uint access, out IPropertyStore store);
        [PreserveSig] int GetId([MarshalAs(UnmanagedType.LPWStr)] out string id);
        [PreserveSig] int GetState(out uint state);
    }

    [ComImport, Guid("886d8eeb-8cf2-4446-8d02-cdba1dbdcf99"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IPropertyStore
    {
        [PreserveSig] int GetCount(out uint count);
        [PreserveSig] int GetAt(uint index, out PropertyKey key);
        [PreserveSig] int GetValue(ref PropertyKey key, out PropVariant value);
    }

    [StructLayout(LayoutKind.Sequential)]
    struct PropertyKey { public Guid fmtid; public uint pid; }

    [StructLayout(LayoutKind.Explicit, Size = 24)]
    struct PropVariant
    {
        [FieldOffset(0)] public ushort vt;
        [FieldOffset(8)] public IntPtr pointer;
    }

    [DllImport("ole32.dll")] static extern int PropVariantClear(ref PropVariant value);

    [ComImport, Guid("BCDE0395-E52F-467C-8E3D-C4579291692E")]
    class MMDeviceEnumerator { }

    /// Active playback devices: id, then name.
    public static List<string[]> RenderDevices()
    {
        var list = new List<string[]>();
        var enumerator = (IMMDeviceEnumerator)new MMDeviceEnumerator();
        IMMDeviceCollection devices;
        // eRender, DEVICE_STATE_ACTIVE
        if (enumerator.EnumAudioEndpoints(0, 1, out devices) != 0) return list;
        uint count;
        devices.GetCount(out count);
        var friendlyName = new PropertyKey { fmtid = new Guid("a45c254e-df1c-4efd-8020-67d146a850e0"), pid = 14 };
        for (uint i = 0; i < count; i++)
        {
            IMMDevice device;
            if (devices.Item(i, out device) != 0) continue;
            string id;
            device.GetId(out id);
            string name = id;
            IPropertyStore store;
            if (device.OpenPropertyStore(0, out store) == 0)
            {
                PropVariant value;
                if (store.GetValue(ref friendlyName, out value) == 0)
                {
                    if (value.vt == 31 && value.pointer != IntPtr.Zero) name = Marshal.PtrToStringUni(value.pointer);
                    PropVariantClear(ref value);
                }
            }
            list.Add(new[] { id, name });
        }
        return list;
    }

    // Windows' per-application default endpoints (the Volume mixer's "Output device"), through the internal
    // Windows.Media.Internal.AudioPolicyConfig factory, as EarTrumpet uses it.
    [DllImport("combase.dll")] static extern int WindowsCreateString([MarshalAs(UnmanagedType.LPWStr)] string text, int length, out IntPtr hstring);
    [DllImport("combase.dll")] static extern int WindowsDeleteString(IntPtr hstring);
    [DllImport("combase.dll")] static extern int RoGetActivationFactory(IntPtr classId, ref Guid iid, out IntPtr factory);

    [UnmanagedFunctionPointer(CallingConvention.StdCall)]
    delegate int SetPersisted(IntPtr self, uint processId, int flow, int role, IntPtr deviceId);
    [UnmanagedFunctionPointer(CallingConvention.StdCall)]
    delegate int ClearAll(IntPtr self);

    static IntPtr Factory()
    {
        // The interface's identity changed with Windows build 21390.
        var iid = Environment.OSVersion.Version.Build >= 21390
            ? new Guid("ab3d4648-e242-459f-b02f-541c70306324")
            : new Guid("2a59116d-6c4f-45e0-a74f-707e3fef9258");
        IntPtr classId;
        const string name = "Windows.Media.Internal.AudioPolicyConfig";
        Marshal.ThrowExceptionForHR(WindowsCreateString(name, name.Length, out classId));
        try
        {
            IntPtr factory;
            Marshal.ThrowExceptionForHR(RoGetActivationFactory(classId, ref iid, out factory));
            return factory;
        }
        finally { WindowsDeleteString(classId); }
    }

    static T Method<T>(IntPtr factory, int slot)
    {
        IntPtr table = Marshal.ReadIntPtr(factory);
        return (T)(object)Marshal.GetDelegateForFunctionPointer(Marshal.ReadIntPtr(table, slot * IntPtr.Size), typeof(T));
    }

    // IInspectable's six slots, then: the volume-context and ringer events (4), volume group gain and mute,
    // the current context, the ringer state (9), the chat application ones (6), then
    // SetPersistedDefaultAudioEndpoint at 25.
    const int SetPersistedSlot = 25;

    /// Sends process `pid`'s playback (console and multimedia roles) to the device with MMDevice id `deviceId`;
    /// an empty id gives the process back to Windows' default. Returns the HRESULT of the last call.
    public static int SetProcessOutput(uint pid, string deviceId)
    {
        IntPtr factory = Factory();
        try
        {
            var set = Method<SetPersisted>(factory, SetPersistedSlot);
            IntPtr hstring = IntPtr.Zero;
            if (!string.IsNullOrEmpty(deviceId))
            {
                // The device interface path of a playback endpoint.
                string path = @"\\?\SWD#MMDEVAPI#" + deviceId + "#{e6327cad-dcec-4949-ae8a-991e976a79d2}";
                Marshal.ThrowExceptionForHR(WindowsCreateString(path, path.Length, out hstring));
            }
            try
            {
                int hr = 0;
                // eRender; eConsole, eMultimedia
                for (int role = 0; role <= 1; role++) { hr = set(factory, pid, 0, role, hstring); if (hr != 0) break; }
                return hr;
            }
            finally { if (hstring != IntPtr.Zero) WindowsDeleteString(hstring); }
        }
        finally { Marshal.Release(factory); }
    }
}

public class SqItem
{
    public string Text;
    public string Value;
    public SqItem(string text, string value) { Text = text; Value = value; }
    public override string ToString() { return Text; }
}

public static class SqWindow
{
    delegate bool EnumProc(IntPtr hwnd, IntPtr lParam);
    [DllImport("user32.dll")] static extern bool EnumWindows(EnumProc proc, IntPtr lParam);
    [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr hwnd, out uint pid);
    [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr hwnd);
    [DllImport("user32.dll")] static extern IntPtr GetWindow(IntPtr hwnd, uint cmd);
    [DllImport("user32.dll")] static extern bool ShowWindow(IntPtr hwnd, int cmd);

    /// The visible top-level windows of process `pid` with no owner; returns how many it maximized.
    public static int Maximize(uint pid)
    {
        int done = 0;
        EnumWindows((hwnd, l) =>
        {
            uint owner;
            GetWindowThreadProcessId(hwnd, out owner);
            // GW_OWNER: 4; SW_MAXIMIZE: 3
            if (owner == pid && IsWindowVisible(hwnd) && GetWindow(hwnd, 4) == IntPtr.Zero) { ShowWindow(hwnd, 3); done++; }
            return true;
        }, IntPtr.Zero);
        return done;
    }
}
'@
}

# ---- Settings ----------------------------------------------------------------------------------------------------

$defaults = [ordered]@{
    Console = 'series-s'          # series-s | series-x
    Upscaler = 'dlss'             # dlss | fsr | off
    # (12-24, user: 30 fps on average.) The processor work got much cheaper since the 12-15 pick of ultra quality, and the
    # card is the limit now: 92-95 % busy at every load from 2k draws up, 35.5 ms at 7k draws. Quality (67 % a side) draws
    # a quarter fewer pixels.
    Quality4 = 'quality'          # quality | ultraquality | balanced | performance | ultra | dlaa
    DlssModel = 'auto'            # auto | M | L | K | 0 (12-24: auto is K on RTX 20/30, whose cards lack the FP8 maths M is made for)
    Display = 'borderless'        # windowed | maximized | borderless
    Resolution = ''               # '' (the title's) | match (this PC's screen) | a Value of $SqSizes (SetupCheck.ps1)
    # The title's own cap is 30 (2026-12-08 log: 117 of 330 frame lines sat at 30 fps, none above): 60 by default,
    # as larp's own launch.ps1 and GIMZZY's do.
    FrameRate3 = '60'             # 30 | 40 | 60 | '' (the title's, 30) (12-24: 60, as the measured sessions are played)
    Controls = 'auto'             # auto | mnk | pad
    AudioDeviceId = ''            # '' = Windows' default device
    AudioDeviceName = ''
    Volume = '100'                # the game's volume, percent (as its Volume mixer slider)
    FrameGen2 = 'off'              # off | dlss-2x (RTX 40, 50) | dlss-3x | dlss-4x (RTX 50) | fsr-2x | fsr-3x | mvfg-2x
    Overlay = 'mini'              # off | mini | medium (larp's FPS panel; F9 toggles it in game)
    Reflex = 'on'                 # on | boost | off
    Preuse = 'hold'               # hold | background | off: bind every made pipeline once so the driver compiles it early
    UserEvents = '1'              # 1 | 0: the game's wake-up events kept in user mode (fewer system calls)
    GameDetail2 = 'smart'  # smart | '' (the game's own) | lighter | lightest: the game's detail settings that drive CPU work
                           # (12-15: smart = water and wave simulation low, particle shadows off; the look kept)
    SignalSpin2 = '0'             # 0 | 10 | 20 | 50: microseconds a game thread watches for its signal before it sleeps
    QuickPolls = '1'              # 1 | 0: the game's polls of its objects answered without a system call where safe
    DriverCompile = 'low'         # low | normal: priority of the driver's shader compiler threads in the game
    DistanceFloor = 'off'
    RetainIndex = '1'
    CopyMemo = '1'
    WatchScan = '1'
    SlotBits = '1'
    JitterCeil = '1'
    ProfileKey = '0'
    JoinWake = '1'                # 0 | 1 | all | report: wake sleeping job workers when main waits on a task graph (GIMZZY's LARP_JOIN_WAKE)
    # (12-25, user: mods for story mode, with switches.) scripts/StoryMods.ps1; off is the launcher as without them.
    VisfSolo = '0'             # local VISF release, isolated from VISE and other story mods
    RealCars = '0'                # 1: the modded cars in CarPicks (Cars tab)
    CarPicks = ''                 # the Cars tab: id=own.key, by commas; not there is the game's own
    RealLogos = '0'               # 1: robin00795's real makers' badges on the vehicles left on default (Cars tab)
    Wheelies = '0'                # 1: ywsav's Twelve O'Clock, on VISE
    StuntzMode = '1'              # 1: our poses on top of Twelve O'Clock (scripts/mods/stuntzmode); counts only with Wheelies on, as it always came with it
    Vignette = 'default'          # default | off: the game's dark edges (Mods tab)
    ColorTint = 'default'         # default | off: the game's yellow-green tint (Mods tab)
    SpotifyApp = '0'              # Local Spotify phone mod; mutually exclusive with Custom Radio
    CustomRadio = '0'             # 1: kunaiss's Custom Radio: YouTube and SoundCloud links, own songs, Spotify, on VISE
    Dashboard = '0'               # 1: Valenza.dev's car dashboard on screen, on VISE
    Emotes = '0'                  # 1: VI Emotes' emote wheel, on VISE
    Homestead = '0'               # 1: seven's Homestead, homes to buy and furnish
    ExtendedShops = '0'           # 1: iMex6K's ExtendedShops: the people's styles and clothes in the shops, on VISE
    BetterGps = '0'               # 1: Alexr03's x3GPS: shorter routes, arrows on the road, minimap zoom
    RealFlorida = '0'             # 1: ZBGC's Real Florida Overhaul Lite: real names, signs, stores and clothes, on VISE
    KneeDown = '0'                # 1: mrbobmac's Knee Down: a rider's view on motorcycles in first person, on VISE
    TrueKeys = '0'                # 1: FiveNine's truekeys in place of the engine's own keyboard and mouse (Controls tab)
    RayRecon = 'off'              # off | on | raw | max: NVIDIA Ray Reconstruction (LARP_RR), raw also without the game's own reflection blur (LARP_RR_GAME_BLUR=0), max with the engine's raw reflection rays (LARP_RR_RAW_TITLE=beer)
    FullReflections = '1'         # 1: reflections traced at full size below Ultra global illumination too (LARP_FULL_REFLECTIONS)
    TextureDetail = '1'           # 1: textures at the sharpness the game asks for under an upscaler (Darner; LARP_UPSCALER_MIP_BIAS)
    SlantedTextures = '0'         # 1: 16 samples for every surface seen at a slant (Darner; LARP_ANISO=16)
    SunLeaves = '0'               # 1: ray-traced sun shadows go through the gaps between leaves (Darner; LARP_SUN_LEAVES)
    NightLeaves = '0'             # 1: steadier light on leaves at night (Darner; LARP_NIGHT_LEAVES)
    SteadyLight = '1'             # 1: no grain in indirect light where things move and at speed (LARP_STEADY_LIGHT)
    WholeFades = '1'              # 1: objects fading in or out at a distance are drawn whole, not in the game's dot pattern (LARP_WHOLE_FADES)
    RecordSide = 'priority'              # 0 | priority | report: frame recording threads at the job pools' priority (GIMZZY's LARP_RECORD_SIDE)
    # The A/B being run: its default is the test due next, under a key renamed per test so a saved choice of an
    # earlier one does not hold it off (the user does not pick it).
    # 2026-12-09 (later): the larp PR #424 A/B is due and is the default (asked for by the user).
    PR424 = '1'                   # 1 | 0: larp PR #424's six CPU cuts (A/B 12-09: preparing 8.2 -> 4.4 ms a frame)
    Crowd = '0.85'                # 0.5 .. 1 (12-16: 85 %, title threads 10.5 cores against 11.0 at 100 %): crowd density (VODKA's population hooks; the governor scales it further when slow)
    Traffic = '0.85'              # 0.5 .. 1: traffic density
    Governor5 = '30'              # 30 | 25 | off: the detail governor (object detail distance drawn in while frames run slow,
                                  # 12-11; 12-24: 30 again, the user's goal; a saved 25 was from before the card had room)
    SleepShort2 = '0'             # 0 | 1 | ab: the game's Sleep(2) polls as Sleep(1) (12-11 A/B: 40.2 vs 39.7 ms at 5k, no gain)
    StreamBudget2 = '6500'        # MB | '': the game's texture streaming pool (Series S's own is ~4 GB: blur at speed, 12-11;
                                  # 12-15: 6.5 GB, the card at ~9 of its 12 GB in play with 5 GB)
    ShaderPack = 'ours'           # ours | larp: the replacement shaders built with our engine, or larp 1.2.2's package's
    CardTimes2 = '0'              # 0 | 1: the card's per-pass timestamps (LARP_CARD_TIMES; ~0.8 ms of the card a frame, ~0.7 % of the title's threads)
    FrameSave1 = '0'              # 0 | 1: the engine built with diagnostics; F11 saves one frame with every picture it is made of (LARP_CAPTURE)
    RtFastTrace2 = '1'            # 0 | 1 | all: ray-tracing structures built preferring fast tracing (12-09: ~2 % faster)
    RecordThreads2 = '8'          # 8 | 6 | 5 | alternate: the game's draw-recording threads (12-12: 8 and 6 the same, 42.1 ms at 5k)
    RecordThreadsLast = ''        # the count the last 'alternate' session ran
    ThinRecording2 = '0'          # 0 | 1: Darner's thin recording (12-11 run: textures flickered, input laggier, 57.9 ms at 7k draws; off)
    FedDirect3 = 'heap'           # heap | 1 | 0: the game's graphics heap (and with 1 buffer objects) in card memory the CPU writes (12-10: objects too was slower)
    CopyOnGraphics3 = '1'         # 1 | 0: the copies ahead of a submission on the graphics queue (12-10: ~70 copies a frame are left; their queue's hand-over cost ~5 ms)
    PictureWritten = ''           # the picture values the launcher last wrote into settings.ini (JSON)
    LampShadows1 = ''             # '' until lamp and headlight shadows were put from the game's low to high, once
    SettingsReset1 = ''           # '' until the one-time reset of the game's settings to their defaults has run
    AbTest13 = '0'            # 0 (12-17: title cap measured, no gain) | titlecap | detail3 | rtshadows | pr424 | recordcores | recordlevel | join | record | sendprep | record+sendprep: in-run A/B
    Agility3 = '1'                 # 1 | 0: larp's D3D12 runtime (Agility SDK, byte-offset views) or Windows' own
    Engine2 = 'squeegeeta'        # squeegeeta | vodka | gimzzy (12-15: back to ours after the VODKA comparison; user: "road
                                  # textures slow, hitched a lot, input lag horrible")
    VodkaNvProfile1 = ''          # '1' once the NVIDIA shader heap was set for vodka.exe too (12-15: it was larp.exe's only)
    PhaseScheduler3 = '0'         # 1 | 0: VODKA's render-phase scheduler (12-15 run 132434: 2-4 ms faster a frame by draws
                                  # but hitchier; 12-16: on again to try with VODKA's split fixes, c2d283e6)
    SplitSubmit = '0'             # 0 | 1: upstream's split of large frame submissions (12-13: a little more input lag felt)
    Pgo3 = ''                     # off | train | on: profile-guided optimisation ("Optimize for my PC"); '' = on when
                                  # a training run's counts are kept (12-12: the first try's merge used another toolchain)
    Profile = 'False'             # record where the CPU time goes (LARP_PROFILE) for the assistant
    NvProfile1 = '0'              # 1: NVIDIA's shader heap profile for larp.exe (the engine's name until 12-24) was set on this PC
    NvProfile2 = ''               # 1: the same for squeegta.exe; skipped: asked at Play and not set (Check my PC sets it)
    ZipLogs = '0'                 # 1: ask for a note and zip the logs when the game ends; 0: keep the log only (Logs tab)
    Profile101 = 'off'
    City102 = 'off'                 # 1..4 city comparisons, off returns to manual settings
    Parallel102 = '1'
    Stage102 = '1'
    Feed102 = '1'
    Carry103 = '1'
    Delta103 = '1'
    Layout104 = '1'
    Read104 = '1'
    Srv104 = '1'
    Bind104 = '1'
    Hash104 = '1'
    Trial104 = '0'
    Local106 = '1'
    Setup111 = '1'
    Async111 = '1'
    Steal111 = '1'
    Stream111 = '1'
    Fold111 = '1'
    Shape111 = '1'
    Once111 = '1'
    Direct111 = '1'
    Tail111 = '1'
    Setup110 = '1'
    Retire110 = '1'
    Mips110 = '1'
    Root110 = '1'
    Bytes110 = '1'
    Lock110 = '1'
    Setup109 = '1'
    Index109 = '1'
    Set109 = '1'
    Upload109 = '1'
    Barrier109 = '1'
    Range109 = '1'
    Probe109 = '1'
    Handoff109 = '0'
    Mesh109 = '0'
    Setup108 = '1'
    Reset108 = '1'
    Record108 = '1'
    Finish107 = '1'
    Place107 = '1'
    Setup107 = '1'
    Pace106 = 'off'
    Texture105 = '1'
    Mip105 = '1'
    Upload105 = '1'
    Clock105 = '1'
    # (12-24: the tests and recordings above and here start off, and the speed tweaks on, as on the PC they were
    # settled on: a new PC began with a city comparison, a pacing test and a recording armed.)
    GpuPick = ''                  # the hardware profile's card and processor (SetupCheck.ps1 $SqGpus, $SqCpus), '' = own settings
    CpuPick = ''
    ReflectionsHigh1 = ''         # '' until the game's reflection quality was put from low to high, once
    Capture102 = 'off'         # series | rolling | low | full | off
    Entry101 = '1'                # Batch 101 first comparison: one record read
    Ordered101 = '0'
    MergeWatch = '0'
    ReuseSlots = '0'
    TestWanted = '0'              # 1: Play asks for a test run (Beta; set by pc-changes.json, 0 again once one is done)
    PcChanges = ''                # the ids of scripts/pc-changes.json already applied on this PC
}
# ---- More than one PC uses this launcher (12-30, user: updates for one must not change the other's settings). pc.json
# beside settings.json names this PC (the friend's package writes it); without one it is 'main', the PC this was made on.
# $defaults are for a PC that has no such setting yet. A changed wish for one PC goes into scripts/pc-changes.json with
# that PC's name, never into $defaults or under a new key: scripts/tests/Test-PcSettings.ps1 holds that.
$pcName = 'main'; $pcFirst = $null; $pcFile = Join-Path $modsHome 'pc.json'
if (Test-Path -LiteralPath $pcFile) {
    try { $pc_ = Get-Content -LiteralPath $pcFile -Raw | ConvertFrom-Json; if ($pc_.name) { $pcName = [string]$pc_.name }; $pcFirst = $pc_.first } catch { $pcName = 'other' }
}
function Set-PcSettings($s, $saved) {
    if ($pcName -ne 'main') {
        # Settings this PC has not saved yet: its own first ones and those of its card and processor, not the main PC's.
        $own = @{}
        foreach ($k in 'GpuPick', 'CpuPick') { if ($null -eq $saved -and $pcFirst -and $pcFirst.$k) { $s[$k] = [string]$pcFirst.$k } }
        if ($s.GpuPick -and $s.GpuPick -ne 'other') { $v = Get-SqGpuValues $s.GpuPick (Get-SqScreenHeight) -ScreenWidth (Get-SqScreenWidth); foreach ($k in $v.Keys) { $own[$k] = [string]$v[$k] } }
        if ($s.CpuPick -and $s.CpuPick -ne 'other') { $v = Get-SqCpuValues $s.CpuPick; foreach ($k in $v.Keys) { $own[$k] = [string]$v[$k] } }
        if ($pcFirst) { foreach ($p in $pcFirst.PSObject.Properties) { $own[$p.Name] = [string]$p.Value } }
        foreach ($k in $own.Keys) { if ($s.Contains($k) -and ($null -eq $saved -or $null -eq $saved.PSObject.Properties[$k])) { $s[$k] = $own[$k] } }
    }
    $done = @($s.PcChanges -split ',' | Where-Object { $_ })
    try {
        $list = Get-Content -LiteralPath (Join-Path $here 'scripts\pc-changes.json') -Raw -ErrorAction Stop | ConvertFrom-Json
        foreach ($c in $list.changes) {
            if ($c.id -in $done -or $c.pc -notin $pcName, 'all') { continue }
            foreach ($p in $c.set.PSObject.Properties) { if ($s.Contains($p.Name)) { $s[$p.Name] = [string]$p.Value } }
            $done += $c.id
        }
        $s.PcChanges = $done -join ','
    } catch { Write-Warning "pc-changes.json could not be read: $($_.Exception.Message)" }
}

# The same list for the game's own settings (`game`: section, key, value in larp's settings.ini): once each, at Play, on
# the PC it is for. A value chosen in F10 or on the Picture tab afterwards stays.
function Set-PcGameSettings($s, [string]$File) {
    try { $list = Get-Content -LiteralPath (Join-Path $here 'scripts\pc-changes.json') -Raw -ErrorAction Stop | ConvertFrom-Json } catch { return }
    foreach ($c in $list.changes) {
        $id = "$($c.id).game"
        if ($null -eq $c.game -or $c.pc -notin $pcName, 'all' -or $id -in ($s.PcChanges -split ',') -or -not (Test-Path -LiteralPath $File)) { continue }
        foreach ($part in $c.game.PSObject.Properties) {
            $to = @{}; foreach ($p in $part.Value.PSObject.Properties) { $to[$p.Name] = [string]$p.Value }
            Set-KeyLines $File $part.Name $to
        }
        $s.PcChanges = @(@($s.PcChanges -split ',' | Where-Object { $_ }) + $id) -join ','
        Save-Settings $s
    }
}

function Read-Settings {
    $s = [ordered]@{}; $saved = $null
    foreach ($k in $defaults.Keys) { $s[$k] = $defaults[$k] }
    if (Test-Path -LiteralPath $settingsFile) {
        try {
            $saved = Get-Content -LiteralPath $settingsFile -Raw | ConvertFrom-Json
            foreach ($p in $saved.PSObject.Properties) { if ($s.Contains($p.Name)) { $s[$p.Name] = [string]$p.Value } }
            # (12-24: choices kept under an older name. Only the old recommendations move to the new ones.)
            $old = { param($k) if ($saved.PSObject.Properties[$k]) { [string]$saved.$k } else { '' } }
            if ($null -eq $saved.PSObject.Properties['Quality4'] -and (& $old 'Quality3') -notin '', 'ultraquality') { $s.Quality4 = & $old 'Quality3' }
            if ($null -eq $saved.PSObject.Properties['Governor5'] -and (& $old 'Governor4') -eq 'off') { $s.Governor5 = 'off' }
            if ($null -eq $saved.PSObject.Properties['DlssModel'] -and (& $old 'ModelOverride') -in 'K', 'L', '0') { $s.DlssModel = & $old 'ModelOverride' }
            # Arm one rolling drive after the completed Batch 102 series only.
            if ($null -eq $saved.PSObject.Properties['Carry103'] -and $s.City102 -eq 'off' -and
                $s.Capture102 -eq 'series' -and $s.Engine2 -eq 'squeegeeta' -and $s.Pgo3 -ne 'train') {
                $s.Capture102 = 'rolling'
            }
            # Arm once for the first Batch 104 run, without restarting the four-drive comparison.
            if ($null -eq $saved.PSObject.Properties['Layout104'] -and $s.City102 -eq 'off' -and
                $s.Capture102 -in 'off','series' -and $s.Engine2 -eq 'squeegeeta' -and $s.Pgo3 -ne 'train') {
                $s.Capture102 = 'rolling'
            }
            # One drive after updating a completed Batch 104 installation.
            if ($null -eq $saved.PSObject.Properties['Texture105'] -and $s.City102 -eq 'off' -and
                $s.Capture102 -in 'off','series' -and $s.Engine2 -eq 'squeegeeta' -and $s.Pgo3 -ne 'train') {
                $s.Capture102 = 'rolling'
            }
            if ($null -eq $saved.PSObject.Properties['Setup111'] -and $s.Engine2 -eq 'squeegeeta' -and
                $s.Pgo3 -ne 'train' -and $s.City102 -eq 'off') {
                $s.FrameGen2 = 'off'
                $s.Trial104 = '0'
                $s.Pace106 = 'off'
                $s.Capture102 = 'rolling'
            }
            if ($null -eq $saved.PSObject.Properties['Setup110'] -and $s.Engine2 -eq 'squeegeeta' -and
                $s.Pgo3 -ne 'train' -and $s.City102 -eq 'off') {
                $s.FrameGen2 = 'off'
                $s.Trial104 = '0'
                $s.Pace106 = 'off'
                $s.Capture102 = 'rolling'
            }
            if ($null -eq $saved.PSObject.Properties['Setup109'] -and $s.Engine2 -eq 'squeegeeta' -and
                $s.Pgo3 -ne 'train' -and $s.City102 -eq 'off') {
                $s.FrameGen2 = 'off'
                $s.Trial104 = '0'
                $s.Pace106 = 'off'
                $s.Capture102 = 'rolling'
            }
            if ($null -eq $saved.PSObject.Properties['Setup108'] -and $s.City102 -eq 'off' -and
                $s.Engine2 -eq 'squeegeeta' -and $s.Pgo3 -ne 'train') {
                $s.Trial104 = '0'
                $s.Pace106 = 'off'
                if ($s.Capture102 -in 'off','series') { $s.Capture102 = 'rolling' }
            }
            if ($null -eq $saved.PSObject.Properties['Pace106'] -and $s.City102 -eq 'off' -and
                $s.Capture102 -in 'off','series' -and $s.Engine2 -eq 'squeegeeta' -and $s.Pgo3 -ne 'train') {
                $s.Capture102 = 'rolling'
            }
        } catch { Write-Warning "settings.json could not be read; using the defaults: $($_.Exception.Message)" }
    }
    Set-PcSettings $s $saved
    return $s
}

function Save-Settings($s) {
    ([pscustomobject]$s) | ConvertTo-Json | Set-Content -LiteralPath $settingsFile -Encoding UTF8
}

# (January 1: a friend's game was the newest twice while the window was from before the Test run button, which so was not there.)
function Test-SqWindowOld([string]$Repo, [string]$At) {
    if (-not $At) { return $false }
    $old = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
    try { $new = @(& git -C $Repo diff --name-only $At HEAD -- scripts 2>$null); return ($LASTEXITCODE -eq 0 -and $new.Count -gt 0) }
    catch { return $false } finally { $ErrorActionPreference = $old }
}

# ---- Playing ------------------------------------------------------------------------------------------------------

function Get-GameExe {
    $file = Join-Path $here 'game-path.txt'
    foreach ($candidate in @((Get-Content -LiteralPath $file -ErrorAction SilentlyContinue | Select-Object -First 1), 'D:\GTA6\game_scarlett_master.exe')) {
        if ($candidate -and (Test-Path -LiteralPath $candidate)) { return (Resolve-Path -LiteralPath $candidate).Path }
    }
    Add-Type -AssemblyName System.Windows.Forms
    $pick = New-Object System.Windows.Forms.OpenFileDialog
    $pick.Title = 'Find your game_scarlett_master.exe'
    $pick.Filter = 'game_scarlett_master.exe|game_scarlett_master.exe|Programs (*.exe)|*.exe'
    if ($pick.ShowDialog() -ne 'OK') { throw 'No game picked.' }
    Set-Content -LiteralPath $file -Value $pick.FileName
    return $pick.FileName
}

function Get-LarpRuntime {
    $bin = Get-ChildItem -LiteralPath (Join-Path $larpRoot 'runtime') -Recurse -Directory -Filter 'shader-replace' -ErrorAction SilentlyContinue |
        Select-Object -First 1
    if ($bin) { return $bin }
    $api = 'https://api.github.com/repos/gamingwithhomie/larp/releases'
    $releases = @()
    try { $releases += Invoke-RestMethod -UseBasicParsing "$api/tags/$larpTag" } catch { }
    try { $releases += Invoke-RestMethod -UseBasicParsing "$api`?per_page=30" } catch { }
    if (-not $releases) {
        # (2026-12-15: larp's community repository was taken down; a PC that has never had the runtime cannot get it.)
        throw ('larp''s runtime folder is missing and its download source is gone. On a PC that plays Squeegeeta, use ' +
            'Check my PC > Export runtime, copy the ZIP here, then Check my PC > Import runtime.')
    }
    $asset = $null
    foreach ($r in $releases) {
        $asset = $r.assets | Where-Object { $_.name -like '*.zip' -and $_.name -match 'full' -and $_.name -notmatch 'amd|linux|proton|update' } |
            Select-Object -First 1
        if ($asset) { break }
    }
    if (-not $asset) { throw "No full Windows package among larp's releases." }
    New-Item -ItemType Directory -Force $larpRoot | Out-Null
    $zip = Join-Path $larpRoot $asset.name
    Invoke-WebRequest -UseBasicParsing -Uri $asset.browser_download_url -OutFile $zip
    if ($asset.digest -match '^sha256:([0-9a-f]{64})$' -and (Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash -ne $Matches[1].ToUpper()) {
        Remove-Item -LiteralPath $zip
        throw "larp's package does not match GitHub's SHA-256."
    }
    Expand-Archive -LiteralPath $zip -DestinationPath (Join-Path $larpRoot 'runtime') -Force
    return Get-ChildItem -LiteralPath (Join-Path $larpRoot 'runtime') -Recurse -Directory -Filter 'shader-replace' | Select-Object -First 1
}

# The replacement shaders the engine's build compiled (apps/larp/build.rs: target\shader-replace). Until 2026-12-24
# the launcher used larp 1.2.2's packaged ones, so no shader fix since then reached the game. The package's are used
# when picked, or when the built folder does not hold every one of them.
function Get-ShaderPack($s, $bin) {
    $built = Join-Path $here 'target\shader-replace'
    if ($s.ShaderPack -eq 'larp' -or -not (Test-Path -LiteralPath $built)) { return $bin.FullName }
    foreach ($f in Get-ChildItem -LiteralPath $bin.FullName -Filter '*.dxil' -File) {
        if (-not (Test-Path -LiteralPath (Join-Path $built $f.Name))) { return $bin.FullName }
    }
    return $built
}

# The game's own detail settings that drive its CPU work, in larp's settings file ([untested] page of the F10
# menu; larp-game/src/settings.rs): every value lowers detail against the console's. '' leaves the game's own.
$detailKeys = 'object_detail_distance', 'grass_lod', 'small_cull_threshold', 'rt_dynamic_shadows', 'shadow_particle_shadows',
    'shadow_grass_shadows', 'hair_simulation_quality', 'water_simulation_quality', 'particle_quality', 'tree_quality',
    'imposter_quality', 'water_surface_wave_sim_quality', 'fur_display_quality'
$detailPresets = @{
    # (12-15) Only the simulation the eye meets in a few places: water's movement and its surface waves, and the
    # shadows smoke and particles cast. Distance, grass, small objects and moving shadows stay the game's own.
    smart = [ordered]@{
        water_simulation_quality = 'low'; water_surface_wave_sim_quality = 'low'; shadow_particle_shadows = 'off'
    }
    lighter = [ordered]@{
        object_detail_distance = '0.75'; grass_lod = '0.5'; small_cull_threshold = '1'; rt_dynamic_shadows = 'off'
        shadow_particle_shadows = 'off'; shadow_grass_shadows = 'low'; hair_simulation_quality = 'low'
        water_simulation_quality = 'low'; water_surface_wave_sim_quality = 'low'
    }
    lightest = [ordered]@{
        object_detail_distance = '0.5'; grass_lod = '0.25'; small_cull_threshold = '2'; rt_dynamic_shadows = 'off'
        shadow_particle_shadows = 'off'; shadow_grass_shadows = 'low'; hair_simulation_quality = 'low'
        water_simulation_quality = 'low'; water_surface_wave_sim_quality = 'low'; particle_quality = 'low'
        tree_quality = 'low'; imposter_quality = 'low'; fur_display_quality = 'low'
    }
}

# Once (setting SettingsReset1): every value of the game's settings ([picture] and [untested] of larp's settings.ini)
# back to `default`, the comments kept; [layer] and the controls left. The user had changed many in F10 (shadows,
# mirrors, subsurface, volumetrics, water, hair low or medium, desired_fps 40, sharpening 1, nvapi_cvv on) and asked
# for the look of the earlier runs back (2026-12-09).
function Reset-GameSettings([string]$Data) {
    $file = Join-Path $Data '7952987A\settings.ini'
    if (-not (Test-Path -LiteralPath $file)) { return 0 }
    $section = ''; $changed = 0
    $lines = foreach ($l in Get-Content -LiteralPath $file) {
        if ($l -match '^\s*\[([^\]]+)\]') { $section = $Matches[1] }
        if ($section -in 'picture', 'untested' -and $l -match '^(\s*[a-z_0-9]+\s*=\s*)([^;#]*?)(\s*[;#].*)?$' -and $Matches[2].Trim() -ne 'default') {
            $changed++
            "$($Matches[1])default$($Matches[3])"
        } else { $l }
    }
    Set-Content -LiteralPath $file -Value $lines -Encoding UTF8
    return $changed
}

# Once (setting LampShadows1; 12-24, user: headlight shadows with ragged, pixelated edges): the shadow maps of lamps and
# headlights (local_shadow_quality) from the game's low to high, unless the user picked a value.
# (12-24: reflection_quality too, setting ReflectionsHigh1: high in the sessions the settings were measured in.)
function Set-LampShadows([string]$File, $s, [string]$Mark = 'LampShadows1', [string]$Key = 'local_shadow_quality') {
    if ($s[$Mark] -eq '1' -or -not (Test-Path -LiteralPath $File)) { return }
    $lines = @(Get-Content -LiteralPath $File -Encoding UTF8)
    if (-not ($lines -match "^\s*$Key\s*=")) { return }
    $new = @($lines | ForEach-Object { $_ -replace "^(\s*$Key\s*=\s*)default\b", '${1}high' })
    Set-Content -LiteralPath $File -Value $new -Encoding UTF8
    $s[$Mark] = '1'
    Save-Settings $s
}

# The launcher's picture choices into [picture] of larp's settings.ini, each only when it differs from what the
# launcher wrote last time (setting PictureWritten): a change made in F10 since stays until the launcher's own
# choice changes.
# The FPS counter at the start goes into larp's menu file (data\7952987A\menu_style.ini, `perf_overlay`), not the
# environment: a variable locks the in-game menu's row (2026-12-10, user: on or off before the start and in play).
# In play F9 cycles small, detailed, off; F10, HUD, Panels shows it too.
function Set-FpsCounter([string]$Data, [string]$Size) {
    $dir = Join-Path $Data '7952987A'
    New-Item -ItemType Directory -Force $dir | Out-Null
    $file = Join-Path $dir 'menu_style.ini'
    $value = @{ mini = 'mini'; medium = '1'; off = '0' }[$Size]
    if (-not $value) { $value = 'mini' }
    $lines = @()
    if (Test-Path -LiteralPath $file) { $lines = @(Get-Content -LiteralPath $file | Where-Object { $_ -notmatch '^\s*perf_overlay\s*=' }) }
    $lines += "perf_overlay = $value"
    Set-Content -LiteralPath $file -Value $lines -Encoding UTF8
}

function Set-Picture([string]$Data, $Values, $s) {
    $dir = Join-Path $Data '7952987A'
    New-Item -ItemType Directory -Force $dir | Out-Null
    $file = Join-Path $dir 'settings.ini'
    $last = @{}
    if ($s.PictureWritten) { try { ($s.PictureWritten | ConvertFrom-Json).PSObject.Properties | ForEach-Object { $last[$_.Name] = [string]$_.Value } } catch { } }
    # The file's values now: a key at `default` or missing gets the launcher's value even if it was written before
    # (2026-12-09: the one-time reset put upscaler and upscaler_mode back to default after they were written, and
    # every run since rendered at 960x544); a value F10 set is kept until the launcher's own value changes.
    $now = @{}
    if (Test-Path -LiteralPath $file) {
        $sec = ''
        foreach ($l in (Get-Content -LiteralPath $file)) {
            if ($l -match '^\s*\[([^\]]+)\]') { $sec = $Matches[1]; continue }
            if ($sec -eq 'picture' -and $l -match '^\s*([a-z_0-9]+)\s*=\s*([^;#]*?)\s*([;#].*)?$') { $now[$Matches[1]] = $Matches[2] }
        }
    }
    $due = [ordered]@{}
    foreach ($k in $Values.Keys) {
        $want = [string]$Values[$k]
        $has = $now[$k]
        if ($last[$k] -ne $want -or (($null -eq $has -or $has -eq 'default') -and $want -ne 'default')) { $due[$k] = $want }
    }
    if ($due.Count -gt 0) {
        $lines = @()
        if (Test-Path -LiteralPath $file) { $lines = @(Get-Content -LiteralPath $file) }
        $section = ''; $seen = @{}
        $lines = @(foreach ($l in $lines) {
            if ($l -match '^\s*\[([^\]]+)\]') { $section = $Matches[1] }
            if ($section -eq 'picture' -and $l -match '^(\s*)([a-z_0-9]+)(\s*=\s*)[^;#]*?(\s*[;#].*)?$' -and $due.Contains($Matches[2])) {
                $seen[$Matches[2]] = $true
                "$($Matches[1])$($Matches[2])$($Matches[3])$($due[$Matches[2]])$($Matches[4])"
            } else { $l }
        })
        $missing = @($due.Keys | Where-Object { -not $seen[$_] } | ForEach-Object { "$_ = $($due[$_])" })
        if ($missing) {
            $at = [Array]::FindIndex([string[]]$lines, [Predicate[string]] { param($l) $l -match '^\s*\[picture\]' })
            if ($at -ge 0) { $lines = @($lines[0..$at]) + $missing + @($lines | Select-Object -Skip ($at + 1)) }
            else { $lines = $lines + '' + '[picture]' + $missing }
        }
        Set-Content -LiteralPath $file -Value $lines -Encoding UTF8
    }
    $s.PictureWritten = ([pscustomobject]$Values | ConvertTo-Json -Compress)
    Save-Settings $s
}

function Set-GameDetail([string]$Data, [string]$Preset) {
    $dir = Join-Path $Data '7952987A'
    New-Item -ItemType Directory -Force $dir | Out-Null
    $file = Join-Path $dir 'settings.ini'
    $lines = @()
    if (Test-Path -LiteralPath $file) { $lines = @(Get-Content -LiteralPath $file) }
    # Our keys out of every section, with their old names (larp-game RENAMED_KEYS: a file an older larp wrote
    # has `lod_scale = default` further down, which overrode object_detail_distance); the rest kept as it was.
    $names = $detailKeys + 'lod_scale'
    $kept = @($lines | Where-Object { $_ -notmatch ('^\s*(' + ($names -join '|') + ')\s*=') })
    $values = $detailPresets[$Preset]
    if ($values) {
        $at = [Array]::FindIndex([string[]]$kept, [Predicate[string]] { param($l) $l -match '^\s*\[untested\]' })
        $add = @($values.Keys | ForEach-Object { "$_ = $($values[$_]) ; Squeegeeta launcher, game detail: $Preset" })
        if ($at -ge 0) { $kept = @($kept[0..$at]) + $add + @($kept | Select-Object -Skip ($at + 1)) }
        else { $kept = $kept + '' + '[untested]' + $add }
    }
    Set-Content -LiteralPath $file -Value $kept -Encoding UTF8
}

# GIMZZY's package, downloaded once and checked against XSEmu's hashes.
function Get-Gimzzy([scriptblock]$Say) {
    if ((Test-Path -LiteralPath $gimzzyExe) -and (Get-FileHash -LiteralPath $gimzzyExe -Algorithm SHA256).Hash -eq $gimzzyExeSha) {
        return
    }
    New-Item -ItemType Directory -Force $gimzzyRoot | Out-Null
    $zip = Join-Path $gimzzyRoot 'GimzzyLarpV4.0.0-xsemu.zip'
    & $Say 'Downloading GIMZZY''s larp V4 (172 MB, once)...'
    $old = $ProgressPreference; $ProgressPreference = 'SilentlyContinue'
    try { Invoke-WebRequest -UseBasicParsing -Uri $gimzzyUrl -OutFile $zip } finally { $ProgressPreference = $old }
    if ((Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash -ne $gimzzySha) {
        Remove-Item -LiteralPath $zip
        throw 'GIMZZY''s package does not match its published SHA-256; not used.'
    }
    & $Say 'Unpacking GIMZZY''s larp V4...'
    Expand-Archive -LiteralPath $zip -DestinationPath $gimzzyRoot -Force
    Remove-Item -LiteralPath $zip
    if ((Get-FileHash -LiteralPath $gimzzyExe -Algorithm SHA256).Hash -ne $gimzzyExeSha) { throw 'GIMZZY''s larp.exe does not match its published SHA-256.' }
}

# VODKA's release zip, downloaded once and checked against its published SHA-256.
function Get-Vodka([scriptblock]$Say) {
    if (Test-Path -LiteralPath $vodkaExe) { return }
    New-Item -ItemType Directory -Force $vodkaRoot | Out-Null
    $zip = Join-Path $vodkaRoot 'vodka-win64.zip'
    & $Say "Downloading VODKA $vodkaVersion (20 MB, once)..."
    $old = $ProgressPreference; $ProgressPreference = 'SilentlyContinue'
    try { Invoke-WebRequest -UseBasicParsing -Uri $vodkaUrl -OutFile $zip } finally { $ProgressPreference = $old }
    if ((Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash -ne $vodkaSha) {
        Remove-Item -LiteralPath $zip
        throw 'VODKA''s download does not match its published SHA-256; not used.'
    }
    Expand-Archive -LiteralPath $zip -DestinationPath $vodkaRoot -Force
    Remove-Item -LiteralPath $zip
}

# The Mods and Cars tabs' (the Trainer has them too since 12-30, beside its own mods).
$storyMods = (Split-Path $modsHome -Leaf) -eq 'launcher'
. (Join-Path $here 'scripts\StoryMods.ps1')
. (Join-Path $here 'scripts\VehiclePack.ps1')   # new cars and bikes from a zip (Cars tab)
. (Join-Path $here 'scripts\TrueKeysTab.ps1')

function Start-Game($s, [scriptblock]$Say) {
    if ($storyMods -and $s.VisfSolo -eq '1' -and ($s.Engine2 -ne 'squeegeeta' -or $s.Pgo3 -eq 'train')) {
        throw 'VISF requires Squeegeeta without build training. Switch back to Story mods or change engine.'
    }
    $vodka = $s.Engine2 -eq 'vodka'
    # (`$gimzzy` below means "another project's larp": none of this build's own switches are set for it.)
    $gimzzy = $s.Engine2 -in 'gimzzy', 'vodka'
    if ($s.Engine2 -eq 'gimzzy') { Get-Gimzzy $Say }
    if ($vodka) {
        Get-Vodka $Say
        # NVIDIA's "Larp (shader heap)" profile names larp.exe; vodka.exe ran with the driver's default heap and
        # recompiled pipelines while walking (12-15). Once, as administrator, as the Shader fix button does.
        if ($s.VodkaNvProfile1 -ne '1' -and (Test-Path -LiteralPath $larpExe)) {
            & $Say 'Setting NVIDIA''s shader heap for vodka.exe too (once; Windows asks for permission)...'
            try {
                Start-Process -FilePath $larpExe -ArgumentList 'nv-profile', '--mb', '2048', '--exe', 'vodka.exe' -Verb RunAs -Wait
                $s.VodkaNvProfile1 = '1'; Save-Settings $s
            } catch { & $Say "Not set: $($_.Exception.Message)" }
        }
    }
    # Built every time (seconds when nothing changed): a `git pull` with new larp code takes effect at the next Play.
    if ($gimzzy) {
    } elseif (Get-Command cargo -ErrorAction SilentlyContinue) {
        # The latest of the branch first (2026-12-10: a run from the desktop shortcut played a build two behind, with no
        # `git pull`). Fast-forward only: local changes or a diverged branch are left as they are, and a failure
        # (offline) plays what is here. The launcher's own changes take effect at its next opening.
        if (Get-Command git -ErrorAction SilentlyContinue) {
            & $Say 'Getting the latest Squeegeeta...'
            $oldEap = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
            try {
                $branch = (& git -C $here rev-parse --abbrev-ref HEAD 2>$null)
                # (What the user's command did by hand, into whatever branch is checked out; not on a detached head.)
                if ($branch -and $branch -ne 'HEAD') {
                    $pulled = & git -C $here pull --ff-only --quiet origin (Get-SqVersionBranch $here) 2>&1 | ForEach-Object { "$_" }
                    if ($LASTEXITCODE -ne 0) { Write-Host "git pull: $($pulled -join ' ')" }
                }
            } catch { } finally { $ErrorActionPreference = $oldEap }
            if (Test-SqWindowOld $here $script:windowAt) { $script:goOn = $(if ($script:testRun) { 'test' } else { 'play' }); throw 'The launcher was updated and opens again.' }
        }
        # (12-30, another PC: without the C++ tools cargo ran into a wall of "link.exe not found".)
        $need = Get-SqBuildNeed (Join-Path $here 'target\release\squeegta.exe')
        if ($need) { throw $need }
        # Which build: plain, the PGO training one, or the one built with the counts (Optimize for my PC).
        $script:larpExe = Join-Path $here 'target\release\squeegta.exe'
        $cargoArgs = @('build', '--release', '--locked', '-p', 'larp')
        $oldRustFlags = $env:RUSTFLAGS
        # Save a frame (F11): the same engine with its diagnostics, in a folder of its own (target\diag). Not with the counts.
        $frameSave = ($s.FrameSave1 -eq '1' -and $s.Pgo3 -ne 'train')
        $kept = @(Get-ChildItem -LiteralPath $pgoDir -Filter '*.profraw' -File -ErrorAction SilentlyContinue)
        if ($s.Pgo3 -eq '') { $s.Pgo3 = $(if ($kept) { 'on' } else { 'off' }); Save-Settings $s }
        if ($s.Pgo3 -eq 'on' -and $kept) {
            # Merged again when the counts were merged by another toolchain's llvm-profdata than the build's.
            $tool = Get-ProfData $Say
            $by = $(if (Test-Path -LiteralPath (Join-Path $pgoDir 'merged-by.txt')) { (Get-Content -LiteralPath (Join-Path $pgoDir 'merged-by.txt') -Raw).Trim() } else { '' })
            if ($tool -and ($by -ne $tool -or -not (Test-Path -LiteralPath $pgoData))) { [void](Complete-PgoTraining $Say) }
        }
        if ($s.Pgo3 -eq 'on' -and -not (Test-Path -LiteralPath $pgoData)) { $s.Pgo3 = 'off'; Save-Settings $s }
        if ($s.Pgo3 -eq 'train') {
            New-Item -ItemType Directory -Force $pgoDir | Out-Null
            $env:RUSTFLAGS = "-Cprofile-generate=$pgoDir"
            $cargoArgs += @('--features', 'pgo-gen', '--target-dir', (Join-Path $here 'target\pgo-gen'))
            $script:larpExe = $pgoTrainExe
            & $Say 'Optimize for my PC: building the training squeegta.exe (several minutes; it plays slower this once)...'
        } elseif ($frameSave) {
            $cargoArgs = @('build', '--profile', 'diag', '--locked', '-p', 'larp', '--features', 'diagnostics')
            $script:larpExe = Join-Path $here 'target\diag\squeegta.exe'
            & $Say 'Save a frame is on: building the squeegta.exe that can do it. The first time takes several minutes...'
        } elseif ($s.Pgo3 -eq 'on') {
            # (12-13: fat LTO + x86-64-v3 tried again on this build, run 160946: 3-5 ms slower a frame at the same
            # draws than thin PGO (122149), the title's threads at 9.4 cores against 8.6-8.9. Second time; back.)
            $env:RUSTFLAGS = "-Cprofile-use=$pgoData"
            if ($s.ProfileKey -eq '1') {
                # Cargo fingerprints flags, while the merged profile at this path can change in place.
                $digest = (Get-FileHash -LiteralPath $pgoData -Algorithm SHA256).Hash.ToLowerInvariant()
                $env:RUSTFLAGS += " --cfg=squeegeeta_profile_$digest"
                & $Say "Training profile $($digest.Substring(0,12))"
            }
            $cargoArgs += @('--target-dir', (Join-Path $here 'target\pgo-use'))
            # (The fat-LTO build's folder of 12-12, several GB, is not used any more.)
            $oldUse = Join-Path $here 'target\pgo-use-v3'
            if (Test-Path -LiteralPath $oldUse) { Remove-Item -LiteralPath $oldUse -Recurse -Force -ErrorAction SilentlyContinue }
            $script:larpExe = $pgoUseExe
            & $Say 'Building optimized squeegta.exe. An update may take several minutes and repeat shader warm-up.'
        } else {
            & $Say 'Building squeegta.exe. An update may take several minutes and repeat shader warm-up.'
        }
        Push-Location $here
        # cargo reports its progress on stderr, which Windows PowerShell turns into errors under 'Stop'.
        $buildLog = Join-Path $home_ $(if ($s.Pgo3 -in 'on', 'train' -and -not $frameSave) { 'logs\build-pgo.log' } else { 'logs\build.log' })
        $old = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
        try {
            & cargo @cargoArgs 2>&1 | ForEach-Object { "$_" } | Tee-Object -FilePath $buildLog | Out-Host
            $code = $LASTEXITCODE
        } finally { $ErrorActionPreference = $old; Pop-Location; $env:RUSTFLAGS = $oldRustFlags; Remove-Item Env:CARGO_PROFILE_RELEASE_LTO -ErrorAction SilentlyContinue }
        if ($code -ne 0 -and $s.Pgo3 -ne 'off' -and -not $frameSave) {
            # The optimized or training build failing leaves the plain one to play.
            $why = @(Get-Content -LiteralPath $buildLog -ErrorAction SilentlyContinue | Where-Object { $_ -match '^error|LLVM ERROR|error:' } | Select-Object -First 2) -join ' / '
            & $Say "The optimized build failed: $why (log: $buildLog, also in this run's ZIP). Playing the plain build; Optimize for my PC is off."
            $s.Pgo3 = 'off'; Save-Settings $s
            $buildLog = Join-Path $home_ 'logs\build.log'
            $script:larpExe = Join-Path $here 'target\release\squeegta.exe'
            Push-Location $here
            $ErrorActionPreference = 'Continue'
            try {
                & cargo build --release --locked -p larp 2>&1 | ForEach-Object { "$_" } | Tee-Object -FilePath $buildLog | Out-Host
                $code = $LASTEXITCODE
            } finally { $ErrorActionPreference = $old; Pop-Location }
        }
        if ($code -ne 0) { throw "The build failed; see $buildLog" }
        # (Build scripts and procedural macros built with the training flags wrote counts of their own while
        # building: only the game's are kept.)
        if ($s.Pgo3 -eq 'train') { Get-ChildItem -LiteralPath $pgoDir -Filter '*.profraw' -File -ErrorAction SilentlyContinue | Remove-Item -Force }
    } elseif (-not (Test-Path -LiteralPath $larpExe)) { throw 'squeegta.exe is not built and cargo (Rust) is not installed.' }
    # NVIDIA's shader heap goes by the program's name: a PC that had it for larp.exe gets it for squeegta.exe, once.
    # (Not in the Trainer's launcher: its copy of the engine is named larp.exe.)
    if (-not $gimzzy -and (Split-Path $home_ -Leaf) -eq 'launcher' -and $s.NvProfile1 -eq '1' -and $s.NvProfile2 -eq '') {
        & $Say 'The engine is now squeegta.exe: giving it NVIDIA''s shader heap (once; Windows asks for permission)...'
        try {
            $heap = Start-Process -FilePath $larpExe -ArgumentList 'nv-profile', '--mb', '2048', '--exe', 'vodka.exe' -Verb RunAs -Wait -PassThru
            $s.NvProfile2 = $(if ($heap.ExitCode -eq 0) { '1' } else { 'skipped' })
        } catch { $s.NvProfile2 = 'skipped' }
        if ($s.NvProfile2 -ne '1') { & $Say 'Not set. Check my PC can set it later (NVIDIA shader heap setting).' }
        Save-Settings $s
    }
    $game = Get-GameExe
    if ($vodka) {
        # larp's runtime (the Agility D3D12, DLSS and the DLLs) beside vodka.exe, as for our own build.
        & $Say 'Getting larp''s runtime folder (once)...'
        $bin = Get-LarpRuntime
        $binDir = $bin.Parent.FullName
        $engineExe = $vodkaExe
        $agility = Join-Path $binDir 'D3D12'
        if (Test-Path -LiteralPath $agility) {
            $to = New-Item -ItemType Directory -Force (Join-Path $vodkaRoot 'D3D12')
            Copy-Item -Path (Join-Path $agility '*') -Destination $to.FullName -Recurse -Force
        }
        Get-ChildItem -LiteralPath $binDir -File -Filter '*.dll' | ForEach-Object {
            $to = Join-Path $vodkaRoot $_.Name
            if (-not (Test-Path -LiteralPath $to)) { Copy-Item -LiteralPath $_.FullName -Destination $to -Force }
        }
        $cache = Join-Path $home_ 'vodka\cache'; $data = Join-Path $home_ 'vodka\data'
        # Its own data folder, with a copy of ours the first time (saves, settings); ours is never written by it.
        if (-not (Test-Path -LiteralPath $data)) {
            New-Item -ItemType Directory -Force $data | Out-Null
            $ours = Join-Path $larpRoot 'data'
            if (Test-Path -LiteralPath $ours) { Copy-Item -Path (Join-Path $ours '*') -Destination $data -Recurse -Force }
        }
    } elseif ($gimzzy) {
        $engineExe = $gimzzyExe
        $binDir = Split-Path -Parent $gimzzyExe
        $cache = Join-Path $gimzzyRoot 'cache'; $data = Join-Path $gimzzyRoot 'data'
        # Its own data folder, with a copy of ours the first time (saves, settings): its save layout may differ, so
        # ours is never written by it.
        if (-not (Test-Path -LiteralPath $data)) {
            New-Item -ItemType Directory -Force $data | Out-Null
            $ours = Join-Path $larpRoot 'data'
            if (Test-Path -LiteralPath $ours) { Copy-Item -Path (Join-Path $ours '*') -Destination $data -Recurse -Force }
        }
    } else {
        & $Say 'Getting larp''s runtime folder (once)...'
        $bin = Get-LarpRuntime
        $binDir = $bin.Parent.FullName
        $engineExe = $larpExe
        # What larp loads from beside its own exe, from the runtime's bin\: D3D12\ (Microsoft's Agility SDK, for
        # buffer views by byte offset; without it larp falls back to Windows' own runtime: no ID3D12Device15, views
        # by element) and the DLLs there (SDL3.dll for DualSense/DualShock pads, the VC++ runtime). Our larp.exe
        # runs from target\release, which had none of them (2026-12-08 logs: "no D3D12\D3D12Core.dll beside
        # larp.exe", "SDL3.dll not loaded").
        $release = Split-Path -Parent $larpExe
        $agility = Join-Path $binDir 'D3D12'
        if (Test-Path -LiteralPath $agility) {
            # Its contents into release\D3D12 (a folder copied onto one that exists would nest inside it).
            $to = New-Item -ItemType Directory -Force (Join-Path $release 'D3D12')
            Copy-Item -Path (Join-Path $agility '*') -Destination $to.FullName -Recurse -Force
        }
        Get-ChildItem -LiteralPath $binDir -File -Filter '*.dll' | ForEach-Object {
            $to = Join-Path $release $_.Name
            if (-not (Test-Path -LiteralPath $to) -or (Get-Item -LiteralPath $to).Length -ne $_.Length) {
                Copy-Item -LiteralPath $_.FullName -Destination $to -Force
            }
        }
        $cache = Join-Path $larpRoot 'cache'; $data = Join-Path $larpRoot 'data'
    }
    New-Item -ItemType Directory -Force $cache, $data | Out-Null
    if ($storyMods -and $s.Engine2 -eq 'squeegeeta' -and $s.Pgo3 -ne 'train') {
        $engineExe = Use-SqMods $s $modsHome $engineExe $game $data $Say $home_
        if ($s.KneeDown -eq '1' -and $s.VisfSolo -ne '1') { Set-SqKneeComfortOnce (Get-SqStage $modsHome) $data }
        if (($s.Wheelies -eq '1' -or $s.KneeDown -eq '1') -and $s.VisfSolo -ne '1') { Set-SqMotorcycleFovOnce (Get-SqStage $modsHome) $data }
    }

    $env_ = @{
        LARP_GAME_DIR = Split-Path -Parent $game
        LARP_CACHE_DIR = $cache
        LARP_DATA_DIR = $data
        LARP_DLSS_PATH = Join-Path $binDir 'dlss'
        LARP_FSR_PATH = Join-Path $binDir 'fsr'
        LARP_CONTROLS = $s.Controls
        LARP_DISPLAY_MODE = $(if ($s.Display -eq 'borderless') { 'borderless' } else { 'windowed' })
        # Answered inside larp: the device the title's sound goes to (crates/larp-hle/src/audio_device.rs).
        LARP_AUDIO_DEVICE = $s.AudioDeviceId
        LARP_AUDIO_VOLUME = $s.Volume
    }
    if ($storyMods -and $s.VisfSolo -ne '1' -and $s.Engine2 -eq 'squeegeeta' -and $s.Pgo3 -ne 'train' -and $s.Wheelies -eq '1' -and $s.StuntzMode -eq '1' -and $s.KneeDown -eq '1') { $env_.LARP_WHEELIE_VIEW_FILE = Join-Path (Get-SqStage $modsHome) 'bin\scripts\.data\TwelveOClock.json' }
    if ($storyMods -and $s.VisfSolo -ne '1' -and $s.TrueKeys -eq '1' -and $s.Engine2 -eq 'squeegeeta' -and $s.Pgo3 -ne 'train') { $t = Get-SqTrueKeysEnv $modsHome; foreach ($k in $t.Keys) { $env_[$k] = $t[$k] } }
    if ($storyMods -and $s.VisfSolo -ne '1' -and $s.RealFlorida -eq '1') { $env_.VISE_GAME_DIR = Split-Path -Parent $game }   # where VISE's picture loader finds data\ttdb
    if ($storyMods -and $s.VisfSolo -ne '1' -and $s.RealLogos -eq '1' -and $s.Engine2 -eq 'squeegeeta' -and $s.Pgo3 -ne 'train') { $t = Get-SqLogosEnv $modsHome; foreach ($k in $t.Keys) { $env_[$k] = $t[$k] } }
    if ($storyMods -and $s.VisfSolo -ne '1' -and $s.Engine2 -eq 'squeegeeta' -and $s.Pgo3 -ne 'train') {   # the own bikes' designs in the shop: a bike that has some must be in this list
        $logosOn = $s.RealLogos -eq '1'; $t = ''; try { $t = Set-SqOwnPicture (Get-SqStage $modsHome) (Split-Path -Parent $game) ($s.RealCars -ne '0' -and (@($s.CarPicks -split ',') -match '^(double=own\.cbr600rr|carbonrs=own\.zx6(r|36)|sfb1000=own\.fireblade|alvinov1=own\.rsv4)$').Count) $logosOn } catch { & $Say "The own bikes' designs are left out this time: $($_.Exception.Message)" }
        if ($t -and -not $logosOn) { $env_.LARP_REAL_LOGOS = $t }
    }
    # Ours: the replacement shaders built with this engine. GIMZZY's package finds its own beside its larp.exe.
    if (-not $gimzzy) { $env_.LARP_SHADER_REPLACE = Get-ShaderPack $s $bin }
    # VODKA's own replacement shaders (its zip's shader-replace), not the runtime's.
    if ($vodka) { $env_.LARP_SHADER_REPLACE = Join-Path $vodkaRoot 'shader-replace' }
    else {
        # As XSEmu's runner launches it: no paid add-ons treated as owned, no MFG Unlocker.
        $env_.LARP_OWNED = 'none'
        $env_.LARP_MFG_UNLOCKER = 'off'
    }
    # Windows' own D3D12 runtime instead of the Agility SDK beside larp.exe (as every run before 2026-12-08 had).
    if ($s.Agility3 -eq '0') { $env_.LARP_AGILITY = '0' }
    if ($s.AbTest13 -eq 'join') { $env_.LARP_AB_JOIN_WAKE = '60' }
    # The title's highest thread priorities held at above normal (render and recording threads left raised)
    # against as asked, every 60 s (after Clancy, measured there on a 6-core PC; recordside.rs cap_ab).
    if ($s.AbTest13 -eq 'titlecap') { $env_.LARP_AB_TITLE_CAP = '60' }
    # The game's ray-traced shadows of moving objects (cars, people) on and off every 60 s, changed live
    # (crates/larp-hle/src/settings.rs setting_ab): what they cost the processor, the places played the same.
    if ($s.AbTest13 -eq 'rtshadows') { $env_.LARP_AB_SETTING = 'rt_dynamic_shadows' }
    # Five of the game's options at once, each on a half of its own (60 / 90 / 150 / 210 / 330 s): particles
    # medium/low, decals high/medium, vehicle detail bias 0/0.5, and for the card (85 % busy in 185049) lighting
    # medium/low and screen-space samples 2/1 (run 185049: rt_dynamic_shadows cost nothing measurable).
    if ($s.AbTest13 -eq 'detail3') { $env_.LARP_AB_SETTING = 'particle_quality:medium:low:60,decal_quality:high:medium:90,vehicle_lod_bias:0:0.5:150,lighting_quality:medium:low:210,ssro_sample_count:2:1:330' }
    # larp PR #424's six switches (async copy, fast bind/stand/views, async reset, texture pool;
    # crates/larp-gpu/src/perf_flags.rs) on and off together every 60 s, ours only: off unless this A/B runs.
    if (-not $gimzzy) {
        if ($s.AbTest13 -eq 'pr424') { $env_.LARP_AB_OPT_424 = '60' }
        elseif ($s.PR424 -eq '1') {
            foreach ($n in 'ASYNC_COPY', 'FAST_BIND', 'FAST_STAND', 'FAST_VIEWS', 'ASYNC_RESET', 'TEX_POOL') { $env_["LARP_OPT_$n"] = '1' }
        }
    }
    # The render, recording and submit threads on 2 cores of their own, the title's other threads on the rest,
    # against every thread on every processor, 60 s each.
    if ($s.AbTest13 -eq 'recordcores') { $env_.LARP_RECORD_SIDE_CORES = '2'; $env_.LARP_AB_RECORD_SIDE_CORES = '60' }
    # Recording threads at the job pools' level (highest) against above them (time critical), 60 s each.
    if ($s.AbTest13 -eq 'recordlevel') { $env_.LARP_AB_RECORD_SIDE = '60'; $env_.LARP_AB_RECORD_SIDE_VS = 'time_critical' }
    if ($s.AbTest13 -in 'record', 'record+sendprep') { $env_.LARP_AB_RECORD_SIDE = '60' }
    # GIMZZY's LARP_SEND_AS_PREPARED (crates/larp-gpu/src/host/sendprep.rs), ours only: off unless this A/B runs.
    # Beside the recording A/B, on a period of its own (90 s against 60 s), so every pairing of the two halves
    # comes round in one session and tools/ab.py can set each switch's halves side by side.
    if ($s.AbTest13 -in 'sendprep', 'record+sendprep' -and -not $gimzzy) {
        $env_.LARP_SEND_AS_PREPARED = '1'
        $env_.LARP_AB_SEND_AS_PREPARED = $(if ($s.AbTest13 -eq 'sendprep') { '60' } else { '90' })
    }
    # The picture's choices go into larp's settings.ini, not the environment: a variable wins over the F10 menu and
    # locks its row ("environment"); in the file, F10 can change them in play (2026-12-09).
    $picture = [ordered]@{
        upscaler = $s.Upscaler
        upscaler_mode = @{ dlaa = 'native'; ultraquality = 'ultra quality'; quality = 'quality'; balanced = 'balanced'; performance = 'performance'; ultra = 'ultra performance' }[$s.Quality4]
        frame_rate = $(if ($s.FrameRate3) { $s.FrameRate3 } else { 'default' })
        frame_generation = 'off'
        frame_generator = 'default'
        reflex = $s.Reflex
    }
    # The Mods tab's screen filters: written only when one is off, or was, so F10's own choice is left alone otherwise.
    foreach ($f in @('vignette', $s.Vignette), @('color_tint', $s.ColorTint)) {
        if ($f[1] -eq 'off' -or $s.PictureWritten -match "`"$($f[0])`":`"off`"") { $picture[$f[0]] = $f[1] }
    }
    $trial104 = $s.Trial104 -eq '1' -and $s.Engine2 -eq 'squeegeeta' -and $s.Pgo3 -ne 'train' -and
        $s.City102 -eq 'off' -and $s.Upscaler -ne 'off' -and $s.FrameGen2 -eq 'off'
    $effectiveFG = $(if ($trial104) { 'fsr-2x' } else { $s.FrameGen2 })
    if ($effectiveFG -match '^(dlss|fsr|mvfg)-(\d)x$' -and $s.Upscaler -ne 'off') {
        $picture.frame_generator = $Matches[1]
        $picture.frame_generation = "$($Matches[2])x"
    }
    $size = Get-SqResolution $s.Resolution $gimzzy
    if ($size) { $env_.LARP_RESOLUTION = $size }
    if ($gimzzy) { $env_.LARP_PERF_OVERLAY = $s.Overlay } else { Set-FpsCounter $data $s.Overlay }
    # The launcher's Controls tab writes controls.ini beside the game's settings: named, so it is the one read.
    $ctlFile = Join-Path $data '7952987A\controls.ini'
    if (-not $gimzzy -and (Test-Path -LiteralPath $ctlFile)) { $env_.LARP_CONTROLS_INI = $ctlFile }
    # Where the card's time goes, by kind of work (crates/larp-gpu/src/cardzones.rs): now that the card is the limit.
    if ($s.CardTimes2 -eq '1' -or $script:testRun) { $env_.LARP_CARD_TIMES = '1' }
    # Save a frame: F11 in the game saves the next frame with every picture it is made of.
    if ($s.FrameSave1 -eq '1' -and -not $gimzzy -and -not $vodka) {
        $frames = Join-Path $home_ 'frames'
        New-Item -ItemType Directory -Force $frames | Out-Null
        $env_.LARP_CAPTURE = $frames
    }
    # The game's Sleep(2) polling loops as Sleep(1) (crates/larp-hle/src/modules/waits.rs `short_sleeps`); 'ab' flips
    # it every 60 s in one run, so the halves meet the same places (tools/ab.py: `sleep short A/B`).
    if ($s.SleepShort2 -in '1', 'ab' -and -not $gimzzy) { $env_.LARP_SLEEP_SHORT = '1' }
    # Steady frame rate (crates/larp-hle/src/settings.rs `governor`): above the target frame time the world's object
    # detail distance is drawn in a little at a time (to 80 %, or 70 % for 30 fps), and given back once frames are fast.
    # (12-12: the 0.8 floor left the heaviest minutes ~38 ms with no visible change: 0.7, and 0.6 for 30 fps.)
    # Crowds and traffic (crates/larp-hle/src/population.rs, from VODKA): the city's CPU load itself.
    # (VODKA reads the same two: our population hooks are its.)
    if (-not $gimzzy -or $vodka) { $env_.LARP_CROWD_DENSITY = $s.Crowd; $env_.LARP_TRAFFIC_DENSITY = $s.Traffic }
    if ($s.Governor5 -eq '25' -and -not $gimzzy) { $env_.LARP_DETAIL_GOVERNOR = '38'; $env_.LARP_DETAIL_GOVERNOR_FLOOR = '0.7' }
    # 30: 32 ms, distance down to 0.6, then crowds and traffic down to half (the city's own CPU load).
    if ($s.Governor5 -eq '30' -and -not $gimzzy) {
        $env_.LARP_DETAIL_GOVERNOR = '32'; $env_.LARP_DETAIL_GOVERNOR_FLOOR = '0.6'; $env_.LARP_DETAIL_GOVERNOR_CROWD_FLOOR = '0.5'
        # Capped at 30, a frame is 33.3 ms at best: lighten over 35 ms (under ~28.5 fps), and frames at the cap are fast.
        if ($s.FrameRate3 -in '30', '') { $env_.LARP_DETAIL_GOVERNOR = '34'; $env_.LARP_DETAIL_GOVERNOR_CAP_MS = '33.4' }
    }
    if ($s.Governor5 -eq '25' -and $s.FrameRate3 -in '30', '' -and -not $gimzzy) { $env_.LARP_DETAIL_GOVERNOR_CAP_MS = '33.4' }
    if ($s.SleepShort2 -eq 'ab' -and -not $gimzzy) { $env_.LARP_AB_SLEEP_SHORT = '60' }
    # The submit path's clock per stage (crates/larp-gpu/src/submitzones.rs): cheap, always.
    if (-not $gimzzy) { $env_.LARP_SUBMIT_TIMES = '1' }
    if ($s.RtFastTrace2 -ne '0' -and -not $gimzzy) { $env_.LARP_RT_FAST_TRACE = $s.RtFastTrace2 }
    # The card stood ~12 ms a frame behind waits for the copy queue (12-09 card times): the copies go on the
    # graphics queue instead (crates/larp-gpu/src/host.rs `copy_on_graphics`).
    if ($s.CopyOnGraphics3 -eq '1' -and -not $gimzzy) { $env_.LARP_COPY_ON_GRAPHICS = '1' }
    # The ~27 MB a frame the copy queue carried for the game's graphics heap, written by the CPU straight into
    # the card's memory instead (ReBAR; crates/larp-gpu/src/heapfeed.rs `direct_on`).
    if ($s.FedDirect3 -in '1', 'heap' -and -not $gimzzy) { $env_.LARP_FED_DIRECT = '1' }
    # Darner's thin recording (12-11; crates/larp-gpu/src/list/thin.rs): the game's recording threads only write
    # their calls down; larp-list threads translate them, and a submission waits for its lists' translation.
    if ($s.ThinRecording2 -eq '1' -and -not $gimzzy) { $env_.LARP_THIN = '1' }
    if ($s.SplitSubmit -eq '1' -and -not $gimzzy) { $env_.LARP_SENDPREP = '1' }
    if ($s.PhaseScheduler3 -eq '0' -and -not $gimzzy) {
        foreach ($k in 'LARP_SUBRENDER_LPT', 'LARP_LIGHTING_SPLIT', 'LARP_LIGHTING_BOOST', 'LARP_P11_SPLIT', 'LARP_RT_PHASE_BOOST', 'LARP_LPT_DYNAMIC_POP') { $env_[$k] = '0' }
    }
    if ($s.Engine2 -eq 'squeegeeta') {
        if ($s.Governor5 -in '25', '30' -and $s.DistanceFloor -in '0.8', '0.9') {
            $env_.LARP_DETAIL_GOVERNOR_FLOOR = $s.DistanceFloor
        }
        # DLSS's model: M asks FP8 maths of the card, which RTX 20 and 30 do without: K, the model before it, is lighter there.
        $model = $s.DlssModel
        if ($model -eq 'auto') {
            $names = ''
            try { $names = @(Get-CimInstance Win32_VideoController -ErrorAction Stop | ForEach-Object { $_.Name }) -join '; ' } catch { }
            $model = $(if ($names -match 'RTX\s*[23]0[5-9]0' -and $names -notmatch 'RTX\s*[45]0[5-9]0') { 'K' } else { 'M' })
        }
        if ($model -in 'K', 'L', 'M', '0') { $env_.LARP_DLSS_PRESET = $model }
        # Ray Reconstruction (from Tequila): in DLSS's place, so only with DLSS.
        if ($s.RayRecon -in 'on', 'raw', 'max' -and $s.Upscaler -eq 'dlss') {
            $env_.LARP_RR = '1'
            if ($s.RayRecon -eq 'raw') { $env_.LARP_RR_GAME_BLUR = '0' }
            if ($s.RayRecon -eq 'max') { $env_.LARP_RR_RAW_TITLE = 'beer' }
        }
        if ($s.RetainIndex -eq '1') { $env_.LARP_SQ_RETAIN = '1' }
        if ($s.CopyMemo -eq '1') { $env_.LARP_COPY_MEMO = '1' }
        if ($s.WatchScan -eq '1') { $env_.LARP_SQ_WATCH_SCAN = '1' }
        if ($s.SlotBits -eq '1') { $env_.LARP_SQ_SLOT_BITS = '1' }
        if ($s.JitterCeil -eq '1') { $env_.LARP_SQ_JITTER_CEIL = '1' }
    }
    $city = $s.Engine2 -eq 'squeegeeta' -and $s.Pgo3 -ne 'train' -and $s.City102 -in '1','2','3','4'
    $effectiveEntry = $s.Entry101
    $cityThreads = ''
    if ($city) {
        $cityThreads = $(if ($s.City102 -in '1','2') { '7' } else { '8' })
        $effectiveEntry = $(if ($s.City102 -in '1','4') { '1' } else { '0' })
        $env_.LARP_SQ_CITY_RUN = $s.City102
    }
    if ($s.Engine2 -eq 'squeegeeta') {
        if ($s.Parallel102 -eq '1') { $env_.LARP_SQ_PARALLEL_INDEX = '1' }
        if ($s.Stage102 -eq '1') { $env_.LARP_SQ_INDEXED_STAGE = '1' }
        if ($s.Carry103 -eq '1') { $env_.LARP_SQ_FAST_CARRY = '1' }
        if ($s.Async111 -eq '1') { $env_.LARP_SQ_ASYNC111 = '1' }
        if ($s.Steal111 -eq '1') { $env_.LARP_SQ_STEAL111 = '1' }
        if ($s.Stream111 -eq '1') { $env_.LARP_SQ_STREAM111 = '1' }
        if ($s.Fold111 -eq '1') { $env_.LARP_SQ_FOLD111 = '1' }
        if ($s.Shape111 -eq '1') { $env_.LARP_SQ_SHAPE111 = '1' }
        if ($s.Once111 -eq '1') { $env_.LARP_SQ_ONCE111 = '1' }
        if ($s.Direct111 -eq '1') { $env_.LARP_SQ_DIRECT111 = '1' }
        if ($s.Tail111 -eq '1') { $env_.LARP_SQ_TAIL111 = '1' }
        if ($s.Retire110 -eq '1') { $env_.LARP_SQ_RETIRE110 = '1' }
        if ($s.Mips110 -eq '1') { $env_.LARP_SQ_MIPS110 = '1' }
        if ($s.Root110 -eq '1') { $env_.LARP_SQ_ROOT110 = '1' }
        if ($s.Bytes110 -eq '1') { $env_.LARP_SQ_BYTES110 = '1' }
        if ($s.Lock110 -eq '1') { $env_.LARP_SQ_LOCK110 = '1' }
        if ($s.Index109 -eq '1') { $env_.LARP_SQ_INDEX109 = '1' }
        if ($s.Set109 -eq '1') { $env_.LARP_SQ_SET109 = '1' }
        if ($s.Upload109 -eq '1') { $env_.LARP_SQ_UPLOAD109 = '1' }
        if ($s.Barrier109 -eq '1') { $env_.LARP_SQ_BARRIER109 = '1' }
        if ($s.Range109 -eq '1') { $env_.LARP_SQ_RANGE109 = '1' }
        if ($s.Probe109 -eq '1') { $env_.LARP_SQ_PROBE109 = '1' }
        if ($s.Handoff109 -eq '1') { $env_.LARP_SQ_HANDOFF109 = '1' }
        if ($s.Mesh109 -eq '1') { $env_.LARP_SQ_MESH109 = '1' }
        if ($s.Reset108 -eq '1') { $env_.LARP_SQ_RESET108 = '1' }
        if ($s.Record108 -eq '1') { $env_.LARP_SQ_RECORD108 = '1' }
        if ($s.Finish107 -eq '1') { $env_.LARP_SQ_FINISH107 = '1' }
        if ($s.Place107 -eq '1') { $env_.LARP_SQ_PLACE107 = '1' }
        if ($s.Local106 -eq '1') { $env_.LARP_SQ_LOCAL_FOUND = '1' }
        if ($s.Texture105 -eq '1') { $env_.LARP_SQ_TEXTURE_MATH = '1' }
        if ($s.Mip105 -eq '1') { $env_.LARP_SQ_MIP_BITS = '1' }
        if ($s.Upload105 -eq '1') { $env_.LARP_SQ_UPLOAD_BATCH = '1' }
        if ($s.Clock105 -eq '1') { $env_.LARP_SQ_VIEW_CLOCK = '1' }
        if ($s.Layout104 -eq '1') { $env_.LARP_SQ_LAYOUT_CACHE = '1' }
        if ($s.Read104 -eq '1') { $env_.LARP_SQ_RETAKE_READ = '1' }
        if ($s.Srv104 -eq '1') { $env_.LARP_SQ_KNOWN_SRV = '1' }
        if ($s.Bind104 -eq '1') { $env_.LARP_SQ_DENSE_BIND = '1' }
        if ($s.Hash104 -eq '1') { $env_.LARP_SQ_SKIP_REPEAT_HASH = '1' }
        if ($s.Delta103 -eq '1') { $env_.LARP_SQ_DELTA_OWED = '1' }
        if ($s.Feed102 -eq '1') { $env_.LARP_SQ_INLINE_FEED = '1' }
        if ($effectiveEntry -eq '1') { $env_.LARP_SQ_SINGLE_ENTRY = '1' }
        if ($s.Ordered101 -eq '1') { $env_.LARP_SQ_ORDERED_LIST = '1' }
        if ($s.MergeWatch -eq '1') { $env_.LARP_SQ_MERGE_WATCH = '1' }
        if ($s.ReuseSlots -eq '1') { $env_.LARP_SQ_SLOT_REUSE = '1' }
    }
    # The recording threads (apps/larp/src/subrender.rs): fixed at the start, so 'alternate' takes 8 and 6 by turns
    # across sessions; the log says which ("recording threads: N"), the frame lines compare them.
    if (-not $gimzzy) {
        $threads = $(if ($city) { $cityThreads } else { $s.RecordThreads2 })
        if ($threads -eq 'alternate78') {
            $threads = $(if ($s.RecordThreadsLast -eq '8') { '7' } else { '8' })
            $s.RecordThreadsLast = $threads
            Save-Settings $s
        } elseif ($threads -eq 'alternate') {
            $threads = $(if ($s.RecordThreadsLast -eq '6') { '8' } else { '6' })
            $s.RecordThreadsLast = $threads
            Save-Settings $s
        }
        if ($threads -in '5', '6', '7', '8') { $env_.LARP_SUBRENDER_WORKERS = $threads }
    }
    # And the buffer objects' ~24 MB a frame (12-10 card times: 4.9 ms a frame still behind the copy queue;
    # crates/larp-gpu/src/shadow.rs `objects_direct`).
    if ($s.FedDirect3 -eq '1' -and -not $gimzzy) { $env_.LARP_OBJECTS_DIRECT = '1' }
    $env_.LARP_DRIVER_COMPILE_PRIORITY = $s.DriverCompile
    # Keeps the pipelines the world's load makes, so its first frames do not make them again (larp #967; RAM).
    $env_.LARP_KEEP_WORLD_LOAD = '1'
    $env_.LARP_QUICK_POLLS = $s.QuickPolls
    # The spin needs the wait hooks that LARP_QUICK_POLLS installs.
    if ($s.SignalSpin2 -ne '0') { $env_.LARP_QUICK_POLLS = '1' }
    if ($s.SettingsReset1 -ne '1' -and -not $gimzzy) {
        $n = Reset-GameSettings $data
        $s.SettingsReset1 = '1'
        Save-Settings $s
        & $Say "The game's settings were put back to their defaults ($n changed)."
    }
    if (-not $gimzzy) {
        Set-LampShadows (Join-Path $data '7952987A\settings.ini') $s
        Set-LampShadows (Join-Path $data '7952987A\settings.ini') $s 'ReflectionsHigh1' 'reflection_quality'
    }
    Set-GameDetail $data $s.GameDetail2
    Set-Picture $data $picture $s
    if (-not $gimzzy -and (Get-Command Set-KeyLines -ErrorAction SilentlyContinue)) { Set-PcGameSettings $s (Join-Path $data '7952987A\settings.ini') }
    # With the larger streaming pool, the streamer's upgrades a frame from the Series S's 5 to 20 (12-11: textures
    # still soft at very high speed with no refusals left): only while the file holds the game's default.
    if ($s.StreamBudget2 -and -not $gimzzy) {
        $ini = Join-Path $data '7952987A\settings.ini'
        $now = Read-KeyFile $ini
        # (12-16: back to 20 from 40: at 40 the title's threads took ~11.0 cores against 10.4, frames 3-5 ms slower by
        # draws. The launcher's own 40, or default, becomes 20; a value set in F10 is kept.)
        if (-not $now.ContainsKey('texture_upgrades_a_frame') -or $now['texture_upgrades_a_frame'] -in 'default', '40') {
            Set-KeyLines $ini 'untested' @{ texture_upgrades_a_frame = '20' }
        }
    }
    $env_.LARP_WAIT_SIGNAL_SPIN_US = $s.SignalSpin2
    $env_.LARP_USER_EVENTS = $s.UserEvents
    $env_.LARP_PREUSE = $s.Preuse
    # Ported from GIMZZY's V4 (crates/larp-hle/src/joinwake.rs, modules/recordside.rs). Ours: set only when chosen.
    # GIMZZY's package turns both on by its own defaults, so it is told the choice either way (its RECORD_SIDE is 1 + parts).
    if (-not $gimzzy) {
        if ($s.JoinWake -ne '0') { $env_.LARP_JOIN_WAKE = $s.JoinWake }
        if ($s.RecordSide -ne '0') { $env_.LARP_RECORD_SIDE = $s.RecordSide }
        if ($s.FullReflections -eq '1') { $env_.LARP_FULL_REFLECTIONS = '1' }
        if ($s.WholeFades -eq '1') { $env_.LARP_WHOLE_FADES = '1' }
        if ($s.TextureDetail -eq '1') { $env_.LARP_UPSCALER_MIP_BIAS = '1' }
        if ($s.SlantedTextures -eq '1') { $env_.LARP_ANISO = '16' }
        if ($s.SunLeaves -eq '1') { $env_.LARP_SUN_LEAVES = '1' }
        # One program does both, so the two together are a third.
        if ($s.NightLeaves -eq '1' -and $s.SteadyLight -eq '1') { $env_.LARP_STEADY_LEAVES = '1' }
        elseif ($s.NightLeaves -eq '1') { $env_.LARP_NIGHT_LEAVES = '1' }
        elseif ($s.SteadyLight -eq '1') { $env_.LARP_STEADY_LIGHT = '1' }
    } elseif (-not $vodka) {
        $env_.LARP_JOIN_WAKE = $s.JoinWake
        $env_.LARP_RECORD_SIDE = @{ '0' = '0'; priority = '1'; report = 'report' }[$s.RecordSide]
        if ($s.RecordSide -eq 'priority') { $env_.LARP_RECORD_SIDE_PARTS = 'priority' }
    }

    if ($s.Pgo3 -eq 'train' -and -not $gimzzy) { $env_.LLVM_PROFILE_FILE = Join-Path $pgoDir 'larp-%m.profraw' }
    $stamp = '{0:yyyyMMdd-HHmmss}' -f (Get-Date)
    $log = Join-Path $home_ "logs\play-$stamp.log"
    $profileFile = Join-Path $home_ "logs\profile-$stamp.txt"
    $pace106 = $s.Pace106 -eq 'once' -and $s.Engine2 -eq 'squeegeeta' -and $s.Pgo3 -ne 'train' -and
        $s.City102 -eq 'off' -and $effectiveFG -eq 'off' -and $s.Reflex -in 'on','boost'
    if ($pace106) {
        $env_.LARP_SQ_PACE_COMPARE = '1'
        $env_.LARP_SQ_BASE_LOG = '1'
    }
    $rolling = $s.Capture102 -eq 'rolling' -or ($city -and $s.Capture102 -eq 'series')
    $lowProfile = ($rolling -or $s.Capture102 -eq 'low') -and $s.Engine2 -eq 'squeegeeta' -and $s.Pgo3 -ne 'train'
    $profileThisRun = $s.Capture102 -eq 'full' -or $lowProfile
    if ($trial104 -or $city -or $lowProfile -or ($s.Engine2 -eq 'squeegeeta' -and $s.FrameGen2 -match '^(dlss|fsr|mvfg)-\dx$')) {
        $env_.LARP_SQ_BASE_LOG = '1'
    }
    if ($profileThisRun) {
        # 15 minutes of play: time in menus, paused or loading does not count (LARP_PROFILE_PLAYING).
        $env_.LARP_PROFILE = "0,900,10,$profileFile"
        if ($lowProfile -and $rolling) {
            $env_.LARP_PROFILE = "0,300,25,$profileFile"
            $env_.LARP_SQ_ROLL_PROFILE = '1'
        }
        $env_.LARP_PROFILE_PLAYING = '1'
        if ($lowProfile) { $env_.LARP_SQ_LOW_PROFILE = '1' }
        if ($s.Engine2 -eq 'squeegeeta') { $env_.LARP_SQ_HEAP_TIMING = '1' }
    }
    if ($script:testRun) { Set-TestRun $env_ $profileFile ($s.Engine2 -eq 'squeegeeta' -and $s.Pgo3 -ne 'train') }
    $psi = New-Object Diagnostics.ProcessStartInfo
    $psi.FileName = $env:ComSpec
    # The streaming pool (crates/larp-gpu/src/pager.rs): raised past the console's when asked (12-11).
    $streamArg = $(if ($s.StreamBudget2 -and (-not $gimzzy -or $vodka)) { " --stream-budget $($s.StreamBudget2)" } else { '' })
    $psi.Arguments = "/d /s /c `"`"$engineExe`" run `"$game`" --console $($s.Console)$streamArg --execute > `"$log`" 2>&1`""
    $psi.WorkingDirectory = $here
    $psi.UseShellExecute = $false
    $psi.CreateNoWindow = $true
    foreach ($k in @($psi.EnvironmentVariables.Keys)) { if ($k -match '^(VICTORY|LEONIDA|DARNER|LARP)_') { $psi.EnvironmentVariables.Remove($k) } }
    foreach ($k in $env_.Keys) { $psi.EnvironmentVariables[$k] = [string]$env_[$k] }
    $psi.EnvironmentVariables['NO_COLOR'] = '1'
    $started = Get-Date
    & $Say 'Starting the game (the first start of a build makes every shader first)...'
    $shell = [Diagnostics.Process]::Start($psi)

    # squeegta.exe itself (under cmd; the Trainer's copy and GIMZZY's are larp.exe): its process id for the window and its exit code.
    $larp = $null
    for ($i = 0; $i -lt 100 -and -not $larp; $i++) {
        Start-Sleep -Milliseconds 100
        $larp = Get-Process squeegta, larp -ErrorAction SilentlyContinue | Where-Object { $_.StartTime -ge $started.AddSeconds(-2) } | Select-Object -First 1
    }
    # An earlier launcher set Windows' per-app device for larp.exe; that is given back to Windows here so only
    # LARP_AUDIO_DEVICE decides.
    if ($larp) {
        # Its handle now, while it runs: the exit code can be read after it ended.
        try { [void]$larp.Handle } catch { }
        try { [void][SqAudio]::SetProcessOutput([uint32]$larp.Id, '') } catch { }
    }
    $clearCapture = $profileThisRun -and $s.Capture102 -ne 'series'
    if ($larp -and ($clearCapture -or $trial104 -or $pace106)) {
        $nextSettings = Read-Settings
        if ($clearCapture) {
            $nextSettings.Capture102 = 'off'
            $nextSettings.Profile = 'False'
        }
        if ($pace106) { $nextSettings.Pace106 = 'off' }
        if ($trial104) { $nextSettings.Trial104 = '0' }
        try { Save-Settings $nextSettings } catch { Write-Warning "Profile still armed: $_" }
    }
    $what = $(if ($s.AudioDeviceId) { $s.AudioDeviceName } else { "Windows' default device" })
    $recording = $(if ($lowProfile) { 'Low FPS profile armed (<26 FPS). ' } elseif ($profileThisRun) { 'CPU profile: 15 minutes of gameplay. ' } else { '' })
    $archive = $(if ($s.ZipLogs -eq '0') { 'Local logs only.' } else { 'ZIP on exit.' })
    $label = $(if ($city) { "City $($s.City102)/4, $cityThreads workers, single read $effectiveEntry. " } else { '' })
    if ($pace106) { $label = 'Reflex wait comparison. ' }
    if ($trial104) { $label = 'FSR 2x trial. Base FPS logging enabled. ' }
    & $Say "Running. $label$recording$archive Sound: $what."
    return [pscustomobject]@{
        Shell = $shell; Larp = $larp; Log = $log; Started = $started; Stamp = $stamp; Settings = $s
        Cache = $cache; Data = $data; Maximize = ($s.Display -eq 'maximized'); Maximized = $false
        Trial104 = $trial104; Env = $env_; Done = $false; Profile = $profileFile; Engine = $s.Engine2
        Test = [bool]$script:testRun; CardLog = (Join-Path $home_ "logs\card-$stamp.csv"); CardAsk = $null; CardNext = (Get-Date)
    }
}

# Once a second while the game runs: maximizes its window when it shows (Display "maximized"); true once it ended.
# A requested direct heap can fall back after a BIOS change. Check what
# actually happened, without blocking the game or showing a modal dialog.
function Get-UploadState($file) {
    $stream = [IO.File]::Open($file, 'Open', 'Read', [IO.FileShare]::ReadWrite)
    try {
        $buf = New-Object byte[] 524288
        $n = $stream.Read($buf, 0, $buf.Length)
        $text = [Text.Encoding]::UTF8.GetString($buf, 0, $n)
        if ($text -match 'fed through the copy queue|card memory the CPU maps supported=false') { return 'fallback' }
        if ($text -match 'straight into it, mapped \(LARP_FED_DIRECT\)') { return 'direct' }
        return 'pending'
    } finally { $stream.Dispose() }
}

# Give the two modes equal weight within each 1000-draw band.
# Require four samples per side per band and 12 comparable seconds overall.
function Get-PaceResult($file) {
    $bands = @{}
    $reader = [IO.File]::OpenText($file)
    try {
        while ($null -ne ($line = $reader.ReadLine())) {
            if ($line -notmatch 'Squeegeeta pacing .*bypass=(true|false) sample=true .*fps=([\d.]+) draws=([\d.]+) seconds=([\d.]+)') { continue }
            $index = $(if ($Matches[1] -eq 'true') { 3 } else { 0 })
            $band = [Math]::Floor([double]$Matches[3] / 1000)
            if (!$bands.ContainsKey($band)) { $bands[$band] = [double[]]@(0,0,0,0,0,0) }
            $pair = $bands[$band]
            $pair[$index] += 1
            $pair[($index+1)] += [double]$Matches[4]
            $pair[($index+2)] += [double]$Matches[2] * [double]$Matches[4]
        }
    } finally { $reader.Dispose() }
    $duration = 0.0
    $normal = 0.0
    $open = 0.0
    foreach ($pair in $bands.Values) {
        if ($pair[0] -lt 4 -or $pair[3] -lt 4) { continue }
        $weight = [Math]::Min($pair[1], $pair[4])
        $duration += $weight
        $normal += $weight * $pair[2] / $pair[1]
        $open += $weight * $pair[5] / $pair[4]
    }
    if ($duration -lt 12) { return 'Too little comparable gameplay. Normal Reflex restored.' }
    return ('Matched FPS, normal wait {0:F1}, wait skipped {1:F1}. Normal Reflex restored.' -f ($normal/$duration), ($open/$duration))
}

function Step-Run($run) {
    if ($run.Done) { return $true }
    if ($run.Test) { try { Step-CardLog $run } catch { } }
    if ($run.Maximize -and -not $run.Maximized -and $run.Larp) {
        try { if ([SqWindow]::Maximize([uint32]$run.Larp.Id) -gt 0) { $run.Maximized = $true } } catch { }
    }
    $ended = $run.Shell.HasExited
    if ($run.Larp) { try { $ended = $ended -and $run.Larp.HasExited } catch { } }
    if ($ended -and $run.Env.ContainsKey('LARP_SQ_CITY_RUN')) {
        try { Complete-CityRun $run } catch { Write-Warning "City comparison unchanged: $_" }
    }
    return $ended
}

# Test run (January 1, user: "i dont want to bother him 20x"): one drive of 10 minutes brings as much as it can.
# The processor's recording is over after 4 minutes of play, so the rest shows the frame rate without it. Five of the game's
# options that change at once, without its renderer made anew, go between two choices, each on a half of its own (seconds):
# halves that do not fall together, so what each costs the card can be told apart (to ~0.3 to 0.5 ms; better by render phase).
# For this run only: nothing of it is written to a file.
function Set-TestRun($Env_, [string]$ProfileFile, [bool]$Ours) {
    $Env_.LARP_CARD_TIMES = '1'
    $Env_.LARP_PROFILE = "0,240,20,$ProfileFile"; $Env_.LARP_PROFILE_PLAYING = '1'
    foreach ($k in 'LARP_SQ_LOW_PROFILE', 'LARP_SQ_ROLL_PROFILE') { [void]$Env_.Remove($k) }
    if ($Ours) { $Env_.LARP_SQ_BASE_LOG = '1'; $Env_.LARP_SQ_HEAP_TIMING = '1' }
    $Env_.LARP_AB_SETTING = 'volumetrics_quality:medium:low:20,lighting_quality:medium:low:25,ssro_sample_count:2:1:35,water_quality:medium:low:45,rt_dynamic_shadows:on:off:65'
}

# Test run: how fast the card runs and what holds it back, every ten seconds, one short nvidia-smi at a time (nothing is
# left running when the launcher is closed). Its answer is read a second later, so the window never waits for it.
$cardFields = 'timestamp,name,pstate,clocks.gr,clocks.max.gr,clocks.mem,power.draw,power.limit,temperature.gpu,utilization.gpu,memory.used,pcie.link.gen.current,pcie.link.gen.max,pcie.link.width.current,pcie.link.width.max,clocks_throttle_reasons.active'
function Step-CardLog($run) {
    if ($run.CardAsk) {
        if (-not $run.CardAsk.HasExited) { return }
        $line = $run.CardAsk.StandardOutput.ReadToEnd().Trim(); $run.CardAsk.Dispose(); $run.CardAsk = $null
        if (-not (Test-Path -LiteralPath $run.CardLog)) { Add-Content -LiteralPath $run.CardLog -Value $cardFields -Encoding UTF8 }
        if ($line) { Add-Content -LiteralPath $run.CardLog -Value $line -Encoding UTF8 }
    }
    if ((Get-Date) -lt $run.CardNext) { return }
    $run.CardNext = (Get-Date).AddSeconds(10)
    $smi = Get-SqNvidiaSmi; if (-not $smi) { return }
    $i = New-Object Diagnostics.ProcessStartInfo $smi, "--query-gpu=$cardFields --format=csv,noheader"
    $i.UseShellExecute = $false; $i.CreateNoWindow = $true; $i.RedirectStandardOutput = $true
    $run.CardAsk = [Diagnostics.Process]::Start($i)
}

# A test run ended: its ZIP, without a question, shown in its folder, and what to do with it.
function Complete-TestRun($run, [scriptblock]$Say) {
    & $Say 'Test run done. Making the ZIP, this can take a minute...'
    $zip = Save-Run $run 'Test run'
    & $Say "Test run done. Send this file: $zip"
    try { Start-Process explorer.exe -ArgumentList "/select,`"$zip`"" } catch { }
    $long = ((Get-Date) - $run.Started).TotalMinutes -ge 8
    if ($long) { try { $now = Read-Settings; $now.TestWanted = '0'; Save-Settings $now } catch { } }
    $short = $(if (-not $long) { "``
``
That was a short one. If you can, do one more with about 10 minutes of driving." } else { '' })
    [void][System.Windows.Forms.MessageBox]::Show("All done, thank you!``
``
Send this file:``
$(Split-Path -Leaf $zip)``
``
It is on your desktop, in the folder that just opened.$short", 'Test run')
}

function Complete-CityRun($run) {
    # Only advance after a clean exit and at least five minutes of measured play.
    if (!$run.Larp -or $run.Shell.ExitCode -ne 0 -or $run.Larp.ExitCode -ne 0) { return }
    $seconds = 0.0
    $reader = [IO.File]::OpenText($run.Log)
    try {
        while ($null -ne ($line = $reader.ReadLine())) {
            if ($line -match 'Squeegeeta base FPS .*draws=([0-9.]+) seconds=([0-9.]+)' -and [double]$Matches[1] -ge 1000) {
                $seconds += [Math]::Min(1.75, [double]$Matches[2])
                if ($seconds -ge 300) { break }
            }
        }
    } finally { $reader.Dispose() }
    if ($seconds -lt 300) { return }
    $last = $run.Env.LARP_SQ_CITY_RUN
    $current = Read-Settings
    if ($current.City102 -ne $last) { return }
    $current.City102 = $(if ($last -eq '4') { 'off' } else { [string]([int]$last + 1) })
    Save-Settings $current
    if ((Get-Variable cityRow -ErrorAction SilentlyContinue) -and !$cityRow.IsDisposed -and $cityRow.SelectedItem.Value -eq $last) {
        $cityRow.SelectedIndex = $(if ($last -eq '4') { 0 } else { [int]$last + 1 })
    }
}

function Copy-Shared([IO.FileInfo]$File, [string]$To) {
    # Read while another process may still hold the file. Very long logs keep their first and last 32 MB.
    $in = [IO.File]::Open($File.FullName, 'Open', 'Read', 'ReadWrite')
    try {
        $out = [IO.File]::Create($To)
        try {
            if ($File.Length -le 64MB) { $in.CopyTo($out); return }
            $buf = New-Object byte[] (32MB)
            $r = $in.Read($buf, 0, $buf.Length); $out.Write($buf, 0, $r)
            $mark = [Text.Encoding]::ASCII.GetBytes("`r`n[... middle of the log left out ...]`r`n"); $out.Write($mark, 0, $mark.Length)
            $in.Position = $File.Length - 32MB
            $r = $in.Read($buf, 0, $buf.Length); $out.Write($buf, 0, $r)
        } finally { $out.Dispose() }
    } finally { $in.Dispose() }
}

# After the game ended: its log, larp's crash records and what else it wrote since the start, the settings and a
# note, in Desktop\squeegeeta-<stamp>.zip (parts of 25 MB beside it when over 28 MB). Returns the ZIP's path.
function Save-Run($run, [string]$Note) {
    $exit = $null
    if ($run.Larp) { try { $exit = $run.Larp.ExitCode } catch { } }
    if ($null -eq $exit) { try { $exit = $run.Shell.ExitCode } catch { } }
    $work = Join-Path $home_ "runs\$($run.Stamp)"
    New-Item -ItemType Directory -Force $work | Out-Null
    $n = 0
    $files = @(Get-Item -LiteralPath $run.Log -ErrorAction SilentlyContinue)
    if ($run.Test) { $files += Get-Item -LiteralPath $run.CardLog -ErrorAction SilentlyContinue }
    # The optimized build's log when it was built for this run (12-12: a failed one was overwritten by the plain one's).
    $pgoLog = Get-Item -LiteralPath (Join-Path $home_ 'logs\build-pgo.log') -ErrorAction SilentlyContinue
    if ($pgoLog -and $pgoLog.LastWriteTime -ge $run.Started.AddHours(-2)) { $files += $pgoLog }
    if ($run.Profile -and (Test-Path -LiteralPath $run.Profile)) {
        $files += Get-Item -LiteralPath $run.Profile
        $files += @(Get-ChildItem -LiteralPath (Split-Path $run.Profile) -Filter "profile-$($run.Stamp)-part*.txt" -File)
        # Our own build and its symbols (no game data), so the sampled addresses in larp can be named.
        foreach ($own in $larpExe, [IO.Path]::ChangeExtension($larpExe, 'pdb')) {
            if (Test-Path -LiteralPath $own) { Copy-Item -LiteralPath $own -Destination $work }
        }
    }
    foreach ($dir in $run.Data, $run.Cache) {
        $files += Get-ChildItem -LiteralPath $dir -Recurse -File -ErrorAction SilentlyContinue |
            Where-Object { $_.LastWriteTime -ge $run.Started.AddSeconds(-5) -and $_.Extension -in '.log', '.txt', '.ini', '.json' -and $_.Length -lt 256MB }
    }
    foreach ($f in $files) {
        if (-not $f) { continue }
        $n++
        $name = '{0:D2}-{1}' -f $n, $f.Name
        if ($f.Name -eq 'crashes.log') { $name = '{0:D2}-crashes-{1}.log' -f $n, $f.Directory.Name }
        # The profile whole (it is written once more at the end, and packs small); logs keep their two ends.
        try { if ($f.FullName -eq $run.Profile -or $f.Name -like "profile-$($run.Stamp)-part*.txt") { Copy-Item -LiteralPath $f.FullName -Destination (Join-Path $work $name) } else { Copy-Shared $f (Join-Path $work $name) } } catch { }
    }
    $commit = ''
    if (Get-Command git -ErrorAction SilentlyContinue) { $commit = [string](& git -C $here rev-parse HEAD 2>$null) }
    [ordered]@{
        launcher = 'Squeegeeta.ps1'
        version = Get-SqVersion $here
        commit = $commit
        started = $run.Started.ToString('o')
        ended = (Get-Date).ToString('o')
        exit_code = $exit
        exit_code_hex = $(if ($null -ne $exit) { '0x{0:X8}' -f [int]$exit } else { $null })
        settings = $run.Settings
        env = $run.Env
        note = $Note
    } | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath (Join-Path $work 'run.json') -Encoding UTF8
    $zip = Join-Path ([Environment]::GetFolderPath('Desktop')) "squeegeeta-$($run.Stamp).zip"
    if (Test-Path -LiteralPath $zip) { Remove-Item -LiteralPath $zip }
    Compress-Archive -Path (Join-Path $work '*') -DestinationPath $zip -CompressionLevel Optimal
    if (-not $run.Test -and (Get-Item -LiteralPath $zip).Length -gt 28MB) {
        $in = [IO.File]::OpenRead($zip)
        try {
            $buf = New-Object byte[] (25MB); $part = 0
            while (($read = $in.Read($buf, 0, $buf.Length)) -gt 0) {
                $out = [IO.File]::Create("$zip.part$part")
                try { $out.Write($buf, 0, $read) } finally { $out.Dispose() }
                $part++
            }
        } finally { $in.Dispose() }
    }
    return $zip
}

# ---- Without the window: play with the saved settings ------------------------------------------------------------

if ($Play) {
    $run = Start-Game (Read-Settings) { param($t) Write-Host $t }
    while (-not (Step-Run $run)) { Start-Sleep -Seconds 1 }
    Write-Host "The game ended. Log: $($run.Log)"
    if ((Read-Settings).ZipLogs -eq '0') { return }
    $note = Read-Host 'In a line: how far did you get, roughly what FPS, anything broken, did the sound go to the right device? (Enter to skip)'
    $zip = Save-Run $run $note
    Write-Host "Logs: $zip" -ForegroundColor Green
    return
}

# ---- The window --------------------------------------------------------------------------------------------------
# Tabs (2026-12-11, user: the in-game menu's settings, before the start; compact; "SqueeGTA IV"): Play (what most
# runs change), Picture and Quality (every option of the game's settings.ini [picture] and [untested], read from
# its own comments: title, description, values), Controls and HUD (larp's menu file and controls.ini: the F10 rows,
# names from locales/en.json via scripts/launcher-menu.json), Performance (Squeegeeta's switches, memory, the
# layer's options) and Testing. What the window changes in the game's files is written at Save and at Play.

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
[System.Windows.Forms.Application]::EnableVisualStyles()
# (No settings yet: a new PC, set to its own hardware once the window is made.)
$firstRun = -not (Test-Path -LiteralPath $settingsFile)
$settings = Read-Settings

$gameDir = Join-Path $larpRoot 'data\7952987A'
$gameIni = Join-Path $gameDir 'settings.ini'
$menuIni = Join-Path $gameDir 'menu_style.ini'
$controlsIni = Join-Path $gameDir 'controls.ini'

. (Join-Path $here 'scripts\LauncherTheme.ps1')
# Plain names and explanations for the game's own settings and larp's menu rows (scripts/launcher-text.json).
$plainText = $null
try { $plainText = Get-Content -LiteralPath (Join-Path $here 'scripts\launcher-text.json') -Raw -Encoding UTF8 | ConvertFrom-Json } catch { }
function Get-PlainText([string]$Key, [string]$Label, [string]$About) {
    $t = $(if ($plainText) { $plainText.PSObject.Properties[$Key] } else { $null })
    if ($t) { return $t.Value }
    return [pscustomobject]@{ label = $Label; about = $About }
}

$uiFont = New-Object System.Drawing.Font('Segoe UI', 9)
$headFont = New-Object System.Drawing.Font('Segoe UI Semibold', 10)
$accent = [SqSkin]::Pink
$muted = [SqSkin]::Muted
$pageBack = [SqSkin]::Page

$form = New-Object System.Windows.Forms.Form
$form.Text = 'SqueeGTA VI | Story mode'
$form.Font = $uiFont
$form.ClientSize = New-Object System.Drawing.Size(890, 760)
$form.MinimumSize = New-Object System.Drawing.Size(760, 480)
$form.StartPosition = 'CenterScreen'
Set-SqWindowSkin $form
$tips = New-Object System.Windows.Forms.ToolTip
$tips.AutoPopDelay = 20000; $tips.InitialDelay = 400

$tabs = New-Object SqTabs
$tabs.Dock = 'Fill'
$tabs.Padding = New-Object System.Drawing.Point(10, 7)
$bottom = New-Object System.Windows.Forms.Panel
$bottom.Dock = 'Bottom'; $bottom.Height = 84
# (12-24, user: easier to take in.) What the setting under the mouse, or the chosen one, does: here, not in one-line pop-ups.
$help = New-Object System.Windows.Forms.Panel
$help.Dock = 'Bottom'; $help.Height = 104; $help.BackColor = [SqSkin]::Field; $help.Padding = New-Object System.Windows.Forms.Padding(16, 8, 16, 6)
$helpText = New-Object System.Windows.Forms.Label
$helpText.Dock = 'Fill'; $helpText.ForeColor = [SqSkin]::Text; $helpText.UseMnemonic = $false
$helpName = New-Object System.Windows.Forms.Label
$helpName.Dock = 'Top'; $helpName.Height = 22; $helpName.Font = $headFont; $helpName.ForeColor = [SqSkin]::Teal; $helpName.UseMnemonic = $false
$helpName.Text = 'What does this do?'; $helpText.Text = 'Point at any setting to read about it here.'
$help.Controls.Add($helpText); $help.Controls.Add($helpName)
$showAbout = { $t = $this.Tag; if ($t -is [string[]] -and $t.Count -eq 2) { $helpName.Text = $t[0]; $helpText.Text = $t[1] } }
$form.Controls.Add($tabs); $form.Controls.Add($help); $form.Controls.Add($bottom); $form.Controls.Add((New-Object SqHeader))

# A page: two columns of sections, each section put where the shorter column ends.
$colW = 400; $labelW = 185
$script:page = $null; $script:colY = @(12, 12); $script:col = 0
$script:layoutPages = New-Object 'System.Collections.Generic.List[System.Windows.Forms.Control]'
function New-Page([string]$Title) {
    $p = [System.Windows.Forms.TabPage]::new()
    $p.Text = $Title; $p.BackColor = $pageBack; $p.AutoScroll = $true
    [void]$tabs.TabPages.Add($p)
    # Batch row additions instead of recalculating scroll extents on every control.
    $p.SuspendLayout(); $script:layoutPages.Add($p)
    $script:page = $p; $script:colY = @(12, 12); $script:col = 0
}
function Add-Section([string]$Title, [string]$Note = '', [switch]$Left) {
    $script:col = $(if ($Left) { 0 } elseif ($script:colY[1] -lt $script:colY[0]) { 1 } else { 0 })
    $x = 16 + $script:col * ($colW + 20)
    $y = $script:colY[$script:col]
    if ($y -gt 12) { $y += 10 }
    $h = [System.Windows.Forms.Label]::new()
    $h.Text = $Title; $h.Font = $headFont; $h.ForeColor = $accent; $h.AutoSize = $true
    $h.Location = [System.Drawing.Point]::new($x, $y)
    $script:page.Controls.Add($h)
    $y += 26
    if ($Note) {
        $n = [System.Windows.Forms.Label]::new()
        $n.Text = $Note; $n.ForeColor = $muted; $n.Location = [System.Drawing.Point]::new($x, $y)
        # As tall as its text (it was two lines at most, the rest cut off).
        $n.UseMnemonic = $false
        $tall = [System.Windows.Forms.TextRenderer]::MeasureText($Note, $uiFont, ([System.Drawing.Size]::new(($colW - 24), 1000)), [System.Windows.Forms.TextFormatFlags]::WordBreak).Height + 4
        $n.Size = [System.Drawing.Size]::new($colW, $tall)
        $script:page.Controls.Add($n); $y += $tall + 8
    }
    $script:colY[$script:col] = $y
}
function Add-Row([string]$Label, [System.Windows.Forms.Control]$Control, [string]$About = '') {
    $x = 16 + $script:col * ($colW + 20)
    $y = $script:colY[$script:col]
    $l = [System.Windows.Forms.Label]::new()
    $l.Text = $Label; $l.AutoEllipsis = $true; $l.UseMnemonic = $false
    $l.Location = [System.Drawing.Point]::new($x, ($y + 4)); $l.Size = [System.Drawing.Size]::new($labelW, 20)
    $Control.Location = [System.Drawing.Point]::new(($x + $labelW + 5), $y)
    if ($Control.Width -lt 50 -or $Control -is [System.Windows.Forms.ComboBox] -or $Control -is [System.Windows.Forms.TextBox]) {
        $Control.Width = $colW - $labelW - 5
    }
    if ($About) {
        foreach ($c in $l, $Control) { $c.Tag = [string[]]@($Label, $About); $c.Add_MouseEnter($showAbout) }
        $Control.Add_Enter($showAbout)
    }
    $script:page.Controls.Add($l); $script:page.Controls.Add($Control)
    $script:colY[$script:col] = $y + [Math]::Max(30, $Control.Height + 8)
}
function Item([string]$Text, [string]$Value) { [SqItem]::new($Text, $Value) }
function New-Combo([object[]]$Items, [string]$Current) {
    $c = [SqCombo]::new()
    $c.Items.AddRange($Items)
    $c.SelectedIndex = 0
    for ($i = 0; $i -lt $c.Items.Count; $i++) { if ($c.Items[$i].Value -eq $Current) { $c.SelectedIndex = $i } }
    return $c
}
function Add-Choice([string]$Label, [object[]]$Items, [string]$Current, [string]$About = '') {
    $c = New-Combo $Items $Current
    Add-Row $Label $c $About
    return $c
}
# A value's words: "default" is the game's own; the rest capitalized.
function Get-ValueText([string]$v) {
    if ($v -eq 'default') { return "Game default" }
    if ($v -match '^default \((.+)\)$') { return "Game default ($($Matches[1]))" }
    if ($v.Length -gt 0) { return $v.Substring(0, 1).ToUpper() + $v.Substring(1) }
    return $v
}

# ---- What the game's files hold now
# settings.ini: each option's comment (title, description), its "; Values: ..." line, and its `key = value`.
function Read-GameOptions([string]$File) {
    $opts = [ordered]@{}
    if (-not (Test-Path -LiteralPath $File)) { return $opts }
    $section = ''; $comment = @()
    foreach ($l in (Get-Content -LiteralPath $File -Encoding UTF8)) {
        if ($l -match '^\s*\[([^\]]+)\]') { $section = $Matches[1]; $comment = @(); continue }
        if ($l -match '^\s*;\s?(.*)$') { $comment += $Matches[1]; continue }
        if ($l -match '^\s*([a-z_0-9]+)\s*=\s*([^;#]*?)\s*$') {
            $key = $Matches[1]; $value = $Matches[2]
            $text = ($comment -join ' ')
            $values = @()
            if ($text -match 'Values:\s*(.+?)\.\s+(Takes effect|[A-Z])') { $values = @($Matches[1] -split ',\s*' | ForEach-Object { $_.Trim() }) }
            elseif ($text -match 'Values:\s*(.+?)\.?\s*$') { $values = @($Matches[1] -split ',\s*' | ForEach-Object { $_.Trim() }) }
            # A range ("0 to 30"): its whole numbers.
            $values = @($values | ForEach-Object { if ($_ -match '^(-?\d+) to (-?\d+)$') { [int]$Matches[1]..[int]$Matches[2] | ForEach-Object { [string]$_ } } else { $_ } })
            $title = $key; $about = ''
            if ($text -match '^([^.]+)\.\s*(.*?)(\s*Values:.*)?$') { $title = $Matches[1]; $about = $Matches[2] }
            # (A list with a free value, "a folder's path", is not one to pick from.)
            if ($values.Count -ge 2 -and -not ($values | Where-Object { $_ -match "path|folder|\u2019|'" })) {
                $opts["$section/$key"] = [pscustomobject]@{ Section = $section; Key = $key; Title = $title; About = $about; Values = $values; Value = $value }
            }
            $comment = @()
            continue
        }
        if ($l.Trim() -eq '') { $comment = @() }
    }
    return $opts
}
function Read-KeyFile([string]$File) {
    $h = @{}
    if (Test-Path -LiteralPath $File) {
        foreach ($l in (Get-Content -LiteralPath $File -Encoding UTF8)) {
            if ($l -match '^\s*\uFEFF?([a-z_0-9]+)\s*=\s*([^;#]*?)\s*(;.*)?$') { $h[$Matches[1]] = $Matches[2] }
        }
    }
    return $h
}
Set-LampShadows $gameIni $settings
$gameOpts = Read-GameOptions $gameIni
$menuNow = Read-KeyFile $menuIni
$controlsNow = Read-KeyFile $controlsIni
$examplePath = Join-Path $here 'docs\controls.example.ini'
$controlsExample = Read-KeyFile $examplePath
$menuCatalog = @()
try { 
    # (12-24: Windows PowerShell hands a JSON list on as one thing; unrolled here. Every row of it showed all rows' choices.)
    $menuCatalog = @((Get-Content -LiteralPath (Join-Path $PSScriptRoot 'launcher-menu.json') -Raw -Encoding UTF8 | ConvertFrom-Json) | ForEach-Object { $_ })
} catch { }

# Rows bound to the files: [file kind, key, control, value at opening].
$script:fileRows = @()
function Add-GameOption($o) {
    $items = @($o.Values | ForEach-Object { $v = ($_ -replace '^default \(.+\)$', 'default'); Item ((Get-ValueText $_) + $(if ($o.Key -eq 'local_shadow_quality' -and $v -eq 'high') { ' (recommended)' })) $v })
    $t = Get-PlainText $o.Key $o.Title $o.About
    $c = Add-Choice $t.label $items $o.Value $t.about
    $script:fileRows += , @('ini', $o.Section, $o.Key, $c, $o.Value)
}
function Add-MenuOption([string]$Key) {
    $o = $menuCatalog | Where-Object { $_.key -eq $Key } | Select-Object -First 1
    if (-not $o) { return }
    $store = $(if ($o.store -eq 'Controls') { 'controls' } else { 'menu' })
    $now = $(if ($store -eq 'controls') { $controlsNow[$Key] } else { $menuNow[$Key] })
    $first = [string]$o.values[0].value
    if ($null -eq $now) { $now = $(if ($Key -eq 'panel_scale') { '100' } else { $first }) }
    $items = @($o.values | ForEach-Object { Item ([string]$_.text) ([string]$_.value) })
    $t = Get-PlainText $Key $o.label $o.about
    $c = Add-Choice $t.label $items $now $t.about
    $script:fileRows += , @($store, '', $Key, $c, $now)
}
$script:bindRows = @()
function Add-Binding([string]$Key, [string]$Label) {
    $t = New-Object System.Windows.Forms.TextBox
    $now = $(if ($controlsNow.ContainsKey($Key)) { $controlsNow[$Key] } elseif ($controlsExample.ContainsKey($Key)) { $controlsExample[$Key] } else { 'none' })
    $t.Text = $now
    Add-Row $Label $t "The keys for this action. Separate several with commas, for example: F, MOUSE4.`nWrite none for no key."
    $script:bindRows += , @($Key, $t, $now)
}

# Writes `key = value` lines into a file of such lines (in `[section]` for settings.ini), keeping every other line;
# a key not there is added (at the section's start).
function Set-KeyLines([string]$File, [string]$Section, [hashtable]$Changes, [switch]$RemoveDefaults, [hashtable]$Defaults) {
    if ($Changes.Count -eq 0) { return }
    New-Item -ItemType Directory -Force (Split-Path $File) | Out-Null
    $lines = @(); if (Test-Path -LiteralPath $File) { $lines = @(Get-Content -LiteralPath $File -Encoding UTF8) }
    $sec = ''; $seen = @{}
    $out = New-Object System.Collections.Generic.List[string]
    foreach ($l in $lines) {
        if ($l -match '^\s*\[([^\]]+)\]') { $sec = $Matches[1] }
        if ((-not $Section -or $sec -eq $Section) -and $l -match '^(\s*\uFEFF?)([a-z_0-9]+)(\s*=\s*)[^;#]*?(\s*[;#].*)?$' -and $Changes.ContainsKey($Matches[2])) {
            $k = $Matches[2]
            # (12-15: a key the earlier launchers appended again at every start, 40-odd times, is written once.)
            if ($seen[$k]) { continue }
            $seen[$k] = $true
            if ($RemoveDefaults -and $Defaults[$k] -eq $Changes[$k]) { continue }
            $out.Add("$($Matches[1])$k$($Matches[3])$($Changes[$k])$($Matches[4])"); continue
        }
        $out.Add($l)
    }
    $missing = @($Changes.Keys | Where-Object { -not $seen[$_] -and -not ($RemoveDefaults -and $Defaults[$_] -eq $Changes[$_]) } | ForEach-Object { "$_ = $($Changes[$_])" })
    if ($missing) {
        $at = -1
        if ($Section) { for ($i = 0; $i -lt $out.Count; $i++) { if ($out[$i] -match "^\s*\[$([regex]::Escape($Section))\]") { $at = $i; break } } }
        if ($Section -and $at -lt 0) { $out.Add(''); $out.Add("[$Section]"); $at = $out.Count - 1 }
        if ($at -ge 0) { $out.InsertRange($at + 1, [string[]]$missing) } else { $out.AddRange([string[]]$missing) }
    }
    Set-Content -LiteralPath $File -Value $out -Encoding UTF8
}

# What the window changed in the game's files, written now.
function Save-GameFiles {
    $ini = @{}; $menu = @{}; $ctl = @{}; $menuDefaults = @{}
    foreach ($r in $script:fileRows) {
        $kind, $section, $key, $c, $was = $r
        $v = [string]$c.SelectedItem.Value
        if ($v -eq $was) { continue }
        switch ($kind) {
            'ini' { if (-not $ini.ContainsKey($section)) { $ini[$section] = @{} }; $ini[$section][$key] = $v }
            'menu' {
                $menu[$key] = $v
                $o = $menuCatalog | Where-Object { $_.key -eq $key } | Select-Object -First 1
                $menuDefaults[$key] = $(if ($key -eq 'panel_scale') { '100' } else { [string]$o.values[0].value })
            }
            'controls' { $ctl[$key] = $v }
        }
        $r[4] = $v
    }
    foreach ($b in $script:bindRows) {
        $key, $t, $was = $b
        $v = ($t.Text.Trim() -replace '\s*,\s*', ', ')
        if (-not $v) { $v = 'none' }
        if ($v -ne $was) { $ctl[$key] = $v; $b[2] = $v }
    }
    foreach ($section in $ini.Keys) { Set-KeyLines $gameIni $section $ini[$section] }
    Set-KeyLines $menuIni '' $menu -RemoveDefaults -Defaults $menuDefaults
    if ($ctl.Count -gt 0) {
        # A controls.ini begun from larp's example: a file with a few lines would leave the rest unbound.
        if (-not (Test-Path -LiteralPath $controlsIni) -and (Test-Path -LiteralPath $examplePath)) {
            New-Item -ItemType Directory -Force $gameDir | Out-Null
            Copy-Item -LiteralPath $examplePath -Destination $controlsIni
        }
        # One changed key makes the layout Custom in larp, and Custom fills nothing in: without these lines
        # W / S stop driving and the pilot keys are gone (larp's Classic PC values; the example has them commented out).
        $have = Read-KeyFile $controlsIni
        $needs = [ordered]@{
            keyboard_driving = '1'
            flight_throttle_up = 'W, NUMADD'; flight_throttle_down = 'S, NUMSUBTRACT'; flight_yaw_left = 'A, NUM7'; flight_yaw_right = 'D, NUM9'
            flight_pitch_down = 'NUM8, I'; flight_pitch_up = 'NUM5, K'; flight_roll_left = 'NUM4, J'; flight_roll_right = 'NUM6, L'
            flight_fire = 'SPACE, NUM0'; flight_gear = 'G'
        }
        if (-not $have.ContainsKey('profile') -or $have['profile'] -eq 'classic') {
            $ctl['profile'] = 'custom'
            foreach ($k in $needs.Keys) { if (-not $have.ContainsKey($k)) { $ctl[$k] = $needs[$k] } }
        }
        Set-KeyLines $controlsIni '' $ctl
    }
    if ($script:tkRows) { Save-TrueKeys }
}

$audioItems = @(Item "Windows' default device" '')
try { foreach ($d in [SqAudio]::RenderDevices()) { $audioItems += Item $d[1] $d[0] } } catch { }
# Keys the Play tab sets (by the launcher's own rows): not shown again on the other tabs.
$managedKeys = @('upscaler', 'upscaler_mode', 'frame_rate', 'frame_generation', 'frame_generator', 'reflex', 'resolution')
if ($storyMods) { $managedKeys += 'vignette', 'color_tint' }

# ---- Play
New-Page 'Play'
Add-Section 'Picture'
$console = Add-Choice 'Console version' @((Item 'Xbox Series S (faster)' 'series-s'), (Item 'Xbox Series X (heavier)' 'series-x')) $settings.Console "Which Xbox the game thinks it runs on.`nSeries S: faster.  Series X: more detail, and more work for the card and processor."
$display = Add-Choice 'Window' @((Item 'Full screen (borderless)' 'borderless'), (Item 'Window' 'windowed'), (Item 'Maximized window' 'maximized')) $settings.Display 'How the game sits on your screen. Borderless lets you switch to other programs quickly.'
$resolution = Add-Choice 'Screen size' (@((Item 'Game default' ''), (Item 'Match my monitor' 'match')) + @($SqSizes | ForEach-Object { Item $_.Text $_.Value })) $settings.Resolution "Size of the finished picture. Bigger is sharper and slower; menus and the HUD stay the same size. Taken at the next start.`nUltrawide monitor: Match my monitor fills it without black bars. Keep an upscaler on there."
$upscaler = Add-Choice 'Upscaler' @((Item 'NVIDIA DLSS (recommended)' 'dlss'), (Item 'AMD FSR' 'fsr'), (Item 'Off (built-in)' 'off')) $settings.Upscaler "Draws the game smaller, then enlarges it cleanly for more FPS.`nDLSS: NVIDIA RTX cards.  FSR: any card."
$quality = Add-Choice 'Upscaler quality' @((Item 'Quality (recommended)' 'quality'), (Item 'Ultra quality (sharper)' 'ultraquality'), (Item 'Balanced' 'balanced'), (Item 'Performance' 'performance'), (Item 'Ultra performance' 'ultra'), (Item 'Native / DLAA (heaviest)' 'dlaa')) $settings.Quality4 "How big the game is drawn before enlarging, on each side:`nNative 100%.  Ultra quality 77%.  Quality 67%.  Balanced 58%.  Performance 50%.  Ultra performance 33%.`nThe graphics card is the limit in the city, so this is the strongest FPS setting."
$modelRow = Add-Choice 'DLSS model' @((Item 'Automatic (recommended)' 'auto'), (Item 'M (newest, heaviest)' 'M'), (Item 'L' 'L'), (Item 'K (lighter on RTX 20 / 30)' 'K'), (Item 'NVIDIA default' '0')) $settings.DlssModel "Which DLSS version cleans up the picture. The drawing size stays the same.`nAutomatic: K on RTX 20 and 30, where M costs much more; M on RTX 40 and newer."
$fadesRow = Add-Choice 'Distant objects' @((Item 'Clean switch (default)' '1'), (Item 'Dotted fade (the game''s own)' '0')) $settings.WholeFades "How trees, poles, wires and cars change between their near and far versions. The game fades them through a dot pattern, which DLSS turns into cross hatching.`nClean switch has no dots, but a change can be seen as a quick pop."
$detailRow = Add-Choice 'Texture sharpness' @((Item 'What the game asks for (default)' '1'), (Item 'Softer, as before' '0')) $settings.TextureDetail 'With DLSS or FSR the game asks for sharper textures, and we used to leave that out. Also lets daylight through windows in reflections. If fences or cloth shimmer, choose Softer.'
$slantRow = Add-Choice 'Textures seen at an angle' @((Item 'The game''s own (default)' '0'), (Item 'Sharper' '1')) $settings.SlantedTextures 'Keeps roads, signs and writing on trucks sharp when you see them from the side. Costs a little on the graphics card.'
$sunLeavesRow = Add-Choice 'Tree shadows from the sun' @((Item 'The game''s own (default)' '0'), (Item 'Leaf shapes' '1')) $settings.SunLeaves 'Sunlight comes through the gaps between leaves, instead of each clump casting a solid block. Only does something when ray-traced sun shadows are above low. The first start after a change prepares some shaders again.'
$steadyLightRow = Add-Choice 'Grain in shaded areas' @((Item 'Smoothed (default)' '1'), (Item 'The game''s own' '0')) $settings.SteadyLight 'Smooths the specks in light that is not direct: round moving wheels, on walls, and everywhere at speed. New: fine detail in shade may look a little softer. The first start after a change prepares some shaders again.'
$nightLeavesRow = Add-Choice 'Leaves at night' @((Item 'The game''s own (default)' '0'), (Item 'Steadier light' '1')) $settings.NightLeaves 'Calms the flicker on trees and bushes lit by street lamps. New, so turn it off if light on them looks smeared. The first start after a change prepares some shaders again.'
# Max: the engine's raw reflection rays, offered on cards with the speed and the memory for them (Get-SqMaxRays).
$fgNames = @()
try { $fgNames = @(Get-CimInstance Win32_VideoController -ErrorAction Stop | ForEach-Object { $_.Name }) } catch { }
if ($env:SQ_TEST_GPU) { $fgNames = @($env:SQ_TEST_GPU) }   # scripts/tests: the window as another card sees it
$rrItems = @((Item 'Off (recommended)' 'off'), (Item 'On' 'on'), (Item 'On, raw reflections' 'raw'))
$rrAbout = "An NVIDIA model that cleans up ray traced light and reflections in DLSS's place. Costs frame rate; best with 12 GB or more.`nRaw reflections also turns off the game's own reflection blur: sharper, but it can sparkle. New and little tested. Taken at the next start."
if ((Get-SqMaxRays $fgNames) -or $settings.RayRecon -eq 'max') {
    $rrItems += Item 'Max ray tracing (experimental)' 'max'
    $rrAbout += "`nMax ray tracing: full-size reflections from rays alone, always at Ultra. Heaviest, about 2.5 GB more video memory. Experimental."
}
$rayRecon = Add-Choice 'Ray Reconstruction' $rrItems $settings.RayRecon $rrAbout
Add-Section 'Smoothness'
$governorRow = Add-Choice 'Steady frame rate' @((Item 'Hold 30 fps (recommended)' '30'), (Item 'Hold 25 fps' '25'), (Item 'Off (full detail always)' 'off')) $settings.Governor5 "Trims a little detail only while the game runs slower than this, and gives it back after.`nOrder: tiny objects, then far detail, then a few fewer people and cars."
$fps = Add-Choice 'Frame rate cap' @((Item '30 (most even)' '30'), (Item '40' '40'), (Item '60' '60'), (Item 'Game default (30)' '')) $settings.FrameRate3 "The most frames per second the game may reach.`n30 feels most even. 60 lets quiet places run faster, but the rate moves around more."
# NVIDIA's own frame generation only on the cards it starts on (RTX 40: 2x, RTX 50: up to 4x).
$fgMost = Get-SqDlssFrameGen $fgNames
$fgItems = @(Item 'Off (recommended)' 'off')
if ($fgMost -ge 2) { $fgItems += Item 'NVIDIA DLSS 2x' 'dlss-2x' }
if ($fgMost -ge 4) { $fgItems += (Item 'NVIDIA DLSS 3x' 'dlss-3x'), (Item 'NVIDIA DLSS 4x' 'dlss-4x') }
$fgItems += (Item 'FSR 2x' 'fsr-2x'), (Item 'FSR 3x' 'fsr-3x'), (Item 'MVFG 2x (built-in)' 'mvfg-2x')
$fgAbout = $(if ($fgMost -ge 2) { "`nNVIDIA DLSS is the best-looking kind on your card. It needs Hardware-accelerated GPU scheduling on (Check my PC) and suits a 120 Hz or faster screen." } else { '' })
$framegen = Add-Choice 'Frame generation' $fgItems $settings.FrameGen2 "Adds made-up frames between real ones. Looks smoother, but controls feel slower and edges can ghost.`nBest left off below a steady 30 real FPS.$fgAbout"
$reflex = Add-Choice 'NVIDIA Reflex' @((Item 'On (recommended)' 'on'), (Item 'On + Boost' 'boost'), (Item 'Off' 'off')) $settings.Reflex "Makes controls respond sooner on NVIDIA cards.`nBoost also keeps the card at full speed, using more power."
Add-Section 'City and textures'
$crowdRow = Add-Choice 'Crowds' @((Item '100% (game default)' '1'), (Item '85% (recommended)' '0.85'), (Item '70%' '0.7'), (Item '50%' '0.5')) $settings.Crowd 'How many people are on the streets. Fewer means less work in the city.'
$trafficRow = Add-Choice 'Traffic' @((Item '100% (game default)' '1'), (Item '85% (recommended)' '0.85'), (Item '70%' '0.7'), (Item '50%' '0.5')) $settings.Traffic 'How many moving and parked cars there are. Fewer means less work in the city.'
$streamRow = Add-Choice 'Texture memory' @((Item '6.5 GB (12 GB cards)' '6500'), (Item '5 GB (10 GB cards)' '5000'), (Item '8 GB (16 GB cards)' '8000'), (Item '10 GB (24 GB cards)' '10000'), (Item 'Game default (about 4 GB)' ''), (Item '3 GB (8 GB cards)' '3000')) $settings.StreamBudget2 "Card memory kept for textures. Pick the line that matches your card.`nToo little: blurry roads at speed.  Too much: stutter."
Add-Section 'Sound'
$audio = Add-Choice 'Play sound through' $audioItems $settings.AudioDeviceId 'The speakers or headphones the game uses. Other programs are not changed.'
$volume = New-Object System.Windows.Forms.TrackBar
$volume.Minimum = 0; $volume.Maximum = 100; $volume.TickFrequency = 10; $volume.SmallChange = 1; $volume.LargeChange = 5
$volume.Height = 30; $volume.AutoSize = $false; $volume.BackColor = $pageBack; $volume.TickStyle = 'None'
$v = 100; if ([int]::TryParse([string]$settings.Volume, [ref]$v)) { $volume.Value = [Math]::Max(0, [Math]::Min(100, $v)) }
Add-Row "Volume: $($volume.Value) %" $volume 'How loud the game is. Used at the next start.'
$volume.Width = $colW - $labelW - 5
$volLabel = $script:page.Controls[$script:page.Controls.Count - 2]
$volume.Add_ValueChanged({ $volLabel.Text = "Volume: $($volume.Value) %" })
# (12-24, user: profiles by hardware, under Sound.) The Trainer takes story mode's settings: only here.
$script:hwRows = $null
if ((Split-Path $home_ -Leaf) -eq 'launcher') {
    Add-Section 'Hardware profile' 'A starting point for your PC. Picking a part changes the settings for you; press Save or Play to keep them. Run Check my PC first: these count on everything there being done, such as Resizable BAR.' -Left
    $gpuItems = @(Item 'My own settings' '') + @($SqGpus | ForEach-Object { Item $_.Name $_.Key }) + @(Item 'Not listed (lightest)' 'other')
    $cpuItems = @(Item 'My own settings' '') + @($SqCpus | ForEach-Object { Item $_.Name $_.Key }) + @(Item 'Not listed (lightest)' 'other')
    $gpuPick = Add-Choice 'Graphics card' $gpuItems $settings.GpuPick "Sets picture size, upscaler quality, texture memory and reflections. Tested on an RTX 3080 12 GB; the others are estimates from it.`
Cards slower than an RTX 3080, and AMD or Intel cards, are not recommended. My own settings puts back what you had."
    $cpuPick = Add-Choice 'Processor' $cpuItems $settings.CpuPick "Sets crowds, traffic, game detail and the frame rate cap. Tested on a Ryzen 7 5800X3D and a Ryzen 5 5600X; the others are estimates.`
My own settings puts back what you had."
    $detectButton = New-Object System.Windows.Forms.Button
    $detectButton.Text = 'Detect my hardware'; $detectButton.Width = 210; $detectButton.Height = 29
    Add-Row 'This PC' $detectButton 'Finds your graphics card and processor and picks both lists for you. Done by itself the first time you open the launcher.'
    $script:hwRows = @{ Gpu = $gpuPick; Cpu = $cpuPick }
}
Add-Section 'Controls and FPS counter'
$controls = Add-Choice 'Play with' @((Item 'Automatic' 'auto'), (Item 'Keyboard and mouse' 'mnk'), (Item 'Controller' 'pad')) $settings.Controls 'Automatic follows whichever you touched last.'
$overlay = Add-Choice 'FPS counter' @((Item 'Small' 'mini'), (Item 'Detailed' 'medium'), (Item 'Off' 'off')) $settings.Overlay 'The counter in the corner at the start. F9 changes it in game. Its look is on the HUD tab.'
$keysNote = New-Object System.Windows.Forms.Label
$keysNote.Text = "F10   settings menu`nF9     FPS counter`nF7     first / third person"
$keysNote.ForeColor = $muted; $keysNote.AutoSize = $false; $keysNote.Size = New-Object System.Drawing.Size(210, 52)
Add-Row 'Keys in game' $keysNote

# ---- Picture: the game's [picture] options
if ($storyMods) { New-Page 'Mods'; Add-SqModsPage $settings; New-Page 'Cars'; Add-SqCarsPage $settings }
New-Page 'Picture'
$pic = @($gameOpts.Values | Where-Object { $_.Section -eq 'picture' -and $managedKeys -notcontains $_.Key })
if (-not $pic) {
    Add-Section 'Not read yet' 'Start the game once. It then writes its settings file, and these settings appear.'
} else {
    $groups = [ordered]@{ 'Display' = @(); 'Upscaling and detail' = @(); 'Motion and frames' = @(); 'HUD' = @(); 'Other' = @() }
    foreach ($o in $pic) {
        $g = switch -Regex ($o.Key) {
            'hud|radar|subtitle|language' { 'HUD'; break }
            'blur|frame|sync|latency' { 'Motion and frames'; break }
            'upscal|taa|sharpen|scaling|texture|detail|lod' { 'Upscaling and detail'; break }
            'gamma|exposure|bright|display|resolution|hdr|first_person|fov|stretch' { 'Display'; break }
            default { 'Other' }
        }
        $groups[$g] += $o
    }
    foreach ($g in $groups.Keys) { if ($groups[$g]) { Add-Section $g; foreach ($o in $groups[$g]) { Add-GameOption $o } } }
}

# ---- Quality: the game's [untested] options
New-Page 'Quality'
$fullReflRow = $null
$unt = @($gameOpts.Values | Where-Object { $_.Section -eq 'untested' })
if (-not $unt) {
    Add-Section 'Not read yet' 'Start the game once. It then writes its settings file, and these settings appear.'
} else {
    $groups = [ordered]@{ 'Shadows' = @(); 'Textures and detail' = @(); 'Water, sky and effects' = @(); 'Lighting and reflections' = @(); 'Other' = @(); 'Probably do nothing' = @() }
    foreach ($o in $unt) {
        $g = switch -Regex ($o.Key) {
            '^(desired_fps|graphics_quality_preset|texture_quality|sharpen_intensity)$' { 'Probably do nothing'; break }
            'shadow' { 'Shadows'; break }
            'texture|lod|detail|grass|tree|imposter|fur|hair|distance|cull' { 'Textures and detail'; break }
            'water|wave|cloud|fog|volum|sky|particle|rain' { 'Water, sky and effects'; break }
            'light|reflect|illumination|mirror|ssr|ambient|subsurface' { 'Lighting and reflections'; break }
            default { 'Other' }
        }
        $groups[$g] += $o
    }
    Add-Section 'About this tab' 'The game''s own quality settings. Game default is the Xbox choice. How much each one changes on PC is not fully tested, so change a few at a time.'
    foreach ($g in $groups.Keys) {
        if (-not $groups[$g]) { continue }
        Add-Section $g $(if ($g -eq 'Probably do nothing') { 'No part of the game was found that uses these.' } else { '' })
        if ($g -eq 'Lighting and reflections') { $fullReflRow = Add-Choice 'Full-size reflections' @((Item 'On (default)' '1'), (Item 'Off (the game''s own)' '0')) $settings.FullReflections 'The game works out reflections at half size and stretches them. On does them at full size. Turn it off for more fps.' }
        foreach ($o in $groups[$g]) { Add-GameOption $o }
    }
}

# ---- Controls: larp's menu rows and controls.ini
New-Page 'Controls'
if ($storyMods) { Add-ControlsPicker $settings }
Add-Section 'Controller'
foreach ($k in 'ds_triggers', 'ds_trigger_strength', 'ds_lightbar', 'ds_haptics', 'haptics_gain') { Add-MenuOption $k }
if ($storyMods) { Set-ControlsTop; Enter-ControlsHalf 0 }
Add-Section 'Mouse'
foreach ($k in 'sensitivity', 'invert_y', 'wheel_invert') { Add-MenuOption $k }
Add-Section 'Camera and prompts'
foreach ($k in 'vehicle_auto_center', 'prompts') { Add-MenuOption $k }
$bindGroups = [ordered]@{
    'Movement keys' = @('move_up', 'move_down', 'move_left', 'move_right', 'sprint', 'jump', 'crouch', 'walk', 'cover')
    'Action keys' = @('enter_vehicle', 'interact', 'reload', 'weapon_wheel', 'aim_key', 'shoot_key', 'focus', 'look_behind', 'view')
    'Vehicle keys' = @('handbrake', 'horn', 'radio_wheel', 'headlights')
    'Menu and camera keys' = @('menu', 'pause', 'map', 'confirm', 'cancel', 'dpad_up', 'dpad_down', 'dpad_left', 'dpad_right', 'right_stick_up', 'right_stick_down', 'right_stick_left', 'right_stick_right', 'right_stick_mouse', 'left_stick_drag', 'right_stick_drag')
}
# Each label names its pad button: larp's notes give the game's Default layout as A jump, L3 sprint, B crouch, but the
# user's pad has the classic one (A sprint, X jump, B reload, L3 crouch, R3 look behind), which is what larp's key names say.
$bindNames = @{
    sprint = 'Sprint (A / Cross)'; jump = 'Jump (X / Square)'; crouch = 'Crouch (L3)'; reload = 'Reload (B / Circle)'; interact = 'D-pad right (extra key)'
    weapon_wheel = 'Weapon wheel (LB / L1)'; focus = 'Focus (L3 + R3)'
    move_up = 'Forward'; move_down = 'Back'; move_left = 'Left'; move_right = 'Right'; walk = 'Walk slowly'; cover = 'Take cover (RB / R1)'
    enter_vehicle = 'Interact / car (Y / Triangle)'; aim_key = 'Aim (LT / L2)'; shoot_key = 'Shoot (RT / R2)'; view = 'Change camera (View)'; look_behind = 'Look behind (R3)'
    dpad_up = 'D-pad up'; dpad_down = 'D-pad down'; dpad_left = 'D-pad left'; dpad_right = 'D-pad right'
    right_stick_mouse = 'Right stick by mouse (hold)'; left_stick_drag = 'Left stick by mouse drag'; right_stick_drag = 'Right stick by mouse drag'
}
$firstBind = $true
foreach ($g in $bindGroups.Keys) {
    Add-Section $g $(if ($firstBind) { 'Mouse buttons are MOUSE1 to MOUSE5. Each key presses the controller button in brackets.' } else { '' })
    $firstBind = $false
    foreach ($k in $bindGroups[$g]) {
        $words = $bindNames[$k]
        if (-not $words) { $words = ($k -replace '_key$', '' -replace '_', ' '); $words = $words.Substring(0, 1).ToUpper() + $words.Substring(1) }
        Add-Binding $k $words
    }
}
if ($storyMods) { Exit-ControlsHalf; Enter-ControlsHalf 1; Add-TrueKeysRows; Exit-ControlsHalf; Show-ControlsHalf }

# ---- HUD: larp's panels
New-Page 'HUD'
Add-Section 'FPS counter' 'Turn it on or off on the Play tab, or with F9 in game.'
foreach ($k in 'panel_corner', 'panel_scale', 'panel_opacity', 'panel_color', 'panel_small_detail') { Add-MenuOption $k }
Add-Section 'Log'
Add-MenuOption 'advisor'

# ---- Performance: Squeegeeta's switches, memory and the layer's options
New-Page 'Performance'
Add-Section 'Most useful here'
$gameDetail = Add-Choice 'Game detail' @((Item 'Smart (recommended)' 'smart'), (Item 'Game default' ''), (Item 'Lighter' 'lighter'), (Item 'Lightest' 'lightest')) $settings.GameDetail2 "Smart: simpler water movement and no smoke shadows. Looks nearly the same.`nLighter: also less far detail, grass and hair movement.`nLightest: the least the game can draw and simulate."
$pgoNow = $(if ($settings.Pgo3 -in 'on', 'train') { $settings.Pgo3 } elseif ($settings.Pgo3 -eq '' -and (Test-Path -LiteralPath $pgoData)) { 'on' } else { 'off' })
$pgoRow = Add-Choice 'Tuned build' @((Item 'On (faster)' 'on'), (Item 'Off (quicker updates)' 'off'), (Item 'Record again next time' 'train')) $pgoNow "A version of Squeegeeta built around how you play. After an update it rebuilds for a few minutes.`nRecord again: the next session runs slower while it takes new notes."
Add-Section 'Processor' 'The recommended choices were tested in the city. Change them only to track down a problem.'
$phaseRow = Add-Choice 'Smart job order' @((Item 'On (faster average)' '1'), (Item 'Off (steadier)' '0')) $settings.PhaseScheduler3 "On: starts the longest drawing jobs first and spreads lighting over more cores. Faster on average, but it hitched more when tested.`nOff: the game's own order."
$splitRow = Add-Choice 'Send frames in two halves' @((Item 'Off (recommended)' '0'), (Item 'On' '1')) $settings.SplitSubmit 'The card starts on the first half while the second is prepared. Felt slightly slower to control when tested.'
$thinRow = Add-Choice 'Thin draw recording' @((Item 'Off (recommended)' '0'), (Item 'On (textures flickered)' '1')) $settings.ThinRecording2 'Moves drawing work off the game''s own threads. In testing it flickered and ran slower.'
$recordSide = Add-Choice 'Drawing thread priority' @((Item 'Raised (recommended)' 'priority'), (Item 'Game default' '0'), (Item 'Only count (for logs)' 'report')) $settings.RecordSide 'Lets the threads that prepare the picture go ahead of less urgent work.'
$recordThreadsRow = Add-Choice 'Drawing threads' @((Item '8 (recommended)' '8'), (Item '7' '7'), (Item '6' '6'), (Item '5 (game default)' '5'), (Item 'Test: 8 and 6 in turn' 'alternate'), (Item 'Test: 7 and 8 in turn' 'alternate78')) $settings.RecordThreads2 'How many threads prepare the picture. Try fewer if other programs need the processor. The tests switch once per session.'
$joinWake = Add-Choice 'Wake helper threads early' @((Item 'As needed (recommended)' '1'), (Item 'Off' '0'), (Item 'Wake every helper' 'all'), (Item 'Only count (for logs)' 'report')) $settings.JoinWake 'Wakes sleeping helpers as soon as the main thread needs them.'
$userEvents = Add-Choice 'Fast thread signals' @((Item 'On (recommended)' '1'), (Item 'Off (use Windows)' '0')) $settings.UserEvents 'Threads signal each other without going through Windows each time.'
$quickPolls = Add-Choice 'Fast thread checks' @((Item 'On (recommended)' '1'), (Item 'Off (use Windows)' '0')) $settings.QuickPolls 'Answers simple "is it done yet?" checks directly, where that is safe.'
$signalSpin = Add-Choice 'Wait before sleeping' @((Item 'None (recommended)' '0'), (Item '20 microseconds' '20'), (Item '50 microseconds' '50')) $settings.SignalSpin2 'How long a thread watches for its signal before it sleeps. Longer keeps the processor busier.'
$sleepRow = Add-Choice 'Shorter waiting naps' @((Item 'Off (recommended)' '0'), (Item 'On (no gain measured)' '1'), (Item 'Test: swap every 60 s' 'ab')) $settings.SleepShort2 'Waiting threads check for work every 1 ms instead of 2 ms.'
Add-Section 'Graphics card'
$fedRow = Add-Choice 'Send data straight to card' @((Item 'On (recommended)' 'heap'), (Item 'Everything (slower)' '1'), (Item 'Off (use copy queue)' '0')) $settings.FedDirect3 'Writes the game''s drawing data directly into card memory. Needs Resizable BAR, which Check my PC looks for.'
$copyRow = Add-Choice 'Copy data while drawing' @((Item 'On (recommended)' '1'), (Item 'Off (separate queue)' '0')) $settings.CopyOnGraphics3 'Copies on the same queue as drawing, so the card waits less between the two.'
$rtRow = Add-Choice 'Faster ray tracing' @((Item 'On (recommended)' '1'), (Item 'On for everything' 'all'), (Item 'Off (game default)' '0')) $settings.RtFastTrace2 'Prepares the ray-tracing model of the city so rays run faster. About 2% faster when measured.'
Add-Section 'Graphics driver'
$driverCompile = Add-Choice 'Shader building priority' @((Item 'Low (recommended)' 'low'), (Item 'Normal' 'normal')) $settings.DriverCompile 'Low keeps new shaders from taking processor time away from the game.'
$preuse = Add-Choice 'Prepare shaders early' @((Item 'At the menu (recommended)' 'hold'), (Item 'While playing' 'background'), (Item 'Off' 'off')) $settings.Preuse "Gets shaders ready before you need them, for fewer hitches.`nAt the menu: a longer wait there, smoother play after."
$agilityRow = Add-Choice 'DirectX version' @((Item 'Included (recommended)' '1'), (Item 'From Windows' '0')) $settings.Agility3 'Which DirectX 12 files are used. The included ones are newer.'
Add-Section 'Memory'
# (The streaming pool is the Play tab's "Texture memory", passed at the launch, which goes first.)
Add-MenuOption 'card_budget'
$layer = @($gameOpts.Values | Where-Object { $_.Section -eq 'layer' })
if ($layer) { foreach ($o in $layer) { Add-GameOption $o } }

# ---- Testing
New-Page 'Testing'
# (Beta: the first test run asked for came back as an ordinary Play, January 1. So it starts from this tab too.)
if ((Get-SqVersion $here) -eq 'beta' -and (Read-Settings).TestWanted -eq '1') {
    Add-Section 'Test run' 'Asked to do a test run? This button is all you need. Leave everything else on this page as it is.'
    $testStart = New-Object System.Windows.Forms.Button
    $testStart.Text = 'Start test run'; $testStart.Tag = 'primary'; $testStart.Font = $headFont; $testStart.Width = 210; $testStart.Height = 32
    $testStart.Add_Click({ & $testClick })
    Add-Row 'Play for 10 minutes' $testStart
}
Add-Section 'Version' 'Only this PC switches. Your game saves are shared by all versions.'
$script:sqVersion = Get-SqVersion $here
$versionRow = Add-Choice 'Launcher version' @($script:sqVersions.Keys | ForEach-Object { Item "$($script:sqVersions[$_].Name) ($($script:sqVersions[$_].Branch))" $_ }) $script:sqVersion "Stable: finished updates, for normal play.`nBeta and Alpha: things still being tested. They may break."
$versionButton = New-Object System.Windows.Forms.Button
$versionButton.Text = 'Switch and reload'; $versionButton.Width = 210; $versionButton.Height = 28
$versionButton.Add_Click({
    $script:startupTouched = $true
    if ($script:run) { & $say 'The game is running: switch after it ends.'; return }
    if ($script:sqSetup) { & $say 'The mods are still downloading. Switch when they are done, or press Stop on the Mods tab.'; return }
    if ($versionRow.SelectedItem.Value -eq $script:sqVersion) { & $say "You are on $($script:sqVersions[$script:sqVersion].Name) already. Pick another version first."; return }
    if ($script:startupTimer) { $script:startupTimer.Stop() }
    if ($script:startupFetch) { [void](Complete-SqStartupFetch -Wait) }
    $versionButton.Enabled = $false
    try {
        Save-Settings (Get-Chosen)
        Switch-SqVersion $here $dataRoot $versionRow.SelectedItem.Value $say
        $script:reloadAfter = $true
        $form.Close()
    } catch { & $say $_.Exception.Message; $versionButton.Enabled = $true }
})
Add-Row 'Change version' $versionButton "A test starts with your Stable settings and cars. Back on Stable, those return as they were.`nThe next Play may take a few minutes to build."
Add-Section 'After the game closes'
# (12-17, user: "a setting to not zip logs every close"): off, the game's end only says where the log is; the
# Logs tab makes the ZIP afterwards.
$zipBox = New-Object System.Windows.Forms.CheckBox
$zipBox.Text = 'Ask and make a ZIP'
$zipBox.AutoSize = $true; $zipBox.BackColor = $pageBack
$zipBox.Checked = ($settings.ZipLogs -ne '0')
Add-Row 'Logs' $zipBox 'Ticked: asks how it went, then saves the logs as a ZIP on your desktop. Unticked: use Zip last run on the Logs tab when you want one.'
Add-Section 'Measuring' 'Leave these off to just play.'
$profileBox = Add-Choice 'Processor recording' @((Item 'Off' 'off'), (Item 'During city tests' 'series'), (Item 'Whole session, once' 'rolling'), (Item '15 minutes, once' 'low'), (Item 'First 15 minutes, once' 'full')) $settings.Capture102 "Records what the processor is doing for the logs.`nAll but First 15 minutes save only slow moments (below 26 FPS)."
$cardTimesRow = Add-Choice 'Graphics card timing' @((Item 'Off (recommended)' '0'), (Item 'On (costs about 2%)' '1')) $settings.CardTimes2 'Logs how long the card spends on each kind of work.'
$frameSaveRow = Add-Choice 'Save a frame with F11' @((Item 'Off (recommended)' '0'), (Item 'On (slower game)' '1')) $settings.FrameSave1 "Saves every picture one frame is made of, to find what draws a fault. The game stands still while it saves.`nThe first start builds a second engine and takes several minutes."
$abRow = Add-Choice 'On/off test while playing' @((Item 'Off' '0'), (Item 'Game thread priority' 'titlecap'), (Item 'Detail settings' 'detail3'), (Item 'Ray-traced moving shadows' 'rtshadows'), (Item 'larp PR #424' 'pr424'), (Item 'Drawing threads on 2 cores' 'recordcores'), (Item 'Drawing priority: high / max' 'recordlevel'), (Item 'Drawing priority + sending' 'record+sendprep'), (Item 'Send frames as prepared' 'sendprep'), (Item 'Drawing thread priority' 'record'), (Item 'Wake helper threads' 'join')) $settings.AbTest13 "Switches one thing on and off about every 60 seconds so the log can compare them.`nDetail settings switches particles, decals, car detail, lighting and reflections, each on its own timer."
$paceRow = Add-Choice 'Reflex wait test' @((Item 'Off' 'off'),(Item 'Next start, once' 'once')) $settings.Pace106 'Compares Reflex timing for about two minutes. Needs Reflex on, the city drive test off and frame generation off. Controls may feel different briefly.'
$trialRow = Add-Choice 'Frame generation trial' @((Item 'Off' '0'),(Item 'Next start, once' '1')) $settings.Trial104 'Tries FSR 2x once and logs the real FPS. Needs the upscaler on, the city drive test off and Frame generation off.'
$cityRow = Add-Choice 'City drive test' @((Item 'Off (your own settings)' 'off'), (Item '1 of 4: 7 threads, read on' '1'), (Item '2 of 4: 7 threads, read off' '2'), (Item '3 of 4: 8 threads, read off' '3'), (Item '4 of 4: 8 threads, read on' '4')) $settings.City102 "Four drives that compare Drawing threads and Read each entry once (Experiments tab), and override both.`nMoves on after 5 minutes of play and a normal exit. Drive the same route each time."
Add-Section 'Engine'
$shaderPackRow = Add-Choice 'Shader set' @((Item 'Squeegeeta (recommended)' 'ours'), (Item 'Original larp 1.2.2' 'larp')) $settings.ShaderPack "Which corrected shaders the game uses.`nSqueegeeta: smoother lamp and headlight shadows, faster ray tracing.`nOriginal: the older set, to compare or if the picture breaks."
$engine = Add-Choice 'Engine' @((Item 'Squeegeeta (this one)' 'squeegeeta'), (Item "VODKA $vodkaVersion" 'vodka'), (Item 'GIMZZY V4' 'gimzzy')) $settings.Engine2 'Runs the game with another project''s engine to compare. The others are downloaded, and their download pages may be gone.'

# (12-24: by what they do, not by the batch they came with; the batch is in each one's text.)
New-Page 'Speed tweaks'
function Add-Switch([string]$Label, [string]$Current, [string]$About) { Add-Choice $Label @((Item 'Off' '0'),(Item 'On' '1')) $Current $About }
Add-Section 'About this tab' 'Small speed-ups inside the engine. Everything here is normally On and does not change the picture. If something looks wrong, turn one off at a time.'
Add-Section 'Loading textures'
$rowAsync111 = Add-Switch 'Extra loading helper' $settings.Async111 'Gives unfinished textures to an idle thread. (Batch 111)'
$rowSteal111 = Add-Switch 'Load while waiting' $settings.Steal111 'Works on waiting textures instead of standing by for the first one. (Batch 111)'
$rowDirect111 = Add-Switch 'Read files directly' $settings.Direct111 'Reads plain texture files straight to where they are needed. (Batch 111)'
$rowOnce111 = Add-Switch 'Unpack textures once' $settings.Once111 'Unpacks the sharpest level once and uses it for both processor and card. (Batch 111)'
$rowTail111 = Add-Switch 'Check last texture first' $settings.Tail111 'Looks at the texture just used before searching the whole list. (Batch 111)'
$rowMips110 = Add-Switch 'Reuse texture lists' $settings.Mips110 'Keeps empty lists for the next big load instead of making new ones. (Batch 110)'
$rowIndex109 = Add-Switch 'Index big loads' $settings.Index109 'Uses a quick lookup when more than 64 textures load at once. (Batch 109)'
$rowSet109 = Add-Switch 'Skip duplicates quickly' $settings.Set109 'Finds textures listed twice faster, keeping their order. (Batch 109)'
$Texture105Row = Add-Switch 'Remember texture sizes' $settings.Texture105 'Reuses sizes and offsets after checking that nothing changed. (Batch 105)'
$Mip105Row = Add-Switch 'Compact progress notes' $settings.Mip105 'Tracks finished texture levels with less memory work. (Batch 105)'
Add-Section 'Sending textures to the card'
$rowStream111 = Add-Switch 'Copy without a list' $settings.Stream111 'Writes copy commands straight away, with no temporary list. (Batch 111)'
$rowFold111 = Add-Switch 'Skip replaced copies' $settings.Fold111 'Skips a copy that the very next one overwrites. (Batch 111)'
$rowRetire110 = Add-Switch 'Free uploads in groups' $settings.Retire110 'Releases finished uploads together. (Batch 110)'
$rowUpload109 = Add-Switch 'Reuse upload space' $settings.Upload109 'Keeps working space between uploads. (Batch 109)'
$rowBarrier109 = Add-Switch 'Reuse copy lists' $settings.Barrier109 'Keeps list space between copies. The order of work stays the same. (Batch 109)'
$Upload105Row = Add-Switch 'Plan separate uploads' $settings.Upload105 'Sorts uploads that do not overlap just once. (Batch 105)'
$feedRow = Add-Switch 'Small upload notes' $settings.Feed102 'Avoids a temporary memory request for single uploads. (Batch 102)'
Add-Section 'Preparing draws'
$rowShape111 = Add-Switch 'Reuse the last view' $settings.Shape111 'Checks whether the last view matches before looking it up. (Batch 111)'
$rowRoot110 = Add-Switch 'Index table slots' $settings.Root110 'Quick lookup when a shader uses six or more tables. (Batch 110)'
$rowBytes110 = Add-Switch 'Faster change check' $settings.Bytes110 'Finds changed slots faster. (Batch 110)'
$rowRange109 = Add-Switch 'Check slots in blocks' $settings.Range109 'Checks 32 slots at a time. Needs Keep slot flags on. (Batch 109)'
$reset108Row = Add-Switch 'Reset only used slots' $settings.Reset108 'Clears only the slots that were in use. (Batch 108)'
$record108Row = Add-Switch 'Keep unchanged slots' $settings.Record108 'Leaves slots alone when their contents did not change. (Batch 108)'
$finishRow = Add-Switch 'One table lookup' $settings.Finish107 'Finishes a checked table without looking it up again. (Batch 107)'
$placeRow = Add-Switch 'Place tables directly' $settings.Place107 'Skips extra work when nothing in the table moved. (Batch 107)'
$localRow = Add-Switch 'Small slot map' $settings.Local106 'Tracks the first 64 slots without a full-size map. (Batch 106)'
$Clock105Row = Add-Switch 'Protect recent views' $settings.Clock105 'Stops slow threads from marking a view as older than it is. (Batch 105)'
Add-Section 'Reusing earlier work'
$Layout104Row = Add-Switch 'Reuse table layouts' $settings.Layout104 'Reuses a layout after comparing all of it. (Batch 104)'
$Read104Row = Add-Switch 'Read moved slots once' $settings.Read104 'Takes one reading of a slot that moved. (Batch 104)'
$Srv104Row = Add-Switch 'Reuse view details' $settings.Srv104 'Reuses a view''s description after checking its slot. (Batch 104)'
$Bind104Row = Add-Switch 'Clear less' $settings.Bind104 'Clears only the padding when a shader fills the rest. (Batch 104)'
$carryRow = Add-Switch 'Keep slot flags' $settings.Carry103 'Keeps a slot''s flags when its contents are identical. (Batch 103)'
$deltaRow = Add-Switch 'Track only new reads' $settings.Delta103 'Adds only the reads that are new to a table. (Batch 103)'
$parallelRow = Add-Switch 'Scan with more threads' $settings.Parallel102 'Splits big batches of changed slots over several threads. (Batch 102)'
$stageRow = Add-Switch 'Update tables in one go' $settings.Stage102 'Updates waiting work while it is already visiting the table. (Batch 102)'
Add-Section 'For the logs'
$rowLock110 = Add-Switch 'Log card waiting' $settings.Lock110 'Notes how long threads wait to hand work to the card. (Batch 110)'
$rowProbe109 = Add-Switch 'Log texture loading' $settings.Probe109 'Notes the biggest texture loads and their waits. (Batch 109)'
$Hash104Row = Add-Switch 'Skip repeat statistics' $settings.Hash104 'On leaves out a slow statistic. FPS and other logs still work. (Batch 104)'

New-Page 'Experiments'
Add-Section 'About this tab' 'Unproven ideas, normally Off. They apply at the next Play. If something looks wrong, use Turn all off.'
$resetExperiments = New-Object System.Windows.Forms.Button
$resetExperiments.Text = 'Turn all off'
$resetExperiments.Width = 210; $resetExperiments.Height = 28
$resetExperiments.Add_Click({
    foreach ($row in @($paceRow, $trialRow, $cityRow, $rowHandoff109, $rowMesh109, $entry101Row, $ordered101Row, $mergeRow, $reuseRow, $RetainIndexRow, $CopyMemoRow, $WatchScanRow, $SlotBitsRow, $distanceRow, $JitterCeilRow, $ProfileKeyRow)) {
        $row.SelectedIndex = 0
    }
    $status.Text = 'Experiments and one-time tests are off. Press Save or Play to keep that.'
})
Add-Row 'All experiments' $resetExperiments 'Sets everything on this tab to Off, with the one-time tests on the Testing tab. Speed tweaks are not changed.'
Add-Section 'Picture'
$distanceRow = Add-Choice 'Least draw distance' @((Item 'Off (automatic)' 'off'), (Item '80%' '0.8'), (Item '90%' '0.9')) $settings.DistanceFloor "The least far detail Steady frame rate may leave you with.`nHigher keeps more in the distance, but costs FPS or thins crowds sooner."
$JitterCeilRow = Add-Switch 'Extra DLSS sample' $settings.JitterCeil 'Rounds DLSS''s sample count up. May help thin fences and leaves; may shimmer.'
Add-Section 'Engine'
$entry101Row = Add-Switch 'Read each entry once' $settings.Entry101 'Reuses a number already read. This one is On by default. Turn it off if shapes look wrong.'
$ordered101Row = Add-Switch 'Skip sorting sorted lists' $settings.Ordered101 'Checks whether a list is already in order before sorting it.'
$WatchScanRow = Add-Switch 'Adaptive memory scan' $settings.WatchScan 'Checks each watched area once when many change together.'
$mergeRow = Add-Switch 'One-pass memory scan' $settings.MergeWatch 'Goes through sorted changes once. Use together with Adaptive memory scan.'
$reuseRow = Add-Switch 'Keep slot memory' $settings.ReuseSlots 'Keeps up to 512 KB of working space per heap between frames.'
$RetainIndexRow = Add-Switch 'Keep steady indexes' $settings.RetainIndex 'Keeps the parts of an index that did not change.'
$CopyMemoRow = Add-Switch 'Reuse buffer lookups' $settings.CopyMemo 'Remembers lookups for a short time. Watch for misplaced objects.'
$SlotBitsRow = Add-Switch 'Fast slot sorting' $settings.SlotBits 'Removes repeated slot numbers faster in big updates.'
$rowHandoff109 = Add-Switch 'Wait briefly for a turn' $settings.Handoff109 'Retries for a moment before a thread goes to sleep. (Batch 109)'
$rowMesh109 = Add-Switch 'Drop unused mesh data' $settings.Mesh109 'Leaves out data the next step never reads. May rebuild shaders. (Batch 109)'
$ProfileKeyRow = Add-Switch 'Rebuild on new recording' $settings.ProfileKey 'Rebuilds the Tuned build when its recording changes. Can take several minutes, also when turned off.'

New-Page 'Logs'
Add-Section 'Send the last run' 'Puts the logs of the session you just played in one ZIP on your desktop, for asking for help.'
$zipLast = New-Object System.Windows.Forms.Button
$zipLast.Text = 'Zip last run'; $zipLast.Width = 210; $zipLast.Height = 28
$zipLast.Add_Click({
    # The ZIP of the run that ended last in this window, made now (with the zip box unticked it was not made).
    if ($script:run) { & $say 'The game is running: zip after it ends.'; return }
    if (-not $script:lastRun) { & $say 'No run has ended since this window opened. Choose its play log below.'; return }
    Add-Type -AssemblyName Microsoft.VisualBasic
    $note = [Microsoft.VisualBasic.Interaction]::InputBox('In a line: how did it go? (OK with nothing is fine)', 'Squeegeeta', '')
    & $say 'Zipping the logs...'
    try { $zip = Save-Run $script:lastRun $note; & $say "Logs: $zip (send this ZIP)" } catch { & $say "The logs could not be zipped: $($_.Exception.Message)" }
})
Add-Row 'Last run' $zipLast 'Puts the logs of your last session in one ZIP on your desktop. Works until you close the launcher.'
Add-Section 'Save an older log' 'If the PC restarted or the launcher was closed, pick a play log here to save it as a ZIP on your desktop.'
$recoverButton = New-Object System.Windows.Forms.Button
$recoverButton.Text = 'Choose play log...'
$recoverButton.Width = 210; $recoverButton.Height = 28
$recoverButton.Add_Click({
    $picker = New-Object System.Windows.Forms.OpenFileDialog
    try {
        $picker.InitialDirectory = Join-Path $home_ 'logs'
        $picker.Filter = 'Play logs (play-*.log)|play-*.log'
        if ($picker.ShowDialog() -ne 'OK') { return }
        $source = Get-Item -LiteralPath $picker.FileName -ErrorAction Stop
        if ($source.Name -notmatch '^play-[0-9]{8}-[0-9]{6}\.log$' -or $source.DirectoryName -ne $picker.InitialDirectory) {
            throw 'Choose a play log from the launcher logs folder.'
        }
        $dest = Join-Path ([Environment]::GetFolderPath('Desktop')) ("squeegeeta-$($source.BaseName)-{0:yyyyMMdd-HHmmss}.zip" -f (Get-Date))
        Compress-Archive -LiteralPath $source.FullName -DestinationPath $dest -CompressionLevel Optimal -ErrorAction Stop
        $status.Text = "Saved log only: $dest"
    } catch { $status.Text = "Could not save log: $($_.Exception.Message)" }
    finally { $picker.Dispose() }
})
Add-Row 'Play log' $recoverButton 'Saves only the log you pick. How that session ended is not known.'

# ---- Under the tabs: the buttons and the status line
$status = New-Object System.Windows.Forms.Label
$status.Location = New-Object System.Drawing.Point(16, 52); $status.Size = New-Object System.Drawing.Size(500, 26)
$status.Anchor = 'Left, Right, Bottom'; $status.ForeColor = $muted
$status.Text = $(if ($script:updateNote) { "$($script:updateNote) Pick your settings, then Play." } else { 'Pick your settings, then Play. Point at one to see what it does.' })
$bottom.Controls.Add($status)
# The build this folder holds (2026-12-11, user: show where I am), bottom right.
$versionLabel = New-Object System.Windows.Forms.Label
$versionLabel.AutoSize = $false; $versionLabel.TextAlign = 'MiddleRight'; $versionLabel.ForeColor = $muted; $versionLabel.Font = New-Object System.Drawing.Font('Segoe UI', 8)
$versionLabel.Size = New-Object System.Drawing.Size(360, 32); $versionLabel.Anchor = 'Top, Right'
$versionLabel.Location = New-Object System.Drawing.Point(($form.ClientSize.Width - 376), 46)
try {
    $oldEap = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
    $ver = (& git -C $here log -1 --format='%h|%cd|%s' --date=format:'%b %d %H:%M' 2>$null)
    $ErrorActionPreference = $oldEap
    if ($ver) {
        $hash, $when, $what = $ver -split '\|', 3
        if ($what.Length -gt 48) { $what = $what.Substring(0, 47) + '...' }
        $versionLabel.Text = "$($script:sqVersions[$script:sqVersion].Name) build $hash  ($when)`n$what"
        if ($script:sqVersion -ne 'stable') { $versionLabel.ForeColor = [SqSkin]::Orange }   # a test
        $tips.SetToolTip($versionLabel, "This folder's build: $ver. The ZIP's run.json names the same commit.")
    } else { $versionLabel.Text = 'Build: unknown (no git)' }
} catch { $versionLabel.Text = 'Build: unknown' }
$bottom.Controls.Add($versionLabel)
$say = { param($t) $status.Text = $t; [System.Windows.Forms.Application]::DoEvents() }

function Get-Chosen {
    $s = Read-Settings
    $s.AudioDeviceId = $audio.SelectedItem.Value
    $s.AudioDeviceName = $(if ($audio.SelectedItem.Value) { $audio.SelectedItem.Text } else { '' })
    $s.Volume = [string]$volume.Value
    $s.Engine2 = $engine.SelectedItem.Value
    $s.Agility3 = $agilityRow.SelectedItem.Value
    $s.AbTest13 = $abRow.SelectedItem.Value
    $s.RtFastTrace2 = $rtRow.SelectedItem.Value
    $s.CopyOnGraphics3 = $copyRow.SelectedItem.Value
    $s.FedDirect3 = $fedRow.SelectedItem.Value
    $s.ThinRecording2 = $thinRow.SelectedItem.Value
    $s.Console = $console.SelectedItem.Value
    $s.Display = $display.SelectedItem.Value
    $s.Resolution = $resolution.SelectedItem.Value
    $s.Upscaler = $upscaler.SelectedItem.Value
    if ($script:hwRows) { $s.GpuPick = $script:hwRows.Gpu.SelectedItem.Value; $s.CpuPick = $script:hwRows.Cpu.SelectedItem.Value }
    if (-not $fullReflRow -and $script:hwReflections) { $s.FullReflections = $script:hwReflections }
    $s.Quality4 = $quality.SelectedItem.Value
    $s.FrameRate3 = $fps.SelectedItem.Value
    $s.Controls = $controls.SelectedItem.Value
    $s.FrameGen2 = $framegen.SelectedItem.Value
    $s.Overlay = $overlay.SelectedItem.Value
    $s.Reflex = $reflex.SelectedItem.Value
    $s.DriverCompile = $driverCompile.SelectedItem.Value
    $s.QuickPolls = $quickPolls.SelectedItem.Value
    $s.SignalSpin2 = $signalSpin.SelectedItem.Value
    $s.GameDetail2 = $gameDetail.SelectedItem.Value
    $s.UserEvents = $userEvents.SelectedItem.Value
    $s.Preuse = $preuse.SelectedItem.Value
    $s.DistanceFloor = $distanceRow.SelectedItem.Value
    $s.DlssModel = $modelRow.SelectedItem.Value
    $s.WholeFades = $fadesRow.SelectedItem.Value
    $s.TextureDetail = $detailRow.SelectedItem.Value
    $s.SlantedTextures = $slantRow.SelectedItem.Value
    $s.SunLeaves = $sunLeavesRow.SelectedItem.Value
    $s.SteadyLight = $steadyLightRow.SelectedItem.Value
    $s.NightLeaves = $nightLeavesRow.SelectedItem.Value
    $s.RayRecon = $rayRecon.SelectedItem.Value
    if ($script:modCars) { $s.VisfSolo = $script:sqSession.SelectedItem.Value; $s.RealCars = $script:modCars.SelectedItem.Value; $s.CarPicks = Get-SqCarChoice; $s.RealLogos = $script:modLogos.SelectedItem.Value; foreach ($m in $script:modSwitch.Keys) { $s.$m = $script:modSwitch[$m].SelectedItem.Value }; $s.Vignette = $script:modEdges.SelectedItem.Value; $s.ColorTint = $script:modTint.SelectedItem.Value }
    $s.Entry101 = $entry101Row.SelectedItem.Value
    $s.Ordered101 = $ordered101Row.SelectedItem.Value
    $s.MergeWatch = $mergeRow.SelectedItem.Value
    $s.ReuseSlots = $reuseRow.SelectedItem.Value
    $s.RetainIndex = $RetainIndexRow.SelectedItem.Value
    $s.CopyMemo = $CopyMemoRow.SelectedItem.Value
    $s.WatchScan = $WatchScanRow.SelectedItem.Value
    $s.SlotBits = $SlotBitsRow.SelectedItem.Value
    $s.JitterCeil = $JitterCeilRow.SelectedItem.Value
    $s.ProfileKey = $ProfileKeyRow.SelectedItem.Value
    $s.JoinWake = $joinWake.SelectedItem.Value
    $s.RecordSide = $recordSide.SelectedItem.Value
    if ($fullReflRow) { $s.FullReflections = $fullReflRow.SelectedItem.Value }
    $s.ShaderPack = $shaderPackRow.SelectedItem.Value
    $s.CardTimes2 = $cardTimesRow.SelectedItem.Value
    $s.FrameSave1 = $frameSaveRow.SelectedItem.Value
    $s.StreamBudget2 = $streamRow.SelectedItem.Value
    $s.SleepShort2 = $sleepRow.SelectedItem.Value
    $s.RecordThreads2 = $recordThreadsRow.SelectedItem.Value
    $s.Pgo3 = $pgoRow.SelectedItem.Value
    $s.SplitSubmit = $splitRow.SelectedItem.Value
    $s.PhaseScheduler3 = $phaseRow.SelectedItem.Value
    $s.Governor5 = $governorRow.SelectedItem.Value
    $s.Crowd = $crowdRow.SelectedItem.Value
    $s.Traffic = $trafficRow.SelectedItem.Value
    $s.City102 = $cityRow.SelectedItem.Value
    $s.Parallel102 = $parallelRow.SelectedItem.Value
    $s.Stage102 = $stageRow.SelectedItem.Value
    $s.Async111 = $rowAsync111.SelectedItem.Value
    $s.Steal111 = $rowSteal111.SelectedItem.Value
    $s.Stream111 = $rowStream111.SelectedItem.Value
    $s.Fold111 = $rowFold111.SelectedItem.Value
    $s.Shape111 = $rowShape111.SelectedItem.Value
    $s.Once111 = $rowOnce111.SelectedItem.Value
    $s.Direct111 = $rowDirect111.SelectedItem.Value
    $s.Tail111 = $rowTail111.SelectedItem.Value
    $s.Retire110 = $rowRetire110.SelectedItem.Value
    $s.Mips110 = $rowMips110.SelectedItem.Value
    $s.Root110 = $rowRoot110.SelectedItem.Value
    $s.Bytes110 = $rowBytes110.SelectedItem.Value
    $s.Lock110 = $rowLock110.SelectedItem.Value
    $s.Index109 = $rowIndex109.SelectedItem.Value
    $s.Set109 = $rowSet109.SelectedItem.Value
    $s.Upload109 = $rowUpload109.SelectedItem.Value
    $s.Barrier109 = $rowBarrier109.SelectedItem.Value
    $s.Range109 = $rowRange109.SelectedItem.Value
    $s.Probe109 = $rowProbe109.SelectedItem.Value
    $s.Handoff109 = $rowHandoff109.SelectedItem.Value
    $s.Mesh109 = $rowMesh109.SelectedItem.Value
    $s.Reset108 = $reset108Row.SelectedItem.Value
    $s.Record108 = $record108Row.SelectedItem.Value
    $s.Finish107 = $finishRow.SelectedItem.Value
    $s.Place107 = $placeRow.SelectedItem.Value
    $s.Pace106 = $paceRow.SelectedItem.Value
    $s.Local106 = $localRow.SelectedItem.Value
    $s.Texture105 = $Texture105Row.SelectedItem.Value
    $s.Mip105 = $Mip105Row.SelectedItem.Value
    $s.Upload105 = $Upload105Row.SelectedItem.Value
    $s.Clock105 = $Clock105Row.SelectedItem.Value
    $s.Layout104 = $Layout104Row.SelectedItem.Value
    $s.Read104 = $Read104Row.SelectedItem.Value
    $s.Srv104 = $Srv104Row.SelectedItem.Value
    $s.Bind104 = $Bind104Row.SelectedItem.Value
    $s.Hash104 = $Hash104Row.SelectedItem.Value
    $s.Trial104 = $trialRow.SelectedItem.Value
    $s.Carry103 = $carryRow.SelectedItem.Value
    $s.Delta103 = $deltaRow.SelectedItem.Value
    $s.Feed102 = $feedRow.SelectedItem.Value
    $s.Capture102 = $profileBox.SelectedItem.Value
    $s.Profile = 'False'
    $s.ZipLogs = $(if ($zipBox.Checked) { '1' } else { '0' })
    # The game's files (Picture, Quality, Controls, HUD, memory): written as chosen.
    try { Save-GameFiles } catch { & $say "A game file could not be written: $($_.Exception.Message)" }
    return $s
}

$script:buttonX = 16
# What each button at the foot does, shown as for the settings (user: a button nobody can place goes unused).
$buttonAbout = @{
    'Play' = 'Saves your settings and starts the game. After an update it first builds the new version, which takes a few minutes (10 to 30 the very first time).'
    'Test run' = 'For helping us find problems: play as usual for about 10 minutes, then quit. The launcher measures it and makes the file to send by itself. Your settings stay as they are.'
    'Save' = 'Keeps the settings you picked without starting the game.'
    'Check my PC' = 'Looks for anything missing on this PC: drivers, Resizable BAR, the game folder, build tools. It can fix most of it for you. Use it on a new PC, or when the game does not start.'
    'Update + reload' = 'Gets the newest version and opens this window again. Your settings and saves stay.'
    'Desktop shortcut' = 'Puts the SqueeGTA VI and SqueeGTA VI Trainer shortcuts on your desktop, or repairs them after the launcher''s folder moved.'
    'Copy save from VODKA or LARP' = 'Brings your story save over from VODKA or LARP. It finds their folders or lets you pick one, and backs up your current save first.'
    'Trainer files' = 'Opens the folder with the Trainer''s mods, saves and settings.'
}
$showButton = { $t = $buttonAbout[[string]$this.Text]; if ($t) { $helpName.Text = $this.Text; $helpText.Text = $t } }
function Add-Button([string]$Text, [int]$X, [scriptblock]$Click, [switch]$Primary, [int]$Wide = 112) {
    $b = New-Object System.Windows.Forms.Button
    $b.Text = $Text; if ($Primary) { $b.Tag = 'primary' }
    $b.Size = New-Object System.Drawing.Size($(if ($Primary) { 120 } else { $Wide }), 32)
    $b.Location = New-Object System.Drawing.Point($script:buttonX, 12)
    $script:buttonX += $b.Width + 8
    if ($script:buttonX + 8 -gt $form.ClientSize.Width) { $form.ClientSize = New-Object System.Drawing.Size(($script:buttonX + 8), $form.ClientSize.Height) }
    if ($Primary) { $b.Font = $headFont }
    $b.Add_Click({ $script:startupTouched = $true }); $b.Add_Click($Click); $b.Add_MouseEnter($showButton); $b.Add_Enter($showButton)
    $bottom.Controls.Add($b)
}
$script:run = $null
$script:lastRun = $null
$watch = New-Object System.Windows.Forms.Timer
$watch.Interval = 1000
$watch.Add_Tick({
    if (-not $script:run) { return }
    if ($script:uploadChecks -lt 12 -and $script:run.Env.LARP_FED_DIRECT -eq '1') {
        $script:uploadChecks++
        try {
            $state106 = Get-UploadState $script:run.Log
            if ($state106 -eq 'fallback') {
                $script:uploadWarning = $true
                $status.ForeColor = [SqSkin]::Orange
                $status.Text = 'Direct GPU uploads unavailable. Check Resizable BAR after play.'
                $script:uploadChecks = 12
            } elseif ($state106 -eq 'direct') {
                $script:uploadChecks = 12
                $status.Text = 'Direct GPU uploads active. ' + $status.Text
            }
        } catch { }
    }
    if (-not (Step-Run $script:run)) { return }
    $watch.Stop()
    $r = $script:run; $script:run = $null; $r.Done = $true
    $form.Activate()
    if ($r.Settings.Pgo3 -eq 'train') {
        # (The run's own settings stay 'train' for its ZIP: 12-13, a training run was read as a normal one.)
        if (Complete-PgoTraining $say) { $saved = Read-Settings; $saved.Pgo3 = 'on'; Save-Settings $saved }
    }
    $script:lastRun = $r
    if ($r.Test) {
        if ($storyMods) { Show-SqModState }
        try { Complete-TestRun $r $say } catch { & $say "The ZIP could not be made: $($_.Exception.Message). Log: $($r.Log)" }
        return
    }
    if ($script:uploadWarning -and -not $zipBox.Checked) { & $say 'Direct uploads fell back. Check Resizable BAR in NVIDIA System Information.'; return }
    if (-not $zipBox.Checked -and $r.Env.ContainsKey('LARP_SQ_PACE_COMPARE')) {
        try { & $say (Get-PaceResult $r.Log); return } catch { Write-Warning "Pacing summary unavailable: $_" }
    }
    if ($storyMods) {
        Show-SqModState
        $modsWent = ''; try { $modsWent = Get-SqModResult $r $modsHome $r.Env.LARP_GAME_DIR } catch { }
        if ($modsWent -and -not $zipBox.Checked) { & $say $modsWent; return }
    }
    if (-not $zipBox.Checked) { & $say "The game ended. Logs not zipped (Zip last run on the Logs tab makes the ZIP). Log: $($r.Log)"; return }
    Add-Type -AssemblyName Microsoft.VisualBasic
    $note = [Microsoft.VisualBasic.Interaction]::InputBox(
        'The game ended. In a line: how far did you get, roughly what FPS, anything broken, did the sound go to the right device? (OK with nothing is fine)',
        'Squeegeeta', '')
    & $say 'Zipping the logs...'
    try { $zip = Save-Run $r $note; & $say "Logs: $zip (send this ZIP)" } catch { & $say "The logs could not be zipped: $($_.Exception.Message). Log: $($r.Log)" }
})
$playClick = {
    if ($script:run) { & $say 'The game is already running.'; return }
    if ($script:sqSetup) { & $say 'The mods are still downloading. Play when they are done, or press Stop on the Mods tab.'; return }
    $s = Get-Chosen; Save-Settings $s
    try {
        $script:run = Start-Game $s $say
        $watch.Start()
        $script:uploadChecks = 0
        $script:uploadWarning = $false
        $status.ForeColor = $muted
        if ($script:run.Larp -and $script:run.Env.ContainsKey('LARP_SQ_PACE_COMPARE')) { $paceRow.SelectedIndex = 0 }
        if ($script:run.Larp -and $script:run.Trial104) { $trialRow.SelectedIndex = 0 }
        if ($script:run.Larp -and $script:run.Settings.Capture102 -ne 'series' -and $script:run.Env.ContainsKey('LARP_PROFILE')) { $profileBox.SelectedIndex = 0 }
    } catch {
        & $say "Could not start: $($_.Exception.Message)"
        if ($script:goOn) { & $say 'Updated. Opening again and going on...'; $script:reloadAfter = $true; $form.Close() }
    }
}
$script:testRun = $false
# A test run that is wanted of this PC (`TestWanted` in pc-changes.json): Play asks for it, until one of 8 minutes is done.
$playButton = {
    if (-not $script:run -and (Get-SqVersion $here) -eq 'beta' -and (Read-Settings).TestWanted -eq '1') {
        $a = [System.Windows.Forms.MessageBox]::Show("Can you do a test run now? It helps make the game run better on your PC.`r`n`r`nYes: the game starts and measures itself. Drive around for about 10 minutes, then quit. The file to send is made for you. Small changes in the picture are normal.`r`n`r`nNo: just play, no test.", 'Test run', 'YesNoCancel')
        if ($a -eq 'Cancel') { return }
        if ($a -eq 'Yes') { & $testStartNow; return }
    }
    & $playClick
}
$testStartNow = { $script:testRun = $true; try { & $playClick } finally { $script:testRun = $false } }
Add-Button 'Play' 15 -Primary $playButton
# (Only on Beta: the user does not want it on Stable.)
$testClick = {
    if ($script:run) { & $say 'The game is already running.'; return }
    $go = [System.Windows.Forms.MessageBox]::Show("This starts the game and measures how it runs.`r`n`r`n1. Press OK. The game starts.`r`n2. Drive around as you normally do, for about 10 minutes.`r`n3. Quit the game.`r`n`r`nSmall changes in the picture while you drive are part of the test. Your settings stay as they are.`r`n`r`nThe file to send is then made for you. Keep this launcher open while you play.", 'Test run', 'OKCancel')
    if ($go -ne 'OK') { return }
    & $testStartNow
}
if ((Get-SqVersion $here) -eq 'beta' -and (Read-Settings).TestWanted -eq '1') { Add-Button 'Test run' 125 -Primary $testClick }
Add-Button 'Save' 125 { Save-Settings (Get-Chosen); & $say "Saved to $settingsFile" }

# ---- Check my PC and the hardware profile (2026-12-23, for playing Squeegeeta on another PC). scripts/SetupCheck.ps1.
function Set-ComboValue($Combo, [string]$Value) {
    for ($i = 0; $i -lt $Combo.Items.Count; $i++) {
        if ($Combo.Items[$i].Value -eq $Value) { $Combo.SelectedIndex = $i; return $true }
    }
    return $false
}
function Show-PcCheck {
    $f = New-Object System.Windows.Forms.Form
    $f.Text = 'Check my PC'; $f.StartPosition = 'CenterParent'; $f.Font = $form.Font
    $f.ClientSize = New-Object System.Drawing.Size(860, 520); $f.MinimumSize = New-Object System.Drawing.Size(700, 400)
    $list = New-Object System.Windows.Forms.ListView
    Set-SqWindowSkin $f
    $list.BackColor = [SqSkin]::Page; $list.ForeColor = [SqSkin]::Text; $list.BorderStyle = 'None'; Set-SqBarSkin $list
    $list.OwnerDraw = $true
    $list.Add_DrawItem({ $_.DrawDefault = $true }); $list.Add_DrawSubItem({ $_.DrawDefault = $true })
    $list.Add_DrawColumnHeader({
        $b = New-Object System.Drawing.SolidBrush([SqSkin]::Field)
        $_.Graphics.FillRectangle($b, $_.Bounds); $b.Dispose()
        [System.Windows.Forms.TextRenderer]::DrawText($_.Graphics, $_.Header.Text, $form.Font, $_.Bounds, [SqSkin]::Teal, [System.Windows.Forms.TextFormatFlags]'Left, VerticalCenter')
    })
    $list.View = 'Details'; $list.FullRowSelect = $true; $list.MultiSelect = $false; $list.Dock = 'Fill'
    [void]$list.Columns.Add('Check', 210); [void]$list.Columns.Add('Result', 300); [void]$list.Columns.Add('What to do', 330)
    $tipLabel = New-Object System.Windows.Forms.Label
    $tipLabel.Dock = 'Bottom'; $tipLabel.Height = 44; $tipLabel.Padding = New-Object System.Windows.Forms.Padding(8, 4, 8, 4)
    $buttons = New-Object System.Windows.Forms.FlowLayoutPanel
    $buttons.Dock = 'Bottom'; $buttons.Height = 46; $buttons.Padding = New-Object System.Windows.Forms.Padding(6)
    $f.Controls.Add($list); $f.Controls.Add($tipLabel); $f.Controls.Add($buttons)
    $sayHere = { param($t) $tipLabel.Text = $t; [System.Windows.Forms.Application]::DoEvents() }
    $fill = {
        $tipLabel.Text = 'Checking...'; [System.Windows.Forms.Application]::DoEvents()
        $list.Items.Clear()
        $script:pcChecks = Get-SqChecks $here (Read-Settings)
        foreach ($c in $script:pcChecks) {
            $mark = switch ($c.Status) { 'ok' { 'OK' } 'warn' { 'Warning' } 'fail' { 'Needs fixing' } default { 'Info' } }
            $row = New-Object System.Windows.Forms.ListViewItem($c.Name)
            [void]$row.SubItems.Add("$mark - $($c.Detail)"); [void]$row.SubItems.Add($c.Fix)
            $row.ForeColor = switch ($c.Status) { 'ok' { [SqSkin]::Teal } 'warn' { [SqSkin]::Orange } 'fail' { [Drawing.Color]::FromArgb(255, 112, 128) } default { [SqSkin]::Muted } }
            $row.Tag = $c
            [void]$list.Items.Add($row)
        }
        $bad = @($script:pcChecks | Where-Object { $_.Status -eq 'fail' }).Count
        $tipLabel.Text = $(if ($bad) { "$bad item(s) need fixing. Select one and press Fix selected, or Install missing software." } else { 'Nothing blocks Squeegeeta here. Select a row to see what to do.' })
    }
    $list.Add_SelectedIndexChanged({ if ($list.SelectedItems.Count) { $c = $list.SelectedItems[0].Tag; $tipLabel.Text = "$($c.Name): $(if ($c.Fix) { $c.Fix } else { $c.Detail })" } })
    $addButton = { param($text, $click) $b = New-Object System.Windows.Forms.Button; $b.Text = $text; $b.AutoSize = $true; $b.Height = 30; $b.Add_Click($click); $buttons.Controls.Add($b) }
    & $addButton 'Fix selected' {
        if (-not $list.SelectedItems.Count) { $tipLabel.Text = 'Select a row first.'; return }
        $c = $list.SelectedItems[0].Tag
        if (-not $c.Action) { $tipLabel.Text = "$($c.Name): $(if ($c.Fix) { $c.Fix } else { 'nothing to fix here.' })"; return }
        $why = ''
        try {
            $ok = Invoke-SqFix $c.Action $here (Read-Settings) $sayHere
            if ($ok -and $c.Action -eq 'nvprofile') { $s = Read-Settings; $s.NvProfile1 = '1'; $s.NvProfile2 = '1'; Save-Settings $s }
        } catch { $why = "$($c.Name): $($_.Exception.Message)" }
        & $fill
        if ($why) { $tipLabel.Text = $why }   # (After the new list, which had wiped the reason away.)
    }
    & $addButton 'Install missing software' {
        $todo = @($script:pcChecks | Where-Object { $_.Status -eq 'fail' -and $_.Action -in 'git', 'rust', 'buildtools' })
        if (-not $todo) { $tipLabel.Text = 'Git, Rust and the C++ build tools are all installed.'; return }
        $why = @()
        foreach ($c in $todo) { try { [void](Invoke-SqFix $c.Action $here (Read-Settings) $sayHere) } catch { $why += "$($c.Name): $($_.Exception.Message)" } }
        & $fill
        if ($why) { $tipLabel.Text = $why -join ' ' }
    }
    & $addButton 'Antivirus exceptions' { try { [void](Invoke-SqFix 'antivirus' $here (Read-Settings) $sayHere) } catch { & $sayHere $_.Exception.Message } }
    # (A friend sent this ZIP for the logs: it says first what it is.)
    & $addButton 'Export runtime' {
        $what = "This makes a ZIP for setting up Squeegeeta on ANOTHER PC. It has no logs in it.`r`n`r`nTo send your logs: Logs tab > Zip last run, or Choose play log.`r`n`r`nMake the ZIP for another PC?"
        if ([System.Windows.Forms.MessageBox]::Show($what, 'Not your logs', 'YesNo', 'Warning', 'Button2') -ne 'Yes') { return }
        try { [void](Invoke-SqFix 'runtime-export' $here (Read-Settings) $sayHere) } catch { & $sayHere $_.Exception.Message }
    }
    & $addButton 'Import runtime' { try { [void](Invoke-SqFix 'runtime-import' $here (Read-Settings) $sayHere) } catch { & $sayHere $_.Exception.Message }; & $fill }
    & $addButton 'Copy report' {
        $text = ($script:pcChecks | ForEach-Object { "$($_.Status.ToUpper())`t$($_.Name)`t$($_.Detail)`t$($_.Fix)" }) -join "`r`n"
        [System.Windows.Forms.Clipboard]::SetText($text); $tipLabel.Text = 'The report is on the clipboard.'
    }
    & $addButton 'Check again' { & $fill }
    & $addButton 'Close' { $f.Close() }
    Set-SqSkin $f
    # (The last column takes the width left: the header's end is Windows' own, white.)
    $fit = { $w = $list.ClientSize.Width - $list.Columns[0].Width - $list.Columns[1].Width; if ($w -gt 100) { $list.Columns[2].Width = $w } }
    $list.Add_Resize($fit)
    $f.Add_Shown({ & $fit; & $fill; & $fit })
    [void]$f.ShowDialog($form)
}
# The hardware profile (Play tab): the picked part's values into the window's rows; My own settings puts back what the
# window opened with. Nothing is saved until Save or Play.
if ($script:hwRows) {
    $script:hwTargets = @{
        Console = $console; Resolution = $resolution; Upscaler = $upscaler; Quality4 = $quality; DlssModel = $modelRow
        FrameGen2 = $framegen; Reflex = $reflex; StreamBudget2 = $streamRow; Crowd = $crowdRow; Traffic = $trafficRow
        GameDetail2 = $gameDetail; Governor5 = $governorRow; FrameRate3 = $fps
    }
    if ($fullReflRow) { $script:hwTargets.FullReflections = $fullReflRow }
    $script:hwOwn = @{}
    foreach ($k in $script:hwTargets.Keys) { $script:hwOwn[$k] = [string]$script:hwTargets[$k].SelectedItem.Value }
    $script:hwReflections = ''; $script:hwPc = $null; $script:hwScreen = 0; $script:hwWide = 0
}
function Set-HardwareValues([string]$Part, [string]$Key) {
    if ($Part -eq 'Gpu') {
        if (-not $script:hwScreen) { $script:hwScreen = Get-SqScreenHeight; $script:hwWide = Get-SqScreenWidth }
        $vram = 0; $name = ''
        if ($Key -eq 'other') {
            if (-not $script:hwPc) { $script:hwPc = Get-SqHardware }
            $g = $(if ($script:hwPc.Nvidia.Present) { $script:hwPc.Nvidia } else { $script:hwPc.Gpus | Select-Object -First 1 })
            if ($g) { $vram = $g.VramMB; $name = $g.Name }
        }
        $values = Get-SqGpuValues $Key $script:hwScreen $vram $name $script:hwWide
    } else { $values = Get-SqCpuValues $Key }
    $own = -not $Key
    $changed = 0
    foreach ($k in $values.Keys) {
        $row = $script:hwTargets[$k]
        if (-not $row) { if ($k -eq 'FullReflections') { $script:hwReflections = $(if ($own) { '' } else { $values[$k] }) }; continue }
        $want = $(if ($own) { $script:hwOwn[$k] } else { [string]$values[$k] })
        if ([string]$row.SelectedItem.Value -ne $want -and (Set-ComboValue $row $want)) { $changed++ }
    }
    return $changed
}
function Invoke-HardwareDetect {
    & $say 'Reading this PC...'
    $script:hwPc = Get-SqHardware
    $g = $(if ($script:hwPc.Nvidia.Present) { $script:hwPc.Nvidia } else { $script:hwPc.Gpus | Select-Object -First 1 })
    $gpu = $(if ($g) { Find-SqGpu $g.Name $g.VramMB } else { 'other' })
    $cpu = Find-SqCpu $script:hwPc.Cpu
    $script:hwQuiet = $true
    try {
        [void](Set-ComboValue $script:hwRows.Gpu $gpu); [void](Set-ComboValue $script:hwRows.Cpu $cpu)
        $n = (Set-HardwareValues 'Gpu' $gpu) + (Set-HardwareValues 'Cpu' $cpu)
    } finally { $script:hwQuiet = $false }
    $helpName.Text = 'Your hardware'
    $helpText.Text = "Graphics card: $(if ($g) { "$($g.Name), $([Math]::Round($g.VramMB / 1024)) GB" } else { 'none found' }).  Processor: $($script:hwPc.Cpu).`n" +
        $(if ($gpu -eq 'other') { 'This card is not on the list: slower than an RTX 3080, or not tested. It gets the lightest settings; expect low FPS. ' } else { '' }) +
        $(if ($cpu -eq 'other') { 'This processor is not on the list, so it gets the lighter city settings. ' } else { '' }) +
        'These are starting points: change anything you like.'
    & $say $(if ($n) { "$n setting(s) changed for this PC. Press Save or Play to keep them." } else { 'Your settings already match this PC.' })
}
if ($script:hwRows) {
    $script:hwQuiet = $false
    $hwChanged = {
        if ($script:hwQuiet) { return }
        $part = $(if ([object]::ReferenceEquals($this, $script:hwRows.Gpu)) { 'Gpu' } else { 'Cpu' })
        $n = Set-HardwareValues $part $this.SelectedItem.Value
        & $say $(if (-not $n) { 'Nothing to change: the settings already match.' } elseif ($this.SelectedItem.Value) { "$n setting(s) changed for $($this.SelectedItem.Text). Press Save or Play to keep them." } else { "$n setting(s) put back." })
    }
    $script:hwRows.Gpu.Add_SelectedIndexChanged($hwChanged); $script:hwRows.Cpu.Add_SelectedIndexChanged($hwChanged)
    $detectButton.Add_Click({ try { Invoke-HardwareDetect } catch { & $say "This PC could not be read: $($_.Exception.Message)" } })
}
Add-Button 'Check my PC' 235 { if ($script:run) { & $say 'The game is running: check after it ends.'; return }; Show-PcCheck }
Add-Button 'Update + reload' 455 {
    # The latest from GitHub (what `git pull origin <this version's branch>` did by hand), the settings kept, then this
    # window opened again from the updated script; the game is not started.
    if ($script:run) { & $say 'The game is running: update after it ends.'; return }
    if ($script:startupTimer) { $script:startupTimer.Stop() }
    # A deliberate update may wait for the in-flight fetch, avoiding concurrent Git operations.
    if ($script:startupFetch) { [void](Complete-SqStartupFetch -Wait) }
    Save-Settings (Get-Chosen)
    if (-not (Get-Command git -ErrorAction SilentlyContinue)) { & $say 'git is not installed: no update.'; return }
    & $say 'Updating...'
    $oldEap = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
    try { $out = & git -C $here pull --ff-only origin (Get-SqVersionBranch $here) 2>&1 | ForEach-Object { "$_" }; $code = $LASTEXITCODE }
    finally { $ErrorActionPreference = $oldEap }
    if ($code -ne 0) { & $say "Update failed: $(($out | Select-Object -Last 2) -join ' ')"; return }
    # Opened again below, in this same process, once this window has closed (12-11: a new powershell.exe could die
    # with this one under Windows Terminal).
    $script:reloadAfter = $true
    $form.Close()
}
Add-Button 'Desktop shortcut' 565 -Wide 125 {
    try { [void](Invoke-SqFix 'shortcut' $here (Read-Settings) $say) } catch { & $say "The desktop shortcut could not be made: $($_.Exception.Message)" }
}
Add-Button 'Copy save from VODKA or LARP' 695 -Wide 210 {
    if ($script:run) { & $say 'The game is running: copy a save after it ends.'; return }
    & $say 'Looking for saves of VODKA and LARP...'
    try {
        $found = @(Find-SqSaves $gameDir $home_)
        $from = Select-SqSave $found $form
        if (-not $from) { & $say 'No save was copied.'; return }
        & $say 'Copying the save...'
        $kept = Copy-SqSave $from $gameDir $home_
        & $say $(if ($kept) { 'Save copied. Your old one is in this button''s list if you want it back.' } else { 'Save copied. Press Play.' })
    } catch { & $say "The save was not copied. $($_.Exception.Message)" }
}
if ($firstRun -and $script:hwRows) {
    try { Invoke-HardwareDetect; Save-Settings (Get-Chosen); & $say 'Settings picked for this PC (Play tab, Hardware profile).' } catch { & $say "This PC could not be read: $($_.Exception.Message)" }
}
foreach ($p in $script:layoutPages) { $p.ResumeLayout($true) }
Set-SqSkin $form
# Do not reload out from under someone editing or playing. A late update is offered
# through the existing Update button once the user has interacted with the window.
$script:startupTimer = $null
if ($script:startupFetch) {
    $form.KeyPreview = $true
    $form.Add_KeyDown({ $script:startupTouched = $true })
    $touch = { $script:startupTouched = $true }
    function Register-SqStartupTouch($control) {
        $control.Add_MouseDown($touch); $control.Add_MouseWheel($touch)
        foreach ($child in $control.Controls) { Register-SqStartupTouch $child }
    }
    Register-SqStartupTouch $form
    $script:startupTimer = New-Object System.Windows.Forms.Timer
    $script:startupTimer.Interval = 250
    $script:startupTimer.Add_Tick({
        if (-not (Complete-SqStartupFetch -AllowMerge:(-not $script:startupTouched -and -not $script:run -and -not $script:sqSetup))) { return }
        $script:startupTimer.Stop()
        if ($script:runUpdated) { $script:reloadAfter = $true; $form.Close(); return }
        if (-not $script:run) { $status.Text = $script:updateNote }
    })
    $form.Add_Shown({ $script:startupTimer.Start() })
}
# Opened again by Play or Test run for an update: on with it, nothing to press a second time.
if ($Then) {
    $goTimer = New-Object System.Windows.Forms.Timer; $goTimer.Interval = 400
    $goTimer.Add_Tick({ $goTimer.Stop(); if ($Then -eq 'test') { & $testStartNow } else { & $playClick } })
    $form.Add_Shown({ $goTimer.Start() })
}
[void]$form.ShowDialog()
if ($script:startupTimer) { $script:startupTimer.Stop(); $script:startupTimer.Dispose(); $script:startupTimer = $null }
Stop-SqStartupFetch

# The window was closed while the game still runs: wait for it, then the note and the ZIP all the same.
if ($script:run -and -not $script:run.Done) {
    $watch.Stop()
    while (-not (Step-Run $script:run)) { Start-Sleep -Seconds 1 }
    if ($script:run.Test) { Complete-TestRun $script:run { }; return }
    if ((Read-Settings).ZipLogs -eq '0') { return }
    Add-Type -AssemblyName Microsoft.VisualBasic
    $note = [Microsoft.VisualBasic.Interaction]::InputBox(
        'The game ended. In a line: how far did you get, roughly what FPS, anything broken, did the sound go to the right device? (OK with nothing is fine)',
        'Squeegeeta', '')
    $zip = Save-Run $script:run $note
    [void][System.Windows.Forms.MessageBox]::Show("Logs: $zip", 'Squeegeeta')
}

# Update + reload: the updated script, read anew from disk, in this process (no second check).
if ($script:reloadAfter) {
    # (Only when it is needed: after a switch of version the file there may be from before -Then.)
    if ($script:goOn) { & $PSCommandPath -Updated -Then $script:goOn } else { & $PSCommandPath -Updated }
    exit 0
}
