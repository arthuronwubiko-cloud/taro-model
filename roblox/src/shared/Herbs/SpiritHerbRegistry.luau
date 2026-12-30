--!strict
-- Unified Spirit Herb Registry: 108 playable + 5 Second-Sea previews (113 total),
-- Weighted Gacha Roller, 10-Archetype Skill Specs & Stock Generator

local Types = require(script.Parent:WaitForChild("SpiritHerbTypes"))
local BatchCU = require(script.Parent:WaitForChild("Herbs_Common_Uncommon"))
local BatchR = require(script.Parent:WaitForChild("Herbs_Rare"))
local BatchLM = require(script.Parent:WaitForChild("Herbs_Legendary_Mythical"))

local SpiritHerbRegistry = {}

SpiritHerbRegistry.Types = Types
SpiritHerbRegistry.ALL = {} :: { Types.SpiritHerbDef }
SpiritHerbRegistry.PLAYABLE = {} :: { Types.SpiritHerbDef }
SpiritHerbRegistry.BY_ID = {} :: { [string]: Types.SpiritHerbDef }
SpiritHerbRegistry.BY_RARITY = {
	Common = {},
	Uncommon = {},
	Rare = {},
	Legendary = {},
	Mythical = {},
} :: { [string]: { Types.SpiritHerbDef } }

local function ingest(batch: { Types.SpiritHerbDef })
	for _, h in ipairs(batch) do
		table.insert(SpiritHerbRegistry.ALL, h)
		SpiritHerbRegistry.BY_ID[h.id] = h
		if not h.secondSeaPreviewOnly then
			table.insert(SpiritHerbRegistry.PLAYABLE, h)
			table.insert(SpiritHerbRegistry.BY_RARITY[h.rarity], h)
		end
	end
end

ingest(BatchCU)
ingest(BatchR)
ingest(BatchLM)

function SpiritHerbRegistry.get(herbId: string): Types.SpiritHerbDef? return SpiritHerbRegistry.BY_ID[herbId] end

