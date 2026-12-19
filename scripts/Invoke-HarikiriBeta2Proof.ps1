# Windows PowerShell 5.1. Isolated, private Beta 2 build proof. No installs or Git changes.
[CmdletBinding()]
param(
 [string]$Root='X:\Game Development\NES Recomp Projects\HarikiriSaisei',
 [string]$NesRoot='X:\Game Development\NES Recomp Projects\nesrecomp',
 [string]$RomPath='',
 [switch]$Build
)
$ErrorActionPreference='Stop'
Set-StrictMode -Version Latest
$root=(Resolve-Path -LiteralPath $Root).ProviderPath
$nes=(Resolve-Path -LiteralPath $NesRoot).ProviderPath
$ui=Join-Path $root 'recomp-ui'
$expected=@(
 @{Name='Harikiri';Path=$root;Sha='7c9ec3c087a629beb12b3feed870cea9fd24e56f'},
 @{Name='NESRecomp';Path=$nes;Sha='2d20903d2ad4fbf61b3cc86a51524a4782f485ee'},
 @{Name='recomp-ui';Path=$ui;Sha='cd56e05b7fc41c590b3fc583800bcbc881ae7f74'}
)
$modules=@('external/shared-cores/recomp-audio-core','external/shared-cores/recomp-diagnostics-core','external/shared-cores/recomp-input-core','external/shared-cores/recomp-mod-core','external/shared-cores/recomp-persistence-core','external/shared-cores/recomp-presentation-core','lib/recomp-net','lib/retcomm-rbengine')
foreach($x in $expected){
 if(-not(Test-Path -LiteralPath $x.Path -PathType Container)){throw "Missing $($x.Name)"}
 $sha=(& git.exe -C $x.Path rev-parse HEAD)
 if($LASTEXITCODE -ne 0 -or $sha -ne $x.Sha){throw "Wrong revision for $($x.Name): $sha"}
}
$manifest=@()
foreach($m in $modules){
 $p=Join-Path $nes $m
 if(-not(Test-Path -LiteralPath $p -PathType Container)){throw "Missing module $m"}
 $sha=(& git.exe -C $p rev-parse HEAD)
 if($LASTEXITCODE -ne 0){throw "Cannot read module revision $m"}
 $manifest+= [pscustomobject]@{Path=$m;Sha=$sha}
}
$tools=@('cmake.exe','python.exe','git.exe','tar.exe')
foreach($t in $tools){if(-not(Get-Command $t -ErrorAction SilentlyContinue)){throw "Required for proof: $t"}}
$pyOutput=(& python.exe --version 2>&1 | Out-String).Trim()
if($LASTEXITCODE -ne 0 -or $pyOutput -notmatch 'Python (\d+)\.(\d+)(?:\.\d+)?'){throw "Cannot determine Python version: $pyOutput"}
$py=('{0}.{1}' -f $Matches[1],$Matches[2])
if([version]$py -lt [version]'3.11'){throw "Python 3.11+ required for proof, got $py"}
$cmake=(& cmake.exe --version | Select-Object -First 1)
$report=[ordered]@{Purpose='Private build proof only';Harikiri=$expected[0].Sha;NESRecomp=$expected[1].Sha;RecompUI=$expected[2].Sha;Modules=$manifest;Python=$py;CMake=$cmake;PublicReleaseReady=$false}
$report | ConvertTo-Json -Depth 6
if(-not $Build){Write-Host 'PREVIEW PASS: No files copied or built.' -ForegroundColor Green;return}
if(-not $RomPath){throw 'Supply -RomPath for private build proof.'}
$rom=(Resolve-Path -LiteralPath $RomPath).ProviderPath
if(-not(Test-Path -LiteralPath $rom -PathType Leaf)){throw 'ROM not found'}
$catalog=Get-Content -LiteralPath (Join-Path $root 'Installer\games.json') -Raw | ConvertFrom-Json
$hash=(Get-FileHash -LiteralPath $rom -Algorithm SHA256).Hash
$matches=@($catalog | Where-Object { [string]$_.sha256 -eq $hash })
if($matches.Count -ne 1){throw 'ROM hash not uniquely verified by games.json. No build performed.'}
$id=[string]$matches[0].id
if($id -ne 'stadium'){throw 'First proof is Stadium only. Other games remain unverified.'}
$base=Join-Path $root '_local_builds\beta2-proof'
New-Item -ItemType Directory -Force -Path $base | Out-Null
$out=Join-Path $base ('proof-'+(Get-Date -Format 'yyyyMMdd-HHmmss'))
New-Item -ItemType Directory -Path $out -ErrorAction Stop | Out-Null
$engine=Join-Path $out 'nesrecomp'
$interface=Join-Path $out 'recomp-ui'
function Export-GitTree([string]$repo,[string]$dest){
 New-Item -ItemType Directory -Path $dest -ErrorAction Stop | Out-Null
 $tarPath=Join-Path $out ([guid]::NewGuid().ToString('N')+'.tar')
 & git.exe -C $repo archive --format=tar --output=$tarPath HEAD
 if($LASTEXITCODE -ne 0){throw "git archive failed: $repo"}
 & tar.exe -xf $tarPath -C $dest
 if($LASTEXITCODE -ne 0){throw "tar extract failed: $repo"}
 Remove-Item -LiteralPath $tarPath
}
Export-GitTree $nes $engine
Export-GitTree $ui $interface
foreach($m in $modules){
 $target=Join-Path $engine $m
 # Git archive contains gitlink placeholders only, if any.
 if(Test-Path -LiteralPath $target){Remove-Item -LiteralPath $target -Recurse -Force}
 $parent=Split-Path -Parent $target
 New-Item -ItemType Directory -Force -Path $parent | Out-Null
 Export-GitTree (Join-Path $nes $m) $target
}
$src=Join-Path $out 'source';$buildDir=Join-Path $out 'build'
New-Item -ItemType Directory -Path $src | Out-Null
$module=(Join-Path $engine 'runner\cyc\project.cmake').Replace('\','/')
$romCmake=$rom.Replace('\','/')
@"
cmake_minimum_required(VERSION 3.20)
project(Harikiri_stadium LANGUAGES C CXX)
include("$module")
nesrecomp_add_cycle_game(harikiri_stadium ROM "$romCmake" GAME_ID "stadium" REGION NTSC)
"@ | Set-Content -LiteralPath (Join-Path $src 'CMakeLists.txt') -Encoding UTF8
$report | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath (Join-Path $out 'provenance.json') -Encoding UTF8
$uiArg='-DNESRECOMP_RECOMP_UI='+$interface.Replace('\','/')
function Invoke-CMakeLogged([string[]]$arguments,[string]$label){
 $stdout=Join-Path $out ($label+'.log')
 $stderr=Join-Path $out ($label+'.stderr.log')
 $quoted=@($arguments | ForEach-Object { '"'+($_ -replace '"','\"')+'"' })
 $proc=Start-Process -FilePath 'cmake.exe' -ArgumentList $quoted -PassThru -Wait -NoNewWindow -RedirectStandardOutput $stdout -RedirectStandardError $stderr
 if($proc.ExitCode -ne 0){throw "$label failed (exit $($proc.ExitCode)). Inspect $stdout and $stderr"}
 Write-Host "$label passed; logs: $stdout and $stderr" -ForegroundColor Green
}
Invoke-CMakeLogged @('-S',$src,'-B',$buildDir,$uiArg) 'configure'
Invoke-CMakeLogged @('--build',$buildDir,'--config','Release','--parallel','4') 'build'
$exes=@(Get-ChildItem -LiteralPath $buildDir -Recurse -File -Filter 'harikiri_stadium.exe')
if($exes.Count -ne 1){throw "Expected one Stadium executable; found $($exes.Count)"}
$exe=$exes[0]
Write-Host "PRIVATE BUILD PASS: $($exe.FullName)" -ForegroundColor Green
Write-Host "SHA256: $((Get-FileHash -LiteralPath $exe.FullName -Algorithm SHA256).Hash)"
Write-Warning 'Compilation only. No installation or gameplay validation. Do not publish generated binaries.'
