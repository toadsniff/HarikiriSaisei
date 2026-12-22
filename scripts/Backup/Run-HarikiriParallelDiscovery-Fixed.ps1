# Harikiri Saisei generic-runtime parallel discovery, Windows PowerShell 5.1.
# Read-only. Runs independent mapper and build-target probes, produces a single report.
# No games launched, no build, no installer edits, no Git mutations.
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei root.'}
$engine=Join-Path (Split-Path $root -Parent) 'nesrecomp'
$catalogFile=Join-Path $root 'Installer\games.json'
$cmakeFile=Join-Path $engine 'runner\cyc\CMakeLists.txt'
$hostFile=Join-Path $engine 'runner\cyc\cyc_native_none.c'
foreach($p in @($catalogFile,$cmakeFile,$hostFile)){if(-not(Test-Path -LiteralPath $p -PathType Leaf)){throw "Missing: $p"}}
$catalogData=Get-Content -LiteralPath $catalogFile -Raw | ConvertFrom-Json
$catalog=@($catalogData | ForEach-Object {$_})
if($catalog.Count -ne 5){throw 'Expected exactly five catalog entries.'}
$romDir=Join-Path $root 'roms'
if(-not(Test-Path -LiteralPath $romDir -PathType Container)){throw 'ROM folder missing.'}
$romIndex=@{}
foreach($f in @(Get-ChildItem -LiteralPath $romDir -File -Filter '*.nes')){
 $h=(Get-FileHash -LiteralPath $f.FullName -Algorithm SHA256).Hash.ToLowerInvariant()
 if(-not $romIndex.ContainsKey($h)){$romIndex[$h]=[Collections.Generic.List[string]]::new()}
 $romIndex[$h].Add($f.FullName)
}
$rows=[Collections.Generic.List[object]]::new()
foreach($g in $catalog){
 $id=[string]$g.id
 $hash=([string]$g.sha256).ToLowerInvariant()
 $paths=@();if($romIndex.ContainsKey($hash)){$paths=@($romIndex[$hash].ToArray())}
 $entry=[ordered]@{Id=$id;Title=[string]$g.title;ROMMatches=$paths.Count;SHA256=$hash;HeaderFormat='unverified';Mapper=$null;Submapper=$null;PRGBanks16K=$null;CHRBanks8K=$null;Trainer=$null;HeaderIssue=''}
 if($paths.Count -eq 1){
  $stream=[IO.File]::OpenRead($paths[0]);try{
   $b=New-Object byte[] 16;$n=$stream.Read($b,0,16)
   if($n -ne 16 -or $b[0] -ne 78 -or $b[1] -ne 69 -or $b[2] -ne 83 -or $b[3] -ne 26){$entry.HeaderIssue='Invalid iNES header'}
   else{
    $nes2=(($b[7] -band 0x0C) -eq 0x08)
    $entry.HeaderFormat=if($nes2){'NES2'}else{'iNES'}
    $entry.Mapper=[int](($b[6] -shr 4) -bor ($b[7] -band 0xF0))
    if($nes2){$entry.Mapper=$entry.Mapper -bor (($b[8] -band 0x0F) -shl 8);$entry.Submapper=[int]($b[8] -shr 4)}
    $entry.PRGBanks16K=[int]$b[4];$entry.CHRBanks8K=[int]$b[5]
    $entry.Trainer=(($b[6] -band 4) -ne 0)
    if($nes2 -and (($b[9] -band 0x0F) -ne 0 -or ($b[9] -band 0xF0) -ne 0)){$entry.HeaderIssue='NES2 extended ROM sizes: basic bank fields not sufficient'}
   }
  }finally{$stream.Dispose()}
 }else{$entry.HeaderIssue="Expected one ROM; found $($paths.Count)"}
 $rows.Add([pscustomobject]$entry)
}
$cmake=Get-Content -LiteralPath $cmakeFile -Raw
$nativeHostSource=Get-Content -LiteralPath $hostFile -Raw
$targets=@('cyc_interp','cyc_window','cyc_window_dev','cyc_window_mods')
$targetRows=@($targets | ForEach-Object {[pscustomobject]@{Target=$_;Declared=($cmake -match ('add_executable\s*\(\s*'+[regex]::Escape($_)+'\b'));UsesNativeNone=($cmake -match ('(?s)add_executable\s*\(\s*'+[regex]::Escape($_)+'\b[^)]*cyc_native_none\.c'))}})
$engineHead=(& git -C $engine rev-parse HEAD)
$uiHead=(& git -C (Join-Path $root 'recomp-ui') rev-parse HEAD)
$out=Join-Path $root '_local_inventory\generic-runtime'
New-Item -ItemType Directory -Force -Path $out|Out-Null
$stamp=Get-Date -Format 'yyyyMMdd-HHmmss'
$csv=Join-Path $out "mapper-matrix-$stamp.csv"
$report=Join-Path $out "parallel-discovery-$stamp.json"
$rows|Export-Csv -LiteralPath $csv -NoTypeInformation -Encoding UTF8
[pscustomobject]@{
 TimeUtc=(Get-Date).ToUniversalTime().ToString('o');EngineCommit=$engineHead;RecompUiCommit=$uiHead;
 GameROMHeaders=@($rows.ToArray());GenericTargets=$targetRows;
 NativeNoneMentionsNROM=($nativeHostSource -match 'NROM');
 Blockers=@('Generic host mapper coverage must be checked against actual five ROM mapper IDs.', 'A generic target existing in CMake does not prove successful Windows build or game execution.', 'Overlay support and ROM-independent binary provenance remain untested.');
 Changes='Report files only. No ROM, binary, build, Git, or installer modifications.'
}|ConvertTo-Json -Depth 8|Set-Content -LiteralPath $report -Encoding UTF8
$rows|Select-Object Id,HeaderFormat,Mapper,Submapper,ROMMatches,HeaderIssue|Format-Table -AutoSize
$targetRows|Format-Table -AutoSize
Write-Host "Matrix: $csv"
Write-Host "Report: $report"
