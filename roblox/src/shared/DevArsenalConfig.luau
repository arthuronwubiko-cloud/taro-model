--!strict
-- Developer-Exclusive Arsenal Configuration (Leaf module: zero internal requires).
-- NEVER merge SHINMEI_FRUIT_DEF or GRAY_FOG_PATHWAY_DEF into DevilFruitRegistry or PathwayRegistry public pools.

export type DevFlags = {
	m1OneShot: boolean,
	zeroCooldown: boolean,
	simulatePlayerCooldowns: boolean,
	infiniteEnergy: boolean,
	seq0Suppression: boolean,
	flightPhase: boolean,
	flightSpeed: number,
}

local DevArsenalConfig = {}

DevArsenalConfig.SHINMEI_FRUIT_ID = "DevFruit_Shinmei"
DevArsenalConfig.GRAY_FOG_PATHWAY_ID = "DevPathway_GrayFogPillar"
DevArsenalConfig.SHINMEI_TITLE_ID = "t_admin_shinmei"

DevArsenalConfig.TRUE_STUN_DURATION_SEC = 30.0
DevArsenalConfig.KICK_WITNESS_DELAY_SEC = 0.45
DevArsenalConfig.SEQ0_PASSIVE_MULT = 2.0

DevArsenalConfig.ERASURE_RANGE = 320
DevArsenalConfig.ERASURE_HOLD_RADIUS = 65
DevArsenalConfig.DECREE_HOLD_RADIUS = 80
DevArsenalConfig.STASIS_RANGE = 260
DevArsenalConfig.STASIS_AOE_RADIUS = 35
DevArsenalConfig.BANISHMENT_RANGE = 280
DevArsenalConfig.HORIZON_PURGE_RADIUS = 250
DevArsenalConfig.CHRONOS_DOME_RADIUS = 350
DevArsenalConfig.CHRONOS_DOME_DURATION = 15.0
DevArsenalConfig.RESTORATION_RADIUS = 120
DevArsenalConfig.CATHEDRAL_CANOPY_RADIUS = 180

DevArsenalConfig.FLIGHT_SPEED_MIN = 250
DevArsenalConfig.FLIGHT_SPEED_DEFAULT = 340
DevArsenalConfig.FLIGHT_SPEED_MAX = 600

DevArsenalConfig.SHINMEI_FRUIT_DEF = {
	id = DevArsenalConfig.SHINMEI_FRUIT_ID,
	name = "Shinmei Fruit",
	rarity = "Developer Divine Mandate",
	developerOnly = true,
	seawaterImmune = true,
	mobility = "Flight",
	primaryColor = Color3.fromRGB(217, 206, 174),
	accentColor = Color3.fromRGB(178, 56, 118),
	pbr = {
		metalness = 0.94,
		roughness = 0.14,
		emissiveStrength = 22,
	},
	moves = {
		m1 = "Shinmei Mandate Slashes",
		z = "Shinmei: Absolute Erasure",
		x = "Shinmei: Thirty-Second Stasis",
		c = "Shinmei: Divine Banishment",
		v = "Shinmei: Horizon Purge",
		f = "Shinmei: Celestial Flight",
		g = "Shinmei: Chronos Freeze Dome",
	},
}

DevArsenalConfig.GRAY_FOG_PATHWAY_DEF = {
	id = DevArsenalConfig.GRAY_FOG_PATHWAY_ID,
	number = 31,
	name = "Pillar of the Gray Fog",
	developerOnly = true,
	sequence = 0,
	mastery = 600,
	hex = { "#D9CEAE", "#8F7BA8" },
	primaryColor = Color3.fromRGB(217, 206, 174),
	accentColor = Color3.fromRGB(143, 123, 168),
	passive = "Sequence 0 True Deity — 2.00x Passive/M1 scaling & Decree of the Pillar.",
	m1Mod = {
		name = "Decree of the Pillar",
		desc = "Silver-gray fog & starlight coating (+100% posture-break or toggleable instant-execute M1s).",
	},
	moves = {
		Z = "Decree of Termination",
		X = "Concealment Tarot Seal",
		C = "Sefirah Rift Eviction",
		V = "Pillar's Restoration",
		F = "Historical Void Step",
		G = "Throne Above the Gray Fog",
	},
}

function DevArsenalConfig.isDeveloperFruit(id: string?): boolean
	return id == DevArsenalConfig.SHINMEI_FRUIT_ID
end

function DevArsenalConfig.isDeveloperPathway(id: string?): boolean
	return id == DevArsenalConfig.GRAY_FOG_PATHWAY_ID
end

function DevArsenalConfig.isDeveloperId(id: string?): boolean
	return id == DevArsenalConfig.SHINMEI_FRUIT_ID or id == DevArsenalConfig.GRAY_FOG_PATHWAY_ID
end

function DevArsenalConfig.createDefaultDevFlags(): DevFlags
	return {
		m1OneShot = false,
		zeroCooldown = true,
		simulatePlayerCooldowns = false,
		infiniteEnergy = false,
		seq0Suppression = false,
		flightPhase = false,
		flightSpeed = DevArsenalConfig.FLIGHT_SPEED_DEFAULT,
	}
end

function DevArsenalConfig.sanitizeDevFlags(raw: any): DevFlags
	local def = DevArsenalConfig.createDefaultDevFlags()
	if typeof(raw) ~= "table" then
		return def
	end
	def.m1OneShot = raw.m1OneShot == true
	if typeof(raw.simulatePlayerCooldowns) == "boolean" then
		def.simulatePlayerCooldowns = raw.simulatePlayerCooldowns
		def.zeroCooldown = not def.simulatePlayerCooldowns
	elseif typeof(raw.zeroCooldown) == "boolean" then
		def.zeroCooldown = raw.zeroCooldown
		def.simulatePlayerCooldowns = not def.zeroCooldown
	end
	def.infiniteEnergy = raw.infiniteEnergy == true
	def.seq0Suppression = raw.seq0Suppression == true
	def.flightPhase = raw.flightPhase == true
	if typeof(raw.flightSpeed) == "number" and raw.flightSpeed == raw.flightSpeed then
		def.flightSpeed = math.clamp(math.floor(raw.flightSpeed), DevArsenalConfig.FLIGHT_SPEED_MIN, DevArsenalConfig.FLIGHT_SPEED_MAX)
	end
	return def
end

return DevArsenalConfig
