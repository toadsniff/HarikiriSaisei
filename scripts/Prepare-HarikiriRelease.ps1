# Harikiri Saisei v0.7.1-preview. Read-only audit by default.
# -StageSource creates release notes and an audited source ZIP under _local_builds.
# -Commit commits ONLY explicitly selected source files after manual review.
# -DraftRelease creates an UNPUBLISHED GitHub draft from an existing pushed tag.
param([switch]$StageSource,[switch]$Commit,[switch]$DraftRelease)
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei root.'}
$version='v0.7.1-preview.1'
$out=Join-Path $root '_local_builds\release-v0.7.1-preview.1'
New-Item -ItemType Directory -Force -Path $out|Out-Null
$git=(Get-Command git -ErrorAction Stop).Source
& $git rev-parse --is-inside-work-tree | Out-Null
$branch=(& $git branch --show-current)
$remote=(& $git remote -v)
$status=@(& $git status --short)
$tracked=@(& $git ls-files)
$danger='(?i)(^|[\\/])(roms?|_local_builds|_local_inventory|saves?|diagnostics|private|secrets?)([\\/]|$)|\.(nes|fds|sfc|smc|n64|z64|v64|sav|srm|state|dmp|pdb|exe|dll|zip|7z|rar)$|(^|[\\/])\.env($|\.)|token|credential'
$flagged=@($tracked | Where-Object { $_ -match $danger })
$untracked=@($status | Where-Object { $_ -match '^\?\?' })
$report=[ordered]@{
 Version=$version;TimeUtc=(Get-Date).ToUniversalTime().ToString('o');Branch=$branch;Remote=$remote;
 GitStatus=$status;TrackedSensitiveCandidates=$flagged;Untracked=$untracked;
 SourceZipCreated=$false;CommitCreated=$false;DraftCreated=$false;
 Note='Audit is filename-based, not a complete content/history/license review. Do not make public without full history review.'
}
$reportPath=Join-Path $out 'audit.json'
$report|ConvertTo-Json -Depth 7|Set-Content -LiteralPath $reportPath -Encoding UTF8
Write-Host "Version: $version; branch: $branch"
Write-Host "Tracked sensitive candidates: $($flagged.Count)"
if($flagged.Count){$flagged|ForEach-Object{Write-Warning $_}}
Write-Host "Git status entries: $($status.Count)"
Write-Host "Audit: $reportPath"
if($flagged.Count){throw 'Potential ROM/binary/sensitive files are tracked. Stop before commit, release, or visibility change.'}
if($StageSource){
 $allowed=@('Installer/','Scripts/','docs/','README.md','LICENSE','NOTICE','PERMISSIONS.md','.gitignore','.gitmodules','games.json')
 $selected=@($tracked | Where-Object {
  $f=$_.Replace('\\','/')
  $keep=$false
  foreach($a in $allowed){if($f -eq $a -or $f.StartsWith($a)){ $keep=$true;break }}
  $keep -and $f -notmatch $danger
 })
 if(-not $selected.Count){throw 'No safe tracked source files found for archive.'}
 Add-Type -AssemblyName System.IO.Compression.FileSystem
 $zip=Join-Path $out 'HarikiriSaisei-v0.7.1-preview.1-source.zip'
 if(Test-Path $zip){throw "Refusing to overwrite existing archive: $zip"}
 $archive=[IO.Compression.ZipFile]::Open($zip,[IO.Compression.ZipArchiveMode]::Create)
 try{
  foreach($relative in $selected){
   $full=Join-Path $root $relative
   if(-not(Test-Path -LiteralPath $full -PathType Leaf)){throw "Tracked file missing: $relative"}
   [IO.Compression.ZipFileExtensions]::CreateEntryFromFile($archive,$full,$relative.Replace('\\','/'))|Out-Null
  }
 }finally{$archive.Dispose()}
 $hash=(Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash
 Write-Host "Source-only archive: $zip"
 Write-Host "SHA256: $hash"
 Write-Warning 'This is a SOURCE ZIP, not a standalone Windows executable. It does not include ROMs or a full build toolchain.'
}
if($Commit){
 if($status.Count){throw 'Working tree is not clean. Review and stage desired source changes manually; no automatic commit performed.'}
 throw 'Commit not performed automatically: create/review release notes and explicitly stage approved files before committing.'
}
if($DraftRelease){
 $gh=Get-Command gh -ErrorAction Stop
 & gh auth status | Out-Null
 & $git rev-parse --verify "refs/tags/$version" | Out-Null
 $pushed=& $git ls-remote --tags origin "refs/tags/$version"
 if(-not $pushed){throw 'Release tag is not pushed to origin. No draft created.'}
 $notes=Join-Path $root 'RELEASE_NOTES-v0.7.1-preview.1.md'
 if(-not(Test-Path -LiteralPath $notes)){throw 'Reviewed release notes file missing. No draft created.'}
 & gh release create $version --draft --prerelease --verify-tag --title 'Harikiri Saisei v0.7.1 Preview 1' --notes-file $notes
 if($LASTEXITCODE -ne 0){throw 'GitHub draft creation failed.'}
 Write-Host 'UNPUBLISHED draft release created. No binaries uploaded. Repository visibility unchanged.'
}
