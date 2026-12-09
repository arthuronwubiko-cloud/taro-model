# Legends of the Taros: The Day Has Come

> **Open-World 3D Action RPG Vertical Slice** built with **Godot Engine 4.3+**, accompanied by standalone install/play manuals and a zero-dependency **Vercel** static companion website.

---

## Quick Navigation

| Resource | Purpose | Location |
| :--- | :--- | :--- |
| **How to Install** | Windows 10/11, macOS Universal, Top 10 Gaming Linux Distros, Controllers & Mobile | [HOW_TO_INSTALL.md](HOW_TO_INSTALL.md) |
| **How to Play** | First 10 Minutes, Controls Matrix, 30 Paths, Forging, Aura Tutors, 45-Node Skill Tree & 30 Creatures | [HOW_TO_PLAY.md](HOW_TO_PLAY.md) |
| **Slash Command Wiki** | Exhaustive syntax for `/compass`, `/duel`, `/gmc`, `/camera`, `/tpbiome`, and sandbox tools | [WIKI_COMMANDS.md](lotm_vertical_slice/WIKI_COMMANDS.md) |
| **Game Vertical Slice** | Complete Godot 4.3+ source (`res://`) & automated verification suite | [lotm_vertical_slice/README.md](lotm_vertical_slice/README.md) |
| **Vercel Website** | Static HTML/CSS/JS companion manual (`outputDirectory: "site"`) with interactive Skill Tree & Bestiary | [site/](site/) · [vercel.json](vercel.json) |
| **Design & Audits** | Design system tokens, WCAG 2.1 AA, CSP security, legal check, and Chromium verification log | [docs/SITE-DESIGN-AND-AUDITS.md](docs/SITE-DESIGN-AND-AUDITS.md) |
| **Verification Ledger** | Commands run and verification evidence for game scripts and web build | [VERIFICATION-LOG.md](VERIFICATION-LOG.md) |

---

## Launch Locally

### Play the Godot 4.3+ Vertical Slice
```bash
godot --path lotm_vertical_slice
```
See [HOW_TO_INSTALL.md](HOW_TO_INSTALL.md) for Windows, macOS, and Top 10 Gaming Linux Distro setup commands.

### Preview & Verify the Vercel Website
```bash
node scripts/verify-site.mjs
node scripts/serve-site.mjs
```
Then open `http://localhost:4173` (clean routes `/`, `/install`, `/play`, `/legal`). Deploy directly on Vercel using `vercel.json`.