# Harikiri Saisei overlay visual prototype. Run from project root.
# Preview by default. -Apply backs up vendored recomp-ui source; -Rollback restores it.
param([switch]$Apply,[switch]$Rollback)
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei root.'}
$file=Join-Path $root 'recomp-ui\src\common\backends\imgui\runtime_ui_imgui.cpp'
$backups=Join-Path $root '_local_builds\overlay-backups'
if(-not(Test-Path -LiteralPath $file -PathType Leaf)){throw "Missing: $file"}
if($Rollback){
 $list=@(Get-ChildItem -LiteralPath $backups -File -Filter 'runtime_ui_imgui.pre-harikiri-*.cpp' -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending)
 if(-not $list.Count){throw 'No overlay backup found.'}
 Write-Host "Restore: $($list[0].FullName)"
 if($Apply){Copy-Item -LiteralPath $list[0].FullName -Destination $file -Force;Write-Host 'Restored.'}
 return
}
$s=Get-Content -LiteralPath $file -Raw
if($s.Contains('HARIKIRI_OVERLAY_PREVIEW_V1')){Write-Host 'Already patched.';return}
$anchor='    push_runtime_style(theme, touch_friendly, ui->opacity, desktop_scale);'
if($s.Split([string[]]@($anchor),[StringSplitOptions]::None).Count -ne 2){throw 'Theme anchor missing or duplicated.'}
$colors=@'
    // HARIKIRI_OVERLAY_PREVIEW_V1: local vendored recomp-ui, in-game settings only.
    // Temporary style overrides are balanced before the shared style is popped.
    ImGui::PushStyleColor(ImGuiCol_WindowBg, ImVec4(0.f,0.f,0.f,0.78f));
    ImGui::PushStyleColor(ImGuiCol_ChildBg, ImVec4(0.f,0.f,0.f,0.68f));
    ImGui::PushStyleColor(ImGuiCol_Text, ImVec4(1.f,1.f,1.f,1.f));
    ImGui::PushStyleColor(ImGuiCol_TextDisabled, ImVec4(.82f,.82f,.82f,1.f));
    ImGui::PushStyleColor(ImGuiCol_Border, ImVec4(1.f,1.f,1.f,.72f));
    ImGui::PushStyleColor(ImGuiCol_Header, ImVec4(.20f,.20f,.20f,.90f));
    ImGui::PushStyleColor(ImGuiCol_HeaderHovered, ImVec4(.33f,.33f,.33f,1.f));
    ImGui::PushStyleColor(ImGuiCol_HeaderActive, ImVec4(.42f,.42f,.42f,1.f));
    ImGui::PushStyleColor(ImGuiCol_Button, ImVec4(.14f,.14f,.14f,.95f));
    ImGui::PushStyleColor(ImGuiCol_ButtonHovered, ImVec4(.30f,.30f,.30f,1.f));
    ImGui::PushStyleColor(ImGuiCol_ButtonActive, ImVec4(.40f,.40f,.40f,1.f));
'@
$s=$s.Replace($anchor,$anchor+"`r`n"+$colors)
$old='        if (ui->config.subtitle && ui->config.subtitle[0]) {'
if($s.Split([string[]]@($old),[StringSplitOptions]::None).Count -ne 2){throw 'Subtitle anchor missing or duplicated.'}
$s=$s.Replace($old,'        if (false && ui->config.subtitle && ui->config.subtitle[0]) {')
$word=@'
        // UTF-8 wordmark; requires existing font atlas to include these glyphs.
        ImGui::SameLine();
        const char* harikiri_wordmark = u8"ハリキリ再生";
        const float wordmark_w = ImGui::CalcTextSize(harikiri_wordmark).x;
        ImGui::SetCursorPosX(ImGui::GetWindowWidth() - ImGui::GetStyle().WindowPadding.x - wordmark_w);
        ImGui::TextUnformatted(harikiri_wordmark);
'@
$heading='        ImGui::Separator();'
$pos=$s.IndexOf($heading,$s.IndexOf('extern "C" void recomp_runtime_ui_render_imgui'))
if($pos -lt 0){throw 'Heading separator not found.'}
$s=$s.Insert($pos,$word+"`r`n")
$end='    pop_runtime_style();'
if($s.Split([string[]]@($end),[StringSplitOptions]::None).Count -ne 2){throw 'Style cleanup anchor missing or duplicated.'}
$s=$s.Replace($end,"    ImGui::PopStyleColor(11);`r`n"+$end)
Write-Host 'Preview: black/white overlay, wordmark, balanced 11 style overrides; pixel font not yet installed.'
if(-not $Apply){Write-Host 'No files changed.';return}
New-Item -ItemType Directory -Force -Path $backups|Out-Null
$backup=Join-Path $backups ('runtime_ui_imgui.pre-harikiri-'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'.cpp')
Copy-Item -LiteralPath $file -Destination $backup
[IO.File]::WriteAllText($file,$s,[Text.UTF8Encoding]::new($true))
Write-Host "Patched: $file"
Write-Host "Backup: $backup"
Write-Host 'Rebuild an isolated native Stadium 3 test before touching installed games.'
