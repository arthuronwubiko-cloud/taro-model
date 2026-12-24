--!strict
-- Main Server Bootstrap: Wires World, DataStore Persistence, Combat, 31 Pathways, 45-Node Skill Tree, and Forging

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CombatConfig = require(Shared:WaitForChild("CombatConfig"))
local Islands = require(Shared:WaitForChild("Islands"))
local Pathways = require(Shared:WaitForChild("Pathways"))
local SkillTree = require(Shared:WaitForChild("SkillTree"))
local WeaponsAndForging = require(Shared:WaitForChild("WeaponsAndForging"))
local Remotes = require(Shared:WaitForChild("Remotes"))

local WorldBuilder = require(script.Parent:WaitForChild("WorldBuilder"))
local PlayerDataService = require(script.Parent:WaitForChild("PlayerDataService"))
local EnemyAIServer = require(script.Parent:WaitForChild("EnemyAIServer"))

-- 1. Initialize Remotes, World, and Enemies
Remotes.getFolder()
WorldBuilder.build()
EnemyAIServer.start()

Remotes.getEvent("ClientReady").OnServerEvent:Connect(function(player: Player)
	PlayerDataService.syncClient(player)
end)

-- 2. Player Lifecycle & Auto-Save
Players.PlayerAdded:Connect(function(player: Player)
	PlayerDataService.loadPlayer(player)
end)

for _, player in ipairs(Players:GetPlayers()) do
	PlayerDataService.loadPlayer(player)
end

Players.PlayerRemoving:Connect(function(player: Player)
	PlayerDataService.unloadPlayer(player)
end)

game:BindToClose(function()
	PlayerDataService.saveAll()
end)

-- 3. Combat Action Handler (Server-Authoritative)
local function findEnemiesInRadius(origin: Vector3, radius: number): { any }
	local hits: { any } = {}
	local folder = EnemyAIServer.getEnemiesFolder()
	for _, child in ipairs(folder:GetChildren()) do
		if child:IsA("Model") then
			local enemy = EnemyAIServer.getEnemyFromModel(child)
			if enemy and enemy.alive then
				if (enemy.root.Position - origin).Magnitude <= radius then
					table.insert(hits, enemy)
				end
			end
		end
	end
	return hits
end

