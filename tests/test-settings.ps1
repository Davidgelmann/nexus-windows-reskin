<#
    Tests the settings app and what it applies on a real Windows. Only for throwaway systems.
#>
param([string]$Pictures = (Join-Path $env:TEMP 'nexus-pages'))
$ErrorActionPreference = 'Stop'
$kit = Split-Path -Parent $PSScriptRoot
. (Join-Path $kit 'scripts\nexus-config.ps1')
$shell = "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe"
$root = Join-Path $env:LOCALAPPDATA 'NexusReskin'
$file = Join-Path $env:TEMP 'nexus-test.json'
$engine = 'HKLM:\SOFTWARE\Windhawk\Engine'
$icons = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Shell Icons'
$shortcut = Join-Path ([Environment]::GetFolderPath('Programs')) 'NEXUS Settings.lnk'
$failures = 0

function Assert($Condition, [string]$Text) {
    if ($Condition) { Write-Host "PASS  $Text" } else { Write-Host "FAIL  $Text"; $script:failures++ }
}

function Invoke-Apply($Config) {
    Save-Config $Config $file
    $clock = [Diagnostics.Stopwatch]::StartNew()
    $script:Output = & $shell -NoProfile -ExecutionPolicy Bypass -File "$kit\scripts\nexus-reskin.ps1" -Action Apply -Config $file | Out-String
    $code = $LASTEXITCODE
    Write-Host $script:Output
    Write-Host "($([int]$clock.Elapsed.TotalSeconds) seconds)"
    return $code
}

function Get-Arrow { return (Get-Item 'HKCU:\Control Panel\Cursors').GetValue('Arrow', $null, 'DoNotExpandEnvironmentNames') }
function Get-ModValue([string]$Id, [string]$Name) { return [Microsoft.Win32.Registry]::GetValue("HKEY_LOCAL_MACHINE\SOFTWARE\Windhawk\Engine\Mods\$Id\Settings", $Name, $null) }

& $shell -NoProfile -ExecutionPolicy Bypass -File "$kit\scripts\nexus-settings.ps1" -Render $Pictures | Out-Host
foreach ($page in 'Look', 'Icons', 'Dock', 'Glass', 'Motion', 'Setup') {
    Assert ((Test-Path "$Pictures\$page.png") -and (Get-Item "$Pictures\$page.png").Length -gt 20000) "The app shows the page $page"
}

$arrow = Get-Arrow
$config = Get-DefaultConfig
$config.windhawk = $false; $config.lockScreen = $false
Assert ((Invoke-Apply $config) -eq 0) 'The first Apply installs the reskin'
Assert ((Get-Arrow) -like '*nexus-arrow.cur') 'The cursor is set'
Assert ((Test-Path $shortcut) -and (Test-Path "$root\Customize.cmd")) 'The app is in the Start menu'

Assert ((Invoke-Apply $config) -eq 0) 'Applying the same settings works'
Assert (([regex]::Matches($Output, ': unchanged')).Count -eq 8) 'Areas without a change are left alone'

