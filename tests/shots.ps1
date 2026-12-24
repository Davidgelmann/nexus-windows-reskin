param($mode)
$ErrorActionPreference='Continue'
if($mode -ne 'Dark'){ exit 0 }
Add-Type -AssemblyName System.Drawing
Add-Type -Namespace K -Name R -MemberDefinition @'
[DllImport("kernel32.dll",CharSet=CharSet.Unicode)] public static extern IntPtr LoadLibraryEx(string f, IntPtr h, uint fl);
[DllImport("user32.dll",CharSet=CharSet.Unicode)] public static extern IntPtr LoadImage(IntPtr h, IntPtr n, uint t, int x, int y, uint f);
'@
$h=[K.R]::LoadLibraryEx("$env:windir\System32\imageres.dll",[IntPtr]::Zero,0x22)
$list=@(); 1..1100+(5100..5420) | % { $i=[K.R]::LoadImage($h,[IntPtr]$_,1,48,48,0); if($i -ne [IntPtr]::Zero){ $list+=,@($_,$i) } }
"COUNT $($list.Count)"
$cols=24; $rows=[math]::Ceiling($list.Count/$cols); $b=New-Object Drawing.Bitmap ($cols*66),($rows*66); $g=[Drawing.Graphics]::FromImage($b); $g.Clear([Drawing.Color]::White); $f=New-Object Drawing.Font 'Segoe UI',8
for($k=0;$k -lt $list.Count;$k++){ $x=($k%$cols)*66; $y=[math]::Floor($k/$cols)*66; $g.DrawIcon([Drawing.Icon]::FromHandle($list[$k][1]),$x+9,$y+1); $g.DrawString("$($list[$k][0])",$f,[Drawing.Brushes]::Black,$x+18,$y+50) }
$m=New-Object IO.MemoryStream; $b.Save($m,[Drawing.Imaging.ImageFormat]::Png); Write-Host "IMG imageres $([Convert]::ToBase64String($m.ToArray()))"
Get-ChildItem HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\FolderDescriptions | % { $p=Get-ItemProperty $_.PSPath; if($p.Icon){ "FD $($p.Name) = $($p.Icon)" } }
$null=New-PSDrive HKCR Registry HKEY_CLASSES_ROOT
foreach($c in 'f874310e-b6b7-47dc-bc84-b9e6b38f5903','e88865ea-0e1c-4e20-9aa6-edcd0212c87c','B4BFCC3A-DB2C-424C-B029-7FE99A87C641','679f85cb-0220-4080-b29b-5540cc05aab6'){ "CLSID $c = $((Get-ItemProperty "HKCR:\CLSID\{$c}\DefaultIcon" -EA 0).'(default)')" }
foreach($e in '.txt','.log','.ini','.jpg','.png','.mp3','.wav','.mp4','.mkv','.zip','.exe','.dll','.bat','.cmd','.ps1','.pdf','.html','.msi','.lnk','.xml','.json','.ttf','.reg','.iso','.rar','.7z'){ $p=(Get-ItemProperty "HKCR:\$e" -EA 0).'(default)'; "EXT $e $p = $((Get-ItemProperty "HKCR:\$p\DefaultIcon" -EA 0).'(default)')" }
foreach($p in 'Unknown','Folder','Directory','Drive','SystemFileAssociations\image','SystemFileAssociations\audio','SystemFileAssociations\video','SystemFileAssociations\text'){ "CLS $p = $((Get-ItemProperty "HKCR:\$p\DefaultIcon" -EA 0).'(default)')" }
Get-ChildItem $env:USERPROFILE,$env:PUBLIC -Directory -Force | % { $d=Join-Path $_.FullName desktop.ini; if(Test-Path $d){ "INI $($_.Name) = $((Get-Content $d -Force | Select-String IconRes) -join ' ')" } }
exit 0
