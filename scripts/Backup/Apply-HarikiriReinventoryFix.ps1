# Replace only the known faulty variable in the existing inventory script.
# Run from HarikiriSaisei root. -Apply writes a backup; default preview.
param([switch]$Apply)
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei root.'}
$file=Join-Path $root 'Scripts\Batch-Rebuild-HarikiriFive.ps1'
if(-not(Test-Path -LiteralPath $file)){throw "Missing: $file"}
$s=Get-Content -LiteralPath $file -Raw
$needle='$before=Get-Content -LiteralPath $baseline -Raw|ConvertFrom-Json'
if(-not $s.Contains($needle)){
 if($s.Contains('$baselineData=Get-Content')){Write-Host 'Already fixed.';return}
 throw 'Expected bug marker missing. No changes made.'
}
$s=$s.Replace($needle,'$baselineData=Get-Content -LiteralPath $baseline -Raw|ConvertFrom-Json')
$s=$s.Replace('@($before.Files)','@($baselineData.Files)')
$tokens=$null;$errs=$null
[Management.Automation.Language.Parser]::ParseInput($s,[ref]$tokens,[ref]$errs)|Out-Null
if($errs.Count){throw "Parse failed: $($errs[0].Message). No changes made."}
Write-Host 'Preview OK: SwitchParameter variable collision fixed. Existing baseline retained.'
if(-not $Apply){return}
$backup="$file.$(Get-Date -Format 'yyyyMMdd-HHmmss').bak"
Copy-Item -LiteralPath $file -Destination $backup
[IO.File]::WriteAllText($file,$s,[Text.UTF8Encoding]::new($true))
Write-Host "Patched. Backup: $backup" -ForegroundColor Green
