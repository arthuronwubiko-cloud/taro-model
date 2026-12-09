---
name: untangle-and-debug
description: Use when confronting unfamiliar, tangled, or legacy codebases to map execution paths and isolate bugs without reading entire files or blowing up context.
---
# Untangle and Debug

Map unfamiliar or tightly coupled legacy codebases efficiently and isolate root causes with minimal context waste.

## Trigger Cues
- **User asks:** "spaghetti code", "legacy codebase", "where does this get called?", "trace this bug", "unfamiliar repo"
- **Stop Cues:** If you catch yourself reading >100 lines of an unrelated module, stop and `rg` for the exact symbol or error string instead.
- **Pair with:** `systematic-debugging` (root-cause discipline) and `lean-code` (minimal edits).

## Workflow
1. **Anchor on Symptom**: Start from the exact error message, failing test, route, or CLI command using `rg`.
2. **Map Call Chain Breadth-First**: Read only signatures and 20–50 line slices along `Entry -> Handler -> Service -> Data/Side-effect`. Mark global/shared state mutations.
3. **Binary-Search Divergence**: Narrow where expected state diverges from actual state via targeted logging, assertions, or a minimal reproducer.
4. **Fix Minimally & Verify**: Patch the root cause without destabilizing unrelated legacy behavior; add a regression test.