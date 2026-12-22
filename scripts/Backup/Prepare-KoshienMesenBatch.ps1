# Prepare six Mesen Lua scenarios. Read-only to original saves, ROM and Mesen.
# Windows PowerShell 5.1; run from HarikiriSaisei project root.
param([string]$TemplatePath='.\Scripts\KoshienMesenTrace.lua')
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from project root.'}
$exe=Join-Path $root 'Mesen.exe'
if(-not(Test-Path -LiteralPath $exe -PathType Leaf)){throw 'Mesen.exe missing from root.'}
$template=Get-Content -LiteralPath $TemplatePath -Raw
foreach($needle in @('__CASE_ID__','__BUTTON__','__LOG_PATH__')){if(-not $template.Contains($needle)){throw "Template missing $needle"}}
$cases=@(
 @{Name='A1-fresh-none';Save='fresh';Button='NONE'},
 @{Name='A2-fresh-start';Save='fresh';Button='START'},
 @{Name='A3-fresh-a';Save='fresh';Button='A'},
 @{Name='B1-initialized-none';Save='initialized';Button='NONE'},
 @{Name='B2-initialized-start';Save='initialized';Button='START'},
 @{Name='B3-initialized-a';Save='initialized';Button='A'}
)
$out=Join-Path $root ('_local_inventory\koshien-divergence\mesen-lua-batch\run-'+(Get-Date -Format 'yyyyMMdd-HHmmss'))
New-Item -ItemType Directory -Force -Path $out|Out-Null
foreach($c in $cases){
 $dir=Join-Path $out $c.Name;New-Item -ItemType Directory -Path $dir|Out-Null
 $log=(Join-Path $dir 'events.csv').Replace('\','/')
 $lua=$template.Replace('__CASE_ID__',$c.Name).Replace('__BUTTON__',$c.Button).Replace('__LOG_PATH__',$log)
 [IO.File]::WriteAllText((Join-Path $dir 'trace.lua'),$lua,[Text.UTF8Encoding]::new($false))
}
$manifest=[pscustomobject]@{MesenSHA256=(Get-FileHash -LiteralPath $exe -Algorithm SHA256).Hash;ROM_SHA256='fa8d4c5f4a9064851ad1526427d32a0c709a6df57011e9317d2a582d1fa7d761';Cases=$cases;SaveIsolation='NOT VERIFIED; each case must use a fresh isolated Mesen profile with verified battery save, reset from power-on before Lua script starts';Frames=600;LogLimit=12000;Status='PREPARED NOT EXECUTED'}
$manifest|ConvertTo-Json -Depth 6|Set-Content -LiteralPath (Join-Path $out 'manifest.json') -Encoding UTF8
Write-Host "Prepared: $out" -ForegroundColor Green
Write-Host 'IMPORTANT: Run one case at a time in a separately isolated Mesen profile. Do not load native game.sav directly without confirming Mesen format.'
Write-Host 'Open verified ROM, power reset, open Mesen Script Window, enable IO/OS, load case trace.lua and press F5.'
Write-Host 'For full boot trace, script must be active before power-on; otherwise early initialization events are missed.'
