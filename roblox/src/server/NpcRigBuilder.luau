--!strict
-- Builds Roblox-native R6-style Humanoid NPC / Enemy / Boss rigs (Split Orchestrator < 780 LOC)
-- Delegates armor shell offsets (+0.035/+0.070/+0.105), dirty-slot gear swaps, boss weapons/headgear,
-- and SmartBone-2 coat/cape tails (<= 110 st, paused > 22 ms) to NpcRigAccessories.luau.
-- Strictly 100% humanoid; ZERO Rock/Mud materials, ZERO Neon, ZERO RGB > 217.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local PbrPalette = require(Shared:WaitForChild("PbrPalette"))
local NpcRigAccessories = require(script.Parent:WaitForChild("NpcRigAccessories"))

export type BossArchetype = "Sentinel" | "Duelist" | "Magister" | "Colossus" | "Monarch"
export type BossWeaponType = NpcRigAccessories.BossWeaponType
export type BossHeadgear = NpcRigAccessories.BossHeadgear
export type BossCoatStyle = NpcRigAccessories.BossCoatStyle
export type GearSlot = NpcRigAccessories.GearSlot

export type BossIdentityOverride = {
	islandIndex: number,
	archetype: BossArchetype,
	headgear: BossHeadgear,
	headgearVariant: string?,
	extraHalo: boolean?,
	dualHalo: boolean?,
	coatStyle: BossCoatStyle,
	weaponType: BossWeaponType,
	weaponVariant: string?,
	weaponScale: number,
	torsoColor: Color3?,
	limbColor: Color3?,
	cloakColor: Color3?,
	accentColor: Color3?,
	eyeColor: Color3?,
	weaponColor: Color3?,
	phase2Accent: Color3?,
	phase2WeaponColor: Color3?,
	phase2OutlineColor: Color3?,
	phase2HaloSpinMult: number?,
}

export type NpcSkinConfig = {
	name: string,
	title: string,
	position: Vector3,
	scale: number?,
	maxHp: number?,
	walkSpeed: number?,
	skinColor: Color3,
	torsoColor: Color3,
	limbColor: Color3,
	accentColor: Color3,
	eyeColor: Color3,
	cloakColor: Color3?,
	hasCrown: boolean?,
	weaponColor: Color3?,
	anchored: boolean?,
	isBoss: boolean?,
	archetype: BossArchetype?,
	bossWeaponType: BossWeaponType?,
	headgear: BossHeadgear?,
	coatStyle: BossCoatStyle?,
	bossWeaponScale: number?,
	groundOffset: number?,
	islandIndex: number?,
}

local NpcRigBuilder = {}

NpcRigBuilder.ARMOR_SHELL_OFFSETS = NpcRigAccessories.ARMOR_SHELL_OFFSETS
NpcRigBuilder.markGearSlotDirty = NpcRigAccessories.markSlotDirty
NpcRigBuilder.consumeDirtySlots = NpcRigAccessories.consumeDirtySlots
NpcRigBuilder.stepSmartBoneCoat = NpcRigAccessories.stepSmartBoneCoat

local PHASE2_EYE_COLOR = Color3.fromRGB(217, 42, 56)
local ARCHETYPE_CYCLE: { BossArchetype } = { "Sentinel", "Duelist", "Magister", "Colossus", "Monarch" }
local ARCHETYPE_PRESETS: { [BossArchetype]: { weapon: BossWeaponType, headgear: BossHeadgear, coat: BossCoatStyle, weaponScale: number } } = {
	Sentinel = { weapon = "Halberd", headgear = "VisorHelm", coat = "AdmiralCoat", weaponScale = 1.95 },
	Duelist = { weapon = "Katana", headgear = "ConicalHat", coat = "SplitCape", weaponScale = 1.85 },
	Magister = { weapon = "Staff", headgear = "Halo", coat = "Mantle", weaponScale = 1.75 },
	Colossus = { weapon = "Greatsword", headgear = "Hood", coat = "Trenchcoat", weaponScale = 2.15 },
	Monarch = { weapon = "Scepter", headgear = "Crown", coat = "AdmiralCoat", weaponScale = 1.90 },
}

