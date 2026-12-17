# Harikiri Saisei compiler-free Windows prototype

## What this delivers
A Windows **build kit** for an isolated ROM-free ZIP containing one prebuilt generic NESRecomp interpreter runtime, its available DLLs, a C# WinForms `HarikiriSaisei-Setup.exe`, an internal `Runtime/LauncherTemplate.dat` launcher template, and the verified `games.json` catalog. No compiler, CMake or Git is required on the **end-user** machine. The developer builds the EXEs once using the Windows .NET Framework C# compiler.

## Build
1. Extract this kit into the project root, retaining the `CompilerFreeKit` directory.
2. From project root run `powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".\CompilerFreeKit\Build-HarikiriCompilerFreePreview.ps1"` to preview.
3. Run the same command with `-Package` to build the ZIP under `_local_builds\compiler-free-preview`.
4. **Do not publish** until all-five and clean-machine tests, dependency notices, and provenance checks are completed.

## Scope
- Existing native recompilation installations remain unchanged.
- During installation, Setup copies the precompiled launcher template into the selected game folder and names it after that game. It generates `launcher.json`, so no compiler is needed on the end-user machine. The download contains no visible `Start-Harikiri.exe`.
- The installer validates the ROM's SHA-256 against the five supported catalog entries and rejects unknown revisions.
- The selected ROM is copied only during local installation, not included in the release ZIP.
- Installation refuses a nonempty game destination and never overwrites saves or settings.
- The generic runtime is an interpreter, **not a game-specific native static recompile**.
- The release build script currently collects EXE and DLL files from `generic-runtime\Release`; additional data assets or DLLs must be inventoried and tested.

## Test gates
- Run Setup.exe from an extracted ZIP, not the development tree.
- Test all five ROMs in separate destinations, and verify title screen, audio, input, saves, overlay and window modes.
- Test on clean Windows x64 without CMake, Git, MSVC or NESRecomp source.
- Review `FILE-MANIFEST.json`, source licenses and binary imports. Do not include commercial covers or ROM-bearing binaries.
- Verify the C# launcher actually bypasses the pre-game dashboard on all five games.

## Known limitations
- No uninstall UI or desktop shortcuts yet.
- The installer currently copies a verified ROM into the private game installation folder. This is a user-local copy, not part of the public package.
- No code signing or clean-machine verification has been performed.
- A generic interpreter release should not be marketed as equivalent to the project's native recompilation builds.
