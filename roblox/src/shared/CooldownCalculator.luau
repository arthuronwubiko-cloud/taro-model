--!strict
-- Pure, deterministic Effective Cooldown Calculator (server-authoritative math).
-- Supports flat reductions, capped CDR, haste/proficiency/ally multipliers,
-- non-breaking Presence Suppression cooldown penalties, floor protection,
-- and early-startup interrupt grace recovery.

local CooldownConfig = require(script.Parent:WaitForChild("CooldownConfig"))

export type CooldownContext = {
	baseCooldown: number,
	flatReductionSeconds: number?,
	cdrPct: number?,
	skillHasteMult: number?,
	proficiencyCdMult: number?,
	duoHasteMult: number?,
	suppressionPenalty: number?,
	isUltimate: boolean?,
	isParryDeflect: boolean?,
	overrideFloorSec: number?,
}

local CooldownCalculator = {}

function CooldownCalculator.ComputeSuppressionCooldownPenalty(
	gap: number,
	potencyMult: number?,
	resistMult: number?
): number
	if gap < 1 then
		return 0
	end
	local pot = math.max(0.5, tonumber(potencyMult) or 1.0)
	local res = math.clamp(tonumber(resistMult) or 1.0, 0.25, 1.5)
	return math.clamp((0.035 + 0.015 * gap) * pot * res, 0, CooldownConfig.MAX_SUPPRESSION_CD_PENALTY)
end

function CooldownCalculator.ComputeEffectiveCooldown(ctx: CooldownContext): number
	local base = math.max(0, tonumber(ctx.baseCooldown) or 0)
	if base <= 0 then
		return 0
	end

	local flat = math.clamp(tonumber(ctx.flatReductionSeconds) or 0, 0, CooldownConfig.MAX_FLAT_REDUCTION_SEC)
	local cdr = math.clamp(tonumber(ctx.cdrPct) or 0, 0, CooldownConfig.GLOBAL_CDR_CAP)
	local hasteMult = math.clamp(tonumber(ctx.skillHasteMult) or 1.0, 0.5, 1.5)
	local profMult = math.clamp(tonumber(ctx.proficiencyCdMult) or 1.0, 0.85, 1.15)
	local duoMult = math.clamp(tonumber(ctx.duoHasteMult) or 1.0, 0.72, 1.0)
	local suppPen = math.clamp(tonumber(ctx.suppressionPenalty) or 0, 0, CooldownConfig.MAX_SUPPRESSION_CD_PENALTY)

	local afterFlat = math.max(0, base - flat)
	local raw = afterFlat * (1 - cdr) * hasteMult * profMult * duoMult * (1 + suppPen)

	local floorSec: number
	if ctx.overrideFloorSec ~= nil then
		floorSec = math.max(0, ctx.overrideFloorSec)
	elseif ctx.isParryDeflect then
		floorSec = math.min(base, 0.45)
	else
		local minAbs = if ctx.isUltimate then CooldownConfig.ULTIMATE_MIN_COOLDOWN_SEC else CooldownConfig.NORMAL_MIN_COOLDOWN_SEC
		local ratioFloor = base * CooldownConfig.MIN_COOLDOWN_FLOOR_RATIO
		floorSec = math.max(math.min(base, minAbs), ratioFloor)
	end

	return math.max(floorSec, raw)
end

function CooldownCalculator.ComputeInterruptGrace(effectiveCd: number): number
	local cd = math.max(0, tonumber(effectiveCd) or 0)
	return math.min(CooldownConfig.INTERRUPT_GRACE_MAX_SEC, cd * CooldownConfig.INTERRUPT_GRACE_FRACTION)
end

return CooldownCalculator
