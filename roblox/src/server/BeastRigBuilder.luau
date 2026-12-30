--!strict
-- Blender-Free Procedural 3D Transformation Builder (Split Orchestrator < 750 LOC)
-- Delegates geometry & 4 anatomical Beast morph families to BeastRigGeometry.luau:
--   1. ColossalHumanoid    (2-group AnimIK foot-planting)
--   2. SerpentineSpline    (v750 Bone.Transform / BindToAnimation fallback)
--   3. DigitigradePredator (reverse-hock AnimIK step arcs)
--   4. WingedRaptor        (3-segment folding wing spars)
-- Hardened safeguards:
--   * Clean spawn HipHeight restoration (zero drift on repeated morph/unmorph)
--   * Seated morph block (refuses morph when Humanoid.Sit or SeatPart ~= nil)
--   * 250 ms untransform equip mutex (prevents weapon/morph race exploits)
--   * Normalized server hurtboxes (ServerHurtboxRadius <= 6.5, Height <= 14.0)
--   * ZERO Neon, ZERO RGB > 217, ZERO branching-node terms.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Herbs = Shared:WaitForChild("Herbs")
local PbrPalette = require(Shared:WaitForChild("PbrPalette"))
local SpiritHerbRegistry = require(Herbs:WaitForChild("SpiritHerbRegistry"))
local SpiritHerbTypes = require(Herbs:WaitForChild("SpiritHerbTypes"))
local BeastRigGeometry = require(script.Parent:WaitForChild("BeastRigGeometry"))
if type(BeastRigGeometry.resetEditableCache) == "function" then BeastRigGeometry.resetEditableCache() end

export type BeastForm = "Base" | "Hybrid" | "FullBeast"
export type BeastFamily = BeastRigGeometry.BeastFamily
export type DorsalMountRig = BeastRigGeometry.DorsalMountRig
export type MutualAllyPredicate = (beastChar: Model, riderChar: Model) -> boolean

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

export type BeastMeterState = {
	amberMeter: number,
	crimsonFury: number,
	form: BeastForm,
	canEnterHybrid: boolean,
	canEnterFullBeast: boolean,
	pvpDr: number,
	pveDr: number,
	stunImmune: boolean,
	preservesStyleAndWeapon: boolean,
}

type RawAnimPose = { jointName: string }
type RawAnimKeyframe = { poses: { RawAnimPose }? }
type RawAnimClip = { keyframes: { RawAnimKeyframe }? }

local BeastRigBuilder = {}

BeastRigBuilder.BEAST_FAMILIES = BeastRigGeometry.BEAST_FAMILIES
BeastRigBuilder.SMARTBONE2_CONFIG = BeastRigGeometry.SMARTBONE2_CONFIG
BeastRigBuilder.ARMOR_SHELL_OFFSETS = BeastRigGeometry.ARMOR_SHELL_OFFSETS
BeastRigBuilder.UNTRANSFORM_EQUIP_MUTEX_SEC = 0.25
BeastRigBuilder.MAX_MOUNT_ALLIES = BeastRigGeometry.MAX_MOUNT_ALLIES
BeastRigBuilder.BEAST_ROOT_PRIORITY = 127

BeastRigBuilder.DUAL_METER_CONFIG = {
	AMBER_BASE_RATE_PER_SEC = 1.1,
	AMBER_HYBRID_THRESHOLD = 80,
	HYBRID_PVP_DR = 0.20,
	HYBRID_PVE_DR = 0.32,
	CRIMSON_FULL_BEAST_THRESHOLD = 100,
	FULL_BEAST_DR_CAP = 0.45,
	FULL_BEAST_TIME_DECAY_PER_SEC = 0.0,
	HEAD_HURTBOX_DRAIN_MULT = 2.0,
	PVP_KILL_LEVEL_WINDOW = 50,
	DROWN_PLANE_CHEST_OFFSET_FRAC = 0.15,
}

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

local DEFAULT_BEAST_PROFILE: BeastProfile = { hybridScale = 1.18, beastScale = 1.75, drBonus = 0.12 }
local AURA_OBSIDIAN_COLOR = Color3.fromRGB(22, 18, 32)
local MAX_SERVER_HURTBOX_RADIUS = 6.5
local MAX_SERVER_HURTBOX_HEIGHT = 14.0
local CHARACTER_HIGHLIGHT_NAME = "TarosCharacterHighlight"
local LEGACY_HIGHLIGHT_NAMES = { "TarosBeastHighlight", "TarosAuraStage5Rim" }
local R15_SCALE_NAMES = { "BodyHeightScale", "BodyWidthScale", "BodyDepthScale", "HeadScale" }
local R6_PART_NAMES = { "Torso", "Head", "Left Arm", "Right Arm", "Left Leg", "Right Leg" }
local BASE_R15_HIP_HEIGHT = 2.0
local R6_HIP_SCALE_FACTOR = 2.1

type SavedPartStyle = { color: Color3, material: Enum.Material, reflectance: number, materialVariant: string }

local savedR15Scales: { [Model]: { [string]: number } } = setmetatable({}, { __mode = "k" }) :: any
local savedR6Sizes: { [Model]: { [string]: Vector3 } } = setmetatable({}, { __mode = "k" }) :: any
local savedHipHeight: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
local spawnHipHeight: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
local untransformMutexUntil: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
local savedAuraParts: { [BasePart]: SavedPartStyle } = setmetatable({}, { __mode = "k" }) :: any
local savedBodyTintParts: { [BasePart]: SavedPartStyle } = setmetatable({}, { __mode = "k" }) :: any
local amberMeterByChar: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
local crimsonFuryByChar: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
local playerCharConnections: { [number]: RBXScriptConnection } = {}
local cleanupWired = false

