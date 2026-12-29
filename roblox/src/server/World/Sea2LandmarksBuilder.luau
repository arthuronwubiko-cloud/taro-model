--!strict
-- Second Sea Hero Landmarks (15 Permanent Islands + 4 Timed Phenomena = 19 Entries)
-- Includes Order Cauldrons, 4-8st flared plinths, matte PBR RGB <= 217, ZERO Neon,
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

local Sea2LandmarksBuilder = {}

Sea2LandmarksBuilder.PERMANENT_COUNT = 15
Sea2LandmarksBuilder.PHENOMENA_COUNT = 4

local function safeCol(col: Color3, isMetal: boolean?): Color3 return PbrPalette.clampAlbedo(col, isMetal == true) end

local function partNoShadow(ctx: WorldCtx, parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material): Part
	local p = ctx.makePart(parent, name, size, cf, safeCol(color, mat == Enum.Material.Metal), mat)
	p.CastShadow = false
	return p
end

-- Ritual Order Cauldron for Second Sea islands (matte brass & basalt, 0 Neon)
function Sea2LandmarksBuilder.buildOrderCauldron(ctx: WorldCtx, parent: Instance, pos: Vector3, islandId: string): Model
	local m = Instance.new("Model")
	m.Name = "OrderCauldron_" .. islandId
	m:SetAttribute("IslandId", islandId)
	m:SetAttribute("CauldronType", "Order")
	local cf = CFrame.new(pos)

	ShorelineSwashBuilder.addFlaredPlinth(ctx, m, "OrderCauldron", cf, 10, 10, 4.4, Enum.Material.Slate, Color3.fromRGB(72, 74, 82))
	local basin = partNoShadow(ctx, m, "CauldronBasin", Vector3.new(5.5, 8.2, 8.2), cf * CFrame.new(0, 4.8, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(48, 46, 52), Enum.Material.Metal)
	basin.Shape = Enum.PartType.Cylinder
	local rim = partNoShadow(ctx, m, "CauldronBrassRim", Vector3.new(1.2, 9.4, 9.4), cf * CFrame.new(0, 7.6, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(186, 146, 62), Enum.Material.Metal)
	rim.Shape = Enum.PartType.Cylinder
	local elixir = partNoShadow(ctx, m, "CauldronBrew", Vector3.new(0.7, 7.2, 7.2), cf * CFrame.new(0, 7.2, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(68, 152, 134), Enum.Material.SmoothPlastic)
	elixir.Shape = Enum.PartType.Cylinder
	elixir.CanCollide = false
	elixir.Reflectance = 0.08
	ctx.addPrompt(basin, "Commune at Cauldron", "Order Cauldron (" .. islandId .. ")", "OrderCauldron", { islandId = islandId, seaId = 2 })
	m.PrimaryPart = basin
	CollectionService:AddTag(m, "OrderCauldron")
	ShorelineSwashBuilder.applyHeroSlimLod(m)
	m.Parent = parent
	return m
end

function Sea2LandmarksBuilder.buildHeroLandmark(ctx: WorldCtx, parent: Instance, isl: Islands.IslandDef, basePos: Vector3, dockDir: Vector3): Model
	local model = Instance.new("Model")
	model.Name = string.format("Sea2HeroLandmark_%02d_%s", isl.index, isl.id)
	model:SetAttribute("IslandId", isl.id)
	model:SetAttribute("SeaId", 2)

	local cf = CFrame.lookAt(basePos, basePos + dockDir)
	local brass = Color3.fromRGB(188, 148, 62)
	local copper = Color3.fromRGB(156, 104, 68)
	local slate = Color3.fromRGB(62, 68, 78)
	local stone = Color3.fromRGB(118, 118, 114)
	local accent = safeCol(isl.accentColor, false)
	local idx = isl.index

	ShorelineSwashBuilder.addFlaredPlinth(ctx, model, "LandmarkBase", cf, 36, 36, 6.0, Enum.Material.Cobblestone, stone)

	if idx == 0 then
		-- Sea2_00 Grand Port Hub: Sovereign Compass Rotunda
		local dome = partNoShadow(ctx, model, "RotundaDome", Vector3.new(38, 28, 38), cf * CFrame.new(0, 56, 0), brass, Enum.Material.Metal)
		dome.Shape = Enum.PartType.Ball
		for i = 1, 8 do
			local a = (i / 8) * math.pi * 2
			partNoShadow(ctx, model, "RotundaCol_" .. tostring(i), Vector3.new(52, 4.4, 4.4), cf * CFrame.new(math.cos(a) * 18, 28, math.sin(a) * 18) * CFrame.Angles(0, 0, math.rad(90)), stone, Enum.Material.Marble).Shape =
				Enum.PartType.Cylinder
		end
	elseif idx == 1 then
		-- Sea2_01 Grand Port: Twin Admiralty Crane Towers
		for _, s in ipairs({ -1, 1 }) do
			partNoShadow(ctx, model, "AdmiraltyTower_" .. tostring(s), Vector3.new(12, 104, 12), cf * CFrame.new(s * 20, 54, 0), slate, Enum.Material.Metal)
			partNoShadow(ctx, model, "AdmiraltyArm_" .. tostring(s), Vector3.new(5, 5, 42), cf * CFrame.new(s * 20, 96, -18), brass, Enum.Material.Metal)
		end
		partNoShadow(ctx, model, "AdmiraltySpan", Vector3.new(46, 8, 10), cf * CFrame.new(0, 84, 0), copper, Enum.Material.Metal)
	elseif idx == 2 then
		-- Sea2_02 Copper Docks: Riveted Drydock Arches
		for r = 1, 4 do
			partNoShadow(ctx, model, "DrydockArch_" .. tostring(r), Vector3.new(48, 8, 6), cf * CFrame.new(0, 56, -18 + (r - 1) * 12), copper, Enum.Material.Metal)
			for _, s in ipairs({ -1, 1 }) do
				partNoShadow(ctx, model, "DrydockLeg_" .. tostring(r) .. "_" .. tostring(s), Vector3.new(7, 54, 6), cf * CFrame.new(s * 22, 28, -18 + (r - 1) * 12), slate, Enum.Material.Metal)
			end
		end
	elseif idx == 3 then
		-- Sea2_03 Mist Canal Isle: Dual Lock Lantern Towers
		for _, s in ipairs({ -1, 1 }) do
			partNoShadow(ctx, model, "LockTower_" .. tostring(s), Vector3.new(108, 14, 14), cf * CFrame.new(s * 18, 56, 0) * CFrame.Angles(0, 0, math.rad(90)), stone, Enum.Material.Cobblestone).Shape = Enum.PartType.Cylinder
			partNoShadow(ctx, model, "LockLantern_" .. tostring(s), Vector3.new(10, 12, 10), cf * CFrame.new(s * 18, 114, 0), accent, Enum.Material.Glass).Transparency = 0.28
		end
	elseif idx == 4 then
		-- Sea2_04 Red Reed Quay: Elevated Timber Wharf House
		partNoShadow(ctx, model, "WharfStilts", Vector3.new(34, 24, 28), cf * CFrame.new(0, 14, 0), Color3.fromRGB(92, 62, 42), Enum.Material.WoodPlanks)
		partNoShadow(ctx, model, "WharfHall", Vector3.new(38, 36, 30), cf * CFrame.new(0, 44, 0), Color3.fromRGB(132, 62, 54), Enum.Material.Brick)
		ctx.makeWedge(model, "WharfRoof", Vector3.new(34, 18, 42), cf * CFrame.new(0, 71, 0), slate, Enum.Material.Slate, nil)
	elseif idx == 5 then
		-- Sea2_05 Lantern Reef: Coral Signal Beacon
		local shaft = partNoShadow(ctx, model, "CoralBeacon", Vector3.new(98, 16, 16), cf * CFrame.new(0, 52, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(142, 86, 82), Enum.Material.Slate)
		shaft.Shape = Enum.PartType.Cylinder
		partNoShadow(ctx, model, "CoralCage", Vector3.new(20, 18, 20), cf * CFrame.new(0, 108, 0), brass, Enum.Material.Metal)
	elseif idx == 6 then
		-- Sea2_06 Iron Sea Rig: Offshore Steel Derrick
		for _, sx in ipairs({ -1, 1 }) do
			for _, sz in ipairs({ -1, 1 }) do
				partNoShadow(ctx, model, "RigLeg_" .. tostring(sx) .. "_" .. tostring(sz), Vector3.new(8, 128, 8), cf * CFrame.new(sx * 16, 66, sz * 16), slate, Enum.Material.Metal)
			end
		end
		partNoShadow(ctx, model, "RigDeck", Vector3.new(44, 10, 44), cf * CFrame.new(0, 84, 0), copper, Enum.Material.Metal)
		partNoShadow(ctx, model, "RigCrown", Vector3.new(22, 12, 22), cf * CFrame.new(0, 134, 0), brass, Enum.Material.Metal)
	elseif idx == 7 then
		-- Sea2_07 Glass Sky Citadel: Tri-Spire Glass Citadel
		for i = -1, 1 do
			local h = if i == 0 then 142 else 98
			local sp = partNoShadow(ctx, model, "GlassSpire_" .. tostring(i), Vector3.new(12, h, 12), cf * CFrame.new(i * 18, h * 0.5 + 4, 0), Color3.fromRGB(144, 178, 198), Enum.Material.Glass)
			sp.Transparency = 0.24
		end
	elseif idx == 8 then
		-- Sea2_08 Mirage Colosseum: Tiered Sandstone Ring
		for t = 1, 3 do
			local d = 56 - t * 8
			local ring = partNoShadow(ctx, model, "ColosseumTier_" .. tostring(t), Vector3.new(14, d, d), cf * CFrame.new(0, t * 14, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(186, 158, 118), Enum.Material.Sandstone)
			ring.Shape = Enum.PartType.Cylinder
		end
	elseif idx == 9 then
		-- Sea2_09 Black Ice Fjord: Basalt-Ice Icebreaker Arch
		for _, s in ipairs({ -1, 1 }) do
			partNoShadow(ctx, model, "FjordTooth_" .. tostring(s), Vector3.new(14, 112, 16), cf * CFrame.new(s * 22, 56, 0) * CFrame.Angles(0, 0, s * math.rad(12)), Color3.fromRGB(48, 56, 68), Enum.Material.Basalt)
		end
		partNoShadow(ctx, model, "FjordBridgeIce", Vector3.new(52, 8, 12), cf * CFrame.new(0, 108, 0), Color3.fromRGB(148, 186, 208), Enum.Material.Ice).Transparency = 0.22
	elseif idx == 10 then
		-- Sea2_10 Floating Library: Stacked Archive Monoliths
		for t = 1, 4 do
			partNoShadow(ctx, model, "ArchiveTier_" .. tostring(t), Vector3.new(32 - t * 4, 24, 24 - t * 2), cf * CFrame.new(0, t * 24 - 6, 0) * CFrame.Angles(0, math.rad(t * 14), 0), Color3.fromRGB(108, 98, 124), Enum.Material.Marble)
		end
	elseif idx == 11 then
		-- Sea2_11 Ash War Trench: Armored Artillery Bunker
		partNoShadow(ctx, model, "BunkerCasemate", Vector3.new(44, 32, 34), cf * CFrame.new(0, 18, 0), Color3.fromRGB(58, 52, 52), Enum.Material.Basalt)
		partNoShadow(ctx, model, "BunkerBarrel", Vector3.new(52, 6, 6), cf * CFrame.new(0, 36, -16) * CFrame.Angles(0, math.rad(90), math.rad(18)), slate, Enum.Material.Metal).Shape = Enum.PartType.Cylinder
	elseif idx == 12 then
		-- Sea2_12 Cloud Mirror Atoll: Stepped Brass Pavilion
		for t = 1, 3 do
			partNoShadow(ctx, model, "MirrorTier_" .. tostring(t), Vector3.new(36 - t * 7, 22, 36 - t * 7), cf * CFrame.new(0, t * 22, 0), brass, Enum.Material.Metal)
		end
	elseif idx == 13 then
		-- Sea2_13 Thorn Vault Isle: Briar-Iron Cloister
		for i = 1, 6 do
			local a = (i / 6) * math.pi * 2
			partNoShadow(ctx, model, "BriarFang_" .. tostring(i), Vector3.new(8, 96, 8), cf * CFrame.new(math.cos(a) * 20, 48, math.sin(a) * 20) * CFrame.Angles(0, a, math.rad(-14)), Color3.fromRGB(52, 64, 52), Enum.Material.Metal)
		end
	else
		-- Sea2_14 Sunken Crown Court: Sovereign Crown Obelisk
		partNoShadow(ctx, model, "CrownCourtBase", Vector3.new(42, 18, 42), cf * CFrame.new(0, 12, 0), stone, Enum.Material.Marble)
		partNoShadow(ctx, model, "CrownCourtSpire", Vector3.new(18, 126, 18), cf * CFrame.new(0, 82, 0), brass, Enum.Material.Metal)
	end

	CollectionService:AddTag(model, "IslandHeroLandmark")
	ShorelineSwashBuilder.applyHeroSlimLod(model)
	model.Parent = parent
	return model
end

function Sea2LandmarksBuilder.buildPhenomenonLandmark(ctx: WorldCtx, parent: Instance, entry: IslandCoordinateAtlas.AtlasIslandEntry): Model
	local m = Instance.new("Model")
	m.Name = "Sea2Phenomenon_" .. entry.id
	local cf = CFrame.new(entry.center)
	ShorelineSwashBuilder.addFlaredPlinth(ctx, m, entry.id, cf, 44, 44, 6.0, Enum.Material.Slate, Color3.fromRGB(72, 74, 84))
	if entry.id == "Sea2_P1" then
		-- Merchant Zeppelin gondola + hull
		partNoShadow(ctx, m, "AirshipHull", Vector3.new(38, 36, 98), cf * CFrame.new(0, 68, 0), Color3.fromRGB(142, 114, 78), Enum.Material.Fabric).Shape = Enum.PartType.Ball
		partNoShadow(ctx, m, "AirshipGondola", Vector3.new(18, 14, 42), cf * CFrame.new(0, 38, 0), Color3.fromRGB(98, 68, 44), Enum.Material.WoodPlanks)
	elseif entry.id == "Sea2_P2" then
		partNoShadow(ctx, m, "WarshipWreck", Vector3.new(28, 22, 86), cf * CFrame.new(0, 16, 0) * CFrame.Angles(math.rad(12), 0, math.rad(18)), Color3.fromRGB(68, 64, 58), Enum.Material.WoodPlanks)
	elseif entry.id == "Sea2_P3" then
		partNoShadow(ctx, m, "StarCraterBasin", Vector3.new(8, 86, 86), cf * CFrame.new(0, 8, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(168, 184, 198), Enum.Material.Glass).Shape = Enum.PartType.Cylinder
	else
		partNoShadow(ctx, m, "PendulumVaultTower", Vector3.new(36, 152, 36), cf * CFrame.new(0, 78, 0), Color3.fromRGB(184, 146, 58), Enum.Material.Metal)
	end
	CollectionService:AddTag(m, "IslandHeroLandmark")
	ShorelineSwashBuilder.applyHeroSlimLod(m)
	m.Parent = parent
	return m
end

return Sea2LandmarksBuilder
