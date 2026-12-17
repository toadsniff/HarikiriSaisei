# Harikiri Saisei - Koshien native vs reference diagnostic inventory.
# Read-only. Does not run games, ROMs, change configs, or alter Git.
# Windows PowerShell 5.1; run from HarikiriSaisei project root.
param([string]$NativeInstall='C:\Games\Kyuukyoku Harikiri Koushien')
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei root.'}
$engine=Join-Path (Split-Path $root -Parent) 'nesrecomp'
$catalog=Join-Path $root 'Installer\games.json'
if(-not(Test-Path -LiteralPath $catalog -PathType Leaf)){throw 'Missing games.json'}
$entry=@((Get-Content -LiteralPath $catalog -Raw|ConvertFrom-Json)|Where-Object {[string]$_.id -eq 'koushien'})
if($entry.Count -ne 1){throw 'Expected exactly one Koshien catalog entry.'}
$expected=([string]$entry[0].sha256).ToLowerInvariant()
$roms=@(Get-ChildItem -LiteralPath (Join-Path $root 'roms') -Filter '*.nes' -File -ErrorAction Stop | Where-Object {(Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256).Hash.ToLowerInvariant() -eq $expected})
$sourceFiles=@('runner\cyc\cyc_host.c','runner\cyc\cyc_trace.c','runner\cyc\cyc_diagnostics.c','runner\cyc\cyc_input.c','runner\cyc\hw_mapper.c','runner\cyc\hw_taito_x1.inc','runner\cyc\README.md')
$patterns=@('trace','capture-log','hash-out','--frames','--input','replay','diagnostic','mapper','taito_x1','cpu.*interp')
$sourceEvidence=@(foreach($rel in $sourceFiles){
 $p=Join-Path $engine $rel
 if(Test-Path -LiteralPath $p -PathType Leaf){
  [pscustomobject]@{File=$rel;Matches=@(Select-String -LiteralPath $p -Pattern $patterns | Select-Object -First 30 | ForEach-Object {[pscustomobject]@{Line=$_.LineNumber;Text=$_.Line.Trim()}})}
 }
})
$nativeExe=Join-Path $NativeInstall 'harikiri_koushien.exe'
$genericExe=Join-Path $root '_local_builds\generic-runtime\Release\cyc_window.exe'
$artifacts=@(foreach($p in @($nativeExe,$genericExe,(Join-Path $NativeInstall 'config.ini'),(Join-Path $NativeInstall 'SDL2.dll'))){
 $found=Test-Path -LiteralPath $p -PathType Leaf
 [pscustomobject]@{Name=[IO.Path]::GetFileName($p);Present=$found;SHA256=if($found){(Get-FileHash -LiteralPath $p -Algorithm SHA256).Hash.ToLowerInvariant()}else{''};Bytes=if($found){(Get-Item -LiteralPath $p).Length}else{0}}
})
$reportDir=Join-Path $root '_local_inventory\koshien-divergence'
New-Item -ItemType Directory -Force -Path $reportDir|Out-Null
$report=Join-Path $reportDir ('inventory-'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'.json')
[pscustomobject]@{
 TimestampUtc=(Get-Date).ToUniversalTime().ToString('o');Game='koushien';Mapper=82;
 ExpectedROM_SHA256=$expected;MatchingROMCount=$roms.Count;
 NativeInstall=$NativeInstall;Artifacts=$artifacts;ExistingTraceCapabilities=$sourceEvidence;
 Observed=@('Reference emulator shows introductory baseball message.','Native game has shown unexpected warp/accident message and progression concern.');
 Unverified=@('Same precise input sequence and game state','First divergent CPU instruction or mapper state','Copy protection hypothesis','Whether generic interpreter reproduces the divergence');
 Next='Capture deterministic matched input and execution traces, then compare first divergence. Do not patch DRM, mapper or native codegen without evidence.'
}|ConvertTo-Json -Depth 9|Set-Content -LiteralPath $report -Encoding UTF8
$artifacts|Format-Table -AutoSize
Write-Host "Report: $report" -ForegroundColor Green
Write-Host 'No games were launched, and no ROMs, saves, source or Git state were changed.'
