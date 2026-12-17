# Harikiri Saisei: prepare three independent, fresh MesenCE profiles.
# Run from HarikiriSaisei root using Windows PowerShell 5.1.
# Copies only Mesen program files; never copies settings, saves, states, ROMs or histories.
# Default is preview. Use -Apply to create folders. Existing folders are never overwritten.
param([switch]$Apply)
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei root.'}
$base=Join-Path $root '_local_inventory\koshien-divergence\mesen-reference'
$source=Join-Path $base 'A2-Fresh'
if(-not(Test-Path -LiteralPath $source -PathType Container)){throw 'Existing A2-Fresh source folder missing.'}
$names=@('A3-Clean-Trace','A4-Clean-Breakpoint','A5-Clean-Control')
$required=@('Mesen.exe','MesenCore.dll','libSkiaSharp.dll','libHarfBuzzSharp.dll','MesenNesDB.txt')
$optional=@(Get-ChildItem -LiteralPath $source -File -ErrorAction Stop | Where-Object {$_.Extension -in @('.dll','.txt') -and $_.Name -notin $required -and $_.Name -notmatch 'settings|save|state|recent|history|config'})
$files=@()
foreach($name in $required){$path=Join-Path $source $name;if(-not(Test-Path -LiteralPath $path -PathType Leaf)){throw "Required program component missing: $path"};$files+=Get-Item -LiteralPath $path}
$files+= $optional
foreach($name in $names){
 $dest=Join-Path $base $name
 if(Test-Path -LiteralPath $dest){throw "Destination already exists; refusing to overwrite: $dest"}
}
Write-Host 'Source executable and dependencies:' -ForegroundColor Cyan
$files|Select-Object Name,Length|Format-Table -AutoSize
Write-Host 'New isolated destinations:' -ForegroundColor Cyan
$names|ForEach-Object {Write-Host (Join-Path $base $_)}
if(-not $Apply){Write-Host 'PREVIEW ONLY. Run with -Apply to create the three folders.';return}
foreach($name in $names){
 $dest=Join-Path $base $name
 New-Item -ItemType Directory -Path $dest -ErrorAction Stop|Out-Null
 foreach($file in $files){
  $target=Join-Path $dest $file.Name
  Copy-Item -LiteralPath $file.FullName -Destination $target -ErrorAction Stop
  if((Get-FileHash -LiteralPath $target -Algorithm SHA256).Hash -ne (Get-FileHash -LiteralPath $file.FullName -Algorithm SHA256).Hash){throw "Copy verification failed: $target"}
 }
 Write-Host "CREATED: $dest" -ForegroundColor Green
}
Write-Host 'No settings.json, saves, save states, or ROMs were copied.'
Write-Host 'On first launch select application-local data storage. Keep Koshien unopened until the debugger is armed.'
