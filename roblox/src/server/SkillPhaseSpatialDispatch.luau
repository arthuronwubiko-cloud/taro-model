--!strict
-- Server-Authoritative Spatial Dispatch for SkillPhaseExecutor (14 Base + 16 Mechanical P01-P16 Primitives, 936/936 Moves)
-- Bridges pure SkillPhaseExecutor plans into live Roblox spatial hit checks (ExactHitboxSolvers),
-- dual-height CombatLineOfEffect wall raycasts, CombatDamagePipeline PvP caps,
-- StatusTagLedger reactions (Shatter, Ignition, Foresight-Drain, Posture-Tax),
-- and active trap/domain/puddle/anchor/portal/decoy lifecycle cleanup.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CombatConfig = require(Shared:WaitForChild("CombatConfig"))
local SkillPhaseExecutor = require(Shared:WaitForChild("SkillPhaseExecutor"))

local CombatLineOfEffect = require(script.Parent:WaitForChild("CombatLineOfEffect"))

-- Optional ExactHitboxSolvers bridge (always present on server; graceful fallback in minimal headless harnesses)
local ExactHitboxSolvers: any = nil
do
	local parentFolder = script.Parent
	local combatFolder = if parentFolder then parentFolder:FindFirstChild("Combat") else nil
	local solverMod = if combatFolder then combatFolder:FindFirstChild("ExactHitboxSolvers") else nil
	if solverMod and solverMod:IsA("ModuleScript") then
		local ok, loaded = pcall(require, solverMod)
		if ok then ExactHitboxSolvers = loaded end
	end
end

export type PvPDamageFn = (
	attacker: Player,
	target: Player,
	dmg: number,
	masteryKey: string,
	isCrit: boolean,
	isGuardBreak: boolean,
	label: string?,
	auraCheck: boolean?,
	isPowerBomb: boolean?,
	postureChip: number?,
	isDot: boolean?
) -> boolean

export type DispatchDeps = {
	EnemyAIServer: any?,
	PlayerDataService: any?,
	CombatService: any?,
	LoadoutExclusivityService: any?,
	SeaDangerService: any?,
	SocialCodexService: any?,
	MeleeDepthService: any?,
	SynchronizedCutsceneService: any?,
	applyPvpDamage: PvPDamageFn?,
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
	kind: string?,
}

type TemporalAnchor = { position: Vector3, health: number, expiresAt: number }
type PortalPair = { entryPos: Vector3, exitPos: Vector3, expiresAt: number }
type DecoyRecord = { position: Vector3, expiresAt: number, statusTag: SkillPhaseExecutor.StatusTag? }
type SynergyMark = { slotKey: string, expiresAt: number }

local SkillPhaseSpatialDispatch = {}

local initialized = false
local deps: DispatchDeps = {}
local activeTraps: { [string]: ActiveTrap } = {}
local puddleNetworks: { [number]: { { position: Vector3, expiresAt: number } } } = {}
local scrapStages: { [number]: { stacks: number, expiresAt: number } } = {}
local temporalAnchors: { [number]: TemporalAnchor } = {}
local activePortals: { [number]: PortalPair } = {}
local crossEquipMarks: { [number]: SynergyMark } = {}
local decoyRecords: { [number]: DecoyRecord } = {}
local ashRebirthIcd: { [number]: number } = {}
local ashRebirthReadyByUser: { [number]: number } = {}
local trapSeq = 0

local MAX_PUDDLES_PER_PLAYER = 3
local MAX_SCRAP_STAGES = 5
local ASH_REBIRTH_ICD_SEC = 45.0
local ASH_REBIRTH_WINDOW_SEC = 12.0
local LETHAL_CUTSCENE_HP_RATIO = 0.18

function SkillPhaseSpatialDispatch.init(serviceDeps: DispatchDeps?): any
	initialized = true
	if serviceDeps then
		if serviceDeps.EnemyAIServer ~= nil then deps.EnemyAIServer = serviceDeps.EnemyAIServer end
		if serviceDeps.PlayerDataService ~= nil then deps.PlayerDataService = serviceDeps.PlayerDataService end
		if serviceDeps.CombatService ~= nil then deps.CombatService = serviceDeps.CombatService end
		if serviceDeps.LoadoutExclusivityService ~= nil then deps.LoadoutExclusivityService = serviceDeps.LoadoutExclusivityService end
		if serviceDeps.SeaDangerService ~= nil then deps.SeaDangerService = serviceDeps.SeaDangerService end
		if serviceDeps.SocialCodexService ~= nil then deps.SocialCodexService = serviceDeps.SocialCodexService end
		if serviceDeps.MeleeDepthService ~= nil then deps.MeleeDepthService = serviceDeps.MeleeDepthService end
		if serviceDeps.SynchronizedCutsceneService ~= nil then deps.SynchronizedCutsceneService = serviceDeps.SynchronizedCutsceneService end
		if serviceDeps.applyPvpDamage ~= nil then deps.applyPvpDamage = serviceDeps.applyPvpDamage end
		if serviceDeps.fireFeedback ~= nil then deps.fireFeedback = serviceDeps.fireFeedback end
		if serviceDeps.addBuff ~= nil then deps.addBuff = serviceDeps.addBuff end
	end
	SkillPhaseExecutor.ensureAllPlansBuilt()
	return SkillPhaseSpatialDispatch
end

function SkillPhaseSpatialDispatch.isInitialized(): boolean return initialized end

function SkillPhaseSpatialDispatch.getCoverageReport(): SkillPhaseExecutor.CoverageReport return SkillPhaseExecutor.getCoverageReport() end

function SkillPhaseSpatialDispatch.getDiversityReport(): SkillPhaseExecutor.DiversityReport return SkillPhaseExecutor.getDiversityReport() end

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

function SkillPhaseSpatialDispatch.getMechanicalStateSnapshot(userId: number): {
	puddleCount: number,
	scrapStages: number,
	hasTemporalAnchor: boolean,
	hasPortalPair: boolean,
	hasDecoy: boolean,
}
	local now = os.clock()
	local puddles = puddleNetworks[userId]
	local pCount = 0
	if puddles then
		for _, node in ipairs(puddles) do
			if now < node.expiresAt then
				pCount += 1
			end
		end
	end
	local scrap = scrapStages[userId]
	local anchor = temporalAnchors[userId]
	local portal = activePortals[userId]
	local decoy = decoyRecords[userId]
	return {
		puddleCount = pCount,
		scrapStages = if scrap and now < scrap.expiresAt then scrap.stacks else 0,
		hasTemporalAnchor = anchor ~= nil and now < anchor.expiresAt,
		hasPortalPair = portal ~= nil and now < portal.expiresAt,
		hasDecoy = decoy ~= nil and now < decoy.expiresAt,
	}
