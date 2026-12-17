# ROM-free Windows dependency preflight for Harikiri Saisei.
# Run from the HarikiriSaisei root. Read-only; no downloads or installations.
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei root.'}
$parent=Split-Path $root -Parent
$engine=Join-Path $parent 'nesrecomp'
$ui=Join-Path $root 'recomp-ui'
$items=[Collections.Generic.List[object]]::new()
function Record([string]$name,[bool]$ok,[string]$detail,[string]$url){
 $items.Add([pscustomobject]@{Dependency=$name;Ready=$ok;Details=$detail;Source=$url})
}
$cmake=Get-Command cmake.exe -ErrorAction SilentlyContinue
Record 'CMake' ([bool]$cmake) $(if($cmake){$cmake.Source}else{'Not on PATH'}) 'https://cmake.org/download/'
$git=Get-Command git.exe -ErrorAction SilentlyContinue
Record 'Git' ([bool]$git) $(if($git){$git.Source}else{'Not on PATH'}) 'https://git-scm.com/downloads/win'
$engineFile=Join-Path $engine 'runner\cyc\project.cmake'
Record 'NESRecomp' (Test-Path -LiteralPath $engineFile) $engineFile 'https://github.com/mstan/nesrecomp'
$uiFile=Join-Path $ui 'recomp_ui.cmake'
Record 'recomp-ui' (Test-Path -LiteralPath $uiFile) $uiFile 'https://github.com/RetroPortingToolKit/recomp-ui'
$compiler=Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
Record '.NET Framework C# compiler' (Test-Path -LiteralPath $compiler) $compiler 'https://dotnet.microsoft.com/download/dotnet-framework'
$vswhere=Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio\Installer\vswhere.exe'
$msvc=$false;$msvcPath='Not detected'
if(Test-Path -LiteralPath $vswhere){
 $found=@(& $vswhere -latest -products '*' -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath 2>$null)
 if($found.Count -and $found[0]){$msvc=$true;$msvcPath=$found[0]}
}
Record 'MSVC C++ build tools' $msvc $msvcPath 'https://visualstudio.microsoft.com/downloads/'
$manifest=[pscustomobject]@{
 TimeUtc=(Get-Date).ToUniversalTime().ToString('o');ProjectRoot=$root;
 Results=@($items);Ready=(@($items|Where-Object {-not $_.Ready}).Count -eq 0);
 Notes=@('This checks presence, not compatibility, tool versions or redistribution permission.','Existing installer uses a sibling NESRecomp checkout and an in-project recomp-ui checkout.','No ROM, game code, dependency or system setting was modified.')
}
$reportDir=Join-Path $root '_local_inventory'
New-Item -ItemType Directory -Force -Path $reportDir|Out-Null
$report=Join-Path $reportDir 'dependency-preflight.json'
$manifest|ConvertTo-Json -Depth 7|Set-Content -LiteralPath $report -Encoding UTF8
$items|Format-Table Dependency,Ready,Details -AutoSize
Write-Host "Report: $report"
if(-not $manifest.Ready){Write-Warning 'Some build dependencies are missing. Use the official source links in the report.'}
