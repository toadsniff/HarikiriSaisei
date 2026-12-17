# Read-only focused investigation of SDL display transitions and launcher focus.
# Run from HarikiriSaisei project root (Windows PowerShell 5.1).
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei root.'}
$paths=@(
 (Join-Path (Split-Path $root -Parent) 'nesrecomp\runner\cyc\cyc_sdl.c'),
 (Join-Path (Split-Path $root -Parent) 'nesrecomp\runner\cyc\cyc_settings.c'),
 (Join-Path $root 'Installer\Build-PortableLauncher.ps1'),
 (Join-Path $root 'Installer\Install-HarikiriSaisei.ps1')
)
$patterns=@('SDL_SetWindowFullscreen','SDL_WINDOW_FULLSCREEN','SDL_WINDOW_BORDERLESS','SDL_SetWindowPosition','SDL_SetWindowSize','SDL_SetWindowBordered','SDL_GetDisplayBounds','SDL_GetDisplayUsableBounds','SDL_GetDesktopDisplayMode','SDL_WINDOWPOS_CENTERED','SDL_SetWindowDisplayMode','s_set.fullscreen','SetForegroundWindow','ShowWindow','WindowState','Start-Process','ProcessStartInfo','Fullscreen =','WindowScale','VSync')
foreach($path in $paths){
 if(-not(Test-Path -LiteralPath $path -PathType Leaf)){Write-Warning "Missing: $path";continue}
 Write-Host "`n===== $path =====" -ForegroundColor Cyan
 $lines=[IO.File]::ReadAllLines($path)
 $keep=New-Object 'System.Collections.Generic.HashSet[int]'
 for($i=0;$i -lt $lines.Length;$i++){
  foreach($term in $patterns){
   if($lines[$i].IndexOf($term,[StringComparison]::OrdinalIgnoreCase) -ge 0){
    $radius=if($path.EndsWith('cyc_sdl.c')){12}else{5}
    for($j=[Math]::Max(0,$i-$radius);$j -le [Math]::Min($lines.Length-1,$i+$radius);$j++){[void]$keep.Add($j)}
    break
   }
  }
 }
 foreach($i in @($keep | Sort-Object)){ '{0,5}: {1}' -f ($i+1),$lines[$i] }
}
Write-Host "`nREAD ONLY. No files modified." -ForegroundColor Green
