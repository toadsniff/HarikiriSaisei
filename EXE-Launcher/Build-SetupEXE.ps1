# Run from the HarikiriSaisei repository root in Windows PowerShell 5.1.
# Builds a ROM-free EXE entry point; does not alter existing installer scripts.
$ErrorActionPreference='Stop'
$root=(Get-Location).Path
if((Split-Path $root -Leaf) -ne 'HarikiriSaisei'){throw 'Run from HarikiriSaisei root.'}
$source=Join-Path $root 'EXE-Launcher\HarikiriSaisei-Setup.cs'
$compiler=Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
if(-not(Test-Path -LiteralPath $source)){throw "Source missing: $source"}
if(-not(Test-Path -LiteralPath $compiler)){throw '64-bit .NET Framework C# compiler missing.'}
$destination=Join-Path $root 'HarikiriSaisei-Setup.exe'
if(Test-Path -LiteralPath $destination){throw 'Setup executable already exists; refusing to overwrite.'}
$psi=New-Object System.Diagnostics.ProcessStartInfo
$psi.FileName=$compiler
$psi.Arguments='/nologo /target:winexe /platform:x64 /optimize+ /out:"'+$destination+'" /reference:System.Windows.Forms.dll "'+$source+'"'
$psi.UseShellExecute=$false
$psi.CreateNoWindow=$true
$psi.RedirectStandardOutput=$true
$psi.RedirectStandardError=$true
$p=[Diagnostics.Process]::Start($psi)
$stdout=$p.StandardOutput.ReadToEnd()
$stderr=$p.StandardError.ReadToEnd()
$p.WaitForExit()
$exitCode=$p.ExitCode
$p.Dispose()
if($exitCode -ne 0 -or -not(Test-Path -LiteralPath $destination)){throw "C# compiler failed ($exitCode): $stdout $stderr"}
Write-Host "Built: $destination" -ForegroundColor Green
Write-Host "SHA256: $((Get-FileHash -LiteralPath $destination -Algorithm SHA256).Hash)"
Write-Host 'This EXE starts the existing Windows PowerShell installer; CMake, NESRecomp and other build dependencies are still required.'
