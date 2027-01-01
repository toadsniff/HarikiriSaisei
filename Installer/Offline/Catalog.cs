using System;
using System.IO;
using System.Security.Cryptography;
public class Game {
 public readonly string Id,Title,Launcher,Rom,Runtime;
 public Game(string id,string title,string exe,string rom,string runtime){Id=id;Title=title;Launcher=exe;Rom=rom;Runtime=runtime;}
 public string Folder {get{return Title.Replace(":","");}}
 public static string Hash(Stream stream){using(var h=SHA256.Create())return BitConverter.ToString(h.ComputeHash(stream)).Replace("-","").ToLowerInvariant();}
 public static string Digest(string path){using(var s=File.OpenRead(path))return Hash(s);}
 public static readonly Game[] All={
new Game("stadium","Kyuukyoku Harikiri Stadium","HarikiriStadium.exe","4a7025085629a62c4efea7a5e7985deaabc1e8df339fb6f65f8cd291b4105fa8","6b751394be116d32606805f46b5c3d357181a91cbe78864153f94acbd22b6869"),
new Game("stadium88","Kyuukyoku Harikiri Stadium '88","HarikiriStadium88.exe","b7a5aeebc5efeda3d18ef9b33c7ec7ce0303233c2a494dc6ef42ad66720413a6","a727dfd10a9643e18e51a893fd450522850b881650db87b0e2feb3a309826a0b"),
new Game("heisei","Kyuukyoku Harikiri Stadium: Heisei Gannen Ban","HarikiriHeisei.exe","f6db54cc000dda70ab06c0153b3e957d89ea641e49d8e0b0cb0c7658af0f3da7","014ffd3231ab0ce37a82c4ba0004920f09855b340523f5bc0c956c24ca8689e6"),
new Game("stadium3","Kyuukyoku Harikiri Stadium 3","HarikiriStadium3.exe","7d53ac6205f43e1f9060a3d0025193648a5890395059e4d764d6df3c1efd8856","b866b885aa39314805e62fb15c76e007a1fffe43e40c1c8ea1af81bd3783254e"),
new Game("koushien","Kyuukyoku Harikiri Koushien","Koushien.exe","fa8d4c5f4a9064851ad1526427d32a0c709a6df57011e9317d2a582d1fa7d761","81ac76d6e02ac23e6d668a03087cce1fe098ec9fae61fcbd11b4001b40ad9632")};
 public static Game Identify(string path){
  if(new FileInfo(path).Length>16777216)throw new InvalidDataException("Choose a supported .nes cartridge file.");
  string digest=Digest(path);
  foreach(Game g in All)if(g.Rom==digest)return g;
  throw new InvalidDataException("This file does not match one of the five supported ROM revisions. Choose an unmodified .nes file.");
 }
}
