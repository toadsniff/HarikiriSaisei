# Harikiri Saisei - guarded destination UX upgrade, Windows PowerShell 5.1.
# Preview default; -Apply backs up original. -Rollback -Apply restores it.
# Requires the existing custom WinForms installer; never touches installed games.
param([switch]$Apply,[switch]$Rollback)
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei project root.'}
$file=Join-Path $root 'Installer\Install-HarikiriSaisei.ps1'
$backups=Join-Path $root '_local_builds\patch_backups'
if(-not(Test-Path -LiteralPath $file -PathType Leaf)){throw "Missing: $file"}
if($Rollback){
 $prior=@(Get-ChildItem -LiteralPath $backups -Filter 'Install-HarikiriSaisei.pre-destinationUX-*.ps1' -File -ErrorAction SilentlyContinue|Sort-Object LastWriteTime -Descending)
 if(-not $prior.Count){throw 'No destination UX backup found.'}
 Write-Host "Restore candidate: $($prior[0].FullName)"
 if(-not $Apply){return}
 Copy-Item -LiteralPath $file -Destination (Join-Path $backups ('Install-HarikiriSaisei.before-destinationUX-rollback-'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'.ps1'))
 Copy-Item -LiteralPath $prior[0].FullName -Destination $file -Force
 Write-Host 'Restored original installer source.' -ForegroundColor Green
 return
}
$s=Get-Content -LiteralPath $file -Raw
if($s.Contains('HARIKIRI_DESTINATION_UX_V1')){Write-Host 'Already patched.';return}
if(-not $s.Contains('HARIKIRI_GENERIC_BACKEND_V1')){throw 'Expected compiler-free backend integration missing. No changes.'}
# Keep the original WinForms design, and anchor to the existing install handler.
$installAnchor='$install.Add_Click({'
if(([regex]::Matches($s,[regex]::Escape($installAnchor))).Count -ne 1){throw 'Install click anchor not unique.'}
$targetAnchor='$target=[IO.Path]::GetFullPath($dest.Text.Trim())'
if(([regex]::Matches($s,[regex]::Escape($targetAnchor))).Count -ne 1){throw 'Expected destination target assignment missing or ambiguous.'}
# Locate the label/control declarations before the install click.
$prefix=$s.Substring(0,$s.IndexOf($installAnchor))
$labelMatches=[regex]::Matches($prefix,'(?m)^\s*\$\w+\s*=\s*Add-Label\s+''INSTALL DESTINATION''[^\r\n]*')
if($labelMatches.Count -ne 1){throw "Expected one INSTALL DESTINATION label, found $($labelMatches.Count). No changes."}
$labelLine=$labelMatches[0].Value
# Require the original label to use literal x/y/w/h geometry to position the checkbox safely.
if($labelLine -notmatch 'Add-Label\s+''INSTALL DESTINATION''\s+(\d+)\s+(\d+)\s+(\d+)\s+(\d+)'){throw 'Destination label geometry not recognized.'}
$lx=[int]$Matches[1];$ly=[int]$Matches[2];$lw=[int]$Matches[3]
$cx=$lx+260;$cy=$ly-1
# Insert helper + checkbox before install click. Existing controls remain unchanged.
$block=@'
# HARIKIRI_DESTINATION_UX_V1 - suggested folder, confirmation and safe install path.
$script:destinationParent=''
$script:destinationAutoText=''
$script:destinationUpdating=$false
$script:destinationCheckbox=[Windows.Forms.CheckBox]::new()
$script:destinationCheckbox.Text='Create suggested game folder'
$script:destinationCheckbox.Checked=$true
$script:destinationCheckbox.AutoSize=$true
$script:destinationCheckbox.ForeColor=[Drawing.ColorTranslator]::FromHtml('#D8DEE9')
$script:destinationCheckbox.BackColor=$form.BackColor
$script:destinationCheckbox.SetBounds(__X__,__Y__,330,24)
$form.Controls.Add($script:destinationCheckbox)
function Get-HarikiriSuggestedPath([string]$path,[string]$title,[bool]$enabled){
 $raw=$path.Trim()
 if(-not $raw){throw 'Choose an installation destination.'}
 $full=[IO.Path]::GetFullPath($raw)
 if($full.Length -gt [IO.Path]::GetPathRoot($full).Length){$full=$full.TrimEnd('\')}
 if(-not $enabled -or -not $title){return $full}
 $safe=($title -replace '[\\/:*?"<>|]','_').Trim().TrimEnd('.')
 if(-not $safe){throw 'Game title is invalid for a folder name.'}
 if([IO.Path]::GetFileName($full).Equals($safe,[StringComparison]::OrdinalIgnoreCase)){return $full}
 return (Join-Path $full $safe)
}
function Update-HarikiriDestinationPreview {
 if($script:destinationUpdating){return}
 if(-not $script:selected){return}
 $script:destinationUpdating=$true
 try{
  $current=$dest.Text.Trim()
  if(-not $current){return}
  if($current -ne $script:destinationAutoText){$script:destinationParent=$current}
  if(-not $script:destinationParent){$script:destinationParent=$current}
  $resolved=Get-HarikiriSuggestedPath $script:destinationParent ([string]$script:selected.title) $script:destinationCheckbox.Checked
  $dest.Text=$resolved
  $script:destinationAutoText=$resolved
 }finally{$script:destinationUpdating=$false}
}
$script:destinationCheckbox.Add_CheckedChanged({Update-HarikiriDestinationPreview})
$dest.Add_Leave({Update-HarikiriDestinationPreview})
'@
$block=$block.Replace('__X__',[string]$cx).Replace('__Y__',[string]$cy)
$s=$s.Replace($installAnchor,$block+"`r`n"+$installAnchor)
# At install time normalize even if user didn't tab away from the destination textbox.
$replacement=@'
   # HARIKIRI_DESTINATION_UX_V1 - resolve parent/game name at install time.
   $rawDestination=$dest.Text.Trim()
   if($rawDestination -ne $script:destinationAutoText){$script:destinationParent=$rawDestination}
   if(-not $script:destinationParent){$script:destinationParent=$rawDestination}
   $target=Get-HarikiriSuggestedPath $script:destinationParent ([string]$script:selected.title) $script:destinationCheckbox.Checked
   $dest.Text=$target
   $script:destinationAutoText=$target
   $existingFolder=Test-Path -LiteralPath $target -PathType Container
   if($existingFolder){
    $answer=[Windows.Forms.MessageBox]::Show($form,"The destination folder already exists:`r`n$target`r`n`r`nContinue using this folder? Existing files will not be overwritten.",'Existing game folder','YesNo','Question')
    if($answer -ne [Windows.Forms.DialogResult]::Yes){return}
    if(@(Get-ChildItem -LiteralPath $target -Force).Count -gt 0){
     [Windows.Forms.MessageBox]::Show($form,"The selected folder contains files. Choose an empty folder or enable Create suggested game folder.`r`n`r`n$target",'Folder not empty','OK','Warning')|Out-Null
     return
    }
   }
'@
$s=$s.Replace($targetAnchor,$replacement.TrimEnd())
# Text changes only in UI literal text, never broad code rewriting.
$s=$s.Replace("'BUILD + INSTALL'","'INSTALL GAME'")
$s=$s.Replace('"BUILD + INSTALL"','"INSTALL GAME"')
$s=$s.Replace('Verify your ROM, compile the corresponding Windows build, and install your game.','Verify your ROM and install your game using the included Windows runtime.')
# Update preview after a successful ROM selection, anchored to the selection's existing Set-Destination call.
$pickStart=$s.IndexOf('$pick.Add_Click({')
$installStart=$s.IndexOf($installAnchor)
if($pickStart -lt 0 -or $pickStart -gt $installStart){throw 'ROM picker handler not recognized. No changes made.'}
$pickSection=$s.Substring($pickStart,$installStart-$pickStart)
if(([regex]::Matches($pickSection,'(?m)^\s*Set-Destination\s*$')).Count -ne 1){throw 'ROM picker Set-Destination anchor not unique. No changes made.'}
$pickNew=[regex]::Replace($pickSection,'(?m)^(\s*Set-Destination\s*)$', '$1' + "`r`n  Update-HarikiriDestinationPreview",1)
$s=$s.Substring(0,$pickStart)+$pickNew+$s.Substring($installStart)
$tokens=$null;$errs=$null
[Management.Automation.Language.Parser]::ParseInput($s,[ref]$tokens,[ref]$errs)|Out-Null
if($errs.Count){throw "PowerShell parse error: $($errs[0].Message). No changes made."}
Write-Host 'Preview passed: checkbox, suggested folder, existing-folder confirmation, empty-folder protection, and text changes.' -ForegroundColor Green
Write-Host 'No files changed.'
if(-not $Apply){return}
New-Item -ItemType Directory -Force -Path $backups|Out-Null
$backup=Join-Path $backups ('Install-HarikiriSaisei.pre-destinationUX-'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'.ps1')
Copy-Item -LiteralPath $file -Destination $backup
try{[IO.File]::WriteAllText($file,$s,[Text.UTF8Encoding]::new($true))}
catch{Copy-Item -LiteralPath $backup -Destination $file -Force;throw}
Write-Host "Patched installer. Backup: $backup" -ForegroundColor Green
Write-Host 'Test checkbox on/off, existing empty/nonempty folder, repeated selection, and Install Another before committing.'
