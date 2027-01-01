@echo off
setlocal
pushd "%~dp0" || exit /b 1
set "CSC=%SystemRoot%\Microsoft.NET\Framework64\v4.0.30319\csc.exe"
set "PS=%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe"
set "DEST=out\%RANDOM%-%RANDOM%"
if exist "%DEST%" goto error
mkdir "%DEST%" || goto error
set "FLAGS=/nologo /codepage:65001 /target:winexe /platform:x64 /optimize+ /reference:System.Windows.Forms.dll /reference:System.Drawing.dll /reference:System.IO.Compression.dll"
"%CSC%" %FLAGS% /out:"%DEST%\DisplaySettings.exe" Catalog.cs Launcher.cs
if errorlevel 1 goto error
"%PS%" -NoProfile -NonInteractive -Command "$ErrorActionPreference='Stop'; Add-Type -AssemblyName System.IO.Compression.FileSystem; $z=[IO.Compression.ZipFile]::Open([IO.Path]::GetFullPath((Join-Path $env:DEST 'Payload.zip')),'Create');try{foreach($line in (Get-Content -LiteralPath payload.sha256)){ $pair=$line -split '  ',2; $f=Join-Path 'Payload' $pair[1]; if((Get-FileHash -LiteralPath $f -Algorithm SHA256).Hash -ne $pair[0]){throw $f}; [void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile($z,[IO.Path]::GetFullPath($f),$pair[1]) };[void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile($z,[IO.Path]::GetFullPath((Join-Path $env:DEST 'DisplaySettings.exe')),'common/DisplaySettings.exe')}finally{$z.Dispose()}"
if errorlevel 1 goto error
"%CSC%" %FLAGS% /resource:"%DEST%\Payload.zip",Payload /out:"%DEST%\Installer.exe" Catalog.cs Engine.cs Setup.cs
if errorlevel 1 goto error
echo Built "%CD%\%DEST%\Installer.exe"
popd
pause
exit /b 0
:error
echo Build stopped. Check the message above.
popd
pause
exit /b 1
