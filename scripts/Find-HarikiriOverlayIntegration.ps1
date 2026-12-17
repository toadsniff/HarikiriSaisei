# Read-only integration inventory for pinned recomp-ui / NESRecomp.
# Run from HarikiriSaisei project root; outputs a source-anchor report.
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei root.'}
$ui=Join-Path $root 'recomp-ui'
$engine=Join-Path (Split-Path $root -Parent) 'nesrecomp'
foreach($p in @($ui,$engine)){if(-not(Test-Path -LiteralPath $p -PathType Container)){throw "Missing: $p"}}
# Do not use $matches: PowerShell reserves $Matches for regex captures.
$patterns=@('recomp_runtime_ui','overlay_render','overlay_draw','ImGui::Begin','ImGui::GetStyle','ImGuiCol_WindowBg','AddFontFromFileTTF','AddFontDefault','FontGlobalScale','theme')
$findings=[Collections.Generic.List[object]]::new()
foreach($base in @((Join-Path $ui 'src'),(Join-Path $engine 'runner\cyc'))){
 if(-not(Test-Path -LiteralPath $base -PathType Container)){continue}
 foreach($f in @(Get-ChildItem -LiteralPath $base -Recurse -File -ErrorAction Stop | Where-Object {$_.Extension -in @('.cpp','.c','.h','.hpp') -and $_.FullName -notmatch '[\\/](external|build|vendor)[\\/]'})){
  $found=@(Select-String -LiteralPath $f.FullName -SimpleMatch -Pattern $patterns -ErrorAction SilentlyContinue | Select-Object -First 45 | ForEach-Object {[pscustomobject]@{Line=$_.LineNumber;Text=$_.Line.Trim()}})
  if($found.Count){$findings.Add([pscustomobject]@{File=$f.FullName;Matches=$found})}
 }
}
$out=Join-Path $root '_local_inventory\overlay-theme'
New-Item -ItemType Directory -Path $out -Force|Out-Null
$report=Join-Path $out ('integration-'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'.json')
[pscustomobject]@{TimeUtc=(Get-Date).ToUniversalTime().ToString('o');RecompUiCommit=(& git -C $ui rev-parse HEAD);NESRecompCommit=(& git -C $engine rev-parse HEAD);Candidates=@($findings.ToArray());Status='READ ONLY; no overlay patch applied';RequiredHook='Apply ThemeScope only around in-game Esc overlay draw, call DrawWordmark after ImGui::Begin with validated Japanese pixel font.'}|ConvertTo-Json -Depth 8|Set-Content -LiteralPath $report -Encoding UTF8
$findings|Select-Object File,@{N='Matches';E={$_.Matches.Count}}|Format-Table -AutoSize
Write-Host "Report: $report" -ForegroundColor Green
