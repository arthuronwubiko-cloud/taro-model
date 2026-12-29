--!strict
-- 8 Equal-Odds First-Sea Races (V1) & Oklab-Blended Tri-Tag Sovereign Resonance (+3% / +5% / +8%)
-- Leaf module: zero internal requires. AccessoriesAndPassives.LINEAGES remains untouched for backward compatibility.

export type RaceDef = {
	id: string,
	name: string,
	families: { string },
	v1Desc: string,
	ornamentName: string,
	hex: string,
	color: Color3,
	dmgBonus: number,
	speedMult: number,
	swimBonus: number,
	extraAirJumps: number,
	regenMult: number,
	lifestealPct: number,
	nightSpeedBonus: number,
	postureDefBonus: number,
	grappleBonus: number,
	energyPoolMult: number,
	cdMult: number,
	dashBonus: number,
	aggroMult: number,
}

export type TriTagResult = {
	tier: string, -- "SovereignTri" | "DualTag" | "LineagePair" | "None"
	bonus: number, -- 0.08 | 0.05 | 0.03 | 0.00
	label: string,
	color: Color3,
}

local RaceRegistry = {}

RaceRegistry.REROLL_TAROT_COST = 150
RaceRegistry.TRI_TAG_PAIR_BONUS = 0.03
RaceRegistry.TRI_TAG_DUAL_BONUS = 0.05
RaceRegistry.TRI_TAG_SOVEREIGN_BONUS = 0.08

