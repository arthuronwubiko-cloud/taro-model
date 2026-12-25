--!strict
-- Client Procedural Micro-Grain Texture Overlay Init (EditableImage on Texture, NEVER MaterialVariant)
-- Synthesizes at most 5 tiny cached 64x64 tileable EditableImage noise overlays inside pcall (~80 KB VRAM):
--   1. "PbrHeroTimber" -> subtle plank/fiber grain
--   2. "PbrHeroStone"  -> subtle weathered stone mottling
--   3. "PbrHeroMetal"  -> subtle directional brushed streaks
--   4. "PbrHeroBrass"  -> Victorian horological engraved brass patina & bevel rivets
--   5. "PbrHeroCanvas" -> woven maritime sailcloth & cloak twill weave
-- Silently no-ops if AssetService:CreateEditableImage or Content.fromObject is unavailable/disabled.
-- ZERO crashes, ZERO 403s, 8GB-RAM safe.

local AssetService = game:GetService("AssetService")
local CollectionService = game:GetService("CollectionService")

local TEX_SIZE = 64
local GRAIN_TRANSPARENCY = 0.86
local STUDS_PER_TILE = 6
local APPLIED_ATTR = "_TarosMicroGrainApplied"

type GrainKind = "Timber" | "Stone" | "Metal" | "Brass" | "Canvas"

local TAG_TO_KIND: { [string]: GrainKind } = {
	PbrHeroTimber = "Timber",
	PbrHeroStone = "Stone",
	PbrHeroMetal = "Metal",
	PbrHeroBrass = "Brass",
	PbrHeroCanvas = "Canvas",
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
				local seam = if (y % 16 == 0) then -46 elseif (y % 16 == 1) then 14 else 0
				lum = math.clamp(math.floor(136 + band + fiber + seam), 24, 217)
			elseif kind == "Stone" then
				-- Soft mottled weathered stone variation + subtle hairline joints
				local coarse = (tileHash(math.floor(x / 4), math.floor(y / 4), 11) - 0.5) * 42
				local fine = (tileHash(x, y, 17) - 0.5) * 24
				local joint = if (y % 32 == 0) or ((x + math.floor(y / 32) * 16) % 32 == 0) then -30 else 0
				lum = math.clamp(math.floor(132 + coarse + fine + joint), 28, 217)
			elseif kind == "Brass" then
				-- Victorian horological brushed brass + subtle riveted filigree border
				local brush = (tileHash(math.floor(x / 6), y, 41) - 0.5) * 26
				local patina = math.sin(((x + y) / TEX_SIZE) * math.pi * 4) * 16
				local rivet = if ((x % 16 == 2) and (y % 16 == 2)) then 28 elseif ((x % 16 == 0) or (y % 16 == 0)) then -24 else 0
				lum = math.clamp(math.floor(146 + brush + patina + rivet), 38, 217)
			elseif kind == "Canvas" then
				-- Woven maritime sailcloth & cloak twill crosshatch
				local warp = if (x % 4 < 2) then 14 else -14
				local weft = if ((x + y) % 4 < 2) then 10 else -10
				local weaveNoise = (tileHash(x, y, 53) - 0.5) * 16
				lum = math.clamp(math.floor(140 + warp + weft + weaveNoise), 42, 217)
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
		if type(createFn) ~= "function" then
			return nil
		end
		local contentLib = (Content :: any)
		if type(contentLib) ~= "table" or type(contentLib.fromObject) ~= "function" then
			return nil
		end
		local img = (AssetService :: any):CreateEditableImage({ Size = Vector2.new(TEX_SIZE, TEX_SIZE) })
		if not img then
			return nil
		end
		local pixels = buildGrainPixels(kind)
		img:WritePixelsBuffer(Vector2.zero, Vector2.new(TEX_SIZE, TEX_SIZE), pixels)
		return contentLib.fromObject(img)
	end)
	if ok and result ~= nil then
		return result
	end
	return nil
end

local function applyGrainOverlay(inst: Instance, kind: GrainKind, contentObj: any)
	if not inst:IsA("BasePart") then
		return
	end
	if inst:GetAttribute(APPLIED_ATTR) == true then
		return
	end
	local faces = FACES_BY_KIND[kind]
	local appliedAny = false
	for _, face in ipairs(faces) do
		local ok = pcall(function()
			local tex = Instance.new("Texture")
			tex.Name = "TarosMicroGrain_" .. kind .. "_" .. face.Name
			tex.Face = face
			tex.StudsPerTileU = STUDS_PER_TILE
			tex.StudsPerTileV = STUDS_PER_TILE
			tex.Transparency = GRAIN_TRANSPARENCY
			tex.Color3 = Color3.fromRGB(214, 210, 202)
			;(tex :: any).ColorMapContent = contentObj
			tex.Parent = inst
		end)
		if ok then
			appliedAny = true
		end
	end
	if appliedAny then
		inst:SetAttribute(APPLIED_ATTR, true)
	end
end

local function initMicroGrainOverlays()
	local cachedContent: { [GrainKind]: any } = {}
	local kinds: { GrainKind } = { "Timber", "Stone", "Metal", "Brass", "Canvas" }
	local anyReady = false

	for _, kind in ipairs(kinds) do
		local contentObj = createGrainContent(kind)
		if contentObj ~= nil then
			cachedContent[kind] = contentObj
			anyReady = true
		end
	end

	-- Silently no-op if EditableImage API is disabled or unsupported in this place
	if not anyReady then
		return
	end

	for tag, kind in pairs(TAG_TO_KIND) do
		local contentObj = cachedContent[kind]
		if contentObj ~= nil then
			for _, inst in ipairs(CollectionService:GetTagged(tag)) do
				applyGrainOverlay(inst, kind, contentObj)
			end
			CollectionService:GetInstanceAddedSignal(tag):Connect(function(inst: Instance)
				applyGrainOverlay(inst, kind, contentObj)
			end)
		end
	end
end

pcall(initMicroGrainOverlays)
