# Harikiri Saisei: integrate pinned recomp-ui for future native game builds.
# Run from HarikiriSaisei root. Default = safe preview; -Apply changes installer.
param([switch]$Apply)
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei root.'}
$engine=Join-Path (Split-Path $root -Parent) 'nesrecomp'
$ui=Join-Path $root 'recomp-ui'
$installer=Join-Path $root 'Installer\Install-HarikiriSaisei.ps1'
$module=Join-Path $engine 'runner\cyc\project.cmake'
$reportFolder=Join-Path $root '_local_inventory'
New-Item -ItemType Directory -Force -Path $reportFolder | Out-Null
$report=Join-Path $reportFolder ('ui-integration-'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'.json')
$errors=@()
foreach($f in @($installer,$module,(Join-Path $ui 'recomp_ui.cmake'),(Join-Path $ui 'src\recomp_runtime_ui.h'))){if(-not(Test-Path -LiteralPath $f)){ $errors+="Missing: $f" }}
$gitStatus=(& git status --porcelain 2>$null)
$uiCommit=if(Test-Path (Join-Path $ui '.git')){(& git -C $ui rev-parse HEAD 2>$null)}else{''}
$engineCommit=if(Test-Path (Join-Path $engine '.git')){(& git -C $engine rev-parse HEAD 2>$null)}else{''}
$old='-DNESRECOMP_RECOMP_UI=OFF'
$source=if(Test-Path -LiteralPath $installer){Get-Content -LiteralPath $installer -Raw}else{''}
$matches=[regex]::Matches($source,[regex]::Escape($old)).Count
if($matches -ne 1){$errors+="Expected exactly one explicit UI-off flag; found $matches"}
$uiPath=$ui.Replace('\','/')
$new="-DNESRECOMP_RECOMP_UI=$uiPath"
$proposed=$source.Replace($old,$new)
$tokens=$null;$parseErrors=$null
[System.Management.Automation.Language.Parser]::ParseInput($proposed,[ref]$tokens,[ref]$parseErrors)|Out-Null
if($parseErrors.Count -gt 0){$errors+="PowerShell syntax check failed: $($parseErrors[0].Message)"}
$backup=''
if($Apply){
 if($errors.Count -gt 0){throw ($errors -join '; ')}
 $backup="$installer.pre-ui-$(Get-Date -Format 'yyyyMMdd-HHmmss').bak"
 Copy-Item -LiteralPath $installer -Destination $backup
 [IO.File]::WriteAllText($installer,$proposed,[Text.UTF8Encoding]::new($true))
 Write-Host 'Enabled recomp-ui in FUTURE installer builds.' -ForegroundColor Green
 Write-Host "Rollback: Copy-Item -LiteralPath '$backup' -Destination '$installer' -Force"
}else{Write-Host 'PREVIEW ONLY. No source files changed.'}
[pscustomobject]@{
 Applied=[bool]$Apply;ProjectRoot=$root;EngineCommit=$engineCommit;RecompUiCommit=$uiCommit;
 Installer=$installer;Backup=$backup;CurrentFlag=$old;ProposedFlag=$new;
 Issues=@($errors);GitStatusBefore=@($gitStatus);
 Note='A new game build is required. Existing installed executables do not gain the overlay. Validate menu, fullscreen, and filtering on Stadium before expanding.'
}|ConvertTo-Json -Depth 6|Set-Content -LiteralPath $report -Encoding UTF8
Write-Host "Report: $report"
if($errors.Count){Write-Host ($errors -join "`n") -ForegroundColor Yellow}
