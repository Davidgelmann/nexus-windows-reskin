<#
    Tests on a real Windows: install, switch mode, uninstall.
    Afterwards all settings must be the same as before.
    Changes the signed-in profile and is only meant for throwaway systems.
#>
param([string]$Screenshots = '')
$ErrorActionPreference = 'Stop'
$script = Join-Path (Split-Path -Parent $PSScriptRoot) 'scripts\nexus-reskin.ps1'
$root = Join-Path $env:LOCALAPPDATA 'NexusReskin'
$keys = 'Control Panel\Cursors', 'Control Panel\Colors', 'Control Panel\Desktop\WindowMetrics',
    'Software\Microsoft\Windows\DWM', 'Software\Microsoft\Windows\CurrentVersion\Themes\Personalize',
    'Software\Microsoft\Windows\CurrentVersion\Explorer\Accent', 'Software\Microsoft\Windows\CurrentVersion\Explorer\CLSID',
    'Software\Classes\Directory', 'Software\Microsoft\Windows NT\CurrentVersion\Fonts'
$single = @(
    @('Control Panel\Desktop', 'WallPaper'), @('Control Panel\Desktop', 'WallpaperStyle'), @('Control Panel\Desktop', 'TileWallpaper'),
    @('Control Panel\Desktop', 'AutoColorization'), @('Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced', 'TaskbarAl'),
    @('Control Panel\Desktop', 'UserPreferencesMask'), @('Control Panel\Desktop', 'MenuShowDelay'),
    @('Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced', 'TaskbarAnimations'),
    @('Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager', 'RotatingLockScreenEnabled'),
    @('Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager', 'RotatingLockScreenOverlayEnabled')
)
$failures = 0

function Assert($Condition, [string]$Text) {
    if ($Condition) { Write-Host "PASS  $Text" } else { Write-Host "FAIL  $Text"; $script:failures++ }
}

