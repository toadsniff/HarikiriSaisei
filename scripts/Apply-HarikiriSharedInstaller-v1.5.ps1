# Harikiri Saisei v1.5 - guarded preflight for shared installer migration.
# Windows PowerShell 5.1; run from HarikiriSaisei project root.
# Does NOT apply incomplete patches. -Apply deliberately refuses until launcher contract is complete.
param([switch]$Apply)
$ErrorActionPreference = 'Stop'
$root = (Get-Location).Path
if ((Split-Path $root -Leaf) -ne 'HarikiriSaisei') { throw 'Run from HarikiriSaisei project root.' }
$installer = Join-Path $root 'Installer\Install-HarikiriSaisei.ps1'
$builder = Join-Path $root 'Installer\Build-PortableLauncher.ps1'
$catalog = Join-Path $root 'Installer\games.json'
foreach ($path in @($installer,$builder,$catalog)) {
    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { throw "Missing required file: $path" }
}
# ConvertFrom-Json emits each element of a top-level JSON array to the pipeline.
# Explicitly enumerate the top-level JSON array; Windows PowerShell 5.1 may
# wrap ConvertFrom-Json array output as one pipeline object.
$parsedCatalog = ConvertFrom-Json -InputObject (Get-Content -LiteralPath $catalog -Raw)
$entries = New-Object 'System.Collections.Generic.List[object]'
foreach ($gameEntry in $parsedCatalog) { $entries.Add($gameEntry) }
$names = @{
    stadium = 'HarikiriStadium.exe'
    stadium88 = 'HarikiriStadium88.exe'
    heisei = 'HarikiriHeisei.exe'
    stadium3 = 'HarikiriStadium3.exe'
    koushien = 'Koushien.exe'
}
if ($entries.Count -ne 5) { throw "Expected 5 games; found $($entries.Count)." }
$seen = @{}
foreach ($game in $entries) {
    $id = [string]$game.id
    if (-not $names.ContainsKey($id) -or $seen.ContainsKey($id)) { throw "Unknown or duplicate game ID: $id" }
    if ([string]$game.sha256 -notmatch '^[0-9a-fA-F]{64}$') { throw "Invalid ROM hash for $id" }
    $seen[$id] = $true
}
$installerText = Get-Content -LiteralPath $installer -Raw
$builderText = Get-Content -LiteralPath $builder -Raw
foreach ($anchor in @('HARIKIRI_KOSHIEN_13FD_PRIVATE_V1','HARIKIRI_KOSHIEN_V141_SAVE_PATH')) {
    if (-not $installerText.Contains($anchor)) { throw "Known-good Koushien anchor missing: $anchor" }
}
$required = @(
    [pscustomobject]@{Name='Installer shortcut';Text='$launch=Join-Path $installFolder '+"'Koushien.exe'";Source=$installerText},
    [pscustomobject]@{Name='Installer build output';Text='$launcherStage=Join-Path $installStage '+"'Koushien.exe'";Source=$installerText},
    [pscustomobject]@{Name='Launcher settings output';Text='$settingsExe=Join-Path $outDir '+"'DisplaySettings.exe'";Source=$builderText},
    [pscustomobject]@{Name='Embedded C# launcher reference';Text='string launcher=Path.Combine(Home,"Koushien.exe");';Source=$builderText}
)
foreach ($check in $required) {
    $count = ([regex]::Matches($check.Source,[regex]::Escape($check.Text))).Count
    if ($count -ne 1) { throw "$($check.Name): expected exactly one anchor, found $count." }
}
foreach ($path in @($installer,$builder)) {
    $tokens = $null; $parseErrors = $null
    [System.Management.Automation.Language.Parser]::ParseFile($path,[ref]$tokens,[ref]$parseErrors) | Out-Null
    if ($parseErrors.Count) { throw "PowerShell syntax failure in $path : $($parseErrors[0].Message)" }
}
Write-Host 'PASS: Five-game catalog and SHA-256 formats verified.' -ForegroundColor Green
Write-Host 'PASS: Existing Koushien save-path and initialization anchors verified.' -ForegroundColor Green
Write-Host 'PASS: Current PowerShell sources parse and expected hardcoded launcher anchors are located.' -ForegroundColor Green
foreach ($game in $entries) {
    Write-Host ("{0,-12} {1,-27} {2}" -f $game.id,$names[[string]$game.id],$game.title)
}
Write-Warning 'v1.5 is NOT build-ready: launcher generator still hardcodes Koushien.exe in embedded C#, and native game/overlay title hooks remain unpatched.'
if ($Apply) { throw 'APPLY BLOCKED: incomplete shared five-game launcher contract. No files modified.' }
Write-Host 'READ-ONLY PREFLIGHT COMPLETE. No files modified.' -ForegroundColor Green
