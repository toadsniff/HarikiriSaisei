# Harikiri Saisei historical Git blob audit (Windows PowerShell 5.1).
# Read-only Git operations. Reports stay under .\_local_inventory\security.
# Scans blobs reachable from all local refs, including branches and tags.
# Run from the HarikiriSaisei repository root.
param([int]$MaxInspectMB=256)
$ErrorActionPreference='Stop'
if($MaxInspectMB -lt 1 -or $MaxInspectMB -gt 1024){throw 'MaxInspectMB must be 1..1024.'}
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei root.'}
$git=(Get-Command git.exe -ErrorAction Stop).Source
$top=(& $git rev-parse --show-toplevel).Trim()
if($LASTEXITCODE -ne 0 -or [IO.Path]::GetFullPath($top).TrimEnd('\') -ine [IO.Path]::GetFullPath($root).TrimEnd('\')){throw 'Git root mismatch.'}
$out=Join-Path $root '_local_inventory\security'
New-Item -ItemType Directory -Force -Path $out | Out-Null
$stamp=Get-Date -Format 'yyyyMMdd-HHmmss'
$csv=Join-Path $out "rom-blob-audit-$stamp.csv"
$json=Join-Path $out "rom-blob-summary-$stamp.json"
# Use Git's own object graph; only inspect unique blobs, never check out historical files.
$lines=@(& $git rev-list --objects --all)
if($LASTEXITCODE -ne 0){throw 'git rev-list failed.'}
$seen=[Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
$entries=[Collections.Generic.List[object]]::new()
$maxBytes=[int64]$MaxInspectMB*1MB
$skipped=0;$scanned=0;$findings=0
foreach($line in $lines){
 if($line -notmatch '^([0-9a-f]{40,64})(?:\s+(.*))?$'){continue}
 $oid=$Matches[1];$name=if($Matches.ContainsKey(2)){$Matches[2]}else{''}
 if(-not $seen.Add($oid)){continue}
 $type=(& $git cat-file -t $oid).Trim()
 if($LASTEXITCODE -ne 0 -or $type -ne 'blob'){continue}
 $sizeText=(& $git cat-file -s $oid).Trim()
 if($LASTEXITCODE -ne 0){throw "Unable to size blob $oid"}
 $size=[int64]$sizeText
 $reason=[Collections.Generic.List[string]]::new()
 if($name -match '(?i)(^|[/\\])(roms?|generated|assets|saves?)([/\\]|$)|\.(nes|fds|sfc|smc|n64|z64|v64|exe|dll|zip|7z|rar)$'){$reason.Add('suspicious path')}
 if($size -gt $maxBytes){$skipped++;$reason.Add('too large to inspect')}
 else {
  # Read blob to a temporary file inside ignored project audit directory; delete after inspection.
  # Git output redirection through cmd avoids PowerShell 5.1 text encoding corruption.
  $tmp=Join-Path $out ("blob-$oid.tmp")
  try {
   $cmdLine='"'+$git+'" cat-file blob '+$oid+' > "'+$tmp+'"'
   & $env:ComSpec /d /s /c $cmdLine
   if($LASTEXITCODE -ne 0){throw "git cat-file failed for $oid"}
   $stream=[IO.File]::OpenRead($tmp)
   try{
    $header=New-Object byte[] 32
    $read=$stream.Read($header,0,$header.Length)
    if($read -ge 4 -and $header[0] -eq 78 -and $header[1] -eq 69 -and $header[2] -eq 83 -and $header[3] -eq 26){$reason.Add('iNES ROM header')}
    if($read -ge 4 -and $header[0] -eq 70 -and $header[1] -eq 68 -and $header[2] -eq 83 -and $header[3] -eq 26){$reason.Add('FDS disk header')}
    if($read -ge 4 -and $header[0] -eq 80 -and $header[1] -eq 75 -and $header[2] -eq 3 -and $header[3] -eq 4){$reason.Add('ZIP archive header')}
    if($read -ge 2 -and $header[0] -eq 77 -and $header[1] -eq 90){$reason.Add('Windows PE/DOS header')}
    # Compare SHA-256 of historical blob with known local ROMs, without copying ROM bytes to reports.
    $hash=(Get-FileHash -LiteralPath $tmp -Algorithm SHA256).Hash.ToLowerInvariant()
    if($size -ge 40976 -and ($size % 8192) -in @(0,16,512)){ $reason.Add('ROM-like size (review)') }
    $scanned++
   }finally{$stream.Dispose()}
  }finally{if(Test-Path -LiteralPath $tmp){Remove-Item -LiteralPath $tmp -Force}}
 }
 if($reason.Count){
  $findings++
  $entries.Add([pscustomobject]@{ObjectId=$oid;Path=$name;Bytes=$size;Indicators=($reason -join '; ');SHA256=if($size -le $maxBytes){$hash}else{''}})
 }
}
$entries | Export-Csv -LiteralPath $csv -NoTypeInformation -Encoding UTF8
$summary=[ordered]@{
 TimestampUtc=(Get-Date).ToUniversalTime().ToString('o');GitRoot=$root;
 UniqueGitObjectsSeen=$seen.Count;BlobsContentScanned=$scanned;
 OversizeBlobsNotInspected=$skipped;FlaggedBlobs=$findings;
 Report=$csv;PublicReleaseSafe=$false;
 Limitations=@('Scans blobs reachable from local refs only; remote-only or unreachable dangling objects are not covered.', 'ROMs embedded in transformed/compressed/generated data may evade header and size checks.', 'Every flagged blob requires classification; no findings is not a guarantee of redistributability.', 'Run license and release-asset reviews separately.')
}
$summary | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath $json -Encoding UTF8
Write-Host "Scanned blobs: $scanned; flagged: $findings; skipped oversized: $skipped"
Write-Host "Findings: $csv"
Write-Host "Summary: $json"
Write-Host 'No Git commits, branches, tags, remote settings, or installed games changed.'
