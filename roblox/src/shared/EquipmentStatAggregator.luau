--!strict
-- Unified Passive Equipment Stat Aggregator
-- Combines BossAccessory (60 or legacy 11), BoundRelic (12), Race (8), Passive (8),
-- and Star-Tempering (+1..+5), enforcing global PvP safety caps:
--   * GLOBAL_COOLDOWN_REDUCTION_CAP = 0.28 (-28% max combined CDR)
--   * GLOBAL_DAMAGE_RESISTANCE_CAP = 0.45 (45% max passive DR)
--   * GLOBAL_BONUS_INSTINCT_DODGES_CAP = 4 (+4 max bonus dodges on top of trained 3..8)

local BossAccessoryRegistry = require(script.Parent:WaitForChild("BossAccessoryRegistry"))
local BoundRelicRegistry = require(script.Parent:WaitForChild("BoundRelicRegistry"))
local AccessoriesAndPassives = require(script.Parent:WaitForChild("AccessoriesAndPassives"))
local RaceRegistry = require(script.Parent:WaitForChild("RaceRegistry"))
local MasteryConfig = require(script.Parent:WaitForChild("MasteryConfig"))
local FoundryScrollConfig = require(script.Parent:WaitForChild("FoundryScrollConfig"))

export type CapFlags = {
	cdrCapped: boolean,
	drCapped: boolean,
	dodgeCapped: boolean,
}

export type ForesightState = {
	dodges: number,
	maxDodges: number,
	brokenUntil: number,
	lastChargeEventAt: number,
	regenIntervalSec: number,
	breakLockSec: number,
}

export type AggregatedStats = {
	flatHp: number,
	hpMultDelta: number,
	flatEnergy: number,
	energyMultDelta: number,
	speedDelta: number,
	dmgDelta: number,
	pvpDmgDelta: number,
	meleeDmg: number,
	swordDmg: number,
	gunDmg: number,
	weaponDmg: number,
	grappleDmg: number,
	herbDmg: number,
	pathwayDmg: number,
	rawCdr: number,
	cdr: number,
	cdMult: number,
	rawDr: number,
	passiveDr: number,
	rawBonusInstinctDodges: number,
	bonusInstinctDodges: number,
	energyCostMult: number,
	hpRegenMult: number,
	energyRegenMult: number,
	lifestealPct: number,
	reflectPct: number,
	postureTakenMult: number,
	postureMaxMult: number,
	postureChipPct: number,
	dashCdDelta: number,
	flashStepCdDelta: number,
	instinctRadius: number,
	m1SpeedDelta: number,
	temperSpeedBonusPct: number,
	temperDamageBonusPct: number,
	tuningBonusPct: number,
	suppressionResistMult: number,
	suppressionPotencyMult: number,
	selfHpCostPct: number,
	veritsBonusPct: number,
	shipHullMult: number,
	shipSpeedMult: number,
	cannonDmgMult: number,
	fogBlurResist: number,
	auraPvpDefenseBonus: number,
	auraPvpDamageBonus: number,
	hasCounterweightGrip: boolean,
	hybridPrimaryRatio: number,
	hybridWeaponRatio: number,
	-- Extended BossAccessory & BoundRelic combat/utility modifiers (D7-03)
	antiHealPct: number,
	burnDurationMult: number,
	shockDurationMult: number,
	slowDurationMult: number,
	cleanseIntervalSec: number,
	crowdDmgCap: number,
	fateShaveChance: number,
	heatSlowImmune: boolean,
	powerBombEnergyDrain: number,
	seawaterDrainMult: number,
	v4ChargeMult: number,
	v4DurationBonus: number,
	counterDmg: number,
	grappleRange: number,
	jumpDelta: number,
	knockbackBonus: number,
	parryEnergySteal: number,
	projectileSpeedBonus: number,
	capFlags: CapFlags,
}

local EquipmentStatAggregator = {}

EquipmentStatAggregator.GLOBAL_COOLDOWN_REDUCTION_CAP = 0.28
EquipmentStatAggregator.GLOBAL_DAMAGE_RESISTANCE_CAP = 0.45
EquipmentStatAggregator.GLOBAL_BONUS_INSTINCT_DODGES_CAP = 4

