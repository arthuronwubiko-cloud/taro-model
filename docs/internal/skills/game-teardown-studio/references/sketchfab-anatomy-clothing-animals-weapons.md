# Sketchfab Reference: Humanoids, Clothing, 143 Creatures, 148 Weapons & Apex Colorways

Quantitative modeling rules distilled from **355 public SFW models** studied on Sketchfab Popular & Staff Picks (`39` human figures + `12` male pectoral/chest studies + `13` character clothing studies + **`143` creatures across 10 families** + **`148` weapons & shields across 12 classes**).

> **Coordinate Convention:**
> - **Humanoids & Melee Weapons:** Standing height `H = 1.0`, `+Z` up (sole = `0.000`, crown = `1.000`), `+X` character's left, `-Y` front-facing.
> - **Quadrupeds / Creatures:** Withers height `Hw = 1.0` (ground = `0.000`) or body length `Lb = 1.0` (bipeds/reptiles/insects).
> - **Rules Extract Form Only:** Never trace or copy copyrighted characters or meshes; use these proportions, construction mechanics, and Apex-style colorway transforms as structural baselines.

---

## 1. Humanoid Proportions (`X, Y, Z`)

| Landmark / Metric | Realistic Female | Stylized Anime / Gacha Female | Realistic Male | Stylized Heroic / Anime Male |
| :--- | :---: | :---: | :---: | :---: |
| **Head-to-Body Ratio** | `7.25–7.60` heads | `7.80–8.20` heads | `7.25–7.60` heads | `7.50–8.20` heads |
| **Clavicle / Suprasternal Notch `Z`** | `0.818–0.828H` | `0.835–0.842H` | `0.815–0.825H` | `0.818–0.840H` |
| **Bust / Pec Center `Z`** | `0.722–0.732H` | `0.732–0.745H` | `0.735–0.748H` | `0.735–0.750H` |
| **Inframammary / Costal Shelf `Z`** | `0.688–0.700H` | `0.688–0.715H` | `0.718–0.730H` | `0.708–0.725H` |
| **Natural Waist `Z`** | `0.608–0.618H` | `0.618–0.630H` | `0.600–0.612H` | `0.605–0.625H` |
| **Hip Flare / Glute Peak `Z`** | `0.492–0.505H` | `0.495–0.520H` | `0.495–0.505H` | `0.498–0.515H` |
| **Pelvic Floor / Crotch `Z`** | `0.465–0.472H` | `0.472–0.485H` | `0.465–0.472H` | `0.472–0.482H` |
| **Knee Joint Center `Z`** | **`0.270–0.278H`** | **`0.270–0.278H`** | **`0.270–0.278H`** | **`0.270–0.278H`** |
| **Ankle Center `Z`** | `0.058–0.068H` | `0.055–0.065H` | `0.058–0.068H` | `0.055–0.065H` |
| **Neck Full Width `X`** | `0.046–0.052H` | `0.042–0.046H` | `0.052–0.064H` | `0.054–0.066H` |
| **Ribcage Full Width `X` (Axilla)** | `0.148–0.158H` | `0.138–0.148H` | `0.165–0.180H` | `0.175–0.215H` |
| **Waist Min Width `X`** | `0.116–0.125H` | `0.100–0.108H` | `0.132–0.155H` | `0.128–0.160H` |
| **Hip Width `X` / WHR** | `0.192–0.215H` (`0.54–0.61`) | `0.185–0.198H` (`0.52–0.57`) | `0.168–0.175H` (`0.79–0.89`) | `0.165–0.185H` (`0.76–0.84`) |
| **Thigh → Knee → Calf → Ankle `X`** | `.102 → .054 → .060 → .032H` | `.095 → .048 → .055 → .027H` | `.090 → .056 → .060 → .034H` | `.088 → .052 → .056 → .032H` |
| **Thoracic Depth `Y` / Spine Curves** | `0.118–0.125H` | `0.108–0.115H`; lumbar `-0.035H`, glute `+0.048H` | `0.130–0.155H` | `0.135–0.170H`; neck `3°–8°` fwd tilt |

---

