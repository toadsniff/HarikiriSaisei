# Harikiri Saisei | ハリキリ再生

A native Windows recompilation project for the five Kyuukyoku Harikiri Famicom baseball games, built on NESRecomp and recomp-ui.

## Offline installer — v1.0 release preparation

The new offline installer uses precompiled runtimes. Players no longer need a Visual Studio, CMake or Python installation. It requires 64-bit Windows, .NET Framework 4.8, and the player's own matching ROM.

The project maintainer successfully tested the 1.0 RC2 installer on another Windows PC. The source and release evidence are now tracked separately from the original developer build workflow.

- [Offline installer source and installation guide](Installer/Offline/README.md)
- [v1.0.0 release preparation, checksum, and validation status](Installer/Offline/RELEASE-1.0.0.md)
- [GitHub releases](https://github.com/toadsniff/HarikiriSaisei/releases)

## Games

- Kyuukyoku Harikiri Stadium
- Kyuukyoku Harikiri Stadium '88
- Kyuukyoku Harikiri Stadium: Heisei Gannen Ban
- Kyuukyoku Harikiri Stadium 3
- Kyuukyoku Harikiri Koushien

## Development

The original [native build installer](Installer/) and its catalog remain in place for developer work. The offline installer is in [Installer/Offline](Installer/Offline/); its private runtime payload is maintained separately. No ROMs, private saves, ROM-bearing launchers or compiled runtime payloads are included in this source checkpoint. The previous Koushien-specific README remains available in [the preceding commit](https://github.com/toadsniff/HarikiriSaisei/blob/7c9ec3c087a629beb12b3feed870cea9fd24e56f/Readme.md).

Runtime project: [NESRecomp](https://github.com/RetroPortingToolKit/nesrecomp) | [Harikiri fork](https://github.com/toadsniff/nesrecomp). The complete runtime-to-source alignment of the offline payload is not yet verified.

The project does not distribute ROMs. Public binary distribution is pending a review of compiled code, save initializer and component redistribution rights.
