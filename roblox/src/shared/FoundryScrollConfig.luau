--!strict
-- Foundry Temper Scrolls & Weapon Inscription Keystones (Linear Progression)
-- Leaf module (zero internal requires).
-- Craft costs use Humanoid Contraband + Verits/Tarots ONLY (ZERO creature/sea-monster parts).
-- Progression: 10 crafts of a tier unlock the next tier (Iron-Press -> Aether-Foil -> Sovereign-Seal).
-- Rare+ scrolls (Aether-Foil, Sovereign-Seal) require Star-Tempering >= +1 on the target weapon.

export type ScrollTierId = "iron_press" | "aether_foil" | "sovereign_seal"

export type ScrollTierDef = {
	id: ScrollTierId,
	name: string,
	rarity: "Common" | "Rare" | "Mythical",
	affixCount: number,
	keystoneChance: number,
	minTemperRequired: number,
	prevTierId: ScrollTierId?,
	prevTierCraftsRequired: number,
	veritCost: number,
	tarotCost: number,
	contrabandItemId: string,
	contrabandCost: number,
	affixMinRoll: number,
	affixMaxRoll: number,
	desc: string,
}

export type AffixId = "Agile" | "Piercing" | "Vanguard" | "Duelist" | "Siphon" | "Leech"

export type AffixDef = {
	id: AffixId,
	label: string,
	statKey: string,
	baseValue: number,
	desc: string,
}

export type KeystoneId = "CounterweightGrip" | "MasterworkEscapement" | "UnbreakablePoise" | "HeavyCaliber" | "Hairtrigger"

export type KeystoneDef = {
	id: KeystoneId,
	label: string,
	desc: string,
	hybridPrimaryRatio: number?,
	hybridWeaponRatio: number?,
	cdrBonus: number?,
	drBonus: number?,
	weaponDmgBonus: number?,
	gunDmgBonus: number?,
	m1SpeedDelta: number?,
	postureMaxMult: number?,
	postureTakenMult: number?,
	postureChipPct: number?,
	dashCdDelta: number?,
	flashStepCdDelta: number?,
}

export type WeaponInscription = {
	affixes: { [string]: number },
	keystone: string?,
}

export type InscriptionMods = {
	cdr: number,
	speedDelta: number,
	postureChipPct: number,
	weaponDmg: number,
	gunDmg: number,
	passiveDr: number,
	flatHp: number,
	postureMaxMult: number,
	postureTakenMult: number,
	pvpDmgDelta: number,
	m1SpeedDelta: number,
	energyRegenMultDelta: number,
	pathwayDmg: number,
	lifestealPct: number,
	hpRegenMultDelta: number,
	dashCdDelta: number,
	flashStepCdDelta: number,
	hasCounterweightGrip: boolean,
	hybridPrimaryRatio: number,
	hybridWeaponRatio: number,
}

local FoundryScrollConfig = {}

FoundryScrollConfig.CRAFTS_TO_UNLOCK_NEXT = 10
FoundryScrollConfig.SCROLL_ORDER = {
	"iron_press",
	"aether_foil",
	"sovereign_seal",
} :: { ScrollTierId }

FoundryScrollConfig.SCROLL_TIERS = {
	iron_press = {
		id = "iron_press",
		name = "Iron-Press Scroll",
		rarity = "Common",
		affixCount = 3,
		keystoneChance = 0.0,
		minTemperRequired = 0,
		prevTierId = nil,
		prevTierCraftsRequired = 0,
		veritCost = 18000,
		tarotCost = 0,
		contrabandItemId = "contraband_smuggler_stamp",
		contrabandCost = 2,
		affixMinRoll = 0.80,
		affixMaxRoll = 1.10,
		desc = "Inscribes 3 foundry affixes onto any owned weapon. Craft 10 to unlock Aether-Foil Scrolls.",
	},
	aether_foil = {
		id = "aether_foil",
		name = "Aether-Foil Scroll",
		rarity = "Rare",
		affixCount = 5,
		keystoneChance = 0.25,
		minTemperRequired = 1,
		prevTierId = "iron_press",
		prevTierCraftsRequired = 10,
		veritCost = 65000,
		tarotCost = 35,
		contrabandItemId = "contraband_cipher_ledger",
		contrabandCost = 3,
		affixMinRoll = 0.95,
		affixMaxRoll = 1.30,
		desc = "Inscribes 5 affixes with a 25% Keystone chance. Requires +1 Star-Tempering and 10 Iron-Press crafts.",
	},
	sovereign_seal = {
		id = "sovereign_seal",
		name = "Sovereign-Seal Scroll",
		rarity = "Mythical",
		affixCount = 7,
		keystoneChance = 1.0,
		minTemperRequired = 1,
		prevTierId = "aether_foil",
		prevTierCraftsRequired = 10,
		veritCost = 185000,
		tarotCost = 120,
		contrabandItemId = "contraband_admiralty_wax",
		contrabandCost = 4,
		affixMinRoll = 1.15,
		affixMaxRoll = 1.50,
		desc = "Inscribes 7 high-roll affixes and guarantees 1 Keystone. Requires +1 Star-Tempering and 10 Aether-Foil crafts.",
	},
} :: { [string]: ScrollTierDef }

