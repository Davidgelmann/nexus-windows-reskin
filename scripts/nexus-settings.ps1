<#
.SYNOPSIS
    The settings app of the reskin.
.DESCRIPTION
    Shows every setting from nexus-config.ps1. Nothing changes until "Apply" is clicked. Then
    nexus-reskin.ps1 -Action Apply does the work and only touches what is different.
.PARAMETER Render
    Saves a picture of every page into this folder and closes. For tests and the README.
#>
param([string]$Render = '')

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version 2.0
. (Join-Path $PSScriptRoot 'nexus-config.ps1')
Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase, System.Windows.Forms

$Kit = Split-Path -Parent $PSScriptRoot
$Root = Join-Path $env:LOCALAPPDATA 'NexusReskin'
$Installer = Join-Path $PSScriptRoot 'nexus-reskin.ps1'
# Uninstalling deletes the folder of this script, so do not keep it open.
Set-Location $env:SystemRoot
[Environment]::CurrentDirectory = $env:SystemRoot

$script:Config = Get-CurrentConfig $Root
$script:Rows = @()
$script:Loading = $false
$script:Process = $null

Add-Type -ReferencedAssemblies PresentationCore, WindowsBase -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
using System.Windows;
using System.Windows.Interop;
using System.Windows.Media.Imaging;
namespace NexusReskin {
    public static class Icons {
        [DllImport("user32.dll", CharSet = CharSet.Unicode)]
        static extern uint PrivateExtractIconsW(string file, int index, int width, int height, IntPtr[] icons, uint[] ids, uint count, uint flags);
        [DllImport("user32.dll")]
        static extern bool DestroyIcon(IntPtr icon);
        [DllImport("dwmapi.dll")]
        static extern int DwmSetWindowAttribute(IntPtr window, int attribute, ref int value, int size);
        public static BitmapSource Load(string file, int number, int size) {
            var icons = new IntPtr[1];
            if (PrivateExtractIconsW(file, -number, size, size, icons, new uint[1], 1, 0) != 1 || icons[0] == IntPtr.Zero) return null;
            try {
                var image = Imaging.CreateBitmapSourceFromHIcon(icons[0], Int32Rect.Empty, BitmapSizeOptions.FromEmptyOptions());
                image.Freeze();
                return image;
            } finally { DestroyIcon(icons[0]); }
        }
        public static void SetDarkTitleBar(IntPtr window, bool dark) { int value = dark ? 1 : 0; DwmSetWindowAttribute(window, 20, ref value, 4); }
    }
}
'@

