--!strict
-- 100% Humanoid Hostile NPCs & Player-Parity Island Bosses across Islands #1..#20
-- Split companion: EnemyAIBehaviors.luau + CrowdCombatDirector.luau + ContextSteeringSolver.luau.
-- Enforces:
--   * Zero creatures/animals (100% state-stripped humanoid Roblox rigs)
--   * StartingMobAttack(N) == MainBossAttack(N - 5) open-sailing scaling
--   * 2-Token CrowdCombatDirector + 360ms stagger + off-screen ThreatArcSync
--   * Living patrols, dual-threshold hysteresis (55/68 Alert, 42/95 Combat)
--   * Tier-3/4 reactive F-Guard after 3 light M1s + 10.0s NPC guard-break ICD
--   * +35%/player Boss HP scaling (2.4x cap, 20s shed) + direct tagPveCombat

local PathfindingService = game:GetService("PathfindingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BossArchetypeConfig = require(Shared:WaitForChild("BossArchetypeConfig"))
local CombatConfig = require(Shared:WaitForChild("CombatConfig"))
local ContextSteeringSolver = require(Shared:WaitForChild("ContextSteeringSolver"))
local EquipmentStatAggregator = require(Shared:WaitForChild("EquipmentStatAggregator"))
local Islands = require(Shared:WaitForChild("Islands"))
local MasteryConfig = require(Shared:WaitForChild("MasteryConfig"))
local MobScalingFormula = require(Shared:WaitForChild("MobScalingFormula"))
local StatConfig = require(Shared:WaitForChild("StatConfig"))
local AccessoriesAndPassives = require(Shared:WaitForChild("AccessoriesAndPassives"))
local BossAccessoryRegistry = require(Shared:WaitForChild("BossAccessoryRegistry"))
local BoundRelicRegistry = require(Shared:WaitForChild("BoundRelicRegistry"))
local Herbs = Shared:WaitForChild("Herbs")
local SpiritHerbRegistry = require(Herbs:WaitForChild("SpiritHerbRegistry"))
local Remotes = require(Shared:WaitForChild("Remotes"))

local CrowdCombatDirector = require(script.Parent:WaitForChild("CrowdCombatDirector"))
local EnemyAIBehaviors = require(script.Parent:WaitForChild("EnemyAIBehaviors"))
local NpcRigBuilder = require(script.Parent:WaitForChild("NpcRigBuilder"))
local ParallelWorkerPool = require(script.Parent:WaitForChild("ParallelWorkerPool"))
local PlayerDataService = require(script.Parent:WaitForChild("PlayerDataService"))
local PotionDropResolver = require(script.Parent:WaitForChild("PotionDropResolver"))
local QuestService = require(script.Parent:WaitForChild("QuestService"))
local TelemetryService = require(script.Parent:WaitForChild("TelemetryService"))
local TitleService = require(script.Parent:WaitForChild("TitleService"))
local WorldBuilder = require(script.Parent:WaitForChild("WorldBuilder"))

local SeaMapBoardService: any = nil
local function pushBossAliveToMapBoard(islandIndex: number, alive: boolean)
	if not SeaMapBoardService then
		local boardMod = script.Parent:FindFirstChild("SeaMapBoardService")
		if boardMod then
			local ok, mod = pcall(require, boardMod)
			if ok then SeaMapBoardService = mod end
		end
	end
	if SeaMapBoardService and type(SeaMapBoardService.setBossAlive) == "function" then
		local isl = Islands.getByIndex(islandIndex)
		if isl and isl.id then pcall(SeaMapBoardService.setBossAlive, isl.id, alive) end
	end
end

local SynchronizedCutsceneService: any = nil
local function resolveCutsceneService(): any
	if not SynchronizedCutsceneService then
		local csMod = script.Parent and script.Parent:FindFirstChild("SynchronizedCutsceneService")
		if csMod then
			local ok, mod = pcall(require, csMod)
			if ok then SynchronizedCutsceneService = mod end
		end
	end
	return SynchronizedCutsceneService
end

export type ContributorInfo = { dmg: number, masteryKey: string }
export type TelegraphCue = EnemyAIBehaviors.TelegraphCue
export type TelegraphMarker = EnemyAIBehaviors.TelegraphMarker
export type TelegraphShape = EnemyAIBehaviors.TelegraphShape
export type BossPattern = EnemyAIBehaviors.BossPattern

export type EnemyInstance = {
	islandIndex: number,
	name: string,
	pathwayName: string,
	archetypeFamily: string?,
	archetypeBadge: string?,
	breatherMinSec: number?,
	breatherMaxSec: number?,
	patrolArchetype: EnemyAIBehaviors.PatrolArchetype,
	aiState: EnemyAIBehaviors.AIState,
	ringKind: ContextSteeringSolver.CombatRingKind,
	rankNum: number,
	mobTierIndex: number,
	isBoss: boolean,
	hasAutoAura: boolean,
	model: Model,
	humanoid: Humanoid,
	root: BasePart,
	homePos: Vector3,
	level: number,
	baseMaxHp: number,
	maxHp: number,
	baseAttackDamage: number,
	attackDamage: number,
	attackRange: number,
	aggroRange: number,
	baseTelegraphDuration: number,
	telegraphDuration: number,
	baseAttackRadius: number,
	attackRadius: number,
	phase: number,
	staggeredUntil: number,
	ccImmuneUntil: number,
	attackCooldownUntil: number,
	attacksSinceBreather: number,
	breatherUntil: number,
	strafeDir: number,
	lastPathTime: number,
	currentWaypoints: { PathWaypoint },
	waypointIndex: number,
	pathBlockedConn: RBXScriptConnection?,
	killXp: number,
	totalDamageDealt: number,
	scaledAttackers: number,
	lastAttackerHitAt: number,
	lightM1Streak: number,
	lastLightM1At: number,
	reactiveGuardUntil: number,
	npcGuardBreakIcdUntil: number,
	steeringWeights: { number }?,
	contributors: { [Player]: ContributorInfo },
	alive: boolean,
}

local AMBER_PARRY_COLOR = EnemyAIBehaviors.AMBER_PARRY_COLOR
local CRIMSON_GUARD_BREAK_COLOR = EnemyAIBehaviors.CRIMSON_GUARD_BREAK_COLOR
local PATH_RECOMPUTE_SEC = 0.45
local TARGET_SCAN_INTERVAL_SEC = 0.25

local EnemyAIServer = {}
local activeEnemies: { [Model]: EnemyInstance } = {}
local spawnedIslands: { [number]: boolean } = {}
local frozenUntilByEnemy: { [Model]: number } = {}
local cachedTargets: { [Model]: { root: BasePart?, player: Player?, dist: number, updatedAt: number } } = {}
local cachedSteering: { [Model]: ContextSteeringSolver.SteeringResult } = {}
local bossIntroSeenByModel: { [Model]: { [number]: boolean } } = {}
local enemyFolder: Folder
local playerRemovingHooked = false

local function maybeTriggerBossIntro(enemy: EnemyInstance, targetPlayer: Player?): boolean
	if not enemy.isBoss or not enemy.alive or not targetPlayer then return false end
	local uid = targetPlayer.UserId
	if type(uid) ~= "number" then return false end
	local seen = bossIntroSeenByModel[enemy.model]
	if not seen then
		seen = {}
		bossIntroSeenByModel[enemy.model] = seen
	end
	if seen[uid] then return false end
	local cs = resolveCutsceneService()
	if not cs or type(cs.startBossTransition) ~= "function" then return false end
	local arenaPlayers: { Player } = {}
	local bossPos = enemy.root.Position
	for _, p in ipairs(Players:GetPlayers()) do
		local hrp = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if hrp and (hrp.Position - bossPos).Magnitude <= (enemy.aggroRange + 15) then
			table.insert(arenaPlayers, p)
			seen[p.UserId] = true
		end
	end
	if #arenaPlayers == 0 then
		seen[uid] = true
		table.insert(arenaPlayers, targetPlayer)
	end
	local ok, started = pcall(cs.startBossTransition, enemy.model, arenaPlayers, {
		bossId = string.format("boss_island_%d", enemy.islandIndex),
		bossName = enemy.name,
		skippable = (#arenaPlayers == 1),
	})
	return ok and started == true
end

local function tagPveSafe(player: Player)
	if PlayerDataService and type((PlayerDataService :: any).tagPveCombat) == "function" then pcall((PlayerDataService :: any).tagPveCombat, player) end
end

function EnemyAIServer.resolveBossTelegraphFromClip(clipId: string?, fallbackCue: TelegraphCue): (TelegraphCue, TelegraphMarker, TelegraphShape, Color3, number) return EnemyAIBehaviors.resolveBossTelegraphFromClip(clipId, fallbackCue) end

function EnemyAIServer.fireCombatFeedbackNearby(origin: Vector3, radius: number, payload: { [string]: any }, alwaysInclude: { Player }?)
	local ev = Remotes.getEvent("CombatFeedback")
	local sent: { [Player]: boolean } = {}
	if alwaysInclude then
		for _, p in ipairs(alwaysInclude) do
			if p and p.Parent == Players and not sent[p] then
				sent[p] = true
				ev:FireClient(p, payload)
			end
		end
	end
	for _, p in ipairs(Players:GetPlayers()) do
		if not sent[p] then
			local hrp = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if hrp and (hrp.Position - origin).Magnitude <= radius then
				sent[p] = true
				ev:FireClient(p, payload)
			end
		end
	end
	table.clear(sent)
end

local function broadcastBossState(enemy: EnemyInstance?)
	local ev = Remotes.getEvent("BossState")
	if enemy and enemy.alive then
		local payload = {
			active = true,
			name = string.format("[Lv.%d] %s", enemy.level, enemy.name),
			archetype = enemy.archetypeBadge,
			hp = math.max(0, math.floor(enemy.humanoid.Health + 0.5)),
			maxHp = enemy.maxHp,
			phase = enemy.phase,
			staggered = os.clock() < enemy.staggeredUntil,
		}
		for _, p in ipairs(Players:GetPlayers()) do
			local hrp = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if (hrp and (hrp.Position - enemy.root.Position).Magnitude <= CombatConfig.SPATIAL_VFX_RADIUS + 40) or enemy.contributors[p] ~= nil then ev:FireClient(p, payload) end
		end
	else
		ev:FireAllClients({ active = false })
	end
end

local function cleanupEnemyPath(enemy: EnemyInstance)
	if enemy.pathBlockedConn then
		enemy.pathBlockedConn:Disconnect()
		enemy.pathBlockedConn = nil
	end
	enemy.currentWaypoints = {}
	enemy.waypointIndex = 1
end

function EnemyAIServer.getEnemiesFolder(): Folder return enemyFolder end
function EnemyAIServer.getEnemyFromModel(model: Model): EnemyInstance? return activeEnemies[model] end

local function grantKillRewards(enemy: EnemyInstance, attacker: Player)
	local totalDmg = math.max(1, enemy.totalDamageDealt)
	QuestService.onEnemyKilled(attacker, enemy.islandIndex, enemy.isBoss, enemy.contributors, totalDmg, enemy.root.Position)
	for player, info in pairs(enemy.contributors) do
		if player.Parent ~= Players then continue end
		local share = info.dmg / totalDmg
		local qualifies = (not enemy.isBoss) or (share >= CombatConfig.BOSS_CREDIT_MIN_SHARE) or (player == attacker)
		if qualifies then
			PlayerDataService.grantCharacterXp(player, enemy.killXp, info.masteryKey, if enemy.isBoss then 18 else 6)
			PotionDropResolver.resolveHumanoidKillDrops(player, enemy.islandIndex, enemy.isBoss, if player == attacker and enemy.isBoss then math.max(share, 0.10) else share, enemy.mobTierIndex)
			if enemy.isBoss then
				local session = PlayerDataService.getSession(player)
				if session then
					local p = session.profile :: any
					p.defeatedBossIslands = p.defeatedBossIslands or {}
					local bKey = tostring(enemy.islandIndex)
					if not p.defeatedBossIslands[bKey] then
						p.defeatedBossIslands[bKey] = true
						session.dirty = true
					end
					if share >= 0.10 or player == attacker then
						p.ownedAccessories = p.ownedAccessories or {}
						p.bossAccessoryPity = p.bossAccessoryPity or {}
						p.ownedRelics = p.ownedRelics or {}
						p.boundRelicPity = p.boundRelicPity or {}
						for _, bAcc in ipairs(BossAccessoryRegistry.getForFirstSeaIsland(enemy.islandIndex)) do
							local pv = (p.bossAccessoryPity[bAcc.id] or 0) + 1
							if pv >= bAcc.hardPityKills or math.random() <= bAcc.dropChance then
								p.bossAccessoryPity[bAcc.id] = 0
								if not p.ownedAccessories[bAcc.id] then
									p.ownedAccessories[bAcc.id] = true
									p.equippedAccessoryId = bAcc.id
									session.dirty = true
									PlayerDataService.updateVisuals(player)
									PlayerDataService.notify(player, string.format("BOSS ACCESSORY DROP: [%s] %s (Equipped!)", bAcc.rarity, bAcc.name), bAcc.accentColor)
								else
									p.tarots = (p.tarots or 0) + bAcc.salvageTarots
									PlayerDataService.addReagent(player, bAcc.salvagePhialId, 2)
									TelemetryService.logEconomy(player, "Source", "Tarots", bAcc.salvageTarots, p.tarots, "Gameplay", "salvage_" .. bAcc.id)
									session.dirty = true
									PlayerDataService.notify(player, string.format("DUPLICATE SALVAGE (%s): +%d Tarots & +2x Phial!", bAcc.name, bAcc.salvageTarots), bAcc.accentColor)
								end
								PlayerDataService.syncClient(player)
							else
								p.bossAccessoryPity[bAcc.id] = pv
								session.dirty = true
							end
						end
						for _, rel in ipairs(BoundRelicRegistry.getForBossIsland(enemy.islandIndex)) do
							local rp = (p.boundRelicPity[rel.id] or 0) + 1
							if rp >= rel.hardPityKills or math.random() <= rel.dropChance then
								p.boundRelicPity[rel.id] = 0
								if not p.ownedRelics[rel.id] then
									p.ownedRelics[rel.id] = true
									session.dirty = true
									PlayerDataService.notify(player, string.format("BOUND RELIC DROP: [%s] %s!", rel.grade, rel.name), rel.accentColor)
								else
									p.tarots = (p.tarots or 0) + 75
									TelemetryService.logEconomy(player, "Source", "Tarots", 75, p.tarots, "Gameplay", "salvage_" .. rel.id)
									session.dirty = true
									PlayerDataService.notify(player, string.format("DUPLICATE RELIC SALVAGE (%s): +75 Tarots!", rel.name), rel.accentColor)
								end
								PlayerDataService.syncClient(player)
							else
								p.boundRelicPity[rel.id] = rp
								session.dirty = true
							end
						end
					end
				end
			end
		elseif enemy.isBoss then
			PlayerDataService.notify(player, string.format("Boss credit requires >= %d%% dmg (yours: %.1f%%).", math.floor(CombatConfig.BOSS_CREDIT_MIN_SHARE * 100), share * 100), Color3.fromRGB(217, 158, 92))
		end
	end
end

function EnemyAIServer.damageEnemy(enemy: EnemyInstance, attacker: Player, amount: number, masteryKey: string, isCrit: boolean?, label: string?, isLightM1: boolean?, isGuardBreak: boolean?)
	if not enemy.alive or enemy.humanoid.Health <= 0 then return end
	local now = os.clock()
	tagPveSafe(attacker)
	enemy.lastAttackerHitAt = now

	local contrib = enemy.contributors[attacker]
	if not contrib then
		enemy.contributors[attacker] = { dmg = 0, masteryKey = masteryKey }
		contrib = enemy.contributors[attacker]
	else
		contrib.masteryKey = masteryKey
	end

	-- Boss multiplayer HP scaling: +35%/extra player, 2.4x cap
	if enemy.isBoss then
		local attackerCount = 0
		for p, _ in pairs(enemy.contributors) do
			if p.Parent == Players then
				attackerCount += 1
			end
		end
		if attackerCount > enemy.scaledAttackers then
			local newMax = EnemyAIBehaviors.computeScaledBossMaxHp(enemy.baseMaxHp, attackerCount)
			if newMax > enemy.maxHp then
				local deltaHp = newMax - enemy.maxHp
				enemy.maxHp = newMax
				enemy.humanoid.MaxHealth = newMax
				enemy.humanoid.Health = math.min(newMax, enemy.humanoid.Health + deltaHp)
			end
			enemy.scaledAttackers = attackerCount
		end
	end

	-- Tier-3/4 reactive F-Guard after 3 light M1s + 10.0s NPC guard-break ICD
	local dmgMult = 1.0
	if isGuardBreak and EnemyAIBehaviors.tryBreakNpcGuard(enemy, now) then
		CrowdCombatDirector.releaseToken(enemy.model, "hitstun")
		label = label or "NPC GUARD BREAK!"
	elseif now < enemy.reactiveGuardUntil then
		dmgMult = 0.25
		label = label or "GUARDED!"
	elseif isLightM1 and EnemyAIBehaviors.recordLightM1Hit(enemy, now) then
		CrowdCombatDirector.releaseToken(enemy.model, "hitstun")
		label = label or "F-GUARD!"
	end

	local finalDmg = math.max(1, math.floor(amount * dmgMult + 0.5))
	if now < enemy.staggeredUntil then finalDmg = math.floor(finalDmg * 1.35 + 0.5) end
	local actualDmg = math.min(math.max(0, enemy.humanoid.Health), finalDmg)
	contrib.dmg += actualDmg
	enemy.totalDamageDealt += actualDmg
	enemy.humanoid:TakeDamage(finalDmg)

	EnemyAIServer.fireCombatFeedbackNearby(enemy.root.Position, CombatConfig.SPATIAL_DMG_RADIUS, {
		kind = "DamageNumber",
		position = enemy.root.Position + Vector3.new(0, enemy.isBoss and 6 or 3.5, 0),
		amount = finalDmg,
		isCrit = isCrit == true,
		label = label,
	}, { attacker })

	-- 3-phase Boss escalation (P1 100..60%, P2 60..30%, P3 30..0%)
	if enemy.isBoss and enemy.humanoid.Health > 0 then
		local newPhase = EnemyAIBehaviors.resolveBossPhase(enemy.humanoid.Health / math.max(1, enemy.maxHp))
		if newPhase > enemy.phase then
			enemy.phase = newPhase
			enemy.attackDamage = math.floor(enemy.baseAttackDamage * (if newPhase >= 3 then 1.32 else 1.20))
			enemy.telegraphDuration = if newPhase >= 3 then 0.62 else 0.68
			enemy.attackRadius = if newPhase >= 3 then 21 else 19
			NpcRigBuilder.setBossPhase2Visuals(enemy.model, true)
			EnemyAIServer.fireCombatFeedbackNearby(enemy.root.Position, CombatConfig.SPATIAL_VFX_RADIUS, {
				kind = "ImpactBurst",
				position = enemy.root.Position,
				radius = 22,
				color = CRIMSON_GUARD_BREAK_COLOR,
				telegraphCue = "Unblockable",
			})
		end
		broadcastBossState(enemy)
	end

	if enemy.humanoid.Health <= 0 and enemy.alive then
		enemy.alive = false
		CrowdCombatDirector.releaseToken(enemy.model, "death")
		cleanupEnemyPath(enemy)
		if enemy.isBoss then
			broadcastBossState(nil)
			pushBossAliveToMapBoard(enemy.islandIndex, false)
			Remotes.getEvent("ServerTicker"):FireAllClients({
				text = string.format("[BOSS SLAIN] %s defeated %s!", attacker.Name, enemy.name),
				color = Color3.fromRGB(217, 186, 72),
			})
		end
		grantKillRewards(enemy, attacker)
		local idx, isBoss, home = enemy.islandIndex, enemy.isBoss, enemy.homePos
		activeEnemies[enemy.model] = nil
		frozenUntilByEnemy[enemy.model] = nil
		cachedTargets[enemy.model] = nil
		cachedSteering[enemy.model] = nil
		bossIntroSeenByModel[enemy.model] = nil
		table.clear(enemy.contributors)
		task.delay(1.6, function()
			if enemy.model and enemy.model.Parent then enemy.model:Destroy() end
		end)
		task.delay(if isBoss then 18 else 8, function()
			if isBoss then
				EnemyAIServer.spawnIslandBoss(idx, home)
			else
				EnemyAIServer.spawnIslandMob(idx, home)
			end
		end)
	end
end

local function applyEnemyStrike(enemy: EnemyInstance, strikePos: Vector3, radius: number, damage: number, telegraphCue: TelegraphCue?)
	if not enemy.alive then return end
	local cue: TelegraphCue = telegraphCue or "Parryable"
	local isUnblockable = (cue == "Unblockable")
	EnemyAIServer.fireCombatFeedbackNearby(strikePos, CombatConfig.SPATIAL_VFX_RADIUS, {
		kind = "ImpactBurst",
		position = strikePos,
		radius = radius,
		color = if isUnblockable then CRIMSON_GUARD_BREAK_COLOR elseif enemy.isBoss then AMBER_PARRY_COLOR else Color3.fromRGB(217, 62, 68),
		telegraphCue = cue,
	})

	local now = os.clock()
	for _, player in ipairs(Players:GetPlayers()) do
		local char = player.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local session = PlayerDataService.getSession(player)
		if not (hum and hrp and session and hum.Health > 0) then continue end
		local dist = (Vector3.new(hrp.Position.X, strikePos.Y, hrp.Position.Z) - strikePos).Magnitude
		if dist > radius then continue end

		local sAny = session :: any
		local pAny = session.profile :: any
		local derived = StatConfig.computeDerived(session.profile.stats)
		local activeHerb = if pAny.activeHerbId then SpiritHerbRegistry.get(pAny.activeHerbId) else nil
		local elemMax = CombatConfig.ELEMENTAL_BAR_MAX or 10
		if activeHerb and activeHerb.family == "Elemental" then
			local hMastery = session.profile.masteryArchive["herb:" .. activeHerb.id] or 1
			elemMax = math.min(CombatConfig.ELEMENTAL_BAR_MAX_SCALED or 20, elemMax + (pAny.auraStage or 0) + math.min(5, math.floor(hMastery / 80)))
			if typeof(sAny.elementalBar) ~= "number" then sAny.elementalBar = elemMax end
			sAny.elementalBarMax = elemMax
		end
		local inParryWhiff = now < (sAny.parryWhiffUntil or 0)
		local inQuickSense = session.foresightActive and not isUnblockable and (now - (sAny.foresightToggledOnAt or -10)) <= (CombatConfig.FORESIGHT_TRICK_GRACE_SEC or 0.18)

		if activeHerb and activeHerb.family == "Elemental" and not enemy.hasAutoAura and session.profile.level >= enemy.level and (sAny.elementalBar or 0) >= 1 and now >= (session.stunUntil or 0) then
			sAny.elementalBar = math.max(0, (sAny.elementalBar or 1) - 1)
			sAny.elementalLastChipTime = now
			PlayerDataService.notify(player, string.format("ELEMENTAL REFLEX! (%d/%d %s)", sAny.elementalBar, elemMax, activeHerb.name), activeHerb.color)
			EnemyAIServer.fireCombatFeedbackNearby(hrp.Position, CombatConfig.SPATIAL_VFX_RADIUS, { kind = "DodgeFlash", position = hrp.Position }, { player })
			continue
		elseif now <= session.iframeUntil then
			PlayerDataService.notify(player, "PERFECT DODGE!", Color3.fromRGB(98, 214, 217))
			EnemyAIServer.fireCombatFeedbackNearby(hrp.Position, CombatConfig.SPATIAL_VFX_RADIUS, { kind = "DodgeFlash", position = hrp.Position }, { player })
			continue
		end

		local foresightHandled = false
		if session.foresightActive and (session.foresightDodges > 0 or inQuickSense or isUnblockable) then
			local eqAgg = EquipmentStatAggregator.recalculate(session.profile, nil)
			local maxD = CombatConfig.INSTINCT_MAX_DODGES + eqAgg.bonusInstinctDodges
			if not sAny.foresightState then sAny.foresightState = EquipmentStatAggregator.initForesightState(maxD) end
			local fs = sAny.foresightState :: EquipmentStatAggregator.ForesightState
			fs.maxDodges = maxD
			fs.dodges = math.min(maxD, session.foresightDodges)
			if inQuickSense and not isUnblockable then
				foresightHandled = true
				PlayerDataService.notify(player, "FORESIGHT GRACE!", Color3.fromRGB(128, 217, 217))
				EnemyAIServer.fireCombatFeedbackNearby(hrp.Position, CombatConfig.SPATIAL_VFX_RADIUS, { kind = "DodgeFlash", position = hrp.Position }, { player })
			else
				local dodged, brokeForesight = EquipmentStatAggregator.tryAutoDodge(fs, isUnblockable, now)
				session.foresightDodges = fs.dodges
				if brokeForesight then
					foresightHandled = true
					session.foresightActive = false
					sAny.foresightLockedUntil = fs.brokenUntil
					player:SetAttribute("InstinctActive", false)
					PlayerDataService.notify(player, "FORESIGHT BROKEN! (GUARD-BREAK · 3.5s lock)", CRIMSON_GUARD_BREAK_COLOR)
					hum:TakeDamage(math.max(1, math.floor(damage * 0.85)))
					tagPveSafe(player)
					PlayerDataService.syncClient(player)
				elseif dodged then
					foresightHandled = true
					sAny.lastForesightDodgeTime = now
					PlayerDataService.notify(player, string.format("FORESIGHT DODGE! (%d/%d left)", fs.dodges, maxD), Color3.fromRGB(128, 206, 217))
					EnemyAIServer.fireCombatFeedbackNearby(hrp.Position, CombatConfig.SPATIAL_VFX_RADIUS, { kind = "DodgeFlash", position = hrp.Position }, { player })
					PlayerDataService.syncClient(player)
				end
			end
		end
		if foresightHandled then continue end

		if not isUnblockable and not inParryWhiff and now <= session.parryUntil then
			session.parryUntil = 0
			sAny.parryWhiffUntil = 0
			local cdMod = script.Parent and script.Parent:FindFirstChild("AbilityCooldownService")
			local okCd, cdSvc = false, nil
			if cdMod then
				okCd, cdSvc = pcall(require, cdMod)
			end
			if okCd and cdSvc and type(cdSvc.commitPostUse) == "function" then
				local endT = cdSvc.commitPostUse(player, "Footwork_Parry", CombatConfig.PARRY_RESET_COOLDOWN_SEC)
				session.parryCooldownUntil = if endT > 0 then (now + CombatConfig.PARRY_RESET_COOLDOWN_SEC) else 0
			else
				session.parryCooldownUntil = now + CombatConfig.PARRY_RESET_COOLDOWN_SEC
			end
			session.profile.parriesLanded += 1
			if session.profile.parriesLanded >= 100 then TitleService.unlock(player, session.profile :: any, "t018") end
			if session.profile.parriesLanded >= 500 then TitleService.unlock(player, session.profile :: any, "t019") end
			enemy.staggeredUntil = now + CombatConfig.PARRY_STAGGER_SEC
			CrowdCombatDirector.releaseToken(enemy.model, "parry")
			EnemyAIServer.damageEnemy(enemy, player, damage * CombatConfig.PARRY_REFLECT_RATIO, "melee:combat", true, "PARRIED!")
			PlayerDataService.notify(player, "CRITICAL PARRY! Enemy Staggered!", AMBER_PARRY_COLOR)
			EnemyAIServer.fireCombatFeedbackNearby(hrp.Position, CombatConfig.SPATIAL_VFX_RADIUS, { kind = "ParryFlash", position = hrp.Position }, { player })
			PlayerDataService.syncClient(player)
		elseif sAny.blocking == true and not isUnblockable and now >= (sAny.guardBrokenUntil or 0) and now >= (session.stunUntil or 0) then
			local postureDmg = (if enemy.isBoss then 32 else 18) * (if inParryWhiff then 1.2 else 1.0)
			sAny.posture = (sAny.posture or 0) + postureDmg
			sAny.lastPostureHitTime = now
			if sAny.posture >= CombatConfig.HOLD_BLOCK_POSTURE_MAX then
				sAny.posture = 0
				sAny.blocking = false
				sAny.guardBrokenUntil = now + CombatConfig.GUARD_BREAK_STAGGER_SEC
				session.stunUntil = math.max(session.stunUntil or 0, now + CombatConfig.GUARD_BREAK_STAGGER_SEC)
				PlayerDataService.notify(player, "GUARD BROKEN! (Staggered 1.4s)", CRIMSON_GUARD_BREAK_COLOR)
				EnemyAIServer.fireCombatFeedbackNearby(hrp.Position, CombatConfig.SPATIAL_VFX_RADIUS, {
					kind = "BufferedStun",
					position = hrp.Position,
					duration = CombatConfig.GUARD_BREAK_STAGGER_SEC,
					reason = "GuardBreak",
				}, { player })
				hum:TakeDamage(math.max(1, math.floor(damage * 0.50 + 0.5)))
			else
				hum:TakeDamage(math.max(1, math.floor(damage * 0.10 + 0.5)))
				PlayerDataService.notify(player, string.format("BLOCKED (%d/%d posture)", math.floor(sAny.posture), CombatConfig.HOLD_BLOCK_POSTURE_MAX), Color3.fromRGB(204, 212, 217))
			end
			tagPveSafe(player)
			PlayerDataService.syncClient(player)
		else
			local passiveDef = AccessoriesAndPassives.getPassive((session.profile :: any).activePassiveId)
			local auraBonus = (derived :: any).auraCoatingBonus or 0
			local dr = if sAny.auraActive then (CombatConfig.AURA_BASE_DR + auraBonus * 0.5) else 0
			if passiveDef and typeof(passiveDef.drBonus) == "number" then
				dr += passiveDef.drBonus
			end
			local mitigated = math.max(1, math.floor(damage * (1 - math.min(dr, 0.65)) + 0.5))
			if inParryWhiff then
				sAny.posture = math.min(CombatConfig.HOLD_BLOCK_POSTURE_MAX, (sAny.posture or 0) + 18 * 1.2)
				sAny.lastPostureHitTime = now
			end
			if passiveDef and passiveDef.id == "reflect_strike" then EnemyAIServer.damageEnemy(enemy, player, mitigated * 0.12, "melee:combat", false, "REFLECT!") end
			tagPveSafe(player)
			sAny.lastDamageTakenAt = now
			if (now - (sAny.lastHitstunTime or 0)) > CombatConfig.HITSTUN_RESET_WINDOW_SEC then sAny.hitstunComboCount = 0 end
			sAny.lastHitstunTime = now
			local hCount = (sAny.hitstunComboCount or 0) + 1
			sAny.hitstunComboCount = hCount
			local stunMult = if hCount >= CombatConfig.HITSTUN_DECAY_START then math.max(CombatConfig.HITSTUN_FLOOR, math.pow(0.72, hCount - (CombatConfig.HITSTUN_DECAY_START - 1))) else 1.0
			if hCount >= CombatConfig.HITSTUN_BUFFERED_HIT_CAP then
				sAny.hitstunComboCount = 0
				session.stunUntil = math.max(session.stunUntil or 0, now + CombatConfig.BUFFERED_STUN_SEC)
				EnemyAIServer.fireCombatFeedbackNearby(hrp.Position, CombatConfig.SPATIAL_VFX_RADIUS, {
					kind = "BufferedStun",
					position = hrp.Position,
					duration = CombatConfig.BUFFERED_STUN_SEC,
					reason = "ComboCap",
				}, { player })
				PlayerDataService.notify(player, "STUN CAP — BUFFERED COUNTER READY (1.75s)!", Color3.fromRGB(0, 212, 217))
			elseif enemy.isBoss and isUnblockable then
				local stunDur = 0.45 * stunMult * derived.debuffDurationMult
				if stunDur > 0.05 then session.stunUntil = math.max(session.stunUntil or 0, now + stunDur) end
			end
			hum:TakeDamage(mitigated)
			if enemy.isBoss and enemy.archetypeFamily == "SanguineVerdant" and enemy.alive and enemy.humanoid.Health > 0 then
				enemy.humanoid.Health = math.min(enemy.maxHp, enemy.humanoid.Health + math.max(1, math.floor(enemy.maxHp * 0.04 + 0.5)))
				broadcastBossState(enemy)
			end
		end
	end
end

local function moveWithPathfinding(enemy: EnemyInstance, destination: Vector3, now: number)
	local dist = (destination - enemy.root.Position).Magnitude
	if dist <= 12 then
		enemy.humanoid:MoveTo(destination)
		return
	end
	if (now - enemy.lastPathTime) >= PATH_RECOMPUTE_SEC or #enemy.currentWaypoints == 0 then
		enemy.lastPathTime = now
		local path = PathfindingService:CreatePath({
			AgentRadius = if enemy.isBoss then 3.2 else 2.2,
			AgentHeight = if enemy.isBoss then 8.5 else 5.5,
			AgentCanJump = true,
			Costs = { Water = math.huge, Hazard = 50, Bridge = 1 },
		})
		local ok = pcall(function() path:ComputeAsync(enemy.root.Position, destination) end)
		if ok and path.Status == Enum.PathStatus.Success then
			local wps = path:GetWaypoints()
			if #wps >= 2 then
				if enemy.pathBlockedConn then enemy.pathBlockedConn:Disconnect() end
				enemy.pathBlockedConn = path.Blocked:Connect(function(idx)
					if idx >= enemy.waypointIndex then
						enemy.lastPathTime = 0
						enemy.currentWaypoints = {}
					end
				end)
				enemy.currentWaypoints = wps
				enemy.waypointIndex = 2
			else
				enemy.currentWaypoints = {}
				enemy.humanoid:MoveTo(destination)
				return
			end
		else
			enemy.currentWaypoints = {}
			enemy.humanoid:MoveTo(destination)
			return
		end
	end
	local wp = enemy.currentWaypoints[enemy.waypointIndex]
	while wp and (wp.Position - enemy.root.Position).Magnitude <= 5.5 and enemy.waypointIndex < #enemy.currentWaypoints do
		enemy.waypointIndex += 1
		wp = enemy.currentWaypoints[enemy.waypointIndex]
	end
	if wp then
		if wp.Action == Enum.PathWaypointAction.Jump then enemy.humanoid.Jump = true end
		enemy.humanoid:MoveTo(wp.Position)
	else
		enemy.humanoid:MoveTo(destination)
	end
end

local function resetEnemyOnLeash(enemy: EnemyInstance)
	CrowdCombatDirector.releaseToken(enemy.model, "leash")
	cleanupEnemyPath(enemy)
	enemy.model:PivotTo(CFrame.new(enemy.homePos + Vector3.new(0, 3, 0)))
	enemy.root.AssemblyLinearVelocity = Vector3.zero
	enemy.maxHp = enemy.baseMaxHp
	enemy.humanoid.MaxHealth = enemy.baseMaxHp
	enemy.humanoid.Health = enemy.baseMaxHp
	enemy.phase = 1
	enemy.aiState = "Idle"
	enemy.attackDamage = enemy.baseAttackDamage
	enemy.telegraphDuration = enemy.baseTelegraphDuration
	enemy.attackRadius = enemy.baseAttackRadius
	enemy.staggeredUntil = 0
	enemy.ccImmuneUntil = 0
	enemy.breatherUntil = 0
	enemy.attacksSinceBreather = 0
	enemy.totalDamageDealt = 0
	enemy.scaledAttackers = 0
	enemy.lightM1Streak = 0
	enemy.reactiveGuardUntil = 0
	enemy.lastAttackerHitAt = 0
	table.clear(enemy.contributors)
	frozenUntilByEnemy[enemy.model] = nil
	bossIntroSeenByModel[enemy.model] = nil
	if enemy.isBoss then
		NpcRigBuilder.setBossPhase2Visuals(enemy.model, false)
		broadcastBossState(nil)
	end
	enemy.humanoid:MoveTo(enemy.homePos)
end

local function runLoop(enemy: EnemyInstance)
	task.spawn(function()
		while enemy.alive and enemy.model.Parent do
			task.wait(0.28)
			if not enemy.alive then break end
			local now = os.clock()
			local freezeUntil = frozenUntilByEnemy[enemy.model]
			if freezeUntil and now < freezeUntil then
				enemy.root.AssemblyLinearVelocity = Vector3.zero
				enemy.humanoid:MoveTo(enemy.root.Position)
				continue
			end
			if enemy.isBoss and EnemyAIBehaviors.tryShedBossHpScaling(enemy, now) then broadcastBossState(enemy) end
			local safeZone = if WorldBuilder.SAFE_PIER_ZONES then WorldBuilder.SAFE_PIER_ZONES[enemy.islandIndex] else nil
			local nearSafePier = safeZone ~= nil and (enemy.root.Position - safeZone.center).Magnitude < (safeZone.radius + 10)
			if enemy.root.Position.Y < -2 or (enemy.root.Position - enemy.homePos).Magnitude > 90 or nearSafePier then
				resetEnemyOnLeash(enemy)
				continue
			end
			if now < enemy.staggeredUntil or now < enemy.reactiveGuardUntil then
				CrowdCombatDirector.releaseToken(enemy.model, "hitstun")
				enemy.humanoid:MoveTo(enemy.root.Position)
				continue
			end

			local targetRoot: BasePart? = nil
			local targetPlayer: Player? = nil
			local bestDist = enemy.aggroRange
			local cached = cachedTargets[enemy.model]
			if cached and (now - cached.updatedAt) <= (TARGET_SCAN_INTERVAL_SEC * 2.5) then
				if cached.root and cached.root.Parent then
					targetRoot = cached.root
					targetPlayer = cached.player
					bestDist = cached.dist
				end
			else
				for _, p in ipairs(Players:GetPlayers()) do
					local char = p.Character
					local hum = char and char:FindFirstChildOfClass("Humanoid")
					local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
					if hum and hrp and hum.Health > 0 and (hrp.Position - enemy.homePos).Magnitude < enemy.aggroRange then
						local d = (hrp.Position - enemy.root.Position).Magnitude
						if d < bestDist then
							bestDist = d
							targetRoot = hrp
							targetPlayer = p
						end
					end
				end
			end

			local evalDist = if targetRoot then bestDist else math.huge
			enemy.aiState = EnemyAIBehaviors.updateHysteresisState(enemy.aiState, evalDist)

			if targetRoot and enemy.aiState == "Combat" then
				if enemy.isBoss and targetPlayer then
					maybeTriggerBossIntro(enemy, targetPlayer)
					local cs = SynchronizedCutsceneService
					if cs and type(cs.isPlayerInCutscene) == "function" then
						local okIn, inCs = pcall(cs.isPlayerInCutscene, targetPlayer)
						if okIn and inCs == true then
							enemy.humanoid:MoveTo(enemy.root.Position)
							continue
						end
					end
				end
				local engageRange = if enemy.isBoss then 45 else enemy.attackRange
				local steer = cachedSteering[enemy.model]
				if enemy.isBoss and now < enemy.breatherUntil then
					local goal = if steer then (enemy.root.Position + Vector3.new(steer.dirX, 0, steer.dirZ) * 10) else (enemy.root.Position + Vector3.new(enemy.strafeDir * 8, 0, 0))
					local fromHome = goal - enemy.homePos
					if fromHome.Magnitude > 65 then goal = enemy.homePos + fromHome.Unit * 65 end
					enemy.humanoid:MoveTo(goal)
				elseif bestDist > engageRange or (now < enemy.attackCooldownUntil and bestDist > enemy.attackRange) then
					moveWithPathfinding(enemy, targetRoot.Position, now)
				elseif now >= enemy.attackCooldownUntil then
					local isHeavy = enemy.isBoss
					local defenderId = targetPlayer or targetRoot
					local granted = CrowdCombatDirector.requestToken(enemy.model, defenderId, isHeavy, bestDist, now)
					if not granted then
						local orbit = if steer then (enemy.root.Position + Vector3.new(steer.dirX, 0, steer.dirZ) * 6.5) else enemy.root.Position
						enemy.humanoid:MoveTo(orbit)
					else
						enemy.humanoid:MoveTo(enemy.root.Position)
						local patternCtx: EnemyAIBehaviors.PatternContext = {
							enemyFolder = enemyFolder,
							fireFeedback = EnemyAIServer.fireCombatFeedbackNearby,
							applyStrike = applyEnemyStrike,
						}
						if enemy.isBoss then
							local pattern = EnemyAIBehaviors.selectBossPattern(enemy, bestDist)
							CrowdCombatDirector.notifyWindup(enemy.model, targetPlayer, enemy.root.Position, if enemy.phase >= 2 then "Unblockable" else "Parryable", enemy.telegraphDuration, true)
							if pattern == "DashCleave" then
								EnemyAIBehaviors.executeDashCleave(patternCtx, enemy, targetRoot)
							elseif pattern == "Phase2Barrage" then
								EnemyAIBehaviors.executePhase2Barrage(patternCtx, enemy, targetRoot)
							elseif pattern == "PathwaySignature" then
								EnemyAIBehaviors.executePathwaySignature(patternCtx, enemy, targetRoot)
							else
								local cue: TelegraphCue = if enemy.phase >= 2 then "Unblockable" else "Parryable"
								local strikePos = enemy.root.Position
								local cueColor = if cue == "Unblockable" then CRIMSON_GUARD_BREAK_COLOR else AMBER_PARRY_COLOR
								EnemyAIBehaviors.spawnTelegraphRing(enemyFolder, strikePos, enemy.attackRadius, enemy.telegraphDuration, cue, cueColor)
								EnemyAIBehaviors.emitTelegraphCue(
									EnemyAIServer.fireCombatFeedbackNearby,
									strikePos,
									strikePos - Vector3.new(0, 2.6, 0),
									enemy.attackRadius,
									enemy.telegraphDuration,
									cue,
									if cue == "Unblockable" then "boss_bulwark_slam" else "boss_umbral_sweep",
									nil,
									cueColor
								)
								task.wait(enemy.telegraphDuration)
								if enemy.alive and os.clock() >= enemy.staggeredUntil then applyEnemyStrike(enemy, strikePos, enemy.attackRadius, enemy.attackDamage, cue) end
							end
							CrowdCombatDirector.releaseToken(enemy.model, "strike")
							local endNow = os.clock()
							enemy.attacksSinceBreather += 1
							if enemy.attacksSinceBreather >= (if enemy.phase >= 2 then 3 else 2) then
								enemy.attacksSinceBreather = 0
								enemy.strafeDir = if math.random() < 0.5 then 1 else -1
								local bMin = math.clamp(enemy.breatherMinSec or 2.2, 2.2, 3.5)
								local bMax = math.clamp(enemy.breatherMaxSec or 3.5, bMin, 3.5)
								enemy.breatherUntil = endNow + (bMin + math.random() * (bMax - bMin))
								enemy.attackCooldownUntil = enemy.breatherUntil
							else
								enemy.attackCooldownUntil = endNow + (if enemy.phase >= 2 then 1.9 else 2.2)
							end
						else
							local strikePos = targetRoot.Position
							CrowdCombatDirector.notifyWindup(enemy.model, targetPlayer, enemy.root.Position, "Parryable", enemy.telegraphDuration, false)
							EnemyAIBehaviors.spawnTelegraphRing(enemyFolder, strikePos, enemy.attackRadius, enemy.telegraphDuration, "Parryable", AMBER_PARRY_COLOR)
							task.wait(enemy.telegraphDuration)
							if enemy.alive and os.clock() >= enemy.staggeredUntil then applyEnemyStrike(enemy, strikePos, enemy.attackRadius, enemy.attackDamage, "Parryable") end
							CrowdCombatDirector.releaseToken(enemy.model, "strike")
							enemy.attackCooldownUntil = os.clock() + 2.0
						end
					end
				end
			else
				local patrolGoal = EnemyAIBehaviors.computePatrolGoal(enemy.patrolArchetype, enemy.homePos, now)
				if (enemy.root.Position - patrolGoal).Magnitude > 3.5 then moveWithPathfinding(enemy, patrolGoal, now) end
			end
		end
	end)
end

local function bindEnemyDestroying(enemy: EnemyInstance)
	if enemy.model.Destroying then
		enemy.model.Destroying:Connect(function()
			enemy.alive = false
			CrowdCombatDirector.releaseToken(enemy.model, "death")
			cleanupEnemyPath(enemy)
			activeEnemies[enemy.model] = nil
			frozenUntilByEnemy[enemy.model] = nil
			cachedTargets[enemy.model] = nil
			cachedSteering[enemy.model] = nil
			bossIntroSeenByModel[enemy.model] = nil
			table.clear(enemy.contributors)
		end)
	end
end

function EnemyAIServer.spawnIslandMob(islandIndex: number, pos: Vector3)
	local isl = Islands.getByIndex(islandIndex)
	if not isl then return end
	local tier = MobScalingFormula.getIslandCombatTier(isl.index, isl.minLevel, isl.maxLevel)
	local rig = NpcRigBuilder.buildRig({
		name = isl.name .. " Raider",
		title = string.format("LV.%d · HUMANOID FOE", tier.mobLevel),
		position = pos,
		scale = 1.08,
		maxHp = tier.mobHp,
		walkSpeed = 14,
		skinColor = Color3.fromRGB(162, 134, 118),
		torsoColor = Color3.fromRGB(48, 38, 46),
		limbColor = Color3.fromRGB(34, 30, 38),
		accentColor = isl.accentColor,
		eyeColor = isl.accentColor,
		weaponColor = isl.accentColor,
		isBoss = false,
	})
	local hum = rig:FindFirstChildOfClass("Humanoid") :: Humanoid
	EnemyAIBehaviors.stripHumanoidStates(hum)
	rig.Parent = enemyFolder
	local tierIdx = math.clamp(1 + ((math.floor(pos.X) + math.floor(pos.Z)) % 4), 1, 4)
	local enemy: EnemyInstance = {
		islandIndex = islandIndex,
		name = rig.Name,
		pathwayName = "Unawakened",
		patrolArchetype = EnemyAIBehaviors.pickPatrolArchetype(islandIndex, pos),
		aiState = "Idle",
		ringKind = if tierIdx >= 4 then "Rifleman" elseif tierIdx == 3 then "Polearm" else "Melee",
		rankNum = MasteryConfig.assertNPCPassSeaLimits(1, false, math.max(7, 9 - math.floor((islandIndex - 1) / 8))),
		mobTierIndex = tierIdx,
		isBoss = false,
		hasAutoAura = false,
		model = rig,
		humanoid = hum,
		root = rig.PrimaryPart :: BasePart,
		homePos = pos,
		level = tier.mobLevel,
		baseMaxHp = tier.mobHp,
		maxHp = tier.mobHp,
		baseAttackDamage = tier.mobAttack,
		attackDamage = tier.mobAttack,
		attackRange = 8.5,
		aggroRange = EnemyAIBehaviors.HYSTERESIS.alertEnter,
		baseTelegraphDuration = 0.85,
		telegraphDuration = 0.85,
		baseAttackRadius = 9,
		attackRadius = 9,
		phase = 1,
		staggeredUntil = 0,
		ccImmuneUntil = 0,
		attackCooldownUntil = 0,
		attacksSinceBreather = 0,
		breatherUntil = 0,
		strafeDir = 1,
		lastPathTime = 0,
		currentWaypoints = {},
		waypointIndex = 1,
		pathBlockedConn = nil,
		killXp = math.max(25, math.floor(tier.questXpMob * 0.22)),
		totalDamageDealt = 0,
		scaledAttackers = 0,
		lastAttackerHitAt = 0,
		lightM1Streak = 0,
		lastLightM1At = 0,
		reactiveGuardUntil = 0,
		npcGuardBreakIcdUntil = 0,
		steeringWeights = nil,
		contributors = {},
		alive = true,
	}
	activeEnemies[rig] = enemy
	bindEnemyDestroying(enemy)
	runLoop(enemy)
end

function EnemyAIServer.spawnIslandBoss(islandIndex: number, pos: Vector3)
	local isl = Islands.getByIndex(islandIndex)
	if not isl then return end
	local tier = MobScalingFormula.getIslandCombatTier(isl.index, isl.minLevel, isl.maxLevel)
	local arch = BossArchetypeConfig.getForIsland(islandIndex)
	local bossMaxHp = math.max(100, math.floor(tier.bossHp * arch.hpMult + 0.5))
	local rig = NpcRigBuilder.buildRig({
		name = isl.bossName or ("Island #" .. tostring(islandIndex) .. " Boss"),
		title = string.format("LV.%d BOSS %s · %s (AUTO-AURA)", tier.bossLevel, arch.titleBadge, isl.bossPathway or "PATHWAY"),
		position = pos,
		scale = 1.85,
		maxHp = bossMaxHp,
		walkSpeed = math.max(12, math.floor(15 * arch.speedMult + 0.5)),
		skinColor = Color3.fromRGB(72, 58, 76),
		torsoColor = Color3.fromRGB(32, 24, 42),
		limbColor = Color3.fromRGB(38, 30, 48),
		accentColor = arch.accentColor,
		eyeColor = Color3.fromRGB(217, 112, 48),
		cloakColor = Color3.fromRGB(68, 22, 34),
		hasCrown = true,
		weaponColor = arch.accentColor,
		isBoss = true,
	})
	local hum = rig:FindFirstChildOfClass("Humanoid") :: Humanoid
	EnemyAIBehaviors.stripHumanoidStates(hum)
	rig:SetAttribute("TelegraphClass", arch.telegraphClass)
	rig.Parent = enemyFolder
	local enemy: EnemyInstance = {
		islandIndex = islandIndex,
		name = rig.Name,
		pathwayName = isl.bossPathway or "Fog Seer",
		archetypeFamily = arch.family,
		archetypeBadge = arch.titleBadge,
		breatherMinSec = arch.breatherMinSec,
		breatherMaxSec = arch.breatherMaxSec,
		patrolArchetype = "PairedSentryPatrol",
		aiState = "Idle",
		ringKind = "Polearm",
		rankNum = MasteryConfig.assertNPCPassSeaLimits(1, true, math.max(6, 8 - math.floor((islandIndex - 1) / 7))),
		mobTierIndex = 4,
		isBoss = true,
		hasAutoAura = true,
		model = rig,
		humanoid = hum,
		root = rig.PrimaryPart :: BasePart,
		homePos = pos,
		level = tier.bossLevel,
		baseMaxHp = bossMaxHp,
		maxHp = bossMaxHp,
		baseAttackDamage = tier.bossAttack,
		attackDamage = tier.bossAttack,
		attackRange = 13,
		aggroRange = 75,
		baseTelegraphDuration = arch.telegraphSec,
		telegraphDuration = arch.telegraphSec,
		baseAttackRadius = 15,
		attackRadius = 15,
		phase = 1,
		staggeredUntil = 0,
		ccImmuneUntil = 0,
		attackCooldownUntil = 0,
		attacksSinceBreather = 0,
		breatherUntil = 0,
		strafeDir = 1,
		lastPathTime = 0,
		currentWaypoints = {},
		waypointIndex = 1,
		pathBlockedConn = nil,
		killXp = math.max(90, math.floor(tier.questXpBoss * 0.30)),
		totalDamageDealt = 0,
		scaledAttackers = 0,
		lastAttackerHitAt = 0,
		lightM1Streak = 0,
		lastLightM1At = 0,
		reactiveGuardUntil = 0,
		npcGuardBreakIcdUntil = 0,
		steeringWeights = nil,
		contributors = {},
		alive = true,
	}
	activeEnemies[rig] = enemy
	bindEnemyDestroying(enemy)
	pushBossAliveToMapBoard(islandIndex, true)
	runLoop(enemy)
end

local function populateIslandIfNeeded(islandIndex: number)
	if spawnedIslands[islandIndex] then return end
	spawnedIslands[islandIndex] = true
	local mobSpawns = WorldBuilder.ISLAND_MOB_SPAWNS[islandIndex]
	if mobSpawns then
		for _, p in ipairs(mobSpawns) do
			EnemyAIServer.spawnIslandMob(islandIndex, p)
		end
	end
	local bossPos = WorldBuilder.ISLAND_BOSS_SPAWNS[islandIndex]
	if bossPos then EnemyAIServer.spawnIslandBoss(islandIndex, bossPos) end
end

function EnemyAIServer.start()
	table.clear(activeEnemies)
	table.clear(spawnedIslands)
	table.clear(frozenUntilByEnemy)
	table.clear(cachedTargets)
	table.clear(cachedSteering)
	table.clear(bossIntroSeenByModel)
	pcall(function() ParallelWorkerPool.init() end)
	pcall(function() CrowdCombatDirector.init() end)

	if not playerRemovingHooked and Players.PlayerRemoving then
		playerRemovingHooked = true
		Players.PlayerRemoving:Connect(function(leaving: Player)
			CrowdCombatDirector.cleanupTarget(leaving)
			for _, enemy in pairs(activeEnemies) do
				enemy.contributors[leaving] = nil
			end
		end)
	end

	local old = Workspace:FindFirstChild("TarosEnemies")
	if old then old:Destroy() end
	enemyFolder = Instance.new("Folder")
	enemyFolder.Name = "TarosEnemies"
	enemyFolder.Parent = Workspace
	populateIslandIfNeeded(1)

	task.spawn(function()
		while true do
			task.wait(TARGET_SCAN_INTERVAL_SEC)
			CrowdCombatDirector.tick()
			local mobs: { ParallelWorkerPool.MobScanSpec } = {}
			local steerSpecs: { ContextSteeringSolver.SteeringInput } = {}
			local maxRange = 0
			for model, enemy in pairs(activeEnemies) do
				if enemy.alive and enemy.root and enemy.root.Parent then
					local ep, hp = enemy.root.Position, enemy.homePos
					if enemy.aggroRange > maxRange then maxRange = enemy.aggroRange end
					table.insert(mobs, {
						id = model,
						x = ep.X,
						y = ep.Y,
						z = ep.Z,
						homeX = hp.X,
						homeY = hp.Y,
						homeZ = hp.Z,
						aggroRange = enemy.aggroRange,
					})
				end
			end
			if #mobs == 0 then continue end
			local playersList: { ParallelWorkerPool.PlayerScanSpec } = {}
			local rootByPlayer: { [Player]: BasePart } = {}
			for _, p in ipairs(Players:GetPlayers()) do
				local char = p.Character
				local hum = char and char:FindFirstChildOfClass("Humanoid")
				local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
				if hum and hrp and hum.Health > 0 then
					rootByPlayer[p] = hrp
					table.insert(playersList, { id = p, x = hrp.Position.X, y = hrp.Position.Y, z = hrp.Position.Z })
				end
			end
			local scanNow = os.clock()
			local results = ParallelWorkerPool.runBatchTargetScan(mobs, playersList, math.max(60, maxRange))
			for _, mob in ipairs(mobs) do
				local model = mob.id :: Model
				local res = results[model]
				local targetPlayer = if res then res.targetId :: Player? else nil
				local targetRoot = if targetPlayer then rootByPlayer[targetPlayer] else nil
				cachedTargets[model] = {
					root = targetRoot,
					player = targetPlayer,
					dist = if res then res.dist else mob.aggroRange,
					updatedAt = scanNow,
				}
				local enemy = activeEnemies[model]
				if enemy and targetRoot then
					local sp = if WorldBuilder.SAFE_PIER_ZONES then WorldBuilder.SAFE_PIER_ZONES[enemy.islandIndex] else nil
					table.insert(steerSpecs, {
						id = model,
						x = mob.x,
						z = mob.z,
						targetX = targetRoot.Position.X,
						targetZ = targetRoot.Position.Z,
						ringKind = enemy.ringKind,
						strafeSign = enemy.strafeDir,
						safePiers = if sp then { { x = sp.center.X, z = sp.center.Z, radius = sp.radius } } else nil,
						prevWeights = enemy.steeringWeights,
					})
				end
			end
			if #steerSpecs > 0 then
				for _, sRes in ipairs(ParallelWorkerPool.runBatchSteering(steerSpecs)) do
					local m = sRes.id :: Model
					cachedSteering[m] = sRes
					local e = activeEnemies[m]
					if e then e.steeringWeights = sRes.weights end
				end
			end
		end
	end)

	task.spawn(function()
		while true do
			task.wait(2.0)
			for _, player in ipairs(Players:GetPlayers()) do
				local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
				if hrp then
					local nearest = Islands.getNearestIsland(hrp.Position)
					if nearest.index >= 1 and (hrp.Position - nearest.center).Magnitude <= 650 then populateIslandIfNeeded(nearest.index) end
				end
			end
		end
	end)
end

function EnemyAIServer.purgeNear(center: Vector3, radius: number): number
	local purged = 0
	local toClear: { { model: Model, enemy: EnemyInstance } } = {}
	for model, enemy in pairs(activeEnemies) do
		if enemy.alive and enemy.root and enemy.root.Parent and (enemy.root.Position - center).Magnitude <= radius then
			enemy.alive = false
			CrowdCombatDirector.releaseToken(model, "death")
			cleanupEnemyPath(enemy)
			frozenUntilByEnemy[model] = nil
			cachedTargets[model] = nil
			cachedSteering[model] = nil
			bossIntroSeenByModel[model] = nil
			table.clear(enemy.contributors)
			table.insert(toClear, { model = model, enemy = enemy })
		end
	end
	for _, item in ipairs(toClear) do
		activeEnemies[item.model] = nil
		if item.enemy.isBoss then pushBossAliveToMapBoard(item.enemy.islandIndex, false) end
		if item.model.Parent then item.model:Destroy() end
		purged += 1
	end
	return purged
end

function EnemyAIServer.freezeDome(center: Vector3, radius: number, durationSec: number): number
	local untilTs = os.clock() + math.max(1, durationSec)
	local count = 0
	for model, enemy in pairs(activeEnemies) do
		if enemy.alive and enemy.root and enemy.root.Parent and (enemy.root.Position - center).Magnitude <= radius then
			frozenUntilByEnemy[model] = untilTs
			enemy.staggeredUntil = math.max(enemy.staggeredUntil or 0, untilTs)
			CrowdCombatDirector.releaseToken(model, "hitstun")
			enemy.root.AssemblyLinearVelocity = Vector3.zero
			enemy.humanoid:MoveTo(enemy.root.Position)
			count += 1
		end
	end
	return count
end

return EnemyAIServer
