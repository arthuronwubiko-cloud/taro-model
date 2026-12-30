--!strict
-- Pure Skill Phase Executor & Elemental StatusTagLedger (Headless-Safe)
-- Validates and executes all 16 canonical combat primitives (P01-P16) across ALL 936 + 60 = 996 moves:
--   * 180 Pathway moves     (30 Pathways x Z/X/C/V/F/G)
--   *  78 Weapon moves      (39 Weapons  x Z/X)
--   * 678 Spirit Herb moves (113 Herbs   x Z/X/C/V/F/G)
--   *  60 Combat Style moves (20 Styles  x Z/X/C)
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
local CombatStyleRegistry = require(Shared:WaitForChild("CombatStyleRegistry"))

export type PrimitiveName = "windup" | "dash" | "hitbox" | "aoeBurst" | "projectile" | "beam" | "cone" | "tether" | "trap" | "buff" | "debuff" | "heal" | "knockback" | "detonate" | "annularRing" | "channel"

export type PrimitiveCode = "P01" | "P02" | "P03" | "P04" | "P05" | "P06" | "P07" | "P08" | "P09" | "P10" | "P11" | "P12" | "P13" | "P14" | "P15" | "P16"

export type StatusTag = "Frost" | "Scorch" | "Storm" | "Focus"
export type ReactionName = "Shatter" | "Ignition" | "Foresight-Drain" | "Posture-Tax"
export type MoveCategory = "Pathway" | "Weapon" | "Herb" | "Style"

export type PhaseSpec = {
	primitive: string,
	duration: number,
	range: number?,
	radius: number?,
	innerRadius: number?,
	height: number?,
	angleDeg: number?,
	dmgRatio: number?,
	speed: number?,
	impulse: number?,
	holdSec: number?,
	sweetSpotSec: number?,
	tickCount: number?,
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
	styles: number,
	coreTotal: number,
	total: number,
	expectedCoreTotal: number,
	expectedStyles: number,
	expectedTotal: number,
	primitiveCount: number,
	allValid: boolean,
	invalidCount: number,
}

type ReactionDef = {
	name: ReactionName,
	bonusDmgMult: number,
	postureTax: number,
	foresightDrain: number,
}

local SkillPhaseExecutor = {}

SkillPhaseExecutor.PRIMITIVES = {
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
	"annularRing",
	"channel",
} :: { PrimitiveName }

SkillPhaseExecutor.PRIMITIVE_COUNT = #SkillPhaseExecutor.PRIMITIVES

SkillPhaseExecutor.PRIMITIVE_CODES = {
	P01 = "windup",
	P02 = "dash",
	P03 = "hitbox",
	P04 = "aoeBurst",
	P05 = "projectile",
	P06 = "beam",
	P07 = "cone",
	P08 = "tether",
	P09 = "trap",
	P10 = "buff",
	P11 = "debuff",
	P12 = "heal",
	P13 = "knockback",
	P14 = "detonate",
	P15 = "annularRing",
	P16 = "channel",
} :: { [PrimitiveCode]: PrimitiveName }

SkillPhaseExecutor.PRIMITIVE_TO_CODE = {} :: { [string]: PrimitiveCode }
local VALID_PRIMITIVES: { [string]: boolean } = {}
for code, name in pairs(SkillPhaseExecutor.PRIMITIVE_CODES) do
	VALID_PRIMITIVES[name] = true
	SkillPhaseExecutor.PRIMITIVE_TO_CODE[name] = code
end

local STATUS_TAG_TTL_SEC = 6.0
local SIX_KEYS = { "Z", "X", "C", "V", "F", "G" }

-- Per-target StatusTagLedger: [targetId] -> { [tag] -> expiresAt }
local statusLedger: { [unknown]: { [StatusTag]: number } } = {}
local planCache: { [string]: SkillPhasePlan } = {}
local allBuilt = false

local function reactionPairKey(a: StatusTag, b: StatusTag): string
	if a < b then return a .. "+" .. b end
	return b .. "+" .. a
end

