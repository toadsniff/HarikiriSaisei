# Stage a ROM-free generic runtime and precompiled game launcher template.
# Run from HarikiriSaisei root. Preview default; -Stage writes only to .\Runtime.
# No games, ROMs, Git files or installed games are modified.
param([switch]$Stage)
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei project root.'}
$runtimeSource=Join-Path $root '_local_builds\generic-runtime\Release'
$exe=Join-Path $runtimeSource 'cyc_window.exe'
$source=Join-Path $root 'CompilerFreeKit\HarikiriSetup.cs'
$csc=Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
$destination=Join-Path $root 'Runtime'
foreach($f in @($exe,$source,$csc)){if(-not(Test-Path -LiteralPath $f -PathType Leaf)){throw "Missing prerequisite: $f"}}
$sourceText=Get-Content -LiteralPath $source -Raw
foreach($marker in @('#if LAUNCHER','launcher.json','NESRECOMP_NO_LAUNCHER','user-rom.nes')){if(-not $sourceText.Contains($marker)){throw "Launcher source marker missing: $marker"}}
$runtimeFiles=@(Get-ChildItem -LiteralPath $runtimeSource -File | Where-Object {$_.Name -eq 'cyc_window.exe' -or $_.Extension -ieq '.dll'})
if(@($runtimeFiles|Where-Object {$_.Name -eq 'cyc_window.exe'}).Count -ne 1){throw 'Expected exactly one generic cyc_window.exe.'}
if(-not @($runtimeFiles|Where-Object {$_.Name -eq 'SDL2.dll'}).Count){throw 'SDL2.dll is missing from generic runtime Release folder. Do not stage incomplete payload.'}
$planned=@($runtimeFiles | ForEach-Object {[pscustomobject]@{Name=$_.Name;Bytes=$_.Length;SHA256=(Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256).Hash.ToLowerInvariant()}})
$planned|Format-Table Name,Bytes -AutoSize
Write-Host 'A launcher template will be compiled from the existing ROM-free C# LAUNCHER branch.'
Write-Host "Destination: $destination"
if(-not $Stage){Write-Host 'PREVIEW ONLY. No files changed.';return}
if(Test-Path -LiteralPath $destination){
 $existing=@(Get-ChildItem -LiteralPath $destination -Force)
 if($existing.Count){throw 'Runtime folder is not empty. Refusing to overwrite existing files. Move or archive it manually after inspection.'}
}else{New-Item -ItemType Directory -Path $destination -ErrorAction Stop|Out-Null}
foreach($f in $runtimeFiles){Copy-Item -LiteralPath $f.FullName -Destination (Join-Path $destination $f.Name) -ErrorAction Stop}
$template=Join-Path $destination 'LauncherTemplate.dat'
$tempExe=Join-Path $destination 'LauncherTemplate.exe'
$args='/nologo /target:winexe /platform:x64 /optimize+ /define:LAUNCHER /reference:System.Windows.Forms.dll /reference:System.Web.Extensions.dll /reference:System.Core.dll /out:"'+$tempExe+'" "'+$source+'"'
$psi=New-Object Diagnostics.ProcessStartInfo
$psi.FileName=$csc;$psi.Arguments=$args;$psi.UseShellExecute=$false;$psi.CreateNoWindow=$true
$psi.RedirectStandardOutput=$true;$psi.RedirectStandardError=$true
$p=[Diagnostics.Process]::Start($psi)
$stdout=$p.StandardOutput.ReadToEnd();$stderr=$p.StandardError.ReadToEnd();$p.WaitForExit()
$code=$p.ExitCode;$p.Dispose()
if($code -ne 0 -or -not(Test-Path -LiteralPath $tempExe)){
 throw "Launcher template compilation failed (exit $code). $stdout $stderr. Runtime folder contains staged files; inspect before retrying."
}
Move-Item -LiteralPath $tempExe -Destination $template -ErrorAction Stop
$manifest=@(Get-ChildItem -LiteralPath $destination -File | ForEach-Object {[pscustomobject]@{Name=$_.Name;SHA256=(Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256).Hash.ToLowerInvariant();Bytes=$_.Length}})
$reportDir=Join-Path $root '_local_inventory\generic-runtime'
New-Item -ItemType Directory -Path $reportDir -Force|Out-Null
$report=Join-Path $reportDir ('payload-'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'.json')
[pscustomobject]@{PayloadDirectory=$destination;Files=$manifest;ROMIncluded=$false;InstallerIntegrationTested=$false;CleanMachineTested=$false;PublicDistributionCleared=$false}|ConvertTo-Json -Depth 6|Set-Content -LiteralPath $report -Encoding UTF8
Write-Host "Payload staged: $destination" -ForegroundColor Green
Write-Host "Manifest: $report"
Write-Warning 'Private development payload only. Runtime asset, license and clean-machine tests remain.'
