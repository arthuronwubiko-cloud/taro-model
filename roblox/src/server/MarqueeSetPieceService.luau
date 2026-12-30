--!strict
-- Server-Authoritative Marquee Set-Piece Lifecycle Service (Split < 850 LOC)
-- Companion: MarqueeSetPieceHandlers.luau.
-- Enforces:
--   * chronos_weaver lifecycleEpoch (rejects stale rewind samples after death/safe-zone/transit)
--   * Pre-lethal phoenix Ash Shield prevention + post-damage fallback
--   * Two-way gate portals: Safe-Zone/seat/spar endpoint validation + pcall-guarded Add/RemoveReplicationFocus
--   * NPC Died/Destroying teardown hooks

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MarqueeSetPieceConfig = require(Shared:WaitForChild("MarqueeSetPieceConfig"))
local RemoteSanitizer = require(Shared:WaitForChild("RemoteSanitizer"))

local MarqueeSetPieceHandlers = require(script.Parent:WaitForChild("MarqueeSetPieceHandlers"))

export type ServiceDeps = {
	onVfxBroadcast: ((origin: Vector3, radius: number, payload: { [string]: any }) -> ())?,
	onHeal: ((player: Player, amount: number) -> ())?,
	onEnergyRestore: ((player: Player, amount: number) -> ())?,
	onDamageArea: ((player: Player, center: Vector3, radius: number, damageMult: number, label: string) -> ())?,
	getPlayerState: ((player: Player) -> (Vector3?, number?, number?, number?))?,
	getPlayerPowerId: ((player: Player, skillKey: string) -> string?)?,
	getNearbyTargets: ((origin: Vector3, radius: number, excludeUserId: number) -> { Vector3 })?,
	teleportPlayer: ((player: Player, destination: Vector3, lookDir: Vector3?) -> boolean)?,
	isPositionInSafeZone: ((pos: Vector3) -> boolean)?,
	isPlayerInSpar: ((userId: number) -> boolean)?,
}

export type ActiveInstance = {
	id: string,
	ownerUserId: number,
	powerId: string,
	kind: string,
	position: Vector3,
	radius: number,
	createdAt: number,
	expiresAt: number,
	data: { [string]: any },
}

export type TemporalSample = {
	time: number,
	epoch: number,
	position: Vector3,
	hp: number,
	energy: number,
}

export type AshShieldState = {
	shieldPct: number,
	expiresAt: number,
	charges: number,
}

type FocusRecord = { player: Player, part: BasePart }

local MAX_ACTIVE_INSTANCES = 48
local MAX_ACTIVE_PER_PLAYER = 6
local MAX_TEMPORAL_SAMPLES = 36
local SAMPLE_INTERVAL_SEC = 0.1
local DEFAULT_PORTAL_COOLDOWN_SEC = 1.25
local MAX_COORDINATE_ABS = 20000

local MarqueeSetPieceService = {}

local initialized = false
local deps: ServiceDeps = {}
local activeInstances: { [string]: ActiveInstance } = {}
local activeByOwner: { [number]: { [string]: boolean } } = {}
local portalTraverserCooldowns: { [number]: { [string]: number } } = {}
local portalFocusParts: { [string]: { FocusRecord } } = {}
local temporalBuffers: { [number]: { TemporalSample } } = {}
local lifecycleEpochs: { [number]: number } = {}
local lastSampleAt: { [number]: number } = {}
local ashShields: { [number]: AshShieldState } = {}
local playerConnections: { [number]: { RBXScriptConnection } } = {}
local npcCleanupConns: { [Instance]: { RBXScriptConnection } } = {}
local idSeq = 0
local totalActiveCount = 0

local function nowSec(): number return os.clock() end
local function nextInstanceId(prefix: string): string
	idSeq += 1
	return prefix .. "_" .. tostring(idSeq)
end

local function getLifecycleEpoch(userId: number): number return lifecycleEpochs[userId] or 1 end

