# Compiler-free Windows installation decision

## Objective
A public Harikiri Saisei installer that takes a user-provided SHA-256-verified ROM, installs and launches a Windows game, and does not require CMake, MSVC Build Tools or a local compiler.

## Verified architecture
NESRecomp is a static recompiler. It translates ROM-specific 6502 code into native C and then a native compiler builds the game executable. Current HarikiriSaisei installs produce per-game `harikiri_<id>.exe` files and ROM-bearing `Start-Harikiri.exe` launchers. The latter are not public distribution assets.

## Options

| Approach | No compiler on user PC? | Native static recompilation? | Public release blocker |
|---|---|---|---|
| A. Prebuild five ROM-free native game executables in CI | Yes | Yes | Prove no copyrighted ROM code/assets in redistributed binaries; confirm license/rights and per-revision compatibility |
| B. Prebuild one generic interpreter-based runner | Yes | No | Implement and validate generic runtime, mapper support and overlay; accurately label as interpreter |
| C. Bundle portable compiler/toolchain | No external compiler installation, but compiler still runs | Yes | Distribution size, licenses, clean-machine testing; does not eliminate compiler requirement |

## Recommendation
Investigate A first because it retains the native recompilation goal. **Do not ship game-specific binaries before a rights review.** If legal clearance fails, use B as an explicitly different architecture, or retain C for the first preview.

## Implementation gates
1. On the pinned NESRecomp revision, determine whether the native binary contains ROM-derived instruction/data bytes or requires them at runtime.
2. Produce a reproducible, ROM-free native binary for Stadium 3 in a controlled build environment; record hashes and toolchain.
3. Verify the binary can load only the user-supplied, verified ROM and that the installed game works with no compiler, CMake or Git present.
4. Audit the binary for embedded game code/assets, required DLLs, licenses and notices.
5. If legal and technical checks pass, build all five variants in CI and package a ROM-free installer that selects the appropriate prebuilt runtime by SHA-256.
6. Test a clean Windows x64 VM and compare game behavior with the current known-good builds.

## Stopping conditions
- If native output contains copyright-protected translated game code that cannot be redistributed, do not publish it without authorization.
- If interpreter fallback is required, label the architecture honestly; do not claim the same static native recompilation outcome.
- Never package a user's ROM-bearing `Start-Harikiri.exe` or local saves in a public release.
