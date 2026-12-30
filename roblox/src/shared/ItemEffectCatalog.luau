--!strict
-- Unified Item Effects Compendium & Completeness Index (CP3B)
-- Aggregates BossAccessories (60), BoundRelics (12), RankPotions (10), AlchemicalReagents (15),
-- Slot3Weapons (39 + HarborGrappleConfig = 40), StarTempering (5), NavalShips (6), and SpecialItems (7).

local BossAccessoryRegistry = require(script.Parent:WaitForChild("BossAccessoryRegistry"))
local BoundRelicRegistry = require(script.Parent:WaitForChild("BoundRelicRegistry"))
local PotionRegistry = require(script.Parent:WaitForChild("PotionRegistry"))
local WeaponsCatalog = require(script.Parent:WaitForChild("WeaponsCatalog"))
local HarborGrappleConfig = require(script.Parent:WaitForChild("HarborGrappleConfig"))
local NavalVesselRegistry = require(script.Parent:WaitForChild("NavalVesselRegistry"))
local MasteryConfig = require(script.Parent:WaitForChild("MasteryConfig"))

export type CatalogEntry = {
	id: string,
	name: string,
	category: string,
	rarity: string,
	seaId: number?,
	sourceLabel: string?,
	dropChance: number?,
	hardPityKills: number?,
	veritPrice: number?,
	tarotPrice: number?,
	tooltipDescription: string,
	effects: { [string]: number }?,
	drawbackDesc: string?,
	raw: any,
}

export type SpecialItemDef = {
	id: string,
	name: string,
	rarity: string,
	seaId: number,
	sourceLabel: string,
	dropChance: number,
	hardPityKills: number,
	tarotPrice: number,
	accentColor: Color3,
	tooltipDescription: string,
	effects: { [string]: number },
}

local ItemEffectCatalog = {}

ItemEffectCatalog.SPECIAL_ITEMS = {
	{
		id = "naval_tarot_chest",
		name = "Naval Tarot Chest",
		rarity = "Rare",
		seaId = 1,
		sourceLabel = "Humanoid Fleet & Sea Encounter Drops",
		dropChance = 0.175,
		hardPityKills = 0,
		tarotPrice = 0,
		accentColor = Color3.fromRGB(208, 178, 86),
		tooltipDescription = "Open from Items to claim 25-65 Tarots and 1-2x Sea-matched Spirit Phials.",
		effects = { tarotMin = 25, tarotMax = 65, phialMin = 1, phialMax = 2 },
	},
	{
		id = "sealed_accessory_coffer",
		name = "Sealed Accessory Coffer",
		rarity = "Legendary",
		seaId = 1,
		sourceLabel = "High-Tier Boss Salvage / Bazaar",
		dropChance = 0.08,
		hardPityKills = 0,
		tarotPrice = 200,
		accentColor = Color3.fromRGB(168, 118, 208),
		tooltipDescription = "Crack open to roll an unowned Sea-eligible Boss Accessory (or +175 Tarots if complete).",
		effects = { fallbackTarots = 175 },
	},
	{
		id = "arcane_stat_token",
		name = "Arcane Stat Realignment Token",
		rarity = "Rare",
		seaId = 1,
		sourceLabel = "Promo Codes & Phenomenon Vaults",
		dropChance = 0.12,
		hardPityKills = 0,
		tarotPrice = 0,
		accentColor = Color3.fromRGB(98, 198, 214),
		tooltipDescription = "Grants 1 free Stat Point refund without spending 2,500 Tarots.",
		effects = { freeStatReset = 1 },
	},
	{
		id = "lineage_reroll_sigil",
		name = "Lineage Reroll Sigil",
		rarity = "Rare",
		seaId = 1,
		sourceLabel = "Promo Codes & Phenomenon Vaults",
		dropChance = 0.12,
		hardPityKills = 0,
		tarotPrice = 0,
		accentColor = Color3.fromRGB(118, 206, 152),
		tooltipDescription = "Grants 1 free equal-odds 8-Race reroll without spending 150 Tarots.",
		effects = { freeRaceReroll = 1 },
	},
	{
		id = "chronos_mastery_hourglass",
		name = "Chronos Mastery Hourglass",
		rarity = "Legendary",
		seaId = 1,
		sourceLabel = "#26 Grand Clock of Chronos / Bazaar",
		dropChance = 0.15,
		hardPityKills = 0,
		tarotPrice = 120,
		accentColor = Color3.fromRGB(214, 186, 92),
		tooltipDescription = "Grants 30m of 2.0x Mastery EXP gain across all 4 hotbar slots while online.",
		effects = { masteryMult = 2.0, durationSec = 1800 },
	},
	{
		id = "sunken_purification_candle",
		name = "Sunken Purification Candle",
		rarity = "Mythical",
		seaId = 1,
		sourceLabel = "#22 Sunken Graveyard Phenomenon",
		dropChance = 0.10,
		hardPityKills = 0,
		tarotPrice = 0,
		accentColor = Color3.fromRGB(204, 196, 182),
		tooltipDescription = "Archives current Pathway Mastery & resets slot back to Unawakened Mortal.",
		effects = { resetPathwayToMortal = 1 },
	},
	{
		id = "leviathan_brine_heart",
		name = "Leviathan Brine Heart",
		rarity = "Mythical",
		seaId = 1,
		sourceLabel = "#24 Leviathan Carcass Phenomenon",
		dropChance = 0.10,
		hardPityKills = 0,
		tarotPrice = 0,
		accentColor = Color3.fromRGB(72, 168, 208),
		tooltipDescription = "Surges +10% Rank-7 Tuning (up to 100%) and restores 100% HP & Energy.",
		effects = { tuningGainPct = 10, restoreFull = 1 },
	},
} :: { SpecialItemDef }

