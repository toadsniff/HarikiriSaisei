# Harikiri Saisei - complete missing direct-boot configs for five native installations.
# Windows PowerShell 5.1. Preview default; -Apply creates only MISSING config.ini files.
# Existing config.ini, ROMs, saves, native EXEs, and Git are never overwritten.
param([switch]$Apply,[string]$GamesRoot='C:\Games')
$ErrorActionPreference='Stop'
$project=(Get-Location).Path
if((Split-Path $project -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei root.'}
$catalog=@(Get-Content -LiteralPath (Join-Path $project 'Installer\games.json') -Raw|ConvertFrom-Json|ForEach-Object {$_})
$expected=@('stadium','stadium88','heisei','stadium3','koushien')
$native=@(Get-ChildItem -LiteralPath $GamesRoot -Recurse -File -Filter 'harikiri_*.exe' -ErrorAction Stop | Where-Object {$_.BaseName -in @($expected|ForEach-Object {'harikiri_'+$_})})
$rows=[Collections.Generic.List[object]]::new()
foreach($file in $native){
 $id=$file.BaseName.Substring(9)
 if(@($catalog|Where-Object {[string]$_.id -eq $id}).Count -ne 1){throw "Unknown game: $id"}
 $cfg=Join-Path $file.DirectoryName 'config.ini'
 $status=''
 if(Test-Path -LiteralPath $cfg -PathType Leaf){
  $text=Get-Content -LiteralPath $cfg -Raw
  $found=@([regex]::Matches($text,'(?im)^\s*SkipLauncher\s*=\s*([01])\s*$'))
  $status=if($found.Count -eq 1 -and $found[0].Groups[1].Value -eq '1'){'ALREADY_DIRECT_BOOT'}elseif($found.Count -eq 1){'EXISTING_CONFIG_NEEDS_REVIEW'}else{'EXISTING_CONFIG_AMBIGUOUS'}
 }else{
  $status='MISSING_CONFIG'
  if($Apply){
   # CreateNew refuses races and protects existing files.
   $contents="[Launcher]`r`nSkipLauncher = 1`r`n"
   $bytes=[Text.UTF8Encoding]::new($false).GetBytes($contents)
   $stream=[IO.File]::Open($cfg,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
   try{$stream.Write($bytes,0,$bytes.Length)}finally{$stream.Dispose()}
   $status='CREATED_MINIMAL_DIRECT_BOOT_CONFIG'
  }
 }
 $rows.Add([pscustomobject]@{GameId=$id;Folder=$file.DirectoryName;Config=$cfg;Status=$status})
}
$out=Join-Path $project '_local_inventory\launcher-audit'
New-Item -ItemType Directory -Force -Path $out|Out-Null
$report=Join-Path $out ('direct-boot-completion-'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'.json')
[pscustomobject]@{TimestampUtc=(Get-Date).ToUniversalTime().ToString('o');Apply=[bool]$Apply;Results=@($rows.ToArray());Caveat='Config direct boot does not prove launcher wrappers or future installs suppress the dashboard.'}|ConvertTo-Json -Depth 6|Set-Content -LiteralPath $report -Encoding UTF8
$rows|Format-Table GameId,Status,Folder -AutoSize
Write-Host "Report: $report"
if(-not $Apply){Write-Host 'Preview only.'}
