--!strict
-- Unified Devil Fruit Registry: 108 playable + 5 Second-Sea previews (113 total),
-- Weighted Gacha Roller, 10-Archetype Skill Specs & Stock Generator

local Types = require(script.Parent:WaitForChild("DevilFruitTypes"))
local BatchCU = require(script.Parent:WaitForChild("Fruits_Common_Uncommon"))
local BatchR = require(script.Parent:WaitForChild("Fruits_Rare"))
local BatchLM = require(script.Parent:WaitForChild("Fruits_Legendary_Mythical"))

local DevilFruitRegistry = {}

DevilFruitRegistry.Types = Types
DevilFruitRegistry.ALL = {} :: { Types.DevilFruitDef }
DevilFruitRegistry.PLAYABLE = {} :: { Types.DevilFruitDef }
DevilFruitRegistry.BY_ID = {} :: { [string]: Types.DevilFruitDef }
DevilFruitRegistry.BY_RARITY = {
	Common = {},
	Uncommon = {},
	Rare = {},
	Legendary = {},
	Mythical = {},
} :: { [string]: { Types.DevilFruitDef } }

local function ingest(batch: { Types.DevilFruitDef })
	for _, f in ipairs(batch) do
		table.insert(DevilFruitRegistry.ALL, f)
		DevilFruitRegistry.BY_ID[f.id] = f
		if not f.secondSeaPreviewOnly then
			table.insert(DevilFruitRegistry.PLAYABLE, f)
			table.insert(DevilFruitRegistry.BY_RARITY[f.rarity], f)
		end
	end
end

ingest(BatchCU)
ingest(BatchR)
ingest(BatchLM)

function DevilFruitRegistry.get(fruitId: string): Types.DevilFruitDef?
	return DevilFruitRegistry.BY_ID[fruitId]
end

DevilFruitRegistry.GACHA_RARE_PITY = 10
DevilFruitRegistry.GACHA_LEG_PITY = 30
DevilFruitRegistry.GACHA_MYTH_PITY = 120
DevilFruitRegistry.GACHA_HARD_PITY = {
	Rare = 10,
	Legendary = 30,
	Mythical = 120,
}

local RARITY_RANK: { [string]: number } = {
	Common = 1,
	Uncommon = 2,
	Rare = 3,
	Legendary = 4,
	Mythical = 5,
}