$picture = Join-Path $env:PUBLIC 'my picture.png'
Copy-Item "$kit\assets\start\nexus-start.png" $picture -Force
$config.accent = '#7d9bff'; $config.cursors = $false; $config.wallpaperFile = $picture
Assert ((Invoke-Apply $config) -eq 0) 'Changing single settings works'
Assert ((Get-Arrow) -eq $arrow) 'Turning the cursors off brings back the previous ones'
Assert ((Get-ItemProperty 'HKCU:\Control Panel\Desktop').WallPaper -like '*\custom\wallpaper-*.png') 'My own wallpaper is set'
$palette = (Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Accent').AccentPalette
Assert ((($palette[4..6] | ForEach-Object { $_.ToString('x2') }) -join '') -eq '7d9bff') 'My accent color is set'

$config.cursors = $true; $config.colors = $false
Assert ((Invoke-Apply $config) -eq 0 -and (Get-Arrow) -like '*nexus-arrow.cur') 'An area can be turned on again'
Remove-Item $picture
$config.colors = $true; $config.cursors = $false
Assert ((Invoke-Apply $config) -eq 0 -and (Get-Arrow) -eq $arrow) 'It still knows the original after that, and a moved picture stays'
$config.windhawk = $true; $config.explorerIcons = 'Folders'; $config.smoothScroll = $false; $config.glassTint = 50
Assert ((Invoke-Apply $config) -eq 0) 'Turning on Windhawk works'
Assert (@(Get-ChildItem "$engine\Mods").Count -eq 13 -and -not (Test-Path "$engine\Mods\smooth-scroll-win32")) 'Only the chosen mods are set up'
Assert ((Get-ModValue 'icon-resource-redirect' 'redirectionResourcePaths[0].redirect') -like '*icons-classic\nexus-icons.dll') 'The earlier icons are used'
Assert ((Get-Item $icons).GetValue('3') -like '*folder.ico,0' -and -not (Get-Item $icons).GetValue('8')) 'The earlier folder icon applies from the start'
Assert ("$(Get-ModValue 'windows-11-start-menu-styler' 'styleConstants[0]')" -like '*#7F202E3A*') 'The glass has the chosen tint'

$config.dockHeight = 72; $config.windowEffect = 'genie'
Assert ((Invoke-Apply $config) -eq 0 -and $Output -match 'The mods use your new settings') 'A changed value is applied without the long check'
Assert ((Get-ModValue 'taskbar-icon-size' 'TaskbarHeight') -eq 72 -and (Get-ModValue 'windows-animations' 'minimize_restore.effect_style') -eq 'genie') 'Dock height and window effect are set'

$config.explorerIcons = 'Windows'; $config.dock = $false; $config.appIcons = $false
Assert ((Invoke-Apply $config) -eq 0) 'Going back to the icons of Windows works'
Assert ((Get-ItemProperty "$engine\Mods\icon-resource-redirect").Disabled -eq 1 -and (Get-ItemProperty "$engine\Mods\taskbar-icon-size").Disabled -eq 1) 'Mods that are not needed are off'
Assert (-not (Test-Path $icons) -or -not (Get-Item $icons).GetValue('3')) 'The folder icon of Windows is back'

# The same through the window: open the installed app and click Apply.
$config.explorerIcons = 'Motifs'; $config.dock = $true; $config.appIcons = $true
Save-Config $config "$root\config.json"
Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes
$app = Start-Process $shell "-NoProfile -ExecutionPolicy Bypass -File `"$root\scripts\nexus-settings.ps1`"" -PassThru
function Find-Element([string]$Name, [int]$Seconds) {
    $same = New-Object Windows.Automation.AndCondition (New-Object Windows.Automation.PropertyCondition ([Windows.Automation.AutomationElement]::NameProperty), $Name), (New-Object Windows.Automation.PropertyCondition ([Windows.Automation.AutomationElement]::ProcessIdProperty), $app.Id)
    for ($i = 0; $i -lt $Seconds; $i++) {
        $found = [Windows.Automation.AutomationElement]::RootElement.FindFirst('Descendants', $same)
        if ($found) { return $found }
        Start-Sleep 1
    }
}
$button = Find-Element 'Apply' 40
Assert $button 'The installed app opens'
if ($button) {
    $button.GetCurrentPattern([Windows.Automation.InvokePattern]::Pattern).Invoke()
    Assert (Find-Element 'Done' 240) 'Apply in the app finishes'
    $log = Find-Element 'Progress' 5
    if ($log) { Write-Host $log.GetCurrentPattern([Windows.Automation.ValuePattern]::Pattern).Current.Value }
}
Stop-Process -Id $app.Id -Force -ErrorAction SilentlyContinue
Assert ((Get-ItemProperty "$engine\Mods\icon-resource-redirect").Disabled -eq 0 -and (Get-ModValue 'icon-resource-redirect' 'redirectionResourcePaths[0].redirect') -like '*icons\nexus-icons.dll') 'The icons with Windows motifs are back'

$config.windhawk = $false
Assert ((Invoke-Apply $config) -eq 0) 'Turning off Windhawk works'
Assert (-not (Get-Service Windhawk -ErrorAction SilentlyContinue) -and (Test-Path "$root\config.json")) 'Windhawk is gone, the rest stays'

& $shell -NoProfile -ExecutionPolicy Bypass -File "$root\scripts\nexus-reskin.ps1" -Action Uninstall | Out-Host
Assert ($LASTEXITCODE -eq 0) 'Uninstalling from the installed copy works'
Assert (-not (Test-Path $root) -and -not (Test-Path $shortcut)) 'Folder and Start menu entry are gone'
Write-Host "$failures failures"
exit [int]($failures -gt 0)
