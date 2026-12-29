--!strict
-- Three-Sea Humanoid Rank Potion Alchemy Registry (Seq 8 -> Seq 1)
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
	targetRank: number,
	seaReq: number,
	masteryReq: number,
	tuningReq: number,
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
PotionRegistry.BOSS_CONSOLATION_CHAR_CHANCE = 0.50
PotionRegistry.MOB_PHIAL_DROP_CHANCE = 0.35
PotionRegistry.MOB_PHIAL_T34_DROP_CHANCE = 0.45
PotionRegistry.MOB_SALT_DROP_CHANCE = 0.25
PotionRegistry.MOB_SALT_T4_DROP_CHANCE = 0.375
PotionRegistry.MOB_T3_CHAR_DROP_CHANCE = 0.15
PotionRegistry.MOB_T4_CHAR_DROP_CHANCE = 0.275
PotionRegistry.PHIAL_SIP_COOLDOWN_SEC = 30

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
		id = "SpiritEtherPhial_S1",
		name = "Spirit-Ether Phial (S1)",
		kind = "Phial",
		seaId = 1,
		color = Color3.fromRGB(112, 198, 214),
	},
	TarotSalt_S1 = {
		id = "TarotSalt_S1",
		name = "Stabilizing Tarot Salt (S1)",
		kind = "Salt",
		seaId = 1,
		color = Color3.fromRGB(208, 196, 162),
	},
	HighHarborPhial_S2 = {
		id = "HighHarborPhial_S2",
		name = "Grand Port Aether Phial (S2)",
		kind = "Phial",
		seaId = 2,
		color = Color3.fromRGB(92, 168, 216),
	},
	QuicksilverTarotSalt_S2 = {
		id = "QuicksilverTarotSalt_S2",
		name = "Quicksilver Tarot Salt (S2)",
		kind = "Salt",
		seaId = 2,
		color = Color3.fromRGB(186, 192, 206),
	},
	StarlightPhial_S3 = {
		id = "StarlightPhial_S3",
		name = "Starlight Star-Phial (S3)",
		kind = "Phial",
		seaId = 3,
		color = Color3.fromRGB(206, 178, 216),
	},
	AstralAmbrosia_S3 = {
		id = "AstralAmbrosia_S3",
		name = "Astral Ambrosia (S3)",
		kind = "Salt",
		seaId = 3,
		color = Color3.fromRGB(216, 184, 92),
	},
} :: { [string]: ReagentMeta }

