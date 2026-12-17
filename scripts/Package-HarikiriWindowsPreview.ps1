# Harikiri Saisei: private Windows runtime ZIP with bundled available DLLs.
# Run from HarikiriSaisei root. Preview by default; -Package creates NEW ZIP.
# Does not download dependencies, alter installations, or publish anything.
param([switch]$Package,[string]$BundleDir='')
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei project root.'}
$base=Join-Path $root '_local_builds\private-runtime-candidates'
if(-not $BundleDir){
 $dirs=@(Get-ChildItem -LiteralPath $base -Directory -Filter 'complete-private-*' -ErrorAction Stop | Sort-Object LastWriteTime -Descending)
 if($dirs.Count -eq 0){throw 'No complete private runtime bundle found.'}
 $BundleDir=$dirs[0].FullName
}
$manifestPath=Join-Path $BundleDir 'PRIVATE-COMPLETE-MANIFEST.json'
if(-not(Test-Path -LiteralPath $manifestPath -PathType Leaf)){throw 'Private complete manifest missing.'}
$manifest=Get-Content -LiteralPath $manifestPath -Raw | ConvertFrom-Json
$games=@($manifest.Games | ForEach-Object {$_})
if($games.Count -ne 5){throw "Expected five game records; got $($games.Count)."}
$ids=@('stadium','stadium88','heisei','stadium3','koushien')
foreach($id in $ids){
 $entry=@($games | Where-Object {[string]$_.Id -eq $id})
 if($entry.Count -ne 1){throw "Missing/duplicate game ID: $id"}
 $dir=Join-Path $BundleDir $id
 foreach($f in @($entry[0].Files)){
  $name=[string]$f.Name
  if($name -notmatch '^(harikiri_(stadium|stadium88|heisei|stadium3|koushien)\.exe|[A-Za-z0-9_.-]+\.dll)$'){throw "Unexpected file in private manifest: $name"}
  $path=Join-Path $dir $name
  if(-not(Test-Path -LiteralPath $path -PathType Leaf)){throw "Missing: $path"}
  $hash=(Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash.ToLowerInvariant()
  if($hash -ne ([string]$f.SHA256).ToLowerInvariant()){throw "Hash mismatch: $id/$name"}
 }
}
Write-Host 'PASS: all five native runtimes and manifest-listed DLLs match SHA-256.' -ForegroundColor Green
Write-Host 'This package is PRIVATE because ROM-derived native-code redistribution has not been cleared.' -ForegroundColor Yellow
if(-not $Package){Write-Host 'Preview only. No files changed.';return}
$stamp=Get-Date -Format 'yyyyMMdd-HHmmss'
$out=Join-Path $base ('private-windows-preview-'+$stamp)
New-Item -ItemType Directory -Path $out -ErrorAction Stop | Out-Null
foreach($id in $ids){
 $entry=@($games | Where-Object {[string]$_.Id -eq $id})[0]
 $target=Join-Path $out $id
 New-Item -ItemType Directory -Path $target | Out-Null
 foreach($f in @($entry.Files)){
  $src=Join-Path (Join-Path $BundleDir $id) ([string]$f.Name)
  $dest=Join-Path $target ([string]$f.Name)
  Copy-Item -LiteralPath $src -Destination $dest -ErrorAction Stop
  if((Get-FileHash -LiteralPath $dest -Algorithm SHA256).Hash.ToLowerInvariant() -ne ([string]$f.SHA256).ToLowerInvariant()){throw "Copy verification failed: $id/$($f.Name)"}
 }
}
$readme=@'
HARIKIRI SAISEI - PRIVATE WINDOWS PREVIEW
========================================
This is a private technical test bundle, NOT a public release.

Included: five native Windows executables, SDL2 and matching runtime DLLs.
Not included: commercial ROMs, ROM-bearing Start-Harikiri.exe launchers, game artwork, saves, development tools.

For a PRIVATE test, supply your own supported ROM. The native executable still requires a ROM argument.
Run the game from its directory with the matching ROM path. Example:
  $env:NESRECOMP_NO_LAUNCHER = "1"
  & ".\harikiri_stadium3.exe" "C:\Path\To\Your\Stadium3.nes"

External dependencies IF NEEDED:
- Microsoft Visual C++ runtime: https://learn.microsoft.com/en-us/cpp/windows/latest-supported-vc-redist
- SDL2: https://www.libsdl.org/
- NESRecomp (development only): https://github.com/mstan/nesrecomp
- recomp-ui (development only): https://github.com/RetroPortingToolKit/recomp-ui
- CMake (development only): https://cmake.org/download/
- MSVC Build Tools (development only): https://visualstudio.microsoft.com/downloads/

The bundled native executables have NOT been cleared for public redistribution.
Do not upload this ZIP to GitHub or share it. Do not claim clean-machine compatibility yet.
'@
[IO.File]::WriteAllText((Join-Path $out 'README-PRIVATE.txt'),$readme,[Text.UTF8Encoding]::new($true))
Copy-Item -LiteralPath $manifestPath -Destination (Join-Path $out 'PRIVATE-COMPLETE-MANIFEST.json')
$zip=Join-Path $base ('HarikiriSaisei-Windows-PRIVATE-'+$stamp+'.zip')
Add-Type -AssemblyName System.IO.Compression.FileSystem
[IO.Compression.ZipFile]::CreateFromDirectory($out,$zip)
Write-Host "Private ZIP: $zip" -ForegroundColor Green
Write-Host "SHA256: $((Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash)"
Write-Host 'Existing installations and original private bundles were not modified.'
