--!strict
-- Combat Damage Pipeline & Forensic PvP Envelope (Extracted from CombatService.luau)
-- Enforces:
--   * 65% MaxHP single-hit PvP cap
--   * 3.5s rolling 85% MaxHP burst dampener
--   * 75% grab DR (100% DR during trial cutscenes)
--   * 3% MaxHP PvP DoT cap per tick
--   * Moving-target firearm decay (100% -> 66% -> 33%)
--   * Hit-13 0.72^k PvP stun decay (0.20s floor)
--   * <= 18-stud parry reflection clamp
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

-- Closed-Form Combat Math Constants
CombatDamagePipeline.SPLIT_BASE_SCALAR = 0.60
CombatDamagePipeline.SPLIT_MASTERY_WEIGHT = 0.25
CombatDamagePipeline.SPLIT_MASTERY_CAP = 600.0
CombatDamagePipeline.SPLIT_RARITY_WEIGHT = 0.15

CombatDamagePipeline.HOLD_MIN_SEC = 0.15
CombatDamagePipeline.HOLD_MAX_SEC = 1.60
CombatDamagePipeline.HOLD_SWEET_SPOT_U = 0.82
CombatDamagePipeline.HOLD_SWEET_SPOT_SIGMA = 0.06
CombatDamagePipeline.HOLD_EXTRA_CD_MAX_SEC = 5.0

CombatDamagePipeline.MULTIHIT_FULL_TICKS = 6
CombatDamagePipeline.MULTIHIT_DECAY_BASE = 0.68
CombatDamagePipeline.MULTIHIT_FINAL_GB_WEIGHT = 1.85

CombatDamagePipeline.PASSIVE_DR_CAP = 0.45
CombatDamagePipeline.ACTIVE_DR_CAP = 0.642

type BurstEntry = { time: number, amount: number }
type FirearmStreak = { count: number, lastAt: number }

local burstHistoryByTarget: { [number]: { BurstEntry } } = {}
local firearmStreaksByTarget: { [number]: FirearmStreak } = {}

local function finiteOr(v: number, fallback: number): number
	if type(v) ~= "number" or v ~= v or v == math.huge or v == -math.huge then return fallback end
	return v
end

-- Closed-form 60/25/15% split progression scalar:
--   0.60 + 0.25 * clamp(n_M / 600, 0, 1) + 0.15 * clamp((r_tier - 1) / 4, 0, 1)
function CombatDamagePipeline.computeSplitProgressionScalar(mastery: number, rarityTier: number): number
	local m = math.clamp(finiteOr(mastery, 0) / CombatDamagePipeline.SPLIT_MASTERY_CAP, 0, 1)
	local r = math.clamp((finiteOr(rarityTier, 1) - 1) / 4, 0, 1)
	return CombatDamagePipeline.SPLIT_BASE_SCALAR + CombatDamagePipeline.SPLIT_MASTERY_WEIGHT * m + CombatDamagePipeline.SPLIT_RARITY_WEIGHT * r
end

-- Gaussian sweet-spot hold curve + dynamic extra cooldown (0..5.0s):
--   1 + 0.45 * (1 - (1 - u)^1.6) + 0.15 * exp(-0.5 * ((u - 0.82) / 0.06)^2)
-- Yields 1.571x @ 1.34s sweet spot vs 1.452x @ 1.60s full overcharge.
function CombatDamagePipeline.computeSweetSpotHoldMult(holdSec: number): (number, number)
	local clampedHold = math.max(0, finiteOr(holdSec, 0))
	local span = CombatDamagePipeline.HOLD_MAX_SEC - CombatDamagePipeline.HOLD_MIN_SEC
	local u = math.clamp((clampedHold - CombatDamagePipeline.HOLD_MIN_SEC) / span, 0, 1)
	local baseCurve = 0.45 * (1.0 - math.pow(1.0 - u, 1.6))
	local z = (u - CombatDamagePipeline.HOLD_SWEET_SPOT_U) / CombatDamagePipeline.HOLD_SWEET_SPOT_SIGMA
	local sweetPeak = 0.15 * math.exp(-0.5 * z * z)
	local dmgMult = 1.0 + baseCurve + sweetPeak
	local extraCdSec = u * CombatDamagePipeline.HOLD_EXTRA_CD_MAX_SEC
	return dmgMult, extraCdSec
end

-- Multi-hit decay weight: 1.0 for k <= 6, 0.68^(k-6) for k > 6 (1.319x sum/6 @ 12/12),
-- and 1.85x on the final guard-break tick.
function CombatDamagePipeline.computeMultiHitDecayWeight(hitIndex: number, totalHits: number, isFinalGuardBreak: boolean?): number
	local k = math.max(1, math.floor(finiteOr(hitIndex, 1)))
	local n = math.max(1, math.floor(finiteOr(totalHits, 1)))
	if isFinalGuardBreak == true and k >= n then return CombatDamagePipeline.MULTIHIT_FINAL_GB_WEIGHT end
	if k <= CombatDamagePipeline.MULTIHIT_FULL_TICKS then return 1.0 end
	return math.pow(CombatDamagePipeline.MULTIHIT_DECAY_BASE, k - CombatDamagePipeline.MULTIHIT_FULL_TICKS)
end

-- Multiplicative passive + active DR combination:
--   1 - (1 - min(passiveDr, 0.45)) * (1 - activeDr), hard-capped <= 0.642.
function CombatDamagePipeline.combineActiveDr(passiveDr: number, activeDr: number): number
	local p = math.clamp(finiteOr(passiveDr, 0), 0, CombatDamagePipeline.PASSIVE_DR_CAP)
	local a = math.clamp(finiteOr(activeDr, 0), 0, 1.0)
	local combined = 1.0 - (1.0 - p) * (1.0 - a)
	return math.min(CombatDamagePipeline.ACTIVE_DR_CAP, combined)
end

function CombatDamagePipeline.cleanupPlayer(userId: number)
	burstHistoryByTarget[userId] = nil
	firearmStreaksByTarget[userId] = nil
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
	for i = #hist, writeIdx, -1 do
		table.remove(hist, i)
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
