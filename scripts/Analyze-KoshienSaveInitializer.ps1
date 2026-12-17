# Harikiri Saisei - Option A save initializer evidence gate.
# Read-only. Does not create game.sav, patch game, or modify source/Git.
# Run from HarikiriSaisei root on Windows PowerShell 5.1.
param([string]$NativeInstall='C:\Games\Kyuukyoku Harikiri Koushien',[string]$MatrixFolder='')
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei root.'}
$base=Join-Path $root '_local_inventory\koshien-divergence\save-matrix'
if(-not $MatrixFolder){
 $runs=@(Get-ChildItem -LiteralPath $base -Directory -Filter 'matrix-*' -ErrorAction Stop|Sort-Object Name -Descending)
 if(-not $runs.Count){throw 'Save-matrix artifacts missing.'}
 $MatrixFolder=$runs[0].FullName
}
$files=[ordered]@{
 Passing=Join-Path $NativeInstall 'saves\game.sav'
 Fresh=Join-Path $MatrixFolder 'fresh-native\isolated.sav'
 Initialized=Join-Path $MatrixFolder 'initialized-native\isolated.sav'
}
$contents=@{};$hashes=@{}
foreach($key in $files.Keys){
 $p=$files[$key]
 if(-not(Test-Path -LiteralPath $p -PathType Leaf)){throw "Missing: $p"}
 $contents[$key]=[IO.File]::ReadAllBytes($p)
 $hashes[$key]=(Get-FileHash -LiteralPath $p -Algorithm SHA256).Hash.ToLowerInvariant()
}
$length=$contents.Passing.Length
if($length -ne 5120 -or $contents.Fresh.Length -ne $length -or $contents.Initialized.Length -ne $length){throw 'Unexpected save lengths. No assumptions about layout permitted.'}
$spans=[Collections.Generic.List[object]]::new();$start=-1
for($i=0;$i -le $length;$i++){
 $diff=($i -lt $length -and $contents.Passing[$i] -ne $contents.Fresh[$i])
 if($diff -and $start -lt 0){$start=$i}
 if(-not $diff -and $start -ge 0){
  $spans.Add([pscustomobject]@{Start=$start;End=$i-1;Length=$i-$start})
  $start=-1
 }
}
# Compare repetitive 256-byte blocks to identify candidate save envelope vs payload regions.
$blocks=@(for($offset=0;$offset -lt $length;$offset+=256){
 $end=[Math]::Min($offset+256,$length)
 $different=0;$passNonzero=0;$freshNonzero=0
 for($i=$offset;$i -lt $end;$i++){
  if($contents.Passing[$i] -ne $contents.Fresh[$i]){$different++}
  if($contents.Passing[$i] -ne 0){$passNonzero++}
  if($contents.Fresh[$i] -ne 0){$freshNonzero++}
 }
 [pscustomobject]@{Start=$offset;End=$end-1;DifferentBytes=$different;PassingNonzero=$passNonzero;FreshNonzero=$freshNonzero}
})
$engine=Join-Path (Split-Path $root -Parent) 'nesrecomp'
$paths=@('runner\cyc\cyc_host.c','runner\cyc\hw_machine.c','runner\cyc\hw_mapper.c','runner\cyc\hw_taito_x1.inc','runner\cyc\cyc_state.c')
$patterns=@('save_load','save_write','nvram','prg_ram','wram','taito_x1_ram','save_file')
$evidence=@(foreach($rel in $paths){
 $p=Join-Path $engine $rel
 if(Test-Path -LiteralPath $p -PathType Leaf){
  [pscustomobject]@{File=$rel;Matches=@(Select-String -LiteralPath $p -SimpleMatch -Pattern $patterns|Select-Object -First 60|ForEach-Object {[pscustomobject]@{Line=$_.LineNumber;Text=$_.Line.Trim()}})}
 }
})
$outDir=Join-Path $root '_local_inventory\koshien-divergence\initializer-analysis'
New-Item -ItemType Directory -Force -Path $outDir|Out-Null
$out=Join-Path $outDir ('initializer-evidence-'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'.json')
[pscustomobject]@{
 SaveBytes=$length;Hashes=$hashes;PassingVsFreshRanges=@($spans.ToArray());BlockSummary=$blocks;
 FreshInitializedIdentical=($hashes.Fresh -eq $hashes.Initialized);
 SaveRuntimeSource=$evidence;
 Confirmed='A passing save exists and differs from fresh; first boot without save fails visual progression, second boot with generated save passes.';
 NotProven=@('Which bytes represent tournament validity or checksum','Whether a valid blank-tournament save can be derived from ROM without embedding game progress','Whether generated default bytes are redistributable','Whether installer should generate a save rather than native game startup');
 Decision='Do not implement a save initializer until the game initialization routine and minimal valid blank save are verified. Never copy the passing save wholesale.';
 NoMutations=$true
}|ConvertTo-Json -Depth 8|Set-Content -LiteralPath $out -Encoding UTF8
$blocks|Where-Object {$_.DifferentBytes -gt 0}|Format-Table -AutoSize
Write-Host "Report: $out" -ForegroundColor Green
Write-Host 'Original save, ROM, native builds and Git unchanged.'
