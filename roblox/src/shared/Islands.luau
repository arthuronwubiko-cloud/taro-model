--!strict
-- Fixed Archipelago Configuration (Blox Fruits style: exactly 5 distinct islands on an ocean, no infinite generator)

export type IslandDef = {
	id: string,
	name: string,
	subtitle: string,
	center: Vector3,
	radius: number,
	warpPos: Vector3,
	dockPos: Vector3,
	boatSpawnPos: Vector3,
	topColor: Color3,
	shoreColor: Color3,
	topMaterial: Enum.Material,
	accentColor: Color3,
}

local Islands = {}

Islands.MAX_ISLANDS = 5
Islands.OCEAN_Y = -4

Islands.LIST = {
	{
		id = "dawnlight_hub",
		name = "Dawnlight Starter Island",
		subtitle = "Safe Hub · Constellation Sage · Harbor",
		center = Vector3.new(0, 0, 0),
		radius = 62,
		warpPos = Vector3.new(0, 4, 24),
		dockPos = Vector3.new(0, 2, -62),
		boatSpawnPos = Vector3.new(0, -2.5, -78),
		topColor = Color3.fromRGB(68, 132, 74),
		shoreColor = Color3.fromRGB(218, 198, 146),
		topMaterial = Enum.Material.Grass,
		accentColor = Color3.fromRGB(245, 206, 98),
	},
	{
		id = "pathway_shrine",
		name = "Isle of the 30 Paths",
		subtitle = "Pathway Awakening Shrine · Oracle Vespera",
		center = Vector3.new(-240, 0, -150),
		radius = 52,
		warpPos = Vector3.new(-240, 4, -122),
		dockPos = Vector3.new(-194, 2, -124),
		boatSpawnPos = Vector3.new(-178, -2.5, -116),
		topColor = Color3.fromRGB(62, 54, 96),
		shoreColor = Color3.fromRGB(162, 152, 186),
		topMaterial = Enum.Material.Marble,
		accentColor = Color3.fromRGB(178, 122, 255),
	},
	{
		id = "ironforge_isle",
		name = "Ironforge & Kiln Isle",
		subtitle = "Blacksmith Forge & Alloy Smeltery Kiln",
		center = Vector3.new(240, 0, -150),
		radius = 54,
		warpPos = Vector3.new(240, 4, -122),
		dockPos = Vector3.new(192, 2, -124),
		boatSpawnPos = Vector3.new(176, -2.5, -116),
		topColor = Color3.fromRGB(78, 66, 62),
		shoreColor = Color3.fromRGB(58, 52, 54),
		topMaterial = Enum.Material.Slate,
		accentColor = Color3.fromRGB(255, 138, 46),
	},
	{
		id = "ashen_outpost",
		name = "Ashen Outpost Island",
		subtitle = "Lv. 1-10 Combat · Ashen Marauders",
		center = Vector3.new(-145, 0, -355),
		radius = 58,
		warpPos = Vector3.new(-145, 4, -314),
		dockPos = Vector3.new(-145, 2, -296),
		boatSpawnPos = Vector3.new(-145, -2.5, -280),
		topColor = Color3.fromRGB(92, 74, 62),
		shoreColor = Color3.fromRGB(142, 118, 92),
		topMaterial = Enum.Material.Ground,
		accentColor = Color3.fromRGB(238, 94, 52),
	},
	{
		id = "titan_sanctum",
		name = "Titan's Sanctum (Boss)",
		subtitle = "Trial Boss · Taros Element Titan",
		center = Vector3.new(145, 0, -365),
		radius = 64,
		warpPos = Vector3.new(145, 4, -318),
		dockPos = Vector3.new(145, 2, -300),
		boatSpawnPos = Vector3.new(145, -2.5, -284),
		topColor = Color3.fromRGB(48, 40, 54),
		shoreColor = Color3.fromRGB(36, 30, 42),
		topMaterial = Enum.Material.Basalt,
		accentColor = Color3.fromRGB(255, 96, 36),
	},
}

function Islands.getById(id: string): IslandDef?
	for _, isl in ipairs(Islands.LIST) do
		if isl.id == id then
			return isl
		end
	end
	return nil
end

function Islands.getNearestIsland(pos: Vector3): IslandDef
	local best = Islands.LIST[1]
	local bestDist = math.huge
	for _, isl in ipairs(Islands.LIST) do
		local d = (Vector3.new(pos.X, 0, pos.Z) - Vector3.new(isl.center.X, 0, isl.center.Z)).Magnitude
		if d < bestDist then
			bestDist = d
			best = isl
		end
	end
	return best
end

return Islands
