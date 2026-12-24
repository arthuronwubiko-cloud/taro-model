#!/usr/bin/env python3
"""Expand lotm_vertical_slice/data/fruits_catalog.json with all 111 MinePiece Devil Fruits
(74 canon Zoan/Paramecia/Logia + Resurrection #64B + 36 rarity-tiered & awakened exclusives)
while preserving the 9 original Taros fruits verbatim for backward compatibility."""

from __future__ import annotations

import json
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CATALOG_PATH = os.path.join(ROOT, "data", "fruits_catalog.json")

# (num, id, name, category, minepiece_class, rarity, shape, accent_hex, secondary_hex, module, desc, s0, s1, s2, s3, passive, awakening)
ROSTER: list[tuple] = [
    # --- ZOAN (17) ---
    (1, "ryu_ryu_allosaurus", "Ryu Ryu no Mi, Model: Allosaurus", "beast_form", "zoan_ancient", "epic", "melon", "#5E7A3A", "#C4A35A", "morph_scale", "Ancient theropod morph with crushing jaws, tail sweeps, and apex predator roar.", "Theropod Bite", "Tail Whip Sweep", "Predator Roar", "Apex Dino Rush", "Ancient Hide (+18% DR)", "Tyrant Frenzy"),
    (2, "ryu_ryu_brachiosaurus", "Ryu Ryu no Mi, Model: Brachiosaurus", "beast_form", "zoan_ancient", "epic", "gourd", "#6B8E4E", "#D9C382", "morph_scale", "Colossal sauropod morph with neck slams and seismic stomps.", "Neck Meteor Slam", "Seismic Stomp", "Brachio Bomber", "Colossus Quake", "Heavy Hide (+25% Poise)", "Sauropod Cataclysm"),
    (3, "ryu_ryu_pteranodon", "Ryu Ryu no Mi, Model: Pteranodon", "beast_form", "zoan_ancient", "legendary", "banana", "#3D354B", "#E05A47", "morph_scale", "Supersonic ancient flyer with beak dives and wing tempests.", "Tempest Wing Slash", "Beak Lance Dive", "Supersonic Glide", "Imperial Flame Beak", "Aerial Mastery", "Sky Tyrant Storm"),
    (4, "zou_zou_mammoth", "Zou Zou no Mi, Model: Mammoth", "beast_form", "zoan_ancient", "legendary", "melon", "#7A5B47", "#E6D9C5", "morph_scale", "Prehistoric mammoth morph with boulder hurls and ivory tusk charges.", "Ivory Tusk Charge", "Boulder Hurl", "Trunk Quake Slam", "Terrain Stampede", "Frost-Wool Armor", "Glacial Stampede"),
    (5, "zou_zou_elephant", "Zou Zou no Mi", "beast_form", "zoan", "rare", "gourd", "#7D8590", "#C8CED6", "morph_scale", "Heavy elephant morph granting trunk smashes and steadfast poise.", "Trunk Smash", "Tusk Toss", "Iron Stomp", "Pachyderm Charge", "Steadfast Poise", "Colossus Bull"),
    (6, "sai_sai_rhino", "Sai Sai no Mi", "beast_form", "zoan", "rare", "pineapple", "#6A6F77", "#B8A99A", "morph_scale", "Armored rhino morph with horn drill gores and stone-shattering charges.", "Horn Drill Gore", "Stone-Breaker Charge", "Thick-Hide Parry", "Earthshaker Ram", "Plated Hide", "Siege Juggernaut"),
    (7, "sara_sara_axolotl", "Sara Sara no Mi, Model: Axolotl", "beast_form", "zoan", "rare", "berry", "#F28BB2", "#9BF6FF", "morph_scale", "Amphibious axolotl morph with rapid regen and toxic slime clearcoat.", "Slime Lash", "Regen Shed", "Venom Mucus Burst", "Amphibian Surge", "Rapid Cell Regen", "Abyssal Salamander"),
    (8, "kame_kame_turtle", "Kame Kame no Mi", "beast_form", "zoan", "common", "melon", "#3E7B52", "#C9B06B", "morph_scale", "Diamond-hard shell retraction guard and spinning shell bash.", "Shell Retract Guard", "Spinning Shell Bash", "Snap Jaw", "Fortress Roll", "Diamond Carapace", "Bastion Shell"),
    (9, "neko_neko_leopard", "Neko Neko no Mi, Model: Leopard", "beast_form", "zoan", "epic", "pear", "#D49B38", "#3B2818", "morph_scale", "Savage carnivorous leopard morph with claw combos and finger-pistol lunges.", "Savage Claw Combo", "Finger-Pistol Lunge", "Predator Pounce", "Rokuogan Impact", "Apex Agility (+22% Spd)", "Awakened Black-Cloud Leopard"),
    (10, "hito_hito_human", "Hito Hito no Mi", "beast_form", "zoan", "legendary", "pineapple", "#E88D67", "#FFE5B4", "morph_scale", "Multi-point morph mastery: Brain, Heavy, Guard, and Monster points.", "Heavy Point Smash", "Guard Point Sphere", "Brain Point Scan", "Monster Point Rampage", "Tactical Adaptation", "Sovereign Point"),
    (11, "ushi_ushi_giraffe", "Ushi Ushi no Mi, Model: Giraffe", "beast_form", "zoan", "rare", "banana", "#D9A441", "#704214", "morph_scale", "Long-reach neck whip-slashes and block-slicing tempest kicks.", "Neck Whip Slash", "Tempest Kick Ring", "Pasta Machine Cannon", "Sky-Slicer Barrage", "Extended Melee Reach", "Awakened Giraffe"),
    (12, "ushi_ushi_bison", "Ushi Ushi no Mi, Model: Bison", "beast_form", "zoan", "epic", "melon", "#5A3825", "#C49A6C", "morph_scale", "Blazing sprint charge and double-horn sky launch.", "Double-Horn Launch", "Blazing Bison Charge", "Hoof Tremor", "Fiddle Banff Tackle", "Unstoppable Momentum", "Thunderhead Bull"),
    (13, "mogu_mogu_mole", "Mogu Mogu no Mi", "beast_form", "zoan", "common", "gourd", "#6E5849", "#C9A286", "morph_scale", "High-speed underground voxel-tunnel burrowing and ambush uppercuts.", "Tunnel Burrow", "Ambush Uppercut", "Mole-Claw Flurry", "Cavern Collapse", "Subterranean Sense", "Deep-Earth Excavator"),
    (14, "tori_tori_falcon", "Tori Tori no Mi, Model: Falcon", "beast_form", "zoan", "rare", "banana", "#8B6F4E", "#F5E6CA", "morph_scale", "High-altitude falcon flight and dive-bomb talon strikes.", "Falcon Wing Gust", "High-Altitude Flight", "Dive-Bomb Talon", "Skyline Cross-Slash", "Keen Hawk-Eye", "Gale Sovereign"),
    (15, "hito_hito_daibutsu", "Hito Hito no Mi, Model: Daibutsu", "beast_form", "zoan_mythical", "mythical", "melon", "#F5C542", "#FFF3B0", "morph_scale", "Giant metallic golden Buddha morph emitting golden palm shockwaves.", "Golden Palm Shockwave", "Radiant Colossus Guard", "Enlightened Stomp", "Buddha Concussion Nova", "Metallic Gold Body", "Nirvana Shockwave"),
    (16, "tori_tori_phoenix", "Tori Tori no Mi, Model: Phoenix", "beast_form", "zoan_mythical", "mythical", "pineapple", "#2EC4B6", "#64DFDF", "morph_scale", "Blue regeneration flames, full phoenix flight, and talon flame dives.", "Blue Flame Heal", "Phoenix Wing Flight", "Talon Flame Dive", "Immortal Rebirth Nova", "Blue Flame Auto-Regen", "Eternal Azure Phoenix"),
    (17, "uo_uo_seiryu", "Uo Uo no Mi, Model: Seiryu", "beast_form", "zoan_mythical", "mythical", "melon", "#1B6CA8", "#48CAE4", "morph_scale", "Azure Dragon flame-cloud flight, Blast Breath beam, and wind blades.", "Dragon Wind Blades", "Flame-Cloud Flight", "Blast Breath Beam", "Blazing Bagua Spiral", "Dragonscale Armor", "Flaming Drum Dragon"),

    # --- PARAMECIA (47 + #64B Resurrection = 48) ---
    (18, "gomu_gomu_rubber", "Gomu Gomu no Mi", "arcane", "paramecia", "legendary", "melon", "#7B2CBF", "#C77DFF", "morph_scale", "Elastic Pistol/Gatling/Bazooka strikes, blunt & lightning immunity, Gears 2-4.", "Elastic Pistol", "Gatling Barrage", "Gear Second Jet Bazooka", "Gear Fourth King Kong", "Blunt & Lightning Immunity", "Gear Fifth Drums of Freedom"),
    (19, "bara_bara_chop", "Bara Bara no Mi", "arcane", "paramecia", "epic", "berry", "#9D4EDD", "#FF9F1C", "spatial_control", "Slash immunity and detachable flying limb barrages.", "Detachable Fist Rocket", "Bara Bara Festival", "Spinning Limb Cyclone", "Aerial Escape Split", "Slash Immunity", "Micro-Fragment Storm"),
    (20, "sube_sube_slip", "Sube Sube no Mi", "arcane", "paramecia", "common", "heart", "#FF70A6", "#FFD6E0", "morph_scale", "Zero-friction skate dash and glancing-blow deflection.", "Zero-Friction Skate", "Glancing Deflect", "Slip-Slide Tackle", "Frictionless Spin", "Glancing Evasion (+20%)", "Mirror-Slick Aura"),
    (21, "bomu_bomu_bomb", "Bomu Bomu no Mi", "arcane", "paramecia", "common", "pineapple", "#E63946", "#FFB703", "elemental_logia", "Explosive strikes, Nose Fancy Cannon, and self-detonation immunity.", "Nose Fancy Cannon", "Kick-Bomb Burst", "Breeze Breath Bomb", "Full-Body Detonation", "Explosion Immunity", "Chain-Mine Field"),
    (22, "kilo_kilo_weight", "Kilo Kilo no Mi", "arcane", "paramecia", "common", "pear", "#8ECAE6", "#219EBC", "morph_scale", "1 kg umbrella float into 10,000 kg crushing sky-drop slams.", "1kg Feather Float", "10,000kg Guillotine", "Crescent Sky-Drop", "Gravity Crush Press", "Zero Fall Damage", "100-Ton Singularity"),
    (23, "hana_hana_flower", "Hana Hana no Mi", "arcane", "paramecia", "rare", "berry", "#F72585", "#FFCCD5", "summon_construct", "Sprout distant limbs for clutches, giant hand slaps, and wing glides.", "Clutch Snare", "Winged Bloom Glide", "Gigantesco Mano Slap", "Mil Fleur Stomp", "Remote Limb Sprout", "Demonio Fleur"),
    (24, "doru_doru_wax", "Doru Doru no Mi", "arcane", "paramecia", "common", "gourd", "#F8F9FA", "#E9D8A6", "summon_construct", "Hardened candle shields, snares, Candle Champion mech, and wax blocks.", "Candle Lock Snare", "Wax Fortress Wall", "Candle Champion Armor", "Wax Spear Volley", "Hardened Wax Shield", "Grand Wax Foundry"),
    (25, "baku_baku_munch", "Baku Baku no Mi", "arcane", "paramecia", "epic", "melon", "#6D597A", "#E56B6F", "morph_scale", "Devour blocks/ores to fuse limb cannons and synthesize alloys.", "Block Devour", "Baku-Baku Cannon", "Alloy Limb Fusion", "Iron Maw Chomp", "Ore-to-Alloy Synth", "Factory Devourer"),
    (26, "mane_mane_clone", "Mane Mane no Mi", "arcane", "paramecia", "common", "pear", "#F4A261", "#E9C46A", "morph_scale", "Scan and morph into NPC/player disguises for stealth ambushes.", "Face Scan Morph", "Decoy Mirage", "Mimic Strike", "Identity Swap", "Stealth Disguise", "Perfect Doppelganger"),
    (27, "supa_supa_dice", "Supa Supa no Mi", "arcane", "paramecia", "rare", "pineapple", "#ADB5BD", "#495057", "morph_scale", "Steel-blade skin, rotary buzzsaw dashes, and Spiral Hollow.", "Spar Claw Slash", "Spiral Hollow Drill", "Atomic Spurt Dash", "Sparkling Daisy Cleave", "Steel-Skin (+20% Def)", "Blade-Storm Avatar"),
    (28, "ori_ori_bind", "Ori Ori no Mi", "arcane", "paramecia", "common", "gourd", "#6C757D", "#CED4DA", "summon_construct", "Iron shackle shots and instant metal-bar cage traps.", "Iron Shackle Shot", "Awase Baori Cage", "Bar-Sweep Strike", "Prison Lockdown", "Reinforced Iron", "Fortress Shackles"),
    (29, "bane_bane_spring", "Bane Bane no Mi", "arcane", "paramecia", "epic", "banana", "#4EA8DE", "#BDE0FE", "morph_scale", "High-velocity ricochet coil bounces off walls and cliffs.", "Spring Hopper", "Spring Snipe", "Ricochet Cliff-Pinball", "Spring Death Knock", "Kinetic Bounce Stack", "Hyper-Coil Overdrive"),
    (30, "ito_ito_string", "Ito Ito no Mi", "arcane", "paramecia", "legendary", "melon", "#F8F9FA", "#FF5D8F", "spatial_control", "Sky-cloud string swinging, razor threads, Parasite control, and Birdcage.", "Five-Color Strings", "Sky-Path Cloud Swing", "Parasite Thread", "Overheat Whip", "Thread Stitching Heal", "Birdcage Awakening"),
    (31, "noro_noro_slow", "Noro Noro no Mi", "arcane", "paramecia", "rare", "berry", "#FF66C4", "#FFDE59", "spatial_control", "Noroma photon beam freezing enemy speed with stacked knockback.", "Noroma Photon Beam", "Slow-Time Stacked Jab", "Photon Sword", "Kyubi Rush Detonate", "Photon Afterimage", "Chrono-Stasis Dome"),
    (32, "doa_doa_door", "Doa Doa no Mi", "arcane", "paramecia", "rare", "pear", "#3A86FF", "#A2D2FF", "spatial_control", "Solid-wall doors, revolving face stun, and Air Door stealth pocket.", "Wall-Breach Door", "Revolving Door Stun", "Air Door Pocket", "Ambush Exit Strike", "Pocket Dimension Hide", "Labyrinth Gateway"),
    (33, "awa_awa_bubble", "Awa Awa no Mi", "arcane", "paramecia", "common", "berry", "#90E0EF", "#CAF0F8", "spatial_control", "Soap foam wave and power-wash strength drain & slip debuff.", "Golden Hour Wash", "Soap Foam Wave", "Bubble Guard Dome", "Sheep Cloud Deluge", "Friction-Drain Aura", "Tidal Suds"),
    (34, "sabi_sabi_rust", "Sabi Sabi no Mi", "arcane", "paramecia", "common", "gourd", "#9C4221", "#D97706", "spatial_control", "Corrodes enemy metal gear and stacks rust DoT.", "Rust Touch", "Corrosive Cloud", "Armor Disintegrate", "Oxide Wave", "Anti-Metal Parry", "Iron-Blight Field"),
    (35, "kage_kage_shadow", "Kage Kage no Mi", "arcane", "paramecia", "legendary", "melon", "#3C096C", "#7B2CBF", "summon_construct", "Doppelman clone swap, Brick Bats, and Shadow Asgard giant buff.", "Brick Bats Swarm", "Doppelman Swap", "Black Box Prison", "Shadows Asgard", "Shadow Clone Partner", "Abyssal Shadow Army"),
    (36, "horo_horo_hollow", "Horo Horo no Mi", "arcane", "paramecia", "epic", "pear", "#EAEAEA", "#FF6B9D", "summon_construct", "Morale-draining Negative Hollows, explosive ghosts, and astral scout.", "Negative Hollow", "Mini-Hollow Detonate", "Astral Scout Projection", "Toku Hollow Blast", "Astral Intangibility", "Phantom Haunting"),
    (37, "suke_suke_clear", "Suke Suke no Mi", "arcane", "paramecia", "rare", "berry", "#E0FBFC", "#98C1D9", "spatial_control", "Optical shader invisibility for self, weapons, and nearby allies.", "Optical Cloak", "Silent Backstab", "Phantom Volley", "Allied Shroud", "Zero-Aggro Stealth", "Absolute Refraction"),
    (38, "nikyu_nikyu_paw", "Nikyu Nikyu no Mi", "arcane", "paramecia", "legendary", "heart", "#FF99C8", "#FCF6BD", "spatial_control", "Projectile deflection pads, Pad Ho air cannons, and Ursus Shock.", "Pad Cannon (Pad Ho)", "Paw Deflect Guard", "Instant Repel Blink", "Ursus Shock Air-Bomb", "Projectile Reflection", "Cataclysm Repulsion"),
    (39, "jiki_jiki_magnet", "Jiki Jiki no Mi", "arcane", "paramecia", "legendary", "pineapple", "#C1121F", "#669BBC", "summon_construct", "Scrap-metal Punk Gibson giant arm, Punk Rotten mech, and railgun.", "Punk Gibson Smash", "Repel Scrap Storm", "Punk Rotten Mech", "Damned Punk Railgun", "Magnetic Scrap Pull", "Assign Polarity"),
    (40, "ope_ope_room", "Ope Ope no Mi", "arcane", "paramecia", "mythical", "heart", "#E63946", "#4CC9F0", "spatial_control", "Surgical ROOM sphere: Shambles swap, Takt debris lift, Gamma Knife.", "ROOM Sphere Deploy", "Shambles Teleport Swap", "Takt Debris Crush", "Gamma Knife Surge", "Surgical Precision", "K-ROOM Puncture Wille"),
    (41, "mero_mero_love", "Mero Mero no Mi", "arcane", "paramecia", "rare", "heart", "#FF4D6D", "#FFB3C1", "spatial_control", "Petrification beam, Slave Arrow stone volley, and stone-shattering kicks.", "Mero Mero Mellow", "Pistol Kiss", "Slave Arrow Volley", "Perfume Femur Shatter", "Stone-Break Crit", "Medusa Gaze"),
    (42, "doku_doku_venom", "Doku Doku no Mi", "arcane", "paramecia", "mythical", "gourd", "#7209B7", "#B5179E", "elemental_logia", "Tracking Hydra poison dragons, toxic gas fog, and Venom Demon form.", "Hydra Poison Dragons", "Chloro Ball Gas", "Venom Road Slide", "Venom Demon Hell", "Poison Immunity", "Corrosive Judgment"),
    (43, "horu_horu_hormone", "Horu Horu no Mi", "arcane", "paramecia", "rare", "berry", "#F72585", "#7209B7", "morph_scale", "Adrenaline healing/stamina-overdrive syringes and Death Wink blasts.", "Tension Hormone Heal", "Death Wink Blast", "Hell Wink Shockwave", "Adrenaline Overdrive", "Status Cleanse", "Galaxy Wink"),
    (44, "kira_kira_diamond", "Kira Kira no Mi", "arcane", "paramecia", "epic", "melon", "#90E0EF", "#FFFFFF", "morph_scale", "Prismatic diamond-body armor tackle with extreme slash defense.", "Brilliant Punk Tackle", "Diamond Aegis", "Prism Shatter Guard", "Glacier Jewel Slam", "Extreme Slash Defense", "Unbreakable Facet"),
    (45, "gura_gura_tremor", "Gura Gura no Mi", "arcane", "paramecia", "mythical", "melon", "#A8DADC", "#457B9D", "spatial_control", "Air-cracking spatial quakes, ground-splitting fissures, and sea tilt.", "Quake Bubble Punch", "Air-Crack Shockwave", "Fissure Split", "Sea & Sky Tilt", "Seismic Poise", "World-Shatter Quake"),
    (46, "wara_wara_straw", "Wara Wara no Mi", "arcane", "paramecia", "rare", "banana", "#DDA15E", "#BC6C25", "summon_construct", "Damage-redirecting voodoo dolls and giant Straw Man nail-scythe avatar.", "Straw Nail Volley", "Voodoo Doll Redirect", "Tarot Fate Draw", "Straw Man's Card", "Fatal Hit Redirect", "Reaper Harvest"),
    (47, "oto_oto_tone", "Oto Oto no Mi", "arcane", "paramecia", "rare", "pear", "#FFD166", "#EF476F", "elemental_logia", "Rhythm-locked sonic slash and internal explosion beats.", "Sonic Slash Note", "Scratch Boom Beat", "Cymbal Shockwave", "Symphony Detonation", "Rhythm Combo Boost", "Crescendo Finale"),
    (48, "chiyu_chiyu_heal", "Chiyu Chiyu no Mi", "arcane", "paramecia", "epic", "heart", "#80ED99", "#C7F9CC", "spatial_control", "Dandelion healing bursts and ally/companion restoration.", "Healing Tears", "Dandelion Restore", "Vitality Pulse", "Miracle Bloom", "Passive Ally Regen", "Fountain of Renewal"),
    (49, "bari_bari_barrier", "Bari Bari no Mi", "arcane", "paramecia", "epic", "melon", "#06D6A0", "#B7E4C7", "summon_construct", "Indestructible green translucent panes, spheres, stairs, and Barrier Crash.", "Barrier Pane Wall", "Barrier Crash Ram", "Barrier Stairs", "Barrier Ball Prison", "Unbreakable Block", "Absolute Bastion"),
    (50, "beta_beta_stick", "Beta Beta no Mi", "arcane", "paramecia", "common", "gourd", "#A3B18A", "#588157", "elemental_logia", "Flammable adhesive mucus snares and ignited mucus explosions.", "Sticky Snare Shot", "Beta Meteor Chain", "Flammable Ignition", "Adhesive Deluge", "Slow-Lock Aura", "Inferno Resin"),
    (51, "nagi_nagi_calm", "Nagi Nagi no Mi", "arcane", "paramecia", "common", "heart", "#6C757D", "#DEE2E6", "spatial_control", "Soundproof Silent stealth dome muting combat and footstep aggro.", "Silent Field Dome", "Hush Ambush", "Sound-Cancel Parry", "Absolute Silence", "Zero Footstep Aggro", "Void of Sound"),
    (52, "zushi_zushi_gravity", "Zushi Zushi no Mi", "arcane", "paramecia", "legendary", "melon", "#5A189A", "#9D4EDD", "spatial_control", "Crushing gravity fields, rubble flight, and orbital Meteorite summon.", "Gravity Blade Ferocious", "Rubble Disk Flight", "Crushing Gravity Well", "Orbital Meteorite", "Gravity Deflect", "Raging Tiger Abyss"),
    (53, "sui_sui_swim", "Sui Sui no Mi", "arcane", "paramecia", "rare", "pear", "#48CAE4", "#0096C7", "morph_scale", "Free-swimming and diving smoothly through solid stone floors and walls.", "Stone-Dive Submerge", "Breaststroke Rush", "Wall-Phase Ambush", "Nyan-Nyan Suplex", "Solid-Terrain Swim", "Liquefy Ground"),
    (54, "kuku_kuku_cook", "Kuku Kuku no Mi", "arcane", "paramecia", "common", "pear", "#F4A261", "#FFF3B0", "summon_construct", "Transmute raw wood/stone blocks into emergency gourmet HarvestCraft food.", "Block-to-Feast", "Baguette Cleaver", "Cream Cushion", "Banquet Aura", "Emergency Gourmet", "Grand Patissier"),
    (55, "pero_pero_lick", "Pero Pero no Mi", "arcane", "paramecia", "epic", "banana", "#FF5D8F", "#FFACC5", "summon_construct", "Hardened candy walls, Candy Escalator bridges, and Candy Maiden traps.", "Candy Wave", "Candy Wall & Bridge", "Candy Arrow Volley", "Candy Maiden Trap", "Hardened Sugar Shell", "Caramel Fortress"),
    (56, "mochi_mochi_mochi", "Mochi Mochi no Mi", "arcane", "paramecia", "mythical", "melon", "#F8EDEB", "#CDB4DB", "morph_scale", "Logia-like morph evasion, sticky snares, donut portals, and spiked wheel.", "Power Mochi", "Buzz Cut Mochi Wheel", "Peerless Donuts", "Sticky Mochi Snare", "Future-Sight Morph Evade", "Awakened Mochi World"),
    (57, "netsu_netsu_heat", "Netsu Netsu no Mi", "arcane", "paramecia", "rare", "pineapple", "#FB5607", "#FFBE0B", "elemental_logia", "Water-boiling thermal aura, scorching melee counter, and heat orbs.", "Heat Fist Counter", "Boiling Sea Palm", "Thermal Scythe", "Solar Furnace Nova", "Burn-on-Contact", "Meltdown Core"),
    (58, "kobu_kobu_pump", "Kobu Kobu no Mi", "arcane", "paramecia", "rare", "berry", "#E63946", "#F4A261", "spatial_control", "Rallying flag aura buffing ally/companion attack, speed, and defense.", "Rally Flag Aura", "Morale Surge", "Vanguard Charge Cry", "Revolutionary Anthem", "Squad Stat Boost", "Unbreakable Banner"),
    (59, "karu_karu_karma", "Karu Karu no Mi", "arcane", "paramecia", "epic", "melon", "#9B2226", "#CA6702", "morph_scale", "Converts absorbed damage into muscular growth and attack multipliers.", "Karma Retribution", "Pain-to-Might Growth", "Colossus Uppercut", "Vengeance Quake", "Damage-to-ATK Scale", "Titan Retribution"),
    (60, "deka_deka_gigant", "Deka Deka no Mi", "arcane", "paramecia", "epic", "melon", "#7F5539", "#DDB892", "morph_scale", "Full colossus giant growth with massive cleave and stomp AoE.", "Giant Growth", "Colossus Cleave", "Earthquake Stomp", "Titan Throw", "Massive Reach & HP", "Mountain Colossus"),
    (61, "mini_mini_shrink", "Mini Mini no Mi", "arcane", "paramecia", "common", "berry", "#90BE6D", "#F9C74F", "morph_scale", "Shrink to insect scale to slip through tiny gaps and evade sight.", "Insect Shrink", "Micro-Dash", "Surprise Re-Grow", "Needle Strike", "Tiny Hitbox Evade", "Quantum Scale"),
    (62, "hiso_hiso_whisper", "Hiso Hiso no Mi", "arcane", "paramecia", "common", "pear", "#52B788", "#D8F3DC", "summon_construct", "Wildlife pacification, animal scouting, and pack-rally commands.", "Beast Pacify", "Wild Scout Call", "Pack Rally Strike", "Alpha Stampede", "Wildlife Friendship", "Voice of the Wilds"),
    (63, "kachi_kachi_hard", "Kachi Kachi no Mi", "arcane", "paramecia", "common", "gourd", "#6C757D", "#FF7B00", "morph_scale", "Stone-hardened skin durability paired with scorching Flame Fist strikes.", "Stone-Hard Guard", "Hot-Knuckle Punch", "Friction Ignition", "Magma-Stone Slam", "Stone Skin (+15% Def)", "Molten Basalt Form"),
    (64, "goe_goe_shout", "Goe Goe no Mi", "arcane", "paramecia", "rare", "pineapple", "#4361EE", "#4CC9F0", "elemental_logia", "Vocal sonic laser beams carving trenches through terrain.", "Sonic Shout Beam", "Concussive Roar", "Trench-Carver Laser", "Mega-Decibel Nova", "Knockback Resonance", "World-Echo Beam"),
    (640, "yomi_yomi_resurrection", "Yomi Yomi no Mi", "arcane", "paramecia", "legendary", "berry", "#48BFE3", "#E0FBFC", "spatial_control", "Second-life soul revival upon death, astral scouting, and underworld soul-ice slashes.", "Soul Solid Ice Slash", "Astral Spirit Scout", "Lullaby Parry", "Underworld Blizzard", "Second-Life Revival", "Soul King Cold Aura"),

    # --- LOGIA (10) ---
    (65, "moku_moku_smoke", "Moku Moku no Mi", "elemental", "logia", "epic", "gourd", "#CED4DA", "#6C757D", "elemental_logia", "White Blow smoke snares, smoke-jet flight, and misty intangibility.", "White Blow", "White Out Snare", "White Launcher Jet", "White Vine Bind", "Smoke Phase Evade", "Misty Horizon"),
    (66, "mera_mera_fire", "Mera Mera no Mi", "elemental", "logia", "legendary", "pineapple", "#FF5400", "#FFBD00", "elemental_logia", "Hiken Fire Fist, Fire Pillar, Dai Enkai Entei sun sphere, and flame dash.", "Fire Fist (Hiken)", "Firefly Light Dots", "Flame Pillar", "Dai Enkai: Entei", "Flame Phase Evade", "Solar Inferno"),
    (67, "suna_suna_sand", "Suna Suna no Mi", "elemental", "logia", "legendary", "gourd", "#E9C46A", "#C9A227", "elemental_logia", "Desert Spada blades, Sables sandstorm, and moisture-draining grab.", "Desert Spada", "Sables Sandstorm", "Ground Death Drain", "Desert Girasole", "Sand Phase Evade", "Desert Wasteland"),
    (68, "goro_goro_lightning", "Goro Goro no Mi", "elemental", "logia", "legendary", "melon", "#00B4D8", "#CAF0F8", "elemental_logia", "El Thor sky pillar, 200M Volt Amaru form, thunder blink, and self-revive.", "El Thor Sky Pillar", "Thunder Blink", "Sango Lightning Beam", "200M Volt Amaru", "Heart-Restart Revive", "Raigo Storm Cloud"),
    (69, "hie_hie_frost", "Hie Hie no Mi", "elemental", "logia", "legendary", "pineapple", "#48CAE4", "#FFFFFF", "elemental_logia", "Ice Age instant walkable water-freezing, Ice Saber, and Pheasant Beak.", "Ice Saber", "Ice Time Capsule", "Pheasant Beak", "Ice Age Sea-Freeze", "Walkable Frozen Water", "Absolute Zero"),
    (70, "yami_yami_dark", "Yami Yami no Mi", "elemental", "logia", "mythical", "pineapple", "#240046", "#5A189A", "spatial_control", "Black Hole terrain swallow + Liberation, Kurouzu fruit-nullifying pull, unlocks 2nd Fruit slot.", "Black Hole Swallow", "Liberation Eject", "Kurouzu Null-Pull", "Dark Matter Collapse", "Dual-Fruit Vessel (2nd Slot)", "Eclipse Singularity"),
    (71, "pika_pika_flash", "Pika Pika no Mi", "elemental", "logia", "legendary", "pear", "#FFE066", "#FFFFFF", "elemental_logia", "Yata no Kagami light-speed mirror travel, jewel laser rain, and light sword.", "Ama no Murakumo Sword", "Yata no Kagami Blink", "Lightspeed Kick", "Yasakani Jewel Rain", "Light Phase Evade", "Solar Prism Barrage"),
    (72, "magu_magu_magma", "Magu Magu no Mi", "elemental", "logia", "mythical", "melon", "#D00000", "#FF6D00", "elemental_logia", "Dai Funka molten fist, meteor volcano shower, and lingering lava pools.", "Dai Funka Fist", "Meigo Magma Hound", "Ryusei Kazan Meteors", "Volcanic Caldera", "Lava Walk & Immunity", "Core Meltdown"),
    (73, "yuki_yuki_snow", "Yuki Yuki no Mi", "elemental", "logia", "rare", "berry", "#EDF6F9", "#ADE8F4", "elemental_logia", "Multi-layer snow domes, hypothermia blizzard field, and Snow Rabbits.", "Snow Rabbits Volley", "Kamakura Igloo Dome", "Mannen Yuki Snare", "Blizzard Whiteout", "Snow Phase Evade", "Permafrost Tempest"),
    (74, "gasu_gasu_gas", "Gasu Gasu no Mi", "elemental", "logia", "epic", "gourd", "#9B5DE5", "#00F5D4", "elemental_logia", "Gastanet blasts, Karakuni oxygen-drain dome, Blue Sword plasma, and flight.", "Gastanet Blast", "Blue Sword Plasma", "Gas-Jet Flight", "Karakuni Oxygen Drain", "Gas Phase Evade", "Shinokuni Cloud"),

    # --- PART 2: 36 RARITY-TIERED & AWAKENED EXCLUSIVE FRUITS ---
    # Common (8)
    (75, "carnivorous_plant_fruit", "Carnivorous Plant Fruit", "arcane", "paramecia", "common", "pineapple", "#2D6A4F", "#D90429", "summon_construct", "Snapping flytrap vine jaws, thorn whips, and root snares.", "Thorn Whip", "Root Snare", "Flytrap Snap Jaw", "Briar Jungle Surge", "Photosynthesis Regen", "Maneater Canopy"),
    (76, "bandit_fruit", "Bandit Fruit", "arcane", "paramecia", "common", "pear", "#5C4033", "#C89B3C", "spatial_control", "Dagger flurry, smoke-bomb backstep, and bonus Berry/loot pilfer on crits.", "Dagger Flurry", "Smoke-Bomb Backstep", "Pilfer Strike", "Ambush Snare", "+25% Berry & Loot Pilfer", "King of Thieves"),
    (77, "shipwright_fruit", "Shipwright Fruit", "arcane", "paramecia", "common", "gourd", "#8D5524", "#E0AC69", "summon_construct", "Rapid barricade/cannon turret building, heavy mallet smash, and hull repair.", "Heavy Mallet Smash", "Instant Barricade", "Deploy Cannon Turret", "Master Hull Repair", "2x Repair Efficiency", "Armada Forge"),
    (78, "coral_fruit", "Coral Fruit", "arcane", "paramecia", "common", "berry", "#FF6B6B", "#4ECDC4", "summon_construct", "Sharp reef-coral ground spikes, coral carapace armor, and calcified harpoon.", "Coral Ground Spikes", "Reef Carapace", "Calcified Harpoon", "Barrier Reef Surge", "Thorns Reflect", "Abyssal Atoll"),
    (79, "gladiator_fruit", "Gladiator Fruit", "arcane", "paramecia", "common", "melon", "#B5651D", "#E6BE8A", "morph_scale", "Arena chain-net throw, shield-breaker cleave, and last-stand poise buff.", "Chain-Net Throw", "Shield-Breaker Cleave", "Arena Roar Poise", "Champion's Execution", "Last-Stand Resilience", "Colosseum Legend"),
    (80, "rabbit_fruit", "Rabbit Fruit", "beast_form", "zoan", "common", "pear", "#F1FAEE", "#FFB4A2", "morph_scale", "High vertical leap arcs, rapid kick flurries, and sprint dodge.", "Sky-Vault Leap", "Rapid Kick Flurry", "Burrow-Step Dodge", "Moon-Hop Crescent", "High Jump & Speed", "Sulong Dash"),
    (81, "lion_fruit", "Lion Fruit", "beast_form", "zoan", "common", "melon", "#D97706", "#FDE68A", "morph_scale", "Concussive Lion's Roar cone blast, pouncing maul, and bleed claws.", "Bleed Claw Swipe", "Pouncing Maul", "Concussive Lion's Roar", "Savanna King Rampage", "Apex Bleed Crit", "Golden Mane Sovereign"),
    (82, "puppeteer_fruit", "Puppeteer's Fruit", "arcane", "paramecia", "common", "gourd", "#6D597A", "#B56576", "summon_construct", "Control threads commanding clockwork dolls or staggered mobs.", "Clockwork Doll Summon", "Control Thread Bind", "Marionette Flurry", "Grand Theater Finale", "Minion Damage Boost", "Master Puppeteer"),
    # Rare (9)
    (83, "chemical_fruit", "Chemical Fruit", "arcane", "paramecia", "rare", "gourd", "#38B000", "#9EF01A", "elemental_logia", "Volatile reagent flasks: acid armor-melt, frost-catalyst, and napalm combos.", "Acid Armor-Melt", "Frost-Catalyst Vial", "Napalm Combo Flask", "Volatile Chain Reaction", "Debuff Synergy +20%", "Alchemical Cataclysm"),
    (84, "justice_fruit", "Fruit of Justice", "arcane", "paramecia", "rare", "heart", "#FFD166", "#FFFFFF", "spatial_control", "Radiant judgment beams, golden binding chains, and righteous aegis counter.", "Golden Binding Chains", "Righteous Aegis Counter", "Judgment Beam", "Verdict of Light", "Counter-Attack Boost", "Absolute Tribunal"),
    (85, "star_fruit", "Star Fruit", "arcane", "paramecia", "rare", "pineapple", "#4361EE", "#FFD166", "elemental_logia", "Homing astral star shards, supernova flashbang, and gravity-skip dash.", "Astral Star Shards", "Gravity-Skip Dash", "Supernova Flashbang", "Constellation Fall", "Nighttime Power Boost", "Galactic Nova"),
    (86, "fishman_fruit", "Fish-Man Fruit", "beast_form", "zoan", "rare", "melon", "#0077B6", "#90E0EF", "morph_scale", "Fish-Man Karate water shockwaves, pressurized water spears, and underwater breathing.", "Water Shot Spear", "Five-Thousand Brick Fist", "Ocean Current Throw", "Shark-Brick Shockwave", "Swim & Breathe Underwater", "Abyssal Tide Master"),
    (87, "cloud_fruit", "Cloud Fruit", "arcane", "paramecia", "rare", "berry", "#F8F9FA", "#A8DADC", "summon_construct", "Walkable Milky/Iron Cloud platforms, thundercloud traps, and fall cushions.", "Milky Cloud Platform", "Iron Cloud Whip", "Thundercloud Trap", "Cumulonimbus Cushion", "Zero Fall Damage", "Sky-Island Citadel"),
    (88, "bone_fruit", "Bone Fruit", "arcane", "paramecia", "rare", "banana", "#EDE0D4", "#B08968", "morph_scale", "Extruded bone-spur spears, spiked ribcage parry armor, and bone-shard volley.", "Bone-Spur Spear", "Ribcage Parry Armor", "Bone-Shard Volley", "Ossuary Impale", "Bleed & Armor Pierce", "Skeletal Sovereign"),
    (89, "cake_fruit", "Cake Fruit", "arcane", "paramecia", "rare", "melon", "#FFCCD5", "#FFF0F3", "summon_construct", "Sticky frosting slow-waves, sponge-bombs, and restorative sugar-rush slices.", "Frosting Slow-Wave", "Sponge-Bomb Toss", "Sugar-Rush Slice Heal", "Wedding-Tier Smash", "Food Buff Duration +35%", "Grand Confectionery"),
    (90, "serpent_fruit", "Serpent Fruit", "beast_form", "zoan", "rare", "banana", "#2A9D8F", "#E9C46A", "morph_scale", "Constrictor coil crush, venomous fang lunge, and thermal infrared tracking.", "Venom Fang Lunge", "Constrictor Coil Crush", "Thermal Tracking Gaze", "Basilisk Spiral", "Infrared Target Lock", "World-Serpent Aspect"),
    (91, "soldier_fruit", "Soldier Fruit", "arcane", "paramecia", "rare", "gourd", "#457B9D", "#F1FAEE", "summon_construct", "Disciplined phalanx spear/musket squad constructs firing synchronized volleys.", "Phalanx Spear Wall", "Musket Line Volley", "Formation Advance", "Artillery Barrage", "Squad Morale Shield", "Imperial Legion"),
    # Epic & Awakenings (6)
    (92, "age_fruit", "Age Fruit", "arcane", "paramecia", "epic", "heart", "#FF70A6", "#B5179E", "spatial_control", "Weaken/age enemy armor & speed, or boost self into peak-prime burst.", "Age-Weaken Touch", "Peak-Prime Self-Boost", "Distorted Future Smash", "Temporal Wave", "Debuff Armor Shred", "Timeless Sovereign"),
    (93, "hatching_fruit", "Hatching Fruit", "beast_form", "zoan", "epic", "pear", "#FFF3B0", "#F4A261", "morph_scale", "Combat evolution upon defeat: Baron -> Viscount Chick -> Count Rooster.", "Baron Cane Thrust", "Viscount Chick Flurry", "Count Rooster Slash", "Molten Yolk Rebirth", "3-Stage Combat Evolution", "Golden Rooster Dawn"),
    (94, "castle_fruit", "Castle Fruit", "arcane", "paramecia", "epic", "melon", "#6C757D", "#ADB5BD", "summon_construct", "Tank-tread sprint, automated fortress cannons, and Big Father castle morph.", "Tank-Tread Sprint", "Fortress Cannon Volley", "Interior Sanctuary", "Big Father Castle Morph", "Siege Damage Reduction", "Citadel Titan"),
    (95, "bullseye_fruit", "Bull's-Eye Fruit", "arcane", "paramecia", "epic", "berry", "#E63946", "#FFFFFF", "spatial_control", "Mark targets so thrown weapons and boulders curve mid-air to hit unerringly.", "Target Lock Mark", "Homing Blade Toss", "Curving Boulder Barrage", "Relentless Meteor Lock", "100% Homing Projectiles", "Inescapable Orbit"),
    (96, "mirror_fruit", "Mirror Fruit", "arcane", "paramecia", "epic", "pear", "#CAF0F8", "#90E0EF", "spatial_control", "Beam-reflecting glass shields and two-way Mirror-World portal panes.", "Reflective Glass Shield", "Mirror-World Portal", "Prism Beam Bounce", "Shattered Reflection", "100% Beam Reflection", "Infinite Hall of Mirrors"),
    (97, "awakened_ectoplasm_fruit", "Awakened Ectoplasm Fruit", "arcane", "paramecia", "epic", "pear", "#F8F9FA", "#C77DFF", "summon_construct", "Ascended Ectoplasm: giant lingering wraith storms and chain-detonating phantoms.", "Wraith Storm", "Chain-Detonating Ghosts", "Soul-Drain Vortex", "Spectral Cataclysm", "Lingering Phantom Field", "Sovereign of Wraiths"),
    # Legendary & Awakenings (12)
    (98, "passion_fruit", "Passion Fruit", "arcane", "paramecia", "legendary", "heart", "#D90429", "#FF758F", "spatial_control", "Crimson fervor shockwaves, charm-taunt crowd control, and combo speed stacks.", "Crimson Fervor Wave", "Charm-Taunt Pulse", "Fervor Combo Rush", "Heartbreak Shatter", "Stacking Combo Haste", "Blazing Heart Domain"),
    (99, "awakened_passion_fruit", "Awakened Passion Fruit", "arcane", "paramecia", "legendary", "heart", "#EF233C", "#FFB3C1", "spatial_control", "Ascended Passion: blazing heart-domain aura, dual crimson whips, team lifesteal.", "Dual Crimson Whips", "Heart-Domain Aura", "Team Lifesteal Surge", "Sovereign Heartbeat", "Party Lifesteal Aura", "Eternal Fervor"),
    (100, "ocean_fruit", "Ocean Fruit", "elemental", "paramecia", "legendary", "melon", "#023E8A", "#00B4D8", "elemental_logia", "Tidal whirlpools, abyssal geysers, and sea-serpent crashes applying Soaked debuff.", "Abyssal Geyser", "Tidal Whirlpool", "Sea-Serpent Crash", "Tsunami Surge", "Applies Soaked Weakness", "Sovereign of the Seas"),
    (101, "egg_fruit", "Egg Fruit", "arcane", "paramecia", "legendary", "pear", "#FFD166", "#FFF8DC", "summon_construct", "Regenerative golden phoenix-egg barriers detonating outward upon hatching.", "Golden Egg Barrier", "Shell-Crack Detonation", "Hatchling Burst Heal", "Sun-Egg Nova", "Shield-Break Explosion", "Solar Genesis"),
    (102, "biscuit_fruit", "Biscuit Fruit", "arcane", "paramecia", "legendary", "melon", "#D4A373", "#FAEDCD", "summon_construct", "Endless multi-armed shield-bearing Biscuit Soldier knights (softened by rain/water).", "Clap: Biscuit Soldier", "Pretzel Roll Thrust", "Cracker Shield Wall", "Infinite Biscuit Legion", "Auto-Repair Soldiers", "Grand Bakery Citadel"),
    (103, "mushroom_fruit", "Mushroom Fruit", "arcane", "paramecia", "legendary", "berry", "#9B5DE5", "#F15BB5", "summon_construct", "Sleep/poison/hallucinogenic spore clouds, bouncy giant caps, and fungal pods.", "Tri-Spore Cloud", "Bouncy Giant Cap", "Fungal Pod Barrage", "Mycelium Domain", "Spore Status Immunity", "Colossal Bloom"),
    (104, "chocolate_fruit", "Chocolate Fruit", "arcane", "paramecia", "legendary", "gourd", "#4A2511", "#8B4513", "summon_construct", "Molten cocoa waves solidifying into rock-hard dark-chocolate prisons and hammers.", "Molten Cocoa Wave", "Dark-Chocolate Prison", "Truffle War-Hammer", "Ganache Avalanche", "Hardened Cocoa Armor", "Obsidian Cacao"),
    (105, "shell_fruit", "Shell Fruit", "arcane", "paramecia", "legendary", "pineapple", "#E0FBFC", "#3D5A80", "spatial_control", "Spiked sea-conch & Impact/Reject Dial limb shells releasing 2x-5x shockwaves.", "Impact Dial Absorb", "2x Counter Shockwave", "Spiked Conch Lance", "5x Reject Dial Blast", "Kinetic Damage Storage", "Abyssal Resonance"),
    (106, "nightmare_fruit", "Nightmare Fruit", "arcane", "paramecia", "legendary", "melon", "#10002B", "#7B2CBF", "spatial_control", "Pitch-black illusion fog, shadow-tendril slams, fear debuffs, and stealth crits.", "Illusion Fog Shroud", "Shadow-Tendril Slam", "Terror Gaze", "Endless Nightmare", "Stealth Crit +50%", "Lord of Terrors"),
    (107, "awakened_lightning_fruit", "Awakened Lightning Fruit", "elemental", "logia", "legendary", "melon", "#00F5D4", "#FFFFFF", "elemental_logia", "Ascended Lightning: continuous storm halo, chain railgun arcs, zero-CD blink.", "Zero-CD Thunder Blink", "Chain Railgun Arcs", "Continuous Storm Halo", "Heaven's Judgment", "Permanent Storm Halo", "Sky-God Dominion"),
    (108, "awakened_shadow_fruit", "Awakened Shadow Fruit", "arcane", "paramecia", "legendary", "melon", "#240046", "#9D4EDD", "summon_construct", "Ascended Shadow: floor-blanketing shadow pool + autonomous Doppelman knight squad.", "Shadow Pool Floor", "Doppelman Knight Squad", "Eclipse Bind", "Nightmare Sovereign", "Autonomous Shadow Squad", "Abyssal Dominion"),
    (109, "awakened_sand_fruit", "Awakened Sand Fruit", "elemental", "logia", "legendary", "gourd", "#DDB892", "#B08968", "elemental_logia", "Ascended Sand: decays surrounding voxel terrain into swirling quicksand sinkholes.", "Quicksand Sinkhole", "Dune Blade Storm", "Dessication Vortex", "Sahara Cataclysm", "Terrain-to-Sand Decay", "Endless Desert"),
    # Mythical Addition (1)
    (110, "soru_soru_soul", "Soul Fruit", "arcane", "paramecia", "mythical", "heart", "#FF4D8D", "#FFD166", "summon_construct", "Extracts fearful soul-wisps and animates Homies: Prometheus, Zeus/Hera, Napoleon.", "Prometheus Sun Blazer", "Zeus & Hera Thundercloud", "Napoleon Giant Cleave", "Maser Cannon Combined", "Soul-Wisp Drain", "Sovereign Homie Legion"),
]