local function bumpLifecycleEpoch(userId: number): number
	local nextEpoch = (lifecycleEpochs[userId] or 1) + 1
	lifecycleEpochs[userId] = nextEpoch
	temporalBuffers[userId] = nil
	lastSampleAt[userId] = nil
	return nextEpoch
end

function MarqueeSetPieceService.getLifecycleEpoch(userId: number): number return getLifecycleEpoch(userId) end

local function isSafeVector(v: any): boolean
	if typeof(v) ~= "Vector3" then return false end
	if not RemoteSanitizer.isFiniteNumber(v.X) or not RemoteSanitizer.isFiniteNumber(v.Y) or not RemoteSanitizer.isFiniteNumber(v.Z) then return false end
	return math.abs(v.X) <= MAX_COORDINATE_ABS and math.abs(v.Y) <= MAX_COORDINATE_ABS and math.abs(v.Z) <= MAX_COORDINATE_ABS
end

local function safeUnitDir(v: any, fallback: Vector3): Vector3
	if not isSafeVector(v) then return fallback end
	local mag = math.sqrt(v.X * v.X + v.Y * v.Y + v.Z * v.Z)
	if not RemoteSanitizer.isFiniteNumber(mag) or mag < 0.001 then return fallback end
	return Vector3.new(v.X / mag, v.Y / mag, v.Z / mag)
end

local function clampDistance(origin: Vector3, target: Vector3, maxDist: number): Vector3
	local dx, dy, dz = target.X - origin.X, target.Y - origin.Y, target.Z - origin.Z
	local distSq = dx * dx + dy * dy + dz * dz
	if distSq <= maxDist * maxDist or distSq < 0.0001 then return target end
	local s = maxDist / math.sqrt(distSq)
	return Vector3.new(origin.X + dx * s, origin.Y + dy * s, origin.Z + dz * s)
end

local function dist(a: Vector3, b: Vector3): number
	local dx, dy, dz = a.X - b.X, a.Y - b.Y, a.Z - b.Z
	return math.sqrt(dx * dx + dy * dy + dz * dz)
end

local function attachPortalFocus(portalId: string, owner: Player, focusPart: BasePart?)
	if not owner or not focusPart then return end
	local ok = pcall(function()
		local addFn: any = (owner :: any).AddReplicationFocus
		if type(addFn) == "function" then (addFn :: (any, BasePart) -> ())(owner, focusPart) end
	end)
	if ok then
		local list = portalFocusParts[portalId]
		if not list then
			list = {}
			portalFocusParts[portalId] = list
		end
		table.insert(list, { player = owner, part = focusPart })
	end
end

local function detachPortalFocus(portalId: string)
	local list = portalFocusParts[portalId]
	if not list then return end
	portalFocusParts[portalId] = nil
	for _, rec in ipairs(list) do
		pcall(function()
			if rec.player and type((rec.player :: any).RemoveReplicationFocus) == "function" then (rec.player :: any):RemoveReplicationFocus(rec.part) end
		end)
	end
end

local function isEndpointBlocked(pos: Vector3, player: Player?): (boolean, string?)
	if not isSafeVector(pos) then return true, "unsafe_coords" end
	if deps.isPositionInSafeZone then
		local ok, inSafe = pcall(deps.isPositionInSafeZone, pos)
		if ok and inSafe == true then return true, "safe_zone" end
	end
	if player then
		local char = player.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if hum and hum.SeatPart ~= nil then return true, "seated" end
		if deps.isPlayerInSpar then
			local okS, inSpar = pcall(deps.isPlayerInSpar, player.UserId)
			if okS and inSpar == true then return true, "sparring" end
		end
	end
	return false, nil
end

local function removeInstance(id: string)
	local inst = activeInstances[id]
	if not inst then return end
	activeInstances[id] = nil
	detachPortalFocus(id)
	totalActiveCount = math.max(0, totalActiveCount - 1)
	local owned = activeByOwner[inst.ownerUserId]
	if owned then
		owned[id] = nil
		if next(owned) == nil then activeByOwner[inst.ownerUserId] = nil end
	end
