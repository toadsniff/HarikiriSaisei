# Harikiri Saisei cover preview sizing. Run from project root.
param([switch]$Apply)
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei project root.'}
$file=Join-Path $root 'Installer\Install-HarikiriSaisei.ps1'
if(-not(Test-Path -LiteralPath $file)){throw "Installer not found: $file"}
$original=Get-Content -LiteralPath $file -Raw
$pattern='\$script:HarikiriCover\.SetBounds\(\s*\d+\s*,\s*\d+\s*,\s*\d+\s*,\s*\d+\s*\)'
$matches=[regex]::Matches($original,$pattern)
if($matches.Count -ne 1){throw "Expected one cover sizing statement, found $($matches.Count). No changes made."}
$old=$matches[0].Value
# Slightly larger; stays above the ROM picker and inside the right edge.
$new='$script:HarikiriCover.SetBounds(480,150,205,185)'
$updated=$original.Replace($old,$new)
$tokens=$null;$parseErrors=$null
[Management.Automation.Language.Parser]::ParseInput($updated,[ref]$tokens,[ref]$parseErrors)|Out-Null
if($parseErrors.Count){throw "Syntax validation failed: $($parseErrors[0].Message). No changes made."}
Write-Host "Old cover layout: $old"
Write-Host "New cover layout: $new"
if(-not $Apply){Write-Host 'Preview passed. No files changed.';return}
$backup="$file.$(Get-Date -Format 'yyyyMMdd-HHmmss').bak"
Copy-Item -LiteralPath $file -Destination $backup
[IO.File]::WriteAllText($file,$updated,[Text.UTF8Encoding]::new($true))
Write-Host "Updated cover preview. Backup: $backup" -ForegroundColor Green
