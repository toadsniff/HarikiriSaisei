# Harikiri Saisei - Fullscreen / Borderless / Windowed (2x 3x 4x)
# Run from HarikiriSaisei root. Preview by default; -Apply updates future builds only.
param([switch]$Apply)
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei root.'}
$file=Join-Path $root 'Installer\Build-PortableLauncher.ps1'
if(-not(Test-Path -LiteralPath $file)){throw "Builder missing: $file"}
$s=Get-Content -LiteralPath $file -Raw
if($s.Contains('HARIKIRI_DISPLAY_MODES_V18')){Write-Host 'Already patched.';return}
# Guard against unknown revisions: avoid partial edits.
$needles=@('static bool Setup(){','RadioButton full=new RadioButton()','RadioButton borderless=new RadioButton()','File.WriteAllText(Preferences,','static string Mode()','SetNativeOption("Display","Fullscreen"','Process.Start(psi)')
foreach($n in $needles){if(-not $s.Contains($n)){throw "Expected launcher template marker missing: $n. No changes made."}}
# Replace the entire Setup() C# method; do not depend on pixel-position edits to older forms.
$begin=$s.IndexOf(' static bool Setup(){')
$end=$s.IndexOf(' static void SetNativeOption(', $begin)
if($begin -lt 0 -or $end -lt 0){throw 'Setup method boundaries not recognized. No changes made.'}
$setup=@'
 // HARIKIRI_DISPLAY_MODES_V18: first-run and separate Settings app share this form.
 static bool Setup(){
  using(Form f=new Form()){
   f.Text=GameTitle+" - Display Setup";
   f.ClientSize=new Size(520,310);f.FormBorderStyle=FormBorderStyle.FixedDialog;
   f.StartPosition=FormStartPosition.CenterScreen;f.MaximizeBox=false;
   f.BackColor=Color.FromArgb(13,27,42);f.ForeColor=Color.FromArgb(244,241,234);
   Label heading=new Label(){Text="Choose display mode",Left=22,Top=17,Width=470,Height=35,Font=new Font("Segoe UI",14,FontStyle.Bold)};
   RadioButton full=new RadioButton(){Text="Fullscreen",Left=24,Top=65,Width=465};
   RadioButton borderless=new RadioButton(){Text="Borderless (fills desktop)",Left=24,Top=100,Width=465};
   RadioButton windowed=new RadioButton(){Text="Windowed",Left=24,Top=135,Width=145};
   Label scaleLabel=new Label(){Text="Window scale:",Left=180,Top=138,Width=112,Height=26};
   RadioButton two=new RadioButton(){Text="2x",Left=302,Top=134,Width=56};
   RadioButton three=new RadioButton(){Text="3x",Left=361,Top=134,Width=56};
   RadioButton four=new RadioButton(){Text="4x",Left=420,Top=134,Width=56};
   Panel scales=new Panel(){Left=296,Top=129,Width=188,Height=37};
   two.Left=5;two.Top=5;three.Left=66;three.Top=5;four.Left=127;four.Top=5;
   scales.Controls.AddRange(new Control[]{two,three,four});
   string previous=Mode();
   full.Checked=previous=="fullscreen";
   borderless.Checked=previous=="borderless";
   windowed.Checked=previous=="windowed";
   if(!full.Checked && !borderless.Checked && !windowed.Checked)full.Checked=true;
   int size=WindowScale();two.Checked=size==2;three.Checked=size==3;four.Checked=size==4;
   Action updateScale=()=>{bool on=windowed.Checked;scales.Enabled=on;scaleLabel.Enabled=on;};
   windowed.CheckedChanged+=(sender,e)=>updateScale();
   full.CheckedChanged+=(sender,e)=>updateScale();
   borderless.CheckedChanged+=(sender,e)=>updateScale();
   updateScale();
   Label help=new Label(){Text="Esc: in-game settings  |  F11: fullscreen toggle  |  Controller menu: right shoulder (current bindings)",Left=24,Top=185,Width=470,Height=39};
   CheckBox remember=new CheckBox(){Text="Do not show on next startup",Left=24,Top=226,Width=455,Checked=RememberSetup() || !HasConfigured};
   Button start=new Button(){Text="Start game",Left=24,Top=266,Width=220,Height=33,DialogResult=DialogResult.OK};
   Button cancel=new Button(){Text="Cancel",Left=264,Top=266,Width=220,Height=33,DialogResult=DialogResult.Cancel};
   f.Controls.AddRange(new Control[]{heading,full,borderless,windowed,scaleLabel,scales,help,remember,start,cancel});
   f.AcceptButton=start;f.CancelButton=cancel;
   if(f.ShowDialog()!=DialogResult.OK)return false;
   string mode=windowed.Checked?"windowed":(borderless.Checked?"borderless":"fullscreen");
   int scale=two.Checked?2:(four.Checked?4:3);
   // Save choices BEFORE the native game is launched; no second window or restart.
   File.WriteAllLines(Preferences,new[]{"mode="+mode,"scale="+scale,"remember="+(remember.Checked?"1":"0")});
   return true;
  }
 }
 static int WindowScale(){
  if(!HasConfigured)return 3;
  foreach(string line in File.ReadAllLines(Preferences)){
   if(line.StartsWith("scale=",StringComparison.OrdinalIgnoreCase)){
    int v;if(int.TryParse(line.Substring(6).Trim(),out v) && (v==2||v==3||v==4))return v;
   }
  }
  return 3;
 }
