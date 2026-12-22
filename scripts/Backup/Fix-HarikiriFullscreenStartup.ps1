# Harikiri Saisei: fix fullscreen on the actual native SDL window.
# From HarikiriSaisei root: preview (default), -Apply, or -Rollback.
# Changes future generated launchers only. Existing installed games untouched.
param([switch]$Apply,[switch]$Rollback)
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei project root.'}
$builder=Join-Path $root 'Installer\Build-PortableLauncher.ps1'
$backupDir=Join-Path $root '_local_builds\patch_backups'
if(-not(Test-Path -LiteralPath $builder)){throw 'Launcher builder missing.'}
if($Rollback){
 $prior=@(Get-ChildItem -LiteralPath $backupDir -Filter 'Build-PortableLauncher.pre-fullscreen-*.ps1' -File -ErrorAction SilentlyContinue|Sort-Object LastWriteTime -Descending)
 if(-not $prior.Count){throw 'No fullscreen patch backup found.'}
 if(-not $Apply){Write-Host "Would restore: $($prior[0].FullName)";return}
 Copy-Item -LiteralPath $prior[0].FullName -Destination $builder -Force
 Write-Host 'Launcher builder restored.' -ForegroundColor Green
 return
}
$source=Get-Content -LiteralPath $builder -Raw
if($source.Contains('HARIKIRI_FULLSCREEN_STARTUP_V17')){Write-Host 'Already patched.';return}
# Add Win32 helpers to the generated C# launcher, not to the NESRecomp source.
$anchor='[DllImport("user32.dll",CharSet=CharSet.Unicode)] static extern bool SetWindowText(IntPtr h,string text);'
if(-not $source.Contains($anchor)){throw 'Expected C# window-title P/Invoke marker not found. No changes made.'}
$helpers=@'
// HARIKIRI_FULLSCREEN_STARTUP_V17: verify actual native game window, not the pre-game dashboard.
 [DllImport("user32.dll")] static extern bool SetForegroundWindow(IntPtr h);
 [DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr h,out RECT r);
 [DllImport("user32.dll")] static extern void keybd_event(byte vk,byte scan,uint flags,UIntPtr extra);
 [StructLayout(LayoutKind.Sequential)] struct RECT {public int Left,Top,Right,Bottom;}
 static bool LooksFullscreen(IntPtr h){
  RECT r;if(!GetWindowRect(h,out r))return false;
  Rectangle screen=Screen.FromHandle(h).Bounds;
  // Fullscreen or borderless window fills the monitor, within DPI rounding.
  return Math.Abs(r.Left-screen.Left)<=3 && Math.Abs(r.Top-screen.Top)<=3 &&
         Math.Abs((r.Right-r.Left)-screen.Width)<=3 && Math.Abs((r.Bottom-r.Top)-screen.Height)<=3;
 }
 static void RequestNativeFullscreen(IntPtr h){
  if(h==IntPtr.Zero || LooksFullscreen(h))return;
  SetForegroundWindow(h);
  Thread.Sleep(180);
  // NESRecomp config.ini maps fullscreen toggle to F11; send one keypress only.
  keybd_event(0x7A,0,0,UIntPtr.Zero);
  keybd_event(0x7A,0,2,UIntPtr.Zero);
 }
'@
$source=$source.Replace($anchor,$anchor+"`r`n"+$helpers)
# v1.2 launcher contains this exact block, as used in the prior build.
$pattern='if\(h!=IntPtr\.Zero\)\{SetWindowText\(h,GameTitle\);if\(mode=="borderless"\)Borderless\(h\);\}'
if([regex]::Matches($source,$pattern).Count -ne 1){throw 'Expected native-window handling marker not found. No changes made.'}
$replacement=@'
if(h!=IntPtr.Zero){
     SetWindowText(h,GameTitle);
     if(mode=="borderless")Borderless(h);
     else if(mode=="fullscreen"){
      // Let SDL finish its initial window-mode transition before testing.
      Thread.Sleep(650);child.Refresh();
      if(!child.HasExited)RequestNativeFullscreen(h);
     }
    }
'@
$source=[regex]::Replace($source,$pattern,[System.Text.RegularExpressions.MatchEvaluator]{param($m) $replacement},1)
# Validate existing C# builder prerequisites.
foreach($token in @('SetNativeOption("Display","Fullscreen"','Process.Start(psi)','NESRECOMP_NO_LAUNCHER')){
 if(-not $source.Contains($token)){throw "Required existing launcher behavior missing: $token. No changes made."}
}
$tokens=$null;$errs=$null
[Management.Automation.Language.Parser]::ParseInput($source,[ref]$tokens,[ref]$errs)|Out-Null
if($errs.Count){throw "PowerShell parse error: $($errs[0].Message). No changes made."}
Write-Host 'Patch preview passed: fullscreen requested on actual game window only if not already fullscreen.'
Write-Host 'No restart and no duplicate toggle when window already fills its monitor.'
Write-Host 'This does not modify the native engine or installed games.'
if(-not $Apply){return}
New-Item -ItemType Directory -Force -Path $backupDir|Out-Null
$backup=Join-Path $backupDir ('Build-PortableLauncher.pre-fullscreen-'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'.ps1')
Copy-Item -LiteralPath $builder -Destination $backup
try{[IO.File]::WriteAllText($builder,$source,[Text.UTF8Encoding]::new($true))}
catch{Copy-Item -LiteralPath $backup -Destination $builder -Force;throw}
Write-Host "Patched future launcher builds. Backup: $backup" -ForegroundColor Green
Write-Host 'Windows runtime validation still required; install Stadium 3 into a new test folder.'
