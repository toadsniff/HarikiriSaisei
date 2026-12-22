# Harikiri Saisei - targeted post-install null-array repair and error reporting.
# Run from HarikiriSaisei root. Preview default; -Apply backs up installer source.
param([switch]$Apply)
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei root.'}
$file=Join-Path $root 'Installer\Install-HarikiriSaisei.ps1'
if(-not(Test-Path -LiteralPath $file)){throw "Missing: $file"}
$s=Get-Content -LiteralPath $file -Raw
if($s.Contains('HARIKIRI_POSTINSTALL_NULL_V1')){Write-Host 'Already patched.';return}
# The known post-install code indexes a cover dictionary that may be null after previous UI patches.
$pattern='\$script:HarikiriCovers\[\[string\]\$script:selected\.id\]'
$matches=[regex]::Matches($s,$pattern)
if($matches.Count -ne 1){throw "Expected one post-install cover dictionary lookup; found $($matches.Count). No changes made."}
$old='$coverSource=Join-Path (Join-Path $script:root ''images'') $script:HarikiriCovers[[string]$script:selected.id]'
if(-not $s.Contains($old)){throw 'Exact post-install cover assignment not found. No changes made.'}
$new=@'
  # HARIKIRI_POSTINSTALL_NULL_V1: optional cover copy must never fail installation.
  $coverSource=$null
  $coverId=[string]$script:selected.id
  if($null -ne $script:HarikiriCovers -and $script:HarikiriCovers.ContainsKey($coverId)){
   $coverFile=[string]$script:HarikiriCovers[$coverId]
   if(-not [string]::IsNullOrWhiteSpace($coverFile)){
    $coverSource=Join-Path (Join-Path $script:root 'images') $coverFile
   }
  }
'@
$s=$s.Replace($old,$new.TrimEnd())
$s=$s.Replace('if(Test-Path -LiteralPath $coverSource){Copy-Item -LiteralPath $coverSource -Destination (Join-Path $target ''game.ico'')}', 'if($coverSource -and (Test-Path -LiteralPath $coverSource)){Copy-Item -LiteralPath $coverSource -Destination (Join-Path $target ''game.ico'')}')
# Detailed catch: capture source line, stack and phase without exposing ROM data.
$catchOld='}catch{Show-Error $_.Exception.Message}'
$catchNew=@'
}catch{
 $failure=$_
 $location=if($failure.InvocationInfo){"Line $($failure.InvocationInfo.ScriptLineNumber): $($failure.InvocationInfo.Line.Trim())"}else{'Location unavailable'}
 $detail="$($failure.Exception.Message)`r`n$location"
 $logFolder=Join-Path $script:root '_local_inventory'
 New-Item -ItemType Directory -Force -Path $logFolder | Out-Null
 $log=Join-Path $logFolder ('installer-error-'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'.txt')
 [IO.File]::WriteAllText($log,($failure | Out-String),[Text.UTF8Encoding]::new($true))
 Show-Error "$detail`r`n`r`nError log: $log"
}
'@
if(-not $s.Contains($catchOld)){throw 'Expected installer error handler not found. No changes made.'}
# Replace only final install handler catch, not other UI handlers.
$last=$s.LastIndexOf($catchOld)
$s=$s.Substring(0,$last)+$catchNew.TrimEnd()+$s.Substring($last+$catchOld.Length)
$tokens=$null;$errs=$null
[Management.Automation.Language.Parser]::ParseInput($s,[ref]$tokens,[ref]$errs)|Out-Null
if($errs.Count){throw "PowerShell syntax error: $($errs[0].Message). No changes made."}
Write-Host 'Preview passed: optional post-install ICO copy is null-safe; errors include exact source line.'
if(-not $Apply){Write-Host 'No files changed.';return}
$dir=Join-Path $root '_local_builds\patch_backups'
New-Item -ItemType Directory -Force -Path $dir|Out-Null
$backup=Join-Path $dir ('Install-HarikiriSaisei.pre-postinstall-null-'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'.ps1')
Copy-Item -LiteralPath $file -Destination $backup
try{[IO.File]::WriteAllText($file,$s,[Text.UTF8Encoding]::new($true))}
catch{Copy-Item -LiteralPath $backup -Destination $file -Force;throw}
Write-Host "Patched installer. Backup: $backup" -ForegroundColor Green
Write-Host 'Do not retry the same destination until inspecting any partial installation.'
