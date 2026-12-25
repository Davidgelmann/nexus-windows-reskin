<#
    Settings of the reskin, shared by the settings app and the scripts that apply them.
    They are stored in %LOCALAPPDATA%\NexusReskin\config.json.
#>

# Part of every signature: raise it when the package changes how settings are applied.
$KitVersion = '5'

# For each setting: the default, then the allowed choices or the allowed range.
$Options = [ordered]@{
    mode               = 'Dark', @('Dark', 'Light')
    accent             = '#56cfc4', '^#[0-9a-f]{6}$'
    colors             = $true, $null
    wallpaper          = $true, $null
    wallpaperFile      = '', '^[^"<>|*?]*$'
    lockScreen         = $true, $null
    lockScreenFile     = '', '^[^"<>|*?]*$'
    cursors            = $true, $null
    fonts              = $true, $null
    terminal           = $true, $null
    windhawk           = $true, $null
    desktopIcons       = $true, $null
    explorerIcons      = 'Motifs', @('Motifs', 'Folders', 'Windows')
    appIcons           = $true, $null
    startIcon          = $true, $null
    taskbar            = 'Center', @('Center', 'Left', 'Unchanged')
    dock               = $true, $null
    dockHeight         = 64, @(48, 88)
    dockIconSize       = 36, @(20, 52)
    dockMagnify        = $true, $null
    dockScale          = 120, @(105, 180)
    dockTray           = $true, $null
    startMenuGlass     = $true, $null
    notificationsGlass = $true, $null
    explorerGlass      = $true, $null
    settingsGlass      = $true, $null
    taskManagerGlass   = $true, $null
    glassTint          = 78, @(20, 100)
    glassBlur          = 24, @(0, 60)
    cornerRadius       = 16, @(0, 24)
    systemAnimations   = $true, $null
    windowAnimations   = $true, $null
    windowEffect       = 'swell', @('swell', 'windows10', 'genie', 'ink_splash', 'scorch', 'splinter', 'mirage', 'stipple')
    windowDuration     = 460, @(200, 1400)
    closeEffect        = 'none', @('none', 'perlin', 'thanos', 'shatter', 'glitch', 'tv_off', 'pixel_melt')
    startAnimation     = $true, $null
    startDuration      = 220, @(50, 400)
    folderAnimation    = $true, $null
    folderDuration     = 420, @(200, 1200)
    smoothScroll       = $true, $null
    scrollSpeed        = 450, @(50, 1000)
}

# The area of the installer behind a setting, and the settings each area depends on.
$Areas = [ordered]@{
    Colors     = @{ Title = 'Colors, accent and title bars'; Switch = 'colors'; Uses = 'mode', 'accent' }
    Wallpaper  = @{ Title = 'Wallpaper'; Switch = 'wallpaper'; Uses = 'mode', 'wallpaperFile' }
    LockScreen = @{ Title = 'Lock screen'; Switch = 'lockScreen'; Uses = 'mode', 'lockScreenFile' }
    Cursors    = @{ Title = 'Cursors'; Switch = 'cursors'; Uses = @() }
    Icons      = @{ Title = 'Desktop icons'; Switch = 'desktopIcons'; Uses = , 'explorerIcons' }
    Fonts      = @{ Title = 'Inter font'; Switch = 'fonts'; Uses = @() }
    Taskbar    = @{ Title = 'Taskbar alignment'; Switch = 'taskbar'; Uses = , 'taskbar' }
    Terminal   = @{ Title = 'Color schemes for Windows Terminal'; Switch = 'terminal'; Uses = @() }
    Animations = @{ Title = 'Windows animations'; Switch = 'systemAnimations'; Uses = @() }
    Glass      = @{ Title = 'Glass look, app icons and animations with Windhawk'; Switch = 'windhawk'; Uses = 'mode', 'accent', 'explorerIcons', 'appIcons', 'startIcon',
        'dock', 'dockHeight', 'dockIconSize', 'dockMagnify', 'dockScale', 'dockTray', 'startMenuGlass', 'notificationsGlass', 'explorerGlass', 'settingsGlass', 'taskManagerGlass',
        'glassTint', 'glassBlur', 'cornerRadius', 'windowAnimations', 'windowEffect', 'windowDuration', 'closeEffect', 'startAnimation', 'startDuration',
        'folderAnimation', 'folderDuration', 'smoothScroll', 'scrollSpeed' }
}

