--!strict
-- 100% Humanoid Hostile NPCs & Player-Parity Island Bosses across Islands #1..#20
-- Enforces:
--   * Zero creatures/animals (100% humanoid Roblox rigs)
--   * StartingMobAttack(N) == MainBossAttack(N - 5) open-sailing scaling
--   * Boss Auto-Aura (pierces Elemental reflex automatically)
--   * STRICT Quest-Only Verits (V|) & Boss Bounty Tarots (no raw Verit drops without an active quest!)

local Debris = game:GetService("Debris")
local PathfindingService = game:GetService("PathfindingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BossArchetypeConfig = require(Shared:WaitForChild("BossArchetypeConfig"))
local CombatConfig = require(Shared:WaitForChild("CombatConfig"))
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

local NpcRigBuilder = require(script.Parent:WaitForChild("NpcRigBuilder"))
local ParallelWorkerPool = require(script.Parent:WaitForChild("ParallelWorkerPool"))
local PlayerDataService = require(script.Parent:WaitForChild("PlayerDataService"))
local PotionDropResolver = require(script.Parent:WaitForChild("PotionDropResolver"))
local QuestService = require(script.Parent:WaitForChild("QuestService"))
local TelemetryService = require(script.Parent:WaitForChild("TelemetryService"))
local TitleService = require(script.Parent:WaitForChild("TitleService"))
local WorldBuilder = require(script.Parent:WaitForChild("WorldBuilder"))

local AnimationRegistry: any = nil
do
	local animMod = Shared:FindFirstChild("AnimationRegistry")
	if animMod then
		local ok, mod = pcall(require, animMod)
		if ok then
			AnimationRegistry = mod
		end
	end
end

local SeaMapBoardService: any = nil
local function pushBossAliveToMapBoard(islandIndex: number, alive: boolean)
	if not SeaMapBoardService then
		local boardMod = script.Parent:FindFirstChild("SeaMapBoardService")
		if boardMod then
			local ok, mod = pcall(require, boardMod)
			if ok then
				SeaMapBoardService = mod
			end
		end
	end
	if SeaMapBoardService and type(SeaMapBoardService.setBossAlive) == "function" then
		local isl = Islands.getByIndex(islandIndex)
		if isl and isl.id then
			pcall(SeaMapBoardService.setBossAlive, isl.id, alive)
		end
	end
end

export type ContributorInfo = {
	dmg: number,
	masteryKey: string,
}

export type EnemyInstance = {
	islandIndex: number,
	name: string,
	pathwayName: string,
	archetypeFamily: string?,
	archetypeBadge: string?,
	breatherMinSec: number?,
	breatherMaxSec: number?,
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
	contributors: { [Player]: ContributorInfo },
	alive: boolean,
}

export type TelegraphCue = "Parryable" | "Unblockable"
export type TelegraphMarker = "ParryWindow" | "GuardBreak"
export type TelegraphShape = "AmberRing" | "CrimsonWedge"
export type BossPattern = "DashCleave" | "RadialBurst" | "Phase2Barrage" | "PathwaySignature"

local AMBER_PARRY_COLOR = Color3.fromRGB(214, 168, 52) -- Matte Amber Border Ring (0.28s R-Parryable)
local CRIMSON_GUARD_BREAK_COLOR = Color3.fromRGB(204, 54, 62) -- Matte Crimson Directional Wedge / Impact Ring
local PARRYABLE_COLOR = AMBER_PARRY_COLOR
local UNBLOCKABLE_COLOR = CRIMSON_GUARD_BREAK_COLOR
local PATH_RECOMPUTE_SEC = 0.45
local TARGET_SCAN_INTERVAL_SEC = 0.25

local EnemyAIServer = {}
local activeEnemies: { [Model]: EnemyInstance } = {}
local spawnedIslands: { [number]: boolean } = {}
local frozenUntilByEnemy: { [Model]: number } = {}
local cachedTargets: { [Model]: { root: BasePart?, dist: number, updatedAt: number } } = {}
local animSeqCounter = 0
local enemyFolder: Folder

local function clampMatteColor(c: Color3): Color3
	return Color3.fromRGB(
		math.clamp(math.floor(c.R * 255 + 0.5), 0, 217),
		math.clamp(math.floor(c.G * 255 + 0.5), 0, 217),
		math.clamp(math.floor(c.B * 255 + 0.5), 0, 217)
	)
end

local function scheduleDebris(inst: Instance, lifetime: number)
	local life = math.max(0.1, lifetime)
	local ok = pcall(function()
		Debris:AddItem(inst, life)
	end)
	if not ok then
		task.delay(life, function()
			if inst and inst.Parent then
				inst:Destroy()
			end
		end)
	end
end

-- Resolves matte PBR telegraph metadata directly from AnimationRegistry clip markers.
function EnemyAIServer.resolveBossTelegraphFromClip(
	clipId: string?,
	fallbackCue: TelegraphCue
): (TelegraphCue, TelegraphMarker, TelegraphShape, Color3, number)
	local foundGuardBreak = false
	local foundParryWindow = false
	local markerTime = 0

	if clipId and AnimationRegistry and type(AnimationRegistry.getClip) == "function" then
		local ok, def = pcall(AnimationRegistry.getClip, clipId)
		if ok and type(def) == "table" and type(def.keyframes) == "table" then
			for _, kf in ipairs(def.keyframes) do
				if type(kf.markers) == "table" then
					for _, mSpec in ipairs(kf.markers) do
						local mName = mSpec and mSpec.name
						if mName == "GuardBreak" then
							foundGuardBreak = true
							markerTime = tonumber(kf.time) or 0
						elseif mName == "ParryWindow" and not foundParryWindow then
							foundParryWindow = true
							if not foundGuardBreak then
								markerTime = tonumber(kf.time) or 0
							end
						end
					end
				end
			end
		end
	end

	if foundGuardBreak or fallbackCue == "Unblockable" then
		return "Unblockable", "GuardBreak", "CrimsonWedge", CRIMSON_GUARD_BREAK_COLOR, markerTime
	end
	if foundParryWindow or fallbackCue == "Parryable" then
		return "Parryable", "ParryWindow", "AmberRing", AMBER_PARRY_COLOR, markerTime
	end
	return "Parryable", "ParryWindow", "AmberRing", AMBER_PARRY_COLOR, markerTime
end

local function emitTelegraphCue(
	origin: Vector3,
	groundPos: Vector3,
	radius: number,
	duration: number,
	fallbackCue: TelegraphCue,
	clipId: string?,
	direction: Vector3?,
	customColor: Color3?
)
	local resolvedCue, markerName, telegraphShape, baseColor, markerTime =
		EnemyAIServer.resolveBossTelegraphFromClip(clipId, fallbackCue)
	local safeCol = clampMatteColor(customColor or baseColor)
	local payload: { [string]: any } = {
		kind = "TelegraphCue",
		position = Vector3.new(groundPos.X, math.max(1.6, groundPos.Y), groundPos.Z),
		origin = origin,
		telegraphCue = resolvedCue,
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
		task.delay(markerTime, function()
			EnemyAIServer.fireCombatFeedbackNearby(origin, CombatConfig.SPATIAL_VFX_RADIUS, payload)
		end)
	else
		EnemyAIServer.fireCombatFeedbackNearby(origin, CombatConfig.SPATIAL_VFX_RADIUS, payload)
	end
end

local function triggerBossAnimClip(enemy: EnemyInstance, clipId: string)
	if AnimationRegistry and type(AnimationRegistry.getClip) == "function" then
		local ok, def = pcall(AnimationRegistry.getClip, clipId)
		if ok and def == nil then
			return
		end
	end
	animSeqCounter += 1
	pcall(function()
		enemy.model:SetAttribute("ActiveAnimClip", clipId)
		enemy.model:SetAttribute("ActiveAnimSeq", animSeqCounter)
		enemy.model:SetAttribute("ActiveAnimAt", os.clock())
	end)
	EnemyAIServer.fireCombatFeedbackNearby(enemy.root.Position, CombatConfig.SPATIAL_VFX_RADIUS, {
		kind = "AnimClip",
		model = enemy.model,
		clipId = clipId,
		seq = animSeqCounter,
		position = enemy.root.Position,
	})
end

local function spawnTelegraphRing(position: Vector3, radius: number, duration: number, cue: TelegraphCue, customColor: Color3?)
	local color = clampMatteColor(customColor or (if cue == "Unblockable" then CRIMSON_GUARD_BREAK_COLOR else AMBER_PARRY_COLOR))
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
	ring.Parent = enemyFolder
	pcall(function()
		TweenService:Create(ring, TweenInfo.new(math.max(0.08, duration), Enum.EasingStyle.Linear), {
			Size = Vector3.new(0.18, radius * 2, radius * 2),
			Transparency = 0.36,
		}):Play()
	end)
	scheduleDebris(ring, duration + 0.06)

	if cue == "Unblockable" then
		-- Double-layered matte crimson impact ring (SmoothPlastic, RGB <= 217)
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
		outer.Parent = enemyFolder
		scheduleDebris(outer, duration + 0.06)
	end
end

local function spawnLineTelegraph(origin: Vector3, dir: Vector3, width: number, length: number, duration: number, cue: TelegraphCue)
	local flatDir = Vector3.new(dir.X, 0, dir.Z)
	if flatDir.Magnitude < 0.01 then
		flatDir = Vector3.new(0, 0, -1)
	else
		flatDir = flatDir.Unit
	end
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
	rect.Parent = enemyFolder
	pcall(function()
		TweenService:Create(rect, TweenInfo.new(math.max(0.08, duration), Enum.EasingStyle.Linear), {
			Size = Vector3.new(width, 0.18, length),
			CFrame = CFrame.lookAt(Vector3.new(endCenter.X, y, endCenter.Z), Vector3.new(endCenter.X + flatDir.X, y, endCenter.Z + flatDir.Z)),
			Transparency = 0.34,
		}):Play()
	end)
	scheduleDebris(rect, duration + 0.06)
end

function EnemyAIServer.fireCombatFeedbackNearby(
	origin: Vector3,
	radius: number,
	payload: { [string]: any },
	alwaysInclude: { Player }?
)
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
			if (hrp and (hrp.Position - enemy.root.Position).Magnitude <= CombatConfig.SPATIAL_VFX_RADIUS + 40) or enemy.contributors[p] ~= nil then
				ev:FireClient(p, payload)
			end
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

function EnemyAIServer.getEnemiesFolder(): Folder
	return enemyFolder
end

function EnemyAIServer.getEnemyFromModel(model: Model): EnemyInstance?
	return activeEnemies[model]
end

function EnemyAIServer.damageEnemy(enemy: EnemyInstance, attacker: Player, amount: number, masteryKey: string, isCrit: boolean?, label: string?)
	if not enemy.alive or enemy.humanoid.Health <= 0 then return end

	local contrib = enemy.contributors[attacker]
	if not contrib then
		contrib = { dmg = 0, masteryKey = masteryKey }
		enemy.contributors[attacker] = contrib
	else
		contrib.masteryKey = masteryKey
	end

	-- Multi-attacker Boss HP scaling: baseHp * (1 + 0.45 * clamp(attackers - 1, 0, 5))
	if enemy.isBoss then
		local attackerCount = 0
		for p, _ in pairs(enemy.contributors) do
			if p.Parent == Players then
				attackerCount += 1
			end
		end
		if attackerCount > enemy.scaledAttackers then
			local extra = math.clamp(attackerCount - 1, 0, CombatConfig.BOSS_HP_SCALE_MAX_EXTRA)
			local newMax = math.floor(enemy.baseMaxHp * (1 + CombatConfig.BOSS_HP_SCALE_PER_PLAYER * extra) + 0.5)
			if newMax > enemy.maxHp then
				local deltaHp = newMax - enemy.maxHp
				enemy.maxHp = newMax
				enemy.humanoid.MaxHealth = newMax
				enemy.humanoid.Health = math.min(newMax, enemy.humanoid.Health + deltaHp)
			end
			enemy.scaledAttackers = attackerCount
		end
	end

	local finalDmg = math.max(1, math.floor(amount + 0.5))
	if os.clock() < enemy.staggeredUntil then
		finalDmg = math.floor(finalDmg * 1.35 + 0.5)
	end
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

	if enemy.isBoss and enemy.phase == 1 and enemy.humanoid.Health > 0 and enemy.humanoid.Health <= enemy.maxHp * 0.5 then
		enemy.phase = 2
		enemy.attackDamage = math.floor(enemy.baseAttackDamage * 1.2)
		enemy.telegraphDuration = 0.68
		enemy.attackRadius = 19
		NpcRigBuilder.setBossPhase2Visuals(enemy.model, true)
		EnemyAIServer.fireCombatFeedbackNearby(enemy.root.Position, CombatConfig.SPATIAL_VFX_RADIUS, {
			kind = "ImpactBurst",
			position = enemy.root.Position,
			radius = 22,
			color = UNBLOCKABLE_COLOR,
			telegraphCue = "Unblockable",
		})
		broadcastBossState(enemy)
	elseif enemy.isBoss then
		broadcastBossState(enemy)
	end

	if enemy.humanoid.Health <= 0 and enemy.alive then
		enemy.alive = false
		cleanupEnemyPath(enemy)
		if enemy.isBoss then
			broadcastBossState(nil)
			pushBossAliveToMapBoard(enemy.islandIndex, false)
			Remotes.getEvent("ServerTicker"):FireAllClients({
				text = string.format("[BOSS SLAIN] %s defeated %s!", attacker.Name, enemy.name),
				color = Color3.fromRGB(217, 186, 72),
			})
		end

		-- STRICT QUEST-ONLY VERITS: kills award Character XP + Item Mastery EXP + Humanoid Alchemy Reagents;
		-- Verits (V|) & Boss Tarots are paid exclusively upon Quest completion!
		-- Boss credit requires >= 8% damage share (or killer blow).
		local totalDmg = math.max(1, enemy.totalDamageDealt)
		local deathPos = enemy.root.Position
		QuestService.onEnemyKilled(attacker, enemy.islandIndex, enemy.isBoss, enemy.contributors, totalDmg, deathPos)
		for player, info in pairs(enemy.contributors) do
			if player.Parent == Players then
				local share = info.dmg / totalDmg
				local qualifies = (not enemy.isBoss) or (share >= CombatConfig.BOSS_CREDIT_MIN_SHARE) or (player == attacker)
				if qualifies then
					local masteryGain = if enemy.isBoss then 18 else 6
					PlayerDataService.grantCharacterXp(player, enemy.killXp, info.masteryKey, masteryGain)
					PotionDropResolver.resolveHumanoidKillDrops(
						player,
						enemy.islandIndex,
						enemy.isBoss,
						if player == attacker and enemy.isBoss then math.max(share, 0.10) else share,
						enemy.mobTierIndex
					)

					-- Record defeated Boss Island (JSON-safe string key) for Sea 2 Ferryman Gate eligibility
					if enemy.isBoss then
						local bossSession = PlayerDataService.getSession(player)
						if bossSession then
							local bp = bossSession.profile :: any
							bp.defeatedBossIslands = bp.defeatedBossIslands or {}
							local bKey = tostring(enemy.islandIndex)
							if not bp.defeatedBossIslands[bKey] then
								bp.defeatedBossIslands[bKey] = true
								bossSession.dirty = true
							end
						end
					end

					-- 0.5x Boss Accessory Drop (Hard Pity + Duplicate Auto-Salvage) & Bound Relic Drop (Hard Pity = 8)
					if enemy.isBoss and (share >= 0.10 or player == attacker) then
						local session = PlayerDataService.getSession(player)
						if session then
							local p = session.profile :: any
							p.ownedAccessories = p.ownedAccessories or {}
							p.bossAccessoryPity = p.bossAccessoryPity or {}
							p.ownedRelics = p.ownedRelics or {}
							p.boundRelicPity = p.boundRelicPity or {}

							-- 1) 60 Boss Wearable Accessories (e.g. #20 drops both capstone entries)
							local bossAccList = BossAccessoryRegistry.getForFirstSeaIsland(enemy.islandIndex)
							for _, bAcc in ipairs(bossAccList) do
								local pityVal = (p.bossAccessoryPity[bAcc.id] or 0) + 1
								local hit = (pityVal >= bAcc.hardPityKills) or (math.random() <= bAcc.dropChance)
								if hit then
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
									p.bossAccessoryPity[bAcc.id] = pityVal
									session.dirty = true
								end
							end

							-- 2) 12 Grade 2/1/0 Boss-Drop Bound Relics (Hard Pity = 8 Kills)
							local bossRelics = BoundRelicRegistry.getForBossIsland(enemy.islandIndex)
							for _, rel in ipairs(bossRelics) do
								local rPity = (p.boundRelicPity[rel.id] or 0) + 1
								local rHit = (rPity >= rel.hardPityKills) or (math.random() <= rel.dropChance)
								if rHit then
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
									p.boundRelicPity[rel.id] = rPity
									session.dirty = true
								end
							end
						end
					end
				elseif enemy.isBoss then
					PlayerDataService.notify(
						player,
						string.format("Boss credit requires >= %d%% dmg (yours: %.1f%%).", math.floor(CombatConfig.BOSS_CREDIT_MIN_SHARE * 100), share * 100),
						Color3.fromRGB(217, 158, 92)
					)
				end
			end
		end

		local idx = enemy.islandIndex
		local isBoss = enemy.isBoss
		local home = enemy.homePos
		activeEnemies[enemy.model] = nil
		frozenUntilByEnemy[enemy.model] = nil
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
		color = if isUnblockable then UNBLOCKABLE_COLOR elseif enemy.isBoss then PARRYABLE_COLOR else Color3.fromRGB(217, 62, 68),
		telegraphCue = cue,
	})

	local now = os.clock()
	for _, player in ipairs(Players:GetPlayers()) do
		local char = player.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local session = PlayerDataService.getSession(player)
		if hum and hrp and session and hum.Health > 0 then
			local dist = (Vector3.new(hrp.Position.X, strikePos.Y, hrp.Position.Z) - strikePos).Magnitude
			if dist <= radius then
				local sAny = session :: any
				local pAny = session.profile :: any
				local derived = StatConfig.computeDerived(session.profile.stats)
				local activeHerb = if pAny.activeHerbId then SpiritHerbRegistry.get(pAny.activeHerbId) else nil

				-- Compute Elemental Guard Bar max (10 base, scales up to 20 via Aura stage & Herb mastery)
				local elemMax = CombatConfig.ELEMENTAL_BAR_MAX or 10
				if activeHerb and activeHerb.family == "Elemental" then
					local hMastery = session.profile.masteryArchive["herb:" .. activeHerb.id] or 1
					elemMax = math.min(
						CombatConfig.ELEMENTAL_BAR_MAX_SCALED or 20,
						elemMax + (pAny.auraStage or 0) + math.min(5, math.floor(hMastery / 80))
					)
					if typeof(sAny.elementalBar) ~= "number" then
						sAny.elementalBar = elemMax
					end
					sAny.elementalBarMax = elemMax
				end

				local inParryWhiff = now < (sAny.parryWhiffUntil or 0)
				local graceSec = CombatConfig.FORESIGHT_TRICK_GRACE_SEC or 0.18
				local inQuickSense = session.foresightActive and not isUnblockable and (now - (sAny.foresightToggledOnAt or -10)) <= graceSec

				-- 1. Elemental Reflex Charge Bar (10-20 charges vs non-Aura mobs; Bosses always pierce)
				if activeHerb and activeHerb.family == "Elemental" and not enemy.hasAutoAura and session.profile.level >= enemy.level and (sAny.elementalBar or 0) >= 1 and now >= (session.stunUntil or 0) then
					sAny.elementalBar = math.max(0, (sAny.elementalBar or 1) - 1)
					sAny.elementalLastChipTime = now
					PlayerDataService.notify(player, string.format("ELEMENTAL REFLEX! (%d/%d %s)", sAny.elementalBar, elemMax, activeHerb.name), activeHerb.color)
					EnemyAIServer.fireCombatFeedbackNearby(hrp.Position, CombatConfig.SPATIAL_VFX_RADIUS, { kind = "DodgeFlash", position = hrp.Position }, { player })
				-- 2. Dash i-Frames (Q) ALWAYS dodge both Parryable and Unblockable
				elseif now <= session.iframeUntil then
					PlayerDataService.notify(player, "PERFECT DODGE!", Color3.fromRGB(98, 214, 217))
					EnemyAIServer.fireCombatFeedbackNearby(hrp.Position, CombatConfig.SPATIAL_VFX_RADIUS, { kind = "DodgeFlash", position = hrp.Position }, { player })
				else
					-- 3. Foresight Auto-Dodge (smooth 6.0s regen & 3.5s break lock on guard-breakers)
					local foresightHandled = false
				if session.foresightActive and (session.foresightDodges > 0 or inQuickSense or isUnblockable) then
					local eqAgg = EquipmentStatAggregator.recalculate(session.profile, nil)
					local maxD = CombatConfig.INSTINCT_MAX_DODGES + eqAgg.bonusInstinctDodges
					if not sAny.foresightState then
						sAny.foresightState = EquipmentStatAggregator.initForesightState(maxD)
					end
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
							PlayerDataService.notify(player, "FORESIGHT BROKEN! (GUARD-BREAK · 3.5s lock)", UNBLOCKABLE_COLOR)
							hum:TakeDamage(math.max(1, math.floor(damage * 0.85)))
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
				if foresightHandled then
					continue
				end
				-- 4. Critical Parry (R) — 0.28s active window, only valid against Parryable cues and outside ParryWhiff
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
					EnemyAIServer.damageEnemy(enemy, player, damage * CombatConfig.PARRY_REFLECT_RATIO, "melee:combat", true, "PARRIED!")
					PlayerDataService.notify(player, "CRITICAL PARRY! Enemy Staggered!", PARRYABLE_COLOR)
					EnemyAIServer.fireCombatFeedbackNearby(hrp.Position, CombatConfig.SPATIAL_VFX_RADIUS, { kind = "ParryFlash", position = hrp.Position }, { player })
					PlayerDataService.syncClient(player)
				-- 5. HoldBlock Posture (100 max; 1.2x posture damage during ParryWhiff; Guard Break -> 1.4s stagger)
				elseif sAny.blocking == true and not isUnblockable and now >= (sAny.guardBrokenUntil or 0) and now >= (session.stunUntil or 0) then
					local postureMult = if inParryWhiff then 1.2 else 1.0
					local postureDmg = (if enemy.isBoss then 32 else 18) * postureMult
					sAny.posture = (sAny.posture or 0) + postureDmg
					sAny.lastPostureHitTime = now
					if sAny.posture >= CombatConfig.HOLD_BLOCK_POSTURE_MAX then
						sAny.posture = 0
						sAny.blocking = false
						sAny.guardBrokenUntil = now + CombatConfig.GUARD_BREAK_STAGGER_SEC
						session.stunUntil = math.max(session.stunUntil or 0, now + CombatConfig.GUARD_BREAK_STAGGER_SEC)
						PlayerDataService.notify(player, "GUARD BROKEN! (Staggered 1.4s)", UNBLOCKABLE_COLOR)
						EnemyAIServer.fireCombatFeedbackNearby(hrp.Position, CombatConfig.SPATIAL_VFX_RADIUS, {
							kind = "BufferedStun",
							position = hrp.Position,
							duration = CombatConfig.GUARD_BREAK_STAGGER_SEC,
							reason = "GuardBreak",
						}, { player })
						hum:TakeDamage(math.max(1, math.floor(damage * 0.50 + 0.5)))
					else
						local chipDmg = math.max(1, math.floor(damage * 0.10 + 0.5))
						hum:TakeDamage(chipDmg)
						PlayerDataService.notify(player, string.format("BLOCKED (%d/%d posture)", math.floor(sAny.posture), CombatConfig.HOLD_BLOCK_POSTURE_MAX), Color3.fromRGB(204, 212, 217))
					end
					PlayerDataService.syncClient(player)
				-- 6. Normal Hit (Boss Auto-Aura pierces Elemental bar!)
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
					-- #20 Reflect Strike passive
					if passiveDef and passiveDef.id == "reflect_strike" then
						EnemyAIServer.damageEnemy(enemy, player, mitigated * 0.12, "melee:combat", false, "REFLECT!")
					end
					-- Tag combat + track progressive hitstun decay (h >= 13 -> floor 0.20, cap 16 -> BufferedStun 1.75s)
					session.combatTagUntil = now + 15
					sAny.lastDamageTakenAt = now
					if (now - (sAny.lastHitstunTime or 0)) > CombatConfig.HITSTUN_RESET_WINDOW_SEC then
						sAny.hitstunComboCount = 0
					end
					sAny.lastHitstunTime = now
					local hCount = (sAny.hitstunComboCount or 0) + 1
					sAny.hitstunComboCount = hCount
					local stunMult = if hCount >= CombatConfig.HITSTUN_DECAY_START
						then math.max(CombatConfig.HITSTUN_FLOOR, 1.0 - 0.10 * (hCount - (CombatConfig.HITSTUN_DECAY_START - 1)))
						else 1.0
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
						if stunDur > 0.05 then
							session.stunUntil = math.max(session.stunUntil or 0, now + stunDur)
						end
					end
					hum:TakeDamage(mitigated)
					if enemy.isBoss and enemy.archetypeFamily == "SanguineVerdant" and enemy.alive and enemy.humanoid.Health > 0 then
						local healAmt = math.max(1, math.floor(enemy.maxHp * 0.04 + 0.5))
						enemy.humanoid.Health = math.min(enemy.maxHp, enemy.humanoid.Health + healAmt)
						broadcastBossState(enemy)
					end
				end
				end
			end
		end
	end
