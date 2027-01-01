# HARIKIRI_CORRUPT_LAUNCHER_REPAIR_V1
# HARIKIRI_COMPACT_DESTINATION_V2: shared compact destination dialog.
# HARIKIRI_NATIVE_PICKER_V1: native folder selection, no custom path-entry dialog.
# HARIKIRI_NATIVE_PICKER_RESIZE_V1: original Windows picker, resized/centered once.
function Show-HarikiriNativeFolderPicker([System.Windows.Forms.Form]$Owner,[string]$CurrentPath) {
    if(-not ('HarikiriPickerWin32' -as [type])) {
        Add-Type -TypeDefinition @"
using System;
using System.Text;
using System.Runtime.InteropServices;
public static class HarikiriPickerWin32 {
 [StructLayout(LayoutKind.Sequential)] public struct RECT { public int Left,Top,Right,Bottom; }
 public delegate bool EnumProc(IntPtr hwnd,IntPtr param);
 [DllImport("user32.dll")] public static extern bool EnumWindows(EnumProc fn,IntPtr p);
 [DllImport("user32.dll")] public static extern IntPtr GetWindow(IntPtr h,uint command);
 [DllImport("user32.dll",CharSet=CharSet.Unicode)] public static extern int GetClassName(IntPtr h,StringBuilder s,int max);
 [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h,out RECT r);
 [DllImport("user32.dll")] public static extern bool MoveWindow(IntPtr h,int x,int y,int w,int height,bool repaint);
 [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h,out uint pid);
 public static bool Position(IntPtr owner,int width,int height) {
  if(owner==IntPtr.Zero)return false;
  RECT parent; if(!GetWindowRect(owner,out parent))return false;
  uint process=(uint)System.Diagnostics.Process.GetCurrentProcess().Id;
  bool moved=false;
  EnumWindows(delegate(IntPtr h,IntPtr p) {
   if(moved || h==owner || GetWindow(h,4)!=owner)return true; // GW_OWNER
   uint pid;GetWindowThreadProcessId(h,out pid);if(pid!=process)return true;
   StringBuilder cls=new StringBuilder(64);GetClassName(h,cls,cls.Capacity);
   if(cls.ToString()!="#32770")return true; // Windows native dialog class
   int x=parent.Left+((parent.Right-parent.Left)-width)/2;
   int y=parent.Top+((parent.Bottom-parent.Top)-height)/2;
   x=Math.Max(0,Math.Min(x,System.Windows.Forms.Screen.FromHandle(owner).WorkingArea.Right-width));
   y=Math.Max(0,Math.Min(y,System.Windows.Forms.Screen.FromHandle(owner).WorkingArea.Bottom-height));
   moved=MoveWindow(h,x,y,width,height,true);
   return !moved;
  },IntPtr.Zero);
  return moved;
 }
}
"@ -ReferencedAssemblies @('System.Windows.Forms','System.Drawing')
    }
    $picker=New-Object System.Windows.Forms.FolderBrowserDialog
    $picker.Description='Choose installation destination'
    $picker.ShowNewFolderButton=$true
    if(-not [string]::IsNullOrWhiteSpace($CurrentPath)) {
        if(Test-Path -LiteralPath $CurrentPath -PathType Container){$picker.SelectedPath=$CurrentPath}
        else {
            $parent=Split-Path -Path $CurrentPath -Parent
            if($parent -and (Test-Path -LiteralPath $parent -PathType Container)){$picker.SelectedPath=$parent}
        }
    }
    $timer=New-Object System.Windows.Forms.Timer
    $timer.Interval=100
    $state=[pscustomobject]@{Attempts=0;Done=$false}
    $timer.Add_Tick({
        $state.Attempts++
        if(-not $state.Done -and $null -ne $Owner -and -not $Owner.IsDisposed){
            $state.Done=[HarikiriPickerWin32]::Position($Owner.Handle,660,480)
        }
        if($state.Done -or $state.Attempts -ge 30){$timer.Stop()}
    }.GetNewClosure())
    try {
        $timer.Start()
        if($null -ne $Owner){$result=$picker.ShowDialog($Owner)}
        else{$result=$picker.ShowDialog()}
        if($result -eq [System.Windows.Forms.DialogResult]::OK){return [string]$picker.SelectedPath}
        return $null
    } finally {$timer.Stop();$timer.Dispose();$picker.Dispose()}
}

