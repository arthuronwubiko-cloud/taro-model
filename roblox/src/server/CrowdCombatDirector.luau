--!strict
-- 2-Token Crowd Combat Director (Server-Authoritative)
-- Prevents mob dogpiling and guarantees readable, fair multi-attacker telegraphs:
--   * maxTokens = 2 per defender (1 = light, 2 = heavy)
--   * 360 ms global telegraph stagger between consecutive attack windups
--   * 100 ms anti-starvation priority re-score queue
--   * Unified releaseToken(mobId, reason) on strike / parry / hitstun / leash / death
--   * Camera-frustum windup gate: dot >= 0.38 within 55 studs; emits ThreatArcSync
--     and CombatFeedback { type = "ThreatArc" } >= 450 ms early when off-screen.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))

export type TokenReason = "strike" | "parry" | "hitstun" | "leash" | "death" | "manual" | "expired"

export type TokenGrant = {
	mobId: any,
	targetId: any,
	cost: number,
	isHeavy: boolean,
	grantedAt: number,
	expiresAt: number,
	telegraphLeadSec: number,
}

export type PendingRequest = {
	mobId: any,
	targetId: any,
	cost: number,
	isHeavy: boolean,
	distance: number,
	enqueuedAt: number,
	priorityScore: number,
}

export type DirectorConfig = {
	maxTokensPerDefender: number?,
	globalStaggerSec: number?,
	antiStarvationIntervalSec: number?,
	frustumDotMin: number?,
	frustumRangeStuds: number?,
	threatArcLeadSec: number?,
	tokenTimeoutSec: number?,
	onThreatArcEmit: ((target: any, payload: { [string]: any }) -> ())?,
}

export type WindupInfo = {
	mobId: any,
	target: any,
	attackerPos: Vector3,
	targetPos: Vector3,
	targetLook: Vector3,
	telegraphCue: "Parryable" | "Unblockable",
	leadSec: number?,
	isHeavy: boolean?,
}

export type ReleaseRecord = {
	mobId: any,
	targetId: any,
	reason: string,
	releasedAt: number,
}

local CrowdCombatDirector = {}

local MAX_TOKENS_PER_DEFENDER = 2
local LIGHT_TOKEN_COST = 1
local HEAVY_TOKEN_COST = 2
local GLOBAL_TELEGRAPH_STAGGER_SEC = 0.360
local ANTI_STARVATION_INTERVAL_SEC = 0.100
local FRUSTUM_DOT_MIN = 0.38
local FRUSTUM_RANGE_STUDS = 55.0
local THREAT_ARC_LEAD_SEC = 0.450
local DEFAULT_TOKEN_TIMEOUT_SEC = 3.2

CrowdCombatDirector.MAX_TOKENS_PER_DEFENDER = MAX_TOKENS_PER_DEFENDER
CrowdCombatDirector.LIGHT_TOKEN_COST = LIGHT_TOKEN_COST
CrowdCombatDirector.HEAVY_TOKEN_COST = HEAVY_TOKEN_COST
CrowdCombatDirector.GLOBAL_TELEGRAPH_STAGGER_SEC = GLOBAL_TELEGRAPH_STAGGER_SEC
CrowdCombatDirector.ANTI_STARVATION_INTERVAL_SEC = ANTI_STARVATION_INTERVAL_SEC
CrowdCombatDirector.FRUSTUM_DOT_MIN = FRUSTUM_DOT_MIN
CrowdCombatDirector.FRUSTUM_RANGE_STUDS = FRUSTUM_RANGE_STUDS
CrowdCombatDirector.THREAT_ARC_LEAD_SEC = THREAT_ARC_LEAD_SEC

local initialized = false
local maxTokens = MAX_TOKENS_PER_DEFENDER
local currentSeaId = 1
local globalStaggerSec = GLOBAL_TELEGRAPH_STAGGER_SEC
local antiStarvationIntervalSec = ANTI_STARVATION_INTERVAL_SEC
local frustumDotMin = FRUSTUM_DOT_MIN
local frustumRangeStuds = FRUSTUM_RANGE_STUDS
local threatArcLeadSec = THREAT_ARC_LEAD_SEC
local tokenTimeoutSec = DEFAULT_TOKEN_TIMEOUT_SEC
local threatArcCallback: ((target: any, payload: { [string]: any }) -> ())? = nil

local activeByMob: { [any]: TokenGrant } = {}
local usedByTarget: { [any]: number } = {}
local pendingByMob: { [any]: PendingRequest } = {}
local waitStartedByMob: { [any]: number } = {}
local lastGlobalWindupAt = -10.0
local lastRescoreAt = -10.0
local totalReleases = 0
local releaseCountsByReason: { [string]: number } = {}
local threatArcEmitCount = 0

