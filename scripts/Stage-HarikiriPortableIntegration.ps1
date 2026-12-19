#requires -Version 5.1
<#
Isolated, PRIVATE launcher/runtime integration proof. Windows PowerShell 5.1.
Copies the VERIFIED existing ROM-bearing launcher and DisplaySettings, and substitutes
only the portable LLVM-MinGW native executable + its DLL dependencies.
Does not edit the working installation, source repositories, or Git state.
NOT a public or ROM-free installer. Do not redistribute output.
#>
[CmdletBinding()]
param(
 [string]$Root='X:\Game Development\NES Recomp Projects\HarikiriSaisei',
 [string]$Proof='X:\Game Development\NES Recomp Projects\HarikiriSaisei\_local_builds\beta2-portable-proof\proof-20261218-203820',
 [string]$KnownGood='C:\Games\Kyuukyoku Harikiri Stadium',
 [string]$RomPath='D:\stadium.nes',
 [switch]$Launch
)
$ErrorActionPreference='Stop'
Set-StrictMode -Version Latest
function Require-File([string]$p){if(-not(Test-Path -LiteralPath $p -PathType Leaf)){throw "Required file missing: $p"}}
function Hash([string]$p){(Get-FileHash -LiteralPath $p -Algorithm SHA256).Hash.ToUpperInvariant()}
$Root=(Resolve-Path -LiteralPath $Root).ProviderPath
$Proof=(Resolve-Path -LiteralPath $Proof).ProviderPath
$KnownGood=(Resolve-Path -LiteralPath $KnownGood).ProviderPath
$native=Join-Path $Proof 'build\harikiri_stadium.exe'
$manifest=Join-Path $Proof 'manifest.json'
$launcher=Join-Path $KnownGood 'HarikiriStadium.exe'
$settings=Join-Path $KnownGood 'DisplaySettings.exe'
$catalogPath=Join-Path $Root 'Installer\games.json'
foreach($p in @($native,$manifest,$launcher,$settings,$catalogPath,$RomPath)){Require-File $p}
$catalog = Get-Content -LiteralPath $catalogPath -Raw |
    ConvertFrom-Json
$romHash=Hash $RomPath

$matches=@($catalog | Where-Object {
    ([string]$_.id -eq 'stadium') -and
    ([string]$_.sha256 -eq $romHash)
})
if($matches.Count -ne 1){throw 'ROM hash does not match the verified Stadium catalog. Nothing staged.'}
$proofData=Get-Content -LiteralPath $manifest -Raw | ConvertFrom-Json
if(([string]$proofData.RomSHA256).ToUpperInvariant() -ne $romHash){throw 'Portable proof ROM hash differs from selected ROM. Nothing staged.'}
$expectedExe='8859C6FAD71AF36D87FFFB9F0747C80BDA495DBDB4F60EBC1CAF3ED04426D579'
if((Hash $native) -ne $expectedExe){throw 'Portable native EXE hash differs from verified proof. Nothing staged.'}
$sourceRuntime=Join-Path $KnownGood 'runtime'
if(-not(Test-Path -LiteralPath $sourceRuntime -PathType Container)){throw 'Known-good runtime directory missing.'}
$base=Join-Path $Root '_local_builds\beta2-portable-integration'
if(-not(Test-Path -LiteralPath $base)){New-Item -ItemType Directory -Path $base | Out-Null}
$out=Join-Path $base ('stage-'+(Get-Date -Format 'yyyyMMdd-HHmmss-fff'))
New-Item -ItemType Directory -Path $out -ErrorAction Stop | Out-Null
$targetRuntime=Join-Path $out 'runtime'
New-Item -ItemType Directory -Path $targetRuntime | Out-Null
# ROM-bearing launcher stays private; only copy, never modify the known-good binary.
Copy-Item -LiteralPath $launcher -Destination (Join-Path $out 'HarikiriStadium.exe') -ErrorAction Stop
Copy-Item -LiteralPath $settings -Destination (Join-Path $out 'DisplaySettings.exe') -ErrorAction Stop
Copy-Item -LiteralPath $native -Destination (Join-Path $targetRuntime 'runtime.exe') -ErrorAction Stop
# Copy the complete known-good configuration, preserving the runtime-specific settings.
foreach($rel in @('config.ini','runtime\config.ini','installation.json')){
 $from=Join-Path $KnownGood $rel
 if(Test-Path -LiteralPath $from -PathType Leaf){
  $to=Join-Path $out $rel
  $toParent=Split-Path -Parent $to
  if(-not(Test-Path -LiteralPath $toParent)){New-Item -ItemType Directory -Path $toParent -Force | Out-Null}
  Copy-Item -LiteralPath $from -Destination $to -ErrorAction Stop
 }
}
# Keep the portable runtime dependencies from the successful proof, not MSVC DLLs.
foreach($name in @('SDL2.dll','libc++.dll','libunwind.dll','libwinpthread-1.dll')){
 $from=Join-Path (Join-Path $Proof 'build') $name
 Require-File $from
 Copy-Item -LiteralPath $from -Destination (Join-Path $targetRuntime $name) -ErrorAction Stop
}
# Verify every staged binary is byte-identical to its source.
$checks=@(
 @($launcher,(Join-Path $out 'HarikiriStadium.exe')),
 @($settings,(Join-Path $out 'DisplaySettings.exe')),
 @($native,(Join-Path $targetRuntime 'runtime.exe'))
)
foreach($name in @('SDL2.dll','libc++.dll','libunwind.dll','libwinpthread-1.dll')){
 $checks+=,@((Join-Path (Join-Path $Proof 'build') $name),(Join-Path $targetRuntime $name))
}
foreach($pair in $checks){if((Hash $pair[0]) -ne (Hash $pair[1])){throw "Staged hash mismatch: $($pair[1])"}}
$record=[ordered]@{
 Purpose='Private isolated portable runtime / existing launcher compatibility test'
 Time=(Get-Date -Format 'o')
 SourceProof=$Proof
 KnownGood=$KnownGood
 RomSHA256=$romHash
 PortableRuntimeSHA256=(Hash (Join-Path $targetRuntime 'runtime.exe'))
 LauncherSHA256=(Hash (Join-Path $out 'HarikiriStadium.exe'))
 DisplaySettingsSHA256=(Hash (Join-Path $out 'DisplaySettings.exe'))
 LaunchTestPerformed=[bool]$Launch
 GameplayVerified=$false
 PublicReleaseReady=$false
}
$record | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath (Join-Path $out 'integration-manifest.json') -Encoding UTF8
Write-Host "PRIVATE INTEGRATION STAGED: $out" -ForegroundColor Green
Write-Host 'Original installation unchanged. No gameplay claim. ROM-bearing launcher: DO NOT REDISTRIBUTE.' -ForegroundColor Yellow
if($Launch){
 Write-Warning 'Launching isolated DisplaySettings for a manual compatibility test. Do not overwrite your working installation.'
 Start-Process -FilePath (Join-Path $out 'DisplaySettings.exe') -WorkingDirectory $out
}
