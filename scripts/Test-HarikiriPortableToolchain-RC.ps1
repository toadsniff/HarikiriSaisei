# Windows PowerShell 5.1: portable-toolchain build proof, no installs or Git mutations.
# Supply extracted, separately verified portable tool distributions under ToolRoot.
[CmdletBinding()]
param(
 [string]$Root='X:\Game Development\NES Recomp Projects\HarikiriSaisei',
 [string]$ToolRoot='',
 [string]$SourceProof='',
 [string]$RomPath='',
 [switch]$Build
)
$ErrorActionPreference='Stop'
Set-StrictMode -Version Latest
$root=(Resolve-Path -LiteralPath $Root).ProviderPath
if(-not $ToolRoot){$ToolRoot=Join-Path $root '_local_builds\beta2-portable-tools'}
if(-not $SourceProof){
 $proofBase=Join-Path $root '_local_builds\beta2-proof'
 $candidates=@(Get-ChildItem -LiteralPath $proofBase -Directory -Filter 'proof-*' -ErrorAction Stop |
   Where-Object {(Test-Path -LiteralPath (Join-Path $_.FullName 'nesrecomp\runner\cyc\project.cmake')) -and
     (Test-Path -LiteralPath (Join-Path $_.FullName 'recomp-ui\recomp_ui.cmake'))} |
   Sort-Object LastWriteTime -Descending)
 if(-not $candidates.Count){throw 'No isolated source proof found. Supply -SourceProof.'}
 $SourceProof=$candidates[0].FullName
}
$source=(Resolve-Path -LiteralPath $SourceProof).ProviderPath
$engine=Join-Path $source 'nesrecomp'
$ui=Join-Path $source 'recomp-ui'
$paths=[ordered]@{
 CMake=(Join-Path $ToolRoot 'cmake\bin\cmake.exe')
 Ninja=(Join-Path $ToolRoot 'ninja\ninja.exe')
 Python=(Join-Path $ToolRoot 'python\python.exe')
 CC=(Join-Path $ToolRoot 'llvm-mingw\bin\x86_64-w64-mingw32-clang.exe')
 CXX=(Join-Path $ToolRoot 'llvm-mingw\bin\x86_64-w64-mingw32-clang++.exe')
 RC=(Join-Path $ToolRoot 'llvm-mingw\bin\llvm-windres.exe')
}
$missing=@($paths.Keys | Where-Object {-not(Test-Path -LiteralPath $paths[$_] -PathType Leaf)})
if($missing.Count){
 Write-Host 'Portable tool layout required:' -ForegroundColor Yellow
 $paths.GetEnumerator() | ForEach-Object {Write-Host ("{0}: {1}" -f $_.Key,$_.Value)}
 throw "Missing portable tools: $($missing -join ', '). No build attempted."
}
if(-not(Test-Path -LiteralPath (Join-Path $engine 'runner\cyc\project.cmake'))){throw 'Missing staged engine'}
if(-not(Test-Path -LiteralPath (Join-Path $ui 'recomp_ui.cmake'))){throw 'Missing staged UI'}
$oldPath=$env:PATH
$oldPythonHome=$env:PYTHONHOME
$oldPythonPath=$env:PYTHONPATH
$oldCC=$env:CC
$oldCXX=$env:CXX
$oldCMakeGenerator=$env:CMAKE_GENERATOR
$oldRC=$env:RC
$oldRC=$env:RC
$oldWindres=$env:WINDRES
try {
 # Isolate process tool resolution from installed Python, CMake, MSVC and SDK.
 $env:PATH=(@((Split-Path $paths.CMake -Parent),(Split-Path $paths.Ninja -Parent),
   (Split-Path $paths.Python -Parent),(Split-Path $paths.CC -Parent),
   "$env:SystemRoot\System32",$env:SystemRoot) -join ';')
 Remove-Item Env:PYTHONHOME,Env:PYTHONPATH,Env:CC,Env:CXX,Env:CMAKE_GENERATOR -ErrorAction SilentlyContinue
$rcForward=if($paths.RC){$paths.RC.Replace('\','/')}else{$null}
if($rcForward){$env:RC=$rcForward}
 $versions=[ordered]@{}
 foreach($entry in @(@('CMake','--version'),@('Ninja','--version'),@('Python','--version'),@('CC','--version'),@('CXX','--version'))){
  $key=$entry[0];$arg=$entry[1]
  $result=@(& $paths[$key] $arg 2>&1)
  if($LASTEXITCODE -ne 0){throw "Portable $key failed: $($result -join '; ')"}
  $versions[$key]=[string]($result | Select-Object -First 1)
 }
 if($versions.Python -notmatch 'Python (\d+)\.(\d+)' -or [version]("$($Matches[1]).$($Matches[2])") -lt [version]'3.11'){
  throw "Portable Python 3.11+ required: $($versions.Python)"
 }
 $versions | ConvertTo-Json
 if(-not $Build){Write-Host 'PORTABLE PREFLIGHT PASS. No build performed.' -ForegroundColor Green;return}
 if(-not $RomPath){throw 'Build requested: supply -RomPath.'}
 $rom=(Resolve-Path -LiteralPath $RomPath).ProviderPath
 $hash=(Get-FileHash -LiteralPath $rom -Algorithm SHA256).Hash
 $catalog=Get-Content -LiteralPath (Join-Path $root 'Installer\games.json') -Raw | ConvertFrom-Json
 $matches=@($catalog | Where-Object {([string]$_.id -eq 'stadium') -and ([string]$_.sha256 -eq $hash)})
 if($matches.Count -ne 1){throw 'Stadium ROM SHA256 not verified. No build.'}
 $base=Join-Path $root '_local_builds\beta2-portable-proof'
 New-Item -ItemType Directory -Force -Path $base | Out-Null
 $out=Join-Path $base ('proof-'+(Get-Date -Format 'yyyyMMdd-HHmmss'))
 New-Item -ItemType Directory -Path $out -ErrorAction Stop | Out-Null
 $src=Join-Path $out 'source';$buildDir=Join-Path $out 'build'
 New-Item -ItemType Directory -Path $src | Out-Null
 $cmakeModule=(Join-Path $engine 'runner\cyc\project.cmake').Replace('\','/')
 $cmakeRom=$rom.Replace('\','/')
 @"
cmake_minimum_required(VERSION 3.20)
project(Harikiri_stadium LANGUAGES C CXX)
include("$cmakeModule")
nesrecomp_add_cycle_game(harikiri_stadium ROM "$cmakeRom" GAME_ID "stadium" REGION NTSC)
"@ | Set-Content -LiteralPath (Join-Path $src 'CMakeLists.txt') -Encoding UTF8
 $manifest=[ordered]@{Purpose='Private portable toolchain proof';SourceProof=$source;Tools=$paths;Versions=$versions;RomSHA256=$hash;PublicReleaseReady=$false}
 $manifest | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath (Join-Path $out 'manifest.json') -Encoding UTF8
 function Run-CMake([string[]]$arguments,[string]$label){
  $stdout=Join-Path $out ($label+'.log');$stderr=Join-Path $out ($label+'.stderr.log')
  $quoted=@($arguments | ForEach-Object {'"'+($_ -replace '"','\"')+'"'})
  $p=Start-Process -FilePath $paths.CMake -ArgumentList $quoted -Wait -PassThru -NoNewWindow -RedirectStandardOutput $stdout -RedirectStandardError $stderr
  if($p.ExitCode -ne 0){throw "$label failed ($($p.ExitCode)); inspect $stdout and $stderr"}
  Write-Host "$label passed" -ForegroundColor Green
 }
$config=@('-S',$src,'-B',$buildDir,'-G','Ninja','-DCMAKE_BUILD_TYPE=Release',
 ('-DCMAKE_MAKE_PROGRAM:FILEPATH='+($paths.Ninja -replace '\\','/')),
 ('-DCMAKE_C_COMPILER:FILEPATH='+($paths.CC -replace '\\','/')),
 ('-DCMAKE_CXX_COMPILER:FILEPATH='+($paths.CXX -replace '\\','/')),
 ('-DCMAKE_RC_COMPILER:FILEPATH='+$rcForward),
 ('-DPython3_EXECUTABLE:FILEPATH='+($paths.Python -replace '\\','/')),
 ('-DNESRECOMP_RECOMP_UI:PATH='+($ui -replace '\\','/')))
Run-CMake $config 'configure'
 Run-CMake @('--build',$buildDir,'--parallel','4') 'build'
 $exes=@(Get-ChildItem -LiteralPath $buildDir -Filter 'harikiri_stadium.exe' -File -Recurse)
 if($exes.Count -ne 1){throw "Build completed but expected one game EXE, found $($exes.Count)"}
 Write-Host "PORTABLE BUILD PASS: $($exes[0].FullName)" -ForegroundColor Green
 Write-Host "SHA256: $((Get-FileHash -LiteralPath $exes[0].FullName -Algorithm SHA256).Hash)"
 Write-Warning 'Private ROM-derived build. No gameplay or public redistribution approval.'
} finally {
 $env:PATH=$oldPath
if($null -eq $oldRC){Remove-Item Env:RC -ErrorAction SilentlyContinue}else{$env:RC=$oldRC}
 foreach($kv in @(@('PYTHONHOME',$oldPythonHome),@('PYTHONPATH',$oldPythonPath),@('CC',$oldCC),@('CXX',$oldCXX),@('CMAKE_GENERATOR',$oldCMakeGenerator))){
  if($null -eq $kv[1]){Remove-Item ("Env:"+$kv[0]) -ErrorAction SilentlyContinue}
  else{Set-Item ("Env:"+$kv[0]) $kv[1]}
 }
}