function Read-Key([string]$Path, [Collections.Specialized.OrderedDictionary]$Into) {
    $handle = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey($Path)
    if ($null -eq $handle) { return }
    $Into["$Path\"] = 'key'
    foreach ($name in ($handle.GetValueNames() | Sort-Object)) {
        $value = $handle.GetValue($name, $null, 'DoNotExpandEnvironmentNames')
        $Into["$Path\:$name"] = "$($handle.GetValueKind($name)) $(@($value) -join ' ')"
    }
    foreach ($child in ($handle.GetSubKeyNames() | Sort-Object)) { Read-Key "$Path\$child" $Into }
    $handle.Close()
}

function Get-Snapshot {
    $all = New-Object Collections.Specialized.OrderedDictionary
    foreach ($key in $keys) { Read-Key $key $all }
    foreach ($pair in $single) {
        $handle = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey($pair[0])
        $all["$($pair[0])\:$($pair[1])"] = "$($handle.GetValue($pair[1], '<missing>', 'DoNotExpandEnvironmentNames'))"
        $handle.Close()
    }
    return $all
}

function Invoke-Reskin([string[]]$Arguments) {
    & "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -ExecutionPolicy Bypass -File $script @Arguments | Out-Host
    return $LASTEXITCODE
}

function Save-Screen([string]$Name) {
    if (-not $Screenshots) { return }
    Add-Type -AssemblyName System.Windows.Forms, System.Drawing
    $null = New-Item -ItemType Directory -Path $Screenshots -Force
    $area = [Windows.Forms.SystemInformation]::VirtualScreen
    $picture = New-Object Drawing.Bitmap $area.Width, $area.Height
    $graphics = [Drawing.Graphics]::FromImage($picture)
    $graphics.CopyFromScreen($area.Location, [Drawing.Point]::Empty, $area.Size)
    $picture.Save((Join-Path $Screenshots "$Name.png"))
}

# A user's own settings that have to come back.
$picture = Join-Path $env:PUBLIC 'my picture.png'
Copy-Item (Join-Path (Split-Path -Parent $PSScriptRoot) 'assets\start\nexus-start.png') $picture -Force
Set-ItemProperty 'HKCU:\Control Panel\Desktop' WallPaper $picture
Set-ItemProperty 'HKCU:\Control Panel\Desktop' WallpaperStyle '6'
Set-ItemProperty 'HKCU:\Control Panel\Cursors' Arrow '%SystemRoot%\cursors\aero_arrow_l.cur' -Type ExpandString
$null = New-Item 'HKCU:\Software\Classes\Directory\shell\custom' -Force
New-ItemProperty 'HKCU:\Software\Microsoft\Windows\DWM' AccentColor -Value ([BitConverter]::ToInt32([byte[]](0, 0x78, 0xd7, 0xff), 0)) -PropertyType DWord -Force | Out-Null
# Windows Spotlight is on.
$delivery = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'
if (-not (Test-Path $delivery)) { $null = New-Item $delivery -Force }
foreach ($name in 'RotatingLockScreenEnabled', 'RotatingLockScreenOverlayEnabled') { Set-ItemProperty $delivery $name 1 -Type DWord }

$before = Get-Snapshot
Save-Screen '0-before'

$code = Invoke-Reskin '-Action', 'Install', '-Mode', 'Dark', '-Skip', 'Glass'
Assert ($code -eq 0) "Dark installation reports success (code $code)"
$state = [IO.File]::ReadAllText("$root\backup\state.json")
Assert ((Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize').AppsUseLightTheme -eq 0) 'Dark mode is on'
Assert ((Get-ItemProperty 'HKCU:\Control Panel\Desktop').WallPaper -like '*nexus-dark.png') 'Wallpaper is set'
Assert ((Get-ItemProperty 'HKCU:\Control Panel\Cursors').Arrow -like '*nexus-arrow.cur') 'Cursor is set'
$palette = (Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Accent').AccentPalette
Assert ((($palette[4..6] | ForEach-Object { $_.ToString('x2') }) -join '') -eq '56cfc4') 'Accent in dark mode is #56cfc4'
function Assert-TitleBar([byte[]]$Rgb, [string]$When) {
    $color = [Microsoft.Win32.Registry]::GetValue('HKEY_CURRENT_USER\Software\Microsoft\Windows\DWM', 'AccentColor', 0)
    Assert ($color -eq [BitConverter]::ToInt32([byte[]]($Rgb + 255), 0)) "Title bars have the color of NEXUS OS ($When)"
}
Assert-TitleBar 0x0f, 0x14, 0x16 'dark'
Add-Type -AssemblyName System.Drawing, System.Windows.Forms
Assert ((New-Object Drawing.Font 'Inter', 9).Name -eq 'Inter') 'Inter font is available'
Assert (-not (Select-String -Path "$root\windhawk\*.yaml" -Pattern '%[A-Z_]+%' -CaseSensitive -Quiet)) 'Windhawk files have no unfilled placeholders'

Add-Type -Namespace Test -Name Cursor -MemberDefinition @'
[DllImport("user32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
public static extern IntPtr LoadImage(IntPtr instance, string file, uint type, int width, int height, uint flags);
[DllImport("user32.dll", CharSet = CharSet.Unicode)]
public static extern uint PrivateExtractIconsW(string file, int index, int width, int height, IntPtr[] icons, uint[] ids, uint count, uint flags);
'@
foreach ($file in Get-ChildItem "$root\assets\cursors") {
    Assert ([Test.Cursor]::LoadImage([IntPtr]::Zero, $file.FullName, 2, 0, 0, 0x10) -ne [IntPtr]::Zero) "Windows loads $($file.Name)"
}
foreach ($number in 3, 32, 184) {
    $found = [Test.Cursor]::PrivateExtractIconsW("$root\assets\icons\nexus-icons.dll", -$number, 48, 48, (New-Object IntPtr[] 1), (New-Object 'uint32[]' 1), 1, 0)
    Assert ($found -eq 1) "nexus-icons.dll contains icon $number"
}
foreach ($number in 4, 51380) {
    $found = [Test.Cursor]::PrivateExtractIconsW("$root\assets\icons\nexus-shell.dll", -$number, 48, 48, (New-Object IntPtr[] 1), (New-Object 'uint32[]' 1), 1, 0)
    Assert ($found -eq 1) "nexus-shell.dll contains icon $number"
}
foreach ($file in Get-ChildItem "$root\assets\icons\*.ico", "$root\assets\apps\*.ico") {
    foreach ($size in 16, 48, 256) {
        Assert ([Test.Cursor]::LoadImage([IntPtr]::Zero, $file.FullName, 1, $size, $size, 0x10) -ne [IntPtr]::Zero) "Windows loads $($file.Name) at $size px"
    }
}

if ($Screenshots) {
    Stop-Process -Name explorer -Force -ErrorAction SilentlyContinue
    Start-Sleep 8
    if (-not (Get-Process explorer -ErrorAction SilentlyContinue)) { Start-Process explorer; Start-Sleep 8 }
    Assert-TitleBar 0x0f, 0x14, 0x16 'after restarting Explorer'
    Save-Screen '1-dark'
    Start-Process explorer 'C:\'
    Start-Sleep 10
    Save-Screen '2-dark-explorer'
}

$code = Invoke-Reskin '-Action', 'Install', '-Mode', 'Light', '-Skip', 'LockScreen,Fonts,Glass'
Assert ($code -eq 0) "Switching to light reports success (code $code)"
Assert ((Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize').AppsUseLightTheme -eq 1) 'Light mode is on'
Assert-TitleBar 0xf3, 0xf5, 0xf6 'light'
Assert ([IO.File]::ReadAllText("$root\backup\state.json") -eq $state) 'The first backup stays unchanged when switching'
if ($Screenshots) { Start-Sleep 5; Save-Screen '3-light' }

$code = Invoke-Reskin '-Action', 'Uninstall'
Assert ($code -eq 0) "Uninstalling reports success (code $code)"
$after = Get-Snapshot
foreach ($name in (@($before.Keys) + @($after.Keys) | Select-Object -Unique)) {
    if ($before[$name] -ne $after[$name]) { Assert $false "Restored: $name | before: $($before[$name]) | after: $($after[$name])" }
}
Assert ($before.Count -eq $after.Count) "All $($before.Count) checked entries are the same as before"
Assert (-not (Test-Path $root)) 'The NexusReskin folder is deleted'
if ($Screenshots) { Start-Sleep 5; Save-Screen '4-after' }

$code = Invoke-Reskin '-Action', 'Uninstall'
Assert ($code -eq 0) 'Uninstalling a second time is harmless'

Write-Host "$failures failures"
exit [int]($failures -gt 0)
