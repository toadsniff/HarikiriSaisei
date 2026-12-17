# Harikiri Saisei - restore ROM-matched cover preview safely.
# Windows PowerShell 5.1. Run from HarikiriSaisei root.
# Preview is default. -Apply backs up installer source and modifies no game installations.
param([switch]$Apply)
$ErrorActionPreference = 'Stop'
$root = (Get-Location).Path
if ((Split-Path $root -Leaf) -ne 'HarikiriSaisei') { throw 'Run from HarikiriSaisei project root.' }
$file = Join-Path $root 'Installer\Install-HarikiriSaisei.ps1'
if (-not (Test-Path -LiteralPath $file -PathType Leaf)) { throw "Installer source missing: $file" }
$source = Get-Content -LiteralPath $file -Raw
$ids = @('stadium','stadium88','heisei','stadium3','koushien')
$names = @{
 stadium='kyuukyoku harikiri stadium.jpeg'
 stadium88='kyuukyoku harikiri stadium 88.jpeg'
 heisei='kyuukyoku harikiri stadium heisei gannen ban.jpeg'
 stadium3='kyuukyoku harikiri stadium III.jpeg'
 koushien='kyuukyoku harikiri koshien.jpeg'
}
$paths = @{}
foreach ($id in $ids) {
 $p = Join-Path (Join-Path $root 'images\extra') $names[$id]
 if (-not (Test-Path -LiteralPath $p -PathType Leaf)) { throw "Missing cover: $p. No changes made." }
 $paths[$id]=$p
}
Add-Type -AssemblyName System.Drawing
foreach ($id in $ids) {
 $im=[Drawing.Image]::FromFile($paths[$id])
 try { Write-Host ("{0}: {1} x {2}" -f $id,$im.Width,$im.Height) }
 finally { $im.Dispose() }
}
$marker='HARIKIRI_COVER_RESTORE_V2'
if ($source.Contains($marker)) { Write-Host 'Already patched; no changes needed.'; return }
$anchor='function Invoke-CMake('
if (-not $source.Contains($anchor)) { throw 'Installer CMake function not found. No changes made.' }
$pickerAnchor='$script:selected=$match[0];$script:verified=$true'
if (-not $source.Contains($pickerAnchor)) { throw 'ROM verified-selection handler not found. No changes made.' }
# Avoid duplicate definitions, including partially broken old cover implementations.
$oldDefinitions=[regex]::Matches($source,'(?m)^\s*function\s+Show-HarikiriCover\s*\(').Count
if ($oldDefinitions -gt 0) { throw 'An existing Show-HarikiriCover definition exists. Do not layer another function over it. No changes made.' }
# Some prior patches removed the PictureBox declaration entirely. Restore it if absent.
$hasBox = $source -match '\$script:HarikiriCover\s*=\s*'
$ui = @'
# HARIKIRI_COVER_RESTORE_V2 - independent ROM cover preview.
$script:HarikiriCover=[Windows.Forms.PictureBox]::new()
$script:HarikiriCover.SetBounds(480,150,205,185)
$script:HarikiriCover.SizeMode=[Windows.Forms.PictureBoxSizeMode]::Zoom
$script:HarikiriCover.BorderStyle=[Windows.Forms.BorderStyle]::FixedSingle
$script:HarikiriCover.BackColor=[Drawing.ColorTranslator]::FromHtml('#16263A')
$script:HarikiriCover.Visible=$false
$form.Controls.Add($script:HarikiriCover)
'@
$handler=@'
function Show-HarikiriCover([string]$id) {
 if ($null -eq $script:HarikiriCover) { throw 'Artwork preview control was not initialized.' }
 if ($null -ne $script:HarikiriCover.Image) {
  $oldImage=$script:HarikiriCover.Image
  $script:HarikiriCover.Image=$null
  $oldImage.Dispose()
 }
 $script:HarikiriCover.Visible=$false
 $covers=@{
  stadium='kyuukyoku harikiri stadium.jpeg'
  stadium88='kyuukyoku harikiri stadium 88.jpeg'
  heisei='kyuukyoku harikiri stadium heisei gannen ban.jpeg'
  stadium3='kyuukyoku harikiri stadium III.jpeg'
  koushien='kyuukyoku harikiri koshien.jpeg'
 }
 if (-not $covers.ContainsKey($id)) { return }
 $imagePath=Join-Path (Join-Path $script:root 'images\extra') $covers[$id]
 if (-not (Test-Path -LiteralPath $imagePath -PathType Leaf)) { Write-Warning "Cover missing: $imagePath";return }
 $image=[Drawing.Image]::FromFile($imagePath)
 try { $script:HarikiriCover.Image=[Drawing.Bitmap]::new($image) }
 finally { $image.Dispose() }
 $script:HarikiriCover.Visible=$true
 $script:HarikiriCover.BringToFront()
}
'@
# Insert the PictureBox only after the form is initialized; place immediately before the ROM picker.
if (-not $hasBox) {
 $pickerFunction='$pick.Add_Click({'
 if (-not $source.Contains($pickerFunction)) { throw 'ROM picker event anchor missing. No changes made.' }
 $source=$source.Replace($pickerFunction,$ui+"`r`n"+$pickerFunction)
}
$source=$source.Replace($anchor,$handler+"`r`n"+$anchor)
# Wire the handler if not already wired. Do not create duplicate event calls.
if (-not $source.Contains('Show-HarikiriCover ([string]$script:selected.id)')) {
 $source=$source.Replace($pickerAnchor,$pickerAnchor+';Show-HarikiriCover ([string]$script:selected.id)')
}
$tokens=$null;$parseErrors=$null
[Management.Automation.Language.Parser]::ParseInput($source,[ref]$tokens,[ref]$parseErrors)|Out-Null
if ($parseErrors.Count) { throw "PowerShell syntax error: $($parseErrors[0].Message). No changes made." }
Write-Host 'Preview OK: JPEG paths, preview control, event handler, and syntax checked.' -ForegroundColor Green
if (-not $Apply) { Write-Host 'No files changed.';return }
$backups=Join-Path $root '_local_builds\patch_backups'
New-Item -ItemType Directory -Force -Path $backups|Out-Null
$backup=Join-Path $backups ('Install-HarikiriSaisei.pre-cover-restore-'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'.ps1')
Copy-Item -LiteralPath $file -Destination $backup
try { [IO.File]::WriteAllText($file,$source,[Text.UTF8Encoding]::new($true)) }
catch { Copy-Item -LiteralPath $backup -Destination $file -Force;throw }
Write-Host "Artwork handler restored. Backup: $backup" -ForegroundColor Green
Write-Host 'No ROMs, builds, or installed games changed.'