## 2. Female Bust vs. Male Pectoral Slab (Preventing Rounded-Lump / Breast Artifacts)

Never reuse one radial formula for both female breasts and male pectorals, and never amplify pectoral dome offset inside outer cloth shells:

| Feature | Female Mammary Bust | Male Pectoral Slab |
| :--- | :--- | :--- |
| **Upper Origin (`Z`)** | Drops from under-clavicle onset (`0.794–0.805H`) at `24°–34°` upper-pole slope. | Originates **flush** along medial clavicle (`0.812–0.820H`) with zero drop-in step. |
| **Lower Border (`Z`)** | Rounded U-shaped inframammary crease (`0.688–0.700H`); asymmetric teardrop (`wz_top : wz_bot ≈ 1.65:1`). | **Crisp horizontal inferior costal shelf** at `0.715–0.730H` (`0°` droop, zero overhang). |
| **Lateral / Axillary Margin** | Wraps slightly onto outer ribcage + diagonal axillary tail toward anterior deltoid. | Turns sharply upward/outward at **`38°–47°`** into anterior axillary fold + depressed **deltopectoral triangle**. |
| **Medial Sternum (`X`)** | Concave cleavage channel `0.012–0.022H` wide; apex separation `64–70%` of ribcage (`±0.048–0.052H`). | Narrow linear **sternal furrow** (`0.004–0.008H` wide) framing a flat sternum plane. |
| **Cross-Section / `W:Z`** | Spherical/teardrop cup (`W:Z = 1.03–1.10:1`), outward `XY` splay `14°–20°`, `-Y` projection `+0.048–0.088H`. | **Planar pentagonal superellipse plateau** (`p ≈ 3.4–4.0`, `W:Z = 1.65–1.92:1`), shallow slab relief `+0.008–0.022H` over ribcage barrel (`4°–8°` planar tilt). |
| **Mathematical Form** | Smooth Euclidean teardrop dome + 3D splay `(+sin α, -cos α, -0.10)`. | `r_p = (|sdx/wx|^3.6 + |dz/wz|^3.6)^(1/3.6)`; `slab = min(1.0, 1.45 * smoothstep(1.0, 0.28, r_p))` with `42°` axillary trim and `0°` downward droop. |

> **Anti-Slop Rule for Male Clothed Chests:**
> Outer male shirts, coats, and armor **must tension-bridge** across the sternum trough (`sternum >= 0.85`), dampen localized pec dome relief (`~0.35x` bare), and **never add `extra_offset` into pectoral bulge height (`p_mag`)** — otherwise jackets turn pectorals into twin round breasts. Rigid male armor adds either a central vertical sternal keel or chamfered chest planes.

---

## 3. Character Clothing Construction Rules

1. **Physical Layering Stack & Offsets (at `H ≈ 1.75 m`):**
   - **Layer 0 (Skin / Tights / Bodysuit):** `0–2 mm` (`0.0–0.12%H`).
   - **Layer 1 (Undershirt / Blouse / Tunic):** `3–6 mm` (`0.2–0.4%H`); bridges sternum/spine valleys.
   - **Layer 2 (Outer Jacket / Coat / Pleated Skirt):** `8–18 mm` (`0.5–1.1%H`); hangs by gravity from shoulders or bust apex rather than shrink-wrapping the waist.
   - **Layer 3 (Belts / Corset Sashes / Plate Armor):** `12–28 mm` (`0.7–1.7%H`); belts visibly **cinch/indent** soft cloth beneath them (`3–6 mm` inward step) and add subtle gather folds right above/below.
2. **Modeled Edge Thickness (No Zero-Thickness Paint Tubes):**
   - Cloth collars, cuffs, lapels, pocket flaps, and coat/skirt hems carry **`3–8 mm` modeled return thickness** (or `10–20 mm` rolled fur/padded collars); armor rims carry **`5–12 mm` rolled/beveled edges**.