[xml]$xaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="NEXUS Settings" Width="980" Height="760" MinWidth="820" MinHeight="600" WindowStartupLocation="CenterScreen"
        FontFamily="Inter, Segoe UI" FontSize="14" Background="{DynamicResource Back}" Foreground="{DynamicResource Text}" UseLayoutRounding="True">
  <Window.Resources>
    <Style TargetType="CheckBox">
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="CheckBox">
        <Border x:Name="Track" Width="46" Height="26" CornerRadius="13" Background="{DynamicResource Field}" BorderBrush="{DynamicResource Edge}" BorderThickness="1">
          <Ellipse x:Name="Knob" Width="16" Height="16" Fill="{DynamicResource Muted}" HorizontalAlignment="Left" Margin="4,0,4,0"/>
        </Border>
        <ControlTemplate.Triggers>
          <Trigger Property="IsChecked" Value="True">
            <Setter TargetName="Track" Property="Background" Value="{DynamicResource Accent}"/>
            <Setter TargetName="Track" Property="BorderBrush" Value="{DynamicResource Accent}"/>
            <Setter TargetName="Knob" Property="HorizontalAlignment" Value="Right"/>
            <Setter TargetName="Knob" Property="Fill" Value="{DynamicResource OnAccent}"/>
          </Trigger>
          <Trigger Property="IsKeyboardFocused" Value="True"><Setter TargetName="Track" Property="BorderBrush" Value="{DynamicResource Text}"/></Trigger>
        </ControlTemplate.Triggers>
      </ControlTemplate></Setter.Value></Setter>
    </Style>
    <Style TargetType="RadioButton">
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Margin" Value="0,0,8,8"/>
      <Setter Property="Foreground" Value="{DynamicResource Text}"/>
      <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="RadioButton">
        <Border x:Name="Pill" CornerRadius="12" Padding="14,8" Background="{DynamicResource Field}" BorderBrush="{DynamicResource Edge}" BorderThickness="2"><ContentPresenter/></Border>
        <ControlTemplate.Triggers>
          <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="Pill" Property="Background" Value="{DynamicResource Hover}"/></Trigger>
          <Trigger Property="IsChecked" Value="True"><Setter TargetName="Pill" Property="BorderBrush" Value="{DynamicResource Accent}"/></Trigger>
          <Trigger Property="IsKeyboardFocused" Value="True"><Setter TargetName="Pill" Property="Background" Value="{DynamicResource Hover}"/></Trigger>
        </ControlTemplate.Triggers>
      </ControlTemplate></Setter.Value></Setter>
    </Style>
    <Style TargetType="Button">
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Foreground" Value="{DynamicResource Text}"/>
      <Setter Property="Background" Value="{DynamicResource Field}"/>
      <Setter Property="BorderBrush" Value="{DynamicResource Edge}"/>
      <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="Button">
        <Border x:Name="Pill" CornerRadius="12" Padding="16,9" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="1"><ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/></Border>
        <ControlTemplate.Triggers>
          <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="Pill" Property="Opacity" Value="0.85"/></Trigger>
          <Trigger Property="IsKeyboardFocused" Value="True"><Setter TargetName="Pill" Property="BorderBrush" Value="{DynamicResource Text}"/></Trigger>
          <Trigger Property="IsEnabled" Value="False"><Setter TargetName="Pill" Property="Opacity" Value="0.45"/></Trigger>
        </ControlTemplate.Triggers>
      </ControlTemplate></Setter.Value></Setter>
    </Style>
    <Style x:Key="Bar" TargetType="RepeatButton">
      <Setter Property="Focusable" Value="False"/>
      <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="RepeatButton">
        <Border Background="Transparent" Height="22"><Border Height="6" CornerRadius="3" Background="{TemplateBinding Background}"/></Border>
      </ControlTemplate></Setter.Value></Setter>
    </Style>
    <Style TargetType="Slider">
      <Setter Property="IsMoveToPointEnabled" Value="True"/>
      <Setter Property="IsSnapToTickEnabled" Value="True"/>
      <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="Slider">
        <Track x:Name="PART_Track">
          <Track.DecreaseRepeatButton><RepeatButton Style="{StaticResource Bar}" Background="{DynamicResource Accent}" Command="Slider.DecreaseLarge"/></Track.DecreaseRepeatButton>
          <Track.IncreaseRepeatButton><RepeatButton Style="{StaticResource Bar}" Background="{DynamicResource Edge}" Command="Slider.IncreaseLarge"/></Track.IncreaseRepeatButton>
          <Track.Thumb><Thumb Cursor="Hand"><Thumb.Template><ControlTemplate TargetType="Thumb"><Ellipse Width="20" Height="20" Fill="{DynamicResource Accent}" Stroke="{DynamicResource Panel}" StrokeThickness="4"/></ControlTemplate></Thumb.Template></Thumb></Track.Thumb>
        </Track>
      </ControlTemplate></Setter.Value></Setter>
    </Style>
    <Style TargetType="TextBox">
      <Setter Property="Foreground" Value="{DynamicResource Text}"/>
      <Setter Property="CaretBrush" Value="{DynamicResource Text}"/>
      <Setter Property="Background" Value="{DynamicResource Field}"/>
      <Setter Property="BorderBrush" Value="{DynamicResource Edge}"/>
      <Setter Property="Padding" Value="8,6"/>
    </Style>
    <Style TargetType="ScrollBar">
      <Setter Property="Width" Value="12"/><Setter Property="MinWidth" Value="12"/>
      <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="ScrollBar">
        <Track x:Name="PART_Track" IsDirectionReversed="True">
          <Track.DecreaseRepeatButton><RepeatButton Command="ScrollBar.PageUpCommand" Opacity="0" Focusable="False"/></Track.DecreaseRepeatButton>
          <Track.IncreaseRepeatButton><RepeatButton Command="ScrollBar.PageDownCommand" Opacity="0" Focusable="False"/></Track.IncreaseRepeatButton>
          <Track.Thumb><Thumb MinHeight="30"><Thumb.Template><ControlTemplate TargetType="Thumb"><Border Background="Transparent"><Border Width="6" CornerRadius="3" Background="{DynamicResource Edge}"/></Border></ControlTemplate></Thumb.Template></Thumb></Track.Thumb>
        </Track>
      </ControlTemplate></Setter.Value></Setter>
    </Style>
    <Style TargetType="ListBoxItem">
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Foreground" Value="{DynamicResource Text}"/>
      <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="ListBoxItem">
        <Border x:Name="Pill" CornerRadius="12" Padding="14,11" Margin="0,0,0,4" Background="Transparent"><ContentPresenter/></Border>
        <ControlTemplate.Triggers>
          <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="Pill" Property="Background" Value="{DynamicResource Field}"/></Trigger>
          <Trigger Property="IsSelected" Value="True"><Setter TargetName="Pill" Property="Background" Value="{DynamicResource Hover}"/><Setter Property="FontWeight" Value="Bold"/></Trigger>
        </ControlTemplate.Triggers>
      </ControlTemplate></Setter.Value></Setter>
    </Style>
  </Window.Resources>
  <Grid x:Name="Main">
    <Grid.ColumnDefinitions><ColumnDefinition Width="212"/><ColumnDefinition/></Grid.ColumnDefinitions>
    <Border Background="{DynamicResource Panel}">
      <DockPanel Margin="14,20,14,14">
        <StackPanel DockPanel.Dock="Top" Orientation="Horizontal" Margin="8,0,0,20">
          <Image x:Name="Logo" Width="34" Height="34"/>
          <TextBlock Text="NEXUS" FontWeight="Bold" FontSize="18" VerticalAlignment="Center" Margin="12,0,0,0"/>
        </StackPanel>
        <TextBlock x:Name="State" DockPanel.Dock="Bottom" TextWrapping="Wrap" FontSize="12" Margin="8,0" Foreground="{DynamicResource Muted}"/>
        <ListBox x:Name="Pages" Background="Transparent" BorderThickness="0" ScrollViewer.HorizontalScrollBarVisibility="Disabled">
          <ListBox.Template><ControlTemplate TargetType="ListBox"><ScrollViewer Focusable="False" VerticalScrollBarVisibility="Auto"><ItemsPresenter/></ScrollViewer></ControlTemplate></ListBox.Template>
        </ListBox>
      </DockPanel>
    </Border>
    <Grid Grid.Column="1">
      <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
      <Border x:Name="Preview" Height="176" Margin="20,20,20,4" CornerRadius="18" ClipToBounds="True">
        <Grid>
          <Border x:Name="PreviewWindow" Width="250" Height="104" HorizontalAlignment="Center" VerticalAlignment="Top" Margin="0,14,0,0" CornerRadius="9" BorderThickness="1">
            <Grid>
              <Grid.RowDefinitions><RowDefinition Height="24"/><RowDefinition/></Grid.RowDefinitions>
              <TextBlock x:Name="PreviewTitle" Text="File Explorer" FontSize="11" Margin="11,5,0,0"/>
              <StackPanel x:Name="PreviewFiles" Grid.Row="1" Orientation="Horizontal" HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Grid>
          </Border>
          <Border x:Name="PreviewDock" VerticalAlignment="Bottom" Margin="8,0,8,5" Padding="6,0" BorderThickness="1"><StackPanel x:Name="PreviewApps" Orientation="Horizontal" VerticalAlignment="Center"/></Border>
        </Grid>
      </Border>
      <ScrollViewer x:Name="Scroll" Grid.Row="1" VerticalScrollBarVisibility="Visible" Padding="20,8,8,8"><StackPanel x:Name="Content"/></ScrollViewer>
      <Border Grid.Row="2" Background="{DynamicResource Panel}" Padding="20,12">
        <DockPanel>
          <Button x:Name="Apply" DockPanel.Dock="Right" Content="Apply" MinWidth="120" FontWeight="Bold" Background="{DynamicResource Accent}" BorderBrush="{DynamicResource Accent}" Foreground="{DynamicResource OnAccent}"/>
          <Button x:Name="Reset" DockPanel.Dock="Right" Content="Reset to defaults" Margin="0,0,10,0"/>
          <TextBlock x:Name="Status" VerticalAlignment="Center" TextWrapping="Wrap" Margin="0,0,12,0" Foreground="{DynamicResource Muted}"/>
        </DockPanel>
      </Border>
      <Border x:Name="Work" Grid.RowSpan="3" Background="{DynamicResource Back}" Visibility="Collapsed" Padding="28">
        <DockPanel>
          <TextBlock x:Name="WorkTitle" DockPanel.Dock="Top" FontSize="22" FontWeight="Bold" TextWrapping="Wrap"/>
          <TextBlock x:Name="WorkHint" DockPanel.Dock="Top" TextWrapping="Wrap" Margin="0,8,0,14" Foreground="{DynamicResource Muted}"/>
          <StackPanel DockPanel.Dock="Bottom" Orientation="Horizontal" HorizontalAlignment="Right" Margin="0,14,0,0"><Button x:Name="Back" Content="Back to settings" IsEnabled="False"/></StackPanel>
          <TextBox x:Name="Log" IsReadOnly="True" TextWrapping="Wrap" VerticalScrollBarVisibility="Auto" BorderThickness="1" Padding="14" AutomationProperties.Name="Progress"/>
        </DockPanel>
      </Border>
    </Grid>
  </Grid>
