<#
    Tests the glass look with Windhawk on a real Windows. Only for throwaway systems.
    -Existing: the user has already set up Windhawk and one of the mods.
#>
param([switch]$Existing)
$ErrorActionPreference = 'Stop'
$script = Join-Path (Split-Path -Parent $PSScriptRoot) 'scripts\nexus-reskin.ps1'
$engine = 'HKLM:\SOFTWARE\Windhawk\Engine'
$own = 'taskbar-icon-size'
$icons = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Shell Icons'
$failures = 0

function Assert($Condition, [string]$Text) {
    if ($Condition) { Write-Host "PASS  $Text" } else { Write-Host "FAIL  $Text"; $script:failures++ }
}

function Invoke-Reskin([string[]]$Arguments) {
    & "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -ExecutionPolicy Bypass -File $script @Arguments | Out-Host
    return $LASTEXITCODE
}

function Test-Loaded([string]$Process, [string]$Module) {
    for ($i = 0; $i -lt 20; $i++) {
        foreach ($item in Get-Process $Process -ErrorAction SilentlyContinue) {
            if (@($item.Modules | Where-Object { $_.ModuleName -like $Module }).Count) { return $true }
        }
        Start-Sleep 1
    }
    return $false
}

$before = Test-Path $icons
$others = 'Colors,Wallpaper,LockScreen,Cursors,Icons,Fonts,Taskbar,Terminal,Animations'
if ($Existing) {
    # Create a state as if the user had set up Windhawk and one mod.
    $code = Invoke-Reskin '-Action', 'Install', '-Skip', $others
    Assert ($code -eq 0) 'Preparation: Windhawk is there'
    # Explorer still has the icon files open, but they can be moved.
    Get-ChildItem "$env:LOCALAPPDATA\NexusReskin\assets\icons\*.dll" | ForEach-Object { Move-Item $_.FullName "$env:LOCALAPPDATA\$(Get-Random).tmp" }
    Remove-Item "$env:LOCALAPPDATA\NexusReskin" -Recurse -Force
    # The folder icons belong to the reskin, only the user's Windhawk matters here.
    Remove-Item "$env:ProgramData\NexusReskin" -Recurse -Force
    Remove-Item $icons -Recurse -Force
    foreach ($id in (Get-ChildItem "$engine\Mods").PSChildName | Where-Object { $_ -ne $own }) { Remove-Item "$engine\Mods\$id" -Recurse -Force }
    Set-ItemProperty "$engine\Settings" Exclude 'game.exe'
    Set-ItemProperty "$engine\Settings" Include ''
    Set-ItemProperty "$engine\Mods\$own\Settings" TaskbarHeight 44
    Set-ItemProperty "$engine\Mods\$own" Disabled 1
    $null = New-Item $icons -Force
    Set-ItemProperty $icons '3' 'C:\custom.ico,0'
}

