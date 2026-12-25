--!strict
-- Three-Sea Humanoid Sequence Potion Alchemy Registry (Seq 8 -> Seq 1)
-- Includes Per-Sea supplementary reagents, 6 Archetype Family Characteristics (Grades 8..1),
-- Boss Full-Potion pity ceilings, 3:1 transmutation constants, and Oklab perceptual vial blending.
-- Leaf module: zero internal requires.

export type ReagentMeta = {
	id: string,
	name: string,
	kind: "Phial" | "Salt" | "Characteristic",
	seaId: number,
	family: string?,
	grade: number?,
	color: Color3,
}

export type PotionRecipe = {
	targetSeq: number,
	seaReq: number,
	masteryReq: number,
	digestionReq: number,
	charGrade: number,
	charCount: number,
	phialId: string,
	phialCount: number,
	saltId: string,
	saltCount: number,
	veritCost: number,
	tarotCost: number,
	bossDropBaseRate: number,
	bossDropOuterRate: number?,
	softPity: number,
	hardPity: number,
	stationLabel: string,
}

local PotionRegistry = {}

PotionRegistry.TRANSMUTE_INPUT_COUNT = 3
PotionRegistry.TRANSMUTE_TAROT_COST = 25
PotionRegistry.BOSS_POTION_MIN_DAMAGE_SHARE = 0.10
PotionRegistry.BOSS_CONSOLATION_CHAR_CHANCE = 0.65
PotionRegistry.MOB_PHIAL_DROP_CHANCE = 0.34
PotionRegistry.MOB_SALT_DROP_CHANCE = 0.22
PotionRegistry.MOB_T3_CHAR_DROP_CHANCE = 0.08
PotionRegistry.MOB_T4_CHAR_DROP_CHANCE = 0.18

PotionRegistry.FAMILY_CHAR_NAMES = {
	Bulwark = "Bulwark Iron-Crystal",
	Trickster = "Trickster Fog-Thread",
	Umbral = "Umbral Nether-Marrow",
	SanguineVerdant = "Sanguine Verdant-Amber",
	Cataclysm = "Cataclysm Storm-Prism",
	Psionic = "Psionic Astral-Quicksilver",
} :: { [string]: string }

PotionRegistry.FAMILY_COLORS = {
	Bulwark = Color3.fromRGB(204, 152, 62),
	Trickster = Color3.fromRGB(64, 198, 186),
	Umbral = Color3.fromRGB(148, 86, 206),
	SanguineVerdant = Color3.fromRGB(204, 62, 92),
	Cataclysm = Color3.fromRGB(78, 162, 214),
	Psionic = Color3.fromRGB(196, 182, 114),
} :: { [string]: Color3 }

PotionRegistry.SUPPLEMENTARY_REAGENTS = {
	SpiritEtherPhial_S1 = {
		id = "SpiritEtherPhial_S1", name = "Spirit-Ether Phial (S1)", kind = "Phial", seaId = 1,
		color = Color3.fromRGB(112, 198, 214),
	},
	TarotSalt_S1 = {
		id = "TarotSalt_S1", name = "Stabilizing Tarot Salt (S1)", kind = "Salt", seaId = 1,
		color = Color3.fromRGB(208, 196, 162),
	},
	BacklundAetherPhial_S2 = {
		id = "BacklundAetherPhial_S2", name = "Backlund Aether Phial (S2)", kind = "Phial", seaId = 2,
		color = Color3.fromRGB(92, 168, 216),
	},
	QuicksilverTarotSalt_S2 = {
		id = "QuicksilverTarotSalt_S2", name = "Quicksilver Tarot Salt (S2)", kind = "Salt", seaId = 2,
		color = Color3.fromRGB(186, 192, 206),
	},
	SefirahStarPhial_S3 = {
		id = "SefirahStarPhial_S3", name = "Sefirah Star-Phial (S3)", kind = "Phial", seaId = 3,
		color = Color3.fromRGB(206, 178, 216),
	},
	AstralAmbrosia_S3 = {
		id = "AstralAmbrosia_S3", name = "Astral Ambrosia (S3)", kind = "Salt", seaId = 3,
		color = Color3.fromRGB(216, 184, 92),
	},
} :: { [string]: ReagentMeta }

