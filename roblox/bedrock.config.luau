--!strict
-- Bedrock multi-place Open Cloud topology for Legends of the Taros (3-Sea + Staging).
-- Auth strictly uses Open Cloud API keys via BEDROCK_API_KEY (never session cookies).

export type PlaceConfig = {
	key: string,
	displayName: string,
	projectFile: string,
	targetSeaId: number,
	placeIdEnv: string,
	placeId: number,
	maxPlayers: number,
	isStaging: boolean,
	allowAutoPublish: boolean,
}

export type DeveloperProductConfig = {
	key: string,
	displayName: string,
	category: string,
	productIdEnv: string,
	productId: number,
	robuxPrice: number,
	grantHandler: string,
}

export type BadgeConfig = {
	key: string,
	displayName: string,
	description: string,
	badgeIdEnv: string,
	badgeId: number,
	seaId: number,
}

export type BedrockConfig = {
	projectName: string,
	schemaVersion: number,
	auth: {
		mode: string,
		apiKeyEnv: string,
		allowSessionCookie: boolean,
	},
	universe: {
		universeIdEnv: string,
		universeId: number,
		stagingUniverseIdEnv: string,
		stagingUniverseId: number,
	},
	publishPolicy: {
		allowLivePublish: boolean,
		requireExplicitFlag: boolean,
		stagingPlaceKey: string,
	},
	places: { [string]: PlaceConfig },
	developerProducts: { DeveloperProductConfig },
	badges: { BadgeConfig },
}

local function readEnv(name: string): string
	-- Compatible with plain Luau CLI (no os.getenv) and Lune (@lune/process).
	local osAny = os :: any
	if type(osAny) == "table" and type(osAny.getenv) == "function" then
		local ok, val = pcall(osAny.getenv, name)
		if ok and type(val) == "string" then
			return val
		end
	end
	local reqAny = require :: any
	if type(reqAny) == "function" then
		local ok, proc = pcall(reqAny, "@lune/process")
		if ok and type(proc) == "table" and type(proc.env) == "table" then
			local v = proc.env[name]
			if type(v) == "string" then
				return v
			end
		end
	end
	return ""
end

local function readEnvPositiveInt(name: string): number
	local raw = readEnv(name)
	if raw == "" then
		return 0
	end
	local parsed = tonumber(raw)
	if parsed == nil or parsed ~= parsed or parsed <= 0 or parsed == math.huge then
		return 0
	end
	return math.floor(parsed)
end

