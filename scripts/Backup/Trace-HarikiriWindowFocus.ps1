# Windows PowerShell 5.1. Read-only foreground/window trace by default.
# Optional -ActivateOnce requests foreground for the visible native game window ONCE.
param([int]$Seconds=45,[switch]$ActivateOnce,[string]$GameProcessPattern='^(runtime|game|cyc.*|Koushien|Harikiri.*)\.exe$')
$ErrorActionPreference='Stop'
$Seconds=[Math]::Max(5,[Math]::Min(180,$Seconds))
Add-Type -TypeDefinition @'
using System;
using System.Text;
using System.Runtime.InteropServices;
public static class HFocus {
 [StructLayout(LayoutKind.Sequential)] public struct RECT { public int Left,Top,Right,Bottom; }
 public delegate bool EnumProc(IntPtr h,IntPtr p);
 [DllImport("user32.dll")] public static extern bool EnumWindows(EnumProc cb,IntPtr p);
 [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
 [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h,out uint pid);
 [DllImport("user32.dll",CharSet=CharSet.Unicode)] public static extern int GetWindowText(IntPtr h,StringBuilder s,int n);
 [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
 [DllImport("user32.dll")] public static extern bool IsIconic(IntPtr h);
 [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h,out RECT r);
 [DllImport("user32.dll")] public static extern bool ShowWindowAsync(IntPtr h,int cmd);
 [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
}
'@
function Describe([IntPtr]$h){
 if($h -eq [IntPtr]::Zero){return $null}
 [uint32]$id=0;[void][HFocus]::GetWindowThreadProcessId($h,[ref]$id)
 $sb=New-Object System.Text.StringBuilder 512
 [void][HFocus]::GetWindowText($h,$sb,512)
 $p=Get-Process -Id $id -ErrorAction SilentlyContinue
 $r=New-Object HFocus+RECT
 [void][HFocus]::GetWindowRect($h,[ref]$r)
 [pscustomobject]@{PID=$id;Process=if($p){$p.ProcessName+'.exe'}else{'<exited>'};Title=$sb.ToString();Visible=[HFocus]::IsWindowVisible($h);Minimized=[HFocus]::IsIconic($h);Rect="{0},{1},{2},{3}" -f $r.Left,$r.Top,($r.Right-$r.Left),($r.Bottom-$r.Top);Handle=$h.ToInt64()}
}
$log=Join-Path (Get-Location).Path ('Harikiri-FocusTrace-'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'.csv')
$rows=New-Object System.Collections.Generic.List[object]
$activated=$false
Write-Host "Tracing for $Seconds seconds. Launch through installer -> DisplaySettings -> game NOW." -ForegroundColor Cyan
Write-Host "Output: $log"
$end=(Get-Date).AddSeconds($Seconds)
while((Get-Date) -lt $end){
 $fg=[HFocus]::GetForegroundWindow()
 $windows=New-Object System.Collections.Generic.List[object]
 $callback=[HFocus+EnumProc]{param($h,$p)
  if([HFocus]::IsWindowVisible($h)){
   $d=Describe $h
   if($d -and ($d.Process -match $GameProcessPattern -or $d.Process -match '^(powershell|wscript|DisplaySettings)\.exe$' -or $d.Title -match 'Harikiri|Koushien|Stadium')){$windows.Add($d)}
  }
  return $true
 }
 [void][HFocus]::EnumWindows($callback,[IntPtr]::Zero)
 if($ActivateOnce -and -not $activated){
  $target=@($windows | Where-Object {$_.Process -match $GameProcessPattern -and $_.Visible -and $_.Title -ne ''} | Select-Object -First 1)
  if($target.Count){
   $handle=[IntPtr]::new([long]$target[0].Handle)
   [void][HFocus]::ShowWindowAsync($handle,9)
   $ok=[HFocus]::SetForegroundWindow($handle)
   Write-Host "One-shot runtime foreground request: PID=$($target[0].PID) accepted=$ok" -ForegroundColor Yellow
   $activated=$true
  }
 }
 $foreground=Describe $fg
 foreach($w in $windows){
  $rows.Add([pscustomobject]@{Time=(Get-Date).ToString('HH:mm:ss.fff');ForegroundPID=if($foreground){$foreground.PID}else{0};ForegroundProcess=if($foreground){$foreground.Process}else{''};ForegroundTitle=if($foreground){$foreground.Title}else{''};WindowPID=$w.PID;WindowProcess=$w.Process;WindowTitle=$w.Title;Visible=$w.Visible;Minimized=$w.Minimized;Rect=$w.Rect;IsForeground=($w.Handle -eq $fg.ToInt64())})
 }
 Start-Sleep -Milliseconds 250
}
$rows | Export-Csv -LiteralPath $log -NoTypeInformation -Encoding UTF8
Write-Host "DONE: $log" -ForegroundColor Green
Write-Host 'Share the CSV. It records window titles, PIDs, focus and bounds; no input/keystrokes.'
