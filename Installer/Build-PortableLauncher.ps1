param(
 [Parameter(Mandatory=$true)][string]$RomPath,
 [Parameter(Mandatory=$true)][string]$NativeExe,
 [Parameter(Mandatory=$true)][string]$OutputExe,
 [Parameter(Mandatory=$true)][string]$ExpectedSHA256,
 [string]$GameTitle='Kyuukyoku Harikiri Stadium'
)
$ErrorActionPreference='Stop'
$rom=Get-Item -LiteralPath $RomPath -ErrorAction Stop
if((Get-FileHash -LiteralPath $rom.FullName -Algorithm SHA256).Hash.ToLowerInvariant() -ne $ExpectedSHA256.ToLowerInvariant()){throw 'ROM hash mismatch.'}
if(-not(Test-Path -LiteralPath $NativeExe)){throw 'Native game executable missing.'}
$compiler=Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
if(-not(Test-Path -LiteralPath $compiler)){throw 'C# compiler missing.'}
$folder=Split-Path -Parent $OutputExe
New-Item -ItemType Directory -Force -Path $folder|Out-Null
$csPath=Join-Path $folder 'HarikiriLauncher.cs'
$nativeName=[IO.Path]::GetFileName($NativeExe)
$cs=@'
using System;
using System.IO;
using System.Diagnostics;
using System.Reflection;
using System.Windows.Forms;
using System.Drawing;
using System.Runtime.InteropServices;
using System.Threading;
class HarikiriLauncher {
 const string GameTitle="__TITLE__";
 const string NativeExe="__NATIVE__";
 const int GWL_STYLE=-16, WS_CAPTION=0x00C00000, WS_THICKFRAME=0x00040000;
 const uint SWP_FRAMECHANGED=0x0020, SWP_SHOWWINDOW=0x0040;
 [DllImport("user32.dll",CharSet=CharSet.Unicode)] static extern bool SetWindowText(IntPtr h,string text);
 [DllImport("user32.dll",EntryPoint="GetWindowLongW")] static extern int GetWindowLong(IntPtr h,int n);
 [DllImport("user32.dll",EntryPoint="SetWindowLongW")] static extern int SetWindowLong(IntPtr h,int n,int v);
 [DllImport("user32.dll")] static extern bool SetWindowPos(IntPtr h,IntPtr after,int x,int y,int cx,int cy,uint flags);
 static string Home { get {return Path.GetDirectoryName(Assembly.GetExecutingAssembly().Location);} }
 static string Preferences {get{return Path.Combine(Home,"launcher-settings.ini");}}
 static bool HasConfigured {get{return File.Exists(Preferences);}}
 static bool Remember(){
  if(!HasConfigured)return false;
  foreach(string line in File.ReadAllLines(Preferences))if(line.Trim().Equals("remember=1",StringComparison.OrdinalIgnoreCase))return true;
  return false;
 }
 static string Mode(){
  if(!HasConfigured)return "fullscreen";
  foreach(string line in File.ReadAllLines(Preferences)){
   if(line.StartsWith("mode=",StringComparison.OrdinalIgnoreCase))return line.Substring(5).Trim();
  }
  return "fullscreen";
 }
 static bool Setup(){
  using(Form f=new Form()){
   f.Text=GameTitle+" - First Launch";f.ClientSize=new Size(460,253);
   f.FormBorderStyle=FormBorderStyle.FixedDialog;f.MaximizeBox=false;f.StartPosition=FormStartPosition.CenterScreen;
   f.BackColor=Color.FromArgb(13,27,42);f.ForeColor=Color.FromArgb(244,241,234);
   Label heading=new Label(){Text="First launch display mode",Left=20,Top=15,Width=420,Height=35,Font=new Font("Segoe UI",14,FontStyle.Bold)};
   RadioButton full=new RadioButton(){Text="Fullscreen",Left=22,Top=59,Width=400,Checked=true};
   RadioButton borderless=new RadioButton(){Text="Borderless window (fills desktop)",Left=22,Top=87,Width=400};
   Label help=new Label(){Text="Press Esc for the in-game settings menu. Controller shortcut depends on bindings; L2 is not yet verified.",Left=22,Top=120,Width=415,Height=38};
   CheckBox remember=new CheckBox(){Text="Do not show on next startup",Left=22,Top=165,Width=400,Checked=true};
   Button go=new Button(){Text="Start game",Left=20,Top=211,Width=190,Height=30,DialogResult=DialogResult.OK};
   Button cancel=new Button(){Text="Cancel",Left=230,Top=211,Width=190,Height=30,DialogResult=DialogResult.Cancel};
   f.Controls.AddRange(new Control[]{heading,full,borderless,help,remember,go,cancel});
   f.AcceptButton=go;f.CancelButton=cancel;
   if(f.ShowDialog()!=DialogResult.OK)return false;
   File.WriteAllText(Preferences,"mode="+(borderless.Checked?"borderless":"fullscreen")+Environment.NewLine+"remember="+(remember.Checked?"1":"0")+Environment.NewLine);
   return true;
  }
 }
 static void SetNativeOption(string section,string key,string value){
  string file=Path.Combine(Home,"config.ini");
  if(!File.Exists(file))return;
  string[] lines=File.ReadAllLines(file);
  bool inSection=false,found=false;
  for(int i=0;i<lines.Length;i++){
   string t=lines[i].Trim();
   if(t.StartsWith("[") && t.EndsWith("]")){inSection=t.Substring(1,t.Length-2).Equals(section,StringComparison.OrdinalIgnoreCase);continue;}
   if(!inSection || t.StartsWith("#") || t.StartsWith(";"))continue;
   int at=t.IndexOf('=');if(at<0)continue;
   if(t.Substring(0,at).Trim().Equals(key,StringComparison.OrdinalIgnoreCase)){
    lines[i]=key+" = "+value;found=true;
   }
  }
  if(!found)throw new Exception("Required config key missing: ["+section+"] "+key);
  File.WriteAllLines(file,lines);
 }
 static void Borderless(IntPtr handle){
  int style=GetWindowLong(handle,GWL_STYLE);
  SetWindowLong(handle,GWL_STYLE,style & ~(WS_CAPTION|WS_THICKFRAME));
  Rectangle screen=Screen.FromHandle(handle).Bounds;
  SetWindowPos(handle,IntPtr.Zero,screen.Left,screen.Top,screen.Width,screen.Height,SWP_FRAMECHANGED|SWP_SHOWWINDOW);
 }
 [STAThread] static int Main(){
  Application.EnableVisualStyles();
  string temporary=null;
  try{
   #if SETTINGS_APP
   if(!Setup())return 0;
   return 0;
#else
   if((!HasConfigured || !Remember()) && !Setup())return 0;
#endif
   string mode=Mode();
   // NESRecomp launcher bypass is an engine config setting. The embedded ROM is supplied directly.
   SetNativeOption("Launcher","SkipLauncher","1");
   SetNativeOption("Display","Fullscreen",mode=="fullscreen"?"1":"0");
   string native=Path.Combine(Home,NativeExe);
   if(!File.Exists(native))throw new Exception("Game executable not found: "+native);
   string tempDir=Path.Combine(Path.GetTempPath(),"HarikiriSaisei",Guid.NewGuid().ToString("N"));
   Directory.CreateDirectory(tempDir);temporary=Path.Combine(tempDir,"game.nes");
   using(Stream input=Assembly.GetExecutingAssembly().GetManifestResourceStream("HarikiriCartridge")){
    if(input==null)throw new Exception("Embedded cartridge not found.");
    using(FileStream output=File.Create(temporary)){input.CopyTo(output);}
   }
   ProcessStartInfo psi=new ProcessStartInfo(native);
   psi.Arguments="\""+temporary+"\"";psi.WorkingDirectory=Home;psi.UseShellExecute=false;
   using(Process child=Process.Start(psi)){
    if(child==null)throw new Exception("Game process did not start.");
    IntPtr h=IntPtr.Zero;
    for(int i=0;i<150 && !child.HasExited;i++){
     child.Refresh();h=child.MainWindowHandle;
     if(h!=IntPtr.Zero)break;
     Thread.Sleep(100);
    }
    if(h!=IntPtr.Zero){SetWindowText(h,GameTitle);if(mode=="borderless")Borderless(h);}
    child.WaitForExit();return child.ExitCode;
   }
  }catch(Exception ex){MessageBox.Show(ex.Message,GameTitle+" - Error",MessageBoxButtons.OK,MessageBoxIcon.Error);return 1;}
  finally{if(temporary!=null){try{File.Delete(temporary);}catch{}try{Directory.Delete(Path.GetDirectoryName(temporary));}catch{}}}
 }
}
'@
$cs=$cs.Replace('__NATIVE__',$nativeName).Replace('__TITLE__',$GameTitle.Replace('\','\\').Replace('"','\"'))
[IO.File]::WriteAllText($csPath,$cs,[Text.UTF8Encoding]::new($true))
$psi=New-Object Diagnostics.ProcessStartInfo
$psi.FileName=$compiler
$psi.Arguments='/nologo /target:winexe /platform:x64 /out:"'+$OutputExe+'" /reference:System.Windows.Forms.dll /reference:System.Drawing.dll /resource:"'+$rom.FullName+'",HarikiriCartridge "'+$csPath+'"'
$psi.UseShellExecute=$false;$psi.CreateNoWindow=$true;$psi.RedirectStandardOutput=$true;$psi.RedirectStandardError=$true
$p=[Diagnostics.Process]::Start($psi)
$stdout=$p.StandardOutput.ReadToEnd();$stderr=$p.StandardError.ReadToEnd();$p.WaitForExit()
$code=$p.ExitCode;$p.Dispose()
if($code -ne 0 -or -not(Test-Path -LiteralPath $OutputExe)){throw "Launcher compilation failed ($code): $stdout $stderr"}
$settingsExe=Join-Path $folder 'Harikiri Settings.exe'
$psi2=New-Object Diagnostics.ProcessStartInfo
$psi2.FileName=$compiler
$psi2.Arguments='/nologo /define:SETTINGS_APP /target:winexe /platform:x64 /out:"'+$settingsExe+'" /reference:System.Windows.Forms.dll /reference:System.Drawing.dll "'+$csPath+'"'
$psi2.UseShellExecute=$false;$psi2.CreateNoWindow=$true;$psi2.RedirectStandardOutput=$true;$psi2.RedirectStandardError=$true
$p2=[Diagnostics.Process]::Start($psi2)
$stdout2=$p2.StandardOutput.ReadToEnd();$stderr2=$p2.StandardError.ReadToEnd();$p2.WaitForExit()
$code2=$p2.ExitCode;$p2.Dispose()
if($code2 -ne 0 -or -not(Test-Path -LiteralPath $settingsExe)){throw "Settings compilation failed ($code2): $stdout2 $stderr2"}
Remove-Item -LiteralPath $csPath -Force
Write-Output $OutputExe
