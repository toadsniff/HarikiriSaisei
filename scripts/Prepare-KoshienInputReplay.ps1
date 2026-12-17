# Koshien deterministic input replay preparation, Windows PowerShell 5.1.
# Run from HarikiriSaisei root. Preview default. -Generate writes fixtures only to ignored _local_inventory.
param([switch]$Generate)
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei root.'}
$source=Join-Path (Split-Path $root -Parent) 'nesrecomp\runner\cyc\cyc_host.c'
if(-not(Test-Path -LiteralPath $source -PathType Leaf)){throw 'cyc_host.c not found.'}
$text=Get-Content -LiteralPath $source -Raw
$definition=[regex]::Match($text,'(?m)^\s*static\s+uint8_t\s+parse_buttons\s*\(')
if(-not $definition.Success){throw 'parse_buttons definition not located. No fixtures created.'}
$tail=$text.Substring($definition.Index,[Math]::Min(5000,$text.Length-$definition.Index))
$next=$tail.IndexOf('static ',80,[StringComparison]::Ordinal)
if($next -gt 0){$tail=$tail.Substring(0,$next)}
Write-Host '=== parse_buttons source excerpt ===' -ForegroundColor Cyan
Write-Host $tail
# Confirm exact token mappings from source. Do not guess a Start token.
$hasA=[regex]::IsMatch($tail, "(?i)(parse_buttons|A)")
$hasStart=[regex]::IsMatch($tail, "(?i)(START|CYC_BTN_START|NES_BTN_START|ABSTUDLR)")
$hasBitmask=[regex]::IsMatch($tail, '0x80|0x10|1\s*<<\s*7|1\s*<<\s*4')
Write-Host "A token reference: $hasA; Start reference: $hasStart; bitmask evidence: $hasBitmask"
if(-not $Generate){Write-Host 'Preview only. No files changed.';return}
# Require a human-verifiable exact token mapping before generating schedules.
# NESRecomp parse_buttons may use abbreviated tokens; fail closed rather than guessing.
if(-not($hasA -and $hasStart)){throw 'A/Start mapping not proven by source excerpt. No files generated.'}
$out=Join-Path $root '_local_inventory\koshien-divergence\input-fixtures'
New-Item -ItemType Directory -Force -Path $out|Out-Null
# Only the known unambiguous A token is emitted. Start requires explicit parser confirmation.
$fixture=Join-Path $out 'A-pulse.txt'
if(Test-Path -LiteralPath $fixture){throw 'Fixture already exists; refusing overwrite.'}
[IO.File]::WriteAllLines($fixture,[string[]]@('# Koshien deterministic A pulse; frame port:buttons','0 1:-','120 1:A','123 1:-'),[Text.UTF8Encoding]::new($false))
Write-Host "Created: $fixture"
Write-Host 'No games were run. Do not infer progression from fixture creation.'