local function getNow(nowOverride: number?): number
	if type(nowOverride) == "number" and nowOverride == nowOverride then return nowOverride end
	return os.clock()
end

local function computePriority(req: PendingRequest, now: number): number
	local waitSec = math.max(0, now - (waitStartedByMob[req.mobId] or req.enqueuedAt))
	-- Anti-starvation: wait time grows sharply after 0.6s so distant/queued mobs always get a turn
	local waitBoost = waitSec * 3.2
	local rangeScore = math.clamp(1.0 - (req.distance / 60.0), 0.0, 1.0) * 1.4
	local heavyTieBreak = if req.isHeavy then 0.25 else 0.0
	return waitBoost + rangeScore + heavyTieBreak
end

local function rescorePendingQueue(now: number)
	if (now - lastRescoreAt) < antiStarvationIntervalSec then return end
	lastRescoreAt = now
	for _, req in pairs(pendingByMob) do
		req.priorityScore = computePriority(req, now)
	end
end

local function sweepExpiredTokens(now: number)
	local expired: { any } = {}
	for mobId, grant in pairs(activeByMob) do
		if now >= grant.expiresAt then table.insert(expired, mobId) end
	end
	for i = 1, #expired do
		CrowdCombatDirector.releaseToken(expired[i], "expired")
	end
end

local function hasHighestPriorityForTarget(mobId: any, targetId: any, cost: number): boolean
	local selfReq = pendingByMob[mobId]
	if not selfReq then return true end
	local avail = maxTokens - (usedByTarget[targetId] or 0)
	if avail < cost then return false end
	for otherMobId, otherReq in pairs(pendingByMob) do
		if otherMobId ~= mobId and otherReq.targetId == targetId and otherReq.cost <= avail then
			if otherReq.priorityScore > selfReq.priorityScore + 1e-4 then return false end
		end
	end
	return true
end

function CrowdCombatDirector.init(opts: DirectorConfig?): any
	initialized = true
	if opts then
		if type(opts.maxTokensPerDefender) == "number" and opts.maxTokensPerDefender >= 1 then maxTokens = math.floor(opts.maxTokensPerDefender) end
		if type(opts.globalStaggerSec) == "number" and opts.globalStaggerSec >= 0 then globalStaggerSec = opts.globalStaggerSec end
		if type(opts.antiStarvationIntervalSec) == "number" and opts.antiStarvationIntervalSec > 0 then antiStarvationIntervalSec = opts.antiStarvationIntervalSec end
		if type(opts.frustumDotMin) == "number" then frustumDotMin = opts.frustumDotMin end
		if type(opts.frustumRangeStuds) == "number" and opts.frustumRangeStuds > 0 then frustumRangeStuds = opts.frustumRangeStuds end
		if type(opts.threatArcLeadSec) == "number" and opts.threatArcLeadSec >= 0 then threatArcLeadSec = opts.threatArcLeadSec end
		if type(opts.tokenTimeoutSec) == "number" and opts.tokenTimeoutSec > 0.25 then tokenTimeoutSec = opts.tokenTimeoutSec end
		if opts.onThreatArcEmit ~= nil then threatArcCallback = opts.onThreatArcEmit end
	end
	return CrowdCombatDirector
end

function CrowdCombatDirector.isInitialized(): boolean return initialized end

function CrowdCombatDirector.requestToken(mobId: any, targetId: any, isHeavy: boolean, distance: number?, nowOverride: number?): (boolean, string, TokenGrant?)
	if mobId == nil or targetId == nil then return false, "InvalidIds", nil end
	local now = getNow(nowOverride)
	sweepExpiredTokens(now)
	rescorePendingQueue(now)

	local cost = if isHeavy then HEAVY_TOKEN_COST else LIGHT_TOKEN_COST
	local existing = activeByMob[mobId]
	if existing then
		if existing.targetId == targetId then return true, "AlreadyHeld", existing end
		CrowdCombatDirector.releaseToken(mobId, "manual")
	end

	local dist = if type(distance) == "number" and distance >= 0 then distance else 12.0
	local req = pendingByMob[mobId]
	if not req then
		if not waitStartedByMob[mobId] then waitStartedByMob[mobId] = now end
		req = {
			mobId = mobId,
			targetId = targetId,
			cost = cost,
			isHeavy = isHeavy,
			distance = dist,
			enqueuedAt = now,
			priorityScore = 0,
		}
		req.priorityScore = computePriority(req, now)
		pendingByMob[mobId] = req
	else
		req.targetId = targetId
		req.cost = cost
		req.isHeavy = isHeavy
		req.distance = dist
		req.priorityScore = computePriority(req, now)
	end

	local used = usedByTarget[targetId] or 0
	if (used + cost) > maxTokens then return false, "TokensExhausted", nil end
	if (now - lastGlobalWindupAt) < globalStaggerSec then return false, "GlobalStagger", nil end
	if not hasHighestPriorityForTarget(mobId, targetId, cost) then return false, "QueuedLowerPriority", nil end

	pendingByMob[mobId] = nil
	waitStartedByMob[mobId] = nil
	usedByTarget[targetId] = used + cost
	lastGlobalWindupAt = now

	local grant: TokenGrant = {
		mobId = mobId,
		targetId = targetId,
		cost = cost,
		isHeavy = isHeavy,
		grantedAt = now,
		expiresAt = now + tokenTimeoutSec,
		telegraphLeadSec = threatArcLeadSec,
	}
	activeByMob[mobId] = grant
	return true, "Granted", grant
