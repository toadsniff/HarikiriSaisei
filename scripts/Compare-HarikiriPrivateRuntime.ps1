# Read-only comparison of private bundled runtimes against installed games.
# Windows PowerShell 5.1. Run from HarikiriSaisei root.
# No ROMs are copied, opened, or executed. No binaries are launched.
param([string]$BundleDir='')
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei root.'}
$bundleRoot=Join-Path $root '_local_builds\private-runtime-candidates'
if(-not $BundleDir){
 $bundles=@(Get-ChildItem -LiteralPath $bundleRoot -Directory -Filter 'bundle-*' -ErrorAction Stop | Sort-Object LastWriteTime -Descending)
 if($bundles.Count -eq 0){throw 'No staged private runtime bundle found.'}
 $BundleDir=$bundles[0].FullName
}
$manifestPath=Join-Path $BundleDir 'PRIVATE-MANIFEST.json'
if(-not(Test-Path -LiteralPath $manifestPath)){throw "Missing manifest: $manifestPath"}
$manifest=Get-Content -LiteralPath $manifestPath -Raw | ConvertFrom-Json
$games=@($manifest.Games | ForEach-Object {$_})
if($games.Count -ne 5){throw "Expected five manifest games, got $($games.Count)."}
$reportDir=Join-Path $root '_local_inventory\private-runtime-tests'
New-Item -ItemType Directory -Force -Path $reportDir | Out-Null
$rows=[Collections.Generic.List[object]]::new()
$runtimeNames=@('SDL2.dll','concrt140.dll','msvcp140.dll','msvcp140_1.dll','msvcp140_2.dll','msvcp140_atomic_wait.dll','msvcp140_codecvt_ids.dll','vcruntime140.dll','vcruntime140_1.dll','config.ini','installation.json','launcher-settings.ini')
foreach($game in $games){
 $id=[string]$game.Id
 $name=[string]$game.Executable
 $candidate=Join-Path (Join-Path $BundleDir $id) $name
 if(-not(Test-Path -LiteralPath $candidate -PathType Leaf)){throw "Missing bundle EXE: $candidate"}
 $expected=([string]$game.SHA256).ToLowerInvariant()
 $actual=(Get-FileHash -LiteralPath $candidate -Algorithm SHA256).Hash.ToLowerInvariant()
 if($actual -ne $expected){throw "Manifest hash mismatch for $id"}
 $sources=@(Get-ChildItem -LiteralPath 'C:\Games' -Recurse -File -Filter $name -ErrorAction Stop | Where-Object {
  (Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256).Hash.ToLowerInvariant() -eq $expected
 })
 $bundleFolder=Split-Path -Parent $candidate
 $sourceFolder=if($sources.Count){$sources[0].DirectoryName}else{''}
 foreach($filename in $runtimeNames){
  $bundleFile=Join-Path $bundleFolder $filename
  $sourceFile=if($sourceFolder){Join-Path $sourceFolder $filename}else{''}
  $rows.Add([pscustomobject]@{
   GameId=$id;File=$filename;ExactSourceFound=[bool]$sourceFolder;
   InOriginal=([bool]$sourceFile -and (Test-Path -LiteralPath $sourceFile -PathType Leaf));
   InBundle=(Test-Path -LiteralPath $bundleFile -PathType Leaf);
   OriginalSHA256=if($sourceFile -and (Test-Path -LiteralPath $sourceFile -PathType Leaf)){(Get-FileHash -LiteralPath $sourceFile -Algorithm SHA256).Hash.ToLowerInvariant()}else{''};
   BundleSHA256=if(Test-Path -LiteralPath $bundleFile -PathType Leaf){(Get-FileHash -LiteralPath $bundleFile -Algorithm SHA256).Hash.ToLowerInvariant()}else{''};
   OriginalFolder=$sourceFolder
  })
 }
}
$stamp=Get-Date -Format 'yyyyMMdd-HHmmss'
$csv=Join-Path $reportDir "runtime-file-diff-$stamp.csv"
$summary=Join-Path $reportDir "runtime-file-summary-$stamp.json"
$rows|Export-Csv -LiteralPath $csv -NoTypeInformation -Encoding UTF8
$missing=@($rows|Where-Object {$_.InOriginal -and -not $_.InBundle})
[pscustomobject]@{
 BundleDir=$BundleDir;TimestampUtc=(Get-Date).ToUniversalTime().ToString('o');
 ExactBuildSourcesFound=@($rows|Group-Object GameId|ForEach-Object {[pscustomobject]@{Game=$_.Name;Found=[bool]$_.Group[0].ExactSourceFound;OriginalFolder=$_.Group[0].OriginalFolder}});
 MissingFromBundle=@($missing|Select-Object GameId,File,OriginalSHA256);
 Caveats=@('Missing runtime files are a hypothesis, not proven cause of ROM-load failure.', 'This audit does not inspect PE imports or prove game startup.', 'No private native binary is cleared for public distribution.')
}|ConvertTo-Json -Depth 7|Set-Content -LiteralPath $summary -Encoding UTF8
$missing|Select-Object GameId,File|Format-Table -AutoSize
Write-Host "Detailed comparison: $csv"
Write-Host "Summary: $summary"
Write-Host 'No original game installation or ROM was changed.'
