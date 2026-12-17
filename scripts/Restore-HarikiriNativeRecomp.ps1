# Restore the native NESRecomp build/install backend while retaining later custom UI changes.
# Windows PowerShell 5.1. Run from HarikiriSaisei project root.
# Preview by default; -Apply backs up current file and patches only recognized sections.
param([switch]$Apply)
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei repository root.'}
$current=Join-Path $root 'Installer\Install-HarikiriSaisei.ps1'
$original=Join-Path $root '_local_builds\patch_backups\Install-HarikiriSaisei.pre-generic-20261213-111233.ps1'
if(-not(Test-Path -LiteralPath $current -PathType Leaf)){throw 'Current installer missing.'}
if(-not(Test-Path -LiteralPath $original -PathType Leaf)){throw 'Known pre-generic backup missing; no changes made.'}
$now=Get-Content -LiteralPath $current -Raw
$old=Get-Content -LiteralPath $original -Raw
if(-not $now.Contains('HARIKIRI_GENERIC_BACKEND_V1')){throw 'Generic backend marker absent; inspect before restoring.'}
if(-not $old.Contains('Invoke-CMake') -or -not $old.Contains('Build-PortableLauncher.ps1')){throw 'Backup does not contain expected native recompilation workflow.'}
$startNative='$module=Join-Path (Split-Path $script:root -Parent)'
$startGeneric='# HARIKIRI_GENERIC_BACKEND_V1'
$end='$doneMessage.Text=([string]$script:selected.title)'
function Span([string]$text,[string]$begin,[string]$finish){
 $a=$text.IndexOf($begin,[StringComparison]::Ordinal)
 if($a -lt 0){throw "Start anchor missing: $begin"}
 $b=$text.IndexOf($finish,$a,[StringComparison]::Ordinal)
 if($b -le $a){throw "End anchor missing: $finish"}
 return [pscustomobject]@{Start=$a;End=$b;Text=$text.Substring($a,$b-$a)}
}
$native=Span $old $startNative $end
$generic=Span $now $startGeneric $end
foreach($required in @('Invoke-CMake','Build-PortableLauncher.ps1','Add-HarikiriShortcuts')){
 if(-not $native.Text.Contains($required)){throw "Native backup missing $required"}
}
if(-not $generic.Text.Contains('Install-HarikiriGenericRuntime')){throw 'Current block does not match expected generic integration.'}
$updated=$now.Substring(0,$generic.Start)+$native.Text+$now.Substring($generic.End)
# Restore the native launcher contract in the shortcut helper and completion handler.
$genericShortcut='$launch=$script:lastInstalledExe'
$nativeShortcut="$"+'launch=Join-Path $installFolder '+"'Start-Harikiri.exe'"
if(-not $updated.Contains($genericShortcut)){throw 'Expected generic shortcut assignment missing.'}
$updated=$updated.Replace($genericShortcut,$nativeShortcut)
$genericLaunch='Start-Process -FilePath $script:lastInstalledExe -WorkingDirectory $script:lastInstalledFolder'
$nativeLaunch="Start-Process -FilePath (Join-Path `$script:lastInstalledFolder 'Harikiri Settings.exe') -WorkingDirectory `$script:lastInstalledFolder"
if(-not $updated.Contains($genericLaunch)){throw 'Expected generic completion launch missing.'}
$updated=$updated.Replace($genericLaunch,$nativeLaunch)
$genericDll="Join-Path (Join-Path `$script:lastInstalledFolder 'Runtime') 'SDL2.dll'"
$nativeDll="Join-Path `$script:lastInstalledFolder 'SDL2.dll'"
if(-not $updated.Contains($genericDll)){throw 'Expected generic completion DLL path missing.'}
$updated=$updated.Replace($genericDll,$nativeDll)
# Preserve suggested-folder checkbox and layout; restore accurate build wording.
$updated=$updated.Replace("'INSTALL GAME'","'BUILD + INSTALL'")
$updated=$updated.Replace('Verify your ROM and install your game using the included Windows runtime.','Verify your ROM, compile the corresponding Windows build, and install your game.')
$tokens=$null;$errors=$null
[Management.Automation.Language.Parser]::ParseInput($updated,[ref]$tokens,[ref]$errors)|Out-Null
if($errors.Count){throw "PowerShell parse error: $($errors[0].Message)"}
$nativeHash=(Get-FileHash -LiteralPath $original -Algorithm SHA256).Hash
$currentHash=(Get-FileHash -LiteralPath $current -Algorithm SHA256).Hash
Write-Host "Current installer SHA256: $currentHash"
Write-Host "Pre-generic backup SHA256: $nativeHash"
Write-Host 'Preview: native compilation block and launcher contract restored; current UI and destination checkbox retained.' -ForegroundColor Green
Write-Host 'Note: duplicate suggested-folder bug remains for separate correction. Do not install yet.' -ForegroundColor Yellow
if(-not $Apply){Write-Host 'No files changed.';return}
$backupDir=Join-Path $root '_local_builds\patch_backups'
New-Item -ItemType Directory -Force -Path $backupDir|Out-Null
$backup=Join-Path $backupDir ('Install-HarikiriSaisei.before-native-restore-'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'.ps1')
Copy-Item -LiteralPath $current -Destination $backup
try{[IO.File]::WriteAllText($current,$updated,[Text.UTF8Encoding]::new($true))}
catch{Copy-Item -LiteralPath $backup -Destination $current -Force;throw}
Write-Host "Native backend restored locally. Rollback backup: $backup" -ForegroundColor Green
Write-Host 'No Git changes were staged, committed or pushed.'
