--!strict
-- 100% Humanoid Hostile NPCs & Player-Parity Island Bosses across Islands #1..#20
-- Enforces:
--   * Zero creatures/animals (100% humanoid Roblox rigs)
--   * StartingMobAttack(N) == MainBossAttack(N - 5) open-sailing scaling
--   * Boss Auto-Haki (pierces Logia invulnerability automatically)
--   * STRICT Quest-Only Verits (V|) & Boss Bounty Tarots (no raw Verit drops without an active quest!)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CombatConfig = require(Shared:WaitForChild("CombatConfig"))
local Islands = require(Shared:WaitForChild("Islands"))
local MobScalingFormula = require(Shared:WaitForChild("MobScalingFormula"))
local StatConfig = require(Shared:WaitForChild("StatConfig"))
local AccessoriesAndPassives = require(Shared:WaitForChild("AccessoriesAndPassives"))
local Fruits = Shared:WaitForChild("Fruits")
local DevilFruitRegistry = require(Fruits:WaitForChild("DevilFruitRegistry"))
local Remotes = require(Shared:WaitForChild("Remotes"))

local NpcRigBuilder = require(script.Parent:WaitForChild("NpcRigBuilder"))
local PlayerDataService = require(script.Parent:WaitForChild("PlayerDataService"))
local TitleService = require(script.Parent:WaitForChild("TitleService"))
local WorldBuilder = require(script.Parent:WaitForChild("WorldBuilder"))

export type EnemyInstance = {
	islandIndex: number,
	name: string,
	isBoss: boolean,
	hasAutoHaki: boolean,
	model: Model,
	humanoid: Humanoid,
	root: BasePart,
	homePos: Vector3,
	level: number,
	maxHp: number,
	attackDamage: number,
	attackRange: number,
	aggroRange: number,
	telegraphDuration: number,
	attackRadius: number,
	phase: number,
	staggeredUntil: number,
	attackCooldownUntil: number,
	killXp: number,
	contributors: { [Player]: string }, -- Player -> masteryKey used
	alive: boolean,
}

export type TelegraphCue = "Parryable" | "Unblockable"
export type BossPattern = "DashCleave" | "RadialBurst" | "Phase2Barrage"

local PARRYABLE_COLOR = Color3.fromRGB(255, 224, 96) -- #FFE060 Gold
local UNBLOCKABLE_COLOR = Color3.fromRGB(255, 46, 58) -- #FF2E3A Crimson

local EnemyAIServer = {}
local activeEnemies: { [Model]: EnemyInstance } = {}
local spawnedIslands: { [number]: boolean } = {}
local enemyFolder: Folder

local function spawnTelegraphRing(position: Vector3, radius: number, duration: number, cue: TelegraphCue, customColor: Color3?)
	local color = customColor or (if cue == "Unblockable" then UNBLOCKABLE_COLOR else PARRYABLE_COLOR)
	local ring = Instance.new("Part")
	ring.Name = "TelegraphRing"
	ring.Shape = Enum.PartType.Cylinder
	ring.Anchored = true
	ring.CanCollide = false
	ring.Material = Enum.Material.Neon
	ring.Color = color
	ring.Transparency = 0.45
	ring.Size = Vector3.new(0.22, radius * 2, radius * 2)
	ring.CFrame = CFrame.new(position.X, math.max(1.6, position.Y - 2.6), position.Z) * CFrame.Angles(0, 0, math.rad(90))
	ring.Parent = enemyFolder
	task.delay(duration, function()
		if ring and ring.Parent then ring:Destroy() end
	end)

	if cue == "Unblockable" then
		-- Double-layered crimson ring + rising warning pillar
		local outer = Instance.new("Part")
		outer.Name = "TelegraphRingOuter"
		outer.Shape = Enum.PartType.Cylinder
		outer.Anchored = true
		outer.CanCollide = false
		outer.Material = Enum.Material.Neon
		outer.Color = Color3.fromRGB(255, 20, 42)
		outer.Transparency = 0.65
		outer.Size = Vector3.new(0.16, radius * 2.28, radius * 2.28)
		outer.CFrame = ring.CFrame
		outer.Parent = enemyFolder
		task.delay(duration, function()
			if outer and outer.Parent then outer:Destroy() end
		end)
	end
end

