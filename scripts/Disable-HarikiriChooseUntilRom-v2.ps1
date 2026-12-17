# Guarded UI-only patch. Run from HarikiriSaisei project root.
param([switch]$Apply)
$ErrorActionPreference = 'Stop'
if ((Split-Path (Get-Location).Path -Leaf) -ne 'HarikiriSaisei') { throw 'Run from HarikiriSaisei root.' }
$file = Join-Path (Get-Location).Path 'Installer\Install-HarikiriSaisei.ps1'
$s = Get-Content -LiteralPath $file -Raw -ErrorAction Stop
if ($s.Contains('HARIKIRI_CHOOSE_GATE_V2')) { Write-Host 'Already applied.'; return }
$oldButton = '$choose=Add-Button ''CHOOSE...'' 578 416 114 36'
$newButton = @'
$choose=Add-Button 'CHOOSE...' 578 416 114 36
$choose.Enabled=$false # HARIKIRI_CHOOSE_GATE_V2
'@
$newButton=$newButton.Trim()
$oldFail = @'
if($match.Count -ne 1){$script:selected=$null;$script:verified=$false;$script:rom='';$romBox.Clear();$install.Enabled=$false;Highlight-Match;Show-Error "Unknown ROM revision. SHA-256: $hash";return}
'@
$oldFail=$oldFail.Trim()
$newFail = $oldFail.Replace('$install.Enabled=$false;', '$install.Enabled=$false;$choose.Enabled=$false;')
$oldSuccess = '$install.Enabled=(-not [string]::IsNullOrWhiteSpace($dest.Text))'
$newSuccess = '$choose.Enabled=$true' + "`r`n" + '  ' + $oldSuccess
foreach ($pair in @(@($oldButton,$newButton),@($oldFail,$newFail),@($oldSuccess,$newSuccess))) {
    $n = ([regex]::Matches($s,[regex]::Escape([string]$pair[0]))).Count
    if ($n -ne 1) { throw "Expected one exact anchor; found $n : $($pair[0])" }
    $s = $s.Replace([string]$pair[0],[string]$pair[1])
}
$tokens=$null; $parseErrors=$null
[System.Management.Automation.Language.Parser]::ParseInput($s,[ref]$tokens,[ref]$parseErrors) | Out-Null
if ($parseErrors.Count) { throw "Generated installer syntax error: $($parseErrors[0].Message)" }
Write-Host 'PREVIEW PASS: CHOOSE disabled until supported ROM verification.' -ForegroundColor Green
if (-not $Apply) { Write-Host 'No files changed.'; return }
$backup = Join-Path (Get-Location).Path ('Install-HarikiriSaisei.before-choose-v2-'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'.ps1')
Copy-Item -LiteralPath $file -Destination $backup -ErrorAction Stop
try { [IO.File]::WriteAllText($file,$s,[Text.UTF8Encoding]::new($true)) }
catch { Copy-Item -LiteralPath $backup -Destination $file -Force; throw }
Write-Host "PATCHED: $file" -ForegroundColor Green
Write-Host "BACKUP: $backup"
