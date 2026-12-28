--!strict
-- Server-Authoritative Marquee Set-Piece Lifecycle Service
-- Executes bespoke mechanical set-pieces for all 15 marquee powers (9 Spirit Herbs +
-- 6 Pathways) plus the Seer of Fog mist-decoy swap hook.
-- Plugs cleanly into CombatService.registerSetPieceHook(...) with zero circular requires.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MarqueeSetPieceConfig = require(Shared:WaitForChild("MarqueeSetPieceConfig"))
local RemoteSanitizer = require(Shared:WaitForChild("RemoteSanitizer"))

export type ServiceDeps = {
	onVfxBroadcast: ((origin: Vector3, radius: number, payload: { [string]: any }) -> ())?,
	onHeal: ((player: Player, amount: number) -> ())?,
	onEnergyRestore: ((player: Player, amount: number) -> ())?,
	onDamageArea: ((player: Player, center: Vector3, radius: number, damageMult: number, label: string) -> ())?,
	getPlayerState: ((player: Player) -> (Vector3?, number?, number?, number?))?,
	getPlayerPowerId: ((player: Player, skillKey: string) -> string?)?,
	getNearbyTargets: ((origin: Vector3, radius: number, excludeUserId: number) -> { Vector3 })?,
	teleportPlayer: ((player: Player, destination: Vector3, lookDir: Vector3?) -> boolean)?,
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
	position: Vector3,
	hp: number,
	energy: number,
}

export type AshShieldState = {
	shieldPct: number,
	expiresAt: number,
	charges: number,
}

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
local temporalBuffers: { [number]: { TemporalSample } } = {}
local lastSampleAt: { [number]: number } = {}
local ashShields: { [number]: AshShieldState } = {}
local playerConnections: { [number]: { RBXScriptConnection } } = {}
local idSeq = 0
local totalActiveCount = 0

local function nowSec(): number
	return os.clock()
end

local function nextInstanceId(prefix: string): string
	idSeq += 1
	return prefix .. "_" .. tostring(idSeq)
end

local function isSafeVector(v: any): boolean
	if typeof(v) ~= "Vector3" then
		return false
	end
	if not RemoteSanitizer.isFiniteNumber(v.X)
		or not RemoteSanitizer.isFiniteNumber(v.Y)
		or not RemoteSanitizer.isFiniteNumber(v.Z)
	then
		return false
	end
	return math.abs(v.X) <= MAX_COORDINATE_ABS
		and math.abs(v.Y) <= MAX_COORDINATE_ABS
		and math.abs(v.Z) <= MAX_COORDINATE_ABS
end

local function safeUnitDir(v: any, fallback: Vector3): Vector3
	if not isSafeVector(v) then
		return fallback
	end
	local mag = math.sqrt(v.X * v.X + v.Y * v.Y + v.Z * v.Z)
	if not RemoteSanitizer.isFiniteNumber(mag) or mag < 0.001 then
		return fallback
	end
	return Vector3.new(v.X / mag, v.Y / mag, v.Z / mag)
end

local function clampDistance(origin: Vector3, target: Vector3, maxDist: number): Vector3
	local dx = target.X - origin.X
	local dy = target.Y - origin.Y
	local dz = target.Z - origin.Z
	local distSq = dx * dx + dy * dy + dz * dz
	if distSq <= maxDist * maxDist or distSq < 0.0001 then
		return target
	end
	local scale = maxDist / math.sqrt(distSq)
	return Vector3.new(origin.X + dx * scale, origin.Y + dy * scale, origin.Z + dz * scale)
end

local function dist(a: Vector3, b: Vector3): number
	local dx = a.X - b.X
	local dy = a.Y - b.Y
	local dz = a.Z - b.Z
	return math.sqrt(dx * dx + dy * dy + dz * dz)
end

local function catmullRom(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: number): Vector3
	local t2 = t * t
	local t3 = t2 * t
	local x = 0.5 * (2 * p1.X
		+ (-p0.X + p2.X) * t
		+ (2 * p0.X - 5 * p1.X + 4 * p2.X - p3.X) * t2
		+ (-p0.X + 3 * p1.X - 3 * p2.X + p3.X) * t3)
	local y = 0.5 * (2 * p1.Y
		+ (-p0.Y + p2.Y) * t
		+ (2 * p0.Y - 5 * p1.Y + 4 * p2.Y - p3.Y) * t2
		+ (-p0.Y + 3 * p1.Y - 3 * p2.Y + p3.Y) * t3)
	local z = 0.5 * (2 * p1.Z
		+ (-p0.Z + p2.Z) * t
		+ (2 * p0.Z - 5 * p1.Z + 4 * p2.Z - p3.Z) * t2
		+ (-p0.Z + 3 * p1.Z - 3 * p2.Z + p3.Z) * t3)
	return Vector3.new(x, y, z)
end

