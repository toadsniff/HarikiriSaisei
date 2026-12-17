# Harikiri Saisei: Windows dependencies

The EXE launcher does **not** yet bundle a full native recompilation toolchain. The existing installer requires a CMake-compatible native C/C++ toolchain and the NESRecomp engine, plus recomp-ui for the overlay. Users provide their own verified ROMs.

| Component | Official project/download | Recommended treatment |
|---|---|---|
| NESRecomp | https://github.com/mstan/nesrecomp | Pin a tested commit; vendor only after license/notice review, otherwise clone at a verified commit |
| recomp-ui | https://github.com/RetroPortingToolKit/recomp-ui | Use pinned Git submodule revision; bundle source only with MIT notice and dependencies reviewed |
| CMake | https://cmake.org/download/ | Prefer pinned official portable Windows x64 ZIP, hash-verified and installed app-locally |
| MSVC Build Tools | https://visualstudio.microsoft.com/downloads/ | Detect installed C++ workload; offer official installer. Do not copy compiler files from a developer machine |
| Git for Windows | https://git-scm.com/downloads/win | Avoid requiring Git for end users by shipping audited, pinned source snapshots; otherwise offer official installer |
| .NET Framework 4.x | https://dotnet.microsoft.com/download/dotnet-framework | Check Windows availability for the small EXE entry point and launcher compiler |
| SDL2 and runtime libraries | NESRecomp build dependency tree and https://www.libsdl.org/ | Bundle only verified, license-compliant x64 binaries and notices |
| Microsoft VC++ runtime | https://learn.microsoft.com/en-us/cpp/windows/redistributing-visual-cpp-files | Use authorized redistributable packages/files with notices; not arbitrary copies |

## Three approaches

1. **Links and preflight only**: smallest download; requires setup by user. Implemented in `Check-HarikiriDependencies.ps1`.
2. **Hybrid, recommended next**: bundle tested NESRecomp and recomp-ui source, pinned portable CMake and permitted SDL2 runtime; detect MSVC Build Tools and provide official installation link with user consent. No forced silent installs. Test on clean Windows x64.
3. **Fully offline**: large toolchain distribution with separate redistribution permissions and extensive regression testing. Not currently implemented.

## Packaging acceptance gates

- Preserve the exact NESRecomp commit and recomp-ui submodule commit; do not silently use latest.
- Audit the entire dependency tree for licenses, notices, assets and ROM content.
- SHA-256 verify each downloaded or bundled archive against trusted published values.
- Verify the build uses the bundled toolchain instead of accidentally finding developer-installed tools.
- Confirm no ROMs, ROM-bearing `Start-Harikiri.exe`, saves, or unlicensed covers in the release ZIP.
- Test a clean Windows x64 VM without CMake/Git/Visual Studio preinstalled. Document what remains required.
- Do not claim standalone or dependency-free until clean-machine build and game launch tests pass.