end

local function evictOldestForOwner(ownerUserId: number)
	local owned = activeByOwner[ownerUserId]
	if not owned then return end
	local oldestId: string? = nil
	local oldestCreated = math.huge
	for instId in pairs(owned) do
		local inst = activeInstances[instId]
		if inst and inst.createdAt < oldestCreated then
			oldestCreated = inst.createdAt
			oldestId = instId
		end
	end
	if oldestId then removeInstance(oldestId) end
end

local function evictOldestGlobal()
	local oldestId: string? = nil
	local oldestCreated = math.huge
	for instId, inst in pairs(activeInstances) do
		if inst.createdAt < oldestCreated then
			oldestCreated = inst.createdAt
			oldestId = instId
		end
	end
	if oldestId then removeInstance(oldestId) end
end

local function registerInstance(inst: ActiveInstance)
	local owned = activeByOwner[inst.ownerUserId]
	if owned then
		local count = 0
		for _ in pairs(owned) do
			count += 1
		end
		if count >= MAX_ACTIVE_PER_PLAYER then evictOldestForOwner(inst.ownerUserId) end
	end
	if totalActiveCount >= MAX_ACTIVE_INSTANCES then evictOldestGlobal() end
	activeInstances[inst.id] = inst
	local map = activeByOwner[inst.ownerUserId]
	if not map then
		map = {}
		activeByOwner[inst.ownerUserId] = map
	end
	map[inst.id] = true
	totalActiveCount += 1
end

local function resolvePlayerState(player: Player, context: { [string]: any }?): (Vector3, Vector3, number, number, number)
	local origin: Vector3? = if context and isSafeVector(context.origin) then context.origin else nil
	local hp: number? = if context and RemoteSanitizer.isFiniteNumber(context.hp) then context.hp else nil
	local maxHp: number? = if context and RemoteSanitizer.isFiniteNumber(context.maxHp) then context.maxHp else nil
	local energy: number? = if context and RemoteSanitizer.isFiniteNumber(context.energy) then context.energy else nil
	if deps.getPlayerState then
		local ok, pPos, pHp, pMaxHp, pEn = pcall(deps.getPlayerState, player)
		if ok then
			if not origin and isSafeVector(pPos) then origin = pPos end
			if not hp and RemoteSanitizer.isFiniteNumber(pHp) then hp = pHp end
			if not maxHp and RemoteSanitizer.isFiniteNumber(pMaxHp) then maxHp = pMaxHp end
			if not energy and RemoteSanitizer.isFiniteNumber(pEn) then energy = pEn end
		end
	end
	local char = player.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	if not origin and hrp and isSafeVector(hrp.Position) then origin = hrp.Position end
	if not hp and hum and RemoteSanitizer.isFiniteNumber(hum.Health) then hp = hum.Health end
	if not maxHp and hum and RemoteSanitizer.isFiniteNumber(hum.MaxHealth) then maxHp = hum.MaxHealth end
	local aimDir = Vector3.new(0, 0, -1)
	if context and isSafeVector(context.aimDir) then
		aimDir = safeUnitDir(context.aimDir, aimDir)
	elseif hrp and isSafeVector(hrp.CFrame.LookVector) then
		aimDir = safeUnitDir(hrp.CFrame.LookVector, aimDir)
	end
	return origin or Vector3.new(0, 5, 0), aimDir, hp or 100, maxHp or 100, energy or 100
end

local function safeTeleport(player: Player, dest: Vector3, lookDir: Vector3?): boolean
	if not isSafeVector(dest) then return false end
	if deps.teleportPlayer then
		local ok, moved = pcall(deps.teleportPlayer, player, dest, lookDir)
		if ok then return moved == true end
	end
	local char = player.Character
	if not char then return false end
	local ok = pcall(function()
		if lookDir and isSafeVector(lookDir) then
			local dir = safeUnitDir(lookDir, Vector3.new(0, 0, -1))
			char:PivotTo(CFrame.new(dest, dest + dir))
		else
			char:PivotTo(CFrame.new(dest))
		end
	end)
	return ok
