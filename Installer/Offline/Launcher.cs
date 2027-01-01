using System;
using System.IO;
using System.Diagnostics;
using System.Reflection;
using System.Windows.Forms;
using System.Drawing;
using System.Runtime.InteropServices;
using System.Threading;
class HarikiriLauncher {
 static Game current; static string GameTitle {get{return current==null?"Harikiri Saisei":current.Title;}}
 const string NativeExe="runtime\\runtime.exe";
 const int GWL_STYLE=-16, WS_CAPTION=0x00C00000, WS_THICKFRAME=0x00040000;
 const uint SWP_FRAMECHANGED=0x0020, SWP_SHOWWINDOW=0x0040;
 [DllImport("user32.dll",CharSet=CharSet.Unicode)] static extern IntPtr SendMessageTimeout(IntPtr h,uint msg,IntPtr w,string text,uint flags,uint timeout,out UIntPtr result);
 [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h,out uint processId);
 static string LauncherName {get{return current.Launcher;}}
 static ProcessStartInfo LauncherInfo(){
  string target=Path.Combine(Home,LauncherName);
  if(!File.Exists(target))throw new FileNotFoundException("Game launcher missing: "+target);
  return new ProcessStartInfo(target){UseShellExecute=false,WorkingDirectory=Home};
 }
   [DllImport("user32.dll")] static extern bool AllowSetForegroundWindow(int processId);
   [DllImport("user32.dll")] static extern bool SetForegroundWindow(IntPtr h);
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
   f.Text=GameTitle+" - Display Settings";f.ClientSize=new Size(460,300);
   f.FormBorderStyle=FormBorderStyle.FixedDialog;f.MaximizeBox=false;f.StartPosition=FormStartPosition.CenterScreen;
   f.BackColor=Color.FromArgb(13,27,42);f.ForeColor=Color.FromArgb(244,241,234);
   Label heading=new Label(){Text="Display mode",Left=20,Top=15,Width=420,Height=35,Font=new Font("Segoe UI",14,FontStyle.Bold)};
   RadioButton full=new RadioButton(){Text="Fullscreen",Left=22,Top=59,Width=400,Checked=true};
   RadioButton borderless=new RadioButton(){Text="Borderless window (fills desktop)",Left=22,Top=87,Width=400};
   RadioButton windowed=new RadioButton(){Text="Windowed",Left=22,Top=115,Width=110};
   Panel scalePanel=new Panel(){Left=140,Top=111,Width=290,Height=30};
   RadioButton w2=new RadioButton(){Text="2x",Left=0,Top=4,Width=64};
   RadioButton w4=new RadioButton(){Text="4x",Left=70,Top=4,Width=64,Checked=true};
   RadioButton w6=new RadioButton(){Text="6x",Left=140,Top=4,Width=64};
   RadioButton w8=new RadioButton(){Text="8x",Left=210,Top=4,Width=64};
   string saved=Mode();
   if(saved=="borderless")borderless.Checked=true;
   if(saved.StartsWith("window")){
    windowed.Checked=true;
    if(saved=="window2")w2.Checked=true;
    if(saved=="window6")w6.Checked=true;
    if(saved=="window8")w8.Checked=true;
   }
   scalePanel.Controls.AddRange(new Control[]{w2,w4,w6,w8});
   w2.CheckedChanged+=(s,e)=>{if(w2.Checked)windowed.Checked=true;};
   w4.CheckedChanged+=(s,e)=>{if(w4.Checked)windowed.Checked=true;};
   w6.CheckedChanged+=(s,e)=>{if(w6.Checked)windowed.Checked=true;};
   w8.CheckedChanged+=(s,e)=>{if(w8.Checked)windowed.Checked=true;};
   Label help=new Label(){Text="Press Esc for the in-game settings menu.",Left=22,Top=158,Width=415,Height=25};
   bool remember=!HasConfigured || Remember();
   Button go=new Button(){Text="Start game",Left=20,Top=248,Width=190,Height=30,DialogResult=DialogResult.OK};
   Button cancel=new Button(){Text="Cancel",Left=230,Top=248,Width=190,Height=30,DialogResult=DialogResult.Cancel};
   f.Controls.AddRange(new Control[]{heading,full,borderless,windowed,scalePanel,help,go,cancel});
   f.AcceptButton=go;f.CancelButton=cancel;
   if(f.ShowDialog()!=DialogResult.OK)return false;
   File.WriteAllText(Preferences,"mode="+(borderless.Checked?"borderless":windowed.Checked?(w2.Checked?"window2":w6.Checked?"window6":w8.Checked?"window8":"window4"):"fullscreen")+Environment.NewLine+"remember="+(remember?"1":"0")+Environment.NewLine);
   return true;
  }
 }
 static void SetNativeOption(string section,string key,string value){
  string file=Path.Combine(Home,"runtime","config.ini");
  if(!File.Exists(file))throw new FileNotFoundException("Required runtime configuration missing or inaccessible: "+file,file);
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

  try{
   string romFile=Path.Combine(Home,"runtime","cartridge","game.nes");
   current=Game.Identify(romFile);
   if(Game.Digest(Path.Combine(Home,NativeExe))!=current.Runtime)throw new Exception("The runtime does not match the cartridge. Install into a new folder.");
   if(Path.GetFileName(Assembly.GetExecutingAssembly().Location).Equals("DisplaySettings.exe",StringComparison.OrdinalIgnoreCase)){
   ProcessStartInfo launch=LauncherInfo();
   if(!Setup())return 0;
   using(Process started=Process.Start(launch)){
    if(started==null)throw new Exception("Could not start "+LauncherName);
   }
   return 0;
   }
   // The game launcher never shows the First Launch dialog. DisplaySettings remains a separate application.

   string mode=Mode();

   SetNativeOption("Launcher","SkipLauncher","1");
   SetNativeOption("Display","Fullscreen",mode=="fullscreen"?"2":mode=="borderless"?"1":"0");
     if(mode.StartsWith("window"))SetNativeOption("Display","WindowScale",mode.Substring(6));
   string native=Path.Combine(Home,NativeExe);
   if(!File.Exists(native))throw new Exception("Game executable not found: "+native);
   ProcessStartInfo psi=new ProcessStartInfo(native);
     psi.WorkingDirectory=Home; psi.UseShellExecute=false; psi.CreateNoWindow=true; psi.WindowStyle=ProcessWindowStyle.Hidden;
   psi.EnvironmentVariables["HARIKIRI_GAME_TITLE"]=GameTitle;
   psi.Arguments = "\"" + romFile + "\"";
   using(Process child=Process.Start(psi)){
    if(child==null)throw new Exception("Game process did not start.");
      bool foregroundPermission=AllowSetForegroundWindow(child.Id);
    bool focusAttempted=false;
    IntPtr lastWindow=IntPtr.Zero;
    while(!child.WaitForExit(focusAttempted?750:100)){
     try{
      child.Refresh();
      IntPtr h=child.MainWindowHandle;
      uint owner;
      if(h==IntPtr.Zero || GetWindowThreadProcessId(h,out owner)==0 || owner!=(uint)child.Id)continue;
      string caption=child.MainWindowTitle;
      if(h!=lastWindow || caption.Equals("game",StringComparison.OrdinalIgnoreCase) || caption=="game.nes"){
       UIntPtr reply;
       if(caption==GameTitle || (SendMessageTimeout(h,12,IntPtr.Zero,GameTitle,2,200,out reply)!=IntPtr.Zero && reply!=UIntPtr.Zero))lastWindow=h;
      }
      if(!focusAttempted && foregroundPermission)SetForegroundWindow(h);
      focusAttempted=true;
     }catch(InvalidOperationException){if(child.HasExited)break;}
    }
    return child.ExitCode;
   }

  }catch(Exception ex){MessageBox.Show(ex.Message,GameTitle+" - Error",MessageBoxButtons.OK,MessageBoxIcon.Error);return 1;}
 }
}
