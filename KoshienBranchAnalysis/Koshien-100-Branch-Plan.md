# Koshien: 100-hypothesis anticipatory graph and branching test plan

**100 proposed hypotheses across 10 tracks. None of these branches are claimed as validated.**

## Evidence baseline
- Native and generic execution produced identical 240-frame no-input hashes.
- Native reported 95.7% recompiled cycles.
- Unexpected warp message is reported during interactive native play, absent in reference emulator test.
- Mapper 82 (Taito X1-017); ROM hash and native EXE hash recorded in graph.

## Priority and branching policy
1. Reproduce the unexpected message with identical inputs and clean saves; otherwise do not patch code.
2. Capture first divergent frame; distinguish codegen from mapper, PPU, input and host behavior.
3. Batch independent inspections in parallel; share a single evidence ledger.
4. Scope one reversible fix, verify Stadium 3 and Heisei (Mapper 82), then all five.
5. Keep public release paused.

## Parallel batches

### Batch A: Reproduce unexpected message with deterministic matched inputs and isolate first divergent frame
Tracks: Input & replay, Trace methodology & observability, ROM identity & protection
Stop: If no reproduction, do not patch native code.

### Batch B: Use first divergent frame to discriminate CPU translation, bank state and PPU effects
Tracks: Native code generation, Mapper 82 & banking, PPU, palette & display
Stop: If frame hashes agree under matched input, investigate shared behavior/reference before codegen.

### Batch C: Rule out host/config/build and display side effects
Tracks: Audio, timing & scheduling, Build provenance & artifacts, Installer, settings & environment
Stop: No speculative production installer or fullscreen patches.

### Batch D: Regression matrix and release gates after narrow fix
Tracks: Cross-game regression & release gates
Stop: No Git commit, push, tag, public binary or visibility change.

## 100 conditional branches

### 1. Input & replay
- **H001: Controller A mapping differs.** Test: Compare A key mapping and event logs. Branch: If mismatch, fix mapping; else inspect replay scheduling.
- **H002: Start mapping differs.** Test: Compare Start edge in native and reference. Branch: If absent, correct binding; else check game poll.
- **H003: Input focus is lost.** Test: Record focus and input polling when overlay closes. Branch: If focus lost, fix window focus; else compare CPU reads.
- **H004: Input latch timing differs.** Test: Trace $4016 writes and $4016/$4017 reads. Branch: If phase mismatch, inspect input scheduling; else trace game logic.
- **H005: Held versus edge-triggered button.** Test: Replay one-frame pulse and sustained press. Branch: If only one advances, document exact requirement; else inspect state.
- **H006: Controller port selection differs.** Test: Compare port 1 and port 2 reads. Branch: If wrong port, correct routing; else inspect poll.
- **H007: Input replay format misread.** Test: Validate --input syntax using existing NESRecomp tests. Branch: If invalid, correct fixture; else compare states.
- **H008: Input is ignored during message.** Test: Trace game input gate RAM state. Branch: If gated, identify condition; else compare codegen.
- **H009: Keyboard and gamepad diverge.** Test: Compare input byte stream for both devices. Branch: If unequal, fix translation; else rule out host.
- **H010: Menu overlay consumes key.** Test: Compare Esc-close followed by A in both modes. Branch: If swallowed, fix overlay handoff; else trace CPU.

### 2. Native code generation
- **H011: Indirect jump target missing.** Test: Inspect generated dispatch and missed-target logs. Branch: If target missing, regenerate seed; else inspect translation.
- **H012: Dynamic bank target stale.** Test: Compare mapper bank and native dispatch target. Branch: If stale, fix invalidation; else inspect memory.
- **H013: 6502 status flag mismatch.** Test: Trace P around first divergence. Branch: If different, isolate instruction lowering; else inspect registers.
- **H014: Stack pointer differs.** Test: Compare S and stack page around event. Branch: If different, inspect JSR/RTS/IRQ; else move to mapper.
- **H015: NMI code path differs.** Test: Trace NMI entry and return. Branch: If different, inspect codegen coverage; else check PPU.
- **H016: Branch cycle timing differs.** Test: Compare branch-taken cycles. Branch: If different, inspect timing templates; else rule out.
- **H017: Self-modifying RAM code untracked.** Test: Inspect RAM-code captures. Branch: If present, add deterministic coverage; else deprioritize.
- **H018: ROM dispatch fallback masks defect.** Test: Compare dispatch misses around event. Branch: If spike, inspect native coverage; else inspect state.
- **H019: Native state synchronization differs.** Test: Compare interpreter/native transition state. Branch: If mismatch, patch bridge; else check hardware.
- **H020: Generated source stale against ROM.** Test: Hash generated artifacts and verified ROM. Branch: If mismatch, regenerate in isolated build; else rule out.

