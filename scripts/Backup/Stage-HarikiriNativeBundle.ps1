# Harikiri Saisei: stage the five verified native binaries for PRIVATE evaluation.
# Windows PowerShell 5.1; run from HarikiriSaisei root.
# Default is preview. -Stage creates a private ZIP under _local_builds.
# NEVER publish this bundle without rights and binary-content clearance.
param([switch]$Stage,[string]$SummaryPath='')
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei root.'}
$expected=@('stadium','stadium88','heisei','stadium3','koushien')
if(-not $SummaryPath){
 $summaries=@(Get-ChildItem -LiteralPath (Join-Path $root '_local_inventory\five-game-rebuild') -Filter 'summary-*.json' -File -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending)
 if($summaries.Count -eq 0){throw 'No five-game rebuild summary found. Supply -SummaryPath.'}
 $SummaryPath=$summaries[0].FullName
}
if(-not(Test-Path -LiteralPath $SummaryPath -PathType Leaf)){throw "Missing summary: $SummaryPath"}
$data=Get-Content -LiteralPath $SummaryPath -Raw | ConvertFrom-Json
$items=@($data.NewOrChangedPaths)
if($items.Count -ne 5){throw "Expected five release-candidate entries; found $($items.Count). Nothing staged."}
$rows=[Collections.Generic.List[object]]::new()
$seen=[Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
foreach($item in $items){
 $name=[IO.Path]::GetFileName([string]$item.Path)
 if($name -notmatch '^harikiri_(stadium|stadium88|heisei|stadium3|koushien)\.exe$'){throw "Unexpected executable: $name"}
 $id=$Matches[1]
 if(-not $seen.Add($id)){throw "Duplicate game ID: $id"}
 $path=[string]$item.Path
 if(-not(Test-Path -LiteralPath $path -PathType Leaf)){throw "Missing native executable: $path"}
 $actual=(Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash.ToLowerInvariant()
 if($actual -ne ([string]$item.SHA256).ToLowerInvariant()){throw "Hash mismatch: $name. Refusing to stage."}
 $dir=Split-Path -Parent $path
 $dll=Join-Path $dir 'SDL2.dll'
 if(-not(Test-Path -LiteralPath $dll -PathType Leaf)){throw "SDL2.dll missing for $id"}
 $rows.Add([pscustomobject]@{Id=$id;Native=$path;NativeSHA256=$actual;SDL2=$dll;SDL2SHA256=(Get-FileHash -LiteralPath $dll -Algorithm SHA256).Hash.ToLowerInvariant()})
}
foreach($id in $expected){if(-not $seen.Contains($id)){throw "Missing game ID: $id"}}
Write-Host 'Verified five native executables and their SDL2.dll hashes:' -ForegroundColor Cyan
$rows|Select-Object Id,NativeSHA256,SDL2SHA256|Format-Table -AutoSize
Write-Host 'This does NOT prove the executables are ROM-free, playable, or redistributable.' -ForegroundColor Yellow
if(-not $Stage){Write-Host 'PREVIEW ONLY. No files copied or packaged.';return}
$base=Join-Path $root '_local_builds\private-runtime-candidates'
New-Item -ItemType Directory -Force -Path $base|Out-Null
$stamp=Get-Date -Format 'yyyyMMdd-HHmmss'
$stageDir=Join-Path $base "bundle-$stamp"
New-Item -ItemType Directory -Path $stageDir -ErrorAction Stop|Out-Null
$manifest=[Collections.Generic.List[object]]::new()
foreach($r in $rows){
 $target=Join-Path $stageDir $r.Id
 New-Item -ItemType Directory -Path $target|Out-Null
 $nativeDest=Join-Path $target ([IO.Path]::GetFileName($r.Native))
 $dllDest=Join-Path $target 'SDL2.dll'
 Copy-Item -LiteralPath $r.Native -Destination $nativeDest -ErrorAction Stop
 Copy-Item -LiteralPath $r.SDL2 -Destination $dllDest -ErrorAction Stop
 if((Get-FileHash -LiteralPath $nativeDest -Algorithm SHA256).Hash.ToLowerInvariant() -ne $r.NativeSHA256){throw "Staged EXE mismatch: $($r.Id)"}
 if((Get-FileHash -LiteralPath $dllDest -Algorithm SHA256).Hash.ToLowerInvariant() -ne $r.SDL2SHA256){throw "Staged DLL mismatch: $($r.Id)"}
 $manifest.Add([pscustomobject]@{Id=$r.Id;Executable=[IO.Path]::GetFileName($r.Native);SHA256=$r.NativeSHA256;SDL2SHA256=$r.SDL2SHA256;Source=$r.Native;PublicDistributionCleared=$false;GameplayVerified=$false})
}
$manifestFile=Join-Path $stageDir 'PRIVATE-MANIFEST.json'
[pscustomobject]@{
 Warning='PRIVATE RESEARCH BUNDLE - NOT FOR PUBLIC DISTRIBUTION';
 SourceSummary=$SummaryPath;BuiltUtc=(Get-Date).ToUniversalTime().ToString('o');Games=@($manifest);
 NoROMBearingLauncherIncluded=$true;BinaryContentRightsReviewed=$false;CleanMachineTested=$false
}|ConvertTo-Json -Depth 7|Set-Content -LiteralPath $manifestFile -Encoding UTF8
$zip=Join-Path $base "HarikiriSaisei-private-native-candidates-$stamp.zip"
Add-Type -AssemblyName System.IO.Compression.FileSystem
[IO.Compression.ZipFile]::CreateFromDirectory($stageDir,$zip)
Write-Host "PRIVATE bundle: $zip" -ForegroundColor Green
Write-Host "SHA256: $((Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash)"
Write-Host 'No ROM-embedded Start-Harikiri.exe, saves, images or user ROMs were intentionally included.'
Write-Host 'STOP: do not upload this ZIP to GitHub until ROM-derived content and licensing are cleared.' -ForegroundColor Yellow