FoundryScrollConfig.AFFIX_ORDER = {
	"Agile",
	"Piercing",
	"Vanguard",
	"Duelist",
	"Siphon",
	"Leech",
} :: { AffixId }

FoundryScrollConfig.AFFIXES = {
	Agile = {
		id = "Agile",
		label = "Agile",
		statKey = "cdr_and_speed",
		baseValue = 0.025, -- 2.5% CDR scaled by roll; also adds movement speed
		desc = "Shortens ability cooldowns and lightens footwork.",
	},
	Piercing = {
		id = "Piercing",
		label = "Piercing",
		statKey = "posture_chip_and_dmg",
		baseValue = 0.035, -- +3.5% weapon dmg + posture chip
		desc = "Increases weapon armor penetration and guard posture chip.",
	},
	Vanguard = {
		id = "Vanguard",
		label = "Vanguard",
		statKey = "dr_and_hp",
		baseValue = 0.025, -- +2.5% DR scaled inside global 0.45 cap + flat HP
		desc = "Bolsters passive damage resistance and max health.",
	},
	Duelist = {
		id = "Duelist",
		label = "Duelist",
		statKey = "pvp_and_m1",
		baseValue = 0.03, -- +3% PvP/weapon edge + M1 tempo
		desc = "Refines duel cadence, PvP precision, and M1 strike speed.",
	},
	Siphon = {
		id = "Siphon",
		label = "Siphon",
		statKey = "energy_and_pathway",
		baseValue = 0.05, -- +5% energy regen + pathway dmg boost
		desc = "Draws ambient focus back faster and lifts Pathway potency.",
	},
	Leech = {
		id = "Leech",
		label = "Leech",
		statKey = "lifesteal_and_regen",
		baseValue = 0.015, -- +1.5% lifesteal + HP regen
		desc = "Restores vitality on clean strikes.",
	},
} :: { [string]: AffixDef }

FoundryScrollConfig.KEYSTONE_ORDER = {
	"CounterweightGrip",
	"MasterworkEscapement",
	"UnbreakablePoise",
	"HeavyCaliber",
	"Hairtrigger",
} :: { KeystoneId }

FoundryScrollConfig.KEYSTONES = {
	CounterweightGrip = {
		id = "CounterweightGrip",
		label = "Counterweight Grip",
		desc = "Balances weapon hits using 40% max(Melee, Spirituality) + 60% Sword/Gun.",
		hybridPrimaryRatio = 0.40,
		hybridWeaponRatio = 0.60,
		weaponDmgBonus = 0.04,
	},
	MasterworkEscapement = {
		id = "MasterworkEscapement",
		label = "Masterwork Escapement",
		desc = "Precision clockwork timing grants +6% CDR and tighter Flash Step / Dash recovery (within caps).",
		cdrBonus = 0.06,
		dashCdDelta = -0.18,
		flashStepCdDelta = -0.45,
	},
	UnbreakablePoise = {
		id = "UnbreakablePoise",
		label = "Unbreakable Poise",
		desc = "Reinforced stance grants +22% max posture, -12% posture damage taken, and +4% DR (within caps).",
		drBonus = 0.04,
		postureMaxMult = 0.22,
		postureTakenMult = 0.88,
	},
	HeavyCaliber = {
		id = "HeavyCaliber",
		label = "Heavy Caliber",
		desc = "High-mass strikes grant +10% Gun/Weapon damage and +8% posture chip at -4% M1 tempo.",
		weaponDmgBonus = 0.10,
		gunDmgBonus = 0.10,
		postureChipPct = 8,
		m1SpeedDelta = -0.04,
	},
	Hairtrigger = {
		id = "Hairtrigger",
		label = "Hairtrigger",
		desc = "Spring-loaded release grants +9% M1 speed, +3% CDR, and snappier dash recovery.",
		m1SpeedDelta = 0.09,
		cdrBonus = 0.03,
		dashCdDelta = -0.12,
	},
} :: { [string]: KeystoneDef }

