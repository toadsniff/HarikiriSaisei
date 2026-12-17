# Harikiri Saisei - isolated Koushien launch-layout prototype
# Windows PowerShell 5.1; run from HarikiriSaisei project root.
# Preview by default; -Stage creates a NEW private copy and compiles a GUI launcher.
# No original installation, ROM, save, source, Git, or security setting is changed.
param([string]$CandidateFolder='', [switch]$Stage)
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei root.'}
if(-not $CandidateFolder){
 $base=Join-Path $root '_local_inventory\koshien-divergence\direct-boot-retests'
 $runs=@(Get-ChildItem -LiteralPath $base -Directory -ErrorAction Stop | Sort-Object LastWriteTime -Descending)
 if(-not $runs.Count){throw 'No direct-boot retest found; provide -CandidateFolder.'}
 $CandidateFolder=Join-Path $runs[0].FullName 'candidate-13FD'
}
$src=(Resolve-Path -LiteralPath $CandidateFolder -ErrorAction Stop).Path
$required=@('Start-Harikiri.exe','harikiri_koushien.exe','Harikiri Settings.exe','installation.json','config.ini','saves\game.sav')
foreach($name in $required){if(-not(Test-Path -LiteralPath (Join-Path $src $name) -PathType Leaf)){throw "Missing: $name"}}
$save=Join-Path $src 'saves\game.sav'
if((Get-Item -LiteralPath $save).Length -ne 5120){throw 'Unexpected save size.'}
$saveHash=(Get-FileHash -LiteralPath $save -Algorithm SHA256 -ErrorAction Stop).Hash
$native=Join-Path $src 'harikiri_koushien.exe'
$nativeHash=(Get-FileHash -LiteralPath $native -Algorithm SHA256 -ErrorAction Stop).Hash
$compiler=Join-Path $env:WINDIR 'Microsoft.NET\Framework\v4.0.30319\csc.exe'
if(-not(Test-Path -LiteralPath $compiler -PathType Leaf)){
 $compiler=Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
}
if(-not(Test-Path -LiteralPath $compiler -PathType Leaf)){throw 'Windows .NET Framework C# compiler not found; no changes.'}
Write-Host "Source: $src"
Write-Host "Candidate save SHA256: $saveHash"
Write-Host "Native SHA256: $nativeHash"
Write-Host 'Plan: entire known-working game under runtime\; root Koushien.exe launches runtime\Start-Harikiri.exe.'
Write-Host 'DisplaySettings.exe is copied to root; a second runtime copy is retained for dependency compatibility.'
Write-Warning 'Prototype preserves two internal EXEs; native and existing launcher behavior are unchanged. Terminal suppression and title changes are NOT proven.'
if(-not $Stage){Write-Host 'PREVIEW ONLY. No files changed.';return}
$base=Join-Path $root '_local_inventory\koshien-divergence\clean-launch-prototype'
New-Item -ItemType Directory -Force -Path $base|Out-Null
$dest=Join-Path $base ('run-'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'-'+[guid]::NewGuid().ToString('N').Substring(0,6))
New-Item -ItemType Directory -Path $dest -ErrorAction Stop|Out-Null
$runtime=Join-Path $dest 'runtime';New-Item -ItemType Directory -Path $runtime -ErrorAction Stop|Out-Null
foreach($item in @(Get-ChildItem -LiteralPath $src -Force -ErrorAction Stop)){
 Copy-Item -LiteralPath $item.FullName -Destination (Join-Path $runtime $item.Name) -Recurse -ErrorAction Stop
}
# Keep settings executable and its original root-level metadata/config context available.
foreach($name in @('Harikiri Settings.exe','installation.json','config.ini')){
 Copy-Item -LiteralPath (Join-Path $src $name) -Destination (Join-Path $dest $name) -ErrorAction Stop
}
Rename-Item -LiteralPath (Join-Path $dest 'Harikiri Settings.exe') -NewName 'DisplaySettings.exe' -ErrorAction Stop
if((Get-FileHash -LiteralPath (Join-Path $runtime 'saves\game.sav') -Algorithm SHA256).Hash -ne $saveHash){throw 'Save hash mismatch.'}
if((Get-FileHash -LiteralPath (Join-Path $runtime 'harikiri_koushien.exe') -Algorithm SHA256).Hash -ne $nativeHash){throw 'Native hash mismatch.'}
$cs=@'
using System;
using System.IO;
using System.Diagnostics;
using System.Windows.Forms;
internal static class KoushienEntry {
 [STAThread] static void Main() {
  try {
   string home=AppDomain.CurrentDomain.BaseDirectory;
   string dir=Path.Combine(home,"runtime");
   string exe=Path.Combine(dir,"Start-Harikiri.exe");
   if(!File.Exists(exe)) throw new FileNotFoundException("Internal launcher missing",exe);
   ProcessStartInfo p=new ProcessStartInfo(exe);
   p.WorkingDirectory=dir;
   p.UseShellExecute=true;
   Process.Start(p);
  } catch(Exception e) { MessageBox.Show(e.Message,"Koushien launch failed",MessageBoxButtons.OK,MessageBoxIcon.Error); }
 }
}
'@
$sourceFile=Join-Path $dest 'KoushienEntry.private.cs'
[IO.File]::WriteAllText($sourceFile,$cs,[Text.UTF8Encoding]::new($false))
$target=Join-Path $dest 'Koushien.exe'
$arguments=@('/nologo','/target:winexe',('/out:"'+$target+'"'),'/reference:System.Windows.Forms.dll',('"'+$sourceFile+'"'))
$psi=New-Object Diagnostics.ProcessStartInfo
$psi.FileName=$compiler;$psi.Arguments=($arguments -join ' ');$psi.WorkingDirectory=$dest;$psi.UseShellExecute=$false;$psi.RedirectStandardOutput=$true;$psi.RedirectStandardError=$true;$psi.CreateNoWindow=$true
$proc=[Diagnostics.Process]::Start($psi)
$stdout=$proc.StandardOutput.ReadToEnd();$stderr=$proc.StandardError.ReadToEnd();$proc.WaitForExit()
if($proc.ExitCode -ne 0 -or -not(Test-Path -LiteralPath $target)){throw "C# GUI launcher compilation failed: $stdout $stderr"}
Remove-Item -LiteralPath $sourceFile -Force
[pscustomobject]@{Status='STAGED_NOT_EXECUTED';Source=$src;Destination=$dest;CandidateSaveSHA256=$saveHash;NativeSHA256=$nativeHash;VisibleLauncher='Koushien.exe';VisibleSettings='DisplaySettings.exe';InternalLauncher='runtime\Start-Harikiri.exe';InternalNative='runtime\harikiri_koushien.exe';Limitations=@('Existing internal launcher remains unchanged.','Console window suppression not yet verified.','DisplaySettings.exe root metadata assumptions need testing.','Installer integration not performed.') }|ConvertTo-Json -Depth 5|Set-Content -LiteralPath (Join-Path $dest 'prototype.json') -Encoding UTF8
Write-Host "STAGED: $dest" -ForegroundColor Green
Write-Host 'Double-click Koushien.exe in this NEW directory. Do not launch the internal executables.'
