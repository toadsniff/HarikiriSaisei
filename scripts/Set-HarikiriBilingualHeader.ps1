# Harikiri Saisei bilingual header, PowerShell 5.1 compatible.
# Run from project root. Preview by default; -Apply backs up installer.
param([switch]$Apply)
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei root.'}
$file=Join-Path $root 'Installer\Install-HarikiriSaisei.ps1'
if(-not(Test-Path -LiteralPath $file)){throw "Installer not found: $file"}
$s=Get-Content -LiteralPath $file -Raw
$pattern='(?m)^\s*\$heading\s*=\s*Add-Label\s+''HARIKIRI SAISEI''\s+25\s+24\s+670\s+43\s+22\s+\$true\s*$'
$m=[regex]::Matches($s,$pattern)
if($m.Count -ne 1){throw "Expected title-only heading once, found $($m.Count). No changes made."}
# Keep the same header footprint. Japanese constructed from code points for PS 5.1.
$replacement=@'
# HARIKIRI_BILINGUAL_TITLE_V1
$jpTitle=-join (@(0x30CF,0x30EA,0x30AD,0x30EA,0x518D,0x751F) | ForEach-Object {[char]$_})
$heading=Add-Label ('HARIKIRI SAISEI  |  '+$jpTitle) 25 24 670 43 19 $true
'@
$updated=[regex]::Replace($s,$pattern,[System.Text.RegularExpressions.MatchEvaluator]{param($match) $replacement.TrimEnd()},1)
$tokens=$null;$errors=$null
[Management.Automation.Language.Parser]::ParseInput($updated,[ref]$tokens,[ref]$errors)|Out-Null
if($errors.Count){throw "PowerShell syntax error: $($errors[0].Message). No changes made."}
Write-Host 'Preview: HARIKIRI SAISEI | [katakana Harikiri + kanji Saisei]'
if(-not $Apply){Write-Host 'No files changed.';return}
$backups=Join-Path $root '_local_builds\patch_backups'
New-Item -ItemType Directory -Force -Path $backups|Out-Null
$backup=Join-Path $backups ('Install-HarikiriSaisei.pre-bilingual-'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'.ps1')
Copy-Item -LiteralPath $file -Destination $backup
[IO.File]::WriteAllText($file,$updated,[Text.UTF8Encoding]::new($true))
Write-Host "Updated header. Backup: $backup" -ForegroundColor Green