FoundryScrollConfig.CRAFT_COUNTER_PREFIX = "foundry_scroll_crafts_"

function FoundryScrollConfig.getTier(tierId: string?): ScrollTierDef?
	if type(tierId) ~= "string" then return nil end
	return FoundryScrollConfig.SCROLL_TIERS[tierId]
end

function FoundryScrollConfig.getKeystone(keystoneId: string?): KeystoneDef?
	if type(keystoneId) ~= "string" then return nil end
	return FoundryScrollConfig.KEYSTONES[keystoneId]
end

function FoundryScrollConfig.getCraftCountKey(tierId: ScrollTierId): string return FoundryScrollConfig.CRAFT_COUNTER_PREFIX .. tierId end

function FoundryScrollConfig.getTierCraftCount(specialItems: { [string]: number }?, tierId: ScrollTierId): number
	if type(specialItems) ~= "table" then return 0 end
	local key = FoundryScrollConfig.getCraftCountKey(tierId)
	local val = tonumber(specialItems[key]) or 0
	return math.max(0, math.floor(val))
end

function FoundryScrollConfig.isTierUnlocked(specialItems: { [string]: number }?, tierId: ScrollTierId): (boolean, string?)
	local tier = FoundryScrollConfig.SCROLL_TIERS[tierId]
	if not tier then return false, "Unknown scroll tier" end
	if tier.prevTierId == nil then return true, nil end
	local prevCount = FoundryScrollConfig.getTierCraftCount(specialItems, tier.prevTierId)
	if prevCount < tier.prevTierCraftsRequired then
		local prevTier = FoundryScrollConfig.SCROLL_TIERS[tier.prevTierId]
		local prevName = if prevTier then prevTier.name else tier.prevTierId
		return false, string.format("Craft %d %s (%d/%d) to unlock", tier.prevTierCraftsRequired, prevName, prevCount, tier.prevTierCraftsRequired)
	end
	return true, nil
end

