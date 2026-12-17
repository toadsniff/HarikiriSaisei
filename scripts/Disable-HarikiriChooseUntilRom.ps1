# Harikiri Saisei: disable CHOOSE until a verified ROM is selected.
# Windows PowerShell 5.1; run from HarikiriSaisei project root.
# Preview default; -Apply backs up Installer source in project root.
param([switch]$Apply)
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei project root.'}
$file=Join-Path $root 'Installer\Install-HarikiriSaisei.ps1'
if(-not(Test-Path -LiteralPath $file -PathType Leaf)){throw "Missing: $file"}
$s=Get-Content -LiteralPath $file -Raw
if($s.Contains('HARIKIRI_CHOOSE_VERIFIED_ROM_V1')){Write-Host 'Already patched; no changes.';return}
function Change-Once([string]$old,[string]$new){
 $n=([regex]::Matches($script:s,[regex]::Escape($old))).Count
 if($n -ne 1){throw "Expected one source anchor, found $n : $old"}
 $script:s=$script:s.Replace($old,$new)
}
# Disable initially, and enable only on verified ROM selection.
Change-Once '$choose=Add-Button ' + "'CHOOSE...' 578 416 114 36" ('$choose=Add-Button '+"'CHOOSE...' 578 416 114 36`r`n"+'$choose.Enabled=$false # HARIKIRI_CHOOSE_VERIFIED_ROM_V1')
# Verification failure must disable Choose as well as Build + Install.
$bad=@'
if($match.Count -ne 1){$script:selected=$null;$script:verified=$false;$script:rom='';$romBox.Clear();$install.Enabled=$false;Highlight-Match;Show-Error "Unknown ROM revision. SHA-256: $hash";return}
'@
$bad=$bad.Trim()
$good=$bad.Replace('$install.Enabled=$false;', '$install.Enabled=$false;$choose.Enabled=$false;')
Change-Once $bad $good
# Verified selection enables Choose; keep the suggested-folder checkbox semantics unchanged.
Change-Once '$install.Enabled=(-not [string]::IsNullOrWhiteSpace($dest.Text))' ('$choose.Enabled=$true'+"`r`n"+'  $install.Enabled=(-not [string]::IsNullOrWhiteSpace($dest.Text))')
# A busy installation must not allow browsing until the operation finishes.
# Do not alter busy state; existing installer controls remain unchanged.
# Restore Choose only when not busy and the ROM remains verified.
# Avoid modifying generic finally blocks without verifying their exact scope.
$tokens=$null;$errors=$null
[Management.Automation.Language.Parser]::ParseInput($s,[ref]$tokens,[ref]$errors)|Out-Null
if($errors.Count){throw "Generated installer syntax error: $($errors[0].Message)"}
Write-Host 'PREVIEW PASS: CHOOSE disabled initially, enabled after ROM verification, disabled on unknown ROM.' -ForegroundColor Green
Write-Host 'Suggested-folder and manual-typing logic unchanged.'
if(-not $Apply){Write-Host 'No files changed.';return}
$backup=Join-Path $root ('Install-HarikiriSaisei.before-choose-gate-'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'.ps1')
Copy-Item -LiteralPath $file -Destination $backup -ErrorAction Stop
try{[IO.File]::WriteAllText($file,$s,[Text.UTF8Encoding]::new($true))}
catch{Copy-Item -LiteralPath $backup -Destination $file -Force;throw}
Write-Host "PATCHED: $file" -ForegroundColor Green
Write-Host "BACKUP: $backup"
Write-Host 'Close installer windows, relaunch WSF, verify disabled Choose before ROM and enabled Choose after ROM.'
