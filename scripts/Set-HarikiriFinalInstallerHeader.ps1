# Harikiri Saisei - final bilingual installer header and purpose text.
# Run from HarikiriSaisei project root. Preview default, -Apply to update,
# -Rollback -Apply to restore the most recent backup made by this script.
param([switch]$Apply,[switch]$Rollback)
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei project root.'}
$file=Join-Path $root 'Installer\Install-HarikiriSaisei.ps1'
$backups=Join-Path $root '_local_builds\patch_backups'
if(-not(Test-Path -LiteralPath $file -PathType Leaf)){throw "Installer not found: $file"}
if($Rollback){
 $prior=@(Get-ChildItem -LiteralPath $backups -File -Filter 'Install-HarikiriSaisei.pre-final-header-*.ps1' -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending)
 if($prior.Count -eq 0){throw 'No final-header backup found.'}
 Write-Host "Restore candidate: $($prior[0].FullName)"
 if(-not $Apply){return}
 $safety=Join-Path $backups ('Install-HarikiriSaisei.before-final-header-rollback-'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'.ps1')
 Copy-Item -LiteralPath $file -Destination $safety
 Copy-Item -LiteralPath $prior[0].FullName -Destination $file -Force
 Write-Host "Restored. Safety backup: $safety" -ForegroundColor Green
 return
}
$source=Get-Content -LiteralPath $file -Raw
if($source.Contains('HARIKIRI_FINAL_BILINGUAL_HEADER_V2')){Write-Host 'Already updated.';return}
$startMatches=[regex]::Matches($source,'(?m)^\s*\$heading\s*=\s*Add-Label\b')
$endMatches=[regex]::Matches($source,'(?m)^\s*\$rosterTitle\s*=\s*Add-Label\b')
if($startMatches.Count -ne 1 -or $endMatches.Count -ne 1){throw "Unexpected header layout (heading=$($startMatches.Count), roster=$($endMatches.Count)). No changes made."}
$start=$startMatches[0].Index;$end=$endMatches[0].Index
if($end -le $start -or ($end-$start) -gt 4000){throw 'Header boundaries invalid. No changes made.'}
$old=$source.Substring($start,$end-$start)
if($old -notmatch 'HARIKIRI SAISEI'){throw 'Expected Harikiri header missing. No changes made.'}
# Build Japanese text from codepoints to avoid Windows PowerShell 5.1 encoding issues.
# Title: HARIKIRI SAISEI ハリキリ再生 (no separator)
$header=@'
# HARIKIRI_FINAL_BILINGUAL_HEADER_V2 - title and explanatory copy only.
$jpTitle=-join (@(0x30CF,0x30EA,0x30AD,0x30EA,0x518D,0x751F) | ForEach-Object {[char]$_})
$heading=Add-Label ('HARIKIRI SAISEI '+$jpTitle) 25 6 670 37 19 $true
$heading.ForeColor=[Drawing.ColorTranslator]::FromHtml('#F4F1EA')
$subtitle=Add-Label 'JAPANESE FAMICOM BASEBALL - RECOMPILED FOR PC' 26 43 670 22 11 $true
$subtitle.ForeColor=[Drawing.ColorTranslator]::FromHtml('#F5B942')
$description=Add-Label "A native PC recompilation project dedicated to Japan's Kyuukyoku Harikiri baseball series." 26 67 670 21 9 $false
$description.ForeColor=[Drawing.ColorTranslator]::FromHtml('#D8DEE9')
$instructions=Add-Label 'Verify your ROM, compile the corresponding Windows build, and install your game.' 26 88 670 20 9 $false
$instructions.ForeColor=[Drawing.ColorTranslator]::FromHtml('#7C8DA6')
$line=[Windows.Forms.Panel]::new()
$line.SetBounds(25,111,668,2)
$line.BackColor=[Drawing.ColorTranslator]::FromHtml('#2D6A4F')
$form.Controls.Add($line)
'@
$updated=$source.Substring(0,$start)+$header+"`r`n"+$source.Substring($end)
$tokens=$null;$parseErrors=$null
[Management.Automation.Language.Parser]::ParseInput($updated,[ref]$tokens,[ref]$parseErrors)|Out-Null
if($parseErrors.Count){throw "PowerShell parse error: $($parseErrors[0].Message). No changes made."}
Write-Host 'Preview passed: bilingual title, Famicom subtitle, description and instructions.' -ForegroundColor Green
Write-Host 'Game roster and all installation logic remain unchanged.'
if(-not $Apply){Write-Host 'No files changed.';return}
New-Item -ItemType Directory -Force -Path $backups|Out-Null
$backup=Join-Path $backups ('Install-HarikiriSaisei.pre-final-header-'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'.ps1')
Copy-Item -LiteralPath $file -Destination $backup
try{[IO.File]::WriteAllText($file,$updated,[Text.UTF8Encoding]::new($true))}
catch{Copy-Item -LiteralPath $backup -Destination $file -Force;throw}
Write-Host "Header updated. Backup: $backup" -ForegroundColor Green
