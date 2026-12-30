--!strict
-- Combat Spatial & Line-of-Effect Validation Module (Extracted from CombatService.luau)
-- Owns:
--   * Dual-height (+1.5 / +2.6 stud) hasLineOfEffect wall raycasts
--   * raycastClampDest safe ground-target/dash clamping
--   * <= 120-stud Spherecast Air-Slam clamp
--   * PlatformStand-safe deck AlignPosition knockdowns (clean teardown & restoration)
--   * Safe-Zone, PvP eligibility, enemy & PvP radius queries

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Islands = require(Shared:WaitForChild("Islands"))

local CombatLineOfEffect = {}

CombatLineOfEffect.LOE_HEIGHT_LOW = 1.5
CombatLineOfEffect.LOE_HEIGHT_HIGH = 2.6
CombatLineOfEffect.AIR_SLAM_MAX_STUDS = 120.0
CombatLineOfEffect.KNOCKDOWN_DEFAULT_SEC = 0.24

-- Reused module-level RaycastParams (zero per-cast allocations)
local sharedLoeParams = RaycastParams.new()
sharedLoeParams.FilterType = Enum.RaycastFilterType.Exclude

function CombatLineOfEffect.raycastClampDest(char: Model, origin: Vector3, delta: Vector3): Vector3
	local rp = sharedLoeParams
	rp.FilterDescendantsInstances = { char }
	local hit = Workspace:Raycast(origin, delta, rp)
	local dest = if hit then (hit.Position - delta.Unit * 3.0) else (origin + delta)
	return if dest.Y < Islands.OCEAN_Y + 3.0 then Vector3.new(dest.X, Islands.OCEAN_Y + 3.0, dest.Z) else dest
end

-- Dual-height (+1.5 / +2.6 stud) anti-wall-clip Line-of-Effect check.
-- Returns true if EITHER waist (+1.5) or chest (+2.6) ray reaches target cleanly;
-- rejects hits obstructed by solid geometry at both heights.
function CombatLineOfEffect.hasLineOfEffect(origin: Vector3, targetPos: Vector3, ignoreList: { Instance }): boolean
	local flatDx = targetPos.X - origin.X
	local flatDz = targetPos.Z - origin.Z
	local delta = targetPos - origin
	if delta.Magnitude <= 1.25 then return true end
	sharedLoeParams.FilterDescendantsInstances = ignoreList

	local heights = { CombatLineOfEffect.LOE_HEIGHT_LOW, CombatLineOfEffect.LOE_HEIGHT_HIGH }
	for i = 1, #heights do
		local h = heights[i]
		local rOrig = Vector3.new(origin.X, origin.Y + h - 1.5, origin.Z)
		local rTarget = Vector3.new(targetPos.X, targetPos.Y + h - 1.5, targetPos.Z)
		local rDelta = rTarget - rOrig
		if rDelta.Magnitude <= 1.0 or (flatDx * flatDx + flatDz * flatDz) <= 1.0 then return true end
		local ok, hit = pcall(function(): RaycastResult? return Workspace:Raycast(rOrig, rDelta, sharedLoeParams) end)
		if not ok or not hit then return true end
		if (hit.Position - rTarget).Magnitude <= 2.5 then return true end
	end
	return false
end

function CombatLineOfEffect.hasClearLineOfSight(origin: Vector3, targetPos: Vector3, ignoreList: { Instance }): boolean return CombatLineOfEffect.hasLineOfEffect(origin, targetPos, ignoreList) end

-- <= 120-stud Spherecast Air-Slam clamp: finds the highest valid deck/ground impact below origin
-- without tunneling through decks or exceeding AIR_SLAM_MAX_STUDS.
function CombatLineOfEffect.spherecastAirSlamClamp(char: Model?, origin: Vector3, requestedDownDist: number?, radius: number?): (Vector3, number)
	local dist = math.clamp(requestedDownDist or CombatLineOfEffect.AIR_SLAM_MAX_STUDS, 1.0, CombatLineOfEffect.AIR_SLAM_MAX_STUDS)
	local castRadius = math.clamp(radius or 1.8, 0.5, 4.0)
	local dir = Vector3.new(0, -dist, 0)
	sharedLoeParams.FilterDescendantsInstances = if char then { char } else {}

	local hit: RaycastResult? = nil
	local okSphere, res = pcall(function(): RaycastResult? return Workspace:Spherecast(origin, castRadius, dir, sharedLoeParams) end)
	if okSphere and res then
		hit = res
	else
		local okRay, rayRes = pcall(function(): RaycastResult? return Workspace:Raycast(origin, dir, sharedLoeParams) end)
		if okRay and rayRes then hit = rayRes end
	end

	if hit and hit.Position then
		local clampedDist = math.clamp(origin.Y - hit.Position.Y, 0.0, CombatLineOfEffect.AIR_SLAM_MAX_STUDS)
		local floorY = math.max(Islands.OCEAN_Y + 3.0, hit.Position.Y + 2.5)
		return Vector3.new(origin.X, floorY, origin.Z), clampedDist
	end
	local fallbackY = math.max(Islands.OCEAN_Y + 3.0, origin.Y - dist)
	return Vector3.new(origin.X, fallbackY, origin.Z), math.min(dist, CombatLineOfEffect.AIR_SLAM_MAX_STUDS)
