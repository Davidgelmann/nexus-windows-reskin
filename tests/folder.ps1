param([string]$V)
$ico="$env:LOCALAPPDATA\NexusReskin\assets\icons\folder.ico"
$k=@{A='Software\Classes\Folder\DefaultIcon';B='Software\Microsoft\Windows\CurrentVersion\Explorer\Shell Icons'}
if($V -eq 'A'){[Microsoft.Win32.Registry]::SetValue("HKEY_CURRENT_USER\$($k.A)",'',"$ico,0")}
if($V -eq 'B'){foreach($n in '3','4'){[Microsoft.Win32.Registry]::SetValue("HKEY_CURRENT_USER\$($k.B)",$n,"$ico,0")}}