</Window>
'@
$window = [Windows.Markup.XamlReader]::Load((New-Object Xml.XmlNodeReader $xaml))
$ui = @{}
foreach ($name in 'Main', 'Logo', 'State', 'Pages', 'Preview', 'PreviewWindow', 'PreviewTitle', 'PreviewFiles', 'PreviewDock', 'PreviewApps', 'Scroll', 'Content', 'Apply', 'Reset', 'Status', 'Work', 'WorkTitle', 'WorkHint', 'Back', 'Log') { $ui[$name] = $window.FindName($name) }

function New-Brush([string]$Color) { return New-Object Windows.Media.SolidColorBrush ([Windows.Media.ColorConverter]::ConvertFromString($Color)) }

$script:Pictures = @{}
function Get-Image([string]$File, [int]$Width = 0) {
    # Read completely, so that the file can be replaced or deleted while the app is open.
    if (-not $script:Pictures.ContainsKey($File)) {
        $image = New-Object Windows.Media.Imaging.BitmapImage
        $image.BeginInit()
        $image.CacheOption = 'OnLoad'
        if ($Width) { $image.DecodePixelWidth = $Width }
        $image.UriSource = [Uri]$File
        $image.EndInit()
        $image.Freeze()
        $script:Pictures[$File] = $image
    }
    return $script:Pictures[$File]
}

function Get-IconSet([string]$Style) {
    # Folder, Desktop, Downloads, Documents, Pictures, drive, Music, Videos under their numbers in Windows.
    if (-not $script:Pictures.ContainsKey($Style)) {
        $files = switch ($Style) {
            'Motifs' { , (Join-Path $Kit 'assets\icons\nexus-icons.dll') }
            'Folders' { , (Join-Path $Kit 'assets\icons-classic\nexus-icons.dll') }
            default { (Join-Path $env:SystemRoot 'SystemResources\imageres.dll.mun'), (Join-Path $env:SystemRoot 'System32\imageres.dll') }
        }
        $script:Pictures[$Style] = @(foreach ($number in 3, 183, 184, 112, 113, 30, 108, 189) {
                foreach ($file in $files) { $icon = [NexusReskin.Icons]::Load($file, $number, 64); if ($icon) { $icon; break } }
            })
    }
    return $script:Pictures[$Style]
}

function Add-Icons($Panel, $Sources, [double]$Size, [double]$Gap) {
    foreach ($source in $Sources) {
        $image = New-Object Windows.Controls.Image
        $image.Source = $source; $image.Width = $Size; $image.Height = $Size; $image.Margin = "$Gap,0,$Gap,0"
        [Windows.Media.RenderOptions]::SetBitmapScalingMode($image, 'HighQuality')
        $null = $Panel.Children.Add($image)
    }
}

