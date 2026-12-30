--!strict
--!native
-- Deterministic 3D Combat VFX Mesh Builder (< 700 LOC)
-- Generates deterministic 3D mesh specs & pooled matte-PBR assemblies for ALL 32 Combat VFX Suites:
--   * 16 Core Primitives (P01..P16) aligned 1:1 with ExactHitboxSolvers radii
--   * 16 Marquee Set-Pieces aligned 1:1 with MarqueeSetPieceConfig
-- Geometry families: SlashCrescent, ShockwaveRing, FlutedBeamCore, TarotDomainDome, DebrisChunks
-- Strictly LightEmission = 0, 0 Neon, sRGB 35..217, pooled via Workspace:BulkMoveTo.

local Workspace = game:GetService("Workspace")

local SdfDetailPrimitives = require(script.Parent.Parent:WaitForChild("SdfDetailPrimitives"))
local MarqueeSetPieceConfig = require(script.Parent.Parent:WaitForChild("MarqueeSetPieceConfig"))

export type VfxGeometryFamily = "SlashCrescent" | "ShockwaveRing" | "FlutedBeamCore" | "TarotDomainDome" | "DebrisChunks"
export type VfxSuiteCategory = "CorePrimitive" | "MarqueeSetPiece"

export type VfxSuiteSpec = {
	id: string,
	displayName: string,
	category: VfxSuiteCategory,
	geometryFamily: VfxGeometryFamily,
	hitboxShape: "Sphere" | "Box" | "Cone" | "AnnularRing" | "Beam" | "Dome",
	radius: number,
	height: number,
	length: number,
	angleDeg: number,
	innerRadius: number,
	primaryColor: Color3,
	accentColor: Color3,
	transparency: number,
	lightEmission: number, -- Strictly 0
	triBudget: number,
}

export type VfxSuiteExportDescriptor = {
	id: string,
	displayName: string,
	category: VfxSuiteCategory,
	geometryFamily: VfxGeometryFamily,
	hitboxShape: string,
	radius: number,
	height: number,
	length: number,
	angleDeg: number,
	primaryRgb: { number },
	accentRgb: { number },
	lightEmission: number,
	vertexCount: number,
	triCount: number,
}

export type VfxVerificationReport = {
	total: number,
	passed: number,
	maxTris: number,
	failed: { string },
}

local CombatVfxMeshBuilder = {}

CombatVfxMeshBuilder.MAX_VFX_TRIS = 480
CombatVfxMeshBuilder.CONE_STANDARD_RADIUS = 22.0
CombatVfxMeshBuilder.CONE_STANDARD_ANGLE_DEG = 75.0
CombatVfxMeshBuilder.ANNULAR_RING_HEIGHT = 3.2
CombatVfxMeshBuilder.MAX_CHAINED_BEAM_LENGTH = 1000.0
CombatVfxMeshBuilder.LIGHT_EMISSION = 0

local MIN_SRGB = 35
local MAX_SRGB = 217

local function rgb(r: number, g: number, b: number): Color3 return Color3.fromRGB(math.clamp(r, MIN_SRGB, MAX_SRGB), math.clamp(g, MIN_SRGB, MAX_SRGB), math.clamp(b, MIN_SRGB, MAX_SRGB)) end

local function clampColor(c: Color3): Color3
	local lo, hi = MIN_SRGB / 255, MAX_SRGB / 255
	return Color3.new(math.clamp(c.R, lo, hi), math.clamp(c.G, lo, hi), math.clamp(c.B, lo, hi))
end

local function toRgb255(c: Color3): { number }
	return {
		math.clamp(math.floor(c.R * 255 + 0.5), MIN_SRGB, MAX_SRGB),
		math.clamp(math.floor(c.G * 255 + 0.5), MIN_SRGB, MAX_SRGB),
		math.clamp(math.floor(c.B * 255 + 0.5), MIN_SRGB, MAX_SRGB),
	}
end

