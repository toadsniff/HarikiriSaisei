# Harikiri Saisei - remove risky runtime-config staging block, preserve borderless preference.
# Windows PowerShell 5.1; run from HarikiriSaisei project root.
# Preview default; -Apply backs up installer in project root.
param([switch]$Apply)
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei project root.'}
$file=Join-Path $root 'Installer\Install-HarikiriSaisei.ps1'
if(-not(Test-Path -LiteralPath $file -PathType Leaf)){throw "Missing: $file"}
$s=Get-Content -LiteralPath $file -Raw
$marker='HARIKIRI_BORDERLESS_PIPELINE_REPAIR_V1'
if($s.Contains($marker)){Write-Host 'Already repaired.';return}
# Remove only the exact block introduced by Set-HarikiriBorderlessDefault.ps1.
# The native runtime's existing config writer remains responsible for its own full config.
$pattern='(?ms)^[ \t]*# New-install runtime default: borderless desktop \(SDL fullscreen mode 1\)\.\r?\n[ \t]*# Do not overwrite a runtime config already supplied by an existing installation\.\r?\n[ \t]*\$runtimeConfig=Join-Path \$runtimeStage ''config\.ini''\r?\n[ \t]*if\(-not\(Test-Path -LiteralPath \$runtimeConfig -PathType Leaf\)\)\{\r?\n[ \t]*@\(''\[Display\]'',''Fullscreen = 1'',''WindowScale = 3'',''IntegerScale = 1'',''VSync = 1'',\r?\n[ \t]*''\[Launcher\]'',''SkipLauncher = 1''\) \|\r?\n[ \t]*Set-Content -LiteralPath \$runtimeConfig -Encoding ASCII -ErrorAction Stop\r?\n[ \t]*\}\r?\n'
$matches=[regex]::Matches($s,$pattern)
if($matches.Count -ne 1){throw "Expected one exact added runtime-config block, found $($matches.Count). No changes."}
$patched=[regex]::Replace($s,$pattern,('# '+$marker+' - runtime config creation removed; preserve native settings writer.'+"`r`n"),1)
# Root config remains a desired preference; do not create or overwrite runtime config at packaging time.
$rootDefault="@('[Display]','Fullscreen = 1','WindowScale = 3','[Launcher]','SkipLauncher = 1')"
if(-not $patched.Contains($rootDefault)){throw 'Expected root borderless preference missing. No changes.'}
if($patched.Contains('$runtimeConfig=Join-Path $runtimeStage')){throw 'Runtime staging block remains; abort.'}
$tokens=$null;$errors=$null
[Management.Automation.Language.Parser]::ParseInput($patched,[ref]$tokens,[ref]$errors)|Out-Null
if($errors.Count){throw "Patched installer syntax error: $($errors[0].Message)"}
Write-Host 'PREVIEW PASS: remove the added runtime config creation block only.' -ForegroundColor Green
Write-Host 'Root borderless preference Fullscreen=1 retained; native runtime/settings code unchanged.'
Write-Warning 'This does not yet synchronize DisplaySettings.exe with runtime/config.ini. Test packaging before changing the settings writer.'
if(-not $Apply){Write-Host 'No files changed.';return}
$backup=Join-Path $root ('Install-HarikiriSaisei.before-borderless-pipeline-repair-'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'.ps1')
Copy-Item -LiteralPath $file -Destination $backup -ErrorAction Stop
try{
 [IO.File]::WriteAllText($file,$patched,[Text.UTF8Encoding]::new($true))
 if(-not ([IO.File]::ReadAllText($file)).Contains($marker)){throw 'Read-back verification failed.'}
}catch{Copy-Item -LiteralPath $backup -Destination $file -Force;throw}
Write-Host "PATCHED: $file" -ForegroundColor Green
Write-Host "BACKUP: $backup"
Write-Host 'Next: isolated install test to verify 80% packaging completes before modifying DisplaySettings writer.'
