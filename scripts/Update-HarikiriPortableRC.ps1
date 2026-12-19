# Windows PowerShell 5.1 - guarded RC normalization update, creates a new test script.
[CmdletBinding()]
param([string]$Root = 'X:\Game Development\NES Recomp Projects\HarikiriSaisei')

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$src = Join-Path $Root 'scripts\Test-HarikiriPortableToolchain.ps1'
$dst = Join-Path $Root 'scripts\Test-HarikiriPortableToolchain-RC.ps1'

if (-not (Test-Path -LiteralPath $src -PathType Leaf)) { throw "Missing $src" }
if (Test-Path -LiteralPath $dst) { throw "Refusing overwrite: $dst" }

$text = [IO.File]::ReadAllText($src)
$prior = $text

function Replace-Once([string]$old, [string]$new) {
    $script:text = $script:text.Replace($old, $new)
    if ($script:text -eq $script:prior) { throw "Expected original fragment missing: $old" }
    $script:prior = $script:text
}

Replace-Once '$oldCMakeGenerator=$env:CMAKE_GENERATOR' (@'
$oldCMakeGenerator=$env:CMAKE_GENERATOR
$oldRC=$env:RC
'@)

$marker = 'Remove-Item Env:PYTHONHOME,Env:PYTHONPATH,Env:CC,Env:CXX,Env:CMAKE_GENERATOR -ErrorAction SilentlyContinue'
if ($text.Contains(" $marker")) { $marker = " $marker" }
Replace-Once $marker ($marker + "`r`n" + '$rcForward=if($paths.RC){$paths.RC.Replace(''\'',''/'')}else{$null}' + "`r`n" + 'if($rcForward){$env:RC=$rcForward}')

$startMatch = [regex]::Match($text, '(?m)^[ \t]*\$config=@\(')
if (-not $startMatch.Success) { throw 'CMake configuration block start not found' }
$start = $startMatch.Index

$endMatch = [regex]::Match($text.Substring($start), '(?m)^[ \t]*Run-CMake \$config ''configure''')
if (-not $endMatch.Success) { throw 'CMake configuration block end not found' }
$end = $start + $endMatch.Index

$newBlock = @'
$config=@('-S',$src,'-B',$buildDir,'-G','Ninja','-DCMAKE_BUILD_TYPE=Release',
 ('-DCMAKE_MAKE_PROGRAM:FILEPATH='+($paths.Ninja -replace '\\','/')),
 ('-DCMAKE_C_COMPILER:FILEPATH='+($paths.CC -replace '\\','/')),
 ('-DCMAKE_CXX_COMPILER:FILEPATH='+($paths.CXX -replace '\\','/')),
 ('-DCMAKE_RC_COMPILER:FILEPATH='+$rcForward),
 ('-DPython3_EXECUTABLE:FILEPATH='+($paths.Python -replace '\\','/')),
 ('-DNESRECOMP_RECOMP_UI:PATH='+($ui -replace '\\','/')))
'@

$text = $text.Substring(0, $start) + $newBlock + "`r`n" + $text.Substring($end)
$prior = $text

$pathRestore = 'env:PATH=$oldPath'
$restoreMatch = [regex]::Match($text, '(?m)^[ \t]*\$env:PATH=\$oldPath.*$')
if (-not $restoreMatch.Success) { throw 'PATH restore line not found' }
$text = $text.Insert($restoreMatch.Index + $restoreMatch.Length, "`r`n" + 'if($null -eq $oldRC){Remove-Item Env:RC -ErrorAction SilentlyContinue}else{$env:RC=$oldRC}')

[IO.File]::WriteAllText($dst, $text, [Text.UTF8Encoding]::new($false))
Write-Host "Created: $dst" -ForegroundColor Green
Write-Host 'Original test script unchanged. Run the -RC.ps1 copy.'