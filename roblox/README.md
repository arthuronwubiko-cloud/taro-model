# Legends of the Taros — Roblox Studio Edition (First Sea v2)

Playable **Roblox Studio (`Luau` / `Rojo`)** Unified First Sea (`Lv 1 – Lv 1,850`) edition of **Legends of the Taros**, isolated strictly inside `roblox/` (separate from the Godot project and website).

## Core Architecture
- **21 Organic Permanent Islands (`#0–#20`) + 6 Vaulted 20-Day Phenomena (`#21–#26`):**
  - `#0 Sanctuary of the Tarot` (`[0, 0, 0]`) — Peaceful Safe Hub (Fruit Gacha, Pathway Gacha, Fruit Trader, Safe-Zone Trading Tables, Title Specialist, Stat Refund Mystic, Top-Aura Statues, Home Anchor, Boat Dealer).
  - `#1 Tethered Docks of Tingen` (`Lv 1–25`) — True Level 1 Spawn & `100 V|` **Tingen Harbor Grapple** vendor.
  - `#2–#20` — Progressive organic islands up to `#20 Sefirah Astral Throne` (`Lv 1,705–1,850`), with selective caves (`#5, #7, #11, #13, #14, #15, #19`), walk-through `FakeWall` chambers (`CanCollide = false`), dockside Persistent Home Point Anchors + 6-Tier Boat Dealers on every island, and `StartingMobAttack(N) == MainBossAttack(N - 5)` scaling.
  - `#21–#26` — Stored in `ServerStorage.VaultedPhenomena` and opened on a deterministic 40-minute Day / 20-Day Phenomenon Clock.
- **Strict Exclusivity & 4-Slot Hotbar (`1–4`):**
  - Max **1 Active Devil Fruit** (no dual-fruit exceptions) and Max **1 Active Pathway** equipped at any time.
  - `[1] Fighting Style` · `[2] Devil Fruit` · `[3] Weapon / Gun / 100 V| Tingen Harbor Grapple` · `[4] Pathway`.
- **112 Playable Devil Fruits + 5 Second-Sea Mythical Previews:** Full named `M1` + `Z, X, C, V, F, G` movesets, `2x` Mythical `Verits` prices (`5M–10M V|`), 21 procedural Roblox-style 3D Zoan overlays, and a 3-per-day Wild Fruit Tree Spawner (max 1 per tree).
- **30 Verbatim Pathways (`Seq 9 → Seq 1`):** Equal `1/30` roll odds, exact hex palettes/PBR/VFX/M1 Modifiers, `+5%` Dual-Tag Fruit-Pathway Resonance, and `+4%` Party Duo Resonance.
- **Currencies, Stats & 105 Titles:**
  - **`Verits` (`V|`)** (Quest-only payouts), **`Tarots`** (`𝕋`, Boss Quests, 20-Day Phenomena & Promo Codes — zero Raids), and **`Aura`** leaderboard.
  - **10 Allocatable Stats** (5 Classic Core + 5 Unique) at **`9 Stat Points / Level`** with a single merged **Blue Energy** pool (`2,500 Tarots` Stat Refund).
  - **105 Blox-Fruits-Style Titles (`#001–#105` + AdminWhitelist `#A01/#A02`)** with unified `TextChatService` tags, animated Mythical/Arch-Sequence `UIGradient` shimmer, and distance-culled (`140 studs`) `OverheadTitleGui`.
  - **Promo Codes:** `FIRSTSEA`, `VERITBOOST`, `TAROTS500`, `STATRESET`, `AURA2X`.

## Controls (Desktop & Blox-Fruits Mobile UX)
| Input | Action |
| :--- | :--- |
| `1` / `2` / `3` / `4` | Equip Hotbar Slot (`Melee` / `Devil Fruit` / `Weapon or Grapple` / `Pathway`) |
| `Left Click` / Tap World | `M1` Combo + Power Bomb (or Grapple Fire when holding Tingen Harbor Grapple) |
| `Z` `X` `C` `V` `F` `G` | Active Tool Skills (right-side contextual skill stack on Mobile) |
| `R` | Parry (`0.28s` window) |
| `Q` | Dash (`i-frames`) |
| `Shift` (Hold) | Sprint (drains merged Blue Energy) |
| `J` / `K` | Toggle Busoshoku (Armament) / Kenbunshoku (Observation) Haki |
| `M` | Toggle **JourneyMap** Nautical Chart |
| `E` | Interact with NPCs (Quests, Home Anchor, Boat Dealer, Title Specialist, Gacha, Shops) |

> On touchscreens (`UserInputService.TouchEnabled`), the **Blox-Fruits Mobile UX** activates automatically with bottom-center 4-slot hotbar, Green Center Crosshair Shift-Lock aim toggle, right-side contextual skills, Haki toggle pills, `Dash/Parry/Flash-Step` thumb cluster, and a `75%–125%` **Mobile UI Scale** slider + **Fast Mode** toggle in Settings.

## Quick Sync in Roblox Studio
```bash
git pull
cd roblox
rojo serve
```
Stop Play mode in Roblox Studio if running, then click **Plugins → Rojo → Connect → Play (F5)**.
