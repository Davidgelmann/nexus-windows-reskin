<#
.SYNOPSIS
    Richtet Windhawk für den Glas-Look ein oder stellt den vorherigen Stand her.
.DESCRIPTION
    Wird von nexus-reskin.ps1 mit Administratorrechten gestartet. Geladen werden nur
    die Dateien aus windhawk\mods.json: Windhawk von GitHub und zwölf Mods von
    mods.windhawk.net. Ein eigener Mod liegt in windhawk\eigene bei. Stimmt eine Prüfsumme (SHA-256) nicht, bricht das Skript ab.

    Richtet dieses Skript Windhawk neu ein, darf Windhawk nur in die Programme, die in
    mods.json bei include stehen. Spiele, ihre Starter und Anti-Cheat-Programme bleiben unberührt. Ein schon
    vorhandenes Windhawk behält seine eigenen Einstellungen und Mods.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][ValidateSet('Install', 'Uninstall')][string]$Action,
    [Parameter(Mandatory = $true)][string]$Root
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version 2.0
$ProgressPreference = 'SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12

$StateFile = Join-Path $Root 'backup\windhawk.json'
$LogFile = Join-Path $Root 'backup\windhawk.log'
$Data = Join-Path $env:ProgramData 'Windhawk'
$Engine = 'HKLM:\SOFTWARE\Windhawk\Engine'
$Catalog = [IO.File]::ReadAllText((Join-Path $Root 'windhawk\mods.json')) | ConvertFrom-Json
$IconKey = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Shell Icons'
$IconFolder = Join-Path $env:ProgramData 'NexusReskin\icons'
$ShellIcons = [ordered]@{ '0' = 'document.ico'; '3' = 'folder.ico'; '4' = 'folder.ico'; '8' = 'drive.ico' }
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
        throw "Die Prüfsumme stimmt nicht: $(Split-Path -Leaf $File)"
    }
}

function Get-Verified([string]$Url, [string]$Hash, [string]$Target) {
    Invoke-WebRequest -Uri $Url -OutFile $Target -UseBasicParsing
    Test-Hash $Target $Hash
}

function Read-Template([string]$File) {
    # Liest nur die einfache Form der eigenen Vorlagen und macht daraus die Namen, unter denen Windhawk speichert.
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
        else { throw "Unerwartete Zeile in ${File}: $line" }
        if ($value -match "^'(.*)'$") { $value = $Matches[1].Replace("''", "'") }
        $settings[$name] = if ($value -match '^\d+$' -and $name -notmatch '\[') { [int]$value } else { $value }
    }
    return $settings
}

function Set-ModSettings([string]$Id, $Settings) {
    $key = "$Engine\Mods\$Id"
    if (Test-Path "$key\Settings") { Remove-Item "$key\Settings" -Recurse -Force }
    $null = New-Item "$key\Settings" -Force
    # Eckige Klammern in Namen sind für PowerShell Platzhalter, deshalb direkt über .NET.
    $handle = [Microsoft.Win32.Registry]::LocalMachine.OpenSubKey("SOFTWARE\Windhawk\Engine\Mods\$Id\Settings", $true)
    try {
        foreach ($name in $Settings.Keys) {
            $kind = if ($Settings[$name] -is [int]) { 'DWord' } else { 'String' }
            $handle.SetValue($name, $Settings[$name], [Microsoft.Win32.RegistryValueKind]$kind)
        }
    } finally { $handle.Close() }
    # An diesem Wert erkennt Windhawk, dass es die Einstellungen neu laden muss.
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
            # Von diesem Skript begrenzt: neue Programme ergänzen, eigene Einträge des Benutzers behalten.
            $null = New-ItemProperty "$Engine\Settings" 'Include' -Value (($allowed + $new) -join '|') -PropertyType String -Force
            Restart-Service Windhawk -Force
            Write-Log "Windhawk darf jetzt in $($allowed.Count + $new.Count) Programme"
        } else { Write-Log 'Windhawk ist schon da und behält seine Einstellungen' }
        return
    }
    if (Get-Process windhawk -ErrorAction SilentlyContinue) { throw 'Eine portable Version von Windhawk läuft. Beende sie zuerst, zwei Versionen stören sich.' }
    $setup = Join-Path $Temp 'windhawk_setup.exe'
    Get-Verified $Catalog.windhawk.url $Catalog.windhawk.sha256 $setup
    $script:State.installedWindhawk = $true
    Save-State
    # Die Grenze steht schon vor dem ersten Start, damit Windhawk nie in ein Spiel gelangt.
    if (-not (Test-Path "$Engine\Settings")) { $null = New-Item "$Engine\Settings" -Force }
    Set-Limits
    $process = Start-Process $setup '/S /STANDARD' -PassThru -Wait
    if ($process.ExitCode -ne 0 -or -not (Get-WindhawkFolder)) { throw "Windhawk ließ sich nicht installieren (Code $($process.ExitCode))." }
    $settings = Get-ItemProperty "$Engine\Settings"
    if ($settings.Exclude -ne '*' -or $settings.Include -ne $Programs) {
        Set-Limits
        Restart-Service Windhawk -Force
    }
    Remove-Item -LiteralPath "$env:PUBLIC\Desktop\Windhawk.lnk" -Force -ErrorAction SilentlyContinue
    Write-Log "Windhawk $($Catalog.windhawk.version) ist installiert"
}