function Update-Theme {
    $dark = $script:Config.mode -eq 'Dark'
    $ramp = Get-AccentRamp $script:Config.accent
    $colors = if ($dark) { @{ Back = '#0f1416'; Panel = '#182023'; Field = '#1d272b'; Hover = '#2a363b'; Edge = '#73848b'; Text = '#edf2f3'; Muted = '#a5b3b9'; Accent = $ramp[1]; OnAccent = '#0f1416' } }
    else { @{ Back = '#f3f5f6'; Panel = '#ffffff'; Field = '#f7f9fa'; Hover = '#e3eaec'; Edge = '#7f9299'; Text = '#182023'; Muted = '#4d5b61'; Accent = $ramp[4]; OnAccent = '#ffffff' } }
    foreach ($name in $colors.Keys) { $window.Resources[$name] = (New-Brush $colors[$name]).PSObject.BaseObject }
    $handle = (New-Object Windows.Interop.WindowInteropHelper $window).Handle
    if ($handle -ne [IntPtr]::Zero) { [NexusReskin.Icons]::SetDarkTitleBar($handle, $dark) }
}

function Update-Preview {
    # A sketch at about two thirds of the real size. Windows blurs what is behind the glass, this picture does not.
    $config = $script:Config
    $dark = $config.mode -eq 'Dark'
    $file = Join-Path $Kit "assets\wallpapers\nexus-$($config.mode.ToLower()).png"
    if ($config.wallpaperFile -and (Test-Path -LiteralPath $config.wallpaperFile)) { $file = $config.wallpaperFile }
    try { $brush = New-Object Windows.Media.ImageBrush (Get-Image $file 1100); $brush.Stretch = 'UniformToFill'; $ui.Preview.Background = $brush }
    catch { $ui.Preview.Background = $window.Resources['Panel'] }

    $base = if ($dark) { '182023' } else { 'FFFFFF' }
    $tint = if ($config.windhawk -and $config.explorerGlass) { [int]($config.glassTint * 55 / 78 * 2.55) } else { 255 }
    $ui.PreviewWindow.Background = New-Brush ('#' + [Math]::Min(255, $tint).ToString('X2') + $base)
    $ui.PreviewWindow.BorderBrush = $window.Resources['Edge']
    $ui.PreviewTitle.Foreground = $window.Resources['Text']
    $ui.PreviewFiles.Children.Clear()
    $style = if ($config.windhawk) { $config.explorerIcons } else { 'Windows' }
    Add-Icons $ui.PreviewFiles @((Get-IconSet $style) | Select-Object -First 6) 32 3

    $dock = $config.windhawk -and $config.dock
    $values = Get-TemplateValues $config $Root
    $ui.PreviewDock.Background = New-Brush $(if ($dock) { $values.GLASS } elseif ($dark) { '#F0202020' } else { '#F0F3F3F3' })
    $ui.PreviewDock.BorderBrush = New-Brush $(if ($dock) { $values.RIM } else { '#22888888' })
    $ui.PreviewDock.CornerRadius = New-Object Windows.CornerRadius $(if ($dock) { $config.cornerRadius * 0.66 } else { 0 })
    $ui.PreviewDock.Height = $(if ($dock) { $config.dockHeight - 8 } else { 48 }) * 0.66
    $ui.PreviewDock.Margin = $(if ($dock) { '8,0,8,5' } else { '0' })
    $ui.PreviewDock.HorizontalAlignment = $(if (-not $dock) { 'Stretch' } elseif ($config.taskbar -eq 'Left') { 'Left' } else { 'Center' })
    $ui.PreviewApps.HorizontalAlignment = $(if ($config.taskbar -eq 'Left') { 'Left' } else { 'Center' })
    $ui.PreviewApps.Children.Clear()
    $size = $(if ($dock) { [int]$values.DOCK_ICON } else { 24 }) * 0.66
    if ($config.windhawk -and $config.startIcon) { Add-Icons $ui.PreviewApps (Get-Image (Join-Path $Kit 'assets\start\nexus-start.png')) $size ($size / 4) }
    else { Add-Icons $ui.PreviewApps ([NexusReskin.Icons]::Load("$env:SystemRoot\explorer.exe", 107, 64)) $size ($size / 4) }
    if ($config.windhawk -and $config.appIcons) {
        $apps = foreach ($name in 'explorer', 'edge', 'terminal', 'settings', 'spotify') { Get-Image (Join-Path $Kit "assets\apps\$name.png") }
        Add-Icons $ui.PreviewApps $apps $size ($size / 4)
    } else { Add-Icons $ui.PreviewApps ([NexusReskin.Icons]::Load("$env:SystemRoot\explorer.exe", 100, 64)) $size ($size / 4) }
}

function Update-Rows {
    foreach ($row in $script:Rows) {
        $on = $true
        foreach ($need in $row.Needs) { if (-not $script:Config[$need]) { $on = $false } }
        $row.Card.IsEnabled = $on
        $row.Card.Opacity = $(if ($on) { 1 } else { 0.5 })
    }
    $ui.Status.Text = $(if ($script:Config.windhawk) { 'Nothing changes on your PC until you click Apply.' } else { 'Windhawk is off. Glass, dock, app icons and most animations need it, see Setup.' })
}

function Set-Setting([string]$Name, $Value) {
    if ($script:Loading) { return }
    $script:Config[$Name] = ConvertTo-Setting $Name $Value
    if ($Name -in 'mode', 'accent') { Update-Theme }
    Update-Preview
    Update-Rows
}

function New-Text([string]$Text, [string]$Color = 'Text', [double]$Size = 14) {
    $block = New-Object Windows.Controls.TextBlock
    $block.Text = $Text; $block.TextWrapping = 'Wrap'; $block.FontSize = $Size
    $block.SetResourceReference([Windows.Controls.TextBlock]::ForegroundProperty, $Color)
    return $block
}