end

local function applyHealAndEnergy(player: Player, healAmt: number, energyAmt: number)
	if healAmt > 0 and RemoteSanitizer.isFiniteNumber(healAmt) then
		if deps.onHeal then
			pcall(deps.onHeal, player, healAmt)
		else
			local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
			if hum and hum.Health > 0 then hum.Health = math.min(hum.MaxHealth, hum.Health + healAmt) end
		end
	end
	if energyAmt > 0 and RemoteSanitizer.isFiniteNumber(energyAmt) and deps.onEnergyRestore then pcall(deps.onEnergyRestore, player, energyAmt) end
end

local function broadcastVfx(origin: Vector3, radius: number, payload: { [string]: any })
	if deps.onVfxBroadcast then pcall(deps.onVfxBroadcast, origin, radius, payload) end
end

function MarqueeSetPieceService.recordTemporalSample(userId: number, pos: Vector3, hp: number, energy: number, nowOverride: number?)
	if not RemoteSanitizer.isFiniteNumber(userId) or not isSafeVector(pos) then return end
	if not RemoteSanitizer.isFiniteNumber(hp) or not RemoteSanitizer.isFiniteNumber(energy) then return end
	local t = if RemoteSanitizer.isFiniteNumber(nowOverride) then nowOverride :: number else nowSec()
	local buf = temporalBuffers[userId]
	if not buf then
		buf = {}
		temporalBuffers[userId] = buf
	end
	table.insert(buf, {
		time = t,
		epoch = getLifecycleEpoch(userId),
		position = pos,
		hp = math.max(0, hp),
		energy = math.max(0, energy),
	})
	while #buf > MAX_TEMPORAL_SAMPLES do
		table.remove(buf, 1)
	end
	lastSampleAt[userId] = t
end

function MarqueeSetPieceService.triggerAshShieldIfArmed(userId: number): (boolean, number)
	local shield = ashShields[userId]
	if not shield then return false, 0 end
	if nowSec() >= shield.expiresAt or shield.charges <= 0 then
		ashShields[userId] = nil
		return false, 0
	end
	shield.charges -= 1
	local pct = shield.shieldPct
	if shield.charges <= 0 then ashShields[userId] = nil end
	return true, pct
end

-- Pre-lethal phoenix shield intercept: prevents death when incomingDmg would drop HP <= 0.
function MarqueeSetPieceService.applyPreLethalShieldIfArmed(userId: number, incomingDmg: number, curHp: number, maxHp: number): (boolean, number, number)
	if (curHp - incomingDmg) > 0 then return false, incomingDmg, 0 end
	local fired, pct = MarqueeSetPieceService.triggerAshShieldIfArmed(userId)
	if not fired then return false, incomingDmg, 0 end
	local restoreHp = math.max(1, math.floor(maxHp * pct + 0.5))
	return true, math.max(0, curHp - 1), restoreHp
end

function MarqueeSetPieceService.getActiveCount(): number return totalActiveCount end

function MarqueeSetPieceService.getActivePortal(portalId: string): ActiveInstance?
	local inst = activeInstances[portalId]
	if not inst or inst.kind ~= "TwoWayPortal" then return nil end
	if nowSec() >= inst.expiresAt then
		removeInstance(portalId)
		return nil
	end
	return inst
end

function MarqueeSetPieceService.getActiveInstancesForPlayer(userId: number): { ActiveInstance }
	local out: { ActiveInstance } = {}
	local owned = activeByOwner[userId]
	if not owned then return out end
	local t = nowSec()
	for id in pairs(owned) do
		local inst = activeInstances[id]
		if inst and t < inst.expiresAt then table.insert(out, inst) end
	end
	return out
end

local function disconnectPlayerLifecycle(userId: number)
	local conns = playerConnections[userId]
	if conns then
		for _, c in ipairs(conns) do
			pcall(function() c:Disconnect() end)
		end
		playerConnections[userId] = nil
	end
