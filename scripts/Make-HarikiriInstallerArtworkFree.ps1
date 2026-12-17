# Harikiri Saisei v0.7.1: reversible artwork-free installer source patch.
# Run from HarikiriSaisei root. Preview default; -Apply updates installer only;
# -Rollback restores latest backup created by this script.
param([switch]$Apply,[switch]$Rollback)
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei project root.'}
$installer=Join-Path $root 'Installer\Install-HarikiriSaisei.ps1'
$backupDir=Join-Path $root '_local_builds\patch_backups'
if(-not(Test-Path -LiteralPath $installer -PathType Leaf)){throw "Installer not found: $installer"}
if($Rollback){
 $backups=@(Get-ChildItem -LiteralPath $backupDir -Filter 'Install-HarikiriSaisei.pre-artworkfree-*.ps1' -File -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending)
 if(-not $backups.Count){throw 'No artwork-free backup found. No changes made.'}
 Write-Host "Restore candidate: $($backups[0].FullName)"
 if(-not $Apply){Write-Host 'Preview only. No changes made.';return}
 $before=Join-Path $backupDir ('Install-HarikiriSaisei.before-artwork-rollback-'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'.ps1')
 Copy-Item -LiteralPath $installer -Destination $before
 Copy-Item -LiteralPath $backups[0].FullName -Destination $installer -Force
 Write-Host "Restored installer. Pre-rollback backup: $before" -ForegroundColor Green
 return
}
$source=Get-Content -LiteralPath $installer -Raw
$tag='HARIKIRI_ARTWORK_FREE_V1'
if($source.Contains($tag)){Write-Host 'Artwork-free patch already present. No changes.';return}
if(-not $source.Contains('function Invoke-CMake(')){throw 'Expected CMake function missing. No changes made.'}
if(-not $source.Contains('$pick.Add_Click({')){throw 'Expected ROM picker missing. No changes made.'}
if(-not $source.Contains('games.json')){throw 'Game catalog loading missing. No changes made.'}
# Remove ONLY the existing cover function, preserving unrelated helpers.
$coverMatch=[regex]::Match($source,'(?m)^\s*function\s+Show-HarikiriCover\s*\(')
if($coverMatch.Success){
 $open=$source.IndexOf('{',$coverMatch.Index)
 $depth=0;$close=-1
 # Function is known to be simple and without brace characters in quoted strings;
 # if it isn't, refuse rather than risk a destructive rewrite.
 for($i=$open;$i -lt $source.Length;$i++){
  if($source[$i] -eq '{'){$depth++}
  elseif($source[$i] -eq '}'){$depth--;if($depth -eq 0){$close=$i;break}}
 }
 if($close -lt 0){throw 'Cover function boundaries not recognized. No changes made.'}
 $body=$source.Substring($coverMatch.Index,$close-$coverMatch.Index+1)
 if($body -notmatch 'HarikiriCover' -or $body -notmatch 'images'){
  throw 'Cover function differs from expected source. No changes made.'
 }
 $source=$source.Remove($coverMatch.Index,$close-$coverMatch.Index+1)
}
# Remove call to artwork handler from verified-ROM event; preserve hash checks and game selection.
$source=[regex]::Replace($source,';\s*Show-HarikiriCover\s*\(\[string\]\$script:selected\.id\)','')
# Remove the PictureBox initialization block if present. Limit removal to its assignment
# through the Controls.Add line, not other form controls.
$boxPattern='(?ms)^\s*\$script:HarikiriCover\s*=.*?^\s*\$form\.Controls\.Add\(\$script:HarikiriCover\)\s*\r?\n'
$boxMatches=[regex]::Matches($source,$boxPattern)
if($boxMatches.Count -gt 1){throw 'Multiple cover controls found; refusing ambiguous removal.'}
if($boxMatches.Count -eq 1){$source=[regex]::Replace($source,$boxPattern,'',1)}
# Remove optional cover copy, including older dictionary-based variants.
$copyBlock='(?ms)^\s*# HARIKIRI_POSTINSTALL_NULL_V1.*?^\s*if\(\$coverSource -and \(Test-Path -LiteralPath \$coverSource\)\)\{Copy-Item.*?\}\s*\r?\n'
$source=[regex]::Replace($source,$copyBlock,'')
$source=[regex]::Replace($source,'(?m)^\s*if\(Test-Path -LiteralPath \$coverSource\)\{Copy-Item.*?game\.ico.*?\}\s*\r?\n','')
# Optional shortcut icon reference is removed. Windows uses default executable icon.
$source=[regex]::Replace($source,'(?m)^\s*\$ico\s*=\s*Join-Path\s+\$installFolder\s+''game\.ico''\s*\r?\n','')
$source=[regex]::Replace($source,'(?m)^\s*if\(Test-Path -LiteralPath \$ico\)\{\$shortcut\.IconLocation=\$ico\}\s*\r?\n','')
$source=[regex]::Replace($source,'(?m)^\s*\$icon\s*=\s*Join-Path\s+\$installFolder\s+''game\.ico''\s*\r?\n','')
$source=[regex]::Replace($source,'(?m)^\s*if\(Test-Path -LiteralPath \$icon\)\{\$shortcut\.IconLocation=\$icon\}\s*\r?\n','')
# Ensure the public installer has no executable image lookup remaining.
$remaining=@(Select-String -InputObject $source -Pattern 'Show-HarikiriCover|HarikiriCover|HarikiriCovers|images\\|images/|game\.ico|\$coverSource|\$coverFile' -AllMatches)
if($remaining.Count){throw 'Artwork references remain after transformation. No changes made; review source manually.'}
$source="# $tag - optional game artwork removed for public source distribution`r`n"+$source
$tokens=$null;$parseErrors=$null
[Management.Automation.Language.Parser]::ParseInput($source,[ref]$tokens,[ref]$parseErrors)|Out-Null
if($parseErrors.Count){throw "Patched PowerShell syntax invalid: $($parseErrors[0].Message). No changes made."}
Write-Host 'Preview passed: ROM verification, build workflow and shortcut creation preserved.' -ForegroundColor Green
Write-Host 'Artwork preview, JPEG/ICO lookups and custom shortcut icons removed.'
Write-Host 'No files were deleted. Existing images and game installations remain untouched.'
if(-not $Apply){Write-Host 'PREVIEW ONLY. No files changed.';return}
New-Item -ItemType Directory -Force -Path $backupDir|Out-Null
$backup=Join-Path $backupDir ('Install-HarikiriSaisei.pre-artworkfree-'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'.ps1')
Copy-Item -LiteralPath $installer -Destination $backup
try{[IO.File]::WriteAllText($installer,$source,[Text.UTF8Encoding]::new($true))}
catch{Copy-Item -LiteralPath $backup -Destination $installer -Force;throw}
Write-Host "Artwork-free installer source saved. Backup: $backup" -ForegroundColor Green
Write-Host 'Next: test without images folder, inspect git diff, then explicitly stage the installer source.'
