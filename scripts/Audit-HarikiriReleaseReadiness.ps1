# Harikiri Saisei native installer release preflight. READ-ONLY against project.
# Windows PowerShell 5.1. Run from HarikiriSaisei root.
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei root.'}
$installer=Join-Path $root 'Installer\Install-HarikiriSaisei.ps1'
$wsf=Join-Path $root 'Installer\HarikiriSaisei.wsf'
$catalog=Join-Path $root 'Installer\games.json'
foreach($p in @($installer,$wsf,$catalog)){if(-not(Test-Path -LiteralPath $p -PathType Leaf)){throw "Missing: $p"}}
$text=Get-Content -LiteralPath $installer -Raw
$tokens=$null;$parseErrors=$null
[Management.Automation.Language.Parser]::ParseInput($text,[ref]$tokens,[ref]$parseErrors)|Out-Null
$games=@(Get-Content -LiteralPath $catalog -Raw|ConvertFrom-Json|ForEach-Object {$_})
$ids=@('stadium','stadium88','heisei','stadium3','koushien')
$gameChecks=@(foreach($id in $ids){
 $g=@($games|Where-Object {[string]$_.id -eq $id})
 [pscustomobject]@{Game=$id;CatalogEntryUnique=($g.Count -eq 1);ValidSHA256=($g.Count -eq 1 -and ([string]$g[0].sha256) -match '^[0-9a-fA-F]{64}$')}
})
$checks=[ordered]@{
 InstallerSyntax=($parseErrors.Count -eq 0)
 WSFPresent=$true
 FiveUniqueCatalogEntries=($games.Count -eq 5 -and @($gameChecks|Where-Object {-not $_.CatalogEntryUnique -or -not $_.ValidSHA256}).Count -eq 0)
 NativeCMakeBuild=($text -match 'Invoke-CMake' -and $text -match 'Build-PortableLauncher')
 NoActiveGenericInterpreterBackend=($text -notmatch 'Install-HarikiriGenericRuntime\s+-RomPath')
 CustomBranding=($text -match 'HARIKIRI SAISEI')
 DestinationUX=($text -match 'HARIKIRI_SIMPLE_DESTINATION_V3')
 KoshienSaveInitializerIntegrated=($text -match 'Initialize-KoshienSaveOnInstall')
 KoshienSaveTemplateValidated=$false
 CleanMachineTested=$false
 PublicBinaryRightsCleared=$false
}
$engine=Join-Path (Split-Path $root -Parent) 'nesrecomp'
$ui=Join-Path $root 'recomp-ui'
$git=@{}
foreach($item in @(@('Harikiri',$root),@('NESRecomp',$engine),@('RecompUI',$ui))){
 $name=$item[0];$dir=$item[1]
 if(Test-Path -LiteralPath (Join-Path $dir '.git')){
  $git[$name]=[pscustomobject]@{Commit=((& git -C $dir rev-parse HEAD 2>$null) -join '');Status=@(& git -C $dir status --short 2>$null)}
 }else{$git[$name]='Git metadata not found'}
}
$dependencies=@(foreach($name in @('cmake','git','python')){
 $cmd=Get-Command $name -ErrorAction SilentlyContinue
 [pscustomobject]@{Name=$name;Found=($null -ne $cmd);Path=if($cmd){$cmd.Source}else{''}}
})
$blocking=@('Koshien valid blank save template not proven or integrated.','Borderless/fullscreen slowdown and distorted audio unresolved.','Heisei graphics/palette discrepancy unresolved.','Clean-machine compiler/dependency provisioning not verified.','Public distribution rights for game-derived native output unresolved.')
$outDir=Join-Path $root '_local_inventory\release-readiness'
New-Item -ItemType Directory -Force -Path $outDir|Out-Null
$report=Join-Path $outDir ('native-release-audit-'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'.json')
[pscustomobject]@{
 TimeUtc=(Get-Date).ToUniversalTime().ToString('o');InstallerSHA256=(Get-FileHash -LiteralPath $installer -Algorithm SHA256).Hash;
 Checks=$checks;Games=$gameChecks;Git=$git;Dependencies=$dependencies;KnownBlockers=$blocking;
 ReleaseDecision='HOLD - not release-ready';NoGitMutation=$true
}|ConvertTo-Json -Depth 8|Set-Content -LiteralPath $report -Encoding UTF8
$checks.GetEnumerator()|ForEach-Object {[pscustomobject]@{Check=$_.Key;Passed=$_.Value}}|Format-Table -AutoSize
Write-Host "Report: $report" -ForegroundColor Green
Write-Host 'No files in Git, installations, ROMs or saves changed.'
