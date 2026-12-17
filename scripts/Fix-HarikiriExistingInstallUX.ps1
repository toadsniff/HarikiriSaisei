# Run from HarikiriSaisei project root. Preview default, -Apply to patch installer.
# Does not overwrite or delete existing game files, saves, settings, or shortcuts.
param([switch]$Apply)
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei root.'}
$file=Join-Path $root 'Installer\Install-HarikiriSaisei.ps1'
if(-not(Test-Path -LiteralPath $file)){throw "Installer not found: $file"}
$s=Get-Content -LiteralPath $file -Raw
if($s.Contains('HARIKIRI_EXISTING_INSTALL_V1')){Write-Host 'Already patched.';return}
$guard='if(Test-Path -LiteralPath $exe){throw "Existing executable detected. Nothing overwritten: $exe"}'
if([regex]::Matches($s,[regex]::Escape($guard)).Count -ne 1){throw 'Expected exactly one existing-executable guard. No changes made.'}
# Guard runs before build toolchain work. Existing install can be opened or a new destination chosen.
$replacement=@'
# HARIKIRI_EXISTING_INSTALL_V1 - handle existing installs before recompiling.
  if(Test-Path -LiteralPath $exe){
   $choice=[Windows.Forms.MessageBox]::Show(
    $form,
    "This game is already installed here:`r`n$target`r`n`r`nYes: Open the existing game folder`r`nNo: Choose a different installation folder`r`nCancel: Return to installer`r`n`r`nNo files will be overwritten.",
    'Game already installed',
    [Windows.Forms.MessageBoxButtons]::YesNoCancel,
    [Windows.Forms.MessageBoxIcon]::Information)
   if($choice -eq [Windows.Forms.DialogResult]::Yes){
    Start-Process -FilePath 'explorer.exe' -ArgumentList ('"'+$target+'"')
   } elseif($choice -eq [Windows.Forms.DialogResult]::No){
    $picker=[Windows.Forms.FolderBrowserDialog]::new()
    $picker.Description='Choose a different, empty installation folder'
    if($picker.ShowDialog($form) -eq [Windows.Forms.DialogResult]::OK){$dest.Text=$picker.SelectedPath}
   }
   return
  }
  # Also protect partial installations and saved data before starting a build.
  if(Test-Path -LiteralPath $target){
   $contents=@(Get-ChildItem -LiteralPath $target -Force -ErrorAction Stop)
   if($contents.Count -gt 0){
    [Windows.Forms.MessageBox]::Show($form,"The selected folder already contains files:`r`n$target`r`n`r`nChoose a new empty folder to preserve existing data.",'Folder not empty','OK','Information')|Out-Null
    return
   }
  }
'@
$s=$s.Replace($guard,$replacement.TrimEnd())
$tokens=$null;$errors=$null
[Management.Automation.Language.Parser]::ParseInput($s,[ref]$tokens,[ref]$errors)|Out-Null
if($errors.Count){throw "PowerShell syntax error: $($errors[0].Message). No changes made."}
Write-Host 'Preview OK: existing installs detected before compilation; open folder or choose another destination.'
Write-Host 'Existing games, saves, settings and shortcuts remain protected.'
if(-not $Apply){Write-Host 'No files changed.';return}
$dir=Join-Path $root '_local_builds\patch_backups'
New-Item -ItemType Directory -Force -Path $dir|Out-Null
$backup=Join-Path $dir ('Install-HarikiriSaisei.pre-existing-install-'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'.ps1')
Copy-Item -LiteralPath $file -Destination $backup
try{[IO.File]::WriteAllText($file,$s,[Text.UTF8Encoding]::new($true))}
catch{Copy-Item -LiteralPath $backup -Destination $file -Force;throw}
Write-Host "Updated installer. Backup: $backup" -ForegroundColor Green