function Install-Mod($Mod, [string]$Temp) {
    $key = "$Engine\Mods\$($Mod.id)"
    $settings = [ordered]@{}
    foreach ($property in $Mod.defaults.PSObject.Properties) { $settings[$property.Name] = $property.Value }
    $own = Read-Template (Join-Path $Root "windhawk\$($Mod.settings)")
    foreach ($name in $own.Keys) { $settings[$name] = $own[$name] }

    $known = @($script:State.mods | Where-Object { $_.id -eq $Mod.id })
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
        $local = Join-Path $Root "windhawk\eigene\$($Mod.id)"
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
        # Zuerst abgeschaltet anlegen, damit der Mod erst mit fertigen Einstellungen startet.
        $null = New-Item $key -Force
        $values = [ordered]@{ Disabled = 1; Include = $Mod.include; Exclude = ''; Architecture = 'x86-64'; Version = $Mod.version; LibraryFileName = $library }
        foreach ($name in $values.Keys) { $null = New-ItemProperty $key $name -Value $values[$name] -PropertyType $(if ($name -eq 'Disabled') { 'DWord' } else { 'String' }) -Force }
    }
    Set-ModSettings $Mod.id $settings
    $null = New-ItemProperty $key 'Disabled' -Value 0 -PropertyType DWord -Force
    Write-Log "Mod $($Mod.id) ist eingerichtet"
}

function Copy-Libraries {
    # Diese Bibliotheken legt Windhawk sonst selbst an, sobald man einen Mod über das Fenster installiert.
    $from = Join-Path (Get-WindhawkFolder) 'Compiler\x86_64-w64-mingw32\bin'
    $to = "$Data\Engine\Mods\64"
    $null = New-Item -ItemType Directory -Path $to -Force
    foreach ($pair in @('libc++.dll', 'libc++.whl'), @('libunwind.dll', 'libunwind.whl'), @('windhawk-mod-shim.dll', 'windhawk-mod-shim.dll')) {
        $target = Join-Path $to $pair[1]
        if (-not (Test-Path -LiteralPath $target)) { Copy-Item -LiteralPath (Join-Path $from $pair[0]) -Destination $target }
    }
}

