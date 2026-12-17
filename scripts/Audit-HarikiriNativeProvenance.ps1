# Harikiri Saisei - private binary provenance assessment (Windows PowerShell 5.1)
# Read-only: compares each exact prebuilt native EXE to a verified user ROM,
# inventories generated source references and engine codegen evidence.
# Does not clear copyright or authorize distribution.
param([string]$BundleDir='', [int]$SampleCount=32)
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei project root.'}
if($SampleCount -lt 8 -or $SampleCount -gt 128){throw 'SampleCount must be 8..128.'}
$base=Join-Path $root '_local_builds\private-runtime-candidates'
if(-not $BundleDir){
 $dirs=@(Get-ChildItem -LiteralPath $base -Directory -Filter 'complete-private-*' -ErrorAction Stop | Sort-Object LastWriteTime -Descending)
 if(-not $dirs.Count){throw 'No complete private bundle found.'}
 $BundleDir=$dirs[0].FullName
}
$manifestFile=Join-Path $BundleDir 'PRIVATE-COMPLETE-MANIFEST.json'
$catalogFile=Join-Path $root 'Installer\games.json'
foreach($f in @($manifestFile,$catalogFile)){if(-not(Test-Path -LiteralPath $f -PathType Leaf)){throw "Missing: $f"}}
$manifest=Get-Content -LiteralPath $manifestFile -Raw|ConvertFrom-Json
$games=@($manifest.Games|ForEach-Object {$_})
$catalog=@((Get-Content -LiteralPath $catalogFile -Raw|ConvertFrom-Json)|ForEach-Object {$_})
if($games.Count -ne 5 -or $catalog.Count -ne 5){throw 'Expected five games in manifest and catalog.'}
$romFolder=Join-Path $root 'roms'
if(-not(Test-Path -LiteralPath $romFolder -PathType Container)){throw 'ROM folder missing.'}
$romIndex=@{}
foreach($f in @(Get-ChildItem -LiteralPath $romFolder -File -Filter '*.nes')){
 $h=(Get-FileHash -LiteralPath $f.FullName -Algorithm SHA256).Hash.ToLowerInvariant()
 if(-not $romIndex.ContainsKey($h)){$romIndex[$h]=[Collections.Generic.List[string]]::new()}
 $romIndex[$h].Add($f.FullName)
}
# Compile an in-memory byte-search helper so scanning multi-megabyte EXEs is fast.
Add-Type -TypeDefinition @'
using System;
public static class HarikiriByteSearch {
 public static bool Contains(byte[] data, byte[] needle) {
  if(data == null || needle == null || needle.Length == 0 || data.Length < needle.Length) return false;
  int limit = data.Length - needle.Length;
  for(int i=0;i<=limit;i++) {
   if(data[i] != needle[0]) continue;
   int j=1;
   for(;j<needle.Length && data[i+j]==needle[j];j++){}
   if(j==needle.Length) return true;
  }
  return false;
 }
}
'@
$engine=Join-Path (Split-Path $root -Parent) 'nesrecomp'
$codegen=@()
foreach($f in @('recompiler\src\main_nes.c','recompiler\src\cyc_codegen.c','runner\cyc\project.cmake')){
 $path=Join-Path $engine $f
 if(Test-Path -LiteralPath $path){
  $hits=@(Select-String -LiteralPath $path -Pattern 'generated|codegen|emit|rom|6502|cyc' | Select-Object -First 20 | ForEach-Object {"$($_.LineNumber): $($_.Line.Trim())"})
  $codegen+= [pscustomobject]@{Path=$path;Evidence=$hits}
 }
}
$results=[Collections.Generic.List[object]]::new()
foreach($id in @('stadium','stadium88','heisei','stadium3','koushien')){
 $record=@($games|Where-Object {[string]$_.Id -eq $id})
 $entry=@($catalog|Where-Object {[string]$_.id -eq $id})
 if($record.Count -ne 1 -or $entry.Count -ne 1){throw "Catalog/manifest mismatch: $id"}
 $romHash=([string]$entry[0].sha256).ToLowerInvariant()
 $paths=@(if($romIndex.ContainsKey($romHash)){$romIndex[$romHash].ToArray()})
 if($paths.Count -ne 1){throw "Expected exactly one verified ROM for $id; found $($paths.Count)."}
 $exe=Join-Path (Join-Path $BundleDir $id) ("harikiri_$id.exe")
 if(-not(Test-Path -LiteralPath $exe -PathType Leaf)){throw "Missing EXE: $exe"}
 $fileRecord=@($record[0].Files|Where-Object {[string]$_.Name -eq "harikiri_$id.exe"})
 if($fileRecord.Count -ne 1){throw "Missing native file hash for $id"}
 $exeHash=(Get-FileHash -LiteralPath $exe -Algorithm SHA256).Hash.ToLowerInvariant()
 if($exeHash -ne ([string]$fileRecord[0].SHA256).ToLowerInvariant()){throw "Native hash mismatch: $id"}
  $romPath=[string]$paths[0]
 if(-not(Test-Path -LiteralPath $romPath -PathType Leaf)){throw "Resolved ROM path missing for ${id}: $romPath"}
 $romBytes=[IO.File]::ReadAllBytes($romPath);$exeBytes=[IO.File]::ReadAllBytes($exe)
 if($romBytes.Length -lt 16 -or $romBytes[0] -ne 78 -or $romBytes[1] -ne 69 -or $romBytes[2] -ne 83 -or $romBytes[3] -ne 26){throw "Invalid iNES header for $id"}
 $prgBytes=[int]$romBytes[4]*16384
 $chrBytes=[int]$romBytes[5]*8192
 $trainer=if(($romBytes[6] -band 4) -ne 0){512}else{0}
 $offset=16+$trainer
 $regions=@([pscustomobject]@{Name='PRG';Start=$offset;Length=$prgBytes},[pscustomobject]@{Name='CHR';Start=($offset+$prgBytes);Length=$chrBytes})
 $sampleRows=[Collections.Generic.List[object]]::new()
 foreach($region in $regions){
  if($region.Length -lt 64 -or ($region.Start+$region.Length) -gt $romBytes.Length){continue}
  for($i=0;$i -lt $SampleCount;$i++){
   $start=$region.Start+[int][Math]::Floor(($region.Length-64)*($i+0.5)/$SampleCount)
   $needle=New-Object byte[] 64
   [Array]::Copy($romBytes,$start,$needle,0,64)
   # Skip trivial uniform windows; they would yield false matches in generic binaries.
   $unique=@($needle|Select-Object -Unique).Count
   if($unique -lt 12){continue}
   $hit=[HarikiriByteSearch]::Contains($exeBytes,$needle)
   $sampleRows.Add([pscustomobject]@{Region=$region.Name;ROMOffset=$start;Matched=$hit})
  }
 }
 $matched=@($sampleRows|Where-Object {$_.Matched})
 $results.Add([pscustomobject]@{
  Id=$id;NativeSHA256=$exeHash;ROM_SHA256=$romHash;PRGBytes=$prgBytes;CHRBytes=$chrBytes;
  SampledNontrivialWindows=$sampleRows.Count;Exact64ByteMatches=$matched.Count;
  MatchedRegions=@($matched|Group-Object Region|ForEach-Object {[pscustomobject]@{Region=$_.Name;Count=$_.Count}});
  EmbeddedFullROMHeader=([HarikiriByteSearch]::Contains($exeBytes,([byte[]]@(78,69,83,26))));
  Interpretation='Exact-byte sampling does not detect transformed/translated 6502 game code or establish distribution rights.'
 })
 Write-Host ("{0}: {1} exact 64-byte matches in {2} sampled windows" -f $id,$matched.Count,$sampleRows.Count)
}
$out=Join-Path $root '_local_inventory\binary-provenance'
New-Item -ItemType Directory -Force -Path $out|Out-Null
$report=Join-Path $out ('native-provenance-'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'.json')
[pscustomobject]@{
 TimestampUtc=(Get-Date).ToUniversalTime().ToString('o');Bundle=$BundleDir;
 Results=@($results.ToArray());CodegenSourceEvidence=$codegen;
 Verdict='NOT CLEARED FOR PUBLIC REDISTRIBUTION';
 Limitations=@('Samples only 64-byte exact windows in iNES PRG/CHR regions; no-match is not proof of absence.','Translated native code can retain protected expression without identical bytes.','NES 2.0 extended ROM sizes and transformed/compressed assets require additional analysis.','Copyright and license rights require separate review.','No ROM bytes or user paths to ROM files are written to the report.')
}|ConvertTo-Json -Depth 8|Set-Content -LiteralPath $report -Encoding UTF8
Write-Host "Report: $report" -ForegroundColor Green
Write-Host 'No files were modified except the local audit report. No ROM or executable was copied or launched.'