-- 16 Core Combat Primitives (P01..P16) aligned 1:1 with ExactHitboxSolvers radii
local CORE_PRIMITIVE_SPECS: { VfxSuiteSpec } = {
	{
		id = "P01_WindupTelegraph",
		displayName = "P01 Windup Telegraph",
		category = "CorePrimitive",
		geometryFamily = "ShockwaveRing",
		hitboxShape = "AnnularRing",
		radius = 12.0,
		height = 3.2,
		length = 12.0,
		angleDeg = 360,
		innerRadius = 8.4,
		primaryColor = rgb(212, 168, 72),
		accentColor = rgb(186, 128, 52),
		transparency = 0.34,
		lightEmission = 0,
		triBudget = 360,
	},
	{
		id = "P02_DashAfterimage",
		displayName = "P02 Dash Afterimage",
		category = "CorePrimitive",
		geometryFamily = "SlashCrescent",
		hitboxShape = "Box",
		radius = 6.0,
		height = 5.5,
		length = 28.0,
		angleDeg = 45,
		innerRadius = 0,
		primaryColor = rgb(116, 168, 196),
		accentColor = rgb(184, 206, 214),
		transparency = 0.42,
		lightEmission = 0,
		triBudget = 320,
	},
	{
		id = "P03_SlashCrescent",
		displayName = "P03 Slash Crescent",
		category = "CorePrimitive",
		geometryFamily = "SlashCrescent",
		hitboxShape = "Cone",
		radius = 14.0,
		height = 2.8,
		length = 14.0,
		angleDeg = 75,
		innerRadius = 7.5,
		primaryColor = rgb(206, 196, 174),
		accentColor = rgb(174, 146, 86),
		transparency = 0.24,
		lightEmission = 0,
		triBudget = 360,
	},
	{
		id = "P04_AoeShockwaveRing",
		displayName = "P04 AoE Shockwave Ring",
		category = "CorePrimitive",
		geometryFamily = "ShockwaveRing",
		hitboxShape = "AnnularRing",
		radius = 20.0,
		height = 3.2,
		length = 20.0,
		angleDeg = 360,
		innerRadius = 14.2,
		primaryColor = rgb(188, 174, 148),
		accentColor = rgb(124, 114, 102),
		transparency = 0.26,
		lightEmission = 0,
		triBudget = 380,
	},
	{
		id = "P05_ProjectileBolt",
		displayName = "P05 Projectile Bolt",
		category = "CorePrimitive",
		geometryFamily = "FlutedBeamCore",
		hitboxShape = "Sphere",
		radius = 3.5,
		height = 3.5,
		length = 11.0,
		angleDeg = 30,
		innerRadius = 0,
		primaryColor = rgb(88, 172, 204),
		accentColor = rgb(192, 208, 214),
		transparency = 0.20,
		lightEmission = 0,
		triBudget = 320,
	},
	{
		id = "P06_FlutedBeamCore",
		displayName = "P06 Fluted Beam Core",
		category = "CorePrimitive",
		geometryFamily = "FlutedBeamCore",
		hitboxShape = "Beam",
		radius = 5.5,
		height = 5.5,
		length = 96.0,
		angleDeg = 18,
		innerRadius = 0,
		primaryColor = rgb(210, 174, 78),
		accentColor = rgb(196, 128, 62),
		transparency = 0.22,
		lightEmission = 0,
		triBudget = 420,
	},
	{
		id = "P07_ConeCleaver",
		displayName = "P07 Cone Cleaver",
		category = "CorePrimitive",
		geometryFamily = "SlashCrescent",
		hitboxShape = "Cone",
		radius = 22.0,
		height = 4.2,
		length = 22.0,
		angleDeg = 75,
		innerRadius = 8.0,
		primaryColor = rgb(188, 72, 66),
		accentColor = rgb(210, 152, 74),
		transparency = 0.24,
		lightEmission = 0,
		triBudget = 380,
	},
	{
		id = "P08_TetherChain",
		displayName = "P08 Tether Chain",
		category = "CorePrimitive",
		geometryFamily = "FlutedBeamCore",
		hitboxShape = "Beam",
		radius = 2.4,
		height = 2.4,
		length = 48.0,
		angleDeg = 15,
		innerRadius = 0,
		primaryColor = rgb(146, 124, 186),
		accentColor = rgb(194, 176, 212),
		transparency = 0.28,
		lightEmission = 0,
		triBudget = 320,
	},
	{
		id = "P09_TrapSigil",
		displayName = "P09 Trap Sigil",
		category = "CorePrimitive",
		geometryFamily = "ShockwaveRing",
		hitboxShape = "AnnularRing",
		radius = 14.0,
		height = 3.2,
		length = 14.0,
		angleDeg = 360,
		innerRadius = 10.2,
		primaryColor = rgb(164, 92, 138),
		accentColor = rgb(202, 174, 118),
		transparency = 0.30,
		lightEmission = 0,
		triBudget = 360,
	},
	{
		id = "P10_BuffAuraRing",
		displayName = "P10 Buff Aura Ring",
		category = "CorePrimitive",
		geometryFamily = "ShockwaveRing",
		hitboxShape = "AnnularRing",
		radius = 10.0,
		height = 3.2,
		length = 10.0,
		angleDeg = 360,
		innerRadius = 7.2,
		primaryColor = rgb(198, 174, 88),
		accentColor = rgb(124, 184, 146),
		transparency = 0.32,
		lightEmission = 0,
		triBudget = 340,
	},
	{
		id = "P11_DebuffShackle",
		displayName = "P11 Debuff Shackle",
		category = "CorePrimitive",
		geometryFamily = "DebrisChunks",
		hitboxShape = "Sphere",
		radius = 9.0,
		height = 6.5,
		length = 9.0,
		angleDeg = 360,
		innerRadius = 4.5,
		primaryColor = rgb(78, 72, 98),
		accentColor = rgb(142, 118, 168),
		transparency = 0.22,
		lightEmission = 0,
		triBudget = 360,
	},
	{
		id = "P12_HealBloomCanopy",
		displayName = "P12 Heal Bloom Canopy",
		category = "CorePrimitive",
		geometryFamily = "TarotDomainDome",
		hitboxShape = "Dome",
		radius = 18.0,
		height = 12.0,
		length = 18.0,
		angleDeg = 360,
		innerRadius = 0,
		primaryColor = rgb(92, 178, 134),
		accentColor = rgb(206, 194, 128),
		transparency = 0.44,
		lightEmission = 0,
		triBudget = 420,
	},
	{
		id = "P13_KnockbackDebris",
		displayName = "P13 Knockback Debris",
		category = "CorePrimitive",
		geometryFamily = "DebrisChunks",
		hitboxShape = "Cone",
		radius = 16.0,
		height = 5.0,
		length = 16.0,
		angleDeg = 75,
		innerRadius = 4.0,
		primaryColor = rgb(116, 108, 96),
		accentColor = rgb(86, 78, 70),
		transparency = 0.08,
		lightEmission = 0,
		triBudget = 400,
	},
	{
		id = "P14_DetonateNova",
		displayName = "P14 Detonate Nova",
		category = "CorePrimitive",
		geometryFamily = "ShockwaveRing",
		hitboxShape = "Sphere",
		radius = 24.0,
		height = 3.2,
		length = 24.0,
		angleDeg = 360,
		innerRadius = 15.0,
		primaryColor = rgb(198, 96, 56),
		accentColor = rgb(214, 172, 82),
		transparency = 0.24,
		lightEmission = 0,
		triBudget = 420,
	},
	{
		id = "P15_CounterWardDome",
		displayName = "P15 Counter Ward Dome",
		category = "CorePrimitive",
		geometryFamily = "TarotDomainDome",
		hitboxShape = "Dome",
		radius = 14.0,
		height = 10.0,
		length = 14.0,
		angleDeg = 360,
		innerRadius = 0,
		primaryColor = rgb(104, 156, 204),
		accentColor = rgb(208, 198, 156),
		transparency = 0.42,
		lightEmission = 0,
		triBudget = 400,
	},
	{
		id = "P16_TarotDomainDome",
		displayName = "P16 Tarot Domain Dome",
		category = "CorePrimitive",
		geometryFamily = "TarotDomainDome",
		hitboxShape = "Dome",
		radius = 34.0,
		height = 24.0,
		length = 34.0,
		angleDeg = 360,
		innerRadius = 0,
		primaryColor = rgb(128, 104, 176),
		accentColor = rgb(206, 178, 94),
		transparency = 0.48,
		lightEmission = 0,
		triBudget = 460,
	},
}

