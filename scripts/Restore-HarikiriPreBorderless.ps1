# Restore the EXACT installer source saved before borderless-default experimentation.
# Windows PowerShell 5.1. Run from HarikiriSaisei project root.
# Preview by default. To restore, pass -BackupPath and -Apply.
# Never touches installed games, ROMs, saves, native source, or Git.
param([string]$BackupPath='', [switch]$Apply)
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if ((Split-Path $root -Leaf) -ne 'HarikiriSaisei') { throw 'Run from HarikiriSaisei project root.' }
$target=Join-Path $root 'Installer\Install-HarikiriSaisei.ps1'
if (-not (Test-Path -LiteralPath $target -PathType Leaf)) { throw "Missing installer: $target" }
$patterns=@(
 'Install-HarikiriSaisei.before-borderless-*.ps1',
 'Install-HarikiriSaisei.before-borderless-pipeline-repair-*.ps1',
 'Install-HarikiriSaisei.before-windowed-default-*.ps1'
)
$candidates=@(foreach($pattern in $patterns){Get-ChildItem -LiteralPath $root -Filter $pattern -File -ErrorAction SilentlyContinue})
$candidates=@($candidates | Sort-Object LastWriteTime -Descending -Unique)
Write-Host '=== CURRENT INSTALLER ===' -ForegroundColor Cyan
Get-FileHash -LiteralPath $target -Algorithm SHA256 | Select-Object Path,Hash | Format-List
Write-Host '=== AVAILABLE BACKUPS ===' -ForegroundColor Cyan
if(-not $candidates.Count){Write-Host 'No matching borderless backups in project root.'}
foreach($item in $candidates){
 $text=Get-Content -LiteralPath $item.FullName -Raw
 [pscustomobject]@{
  Name=$item.Name
  Modified=$item.LastWriteTime
  SHA256=(Get-FileHash -LiteralPath $item.FullName -Algorithm SHA256).Hash
  BorderlessRootDefault=($text.Contains("'Fullscreen = 1'"))
  AddedRuntimeConfigBlock=$text.Contains('$runtimeConfig=Join-Path $runtimeStage')
  KoushienSaveFix=$text.Contains('HARIKIRI_KOSHIEN_V141_SAVE_PATH')
  SharedLauncher=$text.Contains('function Get-HarikiriLauncherName')
 } | Format-List
}
if(-not $BackupPath){
 Write-Host 'PREVIEW ONLY. Select the backup from BEFORE the first borderless-default patch.'
 Write-Host 'Then run with -BackupPath ".\<exact-backup-name>.ps1" -Apply.'
 return
}
$backup=(Resolve-Path -LiteralPath $BackupPath -ErrorAction Stop).Path
if(-not (@($candidates | Where-Object {$_.FullName -eq $backup}).Count -eq 1)){
 throw 'BackupPath must be one of the listed project-root borderless backups.'
}
$tokens=$null;$errors=$null
[Management.Automation.Language.Parser]::ParseFile($backup,[ref]$tokens,[ref]$errors)|Out-Null
if($errors.Count){throw "Selected backup has PowerShell syntax errors: $($errors[0].Message)"}
Write-Host "SELECTED: $backup" -ForegroundColor Green
Write-Host 'The entire installer script will be restored exactly. Changes made AFTER this backup will be removed.'
if(-not $Apply){Write-Host 'No files changed.';return}
$now=Join-Path $root ('Install-HarikiriSaisei.before-exact-restore-'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'.ps1')
Copy-Item -LiteralPath $target -Destination $now -ErrorAction Stop
try{
 Copy-Item -LiteralPath $backup -Destination $target -Force -ErrorAction Stop
 if((Get-FileHash -LiteralPath $target -Algorithm SHA256).Hash -ne (Get-FileHash -LiteralPath $backup -Algorithm SHA256).Hash){throw 'Restored hash mismatch.'}
}catch{Copy-Item -LiteralPath $now -Destination $target -Force;throw}
Write-Host 'RESTORED EXACT BACKUP.' -ForegroundColor Green
Write-Host "CURRENT-VERSION SAFETY COPY: $now"
Write-Host 'Close the stalled installer; launch a fresh installer and test packaging in a new empty destination.'