function Add-Card([string]$Title, [string]$Hint, [string[]]$Needs, $Side, $Below) {
    $card = New-Object Windows.Controls.Border
    $card.CornerRadius = New-Object Windows.CornerRadius 16
    $card.Padding = '18,14,18,14'; $card.Margin = '0,0,0,8'
    $card.SetResourceReference([Windows.Controls.Border]::BackgroundProperty, 'Panel')
    $panel = New-Object Windows.Controls.DockPanel
    if ($Side) { $Side.VerticalAlignment = 'Center'; $Side.Margin = '16,0,0,0'; [Windows.Controls.DockPanel]::SetDock($Side, 'Right'); $null = $panel.Children.Add($Side) }
    $stack = New-Object Windows.Controls.StackPanel
    $stack.VerticalAlignment = 'Center'
    $heading = New-Text $Title; $heading.FontWeight = 'Bold'; $null = $stack.Children.Add($heading)
    if ($Hint) { $note = New-Text $Hint 'Muted' 12.5; $note.Margin = '0,3,0,0'; $null = $stack.Children.Add($note) }
    if ($Below) { $Below.Margin = '0,10,0,0'; $null = $stack.Children.Add($Below) }
    $null = $panel.Children.Add($stack)
    $card.Child = $panel
    $null = $ui.Content.Children.Add($card)
    $script:Rows += [pscustomobject]@{ Card = $card; Needs = @($Needs | Where-Object { $_ }) }
}

function Add-Toggle([string]$Name, [string]$Title, [string]$Hint, [string[]]$Needs = @()) {
    $box = New-Object Windows.Controls.CheckBox
    $box.IsChecked = $script:Config[$Name]; $box.Tag = $Name
    [Windows.Automation.AutomationProperties]::SetName($box, $Title)
    $box.Add_Checked({ Set-Setting $this.Tag $true })
    $box.Add_Unchecked({ Set-Setting $this.Tag $false })
    Add-Card $Title $Hint $Needs $box $null
}

function Add-Range([string]$Name, [string]$Title, [string]$Hint, [string]$Unit, [int]$Step = 1, [string[]]$Needs = @()) {
    $grid = New-Object Windows.Controls.DockPanel
    $number = New-Text "$($script:Config[$Name])$Unit"
    $number.Width = 76; $number.TextAlignment = 'Right'; $number.VerticalAlignment = 'Center'
    [Windows.Controls.DockPanel]::SetDock($number, 'Right')
    $slider = New-Object Windows.Controls.Slider
    $range = $Options[$Name][1]
    $slider.Minimum = $range[0]; $slider.Maximum = $range[1]; $slider.TickFrequency = $Step; $slider.SmallChange = $Step; $slider.LargeChange = $Step * 5
    $slider.Value = $script:Config[$Name]; $slider.Width = 260
    $slider.Tag = @{ Name = $Name; Number = $number; Unit = $Unit }
    [Windows.Automation.AutomationProperties]::SetName($slider, $Title)
    $slider.Add_ValueChanged({ $value = [int][Math]::Round($this.Value); $this.Tag.Number.Text = "$value$($this.Tag.Unit)"; Set-Setting $this.Tag.Name $value })
    $null = $grid.Children.Add($number); $null = $grid.Children.Add($slider)
    Add-Card $Title $Hint $Needs $grid $null
}

function Add-Choice([string]$Name, [string]$Title, [string]$Hint, $Choices, [string[]]$Needs = @()) {
    # $Choices: pairs of value and label. The label may be a finished control.
    $wrap = New-Object Windows.Controls.WrapPanel
    foreach ($choice in $Choices) {
        $button = New-Object Windows.Controls.RadioButton
        $button.GroupName = $Name; $button.Content = $choice[1]
        $button.IsChecked = $script:Config[$Name] -eq $choice[0]
        $button.Tag = @{ Name = $Name; Value = $choice[0] }
        [Windows.Automation.AutomationProperties]::SetName($button, "${Title}: $($choice[-1])")
        $button.Add_Checked({ Set-Setting $this.Tag.Name $this.Tag.Value })
        $null = $wrap.Children.Add($button)
    }
    Add-Card $Title $Hint $Needs $null $wrap
}

function Add-Button([string]$Title, [string]$Hint, [string]$Label, [scriptblock]$Action) {
    $button = New-Object Windows.Controls.Button
    $button.Content = $Label
    $button.Add_Click($Action)
    Add-Card $Title $Hint @() $button $null
}

function Add-Picture([string]$Name, [string]$Title, [string]$Hint, [string]$Need) {
    $panel = New-Object Windows.Controls.StackPanel
    $panel.Orientation = 'Horizontal'
    $pick = New-Object Windows.Controls.Button; $pick.Content = 'Choose picture'; $pick.Tag = $Name
    $pick.Add_Click({
            $dialog = New-Object Microsoft.Win32.OpenFileDialog
            $dialog.Filter = 'Pictures|*.png;*.jpg;*.jpeg;*.bmp'
            if ($dialog.ShowDialog($window)) { Set-Setting $this.Tag $dialog.FileName; Show-Page }
        })
    $null = $panel.Children.Add($pick)
    if ($script:Config[$Name]) {
        $clear = New-Object Windows.Controls.Button; $clear.Content = 'Use NEXUS'; $clear.Tag = $Name; $clear.Margin = '8,0,0,0'
        $clear.Add_Click({ Set-Setting $this.Tag ''; Show-Page })
        $null = $panel.Children.Add($clear)
        $Hint = "Your picture: $(Split-Path -Leaf $script:Config[$Name])"
    }
    Add-Card $Title $Hint (, $Need) $panel $null
}

