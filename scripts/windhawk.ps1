<#
.SYNOPSIS
    Sets up Windhawk for the glass look or restores the previous state.
.DESCRIPTION
    Started by nexus-reskin.ps1 with administrator rights. It only downloads the files
    listed in windhawk\mods.json: Windhawk from GitHub and twelve mods from
    mods.windhawk.net. Three mods of our own are included in windhawk\own. If a checksum
    (SHA-256) does not match, the script stops.

    If this script installs Windhawk, Windhawk may only load into the programs listed
    under include in mods.json. Games, their launchers and anti-cheat programs are not
    touched. A Windhawk that is already installed keeps its own settings and mods.

    Which mods are on follows from config.json, see nexus-config.ps1.
.PARAMETER Quick
    Skip the check of Explorer when no mod was turned on or off.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][ValidateSet('Install', 'Uninstall')][string]$Action,
    [Parameter(Mandatory = $true)][string]$Root,
    [switch]$Quick
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version 2.0
. (Join-Path $PSScriptRoot 'nexus-config.ps1')
$ProgressPreference = 'SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12

$StateFile = Join-Path $Root 'backup\windhawk.json'
$LogFile = Join-Path $Root 'backup\windhawk.log'
$Data = Join-Path $env:ProgramData 'Windhawk'
$Engine = 'HKLM:\SOFTWARE\Windhawk\Engine'
$Catalog = [IO.File]::ReadAllText((Join-Path $Root 'windhawk\mods.json')) | ConvertFrom-Json
$IconKey = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Shell Icons'
$IconFolder = Join-Path $env:ProgramData 'NexusReskin\icons'
$Config = Get-CurrentConfig $Root
$ShellIcons = switch ($Config.explorerIcons) {
    'Motifs' { [ordered]@{ '0' = 'icons\document.ico'; '3' = 'icons\folder.ico'; '4' = 'icons\folder.ico'; '8' = 'icons\drive.ico' } }
    'Folders' { [ordered]@{ '3' = 'icons-classic\folder.ico'; '4' = 'icons-classic\folder.ico' } }
    default { @{} }
}
$script:Switched = $false
$Programs = @($Catalog.mods | ForEach-Object { $_.include -split '\|' } | Select-Object -Unique) -join '|'

function Write-Log([string]$Text) {
    Write-Host "  - $Text"
    [IO.File]::AppendAllText($LogFile, "$Text`r`n")
}

function Save-State { [IO.File]::WriteAllText($StateFile, ($script:State | ConvertTo-Json -Depth 6)) }

function Get-WindhawkFolder {
    foreach ($key in 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\Windhawk', 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\Windhawk') {
        if (Test-Path $key) { return (Get-ItemProperty $key).InstallLocation }
    }
    return $null
}

function Test-Hash([string]$File, [string]$Hash) {
    if ((Get-FileHash -LiteralPath $File -Algorithm SHA256).Hash -ne $Hash) {
        Remove-Item -LiteralPath $File -Force
        throw "The checksum does not match: $(Split-Path -Leaf $File)"
    }
}

function Get-Verified([string]$Url, [string]$Hash, [string]$Target) {
    Invoke-WebRequest -Uri $Url -OutFile $Target -UseBasicParsing
    Test-Hash $Target $Hash
}

function Read-Template([string]$File) {
    # Reads only the simple form of our own templates and turns it into the names Windhawk uses for storage.
    $settings = [ordered]@{}
    $list = ''; $target = -1; $count = 0
    foreach ($line in [IO.File]::ReadAllLines($File)) {
        if ($line -match '^(\w+):\s*$') { $list = $Matches[1]; $target = -1; $count = 0; continue }
        if ($line -match '^(\w+): (.+)$') { $name = $Matches[1]; $value = $Matches[2] }
        elseif ($line -match '^  - target: (.+)$') { $target++; $count = 0; $name = "${list}[$target].target"; $value = $Matches[1] }
        elseif ($line -match '^    styles:\s*$' -or -not $line.Trim()) { continue }
        elseif ($line -match '^      - (.+)$') { $name = "${list}[$target].styles[$count]"; $value = $Matches[1]; $count++ }
        elseif ($line -match '^  - original: (.+)$') { $target++; $name = "${list}[$target].original"; $value = $Matches[1] }
        elseif ($line -match '^    redirect: (.+)$') { $name = "${list}[$target].redirect"; $value = $Matches[1] }
        elseif ($line -match '^  (\w+): (.+)$') { $name = "$list.$($Matches[1])"; $value = $Matches[2] }
        elseif ($line -match '^  - (.+)$') { $name = "${list}[$count]"; $value = $Matches[1]; $count++ }
        else { throw "Unexpected line in ${File}: $line" }
        if ($value -match "^'(.*)'$") { $value = $Matches[1].Replace("''", "'") }
        $settings[$name] = if ($value -match '^\d+$' -and $name -notmatch '\[') { [int]$value } else { $value }
    }
    return $settings
}