PotionRegistry.RANK_RECIPES = {
	[8] = {
		targetRank = 8,
		seaReq = 1,
		masteryReq = 45,
		tuningReq = 0,
		charGrade = 8,
		charCount = 1,
		phialId = "SpiritEtherPhial_S1",
		phialCount = 8,
		saltId = "TarotSalt_S1",
		saltCount = 4,
		veritCost = 50000,
		tarotCost = 0,
		bossDropBaseRate = 0.225,
		bossDropOuterRate = 0.225,
		softPity = 4,
		hardPity = 6,
		stationLabel = "#2 Alchemist Reid",
	},
	[7] = {
		targetRank = 7,
		seaReq = 1,
		masteryReq = 110,
		tuningReq = 0,
		charGrade = 7,
		charCount = 2,
		phialId = "SpiritEtherPhial_S1",
		phialCount = 16,
		saltId = "TarotSalt_S1",
		saltCount = 8,
		veritCost = 200000,
		tarotCost = 100,
		bossDropBaseRate = 0.16,
		bossDropOuterRate = 0.20,
		softPity = 5,
		hardPity = 8,
		stationLabel = "#2 Alchemist Reid (Sea 1 Cap)",
	},
	[6] = {
		targetRank = 6,
		seaReq = 2,
		masteryReq = 190,
		tuningReq = 100,
		charGrade = 6,
		charCount = 2,
		phialId = "HighHarborPhial_S2",
		phialCount = 18,
		saltId = "QuicksilverTarotSalt_S2",
		saltCount = 10,
		veritCost = 500000,
		tarotCost = 500,
		bossDropBaseRate = 0.15,
		bossDropOuterRate = 0.15,
		softPity = 5,
		hardPity = 8,
		stationLabel = "Sea2_00 High Apothecary",
	},
	[5] = {
		targetRank = 5,
		seaReq = 2,
		masteryReq = 280,
		tuningReq = 100,
		charGrade = 5,
		charCount = 3,
		phialId = "HighHarborPhial_S2",
		phialCount = 24,
		saltId = "QuicksilverTarotSalt_S2",
		saltCount = 14,
		veritCost = 1200000,
		tarotCost = 1200,
		bossDropBaseRate = 0.125,
		bossDropOuterRate = 0.125,
		softPity = 7,
		hardPity = 10,
		stationLabel = "Sea2_00 High Apothecary",
	},
	[4] = {
		targetRank = 4,
		seaReq = 2,
		masteryReq = 380,
		tuningReq = 100,
		charGrade = 4,
		charCount = 4,
		phialId = "HighHarborPhial_S2",
		phialCount = 32,
		saltId = "QuicksilverTarotSalt_S2",
		saltCount = 18,
		veritCost = 2500000,
		tarotCost = 2500,
		bossDropBaseRate = 0.10,
		bossDropOuterRate = 0.10,
		softPity = 8,
		hardPity = 12,
		stationLabel = "Sea2_00 High Apothecary (Sea 2 Cap)",
	},
	[3] = {
		targetRank = 3,
		seaReq = 3,
		masteryReq = 460,
		tuningReq = 100,
		charGrade = 3,
		charCount = 4,
		phialId = "StarlightPhial_S3",
		phialCount = 36,
		saltId = "AstralAmbrosia_S3",
		saltCount = 16,
		veritCost = 4000000,
		tarotCost = 3500,
		bossDropBaseRate = 0.09,
		bossDropOuterRate = 0.09,
		softPity = 8,
		hardPity = 12,
		stationLabel = "Sea3_00 Celestial Apothecary",
	},
	[2] = {
		targetRank = 2,
		seaReq = 3,
		masteryReq = 530,
		tuningReq = 100,
		charGrade = 2,
		charCount = 5,
		phialId = "StarlightPhial_S3",
		phialCount = 45,
		saltId = "AstralAmbrosia_S3",
		saltCount = 24,
		veritCost = 6500000,
		tarotCost = 5500,
		bossDropBaseRate = 0.075,
		bossDropOuterRate = 0.075,
		softPity = 10,
		hardPity = 14,
		stationLabel = "Sea3_00 Celestial Apothecary",
	},
	[1] = {
		targetRank = 1,
		seaReq = 3,
		masteryReq = 600,
		tuningReq = 100,
		charGrade = 1,
		charCount = 6,
		phialId = "StarlightPhial_S3",
		phialCount = 60,
		saltId = "AstralAmbrosia_S3",
		saltCount = 35,
		veritCost = 10000000,
		tarotCost = 8500,
		bossDropBaseRate = 0.06,
		bossDropOuterRate = 0.06,
		softPity = 12,
		hardPity = 18,
		stationLabel = "Sea3_00 Celestial Apothecary (Sea 3 Cap)",
	},
} :: { [number]: PotionRecipe }

