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
$first=1; Look 'a'
[S.H]::SHChangeNotify(0x08000000,0x1000,[IntPtr]::Zero,[IntPtr]::Zero); Start-Sleep 3; Look 'b'
& ie4uinit.exe -show; Start-Sleep 3; Look 'c'
$k='HKCU:\Control Panel\Desktop\WindowMetrics'; $r=[IntPtr]::Zero
foreach($v in '48','32'){ Set-ItemProperty $k 'Shell Icon Size' $v; $null=[S.H]::SendMessageTimeout([IntPtr]0xffff,0x1a,[IntPtr]0x2a,'WindowMetrics',2,3000,[ref]$r); Start-Sleep 2 }; Look 'd'
$null=[S.H]::FileIconInit($true); Start-Sleep 2; Look 'e'
exit 0
