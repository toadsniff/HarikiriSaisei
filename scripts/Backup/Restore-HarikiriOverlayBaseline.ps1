# Restore the pre-overlay recomp-ui renderer, preserving all game installations.
# Windows PowerShell 5.1. Run from HarikiriSaisei project root.
# Preview by default; -Apply backs up current source then restores the exact known backup.
param([switch]$Apply)
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei root.'}
$target=Join-Path $root 'recomp-ui\src\common\backends\imgui\runtime_ui_imgui.cpp'
$baseline=Join-Path $root '_local_builds\overlay-backups\runtime_ui_imgui-20261214-164256.cpp'
foreach($p in @($target,$baseline)){if(-not(Test-Path -LiteralPath $p -PathType Leaf)){throw "Required source missing: $p"}}
$current=Get-Content -LiteralPath $target -Raw
$original=Get-Content -LiteralPath $baseline -Raw
if($original.Contains('HARIKIRI_OVERLAY_PREVIEW_V1')){throw 'Baseline contains preview marker. Refusing restore.'}
if(-not $current.Contains('HARIKIRI_OVERLAY_PREVIEW_V1')){
 if((Get-FileHash $target -Algorithm SHA256).Hash -eq (Get-FileHash $baseline -Algorithm SHA256).Hash){Write-Host 'Already restored.';return}
 throw 'Current file has no preview marker and differs from baseline. Refusing overwrite.'
}
foreach($needle in @('ImGui::PopStyleColor(11);','recomp_runtime_ui_render_imgui')){
 if(-not $current.Contains($needle) -or -not $original.Contains($needle)){throw "Unexpected source layout: $needle"}
}
Write-Host "Current SHA256: $((Get-FileHash $target -Algorithm SHA256).Hash)"
Write-Host "Baseline SHA256: $((Get-FileHash $baseline -Algorithm SHA256).Hash)"
Write-Host 'Will restore only recomp-ui runtime_ui_imgui.cpp. No native executables or installed games touched.'
if(-not $Apply){Write-Host 'PREVIEW ONLY. No files changed.';return}
$backupDir=Join-Path $root '_local_builds\overlay-backups'
$backup=Join-Path $backupDir ('runtime_ui_imgui.deferred-overlay-'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'.cpp')
Copy-Item -LiteralPath $target -Destination $backup -ErrorAction Stop
Copy-Item -LiteralPath $baseline -Destination $target -Force -ErrorAction Stop
if((Get-FileHash $target -Algorithm SHA256).Hash -ne (Get-FileHash $baseline -Algorithm SHA256).Hash){throw 'Restore verification failed; inspect backups.'}
Write-Host "Restored pre-overlay source. Deferred preview backup: $backup" -ForegroundColor Green
Write-Host 'No build or execution performed. Do not restore or run quarantined binaries.'