local REACTION_TABLE: { [string]: ReactionDef } = {
	[reactionPairKey("Frost", "Scorch")] = {
		name = "Shatter",
		bonusDmgMult = 0.28,
		postureTax = 8,
		foresightDrain = 0,
	},
	[reactionPairKey("Scorch", "Storm")] = {
		name = "Ignition",
		bonusDmgMult = 0.24,
		postureTax = 6,
		foresightDrain = 0,
	},
	[reactionPairKey("Storm", "Focus")] = {
		name = "Foresight-Drain",
		bonusDmgMult = 0.14,
		postureTax = 10,
		foresightDrain = 1,
	},
	[reactionPairKey("Focus", "Frost")] = {
		name = "Posture-Tax",
		bonusDmgMult = 0.16,
		postureTax = 22,
		foresightDrain = 0,
	},
}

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
	then
		return "Storm"
	end
	return "Focus"
end

function SkillPhaseExecutor.validatePrimitive(name: string): boolean return type(name) == "string" and VALID_PRIMITIVES[name] == true end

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
		if type(ph.duration) ~= "number" or ph.duration ~= ph.duration or ph.duration < 0 or ph.duration > 10 then table.insert(errs, string.format("Phase %d invalid duration: %s", i, tostring(ph.duration))) end
		if ph.range ~= nil and (type(ph.range) ~= "number" or ph.range ~= ph.range or ph.range < 0) then table.insert(errs, string.format("Phase %d invalid range", i)) end
		if ph.radius ~= nil and (type(ph.radius) ~= "number" or ph.radius ~= ph.radius or ph.radius < 0) then table.insert(errs, string.format("Phase %d invalid radius", i)) end
	end
	return #errs == 0, errs
end

-- === StatusTagLedger ===

function SkillPhaseExecutor.applyStatusTag(targetId: unknown, tag: StatusTag, nowOverride: number?, ttlSec: number?): ReactionResult?
	if targetId == nil or not tag then return nil end
	local now = if type(nowOverride) == "number" then nowOverride else os.clock()
	local ttl = math.max(0.5, ttlSec or STATUS_TAG_TTL_SEC)
	local bucket = statusLedger[targetId]
	if not bucket then
		bucket = {}
		statusLedger[targetId] = bucket
	end

	-- Purge expired tags and check for symmetric reaction match first
	local expired: { StatusTag } = {}
	local matchedTag: StatusTag? = nil
	local matchedDef: ReactionDef? = nil
	for existingTag, expiresAt in pairs(bucket) do
		if now >= expiresAt then
			table.insert(expired, existingTag)
		elseif existingTag ~= tag and not matchedTag then
			local pairDef = REACTION_TABLE[reactionPairKey(existingTag, tag)]
			if pairDef then
				matchedTag = existingTag
				matchedDef = pairDef
			end
		end
	end
	local bucketMut = bucket :: { [StatusTag]: number? }
	for _, eTag in ipairs(expired) do
		bucketMut[eTag] = nil
	end

	if matchedTag ~= nil and matchedDef ~= nil then
		local consumed: StatusTag = matchedTag
		local def: ReactionDef = matchedDef
		bucketMut[consumed] = nil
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

function SkillPhaseExecutor.getActiveTags(targetId: unknown, nowOverride: number?): { [StatusTag]: number }
	local out: { [StatusTag]: number } = {}
	local bucket = statusLedger[targetId]
	if not bucket then return out end
	local now = if type(nowOverride) == "number" then nowOverride else os.clock()
	for tag, exp in pairs(bucket) do
		if now < exp then out[tag] = exp end
	end
	return out
end

function SkillPhaseExecutor.clearTargetTags(targetId: unknown) statusLedger[targetId] = nil end

function SkillPhaseExecutor.resetLedger() table.clear(statusLedger) end

-- === Plan Synthesis for ALL 936/936 Moves ===

