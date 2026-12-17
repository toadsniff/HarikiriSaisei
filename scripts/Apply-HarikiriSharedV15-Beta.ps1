# Harikiri Saisei v1.5 BETA: guarded shared installer/launcher patch
# Run from HarikiriSaisei root. Preview default. -Apply writes backups in project root.
# Does not touch ROMs, saves, installed games, Git or native C sources.
param([switch]$Apply)
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if ((Split-Path $root -Leaf) -ne 'HarikiriSaisei') { throw 'Run from HarikiriSaisei project root.' }
$ip=Join-Path $root 'Installer\Install-HarikiriSaisei.ps1'
$bp=Join-Path $root 'Installer\Build-PortableLauncher.ps1'
$cat=Join-Path $root 'Installer\games.json'
foreach($p in @($ip,$bp,$cat)){if(-not(Test-Path -LiteralPath $p -PathType Leaf)){throw "Missing: $p"}}
$parsed=ConvertFrom-Json -InputObject (Get-Content -LiteralPath $cat -Raw)
$games = @()
foreach($entry in $parsed){$games += $entry}
$ids=@('stadium','stadium88','heisei','stadium3','koushien')
if($games.Count -ne 5){throw 'Expected exactly five catalog entries.'}
foreach($id in $ids){$matches=@($games | Where-Object {$_.id -eq $id});if($matches.Count -ne 1){throw "Catalog missing or duplicate ID: $id"}}
$i=Get-Content -LiteralPath $ip -Raw
$b=Get-Content -LiteralPath $bp -Raw
if($i.Contains('HARIKIRI_SHARED_V15_BETA')){Write-Host 'Already patched; no changes.';return}
if(-not $i.Contains('HARIKIRI_KOSHIEN_V141_SAVE_PATH')){throw 'Known-good v1.4.1 save path marker missing.'}
function Replace-Exact([string]$text,[string]$old,[string]$new){
 $n=([regex]::Matches($text,[regex]::Escape($old))).Count
 if($n -ne 1){throw "Expected one exact anchor; found $n : $old"}
 return $text.Replace($old,$new)
}
$map=@'
# HARIKIRI_SHARED_V15_BETA: common five-game launcher identity.
function Get-HarikiriLauncherName([string]$id) {
    switch ($id) {
        'stadium'   { return 'HarikiriStadium.exe' }
        'stadium88' { return 'HarikiriStadium88.exe' }
        'heisei'    { return 'HarikiriHeisei.exe' }
        'stadium3'  { return 'HarikiriStadium3.exe' }
        'koushien'  { return 'Koushien.exe' }
        default     { throw "Unsupported game ID: $id" }
    }
}
'@
$i=$map+"`r`n"+$i
$i=Replace-Exact $i '$launch=Join-Path $installFolder '+"'Koushien.exe'" '$launch=Join-Path $installFolder (Get-HarikiriLauncherName ([string]$script:selected.id))'
$i=Replace-Exact $i '$exe=Join-Path $target '+"'Koushien.exe'" '$exe=Join-Path $target (Get-HarikiriLauncherName ([string]$id))'
$i=Replace-Exact $i '$launcherStage=Join-Path $installStage '+"'Koushien.exe'" '$launcherStage=Join-Path $installStage (Get-HarikiriLauncherName ([string]$id))'
$i=Replace-Exact $i "(Join-Path `$target 'Koushien.exe')" '(Join-Path $target (Get-HarikiriLauncherName ([string]$id)))'
$i=Replace-Exact $i '$script:lastInstalledExe=Join-Path $target '+"'Koushien.exe'" '$script:lastInstalledExe=Join-Path $target (Get-HarikiriLauncherName ([string]$id))'
# Keep Koushien save initialization conditional, never apply to other games.
$i=[regex]::Replace($i,'(?m)^\s*if \(\[string\]\$id -ne ''koushien''\) \{ throw ''Private Koushien-only installer patch: other games disabled\.'' \}\s*','',1)
$i=[regex]::Replace($i,'(?m)^\s*if \(\[string\]\$id -ne ''koushien''\) \{ throw ''Private v1\.4 Koushien-only installer patch: other four games are not enabled\.'' \}\s*','',1)
# Launcher output is already a parameter. Embedded settings app must reference that filename.
$b=Replace-Exact $b 'const string NativeName="__NATIVE__";' 'const string NativeName="__NATIVE__";'+"`r`n"+' const string LauncherName="__LAUNCHER__";'
$b=Replace-Exact $b 'string launcher=Path.Combine(Home,"Koushien.exe");' 'string launcher=Path.Combine(Home,LauncherName);'
$b=Replace-Exact $b 'if(!File.Exists(launcher))throw new Exception("Koushien.exe not found.");' 'if(!File.Exists(launcher))throw new Exception(LauncherName+" not found.");'
$b=Replace-Exact $b '$cs=$cs.Replace(''__NATIVE__'',$nativeName).Replace(''__TITLE__'',$GameTitle.Replace(''\'',''\\'').Replace(''"'',''\"''))' '$cs=$cs.Replace(''__NATIVE__'',$nativeName).Replace(''__LAUNCHER__'',([IO.Path]::GetFileName($OutputExe))).Replace(''__TITLE__'',$GameTitle.Replace(''\'',''\\'').Replace(''"'',''\"''))'
# Request focus only once, after the native game window appears. Never steal focus repeatedly.
$b=Replace-Exact $b 'if(h!=IntPtr.Zero){SetWindowText(h,GameTitle);break;}' 'if(h!=IntPtr.Zero){SetWindowText(h,GameTitle);SetForegroundWindow(h);break;}'
# Runtime title bar gets the selected name. Esc overlay still requires a native UI source hook.
$tokens=$null;$parseErrors=$null
[Management.Automation.Language.Parser]::ParseInput($i,[ref]$tokens,[ref]$parseErrors)|Out-Null
if($parseErrors.Count){throw "Installer parse error: $($parseErrors[0].Message)"}
[Management.Automation.Language.Parser]::ParseInput($b,[ref]$tokens,[ref]$parseErrors)|Out-Null
if($parseErrors.Count){throw "Launcher builder parse error: $($parseErrors[0].Message)"}
Write-Host 'PREVIEW PASS: shared five-game launcher naming, settings references and focus patch prepared.' -ForegroundColor Green
Write-Warning 'Native Esc overlay title still needs a source-level hook; Windows title is set by the launcher. Do not call this a full v1.5 release.'
if(-not $Apply){Write-Host 'No files changed. Use -Apply to patch the two installer scripts.';return}
$stamp=Get-Date -Format 'yyyyMMdd-HHmmss'
$ib=Join-Path $root "Install-HarikiriSaisei.before-v15-$stamp.ps1"
$bb=Join-Path $root "Build-PortableLauncher.before-v15-$stamp.ps1"
Copy-Item -LiteralPath $ip -Destination $ib -ErrorAction Stop
Copy-Item -LiteralPath $bp -Destination $bb -ErrorAction Stop
try{
 [IO.File]::WriteAllText($ip,$i,[Text.UTF8Encoding]::new($true))
 [IO.File]::WriteAllText($bp,$b,[Text.UTF8Encoding]::new($true))
}catch{
 Copy-Item -LiteralPath $ib -Destination $ip -Force
 Copy-Item -LiteralPath $bb -Destination $bp -Force
 throw
}
Write-Host 'PATCHED installer and launcher generator.' -ForegroundColor Green
Write-Host "BACKUPS: $ib ; $bb"
Write-Host 'Test Koushien in a NEW EMPTY installation folder first. Preserve the known-good v1.4.1 install.'
