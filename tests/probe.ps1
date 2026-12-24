Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes, System.Drawing
Add-Type -Namespace K -Name B -MemberDefinition '[DllImport("user32.dll")] public static extern void keybd_event(byte k, byte s, uint f, IntPtr e); [DllImport("user32.dll",CharSet=CharSet.Unicode)] public static extern IntPtr FindWindow(string c,string t); [DllImport("user32.dll",CharSet=CharSet.Unicode)] public static extern uint PrivateExtractIconsW(string f,int i,int x,int y,IntPtr[] h,uint[] id,uint n,uint fl);'
[Net.ServicePointManager]::SecurityProtocol='Tls12'; $ProgressPreference='SilentlyContinue'
foreach($m in 'icon-resource-redirect/1.3','taskbar-dock-animation/1.9.3','smooth-scroll-win32/1.0.6','file-explorer-content-animation/1.0.4'){ foreach($x in '_64.dll','.wh.cpp'){ try{ iwr "https://mods.windhawk.net/mods/$m$x" -OutFile t.bin -UseBasicParsing; "HASH $m$x $((Get-FileHash t.bin).Hash) $((gi t.bin).Length)" }catch{"HASH $m$x $_"} } }
$ids=3,4,5,6,10,30,32,33,36,54,55,108,109,112,113,123,183,184,186,189,1002,1003,1005,1023,1024,1040,1043
$b=New-Object Drawing.Bitmap ($ids.Count*50),70;$g=[Drawing.Graphics]::FromImage($b);$g.Clear('Gray');$x=0
foreach($i in $ids){$h=New-Object IntPtr[] 1;$id=New-Object 'uint32[]' 1;$n=[K.B]::PrivateExtractIconsW("$env:SystemRoot\System32\imageres.dll",-$i,48,48,$h,$id,1,0); if($n -and $h[0] -ne [IntPtr]::Zero){$g.DrawIcon([Drawing.Icon]::FromHandle($h[0]),$x,0)};$g.DrawString("$i",[Drawing.SystemFonts]::DefaultFont,[Drawing.Brushes]::White,$x,52);$x+=50}
$ms=New-Object IO.MemoryStream;$b.Save($ms,[Drawing.Imaging.ImageFormat]::Png);"IMG imageres $([Convert]::ToBase64String($ms.ToArray()))"
[K.B]::keybd_event(0x5B,0,0,[IntPtr]::Zero);[K.B]::keybd_event(0x5B,0,2,[IntPtr]::Zero); Start-Sleep 6
$h=[K.B]::FindWindow('Windows.UI.Core.CoreWindow','Start'); "START $h"
$w=[Windows.Automation.AutomationElement]::FromHandle($h)
foreach($e in $w.FindAll('Descendants',[Windows.Automation.Condition]::TrueCondition)){ "UIA [$($e.Current.ClassName)] id=[$($e.Current.AutomationId)] name=[$($e.Current.Name)]" }
exit 0
