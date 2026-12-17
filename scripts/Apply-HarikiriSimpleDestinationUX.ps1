# Harikiri Saisei: simple suggested-folder UX. Windows PowerShell 5.1.
# Preview by default. -Apply writes a backup and updates ONLY destination UI logic.
param([switch]$Apply)
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei project root.'}
$file=Join-Path $root 'Installer\Install-HarikiriSaisei.ps1'
if(-not(Test-Path -LiteralPath $file -PathType Leaf)){throw "Missing: $file"}
$s=Get-Content -LiteralPath $file -Raw
if($s.Contains('HARIKIRI_SIMPLE_DESTINATION_V3')){Write-Host 'Already updated.';return}
foreach($marker in @('HARIKIRI_DESTINATION_UX_V1','Invoke-CMake','Build-PortableLauncher.ps1','$install.Add_Click({')){
 if(-not $s.Contains($marker)){throw "Missing expected source marker: $marker. No changes."}
}
if($s.Contains('Install-HarikiriGenericRuntime -RomPath')){throw 'Generic interpreter backend active. Refusing patch.'}
# Guarded source region: old destination UI helper and event wiring only.
$begin='# HARIKIRI_DESTINATION_UX_V1 - suggested folder, confirmation and safe install path.'
$end='$install.Add_Click({'
$a=$s.IndexOf($begin,[StringComparison]::Ordinal)
$b=$s.IndexOf($end,$a,[StringComparison]::Ordinal)
if($a -lt 0 -or $b -le $a -or $b-$a -gt 7500){throw 'Unexpected destination UI section. No changes.'}
$old=$s.Substring($a,$b-$a)
foreach($token in @('$script:destinationCheckbox','Update-HarikiriDestinationPreview','Get-HarikiriSuggestedPath')){
 if(-not $old.Contains($token)){throw "Old destination UI section missing: $token"}
}
# Preserve checkbox geometry from current source, including visibility fix.
$geometry=[regex]::Match($old,'\$script:destinationCheckbox\.SetBounds\((\d+),(\d+),(\d+),(\d+)\)')
if(-not $geometry.Success){throw 'Checkbox layout not recognized. No changes.'}
$bounds=$geometry.Value
$new=@'
# HARIKIRI_SIMPLE_DESTINATION_V3 - checkbox means auto-name; typing means manual.
$script:destinationUpdating=$false
$script:lastSuggestedName=''
$script:destinationCheckbox=[Windows.Forms.CheckBox]::new()
$script:destinationCheckbox.Text='Create suggested game folder'
$script:destinationCheckbox.Checked=$true
$script:destinationCheckbox.AutoSize=$true
$script:destinationCheckbox.ForeColor=[Drawing.ColorTranslator]::FromHtml('#D8DEE9')
$script:destinationCheckbox.BackColor=$form.BackColor
__BOUNDS__
$form.Controls.Add($script:destinationCheckbox)
$script:destinationCheckbox.BringToFront()
$form.Add_Shown({$script:destinationCheckbox.BringToFront()})
function Get-HarikiriGameFolderName {
 if(-not $script:selected){return ''}
 return (([string]$script:selected.title -replace '[\\/:*?"<>|]','_').Trim().TrimEnd('.'))
}
function Get-HarikiriParent([string]$inputPath){
 $path=[IO.Path]::GetFullPath($inputPath.Trim())
 $driveRoot=[IO.Path]::GetPathRoot($path)
 if($path.Length -gt $driveRoot.Length){$path=$path.TrimEnd('\')}
 $name=Get-HarikiriGameFolderName
 # Strip the selected game's suffix and the previous game's suffix, once each.
 for($n=0;$n -lt 3;$n++){
  $leaf=[IO.Path]::GetFileName($path)
  if(($name -and $leaf.Equals($name,[StringComparison]::OrdinalIgnoreCase)) -or
     ($script:lastSuggestedName -and $leaf.Equals($script:lastSuggestedName,[StringComparison]::OrdinalIgnoreCase))){
   $path=[IO.Path]::GetDirectoryName($path)
  }else{break}
 }
 return $path
}
function Update-HarikiriDestinationPreview([string]$selectedParent=''){
 if($script:destinationUpdating -or -not $script:destinationCheckbox.Checked){return}
 $name=Get-HarikiriGameFolderName
 if(-not $name){return}
 $inputPath=if($selectedParent){$selectedParent}else{$dest.Text}
 if([string]::IsNullOrWhiteSpace($inputPath)){return}
 $parent=Get-HarikiriParent $inputPath
 $script:destinationUpdating=$true
 try{
  $dest.Text=Join-Path $parent $name
  $script:lastSuggestedName=$name
 }finally{$script:destinationUpdating=$false}
}
# TextBox.Focused identifies a user typing, not a CHOOSE... button update.
$dest.Add_TextChanged({
 if($script:destinationUpdating){return}
 if($dest.Focused -and $script:destinationCheckbox.Checked){
  $script:destinationUpdating=$true
  try{$script:destinationCheckbox.Checked=$false}
  finally{$script:destinationUpdating=$false}
 }elseif($script:destinationCheckbox.Checked){
  Update-HarikiriDestinationPreview
 }
})
$script:destinationCheckbox.Add_CheckedChanged({
 if($script:destinationUpdating){return}
 if($script:destinationCheckbox.Checked){Update-HarikiriDestinationPreview}
})
# CHOOSE... updates the textbox while focus is on the browse button.
# It is therefore auto-suffixed if checked; manual typing leaves the path alone.
Update-HarikiriDestinationPreview
'@
$new=$new.Replace('__BOUNDS__',$bounds)
$s=$s.Substring(0,$a)+$new+"`r`n"+$s.Substring($b)
# Replace only old install-time parent/suggestion computation; keep existing folder confirmation.
$start='# HARIKIRI_DESTINATION_UX_V1 - resolve parent/game name at install time.'
$finish='$existingFolder=Test-Path -LiteralPath $target -PathType Container'
$c=$s.IndexOf($start,[StringComparison]::Ordinal)
$d=$s.IndexOf($finish,$c,[StringComparison]::Ordinal)
if($c -lt 0 -or $d -le $c -or $d-$c -gt 1800){throw 'Install destination calculation not recognized. No changes.'}
$install=@'
# HARIKIRI_SIMPLE_DESTINATION_V3 - displayed textbox is the final destination.
   if($script:destinationCheckbox.Checked){Update-HarikiriDestinationPreview}
   if([string]::IsNullOrWhiteSpace($dest.Text)){throw 'Choose an installation destination.'}
   $target=[IO.Path]::GetFullPath($dest.Text.Trim())
   # Never append the game name a second time during installation.
   
'@
$s=$s.Substring(0,$c)+$install+$s.Substring($d)
$tokens=$null;$errors=$null
[Management.Automation.Language.Parser]::ParseInput($s,[ref]$tokens,[ref]$errors)|Out-Null
if($errors.Count){throw "PowerShell parse error: $($errors[0].Message). No changes."}
Write-Host 'Preview passed: native build preserved; checkbox, browse, typing, and final-path logic updated.' -ForegroundColor Green
if(-not $Apply){Write-Host 'No files changed.';return}
$backupDir=Join-Path $root '_local_builds\patch_backups'
New-Item -ItemType Directory -Force -Path $backupDir|Out-Null
$backup=Join-Path $backupDir ('Install-HarikiriSaisei.before-simple-destination-'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'.ps1')
Copy-Item -LiteralPath $file -Destination $backup
try{[IO.File]::WriteAllText($file,$s,[Text.UTF8Encoding]::new($true))}
catch{Copy-Item -LiteralPath $backup -Destination $file -Force;throw}
Write-Host "Patched installer. Rollback copy: $backup" -ForegroundColor Green
Write-Host 'No Git staging/commit/push. Test GUI without installing before native build.'
