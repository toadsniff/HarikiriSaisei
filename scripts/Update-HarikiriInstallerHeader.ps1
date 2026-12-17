# Harikiri Saisei: Japanese Heritage installer header only.
# Windows PowerShell 5.1. Preview by default; -Apply updates the installer;
# -Rollback -Apply restores the latest backup from this script.
param([switch]$Apply,[switch]$Rollback)
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from the HarikiriSaisei project root.'}
$file=Join-Path $root 'Installer\Install-HarikiriSaisei.ps1'
$backupDir=Join-Path $root '_local_builds\patch_backups'
if(-not(Test-Path -LiteralPath $file -PathType Leaf)){throw "Installer not found: $file"}
if($Rollback){
 $prior=@(Get-ChildItem -LiteralPath $backupDir -Filter 'Install-HarikiriSaisei.pre-densetsu-*.ps1' -File -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending)
 if(-not $prior.Count){throw 'No matching branding backup found. No changes made.'}
 Write-Host "Restore candidate: $($prior[0].FullName)"
 if(-not $Apply){Write-Host 'Preview only.';return}
 $before=Join-Path $backupDir ('Install-HarikiriSaisei.before-branding-rollback-'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'.ps1')
 Copy-Item -LiteralPath $file -Destination $before
 Copy-Item -LiteralPath $prior[0].FullName -Destination $file -Force
 Write-Host "Original header restored. Backup: $before" -ForegroundColor Green
 return
}
$source=Get-Content -LiteralPath $file -Raw
if($source.Contains('HARIKIRI_DENSETSU_HEADER_V1')){Write-Host 'Header already updated. No changes.';return}
$startMatches=[regex]::Matches($source,'(?m)^\s*\$heading\s*=\s*Add-Label\b')
$endMatches=[regex]::Matches($source,'(?m)^\s*\$rosterTitle\s*=\s*Add-Label\b')
if($startMatches.Count -ne 1 -or $endMatches.Count -ne 1){throw "Header anchors not unique (start $($startMatches.Count), roster $($endMatches.Count)). No changes made."}
$start=$startMatches[0].Index;$end=$endMatches[0].Index
if($end -le $start -or ($end-$start) -gt 3000){throw 'Header section differs from expected layout. No changes made.'}
$old=$source.Substring($start,$end-$start)
if($old -notmatch 'BASEBALL REVIVAL' -and $old -notmatch 'HARIKIRI SAISEI'){throw 'Existing Harikiri header not recognized. No changes made.'}
# Unicode codepoints: ダイヤモンドの伝説. Construct as characters at runtime to avoid encoding ambiguity.
$header=@'
# HARIKIRI_DENSETSU_HEADER_V1 - branding only; all controls below remain unchanged.
$heading=Add-Label 'HARIKIRI SAISEI' 25 10 670 39 22 $true
$heading.ForeColor=[Drawing.ColorTranslator]::FromHtml('#F4F1EA')
$japaneseCodes=@(0x30C0,0x30A4,0x30E4,0x30E2,0x30F3,0x30C9,0x306E,0x4F1D,0x8AAC)
$japanese=-join ($japaneseCodes | ForEach-Object {[char]$_})
$jpSubtitle=Add-Label ([string]$japanese) 27 49 660 23 12 $false
$jpSubtitle.ForeColor=[Drawing.ColorTranslator]::FromHtml('#D8DEE9')
$enSubtitle=Add-Label 'DIAMOND NO DENSETSU' 26 76 660 27 14 $true
$enSubtitle.ForeColor=[Drawing.ColorTranslator]::FromHtml('#F5B942')
$line=[Windows.Forms.Panel]::new()
$line.SetBounds(25,109,668,2)
$line.BackColor=[Drawing.ColorTranslator]::FromHtml('#2D6A4F')
$form.Controls.Add($line)
'@
$updated=$source.Substring(0,$start)+$header+"`r`n"+$source.Substring($end)
$tokens=$null;$parseErrors=$null
[Management.Automation.Language.Parser]::ParseInput($updated,[ref]$tokens,[ref]$parseErrors)|Out-Null
if($parseErrors.Count){throw "PowerShell syntax error: $($parseErrors[0].Message). No changes made."}
Write-Host 'Preview passed: Japanese Heritage header, 22/12/14 pt, roster starts at original position.' -ForegroundColor Green
Write-Host 'Only the header block changes. No build, ROM, shortcut, or game files are modified.'
if(-not $Apply){Write-Host 'No files changed.';return}
New-Item -ItemType Directory -Force -Path $backupDir|Out-Null
$backup=Join-Path $backupDir ('Install-HarikiriSaisei.pre-densetsu-'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'.ps1')
Copy-Item -LiteralPath $file -Destination $backup
try{[IO.File]::WriteAllText($file,$updated,[Text.UTF8Encoding]::new($true))}
catch{Copy-Item -LiteralPath $backup -Destination $file -Force;throw}
Write-Host "Installer header updated. Backup: $backup" -ForegroundColor Green
