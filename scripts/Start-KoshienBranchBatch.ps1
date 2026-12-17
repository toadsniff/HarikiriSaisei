# Koshien 100-branch graph: execute Batch A's READ-ONLY discovery in parallel.
# Windows PowerShell 5.1; run from HarikiriSaisei project root.
# Does not launch games, modify source, copy ROMs, or change Git state.
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei project root.'}
$engine=Join-Path (Split-Path $root -Parent) 'nesrecomp'
$graphPath=Join-Path $root 'KoshienBranchAnalysis\Koshien-100-Branch-Graph.json'
if(-not(Test-Path -LiteralPath $graphPath -PathType Leaf)){throw "Extract Koshien-100-Branch-Analysis.zip to KoshienBranchAnalysis first. Missing: $graphPath"}
$graph=Get-Content -LiteralPath $graphPath -Raw|ConvertFrom-Json
if(@($graph.nodes|Where-Object {$_.type -eq 'hypothesis'}).Count -ne 100){throw 'Expected exactly 100 hypothesis nodes.'}
$source=Join-Path $engine 'runner\cyc'
if(-not(Test-Path -LiteralPath $source -PathType Container)){throw 'NESRecomp cycle source missing.'}
$out=Join-Path $root '_local_inventory\koshien-divergence\branch-batch-A'
New-Item -ItemType Directory -Force -Path $out|Out-Null
$stamp=Get-Date -Format 'yyyyMMdd-HHmmss'
$jobs=@(
 @{Name='input';Patterns=@('--input','input_file','4016','4017','replay');Paths=@('cyc_host.c','cyc_input.c','input_test.c','README.md')},
 @{Name='trace';Patterns=@('--trace-frame','--trace-out','--hash-out','--frames','capture-log');Paths=@('cyc_host.c','cyc_trace.c','cyc_diagnostics.c','README.md')},
 @{Name='rom-protection';Patterns=@('nes_cart_known_dump','checksum','crc','battery','taito_x1');Paths=@('hw_mapper.c','hw_taito_x1.inc','hw_machine.c','cart_header_test.c')}
)
$results=[Collections.Generic.List[object]]::new()
foreach($job in $jobs){
 $found=[Collections.Generic.List[object]]::new()
 foreach($relative in $job.Paths){
  $path=Join-Path $source $relative
  if(-not(Test-Path -LiteralPath $path -PathType Leaf)){continue}
  foreach($m in @(Select-String -LiteralPath $path -SimpleMatch -Pattern $job.Patterns)){
   $found.Add([pscustomobject]@{File=$relative;Line=$m.LineNumber;Text=$m.Line.Trim()})
  }
 }
 $results.Add([pscustomobject]@{Track=$job.Name;Matches=@($found.ToArray());Status='source inventory only; no runtime test'})
 Write-Host "$($job.Name): $($found.Count) source references"
}
$report=Join-Path $out ("batch-A-$stamp.json")
[pscustomobject]@{TimestampUtc=(Get-Date).ToUniversalTime().ToString('o');GraphHypotheses=100;Batch='A';Results=@($results.ToArray());Next='Verify --input format, create deterministic A/Start fixture, run matched native/interpreter frames and compare hashes.';NoMutations=$true}|ConvertTo-Json -Depth 8|Set-Content -LiteralPath $report -Encoding UTF8
Write-Host "Report: $report" -ForegroundColor Green
