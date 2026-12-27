--!strict
-- Timed Order Trial Citadels (100% Humanoid 5-Wave Gauntlets, S/A/B/C grading)
-- Locations:
--   Sea 1: #8 Iron Bastion (atlas id: stonewall_fort)
--   Sea 2: Sea2_08 Mirage Colosseum
--   Sea 3: Sea3_06 Obsidian Abyss (atlas id: Sea3_06)
-- Leaf module (zero internal requires). Zero creatures/monsters.

export type GradeId = "S" | "A" | "B" | "C"

export type WaveDef = {
	waveIndex: number,
	label: string,
	enemyCount: number,
	archetype: string,
	hpMult: number,
	dmgMult: number,
	spawnRingRadius: number,
	isCommanderWave: boolean,
}

export type CitadelDef = {
	id: string,
	displayName: string,
	aliasName: string,
	seaId: number,
	islandId: string,
	islandIndex: number,
	center: Vector3,
	arenaRadius: number,
	lobbyRadius: number,
	exitOffsetStuds: number,
	seaLevelCap: number,
	recommendedLevel: number,
	baseTarotReward: number,
	baseVeritReward: number,
	baseAuraReward: number,
	waves: { WaveDef },
}

local TrialCitadelConfig = {}

TrialCitadelConfig.TOTAL_WAVES = 5
TrialCitadelConfig.GRADE_S_MAX_SEC = 240
TrialCitadelConfig.GRADE_A_MAX_SEC = 360
TrialCitadelConfig.GRADE_B_MAX_SEC = 480
TrialCitadelConfig.LOBBY_EXIT_OFFSET_STUDS = 25
TrialCitadelConfig.SMURF_LEVEL_MARGIN = 200
TrialCitadelConfig.MIN_SPAWN_SPACING_STUDS = 12
TrialCitadelConfig.READY_TIMEOUT_SEC = 60

TrialCitadelConfig.GRADE_TAROT_MULT = {
	S = 1.50,
	A = 1.25,
	B = 1.00,
	C = 0.70,
} :: { [string]: number }

local function buildStandardWaves(seaId: number, commanderTitle: string): { WaveDef }
	local tierMult = if seaId == 1 then 1.0 elseif seaId == 2 then 2.1 else 3.6
	return {
		{
			waveIndex = 1,
			label = "Wave 1: Vanguard Wardens",
			enemyCount = 4,
			archetype = "OrderVanguard",
			hpMult = 1.0 * tierMult,
			dmgMult = 1.0 * tierMult,
			spawnRingRadius = 46,
			isCommanderWave = false,
		},
		{
			waveIndex = 2,
			label = "Wave 2: Halberd Phalanx",
			enemyCount = 5,
			archetype = "OrderHalberdier",
			hpMult = 1.2 * tierMult,
			dmgMult = 1.15 * tierMult,
			spawnRingRadius = 52,
			isCommanderWave = false,
		},
		{
			waveIndex = 3,
			label = "Wave 3: Marksman Line",
			enemyCount = 5,
			archetype = "OrderRifleman",
			hpMult = 1.3 * tierMult,
			dmgMult = 1.25 * tierMult,
			spawnRingRadius = 58,
			isCommanderWave = false,
		},
		{
			waveIndex = 4,
			label = "Wave 4: Honor Guard Duelists",
			enemyCount = 6,
			archetype = "OrderDuelist",
			hpMult = 1.5 * tierMult,
			dmgMult = 1.4 * tierMult,
			spawnRingRadius = 54,
			isCommanderWave = false,
		},
		{
			waveIndex = 5,
			label = "Wave 5: " .. commanderTitle,
			enemyCount = 3, -- 1 Commander + 2 Humanoid Escorts
			archetype = "OrderCommander",
			hpMult = 2.4 * tierMult,
			dmgMult = 1.65 * tierMult,
			spawnRingRadius = 48,
			isCommanderWave = true,
		},
	}
end

