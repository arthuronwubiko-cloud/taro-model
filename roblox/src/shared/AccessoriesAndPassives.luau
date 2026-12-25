--!strict
-- Blox Fruits & King Legacy Adapted Systems (Original Legends of the Taros Expression):
--   * #10 Wearable Boss-Drop Accessories (attach to avatar + passive stat buffs)
--   * #20 Rollable Combat Passives (rolled with Tarots at #0 Sanctuary)
--   * #21 Lineages / Races (V1 -> V2 -> V3, preserving player's own Roblox avatar)
--   * #22 Custom Busoshoku Aura Colors (Obsidian, Crimson, Winter Sky, Pure Gold, Tarot Violet, Emerald)
--   * #24 4-Hour Deterministic Fruit Trader Stock Rotation
--   * #49 Daily Login Streak & Playtime Milestone Rewards

export type AccessoryDef = {
	id: string,
	name: string,
	rarity: string,
	bossIsland: number,
	dropChance: number?,
	slot: "Head" | "Back" | "Neck",
	color: Color3,
	accentColor: Color3,
	speedBonus: number,
	damageBonus: number,
	energyBonus: number,
	hpBonus: number,
	desc: string,
}

export type PassiveDef = {
	id: string,
	name: string,
	rarity: string,
	color: Color3,
	desc: string,
	critBonus: number?,
	cdMult: number?,
	lifestealPct: number?,
	reflectPct: number?,
	dmgBonus: number?,
	swimBonus: number?,
	energyBonus: number?,
	drBonus: number?,
}

export type LineageDef = {
	id: string,
	name: string,
	color: Color3,
	v1Desc: string,
	v2Desc: string,
	v3Desc: string,
	v2Requirement: string,
	v3FullMoonTrial: string,
	speedMult: number,
	swimBonus: number,
	extraAirJumps: number,
	regenMult: number,
}

export type AuraColorDef = {
	id: string,
	name: string,
	color: Color3,
	tarotCost: number,
}

local AccessoriesAndPassives = {}

