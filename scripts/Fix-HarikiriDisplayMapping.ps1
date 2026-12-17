# Patch future launcher builds to use NESRecomp's verified 0/1/2 display modes.
# Run from HarikiriSaisei root. Preview by default; -Apply backs up source.
param([switch]$Apply)
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei root.'}
$path=Join-Path $root 'Installer\Build-PortableLauncher.ps1'
if(-not(Test-Path -LiteralPath $path)){throw "Missing launcher builder: $path"}
$s=Get-Content -LiteralPath $path -Raw
$old='SetNativeOption("Display","Fullscreen",mode=="fullscreen"?"1":"0");'
$old2='WriteConfig("Display","Fullscreen",mode=="fullscreen"?"1":"0");'
$new='SetNativeOption("Display","Fullscreen",mode=="fullscreen"?"2":(mode=="borderless"?"1":"0"));'
$new2='WriteConfig("Display","Fullscreen",mode=="fullscreen"?"2":(mode=="borderless"?"1":"0"));'
$found=0
if($s.Contains($old)){$s=$s.Replace($old,$new);$found++}
if($s.Contains($old2)){$s=$s.Replace($old2,$new2);$found++}
if($found -ne 1){throw "Expected exactly one recognized display-mode writer, found $found. No changes made."}
$tokens=$null;$errors=$null
[Management.Automation.Language.Parser]::ParseInput($s,[ref]$tokens,[ref]$errors)|Out-Null
if($errors.Count){throw "PowerShell syntax error: $($errors[0].Message). No changes made."}
Write-Host 'Mapping: Windowed=0; Borderless desktop fullscreen=1; Exclusive fullscreen=2.'
Write-Host 'Existing WindowScale 2x/3x/4x logic is preserved.'
if(-not $Apply){Write-Host 'Preview only. No files changed.';return}
$backups=Join-Path $root '_local_builds\patch_backups'
New-Item -ItemType Directory -Path $backups -Force|Out-Null
$backup=Join-Path $backups ('Build-PortableLauncher.pre-mode-map-'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'.ps1')
Copy-Item -LiteralPath $path -Destination $backup
try{[IO.File]::WriteAllText($path,$s,[Text.UTF8Encoding]::new($true))}
catch{Copy-Item -LiteralPath $backup -Destination $path -Force;throw}
Write-Host "Patched future launcher builds. Backup: $backup" -ForegroundColor Green
Write-Host 'Installed executables are unchanged. Test with a new Stadium 3 installation.'
