# Run from HarikiriSaisei root. Replaces previous blocked build driver.
param([switch]$DryRun)
$ErrorActionPreference='Stop'
function Invoke-CMakeLogged([string[]]$Arguments,[string]$Log) {
  $exe=(Get-Command cmake -ErrorAction Stop).Source
  $errLog="$Log.stderr.txt"
  # Start-Process keeps native stderr out of PowerShell 5.1's terminating error stream.
  $quoted=@($Arguments | ForEach-Object { if ($_ -match '[\s"]') { '"' + ($_ -replace '"','\\"') + '"' } else { $_ } })
  $p=Start-Process -FilePath $exe -ArgumentList $quoted -Wait -PassThru -NoNewWindow -RedirectStandardOutput $Log -RedirectStandardError $errLog
  if (Test-Path -LiteralPath $errLog) { Get-Content -LiteralPath $errLog | Add-Content -LiteralPath $Log }
  return $p.ExitCode
}

$root=(Get-Location).Path
if ((Split-Path $root -Leaf) -ne 'HarikiriSaisei') { throw 'Run from HarikiriSaisei root.' }
$parent=Split-Path $root -Parent
$engine=Join-Path $parent 'nesrecomp'
$module=Join-Path $engine 'runner\cyc\project.cmake'
if (-not (Test-Path $module)) { throw "Missing NESRecomp cycle module: $module" }
if (-not (Get-Command cmake -ErrorAction SilentlyContinue)) { throw 'cmake is not on PATH.' }
$inventory=Get-ChildItem (Join-Path $root '_local_inventory') -Filter 'files-*.csv' -File | Sort-Object LastWriteTime -Descending | Select-Object -First 1
if (-not $inventory) { throw 'Existing inventory CSV not found.' }
$records=@(Import-Csv $inventory.FullName | Where-Object { $_.RelativePath -match '(?i)^HarikiriSaisei\\roms\\[^\\]+\.nes$' })
$games=@(
 @{id='stadium';name='Kyuukyoku Harikiri Stadium';file='kyuukyoku harikiri stadium (j).nes'},
 @{id='stadium88';name="Kyuukyoku Harikiri Stadium '88";file="kyuukyoku harikiri stadium ('88 senshu shin data version) (j).nes"},
 @{id='heisei';name='Kyuukyoku Harikiri Stadium Heisei Gannen Ban';file='kyuukyoku harikiri stadium - heisei gannen ban (j).nes'},
 @{id='stadium3';name='Kyuukyoku Harikiri Stadium 3';file='kyuukyoku harikiri stadium 3 (j).nes'},
 @{id='koushien';name='Kyuukyoku Harikiri Koushien';file='kyuukyoku harikiri koushien (j).nes'}
)
$run=Join-Path $root ('_local_builds\batch-v2-'+(Get-Date -Format 'yyyyMMdd-HHmmss'))
New-Item -ItemType Directory -Force -Path $run | Out-Null
$results=@()
foreach ($game in $games) {
 $id=$game.id; $status='blocked';$detail='';$exe=@();$romHash=''
 $dir=Join-Path $run $id
 New-Item -ItemType Directory -Force -Path $dir | Out-Null
 try {
  $match=@($records | Where-Object { (Split-Path $_.RelativePath -Leaf) -ieq $game.file })
  if ($match.Count -ne 1) { throw "Canonical ROM inventory match count: $($match.Count)" }
  $rom=Join-Path $parent $match[0].RelativePath
  if (-not (Test-Path -LiteralPath $rom)) { throw 'ROM missing' }
  $romHash=(Get-FileHash -LiteralPath $rom -Algorithm SHA256).Hash.ToLowerInvariant()
  if ($romHash -ne $match[0].SHA256.ToLowerInvariant()) { throw 'ROM SHA-256 mismatch' }
  $source=Join-Path $dir 'source'; $build=Join-Path $dir 'build'
  New-Item -ItemType Directory -Force -Path $source | Out-Null
  $moduleC=$module.Replace('\','/'); $romC=$rom.Replace('\','/')
  $cmakeText=@"
cmake_minimum_required(VERSION 3.20)
project(Harikiri_$id LANGUAGES C CXX)
include("$moduleC")
nesrecomp_add_cycle_game(harikiri_$id ROM "$romC" GAME_ID "$id" REGION NTSC)
"@
  [IO.File]::WriteAllText((Join-Path $source 'CMakeLists.txt'),$cmakeText)
  if ($DryRun) { $status='ready';$detail='ROM verified and wrapper generated; dry run' }
  else {
   $cfgLog=Join-Path $dir 'configure.log'
   $code=Invoke-CMakeLogged @('-S',$source,'-B',$build,'-DNESRECOMP_RECOMP_UI=OFF') $cfgLog
   if ($code -ne 0) { $tail=(Get-Content -LiteralPath $cfgLog -Tail 12) -join ' | '; throw "Configure exit $code; $tail" }
   $buildLog=Join-Path $dir 'build.log'
   $code=Invoke-CMakeLogged @('--build',$build,'--config','Release','--parallel','4') $buildLog
   if ($code -ne 0) { $tail=(Get-Content -LiteralPath $buildLog -Tail 12) -join ' | '; throw "Build exit $code; $tail" }
   $exe=@(Get-ChildItem -LiteralPath $build -Filter '*.exe' -Recurse -File | Where-Object { $_.Name -like "harikiri_$id*" } | ForEach-Object { [pscustomobject]@{Path=$_.FullName;SHA256=(Get-FileHash $_.FullName -Algorithm SHA256).Hash.ToLowerInvariant()} })
   if ($exe.Count -eq 0) { throw 'Build completed without expected executable' }
   $status='compiled';$detail='Native executable produced; launch/gameplay unverified'
  }
 } catch { $detail=$_.Exception.Message }
 $results+= [pscustomobject]@{Id=$id;Title=$game.name;Status=$status;Detail=$detail;RomSHA256=$romHash;Executables=$exe;Folder=$dir}
 Write-Host "${id}: $status - $detail"
}
$manifest=Join-Path $run 'manifest.json'
@{RunUtc=(Get-Date).ToUniversalTime().ToString('o');Inventory=$inventory.Name;Results=$results;BaselineUntouched=$true;GameplayVerified=$false} | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $manifest -Encoding utf8
Write-Host "Manifest: $manifest"
