(function (global) {
  'use strict';

  const SKILL_BRANCHES = [
    { id: 'combat', title: 'I. Vanguard & Brawler' },
    { id: 'grapple', title: 'II. Grapple & Acrobatics' },
    { id: 'waypoint', title: 'III. Waypoint & Astral Mobility' },
    { id: 'arcane', title: 'IV. Arcane Pathway & Spell-Weaving' },
    { id: 'aura', title: 'V. Aura (Haki), Bloodline & Survival' }
  ];

  const SKILL_NODES = [
    // I. Vanguard & Brawler (9)
    { id: 'c_root', branch: 'combat', tier: 1, name: 'Combat Stance', cost: 1, requires: [], desc: '+12% base melee, gauntlet, and claw attack damage and faster Guard recovery.' },
    { id: 'c_heavy', branch: 'combat', tier: 2, name: 'Crushing Cleave', cost: 1, requires: ['c_root'], desc: 'Skills deal +25% bonus Torpor & Shield break damage on heavy hits.' },
    { id: 'c_brawler', branch: 'combat', tier: 2, name: 'Claw & Fist Tempo', cost: 1, requires: ['c_root'], desc: 'Increases melee & brawler attack cadence and reduces stamina swing drain.' },
    { id: 'c_breaker', branch: 'combat', tier: 3, name: 'Shield Shatterer', cost: 1, requires: ['c_heavy'], desc: 'Strikes deal double posture pressure against guarded Constructs & bosses.' },
    { id: 'c_slam', branch: 'combat', tier: 3, name: 'Seismic Finisher', cost: 1, requires: ['c_heavy'], desc: 'SPECIAL [C]: Ground Slam radius +35% and knockback +40%.' },
    { id: 'c_parry', branch: 'combat', tier: 3, name: 'Iron Reflexes', cost: 1, requires: ['c_brawler'], desc: 'Widens Critical Parry [F] sweet-spot window and +20% counter strike.' },
    { id: 'c_dodge', branch: 'combat', tier: 3, name: 'Phantom Footwork', cost: 1, requires: ['c_brawler'], desc: 'Perfect Dodge [Q] restores extra Stamina and boosts counter window.' },
    { id: 'c_key_titan', branch: 'combat', tier: 4, name: 'KEYSTONE: Juggernaut', cost: 2, requires: ['c_breaker', 'c_slam'], desc: 'Heavy attacks gain +35% AoE cleave and overwhelm armored targets.' },
    { id: 'c_key_duelist', branch: 'combat', tier: 4, name: 'KEYSTONE: Blademaster', cost: 2, requires: ['c_parry', 'c_dodge'], desc: 'Mastery skills [Z/X/C] gain +25% damage and crisp blade/claw followup.' },

    // II. Grapple & Acrobatics (9)
    { id: 'g_root', branch: 'grapple', tier: 1, name: 'Tether Mastery', cost: 1, requires: [], desc: '+22% Grappling Hook cast range and pull impulse across all 5 hook tiers.' },
    { id: 'g_zip', branch: 'grapple', tier: 2, name: 'Kinetic Zip-Slam', cost: 1, requires: ['g_root'], desc: 'SPECIAL: Reeling out of a grapple empowers downward melee strike.' },
    { id: 'g_glide', branch: 'grapple', tier: 2, name: 'Thermal Aim-Glide', cost: 1, requires: ['g_root'], desc: 'Extends mid-air Aim-Glide duration and vertical air control.' },
    { id: 'g_cyclone', branch: 'grapple', tier: 3, name: 'Tether Cyclone', cost: 1, requires: ['g_zip'], desc: 'Expands Slot [3] spinning Cyclone AoE radius by +35%.' },
    { id: 'g_snare', branch: 'grapple', tier: 3, name: 'Viper Hook-Break', cost: 1, requires: ['g_zip'], desc: 'Pulling onto armored enemies strips Arcane Guard shields on impact.' },
    { id: 'g_reach', branch: 'grapple', tier: 3, name: 'Skyline Long-Line', cost: 1, requires: ['g_glide'], desc: 'Locks onto high Tinkertown catwalks and mountain ridges from further out.' },
    { id: 'g_wall', branch: 'grapple', tier: 3, name: 'Shadow Acrobat', cost: 1, requires: ['g_glide'], desc: 'Bullet Jump velocity +18% for seamless rooftop traversal.' },
    { id: 'g_key_reaper', branch: 'grapple', tier: 4, name: 'KEYSTONE: Sky Reaper', cost: 2, requires: ['g_cyclone', 'g_snare'], desc: 'Aerial & Grapple Mastery strikes deal +35% finisher damage.' },
    { id: 'g_key_wind', branch: 'grapple', tier: 4, name: 'KEYSTONE: Gale King', cost: 2, requires: ['g_reach', 'g_wall'], desc: 'Zero stamina drain while gliding; maximum Bullet Jump & tether momentum.' },

    // III. Waypoint & Astral Mobility (9)
    { id: 'w_root', branch: 'waypoint', tier: 1, name: 'Waygate Attunement', cost: 1, requires: [], desc: 'Auto-discovers Waygates from 1.7x range and grants +35% discovery XP/gold.' },
    { id: 'w_blink', branch: 'waypoint', tier: 2, name: 'Astral Blink Art', cost: 1, requires: ['w_root'], desc: 'Unlocks extended +6m range on [G] tactical phase blink.' },
    { id: 'w_anchor', branch: 'waypoint', tier: 2, name: 'Anchor Architect', cost: 1, requires: ['w_root'], desc: '+1 extra Personal Astral Anchor [U] slot (3 total markers).' },
    { id: 'w_blink_cd', branch: 'waypoint', tier: 3, name: 'Phase Stride', cost: 1, requires: ['w_blink'], desc: 'Reduces [G] Astral Blink cooldown and spirituality cost by 35%.' },
    { id: 'w_blink_dmg', branch: 'waypoint', tier: 3, name: 'Rift Ambush', cost: 1, requires: ['w_blink'], desc: 'First strike within 2.5s after blinking deals +35% ambush damage.' },
    { id: 'w_compass', branch: 'waypoint', tier: 3, name: 'Compass Cartography', cost: 1, requires: ['w_anchor'], desc: 'Compass auto-move [N/NE/.../target] sprints cleanly with zero fatigue.' },
    { id: 'w_recall', branch: 'waypoint', tier: 3, name: 'Quick Recall', cost: 1, requires: ['w_anchor'], desc: 'Fast-travel clears fatigue and restores 30% Spirit & Hydration on arrival.' },
    { id: 'w_key_void', branch: 'waypoint', tier: 4, name: 'KEYSTONE: Rift Lord', cost: 2, requires: ['w_blink_cd', 'w_blink_dmg'], desc: 'Chain Astral Blinks into Spell-Weave bursts with near-zero cooldown.' },
    { id: 'w_key_omni', branch: 'waypoint', tier: 4, name: 'KEYSTONE: Omnipresent', cost: 2, requires: ['w_compass', 'w_recall'], desc: 'Place portable beacons anywhere across all 6 biomes for effortless transit.' },

    // IV. Arcane Pathway & Spell-Weaving (9)
    { id: 'p_root', branch: 'arcane', tier: 1, name: 'Spirit Conduit', cost: 1, requires: [], desc: '+20 Max Spirituality pool & faster ambient Spirit regeneration.' },
    { id: 'p_distort', branch: 'arcane', tier: 2, name: 'Arcane Distortion', cost: 1, requires: ['p_root'], desc: 'Slot [4] Pathway skills gain +22% damage and knockback force.' },
    { id: 'p_weave', branch: 'arcane', tier: 2, name: "Spell-Weaver's Flow", cost: 1, requires: ['p_root'], desc: 'Boosts Spell-Weave transition bonus after melee hits from +30% to +50%.' },
    { id: 'p_domain', branch: 'arcane', tier: 3, name: 'Domain Expansion', cost: 1, requires: ['p_distort'], desc: 'Increases Pathway [C] Domain Burst AoE radius by +40%.' },
    { id: 'p_overload', branch: 'arcane', tier: 3, name: 'Astral Overload', cost: 1, requires: ['p_distort'], desc: 'Reduces [Z/X/C] active cooldowns across every Pathway by 22%.' },
    { id: 'p_siphon', branch: 'arcane', tier: 3, name: 'Spirit Siphon', cost: 1, requires: ['p_weave'], desc: 'Restores Spirituality on every melee/claw combo hit.' },
    { id: 'p_alchemy', branch: 'arcane', tier: 3, name: 'Ritual Savant', cost: 1, requires: ['p_weave'], desc: 'Cauldron potion digestion grants +25 bonus Max Spirit and heals +35 HP (35% of 100 base HP).' },
    { id: 'p_key_cataclysm', branch: 'arcane', tier: 4, name: 'KEYSTONE: Cataclysm', cost: 2, requires: ['p_domain', 'p_overload'], desc: 'Arcane Domain skills unleash devastating wide-radius shockwaves.' },
    { id: 'p_key_archon', branch: 'arcane', tier: 4, name: 'KEYSTONE: Archon', cost: 2, requires: ['p_siphon', 'p_alchemy'], desc: 'Unlimited rhythm spell-weaving with rapid Spirit siphon sustain.' },

    // V. Aura (Haki), Bloodline & Survival (9)
    { id: 'a_root', branch: 'aura', tier: 1, name: 'Awakened Will', cost: 1, requires: [], desc: '+1.5x XP gain toward Armament [H] & Observation [K] Aura evolution.' },
    { id: 'a_arm_power', branch: 'aura', tier: 2, name: 'Obsidian Hardening', cost: 1, requires: ['a_root'], desc: 'Boosts Armament Aura attack scaling and Stage progression speed.' },
    { id: 'a_obs_sense', branch: 'aura', tier: 2, name: 'Sixth Sense', cost: 1, requires: ['a_root'], desc: '+1 Observation Auto-Dodge charge and faster dodge recharge.' },
    { id: 'a_arm_break', branch: 'aura', tier: 3, name: "Conqueror's Impact", cost: 1, requires: ['a_arm_power'], desc: 'Armament strikes rupture enemy guards and inflict stun shock.' },
    { id: 'a_armor_mast', branch: 'aura', tier: 3, name: 'Forged Bastion', cost: 1, requires: ['a_arm_power'], desc: '+10% extra Damage Reduction & +40 Max HP from equipped Armor.' },
    { id: 'a_blood_cd', branch: 'aura', tier: 3, name: 'Ancient Bloodline', cost: 1, requires: ['a_obs_sense'], desc: 'Reduces Bloodline Signature [V] cooldown by 25%.' },
    { id: 'a_diplomat', branch: 'aura', tier: 3, name: 'Silver-Tongue Envoy', cost: 1, requires: ['a_obs_sense'], desc: 'Merchant Amara prices discounted by 15% across all items.' },
    { id: 'a_key_sovereign', branch: 'aura', tier: 4, name: 'KEYSTONE: Aura Sovereign', cost: 2, requires: ['a_arm_break', 'a_armor_mast'], desc: 'Armament Stage 5 radiates overwhelming attack power & damage reduction.' },
    { id: 'a_key_sage', branch: 'aura', tier: 4, name: 'KEYSTONE: Instinct Sage', cost: 2, requires: ['a_blood_cd', 'a_diplomat'], desc: 'Up to +3 bonus Observation Dodges with rapid instinctive recovery.' }
  ];

  const SHARED_DROPS = {
    'Beast': ['Monster Hide', 'Raw Prime Meat'],
    'Dragon': ['Dragon Scale', 'Ember Gland'],
    'Insect': ['Chitin Plate', 'Venom Sac'],
    'Aquatic': ['Sea Pearl', 'Abyssal Fin'],
    'Spirit': ['Spirit Essence', 'Astral Dust'],
    'Construct': ['Brass Gear', 'Steam Core'],
    'Oni / Yokai': ['Oni Horn', 'Cursed Talisman'],
    'Reptile': ['Sun-Baked Scale', 'Fang Shard']
  };

  const CREATURES = [
    // Emerald Whisperwoods (6)
    { id: 'Mossback_Strider', name: 'Mossback Strider', cls: 'Beast', biome: 'Emerald Whisperwoods', tier: 'Weak', temp: 'Passive', mech: 'Shell Fortify', drop: 'Mossback Carapace' },
    { id: 'Glimmer_Stag', name: 'Glimmer Stag', cls: 'Spirit', biome: 'Emerald Whisperwoods', tier: 'Weak', temp: 'Passive', mech: 'Spirit Dash', drop: 'Luminous Antler' },
    { id: 'Thorn_Raptor', name: 'Thorn Raptor', cls: 'Beast', biome: 'Emerald Whisperwoods', tier: 'Small', temp: 'Aggressive', mech: 'Pack Howl', drop: 'Raptor Talon' },
    { id: 'Canopy_Stalker', name: 'Canopy Stalker', cls: 'Beast', biome: 'Emerald Whisperwoods', tier: 'Medium', temp: 'Aggressive', mech: 'Shadow Blink', drop: 'Stalker Prowl Claw' },
    { id: 'Emerald_Mantis', name: 'Emerald Mantis', cls: 'Insect', biome: 'Emerald Whisperwoods', tier: 'Medium', temp: 'Aggressive', mech: 'Razor Slash', drop: 'Emerald Scythe-Limb' },
    { id: 'Forest_Wyrm', name: 'Forest Wyrm', cls: 'Dragon', biome: 'Emerald Whisperwoods', tier: 'Hard', temp: 'Aggressive', mech: 'Poison Spore', drop: 'Verdant Dragon Heart' },
    // Sunscorch Desert (5)
    { id: 'Dune_Carapace', name: 'Dune Carapace', cls: 'Insect', biome: 'Sunscorch Desert', tier: 'Medium', temp: 'Neutral', mech: 'Shell Fortify', drop: 'Sun-Tempered Shell' },
    { id: 'Sunscale_Scorpion', name: 'Sunscale Scorpion', cls: 'Insect', biome: 'Sunscorch Desert', tier: 'Medium', temp: 'Aggressive', mech: 'Venom Spit', drop: 'Solar Stinger Barb' },
    { id: 'Sandstorm_Scarab', name: 'Sandstorm Scarab', cls: 'Insect', biome: 'Sunscorch Desert', tier: 'Small', temp: 'Neutral', mech: 'Sand Burst', drop: 'Gilded Scarab Wing' },
    { id: 'Mirage_Serpent', name: 'Mirage Serpent', cls: 'Reptile', biome: 'Sunscorch Desert', tier: 'Hard', temp: 'Aggressive', mech: 'Shadow Blink', drop: 'Mirage Glass Fang' },
    { id: 'Solar_Basilisk', name: 'Solar Basilisk', cls: 'Reptile', biome: 'Sunscorch Desert', tier: 'Hard', temp: 'Aggressive', mech: 'Fire Breath', drop: 'Basilisk Sun-Eye' },
    // Frostpeak Tundra (5)
    { id: 'Frost_Direwolf', name: 'Frost Direwolf', cls: 'Beast', biome: 'Frostpeak Tundra', tier: 'Medium', temp: 'Aggressive', mech: 'Pack Howl', drop: 'Frostwolf Pelt' },
    { id: 'Glacial_Mammoth', name: 'Glacial Mammoth', cls: 'Beast', biome: 'Frostpeak Tundra', tier: 'Hard', temp: 'Neutral', mech: 'Charge Rush', drop: 'Ivory Glacier Tusk' },
    { id: 'Rime_Drake', name: 'Rime Drake', cls: 'Dragon', biome: 'Frostpeak Tundra', tier: 'Hard', temp: 'Aggressive', mech: 'Frost Breath', drop: 'Rime Crystal Scale' },
    { id: 'Cryo_Wraith', name: 'Cryo Wraith', cls: 'Spirit', biome: 'Frostpeak Tundra', tier: 'Medium', temp: 'Aggressive', mech: 'Shadow Blink', drop: 'Frozen Soul Lantern' },
    { id: 'Permafrost_Beetle', name: 'Permafrost Beetle', cls: 'Insect', biome: 'Frostpeak Tundra', tier: 'Small', temp: 'Neutral', mech: 'Shell Fortify', drop: 'Permafrost Mandible' },
    // Ironspire & Tinkertown (5)
    { id: 'Alley_Gargoyle', name: 'Alley Gargoyle', cls: 'Construct', biome: 'Ironspire Metropolis', tier: 'Small', temp: 'Aggressive', mech: 'Sonic Screech', drop: 'Obsidian Gargoyle Wing' },
    { id: 'Clockwork_Stalker', name: 'Clockwork Stalker', cls: 'Construct', biome: 'Tinkertown Clockwork District', tier: 'Medium', temp: 'Neutral', mech: 'Steam Vent', drop: 'Mainspring Coil' },
    { id: 'Steam_Sentinel', name: 'Steam Sentinel', cls: 'Construct', biome: 'Tinkertown Clockwork District', tier: 'Hard', temp: 'Neutral', mech: 'Steam Vent', drop: 'Tinkertown Piston Core' },
    { id: 'Oni_Hanpon', name: 'Oni-Hanpon', cls: 'Oni / Yokai', biome: 'Tinkertown Clockwork District', tier: 'Hard', temp: 'Aggressive', mech: 'Oni Rage', drop: 'Hanpon War Mask' },
    { id: 'Oni_Tennen_Suit', name: 'Oni-Tennen Suit', cls: 'Oni / Yokai', biome: 'Tinkertown Clockwork District', tier: 'Hard', temp: 'Neutral', mech: 'Shadow Blink', drop: 'Tennen Spirit Armor Core' },
    // Obsidian Ashlands (5)
    { id: 'Ash_Wyvern', name: 'Ash Wyvern', cls: 'Dragon', biome: 'Obsidian Ashlands', tier: 'Hard', temp: 'Aggressive', mech: 'Fire Breath', drop: 'Ash Wyvern Crest' },
    { id: 'Magma_Golem', name: 'Magma Golem', cls: 'Construct', biome: 'Obsidian Ashlands', tier: 'Hard', temp: 'Neutral', mech: 'Fire Breath', drop: 'Molten Basalt Heart' },
    { id: 'Cinder_Moth', name: 'Cinder Moth', cls: 'Insect', biome: 'Obsidian Ashlands', tier: 'Medium', temp: 'Aggressive', mech: 'Poison Spore', drop: 'Cinder Silk Powder' },
    { id: 'Obsidian_Oni', name: 'Obsidian Oni', cls: 'Oni / Yokai', biome: 'Obsidian Ashlands', tier: 'Hard', temp: 'Aggressive', mech: 'Oni Rage', drop: 'Obsidian Kanabo Shard' },
    { id: 'Alpha_Taros_Rex', name: 'Alpha Taros Rex', cls: 'Dragon', biome: 'Obsidian Ashlands', tier: 'Boss', temp: 'Alpha', mech: 'Alpha Slam', drop: 'Alpha Taros Crown-Tooth' },
    // Azure Coast & Sea (4)
    { id: 'Tide_Snapper', name: 'Tide Snapper', cls: 'Aquatic', biome: 'Azure Coast & Sea', tier: 'Small', temp: 'Neutral', mech: 'Shell Fortify', drop: 'Tidal Shell Plate' },
    { id: 'Sea_Serpent', name: 'Sea Serpent', cls: 'Aquatic', biome: 'Azure Coast & Sea', tier: 'Hard', temp: 'Aggressive', mech: 'Tide Pull', drop: 'Abyssal Serpent Fang' },
    { id: 'Reef_Leviathan', name: 'Reef Leviathan', cls: 'Aquatic', biome: 'Azure Coast & Sea', tier: 'Hard', temp: 'Aggressive', mech: 'Tide Pull', drop: 'Leviathan Coral Fin' },
    { id: 'Abyssal_Kraken', name: 'Abyssal Kraken', cls: 'Aquatic', biome: 'Azure Coast & Sea', tier: 'Boss', temp: 'Alpha', mech: 'Tide Pull', drop: 'Kraken Ink-Heart' }
  ];

  const PATHWAYS = [
    'Seer of Fog', 'Chronos Weaver', 'Rift Walker', 'Mind Architect', 'Solar Herald', 'Tempest Sovereign',
    'Ivory Scholar', 'Penitent Shade', 'Nocturne Veil', 'Pale Ferryman', 'Dusk Colossus', 'Calamity Witch',
    'War Marshal', 'Arcane Hermit', 'Forge Savant', 'Fate Spinner', 'Verdant Matron', 'Crimson Lunar',
    'Abyssal Maw', 'Bound Wraith', 'Shadow Sovereign', 'Law Arbiter', 'Mirage Dancer', 'Gilded Miser',
    'Iron Orator', 'Ash Nomad', 'Waking Dreamer', 'Soul Broker', 'Thorn Penitent', 'Star Magistrate'
  ];

  const RACES_LORE = [
    { name: 'Human', weight: '55%', lineage: 'Created in the image of the Prime Architect and freed by the Dawn Sovereign (Solar Herald / Prime Lineage).' },
    { name: 'Highlander', weight: '14%', lineage: 'Mortal descendants of the Northern Crags\' Iron-Willed clans forged under the War Marshal era.' },
    { name: 'Sanguine', weight: '9%', lineage: 'Descended from the Crimson Matriarch Vespera beneath the Blood-Tide Moon.' },
    { name: 'Giant-Kin', weight: '6%', lineage: 'Descended from the Colossus King Vaelor and the Sunset Bastion of the Old Epoch.' },
    { name: 'Ironforge Dwarf', weight: '6%', lineage: 'Descended from the Deep-Anvil Forgelords beneath the Ironcrag Mountains.' },
    { name: 'Elf-Descendant', weight: '5%', lineage: 'Descended from the Tide Sovereign Thalassor of the Western Gales.' },
    { name: 'Mermen', weight: '5%', lineage: 'Descended from the Deep-Tide Sovereigns of the Sunken Reefs beneath the Endless Sea.' },
    { name: 'Spirit-Touched', weight: '4%', lineage: 'Descended from the Ancient Spirit Realm Lords — Ashen Hound Morvath & Cinder-Wing Solara.' },
    { name: 'Abyss-Blood', weight: '3%', lineage: 'Descended from the Brimstone Sovereign Malakor and Twisted Regent Xarath.' },
    { name: 'Dragonborn', weight: '2%', lineage: 'Descended from the Dream-Wyrm Aurelion and the Astral Scale-Lords.' }
  ];

  const LINUX_DISTROS = [
    { rank: '01', name: 'SteamOS / HoloISO / Bazzite', family: 'Flatpak / Immutable', cmd: 'flatpak install flathub org.godotengine.Godot && flatpak run org.godotengine.Godot', notes: 'Steam Input & Vulkan layers pre-installed for handhelds and controllers.' },
    { rank: '02', name: 'Nobara Linux', family: 'Fedora Gaming', cmd: 'sudo dnf install godot vulkan-loader speech-dispatcher espeak-ng', notes: 'Gaming kernel with low-latency audio & full NPC voice synthesis.' },
    { rank: '03', name: 'Pop!_OS (System76)', family: 'Ubuntu / Debian', cmd: 'sudo apt update && sudo apt install git vulkan-tools speech-dispatcher espeak-ng && flatpak install flathub org.godotengine.Godot', notes: 'Switchable NVIDIA/Intel hybrid graphics ready.' },
    { rank: '04', name: 'CachyOS', family: 'Arch / Performance', cmd: 'sudo pacman -Syu godot vulkan-icd-loader speech-dispatcher espeak-ng', notes: 'High-throughput scheduler + Vulkan ICD + OS TTS voices.' },
    { rank: '05', name: 'Garuda Linux', family: 'Arch / Gaming', cmd: 'sudo pacman -Syu godot vulkan-icd-loader game-devices-udev speech-dispatcher', notes: 'Includes game-devices-udev rules for PS5/Xbox pads.' },
    { rank: '06', name: 'Arch Linux', family: 'Arch Base', cmd: 'sudo pacman -Syu godot git vulkan-icd-loader speech-dispatcher espeak-ng', notes: 'Minimal upstream packages with full shader & speech support.' },
    { rank: '07', name: 'Fedora Workstation / KDE', family: 'Fedora', cmd: 'sudo dnf install godot git mesa-vulkan-drivers speech-dispatcher espeak-ng', notes: 'Wayland & XWayland compatible with Mesa Vulkan drivers.' },
    { rank: '08', name: 'Linux Mint (21 / 22+)', family: 'Ubuntu LTS Base', cmd: 'sudo apt update && sudo apt install git mesa-vulkan-drivers speech-dispatcher espeak-ng && flatpak install flathub org.godotengine.Godot', notes: 'Stable LTS desktop path via Flathub Godot 4.3+.' },
    { rank: '09', name: 'Ubuntu (24.04 LTS+)', family: 'Ubuntu Snap / Apt', cmd: 'sudo apt update && sudo apt install git mesa-vulkan-drivers speech-dispatcher espeak-ng && snap install godot-4', notes: 'Quickest one-line Snap + Vulkan + speech-dispatcher setup.' },
    { rank: '10', name: 'openSUSE Tumbleweed', family: 'Rolling Zypper', cmd: 'sudo zypper install godot git libvulkan1 speech-dispatcher espeak-ng', notes: 'Latest rolling Mesa & kernel drivers for new GPUs.' }
  ];

  const CONTROLS_MODES = {
    laptop: [
      ['Move / Steer Ship & Car', 'W A S D'],
      ['Sprint / Turbo / Fast Fly', 'Shift'],
      ['Crouch / Descend / Bullet Jump', 'Ctrl (Ctrl + Space = Bullet Jump)'],
      ['Jump / Double-Tap Fly (Creative)', 'Space'],
      ['Attack / Shoot / Grapple Hook', 'Left Click (LMB)'],
      ['Aim Down Sights (ADS) & Glide', 'Hold Right Click (RMB)'],
      ['Target Lock-On', 'Middle Click or L'],
      ['4-Slot Blox Hotbar', '1, 2, 3, 4 or Mouse Wheel'],
      ['Mastery Skills / Bloodline', 'Z, X, C / V'],
      ['Critical Parry / Perfect Dodge', 'F (0.16s window) / Q (0.35s i-frames)'],
      ['Armament & Observation Aura', 'H (Armament) / K (Observation)'],
      ['Astral Blink / Personal Anchor', 'G (Blink) / U (Drop Anchor, max 2)'],
      ['Minecraft Camera Perspectives', 'F5 (1st / 3rd Back / 3rd Front)'],
      ['Torch / 3D Ping / Interact', 'T / P / E'],
      ['Stats / Map / Journal / Skill Tree / Settings / Console', 'Tab / M / J / N / O / /']
    ],
    ps5: [
      ['Move / Steer Vehicle', 'Left Stick (swaps with Southpaw ON)'],
      ['Camera Look (X/Y + ADS Multiplier)', 'Right Stick (Dynamic / Linear / Exponential curve)'],
      ['Sprint (Toggle / Hold) & Quick-Dodge', 'L3 (Sprint) / R3 (Dodge Roll · i-frames)'],
      ['Jump / Bullet Jump / Advance Dialogue', 'Cross (X · Default)'],
      ['Crouch (Hold / Toggle) & Close Menus', 'Circle (O · swapped to R3 in Tactical preset)'],
      ['Interact (NPCs / Forge / Vehicles)', 'Square'],
      ['Semi & Critical Parry', 'Triangle'],
      ['Attack / Shoot / Grapple & ADS Glide', 'R2 (Primary) / Hold or Toggle L2 (Flip to L1/R1 available)'],
      ['Cycle Hotbar Slots 1-4', 'L1 / R1'],
      ['Skills Z / X / C & Bloodline V', 'D-Pad Left / Up / Right & D-Pad Down'],
      ['Armament [H] / Observation [K] Aura', 'Paddle 1 / Paddle 2 (or remap any button in [O])'],
      ['Settings & Remapping (17 Actions)', 'Options (Stats) · Share (Map) · [O] -> Controller Tab']
    ],
    xbox: [
      ['Move / Steer Vehicle', 'Left Stick (swaps with Southpaw ON)'],
      ['Camera Look (X/Y + ADS Multiplier)', 'Right Stick (0.08 R / 0.10 L / 0.95 Outer deadzones)'],
      ['Sprint (Toggle / Hold) & Quick-Dodge', 'LS Click (Sprint) / RS Click (Dodge Roll)'],
      ['Jump / Bullet Jump / Advance Dialogue', 'A Button (Default)'],
      ['Crouch (Hold / Toggle) & Close Menus', 'B Button (or B=Roll in Souls-like preset)'],
      ['Interact (NPCs / Forge / Vehicles)', 'X Button'],
      ['Semi & Critical Parry', 'Y Button'],
      ['Attack / Shoot / Grapple & ADS Glide', 'RT (Primary) / LT (ADS · configurable threshold)'],
      ['Cycle Hotbar Slots 1-4', 'LB / RB (swappable with Triggers)'],
      ['Skills Z / X / C & Bloodline V', 'D-Pad Left / Up / Right & D-Pad Down'],
      ['Armament [H] / Observation [K] Aura', 'Paddle 1 / Paddle 2 (or remap in Settings [O])'],
      ['Tuning, Aim Assist & Rumble', 'Invert X/Y, Off-Strong Aim Assist, 0-100% Rumble, Switch/PS/Xbox Prompts']
    ],
    mobile: [
      ['Move & Steer', 'Virtual Left Analog Pad'],
      ['Camera Orbit', 'Right-Side Touch Drag'],
      ['Primary Attack / Shoot / Fire Grapple', 'On-Screen Action Button (Attack)'],
      ['Jump / Bullet Jump', 'On-Screen Jump Button'],
      ['Parry / Grapple / 3D Ping / Interact', 'Dedicated Context Quick-Action Buttons'],
      ['HUD Panels & Cross-Play', 'Tappable HUD Buttons ([M] Map, [J] Journal, [O] Settings)']
    ]
  };

  const COMMANDS = [
    { cmd: '/controller status', cat: 'Controller', desc: 'Inspect or configure layout presets (layout tactical), aim assist, vibration, X/Y invert, or reset.' },
    { cmd: '/compass NE', cat: 'Compass', desc: 'Aligns compass & enables hands-free auto-walk toward any heading (N, NE, E, SE, S, SW, W, NW or degrees).' },
    { cmd: '/compass pause', cat: 'Compass', desc: 'Pauses or resumes compass auto-walk cleanly without losing your target heading.' },
    { cmd: '/compass target waygate', cat: 'Compass', desc: 'Locks compass navigation onto nearest waygate, shrine, hub, or Tinkertown landmark.' },
    { cmd: '/duel start Oni_Hanpon', cat: 'Combat', desc: 'Launches an isolated 1v1 arena duel against any of the 30 creatures with no outside interference.' },
    { cmd: '/camera 1', cat: 'View', desc: 'Switches immediately between 1 (First-Person), 2 (Third-Person Back), and 3 (Third-Person Front).' },
    { cmd: '/gmc', cat: 'Sandbox', desc: 'Enables Creative Mode: double-tap Space to fly, god mode, free Skill Respec, live Pathway switching.' },
    { cmd: '/pathway random', cat: 'Arcane', desc: 'Instantly switches or awakens a random Arcane Path among all 30 original pathways.' },
    { cmd: '/sequence 0', cat: 'Arcane', desc: 'Sets Sequence Rank from 9 down to 0 (True God) when testing endgame builds.' },
    { cmd: '/summon Sea_Serpent 50', cat: 'World', desc: 'Spawns any named creature species at optional custom level directly ahead of the player.' },
    { cmd: '/tpbiome tinkertown', cat: 'Travel', desc: 'Warps immediately to hub, whisperwoods, desert, tundra, ashlands, tinkertown, or harbor.' },
    { cmd: '/preset low_power', cat: 'Graphics', desc: 'Applies 30 FPS / 260m / 3x3 chunk battery-saving preset (also supports effect, balanced, ultra).' },
    { cmd: '/save manual', cat: 'Save', desc: 'Writes ZSTD-compressed manual save to user://legends_of_taros_save.zstd (/load to restore).' }
  ];

  global.TAROS_DATA = {
    SKILL_BRANCHES,
    SKILL_NODES,
    SHARED_DROPS,
    CREATURES,
    PATHWAYS,
    RACES_LORE,
    LINUX_DISTROS,
    CONTROLS_MODES,
    COMMANDS
  };
})(window);