function Set-ModSettings([string]$Id, $Settings) {
    $key = "$Engine\Mods\$Id"
    if (Test-Path "$key\Settings") { Remove-Item "$key\Settings" -Recurse -Force }
    $null = New-Item "$key\Settings" -Force
    # Square brackets in names are wildcards for PowerShell, so use .NET directly.
    $handle = [Microsoft.Win32.Registry]::LocalMachine.OpenSubKey("SOFTWARE\Windhawk\Engine\Mods\$Id\Settings", $true)
    try {
        foreach ($name in $Settings.Keys) {
            $kind = if ($Settings[$name] -is [int]) { 'DWord' } else { 'String' }
            $handle.SetValue($name, $Settings[$name], [Microsoft.Win32.RegistryValueKind]$kind)
        }
    } finally { $handle.Close() }
    # This value tells Windhawk to reload the settings.
    $now = [int]([DateTimeOffset]::UtcNow.ToUnixTimeSeconds() -band 0x7fffffff)
    $null = New-ItemProperty $key 'SettingsChangeTime' -Value $now -PropertyType DWord -Force
}

function Get-ModSettings([string]$Id) {
    $settings = [ordered]@{}
    $handle = [Microsoft.Win32.Registry]::LocalMachine.OpenSubKey("SOFTWARE\Windhawk\Engine\Mods\$Id\Settings")
    if ($null -ne $handle) {
        foreach ($name in $handle.GetValueNames()) { $settings[$name] = $handle.GetValue($name) }
        $handle.Close()
    }
    return $settings
}

function Set-Limits {
    $null = New-ItemProperty "$Engine\Settings" 'Exclude' -Value '*' -PropertyType String -Force
    $null = New-ItemProperty "$Engine\Settings" 'Include' -Value $Programs -PropertyType String -Force
}

function Install-Windhawk([string]$Temp) {
    if (Get-WindhawkFolder) {
        $settings = Get-ItemProperty "$Engine\Settings"
        $allowed = @("$($settings.Include)" -split '\|' | Where-Object { $_ })
        $new = @($Programs -split '\|' | Where-Object { $allowed -notcontains $_ })
        if ($script:State.installedWindhawk -and $settings.Exclude -eq '*' -and $new.Count) {
            # Limited by this script: add new programs, keep the user's own entries.
            $null = New-ItemProperty "$Engine\Settings" 'Include' -Value (($allowed + $new) -join '|') -PropertyType String -Force
            Restart-Service Windhawk -Force
            Write-Log "Windhawk may now load into $($allowed.Count + $new.Count) programs"
        } else { Write-Log 'Windhawk is already installed and keeps its settings' }
        return
    }
    if (Get-Process windhawk -ErrorAction SilentlyContinue) { throw 'A portable version of Windhawk is running. Close it first, two versions interfere with each other.' }
    $setup = Join-Path $Temp 'windhawk_setup.exe'
    Get-Verified $Catalog.windhawk.url $Catalog.windhawk.sha256 $setup
    $script:State.installedWindhawk = $true
    Save-State
    # The limit is in place before the first start, so Windhawk never gets into a game.
    if (-not (Test-Path "$Engine\Settings")) { $null = New-Item "$Engine\Settings" -Force }
    Set-Limits
    $process = Start-Process $setup '/S /STANDARD' -PassThru -Wait
    if ($process.ExitCode -ne 0 -or -not (Get-WindhawkFolder)) { throw "Windhawk could not be installed (code $($process.ExitCode))." }
    $settings = Get-ItemProperty "$Engine\Settings"
    if ($settings.Exclude -ne '*' -or $settings.Include -ne $Programs) {
        Set-Limits
        Restart-Service Windhawk -Force
    }
    Remove-Item -LiteralPath "$env:PUBLIC\Desktop\Windhawk.lnk" -Force -ErrorAction SilentlyContinue
    Write-Log "Windhawk $($Catalog.windhawk.version) is installed"
}

