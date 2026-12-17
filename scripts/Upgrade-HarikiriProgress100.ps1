# Harikiri Saisei - determinate installation progress (completed-stage milestones).
# Run from project root. Preview by default; -Apply updates installer source with backup.
param([switch]$Apply)
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei root.'}
$file=Join-Path $root 'Installer\Install-HarikiriSaisei.ps1'
if(-not(Test-Path -LiteralPath $file)){throw 'Installer source not found.'}
$src=Get-Content -LiteralPath $file -Raw
if($src.Contains('HARIKIRI_PROGRESS_100_V2')){Write-Host 'Already patched.';return}
# Must be current installer with the existing marquee progress bar and install stages.
if(-not $src.Contains('$script:HarikiriActivityBar')){throw 'Expected installer progress bar missing. No changes made.'}
if(-not $src.Contains('function Set-HarikiriActivity')){throw 'Existing progress handler missing. No changes made.'}
$start=$src.IndexOf('function Set-HarikiriActivity(')
$next=$src.IndexOf('function Invoke-CMake(',$start)
if($start -lt 0 -or $next -lt 0){throw 'Progress function boundaries not recognized. No changes made.'}
$replacement=@'
# HARIKIRI_PROGRESS_100_V2: percentages represent completed workflow stages, not compiler work units.
$script:HarikiriActivityBar.Style=[Windows.Forms.ProgressBarStyle]::Continuous
$script:HarikiriActivityBar.MarqueeAnimationSpeed=0
$script:HarikiriActivityBar.Minimum=0
$script:HarikiriActivityBar.Maximum=100
$script:HarikiriActivityBar.Value=0
$script:HarikiriProgressValue=0
function Set-HarikiriProgress([int]$value,[string]$message){
 $value=[Math]::Max(0,[Math]::Min(100,$value))
 $script:HarikiriProgressValue=$value
 $script:HarikiriActivityBar.Visible=$true
 $script:HarikiriActivityBar.Value=$value
 $script:HarikiriActivityBar.BringToFront()
 Set-Status ("$message ($value% of installation stages completed)")
 [Windows.Forms.Application]::DoEvents()
}
function Set-HarikiriActivity([bool]$active,[string]$message){
 if(-not $active){
  if($message -match 'complete') {Set-HarikiriProgress 100 $message}
  else {Set-Status $message}
  return
 }
 if($message -match 'Configuring'){Set-HarikiriProgress 10 $message}
 elseif($message -match 'Compiling'){Set-HarikiriProgress 30 $message}
 else {Set-HarikiriProgress $script:HarikiriProgressValue $message}
}
'@
$updated=$src.Substring(0,$start)+$replacement+"`r`n"+$src.Substring($next)
# Mark the end of actual compilation and start of packaging; no time-based fake increments.
$compileSuccess='if($code -ne 0){throw "Compilation failed (exit $code). See $stage\build.log"}'
if(-not $updated.Contains($compileSuccess)){throw 'Expected compilation completion marker missing. No changes made.'}
$updated=$updated.Replace($compileSuccess,$compileSuccess+"`r`n  Set-HarikiriProgress 80 'Compilation complete; packaging files...'")
$installMarker='$script:lastInstalledFolder=$target'
if(-not $updated.Contains($installMarker)){throw 'Expected installation completion marker missing. No changes made.'}
$updated=$updated.Replace($installMarker,$installMarker+"`r`n  Set-HarikiriProgress 95 'Files installed; finalizing...'")
# Reset progress when a new installation begins, if this handler is present.
$startMarker='$script:busy=$true;$install.Enabled=$false;$pick.Enabled=$false'
if(-not $updated.Contains($startMarker)){throw 'Expected Build + Install handler missing. No changes made.'}
$updated=$updated.Replace($startMarker,$startMarker+"`r`n Set-HarikiriProgress 0 'Starting installation...'")
$tokens=$null;$errs=$null
[Management.Automation.Language.Parser]::ParseInput($updated,[ref]$tokens,[ref]$errs)|Out-Null
if($errs.Count){throw "PowerShell syntax error: $($errs[0].Message). No changes made."}
Write-Host 'Preview OK: 0 -> 10 configure -> 30 compile -> 80 package -> 95 finalize -> 100 complete.'
Write-Host 'The bar advances on completed milestones; it does not claim live compiler percentage.'
if(-not $Apply){Write-Host 'No files changed.';return}
$dir=Join-Path $root '_local_builds\patch_backups'
New-Item -ItemType Directory -Force -Path $dir|Out-Null
$backup=Join-Path $dir ('Install-HarikiriSaisei.pre-progress100-'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'.ps1')
Copy-Item -LiteralPath $file -Destination $backup
try{[IO.File]::WriteAllText($file,$updated,[Text.UTF8Encoding]::new($true))}
catch{Copy-Item -LiteralPath $backup -Destination $file -Force;throw}
Write-Host "Progress bar updated. Backup: $backup" -ForegroundColor Green
