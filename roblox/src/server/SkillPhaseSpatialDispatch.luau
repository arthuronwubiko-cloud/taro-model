--!strict
-- Server-Authoritative Spatial Dispatch for SkillPhaseExecutor (16 Primitives P01-P16, 936 + 60 = 996 Moves)
-- Bridges pure SkillPhaseExecutor plans into live Roblox ExactHitboxSolvers spatial checks,
-- dual-height CombatLineOfEffect wall raycasts, CombatDamagePipeline closed-form math & PvP caps,
-- StatusTagLedger reactions (Shatter, Ignition, Foresight-Drain, Posture-Tax),
-- and active trap/tether lifecycle cleanup.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CombatConfig = require(Shared:WaitForChild("CombatConfig"))
local SkillPhaseExecutor = require(Shared:WaitForChild("SkillPhaseExecutor"))

local CombatDamagePipeline = require(script.Parent:WaitForChild("CombatDamagePipeline"))
local CombatLineOfEffect = require(script.Parent:WaitForChild("CombatLineOfEffect"))
local okExactSolvers, exactSolversMod = pcall(function(): any return require(script.Parent:WaitForChild("Combat"):WaitForChild("ExactHitboxSolvers")) end)
local ExactHitboxSolvers = if okExactSolvers then exactSolversMod else nil

export type DispatchDeps = {
	EnemyAIServer: any?,
	PlayerDataService: any?,
	CombatService: any?,
	LoadoutExclusivityService: any?,
	SeaDangerService: any?,
	SocialCodexService: any?,
	applyPvpDamage: ((
		attacker: Player,
		target: Player,
		dmg: number,
		masteryKey: string,
		isCrit: boolean,
		isGuardBreak: boolean,
		label: string?,
		auraCheck: boolean?,
		isPowerBomb: boolean?,
		postureChip: number?
	) -> boolean)?,
	fireFeedback: ((pos: Vector3, radius: number, payload: { [string]: any }, alwaysInclude: { Player }?) -> ())?,
	addBuff: ((player: Player, buffStat: string, durationSec: number) -> ())?,
}

export type ActiveTrap = {
	id: string,
	owner: Player,
	center: Vector3,
	radius: number,
	expiresAt: number,
	statusTag: SkillPhaseExecutor.StatusTag?,
	dmgPve: number,
	dmgPvp: number,
	masteryKey: string,
}

local SkillPhaseSpatialDispatch = {}

local initialized = false
local deps: DispatchDeps = {}
local activeTraps: { [string]: ActiveTrap } = {}
local trapSeq = 0

function SkillPhaseSpatialDispatch.init(serviceDeps: DispatchDeps?): any
	initialized = true
	if serviceDeps then
		local dAny: any = deps
		for k, v in pairs(serviceDeps :: any) do
			dAny[k] = v
		end
	end
	SkillPhaseExecutor.ensureAllPlansBuilt()
	return SkillPhaseSpatialDispatch
end

function SkillPhaseSpatialDispatch.isInitialized(): boolean return initialized end

function SkillPhaseSpatialDispatch.getCoverageReport(): SkillPhaseExecutor.CoverageReport return SkillPhaseExecutor.getCoverageReport() end

function SkillPhaseSpatialDispatch.getActiveTrapCount(): number
	local n = 0
	local now = os.clock()
	for id, trap in pairs(activeTraps) do
		if now >= trap.expiresAt then
			activeTraps[id] = nil
		else
			n += 1
		end
	end
	return n
end

function SkillPhaseSpatialDispatch.cleanupPlayer(userId: number)
	for id, trap in pairs(activeTraps) do
		if trap.owner and trap.owner.UserId == userId then activeTraps[id] = nil end
	end
	SkillPhaseExecutor.clearTargetTags(userId)
end

