using System;
using System.IO;
using System.IO.Compression;
using System.Reflection;
using System.Text;
public static class Engine {
 public static string Suggest(string parent,Game g){
  string path=Path.GetFullPath(parent);
  while(path.Length>Path.GetPathRoot(path).Length && path.EndsWith(Path.DirectorySeparatorChar.ToString()))path=path.Substring(0,path.Length-1);
  if(Path.GetFileName(path).Equals(g.Folder,StringComparison.OrdinalIgnoreCase))return path;
  return Path.Combine(path,g.Folder);
 }
 public static void Unpack(Game game,string stage){
  using(var data=Assembly.GetExecutingAssembly().GetManifestResourceStream("Payload"))
  using(var z=new ZipArchive(data,ZipArchiveMode.Read)){
   string root=Path.GetFullPath(stage)+Path.DirectorySeparatorChar;
   foreach(var e in z.Entries){
    string name=e.FullName.Replace('\\','/');
    if(!name.StartsWith("common/",StringComparison.Ordinal)&&!name.StartsWith(game.Id+"/",StringComparison.Ordinal))continue;
    string leaf=name.Substring(name.IndexOf('/')+1);
    if(leaf.EndsWith("/"))continue;
    string output=Path.GetFullPath(Path.Combine(stage,leaf));
    if(leaf.Contains(":")||leaf.Contains("..")||!output.StartsWith(root,StringComparison.OrdinalIgnoreCase))throw new InvalidDataException("Unsafe archive path.");
    Directory.CreateDirectory(Path.GetDirectoryName(output));
    using(var input=e.Open())using(var file=File.Open(output,FileMode.CreateNew,FileAccess.Write))input.CopyTo(file);
   }
  }
  if(Game.Digest(Path.Combine(stage,"runtime","runtime.exe"))!=game.Runtime)throw new InvalidDataException("Runtime verification failed.");
  string launcher=Path.Combine(stage,"DisplaySettings.exe");
  File.Copy(launcher,Path.Combine(stage,game.Launcher));
  foreach(string item in new[]{"runtime/SDL2.dll","runtime/config.ini","runtime/assets/fonts/LatoLatin-Regular.ttf","installation.json","Notices.txt"})
    if(!File.Exists(Path.Combine(stage,item)))throw new InvalidDataException("Missing "+item);
 }
 public static void Install(Game game,string rom,string folder){
  if(game==null || Game.Identify(rom)!=game)throw new InvalidDataException("Select the matching ROM again.");
  if(string.IsNullOrWhiteSpace(folder)||!Path.IsPathRooted(folder)||folder.Trim().Length<4 || (folder[1]==':' && folder[2]!=Path.DirectorySeparatorChar))throw new IOException("Choose a full game folder path.");
  string target=Path.GetFullPath(folder.Trim()).TrimEnd(Path.DirectorySeparatorChar,Path.AltDirectorySeparatorChar);
  if(target.Length>170)throw new IOException("Choose a shorter destination for game files and saves.");
  string parent=Path.GetDirectoryName(target);
  if(string.IsNullOrEmpty(parent)||File.Exists(target)||Directory.Exists(target))throw new IOException("Choose a new folder. Existing folders are left untouched.");
  Directory.CreateDirectory(parent);
  string stage=Path.Combine(parent,".hs-"+Guid.NewGuid().ToString("N"));
  Directory.CreateDirectory(stage);
  try{
   Unpack(game,stage);
   string privateDir=Path.Combine(stage,"runtime","cartridge");
   Directory.CreateDirectory(privateDir);
   string copy=Path.Combine(privateDir,"game.nes");
   File.Copy(rom,copy);
   if(Game.Digest(copy)!=game.Rom)throw new InvalidDataException("The cartridge changed during installation.");
   Directory.Move(stage,target);
  }finally{if(Directory.Exists(stage))try{Directory.Delete(stage,true);}catch{}}
 }
}