### 3. Mapper 82 & banking
- **H021: PRG bank selection diverges.** Test: Trace Taito X1-017 PRG register writes. Branch: If different, inspect write path; else inspect reads.
- **H022: CHR bank selection diverges.** Test: Compare CHR bank map and PPU fetches. Branch: If different, inspect CHR mapping; else inspect tiles.
- **H023: Mapper RAM window differs.** Test: Compare $6000-$7FFF read/write mapping. Branch: If different, inspect RAM enable; else compare CPU.
- **H024: Mapper register write missed.** Test: Trace $7EF0-$7EFF writes. Branch: If missing, inspect bus interception; else rule out.
- **H025: Mirroring mode differs.** Test: Compare nametable mapping after writes. Branch: If different, inspect mirroring; else inspect PPU.
- **H026: Bank wrap differs.** Test: Test boundary bank values using existing mapper_test. Branch: If mismatch, patch wrap; else rule out.
- **H027: Power-on bank state differs.** Test: Compare initial mapper registers. Branch: If different, correct reset; else inspect later writes.
- **H028: Bank switch invalidates native cache incorrectly.** Test: Compare bank epoch/guard after writes. Branch: If stale, fix cache invalidation; else inspect dispatch.
- **H029: Mapper subvariant differs.** Test: Compare parsed cart metadata and known-dump correction. Branch: If mismatch, fix metadata; else rule out.
- **H030: Mapper 80/82 shared fix causes regression.** Test: Run both mapper-family fixtures after any patch. Branch: If regression, isolate change; else expand.

### 4. PPU, palette & display
- **H031: PPU status polling differs.** Test: Trace $2002 reads and vblank timing. Branch: If different, inspect PPU timing; else move on.
- **H032: CHR decode mismatch.** Test: Compare tile bytes and decoded patterns. Branch: If different, inspect decoder; else inspect bank.
- **H033: Palette RAM write differs.** Test: Trace $3F00-$3F1F writes. Branch: If different, inspect PPU palette path; else inspect rendering.
- **H034: Sprite zero hit differs.** Test: Compare sprite-zero flag at decision. Branch: If different, inspect PPU hit timing; else rule out.
- **H035: NMI timing differs.** Test: Compare frame NMI cycles. Branch: If different, inspect vblank edge; else rule out.
- **H036: OAM DMA differs.** Test: Compare $4014 DMA source and OAM. Branch: If different, inspect DMA; else rule out.
- **H037: Screen message is graphical corruption.** Test: Compare tilemap versus reference glyphs. Branch: If glyphs differ, inspect CHR; else treat as genuine message.
- **H038: Frame presentation masks progression.** Test: Compare CPU frame hash while window appears frozen. Branch: If CPU advances, inspect renderer; else inspect logic.
- **H039: Video mode changes timing.** Test: Compare windowed and borderless headless hashes. Branch: If different, isolate pacing side effect; else rule out.
- **H040: Heisei palette issue shares root cause.** Test: Compare PPU palette pathways across Koshien and Heisei. Branch: If shared, prioritize shared patch; else separate.

