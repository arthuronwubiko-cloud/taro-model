--!strict
-- Extracted Marquee Set-Piece Power Handlers (15 Marquee Powers + seer_of_fog hook)
-- Companion to MarqueeSetPieceService.luau.
-- Pure table dispatch keeping both modules cleanly < 850 / < 650 LOC.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local RemoteSanitizer = require(Shared:WaitForChild("RemoteSanitizer"))

local MAX_COORDINATE_ABS = 20000
local DEFAULT_PORTAL_COOLDOWN_SEC = 1.25

export type HandlerEnv = {
	nowSec: () -> number,
	nextInstanceId: (prefix: string) -> string,
	registerInstance: (inst: any) -> (),
	removeInstance: (id: string) -> (),
	findActiveDomeForOwner: (userId: number) -> any?,
	safeTeleport: (player: Player, dest: Vector3, lookDir: Vector3?) -> boolean,
	applyHealAndEnergy: (player: Player, healAmt: number, energyAmt: number) -> (),
	recordTemporalSample: (userId: number, pos: Vector3, hp: number, energy: number, nowOverride: number?) -> (),
	getTemporalBuffer: (userId: number) -> { any }?,
	getLifecycleEpoch: (userId: number) -> number,
	armAshShield: (userId: number, pct: number, ttlSec: number) -> (),
	isEndpointBlocked: (pos: Vector3, player: Player?) -> (boolean, string?),
	attachPortalFocus: (portalId: string, owner: Player, focusPart: BasePart?) -> (),
	getNearbyTargets: ((origin: Vector3, radius: number, excludeUserId: number) -> { Vector3 })?,
	onDamageArea: ((player: Player, center: Vector3, radius: number, damageMult: number, label: string) -> ())?,
}

local MarqueeSetPieceHandlers = {}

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

local function catmullRom(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: number): Vector3
	local t2, t3 = t * t, t * t * t
	return Vector3.new(
		0.5 * (2 * p1.X + (-p0.X + p2.X) * t + (2 * p0.X - 5 * p1.X + 4 * p2.X - p3.X) * t2 + (-p0.X + 3 * p1.X - 3 * p2.X + p3.X) * t3),
		0.5 * (2 * p1.Y + (-p0.Y + p2.Y) * t + (2 * p0.Y - 5 * p1.Y + 4 * p2.Y - p3.Y) * t2 + (-p0.Y + 3 * p1.Y - 3 * p2.Y + p3.Y) * t3),
		0.5 * (2 * p1.Z + (-p0.Z + p2.Z) * t + (2 * p0.Z - 5 * p1.Z + 4 * p2.Z - p3.Z) * t2 + (-p0.Z + 3 * p1.Z - 3 * p2.Z + p3.Z) * t3)
	)
end

local function sampleSplinePath(origin: Vector3, aimDir: Vector3, length: number, arcHeight: number, segments: number): { Vector3 }
	local flatRight = safeUnitDir(Vector3.new(-aimDir.Z, 0, aimDir.X), Vector3.new(1, 0, 0))
	local knots = {
		origin - aimDir * (length * 0.15),
		origin,
		origin + aimDir * (length * 0.38) + Vector3.new(0, arcHeight, 0) + flatRight * (arcHeight * 0.45),
		origin + aimDir * (length * 0.72) + Vector3.new(0, arcHeight * 0.65, 0) - flatRight * (arcHeight * 0.45),
		origin + aimDir * length + Vector3.new(0, arcHeight * 0.2, 0),
		origin + aimDir * (length * 1.15),
	}
	local safeSegs = math.max(4, math.min(24, math.floor(segments)))
	local out: { Vector3 } = {}
	for i = 0, safeSegs do
		local u = (i / safeSegs) * 3.0
		local span = math.min(2, math.floor(u))
		table.insert(out, catmullRom(knots[span + 1], knots[span + 2], knots[span + 3], knots[span + 4], u - span))
	end
	return out
end

