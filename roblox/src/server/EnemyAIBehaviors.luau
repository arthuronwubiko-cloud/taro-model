--!strict
-- Extracted Enemy AI Behaviors & Boss Pattern/Telegraph Module
-- Owns:
--   * 5 living patrol routines (PairedSentryPatrol, LanternWatch, FoundrySmith, CargoTally, BarracksSpar)
--   * Dual-threshold hysteresis state machine (Alert 55/68, Combat 42/95)
--   * Tier-3/4 reactive F-Guard after 3 light M1s + 10.0s NPC guard-break ICD
--   * Boss HP scaling (+35%/extra player, 2.4x cap, 20.0s inactive shed)
--   * State-stripped pooled/sleep-anchored R15 Humanoid setup
--   * 3-phase Boss telegraphs (AmberRing 214,168,52 vs CrimsonWedge 204,54,62) & 4 attack patterns

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CombatConfig = require(Shared:WaitForChild("CombatConfig"))

local AnimationRegistry: any = nil
do
	local animMod = Shared:FindFirstChild("AnimationRegistry")
	if animMod then
		local ok, mod = pcall(require, animMod)
		if ok then AnimationRegistry = mod end
	end
end

export type TelegraphCue = "Parryable" | "Unblockable"
export type TelegraphClass = "ParryableAmber" | "UnblockableCrimson" | "JumpableRing" | "LineOfSightPillar"
export type TelegraphMarker = "ParryWindow" | "GuardBreak"
export type TelegraphShape = "AmberRing" | "CrimsonWedge"
export type BossPattern = "DashCleave" | "RadialBurst" | "Phase2Barrage" | "PathwaySignature"
export type AIState = "Idle" | "Alert" | "Combat"
export type PatrolArchetype = "PairedSentryPatrol" | "LanternWatch" | "FoundrySmith" | "CargoTally" | "BarracksSpar"

local EnemyAIBehaviors = {}

local AMBER_PARRY_COLOR = Color3.fromRGB(214, 168, 52)
local CRIMSON_GUARD_BREAK_COLOR = Color3.fromRGB(204, 54, 62)

EnemyAIBehaviors.AMBER_PARRY_COLOR = AMBER_PARRY_COLOR
EnemyAIBehaviors.CRIMSON_GUARD_BREAK_COLOR = CRIMSON_GUARD_BREAK_COLOR

EnemyAIBehaviors.PATROL_ARCHETYPES = {
	"PairedSentryPatrol",
	"LanternWatch",
	"FoundrySmith",
	"CargoTally",
	"BarracksSpar",
} :: { PatrolArchetype }

-- Dual-threshold hysteresis ranges (studs)
EnemyAIBehaviors.HYSTERESIS = {
	alertEnter = 55,
	alertExit = 68,
	combatEnter = 42,
	combatExit = 95,
}

-- Tier-3/4 reactive F-Guard & NPC guard-break ICD
EnemyAIBehaviors.REACTIVE_GUARD_M1_THRESHOLD = 3
EnemyAIBehaviors.REACTIVE_GUARD_DURATION_SEC = 0.85
EnemyAIBehaviors.NPC_GUARD_BREAK_ICD_SEC = 10.0

-- Boss multiplayer HP scaling (+35%/extra player, 2.4x cap, 20.0s inactive shed)
EnemyAIBehaviors.BOSS_HP_SCALE_PER_PLAYER = 0.35
EnemyAIBehaviors.BOSS_HP_SCALE_CAP = 2.4
EnemyAIBehaviors.BOSS_HP_SHED_SEC = 20.0

local animSeqCounter = 0

local DISABLED_HUMANOID_STATES = {
	"Climbing",
	"Swimming",
	"Flying",
	"Ragdoll",
	"FallingDown",
}

function EnemyAIBehaviors.clampMatteColor(c: Color3): Color3 return Color3.fromRGB(math.clamp(math.floor(c.R * 255 + 0.5), 0, 217), math.clamp(math.floor(c.G * 255 + 0.5), 0, 217), math.clamp(math.floor(c.B * 255 + 0.5), 0, 217)) end

