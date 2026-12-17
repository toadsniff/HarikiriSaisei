# Harikiri Saisei - reconstruct three ROM-free Koshien save tests from a known-working installation.
# Windows PowerShell 5.1. Preview by default. -Stage creates NEW isolated directories.
# Does not change existing installations, ROMs, saves, source, Git, or Defender settings.
param(
 [string]$WorkingInstall='C:\Games\Kyuukyoku Harikiri Koushien',
 [string]$OldRun='X:\Game Development\NES Recomp Projects\HarikiriSaisei\_local_inventory\koshien-divergence\offset-experiment\run-20261215-004209-2bf323',
 [switch]$Stage
)
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei project root.'}
$expectedExe='harikiri_koushien.exe'
$sourceExe=Join-Path $WorkingInstall $expectedExe
if(-not(Test-Path -LiteralPath $sourceExe -PathType Leaf)){throw "Working native EXE missing: $sourceExe"}
$sourceHash=(Get-FileHash -LiteralPath $sourceExe -Algorithm SHA256 -ErrorAction Stop).Hash.ToLowerInvariant()
$expectedHash='4e3f22e5d4435c73132a566a0ec778e4aa017121ef446c1e8588c8b54dc4b216'
if($sourceHash -ne $expectedHash){throw "Working EXE hash changed ($sourceHash); stop and investigate."}
$cases=@('control-unchanged','candidate-13FD','candidate-13FE')
$oldSaves=@{}
foreach($case in $cases){
 $save=Join-Path (Join-Path $OldRun $case) 'saves\game.sav'
 if(-not(Test-Path -LiteralPath $save -PathType Leaf)){throw "Candidate missing: $save"}
 if((Get-Item -LiteralPath $save).Length -ne 5120){throw "Unexpected save size: $save"}
 $oldSaves[$case]=[pscustomobject]@{Path=$save;SHA256=(Get-FileHash -LiteralPath $save -Algorithm SHA256 -ErrorAction Stop).Hash.ToLowerInvariant()}
}
$launcher=Join-Path $WorkingInstall 'Start-Harikiri.exe'
$settings=Join-Path $WorkingInstall 'Harikiri Settings.exe'
$meta=Join-Path $WorkingInstall 'installation.json'
foreach($p in @($launcher,$settings,$meta)){if(-not(Test-Path -LiteralPath $p -PathType Leaf)){throw "Missing working-install dependency: $p"}}
$workingConfig=Join-Path $WorkingInstall 'config.ini'
if(-not(Test-Path -LiteralPath $workingConfig -PathType Leaf)){throw 'Working config.ini missing. Refusing to guess runtime settings.'}
$cfg=Get-Content -LiteralPath $workingConfig -Raw
if($cfg -notmatch '(?im)^\s*SkipLauncher\s*=\s*1\s*$'){throw 'Working config.ini does not specify SkipLauncher=1.'}
$base=Join-Path $root '_local_inventory\koshien-divergence\direct-boot-retests'
$dest=Join-Path $base ('run-'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'-'+[guid]::NewGuid().ToString('N').Substring(0,6))
Write-Host "Working EXE SHA256: $sourceHash"
Write-Host "New private test root: $dest"
foreach($case in $cases){Write-Host "$case save SHA256: $($oldSaves[$case].SHA256)"}
Write-Host 'Copies the working install runtime, custom launcher and settings, then replaces only the save in each private copy.'
Write-Warning 'This is a test of the current native build. It does not prove the game is truly ROM-independent; no ROM is copied.'
if(-not $Stage){Write-Host 'PREVIEW ONLY. No files changed.';return}
New-Item -ItemType Directory -Force -Path $base|Out-Null
New-Item -ItemType Directory -Path $dest -ErrorAction Stop|Out-Null
$manifest=[Collections.Generic.List[object]]::new()
foreach($case in $cases){
 $folder=Join-Path $dest $case
 New-Item -ItemType Directory -Path $folder -ErrorAction Stop|Out-Null
 # Copy the complete installed directory, excluding save data, caches, and diagnostic artifacts.
 $exclude=@('saves','diagnostics','SaveStates','logs','replays','screenshots')
 foreach($item in @(Get-ChildItem -LiteralPath $WorkingInstall -Force -ErrorAction Stop)){
  if($item.Name -in $exclude){continue}
  Copy-Item -LiteralPath $item.FullName -Destination (Join-Path $folder $item.Name) -Recurse -ErrorAction Stop
 }
 $saveDir=Join-Path $folder 'saves';New-Item -ItemType Directory -Path $saveDir|Out-Null
 $targetSave=Join-Path $saveDir 'game.sav'
 Copy-Item -LiteralPath $oldSaves[$case].Path -Destination $targetSave -ErrorAction Stop
 if((Get-FileHash -LiteralPath $targetSave -Algorithm SHA256).Hash.ToLowerInvariant() -ne $oldSaves[$case].SHA256){throw "Save mismatch: $case"}
 $exe=Join-Path $folder $expectedExe
 if((Get-FileHash -LiteralPath $exe -Algorithm SHA256).Hash.ToLowerInvariant() -ne $sourceHash){throw "EXE mismatch: $case"}
 $manifest.Add([pscustomobject]@{Case=$case;ExeSHA256=$sourceHash;SaveSHA256=$oldSaves[$case].SHA256;Folder=$folder;TestResult='NOT RUN'})
}
[pscustomobject]@{Status='STAGED; NOT EXECUTED';Source=$WorkingInstall;ROMCopied=$false;Cases=@($manifest.ToArray());Caveats=@('The copied installation.json may contain original paths; do not launch via Start-Harikiri.exe until verified.','Run native EXE with correct working directory and NESRECOMP_NO_LAUNCHER=1.','If native EXE requests ROM, stop: this build does not meet the expected ROM-free runtime contract.','Do not disable Defender or run a quarantined executable.')}|ConvertTo-Json -Depth 6|Set-Content -LiteralPath (Join-Path $dest 'manifest.json') -Encoding UTF8
Write-Host "STAGED: $dest" -ForegroundColor Green
Write-Host 'No test executable launched and no existing installation modified.'
