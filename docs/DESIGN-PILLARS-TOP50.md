# Legends of the Taros — Top-50 Reference Teardown & Visual/UX Design Pillar Matrix

> **Purpose:** Authoritative visual, silhouette, combat-feel, grappling, storytelling, and UI/UX specification for the *Legends of the Taros* overhaul (Tasks 2–9).
> **Engine Target:** Godot 4.3+ (`GL Compatibility` default, `1280×720` base viewport with `canvas_items` scaling, 8 GB RAM / Intel Iris Plus hardware floor).
> **IP & Originality Rule:** All principles below distill *observed/documented design philosophy, silhouette grammar, lighting ratios, timing windows, and UX patterns* across 50 industry benchmarks. Zero copyrighted names, lore, models, textures, or audio assets are copied into *Legends of the Taros*.

---

## 1. Executive Synthesis: The 5 Design Pillars

| Pillar | Core Taros Mandate | Primary Downstream Consumers |
| :--- | :--- | :--- |
| **1. Action & Melee Weight** | Every swing, parry, and dodge must read clearly in silhouette within 100 ms and pay off with deterministic hitstop, arc trails, and spark/recoil feedback. | Combat VFX, Weapon Silhouettes, Hitstop & Camera Shake (Task 2–3) |
| **2. RPG Progression & Character Identity** | Expressive, melanin-accurate character rendering, unmistakable racial/lineage silhouettes, diegetic gear readability, and uncluttered skill-tree hierarchy. | Character Creator, PBR Skin/Cloth Shaders, Skill Tree UI (Task 4, Task 7) |
| **3. Storytelling & Atmosphere** | Victorian-occult chiaroscuro lighting, volumetric fog/mote depth, crisp parchment-and-brass journal typography, and non-intrusive voiced subtitle framing. | World Lighting, Fog/Particles, Journal & Dialogue HUD (Task 5, Task 7) |
| **4. Grappling & Traversal Flow** | Taut physical tether geometry, readable hook-claw silhouette, latch reticle confirmation, spark impact, and velocity-driven FOV kick. | Grapple Tether, Latch Reticle, Traversal Camera & Physics (Task 6) |
| **5. Stylized Creature & World Readability** | Strict 3-value contrast hierarchy (dark base, mid armor/fur, bright emissive weak-point/eye), telegraphed creature gaits, and unmistakable Phase-II enrage shifts. | Creature Models, Boss Phase Transitions, Biome Readability (Task 3, Task 5) |

---

## 2. Top-50 Reference Teardown Matrix

### Pillar 1: Action & Melee Weight
**10 Reference Benchmarks:** *Sekiro: Shadows Die Twice, Elden Ring, God of War (2018), Devil May Cry 5, Ghost of Tsushima, Monster Hunter: World, Bloodborne, Lies of P, Black Myth: Wukong, Sifu*

| Observed Design Principle | Mechanical / Visual Translation for Taros | Concrete Implementation Rule |
| :--- | :--- | :--- |
| **Hitstop & Impact Freeze** | Brief simulation pause on heavy melee contact sells mass without delaying input buffering. | **Light hit:** `2 frames` (`33 ms`) freeze; **Heavy/Finisher:** `5 frames` (`83 ms`); **Perfect Parry:** `6 frames` (`100 ms`) + `1.5°` micro-FOV punch. |
| **Crisp Telegraph Flashes** | Players must distinguish parryable strikes from unblockable/dodge-only attacks at a glance. | **Parryable Windup:** `#C89B3C` (Victorian Brass) glint at weapon tip `220 ms` before active frames. **Unblockable / AoE:** `#8B2635` (Blood Iron) + `#EAE0CC` core flash + ground decal ring. |
| **Weapon-Class Silhouette & Windup Arcs** | Weapon reach and swing plane must be legible against dark Victorian streets. | Distinct blade/haft aspect ratios per class; tapered ribbon trail (`alpha 0.65 -> 0.0` over `180 ms`) tinted `#EAE0CC` (steel) or `#9E66FA` (arcane-infused). |
| **Parry Spark Bursts & Recoil** | Deflection rewards precision with high-contrast directional sparks and posture feedback. | Radial burst of `14–20` additive sparks (`#C89B3C` -> `#EAE0CC`) oriented along contact normal; defender enters `0.12 s` braced pose, attacker staggers `0.45 s`. |

---