local function spawnLineTelegraph(origin: Vector3, dir: Vector3, width: number, length: number, duration: number, cue: TelegraphCue)
	local flatDir = Vector3.new(dir.X, 0, dir.Z)
	if flatDir.Magnitude < 0.01 then
		flatDir = Vector3.new(0, 0, -1)
	else
		flatDir = flatDir.Unit
	end
	local color = if cue == "Unblockable" then UNBLOCKABLE_COLOR else PARRYABLE_COLOR
	local rect = Instance.new("Part")
	rect.Name = "TelegraphLine"
	rect.Anchored = true
	rect.CanCollide = false
	rect.Material = Enum.Material.Neon
	rect.Color = color
	rect.Transparency = 0.48
	rect.Size = Vector3.new(width, 0.22, length)
	local center = origin + flatDir * (length * 0.5)
	rect.CFrame = CFrame.lookAt(Vector3.new(center.X, math.max(1.6, origin.Y - 2.6), center.Z), Vector3.new(center.X + flatDir.X, math.max(1.6, origin.Y - 2.6), center.Z + flatDir.Z))
	rect.Parent = enemyFolder
	task.delay(duration, function()
		if rect and rect.Parent then rect:Destroy() end
	end)
end

local function broadcastBossState(enemy: EnemyInstance?)
	local ev = Remotes.getEvent("BossState")
	if enemy and enemy.alive then
		ev:FireAllClients({
			active = true,
			name = string.format("[Lv.%d] %s", enemy.level, enemy.name),
			hp = math.max(0, math.floor(enemy.humanoid.Health + 0.5)),
			maxHp = enemy.maxHp,
			phase = enemy.phase,
			staggered = os.clock() < enemy.staggeredUntil,
		})
	else
		ev:FireAllClients({ active = false })
	end
end

function EnemyAIServer.getEnemiesFolder(): Folder
	return enemyFolder
end

function EnemyAIServer.getEnemyFromModel(model: Model): EnemyInstance?
	return activeEnemies[model]
end

local function processQuestKill(player: Player, enemy: EnemyInstance)
	local session = PlayerDataService.getSession(player)
	if not session or not session.profile.activeQuest then
		return
	end
	local q = session.profile.activeQuest
	if q.islandIndex ~= enemy.islandIndex then return end
	if (q.kind == "Boss") ~= enemy.isBoss then return end

	q.progress += 1
	if q.progress >= q.required then
		local isl = Islands.getByIndex(q.islandIndex)
		if isl then
			local tier = MobScalingFormula.getIslandCombatTier(isl.index, isl.minLevel, isl.maxLevel)
			local vGain = if q.kind == "Boss" then tier.questVeritsBoss else tier.questVeritsMob
			local xpGain = if q.kind == "Boss" then tier.questXpBoss else tier.questXpMob
			local tGain = if q.kind == "Boss" then tier.questTarotsBoss else 0
			local aGain = if q.kind == "Boss" then tier.questAuraBoss else 0

			session.profile.verits += vGain
			session.profile.tarots += tGain
			-- PvE Aura cap at 2,500,000
			if session.profile.aura < 2500000 then
				session.profile.aura = math.min(2500000, session.profile.aura + aGain)
			end
			session.profile.activeQuest = nil
			session.dirty = true

			if isl.index == 1 then
				TitleService.unlock(player, session.profile :: any, "t001")
			end

			local msg = string.format("QUEST COMPLETE! +%d V|", vGain)
			if tGain > 0 then
				msg ..= string.format(" · +%d Tarots · +%d Aura", tGain, aGain)
			end
			PlayerDataService.notify(player, msg, Color3.fromRGB(102, 238, 152))
			PlayerDataService.grantCharacterXp(player, xpGain, nil, nil)
		end
	else
		PlayerDataService.syncClient(player)
	end
end

