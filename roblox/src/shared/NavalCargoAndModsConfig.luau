--!strict
-- Naval Cargo Crates, Compass Riddle Treasure Scrolls & Modular Ship Schematics
-- Leaf module (zero internal requires). Plain-English naming, matte RGB <= 217.

export type CargoCrateDef = {
	id: string,
	displayName: string,
	buyPriceVerits: number,
	minHopMult: number,
	maxHopMult: number,
	bonusTarotsBase: number,
	bonusTarotsPerHop: number,
	maxIntactHp: number,
	riskRating: "Low" | "Medium" | "High" | "Extreme",
	description: string,
	colorRgb: { r: number, g: number, b: number },
	trimRgb: { r: number, g: number, b: number },
}

export type RiddleReward = {
	verits: number,
	tarots: number,
	phialCount: number,
	schematicChance: number,
	preferredModId: string?,
}

export type RiddleScrollDef = {
	id: string,
	islandId: string,
	islandName: string,
	title: string,
	riddleText: string,
	hint: string,
	offsetX: number,
	offsetY: number,
	offsetZ: number,
	reward: RiddleReward,
}

export type ShipModSlot = "prow" | "sails" | "lantern"

export type ShipModDef = {
	modId: string,
	slot: ShipModSlot,
	displayName: string,
	costVerits: number,
	costTarots: number,
	salvageChance: number,
	description: string,
	statDelta: { [string]: number },
}

export type WreckageLootTier = {
	weatherCellId: string,
	veritsMin: number,
	veritsMax: number,
	tarotsMin: number,
	tarotsMax: number,
	phialCount: number,
	schematicChance: number,
}

local NavalCargoAndModsConfig = {}

NavalCargoAndModsConfig.MIN_CARGO_HOPS = 2
NavalCargoAndModsConfig.MAX_BONUS_HOPS = 4
NavalCargoAndModsConfig.MIN_PAYOUT_MULT = 2.2
NavalCargoAndModsConfig.MAX_PAYOUT_MULT = 3.0
NavalCargoAndModsConfig.RIDDLE_DIG_RADIUS_STUDS = 28

NavalCargoAndModsConfig.CARGO_CRATE_ORDER = {
	"StandardCrate",
	"ClockworkContraband",
	"AlchemicalCask",
	"SealedTarotTrunk",
}

NavalCargoAndModsConfig.CARGO_CRATES = {
	StandardCrate = {
		id = "StandardCrate",
		displayName = "Standard Harbor Crate",
		buyPriceVerits = 250,
		minHopMult = 2.2,
		maxHopMult = 2.6,
		bonusTarotsBase = 5,
		bonusTarotsPerHop = 3,
		maxIntactHp = 120,
		riskRating = "Low",
		description = "Riveted pine manifest of rope, lamp oil, and salted provisions.",
		colorRgb = { r = 132, g = 96, b = 58 },
		trimRgb = { r = 158, g = 128, b = 68 },
	} :: CargoCrateDef,
	ClockworkContraband = {
		id = "ClockworkContraband",
		displayName = "Clockwork Contraband",
		buyPriceVerits = 650,
		minHopMult = 2.35,
		maxHopMult = 2.85,
		bonusTarotsBase = 12,
		bonusTarotsPerHop = 5,
		maxIntactHp = 100,
		riskRating = "Medium",
		description = "Unstamped brass escapements and harbor sextants packed in felt.",
		colorRgb = { r = 92, g = 74, b = 58 },
		trimRgb = { r = 182, g = 142, b = 66 },
	} :: CargoCrateDef,
	AlchemicalCask = {
		id = "AlchemicalCask",
		displayName = "Alchemical Cask",
		buyPriceVerits = 1200,
		minHopMult = 2.45,
		maxHopMult = 2.95,
		bonusTarotsBase = 20,
		bonusTarotsPerHop = 8,
		maxIntactHp = 85,
		riskRating = "High",
		description = "Double-hooped reagent barrel sealed against salt spray and rough swells.",
		colorRgb = { r = 64, g = 102, b = 96 },
		trimRgb = { r = 166, g = 138, b = 78 },
	} :: CargoCrateDef,
	SealedTarotTrunk = {
		id = "SealedTarotTrunk",
		displayName = "Sealed Tarot Trunk",
		buyPriceVerits = 2400,
		minHopMult = 2.5,
		maxHopMult = 3.0,
		bonusTarotsBase = 35,
		bonusTarotsPerHop = 12,
		maxIntactHp = 75,
		riskRating = "Extreme",
		description = "Wax-locked velvet chest carrying high-value dockyard charter seals.",
		colorRgb = { r = 74, g = 46, b = 54 },
		trimRgb = { r = 208, g = 168, b = 74 },
	} :: CargoCrateDef,
}

