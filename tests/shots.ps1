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
  if($n -eq 'an'){ $w.FindAll('Descendants',[Windows.Automation.Condition]::TrueCondition) | select -First 40 | %{ "UIA [$($_.Current.ClassName)] id=[$($_.Current.AutomationId)] name=[$($_.Current.Name)]" } } }
 Win 0; Start-Sleep 2 }
Set-DisplayResolution -Width 1600 -Height 900 -Force -ErrorAction SilentlyContinue
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\nexus-reskin.ps1 -Mode $mode
Start-Sleep 5; HideBox; (New-Object -ComObject Shell.Application).MinimizeAll(); Start-Sleep 2
explorer.exe $env:USERPROFILE; notepad; win32calc; mspaint; Start-Process ms-settings:; Start-Sleep 12; Shot 'an-fenster'
Get-Process win32calc,mspaint -EA 0 | Stop-Process; Start-Sleep 1; Start-Process regedit; Start-Process cmd; Start-Process charmap; Start-Sleep 5; Shot 'an-fenster2'
$cpu=(Get-Process explorer | measure CPU -Sum).Sum; $sw=[Diagnostics.Stopwatch]::StartNew()
while($sw.ElapsedMilliseconds -lt 4000){ $x=600+[int](400*(0.5+0.5*[Math]::Sin($sw.ElapsedMilliseconds/400))); $null=[K.B]::SetCursorPos($x,868); [K.B]::mouse_event(1,1,0,0,[IntPtr]::Zero); Start-Sleep -Milliseconds 8 }
"CPU Dock: $((Get-Process explorer | measure CPU -Sum).Sum-$cpu) s in 4 s"
foreach($x in 760,820,880){ $null=[K.B]::SetCursorPos($x,868); 1..5|%{[K.B]::mouse_event(1,1,0,0,[IntPtr]::Zero);Start-Sleep -Milliseconds 60}; Start-Sleep -Milliseconds 400; Shot "an-dock$x" }
$null=[K.B]::SetCursorPos(300,300); (New-Object -ComObject Shell.Application).MinimizeAll(); Start-Sleep 2
StartShots 'an'
explorer.exe shell:MyComputerFolder; Start-Sleep 5; Shot 'an-pc'
$e=Get-Process explorer; "Mods: " + (($e.Modules | ? { $_.FileName -like '*Windhawk*Mods*' } | % ModuleName | sort -Unique) -join ', ')
"Symbole: " + ((Get-ChildItem 'C:\ProgramData\Windhawk\Engine\Symbols' -EA 0 | % Name) -join ', ')
Get-WinEvent -FilterHashtable @{LogName='Application';Id=1000;StartTime=(Get-Date).AddMinutes(-8)} -EA 0 | % { "CRASH " + ($_.Message -split "`n")[0..2] }
(New-Object -ComObject Shell.Application).MinimizeAll()
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\nexus-reskin.ps1 -Action Uninstall
Start-Sleep 6; explorer.exe $env:USERPROFILE; Start-Sleep 4; Shot 'aus-fenster'; (New-Object -ComObject Shell.Application).MinimizeAll(); StartShots 'aus'
exit 0