end

-- PlatformStand-safe deck AlignPosition knockdown (never wedges rigs below boat decks or freezes PlatformStand).
function CombatLineOfEffect.applyDeckSafeKnockdown(root: BasePart?, hum: Humanoid?, origin: Vector3, speed: number, durationSec: number?)
	if not root or root.Anchored then return end
	local delta = root.Position - origin
	local flat = Vector3.new(delta.X, 0, delta.Z)
	if flat.Magnitude < 0.05 then return end
	local dur = math.clamp(durationSec or CombatLineOfEffect.KNOCKDOWN_DEFAULT_SEC, 0.12, 0.65)
	local travel = math.clamp(speed * dur, 2.0, 26.0)
	local dir = flat.Unit
	local rawTarget = root.Position + dir * travel + Vector3.new(0, 1.5, 0)
	local safeGoal = rawTarget
	local charModel = root.Parent
	if charModel and charModel:IsA("Model") then safeGoal = CombatLineOfEffect.raycastClampDest(charModel, root.Position, rawTarget - root.Position) end

	local prevPlatformStand = false
	if hum then
		prevPlatformStand = hum.PlatformStand
		pcall(function() hum.PlatformStand = true end)
	end

	local att = Instance.new("Attachment")
	att.Name = "TarosKnockdownAtt"
	att.Parent = root
	local align = Instance.new("AlignPosition")
	align.Name = "TarosDeckKnockdown"
	align.Mode = Enum.PositionAlignmentMode.OneAttachment
	align.Attachment0 = att
	align.Position = safeGoal
	align.MaxForce = 42000
	align.MaxVelocity = math.clamp(speed, 16, 75)
	align.Responsiveness = 38
	align.Parent = root

	task.delay(dur, function()
		pcall(function()
			if align and align.Parent then align:Destroy() end
			if att and att.Parent then att:Destroy() end
			if hum and hum.Parent and not prevPlatformStand then hum.PlatformStand = false end
		end)
	end)
end

function CombatLineOfEffect.isPositionInSafeZone(pos: Vector3): boolean
	for _, isl in ipairs(Islands.LIST) do
		if isl.isSafeZone then
			local dx, dz, r = pos.X - isl.center.X, pos.Z - isl.center.Z, isl.radius + 35
			if (dx * dx + dz * dz) <= (r * r) then return true end
		end
	end
	local activePh = Workspace:FindFirstChild("ActivePhenomena")
	if activePh then
		for _, ph in ipairs(Islands.PHENOMENA) do
			if ph.isSafeZone and activePh:FindFirstChild("Phenomenon_" .. ph.id) then
				local dx, dz, r = pos.X - ph.center.X, pos.Z - ph.center.Z, ph.radius + 35
				if (dx * dx + dz * dz) <= (r * r) then return true end
			end
		end
	end
	return false
end

function CombatLineOfEffect.isPlayerInSafeZone(target: Player): boolean
	local hrp = target.Character and target.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	return hrp ~= nil and CombatLineOfEffect.isPositionInSafeZone(hrp.Position)
end