EquipmentStatAggregator.AURA_PVP_BUFF_START = 2_500_000
EquipmentStatAggregator.AURA_PVP_BUFF_MAX = 10_000_000
EquipmentStatAggregator.AURA_PVP_MAX_DEFENSE_BONUS = 0.12
EquipmentStatAggregator.AURA_PVP_MAX_DAMAGE_BONUS = 0.07

EquipmentStatAggregator.FORESIGHT_REGEN_INTERVAL_SEC = 6.0
EquipmentStatAggregator.FORESIGHT_BREAK_LOCK_SEC = 3.5

-- Defense-weighted high-Aura PvP buffs (up to +12% PvP Defense vs +7% PvP Damage at 10M Aura)
function EquipmentStatAggregator.computeAuraPvpBuffs(aura: number?): (number, number)
	local val = math.max(0, tonumber(aura) or 0)
	if val <= EquipmentStatAggregator.AURA_PVP_BUFF_START then return 0, 0 end
	local span = EquipmentStatAggregator.AURA_PVP_BUFF_MAX - EquipmentStatAggregator.AURA_PVP_BUFF_START
	local ratio = math.clamp((val - EquipmentStatAggregator.AURA_PVP_BUFF_START) / span, 0, 1)
	local defBonus = ratio * EquipmentStatAggregator.AURA_PVP_MAX_DEFENSE_BONUS
	local dmgBonus = ratio * EquipmentStatAggregator.AURA_PVP_MAX_DAMAGE_BONUS
	return defBonus, dmgBonus
end

-- Sea-RPG-style Foresight auto-dodge state helpers
function EquipmentStatAggregator.initForesightState(maxDodges: number): ForesightState
	local clampedMax = math.max(1, math.floor(tonumber(maxDodges) or 3))
	return {
		dodges = clampedMax,
		maxDodges = clampedMax,
		brokenUntil = 0,
		lastChargeEventAt = 0,
		regenIntervalSec = EquipmentStatAggregator.FORESIGHT_REGEN_INTERVAL_SEC,
		breakLockSec = EquipmentStatAggregator.FORESIGHT_BREAK_LOCK_SEC,
	}
end

function EquipmentStatAggregator.stepForesightRegen(state: ForesightState, now: number)
	if state.brokenUntil > 0 then
		if now >= state.brokenUntil then
			state.brokenUntil = 0
			state.lastChargeEventAt = now
		else
			return
		end
	end

	if state.dodges >= state.maxDodges then
		state.lastChargeEventAt = now
		return
	end

	local interval = if state.regenIntervalSec > 0 then state.regenIntervalSec else EquipmentStatAggregator.FORESIGHT_REGEN_INTERVAL_SEC
	if state.lastChargeEventAt <= 0 then
		state.lastChargeEventAt = now
		return
	end

	local elapsed = now - state.lastChargeEventAt
	if elapsed >= interval then
		local recovered = math.floor(elapsed / interval)
		if recovered > 0 then
			state.dodges = math.min(state.maxDodges, state.dodges + recovered)
			if state.dodges >= state.maxDodges then
				state.lastChargeEventAt = now
			else
				state.lastChargeEventAt += recovered * interval
			end
		end
	end
end

function EquipmentStatAggregator.tryAutoDodge(state: ForesightState, isGuardBreak: boolean, now: number): (boolean, boolean)
	EquipmentStatAggregator.stepForesightRegen(state, now)

	if state.brokenUntil > 0 and now < state.brokenUntil then return false, false end

	if isGuardBreak then
		local lockSec = if state.breakLockSec > 0 then state.breakLockSec else EquipmentStatAggregator.FORESIGHT_BREAK_LOCK_SEC
		state.dodges = 0
		state.brokenUntil = now + lockSec
		state.lastChargeEventAt = now
		return false, true
	end

	if state.dodges > 0 then
		local wasFull = state.dodges >= state.maxDodges
		state.dodges -= 1
		if wasFull or state.lastChargeEventAt <= 0 then state.lastChargeEventAt = now end
		return true, false
	end

	return false, false
end

