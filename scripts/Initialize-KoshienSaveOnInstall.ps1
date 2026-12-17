# Koshien native installer save initialization helper (Windows PowerShell 5.1).
# Does not embed or invent game data. Requires a separately validated blank-tournament
# save template derived from verified initialization logic, not a player's save.
# Preview default. -Apply writes ONLY if destination game.sav does not exist.
param(
 [Parameter(Mandatory=$true)][string]$InstallFolder,
 [Parameter(Mandatory=$true)][string]$VerifiedRomPath,
 [Parameter(Mandatory=$true)][string]$CatalogPath,
 [Parameter(Mandatory=$true)][string]$TemplatePath,
 [Parameter(Mandatory=$true)][string]$TemplateSHA256,
 [switch]$Apply
)
$ErrorActionPreference='Stop'
foreach($p in @($VerifiedRomPath,$CatalogPath,$TemplatePath)){
 if(-not(Test-Path -LiteralPath $p -PathType Leaf)){throw "Missing prerequisite: $p"}
}
$games=@(Get-Content -LiteralPath $CatalogPath -Raw|ConvertFrom-Json|ForEach-Object {$_})
$game=@($games|Where-Object {[string]$_.id -eq 'koushien'})
if($game.Count -ne 1){throw 'Expected exactly one Koshien catalog entry.'}
$romHash=(Get-FileHash -LiteralPath $VerifiedRomPath -Algorithm SHA256).Hash.ToLowerInvariant()
if($romHash -ne ([string]$game[0].sha256).ToLowerInvariant()){throw 'ROM revision not recognized as verified Koshien.'}
$expectedTemplate=$TemplateSHA256.Trim().ToLowerInvariant()
if($expectedTemplate -notmatch '^[a-f0-9]{64}$'){throw 'Invalid expected template SHA-256.'}
$templateHash=(Get-FileHash -LiteralPath $TemplatePath -Algorithm SHA256).Hash.ToLowerInvariant()
if($templateHash -ne $expectedTemplate){throw 'Template hash mismatch. No changes made.'}
if((Get-Item -LiteralPath $TemplatePath).Length -ne 5120){throw 'Expected a 5,120-byte template. No changes made.'}
# This helper cannot independently prove a save is a blank tournament.
# A template must pass isolated first-boot/second-boot graphical tests and provenance review.
$target=[IO.Path]::GetFullPath($InstallFolder)
if(-not(Test-Path -LiteralPath $target -PathType Container)){throw 'Install folder does not exist. Complete native compilation first.'}
$saveDir=Join-Path $target 'saves'
$save=Join-Path $saveDir 'game.sav'
if(Test-Path -LiteralPath $save){Write-Host 'Existing game.sav preserved; no changes.';return}
Write-Host "Verified ROM: $romHash"
Write-Host "Template SHA-256: $templateHash"
Write-Host "Would create: $save"
if(-not $Apply){Write-Host 'PREVIEW ONLY. No files changed.';return}
# No overwrite; exclusive CreateNew guards against races.
if(-not(Test-Path -LiteralPath $saveDir)){New-Item -ItemType Directory -Path $saveDir -ErrorAction Stop|Out-Null}
$input=[IO.File]::OpenRead($TemplatePath)
try{
 $output=[IO.File]::Open($save,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
 try{$input.CopyTo($output)}finally{$output.Dispose()}
}finally{$input.Dispose()}
if((Get-FileHash -LiteralPath $save -Algorithm SHA256).Hash.ToLowerInvariant() -ne $templateHash){throw 'Created save failed hash validation. Inspect without launching.'}
Write-Host 'Created Koshien game.sav from externally validated template. Native game not launched.' -ForegroundColor Green
