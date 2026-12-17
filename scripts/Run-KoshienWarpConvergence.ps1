# Koshien warp-cause convergence: one read-only batch for save differences,
# existing frame traces, source references, and graphical test manifest.
# Windows PowerShell 5.1; run from HarikiriSaisei project root.
# NO game execution, ROM mutation, save writes, or Git mutation.
param([string]$NativeInstall='C:\Games\Kyuukyoku Harikiri Koushien',[string]$MatrixFolder='')
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei root.'}
$base=Join-Path $root '_local_inventory\koshien-divergence\save-matrix'
if(-not $MatrixFolder){
 $runs=@(Get-ChildItem -LiteralPath $base -Directory -Filter 'matrix-*' -ErrorAction Stop|Sort-Object Name -Descending)
 if(-not $runs.Count){throw 'No completed save matrix found.'}
 $MatrixFolder=$runs[0].FullName
}
$MatrixFolder=[IO.Path]::GetFullPath($MatrixFolder)
$summary=Join-Path $MatrixFolder 'summary.json'
if(-not(Test-Path -LiteralPath $summary -PathType Leaf)){throw 'Save matrix summary missing.'}
$prior=Get-Content -LiteralPath $summary -Raw|ConvertFrom-Json
if(@($prior.Runs).Count -ne 6){throw 'Expected six prior runs; do not infer missing results.'}
$original=Join-Path $NativeInstall 'saves\game.sav'
$fresh=Join-Path $MatrixFolder 'fresh-native\isolated.sav'
$initialized=Join-Path $MatrixFolder 'initialized-native\isolated.sav'
foreach($p in @($original,$fresh,$initialized)){if(-not(Test-Path -LiteralPath $p -PathType Leaf)){throw "Missing save: $p"}}
$paths=[ordered]@{Existing=$original;Fresh=$fresh;Initialized=$initialized}
$bytes=@{};$hashes=@{}
foreach($key in $paths.Keys){
 $bytes[$key]=[IO.File]::ReadAllBytes($paths[$key])
 $hashes[$key]=(Get-FileHash -LiteralPath $paths[$key] -Algorithm SHA256).Hash.ToLowerInvariant()
}
$comparisons=[Collections.Generic.List[object]]::new()
foreach($pair in @(@('Existing','Fresh'),@('Fresh','Initialized'),@('Existing','Initialized'))){
 $a=$bytes[$pair[0]];$b=$bytes[$pair[1]]
 $changes=[Collections.Generic.List[object]]::new()
 $start=-1
 for($i=0;$i -le [Math]::Max($a.Length,$b.Length);$i++){
  $different=if($i -ge [Math]::Max($a.Length,$b.Length)){$false}elseif($i -ge $a.Length -or $i -ge $b.Length){$true}else{$a[$i] -ne $b[$i]}
  if($different -and $start -lt 0){$start=$i}
  if(-not $different -and $start -ge 0){$changes.Add([pscustomobject]@{OffsetStart=$start;OffsetEnd=$i-1;Length=$i-$start});$start=-1}
 }
 $comparisons.Add([pscustomobject]@{Pair=($pair -join ' vs ');HashA=$hashes[$pair[0]];HashB=$hashes[$pair[1]];ByteCountA=$a.Length;ByteCountB=$b.Length;ChangedRanges=@($changes.ToArray());ChangedBytes=@($changes|Measure-Object Length -Sum|Select-Object -ExpandProperty Sum)})
}
$engine=Join-Path (Split-Path $root -Parent) 'nesrecomp'
$targets=@('runner\cyc\cyc_host.c','runner\cyc\hw_machine.c','runner\cyc\hw_mapper.c','runner\cyc\hw_taito_x1.inc','common\nes_cart.h')
$patterns=@('save_load','save_write','save_file','prg_nvram','taito_x1_ram','wram','nes_cart_known_dump','--window-input','--save-file')
$source=[Collections.Generic.List[object]]::new()
foreach($rel in $targets){
 $p=Join-Path $engine $rel
 if(-not(Test-Path -LiteralPath $p -PathType Leaf)){continue}
 $hits=@(Select-String -LiteralPath $p -SimpleMatch -Pattern $patterns|Select-Object -First 75|ForEach-Object {[pscustomobject]@{Line=$_.LineNumber;Text=$_.Line.Trim()}})
 $source.Add([pscustomobject]@{File=$rel;Matches=$hits})
}
$framePairs=[Collections.Generic.List[object]]::new()
foreach($pair in @(@('fresh-native','existing-native'),@('fresh-native','initialized-native'),@('existing-native','initialized-native'))){
 $p1=Join-Path $MatrixFolder ($pair[0]+'\frames.hash.txt')
 $p2=Join-Path $MatrixFolder ($pair[1]+'\frames.hash.txt')
 if(-not(Test-Path -LiteralPath $p1 -PathType Leaf) -or -not(Test-Path -LiteralPath $p2 -PathType Leaf)){continue}
 $a=@(Get-Content -LiteralPath $p1);$b=@(Get-Content -LiteralPath $p2)
 $first=$null;$different=0
 for($i=0;$i -lt [Math]::Max($a.Count,$b.Count);$i++){
  $x=if($i -lt $a.Count){$a[$i]}else{'<missing>'};$y=if($i -lt $b.Count){$b[$i]}else{'<missing>'}
  if($x -cne $y){$different++;if($null -eq $first){$first=$i+1}}
 }
 $framePairs.Add([pscustomobject]@{Pair=($pair -join ' vs ');FirstDifferentLine=$first;DifferentLines=$different})
}
$outRoot=Join-Path $root '_local_inventory\koshien-divergence\warp-convergence'
New-Item -ItemType Directory -Force -Path $outRoot|Out-Null
$out=Join-Path $outRoot ('convergence-'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'.json')
$referencePlan=@(
 [pscustomobject]@{Condition='Existing save copy';Goal='Does the warp warning appear with the existing saved tournament data?';Observation='UNTESTED'},
 [pscustomobject]@{Condition='No save';Goal='Does the warning appear with genuinely fresh battery-backed RAM?';Observation='UNTESTED'},
 [pscustomobject]@{Condition='Fresh initialized save copy';Goal='Does warning disappear after one initialization?';Observation='UNTESTED'},
 [pscustomobject]@{Condition='Reference emulator clean profile';Goal='Does reference emulator reproduce warning with the same ROM and no save?';Observation='UNTESTED'}
)
[pscustomobject]@{TimestampUtc=(Get-Date).ToUniversalTime().ToString('o');SourceMatrix=$MatrixFolder;OriginalSaveHash=$hashes.Existing;FreshSaveHash=$hashes.Fresh;InitializedSaveHash=$hashes.Initialized;SaveByteComparisons=@($comparisons.ToArray());CrossConditionFrameHashes=@($framePairs.ToArray());SaveAndMapperSourceEvidence=@($source.ToArray());GraphicalReferencePlan=$referencePlan;Next='Use isolated graphical save paths only after confirming --save-file and --window-input semantics in pinned source. Correlate warning appearance with save state; then locate branch.';Limitations=@('No new runtime test executed.','Byte differences do not identify game record structure.','Frame hash difference at line one is not necessarily a defect.','Original ROMs, saves, installations and Git state untouched.')}|ConvertTo-Json -Depth 9|Set-Content -LiteralPath $out -Encoding UTF8
$comparisons|Select-Object Pair,ChangedBytes,@{N='Ranges';E={$_.ChangedRanges.Count}}|Format-Table -AutoSize
$framePairs|Format-Table -AutoSize
Write-Host "Report: $out" -ForegroundColor Green
Write-Host 'No games were launched or source/ROM/save files modified.'