function Install-Mod($Mod, [string]$Temp) {
    $key = "$Engine\Mods\$($Mod.id)"
    $known = @($script:State.mods | Where-Object { $_.id -eq $Mod.id })
    if (-not (Test-Mod $Config $Mod.id)) {
        # Turned off in the settings: the user's own mod gets its settings back, ours is only disabled.
        if (-not $known.Count) { return }
        if ($known[0].existed) {
            Remove-Mod $known[0]
            $script:State.mods = @($script:State.mods | Where-Object { $_.id -ne $Mod.id })
            Save-State
            $script:Switched = $true
        } elseif ((Test-Path $key) -and (Get-Item $key).GetValue('Disabled', 0) -ne 1) {
            $null = New-ItemProperty $key 'Disabled' -Value 1 -PropertyType DWord -Force
            $script:Switched = $true
            Write-Log "Mod $($Mod.id) is off"
        }
        return
    }
    $settings = [ordered]@{}
    foreach ($property in $Mod.defaults.PSObject.Properties) { $settings[$property.Name] = $property.Value }
    $own = if ($Mod.settings) { Read-Template (Join-Path $Root "windhawk\$($Mod.settings)") } else { @{} }
    foreach ($name in $own.Keys) { $settings[$name] = $own[$name] }

    if (-not $known.Count) {
        $record = [pscustomobject]@{ id = $Mod.id; existed = $false; disabled = 0; settings = $null }
        if (Test-Path $key) {
            $record.existed = $true
            $properties = Get-ItemProperty $key
            if ($properties.PSObject.Properties['Disabled']) { $record.disabled = $properties.Disabled }
            $record.settings = [pscustomobject](Get-ModSettings $Mod.id)
        }
        $script:State.mods = @($script:State.mods) + $record
        Save-State
    }

    if (-not (Test-Path $key)) {
        $base = "https://mods.windhawk.net/mods/$($Mod.id)/$($Mod.version)"
        $dll = Join-Path $Temp "$($Mod.id).dll"; $source = Join-Path $Temp "$($Mod.id).wh.cpp"
        $local = Join-Path $Root "windhawk\own\$($Mod.id)"
        if (Test-Path -LiteralPath "$local.dll") {
            Copy-Item -LiteralPath "$local.dll" -Destination $dll
            Copy-Item -LiteralPath "$local.wh.cpp" -Destination $source
            Test-Hash $dll $Mod.dll; Test-Hash $source $Mod.source
        } else {
            Get-Verified "${base}_64.dll" $Mod.dll $dll
            Get-Verified "$base.wh.cpp" $Mod.source $source
        }
        $null = New-Item -ItemType Directory -Path "$Data\Engine\Mods\64", "$Data\ModsSource" -Force
        $library = "$($Mod.id)_$($Mod.version)_$(Get-Random -Minimum 100000 -Maximum 999999).dll"
        Copy-Item -LiteralPath $dll -Destination "$Data\Engine\Mods\64\$library"
        Copy-Item -LiteralPath $source -Destination "$Data\ModsSource\$($Mod.id).wh.cpp" -Force
        # Create it disabled first, so the mod only starts once its settings are complete.
        $null = New-Item $key -Force
        $values = [ordered]@{ Disabled = 1; Include = $Mod.include; Exclude = ''; Architecture = 'x86-64'; Version = $Mod.version; LibraryFileName = $library }
        foreach ($name in $values.Keys) { $null = New-ItemProperty $key $name -Value $values[$name] -PropertyType $(if ($name -eq 'Disabled') { 'DWord' } else { 'String' }) -Force }
    }
    Set-ModSettings $Mod.id $settings
    if ((Get-Item $key).GetValue('Disabled', 0) -ne 0) { $script:Switched = $true }
    $null = New-ItemProperty $key 'Disabled' -Value 0 -PropertyType DWord -Force
    Write-Log "Mod $($Mod.id) is set up"
}

