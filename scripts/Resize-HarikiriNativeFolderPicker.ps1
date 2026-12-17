# Harikiri Saisei: resize and center the ORIGINAL native FolderBrowserDialog.
# Windows PowerShell 5.1; run from HarikiriSaisei project root.
# Preview default. -Apply backs up Installer source to project root.
param([switch]$Apply)
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei project root.'}
$path=Join-Path $root 'Installer\Install-HarikiriSaisei.ps1'
if(-not(Test-Path -LiteralPath $path -PathType Leaf)){throw "Missing installer: $path"}
$src=Get-Content -LiteralPath $path -Raw
if($src.Contains('HARIKIRI_NATIVE_PICKER_RESIZE_V1')){Write-Host 'Already patched.';return}
$tokens=$null;$errors=$null
$ast=[System.Management.Automation.Language.Parser]::ParseInput($src,[ref]$tokens,[ref]$errors)
if($errors.Count){throw "Current installer syntax error: $($errors[0].Message)"}
$functions=@($ast.FindAll({param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq 'Show-HarikiriNativeFolderPicker'},$true))
if($functions.Count -ne 1){throw "Expected one restored native picker function, found $($functions.Count). No changes."}
$fn=$functions[0]
$old=$fn.Extent.Text
if(-not $old.Contains('FolderBrowserDialog')){throw 'Picker function is not native FolderBrowserDialog.'}
$call='Show-HarikiriNativeFolderPicker -Owner $form -CurrentPath $dest.Text'
if(([regex]::Matches($src,[regex]::Escape($call))).Count -ne 2){throw 'Expected exactly two shared destination picker call sites.'}
# P/Invoke only the native dialog owned by the installer. Do not enumerate or resize other processes.
$native=@'
# HARIKIRI_NATIVE_PICKER_RESIZE_V1: original Windows picker, resized/centered once.
function Show-HarikiriNativeFolderPicker([System.Windows.Forms.Form]$Owner,[string]$CurrentPath) {
    if(-not ('HarikiriPickerWin32' -as [type])) {
        Add-Type -TypeDefinition @"
using System;
using System.Text;
using System.Runtime.InteropServices;
public static class HarikiriPickerWin32 {
 [StructLayout(LayoutKind.Sequential)] public struct RECT { public int Left,Top,Right,Bottom; }
 public delegate bool EnumProc(IntPtr hwnd,IntPtr param);
 [DllImport("user32.dll")] public static extern bool EnumWindows(EnumProc fn,IntPtr p);
 [DllImport("user32.dll")] public static extern IntPtr GetWindow(IntPtr h,uint command);
 [DllImport("user32.dll",CharSet=CharSet.Unicode)] public static extern int GetClassName(IntPtr h,StringBuilder s,int max);
 [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h,out RECT r);
 [DllImport("user32.dll")] public static extern bool MoveWindow(IntPtr h,int x,int y,int w,int height,bool repaint);
 [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h,out uint pid);
 public static bool Position(IntPtr owner,int width,int height) {
  if(owner==IntPtr.Zero)return false;
  RECT parent; if(!GetWindowRect(owner,out parent))return false;
  uint process=(uint)System.Diagnostics.Process.GetCurrentProcess().Id;
  bool moved=false;
  EnumWindows(delegate(IntPtr h,IntPtr p) {
   if(moved || h==owner || GetWindow(h,4)!=owner)return true; // GW_OWNER
   uint pid;GetWindowThreadProcessId(h,out pid);if(pid!=process)return true;
   StringBuilder cls=new StringBuilder(64);GetClassName(h,cls,cls.Capacity);
   if(cls.ToString()!="#32770")return true; // Windows native dialog class
   int x=parent.Left+((parent.Right-parent.Left)-width)/2;
   int y=parent.Top+((parent.Bottom-parent.Top)-height)/2;
   x=Math.Max(0,Math.Min(x,System.Windows.Forms.Screen.FromHandle(owner).WorkingArea.Right-width));
   y=Math.Max(0,Math.Min(y,System.Windows.Forms.Screen.FromHandle(owner).WorkingArea.Bottom-height));
   moved=MoveWindow(h,x,y,width,height,true);
   return !moved;
  },IntPtr.Zero);
  return moved;
 }
}
"@ -ReferencedAssemblies 'System.Windows.Forms'
    }
    $picker=New-Object System.Windows.Forms.FolderBrowserDialog
    $picker.Description='Choose installation destination'
    $picker.ShowNewFolderButton=$true
    if(-not [string]::IsNullOrWhiteSpace($CurrentPath)) {
        if(Test-Path -LiteralPath $CurrentPath -PathType Container){$picker.SelectedPath=$CurrentPath}
        else {
            $parent=Split-Path -Path $CurrentPath -Parent
            if($parent -and (Test-Path -LiteralPath $parent -PathType Container)){$picker.SelectedPath=$parent}
        }
    }
    $timer=New-Object System.Windows.Forms.Timer
    $timer.Interval=100
    $state=[pscustomobject]@{Attempts=0;Done=$false}
    $timer.Add_Tick({
        $state.Attempts++
        if(-not $state.Done -and $null -ne $Owner -and -not $Owner.IsDisposed){
            $state.Done=[HarikiriPickerWin32]::Position($Owner.Handle,660,480)
        }
        if($state.Done -or $state.Attempts -ge 30){$timer.Stop()}
    }.GetNewClosure())
    try {
        $timer.Start()
        if($null -ne $Owner){$result=$picker.ShowDialog($Owner)}
        else{$result=$picker.ShowDialog()}
        if($result -eq [System.Windows.Forms.DialogResult]::OK){return [string]$picker.SelectedPath}
        return $null
    } finally {$timer.Stop();$timer.Dispose();$picker.Dispose()}
}
'@
$updated=$src.Substring(0,$fn.Extent.StartOffset)+$native+$src.Substring($fn.Extent.EndOffset)
$tokens=$null;$errors=$null
[System.Management.Automation.Language.Parser]::ParseInput($updated,[ref]$tokens,[ref]$errors)|Out-Null
if($errors.Count){throw "Patched installer syntax error: $($errors[0].Message)"}
Write-Host 'PREVIEW PASS: native folder picker retained, with scoped 660 x 480 resize and owner centering.' -ForegroundColor Green
Write-Host 'Existing suggested-folder checkbox and both Browse handlers are untouched.'
Write-Warning 'Native Windows minimum dialog dimensions may override requested size; Windows test required.'
if(-not $Apply){Write-Host 'No files changed.';return}
$backup=Join-Path $root ('Install-HarikiriSaisei.before-native-resize-'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'.ps1')
Copy-Item -LiteralPath $path -Destination $backup -ErrorAction Stop
try{[IO.File]::WriteAllText($path,$updated,[Text.UTF8Encoding]::new($true))}
catch{Copy-Item -LiteralPath $backup -Destination $path -Force;throw}
Write-Host "PATCHED: $path" -ForegroundColor Green
Write-Host "BACKUP: $backup"
Write-Host 'Close all installer windows, relaunch WSF, test Browse, Select Folder and Cancel. No game build needed.'
