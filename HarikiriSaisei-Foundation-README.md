# Harikiri Saisei: foundation checkpoint

## Current scope
- `X:\Game Development\NES Recomp Projects\HarikiriSaisei` is the intended repository root.
- The existing working recomp is **user-reported** and must be identified by inspection, not assumed from a folder name.
- No ROMs, copyrighted extracted game assets, proprietary generated assets, saves, or local build binaries belong in Git.
- No files should be moved until the inventory is reviewed and a reversible copy-first migration is planned.

## First action: read-only inventory
Save `Inventory-HarikiriSaisei.ps1` and run in PowerShell:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "${env:USERPROFILE}\Downloads\Inventory-HarikiriSaisei.ps1"
```

If downloaded elsewhere, replace the path. Reports are created inside `HarikiriSaisei\_local_inventory`. Review and share the `summary-*.json` and `files-*.csv` reports. They contain filenames, SHA-256 hashes, and paths, but not ROM bytes. Review paths for private information before sharing.

## Planned repository layout (not yet created locally)
```
HarikiriSaisei/
  README.md
  .gitignore
  installer/HarikiriSaisei.wsf
  installer/Install-HarikiriSaisei.ps1
  catalog/games.json
  games/<game-id>/
  tools/
  tests/
  docs/
  _local_inventory/   # ignored
  _local_roms/        # ignored
  _local_builds/      # ignored
```

## Installer contract
1. WSF entry point launches a polished PowerShell-based graphical installer. JScript is preferable to VBScript for the small WSF bootstrap.
2. Present five catalog entries with verified title, year, revision and support state. Do not claim compatibility until validated.
3. User chooses their own ROM. Calculate SHA-256 and match against an audited, explicitly verified hash catalog. Unknown hashes are rejected with diagnostic detail.
4. Default installation directory is `%SystemDrive%\Games\HarikiriSaisei`, but user can browse to another location.
5. Build in a staging directory, validate exit code and artifact hash, then copy only verified outputs into a per-game install directory. Preserve existing saves and settings.
6. Offer Install Another / Launch / Exit. Compilation success alone does not imply playable status.

## GitHub release gates
- Inspect and preserve the existing known-good build, including exact compiler/runner dependency and license.
- Validate `.gitignore` and staged file list before initial commit; `git status` and `git diff --cached --name-only`.
- Create the GitHub repository only after the local inventory and exclusions are verified.
- Pin external dependencies by tag/commit; review their licenses before reuse.
