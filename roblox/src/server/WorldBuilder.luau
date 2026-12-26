--!strict
-- First Sea World Builder (Blox-Fruits-Style 3D Islands):
--   * 21 Permanent Organic Non-Square Islands (#0 Peaceful Hub + #1..#20 Lv 1 -> 1,850)
--   * Multi-Tiered Stepped Terrain, Cliffs, Boulders, Stairs, 10-14 Trees/Island, 3D Buildings, Towers, Stalls & Harbor Props
--   * Selective Handcrafted Caves ONLY on #5, #7, #11, #13, #14, #15, #19
--   * Walk-Through Fake Walls (CanCollide = false, tagged "FakeWall")
--   * Persistent Home Point Anchor + 6-Tier Boat Dealer + Quest Giver + Open Weapon Trader + 6 Mob Spawns + Boss Arena
--   * 6 Vaulted Phenomena (#21..#26) built directly inside ServerStorage.VaultedPhenomena

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CombatStyleRegistry = require(Shared:WaitForChild("CombatStyleRegistry"))
local Islands = require(Shared:WaitForChild("Islands"))
local PathwaySanctumConfig = require(Shared:WaitForChild("PathwaySanctumConfig"))
local PbrPalette = require(Shared:WaitForChild("PbrPalette"))
local QuestGiverAtlas = require(Shared:WaitForChild("QuestGiverAtlas"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local MaterialRegistryService = require(script.Parent:WaitForChild("MaterialRegistryService"))
local NpcRigBuilder = require(script.Parent:WaitForChild("NpcRigBuilder"))

local WorldBuilder = {}

-- Populated during build() so EnemyAIServer & WildFruitTreeService know exact coordinates
WorldBuilder.ISLAND_MOB_SPAWNS = {} :: { [number]: { Vector3 } }
WorldBuilder.ISLAND_BOSS_SPAWNS = {} :: { [number]: Vector3 }
WorldBuilder.FRUIT_SPAWN_TREES = {} :: { Vector3 }
WorldBuilder.SAFE_PIER_ZONES = {} :: { [number]: { center: Vector3, radius: number } }
WorldBuilder.TITAN_TURTLE_SHRINE = nil :: { model: Model, origin: Vector3, rightDir: Vector3, dockDir: Vector3 }?
WorldBuilder.onChestOpened = nil :: ((player: Player, tier: string, verits: number, tarots: number) -> ())?

function WorldBuilder.updateTitanTurtleShrine(t: number)
	local s = WorldBuilder.TITAN_TURTLE_SHRINE
	if not s or not s.model or not s.model.Parent then
		return
	end
	local sway = math.sin(t * 0.45) * 6.0
	local bob = math.cos(t * 0.9) * 0.8
	local target = s.origin + s.rightDir * sway + Vector3.new(0, bob, 0)
	s.model:PivotTo(CFrame.lookAt(target, target + s.dockDir))
end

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
	if NO_SHADOW_EXACT[name] then
		return true
	end
	return string.sub(name, 1, 11) == "HarborCrate"
		or string.sub(name, 1, 14) == "CaveStalagmite"
		or string.sub(name, 1, 10) == "BiomeShrub"
		or string.sub(name, 1, 12) == "SlateOutcrop"
		or string.sub(name, 1, 11) == "HangingVine"
		or string.sub(name, 1, 7) == "Boulder"
end

local function isLowLodProp(name: string): boolean
	return string.sub(name, 1, 10) == "BiomeShrub"
		or string.sub(name, 1, 12) == "SlateOutcrop"
		or string.sub(name, 1, 11) == "HangingVine"
		or string.sub(name, 1, 11) == "HarborCrate"
end

local function resolvePresetForMaterial(material: Enum.Material): string?
	if material == Enum.Material.WoodPlanks or material == Enum.Material.Wood then
		return "TarosAgedTimber"
	elseif material == Enum.Material.Slate then
		return "TarosWeatheredSlate"
	elseif material == Enum.Material.Cobblestone then
		return "TarosCarvedStone"
	elseif material == Enum.Material.Metal then
		return "TarosForgedSteel"
	elseif material == Enum.Material.Fabric then
		return "TarosSailCanvas"
	elseif material == Enum.Material.Marble then
		return "TarosMarbleTemple"
	elseif material == Enum.Material.Brick then
		return "TarosVictorianBrick"
	elseif material == Enum.Material.LeafyGrass then
		return "TarosBiomeLeaf"
	elseif material == Enum.Material.Basalt then
		return "TarosVolcanicBasalt"
	elseif material == Enum.Material.Ice then
		return "TarosGlacierIce"
	elseif material == Enum.Material.Neon then
		return "TarosEmissiveCore"
	elseif material == Enum.Material.SmoothPlastic then
		return "TarosWarmPlaster"
	end
	return nil
end

local function makePart(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	local safeMat = if PbrPalette.isSafeBasePartMaterial(material) then material else Enum.Material.Slate
	local preset = resolvePresetForMaterial(safeMat)
	if preset then
		PbrPalette.applySurface(p, preset, color)
	else
		p.Material = safeMat
		p.Color = PbrPalette.clampAlbedo(color, false)
	end
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if shouldDisableShadow(name) then
		p.CastShadow = false
	end
	if isLowLodProp(name) then
		CollectionService:AddTag(p, "LowLodProp")
	end
	p.Parent = parent
	return p
end

local function makeWedge(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material, presetOverride: string?): WedgePart
	local w = Instance.new("WedgePart")
	w.Name = name
	w.Size = size
	w.CFrame = cf
	local safeMat = if PbrPalette.isSafeBasePartMaterial(material) then material else Enum.Material.Slate
	local preset = presetOverride or resolvePresetForMaterial(safeMat)
	if preset then
		PbrPalette.applySurface(w, preset, color)
	else
		w.Material = safeMat
		w.Color = PbrPalette.clampAlbedo(color, false)
	end
	w.Anchored = true
	w.TopSurface = Enum.SurfaceType.Smooth
	w.BottomSurface = Enum.SurfaceType.Smooth
	if shouldDisableShadow(name) then
		w.CastShadow = false
	end
	w.Parent = parent
	return w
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
		local payload: { [string]: any } = {
			station = stationKey,
			stationPos = parent.Position,
		}
		if extra then
			for k, v in pairs(extra) do
				payload[k] = v
			end
		end
		Remotes.getEvent("OpenStation"):FireClient(player, payload)
	end)
end

-- =========================================================================
-- 1. MULTI-TIERED ORGANIC TERRAIN, CLIFFS, BOULDERS & STAIRS
-- =========================================================================
local function sculptOrganicLobe(parent: Instance, center: Vector3, baseRadius: number, seed: number, topColor: Color3, shoreColor: Color3, topMat: Enum.Material)
	local segments = 14
	for i = 1, segments do
		local ang = (i / segments) * math.pi * 2
		local n1 = math.noise(math.cos(ang) * 1.4, math.sin(ang) * 1.4, seed * 0.13)
		local n2 = math.noise(math.cos(ang) * 3.1, math.sin(ang) * 3.1, seed * 0.37)
		local r = baseRadius * (0.78 + n1 * 0.24 + n2 * 0.10)
		local lobeR = r * 0.48
		local offset = Vector3.new(math.cos(ang) * (r * 0.56), 0, math.sin(ang) * (r * 0.56))

		-- Sandy beach shore rim
		local shore = makePart(
			parent,
			"ShoreLobe_" .. tostring(i),
			Vector3.new(6.5, lobeR * 2.25, lobeR * 2.25),
			CFrame.new(center + offset + Vector3.new(0, -3.2, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			shoreColor,
			Enum.Material.Sand
		)
		shore.Shape = Enum.PartType.Cylinder

		-- Elevated jagged turf lobe
		local elev = 0.8 + math.abs(n1) * 3.4
		local turf = makePart(
			parent,
			"TurfLobe_" .. tostring(i),
			Vector3.new(2.8 + elev, lobeR * 1.9, lobeR * 1.9),
			CFrame.new(center + offset + Vector3.new(0, elev * 0.4, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			topColor,
			topMat
		)
		turf.Shape = Enum.PartType.Cylinder
	end

	-- Core playable town/combat plateau (top sits cleanly at Y = +2.3)
	local core = makePart(
		parent,
		"CorePlateau",
		Vector3.new(4.6, baseRadius * 1.32, baseRadius * 1.32),
		CFrame.new(center + Vector3.new(0, 0.0, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		topColor,
		topMat
	)
	core.Shape = Enum.PartType.Cylinder
end

-- Per-island PointLight budget guard (strictly <= 4 lights per island for 8GB-RAM/mobile FPS)
local _activeIslandLights = 0
local MAX_ISLAND_LIGHTS = 4

local function attachBudgetLight(parent: BasePart, color: Color3, range: number, brightness: number)
	if _activeIslandLights >= MAX_ISLAND_LIGHTS then
		return
	end
	_activeIslandLights += 1
	local pl = Instance.new("PointLight")
	pl.Color = color
	pl.Range = range
	pl.Brightness = brightness
	pl.Shadows = false
	CollectionService:AddTag(pl, "IslandLampLight")
	pl.Parent = parent
end

local function addHangingVines(parent: Instance, anchorPos: Vector3, count: number, spread: number, color: Color3, maxLen: number)
	for i = 1, count do
		local frac = if count > 1 then (i - 1) / (count - 1) - 0.5 else 0
		local len = maxLen * (0.55 + ((i * 37) % 10) * 0.045)
		local vine = makePart(
			parent,
			"HangingVine_" .. tostring(i),
			Vector3.new(0.45, len, 0.35),
			CFrame.new(anchorPos + Vector3.new(frac * spread, -len * 0.5, 0)),
			color,
			Enum.Material.Grass
		)
		vine.CanCollide = false
		vine.CastShadow = false
	end
end

local function addBridgeSpan(parent: Instance, name: string, posA: Vector3, posB: Vector3, width: number, isGlowing: boolean)
	local delta = posB - posA
	local length = delta.Magnitude
	if length < 1 then
		return
	end
	local mid = (posA + posB) * 0.5
	local cf = CFrame.lookAt(mid, posB)
	local deck = makePart(
		parent,
		name,
		Vector3.new(width, 1.3, length),
		cf,
		if isGlowing then Color3.fromRGB(156, 198, 216) else Color3.fromRGB(108, 76, 48),
		if isGlowing then Enum.Material.Ice else Enum.Material.WoodPlanks
	)
	if isGlowing then
		PbrPalette.applySurface(deck, "TarosGlacierIce", Color3.fromRGB(156, 198, 216))
		deck.Transparency = 0.24
	else
		CollectionService:AddTag(deck, "PbrHeroTimber")
	end
	-- Rope/rune side rails
	for _, side in ipairs({ -1, 1 }) do
		local rail = makePart(
			parent,
			name .. "_Rail",
			Vector3.new(0.45, 0.45, length),
			cf * CFrame.new(side * (width * 0.46), 2.2, 0),
			if isGlowing then Color3.fromRGB(104, 196, 214) else Color3.fromRGB(152, 124, 82),
			if isGlowing then Enum.Material.Ice else Enum.Material.Fabric
		)
		rail.CanCollide = false
		rail.CastShadow = false
	end
end

-- Branch ALL 6 IslandShape layouts while preserving TownPlaza, Dock, HomePointAnchor, and BossRidge coordinates
local function buildIslandShape(parent: Instance, isl: Islands.IslandDef)
	local toCenter = Vector3.new(-isl.center.X, 0, -isl.center.Z)
	local dockDir = if toCenter.Magnitude > 1 then toCenter.Unit else Vector3.new(0, 0, -1)
	local backDir = -dockDir
	local rightDir = Vector3.new(-dockDir.Z, 0, dockDir.X)
	local r = isl.radius
	local cliffColor = isl.shoreColor:Lerp(Color3.fromRGB(54, 58, 66), 0.45)

	if isl.shape == "CrescentLagoon" then
		-- 3 overlapping curved lobes (~200 deg arc) wrapping a shallow turquoise cove
		local leftLobe = isl.center + backDir * (r * 0.12) - rightDir * (r * 0.50)
		local rearLobe = isl.center + backDir * (r * 0.44)
		local rightLobe = isl.center + backDir * (r * 0.12) + rightDir * (r * 0.50)
		sculptOrganicLobe(parent, leftLobe, r * 0.62, isl.seed, isl.topColor, isl.shoreColor, isl.topMaterial)
		sculptOrganicLobe(parent, rearLobe, r * 0.66, isl.seed + 5, isl.topColor, isl.shoreColor, isl.topMaterial)
		sculptOrganicLobe(parent, rightLobe, r * 0.62, isl.seed + 11, isl.topColor, isl.shoreColor, isl.topMaterial)
		-- Shallow turquoise cove lagoon disc + reef accents
		local coveCenter = isl.center + dockDir * (r * 0.08)
		local cove = makePart(
			parent,
			"LagoonCoveWater",
			Vector3.new(1.2, r * 0.68, r * 0.68),
			CFrame.new(coveCenter + Vector3.new(0, -0.5, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			Color3.fromRGB(52, 186, 198),
			Enum.Material.Ice
		)
		cove.Shape = Enum.PartType.Cylinder
		cove.Transparency = 0.35
		cove.CanCollide = false
		cove.CastShadow = false
		if isl.index == 0 then
			local frontPad = makePart(
				parent,
				"CrescentDockApron",
				Vector3.new(4.6, r * 1.18, r * 1.18),
				CFrame.new(isl.center + dockDir * (r * 0.34)) * CFrame.Angles(0, 0, math.rad(90)),
				isl.topColor,
				isl.topMaterial
			)
			frontPad.Shape = Enum.PartType.Cylinder
			local hubFloor = makePart(
				parent,
				"SanctuaryLagoonSupport",
				Vector3.new(4.6, 128, 128),
				CFrame.new(isl.center) * CFrame.Angles(0, 0, math.rad(90)),
				isl.topColor,
				isl.topMaterial
			)
			hubFloor.Shape = Enum.PartType.Cylinder
		else
			-- Compact dock-front apron leaving the interior turquoise lagoon visibly open
			local frontPad = makePart(
				parent,
				"CrescentDockApron",
				Vector3.new(4.6, r * 0.56, r * 0.56),
				CFrame.new(isl.center + dockDir * (r * 0.58)) * CFrame.Angles(0, 0, math.rad(90)),
				isl.topColor,
				isl.topMaterial
			)
			frontPad.Shape = Enum.PartType.Cylinder
		end

	elseif isl.shape == "ChainedIslets" then
		-- Central hub lobe + 3 satellite islets linked by wooden plank/rope bridges
		sculptOrganicLobe(parent, isl.center, r * 0.88, isl.seed, isl.topColor, isl.shoreColor, isl.topMaterial)
		local satellites = {
			{ offset = rightDir * (r * 0.86) + backDir * (r * 0.24), rad = r * 0.42, seed = 11 },
			{ offset = -rightDir * (r * 0.82) - backDir * (r * 0.16), rad = r * 0.38, seed = 19 },
			{ offset = backDir * (r * 0.90) + rightDir * (r * 0.18), rad = r * 0.34, seed = 29 },
		}
		for idx, sat in ipairs(satellites) do
			local satCenter = isl.center + sat.offset
			sculptOrganicLobe(parent, satCenter, sat.rad, isl.seed + sat.seed, isl.topColor, isl.shoreColor, isl.topMaterial)
			local dir = sat.offset.Unit
			local bridgeA = isl.center + dir * (r * 0.56) + Vector3.new(0, 2.8, 0)
			local bridgeB = satCenter - dir * (sat.rad * 0.56) + Vector3.new(0, 2.8, 0)
			addBridgeSpan(parent, "IsletBridge_" .. tostring(idx), bridgeA, bridgeB, 8.5, false)
		end

	elseif isl.shape == "JaggedPeninsula" then
		-- 4 tapering ridge lobes stepping down toward the dock tip with steep cliff flanks
		local tiers = {
			{ dist = -0.34, rad = 0.78, y = 1.6, seed = 0 },
			{ dist = -0.02, rad = 0.68, y = 0.9, seed = 7 },
			{ dist = 0.28, rad = 0.58, y = 0.3, seed = 13 },
			{ dist = 0.54, rad = 0.46, y = 0.0, seed = 21 },
		}
		for idx, tier in ipairs(tiers) do
			local pos = isl.center + dockDir * (r * tier.dist) + Vector3.new(0, tier.y, 0)
			sculptOrganicLobe(parent, pos, r * tier.rad, isl.seed + tier.seed, isl.topColor, isl.shoreColor, isl.topMaterial)
			if idx <= 3 then
				for _, side in ipairs({ -1, 1 }) do
					local flankPos = pos + rightDir * (side * r * tier.rad * 0.62) + Vector3.new(0, 5.5 + (4 - idx) * 2.5, 0)
					local flank = makePart(
						parent,
						"PeninsulaFlank_" .. tostring(idx) .. "_" .. tostring(side),
						Vector3.new(12 + (4 - idx) * 3.5, 16, 12),
						CFrame.lookAt(flankPos, flankPos + dockDir) * CFrame.Angles(math.rad((idx % 2) * 5), side * math.rad(14), 0),
						cliffColor,
						Enum.Material.Slate
					)
					flank.CastShadow = true
				end
			end
		end

	elseif isl.shape == "SplitGorge" then
		-- Twin elevated cliff halves with central gorge + GorgeBridge + stone arch
		sculptOrganicLobe(parent, isl.center - rightDir * (r * 0.45), r * 0.65, isl.seed, isl.topColor, isl.shoreColor, isl.topMaterial)
		sculptOrganicLobe(parent, isl.center + rightDir * (r * 0.45), r * 0.65, isl.seed + 7, isl.topColor, isl.shoreColor, isl.topMaterial)
		-- Central gorge bridge with rope rails
		addBridgeSpan(
			parent,
			"GorgeBridge",
			isl.center - rightDir * (r * 0.30) + Vector3.new(0, 3.0, 0),
			isl.center + rightDir * (r * 0.30) + Vector3.new(0, 3.0, 0),
			14,
			false
		)
		-- Stone arch spanning above the gorge
		local archCenter = isl.center + backDir * (r * 0.14)
		for _, side in ipairs({ -1, 1 }) do
			makePart(
				parent,
				"GorgeArchPillar_" .. tostring(side),
				Vector3.new(9, 28, 12),
				CFrame.lookAt(archCenter + rightDir * (side * r * 0.24) + Vector3.new(0, 12, 0), archCenter + dockDir * 10 + Vector3.new(0, 12, 0)),
				cliffColor,
				Enum.Material.Slate
			)
		end
		makePart(
			parent,
			"GorgeStoneArch",
			Vector3.new(r * 0.56, 6.5, 11),
			CFrame.lookAt(archCenter + Vector3.new(0, 26, 0), archCenter + dockDir * 10 + Vector3.new(0, 26, 0)),
			cliffColor,
			Enum.Material.Slate
		)
		-- Front causeway support under TownPlaza
		local plazaSupport = makePart(
			parent,
			"GorgePlazaPad",
			Vector3.new(4.6, 62, 62),
			CFrame.new(isl.center + dockDir * (r * 0.44)) * CFrame.Angles(0, 0, math.rad(90)),
			isl.topColor,
			isl.topMaterial
		)
		plazaSupport.Shape = Enum.PartType.Cylinder

	elseif isl.shape == "RingAtoll" then
		-- 7 rim lobes enclosing a sunken central boss basin + causeway from dock
		local rimCount = 7
		for i = 1, rimCount do
			local ang = (i / rimCount) * math.pi * 2
			local rimPos = isl.center + Vector3.new(math.cos(ang) * (r * 0.60), 0.6, math.sin(ang) * (r * 0.60))
			sculptOrganicLobe(parent, rimPos, r * 0.44, isl.seed + i * 5, isl.topColor, isl.shoreColor, isl.topMaterial)
		end
		-- Sunken basin floor disk
		local basinFloor = makePart(
			parent,
			"AtollBasinFloor",
			Vector3.new(2.4, r * 0.78, r * 0.78),
			CFrame.new(isl.center + Vector3.new(0, -1.2, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			isl.shoreColor,
			Enum.Material.Sand
		)
		basinFloor.Shape = Enum.PartType.Cylinder
		-- Shallow turquoise basin rim ring
		local basinWater = makePart(
			parent,
			"AtollBasinWater",
			Vector3.new(0.8, r * 0.56, r * 0.56),
			CFrame.new(isl.center + Vector3.new(0, -0.2, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			Color3.fromRGB(48, 178, 198),
			Enum.Material.Ice
		)
		basinWater.Shape = Enum.PartType.Cylinder
		basinWater.Transparency = 0.42
		basinWater.CanCollide = false
		basinWater.CastShadow = false
		-- Solid front apron so TownPlaza & Dock sit solidly on land
		local frontApron = makePart(
			parent,
			"AtollPlazaPad",
			Vector3.new(4.6, 66, 66),
			CFrame.new(isl.center + dockDir * (r * 0.44)) * CFrame.Angles(0, 0, math.rad(90)),
			isl.topColor,
			isl.topMaterial
		)
		frontApron.Shape = Enum.PartType.Cylinder

	elseif isl.shape == "FloatingArchipelago" then
		-- Elevated central sky plateau (Y = +18) with tapered basalt underside spikes + 4 satellite sky-rocks
		local skyElev = 18
		sculptOrganicLobe(parent, isl.center + Vector3.new(0, skyElev, 0), r * 0.78, isl.seed, isl.topColor, isl.shoreColor, isl.topMaterial)
		-- Tapered basalt underside spikes
		for i = 1, 5 do
			local ang = (i / 5) * math.pi * 2 + 0.3
			local spikeDist = if i == 1 then 0 else r * 0.34
			local spikeH = if i == 1 then 34 else 22 + (i % 3) * 6
			local spikeW = if i == 1 then r * 0.48 else r * 0.24
			local spikePos = isl.center + Vector3.new(math.cos(ang) * spikeDist, skyElev - spikeH * 0.5 - 1.5, math.sin(ang) * spikeDist)
			local spike = makePart(
				parent,
				"FloatingUndersideSpike_" .. tostring(i),
				Vector3.new(spikeW, spikeH, spikeW),
				CFrame.new(spikePos) * CFrame.Angles(math.rad((i % 2) * 8), ang, math.rad(180)),
				Color3.fromRGB(46, 44, 54),
				Enum.Material.Basalt
			)
			spike.CastShadow = false
		end
		-- 4 satellite sky-rocks + glowing stepping bridges
		local skySats = {
			{ offset = rightDir * (r * 0.92) + Vector3.new(0, skyElev + 4, 0), rad = r * 0.30, seed = 31 },
			{ offset = -rightDir * (r * 0.88) + Vector3.new(0, skyElev - 3, 0), rad = r * 0.28, seed = 37 },
			{ offset = backDir * (r * 0.86) + rightDir * (r * 0.24) + Vector3.new(0, skyElev + 6, 0), rad = r * 0.26, seed = 41 },
			{ offset = backDir * (r * 0.72) - rightDir * (r * 0.42) + Vector3.new(0, skyElev + 2, 0), rad = r * 0.24, seed = 47 },
		}
		for idx, sat in ipairs(skySats) do
			local satCenter = isl.center + sat.offset
			sculptOrganicLobe(parent, satCenter, sat.rad, isl.seed + sat.seed, isl.topColor, isl.shoreColor, isl.topMaterial)
			local dir = Vector3.new(sat.offset.X, 0, sat.offset.Z).Unit
			local bridgeA = isl.center + dir * (r * 0.50) + Vector3.new(0, skyElev + 2.6, 0)
			local bridgeB = satCenter - dir * (sat.rad * 0.50) + Vector3.new(0, 2.6, 0)
			addBridgeSpan(parent, "SkyStepBridge_" .. tostring(idx), bridgeA, bridgeB, 7.5, true)
		end
		-- Accessible lower dock landing ledge + TownPlaza support + ascending stairway to sky plateau
		local landingCenter = isl.center + dockDir * (r * 0.56)
		sculptOrganicLobe(parent, landingCenter, r * 0.52, isl.seed + 53, isl.topColor, isl.shoreColor, isl.topMaterial)
		local stairStart = landingCenter + backDir * (r * 0.16)
		local stairEnd = isl.center + dockDir * (r * 0.18)
		local stairSteps = 10
		for step = 1, stairSteps do
			local frac = (step - 1) / (stairSteps - 1)
			local stepPos = stairStart:Lerp(stairEnd, frac) + Vector3.new(0, 2.2 + frac * skyElev, 0)
			makePart(
				parent,
				"SkyStair_" .. tostring(step),
				Vector3.new(12, 1.6, 4.2),
				CFrame.lookAt(stepPos, stairEnd + Vector3.new(0, stepPos.Y - isl.center.Y, 0)),
				Color3.fromRGB(192, 188, 206),
				Enum.Material.Marble
			)
		end
		-- Lower flat support ring so dock / pier / TownPlaza stay grounded
		local dockGround = makePart(
			parent,
			"FloatingDockGround",
			Vector3.new(4.6, r * 1.12, r * 1.12),
			CFrame.new(isl.center + dockDir * (r * 0.42)) * CFrame.Angles(0, 0, math.rad(90)),
			isl.topColor,
			isl.topMaterial
		)
		dockGround.Shape = Enum.PartType.Cylinder
	else
		sculptOrganicLobe(parent, isl.center, r, isl.seed, isl.topColor, isl.shoreColor, isl.topMaterial)
	end
end

-- Add Blox-Fruits-style stepped hills, cliff ridges, boss plateau, stone stairs & coastal boulders
local function addTerrainHillsAndCliffs(parent: Instance, isl: Islands.IslandDef, plateauGroundY: number?)
	local r = isl.radius
	local groundY = plateauGroundY or 2.3
	local elevOffset = groundY - 2.3
	local isFloating = isl.shape == "FloatingArchipelago"
	local cliffColor = isl.shoreColor:Lerp(Color3.fromRGB(58, 62, 70), 0.45)

	-- Raised back-island cliff hill & Boss Terrace (opposite the dock)
	local toCenter = Vector3.new(-isl.center.X, 0, -isl.center.Z)
	local dockDir = if toCenter.Magnitude > 1 then toCenter.Unit else Vector3.new(0, 0, -1)
	local backDir = -dockDir
	local rightDir = Vector3.new(-dockDir.Z, 0, dockDir.X)

	if isl.index > 0 then
		-- Elevated Boss Ridge Plateau (+10 studs high above plateauGroundY)
		local ridgeDist = if isFloating then r * 0.34 else r * 0.42
		local ridgeScale = if isFloating then 0.56 else 0.72
		local ridgeTopScale = if isFloating then 0.52 else 0.68
		local ridgeCenter = isl.center + backDir * ridgeDist
		local ridge = makePart(
			parent,
			"BossRidgeTerrace",
			Vector3.new(10, r * ridgeScale, r * ridgeScale),
			CFrame.new(ridgeCenter + Vector3.new(0, 5.2 + elevOffset, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			cliffColor,
			Enum.Material.Slate
		)
		ridge.Shape = Enum.PartType.Cylinder

		local ridgeTop = makePart(
			parent,
			"BossRidgeTop",
			Vector3.new(2.2, r * ridgeTopScale, r * ridgeTopScale),
			CFrame.new(ridgeCenter + Vector3.new(0, 10.6 + elevOffset, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			isl.topColor,
			isl.topMaterial
		)
		ridgeTop.Shape = Enum.PartType.Cylinder

		-- Stone stairway climbing smoothly from town plateau up to Boss Ridge
		local stairStart = ridgeCenter + dockDir * (r * (ridgeScale * 0.5))
		for step = 1, 7 do
			local frac = (step - 1) / 6
			local stepPos = stairStart + backDir * (frac * 14) + Vector3.new(0, 2.2 + elevOffset + frac * 9.0, 0)
			makePart(
				parent,
				"RidgeStair_" .. tostring(step),
				Vector3.new(14, 1.8, 3.2),
				CFrame.lookAt(stepPos, stepPos + backDir),
				Color3.fromRGB(132, 134, 142),
				Enum.Material.Cobblestone
			)
		end

		-- Twin scenic side cliffs flanking the ridge + hanging cliff vines
		local vineColor = Color3.fromRGB(52, 118, 62)
		local hillBackDist = if isFloating then r * 0.22 else r * 0.28
		local hillSideDist = if isFloating then r * 0.42 else r * 0.52
		local hillRadScale = if isFloating then 0.28 else 0.36
		for _, side in ipairs({ -1, 1 }) do
			local hillPos = isl.center + backDir * hillBackDist + rightDir * (side * hillSideDist)
			local hill = makePart(
				parent,
				"SideHill_" .. tostring(side),
				Vector3.new(18, r * hillRadScale, r * hillRadScale),
				CFrame.new(hillPos + Vector3.new(0, 8.5 + elevOffset, 0)) * CFrame.Angles(0, 0, math.rad(90)),
				cliffColor,
				Enum.Material.Slate
			)
			hill.Shape = Enum.PartType.Cylinder
			local cap = makePart(
				parent,
				"SideHillCap_" .. tostring(side),
				Vector3.new(3.0, r * (hillRadScale - 0.04), r * (hillRadScale - 0.04)),
				CFrame.new(hillPos + Vector3.new(0, 18.0 + elevOffset, 0)) * CFrame.Angles(0, 0, math.rad(90)),
				isl.topColor,
				isl.topMaterial
			)
			cap.Shape = Enum.PartType.Cylinder
			if isl.index ~= 7 and isl.index ~= 13 and isl.index ~= 14 then
				addHangingVines(parent, hillPos + dockDir * (r * (hillRadScale * 0.48)) + Vector3.new(0, 16.8 + elevOffset, 0), 3, 12, vineColor, 9)
			end
		end
	end

	-- Scattered coastal & hillside rock boulders (clustered low-poly Slate)
	for i = 1, 8 do
		local ang = (i / 8) * math.pi * 2 + (isl.seed * 0.31)
		local dist = if isFloating then r * (0.44 + (i % 3) * 0.08) else r * (0.58 + (i % 3) * 0.11)
		local bPos = isl.center + Vector3.new(math.cos(ang) * dist, 2.5 + elevOffset, math.sin(ang) * dist)
		local bSize = 4.5 + (i % 4) * 2.2
		local rock = makePart(
			parent,
			"Boulder_" .. tostring(i),
			Vector3.new(bSize * 1.2, bSize * 0.85, bSize),
			CFrame.new(bPos) * CFrame.Angles(0, ang, math.rad((i % 3) * 8)),
			cliffColor,
			Enum.Material.Slate
		)
		rock.Shape = Enum.PartType.Ball
		rock.CastShadow = false
	end
end

-- =========================================================================
-- 2. STYLIZED BIOME FOLIAGE, SHRUBS & FRUIT SPAWN TREES (8GB-RAM FPS BUDGET)
-- =========================================================================
local function getBiomeLeafColor(isl: Islands.IslandDef): Color3
	if isl.index == 0 then return Color3.fromRGB(62, 138, 86)
	elseif isl.index == 14 then return Color3.fromRGB(162, 202, 217)
	elseif isl.index == 15 then return Color3.fromRGB(172, 44, 72)
	elseif isl.index == 13 then return Color3.fromRGB(142, 52, 38)
	elseif isl.index == 18 then return Color3.fromRGB(212, 126, 166) -- cherry blossom
	elseif isl.index == 19 then return Color3.fromRGB(136, 88, 206)  -- biolume
	elseif isl.index == 7 then return Color3.fromRGB(114, 140, 66)   -- oasis palm
	elseif isl.index == 20 then return Color3.fromRGB(212, 186, 108) -- golden astral
	else return Color3.fromRGB(62, 112, 68)
	end
end

local function addScenicTree(parent: Instance, pos: Vector3, leafColor: Color3, scale: number, islIndex: number?)
	local s = scale
	local idx = islIndex or 0

	if idx == 7 then
		-- Oasis Palm: 3-segment curved trunk + 5 angled flat frond slabs
		local cur = pos
		local lean = Vector3.new(1.1 * s, 0, 0.5 * s)
		for seg = 1, 3 do
			local nextPos = cur + Vector3.new(0, 4.2 * s, 0) + lean * (seg * 0.45)
			local segPart = makePart(
				parent,
				"PalmTrunk",
				Vector3.new(1.8 * s, 4.6 * s, 1.8 * s),
				CFrame.lookAt((cur + nextPos) * 0.5, nextPos) * CFrame.Angles(math.rad(90), 0, 0),
				Color3.fromRGB(108, 76, 48),
				Enum.Material.WoodPlanks
			)
			segPart.CastShadow = false
			cur = nextPos
		end
		for f = 1, 5 do
			local ang = (f / 5) * math.pi * 2
			local frond = makePart(
				parent,
				"PalmFrond",
				Vector3.new(2.2 * s, 0.45 * s, 7.6 * s),
				CFrame.new(cur) * CFrame.Angles(0, ang, 0) * CFrame.new(0, 0.2 * s, -3.4 * s) * CFrame.Angles(math.rad(-22), 0, 0),
				leafColor,
				Enum.Material.LeafyGrass
			)
			frond.CanCollide = false
			frond.CastShadow = false
		end

	elseif idx == 14 then
		-- Frost Pine: stacked tapering tiers + frost cap
		local trunk = makePart(
			parent,
			"PineTrunk",
			Vector3.new(10 * s, 2.0 * s, 2.0 * s),
			CFrame.new(pos + Vector3.new(0, 5 * s, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			Color3.fromRGB(68, 52, 42),
			Enum.Material.WoodPlanks
		)
		trunk.Shape = Enum.PartType.Cylinder
		local tiers = {
			{ y = 7.5, w = 9.5, h = 3.2, col = Color3.fromRGB(58, 108, 118) },
			{ y = 11.2, w = 7.2, h = 3.2, col = Color3.fromRGB(78, 138, 152) },
			{ y = 14.5, w = 4.6, h = 3.0, col = leafColor },
		}
		for _, t in ipairs(tiers) do
			local tier = makePart(
				parent,
				"PineTier",
				Vector3.new(t.h * s, t.w * s, t.w * s),
				CFrame.new(pos + Vector3.new(0, t.y * s, 0)) * CFrame.Angles(0, 0, math.rad(90)),
				t.col,
				Enum.Material.LeafyGrass
			)
			tier.Shape = Enum.PartType.Cylinder
			tier.CastShadow = false
		end

	elseif idx == 18 then
		-- Cherry Blossom: dark gnarled tilted trunk + wide pastel-pink tiered canopy clusters
		local trunk = makePart(
			parent,
			"SakuraTrunk",
			Vector3.new(12.5 * s, 2.2 * s, 2.2 * s),
			CFrame.new(pos + Vector3.new(0.4 * s, 5.8 * s, 0)) * CFrame.Angles(0, 0, math.rad(82)),
			Color3.fromRGB(62, 42, 44),
			Enum.Material.WoodPlanks
		)
		trunk.Shape = Enum.PartType.Cylinder
		local clusters = {
			{ off = Vector3.new(0.8, 12.2, 0), sz = Vector3.new(13.5, 4.6, 12.5), tint = 0.0 },
			{ off = Vector3.new(-3.8, 11.2, 2.4), sz = Vector3.new(9.2, 3.8, 8.8), tint = 0.14 },
			{ off = Vector3.new(4.2, 13.6, -1.8), sz = Vector3.new(8.6, 3.6, 8.4), tint = 0.22 },
		}
		for _, c in ipairs(clusters) do
			local part = makePart(
				parent,
				"SakuraCanopy",
				c.sz * s,
				CFrame.new(pos + c.off * s),
				leafColor:Lerp(Color3.fromRGB(217, 198, 208), c.tint),
				Enum.Material.LeafyGrass
			)
			part.Shape = Enum.PartType.Ball
			part.CastShadow = false
		end

	elseif idx == 13 or idx == 19 then
		-- Volcanic / Biolume Crystal Spore Tree: twisted Basalt branch + glowing spore cap (no PointLight spam!)
		local trunk = makePart(
			parent,
			"SporeTrunk",
			Vector3.new(2.0 * s, 11 * s, 2.0 * s),
			CFrame.new(pos + Vector3.new(0, 5.2 * s, 0)) * CFrame.Angles(math.rad(10), 0, math.rad(-8)),
			Color3.fromRGB(48, 42, 46),
			Enum.Material.Basalt
		)
		local branch = makePart(
			parent,
			"SporeBranch",
			Vector3.new(1.2 * s, 6.5 * s, 1.2 * s),
			CFrame.new(pos + Vector3.new(2.2 * s, 8.5 * s, 0.8 * s)) * CFrame.Angles(0, 0, math.rad(-32)),
			Color3.fromRGB(48, 42, 46),
			Enum.Material.Basalt
		)
		branch.CastShadow = false
		local cap = makePart(
			parent,
			"SporeCap",
			Vector3.new(8.5 * s, 3.6 * s, 8.5 * s),
			CFrame.new(pos + Vector3.new(-0.4 * s, 11.8 * s, 0)),
			leafColor,
			Enum.Material.Neon
		)
		cap.Shape = Enum.PartType.Ball
		cap.Transparency = 0.24
		cap.CastShadow = false
		local sideCap = makePart(
			parent,
			"SporeCapSmall",
			Vector3.new(4.8 * s, 2.6 * s, 4.8 * s),
			CFrame.new(pos + Vector3.new(4.2 * s, 11.2 * s, 1.2 * s)),
			leafColor:Lerp(Color3.fromRGB(214, 210, 216), 0.16),
			Enum.Material.Neon
		)
		sideCap.Shape = Enum.PartType.Ball
		sideCap.Transparency = 0.28
		sideCap.CastShadow = false

	else
		-- Temperate / Sanctuary: tilted trunk + 3 offset rounded clusters (CastShadow = false on leaves)
		local tilt = if (math.floor(pos.X + pos.Z) % 2 == 0) then 84 else 96
		local trunk = makePart(
			parent,
			"TreeTrunk",
			Vector3.new(12 * s, 2.3 * s, 2.3 * s),
			CFrame.new(pos + Vector3.new(0, 6 * s, 0)) * CFrame.Angles(0, 0, math.rad(tilt)),
			Color3.fromRGB(98, 64, 38),
			Enum.Material.WoodPlanks
		)
		trunk.Shape = Enum.PartType.Cylinder

		local mainCanopy = makePart(parent, "TreeCanopyMain", Vector3.new(11 * s, 7.5 * s, 11 * s), CFrame.new(pos + Vector3.new(0, 12.5 * s, 0)), leafColor, Enum.Material.LeafyGrass)
		mainCanopy.Shape = Enum.PartType.Ball
		mainCanopy.CastShadow = false
		local topCanopy = makePart(parent, "TreeCanopyTop", Vector3.new(7.5 * s, 5.5 * s, 7.5 * s), CFrame.new(pos + Vector3.new(0, 16.5 * s, 0)), leafColor:Lerp(Color3.fromRGB(214, 216, 206), 0.14), Enum.Material.LeafyGrass)
		topCanopy.Shape = Enum.PartType.Ball
		topCanopy.CastShadow = false
		local sideCanopy = makePart(parent, "TreeCanopySide", Vector3.new(7 * s, 5.5 * s, 7 * s), CFrame.new(pos + Vector3.new(3.2 * s, 11.5 * s, 2.2 * s)), leafColor:Lerp(Color3.new(0, 0, 0), 0.08), Enum.Material.LeafyGrass)
		sideCanopy.Shape = Enum.PartType.Ball
		sideCanopy.CastShadow = false
	end
end

-- Low biome shrubs + clustered Slate outcrop rocks (zero physics, CastShadow = false)
local function addBiomeFloraProps(parent: Instance, isl: Islands.IslandDef, groundY: number, avoidPos: Vector3)
	local leafCol = getBiomeLeafColor(isl)
	local rockCol = isl.shoreColor:Lerp(Color3.fromRGB(68, 72, 82), 0.5)
	for i = 1, 6 do
		local ang = (i / 6) * math.pi * 2 + (isl.seed * 0.43)
		local dist = isl.radius * (0.42 + (i % 3) * 0.13)
		local p = isl.center + Vector3.new(math.cos(ang) * dist, groundY + 1.0, math.sin(ang) * dist)
		if (p - avoidPos).Magnitude > 22 then
			local bush = makePart(parent, "BiomeShrub_" .. tostring(i), Vector3.new(4.2, 2.6, 3.8), CFrame.new(p), leafCol:Lerp(Color3.fromRGB(28, 34, 24), 0.18), Enum.Material.LeafyGrass)
			bush.Shape = Enum.PartType.Ball
			bush.CanCollide = false
			bush.CastShadow = false
			local bushSub = makePart(parent, "BiomeShrubB_" .. tostring(i), Vector3.new(2.8, 2.0, 2.6), CFrame.new(p + Vector3.new(2.0, -0.3, 1.2)), leafCol, Enum.Material.LeafyGrass)
			bushSub.Shape = Enum.PartType.Ball
			bushSub.CanCollide = false
			bushSub.CastShadow = false
		end
	end
	for i = 1, 4 do
		local ang = (i / 4) * math.pi * 2 + (isl.seed * 0.67)
		local dist = isl.radius * (0.48 + (i % 2) * 0.14)
		local rp = isl.center + Vector3.new(math.cos(ang) * dist, groundY + 0.9, math.sin(ang) * dist)
		if (rp - avoidPos).Magnitude > 24 then
			local r1 = makePart(parent, "SlateOutcrop_" .. tostring(i), Vector3.new(3.8, 2.4, 3.2), CFrame.new(rp) * CFrame.Angles(0, ang, math.rad(12)), rockCol, Enum.Material.Slate)
			r1.CastShadow = false
			local r2 = makePart(parent, "SlateOutcropB_" .. tostring(i), Vector3.new(2.4, 1.8, 2.2), CFrame.new(rp + Vector3.new(1.8, -0.3, -1.0)) * CFrame.Angles(0, ang + 0.6, math.rad(-8)), rockCol, Enum.Material.Slate)
			r2.CastShadow = false
		end
	end
end

-- Build a FruitSpawnTree (tagged for WildFruitTreeService 3/day spawner, max 1 fruit per tree)
local function addFruitTree(parent: Instance, pos: Vector3, leafColor: Color3, islIndex: number?)
	addScenicTree(parent, pos, leafColor, 1.15, islIndex)
	local marker = makePart(parent, "FruitSpawnTree", Vector3.new(13, 8.5, 13), CFrame.new(pos + Vector3.new(0, 14.5, 0)), leafColor, Enum.Material.Grass)
	marker.Shape = Enum.PartType.Ball
	marker.Transparency = 1
	marker.CanCollide = false
	marker.CastShadow = false
	CollectionService:AddTag(marker, "FruitSpawnTree")
	table.insert(WorldBuilder.FRUIT_SPAWN_TREES, pos + Vector3.new(0, 2.6, 0))
end

-- =========================================================================
-- 3. 3D BUILDINGS, HOUSES, MARKET STALLS, LAMPS, TOWERS & HARBOR PROPS
-- =========================================================================
local function getBuildingStyle(islIndex: number): (string, string, Enum.Material, Enum.Material)
	if islIndex == 1 or islIndex == 2 or islIndex == 3 or islIndex == 17 then
		return "TarosVictorianBrick", "TarosWeatheredSlate", Enum.Material.Brick, Enum.Material.Slate
	elseif islIndex == 4 or islIndex == 6 or islIndex == 7 or islIndex == 8 or islIndex == 12 then
		return "TarosWarmPlaster", "TarosVictorianBrick", Enum.Material.SmoothPlastic, Enum.Material.Brick
	elseif islIndex == 5 or islIndex == 9 or islIndex == 10 or islIndex == 20 then
		return "TarosMarbleTemple", "TarosWeatheredSlate", Enum.Material.Marble, Enum.Material.Slate
	elseif islIndex == 11 or islIndex == 13 or islIndex == 14 or islIndex == 15 or islIndex == 19 then
		local rPreset = if islIndex == 14 then "TarosGlacierIce" else "TarosVolcanicBasalt"
		local rMat = if islIndex == 14 then Enum.Material.Ice else Enum.Material.Basalt
		return "TarosWeatheredSlate", rPreset, Enum.Material.Slate, rMat
	else
		return "TarosAgedTimber", "TarosWeatheredSlate", Enum.Material.WoodPlanks, Enum.Material.Slate
	end
end

local function addBuilding(parent: Instance, name: string, cf: CFrame, width: number, height: number, depth: number, wallColor: Color3, roofColor: Color3, trimColor: Color3, wallPreset: string?, roofPreset: string?, wallMat: Enum.Material?, roofMat: Enum.Material?)
	local model = Instance.new("Model")
	model.Name = name
	model.Parent = parent

	local wMat = wallMat or Enum.Material.Brick
	local rMat = roofMat or Enum.Material.Slate

	-- Foundation plinth
	makePart(model, "Foundation", Vector3.new(width + 1.4, 2.2, depth + 1.4), cf * CFrame.new(0, 1.1, 0), Color3.fromRGB(92, 94, 102), Enum.Material.Cobblestone)
	-- Main walls with biome-varied PBR preset
	local walls = makePart(model, "Walls", Vector3.new(width, height, depth), cf * CFrame.new(0, 2.2 + height * 0.5, 0), wallColor, wMat)
	if wallPreset then
		PbrPalette.applySurface(walls, wallPreset, wallColor)
	end
	-- Timber/accent corner pillars
	for _, sx in ipairs({ -1, 1 }) do
		for _, sz in ipairs({ -1, 1 }) do
			makePart(model, "Pillar", Vector3.new(1.2, height + 0.4, 1.2), cf * CFrame.new(sx * (width * 0.5), 2.2 + height * 0.5, sz * (depth * 0.5)), trimColor, Enum.Material.Wood)
		end
	end
	-- Symmetric pitched gabled roof (2 mirrored WedgeParts + RidgeBeam + EaveTrim + Chimney)
	local roofY = 2.2 + height
	local roofLen = depth + 2.4
	local roofHalfW = (width + 2.6) * 0.5
	local roofH = math.clamp(width * 0.28, 3.8, 7.2)
	for _, side in ipairs({ -1, 1 }) do
		makeWedge(
			model,
			if side < 0 then "RoofSlopeL" else "RoofSlopeR",
			Vector3.new(roofLen, roofH, roofHalfW),
			cf * CFrame.new(side * roofHalfW * 0.5, roofY + roofH * 0.5, 0) * CFrame.Angles(0, if side < 0 then math.pi / 2 else -math.pi / 2, 0),
			roofColor,
			rMat,
			roofPreset
		)
		local eave = makePart(
			model,
			if side < 0 then "EaveTrimL" else "EaveTrimR",
			Vector3.new(0.55, 0.75, roofLen + 0.2),
			cf * CFrame.new(side * (roofHalfW - 0.15), roofY + 0.2, 0),
			trimColor,
			Enum.Material.Wood
		)
		eave.CastShadow = false
	end
	local ridgeBeam = makePart(model, "RidgeBeam", Vector3.new(0.95, 0.95, roofLen + 0.6), cf * CFrame.new(0, roofY + roofH - 0.1, 0), trimColor, Enum.Material.Wood)
	ridgeBeam.CastShadow = false
	local chimney = makePart(model, "Chimney", Vector3.new(2.2, roofH * 0.85 + 2.2, 2.2), cf * CFrame.new(width * 0.28, roofY + roofH * 0.62, depth * 0.24), Color3.fromRGB(94, 90, 96), Enum.Material.Brick)
	PbrPalette.applySurface(chimney, "TarosVictorianBrick", Color3.fromRGB(94, 90, 96))
	chimney.CastShadow = false
	-- Front door
	makePart(model, "Door", Vector3.new(4.2, 7.2, 0.6), cf * CFrame.new(0, 5.8, -depth * 0.5 - 0.1), Color3.fromRGB(82, 52, 32), Enum.Material.WoodPlanks)
	-- Warm glazed windows (SmoothPlastic 212,182,118 with subtle sky reflection — never blown-out Neon)
	for _, sx in ipairs({ -1, 1 }) do
		local wFront = makePart(model, "WindowFront", Vector3.new(3.2, 3.4, 0.5), cf * CFrame.new(sx * (width * 0.3), 2.2 + height * 0.58, -depth * 0.5 - 0.1), Color3.fromRGB(212, 182, 118), Enum.Material.SmoothPlastic)
		wFront.Reflectance = 0.12
		local wSide = makePart(model, "WindowSide", Vector3.new(0.5, 3.4, 3.2), cf * CFrame.new(sx * (width * 0.5 + 0.1), 2.2 + height * 0.58, 0), Color3.fromRGB(212, 182, 118), Enum.Material.SmoothPlastic)
		wSide.Reflectance = 0.12
	end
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

local function addStreetLamp(parent: Instance, pos: Vector3, glowColor: Color3)
	makePart(parent, "LampPost", Vector3.new(0.7, 11, 0.7), CFrame.new(pos + Vector3.new(0, 5.5, 0)), Color3.fromRGB(48, 52, 60), Enum.Material.Metal)
	local bulbCol = PbrPalette.clampAlbedo(glowColor, false)
	local bulb = makePart(parent, "LampBulb", Vector3.new(1.5, 1.7, 1.5), CFrame.new(pos + Vector3.new(0, 11.4, 0)), bulbCol, Enum.Material.Neon)
	attachBudgetLight(bulb, bulbCol, 28, 1.45)
end

local function addWatchtower(parent: Instance, cf: CFrame, wallColor: Color3, accentColor: Color3)
	makePart(parent, "TowerShaft", Vector3.new(11, 28, 11), cf * CFrame.new(0, 14, 0), wallColor, Enum.Material.Cobblestone)
	makePart(parent, "TowerDeck", Vector3.new(14.5, 2.4, 14.5), cf * CFrame.new(0, 29, 0), accentColor, Enum.Material.WoodPlanks)
	makePart(parent, "TowerRoof", Vector3.new(13, 5.5, 13), cf * CFrame.new(0, 36.5, 0), Color3.fromRGB(64, 68, 78), Enum.Material.Slate)
	for _, sx in ipairs({ -5.5, 5.5 }) do
		for _, sz in ipairs({ -5.5, 5.5 }) do
			makePart(parent, "TowerPost", Vector3.new(1.2, 6, 1.2), cf * CFrame.new(sx, 33, sz), Color3.fromRGB(82, 54, 34), Enum.Material.WoodPlanks)
		end
	end
end

-- Tall, cheap long-range silhouette lighthouse/spire so islands read clearly across the ocean (0 extra PointLights!)
local function addHorizonSpire(parent: Instance, isl: Islands.IslandDef, basePos: Vector3)
	local spireH = 140 + (isl.index % 4) * 20
	local shaftColor = Color3.fromRGB(204, 196, 182):Lerp(isl.shoreColor, 0.3)
	local base = makePart(parent, "HorizonSpireBase", Vector3.new(20, 26, 20), CFrame.new(basePos + Vector3.new(0, 13, 0)), Color3.fromRGB(92, 96, 108), Enum.Material.Cobblestone)
	base.CastShadow = true

	local mid = makePart(parent, "HorizonSpireShaft", Vector3.new(13, spireH * 0.65, 13), CFrame.new(basePos + Vector3.new(0, 26 + spireH * 0.325, 0)), shaftColor, Enum.Material.Slate)
	mid.CastShadow = false

	local gallery = makePart(parent, "HorizonSpireGallery", Vector3.new(18, 4.5, 18), CFrame.new(basePos + Vector3.new(0, 26 + spireH * 0.65 + 2.2, 0)), isl.accentColor, Enum.Material.Metal)
	PbrPalette.applySurface(gallery, "TarosBrushedBrass", isl.accentColor)
	CollectionService:AddTag(gallery, "PbrHeroMetal")
	gallery.CastShadow = false

	local lantern = makePart(parent, "HorizonSpireLantern", Vector3.new(10, 14, 10), CFrame.new(basePos + Vector3.new(0, 26 + spireH * 0.65 + 11.5, 0)), isl.accentColor, Enum.Material.Neon)
	lantern.CanCollide = false
	lantern.CastShadow = false

	local finial = makePart(parent, "HorizonSpireFinial", Vector3.new(4, spireH * 0.24, 4), CFrame.new(basePos + Vector3.new(0, 26 + spireH * 0.65 + 18.5 + spireH * 0.12, 0)), Color3.fromRGB(194, 152, 62), Enum.Material.Metal)
	PbrPalette.applySurface(finial, "TarosBrushedBrass")
	finial.CanCollide = false
	finial.CastShadow = false
end

-- Build Blox-Fruits-style town square, buildings, trees, stalls & lamps on any progression island (#1..#20)
local function populateIslandTownAndNature(folder: Instance, isl: Islands.IslandDef, plateauGroundY: number?)
	local toCenter = Vector3.new(-isl.center.X, 0, -isl.center.Z)
	local dockDir = if toCenter.Magnitude > 1 then toCenter.Unit else Vector3.new(0, 0, -1)
	local rightDir = Vector3.new(-dockDir.Z, 0, dockDir.X)
	local r = isl.radius
	local groundY = plateauGroundY or 2.3
	local elevOffset = groundY - 2.3
	local isFloating = isl.shape == "FloatingArchipelago"
	local leafCol = getBiomeLeafColor(isl)

	-- Cobblestone plaza walkway leading straight from the dock (or SkyStair top) into the town square
	local plazaDist = if isFloating then r * 0.30 else r * 0.44
	local plazaPos = isl.center + dockDir * plazaDist + Vector3.new(0, groundY + 0.15, 0)
	local plaza = makePart(
		folder,
		"TownPlaza",
		Vector3.new(44, 0.5, 34),
		CFrame.lookAt(plazaPos, plazaPos - dockDir),
		Color3.fromRGB(124, 122, 118),
		Enum.Material.Cobblestone
	)
	CollectionService:AddTag(plaza, "PbrHeroStone")

	-- 3 Styled Buildings framing the town square with biome-varied PBR presets & pitched WedgePart roofs
	local wallPreset, roofPreset, wallMat, roofMat = getBuildingStyle(isl.index)
	local wallCol = isl.topColor:Lerp(Color3.fromRGB(196, 188, 170), 0.65)
	local roofCol = isl.accentColor:Lerp(Color3.fromRGB(64, 68, 78), 0.60)
	local trimCol = Color3.fromRGB(92, 64, 42)

	local leftHousePos = plazaPos - rightDir * 28 - dockDir * 6
	addBuilding(folder, "TownHall", CFrame.lookAt(leftHousePos, plazaPos), 20, 13, 16, wallCol, roofCol, trimCol, wallPreset, roofPreset, wallMat, roofMat)

	local rightHousePos = plazaPos + rightDir * 28 - dockDir * 4
	addBuilding(folder, "HarborTavern", CFrame.lookAt(rightHousePos, plazaPos), 18, 12, 15, wallCol:Lerp(Color3.fromRGB(186, 168, 144), 0.4), roofCol, trimCol, wallPreset, roofPreset, wallMat, roofMat)

	local backHousePos = isl.center + rightDir * (if isFloating then r * 0.34 else r * 0.42) + Vector3.new(0, groundY, 0)
	addBuilding(folder, "GuildOutpost", CFrame.lookAt(backHousePos, isl.center + Vector3.new(0, groundY, 0)), 16, 11, 14, wallCol, roofCol, trimCol, wallPreset, roofPreset, wallMat, roofMat)

	-- Landmark Watchtower / Windmill / Spire + Long-Range Horizon Lighthouse Silhouette
	local towerPos = isl.center - rightDir * (if isFloating then r * 0.36 else r * 0.46) + dockDir * (r * 0.14) + Vector3.new(0, groundY, 0)
	addWatchtower(folder, CFrame.lookAt(towerPos, isl.center + Vector3.new(0, groundY, 0)), Color3.fromRGB(98, 102, 110), isl.accentColor)
	local spirePos = isl.center + rightDir * (if isFloating then r * 0.38 else r * 0.50) - dockDir * (r * 0.24) + Vector3.new(0, groundY, 0)
	addHorizonSpire(folder, isl, spirePos)

	-- Market Stalls right beside the Town Plaza (for Quest Giver & Weapon/Grapple Seller)
	local questStallPos = plazaPos - rightDir * 12 + dockDir * 4
	addMarketStall(folder, "QuestKiosk", CFrame.lookAt(questStallPos, plazaPos), Color3.fromRGB(48, 88, 152))

	local weaponStallPos = plazaPos + rightDir * 12 + dockDir * 4
	addMarketStall(folder, "WeaponTraderStall", CFrame.lookAt(weaponStallPos, plazaPos), isl.accentColor)

	-- Street lamps & harbor crates along the plaza (calibrated warm harbor lamp core)
	local warmLamp = Color3.fromRGB(217, 188, 118)
	addStreetLamp(folder, plazaPos - rightDir * 18 + dockDir * 12, warmLamp)
	addStreetLamp(folder, plazaPos + rightDir * 18 + dockDir * 12, warmLamp)
	addStreetLamp(folder, plazaPos - rightDir * 18 - dockDir * 12, warmLamp)
	addStreetLamp(folder, plazaPos + rightDir * 18 - dockDir * 12, warmLamp)

	for c = 1, 4 do
		local cratePos = plazaPos + dockDir * 14 + rightDir * ((c - 2.5) * 4.2) + Vector3.new(0, 1.5, 0)
		makePart(folder, "HarborCrate_" .. tostring(c), Vector3.new(3.0, 3.0, 3.0), CFrame.new(cratePos) * CFrame.Angles(0, c * 0.4, 0), Color3.fromRGB(108, 76, 48), Enum.Material.WoodPlanks)
	end

	-- 10 Lush Biome-Styled Scenic Trees around the island perimeter + 2 Tagged FruitSpawnTrees
	for t = 1, 10 do
		local ang = (t / 10) * math.pi * 2 + (isl.seed * 0.19)
		local dist = if isFloating then r * (0.42 + (t % 2) * 0.12) else r * (0.55 + (t % 2) * 0.16)
		local tPos = isl.center + Vector3.new(math.cos(ang) * dist, groundY, math.sin(ang) * dist)
		if (tPos - plazaPos).Magnitude > 26 then
			addScenicTree(folder, tPos, leafCol, 0.9 + (t % 3) * 0.18, isl.index)
		end
	end
	local fruitDist = if isFloating then r * 0.44 else r * 0.56
	addFruitTree(folder, isl.center + rightDir * fruitDist + Vector3.new(0, groundY, 0), leafCol, isl.index)
	addFruitTree(folder, isl.center - rightDir * fruitDist + Vector3.new(0, groundY, 0), leafCol, isl.index)
	addBiomeFloraProps(folder, isl, groundY, plazaPos)

	-- #3 Interactive Hidden Treasure Chests (Bronze / Silver / Gold — respawn on timer!)
	local goldRidgeDist = if isFloating then r * 0.34 else r * 0.52
	local chestTiers = {
		{ tier = "Bronze", col = Color3.fromRGB(168, 108, 54), verits = 400 + isl.index * 180, tarots = 0, pos = leftHousePos + rightDir * 12 + Vector3.new(0, 1.4, 0), respawn = 90 },
		{ tier = "Silver", col = Color3.fromRGB(184, 192, 206), verits = 900 + isl.index * 360, tarots = 5, pos = towerPos + dockDir * 9 + Vector3.new(0, 1.4, 0), respawn = 150 },
		{ tier = "Gold", col = Color3.fromRGB(204, 166, 56), verits = 2000 + isl.index * 720, tarots = 18, pos = isl.center - dockDir * goldRidgeDist + rightDir * 14 + Vector3.new(0, 12.2 + elevOffset, 0), respawn = 240 },
	}
	for _, ch in ipairs(chestTiers) do
		local chest = makePart(folder, ch.tier .. "Chest", Vector3.new(3.6, 2.4, 2.6), CFrame.new(ch.pos), ch.col, Enum.Material.Metal)
		PbrPalette.applySurface(chest, if ch.tier == "Gold" then "TarosBrushedBrass" else "TarosForgedSteel", ch.col)
		local lid = makePart(folder, ch.tier .. "ChestTrim", Vector3.new(3.8, 0.5, 2.8), CFrame.new(ch.pos + Vector3.new(0, 1.1, 0)), Color3.fromRGB(48, 36, 28), Enum.Material.WoodPlanks)
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = "Open " .. ch.tier .. " Chest"
		prompt.ObjectText = string.format("+%d V|%s", ch.verits, if ch.tarots > 0 then (" +" .. tostring(ch.tarots) .. " Tarots") else "")
		prompt.KeyboardKeyCode = Enum.KeyCode.E
		prompt.GamepadKeyCode = Enum.KeyCode.ButtonY
		prompt.HoldDuration = 0.25
		prompt.MaxActivationDistance = 12
		prompt.RequiresLineOfSight = false
		prompt.Parent = chest
		local onCooldown = false
		prompt.Triggered:Connect(function(player: Player)
			if onCooldown then return end
			onCooldown = true
			chest.Transparency = 0.85
			lid.Transparency = 0.85
			prompt.Enabled = false
			if WorldBuilder.onChestOpened then
				WorldBuilder.onChestOpened(player, ch.tier, ch.verits, ch.tarots)
			end
			task.delay(ch.respawn, function()
				if chest.Parent then
					chest.Transparency = 0
					lid.Transparency = 0
					prompt.Enabled = true
					onCooldown = false
				end
			end)
		end)
	end

	-- #43 Astral Fast-Travel Portal on key hub islands (#1, #6, #12, #20)
	if isl.index == 1 or isl.index == 6 or isl.index == 12 or isl.index == 20 then
		local portalPos = plazaPos - dockDir * 16 + Vector3.new(0, 5.5, 0)
		makePart(folder, "PortalPillarL", Vector3.new(2.2, 12, 2.2), CFrame.new(portalPos - rightDir * 5.2), Color3.fromRGB(206, 202, 214), Enum.Material.Marble)
		makePart(folder, "PortalPillarR", Vector3.new(2.2, 12, 2.2), CFrame.new(portalPos + rightDir * 5.2), Color3.fromRGB(206, 202, 214), Enum.Material.Marble)
		local arch = makePart(folder, "PortalArch", Vector3.new(13, 2.2, 2.6), CFrame.new(portalPos + Vector3.new(0, 6.2, 0)), Color3.fromRGB(194, 152, 62), Enum.Material.Metal)
		PbrPalette.applySurface(arch, "TarosBrushedBrass")
		CollectionService:AddTag(arch, "PbrHeroMetal")
		local gate = makePart(folder, "AstralGate", Vector3.new(8.5, 10.5, 0.8), CFrame.lookAt(portalPos, plazaPos), Color3.fromRGB(78, 186, 214), Enum.Material.Neon)
		gate.Transparency = 0.38
		gate.CanCollide = false
		addPrompt(gate, "Astral Warp", "JourneyMap Fast-Travel Gate", "JourneyMap", { islandIndex = isl.index })
	end
end

-- =========================================================================
-- 4. SELECTIVE CAVES & WALK-THROUGH FAKE WALL CHAMBERS
-- =========================================================================
local function addSelectiveCave(parent: Instance, isl: Islands.IslandDef, plateauGroundY: number?)
	local center = isl.center
	local radius = isl.radius
	local groundY = plateauGroundY or 2.3
	local rockColor = isl.shoreColor:Lerp(Color3.fromRGB(58, 62, 70), 0.48)
	local basaltColor = Color3.fromRGB(48, 42, 46)
	local accentColor = isl.accentColor
	local cavePos = center + Vector3.new(radius * 0.36, groundY - 0.1, -radius * 0.30)

	-- Sculpted tapering cliff-arch wedges framing the cavern mouth (no 4-box shoebox!)
	for _, side in ipairs({ -1, 1 }) do
		-- Outer angled buttress pillar leaning inward
		makeWedge(
			parent,
			if side < 0 then "CaveButtressL" else "CaveButtressR",
			Vector3.new(7, 15, 22),
			CFrame.new(cavePos + Vector3.new(side * 9.8, 7.2, 0)) * CFrame.Angles(0, 0, side * math.rad(16)),
			rockColor,
			Enum.Material.Slate,
			"TarosWeatheredSlate"
		)
		-- Upper curved arch haunch closing smoothly over the mouth
		makeWedge(
			parent,
			if side < 0 then "CaveArchCrownL" else "CaveArchCrownR",
			Vector3.new(12, 8.5, 11.5),
			CFrame.new(cavePos + Vector3.new(side * 5.2, 15.2, 0.4)) * CFrame.Angles(0, if side < 0 then math.pi / 2 else -math.pi / 2, math.rad(-side * 12)),
			rockColor:Lerp(basaltColor, 0.35),
			Enum.Material.Slate,
			"TarosWeatheredSlate"
		)
	end
	-- Staggered volcanic basalt ribs stepping back along the cavern ceiling for organic silhouette
	for rIdx = 1, 4 do
		local zOff = 7.5 - (rIdx - 1) * 5.2
		local archW = 24 - rIdx * 1.8
		local archH = 19.2 - rIdx * 1.2
		local rib = makePart(
			parent,
			"CaveBasaltRib_" .. tostring(rIdx),
			Vector3.new(archW, 3.8 + (rIdx % 2) * 1.2, 4.4),
			CFrame.new(cavePos + Vector3.new(0, archH, zOff)) * CFrame.Angles(math.rad(-8 + rIdx * 3), 0, math.rad((rIdx % 2 == 0) and 4 or -4)),
			basaltColor,
			Enum.Material.Basalt
		)
		PbrPalette.applySurface(rib, "TarosVolcanicBasalt", basaltColor)
		rib.CastShadow = (rIdx <= 2)
		for _, side in ipairs({ -1, 1 }) do
			local flankRib = makePart(
				parent,
				"CaveSideRib_" .. tostring(rIdx) .. "_" .. tostring(side),
				Vector3.new(4.2, 16 - rIdx * 0.9, 4.6),
				CFrame.new(cavePos + Vector3.new(side * (9.6 - rIdx * 0.6), 7.8 - rIdx * 0.4, zOff)) * CFrame.Angles(0, side * math.rad(10), side * math.rad(14)),
				basaltColor,
				Enum.Material.Basalt
			)
			PbrPalette.applySurface(flankRib, "TarosVolcanicBasalt", basaltColor)
			flankRib.CastShadow = false
		end
	end
	-- Sloped rear cavern cap wedge sealing the grotto cleanly
	makeWedge(
		parent,
		"CaveBackCap",
		Vector3.new(20, 17, 9.5),
		CFrame.new(cavePos + Vector3.new(0, 8.2, -11.5)) * CFrame.Angles(0, math.pi, 0),
		rockColor,
		Enum.Material.Slate,
		"TarosWeatheredSlate"
	)

	-- Glowing central crystal (ONLY CaveCrystal stays Neon!) + volcanic basalt/slate stalagmites
	local crystal = makePart(parent, "CaveCrystal", Vector3.new(2.4, 5.5, 2.4), CFrame.new(cavePos + Vector3.new(0, 2.8, -5.5)), accentColor, Enum.Material.Neon)
	attachBudgetLight(crystal, accentColor, 28, 1.8)
	local stalagmites = {
		{ off = Vector3.new(-4.2, 2.0, -5.0), sz = Vector3.new(1.8, 4.4, 1.8), tilt = 12 },
		{ off = Vector3.new(4.4, 2.4, -4.5), sz = Vector3.new(2.0, 5.2, 2.0), tilt = -14 },
		{ off = Vector3.new(-3.6, 1.4, 2.2), sz = Vector3.new(1.4, 3.0, 1.4), tilt = 8 },
	}
	for sIdx, st in ipairs(stalagmites) do
		local isBasalt = (sIdx % 2 == 1)
		local stoneCol = if isBasalt then Color3.fromRGB(48, 42, 46) else Color3.fromRGB(72, 76, 86)
		local sm = makePart(
			parent,
			"CaveStalagmite_" .. tostring(sIdx),
			st.sz,
			CFrame.new(cavePos + st.off) * CFrame.Angles(0, sIdx * 0.8, math.rad(st.tilt)),
			stoneCol,
			if isBasalt then Enum.Material.Basalt else Enum.Material.Slate
		)
		PbrPalette.applySurface(sm, if isBasalt then "TarosVolcanicBasalt" else "TarosWeatheredSlate", stoneCol)
		sm.CastShadow = false
	end

	-- Hanging vines framing the cave mouth (zero collision, no shadows)
	addHangingVines(parent, cavePos + Vector3.new(0, 14.2, 9.2), 4, 10, Color3.fromRGB(48, 112, 62), 6.2)

	-- Rewarding hidden crystal chest inside each of the 7 selective caves
	local caveVerits = 1600 + isl.index * 520
	local caveTarots = 12 + isl.index
	local chestPos = cavePos + Vector3.new(0, 1.2, -1.5)
	local chest = makePart(parent, "CaveCrystalChest", Vector3.new(3.8, 2.5, 2.8), CFrame.new(chestPos), accentColor, Enum.Material.Metal)
	local lid = makePart(parent, "CaveCrystalChestLid", Vector3.new(4.0, 0.55, 3.0), CFrame.new(chestPos + Vector3.new(0, 1.15, 0)), Color3.fromRGB(42, 34, 52), Enum.Material.WoodPlanks)
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Open Cave Crystal Chest"
	prompt.ObjectText = string.format("+%d V| +%d Tarots", caveVerits, caveTarots)
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonY
	prompt.HoldDuration = 0.3
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.Parent = chest
	local onCooldown = false
	prompt.Triggered:Connect(function(player: Player)
		if onCooldown then return end
		onCooldown = true
		chest.Transparency = 0.85
		lid.Transparency = 0.85
		prompt.Enabled = false
		if WorldBuilder.onChestOpened then
			WorldBuilder.onChestOpened(player, "Crystal", caveVerits, caveTarots)
		end
		task.delay(180, function()
			if chest.Parent then
				chest.Transparency = 0
				lid.Transparency = 0
				prompt.Enabled = true
				onCooldown = false
			end
		end)
	end)
end

local function addFakeWallChamber(parent: Instance, isl: Islands.IslandDef, plateauGroundY: number?)
	if not isl.fakeWallSecret then
		return
	end
	local groundY = plateauGroundY or 2.3
	local isFloating = isl.shape == "FloatingArchipelago"
	local offsetScale = if isFloating then 0.34 else 0.42
	local chamberPos = isl.center + Vector3.new(-isl.radius * offsetScale, groundY + 0.7, -isl.radius * (if isFloating then 0.24 else 0.32))
	makePart(parent, "SecretWallL", Vector3.new(2, 12, 14), CFrame.new(chamberPos + Vector3.new(-7, 5, 0)), isl.shoreColor, Enum.Material.Slate)
	makePart(parent, "SecretWallR", Vector3.new(2, 12, 14), CFrame.new(chamberPos + Vector3.new(7, 5, 0)), isl.shoreColor, Enum.Material.Slate)
	makePart(parent, "SecretWallB", Vector3.new(16, 12, 2), CFrame.new(chamberPos + Vector3.new(0, 5, -7)), isl.shoreColor, Enum.Material.Slate)
	makePart(parent, "SecretRoof", Vector3.new(16, 2, 16), CFrame.new(chamberPos + Vector3.new(0, 11.5, 0)), isl.shoreColor, Enum.Material.Slate)

	local fakeWall = makePart(parent, "FakeWall", Vector3.new(12, 11, 1.4), CFrame.new(chamberPos + Vector3.new(0, 5, 7)), isl.shoreColor, Enum.Material.Slate)
	fakeWall.CanCollide = false
	CollectionService:AddTag(fakeWall, "FakeWall")

	local isRelicLore = string.find(isl.fakeWallSecret, "Relic Lore Plaque", 1, true) ~= nil
	local npc = NpcRigBuilder.buildRig({
		name = if isl.index == 5
			then "Observation Haki Master"
			elseif isl.index == 20 then "Preview Archivist"
			else "Secret Master",
		title = isl.fakeWallSecret,
		position = chamberPos + Vector3.new(0, 1.0, -2),
		skinColor = Color3.fromRGB(206, 184, 174),
		torsoColor = Color3.fromRGB(38, 28, 62),
		limbColor = Color3.fromRGB(26, 22, 44),
		accentColor = isl.accentColor,
		eyeColor = isl.accentColor,
		cloakColor = Color3.fromRGB(22, 18, 38),
		hasCrown = isl.index == 20,
		anchored = true,
	})
	npc.Parent = parent
	if npc.PrimaryPart then
		local stationKey = if isl.index == 20
			then "Sea2PreviewChamber"
			elseif isl.index == 5 then "SwordSeller"
			elseif isRelicLore then "SwordSeller"
			else "SwordSeller"
		addPrompt(npc.PrimaryPart, "Speak to Secret Master", isl.fakeWallSecret, stationKey, {
			islandIndex = isl.index,
		})
	end
end

-- =========================================================================
-- 5. DOCKS, PERSISTENT HOME ANCHOR & 6-TIER BOAT DEALER (EVERY ISLAND)
-- =========================================================================
local function addDockAndHomeAnchor(parent: Instance, isl: Islands.IslandDef)
	local dockPos = Islands.getDockPosition(isl)
	local boatPos = Islands.getBoatSpawnPosition(isl)
	local dir = Vector3.new(boatPos.X - dockPos.X, 0, boatPos.Z - dockPos.Z).Unit
	local rightDir = Vector3.new(-dir.Z, 0, dir.X)

	-- Wide wooden pier extending seamlessly from solid island beach out into the water
	local pier = makePart(
		parent,
		"WoodenPier",
		Vector3.new(14, 1.6, 36),
		CFrame.lookAt(dockPos + dir * 4, boatPos),
		Color3.fromRGB(104, 72, 46),
		Enum.Material.WoodPlanks
	)
	CollectionService:AddTag(pier, "PbrHeroTimber")
	pier.CastShadow = true

	-- Pier pilings & dock lanterns
	for _, along in ipairs({ -10, 4, 16 }) do
		for _, side in ipairs({ -6.4, 6.4 }) do
			local postPos = dockPos + dir * along + rightDir * side
			makePart(parent, "PierPiling", Vector3.new(1.4, 12, 1.4), CFrame.new(postPos + Vector3.new(0, -1, 0)), Color3.fromRGB(78, 52, 32), Enum.Material.WoodPlanks)
		end
	end
	addStreetLamp(parent, dockPos - dir * 10 + rightDir * 7, Color3.fromRGB(217, 188, 118))
	addStreetLamp(parent, dockPos - dir * 10 - rightDir * 7, Color3.fromRGB(217, 188, 118))

	-- Persistent Home Point Anchor Crystal (right on solid ground at the pier entrance!)
	local onLandDock = dockPos - dir * 14
	local anchorCrystal = makePart(
		parent,
		"HomePointAnchor",
		Vector3.new(2.6, 7.2, 2.6),
		CFrame.new(onLandDock - rightDir * 8 + Vector3.new(0, 4.2, 0)),
		Color3.fromRGB(98, 232, 255),
		Enum.Material.Neon
	)
	addPrompt(anchorCrystal, "Set Home Point", "Home Anchor (" .. isl.name .. ")", "SetHomePoint", {
		islandId = isl.id,
		islandName = isl.name,
	})

	-- Dockside Boat Dealer NPC (standing on solid dock entrance!)
	local dealer = NpcRigBuilder.buildRig({
		name = "Boat Dealer",
		title = "6-TIER BOATS & SAILING [E]",
		position = onLandDock + rightDir * 8 + Vector3.new(0, 1.0, 0),
		skinColor = Color3.fromRGB(214, 168, 134),
		torsoColor = Color3.fromRGB(28, 72, 118),
		limbColor = Color3.fromRGB(24, 48, 78),
		accentColor = Color3.fromRGB(98, 224, 255),
		eyeColor = Color3.fromRGB(160, 240, 255),
		anchored = true,
	})
	dealer.Parent = parent
	if dealer.PrimaryPart then
		addPrompt(dealer.PrimaryPart, "Open Boat Dealer", "Boats & Chart (" .. isl.name .. ")", "BoatDealer", {
			islandId = isl.id,
		})
	end
end

-- Local fallback boat builder if BoatService is not yet loaded
local function buildFallbackBoat(tier: Islands.BoatTier, spawnCFrame: CFrame): Model
	local boatsFolder = Workspace:FindFirstChild("TarosBoats")
	if not boatsFolder then
		boatsFolder = Instance.new("Folder")
		boatsFolder.Name = "TarosBoats"
		boatsFolder.Parent = Workspace
	end

	local children = boatsFolder:GetChildren()
	if #children >= 14 then
		children[1]:Destroy()
	end

	local boat = Instance.new("Model")
	boat.Name = tier.name

	local hull = Instance.new("Part")
	hull.Name = "Hull"
	hull.Size = Vector3.new(math.max(7, tier.hullLength * 0.34), 2.2, tier.hullLength)
	PbrPalette.applySurface(hull, "TarosAgedTimber", tier.hullColor)
	hull.CFrame = spawnCFrame
	hull.Parent = boat

	local seat = Instance.new("VehicleSeat")
	seat.Name = "HelmSeat"
	seat.Size = Vector3.new(2.2, 1, 2.2)
	PbrPalette.applySurface(seat, "TarosLeatherWrap", Color3.fromRGB(58, 42, 32))
	seat.CFrame = hull.CFrame * CFrame.new(0, 1.6, 2)
	seat.MaxSpeed = tier.speed
	seat.Torque = 0
	seat.TurnSpeed = 0
	seat.Parent = boat
	local sw = Instance.new("WeldConstraint")
	sw.Part0 = hull
	sw.Part1 = seat
	sw.Parent = seat

	local mast = Instance.new("Part")
	mast.Size = Vector3.new(0.8, tier.hullLength * 0.72, 0.8)
	PbrPalette.applySurface(mast, "TarosAgedTimber", Color3.fromRGB(92, 60, 34))
	mast.CFrame = hull.CFrame * CFrame.new(0, tier.hullLength * 0.36 + 1, -1.5)
	mast.Parent = boat
	local mw = Instance.new("WeldConstraint")
	mw.Part0 = hull
	mw.Part1 = mast
	mw.Parent = mast

	local sail = Instance.new("Part")
	sail.Size = Vector3.new(tier.hullLength * 0.56, tier.hullLength * 0.48, 0.35)
	PbrPalette.applySurface(sail, "TarosSailCanvas", tier.sailColor)
	sail.CFrame = hull.CFrame * CFrame.new(0, tier.hullLength * 0.42 + 1, -2.0)
	sail.Parent = boat
	local saw = Instance.new("WeldConstraint")
	saw.Part0 = hull
	saw.Part1 = sail
	saw.Parent = sail

	local att = Instance.new("Attachment")
	att.Parent = hull
	local alignOrient = Instance.new("AlignOrientation")
	alignOrient.Mode = Enum.OrientationAlignmentMode.OneAttachment
	alignOrient.Attachment0 = att
	alignOrient.MaxTorque = 1e6
	alignOrient.Responsiveness = 14
	alignOrient.Parent = hull

	local yaw = 0
	task.spawn(function()
		while boat.Parent and hull.Parent and seat.Parent do
			task.wait(0.05)
			if seat.Occupant then
				yaw -= seat.SteerFloat * 0.055
				alignOrient.CFrame = CFrame.Angles(0, yaw, 0)
				local fwd = hull.CFrame.LookVector
				local spd = seat.ThrottleFloat * tier.speed
				hull.AssemblyLinearVelocity = Vector3.new(fwd.X * spd, (Islands.OCEAN_Y + 1.4 - hull.Position.Y) * 6, fwd.Z * spd)
			else
				alignOrient.CFrame = CFrame.Angles(0, yaw, 0)
				hull.AssemblyLinearVelocity = Vector3.new(hull.AssemblyLinearVelocity.X * 0.88, (Islands.OCEAN_Y + 1.4 - hull.Position.Y) * 6, hull.AssemblyLinearVelocity.Z * 0.88)
			end
		end
	end)

	boat.PrimaryPart = hull
	boat.Parent = boatsFolder
	return boat
end

-- Spawn a drivable boat from the 6-Tier Boat Catalog.
-- Delegates cleanly to BoatService.spawnBoat(tierId, spawnCFrame, owner) with fallback.
-- Also supports legacy (islandId, boatId) calls from existing callers.
function WorldBuilder.spawnBoat(tierIdOrIslandId: string, spawnCFrameOrBoatId: any, owner: Player?): Model?
	local tierId: string
	local spawnCFrame: CFrame
	if typeof(spawnCFrameOrBoatId) == "CFrame" then
		tierId = tierIdOrIslandId
		spawnCFrame = spawnCFrameOrBoatId
	else
		local isl = Islands.getById(tierIdOrIslandId)
		if not isl then
			return nil
		end
		tierId = tostring(spawnCFrameOrBoatId)
		spawnCFrame = CFrame.new(Islands.getBoatSpawnPosition(isl))
	end

	local boatServiceMod = script.Parent:FindFirstChild("BoatService")
	if boatServiceMod then
		local ok, boatService = pcall(require, boatServiceMod)
		if ok and type(boatService) == "table" and type((boatService :: any).spawnBoat) == "function" then
			local spawned = (boatService :: any).spawnBoat(tierId, spawnCFrame, owner)
			if spawned then
				return spawned
			end
		end
	end

	local tier = Islands.getBoatTier(tierId)
	return buildFallbackBoat(tier, spawnCFrame)
end

-- =========================================================================
-- 6. #0 SANCTUARY OF THE TAROT — GRAND MARBLE TEMPLE HUB
-- =========================================================================
local function populateSanctuaryHub(hubFolder: Instance, isl: Islands.IslandDef)
	local groundY = 2.3
	-- Grand Circular Marble Temple Floor & 8 Fluted Pillars + Brushed Brass Dome
	local floor = makePart(hubFolder, "SanctuaryPlaza", Vector3.new(1.2, 110, 110), CFrame.new(isl.center + Vector3.new(0, groundY + 0.3, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(212, 206, 194), Enum.Material.Marble)
	floor.Shape = Enum.PartType.Cylinder
	CollectionService:AddTag(floor, "PbrHeroStone")

	for p = 1, 8 do
		local ang = (p / 8) * math.pi * 2
		local pPos = isl.center + Vector3.new(math.cos(ang) * 44, groundY, math.sin(ang) * 44)
		local col = makePart(hubFolder, "TemplePillar_" .. tostring(p), Vector3.new(24, 4.2, 4.2), CFrame.new(pPos + Vector3.new(0, 12, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(212, 206, 194), Enum.Material.Marble)
		col.Shape = Enum.PartType.Cylinder
		local cap = makePart(hubFolder, "PillarCap_" .. tostring(p), Vector3.new(5.6, 2.2, 5.6), CFrame.new(pPos + Vector3.new(0, 24.5, 0)), Color3.fromRGB(194, 152, 62), Enum.Material.Metal)
		PbrPalette.applySurface(cap, "TarosBrushedBrass")
		addStreetLamp(hubFolder, isl.center + Vector3.new(math.cos(ang) * 58, groundY, math.sin(ang) * 58), Color3.fromRGB(217, 188, 118))
	end

	-- Ornate Brushed Brass Crown Ring overhead
	local ring = makePart(hubFolder, "TempleCrown", Vector3.new(3.5, 92, 92), CFrame.new(isl.center + Vector3.new(0, groundY + 26.5, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(194, 152, 62), Enum.Material.Metal)
	PbrPalette.applySurface(ring, "TarosBrushedBrass")
	CollectionService:AddTag(ring, "PbrHeroMetal")
	ring.Shape = Enum.PartType.Cylinder

	-- Lush Sanctuary Gardens (12 Trees around the outer ring)
	for t = 1, 12 do
		local ang = (t / 12) * math.pi * 2 + 0.15
		local tPos = isl.center + Vector3.new(math.cos(ang) * 86, groundY, math.sin(ang) * 86)
		addScenicTree(hubFolder, tPos, Color3.fromRGB(62, 138, 86), 1.15, 0)
	end
	addBiomeFloraProps(hubFolder, isl, groundY, isl.center)

	-- Hub NPCs inside styled Market Kiosks around the center (Pathway/Potion NPCs strictly live on #2 Gull-Cry Lighthouse!)
	local npcSpecs = {
		{ name = "Fruit Gacha Dealer", title = "RANDOM DEVIL FRUIT (V|)", pos = Vector3.new(-28, groundY, -18), station = "FruitGacha", col = Color3.fromRGB(172, 98, 214) },
		{ name = "Grand Chronicler Forsythe", title = "FIRST-SEA HUB QUESTS [E]", pos = Vector3.new(28, groundY, -18), station = "QuestGiver", col = Color3.fromRGB(216, 184, 108) },
		{ name = "Devil Fruit Trader", title = "STOCK (V|) & PERM ROBUX", pos = Vector3.new(-28, groundY, 22), station = "FruitTrader", col = Color3.fromRGB(212, 174, 58) },
		{ name = "Stat Refund Mystic", title = "REFUND STATS (2,500 TAROTS)", pos = Vector3.new(28, groundY, 22), station = "StatRefund", col = Color3.fromRGB(212, 118, 48) },
		{ name = "Safe-Zone Trading Table", title = "TRADE FRUITS & CATALYSTS", pos = Vector3.new(0, groundY, 32), station = "TradingTable", col = Color3.fromRGB(78, 186, 122) },
		{ name = "Title Specialist", title = "EQUIP TITLES (156) [E]", pos = Vector3.new(0, groundY, -32), station = "TitleSpecialist", col = Color3.fromRGB(212, 182, 88) },
		{ name = "Combat Style Master", title = "SWAP OWNED STYLES [E]", pos = Vector3.new(-36, groundY, 2), station = "CombatStyleTrainer", col = Color3.fromRGB(217, 128, 62) },
		{ name = "Lineage Herald & Artifact Curator", title = "RACES (150 𝕋) & SEALED ARTIFACTS [E]", pos = Vector3.new(36, groundY, 2), station = "RaceAndArtifacts", col = Color3.fromRGB(168, 128, 212) },
		{ name = "Aura Contract & Order Broker", title = "SECRET ORDERS & BOUNTIES [E]", pos = Vector3.new(-16, groundY, -34), station = "SecretOrder", col = Color3.fromRGB(196, 76, 86) },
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
		if rig.PrimaryPart then
			addPrompt(rig.PrimaryPart, "Interact", spec.name, spec.station, { islandIndex = 0 })
		end
	end

	-- #0 Sanctuary Indestructible DPS Training Dummy (Checkpoint 5C)
	do
		local socMod = script.Parent:FindFirstChild("SocialCodexService")
		if socMod then
			local ok, socSvc = pcall(require, socMod)
			if ok and socSvc and type((socSvc :: any).spawnTrainingDummy) == "function" then
				(socSvc :: any).spawnTrainingDummy(hubFolder, isl.center + Vector3.new(18, groundY, -34))
			end
		end
	end

	-- Top-Aura Leaderboard Statue Plinth in Center
	local statueBase = makePart(hubFolder, "TopAuraPlinth", Vector3.new(16, 4.5, 16), CFrame.new(isl.center + Vector3.new(0, groundY + 2.25, 0)), Color3.fromRGB(204, 168, 66), Enum.Material.Marble)
	statueBase.CastShadow = true
	local statue = NpcRigBuilder.buildRig({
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
	})
	statue.Parent = hubFolder
end

-- =========================================================================
-- 7. VAULTED TIMED PHENOMENA (#21..#26) IN ServerStorage.VaultedPhenomena
-- =========================================================================
local function buildVaultedPhenomena()
	local vault = ServerStorage:FindFirstChild("VaultedPhenomena") :: Folder?
	if vault then
		vault:Destroy()
	end
	vault = Instance.new("Folder")
	vault.Name = "VaultedPhenomena"
	vault.Parent = ServerStorage

	for _, ph in ipairs(Islands.PHENOMENA) do
		local model = Instance.new("Model")
		model.Name = "Phenomenon_" .. ph.id
		sculptOrganicLobe(model, ph.center, ph.radius, ph.index * 17, Color3.fromRGB(58, 52, 72), Color3.fromRGB(42, 38, 52), Enum.Material.Basalt)

		if ph.index == 23 then
			-- #23 Boiling Salt-Flats: salt crust disc + rising steam/mirage pillars + vent glows
			local saltCrust = makePart(model, "SaltCrustFloor", Vector3.new(2.2, ph.radius * 1.45, ph.radius * 1.45), CFrame.new(ph.center + Vector3.new(0, 1.8, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(238, 232, 218), Enum.Material.Limestone)
			saltCrust.Shape = Enum.PartType.Cylinder
			for v = 1, 5 do
				local ang = (v / 5) * math.pi * 2 + 0.25
				local dist = ph.radius * (0.28 + (v % 2) * 0.18)
				local ventPos = ph.center + Vector3.new(math.cos(ang) * dist, 2.5, math.sin(ang) * dist)
				makePart(model, "SteamVentBase_" .. tostring(v), Vector3.new(7, 2.6, 7), CFrame.new(ventPos), Color3.fromRGB(217, 158, 86), Enum.Material.Neon)
				local pillar = makePart(model, "SteamMiragePillar_" .. tostring(v), Vector3.new(5.5, 58 + (v % 3) * 16, 5.5), CFrame.new(ventPos + Vector3.new(0, 32, 0)), Color3.fromRGB(204, 212, 217), Enum.Material.Ice)
				pillar.Transparency = 0.58
				pillar.CanCollide = false
				pillar.CastShadow = false
			end
		elseif ph.index == 24 then
			-- #24 Leviathan Carcass: giant pale curved ribcage arches + floating crimson orbs
			for rIdx = 1, 5 do
				local zOff = (rIdx - 3) * 26
				local archH = 56 - math.abs(rIdx - 3) * 8
				local spanX = 36 - math.abs(rIdx - 3) * 4
				for _, side in ipairs({ -1, 1 }) do
					local ribPos = ph.center + Vector3.new(side * spanX, archH * 0.5, zOff)
					local rib = makePart(model, "LeviathanRib_" .. tostring(rIdx) .. "_" .. tostring(side), Vector3.new(5.5, archH, 6.5), CFrame.new(ribPos) * CFrame.Angles(0, 0, side * math.rad(28)), Color3.fromRGB(210, 200, 184), Enum.Material.Limestone)
					rib.CastShadow = false
				end
				local orb = makePart(model, "BloodOrb_" .. tostring(rIdx), Vector3.new(7.5, 7.5, 7.5), CFrame.new(ph.center + Vector3.new((rIdx % 2 - 0.5) * 16, 22 + (rIdx % 3) * 8, zOff)), Color3.fromRGB(204, 48, 76), Enum.Material.Neon)
				orb.Shape = Enum.PartType.Ball
				orb.Transparency = 0.15
				orb.CanCollide = false
				orb.CastShadow = false
			end
		elseif ph.index == 25 then
			-- #25 Aurora Borealis Ice-Ribbon: ascending corkscrew prismatic ice ribbon ramp
			local ribbonColors = {
				Color3.fromRGB(84, 248, 212),
				Color3.fromRGB(108, 196, 255),
				Color3.fromRGB(178, 128, 255),
			}
			local segments = 14
			local prevPos: Vector3? = nil
			for sIdx = 1, segments do
				local frac = (sIdx - 1) / (segments - 1)
				local ang = frac * math.pi * 2.4
				local rad = ph.radius * 0.56 * (1 - frac * 0.35)
				local curPos = ph.center + Vector3.new(math.cos(ang) * rad, 6 + frac * 110, math.sin(ang) * rad)
				if prevPos then
					local mid = (prevPos + curPos) * 0.5
					local len = (curPos - prevPos).Magnitude
					local seg = makePart(model, "AuroraIceRibbon_" .. tostring(sIdx), Vector3.new(12, 1.4, len + 2.5), CFrame.lookAt(mid, curPos), ribbonColors[((sIdx - 1) % #ribbonColors) + 1], Enum.Material.Ice)
					seg.Transparency = 0.22
					seg.CastShadow = false
				end
				prevPos = curPos
			end
		elseif ph.index == 26 then
			-- #26 Grand Clock of Chronos: towering multi-tier rising golden clocktower (~1,080 studs silhouette)
			local c = ph.center
			local goldDark = Color3.fromRGB(168, 128, 36)
			local goldBright = Color3.fromRGB(224, 184, 62)
			local bronze = Color3.fromRGB(112, 82, 34)
			local dialGlow = Color3.fromRGB(255, 236, 158)

			-- Stepped plinth base (0..60)
			makePart(model, "ClockPlinthLower", Vector3.new(112, 28, 112), CFrame.new(c + Vector3.new(0, 14, 0)), bronze, Enum.Material.Cobblestone)
			makePart(model, "ClockPlinthUpper", Vector3.new(90, 32, 90), CFrame.new(c + Vector3.new(0, 44, 0)), goldDark, Enum.Material.Metal)

			-- Lower & Mid Clocktower Shafts (60..640)
			makePart(model, "ClockShaftLower", Vector3.new(72, 260, 72), CFrame.new(c + Vector3.new(0, 190, 0)), goldBright, Enum.Material.Metal)
			local band1 = makePart(model, "ClockBand1", Vector3.new(84, 14, 84), CFrame.new(c + Vector3.new(0, 320, 0)), bronze, Enum.Material.Metal)
			band1.CastShadow = false
			local shaftMid = makePart(model, "ClockShaftMid", Vector3.new(60, 300, 60), CFrame.new(c + Vector3.new(0, 470, 0)), goldDark, Enum.Material.Metal)
			shaftMid.CastShadow = false

			-- 4 Corner Buttresses framing the rising shaft
			for _, sx in ipairs({ -1, 1 }) do
				for _, sz in ipairs({ -1, 1 }) do
					local buttress = makePart(
						model,
						"ClockButtress",
						Vector3.new(14, 520, 14),
						CFrame.new(c + Vector3.new(sx * 36, 300, sz * 36)),
						bronze,
						Enum.Material.Metal
					)
					buttress.CastShadow = false
				end
			end

			-- Ornate Clockface Housing & 4 Glowing Dials (620..730)
			local housing = makePart(model, "ClockDialHousing", Vector3.new(82, 110, 82), CFrame.new(c + Vector3.new(0, 675, 0)), goldBright, Enum.Material.Metal)
			PbrPalette.applySurface(housing, "TarosBrushedBrass", goldBright)
			CollectionService:AddTag(housing, "PbrHeroMetal")
			housing.CastShadow = false
			local faceDirs = {
				CFrame.new(0, 675, -42),
				CFrame.new(0, 675, 42) * CFrame.Angles(0, math.pi, 0),
				CFrame.new(42, 675, 0) * CFrame.Angles(0, -math.pi / 2, 0),
				CFrame.new(-42, 675, 0) * CFrame.Angles(0, math.pi / 2, 0),
			}
			for fIdx, relCF in ipairs(faceDirs) do
				local faceBaseCF = CFrame.new(c) * relCF
				local dial = makePart(
					model,
					"ClockDial_" .. tostring(fIdx),
					Vector3.new(54, 54, 2.2),
					faceBaseCF,
					dialGlow,
					Enum.Material.SmoothPlastic
				)
				dial.Reflectance = 0.14
				dial.CanCollide = false
				dial.CastShadow = false
				local hourHand = makePart(
					model,
					"ClockHourHand_" .. tostring(fIdx),
					Vector3.new(3.5, 22, 1.4),
					faceBaseCF * CFrame.new(0, 7, -1.6) * CFrame.Angles(0, 0, math.rad(-25)),
					Color3.fromRGB(28, 22, 18),
					Enum.Material.Metal
				)
				hourHand.CanCollide = false
				hourHand.CastShadow = false
				local minHand = makePart(
					model,
					"ClockMinHand_" .. tostring(fIdx),
					Vector3.new(2.2, 30, 1.4),
					faceBaseCF * CFrame.new(6, 8, -1.8) * CFrame.Angles(0, 0, math.rad(35)),
					Color3.fromRGB(28, 22, 18),
					Enum.Material.Metal
				)
				minHand.CanCollide = false
				minHand.CastShadow = false
			end

			-- Upper Belfry Tier, Spire & Needle Pinnacle (730..1,085 studs)
			local belfry = makePart(model, "ClockBelfry", Vector3.new(52, 120, 52), CFrame.new(c + Vector3.new(0, 790, 0)), bronze, Enum.Material.Metal)
			belfry.CastShadow = false
			local spireBase = makePart(model, "ClockSpireTier", Vector3.new(34, 110, 34), CFrame.new(c + Vector3.new(0, 905, 0)), goldBright, Enum.Material.Metal)
			spireBase.CastShadow = false
			local needle = makePart(model, "ClockNeedlePinnacle", Vector3.new(12, 120, 12), CFrame.new(c + Vector3.new(0, 1020, 0)), goldBright, Enum.Material.Metal)
			needle.CanCollide = false
			needle.CastShadow = false
			local crownOrb = makePart(model, "ClockChronosOrb", Vector3.new(22, 22, 22), CFrame.new(c + Vector3.new(0, 1085, 0)), dialGlow, Enum.Material.Neon)
			crownOrb.Shape = Enum.PartType.Ball
			crownOrb.CanCollide = false
			crownOrb.CastShadow = false
		end

		local stationKey = if ph.index == 22
			then "PathwayEraser"
			elseif ph.index == 24 then "FruitEraser"
			elseif ph.index == 21 then "BlackMarket"
			else "PhenomenonVault"

		local npc = NpcRigBuilder.buildRig({
			name = ph.specialNpc or ph.name,
			title = "TIMED PHENOMENON [E]",
			position = ph.center + Vector3.new(0, 3, 0),
			scale = 1.25,
			skinColor = Color3.fromRGB(214, 206, 224),
			torsoColor = Color3.fromRGB(34, 24, 48),
			limbColor = Color3.fromRGB(24, 18, 36),
			accentColor = ph.accentColor,
			eyeColor = ph.accentColor,
			hasCrown = true,
			anchored = true,
		})
		npc.Parent = model
		if npc.PrimaryPart then
			addPrompt(npc.PrimaryPart, "Interact", ph.specialNpc or ph.name, stationKey, { phenomenonId = ph.id })
		end

		local phAtlas = QuestGiverAtlas.getByFirstSeaIndex(ph.index)
		if phAtlas then
			local wNpc = NpcRigBuilder.buildRig({
				name = phAtlas.NPCDisplayName,
				title = phAtlas.NPCRoleTitle .. " [E]",
				position = ph.center + Vector3.new(12, 3, 6),
				scale = 1.05,
				skinColor = Color3.fromRGB(214, 192, 168),
				torsoColor = Color3.fromRGB(42, 48, 68),
				limbColor = Color3.fromRGB(32, 36, 52),
				accentColor = ph.accentColor,
				eyeColor = ph.accentColor,
				anchored = true,
			})
			wNpc.Parent = model
			if wNpc.PrimaryPart then
				addPrompt(wNpc.PrimaryPart, "Accept Quest", phAtlas.IslandDisplayName .. " Quests", "QuestGiver", {
					islandIndex = ph.index,
					islandId = phAtlas.IslandId,
				})
			end
		end

		model.Parent = vault
	end
end

-- =========================================================================
-- 8. MASTER WORLD BUILD
-- =========================================================================
function WorldBuilder.build()
	table.clear(WorldBuilder.ISLAND_MOB_SPAWNS)
	table.clear(WorldBuilder.ISLAND_BOSS_SPAWNS)
	table.clear(WorldBuilder.FRUIT_SPAWN_TREES)

	Workspace:SetAttribute("WorldReady", false)
	Workspace:SetAttribute("WorldIslandsBuilt", 0)
	Lighting.FogEnd = 18000

	pcall(function()
		MaterialRegistryService.init()
	end)

	-- Atmosphere & restrained Bloom (Lighting.Technology is configured via default.project.json)
	local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
	if not atmo then
		atmo = Instance.new("Atmosphere")
		atmo.Parent = Lighting
	end
	if atmo then
		atmo.Density = 0.14
		atmo.Offset = 0.2
		atmo.Glare = 0.08
		atmo.Haze = 0.65
	end
	if not Lighting:FindFirstChildOfClass("BloomEffect") then
		local bloom = Instance.new("BloomEffect")
		bloom.Name = "TarosBloom"
		bloom.Intensity = 0.25
		bloom.Threshold = 1.65
		bloom.Size = 18
		bloom.Parent = Lighting
	end

	local old = Workspace:FindFirstChild("TarosWorld")
	if old then
		old:Destroy()
	end

	local baseplate = Workspace:FindFirstChild("Baseplate")
	if baseplate and baseplate:IsA("BasePart") then
		baseplate.Transparency = 1
		baseplate.CanCollide = false
		baseplate.Position = Vector3.new(0, -180, 0)
	end
	local defaultSpawn = Workspace:FindFirstChild("SpawnLocation")
	if defaultSpawn and defaultSpawn:IsA("SpawnLocation") then
		defaultSpawn.Enabled = false
		defaultSpawn.Transparency = 1
		defaultSpawn.CanCollide = false
		defaultSpawn.Position = Vector3.new(0, -180, 0)
	end

	-- TarosWorld MUST be a Model with ModelStreamingMode = Persistent directly under Workspace
	-- so Roblox NEVER streams out any island even if Studio has StreamingEnabled = true!
	local world = Instance.new("Model")
	world.Name = "TarosWorld"
	pcall(function()
		world.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	end)
	world.Parent = Workspace

	-- Clear old smooth terrain before sculpting fresh First Sea beaches & hills
	local terrain = Workspace.Terrain
	pcall(function()
		terrain:Clear()
	end)

	-- Build Island #1 (Starter Spawn) and #0 (Center Hub) FIRST, then #2..#20
	local orderedIslands: { Islands.IslandDef } = {}
	if Islands.LIST[2] then table.insert(orderedIslands, Islands.LIST[2]) end -- #1 Tethered Docks of Tingen
	if Islands.LIST[1] then table.insert(orderedIslands, Islands.LIST[1]) end -- #0 Sanctuary of the Tarot
	for i = 3, #Islands.LIST do
		table.insert(orderedIslands, Islands.LIST[i])
	end

	for buildIdx, isl in ipairs(orderedIslands) do
		_activeIslandLights = 0
		local isFloating = isl.shape == "FloatingArchipelago"
		local plateauGroundY = if isFloating then 20.3 else 2.3
		local r = isl.radius

		local folder = Instance.new("Model")
		folder.Name = string.format("Island_%02d_%s", isl.index, isl.id)
		pcall(function()
			folder.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
		end)
		folder.Parent = world

		-- Shape-aware Smooth Terrain beach base + rolling hills (covers all permanent islands #0..#20 < 26,000 studs)
		if math.abs(isl.center.X) < 26000 and math.abs(isl.center.Z) < 26000 then
			pcall(function()
				local tMat = if isl.index == 14 then Enum.Material.Snow
					elseif isl.index == 7 then Enum.Material.Sand
					elseif isl.index == 13 or isl.index == 19 then Enum.Material.Basalt
					elseif isl.index == 0 or isl.index == 5 or isl.index == 20 then Enum.Material.Limestone
					else Enum.Material.Grass
				local toCenter = Vector3.new(-isl.center.X, 0, -isl.center.Z)
				local dockDir = if toCenter.Magnitude > 1 then toCenter.Unit else Vector3.new(0, 0, -1)
				local backDir = -dockDir
				local rightDir = Vector3.new(-dockDir.Z, 0, dockDir.X)

				local function fillTerrainLobe(pos: Vector3, rad: number)
					terrain:FillCylinder(CFrame.new(pos + Vector3.new(0, -3.5, 0)), 7, rad * 1.04, Enum.Material.Sand)
					terrain:FillCylinder(CFrame.new(pos + Vector3.new(0, -0.5, 0)), 4.5, rad * 0.88, tMat)
				end

				if isl.shape == "FloatingArchipelago" then
					-- Only sculpt a low dock-side sandbar so the central sky plateau visibly floats
					local landingCenter = isl.center + dockDir * (r * 0.56)
					fillTerrainLobe(landingCenter, r * 0.52)
				elseif isl.shape == "CrescentLagoon" then
					local leftLobe = isl.center + backDir * (r * 0.12) - rightDir * (r * 0.50)
					local rearLobe = isl.center + backDir * (r * 0.44)
					local rightLobe = isl.center + backDir * (r * 0.12) + rightDir * (r * 0.50)
					fillTerrainLobe(leftLobe, r * 0.60)
					fillTerrainLobe(rearLobe, r * 0.64)
					fillTerrainLobe(rightLobe, r * 0.60)
					if isl.index == 0 then
						fillTerrainLobe(isl.center + dockDir * (r * 0.34), r * 0.56)
					else
						fillTerrainLobe(isl.center + dockDir * (r * 0.58), r * 0.28)
						local coveCenter = isl.center + dockDir * (r * 0.08)
						terrain:FillCylinder(CFrame.new(coveCenter + Vector3.new(0, 1.0, 0)), 14, r * 0.35, Enum.Material.Air)
					end
					if isl.index > 0 then
						terrain:FillBall(leftLobe + backDir * (r * 0.18) + Vector3.new(0, 6, 0), r * 0.20, Enum.Material.Rock)
						terrain:FillBall(rightLobe + backDir * (r * 0.18) + Vector3.new(0, 6, 0), r * 0.20, Enum.Material.Rock)
					end
				elseif isl.shape == "SplitGorge" then
					local leftHalf = isl.center - rightDir * (r * 0.45)
					local rightHalf = isl.center + rightDir * (r * 0.45)
					fillTerrainLobe(leftHalf, r * 0.62)
					fillTerrainLobe(rightHalf, r * 0.62)
					local chasmCF = CFrame.lookAt(isl.center + Vector3.new(0, 2.0, 0), isl.center + dockDir * 10 + Vector3.new(0, 2.0, 0))
					terrain:FillBlock(chasmCF, Vector3.new(r * 0.24, 18, r * 1.4), Enum.Material.Air)
					if isl.index > 0 then
						terrain:FillBall(leftHalf + backDir * (r * 0.28) + Vector3.new(0, 6, 0), r * 0.20, Enum.Material.Rock)
						terrain:FillBall(rightHalf + backDir * (r * 0.28) + Vector3.new(0, 6, 0), r * 0.20, Enum.Material.Rock)
					end
				elseif isl.shape == "ChainedIslets" then
					fillTerrainLobe(isl.center, r * 0.84)
					fillTerrainLobe(isl.center + rightDir * (r * 0.86) + backDir * (r * 0.24), r * 0.42)
					fillTerrainLobe(isl.center - rightDir * (r * 0.82) - backDir * (r * 0.16), r * 0.38)
					fillTerrainLobe(isl.center + backDir * (r * 0.90) + rightDir * (r * 0.18), r * 0.34)
					if isl.index > 0 then
						terrain:FillBall(isl.center + backDir * (r * 0.46) + rightDir * (r * 0.44) + Vector3.new(0, 6, 0), r * 0.22, Enum.Material.Rock)
						terrain:FillBall(isl.center + backDir * (r * 0.46) - rightDir * (r * 0.44) + Vector3.new(0, 6, 0), r * 0.22, Enum.Material.Rock)
					end
				elseif isl.shape == "JaggedPeninsula" then
					local tiers = {
						{ dist = -0.34, rad = 0.78, y = 1.6 },
						{ dist = -0.02, rad = 0.68, y = 0.9 },
						{ dist = 0.28, rad = 0.58, y = 0.3 },
						{ dist = 0.54, rad = 0.46, y = 0.0 },
					}
					for _, tier in ipairs(tiers) do
						fillTerrainLobe(isl.center + dockDir * (r * tier.dist) + Vector3.new(0, tier.y, 0), r * tier.rad)
					end
					if isl.index > 0 then
						local backTier = isl.center + backDir * (r * 0.36)
						terrain:FillBall(backTier + rightDir * (r * 0.38) + Vector3.new(0, 6, 0), r * 0.22, Enum.Material.Rock)
						terrain:FillBall(backTier - rightDir * (r * 0.38) + Vector3.new(0, 6, 0), r * 0.22, Enum.Material.Rock)
					end
				elseif isl.shape == "RingAtoll" then
					local rimCount = 7
					for i = 1, rimCount do
						local ang = (i / rimCount) * math.pi * 2
						local rimPos = isl.center + Vector3.new(math.cos(ang) * (r * 0.60), 0.6, math.sin(ang) * (r * 0.60))
						fillTerrainLobe(rimPos, r * 0.44)
					end
					terrain:FillCylinder(CFrame.new(isl.center + Vector3.new(0, 1.0, 0)), 14, r * 0.35, Enum.Material.Air)
				else
					fillTerrainLobe(isl.center, r)
					if isl.index > 0 then
						terrain:FillBall(isl.center + backDir * (r * 0.48) + rightDir * (r * 0.48) + Vector3.new(0, 6, 0), r * 0.24, Enum.Material.Rock)
						terrain:FillBall(isl.center + backDir * (r * 0.48) - rightDir * (r * 0.48) + Vector3.new(0, 6, 0), r * 0.24, Enum.Material.Rock)
					end
				end
			end)
		end

		if buildIdx > 2 and buildIdx % 4 == 0 then
			task.wait()
		end

		-- Branch ALL 6 organic IslandShape layouts
		buildIslandShape(folder, isl)

		-- Stepped Terrain Hills, Cliffs, Stairs & Coastal Boulders (anchored atop plateauGroundY)
		addTerrainHillsAndCliffs(folder, isl, plateauGroundY)

		-- Persistent Home Anchor + 6-Tier Boat Dealer on EVERY island (stays at sea-level landing ledge)
		addDockAndHomeAnchor(folder, isl)

		-- Selective caves ONLY on flagged islands (#5, #7, #11, #13, #14, #15, #19)
		if isl.hasCaves then
			addSelectiveCave(folder, isl, plateauGroundY)
		end

		-- Walk-through Fake Walls
		addFakeWallChamber(folder, isl, plateauGroundY)

		-- Island #0 Hub vs Progression Islands #1..#20
		if isl.index == 0 then
			populateSanctuaryHub(folder, isl)
		else
			-- Rich Blox-Fruits-style town buildings, trees, stalls & lamps
			populateIslandTownAndNature(folder, isl, plateauGroundY)

			local toCenter = Vector3.new(-isl.center.X, 0, -isl.center.Z)
			local dockDir = if toCenter.Magnitude > 1 then toCenter.Unit else Vector3.new(0, 0, -1)
			local rightDir = Vector3.new(-dockDir.Z, 0, dockDir.X)
			local plazaDist = if isFloating then r * 0.30 else r * 0.44
			local plazaPos = isl.center + dockDir * plazaDist + Vector3.new(0, plateauGroundY + 0.2, 0)

			-- True Lv 1 Default SpawnLocation on solid town ground of Island #1 Tethered Docks of Tingen!
			if isl.index == 1 then
				local spawnPos = Islands.getHomeSpawnPosition(isl)
				local sp = Instance.new("SpawnLocation")
				sp.Name = "TingenStarterSpawn"
				sp.Size = Vector3.new(14, 1, 14)
				sp.Position = spawnPos - Vector3.new(0, 3.8, 0)
				sp.Anchored = true
				sp.Neutral = true
				sp.Color = Color3.fromRGB(204, 168, 66)
				sp.Material = Enum.Material.Marble
				PbrPalette.applySurface(sp, "TarosMarbleTemple", Color3.fromRGB(204, 168, 66))
				CollectionService:AddTag(sp, "PbrHeroStone")
				sp.Parent = folder
				WorldBuilder.SAFE_PIER_ZONES[1] = { center = spawnPos, radius = 42 }
				-- Victorian Gaslamp Archway framing Sergeant Dunn Smith 18 studs ahead
				local archPos = spawnPos - dockDir * 10
				for _, s in ipairs({ -1, 1 }) do
					makePart(folder, "TingenArchPillar_" .. tostring(s), Vector3.new(1.8, 12, 1.8), CFrame.new(archPos + rightDir * (s * 7.5) + Vector3.new(0, 2.5, 0)), Color3.fromRGB(68, 64, 72), Enum.Material.Metal)
				end
				local archBar = makePart(folder, "TingenArchBeam", Vector3.new(17, 1.6, 2.2), CFrame.lookAt(archPos + Vector3.new(0, 8.8, 0), spawnPos + Vector3.new(0, 8.8, 0)), Color3.fromRGB(194, 152, 62), Enum.Material.Metal)
				PbrPalette.applySurface(archBar, "TarosBrushedBrass")
			end

			-- 1. Atlas-Driven Quest Giver NPC right in the Safe Pier / Town Plaza
			local qAtlas = QuestGiverAtlas.getByFirstSeaIndex(isl.index)
			local qPos = if isl.index == 1
				then (Islands.getHomeSpawnPosition(isl) - dockDir * 18 - Vector3.new(0, 3.8, 0))
				else (plazaPos - rightDir * 12 + dockDir * 1)
			local qNpc = NpcRigBuilder.buildRig({
				name = if qAtlas then qAtlas.NPCDisplayName else string.format("Quest Giver (#%d)", isl.index),
				title = if qAtlas then (qAtlas.NPCRoleTitle .. " [E]") else string.format("LV %d-%d QUESTS [E]", isl.minLevel, isl.maxLevel),
				position = qPos,
				skinColor = Color3.fromRGB(218, 182, 152),
				torsoColor = Color3.fromRGB(48, 62, 92),
				limbColor = Color3.fromRGB(36, 44, 66),
				accentColor = Color3.fromRGB(245, 206, 98),
				eyeColor = Color3.fromRGB(255, 232, 128),
				anchored = true,
			})
			qNpc.Parent = folder
			if qNpc.PrimaryPart then
				addPrompt(qNpc.PrimaryPart, "Accept Quest", string.format("%s Quests (Lv %d-%d)", isl.name, isl.minLevel, isl.maxLevel), "QuestGiver", {
					islandIndex = isl.index,
					islandId = if qAtlas then qAtlas.IslandId else nil,
				})
				-- Golden [!] Scroll Beacon for Sergeant Dunn Smith on Island #1
				if isl.index == 1 then
					local bbEx = Instance.new("BillboardGui")
					bbEx.Name = "OnboardingQuestBeacon"
					bbEx.Size = UDim2.fromOffset(48, 48)
					bbEx.StudsOffset = Vector3.new(0, 4.8, 0)
					bbEx.MaxDistance = 180
					bbEx.Adornee = qNpc.PrimaryPart
					bbEx.Parent = qNpc.PrimaryPart
					local exLbl = Instance.new("TextLabel")
					exLbl.Size = UDim2.fromScale(1, 1)
					exLbl.BackgroundTransparency = 1
					exLbl.Font = Enum.Font.GothamBlack
					exLbl.TextScaled = true
					exLbl.TextColor3 = Color3.fromRGB(255, 212, 72)
					exLbl.TextStrokeTransparency = 1
					exLbl.Text = "[!]"
					exLbl.Parent = bbEx
				end
			end

			-- Spline-attached Moving Shrine for #11 Petrified Titan-Turtle (Pilgrim Prior Shen)
			if isl.index == 11 then
				WorldBuilder.TITAN_TURTLE_SHRINE = {
					model = qNpc,
					origin = qPos,
					rightDir = rightDir,
					dockDir = dockDir,
				}
			end

			-- Mirrored Lower & Upper Waterfall Lock Pilot on #16 Shattered Sky-Trench (Astrolabe Pilot Caelum)
			if isl.index == 16 and qAtlas then
				local upperPos = plazaPos - dockDir * 28 + Vector3.new(0, 18, 0)
				local upperPad = makePart(folder, "UpperWaterfallLockDeck", Vector3.new(18, 1.5, 18), CFrame.new(upperPos - Vector3.new(0, 1.0, 0)), Color3.fromRGB(64, 54, 96), Enum.Material.Slate)
				PbrPalette.applySurface(upperPad, "TarosWeatheredSlate")
				local qUpper = NpcRigBuilder.buildRig({
					name = qAtlas.NPCDisplayName .. " (Upper Lock)",
					title = "UPPER LOCK PILOT [E]",
					position = upperPos,
					skinColor = Color3.fromRGB(218, 182, 152),
					torsoColor = Color3.fromRGB(48, 62, 92),
					limbColor = Color3.fromRGB(36, 44, 66),
					accentColor = Color3.fromRGB(42, 202, 180),
					eyeColor = Color3.fromRGB(42, 202, 180),
					anchored = true,
				})
				qUpper.Parent = folder
				if qUpper.PrimaryPart then
					addPrompt(qUpper.PrimaryPart, "Accept Quest", "Upper Waterfall Lock Quests", "QuestGiver", {
						islandIndex = 16,
						islandId = qAtlas.IslandId,
					})
				end
			end

			-- 2. Open Sword & Weapon Trader NPC (sells Swords + 100 V| Tingen Harbor Grapple on #1!)
			local wNpc = NpcRigBuilder.buildRig({
				name = if isl.index == 1 then "Tingen Arms & Grapple Dealer" else "Sword & Arms Trader",
				title = if isl.index == 1 then "SWORDS & 100 V| GRAPPLE [E]" else "ISLAND WEAPONS [E]",
				position = plazaPos + rightDir * 12 + dockDir * 1,
				skinColor = Color3.fromRGB(206, 164, 134),
				torsoColor = Color3.fromRGB(92, 42, 42),
				limbColor = Color3.fromRGB(58, 34, 34),
				accentColor = isl.accentColor,
				eyeColor = Color3.fromRGB(255, 212, 112),
				weaponColor = Color3.fromRGB(212, 220, 235),
				anchored = true,
			})
			wNpc.Parent = folder
			if wNpc.PrimaryPart then
				addPrompt(wNpc.PrimaryPart, "Open Weapon Shop", "Sword & Grapple Trader", "SwordSeller", {
					islandIndex = isl.index,
				})
			end

			-- 2b. Consolidated First-Sea Pathway & Apothecary Sanctum on #2 Gull-Cry Lighthouse
			if isl.index == 2 then
				local sanctumPos = plazaPos - dockDir * 24 + rightDir * 4
				WorldBuilder.SAFE_PIER_ZONES[2] = { center = sanctumPos, radius = 46 }

				-- Lighthouse Tower Shell & Brass Lantern Crown
				local towerBase = makePart(folder, "GullCrySanctumBase", Vector3.new(28, 22, 28), CFrame.new(sanctumPos + Vector3.new(0, 10, 0)), Color3.fromRGB(178, 172, 158), Enum.Material.Cobblestone)
				PbrPalette.applySurface(towerBase, "TarosCarvedStone")
				towerBase.Transparency = 0.25
				towerBase.CanCollide = false
				local lanternCrown = makePart(folder, "GullCryLanternCrown", Vector3.new(18, 8, 18), CFrame.new(sanctumPos + Vector3.new(0, 28, 0)), Color3.fromRGB(194, 152, 62), Enum.Material.Metal)
				PbrPalette.applySurface(lanternCrown, "TarosBrushedBrass")
				lanternCrown.CanCollide = false
				local beaconCore = makePart(folder, "GullCryBeaconCore", Vector3.new(8, 5, 8), CFrame.new(sanctumPos + Vector3.new(0, 28, 0)), Color3.fromRGB(217, 198, 128), Enum.Material.Neon)
				beaconCore.CanCollide = false
				beaconCore.CastShadow = false

				-- Ground-Floor: Master Apothecary Old Neil + 3-Retort Brass Alembic Cauldron
				local neilPos = sanctumPos + rightDir * -8 + dockDir * 6
				local cauldron = makePart(folder, "AlembicCauldron", Vector3.new(4.2, 3.2, 4.2), CFrame.new(neilPos + dockDir * 4 + Vector3.new(0, 1.4, 0)), Color3.fromRGB(48, 36, 56), Enum.Material.Metal)
				PbrPalette.applySurface(cauldron, "TarosBrushedBrass", Color3.fromRGB(194, 152, 62))
				local neilNpc = NpcRigBuilder.buildRig({
					name = "Master Apothecary Old Neil",
					title = "SEQUENCE POTIONS & 3:1 TRANSMUTE [E]",
					position = neilPos,
					skinColor = Color3.fromRGB(214, 192, 174),
					torsoColor = Color3.fromRGB(54, 42, 36),
					limbColor = Color3.fromRGB(38, 30, 26),
					accentColor = Color3.fromRGB(102, 224, 212),
					eyeColor = Color3.fromRGB(102, 224, 212),
					cloakColor = Color3.fromRGB(44, 34, 28),
					anchored = true,
				})
				neilNpc.Parent = folder
				if neilNpc.PrimaryPart then
					addPrompt(neilNpc.PrimaryPart, "Open Apothecary Cauldron", "Master Apothecary Old Neil", "ApothecaryCauldron", { islandIndex = 2 })
				end

				-- Mid-Tower: Madame Daly, Tarot Pathway Diviner (5,000 V| Initiation / 30,000 V| or 150 T Reroll)
				local dalyPos = sanctumPos + rightDir * 8 + dockDir * 6
				local dalyNpc = NpcRigBuilder.buildRig({
					name = "Madame Daly",
					title = "PATHWAY DIVINER (5,000 V| INIT) [E]",
					position = dalyPos,
					skinColor = Color3.fromRGB(220, 198, 192),
					torsoColor = Color3.fromRGB(48, 28, 68),
					limbColor = Color3.fromRGB(32, 20, 48),
					accentColor = Color3.fromRGB(178, 112, 224),
					eyeColor = Color3.fromRGB(204, 152, 238),
					cloakColor = Color3.fromRGB(28, 18, 42),
					hasCrown = true,
					anchored = true,
				})
				dalyNpc.Parent = folder
				if dalyNpc.PrimaryPart then
					addPrompt(dalyNpc.PrimaryPart, "Awaken / Reroll Pathway", "Madame Daly (5,000 V| Init)", "PathwaySanctum", { islandIndex = 2 })
				end

				-- Upper Stained-Glass Cloister: Council of Six Order Mentors
				for mi, mentor in ipairs(PathwaySanctumConfig.COUNCIL_MENTORS) do
					local ang = ((mi - 1) / 6) * math.pi * 2
					local mPos = sanctumPos + Vector3.new(math.cos(ang) * 14, 0, math.sin(ang) * 14) - dockDir * 10
					local mNpc = NpcRigBuilder.buildRig({
						name = mentor.mentorName,
						title = mentor.title .. " [E]",
						position = mPos,
						skinColor = Color3.fromRGB(210, 192, 178),
						torsoColor = Color3.fromRGB(36, 32, 48),
						limbColor = Color3.fromRGB(26, 22, 36),
						accentColor = mentor.accentColor,
						eyeColor = mentor.accentColor,
						anchored = true,
					})
					mNpc.Parent = folder
					if mNpc.PrimaryPart then
						addPrompt(mNpc.PrimaryPart, "Consult Order Mentor", mentor.mentorName, "OrderMentor", {
							islandIndex = 2,
							mentorFamily = mentor.family,
						})
					end
				end

				-- Exterior Spiral Stair Gallery: Air-Walk (Geppo) Teacher (10,000 V|)
				local geppoPos = sanctumPos + rightDir * 20
				local geppoNpc = NpcRigBuilder.buildRig({
					name = "Air-Walk Footwork Teacher",
					title = "GEPPO AIR-WALK (10,000 V|) [E]",
					position = geppoPos,
					skinColor = Color3.fromRGB(212, 188, 168),
					torsoColor = Color3.fromRGB(34, 62, 72),
					limbColor = Color3.fromRGB(24, 44, 52),
					accentColor = Color3.fromRGB(112, 232, 198),
					eyeColor = Color3.fromRGB(168, 245, 218),
					anchored = true,
				})
				geppoNpc.Parent = folder
				if geppoNpc.PrimaryPart then
					addPrompt(geppoNpc.PrimaryPart, "Learn Air-Walk", "Geppo Footwork Teacher (10,000 V|)", "PathwaySanctum", { islandIndex = 2 })
				end
			end

			-- 3. Second Safe-Zone Title Specialist NPC on #6 Baratie Wreck Galley
			if isl.index == 6 then
				local tsNpc = NpcRigBuilder.buildRig({
					name = "Title Specialist",
					title = "EQUIP TITLES (156) [E]",
					position = plazaPos - dockDir * 14,
					skinColor = Color3.fromRGB(224, 202, 188),
					torsoColor = Color3.fromRGB(36, 32, 56),
					limbColor = Color3.fromRGB(26, 24, 42),
					accentColor = Color3.fromRGB(245, 206, 98),
					eyeColor = Color3.fromRGB(255, 224, 112),
					cloakColor = Color3.fromRGB(24, 20, 44),
					hasCrown = true,
					anchored = true,
				})
				tsNpc.Parent = folder
				if tsNpc.PrimaryPart then
					addPrompt(tsNpc.PrimaryPart, "Equip Titles", "Title Specialist (Baratie Safe Zone)", "TitleSpecialist", { islandIndex = 6 })
				end
			end

			-- 3b. Foundry Master Blacksmith on #3 Ironclad Smog-Foundry (Deterministic Star-Tempering +1..+3)
			if isl.index == 3 then
				local smithNpc = NpcRigBuilder.buildRig({
					name = "Foundry Master Blacksmith",
					title = "STAR-TEMPER WEAPONS (+1..+3) [E]",
					position = plazaPos - dockDir * 14,
					skinColor = Color3.fromRGB(192, 152, 126),
					torsoColor = Color3.fromRGB(68, 42, 34),
					limbColor = Color3.fromRGB(48, 36, 32),
					accentColor = Color3.fromRGB(238, 138, 52),
					eyeColor = Color3.fromRGB(255, 198, 92),
					weaponColor = Color3.fromRGB(196, 146, 56),
					anchored = true,
				})
				smithNpc.Parent = folder
				if smithNpc.PrimaryPart then
					addPrompt(smithNpc.PrimaryPart, "Star-Temper Weapons", "Foundry Master Blacksmith (#3)", "BlacksmithForge", { islandIndex = 3 })
				end
			end

			-- 3c. First-Sea Tier-1 Combat Style Trainer NPCs (Verits V| ONLY on #2, #4, #6, #9, #13, #17)
			local styleTrainer = CombatStyleRegistry.getByTrainerIsland(isl.index)
			if styleTrainer then
				local trNpc = NpcRigBuilder.buildRig({
					name = styleTrainer.name .. " Trainer",
					title = string.format("COMBAT STYLE (%d V|) [E]", styleTrainer.veritPrice),
					position = plazaPos + rightDir * 22 - dockDir * 6,
					skinColor = Color3.fromRGB(214, 178, 148),
					torsoColor = Color3.fromRGB(38, 34, 48),
					limbColor = Color3.fromRGB(28, 24, 36),
					accentColor = styleTrainer.accentColor,
					eyeColor = styleTrainer.color,
					anchored = true,
				})
				trNpc.Parent = folder
				if trNpc.PrimaryPart then
					addPrompt(trNpc.PrimaryPart, "Learn Combat Style", styleTrainer.name, "CombatStyleTrainer", {
						islandIndex = isl.index,
						styleId = styleTrainer.id,
					})
				end
				addStreetLamp(folder, plazaPos + rightDir * 22 - dockDir * 10, styleTrainer.accentColor)
			end

			-- 4. Second-Sea Astral Ferryman Gate & Locked Awakening / Race V2 Preview Monolith on #20 Sefirah Astral Throne
			if isl.index == 20 then
				local gatePos = plazaPos - dockDir * 18 - rightDir * 16
				local gateBase = makePart(folder, "Sea2AstralGateBase", Vector3.new(18, 2.0, 8), CFrame.lookAt(gatePos, gatePos + dockDir), Color3.fromRGB(198, 192, 180), Enum.Material.Marble)
				PbrPalette.applySurface(gateBase, "TarosMarbleTemple", Color3.fromRGB(198, 192, 180))
				CollectionService:AddTag(gateBase, "PbrHeroStone")
				for _, side in ipairs({ -1, 1 }) do
					local pilPos = gatePos + rightDir * (side * 6.5) + Vector3.new(0, 8.5, 0)
					local pillar = makePart(folder, "Sea2GatePillar_" .. tostring(side), Vector3.new(2.6, 15, 2.6), CFrame.lookAt(pilPos, pilPos + dockDir), Color3.fromRGB(198, 192, 180), Enum.Material.Marble)
					PbrPalette.applySurface(pillar, "TarosMarbleTemple", Color3.fromRGB(198, 192, 180))
				end
				local arch = makePart(folder, "Sea2GateArch", Vector3.new(16, 2.8, 3.2), CFrame.lookAt(gatePos + Vector3.new(0, 16.5, 0), gatePos + Vector3.new(0, 16.5, 0) + dockDir), Color3.fromRGB(194, 152, 62), Enum.Material.Metal)
				PbrPalette.applySurface(arch, "TarosBrushedBrass", Color3.fromRGB(194, 152, 62))
				CollectionService:AddTag(arch, "PbrHeroMetal")
				local veil = makePart(folder, "Sea2GatePortalVeil", Vector3.new(10.5, 13.5, 0.4), CFrame.lookAt(gatePos + Vector3.new(0, 8.5, 0), gatePos + Vector3.new(0, 8.5, 0) + dockDir), Color3.fromRGB(98, 186, 214), Enum.Material.Ice)
				veil.Transparency = 0.42
				veil.CanCollide = false
				veil.CastShadow = false

				local ferryman = NpcRigBuilder.buildRig({
					name = "Astral Ferryman",
					title = "SECOND SEA GATE (LV 1,850 + SEQ 7) [E]",
					position = gatePos + dockDir * 5.2,
					skinColor = Color3.fromRGB(198, 192, 206),
					torsoColor = Color3.fromRGB(28, 32, 58),
					limbColor = Color3.fromRGB(22, 24, 42),
					accentColor = Color3.fromRGB(102, 208, 216),
					eyeColor = Color3.fromRGB(168, 214, 216),
					cloakColor = Color3.fromRGB(20, 22, 44),
					hasCrown = true,
					anchored = true,
				})
				ferryman.Parent = folder
				if ferryman.PrimaryPart then
					addPrompt(ferryman.PrimaryPart, "Inspect Sea 2 Gate", "Astral Ferryman (Place 2)", "Sea2FerrymanGate", { islandIndex = 20 })
				end

				local monoPos = plazaPos - dockDir * 18 + rightDir * 16
				local plinth = makePart(folder, "Sea2PreviewPlinth", Vector3.new(9, 2.2, 9), CFrame.new(monoPos + Vector3.new(0, 1.1, 0)), Color3.fromRGB(68, 62, 86), Enum.Material.Slate)
				PbrPalette.applySurface(plinth, "TarosMarbleTemple", Color3.fromRGB(132, 124, 148))
				local monolith = makePart(folder, "Sea2PreviewMonolith", Vector3.new(4.2, 11.5, 2.2), CFrame.lookAt(monoPos + Vector3.new(0, 7.6, 0), monoPos + Vector3.new(0, 7.6, 0) + dockDir), Color3.fromRGB(162, 112, 208), Enum.Material.Glass)
				PbrPalette.applySurface(monolith, "TarosBrushedBrass", Color3.fromRGB(162, 112, 208))
				monolith.Transparency = 0.22
				local crest = makePart(folder, "Sea2PreviewCrest", Vector3.new(5.2, 1.4, 2.8), CFrame.lookAt(monoPos + Vector3.new(0, 13.8, 0), monoPos + Vector3.new(0, 13.8, 0) + dockDir), Color3.fromRGB(194, 152, 62), Enum.Material.Metal)
				PbrPalette.applySurface(crest, "TarosBrushedBrass", Color3.fromRGB(194, 152, 62))
				addPrompt(monolith, "View Previews", "Awakening & Race V2 Preview Chamber", "Sea2PreviewChamber", { islandIndex = 20 })
			end

			-- 6 Hostile Humanoid Mob Spawn Points + Elevated Boss Arena Spawn (cleanly atop plateauGroundY)
			local backDir = -dockDir
			local mobY = plateauGroundY + 0.7
			local bossRidgeDist = if isFloating then r * 0.34 else r * 0.42
			WorldBuilder.ISLAND_MOB_SPAWNS[isl.index] = {
				isl.center + rightDir * 24 + Vector3.new(0, mobY, 0),
				isl.center - rightDir * 24 + Vector3.new(0, mobY, 0),
				isl.center + backDir * 14 + rightDir * 16 + Vector3.new(0, mobY, 0),
				isl.center + backDir * 14 - rightDir * 16 + Vector3.new(0, mobY, 0),
				isl.center + dockDir * 10 + rightDir * 32 + Vector3.new(0, mobY, 0),
				isl.center + dockDir * 10 - rightDir * 32 + Vector3.new(0, mobY, 0),
			}
			-- Boss stands proudly atop the elevated Boss Ridge Terrace (plateauGroundY + 10.2)
			WorldBuilder.ISLAND_BOSS_SPAWNS[isl.index] = isl.center + backDir * bossRidgeDist + Vector3.new(0, plateauGroundY + 10.2, 0)
		end

		-- Floating Island Sky-Sign Beacon + Structural Matte Horizon Pillar (RGB <= 217, non-Neon)
		local beaconAccent = PbrPalette.clampAlbedo(isl.accentColor)
		local pillarHeight = 68
		local pillarPos = isl.center + Vector3.new(0, plateauGroundY + pillarHeight * 0.5, 0)
		if isl.index == 0 then
			pillarPos = isl.center + Vector3.new(0, plateauGroundY + pillarHeight * 0.5, -52)
		end
		local pillar = makePart(
			folder,
			"SkyBeaconPillar",
			Vector3.new(4.2, pillarHeight, 4.2),
			CFrame.new(pillarPos),
			beaconAccent,
			Enum.Material.Marble
		)
		PbrPalette.applySurface(pillar, "TarosMarbleTemple", beaconAccent)
		pillar.CanCollide = false
		pillar.CastShadow = false

		local beacon = makePart(
			folder,
			"SkyBeacon",
			Vector3.new(1, 1, 1),
			CFrame.new(pillarPos + Vector3.new(0, pillarHeight * 0.5 + 4, 0)),
			beaconAccent,
			Enum.Material.SmoothPlastic
		)
		beacon.Transparency = 1
		beacon.CanCollide = false
		local bb = Instance.new("BillboardGui")
		bb.Name = "SkyBeaconGui"
		bb.Size = UDim2.fromOffset(320, 56)
		bb.MaxDistance = 4500
		bb.Adornee = beacon
		bb.Parent = beacon

		local plate = Instance.new("Frame")
		plate.Name = "BeaconPlate"
		plate.Size = UDim2.fromScale(1, 1)
		plate.BackgroundColor3 = Color3.fromRGB(14, 16, 24)
		plate.BackgroundTransparency = 0.35
		plate.BorderSizePixel = 0
		plate.Parent = bb

		local plateCorner = Instance.new("UICorner")
		plateCorner.CornerRadius = UDim.new(0, 8)
		plateCorner.Parent = plate

		local platePad = Instance.new("UIPadding")
		platePad.PaddingLeft = UDim.new(0, 10)
		platePad.PaddingRight = UDim.new(0, 10)
		platePad.PaddingTop = UDim.new(0, 4)
		platePad.PaddingBottom = UDim.new(0, 4)
		platePad.Parent = plate

		local plateStroke = Instance.new("UIStroke")
		plateStroke.Color = beaconAccent
		plateStroke.Thickness = 1.2
		plateStroke.Transparency = 0.25
		plateStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		plateStroke.Parent = plate

		local lbl = Instance.new("TextLabel")
		lbl.Name = "TitleLabel"
		lbl.Size = UDim2.fromScale(1, 0.58)
		lbl.BackgroundTransparency = 1
		lbl.Font = Enum.Font.GothamBlack
		lbl.TextScaled = true
		lbl.TextColor3 = beaconAccent
		lbl.TextStrokeTransparency = 1
		lbl.Text = string.format("#%d %s", isl.index, isl.name)
		lbl.Parent = plate

		local sub = Instance.new("TextLabel")
		sub.Name = "SubLabel"
		sub.Position = UDim2.fromScale(0, 0.58)
		sub.Size = UDim2.fromScale(1, 0.42)
		sub.BackgroundTransparency = 1
		sub.Font = Enum.Font.GothamBold
		sub.TextScaled = true
		sub.TextColor3 = Color3.fromRGB(212, 214, 217)
		sub.TextStrokeTransparency = 1
		sub.Text = if isl.index == 0 then "PEACEFUL CENTER SAFE HUB" else string.format("Lv %d - %d · Boss: %s", isl.minLevel, isl.maxLevel, isl.bossName or "Guardian")
		sub.Parent = plate

		Workspace:SetAttribute("WorldIslandsBuilt", buildIdx)
	end

	-- Build 6 Vaulted Phenomena in ServerStorage.VaultedPhenomena
	buildVaultedPhenomena()
	Workspace:SetAttribute("WorldReady", true)
end

return WorldBuilder
