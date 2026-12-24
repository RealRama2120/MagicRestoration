<#
    MTG Restoration v1 - one-run test harness
    ==========================================
    Double-click TEST-EVERYTHING.cmd. Do not run this file directly unless
    you know why (the .cmd sets the execution policy and STA for you).

    What one run does:
      1. Finds the game, records the PC, the displays, and fingerprints
         (SHA-256) of the original game files BEFORE anything runs.
      2. Runs the launcher's own --diagnose.
      3. Four automatic smoke tests (duel / campaign / deck windowed,
         campaign fullscreen). Each one launches, waits for a window with a
         timeout, takes screenshots, closes what it started, and checks the
         recorded display modes. A game crash or a hang in one is written
         down and the run carries on to the next; a Windows crash, a power
         cut, or this window being closed obviously ends the run where it is.
      4. Optional: you actually play a duel and start a campaign while
         screenshots are taken every 15 seconds (up to 60), then a few
         Y/N questions.
      5. Hashes the whole game folder AGAIN and diffs it file by file, then
         packs one zip on your Desktop if zipping works, and tells you where
         the report folder is if it does not.

    No admin rights are asked for and no software is installed. This script
    itself writes its report folder in %TEMP%, the zip on the Desktop, and -
    only if you say yes when asked - removes the "downloaded from the
    internet" mark from the launcher and DLL. It does not write into the game
    folder or to the registry, and it has no network code. The programs it
    launches do write things, and you should know what: the launcher writes
    logs and its own .ini next to itself, creates a SaveGame folder if one is
    missing, and removes one stale Manalink registry value if it is present;
    the 1997 game writes its own saves, profile and settings, and we do not
    control or fully know every path it may take in parts nobody has reached
    yet. That is what the before/after hashing is for.

    Launcher command line, as actually built (src/launcher.cpp, checked
    2026-12-11; see New-LauncherArgs below - the ONE place to change it):
        MagicRestoration.exe [duel|campaign|deck] [--game <path>]
                             [--mode fullscreen|windowed|native]
                             [--wait|--no-wait] [--yes] [--verbose]
                             [--diagnose] [--setup-shortcut] [--help]
    It is a console program with a menu when given no arguments, --wait is
    already its default, --game is remembered into mtg-restoration.ini, and
    its exit codes are 0 fine / 1 could not start / 3 the game ended badly.
    Because it is a console program, this harness captures its printed
    output to a file for every launch instead of letting a second black
    window sit on top of the screenshots.

    Exit code note: the original magic.exe returns 1 on a perfectly
    normal close. This script knows that and does not call it a crash.
#>

param(
    [string]$GamePath = '',
    [switch]$AutoOnly,
    [switch]$SkipSmoke
)

$ErrorActionPreference = 'Continue'
try { [Console]::Title = 'MTG Restoration - Test Everything' } catch { }

# ---------------------------------------------------------------------------
# Native helpers (window list, display mode, DPI). Compiled in memory by
# PowerShell; no files, no admin.
# ---------------------------------------------------------------------------
$nativeCode = @'
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;
using System.Text;

public class MtgDisplay { public string Name; public bool Primary; public byte[] Mode; }

// One monitor as EnumDisplayMonitors/GetMonitorInfoW report it RIGHT NOW.
public class MtgMonitor {
    public string DeviceName; public bool Primary;
    public int X; public int Y; public int W; public int H;          // bounds
    public int WorkX; public int WorkY; public int WorkW; public int WorkH;
}

public class MtgWin {
    public long Hwnd; public int Pid; public string Title; public string ClassName;
    public int X; public int Y; public int W; public int H; public bool Visible;
}

public static class MtgNative {
    delegate bool EnumProc(IntPtr h, IntPtr l);
    [StructLayout(LayoutKind.Sequential)]
    struct RECT { public int Left; public int Top; public int Right; public int Bottom; }

