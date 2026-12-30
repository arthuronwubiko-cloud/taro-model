--!strict
-- Pure Skill Phase Executor, P01-P16 Mechanical Primitives & Elemental StatusTagLedger (Headless-Safe)
-- Validates and executes all 14 base spatial primitives + 16 parameterized mechanical primitives (P01-P16)
-- across ALL 936/936 moves:
--   * 180 Pathway moves     (30 Pathways x Z/X/C/V/F/G -> 30/30 bespoke 6-move kits)
--   *  78 Weapon moves      (39 Weapons  x Z/X         -> 39/39 distinct 2-move profiles)
--   * 678 Spirit Herb moves (113 Herbs   x Z/X/C/V/F/G -> high-diversity family/rarity/archetype P01-P16 kits)
--
-- StatusTagLedger reactions (symmetric pair matching):
--   * Frost  + Scorch -> Shatter         (burst bonus dmg)
--   * Scorch + Storm  -> Ignition        (burn/blast AoE)
--   * Storm  + Focus  -> Foresight-Drain (strips dodges/energy)
--   * Focus  + Frost  -> Posture-Tax     (bonus posture damage)

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Herbs = Shared:WaitForChild("Herbs")
local PathwaysFolder = Shared:WaitForChild("Pathways")
local SpiritHerbRegistry = require(Herbs:WaitForChild("SpiritHerbRegistry"))
local PathwayRegistry = require(PathwaysFolder:WaitForChild("PathwayRegistry"))
local WeaponSkillSpecs = require(Shared:WaitForChild("WeaponSkillSpecs"))

export type PrimitiveName = "windup" | "dash" | "hitbox" | "aoeBurst" | "projectile" | "beam" | "cone" | "tether" | "trap" | "buff" | "debuff" | "heal" | "knockback" | "detonate"

export type MechanicalPrimitiveId = "P01" | "P02" | "P03" | "P04" | "P05" | "P06" | "P07" | "P08" | "P09" | "P10" | "P11" | "P12" | "P13" | "P14" | "P15" | "P16"

export type MechanicalPrimitiveDef = {
	id: MechanicalPrimitiveId,
	name: string,
	basePrimitive: PrimitiveName,
	defaultDuration: number,
	defaultRange: number,
	defaultRadius: number,
}

export type StatusTag = "Frost" | "Scorch" | "Storm" | "Focus"
export type ReactionName = "Shatter" | "Ignition" | "Foresight-Drain" | "Posture-Tax"
export type MoveCategory = "Pathway" | "Weapon" | "Herb"

export type PhaseSpec = {
	primitive: string,
	mechPrimitive: MechanicalPrimitiveId?,
	mechParams: { [string]: number | string | boolean }?,
	duration: number,
	range: number?,
	radius: number?,
	angleDeg: number?,
	dmgRatio: number?,
	speed: number?,
	impulse: number?,
	statusTag: StatusTag?,
	buffStat: string?,
	debuffStat: string?,
	healPct: number?,
}

export type SkillPhasePlan = {
	uid: string,
	category: MoveCategory,
	itemId: string,
	key: string,
	guardBreak: boolean,
	statusTag: StatusTag?,
	primaryPrimitive: MechanicalPrimitiveId,
	mechPrimitives: { MechanicalPrimitiveId },
	signature: string,
	phases: { PhaseSpec },
}

export type ReactionResult = {
	reaction: ReactionName,
	consumedTag: StatusTag,
	incomingTag: StatusTag,
	bonusDmgMult: number,
	postureTax: number,
	foresightDrain: number,
}

export type ExecutionResult = {
	ok: boolean,
	uid: string,
	executedCount: number,
	cancelled: boolean,
	reactions: { ReactionResult },
	errors: { string },
}

export type CoverageReport = {
	pathways: number,
	weapons: number,
	herbs: number,
	total: number,
	expectedTotal: number,
	allValid: boolean,
	invalidCount: number,
}

export type DiversityReport = {
	totalMoves: number,
	herbUniqueSignatures: number,
	herbTotalItems: number,
	pathwayUniqueSignatures: number,
	pathwayTotalItems: number,
	weaponUniqueSignatures: number,
	weaponTotalItems: number,
	activeMechanicalPrimitiveCount: number,
	primitiveCounts: { [string]: number },
}

local SkillPhaseExecutor = {}

SkillPhaseExecutor.BASE_PRIMITIVES = {
	"windup",
	"dash",
	"hitbox",
	"aoeBurst",
	"projectile",
	"beam",
	"cone",
	"tether",
	"trap",
	"buff",
	"debuff",
	"heal",
	"knockback",
	"detonate",
} :: { PrimitiveName }

SkillPhaseExecutor.PRIMITIVES = {
	"P01",
	"P02",
	"P03",
	"P04",
	"P05",
	"P06",
	"P07",
	"P08",
	"P09",
	"P10",
	"P11",
	"P12",
	"P13",
	"P14",
	"P15",
	"P16",
} :: { MechanicalPrimitiveId }

