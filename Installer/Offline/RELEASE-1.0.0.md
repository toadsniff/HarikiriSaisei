# Harikiri Saisei v1.0.0 — release preparation

Candidate: Offline Installer 1.0 RC2 (internal assembly version 1.0.0.2).

The exact tested executable is 9,062,400 bytes (~8.64 MiB). Do not rebuild or modify it merely to rename the release.

SHA-256 (`Installer.exe`):

```
f92b0085ca29c0a7debf21451c2653e78ad0c0d5777165412ae59ac7ce5b7d98
```

On Windows, verify the downloaded file using `Get-FileHash -Algorithm SHA256 -LiteralPath .\Installer.exe`.

## Changes from the developer-tool installer

- Precompiled native runtime packaging for the five supported games; no player-side compiler toolchain or network download.
- Exact cartridge identification, runtime hash check, and cartridge copy verification.
- Corrected suggested folder naming, including the colon in the Heisei title.
- Separate display-settings entry point; saves preferences and starts the matching game.
- Game title handoff, direct startup settings and preservation of the runtime overlay.
- Heisei-specific palette adjustment in the supplied native runtime; the other games retain their own runtimes.
- Non-overwriting installation to a new game folder.

## Evidence

- Managed file-operation tests passed for all five supplied matching ROMs in disposable destinations, plus wrong-ROM rejection, non-overwrite behavior, path naming, runtime and cartridge digest checks, and Koushien initializer checks.
- The maintainer reported successful, very fast installation on another Windows PC.
- Exact game-by-game native startup, display modes, overlay, controller, save persistence and palette regression results for that PC were not recorded here. No full five-game gameplay pass is claimed.
- Two runtime revision identities remain unverified. The installer is unsigned.

## Distribution gate

The executable is not included in this source commit. The maintainer must review redistribution permissions for all included native and third-party components, ROM-derived compiled code and the private Koushien initializer. A ROM hash check and the absence of complete ROM files do not alone establish permission to distribute ROM-derived code. Do not publish private generated content or live saves. Once cleared, attach the exact checksum-matching installer as a GitHub Release asset rather than committing it into Git history. If a code-signing signature is applied, document and verify the new checksum.

## Architecture clarification

The NESRecomp cycle backend builds game-specific native code but retains emulated cartridge/console hardware and interpreter fallback. The installed `runtime/cartridge/game.nes` is copied from the player's verified input, not downloaded or bundled as a standalone cartridge by Setup. The ROM is required by the runtime, which loads the cartridge and checks its identity. Native execution coverage has not been measured on all five release binaries; "fully native" or "no CPU emulation" would be unverified claims.

Local comparison of the exact RC2 payload against the five matching cartridge inputs found no complete matching ROM image or identical nonconstant 1 KiB cartridge blocks in the corresponding native runtime binaries. This limited check does not establish redistribution permission or exclude smaller embedded constants and ROM-derived translated code. The private payload and generated game installation remain distinct from the source-only checkpoint.
