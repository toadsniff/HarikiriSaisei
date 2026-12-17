# Harikiri Saisei private runtime dependency completion - Windows PowerShell 5.1
# Default: validate all five. -Stage: create NEW private bundle without overwriting prior bundle.
# No ROMs, launchers, saves or user configs are copied. Do NOT publish staged binaries.
param([switch]$Stage,[string]$BundleDir='')
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei project root.'}
$base=Join-Path $root '_local_builds\private-runtime-candidates'
if(-not $BundleDir){
 $candidates=@(Get-ChildItem -LiteralPath $base -Directory -Filter 'bundle-*' | Sort-Object LastWriteTime -Descending)
 if(-not $candidates.Count){throw 'No original private bundle directory found.'}
 $BundleDir=$candidates[0].FullName
}
$manifestPath=Join-Path $BundleDir 'PRIVATE-MANIFEST.json'
if(-not(Test-Path -LiteralPath $manifestPath -PathType Leaf)){throw "Missing manifest: $manifestPath"}
$manifest=Get-Content -LiteralPath $manifestPath -Raw | ConvertFrom-Json
$records=@($manifest.Games | ForEach-Object {$_})
$expectedIds=@('stadium','stadium88','heisei','stadium3','koushien')
if($records.Count -ne 5){throw 'Expected exactly five manifest records.'}
$dlls=@('concrt140.dll','msvcp140.dll','msvcp140_1.dll','msvcp140_2.dll','msvcp140_atomic_wait.dll','msvcp140_codecvt_ids.dll','vcruntime140.dll','vcruntime140_1.dll')
$verified=[Collections.Generic.List[object]]::new()
$referenceHashes=@{}
foreach($id in $expectedIds){
 $matches=@($records | Where-Object {[string]$_.Id -eq $id})
 if($matches.Count -ne 1){throw "Expected exactly one manifest entry for $id"}
 $record=$matches[0]
 $sourceFolder=Join-Path $BundleDir $id
 $exe=Join-Path $sourceFolder ([string]$record.Executable)
 $sdl=Join-Path $sourceFolder 'SDL2.dll'
 foreach($f in @($exe,$sdl)){if(-not(Test-Path -LiteralPath $f -PathType Leaf)){throw "Missing staged file: $f"}}
 if((Get-FileHash -LiteralPath $exe -Algorithm SHA256).Hash.ToLowerInvariant() -ne ([string]$record.SHA256).ToLowerInvariant()){throw "Native hash mismatch: $id"}
 if((Get-FileHash -LiteralPath $sdl -Algorithm SHA256).Hash.ToLowerInvariant() -ne ([string]$record.SDL2SHA256).ToLowerInvariant()){throw "SDL2 hash mismatch: $id"}
 $originals=@(Get-ChildItem -LiteralPath 'C:\Games' -File -Recurse -Filter ([string]$record.Executable) -ErrorAction Stop | Where-Object {
  (Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256).Hash.ToLowerInvariant() -eq ([string]$record.SHA256).ToLowerInvariant()
 })
 if($originals.Count -ne 1){throw "Expected one exact matching installed build for $id; found $($originals.Count)."}
 $originalDir=$originals[0].DirectoryName
 $runtime=[Collections.Generic.List[object]]::new()
 foreach($dll in $dlls){
  $path=Join-Path $originalDir $dll
  if(-not(Test-Path -LiteralPath $path -PathType Leaf)){throw "Missing $dll for $id at $originalDir"}
  $hash=(Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash.ToLowerInvariant()
  if($referenceHashes.ContainsKey($dll) -and $referenceHashes[$dll] -ne $hash){throw "Runtime DLL version conflict: $dll ($id)"}
  $referenceHashes[$dll]=$hash
  $runtime.Add([pscustomobject]@{Name=$dll;Source=$path;SHA256=$hash})
 }
 $verified.Add([pscustomobject]@{Id=$id;SourceFolder=$sourceFolder;Native=[string]$record.Executable;NativeSHA256=([string]$record.SHA256).ToLowerInvariant();SDL2SHA256=([string]$record.SDL2SHA256).ToLowerInvariant();OriginalFolder=$originalDir;Runtime=@($runtime.ToArray())})
}
Write-Host 'Verified five native executables, five SDL2 copies, and eight consistent runtime DLL hashes.' -ForegroundColor Green
$verified|Select-Object Id,Native,OriginalFolder|Format-Table -AutoSize
if(-not $Stage){Write-Host 'PREVIEW ONLY. No files copied or modified.';return}
$stamp=Get-Date -Format 'yyyyMMdd-HHmmss'
$dest=Join-Path $base "complete-private-$stamp"
New-Item -ItemType Directory -Path $dest -ErrorAction Stop|Out-Null
$manifestEntries=[Collections.Generic.List[object]]::new()
foreach($item in $verified){
 $target=Join-Path $dest $item.Id
 New-Item -ItemType Directory -Path $target -ErrorAction Stop|Out-Null
 $copies=[Collections.Generic.List[object]]::new()
 $paths=@(
  [pscustomobject]@{Source=(Join-Path $item.SourceFolder $item.Native);Name=$item.Native;SHA256=$item.NativeSHA256},
  [pscustomobject]@{Source=(Join-Path $item.SourceFolder 'SDL2.dll');Name='SDL2.dll';SHA256=$item.SDL2SHA256}
 ) + @($item.Runtime | ForEach-Object {[pscustomobject]@{Source=$_.Source;Name=$_.Name;SHA256=$_.SHA256}})
 foreach($f in $paths){
  $destination=Join-Path $target $f.Name
  Copy-Item -LiteralPath $f.Source -Destination $destination -ErrorAction Stop
  $hash=(Get-FileHash -LiteralPath $destination -Algorithm SHA256).Hash.ToLowerInvariant()
  if($hash -ne $f.SHA256){throw "Copy hash mismatch: $($item.Id)/$($f.Name)"}
  $copies.Add([pscustomobject]@{Name=$f.Name;SHA256=$hash;Bytes=(Get-Item -LiteralPath $destination).Length})
 }
 $manifestEntries.Add([pscustomobject]@{Id=$item.Id;OriginalFolder=$item.OriginalFolder;Files=@($copies.ToArray());ROMIncluded=$false;RedistributionCleared=$false;GameplayVerified=$false})
}
$privateManifest=Join-Path $dest 'PRIVATE-COMPLETE-MANIFEST.json'
[pscustomobject]@{Status='PRIVATE RESEARCH ONLY - NOT FOR PUBLIC RELEASE';OriginalBundle=$BundleDir;TimestampUtc=(Get-Date).ToUniversalTime().ToString('o');Games=@($manifestEntries.ToArray());Warnings=@('Microsoft runtime redistribution terms must be checked before public packaging.','The native game executables have not been cleared of ROM-derived content.','ROMs, ROM-bearing launchers and personal configuration were intentionally excluded.','A clean-machine test is still required.')}|ConvertTo-Json -Depth 8|Set-Content -LiteralPath $privateManifest -Encoding UTF8
$zip=Join-Path $base "HarikiriSaisei-complete-PRIVATE-$stamp.zip"
Add-Type -AssemblyName System.IO.Compression.FileSystem
[IO.Compression.ZipFile]::CreateFromDirectory($dest,$zip)
Write-Host "Private bundle: $zip" -ForegroundColor Green
Write-Host "SHA256: $((Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash)"
Write-Host 'No original installations or previous bundles were changed.'
Write-Warning 'DO NOT upload this ZIP to GitHub or distribute it publicly.'