'@
$s=$s.Substring(0,$begin)+$setup+"`r`n"+$s.Substring($end)
# Native config: set WindowScale and Fullscreen using the existing section-aware writer.
$fullscreenLine='SetNativeOption("Display","Fullscreen",mode=="fullscreen"?"1":"0");'
if([regex]::Matches($s,[regex]::Escape($fullscreenLine)).Count -ne 1){throw 'Fullscreen config writer ambiguous. No changes made.'}
$s=$s.Replace($fullscreenLine,$fullscreenLine+"`r`n   "+'SetNativeOption("Display","WindowScale",WindowScale().ToString());')
# Ensure the separate Settings.exe actually launches the ROM-containing game after saving.
$settingsPattern='if(!Setup())return 0;'
if($s.Contains('#if SETTINGS_APP') -and $s.Contains($settingsPattern)){
 $s=$s.Replace($settingsPattern,$settingsPattern+"`r`n   "+'Process.Start(new ProcessStartInfo(Path.Combine(Home,"Start-Harikiri.exe")){WorkingDirectory=Home,UseShellExecute=true});')
}
# Avoid forcing F11, which previously targeted a second window. The runtime must apply config at startup.
if($s.Contains('RequestNativeFullscreen(h)')){throw 'Old synthetic F11 fullscreen patch detected. Roll it back before applying this update.'}
$tokens=$null;$errs=$null
[Management.Automation.Language.Parser]::ParseInput($s,[ref]$tokens,[ref]$errs)|Out-Null
if($errs.Count){throw "PowerShell syntax error: $($errs[0].Message). No changes made."}
Write-Host 'Preview passed: Fullscreen, Borderless, Windowed (2x/3x/4x), remember checkbox.'
Write-Host 'Preferences and sectioned native config will be written before Process.Start.'
Write-Host 'No files or existing installations changed.'
if(-not $Apply){return}
$backups=Join-Path $root '_local_builds\patch_backups'
New-Item -ItemType Directory -Force -Path $backups|Out-Null
$backup=Join-Path $backups ('Build-PortableLauncher.pre-displaymodes-'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'.ps1')
Copy-Item -LiteralPath $file -Destination $backup
try{[IO.File]::WriteAllText($file,$s,[Text.UTF8Encoding]::new($true))}
catch{Copy-Item -LiteralPath $backup -Destination $file -Force;throw}
Write-Host "Updated future launcher builds. Backup: $backup" -ForegroundColor Green
Write-Host 'Test Stadium 3 in a new install folder; native SDL fullscreen still requires validation.'