end

function MarqueeSetPieceService.clearPlayer(userId: number, disconnectLifecycle: boolean?)
	local owned = activeByOwner[userId]
	if owned then
		local ids: { string } = {}
		for id in pairs(owned) do
			table.insert(ids, id)
		end
		for _, id in ipairs(ids) do
			removeInstance(id)
		end
		activeByOwner[userId] = nil
	end
	portalTraverserCooldowns[userId] = nil
	ashShields[userId] = nil
	bumpLifecycleEpoch(userId)
	if disconnectLifecycle == true then disconnectPlayerLifecycle(userId) end
end

local bindPlayerLifecycle: (player: Player) -> ()

function MarqueeSetPieceService.clearPlayerOnSafeZoneOrTransit(userId: number, reason: string?)
	if not RemoteSanitizer.isFiniteNumber(userId) then return end
	local hadOwned = activeByOwner[userId] ~= nil
	local clearedPos: Vector3? = nil
	local ownedBefore = activeByOwner[userId]
	if ownedBefore then
		for id in pairs(ownedBefore) do
			local inst = activeInstances[id]
			if inst then
				clearedPos = inst.position
				break
			end
		end
	end
	MarqueeSetPieceService.clearPlayer(userId)
	local orphanIds: { string } = {}
	for id, inst in pairs(activeInstances) do
		if inst.ownerUserId == userId then table.insert(orphanIds, id) end
	end
	for _, id in ipairs(orphanIds) do
		removeInstance(id)
	end

	local plr: Player? = nil
	if Players and type(Players.GetPlayerByUserId) == "function" then
		local ok, found = pcall(Players.GetPlayerByUserId, Players, userId)
		if ok then plr = found end
	end

	if plr then
		local player: Player = plr
		pcall(function()
			if player:GetAttribute("BlueDragonFlightActive") ~= nil then player:SetAttribute("BlueDragonFlightActive", false) end
			if player:GetAttribute("MarqueeFlightActive") ~= nil then player:SetAttribute("MarqueeFlightActive", false) end
		end)
		local pds = (deps :: any).PlayerDataService
		local getSessionFn: any = if pds then pds.getSession else nil
		if type(getSessionFn) == "function" then
			local okS, sess = pcall(getSessionFn :: (Player) -> any, player)
			if okS and sess then
				local sAny = sess :: any
				local isBlueDragon = (sess.profile and sess.profile.activeHerbId == "blue_dragon")
				if sAny.blueDragonFlightActive or (sAny.isFlying and (isBlueDragon or reason == "transit")) then
					sAny.blueDragonFlightActive = false
					sAny.isFlying = false
					pcall(function() player:SetAttribute("IsFlying", false) end)
				end
			end
		end
		if reason ~= "transit" and reason ~= "logout" and player.Parent and bindPlayerLifecycle then bindPlayerLifecycle(player) end
	end

	if clearedPos and (hadOwned or #orphanIds > 0) then broadcastVfx(clearedPos, 90, { kind = "SetPieceClear", ownerUserId = userId, reason = reason or "safe_zone" }) end
end

-- NPC Died/Destroying teardown hook so set-pieces never retain dead NPC references
function MarqueeSetPieceService.bindNpcTeardown(npcModel: Instance, onCleanup: (() -> ())?)
	if not npcModel or npcCleanupConns[npcModel] then return end
	local conns: { RBXScriptConnection } = {}
	npcCleanupConns[npcModel] = conns
	local cleaned = false
	local function teardown()
		if cleaned then return end
		cleaned = true
		for _, c in ipairs(conns) do
			pcall(function() c:Disconnect() end)
		end
		npcCleanupConns[npcModel] = nil
		if onCleanup then pcall(onCleanup) end
	end
	local hum = npcModel:FindFirstChildOfClass("Humanoid")
	if hum and hum.Died then table.insert(conns, hum.Died:Connect(teardown)) end
	if npcModel.Destroying then table.insert(conns, npcModel.Destroying:Connect(teardown)) end
end

function MarqueeSetPieceService.resetAll()
	local ids: { string } = {}
	for id in pairs(activeInstances) do
		table.insert(ids, id)
	end
	for _, id in ipairs(ids) do
		removeInstance(id)
	end
	table.clear(activeByOwner)
	table.clear(portalTraverserCooldowns)
	table.clear(portalFocusParts)
	table.clear(temporalBuffers)
	table.clear(lastSampleAt)
	table.clear(ashShields)
	table.clear(lifecycleEpochs)
	totalActiveCount = 0
end

function MarqueeSetPieceService.handlePortalStep(player: Player, portalId: string): (boolean, { [string]: any }?)
	if not player or type(portalId) ~= "string" then return false, nil end
	local entry = MarqueeSetPieceService.getActivePortal(portalId)
	if not entry or type(entry.data.linkedPortalId) ~= "string" then return false, nil end
	local exitPortal = MarqueeSetPieceService.getActivePortal(entry.data.linkedPortalId)
	if not exitPortal then return false, nil end
	local blocked, _ = isEndpointBlocked(exitPortal.position, player)
	if blocked then return false, nil end

	local t = nowSec()
	local cdMap = portalTraverserCooldowns[player.UserId]
	if not cdMap then
		cdMap = {}
		portalTraverserCooldowns[player.UserId] = cdMap
	end
	local cdSec = if RemoteSanitizer.isFiniteNumber(entry.data.cooldownSec) then entry.data.cooldownSec else DEFAULT_PORTAL_COOLDOWN_SEC
	if t < (cdMap[entry.data.pairId] or 0) then return false, nil end
	cdMap[entry.data.pairId] = t + cdSec
	safeTeleport(player, exitPortal.position, exitPortal.data.facingDir)

	local res = {
		powerId = "gate",
		kind = "TwoWayPortal",
		traversed = true,
		fromPortalId = entry.id,
		toPortalId = exitPortal.id,
		origin = entry.position,
		destination = exitPortal.position,
		color = entry.data.color,
		accentColor = entry.data.accentColor,
		cueId = "dodge_whoosh",
	}
	broadcastVfx(exitPortal.position, 60, res)
	return true, res
end

function MarqueeSetPieceService.triggerMistDecoySwap(player: Player, context: { [string]: any }?): (boolean, { [string]: any }?)
	local spec = MarqueeSetPieceConfig.getSetPiece("seer_of_fog")
	if not spec or not player then return false, nil end
	local origin, aimDir = resolvePlayerState(player, context)
	local swapDist = spec.params.swapDistance or 24
	local desired = if context and isSafeVector(context.targetPos) then clampDistance(origin, context.targetPos, swapDist) else origin - aimDir * (swapDist * 0.85)
	if not isSafeVector(desired) then return false, nil end
	local t = nowSec()
	local decoyId = nextInstanceId("mist_decoy")
	registerInstance({
		id = decoyId,
		ownerUserId = player.UserId,
		powerId = spec.id,
		kind = spec.kind,
		position = origin,
		radius = spec.radius,
		createdAt = t,
		expiresAt = t + spec.durationSec,
		data = { decoyPos = origin, swapPos = desired, facingDir = aimDir },
	})
	safeTeleport(player, desired, aimDir)
	local payload = {
		powerId = spec.id,
		kind = spec.kind,
		origin = origin,
		decoyPos = origin,
		newPos = desired,
		radius = spec.radius,
		durationSec = spec.durationSec,
		swapped = true,
		color = spec.color,
		accentColor = spec.accentColor,
		cueId = spec.cueId,
		impactCueId = spec.impactCueId,
		instanceId = decoyId,
	}
	broadcastVfx(origin, 90, payload)
	return true, payload
end

local function findActiveDomeForOwner(userId: number): ActiveInstance?
	local owned = activeByOwner[userId]
	if not owned then return nil end
	local t = nowSec()
	for id in pairs(owned) do
		local inst = activeInstances[id]
		if inst and inst.powerId == "surge_field" and t < inst.expiresAt then return inst end
	end
	return nil
end

local handlerEnv: MarqueeSetPieceHandlers.HandlerEnv = {
	nowSec = nowSec,
	nextInstanceId = nextInstanceId,
	registerInstance = registerInstance,
	removeInstance = removeInstance,
	findActiveDomeForOwner = findActiveDomeForOwner,
	safeTeleport = safeTeleport,
	applyHealAndEnergy = applyHealAndEnergy,
	recordTemporalSample = MarqueeSetPieceService.recordTemporalSample,
	getTemporalBuffer = function(userId: number) return temporalBuffers[userId] end,
	getLifecycleEpoch = getLifecycleEpoch,
	armAshShield = function(userId: number, pct: number, ttlSec: number) ashShields[userId] = { shieldPct = pct, expiresAt = nowSec() + ttlSec, charges = 1 } end,
	isEndpointBlocked = isEndpointBlocked,
	attachPortalFocus = attachPortalFocus,
	getNearbyTargets = function(origin, radius, excludeUserId) return if deps.getNearbyTargets then deps.getNearbyTargets(origin, radius, excludeUserId) else {} end,
	onDamageArea = function(player, center, radius, damageMult, label)
		if deps.onDamageArea then deps.onDamageArea(player, center, radius, damageMult, label) end
	end,
}

function MarqueeSetPieceService.tryExecuteSetPiece(player: Player, powerId: string, skillKey: string, context: { [string]: any }?): (boolean, { [string]: any }?)
	if not player or type(powerId) ~= "string" then return false, nil end
	local spec = MarqueeSetPieceConfig.getSetPiece(powerId)
	if not spec then return false, nil end
	if powerId == "seer_of_fog" then return MarqueeSetPieceService.triggerMistDecoySwap(player, context) end
	local origin, aimDir, hp, maxHp, energy = resolvePlayerState(player, context)
	local targetPos = if context and isSafeVector(context.targetPos) then clampDistance(origin, context.targetPos, 140) else origin + aimDir * math.min(spec.radius * 0.9, 36)
	local payload: { [string]: any } = {
		powerId = spec.id,
		kind = spec.kind,
		skillKey = if type(skillKey) == "string" then skillKey else spec.key,
		origin = origin,
		targetPos = targetPos,
		aimDir = aimDir,
		radius = spec.radius,
		durationSec = spec.durationSec,
		color = spec.color,
		accentColor = spec.accentColor,
		cueId = spec.cueId,
		impactCueId = spec.impactCueId,
	}
	local ok = MarqueeSetPieceHandlers.execute(handlerEnv, powerId, player, spec, origin, aimDir, targetPos, hp, maxHp, energy, context, payload)
	if not ok then return false, nil end
	broadcastVfx(origin, math.max(90, spec.radius * 3), payload)
	return true, payload
end

function MarqueeSetPieceService.tick(dt: number): number
	if not RemoteSanitizer.isFiniteNumber(dt) or dt <= 0 then return 0 end
	local safeDt, t = math.min(dt, 0.5), nowSec()
	local expired: { string } = {}
	for id, inst in pairs(activeInstances) do
		if t >= inst.expiresAt then
			table.insert(expired, id)
		elseif inst.kind == "FractureTidal" or inst.kind == "CycloneChainLightning" then
			if isSafeVector(inst.data.velocity) then inst.position = inst.position + inst.data.velocity * safeDt end
		elseif inst.kind == "LawPillarsBeam" then
			inst.data.angle = (inst.data.angle or 0) + (if RemoteSanitizer.isFiniteNumber(inst.data.orbitSpeedRad) then inst.data.orbitSpeedRad else 1.9) * safeDt
		end
	end
	for _, id in ipairs(expired) do
		removeInstance(id)
	end
	for uid, shield in pairs(ashShields) do
		if t >= shield.expiresAt or shield.charges <= 0 then ashShields[uid] = nil end
	end
	local activePortals: { ActiveInstance } = {}
	for _, inst in pairs(activeInstances) do
		if inst.kind == "TwoWayPortal" and t < inst.expiresAt then table.insert(activePortals, inst) end
	end
	for _, plr in ipairs(Players:GetPlayers()) do
		local uid = plr.UserId
		local pos, _, hp, _, energy = resolvePlayerState(plr, nil)
		if (t - (lastSampleAt[uid] or 0)) >= SAMPLE_INTERVAL_SEC then MarqueeSetPieceService.recordTemporalSample(uid, pos, hp, energy, t) end
		for _, portal in ipairs(activePortals) do
			if dist(pos, portal.position) <= portal.radius then
				if MarqueeSetPieceService.handlePortalStep(plr, portal.id) then break end
			end
		end
	end
	return #expired
end

function MarqueeSetPieceService.createCombatSetPieceHook(): (event: string, actor: Player, ctx: { [string]: any }) -> ()
	return function(event: string, actor: Player, ctx: { [string]: any })
		if not actor then return end
		if event == "SkillCast" then
			local key = if type(ctx.key) == "string" then ctx.key else ""
			local powerId: string? = if type(ctx.powerId) == "string" then ctx.powerId else nil
			if not powerId and deps.getPlayerPowerId then
				local ok, resolved = pcall(deps.getPlayerPowerId, actor, key)
				if ok and type(resolved) == "string" then powerId = resolved end
			end
			if powerId and MarqueeSetPieceConfig.hasSetPiece(powerId) then MarqueeSetPieceService.tryExecuteSetPiece(actor, powerId, key, ctx) end
		elseif event == "Damaged" then
			local isLethal = ctx.isLethal == true
			if not isLethal and RemoteSanitizer.isFiniteNumber(ctx.hp) then isLethal = (ctx.hp :: number) <= 0 end
			if not isLethal then return end
			local fired, pct = MarqueeSetPieceService.triggerAshShieldIfArmed(actor.UserId)
			if fired then
				local origin, _, _, maxHp = resolvePlayerState(actor, ctx)
				applyHealAndEnergy(actor, maxHp * pct, 0)
				local spec = MarqueeSetPieceConfig.getSetPiece("phoenix")
				if spec then
					broadcastVfx(origin, 72, {
						powerId = "phoenix",
						kind = "HealGlideRebirth",
						origin = origin,
						ashShieldTriggered = true,
						radius = spec.radius,
						color = spec.color,
						accentColor = spec.accentColor,
						cueId = spec.impactCueId,
					})
				end
			end
		end
	end
end

bindPlayerLifecycle = function(player: Player)
	local uid = player.UserId
	if playerConnections[uid] then return end
	local conns: { RBXScriptConnection } = {}
	local function bindCharacter(char: Model)
		local hum = char:FindFirstChildOfClass("Humanoid") or char:WaitForChild("Humanoid", 5) :: Humanoid?
		if hum then
			local diedConn: RBXScriptConnection? = nil
			local c = hum.Died:Connect(function()
				MarqueeSetPieceService.clearPlayer(uid)
				local dc = diedConn
				if dc then pcall(function() dc:Disconnect() end) end
			end)
			diedConn = c
			table.insert(conns, c)
		end
	end
	table.insert(
		conns,
		player.CharacterAdded:Connect(function(char: Model)
			bumpLifecycleEpoch(uid)
			bindCharacter(char)
		end)
	)
	playerConnections[uid] = conns
	if player.Character then task.spawn(bindCharacter, player.Character) end
end

function MarqueeSetPieceService.init(serviceDeps: ServiceDeps?)
	if serviceDeps then deps = serviceDeps end
	if initialized then return end
	initialized = true
	Players.PlayerAdded:Connect(bindPlayerLifecycle)
	Players.PlayerRemoving:Connect(function(player: Player) MarqueeSetPieceService.clearPlayer(player.UserId, true) end)
	for _, plr in ipairs(Players:GetPlayers()) do
		bindPlayerLifecycle(plr)
	end
end

return MarqueeSetPieceService
