# Harikiri Saisei private native runtime test, Windows PowerShell 5.1.
# Run from HarikiriSaisei root. Never uploads ROMs or binaries.
# -Probe validates all five bundles and ROM hashes, then launches each for a short observation.
# Does not edit original installations; uses private temporary test directories.
param([switch]$Probe,[int]$ObserveSeconds=12,[string]$BundleDir='')
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei root.'}
if($ObserveSeconds -lt 3 -or $ObserveSeconds -gt 45){throw 'ObserveSeconds must be 3..45.'}
if(-not $BundleDir){
 $bundles=@(Get-ChildItem (Join-Path $root '_local_builds\private-runtime-candidates') -Directory -Filter 'bundle-*' -ErrorAction Stop | Sort-Object LastWriteTime -Descending)
 if(-not $bundles.Count){throw 'No private bundle folder found.'}
 $BundleDir=$bundles[0].FullName
}
$manifest=Join-Path $BundleDir 'PRIVATE-MANIFEST.json'
if(-not(Test-Path -LiteralPath $manifest)){throw 'PRIVATE-MANIFEST.json missing.'}
$records=@((Get-Content $manifest -Raw | ConvertFrom-Json).Games)
if($records.Count -ne 5){throw 'Expected five game records.'}
$catalog=@(Get-Content (Join-Path $root 'Installer\games.json') -Raw | ConvertFrom-Json | ForEach-Object {$_})
$out=Join-Path $root '_local_inventory\private-runtime-tests'
New-Item -ItemType Directory -Force -Path $out | Out-Null
$results=[Collections.Generic.List[object]]::new()
foreach($r in $records){
 $id=[string]$r.Id
 $game=@($catalog | Where-Object {[string]$_.id -eq $id})
 if($game.Count -ne 1){throw "Catalog entry mismatch for $id"}
 $native=Join-Path (Join-Path $BundleDir $id) ([string]$r.Executable)
 $sdl=Join-Path (Join-Path $BundleDir $id) 'SDL2.dll'
 if(-not(Test-Path -LiteralPath $native) -or -not(Test-Path -LiteralPath $sdl)){throw "Missing runtime for $id"}
 $exeHash=(Get-FileHash $native -Algorithm SHA256).Hash.ToLowerInvariant()
 if($exeHash -ne ([string]$r.SHA256).ToLowerInvariant()){throw "Native hash mismatch: $id"}
 $dllHash=(Get-FileHash $sdl -Algorithm SHA256).Hash.ToLowerInvariant()
 if($dllHash -ne ([string]$r.SDL2SHA256).ToLowerInvariant()){throw "SDL2 hash mismatch: $id"}
 $roms=@(Get-ChildItem (Join-Path $root 'roms') -Filter '*.nes' -File | Where-Object {(Get-FileHash $_.FullName -Algorithm SHA256).Hash.ToLowerInvariant() -eq ([string]$game[0].sha256).ToLowerInvariant()})
 if($roms.Count -ne 1){throw "Expected exactly one verified user ROM for $id; found $($roms.Count). No game started."}
 $result=[ordered]@{Id=$id;NativeSHA256=$exeHash;SDL2SHA256=$dllHash;ROM_SHA256=[string]$game[0].sha256;Status='verified-not-launched';ExitCode=$null;ProcessId=$null;Error='';GameplayVerified=$false}
 if($Probe){
  # Direct native launch with verified ROM. Do not modify or use ROM-bearing Start-Harikiri.exe.
  $psi=New-Object Diagnostics.ProcessStartInfo
  $psi.FileName=$native
  $psi.Arguments='"'+$roms[0].FullName+'"'
  $psi.WorkingDirectory=Split-Path $native -Parent
  $psi.UseShellExecute=$false
  $psi.EnvironmentVariables['NESRECOMP_NO_LAUNCHER']='1'
  try{
   $p=[Diagnostics.Process]::Start($psi)
   if($null -eq $p){throw 'Process did not start.'}
   $result.ProcessId=$p.Id
   if($p.WaitForExit($ObserveSeconds*1000)){
    $p.Refresh();$result.ExitCode=$p.ExitCode
    $result.Status=if($p.ExitCode -eq 0){'early-exit-zero'}else{'early-exit-nonzero'}
   }else{
    $result.Status='running-after-observation'
    # Leave a working game running. Do not terminate it.
   }
   $p.Dispose()
  }catch{$result.Status='launch-error';$result.Error=$_.Exception.Message}
 }
 $results.Add([pscustomobject]$result)
 Write-Host "${id}: $($result.Status)"
}
$report=Join-Path $out ('test-'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'.json')
[pscustomobject]@{Bundle=$BundleDir;ProbeRun=[bool]$Probe;ObserveSeconds=$ObserveSeconds;Results=@($results);Note='Launch survival does not establish gameplay or public redistribution rights.'}|ConvertTo-Json -Depth 7|Set-Content -LiteralPath $report -Encoding UTF8
Write-Host "Report: $report"
Write-Host 'No original game installation or ROM was modified.'
