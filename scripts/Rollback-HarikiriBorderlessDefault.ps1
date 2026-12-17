# Restore windowed 3x as default without undoing later installer fixes.
# Windows PowerShell 5.1; run from HarikiriSaisei project root.
# Preview default; -Apply backs up current installer in project root.
param([switch]$Apply)
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei root.'}
$file=Join-Path $root 'Installer\Install-HarikiriSaisei.ps1'
if(-not(Test-Path -LiteralPath $file -PathType Leaf)){throw "Missing: $file"}
$s=Get-Content -LiteralPath $file -Raw
$old="@('[Display]','Fullscreen = 1','WindowScale = 3','[Launcher]','SkipLauncher = 1')"
$new="@('[Display]','Fullscreen = 0','WindowScale = 3','[Launcher]','SkipLauncher = 1')"
$n=([regex]::Matches($s,[regex]::Escape($old))).Count
if($n -ne 1){throw "Expected exactly one root borderless default, found $n. No changes."}
$patched=$s.Replace($old,$new)
# Remove the entire optional runtime-config creation block if it is still present.
$pattern='(?ms)^[ \t]*# New-install runtime default: borderless desktop \(SDL fullscreen mode 1\)\.\r?\n[ \t]*# Do not overwrite a runtime config already supplied by an existing installation\.\r?\n[ \t]*\$runtimeConfig=Join-Path \$runtimeStage ''config\.ini''\r?\n[ \t]*if\(-not\(Test-Path -LiteralPath \$runtimeConfig -PathType Leaf\)\)\{\r?\n[ \t]*@\(''\[Display\]'',''Fullscreen = 1'',''WindowScale = 3'',''IntegerScale = 1'',''VSync = 1'',\r?\n[ \t]*''\[Launcher\]'',''SkipLauncher = 1''\) \|\r?\n[ \t]*Set-Content -LiteralPath \$runtimeConfig -Encoding ASCII -ErrorAction Stop\r?\n[ \t]*\}\r?\n'
$blockCount=([regex]::Matches($patched,$pattern)).Count
if($blockCount -gt 1){throw "Unexpected runtime-config blocks: $blockCount"}
if($blockCount -eq 1){$patched=[regex]::Replace($patched,$pattern,'',1)}
if($patched -match '\$runtimeConfig\s*=\s*Join-Path\s+\$runtimeStage'){throw 'Unrecognized runtime config staging code remains; stop.'}
$tokens=$null;$parseErrors=$null
[Management.Automation.Language.Parser]::ParseInput($patched,[ref]$tokens,[ref]$parseErrors)|Out-Null
if($parseErrors.Count){throw "Generated installer syntax error: $($parseErrors[0].Message)"}
Write-Host 'PREVIEW PASS: root default Windowed (Fullscreen=0), WindowScale=3.' -ForegroundColor Green
Write-Host "Extra runtime-config block removed: $blockCount"
Write-Host 'Existing settings app, user selections, game installations and saves untouched.'
if(-not $Apply){Write-Host 'No files changed.';return}
$backup=Join-Path $root ('Install-HarikiriSaisei.before-windowed-default-'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'.ps1')
Copy-Item -LiteralPath $file -Destination $backup -ErrorAction Stop
try{
 [IO.File]::WriteAllText($file,$patched,[Text.UTF8Encoding]::new($true))
 if((Get-Content -LiteralPath $file -Raw) -notlike '*Fullscreen = 0*'){throw 'Readback verification failed.'}
}catch{Copy-Item -LiteralPath $backup -Destination $file -Force;throw}
Write-Host "PATCHED: $file" -ForegroundColor Green
Write-Host "BACKUP: $backup"
Write-Host 'Close any hung installer and run a new empty-folder installation to test packaging.'