-- #10 Wearable Boss-Drop Accessories
AccessoriesAndPassives.ACCESSORIES = {
	fog_monocle = {
		id = "fog_monocle", name = "Fog-Seer Monocle", rarity = "Uncommon", bossIsland = 1, dropChance = 0.25,
		slot = "Head", color = Color3.fromRGB(224, 192, 92), accentColor = Color3.fromRGB(168, 224, 255),
		speedBonus = 0.06, damageBonus = 0.05, energyBonus = 80, hpBonus = 50,
		desc = "+6% Speed, +5% DMG, +80 Blue Energy, +50 HP (Dropped by Island #1 Boss).",
	},
	cinder_scarf = {
		id = "cinder_scarf", name = "Nomad Cinder Scarf", rarity = "Rare", bossIsland = 2, dropChance = 0.22,
		slot = "Neck", color = Color3.fromRGB(218, 72, 34), accentColor = Color3.fromRGB(255, 168, 62),
		speedBonus = 0.10, damageBonus = 0.08, energyBonus = 120, hpBonus = 120,
		desc = "+10% Speed, +8% DMG, +120 Energy, +120 HP.",
	},
	foundry_pauldrons = {
		id = "foundry_pauldrons", name = "Brass Savant Mantle", rarity = "Rare", bossIsland = 3, dropChance = 0.20,
		slot = "Back", color = Color3.fromRGB(196, 146, 56), accentColor = Color3.fromRGB(255, 212, 98),
		speedBonus = 0.05, damageBonus = 0.12, energyBonus = 180, hpBonus = 220,
		desc = "+12% DMG, +180 Energy, +220 HP.",
	},
	astrolabe_crest = {
		id = "astrolabe_crest", name = "Brass Astrolabe Crest", rarity = "Rare", bossIsland = 5, dropChance = 0.20,
		slot = "Head", color = Color3.fromRGB(204, 166, 62), accentColor = Color3.fromRGB(76, 201, 240),
		speedBonus = 0.08, damageBonus = 0.13, energyBonus = 220, hpBonus = 260,
		desc = "+8% Speed, +13% DMG, +220 Energy, +260 HP (Dropped by Island #5 Boss).",
	},
	baratie_coat = {
		id = "baratie_coat", name = "Gilded Buccaneer Coat", rarity = "Legendary", bossIsland = 6, dropChance = 0.18,
		slot = "Back", color = Color3.fromRGB(42, 34, 54), accentColor = Color3.fromRGB(255, 215, 0),
		speedBonus = 0.12, damageBonus = 0.14, energyBonus = 260, hpBonus = 320,
		desc = "+12% Speed, +14% DMG, +260 Energy, +320 HP.",
	},
	aegis_badge = {
		id = "aegis_badge", name = "Aegis Judicial Mantle", rarity = "Rare", bossIsland = 8, dropChance = 0.18,
		slot = "Back", color = Color3.fromRGB(29, 53, 87), accentColor = Color3.fromRGB(255, 183, 3),
		speedBonus = 0.11, damageBonus = 0.15, energyBonus = 310, hpBonus = 380,
		desc = "+11% Speed, +15% DMG, +310 Energy, +380 HP (Dropped by Island #8 Boss).",
	},
	conductor_collar = {
		id = "conductor_collar", name = "Quicksilver Marionette Collar", rarity = "Legendary", bossIsland = 10, dropChance = 0.15,
		slot = "Neck", color = Color3.fromRGB(178, 186, 198), accentColor = Color3.fromRGB(6, 214, 160),
		speedBonus = 0.14, damageBonus = 0.16, energyBonus = 350, hpBonus = 420,
		desc = "+14% Speed, +16% DMG, +350 Energy, +420 HP (Dropped by Island #10 Boss).",
	},
	leodero_cloak = {
		id = "leodero_cloak", name = "Leodero Storm Cloak", rarity = "Legendary", bossIsland = 12, dropChance = 0.15,
		slot = "Back", color = Color3.fromRGB(24, 54, 96), accentColor = Color3.fromRGB(72, 212, 255),
		speedBonus = 0.16, damageBonus = 0.18, energyBonus = 400, hpBonus = 480,
		desc = "+16% Speed, +18% DMG, +400 Energy, +480 HP.",
	},
	crimson_brooch = {
		id = "crimson_brooch", name = "Scarlet Moon Medallion", rarity = "Legendary", bossIsland = 15, dropChance = 0.12,
		slot = "Neck", color = Color3.fromRGB(155, 0, 0), accentColor = Color3.fromRGB(255, 10, 84),
		speedBonus = 0.18, damageBonus = 0.20, energyBonus = 520, hpBonus = 600,
		desc = "+18% Speed, +20% DMG, +520 Energy, +600 HP (Dropped by Island #15 Boss).",
	},
	emerald_haori = {
		id = "emerald_haori", name = "Silver-Dusk Scale Haori", rarity = "Legendary", bossIsland = 18, dropChance = 0.10,
		slot = "Back", color = Color3.fromRGB(45, 106, 79), accentColor = Color3.fromRGB(252, 191, 73),
		speedBonus = 0.20, damageBonus = 0.22, energyBonus = 640, hpBonus = 720,
		desc = "+20% Speed, +22% DMG, +640 Energy, +720 HP (Dropped by Island #18 Boss).",
	},
	sefirah_crown = {
		id = "sefirah_crown", name = "Sefirah Astral Crown", rarity = "Mythical", bossIsland = 20, dropChance = 0.04,
		slot = "Head", color = Color3.fromRGB(255, 212, 72), accentColor = Color3.fromRGB(212, 168, 255),
		speedBonus = 0.22, damageBonus = 0.24, energyBonus = 750, hpBonus = 850,
		desc = "+22% Speed, +24% DMG, +750 Energy, +850 HP (Apex Island #20 Drop).",
	},
}

AccessoriesAndPassives.ACCESSORY_ORDER = {
	"fog_monocle",
	"cinder_scarf",
	"foundry_pauldrons",
	"astrolabe_crest",
	"baratie_coat",
	"aegis_badge",
	"conductor_collar",
	"leodero_cloak",
	"crimson_brooch",
	"emerald_haori",
	"sefirah_crown",
}

