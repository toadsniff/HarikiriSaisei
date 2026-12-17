# Harikiri Saisei installer UI/shortcuts upgrade. Run from project root.
# Preview by default; -Apply backs up and updates installer source only.
param([switch]$Apply)
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei root.'}
$path=Join-Path $root 'Installer\Install-HarikiriSaisei.ps1'
if(-not(Test-Path -LiteralPath $path)){throw "Installer not found: $path"}
$src=Get-Content -LiteralPath $path -Raw
if($src.Contains('HARIKIRI_COVER_V13')){throw 'This installer has already been patched.'}
$required=@('function Invoke-CMake','Start-Harikiri.exe','Build-PortableLauncher.ps1')
foreach($r in $required){if(-not $src.Contains($r)){throw "Expected installer marker not found: $r. No changes made."}}
$images=Join-Path $root 'images'
$names=@{
 stadium='kyuukyoku harikiri stadium.ico'
 stadium88='kyuukyoku harikiri stadium 88.ico'
 heisei='kyuukyoku harikiri stadium heisei gannen ban.ico'
 stadium3='kyuukyoku harikiri stadium III.ico'
 koushien='kyuukyoku harikiri koshien.ico'
}
$missing=@($names.Values | Where-Object {-not(Test-Path -LiteralPath (Join-Path $images $_))})
if($missing.Count){throw "Missing images: $($missing -join ', '). Files not changed."}
$ui=@'
# HARIKIRI_COVER_V13 - ROM-matched cover art and optional Windows shortcuts.
$script:HarikiriCovers=@{
 stadium='kyuukyoku harikiri stadium.ico'
 stadium88='kyuukyoku harikiri stadium 88.ico'
 heisei='kyuukyoku harikiri stadium heisei gannen ban.ico'
 stadium3='kyuukyoku harikiri stadium III.ico'
 koushien='kyuukyoku harikiri koshien.ico'
}
$script:HarikiriCover=[Windows.Forms.PictureBox]::new()
$script:HarikiriCover.SetBounds(505,162,172,164)
$script:HarikiriCover.SizeMode=[Windows.Forms.PictureBoxSizeMode]::Zoom
$script:HarikiriCover.BackColor=[Drawing.ColorTranslator]::FromHtml('#16263A')
$script:HarikiriCover.BorderStyle=[Windows.Forms.BorderStyle]::FixedSingle
$script:HarikiriCover.Visible=$false
$form.Controls.Add($script:HarikiriCover)
$script:HarikiriDesktop=[Windows.Forms.CheckBox]::new()
$script:HarikiriDesktop.Text='Desktop shortcut'
$script:HarikiriDesktop.SetBounds(28,449,175,24)
$script:HarikiriDesktop.ForeColor=[Drawing.ColorTranslator]::FromHtml('#F4F1EA')
$script:HarikiriDesktop.BackColor=[Drawing.Color]::Transparent
$form.Controls.Add($script:HarikiriDesktop)
$script:HarikiriStartMenu=[Windows.Forms.CheckBox]::new()
$script:HarikiriStartMenu.Text='Start menu shortcut'
$script:HarikiriStartMenu.SetBounds(212,449,185,24)
$script:HarikiriStartMenu.ForeColor=[Drawing.ColorTranslator]::FromHtml('#F4F1EA')
$script:HarikiriStartMenu.BackColor=[Drawing.Color]::Transparent
$form.Controls.Add($script:HarikiriStartMenu)
function Show-HarikiriCover([string]$gameId){
 if($null -ne $script:HarikiriCover.Image){$old=$script:HarikiriCover.Image;$script:HarikiriCover.Image=$null;$old.Dispose()}
 $script:HarikiriCover.Visible=$false
 if(-not $script:HarikiriCovers.ContainsKey($gameId)){return}
 $file=Join-Path (Join-Path $script:root 'images') $script:HarikiriCovers[$gameId]
 if(-not(Test-Path -LiteralPath $file)){return}
 $icon=[Drawing.Icon]::new($file)
 try{$script:HarikiriCover.Image=$icon.ToBitmap()}finally{$icon.Dispose()}
 $script:HarikiriCover.Visible=$true
 $script:HarikiriCover.BringToFront()
}
function Add-HarikiriShortcuts([string]$gameName,[string]$installFolder){
 $launch=Join-Path $installFolder 'Harikiri Settings.exe'
 if(-not(Test-Path -LiteralPath $launch)){throw "Settings application missing: $launch"}
 $shell=New-Object -ComObject WScript.Shell
 $targets=@()
 if($script:HarikiriDesktop.Checked){$targets+=Join-Path ([Environment]::GetFolderPath('Desktop')) ($gameName+'.lnk')}
 if($script:HarikiriStartMenu.Checked){
  $menu=Join-Path ([Environment]::GetFolderPath('Programs')) 'Harikiri Saisei'
  New-Item -ItemType Directory -Path $menu -Force|Out-Null
  $targets+=Join-Path $menu ($gameName+'.lnk')
 }
 foreach($link in $targets){
  if(Test-Path -LiteralPath $link){throw "Shortcut already exists: $link"}
  $shortcut=$shell.CreateShortcut($link)
  $shortcut.TargetPath=$launch
  $shortcut.WorkingDirectory=$installFolder
  $shortcut.Description='Configure and start '+$gameName
  $icon=Join-Path $installFolder 'game.ico'
  if(Test-Path -LiteralPath $icon){$shortcut.IconLocation=$icon}
  $shortcut.Save()
 }
}
'@
$src=$src.Replace('function Invoke-CMake', $ui+"`r`nfunction Invoke-CMake")
$matchMarker='$script:selected=$match[0];$script:verified=$true'
if(-not $src.Contains($matchMarker)){throw 'ROM selection marker missing. No changes made.'}
$src=$src.Replace($matchMarker, '$script:selected=$match[0];$script:verified=$true;Show-HarikiriCover ([string]$script:selected.id)')
# Start game should open the separate settings app, not the native game or ROM-containing launcher.
if(-not $src.Contains('Start-Process -FilePath $script:lastInstalledExe -WorkingDirectory $script:lastInstalledFolder')){throw 'Start-game handler marker missing. No changes made.'}
$src=$src.Replace('Start-Process -FilePath $script:lastInstalledExe -WorkingDirectory $script:lastInstalledFolder', 'Start-Process -FilePath (Join-Path $script:lastInstalledFolder ''Harikiri Settings.exe'') -WorkingDirectory $script:lastInstalledFolder')
# Ensure installation copies selected icon into installed folder and shortcuts point to settings app.
$anchor='$script:lastInstalledFolder=$target'
if(-not $src.Contains($anchor)){throw 'Installer completion marker missing. No changes made.'}
$extra=@'
  $coverSource=Join-Path (Join-Path $script:root 'images') $script:HarikiriCovers[[string]$script:selected.id]
  if(Test-Path -LiteralPath $coverSource){Copy-Item -LiteralPath $coverSource -Destination (Join-Path $target 'game.ico')}
  Add-HarikiriShortcuts ([string]$script:selected.title) $target
