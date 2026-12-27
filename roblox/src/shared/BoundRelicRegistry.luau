--!strict
-- 12 Boss-Drop Grade 2/1/0 Bound Relics (0.5x Rates: 15.0%-22.5%, Hard Pity: 8 Kills)
-- Grade 0-08 & 0-05 also sold inside #21 Floating Market (350 Tarots).
-- Leaf module: zero internal requires. All PBR RGB colors clamped <= 217.

export type RelicModifiers = {
	dmgDelta: number,
	pvpDmgDelta: number,
	hpMultDelta: number,
	speedDelta: number,
	energyCostMult: number,
	selfHpCostPct: number,
	drDelta: number,
	regenMultDelta: number,
	postureTakenMult: number,
	postureMaxMult: number,
	veritsBonusPct: number,
	suppressionPotencyMult: number,
	suppressionResistMult: number,
	cdMult: number,
	cdr: number,
	bonusInstinctDodges: number,
	flashStepCdDelta: number,
	dashCdDelta: number,
	lifestealPct: number,
	tuningBonusPct: number,
	postureChipBonus: number,
	grappleRange: number,
	instinctRadius: number,
	m1Speed: number,
	energyMult: number,
	counterDmg: number,
}

export type BoundRelicDef = {
	id: string,
	grade: string,
	name: string,
	sourceType: "BossDrop" | "BossOrMarket",
	bossIslandIndex: number,
	bossName: string,
	marketTarotPrice: number,
	tarotPrice: number,
	dropChance: number,
	hardPityKills: number,
	sourceLabel: string,
	buffDesc: string,
	drawbackDesc: string,
	tooltipDescription: string,
	accentColor: Color3,
	effects: { [string]: number },
	mods: RelicModifiers,
}

local BoundRelicRegistry = {}

local ZERO_MODS: RelicModifiers = {
	dmgDelta = 0,
	pvpDmgDelta = 0,
	hpMultDelta = 0,
	speedDelta = 0,
	energyCostMult = 1.0,
	selfHpCostPct = 0,
	drDelta = 0,
	regenMultDelta = 0,
	postureTakenMult = 1.0,
	postureMaxMult = 0,
	veritsBonusPct = 0,
	suppressionPotencyMult = 1.0,
	suppressionResistMult = 1.0,
	cdMult = 1.0,
	cdr = 0,
	bonusInstinctDodges = 0,
	flashStepCdDelta = 0,
	dashCdDelta = 0,
	lifestealPct = 0,
	tuningBonusPct = 0,
	postureChipBonus = 0,
	grappleRange = 0,
	instinctRadius = 0,
	m1Speed = 0,
	energyMult = 0,
	counterDmg = 0,
}

local function makeMods(patch: { [string]: number }): RelicModifiers
	local m = table.clone(ZERO_MODS) :: any
	for k, v in pairs(patch) do
		m[k] = v
	end
	return m :: RelicModifiers
end

