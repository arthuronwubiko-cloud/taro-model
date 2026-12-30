--!strict
-- Combat Damage Pipeline & Forensic PvP Envelope (Extracted from CombatService.luau)
-- Enforces closed-form Q12 math:
--   * 3-band piecewise stat curve (1.00 / 0.72 / 0.48 across 800 / 2,000 / 4,650) + 24.0% CounterweightGrip hybrid bonus
--   * 60/25/15% split progression scalar (Mastery / Proficiency / Temper)
--   * Gaussian sweet-spot hold (1.571x @ 1.34s)
--   * 0.68^(k-6) bombardment decay
--   * 0.45 passive DR cap (64.2% active max)
--   * 65% MaxHP single-hit PvP cap + 3.5s rolling 85% MaxHP burst dampener
--   * 75% grab DR (100% DR during trial cutscenes)
--   * 3% MaxHP PvP DoT cap per tick
--   * Moving-target firearm decay (100% -> 66% -> 33%)
--   * Hit-13 0.72^k PvP stun decay (0.20s floor)
--   * <= 18-stud parry reflection clamp
--   * Damage-charged Q Evade combo-breaker (35s CD, disabled in safe zones/cutscenes)
--   * Direct PlayerDataService.tagPvpCombat / tagPveCombat helpers

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AccessoriesAndPassives = require(Shared:WaitForChild("AccessoriesAndPassives"))
local CombatConfig = require(Shared:WaitForChild("CombatConfig"))
local DevArsenalConfig = require(Shared:WaitForChild("DevArsenalConfig"))
local EquipmentStatAggregator = require(Shared:WaitForChild("EquipmentStatAggregator"))
local HarborGrappleConfig = require(Shared:WaitForChild("HarborGrappleConfig"))
local MasteryConfig = require(Shared:WaitForChild("MasteryConfig"))
local PathwaysFolder = Shared:WaitForChild("Pathways")
local PathwayRegistry = require(PathwaysFolder:WaitForChild("PathwayRegistry"))
local PathwaySanctumConfig = require(Shared:WaitForChild("PathwaySanctumConfig"))
local RaceRegistry = require(Shared:WaitForChild("RaceRegistry"))
local Herbs = Shared:WaitForChild("Herbs")
local SpiritHerbRegistry = require(Herbs:WaitForChild("SpiritHerbRegistry"))
local StatConfig = require(Shared:WaitForChild("StatConfig"))
local WeaponsCatalog = require(Shared:WaitForChild("WeaponsCatalog"))

local CombatDamagePipeline = {}

-- 3-band piecewise stat curve (1.00 / 0.72 / 0.48 across 800 / 2,000 / 4,650)
CombatDamagePipeline.STAT_BAND1_LIMIT = 800
CombatDamagePipeline.STAT_BAND2_LIMIT = 2000
CombatDamagePipeline.STAT_BAND3_LIMIT = 4650
CombatDamagePipeline.STAT_BAND1_MULT = 1.00
CombatDamagePipeline.STAT_BAND2_MULT = 0.72
CombatDamagePipeline.STAT_BAND3_MULT = 0.48

-- +24.0% CounterweightGrip hybrid build bonus
CombatDamagePipeline.COUNTERWEIGHT_HYBRID_MAX_BONUS = 0.24
CombatDamagePipeline.COUNTERWEIGHT_MIN_RATIO = 0.35
CombatDamagePipeline.COUNTERWEIGHT_FULL_RATIO = 0.85

-- 60/25/15% split progression scalar weights
CombatDamagePipeline.SPLIT_WEIGHT_MASTERY = 0.60
CombatDamagePipeline.SPLIT_WEIGHT_PROFICIENCY = 0.25
CombatDamagePipeline.SPLIT_WEIGHT_TEMPER = 0.15

-- Gaussian sweet-spot hold (1.571x @ 1.34s)
CombatDamagePipeline.GAUSSIAN_HOLD_PEAK_MULT = 1.571
CombatDamagePipeline.GAUSSIAN_HOLD_OPTIMAL_SEC = 1.34
CombatDamagePipeline.GAUSSIAN_HOLD_SIGMA_SEC = 0.42

