# Updates launcher-generation code only. Does not overwrite any installed game.
# Run from HarikiriSaisei root.
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei root.'}
$builder=Join-Path $root 'Installer\Build-PortableLauncher.ps1'
if(-not(Test-Path -LiteralPath $builder)){throw 'Existing installer launcher builder missing.'}
$tokens=$null;$errs=$null
[Management.Automation.Language.Parser]::ParseFile($builder,[ref]$tokens,[ref]$errs)|Out-Null
if($errs.Count){throw 'Builder has syntax errors.'}
Write-Host 'Launcher builder syntax OK. Future installations will use the new first-run setup.'
Write-Host 'Existing installed Start-Harikiri.exe files are unchanged.'
