# Harikiri Saisei v0.2 - ROM-verified developer installer; Windows PowerShell 5.1
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
[System.Windows.Forms.Application]::EnableVisualStyles()
$script:base=Split-Path -Parent $MyInvocation.MyCommand.Path
$script:root=Split-Path -Parent $script:base
$parsedCatalog=Get-Content -LiteralPath (Join-Path $script:base 'games.json') -Raw | ConvertFrom-Json
$script:games=@($parsedCatalog | ForEach-Object { $_ })
if($script:games.Count -ne 5){throw 'Expected exactly five game records in games.json.'}
$script:selected=$null; $script:rom='';$script:busy=$false
# Compact ROM-first installer. No title selection and no custom Paint events.
$night=[Drawing.ColorTranslator]::FromHtml('#0D1B2A')
$panel=[Drawing.ColorTranslator]::FromHtml('#16263A')
$cream=[Drawing.ColorTranslator]::FromHtml('#F4F1EA')
$muted=[Drawing.ColorTranslator]::FromHtml('#7C8DA6')
$green=[Drawing.ColorTranslator]::FromHtml('#2D6A4F')
$clay=[Drawing.ColorTranslator]::FromHtml('#C84B31')
$script:rows=@{}
$script:verified=$false
$form=New-Object System.Windows.Forms.Form
$form.Text='Harikiri Saisei | ROM-to-PC Installer'
$form.ClientSize=[Drawing.Size]::new(720,555)
$form.MinimumSize=[Drawing.Size]::new(720,555)
$form.FormBorderStyle='FixedSingle';$form.MaximizeBox=$false
$form.StartPosition='CenterScreen';$form.BackColor=$night;$form.ForeColor=$cream
function Add-Label([string]$text,[int]$x,[int]$y,[int]$w,[int]$h,[int]$size=10,[bool]$bold=$false){
 $l=[Windows.Forms.Label]::new();$l.Text=[string]$text;$l.SetBounds($x,$y,$w,$h)
 $style=if($bold){[Drawing.FontStyle]::Bold}else{[Drawing.FontStyle]::Regular}
 $l.Font=[Drawing.Font]::new('Segoe UI',$size,$style)
 $l.ForeColor=$cream;$l.BackColor=[Drawing.Color]::Transparent
 $form.Controls.Add($l)
 return $l
}
function Add-Button([string]$text,[int]$x,[int]$y,[int]$w,[int]$h){
 $b=[Windows.Forms.Button]::new();$b.Text=$text;$b.SetBounds($x,$y,$w,$h)
 $b.FlatStyle='Flat';$b.FlatAppearance.BorderColor=[Drawing.ColorTranslator]::FromHtml('#253652')
 $b.BackColor=$panel;$b.ForeColor=$cream
 $b.Font=[Drawing.Font]::new('Segoe UI',10,[Drawing.FontStyle]::Bold)
 $form.Controls.Add($b)
 return $b
}
function Add-Input([int]$x,[int]$y,[int]$w,[int]$h,[bool]$readOnly){
 $t=[Windows.Forms.TextBox]::new();$t.SetBounds($x,$y,$w,$h)
 $t.BorderStyle='FixedSingle';$t.BackColor=[Drawing.ColorTranslator]::FromHtml('#0D1624')
 $t.ForeColor=$cream;$t.Font=[Drawing.Font]::new('Segoe UI',10)
 $t.ReadOnly=$readOnly;$form.Controls.Add($t)
 return $t
}
$heading=Add-Label 'HARIKIRI SAISEI  /  BASEBALL REVIVAL' 25 18 670 43 19 $true
$heading.ForeColor=$cream
$line=[Windows.Forms.Panel]::new();$line.SetBounds(25,68,668,2);$line.BackColor=$clay;$form.Controls.Add($line)
$hint=Add-Label 'Select your ROM. The matching game will illuminate automatically.' 25 81 660 27 10
$hint.ForeColor=[Drawing.ColorTranslator]::FromHtml('#D8DEE9')
$rosterTitle=Add-Label 'Install your game' 27 119 645 32 14 $true
$rosterTitle.ForeColor=$cream
$rosterRule=[Windows.Forms.Panel]::new()
$rosterRule.SetBounds(28,151,660,1)
$rosterRule.BackColor=[Drawing.ColorTranslator]::FromHtml('#2D6A4F')
$form.Controls.Add($rosterRule)
for($i=0;$i -lt $script:games.Count;$i++){
 $game=$script:games[$i]
 [string]$name=[string]$game.title
 $row=Add-Button ('  -  '+$name) 37 (159+$i*34) 435 30
 $row.TextAlign='MiddleLeft'
 $row.FlatAppearance.BorderSize=1
 $row.FlatAppearance.BorderColor=[Drawing.ColorTranslator]::FromHtml('#22314A')
 $row.BackColor=[Drawing.ColorTranslator]::FromHtml('#102236')
 $row.ForeColor=$muted
 $row.Font=[Drawing.Font]::new('Segoe UI',10)
 $row.Enabled=$true
 $row.Tag=$game
 $script:rows[[string]$game.id]=$row
}
$pick=Add-Button 'SELECT YOUR ROM' 27 341 174 37
$romBox=Add-Input 211 345 481 30 $true
$destLabel=Add-Label 'INSTALL DESTINATION' 27 391 320 24 10 $true
$dest=Add-Input 27 419 540 30 $false
$choose=Add-Button 'CHOOSE...' 578 416 114 36
$install=Add-Button 'BUILD + INSTALL' 27 470 206 43
$install.BackColor=$cream;$install.ForeColor=$night;$install.Enabled=$false
$status=Add-Label 'Ready. Select a ROM to begin.' 250 473 442 53 10
$status.ForeColor=[Drawing.ColorTranslator]::FromHtml('#D8DEE9')
function Set-Status([string]$text){$status.Text=[string]$text;$status.Refresh()}
function Show-Error([string]$text){Set-Status 'Operation stopped safely.';[void][Windows.Forms.MessageBox]::Show($form,$text,'Harikiri Saisei','OK','Error')}
function Set-Destination {
 if($null -eq $script:selected){return}
 [string]$drive=if($env:SystemDrive){$env:SystemDrive}else{[IO.Path]::GetPathRoot($env:WINDIR).TrimEnd('\')}
 [string]$fullName=[string]$script:selected.title
 [string]$safeName=($fullName -replace '[<>:"/\\|?*]','').Trim().TrimEnd('.')
 if([string]::IsNullOrWhiteSpace($safeName)){throw 'Invalid game folder name.'}
 $dest.Text=Join-Path (Join-Path $drive 'Games') $safeName
}
function Highlight-Match {
 foreach($row in $script:rows.Values){
  $row.ForeColor=$muted
  $row.Text='  -  '+[string]$row.Tag.title
  $row.BackColor=[Drawing.ColorTranslator]::FromHtml('#102236')
  $row.FlatAppearance.BorderColor=[Drawing.ColorTranslator]::FromHtml('#22314A')
  $row.Font=[Drawing.Font]::new('Segoe UI',10)
 }
 if($script:verified -and $null -ne $script:selected){
  $row=$script:rows[[string]$script:selected.id]
  if($null -ne $row){
   $row.ForeColor=$cream
   $row.BackColor=$green
   $row.FlatAppearance.BorderColor=[Drawing.ColorTranslator]::FromHtml('#52D697')
   $row.Font=[Drawing.Font]::new('Segoe UI',10,[Drawing.FontStyle]::Bold)
   $row.Text='  *  '+[string]$script:selected.title
  }
 }
}
# High-resolution game cover panel
$script:HarikiriCover = New-Object System.Windows.Forms.PictureBox
$script:HarikiriCover.SetBounds(480,150,205,185)
$script:HarikiriCover.SizeMode = [System.Windows.Forms.PictureBoxSizeMode]::Zoom
$script:HarikiriCover.BorderStyle = [System.Windows.Forms.BorderStyle]::FixedSingle
$script:HarikiriCover.BackColor = [System.Drawing.Color]::FromArgb(22,38,58)
$script:HarikiriCover.Visible = $false
$form.Controls.Add($script:HarikiriCover)
$pick.Add_Click({
 $dlg=[Windows.Forms.OpenFileDialog]::new();$dlg.Filter='NES ROM (*.nes)|*.nes';$dlg.Title='Select your legally obtained Harikiri ROM'
 if($dlg.ShowDialog($form) -ne [Windows.Forms.DialogResult]::OK){return}
 $hash=(Get-FileHash -LiteralPath $dlg.FileName -Algorithm SHA256).Hash.ToLowerInvariant()
 $match=@($script:games|Where-Object{([string]$_.sha256).ToLowerInvariant() -eq $hash})
 if($match.Count -ne 1){$script:selected=$null;$script:verified=$false;$script:rom='';$romBox.Clear();$install.Enabled=$false;Highlight-Match;Show-Error "Unknown ROM revision. SHA-256: $hash";return}
 $script:selected=$match[0];$script:verified=$true;Show-HarikiriCover ([string]$script:selected.id);$script:rom=$dlg.FileName
 $romBox.Text=$script:rom
 Set-Destination
 Highlight-Match
 $install.Enabled=(-not [string]::IsNullOrWhiteSpace($dest.Text))
 Set-Status ('ROM VERIFIED: '+[string]$script:selected.title)
})
$choose.Add_Click({
 $dlg=[Windows.Forms.FolderBrowserDialog]::new();$dlg.Description='Choose installation destination'
 if($dlg.ShowDialog($form) -eq [Windows.Forms.DialogResult]::OK){$dest.Text=$dlg.SelectedPath}
})
$dest.Add_TextChanged({$install.Enabled=($script:verified -and -not $script:busy -and -not [string]::IsNullOrWhiteSpace($dest.Text))})
# Clean completion actions replace Yes/No/Cancel message boxes.
$donePanel=[Windows.Forms.Panel]::new()
$donePanel.SetBounds(20,332,680,196)
$donePanel.BackColor=$panel
$donePanel.Visible=$false
$form.Controls.Add($donePanel)
$doneTitle=[Windows.Forms.Label]::new()
$doneTitle.Text='Installation complete'
$doneTitle.Font=[Drawing.Font]::new('Segoe UI',17,[Drawing.FontStyle]::Bold)
$doneTitle.ForeColor=$cream
$doneTitle.SetBounds(20,17,630,40)
$donePanel.Controls.Add($doneTitle)
$doneMessage=[Windows.Forms.Label]::new()
$doneMessage.Text='Your game is ready to start.'
$doneMessage.ForeColor=$cream
$doneMessage.Font=[Drawing.Font]::new('Segoe UI',10)
$doneMessage.SetBounds(20,62,635,40)
$donePanel.Controls.Add($doneMessage)
function Add-DoneButton([string]$text,[int]$x,[int]$w){
 $b=[Windows.Forms.Button]::new()
 $b.Text=$text;$b.SetBounds($x,122,$w,42)
 $b.FlatStyle='Flat';$b.BackColor=$night;$b.ForeColor=$cream
 $b.Font=[Drawing.Font]::new('Segoe UI',10,[Drawing.FontStyle]::Bold)
 $donePanel.Controls.Add($b);return $b
}
$startGame=Add-DoneButton 'Start game' 18 197
$another=Add-DoneButton 'Install another' 236 197
$exitInstaller=Add-DoneButton 'Exit' 454 197
$script:lastInstalledExe=''
$script:lastInstalledFolder=''
$startGame.Add_Click({
 try{
  if(-not (Test-Path -LiteralPath $script:lastInstalledExe)){throw 'Installed game executable is missing.'}
  if(-not (Test-Path -LiteralPath (Join-Path $script:lastInstalledFolder 'SDL2.dll'))){throw 'SDL2.dll is missing. Cannot start this installation.'}
  Start-Process -FilePath (Join-Path $script:lastInstalledFolder 'Harikiri Settings.exe') -WorkingDirectory $script:lastInstalledFolder
 }catch{Show-Error $_.Exception.Message}
})
$another.Add_Click({
 $donePanel.Visible=$false
 $script:selected=$null;$script:verified=$false;$script:rom=''
 $romBox.Clear();$dest.Clear();$install.Enabled=$false
 Highlight-Match
 Set-Status 'Ready. Select a ROM to begin.'
})
$exitInstaller.Add_Click({$form.Close()})
$script:HarikiriActivityBar=New-Object Windows.Forms.ProgressBar
$script:HarikiriActivityBar.Name='HarikiriActivityBar'
$script:HarikiriActivityBar.Style=[Windows.Forms.ProgressBarStyle]::Marquee
$script:HarikiriActivityBar.MarqueeAnimationSpeed=25
$script:HarikiriActivityBar.SetBounds(27,531,660,14)
$script:HarikiriActivityBar.Visible=$false
$form.Controls.Add($script:HarikiriActivityBar)
# HARIKIRI_PROGRESS_100_V2: percentages represent completed workflow stages, not compiler work units.
$script:HarikiriActivityBar.Style=[Windows.Forms.ProgressBarStyle]::Continuous
$script:HarikiriActivityBar.MarqueeAnimationSpeed=0
$script:HarikiriActivityBar.Minimum=0
$script:HarikiriActivityBar.Maximum=100
$script:HarikiriActivityBar.Value=0
$script:HarikiriProgressValue=0
function Set-HarikiriProgress([int]$value,[string]$message){
 Set-HarikiriStripe ($value -gt 0 -and $value -lt 100)
 $value=[Math]::Max(0,[Math]::Min(100,$value))
 $script:HarikiriProgressValue=$value
 $script:HarikiriActivityBar.Visible=$true
 $script:HarikiriActivityBar.Value=$value
 $script:HarikiriActivityBar.BringToFront()
 Set-Status ("$message ($value% of installation stages completed)")
 [Windows.Forms.Application]::DoEvents()
}
function Set-HarikiriActivity([bool]$active,[string]$message){
 if(-not $active){
  if($message -match 'complete') {Set-HarikiriProgress 100 $message}
  else {Set-Status $message}
  return
 }
 if($message -match 'Configuring'){Set-HarikiriProgress 10 $message}
 elseif($message -match 'Compiling'){Set-HarikiriProgress 30 $message}
 else {Set-HarikiriProgress $script:HarikiriProgressValue $message}
}
# Cover callback: uses original JPEG, never an enlarged ICO thumbnail.
function Show-HarikiriCover([string]$gameId){
 if($null -eq $script:HarikiriCover){return}
 if($null -ne $script:HarikiriCover.Image){
  $previous=$script:HarikiriCover.Image
  $script:HarikiriCover.Image=$null
  $previous.Dispose()
 }
 $script:HarikiriCover.Visible=$false
 $names=@{
  stadium='kyuukyoku harikiri stadium.jpeg'
  stadium88='kyuukyoku harikiri stadium 88.jpeg'
  heisei='kyuukyoku harikiri stadium heisei gannen ban.jpeg'
  stadium3='kyuukyoku harikiri stadium III.jpeg'
  koushien='kyuukyoku harikiri koshien.jpeg'
 }
 if(-not $names.ContainsKey($gameId)){return}
 $imagePath=Join-Path (Join-Path $script:root 'images\extra') $names[$gameId]
 if(-not(Test-Path -LiteralPath $imagePath)){
  Write-Warning "Cover JPEG not found: $imagePath"
  return
 }
 $image=[System.Drawing.Image]::FromFile($imagePath)
 try{$script:HarikiriCover.Image=[System.Drawing.Bitmap]::new($image)}
 finally{$image.Dispose()}
 $script:HarikiriCover.SizeMode=[System.Windows.Forms.PictureBoxSizeMode]::Zoom
 $script:HarikiriCover.Visible=$true
 $script:HarikiriCover.BringToFront()
}
# HARIKIRI_FINALIZE_PROGRESS_V3: optional shortcuts cannot invalidate a completed game install.
function Add-HarikiriShortcuts([string]$gameName,[string]$installFolder){
 $launch=Join-Path $installFolder 'Start-Harikiri.exe'
 if(-not(Test-Path -LiteralPath $launch)){Write-Warning 'Game launcher missing; no shortcuts created.';return}
 $shell=New-Object -ComObject WScript.Shell
 $targets=@()
 if($null -ne $script:HarikiriDesktop -and $script:HarikiriDesktop.Checked){
  $targets+=Join-Path ([Environment]::GetFolderPath('Desktop')) ($gameName+'.lnk')
 }
 if($null -ne $script:HarikiriStartMenu -and $script:HarikiriStartMenu.Checked){
  $menu=Join-Path ([Environment]::GetFolderPath('Programs')) 'Harikiri Saisei'
  if(-not(Test-Path -LiteralPath $menu)){New-Item -ItemType Directory -Path $menu -Force|Out-Null}
  $targets+=Join-Path $menu ($gameName+'.lnk')
 }
 foreach($link in $targets){
  if(Test-Path -LiteralPath $link){Write-Warning "Shortcut exists; preserved: $link";continue}
  try{
   $shortcut=$shell.CreateShortcut($link)
   $shortcut.TargetPath=$launch
   $shortcut.WorkingDirectory=$installFolder
   $shortcut.Description='Start '+$gameName
   $ico=Join-Path $installFolder 'game.ico'
   if(Test-Path -LiteralPath $ico){$shortcut.IconLocation=$ico}
   $shortcut.Save()
  }catch{Write-Warning "Shortcut not created: $link ($($_.Exception.Message))"}
 }
}
# Activity stripe: motion during long compile steps; not a fake compiler percentage.
$script:HarikiriActivityStripe=New-Object Windows.Forms.ProgressBar
$script:HarikiriActivityStripe.Name='HarikiriActivityStripe'
$script:HarikiriActivityStripe.Style=[Windows.Forms.ProgressBarStyle]::Marquee
$script:HarikiriActivityStripe.MarqueeAnimationSpeed=28
$script:HarikiriActivityStripe.SetBounds(27,550,660,7)
$script:HarikiriActivityStripe.Visible=$false
$form.Controls.Add($script:HarikiriActivityStripe)
function Set-HarikiriStripe([bool]$active){
 $script:HarikiriActivityStripe.Visible=$active
 if($active){$script:HarikiriActivityStripe.BringToFront()}
 [Windows.Forms.Application]::DoEvents()
}
function Invoke-CMake([string[]]$CMakeArguments,[string]$log){
 $err="$log.stderr.txt"
 $quoted=@($CMakeArguments|ForEach-Object{'"'+($_ -replace '"','\"')+'"'})
 $p=Start-Process -FilePath 'cmake.exe' -ArgumentList $quoted -PassThru -NoNewWindow -RedirectStandardOutput $log -RedirectStandardError $err
 $deadline=[DateTime]::UtcNow.AddMinutes(45)
 while(-not $p.WaitForExit(1000)){
  [Windows.Forms.Application]::DoEvents()
  if([DateTime]::UtcNow -gt $deadline){try{$p.Kill()}catch{};throw "Build timed out; see $log"}
 }
 $p.Refresh();$exit=[int]$p.ExitCode;$p.Dispose();return $exit
}
$install.Add_Click({
 if($script:busy -or -not $script:rom -or -not $script:selected -or -not $script:verified){return}
 $script:busy=$true;$install.Enabled=$false;$pick.Enabled=$false
 Set-HarikiriProgress 0 'Starting installation...'
 try{
  $id=$script:selected.id
  if((Get-FileHash -LiteralPath $script:rom -Algorithm SHA256).Hash.ToLowerInvariant() -ne $script:selected.sha256){throw 'ROM changed after verification.'}
  $target=[IO.Path]::GetFullPath($dest.Text.Trim())
  $exe=Join-Path $target ("harikiri_$id.exe")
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
  $module=Join-Path (Split-Path $script:root -Parent) 'nesrecomp\runner\cyc\project.cmake'
  if(-not(Test-Path -LiteralPath $module)){throw 'NESRecomp developer toolchain not found beside HarikiriSaisei.'}
  if(-not(Get-Command cmake.exe -ErrorAction SilentlyContinue)){throw 'CMake not installed or not on PATH.'}
  $stage=Join-Path $script:root ('_local_builds\install-'+[guid]::NewGuid().ToString('N'))
  $src=Join-Path $stage 'source';$build=Join-Path $stage 'build'
  New-Item -ItemType Directory -Force -Path $src|Out-Null
  $cmakeText=@"
cmake_minimum_required(VERSION 3.20)
project(Harikiri_$id LANGUAGES C CXX)
include("$($module.Replace('\','/'))")
nesrecomp_add_cycle_game(harikiri_$id ROM "$($script:rom.Replace('\','/'))" GAME_ID "$id" REGION NTSC)
"@
  [IO.File]::WriteAllText((Join-Path $src 'CMakeLists.txt'),$cmakeText)
  Set-HarikiriActivity $true 'Configuring recompilation...'
  $code=Invoke-CMake @('-S',$src,'-B',$build,'-DNESRECOMP_RECOMP_UI=X:/Game Development/NES Recomp Projects/HarikiriSaisei/recomp-ui') (Join-Path $stage 'configure.log')
  if($code -ne 0){throw "Configuration failed (exit $code). See $stage\configure.log"}
  Set-HarikiriActivity $true 'Compiling native executable...'
  $code=Invoke-CMake @('--build',$build,'--config','Release','--parallel','4') (Join-Path $stage 'build.log')
  if($code -ne 0){throw "Compilation failed (exit $code). See $stage\build.log"}
  Set-HarikiriProgress 80 'Compilation complete; packaging files...'
  $built=Get-ChildItem -LiteralPath $build -Recurse -File -Filter "harikiri_$id.exe"|Select-Object -First 1
  if(-not $built){throw 'Build succeeded but no game executable was found.'}
  # Stage a complete install before touching the final destination.
  # The cycle runtime requires SDL2.dll beside the game executable.
  $exeDir=Split-Path -Parent $built.FullName
  $runtime=@(Get-ChildItem -LiteralPath $exeDir -Filter '*.dll' -File)
  if(@($runtime|Where-Object{$_.Name -ieq 'SDL2.dll'}).Count -eq 0){
   # Locate a locally built SDL2 runtime, not a random system DLL.
   $runtimeCandidate=@(Get-ChildItem -LiteralPath $build -Filter 'SDL2.dll' -File -Recurse -ErrorAction SilentlyContinue|Select-Object -First 1)
   if($runtimeCandidate.Count -eq 0){
    throw 'Build produced an executable but SDL2.dll was not found in the build outputs. Installation was not completed. Check the NESRecomp SDL2 runtime staging configuration.'
   }
   $runtime+= $runtimeCandidate[0]
  }
  $installStage=Join-Path $stage 'install-staging'
  New-Item -ItemType Directory -Path $installStage -Force|Out-Null
  $stageExe=Join-Path $installStage ("harikiri_$id.exe")
  Copy-Item -LiteralPath $built.FullName -Destination $stageExe
  foreach($dll in $runtime){Copy-Item -LiteralPath $dll.FullName -Destination (Join-Path $installStage $dll.Name) -Force}
  if(-not(Test-Path -LiteralPath (Join-Path $installStage 'SDL2.dll'))){throw 'SDL2.dll staging failed.'}
  # Embed the user's verified ROM in a private launcher, so no external ROM path is needed after install.
  $portableBuilder=Join-Path $script:base 'Build-PortableLauncher.ps1'
  $launcherStage=Join-Path $installStage 'Start-Harikiri.exe'
  & $portableBuilder -RomPath $script:rom -NativeExe $stageExe -OutputExe $launcherStage -ExpectedSHA256 ([string]$script:selected.sha256) -GameTitle ([string]$script:selected.title) | Out-Null
  if(-not(Test-Path -LiteralPath $launcherStage)){throw 'Self-contained launcher was not created. Installation stopped.'}

  $hash=(Get-FileHash -LiteralPath $stageExe -Algorithm SHA256).Hash.ToLowerInvariant()
  if($hash -ne (Get-FileHash -LiteralPath $built.FullName -Algorithm SHA256).Hash.ToLowerInvariant()){throw 'Staged executable checksum mismatch.'}
  if(Test-Path -LiteralPath $target){
   if(@(Get-ChildItem -LiteralPath $target -Force).Count -gt 0){throw "Destination already contains files. Nothing overwritten: $target"}
  }
  # Rename staging directory into place when possible; otherwise copy contents.
  New-Item -ItemType Directory -Path $target -Force|Out-Null
  foreach($file in @(Get-ChildItem -LiteralPath $installStage -File)){
   Copy-Item -LiteralPath $file.FullName -Destination (Join-Path $target $file.Name) -ErrorAction Stop
  }
  if(-not(Test-Path -LiteralPath (Join-Path $target 'SDL2.dll'))){throw 'Installed runtime validation failed.'}
  if(-not(Test-Path -LiteralPath (Join-Path $target 'Start-Harikiri.exe'))){throw 'Installed portable launcher missing.'}
  if(-not(Test-Path -LiteralPath (Join-Path $target 'Harikiri Settings.exe'))){throw 'Installed Settings executable missing.'}
  $installedExe=Join-Path $target ("harikiri_$id.exe")
  if((Get-FileHash -LiteralPath $installedExe -Algorithm SHA256).Hash.ToLowerInvariant() -ne $hash){throw 'Installed executable hash mismatch.'}
  @{game=$id;romSHA256=[string]$script:selected.sha256;exeSHA256=$hash;gameplayVerified=$false;runtimeFiles=@($runtime|ForEach-Object{$_.Name})} | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath (Join-Path $target 'installation.json') -Encoding UTF8
  $script:lastInstalledExe=Join-Path $target 'Start-Harikiri.exe'
  $script:lastInstalledFolder=$target
  Set-HarikiriProgress 95 'Files installed; finalizing...'
    # HARIKIRI_POSTINSTALL_NULL_V1: optional cover copy must never fail installation.
  $coverSource=$null
  $coverId=[string]$script:selected.id
  if($null -ne $script:HarikiriCovers -and $script:HarikiriCovers.ContainsKey($coverId)){
   $coverFile=[string]$script:HarikiriCovers[$coverId]
   if(-not [string]::IsNullOrWhiteSpace($coverFile)){
    $coverSource=Join-Path (Join-Path $script:root 'images') $coverFile
   }
  }
  if($coverSource -and (Test-Path -LiteralPath $coverSource)){Copy-Item -LiteralPath $coverSource -Destination (Join-Path $target 'game.ico')}
  Add-HarikiriShortcuts ([string]$script:selected.title) $target
  $doneMessage.Text=([string]$script:selected.title)+' installed successfully. Select Start game to play.'
  $donePanel.Visible=$true;$donePanel.BringToFront()
  Set-HarikiriActivity $false 'Installation complete.'

 }catch{
 $failure=$_
 $location=if($failure.InvocationInfo){"Line $($failure.InvocationInfo.ScriptLineNumber): $($failure.InvocationInfo.Line.Trim())"}else{'Location unavailable'}
 $detail="$($failure.Exception.Message)`r`n$location"
 $logFolder=Join-Path $script:root '_local_inventory'
 New-Item -ItemType Directory -Force -Path $logFolder | Out-Null
 $log=Join-Path $logFolder ('installer-error-'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'.txt')
 [IO.File]::WriteAllText($log,($failure | Out-String),[Text.UTF8Encoding]::new($true))
 Set-HarikiriStripe $false
 Show-Error "$detail`r`n`r`nError log: $log"
}
 finally{$script:busy=$false;$pick.Enabled=$true;if($script:rom){$install.Enabled=$true}}
})
[void]$form.ShowDialog()
