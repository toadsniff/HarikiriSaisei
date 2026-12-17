# Harikiri Saisei - guarded, minimal SDL transition patch.
# Windows PowerShell 5.1; run from HarikiriSaisei project root.
# Preview default. -Apply backs up cyc_sdl.c in project root.
param([switch]$Apply)
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei root.'}
$path=Join-Path (Split-Path $root -Parent) 'nesrecomp\runner\cyc\cyc_sdl.c'
if(-not(Test-Path -LiteralPath $path -PathType Leaf)){throw "Missing: $path"}
$s=[IO.File]::ReadAllText($path)
$marker='HARIKIRI_BORDERLESS_TRANSITION_V2'
if($s.Contains($marker)){Write-Host 'Already patched; no changes.';return}
# Match the transition only; do NOT assume the following window-sizing block's contents.
$pattern='(?s)(?<decl>Uint32\s+fs\s*=\s*s_set\.fullscreen\s*==\s*1\s*\?\s*SDL_WINDOW_FULLSCREEN_DESKTOP\s*:\s*s_set\.fullscreen\s*==\s*2\s*\?\s*SDL_WINDOW_FULLSCREEN\s*:\s*0\s*;)\s*(?<changed>bool\s+fs_changed\s*=\s*\(SDL_GetWindowFlags\(s_win\)\s*&\s*\(SDL_WINDOW_FULLSCREEN\s*\|\s*SDL_WINDOW_FULLSCREEN_DESKTOP\)\)\s*!=\s*fs\s*;)\s*if\s*\(fs_changed\)\s*SDL_SetWindowFullscreen\(s_win,\s*fs\);'
$matches=[regex]::Matches($s,$pattern)
if($matches.Count -ne 1){
 Write-Host "Found $($matches.Count) exact SDL transition anchors." -ForegroundColor Yellow
 Write-Host 'No changes. Display the actual source with:'
 Write-Host '  $f=Get-Content "..\nesrecomp\runner\cyc\cyc_sdl.c"; $f[650..700]'
 return
}
$m=$matches[0]
# The existing window sizing and renderer code are left intact.
$replacement=@'
/* HARIKIRI_BORDERLESS_TRANSITION_V2: preserve windowed position; check SDL result. */
    static SDL_Point harikiri_window_pos = {0, 0};
    static bool harikiri_window_pos_valid = false;
    Uint32 fs = s_set.fullscreen == 1 ? SDL_WINDOW_FULLSCREEN_DESKTOP :
                s_set.fullscreen == 2 ? SDL_WINDOW_FULLSCREEN : 0;
    Uint32 prior_fs = SDL_GetWindowFlags(s_win) &
                      (SDL_WINDOW_FULLSCREEN | SDL_WINDOW_FULLSCREEN_DESKTOP);
    bool fs_changed = prior_fs != fs;
    if (fs_changed) {
        if (!prior_fs && fs) {
            SDL_GetWindowPosition(s_win, &harikiri_window_pos.x, &harikiri_window_pos.y);
            harikiri_window_pos_valid = true;
        }
        if (SDL_SetWindowFullscreen(s_win, fs) != 0) {
            fprintf(stderr, "SDL fullscreen transition failed: %s\n", SDL_GetError());
            s_set.fullscreen = prior_fs == SDL_WINDOW_FULLSCREEN_DESKTOP ? 1 :
                               prior_fs == SDL_WINDOW_FULLSCREEN ? 2 : 0;
            fs = prior_fs;
            fs_changed = false;
        } else if (!fs && harikiri_window_pos_valid) {
            SDL_SetWindowPosition(s_win, harikiri_window_pos.x, harikiri_window_pos.y);
        }
    }
'@
$updated=$s.Substring(0,$m.Index)+$replacement.TrimEnd()+$s.Substring($m.Index+$m.Length)
if(-not $updated.Contains($marker)){throw 'Patch marker missing.'}
Write-Host 'PREVIEW PASS: one transition block identified.' -ForegroundColor Green
Write-Host 'Only SDL transition call, error checking, and saved window position are changed.'
Write-Warning 'Exclusive fullscreen is not repaired; do not test it yet. Native compilation is required.'
Write-Host "Source SHA256: $((Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash)"
if(-not $Apply){Write-Host 'No files changed.';return}
$backup=Join-Path $root ('cyc_sdl.before-borderless-v2-'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'.c')
Copy-Item -LiteralPath $path -Destination $backup -ErrorAction Stop
try{
 [IO.File]::WriteAllText($path,$updated,[Text.UTF8Encoding]::new($false))
 if(-not ([IO.File]::ReadAllText($path)).Contains($marker)){throw 'Readback verification failed.'}
}catch{Copy-Item -LiteralPath $backup -Destination $path -Force;throw}
Write-Host "PATCHED: $path" -ForegroundColor Green
Write-Host "BACKUP: $backup"