3. **Articulated Joins & Footwear Stacking:**
   - **Set-in Armscye Seams:** Sleeves terminate at an explicit armscye boundary on the acromion-to-axilla line (often covered by a capelet, lapel, or pauldron), not seamless molten skin.
   - **Trouser Crotch Saddle:** Build pants as one unified Y-forked U-saddle around the pelvis (zero colliding cylinder thigh gap).
   - **Boots & Gloves:** Stack cuff collars **`5–10 mm`** proud over trousers/stockings/sleeves, with separate modeled boot soles (`15–25 mm` heel lift).
4. **Tension Bridging vs. Gravity Drape & Folds:**
   - Male chests and female halter/capelets bridge straight across sternum gaps; loose coats/skirts separate into independent pleated/conical shells clearing hips, glutes, and thighs by `>= 12–18 mm`.
   - Place compression folds strictly at mechanical pivots (inner elbow, back of knee, waist belt cinch, groin) — keep flat spans clean.

---

## 4. Animal & Creature Proportions Across All 10 Families (`143` Studied Models)

Replace straight vertical cylinder limbs and circular tube torsos with true biomechanical silhouettes normalized to withers height `Hw = 1.0` or body length `Lb = 1.0`:

| Family | Dominant Locomotion | Chest `Z:X` (Depth:Width) | Limb / Skull / Wing / Tail Rules |
| :--- | :--- | :---: | :--- |
| **1. Canines & Lupines** | Digitigrade quad | **`1.25–1.55`** | Carpus `0.16–0.20`, Elbow `0.48–0.52`, Hock `0.26–0.32`; elongated wedge skull (`0.28–0.35×` torso) + bushy tail (`0.45–0.75×` body). |
| **2. Felines & Prowlers** | Digitigrade crouch/pounce | **`1.15–1.65`** | Cheetah `~1.65` vs chunky stylized `~0.95`; short broad zygomatic skull; muscular forelimbs; counterbalance tail `0.80–1.10×` body. |
| **3. Ungulates & Heavy Herbivores** | Unguligrade / Columnar | **`0.95–1.55`** | Equines/cervids narrow (`1.45–1.55`, high carpus `0.28–0.32`, high hock `0.34–0.40`, `50°` scapula); mammoths/rhinos broad pillar (`0.95–1.15`); horns/antlers `0.5–1.8×` head width. |
| **4. Ursids & Apes/Beasts** | Plantigrade / Knuckle-walker | **`1.00–1.25`** (bears) / **`0.80–0.85`** (apes) | Bears: low carpus `0.10–0.14`, low hock `0.14–0.18`, flat soles + shoulder hump; Apes: wide pectoral torso (`Z:X < 0.85`), forelimbs `1.1–1.25×` hindlimbs. |
| **5. Theropods & Dinosaurs** | Bipedal digitigrade / Ceratopsian quad | **`1.40–1.70`** (theropod) / **`1.10–1.15`** (trike) | Theropods: hip `~0.50Lb`, ankle `0.24–0.28` hip ht, rigid counterbalance tail (`1.1–1.3×` torso), optional neural sail `1.4×` torso ht; ceratopsians: `0.45×` frill. |
| **6. Dragons, Wyverns & Drakes** | Bipedal-winged / Hexapodal quad+wings | **`1.05–1.35`** | Broad pectoral keel + **3-bone Z-folded wings (`2.1–2.5×` body length wingspan)** + sweeping counterbalance tail `1.0–1.3×` body. |
| **7. Serpents, Reptiles & Chelonia** | Serpentine / Sprawling quad / Flipper | **`0.95–1.05`** (snakes) / **`0.72–0.82`** (crocs) / **`0.38–0.42`** (turtles) | Progressive dorsoventral flattening: tubular `12–15:1` snake coils → wide armored croc osteoderm hull → broad domed shell + `0.85×` paddle flippers. |
| **8. Arachnids, Insects & Crustaceans** | Octo / Hexa / Decapodal radial-lateral | **`0.52–0.85`** | Lateral limb span (`2.6–4.5×` carapace width) dominates silhouette; focal horns (`0.4–0.75×` beetle), pedipalp claws (`crab/scorpion`), or stinger metasoma. |
| **9. Aquatic & Cephalopod Leviathans** | Thunniform swim / Tentacular jet | **`0.90–1.00`** (kraken) / **`1.05–1.20`** (sharks/whales) | Hydrodynamic `4–6:1` fusiform hulls w/ dorsal & caudal keels; cephalopods anchor mass in vertical mantle dome w/ `2.5×` radial tentacles. |
| **10. Avian, Constructs, Golems & Oni** | Winged flight / Bipedal heavy | **`1.20–1.30`** (avians) / **`0.72–0.95`** (golems/oni) | Avians/griffins span `2.2–2.8×` body with primary + covert feather tiers; golems/oni invert proportions to extreme `X`-axis boulder shoulders & gauntlets. |

