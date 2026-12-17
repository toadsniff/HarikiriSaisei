# Harikiri Saisei - read-only Mesen reference-test preflight, Windows PowerShell 5.1.
# Run from HarikiriSaisei project root. Does not launch Mesen or change saves/settings.
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei root.'}
$catalog=Get-Content -LiteralPath (Join-Path $root 'Installer\games.json') -Raw|ConvertFrom-Json
$game=@($catalog|Where-Object {[string]$_.id -eq 'koushien'})
if($game.Count -ne 1){throw 'Expected exactly one Koshien catalog entry.'}
$expected=([string]$game[0].sha256).ToLowerInvariant()
$roms=@(Get-ChildItem -LiteralPath (Join-Path $root 'roms') -Filter '*.nes' -File | Where-Object {(Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256).Hash.ToLowerInvariant() -eq $expected})
if($roms.Count -ne 1){throw "Expected one verified Koshien ROM; found $($roms.Count)."}
# Inventory only within plausible Mesen folders at project root. Avoid recursive scan of ROMs/builds.
$folders=@(Get-ChildItem -LiteralPath $root -Directory | Where-Object {$_.Name -match 'mesen'})
$executables=@(Get-ChildItem -LiteralPath $root -File -Filter '*Mesen*.exe' -ErrorAction SilentlyContinue)
foreach($dir in $folders){$executables+=@(Get-ChildItem -LiteralPath $dir.FullName -Recurse -File -Filter '*.exe' -ErrorAction SilentlyContinue | Where-Object {$_.Name -match 'mesen'})}
$executables=@($executables | Sort-Object FullName -Unique | ForEach-Object {[pscustomobject]@{Path=$_.FullName;SHA256=(Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256).Hash.ToLowerInvariant();Bytes=$_.Length}})
$settings=@(foreach($dir in $folders){Get-ChildItem -LiteralPath $dir.FullName -File -ErrorAction SilentlyContinue | Where-Object {$_.Name -match 'settings|config|portable'}})
$reportDir=Join-Path $root '_local_inventory\koshien-divergence\mesen-reference'
New-Item -ItemType Directory -Force -Path $reportDir|Out-Null
$report=Join-Path $reportDir ('preflight-'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'.json')
[pscustomobject]@{TimestampUtc=(Get-Date).ToUniversalTime().ToString('o');ROM_SHA256=$expected;ROMMatches=$roms.Count;MesenFolders=@($folders|Select-Object Name,FullName);MesenExecutables=$executables;PossibleSettings=@($settings|Select-Object Name,FullName);Status='Inventory only; no emulator launched; save isolation not yet verified';Next='Identify Mesen version and its actual save/config directory, then run a fresh-profile two-boot reference test.'}|ConvertTo-Json -Depth 7|Set-Content -LiteralPath $report -Encoding UTF8
$executables|Format-Table -AutoSize
Write-Host "Report: $report" -ForegroundColor Green
Write-Host 'No Mesen, ROM, save, installed game or Git file was modified.'
