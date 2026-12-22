# Harikiri Saisei: make borderless desktop the default for NEW installations of all five games.
# Windows PowerShell 5.1; run from HarikiriSaisei project root.
# Preview default; -Apply backs up installer in project root.
# Never modifies existing game installs, saves, native code, ROMs or Git.
param([switch]$Apply)
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei project root.'}
$path=Join-Path $root 'Installer\Install-HarikiriSaisei.ps1'
if(-not(Test-Path -LiteralPath $path -PathType Leaf)){throw "Missing installer: $path"}
$s=Get-Content -LiteralPath $path -Raw
$marker='HARIKIRI_BORDERLESS_DEFAULT_V1'
if($s.Contains($marker)){Write-Host 'Already patched; no changes.';return}
# Guard: require exactly one current installer-stage config initializer.
$old="@('[Display]','Fullscreen = 0','WindowScale = 3','[Launcher]','SkipLauncher = 1')"
$count=([regex]::Matches($s,[regex]::Escape($old))).Count
if($count -ne 1){throw "Expected one installation config default, found $count. No changes."}
$new="@('[Display]','Fullscreen = 1','WindowScale = 3','[Launcher]','SkipLauncher = 1') # $marker"
$s=$s.Replace($old,$new)
# Stage runtime configuration explicitly. The runtime executable loads config.ini relative
# to its own folder, not the installation root. Preserve user config if already present.
# Insert after installation staging of root config.ini, using a unique exact anchor.
$anchor="Set-Content -LiteralPath (Join-Path `$installStage 'config.ini') -Encoding ASCII"
$count=([regex]::Matches($s,[regex]::Escape($anchor))).Count
if($count -ne 1){throw "Expected one root config write, found $count. No changes."}
$addition=@'
  # New-install runtime default: borderless desktop (SDL fullscreen mode 1).
  # Do not overwrite a runtime config already supplied by an existing installation.
  $runtimeConfig=Join-Path $runtimeStage 'config.ini'
  if(-not(Test-Path -LiteralPath $runtimeConfig -PathType Leaf)){
      @('[Display]','Fullscreen = 1','WindowScale = 3','IntegerScale = 1','VSync = 1',
        '[Launcher]','SkipLauncher = 1') |
          Set-Content -LiteralPath $runtimeConfig -Encoding ASCII -ErrorAction Stop
  }
'@
$s=$s.Replace($anchor,$anchor+"`r`n"+$addition.TrimEnd())
# Guard: staged runtime must be copied into installed runtime directory.
if(-not $s.Contains('Copy-Item -LiteralPath $runtimeStage')){throw 'Runtime staging copy anchor absent. No changes.'}
$tokens=$null;$errors=$null
[System.Management.Automation.Language.Parser]::ParseInput($s,[ref]$tokens,[ref]$errors)|Out-Null
if($errors.Count){throw "Generated installer syntax error: $($errors[0].Message)"}
Write-Host 'PREVIEW PASS: new installs default to borderless in root and runtime configs.' -ForegroundColor Green
Write-Host 'Fullscreen=1 (borderless desktop); 0 remains windowed; 2 remains exclusive fullscreen.'
Write-Host 'Existing installs, user saves and native code unchanged.'
if(-not $Apply){Write-Host 'No files changed.';return}
$backup=Join-Path $root ('Install-HarikiriSaisei.before-borderless-'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'.ps1')
Copy-Item -LiteralPath $path -Destination $backup -ErrorAction Stop
try{
 [IO.File]::WriteAllText($path,$s,[Text.UTF8Encoding]::new($true))
 $check=Get-Content -LiteralPath $path -Raw
 if(-not $check.Contains($marker)){throw 'Read-back verification failed.'}
}catch{Copy-Item -LiteralPath $backup -Destination $path -Force;throw}
Write-Host "PATCHED: $path" -ForegroundColor Green
Write-Host "BACKUP: $backup"
Write-Host 'Install one new Stadium test and verify both configs BEFORE first launch.'