local function buildHerbPlan(herbDef: any, key: string): SkillPhasePlan
	local spec = SpiritHerbRegistry.getSkillSpec(herbDef.id, key)
	local behavior = if spec then spec.behavior else "Projectile"
	local range = if spec then spec.range else 48
	local radius = if spec then spec.radius else 14
	local windup = if spec and spec.windup then spec.windup else 0.12
	local tag = inferStatusTagFromText((herbDef.id or "") .. " " .. (herbDef.name or ""))
	local phases: { PhaseSpec } = {
		{ primitive = "windup", duration = windup },
	}
	if behavior == "Projectile" then
		table.insert(phases, {
			primitive = "projectile",
			duration = 0.18,
			range = range,
			radius = radius,
			speed = 155,
			dmgRatio = 1.0,
			statusTag = tag,
		})
	elseif behavior == "PiercingBeam" then
		table.insert(phases, { primitive = "beam", duration = 0.28, range = range, radius = radius, dmgRatio = 1.0, statusTag = tag })
	elseif behavior == "LinearDash" then
		table.insert(phases, { primitive = "dash", duration = 0.20, range = math.min(range, 36) })
		table.insert(phases, { primitive = "hitbox", duration = 0.12, range = 14, radius = radius, dmgRatio = 1.0, statusTag = tag })
	elseif behavior == "GrabSlam" then
		table.insert(phases, { primitive = "tether", duration = 0.16, range = range, radius = radius * 0.65, dmgRatio = 0.35 })
		table.insert(phases, { primitive = "aoeBurst", duration = 0.18, range = 18, radius = radius, dmgRatio = 0.65, statusTag = tag })
		table.insert(phases, { primitive = "knockback", duration = 0.10, range = radius, impulse = 44 })
	elseif behavior == "ZoneDomain" then
		table.insert(phases, {
			primitive = "trap",
			duration = math.max(1.5, (spec and spec.duration) or 4.0),
			range = range,
			radius = radius,
			dmgRatio = 0.70,
			statusTag = tag,
		})
		table.insert(phases, { primitive = "debuff", duration = 0.12, range = range, radius = radius, debuffStat = "slow" })
	elseif behavior == "SureHitTeleport" then
		table.insert(phases, { primitive = "dash", duration = 0.08, range = math.min(range, 60) })
		table.insert(phases, { primitive = "aoeBurst", duration = 0.14, range = 12, radius = radius, dmgRatio = 1.0, statusTag = tag })
	elseif behavior == "ToggleTransform" then
		table.insert(phases, { primitive = "buff", duration = 0.16, buffStat = "beast_form" })
		table.insert(phases, { primitive = "aoeBurst", duration = 0.18, range = 0, radius = radius, dmgRatio = 0.45, statusTag = tag })
	elseif behavior == "FlightChannel" then
		table.insert(phases, { primitive = "channel", duration = 0.25, holdSec = 0.6, sweetSpotSec = 1.34, tickCount = 3, dmgRatio = 0.20, statusTag = tag })
		table.insert(phases, { primitive = "buff", duration = 0.10, buffStat = "flight" })
	elseif behavior == "CounterShield" then
		table.insert(phases, {
			primitive = "channel",
			duration = math.max(0.4, (spec and spec.duration) or 0.75),
			holdSec = 0.75,
			sweetSpotSec = 1.34,
			buffStat = "counter_shield",
		})
		table.insert(phases, {
			primitive = "buff",
			duration = math.max(0.4, (spec and spec.duration) or 0.75),
			buffStat = "counter_shield",
		})
	elseif behavior == "GiantFinisher" then
		table.insert(phases, {
			primitive = "cone",
			duration = 0.20,
			range = math.max(22, range * 0.65),
			angleDeg = 75,
			dmgRatio = 0.30,
			statusTag = tag,
		})
		table.insert(phases, {
			primitive = "annularRing",
			duration = 0.22,
			innerRadius = 4.5,
			radius = math.max(16, radius),
			height = 3.2,
			dmgRatio = 0.45,
			statusTag = tag,
		})
		table.insert(phases, { primitive = "detonate", duration = 0.15, range = range * 0.5, radius = radius, dmgRatio = 0.25 })
		table.insert(phases, { primitive = "knockback", duration = 0.10, range = radius, impulse = 62 })
	else
		table.insert(phases, { primitive = "aoeBurst", duration = 0.18, range = range, radius = radius, dmgRatio = 1.0, statusTag = tag })
	end
	if herbDef.id == "phoenix" and (key == "F" or key == "V") then table.insert(phases, { primitive = "heal", duration = 0.08, healPct = 0.22 }) end
	return {
		uid = "herb:" .. herbDef.id .. ":" .. key,
		category = "Herb",
		itemId = herbDef.id,
		key = key,
		guardBreak = spec ~= nil and spec.guardBreak == true,
		statusTag = tag,
		phases = phases,
	}