function Get-DefaultConfig {
    $config = [ordered]@{}
    foreach ($name in $Options.Keys) { $config[$name] = $Options[$name][0] }
    return $config
}

function ConvertTo-Setting([string]$Name, $Value) {
    # Anything that does not fit falls back to the default. The values end up in settings of other programs.
    $default = $Options[$Name][0]; $allowed = $Options[$Name][1]
    if ($default -is [bool]) { if ($Value -is [bool]) { return $Value } else { return $default } }
    if ($default -is [int]) {
        $number = 0
        if (-not [int]::TryParse("$Value", [ref]$number)) { return $default }
        return [Math]::Max($allowed[0], [Math]::Min($allowed[1], $number))
    }
    if ($allowed -is [array]) { foreach ($choice in $allowed) { if ($choice -eq "$Value") { return $choice } }; return $default }
    if ("$Value" -match $allowed) { return "$Value" }
    return $default
}

function Read-ConfigFile([string]$File) {
    $config = Get-DefaultConfig
    try { $saved = [IO.File]::ReadAllText($File) | ConvertFrom-Json } catch { $saved = $null }
    if ($null -ne $saved) {
        foreach ($property in $saved.PSObject.Properties) {
            if ($config.Contains($property.Name)) { $config[$property.Name] = ConvertTo-Setting $property.Name $property.Value }
        }
    }
    return $config
}

function Get-RecordArea($Record) {
    # Which area a value in the backup belongs to.
    $windows = 'Software\Microsoft\Windows'
    $explorer = "$windows\CurrentVersion\Explorer"
    if ($Record.key -in "$windows\DWM", "$windows\CurrentVersion\Themes\Personalize", "$explorer\Accent", 'Control Panel\Colors' -or $Record.name -eq 'AutoColorization') { return 'Colors' }
    if ($Record.key -eq "$explorer\Wallpapers" -or $Record.name -in 'WallPaper', 'WallpaperStyle', 'TileWallpaper') { return 'Wallpaper' }
    if ($Record.key -eq "$windows\CurrentVersion\ContentDeliveryManager") { return 'LockScreen' }
    if ($Record.key -like 'Control Panel\Cursors*') { return 'Cursors' }
    if ($Record.key -like "$explorer\CLSID\*") { return 'Icons' }
    if ($Record.key -eq 'Software\Microsoft\Windows NT\CurrentVersion\Fonts' -or ($Record.key -eq 'Control Panel\Desktop\WindowMetrics' -and $Record.name -like '*Font')) { return 'Fonts' }
    if ($Record.name -eq 'TaskbarAl') { return 'Taskbar' }
    return 'Animations'
}

function Get-CurrentConfig([string]$Root) {
    $file = Join-Path $Root 'config.json'
    if (Test-Path -LiteralPath $file) { return Read-ConfigFile $file }
    $config = Get-DefaultConfig
    if (Test-Path -LiteralPath (Join-Path $Root 'backup\state.json')) {
        # Installed by a version that had no settings yet.
        $light = [Microsoft.Win32.Registry]::GetValue('HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize', 'AppsUseLightTheme', 0)
        if ($light -eq 1) { $config.mode = 'Light' }
        $config.windhawk = Test-Path -LiteralPath (Join-Path $Root 'backup\windhawk.json')
        # What was skipped back then stays off. Animations are left on, because the first version had none.
        $state = [IO.File]::ReadAllText((Join-Path $Root 'backup\state.json')) | ConvertFrom-Json
        $found = @($state.values | Where-Object { $_ } | ForEach-Object { Get-RecordArea $_ })
        foreach ($area in 'Colors', 'Wallpaper', 'LockScreen', 'Cursors', 'Icons', 'Fonts') { $config[$Areas[$area].Switch] = $found -contains $area }
        if ($found -notcontains 'Taskbar') { $config.taskbar = 'Unchanged' }
        $config.terminal = Test-Path -LiteralPath (Join-Path $env:LOCALAPPDATA 'Microsoft\Windows Terminal\Fragments\NexusReskin')
    }
    return $config
}

