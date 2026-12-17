# Harikiri Saisei: seven deterministic Koshien replay scenarios, native vs generic diagnostic.
# Windows PowerShell 5.1; run from HarikiriSaisei root. Preview default, -Run executes.
# Writes only under _local_inventory. Never edits ROMs, installs, source or Git.
param([switch]$Run,[int]$Frames=600,[int]$TimeoutSeconds=120,[string]$NativeInstall='C:\Games\Kyuukyoku Harikiri Koushien')
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei root.'}
if($Frames -lt 300 -or $Frames -gt 1800){throw 'Frames must be 300..1800.'}
if($TimeoutSeconds -lt 20 -or $TimeoutSeconds -gt 300){throw 'TimeoutSeconds must be 20..300.'}
$catalog=@(Get-Content (Join-Path $root 'Installer\games.json') -Raw|ConvertFrom-Json|ForEach-Object {$_})
$game=@($catalog|Where-Object {[string]$_.id -eq 'koushien'})
if($game.Count -ne 1){throw 'Expected one Koshien catalog entry.'}
$expected=([string]$game[0].sha256).ToLowerInvariant()
$roms=@(Get-ChildItem -LiteralPath (Join-Path $root 'roms') -Filter '*.nes' -File | Where-Object {(Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256).Hash.ToLowerInvariant() -eq $expected})
if($roms.Count -ne 1){throw "Expected one verified Koshien ROM; found $($roms.Count)."}
$romPath=[string]$roms[0].FullName
$native=Join-Path $NativeInstall 'harikiri_koushien.exe'
$generic=Join-Path $root '_local_builds\generic-runtime\Release\cyc_window.exe'
foreach($p in @($native,$generic)){if(-not(Test-Path -LiteralPath $p -PathType Leaf)){throw "Missing executable: $p"}}
# Confirm exact parser token map in the pinned source. Fail closed on changed revisions.
$parser=Get-Content (Join-Path (Split-Path $root -Parent) 'nesrecomp\runner\cyc\cyc_host.c') -Raw
if($parser -notmatch '\{\s*"A"\s*,\s*0x80\s*\}' -or $parser -notmatch '\{\s*"START"\s*,\s*0x10\s*\}'){
 throw 'Expected A=0x80 and START=0x10 token mapping not found. No execution.'
}
$cases=[ordered]@{
 '00-no-input'=@('0 1:-')
 '01-A-pulse'=@('0 1:-','120 1:A','123 1:-')
 '02-START-pulse'=@('0 1:-','120 1:START','123 1:-')
 '03-A-then-START'=@('0 1:-','120 1:A','123 1:-','180 1:START','183 1:-')
 '04-START-then-A'=@('0 1:-','120 1:START','123 1:-','180 1:A','183 1:-')
 '05-A-hold'=@('0 1:-','120 1:A','240 1:-')
 '06-START-hold'=@('0 1:-','120 1:START','240 1:-')
}
Write-Host 'Verified ROM, two executables, A/START token map, seven ordered schedules.' -ForegroundColor Green
$cases.GetEnumerator()|ForEach-Object {Write-Host ("{0}: {1}" -f $_.Key,($_.Value -join '; '))}
if(-not $Run){Write-Host 'Preview only. No files changed or games launched.';return}
$outRoot=Join-Path $root '_local_inventory\koshien-divergence'
New-Item -ItemType Directory -Force -Path $outRoot|Out-Null
$out=Join-Path $outRoot ('seven-replay-'+(Get-Date -Format 'yyyyMMdd-HHmmss'))
New-Item -ItemType Directory -Path $out -ErrorAction Stop|Out-Null
$results=[Collections.Generic.List[object]]::new()
foreach($entry in $cases.GetEnumerator()){
 $name=[string]$entry.Key
 $fixture=Join-Path $out ($name+'.input.txt')
 [IO.File]::WriteAllLines($fixture,[string[]]$entry.Value,[Text.UTF8Encoding]::new($false))
 $runs=[Collections.Generic.List[object]]::new()
 foreach($kind in @('native','generic')){
  $exe=if($kind -eq 'native'){$native}else{$generic}
  $hashFile=Join-Path $out ($name+'.'+$kind+'.hash.txt')
  $stdout=Join-Path $out ($name+'.'+$kind+'.stdout.txt')
  $stderr=Join-Path $out ($name+'.'+$kind+'.stderr.txt')
  $row=[ordered]@{Kind=$kind;Status='not-run';ExitCode=$null;Seconds=$null;HashFile='';Stdout=$stdout;Stderr=$stderr;Error=''}
  $psi=New-Object Diagnostics.ProcessStartInfo
  $psi.FileName=$exe
  $psi.Arguments='"'+$romPath+'" --frames '+$Frames+' --input "'+$fixture+'" --hash-out "'+$hashFile+'"'
  $psi.WorkingDirectory=Split-Path $exe -Parent;$psi.UseShellExecute=$false;$psi.CreateNoWindow=$true
  $psi.RedirectStandardOutput=$true;$psi.RedirectStandardError=$true
  $psi.EnvironmentVariables['NESRECOMP_NO_LAUNCHER']='1'
  $watch=[Diagnostics.Stopwatch]::StartNew()
  try{
   $proc=[Diagnostics.Process]::Start($psi)
   if($null -eq $proc){throw 'Process did not start.'}
   $ot=$proc.StandardOutput.ReadToEndAsync();$et=$proc.StandardError.ReadToEndAsync()
   if(-not $proc.WaitForExit($TimeoutSeconds*1000)){$row.Status='timeout';try{$proc.Kill()}catch{};$proc.WaitForExit()}
   else{$proc.Refresh();$row.ExitCode=$proc.ExitCode;$row.Status=if($proc.ExitCode -eq 0){'exit-zero'}else{'exit-nonzero'}}
   $ot.Wait(5000)|Out-Null;$et.Wait(5000)|Out-Null
   [IO.File]::WriteAllText($stdout,$ot.Result,[Text.UTF8Encoding]::new($true))
   [IO.File]::WriteAllText($stderr,$et.Result,[Text.UTF8Encoding]::new($true))
   if(Test-Path -LiteralPath $hashFile){$row.HashFile=$hashFile}
   $proc.Dispose()
  }catch{$row.Status='launch-error';$row.Error=$_.Exception.Message}
  finally{$watch.Stop();$row.Seconds=[Math]::Round($watch.Elapsed.TotalSeconds,2)}
  $runs.Add([pscustomobject]$row)
 }
 $comparison=[ordered]@{Comparable=$false;FirstDivergentLine=$null;NativeLine='';GenericLine='';Reason='Missing/nonempty hash output required.'}
 if($runs[0].HashFile -and $runs[1].HashFile){
  $left=@(Get-Content -LiteralPath $runs[0].HashFile);$right=@(Get-Content -LiteralPath $runs[1].HashFile)
  if($left.Count -gt 0 -and $right.Count -gt 0){
   $comparison.Comparable=$true;$comparison.Reason='Exact frame-hash line comparison.'
   for($i=0;$i -lt [Math]::Max($left.Count,$right.Count);$i++){
    $a=if($i -lt $left.Count){$left[$i]}else{'<missing>'}
    $b=if($i -lt $right.Count){$right[$i]}else{'<missing>'}
    if($a -cne $b){$comparison.FirstDivergentLine=$i+1;$comparison.NativeLine=$a;$comparison.GenericLine=$b;break}
   }
  }
 }
 $results.Add([pscustomobject]@{Scenario=$name;Fixture=$fixture;Runs=@($runs.ToArray());Comparison=[pscustomobject]$comparison})
 Write-Host ("{0}: native={1}, generic={2}, divergence={3}" -f $name,$runs[0].Status,$runs[1].Status,$comparison.FirstDivergentLine)
}
$report=Join-Path $out 'summary.json'
[pscustomobject]@{TimeUtc=(Get-Date).ToUniversalTime().ToString('o');ROM_SHA256=$expected;NativeSHA256=(Get-FileHash $native -Algorithm SHA256).Hash.ToLowerInvariant();GenericSHA256=(Get-FileHash $generic -Algorithm SHA256).Hash.ToLowerInvariant();Frames=$Frames;Scenarios=@($results.ToArray());Caveats=@('Frame-hash equivalence is not proof of visual gameplay progression.','The seven synthetic schedules may not reproduce the reported warp message.','Generic interpreter is a diagnostic comparator only.','No ROM, installed game, source or Git mutation.') }|ConvertTo-Json -Depth 9|Set-Content -LiteralPath $report -Encoding UTF8
Write-Host "Report: $report" -ForegroundColor Green