# HARIKIRI_SHARED_V15_BETA: common five-game launcher identity.
function Get-HarikiriLauncherName([string]$id) {
    switch ($id) {
        'stadium'   { return 'HarikiriStadium.exe' }
        'stadium88' { return 'HarikiriStadium88.exe' }
        'heisei'    { return 'HarikiriHeisei.exe' }
        'stadium3'  { return 'HarikiriStadium3.exe' }
        'koushien'  { return 'Koushien.exe' }
        default     { throw "Unsupported game ID: $id" }
    }
}
# HARIKIRI_ARTWORK_FREE_V1 - optional game artwork removed for public source distribution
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
# HARIKIRI_TITLE_ONLY_V1 - no subtitle, Japanese text or secondary branding.
# HARIKIRI_BILINGUAL_TITLE_V1
$jpTitle=-join (@(0x30CF,0x30EA,0x30AD,0x30EA,0x518D,0x751F) | ForEach-Object {[char]$_})
# HARIKIRI_FINAL_BILINGUAL_HEADER_V2 - title and explanatory copy only.
$jpTitle=-join (@(0x30CF,0x30EA,0x30AD,0x30EA,0x518D,0x751F) | ForEach-Object {[char]$_})
$heading=Add-Label ('HARIKIRI SAISEI '+$jpTitle) 25 6 670 37 19 $true
$heading.ForeColor=[Drawing.ColorTranslator]::FromHtml('#F4F1EA')
$subtitle=Add-Label 'JAPANESE FAMICOM BASEBALL - RECOMPILED FOR PC' 26 43 670 22 11 $true
$subtitle.ForeColor=[Drawing.ColorTranslator]::FromHtml('#F5B942')
$description=Add-Label "A native PC recompilation project dedicated to Japan's Kyuukyoku Harikiri baseball series." 26 67 670 21 9 $false
$description.ForeColor=[Drawing.ColorTranslator]::FromHtml('#D8DEE9')
$instructions=Add-Label 'STEP 1  Select ROM   >   STEP 2  Choose destination   >   STEP 3  Build + Install' 26 88 670 20 9 $true
$instructions.ForeColor=[Drawing.ColorTranslator]::FromHtml('#7C8DA6')
$line=[Windows.Forms.Panel]::new()
$line.SetBounds(25,111,668,2)
$line.BackColor=[Drawing.ColorTranslator]::FromHtml('#2D6A4F')
$form.Controls.Add($line)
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
# HARIKIRI_ROM_VISUAL_SAFE_V2 - visual styling only; existing click handler retained.
$pick.BackColor=[Drawing.ColorTranslator]::FromHtml('#2D6A4F')
$pick.ForeColor=[Drawing.Color]::White
$pick.FlatAppearance.BorderColor=[Drawing.ColorTranslator]::FromHtml('#52D697')
$pick.FlatAppearance.BorderSize=2
$romBox=Add-Input 211 345 481 30 $true
$destLabel=Add-Label 'INSTALL DESTINATION' 27 391 320 24 10 $true
$dest=Add-Input 27 419 540 30 $false
$choose=Add-Button 'CHOOSE...' 578 416 114 36
$choose.Enabled=$false # HARIKIRI_CHOOSE_GATE_V2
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
$pick.Add_Click({
 $dlg=[Windows.Forms.OpenFileDialog]::new();$dlg.Filter='NES ROM (*.nes)|*.nes';$dlg.Title='Select your legally obtained Harikiri ROM'
 if($dlg.ShowDialog($form) -ne [Windows.Forms.DialogResult]::OK){return}
 $hash=(Get-FileHash -LiteralPath $dlg.FileName -Algorithm SHA256).Hash.ToLowerInvariant()
 $match=@($script:games|Where-Object{([string]$_.sha256).ToLowerInvariant() -eq $hash})
 if($match.Count -ne 1){$script:selected=$null;$script:verified=$false;$script:rom='';$romBox.Clear();$install.Enabled=$false;$choose.Enabled=$false;Highlight-Match;Show-Error "Unknown ROM revision. SHA-256: $hash";return}
 $script:selected=$match[0];$script:verified=$true;$script:rom=$dlg.FileName
 $romBox.Text=$script:rom
 Set-Destination
  Update-HarikiriDestinationPreview
 Highlight-Match
 $choose.Enabled=$true
  $install.Enabled=(-not [string]::IsNullOrWhiteSpace($dest.Text))
 Set-Status ('ROM VERIFIED: '+[string]$script:selected.title)
})
$choose.Add_Click({

    $pickedPath=Show-HarikiriNativeFolderPicker -Owner $form -CurrentPath $dest.Text
    if($null -ne $pickedPath){
        $script:destinationUpdating=$true
        try { $dest.Text=$pickedPath }
        finally { $script:destinationUpdating=$false }
        if($script:destinationCheckbox.Checked -and $null -ne $script:selected){
            Update-HarikiriDestinationPreview -selectedParent $pickedPath
        }
    }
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
  if(-not (Test-Path -LiteralPath (Join-Path $script:lastInstalledFolder 'runtime\SDL2.dll'))){throw 'SDL2.dll is missing. Cannot start this installation.'}
  # HARIKIRI_MINIMIZE_ON_START_V1: release foreground before launching settings/game.
$form.WindowState=[System.Windows.Forms.FormWindowState]::Minimized
try {
    Start-Process -FilePath (Join-Path $script:lastInstalledFolder 'DisplaySettings.exe') -WorkingDirectory $script:lastInstalledFolder -ErrorAction Stop
} catch {
    $form.WindowState=[System.Windows.Forms.FormWindowState]::Normal
    $form.Activate()
    throw
}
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

# HARIKIRI_FINALIZE_PROGRESS_V3: optional shortcuts cannot invalidate a completed game install.
function Add-HarikiriShortcuts([string]$gameName,[string]$installFolder){
 $launch=Join-Path $installFolder (Get-HarikiriLauncherName ([string]$script:selected.id))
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
# HARIKIRI_SIMPLE_DESTINATION_V3 - checkbox means auto-name; typing means manual.
$script:destinationUpdating=$false
$script:lastSuggestedName=''
$script:destinationCheckbox=[Windows.Forms.CheckBox]::new()
$script:destinationCheckbox.Text='Create suggested game folder'
$script:destinationCheckbox.Checked=$true
$script:destinationCheckbox.AutoSize=$true
$script:destinationCheckbox.ForeColor=[Drawing.ColorTranslator]::FromHtml('#D8DEE9')
$script:destinationCheckbox.BackColor=$form.BackColor
$script:destinationCheckbox.SetBounds(350,390,340,24)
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
$install.Add_Click({
 if($script:busy -or -not $script:rom -or -not $script:selected -or -not $script:verified){return}
 $script:busy=$true;$install.Enabled=$false;$pick.Enabled=$false;$choose.Enabled=$false;$dest.Enabled=$false;$script:destinationCheckbox.Enabled=$false # HARIKIRI_INSTALL_CONTROLS_LOCK_V2
 Set-HarikiriProgress 0 'Starting installation...'
 try{
  $id=$script:selected.id
if((Get-FileHash -LiteralPath $script:rom -Algorithm SHA256).Hash.ToLowerInvariant() -ne $script:selected.sha256){throw 'ROM changed after verification.'}
     # HARIKIRI_SIMPLE_DESTINATION_V3 - displayed textbox is the final destination.
   if($script:destinationCheckbox.Checked){Update-HarikiriDestinationPreview}
   if([string]::IsNullOrWhiteSpace($dest.Text)){throw 'Choose an installation destination.'}
   $target=[IO.Path]::GetFullPath($dest.Text.Trim())
   # Never append the game name a second time during installation.
   $existingFolder=Test-Path -LiteralPath $target -PathType Container
   if($existingFolder){
    $answer=[Windows.Forms.MessageBox]::Show($form,"The destination folder already exists:`r`n$target`r`n`r`nContinue using this folder? Existing files will not be overwritten.",'Existing game folder','YesNo','Question')
    if($answer -ne [Windows.Forms.DialogResult]::Yes){return}
    if(@(Get-ChildItem -LiteralPath $target -Force).Count -gt 0){
     [Windows.Forms.MessageBox]::Show($form,"The selected folder contains files. Choose an empty folder or enable Create suggested game folder.`r`n`r`n$target",'Folder not empty','OK','Warning')|Out-Null
     return
    }
   }
   $exe=Join-Path $target (Get-HarikiriLauncherName ([string]$id)) # HARIKIRI_DESTINATION_REPAIR_V1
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

    $pickedPath=Show-HarikiriNativeFolderPicker -Owner $form -CurrentPath $dest.Text
    if($null -ne $pickedPath){
        $script:destinationUpdating=$true
        try { $dest.Text=$pickedPath }
        finally { $script:destinationUpdating=$false }
        if($script:destinationCheckbox.Checked -and $null -ne $script:selected){
            Update-HarikiriDestinationPreview -selectedParent $pickedPath
        }
    }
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
  Copy-Item -LiteralPath (Join-Path $script:base "Widescreen/Mapped.c") -Destination $src -ErrorAction Stop
  $cmakeText=@"
cmake_minimum_required(VERSION 3.20)
project(Harikiri_$id LANGUAGES C CXX)
include("$($module.Replace('\','/'))")
nesrecomp_add_cycle_game(harikiri_$id ROM "$($script:rom.Replace('\','/'))" GAME_ID "$id" REGION NTSC)
target_sources(harikiri_$id PRIVATE Mapped.c)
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
  $runtimeStage=Join-Path $installStage 'runtime'
  New-Item -ItemType Directory -Path $runtimeStage -Force | Out-Null
  $stageExe=Join-Path $runtimeStage 'runtime.exe'
  Copy-Item -LiteralPath $built.FullName -Destination $stageExe
  foreach($dll in $runtime){Copy-Item -LiteralPath $dll.FullName -Destination (Join-Path $runtimeStage $dll.Name) -Force}
  if(-not(Test-Path -LiteralPath (Join-Path $runtimeStage 'SDL2.dll'))){throw 'SDL2.dll staging failed.'}
  # Installation-root configuration; runtime working directory remains the root.
  @('[Display]','Fullscreen = 0','WindowScale = 3','[Launcher]','SkipLauncher = 1') |
      Set-Content -LiteralPath (Join-Path $installStage 'config.ini') -Encoding ASCII
  # Embed the user's verified ROM in a private launcher, so no external ROM path is needed after install.
  $portableBuilder=Join-Path $script:base 'Build-PortableLauncher.ps1'
  $launcherStage=Join-Path $installStage (Get-HarikiriLauncherName ([string]$id))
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
  Copy-Item -LiteralPath $runtimeStage -Destination (Join-Path $target 'runtime') -Recurse -ErrorAction Stop
  if(-not(Test-Path -LiteralPath (Join-Path $target 'runtime\SDL2.dll'))){throw 'Installed runtime validation failed.'}
  if(-not(Test-Path -LiteralPath (Join-Path $target (Get-HarikiriLauncherName ([string]$id))))){throw 'Installed portable launcher missing.'}
  if(-not(Test-Path -LiteralPath (Join-Path $target 'DisplaySettings.exe'))){throw 'Installed Settings executable missing.'}
  $installedExe=Join-Path $target 'runtime\runtime.exe'
  if((Get-FileHash -LiteralPath $installedExe -Algorithm SHA256).Hash.ToLowerInvariant() -ne $hash){throw 'Installed executable hash mismatch.'}
  @{game=$id;romSHA256=[string]$script:selected.sha256;exeSHA256=$hash;gameplayVerified=$false;runtimeFiles=@($runtime|ForEach-Object{$_.Name})} | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath (Join-Path $target 'installation.json') -Encoding UTF8
  $script:lastInstalledExe=Join-Path $target (Get-HarikiriLauncherName ([string]$id))
  $script:lastInstalledFolder=$target
  Set-HarikiriProgress 95 'Files installed; finalizing...'
  Add-HarikiriShortcuts ([string]$script:selected.title) $target
    # HARIKIRI_KOSHIEN_13FD_PRIVATE_V1: verified private first-boot candidate.
  # This candidate is NOT included in public source distributions.
  if ([string]$script:selected.id -eq 'koushien') {
      $candidate = Join-Path $script:root '_local_inventory\koshien-divergence\installer-private-candidate\game.sav.template.bin'
      $expectedCandidateHash = 'e375e34eba8891301418c416aec1ae0b32feaf9c8d4ccbcc0ced9f02d7d45d1c'
      if (-not (Test-Path -LiteralPath $candidate -PathType Leaf)) { throw 'Private Koshien seed missing; installation not complete.' }
      $bytes = [IO.File]::ReadAllBytes($candidate)
      if ($bytes.Length -ne 5120 -or (Get-FileHash -LiteralPath $candidate -Algorithm SHA256).Hash.ToLowerInvariant() -ne $expectedCandidateHash) {
          throw 'Private Koshien seed failed verification.'
      }
      if ($bytes[0x13FD] -ne 0) { throw 'Unexpected original Koshien marker; refusing patch.' }
      $bytes[0x13FD] = 0x4B
      $saveFolder = Join-Path $target 'runtime\saves' # HARIKIRI_KOSHIEN_V141_SAVE_PATH
      $savePath = Join-Path $saveFolder 'game.sav'
      if (-not (Test-Path -LiteralPath $savePath -PathType Leaf)) {
          if (-not (Test-Path -LiteralPath $saveFolder -PathType Container)) {
              New-Item -ItemType Directory -Path $saveFolder -ErrorAction Stop | Out-Null
          }
          $stream = [IO.File]::Open($savePath,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
          try { $stream.Write($bytes,0,$bytes.Length) } finally { $stream.Dispose() }
          if ((Get-Item -LiteralPath $savePath).Length -ne 5120 -or ([IO.File]::ReadAllBytes($savePath))[0x13FD] -ne 0x4B) { throw 'Koshien runtime save verification failed.' }
      }
  }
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
 finally{$script:busy=$false;$dest.Enabled=$true;$script:destinationCheckbox.Enabled=$true;$choose.Enabled=($script:verified -and $null -ne $script:selected);$pick.Enabled=$true;if($script:rom){$install.Enabled=$true}}
})
[void]$form.ShowDialog()
