---
name: look-around
description: Use when the user says "look around", "/look-around", or asks for a fast project-wide health, git, log, design, or security sweep of an unfamiliar or active repository.
---
# Look Around

Perform a fast, read-only, project-wide sweep across git state, build/test health, docs/logs, code structure, and security, then surface prioritized next actions.

## Trigger Cues
- **User asks:** "look around", "/look-around", "what's the state of this repo?", "health check", "repo overview"
- **Do NOT use when:** User already knows the specific bug (use `systematic-debugging`) or wants a deep vulnerability audit (use `security-audit`).

## Sweep Checklist
1. **Git & Workspace**: `git status`, current branch, `git log -n 10 --oneline`, dirty/untracked files.
2. **Build & Tests**: Detect manifests (`package.json`, `pyproject.toml`, `Cargo.toml`, `go.mod`, `Makefile`); run quick non-destructive checks or note available test/lint commands.
3. **Docs, Logs & Debt**: Check `README.md`, `ARCHITECTURE.md`, `VERIFICATION-LOG.md`, error logs, and `TODO`/`FIXME` hotspots.
4. **Structure & Design**: Flag oversized files, duplicated logic, or dead code.
5. **Security Quick Scan**: Check for committed `.env`, hardcoded secrets, or obviously permissive configs.

## Output & Handoff Cues
Report **Snapshot** -> **Findings** (`Critical` / `Warning` / `Info` with `file:line`) -> **Top 3 Next Steps**, routing to:
- `security-audit` if secrets/vulnerabilities appear
- `systematic-debugging` / `untangle-and-debug` if tests fail
- `doc-verification-sync` if docs are stale