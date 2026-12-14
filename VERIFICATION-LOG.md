# Verification Log — Legends of the Taros: The Day Has Come

Accurate, evidence-backed record of automated checks and live interactive inspections across the Godot 4.3+ vertical slice, standalone manuals, and Vercel static website.

---

## 1. Godot 4.3+ Vertical Slice Static Audit
- **Scope Verified:** All 22 GDScript `.gd` files in `lotm_vertical_slice/`, `project.godot`, `export_presets.cfg`, and `lotm_vertical_slice/tests/run_tests.gd`.
- **Static Checks Passed:**
  - `general/text_to_speech=true` confirmed at `project.godot`.
  - All **45/45 Skill Tree Nodes** wired across 5 branching pillars (`0` unwired nodes).
  - All **30/30 Creature Species** and **16/16 Signature Mechanics** handled (`0` unhandled).
  - GDScript 4.3 indentation/static check across touched `.gd` scripts (`controller_config.gd`, `player_controller.gd`, `enemy_ai.gd`, `racial_abilities.gd`, `hud_controller.gd`, `settings_system.gd`, `command_system.gd`, `progression_system.gd`, `tests/run_tests.gd`): `0` space-indent or mixed-indent lines.
  - Export presets configured for `"Windows Desktop"` (x64, `embed_pck=true`), `"macOS"` (Universal 2, ad-hoc signed), `"Linux"` (x64, `embed_pck=true`), Android, and iOS.
- **Originality Scan (`0` Matches):**
  - Executed case-insensitive scan for restricted external IP terms across `lotm_vertical_slice/`, `HOW_TO_INSTALL.md`, `HOW_TO_PLAY.md`, and `site/` -> **0 matches** (exit code `1`).
- **Runtime Note (VM Environment):**
  - No Godot binary is installed in this Linux devbox container; headless engine import (`godot --headless --import`), live execution of `res://tests/run_tests.gd`, and standalone binary exports run in GitHub Actions via [`.github/workflows/godot-check.yml`](.github/workflows/godot-check.yml) and [`.github/workflows/release.yml`](.github/workflows/release.yml).

---

## 2. Vercel Static Website & Manuals Gate (`node scripts/verify-site.mjs`)
- **Guide Parity:** `HOW_TO_INSTALL.md` === `lotm_vertical_slice/HOW_TO_INSTALL.md` and `HOW_TO_PLAY.md` === `lotm_vertical_slice/HOW_TO_PLAY.md` (confirmed with `cmp` and `verify-site.mjs`).
- **Security & CSP:** Validated `vercel.json` headers (`default-src 'self'`, `X-Frame-Options: DENY`, `X-Content-Type-Options: nosniff`, `Strict-Transport-Security`, `Referrer-Policy`, `Permissions-Policy`), zero inline `<script>`, zero inline `style="..."`, zero inline event handlers, zero `innerHTML`, zero `eval()`.
- **Accessibility Contrast (WCAG 2.1 AA):** Mathematical luminance verification confirmed every text/surface/accent/button pair reaches `>= 4.5:1` across both **Lampblack Night Folio** (`:root`) and **Aged Vellum Day Folio** (`[data-theme="day"]`).
- **Download Links & Catalog Completeness:** Exact `30` creatures, `45` skill tree nodes, and required standalone links (`LegendsOfTheTaros-Windows-x64.exe`, `LegendsOfTheTaros-macOS-Universal.dmg`, `LegendsOfTheTaros-Linux-x86_64.tar.gz`) in both `site/index.html` and `site/install.html`.

---

