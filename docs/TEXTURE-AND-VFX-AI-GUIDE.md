# Legends of the Taros — Terrain, Texture & Special Effects (VFX) AI Generation Guide

This document catalogs every **terrain biome**, **world prop**, **PBR material profile**, **character/creature surface**, and **special effect (VFX)** in the game so you can generate custom replacement or upscaled seamless PBR textures, sprite sheets, decals, and skyboxes with AI tools.

> **Current Implemented Shader & PBR Architecture (`v1.7.1`):**
> - **12 GL Compatibility-safe `.gdshader` files** under `lotm_vertical_slice/assets/shaders/`: `omni_surface_master.gdshader`, `omni_fluid_energy.gdshader`, `terrain.gdshader`, `ocean_water.gdshader`, `character_skin_sss.gdshader`, `aura_haki_rim.gdshader`, `vfx_slash_arc.gdshader`, `anime_toon.gdshader`, `anime_toon_cutout.gdshader`, `anime_toon_outline.gdshader`, `anime_portal.gdshader`, and `taros_sky_hdri.gdshader`.
> - **`OmniSurfaceLibrary` (`lotm_vertical_slice/scripts/rendering/omni_surface_library.gd`):** **44 calibrated domain presets** across `6` matrices (`characters`, `creatures`, `nature`, `architecture`, `machinery`, `vfx_fluid`) with dynamic wetness/mud/dissolve/vein helpers.
> - **96 / 96 seamless `512×512` RGB PBR+ORM PNGs** across **`32` profiles** (`_albedo`, `_normal` `+Y` green-up, packed `R=AO / G=Roughness / B=Metallic` `_orm`) integrated across world terrain, Dawnlight architecture, smeltery, Create mill/conveyor, aqueduct, landmarks, dynamic weather wetness, enemies, and weapons.

---

## 1. Terrain & Biome Textures (11 Biomes + Ocean)

