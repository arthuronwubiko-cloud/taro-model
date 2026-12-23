---
name: doc-verification-sync
description: Use when finishing features, refactors, or bugfixes and README.md, ARCHITECTURE.md, or VERIFICATION-LOG.md may be out of date, or when the user asks to sync docs with verified code.
---
# Doc Verification Sync

Keep `VERIFICATION-LOG.md`, `README.md`, and `ARCHITECTURE.md` synchronized with actual code and verified command outputs.

## Trigger Cues
- **User asks:** "sync docs", "update README", "update architecture", "log verification", "wrap up feature"
- **State cues:** Code/CLI/config changed in `git diff`, tests/builds just passed, or docs reference stale paths/flags
- **REQUIRED SUB-SKILL:** Use `verification-before-completion` before recording any passing status.

## Workflow
1. **Verify First**: Run tests, linter, typechecker, and/or build. Capture exact commands, pass/fail counts, and timestamps.
2. **Detect Drift**: Diff recent changes against `README.md` (setup, flags, env vars, usage), `ARCHITECTURE.md` (structure, data flow, boundaries), and `VERIFICATION-LOG.md`.
3. **Update `VERIFICATION-LOG.md`**: Create if missing; append date/time, branch/commit, commands run, exact results, and caveats.
4. **Sync `README.md` & `ARCHITECTURE.md`**: Update only sections affected by actual changes. Verify every referenced file path, symbol, and command exists.