-- 0.68^(k-6) bombardment decay
CombatDamagePipeline.BOMBARDMENT_DECAY_BASE = 0.68
CombatDamagePipeline.BOMBARDMENT_DECAY_START = 6
CombatDamagePipeline.BOMBARDMENT_DECAY_FLOOR = 0.10

-- DR caps: 0.45 passive cap, 64.2% active max
CombatDamagePipeline.PASSIVE_DR_CAP = 0.45
CombatDamagePipeline.ACTIVE_DR_CAP = 0.642

-- Damage-charged Q Evade combo-breaker (35s CD, disabled in safe zones/cutscenes)
CombatDamagePipeline.Q_EVADE_BREAKER_COOLDOWN_SEC = 35.0
CombatDamagePipeline.Q_EVADE_CHARGE_HP_PCT = 0.25
CombatDamagePipeline.Q_EVADE_IFRAME_SEC = 0.45
CombatDamagePipeline.Q_EVADE_PUSHBACK_STUDS = 16.0

CombatDamagePipeline.MAX_PVP_SINGLE_HIT_PCT = 0.65
CombatDamagePipeline.BURST_WINDOW_SEC = 3.5
CombatDamagePipeline.BURST_CAP_PCT = 0.85
CombatDamagePipeline.GRAB_DR_MULT = 0.25 -- 75% DR
CombatDamagePipeline.PVP_DOT_CAP_PCT = 0.03
CombatDamagePipeline.PARRY_REFLECT_MAX_STUDS = 18.0
CombatDamagePipeline.HITSTUN_DECAY_BASE = 0.72
CombatDamagePipeline.HITSTUN_FLOOR_SEC = 0.20
CombatDamagePipeline.FIREARM_DECAY_CURVE = { 1.0, 0.66, 0.33 }
CombatDamagePipeline.FIREARM_DECAY_RESET_SEC = 3.0
CombatDamagePipeline.MOVING_SPEED_THRESHOLD = 4.0

export type EvadeBreakerResult = {
	triggered: boolean,
	reason: string?,
	iframeSec: number,
	pushbackStuds: number,
	cooldownUntil: number,
}

export type EvadeBreakerStatus = {
	charge: number,
	ready: boolean,
	cooldownRemaining: number,
}

type BurstEntry = { time: number, amount: number }
type FirearmStreak = { count: number, lastAt: number }
type EvadeBreakerState = { charge: number, cooldownUntil: number, lastTriggeredAt: number }

local burstHistoryByTarget: { [number]: { BurstEntry } } = {}
local firearmStreaksByTarget: { [number]: FirearmStreak } = {}
local evadeBreakerByUser: { [number]: EvadeBreakerState } = {}

function CombatDamagePipeline.cleanupPlayer(userId: number)
	burstHistoryByTarget[userId] = nil
	firearmStreaksByTarget[userId] = nil
	evadeBreakerByUser[userId] = nil
end

-- Closed-form 3-band piecewise stat curve (1.00 / 0.72 / 0.48 across 800 / 2,000 / 4,650)
function CombatDamagePipeline.computePiecewiseEffectiveStat(rawPoints: number): number
	local invested = math.clamp(math.floor(rawPoints), 0, CombatDamagePipeline.STAT_BAND3_LIMIT)
	local seg1 = math.min(invested, CombatDamagePipeline.STAT_BAND1_LIMIT)
	local seg2 = math.clamp(invested - CombatDamagePipeline.STAT_BAND1_LIMIT, 0, CombatDamagePipeline.STAT_BAND2_LIMIT - CombatDamagePipeline.STAT_BAND1_LIMIT)
	local seg3 = math.max(0, invested - CombatDamagePipeline.STAT_BAND2_LIMIT)
	return seg1 * CombatDamagePipeline.STAT_BAND1_MULT + seg2 * CombatDamagePipeline.STAT_BAND2_MULT + seg3 * CombatDamagePipeline.STAT_BAND3_MULT
end