end

local function selectBossPattern(enemy: EnemyInstance, targetDist: number): BossPattern
	local roll = math.random()
	if enemy.phase >= 2 and roll < 0.30 then
		return "Phase2Barrage"
	end
	if roll >= (if enemy.phase >= 2 then 0.30 else 0.0) and roll < (if enemy.phase >= 2 then 0.62 else 0.30) then
		return "PathwaySignature"
	end
	if targetDist >= 14 and targetDist <= 45 then
		return "DashCleave"
	end
	return "RadialBurst"
end

local function executeDashCleave(enemy: EnemyInstance, targetRoot: BasePart)
	local startPos = enemy.root.Position
	local flatDelta = Vector3.new(targetRoot.Position.X - startPos.X, 0, targetRoot.Position.Z - startPos.Z)
	local dir = if flatDelta.Magnitude > 0.1 then flatDelta.Unit else enemy.root.CFrame.LookVector
	local length = 34
	local width = 8

	spawnLineTelegraph(startPos, dir, width, length, enemy.telegraphDuration, "Parryable")
	emitTelegraphCue(startPos, startPos + dir * (length * 0.5) - Vector3.new(0, 2.6, 0), width * 0.75, enemy.telegraphDuration, "Parryable", nil, dir, AMBER_PARRY_COLOR)
	task.wait(enemy.telegraphDuration)
	if not enemy.alive or os.clock() < enemy.staggeredUntil then return end

	-- Raycast wall clamp for safe lunge
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { enemy.model, enemyFolder }
	local hit = Workspace:Raycast(startPos, dir * length, params)
	local travel = if hit then math.max(2, hit.Distance - 3.5) else length
	local endPos = startPos + dir * travel
	enemy.model:PivotTo(CFrame.lookAt(endPos, endPos + dir))

	-- Swept cleave hits along midpoint and endpoint
	applyEnemyStrike(enemy, startPos + dir * (travel * 0.5), 9, enemy.attackDamage * 0.9, "Parryable")
	applyEnemyStrike(enemy, endPos, 10.5, enemy.attackDamage, "Parryable")