local AnimationRegistry: any = nil
do
	local animMod = Shared:FindFirstChild("AnimationRegistry")
	if animMod then
		local ok, mod = pcall(require, animMod)
		if ok then AnimationRegistry = mod end
	end
end

local BEAST_ANIM_CLIPS: { [string]: string } = {
	idle = "beast_idle",
	sprint = "beast_sprint",
	roar = "beast_roar",
	clawSlash = "beast_claw_slash",
}
BeastRigBuilder.BEAST_ANIM_CLIPS = BEAST_ANIM_CLIPS

BeastRigBuilder.getBeastFamily = BeastRigGeometry.getBeastFamily
BeastRigBuilder.getFamilyRigMetadata = BeastRigGeometry.getFamilyRigMetadata
BeastRigBuilder.updateSerpentineSpline = BeastRigGeometry.updateSerpentineSpline
BeastRigBuilder.createSculptedOverlayPart = BeastRigGeometry.createSculptedOverlayPart

local function hexToColor3(hex: string?): Color3
	if typeof(hex) ~= "string" then return Color3.fromRGB(168, 112, 214) end
	local clean = string.gsub(hex, "#", "")
	if #clean ~= 6 then return Color3.fromRGB(168, 112, 214) end
	local r = math.min(217, tonumber(string.sub(clean, 1, 2), 16) or 168)
	local g = math.min(217, tonumber(string.sub(clean, 3, 4), 16) or 112)
	local b = math.min(217, tonumber(string.sub(clean, 5, 6), 16) or 214)
	return Color3.fromRGB(r, g, b)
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
				if LEGACY_TORSO_EFFECT_NAMES[child.Name] or child:GetAttribute("TarosManagedAura") == true then
					child:Destroy()
				elseif child:IsA("Trail") and (child.Attachment0 == nil or child.Attachment0.Parent == t) then
					if child.Name == "Trail" and math.abs(child.Lifetime - 0.5) < 0.01 then child:Destroy() end
				end
			end
		end
	end
end

local function destroyLegacyHighlights(character: Model)
	for _, legacyName in ipairs(LEGACY_HIGHLIGHT_NAMES) do
		local old = character:FindFirstChild(legacyName)
		if old then old:Destroy() end
	end
end

function BeastRigBuilder.canEquipAfterUntransform(character: Model): boolean
	local untilAt = untransformMutexUntil[character]
	if not untilAt then return true end
	return os.clock() >= untilAt
end

function BeastRigBuilder.getRemainingEquipMutexSec(character: Model): number
	local untilAt = untransformMutexUntil[character]
	if not untilAt then return 0 end
	return math.max(0, untilAt - os.clock())
end

function BeastRigBuilder.isCharacterSeated(character: Model): boolean
	local hum = character:FindFirstChildOfClass("Humanoid")
	if not hum then return false end
	local seated = false
	pcall(function() seated = (hum.Sit == true) or (hum.SeatPart ~= nil) end)
	return seated
end

function BeastRigBuilder.syncCharacterHighlight(character: Model)
	destroyLegacyHighlights(character)
	local auraStage = (character:GetAttribute("_AuraStage") :: number?) or 0
	local auraOutline = (character:GetAttribute("_AuraColor") :: Color3?) or AURA_OBSIDIAN_COLOR
	local auraCoat = (character:GetAttribute("_AuraCoatColor") :: Color3?) or AURA_OBSIDIAN_COLOR
	local beastForm = (character:GetAttribute("BeastForm") :: string?) or "Base"
	local beastFill = character:GetAttribute("_BeastFillColor") :: Color3?
	local beastOutline = character:GetAttribute("_BeastOutlineColor") :: Color3?
	local beastFillTrans = math.max((character:GetAttribute("_BeastFillTransparency") :: number?) or 0.86, 0.85)

	local priority, fillColor, outlineColor, fillTrans, outTrans = "None", AURA_OBSIDIAN_COLOR, auraOutline, 0.88, 0.08
	if auraStage >= 5 then
		priority, fillColor, outlineColor, fillTrans, outTrans = "AuraStage5", auraCoat, auraOutline, 0.85, 0.05
	elseif beastForm ~= "Base" and beastFill and beastOutline then
		priority, fillColor, outlineColor, fillTrans, outTrans = "Beast", beastFill, beastOutline, beastFillTrans, 0.08
	elseif auraStage >= 1 then
		priority, fillColor, outlineColor, fillTrans, outTrans = "Default", auraCoat, auraOutline, math.clamp(0.92 - auraStage * 0.015, 0.85, 0.92), 0.08
	end

	local found = character:FindFirstChild(CHARACTER_HIGHLIGHT_NAME)
	local existing: Highlight? = if found and found:IsA("Highlight") then found else nil
	if priority == "None" then
		if existing then existing:Destroy() end
		character:SetAttribute("HighlightPriority", "None")
		return
	end
	local hl: Highlight
	if existing then
		hl = existing
	else
		local created = Instance.new("Highlight")
		created.Name = CHARACTER_HIGHLIGHT_NAME
		created.DepthMode = Enum.HighlightDepthMode.Occluded
		created.Parent = character
		hl = created
	end
	hl.FillColor = fillColor
	hl.OutlineColor = outlineColor
	hl.FillTransparency = math.max(fillTrans, 0.85)
	hl.OutlineTransparency = outTrans
	hl.Enabled = true
	character:SetAttribute("HighlightPriority", priority)
end