SkillPhaseExecutor.MECHANICAL_PRIMITIVES = {
	{ id = "P01", name = "PersistentControlDomain", basePrimitive = "trap", defaultDuration = 4.0, defaultRange = 32, defaultRadius = 22 },
	{ id = "P02", name = "PuddleNetworkAmbush", basePrimitive = "trap", defaultDuration = 3.5, defaultRange = 40, defaultRadius = 14 },
	{ id = "P03", name = "ScrapStageAccumulator", basePrimitive = "buff", defaultDuration = 0.25, defaultRange = 22, defaultRadius = 14 },
	{ id = "P04", name = "TemporalAnchorRewind", basePrimitive = "buff", defaultDuration = 0.30, defaultRange = 64, defaultRadius = 12 },
	{ id = "P05", name = "TwoWaySpatialPortal", basePrimitive = "dash", defaultDuration = 0.14, defaultRange = 54, defaultRadius = 14 },
	{ id = "P06", name = "CrossEquipSynergyHook", basePrimitive = "hitbox", defaultDuration = 0.16, defaultRange = 18, defaultRadius = 12 },
	{ id = "P07", name = "MobileChannelBeam", basePrimitive = "beam", defaultDuration = 0.28, defaultRange = 96, defaultRadius = 12 },
	{ id = "P08", name = "DiveMomentumFlight", basePrimitive = "dash", defaultDuration = 0.20, defaultRange = 44, defaultRadius = 16 },
	{ id = "P09", name = "CursorGuidedSeverLine", basePrimitive = "cone", defaultDuration = 0.18, defaultRange = 24, defaultRadius = 12 },
	{ id = "P10", name = "AimExtendLunge", basePrimitive = "dash", defaultDuration = 0.16, defaultRange = 28, defaultRadius = 10 },
	{ id = "P11", name = "DirectionalCounterRiposte", basePrimitive = "buff", defaultDuration = 0.65, defaultRange = 22, defaultRadius = 14 },
	{ id = "P12", name = "MistDecoyClone", basePrimitive = "buff", defaultDuration = 0.45, defaultRange = 24, defaultRadius = 14 },
	{ id = "P13", name = "AshShieldRebirthHook", basePrimitive = "buff", defaultDuration = 3.0, defaultRange = 18, defaultRadius = 16 },
	{ id = "P14", name = "RicochetTetherPull", basePrimitive = "tether", defaultDuration = 0.18, defaultRange = 30, defaultRadius = 14 },
	{ id = "P15", name = "BoundedTargetScaleBonus", basePrimitive = "aoeBurst", defaultDuration = 0.20, defaultRange = 22, defaultRadius = 16 },
	{ id = "P16", name = "StrongClashAndLethalCutscene", basePrimitive = "detonate", defaultDuration = 0.24, defaultRange = 28, defaultRadius = 22 },
} :: { MechanicalPrimitiveDef }

SkillPhaseExecutor.MECHANICAL_PRIMITIVE_BY_ID = {} :: { [string]: MechanicalPrimitiveDef }
SkillPhaseExecutor.MECHANICAL_PRIMITIVE_BY_NAME = {} :: { [string]: MechanicalPrimitiveDef }

local VALID_PRIMITIVES: { [string]: boolean } = {}
for _, name in ipairs(SkillPhaseExecutor.BASE_PRIMITIVES) do
	VALID_PRIMITIVES[name] = true
end
for _, mdef in ipairs(SkillPhaseExecutor.MECHANICAL_PRIMITIVES) do
	SkillPhaseExecutor.MECHANICAL_PRIMITIVE_BY_ID[mdef.id] = mdef
	SkillPhaseExecutor.MECHANICAL_PRIMITIVE_BY_NAME[mdef.name] = mdef
	VALID_PRIMITIVES[mdef.id] = true
	VALID_PRIMITIVES[mdef.name] = true
end

local STATUS_TAG_TTL_SEC = 6.0
local SIX_KEYS = { "Z", "X", "C", "V", "F", "G" }
local ALL_STATUS_TAGS: { StatusTag } = { "Frost", "Scorch", "Storm", "Focus" }
local ALL_MECH_IDS: { MechanicalPrimitiveId } = {
	"P01",
	"P02",
	"P03",
	"P04",
	"P05",
	"P06",
	"P07",
	"P08",
	"P09",
	"P10",
	"P11",
	"P12",
	"P13",
	"P14",
	"P15",
	"P16",
}

type ReactionDef = {
	name: ReactionName,
	bonusDmgMult: number,
	postureTax: number,
	foresightDrain: number,
}

-- Per-target StatusTagLedger: [targetId] -> { [StatusTag] -> expiresAt? }
local statusLedger: { [any]: { [StatusTag]: number? } } = {}
local planCache: { [string]: SkillPhasePlan } = {}
local allBuilt = false

local function reactionPairKey(a: StatusTag, b: StatusTag): string
	if a < b then return a .. "+" .. b end
	return b .. "+" .. a
end

local REACTION_TABLE: { [string]: ReactionDef } = {
	[reactionPairKey("Frost", "Scorch")] = { name = "Shatter", bonusDmgMult = 0.28, postureTax = 8, foresightDrain = 0 },
	[reactionPairKey("Scorch", "Storm")] = { name = "Ignition", bonusDmgMult = 0.24, postureTax = 6, foresightDrain = 0 },
	[reactionPairKey("Storm", "Focus")] = { name = "Foresight-Drain", bonusDmgMult = 0.14, postureTax = 10, foresightDrain = 1 },
	[reactionPairKey("Focus", "Frost")] = { name = "Posture-Tax", bonusDmgMult = 0.16, postureTax = 22, foresightDrain = 0 },
}

local function deterministicHash(text: string): number
	local h = 2166136261
	for i = 1, #text do
		h = (bit32.bxor(h, string.byte(text, i)) * 16777619) % 4294967296
	end
	return h
end

local function inferStatusTagFromText(text: string): StatusTag
	local l = string.lower(text)
	if
		string.find(l, "frost", 1, true)
		or string.find(l, "ice", 1, true)
		or string.find(l, "glaci", 1, true)
		or string.find(l, "snow", 1, true)
		or string.find(l, "pale", 1, true)
		or string.find(l, "shadow", 1, true)
		or string.find(l, "umbral", 1, true)
		or string.find(l, "dark", 1, true)
		or string.find(l, "soul", 1, true)
		or string.find(l, "mist", 1, true)
		or string.find(l, "ocean", 1, true)
	then
		return "Frost"
	elseif
		string.find(l, "fire", 1, true)
		or string.find(l, "flame", 1, true)
		or string.find(l, "magma", 1, true)
		or string.find(l, "ash", 1, true)
		or string.find(l, "solar", 1, true)
		or string.find(l, "sun", 1, true)
		or string.find(l, "crimson", 1, true)
		or string.find(l, "lava", 1, true)
		or string.find(l, "phoenix", 1, true)
		or string.find(l, "war", 1, true)
		or string.find(l, "quake", 1, true)
		or string.find(l, "bomb", 1, true)
		or string.find(l, "forge", 1, true)
	then
		return "Scorch"
	elseif
		string.find(l, "storm", 1, true)
		or string.find(l, "thunder", 1, true)
		or string.find(l, "light", 1, true)
		or string.find(l, "tempest", 1, true)
		or string.find(l, "volt", 1, true)
		or string.find(l, "surge", 1, true)
		or string.find(l, "wind", 1, true)
		or string.find(l, "sky", 1, true)
		or string.find(l, "star", 1, true)
		or string.find(l, "sound", 1, true)
	then
		return "Storm"
	end
	return "Focus"
