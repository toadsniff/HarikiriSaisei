# Read-only diagnostics for Harikiri Saisei: duplicate windows and palette.
# Run from HarikiriSaisei root while the game and black windows are visible.
param([string]$InstallDir='C:\Games\Kyuukyoku Harikiri Stadium Heisei Gannen Ban')
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei root.'}
$outDir=Join-Path $root '_local_inventory'
New-Item -ItemType Directory -Force -Path $outDir|Out-Null
$stamp=Get-Date -Format 'yyyyMMdd-HHmmss'
$report=Join-Path $outDir "runtime-palette-$stamp.json"
$processes=@(Get-CimInstance Win32_Process | Where-Object {
 $_.Name -match '^(harikiri_.*\.exe|Start-Harikiri\.exe|Harikiri Settings\.exe|powershell\.exe|cmd\.exe|conhost\.exe|WindowsTerminal\.exe)$'
} | Select-Object ProcessId,ParentProcessId,Name,ExecutablePath,CommandLine)
$files=@()
if(Test-Path -LiteralPath $InstallDir){
 $files=@(Get-ChildItem -LiteralPath $InstallDir -File | Where-Object {$_.Extension -in @('.exe','.dll','.ini','.json')} | ForEach-Object {
  [pscustomobject]@{Name=$_.Name;Bytes=$_.Length;SHA256=if($_.Extension -in @('.exe','.dll')){(Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256).Hash.ToLowerInvariant()}else{''}}
 })
}
$config=Join-Path $InstallDir 'config.ini'
$configText=if(Test-Path -LiteralPath $config){Get-Content -LiteralPath $config -Raw}else{''}
$logs=@()
$logDir=Join-Path $InstallDir 'diagnostics'
if(Test-Path -LiteralPath $logDir){
 $logs=@(Get-ChildItem -LiteralPath $logDir -Filter '*.log' -File | Sort-Object LastWriteTime -Descending | Select-Object -First 3 | ForEach-Object {
  $lines=@(Get-Content -LiteralPath $_.FullName | Where-Object {$_ -match 'settings scale=|startup:|launcher handoff|exit code=|mapper|ppu|palette|chr|render'})
  [pscustomobject]@{Name=$_.Name;Modified=$_.LastWriteTimeUtc.ToString('o');RelevantLines=$lines}
 })
}
$engine=Join-Path (Split-Path $root -Parent) 'nesrecomp\runner\cyc'
$sourceHits=@()
foreach($f in @('cyc_sdl.c','cyc_video.h','cyc_render.h','cyc_settings.c','cyc_ui_launcher.c')){
 $path=Join-Path $engine $f
 if(Test-Path -LiteralPath $path){
  $sourceHits+= [pscustomobject]@{File=$f;Matches=@(Select-String -LiteralPath $path -Pattern 'palette|emphasis|grayscale|sprite|ppu|CHR|RGB|SDL_CreateWindow|SDL_SetWindowFullscreen' | Select-Object -First 25 | ForEach-Object {"$($_.LineNumber): $($_.Line.Trim())"})}
 }
}
$result=[pscustomobject]@{
 TimeUtc=(Get-Date).ToUniversalTime().ToString('o');InstallDir=$InstallDir;
 Processes=$processes;InstalledFiles=$files;Config=$configText;StartupLogs=$logs;
 EngineSourcePointers=$sourceHits;
 Notes=@('Processes include consoles and parents; not proof of two native game instances.', 'Screenshot comparison uses different scenes; green player faces require same-frame verification.', 'No files or processes modified.')
}
$result|ConvertTo-Json -Depth 8|Set-Content -LiteralPath $report -Encoding UTF8
Write-Host 'Relevant running processes:'
$processes|Format-Table ProcessId,ParentProcessId,Name -AutoSize
Write-Host "Report: $report"
Write-Host 'No files or running processes changed.'