local LIST: { RaceDef } = {
	{
		id = "mortal_vanguard",
		name = "Mortal Vanguard",
		families = { "Bulwark", "Cataclysm" },
		v1Desc = "+5% DMG across all slots.",
		ornamentName = "Brass Epaulette",
		hex = "#C8A968",
		color = Color3.fromRGB(200, 169, 104),
		dmgBonus = 0.05,
		speedMult = 1.00,
		swimBonus = 0,
		extraAirJumps = 0,
		regenMult = 1.00,
		lifestealPct = 0,
		nightSpeedBonus = 0,
		postureDefBonus = 0,
		grappleBonus = 0,
		energyPoolMult = 1.00,
		cdMult = 1.00,
		dashBonus = 0,
		aggroMult = 1.00,
	},
	{
		id = "tideborn",
		name = "Tideborn",
		families = { "SanguineVerdant", "Cataclysm" },
		v1Desc = "+40% Swim speed & +12% HP/Energy regen.",
		ornamentName = "Sea-Glass Crest",
		hex = "#4BA8D4",
		color = Color3.fromRGB(75, 168, 212),
		dmgBonus = 0,
		speedMult = 1.04,
		swimBonus = 12,
		extraAirJumps = 0,
		regenMult = 1.12,
		lifestealPct = 0,
		nightSpeedBonus = 0,
		postureDefBonus = 0,
		grappleBonus = 0,
		energyPoolMult = 1.00,
		cdMult = 1.00,
		dashBonus = 0,
		aggroMult = 1.00,
	},
	{
		id = "galekin",
		name = "Galekin",
		families = { "Trickster", "Cataclysm" },
		v1Desc = "+14% Move/Sprint speed & +1 Air-Walk jump.",
		ornamentName = "Wind Ribbon",
		hex = "#68C894",
		color = Color3.fromRGB(104, 200, 148),
		dmgBonus = 0,
		speedMult = 1.14,
		swimBonus = 4,
		extraAirJumps = 1,
		regenMult = 1.05,
		lifestealPct = 0,
		nightSpeedBonus = 0,
		postureDefBonus = 0,
		grappleBonus = 0,
		energyPoolMult = 1.00,
		cdMult = 1.00,
		dashBonus = 0.05,
		aggroMult = 1.00,
	},
	{
		id = "seraphic",
		name = "Seraphic",
		families = { "Psionic", "Bulwark" },
		v1Desc = "+2 Air-Walk jumps & +25% HP/Energy regen.",
		ornamentName = "Gilded Back-Halo",
		hex = "#D8B85C",
		color = Color3.fromRGB(216, 184, 92),
		dmgBonus = 0,
		speedMult = 1.05,
		swimBonus = 2,
		extraAirJumps = 2,
		regenMult = 1.25,
		lifestealPct = 0,
		nightSpeedBonus = 0,
		postureDefBonus = 0,
		grappleBonus = 0,
		energyPoolMult = 1.00,
		cdMult = 1.00,
		dashBonus = 0,
		aggroMult = 1.00,
	},
	{
		id = "sanguine_kin",
		name = "Sanguine Kin",
		families = { "SanguineVerdant", "Umbral" },
		v1Desc = "+4% Lifesteal & +8% Night move speed.",
		ornamentName = "Ruby Clasp",
		hex = "#B8445A",
		color = Color3.fromRGB(184, 68, 90),
		dmgBonus = 0.02,
		speedMult = 1.02,
		swimBonus = 0,
		extraAirJumps = 0,
		regenMult = 1.08,
		lifestealPct = 0.04,
		nightSpeedBonus = 0.08,
		postureDefBonus = 0,
		grappleBonus = 0,
		energyPoolMult = 1.00,
		cdMult = 1.00,
		dashBonus = 0,
		aggroMult = 1.00,
	},
	{
		id = "clockwork_automaton",
		name = "Clockwork Automaton",
		families = { "Bulwark", "Trickster" },
		v1Desc = "+8% Posture defense & +12% Grapple dmg/range.",
		ornamentName = "Brass Spine-Gear",
		hex = "#C49A48",
		color = Color3.fromRGB(196, 154, 72),
		dmgBonus = 0.02,
		speedMult = 1.00,
		swimBonus = 0,
		extraAirJumps = 0,
		regenMult = 1.00,
		lifestealPct = 0,
		nightSpeedBonus = 0,
		postureDefBonus = 0.08,
		grappleBonus = 0.12,
		energyPoolMult = 1.00,
		cdMult = 1.00,
		dashBonus = 0,
		aggroMult = 1.00,
	},
	{
		id = "astral_elf",
		name = "Astral Elf",
		families = { "Psionic", "Trickster" },
		v1Desc = "+12% Blue Energy pool & -6% Skill cooldowns.",
		ornamentName = "Silver Brow-Circlet",
		hex = "#8A9CD8",
		color = Color3.fromRGB(138, 156, 216),
		dmgBonus = 0,
		speedMult = 1.03,
		swimBonus = 0,
		extraAirJumps = 1,
		regenMult = 1.08,
		lifestealPct = 0,
		nightSpeedBonus = 0,
		postureDefBonus = 0,
		grappleBonus = 0,
		energyPoolMult = 1.12,
		cdMult = 0.94,
		dashBonus = 0,
		aggroMult = 1.00,
	},
	{
		id = "umbral_wraith",
		name = "Umbral Wraith",
		families = { "Umbral", "Psionic" },
		v1Desc = "+15% Dash/Flash-Step distance & -12% mob aggro.",
		ornamentName = "Smoky Wisps",
		hex = "#7C68A8",
		color = Color3.fromRGB(124, 104, 168),
		dmgBonus = 0.02,
		speedMult = 1.06,
		swimBonus = 0,
		extraAirJumps = 0,
		regenMult = 1.00,
		lifestealPct = 0,
		nightSpeedBonus = 0.04,
		postureDefBonus = 0,
		grappleBonus = 0,
		energyPoolMult = 1.00,
		cdMult = 0.97,
		dashBonus = 0.15,
		aggroMult = 0.88,
	},
}

RaceRegistry.ALL = LIST
RaceRegistry.BY_ID = {} :: { [string]: RaceDef }
RaceRegistry.ORDER = {} :: { string }

for _, def in ipairs(LIST) do
	RaceRegistry.BY_ID[def.id] = def
	table.insert(RaceRegistry.ORDER, def.id)
end

function RaceRegistry.get(id: string?): RaceDef
	if typeof(id) == "string" and RaceRegistry.BY_ID[id] then return RaceRegistry.BY_ID[id] end
	return LIST[1]
end

function RaceRegistry.isValid(id: string?): boolean return typeof(id) == "string" and RaceRegistry.BY_ID[id] ~= nil end

