--!strict
-- Combat Service (Split < 1,100 LOC)
-- Companion modules: CombatDamagePipeline.luau, CombatLineOfEffect.luau, SkillPhaseSpatialDispatch.luau.
-- Enforces: forensic PvP/PvE envelope, castSeqId feint cancel (8 Energy, strips hyperarmor before releaseInUseLock),
-- dual-height hasLineOfEffect wall raycasts, <=18-stud parry reflection, moving-target firearm decay,
-- 936/936 SkillPhaseExecutor moves + StatusTagLedger reactions, and direct tagPvpCombat / tagPveCombat.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CombatConfig = require(Shared:WaitForChild("CombatConfig"))
local CombatStyleRegistry = require(Shared:WaitForChild("CombatStyleRegistry"))
local StatConfig = require(Shared:WaitForChild("StatConfig"))
local EquipmentStatAggregator = require(Shared:WaitForChild("EquipmentStatAggregator"))
local WeaponsCatalog = require(Shared:WaitForChild("WeaponsCatalog"))
local HarborGrappleConfig = require(Shared:WaitForChild("HarborGrappleConfig"))
local Herbs = Shared:WaitForChild("Herbs")
local SpiritHerbTypes = require(Herbs:WaitForChild("SpiritHerbTypes"))
local SpiritHerbRegistry = require(Herbs:WaitForChild("SpiritHerbRegistry"))
local PathwaysFolder = Shared:WaitForChild("Pathways")
local PathwayRegistry = require(PathwaysFolder:WaitForChild("PathwayRegistry"))
local RaceRegistry = require(Shared:WaitForChild("RaceRegistry"))
local CooldownConfig = require(Shared:WaitForChild("CooldownConfig"))
local CooldownCalculator = require(Shared:WaitForChild("CooldownCalculator"))
local DevArsenalConfig = require(Shared:WaitForChild("DevArsenalConfig"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local RemoteSanitizer = require(Shared:WaitForChild("RemoteSanitizer"))
local MoveAwakeningConfig = require(Shared:WaitForChild("MoveAwakeningConfig"))
local SkillPhaseExecutor = require(Shared:WaitForChild("SkillPhaseExecutor"))
local WeaponSkillSpecs = require(Shared:WaitForChild("WeaponSkillSpecs"))

local CombatDamagePipeline = require(script.Parent:WaitForChild("CombatDamagePipeline"))
local CombatLineOfEffect = require(script.Parent:WaitForChild("CombatLineOfEffect"))
local SkillPhaseSpatialDispatch = require(script.Parent:WaitForChild("SkillPhaseSpatialDispatch"))

export type CombatDeps = {
	PlayerDataService: any,
	EnemyAIServer: any,
	AbilityCooldownService: any,
	PresenceSuppressionService: any,
	PhenomenaClockService: any,
	DeveloperArsenalService: any,
	LoadoutExclusivityService: any,
	AdminRBACService: any,
	TitleService: any,
	BeastRigBuilder: any,
	AllyService: any?,
	SeaDangerService: any?,
	LagCompService: any?,
	SocialCodexService: any?,
	WorldBuilder: any?,
	SparringAndPresetsService: any?,
	MeleeDepthService: any?,
	SynchronizedCutsceneService: any?,
}

export type MeleeHook = (event: string, attacker: Player, ctx: { [string]: any }) -> ()
export type SetPieceHook = (event: string, actor: Player, ctx: { [string]: any }) -> ()

local CombatService = {}
CombatService.FEINT_ENERGY_COST = 8

local deps: CombatDeps
local initialized = false
local meleeHooks: { MeleeHook } = {}
local setPieceHooks: { SetPieceHook } = {}
local vfxPulseRemote: any = nil
local cachedSparringSvc: any = nil
local cachedMeleeDepthSvc: any = nil
local cachedCutsceneSvc: any = nil
local featureCombatHandler: ((Player, any, string, any) -> boolean)? = nil

local RARITY_TIER_MAP: { [string]: number } = { Common = 1, Uncommon = 2, Rare = 3, Legendary = 4, Mythical = 5 }
local function resolveRarityTier(rarity: string?): number return if type(rarity) == "string" then (RARITY_TIER_MAP[rarity] or 1) else 1 end

local function resolveWeaponSpecStats(wpn: WeaponsCatalog.WeaponDef, ws: WeaponSkillSpecs.WeaponMoveSpec): (number, number, number)
	local dmgRatioSum, maxRange, maxRadius = 0, 20, 12
	for _, ph in ipairs(ws.phases) do
		if type(ph.dmgRatio) == "number" then
			dmgRatioSum += ph.dmgRatio
		end
		if type(ph.range) == "number" and ph.range > maxRange then maxRange = ph.range end
		if type(ph.radius) == "number" and ph.radius > maxRadius then maxRadius = ph.radius end
	end
	local keyScale = if ws.key == "X" then 2.15 else 1.55
	local basePower = math.max(24, wpn.baseDamage * keyScale * math.clamp(if dmgRatioSum > 0 then dmgRatioSum else 1.0, 0.85, 1.35))
	return basePower, maxRange, maxRadius
end

local function lazyServerMod(override: any?, cached: any?, name: string): any
	if override then return override end
	if cached then return cached end
	local mod = script and script.Parent and script.Parent:FindFirstChild(name)
	if mod then
		local ok, loaded = pcall(require, mod)
		if ok then return loaded end
	end
	return nil
end

local function getSparringService(): any
	cachedSparringSvc = lazyServerMod(deps and deps.SparringAndPresetsService, cachedSparringSvc, "SparringAndPresetsService")
	return cachedSparringSvc
end
local function getMeleeDepthService(): any
	cachedMeleeDepthSvc = lazyServerMod(deps and deps.MeleeDepthService, cachedMeleeDepthSvc, "MeleeDepthService")
	return cachedMeleeDepthSvc
end
local function getCutsceneService(): any
	cachedCutsceneSvc = lazyServerMod(deps and deps.SynchronizedCutsceneService, cachedCutsceneSvc, "SynchronizedCutsceneService")
	return cachedCutsceneSvc
end

local function fireHooks(list: { (string, Player, { [string]: any }) -> () }, event: string, player: Player, ctx: { [string]: any })
	for _, fn in ipairs(list) do
		pcall(fn, event, player, ctx)
	end
end

local function fireFeedback(pos: Vector3, radius: number, payload: { [string]: any }, alwaysInclude: { Player }?) CombatLineOfEffect.fireFeedback(deps.EnemyAIServer, vfxPulseRemote, pos, radius, payload, alwaysInclude) end

function CombatService.registerMeleeHook(hook: MeleeHook) table.insert(meleeHooks, hook) end
function CombatService.registerSetPieceHook(hook: SetPieceHook) table.insert(setPieceHooks, hook) end

function CombatService.addBuff(player: Player, buffStat: string, durationSec: number)
	if not deps or not deps.PlayerDataService then return end
	local session = deps.PlayerDataService.getSession(player)
	if not session then return end
	local sAny = session :: any
	local now = os.clock()
	local dur = math.clamp(durationSec, 0.25, 10.0)
	if type(sAny.activeBuffs) ~= "table" then sAny.activeBuffs = {} end
	sAny.activeBuffs[buffStat] = now + dur
	if buffStat == "counter_riposte" or buffStat == "directional_riposte" then
		local rDur = math.min(dur, 0.85)
		sAny.counterShieldUntil = math.max(sAny.counterShieldUntil or 0, now + rDur)
		session.parryUntil = math.max(session.parryUntil or 0, now + rDur)
	elseif buffStat == "ash_shield" or buffStat == "ash_shield_rebirth" then
		sAny.activeBuffDr = math.max(sAny.activeBuffDr or 0, 0.25)
		sAny.activeBuffDrUntil = math.max(sAny.activeBuffDrUntil or 0, now + dur)
	else
		sAny.activeBuffDr = math.max(sAny.activeBuffDr or 0, 0.12)
		sAny.activeBuffDrUntil = math.max(sAny.activeBuffDrUntil or 0, now + dur)
	end
	player:SetAttribute("ActiveBuff", buffStat)
end

function CombatService.notifyPlayerDamaged(target: Player, amount: number, source: any?)
	local hum = target.Character and target.Character:FindFirstChildOfClass("Humanoid")
	local curHp = if hum then hum.Health else nil
	local maxHp = if hum then hum.MaxHealth else nil
	fireHooks(setPieceHooks, "Damaged", target, { source = source, amount = amount, hp = curHp, maxHp = maxHp, isLethal = curHp ~= nil and curHp <= 0 })
end

function CombatService.isNearPosition(player: Player, targetPos: Vector3, maxRadius: number): boolean return CombatLineOfEffect.isNearPosition(player, targetPos, maxRadius) end
function CombatService.isNearIslandArea(player: Player, islandIndex: number): boolean return CombatLineOfEffect.isNearIslandArea(player, islandIndex) end
function CombatService.isPositionInSafeZone(pos: Vector3): boolean return CombatLineOfEffect.isPositionInSafeZone(pos) end
function CombatService.isPlayerInSafeZone(target: Player): boolean return CombatLineOfEffect.isPlayerInSafeZone(target) end
function CombatService.canPvpDamage(attacker: Player, target: Player): boolean return CombatLineOfEffect.canPvpDamage(attacker, target, getSparringService(), deps.SocialCodexService, deps.AllyService) end
function CombatService.findEnemiesInRadius(origin: Vector3, radius: number): { any } return CombatLineOfEffect.findEnemiesInRadius(deps.EnemyAIServer, origin, radius) end
function CombatService.findPvpTargetsInRadius(attacker: Player, origin: Vector3, radius: number): { Player }
	return CombatLineOfEffect.findPvpTargetsInRadius(attacker, origin, radius, deps.LagCompService, CombatService.canPvpDamage, getSparringService())
end

function CombatService.setPlayerFlying(player: Player, session: any, flying: boolean, speed: number?)
	local sAny = session :: any
	sAny.isFlying = flying
	player:SetAttribute("IsFlying", flying)
	player:SetAttribute("BaseFlightSpeed", if flying then math.max(0, speed or 0) else 0)
end

function CombatService.getPassiveMods(session: any) return CombatDamagePipeline.getPassiveMods(session) end
function CombatService.getFury(session: any): number
	if typeof(session.furyMeter) ~= "number" then session.furyMeter = 50 end
	return session.furyMeter
end
local function syncBeastMeterAttrs(player: Player, ms: any)
	if type(ms) ~= "table" then return end
	local m: any = ms
	player:SetAttribute("AmberMeter", math.floor((tonumber(m.amberMeter) or 0) + 0.5))
	player:SetAttribute("CrimsonFury", math.floor((tonumber(m.crimsonFury) or 0) + 0.5))
end

function CombatService.addFury(player: Player, session: any, amount: number)
	local nextVal = math.clamp(CombatService.getFury(session) + amount, 0, 100)
	session.furyMeter = nextVal
	player:SetAttribute("FuryMeter", math.floor(nextVal + 0.5))
	local char = player.Character
	if char and deps and deps.BeastRigBuilder and type(deps.BeastRigBuilder.addCrimsonFury) == "function" then
		local okM, ms = pcall(deps.BeastRigBuilder.addCrimsonFury, char, amount)
		if okM then syncBeastMeterAttrs(player, ms) end
	end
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
	if okSup and supState and supState.active then return tonumber(supState.cooldownPenalty) or 0 end
	return 0
end

function CombatService.syncSwimBonusAttr(player: Player, session: any)
	local p = session.profile :: any
	local raceDef = RaceRegistry.get(p.raceId or p.lineageId)
	local pMods = CombatDamagePipeline.getPassiveMods(session)
	player:SetAttribute("SwimBonus", (raceDef.swimBonus or 0) + pMods.swimBonus)
end

function CombatService.applyKnockback(enemy: any, origin: Vector3, speed: number)
	if not enemy or not enemy.root or enemy.isBoss or enemy.root.Anchored then return end
	CombatLineOfEffect.applyDeckSafeKnockdown(enemy.root, enemy.humanoid, origin, speed, 0.22)
end

function CombatService.applyExtraEquipmentStats(player: Player, session: any)
	CombatLineOfEffect.applyExtraEquipmentStats(player, session, StatConfig, RaceRegistry, EquipmentStatAggregator, CombatConfig, deps.PhenomenaClockService.getSnapshot().isNight)
end

function CombatService.computeAdditiveDamageMult(player: Player, session: any, hum: Humanoid, derived: StatConfig.DerivedCombatStats, isHerbOrPathway: boolean, slot: number): (number, number)
	return CombatDamagePipeline.computeAdditiveDamageMult(session, hum, derived, isHerbOrPathway, slot, getDuoResonanceState(player).totalBonus)
end

function CombatService.computeSplitDamageMults(
	player: Player,
	session: any,
	hum: Humanoid,
	derived: StatConfig.DerivedCombatStats,
	isHerbOrPathway: boolean,
	slot: number,
	masteryKey: string,
	moveKey: string,
	temperWeaponId: string?
): (number, number, number)
	return CombatDamagePipeline.computeSplitDamageMults(session, hum, derived, isHerbOrPathway, slot, masteryKey, moveKey, temperWeaponId, getDuoResonanceState(player).totalBonus)
end

function CombatService.applyPvpDamage(
	attacker: Player,
	target: Player,
	rawDamage: number,
	_masteryKey: string,
	isCrit: boolean,
	isGuardBreak: boolean,
	label: string?,
	auraRatioCheck: boolean?,
	isPowerBomb: boolean?,
	postureChip: number?,
	isDot: boolean?
): boolean
	if not CombatService.canPvpDamage(attacker, target) then return false end
	local pds, cdSvc, eai = deps.PlayerDataService, deps.AbilityCooldownService, deps.EnemyAIServer
	local aSession, tSession = pds.getSession(attacker), pds.getSession(target)
	local aHum = attacker.Character and attacker.Character:FindFirstChildOfClass("Humanoid")
	local aHrp = attacker.Character and attacker.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local tHum = target.Character and target.Character:FindFirstChildOfClass("Humanoid")
	local tHrp = target.Character and target.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not aSession or not tSession or not tHum or tHum.Health <= 0 or not tHrp then return false end

	local now = os.clock()
	local spar = getSparringService()
	local isSpar = false
	if spar ~= nil and type(spar.areSparringOpponents) == "function" then
		local areSparring: (number, number) -> boolean = spar.areSparringOpponents
		isSpar = areSparring(attacker.UserId, target.UserId) == true
	end
	local function applySparSafeDamage(hum: Humanoid, amt: number, winner: Player, loser: Player): boolean
		if isSpar and amt >= hum.Health then
			hum:TakeDamage(math.max(0, hum.Health - 1))
			if spar and type(spar.finishMatchForKnockout) == "function" then pcall(spar.finishMatchForKnockout, winner.UserId, loser.UserId) end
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

	-- Grab DR (75%) / Trial Cutscene immunity (100%)
	local isGrabbed = tAny.isGrabbed == true
	local inCutscene = tAny.inTrialCutscene == true
	pvpDmg = CombatDamagePipeline.applyGrabOrCutsceneDr(pvpDmg, isGrabbed, inCutscene)
	if pvpDmg <= 0 then return false end

	-- 1. CounterShield reflect (clamped <= 18 studs)
	if now < (tAny.counterShieldUntil or 0) then
		tAny.counterShieldUntil = 0
		if aHum and aHum.Health > 0 and CombatDamagePipeline.canReflectParry(if aHrp then aHrp.Position else nil, tHrp.Position) then applySparSafeDamage(aHum, math.max(1, math.floor(pvpDmg * 0.55 + 0.5)), target, attacker) end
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
	if not isDot and activeFruit and activeFruit.family == "Elemental" and not aSession.auraActive and tSession.profile.level >= aSession.profile.level and (tAny.elementalBar or 0) >= 1 and now >= (tSession.stunUntil or 0) then
		tAny.elementalBar = math.max(0, (tAny.elementalBar or 1) - 1)
		tAny.elementalLastChipTime = now
		fireFeedback(tHrp.Position, CombatConfig.SPATIAL_VFX_RADIUS, { kind = "DodgeFlash", position = tHrp.Position }, { attacker, target })
		pds.notify(target, string.format("ELEMENTAL REFLEX! (%d left)", tAny.elementalBar), activeFruit.color)
		return false
	end

	-- 3. Dodge i-Frames & P12 Mist Decoy Redirect
	if not isDot and now < (tSession.iframeUntil or 0) then
		fireFeedback(tHrp.Position, CombatConfig.SPATIAL_VFX_RADIUS, { kind = "DodgeFlash", position = tHrp.Position }, { attacker, target })
		return false
	end
	if not isDot and SkillPhaseSpatialDispatch.tryRedirectToDecoy(target, attacker, pvpDmg) then
		pds.notify(target, "DECOY REDIRECT!", Color3.fromRGB(168, 198, 214))
		pds.notify(attacker, "Hit a Mist Decoy!", Color3.fromRGB(198, 178, 148))
		return false
	end

	-- 4. Foresight Instinct
	if not isDot and (tSession.foresightActive or inForesightGrace) and tSession.foresightDodges > 0 then
		if isGuardBreak then
			tSession.foresightActive, tSession.foresightDodges, tAny.foresightLockedUntil = false, 0, now + 4.0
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

	-- 5. Critical Parry (R) — clamped <= 18 studs for reflection damage
	if not isDot and not isGuardBreak and not inParryWhiff and now <= (tSession.parryUntil or 0) then
		tSession.parryUntil, tAny.parryWhiffUntil = 0, 0
		local pEnd = cdSvc.commitPostUse(target, "Footwork_Parry", CombatConfig.PARRY_RESET_COOLDOWN_SEC)
		tSession.parryCooldownUntil = if pEnd > 0 then (now + CombatConfig.PARRY_RESET_COOLDOWN_SEC) else 0
		tSession.profile.parriesLanded = (tSession.profile.parriesLanded or 0) + 1
		local canReflect = CombatDamagePipeline.canReflectParry(if aHrp then aHrp.Position else nil, tHrp.Position)
		if canReflect and aHum and aHum.Health > 0 then
			applySparSafeDamage(aHum, math.max(1, math.floor(pvpDmg * CombatConfig.PARRY_REFLECT_RATIO + 0.5)), target, attacker)
			aSession.stunUntil = math.max(aSession.stunUntil or 0, now + CombatConfig.PARRY_STAGGER_SEC * 0.75)
		end
		fireFeedback(tHrp.Position, CombatConfig.SPATIAL_VFX_RADIUS, { kind = "ParryFlash", position = tHrp.Position }, { attacker, target })
		fireHooks(meleeHooks, "ParryDeflect", target, { attacker = attacker, reflectDmg = if canReflect then pvpDmg * CombatConfig.PARRY_REFLECT_RATIO else 0 })
		pds.notify(target, "CRITICAL PARRY!", Color3.fromRGB(217, 198, 96))
		pds.syncClient(target)
		return false
	end

	-- 6. HoldBlock & Posture
	if not isDot and tAny.blocking == true and not isGuardBreak and now >= (tAny.guardBrokenUntil or 0) and now >= (tSession.stunUntil or 0) then
		local tPostureMax = math.floor(CombatConfig.HOLD_BLOCK_POSTURE_MAX * (1 + tAgg.postureMaxMult) + 0.5)
		local postureMult = (if inParryWhiff then 1.2 else 1.0) * tAgg.postureTakenMult * (1 + aAgg.postureChipPct / 100)
		local baseChip = if typeof(postureChip) == "number" and postureChip > 0 then postureChip else CombatConfig.FRAME_DATA.M1.postureChip
		tAny.posture, tAny.lastPostureHitTime = (tAny.posture or 0) + baseChip * postureMult, now
		if tAny.posture >= tPostureMax then
			tAny.posture, tAny.blocking, tAny.guardBrokenUntil = 0, false, now + CombatConfig.GUARD_BREAK_STAGGER_SEC
			tSession.stunUntil = math.max(tSession.stunUntil or 0, now + CombatConfig.GUARD_BREAK_STAGGER_SEC)
			pds.notify(target, "GUARD BROKEN! (Staggered 1.4s)", Color3.fromRGB(217, 56, 62))
			fireFeedback(tHrp.Position, CombatConfig.SPATIAL_VFX_RADIUS, { kind = "BufferedStun", position = tHrp.Position, duration = CombatConfig.GUARD_BREAK_STAGGER_SEC }, { attacker, target })
			fireHooks(meleeHooks, "GuardBreak", attacker, { target = target })
		else
			applySparSafeDamage(tHum, math.max(1, math.floor(pvpDmg * 0.10 + 0.5)), attacker, target)
			deps.LoadoutExclusivityService.tagCombat(aSession :: any)
			deps.LoadoutExclusivityService.tagCombat(tSession :: any)
			CombatDamagePipeline.tagPvpCombat(pds, attacker)
			CombatDamagePipeline.tagPvpCombat(pds, target)
			pds.notify(target, string.format("BLOCKED (%d/%d posture)", math.floor(tAny.posture), tPostureMax), Color3.fromRGB(194, 208, 217))
			pds.syncClient(target)
			return true
		end
	end

	-- 7. Mitigated PvP Damage (combineActiveDr + Beast DR + multi-hit decay + 65%/85%/3% caps)
	if (now - (tAny.lastMultiHitAt or 0)) > CombatConfig.COMBO_WINDOW_SEC then tAny.multiHitCount = 0 end
	tAny.multiHitCount, tAny.lastMultiHitAt = (tAny.multiHitCount or 0) + 1, now
	local multiHitWeight = CombatDamagePipeline.computeMultiHitDecayWeight(tAny.multiHitCount, math.max(tAny.multiHitCount, CombatDamagePipeline.MULTIHIT_FULL_TICKS), false)
	local auraDr = if tSession.auraActive then (CombatConfig.AURA_BASE_DR + tSession.profile.auraStage * 0.03) else 0
	local getBeastDrFn: ((Model, boolean) -> number)? = if deps.BeastRigBuilder and type(deps.BeastRigBuilder.getActiveDamageReduction) == "function" then deps.BeastRigBuilder.getActiveDamageReduction else nil
	local beastDr = if getBeastDrFn and target.Character then getBeastDrFn(target.Character, true) else 0
	local buffDr = if now < (tAny.activeBuffDrUntil or 0) then (tAny.activeBuffDr or 0) else 0
	local cutSvc = getCutsceneService()
	local getCutDrFn: ((any) -> number)? = if cutSvc and type(cutSvc.getExternalDr) == "function" then cutSvc.getExternalDr else nil
	local cutDr = if getCutDrFn then getCutDrFn(target) else 0
	local passiveDr = tAgg.passiveDr + CombatDamagePipeline.getPassiveMods(tSession).drBonus
	local combinedDr = math.max(cutDr, CombatDamagePipeline.combineActiveDr(passiveDr, math.min(0.642, auraDr + beastDr + buffDr)))
	local mitigated = math.max(1, math.floor(pvpDmg * multiHitWeight * (1 - combinedDr) + 0.5))
	if isDot then
		mitigated = math.max(1, math.floor(CombatDamagePipeline.clampPvpDotTick(mitigated, tHum.MaxHealth) + 0.5))
	else
		mitigated = CombatDamagePipeline.applyPvpEnvelopeCaps(target.UserId, mitigated, tHum.MaxHealth, now)
	end
	if inParryWhiff then
		tAny.posture, tAny.lastPostureHitTime = math.min(CombatConfig.HOLD_BLOCK_POSTURE_MAX, (tAny.posture or 0) + 18 * 1.2), now
	end
	local sparEndedByKo = false
	if not isSpar and mitigated >= tHum.Health and SkillPhaseSpatialDispatch.consumeAshRebirth(target, tHum) then
		tSession.iframeUntil = math.max(tSession.iframeUntil or 0, now + 0.75)
		pds.notify(target, "ASH REBIRTH! (25% HP restored)", Color3.fromRGB(214, 152, 92))
		fireFeedback(tHrp.Position, CombatConfig.SPATIAL_VFX_RADIUS, { kind = "ImpactBurst", position = tHrp.Position, color = Color3.fromRGB(214, 152, 92) }, { attacker, target })
	else
		sparEndedByKo = applySparSafeDamage(tHum, mitigated, attacker, target)
	end
	if tSession.beastTransformed and target.Character and deps.BeastRigBuilder and type(deps.BeastRigBuilder.applyBeastDamageDrain) == "function" then
		pcall(deps.BeastRigBuilder.applyBeastDamageDrain, target.Character, math.min(18, (mitigated / math.max(1, tHum.MaxHealth)) * 45), isCrit)
	end
	fireHooks(setPieceHooks, "Damaged", target, { attacker = attacker, amount = mitigated, isCrit = isCrit, hp = tHum.Health, maxHp = tHum.MaxHealth, isLethal = (not isSpar and tHum.Health <= 0) })
	tAny.lastDamageTakenAt = now
	deps.LoadoutExclusivityService.tagCombat(aSession :: any)
	deps.LoadoutExclusivityService.tagCombat(tSession :: any)
	CombatDamagePipeline.tagPvpCombat(pds, attacker)
	CombatDamagePipeline.tagPvpCombat(pds, target)

	if not isSpar and tHum.Health <= 0 then
		tAny.lastDeathWasPvp = true
		if attacker.Character and deps.BeastRigBuilder and type(deps.BeastRigBuilder.onPvpKillRefill) == "function" then
			pcall(deps.BeastRigBuilder.onPvpKillRefill, attacker.Character, aSession.profile.level or 1, tSession.profile.level or 1)
		end
		if deps.SocialCodexService and type(deps.SocialCodexService.onPvpKill) == "function" then
			local onKill: (Player, Player) -> () = deps.SocialCodexService.onPvpKill
			onKill(attacker, target)
		end
		fireHooks(setPieceHooks, "PvpKill", attacker, { target = target, amount = mitigated })
	end
	if not sparEndedByKo and tAgg.reflectPct > 0 and aHum and aHum.Health > 0 then applySparSafeDamage(aHum, math.max(1, math.floor(mitigated * tAgg.reflectPct + 0.5)), target, attacker) end

	local function interruptCast(stunDur: number)
		if target.Character and deps.BeastRigBuilder and type(deps.BeastRigBuilder.getMeterState) == "function" then
			local okSt, st = pcall(deps.BeastRigBuilder.getMeterState, target.Character)
			if okSt and type(st) == "table" and (st :: any).stunImmune == true then return end
		end
		if tAny.activeCastingUid and cdSvc.isInUse(target, tAny.activeCastingUid) then
			cdSvc.commitInterruptGrace(target, tAny.activeCastingUid, tAny.activeCastingEffCd or 4.0)
			tAny.activeCastingUid = nil
		end
		if (now - (tAny.lastHitstunTime or 0)) > CombatConfig.HITSTUN_RESET_WINDOW_SEC then tAny.hitstunComboCount = 0 end
		tAny.lastHitstunTime, tAny.hitstunComboCount = now, (tAny.hitstunComboCount or 0) + 1
		local effectiveStun = CombatDamagePipeline.computePvpStunDuration(stunDur, tAny.hitstunComboCount)
		tSession.stunUntil = math.max(tSession.stunUntil or 0, now + effectiveStun)
		fireFeedback(tHrp.Position, CombatConfig.SPATIAL_VFX_RADIUS, { kind = "BufferedStun", position = tHrp.Position, duration = effectiveStun }, { attacker, target })
	end
	if isPowerBomb or isGuardBreak then
		if isGuardBreak then tAny.blocking = false end
		interruptCast(if isPowerBomb then CombatConfig.BUFFERED_STUN_SEC else 0.65)
	elseif auraRatioCheck then
		local aAura, tAura = aSession.profile.aura or 0, math.max(1, tSession.profile.aura or 0)
		if aAura >= tAura * 1.5 or aSession.profile.level >= tSession.profile.level + 25 then interruptCast(CombatConfig.CONQUEROR_STAGGER_SEC * 0.6) end
	end

	eai.fireCombatFeedbackNearby(
		tHrp.Position,
		CombatConfig.SPATIAL_DMG_RADIUS,
		{ kind = "DamageNumber", position = tHrp.Position + Vector3.new(0, 2.5, 0), amount = mitigated, isCrit = isCrit, label = label or (if isCrit then "PVP CRIT" else nil) },
		{ attacker, target }
	)
	fireHooks(setPieceHooks, "PvpHit", attacker, { target = target, amount = mitigated, isCrit = isCrit })
	return true
end

function CombatService.setFeatureCombatHandler(fn: (Player, any, string, any) -> boolean) featureCombatHandler = fn end
function CombatService.handleFeatureCombat(player: Player, session: any, action: string, payload: any): boolean return if featureCombatHandler then featureCombatHandler(player, session, action, payload) else false end

function CombatService.processCombatAction(player: Player, payload: any, isBufferedReplay: boolean?)
	if typeof(payload) ~= "table" then return end
	local pds, cdSvc, eai = deps.PlayerDataService, deps.AbilityCooldownService, deps.EnemyAIServer
	local session, char = pds.getSession(player), player.Character
	local hum, hrp = char and char:FindFirstChildOfClass("Humanoid"), char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not session or not char or not hum or not hrp or hum.Health <= 0 then return end

	local action, now, sAny = payload.action, os.clock(), session :: any
	local derived, duoState, pMods = StatConfig.computeDerived(session.profile.stats), getDuoResonanceState(player), CombatDamagePipeline.getPassiveMods(session)
	if now < (sAny.devTrueStunUntil or 0) then return end

	local function setBlocking(flag: boolean, sync: boolean)
		sAny.blocking = flag
		player:SetAttribute("IsBlocking", flag)
		char:SetAttribute("IsBlocking", flag)
		if sync then
			CombatService.applyExtraEquipmentStats(player, session)
			pds.syncClient(player)
		end
	end

	if action == "BlockStop" or (action == "HoldBlock" and payload.active == false) then
		if sAny.blocking then setBlocking(false, true) end
		return
	end

	local function resolveActiveSlotItemId(): string
		local s = session.activeHotbarSlot
		return if s == 1
			then (session.profile.activeCombatStyleId or "combat")
			elseif s == 2 then (session.profile.activeHerbId or "none")
			elseif s == 3 then (session.profile.equippedWeapon or "none")
			elseif s == 4 then (session.profile.activePathwayId or "none")
			else "default"
	end
	local function resolveSlotSkillUid(keyStr: string): string return CooldownConfig.forSlotSkill(session.activeHotbarSlot, resolveActiveSlotItemId(), keyStr) end

	if not isBufferedReplay and now < (session.stunUntil or 0) then
		if action == "Dodge" or action == "Parry" or (action == "Skill" and typeof(payload.key) == "string") then
			local queueKey = if action == "Skill" then string.upper(tostring(payload.key)) else action
			local bufferUid = if action == "Dodge" then CooldownConfig.forFootwork("Dodge") elseif action == "Parry" then CooldownConfig.forFootwork("Parry") else resolveSlotSkillUid(queueKey)
			local remAtEnd = cdSvc.getRemainingAtTime(player, bufferUid, cdSvc.getServerTimeNow() + math.max(0, session.stunUntil - now))
			if remAtEnd > CooldownConfig.BUFFER_ALLOWANCE_SEC then
				eai.fireCombatFeedbackNearby(hrp.Position, CombatConfig.SPATIAL_VFX_RADIUS, { kind = "BufferRejected", position = hrp.Position, key = queueKey, remaining = remAtEnd }, { player })
				return
			end
			session.bufferedCounterKey, sAny.bufferedCounterPayload = queueKey, payload
			eai.fireCombatFeedbackNearby(hrp.Position, CombatConfig.SPATIAL_VFX_RADIUS, { kind = "CounterQueued", position = hrp.Position, key = queueKey }, { player })
			local scheduledFor = session.stunUntil
			task.delay(math.max(0.01, session.stunUntil - now), function()
				local live = pds.getSession(player)
				if not live or os.clock() < ((live :: any).devTrueStunUntil or 0) then return end
				local lAny = live :: any
				if live.stunUntil == scheduledFor and live.bufferedCounterKey == queueKey and lAny.bufferedCounterPayload then
					local replay = lAny.bufferedCounterPayload
					live.bufferedCounterKey, lAny.bufferedCounterPayload = nil, nil
					CombatService.processCombatAction(player, replay, true)
				end
			end)
		end
		return
	end

	if (action == "SkillBegin" or action == "Skill" or action == "Parry" or action == "Dodge") and not cdSvc.checkRateLimit(player) then return end

	if action == "SelectHotbar" and typeof(payload.slot) == "number" then
		local prevSlot = session.activeHotbarSlot
		if deps.LoadoutExclusivityService.selectHotbarSlot(session :: any, math.floor(payload.slot)) then
			if prevSlot ~= session.activeHotbarSlot and type(cdSvc.onHotbarUnequip) == "function" then
				local onUnequip: (Player, number) -> () = cdSvc.onHotbarUnequip
				onUnequip(player, prevSlot)
			end
			setBlocking(false, false)
			pds.attachSlot3Model(player)
			CombatService.applyExtraEquipmentStats(player, session)
			pds.syncClient(player)
		end
	elseif action == "Feint" then
		-- castSeqId feint cancel: costs 8 Energy, strips hyperarmor BEFORE releaseInUseLock
		local mds, reqSeq = getMeleeDepthService(), payload.castSeqId
		if reqSeq ~= nil and sAny.castSeqId ~= nil and reqSeq ~= sAny.castSeqId then return end
		if session.energy < CombatService.FEINT_ENERGY_COST then
			pds.notify(player, "Need 8 Energy to feint!", Color3.fromRGB(214, 168, 92))
			return
		end
		if mds and type(mds.tryFeint) == "function" then
			local elapsed, keyHint = math.max(0, now - (session.lastSwingTime or 0)), if typeof(payload.key) == "string" then payload.key else "R"
			-- Strip hyperarmor BEFORE releasing InUseLock
			sAny.hyperArmorActive = false
			player:SetAttribute("HyperArmor", false)
			local tryFeintFn: (number, number, number, string, number?) -> any = mds.tryFeint
			local res = tryFeintFn(player.UserId, elapsed, now, keyHint, sAny.castSeqId)
			if res and res.ok then
				session.energy -= CombatService.FEINT_ENERGY_COST
				sAny.activeCastingUid, sAny.castSeqId, session.lastSwingTime = nil, (sAny.castSeqId or 0) + 1, 0
				pds.syncClient(player)
			end
		end
	elseif action == "SkillBegin" and typeof(payload.key) == "string" then
		local key = string.upper(payload.key)
		local uid = resolveSlotSkillUid(key)
		if not cdSvc.beginUse(player, uid) then return end
		sAny.castSeqId, sAny.activeCastingUid = (sAny.castSeqId or 0) + 1, uid
		sAny.activeCastingEffCd = ((CombatConfig.SKILLS :: any)[key] and (CombatConfig.SKILLS :: any)[key].cooldown) or 4.0
		local token = (sAny.activeCastingToken or 0) + 1
		sAny.activeCastingToken = token
		task.delay(2.5, function()
			local live = pds.getSession(player)
			if live and (live :: any).activeCastingToken == token and (live :: any).activeCastingUid == uid then
				(live :: any).activeCastingUid, (live :: any).hyperArmorActive = nil, false
				cdSvc.cancelUse(player, uid)
			end
		end)
	elseif action == "SprintStart" or action == "SprintStop" then
		local wantSprint = (action == "SprintStart")
		if (wantSprint and session.energy >= CombatConfig.SPRINT_MIN_STAMINA and not session.sprinting) or (not wantSprint and session.sprinting) then
			session.sprinting = wantSprint
			pds.applyDerivedStats(player, false)
			CombatService.applyExtraEquipmentStats(player, session)
			pds.syncClient(player)
		end
	elseif action == "BlockStart" or (action == "HoldBlock" and payload.active == true) then
		if now >= (sAny.guardBrokenUntil or 0) then setBlocking(true, true) end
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
			if now < (sAny.foresightToggleCooldownUntil or 0) then return end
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
				(live :: any).parryWhiffUntil = os.clock() + CombatConfig.PARRY_WHIFF_SEC
				local pEnd = cdSvc.commitPostUse(player, "Footwork_Parry", CombatConfig.PARRY_COOLDOWN_SEC)
				live.parryCooldownUntil = if pEnd > 0 then (os.clock() + CombatConfig.PARRY_COOLDOWN_SEC) else 0
			end
		end)
	elseif action == "Dodge" then
		if session.energy < CombatConfig.DODGE_STAMINA_COST or not cdSvc.beginUse(player, "Footwork_Dodge") then return end
		sAny.blocking = false
		session.energy -= CombatConfig.DODGE_STAMINA_COST
		local dAgg = EquipmentStatAggregator.recalculate(session.profile, nil)
		session.iframeUntil = now + CombatConfig.DODGE_IFRAME_SEC + (if (session.profile :: any).activePassiveId == "nocturne" then 0.35 else 0)
		local effDodgeCd = CooldownCalculator.ComputeEffectiveCooldown({
			baseCooldown = CombatConfig.DODGE_COOLDOWN_SEC,
			flatReductionSeconds = math.max(0, -dAgg.dashCdDelta),
			suppressionPenalty = getSuppressionCdPenalty(player),
			overrideFloorSec = 0.45,
		})
		session.dodgeCooldownUntil = if cdSvc.isDeveloperExempt(player) then 0 else (now + CombatConfig.DODGE_DURATION_SEC + effDodgeCd)
		if SkillPhaseSpatialDispatch.tryTriggerPortalBlink(player, hrp.Position) then pds.notify(player, "PORTAL BLINK!", Color3.fromRGB(142, 188, 214)) end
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
		if (slot == 2 and DevArsenalConfig.isDeveloperFruit(session.profile.activeHerbId)) or (slot == 4 and DevArsenalConfig.isDeveloperPathway(session.profile.activePathwayId)) then
			local aimPos = if typeof(payload.targetPos) == "Vector3" then payload.targetPos elseif typeof(payload.aimPos) == "Vector3" then payload.aimPos else (hrp.Position + hrp.CFrame.LookVector * 14)
			deps.DeveloperArsenalService.handleDevM1(player, session, aimPos, slot == 4)
			return
		end
		local activeStyle = CombatStyleRegistry.get(session.profile.activeCombatStyleId)
		local baseDmg, statMult, masteryKey, swingCol = activeStyle.baseDamage, derived.meleeMult, "melee:" .. activeStyle.id, activeStyle.accentColor
		local styleSpeedMult, temperWeaponId = activeStyle.m1SpeedMult or 1.0, nil :: string?
		local isGunShot, gunDef, gunRange, reachMult, isHerbOrPathway = false, nil :: WeaponsCatalog.WeaponDef?, 95, 1.0, false
		if session.beastTransformed and session.profile.activeHerbId then
			local zp = deps.BeastRigBuilder.getProfile(session.profile.activeHerbId)
			if zp and zp.m1ReachMult then reachMult = zp.m1ReachMult end
		end
		if slot == 2 and session.profile.activeHerbId then
			local f = SpiritHerbRegistry.get(session.profile.activeHerbId)
			if f then
				baseDmg, statMult, masteryKey, swingCol, isHerbOrPathway = 22 * (1 + SpiritHerbRegistry.getM1RarityBonus(f.id)), derived.herbMult, "herb:" .. f.id, f.color, true
			end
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
			if pathDef then
				baseDmg, statMult, masteryKey, swingCol, isHerbOrPathway = 22, derived.pathwayMult, "pathway:" .. pathDef.id, PathwayRegistry.hexToColor3(pathDef.hex[1]), true
			end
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
			if hDef and typeof(hDef.comboHits) == "number" and hDef.comboHits >= 1 then maxComboHits = math.floor(hDef.comboHits) end
		end
		session.comboStep = if now - session.lastSwingTime > CombatConfig.COMBO_WINDOW_SEC then 1 else ((session.comboStep % maxComboHits) + 1)
		session.lastSwingTime = now
		local isPowerBomb = (not isGunShot) and (session.comboStep == maxComboHits)
		local pveBonusMult, pvpBonusMult = CombatService.computeSplitDamageMults(player, session, hum, derived, isHerbOrPathway, slot, masteryKey, "M1", temperWeaponId)
		local isCrit = isPowerBomb or (math.random() < (derived.critChance + pMods.critBonus))
		local comboMult = CombatConfig.COMBO_MULTIPLIERS[session.comboStep] or CombatConfig.COMBO_MULTIPLIERS[#CombatConfig.COMBO_MULTIPLIERS] or 1.55
		local mhDecay = CombatDamagePipeline.computeMultiHitDecayWeight(session.comboStep, maxComboHits, false)
		local coreDmg = baseDmg * statMult * (if isGunShot then 1.0 else (comboMult * mhDecay)) * (if isCrit then derived.critDamageMult else 1.0)
		local dmg, pvpDmg = coreDmg * pveBonusMult, coreDmg * pvpBonusMult

		if isGunShot then
			local rayOrigin = hrp.Position + Vector3.new(0, 1.2, 0)
			local aimDir = hrp.CFrame.LookVector
			if typeof(payload.targetPos) == "Vector3" and (payload.targetPos - rayOrigin).Magnitude > 0.5 then aimDir = (payload.targetPos - rayOrigin).Unit end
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
					eai.damageEnemy(enemy, player, dmg, masteryKey, isCrit, if isCrit then "HEADSHOT!" else nil, false, false)
					CombatDamagePipeline.tagPveCombat(pds, player)
					hitAny = true
				else
					local hitPlayer = Players:GetPlayerFromCharacter(model)
					if hitPlayer and hitPlayer ~= player then
						local oHrp = model:FindFirstChild("HumanoidRootPart") :: BasePart?
						local horizSpeed = if oHrp then Vector3.new(oHrp.AssemblyLinearVelocity.X, 0, oHrp.AssemblyLinearVelocity.Z).Magnitude else 0
						local decay = CombatDamagePipeline.resolveFirearmMovingDecay(hitPlayer.UserId, horizSpeed, now)
						hitAny = CombatService.applyPvpDamage(player, hitPlayer, pvpDmg * decay, masteryKey, isCrit, false, if isCrit then "HEADSHOT!" else nil, false)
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
			eai.damageEnemy(enemy, player, dmg, masteryKey, isCrit, if isPowerBomb then "POWER BOMB!" else nil, not isPowerBomb, isPowerBomb)
			CombatDamagePipeline.tagPveCombat(pds, player)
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
			local recordHeavy: (number, string, number, Vector3) -> () = mds.recordHeavyAttack
			recordHeavy(player.UserId, wCat, now, strikeCenter)
		end
		local hitPvpTargets: { Player } = {}
		local checkClashFn: ((number, number, number) -> any)? = if mds and type(mds.checkClash) == "function" then mds.checkClash else nil
		for _, pvpTarget in ipairs(CombatService.findPvpTargetsInRadius(player, strikeCenter, hitRadius)) do
			if isPowerBomb and checkClashFn then
				local clashRes = checkClashFn(player.UserId, pvpTarget.UserId, now)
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
		if deps.SeaDangerService and type(deps.SeaDangerService.damagePatrolsInRadius) == "function" then
			local dmgPatrols: (Vector3, number, number, Player) -> boolean = deps.SeaDangerService.damagePatrolsInRadius
			if dmgPatrols(strikeCenter, hitRadius, dmg, player) then landed = true end
		end
		if deps.SocialCodexService and type(deps.SocialCodexService.damageDummyInRadius) == "function" then
			local dmgDummy: (Player, Vector3, number, number, boolean, boolean, string?) -> () = deps.SocialCodexService.damageDummyInRadius
			dmgDummy(player, strikeCenter, hitRadius, dmg, isCrit, isPowerBomb, if isPowerBomb then "POWER BOMB!" else nil)
		end
		if landed then
			deps.LoadoutExclusivityService.tagCombat(session :: any)
			pds.recordMoveProficiency(player, masteryKey .. ":M1", if isPowerBomb then 2.5 else 1.0)
			CombatService.addFury(player, sAny, if session.beastTransformed then 5.5 else 3.5)
			if pMods.lifestealPct > 0 then hum.Health = math.min(hum.MaxHealth, hum.Health + dmg * pMods.lifestealPct) end
			local holdingJump, isAirborne = (payload.holdingJump == true) or (hum.Jump == true), (payload.isAirborne == true) or (hum.FloorMaterial == Enum.Material.Air)
			if #hitPvpTargets > 0 then
				for _, hitTarget in ipairs(hitPvpTargets) do
					fireHooks(
						meleeHooks,
						"MeleeHit",
						player,
						{ comboStep = session.comboStep, isPowerBomb = isPowerBomb, dmg = pvpDmg, slot = slot, masteryKey = masteryKey, target = hitTarget, targetId = hitTarget.UserId, holdingJump = holdingJump, isAirborne = isAirborne }
					)
				end
			else
				fireHooks(meleeHooks, "MeleeHit", player, { comboStep = session.comboStep, isPowerBomb = isPowerBomb, dmg = dmg, slot = slot, masteryKey = masteryKey, holdingJump = holdingJump, isAirborne = isAirborne })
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
		if (slot == 2 and DevArsenalConfig.isDeveloperFruit(session.profile.activeHerbId)) or (slot == 4 and DevArsenalConfig.isDeveloperPathway(session.profile.activePathwayId)) then
			deps.DeveloperArsenalService.handleDevSkill(player, session, slot, key, payload, CombatService.setPlayerFlying)
			return
		end
		local activeStyle = CombatStyleRegistry.get(session.profile.activeCombatStyleId)
		local styleMove: CombatStyleRegistry.CombatStyleMove? = nil
		local weaponDef: WeaponsCatalog.WeaponDef? = nil
		local weaponSpec: WeaponSkillSpecs.WeaponMoveSpec? = nil
		local temperWeaponId, col, statMult, masteryKey, isHerbOrPathway = nil :: string?, activeStyle.accentColor, derived.meleeMult, "melee:" .. activeStyle.id, false
		local herbDef: any, skillSpec: any, rarityTier = nil, nil, 1
		local vmCategory: SkillPhaseExecutor.MoveCategory? = nil
		local vmItemId: string? = nil
		local CAT_HERB: SkillPhaseExecutor.MoveCategory = "Herb"
		local CAT_WEAPON: SkillPhaseExecutor.MoveCategory = "Weapon"
		local CAT_PATHWAY: SkillPhaseExecutor.MoveCategory = "Pathway"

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
				rarityTier = resolveRarityTier(f.rarity)
				vmCategory, vmItemId = CAT_HERB, f.id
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
			if session.profile.equippedWeapon == HarborGrappleConfig.id and session.profile.ownedGrapple or (key ~= "Z" and key ~= "X") then
				sAny.activeCastingUid = nil
				cdSvc.cancelUse(player, resolveSlotSkillUid(key))
				return
			end
			local wpn = WeaponsCatalog.getWeapon(session.profile.equippedWeapon)
			weaponDef = wpn
			weaponSpec = WeaponSkillSpecs.getSpec(wpn.id, key)
			rarityTier = resolveRarityTier((wpn :: any).rarity)
			statMult, masteryKey, temperWeaponId, col = (if wpn.category == "Gun" then derived.gunMult else derived.swordMult), "weapon:" .. wpn.id, wpn.id, wpn.bladeColor
			vmCategory, vmItemId = CAT_WEAPON, wpn.id
			local reqWMas = if key == "Z" then (wpn.zMastery or 1) else (wpn.xMastery or 1)
			local curWMas = (session.profile.masteryArchive and session.profile.masteryArchive[masteryKey]) or 1
			if curWMas < reqWMas then
				sAny.activeCastingUid = nil
				cdSvc.cancelUse(player, resolveSlotSkillUid(key))
				pds.notify(player, string.format("Need Mastery %d on %s for [%s]! (Current: %d)", reqWMas, wpn.name, key, curWMas), Color3.fromRGB(217, 168, 92))
				return
			end
		elseif slot == 4 and session.profile.activePathwayId then
			local pathDef = PathwayRegistry.get(session.profile.activePathwayId)
			if pathDef then
				col, statMult, masteryKey, isHerbOrPathway = PathwayRegistry.hexToColor3(pathDef.hex[1]), derived.pathwayMult, "pathway:" .. pathDef.id, true
				rarityTier = resolveRarityTier((pathDef :: any).rarity)
				vmCategory, vmItemId = CAT_PATHWAY, pathDef.id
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
		local rawEnergy = if styleMove then styleMove.energy elseif skillSpec then skillSpec.energy elseif weaponSpec then weaponSpec.energy else (energyCosts[key] or 20)
		local cost = if infEnergy then 0 else math.max(1, math.floor(rawEnergy * sAgg.energyCostMult + 0.5))
		local baseCd = if styleMove then styleMove.cd elseif skillSpec then skillSpec.cd elseif weaponSpec then weaponSpec.cooldown else (cds[key] or 4.0)
		local skillUid = resolveSlotSkillUid(key)
		if not (sAny.activeCastingUid == skillUid and cdSvc.isInUse(player, skillUid)) and not cdSvc.beginUse(player, skillUid) then return end
		if not infEnergy and session.energy < cost then
			sAny.activeCastingUid = nil
			cdSvc.cancelUse(player, skillUid)
			pds.notify(player, "Not enough Blue Energy!", Color3.fromRGB(112, 204, 217))
			return
		end
		local pveBonusMult, pvpBonusMult, profCdMult = CombatService.computeSplitDamageMults(player, session, hum, derived, isHerbOrPathway, slot, masteryKey, key, temperWeaponId)
		if not infEnergy then
			session.energy -= cost
		end
		if sAgg.selfHpCostPct > 0 and hum.Health > 1 then hum.Health = math.max(1, hum.Health - math.floor(hum.Health * sAgg.selfHpCostPct + 0.5)) end
		local effCd = CooldownCalculator.ComputeEffectiveCooldown({
			baseCooldown = baseCd,
			cdrPct = math.clamp(1 - sAgg.cdMult, 0, CooldownConfig.GLOBAL_CDR_CAP),
			skillHasteMult = derived.skillHasteMult,
			proficiencyCdMult = profCdMult,
			duoHasteMult = math.max(0.76, 1.0 - duoState.totalBonus),
			suppressionPenalty = getSuppressionCdPenalty(player),
			isUltimate = CooldownConfig.isUltimateUid(skillUid),
		})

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
					if CooldownConfig.isUltimateUid(skillUid) then effCd = math.max(CooldownConfig.ULTIMATE_MIN_COOLDOWN_SEC or 6.0, effCd) end
				end
			end
		end

		sAny.activeCastingUid = nil
		if cdSvc.isDeveloperExempt(player) then session.skillCooldowns[key] = 0 end

		local behavior = if styleMove
			then styleMove.archetype
			elseif skillSpec then skillSpec.behavior
			else (if key == "G" then "GiantFinisher" elseif key == "C" then "PiercingBeam" elseif key == "X" then "LinearDash" elseif key == "V" then "GrabSlam" elseif key == "F" then "AoEBurst" else "Projectile")
		local skillFrame = (CombatConfig.FRAME_DATA :: any)[key]
		local skillPostureChip: number = if skillFrame and typeof(skillFrame.postureChip) == "number" then skillFrame.postureChip else 18
		local chargeSec = if typeof(payload.chargeDuration) == "number" and payload.chargeDuration == payload.chargeDuration then math.clamp(payload.chargeDuration, 0, CombatDamagePipeline.HOLD_MAX_SEC) else 0
		local holdDmgMult, holdExtraCd = CombatDamagePipeline.computeSweetSpotHoldMult(chargeSec)
		effCd += holdExtraCd
		local wpnBaseDmg: number?, wpnRange: number?, wpnRadius: number? = nil, nil, nil
		if weaponDef and weaponSpec then
			wpnBaseDmg, wpnRange, wpnRadius = resolveWeaponSpecStats(weaponDef, weaponSpec)
		end
		local specRange = if styleMove then styleMove.range elseif skillSpec then skillSpec.range elseif wpnRange then wpnRange else (if key == "Z" then 32 elseif key == "C" then 28 elseif key == "X" then 20 else 14)
		local radius = if styleMove then styleMove.radius elseif skillSpec then skillSpec.radius elseif wpnRadius then wpnRadius else (if key == "G" then 26 elseif key == "V" or key == "C" then 18 elseif key == "F" then 16 else 12)
		local isGuardBreak = (styleMove ~= nil and styleMove.guardBreak == true) or (skillSpec ~= nil and skillSpec.guardBreak == true) or (weaponSpec ~= nil and weaponSpec.guardBreak == true) or key == "G"
		local aimDir = hrp.CFrame.LookVector
		if typeof(payload.targetPos) == "Vector3" and (payload.targetPos - hrp.Position).Magnitude > 0.5 then aimDir = (payload.targetPos - hrp.Position).Unit end
		local rawTargetPos = if typeof(payload.targetPos) == "Vector3" and (payload.targetPos - hrp.Position).Magnitude <= specRange then payload.targetPos else (hrp.Position + aimDir * specRange)
		local targetPos = if (rawTargetPos - hrp.Position).Magnitude > 0.5 then CombatLineOfEffect.raycastClampDest(char, hrp.Position, rawTargetPos - hrp.Position) else rawTargetPos
		local isCrit = (behavior == "GiantFinisher" or key == "G") or (math.random() < (derived.critChance + pMods.critBonus))
		local basePower = if styleMove then styleMove.baseDamage elseif skillSpec then (28 * skillSpec.dmgMult) elseif wpnBaseDmg then wpnBaseDmg else (baseDmgs[key] or 35)
		local curSkillMastery = (session.profile.masteryArchive and session.profile.masteryArchive[masteryKey]) or 1
		local splitProgScalar = CombatDamagePipeline.computeSplitProgressionScalar(curSkillMastery, rarityTier)
		local coreSkillDmg = basePower * statMult * awkDmgMult * holdDmgMult * splitProgScalar * (if isCrit then derived.critDamageMult else 1.0)
		local dmg, pvpDmg, landed = coreSkillDmg * pveBonusMult, coreSkillDmg * pvpBonusMult, false

		if behavior == "FlightChannel" and herbDef then
			sAny.flightSkillUid, sAny.flightEffCd = skillUid, effCd
			CombatService.setPlayerFlying(player, session, true, herbDef.flightSpeed or specRange or 140)
			pds.notify(player, string.format("%s FLIGHT ACTIVE!", string.upper(herbDef.name)), herbDef.accentColor)
			pds.syncClient(player)
			return
		elseif behavior == "ToggleTransform" and herbDef and herbDef.family == "Beast" then
			local curForm: string = sAny.beastForm or (if session.beastTransformed then "Hybrid" else "Base")
			local nextForm = if curForm == "Base" then "Hybrid" elseif curForm == "Hybrid" then "FullBeast" else "Base"
			local brb = deps.BeastRigBuilder
			local dtStep = if type(sAny.lastBeastMeterStepAt) == "number" then math.clamp(now - sAny.lastBeastMeterStepAt, 0, 120) else 0
			sAny.lastBeastMeterStepAt = now
			if dtStep > 0 and brb and type(brb.stepMeters) == "function" then pcall(brb.stepMeters, char, dtStep) end
			local transformed = false
			if brb and type(brb.tryToggleEvolutionForm) == "function" then
				local okCall, okEv, reason = pcall(brb.tryToggleEvolutionForm, char, herbDef.id, nextForm :: any)
				local okMs, ms = if type(brb.getMeterState) == "function" then pcall(brb.getMeterState, char) else false, nil
				if okMs then syncBeastMeterAttrs(player, ms) end
				if okCall and okEv then
					transformed = true
				else
					local msg = if reason == "AmberMeterBelow80"
						then "Need 80% AmberMeter for Hybrid Form!"
						elseif reason == "CrimsonFuryBelow100" then "Need 100% CrimsonFury for FullBeast Form!"
						else string.format("Cannot enter %s Form (%s)!", nextForm, tostring(reason))
					pds.notify(player, msg, Color3.fromRGB(217, 178, 86))
				end
			else
				local minFury = if nextForm == "FullBeast" then 50 elseif nextForm == "Hybrid" then 25 else 0
				if CombatService.getFury(sAny) < minFury then
					pds.notify(player, string.format("Need %d Fury for %s Form!", minFury, nextForm), Color3.fromRGB(217, 178, 86))
				else
					brb.applyTransformation(char, herbDef.id, nextForm :: any)
					transformed = true
				end
			end
			if transformed then
				sAny.beastForm = nextForm
				session.beastTransformed = (nextForm ~= "Base")
				player:SetAttribute("BeastForm", nextForm)
				pds.notify(player, string.format("%s FORM: %s", string.upper(herbDef.name), nextForm), herbDef.accentColor)
				if herbDef.rarity == "Mythical" or herbDef.rarity == "Legendary" then deps.TitleService.unlock(player, session.profile :: any, "t081") end
			end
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
		end

		if vmCategory and vmItemId then
			local execCtx: { [string]: any } = {
				session = session,
				char = char,
				hrp = hrp,
				origin = hrp.Position,
				targetPos = targetPos,
				aimDir = aimDir,
				pveDmg = dmg,
				pvpDmg = pvpDmg,
				masteryKey = masteryKey,
				isCrit = isCrit,
				isGuardBreak = isGuardBreak,
				postureChip = skillPostureChip,
				skillUid = skillUid,
				effectiveCd = effCd,
				isGrabTrigger = (behavior == "GrabSlam" or key == "V"),
				landed = false,
			}
			SkillPhaseSpatialDispatch.executeMove(player, vmCategory, vmItemId, key, execCtx)
			targetPos = execCtx.targetPos or targetPos
			landed = execCtx.landed == true
		else
			for _, enemy in ipairs(CombatService.findEnemiesInRadius(targetPos, radius)) do
				if CombatLineOfEffect.hasLineOfEffect(targetPos, enemy.root.Position, { char, enemy.model }) then
					landed = true
					eai.damageEnemy(enemy, player, dmg, masteryKey, isCrit, nil, false, isGuardBreak)
					CombatDamagePipeline.tagPveCombat(pds, player)
				end
			end
			for _, pvpTarget in ipairs(CombatService.findPvpTargetsInRadius(player, targetPos, radius)) do
				local tChar = pvpTarget.Character
				local tHrp = tChar and tChar:FindFirstChild("HumanoidRootPart") :: BasePart?
				if tChar and tHrp and CombatLineOfEffect.hasLineOfEffect(targetPos, tHrp.Position, { char, tChar }) then
					if CombatService.applyPvpDamage(player, pvpTarget, pvpDmg, masteryKey, isCrit, isGuardBreak, nil, false, false, skillPostureChip) then landed = true end
				end
			end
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
		fireHooks(
			setPieceHooks,
			"SkillCast",
			player,
			{ key = key, slot = slot, powerId = castPowerId, behavior = behavior, origin = hrp.Position, aimDir = aimDir, targetPos = targetPos, landed = landed, hp = hum.Health, maxHp = hum.MaxHealth, energy = session.energy }
		)
		fireFeedback(hrp.Position, CombatConfig.SPATIAL_VFX_RADIUS, { kind = "PathwaySkill", skillKey = key, origin = hrp.Position, targetPos = targetPos, radius = radius, color = col }, { player })
		pds.syncClient(player)
	end
end

function CombatService.cleanupPlayer(player: Player)
	CombatDamagePipeline.cleanupPlayer(player.UserId)
	SkillPhaseSpatialDispatch.cleanupPlayer(player.UserId)
end

function CombatService.init(serviceDeps: CombatDeps)
	deps = serviceDeps
	SkillPhaseSpatialDispatch.init({
		EnemyAIServer = deps.EnemyAIServer,
		PlayerDataService = deps.PlayerDataService,
		CombatService = CombatService,
		LoadoutExclusivityService = deps.LoadoutExclusivityService,
		SeaDangerService = deps.SeaDangerService,
		SocialCodexService = deps.SocialCodexService,
		MeleeDepthService = getMeleeDepthService(),
		SynchronizedCutsceneService = getCutsceneService(),
		applyPvpDamage = CombatService.applyPvpDamage,
		fireFeedback = fireFeedback,
		addBuff = CombatService.addBuff,
	})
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
