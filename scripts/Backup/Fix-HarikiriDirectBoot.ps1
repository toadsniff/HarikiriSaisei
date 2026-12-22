# Patch future portable launchers. Run from HarikiriSaisei root.
# Preview by default; -Apply backs up the launcher builder.
param([switch]$Apply)
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei project root.'}
$builder=Join-Path $root 'Installer\Build-PortableLauncher.ps1'
if(-not(Test-Path -LiteralPath $builder)){throw 'Launcher builder not found.'}
$src=Get-Content -LiteralPath $builder -Raw
if($src.Contains('HARIKIRI_DIRECT_BOOT_V16')){throw 'Direct boot patch already present.'}
$marker='psi.WorkingDirectory=Home;psi.UseShellExecute=false;'
if(-not $src.Contains($marker)){throw 'Expected C# process-start marker not found. No changes made.'}
$replacement=@'
psi.WorkingDirectory=Home;psi.UseShellExecute=false;
   // HARIKIRI_DIRECT_BOOT_V16: NESRecomp cyc_sdl.c checks this environment variable.
   // This skips the pre-game dashboard but leaves recomp-ui linked for the in-game overlay.
   psi.EnvironmentVariables["NESRECOMP_NO_LAUNCHER"]="1";
'@
$updated=$src.Replace($marker,$replacement.TrimEnd())
$tokens=$null;$errs=$null
[Management.Automation.Language.Parser]::ParseInput($updated,[ref]$tokens,[ref]$errs)|Out-Null
if($errs.Count){throw "PowerShell syntax error: $($errs[0].Message). No changes made."}
Write-Host 'Preview: future game launchers will set NESRECOMP_NO_LAUNCHER=1 for the native child process.'
Write-Host 'Existing installed EXEs and configs are untouched.'
Write-Host 'Fullscreen still needs a native SDL-window test; this patch does not claim to fix it.'
if(-not $Apply){return}
$backup="$builder.$(Get-Date -Format 'yyyyMMdd-HHmmss').bak"
Copy-Item -LiteralPath $builder -Destination $backup
[IO.File]::WriteAllText($builder,$updated,[Text.UTF8Encoding]::new($true))
Write-Host "Launcher builder patched. Backup: $backup" -ForegroundColor Green
