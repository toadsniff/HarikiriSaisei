# Harikiri Saisei custom UI integration checkpoint

**Preserve the existing `Installer/Install-HarikiriSaisei.ps1` WinForms layout.** Do not replace it with the basic C# file picker.

## Delivered
- `Install-HarikiriGenericRuntime.ps1`: backend function to verify a ROM against the catalog, install generic `cyc_window.exe` plus DLLs, create a game-specific launcher from a precompiled template, create metadata and report progress. It does not compile game code.
- `Inspect-HarikiriInstallerIntegration.ps1`: read-only source anchor report identifying where to swap out the existing compilation flow without disturbing UI controls.

## Required packaging
- Existing custom installer WSF and PS1.
- `Installer/games.json`.
- `Runtime/cyc_window.exe`, all required DLLs and runtime assets.
- `Runtime/LauncherTemplate.dat` (precompiled launcher, built on developer machine, no ROM data).
- Backend script, dot-sourced by the existing installer.
- Optional small `HarikiriSaisei-Setup.exe` bootstrap that starts the **existing** custom installer instead of creating a second UI.

## Wiring after source-anchor review
1. Keep the existing ROM picker, roster, SHA-256 matching, destination and progress controls.
2. In the existing Install click handler, replace only build/compile/ROM-embedded launcher steps with `Install-HarikiriGenericRuntime`.
3. Connect `ProgressCallback` to the existing progress UI, using the UI thread.
4. Keep completion buttons and shortcuts, but point them at the returned game-specific `Launcher`.
5. Preserve installed saves and settings. Test Install Another, Launch, Exit and failure rollback.

## Safety and status
The backend has been authored but not run on Windows. The integration points in the user's latest 425-line installer have not been fully inspected in this execution environment. **No blind automatic replacement is performed.** Run the read-only anchor inspection, then produce a minimal guarded patch against that exact file revision. Do not publish until Windows compilation, five-game installer regression, clean-machine testing and license review pass.
