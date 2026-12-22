# Harikiri Saisei | RUN-021C Resume Checkpoint

**Checkpoint time:** 2026-12-21 20:39 PST (2026-12-22 04:39 UTC; conversation clock, not a new disk measurement)  
**Project root:** `X:\Game Development\NES Recomp Projects\HarikiriSaisei`  
**Active game:** Kyuukyoku Harikiri Koushien  
**Current gate:** `IDENTITY_UNVERIFIED`  
**Execution policy:** Read-only until a separately authorized disposable test or isolated rebuild.  
**Repository persistence:** NOT PERFORMED. This Markdown file is a downloadable checkpoint. Save it to `docs\checkpoints\`.

## Executive handoff

**Critical update:** The one-time workspace artifact inventory (`candidate_artifacts.csv`) found many `harikiri_koushien.pdb` files in historical `_local_builds\install-*\build\Release\` directories. This **invalidates** the earlier assumption that no debug artifacts exist. However, *none has yet been linked by PE CodeView GUID+age or other verified build provenance to the installed runtime*. No compiled cartridge constant has been extracted. Do not declare `IDENTITY_MATCH`, `IDENTITY_MISMATCH`, or static extraction exhausted.

**Next best action:** Read-only match the installed PE's CodeView/RSDS PDB identity (GUID, age, PDB path) to the **existing candidate Koushien PDBs**; inspect only the matching candidate(s). If verified, locate `cyc_native_cart_hash` and extract its `uint32_t` value, then compute the ROM's normalized identity using the pinned `nes_cart.h` semantics and compare under the selected region. If none matches, document provenance failure and consider only (1) one disposable runtime test or (2) a clean isolated reproducible rebuild with symbols. Do not make another broad scan or new reconnaissance script.

## Verified or supplied anchors

| Item | Value | Evidence classification |
|---|---|---|
| Installed runtime | `C:\Games\Kyuukyoku Harikiri Koushien\runtime\runtime.exe` | Prior Windows test output |
| Installed runtime SHA-256 | `1ADA0634ED319CDD8810DA88EABB3C39848CB0F892ED2FC0EE6CA3C828CA8F53` | OBSERVED in RUN-019, RUN-020, RUN-021, RUN-021B, RUN-021C v0 logs |
| ROM | `D:\koushien.nes`, 393232 bytes | Prior Windows test output and `hashes.txt` |
| ROM SHA-256 | `FA8D4C5F4A9064851AD1526427D32A0C709A6DF57011E9317D2A582D1FA7D761` | OBSERVED in previous runs and `hashes.txt` |
| ROM header | `4E45531A082022500000000000000000` | OBSERVED in RUN-021 and uploaded `rom_header_32bytes.hex.txt` |
| ROM interpretation | iNES 1.0, mapper 82, PRG 131072 bytes, CHR 262144 bytes, horizontal mirroring, battery, no trainer | Derived from header, subject to pinned parser normalization |
| NESRecomp fork HEAD | `2d20903d2ad4fbf61b3cc86a51524a4782f485ee` | OBSERVED in RUN-021B and RUN-021C v0; tracked worktree clean at that time |
| Native identity symbol | `cyc_native_cart_hash`: `const uint32_t` (32-bit) | OBSERVED from `cyc_recomp.h` and `cyc_codegen.c` in RUN-021B/C |
| Installed PE | x64 (`0x8664`); `.text`, `.rdata`, `.data`, `.pdata`, `.rsrc`, `.reloc` parsed | OBSERVED in RUN-021C v0; no symbol extraction |

**Caution:** `hashes.txt` reports `MISSING` for `HarikiriSaisei\runtime.exe` at the project root, which is *not* the installed executable path. Do not treat this as a missing installed runtime.

## Pinned source chain and cartridge rules

- `common\nes_cart.h:38+`: `nes_cart_header()` parses header metadata.
- `common\nes_cart.h:133+` and `174+`: known-dump and image normalization may alter resolved board metadata.
- `common\nes_cart.h:168-169`: mapper 82 defaults to **5120 bytes PRG RAM** if both PRG RAM and PRG NVRAM are zero.
- `common\nes_cart.h:308-318`: `nes_cart_identity()` hashes 15 resolved `uint32_t` fields via 32-bit FNV-1a, four little-endian bytes per field, with 32-bit wraparound. Fields in order: `prg_size`, `chr_size`, `prg_ram`, `prg_nvram`, `chr_ram`, `chr_nvram`, `mapper`, `submapper`, `nes2`, `four_screen`, `vertical`, `battery`, `trainer`, `timing`, `console`.
- `common\nes_cart.h:327-347`: `nes_cart_identity_compatible_region()` tests permitted iNES/NES2 and region aliases; mapper 71 is a special exception, not mapper 82.
- `recompiler\src\cyc_codegen.c:1946`: emits `const uint32_t cyc_native_cart_hash = 0x%08Xu;` from `nes_cart_identity(&p->rom->cart)`.
- `runner\cyc\cyc_recomp.h:27,134`: declaration and multi-program indirection must be distinguished; verify installed build mode.
- `runner\cyc\cyc_host.c:1568-1594`: runtime region selection and cartridge metadata check at 1580; separate PRG hash check at 1588.

Do not compute a final cartridge identity from the raw 16-byte header alone without reproducing the pinned normalization and any applicable known-dump correction. Do not treat an arbitrary matching 4-byte PE sequence as proof of a compiled symbol.

## Run chronology and decisions

| Run | Evidence/result | Interpretation |
|---|---|---|
| RUN-019 | Installed ROM/runtime/manifest hashes agree; DLL comparison flagged missing MinGW libraries | Cross-toolchain DLL comparison was invalid for MSVC installed runtime; identity still unverified |
| RUN-020 | 17 direct PE imports; adjacent MSVC/SDL2 DLLs present; Windows system candidates not fully resolved | Initial DLL mismatch not a proven blocker; no cartridge identity test |
| RUN-021 | Hashes/pin match; header decoded; source call at `cyc_host.c:1580` | `IDENTITY_UNVERIFIED` |
| RUN-021B | Source trace located algorithm and generated constant | `IDENTITY_UNVERIFIED` |
| RUN-021C initial | Source/PE inspection reached artifact search; stopped at 1500-file cap | HARNESS_LIMIT, not negative evidence |
| RUN-021C v0 | Hashes, pinned clean fork, 32-bit symbol width, PE sections verified; 0 artifact files visited | Four guessed allowlist roots absent; `INCOMPLETE_COVERAGE` |
| One-time inventory (latest) | `candidate_artifacts.csv` lists numerous Koushien PDBs in `install-*\build\Release\` | Candidate symbols EXIST; installed-runtime linkage UNVERIFIED |

## Newly saved / uploaded evidence files

**User-provided evidence in current conversation:**
1. `candidate_artifacts.csv` (latest): one-time inventory of PDBs and related candidates. Multiple `harikiri_koushien.pdb` entries, including `install-16072fa386a24526ac3417f058733d08\build\Release\harikiri_koushien.pdb` (2026-12-20 08:54:55), `install-fa6ce5f6d23d4f87a945906779f6c8ca\build\Release\harikiri_koushien.pdb` (2026-12-20 12:19:26), and `install-fe0a861d81a54a6596e0efded6d69474\build\Release\harikiri_koushien.pdb` (2026-12-20 11:02:47). These are **candidates only**; dates do not establish PE linkage.
2. `hashes.txt`: verified ROM hash and an irrelevant missing project-root runtime path.
3. `rom_header_32bytes.hex.txt`: first 32 bytes, no ROM payload.
4. `Run-Report.json`: RUN-021C v0 machine-readable outcome and PE section inventory.
5. `Findings 1.md`: RUN-021C v0 summary.

**Generated script deliverables in this conversation (downloaded/saved locally by user where demonstrated):**
- `scripts\Inspect-HarikiriRun021NativeIdentity.ps1` (RUN-021 executed).
- `scripts\Inspect-HarikiriRun021BCompiledIdentity.ps1` (RUN-021B executed).
- `scripts\Inspect-HarikiriRun021CCompiledHash.ps1` (RUN-021C executed, scan cap).
- `scripts\Invoke-HarikiriRecon.ps1` (RUN-021C v0 executed; no further revisions requested).

**Existing source of truth:** `HarikiriSaisei Matrix.xlsx`, earlier `HarikiriSaisei Matrix 2.xlsx`, `Harikiri-RUN014-RUN019-Checkpoint-20261221-192900-PST.md`, and `Harikiri Saisei Development Directive.docx`. The matrix and directive are reference documents, not newly edited artifacts.

## REQUIRED files for next resume

**Minimum upload set** (no ROM or save upload):
1. **This checkpoint**: `docs\checkpoints\Harikiri-RUN021C-Checkpoint-20261221-203900-PST.md`.
2. **`candidate_artifacts.csv`**: the latest one-time inventory; indispensable for selecting the existing PDBs.
3. **`Run-Report.json`** and **`Findings 1.md`**: current RUN-021C v0 evidence.
4. **`hashes.txt`** and **`rom_header_32bytes.hex.txt`**: input anchors, not substitutes for actual ROM bytes.
5. **`HarikiriSaisei Matrix.xlsx`**: mandatory before any future installer/launcher/save-template edits. No matrix edit authorized now.

**To actually complete static extraction:** access to the installed `runtime.exe`'s PE CodeView debug record and the candidate PDB binaries on the Windows machine (or a read-only export of GUID+age and symbol/address/value evidence). A CSV path listing alone cannot establish PDB identity or extract the compiled constant. The local `D:\koushien.nes` remains private; compute normalized identity on the user's machine if necessary.

## Next-resume decision tree

1. **Match PE to PDB:** read installed PE CodeView GUID+age and compare to the existing Koushien PDB candidates, prioritizing exact identity over filename/timestamp/size.
2. **If a matching PDB exists:** resolve `cyc_native_cart_hash` and extract the installed PE's linked `uint32_t` value. Account for multi-program indirection if present.
3. **Compute ROM identity:** use pinned `nes_cart_image()`/known-dump normalization and `nes_cart_identity()`; compare under the actual selected region using `nes_cart_identity_compatible_region()`.
4. **Only then** return `IDENTITY_MATCH` or `IDENTITY_MISMATCH`. If provenance or normalization remains uncertain, keep `IDENTITY_UNVERIFIED`.
5. **If no matching symbols/provenance exist after the bounded inventory:** stop static extraction, perform at most an obvious read-only PE disassembly comparison check, then present exactly two options: a single disposable runtime test or a clean isolated reproducible rebuild with symbols enabled. Do not generate more discovery scripts.

## Protection and rollback

- No launch, rebuild, bypass, installed-file writes, ROM edits, save edits, installer changes, or matrix promotions in RUN-021C v0 or this checkpoint.
- Preserve existing matrix states including `F02-01=PASS`, `F02-02=UNTESTED`, `F05-01=REGRESSED`, `F05-02=REGRESSED`, `F05-03=REGRESSED`.
- Keep the installed `runtime\runtime.exe` path contract. Do not compare MinGW RUN-015 companion DLL requirements to the MSVC installed runtime as though they are identical.
- No rollback required for the diagnostic source artifacts because they were not modified. The checkpoint itself is a new standalone Markdown file; do not overwrite prior checkpoints.
- No new Git commit, tag, push, or local Windows repository write was performed by the assistant for this checkpoint.

## Resume instruction

> Resume RUN-021C from the **existing Koushien PDB candidates**, not from another artifact search. Use the latest `candidate_artifacts.csv` to attempt PE CodeView GUID+age matching to the installed MSVC `runtime.exe`, extract the true linked `cyc_native_cart_hash` if possible, compute the pinned normalized ROM identity, and give one evidence-backed identity verdict. If no matching PDB/provenance exists, stop static investigation and present only the disposable runtime test versus symbol-enabled isolated rebuild. Keep all matrix states unchanged.
