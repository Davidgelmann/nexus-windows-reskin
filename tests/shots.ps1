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
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\nexus-reskin.ps1 -Mode Dark -Skip $(if($mode -eq 'Light'){'Glass'}else{'Fonts'}) | select -Last 12
Start-Sleep 3; $sh=New-Object -ComObject Shell.Application; $sh.MinimizeAll(); Start-Sleep 2
[K.B]::keybd_event(0x5B,0,0,[IntPtr]::Zero); [K.B]::keybd_event(0x45,0,0,[IntPtr]::Zero); [K.B]::keybd_event(0x45,0,2,[IntPtr]::Zero); [K.B]::keybd_event(0x5B,0,2,[IntPtr]::Zero)
Start-Sleep 9; Shot "$mode-home"
$w=@($sh.Windows())[0]
$w.Navigate2($env:USERPROFILE); Start-Sleep 5; Shot "$mode-user"
$w.Document.CurrentViewMode=1; $w.Document.IconSize=96; Start-Sleep 14; Shot "$mode-usergross"
$w.Navigate2($d); Start-Sleep 5; $w.Document.CurrentViewMode=4; Start-Sleep 3; Shot "$mode-dateien"
$w.Document.CurrentViewMode=1; $w.Document.IconSize=48; Start-Sleep 14; Shot "$mode-dateien48"
$w.Navigate2('shell:MyComputerFolder'); Start-Sleep 5; Shot "$mode-pc"
exit 0
