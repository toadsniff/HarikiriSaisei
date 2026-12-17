#pragma once
// Harikiri Saisei - in-game overlay only. Call after ImGui frame begins,
// before rendering overlay controls. End() must be called after the overlay.
// Does not change the shared ImGui style permanently.
#include "imgui.h"
#include <cfloat>

namespace harikiri_overlay {
struct ThemeScope {
    ThemeScope() {
        ImGui::PushStyleColor(ImGuiCol_WindowBg, ImVec4(0.f,0.f,0.f,0.78f));
        ImGui::PushStyleColor(ImGuiCol_ChildBg, ImVec4(0.f,0.f,0.f,0.62f));
        ImGui::PushStyleColor(ImGuiCol_PopupBg, ImVec4(0.f,0.f,0.f,0.94f));
        ImGui::PushStyleColor(ImGuiCol_Text, ImVec4(1.f,1.f,1.f,1.f));
        ImGui::PushStyleColor(ImGuiCol_TextDisabled, ImVec4(.76f,.76f,.76f,1.f));
        ImGui::PushStyleColor(ImGuiCol_Border, ImVec4(1.f,1.f,1.f,.72f));
        ImGui::PushStyleColor(ImGuiCol_FrameBg, ImVec4(.11f,.11f,.11f,.90f));
        ImGui::PushStyleColor(ImGuiCol_FrameBgHovered, ImVec4(.24f,.24f,.24f,.96f));
        ImGui::PushStyleColor(ImGuiCol_FrameBgActive, ImVec4(.32f,.32f,.32f,1.f));
        ImGui::PushStyleColor(ImGuiCol_Button, ImVec4(.12f,.12f,.12f,.94f));
        ImGui::PushStyleColor(ImGuiCol_ButtonHovered, ImVec4(.28f,.28f,.28f,1.f));
        ImGui::PushStyleColor(ImGuiCol_ButtonActive, ImVec4(.38f,.38f,.38f,1.f));
        ImGui::PushStyleColor(ImGuiCol_Header, ImVec4(.20f,.20f,.20f,.88f));
        ImGui::PushStyleColor(ImGuiCol_HeaderHovered, ImVec4(.34f,.34f,.34f,.95f));
        ImGui::PushStyleColor(ImGuiCol_HeaderActive, ImVec4(.44f,.44f,.44f,1.f));
        ImGui::PushStyleColor(ImGuiCol_CheckMark, ImVec4(1.f,1.f,1.f,1.f));
        ImGui::PushStyleColor(ImGuiCol_SliderGrab, ImVec4(1.f,1.f,1.f,.95f));
        ImGui::PushStyleColor(ImGuiCol_SliderGrabActive, ImVec4(1.f,1.f,1.f,1.f));
        ImGui::PushStyleColor(ImGuiCol_NavHighlight, ImVec4(1.f,1.f,1.f,.85f));
    }
    ~ThemeScope() { ImGui::PopStyleColor(19); }
    ThemeScope(const ThemeScope&) = delete;
    ThemeScope& operator=(const ThemeScope&) = delete;
};

// Draw only after ImGui::Begin has established the settings overlay window.
// Supply a validated Japanese pixel-font ImFont*; never draw replacement glyphs.
inline void DrawWordmark(ImFont* japanese_pixel_font) {
    if (!japanese_pixel_font || ImGui::IsWindowCollapsed()) return;
    constexpr const char* label = u8"ハリキリ再生";
    const ImVec2 pos = ImGui::GetWindowPos();
    const ImVec2 size = ImGui::GetWindowSize();
    const float font_size = 14.f;
    const ImVec2 text_size = japanese_pixel_font->CalcTextSizeA(font_size, FLT_MAX, 0.f, label);
    const ImVec2 at(pos.x + size.x - text_size.x - 16.f, pos.y + 12.f);
    if (at.x < pos.x + 16.f) return;
    ImGui::GetWindowDrawList()->AddText(japanese_pixel_font, font_size, at,
        IM_COL32(255,255,255,255), label);
}
}
