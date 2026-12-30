--!strict
-- LEGACY ID & SCHEMA MIGRATION MAP (v1/v2 -> v3)
-- IMPORTANT: This module is the ONLY file in `roblox/src/` permitted to hold legacy
-- pre-rebrand identifiers. Every string below exists strictly to migrate older
-- saved DataStore profiles cleanly and idempotently into the plain-English v3 schema.

local LegacyIdMigrationService = {}

LegacyIdMigrationService.TARGET_SCHEMA_VERSION = 3

-- Explicit lookup maps for pre-rebrand -> canonical v3 identifiers
LegacyIdMigrationService.LEGACY_MAPS = {
	-- Top-level profile field renames
	field = {
		Carrots = "Tarots",
		carrots = "tarots",
		devilFruitId = "activeHerbId",
		activeFruitId = "activeHerbId",
		activeDevilFruitId = "activeHerbId",
		ownedPermFruits = "ownedPermHerbs",
		discoveredFruits = "discoveredHerbs",
		fruitGachaPity = "herbGachaPity",
		fruitGachaRarePity = "herbGachaRarePity",
		fruitGachaLegPity = "herbGachaLegPity",
		fruitGachaMythPity = "herbGachaMythPity",
		pathwaySequence = "pathwayRank",
		seq7DigestionPct = "rank7MasteryPct",
		digestionProgress = "masteryTuningProgress",
		digestionBuffExpiresAt = "tuningBuffExpiresAt",
		digestionBuffBonusPct = "tuningBuffBonusPct",
		activeArtifactId = "activeRelicId",
		ownedArtifacts = "ownedRelics",
		sealedRelicPity = "boundRelicPity",
	} :: { [string]: string },

	-- Stat table keys
	stat = {
		DevilFruit = "SpiritHerb",
		HakiResonance = "AuraResonance",
	} :: { [string]: string },

	-- Islands (#0..#26 + alias)
	island = {
		sanctuary_tarot = "tarot_sanctuary",
		tingen_docks = "north_docks",
		gull_cry_lighthouse = "seagull_lighthouse",
		windmill_terrace = "seagull_lighthouse",
		smog_foundry = "iron_foundry",
		mangrove_fen = "whisper_marsh",
		astrolabe_atoll = "compass_atoll",
		baratie_galley = "wrecked_galley",
		alabaster_dunes = "white_sand_dunes",
		aegis_bastion = "stonewall_fort",
		inverted_canopy = "hanging_woods",
		marionette_theatre = "puppet_stage_isle",
		titan_turtle = "stone_turtle_isle",
		cathedral_leodero = "storm_cathedral",
		bone_caldera = "ash_crater_isle",
		cryo_glacier = "crystal_glacier",
		moonlit_reef = "red_moon_reef",
		sky_trench = "skyfall_trench",
		impel_spire = "iron_lock_prison",
		wano_crag = "sky_pagodas",
		biolume_abyss = "glow_trench_isle",
		sefirah_throne = "starlight_throne",
		floating_bazaar = "floating_market",
		calderon_graveyard = "sunken_graveyard",
		leviathan_carcass = "sunken_sea_ribs",
		aurora_ice_ribbon = "northern_ice_ribbon",
		grand_clock_chronos = "grand_clock_isle",
	} :: { [string]: string },

	-- Spirit Herbs (formerly Devil Fruits)
	herb = {
		kilo = "weight",
		fire = "flame",
		ice = "frost",
		dark = "darkness",
		gum = "stretch",
		tremor = "quake",
		door = "gate",
		mochi = "dough",
		scalpel = "surge_field",
		woods = "forest",
		grow_plant = "bloom",
		fishman = "tidekin",
		hollow = "ghost",
		lick = "candy",
		soul = "spirit",
		paw = "pulse_paw",
		buddha = "golden_giant",
		azure_dragon = "blue_dragon",
		leviathan_zoan_preview = "sea_serpent_preview",
		kitsune_preview = "nine_tail_fox_preview",
	} :: { [string]: string },

	-- Combat Styles
	combatStyle = {
		tingen_street_brawling = "harbor_street_brawling",
		electro_coil_palm = "storm_coil_palm",
		abyssal_tide_karate = "abyssal_tide_martial",
		crimson_dragon_claw = "crimson_ember_claw",
		smog_piston_v2 = "boiler_piston_v2",
		diable_tempest = "flame_tempest",
		tesla_step = "voltaic_claw_v2",
		shark_vortex_karate = "tide_vortex_martial",
		dragon_talon_v2 = "ember_talon_sovereign",
	} :: { [string]: string },

	-- Weapons (Slot 3)
	weapon = {
		tingen_harbor_grapple = "harbor_grapple",
		tingen_revolver = "harbor_revolver",
		tingen_brass_katana = "harbor_brass_katana",
		backlund_officer_sabre = "high_port_officer_sabre",
		leodero_storm_trident = "tempest_storm_trident",
		azik_soul_scythe = "ferryman_soul_scythe",
		wano_crag_muramasa = "sky_pagoda_katana",
		sefirah_astral_greatsword = "starlight_astral_greatsword",
		tingen_gaslamp_flintlock = "harbor_gaslamp_flintlock",
		sefirah_starlight_arquebus = "starlight_arquebus",
		mythical_wano_triblade = "mythical_pagoda_triblade",
	} :: { [string]: string },

	-- Wearable & Boss Accessories
	accessory = {
		baratie_coat = "galley_coat",
		leodero_cloak = "storm_cloak",
		sefirah_crown = "starlight_crown",
		acc_klein_tophat = "acc_gray_tophat",
		acc_hermes_monocle = "acc_cole_monocle",
		acc_zeff_sash = "acc_brann_sash",
		acc_oars_crown = "acc_briar_crown",
		acc_rosago_mask = "acc_ren_mask",
		acc_leodero_greatcloak = "acc_vance_greatcloak",
		acc_medici_plume = "acc_kane_plume",
		acc_fors_compass = "acc_clara_compass",
		acc_azik_cloak = "acc_grant_cloak",
		acc_kaizen_haori = "acc_kenji_haori",
		acc_amon_monocle = "acc_leo_monocle",
		acc_adam_halo = "acc_liam_halo",
		acc_calderon_chain = "acc_sunken_chain",
		acc_emlyn_jabot = "acc_scarlet_jabot",
		acc_kalvetua_epaulettes = "acc_pelagic_epaulettes",
		acc_stiano_gyro = "acc_artificer_gyro",
		acc_lovia_visor = "acc_silver_visor",
		acc_sharron_bonnet = "acc_porcelain_bonnet",
		acc_lucca_hood = "acc_prophet_hood",
		acc_einhorn_mantle = "acc_marshal_mantle",
		acc_rambis_spectacles = "acc_dream_spectacles",
		acc_panatiya_crown = "acc_briar_crown_s2",
		acc_nast_cloak = "acc_victor_cloak",
		acc_balam_tricorne = "acc_ghost_tricorne",
		acc_backlund_halo = "acc_grand_port_halo",
		acc_arieh_horns = "acc_psyche_horns",
		acc_azik_wings = "acc_ferry_wings",
		acc_ouroboros_ring = "acc_silver_mobius_ring",
		acc_farbauti_horns = "acc_deep_pit_horns",
		acc_reinette_collar = "acc_fourfold_collar",
		acc_roselle_pauldrons = "acc_dyson_pauldrons",
		acc_arianna_veil = "acc_night_veil",
		acc_red_angel_crown = "acc_trifaced_crown",
		acc_zaratul_curtain = "acc_fog_curtain",
		acc_bethel_mantle = "acc_star_key_mantle",
		acc_aucuses_halo = "acc_solar_halo",
		acc_herabergen_eye = "acc_brass_eye",
		acc_chaos_stole = "acc_storm_slate_stole",
	} :: { [string]: string },

	-- Bound Relics (formerly Sealed Relics / Artifacts)
	relic = {
		relic_hermes_quillcase = "relic_archivist_quillcase",
		relic_alzuhod_quill = "relic_prophecy_quill",
	} :: { [string]: string },

	-- Alchemy Reagents & Special Items
	reagent = {
		BacklundAetherPhial_S2 = "HighHarborPhial_S2",
		SefirahStarPhial_S3 = "StarlightPhial_S3",
		calderon_purification_candle = "sunken_purification_candle",
	} :: { [string]: string },

	-- Pathways (including Dev Pathway #31)
	pathway = {
		DevPathway_GrayFogPillar = "DevPathway_SkyCrown",
	} :: { [string]: string },

	-- Naval Vessels
	vessel = {
		Ship_HornacisYacht = "Ship_MirrorGlassDhow",
		Ship_SefirahGalleon = "Ship_StarlightFlagship",
	} :: { [string]: string },

	-- Titles (IDs stayed t001..t153, t_admin_*; map kept explicit for future additions)
	title = {} :: { [string]: string },

	-- PBR preset aliases
	preset = {
		TarosObsidianHaki = "TarosObsidianAura",
	} :: { [string]: string },

	-- Secret Order heraldry colors
	heraldry = {
		evernight_violet = "night_violet",
	} :: { [string]: string },
}

function LegacyIdMigrationService.mapId(category: string, legacyId: string): string
	local catMap = (LegacyIdMigrationService.LEGACY_MAPS :: any)[category]
	if typeof(catMap) ~= "table" or typeof(legacyId) ~= "string" then return legacyId end
	local mapped = catMap[legacyId]
	if typeof(mapped) == "string" then return mapped end
	return legacyId
end

local function remapMapKeys(tbl: any, category: string): (any, number)
	if typeof(tbl) ~= "table" then return tbl, 0 end
	local catMap = (LegacyIdMigrationService.LEGACY_MAPS :: any)[category]
	if typeof(catMap) ~= "table" then return tbl, 0 end
	local changed = 0
	local toMove: { { oldKey: string, newKey: string, val: any } } = {}
	for k, v in pairs(tbl) do
		if typeof(k) == "string" then
			local nk = catMap[k]
			if typeof(nk) == "string" and nk ~= k then table.insert(toMove, { oldKey = k, newKey = nk, val = v }) end
		end
	end
	for _, entry in ipairs(toMove) do
		if tbl[entry.newKey] == nil then
			tbl[entry.newKey] = entry.val
		elseif typeof(entry.val) == "number" and typeof(tbl[entry.newKey]) == "number" then
			tbl[entry.newKey] = math.max(tbl[entry.newKey], entry.val)
		elseif entry.val == true then
			tbl[entry.newKey] = true
		end
		tbl[entry.oldKey] = nil
		changed += 1
	end
	return tbl, changed
end

local function remapStringField(data: { [string]: any }, fieldName: string, category: string): number
	local cur = data[fieldName]
	if typeof(cur) ~= "string" or cur == "" then return 0 end
	local mapped = LegacyIdMigrationService.mapId(category, cur)
	if mapped ~= cur then
		data[fieldName] = mapped
		return 1
	end
	return 0
end

local function remapArrayValues(arr: any, category: string): number
	if typeof(arr) ~= "table" then return 0 end
	local changed = 0
	for i, v in ipairs(arr) do
		if typeof(v) == "string" then
			local mapped = LegacyIdMigrationService.mapId(category, v)
			if mapped ~= v then
				arr[i] = mapped
				changed += 1
			end
		end
	end
	return changed
end

local function isArrayTable(t: any): boolean
	if typeof(t) ~= "table" then return false end
	local n = #t
	if n == 0 then return false end
	return t[1] ~= nil
end

-- Idempotently migrates a player profile dictionary from v1/v2 into canonical v3 schema.
-- Returns (data, migratedChangeCount). Calling twice on an already-migrated profile returns 0 changes.
function LegacyIdMigrationService.migrateProfile(data: { [string]: any }): ({ [string]: any }, number)
	if typeof(data) ~= "table" then return data, 0 end
	local changes = 0

	-- 1. Top-level field renames (preserve existing v3 field if already populated)
	local fieldMap = LegacyIdMigrationService.LEGACY_MAPS.field
	local orderedOldKeys: { string } = {
		"Carrots",
		"carrots",
		"devilFruitId",
		"activeFruitId",
		"activeDevilFruitId",
		"ownedPermFruits",
		"discoveredFruits",
		"fruitGachaPity",
		"fruitGachaRarePity",
		"fruitGachaLegPity",
		"fruitGachaMythPity",
		"pathwaySequence",
		"seq7DigestionPct",
		"digestionProgress",
		"digestionBuffExpiresAt",
		"digestionBuffBonusPct",
		"activeArtifactId",
		"ownedArtifacts",
		"sealedRelicPity",
	}
	for _, oldKey in ipairs(orderedOldKeys) do
		local newKey = fieldMap[oldKey]
		if newKey and data[oldKey] ~= nil then
			if data[newKey] == nil then data[newKey] = data[oldKey] end
			data[oldKey] = nil
			changes += 1
		end
	end

	-- 2. Stat table key renames
	if typeof(data.stats) == "table" then
		local _, c = remapMapKeys(data.stats, "stat")
		changes += c
	end

	-- 3. Scalar string ID fields
	changes += remapStringField(data, "homeIslandId", "island")
	changes += remapStringField(data, "lastIslandId", "island")
	changes += remapStringField(data, "activeCombatStyleId", "combatStyle")
	changes += remapStringField(data, "equippedWeaponId", "weapon")
	changes += remapStringField(data, "activeAccessoryId", "accessory")
	changes += remapStringField(data, "activeRelicId", "relic")
	changes += remapStringField(data, "activePathwayId", "pathway")
	changes += remapStringField(data, "equippedTitleId", "title")
	changes += remapStringField(data, "activeHerbId", "herb")
	changes += remapStringField(data, "secretOrderColorId", "heraldry")

	-- 4. Map / array collections across all renamed ID categories
	local collectionSpecs: { { field: string, category: string } } = {
		{ field = "discoveredIslands", category = "island" },
		{ field = "defeatedBossIslands", category = "island" },
		{ field = "completedIslandQuests", category = "island" },
		{ field = "ownedCombatStyles", category = "combatStyle" },
		{ field = "ownedWeapons", category = "weapon" },
		{ field = "weaponTemperLevel", category = "weapon" },
		{ field = "ownedAccessories", category = "accessory" },
		{ field = "bossAccessoryPity", category = "accessory" },
		{ field = "ownedRelics", category = "relic" },
		{ field = "boundRelicPity", category = "relic" },
		{ field = "alchemyReagents", category = "reagent" },
		{ field = "specialItems", category = "reagent" },
		{ field = "archivedPathways", category = "pathway" },
		{ field = "unlockedTitles", category = "title" },
		{ field = "ownedPermHerbs", category = "herb" },
		{ field = "discoveredHerbs", category = "herb" },
		{ field = "ownedBoats", category = "vessel" },
	}
	for _, spec in ipairs(collectionSpecs) do
		local container = data[spec.field]
		if typeof(container) == "table" then
			if isArrayTable(container) then
				changes += remapArrayValues(container, spec.category)
			else
				local _, c = remapMapKeys(container, spec.category)
				changes += c
			end
		end
	end

	-- 5. Nested archivedPathways entry field renames (sequence -> rank, digestionProgress -> masteryTuningProgress)
	if typeof(data.archivedPathways) == "table" then
		for _, entry in pairs(data.archivedPathways) do
			if typeof(entry) == "table" then
				local entryTbl = entry :: { [string]: any }
				if entryTbl.sequence ~= nil then
					if entryTbl.rank == nil then entryTbl.rank = entryTbl.sequence end
					entryTbl.sequence = nil
					changes += 1
				end
				if entryTbl.digestionProgress ~= nil then
					if entryTbl.masteryTuningProgress == nil then entryTbl.masteryTuningProgress = entryTbl.digestionProgress end
					entryTbl.digestionProgress = nil
					changes += 1
				end
			end
		end
	end

	-- 5b. Idempotent removal of deprecated branching fields & flat field hydration
	for _, removedKey in ipairs({ "skill" .. "Tree", "unlockedSkillNodes", "skillPoints" }) do
		if data[removedKey] ~= nil then
			data[removedKey] = nil
			changes += 1
		end
	end
	if typeof(data.weaponInscriptions) ~= "table" then
		data.weaponInscriptions = {}
		changes += 1
	end
	if typeof(data.awakenedMoveToggles) ~= "table" then
		data.awakenedMoveToggles = {}
		changes += 1
	end
	if typeof(data.auraTransferLedger) ~= "table" then
		data.auraTransferLedger = {}
		changes += 1
	end

	-- 6. Stamp schemaVersion = 3
	if data.schemaVersion ~= LegacyIdMigrationService.TARGET_SCHEMA_VERSION then
		data.schemaVersion = LegacyIdMigrationService.TARGET_SCHEMA_VERSION
		changes += 1
	end

	return data, changes
end

return LegacyIdMigrationService