local function sampleSplinePath(origin: Vector3, aimDir: Vector3, length: number, arcHeight: number, segments: number): { Vector3 }
	local flatRight = safeUnitDir(Vector3.new(-aimDir.Z, 0, aimDir.X), Vector3.new(1, 0, 0))
	local p0 = origin - aimDir * (length * 0.15)
	local p1 = origin
	local p2 = origin + aimDir * (length * 0.38) + Vector3.new(0, arcHeight, 0) + flatRight * (arcHeight * 0.45)
	local p3 = origin + aimDir * (length * 0.72) + Vector3.new(0, arcHeight * 0.65, 0) - flatRight * (arcHeight * 0.45)
	local p4 = origin + aimDir * length + Vector3.new(0, arcHeight * 0.2, 0)
	local p5 = origin + aimDir * (length * 1.15)
	local knots = { p0, p1, p2, p3, p4, p5 }

	local safeSegs = math.max(4, math.min(24, math.floor(segments)))
	local out: { Vector3 } = {}
	for i = 0, safeSegs do
		local u = (i / safeSegs) * 3.0
		local span = math.min(2, math.floor(u))
		local localT = u - span
		local a = knots[span + 1]
		local b = knots[span + 2]
		local c = knots[span + 3]
		local d = knots[span + 4]
		table.insert(out, catmullRom(a, b, c, d, localT))
	end
	return out
end

local function removeInstance(id: string)
	local inst = activeInstances[id]
	if not inst then
		return
	end
	activeInstances[id] = nil
	totalActiveCount = math.max(0, totalActiveCount - 1)
	local owned = activeByOwner[inst.ownerUserId]
	if owned then
		owned[id] = nil
		if next(owned) == nil then
			activeByOwner[inst.ownerUserId] = nil
		end
	end
end

local function evictOldestForOwner(ownerUserId: number)
	local owned = activeByOwner[ownerUserId]
	if not owned then
		return
	end
	local oldestId: string? = nil
	local oldestCreated = math.huge
	for instId in pairs(owned) do
		local inst = activeInstances[instId]
		if inst and inst.createdAt < oldestCreated then
			oldestCreated = inst.createdAt
			oldestId = instId
		end
	end
	if oldestId then
		removeInstance(oldestId)
	end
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
	if oldestId then
		removeInstance(oldestId)
	end
end

local function registerInstance(inst: ActiveInstance)
	local owned = activeByOwner[inst.ownerUserId]
	if owned then
		local count = 0
		for _ in pairs(owned) do
			count += 1
		end
		if count >= MAX_ACTIVE_PER_PLAYER then
			evictOldestForOwner(inst.ownerUserId)
		end
	end
	if totalActiveCount >= MAX_ACTIVE_INSTANCES then
		evictOldestGlobal()
	end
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
	local origin: Vector3? = nil
	local hp: number? = nil
	local maxHp: number? = nil
	local energy: number? = nil

	if context and isSafeVector(context.origin) then
		origin = context.origin
	end
	if context and RemoteSanitizer.isFiniteNumber(context.hp) then
		hp = context.hp
	end
	if context and RemoteSanitizer.isFiniteNumber(context.maxHp) then
		maxHp = context.maxHp
	end
	if context and RemoteSanitizer.isFiniteNumber(context.energy) then
		energy = context.energy
	end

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
	if not origin and hrp and isSafeVector(hrp.Position) then
		origin = hrp.Position
	end
	if not hp and hum and RemoteSanitizer.isFiniteNumber(hum.Health) then
		hp = hum.Health
	end
	if not maxHp and hum and RemoteSanitizer.isFiniteNumber(hum.MaxHealth) then
		maxHp = hum.MaxHealth
	end

	local aimDir = Vector3.new(0, 0, -1)
	if context and isSafeVector(context.aimDir) then
		aimDir = safeUnitDir(context.aimDir, aimDir)
	elseif hrp and isSafeVector(hrp.CFrame.LookVector) then
		aimDir = safeUnitDir(hrp.CFrame.LookVector, aimDir)
	end

	return origin or Vector3.new(0, 5, 0), aimDir, hp or 100, maxHp or 100, energy or 100
end

local function safeTeleport(player: Player, dest: Vector3, lookDir: Vector3?): boolean
	if not isSafeVector(dest) then
		return false
	end
	if deps.teleportPlayer then
		local ok, moved = pcall(deps.teleportPlayer, player, dest, lookDir)
		if ok then
			return moved == true
		end
	end
	local char = player.Character
	if not char then
		return false
	end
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
			if hum and hum.Health > 0 then
				hum.Health = math.min(hum.MaxHealth, hum.Health + healAmt)
			end
		end
	end
	if energyAmt > 0 and RemoteSanitizer.isFiniteNumber(energyAmt) then
		if deps.onEnergyRestore then
			pcall(deps.onEnergyRestore, player, energyAmt)
		end
	end
end

local function broadcastVfx(origin: Vector3, radius: number, payload: { [string]: any })
	if deps.onVfxBroadcast then
		pcall(deps.onVfxBroadcast, origin, radius, payload)
	end
end