NavalCargoAndModsConfig.CARGO_BROKER_ISLAND_IDS = {
	tarot_sanctuary = true,
	north_docks = true,
	seagull_lighthouse = true,
	iron_foundry = true,
	wrecked_galley = true,
	storm_cathedral = true,
	starlight_throne = true,
}

-- Canonical First Sea route indices (mirrors IslandCoordinateAtlas indices for leaf math)
NavalCargoAndModsConfig.CANONICAL_ISLAND_INDICES = {
	tarot_sanctuary = 0,
	north_docks = 1,
	seagull_lighthouse = 2,
	iron_foundry = 3,
	whisper_marsh = 4,
	compass_atoll = 5,
	wrecked_galley = 6,
	white_sand_dunes = 7,
	stonewall_fort = 8,
	hanging_woods = 9,
	puppet_stage_isle = 10,
	stone_turtle_isle = 11,
	storm_cathedral = 12,
	ash_crater_isle = 13,
	crystal_glacier = 14,
	red_moon_reef = 15,
	skyfall_trench = 16,
	iron_lock_prison = 17,
	sky_pagodas = 18,
	glow_trench_isle = 19,
	starlight_throne = 20,
}

-- 12 Plain-English Compass Riddle Treasure Scrolls (all strings <= 118 chars for ProfileSchema)
NavalCargoAndModsConfig.RIDDLE_SCROLLS = {
	{
		id = "riddle_01_north_docks",
		islandId = "north_docks",
		islandName = "North Docks",
		title = "Timber Ledger of the First Pier",
		riddleText = "Where starter lanterns meet the north tide, pace east of the mooring bollard to dry planks.",
		hint = "East edge of North Docks, inside the harbor wall.",
		offsetX = 48,
		offsetY = 6,
		offsetZ = -32,
		reward = {
			verits = 550,
			tarots = 18,
			phialCount = 1,
			schematicChance = 0.08,
			preferredModId = "BrassLanternTint",
		},
	} :: RiddleScrollDef,
	{
		id = "riddle_02_seagull_lighthouse",
		islandId = "seagull_lighthouse",
		islandName = "Seagull Lighthouse",
		title = "Glass Lens Bearing",
		riddleText = "Beneath the gull roost where the brass beam turns, dig where evening shadow cools the grass.",
		hint = "Northwest bluff below the Lighthouse courtyard.",
		offsetX = -42,
		offsetY = 8,
		offsetZ = 44,
		reward = {
			verits = 700,
			tarots = 22,
			phialCount = 1,
			schematicChance = 0.10,
			preferredModId = "BrassLanternTint",
		},
	} :: RiddleScrollDef,
	{
		id = "riddle_03_iron_foundry",
		islandId = "iron_foundry",
		islandName = "Iron Foundry",
		title = "Ash & Quench Cache",
		riddleText = "Two smokestacks breathe above the iron yard; count south of the quench trough by the coal bin.",
		hint = "Southeast stone apron behind the main forge stacks.",
		offsetX = 36,
		offsetY = 6,
		offsetZ = 52,
		reward = {
			verits = 850,
			tarots = 26,
			phialCount = 2,
			schematicChance = 0.12,
			preferredModId = "ArmoredRamProw",
		},
	} :: RiddleScrollDef,
	{
		id = "riddle_04_whisper_marsh",
		islandId = "whisper_marsh",
		islandName = "Whisper Marsh",
		title = "Reed-Walker's Stash",
		riddleText = "Past the damp walkway where fog gathers low, a dry mound rises west beside old pilings.",
		hint = "West bank hummock near the marsh border.",
		offsetX = -56,
		offsetY = 4,
		offsetZ = -28,
		reward = {
			verits = 950,
			tarots = 30,
			phialCount = 2,
			schematicChance = 0.11,
			preferredModId = "StormWeaveSails",
		},
	} :: RiddleScrollDef,
	{
		id = "riddle_05_compass_atoll",
		islandId = "compass_atoll",
		islandName = "Compass Atoll",
		title = "True North Marker",
		riddleText = "Follow the cracked stone dial toward midday light until coral sand turns to pale limestone.",
		hint = "Inner northern rim of Compass Atoll ring.",
		offsetX = 18,
		offsetY = 6,
		offsetZ = -62,
		reward = {
			verits = 1100,
			tarots = 34,
			phialCount = 2,
			schematicChance = 0.12,
			preferredModId = "BrassLanternTint",
		},
	} :: RiddleScrollDef,
	{
		id = "riddle_06_wrecked_galley",
		islandId = "wrecked_galley",
		islandName = "Wrecked Galley",
		title = "Broken Keel Strongbox",
		riddleText = "Where a split oak hull leans against dry shingle, step aft past the cook's spice barrel.",
		hint = "Stern-side cove behind the stranded galley ribs.",
		offsetX = -38,
		offsetY = 6,
		offsetZ = 48,
		reward = {
			verits = 1250,
			tarots = 38,
			phialCount = 2,
			schematicChance = 0.14,
			preferredModId = "ArmoredRamProw",
		},
	} :: RiddleScrollDef,
	{
		id = "riddle_07_white_sand_dunes",
		islandId = "white_sand_dunes",
		islandName = "White Sand Dunes",
		title = "Sun-Bleached Drift Box",
		riddleText = "Where wind combs pale ridges beneath a lone arch, dig at the shaded elbow facing the harbor.",
		hint = "Eastern leeward dune shelf before the cavern rim.",
		offsetX = 64,
		offsetY = 10,
		offsetZ = 24,
		reward = {
			verits = 1400,
			tarots = 42,
			phialCount = 2,
			schematicChance = 0.14,
			preferredModId = "StormWeaveSails",
		},
	} :: RiddleScrollDef,
	{
		id = "riddle_08_stonewall_fort",
		islandId = "stonewall_fort",
		islandName = "Stonewall Fort",
		title = "Quartermaster's Footlocker",
		riddleText = "Along the heavy bastion where brass cannons rest, search north beneath the broken parapet.",
		hint = "Inner northern wall recess inside Stonewall Fort.",
		offsetX = -26,
		offsetY = 10,
		offsetZ = -60,
		reward = {
			verits = 1550,
			tarots = 46,
			phialCount = 3,
			schematicChance = 0.15,
			preferredModId = "ArmoredRamProw",
		},
	} :: RiddleScrollDef,
	{
		id = "riddle_09_hanging_woods",
		islandId = "hanging_woods",
		islandName = "Hanging Woods",
		title = "Root-Bound Brass Tin",
		riddleText = "Beneath high boughs that blot out noon sun, pry loose the mossy slab south of the wide trunk.",
		hint = "South canopy terrace along the hanging trail.",
		offsetX = 28,
		offsetY = 12,
		offsetZ = 58,
		reward = {
			verits = 1750,
			tarots = 52,
			phialCount = 3,
			schematicChance = 0.15,
			preferredModId = "StormWeaveSails",
		},
	} :: RiddleScrollDef,
	{
		id = "riddle_10_storm_cathedral",
		islandId = "storm_cathedral",
		islandName = "Storm Cathedral",
		title = "Bell-Tower Reliquary",
		riddleText = "Where thunder rings off iron arches, step west of the rain cistern under the leaning pillar.",
		hint = "West nave flagstone outside the central steps.",
		offsetX = -62,
		offsetY = 12,
		offsetZ = 20,
		reward = {
			verits = 1950,
			tarots = 58,
			phialCount = 3,
			schematicChance = 0.16,
			preferredModId = "StormWeaveSails",
		},
	} :: RiddleScrollDef,
	{
		id = "riddle_11_crystal_glacier",
		islandId = "crystal_glacier",
		islandName = "Crystal Glacier",
		title = "Frost-Sealed Survey Chest",
		riddleText = "Behind the blue ice shelf that faces morning sky, thaw the dark gravel beside the cairn.",
		hint = "Northeast glacier ridge above the frozen landing.",
		offsetX = 50,
		offsetY = 10,
		offsetZ = -50,
		reward = {
			verits = 2200,
			tarots = 66,
			phialCount = 4,
			schematicChance = 0.18,
			preferredModId = "BrassLanternTint",
		},
	} :: RiddleScrollDef,
	{
		id = "riddle_12_sky_pagodas",
		islandId = "sky_pagodas",
		islandName = "Sky Pagodas",
		title = "Blossom Ridge Charter Box",
		riddleText = "Climb where wooden eaves frame the open sea; dig east of the bell post before the cascade.",
		hint = "Upper eastern pagoda garden overlooking the drop.",
		offsetX = 68,
		offsetY = 14,
		offsetZ = -34,
		reward = {
			verits = 2500,
			tarots = 75,
			phialCount = 4,
			schematicChance = 0.20,
			preferredModId = "ArmoredRamProw",
		},
	} :: RiddleScrollDef,
}