## 3. Live Chromium QA (`http://localhost:4173`)
Executed via live Chromium browser automation on Desktop (`1280×800`) and Mobile (`375×812`):
- **Errors & Network:** HTTP `200 OK` on `/`, `/install`, `/play`, `/legal`; `0` console errors, `0` uncaught pageerrors, `0` failed asset requests.
- **Visual & Interactive Checks:**
  - Verified all bespoke images (`hero-tinkertown.jpg`, `combat-waygate.jpg`, `legends_of_taros_logo.jpg`) render cleanly.
  - Verified interactive Day/Night theme switcher, 45-node Skill Tree unlock/undo/respec state transitions, Bestiary search (`Oni_Hanpon` -> `1`, `Aquatic` -> `4`), Install OS tabs & Top-10 Distro filter (`Nobara`), Play Controls Matrix (`PS5 DualSense`), and Realistic Forge sweet-spot slider calculation (`72% -> 30%` shifts `Mythic` to `Rare`).
  - Caught and resolved mobile `375×812` header overlap and disabled button contrast; re-verified `19.20px` clear margin between header elements, `0px` horizontal overflow, and clean vertical mobile navigation drawer.

---

## 4. Controller Settings, 100-HP Rebalance, Standalone Downloads & PR Update
- **Static Verification (`2026-12-09`):**
  - `node scripts/verify-site.mjs` -> exit `0` (`Guide parity`, `Originality & copy hygiene`, `CSP/DOM/link & download link checks`, `Night/Day WCAG 2.1 AA contrast`, `30 creatures / 45 nodes`).
  - Originality scan across `lotm_vertical_slice HOW_TO_INSTALL.md HOW_TO_PLAY.md site` -> `0` matches.
- **Live Chromium QA Pass #2 (`http://localhost:4173` at `1280×800` & `375×812`):**
  - Verified OS auto-detection updated `#hero-download-btn` to `"Download for Linux (.tar.gz)"`, populated `#detected-os-note`, and applied `.is-recommended` to the Linux standalone download card across Night Folio and Day Vellum themes.
  - Verified `/play` `"Balanced Around 100 Base HP"` ledger item, updated `PS5 DualSense` / `Xbox Series / Switch Pro` control rows, and `/controller status` command filter.
  - Caught and resolved 3 regressions in Pass #2:
    1. Mobile `375×812` `117px` horizontal overflow on `/install` tables -> constrained `.table-wrap` width, inline `code` wrapping, and `min-width: 0` / `minmax(0, 1fr)` grid tracks; re-verified `340px` `.table-wrap` containment and `0px` page horizontal overflow (`body.x === 0`, `html.x === 0` after horizontal wheel test).
    2. Literal markdown backticks in `/install` subtitle -> replaced with `<code>` tags; re-verified `hasBackticks: false`.
    3. Deep anchor/scroll jumps on `/play` skipping Section II reveal -> added `revealPassedTargets()` in `site/scripts/motion.js`; re-verified Section II reveals immediately when jumping directly to `#command-filter`.
- **GitHub Actions Godot 4.3 CI & Standalone Desktop Release:**
  - Verified headless Godot 4.3 `--import` (all 22 `.gd` scripts parse with 0 errors), `res://tests/run_tests.gd` headless unit suite, and standalone `.github/workflows/release.yml` packaging (`LegendsOfTheTaros-Windows-x64.exe`, `.zip`, Universal `.dmg` containing `Legends of the Taros.app`, and `LegendsOfTheTaros-Linux-x86_64.tar.gz`).

## 5. Production Hardening Pass
- **Godot 4.3 Headless Suite:** 859 tests passed with 0 failures after authoritative multiplayer validation, save migration/recovery, world LOD budgets, combat feedback, balance invariants, accessibility settings, and diagnostics coverage were added.
- **Security:** Remote joins require a generated room code and `wss://`; direct plaintext hosting is restricted to loopback.
- **Save Integrity:** Atomic `.tmp` writes rotate `.bak` backups and corrupted primary saves fall back to the latest backup.
- **Release Gate:** `npm run verify:release` validates export metadata and requires signing credentials for tagged releases.