'@
$src=$src.Replace($anchor,$anchor+"`r`n"+$extra)
# Fix the settings app generated by the v1.2 launcher builder: after choosing a mode, start the ROM-containing launcher.
$builder=Join-Path $root 'Installer\Build-PortableLauncher.ps1'
if(-not(Test-Path -LiteralPath $builder)){throw 'Portable launcher builder missing.'}
$builderText=Get-Content -LiteralPath $builder -Raw
$settingsMarker='if(!Setup())return 0;'
if(-not $builderText.Contains($settingsMarker)){throw 'Expected v1.2 Settings app startup marker not found. No files changed.'}
$settingsReplacement='if(!Setup())return 0;'+"`n"+'   Process.Start(new ProcessStartInfo(Path.Combine(Home,"Start-Harikiri.exe")){WorkingDirectory=Home,UseShellExecute=true});'
$builderText=$builderText.Replace($settingsMarker,$settingsReplacement)
$builderTokens=$null;$builderErrors=$null
[Management.Automation.Language.Parser]::ParseInput($builderText,[ref]$builderTokens,[ref]$builderErrors)|Out-Null
if($builderErrors.Count){throw "Builder patch syntax error: $($builderErrors[0].Message). No files changed."}
$tokens=$null;$parseErrors=$null
[Management.Automation.Language.Parser]::ParseInput($src,[ref]$tokens,[ref]$parseErrors)|Out-Null
if($parseErrors.Count){throw "Patched installer syntax error: $($parseErrors[0].Message). No files changed."}
if(-not $Apply){Write-Host 'Preview passed. No files changed. ICO assets, installer and Settings builder source checked.';return}
$stamp=Get-Date -Format 'yyyyMMdd-HHmmss'
$backup="$path.$stamp.bak";$builderBackup="$builder.$stamp.bak"
Copy-Item -LiteralPath $path -Destination $backup
Copy-Item -LiteralPath $builder -Destination $builderBackup
try {
 [IO.File]::WriteAllText($path,$src,[Text.UTF8Encoding]::new($true))
 [IO.File]::WriteAllText($builder,$builderText,[Text.UTF8Encoding]::new($true))
} catch {
 Copy-Item -LiteralPath $backup -Destination $path -Force
 Copy-Item -LiteralPath $builderBackup -Destination $builder -Force
 throw
}
Write-Host "Installer and Settings launcher builder updated. Backups: $backup ; $builderBackup"
Write-Host 'New installations only. Existing installed Settings.exe remains unchanged.'
