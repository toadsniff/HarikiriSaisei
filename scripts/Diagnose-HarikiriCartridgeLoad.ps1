# Harikiri Saisei - reversible cartridge-load diagnostics for pinned NESRecomp.
# Windows PowerShell 5.1. Run from HarikiriSaisei project root.
# Default: preview. -Apply instruments only hw_machine.c; -Build builds cyc_window.
# -Rollback restores exact original from recorded backup (no overwrite without backup).
param([switch]$Apply,[switch]$Build,[switch]$Rollback)
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei project root.'}
$engine=Join-Path (Split-Path $root -Parent) 'nesrecomp'
$file=Join-Path $engine 'runner\cyc\hw_machine.c'
$backups=Join-Path $root '_local_builds\diagnostic-backups'
$record=Join-Path $backups 'cartridge-load-backup.json'
if(-not(Test-Path -LiteralPath $file -PathType Leaf)){throw "Missing source: $file"}
if($Rollback){
 if(-not(Test-Path -LiteralPath $record)){throw 'No recorded diagnostic backup.'}
 $info=Get-Content $record -Raw|ConvertFrom-Json
 if(-not(Test-Path -LiteralPath $info.Backup)){throw 'Recorded backup file missing.'}
 $current=(Get-FileHash $file -Algorithm SHA256).Hash
 if($current -ne $info.InstrumentedSHA256){throw 'Source changed since instrumentation; refusing automatic rollback.'}
 if(-not $Apply){Write-Host "Rollback preview: $($info.Backup)";return}
 Copy-Item $file (Join-Path $backups ('hw_machine.before-rollback-'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'.c'))
 Copy-Item -LiteralPath $info.Backup -Destination $file -Force
 if((Get-FileHash $file -Algorithm SHA256).Hash -ne $info.OriginalSHA256){throw 'Rollback hash mismatch.'}
 Write-Host 'Original hw_machine.c restored. Rebuild cyc_window before testing.' -ForegroundColor Green
 return
}
$text=Get-Content -LiteralPath $file -Raw
$marker='HARIKIRI_LOAD_DIAGNOSTIC_V1'
if(-not $text.Contains($marker)){
 $pattern='(?s)if\s*\(\s*!nes_cart_image\(image,\s*size,\s*&info\)\s*\|\|\s*!hw_cart_supports\(info\.mapper\)\s*\|\|\s*!nes_cart_variant_supported\(&info\)\s*\)\s*return false;'
 $matches=[regex]::Matches($text,$pattern)
 if($matches.Count -ne 1){throw "Expected one cartridge guard; found $($matches.Count). No changes made."}
 $replacement=@'
/* HARIKIRI_LOAD_DIAGNOSTIC_V1 - report rejection without changing acceptance. */
    if (!nes_cart_image(image, size, &info)) {
        fprintf(stderr, "[harikiri-load] nes_cart_image rejected (size=%zu)\n", size);
        return false;
    }
    fprintf(stderr, "[harikiri-load] mapper=%u submapper=%u prg=%u chr=%u prg_ram=%u prg_nvram=%u chr_ram=%u chr_nvram=%u four_screen=%u\n",
            (unsigned)info.mapper, (unsigned)info.submapper, (unsigned)info.prg_size,
            (unsigned)info.chr_size, (unsigned)info.prg_ram, (unsigned)info.prg_nvram,
            (unsigned)info.chr_ram, (unsigned)info.chr_nvram, (unsigned)info.four_screen);
    if (!hw_cart_supports(info.mapper)) {
        fprintf(stderr, "[harikiri-load] hw_cart_supports rejected mapper=%u\n", (unsigned)info.mapper);
        return false;
    }
    if (!nes_cart_variant_supported(&info)) {
        fprintf(stderr, "[harikiri-load] nes_cart_variant_supported rejected mapper=%u\n", (unsigned)info.mapper);
        return false;
    }
'@
 $updated=[regex]::Replace($text,$pattern,[System.Text.RegularExpressions.MatchEvaluator]{param($m) $replacement.TrimEnd()},1)
 if($updated -notmatch '(?m)^\s*#include\s*<stdio\.h>'){$updated="#include <stdio.h>`r`n"+$updated}
 Write-Host 'Preview: replace combined guard with separate checks and metadata diagnostics; same return behavior.'
 if(-not $Apply){Write-Host 'No files changed.';return}
 if(Test-Path $record){throw 'A previous backup record exists; rollback or archive it before applying again.'}
 New-Item -ItemType Directory -Force -Path $backups|Out-Null
 $backup=Join-Path $backups ('hw_machine.pre-load-diag-'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'.c')
 Copy-Item -LiteralPath $file -Destination $backup
 $originalHash=(Get-FileHash $file -Algorithm SHA256).Hash
 try{[IO.File]::WriteAllText($file,$updated,[Text.UTF8Encoding]::new($false))}
 catch{Copy-Item -LiteralPath $backup -Destination $file -Force;throw}
 $newHash=(Get-FileHash $file -Algorithm SHA256).Hash
 [pscustomobject]@{Backup=$backup;OriginalSHA256=$originalHash;InstrumentedSHA256=$newHash;EngineCommit=(& git -C $engine rev-parse HEAD)}|ConvertTo-Json|Set-Content $record -Encoding UTF8
 Write-Host "Instrumented source. Backup: $backup" -ForegroundColor Green
}else{Write-Host 'Diagnostic already present; no source change.'}
if($Build){
 $buildDir=Join-Path $root '_local_builds\generic-runtime'
 if(-not(Test-Path -LiteralPath (Join-Path $buildDir 'CMakeCache.txt'))){throw 'Existing generic-runtime CMake build not found.'}
 & cmake --build $buildDir --config Release --target cyc_window --parallel 4
 if($LASTEXITCODE -ne 0){throw "cyc_window build failed with exit code $LASTEXITCODE"}
 Write-Host 'Diagnostic cyc_window built. Run Stadium then Stadium 3 and capture console output.' -ForegroundColor Green
}
