# Harikiri Saisei five-game rebuild checkpoint and reinventory.
# Windows PowerShell 5.1; run from HarikiriSaisei project root.
# -Before captures baseline and opens the existing installer (interactive).
# -After inventories all native builds and compares against baseline.
# Does not delete, overwrite, move, or automatically select copyrighted ROMs.
param([switch]$Before,[switch]$After,[switch]$OpenInstaller)
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei project root.'}
if(-not ($Before -or $After -or $OpenInstaller)){throw 'Choose -Before, -After or -OpenInstaller.'}
$catalog=Join-Path $root 'Installer\games.json'
$wsf=Join-Path $root 'Installer\HarikiriSaisei.wsf'
if(-not(Test-Path -LiteralPath $catalog)){throw 'Missing ROM hash catalog.'}
if(-not(Test-Path -LiteralPath $wsf)){throw 'Missing WSF installer.'}
$parsed=Get-Content -LiteralPath $catalog -Raw|ConvertFrom-Json
$games=@($parsed|ForEach-Object {$_})
if($games.Count -ne 5){throw "Expected five games, found $($games.Count)."}
$inventoryDir=Join-Path $root '_local_inventory\five-game-rebuild'
New-Item -ItemType Directory -Force -Path $inventoryDir|Out-Null
$baseline=Join-Path $inventoryDir 'baseline.json'
function Snapshot {
 $entries=@(Get-ChildItem -LiteralPath 'C:\Games' -Recurse -File -Filter 'harikiri_*.exe' -ErrorAction Stop | ForEach-Object {
  $file=$_
  [pscustomobject]@{
   Path=$file.FullName;Name=$file.Name;Bytes=$file.Length;
   SHA256=(Get-FileHash -LiteralPath $file.FullName -Algorithm SHA256).Hash.ToLowerInvariant();
   LastWriteUtc=$file.LastWriteTimeUtc.ToString('o');
   SDL2=(Test-Path -LiteralPath (Join-Path $file.DirectoryName 'SDL2.dll'));
   StartLauncher=(Test-Path -LiteralPath (Join-Path $file.DirectoryName 'Start-Harikiri.exe'));
   SettingsLauncher=(Test-Path -LiteralPath (Join-Path $file.DirectoryName 'Harikiri Settings.exe'));
   Manifest=(Test-Path -LiteralPath (Join-Path $file.DirectoryName 'installation.json'))
  }
 })
 return @($entries)
}
if($Before){
 if(Test-Path -LiteralPath $baseline){throw "Baseline exists: $baseline. Preserve it; use -After or archive it manually before another cycle."}
 $snap=Snapshot
 [pscustomobject]@{
  TimestampUtc=(Get-Date).ToUniversalTime().ToString('o');
  GitHead=(& git rev-parse HEAD);NESRecompHead=(& git -C ..\nesrecomp rev-parse HEAD);
  RecompUIHead=(& git -C .\recomp-ui rev-parse HEAD);
  Files=$snap
 }|ConvertTo-Json -Depth 7|Set-Content -LiteralPath $baseline -Encoding UTF8
 Write-Host "Baseline saved: $baseline" -ForegroundColor Green
 Write-Host 'Install all five with the existing WSF installer, selecting each verified ROM.'
 Write-Host 'Use NEW, EMPTY destinations. Do not overwrite known-good installations.'
 $games|Select-Object id,title|Format-Table -AutoSize
}
if($OpenInstaller){
 Write-Host 'Opening the existing interactive installer. Use Install Another for each game.'
 Start-Process -FilePath "$env:WINDIR\System32\wscript.exe" -ArgumentList ('"'+$wsf+'"') -WorkingDirectory $root
}
if($After){
 if(-not(Test-Path -LiteralPath $baseline)){throw 'No baseline found. Run -Before first.'}
 $baselineData=Get-Content -LiteralPath $baseline -Raw|ConvertFrom-Json
 $old=@{};foreach($f in @($baselineData.Files)){$old[[string]$f.Path]=[string]$f.SHA256}
 $now=Snapshot
 $rows=@(foreach($f in $now){
  $prior=$old[[string]$f.Path]
  [pscustomobject]@{
   Path=$f.Path;Name=$f.Name;SHA256=$f.SHA256;Bytes=$f.Bytes;
   Status=if(-not $prior){'NEW'}elseif($prior -ne $f.SHA256){'CHANGED'}else{'UNCHANGED'};
   SDL2=$f.SDL2;StartLauncher=$f.StartLauncher;SettingsLauncher=$f.SettingsLauncher;Manifest=$f.Manifest
  }
 })
 $stamp=Get-Date -Format 'yyyyMMdd-HHmmss'
 $csv=Join-Path $inventoryDir "after-$stamp.csv"
 $rows|Export-Csv -LiteralPath $csv -NoTypeInformation -Encoding UTF8
 $new=@($rows|Where-Object {$_.Status -eq 'NEW' -or $_.Status -eq 'CHANGED'})
 $report=Join-Path $inventoryDir "summary-$stamp.json"
 [pscustomobject]@{
  TimestampUtc=(Get-Date).ToUniversalTime().ToString('o');
  Baseline=$baseline;AllFound=$rows.Count;NewOrChanged=$new.Count;
  NewOrChangedPaths=@($new|Select-Object Path,Name,SHA256,Status);
  MissingExpectedGameIds=@($games|Where-Object { $id=[string]$_.id; -not (@($rows|Where-Object {$_.Name -eq "harikiri_$id.exe"}).Count) }|ForEach-Object {$_.id});
  Note='New binaries are not automatically gameplay-tested or cleared for redistribution.'
 }|ConvertTo-Json -Depth 7|Set-Content -LiteralPath $report -Encoding UTF8
 $rows|Group-Object Name|ForEach-Object {[pscustomobject]@{Executable=$_.Name;Builds=$_.Count;NewOrChanged=@($_.Group|Where-Object {$_.Status -ne 'UNCHANGED'}).Count}}|Format-Table -AutoSize
 Write-Host "Inventory: $csv" -ForegroundColor Green
 Write-Host "Summary: $report"
 Write-Host 'No files were overwritten by the inventory tool.'
}
