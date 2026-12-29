--!strict
-- Third Sea Hero Landmarks (13 Permanent Islands + 4 Timed Phenomena = 17 Entries)
-- Includes Celestial Cauldrons, 4-8st flared plinths, matte PBR RGB <= 217, ZERO Neon,
-- and pcall-guarded Enum.ModelLevelOfDetail.SLIM strictly on macro Hero Landmarks.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local IslandCoordinateAtlas = require(Shared:WaitForChild("IslandCoordinateAtlas"))
local Islands = require(Shared:WaitForChild("Islands"))
local PbrPalette = require(Shared:WaitForChild("PbrPalette"))

local ShorelineSwashBuilder = require(script.Parent:WaitForChild("ShorelineSwashBuilder"))

export type WorldCtx = {
	makePart: (parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material) -> Part,
	makeWedge: (parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material, presetOverride: string?) -> WedgePart,
	addPrompt: (parent: BasePart, actionText: string, objectText: string, stationKey: string, extra: { [string]: any }?) -> (),
}

local Sea3LandmarksBuilder = {}

Sea3LandmarksBuilder.PERMANENT_COUNT = 13
Sea3LandmarksBuilder.PHENOMENA_COUNT = 4

local function safeCol(col: Color3, isMetal: boolean?): Color3 return PbrPalette.clampAlbedo(col, isMetal == true) end

local function partNoShadow(ctx: WorldCtx, parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material): Part
	local p = ctx.makePart(parent, name, size, cf, safeCol(color, mat == Enum.Material.Metal), mat)
	p.CastShadow = false
	return p
end

