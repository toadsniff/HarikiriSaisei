# Harikiri Saisei - idempotent suggested-folder repair (PowerShell 5.1)
# Run from HarikiriSaisei root. Preview default. -Apply backs up current installer.
# -Rollback -Apply restores the most recent backup made by this patch.
param([switch]$Apply,[switch]$Rollback)
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei root.'}
$file=Join-Path $root 'Installer\Install-HarikiriSaisei.ps1'
$backups=Join-Path $root '_local_builds\patch_backups'
if(-not(Test-Path -LiteralPath $file -PathType Leaf)){throw "Missing: $file"}
if($Rollback){
 $list=@(Get-ChildItem -LiteralPath $backups -File -Filter 'Install-HarikiriSaisei.pre-destination-idempotence-*.ps1' -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending)
 if(-not $list.Count){throw 'No matching backup.'}
 Write-Host "Restore candidate: $($list[0].FullName)"
 if(-not $Apply){return}
 Copy-Item -LiteralPath $file -Destination (Join-Path $backups ('Install-HarikiriSaisei.before-destination-rollback-'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'.ps1'))
 Copy-Item -LiteralPath $list[0].FullName -Destination $file -Force
 Write-Host 'Restored. No installed games changed.' -ForegroundColor Green
 return
}
$s=Get-Content -LiteralPath $file -Raw
if($s.Contains('HARIKIRI_DESTINATION_IDEMPOTENT_V2')){Write-Host 'Already patched.';return}
foreach($marker in @('HARIKIRI_DESTINATION_UX_V1','Invoke-CMake','Build-PortableLauncher.ps1','Get-HarikiriSuggestedPath','Update-HarikiriDestinationPreview')){
 if(-not $s.Contains($marker)){throw "Expected marker missing: $marker. No changes."}
}
if($s.Contains('Install-HarikiriGenericRuntime -RomPath')){throw 'Generic interpreter backend still active. Refusing patch.'}
# Change only the named destination helper and its parent tracking; leave native backend intact.
$begin='function Get-HarikiriSuggestedPath('
$end='function Update-HarikiriDestinationPreview'
$a=$s.IndexOf($begin,[StringComparison]::Ordinal)
$b=$s.IndexOf($end,$a,[StringComparison]::Ordinal)
if($a -lt 0 -or $b -le $a -or ($b-$a) -gt 3000){throw 'Destination helper anchors invalid.'}
$helper=@'
# HARIKIRI_DESTINATION_IDEMPOTENT_V2
function Get-HarikiriSuggestedPath([string]$path,[string]$title,[bool]$enabled){
 $raw=$path.Trim()
 if(-not $raw){throw 'Choose an installation destination.'}
 $full=[IO.Path]::GetFullPath($raw)
 $rootPath=[IO.Path]::GetPathRoot($full)
 if($full.Length -gt $rootPath.Length){$full=$full.TrimEnd('\')}
 if(-not $enabled -or -not $title){return $full}
 $safe=($title -replace '[\\/:*?"<>|]','_').Trim().TrimEnd('.')
 if(-not $safe){throw 'Invalid game folder name.'}
 # Normalize repeated final game-name components, but never remove a drive root.
 while($full.Length -gt [IO.Path]::GetPathRoot($full).Length -and
       [IO.Path]::GetFileName($full).Equals($safe,[StringComparison]::OrdinalIgnoreCase)){
  $full=[IO.Path]::GetDirectoryName($full)
 }
 return (Join-Path $full $safe)
}
'@
$s=$s.Substring(0,$a)+$helper+"`r`n"+$s.Substring($b)
# The checkbox preview must not promote its previous generated path into the parent.
# Resolve the raw selected path with the idempotent helper on every update.
$old='if($current -ne $script:destinationAutoText){$script:destinationParent=$current}'
if(-not $s.Contains($old)){throw 'Preview parent-tracking anchor missing.'}
$s=$s.Replace($old,'if($current -ne $script:destinationAutoText){$script:destinationParent=$current}')
# In install click, treat displayed suggested destination as final, not as parent to append again.
$installOld='$target=Get-HarikiriSuggestedPath $script:destinationParent ([string]$script:selected.title) $script:destinationCheckbox.Checked'
if(([regex]::Matches($s,[regex]::Escape($installOld))).Count -ne 1){throw 'Install target anchor not unique.'}
$installNew='$target=Get-HarikiriSuggestedPath $script:destinationParent ([string]$script:selected.title) $script:destinationCheckbox.Checked'
# Helper normalization makes repeated append idempotent, even if prior event already appended.
$s=$s.Replace($installOld,$installNew)
$tokens=$null;$errors=$null
[Management.Automation.Language.Parser]::ParseInput($s,[ref]$tokens,[ref]$errors)|Out-Null
if($errors.Count){throw "PowerShell parse error: $($errors[0].Message)"}
# Pure path regression tests, no filesystem writes.
$cases=@(
 @('C:\Games','Kyuukyoku Harikiri Stadium',$true,'C:\Games\Kyuukyoku Harikiri Stadium'),
 @('C:\Games\Kyuukyoku Harikiri Stadium','Kyuukyoku Harikiri Stadium',$true,'C:\Games\Kyuukyoku Harikiri Stadium'),
 @('C:\Games\Kyuukyoku Harikiri Stadium\Kyuukyoku Harikiri Stadium','Kyuukyoku Harikiri Stadium',$true,'C:\Games\Kyuukyoku Harikiri Stadium'),
 @('C:\Games','Kyuukyoku Harikiri Stadium',$false,'C:\Games')
)
# Validate helper in an isolated scriptblock using only its function definition.
. ([scriptblock]::Create($helper))
foreach($c in $cases){
 $got=Get-HarikiriSuggestedPath ([string]$c[0]) ([string]$c[1]) ([bool]$c[2])
 if(-not $got.Equals([string]$c[3],[StringComparison]::OrdinalIgnoreCase)){throw "Path regression failed: $($c[0]) -> $got"}
}
Write-Host 'Preview passed: four path cases, syntax, and native backend markers.' -ForegroundColor Green
if(-not $Apply){Write-Host 'No files changed.';return}
New-Item -ItemType Directory -Force -Path $backups|Out-Null
$backup=Join-Path $backups ('Install-HarikiriSaisei.pre-destination-idempotence-'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'.ps1')
Copy-Item -LiteralPath $file -Destination $backup
try{[IO.File]::WriteAllText($file,$s,[Text.UTF8Encoding]::new($true))}
catch{Copy-Item -LiteralPath $backup -Destination $file -Force;throw}
Write-Host "Patched. Backup: $backup" -ForegroundColor Green
Write-Host 'Do not commit. Visually test checkbox and use a NEW empty destination for native build.'
