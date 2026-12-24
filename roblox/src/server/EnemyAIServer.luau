--!strict
-- Server-authoritative Telegraphed Enemy & 2-Phase Boss AI (Ashen Marauders + Taros Element Titan)
-- Uses Roblox-native rigs with custom skins, red/gold ground telegraph rings, parry stagger, and loot drops.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CombatConfig = require(Shared:WaitForChild("CombatConfig"))
local SkillTree = require(Shared:WaitForChild("SkillTree"))
local Remotes = require(Shared:WaitForChild("Remotes"))

local NpcRigBuilder = require(script.Parent:WaitForChild("NpcRigBuilder"))
local PlayerDataService = require(script.Parent:WaitForChild("PlayerDataService"))
local WorldBuilder = require(script.Parent:WaitForChild("WorldBuilder"))

export type EnemyInstance = {
	id: string,
	name: string,
	isBoss: boolean,
	model: Model,
	humanoid: Humanoid,
	root: BasePart,
	homePos: Vector3,
	maxHp: number,
	attackDamage: number,
	attackRange: number,
	aggroRange: number,
	telegraphDuration: number,
	attackRadius: number,
	phase: number,
	staggeredUntil: number,
	attackCooldownUntil: number,
	xpReward: number,
	goldReward: number,
	materialPool: { string },
	contributors: { [Player]: boolean },
	alive: boolean,
}

local EnemyAIServer = {}
local activeEnemies: { [Model]: EnemyInstance } = {}
local enemyFolder: Folder

local function spawnTelegraphRing(position: Vector3, radius: number, duration: number, color: Color3)
	local ring = Instance.new("Part")
	ring.Name = "TelegraphRing"
	ring.Shape = Enum.PartType.Cylinder
	ring.Anchored = true
	ring.CanCollide = false
	ring.Material = Enum.Material.Neon
	ring.Color = color
	ring.Transparency = 0.45
	ring.Size = Vector3.new(0.22, radius * 2, radius * 2)
	ring.CFrame = CFrame.new(position.X, 0.2, position.Z) * CFrame.Angles(0, 0, math.rad(90))
	ring.Parent = enemyFolder

	task.delay(duration, function()
		if ring and ring.Parent then
			ring:Destroy()
		end
	end)
end

local function broadcastBossState(enemy: EnemyInstance?)
	local bossEvent = Remotes.getEvent("BossState")
	if enemy and enemy.alive then
		bossEvent:FireAllClients({
			active = true,
			name = enemy.name,
			hp = math.max(0, math.floor(enemy.humanoid.Health + 0.5)),
			maxHp = enemy.maxHp,
			phase = enemy.phase,
			staggered = os.clock() < enemy.staggeredUntil,
		})
	else
		bossEvent:FireAllClients({ active = false })
	end
end

function EnemyAIServer.getEnemiesFolder(): Folder
	return enemyFolder
end

function EnemyAIServer.getEnemyFromModel(model: Model): EnemyInstance?
	return activeEnemies[model]
end

