param($mode)
$ErrorActionPreference='Continue'
Add-Type -AssemblyName System.Drawing, System.Windows.Forms
Add-Type -Namespace K -Name B -MemberDefinition '[DllImport("user32.dll")] public static extern void keybd_event(byte k, byte s, uint f, IntPtr e);'
if($mode -eq 'Light'){

 function Shot($n) { $a=[Windows.Forms.SystemInformation]::VirtualScreen; $p=New-Object Drawing.Bitmap $a.Width,$a.Height
  [Drawing.Graphics]::FromImage($p).CopyFromScreen($a.Location,[Drawing.Point]::Empty,$a.Size); $m=New-Object IO.MemoryStream; $p.Save($m,[Drawing.Imaging.ImageFormat]::Png)
  Write-Host "IMG $n $([Convert]::ToBase64String($m.ToArray()))" }
 Set-DisplayResolution -Width 1600 -Height 900 -Force -ErrorAction SilentlyContinue
 foreach($mm in 'Dark','Light'){
  powershell -NoProfile -ExecutionPolicy Bypass -File scripts\nexus-reskin.ps1 -Mode $mm | select -Last 30
  Start-Sleep 3
  explorer.exe $env:USERPROFILE; Start-Sleep 9; Shot "$mm-explorer"
  Start-Process ms-settings:display; Start-Sleep 9; Shot "$mm-settings"
  Start-Process taskmgr; Start-Sleep 9; Shot "$mm-taskmgr"
  Get-Process SystemSettings,Taskmgr -EA 0 | Stop-Process -Force
  $sh=New-Object -ComObject Shell.Application; $sh.MinimizeAll(); Start-Sleep 5
  $n=Start-Process mspaint -PassThru; 1..7|%{Shot "$mm-open$_"}; Start-Sleep 2
  Get-ChildItem "$env:ProgramData\Windhawk\Engine\ModsWritable\mod-status" | % { "STATUS $($_.Name) $(Get-Content $_.FullName -Encoding Unicode)" }
  $sh.Windows() | % { $_.Quit() }; Stop-Process $n -Force
 }
 exit 0 }
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\nexus-reskin.ps1 -Mode Dark -Skip 'Colors,Wallpaper,LockScreen,Cursors,Icons,Fonts,Terminal' | select -Last 12
$wh='C:\Program Files\Windhawk'; $eng=(Get-ChildItem "$wh\Engine" -Directory)[0].FullName
$src=(Resolve-Path windhawk\eigene\nexus-start-animation.wh.cpp).Path; $out="$env:ProgramData\Windhawk\Engine\Mods\64\nexus-start-animation_1.0_111111.dll"
& "$wh\Compiler\bin\clang++.exe" -std=c++23 -O2 -shared -DUNICODE -D_UNICODE -DWINVER=0x0A00 -D_WIN32_WINNT=0x0A00 -D_WIN32_IE=0x0A00 -DNTDDI_VERSION=0x0A000008 -D__USE_MINGW_ANSI_STDIO=0 -DWH_MOD '-DWH_MOD_ID=L\"nexus-start-animation\"' '-DWH_MOD_VERSION=L\"1.0\"' "$eng\64\windhawk.lib" -x c++ $src -include windhawk_api.h -target x86_64-w64-mingw32 '-Wl,--export-all-symbols' -o $out -lole32 -loleaut32 -lruntimeobject 2>&1 | select -First 40 | % { "$_" }
if(-not (Test-Path $out)){ 'NO DLL'; exit 0 }
"DLL $((Get-Item $out).Length)"
function Grab($g,$p){ $g.CopyFromScreen(400,0,0,0,$p.Size) }
$a=[Windows.Forms.SystemInformation]::VirtualScreen; "screen $a"
$p=New-Object Drawing.Bitmap 160,$a.Height; $g=[Drawing.Graphics]::FromImage($p)
function Win { [K.B]::keybd_event(0x5B,0,0,[IntPtr]::Zero); [K.B]::keybd_event(0x5B,0,2,[IntPtr]::Zero) }
function Sum { $d=$p.LockBits((New-Object Drawing.Rectangle 0,0,$p.Width,$p.Height),'ReadOnly','Format32bppRgb'); $b=New-Object byte[] ($d.Stride*$d.Height); [Runtime.InteropServices.Marshal]::Copy($d.Scan0,$b,0,$b.Length); $p.UnlockBits($d); [BitConverter]::ToString([Security.Cryptography.MD5]::Create().ComputeHash($b)) }
function Measure-Start($n){ $r=@()
 1..4 | % { $w=[Diagnostics.Stopwatch]::StartNew(); $times=@(); $last=''; Win; while($w.ElapsedMilliseconds -lt 1800){ Grab $g $p; $s=Sum; if($s -ne $last){ $times+=$w.ElapsedMilliseconds; $last=$s } }; $r+="$($times.Count):$($times[1])-$($times[-1])"; Start-Sleep 1; Win; Start-Sleep 2 }
 "TIMES $n  $($r -join '  ')" }
Measure-Start 'ohne'
$k='HKLM:\SOFTWARE\Windhawk\Engine\Mods\nexus-start-animation'; $null=New-Item "$k\Settings" -Force
New-ItemProperty "$k\Settings" percent -Value 400 -PropertyType DWord -Force|Out-Null
foreach($x in @{Include='StartMenuExperienceHost.exe';Exclude='';Architecture='x86-64';Version='1.0';LibraryFileName='nexus-start-animation_1.0_111111.dll'}.GetEnumerator()){ New-ItemProperty $k $x.Key -Value $x.Value -PropertyType String -Force|Out-Null }
New-ItemProperty $k Disabled -Value 0 -PropertyType DWord -Force|Out-Null
Start-Sleep 8; "LOADED $((Get-Process StartMenuExperienceHost).Modules.ModuleName -like 'nexus-start*')"
Measure-Start '400'
Get-ChildItem "$env:ProgramData\Windhawk\Engine\ModsWritable\mod-status" | % { $_.Name }
Copy-Item $out .\x.dll; "B64 $([Convert]::ToBase64String([IO.File]::ReadAllBytes($out)))"
exit 0