function MarqueeSetPieceService.recordTemporalSample(
	userId: number,
	pos: Vector3,
	hp: number,
	energy: number,
	nowOverride: number?
)
	if not RemoteSanitizer.isFiniteNumber(userId) or not isSafeVector(pos) then
		return
	end
	if not RemoteSanitizer.isFiniteNumber(hp) or not RemoteSanitizer.isFiniteNumber(energy) then
		return
	end
	local t = if RemoteSanitizer.isFiniteNumber(nowOverride) then (nowOverride :: number) else nowSec()
	local buf = temporalBuffers[userId]
	if not buf then
		buf = {}
		temporalBuffers[userId] = buf
	end
	table.insert(buf, {
		time = t,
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
	if not shield then
		return false, 0
	end
	if nowSec() >= shield.expiresAt or shield.charges <= 0 then
		ashShields[userId] = nil
		return false, 0
	end
	shield.charges -= 1
	local pct = shield.shieldPct
	if shield.charges <= 0 then
		ashShields[userId] = nil
	end
	return true, pct
end

function MarqueeSetPieceService.getActiveCount(): number
	return totalActiveCount
end

function MarqueeSetPieceService.getActivePortal(portalId: string): ActiveInstance?
	local inst = activeInstances[portalId]
	if not inst or inst.kind ~= "TwoWayPortal" then
		return nil
	end
	if nowSec() >= inst.expiresAt then
		removeInstance(portalId)
		return nil
	end
	return inst
end

function MarqueeSetPieceService.getActiveInstancesForPlayer(userId: number): { ActiveInstance }
	local out: { ActiveInstance } = {}
	local owned = activeByOwner[userId]
	if not owned then
		return out
	end
	local t = nowSec()
	for id in pairs(owned) do
		local inst = activeInstances[id]
		if inst and t < inst.expiresAt then
			table.insert(out, inst)
		end
	end
	return out
end

local function disconnectPlayerLifecycle(userId: number)
	local conns = playerConnections[userId]
	if conns then
		for _, c in ipairs(conns) do
			pcall(function()
				c:Disconnect()
			end)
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
	temporalBuffers[userId] = nil
	lastSampleAt[userId] = nil
	ashShields[userId] = nil
	if disconnectLifecycle == true then
		disconnectPlayerLifecycle(userId)
	end
end

local bindPlayerLifecycle: (player: Player) -> ()

function MarqueeSetPieceService.clearPlayerOnSafeZoneOrTransit(userId: number, reason: string?)
	if not RemoteSanitizer.isFiniteNumber(userId) then
		return
	end
	local hadOwned = activeByOwner[userId] ~= nil
	local hadTemporal = temporalBuffers[userId] ~= nil
	local hadAsh = ashShields[userId] ~= nil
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

	-- Tear down all owned surge_field domes, gate portals, mist decoys, temporal anchors, ash shields, and cooldowns
	MarqueeSetPieceService.clearPlayer(userId)

	-- Defensive sweep for any orphaned activeInstances matching ownerUserId
	local orphanIds: { string } = {}
	for id, inst in pairs(activeInstances) do
		if inst.ownerUserId == userId then
			table.insert(orphanIds, id)
		end
	end
	for _, id in ipairs(orphanIds) do
		removeInstance(id)
	end

	local plr: Player? = nil
	if Players and type(Players.GetPlayerByUserId) == "function" then
		local ok, found = pcall(Players.GetPlayerByUserId, Players, userId)
		if ok then
			plr = found
		end
	end

	if plr then
		pcall(function()
			if plr:GetAttribute("BlueDragonFlightActive") ~= nil then
				plr:SetAttribute("BlueDragonFlightActive", false)
			end
			if plr:GetAttribute("MarqueeFlightActive") ~= nil then
				plr:SetAttribute("MarqueeFlightActive", false)
			end
		end)
		local pds = (deps :: any).PlayerDataService
		if pds and type(pds.getSession) == "function" then
			local okS, sess = pcall(pds.getSession, plr)
			if okS and sess then
				local sAny = sess :: any
				local isBlueDragon = (sess.profile and sess.profile.activeHerbId == "blue_dragon")
				if sAny.blueDragonFlightActive or (sAny.isFlying and (isBlueDragon or reason == "transit")) then
					sAny.blueDragonFlightActive = false
					sAny.isFlying = false
					pcall(function()
						plr:SetAttribute("IsFlying", false)
					end)
				end
			end
		end
		if reason ~= "transit" and reason ~= "logout" and plr.Parent and bindPlayerLifecycle then
			bindPlayerLifecycle(plr)
		end
	end

	if (hadOwned or #orphanIds > 0 or hadTemporal or hadAsh) and clearedPos then
		broadcastVfx(clearedPos, 90, {
			kind = "SetPieceClear",
			ownerUserId = userId,
			reason = reason or "safe_zone",
		})
	end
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
	table.clear(temporalBuffers)
	table.clear(lastSampleAt)
	table.clear(ashShields)
	totalActiveCount = 0
end

function MarqueeSetPieceService.handlePortalStep(player: Player, portalId: string): (boolean, { [string]: any }?)
	if not player or type(portalId) ~= "string" then
		return false, nil
	end
	local entry = MarqueeSetPieceService.getActivePortal(portalId)
	if not entry then
		return false, nil
	end
	local linkedId = entry.data.linkedPortalId
	if type(linkedId) ~= "string" then
		return false, nil
	end
	local exitPortal = MarqueeSetPieceService.getActivePortal(linkedId)
	if not exitPortal then
		return false, nil
	end

	local t = nowSec()
	local cdMap = portalTraverserCooldowns[player.UserId]
	if not cdMap then
		cdMap = {}
		portalTraverserCooldowns[player.UserId] = cdMap
	end
	local cdSec = if RemoteSanitizer.isFiniteNumber(entry.data.cooldownSec)
		then entry.data.cooldownSec
		else DEFAULT_PORTAL_COOLDOWN_SEC
	local readyAt = cdMap[entry.data.pairId] or 0
	if t < readyAt then
		return false, nil
	end

	local dest = exitPortal.position
	if not isSafeVector(dest) then
		return false, nil
	end
	cdMap[entry.data.pairId] = t + cdSec
	safeTeleport(player, dest, exitPortal.data.facingDir)

	local res = {
		powerId = "gate",
		kind = "TwoWayPortal",
		traversed = true,
		fromPortalId = entry.id,
		toPortalId = exitPortal.id,
		origin = entry.position,
		destination = dest,
		color = entry.data.color,
		accentColor = entry.data.accentColor,
		cueId = "dodge_whoosh",
	}
	broadcastVfx(dest, 60, res)
	return true, res
end

function MarqueeSetPieceService.triggerMistDecoySwap(player: Player, context: { [string]: any }?): (boolean, { [string]: any }?)
	local spec = MarqueeSetPieceConfig.getSetPiece("seer_of_fog")
	if not spec or not player then
		return false, nil
	end
	local origin, aimDir = resolvePlayerState(player, context)
	local swapDist = spec.params.swapDistance or 24
	local desired = if context and isSafeVector(context.targetPos)
		then clampDistance(origin, context.targetPos, swapDist)
		else origin - aimDir * (swapDist * 0.85)
	if not isSafeVector(desired) then
		return false, nil
	end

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
		data = {
			decoyPos = origin,
			swapPos = desired,
			facingDir = aimDir,
		},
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
	if not owned then
		return nil
	end
	local t = nowSec()
	for id in pairs(owned) do
		local inst = activeInstances[id]
		if inst and inst.powerId == "surge_field" and t < inst.expiresAt then
			return inst
		end
	end
	return nil
end

function MarqueeSetPieceService.tryExecuteSetPiece(
	player: Player,
	powerId: string,
	skillKey: string,
	context: { [string]: any }?
): (boolean, { [string]: any }?)
	if not player or type(powerId) ~= "string" then
		return false, nil
	end
	local spec = MarqueeSetPieceConfig.getSetPiece(powerId)
	if not spec then
		return false, nil
	end
	if powerId == "seer_of_fog" then
		return MarqueeSetPieceService.triggerMistDecoySwap(player, context)
	end

	local t = nowSec()
	local origin, aimDir, hp, maxHp, energy = resolvePlayerState(player, context)
	local targetPos = if context and isSafeVector(context.targetPos)
		then clampDistance(origin, context.targetPos, 140)
		else origin + aimDir * math.min(spec.radius * 0.9, 36)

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

	if powerId == "surge_field" then
		local existing = findActiveDomeForOwner(player.UserId)
		local wantsSwap = existing ~= nil and context ~= nil and (context.mode == "swap" or isSafeVector(context.swapTargetPos))
		if existing and wantsSwap then
			local rawSwap = if context and isSafeVector(context.swapTargetPos) then context.swapTargetPos else targetPos
			local clamped = clampDistance(existing.position, rawSwap, existing.radius)
			safeTeleport(player, clamped, aimDir)
			payload.swapped = true
			payload.origin = existing.position
			payload.targetPos = clamped
			payload.domeId = existing.id
			payload.radius = existing.radius
			payload.arcStart = origin
			payload.arcEnd = clamped
		else
			if existing then
				removeInstance(existing.id)
			end
			local domeId = nextInstanceId("dome")
			registerInstance({
				id = domeId,
				ownerUserId = player.UserId,
				powerId = spec.id,
				kind = spec.kind,
				position = origin,
				radius = spec.params.domeRadius or spec.radius,
				createdAt = t,
				expiresAt = t + spec.durationSec,
				data = {
					arcStart = origin,
					arcEnd = origin + aimDir * (spec.params.arcLength or 34),
				},
			})
			payload.swapped = false
			payload.domeId = domeId
			payload.domeRadius = spec.params.domeRadius or spec.radius
			payload.arcStart = origin
			payload.arcEnd = origin + aimDir * (spec.params.arcLength or 34)
		end

	elseif powerId == "gate" then
		local pairId = nextInstanceId("portal_pair")
		local idA = pairId .. "_A"
		local idB = pairId .. "_B"
		local maxDist = spec.params.maxLinkDist or 140
		local posB = clampDistance(origin, targetPos, maxDist)
		if dist(origin, posB) < 8 then
			posB = origin + aimDir * 28
		end
		local ttl = spec.params.portalTtlSec or spec.durationSec
		local cdSec = spec.params.portalCooldownSec or DEFAULT_PORTAL_COOLDOWN_SEC
		registerInstance({
			id = idA,
			ownerUserId = player.UserId,
			powerId = spec.id,
			kind = spec.kind,
			position = origin,
			radius = spec.params.portalRadius or spec.radius,
			createdAt = t,
			expiresAt = t + ttl,
			data = {
				pairId = pairId,
				linkedPortalId = idB,
				cooldownSec = cdSec,
				facingDir = aimDir,
				color = spec.color,
				accentColor = spec.accentColor,
			},
		})
		registerInstance({
			id = idB,
			ownerUserId = player.UserId,
			powerId = spec.id,
			kind = spec.kind,
			position = posB,
			radius = spec.params.portalRadius or spec.radius,
			createdAt = t,
			expiresAt = t + ttl,
			data = {
				pairId = pairId,
				linkedPortalId = idA,
				cooldownSec = cdSec,
				facingDir = aimDir,
				color = spec.color,
				accentColor = spec.accentColor,
			},
		})
		payload.pairId = pairId
		payload.portalAId = idA
		payload.portalBId = idB
		payload.portalAPos = origin
		payload.portalBPos = posB
		payload.portalCooldownSec = cdSec

	elseif powerId == "golden_giant" then
		local instId = nextInstanceId("giant")
		local scaleMult = spec.params.scaleMult or 2.4
		registerInstance({
			id = instId,
			ownerUserId = player.UserId,
			powerId = spec.id,
			kind = spec.kind,
			position = origin,
			radius = spec.radius,
			createdAt = t,
			expiresAt = t + spec.durationSec,
			data = {
				scaleMult = scaleMult,
				impulseForce = spec.params.impulseForce or 68,
			},
		})
		payload.instanceId = instId
		payload.scaleMult = scaleMult
		payload.impulseForce = spec.params.impulseForce or 68
		payload.shockRings = spec.params.shockRings or 3
		if deps.onDamageArea then
			pcall(deps.onDamageArea, player, origin, spec.radius, spec.damageMult, "GIANT SLAM!")
		end

	elseif powerId == "blue_dragon" then
		local segs = spec.params.splineSegments or 12
		local strafeLen = spec.params.strafeLength or 72
		local arcH = spec.params.arcHeight or 22
		local pts = sampleSplinePath(origin, aimDir, strafeLen, arcH, segs)
		payload.splinePoints = pts
		payload.breathWidth = spec.params.breathWidth or 10
		payload.segmentCount = #pts

	elseif powerId == "quake" then
		local planes = spec.params.fracturePlanes or 5
		local waveLen = spec.params.waveLength or 64
		local waveWidth = spec.params.waveWidth or 28
		local waveSpeed = spec.params.waveSpeed or 38
		local instId = nextInstanceId("quake_wave")
		registerInstance({
			id = instId,
			ownerUserId = player.UserId,
			powerId = spec.id,
			kind = spec.kind,
			position = origin,
			radius = waveWidth * 0.5,
			createdAt = t,
			expiresAt = t + spec.durationSec,
			data = {
				velocity = aimDir * waveSpeed,
				waveWidth = waveWidth,
				waveLength = waveLen,
			},
		})
		payload.instanceId = instId
		payload.fracturePlanes = planes
		payload.waveOrigin = origin
		payload.waveDir = aimDir
		payload.waveLength = waveLen
		payload.waveWidth = waveWidth

	elseif powerId == "gravity" then
		local dropH = spec.params.dropHeight or 88
		local wellRadius = spec.params.wellRadius or spec.radius
		local instId = nextInstanceId("grav_well")
		registerInstance({
			id = instId,
			ownerUserId = player.UserId,
			powerId = spec.id,
			kind = spec.kind,
			position = targetPos,
			radius = wellRadius,
			createdAt = t,
			expiresAt = t + spec.durationSec,
			data = {
				pullStrength = spec.params.pullStrength or 44,
				impactAt = t + (spec.params.descentSec or 0.85),
			},
		})
		payload.instanceId = instId
		payload.meteorStart = targetPos + Vector3.new(12, dropH, -10)
		payload.meteorEnd = targetPos
		payload.descentSec = spec.params.descentSec or 0.85
		payload.pullStrength = spec.params.pullStrength or 44

	elseif powerId == "dough" then
		local dashDist = spec.params.dashDistance or 42
		local samples = math.max(4, math.floor(spec.params.wheelSamples or 8))
		local dashPath: { Vector3 } = {}
		for i = 0, samples do
			table.insert(dashPath, origin + aimDir * ((i / samples) * dashDist))
		end
		local endPos = dashPath[#dashPath]
		payload.dashPath = dashPath
		payload.targetPos = endPos
		payload.barrageCount = spec.params.barrageCount or 12

	elseif powerId == "leopard" then
		local count = math.max(1, math.floor(spec.params.pounceCount or 3))
		local stepDist = spec.params.dashStepDist or 20
		local right = safeUnitDir(Vector3.new(-aimDir.Z, 0, aimDir.X), Vector3.new(1, 0, 0))
		local pouncePoints: { Vector3 } = { origin }
		for i = 1, count do
			local sideOffset = if i % 2 == 1 then 4.5 else -4.5
			local nextPt = origin + aimDir * (stepDist * i) + right * sideOffset
			table.insert(pouncePoints, nextPt)
		end
		payload.pouncePoints = pouncePoints
		payload.pounceCount = count
		payload.afterimageTtlSec = spec.params.afterimageTtlSec or 0.65
		safeTeleport(player, pouncePoints[#pouncePoints], aimDir)

	elseif powerId == "phoenix" then
		local glideDist = spec.params.glideDist or 36
		local healAmt = maxHp * (spec.params.healPct or 0.22)
		applyHealAndEnergy(player, healAmt, 0)
		ashShields[player.UserId] = {
			shieldPct = spec.params.ashShieldPct or 0.30,
			expiresAt = t + (spec.params.shieldTtlSec or 10.0),
			charges = 1,
		}
		payload.glideEnd = origin + aimDir * glideDist + Vector3.new(0, 8, 0)
		payload.healed = healAmt
		payload.ashShieldArmed = true
		payload.ashShieldPct = spec.params.ashShieldPct or 0.30

	elseif powerId == "chronos_weaver" then
		local overrideNow = if context and RemoteSanitizer.isFiniteNumber(context.nowOverride)
			then (context.nowOverride :: number)
			else t
		local rewindSec = spec.params.rewindSec or 3.0
		local minAge = spec.params.minSampleAgeSec or 0.12
		local maxWin = spec.params.maxWindowSec or 3.4
		local buf = temporalBuffers[player.UserId]
		local chosen: TemporalSample? = nil
		if buf and #buf > 0 then
			local targetTime = overrideNow - rewindSec
			local bestDelta = math.huge
			for _, sample in ipairs(buf) do
				local age = overrideNow - sample.time
				if age >= minAge and age <= maxWin then
					local d = math.abs(sample.time - targetTime)
					if d < bestDelta then
						bestDelta = d
						chosen = sample
					end
				end
			end
		end
		if chosen then
			safeTeleport(player, chosen.position, aimDir)
			local hpDelta = chosen.hp - hp
			if hpDelta > 0 then
				applyHealAndEnergy(player, hpDelta, 0)
			else
				local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
				if hum then
					hum.Health = math.max(1, math.min(hum.MaxHealth, chosen.hp))
				end
			end
			if chosen.energy > energy then
				applyHealAndEnergy(player, 0, chosen.energy - energy)
			end
			payload.rewound = true
			payload.rewindPos = chosen.position
			payload.restoredHp = chosen.hp
			payload.restoredEnergy = chosen.energy
			payload.anchorAgeSec = overrideNow - chosen.time
		else
			MarqueeSetPieceService.recordTemporalSample(player.UserId, origin, hp, energy, overrideNow)
			payload.rewound = false
			payload.anchorCaptured = true
			payload.rewindPos = origin
		end

	elseif powerId == "rift_walker" then
		local corridorLen = spec.params.corridorLength or 46
		local tunnelEnd = clampDistance(origin, targetPos, corridorLen)
		if dist(origin, tunnelEnd) < 10 then
			tunnelEnd = origin + aimDir * (corridorLen * 0.75)
		end
		local instId = nextInstanceId("star_cage")
		registerInstance({
			id = instId,
			ownerUserId = player.UserId,
			powerId = spec.id,
			kind = spec.kind,
			position = tunnelEnd,
			radius = spec.params.cageRadius or spec.radius,
			createdAt = t,
			expiresAt = t + spec.durationSec,
			data = {
				tunnelStart = origin,
				tunnelEnd = tunnelEnd,
				cagePosts = spec.params.cagePosts or 8,
			},
		})
		payload.instanceId = instId
		payload.tunnelStart = origin
		payload.tunnelEnd = tunnelEnd
		payload.corridorSteps = spec.params.corridorSteps or 5
		payload.cageRadius = spec.params.cageRadius or spec.radius
		payload.cagePosts = spec.params.cagePosts or 8

	elseif powerId == "shadow_sovereign" then
		local cloneCount = math.max(1, math.floor(spec.params.cloneCount or 2))
		local right = safeUnitDir(Vector3.new(-aimDir.Z, 0, aimDir.X), Vector3.new(1, 0, 0))
		local clonePositions: { Vector3 } = {}
		for i = 1, cloneCount do
			local sign = if i % 2 == 1 then 1 else -1
			table.insert(clonePositions, origin + right * (sign * (6 + i * 2)) - aimDir * 4)
		end
		local instId = nextInstanceId("umbral_domain")
		registerInstance({
			id = instId,
			ownerUserId = player.UserId,
			powerId = spec.id,
			kind = spec.kind,
			position = origin,
			radius = spec.params.domainRadius or spec.radius,
			createdAt = t,
			expiresAt = t + spec.durationSec,
			data = {
				clonePositions = clonePositions,
			},
		})
		payload.instanceId = instId
		payload.clonePositions = clonePositions
		payload.stealthAlpha = spec.params.stealthAlpha or 0.65

	elseif powerId == "star_magistrate" then
		local pillarCount = math.max(2, math.floor(spec.params.pillarCount or 4))
		local orbitRadius = spec.params.orbitRadius or 18
		local instId = nextInstanceId("law_pillars")
		registerInstance({
			id = instId,
			ownerUserId = player.UserId,
			powerId = spec.id,
			kind = spec.kind,
			position = origin,
			radius = orbitRadius,
			createdAt = t,
			expiresAt = t + spec.durationSec,
			data = {
				angle = 0,
				orbitSpeedRad = spec.params.orbitSpeedRad or 1.9,
				pillarCount = pillarCount,
				orbitRadius = orbitRadius,
			},
		})
		local pillarPositions: { Vector3 } = {}
		for i = 1, pillarCount do
			local ang = ((i - 1) / pillarCount) * math.pi * 2
			table.insert(pillarPositions, origin + Vector3.new(math.cos(ang) * orbitRadius, 0, math.sin(ang) * orbitRadius))
		end
		payload.instanceId = instId
		payload.pillarPositions = pillarPositions
		payload.beamLength = spec.params.beamLength or 52

	elseif powerId == "tempest_sovereign" then
		local cycloneSpeed = spec.params.cycloneSpeed or 14
		local hopCount = math.max(1, math.floor(spec.params.hopCount or 4))
		local hopRange = spec.params.hopRange or 28
		local instId = nextInstanceId("cyclone")
		registerInstance({
			id = instId,
			ownerUserId = player.UserId,
			powerId = spec.id,
			kind = spec.kind,
			position = origin + aimDir * 12,
			radius = spec.radius,
			createdAt = t,
			expiresAt = t + spec.durationSec,
			data = {
				velocity = aimDir * cycloneSpeed,
			},
		})
		local candidates: { Vector3 } = {}
		if context and type(context.candidates) == "table" then
			for _, pt in ipairs(context.candidates) do
				if isSafeVector(pt) then
					table.insert(candidates, pt)
				end
			end
		elseif deps.getNearbyTargets then
			local ok, list = pcall(deps.getNearbyTargets, origin, hopRange * 2, player.UserId)
			if ok and type(list) == "table" then
				for _, pt in ipairs(list) do
					if isSafeVector(pt) then
						table.insert(candidates, pt)
					end
				end
			end
		end
		local hopPoints: { Vector3 } = { origin + aimDir * 12 }
		local visited: { [number]: boolean } = {}
		for _ = 1, hopCount do
			local prev = hopPoints[#hopPoints]
			local bestIdx: number? = nil
			local bestDist = hopRange
			for idx, cand in ipairs(candidates) do
				if not visited[idx] then
					local d = dist(prev, cand)
					if d <= bestDist then
						bestDist = d
						bestIdx = idx
					end
				end
			end
			if bestIdx then
				visited[bestIdx] = true
				table.insert(hopPoints, candidates[bestIdx])
			else
				table.insert(hopPoints, prev + aimDir * 10 + Vector3.new(0, 2, 0))
			end
		end
		payload.instanceId = instId
		payload.cycloneStart = origin + aimDir * 12
		payload.cycloneDir = aimDir
		payload.hopPoints = hopPoints
		payload.ringCount = spec.params.ringCount or 5

	elseif powerId == "solar_herald" then
		local domeRadius = spec.params.domeRadius or 22
		local lanceLen = spec.params.lanceLength or 68
		local instId = nextInstanceId("sun_pillar")
		registerInstance({
			id = instId,
			ownerUserId = player.UserId,
			powerId = spec.id,
			kind = spec.kind,
			position = origin,
			radius = domeRadius,
			createdAt = t,
			expiresAt = t + spec.durationSec,
			data = {
				lanceStart = origin + Vector3.new(0, 2, 0),
				lanceEnd = origin + Vector3.new(0, 2, 0) + aimDir * lanceLen,
			},
		})
		payload.instanceId = instId
		payload.domeRadius = domeRadius
		payload.lanceStart = origin + Vector3.new(0, 2, 0)
		payload.lanceEnd = origin + Vector3.new(0, 2, 0) + aimDir * lanceLen
		payload.lanceWidth = spec.params.lanceWidth or 5.5
	end

	broadcastVfx(origin, math.max(90, spec.radius * 3), payload)
	return true, payload
end

function MarqueeSetPieceService.tick(dt: number): number
	if not RemoteSanitizer.isFiniteNumber(dt) or dt <= 0 then
		return 0
	end
	local safeDt = math.min(dt, 0.5)
	local t = nowSec()

	local expired: { string } = {}
	for id, inst in pairs(activeInstances) do
		if t >= inst.expiresAt then
			table.insert(expired, id)
		elseif inst.kind == "FractureTidal" or inst.kind == "CycloneChainLightning" then
			local vel = inst.data.velocity
			if isSafeVector(vel) then
				inst.position = inst.position + vel * safeDt
			end
		elseif inst.kind == "LawPillarsBeam" then
			local speed = if RemoteSanitizer.isFiniteNumber(inst.data.orbitSpeedRad) then inst.data.orbitSpeedRad else 1.9
			inst.data.angle = (inst.data.angle or 0) + speed * safeDt
		end
	end
	for _, id in ipairs(expired) do
		removeInstance(id)
	end

	for userId, shield in pairs(ashShields) do
		if t >= shield.expiresAt or shield.charges <= 0 then
			ashShields[userId] = nil
		end
	end

	-- Sample tracked players for Chronos Weaver 3.0s rewind and check Gate TwoWayPortal entries
	local activePortals: { ActiveInstance } = {}
	for _, inst in pairs(activeInstances) do
		if inst.kind == "TwoWayPortal" and t < inst.expiresAt then
			table.insert(activePortals, inst)
		end
	end
	for _, plr in ipairs(Players:GetPlayers()) do
		local uid = plr.UserId
		local pos, _, hp, _, energy = resolvePlayerState(plr, nil)
		local last = lastSampleAt[uid] or 0
		if (t - last) >= SAMPLE_INTERVAL_SEC then
			MarqueeSetPieceService.recordTemporalSample(uid, pos, hp, energy, t)
		end
		if #activePortals > 0 then
			for _, portal in ipairs(activePortals) do
				if dist(pos, portal.position) <= portal.radius then
					local traversed = MarqueeSetPieceService.handlePortalStep(plr, portal.id)
					if traversed then
						break
					end
				end
			end
		end
	end

	return #expired
end

function MarqueeSetPieceService.createCombatSetPieceHook(): (event: string, actor: Player, ctx: { [string]: any }) -> ()
	return function(event: string, actor: Player, ctx: { [string]: any })
		if not actor then
			return
		end
		if event == "SkillCast" then
			local key = if type(ctx.key) == "string" then ctx.key else ""
			local powerId: string? = if type(ctx.powerId) == "string" then ctx.powerId else nil
			if not powerId and deps.getPlayerPowerId then
				local ok, resolved = pcall(deps.getPlayerPowerId, actor, key)
				if ok and type(resolved) == "string" then
					powerId = resolved
				end
			end
			if powerId and MarqueeSetPieceConfig.hasSetPiece(powerId) then
				MarqueeSetPieceService.tryExecuteSetPiece(actor, powerId, key, ctx)
			end
		elseif event == "Damaged" then
			local isLethal = ctx.isLethal == true
			if not isLethal then
				if RemoteSanitizer.isFiniteNumber(ctx.hp) then
					isLethal = (ctx.hp :: number) <= 0
				elseif actor.Character then
					local hum = actor.Character:FindFirstChildOfClass("Humanoid")
					if hum and RemoteSanitizer.isFiniteNumber(hum.Health) then
						isLethal = hum.Health <= 0
					end
				end
			end
			if not isLethal then
				return
			end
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
	if playerConnections[uid] then
		return
	end
	local conns: { RBXScriptConnection } = {}
	local function bindCharacter(char: Model)
		local hum = char:FindFirstChildOfClass("Humanoid") or char:WaitForChild("Humanoid", 5) :: Humanoid?
		if hum then
			local diedConn: RBXScriptConnection? = nil
			diedConn = hum.Died:Connect(function()
				MarqueeSetPieceService.clearPlayer(uid)
				if diedConn then
					pcall(function()
						diedConn:Disconnect()
					end)
				end
			end)
			table.insert(conns, diedConn :: RBXScriptConnection)
		end
	end
	local charConn = player.CharacterAdded:Connect(bindCharacter)
	table.insert(conns, charConn)
	playerConnections[uid] = conns
	if player.Character then
		task.spawn(bindCharacter, player.Character)
	end
end

function MarqueeSetPieceService.init(serviceDeps: ServiceDeps?)
	if serviceDeps then
		deps = serviceDeps
	end
	if initialized then
		return
	end
	initialized = true
	Players.PlayerAdded:Connect(bindPlayerLifecycle)
	Players.PlayerRemoving:Connect(function(player: Player)
		MarqueeSetPieceService.clearPlayer(player.UserId, true)
	end)
	for _, plr in ipairs(Players:GetPlayers()) do
		bindPlayerLifecycle(plr)
	end
end

return MarqueeSetPieceService