local function restoreCharacterScale(character: Model)
	local hum = character:FindFirstChildOfClass("Humanoid")
	local r15 = savedR15Scales[character]
	if hum and r15 then
		for name, val in pairs(r15) do
			local nv = hum:FindFirstChild(name)
			if nv and nv:IsA("NumberValue") then nv.Value = val end
		end
	end
	savedR15Scales[character] = nil

	local r6 = savedR6Sizes[character]
	if r6 then
		for name, origSize in pairs(r6) do
			local part = character:FindFirstChild(name)
			if part and part:IsA("BasePart") then part.Size = origSize end
		end
	end
	savedR6Sizes[character] = nil

	-- Clean spawn HipHeight restoration (falls back to spawn-captured baseline)
	local hh = savedHipHeight[character] or spawnHipHeight[character]
	if hum and hh ~= nil then hum.HipHeight = hh end
	savedHipHeight[character] = nil
end

local function restorePartStyle(part: BasePart, map: { [BasePart]: SavedPartStyle })
	local cached = map[part]
	if cached then
		part.Color, part.Material, part.Reflectance = cached.color, cached.material, cached.reflectance
		pcall(function() part.MaterialVariant = cached.materialVariant end)
		map[part] = nil
	end
end

function BeastRigBuilder.clearCharacterCaches(character: Model)
	BeastRigBuilder.dismountAllyFromBeast(character)
	BeastRigBuilder.destroyDorsalMountRig(character)
	savedR15Scales[character] = nil
	savedR6Sizes[character] = nil
	savedHipHeight[character] = nil
	spawnHipHeight[character] = nil
	untransformMutexUntil[character] = nil
	amberMeterByChar[character] = nil
	crimsonFuryByChar[character] = nil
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
		return player.CharacterRemoving:Connect(function(char: Model) BeastRigBuilder.clearCharacterCaches(char) end)
	end)
	if ok and conn then playerCharConnections[player.UserId] = conn end
end

function BeastRigBuilder.initCleanup()
	if cleanupWired then return end
	cleanupWired = true
	pcall(function()
		for _, p in ipairs(Players:GetPlayers()) do
			bindPlayerCleanup(p)
		end
		Players.PlayerAdded:Connect(bindPlayerCleanup)
		Players.PlayerRemoving:Connect(function(p: Player)
			if p.Character then BeastRigBuilder.clearCharacterCaches(p.Character) end
			local conn = playerCharConnections[p.UserId]
			if conn then
				conn:Disconnect()
				playerCharConnections[p.UserId] = nil
			end
		end)
	end)
end

BeastRigBuilder.initCleanup()

local function applyCharacterScale(character: Model, scaleMult: number)
	if math.abs(scaleMult - 1.0) < 0.02 then
		restoreCharacterScale(character)
		return
	end
	local hum = character:FindFirstChildOfClass("Humanoid")
	if not hum then return end
	if spawnHipHeight[character] == nil then spawnHipHeight[character] = hum.HipHeight end
	if savedHipHeight[character] == nil then savedHipHeight[character] = spawnHipHeight[character] end

	local hasR15 = false
	for _, sName in ipairs(R15_SCALE_NAMES) do
		local nv = hum:FindFirstChild(sName)
		if nv and nv:IsA("NumberValue") then
			hasR15 = true
			if not savedR15Scales[character] then savedR15Scales[character] = {} end
			if savedR15Scales[character][sName] == nil then savedR15Scales[character][sName] = nv.Value end
			nv.Value = savedR15Scales[character][sName] * scaleMult
		end
	end

	if not hasR15 then
		if not savedR6Sizes[character] then savedR6Sizes[character] = {} end
		for _, pName in ipairs(R6_PART_NAMES) do
			local part = character:FindFirstChild(pName)
			if part and part:IsA("BasePart") then
				if savedR6Sizes[character][pName] == nil then savedR6Sizes[character][pName] = part.Size end
				part.Size = savedR6Sizes[character][pName] * scaleMult
			end
		end
		hum.HipHeight = (savedHipHeight[character] or BASE_R15_HIP_HEIGHT) + (scaleMult - 1.0) * R6_HIP_SCALE_FACTOR
	end
end

function BeastRigBuilder.getProfile(herbId: string): BeastProfile return BeastRigBuilder.BEAST_PROFILES[herbId] or DEFAULT_BEAST_PROFILE end

function BeastRigBuilder.triggerBeastClip(character: Model, action: string): string?
	local clipId = BEAST_ANIM_CLIPS[action]
	if not clipId then return nil end
	if AnimationRegistry and type(AnimationRegistry.getClip) == "function" then
		local ok, def = pcall(AnimationRegistry.getClip, clipId)
		if ok and def == nil then return nil end
	end
	pcall(function()
		character:SetAttribute("ActiveBeastClip", clipId)
		character:SetAttribute("ActiveBeastClipAt", os.clock())
	end)
	return clipId
end

