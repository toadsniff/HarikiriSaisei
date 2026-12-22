# Run from HarikiriSaisei root. Preview by default; -Apply backs up installer.
param([switch]$Apply)
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei project root.'}
$file=Join-Path $root 'Installer\Install-HarikiriSaisei.ps1'
if(-not(Test-Path -LiteralPath $file)){throw 'Installer source not found.'}
$source=Get-Content -LiteralPath $file -Raw
$start=$source.IndexOf('function Show-HarikiriCover(')
$end=if($start -ge 0){$source.IndexOf('function Add-HarikiriShortcuts(',$start)}else{-1}
if($start -lt 0 -or $end -lt 0){throw 'Cover preview function boundaries not found. No changes made.'}
$names=@{
 stadium='kyuukyoku harikiri stadium.jpeg'
 stadium88='kyuukyoku harikiri stadium 88.jpeg'
 heisei='kyuukyoku harikiri stadium heisei gannen ban.jpeg'
 stadium3='kyuukyoku harikiri stadium III.jpeg'
 koushien='kyuukyoku harikiri koshien.jpeg'
}
Add-Type -AssemblyName System.Drawing
foreach($id in @('stadium','stadium88','heisei','stadium3','koushien')){
 $path=Join-Path (Join-Path $root 'images\extra') $names[$id]
 if(-not(Test-Path -LiteralPath $path)){throw "Missing JPEG: $path. No changes made."}
 $image=[Drawing.Image]::FromFile($path)
 try {
  Write-Host "$id : $($image.Width)x$($image.Height) pixels"
  if($image.Width -lt 200 -or $image.Height -lt 185){Write-Warning "Source image for $id is small; enlargement will remain blurry."}
 }finally{$image.Dispose()}
}
$replacement=@'
# HARIKIRI_COVER_HIRES - use original JPEG pixels, not ICO thumbnails.
function Show-HarikiriCover([string]$gameId){
 if($null -ne $script:HarikiriCover.Image){
  $old=$script:HarikiriCover.Image
  $script:HarikiriCover.Image=$null
  $old.Dispose()
 }
 $script:HarikiriCover.Visible=$false
 $jpeg=@{
  stadium='kyuukyoku harikiri stadium.jpeg'
  stadium88='kyuukyoku harikiri stadium 88.jpeg'
  heisei='kyuukyoku harikiri stadium heisei gannen ban.jpeg'
  stadium3='kyuukyoku harikiri stadium III.jpeg'
  koushien='kyuukyoku harikiri koshien.jpeg'
 }
 if(-not $jpeg.ContainsKey($gameId)){return}
 $path=Join-Path (Join-Path $script:root 'images\extra') $jpeg[$gameId]
 if(-not(Test-Path -LiteralPath $path)){return}
 $image=[Drawing.Image]::FromFile($path)
 try{$script:HarikiriCover.Image=[Drawing.Bitmap]::new($image)}finally{$image.Dispose()}
 $script:HarikiriCover.SizeMode=[Windows.Forms.PictureBoxSizeMode]::Zoom
 $script:HarikiriCover.Visible=$true
 $script:HarikiriCover.BringToFront()
}
'@
$updated=$source.Substring(0,$start)+$replacement+"`r`n"+$source.Substring($end)
$tokens=$null;$parseErrors=$null
[Management.Automation.Language.Parser]::ParseInput($updated,[ref]$tokens,[ref]$parseErrors)|Out-Null
if($parseErrors.Count){throw "Installer syntax error: $($parseErrors[0].Message). No changes made."}
if(-not $Apply){Write-Host 'Preview passed. Original JPEGs will be used. No files changed.';return}
$backup="$file.$(Get-Date -Format 'yyyyMMdd-HHmmss').bak"
Copy-Item -LiteralPath $file -Destination $backup
[IO.File]::WriteAllText($file,$updated,[Text.UTF8Encoding]::new($true))
Write-Host "Updated cover source to original JPEG. Backup: $backup" -ForegroundColor Green
