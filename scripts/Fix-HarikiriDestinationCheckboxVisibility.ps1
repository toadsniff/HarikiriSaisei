# Fix destination checkbox occlusion in existing Harikiri WinForms installer.
# Preview default. -Apply backs up script. -Rollback -Apply restores backup.
param([switch]$Apply,[switch]$Rollback)
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei project root.'}
$file=Join-Path $root 'Installer\Install-HarikiriSaisei.ps1'
$backups=Join-Path $root '_local_builds\patch_backups'
if(-not(Test-Path -LiteralPath $file -PathType Leaf)){throw "Missing: $file"}
if($Rollback){
 $previous=@(Get-ChildItem -LiteralPath $backups -File -Filter 'Install-HarikiriSaisei.pre-checkbox-visibility-*.ps1' -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending)
 if($previous.Count -eq 0){throw 'No checkbox-visibility backup found.'}
 Write-Host "Restore candidate: $($previous[0].FullName)"
 if(-not $Apply){return}
 Copy-Item -LiteralPath $file -Destination (Join-Path $backups ('Install-HarikiriSaisei.before-checkbox-visibility-rollback-'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'.ps1'))
 Copy-Item -LiteralPath $previous[0].FullName -Destination $file -Force
 Write-Host 'Restored original installer source.' -ForegroundColor Green
 return
}
$s=Get-Content -LiteralPath $file -Raw
if(-not $s.Contains('HARIKIRI_DESTINATION_UX_V1')){throw 'Destination UX patch not present. No changes made.'}
if($s.Contains('HARIKIRI_CHECKBOX_VISIBILITY_V2')){Write-Host 'Visibility fix already present.';return}
$pattern='(?m)^(?<indent>\s*)\$script:destinationCheckbox\.SetBounds\((?<x>\d+),(?<y>\d+),(?<w>\d+),(?<h>\d+)\)\s*$'
$m=[regex]::Matches($s,$pattern)
if($m.Count -ne 1){throw "Expected exactly one checkbox SetBounds; found $($m.Count). No changes made."}
$y=[int]$m[0].Groups['y'].Value
# The screenshot shows the destination label overlaying the checkbox on the same row.
# Move the checkbox beyond the label's text, keep it inside the 720px form,
# and explicitly raise its z-order after all controls have been added.
$newBounds='$script:destinationCheckbox.SetBounds(350,'+$y+',340,24)'
$s=$s.Substring(0,$m[0].Index)+$m[0].Groups['indent'].Value+$newBounds+$s.Substring($m[0].Index+$m[0].Length)
$add='$form.Controls.Add($script:destinationCheckbox)'
if(([regex]::Matches($s,[regex]::Escape($add))).Count -ne 1){throw 'Checkbox form-add anchor not unique. No changes made.'}
$s=$s.Replace($add,$add+"`r`n# HARIKIRI_CHECKBOX_VISIBILITY_V2 - ensure wide destination label cannot cover checkbox.`r`n`$script:destinationCheckbox.BringToFront()`r`n`$form.Add_Shown({`$script:destinationCheckbox.BringToFront()})")
$tokens=$null;$errs=$null
[Management.Automation.Language.Parser]::ParseInput($s,[ref]$tokens,[ref]$errs)|Out-Null
if($errs.Count){throw "PowerShell syntax check failed: $($errs[0].Message). No changes made."}
Write-Host "Preview passed: checkbox moved to x=350, y=$y and raised above destination label." -ForegroundColor Green
if(-not $Apply){Write-Host 'No files changed.';return}
New-Item -ItemType Directory -Path $backups -Force|Out-Null
$backup=Join-Path $backups ('Install-HarikiriSaisei.pre-checkbox-visibility-'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'.ps1')
Copy-Item -LiteralPath $file -Destination $backup
try{[IO.File]::WriteAllText($file,$s,[Text.UTF8Encoding]::new($true))}
catch{Copy-Item -LiteralPath $backup -Destination $file -Force;throw}
Write-Host "Applied. Backup: $backup" -ForegroundColor Green
Write-Host 'Close and reopen installer to test checkbox visibility and interaction.'