local LIST: { BoundRelicDef } = {
	{
		id = "relic_divining_cane",
		grade = "Grade 2-105",
		name = "Inspector's Silver Compass Cane",
		sourceType = "BossDrop",
		bossIslandIndex = 1,
		bossName = "Inspector Gray",
		marketTarotPrice = 0,
		tarotPrice = 0,
		dropChance = 0.225,
		hardPityKills = 8,
		sourceLabel = "#1 Inspector Gray (22.5% · Pity 8)",
		buffDesc = "+8% M1 combo speed & +40 studs Foresight wall-sense range.",
		drawbackDesc = "-3% standard single-jump height (Air Step unaffected).",
		tooltipDescription = "Grade 2-105 Bound Relic: +8% M1 speed, +40 studs Foresight sense. Quirk: -3% jump height.",
		accentColor = Color3.fromRGB(186, 196, 212),
		effects = { m1Speed = 0.08, instinctRadius = 40, jumpDelta = -0.03 },
		mods = makeMods({ m1Speed = 0.08, instinctRadius = 40 }),
	},
	{
		id = "relic_foghorn_resonator",
		grade = "Grade 2-088",
		name = "Fog-Horn Brass Resonator",
		sourceType = "BossDrop",
		bossIslandIndex = 2,
		bossName = "Warden Marrow",
		marketTarotPrice = 0,
		tarotPrice = 0,
		dropChance = 0.220,
		hardPityKills = 8,
		sourceLabel = "#2 Warden Marrow (22.0% · Pity 8)",
		buffDesc = "+15% M1 Power Bomb knockback & +12% F-Block posture meter.",
		drawbackDesc = "Emits subtle non-vocal brass hum on Power Bombs; -3% walk speed.",
		tooltipDescription = "Grade 2-088 Bound Relic: +15% Power Bomb knockback, +12% Posture meter. Quirk: -3% walk speed.",
		accentColor = Color3.fromRGB(198, 162, 76),
		effects = { knockbackBonus = 0.15, postureMaxMult = 0.12, speedDelta = -0.03 },
		mods = makeMods({ postureMaxMult = 0.12, speedDelta = -0.03 }),
	},
	{
		id = "relic_foundry_steamcore",
		grade = "Grade 2-074",
		name = "Foundry Foreman's Steam-Core",
		sourceType = "BossDrop",
		bossIslandIndex = 3,
		bossName = "Foreman Vulcan",
		marketTarotPrice = 0,
		tarotPrice = 0,
		dropChance = 0.215,
		hardPityKills = 8,
		sourceLabel = "#3 Foreman Vulcan (21.5% · Pity 8)",
		buffDesc = "+11% Slot [3] Sword/Gun/Grapple dmg & -20% Burn duration.",
		drawbackDesc = "Vents white steam wisps; +4% Blue Energy cost on Slot [4] Pathway skills.",
		tooltipDescription = "Grade 2-074 Bound Relic: +11% Slot [3] dmg, -20% Burn. Quirk: +4% skill Energy cost.",
		accentColor = Color3.fromRGB(196, 118, 52),
		effects = { dmgDelta = 0.11, burnDurationMult = -0.20, energyCostMult = 1.04 },
		mods = makeMods({ dmgDelta = 0.11, energyCostMult = 1.04 }),
	},
	{
		id = "relic_briar_heartwood",
		grade = "Grade 2-061",
		name = "Whispering Briar Heartwood",
		sourceType = "BossDrop",
		bossIslandIndex = 4,
		bossName = "Elder Vane",
		marketTarotPrice = 0,
		tarotPrice = 0,
		dropChance = 0.205,
		hardPityKills = 8,
		sourceLabel = "#4 Elder Vane (20.5% · Pity 8)",
		buffDesc = "+18% HP regeneration & +8% Max HP.",
		drawbackDesc = "-5% resistance against Fire, Magma, and Solar Herald skills.",
		tooltipDescription = "Grade 2-061 Bound Relic: +18% HP regen, +8% Max HP. Quirk: -5% Fire/Solar resistance.",
		accentColor = Color3.fromRGB(88, 162, 92),
		effects = { regenMultDelta = 0.18, hpMultDelta = 0.08, drDelta = -0.05 },
		mods = makeMods({ regenMultDelta = 0.18, hpMultDelta = 0.08, drDelta = -0.05 }),
	},
	{
		id = "relic_archivist_quillcase",
		grade = "Grade 2-049",
		name = "Archivist's Vellum Quill-Case",
		sourceType = "BossDrop",
		bossIslandIndex = 5,
		bossName = "Dean Cole",
		marketTarotPrice = 0,
		tarotPrice = 0,
		dropChance = 0.200,
		hardPityKills = 8,
		sourceLabel = "#5 Dean Cole (20.0% · Pity 8)",
		buffDesc = "-8% Pathway (Slot [4]) cooldowns & +14% Max Blue Energy.",
		drawbackDesc = "+4% posture guard-chip taken while holding F-Block.",
		tooltipDescription = "Grade 2-049 Bound Relic: -8% CDR, +14% Max Energy. Quirk: +4% posture taken on Block.",
		accentColor = Color3.fromRGB(112, 174, 212),
		effects = { cdr = 0.08, energyMult = 0.14, postureTakenMult = 1.04 },
		mods = makeMods({ cdr = 0.08, cdMult = 0.92, energyMult = 0.14, postureTakenMult = 1.04 }),
	},
	{
		id = "relic_khamsin_hourglass",
		grade = "Grade 1-092",
		name = "White-Sand Hourglass",
		sourceType = "BossDrop",
		bossIslandIndex = 7,
		bossName = "Emir Khamsin",
		marketTarotPrice = 0,
		tarotPrice = 0,
		dropChance = 0.190,
		hardPityKills = 8,
		sourceLabel = "#7 Emir Khamsin (19.0% · Pity 8)",
		buffDesc = "-12% Dash (Q) & Air Step Energy cost + +1 Bonus Foresight (K) Dodge.",
		drawbackDesc = "-4% Max HP.",
		tooltipDescription = "Grade 1-092 Bound Relic: -12% Dash/Air Step cost, +1 Foresight Dodge. Quirk: -4% Max HP.",
		accentColor = Color3.fromRGB(208, 186, 128),
		effects = { energyCostMult = 0.94, bonusInstinctDodges = 1, hpMultDelta = -0.04 },
		mods = makeMods({ energyCostMult = 0.94, bonusInstinctDodges = 1, hpMultDelta = -0.04 }),
	},
	{
		id = "relic_puppeteer_spool",
		grade = "Grade 1-077",
		name = "Puppeteer's Red-Thread Spool",
		sourceType = "BossDrop",
		bossIslandIndex = 10,
		bossName = "Master Ren",
		marketTarotPrice = 0,
		tarotPrice = 0,
		dropChance = 0.180,
		hardPityKills = 8,
		sourceLabel = "#10 Master Ren (18.0% · Pity 8)",
		buffDesc = "+12% Frame-1 stun-buffer counter damage & +10% projectile velocity.",
		drawbackDesc = "Crimson spirit-threads trail fingers; -4% F-Block posture regen.",
		tooltipDescription = "Grade 1-077 Bound Relic: +12% counter dmg, +10% proj speed. Quirk: -4% posture regen.",
		accentColor = Color3.fromRGB(184, 52, 68),
		effects = { counterDmg = 0.12, projectileSpeed = 0.10, postureTakenMult = 1.04 },
		mods = makeMods({ counterDmg = 0.12, postureTakenMult = 1.04 }),
	},
	{
		id = "relic_voltaic_orb",
		grade = "Grade 1-063",
		name = "Storm Bishop's Voltaic Orb",
		sourceType = "BossDrop",
		bossIslandIndex = 12,
		bossName = "Bishop Vance",
		marketTarotPrice = 0,
		tarotPrice = 0,
		dropChance = 0.175,
		hardPityKills = 8,
		sourceLabel = "#12 Bishop Vance (17.5% · Pity 8)",
		buffDesc = "+13% Elemental Spirit Herb & Cataclysm damage + +12% sprint speed in storms.",
		drawbackDesc = "Crackles cobalt static every 6s; -4% Earth/Gravity resistance.",
		tooltipDescription = "Grade 1-063 Bound Relic: +13% Elemental/Cataclysm dmg, +12% storm sprint. Quirk: -4% Earth DR.",
		accentColor = Color3.fromRGB(78, 178, 214),
		effects = { dmgDelta = 0.13, speedDelta = 0.06, drDelta = -0.04 },
		mods = makeMods({ dmgDelta = 0.13, speedDelta = 0.06, drDelta = -0.04 }),
	},
	{
		id = "relic_sanguine_chalice",
		grade = "Grade 1-044",
		name = "Carmilla's Crimson Chalice",
		sourceType = "BossDrop",
		bossIslandIndex = 15,
		bossName = "Countess Carmilla",
		marketTarotPrice = 0,
		tarotPrice = 0,
		dropChance = 0.165,
		hardPityKills = 8,
		sourceLabel = "#15 Countess Carmilla (16.5% · Pity 8)",
		buffDesc = "+5.5% skill lifesteal vs bleeding/poisoned foes & +15% Night HP regen.",
		drawbackDesc = "-6% resistance against Light Elemental & Solar Herald attacks.",
		tooltipDescription = "Grade 1-044 Bound Relic: +5.5% lifesteal, +15% Night regen. Quirk: -6% Light/Solar DR.",
		accentColor = Color3.fromRGB(168, 42, 68),
		effects = { lifestealPct = 0.055, regenMultDelta = 0.15, drDelta = -0.06 },
		mods = makeMods({ lifestealPct = 0.055, regenMultDelta = 0.15, drDelta = -0.06 }),
	},
	{
		id = "relic_dimensional_keyring",
		grade = "Grade 1-029",
		name = "Skyfall Navigator's Key-Ring",
		sourceType = "BossDrop",
		bossIslandIndex = 16,
		bossName = "Navigator Clara",
		marketTarotPrice = 0,
		tarotPrice = 0,
		dropChance = 0.160,
		hardPityKills = 8,
		sourceLabel = "#16 Navigator Clara (16.0% · Pity 8)",
		buffDesc = "-1.5s Flash Step (T) cooldown & +25 studs Flash Step / Grapple range.",
		drawbackDesc = "-5% max F-Block guard meter.",
		tooltipDescription = "Grade 1-029 Bound Relic: -1.5s Flash Step CD, +25 studs range. Quirk: -5% max posture.",
		accentColor = Color3.fromRGB(118, 148, 212),
		effects = { flashStepCdDelta = -1.5, grappleRange = 25, postureMaxMult = -0.05 },
		mods = makeMods({ flashStepCdDelta = -1.5, grappleRange = 25, postureMaxMult = -0.05 }),
	},
	{
		id = "relic_blasphemy_monocle",
		grade = "Grade 0-08",
		name = "Timekeeper's Lens Shard",
		sourceType = "BossOrMarket",
		bossIslandIndex = 20,
		bossName = "Timekeeper Leo",
		marketTarotPrice = 350,
		tarotPrice = 350,
		dropChance = 0.150,
		hardPityKills = 8,
		sourceLabel = "#20A Timekeeper Leo (15.0% · Pity 8) & #21 Market (350 𝕋)",
		buffDesc = "-9% All Skill Cooldowns (Slots 1-4) & 6% Energy stolen on Perfect R-Parries.",
		drawbackDesc = "-5% passive out-of-combat HP regeneration.",
		tooltipDescription = "Grade 0-08 Bound Relic: -9% All Skill CDR, 6% Parry Energy steal. Quirk: -5% HP regen.",
		accentColor = Color3.fromRGB(168, 118, 212),
		effects = { cdr = 0.09, regenMultDelta = -0.05, parryEnergySteal = 0.06 },
		mods = makeMods({ cdr = 0.09, cdMult = 0.91, regenMultDelta = -0.05 }),
	},
	{
		id = "relic_prophecy_quill",
		grade = "Grade 0-05",
		name = "High Scribe's Prophecy Quill",
		sourceType = "BossOrMarket",
		bossIslandIndex = 20,
		bossName = "High Scribe Liam",
		marketTarotPrice = 350,
		tarotPrice = 350,
		dropChance = 0.150,
		hardPityKills = 8,
		sourceLabel = "#20B High Scribe Liam (15.0% · Pity 8) & #21 Market (350 𝕋)",
		buffDesc = "+11% All Skill Damage (Z-G) & +15% Path Tuning Gain.",
		drawbackDesc = "+6% skill Blue Energy consumption.",
		tooltipDescription = "Grade 0-05 Bound Relic: +11% Skill DMG, +15% Tuning gain. Quirk: +6% skill Energy cost.",
		accentColor = Color3.fromRGB(214, 186, 98),
		effects = { dmgDelta = 0.11, tuningBonusPct = 0.15, energyCostMult = 1.06 },
		mods = makeMods({ dmgDelta = 0.11, tuningBonusPct = 0.15, energyCostMult = 1.06 }),
	},
}