function RaceRegistry.rollEqualOdds(excludeId: string?): RaceDef
	local pool: { RaceDef } = {}
	for _, r in ipairs(LIST) do
		if r.id ~= excludeId or #LIST == 1 then table.insert(pool, r) end
	end
	return pool[math.random(1, #pool)]
end

-- Broad ArchetypeFamily classification for Spirit Herbs
local FAMILY_BY_ELEMENT_HINT: { [string]: string } = {
	Beast = "Bulwark",
	Elemental = "Cataclysm",
	Special = "Trickster",
}

local HERB_FAMILY_KEYWORDS: { { pattern: string, family: string } } = {
	{ pattern = "dark", family = "Umbral" },
	{ pattern = "shadow", family = "Umbral" },
	{ pattern = "ghost", family = "Umbral" },
	{ pattern = "smoke", family = "Umbral" },
	{ pattern = "soul", family = "Umbral" },
	{ pattern = "spirit", family = "Umbral" },
	{ pattern = "revive", family = "Umbral" },
	{ pattern = "venom", family = "SanguineVerdant" },
	{ pattern = "love", family = "SanguineVerdant" },
	{ pattern = "golden_giant", family = "Bulwark" },
	{ pattern = "barrier", family = "Bulwark" },
	{ pattern = "diamond", family = "Bulwark" },
	{ pattern = "iron", family = "Bulwark" },
	{ pattern = "magma", family = "Cataclysm" },
	{ pattern = "flame", family = "Cataclysm" },
	{ pattern = "quake", family = "Cataclysm" },
	{ pattern = "lightning", family = "Cataclysm" },
	{ pattern = "light", family = "Cataclysm" },
	{ pattern = "frost", family = "Cataclysm" },
	{ pattern = "gravity", family = "Psionic" },
	{ pattern = "surge_field", family = "Psionic" },
	{ pattern = "gate", family = "Psionic" },
	{ pattern = "time", family = "Psionic" },
	{ pattern = "tone", family = "Psionic" },
}

function RaceRegistry.getHerbAffinityFamily(herbDef: any): string?
	if not herbDef then return nil end
	local idLower = string.lower(tostring(herbDef.id or ""))
	for _, kw in ipairs(HERB_FAMILY_KEYWORDS) do
		if string.find(idLower, kw.pattern, 1, true) then return kw.family end
	end
	return FAMILY_BY_ELEMENT_HINT[tostring(herbDef.family or "")] or "Trickster"
end

RaceRegistry.getFruitAffinityFamily = RaceRegistry.getHerbAffinityFamily

-- Perceptual Oklab color blend clamped strictly inside [0.06, 0.85]
local function srgbToLin(c: number): number return if c <= 0.04045 then (c / 12.92) else (((c + 0.055) / 1.055) ^ 2.4) end

local function linToSrgb(c: number): number
	local cl = math.clamp(c, 0, 1)
	return if cl <= 0.0031308 then (cl * 12.92) else (1.055 * (cl ^ (1 / 2.4)) - 0.055)
end

local function rgbToOklab(c: Color3): (number, number, number)
	local r, g, b = srgbToLin(c.R), srgbToLin(c.G), srgbToLin(c.B)
	local l = math.max(0, 0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b) ^ (1 / 3)
	local m = math.max(0, 0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b) ^ (1 / 3)
	local s = math.max(0, 0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b) ^ (1 / 3)
	return 0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s, 1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s, 0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s
end

local function oklabToRgb(L: number, a: number, b: number): Color3
	local l_ = L + 0.3963377774 * a + 0.2158037573 * b
	local m_ = L - 0.1055613458 * a - 0.0638541728 * b
	local s_ = L - 0.0894841775 * a - 1.2914855480 * b
	local l = l_ * l_ * l_
	local m = m_ * m_ * m_
	local s = s_ * s_ * s_
	local r = linToSrgb(4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s)
	local g = linToSrgb(-1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s)
	local bl = linToSrgb(-0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s)
	return Color3.new(math.clamp(r, 0.06, 0.85), math.clamp(g, 0.06, 0.85), math.clamp(bl, 0.06, 0.85))
end

local function blendOklab(cA: Color3, cB: Color3, t: number): Color3
	local La, aa, ba = rgbToOklab(cA)
	local Lb, ab, bb = rgbToOklab(cB)
	return oklabToRgb(La + (Lb - La) * t, aa + (ab - aa) * t, ba + (bb - ba) * t)
end

local FAMILY_COLORS: { [string]: Color3 } = {
	Bulwark = Color3.fromRGB(196, 152, 82),
	Trickster = Color3.fromRGB(92, 194, 178),
	Umbral = Color3.fromRGB(132, 92, 182),
	SanguineVerdant = Color3.fromRGB(178, 72, 108),
	Cataclysm = Color3.fromRGB(212, 118, 62),
	Psionic = Color3.fromRGB(108, 162, 212),
}

local function raceHasFamily(def: RaceDef, fam: string?): boolean
	if not fam then return false end
	for _, f in ipairs(def.families) do
		if f == fam then return true end
	end
	return false
end

function RaceRegistry.computeTriTagResonance(raceId: string?, fruitFamily: string?, pathwayFamily: string?, hasDualTag: boolean?): TriTagResult
	local rDef = RaceRegistry.get(raceId)
	local matchFruit = raceHasFamily(rDef, fruitFamily)
	local matchPath = raceHasFamily(rDef, pathwayFamily)
	local fpMatch = (hasDualTag == true) or (fruitFamily ~= nil and pathwayFamily ~= nil and fruitFamily == pathwayFamily)

	if fpMatch and (matchFruit or matchPath) then
		local famCol = FAMILY_COLORS[pathwayFamily or fruitFamily or "Psionic"] or rDef.color
		return {
			tier = "SovereignTri",
			bonus = RaceRegistry.TRI_TAG_SOVEREIGN_BONUS,
			label = "[SOVEREIGN TRI-TAG +8%]",
			color = blendOklab(rDef.color, famCol, 0.45),
		}
	elseif fpMatch then
		local famCol = FAMILY_COLORS[pathwayFamily or fruitFamily or "Psionic"] or Color3.fromRGB(118, 206, 204)
		return {
			tier = "DualTag",
			bonus = RaceRegistry.TRI_TAG_DUAL_BONUS,
			label = "[DUAL-TAG RESONANCE +5%]",
			color = blendOklab(Color3.fromRGB(118, 206, 204), famCol, 0.5),
		}
	elseif matchFruit or matchPath then
		local famCol = FAMILY_COLORS[(if matchPath then pathwayFamily else fruitFamily) or "Psionic"] or rDef.color
		return {
			tier = "LineagePair",
			bonus = RaceRegistry.TRI_TAG_PAIR_BONUS,
			label = "[LINEAGE PAIR +3%]",
			color = blendOklab(rDef.color, famCol, 0.35),
		}
	end

	return {
		tier = "None",
		bonus = 0,
		label = "",
		color = Color3.fromRGB(128, 138, 156),
	}
end

export type RaceActiveBuffSpec = {
	id: string,
	name: string,
	durationSec: number,
	cooldownSec: number,
	radius: number,
	baseDamage: number,
	healPct: number,
	energyRestorePct: number,
	speedMult: number,
	dmgBonus: number,
	drBonus: number,
	postureRestore: number,
	cdRefundSec: number,
	dashRangeBonus: number,
	color: Color3,
	summary: string,
}

local ACTIVE_BUFF_SPECS: { [string]: RaceActiveBuffSpec } = {
	mortal_vanguard = {
		id = "mortal_vanguard",
		name = "Vanguard Surge",
		durationSec = 8.0,
		cooldownSec = 30.0,
		radius = 18,
		baseDamage = 28,
		healPct = 0.08,
		energyRestorePct = 0.10,
		speedMult = 1.12,
		dmgBonus = 0.18,
		drBonus = 0.10,
		postureRestore = 35,
		cdRefundSec = 0,
		dashRangeBonus = 0,
		color = Color3.fromRGB(200, 169, 104),
		summary = "Shockwave strike +18% DMG & +10% DR for 8s.",
	},
	tideborn = {
		id = "tideborn",
		name = "Tidal Shell",
		durationSec = 9.0,
		cooldownSec = 30.0,
		radius = 20,
		baseDamage = 22,
		healPct = 0.18,
		energyRestorePct = 0.15,
		speedMult = 1.18,
		dmgBonus = 0.08,
		drBonus = 0.18,
		postureRestore = 50,
		cdRefundSec = 0,
		dashRangeBonus = 0,
		color = Color3.fromRGB(75, 168, 212),
		summary = "Restores 18% HP, +18% DR & +18% speed for 9s.",
	},
	galekin = {
		id = "galekin",
		name = "Zephyr Overdrive",
		durationSec = 8.5,
		cooldownSec = 28.0,
		radius = 18,
		baseDamage = 20,
		healPct = 0.06,
		energyRestorePct = 0.25,
		speedMult = 1.32,
		dmgBonus = 0.10,
		drBonus = 0.05,
		postureRestore = 25,
		cdRefundSec = 1.5,
		dashRangeBonus = 0.25,
		color = Color3.fromRGB(104, 200, 148),
		summary = "+32% speed, +25% dash range & -1.5s CDs for 8.5s.",
	},
	seraphic = {
		id = "seraphic",
		name = "Gilded Aegis",
		durationSec = 9.0,
		cooldownSec = 32.0,
		radius = 22,
		baseDamage = 24,
		healPct = 0.22,
		energyRestorePct = 0.25,
		speedMult = 1.14,
		dmgBonus = 0.10,
		drBonus = 0.15,
		postureRestore = 60,
		cdRefundSec = 0,
		dashRangeBonus = 0,
		color = Color3.fromRGB(216, 184, 92),
		summary = "Restores 22% HP & 25% Energy, +15% DR for 9s.",
	},
	sanguine_kin = {
		id = "sanguine_kin",
		name = "Crimson Pulse",
		durationSec = 8.0,
		cooldownSec = 30.0,
		radius = 20,
		baseDamage = 30,
		healPct = 0.16,
		energyRestorePct = 0.12,
		speedMult = 1.18,
		dmgBonus = 0.16,
		drBonus = 0.08,
		postureRestore = 30,
		cdRefundSec = 0,
		dashRangeBonus = 0.10,
		color = Color3.fromRGB(184, 68, 90),
		summary = "Draining burst, +16% HP & +16% DMG for 8s.",
	},
	clockwork_automaton = {
		id = "clockwork_automaton",
		name = "Overclock Protocol",
		durationSec = 8.5,
		cooldownSec = 30.0,
		radius = 18,
		baseDamage = 26,
		healPct = 0.10,
		energyRestorePct = 0.20,
		speedMult = 1.10,
		dmgBonus = 0.12,
		drBonus = 0.22,
		postureRestore = 100,
		cdRefundSec = 2.0,
		dashRangeBonus = 0,
		color = Color3.fromRGB(196, 154, 72),
		summary = "Full posture reset, +22% DR & -2.0s CDs for 8.5s.",
	},
	astral_elf = {
		id = "astral_elf",
		name = "Starlight Resonance",
		durationSec = 8.5,
		cooldownSec = 28.0,
		radius = 22,
		baseDamage = 25,
		healPct = 0.12,
		energyRestorePct = 0.35,
		speedMult = 1.15,
		dmgBonus = 0.14,
		drBonus = 0.08,
		postureRestore = 30,
		cdRefundSec = 2.5,
		dashRangeBonus = 0.10,
		color = Color3.fromRGB(138, 156, 216),
		summary = "Restores 35% Energy, -2.5s CDs & +14% DMG for 8.5s.",
	},
	umbral_wraith = {
		id = "umbral_wraith",
		name = "Umbral Veil",
		durationSec = 8.0,
		cooldownSec = 30.0,
		radius = 20,
		baseDamage = 28,
		healPct = 0.08,
		energyRestorePct = 0.18,
		speedMult = 1.26,
		dmgBonus = 0.15,
		drBonus = 0.12,
		postureRestore = 40,
		cdRefundSec = 1.0,
		dashRangeBonus = 0.30,
		color = Color3.fromRGB(124, 104, 168),
		summary = "+26% speed, +30% dash range & +15% DMG for 8s.",
	},
}

function RaceRegistry.getActiveBuffSpec(raceId: string?): RaceActiveBuffSpec
	if typeof(raceId) == "string" and ACTIVE_BUFF_SPECS[raceId] then return ACTIVE_BUFF_SPECS[raceId] end
	return ACTIVE_BUFF_SPECS.mortal_vanguard
end

return RaceRegistry
