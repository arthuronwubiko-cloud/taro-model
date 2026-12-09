---
name: site-legal-check
description: Use when preparing a website or web app for launch and auditing privacy policies, cookie consent, terms, commercial disclosures, security headers, or baseline accessibility compliance.
---
# Site Legal Check

Run a 20-point pre-launch operational audit covering privacy, legal disclosures, consent, security hygiene, and accessibility. *(Technical/operational checklist, not formal legal advice.)*

## Trigger Cues
- **User asks:** "pre-launch check", "legal check", "privacy/GDPR/cookie audit", "ready to launch website?", "compliance checklist"
- **Do NOT use when:** Only auditing WCAG contrast/screen-reader details (use `accessibility-review`) or code vulnerabilities (use `security-audit`).

## 20-Point Checklist
- **Privacy & Data (1–6):** (1) Dated Privacy Policy in footer, (2) Terms of Service in footer, (3) Cookie banner with Reject/Accept parity before non-essential trackers fire, (4) Analytics gated on consent / IP-anonymized, (5) DSAR contact/form, (6) Unchecked consent boxes near forms.
- **Commercial & Regulatory (7–11):** (7) Legal entity name, address, email, (8) Pricing/tax/renewal/cancellation clarity, (9) Refund/return policy, (10) Affiliate/sponsored disclosures, (11) Age gate/COPPA notice if applicable.
- **Technical Hygiene (12–15):** (12) HTTPS + no mixed content, (13) `HSTS`/`CSP`/`X-Content-Type-Options`/`Referrer-Policy` headers, (14) Self-hosted or consent-safe fonts/CDNs, (15) `robots.txt` & `sitemap.xml` (no staging/admin leaks).
- **Accessibility & Rights (16–20):** (16) Accessibility statement, (17) Full keyboard nav (including cookie banner), (18) 4.5:1 / 3:1 contrast, (19) `alt` text & `<label>`s, (20) One-click email unsubscribe.

## Output
Mark each **PASS**, **FAIL**, or **N/A** with exact `file:line` or route references and concrete fixes for every **FAIL**.