---

## 5. Weaponry & Shield Construction Across All 12 Classes (`148` Studied Models)

Never leave blades paper-thin, grips as round broomstick cylinders, or weapon heads clipping through bare poles:

| Class | Typical `L:W:D` / Head-to-Haft Ratio | Edge / Spine Bevel Thickness | Cross-Section & Socket Hardware | Grip Oval (`Maj:Min`) |
| :--- | :---: | :---: | :--- | :---: |
| **1. Arming, Longswords, Sabers, Rapiers** | Blade:Hilt `3.4:1–5.2:1` (`1:0.14–0.22:0.03`) | `1.5–3 mm` edge bevel | Flattened diamond (`Oakeshott XVIIIa`) or hollow-ground w/ fuller; swept quillons/cage basket + peened pommel | `1.35:1` wire/cord oval |
| **2. Greatswords, Claymores & Fantasy** | Blade:Hilt `2.6:1–3.5:1` (`1:0.18–0.26:0.04`) | Spine `4–8 mm`, stylized bevel `3–6 mm` | Heavy hexagonal/beveled slab + flamberge wave or parrying lugs; leather ricasso sleeve + counterweight pommel | `1.30:1` two-hand waisted |
| **3. Katanas, Kukris & Scimitars** | Blade:Hilt `2.0:1–4.1:1` (`1:0.09–0.18:0.025`) | Spine `6–7 mm`, bevel `1.5–3 mm` | `Shinogi-zukuri` single-bevel ridge (`katana`), hollow distal belly (`kukri`), crescent ridge (`scimitar`); `tsuba` + `habaki` | `1.45:1` oval `tsuka` |
| **4. Daggers & Combat Knives** | Blade:Hilt `1.15:1–2.2:1` | `1.5–2.5 mm` edge flat (`>3 mm` stylized) | Symmetrical double-fuller diamond (`kama`), clip/tanto (`MTECH`), or triangular pyramid (`kunai`) + finger ring/bolster | `1.25–1.40:1` oval / G10 |
| **5. Battleaxes & Greataxes** | Head:Haft `1:2.5–1:3.8` (`1:0.30–0.45:0.06`) | Edge bevel `3–5 mm`, socket `35–55 mm` | Wedge-tapered bearded/double-bit crescent (`8–15°`); riveted eye-socket + steel langets (`15–25%` haft) or cross-lashings | `1.35:1` teardrop oval |
| **6. Polearms** | Head:Haft `1:3.5–1:7.0` | Edge bevel `3–5 mm` | Diamond leaf (`spear`), curved `guandao/glaive`, spiked axe wing (`halberd`); rolled conical ferrule socket + butt-cap | `1.10:1` subtle oval pole |
| **7. Blunt Weapons** | Head:Haft `1:2.2–1:4.5` | Cheek bevels `4–8 mm` | 6-wing radial flange (`mace`), octagonal spiked cylinder (`kanabo`), chamfered anvil block + diamond fluke; riveted collar | `1.20:1` stout oval |
| **8. Brawler Weapons** | Forearm:Palm `1.6:1–1.8:1` | Laminar rim `3–6 mm` | Overlapping articulated lames, cylindrical pistons, or 4-ring knuckles w/ internal palm grip bar + wrist cuff | `1.50:1` palm bar (`1.7:1` outer) |
| **9. Bows & Crossbows** | Bow: `3.0–3.5:1` / Crossbow: `1.25–1.5:1` | Limb/prod `10–18 mm` at riser | Reflex-deflex rectangular laminate, CNC compound cam riser, or bracketed steel/antler prod w/ stirrup & bolt rail | `1.40:1` riser grip |
| **10. Arcane Focuses** | Head:Shaft `1:4.2–1:7.0` | Cage/prong bars `10–18 mm` | Turned/gnarled shaft w/ winged horn cradle, coiled serpents, or gilded orb-cage (crystal visually seated, never bare-stuck) | `1.05–1.15:1` stepped shaft |
| **11. Shields** | Round/Hoplon `1:1:0.10–0.16` / Tower `1:1.8–2.1` | Rim channel `8–15 mm` | Planar plank disk, deep spherical `hoplon` dish, or cylindrical `scutum` arc; riveted metal rim + central `umbo` boss over grip | `1.25:1` vertical handle |
| **12. Firearms & Sci-Fi/Apex** | Pistol `1:0.60:0.18` / Rifle `1:0.28–0.35:0.10` | `2–4 mm` chamfer on slides/rails | Split upper/lower hard-surface receiver + octagonal/fluted barrel + ventilated underlug + Picatinny rails | `1.45:1` grip @ `104°–115°` rake |