BoundRelicRegistry.ALL = LIST
BoundRelicRegistry.BY_ID = {} :: { [string]: BoundRelicDef }
BoundRelicRegistry.BY_BOSS_ISLAND = {} :: { [number]: { BoundRelicDef } }
BoundRelicRegistry.BOSS_DROP_IDS = {} :: { string }
BoundRelicRegistry.BAZAAR_IDS = {} :: { string }
BoundRelicRegistry.MARKET_IDS = BoundRelicRegistry.BAZAAR_IDS
BoundRelicRegistry.VENDOR_IDS = BoundRelicRegistry.BAZAAR_IDS
BoundRelicRegistry.PHENOMENON_IDS = {} :: { string }
BoundRelicRegistry.BY_PHENOMENON_ID = {} :: { [string]: BoundRelicDef }

for _, def in ipairs(LIST) do
	BoundRelicRegistry.BY_ID[def.id] = def
	table.insert(BoundRelicRegistry.BOSS_DROP_IDS, def.id)
	local bucket = BoundRelicRegistry.BY_BOSS_ISLAND[def.bossIslandIndex]
	if not bucket then
		bucket = {}
		BoundRelicRegistry.BY_BOSS_ISLAND[def.bossIslandIndex] = bucket
	end
	table.insert(bucket, def)
	if def.sourceType == "BossOrMarket" then
		table.insert(BoundRelicRegistry.BAZAAR_IDS, def.id)
	end
end

function BoundRelicRegistry.get(id: string?): BoundRelicDef?
	if typeof(id) ~= "string" then
		return nil
	end
	return BoundRelicRegistry.BY_ID[id]
end

function BoundRelicRegistry.getModifiers(id: string?): RelicModifiers
	local def = BoundRelicRegistry.get(id)
	return if def then def.mods else ZERO_MODS
end

function BoundRelicRegistry.getForBossIsland(islandIndex: number): { BoundRelicDef }
	return BoundRelicRegistry.BY_BOSS_ISLAND[islandIndex] or {}
end

return BoundRelicRegistry
