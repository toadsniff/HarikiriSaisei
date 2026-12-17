# Harikiri Saisei compiler-free backend. Called by EXISTING custom WinForms installer.
# Does not display UI or compile code. Returns installation metadata to caller.
# Windows PowerShell 5.1. No ROMs or game binaries are included in this script.
function Install-HarikiriGenericRuntime {
 [CmdletBinding()]
 param(
  [Parameter(Mandatory=$true)][string]$RomPath,
  [Parameter(Mandatory=$true)][string]$GameId,
  [Parameter(Mandatory=$true)][string]$Destination,
  [Parameter(Mandatory=$true)][string]$CatalogPath,
  [Parameter(Mandatory=$true)][string]$PayloadDirectory,
  [Parameter(Mandatory=$true)][string]$LauncherTemplate,
  [scriptblock]$ProgressCallback
 )
 $ErrorActionPreference='Stop'
 function Progress([int]$percent,[string]$message){if($ProgressCallback){& $ProgressCallback $percent $message}}
 foreach($path in @($RomPath,$CatalogPath,$LauncherTemplate)){
  if(-not(Test-Path -LiteralPath $path -PathType Leaf)){throw "Required file missing: $path"}
 }
 if(-not(Test-Path -LiteralPath $PayloadDirectory -PathType Container)){throw 'Runtime payload directory missing.'}
 $games=@(Get-Content -LiteralPath $CatalogPath -Raw|ConvertFrom-Json|ForEach-Object {$_})
 $matches=@($games|Where-Object {[string]$_.id -eq $GameId})
 if($matches.Count -ne 1){throw "Unknown or duplicate game ID: $GameId"}
 $expected=([string]$matches[0].sha256).ToLowerInvariant()
 if($expected -notmatch '^[a-f0-9]{64}$'){throw 'Invalid catalog SHA-256.'}
 $actual=(Get-FileHash -LiteralPath $RomPath -Algorithm SHA256).Hash.ToLowerInvariant()
 if($actual -ne $expected){throw "Unsupported ROM revision for $GameId. SHA-256: $actual"}
 Progress 10 'ROM verified'
 $runtimeExe=Join-Path $PayloadDirectory 'cyc_window.exe'
 if(-not(Test-Path -LiteralPath $runtimeExe -PathType Leaf)){throw 'Generic cyc_window.exe missing.'}
 $destFull=[IO.Path]::GetFullPath($Destination)
 if(Test-Path -LiteralPath $destFull){
  if(@(Get-ChildItem -LiteralPath $destFull -Force).Count -gt 0){throw "Destination is not empty: $destFull"}
 }
 # Prevent accidental installation into the source payload or ROM directory.
 $payloadFull=[IO.Path]::GetFullPath($PayloadDirectory).TrimEnd('\')
 $romFull=[IO.Path]::GetFullPath($RomPath)
 if($destFull.TrimEnd('\').Equals($payloadFull,[StringComparison]::OrdinalIgnoreCase) -or $romFull.StartsWith($destFull.TrimEnd('\')+'\',[StringComparison]::OrdinalIgnoreCase)){
  throw 'Destination overlaps runtime payload or ROM source.'
 }
 $created=$false
 try{
  if(-not(Test-Path -LiteralPath $destFull)){New-Item -ItemType Directory -Path $destFull -Force|Out-Null;$created=$true}
  $runtimeDest=Join-Path $destFull 'Runtime'
  New-Item -ItemType Directory -Path $runtimeDest -ErrorAction Stop|Out-Null
  $runtimeFiles=@(Get-ChildItem -LiteralPath $PayloadDirectory -File | Where-Object {$_.Name -eq 'cyc_window.exe' -or $_.Extension -ieq '.dll'})
  foreach($file in $runtimeFiles){Copy-Item -LiteralPath $file.FullName -Destination (Join-Path $runtimeDest $file.Name) -ErrorAction Stop}
  Progress 45 'Generic runtime installed'
  $installedRom=Join-Path $destFull 'user-rom.nes'
  Copy-Item -LiteralPath $RomPath -Destination $installedRom -ErrorAction Stop
  if((Get-FileHash -LiteralPath $installedRom -Algorithm SHA256).Hash.ToLowerInvariant() -ne $expected){throw 'Installed ROM failed SHA-256 verification.'}
  Progress 70 'ROM copied and verified'
  $safeTitle=([string]$matches[0].title) -replace '[\\/:*?"<>|]','_'
  $launcher=Join-Path $destFull ($safeTitle+'.exe')
  Copy-Item -LiteralPath $LauncherTemplate -Destination $launcher -ErrorAction Stop
  $launchInfo=[ordered]@{gameId=$GameId;romSHA256=$expected;runtime='Runtime/cyc_window.exe'}
  $launchInfo|ConvertTo-Json|Set-Content -LiteralPath (Join-Path $destFull 'launcher.json') -Encoding UTF8
  $installInfo=[ordered]@{gameId=$GameId;title=[string]$matches[0].title;romSHA256=$expected;runtimeSHA256=(Get-FileHash -LiteralPath (Join-Path $runtimeDest 'cyc_window.exe') -Algorithm SHA256).Hash.ToLowerInvariant();installedUtc=(Get-Date).ToUniversalTime().ToString('o');compilerUsed=$false}
  $installInfo|ConvertTo-Json|Set-Content -LiteralPath (Join-Path $destFull 'installation.json') -Encoding UTF8
  Progress 100 'Installation complete'
  return [pscustomobject]@{GameId=$GameId;Title=$matches[0].title;Destination=$destFull;Launcher=$launcher;Runtime=(Join-Path $runtimeDest 'cyc_window.exe');ROMHash=$expected;Status='installed-unlaunched'}
 }catch{
  # Delete only the newly created directory from this attempt, never an existing destination.
  if($created -and (Test-Path -LiteralPath $destFull)){Remove-Item -LiteralPath $destFull -Recurse -Force -ErrorAction SilentlyContinue}
  throw
 }
}