-- #20 Rollable Combat Passives (King Legacy style — rolled with 100 Tarots at #0)
AccessoriesAndPassives.PASSIVES = {
	last_stand = {
		id = "last_stand", name = "Last Stand", rarity = "Rare", color = Color3.fromRGB(255, 82, 82),
		desc = "Below 20% HP: +28% all attack damage.",
		dmgBonus = 0.28, critBonus = 0.05, drBonus = 0.04,
	},
	swift = {
		id = "swift", name = "Swift", rarity = "Uncommon", color = Color3.fromRGB(98, 232, 255),
		desc = "After taking a hit: +35% move speed for 4s.",
		cdMult = 0.94, swimBonus = 6, energyBonus = 40,
	},
	reflect_strike = {
		id = "reflect_strike", name = "Reflect Strike", rarity = "Rare", color = Color3.fromRGB(255, 212, 92),
		desc = "Reflects 12% of incoming damage back to attackers.",
		reflectPct = 0.12, drBonus = 0.05,
	},
	nocturne = {
		id = "nocturne", name = "Nocturne", rarity = "Legendary", color = Color3.fromRGB(168, 102, 255),
		desc = "Dash (Q) grants +0.35s extra i-frames & bonus damage at Night.",
		dmgBonus = 0.10, critBonus = 0.06, cdMult = 0.92,
	},
	last_breath = {
		id = "last_breath", name = "Last Breath", rarity = "Mythical", color = Color3.fromRGB(255, 196, 72),
		desc = "Once per life: lethal blow revives you at 40% HP with a shockwave.",
		drBonus = 0.08, lifestealPct = 0.04, energyBonus = 80,
	},
	tempest = {
		id = "tempest", name = "Tempest", rarity = "Rare", color = Color3.fromRGB(72, 186, 255),
		desc = "M1 finishers trigger a mini lightning burst (+15% bonus DMG).",
		dmgBonus = 0.15, critBonus = 0.04, swimBonus = 4,
	},
	stylish_heal = {
		id = "stylish_heal", name = "Stylish Heal", rarity = "Uncommon", color = Color3.fromRGB(92, 238, 138),
		desc = "Below 50% HP: +100% passive HP & Energy regeneration.",
		lifestealPct = 0.05, energyBonus = 100,
	},
	blasting = {
		id = "blasting", name = "Blasting", rarity = "Legendary", color = Color3.fromRGB(255, 132, 48),
		desc = "Skills have a 25% chance to trigger a guard-breaking blast.",
		dmgBonus = 0.12, critBonus = 0.08, cdMult = 0.95,
	},
}

AccessoriesAndPassives.PASSIVE_ORDER = {
	"last_stand", "swift", "reflect_strike", "nocturne", "last_breath", "tempest", "stylish_heal", "blasting",
}

-- #21 Lineages / Races (V1 -> V2 -> V3 — keeps your own Roblox avatar!)
AccessoriesAndPassives.LINEAGES = {
	mortal_vanguard = {
		id = "mortal_vanguard", name = "Mortal Vanguard", color = Color3.fromRGB(224, 214, 198),
		v1Desc = "+5% all damage.", v2Desc = "+10% DMG & faster Flash-Step cooldown.", v3Desc = "Vanguard Surge: up to +25% DMG at low HP.",
		v2Requirement = "Lv 300+, 50,000 V|, defeat 3 named Island #6-#10 bosses (no raids).",
		v3FullMoonTrial = "Lv 850+ Full Moon: defeat 1 Player-Parity Boss without dying.",
		speedMult = 1.0, swimBonus = 0, extraAirJumps = 0, regenMult = 1.0,
	},
	tideborn = {
		id = "tideborn", name = "Tideborn", color = Color3.fromRGB(64, 196, 255),
		v1Desc = "+40% Swim speed.", v2Desc = "+75% Swim speed & reduced sea danger.", v3Desc = "Tidal Shell: +20% defense while wet or fighting.",
		v2Requirement = "Lv 300+, 50,000 V|, defeat 3 named Island #6-#10 bosses (no raids).",
		v3FullMoonTrial = "Lv 850+ Full Moon: sail or swim 800 studs in Sea Danger Lv 2+.",
		speedMult = 1.04, swimBonus = 12, extraAirJumps = 0, regenMult = 1.12,
	},
	galekin = {
		id = "galekin", name = "Galekin", color = Color3.fromRGB(112, 245, 168),
		v1Desc = "+14% Walk/Sprint speed.", v2Desc = "+22% Speed & cheaper Dash.", v3Desc = "Windstride: +30% speed burst & faster M1 cadence.",
		v2Requirement = "Lv 300+, 50,000 V|, defeat 3 named Island #6-#10 bosses (no raids).",
		v3FullMoonTrial = "Lv 850+ Full Moon: chain 5 Flash-Step/Air-Walk aerial combos.",
		speedMult = 1.16, swimBonus = 4, extraAirJumps = 1, regenMult = 1.05,
	},
	seraphic = {
		id = "seraphic", name = "Seraphic", color = Color3.fromRGB(255, 224, 118),
		v1Desc = "+2 Extra Air-Walk (Geppo) jumps.", v2Desc = "+3 Air-Walk jumps & +25% HP regen.", v3Desc = "Radiant Mend: +40% HP/Energy regen.",
		v2Requirement = "Lv 300+, 50,000 V|, defeat 3 named Island #6-#10 bosses (no raids).",
		v3FullMoonTrial = "Lv 850+ Full Moon: stay above 75% HP while defeating a Full Moon boss.",
		speedMult = 1.06, swimBonus = 2, extraAirJumps = 3, regenMult = 1.35,
	},
}

