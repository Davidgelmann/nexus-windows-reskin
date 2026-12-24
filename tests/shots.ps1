param($mode)
Add-Type -AssemblyName System.Drawing, System.Windows.Forms
Add-Type -Namespace K -Name B -MemberDefinition '[DllImport("user32.dll")] public static extern void keybd_event(byte k, byte s, uint f, IntPtr e); [DllImport("user32.dll",CharSet=CharSet.Unicode)] public static extern IntPtr FindWindow(string c,string t); [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h,int c);'
function Win($k){ [K.B]::keybd_event(0x5B,0,0,[IntPtr]::Zero); if($k){[K.B]::keybd_event($k,0,0,[IntPtr]::Zero);[K.B]::keybd_event($k,0,2,[IntPtr]::Zero)}; [K.B]::keybd_event(0x5B,0,2,[IntPtr]::Zero) }
function Shot($n) { $a=[Windows.Forms.SystemInformation]::VirtualScreen; $p=New-Object Drawing.Bitmap $a.Width,$a.Height
 [Drawing.Graphics]::FromImage($p).CopyFromScreen($a.Location,[Drawing.Point]::Empty,$a.Size); $m=New-Object IO.MemoryStream; $p.Save($m,[Drawing.Imaging.ImageFormat]::Png)
 Write-Host "IMG $mode-$n $([Convert]::ToBase64String($m.ToArray()))" }
Set-DisplayResolution -Width 1600 -Height 900 -Force -ErrorAction SilentlyContinue
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\nexus-reskin.ps1 -Mode $mode
Stop-Process -Name explorer -Force; Start-Sleep 3
if (-not (Get-Process explorer -ErrorAction SilentlyContinue)) { Start-Process explorer }
Start-Sleep 10
$null=[K.B]::ShowWindow([K.B]::FindWindow('#32770','System Properties'),0); (New-Object -ComObject Shell.Application).MinimizeAll(); Start-Sleep 3; Shot 'desktop'
Win 0; Start-Sleep 6; Shot 'start'; Win 0; Start-Sleep 2
Win 0x4E; Start-Sleep 5; Shot 'mitteilungen'; Win 0x4E; Start-Sleep 2
Win 0x41; Start-Sleep 5; Shot 'schnell'; Win 0x41
exit 0
