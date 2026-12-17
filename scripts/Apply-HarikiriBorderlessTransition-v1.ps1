# Harikiri Saisei - guarded shared SDL borderless/windowed transition patch.
# Windows PowerShell 5.1; run from HarikiriSaisei project root.
# Preview default; -Apply backs up cyc_sdl.c into project root.
# Does NOT change exclusive fullscreen, ROMs, saves, installations, Git, or installer defaults.
param([switch]$Apply)
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei project root.'}
$source=Join-Path (Split-Path $root -Parent) 'nesrecomp\runner\cyc\cyc_sdl.c'
if(-not(Test-Path -LiteralPath $source -PathType Leaf)){throw "Missing source: $source"}
$original=[IO.File]::ReadAllText($source)
$marker='HARIKIRI_BORDERLESS_TRANSITION_V1'
if($original.Contains($marker)){Write-Host 'Already patched; no changes.';return}
# Anchor only the known apply_settings fullscreen section. Avoid changing other SDL call sites.
$pattern='(?s)    Uint32 fs = s_set\.fullscreen == 1 \? SDL_WINDOW_FULLSCREEN_DESKTOP : s_set\.fullscreen == 2 \? SDL_WINDOW_FULLSCREEN : 0;\s*    bool fs_changed = \(SDL_GetWindowFlags\(s_win\) & \(SDL_WINDOW_FULLSCREEN \| SDL_WINDOW_FULLSCREEN_DESKTOP\)\) != fs;\s*    if \(fs_changed\)\s*        SDL_SetWindowFullscreen\(s_win, fs\);\s*    if \(!fs\) \{.*?\n    \}\n    SDL_RenderSetLogicalSize\(s_ren, s_tex_w, logical_h\(\)\);'
$hits=[regex]::Matches($original,$pattern)
if($hits.Count -ne 1){throw "Expected one exact apply_settings() transition section; found $($hits.Count). No changes."}
$replacement=@'
    /* HARIKIRI_BORDERLESS_TRANSITION_V1
     * Preserve windowed geometry when entering desktop borderless. Restore it
     * when leaving fullscreen; never request a desktop mode change for mode 1.
     * Exclusive mode 2 is intentionally unchanged and remains experimental. */
    static SDL_Rect previous_windowed = {0, 0, 0, 0};
    static bool previous_windowed_valid = false;
    Uint32 fs = s_set.fullscreen == 1 ? SDL_WINDOW_FULLSCREEN_DESKTOP :
                s_set.fullscreen == 2 ? SDL_WINDOW_FULLSCREEN : 0;
    Uint32 active_fs = SDL_GetWindowFlags(s_win) &
                       (SDL_WINDOW_FULLSCREEN | SDL_WINDOW_FULLSCREEN_DESKTOP);
    bool fs_changed = active_fs != fs;
    if (fs_changed) {
        if (!active_fs && fs) {
            SDL_GetWindowPosition(s_win, &previous_windowed.x, &previous_windowed.y);
            SDL_GetWindowSize(s_win, &previous_windowed.w, &previous_windowed.h);
            previous_windowed_valid = previous_windowed.w > 0 && previous_windowed.h > 0;
        }
        if (SDL_SetWindowFullscreen(s_win, fs) != 0) {
            fprintf(stderr, "SDL fullscreen transition failed: %s\n", SDL_GetError());
            /* Keep the actual SDL state authoritative if the request fails. */
            s_set.fullscreen = active_fs == SDL_WINDOW_FULLSCREEN_DESKTOP ? 1 :
                               active_fs == SDL_WINDOW_FULLSCREEN ? 2 : 0;
            fs = active_fs;
            fs_changed = false;
        }
    }
    if (!fs) {
        int ww, wh;
        window_size(SDL_GetWindowDisplayIndex(s_win), &ww, &wh);
        if (fs_changed || ww != s_window_w || wh != s_window_h) {
            SDL_SetWindowSize(s_win, ww, wh);
            s_window_w = ww;
            s_window_h = wh;
        }
        if (fs_changed) {
            /* A saved position may be off-screen after monitor changes. */
            SDL_Rect bounds;
            int display = SDL_GetWindowDisplayIndex(s_win);
            if (display < 0 || SDL_GetDisplayUsableBounds(display, &bounds) != 0) {
                SDL_SetWindowPosition(s_win, SDL_WINDOWPOS_CENTERED, SDL_WINDOWPOS_CENTERED);
            } else if (previous_windowed_valid &&
                       previous_windowed.x >= bounds.x &&
                       previous_windowed.y >= bounds.y &&
                       previous_windowed.x + ww <= bounds.x + bounds.w &&
                       previous_windowed.y + wh <= bounds.y + bounds.h) {
                SDL_SetWindowPosition(s_win, previous_windowed.x, previous_windowed.y);
            } else {
                SDL_SetWindowPosition(s_win,
                    SDL_WINDOWPOS_CENTERED_DISPLAY(display),
                    SDL_WINDOWPOS_CENTERED_DISPLAY(display));
            }
        }
    }
    SDL_RenderSetLogicalSize(s_ren, s_tex_w, logical_h());
'@
$updated=[regex]::Replace($original,$pattern,[System.Text.RegularExpressions.MatchEvaluator]{param($m) $replacement.TrimEnd()},1)
if(-not $updated.Contains($marker)){throw 'Replacement verification failed.'}
if(([regex]::Matches($updated,'SDL_SetWindowFullscreen\(s_win, fs\)')).Count -ne 1){throw 'Unexpected fullscreen call count; no changes.'}
Write-Host 'PREVIEW PASS: scoped apply_settings() transition patch prepared.' -ForegroundColor Green
Write-Host 'Mode 1 = desktop borderless; mode 0 restores windowed size/position.'
Write-Warning 'Exclusive mode 2 is NOT repaired or disabled. This patch requires a native rebuild and gameplay regression.'
Write-Host "Original SHA256: $((Get-FileHash -LiteralPath $source -Algorithm SHA256).Hash)"
if(-not $Apply){Write-Host 'No files changed.';return}
$backup=Join-Path $root ('cyc_sdl.before-borderless-transition-'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'.c')
Copy-Item -LiteralPath $source -Destination $backup -ErrorAction Stop
try{
 [IO.File]::WriteAllText($source,$updated,[Text.UTF8Encoding]::new($false))
 if(-not ([IO.File]::ReadAllText($source)).Contains($marker)){throw 'Readback verification failed.'}
}catch{Copy-Item -LiteralPath $backup -Destination $source -Force;throw}
Write-Host "PATCHED: $source" -ForegroundColor Green
Write-Host "BACKUP: $backup"
Write-Host 'Rebuild ONLY Koushien to a NEW EMPTY destination; test 3x/4x windowed-borderless transitions.'