Remotes.getEvent("CombatAction").OnServerEvent:Connect(function(player: Player, payload: any)
	if typeof(payload) ~= "table" then
		return
	end
	local session = PlayerDataService.getSession(player)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not session or not hum or not hrp or hum.Health <= 0 then
		return
	end

	local action = payload.action
	local now = os.clock()
	local bonuses = SkillTree.computeBonuses(session.profile.unlockedSkills)
	local seqMult = Pathways.getSequencePowerMultiplier(session.profile.sequence)
	local auraMult = if session.auraActive then (1 + CombatConfig.AURA_BASE_DAMAGE_BONUS + bonuses.auraDamageBonus) else 1.0
	local palette = Pathways.getPalette(session.profile.pathway)

	if action == "Melee" then
		local cd = CombatConfig.COMBO_COOLDOWN_SEC * bonuses.cooldownMult
		if now - session.lastSwingTime < cd then
			return
		end
		if session.stamina < CombatConfig.COMBO_STAMINA_COST then
			return
		end

		if now - session.lastSwingTime > CombatConfig.COMBO_WINDOW_SEC then
			session.comboStep = 1
		else
			session.comboStep = (session.comboStep % 3) + 1
		end
		session.lastSwingTime = now
		session.stamina = math.max(0, session.stamina - CombatConfig.COMBO_STAMINA_COST)

		local wpn = WeaponsAndForging.getWeapon(session.profile.equippedWeapon)
		local comboMult = CombatConfig.COMBO_MULTIPLIERS[session.comboStep] or 1.0
		if session.comboStep == 3 then
			comboMult *= bonuses.heavyFinisherMult
		end

		local counterMult = 1.0
		if now <= session.dodgeCounterUntil then
			counterMult += bonuses.dodgeCounterBonus
			session.dodgeCounterUntil = 0
		end

		local dmg = wpn.damage * comboMult * bonuses.meleeMult * seqMult * auraMult * counterMult
		local strikeCenter = hrp.Position + hrp.CFrame.LookVector * 5.0
		local radius = if session.comboStep == 3 and bonuses.heavyShockwave then 14 else CombatConfig.COMBO_RANGE_STUDS
		local hits = findEnemiesInRadius(strikeCenter, radius)

		for _, enemy in ipairs(hits) do
			EnemyAIServer.damageEnemy(enemy, player, dmg, session.comboStep == 3, if session.comboStep == 3 then "HEAVY!" else nil)
			if bonuses.siphonSpiritOnHit > 0 then
				session.spirit = math.min(session.maxSpirit, session.spirit + bonuses.siphonSpiritOnHit)
			end
		end

		Remotes.getEvent("CombatFeedback"):FireAllClients({
			kind = "MeleeSwing",
			position = strikeCenter,
			comboStep = session.comboStep,
			color = if session.auraActive then palette.emissive else wpn.bladeColor,
			shockwave = (session.comboStep == 3 and bonuses.heavyShockwave),
		})
		PlayerDataService.syncClient(player)

	elseif action == "Parry" then
		if now < session.parryCooldownUntil then
			return
		end
		local window = CombatConfig.PARRY_WINDOW_SEC + bonuses.parryWindowBonus
		session.parryUntil = now + window
		session.parryCooldownUntil = now + CombatConfig.PARRY_COOLDOWN_SEC
		Remotes.getEvent("CombatFeedback"):FireAllClients({
			kind = "ParryStance",
			position = hrp.Position,
			color = Color3.fromRGB(255, 224, 96),
		})

	elseif action == "Dodge" then
		if now < session.dodgeCooldownUntil then
			return
		end
		local cost = math.floor(CombatConfig.DODGE_STAMINA_COST * bonuses.dodgeStaminaMult + 0.5)
		if session.stamina < cost then
			return
		end
		session.stamina = math.max(0, session.stamina - cost)
		session.iframeUntil = now + CombatConfig.DODGE_IFRAME_SEC
		session.dodgeCooldownUntil = now + CombatConfig.DODGE_COOLDOWN_SEC
		PlayerDataService.syncClient(player)

	elseif action == "SprintStart" then
		if session.stamina >= CombatConfig.SPRINT_MIN_STAMINA and not session.sprinting then
			session.sprinting = true
			PlayerDataService.applyDerivedStats(player, false)
			PlayerDataService.syncClient(player)
		end

	elseif action == "SprintStop" then
		if session.sprinting then
			session.sprinting = false
			PlayerDataService.applyDerivedStats(player, false)
			PlayerDataService.syncClient(player)
		end

	elseif action == "ToggleAura" then
		session.auraActive = not session.auraActive
		PlayerDataService.updateAuraVisual(player)
		PlayerDataService.notify(
			player,
			if session.auraActive then "Armament Aura [H] ACTIVATED" else "Armament Aura deactivated",
			palette.emissive
		)
		PlayerDataService.syncClient(player)

	elseif action == "SkillZ" or action == "SkillX" or action == "SkillC" then
		local key = string.sub(action, 6, 6) -- "Z" | "X" | "C"
		local spec = CombatConfig.SKILLS[key]
		if not spec then
			return
		end
		local cdUntil = session.skillCooldowns[key] or 0
		if now < cdUntil then
			return
		end
		if session.spirit < spec.spiritCost then
			PlayerDataService.notify(player, "Not enough Spirituality!", Color3.fromRGB(255, 118, 118))
			return
		end

		session.spirit = math.max(0, session.spirit - spec.spiritCost)
		session.skillCooldowns[key] = now + (spec.cooldown * bonuses.cooldownMult)

		local castOrigin = if key == "Z"
			then hrp.Position + hrp.CFrame.LookVector * 14
			else hrp.Position

		local dmg = spec.baseDamage * bonuses.arcaneMult * seqMult * auraMult
		local hits = findEnemiesInRadius(castOrigin, spec.radius)
		for _, enemy in ipairs(hits) do
			EnemyAIServer.damageEnemy(enemy, player, dmg, key == "C", key == "C" and "DOMAIN!" or nil)
		end

		Remotes.getEvent("CombatFeedback"):FireAllClients({
			kind = "PathwaySkill",
			skillKey = key,
			origin = hrp.Position,
			targetPos = castOrigin,
			radius = spec.radius,
			color = palette.emissive,
		})
		PlayerDataService.syncClient(player)
	end
end)