local function emitFx(pos: Vector3, radius: number, payload: { [string]: any }, alwaysInclude: { Player }?)
	if deps.fireFeedback then
		pcall(deps.fireFeedback, pos, radius, payload, alwaysInclude)
	elseif deps.EnemyAIServer and type(deps.EnemyAIServer.fireCombatFeedbackNearby) == "function" then
		pcall(deps.EnemyAIServer.fireCombatFeedbackNearby, pos, radius, payload, alwaysInclude)
	end
end

local function applyReactionSideEffects(targetPlayer: Player?, rx: SkillPhaseExecutor.ReactionResult, hitPos: Vector3, attacker: Player)
	if targetPlayer and deps.PlayerDataService and type(deps.PlayerDataService.getSession) == "function" then
		local ok, tSess = pcall(deps.PlayerDataService.getSession, targetPlayer)
		if ok and tSess then
			local tAny = tSess :: any
			if rx.foresightDrain > 0 then tSess.foresightDodges = math.max(0, (tSess.foresightDodges or 0) - rx.foresightDrain) end
			if rx.postureTax > 0 then
				tAny.posture = math.min(CombatConfig.HOLD_BLOCK_POSTURE_MAX, (tAny.posture or 0) + rx.postureTax)
				tAny.lastPostureHitTime = os.clock()
			end
		end
	end
	emitFx(hitPos, CombatConfig.SPATIAL_VFX_RADIUS, {
		kind = "StatusReaction",
		reaction = rx.reaction,
		position = hitPos,
		color = if rx.reaction == "Shatter"
			then Color3.fromRGB(168, 206, 217)
			elseif rx.reaction == "Ignition" then Color3.fromRGB(214, 128, 52)
			elseif rx.reaction == "Foresight-Drain" then Color3.fromRGB(152, 148, 212)
			else Color3.fromRGB(186, 198, 214),
	}, if targetPlayer then { attacker, targetPlayer } else { attacker })
end

local function applyAreaHit(center: Vector3, radius: number, ratio: number, statusTag: SkillPhaseExecutor.StatusTag?, label: string?, ctx: { [string]: any }, reactionsOut: { SkillPhaseExecutor.ReactionResult }): boolean
	local player: Player = ctx.player
	local char: Model? = ctx.char
	local pveDmg = (ctx.pveDmg or 20) * ratio
	local pvpDmg = (ctx.pvpDmg or 15) * ratio
	local masteryKey: string = ctx.masteryKey or "melee:combat"
	local isCrit: boolean = ctx.isCrit == true
	local isGuardBreak: boolean = ctx.isGuardBreak == true
	local postureChip: number = ctx.postureChip or 18
	local eai = deps.EnemyAIServer
	local landed = false
	local now = os.clock()

	if eai then
		for _, enemy in ipairs(CombatLineOfEffect.findEnemiesInRadius(eai, center, radius)) do
			local ignore: { Instance } = {}
			if char then table.insert(ignore, char) end
			if enemy.model then table.insert(ignore, enemy.model) end
			if enemy.root and not CombatLineOfEffect.hasLineOfEffect(center, enemy.root.Position, ignore) then continue end
			local bonusMult = 1.0
			local rxLabel = label
			if statusTag then
				local rx = SkillPhaseExecutor.applyStatusTag(enemy.model, statusTag, now)
				if rx then
					bonusMult += rx.bonusDmgMult
					rxLabel = string.upper(rx.reaction) .. "!"
					table.insert(reactionsOut, rx)
					applyReactionSideEffects(nil, rx, enemy.root.Position, player)
				end
			end
			eai.damageEnemy(enemy, player, pveDmg * bonusMult, masteryKey, isCrit, rxLabel, false, isGuardBreak)
			landed = true
		end
	end

	local applyPvp: ((...any) -> any)? = (deps.applyPvpDamage or (deps.CombatService and deps.CombatService.applyPvpDamage)) :: any
	if applyPvp then
		for _, pvpTarget in ipairs(CombatLineOfEffect.findPvpTargetsInRadius(player, center, radius, nil, nil)) do
			local tChar = pvpTarget.Character
			local tHrp = tChar and tChar:FindFirstChild("HumanoidRootPart") :: BasePart?
			local ignore: { Instance } = {}
			if char then table.insert(ignore, char) end
			if tChar then table.insert(ignore, tChar) end
			if tChar and tHrp and not CombatLineOfEffect.hasLineOfEffect(center, tHrp.Position, ignore) then continue end
			local bonusMult = 1.0
			local rxLabel = label
			local extraPosture = 0
			if statusTag then
				local rx = SkillPhaseExecutor.applyStatusTag(pvpTarget.UserId, statusTag, now)
				if rx then
					bonusMult += rx.bonusDmgMult
					extraPosture = rx.postureTax
					rxLabel = string.upper(rx.reaction) .. "!"
					table.insert(reactionsOut, rx)
					applyReactionSideEffects(pvpTarget, rx, if tHrp then tHrp.Position else center, player)
				end
			end
			if applyPvp(player, pvpTarget, pvpDmg * bonusMult, masteryKey, isCrit, isGuardBreak, rxLabel, false, false, postureChip + extraPosture) then landed = true end
		end
	end

	local sd: any = deps.SeaDangerService
	if sd and type(sd.damagePatrolsInRadius) == "function" then
		local dmgFn: any = sd.damagePatrolsInRadius
		if dmgFn(center, radius, pveDmg, player) then landed = true end
	end
	if deps.SocialCodexService and type(deps.SocialCodexService.damageDummyInRadius) == "function" then pcall(deps.SocialCodexService.damageDummyInRadius, player, center, radius, pveDmg, isCrit, isGuardBreak, label) end
	if landed then ctx.landed = true end
	return landed
