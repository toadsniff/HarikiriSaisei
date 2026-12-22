# One-shot safe project update. Run from HarikiriSaisei root.
param([switch]$Preview)
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei root.'}
$packageRoot=Split-Path -Parent $PSScriptRoot
$replacement=Join-Path $packageRoot 'Installer\Build-PortableLauncher.ps1'
$builder=Join-Path $root 'Installer\Build-PortableLauncher.ps1'
$installer=Join-Path $root 'Installer\Install-HarikiriSaisei.ps1'
foreach($f in @($replacement,$builder,$installer)){if(-not(Test-Path -LiteralPath $f)){throw "Missing: $f"}}
$source=Get-Content -LiteralPath $installer -Raw
$tokens=$null;$errs=$null
[Management.Automation.Language.Parser]::ParseFile($replacement,[ref]$tokens,[ref]$errs)|Out-Null
if($errs.Count){throw "Replacement builder parse error: $($errs[0].Message)"}
if($source -notmatch 'Build-PortableLauncher.ps1'){throw 'Existing installer does not invoke the expected portable launcher builder.'}
if($source -notmatch 'function Invoke-CMake'){throw 'Existing installer does not contain the expected CMake function.'}
# Add a compact activity bar without pretending compilation progress is measurable.
if($source -notmatch 'HarikiriActivityBar'){
$ui=@'
$script:HarikiriActivityBar=New-Object Windows.Forms.ProgressBar
$script:HarikiriActivityBar.Name='HarikiriActivityBar'
$script:HarikiriActivityBar.Style=[Windows.Forms.ProgressBarStyle]::Marquee
$script:HarikiriActivityBar.MarqueeAnimationSpeed=25
$script:HarikiriActivityBar.SetBounds(27,531,660,14)
$script:HarikiriActivityBar.Visible=$false
$form.Controls.Add($script:HarikiriActivityBar)
function Set-HarikiriActivity([bool]$active,[string]$message){
 $script:HarikiriActivityBar.Visible=$active
 if($active){$script:HarikiriActivityBar.BringToFront()}
 Set-Status $message
 [Windows.Forms.Application]::DoEvents()
}
'@
 $source=$source.Replace('function Invoke-CMake',$ui+"`r`nfunction Invoke-CMake")
 $source=$source.Replace("Set-Status 'Configuring recompilation...'", "Set-HarikiriActivity `$true 'Configuring recompilation...'")
 $source=$source.Replace("Set-Status 'Compiling native executable...'", "Set-HarikiriActivity `$true 'Compiling native executable...'")
 $source=$source.Replace("Set-Status 'Installation complete.'", "Set-HarikiriActivity `$false 'Installation complete.'")
}
$tokens=$null;$errs=$null
[Management.Automation.Language.Parser]::ParseInput($source,[ref]$tokens,[ref]$errs)|Out-Null
if($errs.Count){throw "Installer patch parse error: $($errs[0].Message). Nothing changed."}
if($Preview){Write-Host 'Preview OK: builder can be replaced; installer activity bar can be added. No files changed.';return}
$stamp=Get-Date -Format 'yyyyMMdd-HHmmss'
$backupBuilder="$builder.$stamp.bak";$backupInstaller="$installer.$stamp.bak"
Copy-Item -LiteralPath $builder -Destination $backupBuilder
Copy-Item -LiteralPath $installer -Destination $backupInstaller
try{
 Copy-Item -LiteralPath $replacement -Destination $builder -Force
 [IO.File]::WriteAllText($installer,$source,[Text.UTF8Encoding]::new($true))
}catch{
 Copy-Item -LiteralPath $backupBuilder -Destination $builder -Force
 Copy-Item -LiteralPath $backupInstaller -Destination $installer -Force
 throw
}
Write-Host 'Updated installer builder and activity bar. Existing game installations unchanged.' -ForegroundColor Green
Write-Host "Backups: $backupBuilder ; $backupInstaller"
Write-Host 'Test by installing Stadium to a NEW directory; do not overwrite the working copy.'
