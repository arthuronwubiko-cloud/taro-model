--!strict
--!native
-- Deterministic 3D Spirit Herb Pod Mesh Builder (< 750 LOC)
-- Generates silhouette-distinct, matte-PBR 3D models (< 450 tris each) atop SdfDetailPrimitives
-- for ALL 114 Spirit Herb Pods (113 public in SpiritHerbRegistry + developer exclusive via DevArsenalConfig).
--   * 12 distinct botanical/occult husk families (0 forbidden anime curl motifs)
--   * Rarity-tiered Victorian brass / astrolabe calyx crowns
--   * Strictly matte sRGB 35..217, 0 Neon, LightEmission = 0
--   * Deterministic seed per herbId (100% reproducible headless & in Studio)

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SdfDetailPrimitives = require(script.Parent.Parent:WaitForChild("SdfDetailPrimitives"))
local SpiritHerbRegistry = require(script.Parent:WaitForChild("SpiritHerbRegistry"))
local DevArsenalConfig = require(script.Parent.Parent:WaitForChild("DevArsenalConfig"))

export type HuskFamily = "RibbedGourd" | "FacetedCrystal" | "LotusCalyx" | "SegmentedPod" | "LanternCage" | "SpikedBurr" | "TriLobeBerry" | "ObsidianGeode" | "WingedSeed" | "BellOrchid" | "CrownFig" | "AstrolabeRelic"

export type CrownTier = "Common" | "Uncommon" | "Rare" | "Legendary" | "Mythical" | "Developer"

export type PodSpec = {
	herbId: string,
	displayName: string,
	rarity: string,
	family: string,
	huskFamily: HuskFamily,
	crownTier: CrownTier,
	seed: number,
	radius: number,
	aspectY: number,
	ribCount: number,
	lobeDepth: number,
	stemTiltDeg: number,
	primaryColor: Color3,
	accentColor: Color3,
	brassColor: Color3,
	materialPreset: string,
	triBudget: number,
	isDeveloperExclusive: boolean,
}

export type PodExportDescriptor = {
	herbId: string,
	displayName: string,
	rarity: string,
	family: string,
	huskFamily: HuskFamily,
	crownTier: CrownTier,
	radius: number,
	aspectY: number,
	ribCount: number,
	stemTiltDeg: number,
	primaryRgb: { number },
	accentRgb: { number },
	brassRgb: { number },
	vertexCount: number,
	triCount: number,
	isDeveloperExclusive: boolean,
}

export type PodVerificationReport = {
	total: number,
	passed: number,
	maxTris: number,
	distinctHuskFamilies: number,
	failed: { string },
}

local SpiritHerbPodMeshBuilder = {}

SpiritHerbPodMeshBuilder.MAX_POD_TRIS = 440
SpiritHerbPodMeshBuilder.MIN_SRGB = 35
SpiritHerbPodMeshBuilder.MAX_SRGB = 217

SpiritHerbPodMeshBuilder.HUSK_FAMILIES = {
	"RibbedGourd",
	"FacetedCrystal",
	"LotusCalyx",
	"SegmentedPod",
	"LanternCage",
	"SpikedBurr",
	"TriLobeBerry",
	"ObsidianGeode",
	"WingedSeed",
	"BellOrchid",
	"CrownFig",
	"AstrolabeRelic",
} :: { HuskFamily }

local CROWN_BRASS_COLORS: { [CrownTier]: Color3 } = {
	Common = Color3.fromRGB(118, 94, 62),
	Uncommon = Color3.fromRGB(154, 114, 68),
	Rare = Color3.fromRGB(184, 148, 72),
	Legendary = Color3.fromRGB(204, 168, 78),
	Mythical = Color3.fromRGB(214, 184, 96),
	Developer = Color3.fromRGB(217, 206, 174),
}

local FAMILY_MATERIAL_PRESETS: { [HuskFamily]: string } = {
	RibbedGourd = "TarosWarmPlaster",
	FacetedCrystal = "TarosGlacierIce",
	LotusCalyx = "TarosBiomeLeaf",
	SegmentedPod = "TarosLeatherWrap",
	LanternCage = "TarosBrushedBrass",
	SpikedBurr = "TarosVolcanicBasalt",
	TriLobeBerry = "TarosWarmPlaster",
	ObsidianGeode = "TarosObsidianAura",
	WingedSeed = "TarosSailCanvas",
	BellOrchid = "TarosMarbleTemple",
	CrownFig = "TarosCarvedStone",
	AstrolabeRelic = "TarosForgedSteel",
}

