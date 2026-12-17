# Harikiri Saisei - one-shot native game-window activation for all five games.
# Windows PowerShell 5.1; run from HarikiriSaisei project root.
# Preview default; -Apply backs up launcher generator in project root.
# Only changes the C# launcher window-activation call; no SDL/gameplay changes.
param([switch]$Apply)
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei root.'}
$file=Join-Path $root 'Installer\Build-PortableLauncher.ps1'
if(-not(Test-Path -LiteralPath $file -PathType Leaf)){throw "Missing: $file"}
$s=Get-Content -LiteralPath $file -Raw
$marker='HARIKIRI_FOCUS_ONCE_V1'
if($s.Contains($marker)){Write-Host 'Already patched; no changes.';return}
# Guard that the launcher already targets the actual native game window.
if(-not $s.Contains('SetForegroundWindow')){throw 'Native foreground hook missing.'}
$declaration='[DllImport("user32.dll")] static extern bool SetForegroundWindow(IntPtr h);'
$call='SetForegroundWindow(h);'
foreach($anchor in @($declaration,$call)){
 $count=([regex]::Matches($s,[regex]::Escape($anchor))).Count
 if($count -ne 1){throw "Expected one exact C# anchor, found $count : $anchor"}
}
# SW_RESTORE and HWND_TOP are one-shot, never TOPMOST. Windows may still deny focus.
$extra=@'
[DllImport("user32.dll")] static extern bool ShowWindowAsync(IntPtr h,int command);
[DllImport("user32.dll")] static extern bool BringWindowToTop(IntPtr h);
'@
$s=$s.Replace($declaration,$declaration+"`r`n"+$extra.TrimEnd())
$s=$s.Replace($call,'ShowWindowAsync(h,9);BringWindowToTop(h);SetForegroundWindow(h); /* HARIKIRI_FOCUS_ONCE_V1 */')
$tokens=$null;$errors=$null
[Management.Automation.Language.Parser]::ParseInput($s,[ref]$tokens,[ref]$errors)|Out-Null
if($errors.Count){throw "Patched launcher generator syntax error: $($errors[0].Message)"}
Write-Host 'PREVIEW PASS: one-shot restore, raise and foreground request on the native SDL window.' -ForegroundColor Green
Write-Warning 'Windows can deny foreground activation; this is a candidate fix, not a guarantee. Test via installer and DisplaySettings.'
Write-Host 'No native recompilation changes; generated Koushien.exe launcher must be rebuilt.'
if(-not $Apply){Write-Host 'No files changed.';return}
$backup=Join-Path $root ('Build-PortableLauncher.before-focus-'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'.ps1')
Copy-Item -LiteralPath $file -Destination $backup -ErrorAction Stop
try{
 [IO.File]::WriteAllText($file,$s,[Text.UTF8Encoding]::new($true))
 if(-not ([IO.File]::ReadAllText($file)).Contains($marker)){throw 'Readback verification failed.'}
}catch{Copy-Item -LiteralPath $backup -Destination $file -Force;throw}
Write-Host "PATCHED: $file" -ForegroundColor Green
Write-Host "BACKUP: $backup"