ItemEffectCatalog.SPECIAL_BY_ID = {} :: { [string]: SpecialItemDef }
for _, sp in ipairs(ItemEffectCatalog.SPECIAL_ITEMS) do
	ItemEffectCatalog.SPECIAL_BY_ID[sp.id] = sp
end

ItemEffectCatalog.BY_ID = {} :: { [string]: CatalogEntry }
ItemEffectCatalog.BY_CATEGORY = {
	BossAccessories = {} :: { CatalogEntry },
	BoundRelics = {} :: { CatalogEntry },
	RankPotions = {} :: { CatalogEntry },
	AlchemicalReagents = {} :: { CatalogEntry },
	Slot3Weapons = {} :: { CatalogEntry },
	StarTempering = {} :: { CatalogEntry },
	NavalShips = {} :: { CatalogEntry },
	SpecialItems = {} :: { CatalogEntry },
}
ItemEffectCatalog.ALL = {} :: { CatalogEntry }

local function register(entry: CatalogEntry)
	ItemEffectCatalog.BY_ID[entry.id] = entry
	local bucket = ItemEffectCatalog.BY_CATEGORY[entry.category]
	if bucket then table.insert(bucket, entry) end
	table.insert(ItemEffectCatalog.ALL, entry)
end

-- 1. Boss Accessories (60)
for _, acc in ipairs(BossAccessoryRegistry.ALL) do
	register({
		id = acc.id,
		name = acc.name,
		category = "BossAccessories",
		rarity = acc.rarity,
		seaId = acc.seaId,
		sourceLabel = string.format("%s (%.1f%% · Pity %d)", acc.bossName, acc.dropChance * 100, acc.hardPityKills),
		dropChance = acc.dropChance,
		hardPityKills = acc.hardPityKills,
		tooltipDescription = acc.tooltipDescription,
		effects = acc.effects,
		raw = acc,
	})
end

-- 2. Bound Relics (12)
for _, rel in ipairs(BoundRelicRegistry.ALL) do
	register({
		id = rel.id,
		name = rel.name,
		category = "BoundRelics",
		rarity = rel.grade,
		seaId = 1,
		sourceLabel = rel.sourceLabel,
		dropChance = rel.dropChance,
		hardPityKills = rel.hardPityKills,
		tarotPrice = if rel.marketTarotPrice > 0 then rel.marketTarotPrice else nil,
		tooltipDescription = rel.tooltipDescription,
		effects = rel.effects,
		drawbackDesc = rel.drawbackDesc,
		raw = rel,
	})