PotionRegistry.SEQUENCE_RECIPES = {
	[8] = {
		targetSeq = 8,
		seaReq = 1,
		masteryReq = 45,
		digestionReq = 0,
		charGrade = 8,
		charCount = 1,
		phialId = "SpiritEtherPhial_S1",
		phialCount = 8,
		saltId = "TarotSalt_S1",
		saltCount = 4,
		veritCost = 50000,
		tarotCost = 0,
		bossDropBaseRate = 0.14,
		bossDropOuterRate = 0.14,
		softPity = 7,
		hardPity = 12,
		stationLabel = "#2 Old Neil",
	},
	[7] = {
		targetSeq = 7,
		seaReq = 1,
		masteryReq = 110,
		digestionReq = 0,
		charGrade = 7,
		charCount = 2,
		phialId = "SpiritEtherPhial_S1",
		phialCount = 16,
		saltId = "TarotSalt_S1",
		saltCount = 8,
		veritCost = 200000,
		tarotCost = 100,
		bossDropBaseRate = 0.09,
		bossDropOuterRate = 0.13,
		softPity = 11,
		hardPity = 16,
		stationLabel = "#2 Old Neil (Sea 1 Cap)",
	},
	[6] = {
		targetSeq = 6,
		seaReq = 2,
		masteryReq = 190,
		digestionReq = 100,
		charGrade = 6,
		charCount = 2,
		phialId = "BacklundAetherPhial_S2",
		phialCount = 18,
		saltId = "QuicksilverTarotSalt_S2",
		saltCount = 10,
		veritCost = 500000,
		tarotCost = 500,
		bossDropBaseRate = 0.08,
		bossDropOuterRate = 0.08,
		softPity = 13,
		hardPity = 20,
		stationLabel = "Sea2_00 High Apothecary",
	},
	[5] = {
		targetSeq = 5,
		seaReq = 2,
		masteryReq = 280,
		digestionReq = 100,
		charGrade = 5,
		charCount = 3,
		phialId = "BacklundAetherPhial_S2",
		phialCount = 24,
		saltId = "QuicksilverTarotSalt_S2",
		saltCount = 14,
		veritCost = 1200000,
		tarotCost = 1200,
		bossDropBaseRate = 0.06,
		bossDropOuterRate = 0.06,
		softPity = 17,
		hardPity = 25,
		stationLabel = "Sea2_00 High Apothecary",
	},
	[4] = {
		targetSeq = 4,
		seaReq = 2,
		masteryReq = 380,
		digestionReq = 100,
		charGrade = 4,
		charCount = 4,
		phialId = "BacklundAetherPhial_S2",
		phialCount = 32,
		saltId = "QuicksilverTarotSalt_S2",
		saltCount = 18,
		veritCost = 2500000,
		tarotCost = 2500,
		bossDropBaseRate = 0.045,
		bossDropOuterRate = 0.045,
		softPity = 22,
		hardPity = 32,
		stationLabel = "Sea2_00 High Apothecary (Sea 2 Cap)",
	},
	[3] = {
		targetSeq = 3,
		seaReq = 3,
		masteryReq = 460,
		digestionReq = 100,
		charGrade = 3,
		charCount = 4,
		phialId = "SefirahStarPhial_S3",
		phialCount = 36,
		saltId = "AstralAmbrosia_S3",
		saltCount = 16,
		veritCost = 4000000,
		tarotCost = 3500,
		bossDropBaseRate = 0.035,
		bossDropOuterRate = 0.035,
		softPity = 28,
		hardPity = 40,
		stationLabel = "Sea3_00 Celestial Apothecary",
	},
	[2] = {
		targetSeq = 2,
		seaReq = 3,
		masteryReq = 530,
		digestionReq = 100,
		charGrade = 2,
		charCount = 5,
		phialId = "SefirahStarPhial_S3",
		phialCount = 45,
		saltId = "AstralAmbrosia_S3",
		saltCount = 24,
		veritCost = 6500000,
		tarotCost = 5500,
		bossDropBaseRate = 0.025,
		bossDropOuterRate = 0.025,
		softPity = 36,
		hardPity = 50,
		stationLabel = "Sea3_00 Celestial Apothecary",
	},
	[1] = {
		targetSeq = 1,
		seaReq = 3,
		masteryReq = 600,
		digestionReq = 100,
		charGrade = 1,
		charCount = 6,
		phialId = "SefirahStarPhial_S3",
		phialCount = 60,
		saltId = "AstralAmbrosia_S3",
		saltCount = 35,
		veritCost = 10000000,
		tarotCost = 8500,
		bossDropBaseRate = 0.015,
		bossDropOuterRate = 0.015,
		softPity = 46,
		hardPity = 65,
		stationLabel = "Sea3_00 Celestial Apothecary (Sea 3 Cap)",
	},
} :: { [number]: PotionRecipe }

