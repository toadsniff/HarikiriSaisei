# Harikiri Saisei ROM-independent launch bridge for PERSONAL installations.
# Embeds the user's verified ROM into a Windows GUI launcher. No external ROM path
# is required after installation. This is not a native ROM-free engine patch.
# Run from HarikiriSaisei root:
# powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Scripts\Make-HarikiriPortable.ps1
param([string]$InstallDir='C:\Games\Kyuukyoku Harikiri Stadium', [string]$RomPath='', [switch]$All)
$ErrorActionPreference='Stop'
$project=(Get-Location).Path
if((Split-Path $project -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei project root.'}
$catalog=Get-Content -LiteralPath (Join-Path $project 'Installer\games.json') -Raw | ConvertFrom-Json
$compiler=Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
if(-not(Test-Path $compiler)){throw "C# compiler unavailable: $compiler"}
$stageRoot=Join-Path $project '_local_builds\portable-launchers'
New-Item -ItemType Directory -Force -Path $stageRoot | Out-Null
$targets=if($All){@(Get-ChildItem -LiteralPath (Join-Path $env:SystemDrive 'Games') -Directory | Where-Object { $_.Name -like 'Kyuukyoku Harikiri*' })}else{@(Get-Item -LiteralPath $InstallDir -ErrorAction Stop)}
foreach($target in $targets){
 $gameExe=@(Get-ChildItem -LiteralPath $target.FullName -File -Filter 'harikiri_*.exe')
 if($gameExe.Count -ne 1){Write-Warning "Skip $($target.FullName): expected one game exe";continue}
 $id=$gameExe[0].BaseName.Substring('harikiri_'.Length)
 $entry=@($catalog | Where-Object { [string]$_.id -eq $id })
 if($entry.Count -ne 1){Write-Warning "Skip ${id}: not in catalog";continue}
 $expected=([string]$entry[0].sha256).ToLowerInvariant()
 $candidates=if($RomPath){@(Get-Item -LiteralPath $RomPath -ErrorAction Stop)}else{@(Get-ChildItem -LiteralPath (Join-Path $project 'roms') -File -Filter '*.nes')}
 $verified=@($candidates | Where-Object {(Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256).Hash.ToLowerInvariant() -eq $expected})
 if($verified.Count -ne 1){Write-Warning "Skip ${id}: expected one ROM matching $expected, found $($verified.Count)";continue}
 $rom=$verified[0]
 $output=Join-Path $target.FullName 'Start-Harikiri.exe'
 if(Test-Path -LiteralPath $output){Write-Warning "Skip ${id}: existing launcher not overwritten: $output";continue}
 $work=Join-Path $stageRoot ($id+'-'+[guid]::NewGuid().ToString('N'))
 New-Item -ItemType Directory -Path $work -Force | Out-Null
 $source=Join-Path $work 'Launcher.cs'
 $tempExe=Join-Path $work 'Start-Harikiri.exe'
 $nativeName=$gameExe[0].Name
 $romName=$rom.Name
 $sourceText=@'
using System;
using System.IO;
using System.Reflection;
using System.Diagnostics;
using System.Windows.Forms;
class Launcher {
 [STAThread] static int Main(){
  string temporary=null;
  try {
   string home=Path.GetDirectoryName(Assembly.GetExecutingAssembly().Location);
   string native=Path.Combine(home,"__NATIVE__");
   if(!File.Exists(native))throw new Exception("Game executable is missing: "+native);
   string tempDir=Path.Combine(Path.GetTempPath(),"HarikiriSaisei",Guid.NewGuid().ToString("N"));
   Directory.CreateDirectory(tempDir);
   temporary=Path.Combine(tempDir,"__ROMNAME__");
   using(Stream input=Assembly.GetExecutingAssembly().GetManifestResourceStream("HarikiriCartridge")){
    if(input==null)throw new Exception("Embedded cartridge resource missing.");
    using(FileStream output=File.Create(temporary)){input.CopyTo(output);}
   }
   ProcessStartInfo info=new ProcessStartInfo(native);
   info.Arguments="\""+temporary.Replace("\"","\\\"")+"\"";
   info.WorkingDirectory=home;
   info.UseShellExecute=false;
   using(Process child=Process.Start(info)){
    if(child==null)throw new Exception("Unable to launch game.");
    child.WaitForExit();
    return child.ExitCode;
   }
  }catch(Exception ex){MessageBox.Show(ex.Message,"Harikiri Saisei - Launch Error",MessageBoxButtons.OK,MessageBoxIcon.Error);return 1;}
  finally {
   if(temporary!=null){try{File.Delete(temporary);}catch{}try{Directory.Delete(Path.GetDirectoryName(temporary));}catch{}}
  }
 }
}
'@
 $sourceText=$sourceText.Replace('__NATIVE__',$nativeName).Replace('__ROMNAME__',$romName)
 [IO.File]::WriteAllText($source,$sourceText,[Text.UTF8Encoding]::new($true))
 $resourceArg='/resource:"'+$rom.FullName+'",HarikiriCartridge'
 # csc command-line arguments may contain spaces; launch using ProcessStartInfo.
 $psi=New-Object Diagnostics.ProcessStartInfo
 $psi.FileName=$compiler
 $psi.Arguments='/nologo /target:winexe /platform:x64 /out:"'+$tempExe+'" /reference:System.Windows.Forms.dll '+$resourceArg+' "'+$source+'"'
 $psi.UseShellExecute=$false;$psi.RedirectStandardOutput=$true;$psi.RedirectStandardError=$true;$psi.CreateNoWindow=$true
 $p=[Diagnostics.Process]::Start($psi)
 $stdout=$p.StandardOutput.ReadToEnd();$stderr=$p.StandardError.ReadToEnd();$p.WaitForExit()
 if($p.ExitCode -ne 0 -or -not(Test-Path $tempExe)){throw "Launcher compilation failed: $stdout $stderr"}
 Copy-Item -LiteralPath $tempExe -Destination $output -ErrorAction Stop
 $hash=(Get-FileHash -LiteralPath $output -Algorithm SHA256).Hash.ToLowerInvariant()
 Write-Host "READY: $id - $output"
 Write-Host "SHA256: $hash"
 Write-Host 'Launch Start-Harikiri.exe; the original ROM path is not needed.'
}
Write-Host 'This bridge embeds user-provided ROM data. Do not publish generated launchers.'