# A program in the taskbar with an ID that only this PC knows.
$app = Join-Path $env:TEMP 'ui32.exe'
Copy-Item "$env:SystemRoot\System32\charmap.exe" $app -Force
$null = New-Item -ItemType Directory "$env:TEMP\en-US" -Force
Copy-Item "$env:SystemRoot\System32\en-US\charmap.exe.mui" "$env:TEMP\en-US\ui32.exe.mui" -Force
$running = Start-Process $app -PassThru
Start-Sleep 5
$code = Invoke-Reskin '-Action', 'Install', '-Mode', 'Dark', '-Skip', $others
Assert ([IO.File]::ReadAllText("$env:LOCALAPPDATA\NexusReskin\windhawk\1-taskbar.yaml").Contains('ui32.exe]')) 'A running program gets its icon in the taskbar'
Stop-Process -Id $running.Id -Force -ErrorAction SilentlyContinue
Assert ($code -eq 0) "Installation reports success (code $code)"
Assert ((Get-Service Windhawk).Status -eq 'Running') 'Windhawk is running'
Assert (@(Get-ChildItem "$engine\Mods").Count -eq 15) 'Fifteen mods are set up'
Assert ((Get-ItemProperty $icons).'3' -like '*NexusReskin\icons\folder.ico,0' -and (Test-Path "$env:ProgramData\NexusReskin\icons\folder.ico")) 'New folder icons apply as soon as Explorer starts'
Assert ((Get-ItemProperty "$engine\Mods\$own\Settings").TaskbarHeight -eq 64) 'The dock height is set'
Assert (Test-Loaded 'StartMenuExperienceHost' 'nexus-start-animation_*.dll') 'The Start menu has loaded our own animation'
Assert (Test-Loaded 'StartMenuExperienceHost' 'nexus-start-guard_*.dll') 'The Start menu is checked for its style'
Assert (Test-Loaded 'explorer' 'windows-11-taskbar-styler_*.dll') 'Explorer has loaded the taskbar mod'
foreach ($mod in 'icon-resource-redirect', 'taskbar-dock-animation', 'nexus-tray-effects', 'smooth-scroll-win32', 'file-explorer-content-animation', 'windows-animations', 'windows-11-file-explorer-styler') { Assert (Test-Loaded 'explorer' "${mod}_*.dll") "Explorer has loaded $mod" }
# A Start menu without its style is loaded again.
Set-ItemProperty "$engine\Mods\windows-11-start-menu-styler" Disabled 1
Stop-Process -Name StartMenuExperienceHost -Force
$plain = $null; $reloaded = $false
for ($i = 0; $i -lt 60 -and -not $reloaded; $i++) {
    Start-Sleep 1
    $process = Get-Process StartMenuExperienceHost -ErrorAction SilentlyContinue
    if (-not $process) { continue }
    if ($null -eq $plain) { $plain = $process.Id } else { $reloaded = $process.Id -ne $plain }
}
Set-ItemProperty "$engine\Mods\windows-11-start-menu-styler" Disabled 0
Assert $reloaded "The Start menu is loaded again when its style is missing (after $i seconds)"

# The icons next to the clock grow under the pointer and return to their size.
Add-Type -AssemblyName System.Windows.Forms, UIAutomationClient, UIAutomationTypes
Add-Type -Namespace Test -Name Mouse -MemberDefinition '[DllImport("user32.dll")] public static extern void mouse_event(uint flags, int x, int y, uint data, IntPtr extra);'
function Move-Pointer([int]$X, [int]$Y) {
    [Windows.Forms.Cursor]::Position = New-Object Drawing.Point $X, $Y
    [Test.Mouse]::mouse_event(1, 1, 0, 0, [IntPtr]::Zero)
    Start-Sleep 1
}
function Get-TrayIcon {
    $element = [Windows.Automation.AutomationElement]
    $bar = $element::RootElement.FindFirst('Children', (New-Object Windows.Automation.PropertyCondition $element::ClassNameProperty, 'Shell_TrayWnd'))
    $bar.FindFirst('Descendants', (New-Object Windows.Automation.PropertyCondition $element::ClassNameProperty, 'SystemTray.NormalButton')).Current.BoundingRectangle
}
Move-Pointer 300 300
$rest = Get-TrayIcon
for ($i = 0; $i -lt 15; $i++) {
    # The mod looks for taskbars every two seconds.
    Move-Pointer ($rest.X + $rest.Width / 2) ($rest.Y + $rest.Height / 2)
    $grown = Get-TrayIcon
    if ($grown.Width -gt $rest.Width) { break }
}
Assert ($grown.Width -gt $rest.Width + 3) "The icons next to the clock grow under the pointer ($($rest.Width) to $($grown.Width))"
Move-Pointer 300 300
Assert ((Get-TrayIcon) -eq $rest) 'They return to their size'

if (-not $Existing) {
    Assert ((Get-ItemProperty "$engine\Settings").Exclude -eq '*') 'Windhawk is limited to the Windows interface'
    $game = Start-Process charmap -PassThru
    Start-Sleep 4
    foreach ($name in 'steam', 'EpicGamesLauncher', 'RiotClientServices', 'vgc', 'vgtray', 'EasyAntiCheat', 'EasyAntiCheat_EOS', 'faceit', 'cs2') {
        Assert ((Get-ItemProperty "$engine\Settings").Include -split '\|' -notcontains "$name.exe") "$name is not allowed"
    }
    Assert (-not @((Get-Process -Id $game.Id).Modules | Where-Object { $_.FileName -like '*Windhawk*' }).Count) 'An unrelated program is not touched'
    Stop-Process -Id $game.Id
}

