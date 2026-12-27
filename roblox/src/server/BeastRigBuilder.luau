--!strict
-- Blender-Free Procedural 3D Transformation Builder
--   * Beast Form Toggle: "Base" | "Hybrid" | "FullBeast" with ALL 21 core BEAST_PROFILES,
--     distinct Hybrid vs. FullBeast silhouettes, Motor6D articulation, CanCollide=false overlays,
--     capped server hurtbox attributes (ServerHurtboxRadius <= 6.5), and clean R15/R6 restore.
--   * Uses late-2026 EditableMesh:BatchAdd(Enum.MeshAttribute.Vertex / Face, ...) +
--     AssetService:CreateDataModelContentAsync(em) freeze + em:Destroy() (per-vertex & primitive fallback).
--   * Elemental Weapon Limbs: ElementalSword, ElementalSpear, ElementalBigFist
--     (with obsidian Aura #161220 outer shell + glowing core).
--   * Aura Stage 1-5 Progressive Limb Coating (cleanly restores Color/Material/Reflectance on stage 0).
--   * Single Priority Highlight per character: TarosCharacterHighlight (Aura Stage 5 > Beast > Default).
--   * Pathway Rank 4 Demigod & Rank 1 Arch-Rank Aura Rings (offset behind UpperTorso for camera sightlines).
--   * Explicit cleanup of savedR15Scales, savedR6Sizes, savedHipHeight on PlayerRemoving / CharacterRemoving / restore.
-- Strictly player-avatar transforms (ZERO wild world creatures/animals, ZERO Rock/Mud on BaseParts).

local AssetService = game:GetService("AssetService")
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Herbs = Shared:WaitForChild("Herbs")
local PbrPalette = require(Shared:WaitForChild("PbrPalette"))
local SpiritHerbRegistry = require(Herbs:WaitForChild("SpiritHerbRegistry"))
local SpiritHerbTypes = require(Herbs:WaitForChild("SpiritHerbTypes"))

export type BeastForm = "Base" | "Hybrid" | "FullBeast"

export type BeastProfile = {
	hybridScale: number,
	beastScale: number,
	preservesWeapons: boolean?,
	m1ReachMult: number?,
	drBonus: number?,
	flightBoost: boolean?,
	regenMult: number?,
	speedMult: number?,
}

local BeastRigBuilder = {}

-- All 21 Core Beast Profiles (10 Common/Uncommon + 2 Rare + 9 Legendary/Mythical)
BeastRigBuilder.BEAST_PROFILES = {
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
	golden_giant = { hybridScale = 1.65, beastScale = 3.20, preservesWeapons = true, m1ReachMult = 2.6, drBonus = 0.35 },
	phoenix = { hybridScale = 1.15, beastScale = 1.90, flightBoost = true, regenMult = 1.35 },
	allosaurus = { hybridScale = 1.22, beastScale = 2.10, drBonus = 0.16 },
	pteranodon = { hybridScale = 1.18, beastScale = 1.95, flightBoost = true },
	brachiosaurus = { hybridScale = 1.34, beastScale = 2.65, drBonus = 0.25, m1ReachMult = 1.45 },
	mammoth = { hybridScale = 1.30, beastScale = 2.35, drBonus = 0.30 },
	leopard = { hybridScale = 1.18, beastScale = 1.55, speedMult = 1.28 },
	blue_dragon = { hybridScale = 1.25, beastScale = 2.60, flightBoost = true, drBonus = 0.22 },
} :: { [string]: BeastProfile }

local DEFAULT_BEAST_PROFILE: BeastProfile = {
	hybridScale = 1.18,
	beastScale = 1.75,
	drBonus = 0.12,
}

local AURA_OBSIDIAN_COLOR = Color3.fromRGB(22, 18, 32) -- #161220
local MAX_SERVER_HURTBOX_RADIUS = 6.5
local MAX_SERVER_HURTBOX_HEIGHT = 14.0
local CHARACTER_HIGHLIGHT_NAME = "TarosCharacterHighlight"
local LEGACY_HIGHLIGHT_NAMES = { "TarosBeastHighlight", "TarosAuraStage5Rim" }

local R15_SCALE_NAMES = { "BodyHeightScale", "BodyWidthScale", "BodyDepthScale", "HeadScale" }
local R6_PART_NAMES = { "Torso", "Head", "Left Arm", "Right Arm", "Left Leg", "Right Leg" }

type SavedPartStyle = {
	color: Color3,
	material: Enum.Material,
	reflectance: number,
	materialVariant: string,
}

local savedR15Scales: { [Model]: { [string]: number } } = setmetatable({}, { __mode = "k" }) :: any
local savedR6Sizes: { [Model]: { [string]: Vector3 } } = setmetatable({}, { __mode = "k" }) :: any
local savedHipHeight: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
local savedAuraParts: { [BasePart]: SavedPartStyle } = setmetatable({}, { __mode = "k" }) :: any
local savedBodyTintParts: { [BasePart]: SavedPartStyle } = setmetatable({}, { __mode = "k" }) :: any
local playerCharConnections: { [number]: RBXScriptConnection } = {}
local cleanupWired = false

local function hexToColor3(hex: string?): Color3
	if typeof(hex) ~= "string" then
		return Color3.fromRGB(168, 112, 214)
	end
	local clean = string.gsub(hex, "#", "")
	if #clean ~= 6 then
		return Color3.fromRGB(168, 112, 214)
	end
	local r = math.min(217, tonumber(string.sub(clean, 1, 2), 16) or 168)
	local g = math.min(217, tonumber(string.sub(clean, 3, 4), 16) or 112)
	local b = math.min(217, tonumber(string.sub(clean, 5, 6), 16) or 214)
	return Color3.fromRGB(r, g, b)
end

local AnimationRegistry: any = nil
do
	local shared = ReplicatedStorage:FindFirstChild("Shared")
	local animMod = shared and shared:FindFirstChild("AnimationRegistry")
	if animMod then
		local ok, mod = pcall(require, animMod)
		if ok then
			AnimationRegistry = mod
		end
	end
end

local BEAST_ANIM_CLIPS: { [string]: string } = {
	idle = "beast_idle",
	sprint = "beast_sprint",
	roar = "beast_roar",
	clawSlash = "beast_claw_slash",
}

local MATERIAL_TO_PRESET: { [Enum.Material]: string } = {
	[Enum.Material.Metal] = "TarosForgedSteel",
	[Enum.Material.Glass] = "TarosEmissiveCore",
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
		if safeMat == Enum.Material.Glass then
			p.Color = Color3.new(math.clamp(color.R, 0.04, 0.85), math.clamp(color.G, 0.04, 0.85), math.clamp(color.B, 0.04, 0.85))
			p.Transparency = 0.16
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
	ArchRankLight = true,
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

-- Helper: populate EditableMesh using late-2026 BatchAdd(Enum.MeshAttribute.Vertex/Face, ...)
-- with clean per-vertex AddVertex/AddTriangle fallback, then freeze via CreateDataModelContentAsync + Destroy.
local function buildAndFreezeMeshPart(verts: { Vector3 }, tris: { { number } }): BasePart?
	local ok, meshPart = pcall(function()
		local createFn = (AssetService :: any).CreateEditableMesh
		local createMeshPartFn = (AssetService :: any).CreateMeshPartAsync
		if type(createFn) ~= "function" or type(createMeshPartFn) ~= "function" then
			return nil
		end
		local em = (AssetService :: any):CreateEditableMesh()
		if not em then
			return nil
		end

		local vertIds: { any } = {}
		local vBatchOk, vBatchRes = pcall(function()
			local batchFn = em.BatchAdd
			local attrEnum = (Enum :: any).MeshAttribute
			if type(batchFn) == "function" and attrEnum and attrEnum.Vertex then
				return batchFn(em, attrEnum.Vertex, verts)
			end
			return nil
		end)
		if vBatchOk and type(vBatchRes) == "table" and #vBatchRes == #verts then
			vertIds = vBatchRes
		else
			for i = 1, #verts do
				vertIds[i] = em:AddVertex(verts[i])
			end
		end

		local faceTuples: { { any } } = table.create(#tris)
		for i = 1, #tris do
			local tri = tris[i]
			faceTuples[i] = { vertIds[tri[1]], vertIds[tri[2]], vertIds[tri[3]] }
		end

		local fBatchOk, fBatchRes = pcall(function()
			local batchFn = em.BatchAdd
			local attrEnum = (Enum :: any).MeshAttribute
			if type(batchFn) == "function" and attrEnum and attrEnum.Face then
				return batchFn(em, attrEnum.Face, faceTuples)
			end
			return nil
		end)
		if not (fBatchOk and type(fBatchRes) == "table" and #fBatchRes == #faceTuples) then
			for i = 1, #faceTuples do
				local ft = faceTuples[i]
				em:AddTriangle(ft[1], ft[2], ft[3])
			end
		end

		local contentObj: any = nil
		local freezeOk, frozen = pcall(function()
			local freezeFn = (AssetService :: any).CreateDataModelContentAsync
			if type(freezeFn) == "function" then
				return freezeFn(AssetService, em)
			end
			return nil
		end)
		if freezeOk and frozen ~= nil then
			contentObj = frozen
		end

		if contentObj == nil then
			local cOk, cRes = pcall(function()
				local contentLib = (Content :: any)
				if type(contentLib) == "table" and type(contentLib.fromObject) == "function" then
					return contentLib.fromObject(em)
				end
				return nil
			end)
			if cOk and cRes ~= nil then
				contentObj = cRes
			end
		end

		local mp: any = nil
		if contentObj ~= nil then
			local mpOk, built = pcall(function()
				return (AssetService :: any):CreateMeshPartAsync(contentObj)
			end)
			if mpOk and built and built:IsA("BasePart") then
				mp = built
			end
		end

		-- Free editable mesh RAM immediately after freezing
		pcall(function()
			em:Destroy()
		end)
		return mp
	end)

	if ok and meshPart ~= nil then
		return meshPart
	end
	return nil
end

-- Cached pcall-guarded BatchAdd EditableMesh templates for Beast horns, crests, fins & wing plates
-- Falls back seamlessly to primitive Part/WedgePart on 8GB-RAM devices or unpublished places.
type BeastSculptKind = "Horn" | "WingPlate" | "DorsalFin"
local editableBeastCache: { [BeastSculptKind]: BasePart? } = {}
local editableBeastAttempted: { [BeastSculptKind]: boolean } = {}

local function getEditableBeastTemplate(kind: BeastSculptKind): BasePart?
	if editableBeastAttempted[kind] then
		return editableBeastCache[kind]
	end
	editableBeastAttempted[kind] = true

	local mp: BasePart? = nil
	if kind == "Horn" then
		mp = buildAndFreezeMeshPart({
			Vector3.new(-0.5, -0.5, -0.5),
			Vector3.new(0.5, -0.5, -0.5),
			Vector3.new(0.5, -0.5, 0.5),
			Vector3.new(-0.5, -0.5, 0.5),
			Vector3.new(0.0, 0.5, -0.22),
		}, {
			{ 1, 2, 5 }, { 2, 3, 5 }, { 3, 4, 5 }, { 4, 1, 5 },
			{ 1, 3, 2 }, { 1, 4, 3 },
		})
	elseif kind == "WingPlate" then
		mp = buildAndFreezeMeshPart({
			Vector3.new(-0.5, 0.15, -0.35),
			Vector3.new(-0.5, -0.15, 0.35),
			Vector3.new(0.05, 0.28, -0.5),
			Vector3.new(0.05, -0.18, 0.48),
			Vector3.new(0.5, 0.08, -0.12),
			Vector3.new(0.5, -0.05, 0.22),
		}, {
			{ 1, 3, 4 }, { 1, 4, 2 }, { 3, 5, 6 }, { 3, 6, 4 },
			{ 4, 3, 1 }, { 2, 4, 1 }, { 6, 5, 3 }, { 4, 6, 3 },
		})
	else
		mp = buildAndFreezeMeshPart({
			Vector3.new(-0.5, -0.5, 0.5),
			Vector3.new(0.5, -0.5, 0.5),
			Vector3.new(0.0, -0.5, -0.5),
			Vector3.new(0.0, 0.5, 0.25),
		}, {
			{ 1, 2, 4 }, { 2, 3, 4 }, { 3, 1, 4 }, { 1, 3, 2 },
		})
	end

	editableBeastCache[kind] = mp
	return mp
end

local function inferBeastSculptKind(partName: string): BeastSculptKind?
	if string.find(partName, "Horn", 1, true) or string.find(partName, "Antler", 1, true) or string.find(partName, "Claw", 1, true) or string.find(partName, "Tusk", 1, true) then
		return "Horn"
	elseif string.find(partName, "Wing", 1, true) or string.find(partName, "Feather", 1, true) then
		return "WingPlate"
	elseif string.find(partName, "Crest", 1, true) or string.find(partName, "Fin", 1, true) or string.find(partName, "Spine", 1, true) then
		return "DorsalFin"
	end
	return nil
end

function BeastRigBuilder.createSculptedOverlayPart(
	parent: Instance,
	name: string,
	kind: BeastSculptKind?,
	size: Vector3,
	color: Color3,
	material: Enum.Material,
	fallbackShape: Enum.PartType?,
	fallbackWedge: boolean?
): BasePart
	if kind ~= nil then
		local tmpl = getEditableBeastTemplate(kind)
		if tmpl ~= nil then
			local clone = tmpl:Clone()
			clone.Name = name
			clone.Size = size
			clone.Color = PbrPalette.clampAlbedo(color, material == Enum.Material.Metal)
			clone.Material = if PbrPalette.isSafeBasePartMaterial(material) then material else Enum.Material.Slate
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
	local sculptKind = inferBeastSculptKind(name)
	local p = BeastRigBuilder.createSculptedOverlayPart(parent, name, sculptKind, size, color, material, shape, isWedge)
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
	local sculptKind = inferBeastSculptKind(name)
	local p = BeastRigBuilder.createSculptedOverlayPart(parent, name, sculptKind, size, color, material, shape, isWedge)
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

local function destroyLegacyHighlights(character: Model)
	for _, legacyName in ipairs(LEGACY_HIGHLIGHT_NAMES) do
		local old = character:FindFirstChild(legacyName)
		if old then
			old:Destroy()
		end
	end
end

-- Enforce strictly 1 priority Highlight per character: Aura Stage 5 > Beast > Default (Aura 1-4)
function BeastRigBuilder.syncCharacterHighlight(character: Model)
	destroyLegacyHighlights(character)

	local auraStage = (character:GetAttribute("_AuraStage") :: number?) or 0
	local auraOutline = (character:GetAttribute("_AuraColor") :: Color3?) or AURA_OBSIDIAN_COLOR
	local auraCoat = (character:GetAttribute("_AuraCoatColor") :: Color3?) or AURA_OBSIDIAN_COLOR
	local beastForm = (character:GetAttribute("BeastForm") :: string?) or "Base"
	local beastFill = character:GetAttribute("_BeastFillColor") :: Color3?
	local beastOutline = character:GetAttribute("_BeastOutlineColor") :: Color3?
	local beastFillTrans = math.max((character:GetAttribute("_BeastFillTransparency") :: number?) or 0.86, 0.85)

	local priority = "None"
	local fillColor = AURA_OBSIDIAN_COLOR
	local outlineColor = auraOutline
	local fillTransparency = 0.88
	local outlineTransparency = 0.08

	if auraStage >= 5 then
		priority = "AuraStage5"
		fillColor = auraCoat
		outlineColor = auraOutline
		fillTransparency = 0.85
		outlineTransparency = 0.05
	elseif beastForm ~= "Base" and beastFill and beastOutline then
		priority = "Beast"
		fillColor = beastFill
		outlineColor = beastOutline
		fillTransparency = beastFillTrans
		outlineTransparency = 0.08
	elseif auraStage >= 1 then
		priority = "Default"
		fillColor = auraCoat
		outlineColor = auraOutline
		fillTransparency = math.clamp(0.92 - auraStage * 0.015, 0.85, 0.92)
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
	existing.FillTransparency = math.max(fillTransparency, 0.85)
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
	end
	savedR15Scales[character] = nil

	local r6 = savedR6Sizes[character]
	if r6 then
		for name, origSize in pairs(r6) do
			local part = character:FindFirstChild(name)
			if part and part:IsA("BasePart") then
				part.Size = origSize
			end
		end
	end
	savedR6Sizes[character] = nil

	local hh = savedHipHeight[character]
	if hum and hh ~= nil then
		hum.HipHeight = hh
	end
	savedHipHeight[character] = nil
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

local function restoreAuraPart(part: BasePart)
	local cached = savedAuraParts[part]
	if cached then
		part.Color = cached.color
		part.Material = cached.material
		part.Reflectance = cached.reflectance
		pcall(function()
			part.MaterialVariant = cached.materialVariant
		end)
		savedAuraParts[part] = nil
	end
end

-- Explicitly purge ALL cached scale/part state for a character (prevents leaks on despawn/leave)
function BeastRigBuilder.clearCharacterCaches(character: Model)
	savedR15Scales[character] = nil
	savedR6Sizes[character] = nil
	savedHipHeight[character] = nil
	for _, child in ipairs(character:GetChildren()) do
		if child:IsA("BasePart") then
			savedAuraParts[child] = nil
			savedBodyTintParts[child] = nil
		end
	end
end

local function bindPlayerCleanup(player: Player)
	if playerCharConnections[player.UserId] then
		playerCharConnections[player.UserId]:Disconnect()
		playerCharConnections[player.UserId] = nil
	end
	local ok, conn = pcall(function()
		return player.CharacterRemoving:Connect(function(char: Model)
			BeastRigBuilder.clearCharacterCaches(char)
		end)
	end)
	if ok and conn then
		playerCharConnections[player.UserId] = conn
	end
end

function BeastRigBuilder.initCleanup()
	if cleanupWired then
		return
	end
	cleanupWired = true
	pcall(function()
		for _, p in ipairs(Players:GetPlayers()) do
			bindPlayerCleanup(p)
		end
		Players.PlayerAdded:Connect(function(p: Player)
			bindPlayerCleanup(p)
		end)
		Players.PlayerRemoving:Connect(function(p: Player)
			if p.Character then
				BeastRigBuilder.clearCharacterCaches(p.Character)
			end
			local conn = playerCharConnections[p.UserId]
			if conn then
				conn:Disconnect()
				playerCharConnections[p.UserId] = nil
			end
		end)
	end)
end

-- Wire automatic cleanup immediately on load (pcall-guarded for headless tests)
BeastRigBuilder.initCleanup()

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

function BeastRigBuilder.getProfile(herbId: string): BeastProfile
	return BeastRigBuilder.BEAST_PROFILES[herbId] or DEFAULT_BEAST_PROFILE
end

BeastRigBuilder.BEAST_ANIM_CLIPS = BEAST_ANIM_CLIPS

function BeastRigBuilder.triggerBeastClip(character: Model, action: string): string?
	local clipId = BEAST_ANIM_CLIPS[action]
	if not clipId then
		return nil
	end
	if AnimationRegistry and type(AnimationRegistry.getClip) == "function" then
		local ok, def = pcall(AnimationRegistry.getClip, clipId)
		if ok and def == nil then
			return nil
		end
	end
	pcall(function()
		character:SetAttribute("ActiveBeastClip", clipId)
		character:SetAttribute("ActiveBeastClipAt", os.clock())
	end)
	return clipId
end

function BeastRigBuilder.clearTransformation(character: Model)
	local old = character:FindFirstChild("TarosBeastOverlay")
	if old then
		old:Destroy()
	end
	cleanupLegacyTorsoEffects(character)
	destroyLegacyHighlights(character)
	restoreBodyTintParts(character)
	local auraStage = (character:GetAttribute("_AuraStage") :: number?) or 0
	if auraStage <= 0 then
		for _, child in ipairs(character:GetChildren()) do
			if child:IsA("BasePart") then
				restoreAuraPart(child)
			end
		end
	end
	restoreCharacterScale(character)
	character:SetAttribute("BeastForm", "Base")
	character:SetAttribute("ServerHurtboxRadius", 2.0)
	character:SetAttribute("ServerHurtboxHeight", 5.5)
	character:SetAttribute("NeedsFootIK", false)
	character:SetAttribute("BeastAnimIdle", nil)
	character:SetAttribute("BeastAnimSprint", nil)
	character:SetAttribute("BeastAnimRoar", nil)
	character:SetAttribute("BeastAnimClaw", nil)
	character:SetAttribute("ActiveBeastClip", nil)
	character:SetAttribute("ActiveBeastClipAt", nil)
	character:SetAttribute("_BeastFillColor", nil)
	character:SetAttribute("_BeastOutlineColor", nil)
	character:SetAttribute("_BeastFillTransparency", nil)
	BeastRigBuilder.syncCharacterHighlight(character)
end

function BeastRigBuilder.applyTransformation(character: Model, herbId: string, form: BeastForm?): boolean
	local targetForm: BeastForm = form or "Hybrid"
	if targetForm == "Base" then
		BeastRigBuilder.clearTransformation(character)
		return true
	end

	local def = SpiritHerbRegistry.get(herbId)
	if not def or def.family ~= "Beast" then
		return false
	end

	BeastRigBuilder.clearTransformation(character)

	local torso = (character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso")) :: BasePart?
	local head = character:FindFirstChild("Head") :: BasePart?
	local rHand = (character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm")) :: BasePart?
	local lHand = (character:FindFirstChild("LeftHand") or character:FindFirstChild("Left Arm")) :: BasePart?
	if not torso or not head then
		return false
	end

	local profile = BeastRigBuilder.getProfile(def.id)
	local isFullBeast = (targetForm == "FullBeast")
	local scaleMult = if isFullBeast then profile.beastScale else profile.hybridScale
	applyCharacterScale(character, scaleMult)
	character:SetAttribute("BeastForm", targetForm)
	character:SetAttribute("NeedsFootIK", scaleMult >= 1.6)
	character:SetAttribute("ServerHurtboxRadius", math.min(MAX_SERVER_HURTBOX_RADIUS, math.max(2.0, 2.0 * scaleMult)))
	character:SetAttribute("ServerHurtboxHeight", math.min(MAX_SERVER_HURTBOX_HEIGHT, math.max(5.5, 5.5 * scaleMult)))

	local overlay = Instance.new("Model")
	overlay.Name = "TarosBeastOverlay"

	local isMythical = (def.rarity == "Mythical" or def.id == "golden_giant" or def.id == "phoenix")
	local isArmoredBeast = (def.id == "turtle" or def.id == "rhino" or def.id == "allosaurus" or def.id == "brachiosaurus" or def.id == "serpent" or def.id == "blue_dragon" or def.id == "mole")
	local isFurredBeast = (def.id == "rabbit" or def.id == "lion" or def.id == "bison" or def.id == "mammoth" or def.id == "leopard" or def.id == "falcon" or def.id == "hatching")
	local mat = if def.id == "golden_giant" then Enum.Material.Metal
		elseif isArmoredBeast then Enum.Material.Slate
		elseif isFurredBeast then Enum.Material.Fabric
		else Enum.Material.SmoothPlastic
	local overlayPreset = if def.id == "golden_giant" then "TarosBrushedBrass"
		elseif isArmoredBeast then "TarosWeatheredSlate"
		elseif isFurredBeast then "TarosSailCanvas"
		else "TarosWarmPlaster"
	local glowMat = Enum.Material.Glass
	local g = if isFullBeast then 1.24 else 1.0
	local ivory = Color3.fromRGB(214, 206, 188)
	local baseCol = PbrPalette.clampAlbedo(def.color, def.id == "golden_giant")
	local accentCol = PbrPalette.clampAlbedo(def.accentColor, isMythical)

	-- Expressive glowing eyes
	local eyeL = addWeldPart(overlay, head, "BeastEyeL", Vector3.new(0.22 * g, 0.14 * g, 0.08), CFrame.new(-0.24, 0.14, -0.58), accentCol, glowMat)
	local eyeR = addWeldPart(overlay, head, "BeastEyeR", Vector3.new(0.22 * g, 0.14 * g, 0.08), CFrame.new(0.24, 0.14, -0.58), accentCol, glowMat)
	PbrPalette.applySurface(eyeL, "TarosEmissiveCore", accentCol)
	PbrPalette.applySurface(eyeR, "TarosEmissiveCore", accentCol)

	-- Base layered shoulder armor & chest plate
	local shL = addWeldPart(overlay, torso, "BeastShoulderL", Vector3.new(1.36 * g, 0.90 * g, 1.36 * g), CFrame.new(-1.42, 0.62, 0) * CFrame.Angles(0, 0, math.rad(14)), baseCol, mat)
	local shR = addWeldPart(overlay, torso, "BeastShoulderR", Vector3.new(1.36 * g, 0.90 * g, 1.36 * g), CFrame.new(1.42, 0.62, 0) * CFrame.Angles(0, 0, math.rad(-14)), baseCol, mat)
	local chest = addWeldPart(overlay, torso, "BeastChestPlate", Vector3.new(2.12 * g, 1.54 * g, 1.26 * g), CFrame.new(0, 0.08, 0), baseCol, mat)
	PbrPalette.applySurface(shL, overlayPreset, baseCol)
	PbrPalette.applySurface(shR, overlayPreset, baseCol)
	PbrPalette.applySurface(chest, overlayPreset, baseCol)

	if def.id == "golden_giant" then
		local auraStage = (character:GetAttribute("_AuraStage") :: number?) or 0
		if auraStage <= 0 then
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

	-- === BESPOKE SILHOUETTES FOR ALL 21 CORE BEASTS ===
	if def.id == "rabbit" then
		addMotorPart(overlay, head, "EarL", "EarL", Vector3.new(0.24 * g, 1.45 * g, 0.34 * g), CFrame.new(-0.34, 0.68, 0.12) * CFrame.Angles(math.rad(-26), 0, math.rad(14)), CFrame.new(0, -0.68 * g, 0), baseCol, mat)
		addMotorPart(overlay, head, "EarR", "EarR", Vector3.new(0.24 * g, 1.45 * g, 0.34 * g), CFrame.new(0.34, 0.68, 0.12) * CFrame.Angles(math.rad(-26), 0, math.rad(-14)), CFrame.new(0, -0.68 * g, 0), baseCol, mat)
		addWeldPart(overlay, head, "CheekTuftL", Vector3.new(0.36 * g, 0.24 * g, 0.28 * g), CFrame.new(-0.66, -0.18, -0.15), accentCol, mat, nil, true)
		addWeldPart(overlay, head, "CheekTuftR", Vector3.new(0.36 * g, 0.24 * g, 0.28 * g), CFrame.new(0.66, -0.18, -0.15), accentCol, mat, nil, true)
		addMotorPart(overlay, torso, "TailPuff", "TailPuff", Vector3.new(0.75 * g, 0.75 * g, 0.75 * g), CFrame.new(0, -0.78, 0.85), CFrame.new(), accentCol, Enum.Material.SmoothPlastic, Enum.PartType.Ball)
		if isFullBeast then
			addWeldPart(overlay, torso, "HaunchL", Vector3.new(0.95 * g, 1.35 * g, 1.35 * g), CFrame.new(-0.88, -1.15, 0.25), baseCol, mat)
			addWeldPart(overlay, torso, "HaunchR", Vector3.new(0.95 * g, 1.35 * g, 1.35 * g), CFrame.new(0.88, -1.15, 0.25), baseCol, mat)
		end

	elseif def.id == "lion" then
		local manePivot = addMotorPart(overlay, head, "ManeRingPivot", "ManeRing", Vector3.new(0.1, 0.1, 0.1), CFrame.new(0, 0, 0.15), CFrame.new(), accentCol, mat)
		manePivot.Transparency = 1
		for i = 1, 8 do
			local ang = ((i - 1) / 8) * math.pi * 2
			addWeldPart(overlay, manePivot, "ManeSpike_" .. tostring(i), Vector3.new(0.55 * g, 0.85 * g, 0.55 * g), CFrame.new(math.cos(ang) * 0.82 * g, math.sin(ang) * 0.82 * g, 0) * CFrame.Angles(0, 0, ang - math.pi * 0.5), accentCol, mat, nil, true)
		end
		if isFullBeast then
			addMotorPart(overlay, head, "Jaw", "Jaw", Vector3.new(1.12 * g, 0.38 * g, 0.95 * g), CFrame.new(0, -0.45, -0.45), CFrame.new(0, 0, 0.3), baseCol, mat)
			addWeldPart(overlay, torso, "LionChestWedge", Vector3.new(2.35 * g, 1.15 * g, 0.85 * g), CFrame.new(0, 0.45, -0.42), accentCol, mat, nil, true)
		end
		buildArticulatedTail(overlay, torso, if isFullBeast then 3 else 2, 1.35, g, baseCol, accentCol, mat, mat)

	elseif def.id == "falcon" then
		addWeldPart(overlay, head, "BeakVisor", Vector3.new(0.38 * g, 0.34 * g, 0.85 * g), CFrame.new(0, 0.04, -0.78) * CFrame.Angles(math.rad(-14), 0, 0), accentCol, Enum.Material.Metal, nil, true)
		buildArticulatedWings(overlay, torso, isFullBeast, g, if isFullBeast then 3.0 else 3.8, 2.6, 2.0, baseCol, accentCol, mat)
		addMotorPart(overlay, torso, "TailFan", "TailFan", Vector3.new(1.45 * g, 0.16 * g, 1.35 * g), CFrame.new(0, -0.82, 0.92) * CFrame.Angles(math.rad(-18), 0, 0), CFrame.new(0, 0, -0.55), accentCol, mat)

	elseif def.id == "mole" then
		addMotorPart(overlay, head, "Snout", "Snout", Vector3.new(0.42 * g, 0.42 * g, 0.88 * g), CFrame.new(0, -0.1, -0.78), CFrame.new(0, 0, 0.35), accentCol, Enum.Material.Metal, nil, true)
		if isFullBeast then
			addWeldPart(overlay, torso, "MoleBackRidge", Vector3.new(2.35 * g, 1.15 * g, 1.85 * g), CFrame.new(0, 0.48, 0.32), baseCol, mat)
		end
		for _, pair in ipairs({ { lHand, "L", -1 }, { rHand, "R", 1 } }) do
			local hand = pair[1] :: BasePart?
			if hand then
				addMotorPart(overlay, hand, "SpadeGauntlet_" .. (pair[2] :: string), "ClawMount" .. (pair[2] :: string), Vector3.new(1.25 * g, 0.65 * g, 1.55 * g), CFrame.new(0, -0.25, -0.45), CFrame.new(0, 0, 0.45), accentCol, Enum.Material.Metal)
			end
		end

	elseif def.id == "turtle" then
		local shell = addMotorPart(overlay, torso, "CarapaceDome", "ShellMount", Vector3.new(2.65 * g, 2.55 * g, 1.35 * g), CFrame.new(0, 0.08, 0.92), CFrame.new(), baseCol, mat, if isFullBeast then Enum.PartType.Ball else nil)
		addWeldPart(overlay, shell, "ShellRim", Vector3.new(2.82 * g, 0.28 * g, 1.48 * g), CFrame.new(0, -0.95 * g, -0.05), accentCol, Enum.Material.Metal)
		for _, pair in ipairs({ { lHand, "L" }, { rHand, "R" } }) do
			local hand = pair[1] :: BasePart?
			if hand then
				addWeldPart(overlay, hand, "ArmScute_" .. (pair[2] :: string), Vector3.new(1.05 * g, 0.72 * g, 1.05 * g), CFrame.new(0, 0.1, 0), accentCol, mat)
			end
		end
		addMotorPart(overlay, torso, "TailStub", "TailStub", Vector3.new(0.45 * g, 0.42 * g, 0.95 * g), CFrame.new(0, -0.95, 1.05), CFrame.new(0, 0, -0.35), baseCol, mat)

	elseif def.id == "axolotl" then
		for _, side in ipairs({ -1, 1 }) do
			local sName = if side < 0 then "L" else "R"
			for j = 1, 3 do
				local pitch = math.rad((j - 2) * 28)
				addMotorPart(overlay, head, "Gill" .. sName .. tostring(j), "Gill" .. sName .. tostring(j), Vector3.new(0.85 * g, 0.18 * g, 0.18 * g), CFrame.new(side * 0.62, 0.12 + (j - 2) * 0.22, 0.05) * CFrame.Angles(0, math.rad(-side * 16), pitch), CFrame.new(-side * 0.4, 0, 0), accentCol, glowMat)
			end
		end
		if isFullBeast then
			addWeldPart(overlay, torso, "DorsalCrestFin", Vector3.new(0.18 * g, 0.95 * g, 2.2 * g), CFrame.new(0, 0.35, 1.02), accentCol, glowMat, nil, true)
		end
		buildArticulatedTail(overlay, torso, if isFullBeast then 3 else 2, 1.45, g, baseCol, accentCol, mat, glowMat)

	elseif def.id == "bison" then
		addWeldPart(overlay, torso, "ShoulderHump", Vector3.new(2.55 * g, 1.15 * g, 1.55 * g), CFrame.new(0, 0.65, 0.15), baseCol, mat)
		local neckHead = addMotorPart(overlay, head, "BisonHornMount", "HeadNeck", Vector3.new(0.1, 0.1, 0.1), CFrame.new(0, 0.42, -0.25), CFrame.new(), baseCol, mat)
		neckHead.Transparency = 1
		addWeldPart(overlay, neckHead, "BisonHornL", Vector3.new(0.28 * g, 1.15 * g, 0.28 * g), CFrame.new(-0.78, 0.05, 0) * CFrame.Angles(math.rad(-48), 0, math.rad(42)), ivory, Enum.Material.SmoothPlastic)
		addWeldPart(overlay, neckHead, "BisonHornR", Vector3.new(0.28 * g, 1.15 * g, 0.28 * g), CFrame.new(0.78, 0.05, 0) * CFrame.Angles(math.rad(-48), 0, math.rad(-42)), ivory, Enum.Material.SmoothPlastic)
		if isFullBeast then
			addWeldPart(overlay, torso, "HeavyHump", Vector3.new(2.75 * g, 1.38 * g, 1.95 * g), CFrame.new(0, 0.88, -0.15), baseCol, mat)
		end
		addMotorPart(overlay, torso, "TailTuft", "TailTuft", Vector3.new(0.32 * g, 0.32 * g, 1.45 * g), CFrame.new(0, -0.78, 0.92) * CFrame.Angles(math.rad(-32), 0, 0), CFrame.new(0, 0, -0.6), accentCol, mat)

	elseif def.id == "giraffe" then
		local n1 = addMotorPart(overlay, torso, "Neck1", "Neck1", Vector3.new(0.78 * g, 1.35 * g, 0.78 * g), CFrame.new(0, 1.05, -0.12), CFrame.new(0, -0.58 * g, 0), baseCol, mat)
		if isFullBeast then
			addMotorPart(overlay, n1, "Neck2", "Neck2", Vector3.new(0.66 * g, 1.45 * g, 0.66 * g), CFrame.new(0, 0.68 * g, 0), CFrame.new(0, -0.65 * g, 0), accentCol, mat)
		end
		addWeldPart(overlay, head, "OssiconeL", Vector3.new(0.18 * g, 0.68 * g, 0.18 * g), CFrame.new(-0.32, 0.82, 0.05), accentCol, mat)
		addWeldPart(overlay, head, "OssiconeR", Vector3.new(0.18 * g, 0.68 * g, 0.18 * g), CFrame.new(0.32, 0.82, 0.05), accentCol, mat)
		buildArticulatedTail(overlay, torso, 2, 1.3, g, baseCol, accentCol, mat, mat)

	elseif def.id == "rhino" then
		local hTilt = addMotorPart(overlay, head, "RhinoHornMount", "HeadTilt", Vector3.new(0.1, 0.1, 0.1), CFrame.new(0, -0.05, -0.68), CFrame.new(), baseCol, mat)
		hTilt.Transparency = 1
		addWeldPart(overlay, hTilt, "FrontRamHorn", Vector3.new(0.34 * g, (if isFullBeast then 1.45 else 1.05) * g, 0.42 * g), CFrame.new(0, 0.35, -0.25) * CFrame.Angles(math.rad(-32), 0, 0), ivory, Enum.Material.SmoothPlastic, nil, true)
		addWeldPart(overlay, hTilt, "RearHorn", Vector3.new(0.24 * g, 0.58 * g, 0.28 * g), CFrame.new(0, 0.22, 0.15) * CFrame.Angles(math.rad(-18), 0, 0), ivory, Enum.Material.SmoothPlastic, nil, true)
		if isFullBeast then
			addWeldPart(overlay, torso, "FlankSlabL", Vector3.new(0.42 * g, 1.65 * g, 1.58 * g), CFrame.new(-1.22, -0.1, 0), baseCol, Enum.Material.Metal)
			addWeldPart(overlay, torso, "FlankSlabR", Vector3.new(0.42 * g, 1.65 * g, 1.58 * g), CFrame.new(1.22, -0.1, 0), baseCol, Enum.Material.Metal)
		end
		addMotorPart(overlay, torso, "TailStub", "TailStub", Vector3.new(0.32 * g, 0.32 * g, 0.92 * g), CFrame.new(0, -0.82, 0.92), CFrame.new(0, 0, -0.35), baseCol, mat)

	elseif def.id == "elephant" then
		addWeldPart(overlay, head, "TuskL", Vector3.new(0.26 * g, 1.45 * g, 0.26 * g), CFrame.new(-0.56, -0.3, -0.88) * CFrame.Angles(math.rad(-64), 0, math.rad(16)), ivory, Enum.Material.SmoothPlastic)
		addWeldPart(overlay, head, "TuskR", Vector3.new(0.26 * g, 1.45 * g, 0.26 * g), CFrame.new(0.56, -0.3, -0.88) * CFrame.Angles(math.rad(-64), 0, math.rad(-16)), ivory, Enum.Material.SmoothPlastic)
		local t1 = addMotorPart(overlay, head, "Trunk1", "Trunk1", Vector3.new(0.52 * g, 0.52 * g, 1.15 * g), CFrame.new(0, -0.22, -0.78) * CFrame.Angles(math.rad(16), 0, 0), CFrame.new(0, 0, 0.45), baseCol, mat)
		local t2 = addMotorPart(overlay, t1, "Trunk2", "Trunk2", Vector3.new(0.42 * g, 0.42 * g, 0.98 * g), CFrame.new(0, 0, -0.56) * CFrame.Angles(math.rad(28), 0, 0), CFrame.new(0, 0, 0.42), baseCol, mat)
		if isFullBeast then
			addMotorPart(overlay, t2, "Trunk3", "Trunk3", Vector3.new(0.34 * g, 0.34 * g, 0.85 * g), CFrame.new(0, 0, -0.48) * CFrame.Angles(math.rad(24), 0, 0), CFrame.new(0, 0, 0.38), accentCol, mat)
		end
		local earW = if isFullBeast then 1.55 else 1.15
		addMotorPart(overlay, head, "EarFlapL", "EarFlapL", Vector3.new(earW * g, 1.35 * g, 0.22), CFrame.new(-0.68, 0.12, 0.15) * CFrame.Angles(0, math.rad(24), 0), CFrame.new(earW * 0.48 * g, 0, 0), baseCol, mat)
		addMotorPart(overlay, head, "EarFlapR", "EarFlapR", Vector3.new(earW * g, 1.35 * g, 0.22), CFrame.new(0.68, 0.12, 0.15) * CFrame.Angles(0, math.rad(-24), 0), CFrame.new(-earW * 0.48 * g, 0, 0), baseCol, mat)

	elseif def.id == "serpent" then
		addMotorPart(overlay, torso, "HoodFlare", "HoodFlare", Vector3.new(2.75 * g, 1.85 * g, 0.28 * g), CFrame.new(0, 0.65, 0.48), CFrame.new(0, -0.5, 0), accentCol, mat)
		addMotorPart(overlay, head, "Jaw", "Jaw", Vector3.new(0.95 * g, 0.28 * g, 0.92 * g), CFrame.new(0, -0.42, -0.48), CFrame.new(0, 0, 0.35), baseCol, mat)
		addWeldPart(overlay, head, "FangL", Vector3.new(0.12 * g, 0.45 * g, 0.12 * g), CFrame.new(-0.32, -0.35, -0.82) * CFrame.Angles(math.rad(168), 0, 0), ivory, Enum.Material.SmoothPlastic, nil, true)
		addWeldPart(overlay, head, "FangR", Vector3.new(0.12 * g, 0.45 * g, 0.12 * g), CFrame.new(0.32, -0.35, -0.82) * CFrame.Angles(math.rad(168), 0, 0), ivory, Enum.Material.SmoothPlastic, nil, true)
		buildArticulatedTail(overlay, torso, if isFullBeast then 4 else 2, 1.65, g, baseCol, accentCol, mat, glowMat)

	elseif def.id == "hatching" then
		addMotorPart(overlay, head, "CrestPlume", "CrestPlume", Vector3.new(0.28 * g, (if isFullBeast then 1.35 else 0.95) * g, 0.88 * g), CFrame.new(0, 0.82, 0.12) * CFrame.Angles(math.rad(-22), 0, 0), CFrame.new(0, -0.4 * g, 0), accentCol, glowMat, nil, true)
		addWeldPart(overlay, head, "HatchBeak", Vector3.new(0.38 * g, 0.32 * g, 0.72 * g), CFrame.new(0, 0, -0.78), accentCol, Enum.Material.Metal, nil, true)
		addWeldPart(overlay, torso, "ShellPauldronL", Vector3.new(1.55 * g, 1.15 * g, 1.55 * g), CFrame.new(-1.45, 0.55, 0), ivory, Enum.Material.SmoothPlastic)
		addWeldPart(overlay, torso, "ShellPauldronR", Vector3.new(1.55 * g, 1.15 * g, 1.55 * g), CFrame.new(1.45, 0.55, 0), ivory, Enum.Material.SmoothPlastic)
		addMotorPart(overlay, torso, "WingBudL", "WingBudL", Vector3.new(1.95 * g, 1.15 * g, 0.24), CFrame.new(-1.05, 0.45, 0.72) * CFrame.Angles(0, math.rad(28), math.rad(16)), CFrame.new(0.9 * g, 0, 0), baseCol, mat)
		addMotorPart(overlay, torso, "WingBudR", "WingBudR", Vector3.new(1.95 * g, 1.15 * g, 0.24), CFrame.new(1.05, 0.45, 0.72) * CFrame.Angles(0, math.rad(-28), math.rad(-16)), CFrame.new(-0.9 * g, 0, 0), baseCol, mat)

	elseif def.id == "human" then
		addMotorPart(overlay, torso, "SashStrip", "SashStrip", Vector3.new(0.62 * g, 2.8 * g, 0.14), CFrame.new(0, 0.15, 0.78) * CFrame.Angles(math.rad(14), 0, 0), CFrame.new(0, 1.3 * g, 0), accentCol, Enum.Material.Fabric)
		if isFullBeast then
			addWeldPart(overlay, head, "AntlerL", Vector3.new(0.22 * g, 1.65 * g, 0.22 * g), CFrame.new(-0.56, 0.88, 0) * CFrame.Angles(math.rad(-18), 0, math.rad(32)), ivory, Enum.Material.SmoothPlastic)
			addWeldPart(overlay, head, "AntlerR", Vector3.new(0.22 * g, 1.65 * g, 0.22 * g), CFrame.new(0.56, 0.88, 0) * CFrame.Angles(math.rad(-18), 0, math.rad(-32)), ivory, Enum.Material.SmoothPlastic)
		end

	elseif def.id == "golden_giant" then
		local haloCount = if isFullBeast then 3 else 1
		local radii = { 1.95 * g, 2.55 * g, 3.15 * g }
		for rIdx = 1, haloCount do
			local pivot = addMotorPart(overlay, torso, "GiantHaloPivot_" .. tostring(rIdx), "HaloPivot" .. (if rIdx == 1 then "" else tostring(rIdx)), Vector3.new(0.1, 0.1, 0.1), CFrame.new(0, 0.7, 1.25 + (rIdx - 1) * 0.24), CFrame.new(), accentCol, mat)
			pivot.Transparency = 1
			pivot:SetAttribute("SpinDir", if rIdx % 2 == 1 then 1 else -1)
			local rad = radii[rIdx]
			local segs = 10
			for i = 1, segs do
				local ang = ((i - 1) / segs) * math.pi * 2
				local seg = addWeldPart(overlay, pivot, "GiantHalo_" .. tostring(rIdx) .. "_" .. tostring(i), Vector3.new(1.25 * g * (0.85 + rIdx * 0.15), 0.16 * g, 0.16 * g), CFrame.new(math.cos(ang) * rad, math.sin(ang) * rad, 0) * CFrame.Angles(0, 0, ang + math.pi * 0.5), accentCol, glowMat)
				if rIdx >= 2 then
					seg.Transparency = 0.35
				end
			end
		end

	elseif def.id == "phoenix" then
		addMotorPart(overlay, head, "CrestPlume", "CrestPlume", Vector3.new(0.26 * g, 1.15 * g, 0.9 * g), CFrame.new(0, 0.85, 0.25) * CFrame.Angles(math.rad(-24), 0, 0), CFrame.new(0, -0.45 * g, 0), accentCol, glowMat, nil, true)
		buildArticulatedWings(overlay, torso, isFullBeast, g, if isFullBeast then 3.2 else 4.0, 2.8, 2.2, baseCol, accentCol, glowMat)
		local plumeCount = if isFullBeast then 3 else 1
		for pIdx = 1, plumeCount do
			local yaw = math.rad((pIdx - 2) * 18)
			addMotorPart(overlay, torso, "TailPlume_" .. tostring(pIdx), "TailPlume" .. tostring(pIdx), Vector3.new(0.32 * g, 0.24 * g, 2.6 * g), CFrame.new((pIdx - 2) * 0.35, -0.78, 0.85) * CFrame.Angles(math.rad(-14), yaw, 0), CFrame.new(0, 0, -1.2), accentCol, glowMat)
		end
		local phoenixAnchor = makeAuraAnchor(overlay, torso, "PhoenixAuraAnchor")
		local ember = Instance.new("ParticleEmitter")
		ember.Name = "PhoenixEmbers"
		ember.Rate = 10
		ember.Lifetime = NumberRange.new(0.5, 1.0)
		ember.Speed = NumberRange.new(2, 4)
		ember.Color = ColorSequence.new(baseCol, accentCol)
		ember.Size = NumberSequence.new(0.35, 0.05)
		ember.LightEmission = 0.22
		ember.Brightness = 1.0
		ember.Parent = phoenixAnchor

	elseif def.id == "allosaurus" then
		addWeldPart(overlay, head, "DinoCrest", Vector3.new(0.34 * g, 0.52 * g, 1.35 * g), CFrame.new(0, 0.72, -0.15), accentCol, mat, nil, true)
		addMotorPart(overlay, head, "JawVisor", "Jaw", Vector3.new(1.38 * g, 0.42 * g, 1.15 * g), CFrame.new(0, -0.35, -0.35), CFrame.new(0, 0, 0.35), baseCol, Enum.Material.Metal)
		for i = 1, (if isFullBeast then 4 else 2) do
			addWeldPart(overlay, torso, "Spine_" .. tostring(i), Vector3.new(0.24 * g, 0.54 * g, 0.44 * g), CFrame.new(0, 0.75 - i * 0.45, 0.72), accentCol, mat, nil, true)
		end
		buildArticulatedTail(overlay, torso, if isFullBeast then 3 else 2, 1.65, g, baseCol, accentCol, mat, mat)

	elseif def.id == "pteranodon" then
		addMotorPart(overlay, head, "HeadCrest", "HeadCrest", Vector3.new(0.24 * g, 0.62 * g, 1.95 * g), CFrame.new(0, 0.55, 0.52) * CFrame.Angles(math.rad(18), 0, 0), CFrame.new(0, 0, -0.75), baseCol, mat, nil, true)
		addWeldPart(overlay, head, "BeakVisor", Vector3.new(0.32 * g, 0.34 * g, 1.45 * g), CFrame.new(0, 0.02, -1.05), accentCol, mat, nil, true)
		buildArticulatedWings(overlay, torso, isFullBeast, g, if isFullBeast then 3.3 else 4.0, 2.9, 2.0, baseCol, accentCol, mat)

	elseif def.id == "brachiosaurus" then
		addWeldPart(overlay, torso, "ShoulderMantle", Vector3.new(2.55 * g, 1.25 * g, 1.65 * g), CFrame.new(0, 0.72, 0.05), baseCol, mat)
		addWeldPart(overlay, head, "DomedCrest", Vector3.new(0.68 * g, 0.62 * g, 0.92 * g), CFrame.new(0, 0.72, -0.15), accentCol, mat, Enum.PartType.Ball)
		local segs = if isFullBeast then 3 else 2
		local prevN: BasePart = torso
		for i = 1, segs do
			local c0 = if i == 1 then CFrame.new(0, 1.0, -0.12) else CFrame.new(0, 0.78 * g, 0)
			prevN = addMotorPart(overlay, prevN, "Neck" .. tostring(i), "Neck" .. tostring(i), Vector3.new((0.92 - i * 0.1) * g, 1.35 * g, (0.92 - i * 0.1) * g), c0, CFrame.new(0, -0.6 * g, 0), baseCol, mat)
		end
		buildArticulatedTail(overlay, torso, if isFullBeast then 3 else 2, 1.75, g, baseCol, accentCol, mat, mat)

	elseif def.id == "mammoth" then
		addWeldPart(overlay, torso, "ShaggyMantle", Vector3.new(2.65 * g, 1.32 * g, 1.85 * g), CFrame.new(0, 0.65, 0.12), baseCol, Enum.Material.Fabric)
		addWeldPart(overlay, head, "TuskL", Vector3.new(0.32 * g, (if isFullBeast then 2.15 else 1.75) * g, 0.32 * g), CFrame.new(-0.62, -0.35, -0.95) * CFrame.Angles(math.rad(-68), 0, math.rad(16)), ivory, Enum.Material.SmoothPlastic)
		addWeldPart(overlay, head, "TuskR", Vector3.new(0.32 * g, (if isFullBeast then 2.15 else 1.75) * g, 0.32 * g), CFrame.new(0.62, -0.35, -0.95) * CFrame.Angles(math.rad(-68), 0, math.rad(-16)), ivory, Enum.Material.SmoothPlastic)
		local t1 = addMotorPart(overlay, head, "Trunk1", "Trunk1", Vector3.new(0.55 * g, 0.55 * g, 1.35 * g), CFrame.new(0, -0.22, -0.85) * CFrame.Angles(math.rad(18), 0, 0), CFrame.new(0, 0, 0.55), baseCol, mat)
		local t2 = addMotorPart(overlay, t1, "Trunk2", "Trunk2", Vector3.new(0.42 * g, 0.42 * g, 1.15 * g), CFrame.new(0, 0, -0.68) * CFrame.Angles(math.rad(30), 0, 0), CFrame.new(0, 0, 0.5), baseCol, mat)
		if isFullBeast then
			addMotorPart(overlay, t2, "Trunk3", "Trunk3", Vector3.new(0.34 * g, 0.34 * g, 0.92 * g), CFrame.new(0, 0, -0.58) * CFrame.Angles(math.rad(22), 0, 0), CFrame.new(0, 0, 0.4), accentCol, mat)
		end
		addMotorPart(overlay, head, "EarL", "EarL", Vector3.new(1.05 * g, 1.18 * g, 0.22), CFrame.new(-0.72, 0.14, 0.18), CFrame.new(0.45 * g, 0, 0), baseCol, mat)
		addMotorPart(overlay, head, "EarR", "EarR", Vector3.new(1.05 * g, 1.18 * g, 0.22), CFrame.new(0.72, 0.14, 0.18), CFrame.new(-0.45 * g, 0, 0), baseCol, mat)

	elseif def.id == "leopard" then
		addMotorPart(overlay, head, "EarL", "EarL", Vector3.new(0.32 * g, 0.48 * g, 0.24 * g), CFrame.new(-0.48, 0.68, 0.05) * CFrame.Angles(0, 0, math.rad(18)), CFrame.new(0, -0.2 * g, 0), baseCol, mat, nil, true)
		addMotorPart(overlay, head, "EarR", "EarR", Vector3.new(0.32 * g, 0.48 * g, 0.24 * g), CFrame.new(0.48, 0.68, 0.05) * CFrame.Angles(0, 0, math.rad(-18)), CFrame.new(0, -0.2 * g, 0), baseCol, mat, nil, true)
		addMotorPart(overlay, head, "Jaw", "Jaw", Vector3.new(1.02 * g, 0.30 * g, 0.78 * g), CFrame.new(0, -0.4, -0.42), CFrame.new(0, 0, 0.28), accentCol, mat)
		addWeldPart(overlay, torso, "SpotPadL", Vector3.new(0.55 * g, 0.55 * g, 0.12), CFrame.new(-0.55, 0.28, -0.68), Color3.fromRGB(48, 36, 28), mat)
		addWeldPart(overlay, torso, "SpotPadR", Vector3.new(0.55 * g, 0.55 * g, 0.12), CFrame.new(0.55, -0.18, -0.68), Color3.fromRGB(48, 36, 28), mat)
		buildArticulatedTail(overlay, torso, if isFullBeast then 3 else 2, 1.55, g, baseCol, accentCol, mat, glowMat)

	elseif def.id == "blue_dragon" then
		addWeldPart(overlay, head, "AntlerL", Vector3.new(0.24 * g, 1.75 * g, 0.24 * g), CFrame.new(-0.5, 0.85, 0.1) * CFrame.Angles(math.rad(-26), 0, math.rad(28)), accentCol, glowMat)
		addWeldPart(overlay, head, "AntlerR", Vector3.new(0.24 * g, 1.75 * g, 0.24 * g), CFrame.new(0.5, 0.85, 0.1) * CFrame.Angles(math.rad(-26), 0, math.rad(-28)), accentCol, glowMat)
		addMotorPart(overlay, head, "WhiskerL", "WhiskerL", Vector3.new(1.35 * g, 0.10 * g, 0.10 * g), CFrame.new(-0.52, -0.12, -0.58) * CFrame.Angles(0, math.rad(22), math.rad(-14)), CFrame.new(0.62 * g, 0, 0), accentCol, glowMat)
		addMotorPart(overlay, head, "WhiskerR", "WhiskerR", Vector3.new(1.35 * g, 0.10 * g, 0.10 * g), CFrame.new(0.52, -0.12, -0.58) * CFrame.Angles(0, math.rad(-22), math.rad(14)), CFrame.new(-0.62 * g, 0, 0), accentCol, glowMat)
		for i = 1, 3 do
			addWeldPart(overlay, torso, "SpineScale_" .. tostring(i), Vector3.new(0.24, 0.58 * g, 0.48), CFrame.new(0, 0.7 - i * 0.55, 0.72), accentCol, glowMat, nil, true)
		end
		buildArticulatedWings(overlay, torso, isFullBeast, g, if isFullBeast then 3.2 else 4.0, 2.8, 2.2, baseCol, accentCol, glowMat)
		buildArticulatedTail(overlay, torso, if isFullBeast then 4 else 2, 1.65, g, baseCol, accentCol, mat, glowMat)
	else
		buildArticulatedTail(overlay, torso, 2, 1.5, g, baseCol, accentCol, mat, if isMythical then glowMat else mat)
	end

	-- Claws/Talons vs. Heavy Paws/Palms on Hands
	local function attachHandGear(hand: BasePart?, side: string)
		if not hand then return end
		if def.m1Style == "BeastClaw" then
			for i = -1, 1 do
				addWeldPart(overlay, hand, "Claw_" .. side .. tostring(i), Vector3.new(0.14 * g, 0.14 * g, 1.35 * g), CFrame.new(i * 0.24, -0.25, -0.85), accentCol, glowMat)
			end
		else
			addWeldPart(overlay, hand, "HeavyPaw_" .. side, Vector3.new(1.25 * g, 1.25 * g, 1.25 * g), CFrame.new(0, -0.2, 0), baseCol, mat)
		end
	end
	attachHandGear(rHand, "R")
	attachHandGear(lHand, "L")

	character:SetAttribute("_BeastFillColor", baseCol)
	character:SetAttribute("_BeastOutlineColor", accentCol)
	character:SetAttribute("_BeastFillTransparency", if def.id == "golden_giant" then 0.85 elseif isFullBeast then 0.86 else 0.88)
	BeastRigBuilder.syncCharacterHighlight(character)

	character:SetAttribute("BeastAnimIdle", BEAST_ANIM_CLIPS.idle)
	character:SetAttribute("BeastAnimSprint", BEAST_ANIM_CLIPS.sprint)
	character:SetAttribute("BeastAnimRoar", BEAST_ANIM_CLIPS.roar)
	character:SetAttribute("BeastAnimClaw", BEAST_ANIM_CLIPS.clawSlash)
	BeastRigBuilder.triggerBeastClip(character, "roar")

	CollectionService:AddTag(overlay, "AnimatedBeastOverlay")
	overlay.Parent = character
	return true
end

function BeastRigBuilder.clearElementalWeaponLimb(character: Model)
	local old = character:FindFirstChild("TarosElementalWeaponLimb")
	if old then
		old:Destroy()
	end
end

function BeastRigBuilder.applyElementalWeaponLimb(character: Model, herbDef: SpiritHerbTypes.SpiritHerbDef?, auraActive: boolean?): boolean
	BeastRigBuilder.clearElementalWeaponLimb(character)
	if not herbDef or herbDef.family ~= "Elemental" then
		return false
	end
	local style = herbDef.m1Style
	if style ~= "ElementalSword" and style ~= "ElementalSpear" and style ~= "ElementalBigFist" then
		return false
	end

	local rHand = (character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm")) :: BasePart?
	local lHand = (character:FindFirstChild("LeftHand") or character:FindFirstChild("Left Arm")) :: BasePart?
	if not rHand then
		return false
	end

	local isAura = auraActive == true
	local model = Instance.new("Model")
	model.Name = "TarosElementalWeaponLimb"
	model:SetAttribute("AuraCoated", isAura)

	local outerCol = if isAura then AURA_OBSIDIAN_COLOR else PbrPalette.clampAlbedo(herbDef.color, false)
	local outerMat = if isAura then Enum.Material.Metal else Enum.Material.Glass
	local coreAccent = PbrPalette.clampAlbedo(herbDef.accentColor, false)

	if style == "ElementalSword" then
		local core = addWeldPart(model, rHand, "ElementalBladeCore", Vector3.new(0.16, 0.34, 4.2), CFrame.new(0, -0.2, -2.5), if isAura then coreAccent else Color3.fromRGB(214, 212, 208), Enum.Material.Glass)
		PbrPalette.applySurface(core, "TarosEmissiveCore", if isAura then coreAccent else Color3.fromRGB(214, 212, 208))
		local sheath = addWeldPart(model, rHand, "ElementalBladeSheath", Vector3.new(0.28, 0.56, 4.6), CFrame.new(0, -0.2, -2.65), outerCol, outerMat)
		sheath.Transparency = if isAura then 0.22 else 0.38
		if isAura then
			PbrPalette.applySurface(sheath, "TarosObsidianAura", AURA_OBSIDIAN_COLOR)
		end
		local tip = addWeldPart(model, core, "ElementalBladeTip", Vector3.new(0.24, 0.52, 1.1), CFrame.new(0, 0, -2.65) * CFrame.Angles(0, math.rad(180), 0), coreAccent, Enum.Material.Glass, nil, true)
		PbrPalette.applySurface(tip, "TarosEmissiveCore", coreAccent)
	elseif style == "ElementalSpear" then
		local shaft = addWeldPart(model, rHand, "ElementalSpearShaft", Vector3.new(0.22, 0.22, 6.2), CFrame.new(0, -0.2, -2.4), outerCol, outerMat)
		if isAura then
			PbrPalette.applySurface(shaft, "TarosObsidianAura", AURA_OBSIDIAN_COLOR)
			local sCore = addWeldPart(model, shaft, "ElementalSpearCore", Vector3.new(0.12, 0.12, 5.8), CFrame.new(0, 0, 0), PbrPalette.clampAlbedo(herbDef.color, false), Enum.Material.Glass)
			PbrPalette.applySurface(sCore, "TarosEmissiveCore", PbrPalette.clampAlbedo(herbDef.color, false))
		end
		local head = addWeldPart(model, rHand, "ElementalSpearHead", Vector3.new(0.32, 0.72, 1.65), CFrame.new(0, -0.2, -5.85) * CFrame.Angles(0, math.rad(180), 0), coreAccent, Enum.Material.Glass, nil, true)
		PbrPalette.applySurface(head, "TarosEmissiveCore", coreAccent)
	elseif style == "ElementalBigFist" then
		for _, pair in ipairs({ { rHand, "R" }, { lHand, "L" } }) do
			local hand = pair[1] :: BasePart?
			if hand then
				local side = pair[2] :: string
				local fist = addWeldPart(model, hand, "ElementalBigFist_" .. side, Vector3.new(2.1, 2.1, 2.1), CFrame.new(0, -0.45, -0.2), outerCol, outerMat, Enum.PartType.Ball)
				fist.Transparency = if isAura then 0.28 else 0.20
				if isAura then
					PbrPalette.applySurface(fist, "TarosObsidianAura", AURA_OBSIDIAN_COLOR)
					local fCore = addWeldPart(model, fist, "ElementalFistCore_" .. side, Vector3.new(1.25, 1.25, 1.25), CFrame.new(0, 0, 0), PbrPalette.clampAlbedo(herbDef.color, false), Enum.Material.Glass, Enum.PartType.Ball)
					PbrPalette.applySurface(fCore, "TarosEmissiveCore", PbrPalette.clampAlbedo(herbDef.color, false))
				end
				local ring = addWeldPart(model, hand, "ElementalWristRing_" .. side, Vector3.new(0.35, 1.65, 1.65), CFrame.new(0, 0.15, 0) * CFrame.Angles(0, 0, math.rad(90)), if isAura then AURA_OBSIDIAN_COLOR else coreAccent, outerMat, Enum.PartType.Cylinder)
				if isAura then
					PbrPalette.applySurface(ring, "TarosObsidianAura", AURA_OBSIDIAN_COLOR)
				end
				local emitter = Instance.new("ParticleEmitter")
				emitter.Rate = 8
				emitter.Lifetime = NumberRange.new(0.35, 0.7)
				emitter.Speed = NumberRange.new(1, 3)
				emitter.Color = ColorSequence.new(PbrPalette.clampAlbedo(herbDef.color, false), coreAccent)
				emitter.Size = NumberSequence.new(0.3, 0.05)
				emitter.LightEmission = 0.22
				emitter.Brightness = 1.0
				emitter.Parent = fist
			end
		end
	end

	model.Parent = character
	return true
end

local function getAuraLimbNames(stage: number): { string }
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

function BeastRigBuilder.applyAuraCoating(character: Model, stage: number, auraColor: Color3?)
	for _, child in ipairs(character:GetChildren()) do
		if child:IsA("BasePart") then
			restoreAuraPart(child)
		end
	end
	destroyLegacyHighlights(character)

	if stage <= 0 then
		character:SetAttribute("_AuraStage", 0)
		character:SetAttribute("_AuraColor", nil)
		character:SetAttribute("_AuraCoatColor", nil)
		BeastRigBuilder.syncCharacterHighlight(character)
		return
	end

	local clamped = math.clamp(math.floor(stage), 1, 5)
	local baseColor = auraColor or AURA_OBSIDIAN_COLOR
	local coatColor = PbrPalette.clampAlbedo(AURA_OBSIDIAN_COLOR:Lerp(baseColor, 0.35), true)
	local targets: { [string]: boolean } = {}
	for _, n in ipairs(getAuraLimbNames(clamped)) do
		targets[n] = true
	end

	for _, child in ipairs(character:GetChildren()) do
		if child:IsA("BasePart") and targets[child.Name] then
			if not savedAuraParts[child] then
				savedAuraParts[child] = {
					color = child.Color,
					material = child.Material,
					reflectance = child.Reflectance,
					materialVariant = child.MaterialVariant,
				}
			end
			PbrPalette.applySurface(child, "TarosObsidianAura", coatColor)
		end
	end

	character:SetAttribute("_AuraStage", clamped)
	character:SetAttribute("_AuraColor", baseColor)
	character:SetAttribute("_AuraCoatColor", coatColor)
	BeastRigBuilder.syncCharacterHighlight(character)
end

function BeastRigBuilder.applyPathwayAura(character: Model, rankNum: number?, hexColor: string?)
	local old = character:FindFirstChild("TarosPathwayAura")
	if old then old:Destroy() end
	cleanupLegacyTorsoEffects(character)

	if not rankNum or rankNum > 4 then
		return
	end

	local torso = (character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso")) :: BasePart?
	if not torso then return end

	local col = hexToColor3(hexColor)
	local model = Instance.new("Model")
	model.Name = "TarosPathwayAura"

	-- Offset halo pivots behind UpperTorso (+0.65 Y, +1.25 Z+) so camera sightlines stay clear
	local isArch = (rankNum == 1)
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
		local minTrans = if rIdx == 1 then 0.20 else 0.40
		for i = 1, segs do
			local ang = ((i - 1) / segs) * math.pi * 2
			local seg = addWeldPart(
				model,
				pivot,
				"HaloSeg_" .. tostring(rIdx) .. "_" .. tostring(i),
				Vector3.new(segLen, 0.09, 0.09),
				CFrame.new(math.cos(ang) * rad, math.sin(ang) * rad, 0) * CFrame.Angles(0, 0, ang + math.pi * 0.5),
				col,
				Enum.Material.Glass
			)
			seg.Transparency = minTrans
			seg:SetAttribute("MinTransparency", minTrans)
			seg:SetAttribute("IsPathwayOuterRing", rIdx >= 2)
		end
	end

	local auraAnchor = makeAuraAnchor(model, torso, "PathwayAuraAnchor")

	local motes = Instance.new("ParticleEmitter")
	motes.Name = "PathwayRuneMotes"
	motes:SetAttribute("TarosManagedAura", true)
	motes.Rate = if isArch then 12 else 6
	motes.Lifetime = NumberRange.new(0.8, 1.5)
	motes.Speed = NumberRange.new(1.5, 3.2)
	motes.Color = ColorSequence.new(col)
	motes.Size = NumberSequence.new(0.24, 0.04)
	motes.LightEmission = 0.22
	motes.Brightness = 1.0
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
			tr.LightEmission = 0.22
			tr.Brightness = 1.0
			tr.Color = ColorSequence.new(col)
			tr.Transparency = NumberSequence.new(0.35, 1.0)
			tr.Parent = auraAnchor
		end

		local pl = Instance.new("PointLight")
		pl.Name = "ArchRankLight"
		pl:SetAttribute("TarosManagedAura", true)
		pl.Color = col
		pl.Brightness = 0.9
		pl.Range = 14
		pl.Shadows = false
		pl.Parent = auraAnchor
	end

	CollectionService:AddTag(model, "AnimatedPathwayAura")
	model.Parent = character
end

export type MorphRetargetAuditResult = {
	total: number,
	passed: number,
	failed: { string },
	hipHeightBounds: { min: number, max: number },
	r6HipOffsetBounds: { min: number, max: number },
}

local VALID_R15_JOINTS: { [string]: boolean } = {
	HumanoidRootPart = true,
	LowerTorso = true,
	UpperTorso = true,
	Head = true,
	LeftUpperArm = true,
	RightUpperArm = true,
	LeftLowerArm = true,
	RightLowerArm = true,
	LeftHand = true,
	RightHand = true,
	LeftUpperLeg = true,
	RightUpperLeg = true,
	LeftLowerLeg = true,
	RightLowerLeg = true,
	LeftFoot = true,
	RightFoot = true,
}

local REQUIRED_BEAST_CLIP_SLOTS = { "idle", "sprint", "roar", "clawSlash" }
local BASE_R15_HIP_HEIGHT = 2.0
local R6_HIP_SCALE_FACTOR = 2.1

local function resolveAnimationRegistryForAudit(): any
	if AnimationRegistry ~= nil then
		return AnimationRegistry
	end
	pcall(function()
		local shared = ReplicatedStorage:FindFirstChild("Shared")
		local animMod = shared and shared:FindFirstChild("AnimationRegistry")
		if animMod then
			local ok, mod = pcall(require, animMod)
			if ok then
				AnimationRegistry = mod
			end
		end
	end)
	return AnimationRegistry
end

local function isFiniteNumber(v: any): boolean
	return type(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge
end

function BeastRigBuilder.verifyAllMorphJointRetargets(): MorphRetargetAuditResult
	local reg = resolveAnimationRegistryForAudit()
	local ids: { string } = {}
	for id in pairs(BeastRigBuilder.BEAST_PROFILES) do
		table.insert(ids, id)
	end
	table.sort(ids)

	local failed: { string } = {}
	local passed = 0
	local minHip = math.huge
	local maxHip = -math.huge
	local minR6Off = math.huge
	local maxR6Off = -math.huge

	-- Validate R6/headless fallback part list & clip slot map once
	local r6FallbackOk = (#R6_PART_NAMES == 6) and (#R15_SCALE_NAMES == 4)
	local clipSlotsOk = true
	local clipSlotErr = ""
	for _, slot in ipairs(REQUIRED_BEAST_CLIP_SLOTS) do
		local clipId = BEAST_ANIM_CLIPS[slot]
		if type(clipId) ~= "string" or clipId == "" then
			clipSlotsOk = false
			clipSlotErr = "missing BEAST_ANIM_CLIPS." .. slot
			break
		end
		if reg and type(reg.CLIPS) == "table" then
			local clipDef = reg.CLIPS[clipId]
			if not clipDef then
				clipSlotsOk = false
				clipSlotErr = "clip missing in AnimationRegistry.CLIPS: " .. clipId
				break
			end
			local kfs = clipDef.keyframes
			if type(kfs) ~= "table" or #kfs < 2 then
				clipSlotsOk = false
				clipSlotErr = "clip lacks keyframes: " .. clipId
				break
			end
			if not isFiniteNumber(clipDef.duration) or clipDef.duration <= 0 then
				clipSlotsOk = false
				clipSlotErr = "clip invalid duration: " .. clipId
				break
			end
			for _, kf in ipairs(kfs) do
				if type(kf.poses) == "table" then
					for _, poseSpec in ipairs(kf.poses) do
						if type(poseSpec.jointName) ~= "string" or not VALID_R15_JOINTS[poseSpec.jointName] then
							clipSlotsOk = false
							clipSlotErr = "invalid R15 joint '" .. tostring(poseSpec.jointName) .. "' in " .. clipId
							break
						end
					end
				end
				if not clipSlotsOk then
					break
				end
			end
			if not clipSlotsOk then
				break
			end
		end
	end

	for _, id in ipairs(ids) do
		local profile = BeastRigBuilder.BEAST_PROFILES[id]
		local reasons: { string } = {}
		if not r6FallbackOk then
			table.insert(reasons, "invalid R6/R15 fallback joint config")
		end
		if not clipSlotsOk then
			table.insert(reasons, clipSlotErr)
		end

		local hScale = profile and profile.hybridScale
		local bScale = profile and profile.beastScale
		if not isFiniteNumber(hScale) or not isFiniteNumber(bScale) then
			table.insert(reasons, "non-finite scale")
		else
			if hScale < 1.0 or bScale < hScale or bScale > 4.0 then
				table.insert(reasons, string.format("scale bounds out of range (hybrid=%.2f, beast=%.2f)", hScale, bScale))
			end
			local r15Hybrid = BASE_R15_HIP_HEIGHT * hScale
			local r15Full = BASE_R15_HIP_HEIGHT * bScale
			local r6HybridOff = (hScale - 1.0) * R6_HIP_SCALE_FACTOR
			local r6FullOff = (bScale - 1.0) * R6_HIP_SCALE_FACTOR

			if r15Hybrid < BASE_R15_HIP_HEIGHT or r15Full > 8.5 then
				table.insert(reasons, string.format("R15 HipHeight out of bounds (%.2f..%.2f)", r15Hybrid, r15Full))
			end
			if r6HybridOff < 0 or r6FullOff > 6.5 then
				table.insert(reasons, string.format("R6 HipHeight offset out of bounds (%.2f..%.2f)", r6HybridOff, r6FullOff))
			end
			if r15Hybrid < minHip then minHip = r15Hybrid end
			if r15Full > maxHip then maxHip = r15Full end
			if r6HybridOff < minR6Off then minR6Off = r6HybridOff end
			if r6FullOff > maxR6Off then maxR6Off = r6FullOff end
		end

		if #reasons == 0 then
			passed += 1
		else
			table.insert(failed, id .. ": " .. table.concat(reasons, ", "))
		end
	end

	if minHip == math.huge then
		minHip = 0
		maxHip = 0
	end
	if minR6Off == math.huge then
		minR6Off = 0
		maxR6Off = 0
	end

	return {
		total = #ids,
		passed = passed,
		failed = failed,
		hipHeightBounds = { min = minHip, max = maxHip },
		r6HipOffsetBounds = { min = minR6Off, max = maxR6Off },
	}
end

return BeastRigBuilder