function Copy-Libraries {
    # Windhawk normally creates these libraries itself when a mod is installed through its window.
    $from = Join-Path (Get-WindhawkFolder) 'Compiler\x86_64-w64-mingw32\bin'
    $to = "$Data\Engine\Mods\64"
    $null = New-Item -ItemType Directory -Path $to -Force
    foreach ($pair in @('libc++.dll', 'libc++.whl'), @('libunwind.dll', 'libunwind.whl'), @('windhawk-mod-shim.dll', 'windhawk-mod-shim.dll')) {
        $target = Join-Path $to $pair[1]
        if (-not (Test-Path -LiteralPath $target)) { Copy-Item -LiteralPath (Join-Path $from $pair[0]) -Destination $target }
    }
}

function Set-ShellIcons {
    # Explorer reads folder, blank file and drive at startup, before the icon mod is there.
    # Windows has a setting for them. It applies to all users, so the files are in ProgramData.
    if (-not $ShellIcons.Count) {
        Restore-ShellIcons
        foreach ($name in 'shellIcons', 'shellIconKey') { $script:State.PSObject.Properties.Remove($name) }
        Save-State
        return
    }
    if (-not $script:State.PSObject.Properties['shellIcons']) {
        $old = @(foreach ($name in '0', '3', '4', '8') {
            $value = $null
            if (Test-Path $IconKey) { $value = (Get-Item $IconKey).GetValue($name, $null, 'DoNotExpandEnvironmentNames') }
            [pscustomobject]@{ name = $name; value = $value }
        })
        $script:State | Add-Member shellIcons $old
        $script:State | Add-Member shellIconKey (Test-Path $IconKey)
        Save-State
    }
    $null = New-Item -ItemType Directory -Path $IconFolder -Force
    if (-not (Test-Path $IconKey)) { $null = New-Item $IconKey }
    foreach ($entry in $script:State.shellIcons) { if (-not $ShellIcons.Contains($entry.name)) { Restore-ShellIcon $entry } }
    foreach ($name in $ShellIcons.Keys) {
        Copy-Item -LiteralPath (Join-Path $Root "assets\$($ShellIcons[$name])") -Destination $IconFolder -Force
        $null = New-ItemProperty $IconKey $name -Value "$IconFolder\$(Split-Path -Leaf $ShellIcons[$name]),0" -PropertyType String -Force
    }
}

function Restore-ShellIcon($Entry) {
    if (-not (Test-Path $IconKey)) { return }
    if ($null -eq $Entry.value) { Remove-ItemProperty $IconKey $Entry.name -ErrorAction SilentlyContinue }
    else { $null = New-ItemProperty $IconKey $Entry.name -Value $Entry.value -PropertyType ExpandString -Force }
}

function Restore-ShellIcons {
    if (-not $script:State.PSObject.Properties['shellIcons']) { return }
    foreach ($entry in $script:State.shellIcons) { Restore-ShellIcon $entry }
    if (-not $script:State.shellIconKey -and (Test-Path $IconKey) -and (Get-Item $IconKey).ValueCount -eq 0) { Remove-Item $IconKey }
    Remove-Item -LiteralPath (Split-Path -Parent $IconFolder) -Recurse -Force -ErrorAction SilentlyContinue
}

function Install-Glass {
    if ($env:PROCESSOR_ARCHITECTURE -ne 'AMD64') { throw 'The glass look only supports PCs with an Intel or AMD processor.' }
    if ([Environment]::OSVersion.Version.Build -lt 22621) { throw 'The glass look needs Windows 11 22H2 or later.' }
    if (Test-Path -LiteralPath $StateFile) { $script:State = [IO.File]::ReadAllText($StateFile) | ConvertFrom-Json }
    else { $script:State = [pscustomobject]@{ installedWindhawk = $false; mods = @() }; Save-State }

    # Other programs of the user cannot swap files in this folder.
    $temp = Join-Path $env:SystemRoot "Temp\nexus-$([guid]::NewGuid().ToString('N'))"
    $null = New-Item -ItemType Directory -Path $temp
    try {
        Install-Windhawk $temp
        Copy-Libraries
        foreach ($mod in $Catalog.mods) { Install-Mod $mod $temp }
        Set-ShellIcons
    } finally { Remove-Item -LiteralPath $temp -Recurse -Force -ErrorAction SilentlyContinue }
}