end

local function executePhase2Barrage(enemy: EnemyInstance, targetRoot: BasePart)
	for _ = 1, 3 do
		if not enemy.alive or os.clock() < enemy.staggeredUntil then return end
		-- Lock each ring at spawn time so dashing cleanly dodges it
		local lockedPos = targetRoot.Position
		local ringRad = 11.5
		local telegraphSec = 0.62
		spawnTelegraphRing(lockedPos, ringRad, telegraphSec, "Unblockable", CRIMSON_GUARD_BREAK_COLOR)
		emitTelegraphCue(lockedPos, lockedPos - Vector3.new(0, 2.6, 0), ringRad, telegraphSec, "Unblockable", "boss_cataclysm_charge", nil, CRIMSON_GUARD_BREAK_COLOR)
		task.delay(telegraphSec, function()
			if enemy.alive and os.clock() >= enemy.staggeredUntil then
				applyEnemyStrike(enemy, lockedPos, ringRad, enemy.attackDamage * 0.85, "Unblockable")
			end
		end)
		task.wait(0.42)
	end
end

-- 4th Humanoid Boss Attack: 6-Archetype Pathway-driven signature pattern (ZERO creatures/animals)
local function executePathwaySignature(enemy: EnemyInstance, targetRoot: BasePart)
	local fam = enemy.archetypeFamily or ""
	local pw = enemy.pathwayName
	local startPos = enemy.root.Position
	local targetPos = targetRoot.Position
	local flatDelta = Vector3.new(targetPos.X - startPos.X, 0, targetPos.Z - startPos.Z)
	local dir = if flatDelta.Magnitude > 0.1 then flatDelta.Unit else enemy.root.CFrame.LookVector
	local right = Vector3.new(-dir.Z, 0, dir.X)
	local tSec = math.max(0.68, enemy.telegraphDuration)

	if fam == "Trickster" or pw == "Fog Seer" or pw == "Mirage Dancer" or pw == "Waking Dreamer" then
		triggerBossAnimClip(enemy, "boss_trickster_blink")
		-- Twin flanking Mirror Decoy Amber Border Rings (ParryWindow -> 0.28s R-Parryable)
		local leftPos = targetPos - right * 10
		local rightPos = targetPos + right * 10
		spawnTelegraphRing(leftPos, 10, tSec, "Parryable", AMBER_PARRY_COLOR)
		spawnTelegraphRing(rightPos, 10, tSec, "Parryable", AMBER_PARRY_COLOR)
		emitTelegraphCue(targetPos, leftPos - Vector3.new(0, 2.6, 0), 10, tSec, "Parryable", "boss_trickster_blink", nil, AMBER_PARRY_COLOR)
		emitTelegraphCue(targetPos, rightPos - Vector3.new(0, 2.6, 0), 10, tSec, "Parryable", "boss_trickster_blink", nil, AMBER_PARRY_COLOR)
		task.wait(tSec)
		if not enemy.alive or os.clock() < enemy.staggeredUntil then return end
		applyEnemyStrike(enemy, leftPos, 10, enemy.attackDamage * 0.9, "Parryable")
		applyEnemyStrike(enemy, rightPos, 10, enemy.attackDamage * 0.9, "Parryable")
	elseif fam == "Umbral" then
		triggerBossAnimClip(enemy, "boss_umbral_sweep")
		-- Veil-Step Ambush: shadow reposition behind target before Parryable Amber Border Ring strike
		local ambushPos = targetPos - dir * 8.5
		if (ambushPos - enemy.homePos).Magnitude <= 80 then
			spawnLineTelegraph(startPos, (ambushPos - startPos), 4.0, math.max(4, (ambushPos - startPos).Magnitude), tSec * 0.55, "Parryable")
		end
		spawnTelegraphRing(targetPos, 12.5, tSec, "Parryable", AMBER_PARRY_COLOR)
		emitTelegraphCue(targetPos, targetPos - Vector3.new(0, 2.6, 0), 12.5, tSec, "Parryable", "boss_umbral_sweep", dir, AMBER_PARRY_COLOR)
		task.wait(tSec)
		if not enemy.alive or os.clock() < enemy.staggeredUntil then return end
		if (ambushPos - enemy.homePos).Magnitude <= 80 then
			enemy.model:PivotTo(CFrame.lookAt(ambushPos + Vector3.new(0, 3, 0), targetPos + Vector3.new(0, 3, 0)))
		end
		applyEnemyStrike(enemy, targetPos, 12.5, enemy.attackDamage * 0.98, "Parryable")
	elseif fam == "Cataclysm" or pw == "Ash Nomad" or pw == "War Marshal" or pw == "Crimson Lunar" then
		triggerBossAnimClip(enemy, "boss_cataclysm_charge")
		-- Ember-Cone Sweep (3-point forward unparryable Crimson Directional Wedge fan)
		for i = -1, 1 do
			local angle = math.rad(i * 28)
			local cosA, sinA = math.cos(angle), math.sin(angle)
			local fDir = Vector3.new(dir.X * cosA - dir.Z * sinA, 0, dir.X * sinA + dir.Z * cosA)
			local strikePt = startPos + fDir * 20
			spawnTelegraphRing(strikePt, 9.5, tSec, "Unblockable", CRIMSON_GUARD_BREAK_COLOR)
			emitTelegraphCue(startPos, strikePt - Vector3.new(0, 2.6, 0), 9.5, tSec, "Unblockable", "boss_cataclysm_charge", fDir, CRIMSON_GUARD_BREAK_COLOR)
			task.delay(tSec, function()
				if enemy.alive and os.clock() >= enemy.staggeredUntil then
					applyEnemyStrike(enemy, strikePt, 9.5, enemy.attackDamage * 0.85, "Unblockable")
				end
			end)
		end
		task.wait(tSec)
	elseif fam == "Bulwark" or pw == "Forge Savant" or pw == "Dusk Colossus" then
		triggerBossAnimClip(enemy, "boss_bulwark_slam")
		-- Iron Bastion Leap-Slam: P1 Parryable AmberRing; P2 Heavy Slam windup -> Unblockable CrimsonWedge
		local slamPos = targetPos
		local slamCue: TelegraphCue = if enemy.phase >= 2 then "Unblockable" else "Parryable"
		local slamCol = if slamCue == "Unblockable" then CRIMSON_GUARD_BREAK_COLOR else AMBER_PARRY_COLOR
		spawnTelegraphRing(slamPos, 14, tSec, slamCue, slamCol)
		emitTelegraphCue(slamPos, slamPos - Vector3.new(0, 2.6, 0), 14, tSec, slamCue, "boss_bulwark_slam", if slamCue == "Unblockable" then dir else nil, slamCol)
		task.wait(tSec)
		if not enemy.alive or os.clock() < enemy.staggeredUntil then return end
		if (slamPos - enemy.homePos).Magnitude <= 80 then
			enemy.model:PivotTo(CFrame.lookAt(slamPos + Vector3.new(0, 3, 0), slamPos + dir + Vector3.new(0, 3, 0)))
		end
		applyEnemyStrike(enemy, slamPos, 14, enemy.attackDamage * 1.12, slamCue)
	elseif fam == "SanguineVerdant" or pw == "Verdant Matron" or pw == "Thorn Penitent" then
		triggerBossAnimClip(enemy, "boss_verdant_bloom")
		-- Crimson Briar Snare (outer ParryWindow AmberRing -> delayed inner GuardBreak CrimsonWedge)
		local lockedPos = targetPos
		spawnTelegraphRing(lockedPos, 15, tSec, "Parryable", AMBER_PARRY_COLOR)
		emitTelegraphCue(lockedPos, lockedPos - Vector3.new(0, 2.6, 0), 15, tSec, "Parryable", "boss_verdant_bloom", nil, AMBER_PARRY_COLOR)
		task.wait(tSec)
		if not enemy.alive or os.clock() < enemy.staggeredUntil then return end
		applyEnemyStrike(enemy, lockedPos, 15, enemy.attackDamage * 0.8, "Parryable")
		spawnTelegraphRing(lockedPos, 9, 0.45, "Unblockable", CRIMSON_GUARD_BREAK_COLOR)
		emitTelegraphCue(lockedPos, lockedPos - Vector3.new(0, 2.6, 0), 9, 0.45, "Unblockable", "boss_verdant_bloom", nil, CRIMSON_GUARD_BREAK_COLOR)
		task.delay(0.45, function()
			if enemy.alive and os.clock() >= enemy.staggeredUntil then
				applyEnemyStrike(enemy, lockedPos, 9, enemy.attackDamage * 0.75, "Unblockable")
			end
		end)
	elseif fam == "Psionic" or pw == "Ivory Scholar" or pw == "Star Magistrate" or pw == "Arcane Hermit" or pw == "Law Arbiter" then
		triggerBossAnimClip(enemy, "boss_psionic_verdict")
		-- Astrolabe Beam Cross (perpendicular unparryable Crimson Directional Wedges)
		spawnLineTelegraph(targetPos - dir * 18, dir, 6.5, 36, tSec, "Unblockable")
		spawnLineTelegraph(targetPos - right * 18, right, 6.5, 36, tSec, "Unblockable")
		emitTelegraphCue(targetPos, targetPos - Vector3.new(0, 2.6, 0), 18, tSec, "Unblockable", "boss_psionic_verdict", dir, CRIMSON_GUARD_BREAK_COLOR)
		emitTelegraphCue(targetPos, targetPos - Vector3.new(0, 2.6, 0), 18, tSec, "Unblockable", "boss_psionic_verdict", right, CRIMSON_GUARD_BREAK_COLOR)
		task.wait(tSec)
		if not enemy.alive or os.clock() < enemy.staggeredUntil then return end
		applyEnemyStrike(enemy, targetPos, 9.5, enemy.attackDamage * 0.95, "Unblockable")
		applyEnemyStrike(enemy, targetPos + dir * 12, 7.5, enemy.attackDamage * 0.8, "Unblockable")
		applyEnemyStrike(enemy, targetPos - dir * 12, 7.5, enemy.attackDamage * 0.8, "Unblockable")
		applyEnemyStrike(enemy, targetPos + right * 12, 7.5, enemy.attackDamage * 0.8, "Unblockable")
		applyEnemyStrike(enemy, targetPos - right * 12, 7.5, enemy.attackDamage * 0.8, "Unblockable")
	else
		-- Default fallback: Astral Volley Fan (Amber Border Rings)
		for i = -1, 1 do
			local pt = targetPos + right * (i * 9)
			spawnTelegraphRing(pt, 8.5, tSec, "Parryable", AMBER_PARRY_COLOR)
			emitTelegraphCue(startPos, pt - Vector3.new(0, 2.6, 0), 8.5, tSec, "Parryable", nil, nil, AMBER_PARRY_COLOR)
			task.delay(tSec + (i + 1) * 0.14, function()
				if enemy.alive and os.clock() >= enemy.staggeredUntil then
					applyEnemyStrike(enemy, pt, 8.5, enemy.attackDamage * 0.82, "Parryable")
				end
			end)
		end
		task.wait(tSec)
	end