def _make_fruit_entry(row: tuple) -> dict:
    num, fid, name, cat, mp_cls, rarity, shape, acc, sec, mod, desc, s0, s1, s2, s3, passive, awakening = row
    dmg_mult = {"common": 1.0, "rare": 1.18, "epic": 1.38, "legendary": 1.65, "mythical": 1.95}[rarity]
    vfx_map = {
        "morph_scale": "beast_roar",
        "elemental_logia": "fire_projectile",
        "spatial_control": "gravity_crush",
        "summon_construct": "void_nova",
    }
    base_vfx = vfx_map[mod]
    entry: dict = {
        "roster_number": num,
        "id": fid,
        "name": name,
        "category": cat,
        "minepiece_class": mp_cls,
        "rarity": rarity,
        "shape": shape,
        "accent_hex": acc,
        "secondary_hex": sec,
        "combat_module": mod,
        "swirled_rind_pbr": {
            "swirl_scale": 6.5,
            "roughness": 0.34,
            "subsurface_weight": 0.28,
            "stem_curl": True,
        },
        "passive": passive,
        "awakening": awakening,
        "allows_dual_fruit": (fid == "yami_yami_dark"),
        "sea_weakness_exempt": (fid == "fishman_fruit"),
        "description": desc,
        "skills": [
            {"slot": 0, "id": f"{fid}_s0", "name": s0, "unlock_level": 1, "energy_cost": 12.0, "cooldown": 2.4, "base_damage": round(26.0 * dmg_mult, 1), "range": 14.0, "radius": 2.5, "vfx_type": base_vfx, "sfx_key": "fire_cast"},
            {"slot": 1, "id": f"{fid}_s1", "name": s1, "unlock_level": 5, "energy_cost": 18.0, "cooldown": 5.0, "base_damage": round(38.0 * dmg_mult, 1), "range": 12.0, "radius": 3.5, "vfx_type": base_vfx, "sfx_key": "dash"},
            {"slot": 2, "id": f"{fid}_s2", "name": s2, "unlock_level": 12, "energy_cost": 28.0, "cooldown": 8.5, "base_damage": round(58.0 * dmg_mult, 1), "range": 10.0, "radius": 5.5, "vfx_type": base_vfx, "sfx_key": "explosion"},
            {"slot": 3, "id": f"{fid}_s3", "name": s3, "unlock_level": 20, "energy_cost": 40.0, "cooldown": 13.0, "base_damage": round(84.0 * dmg_mult, 1), "range": 16.0, "radius": 7.5, "vfx_type": base_vfx, "sfx_key": "explosion"},
        ],
    }
    if cat == "elemental":
        entry["elemental_evade_chance"] = 0.45 if rarity in ("legendary", "mythical") else 0.35
    if cat == "beast_form":
        entry["form_duration_sec"] = 28.0 if rarity in ("legendary", "mythical") else 22.0
        entry["form_speed_mult"] = 1.24 if rarity in ("legendary", "mythical") else 1.16
        entry["form_damage_mult"] = 1.32 if rarity in ("legendary", "mythical") else 1.22
    return entry


