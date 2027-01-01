# Local developer test installer. No game binaries or ROMs are supplied.
[CmdletBinding()]
param(
    [string]$RomPath,
    [string]$EngineRoot,
    [string]$UiRoot,
    [string]$TestRoot,
    [string]$CMakePath,
    [string]$PythonPath,
    [switch]$NoOpen
)
$ErrorActionPreference = 'Stop'
$ExpectedEngine = '2d20903d2ad4fbf61b3cc86a51524a4782f485ee'

function Read-JsonEntries([string]$Json) {
    # Windows PowerShell 5.1 returns a JSON array as a single pipeline object.
    # Assign it first and enumerate explicitly, avoiding @(... | ConvertFrom-Json).
    $decoded = ConvertFrom-Json -InputObject $Json
    foreach ($entry in $decoded) {
        if ($null -ne $entry) { Write-Output $entry }
    }
}

function Get-MatchingGame([string]$Path, [string]$CatalogPath) {
    if (!(Test-Path -LiteralPath $Path -PathType Leaf)) { throw "ROM file not found: $Path" }
    $hash = (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLowerInvariant()
    $catalog = @(Read-JsonEntries (Get-Content -LiteralPath $CatalogPath -Raw))
    $gameMatches = @(foreach ($entry in $catalog) {
        if ($entry.id -isnot [string] -or $entry.id -notmatch '^[a-z0-9]+$' -or
            $entry.title -isnot [string] -or $entry.sha256 -isnot [string] -or
            $entry.sha256 -notmatch '^[a-fA-F0-9]{64}$') {
            throw 'Invalid Harikiri catalog entry. Re-extract the complete preview ZIP.'
        }
        if ($entry.sha256 -eq $hash) { $entry }
    })
    if ($gameMatches.Count -ne 1) { throw "ROM does not match exactly one supported original revision. SHA-256: $hash" }
    return $gameMatches[0]
}

function Test-EngineFolder([string]$Path) {
    if (!$Path) { return $false }
    foreach ($relative in @('runner/cyc/project.cmake','runner/cyc/cyc_render.h','runner/cyc/cyc_video.h','runner/include/mod_runtime.h','tools/cyc/prepare_project.py','recompiler/CMakeLists.txt')) {
        if (!(Test-Path -LiteralPath (Join-Path $Path $relative) -PathType Leaf)) { return $false }
    }
    return $true
}

function Test-UiFolder([string]$Path) {
    if (!$Path) { return $false }
    foreach ($relative in @('recomp_ui.cmake','src/recomp_runtime_ui.h','src/recomp_launcher.h')) {
        if (!(Test-Path -LiteralPath (Join-Path $Path $relative) -PathType Leaf)) { return $false }
    }
    return $true
}

function Find-ExistingFolder([string[]]$Candidates, [scriptblock]$Validator) {
    foreach ($candidate in $Candidates) {
        if ($candidate -and (& $Validator $candidate)) { return (Resolve-Path -LiteralPath $candidate).ProviderPath }
    }
}

function Select-OriginalRom {
    Add-Type -AssemblyName System.Windows.Forms
    [Windows.Forms.Application]::EnableVisualStyles()
    $dialog = New-Object Windows.Forms.OpenFileDialog
    try {
        $dialog.Title = 'Select your original Harikiri Stadium or another supported ROM'
        $dialog.Filter = 'NES/Famicom cartridge (*.nes)|*.nes'
        $dialog.Multiselect = $false
        $dialog.CheckFileExists = $true
        $gamesFolder = Join-Path ($env:SystemDrive + '\') 'Games'
        if (Test-Path -LiteralPath $gamesFolder -PathType Container) { $dialog.InitialDirectory = $gamesFolder }
        if ($dialog.ShowDialog() -ne [Windows.Forms.DialogResult]::OK) { return }
        return $dialog.FileName
    } finally { $dialog.Dispose() }
}

function Select-EngineFolder {
    Add-Type -AssemblyName System.Windows.Forms
    $dialog = New-Object Windows.Forms.FolderBrowserDialog
    try {
        $dialog.Description = 'Choose your existing NESRecomp source folder (the folder containing runner and recompiler)'
        $dialog.ShowNewFolderButton = $false
        if ($dialog.ShowDialog() -ne [Windows.Forms.DialogResult]::OK) { return }
        return $dialog.SelectedPath
    } finally { $dialog.Dispose() }
}

function Get-ApplicationPaths([string]$Name) {
    return @(Get-Command $Name -CommandType Application -All -ErrorAction SilentlyContinue | ForEach-Object { $_.Source })
}

function Invoke-ToolProbe([string]$Exe, [string[]]$Arguments) {
    # Probe errors may be raised as NativeCommandError in Windows PowerShell.
    # Preserve stdout for parsing and let the caller try another candidate.
    $previous = $ErrorActionPreference
    try {
        $ErrorActionPreference = 'Continue'
        $global:LASTEXITCODE = -1
        $lines = @(& $Exe @Arguments 2>&1)
        $code = $LASTEXITCODE
        $stdout = @($lines | Where-Object { $_ -isnot [System.Management.Automation.ErrorRecord] } | ForEach-Object { [string]$_ })
        $stderr = @($lines | Where-Object { $_ -is [System.Management.Automation.ErrorRecord] } | ForEach-Object { [string]$_ })
        return [pscustomobject]@{ ExitCode=$code; Output=($stdout -join "`n"); Error=($stderr -join "`n") }
    } catch {
        return [pscustomobject]@{ ExitCode=-1; Output=''; Error=$_.Exception.Message }
    } finally {
        $ErrorActionPreference = $previous
    }
}

function Get-VisualStudio {
    $vswhere = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio\Installer\vswhere.exe'
    if (!(Test-Path -LiteralPath $vswhere -PathType Leaf)) { throw 'Visual Studio Installer (vswhere.exe) not found. Install the Desktop development with C++ workload and Windows SDK.' }
    $probe = Invoke-ToolProbe $vswhere @('-latest','-products','*','-requires','Microsoft.VisualStudio.Component.VC.Tools.x86.x64','-format','json','-utf8')
    if ($probe.ExitCode -ne 0) { throw "Visual Studio discovery failed (exit $($probe.ExitCode)). $($probe.Error)" }
    $inst = @(Read-JsonEntries $probe.Output)
    if ($inst.Count -ne 1 -or $inst[0].installationPath -isnot [string] -or !$inst[0].installationPath) { throw 'Visual Studio C++ tools not found. Select Desktop development with C++ and a Windows SDK in Visual Studio Installer.' }
    $major = ([version]$inst[0].installationVersion).Major
    $generator = switch ($major) {
        17 { 'Visual Studio 17 2022' }
        18 { 'Visual Studio 18 2026' }
        default { throw "Unsupported Visual Studio major version: $major. Use the existing VS 2022 or VS 2026 toolchain." }
    }
    return [pscustomobject]@{ Root = $inst[0].installationPath; Generator = $generator; Version = $inst[0].installationVersion }
}

function Find-CMake([string]$Explicit, [string]$VisualStudioRoot, [string]$Generator) {
    if ($Explicit) {
        $paths = @($Explicit)
    } else {
        $paths = @(Get-ApplicationPaths 'cmake.exe')
        $paths += Join-Path $env:ProgramFiles 'CMake/bin/cmake.exe'
        $paths += Join-Path $VisualStudioRoot 'Common7/IDE/CommonExtensions/Microsoft/CMake/CMake/bin/cmake.exe'
    }
    foreach ($path in $paths) {
        if (!$path -or !(Test-Path -LiteralPath $path -PathType Leaf)) { continue }
        $probe = Invoke-ToolProbe $path @('--version')
        $versionText = ($probe.Output -split "`n" | Select-Object -First 1)
        if ($probe.ExitCode -eq 0 -and $versionText -match '^cmake version (\d+\.\d+\.\d+)') {
            $version = $Matches[1]
            if ([version]$version -ge [version]'3.20.0') {
                $help = Invoke-ToolProbe $path @('--help')
                if ($help.ExitCode -eq 0 -and $help.Output.Contains($Generator)) {
                    return [pscustomobject]@{ Path = (Resolve-Path -LiteralPath $path).ProviderPath; Version = $version }
                }
            }
        }
    }
    throw "No CMake 3.20+ executable supporting $Generator was found. Use your existing 4.x CMake toolchain or specify -CMakePath."
}

function Find-Python([string]$Explicit) {
    if ($Explicit) {
        $paths = @($Explicit)
    } else {
        $paths = @()
        foreach ($root in @('HKCU:\Software\Python\PythonCore','HKLM:\Software\Python\PythonCore')) {
            if (!(Test-Path $root)) { continue }
            foreach ($key in @(Get-ChildItem $root | Sort-Object PSChildName -Descending)) {
                $install = $key.OpenSubKey('InstallPath')
                if ($install) {
                    try {
                        $registered = $install.GetValue('ExecutablePath')
                        if ($registered) { $paths += $registered }
                        $registeredFolder = $install.GetValue('')
                        if ($registeredFolder) { $paths += Join-Path $registeredFolder 'python.exe' }
                    } finally { $install.Dispose() }
                }
            }
        }
        $paths += @(Get-ApplicationPaths 'python.exe' | Where-Object { $_ -notmatch 'WindowsApps' })
        $launcher = @(Get-ApplicationPaths 'py.exe' | Select-Object -First 1)
        if ($launcher.Count -gt 0) {
            $probe = Invoke-ToolProbe $launcher[0] @('-3','-c','import sys; print(sys.executable)')
            if ($probe.ExitCode -eq 0 -and $probe.Output.Trim()) { $paths += $probe.Output.Trim() }
        }
    }
    $attempts = @()
    foreach ($path in ($paths | Select-Object -Unique)) {
        if (!$path -or !(Test-Path -LiteralPath $path -PathType Leaf)) { continue }
        # Avoid Python -c code with embedded quotes (legacy PowerShell mangles them).
        $probe = Invoke-ToolProbe $path @('--version')
        $versionText = ($probe.Output + "`n" + $probe.Error)
        if ($probe.ExitCode -eq 0 -and $versionText -match '(?m)^Python (\d+\.\d+\.\d+)' -and [version]$Matches[1] -ge [version]'3.11.0') {
            $pythonVersion = $Matches[1]
            return [pscustomobject]@{ Path = (Resolve-Path -LiteralPath $path).ProviderPath; Version = $pythonVersion }
        }
        $attempts += "$path (exit $($probe.ExitCode)): $($versionText.Trim())"
    }
    $detail = if ($attempts.Count) { "`nChecked:`n" + ($attempts -join "`n") } else { '' }
    throw ("Python 3.11 or newer not found. Install it from python.org or supply its executable with -PythonPath." + $detail)
}

function Convert-CMakePath([string]$Path) {
    $value = $Path.Replace('\','/')
    if ($value -match ';|\]===\]|[\r\n]') { throw 'Choose paths without semicolons, newlines or CMake bracket delimiters.' }
    return $value
}

function New-TestProject([string]$Source, [string]$Engine, [string]$Cartridge, [string]$GameId, [string]$Compositor) {
    if ($GameId -notmatch '^[a-z0-9]+$') { throw 'Invalid game ID.' }
    New-Item -ItemType Directory -Path $Source -ErrorAction Stop | Out-Null
    Copy-Item -LiteralPath $Compositor -Destination (Join-Path $Source 'Mapped.c') -ErrorAction Stop
    $module = Convert-CMakePath (Join-Path $Engine 'runner/cyc/project.cmake')
    $rom = Convert-CMakePath $Cartridge
    $cmakeText = @"
cmake_minimum_required(VERSION 3.20)
project(HarikiriWidescreenTest LANGUAGES C CXX)
include([===[$module]===])
nesrecomp_add_cycle_game(harikiri_wide_test ROM [===[$rom]===] GAME_ID "$GameId" REGION NTSC)
target_sources(harikiri_wide_test PRIVATE Mapped.c)
get_target_property(has_sdl harikiri_wide_test NESRECOMP_CYC_SDL)
if(NOT has_sdl)
  message(FATAL_ERROR "SDL2 is required for the interactive widescreen test. Check your NESRecomp checkout.")
endif()
"@
    [IO.File]::WriteAllText((Join-Path $Source 'CMakeLists.txt'), $cmakeText)
}

function Invoke-LoggedBuild([string]$Exe, [string[]]$Arguments, [string]$Log) {
    $previous = $ErrorActionPreference
    try {
        $ErrorActionPreference = 'Continue'
        $global:LASTEXITCODE = -1
        & $Exe @Arguments 2>&1 | Tee-Object -FilePath $Log | Out-Host
        $result = $LASTEXITCODE
    } finally { $ErrorActionPreference = $previous }
    if ($result -ne 0) { throw "Command failed with exit code $result. See $Log" }
}

function Write-TestLaunchers([string]$Root, [string]$Title) {
    # These commands inherit settings only for the test process.
    $config = @('[Display]','Fullscreen = 0','WindowScale = 2','[Launcher]','SkipLauncher = 1')
    foreach ($mode in @('Stock','Widescreen')) {
        $wide = if ($mode -eq 'Widescreen') { '1' } else { '0' }
        $name = $mode.ToLowerInvariant()
        $config | Set-Content -LiteralPath (Join-Path $Root "$name.ini") -Encoding ASCII
        $body = @"
@echo off
setlocal DisableDelayedExpansion
title Harikiri Saisei - $mode test
set "HARIKIRI_MAPPED_WIDE=$wide"
set "NESRECOMP_NO_LAUNCHER=1"
set "HARIKIRI_GAME_TITLE=$Title - $mode test"
pushd "%~dp0runtime" || exit /b 1
if not exist "%~dp0cartridge\game.nes" (
  echo Local test cartridge missing. Run setup again.
  popd
  pause
  exit /b 1
)
"%~dp0runtime\harikiri_wide_test.exe" "%~dp0cartridge\game.nes" --no-save --config "%~dp0$name.ini" > "%~dp0logs\$name-play.log" 2>&1
set "RESULT=%ERRORLEVEL%"
popd
if not "%RESULT%"=="0" (
  echo Game exited with code %RESULT%. See logs\$name-play.log
  pause
)
exit /b %RESULT%
"@
        $body | Set-Content -LiteralPath (Join-Path $Root "Play-$mode.cmd") -Encoding ASCII
    }

    $probe = @'
@echo off
setlocal DisableDelayedExpansion
title Harikiri Saisei - Renderer comparison
set "NESRECOMP_NO_LAUNCHER=1"
pushd "%~dp0runtime" || exit /b 1
set "HARIKIRI_MAPPED_WIDE=0"
"%~dp0runtime\harikiri_wide_test.exe" "%~dp0cartridge\game.nes" --no-save --frames 120 --present-out "%~dp0logs\stock-frame.png" > "%~dp0logs\stock-probe.log" 2>&1
if errorlevel 1 goto failed
set "HARIKIRI_MAPPED_WIDE=1"
"%~dp0runtime\harikiri_wide_test.exe" "%~dp0cartridge\game.nes" --no-save --frames 120 --present-out "%~dp0logs\wide-frame.png" > "%~dp0logs\wide-probe.log" 2>&1
if errorlevel 1 goto failed
echo Comparison frames saved in the logs folder. Expect 256x240 and 426x240.
echo This checks initial rendering only. Enter a match to test the actual playing field.
popd
pause
exit /b 0
:failed
echo Comparison failed. View the two probe logs in the logs folder.
popd
pause
exit /b 1
'@
    $probe | Set-Content -LiteralPath (Join-Path $Root 'Capture-Comparison.cmd') -Encoding ASCII
}

function Get-EngineIdentity([string]$Path) {
    $git = @(Get-ApplicationPaths 'git.exe' | Select-Object -First 1)
    if ($git.Count -eq 0 -or !(Test-Path -LiteralPath (Join-Path $Path '.git'))) { return 'unrecorded' }
    $probe = Invoke-ToolProbe $git[0] @('-C',$Path,'rev-parse','HEAD')
    $rev = $probe.Output.Trim()
    if ($probe.ExitCode -ne 0 -or $rev -notmatch '^[0-9a-f]{40}$') { return 'unrecorded' }
    return $rev
}

$RunRoot = $null
try {
    if ($env:OS -ne 'Windows_NT' -or ![Environment]::Is64BitProcess) { throw 'Use 64-bit Windows with Windows PowerShell 5.1.' }
    $catalogPath = Join-Path (Split-Path -Parent $PSScriptRoot) 'games.json'
    $mappedPath = Join-Path $PSScriptRoot 'Mapped.c'
    if (!(Test-Path -LiteralPath $catalogPath -PathType Leaf) -or !(Test-Path -LiteralPath $mappedPath -PathType Leaf)) {
        throw 'Extract the complete widescreen preview branch ZIP before starting setup.'
    }
    Write-Host 'Harikiri Saisei - experimental mapped 16:9 test (setup revision 2)' -ForegroundColor Cyan
    Write-Host 'This builds locally into an isolated folder. Existing games and saves are not changed.'
    Write-Host 'Recommended first test: the original Kyuukyoku Harikiri Stadium.'
    if (!$RomPath) { $RomPath = Select-OriginalRom }
    if (!$RomPath) { Write-Host 'Cancelled. No files changed.'; exit 0 }
    $game = Get-MatchingGame $RomPath $catalogPath
    $RomPath = (Resolve-Path -LiteralPath $RomPath).ProviderPath
    Write-Host ("Identified: " + $game.title) -ForegroundColor Green
    if ($game.id -eq 'koushien') { Write-Warning 'Koushien uses a separate private initializer in the release build. This save-disabled test does not include it. Test Stadium first if Koushien cannot start.' }

    $project = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
    $parent = Split-Path -Parent $project
    if ($EngineRoot) {
        if (!(Test-EngineFolder $EngineRoot)) { throw "Invalid NESRecomp source folder: $EngineRoot" }
        $EngineRoot = (Resolve-Path -LiteralPath $EngineRoot).ProviderPath
    } else {
        $EngineRoot = Find-ExistingFolder @(
            $env:HARIKIRI_NESRECOMP_ROOT,
            'X:\Game Development\NES Recomp Projects\nesrecomp',
            (Join-Path $parent 'nesrecomp'),
            (Join-Path $project 'NESRecomp')
        ) ${function:Test-EngineFolder}
        if (!$EngineRoot) { $EngineRoot = Select-EngineFolder }
        if (!$EngineRoot) { Write-Host 'Cancelled. No files changed.'; exit 0 }
        if (!(Test-EngineFolder $EngineRoot)) { throw "Selected NESRecomp folder is incomplete: $EngineRoot" }
        $EngineRoot = (Resolve-Path -LiteralPath $EngineRoot).ProviderPath
    }

    if ($UiRoot -eq 'OFF') { $ui = 'OFF' }
    elseif ($UiRoot) {
        if (!(Test-UiFolder $UiRoot)) { throw "Invalid recomp-ui source folder: $UiRoot" }
        $ui = Convert-CMakePath ((Resolve-Path -LiteralPath $UiRoot).ProviderPath)
    } else {
        $detected = Find-ExistingFolder @(
            $env:HARIKIRI_RECOMP_UI_ROOT,
            'X:\Game Development\NES Recomp Projects\HarikiriSaisei\recomp-ui',
            (Join-Path $project 'recomp-ui'),
            (Join-Path $parent 'recomp-ui')
        ) ${function:Test-UiFolder}
        $ui = if ($detected) { Convert-CMakePath $detected } else { 'OFF' }
        if ($ui -eq 'OFF') { Write-Warning 'recomp-ui checkout not detected. Testing the SDL game view without the optional overlay UI.' }
    }

    $vs = Get-VisualStudio
    $cmake = Find-CMake $CMakePath $vs.Root $vs.Generator
    $python = Find-Python $PythonPath
    $engineRev = Get-EngineIdentity $EngineRoot
    if ($engineRev -ne $ExpectedEngine) { Write-Warning "Engine revision is $engineRev (expected $ExpectedEngine). The preview will use your existing checkout as it is. Any differences are recorded in the test manifest." }
    Write-Host "NESRecomp: $EngineRoot"
    Write-Host "CMake $($cmake.Version) / $($vs.Generator) / Python $($python.Version)"

    if (!$TestRoot) { $TestRoot = Join-Path $env:LOCALAPPDATA 'HS\WideTests' }
    $TestRoot = [IO.Path]::GetFullPath($TestRoot)
    $projectFull = [IO.Path]::GetFullPath($project).TrimEnd([char[]]@('\','/'))
    if ($TestRoot -eq $projectFull -or $TestRoot.StartsWith(($projectFull + [IO.Path]::DirectorySeparatorChar),[StringComparison]::OrdinalIgnoreCase)) {
        throw 'Choose a test root outside the source repository. Generated files and the local cartridge must remain private.'
    }
    if ($TestRoot -match ';|\]===\]|[\r\n]') { throw 'Choose a simpler test root path.' }
    if (!(Test-Path -LiteralPath $TestRoot -PathType Container)) {
        New-Item -ItemType Directory -Path $TestRoot -Force | Out-Null
    }
    $stamp = (Get-Date -Format 'yyyyMMdd-HHmmss') + '-' + [Guid]::NewGuid().ToString('N').Substring(0,6)
    $RunRoot = Join-Path $TestRoot ($game.id + '-' + $stamp)
    New-Item -ItemType Directory -Path $RunRoot | Out-Null
    $logs = Join-Path $RunRoot 'logs'
    $cartridgeDir = Join-Path $RunRoot 'cartridge'
    $source = Join-Path $RunRoot 'source'
    $build = Join-Path $RunRoot 'build'
    $runtime = Join-Path $RunRoot 'runtime'
    foreach ($dir in @($logs,$cartridgeDir)) { New-Item -ItemType Directory -Path $dir | Out-Null }
    $localRom = Join-Path $cartridgeDir 'game.nes'
    [IO.File]::Copy($RomPath, $localRom, $false)
    if ((Get-FileHash -LiteralPath $localRom -Algorithm SHA256).Hash.ToLowerInvariant() -ne $game.sha256) { throw 'Cartridge copy failed verification.' }
    New-TestProject $source $EngineRoot $localRom $game.id $mappedPath

    Write-Host "Test folder: $RunRoot" -ForegroundColor Cyan
    Write-Host 'Configuring native preview (may take several minutes)...'
    $configureArgs = @('-S',$source,'-B',$build,'-G',$vs.Generator,'-A','x64',
        ('-DCMAKE_GENERATOR_INSTANCE=' + $vs.Root),
        ('-DPython3_EXECUTABLE=' + $python.Path),
        ('-DNESRECOMP_RECOMP_UI=' + $ui),
        '-DNESRECOMP_DEV_UI=OFF','-DNESRECOMP_HEADLESS=OFF','-DFETCHCONTENT_FULLY_DISCONNECTED=ON',
        '-DNESRECOMP_GAME_VERSION=1.0.0-widescreen-preview',
        ('-DNESRECOMP_BUILD_REVISION=' + $engineRev))
    Invoke-LoggedBuild $cmake.Path $configureArgs (Join-Path $logs 'configure.log')

    Write-Host 'Compiling native runtime...'
    Invoke-LoggedBuild $cmake.Path @('--build',$build,'--config','Release','--target','harikiri_wide_test','--parallel','4') (Join-Path $logs 'build.log')
    $built = Join-Path $build 'Release\harikiri_wide_test.exe'
    if (!(Test-Path -LiteralPath $built -PathType Leaf)) { throw "Expected native runtime was not produced: $built" }
    $outputDir = Split-Path -Parent $built
    if (!(Test-Path -LiteralPath (Join-Path $outputDir 'SDL2.dll') -PathType Leaf)) { throw 'SDL2.dll was not staged beside the built runtime. Check build.log.' }

    New-Item -ItemType Directory -Path $runtime | Out-Null
    [IO.File]::Copy($built, (Join-Path $runtime 'harikiri_wide_test.exe'), $false)
    foreach ($dll in @(Get-ChildItem -LiteralPath $outputDir -Filter '*.dll' -File)) {
        [IO.File]::Copy($dll.FullName, (Join-Path $runtime $dll.Name), $false)
    }
    foreach ($dirName in @('assets','mods')) {
        $from = Join-Path $outputDir $dirName
        if (Test-Path -LiteralPath $from -PathType Container) { Copy-Item -LiteralPath $from -Destination (Join-Path $runtime $dirName) -Recurse -ErrorAction Stop }
    }
    $exeHash = (Get-FileHash -LiteralPath (Join-Path $runtime 'harikiri_wide_test.exe') -Algorithm SHA256).Hash.ToLowerInvariant()
    if ($exeHash -ne (Get-FileHash -LiteralPath $built -Algorithm SHA256).Hash.ToLowerInvariant()) { throw 'Installed runtime checksum mismatch.' }
    Write-TestLaunchers $RunRoot $game.title
    [ordered]@{
        version='1.0.0-widescreen-preview'
        setupRevision=2
        game=$game.id
        title=$game.title
        romSHA256=$game.sha256
        runtimeSHA256=$exeHash
        compositorSHA256=(Get-FileHash -LiteralPath $mappedPath -Algorithm SHA256).Hash.ToLowerInvariant()
        engineRevision=$engineRev
        expectedEngineRevision=$ExpectedEngine
        cmakeVersion=$cmake.Version
        pythonVersion=$python.Version
        visualStudioVersion=$vs.Version
        recompUi=($ui -ne 'OFF')
        gameplayVerified=$false
        saveDisabled=$true
    } | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $RunRoot 'test-manifest.json') -Encoding UTF8

    Write-Host ''
    Write-Host 'Test build installed.' -ForegroundColor Green
    Write-Host "Open $RunRoot"
    Write-Host 'Play-Stock.cmd      : original framing'
    Write-Host 'Play-Widescreen.cmd : experimental mapped 16:9'
    Write-Host 'Capture-Comparison.cmd : optional initial-frame comparison'
    Write-Host 'Both play modes disable cartridge saves. Please keep this private test folder local.'
    if (!$NoOpen) { Start-Process -FilePath 'explorer.exe' -ArgumentList ('"' + $RunRoot + '"') }
    exit 0
} catch {
    Write-Host ''
    Write-Host $_.Exception.Message -ForegroundColor Red
    if ($_.InvocationInfo -and $_.InvocationInfo.ScriptLineNumber) {
        Write-Host ("Setup source line: " + $_.InvocationInfo.ScriptLineNumber)
    }
    if ($RunRoot) { Write-Host "Private build files and logs are in: $RunRoot" }
    exit 1
}
