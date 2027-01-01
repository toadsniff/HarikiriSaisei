# Harikiri Saisei 1.0 RC2 — Offline Installer

A streamlined Windows installation experience for five classic Harikiri Famicom baseball titles. The game-specific runtimes are precompiled, so players no longer need developer tools or lengthy compilation during installation.

## What's new

- **Compiler-free installation for players:** No Visual Studio, CMake, Python or internet connection required.
- **Five games, one installer:** Automatically identifies the selected original ROM by SHA-256.
- **Verified installation:** Checks the matching runtime and copies the user's verified cartridge.
- **Improved game folders:** Corrected suggested destination names, including the Heisei title.
- **Separate display settings:** Configure display preferences and start the game from a dedicated application.
- **Game-specific refinements:** Direct startup settings, game window titles, preserved runtime overlay and Heisei palette adjustment.
- **Existing installations protected:** Installs into a new folder without overwriting existing games or saves.

## Requirements and installation

64-bit Windows, .NET Framework 4.8 and your own matching original ROM. Open `Installer.exe` when available, select the ROM, and choose a new destination. The installer operates offline.

## Tested installer

Candidate: Offline Installer 1.0 RC2 (internal assembly version 1.0.0.2).

Size: 9,062,400 bytes (~8.64 MiB).

SHA-256 (`Installer.exe`):

```
f92b0085ca29c0a7debf21451c2653e78ad0c0d5777165412ae59ac7ce5b7d98
```

On Windows, verify using `Get-FileHash -Algorithm SHA256 -LiteralPath .\Installer.exe`. Preserve the exact tested executable; if it is rebuilt or signed, record its new checksum.

## Validation

| Check | Result |
| --- | --- |
| Matching ROM identification and installation file operations | Passed for all five supported input revisions |
| Wrong-ROM rejection | Passed |
| Runtime and cartridge digest verification | Passed |
| Suggested destination naming and non-overwrite protection | Passed |
| Koushien save initializer check | Passed |
| Installation on a separate Windows PC | Successful, as reported by the maintainer |
| Full five-game gameplay and display regression | Not yet documented |
| Native execution coverage | Not yet measured across all five binaries |

The remaining regression work includes native startup, display modes, overlay, controllers, save persistence and palette verification. The supplied Stadium and Heisei runtime revision identities remain unverified. The installer is unsigned.

## About the precompiled runtimes

NESRecomp's cycle backend translates game-specific code ahead of time and provides compatible cartridge/console hardware support, including an interpreter fallback for uncovered code. The offline installer packages the existing precompiled runtimes rather than recompiling on the player's PC. The original cartridge is still required for cartridge data and compatible execution; the installed `runtime/cartridge/game.nes` comes from the player's verified file.

## Source and distribution notes

The [installer source](README.md) includes setup and launcher code, build instructions, checksums, manifests and [third-party component notices](Payload/common/Notices.txt).

Local comparison of the exact RC2 payload against the five matching cartridge inputs found no complete matching ROM image in the payload and no identical nonconstant 1 KiB cartridge blocks in the corresponding runtimes. All five runtime checksums matched their installation manifests. Private gameplay saves are excluded; Koushien uses a separate initializer template.

These technical checks do not establish redistribution rights for ROM-derived translated code, the initializer or all third-party components. Public binary redistribution still requires that review. The source repository contains no compiled payload; keep generated game content and installed folders private. Attach approved binaries as release assets rather than committing them into source history.