local function clampPodColor(c: Color3): Color3
	local lo = SpiritHerbPodMeshBuilder.MIN_SRGB / 255
	local hi = SpiritHerbPodMeshBuilder.MAX_SRGB / 255
	return Color3.new(math.clamp(c.R, lo, hi), math.clamp(c.G, lo, hi), math.clamp(c.B, lo, hi))
end

local function colorToRgb255(c: Color3): { number }
	return {
		math.clamp(math.floor(c.R * 255 + 0.5), SpiritHerbPodMeshBuilder.MIN_SRGB, SpiritHerbPodMeshBuilder.MAX_SRGB),
		math.clamp(math.floor(c.G * 255 + 0.5), SpiritHerbPodMeshBuilder.MIN_SRGB, SpiritHerbPodMeshBuilder.MAX_SRGB),
		math.clamp(math.floor(c.B * 255 + 0.5), SpiritHerbPodMeshBuilder.MIN_SRGB, SpiritHerbPodMeshBuilder.MAX_SRGB),
	}
end

local function fnv1a32(str: string): number
	local h = 2166136261
	for i = 1, #str do
		h = bit32.bxor(h, string.byte(str, i))
		h = (h * 16777619) % 4294967296
	end
	return h
end

local function pickHuskFamily(herbId: string, family: string, rarity: string, seed: number): HuskFamily
	if herbId == DevArsenalConfig.SHINMEI_FRUIT_ID then return "AstrolabeRelic" end
	local l = string.lower(herbId)
	if string.find(l, "ice", 1, true) or string.find(l, "crystal", 1, true) or string.find(l, "diamond", 1, true) or string.find(l, "light", 1, true) or string.find(l, "glass", 1, true) then
		return "FacetedCrystal"
	elseif string.find(l, "phoenix", 1, true) or string.find(l, "falcon", 1, true) or string.find(l, "wing", 1, true) or string.find(l, "wind", 1, true) or string.find(l, "pteranodon", 1, true) then
		return "WingedSeed"
	elseif string.find(l, "dark", 1, true) or string.find(l, "shadow", 1, true) or string.find(l, "gravity", 1, true) or string.find(l, "void", 1, true) or string.find(l, "quake", 1, true) then
		return "ObsidianGeode"
	elseif string.find(l, "spike", 1, true) or string.find(l, "magma", 1, true) or string.find(l, "flame", 1, true) or string.find(l, "bomb", 1, true) or string.find(l, "rhino", 1, true) then
		return "SpikedBurr"
	elseif string.find(l, "golden", 1, true) or string.find(l, "crown", 1, true) or string.find(l, "dragon", 1, true) or string.find(l, "gate", 1, true) then
		return "AstrolabeRelic"
	elseif string.find(l, "lotus", 1, true) or string.find(l, "bloom", 1, true) or string.find(l, "petal", 1, true) or string.find(l, "leaf", 1, true) or string.find(l, "heal", 1, true) then
		return "LotusCalyx"
	elseif string.find(l, "soul", 1, true) or string.find(l, "spirit", 1, true) or string.find(l, "lantern", 1, true) or string.find(l, "surge", 1, true) then
		return "LanternCage"
	elseif string.find(l, "bell", 1, true) or string.find(l, "sound", 1, true) or string.find(l, "echo", 1, true) or string.find(l, "calm", 1, true) then
		return "BellOrchid"
	elseif family == "Beast" then
		local beastPool: { HuskFamily } = { "CrownFig", "SegmentedPod", "SpikedBurr", "RibbedGourd" }
		return beastPool[(seed % #beastPool) + 1]
	elseif rarity == "Mythical" or rarity == "Legendary" then
		local highPool: { HuskFamily } = { "AstrolabeRelic", "LanternCage", "LotusCalyx", "FacetedCrystal" }
		return highPool[(seed % #highPool) + 1]
	end
	return SpiritHerbPodMeshBuilder.HUSK_FAMILIES[(seed % #SpiritHerbPodMeshBuilder.HUSK_FAMILIES) + 1]
end

local function resolveCrownTier(rarity: string, isDev: boolean): CrownTier
	if isDev then return "Developer" end
	if rarity == "Mythical" then return "Mythical" end
	if rarity == "Legendary" then return "Legendary" end
	if rarity == "Rare" then return "Rare" end
	if rarity == "Uncommon" then return "Uncommon" end
	return "Common"
end

local specCache: { [string]: PodSpec } = {}
local meshCache: { [string]: SdfDetailPrimitives.MeshData } = {}

function SpiritHerbPodMeshBuilder.getAllPodIds(): { string }
	local out: { string } = table.create(#SpiritHerbRegistry.ALL + 1) :: { string }
	for i, def in ipairs(SpiritHerbRegistry.ALL) do
		out[i] = def.id
	end
	table.insert(out, DevArsenalConfig.SHINMEI_FRUIT_ID)
	return out
end

function SpiritHerbPodMeshBuilder.getPodSpec(herbId: string): PodSpec
	local cached = specCache[herbId]
	if cached then return cached end

	local seed = fnv1a32(herbId)
	local isDev = (herbId == DevArsenalConfig.SHINMEI_FRUIT_ID)
	local displayName: string
	local rarity: string
	local family: string
	local primaryCol: Color3
	local accentCol: Color3

	if isDev then
		local devDef = DevArsenalConfig.SHINMEI_FRUIT_DEF
		displayName = devDef.name
		rarity = devDef.rarity
		family = "Developer"
		primaryCol = clampPodColor(devDef.primaryColor)
		accentCol = clampPodColor(devDef.accentColor)
	else
		local def = SpiritHerbRegistry.get(herbId)
		if def then
			displayName = def.name
			rarity = def.rarity
			family = def.family
			primaryCol = clampPodColor(def.color)
			accentCol = clampPodColor(def.accentColor)
		else
			displayName = herbId
			rarity = "Common"
			family = "Special"
			primaryCol = Color3.fromRGB(118, 156, 122)
			accentCol = Color3.fromRGB(178, 148, 82)
		end
	end

	local huskFamily = pickHuskFamily(herbId, family, rarity, seed)
	local crownTier = resolveCrownTier(rarity, isDev)
	local ribCount = 5 + (seed % 7) -- 5..11 distinct ribs/facets
	local radius = 0.88 + ((seed % 19) * 0.012)
	local aspectY = 0.94 + (((math.floor(seed / 19)) % 17) * 0.022)
	local lobeDepth = 0.065 + (((math.floor(seed / 313)) % 9) * 0.011)
	local stemTiltDeg = -18 + ((math.floor(seed / 7919)) % 37)

	local spec: PodSpec = {
		herbId = herbId,
		displayName = displayName,
		rarity = rarity,
		family = family,
		huskFamily = huskFamily,
		crownTier = crownTier,
		seed = seed,
		radius = radius,
		aspectY = aspectY,
		ribCount = ribCount,
		lobeDepth = lobeDepth,
		stemTiltDeg = stemTiltDeg,
		primaryColor = primaryCol,
		accentColor = accentCol,
		brassColor = CROWN_BRASS_COLORS[crownTier],
		materialPreset = FAMILY_MATERIAL_PRESETS[huskFamily],
		triBudget = SpiritHerbPodMeshBuilder.MAX_POD_TRIS,
		isDeveloperExclusive = isDev,
	}
	specCache[herbId] = spec
	return spec
end

-- Deterministic pure-Luau SDF field for each of the 12 botanical/occult husk families.
-- Strictly zero anime curl motifs; relies on fluted ribs, faceted planes, sepals, and brass astrolabe rings.
local function makeHuskSdf(spec: PodSpec): SdfDetailPrimitives.SdfFn
	local r = spec.radius
	local ay = spec.aspectY
	local ribs = spec.ribCount
	local depth = spec.lobeDepth
	local hf = spec.huskFamily
	local phase = (spec.seed % 360) * (math.pi / 180)

	if hf == "FacetedCrystal" then
		return function(x: number, y: number, z: number): number
			local ang = math.atan2(z, x) + phase
			local facet = math.abs(math.cos(ang * (ribs * 0.5)))
			local prism = SdfDetailPrimitives.sdfEllipsoid(x, y, z, r * (0.86 - facet * 0.12), r * ay * 1.18, r * (0.86 - facet * 0.12))
			local crownCap = SdfDetailPrimitives.sdfBox(x, y - r * 0.15, z, r * 0.62, r * ay * 0.88, r * 0.62, 0.12 * r)
			return SdfDetailPrimitives.smax(prism, crownCap - 0.18 * r, 0.08 * r)
		end
	elseif hf == "LotusCalyx" then
		return function(x: number, y: number, z: number): number
			local ang = math.atan2(z, x) + phase
			local core = SdfDetailPrimitives.sdfEllipsoid(x, y, z, r * 0.82, r * ay * 0.96, r * 0.82)
			local petalFlare = math.max(0, -y / (r * ay)) * 0.24 * r
			local petal = math.cos(ang * ribs) * (depth * 1.35 * r + petalFlare)
			return core + petal * 0.72
		end
	elseif hf == "SegmentedPod" then
		return function(x: number, y: number, z: number): number
			local core = SdfDetailPrimitives.sdfCapsule(x, y, z, 0, -r * ay * 0.65, 0, 0, r * ay * 0.65, 0, r * 0.68)
			local bands = math.cos((y / math.max(0.2, r * ay)) * math.pi * 3.0) * (depth * 0.95 * r)
			local flutes = math.cos((math.atan2(z, x) + phase) * (ribs - 1)) * (depth * 0.55 * r)
			return core + bands + flutes
		end
	elseif hf == "LanternCage" then
		return function(x: number, y: number, z: number): number
			local body = SdfDetailPrimitives.sdfEllipsoid(x, y, z, r * 0.90, r * ay * 0.95, r * 0.90)
			local ring = SdfDetailPrimitives.sdfTorus(x, y, z, r * 0.88, r * 0.14)
			local ribsTerm = math.abs(math.cos((math.atan2(z, x) + phase) * (ribs * 0.5))) * depth * 0.95 * r
			return SdfDetailPrimitives.smin(body + ribsTerm, ring, 0.12 * r)
		end
	elseif hf == "SpikedBurr" then
		return function(x: number, y: number, z: number): number
			local core = SdfDetailPrimitives.sdfSphere(x, y, z, 0, 0, 0, r * 0.86)
			local ang = math.atan2(z, x) + phase
			local elev = math.atan2(y, math.sqrt(x * x + z * z) + 1e-4)
			local studs = math.cos(ang * ribs) * math.cos(elev * 4.0) * (depth * 1.45 * r)
			return core - math.max(0, studs)
		end
	elseif hf == "TriLobeBerry" then
		return function(x: number, y: number, z: number): number
			local off = r * 0.34
			local b1 = SdfDetailPrimitives.sdfSphere(x, y, z, off, -r * 0.12, 0, r * 0.62)
			local b2 = SdfDetailPrimitives.sdfSphere(x, y, z, -off * 0.5, -r * 0.12, off * 0.866, r * 0.62)
			local b3 = SdfDetailPrimitives.sdfSphere(x, y, z, -off * 0.5, -r * 0.12, -off * 0.866, r * 0.62)
			local top = SdfDetailPrimitives.sdfSphere(x, y, z, 0, r * 0.32, 0, r * 0.56)
			return SdfDetailPrimitives.smin(SdfDetailPrimitives.smin(b1, b2, 0.24 * r), SdfDetailPrimitives.smin(b3, top, 0.24 * r), 0.22 * r)
		end
	elseif hf == "ObsidianGeode" then
		return function(x: number, y: number, z: number): number
			local shell = SdfDetailPrimitives.sdfBox(x, y, z, r * 0.84, r * ay * 0.92, r * 0.84, 0.26 * r)
			local cleft = SdfDetailPrimitives.sdfSphere(x, y, z, 0, 0.08 * r, -r * 0.55, r * 0.42)
			return SdfDetailPrimitives.smax(shell, -cleft, 0.10 * r)
		end
	elseif hf == "WingedSeed" then
		return function(x: number, y: number, z: number): number
			local kernel = SdfDetailPrimitives.sdfEllipsoid(x, y, z, r * 0.66, r * ay * 1.08, r * 0.66)
			local finL = SdfDetailPrimitives.sdfBox(x + r * 0.65, y - r * 0.08, z, r * 0.42, r * ay * 0.72, r * 0.12, 0.06 * r)
			local finR = SdfDetailPrimitives.sdfBox(x - r * 0.65, y - r * 0.08, z, r * 0.42, r * ay * 0.72, r * 0.12, 0.06 * r)
			return SdfDetailPrimitives.smin(kernel, math.min(finL, finR), 0.14 * r)
		end
	elseif hf == "BellOrchid" then
		return function(x: number, y: number, z: number): number
			local flare = 1.0 + math.clamp(-y / math.max(0.2, r * ay), -0.35, 0.55) * 0.48
			local bell = SdfDetailPrimitives.sdfEllipsoid(x / flare, y, z / flare, r * 0.78, r * ay * 1.05, r * 0.78)
			local lip = math.cos((math.atan2(z, x) + phase) * 5.0) * (depth * 0.85 * r)
			return bell + lip
		end
	elseif hf == "CrownFig" then
		return function(x: number, y: number, z: number): number
			local taper = 1.0 - math.clamp(y / math.max(0.2, r * ay), -0.4, 0.8) * 0.42
			local body = SdfDetailPrimitives.sdfEllipsoid(x / math.max(0.45, taper), y, z / math.max(0.45, taper), r * 0.88, r * ay * 1.06, r * 0.88)
			local grooves = math.cos((math.atan2(z, x) + phase) * ribs) * (depth * 0.90 * r)
			return body + grooves
		end
	elseif hf == "AstrolabeRelic" then
		return function(x: number, y: number, z: number): number
			local orb = SdfDetailPrimitives.sdfEllipsoid(x, y, z, r * 0.78, r * ay * 0.86, r * 0.78)
			local eqRing = SdfDetailPrimitives.sdfTorus(x, y, z, r * 0.96, r * 0.11)
			local merRing = SdfDetailPrimitives.sdfTorus(y, x, z, r * 0.94, r * 0.09)
			return SdfDetailPrimitives.smin(orb, math.min(eqRing, merRing), 0.10 * r)
		end
	end

	-- Default: RibbedGourd
	return function(x: number, y: number, z: number): number
		local body = SdfDetailPrimitives.sdfEllipsoid(x, y, z, r * 0.92, r * ay * 1.04, r * 0.92)
		local ribsTerm = math.cos((math.atan2(z, x) + phase) * ribs) * (depth * 1.10 * r)
		return body + ribsTerm
	end
end

function SpiritHerbPodMeshBuilder.buildPodMeshData(herbId: string): SdfDetailPrimitives.MeshData
	local cached = meshCache[herbId]
	if cached then return cached end

	local spec = SpiritHerbPodMeshBuilder.getPodSpec(herbId)
	local sdf = makeHuskSdf(spec)
	local r = spec.radius
	local spanXZ = r * 1.38
	local spanY = r * spec.aspectY * 1.42
	local raw = SdfDetailPrimitives.extractSurfaceNets("PodMesh_" .. herbId, sdf, Vector3.new(-spanXZ, -spanY, -spanXZ), Vector3.new(spanXZ, spanY, spanXZ), 8, "herb_ribbed")
	local simplified = SdfDetailPrimitives.simplifyQem(raw, SpiritHerbPodMeshBuilder.MAX_POD_TRIS, 1.40)
	meshCache[herbId] = simplified
	return simplified
end

local function makeMattePart(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = clampPodColor(color)
	p.Material = if material.Name == "Neon" then Enum.Material.SmoothPlastic else material
	if shape then p.Shape = shape end
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.Parent = parent
	return p
end

local function attachCalyxCrown(model: Model, root: BasePart, spec: PodSpec)
	local r = spec.radius
	local topY = r * spec.aspectY * 0.92
	local tier = spec.crownTier
	local brass = spec.brassColor
	local stemCol = if tier == "Developer" then spec.brassColor else Color3.fromRGB(78, 62, 44)

	-- Botanical curved stem (angled deterministically, never a flat cylinder)
	local stemTilt = math.rad(spec.stemTiltDeg)
	local stem = makeMattePart(model, "PodStem", Vector3.new(0.16 * r, 0.52 * r, 0.16 * r), root.CFrame * CFrame.new(0, topY + 0.22 * r, 0) * CFrame.Angles(stemTilt, 0, stemTilt * 0.5), stemCol, Enum.Material.WoodPlanks)
	local stemWeld = Instance.new("WeldConstraint")
	stemWeld.Part0 = root
	stemWeld.Part1 = stem
	stemWeld.Parent = stem

	-- Rarity-scaled calyx petals & Victorian brass astrolabe crown
	local petalCount = if tier == "Common" then 3 elseif tier == "Uncommon" then 4 elseif tier == "Rare" then 5 elseif tier == "Legendary" then 6 elseif tier == "Mythical" then 8 else 8

	local petalMat = if tier == "Common" then Enum.Material.LeafyGrass else Enum.Material.Metal
	local petalCol = if tier == "Common" then Color3.fromRGB(74, 118, 68) else brass

	for i = 1, petalCount do
		local ang = ((i - 1) / petalCount) * math.pi * 2
		local radial = r * 0.42
		local leafCf = root.CFrame * CFrame.new(math.cos(ang) * radial, topY, math.sin(ang) * radial) * CFrame.Angles(0, -ang, math.rad(34))
		local leaf = makeMattePart(model, "CalyxPetal_" .. tostring(i), Vector3.new(0.36 * r, 0.08 * r, 0.22 * r), leafCf, petalCol, petalMat)
		local w = Instance.new("WeldConstraint")
		w.Part0 = root
		w.Part1 = leaf
		w.Parent = leaf
	end

	-- Brass collar ring for Uncommon+
	if tier ~= "Common" then
		local collar =
			makeMattePart(model, "CalyxBrassCollar", Vector3.new(0.14 * r, 0.72 * r, 0.72 * r), root.CFrame * CFrame.new(0, topY - 0.04 * r, 0) * CFrame.Angles(0, 0, math.rad(90)), brass, Enum.Material.Metal, Enum.PartType.Cylinder)
		local cw = Instance.new("WeldConstraint")
		cw.Part0 = root
		cw.Part1 = collar
		cw.Parent = collar
	end

	-- Astrolabe meridian arch for Legendary / Mythical / Developer
	if tier == "Legendary" or tier == "Mythical" or tier == "Developer" then
		local archCount = if tier == "Developer" then 3 elseif tier == "Mythical" then 2 else 1
		for a = 1, archCount do
			local yaw = ((a - 1) / archCount) * math.pi
			local archR = r * (1.06 + (a - 1) * 0.08)
			local segs = 6
			for s = 1, segs do
				local theta = ((s - 0.5) / segs) * math.pi - math.pi * 0.5
				local sx = math.cos(theta) * archR
				local sy = math.sin(theta) * archR * spec.aspectY * 0.96
				local segCf = root.CFrame * CFrame.Angles(0, yaw, 0) * CFrame.new(sx, sy, 0) * CFrame.Angles(0, 0, theta)
				local seg =
					makeMattePart(model, "AstrolabeRing_" .. tostring(a) .. "_" .. tostring(s), Vector3.new(0.08 * r, (math.pi * archR / segs) * 0.92, 0.09 * r), segCf, if a == 2 then spec.accentColor else brass, Enum.Material.Metal)
				local sw = Instance.new("WeldConstraint")
				sw.Part0 = root
				sw.Part1 = seg
				sw.Parent = seg
			end
		end
	end
end

function SpiritHerbPodMeshBuilder.buildPodModel(herbId: string, parent: Instance?): Model
	local spec = SpiritHerbPodMeshBuilder.getPodSpec(herbId)
	local meshData = SpiritHerbPodMeshBuilder.buildPodMeshData(herbId)

	local model = Instance.new("Model")
	model.Name = "SpiritHerbPod_" .. herbId
	model:SetAttribute("PodId", herbId)
	model:SetAttribute("DisplayName", spec.displayName)
	model:SetAttribute("Rarity", spec.rarity)
	model:SetAttribute("HuskFamily", spec.huskFamily)
	model:SetAttribute("CrownTier", spec.crownTier)
	model:SetAttribute("TriCount", #meshData.faces)
	model:SetAttribute("VertexCount", #meshData.vertices)
	model:SetAttribute("DeveloperExclusive", spec.isDeveloperExclusive)

	local huskShape: Enum.PartType = if spec.huskFamily == "FacetedCrystal" or spec.huskFamily == "ObsidianGeode" then Enum.PartType.Block else Enum.PartType.Ball
	local huskMat: Enum.Material = if spec.huskFamily == "FacetedCrystal"
		then Enum.Material.Ice
		elseif spec.huskFamily == "ObsidianGeode" or spec.huskFamily == "SpikedBurr" then Enum.Material.Slate
		elseif spec.huskFamily == "LanternCage" or spec.huskFamily == "AstrolabeRelic" then Enum.Material.Metal
		else Enum.Material.SmoothPlastic

	local body = makeMattePart(model, "PodHuskBody", Vector3.new(spec.radius * 1.85, spec.radius * spec.aspectY * 2.05, spec.radius * 1.85), CFrame.new(), spec.primaryColor, huskMat, huskShape)

	-- Accent rib bands for unmistakable 3D silhouette readability in primitive or frozen mode
	local ribVis = math.min(6, spec.ribCount)
	for i = 1, ribVis do
		local ang = ((i - 1) / ribVis) * math.pi * 2
		local rDist = spec.radius * 0.86
		local rib = makeMattePart(
			model,
			"HuskRib_" .. tostring(i),
			Vector3.new(0.20 * spec.radius, spec.radius * spec.aspectY * 1.62, 0.24 * spec.radius),
			CFrame.new(math.cos(ang) * rDist, 0, math.sin(ang) * rDist) * CFrame.Angles(0, -ang, 0),
			spec.accentColor,
			Enum.Material.SmoothPlastic
		)
		local rw = Instance.new("WeldConstraint")
		rw.Part0 = body
		rw.Part1 = rib
		rw.Parent = rib
	end

	attachCalyxCrown(model, body, spec)
	model.PrimaryPart = body
	if parent then model.Parent = parent end
	return model
end

function SpiritHerbPodMeshBuilder.exportPodDescriptor(herbId: string): PodExportDescriptor
	local spec = SpiritHerbPodMeshBuilder.getPodSpec(herbId)
	local mesh = SpiritHerbPodMeshBuilder.buildPodMeshData(herbId)
	return {
		herbId = spec.herbId,
		displayName = spec.displayName,
		rarity = spec.rarity,
		family = spec.family,
		huskFamily = spec.huskFamily,
		crownTier = spec.crownTier,
		radius = spec.radius,
		aspectY = spec.aspectY,
		ribCount = spec.ribCount,
		stemTiltDeg = spec.stemTiltDeg,
		primaryRgb = colorToRgb255(spec.primaryColor),
		accentRgb = colorToRgb255(spec.accentColor),
		brassRgb = colorToRgb255(spec.brassColor),
		vertexCount = #mesh.vertices,
		triCount = #mesh.faces,
		isDeveloperExclusive = spec.isDeveloperExclusive,
	}
end

function SpiritHerbPodMeshBuilder.verifyAll114Pods(): PodVerificationReport
	local ids = SpiritHerbPodMeshBuilder.getAllPodIds()
	local passed = 0
	local maxTris = 0
	local seenFamilies: { [string]: boolean } = {}
	local failed: { string } = {}

	for _, id in ipairs(ids) do
		local spec = SpiritHerbPodMeshBuilder.getPodSpec(id)
		local mesh = SpiritHerbPodMeshBuilder.buildPodMeshData(id)
		local tris = #mesh.faces
		maxTris = math.max(maxTris, tris)
		seenFamilies[spec.huskFamily] = true
		if tris > 0 and tris < 450 and #mesh.vertices >= 4 then
			passed += 1
		else
			table.insert(failed, id .. " (tris=" .. tostring(tris) .. ")")
		end
	end

	local distinctCount = 0
	for _ in pairs(seenFamilies) do
		distinctCount += 1
	end

	return {
		total = #ids,
		passed = passed,
		maxTris = maxTris,
		distinctHuskFamilies = distinctCount,
		failed = failed,
	}
end

return SpiritHerbPodMeshBuilder
