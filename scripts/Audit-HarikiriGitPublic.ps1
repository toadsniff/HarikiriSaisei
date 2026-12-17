# Read-only Git publication audit for Harikiri Saisei (Windows PowerShell 5.1).
# Runs in the project root. Does NOT commit, push, change visibility or rewrite history.
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if ((Split-Path $root -Leaf) -ne 'HarikiriSaisei') { throw 'Run from the HarikiriSaisei root.' }
$git=(Get-Command git -ErrorAction Stop).Source
function Git([string[]]$Arguments) {
 $result=@(& $git @Arguments 2>&1)
 if($LASTEXITCODE -ne 0){throw "Git command failed ($LASTEXITCODE): git $($Arguments -join ' ')"}
 return @($result | ForEach-Object {[string]$_})
}
$top=(Git @('rev-parse','--show-toplevel') | Select-Object -First 1)
if([IO.Path]::GetFullPath($top).TrimEnd('\') -ine [IO.Path]::GetFullPath($root).TrimEnd('\')) { throw "Git root mismatch: $top" }
$out=Join-Path $root '_local_inventory\public-audit'
New-Item -ItemType Directory -Force -Path $out|Out-Null
$stamp=Get-Date -Format 'yyyyMMdd-HHmmss'
$reportPath=Join-Path $out "audit-$stamp.json"
$tracked=@(Git @('ls-files','--cached'))
$historyObjects=@(Git @('rev-list','--objects','--all'))
$historyNames=@($historyObjects | Where-Object {$_ -match '^[0-9a-f]{40,64}\s+'} | ForEach-Object {$_ -replace '^[0-9a-f]{40,64}\s+',''})
$working=@(Git @('status','--porcelain=v1','--untracked-files=all'))
$pattern='(?i)(^|[/\\])(roms?|saves?|diagnostics|_local_builds|_local_inventory|private|secrets?|\.env)([/\\]|$)|\.(nes|fds|sfc|smc|z64|n64|v64|sav|srm|state|dmp|pdb|exe|dll|zip|7z|rar|key|pem|pfx)$|credential|access.token|api.key|password|secret'
$trackedFlags=@($tracked | Where-Object {$_ -match $pattern} | Sort-Object -Unique)
$historyFlags=@($historyNames | Where-Object {$_ -match $pattern} | Sort-Object -Unique)
$untrackedFlags=@($working | Where-Object {$_ -match '^\?\?' -and $_ -match $pattern})
# Inspect current source for likely secret assignments; report filenames/counts only, not values.
$secretPattern='(?i)(github_pat_|ghp_|gho_|ghu_|ghs_|ghr_|AKIA[0-9A-Z]{16}|-----BEGIN (RSA |EC |OPENSSH )?PRIVATE KEY-----|(?:api[_-]?key|secret|token|password|client[_-]?secret)\s*[:=]\s*["''][^"'']{8,})'
$currentSecretFiles=@()
foreach($f in $tracked){
 if($f -match '\.(ps1|psm1|wsf|json|ya?ml|md|txt|ini|config|xml|py|c|h|cpp|cs|cmake|bat|cmd)$' -and $f -notmatch $pattern){
  $path=Join-Path $root $f
  if(Test-Path -LiteralPath $path -PathType Leaf){
   $info=Get-Item -LiteralPath $path
   if($info.Length -le 2097152){
    try{if([regex]::IsMatch([IO.File]::ReadAllText($path),$secretPattern)){$currentSecretFiles+=$f}}catch{}
   }
  }
 }
}
$gitleaks=Get-Command gitleaks -ErrorAction SilentlyContinue
$scanner='not-run'
if($gitleaks){
 $scanner='available-not-run: use pinned/version-specific gitleaks git scan across all refs'
}
$submodules=@(Git @('submodule','status'))
$report=[ordered]@{
 TimestampUtc=(Get-Date).ToUniversalTime().ToString('o');GitRoot=$top;
 Head=(Git @('rev-parse','HEAD') | Select-Object -First 1);
 Branch=(Git @('branch','--show-current') | Select-Object -First 1);
 Remotes=@(Git @('remote','-v'));
 WorkingTreeStatus=$working;
 TrackedSensitivePathCandidates=$trackedFlags;
 HistoricalSensitivePathCandidates=$historyFlags;
 UntrackedSensitivePathCandidates=$untrackedFlags;
 CurrentSourceSecretPatternCandidates=$currentSecretFiles;
 Submodules=$submodules;
 HistoricalGitObjectsReviewedForNames=$historyObjects.Count;
 SecretScanner=$scanner;
 Limits=@('This is a path and current-file heuristic audit, not a full historical blob/content secret scan.', 'Deleted secrets can remain in Git history and tags.', 'Binary ROM data can be hidden under innocent filenames.', 'Review licensing, gitignored files, release assets, LFS and GitHub Actions logs separately.');
 PublicReleaseSafe=$false
}
$report|ConvertTo-Json -Depth 8|Set-Content -LiteralPath $reportPath -Encoding UTF8
Write-Host "Audit report: $reportPath"
Write-Host "Tracked suspicious paths: $($trackedFlags.Count)"
Write-Host "Historical suspicious paths: $($historyFlags.Count)"
Write-Host "Current source secret-pattern candidates: $($currentSecretFiles.Count)"
Write-Host "Working tree changes: $($working.Count)"
Write-Host 'PUBLICATION STATUS: NOT CLEARED. Full history-content scan and license review remain mandatory.' -ForegroundColor Yellow
Write-Host 'No Git objects, branches, commits, files, or GitHub settings were changed.'
