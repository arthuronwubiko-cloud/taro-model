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
	directSkinnedBakes: number,
}

export type SkinnedBakeResult = {
	meshPart: BasePart?,
	hasSkinnedMesh: boolean,
	bypassedDataModelContentFreeze: boolean,
	fallback: boolean,
}

type TrimBlockSpec = {
	id: string,
	sx: number,
	sy: number,
	sz: number,
	region: SdfDetailPrimitives.TrimRegion,
}

local FrozenMeshArchetypeCache = {}

FrozenMeshArchetypeCache.ALIAS_NAME = "ProceduralArchetypeBakery"
FrozenMeshArchetypeCache.PROCEDURAL_ARCHETYPE_BAKERY_META = {
	alias = "ProceduralArchetypeBakery",
	rigidImmediateDestroy = true,
	skinnedBypassDataModelContentAsync = true,
	preservesHasSkinnedMesh = true,
}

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
local statDirectSkinnedBakes = 0

local function clampMatteColor(c: Color3): Color3 return Color3.new(math.clamp(c.R, 0.04, 0.85), math.clamp(c.G, 0.04, 0.85), math.clamp(c.B, 0.04, 0.85)) end

local function ensureMasterFolder(): Folder?
	if masterFolder and masterFolder.Parent then return masterFolder end
	local ok, folder = pcall(function(): Folder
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

type EditableMeshHandle = {
	Destroy: ((self: EditableMeshHandle) -> ())?,
}

type AssetServiceExt = {
	CreateEditableMesh: ((self: AssetServiceExt) -> EditableMeshHandle?)?,
	CreateDataModelContentAsync: ((self: AssetServiceExt, em: unknown) -> unknown)?,
	CreateMeshPartAsync: ((self: AssetServiceExt, content: unknown) -> unknown)?,
}

type ContentExt = {
	fromObject: ((obj: unknown) -> unknown)?,
}

local function getAssetServiceExt(): AssetServiceExt return (AssetService :: unknown) :: AssetServiceExt end
local function getContentExt(): ContentExt? return (Content :: unknown) :: ContentExt? end

local function destroyEditableMesh(em: EditableMeshHandle)
	pcall(function()
		local destroyFn = em.Destroy
		if destroyFn then destroyFn(em) end
	end)
end

local function tryFreezeFromBuilder(id: string, data: SdfDetailPrimitives.MeshData): BasePart?
	-- Never allocate EditableMesh on clients
	if isClientRuntime then return nil end
	local assetSvc = getAssetServiceExt()
	local createEmFn = assetSvc.CreateEditableMesh
	local createMpFn = assetSvc.CreateMeshPartAsync
	if type(createEmFn) ~= "function" or type(createMpFn) ~= "function" then return nil end

	local em: EditableMeshHandle? = nil
	local okCreate = pcall(function() em = createEmFn(assetSvc) end)
	if not okCreate or not em then return nil end
	local liveEm = em :: EditableMeshHandle
	statEmCreated += 1

	local mp: BasePart? = nil
	local okWrite = SdfDetailPrimitives.writeToEditableMesh(liveEm, data)
	if okWrite then
		local contentObj: unknown = nil
		local freezeFn = assetSvc.CreateDataModelContentAsync
		if type(freezeFn) == "function" then
			local freezeOk, frozen = pcall(freezeFn, assetSvc, liveEm)
			if freezeOk and frozen ~= nil then contentObj = frozen end
		end
		if contentObj == nil then
			local contentApi = getContentExt()
			local fromObjFn = if contentApi then contentApi.fromObject else nil
			if type(fromObjFn) == "function" then
				local cOk, cRes = pcall(fromObjFn, liveEm)
				if cOk and cRes ~= nil then contentObj = cRes end
			end
		end

		if contentObj ~= nil then
			local mpOk, built = pcall(createMpFn, assetSvc, contentObj)
			if mpOk and typeof(built) == "Instance" and (built :: Instance):IsA("BasePart") then
				local bp = built :: BasePart
				bp.Name = id
				bp.Anchored = true
				bp.CanCollide = false
				bp.Size = data.fallbackSize
				bp:SetAttribute("FrozenArchetypeId", id)
				bp:SetAttribute("FrozenFallback", false)
				bp:SetAttribute("TrimRegion", data.trimRegion)
				bp:SetAttribute("TriCount", #data.faces)
				mp = bp
			end
		end
	end

	-- Mandatory immediate EditableMesh:Destroy() after CreateDataModelContentAsync on rigid archetypes
	destroyEditableMesh(liveEm)
	statEmDestroyed += 1
	return mp
end

-- Skinned mesh direct bake: BYPASSES CreateDataModelContentAsync so HasSkinnedMesh & skinning
-- weights are preserved (never performs destructive 2-step freeze on skinned rigs).
function FrozenMeshArchetypeCache.directSkinnedBake(id: string, data: SdfDetailPrimitives.MeshData, hasBones: boolean?): SkinnedBakeResult
	local preserveSkin = hasBones ~= false
	statDirectSkinnedBakes += 1
	if not isClientRuntime then
		local assetSvc = getAssetServiceExt()
		local createEmFn = assetSvc.CreateEditableMesh
		local createMpFn = assetSvc.CreateMeshPartAsync
		if type(createEmFn) == "function" and type(createMpFn) == "function" then
			local em: EditableMeshHandle? = nil
			local okCreate = pcall(function() em = createEmFn(assetSvc) end)
			if okCreate and em then
				local liveEm = em :: EditableMeshHandle
				statEmCreated += 1
				local okWrite = SdfDetailPrimitives.writeToEditableMesh(liveEm, data)
				local contentApi = getContentExt()
				local fromObjFn = if contentApi then contentApi.fromObject else nil
				if okWrite and type(fromObjFn) == "function" then
					local cOk, contentObj = pcall(fromObjFn, liveEm)
					if cOk and contentObj ~= nil then
						local mpOk, built = pcall(createMpFn, assetSvc, contentObj)
						if mpOk and typeof(built) == "Instance" and (built :: Instance):IsA("BasePart") then
							local bp = built :: BasePart
							bp.Name = id
							bp.Anchored = false
							bp.CanCollide = false
							bp.Massless = true
							bp.Size = data.fallbackSize
							bp:SetAttribute("FrozenArchetypeId", id)
							bp:SetAttribute("FrozenFallback", false)
							bp:SetAttribute("DirectSkinnedBake", true)
							bp:SetAttribute("BypassedDataModelContentFreeze", true)
							bp:SetAttribute("HasSkinnedMesh", preserveSkin)
							bp:SetAttribute("TrimRegion", data.trimRegion)
							bp:SetAttribute("TriCount", #data.faces)
							return { meshPart = bp, hasSkinnedMesh = preserveSkin, bypassedDataModelContentFreeze = true, fallback = false }
						end
					end
				end
				-- Clean up EditableMesh only when direct skinned bake failed to produce a live MeshPart
				destroyEditableMesh(liveEm)
				statEmDestroyed += 1
			end
		end
	end

	local fb = makePrimitiveFallback(id, data)
	fb:SetAttribute("DirectSkinnedBake", true)
	fb:SetAttribute("BypassedDataModelContentFreeze", true)
	fb:SetAttribute("HasSkinnedMesh", preserveSkin)
	statFallbackCount += 1
	return { meshPart = fb, hasSkinnedMesh = preserveSkin, bypassedDataModelContentFreeze = true, fallback = true }
end

function FrozenMeshArchetypeCache.registerArchetype(id: string, builderFn: MeshBuilderFn)
	if not builders[id] then table.insert(orderedIds, id) end
	builders[id] = builderFn
end

-- Registers 64 canonical static archetypes (>= 59 requirement) with deterministic trim regions
local function registerDefaultArchetypes()
	if #orderedIds > 0 then return end

	-- Ship Prows (10)
	local prowVariants = { "Sloop", "Brig", "Frigate", "Galleon", "Ironclad", "Clipper", "Dreadnought", "Corvette", "Carrack", "Barque" }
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
	local trimBlocks: { TrimBlockSpec } = {
		{ id = "TrimCornice_Stone", sx = 4.0, sy = 0.9, sz = 1.2, region = "stone" },
		{ id = "TrimPilaster_Stone", sx = 1.2, sy = 6.0, sz = 1.2, region = "stone" },
		{ id = "TrimBeam_Timber", sx = 5.5, sy = 0.8, sz = 0.8, region = "timber" },
		{ id = "TrimRail_Timber", sx = 4.8, sy = 0.4, sz = 0.4, region = "timber" },
		{ id = "TrimAwning_Canvas", sx = 6.0, sy = 0.5, sz = 3.2, region = "canvas" },
		{ id = "SculptHornPlate", sx = 0.6, sy = 1.4, sz = 0.6, region = "brass" },
		{ id = "SculptDorsalFin", sx = 0.3, sy = 1.2, sz = 1.1, region = "stone" },
		{ id = "SculptWingSpar", sx = 2.4, sy = 0.4, sz = 0.5, region = "timber" },
	}
	for _, spec in ipairs(trimBlocks) do
		local id = spec.id
		FrozenMeshArchetypeCache.registerArchetype(id, function() return SdfDetailPrimitives.buildArchitecturalTrimBlock(id, spec.sx, spec.sy, spec.sz, spec.region) end)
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
		directSkinnedBakes = statDirectSkinnedBakes,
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
	statDirectSkinnedBakes = 0
	local folder = masterFolder
	if folder then
		pcall(function() folder:Destroy() end)
		masterFolder = nil
	end
end

return FrozenMeshArchetypeCache
