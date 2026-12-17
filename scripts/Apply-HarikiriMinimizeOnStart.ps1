# Harikiri Saisei - minimize installer when Start game launches DisplaySettings.
# Windows PowerShell 5.1; run from HarikiriSaisei project root.
# Preview default; -Apply backs up the installer to the project root.
param([switch]$Apply)
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei root.'}
$file=Join-Path $root 'Installer\Install-HarikiriSaisei.ps1'
$s=Get-Content -LiteralPath $file -Raw -ErrorAction Stop
if($s.Contains('HARIKIRI_MINIMIZE_ON_START_V1')){Write-Host 'Already patched.';return}
# Scope to Start game click handler, not any other Start-Process in installer.
$start='$startGame.Add_Click({'
$begin=$s.IndexOf($start,[StringComparison]::Ordinal)
if($begin -lt 0){throw 'Start game click handler missing.'}
$tokens=$null;$parseErrors=$null
$ast=[Management.Automation.Language.Parser]::ParseInput($s,[ref]$tokens,[ref]$parseErrors)
if($parseErrors.Count){throw "Existing installer syntax error: $($parseErrors[0].Message)"}
# Find the event invocation AST and use its scriptblock extent to bound the edit.
$invocations=@($ast.FindAll({param($n) $n -is [Management.Automation.Language.InvokeMemberExpressionAst] -and $n.Member.Extent.Text -eq 'Add_Click'},$true))
$handler=$null
foreach($call in $invocations){
 if($call.Extent.StartOffset -eq $begin -and $call.Arguments.Count -eq 1){$handler=$call;break}
}
if($null -eq $handler){throw 'Could not uniquely resolve Start game handler AST.'}
$section=$handler.Extent.Text
# Preserve the existing settings-first launch path.
$needle="Start-Process -FilePath (Join-Path `$script:lastInstalledFolder 'DisplaySettings.exe') -WorkingDirectory `$script:lastInstalledFolder"
$count=([regex]::Matches($section,[regex]::Escape($needle))).Count
if($count -ne 1){throw "Expected one DisplaySettings launch inside Start game handler; found $count."}
$replacement=@'
# HARIKIRI_MINIMIZE_ON_START_V1: release foreground before launching settings/game.
$form.WindowState=[System.Windows.Forms.FormWindowState]::Minimized
try {
    Start-Process -FilePath (Join-Path $script:lastInstalledFolder 'DisplaySettings.exe') -WorkingDirectory $script:lastInstalledFolder -ErrorAction Stop
} catch {
    $form.WindowState=[System.Windows.Forms.FormWindowState]::Normal
    $form.Activate()
    throw
}
'@
$changed=$section.Replace($needle,$replacement.TrimEnd())
$updated=$s.Substring(0,$handler.Extent.StartOffset)+$changed+$s.Substring($handler.Extent.EndOffset)
$tokens=$null;$parseErrors=$null
[Management.Automation.Language.Parser]::ParseInput($updated,[ref]$tokens,[ref]$parseErrors)|Out-Null
if($parseErrors.Count){throw "Patched installer syntax error: $($parseErrors[0].Message)"}
Write-Host 'PREVIEW PASS: Start game minimizes installer before launching DisplaySettings.' -ForegroundColor Green
Write-Host 'If launch fails, installer is restored. Install Another and Exit remain available on taskbar.'
Write-Host 'No build, ROM, save, runtime, title or display-mode code changed.'
if(-not $Apply){Write-Host 'No files changed.';return}
$backup=Join-Path $root ('Install-HarikiriSaisei.before-minimize-'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'.ps1')
Copy-Item -LiteralPath $file -Destination $backup -ErrorAction Stop
try{
 [IO.File]::WriteAllText($file,$updated,[Text.UTF8Encoding]::new($true))
 if(-not ([IO.File]::ReadAllText($file)).Contains('HARIKIRI_MINIMIZE_ON_START_V1')){throw 'Readback verification failed.'}
}catch{Copy-Item -LiteralPath $backup -Destination $file -Force;throw}
Write-Host "PATCHED: $file" -ForegroundColor Green
Write-Host "BACKUP: $backup"
