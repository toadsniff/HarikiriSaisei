# Harikiri Saisei: guarded integration of generic runtime into ORIGINAL WinForms installer.
# Run from HarikiriSaisei root. Preview by default; -Apply backs up original.
# Does not change game installations or the generic runtime. -Rollback -Apply restores backup.
param([switch]$Apply,[switch]$Rollback)
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei root.'}
$installer=Join-Path $root 'Installer\Install-HarikiriSaisei.ps1'
$backend=Join-Path $root 'CompilerFreeIntegration\Install-HarikiriGenericRuntime.ps1'
$backupDir=Join-Path $root '_local_builds\patch_backups'
if(-not(Test-Path -LiteralPath $installer -PathType Leaf)){throw 'Custom installer missing.'}
if($Rollback){
 $previous=@(Get-ChildItem -LiteralPath $backupDir -Filter 'Install-HarikiriSaisei.pre-generic-*.ps1' -File -ErrorAction SilentlyContinue|Sort-Object LastWriteTime -Descending)
 if(-not $previous.Count){throw 'No matching generic integration backup.'}
 Write-Host "Restore candidate: $($previous[0].FullName)"
 if(-not $Apply){return}
 Copy-Item -LiteralPath $installer -Destination (Join-Path $backupDir ('Install-HarikiriSaisei.before-generic-rollback-'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'.ps1'))
 Copy-Item -LiteralPath $previous[0].FullName -Destination $installer -Force
 Write-Host 'Original custom installer restored. Existing games untouched.' -ForegroundColor Green
 return
}
if(-not(Test-Path -LiteralPath $backend -PathType Leaf)){throw "Backend missing: $backend"}
$s=Get-Content -LiteralPath $installer -Raw
if($s.Contains('HARIKIRI_GENERIC_BACKEND_V1')){Write-Host 'Already integrated.';return}
$expected='A1EA42F823CE0B442AF33277737A1E9386EB2FB0FB1F0AF6A4DCE77F71AC8B4D'
$actual=(Get-FileHash -LiteralPath $installer -Algorithm SHA256).Hash
if($actual -ne $expected){throw "Installer revision differs from inspected SHA-256. Expected $expected, got $actual. No changes made."}
$begin='$module=Join-Path (Split-Path $script:root -Parent)'
$end='$doneMessage.Text=([string]$script:selected.title)'
$start=$s.IndexOf($begin)
$stop=$s.IndexOf($end,$start)
if($start -lt 0 -or $stop -le $start){throw 'Build/install section anchors missing. No changes made.'}
$old=$s.Substring($start,$stop-$start)
foreach($token in @('Invoke-CMake','Build-PortableLauncher.ps1','Add-HarikiriShortcuts')){if(-not $old.Contains($token)){throw "Expected old build marker missing: $token"}}
$replacement=@'
   # HARIKIRI_GENERIC_BACKEND_V1 - use generic ROM-independent runtime, no compilation.
   $backendPath=Join-Path $script:root 'CompilerFreeIntegration\Install-HarikiriGenericRuntime.ps1'
   if(-not(Test-Path -LiteralPath $backendPath)){throw 'Compiler-free backend missing from release.'}
   . $backendPath
   $payload=Join-Path $script:root 'Runtime'
   $template=Join-Path $payload 'LauncherTemplate.dat'
   $result=Install-HarikiriGenericRuntime -RomPath $script:rom -GameId ([string]$script:selected.id) -Destination $target -CatalogPath (Join-Path $script:root 'Installer\games.json') -PayloadDirectory $payload -LauncherTemplate $template -ProgressCallback {
    param($percent,$message)
    Set-HarikiriProgress ([int]$percent) ([string]$message)
   }
   $script:lastInstalledExe=$result.Launcher
   $script:lastInstalledFolder=$result.Destination
   Set-HarikiriProgress 95 'Files installed; finalizing...'
   Add-HarikiriShortcuts ([string]$script:selected.title) $target
'@
$s=$s.Substring(0,$start)+$replacement+"`r`n   "+$s.Substring($stop)
# Existing completion button must launch returned launcher, not obsolete Settings.exe.
$oldStart="Start-Process -FilePath (Join-Path `$script:lastInstalledFolder 'Harikiri Settings.exe') -WorkingDirectory `$script:lastInstalledFolder"
$newStart='Start-Process -FilePath $script:lastInstalledExe -WorkingDirectory $script:lastInstalledFolder'
if(-not $s.Contains($oldStart)){throw 'Existing completion launch handler not recognized. No changes made.'}
$s=$s.Replace($oldStart,$newStart)
# Old completion validation requires SDL2.dll at root; new runtime stores it under Runtime.
$oldDll="Join-Path `$script:lastInstalledFolder 'SDL2.dll'"
if(-not $s.Contains($oldDll)){throw 'Expected completion DLL guard missing. No changes made.'}
$s=$s.Replace($oldDll,"Join-Path (Join-Path `$script:lastInstalledFolder 'Runtime') 'SDL2.dll'")
# Shortcuts must point at the game-specific launcher stored in lastInstalledExe.
$oldShortcut="`$launch=Join-Path `$installFolder 'Start-Harikiri.exe'"
if(-not $s.Contains($oldShortcut)){throw 'Shortcut helper anchor missing. No changes made.'}
$s=$s.Replace($oldShortcut,'$launch=$script:lastInstalledExe')
# Dot-sourced backend path is intentionally a release-relative path.
$tokens=$null;$errs=$null
[Management.Automation.Language.Parser]::ParseInput($s,[ref]$tokens,[ref]$errs)|Out-Null
if($errs.Count){throw "PowerShell parse error: $($errs[0].Message). No changes made."}
Write-Host 'Preview passed: custom UI preserved, build block replaced, completion/shortcuts retargeted.' -ForegroundColor Green
Write-Host 'The original installer and existing installations are unchanged during preview.'
if(-not $Apply){return}
New-Item -ItemType Directory -Force -Path $backupDir|Out-Null
$backup=Join-Path $backupDir ('Install-HarikiriSaisei.pre-generic-'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'.ps1')
Copy-Item -LiteralPath $installer -Destination $backup
try{[IO.File]::WriteAllText($installer,$s,[Text.UTF8Encoding]::new($true))}
catch{Copy-Item -LiteralPath $backup -Destination $installer -Force;throw}
Write-Host "Integrated generic backend. Backup: $backup" -ForegroundColor Green
Write-Host 'Test in a NEW empty folder. No Git commit or public release was performed.'
