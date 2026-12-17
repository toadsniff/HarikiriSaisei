# Harikiri Saisei batch native-build attempt, v1
# Run from repository root:
# powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Scripts\Build-HarikiriSaisei.ps1
param([switch]$DryRun, [switch]$SkipTests)
$ErrorActionPreference = 'Stop'
$project = (Get-Location).Path
if ((Split-Path $project -Leaf) -ne 'HarikiriSaisei') { throw 'Run from the HarikiriSaisei project root.' }
$workspace = Split-Path $project -Parent
$engine = Join-Path $workspace 'nesrecomp'
$cycle = Join-Path $engine 'runner\cyc\project'
$romFolder = Join-Path $project 'roms'
if (-not (Test-Path -LiteralPath $cycle -PathType Container)) { throw "Cycle project not found: $cycle" }
if (-not (Get-Command cmake -ErrorAction SilentlyContinue)) { throw 'CMake not on PATH. No builds attempted.' }
$inventoryDir = Join-Path $project '_local_inventory'
$inventory = Get-ChildItem -LiteralPath $inventoryDir -Filter 'files-*.csv' -File | Sort-Object LastWriteTime -Descending | Select-Object -First 1
if (-not $inventory) { throw 'Existing inventory CSV missing. No new ROM inventory will be performed.' }
$records = @(Import-Csv -LiteralPath $inventory.FullName)
$romRecords = @($records | Where-Object { $_.RelativePath -match '(?i)^HarikiriSaisei\\roms\\[^\\]+\.nes$' -and $_.SHA256 })
$games = @(
  [pscustomobject]@{ Id='stadium'; Pattern='(?i)harikiri stadium \(j\)\.nes$'; Mapper=80; Title='Kyuukyoku Harikiri Stadium' },
  [pscustomobject]@{ Id='stadium88'; Pattern='(?i)harikiri stadium \(''88 senshu shin data version\) \(j\)\.nes$'; Mapper=80; Title="Kyuukyoku Harikiri Stadium '88" },
  [pscustomobject]@{ Id='heisei'; Pattern='(?i)harikiri stadium - heisei gannen ban \(j\)\.nes$'; Mapper=82; Title='Kyuukyoku Harikiri Stadium Heisei Gannen Ban' },
  [pscustomobject]@{ Id='stadium3'; Pattern='(?i)harikiri stadium 3 \(j\)\.nes$'; Mapper=82; Title='Kyuukyoku Harikiri Stadium 3' },
  [pscustomobject]@{ Id='koushien'; Pattern='(?i)harikiri koushien \(j\)\.nes$'; Mapper=82; Title='Kyuukyoku Harikiri Koushien' }
)
$runId = Get-Date -Format 'yyyyMMdd-HHmmss'
$runRoot = Join-Path $project "_local_builds\batch-$runId"
New-Item -ItemType Directory -Force -Path $runRoot | Out-Null
$results = [System.Collections.Generic.List[object]]::new()
$baseline = Join-Path $workspace 'HarikiriPlayable\Release\nes_game.exe'
$baselineHash = if (Test-Path -LiteralPath $baseline) { (Get-FileHash -LiteralPath $baseline -Algorithm SHA256).Hash.ToLowerInvariant() } else { $null }
$cmakeVersion = (& cmake --version | Select-Object -First 1)
$sourceCommit = if (Test-Path (Join-Path $engine '.git')) { (& git -C $engine rev-parse HEAD 2>$null) } else { $null }
# Test targets if the cycle project's CTest registration exists. Never mutate source.
if (-not $SkipTests -and -not $DryRun) {
  $testDir = Join-Path $runRoot 'shared-tests'
  New-Item -ItemType Directory -Force -Path $testDir | Out-Null
  # Discovery-only test listing; no assumption that contract tests are configured here.
  & cmake -S $cycle -B $testDir *> (Join-Path $runRoot 'shared-configure.log')
  $testConfigCode = $LASTEXITCODE
  if ($testConfigCode -eq 0 -and (Get-Command ctest -ErrorAction SilentlyContinue)) {
    & ctest --test-dir $testDir -N *> (Join-Path $runRoot 'shared-test-list.log')
  }
}
foreach ($game in $games) {
  $matches = @($romRecords | Where-Object { (Split-Path $_.RelativePath -Leaf) -match $game.Pattern })
  $status='blocked'; $reason=''; $rom=''; $hash=''; $exitCode=$null; $artifact=@()
  $buildDir = Join-Path $runRoot $game.Id
  New-Item -ItemType Directory -Force -Path $buildDir | Out-Null
  if ($matches.Count -ne 1) { $reason="Expected exactly one canonical inventory match; found $($matches.Count)" }
  else {
    $entry=$matches[0]; $rom=Join-Path $workspace $entry.RelativePath
    if (-not (Test-Path -LiteralPath $rom -PathType Leaf)) { $reason='ROM file missing at inventoried path' }
    else {
      $hash=(Get-FileHash -LiteralPath $rom -Algorithm SHA256).Hash.ToLowerInvariant()
      if ($hash -ne $entry.SHA256.ToLowerInvariant()) { $reason='SHA-256 differs from existing inventory. Refusing build.' }
      elseif ($DryRun) { $status='ready'; $reason='Dry run: hash matched; build not executed' }
      else {
        # Use the existing NESRecomp CMake interface; missing per-game configs/seeds
        # are reported as build blockers rather than fabricated or silently bypassed.
        $cfg = Join-Path $project "Games\$($game.Id)\game.cfg"
        $seed = Join-Path $project "Games\$($game.Id)\seeds.txt"
        if (-not (Test-Path -LiteralPath $cfg)) { $reason="Missing verified game config: Games/$($game.Id)/game.cfg" }
        elseif (-not (Test-Path -LiteralPath $seed)) { $reason="Missing verified cycle seeds: Games/$($game.Id)/seeds.txt" }
        else {
          $configureLog=Join-Path $buildDir 'configure.log'
          $buildLog=Join-Path $buildDir 'build.log'
          & cmake -S $cycle -B $buildDir "-DNESRECOMP_ROM=$rom" "-DNESRECOMP_GAME_CONFIG=$cfg" "-DNESRECOMP_CYCLE_SEEDS=$seed" *> $configureLog
          $exitCode=$LASTEXITCODE
          if ($exitCode -ne 0) { $reason="CMake configure failed (exit $exitCode); see configure.log" }
          else {
            & cmake --build $buildDir --config Release --parallel 4 *> $buildLog
            $exitCode=$LASTEXITCODE
            if ($exitCode -ne 0) { $reason="Build failed (exit $exitCode); see build.log" }
            else {
              $artifact=@(Get-ChildItem -LiteralPath $buildDir -Recurse -File -Filter '*.exe' | ForEach-Object { [pscustomobject]@{ Path=$_.FullName; SHA256=(Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256).Hash.ToLowerInvariant() } })
              if ($artifact.Count -gt 0) { $status='compiled'; $reason='Executable produced; launch and gameplay NOT verified' }
              else { $reason='CMake build returned success but no executable found' }
            }
          }
        }
      }
    }
  }
  $results.Add([pscustomobject]@{ Game=$game.Title; Id=$game.Id; ExpectedMapper=$game.Mapper; ROM=$rom; ROM_SHA256=$hash; Status=$status; Reason=$reason; ExitCode=$exitCode; Artifacts=$artifact; BuildDirectory=$buildDir })
  Write-Host "$($game.Id): $status - $reason"
}
$manifest=[pscustomobject]@{ TimestampUtc=(Get-Date).ToUniversalTime().ToString('o'); Mode=if($DryRun){'dry-run'}else{'build'}; Inventory=$inventory.Name; CMake=$cmakeVersion; NESRecompCommit=$sourceCommit; BaselinePath=$baseline; BaselineSHA256=$baselineHash; BaselineModified=$false; Results=@($results) }
$manifestPath=Join-Path $runRoot 'manifest.json'
$manifest | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $manifestPath -Encoding UTF8
$results | Select-Object Id,Status,Reason,ExitCode | Export-Csv -LiteralPath (Join-Path $runRoot 'summary.csv') -NoTypeInformation -Encoding UTF8
Write-Host "Batch complete. Report: $manifestPath"
Write-Host 'No source ROM or known-good executable was overwritten. Build success is not gameplay verification.'

