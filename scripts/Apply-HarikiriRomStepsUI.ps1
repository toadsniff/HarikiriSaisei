# Harikiri Saisei: green ROM selection CTA + compact three-step guidance.
# Windows PowerShell 5.1. Run from HarikiriSaisei project root.
# Preview default; -Apply backs up original installer in project root.
# No build, launcher, destination picker, checkbox, saves or Git changes.
param([switch]$Apply)
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei root.'}
$file=Join-Path $root 'Installer\Install-HarikiriSaisei.ps1'
if(-not(Test-Path -LiteralPath $file -PathType Leaf)){throw "Missing installer: $file"}
$s=Get-Content -LiteralPath $file -Raw
if($s.Contains('HARIKIRI_ROM_STEPS_UI_V1')){Write-Host 'Already patched; no changes.';return}
function Replace-Once([string]$old,[string]$new){
 $n=([regex]::Matches($script:s,[regex]::Escape($old))).Count
 if($n -ne 1){throw "Expected one exact anchor; found $n : $old"}
 $script:s=$script:s.Replace($old,$new)
}
# Reuse the existing instructions area without changing control positions.
$old = '$instructions=Add-Label ' + "'Verify your ROM, compile the corresponding Windows build, and install your game.' 26 88 670 20 9 " + '$false'
$new = '$instructions=Add-Label ' + "'STEP 1  Select ROM   >   STEP 2  Choose destination   >   STEP 3  Build + Install' 26 88 670 20 9 " + '$true'
Replace-Once $old $new
$old = '$pick=Add-Button ' + "'SELECT YOUR ROM' 27 341 174 37"
$new=@'
$pick=Add-Button '1  SELECT YOUR ROM' 27 341 174 37
# HARIKIRI_ROM_STEPS_UI_V1: green first action, without changing its click handler.
$pick.BackColor=[Drawing.ColorTranslator]::FromHtml('#2D6A4F')
$pick.ForeColor=[Drawing.Color]::White
$pick.FlatAppearance.BorderColor=[Drawing.ColorTranslator]::FromHtml('#52D697')
$pick.FlatAppearance.BorderSize=2
'@
$new=$new.Trim()
Replace-Once $old $new
# Existing verified-state transition: change button text only, not behavior.
$old='$romBox.Text=$script:rom'
$new=@'
$romBox.Text=$script:rom
  $pick.Text='ROM VERIFIED  (Change ROM)'
  $pick.BackColor=[Drawing.ColorTranslator]::FromHtml('#2D6A4F')
  $pick.ForeColor=[Drawing.Color]::White
'@
$new=$new.Trim()
Replace-Once $old $new
# Invalid ROM must restore the call-to-action; do not modify validation semantics.
$old='$romBox.Clear();$install.Enabled=$false;'
$new=@'
$romBox.Clear();$install.Enabled=$false;$pick.Text='1  SELECT YOUR ROM';
'@
$new=$new.Trim()
Replace-Once $old $new
# Update only the initial status label.
$old = '$status=Add-Label ' +
    "'Ready. Select a ROM to begin.' 250 473 442 53 10"

$new = '$status=Add-Label ' +
    "'STEP 1: Select your ROM to begin.' 250 473 442 53 10"

Replace-Once $old $new# Syntax-check generated installer source.
$tokens=$null;$errors=$null
[System.Management.Automation.Language.Parser]::ParseInput($s,[ref]$tokens,[ref]$errors)|Out-Null
if($errors.Count){throw "Generated installer syntax error: $($errors[0].Message)"}
Write-Host 'PREVIEW PASS: green ROM button and three-step guidance ready.' -ForegroundColor Green
Write-Host 'ROM validation, Browse, checkbox, game builds and saves unchanged.'
if(-not $Apply){Write-Host 'No files changed.';return}
$backup=Join-Path $root ('Install-HarikiriSaisei.before-rom-steps-'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'.ps1')
Copy-Item -LiteralPath $file -Destination $backup -ErrorAction Stop
try{[IO.File]::WriteAllText($file,$s,[Text.UTF8Encoding]::new($true))}
catch{Copy-Item -LiteralPath $backup -Destination $file -Force;throw}
Write-Host "PATCHED: $file" -ForegroundColor Green
Write-Host "BACKUP: $backup"
Write-Host 'Close installer, relaunch WSF, verify initial green button and verified-ROM state.'