function Set-ShellIcons {
    # Ordner, leere Datei und Laufwerk liest der Explorer schon beim Start, bevor der Icon-Mod da ist.
    # Dafür gibt es in Windows eine eigene Einstellung. Sie gilt für alle Benutzer, deshalb liegen die Dateien in ProgramData.
    if (-not $script:State.PSObject.Properties['shellIcons']) {
        $old = @(foreach ($name in $ShellIcons.Keys) {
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
    foreach ($name in $ShellIcons.Keys) {
        Copy-Item -LiteralPath (Join-Path $Root "assets\icons\$($ShellIcons[$name])") -Destination $IconFolder -Force
        $null = New-ItemProperty $IconKey $name -Value "$IconFolder\$($ShellIcons[$name]),0" -PropertyType String -Force
    }
}

function Restore-ShellIcons {
    if (-not $script:State.PSObject.Properties['shellIcons']) { return }
    foreach ($entry in $script:State.shellIcons) {
        if (-not (Test-Path $IconKey)) { break }
        if ($null -eq $entry.value) { Remove-ItemProperty $IconKey $entry.name -ErrorAction SilentlyContinue }
        else { $null = New-ItemProperty $IconKey $entry.name -Value $entry.value -PropertyType ExpandString -Force }
    }
    if (-not $script:State.shellIconKey -and (Test-Path $IconKey) -and (Get-Item $IconKey).ValueCount -eq 0) { Remove-Item $IconKey }
    Remove-Item -LiteralPath (Split-Path -Parent $IconFolder) -Recurse -Force -ErrorAction SilentlyContinue
}

function Install-Glass {
    if ($env:PROCESSOR_ARCHITECTURE -ne 'AMD64') { throw 'Der Glas-Look ist nur für PCs mit Intel- oder AMD-Prozessor vorbereitet.' }
    if ([Environment]::OSVersion.Version.Build -lt 22621) { throw 'Der Glas-Look braucht Windows 11 22H2 oder neuer.' }
    if (Test-Path -LiteralPath $StateFile) { $script:State = [IO.File]::ReadAllText($StateFile) | ConvertFrom-Json }
    else { $script:State = [pscustomobject]@{ installedWindhawk = $false; mods = @() }; Save-State }

    # In diesem Ordner dürfen andere Programme des Benutzers nichts austauschen.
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
    # Namen der Mods, die der Explorer gerade geladen hat.
    $names = foreach ($process in Get-Process explorer -ErrorAction SilentlyContinue) {
        try { $process.Modules | Where-Object { $_.FileName -like "$Data\Engine\Mods\64\*" } | ForEach-Object { $_.ModuleName } } catch { }
    }
    return @($names | Where-Object { $_ })
}

function Wait-ShellMod([int]$Seconds) {
    for ($i = 0; $i -lt $Seconds; $i++) {
        if (@(Get-ShellMods | Where-Object { $_ -like 'windows-11-taskbar-styler_*' }).Count) { return $true }
        Start-Sleep -Seconds 1
    }
    return $false
}

function Confirm-Shell {
    # Prüft, ob die Mods wirklich ankommen und ob der Explorer damit stabil läuft.
    $safe = Get-ItemProperty 'HKLM:\SOFTWARE\Windhawk\Settings' -ErrorAction SilentlyContinue
    if ($null -ne $safe -and $safe.PSObject.Properties['SafeMode'] -and $safe.SafeMode) {
        Write-Log 'Achtung: Windhawk läuft im abgesicherten Modus und lädt keine Mods. Er lässt sich im Fenster von Windhawk beenden.'
        return
    }
    if ((Get-Service Windhawk).Status -ne 'Running') { Start-Service Windhawk }
    if (-not (Wait-ShellMod 20)) {
        Write-Log 'Der Explorer hat die Mods noch nicht geladen und wird einmal neu gestartet'
        Stop-Process -Name explorer -Force -ErrorAction SilentlyContinue
        $null = Wait-ShellMod 30
    }
    # Stürzt der Explorer mit einem Mod immer wieder ab, laufen nach jedem Neustart nur neue Prozesse.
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
    $shell = @($Catalog.mods | Where-Object { $_.include -split '\|' -contains 'explorer.exe' })
    if ($restarts -ge 2) {
        foreach ($mod in $shell) { $null = New-ItemProperty "$Engine\Mods\$($mod.id)" 'Disabled' -Value 1 -PropertyType DWord -Force }
        Write-Log 'Achtung: Der Explorer ist mit den Mods mehrmals abgestürzt. Die Mods für Taskleiste und Explorer sind deshalb wieder abgeschaltet.'
        return
    }
    $loaded = Get-ShellMods
    $missing = @($shell | Where-Object { $id = $_.id; -not @($loaded | Where-Object { $_ -like "${id}_*" }).Count } | ForEach-Object { $_.id })
    if ($missing.Count -eq $shell.Count) {
        # Steckt Windhawk selbst im Explorer, liegt es an den Mods, sonst an etwas, das Windhawk aussperrt.
        $engine = @(Get-Process explorer -ErrorAction SilentlyContinue | ForEach-Object { try { $_.Modules.FileName } catch { } } | Where-Object { $_ -like '*\Windhawk\Engine\*\windhawk.dll' })
        if ($engine.Count) { Write-Log 'Achtung: Windhawk läuft im Explorer, aber keiner der Mods startet auf deiner Windows-Version.' }
        else { Write-Log "Achtung: Windhawk kommt nicht in den Explorer. Vermutlich blockiert ein Schutzprogramm oder ein Anti-Cheat-System das Programm (Dienst: $((Get-Service Windhawk).Status))." }
    }
    elseif ($missing.Count) { Write-Log "Achtung: Diese Mods laufen auf deiner Windows-Version nicht: $($missing -join ', ')" }
    else { Write-Log "Der Explorer hat alle $($shell.Count) Mods geladen" }
    $symbols = @(Get-ChildItem "$Data\Engine\Symbols" -Directory -ErrorAction SilentlyContinue | ForEach-Object { $_.Name })
    Write-Log "Symboldateien von Microsoft: $(if ($symbols.Count) { $symbols -join ', ' } else { 'noch keine' })"
}

function Remove-Mod($Record) {
    $key = "$Engine\Mods\$($Record.id)"
    if ($Record.existed) {
        if (-not (Test-Path $key)) { return }
        $settings = [ordered]@{}
        if ($null -ne $Record.settings) { foreach ($property in $Record.settings.PSObject.Properties) { $settings[$property.Name] = $property.Value } }
        Set-ModSettings $Record.id $settings
        $null = New-ItemProperty $key 'Disabled' -Value ([int]$Record.disabled) -PropertyType DWord -Force
        Write-Log "Mod $($Record.id) hat wieder deine früheren Einstellungen"
        return
    }
    if (Test-Path $key) {
        $null = New-ItemProperty $key 'Disabled' -Value 1 -PropertyType DWord -Force
        Start-Sleep -Seconds 1
        Remove-Item $key -Recurse -Force
    }
    if (Test-Path "$Engine\ModsWritable\$($Record.id)") { Remove-Item "$Engine\ModsWritable\$($Record.id)" -Recurse -Force }
    Remove-Item -LiteralPath "$Data\ModsSource\$($Record.id).wh.cpp" -Force -ErrorAction SilentlyContinue
    Write-Log "Mod $($Record.id) ist entfernt"
}

function Uninstall-Glass {
    if (-not (Test-Path -LiteralPath $StateFile)) { return }
    $script:State = [IO.File]::ReadAllText($StateFile) | ConvertFrom-Json
    Restore-ShellIcons
    foreach ($record in $script:State.mods) { Remove-Mod $record }

    $folder = Get-WindhawkFolder
    $others = @(Get-ChildItem "$Engine\Mods" -ErrorAction SilentlyContinue)
    if ($script:State.installedWindhawk -and $folder -and $others.Count) {
        Write-Log 'Windhawk bleibt, weil du eigene Mods darin hast'
    } elseif ($script:State.installedWindhawk) {
        if ($folder) {
            Start-Process (Join-Path $folder 'uninstall.exe') '/S' -Wait
            for ($i = 0; $i -lt 60 -and (Get-WindhawkFolder); $i++) { Start-Sleep -Seconds 1 }
            if (Get-WindhawkFolder) { throw 'Windhawk ließ sich nicht deinstallieren. Bitte unter Einstellungen > Apps entfernen.' }
            Start-Sleep -Seconds 2
        }
        if (Test-Path 'HKLM:\SOFTWARE\Windhawk') { Remove-Item 'HKLM:\SOFTWARE\Windhawk' -Recurse -Force }
        # Bibliotheken können noch kurz geladen sein.
        for ($i = 0; $i -lt 10 -and (Test-Path -LiteralPath $Data); $i++) {
            Remove-Item -LiteralPath $Data -Recurse -Force -ErrorAction SilentlyContinue
            if (Test-Path -LiteralPath $Data) { Start-Sleep -Seconds 1 }
        }
        if (Test-Path -LiteralPath $Data) { Write-Log "Reste in $Data sind noch in Benutzung und können nach einem Neustart gelöscht werden" }
        Write-Log 'Windhawk ist deinstalliert'
    }
    foreach ($record in $script:State.mods) {
        if (-not $record.existed) { Get-ChildItem "$Data\Engine\Mods\64\$($record.id)_*.dll" -ErrorAction SilentlyContinue | Remove-Item -Force -ErrorAction SilentlyContinue }
    }
    Remove-Item -LiteralPath $StateFile -Force
}

$null = New-Item -ItemType Directory -Path (Split-Path -Parent $LogFile) -Force
[IO.File]::WriteAllText($LogFile, '')
try {
    if ($Action -eq 'Install') { Install-Glass; Confirm-Shell } else { Uninstall-Glass }
    exit 0
} catch {
    Write-Log "Fehler: $($_.Exception.Message)"
    exit 1
}
