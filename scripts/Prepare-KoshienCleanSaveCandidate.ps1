# Koshien native recompilation: prepare a locally generated blank-save candidate.
# Windows PowerShell 5.1. Run from HarikiriSaisei root.
# Preview default. -Stage creates private candidate only, never installs or commits.
param([switch]$Stage,[string]$RecoveryRun='')
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei root.'}
$base=Join-Path $root '_local_inventory\koshien-divergence\recovery-persistence'
if(-not $RecoveryRun){
 $dirs=@(Get-ChildItem -LiteralPath $base -Directory -Filter 'run-*' -ErrorAction Stop | Sort-Object Name -Descending)
 if(-not $dirs.Count){throw 'No recovery-persistence run found.'}
 $RecoveryRun=$dirs[0].FullName
}
$report=Join-Path $RecoveryRun 'result.json'
$save=Join-Path $RecoveryRun 'isolated.sav'
foreach($p in @($report,$save)){if(-not(Test-Path -LiteralPath $p -PathType Leaf)){throw "Missing: $p"}}
$data=Get-Content -LiteralPath $report -Raw|ConvertFrom-Json
$runs=@($data.Runs)
if($runs.Count -ne 2 -or $runs[0].Verdict -ne 'FAIL' -or $runs[1].Verdict -ne 'PASS'){
 throw 'Expected documented isolated first-boot FAIL and second-boot PASS. No staging.'
}
$hash=(Get-FileHash -LiteralPath $save -Algorithm SHA256).Hash.ToLowerInvariant()
if((Get-Item -LiteralPath $save).Length -ne 5120){throw 'Candidate is not 5,120 bytes.'}
if($hash -ne ([string]$runs[1].FinalSaveSHA256).ToLowerInvariant()){throw 'Candidate hash differs from passing second-boot report.'}
if($hash -ne ([string]$runs[0].FinalSaveSHA256).ToLowerInvariant()){throw 'First-boot output and second-boot save are not identical.'}
$expectedRom='fa8d4c5f4a9064851ad1526427d32a0c709a6df57011e9317d2a582d1fa7d761'
if(([string]$data.ROM_SHA256).ToLowerInvariant() -ne $expectedRom){throw 'Recovery report ROM hash differs from verified Koshien revision.'}
$catalog=Get-Content -LiteralPath (Join-Path $root 'Installer\games.json') -Raw|ConvertFrom-Json
$game=@($catalog|Where-Object {[string]$_.id -eq 'koushien'})
if($game.Count -ne 1 -or ([string]$game[0].sha256).ToLowerInvariant() -ne $expectedRom){throw 'Catalog revision mismatch.'}
Write-Host "Verified locally generated candidate: $save" -ForegroundColor Green
Write-Host "SHA256: $hash"
Write-Host 'Evidence: isolated first boot FAIL, second boot PASS, unchanged save hash.'
Write-Host 'Still requires confirmation that it contains no personal tournament progress.' -ForegroundColor Yellow
if(-not $Stage){Write-Host 'PREVIEW ONLY. No files copied.';return}
$out=Join-Path $root '_local_inventory\koshien-divergence\initializer-candidate'
New-Item -ItemType Directory -Force -Path $out|Out-Null
$target=Join-Path $out 'koshien-clean-candidate.sav'
if(Test-Path -LiteralPath $target -PathType Leaf){throw 'Candidate already staged; refusing overwrite.'}
Copy-Item -LiteralPath $save -Destination $target -ErrorAction Stop
if((Get-FileHash -LiteralPath $target -Algorithm SHA256).Hash.ToLowerInvariant() -ne $hash){throw 'Staged candidate hash mismatch.'}
$manifest=Join-Path $out 'candidate-evidence.json'
[pscustomobject]@{GameId='koushien';ROM_SHA256=$expectedRom;CandidateSHA256=$hash;Bytes=5120;SourceRecoveryReport=$report;SourceSave=$save;FirstBoot='FAIL';SecondBoot='PASS';CleanTournamentConfirmed=$false;InstallerEnabled=$false;PublicRedistributionCleared=$false;Status='PRIVATE VALIDATION CANDIDATE'}|ConvertTo-Json -Depth 5|Set-Content -LiteralPath $manifest -Encoding UTF8
Write-Host "Staged privately: $target" -ForegroundColor Green
Write-Host "Evidence: $manifest"
Write-Host 'No installer or Git changes. Do not publish this save.'