end

local function buildPathwayPlan(pathDef: { id: string, name: string }, key: string): SkillPhasePlan
	local tag = inferStatusTagFromText((pathDef.id or "") .. " " .. (pathDef.name or ""))
	local phases: { PhaseSpec } = {}
	local guardBreak = (key == "C" or key == "V" or key == "G")
	if key == "Z" then
		table.insert(phases, { primitive = "windup", duration = 0.10 })
		table.insert(phases, {
			primitive = "projectile",
			duration = 0.16,
			range = 42,
			radius = 12,
			speed = 165,
			dmgRatio = 1.0,
			statusTag = tag,
		})
	elseif key == "X" then
		table.insert(phases, { primitive = "windup", duration = 0.10 })
		table.insert(phases, { primitive = "dash", duration = 0.18, range = 26 })
		table.insert(phases, { primitive = "cone", duration = 0.14, range = 22, angleDeg = 75, dmgRatio = 1.0, statusTag = tag })
	elseif key == "C" then
		table.insert(phases, { primitive = "windup", duration = 0.16 })
		table.insert(phases, { primitive = "channel", duration = 0.22, holdSec = 0.65, sweetSpotSec = 1.34, tickCount = 3, dmgRatio = 0.20, statusTag = tag })
		table.insert(phases, { primitive = "beam", duration = 0.26, range = 64, radius = 12, dmgRatio = 0.80, statusTag = tag })
		table.insert(phases, { primitive = "debuff", duration = 0.08, range = 48, radius = 16, debuffStat = "posture" })
	elseif key == "V" then
		table.insert(phases, { primitive = "windup", duration = 0.16 })
		table.insert(phases, { primitive = "tether", duration = 0.18, range = 28, radius = 14, dmgRatio = 0.35 })
		table.insert(phases, { primitive = "aoeBurst", duration = 0.18, range = 18, radius = 18, dmgRatio = 0.65, statusTag = tag })
		table.insert(phases, { primitive = "knockback", duration = 0.10, range = 18, impulse = 46 })
	elseif key == "F" then
		table.insert(phases, { primitive = "windup", duration = 0.12 })
		table.insert(phases, { primitive = "trap", duration = 3.0, range = 24, radius = 18, dmgRatio = 0.65, statusTag = tag })
		table.insert(phases, { primitive = "buff", duration = 0.12, buffStat = "focus_ward" })
		if pathDef.id == "verdant_matron" or pathDef.id == "solar_herald" or pathDef.id == "chronos_weaver" then table.insert(phases, { primitive = "heal", duration = 0.08, healPct = 0.10 }) end
	else
		-- G Giant Finisher (includes P15 jumpable annularRing shockwave)
		table.insert(phases, { primitive = "windup", duration = 0.28 })
		table.insert(phases, { primitive = "annularRing", duration = 0.24, innerRadius = 5.0, radius = 26, height = 3.2, dmgRatio = 0.52, statusTag = tag })
		table.insert(phases, { primitive = "aoeBurst", duration = 0.20, range = 28, radius = 22, dmgRatio = 0.20, statusTag = tag })
		table.insert(phases, { primitive = "detonate", duration = 0.16, range = 28, radius = 26, dmgRatio = 0.28, statusTag = tag })
		table.insert(phases, { primitive = "knockback", duration = 0.12, range = 26, impulse = 64 })
	end
	return {
		uid = "pathway:" .. pathDef.id .. ":" .. key,
		category = "Pathway",
		itemId = pathDef.id,
		key = key,
		guardBreak = guardBreak,
		statusTag = tag,
		phases = phases,
	}
end

