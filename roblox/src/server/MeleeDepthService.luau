--!strict
-- Melee Depth Service (Server-Authoritative)
-- Owns:
--   1. M1 Feints: R/Q cancel during early M1 startup (<= 0.16s) with 2.0s cooldown
--   2. Aerial Launcher ("Uptilt") on M1 Hit 3 + Jump (1.25s window) & Air-Slam finisher
--   3. 90ms Simultaneous Heavy Blade Clash (0 dmg, neutral pushback, symmetric stun-reset)
--   4. Post-Death Combat Breakdown Tracker & CombatRecapSync dispatch (cleared on respawn/leave)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CombatConfig = require(Shared:WaitForChild("CombatConfig"))
local Remotes = require(Shared:WaitForChild("Remotes"))

export type FeintState = {
	activeUntil: number,
	cooldownUntil: number,
	lastFeintAt: number,
	lastKey: string,
	m1StartupAt: number,
	count: number,
	lastCastSeqId: number?,
}

export type FeintResult = {
	ok: boolean,
	reason: string?,
	feintActiveUntil: number?,
	cooldownUntil: number?,
	inputKey: string?,
	energyCost: number?,
	feintState: FeintState?,
}

export type AerialState = {
	activeUntil: number,
	launchedByUserId: number,
	startedAt: number,
	slammed: boolean,
	uptiltLatched: boolean?,
}

export type AerialResult = {
	ok: boolean,
	reason: string?,
	targetId: number?,
	windowUntil: number?,
	verticalImpulse: number?,
	dustShockwave: boolean?,
	stunSec: number?,
}

export type HeavySwingRecord = {
	userId: number,
	weaponCategory: string,
	timestamp: number,
	position: Vector3?,
	clashed: boolean,
}

export type ClashResult = {
	clashed: boolean,
	reason: string?,
	deltaSec: number?,
	attackerPushback: number?,
	defenderPushback: number?,
	damageDealt: number?,
	stunResetSec: number?,
	sparkPosition: Vector3?,
	matteSparkColor: Color3?,
}

export type DamageEvent = {
	attackerName: string,
	sourceLabel: string,
	amount: number,
	timestamp: number,
	counterTip: string?,
}

export type RecapSource = {
	attackerName: string,
	sourceLabel: string,
	damage: number,
	hits: number,
	percent: number,
}

export type DeathRecap = {
	killerName: string,
	totalDamage: number,
	hitCount: number,
	topSources: { RecapSource },
	counterTip: string,
	displayDurationSec: number,
	timestamp: number,
}

export type MeleeHookFn = (event: string, attacker: Player, ctx: { [string]: any }) -> ()

export type FrameBudget60Hz = {
	label: string,
	startupFrames: number,
	activeFrames: number,
	recoveryFrames: number,
	totalFrames: number,
	startupSec: number,
	activeSec: number,
	recoverySec: number,
}

local MeleeDepthService = {}

-- Canonical 60 Hz Combat Frame Budgets (Startup / Active / Recovery)
MeleeDepthService.FRAME_RATE_HZ = 60

local function makeFrameBudget(label: string, startup: number, active: number, recovery: number): FrameBudget60Hz
	local hz = MeleeDepthService.FRAME_RATE_HZ
	return {
		label = label,
		startupFrames = startup,
		activeFrames = active,
		recoveryFrames = recovery,
		totalFrames = startup + active + recovery,
		startupSec = startup / hz,
		activeSec = active / hz,
		recoverySec = recovery / hz,
	}
end

MeleeDepthService.FRAME_BUDGETS_60HZ = {
	["[Q]"] = makeFrameBudget("[Q]", 1, 25, 8),
	["[R]"] = makeFrameBudget("[R]", 2, 17, 25),
	["Light M1"] = makeFrameBudget("Light M1", 7, 3, 8),
	["Uptilt"] = makeFrameBudget("Uptilt", 10, 4, 14),
	["[Z]"] = makeFrameBudget("[Z]", 11, 3, 12),
	["Heavy M1-5"] = makeFrameBudget("Heavy M1-5", 12, 4, 16),
	["Air-Slam"] = makeFrameBudget("Air-Slam", 14, 5, 18),
	["[C]"] = makeFrameBudget("[C]", 16, 6, 24),
	["[X]"] = makeFrameBudget("[X]", 24, 5, 22),
	["[V]"] = makeFrameBudget("[V]", 36, 12, 30),
} :: { [string]: FrameBudget60Hz }