end

local function partnerTagFor(primary: StatusTag, selector: number): StatusTag
	if primary == "Frost" then
		return if selector % 2 == 0 then "Scorch" else "Focus"
	elseif primary == "Scorch" then
		return if selector % 2 == 0 then "Frost" else "Storm"
	elseif primary == "Storm" then
		return if selector % 2 == 0 then "Scorch" else "Focus"
	end
	return if selector % 2 == 0 then "Storm" else "Frost"
end

function SkillPhaseExecutor.validatePrimitive(name: string): boolean return type(name) == "string" and VALID_PRIMITIVES[name] == true end

function SkillPhaseExecutor.validateMechanicalPrimitive(idOrName: string): boolean
	if type(idOrName) ~= "string" then return false end
	return SkillPhaseExecutor.MECHANICAL_PRIMITIVE_BY_ID[idOrName] ~= nil or SkillPhaseExecutor.MECHANICAL_PRIMITIVE_BY_NAME[idOrName] ~= nil
end

function SkillPhaseExecutor.validatePlan(plan: SkillPhasePlan): (boolean, { string })
	local errs: { string } = {}
	if type(plan) ~= "table" then return false, { "Plan must be a table" } end
	if type(plan.uid) ~= "string" or plan.uid == "" then table.insert(errs, "Missing plan.uid") end
	if type(plan.phases) ~= "table" or #plan.phases == 0 then
		table.insert(errs, "Plan must contain at least one phase")
		return false, errs
	end
	for i, ph in ipairs(plan.phases) do
		if not VALID_PRIMITIVES[ph.primitive] then table.insert(errs, string.format("Phase %d invalid primitive: %s", i, tostring(ph.primitive))) end
		if ph.mechPrimitive ~= nil and not SkillPhaseExecutor.MECHANICAL_PRIMITIVE_BY_ID[ph.mechPrimitive] then table.insert(errs, string.format("Phase %d invalid mechPrimitive: %s", i, tostring(ph.mechPrimitive))) end
		if type(ph.duration) ~= "number" or ph.duration ~= ph.duration or ph.duration < 0 or ph.duration > 10 then table.insert(errs, string.format("Phase %d invalid duration: %s", i, tostring(ph.duration))) end
		if ph.range ~= nil and (type(ph.range) ~= "number" or ph.range ~= ph.range or ph.range < 0) then table.insert(errs, string.format("Phase %d invalid range", i)) end
		if ph.radius ~= nil and (type(ph.radius) ~= "number" or ph.radius ~= ph.radius or ph.radius < 0) then table.insert(errs, string.format("Phase %d invalid radius", i)) end
	end
	return #errs == 0, errs
end

-- === StatusTagLedger ===

function SkillPhaseExecutor.applyStatusTag(targetId: any, tag: StatusTag, nowOverride: number?, ttlSec: number?): ReactionResult?
	if targetId == nil or not tag then return nil end
	local now = if type(nowOverride) == "number" then nowOverride else os.clock()
	local ttl = math.max(0.5, ttlSec or STATUS_TAG_TTL_SEC)
	local bucket = statusLedger[targetId]
	if not bucket then
		bucket = {}
		statusLedger[targetId] = bucket
	end

	local expired: { StatusTag } = {}
	local matchedTag: StatusTag? = nil
	local matchedDef: ReactionDef? = nil
	for _, existingTag in ipairs(ALL_STATUS_TAGS) do
		local expiresAt = bucket[existingTag]
		if expiresAt ~= nil then
			if now >= expiresAt then
				table.insert(expired, existingTag)
			elseif existingTag ~= tag and matchedTag == nil then
				local pairDef = REACTION_TABLE[reactionPairKey(existingTag, tag)]
				if pairDef then
					matchedTag = existingTag
					matchedDef = pairDef
				end
			end
		end
	end
	for _, eTag in ipairs(expired) do
		bucket[eTag] = nil
	end

	if matchedTag ~= nil and matchedDef ~= nil then
		local consumed: StatusTag = matchedTag
		local def: ReactionDef = matchedDef
		bucket[consumed] = nil
		return {
			reaction = def.name,
			consumedTag = consumed,
			incomingTag = tag,
			bonusDmgMult = def.bonusDmgMult,
			postureTax = def.postureTax,
			foresightDrain = def.foresightDrain,
		}
	end

	bucket[tag] = now + ttl
	return nil
end

function SkillPhaseExecutor.getActiveTags(targetId: any, nowOverride: number?): { [StatusTag]: number }
	local out: { [StatusTag]: number } = {}
	local bucket = statusLedger[targetId]
	if not bucket then return out end
	local now = if type(nowOverride) == "number" then nowOverride else os.clock()
	for _, tag in ipairs(ALL_STATUS_TAGS) do
		local exp = bucket[tag]
		if exp ~= nil and now < exp then out[tag] = exp end
	end
	return out
end

function SkillPhaseExecutor.clearTargetTags(targetId: any) statusLedger[targetId] = nil end

function SkillPhaseExecutor.resetLedger() table.clear(statusLedger) end

-- === Parameterized P01-P16 Phase Synthesizer ===

