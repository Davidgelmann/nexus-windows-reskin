param($mode)
$ErrorActionPreference='Continue'
Add-Type -AssemblyName System.Drawing, System.Windows.Forms
Add-Type -Namespace K -Name B -MemberDefinition '[DllImport("user32.dll")] public static extern void keybd_event(byte k, byte s, uint f, IntPtr e);'

 $null=New-Item -ItemType Directory C:\t -Force
 foreach($e in 'ui32','wootility','surfshark','cc'){ Copy-Item C:\Windows\System32\charmap.exe C:\t\$e.exe; if(Test-Path C:\Windows\System32\en-US\charmap.exe.mui){ $null=mkdir C:\t\en-US -Force; Copy-Item C:\Windows\System32\en-US\charmap.exe.mui C:\t\en-US\$e.exe.mui } }
 $l=(New-Object -ComObject WScript.Shell).CreateShortcut("$env:APPDATA\Microsoft\Windows\Start Menu\Programs\Claude.lnk"); $l.TargetPath='C:\t\cc.exe'; $l.Save()
 foreach($e in 'ui32','wootility','surfshark'){ Start-Process C:\t\$e.exe }; Start-Sleep 8
 "APPS $((Get-StartApps | ? Name -match 'Claude|Paint' | % { $_.Name+'='+$_.AppID }) -join ';')"
 function Shot($n) { $a=[Windows.Forms.SystemInformation]::VirtualScreen; $p=New-Object Drawing.Bitmap $a.Width,$a.Height
  [Drawing.Graphics]::FromImage($p).CopyFromScreen($a.Location,[Drawing.Point]::Empty,$a.Size); $m=New-Object IO.MemoryStream; $p.Save($m,[Drawing.Imaging.ImageFormat]::Png)
  Write-Host "IMG $n $([Convert]::ToBase64String($m.ToArray()))" }
 Set-DisplayResolution -Width 1600 -Height 900 -Force -ErrorAction SilentlyContinue

 powershell -NoProfile -ExecutionPolicy Bypass -File scripts\nexus-reskin.ps1 -Mode $mode | select -Last 30
 Select-String -Path "$env:LOCALAPPDATA\NexusReskin\windhawk\1-taskleiste.yaml" -Pattern 'Appid: .*(ui32|woot|surfshark|cc\.exe)' | % { "RULE $($_.Line.Substring(0,130))" }
 Start-Sleep 3; Shot "$mode-dock"
 Start-Process C:\t\cc.exe; Start-Sleep 2; $sh=New-Object -ComObject Shell.Application
 [K.B]::keybd_event(0x5B,0,0,[IntPtr]::Zero); [K.B]::keybd_event(0x45,0,0,[IntPtr]::Zero); [K.B]::keybd_event(0x45,0,2,[IntPtr]::Zero); [K.B]::keybd_event(0x5B,0,2,[IntPtr]::Zero)
 Start-Sleep 9; "EXPLORER $((Get-Process explorer).Id -join ' ')"; $sh.Windows() | % { $_.Navigate2($env:USERPROFILE) }; Start-Sleep 5; Shot "$mode-explorer"
 $sh.Windows() | % { $_.Navigate2('C:\Windows') }; Start-Sleep 5; Shot "$mode-explorer2"
 Get-ChildItem "$env:ProgramData\Windhawk\Engine\ModsWritable\mod-status" | % { "STATUS $($_.Name -replace '^[\d_]+','') $(Get-Content $_.FullName -Encoding Unicode)" }
 [K.B]::keybd_event(0x5B,0,0,[IntPtr]::Zero); [K.B]::keybd_event(0x5B,0,2,[IntPtr]::Zero); Start-Sleep 4; Shot "$mode-start"
exit 0
