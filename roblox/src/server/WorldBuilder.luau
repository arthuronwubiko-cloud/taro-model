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
local Islands = require(Shared:WaitForChild("Islands"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local NpcRigBuilder = require(script.Parent:WaitForChild("NpcRigBuilder"))

local WorldBuilder = {}

-- Populated during build() so EnemyAIServer & WildFruitTreeService know exact coordinates
WorldBuilder.ISLAND_MOB_SPAWNS = {} :: { [number]: { Vector3 } }
WorldBuilder.ISLAND_BOSS_SPAWNS = {} :: { [number]: Vector3 }
WorldBuilder.FRUIT_SPAWN_TREES = {} :: { Vector3 }
WorldBuilder.onChestOpened = nil :: ((player: Player, tier: string, verits: number, tarots: number) -> ())?

local function makePart(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function addPrompt(parent: BasePart, actionText: string, objectText: string, stationKey: string, extra: { [string]: any }?)
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = actionText
	prompt.ObjectText = objectText
	prompt.KeyboardCode = Enum.KeyCode.E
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
		if isGlowing then Color3.fromRGB(168, 224, 248) else Color3.fromRGB(118, 84, 52),
		if isGlowing then Enum.Material.Neon else Enum.Material.WoodPlanks
	)
	if isGlowing then
		deck.Transparency = 0.25
	end
	-- Rope/rune side rails
	for _, side in ipairs({ -1, 1 }) do
		local rail = makePart(
			parent,
			name .. "_Rail",
			Vector3.new(0.45, 0.45, length),
			cf * CFrame.new(side * (width * 0.46), 2.2, 0),
			if isGlowing then Color3.fromRGB(110, 238, 255) else Color3.fromRGB(156, 128, 84),
			if isGlowing then Enum.Material.Neon else Enum.Material.Fabric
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
			CFrame.new(coveCenter + Vector3.new(0, -1.6, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			Color3.fromRGB(52, 186, 198),
			Enum.Material.Ice
		)
		cove.Shape = Enum.PartType.Cylinder
		cove.Transparency = 0.35
		cove.CanCollide = false
		cove.CastShadow = false
		-- Solid front apron so Sanctuary Plaza / TownPlaza / Dock stay solidly supported
		local frontPad = makePart(
			parent,
			"CrescentDockApron",
			Vector3.new(4.6, r * 1.18, r * 1.18),
			CFrame.new(isl.center + dockDir * (r * 0.34)) * CFrame.Angles(0, 0, math.rad(90)),
			isl.topColor,
			isl.topMaterial
		)
		frontPad.Shape = Enum.PartType.Cylinder
		if isl.index == 0 then
			local hubFloor = makePart(
				parent,
				"SanctuaryLagoonSupport",
				Vector3.new(4.6, 128, 128),
				CFrame.new(isl.center) * CFrame.Angles(0, 0, math.rad(90)),
				isl.topColor,
				isl.topMaterial
			)
			hubFloor.Shape = Enum.PartType.Cylinder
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
local function addTerrainHillsAndCliffs(parent: Instance, isl: Islands.IslandDef)
	local r = isl.radius
	local cliffColor = isl.shoreColor:Lerp(Color3.fromRGB(58, 62, 70), 0.45)

	-- Raised back-island cliff hill & Boss Terrace (opposite the dock)
	local toCenter = Vector3.new(-isl.center.X, 0, -isl.center.Z)
	local dockDir = if toCenter.Magnitude > 1 then toCenter.Unit else Vector3.new(0, 0, -1)
	local backDir = -dockDir
	local rightDir = Vector3.new(-dockDir.Z, 0, dockDir.X)

	if isl.index > 0 then
		-- Elevated Boss Ridge Plateau (+10 studs high)
		local ridgeCenter = isl.center + backDir * (r * 0.42)
		local ridge = makePart(
			parent,
			"BossRidgeTerrace",
			Vector3.new(10, r * 0.72, r * 0.72),
			CFrame.new(ridgeCenter + Vector3.new(0, 5.2, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			cliffColor,
			Enum.Material.Slate
		)
		ridge.Shape = Enum.PartType.Cylinder

		local ridgeTop = makePart(
			parent,
			"BossRidgeTop",
			Vector3.new(2.2, r * 0.68, r * 0.68),
			CFrame.new(ridgeCenter + Vector3.new(0, 10.6, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			isl.topColor,
			isl.topMaterial
		)
		ridgeTop.Shape = Enum.PartType.Cylinder

		-- Stone stairway climbing smoothly from town plateau up to Boss Ridge
		local stairStart = ridgeCenter + dockDir * (r * 0.36)
		for step = 1, 7 do
			local frac = (step - 1) / 6
			local stepPos = stairStart + backDir * (frac * 14) + Vector3.new(0, 2.2 + frac * 9.0, 0)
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
		for _, side in ipairs({ -1, 1 }) do
			local hillPos = isl.center + backDir * (r * 0.28) + rightDir * (side * r * 0.52)
			local hill = makePart(
				parent,
				"SideHill_" .. tostring(side),
				Vector3.new(18, r * 0.36, r * 0.36),
				CFrame.new(hillPos + Vector3.new(0, 8.5, 0)) * CFrame.Angles(0, 0, math.rad(90)),
				cliffColor,
				Enum.Material.Slate
			)
			hill.Shape = Enum.PartType.Cylinder
			local cap = makePart(
				parent,
				"SideHillCap_" .. tostring(side),
				Vector3.new(3.0, r * 0.32, r * 0.32),
				CFrame.new(hillPos + Vector3.new(0, 18.0, 0)) * CFrame.Angles(0, 0, math.rad(90)),
				isl.topColor,
				isl.topMaterial
			)
			cap.Shape = Enum.PartType.Cylinder
			if isl.index ~= 7 and isl.index ~= 13 and isl.index ~= 14 then
				addHangingVines(parent, hillPos + dockDir * (r * 0.17) + Vector3.new(0, 16.8, 0), 3, 12, vineColor, 9)
			end
		end
	end

	-- Scattered coastal & hillside rock boulders (clustered low-poly Slate)
	for i = 1, 8 do
		local ang = (i / 8) * math.pi * 2 + (isl.seed * 0.31)
		local dist = r * (0.58 + (i % 3) * 0.11)
		local bPos = isl.center + Vector3.new(math.cos(ang) * dist, 2.5, math.sin(ang) * dist)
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
	if isl.index == 0 then return Color3.fromRGB(64, 152, 92)
	elseif isl.index == 14 then return Color3.fromRGB(168, 224, 248)
	elseif isl.index == 15 then return Color3.fromRGB(186, 44, 76)
	elseif isl.index == 13 then return Color3.fromRGB(148, 52, 38)
	elseif isl.index == 18 then return Color3.fromRGB(238, 128, 176) -- cherry blossom
	elseif isl.index == 19 then return Color3.fromRGB(142, 92, 224)  -- biolume
	elseif isl.index == 7 then return Color3.fromRGB(118, 148, 66)   -- oasis palm
	elseif isl.index == 20 then return Color3.fromRGB(238, 206, 118) -- golden astral
	else return Color3.fromRGB(54, 134, 68)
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
				Color3.fromRGB(122, 86, 52),
				Enum.Material.Wood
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
				Enum.Material.Grass
			)
			frond.CanCollide = false
			frond.CastShadow = false
		end

	elseif idx == 14 then
		-- Frost Pine: stacked tapering tiers + snow cap
		local trunk = makePart(
			parent,
			"PineTrunk",
			Vector3.new(10 * s, 2.0 * s, 2.0 * s),
			CFrame.new(pos + Vector3.new(0, 5 * s, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			Color3.fromRGB(68, 52, 42),
			Enum.Material.Wood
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
				Enum.Material.Grass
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
			Enum.Material.Wood
		)
		trunk.Shape = Enum.PartType.Cylinder
		local clusters = {
			{ off = Vector3.new(0.8, 12.2, 0), sz = Vector3.new(13.5, 4.6, 12.5), tint = 0.0 },
			{ off = Vector3.new(-3.8, 11.2, 2.4), sz = Vector3.new(9.2, 3.8, 8.8), tint = 0.16 },
			{ off = Vector3.new(4.2, 13.6, -1.8), sz = Vector3.new(8.6, 3.6, 8.4), tint = 0.25 },
		}
		for _, c in ipairs(clusters) do
			local part = makePart(
				parent,
				"SakuraCanopy",
				c.sz * s,
				CFrame.new(pos + c.off * s),
				leafColor:Lerp(Color3.fromRGB(255, 232, 242), c.tint),
				Enum.Material.Grass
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
			Color3.fromRGB(44, 38, 48),
			Enum.Material.Basalt
		)
		local branch = makePart(
			parent,
			"SporeBranch",
			Vector3.new(1.2 * s, 6.5 * s, 1.2 * s),
			CFrame.new(pos + Vector3.new(2.2 * s, 8.5 * s, 0.8 * s)) * CFrame.Angles(0, 0, math.rad(-32)),
			Color3.fromRGB(44, 38, 48),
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
		cap.Transparency = 0.18
		cap.CastShadow = false
		local sideCap = makePart(
			parent,
			"SporeCapSmall",
			Vector3.new(4.8 * s, 2.6 * s, 4.8 * s),
			CFrame.new(pos + Vector3.new(4.2 * s, 11.2 * s, 1.2 * s)),
			leafColor:Lerp(Color3.new(1, 1, 1), 0.2),
			Enum.Material.Neon
		)
		sideCap.Shape = Enum.PartType.Ball
		sideCap.Transparency = 0.22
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
			Enum.Material.Wood
		)
		trunk.Shape = Enum.PartType.Cylinder

		local mainCanopy = makePart(parent, "TreeCanopyMain", Vector3.new(11 * s, 7.5 * s, 11 * s), CFrame.new(pos + Vector3.new(0, 12.5 * s, 0)), leafColor, Enum.Material.Grass)
		mainCanopy.Shape = Enum.PartType.Ball
		mainCanopy.CastShadow = false
		local topCanopy = makePart(parent, "TreeCanopyTop", Vector3.new(7.5 * s, 5.5 * s, 7.5 * s), CFrame.new(pos + Vector3.new(0, 16.5 * s, 0)), leafColor:Lerp(Color3.new(1, 1, 1), 0.14), Enum.Material.Grass)
		topCanopy.Shape = Enum.PartType.Ball
		topCanopy.CastShadow = false
		local sideCanopy = makePart(parent, "TreeCanopySide", Vector3.new(7 * s, 5.5 * s, 7 * s), CFrame.new(pos + Vector3.new(3.2 * s, 11.5 * s, 2.2 * s)), leafColor:Lerp(Color3.new(0, 0, 0), 0.08), Enum.Material.Grass)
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
			local bush = makePart(parent, "BiomeShrub_" .. tostring(i), Vector3.new(4.2, 2.6, 3.8), CFrame.new(p), leafCol:Lerp(Color3.fromRGB(28, 34, 24), 0.18), Enum.Material.Grass)
			bush.Shape = Enum.PartType.Ball
			bush.CanCollide = false
			bush.CastShadow = false
			local bushSub = makePart(parent, "BiomeShrubB_" .. tostring(i), Vector3.new(2.8, 2.0, 2.6), CFrame.new(p + Vector3.new(2.0, -0.3, 1.2)), leafCol, Enum.Material.Grass)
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
local function addBuilding(parent: Instance, name: string, cf: CFrame, width: number, height: number, depth: number, wallColor: Color3, roofColor: Color3, trimColor: Color3)
	local model = Instance.new("Model")
	model.Name = name
	model.Parent = parent

	-- Foundation plinth
	makePart(model, "Foundation", Vector3.new(width + 1.4, 2.2, depth + 1.4), cf * CFrame.new(0, 1.1, 0), Color3.fromRGB(92, 94, 102), Enum.Material.Cobblestone)
	-- Main walls
	makePart(model, "Walls", Vector3.new(width, height, depth), cf * CFrame.new(0, 2.2 + height * 0.5, 0), wallColor, Enum.Material.Brick)
	-- Timber/accent corner pillars
	for _, sx in ipairs({ -1, 1 }) do
		for _, sz in ipairs({ -1, 1 }) do
			makePart(model, "Pillar", Vector3.new(1.2, height + 0.4, 1.2), cf * CFrame.new(sx * (width * 0.5), 2.2 + height * 0.5, sz * (depth * 0.5)), trimColor, Enum.Material.Wood)
		end
	end
	-- Pitched roof (2 angled slabs + ridge cap)
	local roofY = 2.2 + height
	makePart(model, "RoofOverhang", Vector3.new(width + 2.8, 1.4, depth + 2.8), cf * CFrame.new(0, roofY + 0.7, 0), roofColor, Enum.Material.Slate)
	makePart(model, "RoofUpper", Vector3.new(width * 0.72, 3.8, depth * 0.78), cf * CFrame.new(0, roofY + 3.0, 0), roofColor, Enum.Material.Slate)
	makePart(model, "RoofPeak", Vector3.new(width * 0.36, 2.2, depth * 0.52), cf * CFrame.new(0, roofY + 5.4, 0), trimColor, Enum.Material.Wood)
	-- Front door
	makePart(model, "Door", Vector3.new(4.2, 7.2, 0.6), cf * CFrame.new(0, 5.8, -depth * 0.5 - 0.1), Color3.fromRGB(82, 52, 32), Enum.Material.WoodPlanks)
	-- Warm glowing windows
	for _, sx in ipairs({ -1, 1 }) do
		makePart(model, "WindowFront", Vector3.new(3.2, 3.4, 0.5), cf * CFrame.new(sx * (width * 0.3), 2.2 + height * 0.58, -depth * 0.5 - 0.1), Color3.fromRGB(255, 224, 138), Enum.Material.Neon)
		makePart(model, "WindowSide", Vector3.new(0.5, 3.4, 3.2), cf * CFrame.new(sx * (width * 0.5 + 0.1), 2.2 + height * 0.58, 0), Color3.fromRGB(255, 224, 138), Enum.Material.Neon)
	end
end

local function addMarketStall(parent: Instance, name: string, cf: CFrame, awningColor: Color3)
	local model = Instance.new("Model")
	model.Name = name
	model.Parent = parent

	makePart(model, "Counter", Vector3.new(10, 3.2, 4.2), cf * CFrame.new(0, 1.6, 0), Color3.fromRGB(118, 82, 48), Enum.Material.WoodPlanks)
	for _, sx in ipairs({ -4.5, 4.5 }) do
		makePart(model, "Post", Vector3.new(0.7, 9.5, 0.7), cf * CFrame.new(sx, 4.75, -1.6), Color3.fromRGB(82, 54, 32), Enum.Material.Wood)
		makePart(model, "PostB", Vector3.new(0.7, 9.5, 0.7), cf * CFrame.new(sx, 4.75, 1.6), Color3.fromRGB(82, 54, 32), Enum.Material.Wood)
	end
	makePart(model, "Awning", Vector3.new(11.4, 0.8, 6.2), cf * CFrame.new(0, 9.8, 0) * CFrame.Angles(math.rad(10), 0, 0), awningColor, Enum.Material.Fabric)
end

local function addStreetLamp(parent: Instance, pos: Vector3, glowColor: Color3)
	makePart(parent, "LampPost", Vector3.new(0.7, 11, 0.7), CFrame.new(pos + Vector3.new(0, 5.5, 0)), Color3.fromRGB(42, 46, 54), Enum.Material.Metal)
	local bulb = makePart(parent, "LampBulb", Vector3.new(1.8, 2.0, 1.8), CFrame.new(pos + Vector3.new(0, 11.4, 0)), glowColor, Enum.Material.Neon)
	attachBudgetLight(bulb, glowColor, 28, 1.6)
end

local function addWatchtower(parent: Instance, cf: CFrame, wallColor: Color3, accentColor: Color3)
	makePart(parent, "TowerShaft", Vector3.new(11, 28, 11), cf * CFrame.new(0, 14, 0), wallColor, Enum.Material.Cobblestone)
	makePart(parent, "TowerDeck", Vector3.new(14.5, 2.4, 14.5), cf * CFrame.new(0, 29, 0), accentColor, Enum.Material.WoodPlanks)
	makePart(parent, "TowerRoof", Vector3.new(13, 5.5, 13), cf * CFrame.new(0, 36.5, 0), Color3.fromRGB(58, 42, 44), Enum.Material.Slate)
	for _, sx in ipairs({ -5.5, 5.5 }) do
		for _, sz in ipairs({ -5.5, 5.5 }) do
			makePart(parent, "TowerPost", Vector3.new(1.2, 6, 1.2), cf * CFrame.new(sx, 33, sz), Color3.fromRGB(82, 54, 34), Enum.Material.Wood)
		end
	end
end

-- Build Blox-Fruits-style town square, buildings, trees, stalls & lamps on any progression island (#1..#20)
local function populateIslandTownAndNature(folder: Instance, isl: Islands.IslandDef)
	local toCenter = Vector3.new(-isl.center.X, 0, -isl.center.Z)
	local dockDir = if toCenter.Magnitude > 1 then toCenter.Unit else Vector3.new(0, 0, -1)
	local rightDir = Vector3.new(-dockDir.Z, 0, dockDir.X)
	local r = isl.radius
	local groundY = 2.3
	local leafCol = getBiomeLeafColor(isl)

	-- Cobblestone plaza walkway leading straight from the dock into the town square
	local plazaPos = isl.center + dockDir * (r * 0.44) + Vector3.new(0, groundY + 0.15, 0)
	makePart(
		folder,
		"TownPlaza",
		Vector3.new(44, 0.5, 34),
		CFrame.lookAt(plazaPos, plazaPos - dockDir),
		Color3.fromRGB(142, 140, 134),
		Enum.Material.Cobblestone
	)

	-- 3 Styled Buildings framing the town square
	local wallCol = isl.topColor:Lerp(Color3.fromRGB(224, 214, 194), 0.65)
	local roofCol = isl.accentColor:Lerp(Color3.fromRGB(58, 42, 46), 0.55)
	local trimCol = Color3.fromRGB(86, 58, 36)

	local leftHousePos = plazaPos - rightDir * 28 - dockDir * 6
	addBuilding(folder, "TownHall", CFrame.lookAt(leftHousePos, plazaPos), 20, 13, 16, wallCol, roofCol, trimCol)

	local rightHousePos = plazaPos + rightDir * 28 - dockDir * 4
	addBuilding(folder, "HarborTavern", CFrame.lookAt(rightHousePos, plazaPos), 18, 12, 15, wallCol:Lerp(Color3.fromRGB(196, 178, 152), 0.4), roofCol, trimCol)

	local backHousePos = isl.center + rightDir * (r * 0.42) + Vector3.new(0, groundY, 0)
	addBuilding(folder, "GuildOutpost", CFrame.lookAt(backHousePos, isl.center), 16, 11, 14, wallCol, roofCol, trimCol)

	-- Landmark Watchtower / Windmill / Spire
	local towerPos = isl.center - rightDir * (r * 0.46) + dockDir * (r * 0.14) + Vector3.new(0, groundY, 0)
	addWatchtower(folder, CFrame.lookAt(towerPos, isl.center), Color3.fromRGB(112, 114, 122), isl.accentColor)

	-- Market Stalls right beside the Town Plaza (for Quest Giver & Weapon/Grapple Seller)
	local questStallPos = plazaPos - rightDir * 12 + dockDir * 4
	addMarketStall(folder, "QuestKiosk", CFrame.lookAt(questStallPos, plazaPos), Color3.fromRGB(48, 88, 152))

	local weaponStallPos = plazaPos + rightDir * 12 + dockDir * 4
	addMarketStall(folder, "WeaponTraderStall", CFrame.lookAt(weaponStallPos, plazaPos), isl.accentColor)

	-- Street lamps & harbor crates along the plaza
	addStreetLamp(folder, plazaPos - rightDir * 18 + dockDir * 12, Color3.fromRGB(255, 218, 128))
	addStreetLamp(folder, plazaPos + rightDir * 18 + dockDir * 12, Color3.fromRGB(255, 218, 128))
	addStreetLamp(folder, plazaPos - rightDir * 18 - dockDir * 12, Color3.fromRGB(255, 218, 128))
	addStreetLamp(folder, plazaPos + rightDir * 18 - dockDir * 12, Color3.fromRGB(255, 218, 128))

	for c = 1, 4 do
		local cratePos = plazaPos + dockDir * 14 + rightDir * ((c - 2.5) * 4.2) + Vector3.new(0, 1.5, 0)
		makePart(folder, "HarborCrate_" .. tostring(c), Vector3.new(3.0, 3.0, 3.0), CFrame.new(cratePos) * CFrame.Angles(0, c * 0.4, 0), Color3.fromRGB(128, 88, 52), Enum.Material.WoodPlanks)
	end

	-- 10 Lush Biome-Styled Scenic Trees around the island perimeter + 2 Tagged FruitSpawnTrees
	for t = 1, 10 do
		local ang = (t / 10) * math.pi * 2 + (isl.seed * 0.19)
		local dist = r * (0.55 + (t % 2) * 0.16)
		local tPos = isl.center + Vector3.new(math.cos(ang) * dist, groundY, math.sin(ang) * dist)
		if (tPos - plazaPos).Magnitude > 26 then
			addScenicTree(folder, tPos, leafCol, 0.9 + (t % 3) * 0.18, isl.index)
		end
	end
	addFruitTree(folder, isl.center + rightDir * (r * 0.56) + Vector3.new(0, groundY, 0), leafCol, isl.index)
	addFruitTree(folder, isl.center - rightDir * (r * 0.56) + Vector3.new(0, groundY, 0), leafCol, isl.index)
	addBiomeFloraProps(folder, isl, groundY, plazaPos)

	-- #3 Interactive Hidden Treasure Chests (Bronze / Silver / Gold — respawn on timer!)
	local chestTiers = {
		{ tier = "Bronze", col = Color3.fromRGB(168, 108, 54), verits = 400 + isl.index * 180, tarots = 0, pos = leftHousePos + rightDir * 12 + Vector3.new(0, 1.4, 0), respawn = 90 },
		{ tier = "Silver", col = Color3.fromRGB(204, 214, 228), verits = 900 + isl.index * 360, tarots = 5, pos = towerPos + dockDir * 9 + Vector3.new(0, 1.4, 0), respawn = 150 },
		{ tier = "Gold", col = Color3.fromRGB(255, 206, 58), verits = 2000 + isl.index * 720, tarots = 18, pos = isl.center - dockDir * (r * 0.52) + rightDir * 14 + Vector3.new(0, 12.2, 0), respawn = 240 },
	}
	for _, ch in ipairs(chestTiers) do
		local chest = makePart(folder, ch.tier .. "Chest", Vector3.new(3.6, 2.4, 2.6), CFrame.new(ch.pos), ch.col, Enum.Material.Metal)
		local lid = makePart(folder, ch.tier .. "ChestTrim", Vector3.new(3.8, 0.5, 2.8), CFrame.new(ch.pos + Vector3.new(0, 1.1, 0)), Color3.fromRGB(48, 36, 28), Enum.Material.WoodPlanks)
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = "Open " .. ch.tier .. " Chest"
		prompt.ObjectText = string.format("+%d V|%s", ch.verits, if ch.tarots > 0 then (" +" .. tostring(ch.tarots) .. " Tarots") else "")
		prompt.KeyboardCode = Enum.KeyCode.E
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
		makePart(folder, "PortalPillarL", Vector3.new(2.2, 12, 2.2), CFrame.new(portalPos - rightDir * 5.2), Color3.fromRGB(224, 218, 238), Enum.Material.Marble)
		makePart(folder, "PortalPillarR", Vector3.new(2.2, 12, 2.2), CFrame.new(portalPos + rightDir * 5.2), Color3.fromRGB(224, 218, 238), Enum.Material.Marble)
		makePart(folder, "PortalArch", Vector3.new(13, 2.2, 2.6), CFrame.new(portalPos + Vector3.new(0, 6.2, 0)), Color3.fromRGB(245, 206, 98), Enum.Material.Metal)
		local gate = makePart(folder, "AstralGate", Vector3.new(8.5, 10.5, 0.8), CFrame.lookAt(portalPos, plazaPos), Color3.fromRGB(92, 212, 255), Enum.Material.Neon)
		gate.Transparency = 0.35
		gate.CanCollide = false
		addPrompt(gate, "Astral Warp", "JourneyMap Fast-Travel Gate", "JourneyMap", { islandIndex = isl.index })
	end
end

-- =========================================================================
-- 4. SELECTIVE CAVES & WALK-THROUGH FAKE WALL CHAMBERS
-- =========================================================================
local function addSelectiveCave(parent: Instance, isl: Islands.IslandDef)
	local center = isl.center
	local radius = isl.radius
	local rockColor = isl.shoreColor
	local accentColor = isl.accentColor
	local cavePos = center + Vector3.new(radius * 0.42, 3, -radius * 0.35)
	makePart(parent, "CaveArchLeft", Vector3.new(6, 16, 18), CFrame.new(cavePos + Vector3.new(-8, 6, 0)), rockColor, Enum.Material.Slate)
	makePart(parent, "CaveArchRight", Vector3.new(6, 16, 18), CFrame.new(cavePos + Vector3.new(8, 6, 0)), rockColor, Enum.Material.Slate)
	makePart(parent, "CaveRoof", Vector3.new(22, 5, 20), CFrame.new(cavePos + Vector3.new(0, 15, 0)), rockColor, Enum.Material.Slate)
	makePart(parent, "CaveBack", Vector3.new(22, 16, 4), CFrame.new(cavePos + Vector3.new(0, 6, -9)), rockColor, Enum.Material.Slate)

	-- Glowing central crystal + stalagmite clusters inside the cave
	local crystal = makePart(parent, "CaveCrystal", Vector3.new(2.4, 5.5, 2.4), CFrame.new(cavePos + Vector3.new(0, 2.8, -5.5)), accentColor, Enum.Material.Neon)
	attachBudgetLight(crystal, accentColor, 28, 2.0)
	local stalagmites = {
		{ off = Vector3.new(-4.2, 2.0, -5.0), sz = Vector3.new(1.8, 4.4, 1.8), tilt = 12 },
		{ off = Vector3.new(4.4, 2.4, -4.5), sz = Vector3.new(2.0, 5.2, 2.0), tilt = -14 },
		{ off = Vector3.new(-3.6, 1.4, 2.2), sz = Vector3.new(1.4, 3.0, 1.4), tilt = 8 },
	}
	for sIdx, st in ipairs(stalagmites) do
		local sm = makePart(parent, "CaveStalagmite_" .. tostring(sIdx), st.sz, CFrame.new(cavePos + st.off) * CFrame.Angles(0, sIdx * 0.8, math.rad(st.tilt)), accentColor, Enum.Material.Neon)
		sm.Transparency = 0.2
		sm.CastShadow = false
	end

	-- Hanging vines framing the cave mouth (zero collision, no shadows)
	addHangingVines(parent, cavePos + Vector3.new(0, 12.6, 9.2), 4, 10, Color3.fromRGB(48, 112, 62), 6.2)

	-- Rewarding hidden crystal chest inside each of the 7 selective caves
	local caveVerits = 1600 + isl.index * 520
	local caveTarots = 12 + isl.index
	local chestPos = cavePos + Vector3.new(0, 1.2, -1.5)
	local chest = makePart(parent, "CaveCrystalChest", Vector3.new(3.8, 2.5, 2.8), CFrame.new(chestPos), accentColor, Enum.Material.Metal)
	local lid = makePart(parent, "CaveCrystalChestLid", Vector3.new(4.0, 0.55, 3.0), CFrame.new(chestPos + Vector3.new(0, 1.15, 0)), Color3.fromRGB(42, 34, 52), Enum.Material.WoodPlanks)
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Open Cave Crystal Chest"
	prompt.ObjectText = string.format("+%d V| +%d Tarots", caveVerits, caveTarots)
	prompt.KeyboardCode = Enum.KeyCode.E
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

local function addFakeWallChamber(parent: Instance, isl: Islands.IslandDef)
	if not isl.fakeWallSecret then
		return
	end
	local chamberPos = isl.center + Vector3.new(-isl.radius * 0.42, 3, -isl.radius * 0.32)
	makePart(parent, "SecretWallL", Vector3.new(2, 12, 14), CFrame.new(chamberPos + Vector3.new(-7, 5, 0)), isl.shoreColor, Enum.Material.Slate)
	makePart(parent, "SecretWallR", Vector3.new(2, 12, 14), CFrame.new(chamberPos + Vector3.new(7, 5, 0)), isl.shoreColor, Enum.Material.Slate)
	makePart(parent, "SecretWallB", Vector3.new(16, 12, 2), CFrame.new(chamberPos + Vector3.new(0, 5, -7)), isl.shoreColor, Enum.Material.Slate)
	makePart(parent, "SecretRoof", Vector3.new(16, 2, 16), CFrame.new(chamberPos + Vector3.new(0, 11.5, 0)), isl.shoreColor, Enum.Material.Slate)

	local fakeWall = makePart(parent, "FakeWall", Vector3.new(12, 11, 1.4), CFrame.new(chamberPos + Vector3.new(0, 5, 7)), isl.shoreColor, Enum.Material.Slate)
	fakeWall.CanCollide = false
	CollectionService:AddTag(fakeWall, "FakeWall")

	local npc = NpcRigBuilder.buildRig({
		name = if isl.sanctuaryId then ("Awakener Sanctuary " .. tostring(isl.sanctuaryId)) else "Secret Master",
		title = isl.fakeWallSecret,
		position = chamberPos + Vector3.new(0, 1.0, -2),
		skinColor = Color3.fromRGB(206, 184, 174),
		torsoColor = Color3.fromRGB(38, 28, 62),
		limbColor = Color3.fromRGB(26, 22, 44),
		accentColor = isl.accentColor,
		eyeColor = isl.accentColor,
		cloakColor = Color3.fromRGB(22, 18, 38),
		hasCrown = isl.sanctuaryId ~= nil,
		anchored = true,
	})
	npc.Parent = parent
	if npc.PrimaryPart then
		local stationKey = if isl.sanctuaryId then "PathwayAwakener" else "SwordSeller"
		addPrompt(npc.PrimaryPart, "Speak to Secret Master", isl.fakeWallSecret, stationKey, {
			islandIndex = isl.index,
			sanctuaryId = isl.sanctuaryId,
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
		Color3.fromRGB(118, 82, 48),
		Enum.Material.WoodPlanks
	)
	pier.CastShadow = true

	-- Pier pilings & dock lanterns
	for _, along in ipairs({ -10, 4, 16 }) do
		for _, side in ipairs({ -6.4, 6.4 }) do
			local postPos = dockPos + dir * along + rightDir * side
			makePart(parent, "PierPiling", Vector3.new(1.4, 12, 1.4), CFrame.new(postPos + Vector3.new(0, -1, 0)), Color3.fromRGB(78, 52, 32), Enum.Material.Wood)
		end
	end
	addStreetLamp(parent, dockPos - dir * 10 + rightDir * 7, Color3.fromRGB(255, 224, 138))
	addStreetLamp(parent, dockPos - dir * 10 - rightDir * 7, Color3.fromRGB(255, 224, 138))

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
	hull.Color = tier.hullColor
	hull.Material = Enum.Material.WoodPlanks
	hull.CFrame = spawnCFrame
	hull.Parent = boat

	local seat = Instance.new("VehicleSeat")
	seat.Name = "HelmSeat"
	seat.Size = Vector3.new(2.2, 1, 2.2)
	seat.Color = Color3.fromRGB(214, 174, 72)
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
	mast.Color = Color3.fromRGB(92, 60, 34)
	mast.Material = Enum.Material.Wood
	mast.CFrame = hull.CFrame * CFrame.new(0, tier.hullLength * 0.36 + 1, -1.5)
	mast.Parent = boat
	local mw = Instance.new("WeldConstraint")
	mw.Part0 = hull
	mw.Part1 = mast
	mw.Parent = mast

	local sail = Instance.new("Part")
	sail.Size = Vector3.new(tier.hullLength * 0.56, tier.hullLength * 0.48, 0.35)
	sail.Color = tier.sailColor
	sail.Material = Enum.Material.Fabric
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
	-- Grand Circular Marble Temple Floor & 8 Fluted Pillars + Golden Dome
	local floor = makePart(hubFolder, "SanctuaryPlaza", Vector3.new(1.2, 110, 110), CFrame.new(isl.center + Vector3.new(0, groundY + 0.3, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(238, 234, 224), Enum.Material.Marble)
	floor.Shape = Enum.PartType.Cylinder

	for p = 1, 8 do
		local ang = (p / 8) * math.pi * 2
		local pPos = isl.center + Vector3.new(math.cos(ang) * 44, groundY, math.sin(ang) * 44)
		local col = makePart(hubFolder, "TemplePillar_" .. tostring(p), Vector3.new(24, 4.2, 4.2), CFrame.new(pPos + Vector3.new(0, 12, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(242, 238, 228), Enum.Material.Marble)
		col.Shape = Enum.PartType.Cylinder
		makePart(hubFolder, "PillarCap_" .. tostring(p), Vector3.new(5.6, 2.2, 5.6), CFrame.new(pPos + Vector3.new(0, 24.5, 0)), Color3.fromRGB(224, 184, 68), Enum.Material.Metal)
		addStreetLamp(hubFolder, isl.center + Vector3.new(math.cos(ang) * 58, groundY, math.sin(ang) * 58), Color3.fromRGB(255, 226, 138))
	end

	-- Ornate Golden Crown Ring overhead
	local ring = makePart(hubFolder, "TempleCrown", Vector3.new(3.5, 92, 92), CFrame.new(isl.center + Vector3.new(0, groundY + 26.5, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(224, 184, 68), Enum.Material.Marble)
	ring.Shape = Enum.PartType.Cylinder

	-- Lush Sanctuary Gardens (12 Trees around the outer ring)
	for t = 1, 12 do
		local ang = (t / 12) * math.pi * 2 + 0.15
		local tPos = isl.center + Vector3.new(math.cos(ang) * 86, groundY, math.sin(ang) * 86)
		addScenicTree(hubFolder, tPos, Color3.fromRGB(64, 152, 92), 1.15, 0)
	end
	addBiomeFloraProps(hubFolder, isl, groundY, isl.center)

	-- 6 Hub NPCs inside styled Market Kiosks around the center
	local npcSpecs = {
		{ name = "Fruit Gacha Dealer", title = "RANDOM DEVIL FRUIT (V|)", pos = Vector3.new(-28, groundY, -18), station = "FruitGacha", col = Color3.fromRGB(192, 102, 255) },
		{ name = "Pathway Gacha Oracle", title = "1/30 EQUAL-ODDS PATHWAY", pos = Vector3.new(28, groundY, -18), station = "PathwayGacha", col = Color3.fromRGB(102, 232, 248) },
		{ name = "Devil Fruit Trader", title = "STOCK (V|) & PERM ROBUX", pos = Vector3.new(-28, groundY, 22), station = "FruitTrader", col = Color3.fromRGB(255, 198, 62) },
		{ name = "Stat Refund Mystic", title = "REFUND STATS (2,500 TAROTS)", pos = Vector3.new(28, groundY, 22), station = "StatRefund", col = Color3.fromRGB(255, 132, 48) },
		{ name = "Safe-Zone Trading Table", title = "TRADE FRUITS & CATALYSTS", pos = Vector3.new(0, groundY, 32), station = "TradingTable", col = Color3.fromRGB(82, 232, 138) },
		{ name = "Title Specialist", title = "EQUIP TITLES (105+) [E]", pos = Vector3.new(0, groundY, -32), station = "TitleSpecialist", col = Color3.fromRGB(245, 206, 98) },
	}
	for _, spec in ipairs(npcSpecs) do
		local npcPos = isl.center + spec.pos
		addMarketStall(hubFolder, spec.name .. "_Kiosk", CFrame.lookAt(npcPos + (npcPos - isl.center).Unit * 4, isl.center), spec.col)
		local rig = NpcRigBuilder.buildRig({
			name = spec.name,
			title = spec.title,
			position = npcPos,
			skinColor = Color3.fromRGB(224, 202, 188),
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

	-- Top-Aura Leaderboard Statue Plinth in Center
	local statueBase = makePart(hubFolder, "TopAuraPlinth", Vector3.new(16, 4.5, 16), CFrame.new(isl.center + Vector3.new(0, groundY + 2.25, 0)), Color3.fromRGB(218, 178, 68), Enum.Material.Marble)
	statueBase.CastShadow = true
	local statue = NpcRigBuilder.buildRig({
		name = "Top Aura Sovereign",
		title = "GLOBAL AURA LEADERBOARD",
		position = isl.center + Vector3.new(0, groundY + 4.8, 0),
		scale = 1.75,
		skinColor = Color3.fromRGB(245, 212, 112),
		torsoColor = Color3.fromRGB(224, 178, 52),
		limbColor = Color3.fromRGB(198, 152, 42),
		accentColor = Color3.fromRGB(255, 236, 132),
		eyeColor = Color3.fromRGB(255, 255, 255),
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
				makePart(model, "SteamVentBase_" .. tostring(v), Vector3.new(7, 2.6, 7), CFrame.new(ventPos), Color3.fromRGB(255, 178, 86), Enum.Material.Neon)
				local pillar = makePart(model, "SteamMiragePillar_" .. tostring(v), Vector3.new(5.5, 58 + (v % 3) * 16, 5.5), CFrame.new(ventPos + Vector3.new(0, 32, 0)), Color3.fromRGB(232, 242, 255), Enum.Material.Ice)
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
					local rib = makePart(model, "LeviathanRib_" .. tostring(rIdx) .. "_" .. tostring(side), Vector3.new(5.5, archH, 6.5), CFrame.new(ribPos) * CFrame.Angles(0, 0, side * math.rad(28)), Color3.fromRGB(224, 214, 198), Enum.Material.Limestone)
					rib.CastShadow = false
				end
				local orb = makePart(model, "BloodOrb_" .. tostring(rIdx), Vector3.new(7.5, 7.5, 7.5), CFrame.new(ph.center + Vector3.new((rIdx % 2 - 0.5) * 16, 22 + (rIdx % 3) * 8, zOff)), Color3.fromRGB(255, 48, 82), Enum.Material.Neon)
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
			makePart(model, "GrandClocktower", Vector3.new(36, 360, 36), CFrame.new(ph.center + Vector3.new(0, 180, 0)), Color3.fromRGB(212, 175, 55), Enum.Material.Metal)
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

	-- Atmosphere (Lighting.Technology is configured via default.project.json)
	if not Lighting:FindFirstChildOfClass("Atmosphere") then
		local atmo = Instance.new("Atmosphere")
		atmo.Density = 0.22
		atmo.Offset = 0.2
		atmo.Glare = 0.08
		atmo.Haze = 0.9
		atmo.Parent = Lighting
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

		local folder = Instance.new("Model")
		folder.Name = string.format("Island_%02d_%s", isl.index, isl.id)
		pcall(function()
			folder.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
		end)
		folder.Parent = world

		-- Real Roblox Smooth Terrain beach base + rolling grass/rock hills (safely within ±15,000 stud terrain bounds)
		if math.abs(isl.center.X) < 15000 and math.abs(isl.center.Z) < 15000 then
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

				if isl.shape == "FloatingArchipelago" then
					-- Only sculpt a low dock-side sandbar so the central sky plateau visibly floats
					local landingCenter = isl.center + dockDir * (isl.radius * 0.56)
					terrain:FillCylinder(CFrame.new(landingCenter + Vector3.new(0, -3.5, 0)), 7, isl.radius * 0.54, Enum.Material.Sand)
					terrain:FillCylinder(CFrame.new(landingCenter + Vector3.new(0, -0.5, 0)), 4.5, isl.radius * 0.44, tMat)
				else
					terrain:FillCylinder(CFrame.new(isl.center + Vector3.new(0, -3.5, 0)), 7, isl.radius * 1.04, Enum.Material.Sand)
					terrain:FillCylinder(CFrame.new(isl.center + Vector3.new(0, -0.5, 0)), 4.5, isl.radius * 0.88, tMat)
					if isl.shape == "RingAtoll" then
						-- Carve sunken central boss basin for RingAtoll
						terrain:FillCylinder(CFrame.new(isl.center + Vector3.new(0, 1.0, 0)), 14, isl.radius * 0.34, Enum.Material.Air)
					end
					if isl.index > 0 then
						terrain:FillBall(isl.center + backDir * (isl.radius * 0.48) + rightDir * (isl.radius * 0.48) + Vector3.new(0, 6, 0), isl.radius * 0.24, Enum.Material.Rock)
						terrain:FillBall(isl.center + backDir * (isl.radius * 0.48) - rightDir * (isl.radius * 0.48) + Vector3.new(0, 6, 0), isl.radius * 0.24, Enum.Material.Rock)
					end
				end
			end)
		end

		if buildIdx > 2 and buildIdx % 4 == 0 then
			task.wait()
		end

		-- Branch ALL 6 organic IslandShape layouts
		buildIslandShape(folder, isl)

		-- Stepped Terrain Hills, Cliffs, Stairs & Coastal Boulders
		addTerrainHillsAndCliffs(folder, isl)

		-- Persistent Home Anchor + 6-Tier Boat Dealer on EVERY island
		addDockAndHomeAnchor(folder, isl)

		-- Selective caves ONLY on flagged islands (#5, #7, #11, #13, #14, #15, #19)
		if isl.hasCaves then
			addSelectiveCave(folder, isl)
		end

		-- Walk-through Fake Walls
		addFakeWallChamber(folder, isl)

		-- Island #0 Hub vs Progression Islands #1..#20
		if isl.index == 0 then
			populateSanctuaryHub(folder, isl)
		else
			-- Rich Blox-Fruits-style town buildings, trees, stalls & lamps
			populateIslandTownAndNature(folder, isl)

			local toCenter = Vector3.new(-isl.center.X, 0, -isl.center.Z)
			local dockDir = if toCenter.Magnitude > 1 then toCenter.Unit else Vector3.new(0, 0, -1)
			local rightDir = Vector3.new(-dockDir.Z, 0, dockDir.X)
			local plazaPos = isl.center + dockDir * (isl.radius * 0.44) + Vector3.new(0, 2.5, 0)

			-- True Lv 1 Default SpawnLocation on solid town ground of Island #1 Tethered Docks of Tingen!
			if isl.index == 1 then
				local sp = Instance.new("SpawnLocation")
				sp.Name = "TingenStarterSpawn"
				sp.Size = Vector3.new(14, 1, 14)
				sp.Position = Islands.getHomeSpawnPosition(isl) - Vector3.new(0, 3.8, 0)
				sp.Anchored = true
				sp.Neutral = true
				sp.Color = Color3.fromRGB(218, 176, 68)
				sp.Material = Enum.Material.Marble
				sp.Parent = folder
			end

			-- 1. Quest Giver NPC right in the Town Plaza
			local qNpc = NpcRigBuilder.buildRig({
				name = string.format("Quest Giver (#%d)", isl.index),
				title = string.format("LV %d-%d QUESTS [E]", isl.minLevel, isl.maxLevel),
				position = plazaPos - rightDir * 12 + dockDir * 1,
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
				})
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

			-- 3. Second Safe-Zone Title Specialist NPC on #6 Baratie Wreck Galley
			if isl.index == 6 then
				local tsNpc = NpcRigBuilder.buildRig({
					name = "Title Specialist",
					title = "EQUIP TITLES (105+) [E]",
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

			-- 6 Hostile Humanoid Mob Spawn Points + Elevated Boss Arena Spawn
			local backDir = -dockDir
			WorldBuilder.ISLAND_MOB_SPAWNS[isl.index] = {
				isl.center + rightDir * 24 + Vector3.new(0, 3, 0),
				isl.center - rightDir * 24 + Vector3.new(0, 3, 0),
				isl.center + backDir * 14 + rightDir * 16 + Vector3.new(0, 3, 0),
				isl.center + backDir * 14 - rightDir * 16 + Vector3.new(0, 3, 0),
				isl.center + dockDir * 10 + rightDir * 32 + Vector3.new(0, 3, 0),
				isl.center + dockDir * 10 - rightDir * 32 + Vector3.new(0, 3, 0),
			}
			-- Boss stands proudly atop the elevated Boss Ridge Terrace (+12.5 Y)
			WorldBuilder.ISLAND_BOSS_SPAWNS[isl.index] = isl.center + backDir * (isl.radius * 0.42) + Vector3.new(0, 12.5, 0)
		end

		-- Floating Island Sky-Sign Beacon
		local beacon = makePart(folder, "SkyBeacon", Vector3.new(1, 1, 1), CFrame.new(isl.center + Vector3.new(0, 62, 0)), isl.accentColor, Enum.Material.Neon)
		beacon.Transparency = 1
		beacon.CanCollide = false
		local bb = Instance.new("BillboardGui")
		bb.Size = UDim2.fromOffset(320, 56)
		bb.MaxDistance = 1600
		bb.Adornee = beacon
		bb.Parent = beacon

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.fromScale(1, 0.58)
		lbl.BackgroundTransparency = 1
		lbl.Font = Enum.Font.GothamBlack
		lbl.TextScaled = true
		lbl.TextColor3 = isl.accentColor
		lbl.TextStrokeTransparency = 0.7
		lbl.Text = string.format("#%d %s", isl.index, isl.name)
		lbl.Parent = bb

		local sub = Instance.new("TextLabel")
		sub.Position = UDim2.fromScale(0, 0.58)
		sub.Size = UDim2.fromScale(1, 0.42)
		sub.BackgroundTransparency = 1
		sub.Font = Enum.Font.GothamBold
		sub.TextScaled = true
		sub.TextColor3 = Color3.fromRGB(240, 244, 252)
		sub.TextStrokeTransparency = 0.7
		sub.Text = if isl.index == 0 then "PEACEFUL CENTER SAFE HUB" else string.format("Lv %d - %d · Boss: %s", isl.minLevel, isl.maxLevel, isl.bossName or "Guardian")
		sub.Parent = bb
	end

	-- Build 6 Vaulted Phenomena in ServerStorage.VaultedPhenomena
	buildVaultedPhenomena()
end

return WorldBuilder