Defined in [`WorldManager`](file:///home/antigravity/arthuronwubiko-cloud/taro-model/lotm_vertical_slice/scripts/world/world_manager.gd). Terrain chunks use `terrain.gdshader` and `OmniSurfaceLibrary` presets wired to seamless `512×512` PBR+ORM biome profiles (with dynamic weather wetness). The prompt table below serves as a reference for generating custom `2048×2048` AI replacements or high-res overrides (`Albedo`, `Normal`, `Roughness`, `AO`, `Height`).

| Biome | Base Albedo (RGB / Hex) | World Props & Landmarks | AI Seamless Terrain Texture Prompt |
| :--- | :--- | :--- | :--- |
| **Emerald Whisperwoods** | `(0.20, 0.36, 0.20)` · `#335C33` | Pine trees, mossy boulders, misty shrines | *Seamless tileable stylized fantasy forest floor, lush emerald moss, damp dark soil, fallen pine needles, subtle clover patches, soft painterly PBR, top-down orthographic, 2048x2048* |
| **Verdant Heartlands** | `(0.30, 0.50, 0.22)` · `#4D8038` | Pine trees, boulders, rolling plains, far towns | *Seamless tileable vibrant meadow grass terrain, warm sunlit green turf, wildflower flecks, compacted dirt trail hints, stylized semi-realistic PBR, top-down, 2048x2048* |
| **Sunscorch Desert** | `(0.76, 0.56, 0.34)` · `#C28F57` | Sandstone & cactus/oasis pillars | *Seamless tileable wind-rippled golden desert sand, sun-baked ochre dunes, fine grit and small sandstone pebbles, stylized PBR texture, top-down orthographic, 2048x2048* |
| **Frostpeak Tundra** | `(0.84, 0.90, 0.96)` · `#D6E6F5` | Emissive ice-crystal pillars (`#ADDFFF`) | *Seamless tileable arctic snow and glacial ice crust, wind-swept frost ridges, pale ice-blue subsurface tint, crisp crystalline sparkle, PBR top-down texture, 2048x2048* |
| **Obsidian Ashlands** | `(0.16, 0.14, 0.17)` · `#29242B` | Glowing magma pillars (`#F24D1A`), dark basalt pillars | *Seamless tileable volcanic obsidian ash ground, cracked charcoal basalt rock, glowing molten ember veins in deep fissures, dark stylized PBR, top-down, 2048x2048* |
| **Ironspire Metropolis / Tinkertown** | `(0.26, 0.31, 0.24)` · `#424F3D` | Victorian hub, Forge, Cauldron, Grand Gear-Spire | *Seamless tileable Victorian steampunk cobblestone street, damp slate flagstones, brass grate accents, subtle moss in crevices, stylized PBR texture, top-down, 2048x2048* |
| **Azure Coast & Sea** | `(0.68, 0.62, 0.44)` · `#AD9E70` | Wooden pier (`#573B24`), lighthouse (`#D6D1C2`), galleons | *Seamless tileable wet coastal sand and crushed seashells, tidal ripple marks, warm beige-gold beach pebbles, stylized PBR texture, top-down orthographic, 2048x2048* |
| **Mirrorlake Marshes** | `(0.22, 0.38, 0.34)` · `#386157` | Swamp reeds/pillars (`#4D8C61`), mossy boulders | *Seamless tileable misty marshland mud, shallow reflective puddle patches, dark peat soil, wet swamp moss and reed roots, stylized PBR texture, top-down, 2048x2048* |
| **Crimson Canyons** | `(0.62, 0.30, 0.20)` · `#9E4D33` | Tall red-rock mesa pillars (`#B3522E`, `#803D29`) | *Seamless tileable terracotta canyon sandstone, layered red-ochre sediment cracks, arid desert dust, rugged mesa rock PBR texture, top-down orthographic, 2048x2048* |
| **Skyreach Peaks** | `(0.58, 0.60, 0.66)` · `#9499A8` | High-altitude stone spires (`#DBE0F0`), large boulders | *Seamless tileable alpine granite mountain rock, slate-gray scree, light frost dusting in crevices, jagged highland stone PBR texture, top-down, 2048x2048* |
| **Starfall Plateau** | `(0.34, 0.28, 0.50)` · `#574780` | Emissive astral amethyst pillars (`#9E66FA`) | *Seamless tileable cosmic astral plateau stone, deep violet-indigo basalt, shimmering starlight quartz veins, mystical arcane runes etched subtly, PBR top-down, 2048x2048* |

### Ocean, Water & Skybox
* **Seamless Globe Ocean (`SeamlessGlobeOcean`):**
  * Base Color: `(0.05, 0.24, 0.38, 0.88)` (`#0D3D61`), `roughness = 0.16`, `metallic = 0.14`, `alpha = 0.88`.
  * **AI Prompt (Water Normal & Foam):** *"Seamless tileable ocean water surface normal map and wave foam mask, gentle rolling swells, crisp stylized seafoam crests, 2048x2048"*
* **Day/Night Sky (`ProceduralSkyMaterial`):**
  * Top: `#294270` · Horizon: `#AD947A` · Ground: `#1F2429` · Fog: `#949EAD` (`density = 0.0025`).
  * **AI Prompt (Equirectangular Skybox):** *"360 equirectangular stylized Victorian arcane fantasy skybox, twilight indigo zenith, warm amber-gold horizon mist, distant floating astral constellations, clean seamless panorama"*

---

## 2. World Props, Architecture & PBR Material Profiles

### Master 3D PBR Profiles ([`WEAPON_3D_PBR_TEXTURE_PROFILES`](file:///home/antigravity/arthuronwubiko-cloud/taro-model/lotm_vertical_slice/scripts/data/game_catalog.gd#L334-L367))
These 4 procedural PBR profiles drive all **54 Weapons**, **Tinkertown's Grand Gear-Spire**, and **Steam-Cars/Galleons**:

1. **`FORGED_STEEL_BLADE`** (Melee swords, axes, spears, gauntlets, claws)
   * Albedo: `#A8B3BF` · Metallic: `0.92` · Roughness: `0.28` · Normal Scale: `1.2`
   * **AI Prompt:** *"Seamless tileable Damascus forged steel metal texture, brushed blade grain, subtle hammer-forged micro-pitting, cool silver-slate metallic PBR, 1024x1024"*
2. **`GUNMETAL_AND_WALNUT`** (10 Firearms, Clockwork SMG, Gatling, Gear-Spire ring)
   * Albedo: `#474D57` · Metallic: `0.85` · Roughness: `0.36` · Emission: `#1A5973` (subtle cyan spirit-vent)
   * **AI Prompt:** *"Seamless tileable Victorian gunmetal steel and dark oiled walnut wood grain, engraved brass clockwork filigree accents, steampunk PBR texture, 1024x1024"*
3. **`ARCANE_CRYSTAL_AND_GOLD`** (5 Arcane weapons, Grand Gear-Spire, Astral Anchor)
   * Albedo: `#D6AD42` · Metallic: `0.78` · Roughness: `0.22` · Emission: `#47CCF5`
   * **AI Prompt:** *"Seamless tileable gilded imperial gold filigree inlaid with glowing cyan astral crystal veins, ornate arcane runes, stylized PBR texture, 1024x1024"*
4. **`TIMBER_LEATHER_AND_BONE`** (Bows, Crossbows, Quarterstaff, Spears, Pier, Ships)
   * Albedo: `#754F30` · Metallic: `0.04` · Roughness: `0.76` · Normal Scale: `1.25`
   * **AI Prompt:** *"Seamless tileable weathered hardwood timber, stitched dark saddle leather, and aged ivory bone binding, warm earthy PBR texture, 1024x1024"*

### World Prop & Landmark Textures
* **Pine Trees:** Bark (`#47301F`, roughness `0.90`), Foliage (`#1C4226`, roughness `0.85`).
* **Boulders & Grapple Spires:** Granite/Basalt (`#525754` / `#38363D`, roughness `0.78–0.92`).
* **Pathway Shrines:** Dark Amethyst Obsidian (`#47246B`, metallic `0.4`, roughness `0.35`) with glowing Violet Rune Emission (`#A852F5`, energy `1.4`).
* **Hub Stations:**
  * **Realistic Forge:** Molten Iron & Ember glow (`#D9591F`).
  * **Ritual Cauldron:** Arcane Cyan Alchemical glow (`#52C7EB`).
  * **Merchant Stall:** Gilded Brass & Timber (`#BF8F38`).

---

## 3. Armor, Character & Creature Textures

### Character & Armor Surfaces ([`GameCatalog`](file:///home/antigravity/arthuronwubiko-cloud/taro-model/lotm_vertical_slice/scripts/data/game_catalog.gd#L162-L444))
* **Cultural Attire Fabrics:** Woven Agbada & Fila (Indigo/Gold), Isiagu Lion-Head Tunic (Crimson/Gold), Embroidered Babban Riga, Indigo Nomad Tunic, Beaded Nguni Mantle, Coastal Kanzu, Victorian Trenchcoat, Silk Scholar Robes.
* **Armor Material Themes (14 Sets):**
  * *Light/Cloth:* Stitched Leather, Watchman Wool, Ranger Canvas.
  * *Medium/Steampunk:* Riveted Chainmail, Sunscorch Brass Mail, Fur-Trimmed Frost Plate, Tinkertown Brass Exo-Plate.
  * *Heavy/Exotic:* Mermen Iridescent Abyssal Scales, Sanguine Crimson Silk-Plate, Oni Hanpon Red Lacquer, Oni Tennen Spirit-Weave, Dragonsteel Sovereign Scales, Astral Archon Star-Metal.
* **AI Prompt (Armor/Cloth Trim Sheet):** *"Game-ready PBR trim sheet for Victorian-African fantasy armor: stitched leather straps, woven indigo and crimson brocade fabric, hammered brass plates, and glowing arcane rune embroidery, 2048x2048"*

### Creature Archetype & All 30 Species Textures ([`SPECIES_CATALOG`](file:///home/antigravity/arthuronwubiko-cloud/taro-model/lotm_vertical_slice/scripts/entities/enemy_ai.gd#L24-L211))

All 30 creatures use a 3-color material setup (`Primary` body, `Accent` spines/wings/horns/tail, `Eye` emissive glow) across 7 mesh archetypes (`quadruped`, `raptor`, `arachnid`, `wyvern`, `serpent`, `titan`, `oni`, `golem`).

#### By Classification
* **Beast:** Coarse fur, mossy carapace, frostwolf pelt, mammoth hide.
* **Dragon:** Overlapping obsidian/crimson/emerald/rime scales with glowing ember or frost veins.
* **Insect:** Iridescent chitin plates, desert sand-tempered shell, moth wing powder.
* **Aquatic:** Wet bioluminescent sea-serpent scales, coral-encrusted shell, kraken skin.
* **Spirit:** Semi-translucent spectral mist, frozen soul-lantern glass, luminous antlers.
* **Construct:** Tarnished clockwork brass, dark alley-gargoyle stone, cracked molten magma rock.
* **Oni / Yokai:** Crimson & indigo samurai war-lacquer, curved ivory/obsidian horns, cursed paper talismans.
* **Reptile:** Sun-baked desert scales, mirage glass fangs.

#### All 30 Creatures — Exact Color Palettes & AI Texture Prompts

| Creature | Biome | Class / Archetype | Primary · Accent · Eye (Hex) | AI Texture / Skin Prompt |
| :--- | :--- | :--- | :--- | :--- |
| **Mossback Strider** | Whisperwoods | Beast / Quadruped | `#528F57` · `#94B861` · `#F2D959` | *Seamless mossy forest hide and bark-like shell carapace, sage green & olive moss, stylized PBR, 1024x1024* |
| **Glimmer Stag** | Whisperwoods | Spirit / Quadruped | `#9E8A6B` · `#73F2D9` · `#80FFEB` | *Ethereal fawn-brown spirit fur with glowing cyan-teal bioluminescent markings, stylized PBR, 1024x1024* |
| **Thorn Raptor** | Whisperwoods | Beast / Raptor | `#2E6B5C` · `#D65233` · `#FFC726` | *Teal-green feathered raptor scales with crimson-orange thorn crests, stylized PBR creature skin, 1024x1024* |
| **Canopy Stalker** | Whisperwoods | Beast / Raptor | `#1F472E` · `#6BDB4D` · `#D1FF38` | *Dark jungle panther-scale hide with neon-emerald bioluminescent stripes, stylized PBR, 1024x1024* |
| **Emerald Mantis** | Whisperwoods | Insect / Arachnid | `#299E42` · `#C2F552` · `#FFEB2E` | *Glossy emerald-green insect chitin with lime-gold razor edge highlights, stylized PBR, 1024x1024* |
| **Forest Wyrm** | Whisperwoods | Dragon / Wyvern | `#24703D` · `#6BEB73` · `#F2F240` | *Overlapping deep forest-green dragon scales with glowing emerald poison veins, stylized PBR, 1024x1024* |
| **Dune Carapace** | Sunscorch Desert | Insect / Quadruped | `#C28547` · `#734724` · `#FF8C2E` | *Sun-baked sandstone beetle carapace, warm ochre and dark umber plates, stylized PBR, 1024x1024* |
| **Sunscale Scorpion** | Sunscorch Desert | Insect / Arachnid | `#AD4224` · `#F2BD33` · `#FFE033` | *Rust-crimson desert scorpion chitin with gilded amber-gold stinger accents, stylized PBR, 1024x1024* |
| **Sandstorm Scarab** | Sunscorch Desert | Insect / Arachnid | `#D6AD38` · `#523D24` · `#47EBFF` | *Metallic gilded-gold scarab shell with dark bronze trim and cyan rune sheen, stylized PBR, 1024x1024* |
| **Mirage Serpent** | Sunscorch Desert | Reptile / Serpent | `#D6A857` · `#EB6129` · `#FF6B26` | *Iridescent golden-sand serpent scales with shimmering fiery-orange mirage bands, stylized PBR, 1024x1024* |
| **Solar Basilisk** | Sunscorch Desert | Reptile / Serpent | `#BD5724` · `#FFD13D` · `#FFF566` | *Scorched bronze-red basilisk scales with glowing solar-gold crest plates, stylized PBR, 1024x1024* |
| **Frost Direwolf** | Frostpeak Tundra | Beast / Quadruped | `#C7DBF0` · `#528FC7` · `#59EBFF` | *Thick arctic silver-white wolf fur with frost-blue ice-crystal tips, stylized PBR, 1024x1024* |
| **Glacial Mammoth** | Frostpeak Tundra | Beast / Titan | `#756157` · `#E0F0FA` · `#8CE6FF` | *Shaggy dark umber mammoth fur dusted with packed glacial snow and ivory tusk texture, PBR, 1024x1024* |
| **Rime Drake** | Frostpeak Tundra | Dragon / Wyvern | `#8CC2EB` · `#DBF5FF` · `#4DF2FF` | *Translucent ice-blue dragon scales with frosted white crystal ridges, stylized PBR, 1024x1024* |
| **Cryo Wraith** | Frostpeak Tundra | Spirit / Oni | `#61B8F5` · `#D9F5FF` · `#F2FFFF` | *Spectral frozen-blue spirit ectoplasm and frosted spectral cloth, emissive accents, PBR, 1024x1024* |
| **Permafrost Beetle** | Frostpeak Tundra | Insect / Arachnid | `#5C8FBD` · `#C2EBFF` · `#73F5FF` | *Matte glacier-blue insectoid shell rimmed with crystalline frost, stylized PBR, 1024x1024* |
| **Alley Gargoyle** | Ironspire | Construct / Wyvern | `#525761` · `#8C38AD` · `#F247D1` | *Weathered dark Victorian slate stone with glowing violet arcane cracks, stylized PBR, 1024x1024* |
| **Clockwork Stalker** | Tinkertown | Construct / Golem | `#9E7538` · `#47525C` · `#FFA626` | *Tarnished steampunk brass plates, riveted gunmetal joints, and clockwork gears, PBR, 1024x1024* |
| **Steam Sentinel** | Tinkertown | Construct / Titan | `#7A5C33` · `#E0AD3D` · `#61EBFF` | *Heavy forged bronze & gilded brass boiler armor with steam-vent grates, steampunk PBR, 1024x1024* |
| **Oni-Hanpon** | Tinkertown | Oni / Yokai / Oni | `#B8292E` · `#F0C742` · `#FFE033` | *Crimson samurai lacquer war-armor with imperial gold filigree and carved oni mask, PBR, 1024x1024* |
| **Oni-Tennen Suit** | Tinkertown | Oni / Yokai / Oni | `#2E2952` · `#7AD6FF` · `#8CF5FF` | *Deep indigo-violet spirit-weave armor with glowing cyan astral trim, stylized PBR, 1024x1024* |
| **Ash Wyvern** | Obsidian Ashlands | Dragon / Wyvern | `#3D2E38` · `#F25724` · `#FF611F` | *Charred charcoal-plum wyvern scales with glowing ember-orange wing membranes, PBR, 1024x1024* |
| **Magma Golem** | Obsidian Ashlands | Construct / Titan | `#292429` · `#FF5C14` · `#FF731A` | *Cracked black volcanic basalt rock with glowing molten lava fissures, emissive PBR, 1024x1024* |
| **Cinder Moth** | Obsidian Ashlands | Insect / Wyvern | `#7A2924` · `#FF942E` · `#FFD940` | *Velvety ember-crimson moth carapace with glowing golden-orange ash-dust wing patterns, PBR, 1024x1024* |
| **Obsidian Oni** | Obsidian Ashlands | Oni / Yokai / Oni | `#241F2E` · `#F53D33` · `#FF3829` | *Blackened obsidian-iron demon armor with glowing blood-crimson cracks, stylized PBR, 1024x1024* |
| **Alpha Taros Rex** | Obsidian Ashlands | Dragon / Alpha Rex | `#941F24` · `#F5B838` · `#FF2E1F` | *Apex crimson-obsidian tyrannosaur dragon hide with imperial gold crown-plates and glowing embers, PBR, 2048x2048* |
| **Tide Snapper** | Azure Coast & Sea | Aquatic / Quadruped | `#2E7585` · `#C2AD6B` · `#F2D947` | *Wet teal-blue turtle-crab shell with sandy barnacle-gold plating, stylized PBR, 1024x1024* |
| **Sea Serpent** | Azure Coast & Sea | Aquatic / Serpent | `#146B8F` · `#52F0D6` · `#80FFF5` | *Sleek deep-ocean cobalt scales with bioluminescent aqua-mint fins, wet glossy PBR, 1024x1024* |
| **Reef Leviathan** | Azure Coast & Sea | Aquatic / Serpent | `#0F4D75` · `#EB6B94` · `#52FFEB` | *Abyssal navy leviathan hide encrusted with vibrant coral-pink reef armor, wet PBR, 1024x1024* |
| **Abyssal Kraken** | Azure Coast & Sea | Aquatic / Titan | `#241A4D` · `#47D6F5` · `#FA478F` | *Deep abyssal-violet cephalopod skin with glowing cyan bioluminescent suction rings, wet PBR, 2048x2048* |

---

## 4. Special Effects (VFX), Auras & Particle Textures

All burst VFX route through [`LowSpecMemoryAndHDDOptimizer.activate_pooled_vfx`](file:///home/antigravity/arthuronwubiko-cloud/taro-model/lotm_vertical_slice/scripts/core/low_spec_optimizer.gd#L63-L81) and [`WorldManager.spawn_vfx_burst`](file:///home/antigravity/arthuronwubiko-cloud/taro-model/lotm_vertical_slice/scripts/world/world_manager.gd#L247-L256), alongside dedicated mesh/light effects in [`PlayerController`](file:///home/antigravity/arthuronwubiko-cloud/taro-model/lotm_vertical_slice/scripts/entities/player_controller.gd) and [`EnemyEntity`](file:///home/antigravity/arthuronwubiko-cloud/taro-model/lotm_vertical_slice/scripts/entities/enemy_ai.gd).

### Complete VFX Color & Behavior Catalog

| Category | Effect Name | Color (RGB / Hex) | Trigger / Visual Behavior |
| :--- | :--- | :--- | :--- |
| **Loot Rarities** | Common / Rare / Epic / Legendary / Mythic | `#C7CCD6` / `#268CF5` / `#A83DF5` / `#F7B924` / `#F22638` | 60/30/10 PBR albedo, metallic, roughness, trim accent & emission (`energy = 0.0` matte Common up to `2.25` Mythic) |
| **Aura (Haki)** | **Armament Aura [H]** (Stages 0–4) | `#6B24AD` (Deep Obsidian-Violet) | Coats fists/forearms/full body (`energy = 0.6 + stage * 0.22`) |
| | **Armament Aura [H]** (Stage 5 Sovereign) | `#F2B838` (Imperial Gold) | Full-body radiant sovereign coating |
| **Combat & Parry** | Critical Parry Flash | `#FFE04D` (Golden Spark) | 0.16s window counter-stun burst (`radius 1.4`) |
| | Firearm Hit / Muzzle | `#FFD959` (Warm Amber) | Raycast impact spark burst (`radius 0.55`) |
| | Ground Slam / Heavy Combo | `#FF8C26` / `#F26138` | Shockwave burst (`radius 0.95–1.6`) |
| | Grapple Hook Tether | Rarity-tinted trim (`#C7CCD6` to `#F22638`) | Emissive rarity tether beam + Zip-Slam burst (`radius 0.7–1.8`) |
| **Mobility & UI** | Bullet Jump / Wind | `#D1EBFF` (Pale Mist) | Takeoff air-ring burst (`radius 0.55`) |
| | Astral Blink `[G]` & Waygate Warp | `#59EBFF` / `#BF59FF` | Cyan phase flash + violet portal burst (`radius 1.0–1.9`) |
| | Holographic 3D Ping `[P]` | `#33E6FF` (Holo Cyan) | 14m vertical translucent light pillar + billboard label |
| **Mob Mechanics** | `TIDE_PULL` | `#38DBFC` (Aqua) | Water vortex pull burst |
| | `ONI_RAGE` | `#FA2E24` (Crimson) | Berserk rage shockwave (`radius 1.6`) |
| | `SHADOW_BLINK` | `#8C40EB` (Void Violet) | Teleportation smoke/arcane flash |
| | `FIRE_BREATH` / `ALPHA_SLAM` | `#FF611F` / `#FA3D29` | Flame cone + 6.8m red Boss telegraph ring (`energy 2.2`) |
| | `FROST_BREATH` | `#6BEBFF` (Glacial Cyan) | Ice mist & frost crystal burst |
| | `POISON_SPORE` / `VENOM_SPIT` / `STEAM_VENT` | `#73F047` (Toxic/Steam) | Spore cloud / steam vent burst |
| | `SAND_BURST` | `#EBC257` (Golden Sand) | Desert shockwave (`radius 1.6`) |
| | `SONIC_SCREECH` | `#B857F5` (Ultraviolet) | Stamina-draining sonic ring (`radius 1.7`) |
| | `PACK_HOWL` / `SPIRIT_DASH` | `#F2B838` / `#73F5E0` | Rallying gold pulse / teal spirit shimmer |
| **Enemy States** | Hit Flash / Windup / KO / Stun / Shield | Red / Gold / Purple / Cyan / Violet | Dynamic body emission telegraphs on creatures |

### AI Prompts for VFX Textures (Sprite Sheets, Flipbooks & Masks)
Use **black background, additive blending, centered, no text** for all VFX textures:

1. **Shockwave & Parry Ring Decal:**
   *"Radial arcane energy shockwave ring texture, crisp glowing concentric runes and sparks, pure black background, additive VFX sprite, centered, 1024x1024"*
2. **Melee / Claw / Weapon Slash Arc:**
   *"Stylized anime crescent sword slash trail texture, sharp tapering motion blur with glowing edge, pure black background, additive VFX sprite, 1024x1024"*
3. **Elemental Flipbook (Fire / Frost / Poison / Steam — 4x4 Grid):**
   *"4x4 sprite sheet flipbook of stylized billowing arcane fire and smoke puffs, smooth animation sequence from ignition to dissipation, pure black background, additive VFX, 2048x2048"*
4. **Astral Portal / Pathway Shrine Rune Sigil:**
   *"Intricate circular Victorian occult magic circle and astral compass rune sigil, symmetrical glowing line art, pure black background, additive decal texture, 1024x1024"*
5. **Soft Particle Glow & Spark:**
   *"Soft radial bokeh energy orb and 4-point star flare pack on pure black background, clean falloff to zero at edges, additive particle texture, 512x512"*

---

## 5. Apex-Style 5-Tier Color Variations (Mobs, Weapons, Armors, Shields, Hooks & Items)

Every creature, weapon, armor set, shield, grappling hook, and crafting/drop item uses a **60 / 30 / 10 three-channel PBR skin hierarchy** modeled after Apex Legends rarity & recolor tiers (`60%` Primary chassis/coat/pelt + `30%` Secondary frame/under-plate + `10%` Trim/Sight/Emission core) implemented in [`GameCatalog`](file:///home/antigravity/arthuronwubiko-cloud/taro-model/lotm_vertical_slice/scripts/data/game_catalog.gd) and [`EnemyEntity`](file:///home/antigravity/arthuronwubiko-cloud/taro-model/lotm_vertical_slice/scripts/entities/enemy_ai.gd).

### 5.1 Five Apex Rarity Tiers (Weapons, 14 Armors, 23 Shields, 5 Hooks & Items)

| Tier | Enum | Skin Theme | Hex | Primary Blend | Metallic / Roughness Delta | Emission Energy |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **Common** | `LootRarity.COMMON` (`0`) | Factory Matte | `#C7CCD6` | `10%` cool matte grey | `-0.08` metal / `+0.09` rough | `0.0` (Matte; `0.22` faint arcane crystal) |
| **Rare** | `LootRarity.RARE` (`1`) | Cobalt Tactical | `#268CF5` | `34%` tactical cobalt | `+0.04` metal / `-0.05` rough | `0.38` cyan-blue trim |
| **Epic** | `LootRarity.EPIC` (`2`) | Void Plum Anodized | `#A83DF5` | `50%` anodized violet | `+0.09` metal / `-0.11` rough | `0.95` electric magenta-violet |
| **Legendary** | `LootRarity.LEGENDARY` (`3`) | Solar Gold-Leaf | `#F7B924` | `62%` sovereign gold | `+0.14` metal / `-0.17` rough | `1.50` solar amber filigree |
| **Mythic** | `LootRarity.MYTHIC` (`4`) | Crimson Heirloom | `#F22638` | `74%` heirloom ruby | `+0.18` metal / `-0.22` rough | `2.25` ember-crimson core |

### 5.2 Five Creature Color Variations Across All 30 Species (`30 x 5 = 150` Palettes)

Each of the 30 species spawns with one of five color variants reflected across torso/limbs (`body_mat`), armor plates/wings/horns/chest crest (`crest_mesh` & `accent_mat`), glowing eyes (`eye_mat`), Billboard Nameplate (`Label3D.modulate`), and dropped item minimum rarity:

| Variant | Enum | Primary Tint Shift | Accent & Crest Behavior | Eye Override | Spawn Weights (Low / High+Hard / Boss+Alpha) |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Native** | `MobColorVariant.NATIVE` (`0`) | Native biome palette (`0%` blend) | Species native secondary (`metal 0.24`, `rough 0.56`) | Native eye | `52% / 35% / 20%` |
| **Cobalt** | `MobColorVariant.COBALT` (`1`) | `44%` Cobalt `#268CF5` | `65%` Ice-Cyan satin (`metal 0.42`, `rough 0.44`) | `#52F5FF` Cyan | `22% / 25% / 22%` |
| **Void** | `MobColorVariant.VOID` (`2`) | `52%` Void Plum `#6124A8` | `72%` Violet glow (`emission 0.45`, `metal 0.56`) | `#E05CFF` Violet | `15% / 20% / 22%` |
| **Gilded** | `MobColorVariant.GILDED` (`3`) | `58%` Solar Gold `#EBA329` | `78%` Gold filigree (`emission 0.75`, `metal 0.82`) | `#FFF047` Solar | `8% / 14% / 20%` |
| **Heirloom** | `MobColorVariant.HEIRLOOM` (`4`) | `64%` Heirloom Crimson `#C21A2E` | `82%` Crimson core (`emission 1.25`, `metal 0.88`) | `#FF3838` Ruby | `3% / 6% / 16%` |

- Wild respawns (`_die_and_respawn`) automatically roll a fresh color variation and re-skin all meshes/labels in-place.
- Slash commands support variant/rarity overrides: `/summon <Species> <Lvl> <native|cobalt|void|gilded|heirloom>` and `/give <weapon|armor|hook|shield> <idx> <common|rare|epic|legendary|mythic>`.

### 5.3 AI Texture Prompts for Apex-Tier Skins (Drop into Image Generators)

1. **Apex Legendary / Mythic Weapon Albedo + Trim Sheet:**
   *"Seamless PBR weapon skin trim sheet, 60% obsidian forged gunmetal, 30% brushed titanium frame, 10% glowing #F7B924 solar gold filigree OR #F22638 crimson heirloom veins, sharp panel seams, hand-crafted non-generic wear, flat orthographically lit texture atlas, 2048x2048"*
2. **Shield & Armor Anodized Epic / Cobalt Finish:**
   *"Tileable anodized alloy armor plate texture, #268CF5 cobalt blue / #A83DF5 void plum brushed metal finish, subtle micro-scratches along beveled edges, clean roughness contrast, seamless PBR albedo + roughness + metallic map set, 1024x1024"*
3. **Creature Variant Fur / Scale / Chitin Skin:**
   *"Seamless stylized RPG creature hide and scale pattern texture, base natural pigment subtly infused with iridescent cobalt, void violet, or gilded gold dorsal markings, non-repetitive organic micro-detail, PBR albedo and normal map, 1024x1024"*

