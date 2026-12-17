# Repair the missing Show-HarikiriCover function without changing builds or installations.
# Run from HarikiriSaisei root. Preview default; -Apply backs up installer source.
param([switch]$Apply)
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei root.'}
$path=Join-Path $root 'Installer\Install-HarikiriSaisei.ps1'
if(-not(Test-Path -LiteralPath $path)){throw 'Installer source missing.'}
$source=Get-Content -LiteralPath $path -Raw
$callCount=[regex]::Matches($source,'Show-HarikiriCover\s*\(').Count
$hasFunction=[regex]::IsMatch($source,'(?m)^\s*function\s+Show-HarikiriCover\s*\(')
if($hasFunction){Write-Host 'Show-HarikiriCover is already defined. No changes needed.';return}
if($callCount -lt 1){throw 'Cover callback not found. No changes made.'}
if(-not $source.Contains('$script:HarikiriCover')){throw 'Cover PictureBox not found. No changes made.'}
$insertAt=$source.IndexOf('function Invoke-CMake(')
if($insertAt -lt 0){throw 'Installer insertion anchor missing. No changes made.'}
$function=@'
# Cover callback: uses original JPEG, never an enlarged ICO thumbnail.
function Show-HarikiriCover([string]$gameId){
 if($null -eq $script:HarikiriCover){return}
 if($null -ne $script:HarikiriCover.Image){
  $previous=$script:HarikiriCover.Image
  $script:HarikiriCover.Image=$null
  $previous.Dispose()
 }
 $script:HarikiriCover.Visible=$false
 $names=@{
  stadium='kyuukyoku harikiri stadium.jpeg'
  stadium88='kyuukyoku harikiri stadium 88.jpeg'
  heisei='kyuukyoku harikiri stadium heisei gannen ban.jpeg'
  stadium3='kyuukyoku harikiri stadium III.jpeg'
  koushien='kyuukyoku harikiri koshien.jpeg'
 }
 if(-not $names.ContainsKey($gameId)){return}
 $imagePath=Join-Path (Join-Path $script:root 'images\extra') $names[$gameId]
 if(-not(Test-Path -LiteralPath $imagePath)){
  Write-Warning "Cover JPEG not found: $imagePath"
  return
 }
 $image=[System.Drawing.Image]::FromFile($imagePath)
 try{$script:HarikiriCover.Image=[System.Drawing.Bitmap]::new($image)}
 finally{$image.Dispose()}
 $script:HarikiriCover.SizeMode=[System.Windows.Forms.PictureBoxSizeMode]::Zoom
 $script:HarikiriCover.Visible=$true
 $script:HarikiriCover.BringToFront()
}
'@
$updated=$source.Insert($insertAt,$function+"`r`n")
$tokens=$null;$errors=$null
[Management.Automation.Language.Parser]::ParseInput($updated,[ref]$tokens,[ref]$errors)|Out-Null
if($errors.Count){throw "PowerShell syntax error: $($errors[0].Message). No changes made."}
Write-Host 'Preview passed: missing cover handler will be restored using original JPEGs.'
if(-not $Apply){Write-Host 'No files changed.';return}
$dir=Join-Path $root '_local_builds\patch_backups'
New-Item -ItemType Directory -Force -Path $dir|Out-Null
$backup=Join-Path $dir ('Install-HarikiriSaisei.pre-coverrepair-'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'.ps1')
Copy-Item -LiteralPath $path -Destination $backup
try{[IO.File]::WriteAllText($path,$updated,[Text.UTF8Encoding]::new($true))}
catch{Copy-Item -LiteralPath $backup -Destination $path -Force;throw}
Write-Host "Cover handler repaired. Backup: $backup" -ForegroundColor Green
