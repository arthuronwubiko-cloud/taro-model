--!strict
-- Deterministic 5-Cell Sea Weather Grid synced via Workspace:GetServerTimeNow().
-- Safe Harbors (< 450 studs from any permanent island edge) always return Calm.
-- All ambient colors clamped <= 217 RGB; non-vocal foley recipe keys only.

local Islands = require(script.Parent:WaitForChild("Islands"))

export type WeatherCellId =
	"Calm"
	| "GrandPortSquall"
	| "SaltFogVeil"
	| "StormChoirTempest"
	| "AstralMaelstrom"

export type WeatherCellDef = {
	id: WeatherCellId,
	displayName: string,
	swellMult: number,
	fogDensity: number,
	crosswindSpeed: number,
	lightningIntervalSec: number,
	stormLootBonus: number,
	ambientColor: Color3,
	foleyKey: string,
	desc: string,
}

export type WeatherSample = {
	cell: WeatherCellDef,
	crosswindVec: Vector3,
	inSafeHarbor: boolean,
	intensity: number,
}

local SeaWeatherConfig = {}

SeaWeatherConfig.SAFE_HARBOR_MARGIN = 450
SeaWeatherConfig.CELL_SIZE = 2400

SeaWeatherConfig.ORDER = {
	"Calm",
	"GrandPortSquall",
	"SaltFogVeil",
	"StormChoirTempest",
	"AstralMaelstrom",
} :: { WeatherCellId }

SeaWeatherConfig.CELLS = {
	Calm = {
		id = "Calm",
		displayName = "Calm Seas",
		swellMult = 1.0,
		fogDensity = 0.14,
		crosswindSpeed = 0,
		lightningIntervalSec = 0,
		stormLootBonus = 0,
		ambientColor = Color3.fromRGB(168, 192, 212),
		foleyKey = "OceanCalm",
		desc = "Clear horizon and gentle harbor chop.",
	},
	GrandPortSquall = {
		id = "GrandPortSquall",
		displayName = "Harbor Squall",
		swellMult = 1.35,
		fogDensity = 0.32,
		crosswindSpeed = 12,
		lightningIntervalSec = 14,
		stormLootBonus = 0.05,
		ambientColor = Color3.fromRGB(112, 134, 156),
		foleyKey = "SquallWind",
		desc = "Brisk gray rainfront with light crosswinds and sporadic arcs.",
	},
	SaltFogVeil = {
		id = "SaltFogVeil",
		displayName = "Salt-Fog Veil",
		swellMult = 1.10,
		fogDensity = 0.62,
		crosswindSpeed = 5,
		lightningIntervalSec = 0,
		stormLootBonus = 0.05,
		ambientColor = Color3.fromRGB(142, 154, 162),
		foleyKey = "SaltFogHum",
		desc = "Dense nautical mist reducing visual range unless countered by fogBlurResist.",
	},
	StormChoirTempest = {
		id = "StormChoirTempest",
		displayName = "Storm-Choir Tempest",
		swellMult = 1.75,
		fogDensity = 0.46,
		crosswindSpeed = 24,
		lightningIntervalSec = 7.5,
		stormLootBonus = 0.15,
		ambientColor = Color3.fromRGB(78, 108, 146),
		foleyKey = "TempestThunder",
		desc = "Violent gale with telegraphed lightning strikes and +15% fleet chest chance.",
	},
	AstralMaelstrom = {
		id = "AstralMaelstrom",
		displayName = "Starlight Maelstrom",
		swellMult = 2.05,
		fogDensity = 0.54,
		crosswindSpeed = 30,
		lightningIntervalSec = 5.5,
		stormLootBonus = 0.15,
		ambientColor = Color3.fromRGB(92, 82, 138),
		foleyKey = "MaelstromResonance",
		desc = "Outer-rim storm cyclone pushing non-crystal hulls with peak swells and +15% loot.",
	},
} :: { [string]: WeatherCellDef }