local config: BedrockConfig = {
	projectName = "LegendsOfTheTaros",
	schemaVersion = 3,
	auth = {
		mode = "open_cloud_api_key",
		apiKeyEnv = "BEDROCK_API_KEY",
		allowSessionCookie = false,
	},
	universe = {
		universeIdEnv = "BEDROCK_UNIVERSE_ID",
		universeId = readEnvPositiveInt("BEDROCK_UNIVERSE_ID"),
		stagingUniverseIdEnv = "STAGING_UNIVERSE_ID",
		stagingUniverseId = readEnvPositiveInt("STAGING_UNIVERSE_ID"),
	},
	publishPolicy = {
		allowLivePublish = false,
		requireExplicitFlag = true,
		stagingPlaceKey = "Staging_DevSoak",
	},
	places = {
		Sea1_UnifiedHorizon = {
			key = "Sea1_UnifiedHorizon",
			displayName = "Sea 1: Unified Horizon",
			projectFile = "sea1.project.json",
			targetSeaId = 1,
			placeIdEnv = "SEA1_PLACE_ID",
			placeId = readEnvPositiveInt("SEA1_PLACE_ID"),
			maxPlayers = 20,
			isStaging = false,
			allowAutoPublish = false,
		},
		Sea2_FogArchipelago = {
			key = "Sea2_FogArchipelago",
			displayName = "Sea 2: Fog Archipelago",
			projectFile = "sea2.project.json",
			targetSeaId = 2,
			placeIdEnv = "SEA2_PLACE_ID",
			placeId = readEnvPositiveInt("SEA2_PLACE_ID"),
			maxPlayers = 20,
			isStaging = false,
			allowAutoPublish = false,
		},
		Sea3_AstralRim = {
			key = "Sea3_AstralRim",
			displayName = "Sea 3: Astral Rim",
			projectFile = "sea3.project.json",
			targetSeaId = 3,
			placeIdEnv = "SEA3_PLACE_ID",
			placeId = readEnvPositiveInt("SEA3_PLACE_ID"),
			maxPlayers = 20,
			isStaging = false,
			allowAutoPublish = false,
		},
		Staging_DevSoak = {
			key = "Staging_DevSoak",
			displayName = "Staging: Headless Dev Soak",
			projectFile = "dev.project.json",
			targetSeaId = 1,
			placeIdEnv = "STAGING_PLACE_ID",
			placeId = readEnvPositiveInt("STAGING_PLACE_ID"),
			maxPlayers = 10,
			isStaging = true,
			allowAutoPublish = true,
		},
	},
	-- ProcessReceipt catalog (matches EconomyAndShopService.setupProcessReceipt contract).
	developerProducts = {
		{
			key = "PermHerb_Common",
			displayName = "Permanent Spirit Herb (Common)",
			category = "PermanentHerb",
			productIdEnv = "DEV_PRODUCT_PERM_HERB_COMMON",
			productId = readEnvPositiveInt("DEV_PRODUCT_PERM_HERB_COMMON"),
			robuxPrice = 199,
			grantHandler = "ProcessReceipt",
		},
		{
			key = "PermHerb_Uncommon",
			displayName = "Permanent Spirit Herb (Uncommon)",
			category = "PermanentHerb",
			productIdEnv = "DEV_PRODUCT_PERM_HERB_UNCOMMON",
			productId = readEnvPositiveInt("DEV_PRODUCT_PERM_HERB_UNCOMMON"),
			robuxPrice = 499,
			grantHandler = "ProcessReceipt",
		},
		{
			key = "PermHerb_Rare",
			displayName = "Permanent Spirit Herb (Rare)",
			category = "PermanentHerb",
			productIdEnv = "DEV_PRODUCT_PERM_HERB_RARE",
			productId = readEnvPositiveInt("DEV_PRODUCT_PERM_HERB_RARE"),
			robuxPrice = 999,
			grantHandler = "ProcessReceipt",
		},
		{
			key = "PermHerb_Legendary",
			displayName = "Permanent Spirit Herb (Legendary)",
			category = "PermanentHerb",
			productIdEnv = "DEV_PRODUCT_PERM_HERB_LEGENDARY",
			productId = readEnvPositiveInt("DEV_PRODUCT_PERM_HERB_LEGENDARY"),
			robuxPrice = 1799,
			grantHandler = "ProcessReceipt",
		},
		{
			key = "PermHerb_Mythical",
			displayName = "Permanent Spirit Herb (Mythical)",
			category = "PermanentHerb",
			productIdEnv = "DEV_PRODUCT_PERM_HERB_MYTHICAL",
			productId = readEnvPositiveInt("DEV_PRODUCT_PERM_HERB_MYTHICAL"),
			robuxPrice = 2499,
			grantHandler = "ProcessReceipt",
		},
	},
	badges = {
		{
			key = "FirstDeparture",
			displayName = "First Departure",
			description = "Leave North Docks Harbor aboard your first vessel.",
			badgeIdEnv = "BADGE_FIRST_DEPARTURE",
			badgeId = readEnvPositiveInt("BADGE_FIRST_DEPARTURE"),
			seaId = 1,
		},
		{
			key = "Sea1HorizonCleared",
			displayName = "Sea 1 Horizon Cleared",
			description = "Reach Lv 1,850, Rank 7 Mastery 100%, and defeat the #20 Starlight Throne guardian.",
			badgeIdEnv = "BADGE_SEA1_CLEARED",
			badgeId = readEnvPositiveInt("BADGE_SEA1_CLEARED"),
			seaId = 1,
		},
		{
			key = "Sea2FogArchipelagoCleared",
			displayName = "Fog Archipelago Navigator",
			description = "Clear the Second Sea ascension seal and advance to Rank 4.",
			badgeIdEnv = "BADGE_SEA2_CLEARED",
			badgeId = readEnvPositiveInt("BADGE_SEA2_CLEARED"),
			seaId = 2,
		},
		{
			key = "Sea3AstralRimCleared",
			displayName = "Astral Rim Sovereign",
			description = "Conquer the Third Sea at Lv 4,650 and attain Rank 1 mastery.",
			badgeIdEnv = "BADGE_SEA3_CLEARED",
			badgeId = readEnvPositiveInt("BADGE_SEA3_CLEARED"),
			seaId = 3,
		},
		{
			key = "HonestMerchant",
			displayName = "Honest Merchant",
			description = "Complete a verified Safe-Zone Trading Table swap.",
			badgeIdEnv = "BADGE_HONEST_MERCHANT",
			badgeId = readEnvPositiveInt("BADGE_HONEST_MERCHANT"),
			seaId = 1,
		},
	},
}

return config