-- 3 Modular Ship Schematic Slots matching ProceduralShipBuilder.MOD_SLOTS
NavalCargoAndModsConfig.MOD_SLOTS = {
	prow = true,
	sails = true,
	lantern = true,
}

NavalCargoAndModsConfig.SHIP_MOD_ORDER = {
	"ArmoredRamProw",
	"StormWeaveSails",
	"BrassLanternTint",
}

NavalCargoAndModsConfig.SHIP_MODS = {
	ArmoredRamProw = {
		modId = "ArmoredRamProw",
		slot = "prow",
		displayName = "Armored Ram Prow",
		costVerits = 1800,
		costTarots = 60,
		salvageChance = 0.08,
		description = "Riveted bronze-iron bow wedge reinforced for aggressive ramming runs.",
		statDelta = {
			ramDamageMult = 1.35,
			hullHpBonusPct = 0.08,
		},
	} :: ShipModDef,
	StormWeaveSails = {
		modId = "StormWeaveSails",
		slot = "sails",
		displayName = "Storm-Weave Sails",
		costVerits = 2200,
		costTarots = 80,
		salvageChance = 0.07,
		description = "Taut chevron-battened dark teal canvas built to cut cleanly through crosswinds.",
		statDelta = {
			stormSpeedBonus = 0.14,
			crosswindDragMult = 0.72,
		},
	} :: ShipModDef,
	BrassLanternTint = {
		modId = "BrassLanternTint",
		slot = "lantern",
		displayName = "Brass Lantern Tint",
		costVerits = 1200,
		costTarots = 40,
		salvageChance = 0.10,
		description = "Warm-amber and verdigris matte rail lanterns that push back dense sea fog.",
		statDelta = {
			fogVisibilityBonus = 0.25,
			hazardDetectRange = 45,
		},
	} :: ShipModDef,
}