local function hashCell(cx: number, cz: number, salt: number): number
	local n = math.sin(cx * 127.1 + cz * 311.7 + salt * 74.7) * 43758.5453123
	return n - math.floor(n)
end

function SeaWeatherConfig.getCell(id: string?): WeatherCellDef
	if typeof(id) == "string" and SeaWeatherConfig.CELLS[id] then
		return SeaWeatherConfig.CELLS[id]
	end
	return SeaWeatherConfig.CELLS.Calm
end

function SeaWeatherConfig.computeEffectiveFogDensity(rawFog: number, fogBlurResist: number?): number
	local resist = math.clamp(tonumber(fogBlurResist) or 0, 0, 0.85)
	return math.clamp(rawFog * (1.0 - resist), 0.05, 0.90)
end

function SeaWeatherConfig.sampleWeatherAt(pos: Vector3, serverTime: number): WeatherSample
	local nearest = Islands.getNearestIsland(pos)
	local dx = pos.X - nearest.center.X
	local dz = pos.Z - nearest.center.Z
	local distFromEdge = math.max(0, math.sqrt(dx * dx + dz * dz) - nearest.radius)

	if distFromEdge < SeaWeatherConfig.SAFE_HARBOR_MARGIN then
		return {
			cell = SeaWeatherConfig.CELLS.Calm,
			crosswindVec = Vector3.zero,
			inSafeHarbor = true,
			intensity = 0.15,
		}
	end

	-- Peaceful Safe-Zone phenomena (e.g. #21 Floating Market) always stay in Calm harbor weather
	if Islands.PHENOMENA then
		for _, ph in ipairs(Islands.PHENOMENA) do
			if ph.isSafeZone then
				local pdx = pos.X - ph.center.X
				local pdz = pos.Z - ph.center.Z
				local pDistFromEdge = math.max(0, math.sqrt(pdx * pdx + pdz * pdz) - ph.radius)
				if pDistFromEdge < SeaWeatherConfig.SAFE_HARBOR_MARGIN then
					return {
						cell = SeaWeatherConfig.CELLS.Calm,
						crosswindVec = Vector3.zero,
						inSafeHarbor = true,
						intensity = 0.15,
					}
				end
			end
		end
	end

	local cx = math.floor((pos.X + serverTime * 9.0) / SeaWeatherConfig.CELL_SIZE)
	local cz = math.floor((pos.Z - serverTime * 6.0) / SeaWeatherConfig.CELL_SIZE)
	local roll = hashCell(cx, cz, 1)
	local cellId: WeatherCellId

	if distFromEdge < 1400 then
		if roll < 0.45 then
			cellId = "Calm"
		elseif roll < 0.78 then
			cellId = "GrandPortSquall"
		else
			cellId = "SaltFogVeil"
		end
	elseif distFromEdge < 2800 then
		if roll < 0.22 then
			cellId = "Calm"
		elseif roll < 0.46 then
			cellId = "GrandPortSquall"
		elseif roll < 0.68 then
			cellId = "SaltFogVeil"
		else
			cellId = "StormChoirTempest"
		end
	else
		if roll < 0.18 then
			cellId = "SaltFogVeil"
		elseif roll < 0.56 then
			cellId = "StormChoirTempest"
		else
			cellId = "AstralMaelstrom"
		end
	end

	local cell = SeaWeatherConfig.CELLS[cellId]
	local windAngle = hashCell(cx, cz, 2) * math.pi * 2 + serverTime * 0.02
	local intensity = 0.45 + 0.55 * hashCell(cx, cz, 3)
	local crosswindVec = if cell.crosswindSpeed > 0
		then Vector3.new(math.cos(windAngle) * cell.crosswindSpeed, 0, math.sin(windAngle) * cell.crosswindSpeed)
		else Vector3.zero

	return {
		cell = cell,
		crosswindVec = crosswindVec,
		inSafeHarbor = false,
		intensity = intensity,
	}
end

return SeaWeatherConfig