end

function CrowdCombatDirector.releaseToken(mobId: any, reason: TokenReason | string?): boolean
	if mobId == nil then return false end
	pendingByMob[mobId] = nil
	local grant = activeByMob[mobId]
	if not grant then return false end
	activeByMob[mobId] = nil
	waitStartedByMob[mobId] = nil
	local used = usedByTarget[grant.targetId] or 0
	local remaining = math.max(0, used - grant.cost)
	usedByTarget[grant.targetId] = if remaining > 0 then remaining else nil

	local rKey = if type(reason) == "string" and reason ~= "" then reason else "manual"
	totalReleases += 1
	releaseCountsByReason[rKey] = (releaseCountsByReason[rKey] or 0) + 1
	return true
end

function CrowdCombatDirector.isTargetInFrustum(attackerPos: Vector3, targetPos: Vector3, targetLook: Vector3): (boolean, number, number)
	local dx = attackerPos.X - targetPos.X
	local dy = attackerPos.Y - targetPos.Y
	local dz = attackerPos.Z - targetPos.Z
	local dist = math.sqrt(dx * dx + dy * dy + dz * dz)
	if dist > frustumRangeStuds then return false, 0.0, dist end
	if dist < 0.01 then return true, 1.0, dist end
	local lx, lz = targetLook.X, targetLook.Z
	local lMag = math.sqrt(lx * lx + lz * lz)
	if lMag < 0.001 then return true, 1.0, dist end
	local fMag = math.sqrt(dx * dx + dz * dz)
	if fMag < 0.001 then return true, 1.0, dist end
	local dot = (lx / lMag) * (dx / fMag) + (lz / lMag) * (dz / fMag)
	return dot >= frustumDotMin, dot, dist
end

local function fireThreatArcToClient(target: any, payload: { [string]: any })
	threatArcEmitCount += 1
	if threatArcCallback then pcall(threatArcCallback, target, payload) end
	if target == nil then return end
	local okArc, arcEv = pcall(Remotes.getEvent, "ThreatArcSync")
	if okArc and arcEv and type(arcEv.FireClient) == "function" then pcall(function() arcEv:FireClient(target, payload) end) end
	local okFb, fbEv = pcall(Remotes.getEvent, "CombatFeedback")
	if okFb and fbEv and type(fbEv.FireClient) == "function" then pcall(function() fbEv:FireClient(target, payload) end) end
end

-- Camera-frustum windup gate: returns (isOffScreen, payload) and emits ThreatArcSync + CombatFeedback
-- >= 450 ms early whenever an attacker within 55 studs winds up outside dot >= 0.38.
function CrowdCombatDirector.evaluateWindupFrustum(info: WindupInfo): (boolean, { [string]: any }?)
	local inFrustum, dot, dist = CrowdCombatDirector.isTargetInFrustum(info.attackerPos, info.targetPos, info.targetLook)
	if dist > frustumRangeStuds or inFrustum then return false, nil end
	local dx = info.attackerPos.X - info.targetPos.X
	local dz = info.attackerPos.Z - info.targetPos.Z
	local mag = math.sqrt(dx * dx + dz * dz)
	local dirX = if mag > 0.001 then (dx / mag) else 0.0
	local dirZ = if mag > 0.001 then (dz / mag) else -1.0
	local leadSec = math.max(threatArcLeadSec, info.leadSec or threatArcLeadSec)
	local isUnblockable = info.telegraphCue == "Unblockable"
	local payload: { [string]: any } = {
		type = "ThreatArc",
		kind = "ThreatArc",
		telegraphCue = info.telegraphCue,
		color = if isUnblockable then Color3.fromRGB(204, 54, 62) else Color3.fromRGB(214, 168, 52),
		attackerPos = info.attackerPos,
		direction = Vector3.new(dirX, 0, dirZ),
		distance = dist,
		dot = dot,
		leadSec = leadSec,
		isHeavy = info.isHeavy == true,
	}
	fireThreatArcToClient(info.target, payload)
	return true, payload