AccessoriesAndPassives.LINEAGE_ORDER = { "mortal_vanguard", "tideborn", "galekin", "seraphic" }

-- #22 Custom Busoshoku Aura Colors (J)
AccessoriesAndPassives.AURA_COLORS = {
	obsidian = { id = "obsidian", name = "Obsidian (Default)", color = Color3.fromRGB(36, 28, 56), tarotCost = 0 },
	crimson = { id = "crimson", name = "Crimson Sovereign", color = Color3.fromRGB(220, 32, 54), tarotCost = 200 },
	winter_sky = { id = "winter_sky", name = "Winter Sky", color = Color3.fromRGB(98, 212, 255), tarotCost = 200 },
	pure_gold = { id = "pure_gold", name = "Pure Gold", color = Color3.fromRGB(255, 212, 62), tarotCost = 350 },
	tarot_violet = { id = "tarot_violet", name = "Tarot Violet", color = Color3.fromRGB(178, 86, 255), tarotCost = 350 },
	emerald = { id = "emerald", name = "Emerald Gale", color = Color3.fromRGB(58, 232, 138), tarotCost = 250 },
}

AccessoriesAndPassives.AURA_COLOR_ORDER = { "obsidian", "crimson", "winter_sky", "pure_gold", "tarot_violet", "emerald" }

-- #24 Deterministic 4-Hour Rotating Fruit Stock (same across all servers!)
function AccessoriesAndPassives.getRotatingFruitStock(serverTimeNow: number, allFruitIds: { string }): ({ string }, number)
	local windowSec = 4 * 3600 -- 4 hours
	local windowIdx = math.floor(serverTimeNow / windowSec)
	local remaining = windowSec - (serverTimeNow % windowSec)
	local stock: { string } = {}
	local used: { [string]: boolean } = {}
	local n = #allFruitIds
	if n == 0 then return stock, remaining end
	local seed = windowIdx * 7919 + 104729
	for i = 1, math.min(8, n) do
		seed = (seed * 1103515245 + 12345) % 2147483648
		local idx = (seed % n) + 1
		local fid = allFruitIds[idx]
		if not used[fid] then
			used[fid] = true
			table.insert(stock, fid)
		end
	end
	return stock, math.floor(remaining)
end

-- #49 Daily Login Streak Rewards (7-day cycle)
AccessoriesAndPassives.DAILY_REWARDS = {
	{ day = 1, verits = 5000, tarots = 50, boostMin = 0, label = "Day 1: 5,000 V| + 50 Tarots" },
	{ day = 2, verits = 12000, tarots = 75, boostMin = 10, label = "Day 2: 12,000 V| + 75 Tarots + 10m 2x EXP" },
	{ day = 3, verits = 25000, tarots = 100, boostMin = 15, label = "Day 3: 25,000 V| + 100 Tarots + 15m 2x EXP" },
	{ day = 4, verits = 40000, tarots = 150, boostMin = 15, label = "Day 4: 40,000 V| + 150 Tarots + 15m 2x EXP" },
	{ day = 5, verits = 65000, tarots = 200, boostMin = 20, label = "Day 5: 65,000 V| + 200 Tarots + 20m 2x EXP" },
	{ day = 6, verits = 100000, tarots = 300, boostMin = 25, label = "Day 6: 100,000 V| + 300 Tarots + 25m 2x EXP" },
	{ day = 7, verits = 250000, tarots = 500, boostMin = 30, label = "Day 7: 250,000 V| + 500 Tarots + 30m 2x EXP" },
}

function AccessoriesAndPassives.getAccessory(id: string?): AccessoryDef?
	if not id then return nil end
	return AccessoriesAndPassives.ACCESSORIES[id]
end

function AccessoriesAndPassives.getPassive(id: string?): PassiveDef?
	if not id then return nil end
	return AccessoriesAndPassives.PASSIVES[id]
end

function AccessoriesAndPassives.getLineage(id: string?): LineageDef
	if id and AccessoriesAndPassives.LINEAGES[id] then
		return AccessoriesAndPassives.LINEAGES[id]
	end
	return AccessoriesAndPassives.LINEAGES.mortal_vanguard
end

function AccessoriesAndPassives.getAuraColor(id: string?): AuraColorDef
	if id and AccessoriesAndPassives.AURA_COLORS[id] then
		return AccessoriesAndPassives.AURA_COLORS[id]
	end
	return AccessoriesAndPassives.AURA_COLORS.obsidian
end

return AccessoriesAndPassives