end

function SkillPhaseSpatialDispatch.cleanupPlayer(userId: number)
	for id, trap in pairs(activeTraps) do
		if trap.owner and trap.owner.UserId == userId then activeTraps[id] = nil end
	end
	puddleNetworks[userId] = nil
	scrapStages[userId] = nil
	temporalAnchors[userId] = nil
	activePortals[userId] = nil
	crossEquipMarks[userId] = nil
	decoyRecords[userId] = nil
	ashRebirthIcd[userId] = nil
	ashRebirthReadyByUser[userId] = nil
	SkillPhaseExecutor.clearTargetTags(userId)
end

local function emitFx(pos: Vector3, radius: number, payload: { [string]: any }, alwaysInclude: { Player }?)
	local fireFb = deps.fireFeedback
	if fireFb then
		pcall(fireFb, pos, radius, payload, alwaysInclude)
	elseif deps.EnemyAIServer and type(deps.EnemyAIServer.fireCombatFeedbackNearby) == "function" then
		pcall(deps.EnemyAIServer.fireCombatFeedbackNearby, pos, radius, payload, alwaysInclude)
	end
end

function SkillPhaseSpatialDispatch.consumeAshRebirth(playerOrUserId: Player | number, hum: Humanoid?): boolean
	local uid: number = if type(playerOrUserId) == "number" then playerOrUserId else (playerOrUserId :: Player).UserId
	local expiresAt = ashRebirthReadyByUser[uid]
	if not expiresAt or os.clock() >= expiresAt then
		ashRebirthReadyByUser[uid] = nil
		return false
	end
	ashRebirthReadyByUser[uid] = nil
	if hum and hum.MaxHealth > 0 then hum.Health = math.max(1, math.floor(hum.MaxHealth * 0.25 + 0.5)) end
	return true
end

function SkillPhaseSpatialDispatch.tryTriggerPortalBlink(player: Player, currentPos: Vector3?): (boolean, Vector3?)
	local uid = player.UserId
	local portal = activePortals[uid]
	local now = os.clock()
	if not portal or now >= portal.expiresAt then
		activePortals[uid] = nil
		return false, nil
	end
	local char = player.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	local originPos = currentPos or (if hrp then hrp.Position else nil)
	if not originPos then return false, nil end
	local distEntry = (originPos - portal.entryPos).Magnitude
	local distExit = (originPos - portal.exitPos).Magnitude
	local dest: Vector3? = nil
	if distEntry <= 16.0 and distEntry <= distExit then
		dest = portal.exitPos
	elseif distExit <= 16.0 then
		dest = portal.entryPos
	end
	if not dest then return false, nil end
	if CombatLineOfEffect.isPositionInSafeZone(dest) ~= CombatLineOfEffect.isPositionInSafeZone(originPos) then return false, nil end
	activePortals[uid] = nil
	if char then pcall(function() char:PivotTo(CFrame.new(dest :: Vector3)) end) end
	emitFx(dest, CombatConfig.SPATIAL_VFX_RADIUS, { kind = "ImpactBurst", position = dest, color = Color3.fromRGB(142, 188, 214) }, { player })
	return true, dest
end

function SkillPhaseSpatialDispatch.tryRedirectToDecoy(target: Player, attacker: Player?, _incomingDmg: number?): (boolean, Vector3?)
	local uid = target.UserId
	local decoy = decoyRecords[uid]
	local now = os.clock()
	if not decoy or now >= decoy.expiresAt then
		decoyRecords[uid] = nil
		return false, nil
	end
	decoyRecords[uid] = nil
	if attacker and decoy.statusTag then
		local aHrp = attacker.Character and attacker.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not aHrp or (aHrp.Position - decoy.position).Magnitude <= 22.0 then SkillPhaseExecutor.applyStatusTag(attacker.UserId, decoy.statusTag, now) end
	end
	emitFx(decoy.position, CombatConfig.SPATIAL_VFX_RADIUS, {
		kind = "ImpactBurst",
		position = decoy.position,
		color = Color3.fromRGB(172, 194, 212),
	}, if attacker then { target, attacker } else { target })
	return true, decoy.position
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

local function resolvePvpApplier(): PvPDamageFn?
	if deps.applyPvpDamage then return deps.applyPvpDamage end
	if deps.CombatService and type(deps.CombatService.applyPvpDamage) == "function" then return deps.CombatService.applyPvpDamage :: PvPDamageFn end
	return nil
end

local function findPvpTargets(attacker: Player, center: Vector3, radius: number): { Player }
	if deps.CombatService and type(deps.CombatService.findPvpTargetsInRadius) == "function" then
		local ok, targets = pcall(deps.CombatService.findPvpTargetsInRadius, attacker, center, radius)
		if ok and type(targets) == "table" then return targets :: { Player } end
	end
	return CombatLineOfEffect.findPvpTargetsInRadius(attacker, center, radius, nil, nil, nil)
end

local function canHitPvpTarget(attacker: Player, target: Player): boolean
	if attacker == target then return false end
	if deps.CombatService and type(deps.CombatService.canPvpDamage) == "function" then
		local ok, allowed = pcall(deps.CombatService.canPvpDamage, attacker, target)
		if ok then return allowed == true end
	end
	return CombatLineOfEffect.canPvpDamage(attacker, target, nil, deps.SocialCodexService, nil)
end

local function resolveHitEnemy(enemy: any, loeOrigin: Vector3, pveDmg: number, statusTag: SkillPhaseExecutor.StatusTag?, label: string?, ctx: { [string]: any }, reactionsOut: { SkillPhaseExecutor.ReactionResult }, now: number): boolean
	local eai = deps.EnemyAIServer
	if not eai or not enemy or not enemy.alive or not enemy.root then return false end
	local char: Model? = ctx.char
	local ignore: { Instance } = {}
	if char then table.insert(ignore, char) end
	if enemy.model then table.insert(ignore, enemy.model) end
	if not CombatLineOfEffect.hasLineOfEffect(loeOrigin, enemy.root.Position, ignore) then return false end
	local bonusMult = 1.0
	local rxLabel = label
	if statusTag then
		local rx = SkillPhaseExecutor.applyStatusTag(enemy.model, statusTag, now)
		if rx then
			bonusMult += rx.bonusDmgMult
			rxLabel = string.upper(rx.reaction) .. "!"
			table.insert(reactionsOut, rx)
			applyReactionSideEffects(nil, rx, enemy.root.Position, ctx.player)
		end
	end
	if ctx.boundedScaleActive == true and enemy.humanoid and enemy.humanoid.MaxHealth > 0 then
		local missingRatio = 1.0 - math.clamp(enemy.humanoid.Health / enemy.humanoid.MaxHealth, 0, 1)
		bonusMult += math.clamp(missingRatio * 0.25, 0, 0.22)
	end
	eai.damageEnemy(enemy, ctx.player, pveDmg * bonusMult, ctx.masteryKey or "melee:combat", ctx.isCrit == true, rxLabel, false, ctx.isGuardBreak == true)
	ctx.landed = true
	return true