function MarqueeSetPieceHandlers.execute(
	env: HandlerEnv,
	powerId: string,
	player: Player,
	spec: any,
	origin: Vector3,
	aimDir: Vector3,
	targetPos: Vector3,
	hp: number,
	maxHp: number,
	energy: number,
	context: { [string]: any }?,
	payload: { [string]: any }
): (boolean, string?)
	local t = env.nowSec()

	if powerId == "surge_field" then
		local existing = env.findActiveDomeForOwner(player.UserId)
		local wantsSwap = existing ~= nil and context ~= nil and (context.mode == "swap" or isSafeVector(context.swapTargetPos))
		if existing and wantsSwap then
			local rawSwap = if context and isSafeVector(context.swapTargetPos) then context.swapTargetPos else targetPos
			local clamped = clampDistance(existing.position, rawSwap, existing.radius)
			env.safeTeleport(player, clamped, aimDir)
			payload.swapped = true
			payload.origin = existing.position
			payload.targetPos = clamped
			payload.domeId = existing.id
			payload.radius = existing.radius
			payload.arcStart = origin
			payload.arcEnd = clamped
		else
			if existing then env.removeInstance(existing.id) end
			local domeId = env.nextInstanceId("dome")
			local arcEnd = origin + aimDir * (spec.params.arcLength or 34)
			env.registerInstance({
				id = domeId,
				ownerUserId = player.UserId,
				powerId = spec.id,
				kind = spec.kind,
				position = origin,
				radius = spec.params.domeRadius or spec.radius,
				createdAt = t,
				expiresAt = t + spec.durationSec,
				data = { arcStart = origin, arcEnd = arcEnd },
			})
			payload.swapped = false
			payload.domeId = domeId
			payload.domeRadius = spec.params.domeRadius or spec.radius
			payload.arcStart = origin
			payload.arcEnd = arcEnd
		end
		return true, nil
	elseif powerId == "gate" then
		local maxDist = spec.params.maxLinkDist or 140
		local posB = clampDistance(origin, targetPos, maxDist)
		if dist(origin, posB) < 8 then posB = origin + aimDir * 28 end

		-- Safe-Zone / seat / spar endpoint validation on both ends of two-way gate portals
		local blockedA, reasonA = env.isEndpointBlocked(origin, player)
		if blockedA then return false, reasonA or "blocked_origin" end
		local blockedB, reasonB = env.isEndpointBlocked(posB, nil)
		if blockedB then return false, reasonB or "blocked_destination" end

		local pairId = env.nextInstanceId("portal_pair")
		local idA, idB = pairId .. "_A", pairId .. "_B"
		local ttl = spec.params.portalTtlSec or spec.durationSec
		local cdSec = spec.params.portalCooldownSec or DEFAULT_PORTAL_COOLDOWN_SEC
		local pRad = spec.params.portalRadius or spec.radius
		env.registerInstance({
			id = idA,
			ownerUserId = player.UserId,
			powerId = spec.id,
			kind = spec.kind,
			position = origin,
			radius = pRad,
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
		env.registerInstance({
			id = idB,
			ownerUserId = player.UserId,
			powerId = spec.id,
			kind = spec.kind,
			position = posB,
			radius = pRad,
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
		local focusPart: BasePart? = if context and typeof(context.focusPart) == "Instance" and context.focusPart:IsA("BasePart") then context.focusPart else nil
		env.attachPortalFocus(idA, player, focusPart)
		env.attachPortalFocus(idB, player, focusPart)
		payload.pairId = pairId
		payload.portalAId = idA
		payload.portalBId = idB
		payload.portalAPos = origin
		payload.portalBPos = posB
		payload.portalCooldownSec = cdSec
		return true, nil
	elseif powerId == "golden_giant" then
		local instId = env.nextInstanceId("giant")
		local scaleMult = spec.params.scaleMult or 2.4
		env.registerInstance({
			id = instId,
			ownerUserId = player.UserId,
			powerId = spec.id,
			kind = spec.kind,
			position = origin,
			radius = spec.radius,
			createdAt = t,
			expiresAt = t + spec.durationSec,
			data = { scaleMult = scaleMult, impulseForce = spec.params.impulseForce or 68 },
		})
		payload.instanceId = instId
		payload.scaleMult = scaleMult
		payload.impulseForce = spec.params.impulseForce or 68
		payload.shockRings = spec.params.shockRings or 3
		if env.onDamageArea then pcall(env.onDamageArea, player, origin, spec.radius, spec.damageMult, "GIANT SLAM!") end
		return true, nil
	elseif powerId == "blue_dragon" then
		local pts = sampleSplinePath(origin, aimDir, spec.params.strafeLength or 72, spec.params.arcHeight or 22, spec.params.splineSegments or 12)
		payload.splinePoints = pts
		payload.breathWidth = spec.params.breathWidth or 10
		payload.segmentCount = #pts
		return true, nil
	elseif powerId == "quake" then
		local waveLen, waveWidth, waveSpeed = spec.params.waveLength or 64, spec.params.waveWidth or 28, spec.params.waveSpeed or 38
		local instId = env.nextInstanceId("quake_wave")
		env.registerInstance({
			id = instId,
			ownerUserId = player.UserId,
			powerId = spec.id,
			kind = spec.kind,
			position = origin,
			radius = waveWidth * 0.5,
			createdAt = t,
			expiresAt = t + spec.durationSec,
			data = { velocity = aimDir * waveSpeed, waveWidth = waveWidth, waveLength = waveLen },
		})
		payload.instanceId = instId
		payload.fracturePlanes = spec.params.fracturePlanes or 5
		payload.waveOrigin = origin
		payload.waveDir = aimDir
		payload.waveLength = waveLen
		payload.waveWidth = waveWidth
		return true, nil
	elseif powerId == "gravity" then
		local dropH = spec.params.dropHeight or 88
		local instId = env.nextInstanceId("grav_well")
		env.registerInstance({
			id = instId,
			ownerUserId = player.UserId,
			powerId = spec.id,
			kind = spec.kind,
			position = targetPos,
			radius = spec.params.wellRadius or spec.radius,
			createdAt = t,
			expiresAt = t + spec.durationSec,
			data = { pullStrength = spec.params.pullStrength or 44, impactAt = t + (spec.params.descentSec or 0.85) },
		})
		payload.instanceId = instId
		payload.meteorStart = targetPos + Vector3.new(12, dropH, -10)
		payload.meteorEnd = targetPos
		payload.descentSec = spec.params.descentSec or 0.85
		payload.pullStrength = spec.params.pullStrength or 44
		return true, nil
	elseif powerId == "dough" then
		local dashDist = spec.params.dashDistance or 42
		local samples = math.max(4, math.floor(spec.params.wheelSamples or 8))
		local dashPath: { Vector3 } = {}
		for i = 0, samples do
			table.insert(dashPath, origin + aimDir * ((i / samples) * dashDist))
		end
		payload.dashPath = dashPath
		payload.targetPos = dashPath[#dashPath]
		payload.barrageCount = spec.params.barrageCount or 12
		return true, nil
	elseif powerId == "leopard" then
		local count = math.max(1, math.floor(spec.params.pounceCount or 3))
		local stepDist = spec.params.dashStepDist or 20
		local right = safeUnitDir(Vector3.new(-aimDir.Z, 0, aimDir.X), Vector3.new(1, 0, 0))
		local pouncePoints: { Vector3 } = { origin }
		for i = 1, count do
			table.insert(pouncePoints, origin + aimDir * (stepDist * i) + right * (if i % 2 == 1 then 4.5 else -4.5))
		end
		payload.pouncePoints = pouncePoints
		payload.pounceCount = count
		payload.afterimageTtlSec = spec.params.afterimageTtlSec or 0.65
		env.safeTeleport(player, pouncePoints[#pouncePoints], aimDir)
		return true, nil
	elseif powerId == "phoenix" then
		local glideDist = spec.params.glideDist or 36
		local healAmt = maxHp * (spec.params.healPct or 0.22)
		local shieldPct = spec.params.ashShieldPct or 0.30
		env.applyHealAndEnergy(player, healAmt, 0)
		env.armAshShield(player.UserId, shieldPct, spec.params.shieldTtlSec or 10.0)
		payload.glideEnd = origin + aimDir * glideDist + Vector3.new(0, 8, 0)
		payload.healed = healAmt
		payload.ashShieldArmed = true
		payload.ashShieldPct = shieldPct
		return true, nil
	elseif powerId == "chronos_weaver" then
		local overrideNow = if context and RemoteSanitizer.isFiniteNumber(context.nowOverride) then context.nowOverride :: number else t
		local rewindSec = spec.params.rewindSec or 3.0
		local minAge = spec.params.minSampleAgeSec or 0.12
		local maxWin = spec.params.maxWindowSec or 3.4
		local curEpoch = env.getLifecycleEpoch(player.UserId)
		local buf = env.getTemporalBuffer(player.UserId)
		local chosen: any = nil
		if buf and #buf > 0 then
			local targetTime = overrideNow - rewindSec
			local bestDelta = math.huge
			for _, sample in ipairs(buf) do
				-- Reject stale samples from a previous lifecycleEpoch (death / respawn / safe-zone / transit)
				if sample.epoch == curEpoch then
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
		end
		if chosen then
			env.safeTeleport(player, chosen.position, aimDir)
			local hpDelta = chosen.hp - hp
			if hpDelta > 0 then
				env.applyHealAndEnergy(player, hpDelta, 0)
			else
				local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
				if hum then hum.Health = math.max(1, math.min(hum.MaxHealth, chosen.hp)) end
			end
			if chosen.energy > energy then env.applyHealAndEnergy(player, 0, chosen.energy - energy) end
			payload.rewound = true
			payload.rewindPos = chosen.position
			payload.restoredHp = chosen.hp
			payload.restoredEnergy = chosen.energy
			payload.anchorAgeSec = overrideNow - chosen.time
			payload.lifecycleEpoch = curEpoch
		else
			env.recordTemporalSample(player.UserId, origin, hp, energy, overrideNow)
			payload.rewound = false
			payload.anchorCaptured = true
			payload.rewindPos = origin
			payload.lifecycleEpoch = curEpoch
		end
		return true, nil
	elseif powerId == "rift_walker" then
		local corridorLen = spec.params.corridorLength or 46
		local tunnelEnd = clampDistance(origin, targetPos, corridorLen)
		if dist(origin, tunnelEnd) < 10 then tunnelEnd = origin + aimDir * (corridorLen * 0.75) end
		local instId = env.nextInstanceId("star_cage")
		env.registerInstance({
			id = instId,
			ownerUserId = player.UserId,
			powerId = spec.id,
			kind = spec.kind,
			position = tunnelEnd,
			radius = spec.params.cageRadius or spec.radius,
			createdAt = t,
			expiresAt = t + spec.durationSec,
			data = { tunnelStart = origin, tunnelEnd = tunnelEnd, cagePosts = spec.params.cagePosts or 8 },
		})
		payload.instanceId = instId
		payload.tunnelStart = origin
		payload.tunnelEnd = tunnelEnd
		payload.corridorSteps = spec.params.corridorSteps or 5
		payload.cageRadius = spec.params.cageRadius or spec.radius
		payload.cagePosts = spec.params.cagePosts or 8
		return true, nil
	elseif powerId == "shadow_sovereign" then
		local cloneCount = math.max(1, math.floor(spec.params.cloneCount or 2))
		local right = safeUnitDir(Vector3.new(-aimDir.Z, 0, aimDir.X), Vector3.new(1, 0, 0))
		local clonePositions: { Vector3 } = {}
		for i = 1, cloneCount do
			table.insert(clonePositions, origin + right * ((if i % 2 == 1 then 1 else -1) * (6 + i * 2)) - aimDir * 4)
		end
		local instId = env.nextInstanceId("umbral_domain")
		env.registerInstance({
			id = instId,
			ownerUserId = player.UserId,
			powerId = spec.id,
			kind = spec.kind,
			position = origin,
			radius = spec.params.domainRadius or spec.radius,
			createdAt = t,
			expiresAt = t + spec.durationSec,
			data = { clonePositions = clonePositions },
		})
		payload.instanceId = instId
		payload.clonePositions = clonePositions
		payload.stealthAlpha = spec.params.stealthAlpha or 0.65
		return true, nil
	elseif powerId == "star_magistrate" then
		local pillarCount = math.max(2, math.floor(spec.params.pillarCount or 4))
		local orbitRadius = spec.params.orbitRadius or 18
		local instId = env.nextInstanceId("law_pillars")
		env.registerInstance({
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
		return true, nil
	elseif powerId == "tempest_sovereign" then
		local cycloneSpeed = spec.params.cycloneSpeed or 14
		local hopCount = math.max(1, math.floor(spec.params.hopCount or 4))
		local hopRange = spec.params.hopRange or 28
		local instId = env.nextInstanceId("cyclone")
		env.registerInstance({
			id = instId,
			ownerUserId = player.UserId,
			powerId = spec.id,
			kind = spec.kind,
			position = origin + aimDir * 12,
			radius = spec.radius,
			createdAt = t,
			expiresAt = t + spec.durationSec,
			data = { velocity = aimDir * cycloneSpeed },
		})
		local candidates: { Vector3 } = {}
		if context and type(context.candidates) == "table" then
			local rawCandidates: { unknown } = context.candidates :: { unknown }
			for _, pt in ipairs(rawCandidates) do
				if typeof(pt) == "Vector3" and isSafeVector(pt) then table.insert(candidates, pt) end
			end
		elseif env.getNearbyTargets then
			local ok, list = pcall(env.getNearbyTargets, origin, hopRange * 2, player.UserId)
			if ok and type(list) == "table" then
				local rawList: { unknown } = list :: { unknown }
				for _, pt in ipairs(rawList) do
					if typeof(pt) == "Vector3" and isSafeVector(pt) then table.insert(candidates, pt) end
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
		return true, nil
	elseif powerId == "solar_herald" then
		local domeRadius, lanceLen = spec.params.domeRadius or 22, spec.params.lanceLength or 68
		local instId = env.nextInstanceId("sun_pillar")
		local lanceStart = origin + Vector3.new(0, 2, 0)
		local lanceEnd = lanceStart + aimDir * lanceLen
		env.registerInstance({
			id = instId,
			ownerUserId = player.UserId,
			powerId = spec.id,
			kind = spec.kind,
			position = origin,
			radius = domeRadius,
			createdAt = t,
			expiresAt = t + spec.durationSec,
			data = { lanceStart = lanceStart, lanceEnd = lanceEnd },
		})
		payload.instanceId = instId
		payload.domeRadius = domeRadius
		payload.lanceStart = lanceStart
		payload.lanceEnd = lanceEnd
		payload.lanceWidth = spec.params.lanceWidth or 5.5
		return true, nil
	end

	return true, nil
end

return MarqueeSetPieceHandlers
