# Read-only integration inspection for existing custom WinForms installer.
# Reports exact build/install handler anchors, preserving the existing UI.
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei root.'}
$path=Join-Path $root 'Installer\Install-HarikiriSaisei.ps1'
if(-not(Test-Path -LiteralPath $path -PathType Leaf)){throw "Missing: $path"}
$lines=@(Get-Content -LiteralPath $path)
$patterns=@('Invoke-CMake','\$install\.Add_Click','Start-Harikiri','Build-PortableLauncher','Add-HarikiriShortcuts','Install Another','Set-HarikiriProgress','HarikiriSaisei')
$matches=@(Select-String -LiteralPath $path -Pattern $patterns)
$sections=[Collections.Generic.List[object]]::new()
foreach($m in $matches){
 $lo=[Math]::Max(1,$m.LineNumber-5);$hi=[Math]::Min($lines.Count,$m.LineNumber+8)
 $excerpt=@(for($i=$lo;$i -le $hi;$i++){('{0,4}: {1}' -f $i,$lines[$i-1])})
 $sections.Add([pscustomobject]@{Line=$m.LineNumber;Pattern=$m.Pattern;Excerpt=$excerpt})
}
$out=Join-Path $root '_local_inventory\installer-integration'
New-Item -ItemType Directory -Force -Path $out|Out-Null
$report=Join-Path $out 'existing-ui-integration-anchors.json'
[pscustomobject]@{Source=$path;SHA256=(Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash;LineCount=$lines.Count;Matches=@($sections.ToArray());Status='read-only; original custom installer not modified'}|ConvertTo-Json -Depth 7|Set-Content -LiteralPath $report -Encoding UTF8
Write-Host "Report: $report" -ForegroundColor Green
$matches|Select-Object LineNumber,Line|Format-Table -Wrap
Write-Host 'No UI, game, source or Git changes made.'
