---
name: security-fix
description: Use after a security audit when remediating vulnerabilities, patching findings in .security-audit/, or handling exposed secrets. Don't use for final sign-off (use security-verify).
---
# Security Fix (`ateam-security-audit`)

Remediate `.security-audit/` findings with root-cause fixes, isolated changes, and secret rotation guidance.

## Trigger Cues
- **User asks:** "fix security findings", "patch vulnerabilities", "remediate audit", "rotate leaked secret"
- **Loop Position:** **Step 2 of 3** (`security-audit` -> `security-fix` -> `security-verify`).
- **REQUIRED SUB-SKILL:** Use `using-git-worktrees` (or a dedicated branch) to isolate security patches when practical.

## Workflow
1. **Triage**: Sort `.security-audit/` findings `CRITICAL` -> `HIGH` -> `MEDIUM` -> `LOW`; group by shared root cause.
2. **Fix Root Causes**:
   - *Secrets*: Remove from code/history, move to env/secret manager, and give explicit **secret rotation steps** (treat committed secrets as compromised).
   - *Injection*: Parameterized queries, safe APIs, strict allowlists.
   - *AuthZ*: Server-side deny-by-default checks at every boundary.
   - *Deps/CI*: Upgrade vulnerable packages; pin GitHub Actions to full commit SHAs; scope `GITHUB_TOKEN`.
3. **Test & Update**: Add negative/abuse regression tests; mark remediated items in `.security-audit/`.
- **Next Step Cue:** Hand off to `security-verify` before claiming fixes are complete.