NavalCargoAndModsConfig.WRECKAGE_LOOT_TIERS = {
	SaltFogVeil = {
		weatherCellId = "SaltFogVeil",
		veritsMin = 160,
		veritsMax = 300,
		tarotsMin = 6,
		tarotsMax = 14,
		phialCount = 1,
		schematicChance = 0.08,
	} :: WreckageLootTier,
	StormChoirTempest = {
		weatherCellId = "StormChoirTempest",
		veritsMin = 280,
		veritsMax = 520,
		tarotsMin = 12,
		tarotsMax = 24,
		phialCount = 2,
		schematicChance = 0.15,
	} :: WreckageLootTier,
	Default = {
		weatherCellId = "Calm",
		veritsMin = 120,
		veritsMax = 220,
		tarotsMin = 4,
		tarotsMax = 10,
		phialCount = 1,
		schematicChance = 0.05,
	} :: WreckageLootTier,
}

function NavalCargoAndModsConfig.getCargoCrate(crateId: string): CargoCrateDef? return NavalCargoAndModsConfig.CARGO_CRATES[crateId] end

function NavalCargoAndModsConfig.computeIslandHopDistance(originId: string, destId: string, originIndex: number?, destIndex: number?): number
	if originId == destId then return 0 end
	local a = originIndex or NavalCargoAndModsConfig.CANONICAL_ISLAND_INDICES[originId]
	local b = destIndex or NavalCargoAndModsConfig.CANONICAL_ISLAND_INDICES[destId]
	if a ~= nil and b ~= nil then return math.abs(math.floor(b) - math.floor(a)) end
	return 1