function EnemyAIServer.damageEnemy(enemy: EnemyInstance, attacker: Player, amount: number, isCrit: boolean?, label: string?)
	if not enemy.alive or enemy.humanoid.Health <= 0 then
		return
	end

	enemy.contributors[attacker] = true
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

	-- Boss Phase 2 transition at 50% HP
	if enemy.isBoss and enemy.phase == 1 and enemy.humanoid.Health > 0 and enemy.humanoid.Health <= enemy.maxHp * 0.5 then
		enemy.phase = 2
		enemy.attackDamage = math.floor(enemy.attackDamage * 1.25)
		enemy.telegraphDuration = 0.72
		enemy.attackRadius = 18
		enemy.humanoid.WalkSpeed = 16
		local hl = enemy.model:FindFirstChild("SkinHighlight") :: Highlight?
		if hl then
			hl.OutlineColor = Color3.fromRGB(255, 62, 42)
			hl.FillColor = Color3.fromRGB(255, 88, 28)
			hl.FillTransparency = 0.72
		end
		for _, p in ipairs(Players:GetPlayers()) do
			PlayerDataService.notify(p, "TAROS ELEMENT TITAN ENTERS PHASE 2 — MOLTEN WRATH!", Color3.fromRGB(255, 102, 52))
		end
	end

	if enemy.isBoss then
		broadcastBossState(enemy)
	end

	if enemy.humanoid.Health <= 0 and enemy.alive then
		enemy.alive = false
		if enemy.isBoss then
			broadcastBossState(nil)
		end
		-- Grant rewards to all contributors
		for player, _ in pairs(enemy.contributors) do
			if player.Parent == Players then
				local drops: { [string]: number } = {}
				local matCount = if enemy.isBoss then 3 else 1
				for i = 1, matCount do
					local pick = enemy.materialPool[math.random(1, #enemy.materialPool)]
					drops[pick] = (drops[pick] or 0) + (if enemy.isBoss then 2 else 1)
				end
				PlayerDataService.grantRewards(player, enemy.xpReward, enemy.goldReward, drops)
			end
		end

		local respawnDelay = if enemy.isBoss then 16 else 8
		local isBoss = enemy.isBoss
		local home = enemy.homePos
		activeEnemies[enemy.model] = nil
		task.delay(1.8, function()
			if enemy.model and enemy.model.Parent then
				enemy.model:Destroy()
			end
		end)
		task.delay(respawnDelay, function()
			if isBoss then
				EnemyAIServer.spawnBoss(home)
			else
				EnemyAIServer.spawnMarauder(home)
			end
		end)
	end
end

local function applyEnemyStrike(enemy: EnemyInstance, strikePos: Vector3, radius: number, damage: number)
	if not enemy.alive then
		return
	end

	Remotes.getEvent("CombatFeedback"):FireAllClients({
		kind = "ImpactBurst",
		position = strikePos,
		radius = radius,
		color = if enemy.isBoss then Color3.fromRGB(255, 102, 36) else Color3.fromRGB(240, 62, 62),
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
				local bonuses = SkillTree.computeBonuses(session.profile.unlockedSkills)

				-- 1. Check Critical Parry [F]
				if now <= session.parryUntil then
					session.parryUntil = 0
					local reflectDmg = damage * CombatConfig.PARRY_REFLECT_RATIO * bonuses.parryReflectMult
					enemy.staggeredUntil = now + CombatConfig.PARRY_STAGGER_SEC
					EnemyAIServer.damageEnemy(enemy, player, reflectDmg, true, "PARRIED!")

					if bonuses.parryResetsCooldowns then
						session.skillCooldowns = {}
					end
					session.stamina = math.min(session.maxStamina, session.stamina + 25)
					PlayerDataService.notify(player, "CRITICAL PARRY! Enemy Staggered!", Color3.fromRGB(255, 224, 96))
					Remotes.getEvent("CombatFeedback"):FireAllClients({
						kind = "ParryFlash",
						position = hrp.Position,
					})
					if enemy.isBoss then
						broadcastBossState(enemy)
					end
					PlayerDataService.syncClient(player)

				-- 2. Check Dodge Roll i-frames [Q]
				elseif now <= session.iframeUntil then
					session.dodgeCounterUntil = now + 3.0
					if bonuses.dodgeHeals then
						hum.Health = math.min(hum.MaxHealth, hum.Health + hum.MaxHealth * 0.10)
					end
					session.stamina = math.min(session.maxStamina, session.stamina + 20)
					PlayerDataService.notify(player, "PERFECT DODGE! Counter empowered!", Color3.fromRGB(98, 232, 255))
					Remotes.getEvent("CombatFeedback"):FireClient(player, {
						kind = "DodgeFlash",
						position = hrp.Position,
					})
					PlayerDataService.syncClient(player)

				-- 3. Normal Hit (apply Damage Reduction + Armament Aura DR)
				else
					local totalDr = bonuses.damageReduction + (if session.auraActive then CombatConfig.AURA_BASE_DR else 0)
					local mitigated = math.max(1, math.floor(damage * (1 - math.min(totalDr, 0.70)) + 0.5))
					hum:TakeDamage(mitigated)
					Remotes.getEvent("CombatFeedback"):FireClient(player, {
						kind = "DamageNumber",
						position = hrp.Position + Vector3.new(0, 3, 0),
						amount = mitigated,
						isCrit = false,
						label = "-" .. tostring(mitigated),
					})
					PlayerDataService.syncClient(player)
				end
			end
		end
	end
end

local function runEnemyLoop(enemy: EnemyInstance)
	task.spawn(function()
		while enemy.alive and enemy.model.Parent do
			task.wait(0.25)
			if not enemy.alive then
				break
			end

			local now = os.clock()
			if now < enemy.staggeredUntil then
				enemy.humanoid:MoveTo(enemy.root.Position)
				continue
			end

			-- Find closest living player within aggro range
			local targetPlayer: Player? = nil
			local targetRoot: BasePart? = nil
			local bestDist = enemy.aggroRange

			for _, player in ipairs(Players:GetPlayers()) do
				local char = player.Character
				local hum = char and char:FindFirstChildOfClass("Humanoid")
				local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
				if hum and hrp and hum.Health > 0 then
					local d = (hrp.Position - enemy.homePos).Magnitude
					if d < enemy.aggroRange then
						local distToEnemy = (hrp.Position - enemy.root.Position).Magnitude
						if distToEnemy < bestDist then
							bestDist = distToEnemy
							targetPlayer = player
							targetRoot = hrp
						end
					end
				end
			end

			if targetPlayer and targetRoot then
				if bestDist > enemy.attackRange then
					enemy.humanoid:MoveTo(targetRoot.Position)
				elseif now >= enemy.attackCooldownUntil then
					-- Stop and telegraph strike!
					enemy.humanoid:MoveTo(enemy.root.Position)
					local strikePos = if enemy.isBoss then enemy.root.Position else targetRoot.Position
					local telegraphColor = if enemy.isBoss and enemy.phase == 2
						then Color3.fromRGB(255, 86, 28)
						else Color3.fromRGB(235, 52, 62)

					spawnTelegraphRing(strikePos, enemy.attackRadius, enemy.telegraphDuration, telegraphColor)
					task.wait(enemy.telegraphDuration)

					if enemy.alive and os.clock() >= enemy.staggeredUntil then
						applyEnemyStrike(enemy, strikePos, enemy.attackRadius, enemy.attackDamage)
					end
					enemy.attackCooldownUntil = os.clock() + (if enemy.isBoss and enemy.phase == 2 then 1.4 else 2.1)
				end
			else
				-- Return gently to home spawn
				if (enemy.root.Position - enemy.homePos).Magnitude > 6 then
					enemy.humanoid:MoveTo(enemy.homePos)
				end
			end
		end
	end)
end

function EnemyAIServer.spawnMarauder(pos: Vector3)
	local rig = NpcRigBuilder.buildRig({
		name = "Ashen Marauder",
		title = "LV.3 · TRAINING FOE",
		position = pos,
		scale = 1.12,
		maxHp = 120,
		walkSpeed = 13,
		skinColor = Color3.fromRGB(88, 78, 86),
		torsoColor = Color3.fromRGB(48, 34, 38),
		limbColor = Color3.fromRGB(34, 30, 36),
		accentColor = Color3.fromRGB(235, 92, 42),
		eyeColor = Color3.fromRGB(255, 118, 42),
		weaponColor = Color3.fromRGB(245, 128, 48),
		isBoss = false,
	})
	rig.Parent = enemyFolder

	local hum = rig:FindFirstChildOfClass("Humanoid") :: Humanoid
	local root = rig.PrimaryPart :: BasePart
	local enemy: EnemyInstance = {
		id = "ashen_marauder",
		name = "Ashen Marauder",
		isBoss = false,
		model = rig,
		humanoid = hum,
		root = root,
		homePos = pos,
		maxHp = 120,
		attackDamage = 16,
		attackRange = 8,
		aggroRange = 36,
		telegraphDuration = 0.85,
		attackRadius = 9,
		phase = 1,
		staggeredUntil = 0,
		attackCooldownUntil = 0,
		xpReward = 45,
		goldReward = 22,
		materialPool = { "Iron", "Copper", "Tin", "Silver", "Obsidian" },
		contributors = {},
		alive = true,
	}
	activeEnemies[rig] = enemy
	runEnemyLoop(enemy)
end

function EnemyAIServer.spawnBoss(pos: Vector3)
	local rig = NpcRigBuilder.buildRig({
		name = "Taros Element Titan",
		title = "TRIAL BOSS · 2 PHASES",
		position = pos,
		scale = 2.3,
		maxHp = 620,
		walkSpeed = 13,
		skinColor = Color3.fromRGB(46, 38, 52),
		torsoColor = Color3.fromRGB(32, 24, 38),
		limbColor = Color3.fromRGB(40, 32, 44),
		accentColor = Color3.fromRGB(255, 168, 36),
		eyeColor = Color3.fromRGB(255, 92, 36),
		cloakColor = Color3.fromRGB(88, 22, 28),
		hasCrown = true,
		weaponColor = Color3.fromRGB(255, 138, 36),
		isBoss = true,
	})
	rig.Parent = enemyFolder

	local hum = rig:FindFirstChildOfClass("Humanoid") :: Humanoid
	local root = rig.PrimaryPart :: BasePart
	local enemy: EnemyInstance = {
		id = "taros_element_titan",
		name = "Taros Element Titan",
		isBoss = true,
		model = rig,
		humanoid = hum,
		root = root,
		homePos = pos,
		maxHp = 620,
		attackDamage = 26,
		attackRange = 14,
		aggroRange = 54,
		telegraphDuration = 0.95,
		attackRadius = 15,
		phase = 1,
		staggeredUntil = 0,
		attackCooldownUntil = 0,
		xpReward = 180,
		goldReward = 95,
		materialPool = { "Obsidian", "Astral Steel", "Dragonbone", "Soul Amber" },
		contributors = {},
		alive = true,
	}
	activeEnemies[rig] = enemy
	broadcastBossState(enemy)
	runEnemyLoop(enemy)
end

function EnemyAIServer.start()
	local old = Workspace:FindFirstChild("TarosEnemies")
	if old then
		old:Destroy()
	end
	enemyFolder = Instance.new("Folder")
	enemyFolder.Name = "TarosEnemies"
	enemyFolder.Parent = Workspace

	for _, spawnPos in ipairs(WorldBuilder.TRAINING_SPAWNS) do
		EnemyAIServer.spawnMarauder(spawnPos)
	end
	EnemyAIServer.spawnBoss(WorldBuilder.BOSS_SPAWN)
end

return EnemyAIServer
