# Repair three corrupted shared-launcher assignments, with guarded preview/rollback.
# Windows PowerShell 5.1; run from HarikiriSaisei project root.
param([switch]$Apply)
$ErrorActionPreference = 'Stop'
$root = (Get-Location).Path
if ((Split-Path $root -Leaf) -ne 'HarikiriSaisei') { throw 'Run from HarikiriSaisei project root.' }
$file = Join-Path $root 'Installer\Install-HarikiriSaisei.ps1'
if (-not (Test-Path -LiteralPath $file -PathType Leaf)) { throw "Missing installer: $file" }
$source = Get-Content -LiteralPath $file -Raw
$marker = 'HARIKIRI_CORRUPT_LAUNCHER_REPAIR_V1'
if ($source.Contains($marker)) { Write-Host 'Already repaired; no changes.'; return }
if (-not $source.Contains('function Get-HarikiriLauncherName')) { throw 'Shared five-game launcher-name function missing.' }
$lines = [regex]::Split($source,'\r?\n')
$bad = "+'Koushien.exe''Koushien.exe'"
$expected = @(
    [pscustomobject]@{ Context='function Add-HarikiriShortcuts'; Next="if(-not(Test-Path -LiteralPath `$launch))"; Replacement=' $launch=Join-Path $installFolder (Get-HarikiriLauncherName ([string]$script:selected.id))' },
    [pscustomobject]@{ Context='$portableBuilder=Join-Path'; Next='& $portableBuilder -RomPath'; Replacement='  $launcherStage=Join-Path $installStage (Get-HarikiriLauncherName ([string]$id))' },
    [pscustomobject]@{ Context='installation.json'; Next='$script:lastInstalledFolder=$target'; Replacement='  $script:lastInstalledExe=Join-Path $target (Get-HarikiriLauncherName ([string]$id))' }
)
$found = @()
for ($j=0; $j -lt $lines.Length; $j++) { if ($lines[$j].Trim() -eq $bad) { $found += $j } }
if ($found.Count -ne 3) { throw "Expected exactly three malformed full lines, found $($found.Count). No changes." }
$fixed = @()
foreach ($entry in $expected) {
    $candidates = @($found | Where-Object {
        $n = [int]$_
        $previous = if ($n -gt 0) { $lines[$n-1] } else { '' }
        $next = if ($n+1 -lt $lines.Length) { $lines[$n+1] } else { '' }
        $previous.Contains($entry.Context) -and $next.Contains($entry.Next)
    })
    if ($candidates.Count -ne 1) { throw "Context mismatch for $($entry.Context): found $($candidates.Count). No changes." }
    $idx = [int]$candidates[0]
    $lines[$idx] = $entry.Replacement
    $fixed += $idx
}
if ($fixed.Count -ne 3) { throw 'Internal repair verification failed.' }
$updated = $lines -join "`r`n"
$updated = '# ' + $marker + "`r`n" + $updated
$tokens=$null; $parseErrors=$null
[System.Management.Automation.Language.Parser]::ParseInput($updated,[ref]$tokens,[ref]$parseErrors) | Out-Null
if ($parseErrors.Count) { throw "Patched installer syntax error: $($parseErrors[0].Message)" }
Write-Host 'PREVIEW PASS: three corrupted launcher assignments mapped by context.' -ForegroundColor Green
foreach ($idx in $fixed) { Write-Host ('Line {0}: {1}' -f ($idx+1),$lines[$idx].Trim()) }
Write-Host 'No picker, ROM UI, save, native build, or gameplay code changed.'
if (-not $Apply) { Write-Host 'No files changed.'; return }
$backup = Join-Path $root ('Install-HarikiriSaisei.before-corrupt-line-repair-'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'.ps1')
Copy-Item -LiteralPath $file -Destination $backup -ErrorAction Stop
try {
    [IO.File]::WriteAllText($file,$updated,[Text.UTF8Encoding]::new($true))
    $readBack=Get-Content -LiteralPath $file -Raw
    if (-not $readBack.Contains($marker)) { throw 'Read-back failed.' }
} catch { Copy-Item -LiteralPath $backup -Destination $file -Force; throw }
Write-Host "PATCHED: $file" -ForegroundColor Green
Write-Host "BACKUP: $backup"
Write-Host 'Close installer, relaunch WSF, verify ROM and UI; do not build until the three-line repair passes.'