local MARQUEE_GEOM_MAP: { [string]: { family: VfxGeometryFamily, shape: "Sphere" | "Box" | "Cone" | "AnnularRing" | "Beam" | "Dome" } } = {
	SpatialDome = { family = "TarotDomainDome", shape = "Dome" },
	TwoWayPortal = { family = "ShockwaveRing", shape = "AnnularRing" },
	GiantShockwave = { family = "ShockwaveRing", shape = "AnnularRing" },
	SplineFlight = { family = "FlutedBeamCore", shape = "Beam" },
	FractureTidal = { family = "DebrisChunks", shape = "Box" },
	GravityMeteor = { family = "DebrisChunks", shape = "Sphere" },
	WheelBarrage = { family = "ShockwaveRing", shape = "AnnularRing" },
	AfterimagePounce = { family = "SlashCrescent", shape = "Cone" },
	HealGlideRebirth = { family = "TarotDomainDome", shape = "Dome" },
	TemporalRewind = { family = "ShockwaveRing", shape = "AnnularRing" },
	CorridorStarCage = { family = "TarotDomainDome", shape = "Dome" },
	StealthDomain = { family = "TarotDomainDome", shape = "Dome" },
	LawPillarsBeam = { family = "FlutedBeamCore", shape = "Beam" },
	CycloneChainLightning = { family = "FlutedBeamCore", shape = "Beam" },
	SunPillarLance = { family = "FlutedBeamCore", shape = "Beam" },
	MistDecoySwap = { family = "TarotDomainDome", shape = "Sphere" },
}

