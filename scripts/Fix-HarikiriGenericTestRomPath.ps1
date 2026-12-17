# Correct PowerShell 5.1 single-item array unrolling in generic runtime test.
# Preview by default. -Apply backs up the test script. No game/engine changes.
param([switch]$Apply)
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei root.'}
$file=Join-Path $root 'Scripts\Test-HarikiriGenericRuntime.ps1'
if(-not(Test-Path -LiteralPath $file -PathType Leaf)){throw "Missing: $file"}
$s=Get-Content -LiteralPath $file -Raw
$old='$paths=if($romIndex.ContainsKey($expected)){@($romIndex[$expected].ToArray())}else{@()}'
$new='$paths=@(if($romIndex.ContainsKey($expected)){$romIndex[$expected].ToArray()})'
if(-not $s.Contains($old)){
 if($s.Contains($new)){Write-Host 'Already fixed. No changes.';return}
 throw 'Expected ROM path expression not found; no changes made.'
}
$s=$s.Replace($old,$new)
$tokens=$null;$errs=$null
[Management.Automation.Language.Parser]::ParseInput($s,[ref]$tokens,[ref]$errs)|Out-Null
if($errs.Count){throw "Parse error: $($errs[0].Message). No changes made."}
Write-Host 'Preview OK: verified ROM path remains a one-element array, not a scalar string.'
if(-not $Apply){Write-Host 'No changes made.';return}
$backup="$file.$(Get-Date -Format 'yyyyMMdd-HHmmss').bak"
Copy-Item -LiteralPath $file -Destination $backup
try{[IO.File]::WriteAllText($file,$s,[Text.UTF8Encoding]::new($true))}
catch{Copy-Item -LiteralPath $backup -Destination $file -Force;throw}
Write-Host "Patched test harness. Backup: $backup" -ForegroundColor Green
