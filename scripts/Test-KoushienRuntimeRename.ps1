# Harikiri Saisei: private experiment renaming the native executable to runtime.exe
# Windows PowerShell 5.1. Run from project root. -Stage makes an isolated copy.
# -Run launches ONLY the copied Start-Harikiri.exe in that isolated copy.
# Existing installations, candidate saves, ROMs and Git are never modified.
param(
 [string]$CandidateFolder='',
 [switch]$Stage,
 [switch]$Run
)
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if ((Split-Path $root -Leaf) -ne 'HarikiriSaisei') { throw 'Run from HarikiriSaisei root.' }
if (-not $CandidateFolder) {
 $base=Join-Path $root '_local_inventory\koshien-divergence\direct-boot-retests'
 $latest=Get-ChildItem -LiteralPath $base -Directory -ErrorAction Stop | Sort-Object LastWriteTime -Descending | Select-Object -First 1
 if (-not $latest) { throw 'No direct-boot retest found. Pass -CandidateFolder explicitly.' }
 $CandidateFolder=Join-Path $latest.FullName 'candidate-13FD'
}
$src=(Resolve-Path -LiteralPath $CandidateFolder -ErrorAction Stop).Path
$native=Join-Path $src 'harikiri_koushien.exe'
$wrapper=Join-Path $src 'Start-Harikiri.exe'
$save=Join-Path $src 'saves\game.sav'
foreach ($p in @($native,$wrapper,$save)) {
 if (-not (Test-Path -LiteralPath $p -PathType Leaf)) { throw "Missing required file: $p" }
}
if ((Get-Item -LiteralPath $save).Length -ne 5120) { throw 'Unexpected save size.' }
$nativeHash=(Get-FileHash -LiteralPath $native -Algorithm SHA256 -ErrorAction Stop).Hash.ToLowerInvariant()
$wrapperHash=(Get-FileHash -LiteralPath $wrapper -Algorithm SHA256 -ErrorAction Stop).Hash.ToLowerInvariant()
$saveHash=(Get-FileHash -LiteralPath $save -Algorithm SHA256 -ErrorAction Stop).Hash.ToLowerInvariant()
Write-Host "Source: $src"
Write-Host "Native SHA256: $nativeHash"
Write-Host "Wrapper SHA256: $wrapperHash"
Write-Host "Candidate save SHA256: $saveHash"
Write-Host 'Experiment: rename native harikiri_koushien.exe to runtime.exe; leave wrapper unchanged.'
Write-Warning 'Likely outcome: wrapper may look for the original filename and fail. This tests that dependency; it is not a permanent fix.'
if (-not $Stage) { Write-Host 'PREVIEW ONLY. No files changed.'; return }
$parent=Join-Path $root '_local_inventory\koshien-divergence\runtime-rename-test'
New-Item -ItemType Directory -Force -Path $parent | Out-Null
$dest=Join-Path $parent ('run-'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'-'+[guid]::NewGuid().ToString('N').Substring(0,6))
New-Item -ItemType Directory -Path $dest -ErrorAction Stop | Out-Null
foreach ($item in @(Get-ChildItem -LiteralPath $src -Force -ErrorAction Stop)) {
 Copy-Item -LiteralPath $item.FullName -Destination (Join-Path $dest $item.Name) -Recurse -ErrorAction Stop
}
$copyNative=Join-Path $dest 'harikiri_koushien.exe'
if ((Get-FileHash -LiteralPath $copyNative -Algorithm SHA256 -ErrorAction Stop).Hash.ToLowerInvariant() -ne $nativeHash) { throw 'Native copy verification failed.' }
Rename-Item -LiteralPath $copyNative -NewName 'runtime.exe' -ErrorAction Stop
if ((Get-FileHash -LiteralPath (Join-Path $dest 'runtime.exe') -Algorithm SHA256 -ErrorAction Stop).Hash.ToLowerInvariant() -ne $nativeHash) { throw 'Renamed native hash mismatch.' }
if ((Get-FileHash -LiteralPath (Join-Path $dest 'saves\game.sav') -Algorithm SHA256 -ErrorAction Stop).Hash.ToLowerInvariant() -ne $saveHash) { throw 'Save copy verification failed.' }
if (Test-Path -LiteralPath $copyNative) { throw 'Original native filename unexpectedly present.' }
$manifest=Join-Path $dest 'experiment.json'
[pscustomobject]@{Status='STAGED';Source=$src;Destination=$dest;NativeOriginal='harikiri_koushien.exe';NativeTestName='runtime.exe';NativeSHA256=$nativeHash;WrapperSHA256=$wrapperHash;SaveSHA256=$saveHash;Result='NOT TESTED'} | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath $manifest -Encoding UTF8
Write-Host "STAGED: $dest" -ForegroundColor Green
if (-not $Run) { Write-Host 'To test, double-click Start-Harikiri.exe inside the new folder. Do not select a ROM if a dashboard appears.'; return }
$psi=New-Object System.Diagnostics.ProcessStartInfo
$psi.FileName=Join-Path $dest 'Start-Harikiri.exe'
$psi.WorkingDirectory=$dest
$psi.UseShellExecute=$true
try {
 $proc=[Diagnostics.Process]::Start($psi)
 if ($null -eq $proc) { throw 'Wrapper failed to start.' }
 Write-Host 'Wrapper launched. Observe whether game starts, reports missing native executable, or displays ROM dashboard.'
 Write-Host 'Close the test normally. Do not provide a ROM if prompted.'
} catch { Write-Warning "Launch failed: $($_.Exception.Message)" }
