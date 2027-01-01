# Experimental mapped 16:9 background

## Install and test on Windows

This is a **local developer build**. It uses the widescreen compositor in this branch and your own original cartridge. The published RC2 offline installer does not contain this preview.

**Setup revision 2:** fixes Windows PowerShell 5.1 ROM catalog enumeration and Python version detection. If the first setup listed all five games at once or stopped at a Python `File "<string>"` error, extract a fresh ZIP and rerun setup. The updated banner says `setup revision 2`, and `Identified:` must name exactly one game. The earlier failure occurred before the test build folder was created.

1. Download the [widescreen preview branch ZIP](https://github.com/toadsniff/HarikiriSaisei/archive/refs/heads/feature/mapped-widescreen-preview.zip) and extract it completely. If Windows marks the ZIP as downloaded and blocks scripts, you can use the ZIP's Properties > Unblock before extracting, after reviewing the source. Setup uses a process-scoped RemoteSigned policy and does not change the system policy.
2. Double-click **Install-Widescreen-Test.cmd** at the top of the extracted project folder. (The same setup is also available as `Installer\Widescreen\Install-WidescreenTest.cmd`.)
3. Choose an original supported ROM. Start with the original **Kyuukyoku Harikiri Stadium**. If you already installed that title using RC2, you can select the existing `runtime\cartridge\game.nes` from that installation. Setup reads and verifies it, then copies it to the new isolated test folder.
4. The helper looks for your existing NESRecomp checkout, including the development directory on X: used by HarikiriSaisei. If it cannot find it, select the existing NESRecomp folder containing `runner` and `recompiler`.
5. Wait for the native compilation to finish. If it succeeds, the new test folder opens.

The test requires the previously installed Windows x64 developer tools: Visual Studio 2022 or 2026 with the Desktop development with C++ workload and a Windows SDK, CMake that supports the selected Visual Studio generator (the project's tested 4.x version is recommended), and Python 3.11 or later. It uses the existing NESRecomp source and dependencies, plus recomp-ui if detected. Nothing is downloaded or installed automatically. The intended NESRecomp revision is `2d20903d2ad4fbf61b3cc86a51524a4782f485ee`; other local revisions are reported, not checked out or modified. Missing dependencies will be reported in the build logs.

## Run the comparison

The default test location is `%LOCALAPPDATA%\HS\WideTests`, in a new game-specific, timestamped folder for each build.

| File in that folder | What it does |
| --- | --- |
| `Play-Stock.cmd` | Launches the new runtime in stock 256x240 framing. |
| `Play-Widescreen.cmd` | Launches the same runtime with the experimental 426x240 mapped presentation. |
| `Capture-Comparison.cmd` | Optional: captures the first 120 frames' presentation for both modes and writes images and probe logs in `logs`. The captures show the final frame of each 120-frame probe. |

Close the stock game before opening the widescreen game. Enter the same stadium and batting/fielding scenes in each mode. Avoid stretching the window as a test of this feature: the game runtime itself selects the canvas width. The two play commands start in windowed mode at 2x scale, write separate display settings inside the test folder, and use `--no-save`. Existing game installations, saves and configuration files are not used for writing. The test is intended for rendering validation, not a replacement for the offline release installer or its game-specific save initialization and palette customizations.

Look especially for:

- Original center picture and player proportions preserved.
- Useful additional field or stadium scenery extending into the left and right sides.
- Correct seams, scrolling, camera transitions and scoreboard.
- Missing, duplicated or mirrored tiles; blank/black margins; background palette errors; players disappearing near the edges.

Please capture stock and widescreen views of the same scene if anything looks wrong. Share screenshots or reviewed excerpts of `logs\configure.log`, `logs\build.log` and the play/probe logs. Do not share the cartridge copy, generated native code, game binaries, saves or whole test folder.

## Advanced launch

To direct the build to different local folders, open PowerShell in this directory and run:

```powershell
.\Install-WidescreenTest.cmd -EngineRoot "X:\Game Development\NES Recomp Projects\nesrecomp" -UiRoot "X:\Game Development\NES Recomp Projects\HarikiriSaisei\recomp-ui" -TestRoot "X:\HS-WideTest"
```

You may also supply `-RomPath`, `-CMakePath`, or `-PythonPath`. Use `-UiRoot OFF` to test the SDL game view without the recomp-ui overlay. The test root must be outside the source repository to keep the locally generated files out of Git.

The preview can also be built by the original native developer installer on this branch. From PowerShell in that new game's directory, set `$env:HARIKIRI_MAPPED_WIDE = '1'` and launch the game executable from that shell. Remove the variable with `Remove-Item Env:HARIKIRI_MAPPED_WIDE` and restart for stock mode.

## Rendering limitations

The 426x240 canvas preserves the 256x240 center. Both 85-column margins sample the current nametables, scroll, tile patterns and palette. A seam check skips suspect rows. Mirrored or stale map pages can repeat scenery, and menus, split screens and bank switches may show incorrect margins. Offscreen actors and scene-specific camera rules still need title-specific work. No gameplay or collision changes.

## Verification

- The existing compositor test (`test.c`) uses two distinct synthetic map pages. Compile with the NESRecomp `runner/cyc` and `runner/include` include paths and run once with `HARIKIRI_MAPPED_WIDE` unset and once with it set to 1.
- `Test-SetupComponents.ps1` checks the setup functions using arbitrary fixture bytes, simulated Windows PowerShell 5.1 JSON array behavior, native tool probes with legacy native-argument passing, a mock engine tree, generated CMake and both launcher files. It does not access original ROMs or require a native build.
- The generated preview project compiled with the existing Linux NESRecomp/SDL/recomp-ui development toolchain. Its synthetic cartridge probe returned 256x240 in stock mode and 426x240 in widescreen mode with a pixel-identical center.
- Windows installer execution, real-game visuals and gameplay acceptance remain pending. This preview is distributed as source code. It builds privately from the selected user's cartridge.
