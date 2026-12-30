--!strict
-- Client Procedural Micro-Grain Texture Overlay Init (EditableImage on Texture, NEVER MaterialVariant)
-- Synthesizes at most 6 tiny cached 64x64 tileable EditableImage noise overlays inside pcall (~96 KB VRAM):
--   1. "PbrHeroTimber"  -> subtle plank/fiber grain
--   2. "PbrHeroStone"   -> subtle weathered stone mottling
--   3. "PbrHeroMetal"   -> subtle directional brushed streaks
--   4. "PbrHeroBrass"   -> horological engraved brass patina & bevel rivets
--   5. "PbrHeroCanvas"  -> woven maritime sailcloth & cloak twill weave
--   6. "PbrHeroHerbPod" -> crisp vertical faceted/ribbed botanical herb pod seams (linear fluted grain)
-- Silently no-ops if AssetService:CreateEditableImage or Content.fromObject is unavailable/disabled.
-- ZERO crashes, ZERO 403s, 8GB-RAM safe.

local AssetService = game:GetService("AssetService")
local CollectionService = game:GetService("CollectionService")

local TEX_SIZE = 64
local GRAIN_TRANSPARENCY = 0.86
local APPLIED_ATTR = "_TarosMicroGrainApplied"

type GrainKind = "Timber" | "Stone" | "Metal" | "Brass" | "Canvas" | "HerbPod"

local TAG_TO_KIND: { [string]: GrainKind } = {
	PbrHeroTimber = "Timber",
	PbrHeroStone = "Stone",
	PbrHeroMetal = "Metal",
	PbrHeroBrass = "Brass",
	PbrHeroCanvas = "Canvas",
	PbrHeroHerbPod = "HerbPod",
	SpiritHerbPod = "HerbPod",
}

local ALL_FACES: { Enum.NormalId } = {
	Enum.NormalId.Top,
	Enum.NormalId.Front,
	Enum.NormalId.Back,
	Enum.NormalId.Left,
	Enum.NormalId.Right,
}

local FACES_BY_KIND: { [GrainKind]: { Enum.NormalId } } = {
	Timber = ALL_FACES,
	Stone = ALL_FACES,
	Metal = ALL_FACES,
	Brass = ALL_FACES,
	Canvas = ALL_FACES,
	HerbPod = ALL_FACES,
}

-- Deterministic tileable hash in [0, 1]
local function tileHash(x: number, y: number, seed: number): number
	local wx = x % TEX_SIZE
	local wy = y % TEX_SIZE
	local n = math.sin(wx * 12.9898 + wy * 78.233 + seed * 37.719) * 43758.5453
	return n - math.floor(n)
end

local function buildGrainPixels(kind: GrainKind): buffer
	local buf = buffer.create(TEX_SIZE * TEX_SIZE * 4)
	local offset = 0
	for y = 0, TEX_SIZE - 1 do
		for x = 0, TEX_SIZE - 1 do
			local lum = 128
			if kind == "Timber" then
				-- Horizontal plank seams every 16 px + directional wood fibers
				local band = math.sin((y / TEX_SIZE) * math.pi * 8 + tileHash(0, y, 1) * 1.4) * 18
				local fiber = (tileHash(math.floor(x / 4), y, 2) - 0.5) * 24
				local seam = if y % 16 == 0 then -46 elseif y % 16 == 1 then 14 else 0
				lum = math.clamp(math.floor(136 + band + fiber + seam), 24, 217)
			elseif kind == "Stone" then
				-- Soft mottled weathered stone variation + subtle hairline joints
				local coarse = (tileHash(math.floor(x / 4), math.floor(y / 4), 11) - 0.5) * 42
				local fine = (tileHash(x, y, 17) - 0.5) * 24
				local joint = if (y % 32 == 0) or ((x + math.floor(y / 32) * 16) % 32 == 0) then -30 else 0
				lum = math.clamp(math.floor(132 + coarse + fine + joint), 28, 217)
			elseif kind == "Brass" then
				-- Horological brushed brass + subtle riveted filigree border
				local brush = (tileHash(math.floor(x / 6), y, 41) - 0.5) * 26
				local patina = math.sin(((x + y) / TEX_SIZE) * math.pi * 4) * 16
				local rivet = if (x % 16 == 2) and (y % 16 == 2) then 28 elseif (x % 16 == 0) or (y % 16 == 0) then -24 else 0
				lum = math.clamp(math.floor(146 + brush + patina + rivet), 38, 217)
			elseif kind == "Canvas" then
				-- Woven maritime sailcloth & cloak twill crosshatch
				local warp = if x % 4 < 2 then 14 else -14
				local weft = if (x + y) % 4 < 2 then 10 else -10
				local weaveNoise = (tileHash(x, y, 53) - 0.5) * 16
				lum = math.clamp(math.floor(140 + warp + weft + weaveNoise), 42, 217)
			elseif kind == "HerbPod" then
				-- Crisp longitudinal faceted ribs & horizontal botanical calyx seams (strictly linear, no curves)
				local rib = if x % 8 == 0 then -38 elseif x % 8 == 4 then 22 else 0
				local vein = if (x % 8 == 1) or (x % 8 == 7) then -14 else 0
				local calyx = if y % 16 == 0 then -20 else 0
				local cell = (tileHash(math.floor(x / 2), math.floor(y / 2), 67) - 0.5) * 18
				lum = math.clamp(math.floor(138 + rib + vein + calyx + cell), 32, 217)
			else
				-- Crisp directional brushed metal streaks
				local streak = (tileHash(math.floor(x / 8), y, 29) - 0.5) * 34
				local sheen = math.sin((y / TEX_SIZE) * math.pi * 4) * 14
				local speck = (tileHash(x, y, 31) - 0.5) * 12
				lum = math.clamp(math.floor(148 + streak + sheen + speck), 48, 217)
			end
			buffer.writeu8(buf, offset, lum)
			buffer.writeu8(buf, offset + 1, lum)
			buffer.writeu8(buf, offset + 2, lum)
			buffer.writeu8(buf, offset + 3, 255)
			offset += 4
		end
	end
	return buf