TrialCitadelConfig.CITADELS = {
	{
		id = "citadel_sea1_iron_bastion",
		displayName = "Iron Bastion Trial Citadel",
		aliasName = "#8 Iron Bastion",
		seaId = 1,
		islandId = "stonewall_fort",
		islandIndex = 8,
		center = Vector3.new(-11200, 12, 7500),
		arenaRadius = 92,
		lobbyRadius = 28,
		exitOffsetStuds = TrialCitadelConfig.LOBBY_EXIT_OFFSET_STUDS,
		seaLevelCap = 1850,
		recommendedLevel = 420,
		baseTarotReward = 40,
		baseVeritReward = 55000,
		baseAuraReward = 45000,
		waves = buildStandardWaves(1, "High Disciplinary Warden"),
	},
	{
		id = "citadel_sea2_mirage_colosseum",
		displayName = "Mirage Colosseum Trial Citadel",
		aliasName = "Sea2_08 Mirage Colosseum",
		seaId = 2,
		islandId = "Sea2_08",
		islandIndex = 8,
		center = Vector3.new(-12400, 12, 8800),
		arenaRadius = 98,
		lobbyRadius = 30,
		exitOffsetStuds = TrialCitadelConfig.LOBBY_EXIT_OFFSET_STUDS,
		seaLevelCap = 3250,
		recommendedLevel = 2550,
		baseTarotReward = 95,
		baseVeritReward = 145000,
		baseAuraReward = 120000,
		waves = buildStandardWaves(2, "Mirage Arena Legate"),
	},
	{
		id = "citadel_sea3_obsidian_abyss",
		displayName = "Obsidian Abyss Trial Citadel",
		aliasName = "Sea3_06 Obsidian Abyss",
		seaId = 3,
		islandId = "Sea3_06",
		islandIndex = 6,
		center = Vector3.new(-3600, 12, -9000),
		arenaRadius = 104,
		lobbyRadius = 32,
		exitOffsetStuds = TrialCitadelConfig.LOBBY_EXIT_OFFSET_STUDS,
		seaLevelCap = 4650,
		recommendedLevel = 3850,
		baseTarotReward = 160,
		baseVeritReward = 290000,
		baseAuraReward = 240000,
		waves = buildStandardWaves(3, "Obsidian Trench Arbiter"),
	},
} :: { CitadelDef }

TrialCitadelConfig.BY_ID = {} :: { [string]: CitadelDef }
TrialCitadelConfig.BY_ISLAND_ID = {} :: { [string]: CitadelDef }

for _, def in ipairs(TrialCitadelConfig.CITADELS) do
	TrialCitadelConfig.BY_ID[def.id] = def
	TrialCitadelConfig.BY_ISLAND_ID[def.islandId] = def
end

function TrialCitadelConfig.getById(id: string?): CitadelDef?
	if type(id) ~= "string" then
		return nil
	end
	return TrialCitadelConfig.BY_ID[id]
end

function TrialCitadelConfig.getByIslandId(islandId: string?): CitadelDef?
	if type(islandId) ~= "string" then
		return nil
	end
	return TrialCitadelConfig.BY_ISLAND_ID[islandId]
end

function TrialCitadelConfig.gradeClearTime(elapsedSec: number): GradeId
	local t = math.max(0, tonumber(elapsedSec) or math.huge)
	if t <= TrialCitadelConfig.GRADE_S_MAX_SEC then
		return "S"
	elseif t <= TrialCitadelConfig.GRADE_A_MAX_SEC then
		return "A"
	elseif t <= TrialCitadelConfig.GRADE_B_MAX_SEC then
		return "B"
	end
	return "C"
end

-- Anti-smurf reward clamp: returns 0 bonus Tarots when PlayerLevel > SeaLevelCap + 200
function TrialCitadelConfig.computeBonusTarots(citadelId: string, grade: GradeId, playerLevel: number): number
	local def = TrialCitadelConfig.BY_ID[citadelId]
	if not def then
		return 0
	end
	local lvl = tonumber(playerLevel) or 1
	if lvl > def.seaLevelCap + TrialCitadelConfig.SMURF_LEVEL_MARGIN then
		return 0
	end
	local mult = TrialCitadelConfig.GRADE_TAROT_MULT[grade] or 0.70
	return math.floor(def.baseTarotReward * mult + 0.5)
end

-- Computes the exact return teleport position strictly 25 studs outside the lobby ring.
function TrialCitadelConfig.getExitPosition(def: CitadelDef, dirAngleRad: number?): Vector3
	local angle = dirAngleRad or 0
	local dist = def.lobbyRadius + TrialCitadelConfig.LOBBY_EXIT_OFFSET_STUDS
	return Vector3.new(
		def.center.X + math.cos(angle) * dist,
		def.center.Y,
		def.center.Z + math.sin(angle) * dist
	)
end

-- Generates crowd-spaced radial wave spawn points so Humanoids never stack on top of each other.
function TrialCitadelConfig.generateRadialSpawnPositions(
	center: Vector3,
	count: number,
	ringRadius: number,
	phaseRad: number?
): { Vector3 }
	local out: { Vector3 } = {}
	local n = math.max(1, math.floor(count))
	local minChordRadius = (TrialCitadelConfig.MIN_SPAWN_SPACING_STUDS * n) / (2 * math.pi)
	local effectiveRadius = math.max(ringRadius, minChordRadius)
	local phase = phaseRad or 0
	for i = 1, n do
		local theta = phase + ((i - 1) / n) * (math.pi * 2)
		table.insert(out, Vector3.new(
			center.X + math.cos(theta) * effectiveRadius,
			center.Y,
			center.Z + math.sin(theta) * effectiveRadius
		))
	end
	return out
end

return TrialCitadelConfig
