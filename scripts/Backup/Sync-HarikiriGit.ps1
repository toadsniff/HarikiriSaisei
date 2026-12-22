# Run from HarikiriSaisei repository root. Preserves existing local and remote history.
$ErrorActionPreference = 'Stop'
function Invoke-GitChecked([string[]]$ArgsList) {
  & git @ArgsList
  if ($LASTEXITCODE -ne 0) { throw "Git command failed: git $($ArgsList -join ' ')" }
}
if (-not (Test-Path .git)) { throw 'Run this from the HarikiriSaisei repository root.' }
$remote = (& git remote get-url origin).Trim()
if ($LASTEXITCODE -ne 0 -or $remote -ne 'https://github.com/toadsniff/HarikiriSaisei.git') { throw "Unexpected origin: $remote" }
$branch = (& git branch --show-current).Trim()
if ($branch -ne 'main') { throw "Expected main, found $branch" }
if ((& git status --porcelain).Count -gt 0) { throw 'Working tree not clean; commit or stash changes before syncing.' }
Invoke-GitChecked @('fetch','origin','main')
$remoteCommit = (& git rev-parse 'origin/main').Trim()
$localCommit = (& git rev-parse 'HEAD').Trim()
Write-Host "Local checkpoint: $localCommit"
Write-Host "Remote checkpoint: $remoteCommit"
# Protect both original commit IDs with local backup refs.
Invoke-GitChecked @('branch','backup/pre-github-sync', $localCommit)
Invoke-GitChecked @('branch','backup/github-before-sync', $remoteCommit)
$common = & git merge-base HEAD origin/main 2>$null
if ($LASTEXITCODE -ne 0) { $common = '' }
if (-not $common) {
  # Merge only the README from an independent remote history; stop on conflicts.
  & git -c core.editor=true merge --no-edit --no-ff --allow-unrelated-histories origin/main
} else {
  & git -c core.editor=true merge --no-edit --no-ff origin/main
}
if ($LASTEXITCODE -ne 0) {
  Write-Warning 'Merge stopped. Nothing was pushed. Inspect git status and resolve conflicts before proceeding.'
  exit 1
}
if ((& git status --porcelain).Count -gt 0) { throw 'Working tree is not clean after merge. Nothing pushed.' }
$tracked = @(& git ls-files)
$bad = @($tracked | Where-Object { $_ -match '(?i)(^|/)(roms|_local_inventory|_local_roms|_local_builds|release|debug|builds?)/|\.(nes|fds|zip|7z|rar|exe|dll|obj|pdb|sav)$' })
if ($bad.Count -gt 0) { Write-Host 'Unsafe tracked paths:'; $bad; throw 'Nothing pushed. Review tracked files.' }
Write-Host 'Safe tracked paths:'; $tracked
Invoke-GitChecked @('push','-u','origin','main')
Write-Host 'Sync and push completed successfully.'
Invoke-GitChecked @('status','--short')
Invoke-GitChecked @('log','-3','--oneline')

