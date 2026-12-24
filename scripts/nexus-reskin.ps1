<#
.SYNOPSIS
    Installs the NEXUS OS look for Windows or undoes it.
.DESCRIPTION
    Changes settings of the signed-in user (HKEY_CURRENT_USER) and files in their
    profile. System files and sign-in are not touched.

    Only the area Glass goes further: it downloads the program Windhawk and sets
    it up with administrator rights, see scripts\windhawk.ps1.

    Before a value is changed for the first time, the original is saved to
    %LOCALAPPDATA%\NexusReskin\backup\state.json.
.PARAMETER Action
    Install or Uninstall.
.PARAMETER Mode
    Dark or Light.
.PARAMETER Skip
    Areas to leave unchanged, separated by commas: Colors, Wallpaper,
    LockScreen, Cursors, Icons, Fonts, Taskbar, Terminal, Animations, Glass.
#>
[CmdletBinding()]
param(
    [ValidateSet('Install', 'Uninstall')][string]$Action = 'Install',
    [ValidateSet('Dark', 'Light')][string]$Mode = 'Dark',
    [string]$Skip = ''
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version 2.0

$Kit = Split-Path -Parent $PSScriptRoot
$Root = Join-Path $env:LOCALAPPDATA 'NexusReskin'
$BackupDir = Join-Path $Root 'backup'
$StateFile = Join-Path $BackupDir 'state.json'
$TerminalDir = Join-Path $env:LOCALAPPDATA 'Microsoft\Windows Terminal\Fragments\NexusReskin'
$FontDir = Join-Path $env:LOCALAPPDATA 'Microsoft\Windows\Fonts'
$FontKey = 'Software\Microsoft\Windows NT\CurrentVersion\Fonts'
$Themes = 'Software\Microsoft\Windows\CurrentVersion\Themes'
$Explorer = 'Software\Microsoft\Windows\CurrentVersion\Explorer'
$Dwm = 'Software\Microsoft\Windows\DWM'
$Delivery = 'Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'
$script:Problems = 0
$script:Notes = @()

# Colors from desktop/nexus-ui. Windows shows the shade "Light2" as the accent color
# in dark mode and "Dark1" in light mode. That is where the two accents of NEXUS OS
# go, #56cfc4 and #0b6e69.
$AccentRamp = '#a9e8e1', '#56cfc4', '#35a59c', '#1f8a83', '#0b6e69', '#0c454e', '#06201e', '#56cfc4'
$TitleBars = @{
    Dark  = @{ Active = '#0f1416'; Inactive = '#182023' }
    Light = @{ Active = '#f3f5f6'; Inactive = '#ffffff' }
}
# Glass as in docs/DESIGN_SYSTEM.md: at least 78% tint (C7) above other windows.
$GlassColors = @{
    Dark  = @{ GLASS = '#C7202E3A'; SOLID = '#182023'; RIM_LIGHT = '#99E6FFFB'; RIM_SOFT = '#26E6FFFB'; RIM = '#33E6FFFB'; FIELD = '#990F1416'; ACCENT = '#56CFC4'; MUTED = '#A5B3B9' }
    Light = @{ GLASS = '#C7FFFFFF'; SOLID = '#FFFFFF'; RIM_LIGHT = '#E6FFFFFF'; RIM_SOFT = '#66D5DCDF'; RIM = '#997F9299'; FIELD = '#99F3F5F6'; ACCENT = '#0B6E69'; MUTED = '#4D5B61' }
}

function Write-Step([string]$Text) { Write-Host "  - $Text" }
function Write-Problem([string]$Text) { $script:Problems++; $script:Notes = @($script:Notes) + $Text; Write-Warning $Text }

# --- Backup ------------------------------------------------------------------

function New-State {
    [pscustomobject]@{ version = 1; created = (Get-Date).ToString('s'); values = @(); keys = @(); files = @(); wallpaper = $null; lockscreen = $null }
}

function Read-State {
    if (Test-Path -LiteralPath $StateFile) {
        return [IO.File]::ReadAllText($StateFile) | ConvertFrom-Json
    }
    return $null
}

function Save-State {
    # Write a complete new file first, then swap: an interruption leaves the old backup intact.
    $temporary = "$StateFile.new"
    [IO.File]::WriteAllText($temporary, ($script:State | ConvertTo-Json -Depth 6))
    if ([IO.File]::Exists($StateFile)) { [IO.File]::Replace($temporary, $StateFile, [NullString]::Value) }
    else { [IO.File]::Move($temporary, $StateFile) }
}

function Get-UserValue([string]$Key, [string]$Name) {
    $handle = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey($Key)
    if ($null -eq $handle) { return $null }
    try { return $handle.GetValue($Name, $null, 'DoNotExpandEnvironmentNames') } finally { $handle.Close() }
}

function Backup-UserValue([string]$Key, [string]$Name) {
    foreach ($entry in $script:State.values) {
        if ($entry.key -eq $Key -and $entry.name -eq $Name) { return }
    }
    $record = [pscustomobject]@{ key = $Key; name = $Name; exists = $false; kind = $null; data = $null }
    $handle = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey($Key)
    if ($null -ne $handle) {
        try {
            $data = $handle.GetValue($Name, $null, 'DoNotExpandEnvironmentNames')
            if ($null -ne $data) {
                $record.exists = $true
                $record.kind = $handle.GetValueKind($Name).ToString()
                $record.data = if ($record.kind -eq 'Binary') { [Convert]::ToBase64String($data) } else { $data }
            }
        } finally { $handle.Close() }
    }
    # Keys that did not exist yet are deleted again on uninstall.
    $part = $Key
    while ($part) {
        $handle = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey($part)
        if ($null -ne $handle) { $handle.Close(); break }
        if ($script:State.keys -notcontains $part) { $script:State.keys = @($script:State.keys) + $part }
        $part = Split-Path -Parent $part
    }
    $script:State.values = @($script:State.values) + $record
    Save-State
}

function Write-UserValue([string]$Key, [string]$Name, $Data, [string]$Kind) {
    $handle = [Microsoft.Win32.Registry]::CurrentUser.CreateSubKey($Key)
    try { $handle.SetValue($Name, $Data, [Microsoft.Win32.RegistryValueKind]$Kind) } finally { $handle.Close() }
}

function Set-UserValue([string]$Key, [string]$Name, $Data, [string]$Kind = 'DWord') {
    Backup-UserValue $Key $Name
    Write-UserValue $Key $Name $Data $Kind
}

function Restore-UserValue($Record) {
    if ($Record.exists) {
        $data = switch ($Record.kind) {
            'Binary' { , [Convert]::FromBase64String($Record.data) }
            'DWord' { [int]$Record.data }
            'QWord' { [long]$Record.data }
            'MultiString' { , [string[]]$Record.data }
            default { [string]$Record.data }
        }
        Write-UserValue $Record.key $Record.name $data $Record.kind
        return
    }
    $handle = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey($Record.key, $true)
    if ($null -ne $handle) {
        try { $handle.DeleteValue($Record.name, $false) } finally { $handle.Close() }
    }
}

# --- Windows APIs --------------------------------------------------------------

function Import-Native {
    if ('NexusReskin.Native' -as [type]) { return }
    Add-Type -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;
namespace NexusReskin {
    [ComImport, Guid("B92B56A9-8B55-4E14-9A89-0199BBB6F93B"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IDesktopWallpaper {
        void SetWallpaper([MarshalAs(UnmanagedType.LPWStr)] string monitor, [MarshalAs(UnmanagedType.LPWStr)] string file);
        [return: MarshalAs(UnmanagedType.LPWStr)] string GetWallpaper([MarshalAs(UnmanagedType.LPWStr)] string monitor);
        [return: MarshalAs(UnmanagedType.LPWStr)] string GetMonitorDevicePathAt(uint index);
        uint GetMonitorDevicePathCount();
        void GetMonitorRECT([MarshalAs(UnmanagedType.LPWStr)] string monitor, IntPtr rect);
        void SetBackgroundColor(uint color);
        uint GetBackgroundColor();
        void SetPosition(int position);
        int GetPosition();
    }
    [ComImport, Guid("C2CF3110-460E-4FC1-B9D0-8A1C0C9CC4BD")] class DesktopWallpaper { }

    public static class Native {
        [DllImport("user32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
        static extern bool SystemParametersInfo(uint action, uint param, string text, uint flags);
        [DllImport("user32.dll", EntryPoint = "SystemParametersInfoW")]
        static extern bool SetParameter(uint action, uint param, IntPtr value, uint flags);
        [DllImport("user32.dll", EntryPoint = "SystemParametersInfoW")]
        static extern bool SetAnimation(uint action, uint param, int[] value, uint flags);
        [DllImport("user32.dll", CharSet = CharSet.Unicode)]
        static extern IntPtr SendMessageTimeout(IntPtr window, uint message, IntPtr w, string l, uint flags, uint timeout, out IntPtr result);
        [DllImport("user32.dll")]
        static extern bool SetSysColors(int count, int[] elements, int[] colors);
        [DllImport("shell32.dll")]
        static extern void SHChangeNotify(int id, uint flags, IntPtr a, IntPtr b);
        [DllImport("gdi32.dll", CharSet = CharSet.Unicode)]
        public static extern int AddFontResource(string file);
        [DllImport("gdi32.dll", CharSet = CharSet.Unicode)]
        public static extern bool RemoveFontResource(string file);

        static IDesktopWallpaper Desktop() { return (IDesktopWallpaper)new DesktopWallpaper(); }
        public static int GetPosition() { return Desktop().GetPosition(); }
        public static string[][] GetWallpapers() {
            var desktop = Desktop();
            var found = new List<string[]>();
            for (uint i = 0; i < desktop.GetMonitorDevicePathCount(); i++) {
                string monitor = desktop.GetMonitorDevicePathAt(i);
                if (String.IsNullOrEmpty(monitor)) continue;
                try { found.Add(new[] { monitor, desktop.GetWallpaper(monitor) }); } catch (COMException) { }
            }
            return found.ToArray();
        }
        public static void SetWallpaper(string monitor, string file) { Desktop().SetWallpaper(monitor, file); }
        public static void SetPosition(int position) { Desktop().SetPosition(position); }
        public static bool SetWallpaperSimple(string file) { return SystemParametersInfo(0x14, 0, file, 3); }
        public static void ReloadCursors() { SystemParametersInfo(0x57, 0, null, 2); }
        public static void SetColors(int[] elements, int[] colors) { SetSysColors(elements.Length, elements, colors); }
        public static void EnableAnimations() {
            // Menus, combo boxes, smooth scrolling, fades, tooltips and controls.
            foreach (uint action in new uint[] { 0x1003, 0x1005, 0x1007, 0x1013, 0x1015, 0x1017, 0x1019, 0x1043 })
                SetParameter(action, 0, new IntPtr(1), 3);
            SetAnimation(0x49, 8, new[] { 8, 1 }, 3);
        }
        public static void Announce() {
            IntPtr result;
            foreach (var area in new[] { "ImmersiveColorSet", "WindowMetrics", "TraySettings" })
                SendMessageTimeout((IntPtr)0xffff, 0x1a, IntPtr.Zero, area, 2, 1000, out result);
            SHChangeNotify(0x08000000, 0, IntPtr.Zero, IntPtr.Zero);
        }
        public static void AnnounceIcons() {
            IntPtr result;
            SendMessageTimeout((IntPtr)0xffff, 0x1a, (IntPtr)0x2a, "WindowMetrics", 2, 2000, out result);
        }
        public static void AnnounceFonts() {
            IntPtr result;
            SendMessageTimeout((IntPtr)0xffff, 0x1d, IntPtr.Zero, null, 2, 1000, out result);
        }
    }
}
'@
}

function Wait-Async($Operation, [type]$ResultType) {
    # Windows PowerShell can only wait for WinRT calls in this roundabout way.
    $isAction = $null -eq $ResultType
    $interface = if ($isAction) { 'IAsyncAction' } else { 'IAsyncOperation`1' }
    $method = [System.WindowsRuntimeSystemExtensions].GetMethods() | Where-Object {
        $_.Name -eq 'AsTask' -and $_.GetParameters().Count -eq 1 -and $_.GetParameters()[0].ParameterType.Name -eq $interface
    } | Select-Object -First 1
    if (-not $isAction) { $method = $method.MakeGenericMethod($ResultType) }
    $task = $method.Invoke($null, @($Operation))
    if (-not $task.Wait(20000)) { throw 'The lock screen took too long to respond.' }
    if (-not $isAction) { return $task.Result }
}

function Set-LockScreenImage([string]$File) {
    Add-Type -AssemblyName System.Runtime.WindowsRuntime
    $null = [Windows.System.UserProfile.LockScreen, Windows.System.UserProfile, ContentType = WindowsRuntime]
    $null = [Windows.Storage.StorageFile, Windows.Storage, ContentType = WindowsRuntime]
    $image = Wait-Async ([Windows.Storage.StorageFile]::GetFileFromPathAsync($File)) ([Windows.Storage.StorageFile])
    Wait-Async ([Windows.System.UserProfile.LockScreen]::SetImageFileAsync($image)) $null
}

function Backup-LockScreen {
    if ($null -ne $script:State.lockscreen) { return }
    foreach ($name in 'RotatingLockScreenEnabled', 'RotatingLockScreenOverlayEnabled', 'SubscribedContent-338387Enabled') {
        Backup-UserValue $Delivery $name
    }
    Add-Type -AssemblyName System.Runtime.WindowsRuntime
    $null = [Windows.System.UserProfile.LockScreen, Windows.System.UserProfile, ContentType = WindowsRuntime]
    $copy = $null; $reason = 'Windows does not report a picture.'
    try {
        $stream = [Windows.System.UserProfile.LockScreen]::GetImageStream()
        if ($null -ne $stream) {
            $file = Join-Path $BackupDir 'lockscreen-original.jpg'
            $reader = [System.IO.WindowsRuntimeStreamExtensions]::AsStreamForRead($stream.GetInputStreamAt(0))
            $target = [IO.File]::Create($file)
            try { $reader.CopyTo($target) } finally { $target.Close(); $reader.Dispose() }
            if ((Get-Item -LiteralPath $file).Length -gt 0) { $copy = $file }
        }
    } catch { $reason = $_.Exception.Message }
    # With Windows Spotlight there is no picture of the user's own. Turning Spotlight back on later is enough.
    if ($null -eq $copy -and -not (Get-UserValue $Delivery 'RotatingLockScreenEnabled')) { throw "The current lock screen picture could not be backed up. $reason" }
    $script:State.lockscreen = [pscustomobject]@{ file = $copy }
    Save-State
}

# --- Color conversion ----------------------------------------------------------

function ConvertTo-Bytes([string]$Hex) {
    , [byte[]](1, 3, 5 | ForEach-Object { [Convert]::ToByte($Hex.Substring($_, 2), 16) })
}

# Windows stores some accent colors as AABBGGRR and others as AARRGGBB.
function ConvertTo-Abgr([string]$Hex) {
    $rgb = ConvertTo-Bytes $Hex
    [BitConverter]::ToInt32([byte[]]($rgb[0], $rgb[1], $rgb[2], 255), 0)
}

function ConvertTo-Argb([string]$Hex, [byte]$Alpha) {
    $rgb = ConvertTo-Bytes $Hex
    [BitConverter]::ToInt32([byte[]]($rgb[2], $rgb[1], $rgb[0], $Alpha), 0)
}

function Update-SystemColors {
    # Applies the classic colors from the registry to the running session at once.
    $elements = @{ Hilight = 13; HilightText = 14; HotTrackingColor = 26; MenuHilight = 29 }
    $ids = @(); $colors = @()
    foreach ($name in $elements.Keys) {
        $text = Get-UserValue 'Control Panel\Colors' $name
        if ("$text" -match '^(\d+) (\d+) (\d+)$') {
            $ids += $elements[$name]
            $colors += [int]$Matches[1] + 256 * [int]$Matches[2] + 65536 * [int]$Matches[3]
        }
    }
    if ($ids.Count) { [NexusReskin.Native]::SetColors([int[]]$ids, [int[]]$colors) }
}

function Set-WindowColors($Values) {
    # After a color change, Explorer recalculates these values from the accent with a delay and
    # overwrites them. So keep writing until they stay put for three seconds.
    $calm = 0
    for ($i = 0; $i -lt 20 -and $calm -lt 3; $i++) {
        $changed = $false
        foreach ($value in $Values) {
            if ((Get-UserValue $value.key $value.name) -ne $value.data) {
                Write-UserValue $value.key $value.name $value.data 'DWord'
                $changed = $true
            }
        }
        $calm = if ($changed) { 0 } else { $calm + 1 }
        Start-Sleep -Seconds 1
    }
    if ($calm -lt 3) { Write-Problem 'Windows keeps overwriting the color of the title bars.' }
}

# --- Areas ---------------------------------------------------------------------

function Install-Colors {
    # Back up everything before anything changes: Explorer adapts the DWM colors to the accent at once.
    foreach ($name in 'AccentColor', 'AccentColorInactive', 'ColorPrevalence', 'ColorizationColor', 'ColorizationAfterglow') { Backup-UserValue $Dwm $name }
    $light = [int]($Mode -eq 'Light')
    Set-UserValue "$Themes\Personalize" 'AppsUseLightTheme' $light
    Set-UserValue "$Themes\Personalize" 'SystemUsesLightTheme' $light
    Set-UserValue "$Themes\Personalize" 'EnableTransparency' 1
    Set-UserValue "$Themes\Personalize" 'ColorPrevalence' 0
    Set-UserValue 'Control Panel\Desktop' 'AutoColorization' 0

    $palette = [byte[]]($AccentRamp | ForEach-Object { (ConvertTo-Bytes $_) + [byte]255 })
    $palette[31] = 0
    Set-UserValue "$Explorer\Accent" 'AccentPalette' $palette 'Binary'
    Set-UserValue "$Explorer\Accent" 'AccentColorMenu' (ConvertTo-Abgr $AccentRamp[3])
    Set-UserValue "$Explorer\Accent" 'StartColorMenu' (ConvertTo-Abgr $AccentRamp[4])

    # Title bars use the background color, not the accent, as in the color schemes of NEXUS OS.
    Set-UserValue $dwm 'ColorPrevalence' 1
    Set-UserValue $dwm 'AccentColor' (ConvertTo-Abgr $TitleBars[$Mode].Active)
    Set-UserValue $dwm 'AccentColorInactive' (ConvertTo-Abgr $TitleBars[$Mode].Inactive)
    Set-UserValue $dwm 'ColorizationColor' (ConvertTo-Argb $AccentRamp[3] 0xc4)
    Set-UserValue $dwm 'ColorizationAfterglow' (ConvertTo-Argb $AccentRamp[3] 0xc4)

    foreach ($name in 'Hilight', 'MenuHilight', 'HotTrackingColor') {
        Set-UserValue 'Control Panel\Colors' $name '11 110 105' 'String'
    }
    Set-UserValue 'Control Panel\Colors' 'HilightText' '255 255 255' 'String'
    Update-SystemColors
}

function Install-Wallpaper {
    $desktop = 'Control Panel\Desktop'
    foreach ($name in 'WallPaper', 'WallpaperStyle', 'TileWallpaper') { Backup-UserValue $desktop $name }
    Backup-UserValue "$Explorer\Wallpapers" 'BackgroundType'
    if ($null -eq $script:State.wallpaper) {
        $copy = $null
        $transcoded = Join-Path $env:APPDATA 'Microsoft\Windows\Themes\TranscodedWallpaper'
        if (Test-Path -LiteralPath $transcoded) {
            $copy = Join-Path $BackupDir 'wallpaper-original.jpg'
            Copy-Item -LiteralPath $transcoded -Destination $copy -Force
        }
        $monitors = @(); $position = $null
        try {
            $position = [NexusReskin.Native]::GetPosition()
            $monitors = @(foreach ($pair in [NexusReskin.Native]::GetWallpapers()) {
                    $saved = $null
                    if ($pair[1] -and (Test-Path -LiteralPath $pair[1])) {
                        $saved = Join-Path $BackupDir "wallpaper-monitor-$($monitors.Count)-$([guid]::NewGuid().ToString('N')).jpg"
                        Copy-Item -LiteralPath $pair[1] -Destination $saved
                    }
                    [pscustomobject]@{ id = $pair[0]; file = $pair[1]; copy = $saved }
                })
        } catch { Write-Verbose "Wallpaper per monitor not readable: $_" }
        $script:State.wallpaper = [pscustomobject]@{ copy = $copy; position = $position; monitors = $monitors }
        Save-State
    }
    $file = Join-Path $Root "assets\wallpapers\nexus-$($Mode.ToLower()).png"
    Write-UserValue $desktop 'WallpaperStyle' '10' 'String'
    Write-UserValue $desktop 'TileWallpaper' '0' 'String'
    if (-not [NexusReskin.Native]::SetWallpaperSimple($file)) { throw 'Windows did not accept the picture.' }
    if (Get-Process 'wallpaper32', 'wallpaper64', 'livelywpf', 'lively' -ErrorAction SilentlyContinue) {
        Write-Problem 'A program for animated wallpapers, such as Wallpaper Engine, is running and covers the Nexus picture. Close it to see the picture.'
    }
}

function Resolve-Picture([string]$File, [string]$Copy) {
    # TranscodedWallpaper is the cache of Windows. By now it holds the Nexus picture.
    $cache = Join-Path $env:APPDATA 'Microsoft\Windows\Themes\Transcoded'
    if (-not $File.StartsWith($cache, [StringComparison]::OrdinalIgnoreCase) -and (Test-Path -LiteralPath $File)) { return $File }
    if (-not $Copy -or -not (Test-Path -LiteralPath $Copy)) { throw "The previous picture is missing: $File" }
    # The copy has to survive the cleanup.
    $folder = [Environment]::GetFolderPath('MyPictures')
    $number = 1
    do { $target = Join-Path $folder "Wallpaper before Nexus $number.jpg"; $number++ } while (Test-Path -LiteralPath $target)
    Copy-Item -LiteralPath $Copy -Destination $target
    Write-Step "The previous wallpaper is now here: $target"
    return $target
}

function Restore-Wallpaper {
    $saved = $script:State.wallpaper
    if ($null -eq $saved) { return }
    $files = @($saved.monitors | ForEach-Object { $_.file } | Select-Object -Unique)
    if ($files.Count -gt 1) {
        # Unplugged monitors are not an error as long as the others get their picture back.
        $present = @([NexusReskin.Native]::GetWallpapers() | ForEach-Object { $_[0] })
        foreach ($monitor in $saved.monitors) {
            if ($monitor.file -and $present -contains $monitor.id) {
                [NexusReskin.Native]::SetWallpaper($monitor.id, (Resolve-Picture $monitor.file "$($monitor.copy)"))
            }
        }
    } else {
        $original = "$(Get-UserValue 'Control Panel\Desktop' 'WallPaper')"
        if ($original) { $original = Resolve-Picture $original "$($saved.copy)" }
        if (-not [NexusReskin.Native]::SetWallpaperSimple($original)) { throw 'Windows did not accept the picture.' }
    }
    if ($null -ne $saved.position) { [NexusReskin.Native]::SetPosition([int]$saved.position) }
}

function Install-LockScreen {
    $first = $null -eq $script:State.lockscreen
    Backup-LockScreen
    try {
        # Otherwise Windows Spotlight would replace the picture again.
        foreach ($name in 'RotatingLockScreenEnabled', 'RotatingLockScreenOverlayEnabled') {
            if (Get-UserValue $Delivery $name) { Write-UserValue $Delivery $name 0 'DWord' }
        }
        Set-LockScreenImage (Join-Path $Root "assets\wallpapers\nexus-lockscreen-$($Mode.ToLower()).png")
    } catch {
        # The picture is still the old one, only Spotlight has to be turned back on.
        if ($first) {
            foreach ($record in $script:State.values) { if ($record.key -eq $Delivery) { Restore-UserValue $record } }
            $script:State.lockscreen = $null
            Save-State
        }
        throw
    }
}

function Install-Cursors {
    $files = [ordered]@{
        Arrow = 'arrow.cur'; Help = 'help.cur'; AppStarting = 'working.ani'; Wait = 'busy.ani'; Crosshair = 'crosshair.cur'
        IBeam = 'ibeam.cur'; NWPen = 'pen.cur'; No = 'no.cur'; SizeNS = 'size-ns.cur'; SizeWE = 'size-we.cur'
        SizeNWSE = 'size-nwse.cur'; SizeNESW = 'size-nesw.cur'; SizeAll = 'size-all.cur'; UpArrow = 'up.cur'
        Hand = 'hand.cur'; Pin = 'pin.cur'; Person = 'person.cur'
    }
    $key = 'Control Panel\Cursors'
    $paths = @()
    foreach ($role in $files.Keys) {
        $path = Join-Path $Root "assets\cursors\nexus-$($files[$role])"
        $paths += $path
        Set-UserValue $key $role $path 'ExpandString'
    }
    Set-UserValue $key '' 'NEXUS' 'String'
    Set-UserValue $key 'Scheme Source' 1
    Set-UserValue "$key\Schemes" 'NEXUS' ($paths -join ',') 'ExpandString'
    [NexusReskin.Native]::ReloadCursors()
}

function Install-Icons {
    $icons = Join-Path $Root 'assets\icons'
    $clsid = "$Explorer\CLSID"
    Set-UserValue "$clsid\{20D04FE0-3AEA-1069-A2D8-08002B30309D}\DefaultIcon" '' "$icons\this-pc.ico,0" 'ExpandString'
    Set-UserValue "$clsid\{59031A47-3F72-44A7-89C5-5595FE6B30EE}\DefaultIcon" '' "$icons\user-folder.ico,0" 'ExpandString'
    Set-UserValue "$clsid\{F02C1A0D-BE21-4350-88B0-7367FC96EF3C}\DefaultIcon" '' "$icons\network.ico,0" 'ExpandString'
    $bin = "$clsid\{645FF040-5081-101B-9F08-00AA002F954E}\DefaultIcon"
    # Windows writes the current state here itself. "Empty" is a safe start.
    Set-UserValue $bin '' "$icons\recycle-empty.ico,0" 'ExpandString'
    Set-UserValue $bin 'empty' "$icons\recycle-empty.ico,0" 'ExpandString'
    Set-UserValue $bin 'full' "$icons\recycle-full.ico,0" 'ExpandString'
}

function Test-InterInstalled {
    # Entries made by this reskin itself do not count.
    foreach ($hive in [Microsoft.Win32.Registry]::LocalMachine, [Microsoft.Win32.Registry]::CurrentUser) {
        $handle = $hive.OpenSubKey($FontKey)
        if ($null -eq $handle) { continue }
        try {
            foreach ($name in $handle.GetValueNames()) {
                if ($name -match '^Inter( Regular)? \(' -and "$($handle.GetValue($name))" -notlike '*NexusReskin-Inter*') { return $true }
            }
        } finally { $handle.Close() }
    }
    return $false
}

function Install-Fonts {
    if (-not (Test-InterInstalled)) {
        $null = New-Item -ItemType Directory -Path $FontDir -Force
        $styles = [ordered]@{ 'Inter (OpenType)' = 'Regular'; 'Inter Italic (OpenType)' = 'Italic'; 'Inter Bold (OpenType)' = 'Bold'; 'Inter Bold Italic (OpenType)' = 'BoldItalic' }
        foreach ($name in $styles.Keys) {
            $target = Join-Path $FontDir "NexusReskin-Inter-$($styles[$name]).otf"
            if ($script:State.files -notcontains $target) {
                $script:State.files = @($script:State.files) + $target
                Save-State
            }
            if (-not (Test-Path -LiteralPath $target)) {
                Copy-Item -LiteralPath (Join-Path $Root "assets\fonts\Inter-$($styles[$name]).otf") -Destination $target
            }
            Set-UserValue $FontKey $name $target 'String'
            $null = [NexusReskin.Native]::AddFontResource($target)
        }
        [NexusReskin.Native]::AnnounceFonts()
    }
    # LOGFONTW: 28 bytes of size and style, then 64 bytes of name. Only the name is replaced.
    $face = New-Object byte[] 64
    $text = [Text.Encoding]::Unicode.GetBytes('Inter')
    [Array]::Copy($text, $face, $text.Length)
    $metrics = 'Control Panel\Desktop\WindowMetrics'
    foreach ($name in 'CaptionFont', 'SmCaptionFont', 'MenuFont', 'StatusFont', 'MessageFont', 'IconFont') {
        $data = Get-UserValue $metrics $name
        if ($data -isnot [byte[]] -or $data.Length -ne 92) { continue }
        $changed = [byte[]]$data.Clone()
        [Array]::Copy($face, 0, $changed, 28, 64)
        Set-UserValue $metrics $name $changed 'Binary'
    }
}

function Install-Taskbar {
    # Centered, like the dock of NEXUS OS.
    Set-UserValue "$Explorer\Advanced" 'TaskbarAl' 1
}

function Install-Terminal {
    $null = New-Item -ItemType Directory -Path $TerminalDir -Force
    Copy-Item -LiteralPath (Join-Path $Kit 'terminal\nexus.json') -Destination $TerminalDir -Force
}

function Install-Animations {
    # Windows writes the first two values itself as soon as the switches are set.
    Backup-UserValue 'Control Panel\Desktop' 'UserPreferencesMask'
    Backup-UserValue 'Control Panel\Desktop\WindowMetrics' 'MinAnimate'
    [NexusReskin.Native]::EnableAnimations()
    Set-UserValue "$Explorer\Advanced" 'TaskbarAnimations' 1
    # Submenus otherwise take 400 ms to open.
    Set-UserValue 'Control Panel\Desktop' 'MenuShowDelay' '120' 'String'
}

function Invoke-Windhawk([string]$What) {
    $file = Join-Path $Root 'scripts\windhawk.ps1'
    $arguments = "-NoProfile -ExecutionPolicy Bypass -File `"$file`" -Action $What -Root `"$Root`""
    $shell = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
    try {
        $process = Start-Process $shell $arguments -Verb RunAs -WindowStyle Hidden -PassThru -Wait
    } catch {
        throw 'Administrator rights were not granted.'
    }
    $log = Join-Path $BackupDir 'windhawk.log'
    if (Test-Path -LiteralPath $log) { 
        foreach ($line in [IO.File]::ReadAllLines($log)) {
            if ($line -like 'Warning: *') { Write-Problem $line.Substring(9) } else { Write-Host "      $line" }
        }
    }
    if ($process.ExitCode -ne 0) { throw 'Windhawk was not set up or removed completely. The reason is shown above.' }
}

function Clear-IconCache {
    # Otherwise Explorer keeps showing pictures it cached earlier. Windows restarts it by itself.
    Stop-Process -Name explorer -Force -ErrorAction SilentlyContinue
    for ($i = 0; $i -lt 8; $i++) {
        Remove-Item "$env:LOCALAPPDATA\Microsoft\Windows\Explorer\iconcache_*.db", "$env:LOCALAPPDATA\IconCache.db" -Force -ErrorAction SilentlyContinue
        Start-Sleep -Milliseconds 150
    }
    for ($i = 0; $i -lt 8 -and -not (Get-Process explorer -ErrorAction SilentlyContinue); $i++) { Start-Sleep -Seconds 1 }
    if (-not (Get-Process explorer -ErrorAction SilentlyContinue)) { Start-Process explorer.exe }
    # The mod arrives shortly after the start. Explorer drops what it has read until then when the icon size changes.
    if ($Action -eq 'Install') {
        for ($i = 0; $i -lt 20; $i++) {
            if (@(Get-Process explorer -ErrorAction SilentlyContinue | ForEach-Object { try { $_.Modules.ModuleName } catch { } } | Where-Object { $_ -like 'icon-resource-redirect_*' }).Count) { break }
            Start-Sleep -Seconds 1
        }
    }
    Start-Sleep -Seconds 3
    $metrics = 'HKCU:\Control Panel\Desktop\WindowMetrics'
    $size = Get-UserValue 'Control Panel\Desktop\WindowMetrics' 'Shell Icon Size'
    $null = New-ItemProperty $metrics 'Shell Icon Size' -Value '31' -PropertyType String -Force
    [NexusReskin.Native]::AnnounceIcons()
    if ($null -eq $size) { Remove-ItemProperty $metrics 'Shell Icon Size' } else { Set-ItemProperty $metrics 'Shell Icon Size' $size }
    [NexusReskin.Native]::AnnounceIcons()
    Start-Sleep -Seconds 2
}

function Install-Glass {
    Write-Host '  Windhawk is being downloaded and set up. Windows will ask for administrator rights.'
    Write-Host '  This takes about two minutes. The taskbar may disappear for a moment ...'
    Invoke-Windhawk 'Install'
    Clear-IconCache
}

# --- Main steps ----------------------------------------------------------------

function Get-ShellApps {
    # Every PC knows the same program by its own ID. The Start menu and the taskbar tell us the local ones.
    $apps = @()
    try { $apps += Get-StartApps | ForEach-Object { [pscustomobject]@{ Name = $_.Name; Id = $_.AppID; Dock = $false } } } catch { }
    try {
        Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes
        $id = [Windows.Automation.AutomationElement]::AutomationIdProperty
        foreach ($class in 'Shell_TrayWnd', 'Shell_SecondaryTrayWnd') {
            $match = New-Object Windows.Automation.PropertyCondition ([Windows.Automation.AutomationElement]::ClassNameProperty), $class
            foreach ($bar in [Windows.Automation.AutomationElement]::RootElement.FindAll('Children', $match)) {
                foreach ($button in $bar.FindAll('Descendants', [Windows.Automation.Condition]::TrueCondition)) {
                    $value = [string]$button.GetCurrentPropertyValue($id)
                    if ($value.StartsWith('Appid: ')) { $apps += [pscustomobject]@{ Name = $button.Current.Name; Id = $value.Substring(7); Dock = $true } }
                }
            }
        }
    } catch { Write-Host "  - Taskbar not readable: $($_.Exception.Message)" }
    return $apps
}

function Get-AppIds($App, $Known) {
    # A match is the known ID, the file name at the end of a path or the name, in the taskbar with a suffix such as "pinned" in the language of Windows.
    $ids = @($App.appId)
    $name = if ($App.PSObject.Properties['name']) { $App.name }
    foreach ($item in $Known) {
        $file = ($item.Id -split '\\')[-1]
        $named = $name -and $item.Name -match "^$([regex]::Escape($name))$(if ($item.Dock) { '( [-–] .*| \S+)?' })$"
        if (($item.Id.Contains('\') -and $App.exe -contains $file) -or $named) { $ids += $item.Id }
    }
    # IDs with characters that have a meaning in the rules of the mod are practically nonexistent and are skipped.
    return @($ids | Where-Object { $_ -and $_ -notmatch '[\[\]>,@#\r\n]' } | Select-Object -Unique)
}

function Get-AppIconSettings {
    # windhawk\apps.json lists the programs for each icon. The rules for the dock, Start menu and Explorer are built from it.
    $dock = ''; $start = ''; $files = ''
    $known = @(Get-ShellApps); $used = @()
    foreach ($app in ([IO.File]::ReadAllText((Join-Path $Root 'windhawk\apps.json')) | ConvertFrom-Json)) {
        $icon = Join-Path $Root "assets\apps\$($app.icon)"
        $ids = @(Get-AppIds $app $known); $used += $ids
        foreach ($id in $ids) {
            $button = "Taskbar.TaskListButton[AutomationProperties.AutomationId=Appid: $id]"
            $dock += "  - target: $button > Taskbar.TaskListLabeledButtonPanel#IconPanel > Image#Icon, $button > Grid#IconPanel > Image#Icon`n    styles:`n      - Source=$icon.png`n"
            $kind = if ($id.Contains('!')) { 'P' } else { 'W' }
            $start += "  - target: GridViewItem[AutomationProperties.AutomationId=tile-$kind~$id] > Border#ContentBorder > Grid#DroppedFlickerWorkaroundWrapper > ContentPresenter > Grid > StartMenu.PinnedListTile > Grid#Root > Grid#LogoContainer > Image#Logo`n    styles:`n      - Source=$icon.png`n"
        }
        foreach ($file in $app.exe) { $files += "  - original: '*\$file'`n    redirect: '$("$icon.ico".Replace("'", "''"))'`n" }
    }
    $plain = @($known | Where-Object { $_.Dock -and $used -notcontains $_.Id } | ForEach-Object { "$($_.Name) ($($_.Id))" } | Select-Object -Unique)
    if ($plain.Count) { Write-Host "  - In the taskbar without a Nexus icon: $($plain -join '; ')" }
    return @{ '1-taskbar.yaml' = $dock; '2-start-menu.yaml' = $start; '5-icons.yaml' = $files }
}

function Copy-Kit {
    # The copy in the profile makes the reskin independent of the downloaded folder.
    $null = New-Item -ItemType Directory -Path $BackupDir -Force
    if ($Kit -ne $Root) {
        # Explorer keeps these files open. They can still be renamed, but not overwritten.
        foreach ($name in 'nexus-icons.dll', 'nexus-shell.dll') {
            $library = Join-Path $Root "assets\icons\$name"
            if (Test-Path -LiteralPath $library) { Move-Item -LiteralPath $library "$library.$(Get-Random)" }
            Get-ChildItem -Path "$library.*" -ErrorAction SilentlyContinue | Remove-Item -Force -ErrorAction SilentlyContinue
        }
        foreach ($folder in 'assets', 'scripts', 'terminal', 'windhawk') {
            Copy-Item -LiteralPath (Join-Path $Kit $folder) -Destination $Root -Recurse -Force
        }
        Copy-Item -LiteralPath (Join-Path $Kit 'Uninstall.cmd') -Destination $Root -Force
    }
    # The templates become Windhawk settings with the colors of the chosen mode.
    $values = $GlassColors[$Mode] + @{ NEXUS = [Security.SecurityElement]::Escape($Root); FOLDER = $Root.Replace("'", "''") }
    $icons = Get-AppIconSettings
    foreach ($file in Get-ChildItem -LiteralPath (Join-Path $Root 'windhawk\templates') -Filter '*.yaml') {
        $text = [IO.File]::ReadAllText($file.FullName)
        foreach ($name in $values.Keys) { $text = $text.Replace("%$name%", $values[$name]) }
        if ($icons.ContainsKey($file.Name)) { $text = $text.TrimEnd() + "`n" + $icons[$file.Name] }
        [IO.File]::WriteAllText((Join-Path $Root "windhawk\$($file.Name)"), $text)
    }
    # The Start menu runs in a sandbox and could not read files from the profile otherwise.
    $null = icacls.exe (Join-Path $Root 'assets') /grant '*S-1-15-2-1:(OI)(CI)RX' /Q
}

function Remove-OldFiles {
    # An earlier version had other file names. Files that are no longer part of the package go away.
    if ($Kit -eq $Root) { return }
    $templates = @((Get-ChildItem -LiteralPath (Join-Path $Kit 'windhawk\templates')).Name)
    foreach ($folder in 'assets', 'scripts', 'terminal', 'windhawk') {
        foreach ($file in Get-ChildItem -LiteralPath (Join-Path $Root $folder) -Recurse -File) {
            $part = $file.FullName.Substring($Root.Length + 1)
            if ((Test-Path -LiteralPath (Join-Path $Kit $part)) -or ($file.DirectoryName -eq (Join-Path $Root 'windhawk') -and $templates -contains $file.Name)) { continue }
            Remove-Item -LiteralPath $file.FullName -Force -ErrorAction SilentlyContinue
        }
    }
    foreach ($name in 'windhawk\vorlagen', 'windhawk\eigene') {
        $folder = Join-Path $Root $name
        if ((Test-Path -LiteralPath $folder) -and -not (Get-ChildItem -LiteralPath $folder)) { Remove-Item -LiteralPath $folder -Force -ErrorAction SilentlyContinue }
    }
    Remove-Item -LiteralPath (Join-Path $Root 'Rueckgaengig.cmd') -Force -ErrorAction SilentlyContinue
}

function Install-Reskin {
    $contrast = [int]"0$(Get-UserValue 'Control Panel\Accessibility\HighContrast' 'Flags')"
    if ($contrast -band 1) {
        throw 'A contrast theme is active. The reskin would interfere with it. Turn it off first under Settings > Accessibility.'
    }
    Copy-Kit
    # The log stays on this PC and is deleted on uninstall.
    $null = Start-Transcript -LiteralPath (Join-Path $BackupDir 'installation.log') -Force
    $version = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
    Write-Host "  Windows $($version.CurrentBuildNumber).$($version.UBR), PowerShell $($PSVersionTable.PSVersion)"
    $script:State = Read-State
    if ($null -eq $script:State) { $script:State = New-State; Save-State }

    $areas = [ordered]@{
        Colors = 'Colors, accent and title bars'; Wallpaper = 'Wallpaper'; LockScreen = 'Lock screen'; Cursors = 'Cursors'
        Icons = 'Desktop icons'; Fonts = 'Inter font'; Taskbar = 'Centered taskbar'; Terminal = 'Color schemes for Windows Terminal'
        Animations = 'Windows animations'
        Glass = 'Glass look, app icons and animations with Windhawk'
    }
    $skipped = @($Skip -split '[,; ]+' | Where-Object { $_ })
    foreach ($name in $skipped) { if (-not $areas.Contains($name)) { throw "Unknown area: $name. Available areas: $($areas.Keys -join ', ')" } }
    $colorsDone = $false
    # Without a glass look from an earlier run, nothing in Windhawk points to the old files.
    $glassDone = -not (Test-Path -LiteralPath (Join-Path $BackupDir 'windhawk.json'))
    foreach ($area in $areas.Keys) {
        if ($skipped -contains $area) { Write-Step "$($areas[$area]): skipped"; continue }
        try {
            & "Install-$area"
            if ($area -eq 'Colors') { $colorsDone = $true }
            Write-Step "$($areas[$area]): done"
            if ($area -eq 'Glass') { $glassDone = $true }
        } catch {
            Write-Problem "$($areas[$area]): not changed. $($_.Exception.Message)"
        }
    }
    if ($glassDone) { Remove-OldFiles }
    [NexusReskin.Native]::Announce()
    if ($colorsDone) {
        $names = 'AccentColor', 'AccentColorInactive', 'ColorPrevalence', 'ColorizationColor', 'ColorizationAfterglow'
        $colors = (ConvertTo-Abgr $TitleBars[$Mode].Active), (ConvertTo-Abgr $TitleBars[$Mode].Inactive), 1, (ConvertTo-Argb $AccentRamp[3] 0xc4), (ConvertTo-Argb $AccentRamp[3] 0xc4)
        Set-WindowColors @(0..4 | ForEach-Object { [pscustomobject]@{ key = $Dwm; name = $names[$_]; data = $colors[$_] } })
        [NexusReskin.Native]::Announce()
    }
    Write-Host ''
    if ($script:Notes) {
        Write-Host 'This did not work or needs your help:' -ForegroundColor Yellow
        foreach ($note in $script:Notes) { Write-Host "  - $note" -ForegroundColor Yellow }
        Write-Host ''
    }
    Write-Host 'Done. Sign out and back in once, so that the font, icons and title bars are right everywhere.'
    Write-Host "To undo everything: $Root\Uninstall.cmd"
    Write-Host "Log: $BackupDir\installation.log"
    $null = Stop-Transcript
}

function Uninstall-Reskin {
    $script:State = Read-State
    if ($null -eq $script:State) { Write-Host 'The reskin is not installed. There is nothing to restore.'; return }

    if (Test-Path -LiteralPath (Join-Path $BackupDir 'windhawk.json')) {
        Write-Host '  The glass look is being removed. Windows will ask for administrator rights ...'
        try { Invoke-Windhawk 'Uninstall'; Clear-IconCache; Write-Step 'Glass look: removed' } catch { Write-Problem "Glass look: $($_.Exception.Message)" }
    }

    $failed = @(); $wallpaperDone = $false; $lockDone = $false
    foreach ($record in $script:State.values) {
        try { Restore-UserValue $record } catch { $failed += $record; Write-Problem "$($record.key)\$($record.name): $($_.Exception.Message)" }
    }
    Write-Step 'Settings: restored'

    try {
        Restore-Wallpaper
        # Changing the picture sets the type to "Picture". Slideshow and Spotlight need the old value.
        foreach ($record in $script:State.values) { if ($record.key -eq "$Explorer\Wallpapers") { Restore-UserValue $record } }
        $wallpaperDone = $true
        Write-Step 'Wallpaper: restored'
    } catch { Write-Problem "Wallpaper: $($_.Exception.Message)" }

    if ($null -ne $script:State.lockscreen) {
        try {
            if ($script:State.lockscreen.file) { Set-LockScreenImage $script:State.lockscreen.file }
            foreach ($record in $script:State.values) { if ($record.key -eq $Delivery) { Restore-UserValue $record } }
            $lockDone = $true
            Write-Step 'Lock screen: restored'
        } catch { Write-Problem "Lock screen: $($_.Exception.Message)" }
    }

    foreach ($file in $script:State.files) {
        $null = [NexusReskin.Native]::RemoveFontResource($file)
        try { if (Test-Path -LiteralPath $file) { Remove-Item -LiteralPath $file -Force } }
        catch { Write-Host "  - $file is still in use and can be deleted after you sign in again." }
    }
    # Only delete keys that the reskin created and that are empty. Deepest first.
    foreach ($key in ($script:State.keys | Sort-Object Length -Descending)) {
        $handle = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey($key)
        if ($null -eq $handle) { continue }
        $empty = $handle.ValueCount -eq 0 -and $handle.SubKeyCount -eq 0
        $handle.Close()
        if ($empty) { [Microsoft.Win32.Registry]::CurrentUser.DeleteSubKey($key, $false) }
    }
    if (Test-Path -LiteralPath $TerminalDir) { Remove-Item -LiteralPath $TerminalDir -Recurse -Force }

    Update-SystemColors
    [NexusReskin.Native]::ReloadCursors()
    [NexusReskin.Native]::AnnounceFonts()
    [NexusReskin.Native]::Announce()
    Set-WindowColors @($script:State.values | Where-Object { $_.key -eq $Dwm -and $_.exists -and $_.kind -eq 'DWord' })

    Write-Host ''
    if ($script:Problems) {
        # Keep only what failed, otherwise a later run would bring back outdated values.
        $script:State.values = @($failed)
        if ($wallpaperDone) { $script:State.wallpaper = $null }
        if ($lockDone) { $script:State.lockscreen = $null }
        Save-State
        Write-Host "Some things could not be restored. The backup therefore stays in $BackupDir."
        return
    }
    Set-Location $env:TEMP
    try { Remove-Item -LiteralPath $Root -Recurse -Force }
    catch { Write-Host "Everything is restored. The folder $Root is still in use and can be deleted after you sign out."; return }
    Write-Host 'The reskin is removed. Sign out and back in once.'
}

if ($PSVersionTable.PSEdition -ne 'Desktop') {
    throw 'Please start this with Windows PowerShell 5.1 (powershell.exe). The easiest way is Install.cmd or Uninstall.cmd.'
}
Import-Native
if ($Action -eq 'Install') {
    Write-Host "Installing the Nexus reskin ($Mode) ..."
    Install-Reskin
} else {
    Write-Host 'Removing the Nexus reskin ...'
    Uninstall-Reskin
}
exit [int]($script:Problems -gt 0)
