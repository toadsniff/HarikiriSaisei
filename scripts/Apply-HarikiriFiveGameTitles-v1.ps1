# Harikiri Saisei - five distinct game titles in SDL title bar and Esc overlay.
# Windows PowerShell 5.1. Run from HarikiriSaisei project root.
# Preview default; -Apply backs up native C and launcher PS1 in project root.
# Does not change game code, ROMs, saves, existing installs, Git or catalog.
param([switch]$Apply)
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei root.'}
$native=Join-Path (Split-Path $root -Parent) 'nesrecomp\runner\cyc\cyc_sdl.c'
$builder=Join-Path $root 'Installer\Build-PortableLauncher.ps1'
$catalog=Join-Path $root 'Installer\games.json'
foreach($f in @($native,$builder,$catalog)){if(-not(Test-Path -LiteralPath $f -PathType Leaf)){throw "Missing source: $f"}}
$games=ConvertFrom-Json -InputObject (Get-Content -LiteralPath $catalog -Raw)
$items=@();foreach($g in $games){$items+=$g}
if($items.Count -ne 5){throw "Expected five game records; found $($items.Count)."}
foreach($g in $items){if([string]::IsNullOrWhiteSpace([string]$g.title)){throw "Missing title for $($g.id)"}}
$c=[IO.File]::ReadAllText($native)
$b=[IO.File]::ReadAllText($builder)
if($c.Contains('HARIKIRI_FIVE_GAME_TITLES_V1') -or $b.Contains('HARIKIRI_TITLE_ENV_V1')){
 Write-Host 'Title patch already present or partially applied. No changes.';return
}
function Change-One([string]$text,[string]$old,[string]$new,[string]$label){
 $count=([regex]::Matches($text,[regex]::Escape($old))).Count
 if($count -ne 1){throw "$($label): expected one anchor, found $count. No changes."}
 return $text.Replace($old,$new)
}
# Launcher already gets the verified game-specific title as GameTitle.
# Pass it to the child native process, without changing its ROM or working directory.
$old='psi.EnvironmentVariables["NESRECOMP_NO_LAUNCHER"]="1";'
$new=$old+' // HARIKIRI_TITLE_ENV_V1'+"`r`n"+'     psi.EnvironmentVariables["HARIKIRI_GAME_TITLE"]=GameTitle;'
$b=Change-One $b $old $new 'Native process environment'
# Both SDL window and in-game Esc overlay already consume the SAME title argument.
# Resolve a private per-install title override once before window creation.
$old='s_win = SDL_CreateWindow(title, SDL_WINDOWPOS_CENTERED, SDL_WINDOWPOS_CENTERED, win_w, win_h,'
$new=@'
/* HARIKIRI_FIVE_GAME_TITLES_V1: verified launcher title for this private installation.
 * Falls back to the existing native title for all other runtime clients. */
    const char *harikiri_display_title = getenv("HARIKIRI_GAME_TITLE");
    if (!harikiri_display_title || !*harikiri_display_title)
        harikiri_display_title = title;
    s_win = SDL_CreateWindow(harikiri_display_title, SDL_WINDOWPOS_CENTERED, SDL_WINDOWPOS_CENTERED, win_w, win_h,
'@
$new=$new.TrimEnd()
$c=Change-One $c $old $new 'SDL window creation'
$old='request_quit, frames_done, now_ms, title,'
$new='request_quit, frames_done, now_ms, harikiri_display_title,'
$c=Change-One $c $old $new 'Esc overlay host title'
$old='SDL_SetWindowTitle(s_win, title);'
$new='SDL_SetWindowTitle(s_win, harikiri_display_title);'
$c=Change-One $c $old $new 'Window title reset'
# Preserve diagnostic window title in developer builds too.
$old='snprintf(t, sizeof(t), "%s - %.1f%% of CPU cycles recompiled%s - %.0f fps", title, native_pct,'
$new='snprintf(t, sizeof(t), "%s - %.1f%% of CPU cycles recompiled%s - %.0f fps", harikiri_display_title, native_pct,'
$c=Change-One $c $old $new 'Developer window title'
# Do not alter replay metadata, game logic, or any other uses of title.
$tokens=$null;$parseErrors=$null
[Management.Automation.Language.Parser]::ParseInput($b,[ref]$tokens,[ref]$parseErrors)|Out-Null
if($parseErrors.Count){throw "Launcher PowerShell parse error: $($parseErrors[0].Message)"}
if(([regex]::Matches($c,'HARIKIRI_FIVE_GAME_TITLES_V1')).Count -ne 1){throw 'C title marker verification failed.'}
Write-Host 'PREVIEW PASS: one verified game title flows to native SDL and Esc overlay.' -ForegroundColor Green
foreach($g in $items){Write-Host ('{0,-12} {1}' -f $g.id,$g.title)}
Write-Host 'Files to modify: Installer\Build-PortableLauncher.ps1 and nesrecomp\runner\cyc\cyc_sdl.c.'
Write-Host 'No change to game logic, save initializer, filesystem, settings UI, or launcher filename.'
if(-not $Apply){Write-Host 'No files changed.';return}
$stamp=Get-Date -Format 'yyyyMMdd-HHmmss'
$bb=Join-Path $root ("Build-PortableLauncher.before-five-titles-$stamp.ps1")
$cb=Join-Path $root ("cyc_sdl.before-five-titles-$stamp.c")
Copy-Item -LiteralPath $builder -Destination $bb -ErrorAction Stop
Copy-Item -LiteralPath $native -Destination $cb -ErrorAction Stop
try{
 [IO.File]::WriteAllText($builder,$b,[Text.UTF8Encoding]::new($true))
 [IO.File]::WriteAllText($native,$c,[Text.UTF8Encoding]::new($false))
 if(-not ([IO.File]::ReadAllText($native)).Contains('HARIKIRI_FIVE_GAME_TITLES_V1')){throw 'C source read-back failed.'}
}catch{
 Copy-Item -LiteralPath $bb -Destination $builder -Force
 Copy-Item -LiteralPath $cb -Destination $native -Force
 throw
}
Write-Host 'PATCHED: native SDL title and launcher title environment.' -ForegroundColor Green
Write-Host "BACKUPS: $bb ; $cb"
Write-Host 'Rebuild Koushien into a NEW EMPTY install directory and verify both titles. Do not overwrite existing installs.'