function Save-Config($Config, [string]$File) {
    [IO.File]::WriteAllText($File, ([pscustomobject]$Config | ConvertTo-Json))
}

function Test-Area($Config, [string]$Area) {
    $value = $Config[$Areas[$Area].Switch]
    if ($Area -eq 'Taskbar') { return $value -ne 'Unchanged' }
    return [bool]$value
}

function Get-Signature($Config, [string]$Area) {
    $parts = foreach ($name in $Areas[$Area].Uses) {
        "$($Config[$name])"
        # A picture that was edited counts as a change.
        if ($name -like '*File' -and $Config[$name] -and (Test-Path -LiteralPath $Config[$name])) { (Get-Item -LiteralPath $Config[$name]).LastWriteTimeUtc.Ticks }
    }
    return @($KitVersion; $parts) -join '|'
}

function Test-Mod($Config, [string]$Id) {
    # Whether the settings need a Windhawk mod.
    switch ($Id) {
        'windows-11-taskbar-styler' { return $Config.dock -or $Config.startIcon -or $Config.appIcons }
        'windows-11-start-menu-styler' { return $Config.startMenuGlass -or $Config.appIcons }
        'windows-11-notification-center-styler' { return $Config.notificationsGlass }
        'taskbar-icon-size' { return $Config.dock }
        'icon-resource-redirect' { return $Config.appIcons -or $Config.explorerIcons -ne 'Windows' }
        'taskbar-dock-animation' { return $Config.dockMagnify }
        'nexus-tray-effects' { return $Config.dock -and $Config.dockTray }
        'smooth-scroll-win32' { return $Config.smoothScroll }
        'file-explorer-content-animation' { return $Config.folderAnimation }
        'windows-animations' { return $Config.windowAnimations -or $Config.closeEffect -ne 'none' }
        'windows-11-file-explorer-styler' { return $Config.explorerGlass }
        'windows-11-settings-styler' { return $Config.settingsGlass }
        'translucent-taskmgr' { return $Config.taskManagerGlass }
        'nexus-start-guard' { return $Config.startMenuGlass }
        'nexus-start-animation' { return $Config.startAnimation }
    }
    return $true
}

function Join-Color([string]$From, [string]$To, [double]$Share) {
    $parts = foreach ($start in 1, 3, 5) {
        $a = [Convert]::ToInt32($From.Substring($start, 2), 16); $b = [Convert]::ToInt32($To.Substring($start, 2), 16)
        ([int][Math]::Round($a + ($b - $a) * $Share)).ToString('x2')
    }
    return '#' + ($parts -join '')
}

function Get-Contrast([string]$Color) {
    # Contrast ratio against white, as defined by WCAG.
    $sum = 0
    foreach ($pair in @(1, 0.2126), @(3, 0.7152), @(5, 0.0722)) {
        $value = [Convert]::ToInt32($Color.Substring($pair[0], 2), 16) / 255
        $sum += $pair[1] * $(if ($value -le 0.04045) { $value / 12.92 } else { [Math]::Pow(($value + 0.055) / 1.055, 2.4) })
    }
    return 1.05 / ($sum + 0.05)
}

function Get-AccentRamp([string]$Accent) {
    # Windows shows the shade "Light2" (second) as the accent color in dark mode and "Dark1" (fifth) in light
    # mode. By default the two accents of NEXUS OS are there, #56cfc4 and #0b6e69 from desktop/nexus-ui.
    if ($Accent -eq '#56cfc4') { return '#a9e8e1', '#56cfc4', '#35a59c', '#1f8a83', '#0b6e69', '#0c454e', '#06201e', '#56cfc4' }
    $bright = $Accent
    for ($i = 0; $i -lt 20 -and (Get-Contrast $bright) -gt 5; $i++) { $bright = Join-Color $bright '#ffffff' 0.1 }
    $deep = $Accent
    for ($i = 0; $i -lt 40 -and (Get-Contrast $deep) -lt 5; $i++) { $deep = Join-Color $deep '#000000' 0.06 }
    return (Join-Color $bright '#ffffff' 0.5), $bright, (Join-Color $bright $deep 0.4), (Join-Color $bright $deep 0.7), $deep, (Join-Color $deep '#000000' 0.35), (Join-Color $deep '#000000' 0.7), $bright
}