Assert ([IO.File]::ReadAllText("$env:LOCALAPPDATA\NexusReskin\backup\installation.log") -match 'loaded all 9 mods') 'The log lists the loaded mods'

if (-not $Existing) {
    # Simulate a crash loop: Explorer is stopped again and again during setup.
    $crash = Start-Job { while ($true) { Start-Sleep 8; Stop-Process -Name explorer -Force -ErrorAction SilentlyContinue } }
    $code = Invoke-Reskin '-Action', 'Install', '-Mode', 'Dark', '-Skip', $others
    Stop-Job $crash; Remove-Job $crash
    Assert ($code -eq 1) "A crash loop is reported (code $code)"
    Assert ((Get-ItemProperty "$engine\Mods\windows-11-taskbar-styler").Disabled -eq 1) 'The mods are turned off after a crash loop'
}

if (-not $Existing) {
    # This is how an earlier version limited Windhawk. An update adds the new programs.
    Set-ItemProperty "$engine\Settings" Include 'explorer.exe|StartMenuExperienceHost.exe|custom.exe'
}
$code = Invoke-Reskin '-Action', 'Install', '-Mode', 'Light', '-Skip', $others
Assert ($code -eq 0) "Switching to light reports success (code $code)"
Assert ("$([Microsoft.Win32.Registry]::GetValue('HKEY_LOCAL_MACHINE\SOFTWARE\Windhawk\Engine\Mods\windows-11-start-menu-styler\Settings', 'styleConstants[0]', ''))" -like '*#C7FFFFFF*') 'The glass is light'

if (-not $Existing) {
    $include = (Get-ItemProperty "$engine\Settings").Include -split '\|'
    Assert ($include -contains 'custom.exe' -and $include -contains 'notepad.exe') "An update extends the allowed programs and keeps the user's entries"
}

$code = Invoke-Reskin '-Action', 'Uninstall'
Assert ($code -eq 0) "Uninstalling reports success (code $code)"
Assert (-not (Test-Path "$env:LOCALAPPDATA\NexusReskin")) 'The NexusReskin folder is deleted'
Assert (-not (Test-Path "$env:ProgramData\NexusReskin")) 'The folder icons are deleted'
if ($Existing) {
    Assert ((Get-Service Windhawk).Status -eq 'Running') "The user's Windhawk keeps running"
    Assert ((Get-Item $icons).GetValue('3') -eq 'C:\custom.ico,0' -and (Get-Item $icons).ValueCount -eq 1) "The user's folder icon is back"
    Assert (@(Get-ChildItem "$engine\Mods").PSChildName -eq $own) "Only the user's mod is left"
    Assert ((Get-ItemProperty "$engine\Mods\$own\Settings").TaskbarHeight -eq 44) "The user's mod has its settings back"
    Assert ((Get-ItemProperty "$engine\Mods\$own").Disabled -eq 1) "The user's mod is turned off again"
    Assert ((Get-ItemProperty "$engine\Settings").Exclude -eq 'game.exe') "The user's exclusions are unchanged"
} else {
    Assert ((Test-Path $icons) -eq $before -and -not ($before -and (Get-Item $icons).GetValue('3'))) "The setting for folder icons is the same as before (key existed before: $before)"
    Assert (-not (Get-Service Windhawk -ErrorAction SilentlyContinue)) 'The Windhawk service is gone'
    Assert (-not (Test-Path "$env:ProgramFiles\Windhawk\windhawk.exe")) 'The Windhawk program is gone'
    Assert (-not (Test-Path 'HKLM:\SOFTWARE\Windhawk')) 'The Windhawk settings are gone'
    Assert (-not (Test-Path "$env:ProgramData\Windhawk")) 'The Windhawk data is gone'
}
Write-Host "$failures failures"
exit [int]($failures -gt 0)