function BeastRigBuilder.clearTransformation(character: Model)
	local wasTransformed = character:GetAttribute("BeastForm") ~= nil and character:GetAttribute("BeastForm") ~= "Base"
	BeastRigBuilder.destroyDorsalMountRig(character)
	local old = character:FindFirstChild("TarosBeastOverlay")
	if old then old:Destroy() end
	cleanupLegacyTorsoEffects(character)
	destroyLegacyHighlights(character)
	for _, child in ipairs(character:GetChildren()) do
		if child:IsA("BasePart") then
			restorePartStyle(child, savedBodyTintParts)
			if ((character:GetAttribute("_AuraStage") :: number?) or 0) <= 0 then restorePartStyle(child, savedAuraParts) end
		end
	end
	restoreCharacterScale(character)
	if wasTransformed then
		untransformMutexUntil[character] = os.clock() + BeastRigBuilder.UNTRANSFORM_EQUIP_MUTEX_SEC
		character:SetAttribute("UntransformEquipMutexUntil", untransformMutexUntil[character])
	end
	character:SetAttribute("BeastForm", "Base")
	character:SetAttribute("BeastFamily", nil)
	character:SetAttribute("BeastHerbId", nil)
	character:SetAttribute("BeastStunImmune", false)
	character:SetAttribute("BeastPreservesStyleAndWeapon", true)
	character:SetAttribute("BeastPvpDr", 0)
	character:SetAttribute("BeastPveDr", 0)
	character:SetAttribute("BeastM1FloorExtendY", nil)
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
	-- Seated morph block (prevents seat weld clipping & physics ejection)
	if BeastRigBuilder.isCharacterSeated(character) then
		character:SetAttribute("LastMorphBlockedReason", "Seated")
		return false
	end

	local def = SpiritHerbRegistry.get(herbId)
	if not def or def.family ~= "Beast" then return false end

	BeastRigBuilder.clearTransformation(character)

	local torso = (character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso")) :: BasePart?
	local head = character:FindFirstChild("Head") :: BasePart?
	local rHand = (character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm")) :: BasePart?
	local lHand = (character:FindFirstChild("LeftHand") or character:FindFirstChild("Left Arm")) :: BasePart?
	if not torso or not head then return false end

	local profile = BeastRigBuilder.getProfile(def.id)
	local family = BeastRigGeometry.getBeastFamily(def.id)
	local familyMeta = BeastRigGeometry.getFamilyRigMetadata(family)
	local isFullBeast = (targetForm == "FullBeast")
	local scaleMult = if isFullBeast then profile.beastScale else profile.hybridScale
	applyCharacterScale(character, scaleMult)

	local dm = BeastRigBuilder.DUAL_METER_CONFIG
	local pvpDr = if isFullBeast then dm.FULL_BEAST_DR_CAP else dm.HYBRID_PVP_DR
	local pveDr = if isFullBeast then dm.FULL_BEAST_DR_CAP else dm.HYBRID_PVE_DR

	character:SetAttribute("BeastForm", targetForm)
	character:SetAttribute("BeastFamily", family)
	character:SetAttribute("BeastHerbId", def.id)
	character:SetAttribute("BeastStunImmune", isFullBeast)
	character:SetAttribute("BeastPreservesStyleAndWeapon", not isFullBeast or profile.preservesWeapons == true)
	character:SetAttribute("BeastPvpDr", pvpDr)
	character:SetAttribute("BeastPveDr", pveDr)
	character:SetAttribute("BeastM1FloorExtendY", familyMeta.m1FloorExtendY)
	character:SetAttribute("NeedsFootIK", familyMeta.footPlanting == true or scaleMult >= 1.6)
	character:SetAttribute("ServerHurtboxRadius", math.min(MAX_SERVER_HURTBOX_RADIUS, math.max(2.0, 2.0 * scaleMult)))
	character:SetAttribute("ServerHurtboxHeight", math.min(MAX_SERVER_HURTBOX_HEIGHT, math.max(5.5, 5.5 * scaleMult)))
	character:SetAttribute("LastMorphBlockedReason", nil)

	local overlay = Instance.new("Model")
	overlay.Name = "TarosBeastOverlay"
	overlay:SetAttribute("BeastFamily", family)
	overlay:SetAttribute("SmartBoneMaxActors", BeastRigGeometry.SMARTBONE2_CONFIG.MAX_ACTORS)
	overlay:SetAttribute("SmartBoneMaxSubsteps", BeastRigGeometry.SMARTBONE2_CONFIG.MAX_SUBSTEPS)

	local isMythical = (def.rarity == "Mythical" or def.id == "golden_giant" or def.id == "phoenix")
	local isArmored = (def.id == "turtle" or def.id == "rhino" or def.id == "allosaurus" or def.id == "brachiosaurus" or def.id == "serpent" or def.id == "blue_dragon" or def.id == "mole")
	local isFurred = (def.id == "rabbit" or def.id == "lion" or def.id == "bison" or def.id == "mammoth" or def.id == "leopard" or def.id == "falcon" or def.id == "hatching")
	local mat = if def.id == "golden_giant" then Enum.Material.Metal elseif isArmored then Enum.Material.Slate elseif isFurred then Enum.Material.Fabric else Enum.Material.SmoothPlastic
	local overlayPreset = if def.id == "golden_giant" then "TarosBrushedBrass" elseif isArmored then "TarosWeatheredSlate" elseif isFurred then "TarosSailCanvas" else "TarosWarmPlaster"
	local glowMat = Enum.Material.Glass
	local g = if isFullBeast then 1.24 else 1.0
	local ivory = Color3.fromRGB(214, 206, 188)
	local baseCol = PbrPalette.clampAlbedo(def.color, def.id == "golden_giant")
	local accentCol = PbrPalette.clampAlbedo(def.accentColor, isMythical)

	local eyeL = BeastRigGeometry.addWeldPart(overlay, head, "BeastEyeL", Vector3.new(0.22 * g, 0.14 * g, 0.08), CFrame.new(-0.24, 0.14, -0.58), accentCol, glowMat)
	local eyeR = BeastRigGeometry.addWeldPart(overlay, head, "BeastEyeR", Vector3.new(0.22 * g, 0.14 * g, 0.08), CFrame.new(0.24, 0.14, -0.58), accentCol, glowMat)
	PbrPalette.applySurface(eyeL, "TarosEmissiveCore", accentCol)
	PbrPalette.applySurface(eyeR, "TarosEmissiveCore", accentCol)

	local shL = BeastRigGeometry.addWeldPart(overlay, torso, "BeastShoulderL", Vector3.new(1.36 * g, 0.90 * g, 1.36 * g), CFrame.new(-1.42, 0.62, 0) * CFrame.Angles(0, 0, math.rad(14)), baseCol, mat)
	local shR = BeastRigGeometry.addWeldPart(overlay, torso, "BeastShoulderR", Vector3.new(1.36 * g, 0.90 * g, 1.36 * g), CFrame.new(1.42, 0.62, 0) * CFrame.Angles(0, 0, math.rad(-14)), baseCol, mat)
	local chest = BeastRigGeometry.addWeldPart(overlay, torso, "BeastChestPlate", Vector3.new(2.12 * g, 1.54 * g, 1.26 * g), CFrame.new(0, 0.08, 0), baseCol, mat)
	PbrPalette.applySurface(shL, overlayPreset, baseCol)
	PbrPalette.applySurface(shR, overlayPreset, baseCol)
	PbrPalette.applySurface(chest, overlayPreset, baseCol)

	if def.id == "golden_giant" and ((character:GetAttribute("_AuraStage") :: number?) or 0) <= 0 then
		for _, child in ipairs(character:GetChildren()) do
			if child:IsA("BasePart") and child.Name ~= "HumanoidRootPart" then
				if not savedBodyTintParts[child] then savedBodyTintParts[child] = {
					color = child.Color,
					material = child.Material,
					reflectance = child.Reflectance,
					materialVariant = child.MaterialVariant,
				} end
				PbrPalette.applySurface(child, "TarosBrushedBrass", baseCol)
			end
		end
	end

	BeastRigGeometry.buildSpeciesSilhouette(overlay, character, head, torso, lHand, rHand, def, isFullBeast, g, baseCol, accentCol, mat, glowMat, ivory)

	for _, pair in ipairs({ { rHand, "R" }, { lHand, "L" } }) do
		local hand = pair[1] :: BasePart?
		if hand then
			if def.m1Style == "BeastClaw" then
				for i = -1, 1 do
					BeastRigGeometry.addWeldPart(overlay, hand, "Claw_" .. (pair[2] :: string) .. tostring(i), Vector3.new(0.14 * g, 0.14 * g, 1.35 * g), CFrame.new(i * 0.24, -0.25, -0.85), accentCol, glowMat)
				end
			else
				BeastRigGeometry.addWeldPart(overlay, hand, "HeavyPaw_" .. (pair[2] :: string), Vector3.new(1.25 * g, 1.25 * g, 1.25 * g), CFrame.new(0, -0.2, 0), baseCol, mat)
			end
		end
	end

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

	-- Mount 4-ally WeldModel dorsal saddle on FullBeast (and optionally ready for Hybrid)
	local beastPlayer: Player? = nil
	pcall(function() beastPlayer = Players:GetPlayerFromCharacter(character) end)
	BeastRigBuilder.createDorsalMountRig(character, beastPlayer, scaleMult)
	return true
end

function BeastRigBuilder.clearElementalWeaponLimb(character: Model)
	local old = character:FindFirstChild("TarosElementalWeaponLimb")
	if old then old:Destroy() end
end

function BeastRigBuilder.applyElementalWeaponLimb(character: Model, herbDef: SpiritHerbTypes.SpiritHerbDef?, auraActive: boolean?): boolean
	BeastRigBuilder.clearElementalWeaponLimb(character)
	if not herbDef or herbDef.family ~= "Elemental" then return false end
	local style = herbDef.m1Style
	if style ~= "ElementalSword" and style ~= "ElementalSpear" and style ~= "ElementalBigFist" then return false end
	local rHand = (character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm")) :: BasePart?
	local lHand = (character:FindFirstChild("LeftHand") or character:FindFirstChild("Left Arm")) :: BasePart?
	if not rHand then return false end

	local isAura = auraActive == true
	local model = Instance.new("Model")
	model.Name = "TarosElementalWeaponLimb"
	model:SetAttribute("AuraCoated", isAura)
	local outerCol = if isAura then AURA_OBSIDIAN_COLOR else PbrPalette.clampAlbedo(herbDef.color, false)
	local outerMat = if isAura then Enum.Material.Metal else Enum.Material.Glass
	local coreAccent = PbrPalette.clampAlbedo(herbDef.accentColor, false)

	if style == "ElementalSword" then
		local core = BeastRigGeometry.addWeldPart(model, rHand, "ElementalBladeCore", Vector3.new(0.16, 0.34, 4.2), CFrame.new(0, -0.2, -2.5), if isAura then coreAccent else Color3.fromRGB(214, 212, 208), Enum.Material.Glass)
		PbrPalette.applySurface(core, "TarosEmissiveCore", if isAura then coreAccent else Color3.fromRGB(214, 212, 208))
		local sheath = BeastRigGeometry.addWeldPart(model, rHand, "ElementalBladeSheath", Vector3.new(0.28, 0.56, 4.6), CFrame.new(0, -0.2, -2.65), outerCol, outerMat)
		sheath.Transparency = if isAura then 0.22 else 0.38
		if isAura then PbrPalette.applySurface(sheath, "TarosObsidianAura", AURA_OBSIDIAN_COLOR) end
		local tip = BeastRigGeometry.addWeldPart(model, core, "ElementalBladeTip", Vector3.new(0.24, 0.52, 1.1), CFrame.new(0, 0, -2.65) * CFrame.Angles(0, math.rad(180), 0), coreAccent, Enum.Material.Glass, nil, true)
		PbrPalette.applySurface(tip, "TarosEmissiveCore", coreAccent)
	elseif style == "ElementalSpear" then
		local shaft = BeastRigGeometry.addWeldPart(model, rHand, "ElementalSpearShaft", Vector3.new(0.22, 0.22, 6.2), CFrame.new(0, -0.2, -2.4), outerCol, outerMat)
		if isAura then
			PbrPalette.applySurface(shaft, "TarosObsidianAura", AURA_OBSIDIAN_COLOR)
			local sCore = BeastRigGeometry.addWeldPart(model, shaft, "ElementalSpearCore", Vector3.new(0.12, 0.12, 5.8), CFrame.new(0, 0, 0), PbrPalette.clampAlbedo(herbDef.color, false), Enum.Material.Glass)
			PbrPalette.applySurface(sCore, "TarosEmissiveCore", PbrPalette.clampAlbedo(herbDef.color, false))
		end
		local head = BeastRigGeometry.addWeldPart(model, rHand, "ElementalSpearHead", Vector3.new(0.32, 0.72, 1.65), CFrame.new(0, -0.2, -5.85) * CFrame.Angles(0, math.rad(180), 0), coreAccent, Enum.Material.Glass, nil, true)
		PbrPalette.applySurface(head, "TarosEmissiveCore", coreAccent)
	else
		for _, pair in ipairs({ { rHand, "R" }, { lHand, "L" } }) do
			local hand = pair[1] :: BasePart?
			if hand then
				local side = pair[2] :: string
				local fist = BeastRigGeometry.addWeldPart(model, hand, "ElementalBigFist_" .. side, Vector3.new(2.1, 2.1, 2.1), CFrame.new(0, -0.45, -0.2), outerCol, outerMat, Enum.PartType.Ball)
				fist.Transparency = if isAura then 0.28 else 0.20
				if isAura then
					PbrPalette.applySurface(fist, "TarosObsidianAura", AURA_OBSIDIAN_COLOR)
					local fCore =
						BeastRigGeometry.addWeldPart(model, fist, "ElementalFistCore_" .. side, Vector3.new(1.25, 1.25, 1.25), CFrame.new(0, 0, 0), PbrPalette.clampAlbedo(herbDef.color, false), Enum.Material.Glass, Enum.PartType.Ball)
					PbrPalette.applySurface(fCore, "TarosEmissiveCore", PbrPalette.clampAlbedo(herbDef.color, false))
				end
				local ring = BeastRigGeometry.addWeldPart(
					model,
					hand,
					"ElementalWristRing_" .. side,
					Vector3.new(0.35, 1.65, 1.65),
					CFrame.new(0, 0.15, 0) * CFrame.Angles(0, 0, math.rad(90)),
					if isAura then AURA_OBSIDIAN_COLOR else coreAccent,
					outerMat,
					Enum.PartType.Cylinder
				)
				if isAura then PbrPalette.applySurface(ring, "TarosObsidianAura", AURA_OBSIDIAN_COLOR) end
			end
		end
	end
	model.Parent = character
	return true
end

local function getAuraLimbNames(stage: number): { string }
	local out: { string } = {}
	if stage >= 1 then
		for _, n in ipairs({ "LeftHand", "RightHand" }) do
			table.insert(out, n)
		end
	end
	if stage >= 2 then
		for _, n in ipairs({
			"LeftLowerArm",
			"RightLowerArm",
			"LeftUpperArm",
			"RightUpperArm",
			"Left Arm",
			"Right Arm",
			"LeftFoot",
			"RightFoot",
			"LeftLowerLeg",
			"RightLowerLeg",
		}) do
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
	if stage >= 5 then table.insert(out, "Head") end
	return out
end

function BeastRigBuilder.applyAuraCoating(character: Model, stage: number, auraColor: Color3?)
	for _, child in ipairs(character:GetChildren()) do
		if child:IsA("BasePart") then restorePartStyle(child, savedAuraParts) end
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
			if not savedAuraParts[child] then savedAuraParts[child] = {
				color = child.Color,
				material = child.Material,
				reflectance = child.Reflectance,
				materialVariant = child.MaterialVariant,
			} end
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
	if not rankNum or rankNum > 4 then return end
	local torso = (character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso")) :: BasePart?
	if not torso then return end
	local col = hexToColor3(hexColor)
	local model = Instance.new("Model")
	model.Name = "TarosPathwayAura"
	local isArch = (rankNum == 1)
	local ringRadii = if isArch then { 1.65, 2.35, 3.05 } else { 1.95 }
	for rIdx, rad in ipairs(ringRadii) do
		local tilt = if isArch then math.rad((rIdx - 2) * 24) else math.rad(12)
		local pivot = BeastRigGeometry.addMotorPart(
			model,
			torso,
			"PathwayHaloPivot_" .. tostring(rIdx),
			"HaloPivot" .. (if rIdx == 1 then "" else tostring(rIdx)),
			Vector3.new(0.1, 0.1, 0.1),
			CFrame.new(0, 0.65, 1.25 + (rIdx - 1) * 0.22) * CFrame.Angles(tilt, 0, math.rad(rIdx * 15)),
			CFrame.new(),
			col,
			Enum.Material.SmoothPlastic
		)
		pivot.Transparency = 1
		pivot:SetAttribute("SpinDir", if rIdx % 2 == 1 then 1 else -1)
		local segLen = (2 * math.pi * rad / 12) * 1.12
		local minTrans = if rIdx == 1 then 0.20 else 0.40
		for i = 1, 12 do
			local ang = ((i - 1) / 12) * math.pi * 2
			local seg = BeastRigGeometry.addWeldPart(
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
		end
	end
	local auraAnchor = BeastRigGeometry.makeAuraAnchor(model, torso, "PathwayAuraAnchor")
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

local function isFiniteNumber(v: any): boolean return type(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge end

function BeastRigBuilder.verifyAllMorphJointRetargets(): MorphRetargetAuditResult
	local reg = AnimationRegistry
	if reg == nil then pcall(function()
		local m = Shared:FindFirstChild("AnimationRegistry")
		if m then
			local ok, loaded = pcall(require, m)
			if ok then
				reg = loaded
				AnimationRegistry = loaded
			end
		end
	end) end
	local ids: { string } = {}
	for id in pairs(BeastRigBuilder.BEAST_PROFILES) do
		table.insert(ids, id)
	end
	table.sort(ids)

	local failed: { string } = {}
	local passed, minHip, maxHip, minR6Off, maxR6Off = 0, math.huge, -math.huge, math.huge, -math.huge
	local clipSlotsOk, clipSlotErr = true, ""
	for _, slot in ipairs({ "idle", "sprint", "roar", "clawSlash" }) do
		local clipId = BEAST_ANIM_CLIPS[slot]
		if reg and type(reg.CLIPS) == "table" then
			local clipDef = reg.CLIPS[clipId] :: RawAnimClip?
			if not clipDef or type(clipDef.keyframes) ~= "table" or #clipDef.keyframes < 2 then
				clipSlotsOk, clipSlotErr = false, "invalid clip: " .. tostring(clipId)
				break
			end
			for _, kf in ipairs(clipDef.keyframes) do
				local poses = kf.poses
				if poses then
					for _, ps in ipairs(poses) do
						if not VALID_R15_JOINTS[ps.jointName] then
							clipSlotsOk, clipSlotErr = false, "invalid R15 joint in " .. tostring(clipId)
							break
						end
					end
				end
				if not clipSlotsOk then break end
			end
		end
	end

	for _, id in ipairs(ids) do
		local profile = BeastRigBuilder.BEAST_PROFILES[id]
		local reasons: { string } = {}
		if not clipSlotsOk then table.insert(reasons, clipSlotErr) end
		if not BeastRigGeometry.FAMILY_BY_HERB_ID[id] then table.insert(reasons, "missing anatomical BeastFamily mapping") end
		local hScale, bScale = profile and profile.hybridScale, profile and profile.beastScale
		if not isFiniteNumber(hScale) or not isFiniteNumber(bScale) then
			table.insert(reasons, "non-finite scale")
		elseif hScale < 1.0 or bScale < hScale or bScale > 4.0 then
			table.insert(reasons, "scale bounds out of range")
		else
			local r15Hybrid, r15Full = BASE_R15_HIP_HEIGHT * hScale, BASE_R15_HIP_HEIGHT * bScale
			local r6HybridOff, r6FullOff = (hScale - 1.0) * R6_HIP_SCALE_FACTOR, (bScale - 1.0) * R6_HIP_SCALE_FACTOR
			if r15Hybrid < BASE_R15_HIP_HEIGHT or r15Full > 8.5 then table.insert(reasons, "R15 HipHeight out of bounds") end
			if r6HybridOff < 0 or r6FullOff > 6.5 then table.insert(reasons, "R6 HipHeight offset out of bounds") end
			minHip = math.min(minHip, r15Hybrid)
			maxHip = math.max(maxHip, r15Full)
			minR6Off = math.min(minR6Off, r6HybridOff)
			maxR6Off = math.max(maxR6Off, r6FullOff)
		end
		if #reasons == 0 then
			passed += 1
		else
			table.insert(failed, id .. ": " .. table.concat(reasons, ", "))
		end
	end
	if minHip == math.huge then
		minHip, maxHip, minR6Off, maxR6Off = 0, 0, 0, 0
	end
	return {
		total = #ids,
		passed = passed,
		failed = failed,
		hipHeightBounds = { min = minHip, max = maxHip },
		r6HipOffsetBounds = { min = minR6Off, max = maxR6Off },
	}
end

-- =========================================================================
-- Dual-Meter Multi-Stage Beast Evolution & Exact Drown Plane
--   * AmberMeter: +1.1%/s base -> >= 80% bidirectional Hybrid (+20% PvP / +32% PvE DR)
--   * CrimsonFury: combat-fed -> 100% FullBeast (+45% DR cap, stun immune, 0%/s decay,
--                  2.0x head-hurtbox drain, 100% refill on +-50-lv PvP kill)
--   * Exact drown plane: Y_chest = HRP.Y - 0.15 * H
-- =========================================================================

local function getCurrentBeastForm(character: Model): BeastForm
	local raw = character:GetAttribute("BeastForm")
	if raw == "Hybrid" or raw == "FullBeast" then return raw end
	return "Base"
end

function BeastRigBuilder.getActiveDamageReduction(character: Model, isPvp: boolean): number
	local dm = BeastRigBuilder.DUAL_METER_CONFIG
	local form = getCurrentBeastForm(character)
	if form == "FullBeast" then return dm.FULL_BEAST_DR_CAP end
	if form == "Hybrid" then return if isPvp then dm.HYBRID_PVP_DR else dm.HYBRID_PVE_DR end
	return 0
end

function BeastRigBuilder.getMeterState(character: Model): BeastMeterState
	local dm = BeastRigBuilder.DUAL_METER_CONFIG
	local amber = math.clamp(amberMeterByChar[character] or 0, 0, 100)
	local crimson = math.clamp(crimsonFuryByChar[character] or 0, 0, 100)
	local form = getCurrentBeastForm(character)
	local isFull = (form == "FullBeast")
	local isHybrid = (form == "Hybrid")
	character:SetAttribute("AmberMeter", amber)
	character:SetAttribute("CrimsonFury", crimson)
	return {
		amberMeter = amber,
		crimsonFury = crimson,
		form = form,
		canEnterHybrid = amber >= dm.AMBER_HYBRID_THRESHOLD,
		canEnterFullBeast = crimson >= dm.CRIMSON_FULL_BEAST_THRESHOLD,
		pvpDr = if isFull then dm.FULL_BEAST_DR_CAP elseif isHybrid then dm.HYBRID_PVP_DR else 0,
		pveDr = if isFull then dm.FULL_BEAST_DR_CAP elseif isHybrid then dm.HYBRID_PVE_DR else 0,
		stunImmune = isFull,
		preservesStyleAndWeapon = not isFull,
	}
end

function BeastRigBuilder.stepMeters(character: Model, dt: number): BeastMeterState
	local dm = BeastRigBuilder.DUAL_METER_CONFIG
	local safeDt = if dt > 0 then dt else 0
	-- AmberMeter fills passively at +1.1%/s; CrimsonFury has strict 0%/s time decay!
	amberMeterByChar[character] = math.clamp((amberMeterByChar[character] or 0) + dm.AMBER_BASE_RATE_PER_SEC * safeDt, 0, 100)
	local curCrimson = crimsonFuryByChar[character] or 0
	crimsonFuryByChar[character] = math.clamp(curCrimson - dm.FULL_BEAST_TIME_DECAY_PER_SEC * safeDt, 0, 100)
	return BeastRigBuilder.getMeterState(character)
end

function BeastRigBuilder.addCrimsonFury(character: Model, delta: number): BeastMeterState
	local safeDelta = if type(delta) == "number" and delta == delta then delta else 0
	crimsonFuryByChar[character] = math.clamp((crimsonFuryByChar[character] or 0) + safeDelta, 0, 100)
	return BeastRigBuilder.getMeterState(character)
end

function BeastRigBuilder.applyBeastDamageDrain(character: Model, baseDrainPct: number, isHeadHurtbox: boolean?): BeastMeterState
	local dm = BeastRigBuilder.DUAL_METER_CONFIG
	local mult = if isHeadHurtbox == true then dm.HEAD_HURTBOX_DRAIN_MULT else 1.0
	local drain = math.max(0, baseDrainPct) * mult
	local nextCrimson = math.clamp((crimsonFuryByChar[character] or 0) - drain, 0, 100)
	crimsonFuryByChar[character] = nextCrimson
	if getCurrentBeastForm(character) == "FullBeast" and nextCrimson <= 0 then
		local herbId = character:GetAttribute("BeastHerbId")
		if type(herbId) == "string" and (amberMeterByChar[character] or 0) >= dm.AMBER_HYBRID_THRESHOLD then
			BeastRigBuilder.applyTransformation(character, herbId, "Hybrid")
		else
			BeastRigBuilder.clearTransformation(character)
		end
	end
	return BeastRigBuilder.getMeterState(character)
end

function BeastRigBuilder.onPvpKillRefill(character: Model, killerLevel: number, victimLevel: number): boolean
	local dm = BeastRigBuilder.DUAL_METER_CONFIG
	if math.abs(killerLevel - victimLevel) <= dm.PVP_KILL_LEVEL_WINDOW then
		crimsonFuryByChar[character] = 100
		BeastRigBuilder.getMeterState(character)
		return true
	end
	return false
end

function BeastRigBuilder.tryToggleEvolutionForm(character: Model, herbId: string, desiredForm: BeastForm): (boolean, string?)
	local dm = BeastRigBuilder.DUAL_METER_CONFIG
	if desiredForm == "Base" then
		BeastRigBuilder.clearTransformation(character)
		return true, nil
	end
	local state = BeastRigBuilder.getMeterState(character)
	if desiredForm == "Hybrid" then
		if state.amberMeter < dm.AMBER_HYBRID_THRESHOLD then return false, "AmberMeterBelow80" end
		local ok = BeastRigBuilder.applyTransformation(character, herbId, "Hybrid")
		return ok, if ok then nil else "TransformFailed"
	end
	if state.crimsonFury < dm.CRIMSON_FULL_BEAST_THRESHOLD then return false, "CrimsonFuryBelow100" end
	local ok = BeastRigBuilder.applyTransformation(character, herbId, "FullBeast")
	return ok, if ok then nil else "TransformFailed"
end

function BeastRigBuilder.computeDrownPlaneY(hrpY: number, characterHeight: number): number return hrpY - BeastRigBuilder.DUAL_METER_CONFIG.DROWN_PLANE_CHEST_OFFSET_FRAC * math.max(0, characterHeight) end

function BeastRigBuilder.isBeastSubmerged(character: Model, waterSurfaceY: number): boolean
	local hrp = character:FindFirstChild("HumanoidRootPart")
	if not hrp or not hrp:IsA("BasePart") then return false end
	local h = (character:GetAttribute("ServerHurtboxHeight") :: number?) or 5.5
	return waterSurfaceY >= BeastRigBuilder.computeDrownPlaneY(hrp.Position.Y, h)
end

BeastRigBuilder.createDorsalMountRig = BeastRigGeometry.createDorsalMountRig
BeastRigBuilder.mountAllyOnBeast = BeastRigGeometry.mountAllyOnBeast
BeastRigBuilder.dismountAllyFromBeast = BeastRigGeometry.dismountAllyFromBeast
BeastRigBuilder.dismountAllAllies = BeastRigGeometry.dismountAllAllies
BeastRigBuilder.destroyDorsalMountRig = BeastRigGeometry.destroyDorsalMountRig
BeastRigBuilder.getMountedAllies = BeastRigGeometry.getMountedAllies

return BeastRigBuilder
