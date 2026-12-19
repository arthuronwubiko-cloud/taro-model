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
    { id: 'c_root', branch: 'combat', tier: 1, name: 'Combat Stance', cost: 1, requires: [], tags: ['Combat', 'Root', 'Active Skill', 'Damage'], desc: 'Unlocks [Z] Special Attack mastery & +10% melee/gauntlet/claw damage.' },
    { id: 'c_heavy', branch: 'combat', tier: 2, name: 'Crushing Cleave', cost: 1, requires: ['c_root'], tags: ['Combat', 'Torpor', 'Heavy', 'Damage'], desc: 'Left Fork: +25% 3rd-Hit Heavy Finisher damage & +20% Torpor buildup.' },
    { id: 'c_brawler', branch: 'combat', tier: 2, name: 'Claw & Fist Tempo', cost: 1, requires: ['c_root'], tags: ['Combat', 'Cooldown', 'Speed', 'Brawler'], desc: 'Right Fork: -18% attack cooldown with Gauntlets, Claws & Combat fists.' },
    { id: 'c_breaker', branch: 'combat', tier: 3, name: 'Shield Shatterer', cost: 1, requires: ['c_heavy'], tags: ['Combat', 'Notable', 'Active Skill', 'Guard Break'], desc: 'Unlocks [X] Impact Surge & +45% Guard Break power vs Arcane Shields.' },
    { id: 'c_slam', branch: 'combat', tier: 3, name: 'Seismic Finisher', cost: 1, requires: ['c_heavy'], tags: ['Combat', 'Notable', 'Active Skill', 'AoE'], desc: 'Unlocks [C] Ground Slam AoE (+35% radius & knockback).' },
    { id: 'c_parry', branch: 'combat', tier: 3, name: 'Iron Reflexes', cost: 1, requires: ['c_brawler'], tags: ['Combat', 'Notable', 'Crit/Parry', 'Parry'], desc: 'Widens Critical Parry [F] window & +35% reflected parry damage.' },
    { id: 'c_dodge', branch: 'combat', tier: 3, name: 'Phantom Footwork', cost: 1, requires: ['c_brawler'], tags: ['Combat', 'Notable', 'Crit/Parry', 'Dodge', 'Stamina'], desc: 'Perfect Dodge [Q] grants +50% counter damage & restores +35 Stamina.' },
    { id: 'c_key_titan', branch: 'combat', tier: 4, name: 'KEYSTONE: Juggernaut', cost: 2, requires: ['c_breaker', 'c_slam'], tags: ['Combat', 'Keystone', 'Torpor', 'AoE', 'Heavy', 'Damage'], desc: 'Every 3rd combo hit unleashes a shockwave (+40% DMG, massive Torpor).' },
    { id: 'c_key_duelist', branch: 'combat', tier: 4, name: 'KEYSTONE: Blademaster', cost: 2, requires: ['c_parry', 'c_dodge'], tags: ['Combat', 'Keystone', 'Active Skill', 'Crit/Parry', 'Dodge', 'Cooldown'], desc: 'Parries & Perfect Dodges reset [Z]/[X] cooldowns and boost crit +30%.' },

    // II. Grapple & Acrobatics (9)
    { id: 'g_root', branch: 'grapple', tier: 1, name: 'Tether Mastery', cost: 1, requires: [], tags: ['Grapple', 'Root', 'Active Skill', 'Grapple/Glide'], desc: 'Unlocks [Z] Reel Pull special & +15% Grappling Hook range.' },
    { id: 'g_zip', branch: 'grapple', tier: 2, name: 'Kinetic Zip-Slam', cost: 1, requires: ['g_root'], tags: ['Grapple', 'Active Skill', 'Grapple/Glide', 'Speed'], desc: 'Left Fork: Unlocks [X] Zip Slam (+30% pull speed & aerial slam DMG).' },
    { id: 'g_glide', branch: 'grapple', tier: 2, name: 'Thermal Aim-Glide', cost: 1, requires: ['g_root'], tags: ['Grapple', 'Grapple/Glide', 'Speed'], desc: 'Right Fork: Doubles Aim-Glide duration & +15% sprint/parkour speed.' },
    { id: 'g_cyclone', branch: 'grapple', tier: 3, name: 'Tether Cyclone', cost: 1, requires: ['g_zip'], tags: ['Grapple', 'Notable', 'Active Skill', 'Grapple/Glide', 'AoE'], desc: 'Unlocks [C] Tether Cyclone AoE pulling foes inward for heavy burst.' },
    { id: 'g_snare', branch: 'grapple', tier: 3, name: 'Viper Hook-Break', cost: 1, requires: ['g_zip'], tags: ['Grapple', 'Notable', 'Grapple/Glide', 'Guard Break', 'Torpor'], desc: 'Hook skills deal +40% Arcane Shield shatter & +25% Torpor.' },
    { id: 'g_reach', branch: 'grapple', tier: 3, name: 'Skyline Long-Line', cost: 1, requires: ['g_glide'], tags: ['Grapple', 'Notable', 'Grapple/Glide', 'Speed'], desc: '+35% Grappling Hook max range & stronger Bullet Jump impulse.' },
    { id: 'g_wall', branch: 'grapple', tier: 3, name: 'Shadow Acrobat', cost: 1, requires: ['g_glide'], tags: ['Grapple', 'Notable', 'Grapple/Glide', 'Dodge', 'Stamina'], desc: '-30% Dodge Roll stamina cost & faster aerial recovery.' },
    { id: 'g_key_reaper', branch: 'grapple', tier: 4, name: 'KEYSTONE: Sky Reaper', cost: 2, requires: ['g_cyclone', 'g_snare'], tags: ['Grapple', 'Keystone', 'Grapple/Glide', 'Guard Break', 'Damage'], desc: 'Aerial & Grapple attacks deal +45% damage and guarantee Guard Break.' },
    { id: 'g_key_wind', branch: 'grapple', tier: 4, name: 'KEYSTONE: Gale King', cost: 2, requires: ['g_reach', 'g_wall'], tags: ['Grapple', 'Keystone', 'Grapple/Glide', 'Speed'], desc: '+25% global movement speed & near-infinite Aim-Glide momentum.' },

    // III. Waypoint & Astral Mobility (9)
    { id: 'w_root', branch: 'waypoint', tier: 1, name: 'Waygate Attunement', cost: 1, requires: [], tags: ['Waypoint', 'Root', 'Economy'], desc: '+25% XP & Gold from discovering Waygates, Shrines, and Biomes.' },
    { id: 'w_blink', branch: 'waypoint', tier: 2, name: 'Astral Blink Art', cost: 1, requires: ['w_root'], tags: ['Waypoint', 'Active Skill', 'Blink', 'Speed'], desc: 'Left Fork: Unlocks & enhances [G] Astral Blink (+35% blink range).' },
    { id: 'w_anchor', branch: 'waypoint', tier: 2, name: 'Anchor Architect', cost: 1, requires: ['w_root'], tags: ['Waypoint', 'Active Skill', 'Economy', 'Utility'], desc: 'Right Fork: Personal Anchors [U] cost 0 Spirituality & work faster.' },
    { id: 'w_blink_cd', branch: 'waypoint', tier: 3, name: 'Phase Stride', cost: 1, requires: ['w_blink'], tags: ['Waypoint', 'Notable', 'Active Skill', 'Blink', 'Cooldown', 'Dodge'], desc: '-40% Astral Blink [G] cooldown & brief i-frames after blinking.' },
    { id: 'w_blink_dmg', branch: 'waypoint', tier: 3, name: 'Rift Ambush', cost: 1, requires: ['w_blink'], tags: ['Waypoint', 'Notable', 'Active Skill', 'Blink', 'Crit/Parry', 'Damage'], desc: 'First attack after Astral Blink [G] deals +40% bonus damage.' },
    { id: 'w_compass', branch: 'waypoint', tier: 3, name: 'Compass Cartography', cost: 1, requires: ['w_anchor'], tags: ['Waypoint', 'Notable', 'Speed', 'Economy'], desc: '+20% Ship & Steam-Car speed and wider Waygate auto-discovery radius.' },
    { id: 'w_recall', branch: 'waypoint', tier: 3, name: 'Quick Recall', cost: 1, requires: ['w_anchor'], tags: ['Waypoint', 'Notable', 'Heal', 'Stamina', 'Utility'], desc: 'Waygate Fast Travel [M] restores 50% HP & Stamina on arrival.' },
    { id: 'w_key_void', branch: 'waypoint', tier: 4, name: 'KEYSTONE: Rift Lord', cost: 2, requires: ['w_blink_cd', 'w_blink_dmg'], tags: ['Waypoint', 'Keystone', 'Active Skill', 'Blink', 'AoE', 'Cooldown'], desc: 'Astral Blink leaves an explosive Spirit Nova & resets on enemy kill.' },
    { id: 'w_key_omni', branch: 'waypoint', tier: 4, name: 'KEYSTONE: Omnipresent', cost: 2, requires: ['w_compass', 'w_recall'], tags: ['Waypoint', 'Keystone', 'Heal', 'Economy', 'Utility'], desc: 'Full HP/Spirit restore on any Waygate warp + 2x exploration rewards.' },

    // IV. Arcane Pathway & Spell-Weaving (9)
    { id: 'p_root', branch: 'arcane', tier: 1, name: 'Spirit Conduit', cost: 1, requires: [], tags: ['Arcane', 'Root', 'Active Skill', 'Spirit/Weave'], desc: 'Unlocks [Z] Pathway Bolt mastery & +25 Max Spirituality.' },
    { id: 'p_distort', branch: 'arcane', tier: 2, name: 'Arcane Distortion', cost: 1, requires: ['p_root'], tags: ['Arcane', 'Active Skill', 'Spirit/Weave', 'AoE', 'Damage'], desc: 'Left Fork: Unlocks [X] Pathway Distortion (+25% Arcane AoE damage).' },
    { id: 'p_weave', branch: 'arcane', tier: 2, name: "Spell-Weaver's Flow", cost: 1, requires: ['p_root'], tags: ['Arcane', 'Spirit/Weave', 'Damage'], desc: 'Right Fork: Boosts Melee -> Skill Spell-Weave bonus from +30% to +50%.' },
    { id: 'p_domain', branch: 'arcane', tier: 3, name: 'Domain Expansion', cost: 1, requires: ['p_distort'], tags: ['Arcane', 'Notable', 'Active Skill', 'Spirit/Weave', 'AoE'], desc: 'Unlocks [C] Pathway Domain Burst (+35% radius & heavy knockback).' },
    { id: 'p_overload', branch: 'arcane', tier: 3, name: 'Astral Overload', cost: 1, requires: ['p_distort'], tags: ['Arcane', 'Notable', 'Active Skill', 'Spirit/Weave', 'Cooldown'], desc: '-20% cooldown on all [Z]/[X]/[C] Pathway Skills.' },
    { id: 'p_siphon', branch: 'arcane', tier: 3, name: 'Spirit Siphon', cost: 1, requires: ['p_weave'], tags: ['Arcane', 'Notable', 'Spirit/Weave'], desc: 'Melee hits restore +8 Spirituality & extend Spell-Weave window.' },
    { id: 'p_alchemy', branch: 'arcane', tier: 3, name: 'Ritual Savant', cost: 1, requires: ['p_weave'], tags: ['Arcane', 'Notable', 'Spirit/Weave', 'Heal', 'Economy'], desc: 'Cauldron Potions grant +50% bonus Max Spirituality & instant heal (+35 HP, 35% of 100 base HP).' },
    { id: 'p_key_cataclysm', branch: 'arcane', tier: 4, name: 'KEYSTONE: Cataclysm', cost: 2, requires: ['p_domain', 'p_overload'], tags: ['Arcane', 'Keystone', 'Active Skill', 'Spirit/Weave', 'AoE', 'Damage'], desc: '[C] Domain Burst deals +60% damage & ignites all foes in range.' },
    { id: 'p_key_archon', branch: 'arcane', tier: 4, name: 'KEYSTONE: Archon', cost: 2, requires: ['p_siphon', 'p_alchemy'], tags: ['Arcane', 'Keystone', 'Spirit/Weave', 'Heal', 'Damage'], desc: 'Every Spell-Weave restores HP & grants +25% all damage for 5s.' },

    // V. Aura (Haki), Bloodline & Survival (9)
    { id: 'a_root', branch: 'aura', tier: 1, name: 'Awakened Will', cost: 1, requires: [], tags: ['Aura', 'Root', 'Aura/Defense', 'Economy'], desc: '+50% faster Armament [H] & Observation [K] XP leveling.' },
    { id: 'a_arm_power', branch: 'aura', tier: 2, name: 'Obsidian Hardening', cost: 1, requires: ['a_root'], tags: ['Aura', 'Aura/Defense', 'Damage'], desc: 'Left Fork: +15% Armament Aura [H] melee/weapon damage & +10% DR.' },
    { id: 'a_obs_sense', branch: 'aura', tier: 2, name: 'Sixth Sense', cost: 1, requires: ['a_root'], tags: ['Aura', 'Aura/Defense', 'Crit/Parry', 'Dodge'], desc: 'Right Fork: +1 extra Observation Dodge charge & 25% faster recharge.' },
    { id: 'a_arm_break', branch: 'aura', tier: 3, name: "Conqueror's Impact", cost: 1, requires: ['a_arm_power'], tags: ['Aura', 'Notable', 'Aura/Defense', 'Guard Break'], desc: 'Armament-coated strikes deal +35% Arcane Shield shatter.' },
    { id: 'a_armor_mast', branch: 'aura', tier: 3, name: 'Forged Bastion', cost: 1, requires: ['a_arm_power'], tags: ['Aura', 'Notable', 'Aura/Defense', 'Heal'], desc: '+10% extra Damage Reduction & +40 Max HP from equipped Armor.' },
    { id: 'a_blood_cd', branch: 'aura', tier: 3, name: 'Ancient Bloodline', cost: 1, requires: ['a_obs_sense'], tags: ['Aura', 'Notable', 'Active Skill', 'Aura/Defense', 'Cooldown'], desc: '-30% Bloodline Racial Ability [V] cooldown & +25% potency.' },
    { id: 'a_diplomat', branch: 'aura', tier: 3, name: 'Silver-Tongue Envoy', cost: 1, requires: ['a_obs_sense'], tags: ['Aura', 'Notable', 'Economy'], desc: 'Extra 15% merchant discount & +25% bonus Gold from duels/quests.' },
    { id: 'a_key_sovereign', branch: 'aura', tier: 4, name: 'KEYSTONE: Aura Sovereign', cost: 2, requires: ['a_arm_break', 'a_armor_mast'], tags: ['Aura', 'Keystone', 'Aura/Defense', 'Damage'], desc: 'Armament Aura grants +25% bonus damage & stun immunity on Heavy hits.' },
    { id: 'a_key_sage', branch: 'aura', tier: 4, name: 'KEYSTONE: Instinct Sage', cost: 2, requires: ['a_blood_cd', 'a_diplomat'], tags: ['Aura', 'Keystone', 'Aura/Defense', 'Crit/Parry', 'Dodge', 'Heal'], desc: '+2 max Observation Dodges & dodging heals 10% HP.' }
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
    { cmd: '/weather blood_tempest', cat: 'Weather', desc: 'Sets weather or triggers a cataclysm: clear, overcast, rain, wind, snow, blood_tempest, ash_blizzard, astral_maelstrom, crisis, status.' },
    { cmd: '/preset low_power', cat: 'Graphics', desc: 'Applies 30 FPS / 260m / 3x3 chunk battery-saving preset (also supports balanced for 8 GB normal 60 FPS / 5x5 chunks, effect, high_res for High-Res Effects, ultra, and /fx high_res).' },
    { cmd: '/save manual', cat: 'Save', desc: 'Writes ZSTD-compressed manual save to user://legends_of_taros_save.zstd (/load to restore).' }
  ];

  const SKILL_TAGS = [
    'Keystone', 'Active Skill', 'Crit/Parry', 'Grapple/Glide', 'Spirit/Weave', 'Aura/Defense'
  ];

  const BODY_TYPES = {
    male: {
      label: 'Male Silhouette',
      tailoring: 'Broad square-cut Victorian shoulders, tailored greatcoat lapels, heavy waist sash, and armored greaves.',
      creatorFlow: 'Choose Male or Female at the top of Tabbed Character Creator (3 Miller\'s Law tabs: Identity & Bloodline, Face/Skin/Hair, Build & Attire).'
    },
    female: {
      label: 'Female Silhouette',
      tailoring: 'Contoured waist coat, flared Victorian hemline, refined shoulder silhouette, and agile cloak silhouette.',
      creatorFlow: 'Preserves Male/Female selection across appearance edits, race swaps, and ZSTD save round-trips.'
    }
  };

  const ASCENSION_SEQUENCES = [
    { rank: 10, label: 'Mortal', title: 'Unawakened Mortal', spirit: 80, resonance: '+0%', attireVisual: 'Native Cultural Garb & Starter Coat', auraHint: 'Awaken at any Unknown Pathway Shrine [E].' },
    { rank: 9, label: 'Seq 9', title: 'Low Sequence Initiate', spirit: 105, resonance: '+5%', attireVisual: 'Subtle Brass Pip Trim & Faint Emissive Cuff', auraHint: 'First Ritual Cauldron potion digested.' },
    { rank: 8, label: 'Seq 8', title: 'Awakened Adepta', spirit: 130, resonance: '+10%', attireVisual: 'Engraved Shoulder Mantle & Spirit Piping', auraHint: 'Pathway Skills [Z/X] sharpen.' },
    { rank: 7, label: 'Seq 7', title: 'Arcane Practitioner', spirit: 155, resonance: '+15%', attireVisual: 'Emissive Lapel Sigils & Floating Cuffs', auraHint: 'Mid-tier Mastery unlocks.' },
    { rank: 6, label: 'Seq 6', title: 'Ascendant Artisan', spirit: 180, resonance: '+20%', attireVisual: 'Twin Shoulder Epaulets & Luminous Sash', auraHint: 'Stronger Spell-Weave synergy.' },
    { rank: 5, label: 'Seq 5', title: 'Half-Saint Vanguard', spirit: 205, resonance: '+25%', attireVisual: 'Single Astral Halo Ring & Glowing Hemline', auraHint: 'Peak Low/Mid Sequence cap.' },
    { rank: 4, label: 'Seq 4', title: 'Demigod Saint', spirit: 230, resonance: '+30%', attireVisual: 'Twin Orbiting Rings & Astral Motes', auraHint: 'Domain Expansion [C] surges.' },
    { rank: 3, label: 'Seq 3', title: 'High Sequence Saint', spirit: 255, resonance: '+35%', attireVisual: 'Triple Crown Halo & Radiant Cloak Trim', auraHint: 'Massive Stamina & Spirit sustain.' },
    { rank: 2, label: 'Seq 2', title: 'Angel of the Epoch', spirit: 280, resonance: '+40%', attireVisual: 'Winged Spectral Crest & Dual Orbit Rings', auraHint: 'Near-godhood combat velocity.' },
    { rank: 1, label: 'Seq 1', title: 'Archangel Herald', spirit: 305, resonance: '+45%', attireVisual: 'Sovereign Mantle & Dense Starfield Motes', auraHint: 'One step below True Apotheosis.' },
    { rank: 0, label: 'Seq 0', title: 'True Sovereign (Seq 0)', spirit: 330, resonance: '+50%', attireVisual: 'Full Celestial Crown, Astral Wings & Sovereign Aura', auraHint: 'Maximum Pathway Ascension & Constellation Mastery.' }
  ];

  const WEATHER_STATES = [
    { id: 'CLEAR', label: 'Clear Skies', isCrisis: false, windSpeed: '1.5 m/s', surface: 'Dry Terrain', effect: 'Calm Atmosphere · Standard Regen', biomes: 'Verdant Heartlands, Sunscorch Desert, Crimson Canyons' },
    { id: 'OVERCAST', label: 'Overcast Mist', isCrisis: false, windSpeed: '3.2 m/s', surface: 'Light Mist Dew', effect: 'Atmospheric Fog Veil (1.45x)', biomes: 'Ironspire Metropolis, Mirrorlake Marshes' },
    { id: 'RAIN', label: 'Ironfall Rain', isCrisis: false, windSpeed: '6.5 m/s', surface: 'Wet Specular Roads', effect: 'Wet Surfaces & Distant Lightning', biomes: 'Azure Coast & Sea, Whisperwoods' },
    { id: 'WIND_GALE', label: 'Highland Gale', isCrisis: false, windSpeed: '14.5 m/s', surface: 'Wind-Swept Dust', effect: 'Strong Crosswinds (Airborne Drift)', biomes: 'Skyreach Peaks, Crimson Canyons' },
    { id: 'SNOW', label: 'Frostfall Snow', isCrisis: false, windSpeed: '5.0 m/s', surface: 'Snow Accumulation', effect: 'Frost Chill (Mitigate w/ Torch [T] or Aura [H])', biomes: 'Frostpeak Tundra, Skyreach Peaks' },
    { id: 'BLOOD_TEMPEST', label: 'CRISIS: Blood Tempest', isCrisis: true, windSpeed: '17.0 m/s', surface: 'Rain-Slick Crimson', effect: 'Crisis Cataclysm · Crimson Lightning & Strong Crosswinds', biomes: 'Crimson Canyons, Azure Coast & Sea' },
    { id: 'ASH_BLIZZARD', label: 'CRISIS: Ash Blizzard', isCrisis: true, windSpeed: '13.5 m/s', surface: 'Frozen Cinder Crust', effect: 'Crisis Cataclysm · Heavy Frost Chill + Crosswinds', biomes: 'Obsidian Ashlands, Frostpeak Tundra' },
    { id: 'ASTRAL_MAELSTROM', label: 'CRISIS: Astral Maelstrom', isCrisis: true, windSpeed: '12.0 m/s', surface: 'Starlight Resonance', effect: 'Crisis Cataclysm · +15% Passive Spirit Regen Resonance', biomes: 'Starfall Plateau, Emerald Whisperwoods' }
  ];

  global.TAROS_DATA = {
    SKILL_BRANCHES,
    SKILL_NODES,
    SKILL_TAGS,
    BODY_TYPES,
    ASCENSION_SEQUENCES,
    WEATHER_STATES,
    SHARED_DROPS,
    CREATURES,
    PATHWAYS,
    RACES_LORE,
    LINUX_DISTROS,
    CONTROLS_MODES,
    COMMANDS
  };
})(window);
