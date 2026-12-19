# Windows PowerShell 5.1 - isolated source staging, not a public installer.
[CmdletBinding()]
param(
 [string]$Root='X:\Game Development\NES Recomp Projects\HarikiriSaisei',
 [string]$NesRoot='X:\Game Development\NES Recomp Projects\nesrecomp',
 [switch]$Stage
)
$ErrorActionPreference='Stop'
Set-StrictMode -Version Latest
$root=(Resolve-Path -LiteralPath $Root).ProviderPath
$nes=(Resolve-Path -LiteralPath $NesRoot).ProviderPath
$ui=Join-Path $root 'recomp-ui'
$expected=@(
 @{Name='HarikiriSaisei';Path=$root;Commit='7c9ec3c087a629beb12b3feed870cea9fd24e56f'},
 @{Name='nesrecomp';Path=$nes;Commit='2d20903d2ad4fbf61b3cc86a51524a4782f485ee'},
 @{Name='recomp-ui';Path=$ui;Commit='cd56e05b7fc41c590b3fc583800bcbc881ae7f74'}
)
$modules=@('external/shared-cores/recomp-audio-core','external/shared-cores/recomp-diagnostics-core','external/shared-cores/recomp-input-core','external/shared-cores/recomp-mod-core','external/shared-cores/recomp-persistence-core','external/shared-cores/recomp-presentation-core','lib/recomp-net','lib/retcomm-rbengine')
foreach($m in $modules){$expected+=@{Name=$m;Path=(Join-Path $nes $m);Commit=''}}
$rows=@()
foreach($item in $expected){
 $path=$item.Path
 if(-not(Test-Path -LiteralPath $path -PathType Container)){throw "Missing source: $path"}
 $head=(& git.exe -C $path rev-parse HEAD)
 if($LASTEXITCODE -ne 0){throw "Cannot inspect Git: $path"}
 if($item.Commit -and $head -ne $item.Commit){throw "Revision mismatch: $($item.Name): $head"}
 $status=@(& git.exe -C $path status --porcelain --untracked-files=no)
 if($LASTEXITCODE -ne 0){throw "Cannot inspect status: $path"}
 if($status.Count){throw "Tracked changes in $($item.Name); refusing to stage"}
 $licenses=@(Get-ChildItem -LiteralPath $path -File | Where-Object {$_.Name -match '^(LICENSE|COPYING|NOTICE|PERMISSIONS)' } | Select-Object -ExpandProperty Name)
 $rows+= [pscustomobject]@{Name=$item.Name;Commit=$head;Source=$path;Licenses=$licenses}
}
$commands=@('cmake.exe','python.exe','git.exe','csc.exe','clang.exe','gcc.exe','cl.exe')
$tools=@(foreach($cmd in $commands){$found=Get-Command $cmd -ErrorAction SilentlyContinue;[pscustomobject]@{Command=$cmd;Path=if($found){$found.Source}else{''}}})
$report=[pscustomobject]@{ReleaseCandidate='v0.1.0-beta.2';Purpose='Private source staging; not release-ready';Repositories=$rows;Tools=$tools;PublicDistributionCleared=$false;CleanMachineTested=$false}
$report | ConvertTo-Json -Depth 8
if(-not $Stage){Write-Host 'PREVIEW ONLY. No source copied.' -ForegroundColor Green;return}
$base=Join-Path $root '_local_builds\beta2-source-staging'
New-Item -ItemType Directory -Force -Path $base | Out-Null
$out=Join-Path $base ('stage-'+(Get-Date -Format 'yyyyMMdd-HHmmss'))
New-Item -ItemType Directory -Path $out -ErrorAction Stop | Out-Null
$archive=Join-Path $out 'sources'
New-Item -ItemType Directory -Path $archive | Out-Null
foreach($row in $rows){
 $name=($row.Name -replace '[\\/]','_')
 $dest=Join-Path $archive $name
 New-Item -ItemType Directory -Path $dest | Out-Null
 $tar=Join-Path $out ($name+'.tar')
 & git.exe -C $row.Source archive --format=tar --output=$tar HEAD
 if($LASTEXITCODE -ne 0){throw "Archive failed: $($row.Name)"}
 & tar.exe -xf $tar -C $dest
 if($LASTEXITCODE -ne 0){throw "Extract failed: $($row.Name)"}
 Remove-Item -LiteralPath $tar
}
$report | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath (Join-Path $out 'provenance.json') -Encoding UTF8
Write-Host "PRIVATE STAGING COMPLETE: $out" -ForegroundColor Green
Write-Warning 'NOT a Windows installer. Do not publish: nested third-party licenses, toolchain rights, and ROM-derived-content checks are incomplete.'