-- Exact Lowered High-Tier Rarity Curve: Common 55.3%, Uncommon 27.0%, Rare 14.0%, Legendary 3.2%, Mythical 0.5%
function DevilFruitRegistry.rollGacha(): Types.DevilFruitDef
	local r = math.random() * 100
	local rarity: Types.FruitRarity
	if r < 0.5 then
		rarity = "Mythical"
	elseif r < 3.7 then
		rarity = "Legendary"
	elseif r < 17.7 then
		rarity = "Rare"
	elseif r < 44.7 then
		rarity = "Uncommon"
	else
		rarity = "Common"
	end
	local pool = DevilFruitRegistry.BY_RARITY[rarity]
	return pool[math.random(1, #pool)]
end

function DevilFruitRegistry.rollGachaWithPity(
	pityOrRare: any,
	legPity: number?,
	mythPity: number?
): (Types.DevilFruitDef, any, any, any, any)
	local isTableForm = (typeof(pityOrRare) == "table")
	local curRare = if isTableForm then pityOrRare.rare else pityOrRare
	local curLeg = if isTableForm then pityOrRare.legendary else legPity
	local curMyth = if isTableForm then pityOrRare.mythical else mythPity

	local nextRare = math.max(0, math.floor(tonumber(curRare) or 0)) + 1
	local nextLeg = math.max(0, math.floor(tonumber(curLeg) or 0)) + 1
	local nextMyth = math.max(0, math.floor(tonumber(curMyth) or 0)) + 1

	local f = DevilFruitRegistry.rollGacha()
	local triggeredRarity: string? = nil
	local guaranteed: string? = nil
	if nextMyth >= DevilFruitRegistry.GACHA_MYTH_PITY then
		guaranteed = "Mythical"
	elseif nextLeg >= DevilFruitRegistry.GACHA_LEG_PITY then
		guaranteed = "Legendary"
	elseif nextRare >= DevilFruitRegistry.GACHA_RARE_PITY then
		guaranteed = "Rare"
	end
	if guaranteed and (RARITY_RANK[f.rarity] or 1) < (RARITY_RANK[guaranteed] or 1) then
		local pool = DevilFruitRegistry.BY_RARITY[guaranteed]
		if pool and #pool > 0 then
			f = pool[math.random(1, #pool)]
			triggeredRarity = guaranteed
		end
	end

	local rank = RARITY_RANK[f.rarity] or 1
	local outRare, outLeg, outMyth = nextRare, nextLeg, nextMyth
	if rank >= 5 then
		outRare, outLeg, outMyth = 0, 0, 0
	elseif rank == 4 then
		outRare, outLeg, outMyth = 0, 0, nextMyth
	elseif rank == 3 then
		outRare, outLeg, outMyth = 0, nextLeg, nextMyth
	end

	if isTableForm then
		return f, triggeredRarity, {
			rare = outRare,
			legendary = outLeg,
			mythical = outMyth,
		}
	end
	return f, outRare, outLeg, outMyth, triggeredRarity ~= nil
end

function DevilFruitRegistry.getGachaVeritCost(playerLevel: number): number
	return 25000 + playerLevel * 150
end

function DevilFruitRegistry.getM1RarityBonus(fruitId: string): number
	local f = DevilFruitRegistry.BY_ID[fruitId]
	if not f then return 0 end
	return Types.M1_RARITY_BONUS[f.rarity] or 0.35
end

local COUNTER_SHIELD_FRUITS: { [string]: boolean } = {
	slip = true,
	barrier = true,
	calm = true,
}

local BASE_SKILL_TEMPLATES: {
	[string]: {
		behavior: Types.SkillBehaviorType,
		energy: number,
		cd: number,
		dmgMult: number,
		range: number,
		radius: number,
		duration: number?,
		windup: number?,
		guardBreak: boolean?,
		vfxPreset: string,
	}
} = {
	Z = {
		behavior = "Projectile",
		energy = 24,
		cd = 4.5,
		dmgMult = 1.65,
		range = 95,
		radius = 10,
		windup = 0.12,
		guardBreak = false,
		vfxPreset = "FruitProjectileZ",
	},
	X = {
		behavior = "LinearDash",
		energy = 34,
		cd = 6.5,
		dmgMult = 2.05,
		range = 65,
		radius = 12,
		duration = 0.28,
		windup = 0.10,
		guardBreak = false,
		vfxPreset = "FruitDashX",
	},
	C = {
		behavior = "PiercingBeam",
		energy = 48,
		cd = 9.0,
		dmgMult = 2.45,
		range = 115,
		radius = 14,
		duration = 0.36,
		windup = 0.20,
		guardBreak = true,
		vfxPreset = "FruitBeamC",
	},
	V = {
		behavior = "GrabSlam",
		energy = 60,
		cd = 12.0,
		dmgMult = 2.85,
		range = 48,
		radius = 20,
		duration = 0.35,
		windup = 0.18,
		guardBreak = true,
		vfxPreset = "FruitSlamV",
	},
	F = {
		behavior = "ZoneDomain",
		energy = 42,
		cd = 8.5,
		dmgMult = 1.80,
		range = 75,
		radius = 24,
		duration = 4.0,
		windup = 0.15,
		guardBreak = false,
		vfxPreset = "FruitZoneF",
	},
	G = {
		behavior = "GiantFinisher",
		energy = 85,
		cd = 18.0,
		dmgMult = 3.90,
		range = 95,
		radius = 34,
		duration = 0.45,
		windup = 0.60,
		guardBreak = true,
		vfxPreset = "FruitFinisherG",
	},
}

-- Returns a clean 10-archetype, rarity-tuned SkillSpec for (fruitId, key).
-- Common/Uncommon fruits receive 0.85x cooldown and 0.80x energy cost for early-game viability.
function DevilFruitRegistry.getSkillSpec(fruitId: string, key: string): Types.SkillSpec?
	local f = DevilFruitRegistry.BY_ID[fruitId]
	if not f then
		return nil
	end
	local k = string.upper(key)
	if f.skillSpecs and f.skillSpecs[k] then
		return f.skillSpecs[k]
	end
	local tpl = BASE_SKILL_TEMPLATES[k]
	if not tpl then
		return nil
	end

	local cdMult = Types.RARITY_CD_MULT[f.rarity] or 1.0
	local enMult = Types.RARITY_ENERGY_MULT[f.rarity] or 1.0
	local tierUnlocks = Types.MASTERY_UNLOCKS[f.masteryTier] or Types.MASTERY_UNLOCKS.Standard
	local masteryReq = (tierUnlocks :: any)[k] or 10

	local behavior: Types.SkillBehaviorType = tpl.behavior
	local range = tpl.range
	local radius = tpl.radius
	local duration = tpl.duration
	local windup = tpl.windup
	local guardBreak = tpl.guardBreak
	local vfxPreset = tpl.vfxPreset

	if k == "X" and COUNTER_SHIELD_FRUITS[f.id] then
		behavior = "CounterShield"
		range = 18
		radius = 16
		duration = 0.70
		windup = 0.05
		vfxPreset = "FruitCounterX"
	elseif k == "C" and f.id == "scalpel" then
		behavior = "ZoneDomain"
		range = f.domainRange or 240
		radius = math.min(120, math.floor((f.domainRange or 240) * 0.45))
		duration = 6.0
		vfxPreset = "FruitRoomC"
	elseif k == "V" and f.family == "Zoan" then
		behavior = "ToggleTransform"
		range = 24
		radius = 22
		duration = 0.35
		windup = 0.25
		vfxPreset = "ZoanTransformV"
	elseif k == "F" then
		if f.mobility == "Flight" then
			behavior = "FlightChannel"
			range = f.flightSpeed or 140
			radius = 8
			duration = 0
			windup = 0.08
			vfxPreset = "FruitFlightF"
		elseif f.mobility == "DomainTeleport" then
			behavior = "SureHitTeleport"
			range = f.domainRange or 120
			radius = 14
			duration = 0.15
			windup = 0.15
			guardBreak = true
			vfxPreset = "FruitTeleportF"
		end
	end

	return {
		behavior = behavior,
		energy = math.max(8, math.floor(tpl.energy * enMult + 0.5)),
		cd = math.floor((tpl.cd * cdMult) * 100 + 0.5) / 100,
		dmgMult = tpl.dmgMult,
		range = range,
		radius = radius,
		duration = duration,
		windup = windup,
		guardBreak = guardBreak,
		vfxPreset = vfxPreset,
		masteryReq = masteryReq,
	}
end

-- Anti-flee low-HP flight speed curve: effSpeed = flightSpeed * (0.65 + 0.35 * clamp(hpRatio, 0, 1))
function DevilFruitRegistry.getEffectiveFlightSpeed(fruitId: string, hpRatio: number): number
	local f = DevilFruitRegistry.BY_ID[fruitId]
	if not f or f.mobility ~= "Flight" then
		return 0
	end
	local baseSpeed = f.flightSpeed or 130
	local floor = Types.LOW_HP_FLIGHT_FLOOR or 0.65
	return baseSpeed * (floor + (1.0 - floor) * math.clamp(hpRatio, 0, 1))
end

return DevilFruitRegistry