-- 4. Pathway Selection (STRICT SINGLE-PATHWAY LOCK) & Sequence Ascension
Remotes.getEvent("PathwayAction").OnServerEvent:Connect(function(player: Player, payload: any)
	if typeof(payload) ~= "table" then
		return
	end
	local session = PlayerDataService.getSession(player)
	if not session then
		return
	end

	if payload.action == "Select" and typeof(payload.pathway) == "string" then
		if not Pathways.isValid(payload.pathway) or payload.pathway == "Unawakened Mortal" then
			return
		end
		-- Enforce: cannot be on more than one pathway at a time!
		if session.profile.pathway ~= "Unawakened Mortal" then
			PlayerDataService.notify(
				player,
				"Locked to [" .. session.profile.pathway .. "] — you can only walk ONE Pathway!",
				Color3.fromRGB(255, 128, 98)
			)
			return
		end
		session.profile.pathway = payload.pathway
		session.profile.sequence = 9
		session.dirty = true
		PlayerDataService.applyDerivedStats(player, true)
		PlayerDataService.updateAuraVisual(player)
		PlayerDataService.notify(
			player,
			"AWAKENED PATHWAY: " .. payload.pathway .. " (Sequence 9) — Bound to this path!",
			Pathways.getPalette(payload.pathway).emissive
		)
		PlayerDataService.syncClient(player)

	elseif payload.action == "Ascend" then
		if session.profile.pathway == "Unawakened Mortal" then
			PlayerDataService.notify(player, "Visit Oracle Vespera on Isle of the 30 Paths to awaken your Pathway!", Color3.fromRGB(255, 162, 92))
			return
		end
		if session.profile.sequence <= 0 then
			PlayerDataService.notify(player, "You have already reached Sequence 0 · True Sovereign!", Color3.fromRGB(255, 224, 96))
			return
		end
		local cost = Pathways.getBreakthroughXp(session.profile.sequence)
		if session.profile.xp < cost then
			PlayerDataService.notify(player, string.format("Need %d XP to ascend (have %d).", cost, session.profile.xp), Color3.fromRGB(255, 118, 118))
			return
		end
		session.profile.xp -= cost
		session.profile.sequence -= 1
		session.profile.skillPoints += 1
		session.dirty = true
		PlayerDataService.applyDerivedStats(player, true)
		PlayerDataService.notify(
			player,
			string.format("PATHWAY BREAKTHROUGH! %s -> Sequence %d (+1 Skill Point)!", session.profile.pathway, session.profile.sequence),
			Pathways.getPalette(session.profile.pathway).emissive
		)
		PlayerDataService.syncClient(player)
	end
end)

-- 5. 45-Node Constellation Skill Tree Handler
Remotes.getEvent("SkillTreeAction").OnServerEvent:Connect(function(player: Player, payload: any)
	if typeof(payload) ~= "table" then
		return
	end
	local session = PlayerDataService.getSession(player)
	if not session then
		return
	end

	if payload.action == "Unlock" and typeof(payload.nodeId) == "string" then
		local ok, reason = SkillTree.canUnlock(payload.nodeId, session.profile.unlockedSkills, session.profile.skillPoints)
		if not ok then
			PlayerDataService.notify(player, reason, Color3.fromRGB(255, 128, 128))
			return
		end
		local node = SkillTree.NODES[payload.nodeId]
		session.profile.skillPoints -= node.cost
		session.profile.unlockedSkills[payload.nodeId] = true
		session.dirty = true
		PlayerDataService.applyDerivedStats(player, true)
		PlayerDataService.notify(player, "Illuminated [" .. node.name .. "]!", Color3.fromRGB(248, 212, 96))
		PlayerDataService.syncClient(player)

	elseif payload.action == "RefundLeaf" and typeof(payload.nodeId) == "string" then
		local ok, reason = SkillTree.canRefundLeaf(payload.nodeId, session.profile.unlockedSkills)
		if not ok then
			PlayerDataService.notify(player, reason, Color3.fromRGB(255, 128, 128))
			return
		end
		if session.profile.gold < SkillTree.LEAF_REFUND_GOLD then
			PlayerDataService.notify(player, "Need " .. tostring(SkillTree.LEAF_REFUND_GOLD) .. " Gold to refund node.", Color3.fromRGB(255, 128, 128))
			return
		end
		local node = SkillTree.NODES[payload.nodeId]
		session.profile.gold -= SkillTree.LEAF_REFUND_GOLD
		session.profile.unlockedSkills[payload.nodeId] = nil
		session.profile.skillPoints += node.cost
		session.dirty = true
		PlayerDataService.applyDerivedStats(player, false)
		PlayerDataService.notify(player, "Refunded [" .. node.name .. "] (+" .. tostring(node.cost) .. " SP).", Color3.fromRGB(168, 224, 255))
		PlayerDataService.syncClient(player)

	elseif payload.action == "FullRespec" then
		if session.profile.gold < SkillTree.FULL_RESPEC_GOLD then
			PlayerDataService.notify(player, "Need " .. tostring(SkillTree.FULL_RESPEC_GOLD) .. " Gold for Full Respec.", Color3.fromRGB(255, 128, 128))
			return
		end
		local refunded = 0
		for nodeId, isUnlocked in pairs(session.profile.unlockedSkills) do
			if isUnlocked and SkillTree.NODES[nodeId] then
				refunded += SkillTree.NODES[nodeId].cost
			end
		end
		if refunded == 0 then
			return
		end
		session.profile.gold -= SkillTree.FULL_RESPEC_GOLD
		session.profile.unlockedSkills = {}
		session.profile.skillPoints += refunded
		session.dirty = true
		PlayerDataService.applyDerivedStats(player, false)
		PlayerDataService.notify(player, "Constellation Respec complete (+" .. tostring(refunded) .. " SP).", Color3.fromRGB(168, 224, 255))
		PlayerDataService.syncClient(player)
	end
end)