end

local function resolveHitPvpTarget(
	pvpTarget: Player,
	loeOrigin: Vector3,
	pvpDmg: number,
	statusTag: SkillPhaseExecutor.StatusTag?,
	label: string?,
	ctx: { [string]: any },
	reactionsOut: { SkillPhaseExecutor.ReactionResult },
	now: number,
	applyPvp: PvPDamageFn
): boolean
	local player: Player = ctx.player
	local char: Model? = ctx.char
	local tChar = pvpTarget.Character
	local tHrp = if tChar then tChar:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	local ignore: { Instance } = {}
	if char then table.insert(ignore, char) end
	if tChar then table.insert(ignore, tChar) end
	if tChar and tHrp and not CombatLineOfEffect.hasLineOfEffect(loeOrigin, tHrp.Position, ignore) then return false end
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
			applyReactionSideEffects(pvpTarget, rx, if tHrp then tHrp.Position else loeOrigin, player)
		end
	end
	local postureChip: number = ctx.postureChip or 18
	if applyPvp(player, pvpTarget, pvpDmg * bonusMult, ctx.masteryKey or "melee:combat", ctx.isCrit == true, ctx.isGuardBreak == true, rxLabel, false, false, postureChip + extraPosture) then
		ctx.landed = true
		ctx.lastHitPvpTarget = pvpTarget
		return true
	end
	return false
end

local function applyHitToMatchedModels(
	models: { Model }?,
	parts: { BasePart }?,
	loeOrigin: Vector3,
	ratio: number,
	statusTag: SkillPhaseExecutor.StatusTag?,
	label: string?,
	ctx: { [string]: any },
	reactionsOut: { SkillPhaseExecutor.ReactionResult }
): boolean
	local seen: { [Model]: boolean } = {}
	local ordered: { Model } = {}
	if type(models) == "table" then
		for _, mdl in ipairs(models) do
			if mdl and not seen[mdl] then
				seen[mdl] = true
				table.insert(ordered, mdl)
			end
		end
	end
	if type(parts) == "table" then
		for _, part in ipairs(parts) do
			if part then
				local mdl = part:FindFirstAncestorOfClass("Model")
				if mdl and not seen[mdl] and mdl:FindFirstChildOfClass("Humanoid") then
					seen[mdl] = true
					table.insert(ordered, mdl)
				end
			end
		end
	end
	local player: Player = ctx.player
	local mechMult = if type(ctx.mechDmgMult) == "number" then math.clamp(ctx.mechDmgMult, 0.5, 1.45) else 1.0
	local pveDmg = (ctx.pveDmg or 20) * ratio * mechMult
	local pvpDmg = (ctx.pvpDmg or 15) * ratio * mechMult
	local eai = deps.EnemyAIServer
	local applyPvp = resolvePvpApplier()
	local now = os.clock()
	local landed = false
	local getEnemyFromModel: ((Model) -> any)? = if eai and type(eai.getEnemyFromModel) == "function" then eai.getEnemyFromModel else nil
	for _, mdl in ipairs(ordered) do
		if mdl == ctx.char then continue end
		local enemy = if getEnemyFromModel then getEnemyFromModel(mdl) else nil
		if enemy then
			if resolveHitEnemy(enemy, loeOrigin, pveDmg, statusTag, label, ctx, reactionsOut, now) then landed = true end
		elseif applyPvp then
			local pvpTarget = Players:GetPlayerFromCharacter(mdl)
			if pvpTarget and canHitPvpTarget(player, pvpTarget) then
				if resolveHitPvpTarget(pvpTarget, loeOrigin, pvpDmg, statusTag, label, ctx, reactionsOut, now, applyPvp) then landed = true end
			end
		end
	end
	return landed
end

local function applyAreaHit(center: Vector3, radius: number, ratio: number, statusTag: SkillPhaseExecutor.StatusTag?, label: string?, ctx: { [string]: any }, reactionsOut: { SkillPhaseExecutor.ReactionResult }): boolean
	local player: Player = ctx.player
	local mechMult = if type(ctx.mechDmgMult) == "number" then math.clamp(ctx.mechDmgMult, 0.5, 1.45) else 1.0
	local pveDmg = (ctx.pveDmg or 20) * ratio * mechMult
	local pvpDmg = (ctx.pvpDmg or 15) * ratio * mechMult
	local isCrit: boolean = ctx.isCrit == true
	local isGuardBreak: boolean = ctx.isGuardBreak == true
	local eai = deps.EnemyAIServer
	local landed = false
	local now = os.clock()

	if eai then
		for _, enemy in ipairs(CombatLineOfEffect.findEnemiesInRadius(eai, center, radius)) do
			if resolveHitEnemy(enemy, center, pveDmg, statusTag, label, ctx, reactionsOut, now) then landed = true end
		end
	end

	local applyPvp = resolvePvpApplier()
	if applyPvp then
		for _, pvpTarget in ipairs(findPvpTargets(player, center, radius)) do
			if resolveHitPvpTarget(pvpTarget, center, pvpDmg, statusTag, label, ctx, reactionsOut, now, applyPvp) then landed = true end
		end
	end

	if deps.SeaDangerService and type(deps.SeaDangerService.damagePatrolsInRadius) == "function" then
		local okPatrol, hitPatrol = pcall(deps.SeaDangerService.damagePatrolsInRadius, center, radius, pveDmg, player)
		if okPatrol and hitPatrol then landed = true end
	end
	if deps.SocialCodexService and type(deps.SocialCodexService.damageDummyInRadius) == "function" then pcall(deps.SocialCodexService.damageDummyInRadius, player, center, radius, pveDmg, isCrit, isGuardBreak, label) end
	if landed then ctx.landed = true end
	return landed
end

