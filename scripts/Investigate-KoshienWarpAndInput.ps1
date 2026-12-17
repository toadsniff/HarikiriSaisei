# Harikiri Saisei Koshien: read-only save/warp inventory + seven-scenario input effectiveness.
# Run from project root. No game execution, ROM modification, save deletion, or Git mutation.
param([string]$ReplayFolder='',[string]$NativeInstall='C:\Games\Kyuukyoku Harikiri Koushien')
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei root.'}
$base=Join-Path $root '_local_inventory\koshien-divergence'
if(-not $ReplayFolder){
 $runs=@(Get-ChildItem -LiteralPath $base -Directory -Filter 'seven-replay-*' -ErrorAction Stop|Sort-Object Name -Descending)
 if(-not $runs.Count){throw 'No seven-replay folder found.'}
 $ReplayFolder=$runs[0].FullName
}
$ReplayFolder=[IO.Path]::GetFullPath($ReplayFolder)
$baseline=Join-Path $ReplayFolder '00-no-input.native.hash.txt'
if(-not(Test-Path -LiteralPath $baseline -PathType Leaf)){throw "Missing baseline: $baseline"}
$ref=@(Get-Content -LiteralPath $baseline)
$cases=@('01-A-pulse','02-START-pulse','03-A-then-START','04-START-then-A','05-A-hold','06-START-hold')
$comparisons=@(foreach($case in $cases){
 $file=Join-Path $ReplayFolder ($case+'.native.hash.txt')
 if(-not(Test-Path -LiteralPath $file -PathType Leaf)){[pscustomobject]@{Scenario=$case;Comparable=$false;FirstDifference=$null;ChangedLines=0;Reason='Missing file'};continue}
 $lines=@(Get-Content -LiteralPath $file)
 $count=0;$first=$null
 for($i=0;$i -lt [Math]::Max($ref.Count,$lines.Count);$i++){
  $a=if($i -lt $ref.Count){$ref[$i]}else{'<missing>'}
  $b=if($i -lt $lines.Count){$lines[$i]}else{'<missing>'}
  if($a -cne $b){$count++;if($null -eq $first){$first=$i+1}}
 }
 [pscustomobject]@{Scenario=$case;Comparable=$true;FirstDifference=$first;ChangedLines=$count;Reason='Exact native frame-hash line comparison'}
})
$engine=Join-Path (Split-Path $root -Parent) 'nesrecomp\runner\cyc'
$paths=@('cyc_host.c','hw_machine.c','hw_mapper.c','hw_taito_x1.inc','cyc_state.c','cyc_settings.c')
$patterns=@('save_file','save_path','prg_nvram','prg_ram','battery','wram','taito_x1_ram','save_open','save_load','save_write','save_flush')
$source=@(foreach($name in $paths){
 $p=Join-Path $engine $name
 if(-not(Test-Path -LiteralPath $p -PathType Leaf)){continue}
 $hits=@(Select-String -LiteralPath $p -Pattern $patterns -SimpleMatch|Select-Object -First 70|ForEach-Object {[pscustomobject]@{Line=$_.LineNumber;Text=$_.Line.Trim()}})
 [pscustomobject]@{File=$name;Hits=$hits}
})
$saveCandidates=@(Get-ChildItem -LiteralPath $NativeInstall -Recurse -File -ErrorAction SilentlyContinue|Where-Object {$_.Extension -in @('.sav','.srm','.nvram','.ram','.dat')}|ForEach-Object {[pscustomobject]@{Name=$_.Name;Bytes=$_.Length;SHA256=(Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256).Hash.ToLowerInvariant();Path=$_.FullName}})
$out=Join-Path $base ('warp-investigation-'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'.json')
[pscustomobject]@{TimeUtc=(Get-Date).ToUniversalTime().ToString('o');ReplayFolder=$ReplayFolder;InputEffectiveness=$comparisons;NativeInstall=$NativeInstall;SaveCandidates=$saveCandidates;ExistingSource=$source;ExternalFinding='Japanese Game Catalog Wiki documents the Koshien warp message as battery-backed tournament save loss, not confirmed DRM.';Next='Inspect save initialization and load failure path; compare isolated clean versus existing save without modifying original.';Safety='Read-only; no Git mutation or gameplay changes.'}|ConvertTo-Json -Depth 8|Set-Content -LiteralPath $out -Encoding UTF8
$comparisons|Format-Table -AutoSize
Write-Host "Report: $out" -ForegroundColor Green
