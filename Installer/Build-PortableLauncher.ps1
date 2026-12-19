# Harikiri Saisei v2: two-role launcher builder, Windows PowerShell 5.1.
# Called by existing installer; produces Koushien.exe and DisplaySettings.exe.
param(
 [Parameter(Mandatory=$true)][string]$RomPath,
 [Parameter(Mandatory=$true)][string]$NativeExe,
 [Parameter(Mandatory=$true)][string]$OutputExe,
 [Parameter(Mandatory=$true)][string]$ExpectedSHA256,
 [Parameter(Mandatory=$true)][string]$GameTitle
)
$ErrorActionPreference='Stop'
$rom=Get-Item -LiteralPath $RomPath -ErrorAction Stop
$native=Get-Item -LiteralPath $NativeExe -ErrorAction Stop
$actual=(Get-FileHash -LiteralPath $rom.FullName -Algorithm SHA256).Hash.ToLowerInvariant()
if($actual -ne $ExpectedSHA256.ToLowerInvariant()){throw 'ROM hash mismatch. No launcher created.'}
$compiler=Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
if(-not(Test-Path -LiteralPath $compiler)){throw "Missing .NET Framework C# compiler: $compiler"}
$outDir=Split-Path -Parent $OutputExe
New-Item -ItemType Directory -Force -Path $outDir|Out-Null
$settingsExe=Join-Path $outDir 'DisplaySettings.exe'
foreach($f in @($OutputExe,$settingsExe)) {if(Test-Path -LiteralPath $f){throw "Refusing to overwrite: $f"}}
$source=Join-Path $outDir 'HarikiriLauncher.cs'
$nativeName=$native.Name
# Embed only in the game launcher; the Settings executable is ROM-free.
$cs=@'
using System;
using System.IO;
using System.Reflection;
using System.Diagnostics;
using System.Windows.Forms;
using System.Drawing;
using System.Threading;
using System.Runtime.InteropServices;
class HarikiriLauncher {
 const string GameTitle="__TITLE__";
 const string NativeName="__NATIVE__";
const string LauncherName="__LAUNCHER__"; // HARIKIRI_LAUNCHERNAME_REPAIR_V2
 static string Home {get{return Path.GetDirectoryName(Assembly.GetExecutingAssembly().Location);}}
 static string Prefs {get{return Path.Combine(Home,"launcher-settings.ini");}}
 [DllImport("user32.dll",CharSet=CharSet.Unicode)] static extern bool SetWindowText(IntPtr h,string text);
 [DllImport("user32.dll")] static extern bool SetForegroundWindow(IntPtr h);
 [DllImport("user32.dll",SetLastError=true)] static extern bool AllowSetForegroundWindow(uint pid); // HARIKIRI_FOREGROUND_HANDOFF_V1
[DllImport("user32.dll")] static extern bool ShowWindowAsync(IntPtr h,int command);
[DllImport("user32.dll")] static extern bool BringWindowToTop(IntPtr h);
 static string Read(string key,string fallback){
  if(!File.Exists(Prefs))return fallback;
  foreach(string line in File.ReadAllLines(Prefs)){
   int n=line.IndexOf('=');if(n<0)continue;
   if(line.Substring(0,n).Trim().Equals(key,StringComparison.OrdinalIgnoreCase))return line.Substring(n+1).Trim();
  }
  return fallback;
 }
 static void WriteConfig(string section,string key,string value){
  string file=Path.Combine(Home,"runtime","config.ini"); // HARIKIRI_SETTINGS_RUNTIME_PATH_V1
  if(!File.Exists(file))File.WriteAllLines(file,new[]{"[Display]","Fullscreen = 0","WindowScale = 3","[Launcher]","SkipLauncher = 1"});
  string[] lines=File.ReadAllLines(file);bool inside=false,found=false;
  for(int i=0;i<lines.Length;i++){
   string line=lines[i].Trim();
   if(line.StartsWith("[") && line.EndsWith("]")){
    inside=line.Substring(1,line.Length-2).Equals(section,StringComparison.OrdinalIgnoreCase);continue;
   }
   if(!inside || line.StartsWith("#") || line.StartsWith(";"))continue;
   int n=line.IndexOf('=');if(n<0)continue;
   if(line.Substring(0,n).Trim().Equals(key,StringComparison.OrdinalIgnoreCase)){
    lines[i]=key+" = "+value;found=true;
   }
  }
  if(!found)throw new Exception("Native setting missing: ["+section+"] "+key);
  File.WriteAllLines(file,lines);
 }
 static void Save(string mode,int scale){
  // Validate all keys before modifying the file. Preserve a backup on first edit.
  string config=Path.Combine(Home,"runtime","config.ini");
  if(!File.Exists(config))File.WriteAllLines(config,new[]{"[Display]","Fullscreen = 0","WindowScale = 3","[Launcher]","SkipLauncher = 1"});
  string original=File.ReadAllText(config);
  if(!original.Contains("[Display]") || !original.Contains("[Launcher]"))throw new Exception("Unexpected native config layout.");
  string backup=config+".before-harikiri-settings.bak";
  if(!File.Exists(backup))File.Copy(config,backup);
  try{
   WriteConfig("Display","Fullscreen",mode=="fullscreen"?"2":(mode=="borderless"?"1":"0"));
   WriteConfig("Display","WindowScale",scale.ToString());
   WriteConfig("Launcher","SkipLauncher","1");
   File.WriteAllLines(Prefs,new[]{"mode="+mode,"scale="+scale});
  }catch{File.WriteAllText(config,original);throw;}
 }
 static bool ShowSettings(){
  using(Form f=new Form()){
   f.Text=GameTitle+" - Display Settings";f.ClientSize=new Size(490,260);
   f.FormBorderStyle=FormBorderStyle.FixedDialog;f.MaximizeBox=false;f.StartPosition=FormStartPosition.CenterScreen;
   f.BackColor=Color.FromArgb(13,27,42);f.ForeColor=Color.FromArgb(244,241,234);
   Label heading=new Label(){Text="Display mode",Left=20,Top=15,Width=445,Height=32,Font=new Font("Segoe UI",14,FontStyle.Bold)};
   RadioButton full=new RadioButton(){Text="Fullscreen",Left=22,Top=55,Width=440};
   RadioButton borderless=new RadioButton(){Text="Borderless",Left=22,Top=87,Width=440};
   RadioButton windowed=new RadioButton(){Text="Windowed",Left=22,Top=119,Width=125};
   GroupBox scales=new GroupBox(){Text="Window scale",Left=164,Top=108,Width=305,Height=51,ForeColor=f.ForeColor};
   RadioButton two=new RadioButton(){Text="2x",Left=14,Top=20,Width=78};
   RadioButton three=new RadioButton(){Text="3x",Left=112,Top=20,Width=78};
   RadioButton four=new RadioButton(){Text="4x",Left=210,Top=20,Width=78};
   scales.Controls.AddRange(new Control[]{two,three,four});
   string oldMode=Read("mode","windowed");
   full.Checked=oldMode=="fullscreen";borderless.Checked=oldMode=="borderless";windowed.Checked=oldMode=="windowed";
   if(!full.Checked && !borderless.Checked && !windowed.Checked)windowed.Checked=true;
   int scale; if(!int.TryParse(Read("scale","3"),out scale))scale=3;
   two.Checked=scale==2;four.Checked=scale==4;three.Checked=!two.Checked && !four.Checked;
   Action refresh=()=>{scales.Enabled=windowed.Checked;};
   full.CheckedChanged+=(o,e)=>refresh();borderless.CheckedChanged+=(o,e)=>refresh();windowed.CheckedChanged+=(o,e)=>refresh();refresh();
   Label help=new Label(){Text="Esc: in-game menu   |   F11: fullscreen toggle",Left=22,Top=177,Width=445,Height=24};
   Button start=new Button(){Text="Save & Start Game",Left=22,Top=211,Width=214,Height=34,DialogResult=DialogResult.OK};
   Button cancel=new Button(){Text="Cancel",Left=256,Top=211,Width=213,Height=34,DialogResult=DialogResult.Cancel};
   f.Controls.AddRange(new Control[]{heading,full,borderless,windowed,scales,help,start,cancel});
   f.AcceptButton=start;f.CancelButton=cancel;
   if(f.ShowDialog()!=DialogResult.OK)return false;
   string mode=full.Checked?"fullscreen":(borderless.Checked?"borderless":"windowed");
   int selectedScale=two.Checked?2:(four.Checked?4:3);
   Save(mode,selectedScale);
   return true;
  }
 }
#if SETTINGS_APP
 [STAThread] static int Main(){
  Application.EnableVisualStyles();
  try{
   if(!ShowSettings())return 0;
   // Settings delegates once to the normal launcher. It NEVER starts the native game directly.
   string launcher=Path.Combine(Home,LauncherName);
   if(!File.Exists(launcher))throw new Exception(LauncherName+" not found.");
   ProcessStartInfo psi=new ProcessStartInfo(launcher){WorkingDirectory=Home,UseShellExecute=true};
   using(Process child=Process.Start(psi)){
 if(child==null)throw new Exception("Game launcher did not start.");
 // Grant permission only to the specific launcher process, before Settings exits.
 bool granted=AllowSetForegroundWindow((uint)child.Id);
 // No repeated activation and no global ASFW_ANY grant.
}
   return 0;
  }catch(Exception ex){MessageBox.Show(ex.Message,"Harikiri Settings",MessageBoxButtons.OK,MessageBoxIcon.Error);return 1;}
 }
#else
 static int Main(){
  string temporary=null;
  // Per-game mutex: exactly one launcher/native child at a time.
  string mutexName="Local\\HarikiriSaisei_"+GameTitle.Replace(' ','_').Replace('\\','_');
  bool created;
  using(Mutex mutex=new Mutex(true,mutexName,out created)){
   if(!created){MessageBox.Show(GameTitle+" is already running.","Harikiri Saisei");return 0;}
   try{
    string native=Path.Combine(Home,"runtime",NativeName);
    if(!File.Exists(native))throw new Exception("Native game executable missing.");
    string tempDir=Path.Combine(Path.GetTempPath(),"HarikiriSaisei",Guid.NewGuid().ToString("N"));
    Directory.CreateDirectory(tempDir);temporary=Path.Combine(tempDir,"game.nes");
    using(Stream input=Assembly.GetExecutingAssembly().GetManifestResourceStream("HarikiriCartridge")){
     if(input==null)throw new Exception("Embedded cartridge missing.");
     using(FileStream output=File.Create(temporary)){input.CopyTo(output);}
    }
    ProcessStartInfo psi=new ProcessStartInfo(native);
    psi.Arguments="\""+temporary+"\"";psi.WorkingDirectory=Home;psi.UseShellExecute=false;psi.CreateNoWindow=true;
    psi.EnvironmentVariables["NESRECOMP_NO_LAUNCHER"]="1"; // HARIKIRI_TITLE_ENV_V1
     psi.EnvironmentVariables["HARIKIRI_GAME_TITLE"]=GameTitle;
    using(Process child=Process.Start(psi)){
     if(child==null)throw new Exception("Native game did not start.");
// Pass foreground eligibility to the native process before its SDL window appears.
bool runtimeGranted=AllowSetForegroundWindow((uint)child.Id);
     for(int i=0;i<100 && !child.HasExited;i++){
      child.Refresh();IntPtr h=child.MainWindowHandle;
      if(h!=IntPtr.Zero){SetWindowText(h,GameTitle);ShowWindowAsync(h,9);BringWindowToTop(h);SetForegroundWindow(h); /* HARIKIRI_FOCUS_ONCE_V1 */break;}
      Thread.Sleep(100);
     }
     child.WaitForExit();return child.ExitCode;
    }
   }catch(Exception ex){MessageBox.Show(ex.Message,GameTitle+" - Launch Error",MessageBoxButtons.OK,MessageBoxIcon.Error);return 1;}
   finally{if(temporary!=null){try{File.Delete(temporary);}catch{}try{Directory.Delete(Path.GetDirectoryName(temporary));}catch{}}}
  }
 }
#endif
}
'@
$cs=$cs.Replace('__NATIVE__',$nativeName).Replace('__LAUNCHER__',([IO.Path]::GetFileName($OutputExe))).Replace('__TITLE__',$GameTitle.Replace('\','\\').Replace('"','\"'))
[IO.File]::WriteAllText($source,$cs,[Text.UTF8Encoding]::new($true))
function Compile([string]$destination,[bool]$settings){
 $args='/nologo /target:winexe /platform:x64 /out:"'+$destination+'" /reference:System.Windows.Forms.dll /reference:System.Drawing.dll '
 if($settings){$args+='/define:SETTINGS_APP '}
 else{$args+='/resource:"'+$rom.FullName+'",HarikiriCartridge '}
 $args+='"'+$source+'"'
 $psi=New-Object Diagnostics.ProcessStartInfo
 $psi.FileName=$compiler;$psi.Arguments=$args;$psi.UseShellExecute=$false;$psi.CreateNoWindow=$true
 $psi.RedirectStandardOutput=$true;$psi.RedirectStandardError=$true
 $p=[Diagnostics.Process]::Start($psi)
 $stdout=$p.StandardOutput.ReadToEnd();$stderr=$p.StandardError.ReadToEnd();$p.WaitForExit()
 $code=$p.ExitCode;$p.Dispose()
 if($code -ne 0 -or -not(Test-Path -LiteralPath $destination)){throw "C# compilation failed ($code): $stdout $stderr"}
}
try{
 Compile $OutputExe $false
 Compile $settingsExe $true
} catch {
 # Do not leave half of the two-executable pair behind.
 foreach($f in @($OutputExe,$settingsExe)){if(Test-Path -LiteralPath $f){Remove-Item -LiteralPath $f -Force}}
 throw
} finally {if(Test-Path -LiteralPath $source){Remove-Item -LiteralPath $source -Force}}
Write-Host 'Created Koushien.exe and DisplaySettings.exe (separate responsibilities).'
