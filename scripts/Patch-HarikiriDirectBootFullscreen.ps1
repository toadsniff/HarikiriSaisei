# Harikiri Saisei - consolidated direct-boot / native fullscreen source patch
# Run from project root. Preview is default; -Apply updates future launcher builds only.
param([switch]$Apply,[switch]$Rollback)
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from the HarikiriSaisei project root.'}
$builder=Join-Path $root 'Installer\Build-PortableLauncher.ps1'
$backups=Join-Path $root '_local_builds\patch_backups'
if(-not(Test-Path -LiteralPath $builder -PathType Leaf)){throw "Builder not found: $builder"}
if($Rollback){
 $previous=@(Get-ChildItem -LiteralPath $backups -File -Filter 'Build-PortableLauncher.pre-directboot-*.ps1' -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending)
 if($previous.Count -lt 1){throw 'No matching backup available; nothing changed.'}
 if(-not $Apply){Write-Host "Rollback preview: $($previous[0].FullName)";return}
 $stamp=Get-Date -Format 'yyyyMMdd-HHmmss'
 Copy-Item -LiteralPath $builder -Destination (Join-Path $backups "Build-PortableLauncher.before-rollback-$stamp.ps1")
 Copy-Item -LiteralPath $previous[0].FullName -Destination $builder -Force
 Write-Host "Restored launcher builder from $($previous[0].FullName)" -ForegroundColor Green
 return
}
$source=Get-Content -LiteralPath $builder -Raw
$changes=[Collections.Generic.List[string]]::new()
# This builder generates C#; target the C# process start, not unrelated PowerShell Start-Process calls.
$needle='psi.WorkingDirectory=Home;psi.UseShellExecute=false;'
$envStatement='psi.EnvironmentVariables["NESRECOMP_NO_LAUNCHER"]="1";'
if(-not $source.Contains($envStatement)){
 $count=[regex]::Matches($source,[regex]::Escape($needle)).Count
 if($count -ne 1){throw "Expected one C# native process-start marker; found $count. No changes made."}
 $source=$source.Replace($needle,$needle+"`r`n   // NESRecomp cyc_sdl.c: bypass pre-game dashboard; keep in-game overlay.`r`n   "+$envStatement)
 $changes.Add('Set NESRECOMP_NO_LAUNCHER=1 on native child process')
}
# Ensure the generated C# writes the actual sectioned NESRecomp keys.
$correctLauncher='SetNativeOption("Launcher","SkipLauncher","1");'
$correctDisplay='SetNativeOption("Display","Fullscreen",mode=="fullscreen"?"1":"0");'
if(-not $source.Contains($correctLauncher)){
 if($source.Contains('SetNativeOption("skip_launcher","1");')){
  throw 'Old single-key configuration writer detected. Update the builder to section-aware config handling first; no changes made.'
 }
 throw 'Section-aware [Launcher] SkipLauncher writer missing. No changes made.'
}
if(-not $source.Contains($correctDisplay)){
 throw 'Section-aware [Display] Fullscreen writer missing. No changes made.'
}
# Native fullscreen is set before Process.Start; confirm this ordering in the C# template.
$displayIndex=$source.IndexOf($correctDisplay)
$startIndex=$source.IndexOf('Process.Start(psi)')
if($startIndex -lt 0 -or $displayIndex -gt $startIndex){throw 'Fullscreen configuration is not written before native process launch. No changes made.'}
# Confirm ROM is still passed to the native runtime; no ROM picker needed.
if($source -notmatch 'GetManifestResourceStream\("HarikiriCartridge"\)' -or $source -notmatch 'psi\.Arguments'){
 throw 'Embedded ROM or native argument handoff missing. No changes made.'
}
# Confirm recomp-ui remains linked: this script must not edit the engine or the installer CMake integration.
$installer=Join-Path $root 'Installer\Install-HarikiriSaisei.ps1'
if(-not(Test-Path -LiteralPath $installer)){throw 'Installer source missing.'}
$installerText=Get-Content -LiteralPath $installer -Raw
if($installerText.Contains('-DNESRECOMP_RECOMP_UI=OFF')){throw 'Installer explicitly disables recomp-ui. No changes made.'}
# Validate PowerShell syntax of the generated builder before writing.
$tokens=$null;$parseErrors=$null
[Management.Automation.Language.Parser]::ParseInput($source,[ref]$tokens,[ref]$parseErrors)|Out-Null
if($parseErrors.Count){throw "Patched PowerShell parse error: $($parseErrors[0].Message). No changes made."}
Write-Host 'Checks passed:' -ForegroundColor Green
Write-Host '  - Native child receives NESRECOMP_NO_LAUNCHER=1'
Write-Host '  - Sectioned config uses [Launcher] SkipLauncher=1'
Write-Host '  - Sectioned config uses [Display] Fullscreen based on selected mode'
Write-Host '  - Fullscreen preference is written before starting native game'
Write-Host '  - Embedded ROM is still passed to native game'
Write-Host '  - Installer does not force recomp-ui OFF'
Write-Host "  - New changes: $($changes.Count)"
if(-not $Apply){Write-Host 'PREVIEW ONLY. No files changed.';return}
if($changes.Count -eq 0){Write-Host 'Already patched; no changes necessary.';return}
New-Item -ItemType Directory -Force -Path $backups|Out-Null
$stamp=Get-Date -Format 'yyyyMMdd-HHmmss'
$backup=Join-Path $backups "Build-PortableLauncher.pre-directboot-$stamp.ps1"
Copy-Item -LiteralPath $builder -Destination $backup
try{[IO.File]::WriteAllText($builder,$source,[Text.UTF8Encoding]::new($true))}
catch{Copy-Item -LiteralPath $backup -Destination $builder -Force;throw}
Write-Host "Patched future launcher builds. Backup: $backup" -ForegroundColor Green
Write-Host 'Existing installed games and Start-Harikiri.exe files are unchanged.'
Write-Host 'Native SDL fullscreen and menu bypass still require a fresh Stadium 3 runtime test.'