function CombatLineOfEffect.canPvpDamage(attacker: Player, target: Player, sparringSvc: any?, socialCodexSvc: any?, allySvc: any?): boolean
	if attacker == target then return false end
	if sparringSvc then
		local areSparFn: any = sparringSvc.areSparringOpponents
		if type(areSparFn) == "function" and (areSparFn :: (number, number) -> boolean)(attacker.UserId, target.UserId) == true then return true end
		local blockedFn: any = sparringSvc.isThirdPartyBlocked
		if type(blockedFn) == "function" and (blockedFn :: (number, number) -> boolean)(attacker.UserId, target.UserId) == true then return false end
	end
	if CombatLineOfEffect.isPlayerInSafeZone(attacker) or CombatLineOfEffect.isPlayerInSafeZone(target) then return false end
	if socialCodexSvc then
		local hasShieldFn: any = socialCodexSvc.hasMercyShield
		if type(hasShieldFn) == "function" then
			local hasFn = hasShieldFn :: (Player) -> boolean
			if hasFn(target) then return false end
			local clearShieldFn: any = socialCodexSvc.clearMercyShield
			if hasFn(attacker) and type(clearShieldFn) == "function" then (clearShieldFn :: (Player, string) -> ())(attacker, "PvP Mercy Shield broken because you attacked another player!") end
		end
	end
	if allySvc and type(allySvc.canDamage) == "function" then
		local ok, allowed = pcall(allySvc.canDamage, attacker, target)
		if ok then return allowed == true end
	end
	return true
end

function CombatLineOfEffect.findEnemiesInRadius(enemyAIServer: any, origin: Vector3, radius: number): { any }
	local hits: { any } = {}
	if not enemyAIServer then return hits end
	local getFolderFn: any = enemyAIServer.getEnemiesFolder
	if type(getFolderFn) ~= "function" then return hits end
	local folder = (getFolderFn :: () -> Instance?)()
	if not folder then return hits end
	for _, child in ipairs((folder :: Instance):GetChildren()) do
		if child:IsA("Model") then
			local e = enemyAIServer.getEnemyFromModel(child)
			if e and e.alive and (e.root.Position - origin).Magnitude <= radius then table.insert(hits, e) end
		end
	end
	return hits
end

function CombatLineOfEffect.findPvpTargetsInRadius(attacker: Player, origin: Vector3, radius: number, lagCompSvc: any?, canDamageFn: ((Player, Player) -> boolean)?, sparringSvc: any?): { Player }
	local targets: { Player } = {}
	local isInSparFn: any = if sparringSvc then sparringSvc.isInSparringMatch else nil
	local attackerSparring = type(isInSparFn) == "function" and (isInSparFn :: (number) -> boolean)(attacker.UserId) == true
	if not attackerSparring and (CombatLineOfEffect.isPlayerInSafeZone(attacker) or CombatLineOfEffect.isPositionInSafeZone(origin)) then return targets end
	for _, other in ipairs(Players:GetPlayers()) do
		if other ~= attacker and other.Parent == Players then
			local oChar = other.Character
			local oHum = oChar and oChar:FindFirstChildOfClass("Humanoid")
			local oHrp = oChar and oChar:FindFirstChild("HumanoidRootPart") :: BasePart?
			if oHum and oHum.Health > 0 and oHrp then
				local valSphereFn: any = if lagCompSvc then lagCompSvc.validateHitSphere else nil
				local inRange = if type(valSphereFn) == "function" then (valSphereFn :: (Player, Player, Vector3, number) -> boolean)(attacker, other, origin, radius) else ((oHrp.Position - origin).Magnitude <= radius)
				local allowed = if canDamageFn then canDamageFn(attacker, other) else CombatLineOfEffect.canPvpDamage(attacker, other, sparringSvc, nil, nil)
				if inRange and allowed then table.insert(targets, other) end
			end
		end
	end
	return targets
end

local VFX_KIND_CODE: { [string]: number } = {
	MeleeSwing = 1,
	ParryStance = 2,
	ParryFlash = 3,
	DodgeFlash = 4,
	ImpactBurst = 5,
	PathwaySkill = 6,
	BufferedStun = 7,
	GunShot = 8,
}

CombatLineOfEffect.VFX_KIND_CODE = VFX_KIND_CODE

function CombatLineOfEffect.emitVfxPulseUnreliable(remote: any, kind: string, pos: Vector3, radius: number, color: Color3?)
	if not remote then return end
	local code = VFX_KIND_CODE[kind] or 0
	if code == 0 then return end
	local ok, buf = pcall(function()
		local b = buffer.create(16)
		buffer.writeu8(b, 0, code)
		local r = if color then math.min(217, math.floor(color.R * 255 + 0.5)) else 200
		local g = if color then math.min(217, math.floor(color.G * 255 + 0.5)) else 200
		local bl = if color then math.min(217, math.floor(color.B * 255 + 0.5)) else 200
		buffer.writeu8(b, 1, r)
		buffer.writeu8(b, 2, g)
		buffer.writeu8(b, 3, bl)
		buffer.writef32(b, 4, pos.X)
		buffer.writef32(b, 8, pos.Y)
		buffer.writef32(b, 12, pos.Z)
		return b
	end)
	if not ok or not buf then return end
	local cullSq = radius * radius
	for _, plr in ipairs(Players:GetPlayers()) do
		local hrp = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if hrp then
			local d = hrp.Position - pos
			if (d.X * d.X + d.Y * d.Y + d.Z * d.Z) <= cullSq then pcall(function() remote:FireClient(plr, buf) end) end
		end
	end
