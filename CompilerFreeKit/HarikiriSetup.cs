// Harikiri Saisei compiler-free Windows preview. ROMs are never included in the public payload.
// Build with Windows .NET Framework 4.x csc.exe. No network or administrative access.
using System;
using System.IO;
using System.Linq;
using System.Text;
using System.Security.Cryptography;
using System.Diagnostics;
using System.Windows.Forms;
using System.Collections.Generic;
using System.Web.Script.Serialization;

public class GameInfo { public string id {get;set;} public string title {get;set;} public string sha256 {get;set;} }
public class LauncherConfig { public string gameId {get;set;} public string romSHA256 {get;set;} public string runtime {get;set;} }
internal static class App {
 static string Root { get { return AppDomain.CurrentDomain.BaseDirectory; } }
 static string Hash(string path) { using(var s=File.OpenRead(path)) using(var h=SHA256.Create()) return BitConverter.ToString(h.ComputeHash(s)).Replace("-", "").ToLowerInvariant(); }
 static void Error(string text) { MessageBox.Show(text,"Harikiri Saisei",MessageBoxButtons.OK,MessageBoxIcon.Error); }
 [STAThread] static int Main(string[] args) {
  Application.EnableVisualStyles();
  try {
#if LAUNCHER
   string configPath=Path.Combine(Root,"launcher.json");
   if(!File.Exists(configPath)){Error("Missing launcher.json. Reinstall the game.");return 2;}
   var config=new JavaScriptSerializer().Deserialize<LauncherConfig>(File.ReadAllText(configPath));
   if(config==null || string.IsNullOrEmpty(config.gameId) || string.IsNullOrEmpty(config.romSHA256))throw new Exception("Invalid launcher configuration.");
   string rom=Path.Combine(Root,"user-rom.nes");
   string runtime=Path.Combine(Root,"Runtime","cyc_window.exe");
   if(!File.Exists(rom)||!File.Exists(runtime)){Error("The game ROM or runtime is missing.");return 2;}
   if(!Hash(rom).Equals(config.romSHA256,StringComparison.OrdinalIgnoreCase)){Error("Installed ROM hash mismatch. Reinstall from a verified ROM.");return 3;}
   var p=new ProcessStartInfo(runtime,"\""+rom+"\"");
   p.WorkingDirectory=Path.GetDirectoryName(runtime);p.UseShellExecute=false;
   p.EnvironmentVariables["NESRECOMP_NO_LAUNCHER"]="1";
   using(var child=Process.Start(p)){if(child==null)throw new Exception("Unable to start game.");child.WaitForExit();return child.ExitCode;}
#else
   string catalogPath=Path.Combine(Root,"games.json");
   string payload=Path.Combine(Root,"Runtime");
   if(!File.Exists(catalogPath)||!Directory.Exists(payload)){Error("Extract the entire ZIP before running Setup.exe.");return 2;}
   var games=new JavaScriptSerializer().Deserialize<List<GameInfo>>(File.ReadAllText(catalogPath));
   if(games==null||games.Count!=5)throw new Exception("Game catalog must contain five entries.");
   using(var romDlg=new OpenFileDialog()){
    romDlg.Title="Select your legally obtained Famicom ROM";romDlg.Filter="NES ROM (*.nes)|*.nes";
    if(romDlg.ShowDialog()!=DialogResult.OK)return 0;
    string hash=Hash(romDlg.FileName);
    var matches=games.Where(g=>!string.IsNullOrEmpty(g.sha256)&&g.sha256.Equals(hash,StringComparison.OrdinalIgnoreCase)).ToList();
    if(matches.Count!=1){Error("Unknown ROM revision. Installation stopped. SHA-256: "+hash);return 3;}
    var game=matches[0];
    if(MessageBox.Show("Verified: "+game.title+"\n\nInstall a generic Windows runtime using this ROM?\nNo compilation required.","Harikiri Saisei",MessageBoxButtons.OKCancel,MessageBoxIcon.Information)!=DialogResult.OK)return 0;
    using(var destDlg=new FolderBrowserDialog()){
     destDlg.Description="Choose an empty installation folder (existing saves will not be overwritten)";
     if(destDlg.ShowDialog()!=DialogResult.OK)return 0;
     string target=Path.Combine(destDlg.SelectedPath,"Harikiri Saisei - "+game.id);
     if(Directory.Exists(target)&&Directory.EnumerateFileSystemEntries(target).Any()){Error("Destination is not empty. Choose another location to preserve existing files: "+target);return 4;}
     string runtimeExe=Path.Combine(payload,"cyc_window.exe");
     string launcherTemplate=Path.Combine(payload,"LauncherTemplate.dat");
     if(!File.Exists(runtimeExe)||!File.Exists(launcherTemplate))throw new Exception("Runtime or launcher template missing.");
     string runtimeTarget=Path.Combine(target,"Runtime");
     Directory.CreateDirectory(runtimeTarget);
     foreach(string file in Directory.GetFiles(payload)){
      string name=Path.GetFileName(file);
      if(name.Equals("LauncherTemplate.dat",StringComparison.OrdinalIgnoreCase))continue;
      if(!name.Equals("cyc_window.exe",StringComparison.OrdinalIgnoreCase) && !name.EndsWith(".dll",StringComparison.OrdinalIgnoreCase))continue;
      File.Copy(file,Path.Combine(runtimeTarget,name),false);
     }
     string safeTitle=new string(game.title.Select(ch=>Path.GetInvalidFileNameChars().Contains(ch)?'_':ch).ToArray());
     string namedLauncher=Path.Combine(target,safeTitle+".exe");
     File.Copy(launcherTemplate,namedLauncher,false);
     File.WriteAllText(Path.Combine(target,"launcher.json"),new JavaScriptSerializer().Serialize(new LauncherConfig {gameId=game.id,romSHA256=hash,runtime="Runtime/cyc_window.exe"}),Encoding.UTF8);
     File.Copy(romDlg.FileName,Path.Combine(target,"user-rom.nes"),false);
     if(Hash(Path.Combine(target,"user-rom.nes"))!=hash)throw new Exception("Copied ROM hash mismatch; do not launch.");
     File.WriteAllText(Path.Combine(target,"installation.json"),new JavaScriptSerializer().Serialize(new {gameId=game.id, title=game.title,romSHA256=hash, runtime="cyc_window.exe",runtimeSHA256=Hash(Path.Combine(runtimeTarget,"cyc_window.exe")),dateUtc=DateTime.UtcNow.ToString("o")}),Encoding.UTF8);
     var response=MessageBox.Show("Installed: "+game.title+"\n\nLaunch now?", "Harikiri Saisei",MessageBoxButtons.YesNo,MessageBoxIcon.Information);
     if(response==DialogResult.Yes)Process.Start(new ProcessStartInfo(namedLauncher){WorkingDirectory=target,UseShellExecute=true});
     return 0;
    }
   }
#endif
  }catch(Exception ex){Error(ex.Message);return 1;}
 }
}