local SUITES_BY_ID: { [string]: VfxSuiteSpec } = {}
local CORE_IDS: { string } = {}
local MARQUEE_IDS: { string } = {}
local ALL_IDS: { string } = {}

for _, spec in ipairs(CORE_PRIMITIVE_SPECS) do
	SUITES_BY_ID[spec.id] = spec
	table.insert(CORE_IDS, spec.id)
	table.insert(ALL_IDS, spec.id)
end

for _, mId in ipairs(MarqueeSetPieceConfig.ALL_IDS) do
	local mSpec = MarqueeSetPieceConfig.getSetPiece(mId)
	if mSpec then
		local mapped = MARQUEE_GEOM_MAP[mSpec.kind] or { family = "TarotDomainDome" :: VfxGeometryFamily, shape = "Dome" :: "Dome" }
		local beamLen = mSpec.params.beamLength or mSpec.params.lanceLength or mSpec.params.strafeLength or mSpec.params.waveLength or (mSpec.radius * 2)
		local vSpec: VfxSuiteSpec = {
			id = mSpec.id,
			displayName = mSpec.displayName,
			category = "MarqueeSetPiece",
			geometryFamily = mapped.family,
			hitboxShape = mapped.shape,
			radius = mSpec.radius,
			height = if mapped.shape == "AnnularRing" then CombatVfxMeshBuilder.ANNULAR_RING_HEIGHT else math.max(6.0, mSpec.radius * 0.65),
			length = math.min(CombatVfxMeshBuilder.MAX_CHAINED_BEAM_LENGTH, beamLen),
			angleDeg = if mapped.shape == "Cone" then CombatVfxMeshBuilder.CONE_STANDARD_ANGLE_DEG else 360,
			innerRadius = if mapped.shape == "AnnularRing" then mSpec.radius * 0.68 else 0,
			primaryColor = clampColor(mSpec.color),
			accentColor = clampColor(mSpec.accentColor),
			transparency = if mapped.family == "TarotDomainDome" then 0.46 elseif mapped.family == "DebrisChunks" then 0.08 else 0.26,
			lightEmission = 0,
			triBudget = CombatVfxMeshBuilder.MAX_VFX_TRIS,
		}
		SUITES_BY_ID[vSpec.id] = vSpec
		table.insert(MARQUEE_IDS, vSpec.id)
		table.insert(ALL_IDS, vSpec.id)
	end
end

CombatVfxMeshBuilder.CORE_PRIMITIVE_IDS = CORE_IDS
CombatVfxMeshBuilder.MARQUEE_SUITE_IDS = MARQUEE_IDS
CombatVfxMeshBuilder.ALL_SUITE_IDS = ALL_IDS

local meshCache: { [string]: SdfDetailPrimitives.MeshData } = {}
local pooledModels: { [string]: { Model } } = {}

