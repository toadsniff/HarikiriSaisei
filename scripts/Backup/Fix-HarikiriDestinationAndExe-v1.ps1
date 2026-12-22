# Harikiri Saisei - guarded destination and existing-install repair
# Windows PowerShell 5.1; run from HarikiriSaisei project root.
# Preview by default. -Apply backs up the installer in project root.
param([switch]$Apply)
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei project root.'}
$file=Join-Path $root 'Installer\Install-HarikiriSaisei.ps1'
if(-not(Test-Path -LiteralPath $file -PathType Leaf)){throw "Missing: $file"}
$s=Get-Content -LiteralPath $file -Raw
if($s.Contains('HARIKIRI_DESTINATION_REPAIR_V1')){Write-Host 'Already patched.';return}
function Replace-Once([string]$old,[string]$new){
 $script:matches=([regex]::Matches($script:s,[regex]::Escape($old))).Count
 if($script:matches -ne 1){throw "Expected one anchor, found $script:matches : $old"}
 $script:s=$script:s.Replace($old,$new)
}
# Repair the malformed statement only where the next line is the existing-install marker.
$lines = [regex]::Split($s, '\r?\n')
$locations = @()
for($j=0; $j -lt ($lines.Length - 1); $j++) {
    if($lines[$j].Trim() -eq "+'Koushien.exe''Koushien.exe'" -and
       $lines[$j+1].Contains('HARIKIRI_EXISTING_INSTALL_V1')) { $locations += $j }
}
if($locations.Count -ne 1){throw "Expected one damaged executable assignment before existing-install marker; found $($locations.Count). No changes."}
if(-not $s.Contains('function Get-HarikiriLauncherName')){throw 'Shared launcher-name function missing. No changes.'}
$lines[$locations[0]] = '   $exe=Join-Path $target (Get-HarikiriLauncherName ([string]$id)) # HARIKIRI_DESTINATION_REPAIR_V1'
$s = $lines -join "`r`n"
# Do not let programmatic Browse updates masquerade as typing. Explicitly apply the
# suggested child folder after the picker returns, if a ROM has been verified.
$old='if($null -ne $pickedPath){$dest.Text=$pickedPath}'
$n=([regex]::Matches($s,[regex]::Escape($old))).Count
if($n -ne 2){throw "Expected two Browse result handlers; found $n. No changes."}
$new=@'
if($null -ne $pickedPath){
        $script:destinationUpdating=$true
        try { $dest.Text=$pickedPath }
        finally { $script:destinationUpdating=$false }
        if($script:destinationCheckbox.Checked -and $null -ne $script:selected){
            Update-HarikiriDestinationPreview -selectedParent $pickedPath
        }
    }
'@
$s=$s.Replace($old,$new)
# Existing TextChanged handler already unchecks the checkbox for manual typing.
# Preserve Set-Destination and the checkbox CheckedChanged handler unchanged.
$tokens=$null;$errors=$null
[Management.Automation.Language.Parser]::ParseInput($s,[ref]$tokens,[ref]$errors)|Out-Null
if($errors.Count){throw "Patched installer parse error: $($errors[0].Message)"}
Write-Host 'PREVIEW PASS: repaired game-specific existing-install EXE and both Browse handlers.' -ForegroundColor Green
Write-Host 'Manual typing still unchecks the suggested-folder checkbox; programmatic Browse changes do not.'
Write-Host 'No change to native folder picker, save initialization, launcher generator or game builds.'
if(-not $Apply){Write-Host 'No files changed.';return}
$backup=Join-Path $root ('Install-HarikiriSaisei.before-destination-repair-'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'.ps1')
Copy-Item -LiteralPath $file -Destination $backup -ErrorAction Stop
try{[IO.File]::WriteAllText($file,$s,[Text.UTF8Encoding]::new($true))}
catch{Copy-Item -LiteralPath $backup -Destination $file -Force;throw}
Write-Host "PATCHED: $file" -ForegroundColor Green
Write-Host "BACKUP: $backup"
Write-Host 'Close installer, relaunch WSF, verify ROM, Browse parent, manual typing and checkbox before BUILD + INSTALL.'