function FoundryScrollConfig.rollInscription(tierId: ScrollTierId, rngFn: (() -> number)?): WeaponInscription?
	local tier = FoundryScrollConfig.SCROLL_TIERS[tierId]
	if not tier then return nil end
	local rand = rngFn or math.random
	local affixes: { [string]: number } = {}
	local order = FoundryScrollConfig.AFFIX_ORDER
	local count = #order
	for _ = 1, tier.affixCount do
		local idx = math.clamp(math.floor(rand() * count) + 1, 1, count)
		local affixId = order[idx]
		local rollScale = tier.affixMinRoll + rand() * (tier.affixMaxRoll - tier.affixMinRoll)
		local existing = affixes[affixId] or 0
		affixes[affixId] = math.floor((existing + rollScale) * 1000 + 0.5) / 1000
	end

	local keystone: string? = nil
	if tier.keystoneChance >= 1.0 or (tier.keystoneChance > 0 and rand() < tier.keystoneChance) then
		local kOrder = FoundryScrollConfig.KEYSTONE_ORDER
		local kIdx = math.clamp(math.floor(rand() * #kOrder) + 1, 1, #kOrder)
		keystone = kOrder[kIdx]
	end

	return {
		affixes = affixes,
		keystone = keystone,
	}
end

function FoundryScrollConfig.computeInscriptionMods(inscription: any): InscriptionMods
	local out: InscriptionMods = {
		cdr = 0,
		speedDelta = 0,
		postureChipPct = 0,
		weaponDmg = 0,
		gunDmg = 0,
		passiveDr = 0,
		flatHp = 0,
		postureMaxMult = 0,
		postureTakenMult = 1.0,
		pvpDmgDelta = 0,
		m1SpeedDelta = 0,
		energyRegenMultDelta = 0,
		pathwayDmg = 0,
		lifestealPct = 0,
		hpRegenMultDelta = 0,
		dashCdDelta = 0,
		flashStepCdDelta = 0,
		hasCounterweightGrip = false,
		hybridPrimaryRatio = 0,
		hybridWeaponRatio = 1.0,
	}
	if type(inscription) ~= "table" then return out end

	if type(inscription.affixes) == "table" then
		for affixId, rawStacks in pairs(inscription.affixes) do
			local stacks = tonumber(rawStacks)
			if type(affixId) == "string" and stacks and stacks > 0 and stacks == stacks and stacks < 100 then
				-- Clamp extreme tampered values gracefully
				local s = math.min(stacks, 12)
				if affixId == "Agile" then
					out.cdr += 0.025 * s
					out.speedDelta += 0.015 * s
				elseif affixId == "Piercing" then
					out.weaponDmg += 0.035 * s
					out.postureChipPct += 2.5 * s
				elseif affixId == "Vanguard" then
					out.passiveDr += 0.025 * s
					out.flatHp += 45 * s
				elseif affixId == "Duelist" then
					out.pvpDmgDelta += 0.02 * s
					out.m1SpeedDelta += 0.02 * s
				elseif affixId == "Siphon" then
					out.energyRegenMultDelta += 0.05 * s
					out.pathwayDmg += 0.025 * s
				elseif affixId == "Leech" then
					out.lifestealPct += 0.012 * s
					out.hpRegenMultDelta += 0.04 * s
				end
			end
		end
	end

	local ks = FoundryScrollConfig.getKeystone(inscription.keystone)
	if ks then
		if ks.id == "CounterweightGrip" then
			out.hasCounterweightGrip = true
			out.hybridPrimaryRatio = ks.hybridPrimaryRatio or 0.40
			out.hybridWeaponRatio = ks.hybridWeaponRatio or 0.60
		end
		out.cdr += ks.cdrBonus or 0
		out.passiveDr += ks.drBonus or 0
		out.weaponDmg += ks.weaponDmgBonus or 0
		out.gunDmg += ks.gunDmgBonus or 0
		out.m1SpeedDelta += ks.m1SpeedDelta or 0
		out.postureMaxMult += ks.postureMaxMult or 0
		if ks.postureTakenMult and ks.postureTakenMult > 0 then
			out.postureTakenMult *= ks.postureTakenMult
		end
		out.postureChipPct += ks.postureChipPct or 0
		out.dashCdDelta += ks.dashCdDelta or 0
		out.flashStepCdDelta += ks.flashStepCdDelta or 0
	end

	return out
end

-- Computes Counterweight Grip hybrid scaling value: 40% max(Melee, Spirituality) + 60% Sword/Gun
function FoundryScrollConfig.computeCounterweightHybridStat(meleeStat: number, spiritualityStat: number, weaponStat: number): number
	local m = math.max(0, tonumber(meleeStat) or 0)
	local s = math.max(0, tonumber(spiritualityStat) or 0)
	local w = math.max(0, tonumber(weaponStat) or 0)
	return 0.40 * math.max(m, s) + 0.60 * w
end

-- Repeatable Sea 2 / Sea 3 Endgame Verit Sinks (Total = 91,500,000 V|)
FoundryScrollConfig.ENDGAME_VERIT_SINKS = {
	{
		id = "sovereign_seal_reforge_pack",
		label = "Sovereign-Seal Scroll Reforges (x50)",
		sea = 3,
		veritCost = 9250000,
	},
	{ id = "star_temper_5_full_armory", label = "+5 Star-Tempering Armory Pass", sea = 3, veritCost = 18500000 },
	{ id = "celestial_cauldron_tunes", label = "Celestial Cauldron High-Rank Retunes", sea = 3, veritCost = 14250000 },
	{
		id = "galleon_dreadnought_hull_mods",
		label = "Dreadnought Fleet Hull & Brass Overhauls",
		sea = 2,
		veritCost = 16500000,
	},
	{
		id = "order_bastion_treasury_tribute",
		label = "Secret Order Bastion War Chest Tribute",
		sea = 3,
		veritCost = 15000000,
	},
	{
		id = "mythical_herb_vault_rotations",
		label = "Sanctum Mythical Herb Vault Rotations",
		sea = 2,
		veritCost = 18000000,
	},
}

function FoundryScrollConfig.getTotalEndgameVeritSinks(): number
	local total = 0
	for _, sink in ipairs(FoundryScrollConfig.ENDGAME_VERIT_SINKS) do
		total += sink.veritCost
	end
	return total
end

return FoundryScrollConfig