function CombatVfxMeshBuilder.getSuiteSpec(suiteId: string): VfxSuiteSpec? return SUITES_BY_ID[suiteId] end

local function makeVfxSdf(spec: VfxSuiteSpec): SdfDetailPrimitives.SdfFn
	local gf = spec.geometryFamily
	if gf == "SlashCrescent" then
		return function(x: number, y: number, z: number): number
			local outer = SdfDetailPrimitives.sdfTorus(x, y, z, 1.0, 0.22)
			local cut = z + 0.18
			local taper = math.abs(y) - 0.16
			return SdfDetailPrimitives.smax(outer, math.max(cut, taper), 0.06)
		end
	elseif gf == "ShockwaveRing" then
		return function(x: number, y: number, z: number): number
			local ring = SdfDetailPrimitives.sdfTorus(x, y, z, 1.0, 0.18)
			local flute = math.cos(math.atan2(z, x) * 10.0) * 0.04
			return ring + flute
		end
	elseif gf == "FlutedBeamCore" then
		return function(x: number, y: number, z: number): number
			local core = SdfDetailPrimitives.sdfCapsule(x, y, z, 0, 0, -1.25, 0, 0, 1.25, 0.42)
			local flute = math.cos(math.atan2(y, x) * 6.0) * 0.06
			return core + flute
		end
	elseif gf == "TarotDomainDome" then
		return function(x: number, y: number, z: number): number
			local outer = SdfDetailPrimitives.sdfSphere(x, y, z, 0, 0, 0, 1.08)
			local inner = SdfDetailPrimitives.sdfSphere(x, y, z, 0, 0, 0, 0.90)
			local shell = math.max(outer, -inner)
			local groundClip = -y
			return math.max(shell, groundClip)
		end
	end

	-- DebrisChunks: faceted cluster of 3 basalt slabs
	return function(x: number, y: number, z: number): number
		local c1 = SdfDetailPrimitives.sdfBox(x - 0.35, y, z + 0.15, 0.48, 0.36, 0.42, 0.06)
		local c2 = SdfDetailPrimitives.sdfBox(x + 0.42, y - 0.10, z - 0.22, 0.38, 0.44, 0.36, 0.06)
		local c3 = SdfDetailPrimitives.sdfBox(x, y + 0.22, z + 0.42, 0.34, 0.30, 0.38, 0.05)
		return math.min(c1, math.min(c2, c3))
	end
end

function CombatVfxMeshBuilder.buildSuiteMeshData(suiteId: string): SdfDetailPrimitives.MeshData
	local cached = meshCache[suiteId]
	if cached then return cached end

	local spec = SUITES_BY_ID[suiteId] or CORE_PRIMITIVE_SPECS[1]
	local sdf = makeVfxSdf(spec)
	local trim: SdfDetailPrimitives.TrimRegion = if spec.geometryFamily == "DebrisChunks" then "stone" elseif spec.geometryFamily == "TarotDomainDome" then "brass" else "lantern_glass"

	local raw = SdfDetailPrimitives.extractSurfaceNets("VfxMesh_" .. spec.id, sdf, Vector3.new(-1.45, -1.45, -1.55), Vector3.new(1.45, 1.45, 1.55), 8, trim)
	local simplified = SdfDetailPrimitives.simplifyQem(raw, spec.triBudget, 1.45)
	meshCache[suiteId] = simplified
	return simplified
end

