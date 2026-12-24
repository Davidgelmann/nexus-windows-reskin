<#
    Prüft den Glas-Look mit Windhawk auf einem echten Windows. Nur für Wegwerfsysteme.
    -Existing: Der Benutzer hat Windhawk und einen der Mods schon selbst eingerichtet.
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
    # Stand herstellen, als hätte der Benutzer Windhawk und einen Mod selbst eingerichtet.
    $code = Invoke-Reskin '-Action', 'Install', '-Skip', $others
    Assert ($code -eq 0) 'Vorbereitung: Windhawk ist da'
    # Der Explorer hält die Icon-Dateien noch offen, verschieben lassen sie sich.
    Get-ChildItem "$env:LOCALAPPDATA\NexusReskin\assets\icons\*.dll" | ForEach-Object { Move-Item $_.FullName "$env:LOCALAPPDATA\$(Get-Random).tmp" }
    Remove-Item "$env:LOCALAPPDATA\NexusReskin" -Recurse -Force
    # Die Ordner-Icons gehören zum Reskin, hier zählt nur das eigene Windhawk.
    Remove-Item "$env:ProgramData\NexusReskin" -Recurse -Force
    Remove-Item $icons -Recurse -Force
    foreach ($id in (Get-ChildItem "$engine\Mods").PSChildName | Where-Object { $_ -ne $own }) { Remove-Item "$engine\Mods\$id" -Recurse -Force }
    Set-ItemProperty "$engine\Settings" Exclude 'spiel.exe'
    Set-ItemProperty "$engine\Settings" Include ''
    Set-ItemProperty "$engine\Mods\$own\Settings" TaskbarHeight 44
    Set-ItemProperty "$engine\Mods\$own" Disabled 1
    $null = New-Item $icons -Force
    Set-ItemProperty $icons '3' 'C:\eigenes.ico,0'
}

# Ein Programm in der Taskleiste, dessen Kennung nur dieser PC kennt.
$app = Join-Path $env:TEMP 'ui32.exe'
Copy-Item "$env:SystemRoot\System32\charmap.exe" $app -Force
$null = New-Item -ItemType Directory "$env:TEMP\en-US" -Force
Copy-Item "$env:SystemRoot\System32\en-US\charmap.exe.mui" "$env:TEMP\en-US\ui32.exe.mui" -Force
$running = Start-Process $app -PassThru
Start-Sleep 5
$code = Invoke-Reskin '-Action', 'Install', '-Mode', 'Dark', '-Skip', $others
Assert ([IO.File]::ReadAllText("$env:LOCALAPPDATA\NexusReskin\windhawk\1-taskleiste.yaml").Contains('ui32.exe]')) 'Ein laufendes Programm bekommt sein Icon in der Taskleiste'
Stop-Process -Id $running.Id -Force -ErrorAction SilentlyContinue
Assert ($code -eq 0) "Installation meldet Erfolg (Code $code)"
Assert ((Get-Service Windhawk).Status -eq 'Running') 'Windhawk läuft'
Assert (@(Get-ChildItem "$engine\Mods").Count -eq 13) 'Dreizehn Mods sind eingerichtet'
Assert ((Get-ItemProperty $icons).'3' -like '*NexusReskin\icons\folder.ico,0' -and (Test-Path "$env:ProgramData\NexusReskin\icons\folder.ico")) 'Neue Ordner-Icons gelten ab dem Start des Explorers'
Assert ((Get-ItemProperty "$engine\Mods\$own\Settings").TaskbarHeight -eq 64) 'Die Dockhöhe ist gesetzt'
Assert (Test-Loaded 'StartMenuExperienceHost' 'nexus-start-animation_*.dll') 'Das Startmenü hat die eigene Animation geladen'
Assert (Test-Loaded 'explorer' 'windows-11-taskbar-styler_*.dll') 'Der Explorer hat den Mod für die Taskleiste geladen'
foreach ($mod in 'icon-resource-redirect', 'taskbar-dock-animation', 'smooth-scroll-win32', 'file-explorer-content-animation', 'windows-animations', 'windows-11-file-explorer-styler') { Assert (Test-Loaded 'explorer' "${mod}_*.dll") "Der Explorer hat $mod geladen" }
if (-not $Existing) {
    Assert ((Get-ItemProperty "$engine\Settings").Exclude -eq '*') 'Windhawk ist auf die Windows-Oberfläche begrenzt'
    $game = Start-Process charmap -PassThru
    Start-Sleep 4
    foreach ($name in 'steam', 'EpicGamesLauncher', 'RiotClientServices', 'vgc', 'vgtray', 'EasyAntiCheat', 'EasyAntiCheat_EOS', 'faceit', 'cs2') {
        Assert ((Get-ItemProperty "$engine\Settings").Include -split '\|' -notcontains "$name.exe") "$name ist nicht freigegeben"
    }
    Assert (-not @((Get-Process -Id $game.Id).Modules | Where-Object { $_.FileName -like '*Windhawk*' }).Count) 'Ein fremdes Programm bleibt unberührt'
    Stop-Process -Id $game.Id
}

