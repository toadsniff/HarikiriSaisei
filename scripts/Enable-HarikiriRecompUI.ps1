# Run from HarikiriSaisei project root. Does not alter installed games or NESRecomp.
# Enables the existing NESRecomp/recomp-ui integration in future installer builds.
param([switch]$Apply)
$ErrorActionPreference='Stop'
$project=(Get-Location).Path
if((Split-Path $project -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei root.'}
$workspace=Split-Path $project -Parent
$engine=Join-Path $workspace 'nesrecomp'
$installer=Join-Path $project 'Installer\Install-HarikiriSaisei.ps1'
$reportDir=Join-Path $project '_local_inventory'
New-Item -ItemType Directory -Force -Path $reportDir | Out-Null
$report=Join-Path $reportDir ('recomp-ui-readiness-'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'.json')
if(-not(Test-Path -LiteralPath $installer)){throw "Installer not found: $installer"}
$source=Get-Content -LiteralPath $installer -Raw
$candidates=@(
 (Join-Path $project 'recomp-ui'),
 (Join-Path $workspace 'recomp-ui'),
 (Join-Path $engine 'recomp-ui'),
 (Join-Path $engine 'external\recomp-ui')
)
$ui=@($candidates | Where-Object {
 (Test-Path -LiteralPath (Join-Path $_ 'recomp_ui.cmake')) -and
 (Test-Path -LiteralPath (Join-Path $_ 'src\recomp_runtime_ui.h'))
} | Select-Object -First 1)
$uiPath=if($ui.Count){$ui[0]}else{''}
$engineModule=Join-Path $engine 'runner\cyc\project.cmake'
$engineReady=Test-Path -LiteralPath $engineModule
$forcedOff=$source.Contains('-DNESRECOMP_RECOMP_UI=OFF')
$uiFeatures=@()
foreach($f in @('runner\cyc\cyc_ui_menu.c','runner\cyc\cyc_ui_launcher.c','runner\cyc\cyc_ui_imgui.cpp','runner\cyc\cyc_settings.c','runner\cyc\cyc_sdl.c')){
 $path=Join-Path $engine $f
 if(Test-Path -LiteralPath $path){
  $hits=@(Select-String -LiteralPath $path -Pattern 'fullscreen|linear|integer|vsync|menu|overlay|recomp_ui|SDL_WINDOW_FULLSCREEN|aspect|scale|shader|filter|rewind|audio' | Select-Object -First 25 | ForEach-Object { [pscustomobject]@{Line=$_.LineNumber;Text=$_.Line.Trim()} })
  $uiFeatures += [pscustomobject]@{File=$f;Matches=$hits}
 }
}
$state=[pscustomobject]@{EngineModuleFound=$engineReady;RecompUiFound=($ui.Count -gt 0);RecompUiPath=$uiPath;InstallerForcesUiOff=$forcedOff;SourceEvidence=$uiFeatures;Applied=$false;Next='Enable recomp-ui in future builds; then verify actual menu controls and fullscreen behavior in a fresh installation.'}
if($Apply){
 if(-not $engineReady){throw 'NESRecomp cycle module missing. Nothing changed.'}
 if(-not $uiPath){throw 'Compatible recomp-ui checkout not found. Nothing changed. Obtain/pin the correct recomp-ui revision before enabling.'}
 if(-not $forcedOff){throw 'Expected explicit UI-off flag not found. Nothing changed; inspect installer first.'}
 $backup="$installer.pre-recomp-ui.bak"
 if(Test-Path -LiteralPath $backup){throw "Backup already exists: $backup. Nothing changed."}
 Copy-Item -LiteralPath $installer -Destination $backup
 $cmakeUi=$uiPath.Replace('\','/')
 $updated=$source.Replace('-DNESRECOMP_RECOMP_UI=OFF',('-DNESRECOMP_RECOMP_UI='+$cmakeUi))
 # Ensure PowerShell source still parses before accepting modification.
 $tokens=$null;$parseErrors=$null
 [System.Management.Automation.Language.Parser]::ParseInput($updated,[ref]$tokens,[ref]$parseErrors) | Out-Null
 if($parseErrors.Count -gt 0){Remove-Item -LiteralPath $backup;throw 'Patched installer failed PowerShell syntax validation. Nothing changed.'}
 [IO.File]::WriteAllText($installer,$updated,[Text.UTF8Encoding]::new($true))
 $state.Applied=$true
 Write-Host 'Updated installer to request recomp-ui for FUTURE builds.' -ForegroundColor Green
 Write-Host "Rollback: Copy-Item -LiteralPath '$backup' -Destination '$installer' -Force"
}
$state | ConvertTo-Json -Depth 7 | Set-Content -LiteralPath $report -Encoding UTF8
Write-Host "Engine cycle module: $engineReady"
Write-Host "Compatible recomp-ui: $($state.RecompUiFound)"
Write-Host "UI path: $uiPath"
Write-Host "Installer currently forces UI off: $forcedOff"
Write-Host "Report: $report"
if(-not $Apply){Write-Host 'Read-only inspection complete. Use -Apply only after inspecting readiness.'}