-- Section 4: All 9 Rank Potion Tiers + Distilled Arcana Cache Smart Fallback
PotionRegistry.RANK_POTION_EFFECTS = {
	[9] = {
		seq = 9,
		name = "Rank 9 Starter Potion",
		seaReq = 1,
		m1Potency = 1.00,
		dropChance = 1.0,
		hardPityKills = 0,
		effects = { m1Potency = 1.00, unlocksZ = 1, unlocksX = 1 },
		tooltipDescription = "Awakens Unawakened Mortal at Madam Clara (#2) for 5,000 V|. Unlocks [Z] & [X] and 1.00x Passive M1 Modifier.",
	},
	[8] = {
		seq = 8,
		name = "Rank 8 Advancement Potion",
		seaReq = 1,
		m1Potency = 1.06,
		dropChance = 0.225,
		hardPityKills = 6,
		effects = { m1Potency = 1.06, unlocksC = 1, zEvolution = 0.12 },
		tooltipDescription = "Unlocks [C], evolves [Z]->[Z+] (+12% hitbox/speed), 1.06x M1 Modifier, Seq 8 Presence Authority.",
	},
	[7] = {
		seq = 7,
		name = "Rank 7 Apex Potion (Sea 1 Cap)",
		seaReq = 1,
		m1Potency = 1.14,
		dropChance = 0.16,
		hardPityKills = 8,
		effects = { m1Potency = 1.14, unlocksV = 1, unlocksTuning = 1 },
		tooltipDescription = "Unlocks [V] apex skill, 1.14x M1 Modifier, Tuning Tuning meter, Seq 7 Presence Authority & Sea 2 gate.",
	},
	[6] = {
		seq = 6,
		name = "Rank 6 Potion (Sea 2)",
		seaReq = 2,
		m1Potency = 1.22,
		dropChance = 0.15,
		hardPityKills = 8,
		effects = { m1Potency = 1.22, unlocksF = 1, xEvolution = 1 },
		tooltipDescription = "Unlocks [F] traversal/flight, evolves [X]->[X+], 1.22x M1 Modifier, Seq 6 Presence Authority.",
	},
	[5] = {
		seq = 5,
		name = "Rank 5 Potion (Sea 2)",
		seaReq = 2,
		m1Potency = 1.30,
		dropChance = 0.125,
		hardPityKills = 10,
		effects = { m1Potency = 1.30, unlocksG = 1, cEvolution = 1 },
		tooltipDescription = "Unlocks [G] Giant Heavy Domain, evolves [C]->[C+], 1.30x M1 Modifier.",
	},
	[4] = {
		seq = 4,
		name = "Rank 4 Demigod Potion (Sea 2 Cap)",
		seaReq = 2,
		m1Potency = 1.40,
		dropChance = 0.10,
		hardPityKills = 12,
		effects = { m1Potency = 1.40, spiritHpResist = 0.10, suppressionPotencyBonus = 0.15 },
		tooltipDescription = "Incomplete Mythical Demigod: +10% Spirit/HP resist, +15% Suppression potency, 1.40x M1 Modifier & Sea 3 gate.",
	},
	[3] = {
		seq = 3,
		name = "Rank 3 Saint Potion (Sea 3)",
		seaReq = 3,
		m1Potency = 1.48,
		dropChance = 0.09,
		hardPityKills = 12,
		effects = { m1Potency = 1.48, vfVelocityBonus = 0.20 },
		tooltipDescription = "Evolves [V]->[V+] and [F]->[F+] (+20% velocity), 1.48x M1 Modifier, Saint Oklab Fresnel rim.",
	},
	[2] = {
		seq = 2,
		name = "Rank 2 Angel Potion (Sea 3)",
		seaReq = 3,
		m1Potency = 1.56,
		dropChance = 0.075,
		hardPityKills = 14,
		effects = { m1Potency = 1.56, gRadiusBonus = 0.18, slowImmune = 0.25 },
		tooltipDescription = "Evolves [G]->[G+] (+18% radius), 1.56x M1 Modifier, +25% movement slow resistance.",
	},
	[1] = {
		seq = 1,
		name = "Rank 1 Arch-Rank Potion (Sea 3 Apex)",
		seaReq = 3,
		m1Potency = 1.65,
		dropChance = 0.06,
		hardPityKills = 18,
		effects = { m1Potency = 1.65, unlocksArchTitle = 1, sovereignTrail = 1 },
		tooltipDescription = "Player Apex: 1.65x M1 Modifier, colored Arch-Rank title (#033-#062), max public Presence Authority.",
	},
}