local function buildPhasesForMechanical(mechId: MechanicalPrimitiveId, windupSec: number, range: number, radius: number, tag: StatusTag, durationHint: number?, healPct: number?): { PhaseSpec }
	local phases: { PhaseSpec } = {
		{ primitive = "windup", duration = windupSec },
	}
	local r = math.max(8, range)
	local rad = math.max(6, radius)

	if mechId == "P01" then
		table.insert(phases, { primitive = "trap", mechPrimitive = mechId, duration = math.clamp(durationHint or 4.0, 1.5, 6.0), range = r, radius = rad, dmgRatio = 0.72, statusTag = tag })
		table.insert(phases, { primitive = "debuff", mechPrimitive = mechId, duration = 0.14, range = r, radius = rad, debuffStat = "domain_slow" })
	elseif mechId == "P02" then
		table.insert(phases, { primitive = "trap", mechPrimitive = mechId, duration = math.clamp(durationHint or 3.5, 1.2, 5.5), range = r, radius = rad * 0.85, dmgRatio = 0.50, statusTag = tag })
		table.insert(phases, { primitive = "dash", mechPrimitive = mechId, duration = 0.12, range = math.min(r, 42) })
		table.insert(phases, { primitive = "detonate", mechPrimitive = mechId, duration = 0.14, range = r, radius = rad, dmgRatio = 0.50, statusTag = tag })
	elseif mechId == "P03" then
		table.insert(phases, { primitive = "buff", mechPrimitive = mechId, duration = 0.24, buffStat = "scrap_stage" })
		table.insert(phases, { primitive = "projectile", mechPrimitive = mechId, duration = 0.16, range = r, radius = rad * 0.8, speed = 175, dmgRatio = 0.65, statusTag = tag })
		table.insert(phases, { primitive = "aoeBurst", mechPrimitive = mechId, duration = 0.14, range = r * 0.6, radius = rad, dmgRatio = 0.35, statusTag = tag })
	elseif mechId == "P04" then
		table.insert(phases, { primitive = "buff", mechPrimitive = mechId, duration = 0.28, buffStat = "temporal_anchor" })
		table.insert(phases, { primitive = "aoeBurst", mechPrimitive = mechId, duration = 0.16, range = r * 0.5, radius = rad, dmgRatio = 0.70, statusTag = tag })
		table.insert(phases, { primitive = "debuff", mechPrimitive = mechId, duration = 0.10, range = r * 0.5, radius = rad, debuffStat = "time_snare" })
	elseif mechId == "P05" then
		table.insert(phases, { primitive = "dash", mechPrimitive = mechId, duration = 0.10, range = math.min(r, 60) })
		table.insert(phases, { primitive = "trap", mechPrimitive = mechId, duration = 3.0, range = r, radius = rad * 0.75, dmgRatio = 0.45, statusTag = tag })
		table.insert(phases, { primitive = "aoeBurst", mechPrimitive = mechId, duration = 0.14, range = 14, radius = rad, dmgRatio = 0.55, statusTag = tag })
	elseif mechId == "P06" then
		table.insert(phases, { primitive = "buff", mechPrimitive = mechId, duration = 0.22, buffStat = "cross_equip_synergy" })
		table.insert(phases, { primitive = "hitbox", mechPrimitive = mechId, duration = 0.14, range = math.min(r, 22), radius = rad, dmgRatio = 0.65, statusTag = tag })
		table.insert(phases, { primitive = "detonate", mechPrimitive = mechId, duration = 0.12, range = math.min(r, 22), radius = rad * 0.9, dmgRatio = 0.35, statusTag = tag })
	elseif mechId == "P07" then
		table.insert(phases, { primitive = "beam", mechPrimitive = mechId, duration = 0.28, range = math.max(r, 56), radius = rad, dmgRatio = 0.88, statusTag = tag })
		table.insert(phases, { primitive = "debuff", mechPrimitive = mechId, duration = 0.08, range = math.max(r, 56), radius = rad, debuffStat = "posture" })
	elseif mechId == "P08" then
		table.insert(phases, { primitive = "buff", mechPrimitive = mechId, duration = 0.14, buffStat = "dive_momentum" })
		table.insert(phases, { primitive = "dash", mechPrimitive = mechId, duration = 0.18, range = math.min(r, 48) })
		table.insert(phases, { primitive = "aoeBurst", mechPrimitive = mechId, duration = 0.16, range = 16, radius = rad, dmgRatio = 0.78, statusTag = tag })
		table.insert(phases, { primitive = "knockback", mechPrimitive = mechId, duration = 0.10, range = rad, impulse = 42 })
	elseif mechId == "P09" then
		table.insert(phases, { primitive = "cone", mechPrimitive = mechId, duration = 0.16, range = math.min(r, 26), angleDeg = 75, dmgRatio = 0.72, statusTag = tag })
		table.insert(phases, { primitive = "detonate", mechPrimitive = mechId, duration = 0.12, range = math.min(r, 26), radius = rad * 0.85, dmgRatio = 0.28, statusTag = tag })
	elseif mechId == "P10" then
		table.insert(phases, { primitive = "dash", mechPrimitive = mechId, duration = 0.16, range = math.min(r, 34) })
		table.insert(phases, { primitive = "hitbox", mechPrimitive = mechId, duration = 0.14, range = 16, radius = rad, dmgRatio = 1.0, statusTag = tag })
	elseif mechId == "P11" then
		table.insert(phases, { primitive = "buff", mechPrimitive = mechId, duration = math.clamp(durationHint or 0.65, 0.35, 1.4), buffStat = "directional_riposte" })
		table.insert(phases, { primitive = "cone", mechPrimitive = mechId, duration = 0.14, range = 22, angleDeg = 75, dmgRatio = 0.85, statusTag = tag })
	elseif mechId == "P12" then
		table.insert(phases, { primitive = "buff", mechPrimitive = mechId, duration = 0.45, buffStat = "mist_decoy" })
		table.insert(phases, { primitive = "dash", mechPrimitive = mechId, duration = 0.10, range = math.min(r, 24) })
		table.insert(phases, { primitive = "detonate", mechPrimitive = mechId, duration = 0.14, range = 18, radius = rad, dmgRatio = 0.75, statusTag = tag })
	elseif mechId == "P13" then
		table.insert(phases, { primitive = "buff", mechPrimitive = mechId, duration = 2.8, buffStat = "ash_shield_rebirth" })
		table.insert(phases, { primitive = "aoeBurst", mechPrimitive = mechId, duration = 0.18, range = 12, radius = rad, dmgRatio = 0.70, statusTag = tag })
	elseif mechId == "P14" then
		table.insert(phases, { primitive = "tether", mechPrimitive = mechId, duration = 0.18, range = math.min(r, 34), radius = rad * 0.75, dmgRatio = 0.42, statusTag = tag })
		table.insert(phases, { primitive = "aoeBurst", mechPrimitive = mechId, duration = 0.16, range = 16, radius = rad, dmgRatio = 0.58, statusTag = tag })
		table.insert(phases, { primitive = "knockback", mechPrimitive = mechId, duration = 0.10, range = rad, impulse = 44 })
	elseif mechId == "P15" then
		table.insert(phases, { primitive = "projectile", mechPrimitive = mechId, duration = 0.16, range = r, radius = rad * 0.75, speed = 165, dmgRatio = 0.55, statusTag = tag })
		table.insert(phases, { primitive = "aoeBurst", mechPrimitive = mechId, duration = 0.18, range = r * 0.5, radius = rad, dmgRatio = 0.45, statusTag = tag })
	else
		-- P16 StrongClashAndLethalCutscene
		table.insert(phases, { primitive = "cone", mechPrimitive = mechId, duration = 0.18, range = math.min(r, 26), angleDeg = 75, dmgRatio = 0.35, statusTag = tag })
		table.insert(phases, { primitive = "aoeBurst", mechPrimitive = mechId, duration = 0.22, range = r * 0.5, radius = rad, dmgRatio = 0.40, statusTag = tag })
		table.insert(phases, { primitive = "detonate", mechPrimitive = mechId, duration = 0.16, range = r * 0.5, radius = rad, dmgRatio = 0.25, statusTag = tag })
		table.insert(phases, { primitive = "knockback", mechPrimitive = mechId, duration = 0.12, range = rad, impulse = 60 })
	end

	if healPct and healPct > 0 then table.insert(phases, { primitive = "heal", mechPrimitive = mechId, duration = 0.08, healPct = healPct }) end
	return phases
