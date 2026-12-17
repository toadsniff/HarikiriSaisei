# Repair missing RememberSetup() in generated C# launcher template.
# Run from HarikiriSaisei root. Preview default, -Apply modifies builder only.
param([switch]$Apply)
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei root.'}
$file=Join-Path $root 'Installer\Build-PortableLauncher.ps1'
if(-not(Test-Path -LiteralPath $file)){throw "Builder not found: $file"}
$text=Get-Content -LiteralPath $file -Raw
$call='RememberSetup()'
$declarationPattern='static\s+bool\s+RememberSetup\s*\('
$hasCall=$text.Contains($call)
$hasDeclaration=[regex]::IsMatch($text,$declarationPattern)
if(-not $hasCall){throw 'RememberSetup() is not referenced in this builder. No changes made.'}
if($hasDeclaration){Write-Host 'RememberSetup() already defined. No changes needed.';return}
$setupPattern='static\s+bool\s+Setup\s*\(\s*\)\s*\{'
$matches=[regex]::Matches($text,$setupPattern)
if($matches.Count -ne 1){throw "Expected one Setup() declaration; found $($matches.Count). No changes made."}
$method=@'
 static bool RememberSetup(){
  if(!File.Exists(Preferences))return false;
  foreach(string line in File.ReadAllLines(Preferences)){
   if(line.Trim().Equals("remember=1",StringComparison.OrdinalIgnoreCase))return true;
  }
  return false;
 }
'@
$updated=$text.Insert($matches[0].Index,$method+"`r`n")
# PowerShell parser verifies wrapper syntax; C# compilation remains a separate gate.
$tokens=$null;$parseErrors=$null
[Management.Automation.Language.Parser]::ParseInput($updated,[ref]$tokens,[ref]$parseErrors)|Out-Null
if($parseErrors.Count){throw "PowerShell parse error: $($parseErrors[0].Message). No changes made."}
Write-Host 'Missing RememberSetup() definition identified and insertion validated.' -ForegroundColor Green
if(-not $Apply){Write-Host 'PREVIEW ONLY. No files changed.';return}
$backups=Join-Path $root '_local_builds\patch_backups'
New-Item -ItemType Directory -Force -Path $backups|Out-Null
$backup=Join-Path $backups ('Build-PortableLauncher.pre-remember-'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'.ps1')
Copy-Item -LiteralPath $file -Destination $backup
try{[IO.File]::WriteAllText($file,$updated,[Text.UTF8Encoding]::new($true))}
catch{Copy-Item -LiteralPath $backup -Destination $file -Force;throw}
Write-Host "Patched launcher builder. Backup: $backup" -ForegroundColor Green
Write-Host 'This does not modify any existing installation or executable.'
