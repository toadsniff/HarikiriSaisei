# Read-only installed-game launch diagnostic, Windows PowerShell 5.1.
# Run from HarikiriSaisei root. Does not copy or change installed game files.
param([string]$InstallDir='C:\Games\Kyuukyoku Harikiri Stadium',[int]$ObserveSeconds=12)
$ErrorActionPreference='Stop'
if ($ObserveSeconds -lt 3 -or $ObserveSeconds -gt 60) { throw 'ObserveSeconds must be between 3 and 60.' }
$project=(Get-Location).Path
if ((Split-Path $project -Leaf) -ne 'HarikiriSaisei') { throw 'Run from HarikiriSaisei project root.' }
if (-not (Test-Path -LiteralPath $InstallDir -PathType Container)) { throw "Install folder missing: $InstallDir" }
$outDir=Join-Path $project '_local_inventory'
New-Item -ItemType Directory -Force -Path $outDir | Out-Null
$stamp=Get-Date -Format 'yyyyMMdd-HHmmss'
$out=Join-Path $outDir "installed-launch-$stamp.json"
$exeFiles=@(Get-ChildItem -LiteralPath $InstallDir -Filter 'harikiri_*.exe' -File)
if ($exeFiles.Count -ne 1) { throw "Expected exactly one harikiri_*.exe in $InstallDir; found $($exeFiles.Count). No launch attempted." }
$exe=$exeFiles[0]
$files=@(Get-ChildItem -LiteralPath $InstallDir -File | ForEach-Object {
 [pscustomobject]@{Name=$_.Name;Bytes=$_.Length;SHA256=if($_.Extension -in @('.exe','.dll','.json')){(Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256).Hash.ToLowerInvariant()}else{''}}
})
$missing=@('SDL2.dll' | Where-Object { -not (Test-Path -LiteralPath (Join-Path $InstallDir $_)) })
$manifest=Join-Path $InstallDir 'installation.json'
$manifestText=if(Test-Path -LiteralPath $manifest){Get-Content -LiteralPath $manifest -Raw}else{''}
$start=Get-Date
$launchStatus='not-attempted';$exitCode=$null;$pidValue=$null;$errorText='';$eventMatches=@()
if($missing.Count -gt 0){$launchStatus='missing-dependency';$errorText="Missing: $($missing -join ', ')"}
else {
 try {
  $proc=Start-Process -FilePath $exe.FullName -WorkingDirectory $InstallDir -PassThru -ErrorAction Stop
  $pidValue=$proc.Id
  $launchStatus='running-at-start'
  if($proc.WaitForExit($ObserveSeconds*1000)){
   $proc.Refresh();$exitCode=$proc.ExitCode
   $launchStatus=if($exitCode -eq 0){'exited-zero-early'}else{'exited-nonzero-early'}
  }else{
   $launchStatus='still-running-after-observation'
   # Do not terminate a game that successfully remained open.
  }
  $proc.Dispose()
 }catch { $launchStatus='launch-error';$errorText=$_.Exception.ToString() }
}
try {
 $eventMatches=@(Get-WinEvent -FilterHashtable @{LogName='Application';StartTime=$start.AddSeconds(-3)} -ErrorAction Stop |
  Where-Object { $_.Id -in @(1000,1001,1026) -and ($_.Message -match [regex]::Escape($exe.Name) -or $_.Message -match 'SDL2|VCRUNTIME|MSVCP') } |
  Select-Object -First 8 TimeCreated,ProviderName,Id,Message)
}catch {$eventMatches=@([pscustomobject]@{Note='Application event log unavailable';Error=$_.Exception.Message})}
$report=[pscustomobject]@{TimeUtc=(Get-Date).ToUniversalTime().ToString('o');InstallDirectory=$InstallDir;Executable=$exe.FullName;Files=$files;MissingKnownDependencies=$missing;InstallationManifest=$manifestText;LaunchStatus=$launchStatus;ExitCode=$exitCode;ProcessId=$pidValue;LaunchError=$errorText;ApplicationEvents=$eventMatches;ObservationSeconds=$ObserveSeconds;GameplayVerified=$false}
$report | ConvertTo-Json -Depth 7 | Set-Content -LiteralPath $out -Encoding UTF8
Write-Host "Launch status: $launchStatus"
if($null -ne $exitCode){Write-Host "Exit code: $exitCode"}
if($errorText){Write-Host "Error: $errorText"}
Write-Host "Report: $out"
Write-Host 'No installed files were modified. A running process is not proof of gameplay.'
