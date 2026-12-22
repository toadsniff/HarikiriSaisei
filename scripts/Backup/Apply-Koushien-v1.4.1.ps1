# Koushien v1.4.1 private patch: save path only.
# Run from HarikiriSaisei root. Preview default. -Apply backs up both source files in root.
# No installed game, ROM, save, executable, Git history or Defender settings touched.
param([switch]$Apply)
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei project root.'}
$installer=Join-Path $root 'Installer\Install-HarikiriSaisei.ps1'
foreach($f in @($installer)){if(-not(Test-Path -LiteralPath $f -PathType Leaf)){throw "Missing: $f"}}
$i=Get-Content -LiteralPath $installer -Raw
$marker='HARIKIRI_KOSHIEN_13FD_PRIVATE_V1'
if(-not $i.Contains($marker)){throw 'Expected v1.4 save initializer missing. No changes.'}
if(-not $i.Contains('$saveFolder = Join-Path $target ' + "'saves'")){throw 'Expected saveFolder anchor missing. No changes.'}
if($i.Contains('HARIKIRI_KOSHIEN_V141_SAVE_PATH')){Write-Host 'v1.4.1 save patch already applied.';return}
# Native executable resolves its save relative to its executable directory, as Test6 demonstrated.
$old='$saveFolder = Join-Path $target '+"'saves'"
$new='$saveFolder = Join-Path $target '+"'runtime\saves' # HARIKIRI_KOSHIEN_V141_SAVE_PATH"
if(([regex]::Matches($i,[regex]::Escape($old))).Count -ne 1){throw 'SaveFolder anchor not unique.'}
$i=$i.Replace($old,$new)
# Include a read-back check after creation, not only size.
$old="if ((Get-Item -LiteralPath `$savePath).Length -ne 5120) { throw 'Koshien save initialization size mismatch.' }"
$new="if ((Get-Item -LiteralPath `$savePath).Length -ne 5120 -or ([IO.File]::ReadAllBytes(`$savePath))[0x13FD] -ne 0x4B) { throw 'Koshien runtime save verification failed.' }"
if($i.Contains($old)){$i=$i.Replace($old,$new)}else{throw 'Save verification anchor missing.'}
# Launcher and display settings are intentionally unchanged.
$tokens=$null;$errors=$null
[Management.Automation.Language.Parser]::ParseInput($i,[ref]$tokens,[ref]$errors)|Out-Null
if($errors.Count){throw "Installer parse error: $($errors[0].Message)"}
Write-Host 'PREVIEW PASS: installer will create verified game.sav at runtime\saves\game.sav.' -ForegroundColor Green
Write-Host 'No change to ROM handling, working native binary, or custom DisplaySettings UI.'
Write-Warning 'Window caption, in-game overlay title and foreground activation are NOT changed by this patch; those need verified native UI source anchors.'
if(-not $Apply){Write-Host 'No files changed. Use -Apply to patch installer source.';return}
$stamp=Get-Date -Format 'yyyyMMdd-HHmmss'
$backup=Join-Path $root ("Install-HarikiriSaisei.v1.4.before-v1.4.1.$stamp.ps1")
Copy-Item -LiteralPath $installer -Destination $backup -ErrorAction Stop
try{[IO.File]::WriteAllText($installer,$i,[Text.UTF8Encoding]::new($true))}
catch{Copy-Item -LiteralPath $backup -Destination $installer -Force;throw}
Write-Host "PATCHED: $installer" -ForegroundColor Green
Write-Host "ROLLBACK: Copy-Item -LiteralPath '$backup' -Destination '$installer' -Force"
Write-Host 'Rebuild Koshien into a NEW EMPTY folder. Verify runtime\saves\game.sav before first launch.'