-- Closed-form +24.0% CounterweightGrip hybrid bonus for balanced dual-offensive builds
function CombatDamagePipeline.computeHybridCounterweightBonus(primaryEff: number, secondaryEff: number): number
	if primaryEff <= 0 or secondaryEff <= 0 then return 0 end
	local lo = math.min(primaryEff, secondaryEff)
	local hi = math.max(primaryEff, secondaryEff)
	local ratio = lo / hi
	if ratio < CombatDamagePipeline.COUNTERWEIGHT_MIN_RATIO then return 0 end
	local span = math.max(1e-4, CombatDamagePipeline.COUNTERWEIGHT_FULL_RATIO - CombatDamagePipeline.COUNTERWEIGHT_MIN_RATIO)
	local t = math.clamp((ratio - CombatDamagePipeline.COUNTERWEIGHT_MIN_RATIO) / span, 0, 1)
	return t * CombatDamagePipeline.COUNTERWEIGHT_HYBRID_MAX_BONUS
end

-- Closed-form 60/25/15% split progression scalar (Mastery 60%, Proficiency 25%, Temper 15%)
function CombatDamagePipeline.computeSplitProgressionScalar(masteryNorm: number, proficiencyNorm: number, temperNorm: number): number
	local m = math.clamp(masteryNorm, 0, 1)
	local p = math.clamp(proficiencyNorm, 0, 1)
	local t = math.clamp(temperNorm, 0, 1)
	return m * CombatDamagePipeline.SPLIT_WEIGHT_MASTERY + p * CombatDamagePipeline.SPLIT_WEIGHT_PROFICIENCY + t * CombatDamagePipeline.SPLIT_WEIGHT_TEMPER
end

-- Closed-form Gaussian sweet-spot hold multiplier (exact 1.571x @ 1.34s)
function CombatDamagePipeline.computeGaussianHoldMult(holdSec: number): number
	local t = math.max(0, holdSec)
	local delta = t - CombatDamagePipeline.GAUSSIAN_HOLD_OPTIMAL_SEC
	local sigma = CombatDamagePipeline.GAUSSIAN_HOLD_SIGMA_SEC
	local gauss = math.exp(-(delta * delta) / (2.0 * sigma * sigma))
	return 1.0 + (CombatDamagePipeline.GAUSSIAN_HOLD_PEAK_MULT - 1.0) * gauss
end

-- Closed-form 0.68^(k-6) bombardment decay for multi-hit barrages
function CombatDamagePipeline.computeBombardmentDecayMult(hitIndex: number): number
	local k = math.max(1, math.floor(hitIndex))
	if k <= CombatDamagePipeline.BOMBARDMENT_DECAY_START then return 1.0 end
	return math.max(CombatDamagePipeline.BOMBARDMENT_DECAY_FLOOR, math.pow(CombatDamagePipeline.BOMBARDMENT_DECAY_BASE, k - CombatDamagePipeline.BOMBARDMENT_DECAY_START))
end

-- Closed-form DR envelope: 0.45 passive DR cap, 64.2% active DR max. Returns (totalDr, damageTakenMult).
function CombatDamagePipeline.computeDamageReduction(passiveDr: number, activeDr: number?): (number, number)
	local clampedPassive = math.clamp(passiveDr, 0, CombatDamagePipeline.PASSIVE_DR_CAP)
	local clampedActive = math.clamp(activeDr or 0, 0, 1.0)
	local combined = 1.0 - (1.0 - clampedPassive) * (1.0 - clampedActive)
	local totalDr = math.min(CombatDamagePipeline.ACTIVE_DR_CAP, combined)
	return totalDr, 1.0 - totalDr
end

-- Damage-charged Q Evade combo-breaker (35s CD, disabled in safe zones/cutscenes)
local function getOrCreateEvadeState(userId: number): EvadeBreakerState
	local st = evadeBreakerByUser[userId]
	if not st then
		st = { charge = 0, cooldownUntil = 0, lastTriggeredAt = -1000 }
		evadeBreakerByUser[userId] = st
	end
	return st
end

function CombatDamagePipeline.addEvadeBreakerCharge(userId: number, damageTaken: number, maxHp: number): number
	if damageTaken <= 0 or maxHp <= 0 then return getOrCreateEvadeState(userId).charge end
	local st = getOrCreateEvadeState(userId)
	local reqDmg = math.max(1, maxHp * CombatDamagePipeline.Q_EVADE_CHARGE_HP_PCT)
	st.charge = math.clamp(st.charge + (damageTaken / reqDmg), 0, 1.0)
	return st.charge
end

