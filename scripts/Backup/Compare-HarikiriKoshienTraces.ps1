# Koshien native-versus-interpreter deterministic trace comparison.
# Windows PowerShell 5.1; run from HarikiriSaisei root.
# -Run executes both runtimes sequentially in headless mode with a fixed frame count.
# Default validates paths and hashes only. Never edits game installs, ROMs or Git.
param([switch]$Run,[int]$Frames=240,[int]$TimeoutSeconds=90,[string]$NativeInstall='C:\Games\Kyuukyoku Harikiri Koushien',[string]$InputFile='')
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei root.'}
if($Frames -lt 1 -or $Frames -gt 1800){throw 'Frames must be 1..1800.'}
if($TimeoutSeconds -lt 10 -or $TimeoutSeconds -gt 300){throw 'TimeoutSeconds must be 10..300.'}
$catalog=Get-Content (Join-Path $root 'Installer\games.json') -Raw|ConvertFrom-Json
$game=@($catalog|Where-Object {[string]$_.id -eq 'koushien'})
if($game.Count -ne 1){throw 'Koshien catalog entry missing or duplicated.'}
$expected=([string]$game[0].sha256).ToLowerInvariant()
$roms=@(Get-ChildItem (Join-Path $root 'roms') -Filter '*.nes' -File|Where-Object {(Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256).Hash.ToLowerInvariant() -eq $expected})
if($roms.Count -ne 1){throw "Expected one verified Koshien ROM; found $($roms.Count)."}
$romPath=[string]$roms[0].FullName
$native=Join-Path $NativeInstall 'harikiri_koushien.exe'
$generic=Join-Path $root '_local_builds\generic-runtime\Release\cyc_window.exe'
foreach($p in @($native,$generic)){if(-not(Test-Path -LiteralPath $p -PathType Leaf)){throw "Missing executable: $p"}}
if($InputFile -and -not(Test-Path -LiteralPath $InputFile -PathType Leaf)){throw "Input file missing: $InputFile"}
$outRoot=Join-Path $root '_local_inventory\koshien-divergence'
New-Item -ItemType Directory -Force -Path $outRoot|Out-Null
$stamp=Get-Date -Format 'yyyyMMdd-HHmmss'
$out=Join-Path $outRoot "comparison-$stamp"
New-Item -ItemType Directory -Path $out -ErrorAction Stop|Out-Null
$results=[Collections.Generic.List[object]]::new()
$cases=@([pscustomobject]@{Name='native';Exe=$native},[pscustomobject]@{Name='generic';Exe=$generic})
foreach($case in $cases){
 $hash=(Get-FileHash -LiteralPath $case.Exe -Algorithm SHA256).Hash.ToLowerInvariant()
 $result=[ordered]@{Kind=$case.Name;ExeSHA256=$hash;ROM_SHA256=$expected;Status='verified-only';ExitCode=$null;Seconds=$null;HashFile='';TraceFile='';Stdout='';Stderr='';Error=''}
 if($Run){
  $hashFile=Join-Path $out ($case.Name+'.hash.txt')
  $traceFile=Join-Path $out ($case.Name+'.trace.txt')
  $stdout=Join-Path $out ($case.Name+'.stdout.txt')
  $stderr=Join-Path $out ($case.Name+'.stderr.txt')
  $arguments='"'+$romPath+'" --frames '+$Frames+' --hash-out "'+$hashFile+'"'
  if($InputFile){$arguments+=' --input "'+([IO.Path]::GetFullPath($InputFile))+'"'}
  $psi=New-Object Diagnostics.ProcessStartInfo
  $psi.FileName=$case.Exe;$psi.Arguments=$arguments;$psi.WorkingDirectory=Split-Path $case.Exe -Parent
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
   $result.Stdout=$stdout;$result.Stderr=$stderr
   if(Test-Path -LiteralPath $hashFile){$result.HashFile=$hashFile}
   $p.Dispose()
  }catch{$result.Status='launch-error';$result.Error=$_.Exception.Message}
  finally{$watch.Stop();$result.Seconds=[Math]::Round($watch.Elapsed.TotalSeconds,2)}
 }
 $results.Add([pscustomobject]$result)
 Write-Host "$($case.Name): $($result.Status)"
}
$comparison=[ordered]@{Comparable=$false;FirstDivergentLine=$null;NativeLine='';GenericLine='';Reason='Both headless hash files must exist and be nonempty.'}
if($Run -and $results.Count -eq 2 -and $results[0].HashFile -and $results[1].HashFile){
 $left=@(Get-Content -LiteralPath $results[0].HashFile)
 $right=@(Get-Content -LiteralPath $results[1].HashFile)
 if($left.Count -gt 0 -and $right.Count -gt 0){
  $comparison.Comparable=$true;$comparison.Reason='Compared frame-hash lines.'
  $max=[Math]::Max($left.Count,$right.Count)
  for($i=0;$i -lt $max;$i++){
   $a=if($i -lt $left.Count){$left[$i]}else{'<missing>'}
   $b=if($i -lt $right.Count){$right[$i]}else{'<missing>'}
   if($a -cne $b){$comparison.FirstDivergentLine=$i+1;$comparison.NativeLine=$a;$comparison.GenericLine=$b;break}
  }
 }
}
$report=Join-Path $out 'summary.json'
[pscustomobject]@{TimestampUtc=(Get-Date).ToUniversalTime().ToString('o');Frames=$Frames;InputFile=$InputFile;Results=@($results.ToArray());Comparison=$comparison;Caveats=@('No-input replay may not reproduce the reported warp screen.','Generic interpreter is a diagnostic reference, not the native release product.','Different host output formats may require normalized comparison.','No ROMs or game installs were modified.')}|ConvertTo-Json -Depth 8|Set-Content -LiteralPath $report -Encoding UTF8
Write-Host "Report: $report" -ForegroundColor Green
