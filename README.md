# Legends of the Taros: The Day Has Come

> **Open-World 3D Action RPG** with **self-contained desktop executables** (`.exe`, Universal Apple Silicon + Intel `.dmg`, Linux `.tar.gz` — no Godot installation required), **100-HP starting balance**, full **remappable controller settings**, standalone install/play manuals, and a zero-dependency **Vercel** companion website.

---

## Quick Navigation

| Resource | Purpose | Location |
| :--- | :--- | :--- |
| **Standalone Releases** | Self-contained Windows `.exe`/`.zip`, macOS Universal `.dmg`, and Linux `.tar.gz` | [HOW_TO_INSTALL.md](HOW_TO_INSTALL.md#direct-standalone-downloads-zero-dependencies) |
| **How to Install** | Windows 10/11, macOS Universal, Top 10 Gaming Linux Distros, Controllers & Mobile | [HOW_TO_INSTALL.md](HOW_TO_INSTALL.md) |
| **How to Play** | First 10 Minutes, 100-HP Baseline, Controller Settings, 30 Paths, Forging, Aura Tutors, 45-Node Skill Tree & 30 Creatures | [HOW_TO_PLAY.md](HOW_TO_PLAY.md) |
| **Slash Command Wiki** | Exhaustive syntax for `/compass`, `/controller`, `/duel`, `/gmc`, `/camera`, `/tpbiome`, and sandbox tools | [WIKI_COMMANDS.md](lotm_vertical_slice/WIKI_COMMANDS.md) |
| **Game Vertical Slice** | Complete Godot 4.3 source (`res://`), CI exports, & automated verification suite | [lotm_vertical_slice/README.md](lotm_vertical_slice/README.md) |
| **Vercel Website** | Static HTML/CSS/JS companion manual & download hub (`outputDirectory: "site"`) | [site/](site/) · [vercel.json](vercel.json) |
| **Design & Audits** | Design system tokens, WCAG 2.1 AA, CSP security, legal check, and Chromium verification log | [docs/SITE-DESIGN-AND-AUDITS.md](docs/SITE-DESIGN-AND-AUDITS.md) |
| **Verification Ledger** | Commands run and verification evidence for game scripts and web build | [VERIFICATION-LOG.md](VERIFICATION-LOG.md) |

---

## Play or Run Locally

### Download Standalone Build (No Godot Needed)
Download directly from GitHub Releases (linked in `/install` and [HOW_TO_INSTALL.md](HOW_TO_INSTALL.md))—the engine runtime and packed game data are embedded inside the executable.

### Or Run from Source (Contributors)
```bash
godot --path lotm_vertical_slice
```

### Preview & Verify the Vercel Website
```bash
node scripts/verify-site.mjs
node scripts/serve-site.mjs
```
Clean routes: `/`, `/install`, `/play`, `/legal`. Deploy directly on Vercel using `vercel.json`.