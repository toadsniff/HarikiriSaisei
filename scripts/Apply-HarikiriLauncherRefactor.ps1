# Run from HarikiriSaisei project root. Preview default, -Apply to update source.
param([switch]$Apply)
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei root.'}
$replacement=Join-Path $PSScriptRoot 'Build-PortableLauncher-Refactored.ps1'
$builder=Join-Path $root 'Installer\Build-PortableLauncher.ps1'
$installer=Join-Path $root 'Installer\Install-HarikiriSaisei.ps1'
foreach($p in @($replacement,$builder,$installer)){if(-not(Test-Path -LiteralPath $p)){throw "Missing: $p"}}
$source=Get-Content -LiteralPath $installer -Raw
$old='Start-Process -FilePath $script:lastInstalledExe -WorkingDirectory $script:lastInstalledFolder'
$settings="Start-Process -FilePath (Join-Path `$script:lastInstalledFolder 'Harikiri Settings.exe') -WorkingDirectory `$script:lastInstalledFolder"
$oldCount=[regex]::Matches($source,[regex]::Escape($old)).Count
$settingsCount=[regex]::Matches($source,[regex]::Escape($settings)).Count
if($oldCount -eq 1){$source=$source.Replace($old,$settings)}
elseif($settingsCount -eq 1){Write-Host 'Installer Start game already targets Settings.exe.'}
else{throw 'Installer Start game handler is not recognized. No changes made.'}
$expected="if(-not(Test-Path -LiteralPath (Join-Path `$target 'Start-Harikiri.exe'))){throw 'Installed portable launcher missing.'}"
if(-not $source.Contains($expected)){throw 'Installer staging validation marker missing. No changes made.'}
$additional="`r`n  if(-not(Test-Path -LiteralPath (Join-Path `$target 'Harikiri Settings.exe'))){throw 'Installed Settings executable missing.'}"
if(-not $source.Contains('Installed Settings executable missing.')){$source=$source.Replace($expected,$expected+$additional)}
# Optional existing shortcut code: point ordinary shortcuts at Start-Harikiri, not Settings.
$shortcutOld="`$launch=Join-Path `$installFolder 'Harikiri Settings.exe'"
if($source.Contains($shortcutOld)){$source=$source.Replace($shortcutOld,"`$launch=Join-Path `$installFolder 'Start-Harikiri.exe'")}
foreach($p in @($replacement)){
 $tokens=$null;$errs=$null
 [Management.Automation.Language.Parser]::ParseFile($p,[ref]$tokens,[ref]$errs)|Out-Null
 if($errs.Count){throw "Replacement builder syntax invalid: $($errs[0].Message)"}
}
$tokens=$null;$errs=$null
[Management.Automation.Language.Parser]::ParseInput($source,[ref]$tokens,[ref]$errs)|Out-Null
if($errs.Count){throw "Installer syntax invalid: $($errs[0].Message)"}
Write-Host 'Preview passed: separate Settings and Start launchers; installer handoff and artifact checks updated.'
if(-not $Apply){Write-Host 'No files changed.';return}
$backups=Join-Path $root '_local_builds\patch_backups'
New-Item -ItemType Directory -Force -Path $backups|Out-Null
$stamp=Get-Date -Format 'yyyyMMdd-HHmmss'
$bb=Join-Path $backups "Build-PortableLauncher.pre-refactor-$stamp.ps1"
$ib=Join-Path $backups "Install-HarikiriSaisei.pre-refactor-$stamp.ps1"
Copy-Item -LiteralPath $builder -Destination $bb
Copy-Item -LiteralPath $installer -Destination $ib
try{
 Copy-Item -LiteralPath $replacement -Destination $builder -Force
 [IO.File]::WriteAllText($installer,$source,[Text.UTF8Encoding]::new($true))
}catch{
 Copy-Item -LiteralPath $bb -Destination $builder -Force
 Copy-Item -LiteralPath $ib -Destination $installer -Force
 throw
}
Write-Host 'Source refactor applied. Existing installed games unchanged.' -ForegroundColor Green
Write-Host "Backups: $bb ; $ib"
