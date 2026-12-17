Harikiri Saisei two-executable launcher refactor - experimental

Files:
  Build-PortableLauncher-Refactored.ps1
  Apply-HarikiriLauncherRefactor.ps1

Copy BOTH into HarikiriSaisei\Scripts\.
From HarikiriSaisei root:
  powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".\Scripts\Apply-HarikiriLauncherRefactor.ps1"
  powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".\Scripts\Apply-HarikiriLauncherRefactor.ps1" -Apply

Then start installer:
  wscript.exe ".\Installer\HarikiriSaisei.wsf"

Newly installed games:
  Harikiri Settings.exe = opens settings on demand; Save & Start Game writes config and starts Start-Harikiri.exe ONCE.
  Start-Harikiri.exe = no settings UI; reads saved native config, supplies embedded verified ROM, skips pre-game dashboard, holds per-game mutex, waits for one native process.
  Installer completion Start game -> Harikiri Settings.exe.
  Existing ordinary shortcuts -> Start-Harikiri.exe when supported by the existing installer.

No 'do not show next startup' checkbox; settings never opens from Start-Harikiri.exe.
ROM-containing launchers must remain private; do not distribute or commit generated binaries.

Important: This is source refactoring, not a Windows-tested release. Preview validates PowerShell syntax; generated C# compilation and actual runtime must be verified by one fresh Stadium 3 install.
Do not overwrite existing installed games or saves. Backups of both project source files are saved under _local_builds\patch_backups.