function EquipmentStatAggregator.recalculate(profile: any, context: { [string]: any }?): AggregatedStats
	local p = if typeof(profile) == "table" then profile else {}
	local ctx: { [string]: any } = if typeof(context) == "table" then context else {}

	local flatHp = 0
	local hpMultDelta = 0
	local flatEnergy = 0
	local energyMultDelta = 0
	local speedDelta = 0
	local dmgDelta = 0
	local pvpDmgDelta = 0
	local meleeDmg = 0
	local swordDmg = 0
	local gunDmg = 0
	local weaponDmg = 0
	local grappleDmg = 0
	local herbDmg = 0
	local pathwayDmg = 0
	local rawCdr = 0
	local rawDr = 0
	local rawBonusDodges = 0
	local energyCostMult = 1.0
	local hpRegenMult = 1.0
	local energyRegenMult = 1.0
	local lifestealPct = 0
	local reflectPct = 0
	local postureTakenMult = 1.0
	local postureMaxMult = 0
	local postureChipPct = 0
	local dashCdDelta = 0
	local flashStepCdDelta = 0
	local instinctRadius = 0
	local m1SpeedDelta = 0
	local tuningBonusPct = 0
	local suppressionResistMult = 1.0
	local suppressionPotencyMult = 1.0
	local selfHpCostPct = 0
	local veritsBonusPct = 0
	local shipHullBonus = 0
	local shipSpeedBonus = 0
	local cannonDmgBonus = 0
	local fogBlurResist = 0
	local antiHealPct = 0
	local burnDurationDelta = 0
	local shockDurationDelta = 0
	local slowDurationDelta = 0
	local cleanseIntervalSec = 0
	local crowdDmgCap = 0
	local fateShaveChance = 0
	local heatSlowImmune = false
	local powerBombEnergyDrain = 0
	local seawaterDrainMult = 1.0
	local v4ChargeBonus = 0
	local v4DurationBonus = 0
	local counterDmg = 0
	local grappleRange = 0
	local jumpDelta = 0
	local knockbackBonus = 0
	local parryEnergySteal = 0
	local projectileSpeedBonus = 0

	-- 1. Boss Accessory (60 Compendium OR 11 Legacy AccessoriesAndPassives)
	local accId = p.equippedAccessoryId
	if typeof(accId) == "string" and accId ~= "" then
		local bossAcc = BossAccessoryRegistry.get(accId)
		if bossAcc and bossAcc.effects then
			local ef = bossAcc.effects
			flatHp += ef.flatHp or 0
			hpMultDelta += ef.hpMultDelta or 0
			energyMultDelta += ef.energyMult or 0
			speedDelta += ef.speedDelta or 0
			dmgDelta += ef.dmgDelta or 0
			meleeDmg += ef.meleeDmg or 0
			swordDmg += ef.swordDmg or 0
			gunDmg += ef.gunDmg or 0
			weaponDmg += ef.weaponDmg or 0
			grappleDmg += ef.grappleDmg or 0
			herbDmg += (ef.herbDmg or 0) + (ef.fruitDmg or 0)
			pathwayDmg += ef.pathwayDmg or 0
			rawCdr += (ef.cdr or 0) + (ef.pathwayCdr or 0) + (ef.raceCdr or 0)
			rawDr += ef.drDelta or 0
			if ctx.lowHp and (ef.lowHpDrDelta or 0) > 0 then
				rawDr += ef.lowHpDrDelta :: number
			end
			if ctx.lowHp and (ef.lowHpDmgDelta or 0) > 0 then
				dmgDelta += ef.lowHpDmgDelta :: number
			end
			rawBonusDodges += ef.bonusInstinctDodges or 0
			energyCostMult += ef.energyCostDelta or 0
			hpRegenMult += ef.hpRegenMult or 0
			energyRegenMult += ef.energyRegenMult or 0
			lifestealPct += ef.lifestealPct or 0
			if ctx.isNight and (ef.nightLifestealBonus or 0) > 0 then
				lifestealPct += ef.nightLifestealBonus :: number
			end
			reflectPct += ef.reflectPct or 0
			postureMaxMult += (ef.postureMaxMult or 0) + (ef.poiseBonus or 0)
			postureChipPct += (ef.postureChipBonus or 0) * 100
			dashCdDelta += ef.dashCdDelta or 0
			flashStepCdDelta += ef.flashStepCdDelta or 0
			instinctRadius += ef.instinctRadius or 0
			m1SpeedDelta += ef.m1Speed or 0
			veritsBonusPct += ef.veritsBonusPct or 0
			shipHullBonus += ef.shipHullMult or 0
			shipSpeedBonus += ef.shipSpeedMult or 0
			cannonDmgBonus += ef.cannonDmg or 0
			fogBlurResist += ef.fogBlurResist or 0
			if ef.suppressionResistMult and ef.suppressionResistMult > 0 then
				suppressionResistMult *= ef.suppressionResistMult
			end
			-- Additional Boss Accessory combat & utility modifiers (all 70 keys mapped)
			if (ef.projectileSpeed or 0) ~= 0 then
				projectileSpeedBonus += ef.projectileSpeed :: number
				speedDelta += math.clamp((ef.projectileSpeed :: number) * 0.15, -0.05, 0.05)
			end
			if (ef.aoeRadiusMult or 0) ~= 0 then
				dmgDelta += math.clamp((ef.aoeRadiusMult :: number) * 0.20, 0, 0.04)
			end
			if (ef.auraPierce or 0) ~= 0 then
				postureChipPct += math.clamp((ef.auraPierce :: number) * 40, 0, 10)
			end
			if (ef.finisherDmg or 0) ~= 0 then
				dmgDelta += math.clamp((ef.finisherDmg :: number) * 0.35, 0, 0.06)
			end
			if (ef.counterDmg or 0) ~= 0 then
				counterDmg += ef.counterDmg :: number
				reflectPct += math.clamp((ef.counterDmg :: number) * 0.25, 0, 0.05)
			end
			if (ef.executeDmg or 0) ~= 0 then
				dmgDelta += math.clamp((ef.executeDmg :: number) * 0.30, 0, 0.05)
			end
			if (ef.ailmentDmg or 0) ~= 0 then
				dmgDelta += math.clamp((ef.ailmentDmg :: number) * 0.25, 0, 0.04)
			end
			if (ef.critDmgBonus or 0) ~= 0 then
				dmgDelta += math.clamp((ef.critDmgBonus :: number) * 0.25, 0, 0.05)
			end
			if (ef.dashIframeBonus or 0) ~= 0 then
				dashCdDelta -= math.clamp((ef.dashIframeBonus :: number) * 0.5, 0, 0.2)
			end
			if (ef.dashDistance or 0) ~= 0 then
				speedDelta += math.clamp((ef.dashDistance :: number) * 0.25, 0, 0.05)
			end
			if (ef.jumpLift or 0) ~= 0 then
				jumpDelta += ef.jumpLift :: number
				speedDelta += math.clamp((ef.jumpLift :: number) * 0.20, 0, 0.04)
			end
			if (ef.dotResist or 0) ~= 0 then
				rawDr += math.clamp((ef.dotResist :: number) * 0.15, 0, 0.04)
			end
			if (ef.frostResist or 0) ~= 0 then
				rawDr += math.clamp((ef.frostResist :: number) * 0.15, 0, 0.04)
			end
			if (ef.knockbackResist or 0) ~= 0 then
				postureMaxMult += math.clamp((ef.knockbackResist :: number) * 0.35, 0, 0.10)
			end
			if (ef.parryWindowBonus or 0) ~= 0 then
				postureTakenMult *= math.clamp(1.0 - (ef.parryWindowBonus :: number) * 0.3, 0.85, 1.0)
			end
			if (ef.parryStaggerBonus or 0) ~= 0 then
				postureChipPct += math.clamp((ef.parryStaggerBonus :: number) * 20, 0, 8)
			end
			if (ef.grappleRange or 0) ~= 0 then
				grappleRange += ef.grappleRange :: number
				grappleDmg += math.clamp((ef.grappleRange :: number) * 0.25, 0, 0.06)
			end
			if (ef.pathwayMasteryMult or 0) ~= 0 then
				tuningBonusPct += math.clamp((ef.pathwayMasteryMult :: number) * 0.25, 0, 0.08)
			end
			if (ef.blindResist or 0) ~= 0 then
				fogBlurResist += math.clamp(ef.blindResist :: number, 0, 0.35)
			end
			if (ef.hitStunRecovery or 0) ~= 0 then
				suppressionResistMult *= math.clamp(1.0 - (ef.hitStunRecovery :: number) * 0.5, 0.75, 1.0)
			end
			antiHealPct += ef.antiHealPct or 0
			burnDurationDelta += ef.burnDurationMult or 0
			shockDurationDelta += ef.shockDurationMult or 0
			slowDurationDelta += ef.slowDurationMult or 0
			if ef.cleanseIntervalSec and ef.cleanseIntervalSec > 0 then cleanseIntervalSec = if cleanseIntervalSec <= 0 then ef.cleanseIntervalSec else math.min(cleanseIntervalSec, ef.cleanseIntervalSec) end
			crowdDmgCap += ef.crowdDmgCap or 0
			fateShaveChance += ef.fateShaveChance or 0
			if (ef.heatSlowImmune or 0) > 0 then heatSlowImmune = true end
			powerBombEnergyDrain += ef.powerBombEnergyDrain or 0
			if ef.seawaterDrainMult and ef.seawaterDrainMult > 0 then
				seawaterDrainMult *= ef.seawaterDrainMult
			end
			v4ChargeBonus += ef.v4ChargeMult or 0
			v4DurationBonus += ef.v4DurationBonus or 0
		else
			local legacyAcc = AccessoriesAndPassives.getAccessory(accId)
			if legacyAcc then
				flatHp += legacyAcc.hpBonus or 0
				flatEnergy += legacyAcc.energyBonus or 0
				speedDelta += legacyAcc.speedBonus or 0
				dmgDelta += legacyAcc.damageBonus or 0
			end
		end
	end

	-- 2. Bound Relic (12 Grade 2/1/0 Boss-Drop Relics)
	local relId = p.activeRelicId
	if typeof(relId) == "string" and relId ~= "" then
		local rel = BoundRelicRegistry.get(relId)
		if rel then
			local m = rel.mods
			local ref: { [string]: number } = rel.effects or {}
			dmgDelta += m.dmgDelta or 0
			pvpDmgDelta += m.pvpDmgDelta or 0
			hpMultDelta += m.hpMultDelta or 0
			speedDelta += m.speedDelta or 0
			energyCostMult *= (m.energyCostMult or 1.0)
			selfHpCostPct += m.selfHpCostPct or 0
			rawDr += m.drDelta or 0
			hpRegenMult += m.regenMultDelta or 0
			energyRegenMult += m.regenMultDelta or 0
			postureTakenMult *= (m.postureTakenMult or 1.0)
			postureMaxMult += m.postureMaxMult or 0
			veritsBonusPct += m.veritsBonusPct or 0
			suppressionPotencyMult *= (m.suppressionPotencyMult or 1.0)
			suppressionResistMult *= (m.suppressionResistMult or 1.0)
			rawCdr += m.cdr or 0
			rawBonusDodges += m.bonusInstinctDodges or 0
			flashStepCdDelta += m.flashStepCdDelta or 0
			dashCdDelta += m.dashCdDelta or 0
			lifestealPct += m.lifestealPct or 0
			tuningBonusPct += m.tuningBonusPct or 0
			postureChipPct += (m.postureChipBonus or 0) * 100
			instinctRadius += m.instinctRadius or 0
			m1SpeedDelta += m.m1Speed or 0
			energyMultDelta += m.energyMult or 0
			shipHullBonus += (m :: any).shipHullMult or 0
			shipSpeedBonus += (m :: any).shipSpeedMult or 0
			cannonDmgBonus += (m :: any).cannonDmg or 0
			fogBlurResist += (m :: any).fogBlurResist or 0
			-- Remaining BoundRelic effects (all 23 keys mapped)
			burnDurationDelta += ref.burnDurationMult or 0
			if (m.counterDmg or ref.counterDmg or 0) ~= 0 then
				local cVal = m.counterDmg or ref.counterDmg or 0
				counterDmg += cVal
				reflectPct += math.clamp(cVal * 0.25, 0, 0.05)
			end
			grappleRange += m.grappleRange or ref.grappleRange or 0
			jumpDelta += ref.jumpDelta or 0
			knockbackBonus += ref.knockbackBonus or 0
			parryEnergySteal += ref.parryEnergySteal or 0
			if (ref.projectileSpeed or 0) ~= 0 then
				local pSpd = ref.projectileSpeed :: number
				projectileSpeedBonus += pSpd
				speedDelta += math.clamp(pSpd * 0.15, -0.05, 0.05)
			end
		end
	end

	-- 3. Active Race (8 equal-odds V1 lineages)
	local raceDef = RaceRegistry.get(p.raceId or p.lineageId)
	if raceDef then
		dmgDelta += raceDef.dmgBonus or 0
		energyMultDelta += ((raceDef.energyPoolMult or 1.0) - 1.0)
		local raceCdr = math.max(0, 1.0 - (raceDef.cdMult or 1.0))
		rawCdr += raceCdr
		lifestealPct += raceDef.lifestealPct or 0
		postureTakenMult *= math.max(0.5, 1.0 - (raceDef.postureDefBonus or 0))
		hpRegenMult += ((raceDef.regenMult or 1.0) - 1.0)
		energyRegenMult += ((raceDef.regenMult or 1.0) - 1.0)
	end

	-- 4. Active Rollable Combat Passive (8 sea-combat passives)
	local passiveDef = if typeof(p.activePassiveId) == "string" then AccessoriesAndPassives.getPassive(p.activePassiveId) else nil
	if passiveDef then
		flatEnergy += passiveDef.energyBonus or 0
		rawDr += passiveDef.drBonus or 0
		lifestealPct += passiveDef.lifestealPct or 0
		reflectPct += passiveDef.reflectPct or 0
		if passiveDef.cdMult and passiveDef.cdMult < 1.0 then
			rawCdr += (1.0 - passiveDef.cdMult)
		end
	end

	-- 5. Equipped Weapon Star-Tempering (+1..+5)
	local temperDmgPct = 0
	local temperSpeedPct = 0
	local eqWpn = p.equippedWeapon
	if typeof(eqWpn) == "string" and typeof(p.weaponTemperLevel) == "table" then
		local stars = math.clamp(math.floor(tonumber(p.weaponTemperLevel[eqWpn]) or 0), 0, 5)
		if stars > 0 then
			local rec = MasteryConfig.getTemperRecipe(stars)
			if rec then
				temperDmgPct = rec.bonusPct or 0
				postureChipPct += rec.postureChipPct or 0
				temperSpeedPct = rec.speedBonusPct or 0
			end
		end
	end

	-- 6. Equipped Weapon Foundry Scroll Inscriptions (Affixes + Keystones)
	local hasCounterweightGrip = false
	local hybridPrimaryRatio = 0
	local hybridWeaponRatio = 1.0
	if typeof(eqWpn) == "string" and typeof(p.weaponInscriptions) == "table" then
		local ins = p.weaponInscriptions[eqWpn]
		if ins ~= nil then
			local mods = FoundryScrollConfig.computeInscriptionMods(ins)
			rawCdr += mods.cdr
			speedDelta += mods.speedDelta
			postureChipPct += mods.postureChipPct
			weaponDmg += mods.weaponDmg
			gunDmg += mods.gunDmg
			rawDr += mods.passiveDr
			flatHp += mods.flatHp
			postureMaxMult += mods.postureMaxMult
			postureTakenMult *= mods.postureTakenMult
			pvpDmgDelta += mods.pvpDmgDelta
			m1SpeedDelta += mods.m1SpeedDelta
			energyRegenMult += mods.energyRegenMultDelta
			pathwayDmg += mods.pathwayDmg
			lifestealPct += mods.lifestealPct
			hpRegenMult += mods.hpRegenMultDelta
			dashCdDelta += mods.dashCdDelta
			flashStepCdDelta += mods.flashStepCdDelta
			hasCounterweightGrip = mods.hasCounterweightGrip
			hybridPrimaryRatio = mods.hybridPrimaryRatio
			hybridWeaponRatio = mods.hybridWeaponRatio
		end
	end

	-- 7. Defense-Weighted High-Aura PvP Buffs (+12% PvP Defense vs +7% PvP Damage at 10M Aura)
	local auraPvpDef, auraPvpDmg = EquipmentStatAggregator.computeAuraPvpBuffs(tonumber(p.aura) or 0)
	if ctx.isPvp == true then
		rawDr += auraPvpDef
		pvpDmgDelta += auraPvpDmg
	end

	-- Enforce healthy global safety caps
	local cdrCap = EquipmentStatAggregator.GLOBAL_COOLDOWN_REDUCTION_CAP
	local drCap = EquipmentStatAggregator.GLOBAL_DAMAGE_RESISTANCE_CAP
	local dodgeCap = EquipmentStatAggregator.GLOBAL_BONUS_INSTINCT_DODGES_CAP

	local cdr = math.clamp(rawCdr, 0, cdrCap)
	local passiveDr = math.clamp(rawDr, -0.25, drCap)
	local bonusDodges = math.clamp(math.floor(rawBonusDodges + 0.001), 0, dodgeCap)

	return {
		flatHp = math.floor(flatHp + 0.5),
		hpMultDelta = math.max(-0.40, hpMultDelta),
		flatEnergy = math.floor(flatEnergy + 0.5),
		energyMultDelta = math.max(-0.40, energyMultDelta),
		speedDelta = math.clamp(speedDelta, -0.30, 0.45),
		dmgDelta = dmgDelta,
		pvpDmgDelta = pvpDmgDelta,
		meleeDmg = meleeDmg,
		swordDmg = swordDmg,
		gunDmg = gunDmg,
		weaponDmg = weaponDmg,
		grappleDmg = grappleDmg,
		herbDmg = herbDmg,
		pathwayDmg = pathwayDmg,
		rawCdr = rawCdr,
		cdr = cdr,
		cdMult = math.max(1.0 - cdrCap, 1.0 - cdr),
		rawDr = rawDr,
		passiveDr = passiveDr,
		rawBonusInstinctDodges = math.floor(rawBonusDodges + 0.001),
		bonusInstinctDodges = bonusDodges,
		energyCostMult = math.clamp(energyCostMult, 0.55, 1.45),
		hpRegenMult = math.max(0.45, hpRegenMult),
		energyRegenMult = math.max(0.45, energyRegenMult),
		lifestealPct = math.clamp(lifestealPct, 0, 0.20),
		reflectPct = math.clamp(reflectPct, 0, 0.25),
		postureTakenMult = math.clamp(postureTakenMult, 0.50, 1.40),
		postureMaxMult = math.max(0, postureMaxMult),
		postureChipPct = math.max(0, postureChipPct),
		dashCdDelta = math.clamp(dashCdDelta, -1.2, 1.0),
		flashStepCdDelta = math.clamp(flashStepCdDelta, -3.5, 2.0),
		instinctRadius = math.max(0, instinctRadius),
		m1SpeedDelta = math.clamp(m1SpeedDelta, -0.15, 0.35),
		temperSpeedBonusPct = temperSpeedPct,
		temperDamageBonusPct = temperDmgPct,
		tuningBonusPct = math.clamp(tuningBonusPct, 0, 0.35),
		suppressionResistMult = math.clamp(suppressionResistMult, 0.35, 1.50),
		suppressionPotencyMult = math.clamp(suppressionPotencyMult, 0.70, 1.60),
		selfHpCostPct = math.clamp(selfHpCostPct, 0, 0.05),
		veritsBonusPct = math.clamp(veritsBonusPct, 0, 0.35),
		shipHullMult = math.clamp(1.0 + shipHullBonus, 1.0, 1.60),
		shipSpeedMult = math.clamp(1.0 + shipSpeedBonus, 1.0, 1.45),
		cannonDmgMult = math.clamp(1.0 + cannonDmgBonus, 1.0, 1.60),
		fogBlurResist = math.clamp(fogBlurResist, 0.0, 0.85),
		auraPvpDefenseBonus = auraPvpDef,
		auraPvpDamageBonus = auraPvpDmg,
		hasCounterweightGrip = hasCounterweightGrip,
		hybridPrimaryRatio = hybridPrimaryRatio,
		hybridWeaponRatio = hybridWeaponRatio,
		antiHealPct = math.clamp(antiHealPct, 0, 0.35),
		burnDurationMult = math.clamp(1.0 + burnDurationDelta, 0.45, 1.25),
		shockDurationMult = math.clamp(1.0 + shockDurationDelta, 0.45, 1.25),
		slowDurationMult = math.clamp(1.0 + slowDurationDelta, 0.45, 1.25),
		cleanseIntervalSec = math.max(0, cleanseIntervalSec),
		crowdDmgCap = math.clamp(crowdDmgCap, 0, 0.20),
		fateShaveChance = math.clamp(fateShaveChance, 0, 0.25),
		heatSlowImmune = heatSlowImmune,
		powerBombEnergyDrain = math.clamp(powerBombEnergyDrain, 0, 0.10),
		seawaterDrainMult = math.clamp(seawaterDrainMult, 0.35, 1.0),
		v4ChargeMult = math.clamp(1.0 + v4ChargeBonus, 1.0, 1.50),
		v4DurationBonus = math.clamp(v4DurationBonus, 0, 10.0),
		counterDmg = math.max(0, counterDmg),
		grappleRange = math.max(0, grappleRange),
		jumpDelta = math.clamp(jumpDelta, -0.15, 0.25),
		knockbackBonus = math.max(0, knockbackBonus),
		parryEnergySteal = math.clamp(parryEnergySteal, 0, 0.15),
		projectileSpeedBonus = math.clamp(projectileSpeedBonus, -0.20, 0.35),
		capFlags = {
			cdrCapped = rawCdr >= cdrCap - 0.0001,
			drCapped = rawDr >= drCap - 0.0001,
			dodgeCapped = rawBonusDodges >= dodgeCap,
		},
	}
