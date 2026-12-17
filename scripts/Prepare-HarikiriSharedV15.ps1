# Harikiri Saisei v1.5 shared-five preflight (read-only)
# Windows PowerShell 5.1. Run from HarikiriSaisei project root.
# Reports exact launcher, installer, title and foreground hooks before safe shared patching.
param([switch]$Detailed)
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei project root.'}
$installer=Join-Path $root 'Installer\Install-HarikiriSaisei.ps1'
$builder=Join-Path $root 'Installer\Build-PortableLauncher.ps1'
$catalog=Join-Path $root 'Installer\games.json'
foreach($f in @($installer,$builder,$catalog)){if(-not(Test-Path -LiteralPath $f -PathType Leaf)){throw "Required source missing: $f"}}
$games=Get-Content -LiteralPath $catalog -Raw | ConvertFrom-Json
$entries=@($games)
if($null -ne $games.games){$entries=@($games.games)}
elseif($null -ne $games.titles){$entries=@($games.titles)}
$names=@{
 koushien='Koushien.exe'
 stadium='HarikiriStadium.exe'
 stadium88='HarikiriStadium88.exe'
 stadium3='HarikiriStadium3.exe'
 heisei='HarikiriHeisei.exe'
}
Write-Host '=== FIVE-GAME CATALOG ===' -ForegroundColor Cyan
@(foreach($g in $entries){
 $id=[string]$g.id
 [pscustomobject]@{Id=$id;Title=$g.title;ExpectedLauncher=$names[$id];CatalogSHA256=$g.sha256}
}) | Format-Table -AutoSize
Write-Host '=== SOURCE HASHES ===' -ForegroundColor Cyan
@(foreach($f in @($installer,$builder,$catalog)){
 [pscustomobject]@{File=$f.Substring($root.Length+1);SHA256=(Get-FileHash -LiteralPath $f -Algorithm SHA256).Hash}
}) | Format-List
Write-Host '=== SHARED-LAUNCHER ANCHORS ===' -ForegroundColor Cyan
$patterns=@('Koushien.exe','Start-Harikiri.exe','DisplaySettings.exe','runtime.exe','NativeName','CreateNoWindow','ProcessStartInfo','SetForegroundWindow','ShowWindow','installation.json','lastInstalledExe','HARIKIRI_KOSHIEN','selected.id','config.title')
foreach($f in @($installer,$builder)){
 Select-String -LiteralPath $f -SimpleMatch -Pattern $patterns | ForEach-Object {
  [pscustomobject]@{File=Split-Path $_.Path -Leaf;Line=$_.LineNumber;Text=$_.Line.Trim()}
 } | Format-Table -Wrap
}
Write-Host '=== NATIVE WINDOW / OVERLAY TITLE ANCHORS ===' -ForegroundColor Cyan
$native=Join-Path (Split-Path $root -Parent) 'nesrecomp\runner\cyc'
if(Test-Path -LiteralPath $native){
 $hits=Get-ChildItem -LiteralPath $native -Recurse -File -Include *.c,*.cpp,*.h -ErrorAction Stop | Select-String -SimpleMatch -Pattern @('SDL_CreateWindow','SDL_SetWindowTitle','recomp_runtime_ui_config','recomp_runtime_ui_create','"game"')
 $hits | Select-Object -First 60 | ForEach-Object { [pscustomobject]@{File=$_.Path;Line=$_.LineNumber;Text=$_.Line.Trim()} } | Format-Table -Wrap
 if(@($hits).Count -gt 60){Write-Host 'Showing first 60 title-related source matches.'}
}else{Write-Warning "Native source not found: $native"}
Write-Host '=== VERIFIED KOSHIEN BASELINE ===' -ForegroundColor Cyan
$save='C:\Games\HARIKIRI TEST\Test6-SavePath\runtime\saves\game.sav'
if(Test-Path -LiteralPath $save -PathType Leaf){
 $b=[IO.File]::ReadAllBytes($save)
 [pscustomobject]@{Path=$save;Bytes=$b.Length;Marker13FD=if($b.Length -gt 0x13FD){('0x{0:X2}' -f $b[0x13FD])}else{'INVALID'};SHA256=(Get-FileHash -LiteralPath $save -Algorithm SHA256).Hash}|Format-List
}else{Write-Host 'Known-good Test6 path not available; no files modified.'}
Write-Host 'READ-ONLY COMPLETE. No files modified, compiled, launched or committed.' -ForegroundColor Green
