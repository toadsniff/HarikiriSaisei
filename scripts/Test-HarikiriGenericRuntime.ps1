# Harikiri Saisei - test ONE generic cyc_window.exe against verified user ROMs.
# Windows PowerShell 5.1; run from HarikiriSaisei root.
# Default is Stadium (Mapper 80); -All tests five sequentially, waiting for each to close.
# Read-only for ROMs, engine, Git and game installations; saves only a test report.
param(
 [ValidateSet('stadium','stadium88','heisei','stadium3','koushien')][string]$GameId='stadium',
 [switch]$All,
 [switch]$VerifyOnly
)
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei root.'}
$exe=Join-Path $root '_local_builds\generic-runtime\Release\cyc_window.exe'
$catalogPath=Join-Path $root 'Installer\games.json'
$romDir=Join-Path $root 'roms'
if(-not(Test-Path -LiteralPath $exe -PathType Leaf)){throw "Generic executable not found: $exe"}
if(-not(Test-Path -LiteralPath $catalogPath -PathType Leaf)){throw 'Game catalog missing.'}
if(-not(Test-Path -LiteralPath $romDir -PathType Container)){throw 'ROM directory missing.'}
$parsed=Get-Content -LiteralPath $catalogPath -Raw | ConvertFrom-Json
$catalog=@($parsed | ForEach-Object {$_})
$ids=if($All){@('stadium','stadium88','heisei','stadium3','koushien')}else{@($GameId)}
$romIndex=@{}
foreach($file in @(Get-ChildItem -LiteralPath $romDir -Filter '*.nes' -File -ErrorAction Stop)){
 $hashObject=Get-FileHash -LiteralPath $file.FullName -Algorithm SHA256 -ErrorAction Stop
 if($null -eq $hashObject -or [string]::IsNullOrWhiteSpace([string]$hashObject.Hash)){throw "Unable to hash ROM $($file.Name)"}
 $hash=([string]$hashObject.Hash).ToLowerInvariant()
 if(-not $romIndex.ContainsKey($hash)){$romIndex[$hash]=[Collections.Generic.List[string]]::new()}
 $romIndex[$hash].Add($file.FullName)
}
$tests=[Collections.Generic.List[object]]::new()
$exeHash=(Get-FileHash -LiteralPath $exe -Algorithm SHA256).Hash.ToLowerInvariant()
foreach($id in $ids){
 $game=@($catalog | Where-Object {[string]$_.id -eq $id})
 if($game.Count -ne 1){throw "Expected one catalog entry for ${id}; found $($game.Count)"}
 $expected=([string]$game[0].sha256).ToLowerInvariant()
 if($expected -notmatch '^[a-f0-9]{64}$'){throw "Invalid SHA-256 for ${id}"}
 $paths=@(if($romIndex.ContainsKey($expected)){$romIndex[$expected].ToArray()})
 if($paths.Count -ne 1){throw "Expected one matching user ROM for ${id}; found $($paths.Count)."}
 $entry=[ordered]@{GameId=$id;Title=[string]$game[0].title;ROMVerified=$true;ROM_SHA256=$expected;GenericExeSHA256=$exeHash;Status='verified-only';ExitCode=$null;DurationSeconds=$null;GameplayVerified=$false}
 if(-not $VerifyOnly){
  $running=@(Get-Process -Name 'cyc_window' -ErrorAction SilentlyContinue)
  if($running.Count){throw "cyc_window is already running (PID $($running[0].Id)). Close it before testing ${id}."}
  Write-Host "Launching $($entry.Title). Close the game normally to continue." -ForegroundColor Cyan
  $psi=[Diagnostics.ProcessStartInfo]::new()
  $psi.FileName=$exe
  $psi.Arguments='"'+$paths[0]+'"'
  $psi.WorkingDirectory=Split-Path -Parent $exe
  $psi.UseShellExecute=$false
  $psi.EnvironmentVariables['NESRECOMP_NO_LAUNCHER']='1'
  $watch=[Diagnostics.Stopwatch]::StartNew()
  try{
   $process=[Diagnostics.Process]::Start($psi)
   if($null -eq $process){throw 'Failed to start generic runtime.'}
   $process.WaitForExit()
   $process.Refresh()
   $entry.ExitCode=$process.ExitCode
   $entry.Status=if($process.ExitCode -eq 0){'exited-zero'}else{'exited-nonzero'}
   $process.Dispose()
  }catch{$entry.Status='launch-error';$entry.Error=$_.Exception.Message}
  finally{$watch.Stop();$entry.DurationSeconds=[Math]::Round($watch.Elapsed.TotalSeconds,2)}
 }
 $tests.Add([pscustomobject]$entry)
 Write-Host ("{0}: {1}" -f $id,$entry.Status)
 if($entry.Status -eq 'launch-error'){break}
}
$out=Join-Path $root '_local_inventory\generic-runtime'
New-Item -ItemType Directory -Force -Path $out|Out-Null
$report=Join-Path $out ('interactive-test-'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'.json')
[pscustomobject]@{TimeUtc=(Get-Date).ToUniversalTime().ToString('o');GenericExecutable=$exe;Tests=@($tests.ToArray());Caveat='A zero exit code is not proof of gameplay compatibility. Record title screen, graphics, audio, controls, and overlay manually.'}|ConvertTo-Json -Depth 7|Set-Content -LiteralPath $report -Encoding UTF8
Write-Host "Report: $report" -ForegroundColor Green
Write-Host 'No ROMs, existing installations, Git commits or runtime binaries were changed.'
