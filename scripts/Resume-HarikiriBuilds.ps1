# Resume Harikiri Saisei builds. Windows PowerShell 5.1.
# Run from HarikiriSaisei root:
# powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Scripts\Resume-HarikiriBuilds.ps1
param([int]$TimeoutMinutes=45,[switch]$RebuildStadium)
$ErrorActionPreference='Stop'
if ($TimeoutMinutes -lt 1 -or $TimeoutMinutes -gt 240) { throw 'TimeoutMinutes must be 1..240' }
$root=(Get-Location).Path
if ((Split-Path $root -Leaf) -ne 'HarikiriSaisei') { throw 'Run from HarikiriSaisei root.' }
$workspace=Split-Path $root -Parent
$module=Join-Path $workspace 'nesrecomp\runner\cyc\project.cmake'
if (-not (Test-Path -LiteralPath $module)) { throw "Missing cycle module: $module" }
$cmake=(Get-Command cmake.exe -ErrorAction Stop).Source
$inventory=Get-ChildItem -LiteralPath (Join-Path $root '_local_inventory') -Filter 'files-*.csv' -File | Sort-Object LastWriteTime -Descending | Select-Object -First 1
if (-not $inventory) { throw 'Existing ROM inventory CSV not found.' }
$records=@(Import-Csv -LiteralPath $inventory.FullName | Where-Object { $_.RelativePath -match '(?i)^HarikiriSaisei\\roms\\[^\\]+\.nes$' })
$games=@(
 @{id='stadium';file='kyuukyoku harikiri stadium (j).nes'},
 @{id='stadium88';file="kyuukyoku harikiri stadium ('88 senshu shin data version) (j).nes"},
 @{id='heisei';file='kyuukyoku harikiri stadium - heisei gannen ban (j).nes'},
 @{id='stadium3';file='kyuukyoku harikiri stadium 3 (j).nes'},
 @{id='koushien';file='kyuukyoku harikiri koushien (j).nes'}
)
$base=Join-Path $root '_local_builds'
$run=Join-Path $base ('resume-'+(Get-Date -Format 'yyyyMMdd-HHmmss'))
New-Item -ItemType Directory -Force -Path $run | Out-Null
function Quote-Arg([string]$arg) {
  if ($arg -notmatch '[\s"]') { return $arg }
  return '"'+($arg -replace '(\\*)"','$1$1\"' -replace '(\\+)$','$1$1')+'"'
}
function Invoke-CMake([string[]]$Arguments,[string]$Log,[int]$LimitMinutes) {
  $err="$Log.stderr.txt"
  $quoted=@($Arguments | ForEach-Object { Quote-Arg $_ })
  # Do NOT use -Wait: that can wait for persistent MSBuild descendants.
  $p=Start-Process -FilePath $cmake -ArgumentList $quoted -PassThru -NoNewWindow -RedirectStandardOutput $Log -RedirectStandardError $err
  try {
    $deadline=[DateTime]::UtcNow.AddMinutes($LimitMinutes)
    while (-not $p.WaitForExit(2000)) {
      if ([DateTime]::UtcNow -ge $deadline) {
        try { $p.Kill() } catch {}
        throw "CMake timed out after $LimitMinutes minutes (PID $($p.Id)); see $Log"
      }
      Start-Sleep -Seconds 2
    }
    $p.WaitForExit(); $p.Refresh(); return [int]$p.ExitCode
  } finally { $p.Dispose() }
}

$prior=@(Get-ChildItem -LiteralPath $base -Directory -Filter 'batch-v2-*' | Sort-Object LastWriteTime -Descending)
$results=@()
foreach ($game in $games) {
  $id=$game.id; $status='blocked';$message='';$exePath='';$sha=''
  $target=Join-Path $run $id
  New-Item -ItemType Directory -Force -Path $target | Out-Null
  Write-Host "[$id] Starting..." -ForegroundColor Cyan
  try {
    $match=@($records | Where-Object { (Split-Path $_.RelativePath -Leaf) -ieq $game.file })
    if ($match.Count -ne 1) { throw "Expected one canonical ROM; found $($match.Count)" }
    $rom=Join-Path $workspace $match[0].RelativePath
    if (-not (Test-Path -LiteralPath $rom)) { throw "ROM missing: $rom" }
    $sha=(Get-FileHash -LiteralPath $rom -Algorithm SHA256).Hash.ToLowerInvariant()
    if ($sha -ne $match[0].SHA256.ToLowerInvariant()) { throw 'ROM hash differs from inventory' }
    if ($id -eq 'stadium' -and -not $RebuildStadium) {
      foreach ($batch in $prior) {
        $candidate=Join-Path $batch.FullName 'stadium\build\Release\harikiri_stadium.exe'
        if (Test-Path -LiteralPath $candidate) {
          $exePath=$candidate
          $status='reused-compiled';$message='Existing Stadium executable preserved; launch/gameplay unverified'
          break
        }
      }
    }
    if ($status -ne 'reused-compiled') {
      $source=Join-Path $target 'source';$build=Join-Path $target 'build'
      New-Item -ItemType Directory -Force -Path $source | Out-Null
      $moduleC=$module.Replace('\','/');$romC=$rom.Replace('\','/')
      $cmakeText=@"
cmake_minimum_required(VERSION 3.20)
project(Harikiri_$id LANGUAGES C CXX)
include("$moduleC")
nesrecomp_add_cycle_game(harikiri_$id ROM "$romC" GAME_ID "$id" REGION NTSC)
"@
      [IO.File]::WriteAllText((Join-Path $source 'CMakeLists.txt'),$cmakeText)
      Write-Host "[$id] Configuring... log: $target\configure.log"
      $code=Invoke-CMake @('-S',$source,'-B',$build,'-DNESRECOMP_RECOMP_UI=OFF') (Join-Path $target 'configure.log') $TimeoutMinutes
      if ($code -ne 0) { throw "Configure exit $code; see configure.log and configure.log.stderr.txt" }
      Write-Host "[$id] Compiling... log: $target\build.log"
      $code=Invoke-CMake @('--build',$build,'--config','Release','--parallel','4') (Join-Path $target 'build.log') $TimeoutMinutes
      if ($code -ne 0) { throw "Build exit $code; see build.log and build.log.stderr.txt" }
      $exes=@(Get-ChildItem -LiteralPath $build -Recurse -File -Filter "harikiri_$id.exe")
      if ($exes.Count -lt 1) { throw 'Build exited successfully but target executable not found' }
      $exePath=$exes[0].FullName
      $status='compiled';$message='Native executable produced; launch/gameplay unverified'
    }
  } catch { $message=$_.Exception.Message }
  $exeHash=if ($exePath -and (Test-Path -LiteralPath $exePath)) { (Get-FileHash -LiteralPath $exePath -Algorithm SHA256).Hash.ToLowerInvariant() } else { '' }
  $results+= [pscustomobject]@{Id=$id;Status=$status;Message=$message;ROM_SHA256=$sha;Executable=$exePath;Executable_SHA256=$exeHash}
  Write-Host "[$id] $status : $message"
  $results | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath (Join-Path $run 'manifest.json') -Encoding UTF8
}
Write-Host "Completed. Manifest: $(Join-Path $run 'manifest.json')" -ForegroundColor Green
Write-Host 'No original ROMs, prior builds, or game sources were overwritten.'

