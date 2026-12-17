# Read-only inventory of existing Harikiri native Windows builds.
# Run from HarikiriSaisei root. Does not run or modify any games.
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei root.'}
$base='C:\Games'
if(-not(Test-Path -LiteralPath $base)){throw "Missing: $base"}
$out=Join-Path $root '_local_inventory'
New-Item -ItemType Directory -Path $out -Force|Out-Null
$rows=@(Get-ChildItem -LiteralPath $base -Recurse -File -Filter 'harikiri_*.exe' -ErrorAction Stop | ForEach-Object {
 $exe=$_
 $folder=$exe.DirectoryName
 $cfg=Join-Path $folder 'config.ini'
 $manifest=Join-Path $folder 'installation.json'
 [pscustomobject]@{
  Game=$exe.BaseName;Folder=$folder;Bytes=$exe.Length;
  SHA256=(Get-FileHash -LiteralPath $exe.FullName -Algorithm SHA256).Hash.ToLowerInvariant();
  SDL2=(Test-Path -LiteralPath (Join-Path $folder 'SDL2.dll'));
  Config=(Test-Path -LiteralPath $cfg);
  Manifest=(Test-Path -LiteralPath $manifest);
  StartLauncher=(Test-Path -LiteralPath (Join-Path $folder 'Start-Harikiri.exe'));
  SettingsLauncher=(Test-Path -LiteralPath (Join-Path $folder 'Harikiri Settings.exe'));
  PublicRedistributionCleared=$false;
  GameplayVerified=$false
 }
})
$path=Join-Path $out ('native-runtime-inventory-'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'.csv')
$rows|Export-Csv -LiteralPath $path -NoTypeInformation -Encoding UTF8
$rows|Group-Object Game|ForEach-Object { [pscustomobject]@{Game=$_.Name;Builds=$_.Count;DistinctSHA256=@($_.Group|Select-Object -ExpandProperty SHA256 -Unique).Count}}|Format-Table -AutoSize
Write-Host "Inventory: $path"
Write-Host 'This does not establish ROM-free content or redistribution rights.'
