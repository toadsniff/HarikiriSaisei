# Koshien exact uploaded 5120-byte save candidate: isolated native visual validation.
# Run from HarikiriSaisei root. Preview default. -Run creates a new private test directory.
# Does not change existing installed game, ROM, saves or Git.
param([switch]$Run,[string]$NativeInstall='C:\Games\Kyuukyoku Harikiri Koushien')
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei root.'}
$sample=Join-Path $root 'game.sav.txt'
if(-not(Test-Path -LiteralPath $sample -PathType Leaf)){throw 'Place uploaded game.sav.txt in project root.'}
$sampleHash=(Get-FileHash -LiteralPath $sample -Algorithm SHA256).Hash.ToLowerInvariant()
$expected='e375e34eba8891301418c416aec1ae0b32feaf9c8d4ccbcc0ced9f02d7d45d1c'
if($sampleHash -ne $expected -or (Get-Item -LiteralPath $sample).Length -ne 5120){throw 'Uploaded candidate differs from inspected file.'}
$exe=Join-Path $NativeInstall 'harikiri_koushien.exe'
if(-not(Test-Path -LiteralPath $exe -PathType Leaf)){throw 'Native Koshien EXE missing.'}
$catalog=Get-Content -LiteralPath (Join-Path $root 'Installer\games.json') -Raw|ConvertFrom-Json
$game=@($catalog|Where-Object {[string]$_.id -eq 'koushien'})
if($game.Count -ne 1){throw 'Koshien catalog entry missing.'}
$roms=@(Get-ChildItem -LiteralPath (Join-Path $root 'roms') -File -Filter '*.nes'|Where-Object {(Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256).Hash -eq $game[0].sha256})
if($roms.Count -ne 1){throw 'Expected exactly one verified Koshien ROM.'}
Write-Host "Verified candidate: $sampleHash (5120 bytes)"
Write-Host 'Test: install candidate as saves\game.sav in an isolated native game folder; boot twice.'
if(-not $Run){Write-Host 'PREVIEW ONLY. No files changed.';return}
$outRoot=Join-Path $root '_local_inventory\koshien-divergence\exact-save-validation'
New-Item -ItemType Directory -Force -Path $outRoot|Out-Null
$out=Join-Path $outRoot ('run-'+(Get-Date -Format 'yyyyMMdd-HHmmss'))
New-Item -ItemType Directory -Path $out -ErrorAction Stop|Out-Null
$files=@(Get-ChildItem -LiteralPath $NativeInstall -File|Where-Object {$_.Name -eq 'harikiri_koushien.exe' -or $_.Extension -ieq '.dll'})
foreach($f in $files){Copy-Item -LiteralPath $f.FullName -Destination (Join-Path $out $f.Name) -ErrorAction Stop}
$saveDir=Join-Path $out 'saves';New-Item -ItemType Directory -Path $saveDir|Out-Null
$save=Join-Path $saveDir 'game.sav'
Copy-Item -LiteralPath $sample -Destination $save -ErrorAction Stop
if((Get-FileHash -LiteralPath $save -Algorithm SHA256).Hash.ToLowerInvariant() -ne $expected){throw 'Installed test save hash mismatch.'}
$results=[Collections.Generic.List[object]]::new()
foreach($boot in 1..2){
 $before=(Get-FileHash -LiteralPath $save -Algorithm SHA256).Hash.ToLowerInvariant()
 $psi=New-Object Diagnostics.ProcessStartInfo
 $psi.FileName=Join-Path $out 'harikiri_koushien.exe'
 $psi.Arguments='"'+$roms[0].FullName+'" --save-file "'+$save+'"'
 $psi.WorkingDirectory=$out;$psi.UseShellExecute=$false
 $psi.EnvironmentVariables['NESRECOMP_NO_LAUNCHER']='1'
 Write-Host "Boot ${boot}: verify Start advances to expected screen, then close game normally." -ForegroundColor Cyan
 $proc=[Diagnostics.Process]::Start($psi)
 if($null -eq $proc){throw 'Game failed to start.'}
 $proc.WaitForExit();$proc.Refresh();$exit=$proc.ExitCode;$proc.Dispose()
 $answer=(Read-Host 'P=progressed and responsive, F=warp/stall, I=inconclusive').Trim().ToUpperInvariant()
 $verdict=if($answer -eq 'P'){'PASS'}elseif($answer -eq 'F'){'FAIL'}else{'INCONCLUSIVE'}
 $after=(Get-FileHash -LiteralPath $save -Algorithm SHA256).Hash.ToLowerInvariant()
 $results.Add([pscustomobject]@{Boot=$boot;Verdict=$verdict;ExitCode=$exit;InitialSaveSHA256=$before;FinalSaveSHA256=$after})
 if($verdict -ne 'PASS'){break}
}
$report=Join-Path $out 'result.json'
[pscustomobject]@{CandidateSHA256=$expected;InstalledName='saves\game.sav';Results=@($results.ToArray());Status='HUMAN VISUAL VALIDATION; no installer integration'}|ConvertTo-Json -Depth 6|Set-Content -LiteralPath $report -Encoding UTF8
Write-Host "Report: $report" -ForegroundColor Green

