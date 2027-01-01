# Harikiri Saisei — Offline Installer 1.0 RC2

One compact Windows installer for all five supported Harikiri titles. Precompiled game-specific runtimes mean players can install directly from their own original ROMs, without a compiler toolchain or internet connection.

This directory contains the setup and launcher source checkpoint for the RC2 installer tested by the project maintainer on another Windows PC. The original developer build workflow remains in `Installer/`.

## Install a game

1. Obtain the maintainer-approved `Installer.exe` when available from [Releases](https://github.com/toadsniff/HarikiriSaisei/releases).
2. On 64-bit Windows with .NET Framework 4.8, open it and select your matching, unmodified `.nes` file.
3. Choose a new game folder and select **Install game**.
4. Start the game, open **Display settings**, or install another supported title.

The installer automatically identifies the ROM by SHA-256, verifies the matching runtime, and copies your own cartridge to `runtime/cartridge/game.nes`. It uses precompiled runtimes, local DLLs and overlay assets. No Visual Studio, CMake, Python, PowerShell setup or internet connection is required for players.

Keep the installed folder private. Existing installations and saves are not overwritten or migrated; retain your original installation as a rollback.

## Supported games

- Kyuukyoku Harikiri Stadium
- Kyuukyoku Harikiri Stadium '88
- Kyuukyoku Harikiri Stadium: Heisei Gannen Ban
- Kyuukyoku Harikiri Stadium 3
- Kyuukyoku Harikiri Koushien

The five matching input revisions are defined in [Catalog.cs](Catalog.cs). The source and binary verification checks are distinct from full gameplay compatibility testing.

## Maintainer build

The repository includes setup and launcher source, manifests, config defaults, component notices and checksums. Supply the privately retained RC2 build payload entries listed in [payload.sha256](payload.sha256) to rebuild the tested installer.

Run `Build.cmd` on 64-bit Windows with the .NET Framework 4.8 compiler and Windows PowerShell 5.1. It verifies payload hashes, builds the common launcher and produces a fresh `out/<build>/Installer.exe`. The included `make.ps1` records the original Roslyn cross-build method (PowerShell 7 with .NET Framework 4.8 reference assemblies under `../refs`). These are maintainer-only tools; players do not need them. A rebuild may differ in bytes from the tested release.

Run `Test.ps1 -ExePath <absolute path to Installer.exe>` in Windows PowerShell 5.1 for disposable component tests using synthetic fixtures. Do not run tests against live installations.

## Runtime provenance

All five native runtime hashes matched the maintainer's supplied installation manifests. Stadium and Heisei lack recorded engine revision identifiers. The shared overlay assets were supplied from Koushien where missing. The Koushien initializer was prepared from a separate private template, not a live save. `NativeReference/` records the earlier Heisei palette wrapper and dependency pins for future updates, rather than a verified complete source-to-binary mapping.

See [release notes and validation](RELEASE-1.0.0.md) for the exact tested installer checksum, known limitations and distribution review. The tested executable is unsigned and is not checked into Git; keep ROMs, private saves and generated payload files out of source history.

[Component notices](Payload/common/Notices.txt)