end

local function computePlanSignature(phases: { PhaseSpec }, primaryTag: StatusTag?, primaryMech: MechanicalPrimitiveId): string
	local parts: { string } = { primaryMech, primaryTag or "None" }
	for _, ph in ipairs(phases) do
		table.insert(parts, ph.primitive)
	end
	return table.concat(parts, ">")
end

-- === 30 Bespoke Pathway Kits (180 Moves -> 30/30 Unique 6-Move Signatures) ===

type PathwayKitDef = {
	mechs: { MechanicalPrimitiveId }, -- Z, X, C, V, F, G
	tagA: StatusTag,
	tagB: StatusTag,
	healKey: string?,
}

local PATHWAY_KITS: { [string]: PathwayKitDef } = {
	seer_of_fog = { mechs = { "P12", "P09", "P04", "P11", "P01", "P16" }, tagA = "Focus", tagB = "Frost" },
	chronos_weaver = { mechs = { "P04", "P10", "P07", "P14", "P01", "P16" }, tagA = "Focus", tagB = "Storm", healKey = "F" },
	rift_walker = { mechs = { "P05", "P10", "P09", "P02", "P08", "P16" }, tagA = "Storm", tagB = "Frost" },
	mind_architect = { mechs = { "P01", "P12", "P11", "P14", "P04", "P15" }, tagA = "Focus", tagB = "Frost" },
	solar_herald = { mechs = { "P07", "P11", "P01", "P13", "P06", "P16" }, tagA = "Scorch", tagB = "Focus", healKey = "F" },
	tempest_sovereign = { mechs = { "P08", "P07", "P14", "P01", "P09", "P16" }, tagA = "Storm", tagB = "Scorch" },
	ivory_scholar = { mechs = { "P06", "P04", "P07", "P11", "P12", "P15" }, tagA = "Focus", tagB = "Storm" },
	penitent_shade = { mechs = { "P02", "P12", "P10", "P09", "P05", "P16" }, tagA = "Frost", tagB = "Focus" },
	nocturne_veil = { mechs = { "P12", "P02", "P01", "P14", "P04", "P16" }, tagA = "Frost", tagB = "Scorch" },
	pale_ferryman = { mechs = { "P14", "P13", "P02", "P01", "P09", "P16" }, tagA = "Frost", tagB = "Focus" },
	dusk_colossus = { mechs = { "P15", "P11", "P10", "P13", "P01", "P16" }, tagA = "Scorch", tagB = "Focus" },
	calamity_witch = { mechs = { "P02", "P07", "P12", "P01", "P15", "P16" }, tagA = "Frost", tagB = "Scorch" },
	war_marshal = { mechs = { "P10", "P06", "P11", "P15", "P03", "P16" }, tagA = "Scorch", tagB = "Storm" },
	arcane_hermit = { mechs = { "P07", "P05", "P03", "P01", "P04", "P15" }, tagA = "Storm", tagB = "Focus" },
	forge_savant = { mechs = { "P03", "P06", "P07", "P13", "P01", "P16" }, tagA = "Scorch", tagB = "Focus" },
	fate_spinner = { mechs = { "P04", "P11", "P12", "P05", "P15", "P16" }, tagA = "Focus", tagB = "Storm" },
	verdant_matron = { mechs = { "P01", "P14", "P13", "P02", "P06", "P15" }, tagA = "Focus", tagB = "Frost", healKey = "F" },
	crimson_lunar = { mechs = { "P13", "P02", "P14", "P15", "P08", "P16" }, tagA = "Scorch", tagB = "Frost" },
	abyssal_maw = { mechs = { "P02", "P14", "P15", "P10", "P01", "P16" }, tagA = "Frost", tagB = "Scorch" },
	bound_wraith = { mechs = { "P14", "P12", "P02", "P11", "P05", "P16" }, tagA = "Frost", tagB = "Focus" },
	shadow_sovereign = { mechs = { "P02", "P09", "P12", "P05", "P01", "P16" }, tagA = "Frost", tagB = "Scorch" },
	law_arbiter = { mechs = { "P01", "P11", "P09", "P06", "P14", "P16" }, tagA = "Focus", tagB = "Storm" },
	mirage_dancer = { mechs = { "P12", "P08", "P05", "P11", "P09", "P15" }, tagA = "Storm", tagB = "Focus" },
	gilded_miser = { mechs = { "P03", "P14", "P06", "P02", "P15", "P16" }, tagA = "Scorch", tagB = "Focus" },
	iron_orator = { mechs = { "P06", "P11", "P01", "P10", "P13", "P16" }, tagA = "Focus", tagB = "Scorch" },
	ash_nomad = { mechs = { "P13", "P08", "P09", "P03", "P02", "P16" }, tagA = "Scorch", tagB = "Storm" },
	waking_dreamer = { mechs = { "P04", "P12", "P01", "P05", "P14", "P15" }, tagA = "Frost", tagB = "Focus" },
	soul_broker = { mechs = { "P14", "P04", "P06", "P13", "P02", "P16" }, tagA = "Frost", tagB = "Storm" },
	thorn_penitent = { mechs = { "P11", "P14", "P13", "P01", "P03", "P16" }, tagA = "Frost", tagB = "Scorch" },
	star_magistrate = { mechs = { "P07", "P05", "P09", "P08", "P01", "P16" }, tagA = "Storm", tagB = "Focus" },
}

