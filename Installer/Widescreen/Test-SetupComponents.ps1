# Self-contained developer checks. Uses arbitrary bytes, not an original ROM.
$ErrorActionPreference='Stop'
$scriptPath=Join-Path $PSScriptRoot 'Install-WidescreenTest.ps1'
$tokens=$null; $errors=$null
$ast=[System.Management.Automation.Language.Parser]::ParseFile($scriptPath,[ref]$tokens,[ref]$errors)
if($errors.Count){throw $errors[0].Message}
# Load function definitions without running the Windows install flow.
foreach($f in $ast.FindAll({param($node) $node -is [System.Management.Automation.Language.FunctionDefinitionAst]},$false)){
    . ([scriptblock]::Create($f.Extent.Text))
}
$work=Join-Path ([IO.Path]::GetTempPath()) ('HS component test '+[Guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $work | Out-Null
try{
    $fixture=Join-Path $work 'synthetic.dat'
    [IO.File]::WriteAllBytes($fixture,[byte[]](0..31))
    $sha=(Get-FileHash -LiteralPath $fixture -Algorithm SHA256).Hash.ToLowerInvariant()
    $catalog=Join-Path $work 'games.json'
    @(@{id='other';title='Other test';sha256=('0'*64)},@{id='fixture';title='Fixture';sha256=$sha}) | ConvertTo-Json | Set-Content -LiteralPath $catalog
    $game=Get-MatchingGame $fixture $catalog
    if($game.id -isnot [string] -or $game.id -ne 'fixture' -or @($game).Count -ne 1){throw 'Catalog matching must return exactly one game'}
    try{[void](Get-MatchingGame $scriptPath $catalog);throw 'Wrong input accepted'}catch{if($_.Exception.Message -notlike 'ROM does not match*'){throw}}
    # Reproduce Windows PowerShell's non-enumerating ConvertFrom-Json array
    # behavior under PowerShell 7 as well as testing the native host behavior.
    if($PSVersionTable.PSVersion.Major -ge 7){
        & {
            function ConvertFrom-Json([string]$InputObject){
                Microsoft.PowerShell.Utility\ConvertFrom-Json -InputObject $InputObject -NoEnumerate
            }
            $single=Get-MatchingGame $fixture $catalog
            if($single.id -isnot [string] -or $single.id -ne 'fixture' -or @($single).Count -ne 1){
                throw 'Windows PowerShell 5.1 JSON array compatibility regression'
            }
            try{[void](Get-MatchingGame $scriptPath $catalog);throw 'Non-enumerating JSON accepted a wrong file'}catch{if($_.Exception.Message -notlike 'ROM does not match*'){throw}}
            $vsFixture='[{"installationPath":"C:\\Program Files\\VS","installationVersion":"18.0.0"}]'
            $entries=@(Read-JsonEntries $vsFixture)
            if($entries.Count -ne 1 -or $entries[0].installationPath -isnot [string]){throw 'VS discovery JSON nesting regression'}
        }
    }
    $duplicate=Join-Path $work 'duplicate.json'
    @(@{id='one';title='One';sha256=$sha},@{id='two';title='Two';sha256=$sha}) | ConvertTo-Json | Set-Content -LiteralPath $duplicate
    try{[void](Get-MatchingGame $fixture $duplicate);throw 'Ambiguous input accepted'}catch{if($_.Exception.Message -notlike 'ROM does not match exactly one*'){throw}}
    $engine=Join-Path $work 'Mock NESRecomp'
    foreach($relative in @('runner/cyc/project.cmake','runner/cyc/cyc_render.h','runner/cyc/cyc_video.h','runner/include/mod_runtime.h','tools/cyc/prepare_project.py','recompiler/CMakeLists.txt')){
        $file=Join-Path $engine $relative
        New-Item -ItemType Directory -Path (Split-Path -Parent $file) -Force | Out-Null
        New-Item -ItemType File -Path $file | Out-Null
    }
    if(!(Test-EngineFolder $engine)){throw 'Mock engine detection failed'}
    if((Find-ExistingFolder @((Join-Path $work 'missing'),$engine) ${function:Test-EngineFolder}) -ne $engine){throw 'Engine search failed'}
    $cart=Join-Path $work 'game.nes'
    [IO.File]::Copy($fixture,$cart,$false)
    $source=Join-Path $work 'source'
    New-TestProject $source $engine $cart 'fixture' (Join-Path $PSScriptRoot 'Mapped.c')
    $cmake=Get-Content -LiteralPath (Join-Path $source 'CMakeLists.txt') -Raw
    $cmCart=Convert-CMakePath $cart
    if(!$cmake.Contains("ROM [===[$cmCart]===]") -or !$cmake.Contains('target_sources(harikiri_wide_test PRIVATE Mapped.c)') -or !$cmake.Contains('if(NOT has_sdl)')){throw 'CMake project mismatch'}
    try{[void](Convert-CMakePath 'invalid;path');throw 'Accepted delimiter'}catch{if($_.Exception.Message -notlike 'Choose paths*'){throw}}
    Write-TestLaunchers $work $game.title
    foreach($mode in @('Stock','Widescreen')){
        $launch=Get-Content -LiteralPath (Join-Path $work "Play-$mode.cmd") -Raw
        $value=if($mode -eq 'Stock'){'0'}else{'1'}
        if(!$launch.Contains("HARIKIRI_MAPPED_WIDE=$value") -or !$launch.Contains('--no-save') -or !$launch.Contains("--config ""%~dp0$($mode.ToLowerInvariant()).ini""")){throw "Launcher mismatch ($mode)"}
    }
    $compare=Get-Content -LiteralPath (Join-Path $work 'Capture-Comparison.cmd') -Raw
    if(!$compare.Contains('stock-frame.png') -or !$compare.Contains('wide-frame.png')){throw 'Comparison output mismatch'}
    $pwsh=(Get-Process -Id $PID).Path
    $probe=Invoke-ToolProbe $pwsh @('-NoProfile','-Command','exit 9')
    if($probe.ExitCode -ne 9){throw 'Native probe failure not reported'}
    $probe=Invoke-ToolProbe $pwsh @('-NoProfile','-Command','Write-Output probe-ok')
    if($probe.ExitCode -ne 0 -or $probe.Output.Trim() -ne 'probe-ok'){throw 'Native probe success not reported'}
    # If Python is installed, test the exact quote-free version probe.
    $python = @(Get-Command python.exe,python3,python -CommandType Application -ErrorAction SilentlyContinue | Where-Object { $_.Source -notmatch 'WindowsApps' } | Select-Object -First 1)
    if($python.Count){
        if($PSVersionTable.PSVersion.Major -ge 7){$PSNativeCommandArgumentPassing='Legacy'}
        $pythonCheck=Invoke-ToolProbe $python[0].Source @('--version')
        if($pythonCheck.ExitCode -eq 0 -and ($pythonCheck.Output+"`n"+$pythonCheck.Error) -match '(?m)^Python (\d+\.\d+\.\d+)' -and [version]$Matches[1] -ge [version]'3.11.0'){
            $detected=Find-Python $python[0].Source
            if(!$detected.Path -or [version]$detected.Version -lt [version]'3.11.0'){throw 'Python discovery failed'}
            Write-Host "Python version probe passed ($($detected.Version))"
        }
    }
    $log=Join-Path $work 'stdout.log'
    Invoke-LoggedBuild $pwsh @('-NoProfile','-Command','Write-Output component-log') $log
    if((Get-Content -LiteralPath $log -Raw).Trim() -ne 'component-log'){throw 'Log verification failed'}
    try{Invoke-LoggedBuild $pwsh @('-NoProfile','-Command','exit 3') (Join-Path $work 'failure.log');throw 'Failure accepted'}catch{if($_.Exception.Message -notlike 'Command failed with exit code 3*'){throw}}
    if((Get-FileHash -LiteralPath $fixture -Algorithm SHA256).Hash.ToLowerInvariant() -ne $sha){throw 'Original test input changed'}
    Write-Host 'PASS: single-entry catalog matching (normal and Windows PowerShell 5.1 array semantics), rejection, native tool probes, engine detection, CMake generation, path protection, separate launchers and build logging.' -ForegroundColor Green
}finally{
    Remove-Item -LiteralPath $work -Recurse -Force
}
