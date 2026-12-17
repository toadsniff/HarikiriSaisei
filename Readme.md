# Harikiri Saisei Koushien Installer Patch v1.4.0 (PRIVATE TEST)

The attached .txt files were treated as PowerShell source. The two replacement .ps1 files preserve the uploaded WSF/PowerShell build architecture.

## Install into project
1. Back up `Installer/Build-PortableLauncher.ps1` and `Installer/Install-HarikiriSaisei.ps1` outside the repository.
2. Replace those two files with the corresponding `*-v1.4-Koushien.ps1` contents, renaming them to their original names.
3. Keep the existing `Installer/HarikiriSaisei.wsf` and `games.json`.
4. Keep the private verified Koshien seed in `_local_inventory/koshien-divergence/installer-private-candidate/game.sav.template.bin` (5,120 bytes; SHA256 e375e34eba8891301418c416aec1ae0b32feaf9c8d4ccbcc0ced9f02d7d45d1c). Never add it to Git.
5. Run the WSF installer and choose a NEW EMPTY test destination for Koshien. Do not overwrite known-good builds or saves.

## Intended layout
- Root `Koushien.exe`, `DisplaySettings.exe`, `config.ini`, `installation.json`, `saves/game.sav`.
- `runtime/runtime.exe` and DLLs. No extra internal launcher or settings executable.
- `Koushien.exe` remains a ROM-bearing **private** launcher: it embeds the user-supplied ROM, extracts it temporarily, and starts the native runtime with NESRECOMP_NO_LAUNCHER=1. This is ROM-free for the user after installation, NOT ROM-free for public redistribution. Never publish this generated executable.

## Tests and limitations
- The launcher uses the existing GUI `winexe` build and `CreateNoWindow=true`; no-terminal behavior needs Windows visual verification.
- The settings executable is preserved in behavior but renamed; it delegates to `Koushien.exe`.
- Native runtime is renamed `runtime.exe`; its working directory remains the installation root to preserve `saves/game.sav` and `config.ini` resolution.
- The private Koshien save seed has the experimentally successful byte at 0x13FD changed to 0x4B before installation completion. Verify gameplay, save persistence, and no warp.
- Other four games: the uploaded installer is shared; this revision uses the Koushien.exe filename globally and is **Koshien-only**, not ready for the five-game release. Do not use it to install other games.
- No Windows compilation or gameplay validation performed in this environment. If compilation fails, retain logs and restore the backed-up scripts.
- Defender detections must be investigated, never bypassed.
