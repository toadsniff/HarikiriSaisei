# Harikiri Saisei - installer walkthrough without building or installing.
# Run from HarikiriSaisei root with Windows PowerShell 5.1.
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
[Windows.Forms.Application]::EnableVisualStyles()
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei project root.'}
$catalogPath=Join-Path $root 'Installer\games.json'
if(-not(Test-Path $catalogPath)){throw 'Existing games.json missing.'}
$parsedCatalog=Get-Content -LiteralPath $catalogPath -Raw | ConvertFrom-Json
$catalog=@($parsedCatalog | ForEach-Object { $_ })
$game=@($catalog | Where-Object { [string]$_.id -eq 'stadium3' })
if($game.Count -ne 1){throw "Expected one Stadium 3 entry; found $($game.Count). Catalog IDs: $(@($catalog | ForEach-Object { [string]$_.id }) -join ', ')"}
$game=$game[0]
$installed='C:\Games\Kyuukyoku Harikiri Stadium 3'
$images=Join-Path $root 'images\extra'
$cover=Join-Path $images 'kyuukyoku harikiri stadium III.jpeg'
$form=[Windows.Forms.Form]::new()
$form.Text='Harikiri Saisei | Installer Preview - NO INSTALL'
$form.ClientSize=[Drawing.Size]::new(780,590)
$form.FormBorderStyle='FixedDialog';$form.MaximizeBox=$false;$form.StartPosition='CenterScreen'
$form.BackColor=[Drawing.ColorTranslator]::FromHtml('#0D1B2A');$form.ForeColor=[Drawing.ColorTranslator]::FromHtml('#F4F1EA')
function Label([string]$text,[int]$x,[int]$y,[int]$w,[int]$h,[int]$size=10){
 $l=[Windows.Forms.Label]::new();$l.Text=$text;$l.SetBounds($x,$y,$w,$h);$l.Font=[Drawing.Font]::new('Segoe UI',$size)
 $l.ForeColor=$form.ForeColor;$form.Controls.Add($l);return $l
}
function Button([string]$text,[int]$x,[int]$y,[int]$w,[int]$h){
 $b=[Windows.Forms.Button]::new();$b.Text=$text;$b.SetBounds($x,$y,$w,$h);$b.BackColor=[Drawing.ColorTranslator]::FromHtml('#16263A');$b.ForeColor=$form.ForeColor
 $form.Controls.Add($b);return $b
}
$h=Label 'HARIKIRI SAISEI / INSTALLER WALKTHROUGH' 22 18 730 40 17
$note=Label 'PREVIEW MODE: No compilation, installation, shortcut creation, or game changes.' 23 65 730 38 10
$note.ForeColor=[Drawing.ColorTranslator]::FromHtml('#F5B942')
$title=Label ([string]$game.title) 25 116 475 45 14
$picture=[Windows.Forms.PictureBox]::new();$picture.SetBounds(540,112,206,206);$picture.SizeMode='Zoom';$picture.BorderStyle='FixedSingle';$form.Controls.Add($picture)
if(Test-Path $cover){$img=[Drawing.Image]::FromFile($cover);try{$picture.Image=[Drawing.Bitmap]::new($img)}finally{$img.Dispose()}}
$select=Button 'Select your ROM' 24 180 175 40
$romText=[Windows.Forms.TextBox]::new();$romText.SetBounds(215,187,305,28);$romText.ReadOnly=$true;$form.Controls.Add($romText)
$verified=Label 'ROM not yet verified' 24 233 490 28 11
$destTitle=Label 'INSTALL DESTINATION (existing installation retained)' 24 283 495 25 10
$destination=[Windows.Forms.TextBox]::new();$destination.SetBounds(24,315,496,29);$destination.ReadOnly=$true;$destination.Text=$installed;$form.Controls.Add($destination)
$desktop=[Windows.Forms.CheckBox]::new();$desktop.Text='Desktop shortcut';$desktop.SetBounds(25,363,190,28);$desktop.ForeColor=$form.ForeColor;$form.Controls.Add($desktop)
$startMenu=[Windows.Forms.CheckBox]::new();$startMenu.Text='Start Menu shortcut';$startMenu.SetBounds(220,363,210,28);$startMenu.ForeColor=$form.ForeColor;$form.Controls.Add($startMenu)
$modeTitle=Label 'ONE-TIME DISPLAY SETUP (preview only)' 24 407 485 25 11
$full=[Windows.Forms.RadioButton]::new();$full.Text='Fullscreen';$full.Checked=$true;$full.SetBounds(25,440,180,25);$full.ForeColor=$form.ForeColor;$form.Controls.Add($full)
$borderless=[Windows.Forms.RadioButton]::new();$borderless.Text='Borderless';$borderless.SetBounds(215,440,180,25);$borderless.ForeColor=$form.ForeColor;$form.Controls.Add($borderless)
$remember=[Windows.Forms.CheckBox]::new();$remember.Text='Do not show on next startup';$remember.Checked=$true;$remember.SetBounds(25,473,340,26);$remember.ForeColor=$form.ForeColor;$form.Controls.Add($remember)
$finish=Button 'Preview completion' 25 525 210 43;$finish.Enabled=$false
$status=Label 'Select the verified Stadium 3 ROM to continue.' 255 530 480 45 10
$select.Add_Click({
 $dlg=[Windows.Forms.OpenFileDialog]::new();$dlg.Filter='NES ROM (*.nes)|*.nes';$dlg.Title='Select your Stadium 3 ROM'
 if($dlg.ShowDialog($form) -ne [Windows.Forms.DialogResult]::OK){return}
 $hash=(Get-FileHash -LiteralPath $dlg.FileName -Algorithm SHA256).Hash.ToLowerInvariant()
 if($hash -ne ([string]$game.sha256).ToLowerInvariant()){
  $romText.Text='';$verified.Text='ROM does not match Stadium 3';$verified.ForeColor=[Drawing.Color]::Tomato;$finish.Enabled=$false;return
 }
 $romText.Text=$dlg.FileName;$verified.Text='ROM VERIFIED: '+[string]$game.title
 $verified.ForeColor=[Drawing.Color]::LightGreen;$finish.Enabled=$true
 $status.Text='Ready to preview. No files will be written.'
})
$finish.Add_Click({
 $msg="INSTALLATION WALKTHROUGH COMPLETE`r`n`r`nGame: $($game.title)`r`nExisting installation: $installed`r`nDisplay: $(if($full.Checked){'Fullscreen'}else{'Borderless'})`r`nRemember: $($remember.Checked)`r`nDesktop shortcut requested: $($desktop.Checked)`r`nStart Menu shortcut requested: $($startMenu.Checked)`r`n`r`nNo changes were made."
 [Windows.Forms.MessageBox]::Show($form,$msg,'Preview complete','OK','Information')|Out-Null
})
try{[void]$form.ShowDialog()}finally{if($picture.Image){$picture.Image.Dispose()}}
