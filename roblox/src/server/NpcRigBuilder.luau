--!strict
-- Builds Roblox-native R6-style Humanoid NPC / Enemy / Boss rigs with custom Legends of the Taros skins.
-- Boss rigs (isBoss == true) use per-island identity overrides across all 20 iconic First Sea bosses:
-- layered metallic armor, Motor6D-articulated 3-strip coats/capes, distinct headgear & halos,
-- oversized multi-part weapons (1.6x-2.2x) on Motor6D grip hilts, glowing eye visors (Phase 2 #FF2838 shift),
-- aura Trail ribbons, and a ground rune ring. Strictly 100% humanoid; ZERO Rock/Mud materials on BaseParts.

export type BossArchetype = "Sentinel" | "Duelist" | "Magister" | "Colossus" | "Monarch"
export type BossWeaponType = "Greatsword" | "Katana" | "Halberd" | "TwinBlade" | "Staff" | "Scepter"
export type BossHeadgear = "Crown" | "Halo" | "VisorHelm" | "Tricorne" | "ConicalHat" | "Hood"
export type BossCoatStyle = "AdmiralCoat" | "Mantle" | "SplitCape" | "Trenchcoat"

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

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local PbrPalette = require(Shared:WaitForChild("PbrPalette"))

local NpcRigBuilder = {}

local PHASE2_EYE_COLOR = Color3.fromRGB(217, 42, 56) -- calibrated #D92A38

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
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = material
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CanCollide = false
	p.Massless = true
	p.Parent = parent
	return p
end

local function makeWedge(name: string, size: Vector3, color: Color3, material: Enum.Material, parent: Instance): WedgePart
	local p = Instance.new("WedgePart")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = material
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CanCollide = false
	p.Massless = true
	p.Parent = parent
	return p
end

local function weld(a: BasePart, b: BasePart, offset: CFrame)
	b.CFrame = a.CFrame * offset
	local w = Instance.new("WeldConstraint")
	w.Part0 = a
	w.Part1 = b
	w.Parent = b
end

local function makeMotor6D(name: string, part0: BasePart, part1: BasePart, c0: CFrame, c1: CFrame?, parentOverride: Instance?): Motor6D
	local resolvedC1 = c1 or CFrame.new()
	part1.CFrame = part0.CFrame * c0 * resolvedC1:Inverse()
	local m = Instance.new("Motor6D")
	m.Name = name
	m.Part0 = part0
	m.Part1 = part1
	m.C0 = c0
	m.C1 = resolvedC1
	m:SetAttribute("BaseC0", c0)
	m.Parent = parentOverride or part1
	return m
end

local function recordBaseVisuals(part: BasePart)
	if part:GetAttribute("BaseColor") == nil then
		part:SetAttribute("BaseColor", part.Color)
	end
	if part:GetAttribute("BaseSize") == nil then
		part:SetAttribute("BaseSize", part.Size)
	end
	if part:GetAttribute("BaseTransparency") == nil then
		part:SetAttribute("BaseTransparency", part.Transparency)
	end
end

local function pickArchetype(cfg: NpcSkinConfig): BossArchetype
	if cfg.archetype then
		return cfg.archetype
	end
	local hash = 0
	for i = 1, #cfg.name do
		hash += string.byte(cfg.name, i) * (i % 7 + 1)
	end
	return ARCHETYPE_CYCLE[(hash % #ARCHETYPE_CYCLE) + 1]
end

local function buildBeveledPauldron(model: Model, arm: BasePart, sideName: string, sideSign: number, s: number, armorColor: Color3, accentColor: Color3)
	-- Base plate angled ±18°
	local base = makePart("Pauldron" .. sideName .. "_Base", Vector3.new(1.38 * s, 0.56 * s, 1.38 * s), armorColor, Enum.Material.Metal, model)
	PbrPalette.applySurface(base, "TarosForgedSteel", armorColor)
	weld(arm, base, CFrame.new(sideSign * 0.14 * s, 0.80 * s, 0) * CFrame.Angles(0, 0, math.rad(-sideSign * 18)))

	-- Upper stacked bevel plate (brushed brass/accent metal)
	local cap = makeWedge("Pauldron" .. sideName .. "_Cap", Vector3.new(1.42 * s, 0.42 * s, 1.18 * s), accentColor, Enum.Material.Metal, model)
	PbrPalette.applySurface(cap, "TarosBrushedBrass", accentColor)
	weld(arm, cap, CFrame.new(sideSign * 0.28 * s, 1.10 * s, 0) * CFrame.Angles(0, math.rad(sideSign * 90), math.rad(-sideSign * 18)))

	-- Metallic trim ridge (pulses on Phase 2 via color shift)
	local trim = makePart("Pauldron" .. sideName .. "_Trim", Vector3.new(1.44 * s, 0.12 * s, 1.44 * s), accentColor, Enum.Material.Metal, model)
	PbrPalette.applySurface(trim, "TarosBrushedBrass", accentColor)
	trim.Transparency = 0.05
	recordBaseVisuals(trim)
	weld(arm, trim, CFrame.new(sideSign * 0.16 * s, 0.58 * s, 0) * CFrame.Angles(0, 0, math.rad(-sideSign * 18)))
end

local function buildCoatStrips(model: Model, torso: BasePart, s: number, coatColor: Color3, accentColor: Color3, coatStyle: BossCoatStyle)
	-- Upper mantle collar (calibrated Fabric canvas)
	local mantle = makePart("CoatMantle", Vector3.new(2.45 * s, 0.58 * s, 1.28 * s), coatColor, Enum.Material.Fabric, model)
	PbrPalette.applySurface(mantle, "TarosSailCanvas", coatColor)
	weld(torso, mantle, CFrame.new(0, 0.72 * s, 0.16 * s))

	local mantleTrim = makePart("CoatMantleTrim", Vector3.new(2.50 * s, 0.12 * s, 1.32 * s), accentColor, Enum.Material.Metal, model)
	PbrPalette.applySurface(mantleTrim, "TarosBrushedBrass", accentColor)
	weld(torso, mantleTrim, CFrame.new(0, 0.96 * s, 0.16 * s))

	if coatStyle == "AdmiralCoat" or coatStyle == "SplitCape" then
		-- 3 Motor6D-articulated trailing strips pivoted at their top edge for smooth sway
		local stripHeights = if coatStyle == "AdmiralCoat" then { 2.65, 2.95, 2.65 } else { 2.35, 3.15, 2.35 }
		local stripOffsets = { -0.78, 0, 0.78 }
		local stripYaws = { math.rad(8), 0, math.rad(-8) }
		for i = 1, 3 do
			local h = stripHeights[i] * s
			local w = (if i == 2 then 0.88 else 0.72) * s
			local strip = makePart("CoatStrip_" .. tostring(i), Vector3.new(w, h, 0.16 * s), coatColor, Enum.Material.Fabric, model)
			PbrPalette.applySurface(strip, "TarosSailCanvas", coatColor)
			strip:SetAttribute("SwayStripIndex", i)
			makeMotor6D(
				"CoatStripMotor_" .. tostring(i),
				torso,
				strip,
				CFrame.new(stripOffsets[i] * s, 0.45 * s, 0.66 * s) * CFrame.Angles(math.rad(10 + (i % 2) * 3), stripYaws[i], 0),
				CFrame.new(0, h * 0.5, 0)
			)

			local hem = makePart("CoatHem_" .. tostring(i), Vector3.new(w + 0.04 * s, 0.14 * s, 0.19 * s), accentColor, Enum.Material.Metal, model)
			PbrPalette.applySurface(hem, "TarosBrushedBrass", accentColor)
			weld(strip, hem, CFrame.new(0, -h * 0.48, 0))
		end
	elseif coatStyle == "Trenchcoat" then
		for i = 1, 3 do
			local ox = (i - 2) * 0.76 * s
			local h = 2.75 * s
			local panel = makePart("CoatStrip_" .. tostring(i), Vector3.new(0.76 * s, h, 0.2 * s), coatColor, Enum.Material.Fabric, model)
			PbrPalette.applySurface(panel, "TarosSailCanvas", coatColor)
			panel:SetAttribute("SwayStripIndex", i)
			makeMotor6D(
				"CoatStripMotor_" .. tostring(i),
				torso,
				panel,
				CFrame.new(ox, 0.495 * s, 0.62 * s) * CFrame.Angles(math.rad(8), 0, 0),
				CFrame.new(0, h * 0.5, 0)
			)
		end
	else
		-- Mantle: wide flowing shoulder cape split in 3 Motor6D strips
		for i = 1, 3 do
			local ox = (i - 2) * 0.86 * s
			local h = (if i == 2 then 3.1 else 2.5) * s
			local strip = makePart("CoatStrip_" .. tostring(i), Vector3.new(0.84 * s, h, 0.14 * s), coatColor, Enum.Material.Fabric, model)
			PbrPalette.applySurface(strip, "TarosSailCanvas", coatColor)
			strip:SetAttribute("SwayStripIndex", i)
			makeMotor6D(
				"CoatStripMotor_" .. tostring(i),
				torso,
				strip,
				CFrame.new(ox, 0.3 * s, 0.70 * s) * CFrame.Angles(math.rad(14), math.rad((2 - i) * 7), 0),
				CFrame.new(0, h * 0.5, 0)
			)
		end
	end
end

local function buildHaloRing(
	model: Model,
	anchor: BasePart,
	pivotName: string,
	motorName: string,
	segPrefix: string,
	offset: CFrame,
	radius: number,
	segCount: number,
	thickness: number,
	color: Color3,
	spinDir: number
)
	local haloPivot = makePart(pivotName, Vector3.new(0.1, 0.1, 0.1), color, Enum.Material.SmoothPlastic, model)
	haloPivot.Transparency = 1
	haloPivot:SetAttribute("SpinDir", spinDir)
	makeMotor6D(motorName, anchor, haloPivot, offset, CFrame.new())
	local segLen = (2 * math.pi * radius / segCount) * 1.12
	for i = 1, segCount do
		local ang = ((i - 1) / segCount) * math.pi * 2
		local seg = makePart(segPrefix .. tostring(i), Vector3.new(segLen, thickness, thickness), color, Enum.Material.Metal, model)
		PbrPalette.applySurface(seg, "TarosBrushedBrass", color)
		recordBaseVisuals(seg)
		weld(haloPivot, seg, CFrame.new(math.cos(ang) * radius, math.sin(ang) * radius, 0) * CFrame.Angles(0, 0, ang + math.pi * 0.5))
	end
end

local function buildHeadgear(
	model: Model,
	head: BasePart,
	s: number,
	headgear: BossHeadgear,
	variant: string?,
	armorColor: Color3,
	accentColor: Color3,
	eyeColor: Color3,
	extraHalo: boolean?,
	dualHalo: boolean?
)
	if headgear == "Crown" then
		local ring = makePart("CrownRing", Vector3.new(1.56 * s, 0.34 * s, 1.56 * s), accentColor, Enum.Material.Metal, model)
		PbrPalette.applySurface(ring, "TarosBrushedBrass", accentColor)
		weld(head, ring, CFrame.new(0, 0.74 * s, 0))
		local spikeCount = if variant == "crescent_spikes" then 3 elseif variant == "heavy_forged" then 6 else 5
		local spikeH = if variant == "desert_spikes" then 0.72 elseif variant == "lightning_spikes" then 0.78 elseif variant == "heavy_forged" then 0.48 else 0.56
		for i = 1, spikeCount do
			local ang = ((i - 1) / spikeCount) * math.pi * 2
			local spike = makeWedge("CrownSpike_" .. tostring(i), Vector3.new(0.24 * s, spikeH * s, 0.24 * s), accentColor, Enum.Material.Metal, model)
			PbrPalette.applySurface(spike, "TarosBrushedBrass", accentColor)
			recordBaseVisuals(spike)
			local tilt = if variant == "crescent_spikes" then math.rad(16) else 0
			weld(head, spike, CFrame.new(math.cos(ang) * 0.68 * s, (0.94 + spikeH * 0.25) * s, math.sin(ang) * 0.68 * s) * CFrame.Angles(tilt, -ang + math.pi * 0.5, 0))
		end
		if dualHalo then
			buildHaloRing(model, head, "HaloPivot", "HaloPivotMotor", "HaloSeg_", CFrame.new(0, 0.65 * s, 0.92 * s) * CFrame.Angles(math.rad(18), 0, math.rad(18)), 1.48 * s, 10, 0.11 * s, accentColor, 1)
			buildHaloRing(model, head, "HaloPivot2", "HaloPivotMotor2", "Halo2Seg_", CFrame.new(0, 0.65 * s, 1.18 * s) * CFrame.Angles(math.rad(-20), 0, math.rad(-22)), 1.92 * s, 10, 0.10 * s, Color3.fromRGB(168, 102, 216), -1)
		end
	elseif headgear == "Halo" then
		local segCount = if variant == "thorn_segments" then 8 elseif variant == "prism_ice" then 8 else 12
		local rad = if variant == "prism_ice" then 1.38 * s else 1.25 * s
		buildHaloRing(model, head, "HaloPivot", "HaloPivotMotor", "HaloSeg_", CFrame.new(0, 0.65 * s, 0.78 * s) * CFrame.Angles(math.rad(18), 0, 0), rad, segCount, 0.12 * s, accentColor, 1)
		if dualHalo or variant == "twin_brass" then
			buildHaloRing(model, head, "HaloPivot2", "HaloPivotMotor2", "Halo2Seg_", CFrame.new(0, 0.65 * s, 1.06 * s) * CFrame.Angles(math.rad(-16), 0, math.rad(14)), 1.72 * s, 10, 0.10 * s, Color3.fromRGB(208, 178, 86), -1)
		end
	elseif headgear == "VisorHelm" then
		local dome = makePart("HelmDome", Vector3.new(1.52 * s, 0.68 * s, 1.52 * s), armorColor, Enum.Material.Metal, model)
		PbrPalette.applySurface(dome, "TarosForgedSteel", armorColor)
		weld(head, dome, CFrame.new(0, 0.52 * s, 0))
		local crestH = if variant == "tall_plume" then 0.88 elseif variant == "brass_crest" then 0.68 else 0.58
		local crest = makeWedge("HelmCrest", Vector3.new(0.24 * s, crestH * s, 1.48 * s), accentColor, Enum.Material.Metal, model)
		PbrPalette.applySurface(crest, "TarosBrushedBrass", accentColor)
		weld(head, crest, CFrame.new(0, (0.72 + crestH * 0.42) * s, 0.08 * s))
		if variant == "horned_crest" then
			for _, side in ipairs({ -1, 1 }) do
				local horn = makeWedge("HelmHorn_" .. (if side < 0 then "L" else "R"), Vector3.new(0.22 * s, 0.88 * s, 0.28 * s), accentColor, Enum.Material.Metal, model)
				PbrPalette.applySurface(horn, "TarosBrushedBrass", accentColor)
				weld(head, horn, CFrame.new(side * 0.78 * s, 0.86 * s, -0.05 * s) * CFrame.Angles(math.rad(-22), 0, math.rad(-side * 28)))
			end
		end
		local cheekL = makePart("HelmCheekL", Vector3.new(0.22 * s, 0.74 * s, 0.85 * s), armorColor, Enum.Material.Metal, model)
		local cheekR = makePart("HelmCheekR", Vector3.new(0.22 * s, 0.74 * s, 0.85 * s), armorColor, Enum.Material.Metal, model)
		PbrPalette.applySurface(cheekL, "TarosForgedSteel", armorColor)
		PbrPalette.applySurface(cheekR, "TarosForgedSteel", armorColor)
		weld(head, cheekL, CFrame.new(-0.72 * s, -0.04 * s, -0.22 * s) * CFrame.Angles(0, math.rad(12), 0))
		weld(head, cheekR, CFrame.new(0.72 * s, -0.04 * s, -0.22 * s) * CFrame.Angles(0, math.rad(-12), 0))
		local visorBar = makePart("VisorBar", Vector3.new(1.16 * s, 0.14 * s, 0.1 * s), PbrPalette.clampAlbedo(eyeColor, false), Enum.Material.SmoothPlastic, model)
		visorBar.Reflectance = 0.08
		recordBaseVisuals(visorBar)
		weld(head, visorBar, CFrame.new(0, 0.14 * s, -0.68 * s))
		if extraHalo then
			buildHaloRing(model, head, "HaloPivot", "HaloPivotMotor", "HaloSeg_", CFrame.new(0, 0.65 * s, 0.90 * s) * CFrame.Angles(math.rad(14), 0, 0), 1.48 * s, 10, 0.11 * s, accentColor, 1)
		end
	elseif headgear == "Tricorne" then
		local brim = makePart("TricorneBrim", Vector3.new(2.25 * s, 0.18 * s, 2.05 * s), armorColor, Enum.Material.Fabric, model)
		PbrPalette.applySurface(brim, "TarosSailCanvas", armorColor)
		weld(head, brim, CFrame.new(0, 0.62 * s, -0.08 * s))
		local crown = makePart("TricorneCrown", Vector3.new(1.45 * s, 0.52 * s, 1.38 * s), armorColor, Enum.Material.Fabric, model)
		PbrPalette.applySurface(crown, "TarosSailCanvas", armorColor)
		weld(head, crown, CFrame.new(0, 0.88 * s, 0))
		local bandCol = if variant == "silver_band" then Color3.fromRGB(204, 210, 216)
			elseif variant == "iron_warden" then Color3.fromRGB(112, 122, 134)
			else accentColor
		local band = makePart("TricorneBand", Vector3.new(1.52 * s, 0.14 * s, 1.44 * s), bandCol, Enum.Material.Metal, model)
		PbrPalette.applySurface(band, "TarosBrushedBrass", bandCol)
		weld(head, band, CFrame.new(0, 0.72 * s, 0))
	elseif headgear == "ConicalHat" then
		local brim = makePart("ConicalBrim", Vector3.new(2.9 * s, 0.14 * s, 2.9 * s), armorColor, Enum.Material.WoodPlanks, model)
		PbrPalette.applySurface(brim, "TarosAgedTimber", armorColor)
		brim.Shape = Enum.PartType.Cylinder
		weld(head, brim, CFrame.new(0, 0.62 * s, 0) * CFrame.Angles(0, 0, math.rad(90)))
		local mid = makePart("ConicalMid", Vector3.new(2.05 * s, 0.26 * s, 2.05 * s), accentColor, Enum.Material.Metal, model)
		PbrPalette.applySurface(mid, "TarosBrushedBrass", accentColor)
		mid.Shape = Enum.PartType.Cylinder
		weld(head, mid, CFrame.new(0, 0.84 * s, 0) * CFrame.Angles(0, 0, math.rad(90)))
		local peak = makePart("ConicalPeak", Vector3.new(1.05 * s, 0.34 * s, 1.05 * s), armorColor, Enum.Material.WoodPlanks, model)
		PbrPalette.applySurface(peak, "TarosAgedTimber", armorColor)
		peak.Shape = Enum.PartType.Cylinder
		weld(head, peak, CFrame.new(0, 1.08 * s, 0) * CFrame.Angles(0, 0, math.rad(90)))
		if extraHalo or variant == "star_rim" then
			buildHaloRing(model, head, "HaloPivot", "HaloPivotMotor", "HaloSeg_", CFrame.new(0, 0.75 * s, 0.85 * s) * CFrame.Angles(math.rad(20), 0, 0), 1.38 * s, 8, 0.10 * s, accentColor, 1)
		end
	else
		-- Hood (+ optional monocle rim / spiked iron rim / rift visor slit)
		local hoodBack = makePart("HoodBack", Vector3.new(1.62 * s, 1.48 * s, 1.36 * s), armorColor, Enum.Material.Fabric, model)
		PbrPalette.applySurface(hoodBack, "TarosSailCanvas", armorColor)
		weld(head, hoodBack, CFrame.new(0, 0.14 * s, 0.24 * s))
		local hoodRim = makePart("HoodRim", Vector3.new(1.68 * s, 0.18 * s, 0.32 * s), accentColor, Enum.Material.Metal, model)
		PbrPalette.applySurface(hoodRim, "TarosBrushedBrass", accentColor)
		weld(head, hoodRim, CFrame.new(0, 0.80 * s, -0.45 * s))
		if variant == "monocle" then
			local monocle = makePart("HoodMonocleRim", Vector3.new(0.10 * s, 0.42 * s, 0.42 * s), accentColor, Enum.Material.Metal, model)
			PbrPalette.applySurface(monocle, "TarosBrushedBrass", accentColor)
			monocle.Shape = Enum.PartType.Cylinder
			weld(head, monocle, CFrame.new(0.28 * s, 0.14 * s, -0.68 * s) * CFrame.Angles(0, math.rad(90), 0))
		elseif variant == "spiked_iron" then
			for _, ox in ipairs({ -0.58, 0, 0.58 }) do
				local spike = makeWedge("HoodSpike", Vector3.new(0.18 * s, 0.46 * s, 0.22 * s), accentColor, Enum.Material.Metal, model)
				PbrPalette.applySurface(spike, "TarosForgedSteel", accentColor)
				weld(head, spike, CFrame.new(ox * s, 1.05 * s, -0.44 * s))
			end
		elseif variant == "rift_visor" then
			local visorBar = makePart("VisorBar", Vector3.new(1.12 * s, 0.10 * s, 0.10 * s), PbrPalette.clampAlbedo(eyeColor, false), Enum.Material.SmoothPlastic, model)
			visorBar.Reflectance = 0.08
			recordBaseVisuals(visorBar)
			weld(head, visorBar, CFrame.new(0, 0.14 * s, -0.68 * s))
		end
	end
end

local function buildBossWeaponAssembly(
	model: Model,
	handArm: BasePart,
	s: number,
	ws: number,
	weaponType: BossWeaponType,
	variant: string?,
	weaponColor: Color3,
	sideName: string
)
	local hiltColor = Color3.fromRGB(48, 36, 30)
	local metalColor = Color3.fromRGB(168, 176, 188)

	local gripOffset = CFrame.new(0, -0.95 * s, -0.25 * s)
	local hiltLen = 1.2 * s * (0.7 + ws * 0.15)
	local hilt = makePart("WeaponHilt" .. sideName, Vector3.new(0.22 * s, 0.22 * s, hiltLen), hiltColor, Enum.Material.Fabric, model)
	PbrPalette.applySurface(hilt, "TarosLeatherWrap", hiltColor)
	makeMotor6D("WeaponGripMotor" .. sideName, handArm, hilt, gripOffset, CFrame.new())

	local pommel = makePart("WeaponPommel" .. sideName, Vector3.new(0.36 * s, 0.36 * s, 0.36 * s), weaponColor, Enum.Material.Metal, model)
	PbrPalette.applySurface(pommel, "TarosBrushedBrass", weaponColor)
	pommel.Shape = Enum.PartType.Ball
	weld(hilt, pommel, CFrame.new(0, 0, hiltLen * 0.56))

	if weaponType == "Staff" or weaponType == "Scepter" then
		local shaftLen = 4.2 * s * ws * 0.72
		local shaft = makePart("NpcWeapon" .. sideName, Vector3.new(0.22 * s, 0.22 * s, shaftLen), metalColor, Enum.Material.Metal, model)
		PbrPalette.applySurface(shaft, "TarosForgedSteel", metalColor)
		weld(hilt, shaft, CFrame.new(0, 0, -shaftLen * 0.45))

		local headRing = makePart("WeaponHeadRing" .. sideName, Vector3.new(0.95 * s, 0.95 * s, 0.26 * s), weaponColor, Enum.Material.Metal, model)
		PbrPalette.applySurface(headRing, "TarosBrushedBrass", weaponColor)
		weld(shaft, headRing, CFrame.new(0, 0, -shaftLen * 0.5 - 0.35 * s))

		local orbSize = if variant == "lantern_orb" then 0.54 else 0.58
		local orb = makePart("WeaponCore" .. sideName, Vector3.new(orbSize * s, orbSize * s, orbSize * s), PbrPalette.clampAlbedo(weaponColor, false), Enum.Material.SmoothPlastic, model)
		orb.Reflectance = 0.12
		if variant == "frost_crystal" then
			orb.Size = Vector3.new(0.48 * s, 0.90 * s, 0.48 * s)
		elseif variant == "clockwork_star" then
			orb.Size = Vector3.new(0.72 * s, 0.72 * s, 0.26 * s)
		else
			orb.Shape = Enum.PartType.Ball
		end
		recordBaseVisuals(orb)
		weld(headRing, orb, CFrame.new(0, 0, 0))
	elseif weaponType == "Halberd" then
		local shaftLen = 4.6 * s * ws * 0.68
		local shaft = makePart("WeaponShaft" .. sideName, Vector3.new(0.22 * s, 0.22 * s, shaftLen), metalColor, Enum.Material.Metal, model)
		PbrPalette.applySurface(shaft, "TarosForgedSteel", metalColor)
		weld(hilt, shaft, CFrame.new(0, 0, -shaftLen * 0.42))

		local axeBlade = makeWedge("NpcWeapon" .. sideName, Vector3.new(0.18 * s, 1.35 * s * ws * 0.55, 1.55 * s), weaponColor, Enum.Material.Metal, model)
		PbrPalette.applySurface(axeBlade, "TarosBrushedBrass", weaponColor)
		weld(shaft, axeBlade, CFrame.new(0, -0.58 * s, -shaftLen * 0.45) * CFrame.Angles(math.rad(180), 0, 0))

		local spearTip = makeWedge("WeaponTip" .. sideName, Vector3.new(0.16 * s, 0.36 * s, 1.35 * s), weaponColor, Enum.Material.Metal, model)
		PbrPalette.applySurface(spearTip, "TarosForgedSteel", metalColor)
		recordBaseVisuals(spearTip)
		weld(shaft, spearTip, CFrame.new(0, 0, -shaftLen * 0.5 - 0.6 * s) * CFrame.Angles(0, math.rad(180), 0))
	else
		-- Greatsword / Katana / TwinBlade
		local isHeavy = weaponType == "Greatsword"
		local isKatana = weaponType == "Katana"
		local bladeLen = (if isHeavy then 3.2 elseif isKatana then 2.9 else 2.4) * s * ws * 0.72
		local bladeW = (if isHeavy then 0.28 elseif isKatana then 0.14 else 0.18) * s * (0.85 + ws * 0.1)
		local bladeH = (if isHeavy then 0.85 elseif isKatana then 0.36 else 0.44) * s * (0.85 + ws * 0.1)

		local guard = makePart("WeaponGuard" .. sideName, Vector3.new(0.45 * s, bladeH * 1.9, 0.26 * s), metalColor, Enum.Material.Metal, model)
		PbrPalette.applySurface(guard, "TarosBrushedBrass", weaponColor)
		weld(hilt, guard, CFrame.new(0, 0, -hiltLen * 0.5))

		local mainLen = bladeLen * 0.8
		local blade = makePart("NpcWeapon" .. sideName, Vector3.new(bladeW, bladeH, mainLen), metalColor, Enum.Material.Metal, model)
		PbrPalette.applySurface(blade, "TarosForgedSteel", metalColor)
		weld(guard, blade, CFrame.new(0, 0, -0.14 * s - mainLen * 0.5))

		local fullerH = if variant == "twin_fuller_slab" then bladeH * 0.34 else bladeH * 0.22
		local fuller = makePart("WeaponFuller" .. sideName, Vector3.new(bladeW + 0.04 * s, fullerH, mainLen * 0.88), PbrPalette.clampAlbedo(weaponColor, true), Enum.Material.Metal, model)
		PbrPalette.applySurface(fuller, "TarosBrushedBrass", weaponColor)
		recordBaseVisuals(fuller)
		weld(blade, fuller, CFrame.new(0, 0, 0))

		local tip = makeWedge("WeaponTip" .. sideName, Vector3.new(bladeW, bladeH, bladeLen * 0.28), metalColor, Enum.Material.Metal, model)
		PbrPalette.applySurface(tip, "TarosForgedSteel", metalColor)
		recordBaseVisuals(tip)
		weld(blade, tip, CFrame.new(0, 0, -mainLen * 0.5 - bladeLen * 0.14) * CFrame.Angles(0, math.rad(180), 0))
	end
end

function NpcRigBuilder.setBossPhase2Visuals(model: Model, active: boolean)
	local baseEye = (model:GetAttribute("BaseEyeColor") :: Color3?) or Color3.fromRGB(217, 112, 48)
	local baseAccent = (model:GetAttribute("BaseAccentColor") :: Color3?) or baseEye
	local rawPhase2Accent = (model:GetAttribute("Phase2AccentColor") :: Color3?) or PHASE2_EYE_COLOR
	local rawPhase2Weapon = (model:GetAttribute("Phase2WeaponColor") :: Color3?) or PHASE2_EYE_COLOR
	local phase2Accent = PbrPalette.clampAlbedo(rawPhase2Accent, true)
	local phase2Weapon = PbrPalette.clampAlbedo(rawPhase2Weapon, true)
	local phase2Outline = PbrPalette.clampAlbedo((model:GetAttribute("Phase2OutlineColor") :: Color3?) or phase2Accent, true)
	local spinMult = if active then ((model:GetAttribute("Phase2HaloSpinMult") :: number?) or 2.0) else 1.0
	local s = (model:GetAttribute("RigScale") :: number?) or 1.0

	model:SetAttribute("Phase2Active", active)
	model:SetAttribute("HaloSpinMult", spinMult)

	-- 1. Eyes / Visor strictly shift to #FF2838 on Phase 2
	local targetEye = if active then PHASE2_EYE_COLOR else baseEye
	for _, name in ipairs({ "LeftEye", "RightEye", "VisorBar" }) do
		local part = model:FindFirstChild(name)
		if part and part:IsA("BasePart") then
			part.Color = targetEye
		end
	end

	-- 2. Ground rune ring expands 1.2x & shifts to Phase 2 accent
	local rune = model:FindFirstChild("BossGroundRune")
	if rune and rune:IsA("BasePart") then
		local baseRuneSize = rune:GetAttribute("BaseSize") :: Vector3?
		local baseRuneTrans = (rune:GetAttribute("BaseTransparency") :: number?) or 0.76
		rune.Color = if active then phase2Accent else baseAccent
		rune.Transparency = if active then math.max(0.42, baseRuneTrans - 0.24) else baseRuneTrans
		if baseRuneSize then
			rune.Size = if active
				then Vector3.new(baseRuneSize.X, baseRuneSize.Y * 1.2, baseRuneSize.Z * 1.2)
				else baseRuneSize
		end
	end

	-- 3. Weapon fuller / core / tip flare + Halo & Pauldron brass accent pulse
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
			elseif n == "PauldronL_Trim" or n == "PauldronR_Trim" or n == "ChestEmblem"
				or string.find(n, "^HaloSeg_") or string.find(n, "^Halo2Seg_") or string.find(n, "^CrownSpike_")
			then
				local bc = (child:GetAttribute("BaseColor") :: Color3?) or child.Color
				local bt = (child:GetAttribute("BaseTransparency") :: number?) or child.Transparency
				child.Color = if active then phase2Accent else bc
				child.Transparency = if active then 0 else bt
			end
		end
	end

	-- 4. Widen & intensify BossAuraTrail ribbon
	local torso = model:FindFirstChild("Torso")
	if torso then
		local attTop = torso:FindFirstChild("BossTrailAttTop")
		local attBot = torso:FindFirstChild("BossTrailAttBot")
		if attTop and attTop:IsA("Attachment") then
			attTop.Position = Vector3.new(0, (if active then 1.35 else 0.9) * s, 0.75 * s)
		end
		if attBot and attBot:IsA("Attachment") then
			attBot.Position = Vector3.new(0, (if active then -1.35 else -0.9) * s, 0.75 * s)
		end
		local trail = torso:FindFirstChild("BossAuraTrail")
		if trail and trail:IsA("Trail") then
			trail.Lifetime = if active then 0.78 else 0.45
			trail.LightEmission = if active then 0.25 else 0.20
			trail.Brightness = 1.0
			trail.Color = if active
				then ColorSequence.new(phase2Accent, PHASE2_EYE_COLOR)
				else ColorSequence.new(baseAccent, baseEye)
			trail.Transparency = if active
				then NumberSequence.new({
					NumberSequenceKeypoint.new(0, 0.20),
					NumberSequenceKeypoint.new(1, 1.0),
				})
				else NumberSequence.new({
					NumberSequenceKeypoint.new(0, 0.45),
					NumberSequenceKeypoint.new(1, 1.0),
				})
		end
	end

	-- 5. Subtle Highlight rim shift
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

	local rawTorso = if override and override.torsoColor then override.torsoColor else cfg.torsoColor
	local rawLimb = if override and override.limbColor then override.limbColor else cfg.limbColor
	local rawAccent = if override and override.accentColor then override.accentColor else cfg.accentColor
	local rawEye = if override and override.eyeColor then override.eyeColor else cfg.eyeColor
	local rawCloak = if override and override.cloakColor then override.cloakColor else (cfg.cloakColor or rawTorso)
	local rawWeapon = if override and override.weaponColor then override.weaponColor else (cfg.weaponColor or rawAccent)

	local torsoColor = PbrPalette.clampAlbedo(rawTorso, isBoss)
	local limbColor = PbrPalette.clampAlbedo(rawLimb, false)
	local accentColor = PbrPalette.clampAlbedo(rawAccent, true)
	local eyeColor = PbrPalette.clampAlbedo(rawEye, false)
	local cloakColor = PbrPalette.clampAlbedo(rawCloak, false)
	local weaponColor = PbrPalette.clampAlbedo(rawWeapon, true)

	local model = Instance.new("Model")
	model.Name = cfg.name
	model:SetAttribute("RigScale", s)
	model:SetAttribute("BaseEyeColor", eyeColor)
	model:SetAttribute("BaseAccentColor", accentColor)
	model:SetAttribute("Phase2Active", false)
	model:SetAttribute("HaloSpinMult", 1.0)
	if override then
		model:SetAttribute("IslandIndex", override.islandIndex)
		if override.phase2Accent then
			model:SetAttribute("Phase2AccentColor", override.phase2Accent)
		end
		if override.phase2WeaponColor then
			model:SetAttribute("Phase2WeaponColor", override.phase2WeaponColor)
		end
		if override.phase2OutlineColor then
			model:SetAttribute("Phase2OutlineColor", override.phase2OutlineColor)
		end
		if override.phase2HaloSpinMult then
			model:SetAttribute("Phase2HaloSpinMult", override.phase2HaloSpinMult)
		end
	end

	-- Core Roblox-native Humanoid parts (ZERO Rock/Mud on BaseParts)
	local safePos = if cfg.position then cfg.position else Vector3.zero
	local groundOffset = if cfg.groundOffset ~= nil then cfg.groundOffset else (3 * s)
	local root = makePart("HumanoidRootPart", Vector3.new(2 * s, 2 * s, 1 * s), torsoColor, Enum.Material.SmoothPlastic, model)
	root.Transparency = 1
	root.CanCollide = true
	root.Massless = false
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

	-- Matte Eye Visors (clamped RGB <= 217, crisp silhouette readability without harsh bloom)
	local eyeW = if isBoss then 0.28 * s else 0.20 * s
	local eyeH = if isBoss then 0.11 * s else 0.16 * s
	local leftEye = makePart("LeftEye", Vector3.new(eyeW, eyeH, 0.08 * s), eyeColor, Enum.Material.SmoothPlastic, model)
	local rightEye = makePart("RightEye", Vector3.new(eyeW, eyeH, 0.08 * s), eyeColor, Enum.Material.SmoothPlastic, model)
	leftEye.Reflectance = 0.08
	rightEye.Reflectance = 0.08
	recordBaseVisuals(leftEye)
	recordBaseVisuals(rightEye)
	weld(head, leftEye, CFrame.new(-0.26 * s, 0.13 * s, -0.63 * s) * CFrame.Angles(0, 0, math.rad(if isBoss then -10 else 0)))
	weld(head, rightEye, CFrame.new(0.26 * s, 0.13 * s, -0.63 * s) * CFrame.Angles(0, 0, math.rad(if isBoss then 10 else 0)))

	-- Metallic Chest Emblem & Leather Belt with Brass Buckle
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
		local rawScale = if override then override.weaponScale else (cfg.bossWeaponScale or preset.weaponScale)
		local ws = math.clamp(rawScale, 1.6, 2.2)
		model:SetAttribute("BossArchetype", arch)
		model:SetAttribute("BossWeaponType", weaponType)
		model:SetAttribute("BossHeadgear", headgear)
		model:SetAttribute("BossCoatStyle", coatStyle)

		-- Gorget + Waist Tassets (forged steel armor)
		local gorget = makePart("Gorget", Vector3.new(1.92 * s, 0.34 * s, 1.24 * s), torsoColor, Enum.Material.Metal, model)
		PbrPalette.applySurface(gorget, "TarosForgedSteel", torsoColor)
		weld(torso, gorget, CFrame.new(0, 0.95 * s, 0))

		local tassetL = makeWedge("TassetL", Vector3.new(0.88 * s, 0.78 * s, 0.24 * s), torsoColor, Enum.Material.Metal, model)
		local tassetR = makeWedge("TassetR", Vector3.new(0.88 * s, 0.78 * s, 0.24 * s), torsoColor, Enum.Material.Metal, model)
		PbrPalette.applySurface(tassetL, "TarosForgedSteel", torsoColor)
		PbrPalette.applySurface(tassetR, "TarosForgedSteel", torsoColor)
		weld(torso, tassetL, CFrame.new(-0.72 * s, -1.25 * s, -0.44 * s) * CFrame.Angles(math.rad(-12), 0, math.rad(12)))
		weld(torso, tassetR, CFrame.new(0.72 * s, -1.25 * s, -0.44 * s) * CFrame.Angles(math.rad(-12), 0, math.rad(-12)))

		-- Layered beveled metallic pauldrons
		buildBeveledPauldron(model, leftArm, "L", -1, s, torsoColor, accentColor)
		buildBeveledPauldron(model, rightArm, "R", 1, s, torsoColor, accentColor)

		-- 3-strip Motor6D Coat / SplitCape / AdmiralCoat / Mantle
		buildCoatStrips(model, torso, s, cloakColor, accentColor, coatStyle)

		-- Distinct Boss Headgear (+ optional dual/extra Motor6D halo)
		buildHeadgear(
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

		-- Oversized multi-part weapon (1.6x-2.2x) on Motor6D grip hilt
		local wVariant = if override then override.weaponVariant else nil
		buildBossWeaponAssembly(model, rightArm, s, ws, weaponType, wVariant, weaponColor, "")
		if weaponType == "TwinBlade" then
			buildBossWeaponAssembly(model, leftArm, s, ws * 0.92, "Katana", wVariant, weaponColor, "L")
		end

		-- Subtle aura Trail ribbon behind Torso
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
		trail.LightEmission = 0.22
		trail.Brightness = 1.0
		trail.Color = ColorSequence.new(accentColor, eyeColor)
		trail.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.45),
			NumberSequenceKeypoint.new(1, 1.0),
		})
		trail.Parent = torso

		-- Subtle ground rune ring disc (bosses only — matte disc for arena telegraphing)
		local rune = makePart("BossGroundRune", Vector3.new(0.12, 7.6 * s, 7.6 * s), PbrPalette.clampAlbedo(accentColor, false), Enum.Material.SmoothPlastic, model)
		rune.Shape = Enum.PartType.Cylinder
		rune.Transparency = 0.68
		rune.CastShadow = false
		recordBaseVisuals(rune)
		weld(root, rune, CFrame.new(0, -2.92 * s, 0) * CFrame.Angles(0, 0, math.rad(90)))
	else
		-- Standard humanoid mob silhouette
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

	-- Single subtle Roblox Highlight rim for readability
	local hl = Instance.new("Highlight")
	hl.Name = "SkinHighlight"
	hl.FillTransparency = 0.92
	hl.OutlineTransparency = if isBoss then 0.2 else 0.35
	hl.OutlineColor = accentColor
	hl.FillColor = torsoColor
	hl.Parent = model

	-- Humanoid
	local hum = Instance.new("Humanoid")
	hum.MaxHealth = cfg.maxHp or 100
	hum.Health = hum.MaxHealth
	hum.WalkSpeed = cfg.walkSpeed or 14
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	hum.Parent = model

	-- Clean Non-Glowing Matte-Ink BillboardGui Nameplate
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

return NpcRigBuilder