-- Per-island visual identity overrides for all 20 iconic 100% humanoid First Sea bosses (#1..#20)
local BOSS_IDENTITY_OVERRIDES: { [string]: BossIdentityOverride } = {
	["Inspector Gray"] = {
		islandIndex = 1,
		archetype = "Magister",
		headgear = "Hood",
		headgearVariant = "monocle",
		coatStyle = "Trenchcoat",
		weaponType = "Staff",
		weaponVariant = "lantern_orb",
		weaponScale = 1.75,
		torsoColor = Color3.fromRGB(54, 60, 70),
		limbColor = Color3.fromRGB(36, 40, 48),
		cloakColor = Color3.fromRGB(64, 72, 82),
		accentColor = Color3.fromRGB(204, 212, 216),
		eyeColor = Color3.fromRGB(178, 208, 216),
		weaponColor = Color3.fromRGB(206, 214, 217),
		phase2Accent = PHASE2_EYE_COLOR,
		phase2WeaponColor = Color3.fromRGB(217, 86, 98),
		phase2HaloSpinMult = 2.0,
	},
	["Cinder Gale Raider"] = {
		islandIndex = 2,
		archetype = "Duelist",
		headgear = "ConicalHat",
		coatStyle = "SplitCape",
		weaponType = "Katana",
		weaponVariant = "ember_fuller",
		weaponScale = 1.85,
		torsoColor = Color3.fromRGB(52, 34, 30),
		limbColor = Color3.fromRGB(38, 26, 24),
		cloakColor = Color3.fromRGB(98, 40, 24),
		accentColor = Color3.fromRGB(217, 118, 52),
		eyeColor = Color3.fromRGB(217, 142, 56),
		weaponColor = Color3.fromRGB(217, 108, 44),
		phase2Accent = Color3.fromRGB(217, 85, 34),
		phase2WeaponColor = Color3.fromRGB(217, 85, 34),
		phase2HaloSpinMult = 2.0,
	},
	["Foundry Overseer"] = {
		islandIndex = 3,
		archetype = "Sentinel",
		headgear = "VisorHelm",
		headgearVariant = "brass_crest",
		coatStyle = "AdmiralCoat",
		weaponType = "Halberd",
		weaponVariant = "boiler_axe",
		weaponScale = 1.95,
		torsoColor = Color3.fromRGB(64, 52, 46),
		limbColor = Color3.fromRGB(46, 38, 36),
		cloakColor = Color3.fromRGB(56, 34, 28),
		accentColor = Color3.fromRGB(212, 159, 62),
		eyeColor = Color3.fromRGB(217, 172, 72),
		weaponColor = Color3.fromRGB(217, 162, 58),
		phase2Accent = Color3.fromRGB(217, 112, 36),
		phase2WeaponColor = Color3.fromRGB(217, 76, 38),
		phase2HaloSpinMult = 2.0,
	},
	["Briar Matron"] = {
		islandIndex = 4,
		archetype = "Magister",
		headgear = "Halo",
		headgearVariant = "thorn_segments",
		coatStyle = "Mantle",
		weaponType = "Scepter",
		weaponVariant = "emerald_orb",
		weaponScale = 1.75,
		torsoColor = Color3.fromRGB(36, 62, 46),
		limbColor = Color3.fromRGB(26, 44, 34),
		cloakColor = Color3.fromRGB(42, 74, 52),
		accentColor = Color3.fromRGB(149, 208, 178),
		eyeColor = Color3.fromRGB(122, 208, 168),
		weaponColor = Color3.fromRGB(108, 204, 152),
		phase2Accent = PHASE2_EYE_COLOR,
		phase2WeaponColor = PHASE2_EYE_COLOR,
		phase2HaloSpinMult = 2.0,
	},
	["Grand Compass Magister"] = {
		islandIndex = 5,
		archetype = "Magister",
		headgear = "Halo",
		headgearVariant = "twin_brass",
		dualHalo = true,
		coatStyle = "Mantle",
		weaponType = "Staff",
		weaponVariant = "astrolabe_head",
		weaponScale = 1.85,
		torsoColor = Color3.fromRGB(212, 204, 184),
		limbColor = Color3.fromRGB(82, 72, 58),
		cloakColor = Color3.fromRGB(178, 162, 128),
		accentColor = Color3.fromRGB(201, 162, 39),
		eyeColor = Color3.fromRGB(217, 194, 82),
		weaponColor = Color3.fromRGB(214, 182, 64),
		phase2Accent = PHASE2_EYE_COLOR,
		phase2WeaponColor = Color3.fromRGB(217, 86, 56),
		phase2HaloSpinMult = 2.5,
	},
	["Gilded Raider Baron"] = {
		islandIndex = 6,
		archetype = "Monarch",
		headgear = "Tricorne",
		headgearVariant = "gold_band",
		coatStyle = "AdmiralCoat",
		weaponType = "TwinBlade",
		weaponVariant = "gilded_cutlass",
		weaponScale = 1.80,
		torsoColor = Color3.fromRGB(48, 36, 32),
		limbColor = Color3.fromRGB(38, 30, 28),
		cloakColor = Color3.fromRGB(116, 28, 36),
		accentColor = Color3.fromRGB(214, 186, 48),
		eyeColor = Color3.fromRGB(217, 190, 72),
		weaponColor = Color3.fromRGB(217, 184, 48),
		phase2Accent = Color3.fromRGB(217, 92, 48),
		phase2WeaponColor = Color3.fromRGB(217, 82, 42),
		phase2HaloSpinMult = 2.0,
	},
	["Desert Mirage Queen"] = {
		islandIndex = 7,
		archetype = "Duelist",
		headgear = "Crown",
		headgearVariant = "desert_spikes",
		coatStyle = "SplitCape",
		weaponType = "TwinBlade",
		weaponVariant = "curved_saber",
		weaponScale = 1.85,
		torsoColor = Color3.fromRGB(118, 82, 54),
		limbColor = Color3.fromRGB(84, 58, 42),
		cloakColor = Color3.fromRGB(186, 128, 72),
		accentColor = Color3.fromRGB(216, 154, 92),
		eyeColor = Color3.fromRGB(217, 182, 112),
		weaponColor = Color3.fromRGB(217, 166, 86),
		phase2Accent = PHASE2_EYE_COLOR,
		phase2WeaponColor = Color3.fromRGB(217, 108, 68),
		phase2HaloSpinMult = 2.0,
	},
	["High Bastion Paladin"] = {
		islandIndex = 8,
		archetype = "Sentinel",
		headgear = "VisorHelm",
		headgearVariant = "tall_plume",
		coatStyle = "AdmiralCoat",
		weaponType = "Greatsword",
		weaponVariant = "balance_guard",
		weaponScale = 2.00,
		torsoColor = Color3.fromRGB(92, 98, 114),
		limbColor = Color3.fromRGB(58, 64, 78),
		cloakColor = Color3.fromRGB(64, 72, 98),
		accentColor = Color3.fromRGB(216, 168, 32),
		eyeColor = Color3.fromRGB(217, 186, 68),
		weaponColor = Color3.fromRGB(214, 178, 56),
		phase2Accent = PHASE2_EYE_COLOR,
		phase2WeaponColor = PHASE2_EYE_COLOR,
		phase2HaloSpinMult = 2.0,
	},
	["Iron-Rose Knight"] = {
		islandIndex = 9,
		archetype = "Colossus",
		headgear = "Hood",
		headgearVariant = "spiked_iron",
		coatStyle = "Trenchcoat",
		weaponType = "Halberd",
		weaponVariant = "rose_hook",
		weaponScale = 2.10,
		torsoColor = Color3.fromRGB(52, 34, 40),
		limbColor = Color3.fromRGB(36, 26, 30),
		cloakColor = Color3.fromRGB(78, 22, 32),
		accentColor = Color3.fromRGB(212, 56, 59),
		eyeColor = Color3.fromRGB(217, 76, 86),
		weaponColor = Color3.fromRGB(212, 48, 64),
		phase2Accent = Color3.fromRGB(217, 48, 72),
		phase2WeaponColor = Color3.fromRGB(217, 48, 72),
		phase2HaloSpinMult = 2.0,
	},
	["Silver Conductor"] = {
		islandIndex = 10,
		archetype = "Duelist",
		headgear = "Tricorne",
		headgearVariant = "silver_band",
		coatStyle = "SplitCape",
		weaponType = "Scepter",
		weaponVariant = "baton_lance",
		weaponScale = 1.80,
		torsoColor = Color3.fromRGB(68, 36, 48),
		limbColor = Color3.fromRGB(48, 46, 58),
		cloakColor = Color3.fromRGB(82, 30, 44),
		accentColor = Color3.fromRGB(204, 208, 214),
		eyeColor = Color3.fromRGB(198, 208, 216),
		weaponColor = Color3.fromRGB(206, 212, 217),
		phase2Accent = Color3.fromRGB(217, 92, 118),
		phase2WeaponColor = Color3.fromRGB(214, 216, 217),
		phase2HaloSpinMult = 2.2,
	},
	["Star Chart Sage"] = {
		islandIndex = 11,
		archetype = "Magister",
		headgear = "ConicalHat",
		headgearVariant = "star_rim",
		extraHalo = true,
		coatStyle = "Mantle",
		weaponType = "Staff",
		weaponVariant = "star_orb",
		weaponScale = 1.90,
		torsoColor = Color3.fromRGB(36, 48, 72),
		limbColor = Color3.fromRGB(28, 36, 54),
		cloakColor = Color3.fromRGB(32, 42, 76),
		accentColor = Color3.fromRGB(76, 182, 214),
		eyeColor = Color3.fromRGB(112, 198, 217),
		weaponColor = Color3.fromRGB(88, 192, 216),
		phase2Accent = Color3.fromRGB(198, 92, 217),
		phase2WeaponColor = Color3.fromRGB(204, 112, 217),
		phase2HaloSpinMult = 2.4,
	},
	["Storm Cathedral Prelate"] = {
		islandIndex = 12,
		archetype = "Sentinel",
		headgear = "Crown",
		headgearVariant = "lightning_spikes",
		coatStyle = "AdmiralCoat",
		weaponType = "Halberd",
		weaponVariant = "storm_trident",
		weaponScale = 2.05,
		torsoColor = Color3.fromRGB(36, 50, 78),
		limbColor = Color3.fromRGB(28, 38, 60),
		cloakColor = Color3.fromRGB(22, 42, 76),
		accentColor = Color3.fromRGB(32, 148, 204),
		eyeColor = Color3.fromRGB(108, 186, 216),
		weaponColor = Color3.fromRGB(72, 168, 214),
		phase2Accent = PHASE2_EYE_COLOR,
		phase2WeaponColor = Color3.fromRGB(217, 68, 86),
		phase2HaloSpinMult = 2.2,
	},
	["Iron War Marshal"] = {
		islandIndex = 13,
		archetype = "Colossus",
		headgear = "VisorHelm",
		headgearVariant = "horned_crest",
		coatStyle = "AdmiralCoat",
		weaponType = "Greatsword",
		weaponVariant = "caldera_slab",
		weaponScale = 2.20,
		torsoColor = Color3.fromRGB(48, 34, 34),
		limbColor = Color3.fromRGB(38, 28, 28),
		cloakColor = Color3.fromRGB(92, 22, 26),
		accentColor = Color3.fromRGB(204, 32, 44),
		eyeColor = Color3.fromRGB(217, 88, 36),
		weaponColor = Color3.fromRGB(217, 92, 32),
		phase2Accent = Color3.fromRGB(217, 72, 24),
		phase2WeaponColor = Color3.fromRGB(217, 108, 28),
		phase2HaloSpinMult = 2.2,
	},
	["Glacier Architect"] = {
		islandIndex = 14,
		archetype = "Magister",
		headgear = "Halo",
		headgearVariant = "prism_ice",
		coatStyle = "Mantle",
		weaponType = "Scepter",
		weaponVariant = "frost_crystal",
		weaponScale = 1.80,
		torsoColor = Color3.fromRGB(142, 178, 212),
		limbColor = Color3.fromRGB(92, 118, 152),
		cloakColor = Color3.fromRGB(122, 154, 198),
		accentColor = Color3.fromRGB(192, 176, 208),
		eyeColor = Color3.fromRGB(162, 204, 217),
		weaponColor = Color3.fromRGB(168, 202, 217),
		phase2Accent = Color3.fromRGB(217, 112, 142),
		phase2WeaponColor = Color3.fromRGB(217, 148, 178),
		phase2HaloSpinMult = 2.4,
	},
	["Red Moon Sovereign"] = {
		islandIndex = 15,
		archetype = "Monarch",
		headgear = "Crown",
		headgearVariant = "crescent_spikes",
		coatStyle = "SplitCape",
		weaponType = "Katana",
		weaponVariant = "blood_odachi",
		weaponScale = 2.00,
		torsoColor = Color3.fromRGB(58, 24, 34),
		limbColor = Color3.fromRGB(40, 18, 26),
		cloakColor = Color3.fromRGB(122, 18, 40),
		accentColor = Color3.fromRGB(214, 32, 84),
		eyeColor = Color3.fromRGB(217, 48, 102),
		weaponColor = Color3.fromRGB(217, 38, 92),
		phase2Accent = PHASE2_EYE_COLOR,
		phase2WeaponColor = Color3.fromRGB(217, 36, 68),
		phase2OutlineColor = Color3.fromRGB(217, 38, 72),
		phase2HaloSpinMult = 2.2,
	},
	["Rift Planeswalker"] = {
		islandIndex = 16,
		archetype = "Duelist",
		headgear = "Hood",
		headgearVariant = "rift_visor",
		coatStyle = "SplitCape",
		weaponType = "TwinBlade",
		weaponVariant = "rift_blades",
		weaponScale = 1.90,
		torsoColor = Color3.fromRGB(42, 34, 68),
		limbColor = Color3.fromRGB(30, 24, 52),
		cloakColor = Color3.fromRGB(54, 42, 86),
		accentColor = Color3.fromRGB(32, 206, 184),
		eyeColor = Color3.fromRGB(64, 214, 194),
		weaponColor = Color3.fromRGB(38, 208, 188),
		phase2Accent = Color3.fromRGB(48, 214, 198),
		phase2WeaponColor = Color3.fromRGB(112, 217, 206),
		phase2HaloSpinMult = 2.4,
	},
	["Iron Lock Warden"] = {
		islandIndex = 17,
		archetype = "Colossus",
		headgear = "Tricorne",
		headgearVariant = "iron_warden",
		coatStyle = "Trenchcoat",
		weaponType = "Halberd",
		weaponVariant = "executioner_glaive",
		weaponScale = 2.10,
		torsoColor = Color3.fromRGB(38, 42, 52),
		limbColor = Color3.fromRGB(28, 30, 38),
		cloakColor = Color3.fromRGB(32, 36, 48),
		accentColor = Color3.fromRGB(36, 202, 178),
		eyeColor = Color3.fromRGB(72, 208, 186),
		weaponColor = Color3.fromRGB(42, 198, 178),
		phase2Accent = PHASE2_EYE_COLOR,
		phase2WeaponColor = PHASE2_EYE_COLOR,
		phase2HaloSpinMult = 2.0,
	},
	["Silver-Dusk Sky Colossus"] = {
		islandIndex = 18,
		archetype = "Colossus",
		headgear = "Crown",
		headgearVariant = "heavy_forged",
		coatStyle = "AdmiralCoat",
		weaponType = "Greatsword",
		weaponVariant = "twin_fuller_slab",
		weaponScale = 2.20,
		torsoColor = Color3.fromRGB(72, 68, 78),
		limbColor = Color3.fromRGB(54, 52, 60),
		cloakColor = Color3.fromRGB(112, 54, 24),
		accentColor = Color3.fromRGB(214, 127, 32),
		eyeColor = Color3.fromRGB(217, 162, 48),
		weaponColor = Color3.fromRGB(217, 148, 32),
		phase2Accent = Color3.fromRGB(217, 92, 36),
		phase2WeaponColor = Color3.fromRGB(217, 172, 48),
		phase2HaloSpinMult = 2.2,
	},
	["Shadow Monarch"] = {
		islandIndex = 19,
		archetype = "Monarch",
		headgear = "VisorHelm",
		headgearVariant = "umbral_crown",
		extraHalo = true,
		coatStyle = "Mantle",
		weaponType = "Greatsword",
		weaponVariant = "void_claymore",
		weaponScale = 2.15,
		torsoColor = Color3.fromRGB(24, 18, 38),
		limbColor = Color3.fromRGB(18, 14, 30),
		cloakColor = Color3.fromRGB(34, 20, 56),
		accentColor = Color3.fromRGB(196, 152, 217),
		eyeColor = Color3.fromRGB(196, 152, 217),
		weaponColor = Color3.fromRGB(178, 112, 217),
		phase2Accent = Color3.fromRGB(196, 152, 217),
		phase2WeaponColor = Color3.fromRGB(192, 128, 217),
		phase2OutlineColor = Color3.fromRGB(196, 152, 217),
		phase2HaloSpinMult = 2.5,
	},
	["Starlight Throne Magistrate"] = {
		islandIndex = 20,
		archetype = "Monarch",
		headgear = "Crown",
		headgearVariant = "star_magistrate",
		dualHalo = true,
		coatStyle = "AdmiralCoat",
		weaponType = "Scepter",
		weaponVariant = "clockwork_star",
		weaponScale = 2.10,
		torsoColor = Color3.fromRGB(64, 52, 86),
		limbColor = Color3.fromRGB(46, 38, 66),
		cloakColor = Color3.fromRGB(48, 32, 74),
		accentColor = Color3.fromRGB(217, 162, 32),
		eyeColor = Color3.fromRGB(217, 188, 72),
		weaponColor = Color3.fromRGB(217, 174, 48),
		phase2Accent = Color3.fromRGB(217, 112, 48),
		phase2WeaponColor = Color3.fromRGB(217, 186, 64),
		phase2OutlineColor = Color3.fromRGB(217, 162, 32),
		phase2HaloSpinMult = 3.0,
	},
}

local BOSS_OVERRIDE_BY_INDEX: { [number]: BossIdentityOverride } = {}
for _, def in pairs(BOSS_IDENTITY_OVERRIDES) do
	BOSS_OVERRIDE_BY_INDEX[def.islandIndex] = def
end
NpcRigBuilder.BOSS_IDENTITY_OVERRIDES = BOSS_IDENTITY_OVERRIDES
NpcRigBuilder.BOSS_OVERRIDE_BY_INDEX = BOSS_OVERRIDE_BY_INDEX

local function makePart(name: string, size: Vector3, color: Color3, material: Enum.Material, parent: Instance): Part
	local p = Instance.new("Part")
	p.Name, p.Size, p.Color, p.Material = name, size, color, material
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.CanCollide, p.Massless = false, true
	p.Parent = parent
	return p
end

local function makeWedge(name: string, size: Vector3, color: Color3, material: Enum.Material, parent: Instance): WedgePart
	local p = Instance.new("WedgePart")
	p.Name, p.Size, p.Color, p.Material = name, size, color, material
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.CanCollide, p.Massless = false, true
	p.Parent = parent
	return p
end

local function weld(a: BasePart, b: BasePart, offset: CFrame)
	b.CFrame = a.CFrame * offset
	local w = Instance.new("WeldConstraint")
	w.Part0, w.Part1, w.Parent = a, b, b
end

local function makeMotor6D(name: string, part0: BasePart, part1: BasePart, c0: CFrame, c1: CFrame?, parentOverride: Instance?): Motor6D
	local resolvedC1 = c1 or CFrame.new()
	part1.CFrame = part0.CFrame * c0 * resolvedC1:Inverse()
	local m = Instance.new("Motor6D")
	m.Name, m.Part0, m.Part1, m.C0, m.C1 = name, part0, part1, c0, resolvedC1
	m:SetAttribute("BaseC0", c0)
	m.Parent = parentOverride or part1
	return m
end

local function recordBaseVisuals(part: BasePart)
	if part:GetAttribute("BaseColor") == nil then part:SetAttribute("BaseColor", part.Color) end
	if part:GetAttribute("BaseSize") == nil then part:SetAttribute("BaseSize", part.Size) end
	if part:GetAttribute("BaseTransparency") == nil then part:SetAttribute("BaseTransparency", part.Transparency) end
end

local function pickArchetype(cfg: NpcSkinConfig): BossArchetype
	if cfg.archetype then return cfg.archetype end
	local hash = 0
	for i = 1, #cfg.name do
		hash += string.byte(cfg.name, i) * (i % 7 + 1)
	end
	return ARCHETYPE_CYCLE[(hash % #ARCHETYPE_CYCLE) + 1]
end

-- Dirty-slot gear swap: rebuilds ONLY invalidated slots (zero redundant Instance churn)
function NpcRigBuilder.applyDirtyGearSwaps(model: Model, spec: { [string]: any }): number
	local dirty = NpcRigAccessories.consumeDirtySlots(model)
	if #dirty == 0 then return 0 end
	local s = (model:GetAttribute("RigScale") :: number?) or 1.0
	local torso = model:FindFirstChild("Torso") :: BasePart?
	local head = model:FindFirstChild("Head") :: BasePart?
	local lArm = model:FindFirstChild("Left Arm") :: BasePart?
	local rArm = model:FindFirstChild("Right Arm") :: BasePart?
	local accent = PbrPalette.clampAlbedo(spec.accentColor or (model:GetAttribute("BaseAccentColor") :: Color3?) or Color3.fromRGB(201, 162, 39), true)
	local armor = PbrPalette.clampAlbedo(spec.torsoColor or Color3.fromRGB(64, 68, 78), true)
	local cloak = PbrPalette.clampAlbedo(spec.cloakColor or armor, false)
	local eye = PbrPalette.clampAlbedo(spec.eyeColor or (model:GetAttribute("BaseEyeColor") :: Color3?) or Color3.fromRGB(214, 168, 72), false)
	local weaponCol = PbrPalette.clampAlbedo(spec.weaponColor or accent, true)

	for _, slot in ipairs(dirty) do
		NpcRigAccessories.clearSlot(model, slot)
		if slot == "Pauldrons" and lArm and rArm then
			NpcRigAccessories.buildBeveledPauldron(model, lArm, "L", -1, s, armor, accent)
			NpcRigAccessories.buildBeveledPauldron(model, rArm, "R", 1, s, armor, accent)
		elseif slot == "Coat" and torso then
			NpcRigAccessories.buildCoatStrips(model, torso, s, cloak, accent, (spec.coatStyle or "AdmiralCoat") :: BossCoatStyle)
		elseif slot == "Headgear" and head then
			NpcRigAccessories.buildHeadgear(model, head, s, (spec.headgear or "Crown") :: BossHeadgear, spec.headgearVariant, armor, accent, eye, spec.extraHalo, spec.dualHalo)
		elseif slot == "Weapon" and rArm then
			local ws = math.clamp(tonumber(spec.weaponScale) or 1.85, 1.6, 2.2)
			NpcRigAccessories.buildBossWeaponAssembly(model, rArm, s, ws, (spec.weaponType or "Greatsword") :: BossWeaponType, spec.weaponVariant, weaponCol, "")
		end
	end
	return #dirty
end

function NpcRigBuilder.setBossPhase2Visuals(model: Model, active: boolean)
	local baseEye = (model:GetAttribute("BaseEyeColor") :: Color3?) or Color3.fromRGB(217, 112, 48)
	local baseAccent = (model:GetAttribute("BaseAccentColor") :: Color3?) or baseEye
	local phase2Accent = PbrPalette.clampAlbedo((model:GetAttribute("Phase2AccentColor") :: Color3?) or PHASE2_EYE_COLOR, true)
	local phase2Weapon = PbrPalette.clampAlbedo((model:GetAttribute("Phase2WeaponColor") :: Color3?) or PHASE2_EYE_COLOR, true)
	local phase2Outline = PbrPalette.clampAlbedo((model:GetAttribute("Phase2OutlineColor") :: Color3?) or phase2Accent, true)
	local spinMult = if active then ((model:GetAttribute("Phase2HaloSpinMult") :: number?) or 2.0) else 1.0
	local s = (model:GetAttribute("RigScale") :: number?) or 1.0

	model:SetAttribute("Phase2Active", active)
	model:SetAttribute("HaloSpinMult", spinMult)

	local targetEye = if active then PHASE2_EYE_COLOR else baseEye
	for _, name in ipairs({ "LeftEye", "RightEye", "VisorBar" }) do
		local part = model:FindFirstChild(name)
		if part and part:IsA("BasePart") then part.Color = targetEye end
	end

	local rune = model:FindFirstChild("BossGroundRune")
	if rune and rune:IsA("BasePart") then
		local baseRuneSize = rune:GetAttribute("BaseSize") :: Vector3?
		local baseRuneTrans = (rune:GetAttribute("BaseTransparency") :: number?) or 0.76
		rune.Color = if active then phase2Accent else baseAccent
		rune.Transparency = if active then math.max(0.42, baseRuneTrans - 0.24) else baseRuneTrans
		if baseRuneSize then rune.Size = if active then Vector3.new(baseRuneSize.X, baseRuneSize.Y * 1.2, baseRuneSize.Z * 1.2) else baseRuneSize end
	end

	for _, child in ipairs(model:GetChildren()) do
		if child:IsA("BasePart") then
			local n = child.Name
			if string.find(n, "^WeaponFuller") or string.find(n, "^WeaponCore") or string.find(n, "^WeaponTip") then
				local bc = (child:GetAttribute("BaseColor") :: Color3?) or child.Color
				local bs = (child:GetAttribute("BaseSize") :: Vector3?) or child.Size
				local bt = (child:GetAttribute("BaseTransparency") :: number?) or child.Transparency
				child.Color = if active then phase2Weapon else bc
				child.Transparency = if active then 0 else bt
				child.Size = if active then Vector3.new(bs.X * 1.22, bs.Y * 1.18, bs.Z) else bs
			elseif n == "PauldronL_Trim" or n == "PauldronR_Trim" or n == "ChestEmblem" or string.find(n, "^HaloSeg_") or string.find(n, "^Halo2Seg_") or string.find(n, "^CrownSpike_") then
				local bc = (child:GetAttribute("BaseColor") :: Color3?) or child.Color
				local bt = (child:GetAttribute("BaseTransparency") :: number?) or child.Transparency
				child.Color = if active then phase2Accent else bc
				child.Transparency = if active then 0 else bt
			end
		end
	end

	local torso = model:FindFirstChild("Torso")
	if torso then
		local attTop = torso:FindFirstChild("BossTrailAttTop")
		local attBot = torso:FindFirstChild("BossTrailAttBot")
		if attTop and attTop:IsA("Attachment") then attTop.Position = Vector3.new(0, (if active then 1.35 else 0.9) * s, 0.75 * s) end
		if attBot and attBot:IsA("Attachment") then attBot.Position = Vector3.new(0, (if active then -1.35 else -0.9) * s, 0.75 * s) end
		local trail = torso:FindFirstChild("BossAuraTrail")
		if trail and trail:IsA("Trail") then
			trail.Lifetime = if active then 0.78 else 0.45
			trail.LightEmission = 0
			trail.Brightness = 1.0
			trail.Color = if active then ColorSequence.new(phase2Accent, PHASE2_EYE_COLOR) else ColorSequence.new(baseAccent, baseEye)
			trail.Transparency = if active
				then NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.20), NumberSequenceKeypoint.new(1, 1.0) })
				else NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(1, 1.0) })
		end
	end

	local hl = model:FindFirstChild("SkinHighlight")
	if hl and hl:IsA("Highlight") then
		hl.OutlineColor = if active then phase2Outline else baseAccent
		hl.OutlineTransparency = if active then 0.08 else 0.2
	end
