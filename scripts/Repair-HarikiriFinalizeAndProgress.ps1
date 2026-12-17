# Harikiri Saisei: repair missing shortcut helper and make stage progress visibly active.
# Preview by default. -Apply backs up source; does not modify installed games.
param([switch]$Apply)
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei root.'}
$file=Join-Path $root 'Installer\Install-HarikiriSaisei.ps1'
if(-not(Test-Path -LiteralPath $file)){throw "Missing: $file"}
$s=Get-Content -LiteralPath $file -Raw
if($s.Contains('HARIKIRI_FINALIZE_PROGRESS_V3')){Write-Host 'Already patched.';return}
if(-not $s.Contains('Add-HarikiriShortcuts ([string]$script:selected.title) $target')){throw 'Expected shortcut invocation not found. No changes made.'}
if([regex]::IsMatch($s,'(?m)^\s*function\s+Add-HarikiriShortcuts\s*\(')){
 Write-Host 'Shortcut helper already defined; refusing to overwrite it. Diagnose its behavior separately.';return
}
$anchor='function Invoke-CMake('
if(-not $s.Contains($anchor)){throw 'CMake function anchor missing. No changes made.'}
$helper=@'
# HARIKIRI_FINALIZE_PROGRESS_V3: optional shortcuts cannot invalidate a completed game install.
function Add-HarikiriShortcuts([string]$gameName,[string]$installFolder){
 $launch=Join-Path $installFolder 'Start-Harikiri.exe'
 if(-not(Test-Path -LiteralPath $launch)){Write-Warning 'Game launcher missing; no shortcuts created.';return}
 $shell=New-Object -ComObject WScript.Shell
 $targets=@()
 if($null -ne $script:HarikiriDesktop -and $script:HarikiriDesktop.Checked){
  $targets+=Join-Path ([Environment]::GetFolderPath('Desktop')) ($gameName+'.lnk')
 }
 if($null -ne $script:HarikiriStartMenu -and $script:HarikiriStartMenu.Checked){
  $menu=Join-Path ([Environment]::GetFolderPath('Programs')) 'Harikiri Saisei'
  if(-not(Test-Path -LiteralPath $menu)){New-Item -ItemType Directory -Path $menu -Force|Out-Null}
  $targets+=Join-Path $menu ($gameName+'.lnk')
 }
 foreach($link in $targets){
  if(Test-Path -LiteralPath $link){Write-Warning "Shortcut exists; preserved: $link";continue}
  try{
   $shortcut=$shell.CreateShortcut($link)
   $shortcut.TargetPath=$launch
   $shortcut.WorkingDirectory=$installFolder
   $shortcut.Description='Start '+$gameName
   $ico=Join-Path $installFolder 'game.ico'
   if(Test-Path -LiteralPath $ico){$shortcut.IconLocation=$ico}
   $shortcut.Save()
  }catch{Write-Warning "Shortcut not created: $link ($($_.Exception.Message))"}
 }
}
'@
$s=$s.Replace($anchor,$helper+"`r`n"+$anchor)
# Progress animation overlays a moving marquee only while busy, independent of stage percentage.
$progressAnchor='function Invoke-CMake('
$progress=@'
# Activity stripe: motion during long compile steps; not a fake compiler percentage.
$script:HarikiriActivityStripe=New-Object Windows.Forms.ProgressBar
$script:HarikiriActivityStripe.Name='HarikiriActivityStripe'
$script:HarikiriActivityStripe.Style=[Windows.Forms.ProgressBarStyle]::Marquee
$script:HarikiriActivityStripe.MarqueeAnimationSpeed=28
$script:HarikiriActivityStripe.SetBounds(27,550,660,7)
$script:HarikiriActivityStripe.Visible=$false
$form.Controls.Add($script:HarikiriActivityStripe)
function Set-HarikiriStripe([bool]$active){
 $script:HarikiriActivityStripe.Visible=$active
 if($active){$script:HarikiriActivityStripe.BringToFront()}
 [Windows.Forms.Application]::DoEvents()
}
'@
$s=$s.Replace($progressAnchor,$progress+"`r`n"+$progressAnchor)
# Toggle stripe when the existing determinate progress function is called.
$progressFunc='function Set-HarikiriProgress([int]$value,[string]$message){'
if(-not $s.Contains($progressFunc)){throw 'Expected progress milestone handler missing. No changes made.'}
$s=$s.Replace($progressFunc,$progressFunc+"`r`n Set-HarikiriStripe (`$value -gt 0 -and `$value -lt 100)")
# Avoid a misleading 100% on errors: failure catch resets activity only.
$catchAnchor='Show-Error "$detail`r`n`r`nError log: $log"'
if($s.Contains($catchAnchor)){$s=$s.Replace($catchAnchor,'Set-HarikiriStripe $false'+"`r`n "+$catchAnchor)}
# Parse check; no game or destination file changes.
$tokens=$null;$errs=$null
[Management.Automation.Language.Parser]::ParseInput($s,[ref]$tokens,[ref]$errs)|Out-Null
if($errs.Count){throw "PowerShell syntax error: $($errs[0].Message). No changes made."}
Write-Host 'Preview OK: missing shortcut function restored, collisions skipped, animated stripe added.'
Write-Host 'Milestone percentage remains honest; the stripe moves while compilation is active.'
if(-not $Apply){Write-Host 'No files changed.';return}
$backupDir=Join-Path $root '_local_builds\patch_backups'
New-Item -ItemType Directory -Force -Path $backupDir|Out-Null
$backup=Join-Path $backupDir ('Install-HarikiriSaisei.pre-finalize-progress-'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'.ps1')
Copy-Item -LiteralPath $file -Destination $backup
try{[IO.File]::WriteAllText($file,$s,[Text.UTF8Encoding]::new($true))}
catch{Copy-Item -LiteralPath $backup -Destination $file -Force;throw}
Write-Host "Patched installer. Backup: $backup" -ForegroundColor Green
