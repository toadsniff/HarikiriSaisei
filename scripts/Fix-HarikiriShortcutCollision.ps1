# Run from HarikiriSaisei root. Preview by default, -Apply to update installer source.
# Existing shortcuts are never overwritten, removed, or modified.
param([switch]$Apply)
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei root.'}
$installer=Join-Path $root 'Installer\Install-HarikiriSaisei.ps1'
if(-not(Test-Path -LiteralPath $installer)){throw 'Installer script missing.'}
$original=Get-Content -LiteralPath $installer -Raw
$needle='if(Test-Path -LiteralPath $link){throw "Shortcut already exists: $link"}'
$matches=[regex]::Matches($original,[regex]::Escape($needle)).Count
if($matches -ne 1){throw "Expected one shortcut collision guard, found $matches. No changes made."}
# Continue on a collision. The existing shortcut remains exactly as it was.
# A collision must never convert a successful game installation into a failure.
$replacement='if(Test-Path -LiteralPath $link){Write-Warning "Shortcut exists; preserved without changes: $link";continue}'
$updated=$original.Replace($needle,$replacement)
$tokens=$null;$errors=$null
[Management.Automation.Language.Parser]::ParseInput($updated,[ref]$tokens,[ref]$errors)|Out-Null
if($errors.Count){throw "PowerShell syntax error: $($errors[0].Message). No changes made."}
Write-Host 'Preview OK: existing shortcuts will be preserved; other selected shortcuts will still be created.'
if(-not $Apply){Write-Host 'No files changed.';return}
$dir=Join-Path $root '_local_builds\patch_backups'
New-Item -ItemType Directory -Path $dir -Force|Out-Null
$backup=Join-Path $dir ('Install-HarikiriSaisei.pre-shortcut-collision-'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'.ps1')
Copy-Item -LiteralPath $installer -Destination $backup
try{[IO.File]::WriteAllText($installer,$updated,[Text.UTF8Encoding]::new($true))}
catch{Copy-Item -LiteralPath $backup -Destination $installer -Force;throw}
Write-Host "Patched installer. Backup: $backup" -ForegroundColor Green
Write-Host 'Existing installed games and shortcuts were not modified.'
