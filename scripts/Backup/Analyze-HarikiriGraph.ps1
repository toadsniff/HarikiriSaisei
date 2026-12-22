# Read-only source/build dependency analysis. Run from HarikiriSaisei root.
$ErrorActionPreference = 'Stop'
$root = (Get-Location).Path
if ((Split-Path $root -Leaf) -ne 'HarikiriSaisei') { throw 'Run from HarikiriSaisei root.' }
$workspace = Split-Path $root -Parent
$reports = Join-Path $root '_local_inventory'
$inventory = Get-ChildItem -LiteralPath $reports -Filter 'files-*.csv' -File | Sort-Object LastWriteTime -Descending | Select-Object -First 1
if (-not $inventory) { throw 'Existing inventory CSV not found. Do not rerun inventory; locate existing report.' }
$rows = @(Import-Csv -LiteralPath $inventory.FullName)
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$dest = Join-Path $reports "graph-analysis-$stamp.json"
$brief = Join-Path $reports "graph-analysis-$stamp.md"
$interesting = @('build.ps1','CMakeLists.txt','game.cfg','nesrecomp.exe','nes_game.exe')
$candidates = @($rows | Where-Object { $interesting -contains (Split-Path $_.RelativePath -Leaf) -or $_.RelativePath -match '(?i)mapper|runtime|generated|build\.bat|\.vcxproj$' } | Select-Object -First 250)
$inspections = @()
foreach ($r in $candidates) {
  $path = Join-Path $workspace $r.RelativePath
  if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { continue }
  $f = Get-Item -LiteralPath $path
  $hits = @()
  if ($f.Extension -in @('.ps1','.bat','.cmd','.txt','.cfg','.cpp','.c','.h','.md') -or $f.Name -eq 'CMakeLists.txt') {
    if ($f.Length -le 2MB) {
      $lineNo = 0
      foreach ($line in [System.IO.File]::ReadLines($f.FullName)) {
        $lineNo++
        if ($line -match '(?i)nesrecomp|cmake|mapper|generated|rom|clang|gcc|msbuild|ninja|bank|x1-0(05|17)|target_link_libraries|add_executable|error|failed') {
          $hits += [pscustomobject]@{ Line=$lineNo; Text=$line.Trim().Substring(0,[Math]::Min(220,$line.Trim().Length)) }
          if ($hits.Count -ge 35) { break }
        }
      }
    }
  }
  $inspections += [pscustomobject]@{ Path=$r.RelativePath; SHA256=$r.SHA256; Bytes=$f.Length; EvidenceLines=@($hits) }
}
$roms = @($rows | Where-Object { $_.RelativePath -match '(?i)\.nes$' } | ForEach-Object {
  [pscustomobject]@{ Path=$_.RelativePath; SHA256=$_.SHA256; MapperHeader=$_.NESHeader; Status='ROM observed; native compatibility unverified' }
})
$baseline = @($rows | Where-Object { $_.RelativePath -ieq 'HarikiriPlayable\Release\nes_game.exe' })
$edges = @(
  [pscustomobject]@{ From='ROM variants'; To='SHA-256 catalog'; Relation='identified-by'; Evidence='observed inventory' },
  [pscustomobject]@{ From='HarikiriRecomp/build.ps1'; To='Recompilation toolchain'; Relation='invokes-to-be-inspected'; Evidence='inferred until source lines inspected' },
  [pscustomobject]@{ From='HarikiriPlayable/Release/nes_game.exe'; To='First-game baseline'; Relation='candidate-artifact'; Evidence='observed file, gameplay user-reported' },
  [pscustomobject]@{ From='Mapper 80 games'; To='Mapper 80 runtime'; Relation='requires'; Evidence='inferred from header' },
  [pscustomobject]@{ From='Mapper 82 games'; To='Mapper 82 runtime'; Relation='requires'; Evidence='inferred from header' },
  [pscustomobject]@{ From='Verified builds'; To='WSF installer'; Relation='prerequisite'; Evidence='design requirement' }
)
$result = [pscustomobject]@{
  GeneratedUtc=(Get-Date).ToUniversalTime().ToString('o'); SourceInventory=$inventory.Name;
  ROMs=$roms; BaselineArtifact=$baseline; InspectedFiles=$inspections; DependencyEdges=$edges;
  DecisionGates=@('Reproduce first-game build without touching baseline','Determine actual mapper 80 and 82 support from runtime code','Create separate build recipes and smoke tests','Implement installer only for verified recipes');
  Scope='Read-only; existing files and builds not modified'
}
$result | ConvertTo-Json -Depth 9 | Set-Content -LiteralPath $dest -Encoding UTF8
$md = @('# Harikiri Saisei graph analysis', '',"Inventory: $($inventory.Name)","ROM records: $($roms.Count)","Inspected candidate files: $($inspections.Count)",'','## Source/build evidence')
foreach ($item in $inspections) {
  $md += "### $($item.Path)"
  foreach ($hit in $item.EvidenceLines) { $md += "- L$($hit.Line): ``$($hit.Text)``" }
}
$md += @('','## Gates','1. Preserve and reproduce first-game baseline.','2. Verify mapper 80 and 82 runtime implementations.','3. Batch builds in isolated directories.','4. Test launch and gameplay separately from compile.','5. Enable installer per verified game.')
$md | Set-Content -LiteralPath $brief -Encoding UTF8
Write-Host 'Graph/source audit completed. No builds or ROMs modified.'
Write-Host "JSON: $dest"
Write-Host "Review: $brief"
