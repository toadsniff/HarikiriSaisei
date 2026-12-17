# Harikiri Saisei - read-only native executable disappearance and Defender audit.
# Run from project root in PowerShell 5.1. No exclusions, restores, or security changes.
param([string]$InstallFolder='C:\Games\TEST STADIUM 3 OVERLAY V2')
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei root.'}
$out=Join-Path $root '_local_inventory\installer-security'
New-Item -ItemType Directory -Force -Path $out|Out-Null
$report=Join-Path $out ('security-diagnostic-'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'.json')
$installFiles=@()
if(Test-Path -LiteralPath $InstallFolder -PathType Container){
 $installFiles=@(Get-ChildItem -LiteralPath $InstallFolder -File -ErrorAction SilentlyContinue | ForEach-Object {
  [pscustomobject]@{Name=$_.Name;Bytes=$_.Length;SHA256=(Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256).Hash;Path=$_.FullName}
 })
}
$builds=@(Get-ChildItem -LiteralPath (Join-Path $root '_local_builds') -Directory -Filter 'install-*' | Sort-Object LastWriteTime -Descending | Select-Object -First 3 | ForEach-Object {
 $dir=$_
 [pscustomobject]@{Folder=$dir.FullName;Modified=$dir.LastWriteTime;NativeFiles=@(Get-ChildItem -LiteralPath $dir.FullName -Recurse -File -Filter 'harikiri_stadium3.exe' -ErrorAction SilentlyContinue | ForEach-Object {[pscustomobject]@{Path=$_.FullName;Bytes=$_.Length;SHA256=(Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256).Hash}});BuildLog=(Join-Path $dir.FullName 'build.log')}
})
$threats=@();$events=@();$errors=@()
try{
 $threats=@(Get-MpThreatDetection -ErrorAction Stop | Where-Object { $_.InitialDetectionTime -gt (Get-Date).AddDays(-3) } | Select-Object InitialDetectionTime,ThreatID,ActionSuccess,Resources,ProcessName)
}catch{$errors+=('Defender threat query: '+$_.Exception.Message)}
try{
 $events=@(Get-WinEvent -FilterHashtable @{LogName='Microsoft-Windows-Windows Defender/Operational';StartTime=(Get-Date).AddDays(-3)} -ErrorAction Stop | Where-Object {$_.Id -in @(1116,1117,1118,1119,1121)} | Select-Object -First 30 TimeCreated,Id,Message)
}catch{$errors+=('Defender event query: '+$_.Exception.Message)}
[pscustomobject]@{InstallFolder=$InstallFolder;InstallFiles=$installFiles;RecentBuilds=$builds;DefenderThreats=$threats;DefenderEvents=$events;Errors=$errors;Status='READ ONLY; no quarantine changes, exclusions or executable launches'}|ConvertTo-Json -Depth 9|Set-Content -LiteralPath $report -Encoding UTF8
Write-Host '=== Installed native files ===' -ForegroundColor Cyan
$installFiles|Select-Object Name,Bytes,Path|Format-Table -AutoSize
Write-Host '=== Recent build outputs ===' -ForegroundColor Cyan
$builds|ForEach-Object {Write-Host $_.Folder; $_.NativeFiles|Select-Object Path,Bytes|Format-Table -AutoSize}
Write-Host '=== Recent Defender detections ===' -ForegroundColor Cyan
$threats|Format-List
Write-Host "Report: $report" -ForegroundColor Green
