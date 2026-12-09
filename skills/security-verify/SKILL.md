---
name: security-verify
description: Use after security fixes are implemented to rescan the repo, independently verify root-cause remediation, apply release gates, and generate a sign-off report.
---
# Security Verify (`ateam-security-audit`)

Independently verify that security fixes resolve reported vulnerabilities without regressions, enforce release gates, and emit `.security-audit/VERIFY-REPORT.md`.

## Trigger Cues
- **User asks:** "verify security fixes", "rescan after patch", "security sign-off", "ready to merge security PR?"
- **Loop Position:** **Step 3 of 3** (`security-audit` -> `security-fix` -> `security-verify`).
- **REQUIRED SUB-SKILL:** Use `verification-before-completion`—never mark a gate PASS without fresh scanner & test output.

## Workflow
1. **Rescan**: Re-run all applicable scanners (`gitleaks`, `semgrep`, `osv-scanner`, `checkov`, `zizmor`, dependency audits).
2. **Independent Check**: Inspect patched code against `.security-audit/` findings (verify root cause, not just scanner silence), run full + security regression tests, confirm zero raw secrets/debug bypasses.
3. **Apply Gate**:
   - **PASS**: Zero unresolved `CRITICAL`/`HIGH` findings, clean rescans, tests passing, exposed secrets rotated.
   - **FAIL**: Any remaining `CRITICAL`/`HIGH`, failing test, or unrotated secret -> route back to `security-fix`.
4. **Write `.security-audit/VERIFY-REPORT.md`**: Gate verdict, before/after scanner diff, per-finding status, residual risks.