-- 6. Blacksmith Forging (Proximity-Gated to Blacksmith Aldric) & Backpack Equip
local function isNearPosition(player: Player, targetPos: Vector3, maxDist: number): boolean
	local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp then
		return false
	end
	return (hrp.Position - targetPos).Magnitude <= maxDist
end

Remotes.getEvent("ForgeAction").OnServerEvent:Connect(function(player: Player, payload: any)
	if typeof(payload) ~= "table" or typeof(payload.weaponId) ~= "string" then
		return
	end
	local session = PlayerDataService.getSession(player)
	local wpn = WeaponsAndForging.WEAPONS[payload.weaponId]
	if not session or not wpn then
		return
	end

	if payload.action == "Equip" then
		if not session.profile.ownedWeapons[wpn.id] then
			PlayerDataService.notify(player, "Visit Blacksmith Aldric on Ironforge Isle to forge this weapon!", Color3.fromRGB(255, 128, 128))
			return
		end
		session.profile.equippedWeapon = wpn.id
		session.dirty = true
		PlayerDataService.attachWeaponModel(player)
		PlayerDataService.notify(player, "Equipped " .. wpn.name .. " (" .. tostring(wpn.damage) .. " DMG)", Color3.fromRGB(152, 232, 255))
		PlayerDataService.syncClient(player)

	elseif payload.action == "Forge" then
		if not isNearPosition(player, WorldBuilder.FORGE_POS, 28) then
			PlayerDataService.notify(player, "You must stand near Blacksmith Aldric's Forge on Ironforge Isle!", Color3.fromRGB(255, 128, 98))
			return
		end
		if session.profile.ownedWeapons[wpn.id] then
			session.profile.equippedWeapon = wpn.id
			PlayerDataService.attachWeaponModel(player)
			PlayerDataService.syncClient(player)
			return
		end
		if session.profile.gold < wpn.goldCost then
			PlayerDataService.notify(player, string.format("Need %d Gold to forge %s.", wpn.goldCost, wpn.name), Color3.fromRGB(255, 128, 128))
			return
		end
		for matName, needed in pairs(wpn.materials) do
			if (session.profile.materials[matName] or 0) < needed then
				PlayerDataService.notify(player, string.format("Need %d %s to forge %s.", needed, matName, wpn.name), Color3.fromRGB(255, 128, 128))
				return
			end
		end
		session.profile.gold -= wpn.goldCost
		for matName, needed in pairs(wpn.materials) do
			session.profile.materials[matName] = (session.profile.materials[matName] or 0) - needed
		end
		session.profile.ownedWeapons[wpn.id] = true
		session.profile.equippedWeapon = wpn.id
		session.dirty = true
		PlayerDataService.attachWeaponModel(player)
		PlayerDataService.notify(player, "FORGED & EQUIPPED: " .. wpn.name .. "!", Color3.fromRGB(255, 212, 92))
		PlayerDataService.syncClient(player)
	end
end)