PotionRegistry.DISTILLED_ARCANA_CACHE = {
	id = "distilled_arcana_cache",
	name = "Distilled Arcana Cache",
	seaId = 1,
	tarotRanges = {
		[1] = { min = 75, max = 200 },
		[2] = { min = 250, max = 450 },
		[3] = { min = 500, max = 900 },
	},
	dropChance = 1.0,
	hardPityKills = 0,
	effects = { charCount = 2, tarotBonusMin = 75, tarotBonusMax = 900 },
	tooltipDescription = "Smart fallback on duplicate/cap/mortal Boss Full-Potion roll: +2x Sea-grade matching Characteristics + Tarots (S1: 75-200, S2: 250-450, S3: 500-900).",
}

-- Section 5: Complete 15 Alchemical Reagents & Quest Reagent Pouches
PotionRegistry.REAGENT_CATALOG = {
	{
		id = "SpiritEtherPhial_S1",
		name = "Spirit-Ether Phial (S1)",
		kind = "Phial",
		seaId = 1,
		dropChance = 0.35,
		hardPityKills = 0,
		sipEnergyPct = 0.50,
		effects = { sipEnergyPct = 0.50, brewTier = 1 },
		tooltipDescription = "S1 solvent (8x Seq 8, 16x Seq 7). Out-of-combat sip restores 50% Max Blue Energy (30s CD).",
	},
	{
		id = "HighHarborPhial_S2",
		name = "Grand Port Aether Phial (S2)",
		kind = "Phial",
		seaId = 2,
		dropChance = 0.35,
		hardPityKills = 0,
		sipEnergyPct = 0.75,
		effects = { sipEnergyPct = 0.75, brewTier = 2 },
		tooltipDescription = "S2 solvent (18x-32x Seq 6-4). Out-of-combat sip restores 75% Max Blue Energy (30s CD).",
	},
	{
		id = "StarlightPhial_S3",
		name = "Starlight Star-Phial (S3)",
		kind = "Phial",
		seaId = 3,
		dropChance = 0.35,
		hardPityKills = 0,
		sipEnergyPct = 1.00,
		effects = { sipEnergyPct = 1.00, oocHpRegenBonus = 0.10 },
		tooltipDescription = "S3 solvent (36x-60x Seq 3-1). Out-of-combat sip restores 100% Energy + 10% OOC HP regen (60s).",
	},
	{
		id = "TarotSalt_S1",
		name = "Stabilizing Tarot Salt (S1)",
		kind = "Salt",
		seaId = 1,
		dropChance = 0.25,
		hardPityKills = 0,
		tuningBuffPct = 0.15,
		tuningDurationSec = 900,
		consumeQty = 2,
		effects = { tuningBuffPct = 0.15, durationSec = 900 },
		tooltipDescription = "S1 stabilizer (4x Seq 8, 8x Seq 7). 2x Salts grant +15% Seq-7 Tuning Tuning gain for 15m.",
	},
	{
		id = "QuicksilverTarotSalt_S2",
		name = "Quicksilver Tarot Salt (S2)",
		kind = "Salt",
		seaId = 2,
		dropChance = 0.25,
		hardPityKills = 0,
		tuningBuffPct = 0.20,
		tuningDurationSec = 1200,
		consumeQty = 2,
		effects = { tuningBuffPct = 0.20, durationSec = 1200 },
		tooltipDescription = "S2 stabilizer (10x-18x Seq 6-4). 2x Salts grant +20% Tuning gain for 20m.",
	},
	{
		id = "AstralAmbrosia_S3",
		name = "Astral Ambrosia (S3)",
		kind = "Salt",
		seaId = 3,
		dropChance = 0.25,
		hardPityKills = 0,
		tuningBuffPct = 0.25,
		tuningDurationSec = 1500,
		consumeQty = 1,
		effects = { tuningBuffPct = 0.25, durationSec = 1500 },
		tooltipDescription = "S3 catalyst (16x-35x Seq 3-1 & Race V4). 1x grants +25% Tuning gain for 25m.",
	},
	{
		id = "Char_Bulwark",
		name = "Bulwark Iron-Crystal (G8..G1)",
		kind = "Characteristic",
		seaId = 1,
		dropChance = 0.15,
		hardPityKills = 0,
		effects = { familyIndex = 1, transmuteInput = 3 },
		tooltipDescription = "Soul catalyst for Dusk Colossus, War Marshal, Forge Savant, Iron Orator & Law Arbiter.",
	},
	{
		id = "Char_Trickster",
		name = "Trickster Fog-Thread (G8..G1)",
		kind = "Characteristic",
		seaId = 1,
		dropChance = 0.15,
		hardPityKills = 0,
		effects = { familyIndex = 2, transmuteInput = 3 },
		tooltipDescription = "Soul catalyst for Seer of Fog, Chronos Weaver, Rift Walker, Fate Spinner & Mirage Dancer.",
	},
	{
		id = "Char_Umbral",
		name = "Umbral Nether-Marrow (G8..G1)",
		kind = "Characteristic",
		seaId = 1,
		dropChance = 0.15,
		hardPityKills = 0,
		effects = { familyIndex = 3, transmuteInput = 3 },
		tooltipDescription = "Soul catalyst for Nocturne Veil, Penitent Shade, Pale Ferryman, Shadow Sovereign & Bound Wraith.",
	},
	{
		id = "Char_SanguineVerdant",
		name = "Sanguine Verdant-Amber (G8..G1)",
		kind = "Characteristic",
		seaId = 1,
		dropChance = 0.15,
		hardPityKills = 0,
		effects = { familyIndex = 4, transmuteInput = 3 },
		tooltipDescription = "Soul catalyst for Crimson Lunar, Verdant Matron, Thorn Penitent & Abyssal Maw.",
	},
	{
		id = "Char_Cataclysm",
		name = "Cataclysm Storm-Prism (G8..G1)",
		kind = "Characteristic",
		seaId = 1,
		dropChance = 0.15,
		hardPityKills = 0,
		effects = { familyIndex = 5, transmuteInput = 3 },
		tooltipDescription = "Soul catalyst for Tempest Sovereign, Solar Herald, Calamity Witch, Ash Nomad & Star Magistrate.",
	},
	{
		id = "Char_Psionic",
		name = "Psionic Astral-Quicksilver (G8..G1)",
		kind = "Characteristic",
		seaId = 1,
		dropChance = 0.15,
		hardPityKills = 0,
		effects = { familyIndex = 6, transmuteInput = 3 },
		tooltipDescription = "Soul catalyst for Mind Architect, Ivory Scholar, Arcane Hermit, Soul Broker, Gilded Miser & Waking Dreamer.",
	},
	{
		id = "IslandQuestReagentPouch_Q34",
		name = "Island Quest Reagent Pouch (Q3/Q4)",
		kind = "Pouch",
		seaId = 1,
		dropChance = 0.25,
		hardPityKills = 0,
		effects = { phialMin = 2, phialMax = 3, saltMin = 1, saltMax = 2, charRoll = 0.25 },
		tooltipDescription = "Q3/Q4 Atlas pouch: 2-3x Phials + 1-2x Salts + 25.0% roll for 1x island-matched Characteristic.",
	},
	{
		id = "IslandQuestReagentPouch_Q5",
		name = "Boss Warrant Reagent Pouch (Q5)",
		kind = "Pouch",
		seaId = 1,
		dropChance = 0.50,
		hardPityKills = 0,
		effects = { phialMin = 2, phialMax = 3, saltMin = 1, saltMax = 2, charRoll = 0.50 },
		tooltipDescription = "Q5 Boss Warrant pouch: 2-3x Phials + 1-2x Salts + 50.0% roll for 1x island-matched Characteristic.",
	},
	{
		id = "ApexCharacteristicCache",
		name = "Apex Multi-Family Characteristic Cache",
		kind = "Pouch",
		seaId = 1,
		dropChance = 1.0,
		hardPityKills = 0,
		effects = { guaranteedMatchingChar = 1, phials = 4, salts = 2 },
		tooltipDescription = "Finale Warrant reward (#20/#26/Sea2_14/Sea3_12): 1x guaranteed active-Pathway Characteristic + 4x Phials + 2x Salts.",
	},
}