end

function CombatLineOfEffect.fireFeedback(enemyAIServer: any, vfxPulseRemote: any, pos: Vector3, radius: number, payload: { [string]: any }, alwaysInclude: { Player }?)
	local fbFn: any = if enemyAIServer then enemyAIServer.fireCombatFeedbackNearby else nil
	if type(fbFn) == "function" then (fbFn :: (Vector3, number, { [string]: any }, { Player }) -> ())(pos, radius, payload, alwaysInclude or {}) end
	local kind = payload.kind
	if typeof(kind) == "string" and VFX_KIND_CODE[kind] ~= nil then CombatLineOfEffect.emitVfxPulseUnreliable(vfxPulseRemote, kind, pos, radius, payload.color) end
end

function CombatLineOfEffect.isNearPosition(player: Player, targetPos: Vector3, maxRadius: number): boolean
	local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	return hrp ~= nil and (hrp.Position - targetPos).Magnitude <= maxRadius
end

function CombatLineOfEffect.isNearIslandArea(player: Player, islandIndex: number): boolean
	local isl = Islands.getByIndex(islandIndex)
	return isl ~= nil and CombatLineOfEffect.isNearPosition(player, isl.center, isl.radius + 50)
end

function CombatLineOfEffect.applyExtraEquipmentStats(player: Player, session: any, statConfig: any, raceRegistry: any, equipAgg: any, combatConfig: any, isNight: boolean)
	local derived = statConfig.computeDerived(session.profile.stats)
	local p = session.profile :: any
	local sAny = session :: any
	local raceDef = raceRegistry.get(p.raceId or p.lineageId)
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	local lowHp = hum ~= nil and (hum.Health / math.max(1, hum.MaxHealth)) <= 0.45
	local agg = equipAgg.recalculate(p, { lowHp = lowHp, isNight = isNight })

	local desiredMaxEn = math.max(50, math.floor((derived.maxEnergy + agg.flatEnergy) * math.max(0.6, 1.0 + agg.energyMultDelta) + 0.5))
	if math.abs(session.maxEnergy - desiredMaxEn) > 0.5 then
		session.maxEnergy = desiredMaxEn
		session.energy = math.min(session.energy, session.maxEnergy)
	end
	if not hum then return end
	local desiredMaxHp = math.max(50, math.floor((derived.maxHealth + agg.flatHp) * math.max(0.5, 1.0 + agg.hpMultDelta) + 0.5))
	if math.abs(hum.MaxHealth - desiredMaxHp) > 0.5 then
		local delta = desiredMaxHp - hum.MaxHealth
		hum.MaxHealth = desiredMaxHp
		if delta > 0 then
			hum.Health = math.min(desiredMaxHp, hum.Health + delta)
		elseif hum.Health > desiredMaxHp then
			hum.Health = desiredMaxHp
		end
	end
	local swiftMult = if p.activePassiveId == "swift" and (os.clock() - (sAny.lastDamageTakenAt or -10)) <= 4.0 then 1.35 else 1.0
	local blockMult = if sAny.blocking == true then 0.55 else 1.0
	local sprintMult = if session.sprinting and not sAny.blocking then combatConfig.SPRINT_SPEED_MULT else 1.0
	local nightBonus = if (raceDef.nightSpeedBonus or 0) > 0 and isNight then raceDef.nightSpeedBonus else 0
	local equipSpdMult = math.max(0.65, 1.0 + agg.speedDelta)
	local supMult = math.max(0.72, 1.0 - (sAny.suppressionSpeedPenalty or 0) * agg.suppressionResistMult)
	local desiredWalk = combatConfig.BASE_WALK_SPEED * derived.dashVelocityMult * (raceDef.speedMult + nightBonus) * equipSpdMult * swiftMult * sprintMult * blockMult * supMult
	if math.abs(hum.WalkSpeed - desiredWalk) > 0.25 then hum.WalkSpeed = desiredWalk end
end

return CombatLineOfEffect
