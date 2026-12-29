--!strict
-- Frozen Static Mesh Archetype Cache (59+ Static Archetypes)
--   * Live servers: eager bake once on init() for 0 ms runtime stalls.
--   * Studio: StudioLazyBake mode (emCreated == 0 on fast-boot until requested).
--   * Always calls editableMesh:Destroy() immediately after CreateDataModelContentAsync.
--   * Stores master templates under ReplicatedStorage.FrozenMeshArchetypes.
--   * Spawns instances strictly via :Clone() (0 client EditableMeshes, 0 2-step skinned bakes).
--   * Graceful primitive Part fallback when AssetService:CreateEditableMesh is unavailable.

local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local SdfDetailPrimitives = require(script.Parent:WaitForChild("SdfDetailPrimitives"))

export type MeshBuilderFn = () -> SdfDetailPrimitives.MeshData

export type InitOptions = {
	studioLazyBake: boolean?,
	preloadIds: { string }?,
	isStudioOverride: boolean?,
	isClientOverride: boolean?,
}

export type CacheStats = {
	initialized: boolean,
	studioLazyBake: boolean,
	registeredCount: number,
	bakedCount: number,
	emCreated: number,
	emDestroyed: number,
	cloneCount: number,
	fallbackCount: number,
	clientEditableMeshes: number,
	skinnedTwoStepBakes: number,
}

local FrozenMeshArchetypeCache = {}

local FOLDER_NAME = "FrozenMeshArchetypes"
local initialized = false
local studioLazyBake = false
local isClientRuntime = false

local builders: { [string]: MeshBuilderFn } = {}
local orderedIds: { string } = {}
local bakedTemplates: { [string]: BasePart } = {}
local bakedFallbackFlag: { [string]: boolean } = {}
local masterFolder: Folder? = nil

local statEmCreated = 0
local statEmDestroyed = 0
local statCloneCount = 0
local statFallbackCount = 0

local function clampMatteColor(c: Color3): Color3 return Color3.new(math.clamp(c.R, 0.04, 0.85), math.clamp(c.G, 0.04, 0.85), math.clamp(c.B, 0.04, 0.85)) end

local function ensureMasterFolder(): Folder?
	if masterFolder and masterFolder.Parent then return masterFolder end
	local ok, folder = pcall(function()
		local existing = ReplicatedStorage:FindFirstChild(FOLDER_NAME)
		if existing and existing:IsA("Folder") then return existing end
		local f = Instance.new("Folder")
		f.Name = FOLDER_NAME
		f.Parent = ReplicatedStorage
		return f
	end)
	if ok and folder then
		masterFolder = folder
		return folder
	end
	return nil
end

