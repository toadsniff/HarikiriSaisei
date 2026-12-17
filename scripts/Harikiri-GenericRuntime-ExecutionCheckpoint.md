# Harikiri Saisei: Parallel Execution Checkpoint

## Executed against available evidence
- Parsed the saved generic-runtime feasibility report from the pinned NESRecomp checkout.
- Confirmed source evidence of `cyc_interp`, `cyc_window`, `cyc_window_dev`, and `cyc_native_none.c`.
- Produced an evidence-labeled dependency graph, plus a read-only Windows batch probe for all five ROM headers and generic CMake targets.

## Current critical path
1. Run batch mapper/target discovery on the actual Windows workspace.
2. Compare all five verified mapper IDs against the generic host's hardware implementation.
3. Build `cyc_window` in an isolated development output directory, without generated game-specific code.
4. Test one ROM with verified hash, then all five sequentially; record exit code, logs, graphics, audio and input.
5. Only after runtime evidence, develop the separate compiler-free installer and review redistribution.

## Parallel branches
- **Mapper matrix:** ROM headers, submapper, CHR/PRG banking, board support.
- **Build targets:** CMake dependencies, `cyc_native_none`, source-only generic host.
- **UI:** optional recomp-ui build and settings persistence.
- **Installer:** ROM validation and game-specific saves, no production patch yet.
- **Release:** license notices, source provenance, artifact audits.

## Alternatives
| Tactic | Advantages | Risks | Falsification |
|---|---|---|---|
| Existing `cyc_window` | Minimal shared changes | Mapper/overlay compatibility | Cannot load a supported ROM correctly |
| Extend generic host | Keeps shared engine | Scope growth and regressions | Changes require game-specific generated code |
| Local recompilation fallback | Proven native development route | Compiler still needed on user PC | Not suitable if compiler-free is mandatory |

## Preservation
- Existing native installations, private binaries, and Git checkpoints remain untouched.
- No public release or repository visibility change performed.
- A generic interpreter is **not** equivalent to static native recompilation.
- No claims of generic runtime gameplay success until tested on Windows.
