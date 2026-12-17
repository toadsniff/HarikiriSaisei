# Harikiri Saisei - Windows EXE entry point (preview)

This is a **ROM-free EXE launcher source kit**, not a compiled or tested Windows executable. It replaces the WSF *entry point*, not the PowerShell/CMake/Visual Studio build toolchain.

## Build on Windows

1. Extract `EXE-Launcher` into your `HarikiriSaisei` repository root.
2. Open Windows PowerShell 5.1 in the repository root.
3. Run:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".\EXE-Launcher\Build-SetupEXE.ps1"
```

This creates `HarikiriSaisei-Setup.exe` in the repository root. The generated executable opens the existing Windows Forms installer by launching `Installer\Install-HarikiriSaisei.ps1` with Windows PowerShell 5.1. It uses `-NoProfile -STA`, **not** `-ExecutionPolicy Bypass`.

## Test

- Run `HarikiriSaisei-Setup.exe` from the repository root.
- Verify the five-game roster and ROM hash selection, then cancel without installing.
- Verify it reports missing `Installer` files cleanly when copied to an empty folder.
- Verify normal installation in a separate destination using your own supported ROM, with CMake/Visual Studio/NESRecomp available.
- Inspect Windows Defender/SmartScreen behavior and check `Get-FileHash .\HarikiriSaisei-Setup.exe -Algorithm SHA256`.

## Release packaging

Include `HarikiriSaisei-Setup.exe`, the three required `Installer` files, ROM-free source/documentation, and dependency/license notices. Do not include ROMs, ROM-bearing `Start-Harikiri.exe`, generated proprietary code, or unlicensed covers. Do not call this dependency-free: PowerShell 5.1, the build toolchain, NESRecomp and recomp-ui are still needed.

The current source uses the project's existing relative paths. A clean-machine installation is required before releasing it publicly.
