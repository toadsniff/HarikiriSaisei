# Build a ROM-free Windows ZIP with one generic interpreter runtime and a C# EXE installer.
# Run from HarikiriSaisei project root. Preview default, -Package creates isolated release candidate.
param([switch]$Package)
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei root.'}
$source=Join-Path $root 'CompilerFreeKit\HarikiriSetup.cs'
$runtimeDir=Join-Path $root '_local_builds\generic-runtime\Release'
$runtime=Join-Path $runtimeDir 'cyc_window.exe'
$catalog=Join-Path $root 'Installer\games.json'
$compiler=Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
foreach($f in @($source,$runtime,$catalog,$compiler)){if(-not(Test-Path -LiteralPath $f -PathType Leaf)){throw "Missing: $f"}}
$games=@(Get-Content $catalog -Raw|ConvertFrom-Json|ForEach-Object {$_})
if($games.Count -ne 5){throw 'Expected five game catalog entries.'}
$runtimeFiles=@(Get-ChildItem -LiteralPath $runtimeDir -File | Where-Object {$_.Name -eq 'cyc_window.exe' -or $_.Extension -eq '.dll'})
if(-not $runtimeFiles.Count){throw 'No generic runtime files found.'}
if(@($runtimeFiles|Where-Object {$_.Name -match '^harikiri_.*\.exe$|^Start-Harikiri\.exe$'}).Count){throw 'Unexpected game-specific binary in runtime selection.'}
Write-Host "Generic runtime: $runtime"
Write-Host "SHA256: $((Get-FileHash $runtime -Algorithm SHA256).Hash)"
Write-Host "Runtime files to include: $($runtimeFiles.Count)"
$runtimeFiles|Select-Object Name,Length|Format-Table -AutoSize
Write-Host 'A compiled generic launcher template will be stored as Runtime/LauncherTemplate.dat; no visible Start-Harikiri.exe.'
if(-not $Package){Write-Host 'Preview only. No files changed.';return}
$outRoot=Join-Path $root '_local_builds\compiler-free-preview'
New-Item -ItemType Directory -Force -Path $outRoot|Out-Null
$stamp=Get-Date -Format 'yyyyMMdd-HHmmss'
$stage=Join-Path $outRoot "HarikiriSaisei-v0.7.1-preview.1-Windows-x64-$stamp"
New-Item -ItemType Directory -Path $stage -ErrorAction Stop|Out-Null
$payload=Join-Path $stage 'Runtime';New-Item -ItemType Directory -Path $payload|Out-Null
foreach($f in $runtimeFiles){Copy-Item -LiteralPath $f.FullName -Destination (Join-Path $payload $f.Name)}
Copy-Item -LiteralPath $catalog -Destination (Join-Path $stage 'games.json')
function Compile([string]$output,[string]$defines){
 $args=@('/nologo','/target:winexe','/platform:x64','/optimize+','/reference:System.Windows.Forms.dll','/reference:System.Web.Extensions.dll','/reference:System.Core.dll',('/out:'+('"'+$output+'"')))
 if($defines){$args+=('/define:'+$defines)}
 $args+=('"'+$source+'"')
 $p=Start-Process -FilePath $compiler -ArgumentList $args -Wait -PassThru -NoNewWindow
 if($p.ExitCode -ne 0 -or -not(Test-Path -LiteralPath $output)){throw "C# compiler failed creating $output (exit $($p.ExitCode))"}
}
Compile (Join-Path $stage 'HarikiriSaisei-Setup.exe') ''
$templateExe=Join-Path $stage 'LauncherTemplate.exe'
Compile $templateExe 'LAUNCHER'
Move-Item -LiteralPath $templateExe -Destination (Join-Path $payload 'LauncherTemplate.dat')
$note=@'
HARIKIRI SAISEI - GENERIC WINDOWS PREVIEW
==========================================
This release candidate is ROM-FREE. It contains no commercial ROM or game-specific recompiled native executable.
Extract the ZIP, then run HarikiriSaisei-Setup.exe. Select your own verified ROM.
The installer installs one generic NESRecomp interpreter runtime, copies your supplied ROM locally,
and offers to launch the game. No CMake, Git or compiler is needed on the end-user PC.
This generic interpreter is NOT the same as a statically recompiled native game.

This is a locally generated candidate, not yet clean-machine tested or approved for public distribution.
Do not publish until binary provenance, dependency licenses, runtime assets, all-five regression and clean-machine tests pass.
Known issue: exclusive fullscreen (Fullscreen=2) may cause desktop/audio slowdown; prefer borderless desktop.
'@
[IO.File]::WriteAllText((Join-Path $stage 'README.txt'),$note,[Text.UTF8Encoding]::new($true))
if(Test-Path -LiteralPath (Join-Path $stage 'Start-Harikiri.exe')){throw 'Legacy launcher unexpectedly present.'}
$files=@(Get-ChildItem -LiteralPath $stage -Recurse -File|ForEach-Object{[pscustomobject]@{Path=$_.FullName.Substring($stage.Length+1);SHA256=(Get-FileHash $_.FullName -Algorithm SHA256).Hash.ToLowerInvariant();Bytes=$_.Length}})
$manifest=Join-Path $stage 'FILE-MANIFEST.json'
[pscustomobject]@{Version='v0.7.1-preview.1';GenericRuntimeSHA256=(Get-FileHash $runtime -Algorithm SHA256).Hash.ToLowerInvariant();Files=$files;CleanMachineTested=$false;PublicDistributionCleared=$false}|ConvertTo-Json -Depth 6|Set-Content $manifest -Encoding UTF8
$zip=Join-Path $outRoot ([IO.Path]::GetFileName($stage)+'.zip')
Add-Type -AssemblyName System.IO.Compression.FileSystem
[IO.Compression.ZipFile]::CreateFromDirectory($stage,$zip)
Write-Host "Created candidate: $zip" -ForegroundColor Green
Write-Host "SHA256: $((Get-FileHash $zip -Algorithm SHA256).Hash)"
Write-Warning 'Private candidate only: do not publish before clean-machine and license checks.'