function CombatDamagePipeline.getEvadeBreakerState(userId: number, nowOverride: number?): EvadeBreakerStatus
	local now = if type(nowOverride) == "number" then nowOverride else os.clock()
	local st = getOrCreateEvadeState(userId)
	local rem = math.max(0, st.cooldownUntil - now)
	return {
		charge = st.charge,
		ready = st.charge >= 1.0 and rem <= 0,
		cooldownRemaining = rem,
	}
end

function CombatDamagePipeline.tryTriggerQEvadeComboBreaker(userId: number, isStunned: boolean, inSafeZone: boolean, inCutscene: boolean, nowOverride: number?): EvadeBreakerResult
	local now = if type(nowOverride) == "number" then nowOverride else os.clock()
	local st = getOrCreateEvadeState(userId)
	if inSafeZone then return { triggered = false, reason = "SafeZoneDisabled", iframeSec = 0, pushbackStuds = 0, cooldownUntil = st.cooldownUntil } end
	if inCutscene then return { triggered = false, reason = "CutsceneDisabled", iframeSec = 0, pushbackStuds = 0, cooldownUntil = st.cooldownUntil } end
	if not isStunned then return { triggered = false, reason = "NotStunned", iframeSec = 0, pushbackStuds = 0, cooldownUntil = st.cooldownUntil } end
	if now < st.cooldownUntil then return { triggered = false, reason = "OnCooldown", iframeSec = 0, pushbackStuds = 0, cooldownUntil = st.cooldownUntil } end
	if st.charge < 1.0 then return { triggered = false, reason = "InsufficientCharge", iframeSec = 0, pushbackStuds = 0, cooldownUntil = st.cooldownUntil } end

	st.charge = 0
	st.lastTriggeredAt = now
	st.cooldownUntil = now + CombatDamagePipeline.Q_EVADE_BREAKER_COOLDOWN_SEC
	return {
		triggered = true,
		reason = nil,
		iframeSec = CombatDamagePipeline.Q_EVADE_IFRAME_SEC,
		pushbackStuds = CombatDamagePipeline.Q_EVADE_PUSHBACK_STUDS,
		cooldownUntil = st.cooldownUntil,
	}
end

function CombatDamagePipeline.tagPvpCombat(pds: any, player: Player, durationSec: number?)
	if pds and type(pds.tagPvpCombat) == "function" then pcall(pds.tagPvpCombat, player, durationSec) end
end

function CombatDamagePipeline.tagPveCombat(pds: any, player: Player, durationSec: number?)
	if pds and type(pds.tagPveCombat) == "function" then pcall(pds.tagPveCombat, player, durationSec) end
end

function CombatDamagePipeline.applyGrabOrCutsceneDr(rawDmg: number, isGrabbed: boolean, inTrialCutscene: boolean): number
	if inTrialCutscene then return 0 end
	if isGrabbed then return rawDmg * CombatDamagePipeline.GRAB_DR_MULT end
	return rawDmg
end

function CombatDamagePipeline.clampPvpDotTick(rawDmg: number, targetMaxHp: number): number
	local cap = math.max(1, targetMaxHp * CombatDamagePipeline.PVP_DOT_CAP_PCT)
	return math.min(rawDmg, cap)
end

-- Enforces 65% MaxHP single-hit cap + 3.5s rolling 85% MaxHP burst dampener.
function CombatDamagePipeline.applyPvpEnvelopeCaps(targetUserId: number, rawMitigatedDmg: number, targetMaxHp: number, nowOverride: number?): number
	local now = if type(nowOverride) == "number" then nowOverride else os.clock()
	local maxHp = math.max(1, targetMaxHp)
	local singleCap = math.max(1, math.floor(maxHp * CombatDamagePipeline.MAX_PVP_SINGLE_HIT_PCT + 0.5))
	local dmg = math.min(math.max(1, rawMitigatedDmg), singleCap)

	local hist = burstHistoryByTarget[targetUserId]
	if not hist then
		hist = {}
		burstHistoryByTarget[targetUserId] = hist
	end
	local cutoff = now - CombatDamagePipeline.BURST_WINDOW_SEC
	local writeIdx = 1
	local rollingSum = 0
	for readIdx = 1, #hist do
		local e = hist[readIdx]
		if e.time >= cutoff then
			hist[writeIdx] = e
			writeIdx += 1
			rollingSum += e.amount
		end
	end
	while #hist >= writeIdx do
		table.remove(hist)
	end

	local burstCap = maxHp * CombatDamagePipeline.BURST_CAP_PCT
	if rollingSum >= burstCap then
		-- Dampen heavily past the 85% rolling window
		dmg = math.max(1, math.floor(dmg * 0.25 + 0.5))
	elseif (rollingSum + dmg) > burstCap then
		local headroom = math.max(0, burstCap - rollingSum)
		local overflow = dmg - headroom
		dmg = math.max(1, math.floor(headroom + overflow * 0.25 + 0.5))
	end

	table.insert(hist, { time = now, amount = dmg })
	return math.min(dmg, singleCap)
