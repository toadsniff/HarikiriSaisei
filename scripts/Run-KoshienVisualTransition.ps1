# Harikiri Saisei - isolated, interactive Koshien screen-transition acceptance test.
# Windows PowerShell 5.1. Preview by default. -Run creates private test copies and launches
# the NATIVE recompilation only, one condition at a time. Original saves/installs untouched.
param([switch]$Run,[string]$NativeInstall='C:\Games\Kyuukyoku Harikiri Koushien',[string]$MatrixFolder='')
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei root.'}
$catalog=@(Get-Content -LiteralPath (Join-Path $root 'Installer\games.json') -Raw|ConvertFrom-Json|ForEach-Object {$_})
$entry=@($catalog|Where-Object {[string]$_.id -eq 'koushien'})
if($entry.Count -ne 1){throw 'Exactly one Koshien catalog entry required.'}
$expected=([string]$entry[0].sha256).ToLowerInvariant()
$roms=@(Get-ChildItem -LiteralPath (Join-Path $root 'roms') -Filter '*.nes' -File | Where-Object {(Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256).Hash.ToLowerInvariant() -eq $expected})
if($roms.Count -ne 1){throw "Expected exactly one verified Koshien ROM; found $($roms.Count)."}
$rom=[string]$roms[0].FullName
$native=Join-Path $NativeInstall 'harikiri_koushien.exe'
$existing=Join-Path $NativeInstall 'saves\game.sav'
foreach($p in @($native,$existing)){if(-not(Test-Path -LiteralPath $p -PathType Leaf)){throw "Missing: $p"}}
$base=Join-Path $root '_local_inventory\koshien-divergence\save-matrix'
if(-not $MatrixFolder){
 $dirs=@(Get-ChildItem -LiteralPath $base -Directory -Filter 'matrix-*' -ErrorAction Stop|Sort-Object Name -Descending)
 if(-not $dirs.Count){throw 'No prior save matrix found.'}
 $MatrixFolder=$dirs[0].FullName
}
$fresh=Join-Path $MatrixFolder 'fresh-native\isolated.sav'
if(-not(Test-Path -LiteralPath $fresh -PathType Leaf)){throw 'Fresh initialized save missing.'}
$sourceHash=(Get-FileHash -LiteralPath $existing -Algorithm SHA256).Hash.ToLowerInvariant()
$exeHash=(Get-FileHash -LiteralPath $native -Algorithm SHA256).Hash.ToLowerInvariant()
$runtimeFiles=@(Get-ChildItem -LiteralPath $NativeInstall -File | Where-Object {$_.Name -eq 'harikiri_koushien.exe' -or $_.Extension -ieq '.dll'})
if(-not @($runtimeFiles|Where-Object {$_.Name -eq 'harikiri_koushien.exe'}).Count){throw 'Native EXE not found in payload selection.'}
Write-Host "Verified ROM: $expected"
Write-Host "Native executable: $exeHash"
Write-Host "Original save: $sourceHash"
Write-Host "Native executable and DLLs to copy into isolated test dirs: $($runtimeFiles.Count)"
Write-Host 'Conditions: existing-save copy, no-save, freshly initialized save copy.'
Write-Host 'Manual PASS requires expected post-Start screen AND subsequent responsiveness; warp screen stalled = FAIL.'
if(-not $Run){Write-Host 'PREVIEW ONLY. No files copied, no game launched.';return}
$outRoot=Join-Path $root '_local_inventory\koshien-divergence\visual-transition'
New-Item -ItemType Directory -Force -Path $outRoot|Out-Null
$out=Join-Path $outRoot ('run-'+(Get-Date -Format 'yyyyMMdd-HHmmss'))
New-Item -ItemType Directory -Path $out -ErrorAction Stop|Out-Null
$results=[Collections.Generic.List[object]]::new()
foreach($condition in @('existing','fresh-no-save','initialized')){
 $dir=Join-Path $out $condition
 New-Item -ItemType Directory -Path $dir -ErrorAction Stop|Out-Null
 foreach($f in $runtimeFiles){Copy-Item -LiteralPath $f.FullName -Destination (Join-Path $dir $f.Name) -ErrorAction Stop}
 $save=Join-Path $dir 'isolated.sav'
 if($condition -eq 'existing'){Copy-Item -LiteralPath $existing -Destination $save -ErrorAction Stop}
 if($condition -eq 'initialized'){Copy-Item -LiteralPath $fresh -Destination $save -ErrorAction Stop}
 $initial=if(Test-Path -LiteralPath $save){(Get-FileHash -LiteralPath $save -Algorithm SHA256).Hash.ToLowerInvariant()}else{''}
 $exe=Join-Path $dir 'harikiri_koushien.exe'
 $psi=New-Object Diagnostics.ProcessStartInfo
 $psi.FileName=$exe
 $psi.Arguments='"'+$rom+'" --save-file "'+$save+'"'
 $psi.WorkingDirectory=$dir;$psi.UseShellExecute=$false
 $psi.EnvironmentVariables['NESRECOMP_NO_LAUNCHER']='1'
 Write-Host "`n=== $condition ===" -ForegroundColor Cyan
 Write-Host 'Observe opening screen. Press the mapped Start key. Check expected next screen and one more response.'
 Write-Host 'Close the game normally when finished; do not modify files in the test folder.'
 $status='not-launched';$exitCode=$null;$errorText=''
 try{
  $p=[Diagnostics.Process]::Start($psi)
  if($null -eq $p){throw 'Process did not start.'}
  $p.WaitForExit();$p.Refresh();$exitCode=$p.ExitCode;$status='exited';$p.Dispose()
 }catch{$status='launch-error';$errorText=$_.Exception.Message}
 $answer='INCONCLUSIVE'
 if($status -eq 'exited'){
  $raw=(Read-Host 'Result: P=expected next screen AND responsive; F=warp/stall; I=inconclusive').Trim().ToUpperInvariant()
  if($raw -eq 'P'){$answer='PASS'}elseif($raw -eq 'F'){$answer='FAIL'}
 }
 $note=Read-Host 'Optional short observation (or Enter)'
 $final=if(Test-Path -LiteralPath $save){(Get-FileHash -LiteralPath $save -Algorithm SHA256).Hash.ToLowerInvariant()}else{''}
 $results.Add([pscustomobject]@{Condition=$condition;InitialSaveSHA256=$initial;FinalSaveSHA256=$final;ExitCode=$exitCode;ProcessStatus=$status;Verdict=$answer;Observation=$note;Error=$errorText})
 Write-Host "$condition -> $answer"
}
$report=Join-Path $out 'visual-results.json'
[pscustomobject]@{TimeUtc=(Get-Date).ToUniversalTime().ToString('o');ROM_SHA256=$expected;NativeSHA256=$exeHash;OriginalSaveSHA256=$sourceHash;Results=@($results.ToArray());Evidence='Human-observed screen transition; not automatically verified video capture';Note='Original installed save and game were not written; separate copies used.'}|ConvertTo-Json -Depth 7|Set-Content -LiteralPath $report -Encoding UTF8
Write-Host "Report: $report" -ForegroundColor Green
if((Get-FileHash -LiteralPath $existing -Algorithm SHA256).Hash.ToLowerInvariant() -ne $sourceHash){Write-Warning 'Original save hash changed during experiment. Investigate external processes.'}