function Get-ShellMods {
    # Names of the mods Explorer has loaded right now.
    $names = foreach ($process in Get-Process explorer -ErrorAction SilentlyContinue) {
        try { $process.Modules | Where-Object { $_.FileName -like "$Data\Engine\Mods\64\*" } | ForEach-Object { $_.ModuleName } } catch { }
    }
    return @($names | Where-Object { $_ })
}

function Wait-ShellMod([string]$Id, [int]$Seconds) {
    for ($i = 0; $i -lt $Seconds; $i++) {
        if (@(Get-ShellMods | Where-Object { $_ -like "${Id}_*" }).Count) { return $true }
        Start-Sleep -Seconds 1
    }
    return $false
}

function Confirm-Shell {
    # Checks whether the mods really arrive and whether Explorer runs stably with them.
    $safe = Get-ItemProperty 'HKLM:\SOFTWARE\Windhawk\Settings' -ErrorAction SilentlyContinue
    if ($null -ne $safe -and $safe.PSObject.Properties['SafeMode'] -and $safe.SafeMode) {
        Write-Log 'Warning: Windhawk is running in safe mode and does not load mods. You can leave safe mode in the Windhawk window.'
        return
    }
    if ((Get-Service Windhawk).Status -ne 'Running') { Start-Service Windhawk }
    $shell = @($Catalog.mods | Where-Object { $_.include -split '\|' -contains 'explorer.exe' -and (Test-Mod $Config $_.id) })
    if (-not $shell.Count) { Write-Log 'No mod for Explorer is on'; return }
    if (-not (Wait-ShellMod $shell[0].id 20)) {
        Write-Log 'Explorer has not loaded the mods yet and is restarted once'
        Stop-Process -Name explorer -Force -ErrorAction SilentlyContinue
        $null = Wait-ShellMod $shell[0].id 30
    }
    # If Explorer keeps crashing with a mod, only new processes are running after each restart.
    $restarts = 0; $known = @()
    for ($i = 0; $i -lt 45; $i++) {
        $now = @(Get-Process explorer -ErrorAction SilentlyContinue | ForEach-Object { $_.Id })
        if ($now.Count) {
            if ($known.Count -and -not @($now | Where-Object { $known -contains $_ }).Count) { $restarts++ }
            $known = $now
        }
        if ($restarts -ge 2) { break }
        Start-Sleep -Seconds 1
    }
    if ($restarts -ge 2) {
        foreach ($mod in $shell) { $null = New-ItemProperty "$Engine\Mods\$($mod.id)" 'Disabled' -Value 1 -PropertyType DWord -Force }
        Write-Log 'Warning: Explorer crashed several times with the mods. The mods for the taskbar and Explorer are therefore turned off again.'
        return
    }
    $loaded = Get-ShellMods
    $missing = @($shell | Where-Object { $id = $_.id; -not @($loaded | Where-Object { $_ -like "${id}_*" }).Count } | ForEach-Object { $_.id })
    if ($missing.Count -eq $shell.Count) {
        # If Windhawk itself is in Explorer, the mods are the cause. Otherwise something keeps Windhawk out.
        $engine = @(Get-Process explorer -ErrorAction SilentlyContinue | ForEach-Object { try { $_.Modules.FileName } catch { } } | Where-Object { $_ -like '*\Windhawk\Engine\*\windhawk.dll' })
        if ($engine.Count) { Write-Log 'Warning: Windhawk is running in Explorer, but none of the mods start on your Windows version.' }
        else { Write-Log "Warning: Windhawk cannot get into Explorer. Security software or an anti-cheat system is probably blocking it (service: $((Get-Service Windhawk).Status))." }
    }
    elseif ($missing.Count) { Write-Log "Warning: These mods do not run on your Windows version: $($missing -join ', ')" }
    else { Write-Log "Explorer has loaded all $($shell.Count) mods" }
    $symbols = @(Get-ChildItem "$Data\Engine\Symbols" -Directory -ErrorAction SilentlyContinue | ForEach-Object { $_.Name })
    Write-Log "Symbol files from Microsoft: $(if ($symbols.Count) { $symbols -join ', ' } else { 'none yet' })"
}