### Pillar 2: RPG Progression & Character Identity
**10 Reference Benchmarks:** *Baldur's Gate 3, The Witcher 3, Cyberpunk 2077, Dragon's Dogma 2, Skyrim, Hogwarts Legacy, Final Fantasy XVI, Persona 5, Divinity: Original Sin 2, Diablo IV*

| Observed Design Principle | Mechanical / Visual Translation for Taros | Concrete Implementation Rule |
| :--- | :--- | :--- |
| **Expressive Skin Melanin & Subsurface Scattering** | Diverse skin tones must hold rich undertones under warm lantern light and cool astral shadow—never chalky or plastic. | Stylized dual-lobe roughness (`0.42–0.58`) + subtle warm subsurface wrap (`#8B2635` scatter tint at `0.18` weight in Tier 1/2 shaders; baked rim-warmth in Tier 3). |
| **Distinct Racial / Lineage Silhouettes** | Character origin must read from 15 meters away before inspecting gear stats. | Enforce unique shoulder-to-hip ratios, posture rigs, and head/horn/crest silhouettes per lineage; keep cape/coat hems clear of weapon scabbards. |
| **Diegetic Equipment Readability** | Equipped upgrades should visibly alter silhouette and material sheen rather than hiding behind stat sheets. | Weapon and pauldrons swap modular mesh attachments; tier upgrades shift trim from dull iron (`#3A3E4A`) to Victorian Brass (`#C89B3C`) and Occult Violet (`#9E66FA`) runes. |
| **Clean Stat & Skill-Tree Hierarchy** | Progression screens must communicate unlocked, available, and locked nodes without visual noise. | **Unlocked:** Solid `#C89B3C` border + `#EAE0CC` icon. **Available:** Pulsing-free static `#9E66FA` halo + `2px` brass ring. **Locked:** `#12141A` recessed fill at `55%` opacity. |

---

### Pillar 3: Storytelling & Atmosphere
**10 Reference Benchmarks:** *Red Dead Redemption 2, Disco Elysium, Hades, NieR:Automata, The Last of Us, Mass Effect, Clair Obscur: Expedition 33 / Metaphor: ReFantazio, Hollow Knight, Alan Wake 2, Outer Wilds*

| Observed Design Principle | Mechanical / Visual Translation for Taros | Concrete Implementation Rule |
| :--- | :--- | :--- |
| **Victorian-Occult Chiaroscuro Lighting** | Deep obsidian shadows frame warm gaslight pockets and cold astral anomalies, guiding navigation naturally. | Key-to-fill contrast ratio of `4:1` to `6:1`. Warm street/torch key (`2700K–3200K` amber-brass) vs. cool ambient shadow (`#12141A` / `#1D2233` slate-indigo). |
| **Readable Quest & Journal Typography** | Lore-heavy RPGs fail when small serif text strains the eye on `1280×720` displays. | Strict serif display headers + clean sans/high-x-height body copy; minimum `15px` body size, `1.45` line-height, `>= 7:1` contrast (`#EAE0CC` on `#12141A`). |
| **Atmospheric Fog & Ember / Astral Motes** | Layered depth cues separate playable foreground from gothic skyline silhouettes. | Exponential height fog (`density 0.015–0.035`) + low-count GPU-friendly billboard motes (`<= 60` active particles per zone: warm `#C89B3C` embers or `#9E66FA` astral dust). |
| **Voiced Subtitle Framing** | Dialogue must remain legible over bright combat VFX or dark alleys without blocking the character's face. | Bottom-center anchor (`12%` safe margin), `#12141A` backdrop at `82%` opacity with `1px` `#C89B3C` hairline rule, speaker tag in `#C89B3C` uppercase, line in `#EAE0CC`. |

---

### Pillar 4: Grappling & Traversal Flow
**10 Reference Benchmarks:** *Titanfall 2, Marvel's Spider-Man, Just Cause 3/4, Batman: Arkham City, Dying Light, Attack on Titan 2, Bionic Commando, Halo Infinite, Apex Legends, The Legend of Zelda: The Wind Waker*