end

function NavalCargoAndModsConfig.computeCargoPayout(crateId: string, hops: number, intactRatio: number?): (number, number, number)
	local crate: CargoCrateDef? = NavalCargoAndModsConfig.CARGO_CRATES[crateId]
	if not crate then return 0, 0, 0 end
	local safeHops = math.floor(hops)
	if safeHops < NavalCargoAndModsConfig.MIN_CARGO_HOPS then return 0, 0, 0 end
	local clampedHops = math.clamp(safeHops, NavalCargoAndModsConfig.MIN_CARGO_HOPS, NavalCargoAndModsConfig.MAX_BONUS_HOPS)
	local alpha = (clampedHops - NavalCargoAndModsConfig.MIN_CARGO_HOPS) / math.max(1, NavalCargoAndModsConfig.MAX_BONUS_HOPS - NavalCargoAndModsConfig.MIN_CARGO_HOPS)
	local rawMult = crate.minHopMult + (crate.maxHopMult - crate.minHopMult) * alpha
	local mult = math.clamp(rawMult, NavalCargoAndModsConfig.MIN_PAYOUT_MULT, NavalCargoAndModsConfig.MAX_PAYOUT_MULT)

	local healthFactor = 1.0
	if intactRatio ~= nil then
		local clampedRatio = math.clamp(intactRatio, 0, 1)
		healthFactor = 0.5 + 0.5 * clampedRatio
	end

	local verits = math.floor(crate.buyPriceVerits * mult * healthFactor + 0.5)
	local tarots = math.floor((crate.bonusTarotsBase + crate.bonusTarotsPerHop * clampedHops) * healthFactor + 0.5)
	return verits, tarots, mult
end

function NavalCargoAndModsConfig.getRiddleById(riddleId: string): RiddleScrollDef?
	for _, r in ipairs(NavalCargoAndModsConfig.RIDDLE_SCROLLS) do
		if r.id == riddleId then return r end
	end
	return nil
end

function NavalCargoAndModsConfig.getRiddleCount(): number return #NavalCargoAndModsConfig.RIDDLE_SCROLLS end

function NavalCargoAndModsConfig.getShipMod(modId: string): ShipModDef? return NavalCargoAndModsConfig.SHIP_MODS[modId] end

function NavalCargoAndModsConfig.getModsForSlot(slot: string): { ShipModDef }
	local out: { ShipModDef } = {}
	for _, id in ipairs(NavalCargoAndModsConfig.SHIP_MOD_ORDER) do
		local def = NavalCargoAndModsConfig.SHIP_MODS[id]
		if def and def.slot == slot then table.insert(out, def) end
	end
	return out
end

function NavalCargoAndModsConfig.isValidSlotAndMod(slot: string, modId: string): boolean
	if not NavalCargoAndModsConfig.MOD_SLOTS[slot] then return false end
	local def = NavalCargoAndModsConfig.SHIP_MODS[modId]
	return def ~= nil and def.slot == slot
end

function NavalCargoAndModsConfig.getWreckageLootTier(weatherCellId: string?): WreckageLootTier
	if weatherCellId and NavalCargoAndModsConfig.WRECKAGE_LOOT_TIERS[weatherCellId] then return NavalCargoAndModsConfig.WRECKAGE_LOOT_TIERS[weatherCellId] end
	return NavalCargoAndModsConfig.WRECKAGE_LOOT_TIERS.Default
end

return NavalCargoAndModsConfig
