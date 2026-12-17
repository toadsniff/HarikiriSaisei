# Targeted fix for PowerShell 5.1 array unrolling in ROM provenance audit.
# Preview by default. -Apply backs up only the audit script.
param([switch]$Apply)
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei root.'}
$file=Join-Path $root 'Scripts\Audit-HarikiriNativeProvenance.ps1'
if(-not(Test-Path -LiteralPath $file -PathType Leaf)){throw "Missing: $file"}
$s=Get-Content -LiteralPath $file -Raw
$old='$paths=if($romIndex.ContainsKey($romHash)){@($romIndex[$romHash].ToArray())}else{@()}'
$new='$paths=@(if($romIndex.ContainsKey($romHash)){$romIndex[$romHash].ToArray()})'
if(-not $s.Contains($old)){throw 'Expected ROM path assignment missing; no changes made.'}
$oldRead='$romBytes=[IO.File]::ReadAllBytes($paths[0]);$exeBytes=[IO.File]::ReadAllBytes($exe)'
$newRead=@'
 $romPath=[string]$paths[0]
 if(-not(Test-Path -LiteralPath $romPath -PathType Leaf)){throw "Resolved ROM path missing for ${id}: $romPath"}
 $romBytes=[IO.File]::ReadAllBytes($romPath);$exeBytes=[IO.File]::ReadAllBytes($exe)
'@
if(-not $s.Contains($oldRead)){throw 'Expected ROM ReadAllBytes marker missing; no changes made.'}
$s=$s.Replace($old,$new).Replace($oldRead,$newRead.TrimEnd())
$tokens=$null;$errs=$null
[Management.Automation.Language.Parser]::ParseInput($s,[ref]$tokens,[ref]$errs)|Out-Null
if($errs.Count){throw "PowerShell parse error: $($errs[0].Message). No changes made."}
Write-Host 'Preview passed: single ROM path remains a one-element array, not a character string.' -ForegroundColor Green
if(-not $Apply){Write-Host 'No files changed.';return}
$backup="$file.$(Get-Date -Format 'yyyyMMdd-HHmmss').bak"
Copy-Item -LiteralPath $file -Destination $backup
try{[IO.File]::WriteAllText($file,$s,[Text.UTF8Encoding]::new($true))}
catch{Copy-Item -LiteralPath $backup -Destination $file -Force;throw}
Write-Host "Patched audit only. Backup: $backup" -ForegroundColor Green
