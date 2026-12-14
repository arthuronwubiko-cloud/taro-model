# Site Architecture, Design System & Audits (`site/`)

Comprehensive engineering record of the **Ironspire Almanac** static web application deployed via `vercel.json`.

---

## 1. Design System Specification (`site/styles/tokens.css`, `main.css`)

| Token / Rule | Lampblack Night Folio (`:root`) | Aged Vellum Day Folio (`[data-theme="day"]`) | Verification |
| :--- | :--- | :--- | :--- |
| Primary Background (`--bg`) | `#161310` | `#f4efe6` | Contrast vs `--ink`: >= 12.1:1 |
| Surface / Card (`--surface`) | `#211c17` | `#eae2d4` | Surface separation > 5% L |
| Elevated Surface (`--surface-elevated`) | `#2b241e` | `#dfd4c2` | Contrast vs `--ink-muted`: >= 6.7:1 |
| Primary Ink (`--ink`) | `#f0e7d8` | `#1c1713` | WCAG AAA text legibility |
| Muted Ink (`--ink-muted`) | `#c4b6a1` | `#4a4035` | Verified >= 4.5:1 across all cards |
| Primary Accent (`--accent-gold`) | `#d6a64e` | `#7c4f0a` | Verified >= 4.5:1 against `--surface` |
| Secondary Accent (`--accent-verdigris`) | `#64c4ab` | `#165e51` | Verified >= 4.5:1 against `--surface` |
| Primary Button (`--btn-bg` / `--btn-ink`) | `#d6a64e` / `#161310` | `#784b08` / `#fcf8f1` | Verified >= 7.0:1 ratio |

### Typography & Responsive Craft
- **Display Serif:** `"Palatino Linotype", "Book Antiqua", Palatino, Georgia, serif`
- **UI Sans:** `"Segoe UI", "Helvetica Neue", system-ui, -apple-system, sans-serif`
- **Monospace:** `"JetBrains Mono", ui-monospace, SFMono-Regular, Menlo, Consolas, monospace`
- **Layout:** Asymmetric two-column hero grid (`hero-grid`), alternating editorial ledger rows (`chapter-grid`), stacked responsive drawer under `760px`, zero horizontal overflow (`360px` container inside `375px` viewport with >= `19.2px` element spacing).

---

## 2. Developer Handoff & Deployment Configuration (`vercel.json`)

- **Vercel Static Delivery (`version: 2`, `framework: null`, `outputDirectory: "site"`):**
  - Clean URL routing enabled (`cleanUrls: true`, `trailingSlash: false`): `/` -> `index.html`, `/install` -> `install.html`, `/play` -> `play.html`, `/legal` -> `legal.html`.
  - Pre-deploy verification command (`buildCommand: "node scripts/verify-site.mjs"`).
  - Zero external npm packages (`package.json` uses Node v22 built-in modules only).
- **Client Data Modules (`site/scripts/`):**
  - `game-data.js`: Static catalog exposing all 45 Skill Tree nodes, 30 creatures across 6 biomes and 8 classifications, 30 Original Arcane Paths, 10 Bloodline Lineages (lore only), Top 10 Gaming Linux Distros, Controls Matrix (4 profiles with remappable controller details), and 13 key Slash Commands (including `/controller status`).
  - `app.js`: Pure `createElement` / `textContent` DOM renderer (zero `innerHTML`). Enforces Skill Tree `requires` graph rules, leaf refunds (`15g`), full resets (`50g`), Realistic Forge scoring (`0.72` Heat / `0.85` Timing), Bestiary filters, OS/Distro copy buttons, OS-aware standalone `.exe`/`.dmg`/`.tar.gz` download auto-highlight (`initOsDownloadDetect`), and Day/Night `localStorage` toggle (`taros-folio-theme`).
  - `motion.js`: Progressive `IntersectionObserver` scroll transitions with instant fallback under `prefers-reduced-motion: reduce`.

---

## 3. Design Critique & Live Browser Remediation Log

Tested live on Chromium across `1280×800` Desktop and `375×812` Mobile viewports:
1. **Anti-Cliché Gate:** Verified zero `#0f172a` slate surfaces, zero gradient keyword text (`background-clip: text`), zero pulsing headline badges, zero external CDN fonts, zero generic bento card grids, and zero overlaid hero clutter.
2. **Defect Caught & Resolved (#1 — Mobile `375px` Header Overlap):** Initial mobile pass showed `"Legends of the Taros"` brand text touching the `"Menu"` button. Adjusted `760px` breakpoint styling (`28px` crest, `0.85rem` nowrap brand label, mobile container padding `0.625rem`, compact `Day Vellum` toggle, and hiding redundant top CTA inside header since it appears inside both mobile drawer and Hero). Re-verified in Chromium: **`19.20px` clear gap** between every control, `0px` horizontal overflow.
3. **Defect Caught & Resolved (#2 — Disabled Skill Node Contrast):** Added explicit `.btn:disabled` rule (`--surface-inset` fill + `--ink-muted` text) so locked Skill Tree buttons recede cleanly against enabled brass `"Unlock (1 SP)"` buttons.
4. **Defect Caught & Resolved (#3 — Install Copy Buttons Without `data-copy`):** Three `.copy-btn` controls in `site/install.html` (macOS Option A, macOS Option B, Linux Option A) lacked a `data-copy` attribute, causing `initCopyButtons()` in `site/scripts/app.js` to ignore clicks. Updated the delegated selector to `[data-copy], .copy-btn`, synced macOS Option A (`--deep` entitlements + `codesign` fallback) and `site/index.html` (`2000m Globe Wrap · 11 Biomes · 24m Chunks`), and verified via Playwright Chromium across `1280×800`, `820×1024`, and `375×812` with `0` console/page errors and `0px` horizontal overflow.

---

## 4. WCAG 2.1 AA Accessibility Audit

- **Color Contrast:** All foreground/background token pairs mathematically verified >= `4.5:1` in both Night Folio and Day Vellum modes by `scripts/verify-site.mjs`.
- **Keyboard & Focus:** Skip-to-content link (`.skip-link`), high-contrast `3px solid var(--accent-gold)` `:focus-visible` outlines, `Escape` closes mobile menu drawer, accessible `role="tablist"` + `aria-selected` tab switching, native `<details>`/`<summary>` accordions, and minimum `44px` interactive height.
- **Reduced Motion:** Complete CSS & JS honor for `(prefers-reduced-motion: reduce)`.

---

## 5. Site Legal & Security Audit (`vercel.json`, `site/legal.html`, `verify-site.mjs`)

- **Security Headers:** Strict `Content-Security-Policy: default-src 'self'; img-src 'self' data:; style-src 'self'; script-src 'self'; object-src 'none'; base-uri 'self'; frame-ancestors 'none'; form-action 'self'`, `Strict-Transport-Security`, `X-Content-Type-Options: nosniff`, `X-Frame-Options: DENY`, `Referrer-Policy`, `Permissions-Policy`.
- **DOM & Script Safety:** Automated build scan confirms zero inline `<script>`, zero inline `style="..."`, zero inline event handlers (`on*=`), zero `innerHTML`, zero `eval()`/`document.write()`, and path-traversal protection (`resolved.startsWith(siteRoot + path.sep)`) in `scripts/serve-site.mjs`.
- **Privacy & IP Compliance:** Zero analytics trackers, zero third-party requests, explicit IP independence notice (`100%` original lore verified by CI word-scan across `HOW_TO_INSTALL.md`, `HOW_TO_PLAY.md`, `site/`, and `lotm_vertical_slice/`).
