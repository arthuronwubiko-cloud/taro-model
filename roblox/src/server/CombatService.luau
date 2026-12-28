--!strict
-- Combat Service (Extracted from Main.server.luau)
-- Owns: Safe-Zone/PvP gates, applyPvpDamage, Foresight, Parry, Posture, Knockback,
-- Equipment stat sync, additive/split scaling, CombatAction (M1/Guns/Skills),
-- feature combat bursts (Conqueror/FlashStep/BeastForm/RaceActive), and 0.25s combat tick.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CombatConfig = require(Shared:WaitForChild("CombatConfig"))
local CombatStyleRegistry = require(Shared:WaitForChild("CombatStyleRegistry"))
local Islands = require(Shared:WaitForChild("Islands"))
local MasteryConfig = require(Shared:WaitForChild("MasteryConfig"))
local StatConfig = require(Shared:WaitForChild("StatConfig"))
local AccessoriesAndPassives = require(Shared:WaitForChild("AccessoriesAndPassives"))
local EquipmentStatAggregator = require(Shared:WaitForChild("EquipmentStatAggregator"))
local WeaponsCatalog = require(Shared:WaitForChild("WeaponsCatalog"))
local HarborGrappleConfig = require(Shared:WaitForChild("HarborGrappleConfig"))
local Herbs = Shared:WaitForChild("Herbs")
local SpiritHerbTypes = require(Herbs:WaitForChild("SpiritHerbTypes"))
local SpiritHerbRegistry = require(Herbs:WaitForChild("SpiritHerbRegistry"))
local PathwaysFolder = Shared:WaitForChild("Pathways")
local PathwayRegistry = require(PathwaysFolder:WaitForChild("PathwayRegistry"))
local PathwaySanctumConfig = require(Shared:WaitForChild("PathwaySanctumConfig"))
local RaceRegistry = require(Shared:WaitForChild("RaceRegistry"))
local CooldownConfig = require(Shared:WaitForChild("CooldownConfig"))
local CooldownCalculator = require(Shared:WaitForChild("CooldownCalculator"))
local DevArsenalConfig = require(Shared:WaitForChild("DevArsenalConfig"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local RemoteSanitizer = require(Shared:WaitForChild("RemoteSanitizer"))
local MoveAwakeningConfig = require(Shared:WaitForChild("MoveAwakeningConfig"))

export type CombatDeps = {
	PlayerDataService: any, EnemyAIServer: any, AbilityCooldownService: any, PresenceSuppressionService: any,
	PhenomenaClockService: any, DeveloperArsenalService: any, LoadoutExclusivityService: any, AdminRBACService: any,
	TitleService: any, BeastRigBuilder: any, AllyService: any?, SeaDangerService: any?, LagCompService: any?,
	SocialCodexService: any?, WorldBuilder: any?, SparringAndPresetsService: any?, MeleeDepthService: any?,
}

export type MeleeHook = (event: string, attacker: Player, ctx: { [string]: any }) -> ()
export type SetPieceHook = (event: string, actor: Player, ctx: { [string]: any }) -> ()

local CombatService = {}

local deps: CombatDeps
local initialized = false
local meleeHooks: { MeleeHook } = {}
local setPieceHooks: { SetPieceHook } = {}
local vfxPulseRemote: any = nil
local cachedSparringSvc: any = nil
local cachedMeleeDepthSvc: any = nil

local function getSparringService(): any
	if deps and deps.SparringAndPresetsService then return deps.SparringAndPresetsService end
	if cachedSparringSvc then return cachedSparringSvc end
	local mod = script and script.Parent and script.Parent:FindFirstChild("SparringAndPresetsService")
	if mod then
		local ok, loaded = pcall(require, mod)
		if ok then cachedSparringSvc = loaded end
	end
	return cachedSparringSvc
end

local function getMeleeDepthService(): any
	if deps and deps.MeleeDepthService then return deps.MeleeDepthService end
	if cachedMeleeDepthSvc then return cachedMeleeDepthSvc end
	local mod = script and script.Parent and script.Parent:FindFirstChild("MeleeDepthService")
	if mod then
		local ok, loaded = pcall(require, mod)
		if ok then cachedMeleeDepthSvc = loaded end
	end
	return cachedMeleeDepthSvc
end

local function fireHooks(list: { (string, Player, { [string]: any }) -> () }, event: string, player: Player, ctx: { [string]: any })
	for _, fn in ipairs(list) do
		pcall(fn, event, player, ctx)
	end
end

-- Compact 16B binary VFX pulse broadcast over VfxPulseUnreliable (fallback no-op if buffer unavailable)
local VFX_KIND_CODE: { [string]: number } = {
	MeleeSwing = 1, ParryStance = 2, ParryFlash = 3, DodgeFlash = 4,
	ImpactBurst = 5, PathwaySkill = 6, BufferedStun = 7, GunShot = 8,
}

local function emitVfxPulseUnreliable(kind: string, pos: Vector3, radius: number, color: Color3?)
	local remote = vfxPulseRemote
	if not remote then return end
	local code = VFX_KIND_CODE[kind] or 0
	if code == 0 then return end
	local ok, buf = pcall(function()
		local b = buffer.create(16)
		buffer.writeu8(b, 0, code)
		local r = if color then math.min(217, math.floor(color.R * 255 + 0.5)) else 200
		local g = if color then math.min(217, math.floor(color.G * 255 + 0.5)) else 200
		local bl = if color then math.min(217, math.floor(color.B * 255 + 0.5)) else 200
		buffer.writeu8(b, 1, r); buffer.writeu8(b, 2, g); buffer.writeu8(b, 3, bl)
		buffer.writef32(b, 4, pos.X); buffer.writef32(b, 8, pos.Y); buffer.writef32(b, 12, pos.Z)
		return b
	end)
	if not ok or not buf then return end
	local cullSq = (radius * radius)
	for _, plr in ipairs(Players:GetPlayers()) do
		local hrp = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if hrp then
			local d = hrp.Position - pos
			if (d.X * d.X + d.Y * d.Y + d.Z * d.Z) <= cullSq then
				pcall(function() remote:FireClient(plr, buf) end)
			end
		end
	end
end

local function fireFeedback(pos: Vector3, radius: number, payload: { [string]: any }, alwaysInclude: { Player }?)
	deps.EnemyAIServer.fireCombatFeedbackNearby(pos, radius, payload, alwaysInclude or {})
	local kind = payload.kind
	if typeof(kind) == "string" and VFX_KIND_CODE[kind] ~= nil then
		emitVfxPulseUnreliable(kind, pos, radius, payload.color)
	end
end

function CombatService.registerMeleeHook(hook: MeleeHook)
	table.insert(meleeHooks, hook)
end

function CombatService.registerSetPieceHook(hook: SetPieceHook)
	table.insert(setPieceHooks, hook)
end

function CombatService.notifyPlayerDamaged(target: Player, amount: number, source: any?)
	local hum = target.Character and target.Character:FindFirstChildOfClass("Humanoid")
	local curHp = if hum then hum.Health else nil
	local maxHp = if hum then hum.MaxHealth else nil
	fireHooks(setPieceHooks, "Damaged", target, {
		source = source,
		amount = amount,
		hp = curHp,
		maxHp = maxHp,
		isLethal = curHp ~= nil and curHp <= 0,
	})
end

function CombatService.isNearPosition(player: Player, targetPos: Vector3, maxRadius: number): boolean
	local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp then return false end
	return (hrp.Position - targetPos).Magnitude <= maxRadius
end

function CombatService.isNearIslandArea(player: Player, islandIndex: number): boolean
	local isl = Islands.getByIndex(islandIndex)
	return isl ~= nil and CombatService.isNearPosition(player, isl.center, isl.radius + 50)
end

function CombatService.isPositionInSafeZone(pos: Vector3): boolean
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

function CombatService.isPlayerInSafeZone(target: Player): boolean
	local hrp = target.Character and target.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	return hrp ~= nil and CombatService.isPositionInSafeZone(hrp.Position)
end

function CombatService.canPvpDamage(attacker: Player, target: Player): boolean
	if attacker == target then return false end
	local spar = getSparringService()
	if spar then
		if type(spar.areSparringOpponents) == "function" and spar.areSparringOpponents(attacker.UserId, target.UserId) == true then
			return true
		end
		if type(spar.isThirdPartyBlocked) == "function" and spar.isThirdPartyBlocked(attacker.UserId, target.UserId) == true then
			return false
		end
	end
	if CombatService.isPlayerInSafeZone(attacker) or CombatService.isPlayerInSafeZone(target) then return false end
	local sc = deps.SocialCodexService
	if sc and type(sc.hasMercyShield) == "function" then
		if sc.hasMercyShield(target) then return false end
		if sc.hasMercyShield(attacker) and type(sc.clearMercyShield) == "function" then
			sc.clearMercyShield(attacker, "PvP Mercy Shield broken because you attacked another player!")
		end
	end
	if deps.AllyService and type(deps.AllyService.canDamage) == "function" then
		local ok, allowed = pcall(deps.AllyService.canDamage, attacker, target)
		if ok then return allowed == true end
	end
	return true
end

function CombatService.findEnemiesInRadius(origin: Vector3, radius: number): { any }
	local hits: { any } = {}
	for _, child in ipairs(deps.EnemyAIServer.getEnemiesFolder():GetChildren()) do
		if child:IsA("Model") then
			local e = deps.EnemyAIServer.getEnemyFromModel(child)
			if e and e.alive and (e.root.Position - origin).Magnitude <= radius then
				table.insert(hits, e)
			end
		end
	end
	return hits
end

function CombatService.findPvpTargetsInRadius(attacker: Player, origin: Vector3, radius: number): { Player }
	local targets: { Player } = {}
	local spar = getSparringService()
	local attackerSparring = spar ~= nil and type(spar.isInSparringMatch) == "function" and spar.isInSparringMatch(attacker.UserId) == true
	if not attackerSparring and (CombatService.isPlayerInSafeZone(attacker) or CombatService.isPositionInSafeZone(origin)) then return targets end
	for _, other in ipairs(Players:GetPlayers()) do
		if other ~= attacker and other.Parent == Players then
			local oChar = other.Character
			local oHum = oChar and oChar:FindFirstChildOfClass("Humanoid")
			local oHrp = oChar and oChar:FindFirstChild("HumanoidRootPart") :: BasePart?
			if oHum and oHum.Health > 0 and oHrp then
				local inRange = if deps.LagCompService and type(deps.LagCompService.validateHitSphere) == "function"
					then deps.LagCompService.validateHitSphere(attacker, other, origin, radius)
					else ((oHrp.Position - origin).Magnitude <= radius)
				if inRange and CombatService.canPvpDamage(attacker, other) then
					table.insert(targets, other)
				end
			end
		end
	end
	return targets
end

function CombatService.setPlayerFlying(player: Player, session: any, flying: boolean, speed: number?)
	local sAny = session :: any
	sAny.isFlying = flying
	player:SetAttribute("IsFlying", flying)
	player:SetAttribute("BaseFlightSpeed", if flying then math.max(0, speed or 0) else 0)
end

function CombatService.getPassiveMods(session: any): { critBonus: number, cdMult: number, lifestealPct: number, dmgBonus: number, drBonus: number, swimBonus: number, energyBonus: number }
	local out = { critBonus = 0, cdMult = 1, lifestealPct = 0, dmgBonus = 0, drBonus = 0, swimBonus = 0, energyBonus = 0 }
	local pid = (session.profile :: any).activePassiveId
	local def = if typeof(pid) == "string" then (AccessoriesAndPassives.getPassive(pid) :: any) else nil
	if def then
		for _, k in ipairs({ "critBonus", "cdMult", "lifestealPct", "dmgBonus", "drBonus", "swimBonus", "energyBonus" }) do
			local oa = out :: any; if typeof(def[k]) == "number" then oa[k] = def[k] end
		end
	end
	return out
end

function CombatService.getFury(session: any): number
	if typeof(session.furyMeter) ~= "number" then session.furyMeter = 50 end
	return session.furyMeter
end

function CombatService.addFury(player: Player, session: any, amount: number)
	local nextVal = math.clamp(CombatService.getFury(session) + amount, 0, 100)
	session.furyMeter = nextVal
	player:SetAttribute("FuryMeter", math.floor(nextVal + 0.5))
end

local function getPlayerPathwayId(target: Player): string?
	local s = deps.PlayerDataService.getSession(target)
	return if s then s.profile.activePathwayId else nil
end

local function getDuoResonanceState(player: Player): any
	if deps.AllyService and type(deps.AllyService.computeDuoResonance) == "function" then
		local ok, r = pcall(deps.AllyService.computeDuoResonance, player, getPlayerPathwayId)
		if ok and typeof(r) == "table" then return r end
	end
	return { active = false, selfActive = false, selfBonus = 0, radiatedStacks = 0, radiatedBonus = 0, totalBonus = 0 }
end

local function getSuppressionCdPenalty(player: Player): number
	if deps.AbilityCooldownService.isDeveloperExempt(player) then return 0 end
	local okSup, supState = pcall(deps.PresenceSuppressionService.evaluateForPlayer, player, deps.PlayerDataService.getAllSessions())
	if okSup and supState and supState.active then
		return tonumber(supState.cooldownPenalty) or 0
	end
	return 0
end

function CombatService.syncSwimBonusAttr(player: Player, session: any)
	local p = session.profile :: any
	local raceDef = RaceRegistry.get(p.raceId or p.lineageId)
	local pMods = CombatService.getPassiveMods(session)
	player:SetAttribute("SwimBonus", (raceDef.swimBonus or 0) + pMods.swimBonus)
end

function CombatService.applyKnockback(enemy: any, origin: Vector3, speed: number)
	if not enemy or not enemy.root or enemy.isBoss or enemy.root.Anchored then return end
	local delta = enemy.root.Position - origin
	local flat = Vector3.new(delta.X, 0, delta.Z)
	if flat.Magnitude < 0.05 then return end
	local att = Instance.new("Attachment")
	att.Parent = enemy.root
	local lv = Instance.new("LinearVelocity")
	lv.Attachment0 = att
	lv.MaxForce = 45000
	lv.VectorVelocity = flat.Unit * speed + Vector3.new(0, 12, 0)
	lv.Parent = enemy.root
	task.delay(0.18, function()
		if lv and lv.Parent then lv:Destroy() end
		if att and att.Parent then att:Destroy() end
	end)
end

function CombatService.applyExtraEquipmentStats(player: Player, session: any)
	local derived = StatConfig.computeDerived(session.profile.stats)
	local p = session.profile :: any
	local sAny = session :: any
	local raceDef = RaceRegistry.get(p.raceId or p.lineageId)
	local isNight = deps.PhenomenaClockService.getSnapshot().isNight
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	local lowHp = hum ~= nil and (hum.Health / math.max(1, hum.MaxHealth)) <= 0.45
	local agg = EquipmentStatAggregator.recalculate(p, { lowHp = lowHp, isNight = isNight })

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
	local sprintMult = if session.sprinting and not sAny.blocking then CombatConfig.SPRINT_SPEED_MULT else 1.0
	local nightBonus = if (raceDef.nightSpeedBonus or 0) > 0 and isNight then raceDef.nightSpeedBonus else 0
	local equipSpdMult = math.max(0.65, 1.0 + agg.speedDelta)
	local supMult = math.max(0.72, 1.0 - (sAny.suppressionSpeedPenalty or 0) * agg.suppressionResistMult)
	local desiredWalk = CombatConfig.BASE_WALK_SPEED * derived.dashVelocityMult * (raceDef.speedMult + nightBonus) * equipSpdMult * swiftMult * sprintMult * blockMult * supMult
	if math.abs(hum.WalkSpeed - desiredWalk) > 0.25 then
		hum.WalkSpeed = desiredWalk
	end
end

function CombatService.computeAdditiveDamageMult(player: Player, session: any, hum: Humanoid, derived: StatConfig.DerivedCombatStats, isHerbOrPathway: boolean, slot: number): (number, number)
	local p = session.profile :: any
	local hpRatio = hum.Health / math.max(1, hum.MaxHealth)
	local agg = EquipmentStatAggregator.recalculate(p, { lowHp = hpRatio <= 0.45 })
	local auraBonus = if session.auraActive
		then (CombatConfig.AURA_BASE_DAMAGE_BONUS + session.profile.auraStage * CombatConfig.AURA_STAGE_BONUS + derived.auraCoatingBonus * 0.5)
		else 0
	local hasDual = PathwayRegistry.hasDualTagResonance(session.profile.activePathwayId, session.profile.activeHerbId)
	local activeF = if session.profile.activeHerbId and not DevArsenalConfig.isDeveloperFruit(session.profile.activeHerbId)
		then SpiritHerbRegistry.get(session.profile.activeHerbId) else nil
	local fruitFam = if activeF then RaceRegistry.getHerbAffinityFamily(activeF) else nil
	local pathFam = if session.profile.activePathwayId and not DevArsenalConfig.isDeveloperPathway(session.profile.activePathwayId)
		then PathwaySanctumConfig.getFamilyForPathway(session.profile.activePathwayId) else nil
	local triTag = RaceRegistry.computeTriTagResonance(p.raceId or p.lineageId, fruitFam, pathFam, hasDual)
	local triTagBonus = if isHerbOrPathway then triTag.bonus else 0
	local selfDuo = if isHerbOrPathway then getDuoResonanceState(player).totalBonus else 0
	local seqBonus = 0
	if session.profile.activePathwayId then
		local rawSeqBonus = PathwayRegistry.getRankPassiveMult(session.profile.pathwayRank or 9) - 1.0
		seqBonus = if slot == 4 then (rawSeqBonus + (derived.pathwayM1Potency - 1.0) * 0.35) else (rawSeqBonus * 0.45)
	end
	local equipDmgBonus = agg.dmgDelta
	if slot == 1 then equipDmgBonus += agg.meleeDmg
	elseif slot == 2 then equipDmgBonus += agg.herbDmg
	elseif slot == 3 then
		local wpn = WeaponsCatalog.getWeapon(p.equippedWeapon)
		equipDmgBonus += agg.weaponDmg + (if p.equippedWeapon == HarborGrappleConfig.id then agg.grappleDmg elseif wpn.category == "Gun" then agg.gunDmg else agg.swordDmg)
	elseif slot == 4 then equipDmgBonus += agg.pathwayDmg end
	local pMods = CombatService.getPassiveMods(session)
	-- P1 invariant: last_stand strictly gated on HP <= 20%
	local passiveBonus = if p.activePassiveId == "last_stand" and hpRatio > 0.20 then 0 else pMods.dmgBonus
	local raceDef = RaceRegistry.get(p.raceId or p.lineageId)
	local raceTierExtra = 0
	if raceDef.id == "mortal_vanguard" then
		local tier = p.lineageTier or 1
		raceTierExtra = if tier >= 3 then (0.20 * (1 - hpRatio)) elseif tier == 2 then 0.05 else 0
	end
	local rawBaseBonus = math.max(0, auraBonus + triTagBonus + selfDuo + seqBonus + equipDmgBonus + passiveBonus + raceTierExtra)
	return 1.0 + math.min(CombatConfig.ADDITIVE_BONUS_CAP, rawBaseBonus), rawBaseBonus
end

function CombatService.computeSplitDamageMults(player: Player, session: any, hum: Humanoid, derived: StatConfig.DerivedCombatStats, isHerbOrPathway: boolean, slot: number, masteryKey: string, moveKey: string, temperWeaponId: string?): (number, number, number)
	local _, rawBaseBonus = CombatService.computeAdditiveDamageMult(player, session, hum, derived, isHerbOrPathway, slot)
	local mastery = (session.profile.masteryArchive and session.profile.masteryArchive[masteryKey]) or 1
	local profPct = (session.profile.moveProficiency and session.profile.moveProficiency[masteryKey .. ":" .. moveKey]) or 0
	local temperLv = if temperWeaponId and session.profile.weaponTemperLevel then (session.profile.weaponTemperLevel[temperWeaponId] or 0) else 0
	local split = MasteryConfig.computeSplitScalingBonus(mastery, profPct, temperLv)
	local pveBonus = MasteryConfig.resolveAdditiveBonus(rawBaseBonus, split.totalSplitBonus, false, CombatConfig.ADDITIVE_BONUS_CAP)
	local pvpBonus = MasteryConfig.resolveAdditiveBonus(rawBaseBonus, split.totalSplitBonus, true, CombatConfig.ADDITIVE_BONUS_CAP)
	return 1.0 + pveBonus, 1.0 + pvpBonus, split.proficiencyCdMult
end

function CombatService.applyPvpDamage(attacker: Player, target: Player, rawDamage: number, _masteryKey: string, isCrit: boolean, isGuardBreak: boolean, label: string?, auraRatioCheck: boolean?, isPowerBomb: boolean?, postureChip: number?): boolean
	if not CombatService.canPvpDamage(attacker, target) then return false end
	local pds, cdSvc, eai = deps.PlayerDataService, deps.AbilityCooldownService, deps.EnemyAIServer
	local aSession, tSession = pds.getSession(attacker), pds.getSession(target)
	local aHum = attacker.Character and attacker.Character:FindFirstChildOfClass("Humanoid")
	local tHum = target.Character and target.Character:FindFirstChildOfClass("Humanoid")
	local tHrp = target.Character and target.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not aSession or not tSession or not tHum or tHum.Health <= 0 or not tHrp then return false end

	local now = os.clock()
	local spar = getSparringService()
	local isSpar = spar ~= nil and type(spar.areSparringOpponents) == "function" and spar.areSparringOpponents(attacker.UserId, target.UserId) == true
	local function applySparSafeDamage(hum: Humanoid, amt: number, winner: Player, loser: Player): boolean
		if isSpar and amt >= hum.Health then
			hum:TakeDamage(math.max(0, hum.Health - 1))
			if spar and type(spar.finishMatchForKnockout) == "function" then
				pcall(spar.finishMatchForKnockout, winner.UserId, loser.UserId)
			end
			return true
		end
		hum:TakeDamage(amt)
		if isSpar and hum.Health <= 0 and spar and type(spar.finishMatchForKnockout) == "function" then
			pcall(spar.finishMatchForKnockout, winner.UserId, loser.UserId)
			return true
		end
		return false
	end
	local tAny = tSession :: any
	local tLowHp = (tHum.Health / math.max(1, tHum.MaxHealth)) <= 0.45
	local aAgg = EquipmentStatAggregator.recalculate(aSession.profile, nil)
	local tAgg = EquipmentStatAggregator.recalculate(tSession.profile, { lowHp = tLowHp })
	local tMaxDodges = CombatConfig.INSTINCT_MAX_DODGES + tAgg.bonusInstinctDodges
	local pvpDmg = math.max(1, math.floor(rawDamage * 0.38 * math.max(0.5, 1.0 + aAgg.pvpDmgDelta) + 0.5))

	-- 1. CounterShield reflect
	if now < (tAny.counterShieldUntil or 0) then
		tAny.counterShieldUntil = 0
		if aHum and aHum.Health > 0 then applySparSafeDamage(aHum, math.max(1, math.floor(pvpDmg * 0.55 + 0.5)), target, attacker) end
		aSession.stunUntil = math.max(aSession.stunUntil or 0, now + 0.9)
		fireFeedback(tHrp.Position, CombatConfig.SPATIAL_VFX_RADIUS, { kind = "ParryFlash", position = tHrp.Position }, { attacker, target })
		pds.notify(target, "COUNTER SHIELD REFLECT!", Color3.fromRGB(112, 214, 217))
		pds.notify(attacker, "Attack reflected by Counter Shield!", Color3.fromRGB(217, 118, 118))
		return false
	end

	local activeFruit = if tSession.profile.activeHerbId then SpiritHerbRegistry.get(tSession.profile.activeHerbId) else nil
	local inForesightGrace = typeof(tAny.foresightToggledOnAt) == "number" and (now - tAny.foresightToggledOnAt) <= (CombatConfig.FORESIGHT_TRICK_GRACE_SEC or 0.18)
	local inParryWhiff = now < (tAny.parryWhiffUntil or 0)

	-- 2. Elemental Reflex Bar
	if activeFruit and activeFruit.family == "Elemental" and not aSession.auraActive and tSession.profile.level >= aSession.profile.level and (tAny.elementalBar or 0) >= 1 and now >= (tSession.stunUntil or 0) then
		tAny.elementalBar = math.max(0, (tAny.elementalBar or 1) - 1)
		tAny.elementalLastChipTime = now
		fireFeedback(tHrp.Position, CombatConfig.SPATIAL_VFX_RADIUS, { kind = "DodgeFlash", position = tHrp.Position }, { attacker, target })
		pds.notify(target, string.format("ELEMENTAL REFLEX! (%d left)", tAny.elementalBar), activeFruit.color)
		return false
	end

	-- 3. Dodge i-Frames
	if now < (tSession.iframeUntil or 0) then
		fireFeedback(tHrp.Position, CombatConfig.SPATIAL_VFX_RADIUS, { kind = "DodgeFlash", position = tHrp.Position }, { attacker, target })
		return false
	end

	-- 4. Foresight Instinct (requires dodges > 0; FORESIGHT_TRICK_GRACE_SEC cannot bypass 0 charges)
	if (tSession.foresightActive or inForesightGrace) and tSession.foresightDodges > 0 then
		if isGuardBreak then
			tSession.foresightActive = false
			tSession.foresightDodges = 0
			tAny.foresightLockedUntil = now + 4.0
			target:SetAttribute("InstinctActive", false)
			pds.notify(target, "INSTINCT BROKEN! (Locked 4s)", Color3.fromRGB(217, 78, 86))
		else
			tSession.foresightDodges = math.max(0, tSession.foresightDodges - 1)
			tAny.lastForesightDodgeTime = now
			pds.notify(target, string.format("INSTINCT DODGE! (%d/%d left)", tSession.foresightDodges, tMaxDodges), Color3.fromRGB(128, 204, 217))
			pds.syncClient(target)
			return false
		end
	end

	-- 5. Critical Parry (R)
	if not isGuardBreak and not inParryWhiff and now <= (tSession.parryUntil or 0) then
		tSession.parryUntil = 0
		tAny.parryWhiffUntil = 0
		local pEnd = cdSvc.commitPostUse(target, "Footwork_Parry", CombatConfig.PARRY_RESET_COOLDOWN_SEC)
		tSession.parryCooldownUntil = if pEnd > 0 then (now + CombatConfig.PARRY_RESET_COOLDOWN_SEC) else 0
		tSession.profile.parriesLanded = (tSession.profile.parriesLanded or 0) + 1
		if aHum and aHum.Health > 0 then applySparSafeDamage(aHum, math.max(1, math.floor(pvpDmg * CombatConfig.PARRY_REFLECT_RATIO + 0.5)), target, attacker) end
		aSession.stunUntil = math.max(aSession.stunUntil or 0, now + CombatConfig.PARRY_STAGGER_SEC * 0.75)
		fireFeedback(tHrp.Position, CombatConfig.SPATIAL_VFX_RADIUS, { kind = "ParryFlash", position = tHrp.Position }, { attacker, target })
		fireHooks(meleeHooks, "ParryDeflect", target, { attacker = attacker, reflectDmg = pvpDmg * CombatConfig.PARRY_REFLECT_RATIO })
		pds.notify(target, "CRITICAL PARRY!", Color3.fromRGB(217, 198, 96))
		pds.syncClient(target)
		return false
	end

	-- 6. HoldBlock & Posture
	if tAny.blocking == true and not isGuardBreak and now >= (tAny.guardBrokenUntil or 0) and now >= (tSession.stunUntil or 0) then
		local tPostureMax = math.floor(CombatConfig.HOLD_BLOCK_POSTURE_MAX * (1 + tAgg.postureMaxMult) + 0.5)
		local postureMult = (if inParryWhiff then 1.2 else 1.0) * tAgg.postureTakenMult * (1 + aAgg.postureChipPct / 100)
		local baseChip = if typeof(postureChip) == "number" and postureChip > 0
			then postureChip
			else CombatConfig.FRAME_DATA.M1.postureChip
		tAny.posture = (tAny.posture or 0) + baseChip * postureMult
		tAny.lastPostureHitTime = now
		if tAny.posture >= tPostureMax then
			tAny.posture = 0
			tAny.blocking = false
			tAny.guardBrokenUntil = now + CombatConfig.GUARD_BREAK_STAGGER_SEC
			tSession.stunUntil = math.max(tSession.stunUntil or 0, now + CombatConfig.GUARD_BREAK_STAGGER_SEC)
			pds.notify(target, "GUARD BROKEN! (Staggered 1.4s)", Color3.fromRGB(217, 56, 62))
			fireFeedback(tHrp.Position, CombatConfig.SPATIAL_VFX_RADIUS, { kind = "BufferedStun", position = tHrp.Position, duration = CombatConfig.GUARD_BREAK_STAGGER_SEC }, { attacker, target })
			fireHooks(meleeHooks, "GuardBreak", attacker, { target = target })
		else
			applySparSafeDamage(tHum, math.max(1, math.floor(pvpDmg * 0.10 + 0.5)), attacker, target)
			deps.LoadoutExclusivityService.tagCombat(aSession :: any)
			deps.LoadoutExclusivityService.tagCombat(tSession :: any)
			pds.notify(target, string.format("BLOCKED (%d/%d posture)", math.floor(tAny.posture), tPostureMax), Color3.fromRGB(194, 208, 217))
			pds.syncClient(target)
			return true
		end
	end

	-- 7. Mitigated PvP Damage
	local auraDr = if tSession.auraActive then (CombatConfig.AURA_BASE_DR + tSession.profile.auraStage * 0.03) else 0
	local mitigated = math.max(1, math.floor(pvpDmg * (1 - math.min(0.65, auraDr + tAgg.passiveDr)) + 0.5))
	if inParryWhiff then
		tAny.posture = math.min(CombatConfig.HOLD_BLOCK_POSTURE_MAX, (tAny.posture or 0) + 18 * 1.2)
		tAny.lastPostureHitTime = now
	end
	local sparEndedByKo = applySparSafeDamage(tHum, mitigated, attacker, target)
	fireHooks(setPieceHooks, "Damaged", target, { attacker = attacker, amount = mitigated, isCrit = isCrit, hp = tHum.Health, maxHp = tHum.MaxHealth, isLethal = (not isSpar and tHum.Health <= 0) })
	tAny.lastDamageTakenAt = now
	deps.LoadoutExclusivityService.tagCombat(aSession :: any)
	deps.LoadoutExclusivityService.tagCombat(tSession :: any)

	if not isSpar and tHum.Health <= 0 then
		tAny.lastDeathWasPvp = true
		if deps.SocialCodexService and type(deps.SocialCodexService.onPvpKill) == "function" then
			deps.SocialCodexService.onPvpKill(attacker, target)
		end
		fireHooks(setPieceHooks, "PvpKill", attacker, { target = target, amount = mitigated })
	end
	if not sparEndedByKo and tAgg.reflectPct > 0 and aHum and aHum.Health > 0 then
		applySparSafeDamage(aHum, math.max(1, math.floor(mitigated * tAgg.reflectPct + 0.5)), target, attacker)
	end

	local function interruptCast(stunDur: number)
		if tAny.activeCastingUid and cdSvc.isInUse(target, tAny.activeCastingUid) then
			cdSvc.commitInterruptGrace(target, tAny.activeCastingUid, tAny.activeCastingEffCd or 4.0)
			tAny.activeCastingUid = nil
		end
		if (now - (tAny.lastHitstunTime or 0)) > CombatConfig.HITSTUN_RESET_WINDOW_SEC then
			tAny.hitstunComboCount = 0
		end
		tAny.lastHitstunTime = now
		local hCount = (tAny.hitstunComboCount or 0) + 1
		tAny.hitstunComboCount = hCount
		local stunMult = if hCount >= CombatConfig.HITSTUN_DECAY_START
			then math.max(CombatConfig.HITSTUN_FLOOR, 1.0 - 0.10 * (hCount - (CombatConfig.HITSTUN_DECAY_START - 1)))
			else 1.0
		local effectiveStun = math.max(CombatConfig.HITSTUN_FLOOR, stunDur * stunMult)
		tSession.stunUntil = math.max(tSession.stunUntil or 0, now + effectiveStun)
		fireFeedback(tHrp.Position, CombatConfig.SPATIAL_VFX_RADIUS, { kind = "BufferedStun", position = tHrp.Position, duration = effectiveStun }, { attacker, target })
	end
	if isPowerBomb or isGuardBreak then
		if isGuardBreak then tAny.blocking = false end
		interruptCast(if isPowerBomb then CombatConfig.BUFFERED_STUN_SEC else 0.65)
	elseif auraRatioCheck then
		local aAura, tAura = aSession.profile.aura or 0, math.max(1, tSession.profile.aura or 0)
		if aAura >= tAura * 1.5 or aSession.profile.level >= tSession.profile.level + 25 then
			interruptCast(CombatConfig.CONQUEROR_STAGGER_SEC * 0.6)
		end
	end

	eai.fireCombatFeedbackNearby(tHrp.Position, CombatConfig.SPATIAL_DMG_RADIUS, { kind = "DamageNumber", position = tHrp.Position + Vector3.new(0, 2.5, 0), amount = mitigated, isCrit = isCrit, label = label or (if isCrit then "PVP CRIT" else nil) }, { attacker, target })
	fireHooks(setPieceHooks, "PvpHit", attacker, { target = target, amount = mitigated, isCrit = isCrit })
	return true
end

local featureCombatHandler: ((Player, any, string, any) -> boolean)? = nil

function CombatService.setFeatureCombatHandler(fn: (Player, any, string, any) -> boolean)
	featureCombatHandler = fn
end

function CombatService.handleFeatureCombat(player: Player, session: any, action: string, payload: any): boolean
	if featureCombatHandler then
		return featureCombatHandler(player, session, action, payload)
	end
	return false
end

local function raycastClampDest(char: Model, origin: Vector3, delta: Vector3): Vector3
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Exclude
	rp.FilterDescendantsInstances = { char }
	local hit = Workspace:Raycast(origin, delta, rp)
	local dest = if hit then (hit.Position - delta.Unit * 3.0) else (origin + delta)
	return if dest.Y < Islands.OCEAN_Y + 3.0 then Vector3.new(dest.X, Islands.OCEAN_Y + 3.0, dest.Z) else dest
end

local function hasClearLineOfSight(origin: Vector3, targetPos: Vector3, ignoreList: { Instance }): boolean
	local delta = targetPos - origin
	if delta.Magnitude <= 1.0 then
		return true
	end
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Exclude
	rp.FilterDescendantsInstances = ignoreList
	local hit = Workspace:Raycast(origin, delta, rp)
	if not hit then
		return true
	end
	return (hit.Position - targetPos).Magnitude <= 2.5
end

function CombatService.processCombatAction(player: Player, payload: any, isBufferedReplay: boolean?)
	if typeof(payload) ~= "table" then return end
	local pds, cdSvc, eai = deps.PlayerDataService, deps.AbilityCooldownService, deps.EnemyAIServer
	local session = pds.getSession(player)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not session or not hum or not hrp or hum.Health <= 0 then return end

	local action = payload.action
	local now = os.clock()
	local sAny = session :: any
	local derived = StatConfig.computeDerived(session.profile.stats)
	local duoState = getDuoResonanceState(player)
	local pMods = CombatService.getPassiveMods(session)
	if now < (sAny.devTrueStunUntil or 0) then return end

	if action == "BlockStop" or (action == "HoldBlock" and payload.active == false) then
		if sAny.blocking then
			sAny.blocking = false; player:SetAttribute("IsBlocking", false); char:SetAttribute("IsBlocking", false)
			CombatService.applyExtraEquipmentStats(player, session)
			pds.syncClient(player)
		end
		return
	end

	local function resolveActiveSlotItemId(): string
		local s = session.activeHotbarSlot
		if s == 1 then return session.profile.activeCombatStyleId or "combat"
		elseif s == 2 then return session.profile.activeHerbId or "none"
		elseif s == 3 then return session.profile.equippedWeapon or "none"
		elseif s == 4 then return session.profile.activePathwayId or "none" end
		return "default"
	end
	local function resolveSlotSkillUid(keyStr: string): string
		return CooldownConfig.forSlotSkill(session.activeHotbarSlot, resolveActiveSlotItemId(), keyStr)
	end

	-- BufferedStun Frame-1 Counter Queue
	if not isBufferedReplay and now < (session.stunUntil or 0) then
		if action == "Dodge" or action == "Parry" or (action == "Skill" and typeof(payload.key) == "string") then
			local queueKey = if action == "Skill" then string.upper(tostring(payload.key)) else action
			local bufferUid = if action == "Dodge" then CooldownConfig.forFootwork("Dodge")
				elseif action == "Parry" then CooldownConfig.forFootwork("Parry")
				else resolveSlotSkillUid(queueKey)
			local stunEndServer = cdSvc.getServerTimeNow() + math.max(0, session.stunUntil - now)
			local remAtEnd = cdSvc.getRemainingAtTime(player, bufferUid, stunEndServer)
			if remAtEnd > CooldownConfig.BUFFER_ALLOWANCE_SEC then
				eai.fireCombatFeedbackNearby(hrp.Position, CombatConfig.SPATIAL_VFX_RADIUS, { kind = "BufferRejected", position = hrp.Position, key = queueKey, remaining = remAtEnd }, { player })
				return
			end
			session.bufferedCounterKey = queueKey
			sAny.bufferedCounterPayload = payload
			eai.fireCombatFeedbackNearby(hrp.Position, CombatConfig.SPATIAL_VFX_RADIUS, { kind = "CounterQueued", position = hrp.Position, key = queueKey }, { player })
			local scheduledFor = session.stunUntil
			task.delay(math.max(0.01, session.stunUntil - now), function()
				local live = pds.getSession(player)
				if not live or os.clock() < ((live :: any).devTrueStunUntil or 0) then return end
				local lAny = live :: any
				if live.stunUntil == scheduledFor and live.bufferedCounterKey == queueKey and lAny.bufferedCounterPayload then
					local replay = lAny.bufferedCounterPayload
					live.bufferedCounterKey = nil
					lAny.bufferedCounterPayload = nil
					CombatService.processCombatAction(player, replay, true)
				end
			end)
		end
		return
	end

	if (action == "SkillBegin" or action == "Skill" or action == "Parry" or action == "Dodge") and not cdSvc.checkRateLimit(player) then
		return
	end

	if action == "SelectHotbar" and typeof(payload.slot) == "number" then
		local prevSlot = session.activeHotbarSlot
		if deps.LoadoutExclusivityService.selectHotbarSlot(session :: any, math.floor(payload.slot)) then
			if prevSlot ~= session.activeHotbarSlot and type(cdSvc.onHotbarUnequip) == "function" then
				cdSvc.onHotbarUnequip(player, prevSlot)
			end
			sAny.blocking = false; player:SetAttribute("IsBlocking", false); char:SetAttribute("IsBlocking", false)
			pds.attachSlot3Model(player)
			CombatService.applyExtraEquipmentStats(player, session)
			pds.syncClient(player)
		end
	elseif action == "Feint" then
		local mds = getMeleeDepthService()
		if mds and type(mds.tryFeint) == "function" then
			local elapsed = math.max(0, now - (session.lastSwingTime or 0))
			local keyHint = if typeof(payload.key) == "string" then payload.key else "R"
			local res = mds.tryFeint(player.UserId, elapsed, now, keyHint)
			if res and res.ok then
				sAny.activeCastingUid = nil
				session.lastSwingTime = 0
				pds.syncClient(player)
			end
		end
	elseif action == "SkillBegin" and typeof(payload.key) == "string" then
		local key = string.upper(payload.key)
		local uid = resolveSlotSkillUid(key)
		if not cdSvc.beginUse(player, uid) then return end
		sAny.activeCastingUid = uid
		sAny.activeCastingEffCd = ((CombatConfig.SKILLS :: any)[key] and (CombatConfig.SKILLS :: any)[key].cooldown) or 4.0
		local token = (sAny.activeCastingToken or 0) + 1
		sAny.activeCastingToken = token
		task.delay(2.5, function()
			local live = pds.getSession(player)
			if live and (live :: any).activeCastingToken == token and (live :: any).activeCastingUid == uid then
				local lAny = live :: any
				lAny.activeCastingUid = nil
				cdSvc.cancelUse(player, uid)
			end
		end)
	elseif action == "SprintStart" then
		if session.energy >= CombatConfig.SPRINT_MIN_STAMINA and not session.sprinting then
			session.sprinting = true
			pds.applyDerivedStats(player, false)
			CombatService.applyExtraEquipmentStats(player, session)
			pds.syncClient(player)
		end
	elseif action == "SprintStop" then
		if session.sprinting then
			session.sprinting = false
			pds.applyDerivedStats(player, false)
			CombatService.applyExtraEquipmentStats(player, session)
			pds.syncClient(player)
		end
	elseif action == "BlockStart" or (action == "HoldBlock" and payload.active == true) then
		if now < (sAny.guardBrokenUntil or 0) then return end
		sAny.blocking = true; player:SetAttribute("IsBlocking", true); char:SetAttribute("IsBlocking", true)
		CombatService.applyExtraEquipmentStats(player, session)
		pds.syncClient(player)
	elseif action == "ToggleAura" then
		if session.profile.auraStage < 1 then
			pds.notify(player, "Unlock Aura on Island #2 Seagull Lighthouse (25,000 V|)!", Color3.fromRGB(217, 148, 92))
			return
		end
		if not session.auraActive and session.energy < CombatConfig.AURA_SPIRIT_DRAIN_PER_SEC then
			pds.notify(player, "Not enough Blue Energy to activate Aura!", Color3.fromRGB(112, 204, 217))
			return
		end
		session.auraActive = not session.auraActive
		pds.updateVisuals(player)
		pds.syncClient(player)
	elseif action == "ToggleInstinct" then
		if not session.profile.foresightUnlocked then
			pds.notify(player, "Find the hidden Fake Library Wall on #5 Brass Astrolabe (750,000 V|)!", Color3.fromRGB(128, 204, 217))
			return
		end
		if not session.foresightActive and now < (sAny.foresightLockedUntil or 0) then
			pds.notify(player, string.format("Instinct recovering (%.1fs)!", sAny.foresightLockedUntil - now), Color3.fromRGB(217, 128, 128))
			return
		end
		if not session.foresightActive then
			if now < (sAny.foresightToggleCooldownUntil or 0) then
				return
			end
			sAny.foresightToggleCooldownUntil = now + 0.75
		end
		session.foresightActive = not session.foresightActive
		if session.foresightActive then sAny.foresightToggledOnAt = now end
		player:SetAttribute("InstinctActive", session.foresightActive)
		pds.syncClient(player)
	elseif action == "Parry" then
		if now < (sAny.parryWhiffUntil or 0) or now < (sAny.guardBrokenUntil or 0) or not cdSvc.beginUse(player, "Footwork_Parry") then return end
		sAny.blocking = false
		local activeEnd = now + CombatConfig.PARRY_ACTIVE_SEC
		session.parryUntil = activeEnd
		session.parryCooldownUntil = if cdSvc.isDeveloperExempt(player) then 0 else (now + CombatConfig.PARRY_ACTIVE_SEC + CombatConfig.PARRY_COOLDOWN_SEC)
		fireFeedback(hrp.Position, CombatConfig.SPATIAL_VFX_RADIUS, { kind = "ParryStance", position = hrp.Position, color = Color3.fromRGB(217, 198, 96) }, { player })
		task.delay(CombatConfig.PARRY_ACTIVE_SEC, function()
			local live = pds.getSession(player)
			if live and live.parryUntil == activeEnd then
				live.parryUntil = 0
				local lAny = live :: any
				lAny.parryWhiffUntil = os.clock() + CombatConfig.PARRY_WHIFF_SEC
				local pEnd = cdSvc.commitPostUse(player, "Footwork_Parry", CombatConfig.PARRY_COOLDOWN_SEC)
				live.parryCooldownUntil = if pEnd > 0 then (os.clock() + CombatConfig.PARRY_COOLDOWN_SEC) else 0
			end
		end)
	elseif action == "Dodge" then
		if session.energy < CombatConfig.DODGE_STAMINA_COST or not cdSvc.beginUse(player, "Footwork_Dodge") then return end
		sAny.blocking = false
		session.energy -= CombatConfig.DODGE_STAMINA_COST
		local dAgg = EquipmentStatAggregator.recalculate(session.profile, nil)
		local extraIframe = if (session.profile :: any).activePassiveId == "nocturne" then 0.35 else 0
		session.iframeUntil = now + CombatConfig.DODGE_IFRAME_SEC + extraIframe
		local effDodgeCd = CooldownCalculator.ComputeEffectiveCooldown({ baseCooldown = CombatConfig.DODGE_COOLDOWN_SEC, flatReductionSeconds = math.max(0, -dAgg.dashCdDelta), suppressionPenalty = getSuppressionCdPenalty(player), overrideFloorSec = 0.45 })
		session.dodgeCooldownUntil = if cdSvc.isDeveloperExempt(player) then 0 else (now + CombatConfig.DODGE_DURATION_SEC + effDodgeCd)
		task.delay(CombatConfig.DODGE_DURATION_SEC, function()
			if player.Parent then cdSvc.commitPostUse(player, "Footwork_Dodge", effDodgeCd) end
		end)
		pds.syncClient(player)
	elseif action == "AirStep" then
		if session.profile.airJumpUnlocked ~= true then return end
		local cost = CombatConfig.AIR_STEP_ENERGY_COST or 8
		if session.energy < cost then return end
		session.energy -= cost
		pds.syncClient(player)
	elseif action == "Melee" then
		sAny.blocking = false
		local slot = session.activeHotbarSlot
		if (slot == 2 and DevArsenalConfig.isDeveloperFruit(session.profile.activeHerbId))
			or (slot == 4 and DevArsenalConfig.isDeveloperPathway(session.profile.activePathwayId)) then
			local aimPos = if typeof(payload.targetPos) == "Vector3" then payload.targetPos
				elseif typeof(payload.aimPos) == "Vector3" then payload.aimPos
				else (hrp.Position + hrp.CFrame.LookVector * 14)
			deps.DeveloperArsenalService.handleDevM1(player, session, aimPos, slot == 4)
			return
		end
		local activeStyle = CombatStyleRegistry.get(session.profile.activeCombatStyleId)
		local baseDmg, statMult, masteryKey, swingCol = activeStyle.baseDamage, derived.meleeMult, "melee:" .. activeStyle.id, activeStyle.accentColor
		local styleSpeedMult = activeStyle.m1SpeedMult or 1.0
		local temperWeaponId: string? = nil
		local isGunShot, gunDef, gunRange, reachMult, isHerbOrPathway = false, nil :: WeaponsCatalog.WeaponDef?, 95, 1.0, false
		if session.beastTransformed and session.profile.activeHerbId then
			local zp = deps.BeastRigBuilder.getProfile(session.profile.activeHerbId)
			if zp and zp.m1ReachMult then reachMult = zp.m1ReachMult end
		end
		if slot == 2 and session.profile.activeHerbId then
			local f = SpiritHerbRegistry.get(session.profile.activeHerbId)
			if f then baseDmg, statMult, masteryKey, swingCol, isHerbOrPathway = 22 * (1 + SpiritHerbRegistry.getM1RarityBonus(f.id)), derived.herbMult, "herb:" .. f.id, f.color, true end
		elseif slot == 3 then
			if session.profile.equippedWeapon == HarborGrappleConfig.id and session.profile.ownedGrapple then
				baseDmg, statMult, masteryKey, temperWeaponId, swingCol = 24, derived.swordMult, "weapon:harbor_grapple", HarborGrappleConfig.id, HarborGrappleConfig.spoolAccentColor
			else
				local wpn = WeaponsCatalog.getWeapon(session.profile.equippedWeapon)
				baseDmg, masteryKey, temperWeaponId, swingCol = wpn.baseDamage, "weapon:" .. wpn.id, wpn.id, wpn.bladeColor
				if wpn.category == "Gun" then
					statMult, isGunShot, gunDef, gunRange = derived.gunMult, true, wpn, wpn.range or 105
				else
					statMult = derived.swordMult
				end
			end
		elseif slot == 4 and session.profile.activePathwayId then
			local pathDef = PathwayRegistry.get(session.profile.activePathwayId)
			if pathDef then baseDmg, statMult, masteryKey, swingCol, isHerbOrPathway = 22, derived.pathwayMult, "pathway:" .. pathDef.id, PathwayRegistry.hexToColor3(pathDef.hex[1]), true end
		end
		if isGunShot and gunDef then
			local magSize, fireRate = gunDef.magazineSize or 1, gunDef.fireRate or 0.8
			local reloadSec = math.max(1.0, fireRate * 1.15)
			if sAny.gunWeaponId ~= gunDef.id then
				sAny.gunWeaponId, sAny.gunMag, sAny.gunReloadUntil, sAny.gunNextShotAt = gunDef.id, magSize, 0, 0
			end
			if now < (sAny.gunReloadUntil or 0) then return end
			if (sAny.gunMag or 0) <= 0 then sAny.gunMag = magSize end
			if now < (sAny.gunNextShotAt or 0) then return end
			sAny.gunNextShotAt = now + fireRate * derived.m1RecoveryMult * pMods.cdMult
			sAny.gunMag = math.max(0, (sAny.gunMag or magSize) - 1)
			if sAny.gunMag <= 0 then
				sAny.gunReloadUntil = now + reloadSec
				pds.notify(player, string.format("Reloading %s (%.1fs)...", gunDef.name, reloadSec), Color3.fromRGB(214, 206, 168))
			end
		else
			local cd = (CombatConfig.COMBO_COOLDOWN_SEC / (if slot == 1 then math.max(0.8, styleSpeedMult) else 1.0)) * derived.m1RecoveryMult * pMods.cdMult
			if now - session.lastSwingTime < cd then return end
			if session.energy < CombatConfig.COMBO_STAMINA_COST then
				pds.notify(player, "Not enough stamina to swing!", Color3.fromRGB(214, 168, 92))
				return
			end
			session.energy -= CombatConfig.COMBO_STAMINA_COST
		end
		local maxComboHits = CombatConfig.COMBO_HITS
		if slot == 2 and session.profile.activeHerbId then
			local hDef = SpiritHerbRegistry.get(session.profile.activeHerbId)
			if hDef and typeof(hDef.comboHits) == "number" and hDef.comboHits >= 1 then
				maxComboHits = math.floor(hDef.comboHits)
			end
		end
		session.comboStep = if now - session.lastSwingTime > CombatConfig.COMBO_WINDOW_SEC then 1 else ((session.comboStep % maxComboHits) + 1)
		session.lastSwingTime = now
		local isPowerBomb = (not isGunShot) and (session.comboStep == maxComboHits)
		local pveBonusMult, pvpBonusMult = CombatService.computeSplitDamageMults(player, session, hum, derived, isHerbOrPathway, slot, masteryKey, "M1", temperWeaponId)
		local isCrit = isPowerBomb or (math.random() < (derived.critChance + pMods.critBonus))
		local comboMult = CombatConfig.COMBO_MULTIPLIERS[session.comboStep] or CombatConfig.COMBO_MULTIPLIERS[#CombatConfig.COMBO_MULTIPLIERS] or 1.55
		local coreDmg = baseDmg * statMult * (if isGunShot then 1.0 else comboMult) * (if isCrit then derived.critDamageMult else 1.0)
		local dmg, pvpDmg = coreDmg * pveBonusMult, coreDmg * pvpBonusMult

		if isGunShot then
			local rayOrigin = hrp.Position + Vector3.new(0, 1.2, 0)
			local aimDir = hrp.CFrame.LookVector
			if typeof(payload.targetPos) == "Vector3" then
				local d = payload.targetPos - rayOrigin
				if d.Magnitude > 0.5 then aimDir = d.Unit end
			end
			local rp = RaycastParams.new()
			rp.FilterType = Enum.RaycastFilterType.Exclude
			rp.FilterDescendantsInstances = { char }
			local hit = Workspace:Raycast(rayOrigin, aimDir * gunRange, rp)
			local endPos = if hit then hit.Position else (rayOrigin + aimDir * gunRange)
			local hitAny = false
			local model = hit and hit.Instance and hit.Instance:FindFirstAncestorOfClass("Model")
			if model then
				local enemy = eai.getEnemyFromModel(model)
				if enemy and enemy.alive then
					eai.damageEnemy(enemy, player, dmg, masteryKey, isCrit, if isCrit then "HEADSHOT!" else nil)
					hitAny = true
				else
					local hitPlayer = Players:GetPlayerFromCharacter(model)
					if hitPlayer and hitPlayer ~= player then
						hitAny = CombatService.applyPvpDamage(player, hitPlayer, pvpDmg, masteryKey, isCrit, false, if isCrit then "HEADSHOT!" else nil, false)
					end
				end
			end
			if hitAny then
				deps.LoadoutExclusivityService.tagCombat(session :: any)
				pds.recordMoveProficiency(player, masteryKey .. ":M1", 1.2)
				CombatService.addFury(player, sAny, if session.beastTransformed then 5.5 else 3.5)
				if pMods.lifestealPct > 0 then hum.Health = math.min(hum.MaxHealth, hum.Health + dmg * pMods.lifestealPct) end
			end
			fireFeedback(hrp.Position, CombatConfig.SPATIAL_VFX_RADIUS, { kind = "PathwaySkill", skillKey = "Z", origin = rayOrigin, targetPos = endPos, radius = 4, color = swingCol }, { player })
			return
		end

		local strikeCenter = hrp.Position + hrp.CFrame.LookVector * (5.5 * math.min(reachMult, 1.8))
		local hitRadius = (if isPowerBomb then 13 else 10) * math.min(reachMult, 2.2)
		local landed = false
		for _, enemy in ipairs(CombatService.findEnemiesInRadius(strikeCenter, hitRadius)) do
			landed = true
			eai.damageEnemy(enemy, player, dmg, masteryKey, isCrit, if isPowerBomb then "POWER BOMB!" else nil)
			if isPowerBomb then CombatService.applyKnockback(enemy, hrp.Position, 48) end
			if session.auraActive then
				session.profile.auraHits += 1
				local newStage = math.min(5, 1 + math.floor(session.profile.auraHits / 150))
				if newStage > session.profile.auraStage then
					session.profile.auraStage = newStage
					if newStage >= 3 then deps.TitleService.unlock(player, session.profile :: any, "t024") end
					if newStage >= 5 then deps.TitleService.unlock(player, session.profile :: any, "t025") end
					pds.updateVisuals(player)
					pds.notify(player, "AURA EVOLVED -> Stage " .. tostring(newStage) .. "!", Color3.fromRGB(178, 102, 217))
				end
			end
		end
		local mds = getMeleeDepthService()
		local m1PostureChip = if isPowerBomb then CombatConfig.FRAME_DATA.PowerBomb.postureChip else CombatConfig.FRAME_DATA.M1.postureChip
		if isPowerBomb and mds and type(mds.recordHeavyAttack) == "function" then
			local wCat = if slot == 3 and session.profile.equippedWeapon then WeaponsCatalog.getWeapon(session.profile.equippedWeapon).category else "Heavy"
			mds.recordHeavyAttack(player.UserId, wCat, now, strikeCenter)
		end
		local hitPvpTargets: { Player } = {}
		for _, pvpTarget in ipairs(CombatService.findPvpTargetsInRadius(player, strikeCenter, hitRadius)) do
			if isPowerBomb and mds and type(mds.checkClash) == "function" then
				local clashRes = mds.checkClash(player.UserId, pvpTarget.UserId, now)
				if clashRes and clashRes.clashed then
					landed = true
					pds.notify(player, "HEAVY CLASH!", Color3.fromRGB(214, 188, 96))
					pds.notify(pvpTarget, "HEAVY CLASH!", Color3.fromRGB(214, 188, 96))
					continue
				end
			end
			if CombatService.applyPvpDamage(player, pvpTarget, pvpDmg, masteryKey, isCrit, isPowerBomb, if isPowerBomb then "POWER BOMB!" else nil, false, isPowerBomb, m1PostureChip) then
				landed = true
				table.insert(hitPvpTargets, pvpTarget)
			end
		end
		if deps.SeaDangerService and type(deps.SeaDangerService.damagePatrolsInRadius) == "function" and deps.SeaDangerService.damagePatrolsInRadius(strikeCenter, hitRadius, dmg, player) then landed = true end
		if deps.SocialCodexService and type(deps.SocialCodexService.damageDummyInRadius) == "function" then
			deps.SocialCodexService.damageDummyInRadius(player, strikeCenter, hitRadius, dmg, isCrit, isPowerBomb, if isPowerBomb then "POWER BOMB!" else nil)
		end
		if landed then
			deps.LoadoutExclusivityService.tagCombat(session :: any)
			pds.recordMoveProficiency(player, masteryKey .. ":M1", if isPowerBomb then 2.5 else 1.0)
			CombatService.addFury(player, sAny, if session.beastTransformed then 5.5 else 3.5)
			if pMods.lifestealPct > 0 then hum.Health = math.min(hum.MaxHealth, hum.Health + dmg * pMods.lifestealPct) end
			local holdingJump = (payload.holdingJump == true) or (hum.Jump == true)
			local isAirborne = (payload.isAirborne == true) or (hum.FloorMaterial == Enum.Material.Air)
			if #hitPvpTargets > 0 then
				for _, hitTarget in ipairs(hitPvpTargets) do
					fireHooks(meleeHooks, "MeleeHit", player, {
						comboStep = session.comboStep,
						isPowerBomb = isPowerBomb,
						dmg = pvpDmg,
						slot = slot,
						masteryKey = masteryKey,
						target = hitTarget,
						targetId = hitTarget.UserId,
						holdingJump = holdingJump,
						isAirborne = isAirborne,
					})
				end
			else
				fireHooks(meleeHooks, "MeleeHit", player, {
					comboStep = session.comboStep,
					isPowerBomb = isPowerBomb,
					dmg = dmg,
					slot = slot,
					masteryKey = masteryKey,
					target = nil,
					targetId = nil,
					holdingJump = holdingJump,
					isAirborne = isAirborne,
				})
			end
		end
		fireHooks(meleeHooks, "MeleeSwing", player, { comboStep = session.comboStep, isPowerBomb = isPowerBomb, position = strikeCenter, slot = slot })
		fireFeedback(strikeCenter, CombatConfig.SPATIAL_VFX_RADIUS, { kind = "MeleeSwing", position = strikeCenter, comboStep = session.comboStep, color = swingCol, shockwave = isPowerBomb }, { player })
		pds.syncClient(player)
	elseif action == "Skill" and typeof(payload.key) == "string" then
		sAny.blocking = false
		local key = string.upper(payload.key)
		local energyCosts = { Z = 16, X = 24, C = 32, V = 40, F = 18, G = 52 }
		local cds = { Z = 2.5, X = 4.5, C = 6.5, V = 9.0, F = 4.0, G = 13.0 }
		local baseDmgs = { Z = 32, X = 46, C = 60, V = 78, F = 24, G = 115 }
		local slot = session.activeHotbarSlot
		if (slot == 2 and DevArsenalConfig.isDeveloperFruit(session.profile.activeHerbId))
			or (slot == 4 and DevArsenalConfig.isDeveloperPathway(session.profile.activePathwayId)) then
			deps.DeveloperArsenalService.handleDevSkill(player, session, slot, key, payload, CombatService.setPlayerFlying)
			return
		end
		local activeStyle = CombatStyleRegistry.get(session.profile.activeCombatStyleId)
		local styleMove: CombatStyleRegistry.CombatStyleMove? = nil
		local temperWeaponId: string? = nil
		local col, statMult, masteryKey, isHerbOrPathway = activeStyle.accentColor, derived.meleeMult, "melee:" .. activeStyle.id, false
		local herbDef: any, skillSpec: any = nil, nil
		if slot == 1 then
			styleMove = CombatStyleRegistry.getMove(activeStyle.id, key)
			if not styleMove then return end
			local curStyleMas = (session.profile.masteryArchive and session.profile.masteryArchive[masteryKey]) or 1
			if curStyleMas < styleMove.masteryReq then
				sAny.activeCastingUid = nil
				cdSvc.cancelUse(player, resolveSlotSkillUid(key))
				pds.notify(player, string.format("Need Mastery %d on %s for [%s] %s! (Current: %d)", styleMove.masteryReq, activeStyle.name, key, styleMove.name, curStyleMas), Color3.fromRGB(217, 168, 92))
				return
			end
		elseif slot == 2 and session.profile.activeHerbId then
			local f = SpiritHerbRegistry.get(session.profile.activeHerbId)
			if f then
				herbDef, skillSpec, col, statMult, masteryKey, isHerbOrPathway = f, SpiritHerbRegistry.getSkillSpec(f.id, key), f.color, derived.herbMult, "herb:" .. f.id, true
				if skillSpec and skillSpec.behavior == "FlightChannel" and sAny.isFlying == true then
					CombatService.setPlayerFlying(player, session, false, 0)
					local fUid, fCd = sAny.flightSkillUid or resolveSlotSkillUid(key), sAny.flightEffCd or skillSpec.cd or 10.0
					sAny.flightSkillUid, sAny.flightEffCd = nil, nil
					local endT = cdSvc.commitPostUse(player, fUid, fCd)
					session.skillCooldowns[key] = if endT > 0 then (now + fCd) else 0
					pds.notify(player, f.name .. " Flight ended.", f.accentColor)
					pds.syncClient(player)
					return
				end
				local tierUnlocks = SpiritHerbTypes.MASTERY_UNLOCKS[f.masteryTier] or SpiritHerbTypes.MASTERY_UNLOCKS.Standard
				local reqMastery = if skillSpec and typeof(skillSpec.masteryReq) == "number" then skillSpec.masteryReq else ((tierUnlocks :: any)[key] or 10)
				if key == "Z" then reqMastery = math.min(reqMastery, 1) end
				local curM = session.profile.masteryArchive[masteryKey] or 1
				if curM < reqMastery then
					sAny.activeCastingUid = nil
					cdSvc.cancelUse(player, resolveSlotSkillUid(key))
					pds.notify(player, string.format("Need Mastery %d on %s to unlock [%s]! (Current: %d)", reqMastery, f.name, key, curM), Color3.fromRGB(217, 168, 92))
					return
				end
			end
		elseif slot == 3 then
			if session.profile.equippedWeapon == HarborGrappleConfig.id and session.profile.ownedGrapple then
				-- Harbor Grapple Z/X belong to GrappleService; C/V/F/G do not exist on Slot 3
				sAny.activeCastingUid = nil
				cdSvc.cancelUse(player, resolveSlotSkillUid(key))
				return
			else
				if key ~= "Z" and key ~= "X" then
					sAny.activeCastingUid = nil
					cdSvc.cancelUse(player, resolveSlotSkillUid(key))
					return
				end
				local wpn = WeaponsCatalog.getWeapon(session.profile.equippedWeapon)
				statMult, masteryKey, temperWeaponId, col = (if wpn.category == "Gun" then derived.gunMult else derived.swordMult), "weapon:" .. wpn.id, wpn.id, wpn.bladeColor
				local reqWMas = if key == "Z" then (wpn.zMastery or 1) elseif key == "X" then (wpn.xMastery or 1) else 1
				local curWMas = (session.profile.masteryArchive and session.profile.masteryArchive[masteryKey]) or 1
				if curWMas < reqWMas then
					sAny.activeCastingUid = nil
					cdSvc.cancelUse(player, resolveSlotSkillUid(key))
					pds.notify(player, string.format("Need Mastery %d on %s for [%s]! (Current: %d)", reqWMas, wpn.name, key, curWMas), Color3.fromRGB(217, 168, 92))
					return
				end
			end
		elseif slot == 4 and session.profile.activePathwayId then
			local pathDef = PathwayRegistry.get(session.profile.activePathwayId)
			if pathDef then
				col, statMult, masteryKey, isHerbOrPathway = PathwayRegistry.hexToColor3(pathDef.hex[1]), derived.pathwayMult, "pathway:" .. pathDef.id, true
				if (session.profile.currentSeaId or 1) == 1 then
					local reqMas = (PathwayRegistry.SEA1_SKILL_UNLOCKS :: any)[key] or 1
					local curPMas = session.profile.masteryArchive[masteryKey] or 1
					if curPMas < reqMas then
						sAny.activeCastingUid = nil
						cdSvc.cancelUse(player, resolveSlotSkillUid(key))
						pds.notify(player, string.format("Need Pathway Mastery %d to unlock [%s] in First Sea! (Current: %d)", reqMas, key, curPMas), Color3.fromRGB(217, 168, 92))
						return
					end
				end
			end
		end

		local isDev = deps.AdminRBACService.isAuthorizedDeveloper(player)
		local infEnergy = isDev and sAny.devFlags ~= nil and sAny.devFlags.infiniteEnergy == true
		local sAgg = EquipmentStatAggregator.recalculate(session.profile, { lowHp = (hum.Health / math.max(1, hum.MaxHealth)) <= 0.45, isNight = deps.PhenomenaClockService.getSnapshot().isNight })
		local cost = if infEnergy then 0 else math.max(1, math.floor((if styleMove then styleMove.energy elseif skillSpec then skillSpec.energy else (energyCosts[key] or 20)) * sAgg.energyCostMult + 0.5))
		local baseCd = if styleMove then styleMove.cd elseif skillSpec then skillSpec.cd else (cds[key] or 4.0)
		local skillUid = resolveSlotSkillUid(key)
		if not (sAny.activeCastingUid == skillUid and cdSvc.isInUse(player, skillUid)) and not cdSvc.beginUse(player, skillUid) then return end
		if not infEnergy and session.energy < cost then
			sAny.activeCastingUid = nil
			cdSvc.cancelUse(player, skillUid)
			pds.notify(player, "Not enough Blue Energy!", Color3.fromRGB(112, 204, 217))
			return
		end
		local pveBonusMult, pvpBonusMult, profCdMult = CombatService.computeSplitDamageMults(player, session, hum, derived, isHerbOrPathway, slot, masteryKey, key, temperWeaponId)
		if not infEnergy then session.energy -= cost end
		if sAgg.selfHpCostPct > 0 and hum.Health > 1 then hum.Health = math.max(1, hum.Health - math.floor(hum.Health * sAgg.selfHpCostPct + 0.5)) end
		local effCd = CooldownCalculator.ComputeEffectiveCooldown({ baseCooldown = baseCd, cdrPct = math.clamp(1 - sAgg.cdMult, 0, CooldownConfig.GLOBAL_CDR_CAP), skillHasteMult = derived.skillHasteMult, proficiencyCdMult = profCdMult, duoHasteMult = math.max(0.76, 1.0 - duoState.totalBonus), suppressionPenalty = getSuppressionCdPenalty(player), isUltimate = CooldownConfig.isUltimateUid(skillUid) })

		-- Per-move [* AWAKENED] <-> [BASE] toggle (stored in profile.awakenedMoveToggles)
		local awkDmgMult = 1.0
		local awkPowerId = if slot == 2 and herbDef then herbDef.id elseif slot == 4 and typeof(session.profile.activePathwayId) == "string" then session.profile.activePathwayId else ""
		local awkMoveKey = if slot == 2 and awkPowerId ~= "" then ("herb:" .. awkPowerId .. ":" .. key) elseif slot == 4 and awkPowerId ~= "" then ("pathway:" .. awkPowerId .. ":" .. key) else ""
		if awkMoveKey ~= "" then
			local awkBonus = MoveAwakeningConfig.getBonusForProfile(session.profile, awkMoveKey)
			if awkBonus.awakened then
				local toggleEnabled = true
				local tMap = (session.profile :: any).awakenedMoveToggles
				if typeof(tMap) == "table" and typeof(tMap[awkPowerId]) == "table" then
					local explicit = tMap[awkPowerId][awkMoveKey]
					if explicit == nil then explicit = tMap[awkPowerId][key] end
					if explicit == false then toggleEnabled = false end
				end
				if toggleEnabled then
					awkDmgMult = awkBonus.dmgMult
					effCd = effCd * awkBonus.cdMult
					if CooldownConfig.isUltimateUid(skillUid) then
						effCd = math.max(CooldownConfig.ULTIMATE_MIN_COOLDOWN_SEC or 6.0, effCd)
					end
				end
			end
		end

		sAny.activeCastingUid = nil
		if cdSvc.isDeveloperExempt(player) then session.skillCooldowns[key] = 0 end

		local behavior = if styleMove then styleMove.archetype
			elseif skillSpec then skillSpec.behavior
			else (if key == "G" then "GiantFinisher"
				elseif key == "C" then "PiercingBeam"
				elseif key == "X" then "LinearDash"
				elseif key == "V" then "GrabSlam"
				elseif key == "F" then "AoEBurst"
				else "Projectile")
		local skillFrame = (CombatConfig.FRAME_DATA :: any)[key]
		local skillPostureChip: number = if skillFrame and typeof(skillFrame.postureChip) == "number" then skillFrame.postureChip else 18
		local chargeSec = if typeof(payload.chargeDuration) == "number" and payload.chargeDuration == payload.chargeDuration then math.clamp(payload.chargeDuration, 0, 1.2) else 0
		local specRange = if styleMove then styleMove.range elseif skillSpec then skillSpec.range else (if key == "Z" then 32 elseif key == "C" then 28 elseif key == "X" then 20 else 14)
		local radius = if styleMove then styleMove.radius elseif skillSpec then skillSpec.radius else (if key == "G" then 26 elseif key == "V" or key == "C" then 18 elseif key == "F" then 16 else 12)
		local isGuardBreak = (styleMove ~= nil and styleMove.guardBreak == true) or (skillSpec ~= nil and skillSpec.guardBreak == true) or key == "G"
		local aimDir = hrp.CFrame.LookVector
		if typeof(payload.targetPos) == "Vector3" and (payload.targetPos - hrp.Position).Magnitude > 0.5 then aimDir = (payload.targetPos - hrp.Position).Unit end
		local rawTargetPos = if typeof(payload.targetPos) == "Vector3" and (payload.targetPos - hrp.Position).Magnitude <= specRange then payload.targetPos else (hrp.Position + aimDir * specRange)
		-- Server wall-occlusion clamp on ground-targeted AoEs (never pierce solid walls)
		local deltaAoE = rawTargetPos - hrp.Position
		local targetPos = if deltaAoE.Magnitude > 0.5 then raycastClampDest(char, hrp.Position, deltaAoE) else rawTargetPos
		local isCrit = (behavior == "GiantFinisher" or key == "G") or (math.random() < (derived.critChance + pMods.critBonus))
		local basePower = if styleMove then styleMove.baseDamage elseif skillSpec then (28 * skillSpec.dmgMult) else (baseDmgs[key] or 35)
		local coreSkillDmg = basePower * statMult * awkDmgMult * (1 + (chargeSec / 1.2) * 0.18) * (if isCrit then derived.critDamageMult else 1.0)
		local dmg, pvpDmg, landed = coreSkillDmg * pveBonusMult, coreSkillDmg * pvpBonusMult, false

		local function applySkillHitAt(center: Vector3, hitRad: number, hitPveDmg: number, hitPvpDmg: number, hitLabel: string?)
			for _, enemy in ipairs(CombatService.findEnemiesInRadius(center, hitRad)) do
				local enemyIgnore: { Instance } = { char }
				if enemy.model then table.insert(enemyIgnore, enemy.model) end
				if enemy.root and not hasClearLineOfSight(center, enemy.root.Position, enemyIgnore) then
					continue
				end
				landed = true
				eai.damageEnemy(enemy, player, hitPveDmg, masteryKey, isCrit, hitLabel)
				if behavior == "GrabSlam" or behavior == "GiantFinisher" or key == "V" or key == "G" then
					CombatService.applyKnockback(enemy, center, if behavior == "GiantFinisher" then 64 else 42)
				end
			end
			for _, pvpTarget in ipairs(CombatService.findPvpTargetsInRadius(player, center, hitRad)) do
				local tChar = pvpTarget.Character
				local tHrp = tChar and tChar:FindFirstChild("HumanoidRootPart") :: BasePart?
				if tChar and tHrp and not hasClearLineOfSight(center, tHrp.Position, { char, tChar }) then
					continue
				end
				if CombatService.applyPvpDamage(player, pvpTarget, hitPvpDmg, masteryKey, isCrit, isGuardBreak, hitLabel, false, false, skillPostureChip) then landed = true end
			end
			if deps.SeaDangerService and type(deps.SeaDangerService.damagePatrolsInRadius) == "function" and deps.SeaDangerService.damagePatrolsInRadius(center, hitRad, hitPveDmg, player) then landed = true end
			if deps.SocialCodexService and type(deps.SocialCodexService.damageDummyInRadius) == "function" then
				deps.SocialCodexService.damageDummyInRadius(player, center, hitRad, hitPveDmg, isCrit, isGuardBreak, hitLabel)
			end
		end

		if behavior == "FlightChannel" and herbDef then
			local fSpeed = herbDef.flightSpeed or specRange or 140
			sAny.flightSkillUid, sAny.flightEffCd = skillUid, effCd
			CombatService.setPlayerFlying(player, session, true, fSpeed)
			pds.notify(player, string.format("%s FLIGHT ACTIVE (%d studs/s)!", string.upper(herbDef.name), math.floor(fSpeed)), herbDef.accentColor)
			pds.syncClient(player)
			return
		elseif behavior == "ToggleTransform" and herbDef and herbDef.family == "Beast" then
			local curForm: string = sAny.beastForm or (if session.beastTransformed then "Hybrid" else "Base")
			local nextForm = if curForm == "Base" then "Hybrid" elseif curForm == "Hybrid" then "FullBeast" else "Base"
			local minFury = if nextForm == "FullBeast" then 50 elseif nextForm == "Hybrid" then 25 else 0
			if CombatService.getFury(sAny) < minFury then
				pds.notify(player, string.format("Need %d Fury for %s Form!", minFury, nextForm), Color3.fromRGB(217, 178, 86))
			else
				sAny.beastForm = nextForm
				session.beastTransformed = (nextForm ~= "Base")
				player:SetAttribute("BeastForm", nextForm)
				deps.BeastRigBuilder.applyTransformation(char, herbDef.id, nextForm :: any)
				pds.notify(player, string.format("%s FORM: %s", string.upper(herbDef.name), nextForm), herbDef.accentColor)
				if herbDef.rarity == "Mythical" or herbDef.rarity == "Legendary" then deps.TitleService.unlock(player, session.profile :: any, "t081") end
			end
			applySkillHitAt(hrp.Position, radius, dmg * 0.45, pvpDmg * 0.45, "TRANSFORM!")
		elseif behavior == "CounterShield" then
			local dur = if skillSpec and skillSpec.duration then skillSpec.duration else 0.75
			sAny.counterShieldUntil = now + dur
			session.parryUntil = math.max(session.parryUntil or 0, now + dur)
			local endT = cdSvc.commitPostUse(player, skillUid, effCd)
			session.skillCooldowns[key] = if endT > 0 then (now + effCd) else 0
			pds.notify(player, "COUNTER SHIELD ACTIVE!", col)
			fireFeedback(hrp.Position, CombatConfig.SPATIAL_VFX_RADIUS, { kind = "ParryStance", position = hrp.Position, color = col }, { player })
			pds.syncClient(player)
			return
		elseif behavior == "SureHitTeleport" then
			local desiredDelta = targetPos - hrp.Position
			if desiredDelta.Magnitude > specRange then desiredDelta = desiredDelta.Unit * specRange end
			local dest = raycastClampDest(char, hrp.Position, desiredDelta)
			if deps.LoadoutExclusivityService.isInCombat(session :: any) and (CombatService.isPositionInSafeZone(dest) ~= CombatService.isPositionInSafeZone(hrp.Position)) then
				cdSvc.cancelUse(player, skillUid)
				pds.notify(player, "Cannot blink across a Safe Zone boundary during combat!", Color3.fromRGB(217, 132, 132))
				pds.syncClient(player)
				return
			end
			fireFeedback(hrp.Position, CombatConfig.SPATIAL_VFX_RADIUS, { kind = "DodgeFlash", position = hrp.Position }, { player })
			char:PivotTo(CFrame.new(dest, dest + aimDir))
			fireFeedback(dest, CombatConfig.SPATIAL_VFX_RADIUS, { kind = "DodgeFlash", position = dest }, { player })
			task.delay(0.15, function()
				if not pds.getSession(player) then return end
				for _, enemy in ipairs(CombatService.findEnemiesInRadius(dest, radius)) do eai.damageEnemy(enemy, player, dmg, masteryKey, isCrit, "SURE-HIT!") end
				for _, pvpTarget in ipairs(CombatService.findPvpTargetsInRadius(player, dest, radius)) do CombatService.applyPvpDamage(player, pvpTarget, pvpDmg, masteryKey, isCrit, isGuardBreak, "SURE-HIT!", false, false, skillPostureChip) end
			end)
			landed = true
		elseif behavior == "ZoneDomain" then
			local zoneDur = math.clamp(if skillSpec and skillSpec.duration then skillSpec.duration else 4.0, 2.0, 6.0)
			local tickInterval = 0.65
			local ticks = math.max(2, math.floor(zoneDur / tickInterval))
			local tickDmg, tickPvpDmg, zonePos = dmg / ticks, pvpDmg / ticks, targetPos
			local zoneRing = Instance.new("Part")
			zoneRing.Name, zoneRing.Shape, zoneRing.Anchored, zoneRing.CanCollide = "TarosDomainZone", Enum.PartType.Cylinder, true, false
			zoneRing.Material, zoneRing.Transparency, zoneRing.Size = Enum.Material.Glass, 0.72, Vector3.new(0.4, radius * 2, radius * 2)
			zoneRing.Color = Color3.fromRGB(math.min(217, math.floor(col.R * 255)), math.min(217, math.floor(col.G * 255)), math.min(217, math.floor(col.B * 255)))
			zoneRing.CFrame = CFrame.new(zonePos.X, math.max(Islands.OCEAN_Y + 0.5, zonePos.Y - 2.0), zonePos.Z) * CFrame.Angles(0, 0, math.rad(90))
			zoneRing.Parent = Workspace
			task.delay(zoneDur + 0.1, function() if zoneRing.Parent then zoneRing:Destroy() end end)
			task.spawn(function()
				for _ = 1, ticks do
					if not zoneRing.Parent then break end
					for _, enemy in ipairs(CombatService.findEnemiesInRadius(zonePos, radius)) do
						eai.damageEnemy(enemy, player, tickDmg, masteryKey, false, nil)
						if enemy.humanoid and not enemy.isBoss and enemy.humanoid.WalkSpeed > 8 then
							local origSpd = enemy.humanoid.WalkSpeed
							enemy.humanoid.WalkSpeed = origSpd * 0.65
							task.delay(0.55, function() if enemy.humanoid and enemy.humanoid.Parent then enemy.humanoid.WalkSpeed = origSpd end end)
						end
					end
					for _, pvpTarget in ipairs(CombatService.findPvpTargetsInRadius(player, zonePos, radius)) do
						CombatService.applyPvpDamage(player, pvpTarget, tickPvpDmg, masteryKey, false, false, nil, false, false, math.max(4, math.floor(skillPostureChip / ticks + 0.5)))
					end
					task.wait(tickInterval)
				end
			end)
			landed = true
		elseif behavior == "LinearDash" then
			local dest = raycastClampDest(char, hrp.Position, aimDir * math.min(specRange, 36))
			char:PivotTo(CFrame.new(dest, dest + aimDir))
			targetPos = dest
			applySkillHitAt(dest, radius, dmg, pvpDmg, if isCrit then "DASH CRIT!" else nil)
		elseif behavior == "PiercingBeam" then
			local beamOrigin, hitSet = hrp.Position, {}
			-- Raycast wall-occlusion so beams stop at solid walls
			local beamRp = RaycastParams.new()
			beamRp.FilterType = Enum.RaycastFilterType.Exclude
			local beamExclude: { Instance } = { char }
			local enemiesFolder = if type(eai.getEnemiesFolder) == "function" then eai.getEnemiesFolder() else nil
			if enemiesFolder then table.insert(beamExclude, enemiesFolder) end
			for _, otherPlr in ipairs(Players:GetPlayers()) do
				if otherPlr ~= player and otherPlr.Character then
					table.insert(beamExclude, otherPlr.Character)
				end
			end
			beamRp.FilterDescendantsInstances = beamExclude
			local wallHit = Workspace:Raycast(beamOrigin, aimDir * specRange, beamRp)
			local effBeamRange = if wallHit then (wallHit.Position - beamOrigin).Magnitude else specRange
			targetPos = beamOrigin + aimDir * effBeamRange
			for _, enemy in ipairs(CombatService.findEnemiesInRadius(beamOrigin + aimDir * (effBeamRange * 0.5), effBeamRange * 0.5 + radius)) do
				local proj = (enemy.root.Position - beamOrigin):Dot(aimDir)
				if proj >= 0 and proj <= effBeamRange then
					local closest = beamOrigin + aimDir * proj
					local enemyIgnore: { Instance } = { char }
					if enemy.model then table.insert(enemyIgnore, enemy.model) end
					if (enemy.root.Position - closest).Magnitude <= radius and not hitSet[enemy] and hasClearLineOfSight(beamOrigin, enemy.root.Position, enemyIgnore) then
						hitSet[enemy], landed = true, true
						eai.damageEnemy(enemy, player, dmg, masteryKey, isCrit, "BEAM!")
					end
				end
			end
			for _, pvpTarget in ipairs(CombatService.findPvpTargetsInRadius(player, beamOrigin + aimDir * (effBeamRange * 0.5), effBeamRange * 0.5 + radius)) do
				local oChar = pvpTarget.Character
				local oHrp = oChar and oChar:FindFirstChild("HumanoidRootPart") :: BasePart?
				if oChar and oHrp then
					local proj = (oHrp.Position - beamOrigin):Dot(aimDir)
					if proj >= 0 and proj <= effBeamRange and (oHrp.Position - (beamOrigin + aimDir * proj)).Magnitude <= radius and hasClearLineOfSight(beamOrigin, oHrp.Position, { char, oChar }) then
						if CombatService.applyPvpDamage(player, pvpTarget, pvpDmg, masteryKey, isCrit, isGuardBreak, "BEAM!", false, false, skillPostureChip) then landed = true end
					end
				end
			end
		elseif behavior == "AoEBurst" then
			local burstOrigin = hrp.Position
			if typeof(payload.targetPos) == "Vector3" and (payload.targetPos - hrp.Position).Magnitude <= math.min(specRange, 18) then
				burstOrigin = targetPos
			end
			targetPos = burstOrigin
			applySkillHitAt(burstOrigin, radius, dmg, pvpDmg, "BURST!")
		else
			applySkillHitAt(targetPos, radius, dmg, pvpDmg, if behavior == "GiantFinisher" then "GIANT HEAVY!" elseif behavior == "GrabSlam" then "SLAM!" else nil)
		end

		if landed then
			deps.LoadoutExclusivityService.tagCombat(session :: any)
			pds.recordMoveProficiency(player, masteryKey .. ":" .. key, 2.5)
			CombatService.addFury(player, sAny, if session.beastTransformed then 10 else 8)
			if sAgg.lifestealPct > 0 then hum.Health = math.min(hum.MaxHealth, hum.Health + dmg * sAgg.lifestealPct) end
		end
		local skillEndT = cdSvc.commitPostUse(player, skillUid, effCd)
		session.skillCooldowns[key] = if skillEndT > 0 then (now + effCd) else 0
		local castPowerId: string? = if slot == 2 and herbDef then herbDef.id elseif slot == 4 and typeof(session.profile.activePathwayId) == "string" then session.profile.activePathwayId else nil
		fireHooks(setPieceHooks, "SkillCast", player, { key = key, slot = slot, powerId = castPowerId, behavior = behavior, origin = hrp.Position, aimDir = aimDir, targetPos = targetPos, landed = landed, hp = hum.Health, maxHp = hum.MaxHealth, energy = session.energy })
		fireFeedback(hrp.Position, CombatConfig.SPATIAL_VFX_RADIUS, { kind = "PathwaySkill", skillKey = key, origin = hrp.Position, targetPos = targetPos, radius = radius, color = col }, { player })
		pds.syncClient(player)
	end
end

function CombatService.cleanupPlayer(player: Player)
	end

function CombatService.init(serviceDeps: CombatDeps)
	deps = serviceDeps
	if initialized then return end
	initialized = true
	local okEv, ev = pcall(Remotes.getUnreliableEvent, "VfxPulseUnreliable")
	if okEv then vfxPulseRemote = ev end
	Remotes.getEvent("CombatAction").OnServerEvent:Connect(function(player: Player, payload: any)
		if not RemoteSanitizer.checkRateLimit("CombatAction", player.UserId, 24, 1.0) then return end
		if not RemoteSanitizer.assertSafeTable(payload, 2, 16) then return end
		CombatService.processCombatAction(player, payload, false)
	end)
end

return CombatService
