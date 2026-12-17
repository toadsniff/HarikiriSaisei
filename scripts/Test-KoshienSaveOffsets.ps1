# Harikiri Saisei / Koshien private save-offset experiment, v1.0
# Windows PowerShell 5.1. Run from HarikiriSaisei root.
# PREVIEW default. -Stage creates private isolated test directories, NEVER launches.
# Three conditions: unchanged control, 0x13FD->4B, 0x13FE->4B.
# Offsets are HYPOTHESES, NOT VERIFIED Mapper 82 physical mappings.
param(
 [Parameter(Mandatory=$true)][string]$FreshSavePath,
 [Parameter(Mandatory=$true)][string]$TrustedInstallFolder,
 [switch]$Stage
)
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if ((Split-Path $root -Leaf) -ne 'HarikiriSaisei') { throw 'Run from HarikiriSaisei project root.' }
$expected='e375e34eba8891301418c416aec1ae0b32feaf9c8d4ccbcc0ced9f02d7d45d1c'
$src=(Resolve-Path -LiteralPath $FreshSavePath -ErrorAction Stop).Path
$bytes=[IO.File]::ReadAllBytes($src)
if ($bytes.Length -ne 5120) { throw "Fresh save must be exactly 5120 bytes; found $($bytes.Length)." }
$actual=(Get-FileHash -LiteralPath $src -Algorithm SHA256).Hash.ToLowerInvariant()
if ($actual -ne $expected) { throw "Unexpected fresh-save SHA256: $actual. No changes." }
$exe=Join-Path $TrustedInstallFolder 'harikiri_koushien.exe'
if (-not (Test-Path -LiteralPath $exe -PathType Leaf)) { throw "Trusted native executable missing: $exe" }
# Hashing is intentionally checked before any copies; Defender may block flagged binaries.
try { $exeHash=(Get-FileHash -LiteralPath $exe -Algorithm SHA256 -ErrorAction Stop).Hash.ToLowerInvariant() }
catch { throw "Native executable inaccessible or security-blocked. Stop: $($_.Exception.Message)" }
$cases=@(
  [pscustomobject]@{Name='control-unchanged';Offset=-1},
  [pscustomobject]@{Name='candidate-13FD';Offset=0x13FD},
  [pscustomobject]@{Name='candidate-13FE';Offset=0x13FE}
)
Write-Host "Verified fresh save SHA256: $actual"
Write-Host "Trusted native executable SHA256: $exeHash"
foreach ($c in $cases) {
 if ($c.Offset -ge 0) {
  Write-Host ('HYPOTHESIS {0}: file offset 0x{1:X4}, original 0x{2:X2}, candidate 0x4B' -f $c.Name,$c.Offset,$bytes[$c.Offset])
 } else { Write-Host 'CONTROL: unchanged save bytes' }
}
Write-Warning 'The CPU address $73FD is NOT proven to equal either file offset. Neither candidate is release-ready.'
if (-not $Stage) { Write-Host 'PREVIEW ONLY. Use -Stage to create private copies. No files changed.'; return }
$base=Join-Path $root '_local_inventory\koshien-divergence\offset-experiment'
New-Item -ItemType Directory -Force -Path $base | Out-Null
$run=Join-Path $base ('run-'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'-'+[guid]::NewGuid().ToString('N').Substring(0,6))
New-Item -ItemType Directory -Path $run -ErrorAction Stop | Out-Null
$manifest=[Collections.Generic.List[object]]::new()
$runtime=@(Get-ChildItem -LiteralPath $TrustedInstallFolder -File -ErrorAction Stop | Where-Object { $_.Name -eq 'harikiri_koushien.exe' -or $_.Extension -ieq '.dll' })
if (-not @($runtime | Where-Object Name -eq 'harikiri_koushien.exe').Count) { throw 'No native EXE selected.' }
foreach ($c in $cases) {
 $folder=Join-Path $run $c.Name
 $saveDir=Join-Path $folder 'saves'
 New-Item -ItemType Directory -Path $folder -ErrorAction Stop | Out-Null
 New-Item -ItemType Directory -Path $saveDir -ErrorAction Stop | Out-Null
 foreach ($f in $runtime) {
  $dest=Join-Path $folder $f.Name
  Copy-Item -LiteralPath $f.FullName -Destination $dest -ErrorAction Stop
  if ((Get-FileHash -LiteralPath $dest -Algorithm SHA256 -ErrorAction Stop).Hash -ne (Get-FileHash -LiteralPath $f.FullName -Algorithm SHA256 -ErrorAction Stop).Hash) { throw "Runtime copy hash mismatch: $dest" }
 }
 $candidate=[byte[]]$bytes.Clone()
 if ($c.Offset -ge 0) { $candidate[$c.Offset]=0x4B }
 $path=Join-Path $saveDir 'game.sav'
 [IO.File]::WriteAllBytes($path,$candidate)
 $hash=(Get-FileHash -LiteralPath $path -Algorithm SHA256 -ErrorAction Stop).Hash.ToLowerInvariant()
 $manifest.Add([pscustomobject]@{Case=$c.Name;Offset=if($c.Offset -ge 0){('0x{0:X4}' -f $c.Offset)}else{'none'};OriginalByte=if($c.Offset -ge 0){('0x{0:X2}' -f $bytes[$c.Offset])}else{'n/a'};SaveSHA256=$hash;SaveBytes=$candidate.Length;ExeSHA256=$exeHash;Result='NOT TESTED'})
}
[pscustomobject]@{Status='PRIVATE TEST ONLY';MappingVerified=$false;OriginalSaveSHA256=$actual;Cases=@($manifest.ToArray());Safety='Never copy these into existing installations or public packages. Run manually one case at a time. Stop on Defender alert.'}|ConvertTo-Json -Depth 7|Set-Content -LiteralPath (Join-Path $run 'manifest.json') -Encoding UTF8
Write-Host "Staged isolated candidates: $run" -ForegroundColor Green
Write-Host 'No games launched; no existing saves or installed games changed.'