function Add-Accent {
    $wrap = New-Object Windows.Controls.WrapPanel
    $box = New-Object Windows.Controls.TextBox
    foreach ($entry in @('#56cfc4', 'NEXUS teal'), @('#7d9bff', 'NEXUS blue'), @('#b18cff', 'Violet'), @('#ff8fb1', 'Pink'), @('#ff9d6b', 'Orange'), @('#f2c94c', 'Yellow'), @('#7ddc8a', 'Green'), @('#a5b3b9', 'Gray')) {
        $button = New-Object Windows.Controls.RadioButton
        $button.GroupName = 'accent'; $button.ToolTip = $entry[1]; $button.Tag = @{ Color = $entry[0]; Box = $box }
        $dot = New-Object Windows.Shapes.Ellipse; $dot.Width = 22; $dot.Height = 22; $dot.Fill = New-Brush $entry[0]
        $button.Content = $dot
        $button.IsChecked = $script:Config.accent -eq $entry[0]
        [Windows.Automation.AutomationProperties]::SetName($button, "Accent color: $($entry[1])")
        $button.Add_Checked({ Set-Setting 'accent' $this.Tag.Color; $this.Tag.Box.Text = $this.Tag.Color })
        $null = $wrap.Children.Add($button)
    }
    $box.Text = $script:Config.accent; $box.Width = 104; $box.MaxLength = 7; $box.Height = 34; $box.VerticalAlignment = 'Top'; $box.Margin = '4,3,0,0'; $box.ToolTip = 'Any color as #rrggbb'
    [Windows.Automation.AutomationProperties]::SetName($box, 'Accent color as #rrggbb')
    $box.Add_TextChanged({ if ($this.Text -match '^#[0-9a-fA-F]{6}$' -and $this.Text -ne $script:Config.accent) {
                Set-Setting 'accent' $this.Text
                foreach ($item in $this.Tag.Children) { if ($item -is [Windows.Controls.RadioButton]) { $item.IsChecked = $item.Tag.Color -eq $script:Config.accent } }
            } })
    $box.Tag = $wrap
    $null = $wrap.Children.Add($box)
    Add-Card 'Accent color' 'For buttons, selections, the search box and the active app in the dock. The drawn icons keep their colors.' (, 'colors') $null $wrap
}

function New-IconLabel([string]$Style, [string]$Title, [string]$Hint) {
    $stack = New-Object Windows.Controls.StackPanel
    $line = New-Object Windows.Controls.StackPanel; $line.Orientation = 'Horizontal'; $line.Margin = '0,2,0,8'
    Add-Icons $line (Get-IconSet $Style) 32 3
    $null = $stack.Children.Add($line)
    $heading = New-Text $Title; $heading.FontWeight = 'Bold'; $null = $stack.Children.Add($heading)
    $null = $stack.Children.Add((New-Text $Hint 'Muted' 12))
    return $stack
}