def main() -> int:
    data = json.load(open(CATALOG_PATH, encoding="utf-8"))
    # Preserve the 9 original Taros fruits verbatim
    orig_fruits = [f for f in data.get("fruits", []) if "roster_number" not in f]
    orig_ids = {f["id"] for f in orig_fruits}
    new_fruits = [_make_fruit_entry(row) for row in ROSTER if row[1] not in orig_ids]
    data["fruits"] = orig_fruits + new_fruits

    data["exp_books"] = {
        "pocket_book": {"label": "Pocket Fruit Book", "xp": 1000},
        "ancient_book": {"label": "Ancient Fruit Book", "xp": 5000},
        "enchanted_book": {"label": "Enchanted Fruit Book", "xp": 20000},
    }
    data["chest_spawn_tables"] = {
        "wood_chest": {"drop_chance": 0.22, "rarities": ["common", "rare"]},
        "iron_chest": {"drop_chance": 0.45, "rarities": ["rare", "epic"]},
        "gold_chest": {"drop_chance": 0.78, "rarities": ["epic", "legendary", "mythical"]},
        "canopy_drop": {"drop_chance": 0.14, "rarities": ["common", "rare", "epic", "legendary"]},
        "cave_pedestal": {"drop_chance": 0.85, "rarities": ["rare", "epic", "legendary", "mythical"]},
    }

    # Increase default world spawns from 5 -> 20 across wilderness, islands, harbors & caves
    base_spawns = data.get("default_world_spawns", [])[:5]
    extra_spawns = [
        {"fruit_id": "gomu_gomu_rubber", "x": 42.0, "z": -54.0, "label": "Rubber Fruit Shrine"},
        {"fruit_id": "mera_mera_fire", "x": -64.0, "z": 38.0, "label": "Flame Pedestal"},
        {"fruit_id": "hie_hie_frost", "x": 88.0, "z": 74.0, "label": "Glacier Fruit Cache"},
        {"fruit_id": "goro_goro_lightning", "x": -96.0, "z": -68.0, "label": "Stormpeak Altar"},
        {"fruit_id": "ope_ope_room", "x": 118.0, "z": -42.0, "label": "Surgeon's Reliquary"},
        {"fruit_id": "yami_yami_dark", "x": -115.0, "z": 92.0, "label": "Abyssal Dark Pedestal"},
        {"fruit_id": "tori_tori_phoenix", "x": 76.0, "z": -108.0, "label": "Azure Flame Canopy"},
        {"fruit_id": "uo_uo_seiryu", "x": -52.0, "z": -122.0, "label": "Dragon's Roost Pedestal"},
        {"fruit_id": "gura_gura_tremor", "x": 134.0, "z": 24.0, "label": "Faultline Fruit Chest"},
        {"fruit_id": "zushi_zushi_gravity", "x": -132.0, "z": -18.0, "label": "Meteor Crater Shrine"},
        {"fruit_id": "soru_soru_soul", "x": 28.0, "z": 116.0, "label": "Soul-Wisp Pedestal"},
        {"fruit_id": "mochi_mochi_mochi", "x": -34.0, "z": 86.0, "label": "Mochi Harbor Crate"},
        {"fruit_id": "ito_ito_string", "x": 62.0, "z": 48.0, "label": "Sky-Thread Alcove"},
        {"fruit_id": "suna_suna_sand", "x": -82.0, "z": 58.0, "label": "Dune Oasis Chest"},
        {"fruit_id": "yomi_yomi_resurrection", "x": 96.0, "z": -84.0, "label": "Underworld Crypt Pedestal"},
    ]
    data["default_world_spawns"] = base_spawns + extra_spawns

    with open(CATALOG_PATH, "w", encoding="utf-8") as f:
        json.dump(data, f, indent="\t")
        f.write("\n")
    print(f"Updated {CATALOG_PATH}: {len(orig_fruits)} original + {len(new_fruits)} MinePiece = {len(data['fruits'])} total fruits, {len(data['default_world_spawns'])} world spawns")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