end

local function createGrainContent(kind: GrainKind): any?
	local ok, result = pcall(function()
		local createFn = (AssetService :: any).CreateEditableImage
		if type(createFn) ~= "function" then return nil end
		local contentLib = Content :: any
		local fromObj: ((any) -> any)? = if type(contentLib) == "table" and type(contentLib.fromObject) == "function" then contentLib.fromObject else nil
		if not fromObj then return nil end
		local img = (AssetService :: any):CreateEditableImage({ Size = Vector2.new(TEX_SIZE, TEX_SIZE) })
		if not img then return nil end
		local pixels = buildGrainPixels(kind)
		img:WritePixelsBuffer(Vector2.zero, Vector2.new(TEX_SIZE, TEX_SIZE), pixels)
		return fromObj(img)
	end)
	if ok and result ~= nil then return result end
	return nil
end

local function applyGrainOverlay(inst: Instance, kind: GrainKind, contentObj: any)
	if not inst:IsA("BasePart") then return end
	if inst:GetAttribute(APPLIED_ATTR) == true then return end
	local faces = FACES_BY_KIND[kind]
	local appliedAny = false
	for _, face in ipairs(faces) do
		local tileSize = if kind == "Stone" or kind == "Canvas" then 28 else 24
		local ok = pcall(function()
			local tex = Instance.new("Texture")
			tex.Name = "TarosMicroGrain_" .. kind .. "_" .. face.Name
			tex.Face = face
			tex.StudsPerTileU = tileSize
			tex.StudsPerTileV = tileSize
			tex.Transparency = GRAIN_TRANSPARENCY
			tex.Color3 = Color3.fromRGB(214, 210, 202)
			local texAny: any = tex
			texAny.ColorMapContent = contentObj
			tex.Parent = inst
		end)
		if ok then appliedAny = true end
	end
	if appliedAny then
		inst:SetAttribute(APPLIED_ATTR, true)
		inst:SetAttribute("_TarosNormalConvention", "OpenGL_+Y")
		inst:SetAttribute("_TarosVariantPattern", if kind == "Stone" then "Organic" else "Regular")
	end
end

export type PrebakedSurfaceAsset = {
	resolution: number,
	enabled: boolean,
	colorMap: string,
	normalMap: string,
	metalnessMap: string,
	roughnessMap: string,
}

-- 512x512 pre-baked SurfaceAppearance asset descriptors per material slot (OpenGL +Y normals, binary 0/1 metalness).
-- Set enabled = true and fill published rbxassetid:// URIs to skip CPU pixel loops on mobile.
local PREBAKED_SURFACE_ASSETS: { [GrainKind]: PrebakedSurfaceAsset } = {
	Timber = { resolution = 512, enabled = false, colorMap = "", normalMap = "", metalnessMap = "", roughnessMap = "" },
	Stone = { resolution = 512, enabled = false, colorMap = "", normalMap = "", metalnessMap = "", roughnessMap = "" },
	Metal = { resolution = 512, enabled = false, colorMap = "", normalMap = "", metalnessMap = "", roughnessMap = "" },
	Brass = { resolution = 512, enabled = false, colorMap = "", normalMap = "", metalnessMap = "", roughnessMap = "" },
	Canvas = { resolution = 512, enabled = false, colorMap = "", normalMap = "", metalnessMap = "", roughnessMap = "" },
	HerbPod = { resolution = 512, enabled = false, colorMap = "", normalMap = "", metalnessMap = "", roughnessMap = "" },
}