function PotionRegistry.getPotionKey(pathwayId: string, seq: number): string
	return string.format("%s_Seq%d", pathwayId, math.clamp(math.floor(seq), 1, 9))
end

function PotionRegistry.getCharReagentId(family: string, grade: number): string
	return string.format("Char_%s_G%d", family, math.clamp(math.floor(grade), 1, 8))
end

function PotionRegistry.getReagentDisplayName(reagentId: string): string
	local supp = PotionRegistry.SUPPLEMENTARY_REAGENTS[reagentId]
	if supp then
		return supp.name
	end
	local fam, gradeStr = string.match(reagentId, "^Char_([A-Za-z]+)_G(%d+)$")
	if fam and gradeStr then
		local base = PotionRegistry.FAMILY_CHAR_NAMES[fam] or (fam .. " Characteristic")
		return string.format("%s (Grade %s)", base, gradeStr)
	end
	return reagentId
end

function PotionRegistry.getSeaSequenceCeiling(seaId: number?): number
	local s = math.floor(tonumber(seaId) or 1)
	if s <= 1 then return 7 end
	if s == 2 then return 4 end
	return 1
end

-- Lower grade number == higher rarity (Sea 1 >= 7, Sea 2 >= 4, Sea 3 >= 1)
function PotionRegistry.getSeaGradeClamp(seaId: number?, grade: number): number
	local minGrade = PotionRegistry.getSeaSequenceCeiling(seaId)
	return math.clamp(math.floor(grade), minGrade, 8)
end

-- Smart-match downward when a Seq 9 player defeats an outer-rim boss (never exceeds Sea ceiling)
function PotionRegistry.resolveSmartTargetSequence(currentSeq: number, bossSeaId: number, bossMaxGrade: number?): number
	local seaCeiling = PotionRegistry.getSeaSequenceCeiling(bossSeaId)
	local cur = math.clamp(math.floor(currentSeq), 1, 9)
	local desired = math.max(seaCeiling, cur - 1)
	local bGrade = if bossMaxGrade then math.clamp(math.floor(bossMaxGrade), seaCeiling, 8) else seaCeiling
	-- Never drop a higher-tier potion than the boss's own grade cap, while matching down to what the player needs
	return math.clamp(math.max(bGrade, desired), seaCeiling, 8)
end

function PotionRegistry.getRecipe(targetSeq: number): PotionRecipe?
	return PotionRegistry.SEQUENCE_RECIPES[math.floor(targetSeq)]
end