local FRAME_BUDGET_ALIASES: { [string]: string } = {
	Q = "[Q]",
	Dodge = "[Q]",
	R = "[R]",
	Parry = "[R]",
	LightM1 = "Light M1",
	M1 = "Light M1",
	Z = "[Z]",
	HeavyM1_5 = "Heavy M1-5",
	PowerBomb = "Heavy M1-5",
	AirSlam = "Air-Slam",
	C = "[C]",
	X = "[X]",
	V = "[V]",
}

function MeleeDepthService.framesToSeconds(frames: number): number return math.max(0, frames) / MeleeDepthService.FRAME_RATE_HZ end

function MeleeDepthService.getFrameBudget(actionKey: string): FrameBudget60Hz?
	if type(actionKey) ~= "string" then return nil end
	local direct = MeleeDepthService.FRAME_BUDGETS_60HZ[actionKey]
	if direct then return direct end
	local alias = FRAME_BUDGET_ALIASES[actionKey]
	if alias then return MeleeDepthService.FRAME_BUDGETS_60HZ[alias] end
	return nil
end

-- Tunable Combat Depth Constants
MeleeDepthService.FEINT_WINDOW_SEC = 0.16
MeleeDepthService.FEINT_COOLDOWN_SEC = 2.0
MeleeDepthService.FEINT_ACTIVE_DURATION_SEC = 0.22
MeleeDepthService.FEINT_ENERGY_COST = 8

MeleeDepthService.AERIAL_LAUNCH_STEP = 3
MeleeDepthService.AERIAL_WINDOW_SEC = 1.25
MeleeDepthService.AERIAL_LAUNCH_VELOCITY = 54
MeleeDepthService.AIR_SLAM_VELOCITY = -68
MeleeDepthService.AIR_SLAM_STUN_SEC = 0.65
MeleeDepthService.AIR_SLAM_MAX_STUDS = 120.0

MeleeDepthService.HEAVY_CLASH_WINDOW_SEC = 0.090
MeleeDepthService.HEAVY_CLASH_PUSHBACK = 34
MeleeDepthService.HEAVY_CLASH_STUN_RESET_SEC = 0.18
MeleeDepthService.HEAVY_CLASH_MAX_DIST = 16
MeleeDepthService.HEAVY_CLASH_STALE_GRACE_SEC = 0.25

MeleeDepthService.RECAP_WINDOW_SEC = 12.0
MeleeDepthService.RECAP_MAX_EVENTS = 24
MeleeDepthService.RECAP_TOP_SOURCES = 4
MeleeDepthService.RECAP_DISPLAY_DURATION_SEC = 4.0

local FLOAT_EPSILON = 1e-6

local VALID_FEINT_KEYS: { [string]: boolean } = {
	R = true,
	Q = true,
}

local HEAVY_CATEGORIES: { [string]: boolean } = {
	Sword = true,
	Spear = true,
	Gauntlet = true,
	Claw = true,
	Heavy = true,
}

local MATTE_FEINT_COLOR = Color3.fromRGB(204, 192, 162)
local MATTE_AERIAL_COLOR = Color3.fromRGB(196, 188, 168)
local MATTE_DUST_COLOR = Color3.fromRGB(182, 174, 156)
local MATTE_CLASH_SPARK_COLOR = Color3.fromRGB(214, 188, 96)

local feintStates: { [number]: FeintState } = {}
local aerialStates: { [number]: AerialState } = {}
local recentHeavySwings: { [number]: HeavySwingRecord } = {}
local damageHistories: { [number]: { DamageEvent } } = {}

local feedbackCallback: ((eventKind: string, payload: { [string]: any }) -> ())? = nil
local depsCooldownService: any = nil
local initialized = false
local boundPlayers: { [number]: boolean } = {}
local cachedHook: any = nil

local function getCooldownService(): any
	if depsCooldownService then return depsCooldownService end
	if script and script.Parent then
		local mod = script.Parent:FindFirstChild("AbilityCooldownService")
		if mod then
			local ok, loaded = pcall(require, mod)
			if ok then depsCooldownService = loaded end
		end
	end
	return depsCooldownService
end

local function releaseLocks(userId: number)
	local cdSvc = getCooldownService()
	if cdSvc and type(cdSvc.releaseInUseLock) == "function" then pcall(cdSvc.releaseInUseLock, userId, nil) end
end

function MeleeDepthService.setAbilityCooldownService(svc: any) depsCooldownService = svc end

