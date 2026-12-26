--!strict
-- Blender-Free Procedural Roblox-Style 3D Transformation Builder
--   * Zoan Form Toggle: "Base" | "Hybrid" | "FullBeast" with ALL 21 core ZOAN_PROFILES,
--     distinct Hybrid vs. FullBeast silhouettes, Motor6D articulation, CanCollide=false overlays,
--     capped server hurtbox attributes (ServerHurtboxRadius <= 6.5), and clean R15/R6 restore.
--   * Logia Elemental Weapon Limbs: LogiaSword, LogiaSpear, LogiaBigFist (with Buso obsidian #161220 outer shell + glowing core).
--   * Busoshoku Haki Stage 1-5 Progressive Limb Coating (cleanly restores Color/Material/Reflectance on stage 0 / untransform).
--   * Single Priority Highlight per character: TarosCharacterHighlight (Buso Stage 5 > Zoan > Default).
--   * Pathway Sequence 4 Demigod & Sequence 1 Arch-Sequence Aura Rings/Ribbons (offset behind UpperTorso for camera sightlines).
-- Strictly player-avatar transforms (ZERO wild world creatures/animals, ZERO Rock/Mud on BaseParts).

local AssetService = game:GetService("AssetService")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Fruits = Shared:WaitForChild("Fruits")
local PbrPalette = require(Shared:WaitForChild("PbrPalette"))
local DevilFruitRegistry = require(Fruits:WaitForChild("DevilFruitRegistry"))
local DevilFruitTypes = require(Fruits:WaitForChild("DevilFruitTypes"))

export type ZoanForm = "Base" | "Hybrid" | "FullBeast"

export type ZoanProfile = {
	hybridScale: number,
	beastScale: number,
	preservesWeapons: boolean?,
	m1ReachMult: number?,
	drBonus: number?,
	flightBoost: boolean?,
	regenMult: number?,
	speedMult: number?,
}

local ZoanRigBuilder = {}

-- All 21 Core Zoan Profiles (10 Common/Uncommon + 2 Rare + 9 Legendary/Mythical)
ZoanRigBuilder.ZOAN_PROFILES = {
	rabbit = { hybridScale = 1.08, beastScale = 1.45, speedMult = 1.15 },
	lion = { hybridScale = 1.18, beastScale = 1.65 },
	falcon = { hybridScale = 1.14, beastScale = 1.60, flightBoost = true },
	mole = { hybridScale = 1.12, beastScale = 1.55, drBonus = 0.14 },
	turtle = { hybridScale = 1.20, beastScale = 1.75, drBonus = 0.28 },
	axolotl = { hybridScale = 1.10, beastScale = 1.48, regenMult = 1.25 },
	bison = { hybridScale = 1.25, beastScale = 2.00, drBonus = 0.18 },
	giraffe = { hybridScale = 1.24, beastScale = 2.15, m1ReachMult = 1.25 },
	rhino = { hybridScale = 1.26, beastScale = 2.05, drBonus = 0.24 },
	elephant = { hybridScale = 1.32, beastScale = 2.25, drBonus = 0.26 },
	serpent = { hybridScale = 1.16, beastScale = 1.80, m1ReachMult = 1.18 },
	hatching = { hybridScale = 1.15, beastScale = 1.70, speedMult = 1.10 },
	human = { hybridScale = 1.22, beastScale = 2.15, preservesWeapons = true, m1ReachMult = 1.35, drBonus = 0.15 },
	buddha = { hybridScale = 1.65, beastScale = 3.20, preservesWeapons = true, m1ReachMult = 2.6, drBonus = 0.35 },
	phoenix = { hybridScale = 1.15, beastScale = 1.90, flightBoost = true, regenMult = 1.35 },
	allosaurus = { hybridScale = 1.22, beastScale = 2.10, drBonus = 0.16 },
	pteranodon = { hybridScale = 1.18, beastScale = 1.95, flightBoost = true },
	brachiosaurus = { hybridScale = 1.34, beastScale = 2.65, drBonus = 0.25, m1ReachMult = 1.45 },
	mammoth = { hybridScale = 1.30, beastScale = 2.35, drBonus = 0.30 },
	leopard = { hybridScale = 1.18, beastScale = 1.55, speedMult = 1.28 },
	azure_dragon = { hybridScale = 1.25, beastScale = 2.60, flightBoost = true, drBonus = 0.22 },
} :: { [string]: ZoanProfile }

local DEFAULT_ZOAN_PROFILE: ZoanProfile = {
	hybridScale = 1.18,
	beastScale = 1.75,
	drBonus = 0.12,
}

local BUSO_OBSIDIAN_COLOR = Color3.fromRGB(22, 18, 32) -- #161220
local MAX_SERVER_HURTBOX_RADIUS = 6.5
local MAX_SERVER_HURTBOX_HEIGHT = 14.0
local CHARACTER_HIGHLIGHT_NAME = "TarosCharacterHighlight"
local LEGACY_HIGHLIGHT_NAMES = { "TarosHakiHighlight", "TarosBusoStage5Rim", "ZoanHighlight" }

local R15_SCALE_NAMES = { "BodyHeightScale", "BodyWidthScale", "BodyDepthScale", "HeadScale" }
local R6_PART_NAMES = { "Torso", "Head", "Left Arm", "Right Arm", "Left Leg", "Right Leg" }

local savedR15Scales: { [Model]: { [string]: number } } = setmetatable({}, { __mode = "k" }) :: any
local savedR6Sizes: { [Model]: { [string]: Vector3 } } = setmetatable({}, { __mode = "k" }) :: any
local savedHipHeight: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
local savedBusoParts: { [BasePart]: { color: Color3, material: Enum.Material, reflectance: number, materialVariant: string } } = setmetatable({}, { __mode = "k" }) :: any
local savedBodyTintParts: { [BasePart]: { color: Color3, material: Enum.Material, reflectance: number, materialVariant: string } } = setmetatable({}, { __mode = "k" }) :: any

local function hexToColor3(hex: string?): Color3
	if typeof(hex) ~= "string" then
		return Color3.fromRGB(168, 112, 255)
	end
	local clean = string.gsub(hex, "#", "")
	if #clean ~= 6 then
		return Color3.fromRGB(168, 112, 255)
	end
	local r = tonumber(string.sub(clean, 1, 2), 16) or 168
	local g = tonumber(string.sub(clean, 3, 4), 16) or 112
	local b = tonumber(string.sub(clean, 5, 6), 16) or 255
	return Color3.fromRGB(r, g, b)
end

local MATERIAL_TO_PRESET: { [Enum.Material]: string } = {
	[Enum.Material.Metal] = "TarosForgedSteel",
	[Enum.Material.Neon] = "TarosEmissiveCore",
	[Enum.Material.Fabric] = "TarosSailCanvas",
	[Enum.Material.Slate] = "TarosWeatheredSlate",
	[Enum.Material.WoodPlanks] = "TarosAgedTimber",
	[Enum.Material.Basalt] = "TarosVolcanicBasalt",
	[Enum.Material.Ice] = "TarosGlacierIce",
	[Enum.Material.Marble] = "TarosMarbleTemple",
	[Enum.Material.Brick] = "TarosVictorianBrick",
	[Enum.Material.Cobblestone] = "TarosCarvedStone",
	[Enum.Material.LeafyGrass] = "TarosBiomeLeaf",
	[Enum.Material.SmoothPlastic] = "TarosWarmPlaster",
}

local function createOverlayPart(
	parent: Instance,
	name: string,
	size: Vector3,
	color: Color3,
	material: Enum.Material,
	shape: Enum.PartType?,
	isWedge: boolean?
): BasePart
	local p: BasePart
	if isWedge then
		p = Instance.new("WedgePart")
	else
		local bp = Instance.new("Part")
		if shape then bp.Shape = shape end
		p = bp
	end
	p.Name = name
	p.Size = size
	local safeMat = if PbrPalette.isSafeBasePartMaterial(material) then material else Enum.Material.Slate
	local presetName = MATERIAL_TO_PRESET[safeMat] or "TarosWarmPlaster"
	if not PbrPalette.applySurface(p, presetName, color) then
		p.Material = safeMat
		if safeMat == Enum.Material.Neon then
			p.Color = Color3.new(math.clamp(color.R, 0.04, 0.94), math.clamp(color.G, 0.04, 0.94), math.clamp(color.B, 0.04, 0.94))
		else
			p.Color = PbrPalette.clampAlbedo(color, safeMat == Enum.Material.Metal)
		end
	end
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.Parent = parent
	return p
end

local LEGACY_TORSO_EFFECT_NAMES: { [string]: boolean } = {
	PhoenixEmbers = true,
	PathwayRuneMotes = true,
	ArchSequenceLight = true,
	PathwayAuraAtt0 = true,
	PathwayAuraAtt1 = true,
	PathwayAuraTrail = true,
}

local function cleanupLegacyTorsoEffects(character: Model)
	for _, torsoName in ipairs({ "UpperTorso", "Torso" }) do
		local t = character:FindFirstChild(torsoName)
		if t then
			for _, child in ipairs(t:GetChildren()) do
				if LEGACY_TORSO_EFFECT_NAMES[child.Name]
					or child:GetAttribute("TarosManagedAura") == true
				then
					child:Destroy()
				elseif child:IsA("Trail") and (child.Attachment0 == nil or child.Attachment0.Parent == t) then
					-- Guard against older un-named Trail leaks only if explicitly created by aura (safe check: only destroy if lightEmission matches aura)
					if child.Name == "Trail" and math.abs(child.Lifetime - 0.5) < 0.01 then
						child:Destroy()
					end
				end
			end
		end
	end
end

local function makeAuraAnchor(parentModel: Model, torso: BasePart, name: string): BasePart
	local anchor = Instance.new("Part")
	anchor.Name = name
	anchor.Size = Vector3.new(0.2, 0.2, 0.2)
	anchor.Transparency = 1
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Massless = true
	anchor.CastShadow = false
	anchor.CFrame = torso.CFrame
	anchor.Parent = parentModel

	local w = Instance.new("WeldConstraint")
	w.Part0 = torso
	w.Part1 = anchor
	w.Parent = anchor
	return anchor
end

-- Cached pcall-guarded Batch-EditableMesh templates for Zoan horns, crests, fins & wing plates
-- Falls back seamlessly to primitive Part/WedgePart on 8GB-RAM devices or unpublished places.
type ZoanSculptKind = "Horn" | "WingPlate" | "DorsalFin"
local editableZoanCache: { [ZoanSculptKind]: BasePart? } = {}
local editableZoanAttempted: { [ZoanSculptKind]: boolean } = {}

local function getEditableZoanTemplate(kind: ZoanSculptKind): BasePart?
	if editableZoanAttempted[kind] then
		return editableZoanCache[kind]
	end
	editableZoanAttempted[kind] = true
	local ok, meshPart = pcall(function()
		local createFn = (AssetService :: any).CreateEditableMesh
		local createMeshPartFn = (AssetService :: any).CreateMeshPartAsync
		local contentLib = (Content :: any)
		if type(createFn) ~= "function" or type(createMeshPartFn) ~= "function" or type(contentLib) ~= "table" or type(contentLib.fromObject) ~= "function" then
			return nil
		end
		local em = (AssetService :: any):CreateEditableMesh()
		if not em then
			return nil
		end
		if kind == "Horn" then
			-- Tapered 4-sided curved horn pyramid (6 verts, 6 tris)
			local v1 = em:AddVertex(Vector3.new(-0.5, -0.5, -0.5))
			local v2 = em:AddVertex(Vector3.new(0.5, -0.5, -0.5))
			local v3 = em:AddVertex(Vector3.new(0.5, -0.5, 0.5))
			local v4 = em:AddVertex(Vector3.new(-0.5, -0.5, 0.5))
			local tip = em:AddVertex(Vector3.new(0.0, 0.5, -0.22))
			em:AddTriangle(v1, v2, tip)
			em:AddTriangle(v2, v3, tip)
			em:AddTriangle(v3, v4, tip)
			em:AddTriangle(v4, v1, tip)
			em:AddTriangle(v1, v3, v2)
			em:AddTriangle(v1, v4, v3)
		elseif kind == "WingPlate" then
			-- Swept airfoil feather blade (6 verts, 8 tris)
			local r0 = em:AddVertex(Vector3.new(-0.5, 0.15, -0.35))
			local r1 = em:AddVertex(Vector3.new(-0.5, -0.15, 0.35))
			local m0 = em:AddVertex(Vector3.new(0.05, 0.28, -0.5))
			local m1 = em:AddVertex(Vector3.new(0.05, -0.18, 0.48))
			local t0 = em:AddVertex(Vector3.new(0.5, 0.08, -0.12))
			local t1 = em:AddVertex(Vector3.new(0.5, -0.05, 0.22))
			em:AddTriangle(r0, m0, m1)
			em:AddTriangle(r0, m1, r1)
			em:AddTriangle(m0, t0, t1)
			em:AddTriangle(m0, t1, m1)
			em:AddTriangle(m1, m0, r0)
			em:AddTriangle(r1, m1, r0)
			em:AddTriangle(t1, t0, m0)
			em:AddTriangle(m1, t1, m0)
		else
			-- Dorsal fin / crest ridge (5 verts, 6 tris)
			local b0 = em:AddVertex(Vector3.new(-0.5, -0.5, 0.5))
			local b1 = em:AddVertex(Vector3.new(0.5, -0.5, 0.5))
			local b2 = em:AddVertex(Vector3.new(0.0, -0.5, -0.5))
			local top = em:AddVertex(Vector3.new(0.0, 0.5, 0.25))
			em:AddTriangle(b0, b1, top)
			em:AddTriangle(b1, b2, top)
			em:AddTriangle(b2, b0, top)
			em:AddTriangle(b0, b2, b1)
		end
		local mp = (AssetService :: any):CreateMeshPartAsync(contentLib.fromObject(em))
		if mp and mp:IsA("BasePart") then
			return mp
		end
		return nil
	end)
	if ok and meshPart ~= nil then
		editableZoanCache[kind] = meshPart
		return meshPart
	end
	return nil
end

local function inferZoanSculptKind(partName: string): ZoanSculptKind?
	if string.find(partName, "Horn", 1, true) or string.find(partName, "Antler", 1, true) or string.find(partName, "Claw", 1, true) or string.find(partName, "Tusk", 1, true) then
		return "Horn"
	elseif string.find(partName, "Wing", 1, true) or string.find(partName, "Feather", 1, true) then
		return "WingPlate"
	elseif string.find(partName, "Crest", 1, true) or string.find(partName, "Fin", 1, true) or string.find(partName, "Spine", 1, true) then
		return "DorsalFin"
	end
	return nil
end

function ZoanRigBuilder.createSculptedOverlayPart(
	parent: Instance,
	name: string,
	kind: ZoanSculptKind?,
	size: Vector3,
	color: Color3,
	material: Enum.Material,
	fallbackShape: Enum.PartType?,
	fallbackWedge: boolean?
): BasePart
	if kind ~= nil then
		local tmpl = getEditableZoanTemplate(kind)
		if tmpl ~= nil then
			local clone = tmpl:Clone()
			clone.Name = name
			clone.Size = size
			clone.Color = color
			clone.Material = material
			clone.CanCollide = false
			clone.CanQuery = false
			clone.CanTouch = false
			clone.Massless = true
			clone.Parent = parent
			return clone
		end
	end
	return createOverlayPart(parent, name, size, color, material, fallbackShape, fallbackWedge)
end

local function addWeldPart(
	parent: Instance,
	anchor: BasePart,
	name: string,
	size: Vector3,
	offset: CFrame,
	color: Color3,
	material: Enum.Material,
	shape: Enum.PartType?,
	isWedge: boolean?
): BasePart
	local sculptKind = inferZoanSculptKind(name)
	local p = ZoanRigBuilder.createSculptedOverlayPart(parent, name, sculptKind, size, color, material, shape, isWedge)
	p.CFrame = anchor.CFrame * offset
	local w = Instance.new("WeldConstraint")
	w.Part0 = anchor
	w.Part1 = p
	w.Parent = p
	return p
end

local function addMotorPart(
	parent: Instance,
	anchor: BasePart,
	name: string,
	motorName: string,
	size: Vector3,
	c0: CFrame,
	c1: CFrame?,
	color: Color3,
	material: Enum.Material,
	shape: Enum.PartType?,
	isWedge: boolean?
): BasePart
	local sculptKind = inferZoanSculptKind(name)
	local p = ZoanRigBuilder.createSculptedOverlayPart(parent, name, sculptKind, size, color, material, shape, isWedge)
	local resolvedC1 = c1 or CFrame.new()
	p.CFrame = anchor.CFrame * c0 * resolvedC1:Inverse()
	local m = Instance.new("Motor6D")
	m.Name = motorName
	m.Part0 = anchor
	m.Part1 = p
	m.C0 = c0
	m.C1 = resolvedC1
	m:SetAttribute("BaseC0", c0)
	m.Parent = p
	return p
end

-- Enforce strictly 1 priority Highlight per character: Buso Stage 5 > Zoan > Default (Buso 1-4)
local function destroyLegacyHighlights(character: Model)
	for _, legacyName in ipairs(LEGACY_HIGHLIGHT_NAMES) do
		local old = character:FindFirstChild(legacyName)
		if old then
			old:Destroy()
		end
	end
end

function ZoanRigBuilder.syncCharacterHighlight(character: Model)
	destroyLegacyHighlights(character)

	local busoStage = (character:GetAttribute("_BusoStage") :: number?) or 0
	local busoAura = (character:GetAttribute("_BusoAuraColor") :: Color3?) or BUSO_OBSIDIAN_COLOR
	local busoCoat = (character:GetAttribute("_BusoCoatColor") :: Color3?) or BUSO_OBSIDIAN_COLOR
	local zoanForm = (character:GetAttribute("ZoanForm") :: string?) or "Base"
	local zoanFill = character:GetAttribute("_ZoanFillColor") :: Color3?
	local zoanOutline = character:GetAttribute("_ZoanOutlineColor") :: Color3?
	local zoanFillTrans = (character:GetAttribute("_ZoanFillTransparency") :: number?) or 0.78

	local priority = "None"
	local fillColor = BUSO_OBSIDIAN_COLOR
	local outlineColor = busoAura
	local fillTransparency = 0.8
	local outlineTransparency = 0.08

	if busoStage >= 5 then
		-- Priority 1: Buso Stage 5 Full-Body Haki
		priority = "BusoStage5"
		fillColor = busoCoat
		outlineColor = busoAura
		fillTransparency = 0.72
		outlineTransparency = 0.05
	elseif zoanForm ~= "Base" and zoanFill and zoanOutline then
		-- Priority 2: Active Zoan Form
		priority = "Zoan"
		fillColor = zoanFill
		outlineColor = zoanOutline
		fillTransparency = zoanFillTrans
		outlineTransparency = 0.08
	elseif busoStage >= 1 then
		-- Priority 3: Default Buso Stages 1-4
		priority = "Default"
		fillColor = busoCoat
		outlineColor = busoAura
		fillTransparency = math.clamp(0.82 - busoStage * 0.10, 0.28, 0.80)
		outlineTransparency = 0.08
	end

	local existing = character:FindFirstChild(CHARACTER_HIGHLIGHT_NAME) :: Highlight?
	if priority == "None" then
		if existing then
			existing:Destroy()
		end
		character:SetAttribute("HighlightPriority", "None")
		return
	end

	if not existing then
		existing = Instance.new("Highlight")
		existing.Name = CHARACTER_HIGHLIGHT_NAME
		existing.DepthMode = Enum.HighlightDepthMode.Occluded
		existing.Parent = character
	end
	existing.FillColor = fillColor
	existing.OutlineColor = outlineColor
	existing.FillTransparency = fillTransparency
	existing.OutlineTransparency = outlineTransparency
	existing.Enabled = true
	character:SetAttribute("HighlightPriority", priority)
end

local function restoreCharacterScale(character: Model)
	local hum = character:FindFirstChildOfClass("Humanoid")
	local r15 = savedR15Scales[character]
	if hum and r15 then
		for name, val in pairs(r15) do
			local nv = hum:FindFirstChild(name)
			if nv and nv:IsA("NumberValue") then
				nv.Value = val
			end
		end
		savedR15Scales[character] = nil
	end

	local r6 = savedR6Sizes[character]
	if r6 then
		for name, origSize in pairs(r6) do
			local part = character:FindFirstChild(name)
			if part and part:IsA("BasePart") then
				part.Size = origSize
			end
		end
		savedR6Sizes[character] = nil
	end

	local hh = savedHipHeight[character]
	if hum and hh ~= nil then
		hum.HipHeight = hh
		savedHipHeight[character] = nil
	end
end

local function restoreBodyTintParts(character: Model)
	for _, child in ipairs(character:GetChildren()) do
		if child:IsA("BasePart") then
			local cached = savedBodyTintParts[child]
			if cached then
				child.Color = cached.color
				child.Material = cached.material
				child.Reflectance = cached.reflectance
				pcall(function()
					child.MaterialVariant = cached.materialVariant
				end)
				savedBodyTintParts[child] = nil
			end
		end
	end
end

local function restoreBusoPart(part: BasePart)
	local cached = savedBusoParts[part]
	if cached then
		part.Color = cached.color
		part.Material = cached.material
		part.Reflectance = cached.reflectance
		pcall(function()
			part.MaterialVariant = cached.materialVariant
		end)
		savedBusoParts[part] = nil
	end
end

local function applyCharacterScale(character: Model, scaleMult: number)
	if math.abs(scaleMult - 1.0) < 0.02 then
		restoreCharacterScale(character)
		return
	end
	local hum = character:FindFirstChildOfClass("Humanoid")
	if not hum then return end

	if savedHipHeight[character] == nil then
		savedHipHeight[character] = hum.HipHeight
	end

	-- Prefer R15 Humanoid scale NumberValues when present
	local hasR15 = false
	for _, sName in ipairs(R15_SCALE_NAMES) do
		local nv = hum:FindFirstChild(sName)
		if nv and nv:IsA("NumberValue") then
			hasR15 = true
			if not savedR15Scales[character] then
				savedR15Scales[character] = {}
			end
			if savedR15Scales[character][sName] == nil then
				savedR15Scales[character][sName] = nv.Value
			end
			nv.Value = savedR15Scales[character][sName] * scaleMult
		end
	end

	if not hasR15 then
		if not savedR6Sizes[character] then
			savedR6Sizes[character] = {}
		end
		for _, pName in ipairs(R6_PART_NAMES) do
			local part = character:FindFirstChild(pName)
			if part and part:IsA("BasePart") then
				if savedR6Sizes[character][pName] == nil then
					savedR6Sizes[character][pName] = part.Size
				end
				part.Size = savedR6Sizes[character][pName] * scaleMult
			end
		end
		hum.HipHeight = (savedHipHeight[character] or 0) + (scaleMult - 1.0) * 2.1
	end
end

local function buildArticulatedWings(
	overlay: Model,
	torso: BasePart,
	isFullBeast: boolean,
	g: number,
	innerSpan: number,
	outerSpan: number,
	height: number,
	color: Color3,
	accent: Color3,
	wingMat: Enum.Material
)
	for _, side in ipairs({ -1, 1 }) do
		local sName = if side < 0 then "L" else "R"
		local w1 = addMotorPart(
			overlay,
			torso,
			"Wing" .. sName .. "1",
			"Wing" .. sName .. "1",
			Vector3.new(innerSpan, height * g, 0.28),
			CFrame.new(side * 0.95, 0.55, 0.72) * CFrame.Angles(0, math.rad(-side * 18), math.rad(-side * 12)),
			CFrame.new(-side * innerSpan * 0.5, 0, 0),
			color,
			wingMat
		)
		if isFullBeast then
			addMotorPart(
				overlay,
				w1,
				"Wing" .. sName .. "2",
				"Wing" .. sName .. "2",
				Vector3.new(outerSpan, height * 0.86 * g, 0.22),
				CFrame.new(side * innerSpan * 0.48, 0.12, 0.08) * CFrame.Angles(0, math.rad(-side * 14), math.rad(-side * 8)),
				CFrame.new(-side * outerSpan * 0.5, 0, 0),
				accent,
				wingMat
			)
		end
	end
end

local function buildArticulatedTail(
	overlay: Model,
	torso: BasePart,
	segCount: number,
	segLen: number,
	g: number,
	baseColor: Color3,
	tipColor: Color3,
	mat: Enum.Material,
	tipMat: Enum.Material
)
	local prev: BasePart = torso
	local prevLen = 0.7
	for i = 1, segCount do
		local isTip = (i == segCount)
		local thickness = math.max(0.28, (0.58 - (i - 1) * 0.09)) * g
		local curLen = segLen * (1 - (i - 1) * 0.12)
		local c0 = if i == 1
			then CFrame.new(0, -0.72, 0.78) * CFrame.Angles(math.rad(-22), 0, 0)
			else CFrame.new(0, 0, prevLen * 0.48) * CFrame.Angles(math.rad(14), 0, 0)
		local seg = addMotorPart(
			overlay,
			prev,
			if isTip then "TailTip" else ("Tail" .. tostring(i)),
			"Tail" .. tostring(i),
			Vector3.new(thickness, thickness, curLen),
			c0,
			CFrame.new(0, 0, -curLen * 0.48),
			if isTip then tipColor else baseColor,
			if isTip then tipMat else mat
		)
		prev = seg
		prevLen = curLen
	end
end

function ZoanRigBuilder.getProfile(fruitId: string): ZoanProfile
	return ZoanRigBuilder.ZOAN_PROFILES[fruitId] or DEFAULT_ZOAN_PROFILE
end

function ZoanRigBuilder.clearTransformation(character: Model)
	local old = character:FindFirstChild("TarosZoanOverlay")
	if old then
		old:Destroy()
	end
	cleanupLegacyTorsoEffects(character)
	destroyLegacyHighlights(character)
	restoreBodyTintParts(character)
	local busoStage = (character:GetAttribute("_BusoStage") :: number?) or 0
	if busoStage <= 0 then
		for _, child in ipairs(character:GetChildren()) do
			if child:IsA("BasePart") then
				restoreBusoPart(child)
			end
		end
	end
	restoreCharacterScale(character)
	character:SetAttribute("ZoanForm", "Base")
	character:SetAttribute("ServerHurtboxRadius", 2.0)
	character:SetAttribute("ServerHurtboxHeight", 5.5)
	character:SetAttribute("NeedsFootIK", false)
	character:SetAttribute("_ZoanFillColor", nil)
	character:SetAttribute("_ZoanOutlineColor", nil)
	character:SetAttribute("_ZoanFillTransparency", nil)
	ZoanRigBuilder.syncCharacterHighlight(character)
end

function ZoanRigBuilder.applyTransformation(character: Model, fruitId: string, form: ZoanForm?): boolean
	local targetForm: ZoanForm = form or "Hybrid"
	if targetForm == "Base" then
		ZoanRigBuilder.clearTransformation(character)
		return true
	end

	local def = DevilFruitRegistry.get(fruitId)
	if not def or def.family ~= "Zoan" then
		return false
	end

	ZoanRigBuilder.clearTransformation(character)

	local torso = (character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso")) :: BasePart?
	local head = character:FindFirstChild("Head") :: BasePart?
	local rHand = (character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm")) :: BasePart?
	local lHand = (character:FindFirstChild("LeftHand") or character:FindFirstChild("Left Arm")) :: BasePart?
	if not torso or not head then
		return false
	end

	local profile = ZoanRigBuilder.getProfile(def.id)
	local isFullBeast = (targetForm == "FullBeast")
	local scaleMult = if isFullBeast then profile.beastScale else profile.hybridScale
	applyCharacterScale(character, scaleMult)
	character:SetAttribute("ZoanForm", targetForm)
	character:SetAttribute("NeedsFootIK", scaleMult >= 1.6)
	-- Server-safe capped hurtbox attributes to prevent giant-Buddha / dragon hitbox exploits
	character:SetAttribute("ServerHurtboxRadius", math.min(MAX_SERVER_HURTBOX_RADIUS, math.max(2.0, 2.0 * scaleMult)))
	character:SetAttribute("ServerHurtboxHeight", math.min(MAX_SERVER_HURTBOX_HEIGHT, math.max(5.5, 5.5 * scaleMult)))

	local overlay = Instance.new("Model")
	overlay.Name = "TarosZoanOverlay"

	local isMythical = (def.rarity == "Mythical" or def.id == "buddha" or def.id == "phoenix")
	local isArmoredZoan = (def.id == "turtle" or def.id == "rhino" or def.id == "allosaurus" or def.id == "brachiosaurus" or def.id == "serpent" or def.id == "azure_dragon" or def.id == "mole")
	local isFurredZoan = (def.id == "rabbit" or def.id == "lion" or def.id == "bison" or def.id == "mammoth" or def.id == "leopard" or def.id == "falcon" or def.id == "hatching")
	local mat = if def.id == "buddha" then Enum.Material.Metal
		elseif isArmoredZoan then Enum.Material.Slate
		elseif isFurredZoan then Enum.Material.Fabric
		else Enum.Material.SmoothPlastic
	local overlayPreset = if def.id == "buddha" then "TarosBrushedBrass"
		elseif isArmoredZoan then "TarosWeatheredSlate"
		elseif isFurredZoan then "TarosSailCanvas"
		else "TarosWarmPlaster"
	local glowMat = Enum.Material.Neon
	local g = if isFullBeast then 1.24 else 1.0
	local ivory = Color3.fromRGB(214, 206, 188)
	local baseCol = PbrPalette.clampAlbedo(def.color, def.id == "buddha")
	local accentCol = PbrPalette.clampAlbedo(def.accentColor, isMythical)

	-- Glowing Beast Eyes (Neon strictly preserved for expressive eyes)
	local eyeL = addWeldPart(overlay, head, "BeastEyeL", Vector3.new(0.22 * g, 0.14 * g, 0.08), CFrame.new(-0.24, 0.14, -0.58), accentCol, glowMat)
	local eyeR = addWeldPart(overlay, head, "BeastEyeR", Vector3.new(0.22 * g, 0.14 * g, 0.08), CFrame.new(0.24, 0.14, -0.58), accentCol, glowMat)
	PbrPalette.applySurface(eyeL, "TarosEmissiveCore", accentCol)
	PbrPalette.applySurface(eyeR, "TarosEmissiveCore", accentCol)

	-- Base Layered Shoulder Armor & Chest Plate
	local shL = addWeldPart(overlay, torso, "ZoanShoulderL", Vector3.new(1.36 * g, 0.90 * g, 1.36 * g), CFrame.new(-1.42, 0.62, 0) * CFrame.Angles(0, 0, math.rad(14)), baseCol, mat)
	local shR = addWeldPart(overlay, torso, "ZoanShoulderR", Vector3.new(1.36 * g, 0.90 * g, 1.36 * g), CFrame.new(1.42, 0.62, 0) * CFrame.Angles(0, 0, math.rad(-14)), baseCol, mat)
	local chest = addWeldPart(overlay, torso, "ZoanChestPlate", Vector3.new(2.12 * g, 1.54 * g, 1.26 * g), CFrame.new(0, 0.08, 0), baseCol, mat)
	PbrPalette.applySurface(shL, overlayPreset, baseCol)
	PbrPalette.applySurface(shR, overlayPreset, baseCol)
	PbrPalette.applySurface(chest, overlayPreset, baseCol)
	if def.id == "buddha" then
		-- Metallic gold skin tint (saved & restored on untransform)
		local busoStage = (character:GetAttribute("_BusoStage") :: number?) or 0
		if busoStage <= 0 then
			for _, child in ipairs(character:GetChildren()) do
				if child:IsA("BasePart") and child.Name ~= "HumanoidRootPart" then
					if not savedBodyTintParts[child] then
						savedBodyTintParts[child] = {
							color = child.Color,
							material = child.Material,
							reflectance = child.Reflectance,
							materialVariant = child.MaterialVariant,
						}
					end
					PbrPalette.applySurface(child, "TarosBrushedBrass", baseCol)
				end
			end
		end
	end

	-- === BESPOKE SILHOUETTES FOR ALL 21 CORE ZOANS ===
	if def.id == "rabbit" then
		addMotorPart(overlay, head, "EarL", "EarL", Vector3.new(0.24 * g, 1.45 * g, 0.34 * g), CFrame.new(-0.34, 0.68, 0.12) * CFrame.Angles(math.rad(-26), 0, math.rad(14)), CFrame.new(0, -0.68 * g, 0), def.color, mat)
		addMotorPart(overlay, head, "EarR", "EarR", Vector3.new(0.24 * g, 1.45 * g, 0.34 * g), CFrame.new(0.34, 0.68, 0.12) * CFrame.Angles(math.rad(-26), 0, math.rad(-14)), CFrame.new(0, -0.68 * g, 0), def.color, mat)
		addWeldPart(overlay, head, "CheekTuftL", Vector3.new(0.36 * g, 0.24 * g, 0.28 * g), CFrame.new(-0.66, -0.18, -0.15), def.accentColor, mat, nil, true)
		addWeldPart(overlay, head, "CheekTuftR", Vector3.new(0.36 * g, 0.24 * g, 0.28 * g), CFrame.new(0.66, -0.18, -0.15), def.accentColor, mat, nil, true)
		addMotorPart(overlay, torso, "TailPuff", "TailPuff", Vector3.new(0.75 * g, 0.75 * g, 0.75 * g), CFrame.new(0, -0.78, 0.85), CFrame.new(), def.accentColor, Enum.Material.SmoothPlastic, Enum.PartType.Ball)
		if isFullBeast then
			addWeldPart(overlay, torso, "HaunchL", Vector3.new(0.95 * g, 1.35 * g, 1.35 * g), CFrame.new(-0.88, -1.15, 0.25), def.color, mat)
			addWeldPart(overlay, torso, "HaunchR", Vector3.new(0.95 * g, 1.35 * g, 1.35 * g), CFrame.new(0.88, -1.15, 0.25), def.color, mat)
		end

	elseif def.id == "lion" then
		local manePivot = addMotorPart(overlay, head, "ManeRingPivot", "ManeRing", Vector3.new(0.1, 0.1, 0.1), CFrame.new(0, 0, 0.15), CFrame.new(), def.accentColor, mat)
		manePivot.Transparency = 1
		for i = 1, 8 do
			local ang = ((i - 1) / 8) * math.pi * 2
			addWeldPart(overlay, manePivot, "ManeSpike_" .. tostring(i), Vector3.new(0.55 * g, 0.85 * g, 0.55 * g), CFrame.new(math.cos(ang) * 0.82 * g, math.sin(ang) * 0.82 * g, 0) * CFrame.Angles(0, 0, ang - math.pi * 0.5), def.accentColor, mat, nil, true)
		end
		if isFullBeast then
			addMotorPart(overlay, head, "Jaw", "Jaw", Vector3.new(1.12 * g, 0.38 * g, 0.95 * g), CFrame.new(0, -0.45, -0.45), CFrame.new(0, 0, 0.3), def.color, mat)
			addWeldPart(overlay, torso, "LionChestWedge", Vector3.new(2.35 * g, 1.15 * g, 0.85 * g), CFrame.new(0, 0.45, -0.42), def.accentColor, mat, nil, true)
		end
		buildArticulatedTail(overlay, torso, if isFullBeast then 3 else 2, 1.35, g, def.color, def.accentColor, mat, mat)

	elseif def.id == "falcon" then
		addWeldPart(overlay, head, "BeakVisor", Vector3.new(0.38 * g, 0.34 * g, 0.85 * g), CFrame.new(0, 0.04, -0.78) * CFrame.Angles(math.rad(-14), 0, 0), def.accentColor, Enum.Material.Metal, nil, true)
		buildArticulatedWings(overlay, torso, isFullBeast, g, if isFullBeast then 3.0 else 3.8, 2.6, 2.0, def.color, def.accentColor, mat)
		addMotorPart(overlay, torso, "TailFan", "TailFan", Vector3.new(1.45 * g, 0.16 * g, 1.35 * g), CFrame.new(0, -0.82, 0.92) * CFrame.Angles(math.rad(-18), 0, 0), CFrame.new(0, 0, -0.55), def.accentColor, mat)

	elseif def.id == "mole" then
		addMotorPart(overlay, head, "Snout", "Snout", Vector3.new(0.42 * g, 0.42 * g, 0.88 * g), CFrame.new(0, -0.1, -0.78), CFrame.new(0, 0, 0.35), def.accentColor, Enum.Material.Metal, nil, true)
		if isFullBeast then
			addWeldPart(overlay, torso, "MoleBackRidge", Vector3.new(2.35 * g, 1.15 * g, 1.85 * g), CFrame.new(0, 0.48, 0.32), def.color, mat)
		end
		for _, pair in ipairs({ { lHand, "L", -1 }, { rHand, "R", 1 } }) do
			local hand = pair[1] :: BasePart?
			if hand then
				addMotorPart(overlay, hand, "SpadeGauntlet_" .. (pair[2] :: string), "ClawMount" .. (pair[2] :: string), Vector3.new(1.25 * g, 0.65 * g, 1.55 * g), CFrame.new(0, -0.25, -0.45), CFrame.new(0, 0, 0.45), def.accentColor, Enum.Material.Metal)
			end
		end

	elseif def.id == "turtle" then
		local shell = addMotorPart(overlay, torso, "CarapaceDome", "ShellMount", Vector3.new(2.65 * g, 2.55 * g, 1.35 * g), CFrame.new(0, 0.08, 0.92), CFrame.new(), def.color, mat, if isFullBeast then Enum.PartType.Ball else nil)
		addWeldPart(overlay, shell, "ShellRim", Vector3.new(2.82 * g, 0.28 * g, 1.48 * g), CFrame.new(0, -0.95 * g, -0.05), def.accentColor, Enum.Material.Metal)
		for _, pair in ipairs({ { lHand, "L" }, { rHand, "R" } }) do
			local hand = pair[1] :: BasePart?
			if hand then
				addWeldPart(overlay, hand, "ArmScute_" .. (pair[2] :: string), Vector3.new(1.05 * g, 0.72 * g, 1.05 * g), CFrame.new(0, 0.1, 0), def.accentColor, mat)
			end
		end
		addMotorPart(overlay, torso, "TailStub", "TailStub", Vector3.new(0.45 * g, 0.42 * g, 0.95 * g), CFrame.new(0, -0.95, 1.05), CFrame.new(0, 0, -0.35), def.color, mat)

	elseif def.id == "axolotl" then
		for _, side in ipairs({ -1, 1 }) do
			local sName = if side < 0 then "L" else "R"
			for j = 1, 3 do
				local pitch = math.rad((j - 2) * 28)
				addMotorPart(overlay, head, "Gill" .. sName .. tostring(j), "Gill" .. sName .. tostring(j), Vector3.new(0.85 * g, 0.18 * g, 0.18 * g), CFrame.new(side * 0.62, 0.12 + (j - 2) * 0.22, 0.05) * CFrame.Angles(0, math.rad(-side * 16), pitch), CFrame.new(-side * 0.4, 0, 0), def.accentColor, glowMat)
			end
		end
		if isFullBeast then
			addWeldPart(overlay, torso, "DorsalCrestFin", Vector3.new(0.18 * g, 0.95 * g, 2.2 * g), CFrame.new(0, 0.35, 1.02), def.accentColor, glowMat, nil, true)
		end
		buildArticulatedTail(overlay, torso, if isFullBeast then 3 else 2, 1.45, g, def.color, def.accentColor, mat, glowMat)

	elseif def.id == "bison" then
		addWeldPart(overlay, torso, "ShoulderHump", Vector3.new(2.55 * g, 1.15 * g, 1.55 * g), CFrame.new(0, 0.65, 0.15), def.color, mat)
		local neckHead = addMotorPart(overlay, head, "BisonHornMount", "HeadNeck", Vector3.new(0.1, 0.1, 0.1), CFrame.new(0, 0.42, -0.25), CFrame.new(), def.color, mat)
		neckHead.Transparency = 1
		addWeldPart(overlay, neckHead, "BisonHornL", Vector3.new(0.28 * g, 1.15 * g, 0.28 * g), CFrame.new(-0.78, 0.05, 0) * CFrame.Angles(math.rad(-48), 0, math.rad(42)), ivory, Enum.Material.SmoothPlastic)
		addWeldPart(overlay, neckHead, "BisonHornR", Vector3.new(0.28 * g, 1.15 * g, 0.28 * g), CFrame.new(0.78, 0.05, 0) * CFrame.Angles(math.rad(-48), 0, math.rad(-42)), ivory, Enum.Material.SmoothPlastic)
		if isFullBeast then
			addWeldPart(overlay, torso, "HeavyHump", Vector3.new(2.75 * g, 1.38 * g, 1.95 * g), CFrame.new(0, 0.88, -0.15), def.color, mat)
		end
		addMotorPart(overlay, torso, "TailTuft", "TailTuft", Vector3.new(0.32 * g, 0.32 * g, 1.45 * g), CFrame.new(0, -0.78, 0.92) * CFrame.Angles(math.rad(-32), 0, 0), CFrame.new(0, 0, -0.6), def.accentColor, mat)

	elseif def.id == "giraffe" then
		local n1 = addMotorPart(overlay, torso, "Neck1", "Neck1", Vector3.new(0.78 * g, 1.35 * g, 0.78 * g), CFrame.new(0, 1.05, -0.12), CFrame.new(0, -0.58 * g, 0), def.color, mat)
		if isFullBeast then
			addMotorPart(overlay, n1, "Neck2", "Neck2", Vector3.new(0.66 * g, 1.45 * g, 0.66 * g), CFrame.new(0, 0.68 * g, 0), CFrame.new(0, -0.65 * g, 0), def.accentColor, mat)
		end
		addWeldPart(overlay, head, "OssiconeL", Vector3.new(0.18 * g, 0.68 * g, 0.18 * g), CFrame.new(-0.32, 0.82, 0.05), def.accentColor, mat)
		addWeldPart(overlay, head, "OssiconeR", Vector3.new(0.18 * g, 0.68 * g, 0.18 * g), CFrame.new(0.32, 0.82, 0.05), def.accentColor, mat)
		buildArticulatedTail(overlay, torso, 2, 1.3, g, def.color, def.accentColor, mat, mat)

	elseif def.id == "rhino" then
		local hTilt = addMotorPart(overlay, head, "RhinoHornMount", "HeadTilt", Vector3.new(0.1, 0.1, 0.1), CFrame.new(0, -0.05, -0.68), CFrame.new(), def.color, mat)
		hTilt.Transparency = 1
		addWeldPart(overlay, hTilt, "FrontRamHorn", Vector3.new(0.34 * g, (if isFullBeast then 1.45 else 1.05) * g, 0.42 * g), CFrame.new(0, 0.35, -0.25) * CFrame.Angles(math.rad(-32), 0, 0), ivory, Enum.Material.SmoothPlastic, nil, true)
		addWeldPart(overlay, hTilt, "RearHorn", Vector3.new(0.24 * g, 0.58 * g, 0.28 * g), CFrame.new(0, 0.22, 0.15) * CFrame.Angles(math.rad(-18), 0, 0), ivory, Enum.Material.SmoothPlastic, nil, true)
		if isFullBeast then
			addWeldPart(overlay, torso, "FlankSlabL", Vector3.new(0.42 * g, 1.65 * g, 1.58 * g), CFrame.new(-1.22, -0.1, 0), def.color, Enum.Material.Metal)
			addWeldPart(overlay, torso, "FlankSlabR", Vector3.new(0.42 * g, 1.65 * g, 1.58 * g), CFrame.new(1.22, -0.1, 0), def.color, Enum.Material.Metal)
		end
		addMotorPart(overlay, torso, "TailStub", "TailStub", Vector3.new(0.32 * g, 0.32 * g, 0.92 * g), CFrame.new(0, -0.82, 0.92), CFrame.new(0, 0, -0.35), def.color, mat)

	elseif def.id == "elephant" then
		addWeldPart(overlay, head, "TuskL", Vector3.new(0.26 * g, 1.45 * g, 0.26 * g), CFrame.new(-0.56, -0.3, -0.88) * CFrame.Angles(math.rad(-64), 0, math.rad(16)), ivory, Enum.Material.SmoothPlastic)
		addWeldPart(overlay, head, "TuskR", Vector3.new(0.26 * g, 1.45 * g, 0.26 * g), CFrame.new(0.56, -0.3, -0.88) * CFrame.Angles(math.rad(-64), 0, math.rad(-16)), ivory, Enum.Material.SmoothPlastic)
		local t1 = addMotorPart(overlay, head, "Trunk1", "Trunk1", Vector3.new(0.52 * g, 0.52 * g, 1.15 * g), CFrame.new(0, -0.22, -0.78) * CFrame.Angles(math.rad(16), 0, 0), CFrame.new(0, 0, 0.45), def.color, mat)
		local t2 = addMotorPart(overlay, t1, "Trunk2", "Trunk2", Vector3.new(0.42 * g, 0.42 * g, 0.98 * g), CFrame.new(0, 0, -0.56) * CFrame.Angles(math.rad(28), 0, 0), CFrame.new(0, 0, 0.42), def.color, mat)
		if isFullBeast then
			addMotorPart(overlay, t2, "Trunk3", "Trunk3", Vector3.new(0.34 * g, 0.34 * g, 0.85 * g), CFrame.new(0, 0, -0.48) * CFrame.Angles(math.rad(24), 0, 0), CFrame.new(0, 0, 0.38), def.accentColor, mat)
		end
		local earW = if isFullBeast then 1.55 else 1.15
		addMotorPart(overlay, head, "EarFlapL", "EarFlapL", Vector3.new(earW * g, 1.35 * g, 0.22), CFrame.new(-0.68, 0.12, 0.15) * CFrame.Angles(0, math.rad(24), 0), CFrame.new(earW * 0.48 * g, 0, 0), def.color, mat)
		addMotorPart(overlay, head, "EarFlapR", "EarFlapR", Vector3.new(earW * g, 1.35 * g, 0.22), CFrame.new(0.68, 0.12, 0.15) * CFrame.Angles(0, math.rad(-24), 0), CFrame.new(-earW * 0.48 * g, 0, 0), def.color, mat)

	elseif def.id == "serpent" then
		addMotorPart(overlay, torso, "HoodFlare", "HoodFlare", Vector3.new(2.75 * g, 1.85 * g, 0.28 * g), CFrame.new(0, 0.65, 0.48), CFrame.new(0, -0.5, 0), def.accentColor, mat)
		addMotorPart(overlay, head, "Jaw", "Jaw", Vector3.new(0.95 * g, 0.28 * g, 0.92 * g), CFrame.new(0, -0.42, -0.48), CFrame.new(0, 0, 0.35), def.color, mat)
		addWeldPart(overlay, head, "FangL", Vector3.new(0.12 * g, 0.45 * g, 0.12 * g), CFrame.new(-0.32, -0.35, -0.82) * CFrame.Angles(math.rad(168), 0, 0), ivory, Enum.Material.SmoothPlastic, nil, true)
		addWeldPart(overlay, head, "FangR", Vector3.new(0.12 * g, 0.45 * g, 0.12 * g), CFrame.new(0.32, -0.35, -0.82) * CFrame.Angles(math.rad(168), 0, 0), ivory, Enum.Material.SmoothPlastic, nil, true)
		buildArticulatedTail(overlay, torso, if isFullBeast then 4 else 2, 1.65, g, def.color, def.accentColor, mat, glowMat)

	elseif def.id == "hatching" then
		addMotorPart(overlay, head, "CrestPlume", "CrestPlume", Vector3.new(0.28 * g, (if isFullBeast then 1.35 else 0.95) * g, 0.88 * g), CFrame.new(0, 0.82, 0.12) * CFrame.Angles(math.rad(-22), 0, 0), CFrame.new(0, -0.4 * g, 0), def.accentColor, glowMat, nil, true)
		addWeldPart(overlay, head, "HatchBeak", Vector3.new(0.38 * g, 0.32 * g, 0.72 * g), CFrame.new(0, 0, -0.78), def.accentColor, Enum.Material.Metal, nil, true)
		addWeldPart(overlay, torso, "ShellPauldronL", Vector3.new(1.55 * g, 1.15 * g, 1.55 * g), CFrame.new(-1.45, 0.55, 0), ivory, Enum.Material.SmoothPlastic)
		addWeldPart(overlay, torso, "ShellPauldronR", Vector3.new(1.55 * g, 1.15 * g, 1.55 * g), CFrame.new(1.45, 0.55, 0), ivory, Enum.Material.SmoothPlastic)
		addMotorPart(overlay, torso, "WingBudL", "WingBudL", Vector3.new(1.95 * g, 1.15 * g, 0.24), CFrame.new(-1.05, 0.45, 0.72) * CFrame.Angles(0, math.rad(28), math.rad(16)), CFrame.new(0.9 * g, 0, 0), def.color, mat)
		addMotorPart(overlay, torso, "WingBudR", "WingBudR", Vector3.new(1.95 * g, 1.15 * g, 0.24), CFrame.new(1.05, 0.45, 0.72) * CFrame.Angles(0, math.rad(-28), math.rad(-16)), CFrame.new(-0.9 * g, 0, 0), def.color, mat)

	elseif def.id == "human" then
		addMotorPart(overlay, torso, "SashStrip", "SashStrip", Vector3.new(0.62 * g, 2.8 * g, 0.14), CFrame.new(0, 0.15, 0.78) * CFrame.Angles(math.rad(14), 0, 0), CFrame.new(0, 1.3 * g, 0), def.accentColor, Enum.Material.Fabric)
		if isFullBeast then
			addWeldPart(overlay, head, "AntlerL", Vector3.new(0.22 * g, 1.65 * g, 0.22 * g), CFrame.new(-0.56, 0.88, 0) * CFrame.Angles(math.rad(-18), 0, math.rad(32)), ivory, Enum.Material.SmoothPlastic)
			addWeldPart(overlay, head, "AntlerR", Vector3.new(0.22 * g, 1.65 * g, 0.22 * g), CFrame.new(0.56, 0.88, 0) * CFrame.Angles(math.rad(-18), 0, math.rad(-32)), ivory, Enum.Material.SmoothPlastic)
		end

	elseif def.id == "buddha" then
		local haloCount = if isFullBeast then 3 else 1
		local radii = { 1.95 * g, 2.55 * g, 3.15 * g }
		for rIdx = 1, haloCount do
			local pivot = addMotorPart(overlay, torso, "BuddhaHaloPivot_" .. tostring(rIdx), "HaloPivot" .. (if rIdx == 1 then "" else tostring(rIdx)), Vector3.new(0.1, 0.1, 0.1), CFrame.new(0, 0.7, 1.25 + (rIdx - 1) * 0.24), CFrame.new(), def.accentColor, mat)
			pivot.Transparency = 1
			pivot:SetAttribute("SpinDir", if rIdx % 2 == 1 then 1 else -1)
			local rad = radii[rIdx]
			local segs = 10
			for i = 1, segs do
				local ang = ((i - 1) / segs) * math.pi * 2
				local seg = addWeldPart(overlay, pivot, "BuddhaHalo_" .. tostring(rIdx) .. "_" .. tostring(i), Vector3.new(1.25 * g * (0.85 + rIdx * 0.15), 0.16 * g, 0.16 * g), CFrame.new(math.cos(ang) * rad, math.sin(ang) * rad, 0) * CFrame.Angles(0, 0, ang + math.pi * 0.5), def.accentColor, glowMat)
				if rIdx >= 2 then
					seg.Transparency = 0.35
				end
			end
		end

	elseif def.id == "phoenix" then
		addMotorPart(overlay, head, "CrestPlume", "CrestPlume", Vector3.new(0.26 * g, 1.15 * g, 0.9 * g), CFrame.new(0, 0.85, 0.25) * CFrame.Angles(math.rad(-24), 0, 0), CFrame.new(0, -0.45 * g, 0), def.accentColor, glowMat, nil, true)
		buildArticulatedWings(overlay, torso, isFullBeast, g, if isFullBeast then 3.2 else 4.0, 2.8, 2.2, def.color, def.accentColor, glowMat)
		local plumeCount = if isFullBeast then 3 else 1
		for pIdx = 1, plumeCount do
			local yaw = math.rad((pIdx - 2) * 18)
			addMotorPart(overlay, torso, "TailPlume_" .. tostring(pIdx), "TailPlume" .. tostring(pIdx), Vector3.new(0.32 * g, 0.24 * g, 2.6 * g), CFrame.new((pIdx - 2) * 0.35, -0.78, 0.85) * CFrame.Angles(math.rad(-14), yaw, 0), CFrame.new(0, 0, -1.2), def.accentColor, glowMat)
		end
		local phoenixAnchor = makeAuraAnchor(overlay, torso, "PhoenixAuraAnchor")
		local ember = Instance.new("ParticleEmitter")
		ember.Name = "PhoenixEmbers"
		ember.Rate = 10
		ember.Lifetime = NumberRange.new(0.5, 1.0)
		ember.Speed = NumberRange.new(2, 4)
		ember.Color = ColorSequence.new(def.color, def.accentColor)
		ember.Size = NumberSequence.new(0.35, 0.05)
		ember.LightEmission = 0.8
		ember.Parent = phoenixAnchor

	elseif def.id == "allosaurus" then
		addWeldPart(overlay, head, "DinoCrest", Vector3.new(0.34 * g, 0.52 * g, 1.35 * g), CFrame.new(0, 0.72, -0.15), def.accentColor, mat, nil, true)
		addMotorPart(overlay, head, "JawVisor", "Jaw", Vector3.new(1.38 * g, 0.42 * g, 1.15 * g), CFrame.new(0, -0.35, -0.35), CFrame.new(0, 0, 0.35), def.color, Enum.Material.Metal)
		for i = 1, (if isFullBeast then 4 else 2) do
			addWeldPart(overlay, torso, "Spine_" .. tostring(i), Vector3.new(0.24 * g, 0.54 * g, 0.44 * g), CFrame.new(0, 0.75 - i * 0.45, 0.72), def.accentColor, mat, nil, true)
		end
		buildArticulatedTail(overlay, torso, if isFullBeast then 3 else 2, 1.65, g, def.color, def.accentColor, mat, mat)

	elseif def.id == "pteranodon" then
		addMotorPart(overlay, head, "HeadCrest", "HeadCrest", Vector3.new(0.24 * g, 0.62 * g, 1.95 * g), CFrame.new(0, 0.55, 0.52) * CFrame.Angles(math.rad(18), 0, 0), CFrame.new(0, 0, -0.75), def.color, mat, nil, true)
		addWeldPart(overlay, head, "BeakVisor", Vector3.new(0.32 * g, 0.34 * g, 1.45 * g), CFrame.new(0, 0.02, -1.05), def.accentColor, mat, nil, true)
		buildArticulatedWings(overlay, torso, isFullBeast, g, if isFullBeast then 3.3 else 4.0, 2.9, 2.0, def.color, def.accentColor, mat)

	elseif def.id == "brachiosaurus" then
		addWeldPart(overlay, torso, "ShoulderMantle", Vector3.new(2.55 * g, 1.25 * g, 1.65 * g), CFrame.new(0, 0.72, 0.05), def.color, mat)
		addWeldPart(overlay, head, "DomedCrest", Vector3.new(0.68 * g, 0.62 * g, 0.92 * g), CFrame.new(0, 0.72, -0.15), def.accentColor, mat, Enum.PartType.Ball)
		local segs = if isFullBeast then 3 else 2
		local prevN: BasePart = torso
		for i = 1, segs do
			local c0 = if i == 1 then CFrame.new(0, 1.0, -0.12) else CFrame.new(0, 0.78 * g, 0)
			prevN = addMotorPart(overlay, prevN, "Neck" .. tostring(i), "Neck" .. tostring(i), Vector3.new((0.92 - i * 0.1) * g, 1.35 * g, (0.92 - i * 0.1) * g), c0, CFrame.new(0, -0.6 * g, 0), def.color, mat)
		end
		buildArticulatedTail(overlay, torso, if isFullBeast then 3 else 2, 1.75, g, def.color, def.accentColor, mat, mat)

	elseif def.id == "mammoth" then
		addWeldPart(overlay, torso, "ShaggyMantle", Vector3.new(2.65 * g, 1.32 * g, 1.85 * g), CFrame.new(0, 0.65, 0.12), def.color, Enum.Material.Fabric)
		addWeldPart(overlay, head, "TuskL", Vector3.new(0.32 * g, (if isFullBeast then 2.15 else 1.75) * g, 0.32 * g), CFrame.new(-0.62, -0.35, -0.95) * CFrame.Angles(math.rad(-68), 0, math.rad(16)), ivory, Enum.Material.SmoothPlastic)
		addWeldPart(overlay, head, "TuskR", Vector3.new(0.32 * g, (if isFullBeast then 2.15 else 1.75) * g, 0.32 * g), CFrame.new(0.62, -0.35, -0.95) * CFrame.Angles(math.rad(-68), 0, math.rad(-16)), ivory, Enum.Material.SmoothPlastic)
		local t1 = addMotorPart(overlay, head, "Trunk1", "Trunk1", Vector3.new(0.55 * g, 0.55 * g, 1.35 * g), CFrame.new(0, -0.22, -0.85) * CFrame.Angles(math.rad(18), 0, 0), CFrame.new(0, 0, 0.55), def.color, mat)
		local t2 = addMotorPart(overlay, t1, "Trunk2", "Trunk2", Vector3.new(0.42 * g, 0.42 * g, 1.15 * g), CFrame.new(0, 0, -0.68) * CFrame.Angles(math.rad(30), 0, 0), CFrame.new(0, 0, 0.5), def.color, mat)
		if isFullBeast then
			addMotorPart(overlay, t2, "Trunk3", "Trunk3", Vector3.new(0.34 * g, 0.34 * g, 0.92 * g), CFrame.new(0, 0, -0.58) * CFrame.Angles(math.rad(22), 0, 0), CFrame.new(0, 0, 0.4), def.accentColor, mat)
		end
		addMotorPart(overlay, head, "EarL", "EarL", Vector3.new(1.05 * g, 1.18 * g, 0.22), CFrame.new(-0.72, 0.14, 0.18), CFrame.new(0.45 * g, 0, 0), def.color, mat)
		addMotorPart(overlay, head, "EarR", "EarR", Vector3.new(1.05 * g, 1.18 * g, 0.22), CFrame.new(0.72, 0.14, 0.18), CFrame.new(-0.45 * g, 0, 0), def.color, mat)

	elseif def.id == "leopard" then
		addMotorPart(overlay, head, "EarL", "EarL", Vector3.new(0.32 * g, 0.48 * g, 0.24 * g), CFrame.new(-0.48, 0.68, 0.05) * CFrame.Angles(0, 0, math.rad(18)), CFrame.new(0, -0.2 * g, 0), def.color, mat, nil, true)
		addMotorPart(overlay, head, "EarR", "EarR", Vector3.new(0.32 * g, 0.48 * g, 0.24 * g), CFrame.new(0.48, 0.68, 0.05) * CFrame.Angles(0, 0, math.rad(-18)), CFrame.new(0, -0.2 * g, 0), def.color, mat, nil, true)
		addMotorPart(overlay, head, "Jaw", "Jaw", Vector3.new(1.02 * g, 0.30 * g, 0.78 * g), CFrame.new(0, -0.4, -0.42), CFrame.new(0, 0, 0.28), def.accentColor, mat)
		addWeldPart(overlay, torso, "SpotPadL", Vector3.new(0.55 * g, 0.55 * g, 0.12), CFrame.new(-0.55, 0.28, -0.68), Color3.fromRGB(48, 36, 28), mat)
		addWeldPart(overlay, torso, "SpotPadR", Vector3.new(0.55 * g, 0.55 * g, 0.12), CFrame.new(0.55, -0.18, -0.68), Color3.fromRGB(48, 36, 28), mat)
		buildArticulatedTail(overlay, torso, if isFullBeast then 3 else 2, 1.55, g, def.color, def.accentColor, mat, glowMat)

	elseif def.id == "azure_dragon" then
		addWeldPart(overlay, head, "AntlerL", Vector3.new(0.24 * g, 1.75 * g, 0.24 * g), CFrame.new(-0.5, 0.85, 0.1) * CFrame.Angles(math.rad(-26), 0, math.rad(28)), def.accentColor, glowMat)
		addWeldPart(overlay, head, "AntlerR", Vector3.new(0.24 * g, 1.75 * g, 0.24 * g), CFrame.new(0.5, 0.85, 0.1) * CFrame.Angles(math.rad(-26), 0, math.rad(-28)), def.accentColor, glowMat)
		addMotorPart(overlay, head, "WhiskerL", "WhiskerL", Vector3.new(1.35 * g, 0.10 * g, 0.10 * g), CFrame.new(-0.52, -0.12, -0.58) * CFrame.Angles(0, math.rad(22), math.rad(-14)), CFrame.new(0.62 * g, 0, 0), def.accentColor, glowMat)
		addMotorPart(overlay, head, "WhiskerR", "WhiskerR", Vector3.new(1.35 * g, 0.10 * g, 0.10 * g), CFrame.new(0.52, -0.12, -0.58) * CFrame.Angles(0, math.rad(-22), math.rad(14)), CFrame.new(-0.62 * g, 0, 0), def.accentColor, glowMat)
		for i = 1, 3 do
			addWeldPart(overlay, torso, "SpineScale_" .. tostring(i), Vector3.new(0.24, 0.58 * g, 0.48), CFrame.new(0, 0.7 - i * 0.55, 0.72), def.accentColor, glowMat, nil, true)
		end
		buildArticulatedWings(overlay, torso, isFullBeast, g, if isFullBeast then 3.2 else 4.0, 2.8, 2.2, def.color, def.accentColor, glowMat)
		buildArticulatedTail(overlay, torso, if isFullBeast then 4 else 2, 1.65, g, def.color, def.accentColor, mat, glowMat)
	else
		-- Generic fallback for locked preview Zoans
		buildArticulatedTail(overlay, torso, 2, 1.5, g, def.color, def.accentColor, mat, if isMythical then glowMat else mat)
	end

	-- Claws/Talons vs. Heavy Paws/Palms on Hands
	local function attachHandGear(hand: BasePart?, side: string)
		if not hand then return end
		if def.m1Style == "ZoanClaw" then
			for i = -1, 1 do
				addWeldPart(overlay, hand, "Claw_" .. side .. tostring(i), Vector3.new(0.14 * g, 0.14 * g, 1.35 * g), CFrame.new(i * 0.24, -0.25, -0.85), def.accentColor, glowMat)
			end
		else
			addWeldPart(overlay, hand, "HeavyPaw_" .. side, Vector3.new(1.25 * g, 1.25 * g, 1.25 * g), CFrame.new(0, -0.2, 0), def.color, mat)
		end
	end
	attachHandGear(rHand, "R")
	attachHandGear(lHand, "L")

	-- Register Zoan highlight preferences on the single priority TarosCharacterHighlight
	character:SetAttribute("_ZoanFillColor", def.color)
	character:SetAttribute("_ZoanOutlineColor", def.accentColor)
	character:SetAttribute("_ZoanFillTransparency", if def.id == "buddha" then 0.35 elseif isFullBeast then 0.68 else 0.80)
	ZoanRigBuilder.syncCharacterHighlight(character)

	CollectionService:AddTag(overlay, "AnimatedZoanOverlay")
	overlay.Parent = character
	return true
end

function ZoanRigBuilder.clearLogiaWeaponLimb(character: Model)
	local old = character:FindFirstChild("TarosLogiaWeaponLimb")
	if old then
		old:Destroy()
	end
end

function ZoanRigBuilder.applyLogiaWeaponLimb(character: Model, fruitDef: DevilFruitTypes.DevilFruitDef?, busoActive: boolean?): boolean
	ZoanRigBuilder.clearLogiaWeaponLimb(character)
	if not fruitDef or fruitDef.family ~= "Logia" then
		return false
	end
	local style = fruitDef.m1Style
	if style ~= "LogiaSword" and style ~= "LogiaSpear" and style ~= "LogiaBigFist" then
		return false
	end

	local rHand = (character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm")) :: BasePart?
	local lHand = (character:FindFirstChild("LeftHand") or character:FindFirstChild("Left Arm")) :: BasePart?
	if not rHand then
		return false
	end

	local isHaki = busoActive == true
	local model = Instance.new("Model")
	model.Name = "TarosLogiaWeaponLimb"
	model:SetAttribute("BusoCoated", isHaki)

	local outerCol = if isHaki then BUSO_OBSIDIAN_COLOR else PbrPalette.clampAlbedo(fruitDef.color, false)
	local outerMat = if isHaki then Enum.Material.Metal else Enum.Material.Neon
	local coreAccent = PbrPalette.clampAlbedo(fruitDef.accentColor, false)

	if style == "LogiaSword" then
		-- Glowing elemental core preserved even under Buso coating
		local core = addWeldPart(model, rHand, "LogiaBladeCore", Vector3.new(0.16, 0.34, 4.2), CFrame.new(0, -0.2, -2.5), if isHaki then coreAccent else Color3.fromRGB(214, 212, 208), Enum.Material.Neon)
		PbrPalette.applySurface(core, "TarosEmissiveCore", if isHaki then coreAccent else Color3.fromRGB(214, 212, 208))
		local sheath = addWeldPart(model, rHand, "LogiaBladeSheath", Vector3.new(0.28, 0.56, 4.6), CFrame.new(0, -0.2, -2.65), outerCol, outerMat)
		sheath.Transparency = if isHaki then 0.22 else 0.38
		if isHaki then
			PbrPalette.applySurface(sheath, "TarosObsidianHaki", BUSO_OBSIDIAN_COLOR)
		end
		local tip = addWeldPart(model, core, "LogiaBladeTip", Vector3.new(0.24, 0.52, 1.1), CFrame.new(0, 0, -2.65) * CFrame.Angles(0, math.rad(180), 0), coreAccent, Enum.Material.Neon, nil, true)
		PbrPalette.applySurface(tip, "TarosEmissiveCore", coreAccent)
	elseif style == "LogiaSpear" then
		local shaft = addWeldPart(model, rHand, "LogiaSpearShaft", Vector3.new(0.22, 0.22, 6.2), CFrame.new(0, -0.2, -2.4), outerCol, outerMat)
		if isHaki then
			PbrPalette.applySurface(shaft, "TarosObsidianHaki", BUSO_OBSIDIAN_COLOR)
			local sCore = addWeldPart(model, shaft, "LogiaSpearCore", Vector3.new(0.12, 0.12, 5.8), CFrame.new(0, 0, 0), fruitDef.color, Enum.Material.Neon)
			PbrPalette.applySurface(sCore, "TarosEmissiveCore", fruitDef.color)
		end
		local head = addWeldPart(model, rHand, "LogiaSpearHead", Vector3.new(0.32, 0.72, 1.65), CFrame.new(0, -0.2, -5.85) * CFrame.Angles(0, math.rad(180), 0), coreAccent, Enum.Material.Neon, nil, true)
		PbrPalette.applySurface(head, "TarosEmissiveCore", coreAccent)
	elseif style == "LogiaBigFist" then
		for _, pair in ipairs({ { rHand, "R" }, { lHand, "L" } }) do
			local hand = pair[1] :: BasePart?
			if hand then
				local side = pair[2] :: string
				local fist = addWeldPart(model, hand, "LogiaBigFist_" .. side, Vector3.new(2.1, 2.1, 2.1), CFrame.new(0, -0.45, -0.2), outerCol, outerMat, Enum.PartType.Ball)
				fist.Transparency = if isHaki then 0.28 else 0.20
				if isHaki then
					PbrPalette.applySurface(fist, "TarosObsidianHaki", BUSO_OBSIDIAN_COLOR)
					local fCore = addWeldPart(model, fist, "LogiaFistCore_" .. side, Vector3.new(1.25, 1.25, 1.25), CFrame.new(0, 0, 0), fruitDef.color, Enum.Material.Neon, Enum.PartType.Ball)
					PbrPalette.applySurface(fCore, "TarosEmissiveCore", fruitDef.color)
				end
				local ring = addWeldPart(model, hand, "LogiaWristRing_" .. side, Vector3.new(0.35, 1.65, 1.65), CFrame.new(0, 0.15, 0) * CFrame.Angles(0, 0, math.rad(90)), if isHaki then BUSO_OBSIDIAN_COLOR else coreAccent, outerMat, Enum.PartType.Cylinder)
				if isHaki then
					PbrPalette.applySurface(ring, "TarosObsidianHaki", BUSO_OBSIDIAN_COLOR)
				end
				local emitter = Instance.new("ParticleEmitter")
				emitter.Rate = 8
				emitter.Lifetime = NumberRange.new(0.35, 0.7)
				emitter.Speed = NumberRange.new(1, 3)
				emitter.Color = ColorSequence.new(fruitDef.color, fruitDef.accentColor)
				emitter.Size = NumberSequence.new(0.3, 0.05)
				emitter.LightEmission = 0.75
				emitter.Parent = fist
			end
		end
	end

	model.Parent = character
	return true
end

local function getBusoLimbNames(stage: number): { string }
	local out: { string } = {}
	if stage >= 1 then
		for _, n in ipairs({ "LeftHand", "RightHand" }) do table.insert(out, n) end
	end
	if stage >= 2 then
		for _, n in ipairs({ "LeftLowerArm", "RightLowerArm", "LeftUpperArm", "RightUpperArm", "Left Arm", "Right Arm", "LeftFoot", "RightFoot", "LeftLowerLeg", "RightLowerLeg" }) do
			table.insert(out, n)
		end
	end
	if stage >= 3 then
		for _, n in ipairs({ "LeftUpperLeg", "RightUpperLeg", "Left Leg", "Right Leg" }) do
			table.insert(out, n)
		end
	end
	if stage >= 4 then
		for _, n in ipairs({ "LowerTorso", "UpperTorso", "Torso" }) do
			table.insert(out, n)
		end
	end
	if stage >= 5 then
		table.insert(out, "Head")
	end
	return out
end

function ZoanRigBuilder.applyBusoCoating(character: Model, stage: number, auraColor: Color3?)
	-- First restore any previously coated parts so toggling off / downgrading is always clean
	for _, child in ipairs(character:GetChildren()) do
		if child:IsA("BasePart") then
			restoreBusoPart(child)
		end
	end
	destroyLegacyHighlights(character)

	if stage <= 0 then
		character:SetAttribute("_BusoStage", 0)
		character:SetAttribute("_BusoAuraColor", nil)
		character:SetAttribute("_BusoCoatColor", nil)
		ZoanRigBuilder.syncCharacterHighlight(character)
		return
	end

	local clamped = math.clamp(math.floor(stage), 1, 5)
	local baseColor = auraColor or BUSO_OBSIDIAN_COLOR
	local coatColor = PbrPalette.clampAlbedo(BUSO_OBSIDIAN_COLOR:Lerp(baseColor, 0.35), true)
	local targets: { [string]: boolean } = {}
	for _, n in ipairs(getBusoLimbNames(clamped)) do
		targets[n] = true
	end

	for _, child in ipairs(character:GetChildren()) do
		if child:IsA("BasePart") and targets[child.Name] then
			if not savedBusoParts[child] then
				savedBusoParts[child] = {
					color = child.Color,
					material = child.Material,
					reflectance = child.Reflectance,
					materialVariant = child.MaterialVariant,
				}
			end
			PbrPalette.applySurface(child, "TarosObsidianHaki", coatColor)
		end
	end

	character:SetAttribute("_BusoStage", clamped)
	character:SetAttribute("_BusoAuraColor", baseColor)
	character:SetAttribute("_BusoCoatColor", coatColor)
	ZoanRigBuilder.syncCharacterHighlight(character)
end

function ZoanRigBuilder.applyPathwayAura(character: Model, sequenceNum: number?, hexColor: string?)
	local old = character:FindFirstChild("TarosPathwayAura")
	if old then old:Destroy() end
	cleanupLegacyTorsoEffects(character)

	if not sequenceNum or sequenceNum > 4 then
		return
	end

	local torso = (character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso")) :: BasePart?
	if not torso then return end

	local col = hexToColor3(hexColor)
	local model = Instance.new("Model")
	model.Name = "TarosPathwayAura"

	-- Offset halo pivots behind UpperTorso (+0.65 Y, +1.25 Z+) so camera sightlines stay clear
	local isArch = (sequenceNum == 1)
	local ringCount = if isArch then 3 else 1
	local ringRadii = if isArch then { 1.65, 2.35, 3.05 } else { 1.95 }
	local segs = 12
	for rIdx = 1, ringCount do
		local rad = ringRadii[rIdx]
		local tilt = if isArch then math.rad((rIdx - 2) * 24) else math.rad(12)
		local zBack = 1.25 + (rIdx - 1) * 0.22
		local pivot = addMotorPart(
			model,
			torso,
			"PathwayHaloPivot_" .. tostring(rIdx),
			"HaloPivot" .. (if rIdx == 1 then "" else tostring(rIdx)),
			Vector3.new(0.1, 0.1, 0.1),
			CFrame.new(0, 0.65, zBack) * CFrame.Angles(tilt, 0, math.rad(rIdx * 15)),
			CFrame.new(),
			col,
			Enum.Material.SmoothPlastic
		)
		pivot.Transparency = 1
		pivot:SetAttribute("SpinDir", if rIdx % 2 == 1 then 1 else -1)
		local segLen = (2 * math.pi * rad / segs) * 1.12
		local minTrans = if rIdx == 1 then 0.20 else 0.40 -- strictly >= 0.35 on outer rings
		for i = 1, segs do
			local ang = ((i - 1) / segs) * math.pi * 2
			local seg = addWeldPart(
				model,
				pivot,
				"HaloSeg_" .. tostring(rIdx) .. "_" .. tostring(i),
				Vector3.new(segLen, 0.09, 0.09),
				CFrame.new(math.cos(ang) * rad, math.sin(ang) * rad, 0) * CFrame.Angles(0, 0, ang + math.pi * 0.5),
				col,
				Enum.Material.Neon
			)
			seg.Transparency = minTrans
			seg:SetAttribute("MinTransparency", minTrans)
			seg:SetAttribute("IsPathwayOuterRing", rIdx >= 2)
		end
	end

	-- Lightweight invisible anchor welded inside TarosPathwayAura so zero particles/trails/lights leak on torso
	local auraAnchor = makeAuraAnchor(model, torso, "PathwayAuraAnchor")

	local motes = Instance.new("ParticleEmitter")
	motes.Name = "PathwayRuneMotes"
	motes:SetAttribute("TarosManagedAura", true)
	motes.Rate = if isArch then 12 else 6
	motes.Lifetime = NumberRange.new(0.8, 1.5)
	motes.Speed = NumberRange.new(1.5, 3.2)
	motes.Color = ColorSequence.new(col)
	motes.Size = NumberSequence.new(0.24, 0.04)
	motes.LightEmission = 0.85
	motes.Parent = auraAnchor

	if isArch then
		for idx, side in ipairs({ -1.3, 1.3 }) do
			local a0 = Instance.new("Attachment")
			a0.Name = "PathwayAuraAtt0_" .. tostring(idx)
			a0:SetAttribute("TarosManagedAura", true)
			a0.Position = Vector3.new(side, 0.8, 0.5)
			a0.Parent = auraAnchor
			local a1 = Instance.new("Attachment")
			a1.Name = "PathwayAuraAtt1_" .. tostring(idx)
			a1:SetAttribute("TarosManagedAura", true)
			a1.Position = Vector3.new(side, -0.8, 0.5)
			a1.Parent = auraAnchor
			local tr = Instance.new("Trail")
			tr.Name = "PathwayAuraTrail_" .. tostring(idx)
			tr:SetAttribute("TarosManagedAura", true)
			tr.Attachment0 = a0
			tr.Attachment1 = a1
			tr.Lifetime = 0.5
			tr.LightEmission = 0.9
			tr.Color = ColorSequence.new(col)
			tr.Transparency = NumberSequence.new(0.35, 1.0)
			tr.Parent = auraAnchor
		end

		local pl = Instance.new("PointLight")
		pl.Name = "ArchSequenceLight"
		pl:SetAttribute("TarosManagedAura", true)
		pl.Color = col
		pl.Brightness = 0.9
		pl.Range = 14
		pl.Parent = auraAnchor
	end

	CollectionService:AddTag(model, "AnimatedPathwayAura")
	model.Parent = character
end

return ZoanRigBuilder