    [DllImport("user32.dll")] static extern bool EnumWindows(EnumProc cb, IntPtr l);
    delegate bool MonitorEnumProc(IntPtr mon, IntPtr dc, IntPtr rect, IntPtr l);
    [DllImport("user32.dll")] static extern bool EnumDisplayMonitors(IntPtr dc, IntPtr clip, MonitorEnumProc cb, IntPtr l);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern bool GetMonitorInfoW(IntPtr mon, byte[] info);
    [DllImport("user32.dll")] static extern int GetSystemMetrics(int index);
    [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
    [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    static extern int GetWindowTextW(IntPtr h, StringBuilder s, int n);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    static extern int GetClassNameW(IntPtr h, StringBuilder s, int n);
    [DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr h, out RECT r);
    [DllImport("user32.dll")] static extern bool SetForegroundWindow(IntPtr h);
    [DllImport("kernel32.dll")] static extern IntPtr GetConsoleWindow();
    [DllImport("user32.dll")] static extern bool SetProcessDpiAwarenessContext(IntPtr ctx);
    [DllImport("user32.dll")] static extern bool SetProcessDPIAware();
    [DllImport("user32.dll")] static extern uint GetDpiForSystem();
    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    static extern bool EnumDisplaySettingsW(string dev, int mode, byte[] dm);
    [DllImport("user32.dll", CharSet = CharSet.Unicode, EntryPoint = "ChangeDisplaySettingsW")]
    static extern int ChangeDisplaySettingsDm(byte[] dm, uint flags);
    [DllImport("user32.dll", CharSet = CharSet.Unicode, EntryPoint = "ChangeDisplaySettingsW")]
    static extern int ChangeDisplaySettingsNull(IntPtr dm, uint flags);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    static extern bool EnumDisplayDevicesW(string dev, uint i, byte[] dd, uint flags);
    [DllImport("user32.dll", CharSet = CharSet.Unicode, EntryPoint = "ChangeDisplaySettingsExW")]
    static extern int ChangeDisplaySettingsExDm(string dev, byte[] dm, IntPtr hwnd, uint flags, IntPtr p);
    [DllImport("user32.dll", CharSet = CharSet.Unicode, EntryPoint = "ChangeDisplaySettingsExW")]
    static extern int ChangeDisplaySettingsExNull(string dev, IntPtr dm, IntPtr hwnd, uint flags, IntPtr p);

    public static string MakeDpiAware() {
        // Must run before any window/screenshot work, or Windows lies to us
        // about pixel coordinates on a scaled (125%/150%/175%) desktop and
        // every screenshot comes out the wrong size.
        try { if (SetProcessDpiAwarenessContext(new IntPtr(-4))) return "per-monitor-v2"; } catch { }
        try { if (SetProcessDPIAware()) return "system-aware"; } catch { }
        return "unaware (screenshots may be scaled)";
    }
    // Fresh monitor geometry, queried at capture time, NEVER cached.
    // 2026-12-11, test D: the campaign really switched the primary to
    // 1024x768, and the "-screen" screenshot came out 3840x2160 with the
    // game in one corner and black void beside it - because WinForms
    // Screen.PrimaryScreen.Bounds is cached inside the process and does not
    // follow a mode switch, so CopyFromScreen was handed the OLD rectangle
    // over the NEW virtual desktop. EnumDisplayMonitors + GetMonitorInfoW
    // ask Windows each time; there is no cache of ours to go stale.
    // MONITORINFOEXW: cbSize 0, rcMonitor 4/8/12/16, rcWork 20/24/28/32,
    // dwFlags 36 (1 = PRIMARY), szDevice 40 (32 UTF-16 chars). 104 bytes.
    public static List<MtgMonitor> GetMonitorsFresh() {
        List<MtgMonitor> list = new List<MtgMonitor>();
        EnumDisplayMonitors(IntPtr.Zero, IntPtr.Zero,
            delegate(IntPtr mon, IntPtr dc, IntPtr rect, IntPtr l) {
                try {
                    byte[] mi = new byte[104];
                    BitConverter.GetBytes(104).CopyTo(mi, 0);
                    if (!GetMonitorInfoW(mon, mi)) return true;
                    MtgMonitor m = new MtgMonitor();
                    m.X = BitConverter.ToInt32(mi, 4);  m.Y = BitConverter.ToInt32(mi, 8);
                    m.W = BitConverter.ToInt32(mi, 12) - m.X;
                    m.H = BitConverter.ToInt32(mi, 16) - m.Y;
                    m.WorkX = BitConverter.ToInt32(mi, 20); m.WorkY = BitConverter.ToInt32(mi, 24);
                    m.WorkW = BitConverter.ToInt32(mi, 28) - m.WorkX;
                    m.WorkH = BitConverter.ToInt32(mi, 32) - m.WorkY;
                    m.Primary = (BitConverter.ToInt32(mi, 36) & 1) != 0;
                    m.DeviceName = Encoding.Unicode.GetString(mi, 40, 64).TrimEnd('\0');
                    list.Add(m);
                } catch { }
                return true;
            }, IntPtr.Zero);
        return list;
    }
    // Virtual desktop, also fresh (SM_X/Y/CX/CYVIRTUALSCREEN = 76..79).
    // WinForms SystemInformation.VirtualScreen has the same caching problem.
    public static int[] VirtualScreenFresh() {
        return new int[] { GetSystemMetrics(76), GetSystemMetrics(77),
                           GetSystemMetrics(78), GetSystemMetrics(79) };
    }
    public static int SystemDpi() { try { return (int)GetDpiForSystem(); } catch { return 0; } }
    public static void FocusConsole() {
        try { IntPtr h = GetConsoleWindow(); if (h != IntPtr.Zero) SetForegroundWindow(h); } catch { }
    }

    public static List<MtgWin> GetWindows() {
        List<MtgWin> list = new List<MtgWin>();
        EnumWindows(delegate(IntPtr h, IntPtr l) {
            try {
                uint pid; GetWindowThreadProcessId(h, out pid);
                StringBuilder t = new StringBuilder(512);
                StringBuilder c = new StringBuilder(256);
                GetWindowTextW(h, t, t.Capacity);
                GetClassNameW(h, c, c.Capacity);
                RECT r; GetWindowRect(h, out r);
                MtgWin w = new MtgWin();
                w.Hwnd = h.ToInt64(); w.Pid = (int)pid;
                w.Title = t.ToString(); w.ClassName = c.ToString();
                w.X = r.Left; w.Y = r.Top; w.W = r.Right - r.Left; w.H = r.Bottom - r.Top;
                w.Visible = IsWindowVisible(h);
                list.Add(w);
            } catch { }
            return true;
        }, IntPtr.Zero);
        return list;
    }

    // DEVMODEW is 220 bytes; dmSize 68, dmFields 72, dmPosition 76/80,
    // dmDisplayOrientation 84, dmBitsPerPel 168, dmPelsWidth 172,
    // dmPelsHeight 176, dmDisplayFrequency 184. DISPLAY_DEVICEW is 840 bytes;
    // cb 0, DeviceName 4 (64 bytes of UTF-16), StateFlags 324. All offsets and
    // constants verified against the Windows headers, not remembered.
    // What this can and cannot do: it records and re-applies each attached
    // display's resolution, colour depth, refresh rate, position and
    // orientation. It does NOT know about per-monitor scaling percentages,
    // HDR, colour profiles, taskbar placement, or where your windows were -
    // a mode switch can shuffle those and no mode set will un-shuffle them.
    public static byte[] CurrentMode() {
        byte[] dm = new byte[220];
        BitConverter.GetBytes((short)220).CopyTo(dm, 68);
        if (!EnumDisplaySettingsW(null, -1, dm)) return null;   // -1 = current
        return dm;
    }
    public static List<MtgDisplay> GetDisplays() {
        List<MtgDisplay> list = new List<MtgDisplay>();
        for (uint i = 0; i < 64; i++) {
            byte[] dd = new byte[840];
            BitConverter.GetBytes(840).CopyTo(dd, 0);
            if (!EnumDisplayDevicesW(null, i, dd, 0)) break;
            int state = BitConverter.ToInt32(dd, 324);
            if ((state & 0x00000001) == 0) continue;    // ATTACHED_TO_DESKTOP
            string name = Encoding.Unicode.GetString(dd, 4, 64).TrimEnd('\0');
            byte[] dm = new byte[220];
            BitConverter.GetBytes((short)220).CopyTo(dm, 68);
            if (!EnumDisplaySettingsW(name, -1, dm)) continue;
            MtgDisplay d = new MtgDisplay();
            d.Name = name; d.Primary = (state & 0x00000004) != 0; d.Mode = dm;
            list.Add(d);
        }
        return list;
    }
    public static string ModeText(byte[] dm) {
        if (dm == null || dm.Length < 220) return "(unknown)";
        return BitConverter.ToInt32(dm, 172) + "x" + BitConverter.ToInt32(dm, 176)
             + " " + BitConverter.ToInt32(dm, 168) + "bpp "
             + BitConverter.ToInt32(dm, 184) + "Hz at ("
             + BitConverter.ToInt32(dm, 76) + "," + BitConverter.ToInt32(dm, 80) + ")"
             + (BitConverter.ToInt32(dm, 84) != 0 ? " rotated " + BitConverter.ToInt32(dm, 84) : "");
    }
    public static bool SameMode(byte[] a, byte[] b) {
        if (a == null || b == null) return false;
        // position x/y, orientation, depth, width, height, refresh
        int[] offs = new int[] { 76, 80, 84, 168, 172, 176, 184 };
        foreach (int o in offs) if (BitConverter.ToInt32(a, o) != BitConverter.ToInt32(b, o)) return false;
        return true;
    }
    // Stage one display (CDS_NORESET); ApplyDisplays commits the lot at once.
    // Restoring the primary alone leaves a second monitor wherever the
    // 1024x768 switch shoved it, which is why this is all-or-nothing.
    public static int StageDisplay(string name, byte[] saved, bool primary) {
        byte[] dm = (byte[])saved.Clone();
        BitConverter.GetBytes((short)220).CopyTo(dm, 68);
        int fields = 0x00080000 | 0x00100000 | 0x00040000 | 0x00400000 | 0x00000020 | 0x00000080;
        BitConverter.GetBytes(fields).CopyTo(dm, 72);   // W|H|BPP|FREQ|POSITION|ORIENTATION
        uint flags = 0x10000000;                        // CDS_NORESET
        if (primary) flags |= 0x00000010;               // CDS_SET_PRIMARY
        return ChangeDisplaySettingsExDm(name, dm, IntPtr.Zero, flags, IntPtr.Zero);
    }
    public static int ApplyDisplays() {
        return ChangeDisplaySettingsExNull(null, IntPtr.Zero, IntPtr.Zero, 0, IntPtr.Zero);
    }
    // NULL + 0 = "go back to the configuration Windows has saved". The game
    // changes the mode without saving it, so this is a sane last resort - but
    // it is the SAVED configuration, which is not guaranteed to be the one we
    // recorded if the desktop had been changed temporarily beforehand.
    public static int ResetMode() { return ChangeDisplaySettingsNull(IntPtr.Zero, 0); }
}
'@

$script:DpiMode = 'unknown'
try {
    Add-Type -TypeDefinition $nativeCode -Language CSharp -ErrorAction Stop
    $script:DpiMode = [MtgNative]::MakeDpiAware()
} catch {
    Write-Host "WARNING: native helpers failed to compile: $($_.Exception.Message)" -ForegroundColor Yellow
    Write-Host "Screenshots and display-restore may be limited. Continuing anyway." -ForegroundColor Yellow
}
try { Add-Type -AssemblyName System.Drawing, System.Windows.Forms -ErrorAction Stop } catch {
    Write-Host "WARNING: System.Drawing/WinForms unavailable: $($_.Exception.Message)" -ForegroundColor Yellow
}

# ---------------------------------------------------------------------------
# Report folder + logging
# ---------------------------------------------------------------------------
$script:Stamp     = Get-Date -Format 'yyyyMMdd-HHmm'
$script:RunStart  = Get-Date
$script:Report    = Join-Path $env:TEMP ("MTG-Test-Report-" + $script:Stamp)
$script:ShotDir   = Join-Path $script:Report 'screenshots'
$script:LogFile   = Join-Path $script:Report 'harness-log.txt'
$script:AnswerFile= Join-Path $script:Report 'your-answers.txt'
$script:Results   = New-Object System.Collections.ArrayList
$script:ShotCount = 0
foreach ($d in @($script:Report, $script:ShotDir)) {
    try { New-Item -ItemType Directory -Path $d -Force | Out-Null } catch { }
}

function Log {
    param([string]$Text = '', [string]$Color = '')
    $line = ('[{0}] {1}' -f (Get-Date -Format 'HH:mm:ss'), $Text)
    try { Add-Content -LiteralPath $script:LogFile -Value $line -Encoding UTF8 } catch { }
    if ($Color) { Write-Host $Text -ForegroundColor $Color } else { Write-Host $Text }
}
function LogOnly {   # into the report, not onto the screen
    param([string]$Text = '')
    try { Add-Content -LiteralPath $script:LogFile -Value ('[{0}] {1}' -f (Get-Date -Format 'HH:mm:ss'), $Text) -Encoding UTF8 } catch { }
}
function Banner {
    param([string]$Text)
    Log ''
    Log ('=' * 72) 'Cyan'
    Log ("  " + $Text) 'Cyan'
    Log ('=' * 72) 'Cyan'
}
function Save-Text {
    param([string]$Name, $Content)
    try {
        $p = Join-Path $script:Report $Name
        $dir = Split-Path -Parent $p
        if ($dir -and -not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
        $Content | Out-File -LiteralPath $p -Encoding UTF8 -Width 400
    } catch { LogOnly "Save-Text $Name failed: $($_.Exception.Message)" }
}
function Add-Result {
    param([string]$Name, [string]$Verdict, [string]$Detail = '')
    [void]$script:Results.Add([pscustomobject]@{ Test = $Name; Result = $Verdict; Detail = $Detail })
    LogOnly "RESULT | $Name | $Verdict | $Detail"
}

# ---------------------------------------------------------------------------
# Talking to the tester: countdowns you can interrupt, and short questions
# ---------------------------------------------------------------------------
function Read-KeyDuring {
    # Waits $Seconds, showing a countdown. Returns the key pressed
    # (lowercase char, or 'enter'), or $null if time ran out.
    param([int]$Seconds, [string]$What)
    $interactive = $true
    try { if ([Console]::IsInputRedirected) { $interactive = $false } } catch { $interactive = $false }
    $deadline = (Get-Date).AddSeconds($Seconds)
    $lastShown = -1
    while ((Get-Date) -lt $deadline) {
        $left = [int][Math]::Ceiling(($deadline - (Get-Date)).TotalSeconds)
        if ($left -ne $lastShown) {
            $lastShown = $left
            Write-Host ("`r  {0}  ({1}s)   " -f $What, $left) -NoNewline -ForegroundColor DarkGray
        }
        if ($interactive) {
            try {
                if ([Console]::KeyAvailable) {
                    $k = [Console]::ReadKey($true)
                    Write-Host ''
                    if ($k.Key -eq 'Enter') { return 'enter' }
                    if ($k.Key -eq 'Escape') { return 'escape' }
                    return ([string]$k.KeyChar).ToLower()
                }
            } catch { $interactive = $false }
        }
        Start-Sleep -Milliseconds 100
    }
    Write-Host ''
    return $null
}

function Ask-Choice {
    # Ask-Choice "Question?" @('y','n') 'y'  -> returns the letter typed.
    param([string]$Question, [string[]]$Choices, [string]$Default)
    while ($true) {
        $hint = ($Choices | ForEach-Object { if ($_ -eq $Default) { $_.ToUpper() } else { $_ } }) -join '/'
        $a = Read-Host ("  {0} [{1}]" -f $Question, $hint)
        if ([string]::IsNullOrWhiteSpace($a)) { return $Default }
        $a = $a.Trim().ToLower().Substring(0, 1)
        if ($Choices -contains $a) { return $a }
        Write-Host "    Please type one of: $($Choices -join ', ')  (or just press Enter)" -ForegroundColor DarkGray
    }
}

function Ask-Record {
    # Asks, writes question+answer to your-answers.txt, returns the answer.
    param([string]$Section, [string]$Question, [string[]]$Choices = @('y','n','?'), [string]$Default = 'y')
    $a = Ask-Choice $Question $Choices $Default
    $words = @{ 'y' = 'YES'; 'n' = 'NO'; '?' = 'NOT SURE'; 's' = 'SKIPPED' }
    $shown = $a; if ($words.ContainsKey($a)) { $shown = $words[$a] }
    try { Add-Content -LiteralPath $script:AnswerFile -Value ("[{0}] {1}  ->  {2}" -f $Section, $Question, $shown) -Encoding UTF8 } catch { }
    LogOnly "ANSWER [$Section] $Question -> $shown"
    return $a
}

function Ask-FreeText {
    param([string]$Section, [string]$Question)
    $a = Read-Host ("  {0}" -f $Question)
    if ([string]::IsNullOrWhiteSpace($a)) { $a = '(nothing typed)' }
    try { Add-Content -LiteralPath $script:AnswerFile -Value ("[{0}] {1}`r`n        {2}" -f $Section, $Question, $a) -Encoding UTF8 } catch { }
    LogOnly "ANSWER [$Section] $Question -> $a"
    return $a
}

# ---------------------------------------------------------------------------
# Screenshots
# ---------------------------------------------------------------------------
function Save-Bitmap {
    param($Bitmap, [string]$Path)
    if ($Path -match '\.jpg$') {
        $codec = [System.Drawing.Imaging.ImageCodecInfo]::GetImageEncoders() |
                 Where-Object { $_.MimeType -eq 'image/jpeg' } | Select-Object -First 1
        if ($codec) {
            $pars = New-Object System.Drawing.Imaging.EncoderParameters(1)
            $pars.Param[0] = New-Object System.Drawing.Imaging.EncoderParameter(
                [System.Drawing.Imaging.Encoder]::Quality, [long]92)
            $Bitmap.Save($Path, $codec, $pars)
            return
        }
    }
    $Bitmap.Save($Path, [System.Drawing.Imaging.ImageFormat]::Png)
}

function Get-FreshMonitors {
    # Monitors as Windows reports them at THIS moment (EnumDisplayMonitors +
    # GetMonitorInfoW). Deliberately not WinForms Screen.*: those bounds are
    # cached in-process and survived the 2026-12-11 fullscreen mode switch,
    # producing a 3840x2160 "screenshot" of a 1024x768 desktop. Anything
    # that captures or clicks - this harness, and the deep test reusing
    # these functions - must call this at capture time and never keep the
    # answer across a launch. WinForms is only the fallback if the native
    # helpers failed to compile, and the log says so when it is used.
    try {
        $mons = @([MtgNative]::GetMonitorsFresh())
        if ($mons.Count -gt 0) { return $mons }
    } catch { }
    LogOnly 'WARNING: fresh monitor query unavailable; falling back to WinForms Screen (bounds may be STALE across a mode switch)'
    $out = @()
    foreach ($sc in [System.Windows.Forms.Screen]::AllScreens) {
        $out += [pscustomobject]@{
            DeviceName = $sc.DeviceName; Primary = $sc.Primary
            X = $sc.Bounds.X; Y = $sc.Bounds.Y; W = $sc.Bounds.Width; H = $sc.Bounds.Height
            WorkX = $sc.WorkingArea.X; WorkY = $sc.WorkingArea.Y
            WorkW = $sc.WorkingArea.Width; WorkH = $sc.WorkingArea.Height }
    }
    return $out
}

function Get-VirtualScreenRect {
    try {
        $v = [MtgNative]::VirtualScreenFresh()
        if ($v[2] -gt 0 -and $v[3] -gt 0) {
            return [pscustomobject]@{ X = $v[0]; Y = $v[1]; W = $v[2]; H = $v[3] }
        }
    } catch { }
    $w = [System.Windows.Forms.SystemInformation]::VirtualScreen
    return [pscustomobject]@{ X = $w.X; Y = $w.Y; W = $w.Width; H = $w.Height }
}

function Take-Screenshot {
    # -Rect 'x,y,w,h' or $null for "the monitor the game is on, else primary".
    # Full-monitor shots are JPEG (a 4K PNG of a desktop is 10+ MB and we take
    # dozens); window crops are PNG so text and card art stay pixel-exact.
    param([string]$Name, $Rect = $null, [switch]$Png)
    try {
        $x = 0; $y = 0; $w = 0; $h = 0
        if ($Rect) {
            $x = [int]$Rect.X; $y = [int]$Rect.Y; $w = [int]$Rect.W; $h = [int]$Rect.H
            # Clip to the virtual desktop: a window hanging off the edge (which
            # is itself a bug we want to see) must not crash the capture.
            $v = Get-VirtualScreenRect
            if ($x -lt $v.X) { $w -= ($v.X - $x); $x = $v.X }
            if ($y -lt $v.Y) { $h -= ($v.Y - $y); $y = $v.Y }
            if (($x + $w) -gt ($v.X + $v.W)) { $w = $v.X + $v.W - $x }
            if (($y + $h) -gt ($v.Y + $v.H)) { $h = $v.Y + $v.H - $y }
        } else {
            $s = @(Get-FreshMonitors | Where-Object { $_.Primary })[0]
            if (-not $s) { $s = @(Get-FreshMonitors)[0] }
            $x = $s.X; $y = $s.Y; $w = $s.W; $h = $s.H
        }
        if ($w -lt 8 -or $h -lt 8) { LogOnly "screenshot $Name skipped: rect ${w}x${h}"; return $null }
        $bmp = New-Object System.Drawing.Bitmap($w, $h)
        $g = [System.Drawing.Graphics]::FromImage($bmp)
        $g.CopyFromScreen($x, $y, 0, 0, (New-Object System.Drawing.Size($w, $h)))
        $g.Dispose()
        $script:ShotCount++
        $ext = 'jpg'; if ($Png) { $ext = 'png' }
        $safe = ($Name -replace '[^A-Za-z0-9._-]', '_')
        $file = Join-Path $script:ShotDir ('{0:000}-{1}-{2}.{3}' -f $script:ShotCount, (Get-Date -Format 'HHmmss'), $safe, $ext)
        Save-Bitmap $bmp $file
        $bmp.Dispose()
        LogOnly "screenshot $(Split-Path -Leaf $file)  ${w}x${h} at ($x,$y)"
        return $file
    } catch {
        LogOnly "screenshot $Name FAILED: $($_.Exception.Message)"
        return $null
    }
}

function Get-MonitorRectFor {
    # Monitor containing the centre of a window; primary if we have no window.
    # Fresh enumeration every call - see Get-FreshMonitors for the 2026-12-11
    # stale-bounds screenshot this replaces. If the window centre is on no
    # monitor (it can be, briefly, while a mode switch shuffles things), the
    # monitor it overlaps most wins before giving up to the primary.
    param($Win)
    try {
        $mons = @(Get-FreshMonitors)
        if ($mons.Count -eq 0) { return $null }
        if ($Win) {
            $cx = [int]($Win.X + $Win.W / 2); $cy = [int]($Win.Y + $Win.H / 2)
            foreach ($m in $mons) {
                if ($cx -ge $m.X -and $cx -lt ($m.X + $m.W) -and
                    $cy -ge $m.Y -and $cy -lt ($m.Y + $m.H)) {
                    return [pscustomobject]@{ X = $m.X; Y = $m.Y; W = $m.W; H = $m.H }
                }
            }
            $best = $null; $bestArea = 0
            foreach ($m in $mons) {
                $ow = [Math]::Min($Win.X + $Win.W, $m.X + $m.W) - [Math]::Max($Win.X, $m.X)
                $oh = [Math]::Min($Win.Y + $Win.H, $m.Y + $m.H) - [Math]::Max($Win.Y, $m.Y)
                if ($ow -gt 0 -and $oh -gt 0 -and ($ow * $oh) -gt $bestArea) {
                    $bestArea = $ow * $oh; $best = $m
                }
            }
            if ($best) { return [pscustomobject]@{ X = $best.X; Y = $best.Y; W = $best.W; H = $best.H } }
        }
        $p = @($mons | Where-Object { $_.Primary })[0]
        if (-not $p) { $p = $mons[0] }
        return [pscustomobject]@{ X = $p.X; Y = $p.Y; W = $p.W; H = $p.H }
    } catch { return $null }
}

function Take-GameShots {
    # One full-monitor shot (context: scaling, black bars, where it landed)
    # plus one exact crop of the game window itself.
    param([string]$Name, $Win)
    [void](Take-Screenshot -Name ($Name + '-screen') -Rect (Get-MonitorRectFor $Win))
    if ($Win -and $Win.W -ge 100 -and $Win.H -ge 80) {
        [void](Take-Screenshot -Name ($Name + '-window') -Rect $Win -Png)
    }
}

# ---------------------------------------------------------------------------
# Display safety: the campaign really does switch the desktop to 1024x768
# and a crash leaves it there. Record every attached display once, check
# after every test, and try again on the way out.
#
# Honest limits, because "your screen will be put back" is easy to say:
#   * Recorded and re-applied: resolution, colour depth, refresh rate,
#     position and orientation of each display attached at the start.
#   * NOT recorded: per-monitor scaling percentages, HDR, colour profiles,
#     taskbar placement, and where your windows were. Windows shuffles
#     windows on a mode switch and nothing here un-shuffles them.
#   * It can fail: a driver can refuse a mode, a display can be unplugged or
#     asleep, and if this PowerShell window is closed or the process is
#     killed outright, no cleanup code of ours runs at all. The launcher is
#     the first line of defence and does the same job; this is the second.
#     When both fail we say so on screen and print the manual fix.
# ---------------------------------------------------------------------------
$script:HomeDisplays = @()
try { $script:HomeDisplays = @([MtgNative]::GetDisplays()) } catch { }

function Get-ModeText {
    try { return [MtgNative]::ModeText([MtgNative]::CurrentMode()) } catch { return '(unknown)' }
}

function Get-HomeDisplayText {
    if (@($script:HomeDisplays).Count -eq 0) { return '(could not record the displays)' }
    return ((@($script:HomeDisplays) | ForEach-Object {
        "{0} {1}{2}" -f $_.Name, [MtgNative]::ModeText($_.Mode), $(if ($_.Primary) { ' [primary]' } else { '' })
    }) -join ' ; ')
}

function Get-DisplayDifferences {
    # Empty = every recorded display is present and in its recorded mode.
    $diffs = @()
    $now = @()
    try { $now = @([MtgNative]::GetDisplays()) } catch { return @('could not enumerate displays') }
    foreach ($h in @($script:HomeDisplays)) {
        $m = @($now | Where-Object { $_.Name -eq $h.Name }) | Select-Object -First 1
        if (-not $m) { $diffs += "$($h.Name) is no longer attached (was $([MtgNative]::ModeText($h.Mode)))" }
        elseif (-not [MtgNative]::SameMode($m.Mode, $h.Mode)) {
            $diffs += "$($h.Name) is $([MtgNative]::ModeText($m.Mode)), was $([MtgNative]::ModeText($h.Mode))"
        }
    }
    foreach ($n in $now) {
        if (-not (@($script:HomeDisplays) | Where-Object { $_.Name -eq $n.Name })) {
            $diffs += "$($n.Name) appeared during the run ($([MtgNative]::ModeText($n.Mode)))"
        }
    }
    return @($diffs)
}

function Restore-Display {
    param([string]$Why)
    # Returns 'already' (launcher/game left it correct), 'harness' (we had to
    # fix it - a real test finding), 'failed' (still wrong, manual fix
    # printed), or 'unknown' (nothing was recorded to compare against).
    if (@($script:HomeDisplays).Count -eq 0) { return 'unknown' }
    try {
        if (@(Get-DisplayDifferences).Count -eq 0) { return 'already' }
        # Give the launcher a moment - it may be restoring as we look.
        Start-Sleep -Seconds 2
        $diffs = @(Get-DisplayDifferences)
        if ($diffs.Count -eq 0) {
            LogOnly "display: back to the recorded configuration without our help ($Why)"
            return 'already'
        }
        Log '  The displays were not left as we found them:' 'Yellow'
        foreach ($d in $diffs) { Log "    $d" 'Yellow' }
        Log '  Trying to put the recorded modes back...'
        LogOnly "display: NOT restored before harness check ($Why): $($diffs -join ' ; ')"
        foreach ($attempt in 1..2) {
            foreach ($h in @($script:HomeDisplays)) {
                $rc = [MtgNative]::StageDisplay($h.Name, $h.Mode, $h.Primary)
                LogOnly "display: stage $($h.Name) -> $([MtgNative]::ModeText($h.Mode)) returned $rc (attempt $attempt)"
            }
            $rc = [MtgNative]::ApplyDisplays()
            LogOnly "display: apply returned $rc (attempt $attempt)"
            Start-Sleep -Milliseconds 900
            if (@(Get-DisplayDifferences).Count -eq 0) {
                Log '  Recorded display modes are back. (Window positions are another'
                Log '  matter - Windows moves those itself and we cannot undo that.)'
                return 'harness'
            }
        }
        $rc2 = [MtgNative]::ResetMode()
        LogOnly "display: exact restore did not take; asked Windows for its saved configuration, returned $rc2"
        Start-Sleep -Milliseconds 900
        $diffs = @(Get-DisplayDifferences)
        if ($diffs.Count -eq 0) {
            Log "  Windows' saved configuration matched the recorded one. Displays are back."
            return 'harness'
        }
        Log '  !! Could not get the displays back to what we recorded. Still:' 'Red'
        foreach ($d in $diffs) { Log "  !!   $d" 'Red' }
        Log '  !! Fix it by hand: right-click the desktop > Display settings. Set each' 'Red'
        Log '  !! display back to its usual resolution (usually the one marked' 'Red'
        Log '  !! Recommended), drag them into the right order, and check the scaling' 'Red'
        Log ("  !! percentage too. What we recorded at the start: {0}" -f (Get-HomeDisplayText)) 'Red'
        LogOnly "display: FAILED to restore ($Why): $($diffs -join ' ; ')"
        return 'failed'
    } catch {
        LogOnly "Restore-Display threw ($Why): $($_.Exception.Message)"
        Log "  !! The display check itself failed ($($_.Exception.Message))." 'Red'
        Log ("  !! If the screen looks wrong: Display settings. Recorded: {0}" -f (Get-HomeDisplayText)) 'Red'
        return 'failed'
    }
}

# ---------------------------------------------------------------------------
# Processes: a test closes the launcher it started and, for the game, only
# DESCENDANTS OF THAT LAUNCHER as Windows reports parentage.
#
# Deliberately not "anything new called magic.exe". That earlier, obvious
# approach has a nasty edge: if the user (or a shortcut, or another tool) starts
# his own copy of the game while a test is running, a name-based sweep adopts
# it and force-closes it. Parentage does not have that problem. The launcher
# creates the game directly with CreateProcess, the campaign creates FaceMaker,
# the shell creates whatever it hands off to - so the whole family is reachable
# by walking down from the launcher's PID, whatever the executables are called.
# We also keep a handle on the launcher and on every tracked process from the
# moment we first see it, so those PIDs cannot be recycled by Windows into
# some unrelated program while we are still holding them.
#
# Game-named processes that are NOT descendants are noted in the log and left
# strictly alone. The one exception to all of this is the copy that was
# already running before the tests, which is only closed if the tester says yes,
# and then only the exact PIDs that were listed to him.
#
# Known gap, stated rather than hidden: a descendant that is created and
# orphaned entirely between two polls (half a second in a smoke test, two
# seconds while playing) could be missed. In practice the launcher waits for
# the game, so the game itself is always there to be found.
# ---------------------------------------------------------------------------
$script:GameNames = @('magic', 'shandalar', 'deck', 'facemaker', 'manalink', 'tutorial')
$script:MySession = $null
try { $script:MySession = (Get-Process -Id $PID).SessionId } catch { }

function Get-GameProcesses {
    # This logon session only: another user's game is none of our business,
    # and we could not close it without admin rights anyway.
    $found = @()
    foreach ($n in $script:GameNames) {
        try {
            $found += @(Get-Process -Name $n -ErrorAction SilentlyContinue |
                        Where-Object { $null -eq $script:MySession -or $_.SessionId -eq $script:MySession })
        } catch { }
    }
    return @($found)
}

function Get-GamePids { return @(@(Get-GameProcesses) | ForEach-Object { $_.Id } | Select-Object -Unique) }

function Update-Tracked {
    # $T: Before (int[], for the log only), Pids (pid -> Process), Launcher
    param($T)
    if (-not $T.ContainsKey('Noted')) { $T.Noted = @{} }
    if (-not $T.Launcher) { return }
    # Walk down from the launcher, repeatedly, so grandchildren found in this
    # pass get their own children looked for in the same pass.
    foreach ($pass in 1..4) {
        $added = 0
        $parents = @($T.Launcher.Id) + @($T.Pids.Keys)
        foreach ($pp in ($parents | Select-Object -Unique)) {
            $kids = @()
            try { $kids = @(Get-CimInstance Win32_Process -Filter "ParentProcessId=$pp" -ErrorAction SilentlyContinue) } catch { }
            foreach ($k in $kids) {
                $id = [int]$k.ProcessId
                if ($T.Pids.ContainsKey($id)) { continue }
                if ($k.Name -match '^(conhost|cmd|powershell|WerFault|dw20|wermgr|csrss)\.exe$') { continue }
                try {
                    $proc = Get-Process -Id $id -ErrorAction SilentlyContinue
                    if (-not $proc) { continue }
                    $null = $proc.Handle   # hold it: exit code later, and no PID recycling
                    $T.Pids[$id] = $proc
                    $added++
                    $path = ''; try { $path = $proc.Path } catch { }
                    LogOnly "  tracking descendant: $($proc.ProcessName).exe pid=$id (parent $pp) $path"
                } catch { }
            }
        }
        if ($added -eq 0) { break }
    }
    # Anything game-shaped that we did not start: evidence, not a target.
    foreach ($g in @(Get-GameProcesses)) {
        if (-not $T.Pids.ContainsKey([int]$g.Id) -and -not $T.Noted.ContainsKey([int]$g.Id)) {
            $T.Noted[[int]$g.Id] = $true
            $when = $(if ($T.Before -contains $g.Id) { 'was already running' } else { 'appeared during this test, but not from our launcher' })
            LogOnly "  NOT OURS, left alone: $($g.ProcessName).exe pid=$($g.Id) - $when"
        }
    }
}
function Get-AliveTracked {
    param($T)
    $alive = @()
    foreach ($id in @($T.Pids.Keys)) {
        try { $T.Pids[$id].Refresh(); if (-not $T.Pids[$id].HasExited) { $alive += $T.Pids[$id] } }
        catch { }
    }
    return @($alive)
}

function Format-ExitCode {
    param($Code, [string]$Name = '')
    if ($null -eq $Code) { return 'exit code unknown' }
    $hex = '0x{0:X8}' -f ([int64]$Code -band 4294967295)
    $known = @{
        '0xC0000005' = 'ACCESS VIOLATION (crash)'
        '0xC0000094' = 'INTEGER DIVIDE BY ZERO (the old FaceMaker DPI crash)'
        '0xC0000135' = 'DLL NOT FOUND'
        '0xC0000139' = 'DLL ENTRY POINT NOT FOUND'
        '0xC000007B' = 'INVALID IMAGE FORMAT (32/64-bit mix-up?)'
        '0xC0000142' = 'DLL INITIALIZATION FAILED'
        '0x80000003' = 'BREAKPOINT'
        '0xE06D7363' = 'unhandled C++ exception'
    }
    if ($known.ContainsKey($hex)) { return "exit $Code ($hex) = $($known[$hex])" }
    if ($Name -eq 'launcher') {
        if ($Code -eq 0) { return 'exit 0 (launcher: all fine)' }
        if ($Code -eq 1) { return 'exit 1 (launcher: could not start the game / bad usage)' }
        if ($Code -eq 3) { return 'exit 3 (launcher: the GAME ended abnormally - its own code is above and in the log)' }
    }
    if ($Code -eq 1 -and $Name -match 'magic') { return 'exit 1 (NORMAL for magic.exe - not a crash)' }
    if ($Code -eq 0) { return 'exit 0' }
    if ($Code -eq 1) { return 'exit 1' }
    return "exit $Code ($hex)"
}

function Get-ExitReport {
    param($T)
    $lines = @()
    foreach ($id in @($T.Pids.Keys)) {
        $p = $T.Pids[$id]
        try {
            $p.Refresh()
            if ($p.HasExited) { $lines += ("{0}.exe pid={1}: {2}" -f $p.ProcessName, $id, (Format-ExitCode $p.ExitCode $p.ProcessName)) }
            else { $lines += ("{0}.exe pid={1}: still running" -f $p.ProcessName, $id) }
        } catch { $lines += ("pid={0}: could not read exit state" -f $id) }
    }
    if ($T.Launcher) {
        try {
            $T.Launcher.Refresh()
            if ($T.Launcher.HasExited) { $lines += ("MagicRestoration.exe pid={0}: {1}" -f $T.Launcher.Id, (Format-ExitCode $T.Launcher.ExitCode 'launcher')) }
            else { $lines += ("MagicRestoration.exe pid={0}: still running" -f $T.Launcher.Id) }
        } catch { }
    }
    if ($lines.Count -eq 0) { $lines = @('(no game process was ever seen)') }
    return @($lines)
}

function Get-WindowsFor {
    param([int[]]$Pids, [switch]$VisibleOnly)
    if (-not $Pids -or $Pids.Count -eq 0) { return @() }
    try {
        $all = @([MtgNative]::GetWindows())
        $mine = @($all | Where-Object { $Pids -contains $_.Pid })
        if ($VisibleOnly) { $mine = @($mine | Where-Object { $_.Visible -and $_.W -gt 0 -and $_.H -gt 0 }) }
        return @($mine)
    } catch { return @() }
}

function Format-Windows {
    param($Wins)
    if (-not $Wins -or @($Wins).Count -eq 0) { return @('    (no windows)') }
    $out = @()
    foreach ($w in @($Wins)) {
        $out += ('    pid={0} {1} "{2}" class=[{3}] {4}x{5} at ({6},{7}) hwnd=0x{8:X}' -f `
            $w.Pid, $(if ($w.Visible) { 'VISIBLE' } else { 'hidden ' }), $w.Title, $w.ClassName,
            $w.W, $w.H, $w.X, $w.Y, $w.Hwnd)
    }
    return @($out)
}

function Get-BiggestWindow {
    param($Wins)
    $vis = @(@($Wins) | Where-Object { $_.Visible -and $_.W -ge 200 -and $_.H -ge 150 })
    if ($vis.Count -eq 0) { return $null }
    return ($vis | Sort-Object { $_.W * $_.H } -Descending | Select-Object -First 1)
}

function Stop-Tracked {
    # Polite first (the same as clicking the X), screenshot whatever dialog
    # that produces - a "save your game?" box is useful evidence - then, only
    # after a countdown you can interrupt, force-close the processes we started.
    param($T, [string]$Tag, [switch]$NoPrompt)
    $alive = @(Get-AliveTracked $T)
    if ($alive.Count -gt 0) {
        Log "  Closing the game the polite way (same as clicking the X)..."
        foreach ($p in $alive) {
            try { $p.Refresh(); $ok = $p.CloseMainWindow(); LogOnly "  CloseMainWindow $($p.ProcessName) pid=$($p.Id) -> $ok" } catch { }
        }
        $deadline = (Get-Date).AddSeconds(8)
        while ((Get-Date) -lt $deadline -and @(Get-AliveTracked $T).Count -gt 0) { Start-Sleep -Milliseconds 400 }
    }
    $alive = @(Get-AliveTracked $T)
    if ($alive.Count -gt 0) {
        $wins = Get-WindowsFor -Pids @($alive | ForEach-Object { $_.Id })
        Log '  It is still open - probably asking something. Photographing it, then:'
        Take-GameShots -Name ($Tag + '-after-close-request') -Win (Get-BiggestWindow $wins)
        foreach ($l in (Format-Windows $wins)) { LogOnly $l }
        if (-not $NoPrompt) {
            $k = Read-KeyDuring 15 'Press W to wait 30s more (answer it yourself), K to force-close now, or do nothing'
            if ($k -eq 'w') {
                Log '  Waiting 30 seconds for you...'
                $deadline = (Get-Date).AddSeconds(30)
                while ((Get-Date) -lt $deadline -and @(Get-AliveTracked $T).Count -gt 0) { Start-Sleep -Milliseconds 500 }
            }
        }
        $alive = @(Get-AliveTracked $T)
        foreach ($p in $alive) {
            Log ("  Force-closing {0}.exe (pid {1}) - a descendant of the launcher this test started." -f $p.ProcessName, $p.Id) 'Yellow'
            try { Stop-Process -Id $p.Id -Force -ErrorAction SilentlyContinue } catch { }
        }
        Start-Sleep -Milliseconds 700
    }
    if ($T.Launcher) {
        try {
            $T.Launcher.Refresh()
            if (-not $T.Launcher.HasExited) {
                $deadline = (Get-Date).AddSeconds(10)
                while ((Get-Date) -lt $deadline) {
                    $T.Launcher.Refresh(); if ($T.Launcher.HasExited) { break }
                    Start-Sleep -Milliseconds 400
                }
                $T.Launcher.Refresh()
                if (-not $T.Launcher.HasExited) {
                    Log '  The launcher itself is still sitting there after the game closed - closing it too (noted in the report).' 'Yellow'
                    LogOnly '  FINDING: launcher did not exit within 10s of the game closing'
                    try { Stop-Process -Id $T.Launcher.Id -Force -ErrorAction SilentlyContinue } catch { }
                }
            }
        } catch { }
    }
}

# ---------------------------------------------------------------------------
# The launcher command line. THE ONE PLACE TO CHANGE if the real CLI differs.
# ---------------------------------------------------------------------------
function New-LauncherArgs {
    param([string]$What, [string]$Mode = '', [switch]$Wait)
    $a = @()
    if ($What -in @('duel', 'campaign', 'deck')) { $a += $What }
    elseif ($What -eq 'diagnose') { $a += '--diagnose' }
    elseif ($What -eq 'help') { return @('--help') }
    $a += '--game'; $a += $script:GameDir
    if ($Mode) { $a += '--mode'; $a += $Mode }
    if ($Wait) { $a += '--wait' }
    $a += '--yes'       # never stop to ask a question in a window nobody can see
    $a += '--verbose'   # the whole point of this run is the logs
    return @($a)
}

function Quote-Args {
    # Start-Process joins ArgumentList with plain spaces, so a path with a
    # space in it must arrive already quoted. (Ours should not have spaces -
    # the 1997 engine may not cope - but the harness must not be the thing
    # that breaks.)
    param([string[]]$ArgList)   # NOT $Args: that is a reserved automatic variable
    $out = @()
    foreach ($a in $ArgList) {
        if ($a -match '[\s"]' -and $a -notmatch '^".*"$') { $out += ('"' + ($a -replace '"', '\"') + '"') }
        else { $out += $a }
    }
    return @($out)
}

function Start-Launcher {
    param([string[]]$ArgList, [string]$Tag)
    LogOnly "  RUN: `"$script:Launcher`" $($ArgList -join ' ')"
    $sp = @{
        FilePath         = $script:Launcher
        ArgumentList     = (Quote-Args $ArgList)
        WorkingDirectory = $script:LauncherDir
        PassThru         = $true
        ErrorAction      = 'Stop'
    }
    # Console program: capture what it prints, show no extra window. The game
    # is a GUI program started with handle inheritance OFF, so it neither
    # sees nor is affected by this redirection.
    $sp.RedirectStandardOutput = (Join-Path $script:Report "$Tag-launcher-output.txt")
    $sp.RedirectStandardError  = (Join-Path $script:Report "$Tag-launcher-errors.txt")
    $sp.NoNewWindow = $true
    $p = Start-Process @sp
    try { $null = $p.Handle } catch { }
    return $p
}

function Show-LauncherOutput {
    # What the launcher said, on screen and in the log. Its own plain-English
    # verdict ("closed again almost immediately...", "ended abnormally...") is
    # often the clearest line of the whole test, and the tester should not have to
    # open a zip to read it.
    param([string]$Tag, [int]$MaxLines = 12)
    foreach ($suffix in @('launcher-output', 'launcher-errors')) {
        $p = Join-Path $script:Report "$Tag-$suffix.txt"
        if (-not (Test-Path -LiteralPath $p)) { continue }
        $txt = ''
        try { $txt = (Get-Content -LiteralPath $p -Raw -ErrorAction SilentlyContinue) } catch { }
        if (-not $txt -or -not $txt.Trim()) { continue }
        LogOnly "--- $Tag $suffix ---"
        LogOnly $txt
        $lines = @($txt -split "`r?`n" | Where-Object { $_.Trim() })
        foreach ($l in @($lines | Select-Object -Last $MaxLines)) {
            Write-Host ("    | " + $l) -ForegroundColor DarkGray
        }
    }
}

function Invoke-LauncherBrief {
    # --help / --diagnose: run it, capture what it prints, time it out rather
    # than hang the run on it, and clean up if it surprises us by launching
    # the game. (Only its own descendants, as everywhere else.)
    param([string]$What, [int]$TimeoutSec)
    $T = @{ Before = @(Get-GamePids); Pids = @{}; Launcher = $null }
    try {
        $T.Launcher = Start-Launcher -ArgList (New-LauncherArgs -What $What) -Tag $What
    } catch {
        Log "  Could not start the launcher for --${What}: $($_.Exception.Message)" 'Red'
        Log '  (If that mentions a virus or "operation did not complete", Defender' 'Yellow'
        Log '   probably ate it - see the README, "Windows says it is dangerous".)' 'Yellow'
        Add-Result "Launcher --$What" 'COULD NOT START' $_.Exception.Message
        return
    }
    $deadline = (Get-Date).AddSeconds($TimeoutSec)
    $timedOut = $false
    while ($true) {
        $T.Launcher.Refresh()
        if ($T.Launcher.HasExited) { break }
        if ((Get-Date) -gt $deadline) { $timedOut = $true; break }
        Start-Sleep -Milliseconds 400
    }
    Update-Tracked $T
    if ($timedOut) {
        Log "  --$What was still running after ${TimeoutSec}s (a dialog box?). Photographing it and closing it." 'Yellow'
        [void](Take-Screenshot -Name "$What-still-running")
        $wins = Get-WindowsFor -Pids @($T.Launcher.Id)
        foreach ($l in (Format-Windows $wins)) { LogOnly $l }
        try { $T.Launcher.CloseMainWindow() | Out-Null } catch { }
        Start-Sleep -Seconds 2
        try { $T.Launcher.Refresh(); if (-not $T.Launcher.HasExited) { Stop-Process -Id $T.Launcher.Id -Force -ErrorAction SilentlyContinue } } catch { }
    }
    if (@(Get-AliveTracked $T).Count -gt 0) {
        Log "  Note: --$What actually launched the game. Closing that copy." 'Yellow'
        LogOnly "  FINDING: --$What launched game processes"
        Stop-Tracked -T $T -Tag $What -NoPrompt
    }
    [void](Restore-Display "--$What")
    foreach ($f in @("$What-launcher-output.txt", "$What-launcher-errors.txt")) {
        $p = Join-Path $script:Report $f
        if (Test-Path -LiteralPath $p) {
            $txt = ''
            try { $txt = (Get-Content -LiteralPath $p -Raw -ErrorAction SilentlyContinue) } catch { }
            if ($txt) {
                LogOnly "--- $f ---"; LogOnly $txt
                $shown = @($txt -split "`r?`n" | Where-Object { $_.Trim() } | Select-Object -First 25)
                foreach ($l in $shown) { Write-Host ("    | " + $l) -ForegroundColor DarkGray }
                if (@($txt -split "`r?`n").Count -gt 25) { Write-Host '    | ... (the rest is in the report)' -ForegroundColor DarkGray }
            } else { LogOnly "$f was empty (GUI program, or it logs to a file instead)" }
        }
    }
    $code = $null; try { $T.Launcher.Refresh(); if ($T.Launcher.HasExited) { $code = $T.Launcher.ExitCode } } catch { }
    if ($timedOut) { Add-Result "Launcher --$What" 'TIMED OUT' "still running after ${TimeoutSec}s" }
    else { Add-Result "Launcher --$What" 'RAN' (Format-ExitCode $code 'launcher') }
}

# ---------------------------------------------------------------------------
# Finding things
# ---------------------------------------------------------------------------
function Test-GameDir {
    # A real game folder has magic.exe AND shandalar.exe in it. Accepts the
    # root too (C:\Magic) and steps into Program\ for you.
    param([string]$Path)
    if ([string]::IsNullOrWhiteSpace($Path)) { return $null }
    $Path = $Path.Trim().Trim('"').TrimEnd('\')
    foreach ($cand in @($Path, (Join-Path $Path 'Program'))) {
        try {
            if ((Test-Path -LiteralPath (Join-Path $cand 'magic.exe')) -and
                (Test-Path -LiteralPath (Join-Path $cand 'shandalar.exe'))) { return $cand }
        } catch { }
    }
    return $null
}

function Read-IniGamePath {
    param([string]$IniPath)
    if (-not (Test-Path -LiteralPath $IniPath)) { return $null }
    $section = ''
    try {
        foreach ($line in (Get-Content -LiteralPath $IniPath -ErrorAction SilentlyContinue)) {
            $l = $line.Trim()
            if ($l -match '^\[(.+)\]$') { $section = $Matches[1].Trim().ToLower(); continue }
            if ($l -match '^[;#]') { continue }
            if ($section -eq 'game' -and $l -match '^path\s*=\s*(.+)$') { return $Matches[1].Trim() }
        }
    } catch { }
    return $null
}

function Find-Launcher {
    # harness\ may sit next to the exe or one folder below it, depending how
    # the zip was packed. Look in both, then ask.
    $here = $PSScriptRoot
    if (-not $here) { $here = (Get-Location).Path }
    $cands = @($here, (Split-Path -Parent $here), (Join-Path $here 'bin'),
               (Join-Path (Split-Path -Parent $here) 'bin'),
               (Join-Path (Split-Path -Parent $here) 'build'),
               (Join-Path (Split-Path -Parent $here) 'dist'))
    foreach ($c in $cands) {
        if ($c -and (Test-Path -LiteralPath (Join-Path $c 'MagicRestoration.exe'))) {
            return (Join-Path $c 'MagicRestoration.exe')
        }
    }
    # Last resort: a shallow search of the folder above us.
    try {
        $found = Get-ChildItem -LiteralPath (Split-Path -Parent $here) -Filter 'MagicRestoration.exe' `
                     -Recurse -Depth 3 -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($found) { return $found.FullName }
    } catch { }
    return $null
}

function Pick-Folder {
    param([string]$Description)
    try {
        $d = New-Object System.Windows.Forms.FolderBrowserDialog
        $d.Description = $Description
        $d.ShowNewFolderButton = $false
        # Topmost owner, or the dialog can open BEHIND the console.
        $owner = New-Object System.Windows.Forms.Form
        $owner.TopMost = $true; $owner.Width = 1; $owner.Height = 1
        $owner.FormBorderStyle = 'None'; $owner.ShowInTaskbar = $false
        $owner.StartPosition = 'CenterScreen'
        $owner.Show(); $owner.Activate()
        $r = $d.ShowDialog($owner)
        $owner.Close()
        if ($r -eq [System.Windows.Forms.DialogResult]::OK) { return $d.SelectedPath }
    } catch { LogOnly "folder picker failed: $($_.Exception.Message)" }
    return $null
}

function Find-Game {
    if ($GamePath) {
        $g = Test-GameDir $GamePath
        if ($g) { Log "Game folder (given on the command line): $g"; return $g }
        Log "The -GamePath you gave does not contain magic.exe + shandalar.exe: $GamePath" 'Yellow'
    }
    $ini = Join-Path $script:LauncherDir 'mtg-restoration.ini'
    $fromIni = Read-IniGamePath $ini
    if ($fromIni) {
        $g = Test-GameDir $fromIni
        if ($g) { Log "Game folder (from mtg-restoration.ini): $g"; return $g }
        Log "mtg-restoration.ini points at '$fromIni', but the game is not there. Looking elsewhere." 'Yellow'
    }
    # Known copies, best first. The -Clean copy is deliberately LAST and
    # never chosen silently: it is the pristine, hashes-only baseline, and
    # playing in it would write saves into it.
    $known = @(
        @{ P = 'C:\Games\Magic-DOTP-v3.0-InstallAudit-20261007\Program'; Why = 'the October test copy' },
        @{ P = 'C:\Magic\Program';            Why = 'original installer default' },
        @{ P = 'C:\Games\Shandalar\Program';  Why = '' },
        @{ P = 'C:\Games\Magic\Program';      Why = '' },
        @{ P = 'C:\Shandalar\Program';        Why = '' },
        @{ P = (Join-Path $script:LauncherDir 'Program'); Why = 'next to the launcher' },
        @{ P = $script:LauncherDir;           Why = 'same folder as the launcher' }
    )
    $found = @()
    foreach ($k in $known) {
        $g = Test-GameDir $k.P
        if ($g -and ($found | ForEach-Object { $_.Path }) -notcontains $g) {
            $found += [pscustomobject]@{ Path = $g; Why = $k.Why; Pristine = $false }
        }
    }
    $clean = Test-GameDir 'C:\Games\Magic-DOTP-v3.0-Clean'
    if ($clean) { $found += [pscustomobject]@{ Path = $clean; Why = 'PRISTINE BASELINE - playing here writes saves into it'; Pristine = $true } }

    if ($found.Count -eq 1 -and -not $found[0].Pristine) {
        Log "Game folder found: $($found[0].Path)"
        return $found[0].Path
    }
    if ($found.Count -gt 0) {
        Log 'Found these copies of the game:'
        for ($i = 0; $i -lt $found.Count; $i++) {
            $mark = ' '; if ($i -eq 0 -and -not $found[0].Pristine) { $mark = '*' }
            Log ("  {0} {1}) {2}   {3}" -f $mark, ($i + 1), $found[$i].Path, $found[$i].Why)
        }
        Log '    P) pick a different folder myself'
        while ($true) {
            $a = Read-Host '  Which one? (Enter = 1)'
            if ([string]::IsNullOrWhiteSpace($a)) { $a = '1' }
            $a = $a.Trim().ToLower()
            if ($a -eq 'p') { break }
            $n = 0
            if ([int]::TryParse($a, [ref]$n) -and $n -ge 1 -and $n -le $found.Count) {
                $pick = $found[$n - 1]
                if ($pick.Pristine) {
                    Log ''
                    Log '  That is the PRISTINE baseline copy. The game writes saves and' 'Yellow'
                    Log '  your player profile into its own folder, so testing here means' 'Yellow'
                    Log '  it is not pristine any more. The original program files still' 'Yellow'
                    Log '  are not supposed to be modified, and this script hashes every file' 'Yellow'
                    Log '  before and after so we will know rather than hope.' 'Yellow'
                    if ((Ask-Choice 'Use it anyway?' @('y','n') 'n') -ne 'y') { continue }
                }
                Log "Game folder: $($pick.Path)"
                return $pick.Path
            }
            Write-Host '    Type a number from the list, or P.' -ForegroundColor DarkGray
        }
    } else {
        Log 'Could not find the game in any of the usual places.' 'Yellow'
    }
    while ($true) {
        Log '  A folder window is opening. Pick the folder that has magic.exe in it'
        Log '  (usually the one called Program), or its parent.'
        $p = Pick-Folder 'Pick the Magic game folder - the one containing magic.exe (usually "Program"), or its parent'
        if (-not $p) {
            $p = Read-Host '  Or type/paste the path here (blank = give up)'
            if ([string]::IsNullOrWhiteSpace($p)) { return $null }
        }
        $g = Test-GameDir $p
        if ($g) { Log "Game folder: $g"; return $g }
        Log "  '$p' does not contain magic.exe and shandalar.exe. Try again." 'Yellow'
    }
}

# ---------------------------------------------------------------------------
# Fingerprints, file listing, PC facts, registry (read-only)
# ---------------------------------------------------------------------------
# Duels of the Planeswalkers v3.0, disc 0-506-47-101. Our in-memory fixes are
# for exactly these bytes, so a mismatch here explains a lot of failures.
$script:Expected = [ordered]@{
    'magic.exe'              = 'db44ce9b6bfd2530f4c92558cfa484bf8305a77a7844f72679eb708a7e209d5a'
    'shandalar.exe'          = 'bed6672f8a154fc1d75181cc7b82c7022aa954c1a511be1a6583e8f234e4bd37'
    'DECK.EXE'               = '4c33775a7f6c091616bdb8ddf7a0bebfb972c0a9bfc2faddd8f2c9c82ec804b0'
    'deckdll.dll'            = '3b4623f412dfa5db31c88ce0b698acf857261e2b75ef35150383dafaa6b881a2'
    'cardartlib.dll'         = 'fada9019ac4879ff606352194c3926e24f79d67dbf7e705c74b0e95fbfbd611a'
    'drawcardlib.dll'        = 'c87d7ac3b8bf46a36a030ce33a0bea09e67205919a432b985479c73b9181dff3'
    'FaceMaker.exe'          = 'b4f3d19614dcd825da846d097baa3cd9badc0c9852492bc27a8ba62c1741a493'
    'FaceMaker\FaceMaker.exe'= 'c8d15f006bb9bffe4dedf543dcc7fefe82f2eb651e1a1c165186a5c133bc3841'
    'CdTools.dll'            = '883602c7d6405fda468cd0eb46313c36b13f9d8bdd5d555e86ca1e479ebf91bc'
    'MAGSND.DLL'             = '213b7dc2e1d0eed131d38485cba8004c1d7760f8ff0a94486b86bba5f3aeba9e'
    'MAGVID.DLL'             = 'b686bd43bb7f9ba040fc7416d8d74e59e27c3b5b1bbccd76bfc16c5505bcf90a'
    'STATWIN.DLL'            = 'c1ca59496afa786f22fcd97b94052b937910a613f9321399b4ef4dd5dec76940'
    'CARDS.DAT'              = '19934360d2de798d91f0bb3b3fd5c37dffcd6c232f770c2b971b3acdee6f5e14'
    'UIStrings.txt'          = '1f7bd6ca947668476fdb79566f07ffc6123d044fb533f61262211d1f8c429088'
}

# The one mismatch with a name. 2026-12-11: the test copy's root
# FaceMaker.exe (77,312 bytes) was reported as an unexpected build; it is
# October's bounded-fix test EXE - the pristine 76,288-byte binary plus an
# embedded per-monitor DPI manifest. The expected hash above stays pristine
# on purpose. Recognised by hash here, in the launcher, and in mtgfix, with
# the same sentence, because the consequence is the same everywhere: the
# manifest makes FaceMaker DPI-aware before mtgfix runs, so that copy
# exercises geometry no pristine install will ever have.
$script:FaceMakerFixtureSha256 = '2ba65cadf88f302f39371bad1ce789707e248a7143d91587b45c8ad94c3707ec'
$script:FaceMakerFixtureWarning = "this is the October DPI test fixture, not the original - campaign results on this copy don't prove a pristine install"

function Get-Hashes {
    param([string]$When)
    $rows = @()
    foreach ($rel in $script:Expected.Keys) {
        $p = Join-Path $script:GameDir $rel
        $row = [pscustomobject]@{ File = $rel; Bytes = ''; SHA256 = ''; Expected = $script:Expected[$rel]; Match = '' }
        if (Test-Path -LiteralPath $p) {
            try {
                $row.Bytes  = (Get-Item -LiteralPath $p).Length
                $row.SHA256 = (Get-FileHash -LiteralPath $p -Algorithm SHA256).Hash.ToLower()
                $row.Match  = $(if ($row.SHA256 -eq $script:Expected[$rel]) { 'yes' }
                                elseif ($rel -eq 'FaceMaker.exe' -and $row.SHA256 -eq $script:FaceMakerFixtureSha256) {
                                    "OCTOBER DPI TEST FIXTURE - $($script:FaceMakerFixtureWarning)" }
                                else { 'NO - different build or modified' })
            } catch { $row.Match = "could not read: $($_.Exception.Message)" }
        } else { $row.Match = 'MISSING' }
        $rows += $row
    }
    # Writable-by-design files: recorded, never judged. assertFile.txt is the
    # game's own assertion log; absent in a copy that never asserted is
    # CORRECT, and neither its absence nor player.scn's may ever reach a
    # build verdict (see the verdict filter for how it once did).
    foreach ($rel in @('ScreenNames\player.scn', 'assertFile.txt')) {
        $p = Join-Path $script:GameDir $rel
        $row = [pscustomobject]@{ File = $rel; Bytes = ''; SHA256 = ''; Expected = '(game writes this)'; Match = 'n/a' }
        if (Test-Path -LiteralPath $p) {
            try { $row.Bytes = (Get-Item -LiteralPath $p).Length
                  $row.SHA256 = (Get-FileHash -LiteralPath $p -Algorithm SHA256).Hash.ToLower() } catch { }
        } else { $row.Match = 'not present' }
        $rows += $row
    }
    try { $rows | Export-Csv -LiteralPath (Join-Path $script:Report "hashes-$When.csv") -NoTypeInformation -Encoding UTF8 } catch { }
    return @($rows)
}

function Get-Sha256 {
    # .NET directly: Get-FileHash on ~1,400 files is mostly cmdlet overhead.
    param([string]$Path)
    $sha = [System.Security.Cryptography.SHA256]::Create()
    $fs = $null
    try {
        $fs = [System.IO.File]::Open($Path, [System.IO.FileMode]::Open,
                  [System.IO.FileAccess]::Read, [System.IO.FileShare]::ReadWrite)
        return ([BitConverter]::ToString($sha.ComputeHash($fs)) -replace '-', '').ToLower()
    } finally {
        if ($fs) { $fs.Dispose() }
        $sha.Dispose()
    }
}

function Get-FileSnapshot {
    # EVERY file hashed, not just listed. Names, sizes and timestamps would
    # miss a same-size edit with the timestamp put back, and "we did not touch
    # your game" is a claim worth being able to actually support. The install
    # is about 600 MB, so this is seconds on an SSD and under a minute on a
    # spinning disk, twice. Folders are recorded too, so a SaveGame folder
    # appearing is visible rather than invisible.
    # Still not covered, and said out loud in the summary: file permissions,
    # attributes, alternate data streams, and anything outside this folder.
    param([string]$When)
    $rows = @()
    $unreadable = 0
    try {
        foreach ($d in @(Get-ChildItem -LiteralPath $script:GameDir -Recurse -Directory -Force -ErrorAction SilentlyContinue)) {
            $rel = $d.FullName.Substring($script:GameDir.Length).TrimStart('\') + '\'
            $rows += [pscustomobject]@{ Path = $rel; Type = 'folder'; Bytes = ''; Modified = ''; SHA256 = '' }
        }
        $files = @(Get-ChildItem -LiteralPath $script:GameDir -Recurse -File -Force -ErrorAction SilentlyContinue)
        $i = 0
        foreach ($f in $files) {
            $i++
            if ($i % 400 -eq 0) { Write-Host ("`r    hashing {0} of {1} files...   " -f $i, $files.Count) -NoNewline -ForegroundColor DarkGray }
            $rel = $f.FullName
            if ($rel.Length -gt $script:GameDir.Length) { $rel = $rel.Substring($script:GameDir.Length).TrimStart('\') }
            $hash = ''
            try { $hash = Get-Sha256 $f.FullName }
            catch { $unreadable++; LogOnly "snapshot ${When}: could not read $rel ($($_.Exception.Message))" }
            $rows += [pscustomobject]@{
                Path = $rel; Type = 'file'; Bytes = $f.Length
                Modified = $f.LastWriteTime.ToString('yyyy-MM-dd HH:mm:ss.fffffff')
                SHA256 = $hash
            }
        }
        if ($files.Count -ge 400) { Write-Host '' }
    } catch { LogOnly "snapshot $When failed: $($_.Exception.Message)" }
    if ($unreadable -gt 0) {
        Log "  $unreadable file(s) could not be read for hashing - named in the log, and" 'Yellow'
        Log '  they are a hole in the before/after comparison, not a pass.' 'Yellow'
    }
    try { $rows | Export-Csv -LiteralPath (Join-Path $script:Report "game-files-$When.csv") -NoTypeInformation -Encoding UTF8 } catch { }
    return @($rows)
}

# Where the 1997 game is known or expected to write. A change in here is the
# game being a game; a change anywhere else is a finding. Note this is a
# classification, not a permission slip - everything is listed either way.
$script:GameWritablePattern = '^(SaveGame\\|ScreenNames\\[^\\]+\.scn$|DECKS\\|playdeck\\|PlayFace\\|FACES\\|assertFile\.txt$)'

function Compare-Snapshots {
    param($Before, $After)
    $b = @{}; foreach ($r in @($Before)) { $b[$r.Path.ToLower()] = $r }
    $a = @{}; foreach ($r in @($After))  { $a[$r.Path.ToLower()] = $r }
    $lines = @(); $unexpected = 0; $changedPaths = @(); $identical = 0; $unhashed = 0
    foreach ($k in ($a.Keys | Sort-Object)) {
        $r = $a[$k]
        $writable = ($r.Path -match $script:GameWritablePattern)
        if (-not $b.ContainsKey($k)) {
            $kind = $(if ($writable) { 'in a folder the game writes to' } else { $unexpected++; 'UNEXPECTED' })
            $lines += ("ADDED    {0}  ({1}{2})  {3}" -f $r.Path, $r.Type,
                       $(if ($r.Type -eq 'file') { ", $($r.Bytes) bytes" } else { '' }), $kind)
            $changedPaths += $r.Path
            continue
        }
        if ($r.Type -eq 'folder') { continue }
        $old = $b[$k]
        if (-not $old.SHA256 -or -not $r.SHA256) {
            $unhashed++
            $lines += ("UNCHECKED {0}  (could not be hashed at one or both ends)" -f $r.Path)
            continue
        }
        if ($old.SHA256 -eq $r.SHA256) {
            $identical++
            if ($old.Modified -ne $r.Modified) {
                $lines += ("TOUCHED  {0}  (contents identical by SHA-256, timestamp {1} -> {2})" -f $r.Path, $old.Modified, $r.Modified)
            }
            continue
        }
        $kind = $(if ($writable) { 'in a folder the game writes to' } else { $unexpected++; 'UNEXPECTED' })
        $lines += ("CHANGED  {0}  ({1} -> {2} bytes, SHA-256 {3}... -> {4}...)  {5}" -f $r.Path,
                   $old.Bytes, $r.Bytes, $old.SHA256.Substring(0,12), $r.SHA256.Substring(0,12), $kind)
        $changedPaths += $r.Path
    }
    foreach ($k in ($b.Keys | Sort-Object)) {
        if (-not $a.ContainsKey($k)) { $unexpected++; $lines += ("DELETED  {0}  UNEXPECTED" -f $b[$k].Path) }
    }
    if ($lines.Count -eq 0) { $lines = @('No file or folder in the game folder was added, deleted, or changed - not even a save.') }
    return [pscustomobject]@{
        Lines = @($lines); Unexpected = $unexpected; ChangedPaths = @($changedPaths)
        Identical = $identical; Unhashed = $unhashed
    }
}
function Save-SystemInfo {
    $o = New-Object System.Collections.ArrayList
    $add = { param($s) [void]$o.Add($s) }
    & $add "MTG Restoration test run  $($script:RunStart.ToString('yyyy-MM-dd HH:mm:ss'))  (local time)"
    & $add "Harness DPI awareness: $script:DpiMode"
    try { & $add "PowerShell $($PSVersionTable.PSVersion)  $($PSVersionTable.PSEdition)   .NET $([Environment]::Version)   64-bit process: $([Environment]::Is64BitProcess)" } catch { }
    try {
        $os = Get-CimInstance Win32_OperatingSystem -ErrorAction SilentlyContinue
        & $add "Windows: $($os.Caption)  version $($os.Version)  build $($os.BuildNumber)  $($os.OSArchitecture)"
        $cv = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -ErrorAction SilentlyContinue
        & $add "         display version $($cv.DisplayVersion)  UBR $($cv.UBR)  edition $($cv.EditionID)"
        & $add ("Memory: {0:N1} GB total, {1:N1} GB free" -f ($os.TotalVisibleMemorySize/1MB), ($os.FreePhysicalMemory/1MB))
    } catch { }
    try {
        foreach ($c in @(Get-CimInstance Win32_Processor -ErrorAction SilentlyContinue)) {
            & $add "CPU: $($c.Name)  $($c.NumberOfCores) cores / $($c.NumberOfLogicalProcessors) threads"
        }
    } catch { }
    try {
        foreach ($v in @(Get-CimInstance Win32_VideoController -ErrorAction SilentlyContinue)) {
            & $add "GPU: $($v.Name)  driver $($v.DriverVersion) dated $($v.DriverDate)  mode $($v.CurrentHorizontalResolution)x$($v.CurrentVerticalResolution) @ $($v.CurrentRefreshRate)Hz  status $($v.Status)"
        }
    } catch { }
    & $add ''
    & $add 'Displays (as Windows reports them to a DPI-aware program):'
    try {
        foreach ($s in @(Get-FreshMonitors)) {
            & $add ("  {0}  {1}x{2} at ({3},{4})  working area {5}x{6} at ({7},{8}){9}" -f $s.DeviceName,
                $s.W, $s.H, $s.X, $s.Y, $s.WorkW, $s.WorkH, $s.WorkX, $s.WorkY,
                $(if ($s.Primary) { '   <-- PRIMARY (the game will use this one)' } else { '' }))
        }
        $v = Get-VirtualScreenRect
        & $add "  Virtual desktop: $($v.W)x$($v.H) at ($($v.X),$($v.Y))"
    } catch { & $add "  (could not enumerate: $($_.Exception.Message))" }
    try {
        $dpi = [MtgNative]::SystemDpi()
        & $add ("System DPI: {0}  ({1}% scaling)   Primary mode at start: {2}" -f $dpi, [int]($dpi*100/96), (Get-ModeText))
    } catch { }
    & $add 'Note: per-monitor scaling can differ from the system DPI above. If the'
    & $add 'game looks the wrong size, the Display settings percentages matter -'
    & $add 'the screenshots show the real pixel result either way.'
    & $add ''
    try {
        $mp = Get-MpComputerStatus -ErrorAction SilentlyContinue
        if ($mp) { & $add "Defender: antivirus=$($mp.AntivirusEnabled) realtime=$($mp.RealTimeProtectionEnabled) tamper=$($mp.IsTamperProtected) signatures=$($mp.AntivirusSignatureVersion) ($($mp.AntivirusSignatureLastUpdated))" }
    } catch { }
    try {
        $sb = (Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer' -Name SmartScreenEnabled -ErrorAction SilentlyContinue).SmartScreenEnabled
        if ($sb) { & $add "SmartScreen: $sb" }
    } catch { }
    & $add ''
    & $add "Launcher: $script:Launcher"
    foreach ($f in @('MagicRestoration.exe', 'mtgfix.dll', 'mtg-restoration.ini')) {
        $p = Join-Path $script:LauncherDir $f
        if (Test-Path -LiteralPath $p) {
            try {
                $i = Get-Item -LiteralPath $p
                & $add ("  {0}  {1} bytes  {2}  sha256 {3}" -f $f, $i.Length, $i.LastWriteTime.ToString('yyyy-MM-dd HH:mm:ss'),
                        (Get-FileHash -LiteralPath $p -Algorithm SHA256).Hash.ToLower())
            } catch { & $add "  $f present but unreadable" }
        } else { & $add "  $f  MISSING" }
    }
    $ini = Join-Path $script:LauncherDir 'mtg-restoration.ini'
    if (Test-Path -LiteralPath $ini) {
        & $add ''; & $add '--- mtg-restoration.ini, exactly as found ---'
        try { foreach ($l in (Get-Content -LiteralPath $ini)) { & $add $l } } catch { }
    } else { & $add '(no mtg-restoration.ini - launcher defaults apply)' }
    & $add ''
    & $add "Game folder: $script:GameDir"
    $ui = Join-Path $script:GameDir 'UIStrings.txt'
    & $add "  Full path to UIStrings.txt is $($ui.Length) characters. The 1997 deck"
    & $add '  builder has a 128-byte buffer for it, so this must stay well under 128.'
    if ($ui.Length -ge 128) { & $add '  !! OVER THE ENGINE LIMIT - the deck builder will very likely break.' }
    if ($script:GameDir -match '\s') { & $add '  !! Path contains a SPACE. Untested with this engine; a short path like C:\Magic\Program is safer.' }
    if ($script:GameDir -match '[^\x00-\x7F]') { & $add '  !! Path contains non-ASCII characters. Untested with this engine.' }
    & $add "  SaveGame folder exists: $(Test-Path -LiteralPath (Join-Path $script:GameDir 'SaveGame'))"
    try {
        $drv = Get-PSDrive -Name ($script:GameDir.Substring(0,1)) -ErrorAction SilentlyContinue
        if ($drv) { & $add ("  Free space on that drive: {0:N1} GB" -f ($drv.Free/1GB)) }
    } catch { }
    & $add "  __COMPAT_LAYER set in this session: $([bool]$env:__COMPAT_LAYER)  (must be absent for the game)"
    Save-Text 'pc-and-displays.txt' @($o)
    return @($o)
}

function Save-Registry {
    param([string]$When)
    # READ ONLY. reg.exe query, never add/delete. Name/Email values are blanked
    # out so the zip does not carry personal details around.
    $keys = @(
        'HKCU\Software\MicroProse',
        'HKLM\Software\MicroProse',
        'HKLM\Software\WOW6432Node\MicroProse'
    )
    $out = @("Game registry keys, $When the tests. Read-only query; this script writes nothing.",
             'Absent is CORRECT before a first run: the game creates its own HKCU settings.',
             'Manalink=on would be a problem (it drags in dead DirectPlay code).', '')
    foreach ($k in $keys) {
        $out += "=== $k ==="
        try {
            $txt = & reg.exe query $k /s 2>&1 | Out-String
            if ($LASTEXITCODE -ne 0 -or $txt -match 'unable to find|ERROR:') { $out += '  (key does not exist)' }
            else {
                foreach ($l in ($txt -split "`r?`n")) {
                    if ($l -match '^\s+(Name|Email)\s+REG_\w+\s+') { $out += ($l -replace '(REG_\w+\s+).*$', '$1<blanked out by the harness>') }
                    elseif ($l.Trim()) { $out += $l }
                }
            }
        } catch { $out += "  (query failed: $($_.Exception.Message))" }
        $out += ''
    }
    Save-Text "registry-$When.txt" $out
    return @($out)
}

function Save-CrashEvents {
    # Windows' own crash records for this run: faulting module + offset is
    # often the single most useful line in the whole zip.
    $out = @('Windows Application log, crashes/hangs since this test run started.', '')
    try {
        $ev = Get-WinEvent -FilterHashtable @{
            LogName = 'Application'; Id = @(1000, 1001, 1002, 1005)
            StartTime = $script:RunStart.AddMinutes(-2)
        } -ErrorAction SilentlyContinue
        $mine = @(@($ev) | Where-Object { $_.Message -match 'magic|shandalar|deck|facemaker|mtgfix|MagicRestoration|cardart|drawcard' })
        if ($mine.Count -eq 0) { $out += 'None. (No crash was recorded by Windows during this run.)' }
        foreach ($e in $mine) {
            $out += ("--- {0}  id {1}  {2} ---" -f $e.TimeCreated, $e.Id, $e.ProviderName)
            $out += $e.Message; $out += ''
        }
        $other = @(@($ev) | Where-Object { $mine -notcontains $_ })
        if ($other.Count -gt 0) { $out += "($($other.Count) unrelated application error(s) in the same window, not included.)" }
    } catch { $out += "Could not read the event log: $($_.Exception.Message)" }
    # Windows Error Reporting keeps a folder per crash; names alone are a clue.
    try {
        $wer = Join-Path $env:LOCALAPPDATA 'Microsoft\Windows\WER\ReportArchive'
        if (Test-Path -LiteralPath $wer) {
            $recent = Get-ChildItem -LiteralPath $wer -Directory -ErrorAction SilentlyContinue |
                      Where-Object { $_.LastWriteTime -ge $script:RunStart.AddMinutes(-2) }
            $out += ''; $out += 'WER report folders created during this run:'
            if (@($recent).Count -eq 0) { $out += '  (none)' }
            foreach ($r in @($recent)) { $out += "  $($r.Name)   $($r.LastWriteTime)" }
        }
    } catch { }
    Save-Text 'windows-crash-records.txt' $out
}

# ---------------------------------------------------------------------------
# One automatic smoke test
# ---------------------------------------------------------------------------
function Invoke-SmokeTest {
    param(
        [string]$Tag,        # A-duel-windowed
        [string]$Title,      # what the tester reads
        [string]$What,       # duel|campaign|deck
        [string]$Mode,       # windowed|fullscreen
        [string]$Expect      # plain-English "you should see..."
    )
    Banner $Title
    Log "  You should see: $Expect"
    Log '  You do not need to touch anything. If a Windows security box or an'
    Log '  error box appears, read it, click it away if you can, and remember'
    Log '  what it said - it is being photographed either way.'
    if ($Mode -eq 'fullscreen') {
        Log ''
        Log '  NOTE: this one really does switch your main screen to 1024x768.' 'Yellow'
        Log '  Everything will look huge for a little while and your other' 'Yellow'
        Log '  windows may shuffle around. The launcher is supposed to put the' 'Yellow'
        Log '  display modes back, this harness checks and tries again if it did' 'Yellow'
        Log '  not, and whether that works is one of the things being tested.' 'Yellow'
        Log '  Window positions may still be shuffled - Windows does that itself.' 'Yellow'
    }
    $k = Read-KeyDuring 6 'Starting by itself.  Enter = now,  S = skip this test'
    if ($k -eq 's' -or $k -eq 'escape') {
        Log '  Skipped at your request.'
        Add-Result $Title 'SKIPPED' 'you pressed S'
        return
    }

    $T = @{ Before = @(Get-GamePids); Pids = @{}; Launcher = $null }
    $started = Get-Date
    $verdict = ''; $detail = ''
    try {
        $T.Launcher = Start-Launcher -ArgList (New-LauncherArgs -What $What -Mode $Mode -Wait) -Tag $Tag
    } catch {
        Log "  Could not start the launcher: $($_.Exception.Message)" 'Red'
        Add-Result $Title 'COULD NOT START' $_.Exception.Message
        return
    }
    Log "  Launched. Watching for the game window (up to 35 seconds)..."

    $win = $null; $sawProcess = $false; $dialogShot = $false; $exitedEarly = $false
    $deadline = (Get-Date).AddSeconds(35)
    while ((Get-Date) -lt $deadline) {
        Update-Tracked $T
        if ($T.Pids.Count -gt 0) { $sawProcess = $true }
        $alive = @(Get-AliveTracked $T)
        if ($alive.Count -gt 0) {
            $wins = Get-WindowsFor -Pids @($alive | ForEach-Object { $_.Id })
            $big = Get-BiggestWindow $wins
            if ($big) { $win = $big; break }
        }
        # A box from the LAUNCHER (error, warning, "game not found") is not the
        # game, but it is exactly what we need to see. Photograph it once.
        if (-not $dialogShot -and $T.Launcher) {
            try {
                $lw = @(Get-WindowsFor -Pids @($T.Launcher.Id) -VisibleOnly | Where-Object { $_.W -ge 200 -and $_.H -ge 80 })
                if ($lw.Count -gt 0 -and ((Get-Date) - $started).TotalSeconds -gt 3) {
                    Log '  Something is showing a box (error? Windows security?) - photographing it. Click it away if it wants an answer.' 'Yellow'
                    Take-GameShots -Name ($Tag + '-launcher-box') -Win $lw[0]
                    foreach ($l in (Format-Windows $lw)) { LogOnly $l }
                    $dialogShot = $true
                }
            } catch { }
        }
        $launcherGone = $false
        try { $T.Launcher.Refresh(); $launcherGone = $T.Launcher.HasExited } catch { }
        if ($sawProcess -and $alive.Count -eq 0 -and $launcherGone) { $exitedEarly = $true; break }
        if (-not $sawProcess -and $launcherGone -and ((Get-Date) - $started).TotalSeconds -gt 8) { $exitedEarly = $true; break }
        Start-Sleep -Milliseconds 500
    }

    if ($win) {
        $secs = [int]((Get-Date) - $started).TotalSeconds
        Log ("  Game window is up after {0}s: {1}x{2} ""{3}"" [{4}]" -f $secs, $win.W, $win.H, $win.Title, $win.ClassName) 'Green'
        Log "  Screen mode right now: $(Get-ModeText)"
        Start-Sleep -Seconds 2
        Update-Tracked $T
        $wins = Get-WindowsFor -Pids @($T.Pids.Keys)
        $w2 = Get-BiggestWindow $wins; if ($w2) { $win = $w2 }
        Take-GameShots -Name ($Tag + '-first') -Win $win
        foreach ($l in (Format-Windows $wins)) { LogOnly $l }
        Log '  Photographed. Leaving it alone for 8 seconds to see if it settles or dies...'
        $k = Read-KeyDuring 8 'Enter = move on now'
        Update-Tracked $T
        $alive = @(Get-AliveTracked $T)
        if ($alive.Count -gt 0) {
            $wins = Get-WindowsFor -Pids @($T.Pids.Keys)
            $w3 = Get-BiggestWindow $wins; if ($w3) { $win = $w3 }
            Take-GameShots -Name ($Tag + '-settled') -Win $win
            LogOnly "  windows after settling:"
            foreach ($l in (Format-Windows $wins)) { LogOnly $l }
            # A small extra window here is often the game's own "Low Memory /
            # Swap File" warning, or an assertion box. Name it out loud.
            $small = @(@($wins) | Where-Object { $_.Visible -and $_.W -gt 0 -and ($_.W * $_.H) -lt ($win.W * $win.H) -and $_.Hwnd -ne $win.Hwnd })
            foreach ($s in $small) {
                Log ("  Also on screen: ""{0}"" [{1}] {2}x{3} - photographed." -f $s.Title, $s.ClassName, $s.W, $s.H) 'Yellow'
                [void](Take-Screenshot -Name ($Tag + '-extra-window') -Rect $s -Png)
            }
            $verdict = 'STARTED'
            $detail = "window $($win.W)x$($win.H) '$($win.Title)' [$($win.ClassName)] after ${secs}s; screen $(Get-ModeText)"
        } else {
            Log '  It opened, then died on its own within a few seconds.' 'Red'
            [void](Take-Screenshot -Name ($Tag + '-after-death'))
            $verdict = 'OPENED THEN DIED'
            $detail = "window appeared after ${secs}s, process gone ~10s later"
        }
    } elseif ($exitedEarly) {
        Log '  It exited without ever showing a game window.' 'Red'
        [void](Take-Screenshot -Name ($Tag + '-no-window'))
        $verdict = $(if ($sawProcess) { 'EXITED, NO WINDOW' } else { 'GAME NEVER STARTED' })
        $detail = 'see launcher logs and windows-crash-records.txt'
    } else {
        Log '  35 seconds, still running, but no proper game window.' 'Yellow'
        $wins = Get-WindowsFor -Pids @($T.Pids.Keys)
        foreach ($l in (Format-Windows $wins)) { LogOnly $l }
        [void](Take-Screenshot -Name ($Tag + '-no-window'))
        $verdict = 'RUNNING, NO WINDOW'
        $detail = "processes: $(@($T.Pids.Keys) -join ', '); screen $(Get-ModeText)"
    }

    Stop-Tracked -T $T -Tag $Tag
    $exits = @(Get-ExitReport $T)
    foreach ($e in $exits) { Log "  $e" }
    Show-LauncherOutput -Tag $Tag
    $restored = Restore-Display $Tag
    if ($restored -eq 'harness') { $detail += '; DISPLAYS WERE LEFT CHANGED - harness re-applied the recorded modes' }
    elseif ($restored -eq 'failed') { $detail += '; DISPLAYS LEFT CHANGED AND COULD NOT BE RESTORED AUTOMATICALLY' }
    elseif ($restored -eq 'already' -and $Mode -eq 'fullscreen') { $detail += '; recorded display modes were already back' }
    Add-Result $Title $verdict ($detail + ' | ' + ($exits -join ' ; '))
    try { [MtgNative]::FocusConsole() } catch { }
    Start-Sleep -Seconds 1
}

# ---------------------------------------------------------------------------
# One "you actually play it" session
# ---------------------------------------------------------------------------
function Invoke-PlaySession {
    param(
        [string]$Tag, [string]$Title, [string]$What, [string]$Mode,
        [string[]]$Steps, [string[]]$Questions
    )
    Banner $Title
    Log '  This is the part only a human can do, and it is worth more than all'
    Log '  four automatic tests put together. Roughly 5 minutes. A screenshot'
    Log '  is taken every 15 seconds while you play, so do not worry about'
    Log '  capturing anything yourself - just play, and notice what is wrong.'
    Log ''
    foreach ($s in $Steps) { Log "    $s" }
    Log ''
    Log '  If it crashes: perfect, that is data. Remember the LAST thing you' 'Yellow'
    Log '  clicked. If it locks up solid: Ctrl+Alt+Del > Task Manager > end' 'Yellow'
    Log '  the game, then come back here. As long as this window is still' 'Yellow'
    Log '  running it will notice, check the displays, and try to put the' 'Yellow'
    Log '  recorded modes back - and tell you plainly if it could not.' 'Yellow'
    Log ''
    $go = Ask-Choice 'Ready?  (y = launch it, n = skip this one)' @('y','n') 'y'
    if ($go -ne 'y') {
        Log '  Skipped.'
        Add-Result $Title 'SKIPPED' 'you said no'
        return
    }

    $T = @{ Before = @(Get-GamePids); Pids = @{}; Launcher = $null }
    $started = Get-Date
    try {
        $T.Launcher = Start-Launcher -ArgList (New-LauncherArgs -What $What -Mode $Mode -Wait) -Tag $Tag
    } catch {
        Log "  Could not start the launcher: $($_.Exception.Message)" 'Red'
        Add-Result $Title 'COULD NOT START' $_.Exception.Message
        return
    }
    Log '  Launched - go play. This window waits quietly until the game closes.'
    Log '  (Screenshots every 15s, up to 60. Nothing is recorded but the screen.)'

    $shots = 0; $lastShot = (Get-Date).AddSeconds(-10); $sawProcess = $false; $capNoted = $false
    $seenWindows = @{}
    while ($true) {
        Update-Tracked $T
        if ($T.Pids.Count -gt 0) { $sawProcess = $true }
        $alive = @(Get-AliveTracked $T)
        $launcherGone = $false
        try { $T.Launcher.Refresh(); $launcherGone = $T.Launcher.HasExited } catch { }
        if ($sawProcess -and $alive.Count -eq 0) { break }
        if (-not $sawProcess -and $launcherGone -and ((Get-Date) - $started).TotalSeconds -gt 20) { break }
        if (-not $capNoted -and ((Get-Date) - $started).TotalMinutes -gt 45) {
            # Stop photographing, never stop waiting: killing the launcher out
            # from under a fullscreen game, or restoring the desktop under it,
            # would be far worse than a harness that sits quietly.
            $capNoted = $true
            LogOnly '  play session passed 45 minutes; screenshots stopped, still waiting for the game'
            Log '  45 minutes and counting - screenshots off, still waiting. Play as' 'Yellow'
            Log '  long as you like; close the game when you are done.' 'Yellow'
        }
        # Log every new window title/class as it appears: that is a free
        # timeline of how far into the game you actually got.
        try {
            foreach ($w in @(Get-WindowsFor -Pids @($T.Pids.Keys) -VisibleOnly)) {
                $key = "$($w.Pid)|$($w.ClassName)|$($w.Title)|$($w.W)x$($w.H)"
                if (-not $seenWindows.ContainsKey($key)) {
                    $seenWindows[$key] = $true
                    LogOnly ("  +{0:mm\:ss} window: pid={1} ""{2}"" [{3}] {4}x{5} at ({6},{7})  screen {8}" -f `
                        ((Get-Date) - $started), $w.Pid, $w.Title, $w.ClassName, $w.W, $w.H, $w.X, $w.Y, (Get-ModeText))
                }
            }
        } catch { }
        if (-not $capNoted -and $shots -lt 60 -and ((Get-Date) - $lastShot).TotalSeconds -ge 15 -and $alive.Count -gt 0) {
            $win = Get-BiggestWindow (Get-WindowsFor -Pids @($T.Pids.Keys))
            Take-GameShots -Name ('{0}-play{1:00}' -f $Tag, ($shots + 1)) -Win $win
            $shots++; $lastShot = Get-Date
        }
        Start-Sleep -Seconds 2
    }

    $mins = [Math]::Round(((Get-Date) - $started).TotalMinutes, 1)
    # Whatever is on screen the instant it ended - a Windows crash box, an
    # assertion, a desktop still at 1024x768 - before we tidy anything up.
    [void](Take-Screenshot -Name ($Tag + '-the-moment-it-ended'))
    Log ''
    Log "  Game closed after $mins minutes, $shots screenshots taken."
    $exits = @(Get-ExitReport $T)
    foreach ($e in $exits) { Log "  $e" }
    if ($T.Launcher) {
        try {
            $T.Launcher.Refresh()
            if (-not $T.Launcher.HasExited) {
                Start-Sleep -Seconds 5; $T.Launcher.Refresh()
                if (-not $T.Launcher.HasExited) {
                    LogOnly '  FINDING: launcher still running after the play session ended'
                    Log '  Launcher was still hanging around; closed it.' 'Yellow'
                    Stop-Process -Id $T.Launcher.Id -Force -ErrorAction SilentlyContinue
                }
            }
        } catch { }
    }
    Show-LauncherOutput -Tag $Tag
    $restored = Restore-Display $Tag
    try { [MtgNative]::FocusConsole() } catch { }

    Log ''
    Log '  Quick questions. y / n / ? for "not sure". Enter = yes.' 'Cyan'
    try { Add-Content -LiteralPath $script:AnswerFile -Value @('', "=== $Title  ($Mode, $mins min) ===") -Encoding UTF8 } catch { }
    $answers = @()
    foreach ($q in $Questions) { $answers += (Ask-Record -Section $Tag -Question $q) }
    [void](Ask-FreeText -Section $Tag -Question 'Anything weird, ugly, slow or broken? One line (Enter = nothing):')
    [void](Ask-FreeText -Section $Tag -Question 'If it crashed or you gave up: what was the LAST thing you clicked? (Enter = n/a):')

    $detail = "$mins min, $shots screenshots, answers $($answers -join '/')"
    if ($restored -eq 'harness') { $detail += '; displays left changed, harness re-applied recorded modes' }
    elseif ($restored -eq 'failed') { $detail += '; DISPLAYS COULD NOT BE RESTORED AUTOMATICALLY' }
    Add-Result $Title 'PLAYED' ($detail + ' | ' + ($exits -join ' ; '))
}

# ---------------------------------------------------------------------------
# Collecting the evidence
# ---------------------------------------------------------------------------
function Copy-Evidence {
    param($Diff)
    # Launcher / fix-DLL logs, from wherever they landed.
    $logSources = @(
        (Join-Path $script:LauncherDir 'logs'),
        (Join-Path $env:TEMP 'mtg-restoration-logs'),
        (Join-Path $script:GameDir 'logs')
    )
    $n = 0
    foreach ($src in $logSources) {
        if (-not (Test-Path -LiteralPath $src)) { LogOnly "no log folder at $src"; continue }
        $n++
        $dest = Join-Path $script:Report ("launcher-logs-{0}" -f $n)
        try {
            New-Item -ItemType Directory -Path $dest -Force | Out-Null
            $files = @(Get-ChildItem -LiteralPath $src -Recurse -File -ErrorAction SilentlyContinue)
            $listing = @("Copied from: $src",
                         'Only .log and .txt files modified since this run started were copied;',
                         'anything else in there is listed by name and left where it is.', '')
            $listing += @($files | ForEach-Object { "{0}  {1} bytes  {2}" -f $_.FullName, $_.Length, $_.LastWriteTime })
            Save-Text ("launcher-logs-{0}\_where-these-came-from.txt" -f $n) $listing
            foreach ($f in $files) {
                if ($f.Extension -in @('.log', '.txt') -and
                    $f.LastWriteTime -ge $script:RunStart.AddMinutes(-5) -and $f.Length -lt 50MB) {
                    Copy-Item -LiteralPath $f.FullName -Destination (Join-Path $dest $f.Name) -Force -ErrorAction SilentlyContinue
                }
            }
            Log "  Logs copied from $src"
        } catch { LogOnly "log copy from $src failed: $($_.Exception.Message)" }
    }
    if ($n -eq 0) {
        Log '  No launcher log folder found anywhere we looked. That is itself a finding.' 'Yellow'
        Save-Text 'launcher-logs-MISSING.txt' @('No logs\ folder next to the launcher, none in %TEMP%\mtg-restoration-logs, none in the game folder.',
                                                'Either the launcher never got far enough to log, or it logs somewhere else.')
    }
    # Logs the launcher may have dropped next to itself instead of in logs\.
    # By name, not "any text file that changed recently": if the launcher
    # shares a folder with the user's own notes, those notes are not evidence.
    try {
        foreach ($f in @(Get-ChildItem -LiteralPath $script:LauncherDir -File -ErrorAction SilentlyContinue |
                         Where-Object { ($_.Extension -eq '.log' -or $_.Name -eq 'diagnostics.txt') -and
                                        $_.LastWriteTime -ge $script:RunStart.AddMinutes(-5) })) {
            Copy-Item -LiteralPath $f.FullName -Destination (Join-Path $script:Report ("launcher-dir-" + $f.Name)) -Force -ErrorAction SilentlyContinue
        }
    } catch { }
    # The game's own assertion log, plus saves/profile/decks/faces this run
    # produced. Small files, and a campaign save we can dissect is gold.
    # ONLY from the folders the game writes to, and never a program file: if
    # magic.exe itself somehow changed, that belongs in the report as a hash
    # and a loud line, not as a copy of somebody's game in a zip.
    $dest = Join-Path $script:Report 'game-wrote-these'
    try { New-Item -ItemType Directory -Path $dest -Force | Out-Null } catch { }
    $wanted = @()
    if ($Diff) { $wanted += @($Diff.ChangedPaths) }
    $wanted += 'assertFile.txt'
    foreach ($rel in ($wanted | Select-Object -Unique)) {
        if ($rel -notmatch $script:GameWritablePattern) {
            LogOnly "  not copied into the report (outside the game's writable folders): $rel"
            continue
        }
        if ($rel -match '\.(exe|dll|vxd|com|bat|cmd|ps1|scr|ocx|sys)$') {
            LogOnly "  not copied into the report (program file): $rel"
            continue
        }
        $p = Join-Path $script:GameDir $rel
        try {
            $item = Get-Item -LiteralPath $p -ErrorAction SilentlyContinue
            if ($item -and -not $item.PSIsContainer -and $item.Length -lt 8MB) {
                $flat = ($rel -replace '[\\/:*?"<>|]', '_')
                Copy-Item -LiteralPath $p -Destination (Join-Path $dest $flat) -Force -ErrorAction SilentlyContinue
            }
        } catch { }
    }
}

function Write-Summary {
    param($Diff, $HashesBefore, $HashesAfter)
    $o = New-Object System.Collections.ArrayList
    $add = { param($s) [void]$o.Add($s) }
    & $add 'MTG RESTORATION v1 - TEST REPORT'
    & $add ("Run started {0}, finished {1}  ({2} minutes)" -f $script:RunStart.ToString('yyyy-MM-dd HH:mm:ss'),
            (Get-Date).ToString('HH:mm:ss'), [Math]::Round(((Get-Date) - $script:RunStart).TotalMinutes, 1))
    & $add "Game:     $script:GameDir"
    & $add "Launcher: $script:Launcher"
    & $add ''
    & $add 'RESULTS'
    & $add '-------'
    foreach ($r in $script:Results) {
        & $add ("  {0,-22} {1}" -f $r.Result, $r.Test)
        if ($r.Detail) { & $add ("  {0,-22} {1}" -f '', $r.Detail) }
    }
    & $add ''
    & $add 'What those words mean: STARTED = a real game window appeared and stayed.'
    & $add 'It does NOT mean it looked right - only the screenshots and your answers'
    & $add 'say that. Exit code 1 from magic.exe is its normal goodbye, not a crash.'
    & $add ''
    & $add 'WERE THE ORIGINAL GAME FILES TOUCHED?'
    & $add '-------------------------------------'
    $bad = 0
    foreach ($rel in $script:Expected.Keys) {
        $b = @($HashesBefore | Where-Object { $_.File -eq $rel })[0]
        $a = @($HashesAfter  | Where-Object { $_.File -eq $rel })[0]
        if ($b.SHA256 -and $b.SHA256 -eq $a.SHA256) {
            & $add ("  unchanged   {0}{1}" -f $rel, $(if ($b.Match -ne 'yes') { "   (but note: $($b.Match))" } else { '' }))
        } else {
            $bad++
            & $add ("  !! CHANGED  {0}   before={1}  after={2}" -f $rel, $b.SHA256, $a.SHA256)
        }
    }
    if ($bad -eq 0) {
        & $add '  => Every key program file above is byte-for-byte what it was at the start'
        & $add '     of the run, by SHA-256. The code fixes are applied in memory; the'
        & $add '     things that do get written are logs and settings next to the launcher,'
        & $add '     a SaveGame folder if one was missing, one stale registry value removed'
        & $add '     if it was there, and whatever the game itself saves.'
    }
    else { & $add "  => $bad original file(s) CHANGED ON DISK. That should never happen. Report it immediately." }
    & $add ''
    & $add 'The whole game folder, hashed file by file at both ends:'
    if ($Diff) {
        & $add ("  {0} file(s) identical by SHA-256, {1} could not be hashed, {2} unexpected change(s)." -f $Diff.Identical, $Diff.Unhashed, $Diff.Unexpected)
        foreach ($l in $Diff.Lines) { & $add ("  " + $l) }
    }
    & $add '  Limits of that check: contents, names, sizes and timestamps inside the'
    & $add '  game folder, at the two moments it was hashed. Not permissions,'
    & $add '  attributes, alternate data streams, anything outside that folder, or a'
    & $add '  file changed and changed back in between.'
    & $add ''
    & $add 'WHAT IS IN THIS ZIP'
    & $add '-------------------'
    & $add '  SUMMARY.txt                  this file'
    & $add '  screenshots\                 numbered in the order they were taken;'
    & $add '                               -screen.jpg = whole monitor, -window.png = exact crop'
    & $add '  your-answers.txt             the Y/N answers and your one-liners'
    & $add '  harness-log.txt              everything, timestamped, including window'
    & $add '                               titles/classes/sizes and every exit code'
    & $add '  pc-and-displays.txt          Windows build, GPU + driver, monitors, DPI'
    & $add '  hashes-before/after.csv      SHA-256 of the originals, both ends'
    & $add '  game-files-before/after.csv  every file and folder in the game folder,'
    & $add '                               size, timestamp and SHA-256 of the contents'
    & $add '  registry-before/after.txt    game keys only, read-only, name/email blanked'
    & $add '  windows-crash-records.txt    faulting module + offset, if anything crashed'
    & $add '  launcher-logs-*\             the launcher and mtgfix.dll logs'
    & $add '  game-wrote-these\            saves / profile / assertFile.txt from this run'
    & $add '  *-launcher-output.txt        exactly what the launcher printed, per test'
    & $add ''
    & $add 'WHAT THIS ZIP DOES AND DOES NOT CONTAIN'
    & $add '---------------------------------------'
    & $add 'Collected on purpose: the files listed above, and nothing else was gone'
    & $add 'looking for. No game programs, artwork or card database (a changed'
    & $add 'magic.exe would appear as a hash and a loud line, not as a copy; saves,'
    & $add 'decks, faces and profile from the writable folders are the exception),'
    & $add 'no documents, no browser'
    & $add 'or mail data, no passwords or keys read from anywhere, and the harness'
    & $add 'itself sent nothing over the network - it has no network code at all.'
    & $add ''
    & $add 'But do not take that as "nothing personal can be in here", because:'
    & $add '  * Screenshots show a whole monitor - the one the game was on, or the'
    & $add '    primary one when there was no game window. Whatever else was visible'
    & $add '    on it is in the picture: a document, a chat, a notification, a'
    & $add '    password manager left open. Look at them before sending this anywhere.'
    & $add '  * Logs and paths usually include your Windows user name, your folder'
    & $add '    layout, your PC model, GPU and driver, monitor setup and Windows build.'
    & $add '  * The game registry keys are quoted with Name and Email values blanked,'
    & $add '    but the rest of those keys is verbatim.'
    & $add '  * Saves, decks, faces and your player profile from this run are included,'
    & $add '    which can contain whatever name you typed into the game.'
    & $add '  * Launcher logs are copied as the launcher wrote them; this harness does'
    & $add '    not read them first to check what is in them.'
    & $add 'It is your zip, on your Desktop. Delete anything in it you do not want to'
    & $add 'send - the report still works with pieces missing.'
    Save-Text 'SUMMARY.txt' @($o)
    return @($o)
}

# ---------------------------------------------------------------------------
# Main
# ---------------------------------------------------------------------------
$script:GameDir = $null
$script:Launcher = $null
$script:LauncherDir = $PSScriptRoot
$zipPath = $null
$transcriptOn = $false
try { Start-Transcript -LiteralPath (Join-Path $script:Report 'console-transcript.txt') -Force | Out-Null; $transcriptOn = $true } catch { }

try {
    Clear-Host
    Banner 'Magic: The Gathering (1997) Restoration - TEST EVERYTHING'
    Log '  One run, as much as we can get in one sitting. Roughly 5-10 minutes'
    Log '  on its own depending on the disk and how the games behave, plus'
    Log '  however long you feel like actually playing (that part is optional'
    Log '  and by far the most valuable).'
    Log ''
    Log '  - No software installed, no admin rights asked for. The code fixes are'
    Log '    in memory, and every file in the game folder is hashed before and'
    Log '    after, so the report shows what actually changed instead of asking'
    Log '    you to trust us. Saves and your profile will change if you play.'
    Log '  - One test asks your main screen for 1024x768. The launcher should put'
    Log '    the display modes back even if the GAME crashes, and this harness'
    Log '    checks and tries again - but if this window is closed, the PC loses'
    Log '    power, or a driver refuses, nobody is left to do it. It will say so'
    Log '    and print the manual fix rather than pretend. Window positions may'
    Log '    shuffle either way; Windows does that and we cannot undo it.'
    Log '  - Best on a screen you do not mind being photographed. Screenshots show'
    Log '    a whole monitor, including anything else visible on it, and they go'
    Log '    in the report zip. Close anything private first.'
    Log '  - S skips any single test. Ctrl+C should stop the run and still let the'
    Log '    cleanup try, but you get no zip, and closing this window outright'
    Log '    skips cleanup entirely. S is the polite way out.'
    Log ''
    Log ("  Displays recorded: {0}" -f (Get-HomeDisplayText))

    # ---- launcher -------------------------------------------------------
    $script:Launcher = Find-Launcher
    if (-not $script:Launcher) {
        Log ''
        Log '  I cannot find MagicRestoration.exe next to this script or one' 'Red'
        Log '  folder up. A folder window is opening - point me at the folder' 'Red'
        Log '  it is in.' 'Red'
        $p = Pick-Folder 'Where is MagicRestoration.exe?'
        if ($p -and (Test-Path -LiteralPath (Join-Path $p 'MagicRestoration.exe'))) {
            $script:Launcher = Join-Path $p 'MagicRestoration.exe'
        }
    }
    if (-not $script:Launcher) {
        Log '  No launcher, no test. Unzip the whole thing again and keep the' 'Red'
        Log '  harness folder where it was, then double-click TEST-EVERYTHING.cmd.' 'Red'
        throw 'launcher not found'
    }
    $script:LauncherDir = Split-Path -Parent $script:Launcher
    Log "  Launcher: $script:Launcher"
    if (-not (Test-Path -LiteralPath (Join-Path $script:LauncherDir 'mtgfix.dll'))) {
        Log ''
        Log '  !! mtgfix.dll is MISSING from that folder.' 'Red'
        Log '  !! The usual reason is Defender quarantining it: it is an' 'Yellow'
        Log '  !! unsigned DLL that patches another program in memory, which is' 'Yellow'
        Log '  !! exactly what malware does too. Windows Security > Protection' 'Yellow'
        Log '  !! history > find mtgfix.dll > Actions > Allow. Then run this again.' 'Yellow'
        Log '  !! Continuing anyway - the failure itself is worth recording.' 'Yellow'
        Add-Result 'Preflight' 'mtgfix.dll MISSING' 'probably quarantined by Defender'
    }

    # ---- "downloaded from the internet" mark -----------------------------
    $marked = @()
    foreach ($f in @('MagicRestoration.exe', 'mtgfix.dll')) {
        $p = Join-Path $script:LauncherDir $f
        try { if ((Test-Path -LiteralPath $p) -and (Get-Item -LiteralPath $p -Stream Zone.Identifier -ErrorAction SilentlyContinue)) { $marked += $f } } catch { }
    }
    if ($marked.Count -gt 0) {
        Log ''
        Log ("  Windows has {0} marked as ""downloaded from the internet""." -f ($marked -join ' and ')) 'Yellow'
        Log '  That means a blue "Windows protected your PC" box on first launch,' 'Yellow'
        Log '  probably in the middle of a timed test. You can either click' 'Yellow'
        Log '  "More info" then "Run anyway" when it appears, or let me remove' 'Yellow'
        Log '  the mark from just these files, in just this folder, right now.' 'Yellow'
        Log '  (Next time: right-click the ZIP before unzipping > Properties >' 'Yellow'
        Log '   tick Unblock > OK. That avoids this particular prompt; it does not' 'Yellow'
        Log '   stop Defender taking its own view of an unsigned patcher.)' 'Yellow'
        if ((Ask-Choice 'Remove the mark from these files?' @('y','n') 'y') -eq 'y') {
            foreach ($f in $marked) {
                try { Unblock-File -LiteralPath (Join-Path $script:LauncherDir $f); Log "    unblocked $f" }
                catch { Log "    could not unblock ${f}: $($_.Exception.Message)" 'Yellow' }
            }
        } else { Log '  Left alone. Watch for the blue box.' }
    }

    # ---- game ------------------------------------------------------------
    Banner 'Step 1 of 5 - finding the game and fingerprinting it'
    $script:GameDir = Find-Game
    if (-not $script:GameDir) { throw 'game folder not chosen' }

    $already = @(Get-GamePids)
    if ($already.Count -gt 0) {
        Log ''
        Log "  A copy of the game is ALREADY running in this session (pid $($already -join ', '))." 'Yellow'
        Log '  Shandalar is single-instance: a second copy just pokes the first' 'Yellow'
        Log '  one and exits, which would make these tests lie. Close it first.' 'Yellow'
        if ((Ask-Choice 'Close exactly that copy for me?' @('y','n') 'y') -eq 'y') {
            # The PIDs listed above and no others. A fresh sweep here could
            # catch a copy started in the meantime, which nobody agreed to.
            $doomed = @()
            foreach ($id in $already) {
                try {
                    $p = Get-Process -Id $id -ErrorAction SilentlyContinue
                    if ($p) { $null = $p.Handle; $doomed += $p; $p.CloseMainWindow() | Out-Null }
                } catch { }
            }
            Start-Sleep -Seconds 4
            foreach ($p in $doomed) {
                try { $p.Refresh(); if (-not $p.HasExited) { Stop-Process -Id $p.Id -Force -ErrorAction SilentlyContinue } } catch { }
            }
            Log '  Closed that copy. Anything started since was left alone.'
        }
    }

    Log '  (The launcher remembers this folder in its own mtg-restoration.ini,'
    Log '   so later double-clicks just work. That file is ours, not the game''s.)'
    Log '  Recording the PC, the displays, and SHA-256 hashes of the originals...'
    [void](Save-SystemInfo)
    $hashesBefore = @(Get-Hashes 'before')
    # Exact verdicts, not prefixes. The old filter was -like 'NO*', and
    # PowerShell -like is case-insensitive - so assertFile.txt's "not present"
    # matched 'NO*' and a game-written log that correctly did not exist
    # contributed to UNEXPECTED BUILD. Writable-by-design rows ('n/a',
    # 'not present') are excluded by construction now: only the two judged
    # verdicts count, and the October fixture gets its own named result
    # instead of being lumped in with a genuinely unknown build.
    $wrong   = @($hashesBefore | Where-Object { $_.Match -like 'NO - *' -or $_.Match -eq 'MISSING' })
    $fixture = @($hashesBefore | Where-Object { $_.Match -like 'OCTOBER DPI TEST FIXTURE*' })
    if ($fixture.Count -gt 0) {
        Log '  FaceMaker.exe recognised: the October DPI test fixture, not the original.' 'Yellow'
        Log "  $($script:FaceMakerFixtureWarning)." 'Yellow'
        Log '  Replace it with the 76,288-byte disc original before trusting campaign' 'Yellow'
        Log '  results from this copy. Testing continues - this warns, it does not block.' 'Yellow'
        Add-Result 'Game files' 'OCTOBER FACEMAKER FIXTURE' $script:FaceMakerFixtureWarning
    }
    if ($wrong.Count -eq 0 -and $fixture.Count -eq 0) {
        Log '  All key files match the known Duels v3.0 disc, byte for byte.' 'Green'
    } elseif ($wrong.Count -gt 0) {
        Log '  Heads up - these do not match the disc build our fixes were made for:' 'Yellow'
        foreach ($w in $wrong) { Log ("    {0}: {1}" -f $w.File, $w.Match) 'Yellow' }
        Log '  Testing anyway; the launcher should refuse to patch bytes it does' 'Yellow'
        Log '  not recognise, and say so in its log.' 'Yellow'
        Add-Result 'Game files' 'UNEXPECTED BUILD' (($wrong | ForEach-Object { "$($_.File) $($_.Match)" }) -join '; ')
    }
    $uiLen = (Join-Path $script:GameDir 'UIStrings.txt').Length
    if ($uiLen -ge 128) { Log "  !! The game path is too long for the 1997 deck builder ($uiLen chars, limit 128). Expect the deck test to break." 'Red' }
    elseif ($script:GameDir -match '\s') { Log '  Note: the game path has a space in it. Untested with this engine.' 'Yellow' }
    Log '  Hashing every file in the game folder (about 600 MB - seconds on an SSD)...'
    $snapBefore = @(Get-FileSnapshot 'before')
    Log ("  {0} files and folders recorded. Reading the game registry keys (read-only)..." -f $snapBefore.Count)
    [void](Save-Registry 'before')
    [void](Take-Screenshot -Name '00-desktop-before')

    # ---- diagnose ---------------------------------------------------------
    Banner 'Step 2 of 5 - asking the launcher what it thinks'
    Log '  First --help, then'
    Log '  --diagnose, which checks the game files without playing anything.'
    Invoke-LauncherBrief -What 'help' -TimeoutSec 8
    Invoke-LauncherBrief -What 'diagnose' -TimeoutSec 90

    # ---- smoke ------------------------------------------------------------
    if ($SkipSmoke) {
        Log '  (-SkipSmoke given: no automatic tests.)'
    } else {
        Banner 'Step 3 of 5 - four automatic tests, hands off'
        Log '  Each one: launch, wait for a window, photograph it twice, close it,'
        Log '  check the screen. If one crashes we write it down and carry on.'
        Log '  S skips a test. Nothing here needs you, but watching is the fun part.'

        Invoke-SmokeTest -Tag 'A-duel-windowed' -What 'duel' -Mode 'windowed' `
            -Title 'Test A - Duel / main shell, windowed' `
            -Expect 'the Magic shell in a big 4:3 window centred above your taskbar (fix-loop 1: it used to stretch across the whole desktop with the taskbar over the bottom strip). Round mana orbs and nothing cut off at the bottom is the pass. duel_aspect=fill in the ini, or MTGFIX_DUEL_ASPECT=fill, brings the old stretched window back for comparison.'

        Invoke-SmokeTest -Tag 'B-campaign-windowed' -What 'campaign' -Mode 'windowed' `
            -Title 'Test B - Shandalar campaign, windowed' `
            -Expect 'the Shandalar title/menu in a window (1024x768 as the game sees it; Windows may scale that up on a scaled desktop), with no display mode switch. The campaign has never actually been played in this project - a menu here is real progress. A "Low Memory / Swap File" warning is a known 1997 lie about big modern disks.'

        Invoke-SmokeTest -Tag 'C-deck-windowed' -What 'deck' -Mode 'windowed' `
            -Title 'Test C - Deck builder, windowed' `
            -Expect 'the deck builder. Nobody has ever seen past its first second, so anything at all here is new information.'

        Invoke-SmokeTest -Tag 'D-campaign-fullscreen' -What 'campaign' -Mode 'fullscreen' `
            -Title 'Test D - Shandalar campaign, FULLSCREEN' `
            -Expect 'Shandalar filling the main screen at 1024x768, ideally with black bars at the sides rather than stretched wide. If the mode switch happens the screenshot will be 1024x768 - that is correct, not a mistake. If it does not, that is the finding.'
    }

    # ---- play -------------------------------------------------------------
    Banner 'Step 4 of 5 - actually playing it (optional, and the bit that matters)'
    if ($AutoOnly) {
        Log '  (-AutoOnly given: skipping.)'
    } else {
        Log '  Two short sessions, about 5 minutes each, either one skippable.'
        Log '  If you only have time for ONE, do the campaign: nobody has ever'
        Log '  got a character through FaceMaker and into the world, and that'
        Log '  is the whole ballgame for the release.'
        Log ''
        $which = Ask-Choice 'Play: b = both, c = campaign only, d = duel only, n = neither' @('b','c','d','n') 'b'

        if ($which -in @('b','d')) {
            Invoke-PlaySession -Tag 'E-duel-play' -What 'duel' -Mode 'fullscreen' `
                -Title 'Session E - you play a duel' `
                -Steps @(
                    '1. Start a Solo Duel from the shell (any deck, any opponent).',
                    '2. Play a few turns. Play a land, cast something if you can.',
                    '3. LOOK AT THE CARD ART - especially the big card window. Broken,',
                    '   smeared or missing art is the specific bug we fixed, so stare at it.',
                    '4. Check the mouse: does the pointer click where it looks like it is?',
                    '5. Listen: any sound at all? Music?',
                    '6. Save the game if the menu offers it, then quit normally.',
                    '   (Quitting normally matters - it is how we learn saves work.)'
                ) `
                -Questions @(
                    'Did a duel actually start?',
                    'Did it LOOK right (art, colours, text readable, nothing cut off)?',
                    'Was the big card art correct - not smeared, garbled or blank?',
                    'Did the mouse click exactly where the pointer was?',
                    'Was there sound?',
                    'Was there music?',
                    'Was the speed sensible (not turbo, not treacle)?',
                    'Did saving work?',
                    'Did it quit cleanly when you told it to?'
                )
        }
        if ($which -in @('b','c')) {
            Log ''
            Log '  Campaign: fullscreen is what users will get, so that is the honest'
            Log '  test. If Test D was a disaster, pick windowed and we still learn'
            Log '  whether the game itself works.'
            $m = Ask-Choice 'f = fullscreen, w = windowed' @('f','w') 'f'
            $mode = $(if ($m -eq 'w') { 'windowed' } else { 'fullscreen' })
            Invoke-PlaySession -Tag 'F-campaign-play' -What 'campaign' -Mode $mode `
                -Title 'Session F - you start a Shandalar campaign' `
                -Steps @(
                    '1. If a "Low Memory / Swap File" warning appears, dismiss it. It is',
                    '   a 1997 program misreading a modern disk, not a real problem.',
                    '2. Start a NEW character / new game.',
                    '3. FaceMaker should open. Make a face - any face - and confirm it.',
                    '   THIS HANDOFF HAS NEVER WORKED IN THIS PROJECT. If it dies, the',
                    '   exact moment it dies is the most useful thing you can tell us.',
                    '4. If you reach the world map: move around, enter a town or start',
                    '   a duel if one finds you. Two or three minutes is plenty.',
                    '5. SAVE, then quit normally.',
                    '6. Notice: is anything cut off at the edges? Is the mouse offset',
                    '   from where it looks? Stretched wide, or proper black bars?'
                ) `
                -Questions @(
                    'Did the campaign menu appear?',
                    'Did FaceMaker open?',
                    'Did you get a face made and confirmed?',
                    'Did you reach the world map?',
                    'Could you move around / enter somewhere?',
                    'Did it LOOK right (nothing cut off, colours sane, text readable)?',
                    'Did the mouse click exactly where the pointer was?',
                    'Was there sound?',
                    'Was there music?',
                    'Did saving work?',
                    'Did it quit cleanly when you told it to?'
                )
        }
        if ($which -eq 'n') { Add-Result 'Play sessions' 'SKIPPED' 'you chose neither' }
    }

    # ---- wrap up ----------------------------------------------------------
    Banner 'Step 5 of 5 - what actually changed, and packing the zip'
    Log '  Hashing the originals again and diffing the whole game folder...'
    $hashesAfter = @(Get-Hashes 'after')
    $snapAfter   = @(Get-FileSnapshot 'after')
    $diff        = Compare-Snapshots -Before $snapBefore -After $snapAfter
    foreach ($l in $diff.Lines) { Log ("  " + $l) }
    Log ("  {0} file(s) identical by SHA-256, {1} could not be hashed, {2} unexpected change(s)." -f $diff.Identical, $diff.Unhashed, $diff.Unexpected)
    if ($diff.Unexpected -gt 0) {
        Log '  !! Something outside the folders the game writes to changed. That is' 'Yellow'
        Log '  !! not supposed to happen and it is flagged in the report.' 'Yellow'
    } elseif ($diff.Unhashed -gt 0) {
        Log '  Nothing unexpected among the files we could read - but some could not' 'Yellow'
        Log '  be hashed, so this is not a clean bill of health.' 'Yellow'
    } else {
        Log '  Everything that changed was in a folder the game writes to, and every' 'Green'
        Log '  other file is identical by hash to the start of the run.' 'Green'
    }
    [void](Save-Registry 'after')
    Save-CrashEvents
    Copy-Evidence -Diff $diff
    $summary = Write-Summary -Diff $diff -HashesBefore $hashesBefore -HashesAfter $hashesAfter

    $desktop = [Environment]::GetFolderPath('Desktop')
    if (-not $desktop -or -not (Test-Path -LiteralPath $desktop)) { $desktop = $env:USERPROFILE }
    $zipPath = Join-Path $desktop ("MTG-Test-Report-" + $script:Stamp + '.zip')
    if (Test-Path -LiteralPath $zipPath) {
        $zipPath = Join-Path $desktop ("MTG-Test-Report-" + (Get-Date -Format 'yyyyMMdd-HHmmss') + '.zip')
    }
    if ($transcriptOn) { try { Stop-Transcript | Out-Null; $transcriptOn = $false } catch { } }
    Log "  Zipping it all up (screenshots, so give it a moment)..."
    try {
        Compress-Archive -Path (Join-Path $script:Report '*') -DestinationPath $zipPath -CompressionLevel Optimal -Force -ErrorAction Stop
    } catch {
        Log "  Compress-Archive failed ($($_.Exception.Message)); trying .NET directly." 'Yellow'
        try {
            Add-Type -AssemblyName System.IO.Compression.FileSystem
            if (Test-Path -LiteralPath $zipPath) { Remove-Item -LiteralPath $zipPath -Force }
            [System.IO.Compression.ZipFile]::CreateFromDirectory($script:Report, $zipPath)
        } catch {
            Log "  Could not make a zip at all: $($_.Exception.Message)" 'Red'
            Log "  The report folder itself is complete, here: $script:Report" 'Red'
            $zipPath = $null
        }
    }

    Banner 'DONE - here is the short version'
    foreach ($r in $script:Results) {
        $colour = 'Gray'
        if ($r.Result -match 'STARTED|PLAYED|RAN') { $colour = 'Green' }
        elseif ($r.Result -match 'SKIPPED') { $colour = 'DarkGray' }
        elseif ($r.Result -match 'NO WINDOW|TIMED|UNEXPECTED|RUNNING') { $colour = 'Yellow' }
        else { $colour = 'Red' }
        Write-Host ("  {0,-22} {1}" -f $r.Result, $r.Test) -ForegroundColor $colour
    }
    Log ''
    if ($zipPath -and (Test-Path -LiteralPath $zipPath)) {
        $mb = [Math]::Round((Get-Item -LiteralPath $zipPath).Length / 1MB, 1)
        Log "  ONE FILE TO SEND BACK:" 'Cyan'
        Log "    $zipPath   ($mb MB)" 'Cyan'
        Log '  Explorer is opening with it selected. Drag it into the chat.'
        Log '  (Screenshots show a whole monitor, and logs contain paths and your'
        Log '   Windows user name. Look inside before sending it anywhere -'
        Log '   SUMMARY.txt lists exactly what is in there.)'
        try { Start-Process explorer.exe -ArgumentList ('/select,"' + $zipPath + '"') } catch { }
    } else {
        Log "  Report folder: $script:Report" 'Yellow'
        try { Start-Process explorer.exe -ArgumentList ('"' + $script:Report + '"') } catch { }
    }
    Log ''
    Log '  Thank you. Whatever broke, there should be a screenshot and a log line'
    Log '  near it - and if there is not, that gap is worth knowing about too.'
}
catch {
    Log ''
    Log "  The harness itself hit a problem: $($_.Exception.Message)" 'Red'
    LogOnly "FATAL: $($_.Exception.ToString())"
    LogOnly "at: $($_.InvocationInfo.PositionMessage)"
    Log "  Whatever was collected is in: $script:Report" 'Yellow'
    Log '  Send that folder (or zip it yourself) - a partial report still helps.' 'Yellow'
    try { Save-CrashEvents } catch { }
}
finally {
    # Runs on a normal finish, on an error in this script, and usually on
    # Ctrl+C. It does NOT run if the console window is closed, the PowerShell
    # process is killed, Windows crashes or the power goes - in those cases
    # the launcher may still have restored the displays, and if it did not,
    # Display settings is the fix. Nobody should claim otherwise.
    try { [void](Restore-Display 'on the way out') } catch { }
    if ($transcriptOn) { try { Stop-Transcript | Out-Null } catch { } }
    Write-Host ''
    $canAsk = $true
    try { if ([Console]::IsInputRedirected) { $canAsk = $false } } catch { $canAsk = $false }
    if ($canAsk) { try { [void](Read-Host '  Press Enter to close this window') } catch { } }
}
