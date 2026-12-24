param($mode)
$ErrorActionPreference='Continue'
Add-Type -AssemblyName System.Drawing, System.Windows.Forms
Add-Type -Namespace K -Name B -MemberDefinition '[DllImport("user32.dll")] public static extern void keybd_event(byte k, byte s, uint f, IntPtr e);'
if($mode -eq 'Light'){
 foreach($m in 'windows-animations','translucent-windows','windows-11-file-explorer-styler','windows-11-settings-styler','translucent-taskmgr'){
  $v=(Select-String -Path (Invoke-WebRequest "https://raw.githubusercontent.com/ramensoftware/windhawk-mods/main/mods/$m.wh.cpp" -OutFile "$env:TEMP\$m.cpp" -UseBasicParsing; "$env:TEMP\$m.cpp") -Pattern '@version\s+(\S+)' | select -First 1).Matches[0].Groups[1].Value
  Invoke-WebRequest "https://mods.windhawk.net/mods/$m/${v}_64.dll" -OutFile "$env:TEMP\$m.dll" -UseBasicParsing
  Invoke-WebRequest "https://mods.windhawk.net/mods/$m/$v.wh.cpp" -OutFile "$env:TEMP\$m.site.cpp" -UseBasicParsing
  "MOD $m $v dll=$((Get-FileHash "$env:TEMP\$m.dll").Hash) src=$((Get-FileHash "$env:TEMP\$m.site.cpp").Hash) git=$((Get-FileHash "$env:TEMP\$m.cpp").Hash)" }
 exit 0 }
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\nexus-reskin.ps1 -Mode Dark -Skip 'Colors,Wallpaper,LockScreen,Cursors,Icons,Fonts,Terminal' | select -Last 12
$wh='C:\Program Files\Windhawk'; $eng=(Get-ChildItem "$wh\Engine" -Directory)[0].FullName
$src=(Resolve-Path windhawk\eigene\nexus-start-animation.wh.cpp).Path; $out="$env:ProgramData\Windhawk\Engine\Mods\64\nexus-start-animation_1.0_111111.dll"
& "$wh\Compiler\bin\clang++.exe" -std=c++23 -O2 -shared -DUNICODE -D_UNICODE -DWINVER=0x0A00 -D_WIN32_WINNT=0x0A00 -D_WIN32_IE=0x0A00 -DNTDDI_VERSION=0x0A000008 -D__USE_MINGW_ANSI_STDIO=0 -DWH_MOD '-DWH_MOD_ID=L\"nexus-start-animation\"' '-DWH_MOD_VERSION=L\"1.0\"' "$eng\64\windhawk.lib" -x c++ $src -include windhawk_api.h -target x86_64-w64-mingw32 '-Wl,--export-all-symbols' -o $out -lole32 -lruntimeobject 2>&1 | select -First 40 | % { "$_" }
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
