# Harikiri Saisei - minimal, guarded ROM selection visual patch.
# Windows PowerShell 5.1. Run from HarikiriSaisei project root.
# Preview is default. -Apply backs up the original installer in project root.
# Does not change ROM verification, events, picker, checkbox, build or saves.
param([switch]$Apply)
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei') { throw 'Run from HarikiriSaisei project root.' }
$file=Join-Path $root 'Installer\Install-HarikiriSaisei.ps1'
if(-not(Test-Path -LiteralPath $file -PathType Leaf)){throw "Missing: $file"}
$original=Get-Content -LiteralPath $file -Raw
$marker='HARIKIRI_ROM_VISUAL_SAFE_V2'
if($original.Contains($marker)){Write-Host 'Already applied. No changes.';return}
# Do not edit the button constructor or any event handlers. Add style only AFTER construction.
$buttonLine='$pick=Add-Button ''SELECT YOUR ROM'' 27 341 174 37'
$stepLine='$instructions=Add-Label ''Verify your ROM, compile the corresponding Windows build, and install your game.'' 26 88 670 20 9 $false'
$expected=@(
    [pscustomobject]@{Label='ROM button';Anchor=$buttonLine},
    [pscustomobject]@{Label='Instruction label';Anchor=$stepLine}
)
foreach($entry in $expected){
 $count=([regex]::Matches($original,[regex]::Escape($entry.Anchor))).Count
 if($count -ne 1){throw "$($entry.Label): expected one exact source anchor, found $count. No changes."}
}
$style=@'
# HARIKIRI_ROM_VISUAL_SAFE_V2 - visual styling only; existing click handler retained.
$pick.BackColor=[Drawing.ColorTranslator]::FromHtml('#2D6A4F')
$pick.ForeColor=[Drawing.Color]::White
$pick.FlatAppearance.BorderColor=[Drawing.ColorTranslator]::FromHtml('#52D697')
$pick.FlatAppearance.BorderSize=2
'@
$replacementButton=$buttonLine+"`r`n"+$style.TrimEnd()
$replacementSteps='$instructions=Add-Label ''STEP 1  Select ROM   >   STEP 2  Choose destination   >   STEP 3  Build + Install'' 26 88 670 20 9 $true'
$patched=$original.Replace($buttonLine,$replacementButton).Replace($stepLine,$replacementSteps)
# Parse the ORIGINAL as well as the modified source. If the original has an error,
# don't pretend this UI patch repairs it.
foreach($item in @([pscustomobject]@{Name='original';Text=$original},[pscustomobject]@{Name='patched';Text=$patched})){
 $tokens=$null;$parseErrors=$null
 [System.Management.Automation.Language.Parser]::ParseInput($item.Text,[ref]$tokens,[ref]$parseErrors)|Out-Null
 if($parseErrors.Count){throw "$($item.Name) installer has syntax error: $($parseErrors[0].Message)"}
}
# Confirm changes are exactly two substitutions; avoid accidentally changing startup code.
if(-not $patched.Contains($marker) -or -not $patched.Contains($replacementSteps)) {throw 'Patch verification failed.'}
Write-Host 'PREVIEW PASS: green ROM button and three-step instruction label only.' -ForegroundColor Green
Write-Host 'ROM validation, status messages, startup logic, click handlers, and installer actions unchanged.'
if(-not $Apply){Write-Host 'No files changed.';return}
$stamp=Get-Date -Format 'yyyyMMdd-HHmmss'
$backup=Join-Path $root ("Install-HarikiriSaisei.before-rom-visual-v2-$stamp.ps1")
Copy-Item -LiteralPath $file -Destination $backup -ErrorAction Stop
try{
 [IO.File]::WriteAllText($file,$patched,[Text.UTF8Encoding]::new($true))
 $readBack=Get-Content -LiteralPath $file -Raw
 if(-not $readBack.Contains($marker)){throw 'Read-back verification failed.'}
}catch{
 Copy-Item -LiteralPath $backup -Destination $file -Force
 throw
}
Write-Host "PATCHED: $file" -ForegroundColor Green
Write-Host "BACKUP: $backup"
Write-Host 'Next: launch installer via wscript.exe; no game build required.'