Assert ([IO.File]::ReadAllText("$env:LOCALAPPDATA\NexusReskin\backup\installation.log") -match 'alle 8 Mods geladen') 'Die Mitschrift nennt die geladenen Mods'

if (-not $Existing) {
    # Absturzschleife nachstellen: Der Explorer wird während der Einrichtung immer wieder beendet.
    $crash = Start-Job { while ($true) { Start-Sleep 8; Stop-Process -Name explorer -Force -ErrorAction SilentlyContinue } }
    $code = Invoke-Reskin '-Action', 'Install', '-Mode', 'Dark', '-Skip', $others
    Stop-Job $crash; Remove-Job $crash
    Assert ($code -eq 1) "Eine Absturzschleife wird gemeldet (Code $code)"
    Assert ((Get-ItemProperty "$engine\Mods\windows-11-taskbar-styler").Disabled -eq 1) 'Nach einer Absturzschleife sind die Mods abgeschaltet'
}

if (-not $Existing) {
    # So begrenzte die vorige Version Windhawk. Beim Aktualisieren kommen die neuen Programme dazu.
    Set-ItemProperty "$engine\Settings" Include 'explorer.exe|StartMenuExperienceHost.exe|eigenes.exe'
}
$code = Invoke-Reskin '-Action', 'Install', '-Mode', 'Light', '-Skip', $others
Assert ($code -eq 0) "Wechsel zu hell meldet Erfolg (Code $code)"
Assert ("$([Microsoft.Win32.Registry]::GetValue('HKEY_LOCAL_MACHINE\SOFTWARE\Windhawk\Engine\Mods\windows-11-start-menu-styler\Settings', 'styleConstants[0]', ''))" -like '*#C7FFFFFF*') 'Das Glas ist hell'

if (-not $Existing) {
    $include = (Get-ItemProperty "$engine\Settings").Include -split '\|'
    Assert ($include -contains 'eigenes.exe' -and $include -contains 'notepad.exe') 'Die Freigabe wächst beim Aktualisieren und behält eigene Einträge'
}

$code = Invoke-Reskin '-Action', 'Uninstall'
Assert ($code -eq 0) "Entfernen meldet Erfolg (Code $code)"
Assert (-not (Test-Path "$env:LOCALAPPDATA\NexusReskin")) 'Der Ordner NexusReskin ist gelöscht'
Assert (-not (Test-Path "$env:ProgramData\NexusReskin")) 'Die Ordner-Icons sind gelöscht'
if ($Existing) {
    Assert ((Get-Service Windhawk).Status -eq 'Running') 'Das eigene Windhawk läuft weiter'
    Assert ((Get-Item $icons).GetValue('3') -eq 'C:\eigenes.ico,0' -and (Get-Item $icons).ValueCount -eq 1) 'Das eigene Ordner-Icon ist zurück'
    Assert (@(Get-ChildItem "$engine\Mods").PSChildName -eq $own) 'Nur der eigene Mod ist übrig'
    Assert ((Get-ItemProperty "$engine\Mods\$own\Settings").TaskbarHeight -eq 44) 'Der eigene Mod hat wieder seine Einstellungen'
    Assert ((Get-ItemProperty "$engine\Mods\$own").Disabled -eq 1) 'Der eigene Mod ist wieder abgeschaltet'
    Assert ((Get-ItemProperty "$engine\Settings").Exclude -eq 'spiel.exe') 'Die eigenen Ausnahmen sind unverändert'
} else {
    Assert ((Test-Path $icons) -eq $before -and -not ($before -and (Get-Item $icons).GetValue('3'))) "Die Einstellung für Ordner-Icons ist wie vorher (Schlüssel vorher da: $before)"
    Assert (-not (Get-Service Windhawk -ErrorAction SilentlyContinue)) 'Der Dienst Windhawk ist weg'
    Assert (-not (Test-Path "$env:ProgramFiles\Windhawk\windhawk.exe")) 'Das Programm Windhawk ist weg'
    Assert (-not (Test-Path 'HKLM:\SOFTWARE\Windhawk')) 'Die Einstellungen von Windhawk sind weg'
    Assert (-not (Test-Path "$env:ProgramData\Windhawk")) 'Die Daten von Windhawk sind weg'
}
Write-Host "$failures Fehler"
exit [int]($failures -gt 0)
