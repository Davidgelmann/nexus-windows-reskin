param($mode)
Add-Type -AssemblyName System.Drawing, System.Windows.Forms, UIAutomationClient, UIAutomationTypes
Add-Type -Namespace K -Name B -MemberDefinition '[DllImport("user32.dll")] public static extern void keybd_event(byte k, byte s, uint f, IntPtr e); [DllImport("user32.dll",CharSet=CharSet.Unicode)] public static extern IntPtr FindWindow(string c,string t); [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h,int c); [DllImport("user32.dll")] public static extern bool SetCursorPos(int x,int y); [DllImport("user32.dll")] public static extern void mouse_event(uint f,int x,int y,int d,IntPtr e);'
function Win($k){ [K.B]::keybd_event(0x5B,0,0,[IntPtr]::Zero); if($k){[K.B]::keybd_event($k,0,0,[IntPtr]::Zero);[K.B]::keybd_event($k,0,2,[IntPtr]::Zero)}; [K.B]::keybd_event(0x5B,0,2,[IntPtr]::Zero) }
function Shot($n) { $a=[Windows.Forms.SystemInformation]::VirtualScreen; $p=New-Object Drawing.Bitmap $a.Width,$a.Height
 [Drawing.Graphics]::FromImage($p).CopyFromScreen($a.Location,[Drawing.Point]::Empty,$a.Size); $m=New-Object IO.MemoryStream; $p.Save($m,[Drawing.Imaging.ImageFormat]::Png)
 Write-Host "IMG $mode-$n $([Convert]::ToBase64String($m.ToArray()))" }
function HideBox { $null=[K.B]::ShowWindow([K.B]::FindWindow('#32770','System Properties'),0) }
function StartShots($n) {
 Win 0; Start-Sleep 5; Shot "$n-start"
 $w=[Windows.Automation.AutomationElement]::FromHandle([K.B]::FindWindow('Windows.UI.Core.CoreWindow','Start'))
 $c=New-Object Windows.Automation.PropertyCondition([Windows.Automation.AutomationElement]::AutomationIdProperty,'ShowAllAppsButton')
 $b=$w.FindFirst('Descendants',$c); if($b){ $b.GetCurrentPattern([Windows.Automation.InvokePattern]::Pattern).Invoke(); Start-Sleep 3; Shot "$n-alle"
  if($n -eq 'an'){ $w.FindAll('Descendants',[Windows.Automation.Condition]::TrueCondition) | Out-Null } }
 Win 0; Start-Sleep 2 }
Set-DisplayResolution -Width 1600 -Height 900 -Force -ErrorAction SilentlyContinue
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\nexus-reskin.ps1 -Mode $mode
Start-Sleep 3; HideBox; $null=[K.B]::SetCursorPos(1500,200)
foreach($n in 'azure*','R 4*'){ Remove-Item "$env:PUBLIC\Desktop\$n.lnk" -EA 0 }
explorer.exe $env:USERPROFILE; notepad; win32calc; mspaint; Start-Process ms-settings:; Start-Sleep 12
(New-Object -ComObject Shell.Application).MinimizeAll(); Start-Sleep 7; Win 0; Start-Sleep 5; Shot 'final'; Win 0
exit 0
