# Koshien save-isolation matrix. Windows PowerShell 5.1.
# PREVIEW default. -Run executes six headless tests in isolated NEW directories.
# Does not change original ROM, saves, installations, source or Git.
param([switch]$Run,[int]$Frames=600,[int]$TimeoutSeconds=120,[string]$NativeInstall='C:\Games\Kyuukyoku Harikiri Koushien')
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei root.'}
if($Frames -lt 240 -or $Frames -gt 1800){throw 'Frames must be 240..1800.'}
if($TimeoutSeconds -lt 20 -or $TimeoutSeconds -gt 300){throw 'TimeoutSeconds must be 20..300.'}
$engine=Join-Path (Split-Path $root -Parent) 'nesrecomp\runner\cyc\cyc_host.c'
if(-not(Test-Path -LiteralPath $engine -PathType Leaf)){throw 'NESRecomp host source missing.'}
$hostText=Get-Content -LiteralPath $engine -Raw
# Verify the CLI switch is parsed by this source revision. Do not assume semantics.
if($hostText -notmatch '"--save-file"' -or $hostText -notmatch 'save_file'){
 throw 'Explicit --save-file argument not confirmed in pinned host source. No execution.'
}
$catalog=@(Get-Content (Join-Path $root 'Installer\games.json') -Raw|ConvertFrom-Json|ForEach-Object {$_})
$game=@($catalog|Where-Object {[string]$_.id -eq 'koushien'})
if($game.Count -ne 1){throw 'Expected exactly one Koshien catalog entry.'}
$expected=([string]$game[0].sha256).ToLowerInvariant()
$roms=@(Get-ChildItem -LiteralPath (Join-Path $root 'roms') -Filter '*.nes' -File | Where-Object {(Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256).Hash.ToLowerInvariant() -eq $expected})
if($roms.Count -ne 1){throw "Expected exactly one verified Koshien ROM; found $($roms.Count)."}
$romPath=[string]$roms[0].FullName
$save=Join-Path $NativeInstall 'saves\game.sav'
$native=Join-Path $NativeInstall 'harikiri_koushien.exe'
$generic=Join-Path $root '_local_builds\generic-runtime\Release\cyc_window.exe'
foreach($p in @($save,$native,$generic)){if(-not(Test-Path -LiteralPath $p -PathType Leaf)){throw "Missing: $p"}}
$saveHash=(Get-FileHash -LiteralPath $save -Algorithm SHA256).Hash.ToLowerInvariant()
$saveSize=(Get-Item -LiteralPath $save).Length
$romHash=(Get-FileHash -LiteralPath $romPath -Algorithm SHA256).Hash.ToLowerInvariant()
$nativeHash=(Get-FileHash -LiteralPath $native -Algorithm SHA256).Hash.ToLowerInvariant()
$genericHash=(Get-FileHash -LiteralPath $generic -Algorithm SHA256).Hash.ToLowerInvariant()
$cases=@('existing','fresh','initialized')
Write-Host "Verified Koshien ROM SHA256: $romHash"
Write-Host "Original save SHA256: $saveHash; bytes=$saveSize"
Write-Host "Native SHA256: $nativeHash; Generic SHA256: $genericHash"
Write-Host 'Plan: 3 isolated save states x 2 runtimes; original save is read-only.'
if(-not $Run){Write-Host 'PREVIEW ONLY. No files or games changed.';return}
$outRoot=Join-Path $root '_local_inventory\koshien-divergence\save-matrix'
New-Item -ItemType Directory -Force -Path $outRoot|Out-Null
$stamp=Get-Date -Format 'yyyyMMdd-HHmmss'
$out=Join-Path $outRoot ('matrix-'+$stamp)
New-Item -ItemType Directory -Path $out -ErrorAction Stop|Out-Null
$results=[Collections.Generic.List[object]]::new()
# Order matters: fresh first to seed isolated initialized copies, then existing, then initialized.
foreach($condition in @('fresh','existing','initialized')){
 foreach($kind in @('native','generic')){
  $exe=if($kind -eq 'native'){$native}else{$generic}
  $caseDir=Join-Path $out ($condition+'-'+$kind)
  New-Item -ItemType Directory -Path $caseDir -ErrorAction Stop|Out-Null
  $savePath=Join-Path $caseDir 'isolated.sav'
  $seed=''
  if($condition -eq 'existing'){
   Copy-Item -LiteralPath $save -Destination $savePath -ErrorAction Stop
   $seed=$saveHash
  }elseif($condition -eq 'initialized'){
   $freshDir=Join-Path $out ('fresh-'+$kind)
   $freshSave=Join-Path $freshDir 'isolated.sav'
   if(-not(Test-Path -LiteralPath $freshSave -PathType Leaf)){
    throw "Fresh $kind run produced no save. Cannot construct initialized condition without inventing data."
   }
   Copy-Item -LiteralPath $freshSave -Destination $savePath -ErrorAction Stop
   $seed=(Get-FileHash -LiteralPath $savePath -Algorithm SHA256).Hash.ToLowerInvariant()
  }
  $hashFile=Join-Path $caseDir 'frames.hash.txt'
  $stdout=Join-Path $caseDir 'stdout.txt';$stderr=Join-Path $caseDir 'stderr.txt'
  $result=[ordered]@{Condition=$condition;Runtime=$kind;Status='not-run';ExitCode=$null;Seconds=$null;InitialSaveSHA256=$seed;FinalSaveSHA256='';FinalSaveBytes=0;FrameHashFile='';Stdout=$stdout;Stderr=$stderr;Error=''}
  $psi=New-Object Diagnostics.ProcessStartInfo
  $psi.FileName=$exe
  $psi.Arguments='"'+$romPath+'" --frames '+$Frames+' --save-file "'+$savePath+'" --hash-out "'+$hashFile+'"'
  $psi.WorkingDirectory=$caseDir
  $psi.UseShellExecute=$false;$psi.CreateNoWindow=$true
  $psi.RedirectStandardOutput=$true;$psi.RedirectStandardError=$true
  $psi.EnvironmentVariables['NESRECOMP_NO_LAUNCHER']='1'
  $watch=[Diagnostics.Stopwatch]::StartNew()
  try{
   $p=[Diagnostics.Process]::Start($psi)
   if($null -eq $p){throw 'Process did not start.'}
   $ot=$p.StandardOutput.ReadToEndAsync();$et=$p.StandardError.ReadToEndAsync()
   if(-not $p.WaitForExit($TimeoutSeconds*1000)){$result.Status='timeout';try{$p.Kill()}catch{};$p.WaitForExit()}
   else{$p.Refresh();$result.ExitCode=$p.ExitCode;$result.Status=if($p.ExitCode -eq 0){'exit-zero'}else{'exit-nonzero'}}
   $ot.Wait(5000)|Out-Null;$et.Wait(5000)|Out-Null
   [IO.File]::WriteAllText($stdout,$ot.Result,[Text.UTF8Encoding]::new($true))
   [IO.File]::WriteAllText($stderr,$et.Result,[Text.UTF8Encoding]::new($true))
   if(Test-Path -LiteralPath $hashFile -PathType Leaf){$result.FrameHashFile=$hashFile}
   $p.Dispose()
  }catch{$result.Status='launch-error';$result.Error=$_.Exception.Message}
  finally{$watch.Stop();$result.Seconds=[Math]::Round($watch.Elapsed.TotalSeconds,2)}
  if(Test-Path -LiteralPath $savePath -PathType Leaf){
   $result.FinalSaveSHA256=(Get-FileHash -LiteralPath $savePath -Algorithm SHA256).Hash.ToLowerInvariant()
   $result.FinalSaveBytes=(Get-Item -LiteralPath $savePath).Length
  }
  $results.Add([pscustomobject]$result)
  Write-Host ("{0}/{1}: {2}; save bytes={3}" -f $condition,$kind,$result.Status,$result.FinalSaveBytes)
  if($result.Status -ne 'exit-zero'){
   Write-Warning 'Nonzero/failed run: stop before interpreting or generating further conditions.'
   $report=Join-Path $out 'partial-summary.json'
   [pscustomobject]@{OriginalSaveSHA256=$saveHash;OriginalROM_SHA256=$romHash;Results=@($results.ToArray());Status='PARTIAL'}|ConvertTo-Json -Depth 8|Set-Content -LiteralPath $report -Encoding UTF8
   return
  }
 }
}
$comparisons=[Collections.Generic.List[object]]::new()
foreach($condition in $cases){
 $pair=@($results|Where-Object {$_.Condition -eq $condition})
 $first=$null;$changed=0;$comparable=$false
 if($pair.Count -eq 2 -and $pair[0].FrameHashFile -and $pair[1].FrameHashFile){
  $left=@(Get-Content -LiteralPath $pair[0].FrameHashFile);$right=@(Get-Content -LiteralPath $pair[1].FrameHashFile)
  $comparable=$left.Count -gt 0 -and $right.Count -gt 0
  if($comparable){for($i=0;$i -lt [Math]::Max($left.Count,$right.Count);$i++){
   $a=if($i -lt $left.Count){$left[$i]}else{'<missing>'};$b=if($i -lt $right.Count){$right[$i]}else{'<missing>'}
   if($a -cne $b){$changed++;if($null -eq $first){$first=$i+1}}
  }}
 }
 $comparisons.Add([pscustomobject]@{Condition=$condition;Comparable=$comparable;FirstDifference=$first;ChangedLines=$changed})
}
$report=Join-Path $out 'summary.json'
[pscustomobject]@{TimestampUtc=(Get-Date).ToUniversalTime().ToString('o');ROM_SHA256=$romHash;OriginalSaveSHA256=$saveHash;OriginalSaveBytes=$saveSize;NativeSHA256=$nativeHash;GenericSHA256=$genericHash;Frames=$Frames;Runs=@($results.ToArray());Comparisons=@($comparisons.ToArray());Limitations=@('No-input headless tests may not reproduce the warp warning.','The source code must confirm whether headless --save-file actually writes persistent data.','Frame hash equality does not prove visual progression.','Reference emulator fresh-profile comparison remains a separate manual control.','Original ROM, save, installs and Git were not modified.') }|ConvertTo-Json -Depth 9|Set-Content -LiteralPath $report -Encoding UTF8
Write-Host "Report: $report" -ForegroundColor Green
Write-Host 'Original save and ROM hashes must remain unchanged; no original files were written.'
