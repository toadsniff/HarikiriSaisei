# Harikiri Saisei - audit all five installed games for unwanted NESRecomp pre-game dashboard.
# Windows PowerShell 5.1. Preview default; -Apply updates existing config.ini only, with backups.
# No games launched, rebuilt, removed or overwritten. No Git changes.
param([switch]$Apply,[string]$GamesRoot='C:\Games')
$ErrorActionPreference='Stop'
$project=(Get-Location).Path
if((Split-Path $project -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei root.'}
$ids=@('stadium','stadium88','heisei','stadium3','koushien')
if(-not(Test-Path -LiteralPath $GamesRoot -PathType Container)){throw "Games directory missing: $GamesRoot"}
$engine=Join-Path (Split-Path $project -Parent) 'nesrecomp\runner\cyc'
$source=Join-Path $engine 'cyc_sdl.c'
if(-not(Test-Path -LiteralPath $source -PathType Leaf)){throw 'NESRecomp cyc_sdl.c missing.'}
$sourceText=Get-Content -LiteralPath $source -Raw
if($sourceText -notmatch 'NESRECOMP_NO_LAUNCHER' -or $sourceText -notmatch 'cyc_sdl_force_launcher'){
 throw 'Expected launcher-control source markers missing; do not modify settings.'
}
$reportDir=Join-Path $project '_local_inventory\launcher-audit'
New-Item -ItemType Directory -Force -Path $reportDir|Out-Null
$stamp=Get-Date -Format 'yyyyMMdd-HHmmss'
$records=[Collections.Generic.List[object]]::new()
$targets=@(Get-ChildItem -LiteralPath $GamesRoot -Recurse -File -Filter 'harikiri_*.exe' -ErrorAction Stop | Where-Object {$_.BaseName -in @($ids|ForEach-Object {'harikiri_'+$_})})
foreach($exe in $targets){
 $id=$exe.BaseName.Substring(9)
 $dir=$exe.DirectoryName
 $cfg=Join-Path $dir 'config.ini'
 $hasCfg=Test-Path -LiteralPath $cfg -PathType Leaf
 $text=if($hasCfg){Get-Content -LiteralPath $cfg -Raw}else{''}
 $matches=@([regex]::Matches($text,'(?im)^\s*SkipLauncher\s*=\s*([01])\s*$'))
 $setting=if($matches.Count -eq 1){$matches[0].Groups[1].Value}else{'MISSING_OR_AMBIGUOUS'}
 $launchers=@(Get-ChildItem -LiteralPath $dir -File -ErrorAction SilentlyContinue | Where-Object {$_.Name -in @('Start-Harikiri.exe','Harikiri Settings.exe')})
 $row=[ordered]@{
  GameId=$id;Folder=$dir;NativeExe=$exe.Name;NativeSHA256=(Get-FileHash -LiteralPath $exe.FullName -Algorithm SHA256).Hash.ToLowerInvariant();
  ConfigPresent=$hasCfg;SkipLauncher=$setting;LauncherFiles=@($launchers|Select-Object -ExpandProperty Name);
  ConfigSHA256=if($hasCfg){(Get-FileHash -LiteralPath $cfg -Algorithm SHA256).Hash.ToLowerInvariant()}else{''};
  Status='AUDITED';Change='none'
 }
 if($Apply){
  if(-not $hasCfg){$row.Status='NEEDS_MANUAL_CONFIG';$row.Change='not changed: config.ini absent'}
  elseif($matches.Count -ne 1){$row.Status='NEEDS_REVIEW';$row.Change='not changed: SkipLauncher missing/ambiguous'}
  elseif($setting -eq '1'){$row.Status='ALREADY_DIRECT_BOOT'}
  else{
   $backup=Join-Path $reportDir ($id+'-'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'-'+[guid]::NewGuid().ToString('N').Substring(0,6)+'.config.ini.bak')
   Copy-Item -LiteralPath $cfg -Destination $backup -ErrorAction Stop
   $updated=[regex]::Replace($text,'(?im)^(\s*SkipLauncher\s*=\s*)0(\s*)$','${1}1${2}')
   if($updated -eq $text){throw "Unable to update $cfg; backup: $backup"}
   [IO.File]::WriteAllText($cfg,$updated,[Text.UTF8Encoding]::new($true))
   $row.Status='CONFIG_UPDATED';$row.Change="SkipLauncher=1; backup=$backup"
  }
 }
 $records.Add([pscustomobject]$row)
}
$report=Join-Path $reportDir ('all-five-launcher-audit-'+$stamp+'.json')
[pscustomobject]@{
 TimestampUtc=(Get-Date).ToUniversalTime().ToString('o');GamesRoot=$GamesRoot;Apply=[bool]$Apply;
 ExpectedGameIds=$ids;DiscoveredIds=@($records|Select-Object -ExpandProperty GameId -Unique);
 SourceRule='NESRECOMP_NO_LAUNCHER=1 bypasses normal dashboard unless cyc_sdl_force_launcher is set; config [Launcher] SkipLauncher=1 also bypasses.';
 Results=@($records.ToArray());
 Caveats=@('This checks existing installed configs, not launcher binary internals or future installer templates.','No games launched. A runtime flag forcing the dashboard can override these settings.','Do not delete Start-Harikiri.exe: it may be the native launcher wrapper.','Post-install settings UI is separate from the NESRecomp pre-game dashboard.')
}|ConvertTo-Json -Depth 8|Set-Content -LiteralPath $report -Encoding UTF8
$records|Select-Object GameId,Folder,SkipLauncher,Status|Format-Table -AutoSize
Write-Host "Report: $report" -ForegroundColor Green
if(-not $Apply){Write-Host 'Preview only: no game configuration changed.'}
else{Write-Host 'Only recognized existing config.ini settings were changed; backups retained.'}