---

## 6. Apex-Style Creature Color Variations & Weapon/Item Rarity Colorway Rules (`60 / 30 / 10`)

Every weapon, shield, armor, grappling hook, item, and creature follows a unified **5-Tier Apex Colorway Architecture** (`60%` Primary Chassis/Hide, `30%` Secondary Trim/Grip/Underbelly, `10%` Tertiary Accent/Emissive Core) implemented in `plan_core.py` (`APEX_RARITY_PALETTES`, `MOB_VARIANT_PALETTES`) and `game_catalog.gd` / `enemy_ai.gd`:

| Tier | Mob Variant Name | Weapon / Item Rarity | 60% Primary Value & Hue Transform | 30% Secondary Trim / Material | 10% Accent / Emissive Signature | Specular / Roughness Shift (`ΔR`) |
| :---: | :--- | :--- | :--- | :--- | :--- | :--- |
| **1** | **Native** | **Common** (Factory Slate) | Species native biome fur/scales; raw iron/ash/walnut (`V 25–45%`, low sat) | Matte leather, buff belly, or unpainted timber | Zero emission (`0.0`); subtle bright honed bevels or natural eye iris | Matte-to-satin baseline (`R +0.08`, `M -0.04`) |
| **2** | **Cobalt** | **Rare** (Tactical Anodized) | Cool arctic-cerulean / tactical slate anodized shift (`#268CF5` mix `0.34`, `V 45–60%`) | Ceramic-ivory or glacier-blue plates / dark navy grip | Crisp sky-cyan micro-LEDs, sight dots & glacier-blue creature eyes (`E 0.32`) | Satin anodized sheen (`R -0.04`, `M +0.05`) |
| **3** | **Void** | **Epic** (Dark Carbon + Violet) | **Inverted dark value** — matte blackened carbon/obsidian (`V 8–20%`, `base × 0.48`) | Brushed titanium-silver collars, rose-gold filigree, or amethyst spines | **High-contrast Void Violet / Magenta glow (`#A83DF5`, `E 1.15–2.0`)** on edges/runes/eyes | High contrast (`R -0.08`, `M +0.08`) |
| **4** | **Gilded** | **Legendary** (Imperial Gold) | **High-value masterwork** — warm ivory-pearl or burnished imperial gold (`#F7B924`, `V 68–88%`) | Rich oxblood leather, dark bronze, or royal cobalt inlays | Engraved scroll filigree & **solar-gold reactive glow (`E 1.55–2.8`)** | Mirror metallic contrast (`R -0.14`, `M +0.16`) |
| **5** | **Heirloom** | **Mythic** (Obsidian + Crimson) | **Deepest void-obsidian chassis (`V 5–14%`, `base × 0.36`)** | Smoked gunmetal/charcoal under-frame & crimson war-lacquer | **Blazing Heirloom Crimson plasma/core (`#F22638`, `E 2.15–4.0+`)** on blade edge/jaw/chest core | Extreme `ΔR >= 0.45` (`R -0.18`, `M +0.18`) |
