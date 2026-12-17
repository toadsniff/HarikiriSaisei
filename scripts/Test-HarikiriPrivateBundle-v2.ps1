# Harikiri Saisei private runtime validation, Windows PowerShell 5.1.
# Run from project root. Default: verify all five without launching.
# -Probe -GameId stadium3: launch ONE verified game for a short observation.
# Never overwrites original game installs or ROMs; never terminates a running game.
param([switch]$Probe,[ValidateSet('stadium','stadium88','heisei','stadium3','koushien')][string]$GameId='stadium3',[int]$ObserveSeconds=12,[string]$BundleDir='')
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei root.'}
if($ObserveSeconds -lt 3 -or $ObserveSeconds -gt 45){throw 'ObserveSeconds must be between 3 and 45.'}
if(-not $BundleDir){
 $base=Join-Path $root '_local_builds\private-runtime-candidates'
 $dirs=@(Get-ChildItem -LiteralPath $base -Directory -Filter 'bundle-*' -ErrorAction Stop | Sort-Object LastWriteTime -Descending)
 if($dirs.Count -eq 0){throw 'No private bundle found.'}
 $BundleDir=$dirs[0].FullName
}
$manifestPath=Join-Path $BundleDir 'PRIVATE-MANIFEST.json'
$catalogPath=Join-Path $root 'Installer\games.json'
foreach($path in @($manifestPath,$catalogPath)){if(-not(Test-Path -LiteralPath $path -PathType Leaf)){throw "Missing: $path"}}
$manifest=Get-Content -LiteralPath $manifestPath -Raw | ConvertFrom-Json
$records=@($manifest.Games | ForEach-Object {$_})
$catalogData=Get-Content -LiteralPath $catalogPath -Raw | ConvertFrom-Json
$catalog=@($catalogData | ForEach-Object {$_})
if($records.Count -ne 5 -or $catalog.Count -ne 5){throw "Expected five records in each input (bundle=$($records.Count), catalog=$($catalog.Count))."}
$out=Join-Path $root '_local_inventory\private-runtime-tests'
New-Item -ItemType Directory -Force -Path $out | Out-Null
$results=[Collections.Generic.List[object]]::new()
$romDir=Join-Path $root 'roms'
if(-not(Test-Path -LiteralPath $romDir -PathType Container)){throw 'ROM folder missing; cannot verify user-provided ROMs.'}
# Build ROM hash index ONCE, avoiding nested pipelines and null-valued method calls.
$romIndex=@{}
$romErrors=[Collections.Generic.List[string]]::new()
foreach($candidate in @(Get-ChildItem -LiteralPath $romDir -File -Filter '*.nes' -ErrorAction Stop)){
 try {
  $hashResult=Get-FileHash -LiteralPath $candidate.FullName -Algorithm SHA256 -ErrorAction Stop
  if($null -eq $hashResult -or [string]::IsNullOrWhiteSpace([string]$hashResult.Hash)){throw 'Hash result missing.'}
  $hash=([string]$hashResult.Hash).ToLowerInvariant()
  if(-not $romIndex.ContainsKey($hash)){$romIndex[$hash]=[Collections.Generic.List[string]]::new()}
  $romIndex[$hash].Add($candidate.FullName)
 }catch{$romErrors.Add("$($candidate.Name): $($_.Exception.Message)")}
}
if($romErrors.Count){throw "Unable to hash ROM inventory: $($romErrors -join '; ')"}
foreach($r in $records){
 $id=[string]$r.Id
 $gameMatches=@($catalog | Where-Object {[string]$_.id -eq $id})
 if($gameMatches.Count -ne 1){throw "Catalog entry mismatch for $id"}
 $expected=([string]$gameMatches[0].sha256).Trim().ToLowerInvariant()
 if($expected -notmatch '^[a-f0-9]{64}$'){throw "Invalid expected ROM SHA-256 for $id"}
 $romPaths=if($romIndex.ContainsKey($expected)){@($romIndex[$expected].ToArray())}else{@()}
 $native=Join-Path (Join-Path $BundleDir $id) ([string]$r.Executable)
 $dll=Join-Path (Join-Path $BundleDir $id) 'SDL2.dll'
 if(-not(Test-Path -LiteralPath $native -PathType Leaf) -or -not(Test-Path -LiteralPath $dll -PathType Leaf)){throw "Missing native runtime for $id"}
 $exeHash=([string](Get-FileHash -LiteralPath $native -Algorithm SHA256 -ErrorAction Stop).Hash).ToLowerInvariant()
 $dllHash=([string](Get-FileHash -LiteralPath $dll -Algorithm SHA256 -ErrorAction Stop).Hash).ToLowerInvariant()
 if($exeHash -ne ([string]$r.SHA256).ToLowerInvariant()){throw "Native hash mismatch for $id"}
 if($dllHash -ne ([string]$r.SDL2SHA256).ToLowerInvariant()){throw "SDL2 hash mismatch for $id"}
 $result=[ordered]@{Id=$id;NativeSHA256=$exeHash;SDL2SHA256=$dllHash;ROM_SHA256=$expected;MatchingROMs=$romPaths.Count;Status='verified-not-launched';ExitCode=$null;ProcessId=$null;Error='';GameplayVerified=$false}
 if($romPaths.Count -ne 1){$result.Status='rom-match-unavailable'}
 if($Probe -and $id -eq $GameId){
  if($romPaths.Count -ne 1){throw "Cannot probe ${id}: expected exactly one matching ROM; found $($romPaths.Count)."}
  # Avoid launching another copy when this native game is already running.
  $exeName=[IO.Path]::GetFileName($native)
  $running=@(Get-Process -Name ([IO.Path]::GetFileNameWithoutExtension($exeName)) -ErrorAction SilentlyContinue)
  if($running.Count){throw "$exeName already running (PID $($running[0].Id)). Close it before probing."}
  $psi=[Diagnostics.ProcessStartInfo]::new()
  $psi.FileName=$native
  $psi.Arguments='"'+$romPaths[0]+'"'
  $psi.WorkingDirectory=Split-Path -Parent $native
  $psi.UseShellExecute=$false
  $psi.EnvironmentVariables['NESRECOMP_NO_LAUNCHER']='1'
  try {
   $process=[Diagnostics.Process]::Start($psi)
   if($null -eq $process){throw 'Process did not start.'}
   $result.ProcessId=$process.Id
   if($process.WaitForExit($ObserveSeconds*1000)){
    $process.Refresh();$result.ExitCode=$process.ExitCode
    $result.Status=if($process.ExitCode -eq 0){'early-exit-zero'}else{'early-exit-nonzero'}
   }else{$result.Status='running-after-observation'}
   $process.Dispose()
  }catch{$result.Status='launch-error';$result.Error=$_.Exception.Message}
 }
 $results.Add([pscustomobject]$result)
 Write-Host ("{0}: {1} (ROM matches: {2})" -f $id,$result.Status,$romPaths.Count)
}
$report=Join-Path $out ('test-'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'.json')
[pscustomobject]@{Bundle=$BundleDir;ProbeRun=[bool]$Probe;GameId=if($Probe){$GameId}else{''};ObserveSeconds=$ObserveSeconds;Results=@($results.ToArray());Note='Startup survival is not proof of gameplay or public redistribution rights.'}|ConvertTo-Json -Depth 7|Set-Content -LiteralPath $report -Encoding UTF8
Write-Host "Report: $report"
Write-Host 'No original installation or ROM files were modified.'