-- === Curated & Family-Driven Spirit Herb P01-P16 Mapping (678 Moves) ===

local HERB_CURATED_MECHS: { [string]: { MechanicalPrimitiveId } } = {
	surge_field = { "P01", "P09", "P05", "P14", "P04", "P16" },
	gate = { "P05", "P10", "P09", "P02", "P08", "P16" },
	golden_giant = { "P15", "P11", "P07", "P13", "P01", "P16" },
	blue_dragon = { "P07", "P08", "P09", "P15", "P08", "P16" },
	quake = { "P15", "P09", "P01", "P14", "P01", "P16" },
	gravity = { "P14", "P01", "P07", "P15", "P08", "P16" },
	dough = { "P02", "P10", "P03", "P14", "P08", "P16" },
	leopard = { "P10", "P09", "P08", "P15", "P06", "P16" },
	phoenix = { "P08", "P13", "P07", "P11", "P08", "P16" },
	lightning = { "P07", "P05", "P09", "P14", "P08", "P16" },
	ocean = { "P02", "P14", "P07", "P01", "P08", "P16" },
	shadow = { "P02", "P12", "P14", "P01", "P08", "P16" },
	venom = { "P02", "P01", "P07", "P15", "P02", "P16" },
	mammoth = { "P10", "P15", "P03", "P13", "P01", "P16" },
	slip = { "P11", "P10", "P02", "P12", "P08", "P15" },
	barrier = { "P11", "P01", "P13", "P06", "P01", "P16" },
	calm = { "P01", "P11", "P12", "P04", "P13", "P15" },
	weight = { "P15", "P08", "P01", "P14", "P08", "P16" },
	mini = { "P12", "P05", "P10", "P04", "P08", "P15" },
	whisper = { "P12", "P04", "P01", "P14", "P11", "P15" },
	cook = { "P03", "P09", "P06", "P13", "P01", "P16" },
	gigant = { "P15", "P10", "P01", "P13", "P06", "P16" },
	love = { "P14", "P12", "P01", "P11", "P08", "P16" },
	human = { "P06", "P10", "P11", "P15", "P13", "P16" },
}

local KEY_INDEX: { [string]: number } = { Z = 1, X = 2, C = 3, V = 4, F = 5, G = 6 }

-- Pools of distinct P01-P16 primitives per slot so non-curated herbs vary cleanly by family/style/hash
local HERB_SLOT_POOLS: { [string]: { { MechanicalPrimitiveId } } } = {
	Special = {
		{ "P03", "P06", "P09", "P14", "P01", "P04" },
		{ "P10", "P11", "P12", "P05", "P02", "P09" },
		{ "P07", "P01", "P03", "P15", "P09", "P06" },
		{ "P14", "P04", "P13", "P11", "P15", "P02" },
		{ "P01", "P05", "P02", "P12", "P04", "P13" },
		{ "P16", "P15", "P01", "P16", "P07", "P16" },
	},
	Elemental = {
		{ "P07", "P02", "P09", "P03", "P01", "P12" },
		{ "P08", "P10", "P05", "P12", "P09", "P11" },
		{ "P07", "P01", "P02", "P09", "P14", "P03" },
		{ "P14", "P13", "P15", "P01", "P04", "P02" },
		{ "P08", "P01", "P02", "P05", "P12", "P13" },
		{ "P16", "P07", "P16", "P15", "P01", "P16" },
	},
	Beast = {
		{ "P10", "P09", "P06", "P14", "P03", "P15" },
		{ "P08", "P10", "P11", "P09", "P15", "P12" },
		{ "P09", "P15", "P07", "P14", "P06", "P03" },
		{ "P13", "P15", "P11", "P03", "P06", "P13" },
		{ "P08", "P12", "P13", "P02", "P01", "P06" },
		{ "P16", "P15", "P16", "P13", "P16", "P15" },
	},
}

