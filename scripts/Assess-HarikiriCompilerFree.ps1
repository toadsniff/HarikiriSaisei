# Harikiri Saisei: read-only compiler-free distribution feasibility assessment.
# Run from HarikiriSaisei root. Does not modify builds, Git, ROMs or installers.
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei project root.'}
$catalog=Join-Path $root 'Installer\games.json'
$installer=Join-Path $root 'Installer\Install-HarikiriSaisei.ps1'
$builder=Join-Path $root 'Installer\Build-PortableLauncher.ps1'
foreach($f in @($catalog,$installer,$builder)){if(-not(Test-Path -LiteralPath $f -PathType Leaf)){throw "Missing: $f"}}
$games=@(Get-Content -LiteralPath $catalog -Raw | ConvertFrom-Json | ForEach-Object {$_})
$installerText=Get-Content -LiteralPath $installer -Raw
$builderText=Get-Content -LiteralPath $builder -Raw
$engine=Join-Path (Split-Path $root -Parent) 'nesrecomp'
$engineCommit='unavailable'
if(Test-Path -LiteralPath (Join-Path $engine '.git')){$engineCommit=(& git -C $engine rev-parse HEAD 2>$null)}
$uiCommit='unavailable'
if(Test-Path -LiteralPath (Join-Path $root 'recomp-ui')){$uiCommit=(& git -C (Join-Path $root 'recomp-ui') rev-parse HEAD 2>$null)}
$rows=@()
foreach($g in $games){
 $id=[string]$g.id
 $title=[string]$g.title
 $dir=Join-Path 'C:\Games' $title
 $exe=Join-Path $dir ("harikiri_$id.exe")
 $launcher=Join-Path $dir 'Start-Harikiri.exe'
 $runtime=Join-Path $dir 'SDL2.dll'
 $rows+=[pscustomobject]@{
  GameId=$id;Title=$title;InstalledNativeFound=(Test-Path -LiteralPath $exe);
  NativeSHA256=if(Test-Path -LiteralPath $exe){(Get-FileHash -LiteralPath $exe -Algorithm SHA256).Hash}else{''};
  NativeBytes=if(Test-Path -LiteralPath $exe){(Get-Item -LiteralPath $exe).Length}else{0};
  ROMEmbeddedLauncherFound=(Test-Path -LiteralPath $launcher);
  SDL2Found=(Test-Path -LiteralPath $runtime);
  Note='Installed native binary is not automatically cleared for public redistribution.'
 }
}
$findings=[pscustomobject]@{
 TimeUtc=(Get-Date).ToUniversalTime().ToString('o');
 EngineCommit=$engineCommit;RecompUiCommit=$uiCommit;
 BuildUsesCMake=($installerText -match 'Invoke-CMake|cmake.exe');
 BuildGeneratesPerGameNativeExe=($installerText -match 'harikiri_\$id\.exe|harikiri_\$id');
 LauncherEmbedsROM=($builderText -match 'HarikiriCartridge|GetManifestResourceStream');
 HasROMHashVerification=($installerText -match 'SHA256');
 InstalledGameInventory=$rows;
 Conclusions=@(
  'The existing installer compiles a per-game native executable. Removing the compiler requires replacing that stage with an independently built and validated ROM-free runtime artifact.',
  'A generic prebuilt interpreter can avoid installation-time compilation but is not equivalent to the static-recompiled native output.',
  'A public game-specific native binary requires legal review for translated game code and proof it contains no copyrighted ROM data.',
  'Existing Start-Harikiri.exe embeds ROM data and must not be distributed publicly.',
  'This script performs no binary-content clearance and does not establish a compiler-free release.'
 )
}
$out=Join-Path $root '_local_inventory'
New-Item -ItemType Directory -Force -Path $out|Out-Null
$report=Join-Path $out ('compiler-free-assessment-'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'.json')
$findings|ConvertTo-Json -Depth 7|Set-Content -LiteralPath $report -Encoding UTF8
$rows|Format-Table GameId,InstalledNativeFound,ROMEmbeddedLauncherFound,SDL2Found -AutoSize
Write-Host "Report: $report"
Write-Host 'No files, builds, repositories, or installed games changed.'
