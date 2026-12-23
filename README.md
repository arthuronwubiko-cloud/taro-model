# Legends of the Taros: The Day Has Come

> <!-- README_RELEASE_START -->**Current Release: [`v1.8.1`](https://github.com/arthuronwubiko-cloud/taro-model/releases/tag/v1.8.1)** (`2026-12-23`, commit `2cb5b25`) · [Download page](https://taro-model.vercel.app/install) · [All releases](https://github.com/arthuronwubiko-cloud/taro-model/releases/latest)<!-- README_RELEASE_END -->

**Ascend through 31 arcane pathways, forge relics, tame 34 wild species, and fight telegraphed bosses across an open-world 3D Action RPG built in Godot 4.6.3 (GL Compatibility)** — shipped as single-file standalone downloads for Windows, macOS Universal, and Linux with zero runtime setup required.

![Legends of the Taros Title Screen](docs/critique/s_75.jpg)

- **Download & Play:** [`https://taro-model.vercel.app/install`](https://taro-model.vercel.app/install) or [GitHub Releases (`Latest`)](https://github.com/arthuronwubiko-cloud/taro-model/releases/latest)
- **Key Pillars:** 3-hit melee combos + parries + dodge i-frames · 31 pathways & 45-node constellation skill tree · 34 scaled/rigged creatures · Co-op replication (Alpha) · Experimental OpenXR VR · WCAG AA portal & accessibility controls

---

## Latest Verification Snapshot (`v1.7.1` · Run `50905781749`)

- **Godot 4.6.3 headless suite:** `45 / 45` suites · `254 / 254` tests · `7,172 / 7,172` assertions passed (`0` failed); Engine ERROR gate passed (`4 / 4` allowlisted `Label3D` dummy-renderer baseline).
- **Asset & shader audit:** `145 / 145` Manifest GLBs · `40 / 40` Studio GLBs · `96 / 96` PBR PNGs (`32` profiles) · `12` `.gdshader` files · `149` `.gd` files (`100` runtime scripts) · `0` banned IP tokens.
- **License audit:** `177` third-party asset records verified, `0` unrecorded files.
- **Release & site pipelines:** `verify:site`, `verify:release`, `test:packager`, `test:ci`, and live `Build Standalone Game` (`50905782061`) all green; GitHub Release `v1.7.1` marked `Latest` and synced to Vercel production (`74f0aa6`).

---

## Quick Navigation

| Resource | Purpose | Location |
| :--- | :--- | :--- |
| **Live Download Portal** | Auto-synced versioned standalone downloads (`v1.7.1`) | [`https://taro-model.vercel.app/install`](https://taro-model.vercel.app/install) |
| **GitHub Releases (`Latest`)** | Versioned `.exe`, `.zip`, Universal `.dmg`, `.tar.gz` & `release-manifest.json` | [Releases (`Latest`)](https://github.com/arthuronwubiko-cloud/taro-model/releases/latest) |
| **How to Install** | Windows 10/11, macOS Universal, Top 10 Gaming Linux Distros, Controllers & Mobile | [HOW_TO_INSTALL.md](HOW_TO_INSTALL.md) |
| **Download Quick Guide** | Concise platform download & OS verification sheet | [lotm_vertical_slice/DOWNLOAD_GUIDE.md](lotm_vertical_slice/DOWNLOAD_GUIDE.md) |
| **How to Play** | First 10 Minutes, 100-HP Baseline, Updated Keybinds, Controller Settings, 30 Paths, Forging, Aura, 45-Node Skill Tree, Phase 2 & Wave 2 Systems | [HOW_TO_PLAY.md](HOW_TO_PLAY.md) |
| **Slash Command Wiki** | Exhaustive syntax for `/compass`, `/torch`, `/controller`, `/duel`, `/gmc`, `/camera`, `/tpbiome`, and sandbox tools | [lotm_vertical_slice/WIKI_COMMANDS.md](lotm_vertical_slice/WIKI_COMMANDS.md) |
| **Game Vertical Slice** | Complete Godot 4.6.3 source (`res://`), 100 runtime scripts, 12 shaders & automated tests | [lotm_vertical_slice/README.md](lotm_vertical_slice/README.md) |
| **Changelog** | Release history from `v1.7.1` and `v1.7.0` back through Phase 2, Wave 2, and audit remediation | [lotm_vertical_slice/CHANGELOG.md](lotm_vertical_slice/CHANGELOG.md) |
| **Saga Plot & Foreshadowing** | 27-Volume saga bible, Five Epochs, and playable Volumes I–VI | [lotm_vertical_slice/docs/TAROS_SAGA_PLOT_AND_FORESHADOWING.md](lotm_vertical_slice/docs/TAROS_SAGA_PLOT_AND_FORESHADOWING.md) |
| **Test Harness Guide** | Headless Godot 4.6.3 runner, `TarosTestSuite` template & Engine ERROR gate | [lotm_vertical_slice/tests/README.md](lotm_vertical_slice/tests/README.md) |
| **Legal & Attribution** | Commercial-use license rules, credits & copyright register (`177` assets) | [lotm_vertical_slice/LEGAL_AND_ATTRIBUTION.md](lotm_vertical_slice/LEGAL_AND_ATTRIBUTION.md) |
| **Shader & Texture Guide** | Implemented 12-shader / 44-preset Omni-Surface PBR hub + AI replacement prompts | [docs/TEXTURE-AND-VFX-AI-GUIDE.md](docs/TEXTURE-AND-VFX-AI-GUIDE.md) |
| **Vercel Website** | Static HTML/CSS/JS companion manual & download hub (`outputDirectory: "site"`) | [site/](site/) · [vercel.json](vercel.json) |
| **Design & Audits** | Design tokens, WCAG 2.1 AA, CSP security, dynamic release sync & Chromium log | [docs/SITE-DESIGN-AND-AUDITS.md](docs/SITE-DESIGN-AND-AUDITS.md) |
| **Verification Ledger** | Exact commands run, CI run IDs, and verified outputs across releases | [VERIFICATION-LOG.md](VERIFICATION-LOG.md) |

---

## Play, Build & Verify Commands

### Download Standalone Build (No Godot Needed)
Download the current versioned build (**`v1.7.1`**) from [`https://taro-model.vercel.app/install`](https://taro-model.vercel.app/install) or [GitHub Releases (`Latest`)](https://github.com/arthuronwubiko-cloud/taro-model/releases/latest) — the Godot 4.6.3 runtime and packed game data are embedded inside each executable.

### Run from Source (Contributors)
```bash
godot --path lotm_vertical_slice
```

### Website, Asset, Release & Version Tooling (`package.json`)
```bash
npm run dev                  # Local static preview of site/
npm run verify               # Site checks (CSP, WCAG AA, guide parity) + 177-asset license audit
npm run verify:assets        # 145 Manifest GLBs, 40 Studio GLBs, 96 PBR PNGs, 12 shaders, 149 .gd scripts
npm run test:ci              # Unit tests for check_godot_errors.py engine ERROR gate
npm run verify:release       # Version parity, macOS Universal HiDPI, GLB headers (+ optional --manifest/--platform)
npm run test:packager        # End-to-end versioned packager & platform-filtered manifest verification
npm run version:bump -- --patch   # Bump version in project.godot & export_presets.cfg (or X.Y.Z / --minor)
npm run site:sync-release -- --version 1.7.1 --tag v1.7.1 --date 2026-12-21 --commit a5d815e
```
Clean website routes: `/`, `/install`, `/play`, `/legal`. Deployed on Vercel using [vercel.json](vercel.json).