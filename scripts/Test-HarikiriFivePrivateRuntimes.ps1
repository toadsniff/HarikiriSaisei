# Harikiri Saisei private five-game runtime test (Windows PowerShell 5.1)
# Read-only for ROMs, installed games and private bundles. Writes test logs under _local_inventory.
# One native game at a time. Uses NESRecomp's documented headless --frames / --hash-out interface.
# Run from HarikiriSaisei root. Default -VerifyOnly. Use -Run for sequential headless tests.
param([switch]$Run,[int]$Frames=120,[int]$TimeoutSeconds=45,[string]$BundleDir='')
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei root.'}
if($Frames -lt 1 -or $Frames -gt 1800){throw 'Frames must be between 1 and 1800.'}
if($TimeoutSeconds -lt 10 -or $TimeoutSeconds -gt 180){throw 'TimeoutSeconds must be between 10 and 180.'}
$base=Join-Path $root '_local_builds\private-runtime-candidates'
if(-not $BundleDir){
 $dirs=@(Get-ChildItem -LiteralPath $base -Directory -Filter 'complete-private-*' -ErrorAction Stop|Sort-Object LastWriteTime -Descending)
 if($dirs.Count -ne 1 -and $dirs.Count -gt 1){Write-Host "Using latest of $($dirs.Count) private complete bundles."}
 if($dirs.Count -eq 0){throw 'No complete-private-* bundle directory found.'}
 $BundleDir=$dirs[0].FullName
}
$manifestPath=Join-Path $BundleDir 'PRIVATE-COMPLETE-MANIFEST.json'
$catalogPath=Join-Path $root 'Installer\games.json'
foreach($f in @($manifestPath,$catalogPath)){if(-not(Test-Path -LiteralPath $f -PathType Leaf)){throw "Missing: $f"}}
$manifest=Get-Content -LiteralPath $manifestPath -Raw|ConvertFrom-Json
$games=@($manifest.Games|ForEach-Object {$_})
$catalog=@((Get-Content -LiteralPath $catalogPath -Raw|ConvertFrom-Json)|ForEach-Object {$_})
$ids=@('stadium','stadium88','heisei','stadium3','koushien')
if($games.Count -ne 5 -or $catalog.Count -ne 5){throw 'Expected exactly five bundle and catalog entries.'}
$outRoot=Join-Path $root '_local_inventory\private-runtime-tests'
New-Item -ItemType Directory -Force -Path $outRoot|Out-Null
$stamp=Get-Date -Format 'yyyyMMdd-HHmmss'
$out=Join-Path $outRoot ('five-headless-'+$stamp)
New-Item -ItemType Directory -Path $out -ErrorAction Stop|Out-Null
$romDir=Join-Path $root 'roms'
if(-not(Test-Path -LiteralPath $romDir -PathType Container)){throw 'ROM folder missing.'}
$romIndex=@{}
foreach($rom in @(Get-ChildItem -LiteralPath $romDir -File -Filter '*.nes')){
 $hashResult=Get-FileHash -LiteralPath $rom.FullName -Algorithm SHA256 -ErrorAction Stop
 if(-not $hashResult -or [string]::IsNullOrWhiteSpace([string]$hashResult.Hash)){throw "Could not hash $($rom.Name)"}
 $key=([string]$hashResult.Hash).ToLowerInvariant()
 if(-not $romIndex.ContainsKey($key)){$romIndex[$key]=[Collections.Generic.List[string]]::new()}
 $romIndex[$key].Add($rom.FullName)
}
$results=[Collections.Generic.List[object]]::new()
foreach($id in $ids){
 $game=@($games|Where-Object {[string]$_.Id -eq $id})
 $profile=@($catalog|Where-Object {[string]$_.id -eq $id})
 if($game.Count -ne 1 -or $profile.Count -ne 1){throw "Missing/duplicate game profile: $id"}
 $record=$game[0]
 $expectedRom=([string]$profile[0].sha256).ToLowerInvariant()
 $matching=if($romIndex.ContainsKey($expectedRom)){@($romIndex[$expectedRom].ToArray())}else{@()}
 $files=@($record.Files|ForEach-Object {$_})
 $gameDir=Join-Path $BundleDir $id
 foreach($f in $files){
  $path=Join-Path $gameDir ([string]$f.Name)
  if(-not(Test-Path -LiteralPath $path -PathType Leaf)){throw "Missing file $id/$($f.Name)"}
  $actual=(Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash.ToLowerInvariant()
  if($actual -ne ([string]$f.SHA256).ToLowerInvariant()){throw "Hash mismatch $id/$($f.Name)"}
 }
 $native=Join-Path $gameDir ("harikiri_$id.exe")
 if(-not(Test-Path -LiteralPath $native)){throw "Native EXE missing for $id"}
 $result=[ordered]@{Id=$id;FilesVerified=$files.Count;MatchingROMs=$matching.Count;Status='verified-not-run';ExitCode=$null;DurationSeconds=$null;FrameHashFile='';Stdout='';Stderr='';Error='';GameplayVerified=$false}
 if($matching.Count -ne 1){$result.Status='rom-match-blocked'}
 elseif($Run){
  $already=@(Get-Process -Name ("harikiri_$id") -ErrorAction SilentlyContinue)
  if($already.Count){$result.Status='already-running-blocked'}
  else{
   $hashFile=Join-Path $out ("$id-frames.hash")
   $stdout=Join-Path $out ("$id.stdout.txt")
   $stderr=Join-Path $out ("$id.stderr.txt")
   $psi=New-Object Diagnostics.ProcessStartInfo
   $psi.FileName=$native
   $psi.Arguments='"'+$matching[0]+'" --frames '+$Frames+' --hash-out "'+$hashFile+'"'
   $psi.WorkingDirectory=$gameDir
   $psi.UseShellExecute=$false;$psi.CreateNoWindow=$true
   $psi.RedirectStandardOutput=$true;$psi.RedirectStandardError=$true
   $psi.EnvironmentVariables['NESRECOMP_NO_LAUNCHER']='1'
   $watch=[Diagnostics.Stopwatch]::StartNew()
   try{
    $p=[Diagnostics.Process]::Start($psi)
    if($null -eq $p){throw 'Process did not start.'}
    $outTask=$p.StandardOutput.ReadToEndAsync()
    $errTask=$p.StandardError.ReadToEndAsync()
    if(-not $p.WaitForExit($TimeoutSeconds*1000)){
     $result.Status='timeout';try{$p.Kill()}catch{};$p.WaitForExit()
    }else{
     $p.Refresh();$result.ExitCode=$p.ExitCode
     $result.Status=if($p.ExitCode -eq 0){'exit-zero'}else{'exit-nonzero'}
    }
    $outTask.Wait(5000)|Out-Null;$errTask.Wait(5000)|Out-Null
    [IO.File]::WriteAllText($stdout,$outTask.Result,[Text.UTF8Encoding]::new($true))
    [IO.File]::WriteAllText($stderr,$errTask.Result,[Text.UTF8Encoding]::new($true))
    $result.Stdout=$stdout;$result.Stderr=$stderr
    if(Test-Path -LiteralPath $hashFile){$result.FrameHashFile=$hashFile}
    $p.Dispose()
   }catch{$result.Status='launch-error';$result.Error=$_.Exception.Message}
   finally{$watch.Stop();$result.DurationSeconds=[Math]::Round($watch.Elapsed.TotalSeconds,2)}
  }
 }
 $results.Add([pscustomobject]$result)
 Write-Host ("{0}: {1} | verified files={2} | ROM matches={3}" -f $id,$result.Status,$files.Count,$matching.Count)
}
$report=Join-Path $out 'summary.json'
[pscustomobject]@{BundleDir=$BundleDir;Run=[bool]$Run;Frames=$Frames;TimeoutSeconds=$TimeoutSeconds;Results=@($results.ToArray());Caveats=@('Headless exit-zero is not gameplay verification.','ROMs and native binaries remain private.','A timed-out child process is terminated to prevent runaway background game/audio.','No public redistribution rights have been established.')}|ConvertTo-Json -Depth 8|Set-Content -LiteralPath $report -Encoding UTF8
Write-Host "Report: $report" -ForegroundColor Green
