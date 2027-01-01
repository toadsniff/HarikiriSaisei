# Harikiri Saisei | ハリキリ再生

A Windows PC recompilation project for the five Kyuukyoku Harikiri Famicom baseball games, powered by [NESRecomp](https://github.com/RetroPortingToolKit/nesrecomp) and recomp-ui.

## About the recompilation

The developer build uses NESRecomp to translate game-specific 6502 program code ahead of time into a native Windows executable. NESRecomp's cycle-accurate runtime models the original cartridge and console hardware (including graphics and audio), with an interpreter fallback for code that is not covered by native translation. This is a recompilation-based approach, not a claim of an emulator-free or entirely native PC rewrite.

The matching cartridge file is still required at runtime. The offline installer verifies a user-supplied ROM by SHA-256 and copies it into the installed game's `runtime/cartridge/game.nes` directory. The original ROM supplies cartridge memory and data, and supports the compatibility execution path. The installer does not download or supply a cartridge.

The exact native-vs-interpreted execution coverage and complete source-to-binary provenance of the five supplied runtime binaries remain to be measured.

## Offline installer — 1.0 RC2

The offline installer uses precompiled, game-specific runtime binaries. Players do not need Visual Studio, CMake, Python or an internet connection. It requires 64-bit Windows, .NET Framework 4.8, and the player's own matching, lawfully obtained ROM.

1. Open the maintainer-approved `Installer.exe`.
2. Select the matching original ROM.
3. Choose a new installation folder and install.
4. Start the game or use the separate `DisplaySettings.exe` to configure display preferences.

Existing installations and saves are not overwritten or migrated.

- [Release downloads](https://github.com/toadsniff/HarikiriSaisei/releases)
- [Offline installer source and installation guide](Installer/Offline/README.md)
- [Release evidence and exact installer checksum](Installer/Offline/RELEASE-1.0.0.md)

## Supported ROM catalog

- Kyuukyoku Harikiri Stadium
- Kyuukyoku Harikiri Stadium '88
- Kyuukyoku Harikiri Stadium: Heisei Gannen Ban
- Kyuukyoku Harikiri Stadium 3
- Kyuukyoku Harikiri Koushien

The five matching input revisions are identified by SHA-256. The maintainer reported successful installation of RC2 on another Windows PC. Component file-operation checks covered all five inputs; a complete five-game gameplay, save, overlay and display regression pass is not yet documented.

## Development and distribution

The original [native build installer](Installer/) remains the developer workflow. The [offline installer](Installer/Offline/) tracks setup and launcher source, checksums and manifests; privately maintained payload inputs are required for a complete rebuild. Runtime dependency: [NESRecomp](https://github.com/RetroPortingToolKit/nesrecomp) | [Harikiri fork](https://github.com/toadsniff/nesrecomp).

Keep the installed game folders private. They contain the user's cartridge and may contain private save data. The source checkpoint does not include ROMs, private saves, generated game code, ROM-bearing launchers or compiled runtime payloads. Public binary distribution remains pending a review of redistribution permissions, associated generated code, the save initializer and third-party components. This project is unofficial and is not affiliated with the original game's rights holders.

The previous Koushien-specific README remains available in [the preceding commit](https://github.com/toadsniff/HarikiriSaisei/blob/7c9ec3c087a629beb12b3feed870cea9fd24e56f/Readme.md).
