# Read-only Koshien save-path contract check, Windows PowerShell 5.1.
param([string]$InstallFolder='C:\Games\Kyuukyoku Harikiri Koushien')
$ErrorActionPreference='Stop'
$folder=[IO.Path]::GetFullPath($InstallFolder)
$save=Join-Path (Join-Path $folder 'saves') 'game.sav'
$found=Test-Path -LiteralPath $save -PathType Leaf
[pscustomobject]@{
 Game='koushien';CanonicalSavePath=$save;Exists=$found;
 SizeBytes=if($found){(Get-Item -LiteralPath $save).Length}else{$null};
 SHA256=if($found){(Get-FileHash -LiteralPath $save -Algorithm SHA256).Hash.ToLowerInvariant()}else{''};
 PathContract=if($found){'PASS: canonical path present'}else{'PENDING: canonical save absent'};
 ContentValidated=$false
}|Format-List
Write-Host 'Read-only check; no game or save modified.'