function EnemyAIServer.damageEnemy(enemy: EnemyInstance, attacker: Player, amount: number, masteryKey: string, isCrit: boolean?, label: string?)
	if not enemy.alive or enemy.humanoid.Health <= 0 then return end
	enemy.contributors[attacker] = masteryKey

	local finalDmg = math.max(1, math.floor(amount + 0.5))
	if os.clock() < enemy.staggeredUntil then
		finalDmg = math.floor(finalDmg * 1.35 + 0.5)
	end
	enemy.humanoid:TakeDamage(finalDmg)

	Remotes.getEvent("CombatFeedback"):FireAllClients({
		kind = "DamageNumber",
		position = enemy.root.Position + Vector3.new(0, enemy.isBoss and 6 or 3.5, 0),
		amount = finalDmg,
		isCrit = isCrit == true,
		label = label,
	})

	if enemy.isBoss and enemy.phase == 1 and enemy.humanoid.Health > 0 and enemy.humanoid.Health <= enemy.maxHp * 0.5 then
		enemy.phase = 2
		enemy.attackDamage = math.floor(enemy.attackDamage * 1.2)
		enemy.telegraphDuration = 0.68
		enemy.attackRadius = 19
		NpcRigBuilder.setBossPhase2Visuals(enemy.model, true)
		Remotes.getEvent("CombatFeedback"):FireAllClients({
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
		if enemy.isBoss then
			broadcastBossState(nil)
			Remotes.getEvent("ServerTicker"):FireAllClients({
				text = string.format("[BOSS SLAIN] %s defeated %s!", attacker.Name, enemy.name),
				color = Color3.fromRGB(255, 206, 72),
			})
		end

		-- STRICT QUEST-ONLY VERITS: kills award Character XP + Item Mastery EXP only;
		-- Verits (V|) & Boss Tarots are paid exclusively upon Quest completion!
		for player, mKey in pairs(enemy.contributors) do
			if player.Parent == Players then
				local masteryGain = if enemy.isBoss then 18 else 6
				PlayerDataService.grantCharacterXp(player, enemy.killXp, mKey, masteryGain)
				processQuestKill(player, enemy)

				-- #10 Boss-Drop Wearable Accessory Roll (35% chance on Boss kill!)
				if enemy.isBoss and math.random() <= 0.35 then
					local session = PlayerDataService.getSession(player)
					if session then
						local p = session.profile :: any
						p.ownedAccessories = p.ownedAccessories or {}
						for _, accId in ipairs(AccessoriesAndPassives.ACCESSORY_ORDER) do
							local acc = AccessoriesAndPassives.ACCESSORIES[accId]
							if acc and acc.bossIsland == enemy.islandIndex and not p.ownedAccessories[accId] then
								p.ownedAccessories[accId] = true
								p.equippedAccessoryId = accId
								session.dirty = true
								PlayerDataService.updateVisuals(player)
								PlayerDataService.notify(player, "BOSS ACCESSORY DROP: [" .. acc.rarity .. "] " .. acc.name .. " (Equipped!)", acc.accentColor)
								PlayerDataService.syncClient(player)
								break
							end
						end
					end
				end
			end
		end

		local idx = enemy.islandIndex
		local isBoss = enemy.isBoss
		local home = enemy.homePos
		activeEnemies[enemy.model] = nil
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
	Remotes.getEvent("CombatFeedback"):FireAllClients({
		kind = "ImpactBurst",
		position = strikePos,
		radius = radius,
		color = if isUnblockable then UNBLOCKABLE_COLOR elseif enemy.isBoss then PARRYABLE_COLOR else Color3.fromRGB(235, 62, 68),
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
				-- 1. True Logia Elemental Reflex (#8 — auto-dodge lower-level non-Haki mobs; Bosses always pierce!)
				local activeFruit = if session.profile.activeDevilFruitId then DevilFruitRegistry.get(session.profile.activeDevilFruitId) else nil
				if activeFruit and activeFruit.family == "Logia" and not enemy.hasAutoHaki and session.profile.level >= enemy.level then
					PlayerDataService.notify(player, "ELEMENTAL REFLEX! (" .. activeFruit.name .. ")", activeFruit.color)
					Remotes.getEvent("CombatFeedback"):FireClient(player, { kind = "DodgeFlash", position = hrp.Position })
				-- 2. Dash i-Frames (Q) ALWAYS dodge both Parryable and Unblockable
				elseif now <= session.iframeUntil then
					PlayerDataService.notify(player, "PERFECT DODGE!", Color3.fromRGB(98, 232, 255))
					Remotes.getEvent("CombatFeedback"):FireClient(player, { kind = "DodgeFlash", position = hrp.Position })
				-- 3. Observation Haki Instinct Auto-Dodge (Unblockable deterministically breaks Instinct!)
				elseif session.instinctActive and session.instinctDodges > 0 then
					if isUnblockable then
						session.instinctActive = false
						session.instinctDodges = 0
						PlayerDataService.notify(player, "INSTINCT BROKEN! (UNBLOCKABLE)", UNBLOCKABLE_COLOR)
						hum:TakeDamage(math.max(1, math.floor(damage * 0.85)))
						PlayerDataService.syncClient(player)
					else
						session.instinctDodges -= 1
						PlayerDataService.notify(player, string.format("INSTINCT DODGE! (%d/4 left)", session.instinctDodges), Color3.fromRGB(128, 224, 255))
						PlayerDataService.syncClient(player)
					end
				-- 4. Critical Parry (R) — only valid against Parryable cues
				elseif not isUnblockable and now <= session.parryUntil then
					session.parryUntil = 0
					session.profile.parriesLanded += 1
					if session.profile.parriesLanded >= 100 then TitleService.unlock(player, session.profile :: any, "t018") end
					if session.profile.parriesLanded >= 500 then TitleService.unlock(player, session.profile :: any, "t019") end
					enemy.staggeredUntil = now + CombatConfig.PARRY_STAGGER_SEC
					EnemyAIServer.damageEnemy(enemy, player, damage * CombatConfig.PARRY_REFLECT_RATIO, "melee:combat", true, "PARRIED!")
					PlayerDataService.notify(player, "CRITICAL PARRY! Enemy Staggered!", PARRYABLE_COLOR)
					Remotes.getEvent("CombatFeedback"):FireAllClients({ kind = "ParryFlash", position = hrp.Position })
					PlayerDataService.syncClient(player)
				-- 5. Normal Hit (Boss Auto-Haki pierces Logia immunity!)
				else
					local derived = StatConfig.computeDerived(session.profile.stats)
					local dr = if session.busoActive then (0.15 + derived.hakiCoatingBonus * 0.5) else 0
					local mitigated = math.max(1, math.floor(damage * (1 - math.min(dr, 0.65)) + 0.5))
					-- #20 Reflect Strike passive
					local passiveDef = AccessoriesAndPassives.getPassive((session.profile :: any).activePassiveId)
					if passiveDef and passiveDef.id == "reflect_strike" then
						EnemyAIServer.damageEnemy(enemy, player, mitigated * 0.12, "melee:combat", false, "REFLECT!")
					end
					hum:TakeDamage(mitigated)
				end
			end
		end
	end
end

local function selectBossPattern(enemy: EnemyInstance, targetDist: number): BossPattern
	if enemy.phase >= 2 and math.random() < 0.38 then
		return "Phase2Barrage"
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
	Remotes.getEvent("CombatFeedback"):FireAllClients({
		kind = "TelegraphCue",
		position = startPos + Vector3.new(0, 4.5, 0),
		telegraphCue = "Parryable",
		color = PARRYABLE_COLOR,
	})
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
		spawnTelegraphRing(lockedPos, ringRad, telegraphSec, "Unblockable", UNBLOCKABLE_COLOR)
		Remotes.getEvent("CombatFeedback"):FireAllClients({
			kind = "TelegraphCue",
			position = lockedPos + Vector3.new(0, 2.0, 0),
			telegraphCue = "Unblockable",
			color = UNBLOCKABLE_COLOR,
		})
		task.delay(telegraphSec, function()
			if enemy.alive and os.clock() >= enemy.staggeredUntil then
				applyEnemyStrike(enemy, lockedPos, ringRad, enemy.attackDamage * 0.85, "Unblockable")
			end
		end)
		task.wait(0.42)
	end
end

local function runLoop(enemy: EnemyInstance)
	task.spawn(function()
		while enemy.alive and enemy.model.Parent do
			task.wait(0.28)
			if not enemy.alive then break end
			local now = os.clock()
			-- #36 Mob Leash-Back & Anti-Kite Reset (never dragged into ocean!)
			if enemy.root.Position.Y < -2 or (enemy.root.Position - enemy.homePos).Magnitude > 90 then
				enemy.model:PivotTo(CFrame.new(enemy.homePos + Vector3.new(0, 3, 0)))
				enemy.humanoid:MoveTo(enemy.homePos)
				continue
			end
			if now < enemy.staggeredUntil then
				enemy.humanoid:MoveTo(enemy.root.Position)
				continue
			end

			local targetRoot: BasePart? = nil
			local bestDist = enemy.aggroRange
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

			if targetRoot then
				local engageRange = if enemy.isBoss then 45 else enemy.attackRange
				if bestDist > engageRange then
					enemy.humanoid:MoveTo(targetRoot.Position)
				elseif now >= enemy.attackCooldownUntil then
					enemy.humanoid:MoveTo(enemy.root.Position)
					if enemy.isBoss then
						local pattern = selectBossPattern(enemy, bestDist)
						if pattern == "DashCleave" then
							executeDashCleave(enemy, targetRoot)
						elseif pattern == "Phase2Barrage" then
							executePhase2Barrage(enemy, targetRoot)
						else
							-- RadialBurst: Parryable in P1, Unblockable in P2
							local cue: TelegraphCue = if enemy.phase >= 2 then "Unblockable" else "Parryable"
							local strikePos = enemy.root.Position
							spawnTelegraphRing(strikePos, enemy.attackRadius, enemy.telegraphDuration, cue)
							Remotes.getEvent("CombatFeedback"):FireAllClients({
								kind = "TelegraphCue",
								position = strikePos + Vector3.new(0, 4.5, 0),
								telegraphCue = cue,
								color = if cue == "Unblockable" then UNBLOCKABLE_COLOR else PARRYABLE_COLOR,
							})
							task.wait(enemy.telegraphDuration)
							if enemy.alive and os.clock() >= enemy.staggeredUntil then
								applyEnemyStrike(enemy, strikePos, enemy.attackRadius, enemy.attackDamage, cue)
							end
						end
						enemy.attackCooldownUntil = os.clock() + (if enemy.phase >= 2 then 1.9 else 2.2)
					else
						local strikePos = targetRoot.Position
						spawnTelegraphRing(strikePos, enemy.attackRadius, enemy.telegraphDuration, "Parryable", Color3.fromRGB(235, 52, 62))
						task.wait(enemy.telegraphDuration)
						if enemy.alive and os.clock() >= enemy.staggeredUntil then
							applyEnemyStrike(enemy, strikePos, enemy.attackRadius, enemy.attackDamage, "Parryable")
						end
						enemy.attackCooldownUntil = os.clock() + 2.0
					end
				elseif bestDist > enemy.attackRange then
					enemy.humanoid:MoveTo(targetRoot.Position)
				end
			elseif (enemy.root.Position - enemy.homePos).Magnitude > 8 then
				enemy.humanoid:MoveTo(enemy.homePos)
			end
		end
	end)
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
		isBoss = false,
		hasAutoHaki = false,
		model = rig,
		humanoid = rig:FindFirstChildOfClass("Humanoid") :: Humanoid,
		root = rig.PrimaryPart :: BasePart,
		homePos = pos,
		level = tier.mobLevel,
		maxHp = tier.mobHp,
		attackDamage = tier.mobAttack,
		attackRange = 8.5,
		aggroRange = 55,
		telegraphDuration = 0.85,
		attackRadius = 9,
		phase = 1,
		staggeredUntil = 0,
		attackCooldownUntil = 0,
		killXp = math.max(25, math.floor(tier.questXpMob * 0.22)),
		contributors = {},
		alive = true,
	}
	activeEnemies[rig] = enemy
	runLoop(enemy)
end

function EnemyAIServer.spawnIslandBoss(islandIndex: number, pos: Vector3)
	local isl = Islands.getByIndex(islandIndex)
	if not isl then return end
	local tier = MobScalingFormula.getIslandCombatTier(isl.index, isl.minLevel, isl.maxLevel)

	local rig = NpcRigBuilder.buildRig({
		name = isl.bossName or ("Island #" .. tostring(islandIndex) .. " Boss"),
		title = string.format("LV.%d BOSS · %s (AUTO-HAKI)", tier.bossLevel, isl.bossPathway or "PATHWAY"),
		position = pos,
		scale = 1.85,
		maxHp = tier.bossHp,
		walkSpeed = 15,
		skinColor = Color3.fromRGB(72, 58, 76),
		torsoColor = Color3.fromRGB(32, 24, 42),
		limbColor = Color3.fromRGB(38, 30, 48),
		accentColor = isl.accentColor,
		eyeColor = Color3.fromRGB(255, 112, 48),
		cloakColor = Color3.fromRGB(68, 22, 34),
		hasCrown = true,
		weaponColor = isl.accentColor,
		isBoss = true,
	})
	rig.Parent = enemyFolder

	local enemy: EnemyInstance = {
		islandIndex = islandIndex,
		name = rig.Name,
		isBoss = true,
		hasAutoHaki = true,
		model = rig,
		humanoid = rig:FindFirstChildOfClass("Humanoid") :: Humanoid,
		root = rig.PrimaryPart :: BasePart,
		homePos = pos,
		level = tier.bossLevel,
		maxHp = tier.bossHp,
		attackDamage = tier.bossAttack,
		attackRange = 13,
		aggroRange = 75,
		telegraphDuration = 0.92,
		attackRadius = 15,
		phase = 1,
		staggeredUntil = 0,
		attackCooldownUntil = 0,
		killXp = math.max(90, math.floor(tier.questXpBoss * 0.30)),
		contributors = {},
		alive = true,
	}
	activeEnemies[rig] = enemy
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

function EnemyAIServer.start()
	local old = Workspace:FindFirstChild("TarosEnemies")
	if old then old:Destroy() end
	enemyFolder = Instance.new("Folder")
	enemyFolder.Name = "TarosEnemies"
	enemyFolder.Parent = Workspace

	-- Always populate #1 Tethered Docks of Tingen immediately; stream other islands on proximity for 8GB-RAM performance!
	populateIslandIfNeeded(1)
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

return EnemyAIServer
