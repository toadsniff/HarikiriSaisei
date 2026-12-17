# Harikiri Saisei - PRIVATE Koshien installer experiment.
# Windows PowerShell 5.1; run from HarikiriSaisei root.
# Preview default; -Apply backs up installer, stages exact user-supplied save locally,
# and adds Koshien-only pre-completion hook. No Git staging/commit/public packaging.
param([switch]$Apply,[switch]$Rollback)
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei root.'}
$installer=Join-Path $root 'Installer\Install-HarikiriSaisei.ps1'
$sample=Join-Path $root 'game.sav.txt'
$stage=Join-Path $root '_local_inventory\koshien-divergence\installer-private-candidate'
$staged=Join-Path $stage 'game.sav.template.bin'
$backupDir=Join-Path $root '_local_builds\patch_backups'
$marker='HARIKIRI_KOSHIEN_PRIVATE_SAVE_TEST_V1'
$expected='e375e34eba8891301418c416aec1ae0b32feaf9c8d4ccbcc0ced9f02d7d45d1c'
if(-not(Test-Path -LiteralPath $installer -PathType Leaf)){throw 'Installer source missing.'}
if($Rollback){
 $prior=@(Get-ChildItem -LiteralPath $backupDir -File -Filter 'Install-HarikiriSaisei.pre-koshien-private-save-*.ps1' -ErrorAction SilentlyContinue|Sort-Object LastWriteTime -Descending)
 if(-not $prior.Count){throw 'No Koshien private-test backup found.'}
 Write-Host "Rollback source: $($prior[0].FullName)"
 if($Apply){
  $current=Get-Content -LiteralPath $installer -Raw
  if(-not $current.Contains($marker)){throw 'Private-test marker missing; refusing overwrite.'}
  Copy-Item -LiteralPath $installer -Destination (Join-Path $backupDir ('Install-HarikiriSaisei.before-koshien-rollback-'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'.ps1'))
  Copy-Item -LiteralPath $prior[0].FullName -Destination $installer -Force
  Write-Host 'Original installer source restored. Private sample retained for inspection.' -ForegroundColor Green
 }
 return
}
if(-not(Test-Path -LiteralPath $sample -PathType Leaf)){throw 'Place the uploaded game.sav.txt in project root.'}
$hash=(Get-FileHash -LiteralPath $sample -Algorithm SHA256).Hash.ToLowerInvariant()
if($hash -ne $expected -or (Get-Item -LiteralPath $sample).Length -ne 5120){throw 'Candidate does not match exact uploaded 5120-byte file.'}
$s=Get-Content -LiteralPath $installer -Raw
if($s.Contains($marker)){Write-Host 'Private Koshien hook already present.';return}
foreach($needle in @('Invoke-CMake','Build-PortableLauncher.ps1','$script:selected','$target')){
 if(-not $s.Contains($needle)){throw "Unexpected installer revision: missing $needle"}
}
$anchor='$doneMessage.Text=([string]$script:selected.title)'
if(([regex]::Matches($s,[regex]::Escape($anchor))).Count -ne 1){throw 'Unique pre-completion anchor missing. No changes.'}
$hook=@'
  # HARIKIRI_KOSHIEN_PRIVATE_SAVE_TEST_V1
  # LOCAL EXPERIMENT ONLY. Candidate was previously observed to FAIL first boot.
  if ([string]$script:selected.id -eq 'koushien') {
      $candidate = Join-Path $script:root '_local_inventory\koshien-divergence\installer-private-candidate\game.sav.template.bin'
      $expectedCandidateHash = 'e375e34eba8891301418c416aec1ae0b32feaf9c8d4ccbcc0ced9f02d7d45d1c'
      if (-not (Test-Path -LiteralPath $candidate -PathType Leaf)) { throw 'Private Koshien candidate missing; installation not complete.' }
      if ((Get-Item -LiteralPath $candidate).Length -ne 5120 -or
          (Get-FileHash -LiteralPath $candidate -Algorithm SHA256).Hash.ToLowerInvariant() -ne $expectedCandidateHash) {
          throw 'Private Koshien candidate failed integrity verification.'
      }
      $saveFolder = Join-Path $target 'saves'
      $savePath = Join-Path $saveFolder 'game.sav'
      if (-not (Test-Path -LiteralPath $savePath -PathType Leaf)) {
          if (-not (Test-Path -LiteralPath $saveFolder -PathType Container)) {
              New-Item -ItemType Directory -Path $saveFolder -ErrorAction Stop | Out-Null
          }
          $inputStream = [IO.File]::OpenRead($candidate)
          try {
              $outputStream = [IO.File]::Open($savePath,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
              try { $inputStream.CopyTo($outputStream) } finally { $outputStream.Dispose() }
          } finally { $inputStream.Dispose() }
          if ((Get-FileHash -LiteralPath $savePath -Algorithm SHA256).Hash.ToLowerInvariant() -ne $expectedCandidateHash) {
              throw 'Private Koshien installed save hash mismatch.'
          }
      }
      Write-Host 'PRIVATE TEST: Koshien canonical saves\game.sav present.'
  }
'@
$updated=$s.Replace($anchor,$hook+"`r`n  "+$anchor)
$tokens=$null;$errors=$null
[Management.Automation.Language.Parser]::ParseInput($updated,[ref]$tokens,[ref]$errors)|Out-Null
if($errors.Count){throw "Installer parse error: $($errors[0].Message)"}
Write-Host 'PREVIEW PASS: native build retained; Koshien-only save hook before completion; existing save protected.' -ForegroundColor Green
Write-Warning 'This exact save previously FAILED first-launch progression. This is a diagnostic installer test, NOT a validated v1 fix.'
if(-not $Apply){Write-Host 'No files changed.';return}
New-Item -ItemType Directory -Force -Path $stage|Out-Null
if(Test-Path -LiteralPath $staged -PathType Leaf){
 if((Get-FileHash -LiteralPath $staged -Algorithm SHA256).Hash.ToLowerInvariant() -ne $expected){throw 'Different staged candidate exists. Refusing overwrite.'}
}else{Copy-Item -LiteralPath $sample -Destination $staged -ErrorAction Stop}
New-Item -ItemType Directory -Force -Path $backupDir|Out-Null
$backup=Join-Path $backupDir ('Install-HarikiriSaisei.pre-koshien-private-save-'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'.ps1')
Copy-Item -LiteralPath $installer -Destination $backup -ErrorAction Stop
try{[IO.File]::WriteAllText($installer,$updated,[Text.UTF8Encoding]::new($true))}
catch{Copy-Item -LiteralPath $backup -Destination $installer -Force;throw}
Write-Host "PRIVATE hook installed. Backup: $backup" -ForegroundColor Green
Write-Host "Staged candidate: $staged"
Write-Host 'Test ONLY in a new empty installation folder. Do not commit or publish.'