local function buildStylePlan(styleDef: CombatStyleRegistry.CombatStyleDef, mv: CombatStyleRegistry.CombatStyleMove): SkillPhasePlan
	local tag = inferStatusTagFromText(styleDef.id .. " " .. styleDef.name .. " " .. mv.name)
	local phases: { PhaseSpec } = {}
	table.insert(phases, { primitive = "windup", duration = 0.10 })
	local arch = mv.archetype
	if arch == "Projectile" then
		table.insert(phases, { primitive = "projectile", duration = 0.16, range = mv.range, radius = mv.radius, speed = 150, dmgRatio = 1.0, statusTag = tag })
	elseif arch == "LinearDash" then
		table.insert(phases, { primitive = "dash", duration = 0.18, range = math.min(mv.range, 36) })
		table.insert(phases, { primitive = "hitbox", duration = 0.12, range = 14, radius = mv.radius, dmgRatio = 1.0, statusTag = tag })
	elseif arch == "PiercingBeam" then
		table.insert(phases, { primitive = "beam", duration = 0.24, range = mv.range, radius = mv.radius, dmgRatio = 1.0, statusTag = tag })
	elseif arch == "GrabSlam" then
		table.insert(phases, { primitive = "tether", duration = 0.14, range = mv.range, radius = mv.radius * 0.7, dmgRatio = 0.35 })
		table.insert(phases, { primitive = "aoeBurst", duration = 0.16, range = 14, radius = mv.radius, dmgRatio = 0.65, statusTag = tag })
		table.insert(phases, { primitive = "knockback", duration = 0.10, range = mv.radius, impulse = 42 })
	elseif arch == "GiantFinisher" then
		table.insert(phases, { primitive = "channel", duration = 0.20, holdSec = 0.6, sweetSpotSec = 1.34, tickCount = 3, dmgRatio = 0.25, statusTag = tag })
		table.insert(phases, { primitive = "annularRing", duration = 0.22, innerRadius = 4.0, radius = mv.radius, height = 3.2, dmgRatio = 0.50, statusTag = tag })
		table.insert(phases, { primitive = "detonate", duration = 0.14, range = mv.range, radius = mv.radius, dmgRatio = 0.25, statusTag = tag })
	else
		table.insert(phases, { primitive = "cone", duration = 0.16, range = math.max(22, mv.range), angleDeg = 75, dmgRatio = 1.0, statusTag = tag })
	end
	return {
		uid = "style:" .. styleDef.id .. ":" .. mv.key,
		category = "Style",
		itemId = styleDef.id,
		key = mv.key,
		guardBreak = mv.guardBreak == true,
		statusTag = tag,
		phases = phases,
	}
end

local function buildWeaponPlan(spec: WeaponSkillSpecs.WeaponMoveSpec): SkillPhasePlan
	local phases: { PhaseSpec } = {}
	for _, p in ipairs(spec.phases) do
		table.insert(phases, {
			primitive = p.primitive,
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
	return {
		uid = "weapon:" .. spec.weaponId .. ":" .. spec.key,
		category = "Weapon",
		itemId = spec.weaponId,
		key = spec.key,
		guardBreak = spec.guardBreak,
		statusTag = spec.statusTag :: StatusTag?,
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
	for _, st in ipairs(CombatStyleRegistry.ALL) do
		for _, mv in ipairs(st.moves) do
			local plan = buildStylePlan(st, mv)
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
	local pCount, wCount, hCount, sCount, invalidCount = 0, 0, 0, 0, 0
	for _, plan in pairs(planCache) do
		if plan.category == "Pathway" then
			pCount += 1
		elseif plan.category == "Weapon" then
			wCount += 1
		elseif plan.category == "Herb" then
			hCount += 1
		elseif plan.category == "Style" then
			sCount += 1
		end
		local ok = SkillPhaseExecutor.validatePlan(plan)
		if not ok then
			invalidCount += 1
		end
	end
	local coreTotal = pCount + wCount + hCount
	local total = coreTotal + sCount
	return {
		pathways = pCount,
		weapons = wCount,
		herbs = hCount,
		styles = sCount,
		coreTotal = coreTotal,
		total = total,
		expectedCoreTotal = 936,
		expectedStyles = 60,
		expectedTotal = 996,
		primitiveCount = SkillPhaseExecutor.PRIMITIVE_COUNT,
		allValid = (invalidCount == 0 and coreTotal == 936 and sCount == 60),
		invalidCount = invalidCount,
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