## 6. Cross-Platform Release Packager
- **Packager Tests:** `npm run test:packager` exercises synthetic Windows PE, Linux ELF, macOS Universal 2, ZIP/TAR/GZ creation, executable permission preservation, SHA-256 manifest generation, and DMG-only orchestration.
- **Artifacts:** Windows x64 `.exe` + `.zip`, macOS Universal 2 `.zip` + `.tar` + `.dmg`, and Linux x86_64 `.tar.gz`.
- **Linux Compatibility:** Release manifest lists the ten supported gaming distributions: SteamOS/Bazzite, Nobara, Pop!_OS, CachyOS, Garuda, Arch, Fedora, Linux Mint, Ubuntu, and openSUSE Tumbleweed.
- **CI Gate:** `.github/workflows/release.yml` runs the packager test before export and uses the packager for both desktop artifact creation and DMG finalization.

## 7. Real Cross-Platform Export & Package Verification
- **Godot Engine:** Official Godot 4.3 stable engine and matching export templates.
- **Exports:** Windows x64 PE, Linux x86_64 ELF, and macOS Universal 2 (`x86_64` + `arm64`) were exported successfully.
- **Packages:** Windows `.exe`/`.zip`, macOS `.zip`/`.tar`/`.dmg`, and Linux `.tar.gz` were created and integrity-checked.
- **Archive Validation:** ZIP and TAR/GZ extraction checks passed; the macOS DMG passed `hdiutil verify`.
- **Manifest Validation:** SHA-256 checksums and byte sizes for all five published artifacts were verified.
- **Runtime Verification:** The full Godot suite passed 860 tests with 0 failures; the macOS exported executable was identified as a Universal 2 binary.

---

## 8. Skeletal Articulation, World Streaming, Settings & Doc/Site Sync (`2026-12-13` / `2026-12-14`)
- **Godot 4.3 CI (`main @ 1f569a8`):**
  - `Godot Check` (run `49163002395`): passed **Copyright / originality scan**, **Vercel static website & guide parity verification**, and **Import, parse & run tests (Godot 4.3 headless)** covering `23` test suites (`219` `_check` assertions in `lotm_vertical_slice/tests/run_tests.gd`, including `_test_endless_chunk_streaming_and_persistence`, `_test_escape_settings_and_moderation`, and `_test_skeletal_rigs_and_articulation`).
  - `Build Standalone Game` (run `49163002402`): passed **Export Windows, Linux & macOS (Godot 4.3 templates)**, **Code-sign macOS .app, Zip (ditto) & UDZO .dmg (native macOS)** (`macos-latest` with `--deep` + runtime entitlements + `codesign --verify --deep --strict`), and **Publish GitHub Release** (`latest-build`).
- **Static & Packaging Gates (`2026-12-14`):**
  - `npm run verify` (`node scripts/verify-site.mjs`) -> exit `0` (guide parity, originality/copy hygiene across 11 files, CSP/DOM/link checks, Night/Day WCAG 2.1 AA contrast >= `4.5:1`, `30` creatures, `45` skill nodes).
  - `npm run verify:release` -> exit `0`; `npm run test:packager` -> exit `0`.
  - GDScript indentation scan across all `.gd` files -> `0` leading-space lines; originality scan -> `0` matches.
- **Live Chromium QA Pass #3 (`http://localhost:4173` via Playwright):**
  - Verified `/`, `/install`, `/play`, and `/legal` across Desktop (`1280×800`), Tablet (`820×1024`), and Mobile (`375×812`): HTTP `200`, `0` console/page/request errors, `0px` horizontal overflow.
  - Caught and fixed `.copy-btn` selector in `site/scripts/app.js` (`[data-copy], .copy-btn`) so macOS & Linux `<pre>` copy buttons in `site/install.html` copy commands to clipboard and fire the `#site-toast` confirmation; re-verified clipboard contents in Chromium.
  - Synced `site/index.html`, `site/install.html`, `site/play.html`, `HOW_TO_PLAY.md`, `lotm_vertical_slice/HOW_TO_PLAY.md`, `lotm_vertical_slice/DOWNLOAD_GUIDE.md`, `lotm_vertical_slice/WIKI_COMMANDS.md`, `lotm_vertical_slice/CHANGELOG.md`, `docs/SITE-DESIGN-AND-AUDITS.md`, and removed 3 zero-byte empty stub files in `lotm_vertical_slice/tools/`.

