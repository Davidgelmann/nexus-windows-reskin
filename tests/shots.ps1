param($mode)
$ErrorActionPreference='Continue'
Add-Type -AssemblyName System.Drawing, System.Windows.Forms
Add-Type -Namespace K -Name B -MemberDefinition '[DllImport("user32.dll")] public static extern void keybd_event(byte k, byte s, uint f, IntPtr e);'
function Shot($n) { $a=[Windows.Forms.SystemInformation]::VirtualScreen; $p=New-Object Drawing.Bitmap $a.Width,$a.Height
 [Drawing.Graphics]::FromImage($p).CopyFromScreen($a.Location,[Drawing.Point]::Empty,$a.Size); $m=New-Object IO.MemoryStream; $p.Save($m,[Drawing.Imaging.ImageFormat]::Png)
 Write-Host "IMG $n $([Convert]::ToBase64String($m.ToArray()))" }
Set-DisplayResolution -Width 1600 -Height 900 -Force -ErrorAction SilentlyContinue
$d="$env:USERPROFILE\Probe"; $null=mkdir $d,"$d\Ordner","$d\Projekt"
foreach($n in 'Notiz.txt','Einstellung.ini','Modul.dll','Start.bat','Lied.mp3','Film.mp4','Bild.jpg','Foto.png','Unbekannt.xyz','Seite.html'){ 'x' | Set-Content "$d\$n" }; Compress-Archive "$d\Notiz.txt" "$d\Archiv.zip"
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\nexus-reskin.ps1 -Mode $mode | select -Last 12
Start-Sleep 3; $sh=New-Object -ComObject Shell.Application; $sh.MinimizeAll(); Start-Sleep 2
[K.B]::keybd_event(0x5B,0,0,[IntPtr]::Zero); [K.B]::keybd_event(0x45,0,0,[IntPtr]::Zero); [K.B]::keybd_event(0x45,0,2,[IntPtr]::Zero); [K.B]::keybd_event(0x5B,0,2,[IntPtr]::Zero)
Start-Sleep 9; Shot "$mode-home"
$w=@($sh.Windows())[0]

Add-Type -Namespace S -Name H -MemberDefinition '[DllImport("shell32.dll")] public static extern void SHChangeNotify(int id, uint f, IntPtr a, IntPtr b); [DllImport("shell32.dll",EntryPoint="#660")] public static extern bool FileIconInit(bool b); [DllImport("user32.dll",CharSet=CharSet.Unicode)] public static extern IntPtr SendMessageTimeout(IntPtr h,uint m,IntPtr w,string l,uint f,uint t,out IntPtr r);'
$c="$env:LOCALAPPDATA\Microsoft\Windows\Explorer"
function DBs($n){ "DB $n " + ((Get-ChildItem $c -Filter iconcache_*.db | ? Length -gt 100 | % { "$($_.Name -replace 'iconcache_','')=$($_.Length)/$($_.CreationTime.ToString('mm:ss'))/$($_.LastWriteTime.ToString('mm:ss'))" }) -join ' ') }
function Look($n){ $w.Navigate2($d); Start-Sleep 3; $w.Document.CurrentViewMode=1; $w.Document.IconSize=48; $w.Refresh(); Start-Sleep 14; Shot "$mode-$n"; DBs $n }
"EXPLORERSTART $((Get-Process explorer).StartTime.ToString('mm:ss')) NOW $(Get-Date -f mm:ss)"

Add-Type -Namespace S -Name G -MemberDefinition '[DllImport("shell32.dll",CharSet=CharSet.Unicode)] public static extern int Shell_GetCachedImageIndexW(string f,int i,uint u); [DllImport("shell32.dll",CharSet=CharSet.Unicode)] public static extern void SHUpdateImageW(string f,int i,uint u,int n);'
function OpenW { [K.B]::keybd_event(0x5B,0,0,[IntPtr]::Zero); [K.B]::keybd_event(0x45,0,0,[IntPtr]::Zero); [K.B]::keybd_event(0x45,0,2,[IntPtr]::Zero); [K.B]::keybd_event(0x5B,0,2,[IntPtr]::Zero); Start-Sleep 9; $script:w=@((New-Object -ComObject Shell.Application).Windows())[0] }
function Fresh { Stop-Process -Name explorer -Force; 1..10 | % { Remove-Item "$c\iconcache_*.db" -Force -EA 0; Start-Sleep -Milliseconds 150 }; Start-Sleep 22; OpenW }
[S.H]::SHChangeNotify(0x8000,3,[IntPtr]::Zero,[IntPtr](-1)); Start-Sleep 3; Look 'f'
$ir="$env:windir\System32\imageres.dll"; $s32="$env:windir\System32\shell32.dll"
foreach($x in @($ir,-3),@($ir,-2),@($s32,3),@($s32,0),@($s32,-4)){ $n=[S.G]::Shell_GetCachedImageIndexW($x[0],$x[1],0); "LOG idx $($x -join ' ') = $n"; [S.H]::SHChangeNotify(0x8000,3,[IntPtr]::Zero,[IntPtr]$n) }; 0..4 | % { [S.H]::SHChangeNotify(0x8000,3,[IntPtr]::Zero,[IntPtr]$_) }; Start-Sleep 3; Look 'g'
$root="$env:LOCALAPPDATA\NexusReskin\assets\icons"
$k='HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Shell Icons'; $null=New-Item $k -Force; Set-ItemProperty $k '3' "$root\folder.ico,0"; Set-ItemProperty $k '0' "$root\zip.ico,0"
Fresh; Look 'h'; Remove-Item $k
$k='HKLM:\Software\Microsoft\Windows\CurrentVersion\Explorer\Shell Icons'; $null=New-Item $k -Force; Set-ItemProperty $k '3' "$root\folder.ico,0"; Set-ItemProperty $k '0' "$root\zip.ico,0"
Fresh; Look 'i'
exit 0