end

-- Throttled (0.45s) PathfindingService navigation with safe direct-MoveTo fallback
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
			Costs = {
				Water = math.huge,
				Hazard = 50,
				Bridge = 1,
			},
		})
		local ok = pcall(function()
			path:ComputeAsync(enemy.root.Position, destination)
		end)
		if ok and path.Status == Enum.PathStatus.Success then
			local wps = path:GetWaypoints()
			if #wps >= 2 then
				if enemy.pathBlockedConn then
					enemy.pathBlockedConn:Disconnect()
				end
				enemy.pathBlockedConn = path.Blocked:Connect(function(blockedIdx)
					if blockedIdx >= enemy.waypointIndex then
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
		if wp.Action == Enum.PathWaypointAction.Jump then
			enemy.humanoid.Jump = true
		end
		enemy.humanoid:MoveTo(wp.Position)
	else
		enemy.humanoid:MoveTo(destination)
	end
end

local function resetEnemyOnLeash(enemy: EnemyInstance)
	cleanupEnemyPath(enemy)
	enemy.model:PivotTo(CFrame.new(enemy.homePos + Vector3.new(0, 3, 0)))
	enemy.root.AssemblyLinearVelocity = Vector3.zero
	enemy.maxHp = enemy.baseMaxHp
	enemy.humanoid.MaxHealth = enemy.baseMaxHp
	enemy.humanoid.Health = enemy.baseMaxHp
	enemy.phase = 1
	enemy.attackDamage = enemy.baseAttackDamage
	enemy.telegraphDuration = enemy.baseTelegraphDuration
	enemy.attackRadius = enemy.baseAttackRadius
	enemy.staggeredUntil = 0
	enemy.ccImmuneUntil = 0
	enemy.breatherUntil = 0
	enemy.attacksSinceBreather = 0
	enemy.totalDamageDealt = 0
	enemy.scaledAttackers = 0
	table.clear(enemy.contributors)
	frozenUntilByEnemy[enemy.model] = nil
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
			-- #36 Mob Leash-Back & Anti-Kite Reset (full HP/phase/contributor wipe!)
			local nearSafePier = false
			local safeZone = if WorldBuilder.SAFE_PIER_ZONES then WorldBuilder.SAFE_PIER_ZONES[enemy.islandIndex] else nil
			if safeZone and (enemy.root.Position - safeZone.center).Magnitude < (safeZone.radius + 10) then
				nearSafePier = true
			end
			if enemy.root.Position.Y < -2 or (enemy.root.Position - enemy.homePos).Magnitude > 90 or nearSafePier then
				resetEnemyOnLeash(enemy)
				continue
			end
			if now < enemy.staggeredUntil then
				enemy.humanoid:MoveTo(enemy.root.Position)
				continue
			end

			local targetRoot: BasePart? = nil
			local bestDist = enemy.aggroRange
			local cached = cachedTargets[enemy.model]
			if cached and (now - cached.updatedAt) <= (TARGET_SCAN_INTERVAL_SEC * 2.5) then
				if cached.root and cached.root.Parent then
					targetRoot = cached.root
					bestDist = cached.dist
				end
			else
				for _, p in ipairs(Players:GetPlayers()) do
					local char = p.Character
					local hum = char and char:FindFirstChildOfClass("Humanoid")
					local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
					if hum and hrp and hum.Health > 0 then
						local dHome = (hrp.Position - enemy.homePos).Magnitude
						if dHome < enemy.aggroRange then
							local d = (hrp.Position - enemy.root.Position).Magnitude
							if d < bestDist then
								bestDist = d
								targetRoot = hrp
							end
						end
					end
				end
			end

			if targetRoot then
				local engageRange = if enemy.isBoss then 45 else enemy.attackRange
				-- Breather strafe window (2.2-3.5s after 2-3 boss attacks) gives clean punish windows
				if enemy.isBoss and now < enemy.breatherUntil then
					local toTarget = Vector3.new(targetRoot.Position.X - enemy.root.Position.X, 0, targetRoot.Position.Z - enemy.root.Position.Z)
					local fwd = if toTarget.Magnitude > 0.1 then toTarget.Unit else Vector3.new(0, 0, -1)
					local right = Vector3.new(-fwd.Z, 0, fwd.X)
					local strafeGoal = enemy.root.Position + right * (enemy.strafeDir * 10)
					local fromHome = strafeGoal - enemy.homePos
					if fromHome.Magnitude > 65 then
						strafeGoal = enemy.homePos + fromHome.Unit * 65
					end
					enemy.humanoid:MoveTo(strafeGoal)
				elseif bestDist > engageRange then
					moveWithPathfinding(enemy, targetRoot.Position, now)
				elseif now >= enemy.attackCooldownUntil then
					enemy.humanoid:MoveTo(enemy.root.Position)
					if enemy.isBoss then
						local pattern = selectBossPattern(enemy, bestDist)
						if pattern == "DashCleave" then
							executeDashCleave(enemy, targetRoot)
						elseif pattern == "Phase2Barrage" then
							executePhase2Barrage(enemy, targetRoot)
						elseif pattern == "PathwaySignature" then
							executePathwaySignature(enemy, targetRoot)
						else
							-- RadialBurst: Parryable AmberRing in P1, Unblockable CrimsonWedge in P2
							local cue: TelegraphCue = if enemy.phase >= 2 then "Unblockable" else "Parryable"
							local strikePos = enemy.root.Position
							local cueColor = if cue == "Unblockable" then CRIMSON_GUARD_BREAK_COLOR else AMBER_PARRY_COLOR
							spawnTelegraphRing(strikePos, enemy.attackRadius, enemy.telegraphDuration, cue, cueColor)
							emitTelegraphCue(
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
							if enemy.alive and os.clock() >= enemy.staggeredUntil then
								applyEnemyStrike(enemy, strikePos, enemy.attackRadius, enemy.attackDamage, cue)
							end
						end
						local endNow = os.clock()
						enemy.attacksSinceBreather += 1
						local maxChain = if enemy.phase >= 2 then 3 else 2
						if enemy.attacksSinceBreather >= maxChain then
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
						spawnTelegraphRing(strikePos, enemy.attackRadius, enemy.telegraphDuration, "Parryable", Color3.fromRGB(217, 52, 62))
						task.wait(enemy.telegraphDuration)
						if enemy.alive and os.clock() >= enemy.staggeredUntil then
							applyEnemyStrike(enemy, strikePos, enemy.attackRadius, enemy.attackDamage, "Parryable")
						end
						enemy.attackCooldownUntil = os.clock() + 2.0
					end
				elseif bestDist > enemy.attackRange then
					moveWithPathfinding(enemy, targetRoot.Position, now)
				end
			elseif (enemy.root.Position - enemy.homePos).Magnitude > 8 then
				moveWithPathfinding(enemy, enemy.homePos, now)
			end
		end
	end)
end

local function bindEnemyDestroying(enemy: EnemyInstance)
	local model = enemy.model
	if model.Destroying then
		model.Destroying:Connect(function()
			enemy.alive = false
			cleanupEnemyPath(enemy)
			activeEnemies[model] = nil
			frozenUntilByEnemy[model] = nil
			cachedTargets[model] = nil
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
	rig.Parent = enemyFolder

	local enemy: EnemyInstance = {
		islandIndex = islandIndex,
		name = rig.Name,
		pathwayName = "Unawakened",
		rankNum = MasteryConfig.assertNPCPassSeaLimits(1, false, math.max(7, 9 - math.floor((islandIndex - 1) / 8))),
		mobTierIndex = math.clamp(1 + ((math.floor(pos.X) + math.floor(pos.Z)) % 4), 1, 4),
		isBoss = false,
		hasAutoAura = false,
		model = rig,
		humanoid = rig:FindFirstChildOfClass("Humanoid") :: Humanoid,
		root = rig.PrimaryPart :: BasePart,
		homePos = pos,
		level = tier.mobLevel,
		baseMaxHp = tier.mobHp,
		maxHp = tier.mobHp,
		baseAttackDamage = tier.mobAttack,
		attackDamage = tier.mobAttack,
		attackRange = 8.5,
		aggroRange = 55,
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
	local bossWalkSpeed = math.max(12, math.floor(15 * arch.speedMult + 0.5))

	local rig = NpcRigBuilder.buildRig({
		name = isl.bossName or ("Island #" .. tostring(islandIndex) .. " Boss"),
		title = string.format("LV.%d BOSS %s · %s (AUTO-AURA)", tier.bossLevel, arch.titleBadge, isl.bossPathway or "PATHWAY"),
		position = pos,
		scale = 1.85,
		maxHp = bossMaxHp,
		walkSpeed = bossWalkSpeed,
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
	rig.Parent = enemyFolder

	local enemy: EnemyInstance = {
		islandIndex = islandIndex,
		name = rig.Name,
		pathwayName = isl.bossPathway or "Fog Seer",
		archetypeFamily = arch.family,
		archetypeBadge = arch.titleBadge,
		breatherMinSec = arch.breatherMinSec,
		breatherMaxSec = arch.breatherMaxSec,
		rankNum = MasteryConfig.assertNPCPassSeaLimits(1, true, math.max(6, 8 - math.floor((islandIndex - 1) / 7))),
		mobTierIndex = 4,
		isBoss = true,
		hasAutoAura = true,
		model = rig,
		humanoid = rig:FindFirstChildOfClass("Humanoid") :: Humanoid,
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
	if bossPos then
		EnemyAIServer.spawnIslandBoss(islandIndex, bossPos)
	end
end

local playerRemovingHooked = false

function EnemyAIServer.start()
	table.clear(activeEnemies)
	table.clear(spawnedIslands)
	table.clear(frozenUntilByEnemy)
	table.clear(cachedTargets)

	pcall(function()
		ParallelWorkerPool.init()
	end)

	if not playerRemovingHooked and Players.PlayerRemoving then
		playerRemovingHooked = true
		Players.PlayerRemoving:Connect(function(leaving: Player)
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

	-- Always populate #1 North Docks immediately; stream other islands on proximity for 8GB-RAM performance.
	populateIslandIfNeeded(1)

	-- Batched spatial-grid target scanning for 60+ concurrent mobs via ParallelWorkerPool
	task.spawn(function()
		while true do
			task.wait(TARGET_SCAN_INTERVAL_SEC)
			local mobs: { ParallelWorkerPool.MobScanSpec } = {}
			local maxRange = 0
			for model, enemy in pairs(activeEnemies) do
				if enemy.alive and enemy.root and enemy.root.Parent then
					local ep = enemy.root.Position
					local hp = enemy.homePos
					if enemy.aggroRange > maxRange then
						maxRange = enemy.aggroRange
					end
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
			if #mobs == 0 then
				continue
			end

			local playersList: { ParallelWorkerPool.PlayerScanSpec } = {}
			local rootByPlayer: { [Player]: BasePart } = {}
			for _, p in ipairs(Players:GetPlayers()) do
				local char = p.Character
				local hum = char and char:FindFirstChildOfClass("Humanoid")
				local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
				if hum and hrp and hum.Health > 0 then
					local pos = hrp.Position
					rootByPlayer[p] = hrp
					table.insert(playersList, {
						id = p,
						x = pos.X,
						y = pos.Y,
						z = pos.Z,
					})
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
					dist = if res then res.dist else mob.aggroRange,
					updatedAt = scanNow,
				}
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
					if nearest.index >= 1 and (hrp.Position - nearest.center).Magnitude <= 650 then
						populateIslandIfNeeded(nearest.index)
					end
				end
			end
		end
	end)
end

function EnemyAIServer.purgeNear(center: Vector3, radius: number): number
	local purged = 0
	local toClear: { { model: Model, enemy: EnemyInstance } } = {}
	for model, enemy in pairs(activeEnemies) do
		if enemy.alive and enemy.root and enemy.root.Parent then
			if (enemy.root.Position - center).Magnitude <= radius then
				enemy.alive = false
				cleanupEnemyPath(enemy)
				frozenUntilByEnemy[model] = nil
				cachedTargets[model] = nil
				table.clear(enemy.contributors)
				table.insert(toClear, { model = model, enemy = enemy })
			end
		end
	end
	for _, item in ipairs(toClear) do
		activeEnemies[item.model] = nil
		if item.enemy.isBoss then
			pushBossAliveToMapBoard(item.enemy.islandIndex, false)
		end
		if item.model.Parent then
			item.model:Destroy()
		end
		purged += 1
	end
	return purged
end

function EnemyAIServer.freezeDome(center: Vector3, radius: number, durationSec: number): number
	local untilTs = os.clock() + math.max(1, durationSec)
	local count = 0
	for model, enemy in pairs(activeEnemies) do
		if enemy.alive and enemy.root and enemy.root.Parent then
			if (enemy.root.Position - center).Magnitude <= radius then
				frozenUntilByEnemy[model] = untilTs
				enemy.staggeredUntil = math.max(enemy.staggeredUntil or 0, untilTs)
				enemy.root.AssemblyLinearVelocity = Vector3.zero
				enemy.humanoid:MoveTo(enemy.root.Position)
				count += 1
			end
		end
	end
	return count
end

return EnemyAIServer