function PotionRegistry.getEffectiveBossDropRate(targetSeq: number, pityCount: number, isOuterRim: boolean?): number
	local recipe = PotionRegistry.getRecipe(targetSeq)
	if not recipe then
		return 0
	end
	if pityCount + 1 >= recipe.hardPity then
		return 1.0
	end
	local base = if isOuterRim and recipe.bossDropOuterRate then recipe.bossDropOuterRate else recipe.bossDropBaseRate
	if pityCount >= recipe.softPity then
		local span = math.max(1, recipe.hardPity - recipe.softPity)
		local frac = math.clamp((pityCount - recipe.softPity + 1) / span, 0, 1)
		return math.clamp(base + (1.0 - base) * frac * 0.72, base, 0.96)
	end
	return base
end

-- Perceptual Oklab color blend for spinning 3D vials & ascension bursts (linear-safe [0.06, 0.85] clamp)
local function srgbToLinear(c: number): number
	if c <= 0.04045 then
		return c / 12.92
	end
	return ((c + 0.055) / 1.055) ^ 2.4
end

local function linearToSrgb(c: number): number
	local clamped = math.clamp(c, 0, 1)
	if clamped <= 0.0031308 then
		return clamped * 12.92
	end
	return 1.055 * (clamped ^ (1 / 2.4)) - 0.055
end

local function rgbToOklab(r: number, g: number, b: number): (number, number, number)
	local lr, lg, lb = srgbToLinear(r), srgbToLinear(g), srgbToLinear(b)
	local l = 0.4122214708 * lr + 0.5363325363 * lg + 0.0514459929 * lb
	local m = 0.2119034982 * lr + 0.6806995451 * lg + 0.1073969566 * lb
	local s = 0.0883024619 * lr + 0.2817188376 * lg + 0.6299787005 * lb
	local l_ = math.max(0, l) ^ (1 / 3)
	local m_ = math.max(0, m) ^ (1 / 3)
	local s_ = math.max(0, s) ^ (1 / 3)
	return
		0.2104542553 * l_ + 0.7936177850 * m_ - 0.0040720468 * s_,
		1.9779984951 * l_ - 2.4285922050 * m_ + 0.4505937099 * s_,
		0.0259040371 * l_ + 0.7827717662 * m_ - 0.8086757660 * s_
end

local function oklabToRgb(L: number, a: number, b: number): (number, number, number)
	local l_ = L + 0.3963377774 * a + 0.2158037573 * b
	local m_ = L - 0.1055613458 * a - 0.0638541728 * b
	local s_ = L - 0.0894841775 * a - 1.2914855480 * b
	local l = l_ * l_ * l_
	local m = m_ * m_ * m_
	local s = s_ * s_ * s_
	local lr = 4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s
	local lg = -1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s
	local lb = -0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s
	return
		math.clamp(linearToSrgb(lr), 0.06, 0.85),
		math.clamp(linearToSrgb(lg), 0.06, 0.85),
		math.clamp(linearToSrgb(lb), 0.06, 0.85)
end

local function parseHex(hex: string): (number, number, number)
	local clean = string.gsub(hex, "#", "")
	if #clean ~= 6 then
		return 0.75, 0.65, 0.35
	end
	local r = (tonumber(string.sub(clean, 1, 2), 16) or 192) / 255
	local g = (tonumber(string.sub(clean, 3, 4), 16) or 160) / 255
	local b = (tonumber(string.sub(clean, 5, 6), 16) or 92) / 255
	return r, g, b
end

function PotionRegistry.computeOklabVialColor(hexA: string, hexB: string, t: number): Color3
	local alpha = math.clamp(t, 0, 1)
	local r1, g1, b1 = parseHex(hexA)
	local r2, g2, b2 = parseHex(hexB)
	local L1, a1, bk1 = rgbToOklab(r1, g1, b1)
	local L2, a2, bk2 = rgbToOklab(r2, g2, b2)
	local L = L1 + (L2 - L1) * alpha
	local a = a1 + (a2 - a1) * alpha
	local b = bk1 + (bk2 - bk1) * alpha
	local r, g, bl = oklabToRgb(L, a, b)
	return Color3.new(r, g, bl)
end

return PotionRegistry
