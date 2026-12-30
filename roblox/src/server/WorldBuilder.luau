--!strict
-- First Sea World Builder Façade (< 650 LOC):
--   * Orchestrates modular builders under Server/World/:
--       HarborBuilder, LighthouseSanctumBuilder, FoundryBuilder,
--       NaturePropBuilder, PhenomenaBuilder, IslandLandmarksBuilder
--   * 21 Permanent Organic Islands (#0 Sanctuary Hub + #1..#20 Lv 1 -> 1,850)
--   * Preserves all WorldBuilder public exports, SAFE_PIER_ZONES, FogEnd = 18000,
--     Atmosphere Density = 0.14, SkyBeaconPillar, MaxDistance = 4500, and atlas checks.

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CombatStyleRegistry = require(Shared:WaitForChild("CombatStyleRegistry"))
local IslandCoordinateAtlas = require(Shared:WaitForChild("IslandCoordinateAtlas"))
local Islands = require(Shared:WaitForChild("Islands"))
local PbrPalette = require(Shared:WaitForChild("PbrPalette"))
local QuestGiverAtlas = require(Shared:WaitForChild("QuestGiverAtlas"))
local Remotes = require(Shared:WaitForChild("Remotes"))

local IslandSpawnService = require(script.Parent:WaitForChild("IslandSpawnService"))
local MaterialRegistryService = require(script.Parent:WaitForChild("MaterialRegistryService"))
local NpcRigBuilder = require(script.Parent:WaitForChild("NpcRigBuilder"))
local SeaMapBoardService = require(script.Parent:WaitForChild("SeaMapBoardService"))

local WorldDir = script.Parent:WaitForChild("World")
local FoundryBuilder = require(WorldDir:WaitForChild("FoundryBuilder"))
local HarborBuilder = require(WorldDir:WaitForChild("HarborBuilder"))
local IslandLandmarksBuilder = require(WorldDir:WaitForChild("IslandLandmarksBuilder"))
local LighthouseSanctumBuilder = require(WorldDir:WaitForChild("LighthouseSanctumBuilder"))
local NaturePropBuilder = require(WorldDir:WaitForChild("NaturePropBuilder"))
local PhenomenaBuilder = require(WorldDir:WaitForChild("PhenomenaBuilder"))
local Sea2LandmarksBuilder = require(WorldDir:WaitForChild("Sea2LandmarksBuilder"))
local Sea3LandmarksBuilder = require(WorldDir:WaitForChild("Sea3LandmarksBuilder"))
local ShorelineSwashBuilder = require(WorldDir:WaitForChild("ShorelineSwashBuilder"))

local WorldBuilder = {}

-- Populated during build() so EnemyAIServer & WildHerbTreeService know exact coordinates
WorldBuilder.ISLAND_MOB_SPAWNS = {} :: { [number]: { Vector3 } }
WorldBuilder.ISLAND_BOSS_SPAWNS = {} :: { [number]: Vector3 }
WorldBuilder.FRUIT_SPAWN_TREES = {} :: { Vector3 }
WorldBuilder.SAFE_PIER_ZONES = {} :: { [number]: { center: Vector3, radius: number } }
WorldBuilder.TITAN_TURTLE_SHRINE = nil :: { model: Model, origin: Vector3, rightDir: Vector3, dockDir: Vector3 }?
WorldBuilder.onChestOpened = nil :: ((player: Player, tier: string, verits: number, tarots: number) -> ())?

local function evalCatmullRom(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, u: number): Vector3
	local u2 = u * u
	local u3 = u2 * u
	local t0 = p1 * 2
	local t1 = (p2 - p0) * u
	local t2 = (p0 * 2 - p1 * 5 + p2 * 4 - p3) * u2
	local t3 = (p1 * 3 - p0 - p2 * 3 + p3) * u3
	return (t0 + t1 + t2 + t3) * 0.5
end

local function sampleClosedCatmullRom(pts: { Vector3 }, phase: number): Vector3
	local wrapped = phase % 4
	local seg = math.floor(wrapped)
	local u = wrapped - seg
	local p0 = pts[((seg - 1) % 4) + 1]
	local p1 = pts[(seg % 4) + 1]
	local p2 = pts[((seg + 1) % 4) + 1]
	local p3 = pts[((seg + 2) % 4) + 1]
	return evalCatmullRom(p0, p1, p2, p3, u)
end

function WorldBuilder.updateTitanTurtleShrine(t: number)
	local s = WorldBuilder.TITAN_TURTLE_SHRINE
	if not s or not s.model or not s.model.Parent then return end
	local pts = {
		s.origin - s.rightDir * 6.0 + Vector3.new(0, 0.8, 0),
		s.origin + s.dockDir * 2.2 + Vector3.new(0, -0.4, 0),
		s.origin + s.rightDir * 6.0 + Vector3.new(0, 0.8, 0),
		s.origin - s.dockDir * 2.2 + Vector3.new(0, -0.4, 0),
	}
	local phase = (t * 0.14) % 4
	local target = sampleClosedCatmullRom(pts, phase)
	local ahead = sampleClosedCatmullRom(pts, phase + 0.06)
	local tangent = Vector3.new(ahead.X - target.X, 0, ahead.Z - target.Z)
	local heading = if tangent.Magnitude > 1e-3 then tangent.Unit else s.dockDir
	s.model:PivotTo(CFrame.lookAt(target, target + heading))
end

function WorldBuilder.spawnBoat(tierIdOrIslandId: string, spawnCFrameOrBoatId: any, owner: Player?): Model? return HarborBuilder.spawnBoat(script.Parent, tierIdOrIslandId, spawnCFrameOrBoatId, owner) end

local NO_SHADOW_EXACT: { [string]: boolean } = {
	Door = true,
	WindowFront = true,
	WindowSide = true,
	LampPost = true,
	LampBulb = true,
	Pillar = true,
	PierPiling = true,
	Post = true,
	PostB = true,
	TowerPost = true,
	RoofPeak = true,
	PalmTrunk = true,
	PalmFrond = true,
	PineTier = true,
	SakuraCanopy = true,
	SporeBranch = true,
	SporeCap = true,
	SporeCapSmall = true,
	TreeCanopyMain = true,
	TreeCanopyTop = true,
	TreeCanopySide = true,
}

local function shouldDisableShadow(name: string): boolean
	return NO_SHADOW_EXACT[name] == true
		or string.sub(name, 1, 11) == "HarborCrate"
		or string.sub(name, 1, 14) == "CaveStalagmite"
		or string.sub(name, 1, 10) == "BiomeShrub"
		or string.sub(name, 1, 12) == "SlateOutcrop"
		or string.sub(name, 1, 11) == "HangingVine"
		or string.sub(name, 1, 7) == "Boulder"
end

local function isLowLodProp(name: string): boolean return string.sub(name, 1, 10) == "BiomeShrub" or string.sub(name, 1, 12) == "SlateOutcrop" or string.sub(name, 1, 11) == "HangingVine" or string.sub(name, 1, 11) == "HarborCrate" end

local MATERIAL_PRESETS: { [Enum.Material]: string } = {
	[Enum.Material.WoodPlanks] = "TarosAgedTimber",
	[Enum.Material.Wood] = "TarosAgedTimber",
	[Enum.Material.Slate] = "TarosWeatheredSlate",
	[Enum.Material.Cobblestone] = "TarosCarvedStone",
	[Enum.Material.Metal] = "TarosForgedSteel",
	[Enum.Material.Fabric] = "TarosSailCanvas",
	[Enum.Material.Marble] = "TarosMarbleTemple",
	[Enum.Material.Brick] = "TarosVictorianBrick",
	[Enum.Material.LeafyGrass] = "TarosBiomeLeaf",
	[Enum.Material.Basalt] = "TarosVolcanicBasalt",
	[Enum.Material.Ice] = "TarosGlacierIce",
	[Enum.Material.SmoothPlastic] = "TarosWarmPlaster",
}

local _activeIslandLights = 0
local MAX_ISLAND_LIGHTS = 4

local function makePart(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	local safeMat = if PbrPalette.isSafeBasePartMaterial(material) then material else Enum.Material.Slate
	local preset = MATERIAL_PRESETS[safeMat]
	if preset then
		PbrPalette.applySurface(p, preset, color)
	else
		p.Material = safeMat
		p.Color = PbrPalette.clampAlbedo(color, false)
	end
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if shouldDisableShadow(name) then p.CastShadow = false end
	if isLowLodProp(name) then CollectionService:AddTag(p, "LowLodProp") end
	p.Parent = parent
	return p
end

local function makeWedge(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material, presetOverride: string?): WedgePart
	local w = Instance.new("WedgePart")
	w.Name = name
	w.Size = size
	w.CFrame = cf
	local safeMat = if PbrPalette.isSafeBasePartMaterial(material) then material else Enum.Material.Slate
	local preset = presetOverride or MATERIAL_PRESETS[safeMat]
	if preset then
		PbrPalette.applySurface(w, preset, color)
	else
		w.Material = safeMat
		w.Color = PbrPalette.clampAlbedo(color, false)
	end
	w.Anchored = true
	w.TopSurface = Enum.SurfaceType.Smooth
	w.BottomSurface = Enum.SurfaceType.Smooth
	if shouldDisableShadow(name) then w.CastShadow = false end
	w.Parent = parent
	return w
end

local function attachBudgetLight(parent: BasePart, color: Color3, range: number, brightness: number)
	if _activeIslandLights >= MAX_ISLAND_LIGHTS then return end
	_activeIslandLights += 1
	local pl = Instance.new("PointLight")
	pl.Color = PbrPalette.clampAlbedo(color, false)
	pl.Range = math.min(range, 20)
	pl.Brightness = math.min(brightness, 1.0)
	pl.Shadows = false
	CollectionService:AddTag(pl, "IslandLampLight")
	pl.Parent = parent
end

local function addPrompt(parent: BasePart, actionText: string, objectText: string, stationKey: string, extra: { [string]: any }?)
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = actionText
	prompt.ObjectText = objectText
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonY
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 16
	prompt.RequiresLineOfSight = false
	prompt.Parent = parent
	prompt.Triggered:Connect(function(player: Player)
		local payload: { [string]: any } = { station = stationKey, stationPos = parent.Position }
		if extra then
			for k, v in pairs(extra) do
				payload[k] = v
			end
		end
		Remotes.getEvent("OpenStation"):FireClient(player, payload)
	end)
end

local function addStreetLamp(parent: Instance, pos: Vector3, glowColor: Color3)
	makePart(parent, "LampPost", Vector3.new(0.7, 11, 0.7), CFrame.new(pos + Vector3.new(0, 5.5, 0)), Color3.fromRGB(48, 52, 60), Enum.Material.Metal)
	local bulbCol = PbrPalette.clampAlbedo(glowColor, false)
	local bulb = makePart(parent, "LampBulb", Vector3.new(1.5, 1.7, 1.5), CFrame.new(pos + Vector3.new(0, 11.4, 0)), bulbCol, Enum.Material.SmoothPlastic)
	bulb.Reflectance = 0.08
	attachBudgetLight(bulb, bulbCol, 18, 0.95)
end

local function addMarketStall(parent: Instance, name: string, cf: CFrame, awningColor: Color3)
	local model = Instance.new("Model")
	model.Name = name
	model.Parent = parent
	makePart(model, "Counter", Vector3.new(10, 3.2, 4.2), cf * CFrame.new(0, 1.6, 0), Color3.fromRGB(104, 72, 46), Enum.Material.WoodPlanks)
	for _, sx in ipairs({ -4.5, 4.5 }) do
		makePart(model, "Post", Vector3.new(0.7, 9.5, 0.7), cf * CFrame.new(sx, 4.75, -1.6), Color3.fromRGB(82, 54, 32), Enum.Material.WoodPlanks)
		makePart(model, "PostB", Vector3.new(0.7, 9.5, 0.7), cf * CFrame.new(sx, 4.75, 1.6), Color3.fromRGB(82, 54, 32), Enum.Material.WoodPlanks)
	end
	makePart(model, "Awning", Vector3.new(11.4, 0.8, 6.2), cf * CFrame.new(0, 9.8, 0) * CFrame.Angles(math.rad(10), 0, 0), awningColor, Enum.Material.Fabric)
end

local worldCtx: any = {
	makePart = makePart,
	makeWedge = makeWedge,
	addPrompt = addPrompt,
	attachBudgetLight = attachBudgetLight,
	addStreetLamp = addStreetLamp,
	addMarketStall = addMarketStall,
	getOnChestOpened = function() return WorldBuilder.onChestOpened end,
}
worldCtx.sculptOrganicLobe = function(parent: Instance, center: Vector3, baseRadius: number, seed: number, topColor: Color3, shoreColor: Color3, topMat: Enum.Material)
	NaturePropBuilder.sculptOrganicLobe(worldCtx, parent, center, baseRadius, seed, topColor, shoreColor, topMat)
end

local function getBuildingStyle(islIndex: number): (string, string, Enum.Material, Enum.Material)
	if islIndex == 1 or islIndex == 2 or islIndex == 3 or islIndex == 17 then
		return "TarosVictorianBrick", "TarosWeatheredSlate", Enum.Material.Brick, Enum.Material.Slate
	elseif islIndex == 4 or islIndex == 6 or islIndex == 7 or islIndex == 8 or islIndex == 12 then
		return "TarosWarmPlaster", "TarosVictorianBrick", Enum.Material.SmoothPlastic, Enum.Material.Brick
	elseif islIndex == 5 or islIndex == 9 or islIndex == 10 or islIndex == 20 then
		return "TarosMarbleTemple", "TarosWeatheredSlate", Enum.Material.Marble, Enum.Material.Slate
	elseif islIndex == 11 or islIndex == 13 or islIndex == 14 or islIndex == 15 or islIndex == 19 then
		return "TarosWeatheredSlate", if islIndex == 14 then "TarosGlacierIce" else "TarosVolcanicBasalt", Enum.Material.Slate, if islIndex == 14 then Enum.Material.Ice else Enum.Material.Basalt
	else
		return "TarosAgedTimber", "TarosWeatheredSlate", Enum.Material.WoodPlanks, Enum.Material.Slate
	end
end

local function addBuilding(parent: Instance, name: string, cf: CFrame, w: number, h: number, d: number, wallCol: Color3, roofCol: Color3, trimCol: Color3, wPreset: string, rPreset: string, wMat: Enum.Material, rMat: Enum.Material)
	local model = Instance.new("Model")
	model.Name = name
	ShorelineSwashBuilder.disablePropLod(model)
	model.Parent = parent
	ShorelineSwashBuilder.addFlaredPlinth(worldCtx, model, name, cf, w, d, 4.8, Enum.Material.Cobblestone, Color3.fromRGB(92, 94, 102))
	local walls = makePart(model, "Walls", Vector3.new(w, h, d), cf * CFrame.new(0, 2.2 + h * 0.5, 0), wallCol, wMat)
	PbrPalette.applySurface(walls, wPreset, wallCol)
	ShorelineSwashBuilder.addWeatheringDecal(walls, Enum.NormalId.Front, 0.65, Color3.fromRGB(58, 60, 56))
	for _, sx in ipairs({ -1, 1 }) do
		for _, sz in ipairs({ -1, 1 }) do
			makePart(model, "Pillar", Vector3.new(1.2, h + 0.4, 1.2), cf * CFrame.new(sx * (w * 0.5), 2.2 + h * 0.5, sz * (d * 0.5)), trimCol, Enum.Material.Wood)
		end
	end
	local roofY, roofLen, roofHalfW, roofH = 2.2 + h, d + 2.4, (w + 2.6) * 0.5, math.clamp(w * 0.28, 3.8, 7.2)
	for _, side in ipairs({ -1, 1 }) do
		makeWedge(
			model,
			if side < 0 then "RoofSlopeL" else "RoofSlopeR",
			Vector3.new(roofLen, roofH, roofHalfW),
			cf * CFrame.new(side * roofHalfW * 0.5, roofY + roofH * 0.5, 0) * CFrame.Angles(0, if side < 0 then math.pi / 2 else -math.pi / 2, 0),
			roofCol,
			rMat,
			rPreset
		)
		local eave = makePart(model, if side < 0 then "EaveTrimL" else "EaveTrimR", Vector3.new(0.55, 0.75, roofLen + 0.2), cf * CFrame.new(side * (roofHalfW - 0.15), roofY + 0.2, 0), trimCol, Enum.Material.Wood)
		eave.CastShadow = false
	end
	makePart(model, "RidgeBeam", Vector3.new(0.95, 0.95, roofLen + 0.6), cf * CFrame.new(0, roofY + roofH - 0.1, 0), trimCol, Enum.Material.Wood).CastShadow = false
	local chimney = makePart(model, "Chimney", Vector3.new(2.2, roofH * 0.85 + 2.2, 2.2), cf * CFrame.new(w * 0.28, roofY + roofH * 0.62, d * 0.24), Color3.fromRGB(94, 90, 96), Enum.Material.Brick)
	PbrPalette.applySurface(chimney, "TarosVictorianBrick", Color3.fromRGB(94, 90, 96))
	chimney.CastShadow = false
	makePart(model, "Door", Vector3.new(4.2, 7.2, 0.6), cf * CFrame.new(0, 5.8, -d * 0.5 - 0.1), Color3.fromRGB(82, 52, 32), Enum.Material.WoodPlanks)
	for _, sx in ipairs({ -1, 1 }) do
		makePart(model, "WindowFront", Vector3.new(3.2, 3.4, 0.5), cf * CFrame.new(sx * (w * 0.3), 2.2 + h * 0.58, -d * 0.5 - 0.1), Color3.fromRGB(212, 182, 118), Enum.Material.SmoothPlastic).Reflectance = 0.12
		makePart(model, "WindowSide", Vector3.new(0.5, 3.4, 3.2), cf * CFrame.new(sx * (w * 0.5 + 0.1), 2.2 + h * 0.58, 0), Color3.fromRGB(212, 182, 118), Enum.Material.SmoothPlastic).Reflectance = 0.12
	end
end

local function populateSanctuaryHub(hubFolder: Instance, isl: Islands.IslandDef)
	local groundY = 2.3
	local floor = makePart(hubFolder, "SanctuaryPlaza", Vector3.new(1.2, 110, 110), CFrame.new(isl.center + Vector3.new(0, groundY + 0.3, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(212, 206, 194), Enum.Material.Marble)
	floor.Shape = Enum.PartType.Cylinder
	CollectionService:AddTag(floor, "PbrHeroStone")
	for p = 1, 8 do
		local ang = (p / 8) * math.pi * 2
		local pPos = isl.center + Vector3.new(math.cos(ang) * 44, groundY, math.sin(ang) * 44)
		makePart(hubFolder, "TemplePillar_" .. tostring(p), Vector3.new(24, 4.2, 4.2), CFrame.new(pPos + Vector3.new(0, 12, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(212, 206, 194), Enum.Material.Marble).Shape =
			Enum.PartType.Cylinder
		PbrPalette.applySurface(makePart(hubFolder, "PillarCap_" .. tostring(p), Vector3.new(5.6, 2.2, 5.6), CFrame.new(pPos + Vector3.new(0, 24.5, 0)), Color3.fromRGB(194, 152, 62), Enum.Material.Metal), "TarosBrushedBrass")
		addStreetLamp(hubFolder, isl.center + Vector3.new(math.cos(ang) * 58, groundY, math.sin(ang) * 58), Color3.fromRGB(217, 188, 118))
	end
	local ring = makePart(hubFolder, "TempleCrown", Vector3.new(3.5, 92, 92), CFrame.new(isl.center + Vector3.new(0, groundY + 26.5, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(194, 152, 62), Enum.Material.Metal)
	PbrPalette.applySurface(ring, "TarosBrushedBrass")
	CollectionService:AddTag(ring, "PbrHeroMetal")
	ring.Shape = Enum.PartType.Cylinder

	for t = 1, 12 do
		local ang = (t / 12) * math.pi * 2 + 0.15
		NaturePropBuilder.addScenicTree(worldCtx, hubFolder, isl.center + Vector3.new(math.cos(ang) * 86, groundY, math.sin(ang) * 86), Color3.fromRGB(62, 138, 86), 1.15, 0)
	end
	NaturePropBuilder.addBiomeFloraProps(worldCtx, hubFolder, isl, groundY, isl.center)

	local npcSpecs = {
		{
			name = "Herb Gacha Dealer",
			title = "RANDOM SPIRIT HERB (V|)",
			pos = Vector3.new(-28, groundY, -18),
			station = "FruitGacha",
			col = Color3.fromRGB(162, 98, 206),
		},
		{
			name = "Grand Chronicler Hayes",
			title = "FIRST-SEA HUB QUESTS [E]",
			pos = Vector3.new(28, groundY, -18),
			station = "QuestGiver",
			col = Color3.fromRGB(208, 178, 102),
		},
		{
			name = "Spirit Herb Trader",
			title = "STOCK (V|) & PERM",
			pos = Vector3.new(-28, groundY, 22),
			station = "FruitTrader",
			col = Color3.fromRGB(206, 170, 58),
		},
		{
			name = "Stat Refund Mystic",
			title = "REFUND STATS (2,500 TAROTS)",
			pos = Vector3.new(28, groundY, 22),
			station = "StatRefund",
			col = Color3.fromRGB(204, 118, 48),
		},
		{
			name = "Safe-Zone Trading Table",
			title = "TRADE HERBS & CATALYSTS",
			pos = Vector3.new(0, groundY, 32),
			station = "TradingTable",
			col = Color3.fromRGB(78, 176, 118),
		},
		{
			name = "Title Specialist",
			title = "EQUIP TITLES (158) [E]",
			pos = Vector3.new(0, groundY, -32),
			station = "TitleSpecialist",
			col = Color3.fromRGB(206, 176, 84),
		},
		{
			name = "Combat Style Master",
			title = "SWAP OWNED STYLES [E]",
			pos = Vector3.new(-36, groundY, 2),
			station = "CombatStyleTrainer",
			col = Color3.fromRGB(208, 126, 62),
		},
		{
			name = "Lineage Herald & Relic Curator",
			title = "RACES (150 𝕋) & BOUND RELICS [E]",
			pos = Vector3.new(36, groundY, 2),
			station = "RaceAndArtifacts",
			col = Color3.fromRGB(162, 128, 206),
		},
		{
			name = "Aura Contract & Order Broker",
			title = "SECRET ORDERS & BOUNTIES [E]",
			pos = Vector3.new(-16, groundY, -34),
			station = "SecretOrder",
			col = Color3.fromRGB(186, 76, 86),
		},
	}
	for _, spec in ipairs(npcSpecs) do
		local npcPos = isl.center + spec.pos
		addMarketStall(hubFolder, spec.name .. "_Kiosk", CFrame.lookAt(npcPos + (npcPos - isl.center).Unit * 4, isl.center), spec.col)
		local rig = NpcRigBuilder.buildRig({
			name = spec.name,
			title = spec.title,
			position = npcPos,
			skinColor = Color3.fromRGB(210, 188, 176),
			torsoColor = Color3.fromRGB(36, 32, 56),
			limbColor = Color3.fromRGB(26, 24, 42),
			accentColor = spec.col,
			eyeColor = spec.col,
			cloakColor = Color3.fromRGB(24, 20, 44),
			hasCrown = true,
			anchored = true,
		})
		rig.Parent = hubFolder
		if rig.PrimaryPart then addPrompt(rig.PrimaryPart, "Interact", spec.name, spec.station, { islandIndex = 0 }) end
	end

	-- #0 Tarot Sanctuary Consensual Sparring Ring Pad (Wave 2 SparringAndPresetsService!)
	HarborBuilder.buildSparringRingPad(worldCtx, hubFolder, isl.center + Vector3.new(54, groundY, 44), "tarot_sanctuary", 1, "Sanctuary Sparring Ring")

	do
		local socMod = script.Parent:FindFirstChild("SocialCodexService")
		if socMod then
			local ok, socSvc = pcall(require, socMod)
			if ok and socSvc and type((socSvc :: any).spawnTrainingDummy) == "function" then
				local socAny: any = socSvc
				socAny.spawnTrainingDummy(hubFolder, isl.center + Vector3.new(18, groundY, -34))
			end
		end
	end

	makePart(hubFolder, "TopAuraPlinth", Vector3.new(16, 4.5, 16), CFrame.new(isl.center + Vector3.new(0, groundY + 2.25, 0)), Color3.fromRGB(204, 168, 66), Enum.Material.Marble).CastShadow = true
	NpcRigBuilder.buildRig({
		name = "Top Aura Sovereign",
		title = "GLOBAL AURA LEADERBOARD",
		position = isl.center + Vector3.new(0, groundY + 4.8, 0),
		scale = 1.75,
		skinColor = Color3.fromRGB(212, 184, 98),
		torsoColor = Color3.fromRGB(194, 152, 62),
		limbColor = Color3.fromRGB(172, 134, 48),
		accentColor = Color3.fromRGB(216, 194, 108),
		eyeColor = Color3.fromRGB(217, 212, 198),
		hasCrown = true,
		anchored = true,
	}).Parent =
		hubFolder
end

local function populateIslandTownAndNature(folder: Instance, isl: Islands.IslandDef, groundY: number)
	local toCenter = Vector3.new(-isl.center.X, 0, -isl.center.Z)
	local dockDir = if toCenter.Magnitude > 1 then toCenter.Unit else Vector3.new(0, 0, -1)
	local rightDir = Vector3.new(-dockDir.Z, 0, dockDir.X)
	local r, elevOffset, isFloating = isl.radius, groundY - 2.3, isl.shape == "FloatingArchipelago"
	local leafCol = NaturePropBuilder.getBiomeLeafColor(isl)
	local plazaPos = isl.center + dockDir * (if isFloating then r * 0.30 else r * 0.44) + Vector3.new(0, groundY + 0.15, 0)

	CollectionService:AddTag(makePart(folder, "TownPlaza", Vector3.new(44, 0.5, 34), CFrame.lookAt(plazaPos, plazaPos - dockDir), Color3.fromRGB(124, 122, 118), Enum.Material.Cobblestone), "PbrHeroStone")
	local wp, rp, wm, rm = getBuildingStyle(isl.index)
	local wCol, rCol, tCol = isl.topColor:Lerp(Color3.fromRGB(196, 188, 170), 0.65), isl.accentColor:Lerp(Color3.fromRGB(64, 68, 78), 0.60), Color3.fromRGB(92, 64, 42)
	local leftH, rightH = plazaPos - rightDir * 28 - dockDir * 6, plazaPos + rightDir * 28 - dockDir * 4
	addBuilding(folder, "TownHall", CFrame.lookAt(leftH, plazaPos), 20, 13, 16, wCol, rCol, tCol, wp, rp, wm, rm)
	addBuilding(folder, "HarborTavern", CFrame.lookAt(rightH, plazaPos), 18, 12, 15, wCol:Lerp(Color3.fromRGB(186, 168, 144), 0.4), rCol, tCol, wp, rp, wm, rm)
	addBuilding(folder, "GuildOutpost", CFrame.lookAt(isl.center + rightDir * (r * (if isFloating then 0.34 else 0.42)) + Vector3.new(0, groundY, 0), isl.center + Vector3.new(0, groundY, 0)), 16, 11, 14, wCol, rCol, tCol, wp, rp, wm, rm)

	-- Unique architectural hero silhouette per progression island (#1..#20)
	local landmarkPos = isl.center + rightDir * (r * (if isFloating then 0.38 else 0.50)) - dockDir * (r * 0.24) + Vector3.new(0, groundY, 0)
	IslandLandmarksBuilder.buildHeroLandmark(worldCtx, folder, isl, landmarkPos, dockDir)

	addMarketStall(folder, "QuestKiosk", CFrame.lookAt(plazaPos - rightDir * 12 + dockDir * 4, plazaPos), Color3.fromRGB(48, 88, 152))
	addMarketStall(folder, "WeaponTraderStall", CFrame.lookAt(plazaPos + rightDir * 12 + dockDir * 4, plazaPos), isl.accentColor)
	local warmLamp = Color3.fromRGB(217, 188, 118)
	addStreetLamp(folder, plazaPos - rightDir * 18 + dockDir * 12, warmLamp)
	addStreetLamp(folder, plazaPos + rightDir * 18 + dockDir * 12, warmLamp)
	addStreetLamp(folder, plazaPos - rightDir * 18 - dockDir * 12, warmLamp)
	addStreetLamp(folder, plazaPos + rightDir * 18 - dockDir * 12, warmLamp)
	for c = 1, 4 do
		makePart(
			folder,
			"HarborCrate_" .. tostring(c),
			Vector3.new(3.0, 3.0, 3.0),
			CFrame.new(plazaPos + dockDir * 14 + rightDir * ((c - 2.5) * 4.2) + Vector3.new(0, 1.5, 0)) * CFrame.Angles(0, c * 0.4, 0),
			Color3.fromRGB(108, 76, 48),
			Enum.Material.WoodPlanks
		)
	end

	for t = 1, 10 do
		local ang = (t / 10) * math.pi * 2 + (isl.seed * 0.19)
		local tp = isl.center + Vector3.new(math.cos(ang) * r * ((if isFloating then 0.42 else 0.55) + (t % 2) * 0.14), groundY, math.sin(ang) * r * ((if isFloating then 0.42 else 0.55) + (t % 2) * 0.14))
		if (tp - plazaPos).Magnitude > 26 then NaturePropBuilder.addScenicTree(worldCtx, folder, tp, leafCol, 0.9 + (t % 3) * 0.18, isl.index) end
	end
	local hd = r * (if isFloating then 0.44 else 0.56)
	NaturePropBuilder.addHerbSpawnTree(worldCtx, folder, isl.center + rightDir * hd + Vector3.new(0, groundY, 0), leafCol, isl.index, WorldBuilder.FRUIT_SPAWN_TREES)
	NaturePropBuilder.addHerbSpawnTree(worldCtx, folder, isl.center - rightDir * hd + Vector3.new(0, groundY, 0), leafCol, isl.index, WorldBuilder.FRUIT_SPAWN_TREES)
	NaturePropBuilder.addBiomeFloraProps(worldCtx, folder, isl, groundY, plazaPos)

	local towerPos = isl.center - rightDir * (r * (if isFloating then 0.36 else 0.46)) + dockDir * (r * 0.14) + Vector3.new(0, groundY, 0)
	local chestTiers = {
		{
			tier = "Bronze",
			col = Color3.fromRGB(168, 108, 54),
			verits = 400 + isl.index * 180,
			tarots = 0,
			pos = leftH + rightDir * 12 + Vector3.new(0, 1.4, 0),
			respawn = 90,
		},
		{
			tier = "Silver",
			col = Color3.fromRGB(184, 192, 206),
			verits = 900 + isl.index * 360,
			tarots = 5,
			pos = towerPos + dockDir * 9 + Vector3.new(0, 1.4, 0),
			respawn = 150,
		},
		{
			tier = "Gold",
			col = Color3.fromRGB(204, 166, 56),
			verits = 2000 + isl.index * 720,
			tarots = 18,
			pos = isl.center - dockDir * (r * (if isFloating then 0.34 else 0.52)) + rightDir * 14 + Vector3.new(0, 12.2 + elevOffset, 0),
			respawn = 240,
		},
	}
	for _, ch in ipairs(chestTiers) do
		local chest = makePart(folder, ch.tier .. "Chest", Vector3.new(3.6, 2.4, 2.6), CFrame.new(ch.pos), ch.col, Enum.Material.Metal)
		PbrPalette.applySurface(chest, if ch.tier == "Gold" then "TarosBrushedBrass" else "TarosForgedSteel", ch.col)
		local lid = makePart(folder, ch.tier .. "ChestTrim", Vector3.new(3.8, 0.5, 2.8), CFrame.new(ch.pos + Vector3.new(0, 1.1, 0)), Color3.fromRGB(48, 36, 28), Enum.Material.WoodPlanks)
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText, prompt.ObjectText = "Open " .. ch.tier .. " Chest", string.format("+%d V|%s", ch.verits, if ch.tarots > 0 then (" +" .. tostring(ch.tarots) .. " Tarots") else "")
		prompt.KeyboardKeyCode, prompt.GamepadKeyCode, prompt.HoldDuration, prompt.MaxActivationDistance, prompt.RequiresLineOfSight = Enum.KeyCode.E, Enum.KeyCode.ButtonY, 0.25, 12, false
		prompt.Parent = chest
		local onCd = false
		prompt.Triggered:Connect(function(player: Player)
			if onCd then return end
			onCd, chest.Transparency, lid.Transparency, prompt.Enabled = true, 0.85, 0.85, false
			if WorldBuilder.onChestOpened then WorldBuilder.onChestOpened(player, ch.tier, ch.verits, ch.tarots) end
			task.delay(ch.respawn, function()
				if chest.Parent then
					chest.Transparency, lid.Transparency, prompt.Enabled, onCd = 0, 0, true, false
				end
			end)
		end)
	end

	if isl.index == 1 or isl.index == 6 or isl.index == 12 or isl.index == 20 then
		local portalPos = plazaPos - dockDir * 16 + Vector3.new(0, 5.5, 0)
		makePart(folder, "PortalPillarL", Vector3.new(2.2, 12, 2.2), CFrame.new(portalPos - rightDir * 5.2), Color3.fromRGB(206, 202, 214), Enum.Material.Marble)
		makePart(folder, "PortalPillarR", Vector3.new(2.2, 12, 2.2), CFrame.new(portalPos + rightDir * 5.2), Color3.fromRGB(206, 202, 214), Enum.Material.Marble)
		local arch = makePart(folder, "PortalArch", Vector3.new(13, 2.2, 2.6), CFrame.new(portalPos + Vector3.new(0, 6.2, 0)), Color3.fromRGB(194, 152, 62), Enum.Material.Metal)
		PbrPalette.applySurface(arch, "TarosBrushedBrass")
		CollectionService:AddTag(arch, "PbrHeroMetal")
		local gate = makePart(folder, "AstralGate", Vector3.new(8.5, 10.5, 0.8), CFrame.lookAt(portalPos, plazaPos), Color3.fromRGB(78, 168, 198), Enum.Material.SmoothPlastic)
		gate.Transparency, gate.Reflectance, gate.CanCollide = 0.38, 0.12, false
		addPrompt(gate, "Astral Warp", "JourneyMap Fast-Travel Gate", "JourneyMap", { islandIndex = isl.index })
	end
end

local function addSkyBeacon(folder: Instance, isl: Islands.IslandDef, groundY: number)
	local accent = PbrPalette.clampAlbedo(isl.accentColor)
	local pillarH = 68
	local pillarPos = isl.center + Vector3.new(0, groundY + pillarH * 0.5, if isl.index == 0 then -52 else 0)
	local pillar = makePart(folder, "SkyBeaconPillar", Vector3.new(4.2, pillarH, 4.2), CFrame.new(pillarPos), accent, Enum.Material.Marble)
	PbrPalette.applySurface(pillar, "TarosMarbleTemple", accent)
	pillar.CanCollide, pillar.CastShadow = false, false

	local beacon = makePart(folder, "SkyBeacon", Vector3.new(1, 1, 1), CFrame.new(pillarPos + Vector3.new(0, pillarH * 0.5 + 4, 0)), accent, Enum.Material.SmoothPlastic)
	beacon.Transparency, beacon.CanCollide = 1, false
	local bb = Instance.new("BillboardGui")
	bb.Name, bb.Size, bb.MaxDistance, bb.Brightness, bb.LightInfluence, bb.Adornee, bb.Parent = "SkyBeaconGui", UDim2.fromOffset(320, 56), 4500, 1.0, 0.30, beacon, beacon
	local plate = Instance.new("Frame")
	plate.Name, plate.Size, plate.BackgroundColor3, plate.BackgroundTransparency, plate.BorderSizePixel, plate.Parent = "BeaconPlate", UDim2.fromScale(1, 1), Color3.fromRGB(14, 16, 24), 0.35, 0, bb
	Instance.new("UICorner", plate).CornerRadius = UDim.new(0, 8)
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft, pad.PaddingRight, pad.PaddingTop, pad.PaddingBottom = UDim.new(0, 10), UDim.new(0, 10), UDim.new(0, 4), UDim.new(0, 4)
	pad.Parent = plate
	local stroke = Instance.new("UIStroke")
	stroke.Color, stroke.Thickness, stroke.Transparency, stroke.ApplyStrokeMode = accent, 1.2, 0.25, Enum.ApplyStrokeMode.Border
	stroke.Parent = plate
	local lbl = Instance.new("TextLabel")
	lbl.Name, lbl.Size, lbl.BackgroundTransparency, lbl.Font, lbl.TextScaled, lbl.TextColor3, lbl.TextStrokeTransparency = "TitleLabel", UDim2.fromScale(1, 0.58), 1, Enum.Font.GothamBlack, true, accent, 1
	lbl.Text = string.format("#%d %s", isl.index, isl.name)
	lbl.Parent = plate
	local sub = Instance.new("TextLabel")
	sub.Name, sub.Position, sub.Size, sub.BackgroundTransparency, sub.Font, sub.TextScaled, sub.TextColor3, sub.TextStrokeTransparency =
		"SubLabel", UDim2.fromScale(0, 0.58), UDim2.fromScale(1, 0.42), 1, Enum.Font.GothamBold, true, Color3.fromRGB(212, 214, 217), 1
	sub.Text = if isl.index == 0 then "PEACEFUL CENTER SAFE HUB" else string.format("Lv %d - %d · Boss: %s", isl.minLevel, isl.maxLevel, isl.bossName or "Guardian")
	sub.Parent = plate
end

local function buildIslandSpecials(folder: Instance, isl: Islands.IslandDef, plazaPos: Vector3, dockDir: Vector3, rightDir: Vector3, _groundY: number)
	if isl.index == 1 then HarborBuilder.buildNorthDocksArrival(worldCtx, folder, isl, dockDir, rightDir, WorldBuilder.SAFE_PIER_ZONES) end
	local qAtlas = QuestGiverAtlas.getByFirstSeaIndex(isl.index)
	local qPos = if isl.index == 1 then (Islands.getHomeSpawnPosition(isl) - dockDir * 18 - Vector3.new(0, 3.8, 0)) else (plazaPos - rightDir * 12 + dockDir * 1)
	local qNpc = NpcRigBuilder.buildRig({
		name = if isl.index == 1 then "Captain Cole" elseif qAtlas then qAtlas.NPCDisplayName else string.format("Quest Giver (#%d)", isl.index),
		title = if isl.index == 1 then "HARBOR CAPTAIN · LV 1-25 [E]" elseif qAtlas then (qAtlas.NPCRoleTitle .. " [E]") else string.format("LV %d-%d QUESTS [E]", isl.minLevel, isl.maxLevel),
		position = qPos,
		skinColor = Color3.fromRGB(208, 178, 148),
		torsoColor = Color3.fromRGB(48, 62, 92),
		limbColor = Color3.fromRGB(36, 44, 66),
		accentColor = Color3.fromRGB(214, 182, 86),
		eyeColor = Color3.fromRGB(217, 202, 118),
		anchored = true,
	})
	qNpc.Parent = folder
	if qNpc.PrimaryPart then
		addPrompt(qNpc.PrimaryPart, "Accept Quest", string.format("%s Quests (Lv %d-%d)", isl.name, isl.minLevel, isl.maxLevel), "QuestGiver", { islandIndex = isl.index, islandId = if qAtlas then qAtlas.IslandId else nil })
		if isl.index == 1 then
			local bbEx = Instance.new("BillboardGui")
			bbEx.Name, bbEx.Size, bbEx.StudsOffset, bbEx.MaxDistance, bbEx.Adornee = "OnboardingQuestBeacon", UDim2.fromOffset(48, 48), Vector3.new(0, 4.8, 0), 180, qNpc.PrimaryPart
			bbEx.Parent = qNpc.PrimaryPart
			local exLbl = Instance.new("TextLabel")
			exLbl.Size, exLbl.BackgroundTransparency, exLbl.Font, exLbl.TextScaled, exLbl.TextColor3, exLbl.TextStrokeTransparency, exLbl.Text = UDim2.fromScale(1, 1), 1, Enum.Font.GothamBlack, true, Color3.fromRGB(217, 186, 68), 1, "[!]"
			exLbl.Parent = bbEx
		end
	end
	if isl.index == 11 then
		qNpc:SetAttribute("IsMotionShrine", true)
		local standingOrigin = if qNpc.PrimaryPart then qNpc.PrimaryPart.Position else (qPos + Vector3.new(0, 3.0, 0))
		WorldBuilder.TITAN_TURTLE_SHRINE = { model = qNpc, origin = standingOrigin, rightDir = rightDir, dockDir = dockDir }
	end
	if isl.index == 16 and qAtlas then
		local upperPos = plazaPos - dockDir * 28 + Vector3.new(0, 18, 0)
		PbrPalette.applySurface(makePart(folder, "UpperWaterfallLockDeck", Vector3.new(18, 1.5, 18), CFrame.new(upperPos - Vector3.new(0, 1.0, 0)), Color3.fromRGB(64, 54, 96), Enum.Material.Slate), "TarosWeatheredSlate")
		IslandSpawnService.ensureWaterfallClimbVolume(folder, plazaPos, upperPos, 16)
		local qU = NpcRigBuilder.buildRig({
			name = qAtlas.NPCDisplayName .. " (Upper Lock)",
			title = "UPPER LOCK PILOT [E]",
			position = upperPos,
			skinColor = Color3.fromRGB(208, 178, 148),
			torsoColor = Color3.fromRGB(48, 62, 92),
			limbColor = Color3.fromRGB(36, 44, 66),
			accentColor = Color3.fromRGB(42, 192, 174),
			eyeColor = Color3.fromRGB(42, 192, 174),
			anchored = true,
		})
		qU.Parent = folder
		if qU.PrimaryPart then addPrompt(qU.PrimaryPart, "Accept Quest", "Upper Waterfall Lock Quests", "QuestGiver", { islandIndex = 16, islandId = qAtlas.IslandId }) end
	end
	local wNpc = NpcRigBuilder.buildRig({
		name = if isl.index == 1 then "North Docks Arms & Grapple Dealer" else "Sword & Arms Trader",
		title = if isl.index == 1 then "SWORDS & 100 V| GRAPPLE [E]" else "ISLAND WEAPONS [E]",
		position = plazaPos + rightDir * 12 + dockDir * 1,
		skinColor = Color3.fromRGB(204, 162, 132),
		torsoColor = Color3.fromRGB(92, 42, 42),
		limbColor = Color3.fromRGB(58, 34, 34),
		accentColor = isl.accentColor,
		eyeColor = Color3.fromRGB(217, 194, 108),
		weaponColor = Color3.fromRGB(206, 212, 217),
		anchored = true,
	})
	wNpc.Parent = folder
	if wNpc.PrimaryPart then addPrompt(wNpc.PrimaryPart, "Open Weapon Shop", "Sword & Grapple Trader", "SwordSeller", { islandIndex = isl.index }) end

	if isl.index == 2 then LighthouseSanctumBuilder.buildSanctum(worldCtx, folder, plazaPos, dockDir, rightDir, WorldBuilder.SAFE_PIER_ZONES) end
	if isl.index == 3 then FoundryBuilder.buildFoundryDistrict(worldCtx, folder, plazaPos, dockDir, rightDir) end
	if isl.index == 3 or isl.index == 13 then FoundryBuilder.buildFortressSiegeGate(worldCtx, folder, isl, plazaPos, dockDir, rightDir) end
	if isl.index == 6 then
		local tsNpc = NpcRigBuilder.buildRig({
			name = "Title Specialist",
			title = "EQUIP TITLES (158) [E]",
			position = plazaPos - dockDir * 14,
			skinColor = Color3.fromRGB(214, 196, 182),
			torsoColor = Color3.fromRGB(36, 32, 56),
			limbColor = Color3.fromRGB(26, 24, 42),
			accentColor = Color3.fromRGB(214, 186, 86),
			eyeColor = Color3.fromRGB(217, 198, 108),
			cloakColor = Color3.fromRGB(24, 20, 44),
			hasCrown = true,
			anchored = true,
		})
		tsNpc.Parent = folder
		if tsNpc.PrimaryPart then addPrompt(tsNpc.PrimaryPart, "Equip Titles", "Title Specialist (Wrecked Galley Safe Zone)", "TitleSpecialist", { islandIndex = 6 }) end
	end
	local styleTr = CombatStyleRegistry.getByTrainerIsland(isl.index)
	if styleTr then
		local trNpc = NpcRigBuilder.buildRig({
			name = styleTr.name .. " Trainer",
			title = string.format("COMBAT STYLE (%d V|) [E]", styleTr.veritPrice),
			position = plazaPos + rightDir * 22 - dockDir * 6,
			skinColor = Color3.fromRGB(206, 174, 144),
			torsoColor = Color3.fromRGB(38, 34, 48),
			limbColor = Color3.fromRGB(28, 24, 36),
			accentColor = styleTr.accentColor,
			eyeColor = styleTr.color,
			anchored = true,
		})
		trNpc.Parent = folder
		if trNpc.PrimaryPart then addPrompt(trNpc.PrimaryPart, "Learn Combat Style", styleTr.name, "CombatStyleTrainer", { islandIndex = isl.index, styleId = styleTr.id }) end
		addStreetLamp(folder, plazaPos + rightDir * 22 - dockDir * 10, styleTr.accentColor)
	end
	if isl.index == 20 then
		local gp = plazaPos - dockDir * 18 - rightDir * 16
		CollectionService:AddTag(makePart(folder, "Sea2AstralGateBase", Vector3.new(18, 2.0, 8), CFrame.lookAt(gp, gp + dockDir), Color3.fromRGB(198, 192, 180), Enum.Material.Marble), "PbrHeroStone")
		for _, side in ipairs({ -1, 1 }) do
			makePart(
				folder,
				"Sea2GatePillar_" .. tostring(side),
				Vector3.new(2.6, 15, 2.6),
				CFrame.lookAt(gp + rightDir * (side * 6.5) + Vector3.new(0, 8.5, 0), gp + rightDir * (side * 6.5) + Vector3.new(0, 8.5, 0) + dockDir),
				Color3.fromRGB(198, 192, 180),
				Enum.Material.Marble
			)
		end
		local arch = makePart(folder, "Sea2GateArch", Vector3.new(16, 2.8, 3.2), CFrame.lookAt(gp + Vector3.new(0, 16.5, 0), gp + Vector3.new(0, 16.5, 0) + dockDir), Color3.fromRGB(194, 152, 62), Enum.Material.Metal)
		PbrPalette.applySurface(arch, "TarosBrushedBrass", Color3.fromRGB(194, 152, 62))
		CollectionService:AddTag(arch, "PbrHeroMetal")
		local veil = makePart(folder, "Sea2GatePortalVeil", Vector3.new(10.5, 13.5, 0.4), CFrame.lookAt(gp + Vector3.new(0, 8.5, 0), gp + Vector3.new(0, 8.5, 0) + dockDir), Color3.fromRGB(98, 186, 214), Enum.Material.Ice)
		veil.Transparency, veil.CanCollide, veil.CastShadow = 0.42, false, false
		local ferryman = NpcRigBuilder.buildRig({
			name = "Astral Ferryman",
			title = "SECOND SEA GATE (LV 1,850 + RANK 7) [E]",
			position = gp + dockDir * 5.2,
			skinColor = Color3.fromRGB(198, 192, 206),
			torsoColor = Color3.fromRGB(28, 32, 58),
			limbColor = Color3.fromRGB(22, 24, 42),
			accentColor = Color3.fromRGB(102, 204, 214),
			eyeColor = Color3.fromRGB(168, 208, 214),
			cloakColor = Color3.fromRGB(20, 22, 44),
			hasCrown = true,
			anchored = true,
		})
		ferryman.Parent = folder
		if ferryman.PrimaryPart then addPrompt(ferryman.PrimaryPart, "Inspect Sea 2 Gate", "Astral Ferryman (Place 2)", "Sea2FerrymanGate", { islandIndex = 20 }) end
		local mp = plazaPos - dockDir * 18 + rightDir * 16
		PbrPalette.applySurface(makePart(folder, "Sea2PreviewPlinth", Vector3.new(9, 2.2, 9), CFrame.new(mp + Vector3.new(0, 1.1, 0)), Color3.fromRGB(68, 62, 86), Enum.Material.Slate), "TarosMarbleTemple", Color3.fromRGB(132, 124, 148))
		local monolith = makePart(folder, "Sea2PreviewMonolith", Vector3.new(4.2, 11.5, 2.2), CFrame.lookAt(mp + Vector3.new(0, 7.6, 0), mp + Vector3.new(0, 7.6, 0) + dockDir), Color3.fromRGB(162, 112, 208), Enum.Material.Glass)
		PbrPalette.applySurface(monolith, "TarosBrushedBrass", Color3.fromRGB(162, 112, 208))
		monolith.Transparency = 0.22
		PbrPalette.applySurface(
			makePart(folder, "Sea2PreviewCrest", Vector3.new(5.2, 1.4, 2.8), CFrame.lookAt(mp + Vector3.new(0, 13.8, 0), mp + Vector3.new(0, 13.8, 0) + dockDir), Color3.fromRGB(194, 152, 62), Enum.Material.Metal),
			"TarosBrushedBrass",
			Color3.fromRGB(194, 152, 62)
		)
		addPrompt(monolith, "View Previews", "Awakened & Race V2 Preview Chamber", "Sea2PreviewChamber", { islandIndex = 20 })
	end
end

function WorldBuilder.build()
	table.clear(WorldBuilder.ISLAND_MOB_SPAWNS)
	table.clear(WorldBuilder.ISLAND_BOSS_SPAWNS)
	table.clear(WorldBuilder.FRUIT_SPAWN_TREES)
	Workspace:SetAttribute("WorldReady", false)
	Workspace:SetAttribute("WorldIslandsBuilt", 0)
	Lighting.FogEnd = 18000
	Lighting.Brightness = math.clamp(Lighting.Brightness, 0.60, 1.85)
	if Lighting.Brightness > 1.85 or Lighting.Brightness < 1.40 then Lighting.Brightness = 1.65 end
	Lighting.ExposureCompensation = -0.10
	Lighting.EnvironmentSpecularScale = 0.30
	Lighting.EnvironmentDiffuseScale = 0.60
	pcall(function() MaterialRegistryService.init() end)

	-- Deduplicate any pre-existing Studio Baseplate post-effects in Lighting and CurrentCamera
	local function purgeStrayPostEffects(container: Instance?)
		if not container then return end
		local keptBloom: BloomEffect? = nil
		local keptAtmo: Atmosphere? = nil
		for _, child in ipairs(container:GetChildren()) do
			if child:IsA("BloomEffect") then
				if child.Name == "TarosBloom" and not keptBloom then
					keptBloom = child
				else
					pcall(function() child:Destroy() end)
				end
			elseif child:IsA("SunRaysEffect") then
				pcall(function() child:Destroy() end)
			elseif child:IsA("Atmosphere") then
				if child.Name == "TarosAtmosphere" and not keptAtmo then
					keptAtmo = child
				else
					pcall(function() child:Destroy() end)
				end
			elseif child:IsA("ColorCorrectionEffect") then
				if child.Name ~= "TarosLunarCC" and child.Name ~= "TarosImpactCC" then pcall(function() child:Destroy() end) end
			end
		end
	end
	purgeStrayPostEffects(Lighting)
	pcall(function()
		local cam = Workspace.CurrentCamera
		if cam then purgeStrayPostEffects(cam) end
	end)

	local atmo = Lighting:FindFirstChild("TarosAtmosphere") :: Atmosphere?
	if not atmo then
		atmo = Instance.new("Atmosphere")
		atmo.Name = "TarosAtmosphere"
		atmo.Parent = Lighting
	end
	if atmo then
		atmo.Density, atmo.Offset, atmo.Glare, atmo.Haze = 0.14, 0.2, 0.04, 0.65
	end

	local bloom = Lighting:FindFirstChild("TarosBloom") :: BloomEffect?
	if not bloom then
		bloom = Instance.new("BloomEffect")
		bloom.Name = "TarosBloom"
		bloom.Parent = Lighting
	end
	if bloom then
		bloom.Enabled = true
		bloom.Intensity = 0.18
		bloom.Threshold = 2.40
		bloom.Size = 16
	end

	local old = Workspace:FindFirstChild("TarosWorld")
	if old then old:Destroy() end
	local bp = Workspace:FindFirstChild("Baseplate")
	if bp and bp:IsA("BasePart") then
		bp.Transparency, bp.CanCollide, bp.Position = 1, false, Vector3.new(0, -180, 0)
	end
	local ds = Workspace:FindFirstChild("SpawnLocation")
	if ds and ds:IsA("SpawnLocation") then
		ds.Enabled, ds.Transparency, ds.CanCollide, ds.Position = false, 1, false, Vector3.new(0, -180, 0)
	end

	local world = Instance.new("Model")
	world.Name = "TarosWorld"
	pcall(function() world.ModelStreamingMode = Enum.ModelStreamingMode.Persistent end)
	world.Parent = Workspace
	local terrain = Workspace.Terrain
	pcall(function() terrain:Clear() end)

	local atlasOk, atlasMsg = IslandCoordinateAtlas.assertNoIslandAABBOverlap()
	if not atlasOk then warn("[WorldBuilder] IslandCoordinateAtlas validation failed:", atlasMsg) end

	local targetSeaAttr = Workspace:GetAttribute("TargetSeaId")
	local targetSeaId = if typeof(targetSeaAttr) == "number" and (targetSeaAttr == 2 or targetSeaAttr == 3) then targetSeaAttr else 1

	if targetSeaId == 2 or targetSeaId == 3 then
		local atlasSeaEntries = IslandCoordinateAtlas.getBySea(targetSeaId)
		local seaIslands: { Islands.IslandDef } = {}
		local shapes: { Islands.IslandShape } = { "CrescentLagoon", "ChainedIslets", "JaggedPeninsula", "RingAtoll" }
		for _, entry in ipairs(atlasSeaEntries) do
			if not entry.isPhenomenon then
				local isHub = entry.isHub == true
				local isStarter = entry.isStarter == true
				local def: Islands.IslandDef = {
					index = entry.index,
					id = entry.id,
					name = entry.name,
					minLevel = entry.minLevel,
					maxLevel = entry.maxLevel,
					center = entry.center,
					radius = entry.radius,
					shape = if isHub then "CrescentLagoon" else shapes[(entry.index % #shapes) + 1],
					hasCaves = false,
					isSafeZone = isHub or isStarter,
					bossPathway = nil,
					bossName = nil,
					fakeWallSecret = nil,
					sanctuaryId = nil,
					topColor = if targetSeaId == 2 then Color3.fromRGB(96, 114, 92) else Color3.fromRGB(82, 88, 112),
					shoreColor = Color3.fromRGB(168, 156, 132),
					topMaterial = if isHub then Enum.Material.Marble else Enum.Material.Grass,
					accentColor = if targetSeaId == 2 then Color3.fromRGB(196, 158, 78) else Color3.fromRGB(122, 178, 210),
					gravityMult = 1.0,
					seed = targetSeaId * 1000 + entry.index,
				}
				table.insert(seaIslands, def)
			end
		end

		for buildIdx, isl in ipairs(seaIslands) do
			_activeIslandLights = 0
			local groundY, r = 2.3, isl.radius
			local folder = Instance.new("Model")
			folder.Name = string.format("Island_%02d_%s", isl.index, isl.id)
			pcall(function() folder.ModelStreamingMode = if isl.index == 0 or isl.index == 1 then Enum.ModelStreamingMode.Persistent else Enum.ModelStreamingMode.Atomic end)
			folder.Parent = world

			if buildIdx > 2 and buildIdx % 4 == 0 then task.wait() end
			NaturePropBuilder.buildIslandShape(worldCtx, folder, isl)
			NaturePropBuilder.addTerrainHillsAndCliffs(worldCtx, folder, isl, groundY)
			ShorelineSwashBuilder.buildCoastalSwashCollar(worldCtx, folder, isl.center, r, isl.shoreColor, isl.seed)
			HarborBuilder.addDockAndHomeAnchor(worldCtx, folder, isl)
			addSkyBeacon(folder, isl, groundY)

			local tc = Vector3.new(-isl.center.X, 0, -isl.center.Z)
			local dockDir = if tc.Magnitude > 1 then tc.Unit else Vector3.new(0, 0, -1)
			local backDir, rightDir = -dockDir, Vector3.new(-dockDir.Z, 0, dockDir.X)
			local landmarkPos = isl.center + rightDir * (r * 0.42) - dockDir * (r * 0.22) + Vector3.new(0, groundY, 0)
			local cauldronPos = isl.center - rightDir * (r * 0.28) + dockDir * (r * 0.26) + Vector3.new(0, groundY, 0)
			if targetSeaId == 2 then
				Sea2LandmarksBuilder.buildHeroLandmark(worldCtx, folder, isl, landmarkPos, dockDir)
				Sea2LandmarksBuilder.buildOrderCauldron(worldCtx, folder, cauldronPos, isl.id)
			else
				Sea3LandmarksBuilder.buildHeroLandmark(worldCtx, folder, isl, landmarkPos, dockDir)
				Sea3LandmarksBuilder.buildCelestialCauldron(worldCtx, folder, cauldronPos, isl.id)
			end
			if isl.index > 0 then
				local mobY = groundY + 0.7
				WorldBuilder.ISLAND_MOB_SPAWNS[isl.index] = {
					isl.center + rightDir * 24 + Vector3.new(0, mobY, 0),
					isl.center - rightDir * 24 + Vector3.new(0, mobY, 0),
					isl.center + backDir * 14 + rightDir * 16 + Vector3.new(0, mobY, 0),
					isl.center + backDir * 14 - rightDir * 16 + Vector3.new(0, mobY, 0),
				}
				WorldBuilder.ISLAND_BOSS_SPAWNS[isl.index] = isl.center + backDir * (r * 0.42) + Vector3.new(0, groundY + 10.2, 0)
			end
			Workspace:SetAttribute("WorldIslandsBuilt", buildIdx)
		end

		for _, entry in ipairs(atlasSeaEntries) do
			if entry.isPhenomenon then
				if targetSeaId == 2 then
					Sea2LandmarksBuilder.buildPhenomenonLandmark(worldCtx, world, entry)
				else
					Sea3LandmarksBuilder.buildPhenomenonLandmark(worldCtx, world, entry)
				end
			end
		end

		IslandSpawnService.hydrateWorld(world, seaIslands, {})
		SeaMapBoardService.buildAllSeaPavilions(world, targetSeaId)
		Workspace:SetAttribute("WorldReady", true)
		return
	end

	local islandList: { Islands.IslandDef } = Islands.LIST :: any
	local orderedIslands: { Islands.IslandDef } = {}
	if islandList[2] then table.insert(orderedIslands, islandList[2]) end
	if islandList[1] then table.insert(orderedIslands, islandList[1]) end
	for i = 3, #islandList do
		table.insert(orderedIslands, islandList[i])
	end

	for buildIdx, isl in ipairs(orderedIslands) do
		_activeIslandLights = 0
		local isFloating = isl.shape == "FloatingArchipelago"
		local groundY, r = if isFloating then 20.3 else 2.3, isl.radius
		local folder = Instance.new("Model")
		folder.Name = string.format("Island_%02d_%s", isl.index, isl.id)
		pcall(function() folder.ModelStreamingMode = if isl.index == 0 or isl.index == 1 then Enum.ModelStreamingMode.Persistent else Enum.ModelStreamingMode.Atomic end)
		folder.Parent = world

		if math.abs(isl.center.X) < 26000 and math.abs(isl.center.Z) < 26000 then
			pcall(function()
				local tMat = if isl.index == 14
					then Enum.Material.Snow
					elseif isl.index == 7 then Enum.Material.Sand
					elseif isl.index == 13 or isl.index == 19 then Enum.Material.Basalt
					elseif isl.index == 0 or isl.index == 5 or isl.index == 20 then Enum.Material.Limestone
					else Enum.Material.Grass
				local tc = Vector3.new(-isl.center.X, 0, -isl.center.Z)
				local dd = if tc.Magnitude > 1 then tc.Unit else Vector3.new(0, 0, -1)
				local function fillLobe(pos: Vector3, rad: number)
					terrain:FillCylinder(CFrame.new(pos + Vector3.new(0, -3.5, 0)), 7, rad * 1.04, Enum.Material.Sand)
					terrain:FillCylinder(CFrame.new(pos + Vector3.new(0, -0.5, 0)), 4.5, rad * 0.88, tMat)
				end
				if isl.shape == "FloatingArchipelago" then
					fillLobe(isl.center + dd * (r * 0.56), r * 0.52)
				else
					fillLobe(isl.center, r)
				end
			end)
		end

		if buildIdx > 2 and buildIdx % 4 == 0 then task.wait() end
		NaturePropBuilder.buildIslandShape(worldCtx, folder, isl)
		NaturePropBuilder.addTerrainHillsAndCliffs(worldCtx, folder, isl, groundY)
		if not isFloating then ShorelineSwashBuilder.buildCoastalSwashCollar(worldCtx, folder, isl.center, r, isl.shoreColor, isl.seed) end
		HarborBuilder.addDockAndHomeAnchor(worldCtx, folder, isl)
		if isl.hasCaves then NaturePropBuilder.addSelectiveCave(worldCtx, folder, isl, groundY) end
		NaturePropBuilder.addFakeWallChamber(worldCtx, folder, isl, groundY)

		if isl.index == 0 then
			populateSanctuaryHub(folder, isl)
		else
			populateIslandTownAndNature(folder, isl, groundY)
			local tc = Vector3.new(-isl.center.X, 0, -isl.center.Z)
			local dockDir = if tc.Magnitude > 1 then tc.Unit else Vector3.new(0, 0, -1)
			local backDir, rightDir = -dockDir, Vector3.new(-dockDir.Z, 0, dockDir.X)
			local plazaPos = isl.center + dockDir * (r * (if isFloating then 0.30 else 0.44)) + Vector3.new(0, groundY + 0.2, 0)
			buildIslandSpecials(folder, isl, plazaPos, dockDir, rightDir, groundY)
			local mobY = groundY + 0.7
			WorldBuilder.ISLAND_MOB_SPAWNS[isl.index] = {
				isl.center + rightDir * 24 + Vector3.new(0, mobY, 0),
				isl.center - rightDir * 24 + Vector3.new(0, mobY, 0),
				isl.center + backDir * 14 + rightDir * 16 + Vector3.new(0, mobY, 0),
				isl.center + backDir * 14 - rightDir * 16 + Vector3.new(0, mobY, 0),
				isl.center + dockDir * 10 + rightDir * 32 + Vector3.new(0, mobY, 0),
				isl.center + dockDir * 10 - rightDir * 32 + Vector3.new(0, mobY, 0),
			}
			WorldBuilder.ISLAND_BOSS_SPAWNS[isl.index] = isl.center + backDir * (r * (if isFloating then 0.34 else 0.42)) + Vector3.new(0, groundY + 10.2, 0)
		end

		addSkyBeacon(folder, isl, groundY)
		Workspace:SetAttribute("WorldIslandsBuilt", buildIdx)
	end

	HarborBuilder.ensureSea2SparringPad(worldCtx, world)
	PhenomenaBuilder.buildVaultedPhenomena(worldCtx)
	local vaultFolder = game:GetService("ServerStorage"):FindFirstChild("VaultedPhenomena")
	if vaultFolder then
		for _, ph in ipairs(Islands.PHENOMENA) do
			local phModel = vaultFolder:FindFirstChild("Phenomenon_" .. ph.id)
			if phModel and phModel:IsA("Model") then IslandSpawnService.buildSeabedSkirt(phModel, ph.center, ph.radius, IslandCoordinateAtlas.SEABED_SKIRT_DEPTH) end
		end
	end
	IslandSpawnService.hydrateWorld(world, Islands.LIST, Islands.PHENOMENA)
	SeaMapBoardService.buildStarterBoards(world, targetSeaId)
	Workspace:SetAttribute("WorldReady", true)
end

return WorldBuilder
