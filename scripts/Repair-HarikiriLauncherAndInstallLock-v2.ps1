# Harikiri Saisei: repair shared launcher C# name and lock destination controls while building.
# Windows PowerShell 5.1; run from HarikiriSaisei project root. Preview default.
param([switch]$Apply)
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei root.'}
$installer=Join-Path $root 'Installer\Install-HarikiriSaisei.ps1'
$builder=Join-Path $root 'Installer\Build-PortableLauncher.ps1'
foreach($f in @($installer,$builder)){if(-not(Test-Path -LiteralPath $f -PathType Leaf)){throw "Missing $f"}}
$i=Get-Content -LiteralPath $installer -Raw
$b=Get-Content -LiteralPath $builder -Raw
if($i.Contains('HARIKIRI_INSTALL_CONTROLS_LOCK_V2') -or $b.Contains('HARIKIRI_LAUNCHERNAME_REPAIR_V2')){throw 'Already patched or partially patched; inspect before proceeding.'}
function Replace-Unique([string]$text,[string]$old,[string]$new,[string]$label){
 $n=([regex]::Matches($text,[regex]::Escape($old))).Count
 if($n -ne 1){throw "${label}: expected one anchor, found $n. No changes."}
 return $text.Replace($old,$new)
}
# The shared launcher beta introduced LauncherName into C# but did not declare it.
# Define it next to NativeName, populated from the already verified output filename.
$native='const string NativeName="__NATIVE__";'
$launcher='const string LauncherName="__LAUNCHER__";'
if($b.Contains($launcher)){
 if(-not $b.Contains(".Replace('__LAUNCHER__'")){throw 'LauncherName declared but replacement missing. No changes.'}
 Write-Host 'LauncherName declaration already present; leaving it unchanged.'
}else{
 if(-not $b.Contains(".Replace('__LAUNCHER__'")){throw 'LauncherName template replacement missing. No changes.'}
 $b=Replace-Unique $b $native ($native+"`r`n"+$launcher+' // HARIKIRI_LAUNCHERNAME_REPAIR_V2') 'C# LauncherName declaration'
}
# Disable all destination-changing controls during compilation; restore them on completion/failure.
$busy='$script:busy=$true;$install.Enabled=$false;$pick.Enabled=$false'
$lock='$script:busy=$true;$install.Enabled=$false;$pick.Enabled=$false;$choose.Enabled=$false;$dest.Enabled=$false;$script:destinationCheckbox.Enabled=$false # HARIKIRI_INSTALL_CONTROLS_LOCK_V2'
$i=Replace-Unique $i $busy $lock 'Install start lock'
# The busy flag appears both in initialization and at the end of installation.
# Only modify the reset INSIDE the install click handler, never its initial declaration.
$clickAnchor='$install.Add_Click({'
$clickPos=$i.IndexOf($clickAnchor,[StringComparison]::Ordinal)
if($clickPos -lt 0){throw 'Install click handler not found. No changes.'}
$anchor='$script:busy=$false'
$beforeClick=$i.Substring(0,$clickPos)
$insideClick=$i.Substring($clickPos)
$beforeCount=([regex]::Matches($beforeClick,[regex]::Escape($anchor))).Count
$insideCount=([regex]::Matches($insideClick,[regex]::Escape($anchor))).Count
if($insideCount -ne 1){throw "Expected one busy reset after install click handler, found $insideCount. No changes."}
$unlock='$script:busy=$false;$dest.Enabled=$true;$script:destinationCheckbox.Enabled=$true;$choose.Enabled=($script:verified -and $null -ne $script:selected)'
$insideClick=$insideClick.Replace($anchor,$unlock)
$i=$beforeClick+$insideClick
Write-Host "Preserved $beforeCount pre-install busy reset(s); modified one reset inside install handler."
foreach($pair in @(@($installer,$i),@($builder,$b))){
 $tokens=$null;$parseErrors=$null
 [Management.Automation.Language.Parser]::ParseInput($pair[1],[ref]$tokens,[ref]$parseErrors)|Out-Null
 if($parseErrors.Count){throw "PowerShell syntax error in $($pair[0]): $($parseErrors[0].Message)"}
}
Write-Host 'PREVIEW PASS: launcher name declaration and installation-control lock are prepared.' -ForegroundColor Green
Write-Host 'During build: destination, CHOOSE and suggested-folder checkbox disabled. Restored after completion or failure.'
Write-Host 'No ROM, save, runtime, or installed game changes.'
if(-not $Apply){Write-Host 'No files changed.';return}
$stamp=Get-Date -Format 'yyyyMMdd-HHmmss'
$ib=Join-Path $root "Install-HarikiriSaisei.before-lock-$stamp.ps1"
$bb=Join-Path $root "Build-PortableLauncher.before-namefix-$stamp.ps1"
Copy-Item -LiteralPath $installer -Destination $ib -ErrorAction Stop
Copy-Item -LiteralPath $builder -Destination $bb -ErrorAction Stop
try{
 [IO.File]::WriteAllText($installer,$i,[Text.UTF8Encoding]::new($true))
 [IO.File]::WriteAllText($builder,$b,[Text.UTF8Encoding]::new($true))
}catch{
 Copy-Item -LiteralPath $ib -Destination $installer -Force
 Copy-Item -LiteralPath $bb -Destination $builder -Force
 throw
}
Write-Host 'PATCHED: both source files.' -ForegroundColor Green
Write-Host "BACKUPS: $ib ; $bb"