| Observed Design Principle | Mechanical / Visual Translation for Taros | Concrete Implementation Rule |
| :--- | :--- | :--- |
| **Visible Taut Tether Physics** | A grapple feels weightless if the line snaps straight instantly or clips through geometry. | 3-stage tether visual: `40 ms` launch whip (slight sine wave) -> taut straight tension beam (`#C89B3C` braided core + `#9E66FA` occult sheen) -> `80 ms` release recoil. |
| **Hook-Claw Silhouette** | The grapple anchor device must read clearly on the character's gauntlet and at the latch point. | Three-pronged Victorian brass claw (`#C89B3C`) with emissive `#9E66FA` core; scales `1.25×` during flight for mid-air readability. |
| **Momentum FOV Kick & Speed Lines** | High-velocity swings and zip-pulls need visceral acceleration cues without motion sickness. | Smooth camera FOV ramp `+6°` to `+10°` proportional to grapple velocity (`clamp(vel / max_vel, 0, 1)`), returning over `250 ms` on release. Optional edge vignette under `prefers-reduced-motion`. |
| **Grapple-Latch Reticle & Spark Impact** | Players must know *before* pressing the button which gargoyle, beam, or colossus weak-point is in range. | **In-Range:** Diamond brass reticle (`#C89B3C`) snaps to anchor. **Locked/Active:** Inner `#9E66FA` diamond fills + `8`-spark brass burst on claw impact. |

---

### Pillar 5: Stylized Creature & World Readability
**10 Reference Benchmarks:** *Shadow of the Colossus, Zelda: BotW / TotK, Monster Hunter, Horizon Zero Dawn, Kena: Bridge of Spirits, Ori and the Blind Forest, Okami, Genshin Impact / Wuthering Waves, Returnal, Control*

| Observed Design Principle | Mechanical / Visual Translation for Taros | Concrete Implementation Rule |
| :--- | :--- | :--- |
| **3-Value Contrast Hierarchy** | Creatures must never blend into dark cobblestone or fog during fast combat. | Every creature palette enforces 3 distinct value bands: **(1) Dark Base** (`L 8–18%`, hide/chitin), **(2) Mid Armor/Fur** (`L 30–48%`, weathered bone/iron/brass), **(3) Bright Emissive Weak-Point/Eye** (`L 80–95%`, `#9E66FA` or `#C89B3C`). |
| **Clear Creature Gait & Telegraphing** | Limb placement and weight transfer should telegraph leaps, sweeps, and stomps before hitbox activation. | Exaggerated anticipation pose (`250–400 ms` hold with raised limb/head) + rim-light flare on attacking limb. |
| **Phase-II Enrage Visual Shift** | Mid-fight boss escalation must transform silhouette, lighting, and threat color unmistakably. | At `<= 50% HP`: emissive veins/eyes shift from `#9E66FA` (Occult Violet) to `#8B2635` (Blood Iron) + `#C89B3C` molten core, accompanied by shoulder/spine silhouette expansion and ambient fog tint shift. |

---

## 3. Taros Visual & UI Token Spec

### 3.1 Core Color Palette & Contrast Rules

| Token Name | CSS / Godot Var | Hex Value | RGB | Primary Role | Verified Contrast Rule |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Victorian Brass** | `--taros-brass` | `#C89B3C` | `200, 155, 60` | Primary accents, active borders, parry glints, grapple reticles, primary CTAs | `7.07:1` vs `#12141A` (WCAG AAA) |
| **Occult Violet** | `--taros-violet` | `#9E66FA` | `158, 102, 250` | Arcane paths, mana/astral motes, creature weak-points, grapple energy | `5.02:1` vs `#12141A` (WCAG AA) |
| **Blood Iron** | `--taros-blood` | `#8B2635` | `139, 38, 53` | Health bars, unblockable telegraphs, Phase-II enrage, danger badges | `6.57:1` vs `#EAE0CC` (use `#EAE0CC` text on `#8B2635` fill; never use `#8B2635` for small text on `#12141A`) |
| **Parchment** | `--taros-parchment` | `#EAE0CC` | `234, 224, 204` | Primary UI text, dialogue copy, journal pages, light-mode paper base | `13.8:1` vs `#12141A` (WCAG AAA) |
| **Obsidian Slate** | `--taros-obsidian` | `#12141A` | `18, 20, 26` | Primary HUD/panel background, deep shadow floor, modal backdrop | Base dark surface (`L = 4.6%`) |