-- Ritual Celestial Cauldron for Third Sea islands (matte marble & brushed brass, 0 Neon)
function Sea3LandmarksBuilder.buildCelestialCauldron(ctx: WorldCtx, parent: Instance, pos: Vector3, islandId: string): Model
	local m = Instance.new("Model")
	m.Name = "CelestialCauldron_" .. islandId
	m:SetAttribute("IslandId", islandId)
	m:SetAttribute("CauldronType", "Celestial")
	local cf = CFrame.new(pos)

	ShorelineSwashBuilder.addFlaredPlinth(ctx, m, "CelestialCauldron", cf, 11, 11, 4.8, Enum.Material.Marble, Color3.fromRGB(182, 180, 192))
	local basin = partNoShadow(ctx, m, "CauldronBasin", Vector3.new(6.0, 9.0, 9.0), cf * CFrame.new(0, 5.4, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(154, 158, 178), Enum.Material.Marble)
	basin.Shape = Enum.PartType.Cylinder
	local rim = partNoShadow(ctx, m, "CauldronCelestialRim", Vector3.new(1.4, 10.2, 10.2), cf * CFrame.new(0, 8.4, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(194, 158, 72), Enum.Material.Metal)
	rim.Shape = Enum.PartType.Cylinder
	local starBrew = partNoShadow(ctx, m, "CauldronStarBrew", Vector3.new(0.8, 7.8, 7.8), cf * CFrame.new(0, 8.0, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(118, 168, 206), Enum.Material.SmoothPlastic)
	starBrew.Shape = Enum.PartType.Cylinder
	starBrew.CanCollide = false
	starBrew.Reflectance = 0.08
	ctx.addPrompt(basin, "Commune at Cauldron", "Celestial Cauldron (" .. islandId .. ")", "CelestialCauldron", { islandId = islandId, seaId = 3 })
	m.PrimaryPart = basin
	CollectionService:AddTag(m, "CelestialCauldron")
	ShorelineSwashBuilder.applyHeroSlimLod(m)
	m.Parent = parent
	return m
end

function Sea3LandmarksBuilder.buildHeroLandmark(ctx: WorldCtx, parent: Instance, isl: Islands.IslandDef, basePos: Vector3, dockDir: Vector3): Model
	local model = Instance.new("Model")
	model.Name = string.format("Sea3HeroLandmark_%02d_%s", isl.index, isl.id)
	model:SetAttribute("IslandId", isl.id)
	model:SetAttribute("SeaId", 3)

	local cf = CFrame.lookAt(basePos, basePos + dockDir)
	local brass = Color3.fromRGB(194, 158, 72)
	local obsidian = Color3.fromRGB(44, 44, 54)
	local marble = Color3.fromRGB(194, 190, 202)
	local starBlue = Color3.fromRGB(114, 158, 198)
	local crimson = Color3.fromRGB(154, 48, 62)
	local idx = isl.index

	ShorelineSwashBuilder.addFlaredPlinth(ctx, model, "LandmarkBase", cf, 40, 40, 6.4, Enum.Material.Marble, marble)

	if idx == 0 then
		-- Sea3_00 Star Harbor Hub: Celestial Armillary Dome
		partNoShadow(ctx, model, "ArmillaryPedestal", Vector3.new(30, 28, 30), cf * CFrame.new(0, 16, 0), marble, Enum.Material.Marble)
		for seg = 1, 10 do
			local a = (seg / 10) * math.pi * 2
			partNoShadow(ctx, model, "ArmillaryArc_" .. tostring(seg), Vector3.new(4.5, 22, 4.5), cf * CFrame.new(math.cos(a) * 34, 72 + math.sin(a) * 34, 0) * CFrame.Angles(0, 0, a), brass, Enum.Material.Metal)
		end
	elseif idx == 1 then
		-- Sea3_01 Star Harbor: Twin Starlight Lighthouse Pylons
		for _, s in ipairs({ -1, 1 }) do
			partNoShadow(ctx, model, "StarPylon_" .. tostring(s), Vector3.new(12, 118, 12), cf * CFrame.new(s * 22, 62, 0), marble, Enum.Material.Marble)
			partNoShadow(ctx, model, "StarLens_" .. tostring(s), Vector3.new(12, 12, 12), cf * CFrame.new(s * 22, 126, 0), starBlue, Enum.Material.Glass).Transparency = 0.25
		end
	elseif idx == 2 then
		-- Sea3_02 Scale Forge Isle: Obsidian Crucible
		partNoShadow(ctx, model, "CrucibleBase", Vector3.new(36, 48, 36), cf * CFrame.new(0, 26, 0), obsidian, Enum.Material.Basalt)
		partNoShadow(ctx, model, "CrucibleSpire", Vector3.new(18, 92, 18), cf * CFrame.new(0, 88, 0), brass, Enum.Material.Metal)
	elseif idx == 3 then
		-- Sea3_03 Thunder Ring Isle: Supercell Storm Pylons
		for i = 1, 4 do
			local a = (i / 4) * math.pi * 2
			partNoShadow(ctx, model, "StormPylon_" .. tostring(i), Vector3.new(8, 124, 8), cf * CFrame.new(math.cos(a) * 24, 64, math.sin(a) * 24), obsidian, Enum.Material.Metal)
		end
		partNoShadow(ctx, model, "StormRing", Vector3.new(6, 56, 56), cf * CFrame.new(0, 108, 0) * CFrame.Angles(0, 0, math.rad(90)), starBlue, Enum.Material.Metal).Shape = Enum.PartType.Cylinder
	elseif idx == 4 then
		-- Sea3_04 Pale River Delta: Ferryman Jetty Arch
		for _, s in ipairs({ -1, 1 }) do
			partNoShadow(ctx, model, "JettyPillar_" .. tostring(s), Vector3.new(12, 92, 12), cf * CFrame.new(s * 22, 48, 0), Color3.fromRGB(132, 138, 144), Enum.Material.Slate)
		end
		partNoShadow(ctx, model, "JettyLintel", Vector3.new(58, 12, 14), cf * CFrame.new(0, 94, 0), brass, Enum.Material.Metal)
	elseif idx == 5 then
		-- Sea3_05 Silver Ring Atoll: Mercury Cycle Ring
		local ring = partNoShadow(ctx, model, "MercuryRing", Vector3.new(6, 68, 68), cf * CFrame.new(0, 68, 0), Color3.fromRGB(172, 178, 192), Enum.Material.Metal)
		ring.Shape = Enum.PartType.Cylinder
	elseif idx == 6 then
		-- Sea3_06 Black Trench Isle: Obsidian Warden Keep
		partNoShadow(ctx, model, "WardenKeep", Vector3.new(38, 128, 38), cf * CFrame.new(0, 66, 0), obsidian, Enum.Material.Basalt)
		partNoShadow(ctx, model, "WardenCrown", Vector3.new(46, 12, 46), cf * CFrame.new(0, 132, 0), crimson, Enum.Material.Metal)
	elseif idx == 7 then
		-- Sea3_07 Red Moon Cathedral: Scarlet Belfry
		partNoShadow(ctx, model, "ScarletNave", Vector3.new(32, 108, 28), cf * CFrame.new(0, 56, 0), crimson, Enum.Material.Brick)
		partNoShadow(ctx, model, "ScarletSpire", Vector3.new(14, 52, 14), cf * CFrame.new(0, 132, 0), brass, Enum.Material.Metal)
	elseif idx == 8 then
		-- Sea3_08 Sky Ring Forge: Turbine Citadel
		local drum = partNoShadow(ctx, model, "TurbineDrum", Vector3.new(42, 48, 48), cf * CFrame.new(0, 52, 0) * CFrame.Angles(0, 0, math.rad(90)), brass, Enum.Material.Metal)
		drum.Shape = Enum.PartType.Cylinder
		partNoShadow(ctx, model, "TurbineFrame", Vector3.new(54, 104, 16), cf * CFrame.new(0, 54, 0), obsidian, Enum.Material.Metal)
	elseif idx == 9 then
		-- Sea3_09 Night Veil Cloister: Starless Keep Pillars
		for i = 1, 6 do
			local a = (i / 6) * math.pi * 2
			partNoShadow(ctx, model, "CloisterCol_" .. tostring(i), Vector3.new(8, 98, 8), cf * CFrame.new(math.cos(a) * 22, 50, math.sin(a) * 22), obsidian, Enum.Material.Marble)
		end
	elseif idx == 10 then
		-- Sea3_10 Red Sky Caldera: Siege Banner Ridge
		for i = 1, 5 do
			local a = (i / 5) * math.pi * 2
			partNoShadow(ctx, model, "CalderaSpike_" .. tostring(i), Vector3.new(14, 88 + (i % 3) * 18, 14), cf * CFrame.new(math.cos(a) * 24, 48, math.sin(a) * 24) * CFrame.Angles(0, a, math.rad(-14)), crimson, Enum.Material.Basalt)
		end
	elseif idx == 11 then
		-- Sea3_11 Silver Fog Peak: Mist Stairway Spire
		for t = 1, 4 do
			partNoShadow(ctx, model, "FogPeakStep_" .. tostring(t), Vector3.new(44 - t * 8, 28, 36 - t * 6), cf * CFrame.new(0, t * 28 - 10, 0), Color3.fromRGB(162, 172, 186), Enum.Material.Slate)
		end
	else
		-- Sea3_12 Crown of Stars: High Throne Monolith
		partNoShadow(ctx, model, "HighThroneDais", Vector3.new(52, 18, 52), cf * CFrame.new(0, 12, 0), marble, Enum.Material.Marble)
		for i = 1, 7 do
			local a = (i / 7) * math.pi * 2
			local h = if i == 1 then 156 else 108 + (i % 2) * 24
			partNoShadow(ctx, model, "StarProng_" .. tostring(i), Vector3.new(8, h, 8), cf * CFrame.new(math.cos(a) * 22, 22 + h * 0.5, math.sin(a) * 22), brass, Enum.Material.Metal)
		end
	end

	CollectionService:AddTag(model, "IslandHeroLandmark")
	ShorelineSwashBuilder.applyHeroSlimLod(model)
	model.Parent = parent
	return model
end

function Sea3LandmarksBuilder.buildPhenomenonLandmark(ctx: WorldCtx, parent: Instance, entry: IslandCoordinateAtlas.AtlasIslandEntry): Model
	local m = Instance.new("Model")
	m.Name = "Sea3Phenomenon_" .. entry.id
	local cf = CFrame.new(entry.center)
	ShorelineSwashBuilder.addFlaredPlinth(ctx, m, entry.id, cf, 46, 46, 6.4, Enum.Material.Marble, Color3.fromRGB(154, 152, 168))
	if entry.id == "Sea3_P1" then
		partNoShadow(ctx, m, "CaravanMast", Vector3.new(10, 118, 10), cf * CFrame.new(0, 62, 0), Color3.fromRGB(186, 152, 68), Enum.Material.Metal)
		partNoShadow(ctx, m, "CaravanCanopy", Vector3.new(48, 8, 48), cf * CFrame.new(0, 88, 0), Color3.fromRGB(118, 148, 186), Enum.Material.Fabric)
	elseif entry.id == "Sea3_P2" then
		partNoShadow(ctx, m, "RiftMonolithL", Vector3.new(16, 134, 18), cf * CFrame.new(-22, 68, 0) * CFrame.Angles(0, 0, math.rad(-14)), Color3.fromRGB(44, 46, 58), Enum.Material.Basalt)
		partNoShadow(ctx, m, "RiftMonolithR", Vector3.new(16, 134, 18), cf * CFrame.new(22, 68, 0) * CFrame.Angles(0, 0, math.rad(14)), Color3.fromRGB(44, 46, 58), Enum.Material.Basalt)
	elseif entry.id == "Sea3_P3" then
		partNoShadow(ctx, m, "StarGlassBowl", Vector3.new(10, 82, 82), cf * CFrame.new(0, 12, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(142, 184, 208), Enum.Material.Glass).Shape = Enum.PartType.Cylinder
	else
		-- Sea3_P4 Sun Eclipse Temple
		local disc = partNoShadow(ctx, m, "EclipseDisc", Vector3.new(6, 72, 72), cf * CFrame.new(0, 98, 0) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(44, 42, 54), Enum.Material.Metal)
		disc.Shape = Enum.PartType.Cylinder
		partNoShadow(ctx, m, "EclipseCorona", Vector3.new(4, 80, 80), cf * CFrame.new(0, 98, 2) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(194, 152, 62), Enum.Material.Metal).Shape = Enum.PartType.Cylinder
	end
	CollectionService:AddTag(m, "IslandHeroLandmark")
	ShorelineSwashBuilder.applyHeroSlimLod(m)
	m.Parent = parent
	return m
end

return Sea3LandmarksBuilder