-- 7. Smeltery Kiln Handler (Proximity-Gated to Kiln Master Kael)
Remotes.getEvent("KilnAction").OnServerEvent:Connect(function(player: Player, payload: any)
	if typeof(payload) ~= "table" or payload.action ~= "Smelt" or typeof(payload.recipeId) ~= "string" then
		return
	end
	local session = PlayerDataService.getSession(player)
	local recipe = WeaponsAndForging.KILN_RECIPES[payload.recipeId]
	if not session or not recipe then
		return
	end
	if not isNearPosition(player, WorldBuilder.KILN_POS, 28) then
		PlayerDataService.notify(player, "You must stand near Kiln Master Kael's Kiln on Ironforge Isle!", Color3.fromRGB(255, 128, 98))
		return
	end
	if session.profile.gold < recipe.goldCost then
		PlayerDataService.notify(player, string.format("Need %d Gold to smelt %s.", recipe.goldCost, recipe.outputMat), Color3.fromRGB(255, 128, 128))
		return
	end
	for matName, needed in pairs(recipe.inputs) do
		if (session.profile.materials[matName] or 0) < needed then
			PlayerDataService.notify(player, string.format("Need %d %s to smelt %s.", needed, matName, recipe.outputMat), Color3.fromRGB(255, 128, 128))
			return
		end
	end
	session.profile.gold -= recipe.goldCost
	for matName, needed in pairs(recipe.inputs) do
		session.profile.materials[matName] = (session.profile.materials[matName] or 0) - needed
	end
	session.profile.materials[recipe.outputMat] = (session.profile.materials[recipe.outputMat] or 0) + recipe.outputQty
	session.dirty = true
	PlayerDataService.notify(
		player,
		string.format("SMELTED: +%d %s!", recipe.outputQty, recipe.outputMat),
		Color3.fromRGB(255, 178, 72)
	)
	PlayerDataService.syncClient(player)
end)

-- 8. Harbor Boat Spawning & Fixed 5-Island Fast Travel
Remotes.getEvent("HarborAction").OnServerEvent:Connect(function(player: Player, payload: any)
	if typeof(payload) ~= "table" or typeof(payload.islandId) ~= "string" then
		return
	end
	local isl = Islands.getById(payload.islandId)
	if not isl then
		return
	end
	if payload.action == "SpawnBoat" then
		WorldBuilder.spawnBoat(isl.id)
		PlayerDataService.notify(player, "Sailboat launched at " .. isl.name .. " dock!", Color3.fromRGB(98, 224, 255))
	elseif payload.action == "WarpIsland" then
		local char = player.Character
		if char then
			char:PivotTo(CFrame.new(isl.warpPos))
			PlayerDataService.notify(player, "Arrived at " .. isl.name .. "!", isl.accentColor)
		end
	end
end)

-- 7. Resource Regen & Periodic Auto-Save Loop
task.spawn(function()
	local saveTimer = 0
	while true do
		local dt = 0.25
		task.wait(dt)
		saveTimer += dt

		for _, player in ipairs(Players:GetPlayers()) do
			local session = PlayerDataService.getSession(player)
			if session then
				local changed = false
				local char = player.Character
				local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
				local isMoving = hrp ~= nil and Vector3.new(hrp.AssemblyLinearVelocity.X, 0, hrp.AssemblyLinearVelocity.Z).Magnitude > 2.5

				if session.sprinting and isMoving then
					session.stamina = math.max(0, session.stamina - CombatConfig.SPRINT_STAMINA_DRAIN_PER_SEC * dt)
					changed = true
					if session.stamina <= 0 then
						session.sprinting = false
						PlayerDataService.applyDerivedStats(player, false)
					end
				elseif session.stamina < session.maxStamina then
					session.stamina = math.min(session.maxStamina, session.stamina + CombatConfig.STAMINA_REGEN_PER_SEC * dt)
					changed = true
				end
				if session.auraActive then
					session.spirit = math.max(0, session.spirit - CombatConfig.AURA_SPIRIT_DRAIN_PER_SEC * dt)
					changed = true
					if session.spirit <= 0 then
						session.auraActive = false
						PlayerDataService.updateAuraVisual(player)
					end
				elseif session.spirit < session.maxSpirit then
					session.spirit = math.min(session.maxSpirit, session.spirit + CombatConfig.SPIRIT_REGEN_PER_SEC * dt)
					changed = true
				end
				if changed then
					PlayerDataService.syncClient(player)
				end
			end
		end

		if saveTimer >= 60 then
			saveTimer = 0
			for _, player in ipairs(Players:GetPlayers()) do
				local session = PlayerDataService.getSession(player)
				if session and session.dirty then
					PlayerDataService.savePlayer(player)
				end
			end
		end
	end
end)
