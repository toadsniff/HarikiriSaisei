# Harikiri Saisei | ハリキリ再生

Harikiri Saisei is a Windows PC recompilation project bringing five classic Japanese Kyuukyoku Harikiri Famicom baseball games to Windows through [NESRecomp](https://github.com/RetroPortingToolKit/nesrecomp) and recomp-ui. It features precompiled game-specific runtimes, streamlined offline installation, modern display options, and support for your own original ROMs.

## What's new — Offline Installer 1.0 RC2

The games are precompiled ahead of time, so you can install and play without building them yourself.

- **No developer tools required.** No Visual Studio, CMake, Python or PowerShell setup for players.
- **Fast, offline installation.** No internet connection or runtime compilation required.
- **One installer, five games.** Select a supported ROM and the installer automatically identifies the matching title.
- **Modern display controls.** A dedicated DisplaySettings application manages display preferences and starts the game.
- **Safe installation.** New installations use separate game folders, leaving existing installations and saves untouched.

## Getting started

You'll need 64-bit Windows, .NET Framework 4.8, and your own matching, lawfully obtained Famicom ROM.

1. Open the maintainer-approved `Installer.exe` when available.
2. Select your original ROM.
3. Choose a new installation folder and install.
4. Launch the game or open `DisplaySettings.exe` to configure your display.

[Release downloads](https://github.com/toadsniff/HarikiriSaisei/releases) · [Installation and developer guide](Installer/Offline/README.md) · [RC2 release notes](Installer/Offline/RELEASE-1.0.0.md)

## Supported games

| Game |
| --- |
| Kyuukyoku Harikiri Stadium |
| Kyuukyoku Harikiri Stadium '88 |
| Kyuukyoku Harikiri Stadium: Heisei Gannen Ban |
| Kyuukyoku Harikiri Stadium 3 |
| Kyuukyoku Harikiri Koushien |

The installer verifies each supported original ROM revision by SHA-256.

## How the PC recompilation works

NESRecomp translates game-specific 6502 program code into native executable code ahead of time. Its cycle-accurate runtime models the original Famicom hardware, with an interpreter fallback for code not covered by native translation.

The offline installer packages the precompiled, game-specific runtimes. Your original ROM is still needed for cartridge data and compatible execution. During installation, a verified copy is placed in `runtime/cartridge/game.nes`. No original ROM is supplied or downloaded by the installer.

## Project status

Offline Installer 1.0 RC2 has passed installation and file-verification checks for all five supported ROMs, and the maintainer reports a successful installation on a separate Windows PC. Full gameplay regression and native execution coverage testing across all five games are ongoing.

## Development

The [offline installer source](Installer/Offline/) includes the setup and launcher code, build instructions, manifests, checksums and component notices. The original [native build workflow](Installer/) is retained for development and future runtime updates.

Runtime dependency: [NESRecomp](https://github.com/RetroPortingToolKit/nesrecomp) · [Harikiri fork](https://github.com/toadsniff/nesrecomp).

This is an unofficial project. Original ROMs and private saves are not included in the source repository; keep your locally installed game files private. Detailed validation, provenance and distribution notes are in the [release documentation](Installer/Offline/RELEASE-1.0.0.md).

The previous Koushien-specific README is [preserved in Git history](https://github.com/toadsniff/HarikiriSaisei/blob/7c9ec3c087a629beb12b3feed870cea9fd24e56f/Readme.md).
