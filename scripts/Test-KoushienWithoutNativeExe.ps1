# Harikiri Saisei - isolated dependency experiment: launch without harikiri_koushien.exe
# Windows PowerShell 5.1. Run from project root. Preview default; -Stage creates a NEW copy.
# Does not delete, rename or modify any original game, ROM, save, executable or Git file.
param(
 [Parameter(Mandatory=$true)][string]$CandidateFolder,
 [switch]$Stage
)
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei root.'}
$src=(Resolve-Path -LiteralPath $CandidateFolder -ErrorAction Stop).Path
$launcher=Join-Path $src 'Start-Harikiri.exe'
$native=Join-Path $src 'harikiri_koushien.exe'
$save=Join-Path $src 'saves\game.sav'
foreach($p in @($launcher,$native,$save)) {if(-not(Test-Path -LiteralPath $p -PathType Leaf)){throw "Required candidate file missing: $p"}}
if((Get-Item -LiteralPath $save).Length -ne 5120){throw 'Unexpected save size.'}
$saveHash=(Get-FileHash -LiteralPath $save -Algorithm SHA256 -ErrorAction Stop).Hash.ToLowerInvariant()
$nativeHash=(Get-FileHash -LiteralPath $native -Algorithm SHA256 -ErrorAction Stop).Hash.ToLowerInvariant()
$launcherHash=(Get-FileHash -LiteralPath $launcher -Algorithm SHA256 -ErrorAction Stop).Hash.ToLowerInvariant()
Write-Host "Source: $src"
Write-Host "Save SHA256: $saveHash"
Write-Host "Native SHA256: $nativeHash"
Write-Host "Launcher SHA256: $launcherHash"
Write-Host 'Experiment: identical private copy, except harikiri_koushien.exe is deliberately omitted.'
Write-Warning 'Expected possible result: Start-Harikiri.exe may depend on the native EXE. Failure would establish dependency, not prove the game is non-native.'
if(-not $Stage){Write-Host 'PREVIEW ONLY; no files changed.';return}
$parent=Join-Path $root '_local_inventory\koshien-divergence\single-exe-experiment'
New-Item -ItemType Directory -Force -Path $parent|Out-Null
$dest=Join-Path $parent ('without-native-'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'-'+[guid]::NewGuid().ToString('N').Substring(0,6))
New-Item -ItemType Directory -Path $dest -ErrorAction Stop|Out-Null
foreach($item in @(Get-ChildItem -LiteralPath $src -Force -ErrorAction Stop)) {
 if($item.Name -ieq 'harikiri_koushien.exe'){continue}
 Copy-Item -LiteralPath $item.FullName -Destination (Join-Path $dest $item.Name) -Recurse -ErrorAction Stop
}
if(Test-Path -LiteralPath (Join-Path $dest 'harikiri_koushien.exe')){throw 'Unexpected native EXE in destination.'}
if((Get-FileHash -LiteralPath (Join-Path $dest 'saves\game.sav') -Algorithm SHA256).Hash.ToLowerInvariant() -ne $saveHash){throw 'Save copy verification failed.'}
[pscustomobject]@{Status='STAGED; NOT LAUNCHED';Source=$src;Destination=$dest;NativeOmitted='harikiri_koushien.exe';Launcher='Start-Harikiri.exe';SaveSHA256=$saveHash;LauncherSHA256=$launcherHash;Expected='Determine whether wrapper can launch without native EXE';NoOriginalFilesModified=$true}|ConvertTo-Json -Depth 5|Set-Content -LiteralPath (Join-Path $dest 'experiment.json') -Encoding UTF8
Write-Host "STAGED: $dest" -ForegroundColor Green
Write-Host 'Close any existing Koshien process, then launch Start-Harikiri.exe in this NEW directory only.'
Write-Host 'If it reports a missing executable, close it; do not supply a ROM or restore the file into this test.'
