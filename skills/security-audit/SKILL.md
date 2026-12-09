---
name: security-audit
description: Use when auditing a repository for vulnerabilities, hardcoded secrets, dependency risks, IaC misconfigurations, or insecure CI/CD workflows. Don't use for fixing findings (use security-fix).
---
# Security Audit (`ateam-security-audit`)

Scope a repository, run available security scanners, perform targeted AI security review, and persist structured findings in `.security-audit/`.

## Trigger Cues
- **User asks:** "security audit", "scan for vulnerabilities", "check for secrets", "audit CI/CD", "security review"
- **Loop Position:** **Step 1 of 3** (`security-audit` -> `security-fix` -> `security-verify`).
- **Redaction Rule:** NEVER print or write raw secret values into `.security-audit/` or chat—always redact (e.g., `ghp_****abcd`).

## Workflow
1. **Scope**: Map languages, manifests, IaC (Docker/Terraform/K8s), `.github/workflows/`, trust boundaries, and auth layers.
2. **Run Scanners**: Execute installed tools (`gitleaks`, `semgrep`, `osv-scanner`, `checkov`, `zizmor`, `npm audit`, `pip-audit`) and record exact outputs (noting any missing tools).
3. **Manual AI Review**: Check AuthN/AuthZ/IDOR, injection (SQLi/cmd/SSRF/XSS/template), deserialization, path traversal, and CI `pull_request_target` / unpinned actions.
4. **Write `.security-audit/AUDIT-REPORT.md`**: Group by `CRITICAL`/`HIGH`/`MEDIUM`/`LOW` with `file:line`, exploit scenario, and remediation.
- **Next Step Cue:** Hand off to `security-fix` once findings are documented.