# Verification Log — Legends of the Taros: The Day Has Come

Accurate, evidence-backed record of automated checks and live interactive inspections across the Godot 4.3+ vertical slice, standalone manuals, and Vercel static website.

---

## 1. Godot 4.3+ Vertical Slice Static Audit
- **Scope Verified:** All 21 GDScript `.gd` files in `lotm_vertical_slice/`, `project.godot`, `export_presets.cfg`, and `lotm_vertical_slice/tests/run_tests.gd`.
- **Static Checks Passed:**
  - `general/text_to_speech=true` confirmed at `project.godot`.
  - All **45/45 Skill Tree Nodes** wired across 5 branching pillars (`0` unwired nodes).
  - All **30/30 Creature Species** and **16/16 Signature Mechanics** handled (`0` unhandled).
  - GDScript 4.3 static syntax/reference audit across 21 `.gd` scripts: `0` errors.
  - Export presets configured for Windows x64, macOS Universal (`etc2_astc=true`), Linux/X11, Android, and iOS.
- **Originality Scan (`0` Matches):**
  - Executed case-insensitive scan for restricted external IP terms across `lotm_vertical_slice/`, `HOW_TO_INSTALL.md`, `HOW_TO_PLAY.md`, and `site/` -> **0 matches**.
- **Runtime Note (VM Environment):**
  - The Godot 4.3 desktop engine binary is not installed in this Linux devbox container; full engine import (`godot --headless --import`) and live execution of `res://tests/run_tests.gd` run via the `godot-tests` job (`barichello/godot-ci:4.3`) in [`.github/workflows/godot-check.yml`](.github/workflows/godot-check.yml).

---

## 2. Vercel Static Website & Manuals Gate (`node scripts/verify-site.mjs`)
- **Guide Parity:** `HOW_TO_INSTALL.md` === `lotm_vertical_slice/HOW_TO_INSTALL.md` and `HOW_TO_PLAY.md` === `lotm_vertical_slice/HOW_TO_PLAY.md`.
- **Security & CSP:** Validated `vercel.json` headers (`default-src 'self'`, `X-Frame-Options: DENY`, `X-Content-Type-Options: nosniff`, `Strict-Transport-Security`, `Referrer-Policy`, `Permissions-Policy`), zero inline `<script>`, zero inline `style="..."`, zero inline event handlers, zero `innerHTML`, zero `eval()`.
- **Accessibility Contrast (WCAG 2.1 AA):** Mathematical luminance verification confirmed every text/surface/accent/button pair reaches `>= 4.5:1` across both **Lampblack Night Folio** (`:root`) and **Aged Vellum Day Folio** (`[data-theme="day"]`).
- **Catalog Completeness:** Exact `30` creatures across `6` biomes/`8` classifications and `45` skill tree nodes across `5` pillars verified in `site/scripts/game-data.js`.

---

## 3. Live Chromium QA (`http://localhost:4173`)
Executed via live Chromium browser automation on Desktop (`1280×800`) and Mobile (`375×812`):
- **Errors & Network:** HTTP `200 OK` on `/`, `/install`, `/play`, `/legal`; `0` console errors, `0` uncaught pageerrors, `0` failed asset requests.
- **Visual & Interactive Checks:**
  - Verified all bespoke images (`hero-tinkertown.jpg`, `combat-waygate.jpg`, `legends_of_taros_logo.jpg`) render cleanly.
  - Verified interactive Day/Night theme switcher, 45-node Skill Tree unlock/undo/respec state transitions, Bestiary search (`Oni_Hanpon` -> `1`, `Aquatic` -> `4`), Install OS tabs & Top-10 Distro filter (`Nobara`), Play Controls Matrix (`PS5 DualSense`), and Realistic Forge sweet-spot slider calculation (`72% -> 30%` shifts `Mythic` to `Rare`).
  - Caught and resolved mobile `375×812` header overlap and disabled button contrast; re-verified `19.20px` clear margin between header elements, `0px` horizontal overflow, and clean vertical mobile navigation drawer.
