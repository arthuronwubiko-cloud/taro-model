--!strict
-- Two-Phase Island Hydration, Seabed Skirt Builder, Streaming Mode Policy & Ground Snapping.
-- Phase 1: Seabed skirts down to SeaLevelY - 85 studs, PrimaryPart/WorldPivot, streaming modes,
--          persistent collision floor slabs under SpawnLocations & piers, then PostSimulation yield.
-- Phase 2: Downward Workspace:Raycast ground-snapping for NPCs, stalls, props & herb trees.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local IslandCoordinateAtlas = require(Shared:WaitForChild("IslandCoordinateAtlas"))
local PbrPalette = require(Shared:WaitForChild("PbrPalette"))

local IslandSpawnService = {}

local RAY_START_OFFSET_Y = 60
local RAY_LENGTH_DOWN = -140

local function makeMatteSlab(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = if PbrPalette.isSafeBasePartMaterial(material) then material else Enum.Material.Slate
	p.Color = PbrPalette.clampAlbedo(color, false)
	p.Parent = parent
	return p
end

-- Tapered submerged bedrock skirt plunging below SeaLevelY so shorelines never float over open void
function IslandSpawnService.buildSeabedSkirt(parent: Instance, center: Vector3, radius: number, seabedDepth: number?): Model
	local depth = math.max(20, seabedDepth or IslandCoordinateAtlas.SEABED_SKIRT_DEPTH)
	local existing = parent:FindFirstChild("SeabedSkirt")
	if existing and existing:IsA("Model") then return existing end

	local skirtModel = Instance.new("Model")
	skirtModel.Name = "SeabedSkirt"
	local seaY = IslandCoordinateAtlas.SEA_LEVEL_Y

	local tiers = {
		{
			fracY = 0.14,
			h = depth * 0.28,
			radScale = 1.18,
			col = Color3.fromRGB(118, 108, 92),
			mat = Enum.Material.Sand,
		},
		{
			fracY = 0.44,
			h = depth * 0.34,
			radScale = 1.02,
			col = Color3.fromRGB(68, 70, 74),
			mat = Enum.Material.Slate,
		},
		{
			fracY = 0.78,
			h = depth * 0.40,
			radScale = 0.80,
			col = Color3.fromRGB(48, 48, 54),
			mat = Enum.Material.Basalt,
		},
	}

	local anchorPart: BasePart? = nil
	for i, t in ipairs(tiers) do
		local yCenter = seaY - depth * t.fracY
		local diam = math.min(2048, radius * 2 * t.radScale)
		local slab = makeMatteSlab(skirtModel, "SkirtTier_" .. tostring(i), Vector3.new(t.h, diam, diam), CFrame.new(center.X, yCenter, center.Z) * CFrame.Angles(0, 0, math.rad(90)), t.col, t.mat)
		slab.Shape = Enum.PartType.Cylinder
		slab.CanCollide = (i == 1)
		slab.CanQuery = (i == 1)
		slab.CastShadow = false
		if not anchorPart then anchorPart = slab end
	end

	if anchorPart then skirtModel.PrimaryPart = anchorPart end
	pcall(function() game:GetService("CollectionService"):AddTag(skirtModel, "SeabedSkirt") end)
	skirtModel.Parent = parent
	return skirtModel
end

-- Downward raycast ground-snapper: returns surface hit point or expectedPos fallback
function IslandSpawnService.snapPositionToGround(expectedPos: Vector3, ignoreList: { Instance }?): Vector3
	local origin = expectedPos + Vector3.new(0, RAY_START_OFFSET_Y, 0)
	local dir = Vector3.new(0, RAY_LENGTH_DOWN, 0)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	if ignoreList and #ignoreList > 0 then
		params.FilterDescendantsInstances = ignoreList
	else
		params.FilterDescendantsInstances = {}
	end
	params.IgnoreWater = true

	local hit: RaycastResult? = nil
	local ok = pcall(function() hit = Workspace:Raycast(origin, dir, params) end)
	if ok and hit then return (hit :: RaycastResult).Position end
	return expectedPos
end

-- Seats a Model cleanly atop the ground surface using its PrimaryPart / Humanoid hip offset
function IslandSpawnService.snapModelToGround(model: Model, expectedPos: Vector3, ignoreList: { Instance }?, extraOffsetY: number?): Vector3
	local exclude: { Instance } = { model }
	if ignoreList then
		for _, inst in ipairs(ignoreList) do
			table.insert(exclude, inst)
		end
	end
	local groundPos = IslandSpawnService.snapPositionToGround(expectedPos, exclude)
	local scale = (model:GetAttribute("RigScale") :: number?) or 1.0
	local isHumanoid = model:FindFirstChildOfClass("Humanoid") ~= nil
	local footOffset = if extraOffsetY ~= nil then extraOffsetY elseif isHumanoid then 3.0 * scale else 0.0
	local targetPos = Vector3.new(expectedPos.X, groundPos.Y + footOffset, expectedPos.Z)

	local pp = model.PrimaryPart
	if pp then
		local rot = pp.CFrame - pp.CFrame.Position
		model:PivotTo(CFrame.new(targetPos) * rot)
	end
	return targetPos
end

-- Persistent lightweight collision slab directly under a SpawnLocation or dock pier
local function ensurePersistentSupportSlab(parent: Instance, slabName: string, targetPart: BasePart)
	if parent:FindFirstChild(slabName) then return end
	local sz = Vector3.new(math.max(12, targetPart.Size.X + 4), 2.0, math.max(12, targetPart.Size.Z + 4))
	local slabY = targetPart.Position.Y - targetPart.Size.Y * 0.5 - 1.0
	local slab = makeMatteSlab(parent, slabName, sz, CFrame.new(targetPart.Position.X, slabY, targetPart.Position.Z) * (targetPart.CFrame - targetPart.CFrame.Position), Color3.fromRGB(76, 78, 84), Enum.Material.Slate)
	slab.Transparency = 0.0
	slab.CanCollide = true
	slab.CastShadow = false
end

-- 90-degree vertical waterfall climb volume for #16 Skyfall Trench (lower <-> upper mirrored docks)
function IslandSpawnService.ensureWaterfallClimbVolume(parent: Instance, basePos: Vector3, topPos: Vector3, width: number?): Part
	local existing = parent:FindFirstChild("WaterfallClimbVolume")
	if existing and existing:IsA("Part") then return existing end
	local w = width or 16
	local height = math.max(18, math.abs(topPos.Y - basePos.Y))
	local mid = Vector3.new((basePos.X + topPos.X) * 0.5, math.min(basePos.Y, topPos.Y) + height * 0.5, (basePos.Z + topPos.Z) * 0.5)
	local horiz = Vector3.new(topPos.X - basePos.X, 0, topPos.Z - basePos.Z)
	local lookDir = if horiz.Magnitude > 0.1 then horiz.Unit else Vector3.new(0, 0, -1)

	local vol = Instance.new("Part")
	vol.Name = "WaterfallClimbVolume"
	vol.Size = Vector3.new(w, height, 6.0)
	vol.CFrame = CFrame.lookAt(mid, mid + lookDir)
	vol.Anchored = true
	vol.CanCollide = false
	vol.Transparency = 0.42
	vol.Material = Enum.Material.Ice
	vol.Color = PbrPalette.clampAlbedo(Color3.fromRGB(92, 168, 206), false)
	vol.CastShadow = false
	vol:SetAttribute("IsVerticalClimb", true)
	vol:SetAttribute("ClimbSpeed", 28)
	vol.Parent = parent

	-- TrussPart backing grants native Roblox 90-degree vertical climb support without extra hacks
	local ladder = Instance.new("TrussPart")
	ladder.Name = "WaterfallClimbTruss"
	ladder.Size = Vector3.new(2, height, 2)
	ladder.CFrame = CFrame.lookAt(mid, mid + lookDir)
	ladder.Anchored = true
	ladder.Transparency = 0.72
	ladder.Material = Enum.Material.SmoothPlastic
	ladder.Color = PbrPalette.clampAlbedo(Color3.fromRGB(112, 182, 214), false)
	ladder.CastShadow = false
	ladder.Parent = parent

	return vol
end

local function isHubOrStarterModel(islandName: string): boolean
	return string.find(islandName, "^Island_00_") ~= nil
		or string.find(islandName, "^Island_01_") ~= nil
		or string.find(islandName, "Sea2_00") ~= nil
		or string.find(islandName, "Sea2_01") ~= nil
		or string.find(islandName, "Sea3_00") ~= nil
		or string.find(islandName, "Sea3_01") ~= nil
end

local function applyStreamingMode(model: Model, persistent: boolean)
	pcall(function()
		if persistent then
			model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
		else
			model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
		end
	end)
end

-- Hydrates all built islands in worldModel across 2 deterministic phases
function IslandSpawnService.hydrateWorld(worldModel: Model, islandsList: { any }, phenomenaList: { any }?)
	local byIndex: { [number]: any } = {}
	for _, isl in ipairs(islandsList) do
		if typeof(isl) == "table" and typeof(isl.index) == "number" then byIndex[isl.index] = isl end
	end

	-- Persistent slab container so spawn/pier collision never streams out even if outer assets do
	local supportFolder = worldModel:FindFirstChild("PersistentSpawnSlabs") :: Model?
	if not supportFolder then
		supportFolder = Instance.new("Model")
		supportFolder.Name = "PersistentSpawnSlabs"
		applyStreamingMode(supportFolder, true)
		supportFolder.Parent = worldModel
	end

	-- Phase 1: Seabed skirts, PrimaryPart/WorldPivot, StreamingMode & persistent spawn/pier floor slabs
	local cs = game:GetService("CollectionService")
	for _, child in ipairs(worldModel:GetChildren()) do
		local isSkirt = false
		pcall(function() isSkirt = cs:HasTag(child, "SeabedSkirt") end)
		if child:IsA("Model") and child ~= supportFolder and not isSkirt and child.Name ~= "SeabedSkirt" then
			local idxStr = string.match(child.Name, "^Island_(%d+)_")
			local idx = if idxStr then tonumber(idxStr) else nil
			local islDef = if idx then byIndex[idx] else nil
			local isPersistent = isHubOrStarterModel(child.Name) or idx == 0 or idx == 1

			applyStreamingMode(child, isPersistent)

			if not child.PrimaryPart then
				local core = child:FindFirstChild("CorePlateau") or child:FindFirstChild("TownPlaza") or child:FindFirstChild("SanctuaryPlaza")
				if core and core:IsA("BasePart") then child.PrimaryPart = core end
			end

			if islDef and islDef.center and islDef.radius then
				-- Skip seabed skirt under FloatingArchipelago so the sky plateau visibly hovers
				if islDef.shape ~= "FloatingArchipelago" then IslandSpawnService.buildSeabedSkirt(child, islDef.center, islDef.radius, IslandCoordinateAtlas.SEABED_SKIRT_DEPTH) end
				child.WorldPivot = CFrame.new(islDef.center)
			end

			-- Guarantee persistent collision floor slab beneath every SpawnLocation & WoodenPier
			for _, desc in ipairs(child:GetDescendants()) do
				if desc:IsA("SpawnLocation") then
					ensurePersistentSupportSlab(supportFolder :: Model, child.Name .. "_SpawnSlab", desc)
				elseif desc:IsA("BasePart") and desc.Name == "WoodenPier" then
					ensurePersistentSupportSlab(supportFolder :: Model, child.Name .. "_PierSlab", desc)
				end
			end

			-- Preserve #11 Stone Turtle Isle motion rig marker
			if idx == 11 then child:SetAttribute("HasMotionRig", true) end

			-- Ensure #16 Skyfall Trench 90-degree vertical waterfall climb volume
			if idx == 16 then
				local upperPad = child:FindFirstChild("UpperWaterfallLockDeck")
				local plaza = child:FindFirstChild("TownPlaza")
				if upperPad and upperPad:IsA("BasePart") and plaza and plaza:IsA("BasePart") then IslandSpawnService.ensureWaterfallClimbVolume(child, plaza.Position, upperPad.Position, 16) end
			end
		end
	end

	-- Yield one physics step so terrain/parts register in the collision broadphase before raycasts
	pcall(function() RunService.PostSimulation:Wait() end)

	-- Phase 2: Ground-snap anchored Humanoid NPCs (excluding moving shrine on #11 & upper sky lock pilot on #16)
	for _, child in ipairs(worldModel:GetChildren()) do
		if child:IsA("Model") and child ~= supportFolder then
			local ignoreList: { Instance } = {}
			for _, desc in ipairs(child:GetDescendants()) do
				if desc:IsA("Model") and desc:FindFirstChildOfClass("Humanoid") then
					local isMovingShrine = (child:GetAttribute("HasMotionRig") == true) and (string.find(desc.Name, "Prior") ~= nil or desc:GetAttribute("IsMotionShrine") == true)
					local isUpperLock = string.find(desc.Name, "Upper Lock") ~= nil
					local isStatue = string.find(desc.Name, "Top Aura") ~= nil
					local hrp = desc.PrimaryPart
					if hrp and hrp.Anchored and not isMovingShrine and not isUpperLock and not isStatue then
						table.clear(ignoreList)
						table.insert(ignoreList, desc)
						local pos = hrp.Position
						local ground = IslandSpawnService.snapPositionToGround(pos, ignoreList)
						local scale = (desc:GetAttribute("RigScale") :: number?) or 1.0
						if math.abs(ground.Y - (pos.Y - 3.0 * scale)) <= 18 then
							local rot = hrp.CFrame - hrp.CFrame.Position
							desc:PivotTo(CFrame.new(pos.X, ground.Y + 3.0 * scale, pos.Z) * rot)
						end
					end
				end
			end
		end
	end

	-- Track phenomena count attribute for diagnostics
	if phenomenaList then worldModel:SetAttribute("PhenomenaCount", #phenomenaList) end
end

return IslandSpawnService