local function makeVfxPart(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material, trans: number, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = clampColor(color)
	p.Material = if mat.Name == "Neon" then Enum.Material.SmoothPlastic else mat
	p.Transparency = math.clamp(trans, 0, 0.92)
	if shape then p.Shape = shape end
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Massless = true
	p:SetAttribute("LightEmission", 0)
	p.Parent = parent
	return p
end

function CombatVfxMeshBuilder.buildSuiteModel(suiteId: string, origin: CFrame?, parent: Instance?): Model
	local spec = SUITES_BY_ID[suiteId] or CORE_PRIMITIVE_SPECS[1]
	local meshData = CombatVfxMeshBuilder.buildSuiteMeshData(spec.id)
	local baseCf = origin or CFrame.new()

	local model = Instance.new("Model")
	model.Name = "VfxSuite_" .. spec.id
	model:SetAttribute("VfxSuiteId", spec.id)
	model:SetAttribute("VfxGeometryFamily", spec.geometryFamily)
	model:SetAttribute("HitboxShape", spec.hitboxShape)
	model:SetAttribute("HitboxRadius", spec.radius)
	model:SetAttribute("HitboxHeight", spec.height)
	model:SetAttribute("LightEmission", 0)
	model:SetAttribute("TriCount", #meshData.faces)

	local r = math.max(1.0, spec.radius)
	local root: Part

	if spec.geometryFamily == "SlashCrescent" then
		root = makeVfxPart(model, "CrescentCore", Vector3.new(r * 1.45, math.max(0.45, spec.height * 0.32), r * 0.42), baseCf * CFrame.new(0, 1.5, -r * 0.55), spec.primaryColor, Enum.Material.Glass, spec.transparency)
		makeVfxPart(
			model,
			"CrescentWingL",
			Vector3.new(r * 0.72, math.max(0.32, spec.height * 0.24), r * 0.30),
			baseCf * CFrame.new(-r * 0.62, 1.5, -r * 0.32) * CFrame.Angles(0, math.rad(32), 0),
			spec.accentColor,
			Enum.Material.SmoothPlastic,
			spec.transparency + 0.08
		)
		makeVfxPart(
			model,
			"CrescentWingR",
			Vector3.new(r * 0.72, math.max(0.32, spec.height * 0.24), r * 0.30),
			baseCf * CFrame.new(r * 0.62, 1.5, -r * 0.32) * CFrame.Angles(0, math.rad(-32), 0),
			spec.accentColor,
			Enum.Material.SmoothPlastic,
			spec.transparency + 0.08
		)
	elseif spec.geometryFamily == "ShockwaveRing" then
		root = makeVfxPart(
			model,
			"ShockwaveHub",
			Vector3.new(spec.height * 0.22, r * 2.0, r * 2.0),
			baseCf * CFrame.new(0, spec.height * 0.5, 0) * CFrame.Angles(0, 0, math.rad(90)),
			spec.primaryColor,
			Enum.Material.SmoothPlastic,
			math.min(0.82, spec.transparency + 0.35),
			Enum.PartType.Cylinder
		)
		local segs = 12
		local segW = (2 * math.pi * r / segs) * 0.94
		for i = 1, segs do
			local ang = ((i - 1) / segs) * math.pi * 2
			makeVfxPart(
				model,
				"RingSeg_" .. tostring(i),
				Vector3.new(segW, spec.height * 0.42, math.max(0.45, r * 0.14)),
				baseCf * CFrame.new(math.cos(ang) * r, spec.height * 0.5, math.sin(ang) * r) * CFrame.Angles(0, -ang + math.pi * 0.5, 0),
				spec.accentColor,
				Enum.Material.Glass,
				spec.transparency
			)
		end
	elseif spec.geometryFamily == "FlutedBeamCore" then
		local len = math.min(120, math.max(8, spec.length))
		root =
			makeVfxPart(model, "BeamCore", Vector3.new(len, r * 0.72, r * 0.72), baseCf * CFrame.new(0, 2.0, -len * 0.5) * CFrame.Angles(0, math.rad(90), 0), spec.primaryColor, Enum.Material.Glass, spec.transparency, Enum.PartType.Cylinder)
		for i = 1, 4 do
			local ang = ((i - 1) / 4) * math.pi * 2
			makeVfxPart(
				model,
				"BeamFlute_" .. tostring(i),
				Vector3.new(r * 0.22, r * 0.22, len * 0.96),
				baseCf * CFrame.new(math.cos(ang) * r * 0.42, 2.0 + math.sin(ang) * r * 0.42, -len * 0.5),
				spec.accentColor,
				Enum.Material.Metal,
				spec.transparency + 0.06
			)
		end
	elseif spec.geometryFamily == "TarotDomainDome" then
		root = makeVfxPart(model, "DomainShell", Vector3.new(r * 2.0, spec.height * 1.4, r * 2.0), baseCf * CFrame.new(0, spec.height * 0.35, 0), spec.primaryColor, Enum.Material.Glass, math.max(0.42, spec.transparency), Enum.PartType.Ball)
		for i = 1, 8 do
			local ang = ((i - 1) / 8) * math.pi * 2
			makeVfxPart(
				model,
				"DomainPillar_" .. tostring(i),
				Vector3.new(0.65, spec.height * 0.72, 0.65),
				baseCf * CFrame.new(math.cos(ang) * r * 0.94, spec.height * 0.36, math.sin(ang) * r * 0.94),
				spec.accentColor,
				Enum.Material.Metal,
				0.18
			)
		end
	else
		-- DebrisChunks
		root = makeVfxPart(model, "DebrisAnchor", Vector3.new(1.2, 0.4, 1.2), baseCf, spec.primaryColor, Enum.Material.Slate, 0.90)
		for i = 1, 6 do
			local ang = ((i - 1) / 6) * math.pi * 2
			local dist = r * (0.45 + (i % 3) * 0.18)
			makeVfxPart(
				model,
				"DebrisSlab_" .. tostring(i),
				Vector3.new(1.8 + (i % 3) * 0.6, 1.4 + (i % 2) * 0.7, 1.6),
				baseCf * CFrame.new(math.cos(ang) * dist, 0.9 + (i % 3) * 0.4, math.sin(ang) * dist) * CFrame.Angles(math.rad(18 * i), ang, math.rad(12 * i)),
				if i % 2 == 0 then spec.accentColor else spec.primaryColor,
				Enum.Material.Slate,
				spec.transparency
			)
		end
	end

	model.PrimaryPart = root
	if parent then model.Parent = parent end
	return model
end

-- Pooled BulkMoveTo acquisition & release for zero-allocation combat bursts
function CombatVfxMeshBuilder.poolAcquire(suiteId: string, origin: CFrame, parent: Instance?): Model
	local bucket = pooledModels[suiteId]
	if bucket and #bucket > 0 then
		local reused = table.remove(bucket) :: Model
		reused:PivotTo(origin)
		if parent and reused.Parent ~= parent then reused.Parent = parent end
		return reused
	end
	return CombatVfxMeshBuilder.buildSuiteModel(suiteId, origin, parent)
end

function CombatVfxMeshBuilder.poolRelease(suiteId: string, model: Model)
	local bucket = pooledModels[suiteId]
	if not bucket then
		bucket = {}
		pooledModels[suiteId] = bucket
	end
	if #bucket < 12 then
		model:PivotTo(CFrame.new(0, -10000, 0))
		table.insert(bucket, model)
	else
		model:Destroy()
	end
end

function CombatVfxMeshBuilder.bulkMoveActiveParts(parts: { BasePart }, cframes: { CFrame }): boolean
	if #parts == 0 or #parts ~= #cframes then return false end
	local ok = pcall(function() Workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged) end)
	return ok
end

function CombatVfxMeshBuilder.exportSuiteDescriptor(suiteId: string): VfxSuiteExportDescriptor
	local spec = SUITES_BY_ID[suiteId] or CORE_PRIMITIVE_SPECS[1]
	local mesh = CombatVfxMeshBuilder.buildSuiteMeshData(spec.id)
	return {
		id = spec.id,
		displayName = spec.displayName,
		category = spec.category,
		geometryFamily = spec.geometryFamily,
		hitboxShape = spec.hitboxShape,
		radius = spec.radius,
		height = spec.height,
		length = spec.length,
		angleDeg = spec.angleDeg,
		primaryRgb = toRgb255(spec.primaryColor),
		accentRgb = toRgb255(spec.accentColor),
		lightEmission = 0,
		vertexCount = #mesh.vertices,
		triCount = #mesh.faces,
	}
end

function CombatVfxMeshBuilder.verifyAll32Suites(): VfxVerificationReport
	local passed = 0
	local maxTris = 0
	local failed: { string } = {}
	for _, id in ipairs(ALL_IDS) do
		local spec = SUITES_BY_ID[id]
		local mesh = CombatVfxMeshBuilder.buildSuiteMeshData(id)
		local tris = #mesh.faces
		maxTris = math.max(maxTris, tris)
		if spec and spec.lightEmission == 0 and tris > 0 and tris <= CombatVfxMeshBuilder.MAX_VFX_TRIS then
			passed += 1
		else
			table.insert(failed, id)
		end
	end
	return {
		total = #ALL_IDS,
		passed = passed,
		maxTris = maxTris,
		failed = failed,
	}
end

return CombatVfxMeshBuilder