function PotionRegistry.getPotionKey(pathwayId: string, seq: number): string return string.format("%s_Seq%d", pathwayId, math.clamp(math.floor(seq), 1, 9)) end

function PotionRegistry.getCharReagentId(family: string, grade: number): string return string.format("Char_%s_G%d", family, math.clamp(math.floor(grade), 1, 8)) end

function PotionRegistry.getReagentDisplayName(reagentId: string): string
	local supp = PotionRegistry.SUPPLEMENTARY_REAGENTS[reagentId]
	if supp then return supp.name end
	local fam, gradeStr = string.match(reagentId, "^Char_([A-Za-z]+)_G(%d+)$")
	if fam and gradeStr then
		local base = PotionRegistry.FAMILY_CHAR_NAMES[fam] or (fam .. " Characteristic")
		return string.format("%s (Grade %s)", base, gradeStr)
	end
	return reagentId
end

function PotionRegistry.getSeaRankCeiling(seaId: number?): number
	local s = math.floor(tonumber(seaId) or 1)
	if s <= 1 then return 7 end
	if s == 2 then return 4 end
	return 1
end

-- Lower grade number == higher rarity (Sea 1 >= 7, Sea 2 >= 4, Sea 3 >= 1)
function PotionRegistry.getSeaGradeClamp(seaId: number?, grade: number): number
	local minGrade = PotionRegistry.getSeaRankCeiling(seaId)
	return math.clamp(math.floor(grade), minGrade, 8)