local function getNow(): number
	local ok, t = pcall(function(): number return Workspace:GetServerTimeNow() end)
	if ok and type(t) == "number" then return t end
	return os.clock()
end

local function isFiniteNumber(v: any): boolean return type(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge end

local function clampText(raw: any, fallback: string, maxLen: number): string
	if type(raw) ~= "string" then return fallback end
	local trimmed = string.match(raw, "^%s*(.-)%s*$") or ""
	if trimmed == "" then return fallback end
	if #trimmed > maxLen then return string.sub(trimmed, 1, maxLen) end
	return trimmed
end

local function copyFeintState(st: FeintState): FeintState
	return {
		activeUntil = st.activeUntil,
		cooldownUntil = st.cooldownUntil,
		lastFeintAt = st.lastFeintAt,
		lastKey = st.lastKey,
		m1StartupAt = st.m1StartupAt,
		count = st.count,
	}
end

local function getOrCreateFeintState(userId: number): FeintState
	local st = feintStates[userId]
	if st then return st end
	local created: FeintState = {
		activeUntil = 0,
		cooldownUntil = 0,
		lastFeintAt = 0,
		lastKey = "",
		m1StartupAt = 0,
		count = 0,
		lastCastSeqId = nil,
	}
	feintStates[userId] = created
	return created
end

local function emitFeedback(eventKind: string, payload: { [string]: any })
	local cb = feedbackCallback
	if cb then pcall(cb, eventKind, payload) end
	local ok, ev = pcall(function() return Remotes.getEvent("CombatFeedback") end)
	if not ok or not ev then return end
	local targetUserId = payload.userId
	if type(targetUserId) == "number" then
		local okPlr, plr = pcall(function() return Players:GetPlayerByUserId(targetUserId) end)
		if okPlr and plr then pcall(function() ev:FireClient(plr, payload) end) end
	end
end

local function applyVerticalImpulse(targetUserId: number, vy: number)
	local okPlr, plr = pcall(function() return Players:GetPlayerByUserId(targetUserId) end)
	if not okPlr or not plr or not plr.Character then return end
	local hrp = plr.Character:FindFirstChild("HumanoidRootPart")
	if hrp and hrp:IsA("BasePart") then pcall(function()
		local cur = hrp.AssemblyLinearVelocity
		hrp.AssemblyLinearVelocity = Vector3.new(cur.X, vy, cur.Z)
	end) end
end

local function resolveCounterTip(sourceLabel: string, explicitTip: string?): string
	if type(explicitTip) == "string" then
		local cleaned = clampText(explicitTip, "", 120)
		if cleaned ~= "" then return cleaned end
	end
	local lower = string.lower(sourceLabel)
	if string.find(lower, "parry", 1, true) or string.find(lower, "reflect", 1, true) then return "Feint early M1 (R/Q <= 0.16s) to bait out their R-Parry." end
	if string.find(lower, "guard", 1, true) or string.find(lower, "heavy", 1, true) or string.find(lower, "slam", 1, true) or string.find(lower, "power bomb", 1, true) or string.find(lower, "finisher", 1, true) then
		return "R-Parry the heavy windup or Q-Dodge through the slam."
	end
	if string.find(lower, "projectile", 1, true) or string.find(lower, "beam", 1, true) or string.find(lower, "gun", 1, true) or string.find(lower, "shot", 1, true) then return "Time Q-Dodge i-frames or spend K-Foresight before impact." end
	if string.find(lower, "aerial", 1, true) or string.find(lower, "uptilt", 1, true) then return "Save Q-Dodge for M1 hit 3 to avoid the aerial launch." end
	if
		string.find(lower, "m1", 1, true)
		or string.find(lower, "slash", 1, true)
		or string.find(lower, "combo", 1, true)
		or string.find(lower, "melee", 1, true)
		or string.find(lower, "claw", 1, true)
		or string.find(lower, "spear", 1, true)
		or string.find(lower, "gauntlet", 1, true)
	then
		return "Tap R-Parry (0.28s) on hit 3 or Q-Dodge out of hitstun."
	end
	return "Mix R-Parry (0.28s), K-Foresight, and M1 feints (R/Q)."
end

function MeleeDepthService.setFeedbackCallback(cb: ((eventKind: string, payload: { [string]: any }) -> ())?) feedbackCallback = cb end

-- ============================================================
-- 1. M1 FEINTS (R / Q during early M1 startup <= 0.16s, 2.0s CD)
-- ============================================================

function MeleeDepthService.recordM1Startup(userId: number, now: number?)
	if type(userId) ~= "number" then return end
	local t = if isFiniteNumber(now) then now :: number else getNow()
	local st = getOrCreateFeintState(userId)
	st.m1StartupAt = t
end

local function stripHyperArmorBeforeRelease(userId: number)
	pcall(function()
		local plr = Players:GetPlayerByUserId(userId)
		if plr then
			plr:SetAttribute("HyperArmor", false)
			if plr.Character then plr.Character:SetAttribute("HyperArmor", false) end
		end
	end)
end

function MeleeDepthService.tryFeint(userId: number, startupElapsedSec: number, now: number?, inputKey: string?, castSeqId: number?): FeintResult
	if type(userId) ~= "number" then return { ok = false, reason = "InvalidUserId" } end
	if not isFiniteNumber(startupElapsedSec) or startupElapsedSec < 0 then return { ok = false, reason = "InvalidStartupElapsed" } end
	local resolvedKey = "R"
	if inputKey ~= nil then
		if type(inputKey) ~= "string" then return { ok = false, reason = "InvalidFeintKey" } end
		local upper = string.upper(inputKey)
		if not VALID_FEINT_KEYS[upper] then return { ok = false, reason = "InvalidFeintKey" } end
		resolvedKey = upper
	end
	if startupElapsedSec > MeleeDepthService.FEINT_WINDOW_SEC + FLOAT_EPSILON then return { ok = false, reason = "PastFeintWindow" } end

	local t = if isFiniteNumber(now) then now :: number else getNow()
	local st = getOrCreateFeintState(userId)
	if castSeqId ~= nil and st.lastCastSeqId == castSeqId then return { ok = false, reason = "DuplicateCastSeqId" } end
	if t < st.cooldownUntil then return {
		ok = false,
		reason = "FeintOnCooldown",
		cooldownUntil = st.cooldownUntil,
	} end

	st.activeUntil = t + MeleeDepthService.FEINT_ACTIVE_DURATION_SEC
	st.cooldownUntil = t + MeleeDepthService.FEINT_COOLDOWN_SEC
	st.lastFeintAt = t
	st.lastKey = resolvedKey
	st.count += 1
	st.lastCastSeqId = castSeqId
	-- Always strip hyperarmor BEFORE releasing InUseLock
	stripHyperArmorBeforeRelease(userId)
	releaseLocks(userId)

	local snapshot = copyFeintState(st)
	emitFeedback("MeleeFeint", {
		kind = "MeleeFeint",
		userId = userId,
		inputKey = resolvedKey,
		castSeqId = castSeqId,
		energyCost = MeleeDepthService.FEINT_ENERGY_COST,
		activeUntil = st.activeUntil,
		cooldownUntil = st.cooldownUntil,
		color = MATTE_FEINT_COLOR,
	})

	return {
		ok = true,
		feintActiveUntil = st.activeUntil,
		cooldownUntil = st.cooldownUntil,
		inputKey = resolvedKey,
		energyCost = MeleeDepthService.FEINT_ENERGY_COST,
		feintState = snapshot,
	}
end

function MeleeDepthService.getFeintState(userId: number, now: number?): (boolean, FeintState?)
	local st = feintStates[userId]
	if not st then return false, nil end
	local t = if isFiniteNumber(now) then now :: number else getNow()
	local isActive = t <= st.activeUntil
	return isActive, copyFeintState(st)
end

-- ============================================================
-- 2. AERIAL LAUNCHER ("UPTILT") & AIR-SLAM
-- ============================================================

function MeleeDepthService.tryAerialLaunch(userId: number, m1Step: number, holdingJump: boolean, targetId: number, now: number?): AerialResult
	if type(userId) ~= "number" or type(targetId) ~= "number" then return { ok = false, reason = "InvalidUserId" } end
	if userId == targetId then return { ok = false, reason = "InvalidTarget" } end
	if holdingJump ~= true then return { ok = false, reason = "JumpNotHeld" } end
	if m1Step ~= MeleeDepthService.AERIAL_LAUNCH_STEP then return { ok = false, reason = "NotUptiltStep" } end

	local t = if isFiniteNumber(now) then now :: number else getNow()
	local existing = aerialStates[targetId]
	if existing and existing.uptiltLatched == true and t <= existing.activeUntil then return { ok = false, reason = "AlreadyUptilted" } end
	local windowUntil = t + MeleeDepthService.AERIAL_WINDOW_SEC
	aerialStates[targetId] = {
		activeUntil = windowUntil,
		launchedByUserId = userId,
		startedAt = t,
		slammed = false,
		uptiltLatched = true,
	}

	applyVerticalImpulse(targetId, MeleeDepthService.AERIAL_LAUNCH_VELOCITY)
	emitFeedback("AerialLaunch", {
		kind = "AerialLaunch",
		userId = userId,
		targetId = targetId,
		windowUntil = windowUntil,
		verticalImpulse = MeleeDepthService.AERIAL_LAUNCH_VELOCITY,
		color = MATTE_AERIAL_COLOR,
	})

	return {
		ok = true,
		targetId = targetId,
		windowUntil = windowUntil,
		verticalImpulse = MeleeDepthService.AERIAL_LAUNCH_VELOCITY,
		dustShockwave = false,
	}
end

function MeleeDepthService.isInAerialWindow(targetId: number, now: number?): boolean
	local st = aerialStates[targetId]
	if not st or st.slammed then return false end
	local t = if isFiniteNumber(now) then now :: number else getNow()
	return t <= st.activeUntil
end

function MeleeDepthService.tryAirSlam(userId: number, m1Step: number, targetId: number, now: number?, isAirborne: boolean?): AerialResult
	if type(userId) ~= "number" or type(targetId) ~= "number" then return { ok = false, reason = "InvalidUserId" } end
	local st = aerialStates[targetId]
	local t = if isFiniteNumber(now) then now :: number else getNow()
	if not st or st.slammed or t > st.activeUntil then return { ok = false, reason = "NotInAerialWindow" } end
	local isFinisher = m1Step >= CombatConfig.POWER_BOMB_STEP or m1Step >= 4
	if not isFinisher and isAirborne ~= true then return { ok = false, reason = "NotFinisherStep" } end

	st.slammed = true
	st.activeUntil = 0
	st.uptiltLatched = false

	-- <= 120-stud Spherecast clamp to avoid tunneling below decks on Air-Slam
	local okPlr, targetPlr = pcall(function() return Players:GetPlayerByUserId(targetId) end)
	if okPlr and targetPlr and targetPlr.Character then
		local tHrp = targetPlr.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if tHrp then
			local rp = RaycastParams.new()
			rp.FilterType = Enum.RaycastFilterType.Exclude
			rp.FilterDescendantsInstances = { targetPlr.Character }
			pcall(function()
				local hit = (Workspace :: any):Spherecast(tHrp.Position, 1.8, Vector3.new(0, -MeleeDepthService.AIR_SLAM_MAX_STUDS, 0), rp)
				if hit and hit.Position then
					local clampedY = math.max(hit.Position.Y + 2.5, tHrp.Position.Y - MeleeDepthService.AIR_SLAM_MAX_STUDS)
					if tHrp.Position.Y - clampedY > 0 then tHrp.CFrame = CFrame.new(tHrp.Position.X, math.min(tHrp.Position.Y, clampedY + 6.0), tHrp.Position.Z) end
				end
			end)
		end
	end

	local isPowerBombSlam = m1Step >= CombatConfig.POWER_BOMB_STEP
	local slamStunSec = if isPowerBombSlam then math.max(MeleeDepthService.AIR_SLAM_STUN_SEC, CombatConfig.BUFFERED_STUN_SEC) else MeleeDepthService.AIR_SLAM_STUN_SEC

	applyVerticalImpulse(targetId, MeleeDepthService.AIR_SLAM_VELOCITY)
	emitFeedback("AirSlam", {
		kind = "AirSlam",
		userId = userId,
		targetId = targetId,
		verticalImpulse = MeleeDepthService.AIR_SLAM_VELOCITY,
		dustShockwave = true,
		stunSec = slamStunSec,
		color = MATTE_DUST_COLOR,
	})

	return {
		ok = true,
		targetId = targetId,
		verticalImpulse = MeleeDepthService.AIR_SLAM_VELOCITY,
		dustShockwave = true,
		stunSec = slamStunSec,
	}
end

-- ============================================================
-- 3. 90ms SIMULTANEOUS HEAVY BLADE CLASH
-- ============================================================

function MeleeDepthService.recordHeavyAttack(userId: number, weaponCategory: string?, now: number?, position: Vector3?)
	if type(userId) ~= "number" then return end
	local category = clampText(weaponCategory, "Heavy", 24)
	if not HEAVY_CATEGORIES[category] then return end
	local t = if isFiniteNumber(now) then now :: number else getNow()
	recentHeavySwings[userId] = {
		userId = userId,
		weaponCategory = category,
		timestamp = t,
		position = position,
		clashed = false,
	}
end

function MeleeDepthService.checkClash(attackerId: number, defenderId: number, now: number?): ClashResult
	if type(attackerId) ~= "number" or type(defenderId) ~= "number" or attackerId == defenderId then return { clashed = false, reason = "InvalidPair" } end
	local aRec = recentHeavySwings[attackerId]
	local dRec = recentHeavySwings[defenderId]
	if not aRec or not dRec then return { clashed = false, reason = "MissingHeavySwing" } end
	if aRec.clashed or dRec.clashed then return { clashed = false, reason = "AlreadyClashed" } end

	local t = if isFiniteNumber(now) then now :: number else getNow()
	local maxAge = MeleeDepthService.HEAVY_CLASH_WINDOW_SEC + MeleeDepthService.HEAVY_CLASH_STALE_GRACE_SEC
	if math.abs(t - aRec.timestamp) > maxAge or math.abs(t - dRec.timestamp) > maxAge then return { clashed = false, reason = "SwingExpired" } end

	local delta = math.abs(aRec.timestamp - dRec.timestamp)
	if delta > MeleeDepthService.HEAVY_CLASH_WINDOW_SEC + FLOAT_EPSILON then return { clashed = false, reason = "OutsideClashWindow", deltaSec = delta } end

	local sparkPos: Vector3? = nil
	if aRec.position and dRec.position then
		local dist = (aRec.position - dRec.position).Magnitude
		if dist > MeleeDepthService.HEAVY_CLASH_MAX_DIST then return { clashed = false, reason = "OutOfRange", deltaSec = delta } end
		sparkPos = (aRec.position + dRec.position) * 0.5
	else
		sparkPos = aRec.position or dRec.position
	end

	aRec.clashed = true
	dRec.clashed = true
	releaseLocks(attackerId)
	releaseLocks(defenderId)

	emitFeedback("HeavyClash", {
		kind = "ParryFlash",
		userId = attackerId,
		opponentId = defenderId,
		position = sparkPos,
		clash = true,
		damageDealt = 0,
		pushback = MeleeDepthService.HEAVY_CLASH_PUSHBACK,
		stunResetSec = MeleeDepthService.HEAVY_CLASH_STUN_RESET_SEC,
		color = MATTE_CLASH_SPARK_COLOR,
	})

	return {
		clashed = true,
		deltaSec = delta,
		attackerPushback = MeleeDepthService.HEAVY_CLASH_PUSHBACK,
		defenderPushback = MeleeDepthService.HEAVY_CLASH_PUSHBACK,
		damageDealt = 0,
		stunResetSec = MeleeDepthService.HEAVY_CLASH_STUN_RESET_SEC,
		sparkPosition = sparkPos,
		matteSparkColor = MATTE_CLASH_SPARK_COLOR,
	}
end

-- ============================================================
-- 4. POST-DEATH COMBAT BREAKDOWN TRACKER
-- ============================================================

function MeleeDepthService.recordDamageEvent(victimUserId: number, attackerName: string, sourceLabel: string, amount: number, counterTip: string?, now: number?)
	if type(victimUserId) ~= "number" then return end
	if not isFiniteNumber(amount) or amount <= 0 then return end
	local t = if isFiniteNumber(now) then now :: number else getNow()
	local history = damageHistories[victimUserId]
	if not history then
		history = {}
		damageHistories[victimUserId] = history
	end

	local ev: DamageEvent = {
		attackerName = clampText(attackerName, "Unknown", 32),
		sourceLabel = clampText(sourceLabel, "Attack", 36),
		amount = amount,
		timestamp = t,
		counterTip = if type(counterTip) == "string" and counterTip ~= "" then clampText(counterTip, "", 120) else nil,
	}
	table.insert(history, ev)
	while #history > MeleeDepthService.RECAP_MAX_EVENTS do
		table.remove(history, 1)
	end
end

function MeleeDepthService.buildDeathRecap(victimUserId: number, now: number?): DeathRecap?
	local history = damageHistories[victimUserId]
	if not history or #history == 0 then return nil end
	local t = if isFiniteNumber(now) then now :: number else getNow()

	type DamageBucket = { attackerName: string, sourceLabel: string, damage: number, hits: number, explicitTip: string? }
	local bucketMap: { [string]: DamageBucket } = {}
	local bucketList: { DamageBucket } = {}
	local totalDamage = 0
	local hitCount = 0
	local killerName = "Unknown"
	local latestTime = -math.huge

	for _, ev in ipairs(history) do
		if (t - ev.timestamp) <= MeleeDepthService.RECAP_WINDOW_SEC then
			totalDamage += ev.amount
			hitCount += 1
			if ev.timestamp >= latestTime then
				latestTime = ev.timestamp
				killerName = ev.attackerName
			end
			local key = ev.attackerName .. "::" .. ev.sourceLabel
			local bucket = bucketMap[key]
			if not bucket then
				local created: DamageBucket = {
					attackerName = ev.attackerName,
					sourceLabel = ev.sourceLabel,
					damage = 0,
					hits = 0,
					explicitTip = ev.counterTip,
				}
				bucketMap[key] = created
				table.insert(bucketList, created)
				bucket = created
			elseif not bucket.explicitTip and ev.counterTip then
				bucket.explicitTip = ev.counterTip
			end
			bucket.damage += ev.amount
			bucket.hits += 1
		end
	end

	if totalDamage <= 0 or #bucketList == 0 then return nil end

	table.sort(bucketList, function(a: DamageBucket, b: DamageBucket): boolean
		if a.damage ~= b.damage then return a.damage > b.damage end
		if a.hits ~= b.hits then return a.hits > b.hits end
		return a.sourceLabel < b.sourceLabel
	end)

	local topSources: { RecapSource } = {}
	local limit = math.min(#bucketList, MeleeDepthService.RECAP_TOP_SOURCES)
	for i = 1, limit do
		local b = bucketList[i]
		local pct = math.floor((b.damage / totalDamage) * 1000 + 0.5) / 10
		table.insert(topSources, {
			attackerName = b.attackerName,
			sourceLabel = b.sourceLabel,
			damage = math.floor(b.damage * 10 + 0.5) / 10,
			hits = b.hits,
			percent = pct,
		})
	end

	local topBucket = bucketList[1]
	local tip = resolveCounterTip(topBucket.sourceLabel, topBucket.explicitTip)

	return {
		killerName = killerName,
		totalDamage = math.floor(totalDamage * 10 + 0.5) / 10,
		hitCount = hitCount,
		topSources = topSources,
		counterTip = tip,
		displayDurationSec = MeleeDepthService.RECAP_DISPLAY_DURATION_SEC,
		timestamp = t,
	}
end

function MeleeDepthService.sendDeathRecap(victimPlayer: any, now: number?): DeathRecap?
	if not victimPlayer or type(victimPlayer.UserId) ~= "number" then return nil end
	local userId = victimPlayer.UserId
	local recap = MeleeDepthService.buildDeathRecap(userId, now)
	-- Always clear damage history on death/dispatch so stale hits never bleed into the next life
	damageHistories[userId] = nil
	if not recap then return nil end
	pcall(function()
		local ev = Remotes.getEvent("CombatRecapSync")
		ev:FireClient(victimPlayer, recap)
	end)
	return recap
end

function MeleeDepthService.clearPlayer(userId: number)
	feintStates[userId] = nil
	aerialStates[userId] = nil
	recentHeavySwings[userId] = nil
	damageHistories[userId] = nil
	releaseLocks(userId)
end

-- ============================================================
-- 5. LIFECYCLE & CombatService.registerMeleeHook COMPATIBILITY
-- ============================================================

local function onMeleeEvent(event: string, attacker: Player, ctx: { [string]: any })
	if not attacker or type(attacker.UserId) ~= "number" then return end
	local now = if isFiniteNumber(ctx.now) then ctx.now :: number else getNow()
	if event == "MeleeSwing" then
		MeleeDepthService.recordM1Startup(attacker.UserId, now)
		if ctx.isPowerBomb == true or ctx.comboStep == CombatConfig.POWER_BOMB_STEP or ctx.isHeavy == true then
			local cat = if type(ctx.weaponCategory) == "string" then ctx.weaponCategory else "Heavy"
			local pos: Vector3? = if typeof(ctx.position) == "Vector3" then ctx.position else nil
			MeleeDepthService.recordHeavyAttack(attacker.UserId, cat, now, pos)
		end
	elseif event == "MeleeHit" then
		local targetId: number? = nil
		if type(ctx.targetId) == "number" then
			targetId = ctx.targetId
		elseif ctx.target and type(ctx.target.UserId) == "number" then
			targetId = ctx.target.UserId
		end
		if targetId then
			local step = if type(ctx.comboStep) == "number" then ctx.comboStep else 1
			if ctx.holdingJump == true and step == MeleeDepthService.AERIAL_LAUNCH_STEP then
				MeleeDepthService.tryAerialLaunch(attacker.UserId, step, true, targetId, now)
			elseif (ctx.isPowerBomb == true or ctx.isAirborne == true) and MeleeDepthService.isInAerialWindow(targetId, now) then
				MeleeDepthService.tryAirSlam(attacker.UserId, step, targetId, now, ctx.isAirborne == true)
			end
			if type(ctx.dmg) == "number" and ctx.dmg > 0 then
				local label = if ctx.isPowerBomb == true then "Power Bomb" else ("M1 Combo #" .. tostring(step))
				MeleeDepthService.recordDamageEvent(targetId, attacker.Name or "Challenger", label, ctx.dmg, nil, now)
			end
		end
	elseif event == "ParryDeflect" then
		local reflectedAttacker = ctx.attacker
		local reflectDmg = ctx.reflectDmg
		if reflectedAttacker and type(reflectedAttacker.UserId) == "number" and type(reflectDmg) == "number" and reflectDmg > 0 then
			MeleeDepthService.recordDamageEvent(reflectedAttacker.UserId, attacker.Name or "Duelist", "Parry Reflect", reflectDmg, "Feint early M1 (R/Q <= 0.16s) to bait out their R-Parry.", now)
		end
	elseif event == "GuardBreak" then
		local targetId: number? = if type(ctx.targetId) == "number" then ctx.targetId elseif ctx.target and type(ctx.target.UserId) == "number" then ctx.target.UserId else nil
		if targetId then MeleeDepthService.recordDamageEvent(targetId, attacker.Name or "Duelist", "Guard Break", 1, "Avoid holding block against heavy windups; R-Parry or Q-Dodge.", now) end
	end
end

-- Returns a callable table compatible with CombatService.registerMeleeHook(hook)
function MeleeDepthService.getHook(): any
	if cachedHook then return cachedHook end
	local hookTable = {
		onMeleeEvent = onMeleeEvent,
		tryFeint = MeleeDepthService.tryFeint,
		tryAerialLaunch = MeleeDepthService.tryAerialLaunch,
		tryAirSlam = MeleeDepthService.tryAirSlam,
		recordHeavyAttack = MeleeDepthService.recordHeavyAttack,
		checkClash = MeleeDepthService.checkClash,
		recordDamageEvent = MeleeDepthService.recordDamageEvent,
		buildDeathRecap = MeleeDepthService.buildDeathRecap,
		sendDeathRecap = MeleeDepthService.sendDeathRecap,
		clearPlayer = MeleeDepthService.clearPlayer,
	}
	setmetatable(hookTable, {
		__call = function(_self: any, event: string, attacker: Player, ctx: { [string]: any }) onMeleeEvent(event, attacker, ctx) end,
	})
	cachedHook = hookTable
	return hookTable
end

function MeleeDepthService.bindPlayerLifecycle(player: Player)
	if not player or type(player.UserId) ~= "number" then return end
	local userId = player.UserId
	if boundPlayers[userId] then return end
	boundPlayers[userId] = true

	local function hookCharacter(char: Model)
		-- Guaranteed fresh state on respawn
		MeleeDepthService.clearPlayer(userId)
		local hum = char:FindFirstChildOfClass("Humanoid") or char:WaitForChild("Humanoid", 5)
		if hum and hum:IsA("Humanoid") then hum.Died:Connect(function() MeleeDepthService.sendDeathRecap(player) end) end
	end

	player.CharacterAdded:Connect(hookCharacter)
	if player.Character then task.spawn(hookCharacter, player.Character) end
end

function MeleeDepthService.init(deps: any?)
	if deps and (deps.abilityCooldownService or deps.AbilityCooldownService) then depsCooldownService = deps.abilityCooldownService or deps.AbilityCooldownService end
	if initialized then return end
	initialized = true

	Players.PlayerAdded:Connect(function(player: Player) MeleeDepthService.bindPlayerLifecycle(player) end)
	Players.PlayerRemoving:Connect(function(player: Player)
		boundPlayers[player.UserId] = nil
		MeleeDepthService.clearPlayer(player.UserId)
	end)
	for _, player in ipairs(Players:GetPlayers()) do
		MeleeDepthService.bindPlayerLifecycle(player)
	end
end

return MeleeDepthService
