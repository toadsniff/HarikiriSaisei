# Harikiri Saisei - collect exact native title hooks for a guarded five-game patch.
# Windows PowerShell 5.1; run from HarikiriSaisei project root.
# Read-only: no source, builds, saves, installations, Git or ROMs modified.
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei root.'}
$catalog=Join-Path $root 'Installer\games.json'
$native=Join-Path (Split-Path $root -Parent) 'nesrecomp\runner\cyc'
$files=@(
 (Join-Path $native 'cyc_sdl.c'),
 (Join-Path $native 'cyc_ui_menu.c'),
 (Join-Path $root 'Installer\Build-PortableLauncher.ps1'),
 (Join-Path $root 'Installer\Install-HarikiriSaisei.ps1')
)
foreach($f in @($catalog)+$files){if(-not(Test-Path -LiteralPath $f -PathType Leaf)){throw "Missing source: $f"}}
$games=ConvertFrom-Json -InputObject (Get-Content -LiteralPath $catalog -Raw)
$entries=@();foreach($g in $games){$entries+= $g}
if($entries.Count -ne 5){throw "Expected five games, found $($entries.Count)"}
$out=Join-Path $root 'HarikiriFiveGameTitleHooks.txt'
$lines=New-Object 'System.Collections.Generic.List[string]'
$lines.Add('HARIKIRI SAISEI - FIVE GAME TITLE HOOKS (READ ONLY)')
$lines.Add('No ROM bytes or save contents included.')
$lines.Add('')
foreach($g in $entries){$lines.Add(('GAME {0}: {1}' -f $g.id,$g.title))}
$patterns=@('SDL_CreateWindow','SDL_SetWindowTitle','recomp_runtime_ui_create_standard','recomp_runtime_ui_config','recomp_runtime_ui','GameTitle','__TITLE__','SetWindowText','title =','title=','s_win','std.')
foreach($f in $files){
 $text=[IO.File]::ReadAllLines($f)
 $lines.Add('')
 $lines.Add('===== '+$f+' =====')
 $lines.Add('SHA256: '+(Get-FileHash -LiteralPath $f -Algorithm SHA256).Hash)
 $indices=New-Object 'System.Collections.Generic.HashSet[int]'
 for($j=0;$j -lt $text.Length;$j++){
  foreach($term in $patterns){
   if($text[$j].IndexOf($term,[StringComparison]::OrdinalIgnoreCase) -ge 0){
    $lo=[Math]::Max(0,$j-12);$hi=[Math]::Min($text.Length-1,$j+15)
    for($k=$lo;$k -le $hi;$k++){[void]$indices.Add($k)}
    break
   }
  }
 }
 # Always capture the full UI configuration function and SDL creation neighborhoods.
 if($f.EndsWith('cyc_ui_menu.c')){for($k=565;$k -le [Math]::Min(650,$text.Length-1);$k++){[void]$indices.Add($k)}}
 if($f.EndsWith('cyc_sdl.c')){
  foreach($r in @(@(1970,2020),@(2090,2130),@(2445,2490))){for($k=$r[0];$k -le [Math]::Min($r[1],$text.Length-1);$k++){[void]$indices.Add($k)}}
 }
 foreach($k in @($indices | Sort-Object)){$lines.Add(('{0,5}: {1}' -f ($k+1),$text[$k]))}
}
[IO.File]::WriteAllLines($out,$lines,[Text.UTF8Encoding]::new($false))
Write-Host "CREATED READ-ONLY REPORT: $out" -ForegroundColor Green
Write-Host 'Upload HarikiriFiveGameTitleHooks.txt. It contains the exact native hooks needed for a guarded patch.'
Write-Host 'No files were modified except this report.'
