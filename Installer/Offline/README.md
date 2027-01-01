# Harikiri Saisei — offline installer source (1.0 RC2)

This is the exact installer and launcher source checkpoint for the small offline Windows installer tested by the project maintainer on another PC. It is separate from the older native/WSF builder in `Installer/`. The tested executable has not been rebuilt or relabeled internally.

## Install a game

1. Obtain the maintainer-approved `Installer.exe` when it is available for download.
2. On 64-bit Windows with .NET Framework 4.8, open it and select your own matching, unmodified `.nes` file.
3. Choose a new game folder and select **Install game**.
4. Start the game, open **Display settings**, or install another supported game.

No Visual Studio, CMake, Python, PowerShell or internet connection is needed by the player. The installer uses prebuilt native runtimes, local DLLs and overlay assets rather than recompiling on the player's computer. It copies the selected ROM into `runtime/cartridge/game.nes`; keep that installed folder private. Existing installations and saves are intentionally not overwritten or migrated. Keep your original installation as a rollback.

## Supported ROM catalog

- Kyuukyoku Harikiri Stadium
- Kyuukyoku Harikiri Stadium '88
- Kyuukyoku Harikiri Stadium: Heisei Gannen Ban
- Kyuukyoku Harikiri Stadium 3
- Kyuukyoku Harikiri Koushien

Only the five SHA-256 values in [Catalog.cs](Catalog.cs) are accepted. Matching a ROM and installing it is not proof of gameplay compatibility.

## Maintainer build

The repository contains text source, manifests, config defaults, component notices and checksums only. It does **not** contain the copyrighted game content, ROM-derived native binaries, proprietary assets, executable outputs or private save initializer. Use the privately retained, verified Offline RC2 build payload to supply the missing entries listed in [payload.sha256](payload.sha256). Do not add the private files to Git or release archives without a documented redistribution review.

Run `Build.cmd` on 64-bit Windows with the .NET Framework 4.8 compiler and Windows PowerShell 5.1. It verifies the payload hashes, builds the common launcher and produces a fresh `out/<build>/Installer.exe`. The included `make.ps1` records the original Roslyn cross-build method (PowerShell 7 with .NET Framework 4.8 reference assemblies under `../refs`); it is not needed by players. A rebuild may differ in bytes from the tested release.

Run `Test.ps1 -ExePath <absolute path to Installer.exe>` in Windows PowerShell 5.1 for disposable component tests; they use synthetic fixtures and do not launch a game. Do not test against a live game installation.

The native runtime binaries came from the maintainer's supplied installations. Their five hashes matched the supplied manifests. Stadium and Heisei lack recorded engine revision identifiers; overlay assets missing from their input folders were matched against the shared set and supplied from Koushien. The Koushien initializer was prepared from a separate private template, not a live save. `NativeReference/` records the earlier Heisei palette wrapper and dependency pins for future native builds; it is **not** a proven source-to-binary mapping or a standalone native build.

## Release status

See [RELEASE-1.0.0.md](RELEASE-1.0.0.md) for the candidate checksum and acceptance evidence. Public distribution requires a review of the native binaries, save initializer and third-party licenses. The code is unsigned. No binary is checked into this source directory.

[Component notices](Payload/common/Notices.txt)