end

-- 3. Rank Potions (9 tiers + Distilled Arcana Cache = 10)
for seq = 9, 1, -1 do
	local eff = PotionRegistry.RANK_POTION_EFFECTS[seq]
	if eff then
		register({
			id = string.format("seq_potion_%d", seq),
			name = eff.name,
			category = "RankPotions",
			rarity = if seq <= 2 then "Mythical" elseif seq <= 4 then "Legendary" elseif seq <= 7 then "Rare" else "Uncommon",
			seaId = eff.seaReq,
			sourceLabel = if seq == 9 then "#2 Madam Clara (5,000 V|)" else string.format("Boss Full-Potion (%.1f%% · Pity %d)", eff.dropChance * 100, eff.hardPityKills),
			dropChance = eff.dropChance,
			hardPityKills = eff.hardPityKills,
			tooltipDescription = eff.tooltipDescription,
			effects = eff.effects :: { [string]: number }?,
			raw = eff,
		})
	end
end
do
	local cache = PotionRegistry.DISTILLED_ARCANA_CACHE
	register({
		id = cache.id,
		name = cache.name,
		category = "RankPotions",
		rarity = "Rare",
		seaId = 1,
		sourceLabel = "Duplicate / Cap / Mortal Smart Fallback",
		dropChance = cache.dropChance,
		hardPityKills = cache.hardPityKills,
		tooltipDescription = cache.tooltipDescription,
		effects = cache.effects :: { [string]: number }?,
		raw = cache,
	})
end

-- 4. Alchemical Reagents (15)
for _, r in ipairs(PotionRegistry.REAGENT_CATALOG) do
	register({
		id = r.id,
		name = r.name,
		category = "AlchemicalReagents",
		rarity = if r.kind == "Pouch" then "Rare" elseif r.seaId == 3 then "Mythical" elseif r.seaId == 2 then "Legendary" else "Uncommon",
		seaId = r.seaId,
		sourceLabel = if r.kind == "Pouch" then "Quest Atlas Warrant" else string.format("Humanoid Drop (%.1f%%)", r.dropChance * 100),
		dropChance = r.dropChance,
		hardPityKills = r.hardPityKills,
		tooltipDescription = r.tooltipDescription,
		effects = r.effects :: { [string]: number }?,
		raw = r,
	})
end

-- 5. Slot [3] Weapons (39) + Harbor Grapple (1) = 40
for _, wid in ipairs(WeaponsCatalog.ORDER) do
	local w = WeaponsCatalog.WEAPONS[wid] :: WeaponsCatalog.WeaponDef?
	if w then
		register({
			id = w.id,
			name = w.name,
			category = "Slot3Weapons",
			rarity = w.rarity,
			seaId = 1,
			sourceLabel = string.format("Island #%d %s Seller", w.sellerIsland, w.category),
			veritPrice = w.veritPrice,
			tarotPrice = w.tarotPrice,
			tooltipDescription = w.desc,
			effects = { baseDamage = w.baseDamage, bladeLength = w.bladeLength },
			raw = w,
		})
	end
end
register({
	id = HarborGrappleConfig.id,
	name = HarborGrappleConfig.name,
	category = "Slot3Weapons",
	rarity = "Common",
	seaId = 1,
	sourceLabel = "Island #0 / #1 Harbor Vendor (100 V|)",
	veritPrice = HarborGrappleConfig.veritPrice,
	tooltipDescription = "Single ultra-cheap brass winch grapple (0 Energy on terrain, Z Zip-Blitz, X Sky-Slam).",
	effects = {
		maxRange = HarborGrappleConfig.m1.maxRange,
		zDmg = HarborGrappleConfig.zMove.baseDamage,
		xDmg = HarborGrappleConfig.xMove.baseDamage,
	},
	raw = HarborGrappleConfig,
})