### 5. Audio, timing & scheduling
- **H041: Frame pacing starves input.** Test: Measure event-loop/input polling latency. Branch: If starvation, fix scheduler; else rule out.
- **H042: VSync stalls game loop.** Test: Compare VSync on/off frametime and audio. Branch: If correlated, inspect present loop; else rule out.
- **H043: Borderless mode causes CPU scheduling stall.** Test: Profile CPU/GPU time in display modes. Branch: If stall, isolate SDL path; else inspect audio.
- **H044: Audio underrun follows slow frames.** Test: Correlate audio queue and frametime. Branch: If correlated, fix pacing first; else audio independent.
- **H045: APU IRQ timing differs.** Test: Compare $4015 and IRQ state. Branch: If different, inspect APU; else rule out.
- **H046: DMC DMA affects control flow.** Test: Trace DMC DMA stalls. Branch: If different, inspect DMA scheduling; else rule out.
- **H047: NTSC region timing wrong.** Test: Compare cycles per frame and region selection. Branch: If wrong, fix region; else rule out.
- **H048: Wait-loop optimization misfires.** Test: Compare wait optimization enabled/disabled. Branch: If mismatch, isolate wait site; else rule out.
- **H049: Fast-forward or throttle persists.** Test: Inspect saved speed settings and environment. Branch: If enabled, reset isolated test config; else rule out.
- **H050: Fullscreen swap interval causes slowdown.** Test: Compare SDL swap interval and renderer backend. Branch: If correlated, test nonexclusive mode; else rule out.

### 6. ROM identity & protection
- **H051: Native and emulator ROM revisions differ.** Test: Hash both exact input files. Branch: If different, align ROM; else continue.
- **H052: Header correction differs.** Test: Compare NESRecomp known-dump metadata. Branch: If different, inspect correction; else rule out.
- **H053: ROM payload has trainer/extra bytes.** Test: Inspect iNES offsets and exact size. Branch: If unusual, test parser; else rule out.
- **H054: Accident message is intentional gameplay.** Test: Locate text reference and triggering branch. Branch: If normal event, reproduce conditions; else investigate.
- **H055: Accident message is anti-tamper.** Test: Locate conditional leading to message and checked memory. Branch: If integrity check, verify hardware behavior; else reject DRM theory.
- **H056: Save/NVRAM alters startup.** Test: Compare fresh isolated save state with existing save. Branch: If behavior changes, inspect persistence; else rule out.
- **H057: Checksum check reads incorrect bank.** Test: Trace ROM reads around check. Branch: If wrong bank, fix mapping; else inspect logic.
- **H058: Region/protection timing sensitive.** Test: Compare PAL/NTSC metadata and timing. Branch: If sensitive, inspect cycles; else rule out.
- **H059: Translation string lookup mistaken.** Test: Locate exact Japanese text bytes/tile indices. Branch: If different text, correct interpretation; else continue.
- **H060: Game uses random event state.** Test: Replay deterministic power-on and RNG state. Branch: If variable, seed fixture; else inspect divergence.

### 7. Build provenance & artifacts
- **H061: Native EXE built from stale source.** Test: Record Git tree, source hashes and build logs. Branch: If stale, rebuild isolated; else rule out.
- **H062: Native EXE uses different NESRecomp revision.** Test: Compare build manifest and engine commit. Branch: If different, align revisions; else rule out.
- **H063: CMake cache points at wrong repo.** Test: Inspect cache source paths. Branch: If wrong, configure fresh isolated dir; else rule out.
- **H064: Generated C differs between runs.** Test: Repeat generation and compare hashes. Branch: If nondeterministic, fix inputs; else rule out.
- **H065: Compiler flags change behavior.** Test: Compare Release/Debug flags. Branch: If discrepancy, isolate optimization; else rule out.
- **H066: Recomp-ui version changes input.** Test: Compare pinned submodule and overlay config. Branch: If changed, pin and retest; else rule out.
- **H067: Build seed coverage insufficient.** Test: Inspect cycle seed and missed dispatch. Branch: If low coverage, extend seed; else rule out.
- **H068: Game-specific configuration missing.** Test: Verify game.toml and generated config. Branch: If missing, restore; else rule out.
- **H069: Local patches not recorded.** Test: Compare working tree to pinned commit. Branch: If differences, catalog them; else rule out.
- **H070: Binary hash mismatch to baseline.** Test: Compare native EXE SHA-256 against inventory. Branch: If mismatch, identify build; else rule out.

