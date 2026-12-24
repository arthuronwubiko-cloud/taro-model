# Legends of the Taros — Roblox Edition (Phase 1 + Phase 2)

Playable Roblox vertical slice of **Legends of the Taros: The Day Has Come**, built in **Luau** and managed with **Rojo**.

## Included Systems
- **Phase 1 — Core Combat & World:**
  - Procedurally built **Dawnlight Hub Plaza**, **Pathway Awakening Shrine**, **Blacksmith Forge**, and **Boss Trial Arena**
  - **100-HP baseline** + Stamina + Spirituality pools
  - Server-authoritative **3-hit melee combo** (`LMB`), **Critical Parry** (`F`), **Dodge Roll with i-frames** (`Q`), **Armament Aura** (`H`), and **Pathway Skills** (`Z` Bolt, `X` Distortion, `C` Domain Burst)
  - Telegraphed **Ashen Marauders** and the 2-phase **Taros Element Titan** boss with ground telegraph rings, stagger-on-parry, and boss health bar
- **Phase 2 — Pathways, Constellation Skill Tree, Forging & Saving:**
  - All **31 Arcane Pathways** with authentic color palettes and **Sequence 10 → Sequence 0** ascension
  - Full **45-Node Astral Constellation Skill Tree** (5 pillars × 9 nodes, prerequisites, Keystones, Leaf Refund, Full Respec)
  - **Inventory & Blacksmith Forging** (9 authentic weapons + smelting materials dropped by enemies & bosses, with visible welded 3D weapon models)
  - **DataStoreService** persistence (`TarosSave_v1`) with graceful local Studio fallback

## Quick Start in Roblox Studio
```bash
git sparse-checkout add roblox
git pull
cd roblox
rojo serve
```
1. Open **Roblox Studio** with a blank **Baseplate** place.
2. Click **Plugins** → **Rojo** → **Connect**.
3. Press **Play (F5)**!

## Controls
| Key | Action |
| :--- | :--- |
| `Shift` (Hold) | Sprint (1.55x speed, drains Stamina while moving) |
| `Left Click` | 3-Hit Melee Combo |
| `F` | Critical Parry (reflects damage & staggers telegraphed hits) |
| `Q` | Dodge Roll (i-frames) |
| `H` | Toggle Armament Aura (Haki) |
| `Z` / `X` / `C` | Pathway Skills (Bolt / Distortion / Domain Burst) |
| `P` | Open **31 Arcane Pathways** & Ascension panel |
| `K` | Open **45-Node Constellation Skill Tree** |
| `B` | Open **Inventory & Blacksmith Forge** |
| `E` | Interact with Shrine or Forge in Dawnlight Hub Plaza |