function Get-TemplateValues($Config, [string]$Root) {
    # Glass as in docs/DESIGN_SYSTEM.md of nexus-os: a tint of 78% (C7) above other windows by default.
    $colors = @{
        Dark  = @{ GLASS = '202E3A'; SOLID = '#182023'; RIM_LIGHT = '#99E6FFFB'; RIM_SOFT = '#26E6FFFB'; RIM = '#33E6FFFB'; FIELD = '#990F1416'; MUTED = '#A5B3B9' }
        Light = @{ GLASS = 'FFFFFF'; SOLID = '#FFFFFF'; RIM_LIGHT = '#E6FFFFFF'; RIM_SOFT = '#66D5DCDF'; RIM = '#997F9299'; FIELD = '#99F3F5F6'; MUTED = '#4D5B61' }
    }
    $values = $colors[$Config.mode]
    $values.GLASS = '#' + ([int][Math]::Round($Config.glassTint * 2.55)).ToString('X2') + $values.GLASS
    $values.ACCENT = (Get-AccentRamp $Config.accent)[$(if ($Config.mode -eq 'Dark') { 1 } else { 4 })].ToUpperInvariant()
    # Whole windows carry a lighter tint than the dock: 55 with the default of 78.
    $window = [Math]::Min(100, [int][Math]::Round($Config.glassTint * 55 / 78))
    $values.WINDOW_TINT = "$window"
    $values.WINDOW_OPACITY = ($window / 100).ToString('0.00', [Globalization.CultureInfo]::InvariantCulture)
    $values.BLUR = "$($Config.glassBlur)"
    $values.RADIUS = "$($Config.cornerRadius)"
    # The glass next to the clock lies inside a 12 px wide border, which takes half its width off the corners.
    $values.RADIUS_TRAY = if ($Config.cornerRadius) { "$($Config.cornerRadius + 6)" } else { '0' }
    $values.RADIUS_LARGE = "$([int]($Config.cornerRadius * 1.5))"
    $values.DOCK_HEIGHT = "$($Config.dockHeight)"
    $values.DOCK_ICON = "$([Math]::Min($Config.dockIconSize, $Config.dockHeight - 16))"
    $values.DOCK_BUTTON = "$([int]([int]$values.DOCK_ICON * 1.5))"
    $values.DOCK_SCALE = "$($Config.dockScale)"
    $values.TRAY_SCALE = if ($Config.dockMagnify) { "$($Config.dockScale)" } else { '100' }
    $values.WINDOW_MOTION = "$([int]$Config.windowAnimations)"
    $values.WINDOW_EFFECT = $Config.windowEffect
    $values.WINDOW_TIME = "$($Config.windowDuration)"
    $values.CLOSE_MOTION = "$([int]($Config.closeEffect -ne 'none'))"
    $values.CLOSE_EFFECT = $(if ($Config.closeEffect -eq 'none') { 'perlin' } else { $Config.closeEffect })
    $values.START_TIME = "$($Config.startDuration)"
    $values.FOLDER_TIME = "$($Config.folderDuration)"
    $values.SCROLL_SPEED = "$($Config.scrollSpeed)"
    $values.NEXUS = [Security.SecurityElement]::Escape($Root)
    $values.FOLDER = $Root.Replace("'", "''")
    return $values
}

function Expand-Template([string]$Text, $Config, $Values) {
    # Parts between "# if name" and "# end" only stay when that setting is on.
    $keep = $true
    $lines = foreach ($line in $Text -split "`r?`n") {
        if ($line -match '^# if (\w+)(?:=(\w+))?$') { $keep = if ($Matches[2]) { $Config[$Matches[1]] -eq $Matches[2] } else { $Config[$Matches[1]] }; continue }
        if ($line -eq '# end') { $keep = $true; continue }
        if ($keep) { $line }
    }
    $result = $lines -join "`n"
    foreach ($name in $Values.Keys) { $result = $result.Replace("%$name%", $Values[$name]) }
    return $result
}