**Semantic Derivative Rules:**
- **Elevated Panel Surface:** `#1A1D26` (`Obsidian Slate + 4% L`) with `1px solid rgba(200, 155, 60, 0.35)` brass hairline.
- **Disabled / Locked State:** `#12141A` at `60%` opacity with `#EAE0CC` at `45%` opacity (`>= 4.5:1` for legible labels, clearly receded vs active `#C89B3C`).
- **Focus Ring (Keyboard/Gamepad):** `3px solid #C89B3C` with `2px` `#12141A` inner offset.

---

### 3.2 Typography Hierarchy

Designed for crisp legibility at `1280×720` (and scaled `1920×1080` / `2560×1440`) using system-safe / bundled font stacks with zero external network dependencies:

| Role | Font Stack | Size (`720p` Base) | Weight / Tracking | Color Token | Usage |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Display / Title** | `"Cinzel", "Palatino Linotype", "Book Antiqua", Georgia, serif` | `28px–36px` | `700`, `+0.06em` | `#EAE0CC` or `#C89B3C` | Zone banners, Boss names, Main Menu title |
| **Section / Panel Header** | `"Cinzel", "Palatino Linotype", Georgia, serif` | `18px–22px` | `600`, `+0.04em` | `#C89B3C` | Skill Tree branches, Bestiary headings, Quest titles |
| **Body / Journal / Dialogue** | `"Inter", "Segoe UI", system-ui, sans-serif` | `15px–16px` | `400`, `1.45` line-height | `#EAE0CC` | Subtitles, lore entries, item descriptions, tooltips |
| **HUD Telemetry / Mono** | `"JetBrains Mono", ui-monospace, Menlo, Consolas, monospace` | `13px–14px` | `500`, `tabular-nums` | `#EAE0CC` / `#9E66FA` | HP/Stamina/Astral counters, cooldowns, FPS/input prompts |
| **Micro-Label / Keycap** | `"Inter", "Segoe UI", sans-serif` | `12px` (floor) | `700`, `+0.08em` uppercase | `#12141A` on `#EAE0CC` or `#C89B3C` | Controller glyphs, `[E] Grapple`, `[RMB] Parry` |

---

### 3.3 3-Tier LOD & Material Rules (Godot 4.3+ `GL Compatibility` Budget)

To guarantee smooth `60 FPS` on 8 GB RAM / Intel Iris Plus systems while preserving rich Victorian-occult material separation:

| Tier | Target Distance / Context | Geometry & LOD Budget | Material & Shader Rules |
| :--- | :--- | :--- | :--- |
| **Tier 1: Hero & Focal Props** | `0–12 m` (Player, Bosses, Grapple Claws, Active Weapons, Dialogue NPCs) | Full silhouette mesh (`4k–12k` tris for characters; `800–2.5k` tris for weapons). Clean silhouette bevels on brass trim. | Full PBR (`Albedo + Roughness + Metallic + Normal + Emission`). Skin uses warm scatter tint (`#8B2635` @ `0.18`); brass uses `metallic 0.85, roughness 0.28`; occult runes use `#9E66FA` emission (`1.4–2.2` energy). |
| **Tier 2: Mid-Ground Architecture & Minions** | `12–35 m` (Street facades, arches, lamps, standard enemies) | `40–55%` triangle reduction (`LOD1`). Preserve roofline, archways, and enemy weapon silhouettes. | Packed ORM (`Occlusion/Roughness/Metallic`) texture + Albedo. Normal maps disabled beyond `22 m`; vertex/rim color approximates specular edge highlights. |
| **Tier 3: Far Skyline & Atmospheric Silhouettes** | `> 35 m` (Cathedral spires, distant bridges, cliff silhouettes) | `15–25%` triangle proxy (`LOD2` / merged static batch). | Unlit or single-pass diffuse-only material blended into exponential fog (`#12141A`). Only key landmark beacons (`#C89B3C` / `#9E66FA` emissive windows) remain active. |

**Global Material Discipline:**
- **No Pure `#000000` Albedo:** Floor all dark stone/cloth albedos at `#12141A` (`L >= 4%`) so chiaroscuro shadows retain form rather than crushing to flat black.
- **No Uncapped Bloom:** Restrict glow/bloom threshold to `>= 1.15` HDR luminance so `#EAE0CC` UI/parchment surfaces never bleed, while `#C89B3C` parry sparks and `#9E66FA` weak-points pop cleanly.
- **VRAM Ceiling:** Keep active scene texture pool `<= 512 MB` (`1024×1024` max for Tier 1 hero atlases, `512×512` for Tier 2 props, `256×256` for Tier 3/VFX).