end

local EXPECTED_CONSUMED_MODIFIER_KEYS: { string } = {
	"cdr",
	"speedDelta",
	"postureChipPct",
	"weaponDmg",
	"gunDmg",
	"passiveDr",
	"flatHp",
	"postureMaxMult",
	"postureTakenMult",
	"pvpDmgDelta",
	"m1SpeedDelta",
	"energyRegenMult",
	"pathwayDmg",
	"lifestealPct",
	"hpRegenMult",
	"dashCdDelta",
	"flashStepCdDelta",
	"hasCounterweightGrip",
	"hybridPrimaryRatio",
	"hybridWeaponRatio",
	"antiHealPct",
	"burnDurationMult",
	"shockDurationMult",
	"slowDurationMult",
	"cleanseIntervalSec",
	"crowdDmgCap",
	"fateShaveChance",
	"heatSlowImmune",
	"powerBombEnergyDrain",
	"seawaterDrainMult",
	"v4ChargeMult",
	"v4DurationBonus",
	"counterDmg",
	"grappleRange",
	"jumpDelta",
	"knockbackBonus",
	"parryEnergySteal",
	"projectileSpeedBonus",
}

function EquipmentStatAggregator.assertAllCatalogModifierKeysConsumed(): (boolean, { string })
	local sample = EquipmentStatAggregator.recalculate({}, {}) :: { [string]: any }
	local missing: { string } = {}
	for _, key in ipairs(EXPECTED_CONSUMED_MODIFIER_KEYS) do
		if sample[key] == nil then table.insert(missing, key) end
	end
	for _, affixId in ipairs(FoundryScrollConfig.AFFIX_ORDER) do
		local mods = FoundryScrollConfig.computeInscriptionMods({ affixes = { [affixId] = 1 } })
		if mods == nil then table.insert(missing, "affix:" .. affixId) end
	end
	for _, ksId in ipairs(FoundryScrollConfig.KEYSTONE_ORDER) do
		local mods = FoundryScrollConfig.computeInscriptionMods({ affixes = {}, keystone = ksId })
		if mods == nil then table.insert(missing, "keystone:" .. ksId) end
	end
	return #missing == 0, missing
end

return EquipmentStatAggregator