end

local function buildHandlers(): {
	[string]: (SkillPhaseExecutor.PhaseSpec, { [string]: any }) -> (boolean?, { SkillPhaseExecutor.ReactionResult }?),
}
	return {
		windup = function(phase, ctx)
			emitFx(ctx.origin, CombatConfig.SPATIAL_VFX_RADIUS, {
				kind = "TelegraphCue",
				position = ctx.origin,
				duration = phase.duration,
				color = Color3.fromRGB(214, 168, 52),
			}, { ctx.player })
			return true, nil
		end,
		dash = function(phase, ctx)
			local char: Model? = ctx.char
			local hrp: BasePart? = ctx.hrp
			if not char or not hrp then return true, nil end
			local dist = math.min(phase.range or 22, 60)
			local dest = CombatLineOfEffect.raycastClampDest(char, hrp.Position, ctx.aimDir * dist)
			if deps.LoadoutExclusivityService and deps.LoadoutExclusivityService.isInCombat(ctx.session) and (CombatLineOfEffect.isPositionInSafeZone(dest) ~= CombatLineOfEffect.isPositionInSafeZone(hrp.Position)) then return false, nil end
			pcall(function() char:PivotTo(CFrame.new(dest, dest + ctx.aimDir)) end)
			ctx.origin = dest
			ctx.targetPos = dest
			return true, nil
		end,
		hitbox = function(phase, ctx)
			local rx: { SkillPhaseExecutor.ReactionResult } = {}
			local sweepRange = math.min(phase.range or 10, 18)
			local rad = phase.radius or 10
			if ExactHitboxSolvers and ctx.hrp then
				local startCf = CFrame.new(ctx.origin, ctx.origin + ctx.aimDir)
				local boxSize = Vector3.new(rad, 6.0, math.max(4.0, rad * 0.75))
				local exclude: { Instance } = if ctx.char then { ctx.char :: Instance } else {}
				ExactHitboxSolvers.solveSweptBox(startCf, boxSize, ctx.aimDir * sweepRange, exclude)
			end
			local center = ctx.origin + ctx.aimDir * (sweepRange * 0.5)
			applyAreaHit(center, rad, phase.dmgRatio or 1.0, phase.statusTag, nil, ctx, rx)
			return true, rx
		end,
		aoeBurst = function(phase, ctx)
			local rx: { SkillPhaseExecutor.ReactionResult } = {}
			local center = if (phase.range or 0) <= 2 then ctx.origin else ctx.targetPos
			applyAreaHit(center, phase.radius or 16, phase.dmgRatio or 1.0, phase.statusTag, "BURST!", ctx, rx)
			return true, rx
		end,
		projectile = function(phase, ctx)
			local rx: { SkillPhaseExecutor.ReactionResult } = {}
			local maxR = phase.range or 90
			local endPos = if ctx.char then CombatLineOfEffect.raycastClampDest(ctx.char :: Model, ctx.origin, ctx.aimDir * maxR) else (ctx.origin + ctx.aimDir * maxR)
			ctx.targetPos = endPos
			applyAreaHit(endPos, phase.radius or 10, phase.dmgRatio or 1.0, phase.statusTag, nil, ctx, rx)
			return true, rx
		end,
		beam = function(phase, ctx)
			local rx: { SkillPhaseExecutor.ReactionResult } = {}
			local beamOrigin: Vector3 = ctx.origin
			local maxR = phase.range or 56
			local rad = phase.radius or 12
			local endPos: Vector3
			if ExactHitboxSolvers then
				local exclude: { Instance } = if ctx.char then { ctx.char :: Instance } else {}
				local beamRes = ExactHitboxSolvers.castChainedSphereBeam(beamOrigin, ctx.aimDir, maxR, rad * 0.5, exclude, true)
				endPos = beamRes.endPosition
			else
				endPos = if ctx.char then CombatLineOfEffect.raycastClampDest(ctx.char :: Model, beamOrigin, ctx.aimDir * maxR) else (beamOrigin + ctx.aimDir * maxR)
			end
			local effRange = (endPos - beamOrigin).Magnitude
			local mid = beamOrigin + ctx.aimDir * (effRange * 0.5)
			ctx.targetPos = endPos
			applyAreaHit(mid, math.max(rad, effRange * 0.5 + rad * 0.5), phase.dmgRatio or 1.0, phase.statusTag, "BEAM!", ctx, rx)
			return true, rx
		end,
		cone = function(phase, ctx)
			local rx: { SkillPhaseExecutor.ReactionResult } = {}
			local origin: Vector3 = ctx.origin
			local range = phase.range or (if ExactHitboxSolvers then ExactHitboxSolvers.CONE_DEFAULT_RADIUS else 22.0)
			local halfDeg = (phase.angleDeg or 75) * 0.5
			local halfCos = math.cos(math.rad(halfDeg))
			local aim: Vector3 = ctx.aimDir
			local eai = deps.EnemyAIServer
			local now = os.clock()
			local function inCone(pos: Vector3): boolean
				if ExactHitboxSolvers then return ExactHitboxSolvers.isPointInFrontalCone(origin, aim, pos, range, halfDeg) end
				local d = pos - origin
				return d.Magnitude <= 2.2 or (d.Magnitude > 0.05 and d.Magnitude <= range and d.Unit:Dot(aim) >= halfCos)
			end
			if eai then
				for _, enemy in ipairs(CombatLineOfEffect.findEnemiesInRadius(eai, origin, range + 2.5)) do
					if enemy.root and inCone(enemy.root.Position) then
						local ignore: { Instance } = {}
						if ctx.char then table.insert(ignore, ctx.char) end
						if enemy.model then table.insert(ignore, enemy.model) end
						if CombatLineOfEffect.hasLineOfEffect(origin, enemy.root.Position, ignore) then
							local bonusMult = 1.0
							if phase.statusTag then
								local r = SkillPhaseExecutor.applyStatusTag(enemy.model, phase.statusTag, now)
								if r then
									bonusMult += r.bonusDmgMult
									table.insert(rx, r)
									applyReactionSideEffects(nil, r, enemy.root.Position, ctx.player)
								end
							end
							eai.damageEnemy(enemy, ctx.player, ctx.pveDmg * (phase.dmgRatio or 0.8) * bonusMult, ctx.masteryKey, ctx.isCrit, "CLEAVE!")
							ctx.landed = true
						end
					end
				end
			end
			local applyPvp: ((...any) -> any)? = (deps.applyPvpDamage or (deps.CombatService and deps.CombatService.applyPvpDamage)) :: any
			if applyPvp then
				for _, pvpTarget in ipairs(CombatLineOfEffect.findPvpTargetsInRadius(ctx.player, origin, range + 2.5, nil, nil)) do
					local tChar = pvpTarget.Character
					local tHrp = tChar and tChar:FindFirstChild("HumanoidRootPart") :: BasePart?
					if tHrp and inCone(tHrp.Position) then
						local ignore: { Instance } = {}
						if ctx.char then table.insert(ignore, ctx.char) end
						if tChar then table.insert(ignore, tChar) end
						if CombatLineOfEffect.hasLineOfEffect(origin, tHrp.Position, ignore) then
							local bonusMult = 1.0
							local extraPosture = 0
							if phase.statusTag then
								local r = SkillPhaseExecutor.applyStatusTag(pvpTarget.UserId, phase.statusTag, now)
								if r then
									bonusMult += r.bonusDmgMult
									extraPosture = r.postureTax
									table.insert(rx, r)
									applyReactionSideEffects(pvpTarget, r, tHrp.Position, ctx.player)
								end
							end
							if
								applyPvp(
									ctx.player,
									pvpTarget,
									(ctx.pvpDmg or 15) * (phase.dmgRatio or 0.8) * bonusMult,
									ctx.masteryKey or "melee:combat",
									ctx.isCrit == true,
									ctx.isGuardBreak == true,
									"CLEAVE!",
									false,
									false,
									(ctx.postureChip or 18) + extraPosture
								)
							then
								ctx.landed = true
							end
						end
					end
				end
			end
			return true, rx
		end,
		tether = function(phase, ctx)
			local rx: { SkillPhaseExecutor.ReactionResult } = {}
			local range = phase.range or 28
			local eai = deps.EnemyAIServer
			if eai then
				for _, enemy in ipairs(CombatLineOfEffect.findEnemiesInRadius(eai, ctx.origin, range)) do
					if enemy.root and not enemy.isBoss and CombatLineOfEffect.hasLineOfEffect(ctx.origin, enemy.root.Position, { ctx.char, enemy.model }) then
						local pullGoal = ctx.origin + ctx.aimDir * 6.5
						pcall(function() enemy.model:PivotTo(CFrame.new(pullGoal)) end)
						eai.damageEnemy(enemy, ctx.player, ctx.pveDmg * (phase.dmgRatio or 0.35), ctx.masteryKey, false, "TETHER!")
						ctx.landed = true
					end
				end
			end
			return true, rx
		end,
		trap = function(phase, ctx)
			trapSeq += 1
			local trapId = "trap_" .. tostring(trapSeq)
			local center: Vector3 = ctx.targetPos
			local rad = phase.radius or 18
			local dur = math.clamp(phase.duration or 3.5, 1.0, 6.0)
			activeTraps[trapId] = {
				id = trapId,
				owner = ctx.player,
				center = center,
				radius = rad,
				expiresAt = os.clock() + dur,
				statusTag = phase.statusTag,
				dmgPve = ctx.pveDmg * (phase.dmgRatio or 0.65),
				dmgPvp = ctx.pvpDmg * (phase.dmgRatio or 0.65),
				masteryKey = ctx.masteryKey,
			}
			local rx: { SkillPhaseExecutor.ReactionResult } = {}
			applyAreaHit(center, rad, phase.dmgRatio or 0.65, phase.statusTag, "ZONE!", ctx, rx)
			return true, rx
		end,
		buff = function(phase, ctx)
			if deps.addBuff and phase.buffStat then pcall(deps.addBuff, ctx.player, phase.buffStat, math.max(0.25, phase.duration)) end
			return true, nil
		end,
		debuff = function(phase, ctx)
			local eai = deps.EnemyAIServer
			if eai then
				for _, enemy in ipairs(CombatLineOfEffect.findEnemiesInRadius(eai, ctx.targetPos, phase.radius or 12)) do
					if enemy.humanoid and not enemy.isBoss and enemy.humanoid.WalkSpeed > 8 then
						local orig = enemy.humanoid.WalkSpeed
						enemy.humanoid.WalkSpeed = orig * 0.70
						task.delay(1.2, function()
							if enemy.humanoid and enemy.humanoid.Parent then enemy.humanoid.WalkSpeed = orig end
						end)
					end
				end
			end
			return true, nil
		end,
		heal = function(phase, ctx)
			local hum = ctx.char and ctx.char:FindFirstChildOfClass("Humanoid")
			if hum and hum.Health > 0 then
				local pct = math.clamp(phase.healPct or 0.12, 0.01, 0.45)
				hum.Health = math.min(hum.MaxHealth, hum.Health + hum.MaxHealth * pct)
			end
			return true, nil
		end,
		knockback = function(phase, ctx)
			local eai = deps.EnemyAIServer
			if eai then
				for _, enemy in ipairs(CombatLineOfEffect.findEnemiesInRadius(eai, ctx.targetPos, phase.range or 18)) do
					CombatLineOfEffect.applyDeckSafeKnockdown(enemy.root, enemy.humanoid, ctx.origin, phase.impulse or 42, 0.22)
				end
			end
			return true, nil
		end,
		detonate = function(phase, ctx)
			local rx: { SkillPhaseExecutor.ReactionResult } = {}
			applyAreaHit(ctx.targetPos, phase.radius or 14, phase.dmgRatio or 0.35, phase.statusTag, "DETONATE!", ctx, rx)
			return true, rx
		end,
		annularRing = function(phase, ctx)
			local rx: { SkillPhaseExecutor.ReactionResult } = {}
			local center: Vector3 = ctx.targetPos or ctx.origin
			local innerR = phase.innerRadius or 4.0
			local outerR = phase.radius or 22.0
			local height = phase.height or (if ExactHitboxSolvers then ExactHitboxSolvers.RING_DEFAULT_HEIGHT else 3.2)
			local ratio = phase.dmgRatio or 0.50
			local eai = deps.EnemyAIServer
			local now = os.clock()
			local function inRing(pos: Vector3): boolean
				if ExactHitboxSolvers then return ExactHitboxSolvers.isPointInAnnularRing(center, pos, innerR, outerR, height) end
				local dy = pos.Y - center.Y
				if dy < -0.5 or dy > height then return false end
				local dx, dz = pos.X - center.X, pos.Z - center.Z
				local rSq = dx * dx + dz * dz
				return rSq >= innerR * innerR and rSq <= outerR * outerR
			end
			if eai then
				for _, enemy in ipairs(CombatLineOfEffect.findEnemiesInRadius(eai, center, outerR + 2.0)) do
					if enemy.root and inRing(enemy.root.Position) then
						local ignore: { Instance } = {}
						if ctx.char then table.insert(ignore, ctx.char) end
						if enemy.model then table.insert(ignore, enemy.model) end
						if CombatLineOfEffect.hasLineOfEffect(center, enemy.root.Position, ignore) then
							local bonusMult = 1.0
							if phase.statusTag then
								local r = SkillPhaseExecutor.applyStatusTag(enemy.model, phase.statusTag, now)
								if r then
									bonusMult += r.bonusDmgMult
									table.insert(rx, r)
									applyReactionSideEffects(nil, r, enemy.root.Position, ctx.player)
								end
							end
							eai.damageEnemy(enemy, ctx.player, (ctx.pveDmg or 20) * ratio * bonusMult, ctx.masteryKey or "melee:combat", ctx.isCrit == true, "RING!", false, ctx.isGuardBreak == true)
							ctx.landed = true
						end
					end
				end
			end
			local applyPvp: ((...any) -> any)? = (deps.applyPvpDamage or (deps.CombatService and deps.CombatService.applyPvpDamage)) :: any
			if applyPvp then
				for _, pvpTarget in ipairs(CombatLineOfEffect.findPvpTargetsInRadius(ctx.player, center, outerR + 2.0, nil, nil)) do
					local tChar = pvpTarget.Character
					local tHrp = tChar and tChar:FindFirstChild("HumanoidRootPart") :: BasePart?
					if tHrp and inRing(tHrp.Position) then
						local ignore: { Instance } = {}
						if ctx.char then table.insert(ignore, ctx.char) end
						if tChar then table.insert(ignore, tChar) end
						if CombatLineOfEffect.hasLineOfEffect(center, tHrp.Position, ignore) then
							local bonusMult = 1.0
							local extraPosture = 0
							if phase.statusTag then
								local r = SkillPhaseExecutor.applyStatusTag(pvpTarget.UserId, phase.statusTag, now)
								if r then
									bonusMult += r.bonusDmgMult
									extraPosture = r.postureTax
									table.insert(rx, r)
									applyReactionSideEffects(pvpTarget, r, tHrp.Position, ctx.player)
								end
							end
							if
								applyPvp(
									ctx.player,
									pvpTarget,
									(ctx.pvpDmg or 15) * ratio * bonusMult,
									ctx.masteryKey or "melee:combat",
									ctx.isCrit == true,
									ctx.isGuardBreak == true,
									"RING!",
									false,
									false,
									(ctx.postureChip or 18) + extraPosture
								)
							then
								ctx.landed = true
							end
						end
					end
				end
			end
			return true, rx
		end,
		channel = function(phase, ctx)
			local rx: { SkillPhaseExecutor.ReactionResult } = {}
			local holdSec = if type(ctx.holdSec) == "number" then ctx.holdSec else (phase.holdSec or phase.duration)
			local holdMult = CombatDamagePipeline.computeGaussianHoldMult(holdSec)
			ctx.gaussianHoldMult = holdMult
			local ticks = math.clamp(math.floor(phase.tickCount or 1), 1, 12)
			if (phase.dmgRatio or 0) > 0 then
				local baseRatio = (phase.dmgRatio or 0.20) * holdMult / ticks
				local center: Vector3 = ctx.targetPos or ctx.origin
				local rad = phase.radius or 14
				for k = 1, ticks do
					local decay = CombatDamagePipeline.computeBombardmentDecayMult(k)
					applyAreaHit(center, rad, baseRatio * decay, phase.statusTag, "CHANNEL!", ctx, rx)
				end
			end
			return true, rx
		end,
	}
end

local PHASE_HANDLERS = buildHandlers()

function SkillPhaseSpatialDispatch.executeMove(player: Player, category: SkillPhaseExecutor.MoveCategory, itemId: string, key: string, baseCtx: { [string]: any }): SkillPhaseExecutor.ExecutionResult
	local plan = SkillPhaseExecutor.getPlanForMove(category, itemId, key)
	if not plan then return {
		ok = false,
		uid = string.lower(category) .. ":" .. itemId .. ":" .. string.upper(key),
		executedCount = 0,
		cancelled = false,
		reactions = {},
		errors = { "Missing SkillPhasePlan" },
	} end
	local ctx = baseCtx
	ctx.player = player
	ctx.char = ctx.char or player.Character
	ctx.hrp = ctx.hrp or (ctx.char and ctx.char:FindFirstChild("HumanoidRootPart") :: BasePart?)
	return SkillPhaseExecutor.executePlan(plan, ctx, PHASE_HANDLERS)
end

return SkillPhaseSpatialDispatch
