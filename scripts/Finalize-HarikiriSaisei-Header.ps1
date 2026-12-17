# Harikiri Saisei - final title-only branding for v0.7.1 preview.
# Run from the HarikiriSaisei repository root.
# Default is preview. -Apply writes a timestamped backup and updates source.
# -Rollback -Apply restores the most recent backup made by this script.
param([switch]$Apply,[switch]$Rollback)
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from the HarikiriSaisei root.'}
$path=Join-Path $root 'Installer\Install-HarikiriSaisei.ps1'
$backups=Join-Path $root '_local_builds\patch_backups'
if(-not(Test-Path -LiteralPath $path -PathType Leaf)){throw "Missing: $path"}
if($Rollback){
 $list=@(Get-ChildItem -LiteralPath $backups -Filter 'Install-HarikiriSaisei.pre-titleonly-*.ps1' -File -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending)
 if($list.Count -eq 0){throw 'No title-only backup exists.'}
 Write-Host "Restore candidate: $($list[0].FullName)"
 if(-not $Apply){return}
 $safety=Join-Path $backups ('Install-HarikiriSaisei.before-titleonly-rollback-'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'.ps1')
 Copy-Item -LiteralPath $path -Destination $safety
 Copy-Item -LiteralPath $list[0].FullName -Destination $path -Force
 Write-Host "Restored. Pre-rollback copy: $safety" -ForegroundColor Green
 return
}
$text=Get-Content -LiteralPath $path -Raw
$heading=[regex]::Matches($text,'(?m)^\s*\$heading\s*=\s*Add-Label\b')
$roster=[regex]::Matches($text,'(?m)^\s*\$rosterTitle\s*=\s*Add-Label\b')
if($heading.Count -ne 1 -or $roster.Count -ne 1){throw 'Unexpected installer header layout; no changes made.'}
$begin=$heading[0].Index;$end=$roster[0].Index
if($end -le $begin -or ($end-$begin) -gt 3500){throw 'Header section too large or invalid; no changes made.'}
$old=$text.Substring($begin,$end-$begin)
if($old -notmatch 'HARIKIRI SAISEI'){throw 'Expected Harikiri title missing; no changes made.'}
# Keep the existing top header footprint and divider; do not shift roster controls.
$new=@'
# HARIKIRI_TITLE_ONLY_V1 - no subtitle, Japanese text or secondary branding.
$heading=Add-Label 'HARIKIRI SAISEI' 25 24 670 43 22 $true
$heading.ForeColor=[Drawing.ColorTranslator]::FromHtml('#F4F1EA')
$line=[Windows.Forms.Panel]::new()
$line.SetBounds(25,109,668,2)
$line.BackColor=[Drawing.ColorTranslator]::FromHtml('#2D6A4F')
$form.Controls.Add($line)
'@
if($old.Contains('HARIKIRI_TITLE_ONLY_V1')){Write-Host 'Already title-only. No changes.';return}
$updated=$text.Substring(0,$begin)+$new+"`r`n"+$text.Substring($end)
$tokens=$null;$errors=$null
[Management.Automation.Language.Parser]::ParseInput($updated,[ref]$tokens,[ref]$errors)|Out-Null
if($errors.Count){throw "PowerShell syntax error: $($errors[0].Message). No changes made."}
Write-Host 'Preview OK: installer heading is HARIKIRI SAISEI only; roster and workflow unchanged.'
if(-not $Apply){Write-Host 'No files changed.';return}
New-Item -ItemType Directory -Path $backups -Force|Out-Null
$backup=Join-Path $backups ('Install-HarikiriSaisei.pre-titleonly-'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'.ps1')
Copy-Item -LiteralPath $path -Destination $backup
try{[IO.File]::WriteAllText($path,$updated,[Text.UTF8Encoding]::new($true))}
catch{Copy-Item -LiteralPath $backup -Destination $path -Force;throw}
Write-Host "Title updated. Backup: $backup" -ForegroundColor Green
