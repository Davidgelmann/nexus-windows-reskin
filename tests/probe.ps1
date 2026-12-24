Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes
Add-Type -Namespace K -Name B -MemberDefinition '[DllImport("user32.dll")] public static extern void keybd_event(byte k, byte s, uint f, IntPtr e); [DllImport("user32.dll",CharSet=CharSet.Unicode)] public static extern uint PrivateExtractIconsW(string f,int i,int x,int y,IntPtr[] h,uint[] id,uint n,uint fl);'
foreach($i in 0,-1,-3,-32512,5){ $h=New-Object IntPtr[] 1;$id=New-Object 'uint32[]' 1; "ICO idx $i => " + [K.B]::PrivateExtractIconsW("$PWD\assets\icons\folder.ico",$i,32,32,$h,$id,1,0) + " " + $h[0] }
$root=[Windows.Automation.AutomationElement]::RootElement
function Dump($w){ foreach($e in $w.FindAll('Descendants',[Windows.Automation.Condition]::TrueCondition)){ "UIA [$($e.Current.ClassName)] id=[$($e.Current.AutomationId)] name=[$($e.Current.Name)]" } }
foreach($c in $root.FindAll('Children',[Windows.Automation.Condition]::TrueCondition)){ "TOP $($c.Current.ClassName) $($c.Current.Name)"; if($c.Current.ClassName -eq 'Shell_TrayWnd'){Dump $c} }
[K.B]::keybd_event(0x5B,0,0,[IntPtr]::Zero);[K.B]::keybd_event(0x5B,0,2,[IntPtr]::Zero); Start-Sleep 6
"--START"; foreach($c in $root.FindAll('Children',[Windows.Automation.Condition]::TrueCondition)){ "TOP $($c.Current.ClassName) $($c.Current.Name)"; if($c.Current.ClassName -like 'Windows.UI.Core*'){Dump $c} }
"--APPS"; Get-StartApps | % { "APP $($_.Name) | $($_.AppID)" }
exit 0