function EnemyAIBehaviors.stripHumanoidStates(hum: Humanoid?)
	if not hum then return end
	for _, stateName in ipairs(DISABLED_HUMANOID_STATES) do
		pcall(function()
			local stateEnum = (Enum.HumanoidStateType :: any)[stateName]
			if stateEnum then hum:SetStateEnabled(stateEnum, false) end
		end)
	end
end

function EnemyAIBehaviors.pickPatrolArchetype(islandIndex: number, spawnPos: Vector3): PatrolArchetype
	local list = EnemyAIBehaviors.PATROL_ARCHETYPES
	local idx = ((math.abs(math.floor(islandIndex * 7 + spawnPos.X * 0.1 + spawnPos.Z * 0.1))) % #list) + 1
	return list[idx]
end

function EnemyAIBehaviors.computePatrolGoal(archetype: PatrolArchetype, homePos: Vector3, t: number): (Vector3, boolean)
	if archetype == "PairedSentryPatrol" then
		local ang = (t * 0.35) % (math.pi * 2)
		return homePos + Vector3.new(math.cos(ang) * 10.0, 0, math.sin(ang) * 10.0), false
	elseif archetype == "LanternWatch" then
		local sway = math.sin(t * 0.5) * 6.0
		return homePos + Vector3.new(sway, 0, 0), true
	elseif archetype == "FoundrySmith" then
		local step = math.floor(t * 0.4) % 2
		return homePos + Vector3.new(if step == 0 then -3.5 else 3.5, 0, 0), true
	elseif archetype == "CargoTally" then
		local zOff = math.sin(t * 0.28) * 12.0
		return homePos + Vector3.new(2.0, 0, zOff), false
	else
		-- BarracksSpar: crisp short-radius footwork ring
		local ang = (t * 0.85) % (math.pi * 2)
		return homePos + Vector3.new(math.cos(ang) * 5.5, 0, math.sin(ang) * 5.5), false
	end
end

function EnemyAIBehaviors.updateHysteresisState(currentState: AIState, dist: number): AIState
	local h = EnemyAIBehaviors.HYSTERESIS
	if currentState == "Idle" then
		if dist <= h.combatEnter then
			return "Combat"
		elseif dist <= h.alertEnter then
			return "Alert"
		end
		return "Idle"
	elseif currentState == "Alert" then
		if dist <= h.combatEnter then
			return "Combat"
		elseif dist > h.alertExit then
			return "Idle"
		end
		return "Alert"
	else
		if dist > h.combatExit then return "Idle" end
		return "Combat"
	end
end

function EnemyAIBehaviors.recordLightM1Hit(enemy: any, now: number): boolean
	local tier = enemy.mobTierIndex or 1
	if tier < 3 then return false end
	local last = enemy.lastLightM1At or 0
	if (now - last) > 2.2 then enemy.lightM1Streak = 0 end
	enemy.lastLightM1At = now
	enemy.lightM1Streak = (enemy.lightM1Streak or 0) + 1
	if enemy.lightM1Streak >= EnemyAIBehaviors.REACTIVE_GUARD_M1_THRESHOLD then
		enemy.lightM1Streak = 0
		if now >= (enemy.npcGuardBreakIcdUntil or 0) then
			enemy.reactiveGuardUntil = now + EnemyAIBehaviors.REACTIVE_GUARD_DURATION_SEC
			pcall(function()
				if enemy.model then enemy.model:SetAttribute("ReactiveGuardActive", true) end
			end)
			return true
		end
	end
	return false
end

function EnemyAIBehaviors.tryBreakNpcGuard(enemy: any, now: number): boolean
	if now < (enemy.reactiveGuardUntil or 0) then
		enemy.reactiveGuardUntil = 0
		enemy.npcGuardBreakIcdUntil = now + EnemyAIBehaviors.NPC_GUARD_BREAK_ICD_SEC
		enemy.staggeredUntil = math.max(enemy.staggeredUntil or 0, now + 1.2)
		pcall(function()
			if enemy.model then enemy.model:SetAttribute("ReactiveGuardActive", false) end
		end)
		return true
	end
	return false
end

function EnemyAIBehaviors.computeScaledBossMaxHp(baseMaxHp: number, activeAttackerCount: number): number
	local extra = math.max(0, activeAttackerCount - 1)
	local mult = math.min(EnemyAIBehaviors.BOSS_HP_SCALE_CAP, 1.0 + EnemyAIBehaviors.BOSS_HP_SCALE_PER_PLAYER * extra)
	return math.max(100, math.floor(baseMaxHp * mult + 0.5))
end

function EnemyAIBehaviors.tryShedBossHpScaling(enemy: any, now: number): boolean
	if not enemy.isBoss then return false end
	local lastHitAt = enemy.lastAttackerHitAt or 0
	if lastHitAt <= 0 or (now - lastHitAt) < EnemyAIBehaviors.BOSS_HP_SHED_SEC then return false end
	if enemy.maxHp <= enemy.baseMaxHp and enemy.scaledAttackers <= 1 then return false end
	local hpRatio = if enemy.maxHp > 0 then math.clamp(enemy.humanoid.Health / enemy.maxHp, 0, 1) else 1
	enemy.maxHp = enemy.baseMaxHp
	enemy.humanoid.MaxHealth = enemy.baseMaxHp
	enemy.humanoid.Health = math.max(1, math.floor(enemy.baseMaxHp * hpRatio + 0.5))
	enemy.scaledAttackers = 0
	return true
end

function EnemyAIBehaviors.resolveBossPhase(healthRatio: number): number
	if healthRatio <= 0.30 then
		return 3
	elseif healthRatio <= 0.60 then
		return 2
	end
	return 1
end

local function scheduleDebris(inst: Instance, lifetime: number)
	local life = math.max(0.1, lifetime)
	local ok = pcall(function() Debris:AddItem(inst, life) end)
	if not ok then task.delay(life, function()
		if inst and inst.Parent then inst:Destroy() end
	end) end
end

function EnemyAIBehaviors.resolveTelegraphClass(cue: TelegraphCue, isJumpableRing: boolean?, isPillarLos: boolean?): TelegraphClass
	if isPillarLos then return "LineOfSightPillar" end
	if isJumpableRing then return "JumpableRing" end
	if cue == "Unblockable" then return "UnblockableCrimson" end
	return "ParryableAmber"
end

function EnemyAIBehaviors.resolveBossTelegraphFromClip(clipId: string?, fallbackCue: TelegraphCue): (TelegraphCue, TelegraphMarker, TelegraphShape, Color3, number)
	local foundGuardBreak = false
	local foundParryWindow = false
	local markerTime = 0

	if clipId and AnimationRegistry and type(AnimationRegistry.getClip) == "function" then
		local ok, def = pcall(AnimationRegistry.getClip, clipId)
		if ok and type(def) == "table" and type(def.keyframes) == "table" then
			for _, kf in ipairs(def.keyframes) do
				if type(kf) == "table" then
					local kfTbl = kf :: { [string]: unknown }
					local markers = kfTbl.markers
					local kfTime = tonumber(kfTbl.time) or 0
					if type(markers) == "table" then
						for _, mSpec in ipairs(markers :: { unknown }) do
							if type(mSpec) == "table" then
								local mName = (mSpec :: { [string]: unknown }).name
								if mName == "GuardBreak" then
									foundGuardBreak = true
									markerTime = kfTime
								elseif mName == "ParryWindow" and not foundParryWindow then
									foundParryWindow = true
									if not foundGuardBreak then markerTime = kfTime end
								end
							end
						end
					end
				end
			end
		end
	end

	if foundGuardBreak or fallbackCue == "Unblockable" then return "Unblockable", "GuardBreak", "CrimsonWedge", CRIMSON_GUARD_BREAK_COLOR, markerTime end
	return "Parryable", "ParryWindow", "AmberRing", AMBER_PARRY_COLOR, markerTime
end

function EnemyAIBehaviors.emitTelegraphCue(
	fireFeedbackFn: (Vector3, number, { [string]: any }, { Player }?) -> (),
	origin: Vector3,
	groundPos: Vector3,
	radius: number,
	duration: number,
	fallbackCue: TelegraphCue,
	clipId: string?,
	direction: Vector3?,
	customColor: Color3?
)
	local resolvedCue, markerName, telegraphShape, baseColor, markerTime = EnemyAIBehaviors.resolveBossTelegraphFromClip(clipId, fallbackCue)
	local resolvedClass = EnemyAIBehaviors.resolveTelegraphClass(resolvedCue, clipId == "boss_verdant_bloom" or clipId == "boss_umbral_sweep", clipId == "boss_psionic_verdict")
	local safeCol = EnemyAIBehaviors.clampMatteColor(customColor or baseColor)
	local payload: { [string]: any } = {
		kind = "TelegraphCue",
		position = Vector3.new(groundPos.X, math.max(1.6, groundPos.Y), groundPos.Z),
		origin = origin,
		telegraphCue = resolvedCue,
		telegraphClass = resolvedClass,
		markerName = markerName,
		telegraphShape = telegraphShape,
		color = safeCol,
		radius = radius,
		duration = duration,
		direction = direction,
		clipId = clipId,
		isGround = true,
	}
	if markerTime > 0.01 and markerTime < duration then
		task.delay(markerTime, function() fireFeedbackFn(origin, CombatConfig.SPATIAL_VFX_RADIUS, payload, nil) end)
	else
		fireFeedbackFn(origin, CombatConfig.SPATIAL_VFX_RADIUS, payload, nil)
	end
end

function EnemyAIBehaviors.triggerBossAnimClip(fireFeedbackFn: (Vector3, number, { [string]: any }, { Player }?) -> (), enemy: any, clipId: string)
	if AnimationRegistry and type(AnimationRegistry.getClip) == "function" then
		local ok, def = pcall(AnimationRegistry.getClip, clipId)
		if ok and def == nil then return end
	end
	animSeqCounter += 1
	pcall(function()
		enemy.model:SetAttribute("ActiveAnimClip", clipId)
		enemy.model:SetAttribute("ActiveAnimSeq", animSeqCounter)
		enemy.model:SetAttribute("ActiveAnimAt", os.clock())
	end)
	fireFeedbackFn(enemy.root.Position, CombatConfig.SPATIAL_VFX_RADIUS, {
		kind = "AnimClip",
		model = enemy.model,
		clipId = clipId,
		seq = animSeqCounter,
		position = enemy.root.Position,
	}, nil)
end

function EnemyAIBehaviors.spawnTelegraphRing(parentFolder: Instance, position: Vector3, radius: number, duration: number, cue: TelegraphCue, customColor: Color3?)
	local color = EnemyAIBehaviors.clampMatteColor(customColor or (if cue == "Unblockable" then CRIMSON_GUARD_BREAK_COLOR else AMBER_PARRY_COLOR))
	local y = math.max(1.6, position.Y - 2.6)
	local baseCF = CFrame.new(position.X, y, position.Z) * CFrame.Angles(0, 0, math.rad(90))

	local ring = Instance.new("Part")
	ring.Name = "TelegraphRing"
	ring.Shape = Enum.PartType.Cylinder
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CanTouch = false
	ring.CastShadow = false
	ring.Material = Enum.Material.SmoothPlastic
	ring.Color = color
	ring.Transparency = 0.62
	ring.Size = Vector3.new(0.18, math.max(0.5, radius * 0.28), math.max(0.5, radius * 0.28))
	ring.CFrame = baseCF
	ring.Parent = parentFolder
	pcall(function()
		TweenService:Create(ring, TweenInfo.new(math.max(0.08, duration), Enum.EasingStyle.Linear), {
			Size = Vector3.new(0.18, radius * 2, radius * 2),
			Transparency = 0.36,
		}):Play()
	end)
	scheduleDebris(ring, duration + 0.06)

	if cue == "Unblockable" then
		local outer = Instance.new("Part")
		outer.Name = "TelegraphRingOuter"
		outer.Shape = Enum.PartType.Cylinder
		outer.Anchored = true
		outer.CanCollide = false
		outer.CanQuery = false
		outer.CanTouch = false
		outer.CastShadow = false
		outer.Material = Enum.Material.SmoothPlastic
		outer.Color = CRIMSON_GUARD_BREAK_COLOR
		outer.Transparency = 0.48
		outer.Size = Vector3.new(0.14, radius * 2.16, radius * 2.16)
		outer.CFrame = baseCF
		outer.Parent = parentFolder
		scheduleDebris(outer, duration + 0.06)
	end
end

function EnemyAIBehaviors.spawnLineTelegraph(parentFolder: Instance, origin: Vector3, dir: Vector3, width: number, length: number, duration: number, cue: TelegraphCue)
	local flatDir = Vector3.new(dir.X, 0, dir.Z)
	flatDir = if flatDir.Magnitude < 0.01 then Vector3.new(0, 0, -1) else flatDir.Unit
	local color = if cue == "Unblockable" then CRIMSON_GUARD_BREAK_COLOR else AMBER_PARRY_COLOR
	local y = math.max(1.6, origin.Y - 2.6)
	local rect = Instance.new("Part")
	rect.Name = "TelegraphLine"
	rect.Anchored = true
	rect.CanCollide = false
	rect.CanQuery = false
	rect.CanTouch = false
	rect.CastShadow = false
	rect.Material = Enum.Material.SmoothPlastic
	rect.Color = color
	rect.Transparency = 0.56
	rect.Size = Vector3.new(width, 0.18, math.max(0.5, length * 0.2))
	local startCenter = origin + flatDir * (length * 0.1)
	local endCenter = origin + flatDir * (length * 0.5)
	rect.CFrame = CFrame.lookAt(Vector3.new(startCenter.X, y, startCenter.Z), Vector3.new(startCenter.X + flatDir.X, y, startCenter.Z + flatDir.Z))
	rect.Parent = parentFolder
	pcall(
		function()
			TweenService:Create(rect, TweenInfo.new(math.max(0.08, duration), Enum.EasingStyle.Linear), {
				Size = Vector3.new(width, 0.18, length),
				CFrame = CFrame.lookAt(Vector3.new(endCenter.X, y, endCenter.Z), Vector3.new(endCenter.X + flatDir.X, y, endCenter.Z + flatDir.Z)),
				Transparency = 0.34,
			}):Play()
		end
	)
	scheduleDebris(rect, duration + 0.06)
end

function EnemyAIBehaviors.selectBossPattern(enemy: any, targetDist: number): BossPattern
	local roll = math.random()
	if enemy.phase >= 2 and roll < (if enemy.phase >= 3 then 0.38 else 0.30) then return "Phase2Barrage" end
	if roll >= (if enemy.phase >= 2 then 0.30 else 0.0) and roll < (if enemy.phase >= 2 then 0.65 else 0.30) then return "PathwaySignature" end
	if targetDist >= 14 and targetDist <= 45 then return "DashCleave" end
	return "RadialBurst"
end

export type PatternContext = {
	enemyFolder: Instance,
	fireFeedback: (Vector3, number, { [string]: any }, { Player }?) -> (),
	applyStrike: (enemy: any, pos: Vector3, radius: number, dmg: number, cue: TelegraphCue?) -> (),
}

function EnemyAIBehaviors.executeDashCleave(ctx: PatternContext, enemy: any, targetRoot: BasePart)
	local startPos = enemy.root.Position
	local flatDelta = Vector3.new(targetRoot.Position.X - startPos.X, 0, targetRoot.Position.Z - startPos.Z)
	local dir = if flatDelta.Magnitude > 0.1 then flatDelta.Unit else enemy.root.CFrame.LookVector
	local length = 34
	local width = 8
	EnemyAIBehaviors.spawnLineTelegraph(ctx.enemyFolder, startPos, dir, width, length, enemy.telegraphDuration, "Parryable")
	EnemyAIBehaviors.emitTelegraphCue(ctx.fireFeedback, startPos, startPos + dir * (length * 0.5) - Vector3.new(0, 2.6, 0), width * 0.75, enemy.telegraphDuration, "Parryable", nil, dir, AMBER_PARRY_COLOR)
	task.wait(enemy.telegraphDuration)
	if not enemy.alive or os.clock() < enemy.staggeredUntil then return end

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { enemy.model, ctx.enemyFolder }
	local hit = Workspace:Raycast(startPos, dir * length, params)
	local travel = if hit then math.max(2, hit.Distance - 3.5) else length
	local endPos = startPos + dir * travel
	enemy.model:PivotTo(CFrame.lookAt(endPos, endPos + dir))
	ctx.applyStrike(enemy, startPos + dir * (travel * 0.5), 9, enemy.attackDamage * 0.9, "Parryable")
	ctx.applyStrike(enemy, endPos, 10.5, enemy.attackDamage, "Parryable")
end

function EnemyAIBehaviors.executePhase2Barrage(ctx: PatternContext, enemy: any, targetRoot: BasePart)
	local waves = if enemy.phase >= 3 then 4 else 3
	for _ = 1, waves do
		if not enemy.alive or os.clock() < enemy.staggeredUntil then return end
		local lockedPos = targetRoot.Position
		local ringRad = 11.5
		local telegraphSec = if enemy.phase >= 3 then 0.56 else 0.62
		EnemyAIBehaviors.spawnTelegraphRing(ctx.enemyFolder, lockedPos, ringRad, telegraphSec, "Unblockable", CRIMSON_GUARD_BREAK_COLOR)
		EnemyAIBehaviors.emitTelegraphCue(ctx.fireFeedback, lockedPos, lockedPos - Vector3.new(0, 2.6, 0), ringRad, telegraphSec, "Unblockable", "boss_cataclysm_charge", nil, CRIMSON_GUARD_BREAK_COLOR)
		task.delay(telegraphSec, function()
			if enemy.alive and os.clock() >= enemy.staggeredUntil then ctx.applyStrike(enemy, lockedPos, ringRad, enemy.attackDamage * 0.85, "Unblockable") end
		end)
		task.wait(0.42)
	end
end

function EnemyAIBehaviors.executePathwaySignature(ctx: PatternContext, enemy: any, targetRoot: BasePart)
	local fam = enemy.archetypeFamily or ""
	local pw = enemy.pathwayName
	local startPos = enemy.root.Position
	local targetPos = targetRoot.Position
	local flatDelta = Vector3.new(targetPos.X - startPos.X, 0, targetPos.Z - startPos.Z)
	local dir = if flatDelta.Magnitude > 0.1 then flatDelta.Unit else enemy.root.CFrame.LookVector
	local right = Vector3.new(-dir.Z, 0, dir.X)
	local tSec = math.max(0.68, enemy.telegraphDuration)

	if fam == "Trickster" or pw == "Fog Seer" or pw == "Mirage Dancer" or pw == "Waking Dreamer" then
		EnemyAIBehaviors.triggerBossAnimClip(ctx.fireFeedback, enemy, "boss_trickster_blink")
		local leftPos = targetPos - right * 10
		local rightPos = targetPos + right * 10
		EnemyAIBehaviors.spawnTelegraphRing(ctx.enemyFolder, leftPos, 10, tSec, "Parryable", AMBER_PARRY_COLOR)
		EnemyAIBehaviors.spawnTelegraphRing(ctx.enemyFolder, rightPos, 10, tSec, "Parryable", AMBER_PARRY_COLOR)
		EnemyAIBehaviors.emitTelegraphCue(ctx.fireFeedback, targetPos, leftPos - Vector3.new(0, 2.6, 0), 10, tSec, "Parryable", "boss_trickster_blink", nil, AMBER_PARRY_COLOR)
		EnemyAIBehaviors.emitTelegraphCue(ctx.fireFeedback, targetPos, rightPos - Vector3.new(0, 2.6, 0), 10, tSec, "Parryable", "boss_trickster_blink", nil, AMBER_PARRY_COLOR)
		task.wait(tSec)
		if not enemy.alive or os.clock() < enemy.staggeredUntil then return end
		ctx.applyStrike(enemy, leftPos, 10, enemy.attackDamage * 0.9, "Parryable")
		ctx.applyStrike(enemy, rightPos, 10, enemy.attackDamage * 0.9, "Parryable")
	elseif fam == "Umbral" then
		EnemyAIBehaviors.triggerBossAnimClip(ctx.fireFeedback, enemy, "boss_umbral_sweep")
		local ambushPos = targetPos - dir * 8.5
		if (ambushPos - enemy.homePos).Magnitude <= 80 then EnemyAIBehaviors.spawnLineTelegraph(ctx.enemyFolder, startPos, (ambushPos - startPos), 4.0, math.max(4, (ambushPos - startPos).Magnitude), tSec * 0.55, "Parryable") end
		EnemyAIBehaviors.spawnTelegraphRing(ctx.enemyFolder, targetPos, 12.5, tSec, "Parryable", AMBER_PARRY_COLOR)
		EnemyAIBehaviors.emitTelegraphCue(ctx.fireFeedback, targetPos, targetPos - Vector3.new(0, 2.6, 0), 12.5, tSec, "Parryable", "boss_umbral_sweep", dir, AMBER_PARRY_COLOR)
		task.wait(tSec)
		if not enemy.alive or os.clock() < enemy.staggeredUntil then return end
		if (ambushPos - enemy.homePos).Magnitude <= 80 then enemy.model:PivotTo(CFrame.lookAt(ambushPos + Vector3.new(0, 3, 0), targetPos + Vector3.new(0, 3, 0))) end
		ctx.applyStrike(enemy, targetPos, 12.5, enemy.attackDamage * 0.98, "Parryable")
	elseif fam == "Cataclysm" or pw == "Ash Nomad" or pw == "War Marshal" or pw == "Crimson Lunar" then
		EnemyAIBehaviors.triggerBossAnimClip(ctx.fireFeedback, enemy, "boss_cataclysm_charge")
		for i = -1, 1 do
			local angle = math.rad(i * 28)
			local cosA, sinA = math.cos(angle), math.sin(angle)
			local fDir = Vector3.new(dir.X * cosA - dir.Z * sinA, 0, dir.X * sinA + dir.Z * cosA)
			local strikePt = startPos + fDir * 20
			EnemyAIBehaviors.spawnTelegraphRing(ctx.enemyFolder, strikePt, 9.5, tSec, "Unblockable", CRIMSON_GUARD_BREAK_COLOR)
			EnemyAIBehaviors.emitTelegraphCue(ctx.fireFeedback, startPos, strikePt - Vector3.new(0, 2.6, 0), 9.5, tSec, "Unblockable", "boss_cataclysm_charge", fDir, CRIMSON_GUARD_BREAK_COLOR)
			task.delay(tSec, function()
				if enemy.alive and os.clock() >= enemy.staggeredUntil then ctx.applyStrike(enemy, strikePt, 9.5, enemy.attackDamage * 0.85, "Unblockable") end
			end)
		end
		task.wait(tSec)
	elseif fam == "Bulwark" or pw == "Forge Savant" or pw == "Dusk Colossus" then
		EnemyAIBehaviors.triggerBossAnimClip(ctx.fireFeedback, enemy, "boss_bulwark_slam")
		local slamCue: TelegraphCue = if enemy.phase >= 2 then "Unblockable" else "Parryable"
		local slamCol = if slamCue == "Unblockable" then CRIMSON_GUARD_BREAK_COLOR else AMBER_PARRY_COLOR
		EnemyAIBehaviors.spawnTelegraphRing(ctx.enemyFolder, targetPos, 14, tSec, slamCue, slamCol)
		EnemyAIBehaviors.emitTelegraphCue(ctx.fireFeedback, targetPos, targetPos - Vector3.new(0, 2.6, 0), 14, tSec, slamCue, "boss_bulwark_slam", if slamCue == "Unblockable" then dir else nil, slamCol)
		task.wait(tSec)
		if not enemy.alive or os.clock() < enemy.staggeredUntil then return end
		if (targetPos - enemy.homePos).Magnitude <= 80 then enemy.model:PivotTo(CFrame.lookAt(targetPos + Vector3.new(0, 3, 0), targetPos + dir + Vector3.new(0, 3, 0))) end
		ctx.applyStrike(enemy, targetPos, 14, enemy.attackDamage * 1.12, slamCue)
	elseif fam == "SanguineVerdant" or pw == "Verdant Matron" or pw == "Thorn Penitent" then
		EnemyAIBehaviors.triggerBossAnimClip(ctx.fireFeedback, enemy, "boss_verdant_bloom")
		EnemyAIBehaviors.spawnTelegraphRing(ctx.enemyFolder, targetPos, 15, tSec, "Parryable", AMBER_PARRY_COLOR)
		EnemyAIBehaviors.emitTelegraphCue(ctx.fireFeedback, targetPos, targetPos - Vector3.new(0, 2.6, 0), 15, tSec, "Parryable", "boss_verdant_bloom", nil, AMBER_PARRY_COLOR)
		task.wait(tSec)
		if not enemy.alive or os.clock() < enemy.staggeredUntil then return end
		ctx.applyStrike(enemy, targetPos, 15, enemy.attackDamage * 0.8, "Parryable")
		EnemyAIBehaviors.spawnTelegraphRing(ctx.enemyFolder, targetPos, 9, 0.45, "Unblockable", CRIMSON_GUARD_BREAK_COLOR)
		EnemyAIBehaviors.emitTelegraphCue(ctx.fireFeedback, targetPos, targetPos - Vector3.new(0, 2.6, 0), 9, 0.45, "Unblockable", "boss_verdant_bloom", nil, CRIMSON_GUARD_BREAK_COLOR)
		task.delay(0.45, function()
			if enemy.alive and os.clock() >= enemy.staggeredUntil then ctx.applyStrike(enemy, targetPos, 9, enemy.attackDamage * 0.75, "Unblockable") end
		end)
	elseif fam == "Psionic" or pw == "Ivory Scholar" or pw == "Star Magistrate" or pw == "Arcane Hermit" or pw == "Law Arbiter" then
		EnemyAIBehaviors.triggerBossAnimClip(ctx.fireFeedback, enemy, "boss_psionic_verdict")
		EnemyAIBehaviors.spawnLineTelegraph(ctx.enemyFolder, targetPos - dir * 18, dir, 6.5, 36, tSec, "Unblockable")
		EnemyAIBehaviors.spawnLineTelegraph(ctx.enemyFolder, targetPos - right * 18, right, 6.5, 36, tSec, "Unblockable")
		EnemyAIBehaviors.emitTelegraphCue(ctx.fireFeedback, targetPos, targetPos - Vector3.new(0, 2.6, 0), 18, tSec, "Unblockable", "boss_psionic_verdict", dir, CRIMSON_GUARD_BREAK_COLOR)
		EnemyAIBehaviors.emitTelegraphCue(ctx.fireFeedback, targetPos, targetPos - Vector3.new(0, 2.6, 0), 18, tSec, "Unblockable", "boss_psionic_verdict", right, CRIMSON_GUARD_BREAK_COLOR)
		task.wait(tSec)
		if not enemy.alive or os.clock() < enemy.staggeredUntil then return end
		ctx.applyStrike(enemy, targetPos, 9.5, enemy.attackDamage * 0.95, "Unblockable")
		ctx.applyStrike(enemy, targetPos + dir * 12, 7.5, enemy.attackDamage * 0.8, "Unblockable")
		ctx.applyStrike(enemy, targetPos - dir * 12, 7.5, enemy.attackDamage * 0.8, "Unblockable")
		ctx.applyStrike(enemy, targetPos + right * 12, 7.5, enemy.attackDamage * 0.8, "Unblockable")
		ctx.applyStrike(enemy, targetPos - right * 12, 7.5, enemy.attackDamage * 0.8, "Unblockable")
	else
		for i = -1, 1 do
			local pt = targetPos + right * (i * 9)
			EnemyAIBehaviors.spawnTelegraphRing(ctx.enemyFolder, pt, 8.5, tSec, "Parryable", AMBER_PARRY_COLOR)
			EnemyAIBehaviors.emitTelegraphCue(ctx.fireFeedback, startPos, pt - Vector3.new(0, 2.6, 0), 8.5, tSec, "Parryable", nil, nil, AMBER_PARRY_COLOR)
			task.delay(tSec + (i + 1) * 0.14, function()
				if enemy.alive and os.clock() >= enemy.staggeredUntil then ctx.applyStrike(enemy, pt, 8.5, enemy.attackDamage * 0.82, "Parryable") end
			end)
		end
		task.wait(tSec)
	end
end

return EnemyAIBehaviors
