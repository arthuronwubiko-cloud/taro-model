---
name: lean-code
description: Use when working in large codebases, optimizing context/token usage, or aiming for minimal, surgical, high-signal code changes without speculative refactoring.
---
# Lean Code

Write, refactor, and debug with maximum signal and minimal waste in both code complexity and context/token usage.

## Trigger Cues
- **User asks:** "keep it lean", "minimal diff", "surgical fix", "token-efficient", "large codebase", "don't over-engineer"
- **Anti-Pattern Cues (Stop & Trim):**
  - Reading whole 1,000-line files instead of grepping first
  - Adding helper abstractions for a single-use operation
  - Rewriting unrelated formatting, comments, or adjacent functions

## Principles
1. **Read Surgically**: Search with `rg`/grep first; view only targeted line ranges.
2. **Surgical Edits**: Change only what solves the task; reuse standard library and existing utilities before adding dependencies.
3. **Simplify Before Adding**: Remove dead branches and unused imports you touch; avoid speculative generalization.
4. **Crisp Reporting**: Cite exact file paths, symbol names, and verification outputs without narrating obvious code.
5. **Handoff Cue**: For tangled legacy call chains, pair with `untangle-and-debug`.