local function resolveHerbMechPrimitive(herbDef: any, key: string, behavior: string): MechanicalPrimitiveId
	local kIdx = KEY_INDEX[key] or 1
	local curated = HERB_CURATED_MECHS[herbDef.id]
	if curated and curated[kIdx] then return curated[kIdx] end

	-- Respect explicit mobility/transform/counter semantics first
	if behavior == "FlightChannel" then return "P08" end
	if behavior == "SureHitTeleport" then return "P05" end
	if behavior == "CounterShield" then return "P11" end
	if behavior == "ToggleTransform" then return if deterministicHash(herbDef.id) % 2 == 0 then "P13" else "P15" end

	local fam = if type(herbDef.family) == "string" and HERB_SLOT_POOLS[herbDef.family] then herbDef.family else "Special"
	local pool = HERB_SLOT_POOLS[fam][kIdx]
	local h = deterministicHash(herbDef.id .. ":" .. key .. ":" .. tostring(herbDef.m1Style or "") .. ":" .. tostring(herbDef.rarity or ""))
	return pool[(h % #pool) + 1]
end

local function buildHerbPlan(herbDef: any, key: string): SkillPhasePlan
	local spec = SpiritHerbRegistry.getSkillSpec(herbDef.id, key)
	local behavior = if spec then spec.behavior else "Projectile"
	local range = if spec then spec.range else 48
	local radius = if spec then spec.radius else 14
	local windup = if spec and spec.windup then spec.windup else 0.12
	local baseTag = inferStatusTagFromText((herbDef.id or "") .. " " .. (herbDef.name or ""))
	local h = deterministicHash(herbDef.id or "herb")
	local kIdx = KEY_INDEX[key] or 1
	-- Alternate primary/partner tag on X/V/G for genuine intra-kit StatusTagLedger reactions
	local tag: StatusTag = if (kIdx == 2 or kIdx == 4 or kIdx == 6) and (h % 3 ~= 0) then partnerTagFor(baseTag, h + kIdx) else baseTag
	local mechId = resolveHerbMechPrimitive(herbDef, key, behavior)
	local healPct: number? = if herbDef.id == "phoenix" and (key == "F" or key == "V") then 0.22 elseif mechId == "P13" and key == "F" then 0.10 else nil

	local phases = buildPhasesForMechanical(mechId, windup, range, radius, tag, if spec then spec.duration else nil, healPct)

	return {
		uid = "herb:" .. herbDef.id .. ":" .. key,
		category = "Herb",
		itemId = herbDef.id,
		key = key,
		guardBreak = spec ~= nil and spec.guardBreak == true,
		statusTag = tag,
		primaryPrimitive = mechId,
		mechPrimitives = { mechId },
		signature = computePlanSignature(phases, tag, mechId),
		phases = phases,
	}
end

local function buildPathwayPlan(pathDef: any, key: string): SkillPhasePlan
	local kIdx = KEY_INDEX[key] or 1
	local kit = PATHWAY_KITS[pathDef.id]
	local mechId: MechanicalPrimitiveId = "P16"
	local tag: StatusTag = "Focus"
	local healPct: number? = nil

	if kit then
		local picked = kit.mechs[kIdx]
		if picked ~= nil then mechId = picked end
		tag = if kIdx % 2 == 1 then kit.tagA else kit.tagB
		if kit.healKey == key then healPct = 0.10 end
	else
		local h = deterministicHash(tostring(pathDef.id) .. ":" .. key)
		local picked = ALL_MECH_IDS[(h % #ALL_MECH_IDS) + 1]
		if picked ~= nil then mechId = picked end
		tag = inferStatusTagFromText((pathDef.id or "") .. " " .. (pathDef.name or ""))
	end

	local guardBreak = (key == "C" or key == "V" or key == "G")
	local windup = if key == "G" then 0.26 elseif key == "C" or key == "V" then 0.16 else 0.10
	local range = if key == "C" then 52 elseif key == "Z" then 44 elseif key == "G" then 30 else 26
	local radius = if key == "G" then 26 elseif key == "F" or key == "V" then 18 else 14
	local phases = buildPhasesForMechanical(mechId, windup, range, radius, tag, if key == "F" then 3.2 else nil, healPct)

	return {
		uid = "pathway:" .. pathDef.id .. ":" .. key,
		category = "Pathway",
		itemId = pathDef.id,
		key = key,
		guardBreak = guardBreak,
		statusTag = tag,
		primaryPrimitive = mechId,
		mechPrimitives = { mechId },
		signature = computePlanSignature(phases, tag, mechId),
		phases = phases,
	}
end

local function buildWeaponPlan(spec: WeaponSkillSpecs.WeaponMoveSpec): SkillPhasePlan
	local phases: { PhaseSpec } = {}
	local mechSet: { [string]: boolean } = {}
	local mechList: { MechanicalPrimitiveId } = {}
	local primaryMech: MechanicalPrimitiveId = spec.mechPrimitive :: MechanicalPrimitiveId

	for _, p in ipairs(spec.phases) do
		local pm: MechanicalPrimitiveId? = p.mechPrimitive :: MechanicalPrimitiveId?
		if pm and not mechSet[pm] then
			mechSet[pm] = true
			table.insert(mechList, pm)
		end
		table.insert(phases, {
			primitive = p.primitive,
			mechPrimitive = pm,
			duration = p.duration,
			range = p.range,
			radius = p.radius,
			angleDeg = p.angleDeg,
			dmgRatio = p.dmgRatio,
			speed = p.speed,
			impulse = p.impulse,
			statusTag = p.statusTag :: StatusTag?,
			buffStat = p.buffStat,
			debuffStat = p.debuffStat,
			healPct = p.healPct,
		})
	end
	if #mechList == 0 then table.insert(mechList, primaryMech) end
	local tag: StatusTag? = spec.statusTag :: StatusTag?
	return {
		uid = "weapon:" .. spec.weaponId .. ":" .. spec.key,
		category = "Weapon",
		itemId = spec.weaponId,
		key = spec.key,
		guardBreak = spec.guardBreak,
		statusTag = tag,
		primaryPrimitive = primaryMech,
		mechPrimitives = mechList,
		signature = computePlanSignature(phases, tag, primaryMech),
		phases = phases,
	}
end

function SkillPhaseExecutor.ensureAllPlansBuilt()
	if allBuilt then return end
	allBuilt = true
	for _, p in ipairs(PathwayRegistry.ALL) do
		for _, k in ipairs(SIX_KEYS) do
			local plan = buildPathwayPlan(p, k)
			planCache[plan.uid] = plan
		end
	end
	for _, ws in ipairs(WeaponSkillSpecs.getAllSpecs()) do
		local plan = buildWeaponPlan(ws)
		planCache[plan.uid] = plan
	end
	for _, h in ipairs(SpiritHerbRegistry.ALL) do
		for _, k in ipairs(SIX_KEYS) do
			local plan = buildHerbPlan(h, k)
			planCache[plan.uid] = plan
		end
	end
end

function SkillPhaseExecutor.getPlanForMove(category: MoveCategory, itemId: string, key: string): SkillPhasePlan?
	SkillPhaseExecutor.ensureAllPlansBuilt()
	local uid = string.lower(category) .. ":" .. itemId .. ":" .. string.upper(key)
	return planCache[uid]
end

function SkillPhaseExecutor.getCoverageReport(): CoverageReport
	SkillPhaseExecutor.ensureAllPlansBuilt()
	local pCount, wCount, hCount, invalidCount = 0, 0, 0, 0
	for _, plan in pairs(planCache) do
		if plan.category == "Pathway" then
			pCount += 1
		elseif plan.category == "Weapon" then
			wCount += 1
		elseif plan.category == "Herb" then
			hCount += 1
		end
		local ok = SkillPhaseExecutor.validatePlan(plan)
		if not ok then
			invalidCount += 1
		end
	end
	local total = pCount + wCount + hCount
	return {
		pathways = pCount,
		weapons = wCount,
		herbs = hCount,
		total = total,
		expectedTotal = 936,
		allValid = (invalidCount == 0 and total == 936),
		invalidCount = invalidCount,
	}
end

function SkillPhaseExecutor.getDiversityReport(): DiversityReport
	SkillPhaseExecutor.ensureAllPlansBuilt()
	local primCounts: { [string]: number } = {}
	for _, id in ipairs(ALL_MECH_IDS) do
		primCounts[id] = 0
	end

	local herbSigSet: { [string]: boolean } = {}
	local pathwaySigSet: { [string]: boolean } = {}
	local weaponSigSet: { [string]: boolean } = {}

	for _, h in ipairs(SpiritHerbRegistry.ALL) do
		local parts: { string } = {}
		for _, k in ipairs(SIX_KEYS) do
			local plan = planCache["herb:" .. h.id .. ":" .. k]
			if plan then
				table.insert(parts, k .. "=" .. plan.signature)
				primCounts[plan.primaryPrimitive] = (primCounts[plan.primaryPrimitive] or 0) + 1
			end
		end
		herbSigSet[table.concat(parts, "|")] = true
	end

	for _, p in ipairs(PathwayRegistry.ALL) do
		local parts: { string } = {}
		for _, k in ipairs(SIX_KEYS) do
			local plan = planCache["pathway:" .. p.id .. ":" .. k]
			if plan then
				table.insert(parts, k .. "=" .. plan.signature)
				primCounts[plan.primaryPrimitive] = (primCounts[plan.primaryPrimitive] or 0) + 1
			end
		end
		pathwaySigSet[table.concat(parts, "|")] = true
	end

	local seenWeapons: { [string]: boolean } = {}
	for _, ws in ipairs(WeaponSkillSpecs.getAllSpecs()) do
		if not seenWeapons[ws.weaponId] then
			seenWeapons[ws.weaponId] = true
			local pz = planCache["weapon:" .. ws.weaponId .. ":Z"]
			local px = planCache["weapon:" .. ws.weaponId .. ":X"]
			local sig = (if pz then "Z=" .. pz.signature else "") .. "|" .. (if px then "X=" .. px.signature else "")
			weaponSigSet[sig] = true
		end
		local plan = planCache["weapon:" .. ws.weaponId .. ":" .. ws.key]
		if plan then primCounts[plan.primaryPrimitive] = (primCounts[plan.primaryPrimitive] or 0) + 1 end
	end

	local function countKeys(tbl: { [string]: boolean }): number
		local n = 0
		for _ in pairs(tbl) do
			n += 1
		end
		return n
	end

	local activePrims = 0
	for _, id in ipairs(ALL_MECH_IDS) do
		if (primCounts[id] or 0) > 0 then
			activePrims += 1
		end
	end

	return {
		totalMoves = #SpiritHerbRegistry.ALL * 6 + #PathwayRegistry.ALL * 6 + WeaponSkillSpecs.count(),
		herbUniqueSignatures = countKeys(herbSigSet),
		herbTotalItems = #SpiritHerbRegistry.ALL,
		pathwayUniqueSignatures = countKeys(pathwaySigSet),
		pathwayTotalItems = #PathwayRegistry.ALL,
		weaponUniqueSignatures = countKeys(weaponSigSet),
		weaponTotalItems = WeaponSkillSpecs.WEAPON_COUNT,
		activeMechanicalPrimitiveCount = activePrims,
		primitiveCounts = primCounts,
	}
end

function SkillPhaseExecutor.executePlan(
	plan: SkillPhasePlan,
	ctx: { [string]: any },
	handlers: {
		[string]: (phase: PhaseSpec, ctx: { [string]: any }) -> (boolean?, { ReactionResult }?),
	}
): ExecutionResult
	local valid, errs = SkillPhaseExecutor.validatePlan(plan)
	if not valid then return {
		ok = false,
		uid = if plan and plan.uid then plan.uid else "invalid",
		executedCount = 0,
		cancelled = false,
		reactions = {},
		errors = errs,
	} end
	local executed = 0
	local allReactions: { ReactionResult } = {}
	for _, phase in ipairs(plan.phases) do
		if ctx.cancelled == true then return {
			ok = false,
			uid = plan.uid,
			executedCount = executed,
			cancelled = true,
			reactions = allReactions,
			errors = {},
		} end
		local fn = handlers[phase.primitive]
		if fn then
			local okCall, cont, rxList = pcall(fn, phase, ctx)
			if not okCall then
				table.insert(errs, tostring(cont))
			else
				executed += 1
				if type(rxList) == "table" then
					for _, rx in ipairs(rxList) do
						table.insert(allReactions, rx)
					end
				end
				if cont == false then return {
					ok = true,
					uid = plan.uid,
					executedCount = executed,
					cancelled = true,
					reactions = allReactions,
					errors = errs,
				} end
			end
		end
		if phase.mechPrimitive ~= nil then
			local mechFn = handlers[phase.mechPrimitive]
			if mechFn then
				local okMech, mCont, mRxList = pcall(mechFn, phase, ctx)
				if not okMech then
					table.insert(errs, tostring(mCont))
				else
					if type(mRxList) == "table" then
						for _, rx in ipairs(mRxList) do
							table.insert(allReactions, rx)
						end
					end
					if mCont == false then return {
						ok = true,
						uid = plan.uid,
						executedCount = executed,
						cancelled = true,
						reactions = allReactions,
						errors = errs,
					} end
				end
			end
		end
	end
	return {
		ok = #errs == 0,
		uid = plan.uid,
		executedCount = executed,
		cancelled = false,
		reactions = allReactions,
		errors = errs,
	}
end

return SkillPhaseExecutor