SpiritHerbRegistry.GACHA_RARE_PITY = 10
SpiritHerbRegistry.GACHA_LEG_PITY = 30
SpiritHerbRegistry.GACHA_MYTH_PITY = 120
SpiritHerbRegistry.GACHA_HARD_PITY = {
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
function SpiritHerbRegistry.rollGacha(): Types.SpiritHerbDef
	local r = math.random() * 100
	local rarity: Types.HerbRarity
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
	local pool = SpiritHerbRegistry.BY_RARITY[rarity]
	return pool[math.random(1, #pool)]
end

function SpiritHerbRegistry.rollGachaWithPity(pityOrRare: any, legPity: number?, mythPity: number?): (Types.SpiritHerbDef, any, any, any, any)
	local isTableForm = (typeof(pityOrRare) == "table")
	local curRare = if isTableForm then pityOrRare.rare else pityOrRare
	local curLeg = if isTableForm then pityOrRare.legendary else legPity
	local curMyth = if isTableForm then pityOrRare.mythical else mythPity

	local nextRare = math.max(0, math.floor(tonumber(curRare) or 0)) + 1
	local nextLeg = math.max(0, math.floor(tonumber(curLeg) or 0)) + 1
	local nextMyth = math.max(0, math.floor(tonumber(curMyth) or 0)) + 1

	local h = SpiritHerbRegistry.rollGacha()
	local triggeredRarity: string? = nil
	local guaranteed: string? = nil
	if nextMyth >= SpiritHerbRegistry.GACHA_MYTH_PITY then
		guaranteed = "Mythical"
	elseif nextLeg >= SpiritHerbRegistry.GACHA_LEG_PITY then
		guaranteed = "Legendary"
	elseif nextRare >= SpiritHerbRegistry.GACHA_RARE_PITY then
		guaranteed = "Rare"
	end
	if guaranteed and (RARITY_RANK[h.rarity] or 1) < (RARITY_RANK[guaranteed] or 1) then
		local pool = SpiritHerbRegistry.BY_RARITY[guaranteed]
		if pool and #pool > 0 then
			h = pool[math.random(1, #pool)]
			triggeredRarity = guaranteed
		end
	end

	local rank = RARITY_RANK[h.rarity] or 1
	local outRare, outLeg, outMyth = nextRare, nextLeg, nextMyth
	if rank >= 5 then
		outRare, outLeg, outMyth = 0, 0, 0
	elseif rank == 4 then
		outRare, outLeg, outMyth = 0, 0, nextMyth
	elseif rank == 3 then
		outRare, outLeg, outMyth = 0, nextLeg, nextMyth
	end

	if isTableForm then return h, triggeredRarity, {
		rare = outRare,
		legendary = outLeg,
		mythical = outMyth,
	} end
	return h, outRare, outLeg, outMyth, triggeredRarity ~= nil
end

function SpiritHerbRegistry.getGachaVeritCost(playerLevel: number): number return 25000 + playerLevel * 150 end

function SpiritHerbRegistry.getM1RarityBonus(herbId: string): number
	local h = SpiritHerbRegistry.BY_ID[herbId]
	if not h then return 0 end
	return (Types.M1_RARITY_BONUS :: { [string]: number })[h.rarity] or 0.35
end

local COUNTER_SHIELD_HERBS: { [string]: boolean } = {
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
	},
} =
	{
		Z = {
			behavior = "Projectile",
			energy = 24,
			cd = 4.5,
			dmgMult = 1.65,
			range = 95,
			radius = 10,
			windup = 0.12,
			guardBreak = false,
			vfxPreset = "HerbProjectileZ",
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
			vfxPreset = "HerbDashX",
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
			vfxPreset = "HerbBeamC",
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
			vfxPreset = "HerbSlamV",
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
			vfxPreset = "HerbZoneF",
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
			vfxPreset = "HerbFinisherG",
		},
	}

-- Returns a clean 10-archetype, rarity-tuned SkillSpec for (herbId, key).
-- Common/Uncommon herbs receive 0.85x cooldown and 0.80x energy cost for early-game viability.
function SpiritHerbRegistry.getSkillSpec(herbId: string, key: string): Types.SkillSpec?
	local h = SpiritHerbRegistry.BY_ID[herbId]
	if not h then return nil end
	local k = string.upper(key)
	if h.skillSpecs and h.skillSpecs[k] then return h.skillSpecs[k] end
	local tpl = BASE_SKILL_TEMPLATES[k]
	if not tpl then return nil end

	local cdMult = (Types.RARITY_CD_MULT :: { [string]: number })[h.rarity] or 1.0
	local enMult = (Types.RARITY_ENERGY_MULT :: { [string]: number })[h.rarity] or 1.0
	local tierUnlocks = (Types.MASTERY_UNLOCKS :: { [string]: any })[h.masteryTier] or Types.MASTERY_UNLOCKS.Standard
	local masteryReq = (tierUnlocks :: any)[k] or 10

	local behavior: Types.SkillBehaviorType = tpl.behavior
	local range = tpl.range
	local radius = tpl.radius
	local duration = tpl.duration
	local windup = tpl.windup
	local guardBreak = tpl.guardBreak
	local vfxPreset = tpl.vfxPreset

	if k == "X" and COUNTER_SHIELD_HERBS[h.id] then
		behavior = "CounterShield"
		range = 18
		radius = 16
		duration = 0.70
		windup = 0.05
		vfxPreset = "HerbCounterX"
	elseif k == "C" and h.id == "surge_field" then
		behavior = "ZoneDomain"
		range = h.domainRange or 240
		radius = math.min(120, math.floor((h.domainRange or 240) * 0.45))
		duration = 6.0
		vfxPreset = "HerbFieldC"
	elseif k == "V" and h.family == "Beast" then
		behavior = "ToggleTransform"
		range = 24
		radius = 22
		duration = 0.35
		windup = 0.25
		vfxPreset = "BeastTransformV"
	elseif k == "F" then
		if h.mobility == "Flight" then
			behavior = "FlightChannel"
			range = h.flightSpeed or 140
			radius = 8
			duration = 0
			windup = 0.08
			vfxPreset = "HerbFlightF"
		elseif h.mobility == "DomainTeleport" then
			behavior = "SureHitTeleport"
			range = h.domainRange or 120
			radius = 14
			duration = 0.15
			windup = 0.15
			guardBreak = true
			vfxPreset = "HerbTeleportF"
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
function SpiritHerbRegistry.getEffectiveFlightSpeed(herbId: string, hpRatio: number): number
	local h = SpiritHerbRegistry.BY_ID[herbId]
	if not h or h.mobility ~= "Flight" then return 0 end
	local baseSpeed = h.flightSpeed or 130
	local floor = Types.LOW_HP_FLIGHT_FLOOR or 0.65
	return baseSpeed * (floor + (1.0 - floor) * math.clamp(hpRatio, 0, 1))
end

return SpiritHerbRegistry