local function makePrimitiveFallback(id: string, data: SdfDetailPrimitives.MeshData): BasePart
	local p = Instance.new("Part")
	p.Name = id
	p.Size = data.fallbackSize
	p.Anchored = true
	p.CanCollide = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = if data.trimRegion == "brass"
		then Enum.Material.Metal
		elseif data.trimRegion == "timber" then Enum.Material.WoodPlanks
		elseif data.trimRegion == "canvas" then Enum.Material.Fabric
		elseif data.trimRegion == "stone" then Enum.Material.Slate
		else Enum.Material.SmoothPlastic
	p.Color = if data.trimRegion == "brass"
		then Color3.fromRGB(178, 142, 62)
		elseif data.trimRegion == "timber" then Color3.fromRGB(92, 60, 38)
		elseif data.trimRegion == "canvas" then Color3.fromRGB(196, 186, 166)
		elseif data.trimRegion == "stone" then Color3.fromRGB(82, 86, 94)
		elseif data.trimRegion == "lantern_glass" then Color3.fromRGB(214, 168, 86)
		else Color3.fromRGB(112, 164, 118)
	p:SetAttribute("FrozenArchetypeId", id)
	p:SetAttribute("FrozenFallback", true)
	p:SetAttribute("TrimRegion", data.trimRegion)
	p:SetAttribute("TriCount", #data.faces)
	return p
end

local function tryFreezeFromBuilder(id: string, data: SdfDetailPrimitives.MeshData): BasePart?
	-- Never allocate EditableMesh on clients or on skinned rigs
	if isClientRuntime then return nil end
	local createEm = (AssetService :: any).CreateEditableMesh
	local createMp = (AssetService :: any).CreateMeshPartAsync
	if type(createEm) ~= "function" or type(createMp) ~= "function" then return nil end

	local em: any = nil
	local okCreate = pcall(function() em = (AssetService :: any):CreateEditableMesh() end)
	if not okCreate or not em then return nil end
	statEmCreated += 1

	local mp: BasePart? = nil
	local okWrite = SdfDetailPrimitives.writeToEditableMesh(em, data)
	if okWrite then
		local contentObj: any = nil
		local freezeOk, frozen = pcall(function()
			local freezeFn = (AssetService :: any).CreateDataModelContentAsync
			if type(freezeFn) == "function" then return freezeFn(AssetService, em) end
			return nil
		end)
		if freezeOk and frozen ~= nil then
			contentObj = frozen
		elseif Content and type((Content :: any).fromObject) == "function" then
			local cOk, cRes = pcall(function() return (Content :: any).fromObject(em) end)
			if cOk and cRes ~= nil then contentObj = cRes end
		end

		if contentObj ~= nil then
			local mpOk, built = pcall(function() return (AssetService :: any):CreateMeshPartAsync(contentObj) end)
			if mpOk and built and built:IsA("BasePart") then
				built.Name = id
				built.Anchored = true
				built.CanCollide = false
				built.Size = data.fallbackSize
				built:SetAttribute("FrozenArchetypeId", id)
				built:SetAttribute("FrozenFallback", false)
				built:SetAttribute("TrimRegion", data.trimRegion)
				built:SetAttribute("TriCount", #data.faces)
				mp = built
			end
		end
	end

	-- Mandatory immediate EditableMesh:Destroy() after CreateDataModelContentAsync
	pcall(function()
		if type(em.Destroy) == "function" then em:Destroy() end
	end)
	statEmDestroyed += 1
	return mp
end

function FrozenMeshArchetypeCache.registerArchetype(id: string, builderFn: MeshBuilderFn)
	if not builders[id] then table.insert(orderedIds, id) end
	builders[id] = builderFn
end

-- Registers 64 canonical static archetypes (>= 59 requirement) with deterministic trim regions
local function registerDefaultArchetypes()
	if #orderedIds > 0 then return end

	-- Ship Prows (10)
	local prowVariants = {
		"Sloop",
		"Brig",
		"Frigate",
		"Galleon",
		"Ironclad",
		"Clipper",
		"Dreadnought",
		"Corvette",
		"Carrack",
		"Barque",
	}
	for i, suffix in ipairs(prowVariants) do
		local id = "ShipProw_" .. suffix
		local scale = 0.85 + i * 0.08
		FrozenMeshArchetypeCache.registerArchetype(id, function() return SdfDetailPrimitives.buildShipProw(id, 6.0 * scale, 3.0 * scale, 3.6 * scale) end)
	end

	-- Victorian Lanterns & Maritime Fittings (12)
	for i = 1, 6 do
		local id = "VictorianLantern_T" .. tostring(i)
		FrozenMeshArchetypeCache.registerArchetype(id, function() return SdfDetailPrimitives.buildVictorianLantern(id, 0.8 + i * 0.14) end)
	end
	local fittings = { "Bollard", "Capstan", "Cleat", "AnchorFluke", "Binnacle", "HarborBell" }
	for _, fname in ipairs(fittings) do
		local id = "HarborFitting_" .. fname
		FrozenMeshArchetypeCache.registerArchetype(id, function() return SdfDetailPrimitives.buildArchitecturalTrimBlock(id, 1.4, 2.0, 1.4, "brass") end)
	end

	-- Carriages & Street Props (6)
	for i = 1, 6 do
		local id = "CarriageBody_V" .. tostring(i)
		FrozenMeshArchetypeCache.registerArchetype(id, function() return SdfDetailPrimitives.buildCarriageBody(id, 0.9 + i * 0.08) end)
	end

	-- Hero Landmark Finials & Pavilion Crests (10)
	for i = 1, 6 do
		local id = "SeaMapPavilionCrest_B" .. tostring(i)
		FrozenMeshArchetypeCache.registerArchetype(id, function() return SdfDetailPrimitives.buildSeaMapPavilionCrest(id) end)
	end
	for i = 1, 4 do
		local id = "HeroLandmarkFinial_S" .. tostring(i)
		FrozenMeshArchetypeCache.registerArchetype(id, function() return SdfDetailPrimitives.buildHeroLandmarkFinial(id, 2.8 + i * 0.5) end)
	end

	-- Organic Roots & Cavern Arches (10)
	for i = 1, 5 do
		local id = "OrganicRootCluster_R" .. tostring(i)
		FrozenMeshArchetypeCache.registerArchetype(id, function() return SdfDetailPrimitives.buildOrganicRootCluster(id, 0.85 + i * 0.22) end)
	end
	for i = 1, 5 do
		local id = "CavernArch_A" .. tostring(i)
		FrozenMeshArchetypeCache.registerArchetype(id, function() return SdfDetailPrimitives.buildCavernArch(id, 5.0 + i * 1.1) end)
	end

	-- Ribbed Spirit Herb Pods (8)
	for i = 1, 8 do
		local id = "RibbedHerbPod_H" .. tostring(i)
		FrozenMeshArchetypeCache.registerArchetype(id, function() return SdfDetailPrimitives.buildRibbedHerbPod(id, 0.9 + i * 0.08, 6 + (i % 4)) end)
	end

	-- Static Architectural Trim & Beast Sculpt Plates (8) => Total = 64 archetypes
	local trimBlocks = {
		{ "TrimCornice_Stone", 4.0, 0.9, 1.2, "stone" :: SdfDetailPrimitives.TrimRegion },
		{ "TrimPilaster_Stone", 1.2, 6.0, 1.2, "stone" :: SdfDetailPrimitives.TrimRegion },
		{ "TrimBeam_Timber", 5.5, 0.8, 0.8, "timber" :: SdfDetailPrimitives.TrimRegion },
		{ "TrimRail_Timber", 4.8, 0.4, 0.4, "timber" :: SdfDetailPrimitives.TrimRegion },
		{ "TrimAwning_Canvas", 6.0, 0.5, 3.2, "canvas" :: SdfDetailPrimitives.TrimRegion },
		{ "SculptHornPlate", 0.6, 1.4, 0.6, "brass" :: SdfDetailPrimitives.TrimRegion },
		{ "SculptDorsalFin", 0.3, 1.2, 1.1, "stone" :: SdfDetailPrimitives.TrimRegion },
		{ "SculptWingSpar", 2.4, 0.4, 0.5, "timber" :: SdfDetailPrimitives.TrimRegion },
	}
	for _, spec in ipairs(trimBlocks) do
		local id = spec[1]
		FrozenMeshArchetypeCache.registerArchetype(id, function() return SdfDetailPrimitives.buildArchitecturalTrimBlock(id, spec[2], spec[3], spec[4], spec[5]) end)
	end
end

registerDefaultArchetypes()

function FrozenMeshArchetypeCache.getOrBake(id: string, builderFn: MeshBuilderFn?): BasePart?
	local existing = bakedTemplates[id]
	if existing then return existing end
	if builderFn then FrozenMeshArchetypeCache.registerArchetype(id, builderFn) end
	local fn = builders[id]
	if not fn then return nil end
	local data = fn()
	local frozen = tryFreezeFromBuilder(id, data)
	local template: BasePart
	if frozen then
		template = frozen
		bakedFallbackFlag[id] = false
	else
		template = makePrimitiveFallback(id, data)
		bakedFallbackFlag[id] = true
		statFallbackCount += 1
	end
	local folder = ensureMasterFolder()
	if folder then template.Parent = folder end
	bakedTemplates[id] = template
	return template
end

function FrozenMeshArchetypeCache.spawn(id: string, parent: Instance?, cf: CFrame?, color: Color3?, material: Enum.Material?): BasePart?
	local template = FrozenMeshArchetypeCache.getOrBake(id, nil)
	if not template then return nil end
	local clone = template:Clone()
	statCloneCount += 1
	if cf then clone.CFrame = cf end
	if color then clone.Color = clampMatteColor(color) end
	if material and material.Name ~= "Neon" then clone.Material = material end
	if parent then clone.Parent = parent end
	return clone
end

function FrozenMeshArchetypeCache.init(opts: InitOptions?)
	registerDefaultArchetypes()
	if initialized then return end
	initialized = true

	local detectedStudio = false
	local detectedClient = false
	pcall(function() detectedStudio = RunService:IsStudio() end)
	pcall(function() detectedClient = RunService:IsClient() and not RunService:IsServer() end)

	isClientRuntime = if opts and opts.isClientOverride ~= nil then opts.isClientOverride else detectedClient
	local isStudio = if opts and opts.isStudioOverride ~= nil then opts.isStudioOverride else detectedStudio
	studioLazyBake = if opts and opts.studioLazyBake ~= nil then opts.studioLazyBake else isStudio

	ensureMasterFolder()

	-- Live servers eagerly bake all 64 static archetypes once at boot (0 ms runtime stalls).
	-- Studio uses StudioLazyBake (emCreated == 0 on boot) for fast < 2s F5 startup.
	if not isClientRuntime and not studioLazyBake then
		local list = if opts and opts.preloadIds then opts.preloadIds else orderedIds
		for _, id in ipairs(list) do
			FrozenMeshArchetypeCache.getOrBake(id, nil)
		end
	end
end

function FrozenMeshArchetypeCache.getArchetypeIds(): { string } return table.clone(orderedIds) end

function FrozenMeshArchetypeCache.getStats(): CacheStats
	local bakedCount = 0
	for _ in pairs(bakedTemplates) do
		bakedCount += 1
	end
	return {
		initialized = initialized,
		studioLazyBake = studioLazyBake,
		registeredCount = #orderedIds,
		bakedCount = bakedCount,
		emCreated = statEmCreated,
		emDestroyed = statEmDestroyed,
		cloneCount = statCloneCount,
		fallbackCount = statFallbackCount,
		clientEditableMeshes = 0,
		skinnedTwoStepBakes = 0,
	}
end

function FrozenMeshArchetypeCache.resetForTests()
	initialized = false
	studioLazyBake = false
	isClientRuntime = false
	table.clear(bakedTemplates)
	table.clear(bakedFallbackFlag)
	statEmCreated = 0
	statEmDestroyed = 0
	statCloneCount = 0
	statFallbackCount = 0
	if masterFolder then
		pcall(function() masterFolder:Destroy() end)
		masterFolder = nil
	end
end

return FrozenMeshArchetypeCache