-- 6. Star-Tempering Grades (+1..+5)
for star = 1, 5 do
	local rec = MasteryConfig.TEMPER_RECIPES[star]
	if rec then
		register({
			id = string.format("star_temper_%d", star),
			name = string.format("+%d %s", star, rec.gradeName),
			category = "StarTempering",
			rarity = if star >= 5 then "Mythical" elseif star == 4 then "Legendary" elseif star == 3 then "Rare" else "Uncommon",
			seaId = rec.seaReq,
			sourceLabel = string.format("#3 Iron Foundry (Mas. %d+)", rec.masteryReq),
			veritPrice = rec.verits,
			tarotPrice = rec.tarots,
			tooltipDescription = string.format("+%d%% DMG, +%d%% Posture Chip, +%d%% Swing Speed (100%% success).", rec.bonusPct, rec.postureChipPct, rec.speedBonusPct),
			effects = {
				bonusPct = rec.bonusPct,
				postureChipPct = rec.postureChipPct,
				speedBonusPct = rec.speedBonusPct,
			},
			raw = rec,
		})
	end
end

-- 7. Naval Ships (14 bespoke niche vessels: 9 Sea 1 + 5 Sea 2-3 Horizon)
for _, v in ipairs(NavalVesselRegistry.ALL) do
	register({
		id = v.id,
		name = v.name,
		category = "NavalShips",
		rarity = if v.tarotPrice >= 110 then "Mythical" elseif v.tarotPrice >= 45 or v.hasSkyTrenchCrystal then "Legendary" elseif v.isArmed and #v.turrets >= 4 then "Rare" else "Common",
		seaId = v.seaId,
		sourceLabel = string.format("Boat Dealer (Sea %d Docks)", v.seaId),
		veritPrice = v.veritPrice,
		tarotPrice = if v.tarotPrice > 0 then v.tarotPrice else nil,
		tooltipDescription = v.desc .. " " .. v.kineticFeatureDesc,
		effects = {
			speed = v.speed,
			maxHullHp = v.maxHullHp,
			armorPct = v.armorPct,
			turretCount = #v.turrets,
			seatCount = v.seatCount,
		},
		raw = v,
	})
end

-- 8. Special Utility Items (7)
for _, sp in ipairs(ItemEffectCatalog.SPECIAL_ITEMS) do
	register({
		id = sp.id,
		name = sp.name,
		category = "SpecialItems",
		rarity = sp.rarity,
		seaId = sp.seaId,
		sourceLabel = sp.sourceLabel,
		dropChance = sp.dropChance,
		hardPityKills = sp.hardPityKills,
		tarotPrice = if sp.tarotPrice > 0 then sp.tarotPrice else nil,
		tooltipDescription = sp.tooltipDescription,
		effects = sp.effects,
		raw = sp,
	})
end

function ItemEffectCatalog.get(id: string?): CatalogEntry?
	if typeof(id) ~= "string" then return nil end
	return ItemEffectCatalog.BY_ID[id]
end

function ItemEffectCatalog.getSpecial(id: string?): SpecialItemDef?
	if typeof(id) ~= "string" then return nil end
	return ItemEffectCatalog.SPECIAL_BY_ID[id]
end

function ItemEffectCatalog.getByCategory(category: string): { CatalogEntry } return ItemEffectCatalog.BY_CATEGORY[category] or {} end

local EXPECTED_COUNTS = {
	BossAccessories = 60,
	BoundRelics = 12,
	RankPotions = 10,
	AlchemicalReagents = 15,
	Slot3Weapons = 40,
	StarTempering = 5,
	NavalShips = 14,
	SpecialItems = 7,
}

function ItemEffectCatalog.validateCompleteness(): (boolean, { string })
	local errors: { string } = {}
	for cat, expected in pairs(EXPECTED_COUNTS :: { [string]: number }) do
		local got = #(ItemEffectCatalog.BY_CATEGORY[cat] or {})
		if got ~= expected then table.insert(errors, string.format("%s expected %d, got %d", cat, expected, got)) end
	end
	local seen: { [string]: boolean } = {}
	for _, e in ipairs(ItemEffectCatalog.ALL) do
		if seen[e.id] then table.insert(errors, "Duplicate catalog id: " .. e.id) end
		seen[e.id] = true
		if typeof(e.tooltipDescription) ~= "string" or #e.tooltipDescription == 0 then table.insert(errors, "Empty tooltipDescription on " .. e.id) end
	end
	return #errors == 0, errors
end

return ItemEffectCatalog