end

function CrowdCombatDirector.notifyWindup(mobId: any, target: any, attackerPos: Vector3, telegraphCue: "Parryable" | "Unblockable", leadSec: number?, isHeavy: boolean?): boolean
	if not target then return false end
	local char = if typeof(target) == "Instance" and (target :: Instance):IsA("Player") then (target :: Player).Character else nil
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp then return false end
	local offScreen = CrowdCombatDirector.evaluateWindupFrustum({
		mobId = mobId,
		target = target,
		attackerPos = attackerPos,
		targetPos = hrp.Position,
		targetLook = hrp.CFrame.LookVector,
		telegraphCue = telegraphCue,
		leadSec = leadSec,
		isHeavy = isHeavy,
	})
	return offScreen
end

function CrowdCombatDirector.tick(nowOverride: number?): number
	local now = getNow(nowOverride)
	sweepExpiredTokens(now)
	rescorePendingQueue(now)
	local count = 0
	for _ in pairs(activeByMob) do
		count += 1
	end
	return count
end

function CrowdCombatDirector.getTokenCount(targetId: any): number return usedByTarget[targetId] or 0 end

function CrowdCombatDirector.getMaxTokens(): number return maxTokens end

-- Sea-scaled cap hook: defaults to 2 per defender across all Seas unless explicitly overridden.
function CrowdCombatDirector.getMaxTokensForSea(seaId: number): number
	local clampedSea = math.clamp(math.floor(seaId), 1, 3)
	if clampedSea >= 3 then return MAX_TOKENS_PER_DEFENDER end
	if clampedSea == 2 then return MAX_TOKENS_PER_DEFENDER end
	return MAX_TOKENS_PER_DEFENDER
end

function CrowdCombatDirector.setSeaCap(seaId: number, overrideCap: number?): number
	currentSeaId = math.clamp(math.floor(seaId), 1, 3)
	if type(overrideCap) == "number" and overrideCap >= 1 then
		maxTokens = math.clamp(math.floor(overrideCap), 1, 6)
	else
		maxTokens = CrowdCombatDirector.getMaxTokensForSea(currentSeaId)
	end
	return maxTokens
end

function CrowdCombatDirector.getActiveTokens(): { [any]: TokenGrant }
	local out: { [any]: TokenGrant } = {}
	for k, v in pairs(activeByMob) do
		out[k] = v
	end
	return out
end

function CrowdCombatDirector.getDiagnostics(): {
	initialized: boolean,
	maxTokens: number,
	seaId: number,
	globalStaggerSec: number,
	antiStarvationIntervalSec: number,
	frustumDotMin: number,
	frustumRangeStuds: number,
	threatArcLeadSec: number,
	totalReleases: number,
	releaseCountsByReason: { [string]: number },
	threatArcEmitCount: number,
	pendingCount: number,
}
	local pCount = 0
	for _ in pairs(pendingByMob) do
		pCount += 1
	end
	return {
		initialized = initialized,
		maxTokens = maxTokens,
		seaId = currentSeaId,
		globalStaggerSec = globalStaggerSec,
		antiStarvationIntervalSec = antiStarvationIntervalSec,
		frustumDotMin = frustumDotMin,
		frustumRangeStuds = frustumRangeStuds,
		threatArcLeadSec = threatArcLeadSec,
		totalReleases = totalReleases,
		releaseCountsByReason = releaseCountsByReason,
		threatArcEmitCount = threatArcEmitCount,
		pendingCount = pCount,
	}
end

function CrowdCombatDirector.cleanupTarget(targetId: any)
	local toRelease: { any } = {}
	for mobId, grant in pairs(activeByMob) do
		if grant.targetId == targetId then table.insert(toRelease, mobId) end
	end
	for i = 1, #toRelease do
		CrowdCombatDirector.releaseToken(toRelease[i], "manual")
	end
	for mobId, req in pairs(pendingByMob) do
		if req.targetId == targetId then
			pendingByMob[mobId] = nil
			waitStartedByMob[mobId] = nil
		end
	end
	usedByTarget[targetId] = nil
end

function CrowdCombatDirector.reset()
	table.clear(activeByMob)
	table.clear(usedByTarget)
	table.clear(pendingByMob)
	table.clear(waitStartedByMob)
	lastGlobalWindupAt = -10.0
	lastRescoreAt = -10.0
	totalReleases = 0
	table.clear(releaseCountsByReason)
	threatArcEmitCount = 0
end

return CrowdCombatDirector