end

-- Moving-target firearm decay: 100% -> 66% -> 33% across consecutive hits on moving targets.
function CombatDamagePipeline.resolveFirearmMovingDecay(targetUserId: number, targetHorizontalSpeed: number, nowOverride: number?): number
	local now = if type(nowOverride) == "number" then nowOverride else os.clock()
	if targetHorizontalSpeed < CombatDamagePipeline.MOVING_SPEED_THRESHOLD then return 1.0 end
	local st = firearmStreaksByTarget[targetUserId]
	if not st or (now - st.lastAt) > CombatDamagePipeline.FIREARM_DECAY_RESET_SEC then
		st = { count = 0, lastAt = now }
		firearmStreaksByTarget[targetUserId] = st
	end
	st.count += 1
	st.lastAt = now
	local curve = CombatDamagePipeline.FIREARM_DECAY_CURVE
	local idx = math.min(st.count, #curve)
	return curve[idx]
end

-- Hit-13 0.72^k PvP stun decay with 0.20s hard floor.
function CombatDamagePipeline.computePvpStunDuration(baseDur: number, hitCount: number): number
	local decayStart = CombatConfig.HITSTUN_DECAY_START or 13
	local mult = 1.0
	if hitCount >= decayStart then
		local k = hitCount - (decayStart - 1)
		mult = math.pow(CombatDamagePipeline.HITSTUN_DECAY_BASE, k)
	end
	return math.max(CombatDamagePipeline.HITSTUN_FLOOR_SEC, baseDur * mult)
end

function CombatDamagePipeline.canReflectParry(attackerPos: Vector3?, defenderPos: Vector3?): boolean
	if not attackerPos or not defenderPos then return false end
	return (attackerPos - defenderPos).Magnitude <= CombatDamagePipeline.PARRY_REFLECT_MAX_STUDS
end

function CombatDamagePipeline.getPassiveMods(session: any): {
	critBonus: number,
	cdMult: number,
	lifestealPct: number,
	dmgBonus: number,
	drBonus: number,
	swimBonus: number,
	energyBonus: number,
}
	local out = { critBonus = 0, cdMult = 1, lifestealPct = 0, dmgBonus = 0, drBonus = 0, swimBonus = 0, energyBonus = 0 }
	local pid = (session.profile :: any).activePassiveId
	local def = if typeof(pid) == "string" then AccessoriesAndPassives.getPassive(pid) :: any else nil
	if def then
		for _, k in ipairs({ "critBonus", "cdMult", "lifestealPct", "dmgBonus", "drBonus", "swimBonus", "energyBonus" }) do
			local oa = out :: any
			if typeof(def[k]) == "number" then oa[k] = def[k] end
		end
	end
	return out
end

function CombatDamagePipeline.computeAdditiveDamageMult(session: any, hum: Humanoid, derived: StatConfig.DerivedCombatStats, isHerbOrPathway: boolean, slot: number, duoTotalBonus: number): (number, number)
	local p = session.profile :: any
	local hpRatio = hum.Health / math.max(1, hum.MaxHealth)
	local agg = EquipmentStatAggregator.recalculate(p, { lowHp = hpRatio <= 0.45 })
	local auraBonus = if session.auraActive then (CombatConfig.AURA_BASE_DAMAGE_BONUS + session.profile.auraStage * CombatConfig.AURA_STAGE_BONUS + derived.auraCoatingBonus * 0.5) else 0
	local hasDual = PathwayRegistry.hasDualTagResonance(session.profile.activePathwayId, session.profile.activeHerbId)
	local activeF = if session.profile.activeHerbId and not DevArsenalConfig.isDeveloperFruit(session.profile.activeHerbId) then SpiritHerbRegistry.get(session.profile.activeHerbId) else nil
	local fruitFam = if activeF then RaceRegistry.getHerbAffinityFamily(activeF) else nil
	local pathFam = if session.profile.activePathwayId and not DevArsenalConfig.isDeveloperPathway(session.profile.activePathwayId) then PathwaySanctumConfig.getFamilyForPathway(session.profile.activePathwayId) else nil
	local triTag = RaceRegistry.computeTriTagResonance(p.raceId or p.lineageId, fruitFam, pathFam, hasDual)
	local triTagBonus = if isHerbOrPathway then triTag.bonus else 0
	local selfDuo = if isHerbOrPathway then duoTotalBonus else 0
	local seqBonus = 0
	if session.profile.activePathwayId then
		local rawSeqBonus = PathwayRegistry.getRankPassiveMult(session.profile.pathwayRank or 9) - 1.0
		seqBonus = if slot == 4 then (rawSeqBonus + (derived.pathwayM1Potency - 1.0) * 0.35) else (rawSeqBonus * 0.45)
	end
	local equipDmgBonus = agg.dmgDelta
	if slot == 1 then
		equipDmgBonus += agg.meleeDmg
	elseif slot == 2 then
		equipDmgBonus += agg.herbDmg
	elseif slot == 3 then
		local wpn = WeaponsCatalog.getWeapon(p.equippedWeapon)
		equipDmgBonus += agg.weaponDmg + (if p.equippedWeapon == HarborGrappleConfig.id then agg.grappleDmg elseif wpn.category == "Gun" then agg.gunDmg else agg.swordDmg)
	elseif slot == 4 then
		equipDmgBonus += agg.pathwayDmg
	end
	local pMods = CombatDamagePipeline.getPassiveMods(session)
	local passiveBonus = if p.activePassiveId == "last_stand" and hpRatio > 0.20 then 0 else pMods.dmgBonus
	local raceDef = RaceRegistry.get(p.raceId or p.lineageId)
	local raceTierExtra = 0
	if raceDef.id == "mortal_vanguard" then
		local tier = p.lineageTier or 1
		raceTierExtra = if tier >= 3 then (0.20 * (1 - hpRatio)) elseif tier == 2 then 0.05 else 0
	end
	local rawBaseBonus = math.max(0, auraBonus + triTagBonus + selfDuo + seqBonus + equipDmgBonus + passiveBonus + raceTierExtra)
	return 1.0 + math.min(CombatConfig.ADDITIVE_BONUS_CAP, rawBaseBonus), rawBaseBonus
end

function CombatDamagePipeline.computeSplitDamageMults(
	session: any,
	hum: Humanoid,
	derived: StatConfig.DerivedCombatStats,
	isHerbOrPathway: boolean,
	slot: number,
	masteryKey: string,
	moveKey: string,
	temperWeaponId: string?,
	duoTotalBonus: number
): (number, number, number)
	local _, rawBaseBonus = CombatDamagePipeline.computeAdditiveDamageMult(session, hum, derived, isHerbOrPathway, slot, duoTotalBonus)
	local mastery = (session.profile.masteryArchive and session.profile.masteryArchive[masteryKey]) or 1
	local profPct = (session.profile.moveProficiency and session.profile.moveProficiency[masteryKey .. ":" .. moveKey]) or 0
	local temperLv = if temperWeaponId and session.profile.weaponTemperLevel then (session.profile.weaponTemperLevel[temperWeaponId] or 0) else 0
	local split = MasteryConfig.computeSplitScalingBonus(mastery, profPct, temperLv)
	local pveBonus = MasteryConfig.resolveAdditiveBonus(rawBaseBonus, split.totalSplitBonus, false, CombatConfig.ADDITIVE_BONUS_CAP)
	local pvpBonus = MasteryConfig.resolveAdditiveBonus(rawBaseBonus, split.totalSplitBonus, true, CombatConfig.ADDITIVE_BONUS_CAP)
	return 1.0 + pveBonus, 1.0 + pvpBonus, split.proficiencyCdMult
end

return CombatDamagePipeline