### 8. Trace methodology & observability
- **H071: 240 frames too short.** Test: Run progressively longer bounded frame windows. Branch: If divergence later, bisect; else require input.
- **H072: No-input test misses transition.** Test: Replay exact A/Start sequence. Branch: If reproduced, trace; else adjust input.
- **H073: Frame hashes omit relevant PPU state.** Test: Inspect hash implementation coverage. Branch: If omitted, add separate state dump; else rely on hash.
- **H074: Trace output formats differ.** Test: Normalize frame indices and fields. Branch: If formatting only, avoid false divergence; else inspect.
- **H075: First divergence occurs within frame.** Test: Use --trace-frame around earliest mismatched frame. Branch: If localized, compare instructions; else widen.
- **H076: Host logs report interpreted fallback.** Test: Compare native cycle coverage near event. Branch: If fallback, inspect missing code; else continue.
- **H077: Reference emulator lacks deterministic trace.** Test: Use emulator debugger/logging export if supported. Branch: If unavailable, compare visual/input landmarks.
- **H078: Input replay timing differs between hosts.** Test: Record exact frame and latch phase. Branch: If different, normalize; else compare state.
- **H079: Tracing changes execution timing.** Test: Compare traced and untraced runs. Branch: If behavior changes, use minimal probes; else continue.
- **H080: Output files mixed across runs.** Test: Use unique per-run dirs and manifests. Branch: If contamination, rerun isolated; else trust.

### 9. Installer, settings & environment
- **H081: Installed game uses wrong ROM.** Test: Check installation.json and ROM hash. Branch: If mismatch, block launch; else rule out.
- **H082: Launcher starts generic runtime accidentally.** Test: Inspect process image path and command line. Branch: If generic, correct launcher; else native verified.
- **H083: Launcher passes truncated ROM path.** Test: Log fully quoted argument and SHA-256. Branch: If truncated, fix quoting; else rule out.
- **H084: Settings from another game leak.** Test: Compare per-game config paths. Branch: If shared, isolate; else rule out.
- **H085: Window focus prevents controls.** Test: Log foreground window at input. Branch: If wrong, restore focus; else rule out.
- **H086: Shortcut targets stale executable.** Test: Inspect .lnk target and working directory. Branch: If stale, regenerate safely; else rule out.
- **H087: Destination path duplicate nested folder.** Test: Compare displayed path and installed path. Branch: If duplicated, fix idempotent path; else rule out.
- **H088: Config fullscreen mapping incorrect.** Test: Compare 0/1/2 settings and SDL flags. Branch: If wrong, fix launcher mapping; else rule out.
- **H089: Runtime DLL differs between installations.** Test: Hash SDL2 and VC runtime files. Branch: If different, pin tested set; else rule out.
- **H090: Installer progress masks finalization failure.** Test: Trace stage completion and error state. Branch: If mismatch, correct milestone UI; else rule out.

### 10. Cross-game regression & release gates
- **H091: Mapper 82 fix breaks Stadium 3.** Test: Run Stadium 3 native baseline after patch. Branch: If regression, rollback; else proceed.
- **H092: Mapper 82 fix breaks Heisei.** Test: Run Heisei palette and startup tests. Branch: If regression, rollback; else proceed.
- **H093: Mapper 80 games affected indirectly.** Test: Run Stadium and Stadium 88 smoke tests. Branch: If regression, isolate shared code; else proceed.
- **H094: Input fix breaks other games.** Test: Run five-game input replay matrix. Branch: If regression, scope fix; else proceed.
- **H095: PPU fix changes frame hashes.** Test: Compare all five no-input baseline hashes. Branch: If changed, inspect intended differences.
- **H096: Audio fix changes game timing.** Test: Compare cycle hashes and audio buffers. Branch: If divergence, isolate scheduler.
- **H097: Save compatibility regresses.** Test: Test existing save copies in isolated dirs. Branch: If regression, rollback or migrate.
- **H098: Clean Windows build fails.** Test: Build from pinned clean checkout with toolchain. Branch: If failure, document prerequisite; else pass build gate.
- **H099: ROM-derived artifact enters release.** Test: Audit staged ZIP and generated source provenance. Branch: If found, block publication.
- **H100: False gameplay pass recorded.** Test: Require title-to-menu progression and controls. Branch: If not demonstrated, mark untested.

## Safeguards
- Preserve the five working native installations, ROMs, saves, original WinForms installer, and pinned source.
- Never stage, commit, push, tag, publish, or alter repository visibility.
- Use the generic interpreter only as a private diagnostic reference, not the release product.
- Store outputs in ignored local inventory/build directories; no fabricated test outcomes.