local function applyAnnularRingFallback(
	center: Vector3,
	innerR: number,
	outerR: number,
	slabH: number,
	ratio: number,
	statusTag: SkillPhaseExecutor.StatusTag?,
	label: string?,
	ctx: { [string]: any },
	reactionsOut: { SkillPhaseExecutor.ReactionResult }
): boolean
	local mechMult = if type(ctx.mechDmgMult) == "number" then math.clamp(ctx.mechDmgMult, 0.5, 1.45) else 1.0
	local pveDmg = (ctx.pveDmg or 20) * ratio * mechMult
	local pvpDmg = (ctx.pvpDmg or 15) * ratio * mechMult
	local eai = deps.EnemyAIServer
	local applyPvp = resolvePvpApplier()
	local now = os.clock()
	local landed = false
	local ringFn: ((Vector3, Vector3, number, number, number?) -> boolean)? = if ExactHitboxSolvers and type(ExactHitboxSolvers.isPointInAnnularRing) == "function" then ExactHitboxSolvers.isPointInAnnularRing else nil
	local function inRing(pt: Vector3): boolean
		if ringFn then return ringFn(center, pt, innerR, outerR, slabH) end
		if math.abs(pt.Y - center.Y) > slabH * 0.5 then return false end
		local dXZ = math.sqrt((pt.X - center.X) ^ 2 + (pt.Z - center.Z) ^ 2)
		return dXZ >= innerR and dXZ <= outerR
	end
	if eai then
		for _, enemy in ipairs(CombatLineOfEffect.findEnemiesInRadius(eai, center, outerR)) do
			if enemy.root and inRing(enemy.root.Position) then
				if resolveHitEnemy(enemy, center, pveDmg, statusTag, label, ctx, reactionsOut, now) then landed = true end
			end
		end
	end
	if applyPvp then
		for _, pvpTarget in ipairs(findPvpTargets(ctx.player, center, outerR)) do
			local tHrp = pvpTarget.Character and pvpTarget.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if tHrp and inRing(tHrp.Position) then
				if resolveHitPvpTarget(pvpTarget, center, pvpDmg, statusTag, label, ctx, reactionsOut, now, applyPvp) then landed = true end
			end
		end
	end
	return landed
end

