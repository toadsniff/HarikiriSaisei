# Harikiri Saisei - generic interpreter runtime feasibility gate.
# Read-only. Run from HarikiriSaisei project root in Windows PowerShell 5.1.
# Does not compile, run, modify, or package games or ROMs.
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei root.'}
$engine=Join-Path (Split-Path $root -Parent) 'nesrecomp'
$ui=Join-Path $root 'recomp-ui'
$files=@(
 'runner\cyc\project.cmake',
 'runner\cyc\cyc.cmake',
 'runner\cyc\CMakeLists.txt',
 'runner\cyc\cpu6502_interp.c',
 'runner\cyc\cyc_sdl.c',
 'runner\cyc\cyc_run.c',
 'runner\cyc\cyc_native_none.c',
 'recompiler\src\main_nes.c'
)
$patterns=@('cpu6502_interp','interp.only','interpreter','cyc_native_none','generated','nesrecomp_add_cycle_game','CYC_WITH_RECOMP_UI','NESRECOMP_RECOMP_UI','main\(','cyc_sdl_prelaunch')
$items=[Collections.Generic.List[object]]::new()
foreach($relative in $files){
 $path=Join-Path $engine $relative
 $exists=Test-Path -LiteralPath $path -PathType Leaf
 $hits=@()
 if($exists){
  $hits=@(Select-String -LiteralPath $path -Pattern $patterns | Select-Object -First 45 | ForEach-Object {
   [pscustomobject]@{Line=$_.LineNumber;Text=$_.Line.Trim()}
  })
 }
 $items.Add([pscustomobject]@{RelativePath=$relative;Exists=$exists;Matches=$hits})
}
$project=Join-Path $root 'Installer\Install-HarikiriSaisei.ps1'
$projectText=if(Test-Path -LiteralPath $project){Get-Content -LiteralPath $project -Raw}else{''}
$gitEngine=if(Test-Path -LiteralPath $engine){(& git -C $engine rev-parse HEAD 2>$null)}else{'not-found'}
$gitUI=if(Test-Path -LiteralPath $ui){(& git -C $ui rev-parse HEAD 2>$null)}else{'not-found'}
$report=[pscustomobject]@{
 TimestampUtc=(Get-Date).ToUniversalTime().ToString('o');
 EngineRoot=$engine;EngineCommit=$gitEngine;RecompUiCommit=$gitUI;
 EngineSource=$items;
 ExistingInstallerBuildsPerGame=($projectText -match 'nesrecomp_add_cycle_game');
 ExistingInstallerUsesCMake=($projectText -match 'Invoke-CMake');
 Decision='UNVERIFIED - generic runtime entrypoint and mapper/overlay wiring must be established before building a compiler-free installer';
 NextChecks=@(
  'Identify the ROM-independent cycle host CMake target and executable entrypoint.',
  'Verify interpreter-only execution can be forced for all five ROMs without generated game-specific code.',
  'Verify all five mapper/CHR paths, audio, saves, input and recomp-ui integration.',
  'Build one ROM-free Windows binary and inspect its provenance before private runtime testing.',
  'Only then replace the per-game compilation stage in a new installer branch.'
 );
 Limitations=@('A source search is not a successful generic runtime build.','Interpreter execution is not equivalent to native static recompilation.','User-provided ROMs and runtime redistribution rights still require verification.')
}
$out=Join-Path $root '_local_inventory\generic-runtime'
New-Item -ItemType Directory -Force -Path $out|Out-Null
$path=Join-Path $out ('feasibility-'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'.json')
$report|ConvertTo-Json -Depth 8|Set-Content -LiteralPath $path -Encoding UTF8
$items|Select-Object RelativePath,Exists,@{N='Matches';E={$_.Matches.Count}}|Format-Table -AutoSize
Write-Host "Report: $path"
Write-Host 'Read-only inspection complete. No game, installer, Git, or ROM changed.'