end

function NpcRigBuilder.buildRig(cfg: NpcSkinConfig): Model
	local s = cfg.scale or 1.0
	local isBoss = cfg.isBoss == true
	local override = if isBoss then (BOSS_IDENTITY_OVERRIDES[cfg.name] or (if cfg.islandIndex then BOSS_OVERRIDE_BY_INDEX[cfg.islandIndex] else nil)) else nil

	local torsoColor = PbrPalette.clampAlbedo(if override and override.torsoColor then override.torsoColor else cfg.torsoColor, isBoss)
	local limbColor = PbrPalette.clampAlbedo(if override and override.limbColor then override.limbColor else cfg.limbColor, false)
	local accentColor = PbrPalette.clampAlbedo(if override and override.accentColor then override.accentColor else cfg.accentColor, true)
	local eyeColor = PbrPalette.clampAlbedo(if override and override.eyeColor then override.eyeColor else cfg.eyeColor, false)
	local cloakColor = PbrPalette.clampAlbedo(if override and override.cloakColor then override.cloakColor else (cfg.cloakColor or torsoColor), false)
	local weaponColor = PbrPalette.clampAlbedo(if override and override.weaponColor then override.weaponColor else (cfg.weaponColor or accentColor), true)

	local model = Instance.new("Model")
	model.Name = cfg.name
	model:SetAttribute("RigScale", s)
	model:SetAttribute("BaseEyeColor", eyeColor)
	model:SetAttribute("BaseAccentColor", accentColor)
	model:SetAttribute("Phase2Active", false)
	model:SetAttribute("HaloSpinMult", 1.0)
	if override then
		model:SetAttribute("IslandIndex", override.islandIndex)
		if override.phase2Accent then model:SetAttribute("Phase2AccentColor", override.phase2Accent) end
		if override.phase2WeaponColor then model:SetAttribute("Phase2WeaponColor", override.phase2WeaponColor) end
		if override.phase2OutlineColor then model:SetAttribute("Phase2OutlineColor", override.phase2OutlineColor) end
		if override.phase2HaloSpinMult then model:SetAttribute("Phase2HaloSpinMult", override.phase2HaloSpinMult) end
	end

	local safePos = if cfg.position then cfg.position else Vector3.zero
	local groundOffset = if cfg.groundOffset ~= nil then cfg.groundOffset else (3 * s)
	local root = makePart("HumanoidRootPart", Vector3.new(2 * s, 2 * s, 1 * s), torsoColor, Enum.Material.SmoothPlastic, model)
	root.Transparency, root.CanCollide, root.Massless = 1, true, false
	root.Anchored = if cfg.anchored ~= nil then cfg.anchored else false
	root.CFrame = CFrame.new(safePos + Vector3.new(0, groundOffset, 0))

	local torso = makePart("Torso", Vector3.new(2 * s, 2 * s, 1 * s), torsoColor, Enum.Material.Slate, model)
	PbrPalette.applySurface(torso, if isBoss then "TarosForgedSteel" else "TarosWeatheredSlate", torsoColor)
	local head = makePart("Head", Vector3.new(1.25 * s, 1.25 * s, 1.25 * s), PbrPalette.clampAlbedo(cfg.skinColor, false), Enum.Material.SmoothPlastic, model)
	local leftArm = makePart("Left Arm", Vector3.new(1 * s, 2 * s, 1 * s), limbColor, Enum.Material.Fabric, model)
	local rightArm = makePart("Right Arm", Vector3.new(1 * s, 2 * s, 1 * s), limbColor, Enum.Material.Fabric, model)
	PbrPalette.applySurface(leftArm, "TarosSailCanvas", limbColor)
	PbrPalette.applySurface(rightArm, "TarosSailCanvas", limbColor)
	local leatherBoots = Color3.fromRGB(48, 36, 30)
	local leftLeg = makePart("Left Leg", Vector3.new(1 * s, 2 * s, 1 * s), leatherBoots, Enum.Material.Fabric, model)
	local rightLeg = makePart("Right Leg", Vector3.new(1 * s, 2 * s, 1 * s), leatherBoots, Enum.Material.Fabric, model)
	PbrPalette.applySurface(leftLeg, "TarosLeatherWrap", leatherBoots)
	PbrPalette.applySurface(rightLeg, "TarosLeatherWrap", leatherBoots)

	local headMesh = Instance.new("SpecialMesh")
	headMesh.MeshType = Enum.MeshType.Head
	headMesh.Scale = Vector3.new(1.18, 1.18, 1.18)
	headMesh.Parent = head

	makeMotor6D("RootJoint", root, torso, CFrame.new(0, 0, 0), CFrame.new(), root)
	makeMotor6D("Neck", torso, head, CFrame.new(0, 1.0 * s, 0), CFrame.new(0, -0.62 * s, 0), torso)
	makeMotor6D("LeftShoulder", torso, leftArm, CFrame.new(-1.52 * s, 0.5 * s, 0), CFrame.new(0, 0.5 * s, 0), torso)
	makeMotor6D("RightShoulder", torso, rightArm, CFrame.new(1.52 * s, 0.5 * s, 0), CFrame.new(0, 0.5 * s, 0), torso)
	makeMotor6D("LeftHip", torso, leftLeg, CFrame.new(-0.52 * s, -1.0 * s, 0), CFrame.new(0, 1.0 * s, 0), torso)
	makeMotor6D("RightHip", torso, rightLeg, CFrame.new(0.52 * s, -1.0 * s, 0), CFrame.new(0, 1.0 * s, 0), torso)

	local eyeW, eyeH = if isBoss then 0.28 * s else 0.20 * s, if isBoss then 0.11 * s else 0.16 * s
	local leftEye = makePart("LeftEye", Vector3.new(eyeW, eyeH, 0.08 * s), eyeColor, Enum.Material.SmoothPlastic, model)
	local rightEye = makePart("RightEye", Vector3.new(eyeW, eyeH, 0.08 * s), eyeColor, Enum.Material.SmoothPlastic, model)
	leftEye.Reflectance, rightEye.Reflectance = 0.08, 0.08
	recordBaseVisuals(leftEye)
	recordBaseVisuals(rightEye)
	weld(head, leftEye, CFrame.new(-0.26 * s, 0.13 * s, -0.63 * s) * CFrame.Angles(0, 0, math.rad(if isBoss then -10 else 0)))
	weld(head, rightEye, CFrame.new(0.26 * s, 0.13 * s, -0.63 * s) * CFrame.Angles(0, 0, math.rad(if isBoss then 10 else 0)))

	local chestEmblem = makePart("ChestEmblem", Vector3.new(0.9 * s, 0.9 * s, 0.15 * s), accentColor, Enum.Material.Metal, model)
	PbrPalette.applySurface(chestEmblem, "TarosBrushedBrass", accentColor)
	recordBaseVisuals(chestEmblem)
	weld(torso, chestEmblem, CFrame.new(0, 0.2 * s, -0.52 * s))
	local belt = makePart("Belt", Vector3.new(2.14 * s, 0.34 * s, 1.14 * s), leatherBoots, Enum.Material.Fabric, model)
	PbrPalette.applySurface(belt, "TarosLeatherWrap", leatherBoots)
	weld(torso, belt, CFrame.new(0, -0.82 * s, 0))
	local buckle = makePart("BeltBuckle", Vector3.new(0.52 * s, 0.36 * s, 0.16 * s), accentColor, Enum.Material.Metal, model)
	PbrPalette.applySurface(buckle, "TarosBrushedBrass", accentColor)
	weld(belt, buckle, CFrame.new(0, 0, -0.56 * s))

	if isBoss then
		local arch = if override then override.archetype else pickArchetype(cfg)
		local preset = ARCHETYPE_PRESETS[arch]
		local weaponType = if override then override.weaponType else (cfg.bossWeaponType or preset.weapon)
		local headgear = if override then override.headgear else (cfg.headgear or preset.headgear)
		local coatStyle = if override then override.coatStyle else (cfg.coatStyle or preset.coat)
		local ws = math.clamp(if override then override.weaponScale else (cfg.bossWeaponScale or preset.weaponScale), 1.6, 2.2)
		model:SetAttribute("BossArchetype", arch)
		model:SetAttribute("BossWeaponType", weaponType)
		model:SetAttribute("BossHeadgear", headgear)
		model:SetAttribute("BossCoatStyle", coatStyle)

		local gorget = makePart("Gorget", Vector3.new(1.92 * s, 0.34 * s, 1.24 * s), torsoColor, Enum.Material.Metal, model)
		PbrPalette.applySurface(gorget, "TarosForgedSteel", torsoColor)
		weld(torso, gorget, CFrame.new(0, 0.95 * s, 0))
		local tassetL = makeWedge("TassetL", Vector3.new(0.88 * s, 0.78 * s, 0.24 * s), torsoColor, Enum.Material.Metal, model)
		local tassetR = makeWedge("TassetR", Vector3.new(0.88 * s, 0.78 * s, 0.24 * s), torsoColor, Enum.Material.Metal, model)
		PbrPalette.applySurface(tassetL, "TarosForgedSteel", torsoColor)
		PbrPalette.applySurface(tassetR, "TarosForgedSteel", torsoColor)
		weld(torso, tassetL, CFrame.new(-0.72 * s, -1.25 * s, -0.44 * s) * CFrame.Angles(math.rad(-12), 0, math.rad(12)))
		weld(torso, tassetR, CFrame.new(0.72 * s, -1.25 * s, -0.44 * s) * CFrame.Angles(math.rad(-12), 0, math.rad(-12)))

		NpcRigAccessories.buildBeveledPauldron(model, leftArm, "L", -1, s, torsoColor, accentColor)
		NpcRigAccessories.buildBeveledPauldron(model, rightArm, "R", 1, s, torsoColor, accentColor)
		NpcRigAccessories.buildCoatStrips(model, torso, s, cloakColor, accentColor, coatStyle)
		NpcRigAccessories.buildHeadgear(
			model,
			head,
			s,
			headgear,
			if override then override.headgearVariant else nil,
			torsoColor,
			accentColor,
			eyeColor,
			if override then override.extraHalo else false,
			if override then override.dualHalo else false
		)

		local wVariant = if override then override.weaponVariant else nil
		NpcRigAccessories.buildBossWeaponAssembly(model, rightArm, s, ws, weaponType, wVariant, weaponColor, "")
		if weaponType == "TwinBlade" then NpcRigAccessories.buildBossWeaponAssembly(model, leftArm, s, ws * 0.92, "Katana", wVariant, weaponColor, "L") end

		local attTop = Instance.new("Attachment")
		attTop.Name = "BossTrailAttTop"
		attTop.Position = Vector3.new(0, 0.9 * s, 0.75 * s)
		attTop.Parent = torso
		local attBot = Instance.new("Attachment")
		attBot.Name = "BossTrailAttBot"
		attBot.Position = Vector3.new(0, -0.9 * s, 0.75 * s)
		attBot.Parent = torso
		local trail = Instance.new("Trail")
		trail.Name = "BossAuraTrail"
		trail.Attachment0 = attTop
		trail.Attachment1 = attBot
		trail.Lifetime = 0.45
		trail.LightEmission = 0
		trail.Brightness = 1.0
		trail.Color = ColorSequence.new(accentColor, eyeColor)
		trail.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(1, 1.0) })
		trail.Parent = torso

		local rune = makePart("BossGroundRune", Vector3.new(0.12, 7.6 * s, 7.6 * s), PbrPalette.clampAlbedo(accentColor, false), Enum.Material.SmoothPlastic, model)
		rune.Shape = Enum.PartType.Cylinder
		rune.Transparency = 0.68
		rune.CastShadow = false
		recordBaseVisuals(rune)
		weld(root, rune, CFrame.new(0, -2.92 * s, 0) * CFrame.Angles(0, 0, math.rad(90)))
	else
		local pauldronL = makePart("PauldronL", Vector3.new(1.22 * s, 0.65 * s, 1.22 * s), accentColor, Enum.Material.Metal, model)
		local pauldronR = makePart("PauldronR", Vector3.new(1.22 * s, 0.65 * s, 1.22 * s), accentColor, Enum.Material.Metal, model)
		PbrPalette.applySurface(pauldronL, "TarosBrushedBrass", accentColor)
		PbrPalette.applySurface(pauldronR, "TarosBrushedBrass", accentColor)
		weld(leftArm, pauldronL, CFrame.new(0, 0.78 * s, 0))
		weld(rightArm, pauldronR, CFrame.new(0, 0.78 * s, 0))
		if cfg.cloakColor then
			local cloak = makePart("Cloak", Vector3.new(2.15 * s, 2.8 * s, 0.2 * s), cloakColor, Enum.Material.Fabric, model)
			PbrPalette.applySurface(cloak, "TarosSailCanvas", cloakColor)
			weld(torso, cloak, CFrame.new(0, -0.45 * s, 0.62 * s) * CFrame.Angles(math.rad(8), 0, 0))
		end
		if cfg.hasCrown then
			local crown = makePart("Crown", Vector3.new(1.55 * s, 0.45 * s, 1.55 * s), accentColor, Enum.Material.Metal, model)
			PbrPalette.applySurface(crown, "TarosBrushedBrass", accentColor)
			weld(head, crown, CFrame.new(0, 0.78 * s, 0))
		end
		if cfg.weaponColor then
			local blade = makePart("NpcWeapon", Vector3.new(0.24 * s, 0.42 * s, 3.8 * s), weaponColor, Enum.Material.Metal, model)
			PbrPalette.applySurface(blade, "TarosForgedSteel", weaponColor)
			weld(rightArm, blade, CFrame.new(0, -0.95 * s, -1.85 * s))
		end
	end

	local hl = Instance.new("Highlight")
	hl.Name = "SkinHighlight"
	hl.FillTransparency = 0.92
	hl.OutlineTransparency = if isBoss then 0.2 else 0.35
	hl.OutlineColor = accentColor
	hl.FillColor = torsoColor
	hl.Parent = model

	local hum = Instance.new("Humanoid")
	hum.MaxHealth = cfg.maxHp or 100
	hum.Health = hum.MaxHealth
	hum.WalkSpeed = cfg.walkSpeed or 14
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	hum.Parent = model

	local bb = Instance.new("BillboardGui")
	bb.Name = "Nameplate"
	bb.Size = UDim2.fromOffset(if isBoss then 260 else 220, if isBoss then 54 else 48)
	bb.StudsOffset = Vector3.new(0, 1.8 * s + (if isBoss then 1.6 else 1.2), 0)
	bb.AlwaysOnTop = true
	bb.MaxDistance = if isBoss then 140 else 85
	bb.Brightness = 1.0
	bb.LightInfluence = 0.30
	bb.Adornee = head
	bb.Parent = head

	local plateBg = Instance.new("Frame")
	plateBg.Name = "PlateBg"
	plateBg.Size = UDim2.fromScale(1, 1)
	plateBg.BackgroundColor3 = Color3.fromRGB(16, 18, 26)
	plateBg.BackgroundTransparency = 0.35
	plateBg.BorderSizePixel = 0
	plateBg.Parent = bb
	local plateCorner = Instance.new("UICorner")
	plateCorner.CornerRadius = UDim.new(0, 8)
	plateCorner.Parent = plateBg
	local platePad = Instance.new("UIPadding")
	platePad.PaddingLeft = UDim.new(0, 8)
	platePad.PaddingRight = UDim.new(0, 8)
	platePad.PaddingTop = UDim.new(0, 3)
	platePad.PaddingBottom = UDim.new(0, 3)
	platePad.Parent = plateBg
	local plateStroke = Instance.new("UIStroke")
	plateStroke.Color = accentColor
	plateStroke.Thickness = if isBoss then 1.5 else 1
	plateStroke.Transparency = 0.2
	plateStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	plateStroke.Parent = plateBg

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Name = "TitleLabel"
	titleLbl.Size = UDim2.new(1, 0, 0.45, 0)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Text = cfg.title
	titleLbl.TextColor3 = accentColor
	titleLbl.TextStrokeTransparency = 1
	titleLbl.Font = Enum.Font.GothamBold
	titleLbl.TextScaled = true
	titleLbl.Parent = plateBg
	local nameLbl = Instance.new("TextLabel")
	nameLbl.Name = "NameLabel"
	nameLbl.Position = UDim2.new(0, 0, 0.45, 0)
	nameLbl.Size = UDim2.new(1, 0, 0.55, 0)
	nameLbl.BackgroundTransparency = 1
	nameLbl.Text = cfg.name
	nameLbl.TextColor3 = if isBoss then Color3.fromRGB(217, 178, 82) else Color3.fromRGB(214, 214, 217)
	nameLbl.TextStrokeTransparency = 1
	nameLbl.Font = Enum.Font.GothamBlack
	nameLbl.TextScaled = true
	nameLbl.Parent = plateBg

	model.PrimaryPart = root
	CollectionService:AddTag(model, "AnimatedNpcRig")
	return model
end

-- Safe Dialogue "Talk" ProximityPrompt hook helper (zero circular requires)
function NpcRigBuilder.attachDialoguePrompt(npcModel: Model, dialogueId: string, displayName: string?, onTriggered: ((player: Player, npcModel: Model, dialogueId: string) -> ())?): ProximityPrompt?
	local anchor = (npcModel:FindFirstChild("HumanoidRootPart") or npcModel:FindFirstChild("Torso") or npcModel.PrimaryPart) :: BasePart?
	if not anchor then return nil end

	local existing = anchor:FindFirstChild("DialogueTalkPrompt")
	if existing and existing:IsA("ProximityPrompt") then existing:Destroy() end

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "DialogueTalkPrompt"
	prompt.ActionText = "Talk"
	prompt.ObjectText = displayName or npcModel.Name
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt:SetAttribute("DialogueId", dialogueId)
	prompt.Parent = anchor

	npcModel:SetAttribute("DialogueId", dialogueId)
	if onTriggered then prompt.Triggered:Connect(function(player: Player) onTriggered(player, npcModel, dialogueId) end) end
	return prompt
end

return NpcRigBuilder