local function buildHandlers(): {
	[string]: (SkillPhaseExecutor.PhaseSpec, { [string]: any }) -> (boolean?, { SkillPhaseExecutor.ReactionResult }?),
}
	return {
		-- === 14 Base Spatial Primitives ===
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
			local range = math.min(phase.range or 10, 20)
			local center = ctx.origin + ctx.aimDir * range * 0.5
			local usedExact = false
			if ExactHitboxSolvers and ctx.char then
				local originCF = CFrame.lookAt(ctx.origin, ctx.origin + ctx.aimDir)
				local okBox, boxRes = pcall(ExactHitboxSolvers.querySweptBox, originCF, ExactHitboxSolvers.M1_SWEPT_BOX_SIZE, ctx.aimDir * range, { excludeInstances = { ctx.char } })
				if okBox and boxRes and ((boxRes.models and #boxRes.models > 0) or (boxRes.parts and #boxRes.parts > 0)) then
					usedExact = true
					applyHitToMatchedModels(boxRes.models, boxRes.parts, ctx.origin, phase.dmgRatio or 1.0, phase.statusTag, nil, ctx, rx)
				end
			end
			if not usedExact then applyAreaHit(center, phase.radius or 10, phase.dmgRatio or 1.0, phase.statusTag, nil, ctx, rx) end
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
			local char: Model? = ctx.char
			local endPos = if char then CombatLineOfEffect.raycastClampDest(char, ctx.origin, ctx.aimDir * maxR) else (ctx.origin + ctx.aimDir * maxR)
			ctx.targetPos = endPos
			applyAreaHit(endPos, phase.radius or 10, phase.dmgRatio or 1.0, phase.statusTag, nil, ctx, rx)
			return true, rx
		end,
		beam = function(phase, ctx)
			local rx: { SkillPhaseExecutor.ReactionResult } = {}
			local beamOrigin: Vector3 = ctx.origin
			local maxR = phase.range or 56
			local rad = phase.radius or 12
			local char: Model? = ctx.char
			local endPos: Vector3
			local usedExact = false
			if ExactHitboxSolvers then
				local queryParams = if char then { excludeInstances = { char }, pierce = true } else { pierce = true }
				local okBeam, beamRes = pcall(ExactHitboxSolvers.queryChainedBeam, beamOrigin, ctx.aimDir, maxR, rad * 0.5, queryParams)
				endPos = if okBeam and beamRes and beamRes.endPosition then beamRes.endPosition else (beamOrigin + ctx.aimDir * maxR)
				if okBeam and beamRes and ((beamRes.models and #beamRes.models > 0) or (beamRes.parts and #beamRes.parts > 0)) then
					usedExact = true
					applyHitToMatchedModels(beamRes.models, beamRes.parts, beamOrigin, phase.dmgRatio or 1.0, phase.statusTag, "BEAM!", ctx, rx)
				end
			else
				endPos = if char then CombatLineOfEffect.raycastClampDest(char, beamOrigin, ctx.aimDir * maxR) else (beamOrigin + ctx.aimDir * maxR)
			end
			ctx.targetPos = endPos
			if not usedExact then
				local clampedEnd = if char then CombatLineOfEffect.raycastClampDest(char, beamOrigin, endPos - beamOrigin) else endPos
				local effRange = (clampedEnd - beamOrigin).Magnitude
				local mid = beamOrigin + ctx.aimDir * (effRange * 0.5)
				ctx.targetPos = clampedEnd
				applyAreaHit(mid, math.max(rad, effRange * 0.5 + rad * 0.5), phase.dmgRatio or 1.0, phase.statusTag, "BEAM!", ctx, rx)
			end
			return true, rx
		end,
		cone = function(phase, ctx)
			local rx: { SkillPhaseExecutor.ReactionResult } = {}
			local origin: Vector3 = ctx.origin
			local range = phase.range or 22
			local halfDeg = (phase.angleDeg or 75) * 0.5
			local halfCos = math.cos(math.rad(halfDeg))
			local aim: Vector3 = ctx.aimDir
			local originCF = CFrame.lookAt(origin, origin + aim)
			local ratio = phase.dmgRatio or 0.8
			local mechMult = if type(ctx.mechDmgMult) == "number" then math.clamp(ctx.mechDmgMult, 0.5, 1.45) else 1.0
			local usedExact = false
			if ExactHitboxSolvers and ctx.char then
				local okCone, coneRes = pcall(ExactHitboxSolvers.queryFrontalCone, originCF, range, halfDeg, -3.5, 4.5, { excludeInstances = { ctx.char } })
				if okCone and coneRes and ((coneRes.models and #coneRes.models > 0) or (coneRes.parts and #coneRes.parts > 0)) then
					usedExact = true
					applyHitToMatchedModels(coneRes.models, coneRes.parts, origin, ratio, phase.statusTag, "CLEAVE!", ctx, rx)
				end
			end
			if not usedExact then
				local eai = deps.EnemyAIServer
				local applyPvp = resolvePvpApplier()
				local now = os.clock()
				local function inCone(pt: Vector3): boolean
					if ExactHitboxSolvers then return ExactHitboxSolvers.isPointInFrontalCone(originCF, pt, range, halfDeg, -3.5, 4.5) end
					local delta = pt - origin
					return delta.Magnitude <= 2.2 or (delta.Magnitude > 0.05 and delta.Unit:Dot(aim) >= halfCos)
				end
				if eai then
					for _, enemy in ipairs(CombatLineOfEffect.findEnemiesInRadius(eai, origin, range)) do
						if enemy.root and inCone(enemy.root.Position) then resolveHitEnemy(enemy, origin, (ctx.pveDmg or 20) * ratio * mechMult, phase.statusTag, "CLEAVE!", ctx, rx, now) end
					end
				end
				if applyPvp then
					for _, pvpTarget in ipairs(findPvpTargets(ctx.player, origin, range)) do
						local tHrp = pvpTarget.Character and pvpTarget.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
						if tHrp and inCone(tHrp.Position) then resolveHitPvpTarget(pvpTarget, origin, (ctx.pvpDmg or 15) * ratio * mechMult, phase.statusTag, "CLEAVE!", ctx, rx, now, applyPvp) end
					end
				end
			end
			return true, rx
		end,
		tether = function(phase, ctx)
			local rx: { SkillPhaseExecutor.ReactionResult } = {}
			local range = phase.range or 28
			local ratio = phase.dmgRatio or 0.35
			local mechMult = if type(ctx.mechDmgMult) == "number" then math.clamp(ctx.mechDmgMult, 0.5, 1.45) else 1.0
			local pullGoal = ctx.origin + ctx.aimDir * 6.5
			local eai = deps.EnemyAIServer
			local now = os.clock()
			if eai then
				for _, enemy in ipairs(CombatLineOfEffect.findEnemiesInRadius(eai, ctx.origin, range)) do
					local ignore: { Instance } = {}
					if ctx.char then table.insert(ignore, ctx.char) end
					if enemy.model then table.insert(ignore, enemy.model) end
					if enemy.root and not enemy.isBoss and CombatLineOfEffect.hasLineOfEffect(ctx.origin, enemy.root.Position, ignore) then
						pcall(function() enemy.model:PivotTo(CFrame.new(pullGoal)) end)
						resolveHitEnemy(enemy, ctx.origin, (ctx.pveDmg or 20) * ratio * mechMult, phase.statusTag, "TETHER!", ctx, rx, now)
					end
				end
			end
			local applyPvp = resolvePvpApplier()
			if applyPvp then
				for _, pvpTarget in ipairs(findPvpTargets(ctx.player, ctx.origin, range)) do
					local tChar = pvpTarget.Character
					local tHrp = if tChar then tChar:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
					if tChar and tHrp then
						local hitOk = resolveHitPvpTarget(pvpTarget, ctx.origin, (ctx.pvpDmg or 15) * ratio * mechMult, phase.statusTag, "TETHER!", ctx, rx, now, applyPvp)
						if hitOk and CombatLineOfEffect.isPositionInSafeZone(pullGoal) == CombatLineOfEffect.isPositionInSafeZone(tHrp.Position) then pcall(function() tChar:PivotTo(CFrame.new(pullGoal)) end) end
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
				kind = phase.mechPrimitive,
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
			local rad = phase.radius or 12
			local eai = deps.EnemyAIServer
			local now = os.clock()
			if eai then
				for _, enemy in ipairs(CombatLineOfEffect.findEnemiesInRadius(eai, ctx.targetPos, rad)) do
					local ignore: { Instance } = {}
					if ctx.char then table.insert(ignore, ctx.char) end
					if enemy.model then table.insert(ignore, enemy.model) end
					if enemy.root and enemy.humanoid and not enemy.isBoss and enemy.humanoid.WalkSpeed > 8 and CombatLineOfEffect.hasLineOfEffect(ctx.targetPos, enemy.root.Position, ignore) then
						local orig = enemy.humanoid.WalkSpeed
						enemy.humanoid.WalkSpeed = orig * 0.70
						task.delay(1.2, function()
							if enemy.humanoid and enemy.humanoid.Parent then enemy.humanoid.WalkSpeed = orig end
						end)
					end
				end
			end
			for _, pvpTarget in ipairs(findPvpTargets(ctx.player, ctx.targetPos, rad)) do
				local tChar = pvpTarget.Character
				local tHrp = if tChar then tChar:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
				local tHum = if tChar then tChar:FindFirstChildOfClass("Humanoid") else nil
				local ignore: { Instance } = {}
				if ctx.char then table.insert(ignore, ctx.char) end
				if tChar then table.insert(ignore, tChar) end
				if tHrp and tHum and CombatLineOfEffect.hasLineOfEffect(ctx.targetPos, tHrp.Position, ignore) then
					if phase.debuffStat == "posture" and deps.PlayerDataService and type(deps.PlayerDataService.getSession) == "function" then
						local okS, tSess = pcall(deps.PlayerDataService.getSession, pvpTarget)
						if okS and tSess then
							local tAny = tSess :: any
							tAny.posture = math.min(CombatConfig.HOLD_BLOCK_POSTURE_MAX, (tAny.posture or 0) + 14)
							tAny.lastPostureHitTime = now
						end
					end
					if tHum.WalkSpeed > 8 then
						local orig = tHum.WalkSpeed
						tHum.WalkSpeed = math.max(8, orig * 0.70)
						task.delay(1.2, function()
							if tHum and tHum.Parent then tHum.WalkSpeed = orig end
						end)
					end
					if phase.statusTag then SkillPhaseExecutor.applyStatusTag(pvpTarget.UserId, phase.statusTag, now) end
				end
			end
			return true, nil
		end,
		heal = function(phase, ctx)
			local char: Model? = ctx.char
			local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
			if hum and hum.Health > 0 then
				local pct = math.clamp(phase.healPct or 0.12, 0.01, 0.45)
				hum.Health = math.min(hum.MaxHealth, hum.Health + hum.MaxHealth * pct)
			end
			return true, nil
		end,
		knockback = function(phase, ctx)
			local rad = phase.range or 18
			local impulse = phase.impulse or 42
			local eai = deps.EnemyAIServer
			if eai then
				for _, enemy in ipairs(CombatLineOfEffect.findEnemiesInRadius(eai, ctx.targetPos, rad)) do
					local ignore: { Instance } = {}
					if ctx.char then table.insert(ignore, ctx.char) end
					if enemy.model then table.insert(ignore, enemy.model) end
					if enemy.root and CombatLineOfEffect.hasLineOfEffect(ctx.targetPos, enemy.root.Position, ignore) then CombatLineOfEffect.applyDeckSafeKnockdown(enemy.root, enemy.humanoid, ctx.origin, impulse, 0.22) end
				end
			end
			local now = os.clock()
			for _, pvpTarget in ipairs(findPvpTargets(ctx.player, ctx.targetPos, rad)) do
				local tChar = pvpTarget.Character
				local tHrp = if tChar then tChar:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
				local tHum = if tChar then tChar:FindFirstChildOfClass("Humanoid") else nil
				local ignore: { Instance } = {}
				if ctx.char then table.insert(ignore, ctx.char) end
				if tChar then table.insert(ignore, tChar) end
				if tHrp and tHum and CombatLineOfEffect.hasLineOfEffect(ctx.targetPos, tHrp.Position, ignore) then
					local blocked = false
					if deps.PlayerDataService and type(deps.PlayerDataService.getSession) == "function" then
						local okS, tSess = pcall(deps.PlayerDataService.getSession, pvpTarget)
						if okS and tSess and (now < (tSess.iframeUntil or 0) or (tSess :: any).inTrialCutscene == true) then blocked = true end
					end
					if not blocked then CombatLineOfEffect.applyDeckSafeKnockdown(tHrp, tHum, ctx.origin, impulse, 0.22) end
				end
			end
			return true, nil
		end,
		detonate = function(phase, ctx)
			local rx: { SkillPhaseExecutor.ReactionResult } = {}
			applyAreaHit(ctx.targetPos, phase.radius or 14, phase.dmgRatio or 0.35, phase.statusTag, "DETONATE!", ctx, rx)
			return true, rx
		end,

		-- === 16 Parameterized Mechanical Primitives (P01-P16) ===
		P01 = function(phase, ctx)
			-- P01 PersistentControlDomain: jumpable annular boundary check (H=3.2) + control aura pulse
			local rx: { SkillPhaseExecutor.ReactionResult } = {}
			if ExactHitboxSolvers then
				local outerR = phase.radius or 22
				local innerR = math.max(0, outerR - ExactHitboxSolvers.DEFAULT_RING_BAND_WIDTH)
				local slabH = ExactHitboxSolvers.DEFAULT_RING_SLAB_HEIGHT
				local okP01, p01Res = pcall(ExactHitboxSolvers.queryAnnularRing, ctx.targetPos, innerR, outerR, slabH, if ctx.char then { excludeInstances = { ctx.char } } else nil)
				if okP01 and p01Res and ((p01Res.models and #p01Res.models > 0) or (p01Res.parts and #p01Res.parts > 0)) then
					applyHitToMatchedModels(p01Res.models, p01Res.parts, ctx.targetPos, (phase.dmgRatio or 0.45) * 0.35, phase.statusTag, "RING!", ctx, rx)
				else
					applyAnnularRingFallback(ctx.targetPos, innerR, outerR, slabH, (phase.dmgRatio or 0.45) * 0.35, phase.statusTag, "RING!", ctx, rx)
				end
			end
			return true, rx
		end,
		P02 = function(_phase, ctx)
			-- P02 PuddleNetworkAmbush: links up to 3 ground nodes per player
			local uid = ctx.player.UserId
			local now = os.clock()
			local nodes = puddleNetworks[uid]
			if not nodes then
				nodes = {}
				puddleNetworks[uid] = nodes
			end
			table.insert(nodes, { position = ctx.targetPos, expiresAt = now + 8.0 })
			while #nodes > MAX_PUDDLES_PER_PLAYER do
				table.remove(nodes, 1)
			end
			ctx.mechDmgMult = 1.0 + math.min(0.18, (#nodes - 1) * 0.09)
			return true, nil
		end,
		P03 = function(_phase, ctx)
			-- P03 ScrapStageAccumulator: accumulates 1..5 bounded stages (+6%/stage, max +30%)
			local uid = ctx.player.UserId
			local now = os.clock()
			local st = scrapStages[uid]
			local nextStacks = if st and now < st.expiresAt then math.min(MAX_SCRAP_STAGES, st.stacks + 1) else 1
			scrapStages[uid] = { stacks = nextStacks, expiresAt = now + 10.0 }
			ctx.mechDmgMult = 1.0 + nextStacks * 0.06
			return true, nil
		end,
		P04 = function(_phase, ctx)
			-- P04 TemporalAnchorRewind: records anchor or rewinds safely within <= 120 st
			local uid = ctx.player.UserId
			local now = os.clock()
			local char: Model? = ctx.char
			local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
			local existing = temporalAnchors[uid]
			if existing and now < existing.expiresAt and char and (existing.position - ctx.origin).Magnitude <= 120 then
				if CombatLineOfEffect.isPositionInSafeZone(existing.position) == CombatLineOfEffect.isPositionInSafeZone(ctx.origin) then
					pcall(function() char:PivotTo(CFrame.new(existing.position)) end)
					ctx.origin = existing.position
					if hum and hum.Health > 0 then hum.Health = math.min(hum.MaxHealth, math.max(hum.Health, existing.health * 0.85)) end
				end
				temporalAnchors[uid] = nil
			else
				temporalAnchors[uid] = {
					position = ctx.origin,
					health = if hum then hum.Health else 100,
					expiresAt = now + 4.0,
				}
			end
			return true, nil
		end,
		P05 = function(_phase, ctx)
			-- P05 TwoWaySpatialPortal: blinks through live portal pair on recast, otherwise deploys linked entry/exit portals
			local blinked, dest = SkillPhaseSpatialDispatch.tryTriggerPortalBlink(ctx.player, ctx.origin)
			if blinked and dest then
				ctx.origin = dest
				ctx.targetPos = dest
				return true, nil
			end
			local uid = ctx.player.UserId
			activePortals[uid] = {
				entryPos = ctx.origin,
				exitPos = ctx.targetPos,
				expiresAt = os.clock() + 8.0,
			}
			return true, nil
		end,
		P06 = function(_phase, ctx)
			-- P06 CrossEquipSynergyHook: rewards cross-slot chaining within 3.5s (+12% bounded)
			local uid = ctx.player.UserId
			local now = os.clock()
			local slotKey = tostring(ctx.masteryKey or "slot")
			local prev = crossEquipMarks[uid]
			if prev and now < prev.expiresAt and prev.slotKey ~= slotKey then ctx.mechDmgMult = 1.12 end
			crossEquipMarks[uid] = { slotKey = slotKey, expiresAt = now + 3.5 }
			return true, nil
		end,
		P07 = function(phase, ctx)
			-- P07 MobileChannelBeam: chained <=1,000-st Spherecast beam safely piercing >1,024 st
			local rx: { SkillPhaseExecutor.ReactionResult } = {}
			if ExactHitboxSolvers then
				local len = math.max(phase.range or 96, 64)
				local rad = math.max(2.0, (phase.radius or 12) * 0.35)
				local okP07, p07Res = pcall(ExactHitboxSolvers.queryChainedBeam, ctx.origin, ctx.aimDir, len, rad, if ctx.char then { excludeInstances = { ctx.char }, pierce = true } else { pierce = true })
				if okP07 and type(p07Res) == "table" then
					if p07Res.endPosition then ctx.targetPos = p07Res.endPosition end
					local mList = p07Res.models :: { Model }?
					local pList = p07Res.parts :: { BasePart }?
					if (type(mList) == "table" and #mList > 0) or (type(pList) == "table" and #pList > 0) then applyHitToMatchedModels(mList, pList, ctx.origin, (phase.dmgRatio or 0.5) * 0.35, phase.statusTag, "CHANNEL!", ctx, rx) end
				end
			end
			return true, rx
		end,
		P08 = function(phase, ctx)
			-- P08 DiveMomentumFlight: converts altitude drop into jumpable annular shockwave (H=3.2)
			local rx: { SkillPhaseExecutor.ReactionResult } = {}
			local dy = math.max(0, (ctx.origin.Y - ctx.targetPos.Y))
			ctx.mechDmgMult = 1.0 + math.clamp(dy / 160.0, 0, 0.22)
			if ExactHitboxSolvers then
				local rad = phase.radius or 16
				local innerR = math.max(0, rad - ExactHitboxSolvers.DEFAULT_RING_BAND_WIDTH)
				local slabH = ExactHitboxSolvers.DEFAULT_RING_SLAB_HEIGHT
				local okP08, p08Res = pcall(ExactHitboxSolvers.queryAnnularRing, ctx.targetPos, innerR, rad, slabH, if ctx.char then { excludeInstances = { ctx.char } } else nil)
				if okP08 and p08Res and ((p08Res.models and #p08Res.models > 0) or (p08Res.parts and #p08Res.parts > 0)) then
					applyHitToMatchedModels(p08Res.models, p08Res.parts, ctx.targetPos, (phase.dmgRatio or 0.55) * 0.35, phase.statusTag, "SHOCKWAVE!", ctx, rx)
				else
					applyAnnularRingFallback(ctx.targetPos, innerR, rad, slabH, (phase.dmgRatio or 0.55) * 0.35, phase.statusTag, "SHOCKWAVE!", ctx, rx)
				end
			end
			return true, rx
		end,
		P09 = function(phase, ctx)
			-- P09 CursorGuidedSeverLine: swept box along cursor aim ray
			local rx: { SkillPhaseExecutor.ReactionResult } = {}
			if ExactHitboxSolvers then
				local originCF = CFrame.lookAt(ctx.origin, ctx.origin + ctx.aimDir)
				local okP09, p09Res = pcall(ExactHitboxSolvers.querySweptBox, originCF, Vector3.new(4.5, 5.5, 4.5), ctx.aimDir * (phase.range or 24), if ctx.char then { excludeInstances = { ctx.char } } else nil)
				if okP09 and p09Res and ((p09Res.models and #p09Res.models > 0) or (p09Res.parts and #p09Res.parts > 0)) then
					applyHitToMatchedModels(p09Res.models, p09Res.parts, ctx.origin, (phase.dmgRatio or 0.5) * 0.3, phase.statusTag, "SEVER!", ctx, rx)
				end
			end
			return true, rx
		end,
		P10 = function(phase, ctx)
			-- P10 AimExtendLunge: Rush Grab swept box (8.5x6.0x4.5)
			local rx: { SkillPhaseExecutor.ReactionResult } = {}
			if ExactHitboxSolvers then
				local originCF = CFrame.lookAt(ctx.origin, ctx.origin + ctx.aimDir)
				local okP10, p10Res = pcall(ExactHitboxSolvers.querySweptBox, originCF, ExactHitboxSolvers.RUSH_GRAB_BOX_SIZE, ctx.aimDir * math.min(phase.range or 28, 36), if ctx.char then { excludeInstances = { ctx.char } } else nil)
				if okP10 and p10Res and ((p10Res.models and #p10Res.models > 0) or (p10Res.parts and #p10Res.parts > 0)) then
					applyHitToMatchedModels(p10Res.models, p10Res.parts, ctx.origin, (phase.dmgRatio or 0.5) * 0.3, phase.statusTag, "LUNGE!", ctx, rx)
					if ctx.lastHitPvpTarget then ctx.grabTarget = ctx.lastHitPvpTarget end
				end
			end
			return true, rx
		end,
		P11 = function(phase, ctx)
			-- P11 DirectionalCounterRiposte: frontal cone intercept (R=22, 37.5 deg)
			local rx: { SkillPhaseExecutor.ReactionResult } = {}
			if ExactHitboxSolvers then
				local originCF = CFrame.lookAt(ctx.origin, ctx.origin + ctx.aimDir)
				local okP11, p11Res = pcall(ExactHitboxSolvers.queryFrontalCone, originCF, phase.range or 22.0, 37.5, -3.5, 4.5, if ctx.char then { excludeInstances = { ctx.char } } else nil)
				if okP11 and p11Res and ((p11Res.models and #p11Res.models > 0) or (p11Res.parts and #p11Res.parts > 0)) then
					applyHitToMatchedModels(p11Res.models, p11Res.parts, ctx.origin, (phase.dmgRatio or 0.5) * 0.3, phase.statusTag, "RIPOSTE!", ctx, rx)
				end
			end
			return true, rx
		end,
		P12 = function(phase, ctx)
			-- P12 MistDecoyClone: plants short-lived decoy anchor consumed by tryRedirectToDecoy
			local uid = ctx.player.UserId
			decoyRecords[uid] = {
				position = ctx.origin,
				expiresAt = os.clock() + 3.0,
				statusTag = phase.statusTag,
			}
			return true, nil
		end,
		P13 = function(_phase, ctx)
			-- P13 AshShieldRebirthHook: grants bounded ash shield and registers 45s ICD rebirth window consumed by consumeAshRebirth
			local uid = ctx.player.UserId
			local now = os.clock()
			if deps.addBuff then pcall(deps.addBuff, ctx.player, "ash_shield", 4.0) end
			local lastRebirth = ashRebirthIcd[uid] or 0
			if (now - lastRebirth) >= ASH_REBIRTH_ICD_SEC then
				ctx.ashRebirthReady = true
				ashRebirthReadyByUser[uid] = now + ASH_REBIRTH_WINDOW_SEC
				ashRebirthIcd[uid] = now
			end
			return true, nil
		end,
		P14 = function(phase, ctx)
			-- P14 RicochetTetherPull: chains pull across up to 3 nearby non-boss PvE & PvP targets with wall LoE checks
			local rx: { SkillPhaseExecutor.ReactionResult } = {}
			local rad = math.min(phase.range or 26, 30)
			local mechMult = if type(ctx.mechDmgMult) == "number" then math.clamp(ctx.mechDmgMult, 0.5, 1.45) else 1.0
			local ratio = (phase.dmgRatio or 0.30) * 0.45
			local pulled = 0
			local now = os.clock()
			local eai = deps.EnemyAIServer
			if eai then
				for _, enemy in ipairs(CombatLineOfEffect.findEnemiesInRadius(eai, ctx.targetPos, rad)) do
					if pulled >= 3 then break end
					local ignore: { Instance } = {}
					if ctx.char then table.insert(ignore, ctx.char) end
					if enemy.model then table.insert(ignore, enemy.model) end
					if enemy.root and not enemy.isBoss and CombatLineOfEffect.hasLineOfEffect(ctx.targetPos, enemy.root.Position, ignore) then
						pulled += 1
						pcall(function() enemy.model:PivotTo(CFrame.new(ctx.origin + ctx.aimDir * (5.5 + pulled * 1.5))) end)
						resolveHitEnemy(enemy, ctx.targetPos, (ctx.pveDmg or 20) * ratio * mechMult, phase.statusTag, "RICOCHET!", ctx, rx, now)
					end
				end
			end
			local applyPvp = resolvePvpApplier()
			if applyPvp and pulled < 3 then
				for _, pvpTarget in ipairs(findPvpTargets(ctx.player, ctx.targetPos, rad)) do
					if pulled >= 3 then break end
					local tChar = pvpTarget.Character
					local tHrp = if tChar then tChar:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
					if tChar and tHrp then
						local pullDest = ctx.origin + ctx.aimDir * (5.5 + (pulled + 1) * 1.5)
						local hitOk = resolveHitPvpTarget(pvpTarget, ctx.targetPos, (ctx.pvpDmg or 15) * ratio * mechMult, phase.statusTag, "RICOCHET!", ctx, rx, now, applyPvp)
						if hitOk then
							pulled += 1
							if CombatLineOfEffect.isPositionInSafeZone(pullDest) == CombatLineOfEffect.isPositionInSafeZone(tHrp.Position) then pcall(function() tChar:PivotTo(CFrame.new(pullDest)) end) end
						end
					end
				end
			end
			return true, rx
		end,
		P15 = function(_phase, ctx)
			-- P15 BoundedTargetScaleBonus: activates <= +22% missing-HP bounded scaling on next hit
			ctx.boundedScaleActive = true
			return true, nil
		end,
		P16 = function(phase, ctx)
			-- P16 StrongClashAndLethalCutscene: registers heavy clash & triggers SynchronizedCutsceneService grab/lethal cutscene
			if deps.MeleeDepthService and type(deps.MeleeDepthService.recordHeavyAttack) == "function" then pcall(deps.MeleeDepthService.recordHeavyAttack, ctx.player.UserId, "Heavy", nil, ctx.origin) end
			local threshold = if type(ctx.lethalCutsceneThreshold) == "number" then ctx.lethalCutsceneThreshold else LETHAL_CUTSCENE_HP_RATIO
			ctx.lethalCutsceneThreshold = threshold
			local cutSvc = deps.SynchronizedCutsceneService
			if cutSvc and type(cutSvc.startGrabCutscene) == "function" then
				local reach = math.min(phase.range or 20, 20)
				local victim: Player? = ctx.grabTarget or ctx.lastHitPvpTarget
				if not victim then
					for _, cand in ipairs(findPvpTargets(ctx.player, ctx.targetPos or ctx.origin, reach)) do
						local cHum = cand.Character and cand.Character:FindFirstChildOfClass("Humanoid")
						if cHum and cHum.Health > 0 and cHum.MaxHealth > 0 and ((cHum.Health / cHum.MaxHealth) <= threshold or ctx.isGrabTrigger == true) then
							victim = cand
							break
						end
					end
				end
				if victim then
					local vHum = victim.Character and victim.Character:FindFirstChildOfClass("Humanoid")
					local vRatio = if vHum and vHum.MaxHealth > 0 then (vHum.Health / vHum.MaxHealth) else 1.0
					if vRatio <= threshold or ctx.isGrabTrigger == true or ctx.grabTarget == victim then
						local okCs, started, csId = pcall(cutSvc.startGrabCutscene, ctx.player, victim, {
							skillUid = ctx.skillUid,
							effectiveCd = ctx.effectiveCd or 0,
							maxReachStuds = reach,
						})
						if okCs and started then
							ctx.cutsceneId = csId
							ctx.landed = true
						end
					end
				end
			end
			return true, nil
		end,
	}
end

local PHASE_HANDLERS = buildHandlers()

function SkillPhaseSpatialDispatch.dispatchMechanicalPrimitive(mechId: SkillPhaseExecutor.MechanicalPrimitiveId, phase: SkillPhaseExecutor.PhaseSpec, ctx: { [string]: any }): (boolean?, { SkillPhaseExecutor.ReactionResult }?)
	local fn = PHASE_HANDLERS[mechId]
	if not fn then return true, nil end
	return fn(phase, ctx)
end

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
