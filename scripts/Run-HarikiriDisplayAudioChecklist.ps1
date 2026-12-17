# Harikiri Saisei v1 - native fullscreen/audio regression checklist
# Windows PowerShell 5.1; run from HarikiriSaisei project root.
# -Run: interactive observations only, launches existing native EXE, no config edits.
# Default: read-only preflight and source inventory. No Git changes.
param(
 [switch]$Run,
 [string]$GameId='stadium3',
 [string]$InstallFolder='C:\Games\Kyuukyoku Harikiri Stadium 3',
 [int]$ObserveSeconds=120
)
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei root.'}
if($GameId -notin @('stadium','stadium88','heisei','stadium3','koushien')){throw 'Unsupported game ID.'}
if($ObserveSeconds -lt 30 -or $ObserveSeconds -gt 600){throw 'ObserveSeconds must be 30..600.'}
$exe=Join-Path $InstallFolder ('harikiri_'+$GameId+'.exe')
if(-not(Test-Path -LiteralPath $exe -PathType Leaf)){throw "Native EXE missing: $exe"}
$catalog=@(Get-Content -LiteralPath (Join-Path $root 'Installer\games.json') -Raw | ConvertFrom-Json | ForEach-Object {$_})
$game=@($catalog|Where-Object {[string]$_.id -eq $GameId})
if($game.Count -ne 1){throw 'Game catalog entry missing/duplicate.'}
$engine=Join-Path (Split-Path $root -Parent) 'nesrecomp'
$targets=@('runner\cyc\cyc_sdl.c','runner\cyc\cyc_video.c','runner\cyc\cyc_render.c','runner\cyc\cyc_settings.c','runner\cyc\cyc_host.c')
$patterns=@('SDL_SetWindowFullscreen','SDL_GL_SwapWindow','SDL_GL_SetSwapInterval','SDL_RenderPresent','SDL_GetPerformanceCounter','vsync','underrun','audio')
$source=@(foreach($rel in $targets){
 $p=Join-Path $engine $rel
 if(Test-Path -LiteralPath $p -PathType Leaf){
  [pscustomobject]@{File=$rel;Matches=@(Select-String -LiteralPath $p -SimpleMatch -Pattern $patterns | Select-Object -First 35 | ForEach-Object {[pscustomobject]@{Line=$_.LineNumber;Text=$_.Line.Trim()}})}
 }
})
$config=@(Get-ChildItem -LiteralPath $InstallFolder -File -Filter '*.ini' -ErrorAction SilentlyContinue | ForEach-Object {[pscustomobject]@{Name=$_.Name;SHA256=(Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256).Hash.ToLowerInvariant();RelevantLines=@(Select-String -LiteralPath $_.FullName -Pattern 'fullscreen|vsync|audio|renderer|scale|volume' | ForEach-Object {$_.Line.Trim()})}})
$outRoot=Join-Path $root '_local_inventory\display-audio'
New-Item -ItemType Directory -Force -Path $outRoot|Out-Null
$stamp=Get-Date -Format 'yyyyMMdd-HHmmss'
$report=Join-Path $outRoot ('checklist-'+$stamp+'.json')
$tests=@(
 [pscustomobject]@{Id='A1';Mode='Windowed';VSync='Existing setting'},
 [pscustomobject]@{Id='A2';Mode='Borderless';VSync='Existing setting'},
 [pscustomobject]@{Id='A3';Mode='Exclusive fullscreen';VSync='Existing setting'},
 [pscustomobject]@{Id='A4';Mode='Return to windowed';VSync='Existing setting'}
)
$results=[Collections.Generic.List[object]]::new()
Write-Host "Native EXE SHA256: $((Get-FileHash -LiteralPath $exe -Algorithm SHA256).Hash)"
Write-Host 'Source inventory and current config collected.'
if(-not $Run){
 [pscustomobject]@{TimeUtc=(Get-Date).ToUniversalTime().ToString('o');GameId=$GameId;Exe=$exe;SourceEvidence=$source;Config=$config;Tests=$tests;Status='PREFLIGHT ONLY';NoGameLaunch=$true}|ConvertTo-Json -Depth 8|Set-Content -LiteralPath $report -Encoding UTF8
 Write-Host "Report: $report";Write-Host 'No game launched or config changed.';return
}
if(@(Get-Process -Name ('harikiri_'+$GameId) -ErrorAction SilentlyContinue).Count){throw 'Game is already running; close it before testing.'}
Write-Host 'Launching the existing native executable. Use the in-game display settings; do not edit config files.' -ForegroundColor Cyan
$psi=New-Object Diagnostics.ProcessStartInfo
$psi.FileName=$exe;$psi.WorkingDirectory=$InstallFolder;$psi.UseShellExecute=$true
$p=[Diagnostics.Process]::Start($psi)
if($null -eq $p){throw 'Native game failed to launch.'}
try{
 foreach($t in $tests){
  Write-Host "`n=== $($t.Id): $($t.Mode) ===" -ForegroundColor Cyan
  Write-Host "Set mode through in-game UI, play same scene for about $ObserveSeconds seconds."
  $null=Read-Host 'Press Enter when ready to begin observation'
  $p.Refresh()
  if($p.HasExited){Write-Warning 'Game exited; stopping checklist.';break}
  $watch=[Diagnostics.Stopwatch]::StartNew()
  Start-Sleep -Seconds $ObserveSeconds
  $watch.Stop()
  $speed=(Read-Host 'Game speed: NORMAL / SLOW / UNUSABLE').Trim().ToUpperInvariant()
  $audio=(Read-Host 'Audio: CLEAN / STUTTER / DISTORTED').Trim().ToUpperInvariant()
  $input=(Read-Host 'Controls: RESPONSIVE / DELAYED / UNRESPONSIVE').Trim().ToUpperInvariant()
  $return=(Read-Host 'Notes or symptoms (Enter to skip)')
  $cpu=$null
  try{$p.Refresh();if(-not $p.HasExited){$cpu=[Math]::Round($p.TotalProcessorTime.TotalSeconds,2)}}catch{}
  $results.Add([pscustomobject]@{Test=$t.Id;Mode=$t.Mode;ObservedSeconds=[Math]::Round($watch.Elapsed.TotalSeconds,1);Speed=$speed;Audio=$audio;Input=$input;Notes=$return;CumulativeProcessCpuSeconds=$cpu;FpsMeasured=$false;AudioUnderrunsMeasured=$false})
  if($speed -eq 'UNUSABLE'){
   Write-Warning 'Severe slowdown observed. Continue only if the game remains safe to operate; otherwise close and stop.'
  }
 }
}finally{
 Write-Host 'Close the game normally when done. This script will not terminate it or alter its settings.'
}
[pscustomobject]@{TimeUtc=(Get-Date).ToUniversalTime().ToString('o');GameId=$GameId;ExeSHA256=(Get-FileHash -LiteralPath $exe -Algorithm SHA256).Hash.ToLowerInvariant();SourceEvidence=$source;Config=$config;Results=@($results.ToArray());Status='HUMAN OBSERVATIONS; NOT INSTRUMENTED FPS';Limitations=@('No automated GPU or frame-time capture.','No audio underrun counters collected.','Display changes performed manually in game.','CPU time is cumulative and not a utilization percentage.')}|ConvertTo-Json -Depth 9|Set-Content -LiteralPath $report -Encoding UTF8
Write-Host "Report: $report" -ForegroundColor Green
Write-Host 'No ROMs, saves, source, Git or installed binaries changed.'
