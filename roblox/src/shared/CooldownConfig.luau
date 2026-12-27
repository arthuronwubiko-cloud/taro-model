--!strict
-- Leaf configuration constants and deterministic SkillUid builders for the
-- server-authoritative Post-Use Effective Ability Cooldown System.
-- Zero internal requires to keep dependency graph acyclic.

local CooldownConfig = {}

-- Anti-double-packet re-entrancy guard enforced even for exempt developers
CooldownConfig.REENTRANCY_GUARD_SEC = 0.03

-- Pre-hitbox interrupt grace rule (early startup interruption before effect spawns)
CooldownConfig.INTERRUPT_GRACE_MAX_SEC = 1.5
CooldownConfig.INTERRUPT_GRACE_FRACTION = 0.25

-- Effective cooldown formula bounds & floors
CooldownConfig.MIN_COOLDOWN_FLOOR_RATIO = 0.55
CooldownConfig.ULTIMATE_MIN_COOLDOWN_SEC = 6.0
CooldownConfig.NORMAL_MIN_COOLDOWN_SEC = 0.5
CooldownConfig.MAX_FLAT_REDUCTION_SEC = 3.0
CooldownConfig.GLOBAL_CDR_CAP = 0.28
CooldownConfig.MAX_SUPPRESSION_CD_PENALTY = 0.25

-- Client stun-aware local throttle & feedback debounce
CooldownConfig.LOCAL_THROTTLE_MARGIN_SEC = 0.08
CooldownConfig.BUFFER_ALLOWANCE_SEC = 0.05
CooldownConfig.LOCK_TICK_DEBOUNCE_SEC = 0.35

-- Token bucket per non-exempt player
CooldownConfig.TOKEN_BUCKET_BURST = 12
CooldownConfig.TOKEN_BUCKET_REFILL_PER_SEC = 6

-- Failsafe expiry for stuck InUseLock entries (seconds)
CooldownConfig.MAX_IN_USE_LOCK_SEC = 12.0

-- Default durations for abilities without explicit registry entries
CooldownConfig.RACE_ACTIVE_BASE_CD = 30.0
CooldownConfig.RACE_ACTIVE_SEA_REQ = 2
CooldownConfig.BEAST_TOGGLE_BASE_CD = 1.5
CooldownConfig.GRAPPLE_SWING_CD = 1.2
CooldownConfig.GRAPPLE_ZIP_CD = 4.0
CooldownConfig.GRAPPLE_SLAM_CD = 7.5
CooldownConfig.NAVAL_SALVO_CD = 1.25
CooldownConfig.NAVAL_PHASE_SLIP_CD = 18.0

-- Simulated base cooldowns when a Developer enables dev_cd_sim QA mode on Dev kits
CooldownConfig.SIM_DEV_SKILL_CDS = {
	Z = 5.0,
	X = 8.5,
	C = 13.0,
	V = 19.0,
	F = 10.0,
	G = 28.0,
}

function CooldownConfig.forSlotSkill(slot: number, itemId: string?, key: string): string
	local cleanId = if itemId and itemId ~= "" then itemId else "Default"
	local cleanKey = string.upper(key)
	return string.format("Slot%d_%s_%s", slot, cleanId, cleanKey)
end

function CooldownConfig.forFootwork(actionName: string): string
	return "Footwork_" .. actionName
end

function CooldownConfig.forGrapple(actionName: string): string
	return "Weapon_Grapple_" .. actionName
end

function CooldownConfig.forNaval(actionName: string): string
	return "Naval_" .. actionName
end

function CooldownConfig.isUltimateUid(uid: string): boolean
	if string.match(uid, "_V%+?$") or string.match(uid, "_G%+?$") then
		return true
	end
	if string.find(uid, "Conqueror", 1, true)
		or string.find(uid, "RaceActive", 1, true)
		or string.find(uid, "PhaseSlip", 1, true)
	then
		return true
	end
	return false
end

return CooldownConfig