function Show-Page {
    $script:Loading = $true
    $script:Rows = @()
    $ui.Content.Children.Clear()
    $glass = , 'windhawk'
    switch ("$($ui.Pages.SelectedItem)") {
        'Look' {
            Add-Choice 'mode' 'Mode' '' @(@('Dark', 'Dark'), @('Light', 'Light'))
            Add-Accent
            Add-Toggle 'colors' 'Windows colors' 'Mode, accent and title bars. Off brings back your own colors.'
            Add-Toggle 'wallpaper' 'Wallpaper' 'Off brings back your previous wallpaper.'
            Add-Picture 'wallpaperFile' 'Wallpaper picture' 'The NEXUS picture for the chosen mode.' 'wallpaper'
            Add-Toggle 'lockScreen' 'Lock screen' 'Off brings back your previous lock screen.'
            Add-Picture 'lockScreenFile' 'Lock screen picture' 'The NEXUS picture with the wordmark.' 'lockScreen'
            Add-Toggle 'cursors' 'NEXUS cursors' 'All 17 mouse pointers.'
            Add-Toggle 'fonts' 'Inter font' 'In lists, classic dialogs and title bars.'
            Add-Toggle 'terminal' 'Windows Terminal' 'Adds the color schemes NEXUS Dark and NEXUS Light.'
        }
        'Icons' {
            Add-Choice 'explorerIcons' 'File Explorer icons' 'Folders, drives and file types.' @(
                @('Motifs', (New-IconLabel 'Motifs' 'Windows motifs' 'The motifs from the Explorer sidebar in every size'), 'Windows motifs'),
                @('Folders', (New-IconLabel 'Folders' 'Earlier NEXUS icons' 'Folders with symbols, drive on a tile'), 'Earlier NEXUS icons'),
                @('Windows', (New-IconLabel 'Windows' 'Windows original' 'No change by the reskin'), 'Windows original')) $glass
            Add-Toggle 'appIcons' 'App icons' 'NEXUS icons for more than 70 apps in the dock, Start menu and File Explorer.' $glass
            Add-Toggle 'startIcon' 'NEXUS logo as Start button' '' $glass
            Add-Toggle 'desktopIcons' 'Desktop icons' 'This PC, user folder, Network and Recycle Bin.'
        }
        'Dock' {
            Add-Choice 'taskbar' 'Position of the icons' '' @(@('Center', 'Centered'), @('Left', 'Left'), @('Unchanged', 'My Windows setting'))
            Add-Toggle 'dock' 'Floating dock' 'Turns the taskbar into a glass dock. Off keeps the normal taskbar.' $glass
            Add-Range 'dockHeight' 'Dock height' '' ' px' 2 ('windhawk', 'dock')
            Add-Range 'dockIconSize' 'Icon size' 'At most 16 px less than the height.' ' px' 2 ('windhawk', 'dock')
            Add-Toggle 'dockMagnify' 'Icons grow under the pointer' '' $glass
            Add-Range 'dockScale' 'How much they grow' '' '%' 5 ('windhawk', 'dockMagnify')
            Add-Toggle 'dockTray' 'Same effects next to the clock' 'The icons for network, sound and clock react like the dock icons.' ('windhawk', 'dock')
        }
        'Glass' {
            Add-Range 'glassTint' 'Tint' 'Low values are more see-through, high ones easier to read.' '%' 1 $glass
            Add-Range 'glassBlur' 'Blur' 'For the dock, Start menu and notifications.' '' 2 $glass
            Add-Range 'cornerRadius' 'Rounded corners' 'For the dock, Start menu and notifications.' ' px' 1 $glass
            Add-Toggle 'startMenuGlass' 'Start menu and search' '' $glass
            Add-Toggle 'notificationsGlass' 'Notifications and quick settings' '' $glass
            Add-Toggle 'explorerGlass' 'File Explorer' '' $glass
            Add-Toggle 'settingsGlass' 'Windows Settings' '' $glass
            Add-Toggle 'taskManagerGlass' 'Task Manager' '' $glass
        }
        'Motion' {
            Add-Toggle 'systemAnimations' 'Windows animations' 'Smooth fades and menus that open faster.'
            Add-Toggle 'windowAnimations' 'Window animations' 'When windows open, minimize and come back.' $glass
            Add-Choice 'windowEffect' 'Window effect' '' @(@('swell', 'Swell (NEXUS)'), @('windows10', 'Collapse'), @('genie', 'Genie'), @('ink_splash', 'Ink splash'), @('scorch', 'Scorch'), @('splinter', 'Splinter'), @('mirage', 'Mirage'), @('stipple', 'Stipple')) ('windhawk', 'windowAnimations')
            Add-Range 'windowDuration' 'Window duration' 'Higher is slower and calmer.' ' ms' 20 ('windhawk', 'windowAnimations')
            Add-Choice 'closeEffect' 'Closing a window' 'The effects can delay closing a program a little.' @(@('none', 'As in Windows'), @('perlin', 'Dissolve'), @('thanos', 'Dust'), @('shatter', 'Shatter'), @('glitch', 'Glitch'), @('tv_off', 'Old TV'), @('pixel_melt', 'Melt')) $glass
            Add-Toggle 'startAnimation' 'Start menu animation' '' $glass
            Add-Range 'startDuration' 'Start menu duration' '100% is the normal speed of Windows.' '%' 10 ('windhawk', 'startAnimation')
            Add-Toggle 'folderAnimation' 'Folders glide in' 'When you open a folder in File Explorer.' $glass
            Add-Range 'folderDuration' 'Folder animation duration' '' ' ms' 20 ('windhawk', 'folderAnimation')
            Add-Toggle 'smoothScroll' 'Smooth scrolling' 'In lists of File Explorer.' $glass
            Add-Range 'scrollSpeed' 'Scrolling speed' 'Higher is snappier, lower is smoother.' '' 25 ('windhawk', 'smoothScroll')
        }
        'Setup' {
            Add-Toggle 'windhawk' 'Use Windhawk' 'The open-source program Windhawk makes the dock, glass, app icons and most animations possible. Apply downloads it when needed and asks for administrator rights. Off removes it again, unless you had it before.'
            Add-Button 'Apply everything again' 'Helps after a Windows update, or when new apps in your taskbar have no icon yet.' 'Apply again' { Start-Work 'Apply' '-Force' }
            Add-Button 'Log' 'What the last run did and what did not work.' 'Open log' {
                $log = Join-Path $Root 'backup\installation.log'
                if (Test-Path -LiteralPath $log) { Start-Process notepad.exe "`"$log`"" } else { $ui.Status.Text = 'There is no log yet.' }
            }
            Add-Button 'Remove the reskin' 'Restores the settings from before the first installation and deletes the reskin.' 'Uninstall' {
                $answer = [Windows.MessageBox]::Show($window, 'Remove the reskin and restore your previous settings?', 'NEXUS Settings', 'YesNo', 'Question')
                if ($answer -eq 'Yes') { Start-Work 'Uninstall' '' }
            }
        }
    }
    $ui.Scroll.ScrollToTop()
    $script:Loading = $false
    Update-Rows
}

function Update-State {
    $installed = Test-Path -LiteralPath (Join-Path $Root 'backup\state.json')
    $ui.State.Text = $(if ($installed) { 'The reskin is installed.' } else { 'The reskin is not installed yet. Apply installs it.' })
}

function Read-Output([string]$File) {
    $stream = New-Object IO.FileStream $File, 'Open', 'Read', 'ReadWrite, Delete'
    $reader = New-Object IO.StreamReader $stream, ([Console]::OutputEncoding)
    try { return $reader.ReadToEnd() } finally { $reader.Dispose() }
}

function Start-Work([string]$Action, [string]$Extra) {
    if ($script:Process -and -not $script:Process.HasExited) { return }
    $base = Join-Path $env:TEMP "nexus-settings-$PID"
    $script:OutputFile = "$base.log"; $script:ErrorFile = "$base.err"; $script:WorkAction = $Action
    $arguments = "-NoProfile -ExecutionPolicy Bypass -File `"$Installer`" -Action $Action $Extra"
    if ($Action -eq 'Apply') { Save-Config $script:Config "$base.json"; $arguments += " -Config `"$base.json`"" }
    $ui.WorkTitle.Text = $(if ($Action -eq 'Uninstall') { 'Removing the reskin ...' } else { 'Applying your settings ...' })
    $ui.WorkHint.Text = 'Windows may ask for administrator rights. If you see no question, look for a blinking shield in the taskbar. The taskbar can disappear for a moment.'
    $ui.Log.Text = ''; $ui.Back.IsEnabled = $false; $ui.Work.Visibility = 'Visible'; $ui.Pages.IsEnabled = $false
    $ui.Apply.IsEnabled = $false; $ui.Reset.IsEnabled = $false; $ui.Scroll.IsEnabled = $false
    $null = $ui.Log.Focus()
    $script:Process = Start-Process (Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe') $arguments -WindowStyle Hidden -PassThru -RedirectStandardOutput $script:OutputFile -RedirectStandardError $script:ErrorFile
    # Without reading the handle now, the exit code is not available later.
    $null = $script:Process.Handle
    $timer.Start()
}

$timer = New-Object Windows.Threading.DispatcherTimer
$timer.Interval = [TimeSpan]::FromMilliseconds(400)
$timer.Add_Tick({
        $done = $script:Process.HasExited
        $text = (Read-Output $script:OutputFile).Trim()
        if ($done) { $text = "$text`r`n$(Read-Output $script:ErrorFile)".Trim() }
        if ($ui.Log.Text -ne $text) { $ui.Log.Text = $text; $ui.Log.ScrollToEnd() }
        if (-not $done) { return }
        $timer.Stop()
        $code = $script:Process.ExitCode
        Remove-Item $script:OutputFile, $script:ErrorFile, ($script:OutputFile -replace 'log$', 'json') -Force -ErrorAction SilentlyContinue
        if ($code -eq 0 -and $script:WorkAction -eq 'Uninstall') {
            $ui.WorkTitle.Text = 'The reskin is removed'
            $ui.WorkHint.Text = 'Sign out and back in once. You can close this window.'
            if ($Kit -eq $Root) { $ui.State.Text = 'The reskin is removed.'; return }
            $script:Config = Get-DefaultConfig
        } elseif ($code -eq 0) {
            $ui.WorkTitle.Text = 'Done'
            $ui.WorkHint.Text = 'After the first installation or a change of font or animations, sign out and back in once.'
        } else {
            $ui.WorkTitle.Text = 'Some things did not work'
            $ui.WorkHint.Text = 'The lines below say what went wrong. Parts marked "done" are set.'
        }
        $ui.Back.IsEnabled = $true
        Update-State
    })

$ui.Back.Add_Click({ $ui.Work.Visibility = 'Collapsed'; $ui.Pages.IsEnabled = $true; $ui.Apply.IsEnabled = $true; $ui.Reset.IsEnabled = $true; $ui.Scroll.IsEnabled = $true; Update-Theme; Update-Preview; Show-Page })
$ui.Apply.Add_Click({ Start-Work 'Apply' '' })
$ui.Reset.Add_Click({ $script:Config = Get-DefaultConfig; Update-Theme; Update-Preview; Show-Page })
$window.Add_Closing({
        param($source, $event)
        if ($script:Process -and -not $script:Process.HasExited) {
            $event.Cancel = $true
            $ui.WorkHint.Text = 'Please wait until this is finished. Then you can close the window.'
        }
    })
$window.Add_SourceInitialized({ Update-Theme })

$window.Icon = Get-Image (Join-Path $Kit 'assets\start\nexus-start.png')
$ui.Logo.Source = $window.Icon
Update-Theme
foreach ($page in 'Look', 'Icons', 'Dock', 'Glass', 'Motion', 'Setup') { $null = $ui.Pages.Items.Add($page) }
$ui.Pages.Add_SelectionChanged({ Show-Page })
Update-Preview
Update-State
$ui.Pages.SelectedIndex = 0

if (-not $Render) {
    # On small screens or with high scaling, the window must not be larger than the screen.
    $area = [Windows.SystemParameters]::WorkArea
    $window.MinHeight = [Math]::Min(600, $area.Height); $window.Height = [Math]::Min(760, $area.Height)
    $window.MinWidth = [Math]::Min(820, $area.Width); $window.Width = [Math]::Min(980, $area.Width)
}
if ($Render) {
    $null = New-Item -ItemType Directory -Path $Render -Force
    $window.Show()
    foreach ($page in $ui.Pages.Items) {
        $ui.Pages.SelectedItem = $page
        $window.UpdateLayout()
        $window.Dispatcher.Invoke([Action] {}, 'ApplicationIdle')
        $bitmap = New-Object Windows.Media.Imaging.RenderTargetBitmap ([int]($ui.Main.ActualWidth * 1.5)), ([int]($ui.Main.ActualHeight * 1.5)), 144, 144, ([Windows.Media.PixelFormats]::Pbgra32)
        $visual = New-Object Windows.Media.DrawingVisual
        $context = $visual.RenderOpen()
        $area = New-Object Windows.Rect 0, 0, $ui.Main.ActualWidth, $ui.Main.ActualHeight
        $context.DrawRectangle($window.Resources['Back'], $null, $area)
        $context.DrawRectangle((New-Object Windows.Media.VisualBrush $ui.Main), $null, $area)
        $context.Close()
        $bitmap.Render($visual)
        $encoder = New-Object Windows.Media.Imaging.PngBitmapEncoder
        $encoder.Frames.Add([Windows.Media.Imaging.BitmapFrame]::Create($bitmap))
        $stream = [IO.File]::Create((Join-Path $Render "$page.png"))
        try { $encoder.Save($stream) } finally { $stream.Close() }
    }
    $window.Close()
} else {
    $null = $window.ShowDialog()
}