function Remove-Mod($Record) {
    $key = "$Engine\Mods\$($Record.id)"
    if ($Record.existed) {
        if (-not (Test-Path $key)) { return }
        $settings = [ordered]@{}
        if ($null -ne $Record.settings) { foreach ($property in $Record.settings.PSObject.Properties) { $settings[$property.Name] = $property.Value } }
        Set-ModSettings $Record.id $settings
        $null = New-ItemProperty $key 'Disabled' -Value ([int]$Record.disabled) -PropertyType DWord -Force
        Write-Log "Mod $($Record.id) has your previous settings again"
        return
    }
    if (Test-Path $key) {
        $null = New-ItemProperty $key 'Disabled' -Value 1 -PropertyType DWord -Force
        Start-Sleep -Seconds 1
        Remove-Item $key -Recurse -Force
    }
    if (Test-Path "$Engine\ModsWritable\$($Record.id)") { Remove-Item "$Engine\ModsWritable\$($Record.id)" -Recurse -Force }
    Remove-Item -LiteralPath "$Data\ModsSource\$($Record.id).wh.cpp" -Force -ErrorAction SilentlyContinue
    Write-Log "Mod $($Record.id) is removed"
}

function Uninstall-Glass {
    if (-not (Test-Path -LiteralPath $StateFile)) { return }
    $script:State = [IO.File]::ReadAllText($StateFile) | ConvertFrom-Json
    Restore-ShellIcons
    foreach ($record in $script:State.mods) { Remove-Mod $record }

    $folder = Get-WindhawkFolder
    $others = @(Get-ChildItem "$Engine\Mods" -ErrorAction SilentlyContinue)
    if ($script:State.installedWindhawk -and $folder -and $others.Count) {
        Write-Log 'Windhawk stays because you have your own mods in it'
    } elseif ($script:State.installedWindhawk) {
        if ($folder) {
            Start-Process (Join-Path $folder 'uninstall.exe') '/S' -Wait
            for ($i = 0; $i -lt 60 -and (Get-WindhawkFolder); $i++) { Start-Sleep -Seconds 1 }
            if (Get-WindhawkFolder) { throw 'Windhawk could not be uninstalled. Please remove it under Settings > Apps.' }
            Start-Sleep -Seconds 2
        }
        if (Test-Path 'HKLM:\SOFTWARE\Windhawk') { Remove-Item 'HKLM:\SOFTWARE\Windhawk' -Recurse -Force }
        # Libraries may still be loaded for a moment.
        for ($i = 0; $i -lt 10 -and (Test-Path -LiteralPath $Data); $i++) {
            Remove-Item -LiteralPath $Data -Recurse -Force -ErrorAction SilentlyContinue
            if (Test-Path -LiteralPath $Data) { Start-Sleep -Seconds 1 }
        }
        if (Test-Path -LiteralPath $Data) { Write-Log "Leftovers in $Data are still in use and can be deleted after a restart" }
        Write-Log 'Windhawk is uninstalled'
    }
    foreach ($record in $script:State.mods) {
        if (-not $record.existed) { Get-ChildItem "$Data\Engine\Mods\64\$($record.id)_*.dll" -ErrorAction SilentlyContinue | Remove-Item -Force -ErrorAction SilentlyContinue }
    }
    Remove-Item -LiteralPath $StateFile -Force
}

$null = New-Item -ItemType Directory -Path (Split-Path -Parent $LogFile) -Force
[IO.File]::WriteAllText($LogFile, '')
try {
    if ($Action -eq 'Install') {
        Install-Glass
        if ($Quick -and -not $script:Switched) { Write-Log 'The mods use your new settings' } else { Confirm-Shell }
    } else { Uninstall-Glass }
    exit 0
} catch {
    Write-Log "Error: $($_.Exception.Message)"
    exit 1
}
