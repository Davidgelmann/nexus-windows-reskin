<#
    Tests on a real Windows: install the last German version, update it with this one, uninstall.
    Only for throwaway systems.
#>
$ErrorActionPreference = 'Stop'
$kit = Split-Path -Parent $PSScriptRoot
$old = Join-Path $env:TEMP 'nexus-german'
$root = Join-Path $env:LOCALAPPDATA 'NexusReskin'
$cursors = 'HKCU:\Control Panel\Cursors'
$commit = '2b1520093da82c4a92a5dfa6c66f859fae2cfaf1'
$failures = 0

function Assert($Condition, [string]$Text) {
    if ($Condition) { Write-Host "PASS  $Text" } else { Write-Host "FAIL  $Text"; $script:failures++ }
}

function Invoke-Reskin([string]$Folder, [string[]]$Arguments) {
    & "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -ExecutionPolicy Bypass -File "$Folder\scripts\nexus-reskin.ps1" @Arguments | Out-Host
    return $LASTEXITCODE
}

function Get-RedirectTargets {
    $key = Get-Item 'HKLM:\SOFTWARE\Windhawk\Engine\Mods\icon-resource-redirect\Settings'
    return @($key.GetValueNames() | Where-Object { $_ -like '*.redirect' } | ForEach-Object { ($key.GetValue($_) -split ',')[0] })
}

git -C $kit archive --format=zip -o "$old.zip" $commit
if ($LASTEXITCODE) { throw 'The German version is not in the history. Check out the repository with all commits.' }
Expand-Archive "$old.zip" $old

$arrow = (Get-Item $cursors).GetValue('Arrow', $null, 'DoNotExpandEnvironmentNames')
$code = Invoke-Reskin $old '-Action', 'Install', '-Mode', 'Dark', '-Skip', 'LockScreen'
Assert ($code -eq 0 -and (Test-Path "$root\Rueckgaengig.cmd")) "The German version is installed (code $code)"
function Read-Values { return ([IO.File]::ReadAllText("$root\backup\state.json") | ConvertFrom-Json).values | ConvertTo-Json -Depth 4 }
$state = Read-Values

$code = Invoke-Reskin $kit '-Action', 'Install', '-Mode', 'Light', '-Skip', 'LockScreen,Glass'
Assert ($code -eq 0) "Updating without the glass look reports success (code $code)"
Assert (-not @(Get-RedirectTargets | Where-Object { -not (Test-Path -LiteralPath $_) }).Count) 'The glass look that is still installed keeps its files'

$code = Invoke-Reskin $kit '-Action', 'Install', '-Mode', 'Dark'
Assert ($code -eq 0) "Updating with the glass look reports success (code $code)"
Assert ((Read-Values) -eq $state) 'The backup of the original settings is unchanged'
$targets = Get-RedirectTargets
Assert ($targets.Count -and -not @($targets | Where-Object { -not (Test-Path -LiteralPath $_) }).Count) 'All icon rules point to existing files'
Assert (-not @($targets | Where-Object { $_ -like '*nexus-symbole*' }).Count) 'No icon rule uses an old file name'
Assert (-not (([IO.File]::ReadAllText("$root\config.json") | ConvertFrom-Json).lockScreen)) 'What was skipped in the German version stays off'
$left = @(foreach ($name in 'Rueckgaengig.cmd', 'windhawk\vorlagen', 'windhawk\eigene', 'windhawk\1-taskleiste.yaml', 'assets\apps\einstellungen.ico', 'assets\icons\nexus-symbole.dll') { if (Test-Path "$root\$name") { $name } })
Assert (-not $left.Count) "No files with German names are left ($($left -join ', '))"
Assert (@(Get-ChildItem "$root\windhawk\*.yaml").Count -eq 14 -and (Test-Path "$root\Uninstall.cmd")) 'The new files are there'

# The German download still on the PC must be able to undo the new version, too.
$code = Invoke-Reskin $old '-Action', 'Uninstall'
Assert ($code -eq 0) "Uninstalling with the German version reports success (code $code)"
Assert (-not (Test-Path $root)) 'The NexusReskin folder is deleted'
Assert (-not (Test-Path "$env:ProgramData\NexusReskin")) 'The folder icons are deleted'
Assert (-not (Get-Service Windhawk -ErrorAction SilentlyContinue)) 'The Windhawk service is gone'
Assert ((Get-Item $cursors).GetValue('Arrow', $null, 'DoNotExpandEnvironmentNames') -eq $arrow) 'The cursor is the same as before'
Write-Host "$failures failures"
exit [int]($failures -gt 0)