end

-- Smart-match downward when a Seq 9 player defeats an outer-rim boss (never exceeds Sea ceiling)
function PotionRegistry.resolveSmartTargetRank(currentSeq: number, bossSeaId: number, bossMaxGrade: number?): number
	local seaCeiling = PotionRegistry.getSeaRankCeiling(bossSeaId)
	local cur = math.clamp(math.floor(currentSeq), 1, 9)
	local desired = math.max(seaCeiling, cur - 1)
	local bGrade = if bossMaxGrade then math.clamp(math.floor(bossMaxGrade), seaCeiling, 8) else seaCeiling
	-- Never drop a higher-tier potion than the boss's own grade cap, while matching down to what the player needs
	return math.clamp(math.max(bGrade, desired), seaCeiling, 8)
end

function PotionRegistry.getRecipe(targetRank: number): PotionRecipe? return PotionRegistry.RANK_RECIPES[math.floor(targetRank)] end

function PotionRegistry.getEffectiveBossDropRate(targetRank: number, pityCount: number, isOuterRim: boolean?): number
	local recipe = PotionRegistry.getRecipe(targetRank)
	if not recipe then return 0 end
	if pityCount + 1 >= recipe.hardPity then return 1.0 end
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
	if c <= 0.04045 then return c / 12.92 end
	return ((c + 0.055) / 1.055) ^ 2.4
end

local function linearToSrgb(c: number): number
	local clamped = math.clamp(c, 0, 1)
	if clamped <= 0.0031308 then return clamped * 12.92 end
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
	return 0.2104542553 * l_ + 0.7936177850 * m_ - 0.0040720468 * s_, 1.9779984951 * l_ - 2.4285922050 * m_ + 0.4505937099 * s_, 0.0259040371 * l_ + 0.7827717662 * m_ - 0.8086757660 * s_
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
	return math.clamp(linearToSrgb(lr), 0.06, 0.85), math.clamp(linearToSrgb(lg), 0.06, 0.85), math.clamp(linearToSrgb(lb), 0.06, 0.85)
end

local function parseHex(hex: string): (number, number, number)
	local clean = string.gsub(hex, "#", "")
	if #clean ~= 6 then return 0.75, 0.65, 0.35 end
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