pcall(function()
	local g: any = _G
	g.TarosPrebakedSurfaceAssets = PREBAKED_SURFACE_ASSETS
end)

local function isFastModeActive(): boolean
	local active = false
	pcall(function()
		local Players = game:GetService("Players")
		local lp = Players.LocalPlayer
		if lp and lp:GetAttribute("FastMode") == true then
			active = true
			return
		end
		if game:GetService("Workspace"):GetAttribute("FastMode") == true then active = true end
	end)
	return active
end

local function hasPrebakedAsset(kind: GrainKind): boolean
	local desc = PREBAKED_SURFACE_ASSETS[kind]
	return desc ~= nil and desc.enabled == true and desc.colorMap ~= ""
end

local function applyPrebakedSurfaceAppearance(inst: Instance, kind: GrainKind, desc: PrebakedSurfaceAsset)
	if not inst:IsA("MeshPart") then return end
	if inst:GetAttribute(APPLIED_ATTR) == true then return end
	-- Never write SurfaceAppearance.ColorMap/NormalMap/MetalnessMap/RoughnessMap at runtime
	-- (PluginSecurity/ReadOnly in live Studio). Prefer cloning an edit-time template if present,
	-- otherwise record safe descriptor attributes for Studio build tooling.
	local applied = false
	pcall(function()
		local rs = game:GetService("ReplicatedStorage")
		local folder = rs:FindFirstChild("TarosPrebakedSurfaces")
		local tmpl = folder and folder:FindFirstChild(kind)
		if tmpl and tmpl:IsA("SurfaceAppearance") then
			local clone = tmpl:Clone()
			clone.Name = "TarosPrebakedSurface_" .. kind
			pcall(function()
				local cloneAny: any = clone
				local mask = cloneAny.EmissiveMaskContent
				if mask == nil or mask == Content.none or tostring(mask) == "" then
					cloneAny.EmissiveStrength = 0
				else
					cloneAny.EmissiveStrength = math.clamp(tonumber(cloneAny.EmissiveStrength) or 0, 0, 0.25)
				end
			end)
			clone.Parent = inst
			applied = true
		end
	end)
	pcall(function()
		local isMetal = (kind == "Metal" or kind == "Brass")
		inst:SetAttribute("_TarosPrebakedSurfaceKind", kind)
		inst:SetAttribute("_TarosPrebakedSurfaceRes", desc.resolution)
		inst:SetAttribute("_TarosPrebakedColorMapId", desc.colorMap)
		inst:SetAttribute("_TarosNormalConvention", "OpenGL_+Y")
		inst:SetAttribute("_TarosBinaryMetalness", if isMetal then 1 else 0)
		inst:SetAttribute("_TarosMatteRoughnessMin", if isMetal then 0.36 else 0.65)
		inst:SetAttribute("_TarosVariantTileStuds", if kind == "Stone" then 28 else 24)
		inst:SetAttribute("_TarosVariantPattern", if kind == "Stone" then "Organic" else "Regular")
		inst:SetAttribute(APPLIED_ATTR, true)
		applied = true
	end)
	if not applied then return end
end

local function initMicroGrainOverlays()
	local cachedContent: { [GrainKind]: any } = {}
	local kinds: { GrainKind } = { "Timber", "Stone", "Metal", "Brass", "Canvas", "HerbPod" }
	local fastMode = isFastModeActive()
	local anyReady = false

	-- Prefer pre-baked 512x512 SurfaceAppearance descriptors and skip CPU loops in fast-mode
	for _, kind in ipairs(kinds) do
		if hasPrebakedAsset(kind) then
			anyReady = true
		elseif not fastMode then
			local contentObj = createGrainContent(kind)
			if contentObj ~= nil then
				cachedContent[kind] = contentObj
				anyReady = true
			end
		end
	end

	-- Silently no-op if EditableImage API is disabled, fast-mode skipped CPU synthesis, or unsupported
	if not anyReady then return end

	for tag, kind in pairs(TAG_TO_KIND) do
		if hasPrebakedAsset(kind) then
			local desc = PREBAKED_SURFACE_ASSETS[kind]
			for _, inst in ipairs(CollectionService:GetTagged(tag)) do
				applyPrebakedSurfaceAppearance(inst, kind, desc)
			end
			CollectionService:GetInstanceAddedSignal(tag):Connect(function(inst: Instance) applyPrebakedSurfaceAppearance(inst, kind, desc) end)
		else
			local contentObj = cachedContent[kind]
			if contentObj ~= nil then
				for _, inst in ipairs(CollectionService:GetTagged(tag)) do
					applyGrainOverlay(inst, kind, contentObj)
				end
				CollectionService:GetInstanceAddedSignal(tag):Connect(function(inst: Instance) applyGrainOverlay(inst, kind, contentObj) end)
			end
		end
	end
end

pcall(initMicroGrainOverlays)
