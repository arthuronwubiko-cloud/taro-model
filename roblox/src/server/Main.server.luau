--!strict
-- Unified First Sea Server Bootstrap:
--   * 21 Organic Islands + 6 Vaulted Phenomena + 40m Day/20-Day Clock
--   * 3/Day Wild Devil Fruit Trees + 112 Fruits + 30 Verbatim Pathways
--   * 10 Stats (9 pts/lv), Strict 1-Fruit/1-Pathway, 4-Slot Hotbar, 100 V| Tingen Grapple
--   * Quest-Only Verits (V|), Boss Tarots, Promo Codes (NO normal-player '/' commands!), 105 Titles

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CombatConfig = require(Shared:WaitForChild("CombatConfig"))
local Islands = require(Shared:WaitForChild("Islands"))
local StatConfig = require(Shared:WaitForChild("StatConfig"))
local AccessoriesAndPassives = require(Shared:WaitForChild("AccessoriesAndPassives"))
local WeaponsCatalog = require(Shared:WaitForChild("WeaponsCatalog"))
local TingenHarborGrapple = require(Shared:WaitForChild("TingenHarborGrapple"))
local Fruits = Shared:WaitForChild("Fruits")
local DevilFruitRegistry = require(Fruits:WaitForChild("DevilFruitRegistry"))
local PathwaysFolder = Shared:WaitForChild("Pathways")
local PathwayRegistry = require(PathwaysFolder:WaitForChild("PathwayRegistry"))
local Remotes = require(Shared:WaitForChild("Remotes"))

local WorldBuilder = require(script.Parent:WaitForChild("WorldBuilder"))
local PlayerDataService = require(script.Parent:WaitForChild("PlayerDataService"))
local EnemyAIServer = require(script.Parent:WaitForChild("EnemyAIServer"))
local PhenomenaClockService = require(script.Parent:WaitForChild("PhenomenaClockService"))
local WildFruitTreeService = require(script.Parent:WaitForChild("WildFruitTreeService"))
local LoadoutExclusivityService = require(script.Parent:WaitForChild("LoadoutExclusivityService"))
local StatService = require(script.Parent:WaitForChild("StatService"))
local TitleService = require(script.Parent:WaitForChild("TitleService"))

-- 1. Boot Remotes, World, Clock, Wild Fruit Trees & Humanoid Enemies
Remotes.getFolder()

-- #3 Treasure Chest Reward Callback
WorldBuilder.onChestOpened = function(player: Player, tier: string, verits: number, tarots: number)
	local session = PlayerDataService.getSession(player)
	if not session then return end
	session.profile.verits += verits
	session.profile.tarots += tarots
	session.dirty = true
	PlayerDataService.notify(player, string.format("%s CHEST OPENED! +%d V|%s", string.upper(tier), verits, if tarots > 0 then (" +" .. tostring(tarots) .. " Tarots") else ""), Color3.fromRGB(255, 212, 72))
	PlayerDataService.syncClient(player)
end

local function safeBoot(label: string, fn: () -> ())
	local ok, err = xpcall(fn, debug.traceback)
	if not ok then
		warn("[Taros] Boot error in " .. label .. ":\n" .. tostring(err))
	end
end

safeBoot("WorldBuilder.build", WorldBuilder.build)
safeBoot("EnemyAIServer.start", EnemyAIServer.start)

safeBoot("PhenomenaClockService.start", function()
	PhenomenaClockService.start(function(snap)
		Remotes.getEvent("ClockSync"):FireAllClients(snap)
		if snap.activePhenomenonName then
			for _, p in ipairs(Players:GetPlayers()) do
				PlayerDataService.notify(p, "20-DAY PHENOMENON OPENED: " .. snap.activePhenomenonName .. " (40m)!", Color3.fromRGB(255, 212, 92))
			end
		end
	end)
end)

safeBoot("WildFruitTreeService.start", function()
	WildFruitTreeService.start(
		function() return PhenomenaClockService.getSnapshot().daySlot end,
		function(player, fruitDef)
			local session = PlayerDataService.getSession(player)
			if not session then return end
			session.profile.fruitStorageBag[fruitDef.id] = (session.profile.fruitStorageBag[fruitDef.id] or 0) + 1
			session.profile.wildFruitsClaimed += 1
			session.dirty = true
			TitleService.unlock(player, session.profile :: any, "t077")
			if session.profile.wildFruitsClaimed >= 15 then
				TitleService.unlock(player, session.profile :: any, "t078")
			end
			PlayerDataService.notify(player, string.format("CLAIMED WILD FRUIT: [%s] %s (Stored in Bag!)", fruitDef.rarity, fruitDef.name), fruitDef.color)
			PlayerDataService.syncClient(player)
		end
	)
end)

local ZoanRigBuilder = require(script.Parent:WaitForChild("ZoanRigBuilder"))

local function tryRequireService(serviceName: string): any?
	local mod = script.Parent:FindFirstChild(serviceName)
	if not mod then
		return nil
	end
	local ok, result = pcall(require, mod)
	if ok then
		return result
	end
	warn("[Taros] Failed to require " .. serviceName .. ": " .. tostring(result))
	return nil
end

local AllyService = tryRequireService("AllyService")
local BoatService = tryRequireService("BoatService")
local SeaDangerService = tryRequireService("SeaDangerService")
local GrappleService = tryRequireService("GrappleService")
local TradingService = tryRequireService("TradingService")

safeBoot("AllyService.init", function()
	if AllyService and type(AllyService.init) == "function" then
		AllyService.init()
	end
end)
safeBoot("BoatService.init", function()
	if BoatService and type(BoatService.init) == "function" then
		BoatService.init()
	end
end)
safeBoot("SeaDangerService.init", function()
	if SeaDangerService and type(SeaDangerService.init) == "function" then
		SeaDangerService.init()
	end
end)
safeBoot("GrappleService.init", function()
	if GrappleService and type(GrappleService.init) == "function" then
		GrappleService.init(PlayerDataService.getSession)
	end
end)
safeBoot("TradingService.init", function()
	if TradingService and type(TradingService.init) == "function" then
		TradingService.init(PlayerDataService)
	end
end)

-- 2. Player Lifecycle & ClientReady Handshake
Remotes.getEvent("ClientReady").OnServerEvent:Connect(function(player: Player)
	if not PlayerDataService.getSession(player) then
		PlayerDataService.loadPlayer(player)
	end
	PlayerDataService.syncClient(player)
	Remotes.getEvent("ClockSync"):FireClient(player, PhenomenaClockService.getSnapshot())
end)

Players.PlayerAdded:Connect(function(p)
	task.spawn(PlayerDataService.loadPlayer, p)
end)
for _, p in ipairs(Players:GetPlayers()) do
	task.spawn(PlayerDataService.loadPlayer, p)
end
Players.PlayerRemoving:Connect(PlayerDataService.unloadPlayer)
game:BindToClose(PlayerDataService.saveAll)

-- 3. Combat Action Handler (4-Slot Hotbar, M1, R-Parry, Q-Dash, Shift-Sprint, J/K Haki, Z-G Skills)
local Workspace = game:GetService("Workspace")

local function findEnemiesInRadius(origin: Vector3, radius: number): { any }
	local hits: { any } = {}
	for _, child in ipairs(EnemyAIServer.getEnemiesFolder():GetChildren()) do
		if child:IsA("Model") then
			local e = EnemyAIServer.getEnemyFromModel(child)
			if e and e.alive and (e.root.Position - origin).Magnitude <= radius then
				table.insert(hits, e)
			end
		end
	end
	return hits
end

local function applyKnockback(enemy: any, origin: Vector3, speed: number)
	if not enemy or not enemy.root or enemy.isBoss or enemy.root.Anchored then
		return
	end
	local delta = enemy.root.Position - origin
	local flat = Vector3.new(delta.X, 0, delta.Z)
	if flat.Magnitude < 0.05 then return end
	local dir = flat.Unit
	local att = Instance.new("Attachment")
	att.Parent = enemy.root
	local lv = Instance.new("LinearVelocity")
	lv.Attachment0 = att
	lv.MaxForce = 45000
	lv.VectorVelocity = dir * speed + Vector3.new(0, 12, 0)
	lv.Parent = enemy.root
	task.delay(0.18, function()
		if lv and lv.Parent then lv:Destroy() end
		if att and att.Parent then att:Destroy() end
	end)
end

local function getFury(session: any): number
	local f = session.furyMeter
	if typeof(f) ~= "number" then
		f = 50
		session.furyMeter = f
	end
	return f
end

local function addFury(player: Player, session: any, amount: number)
	local nextVal = math.clamp(getFury(session) + amount, 0, 100)
	session.furyMeter = nextVal
	player:SetAttribute("FuryMeter", math.floor(nextVal + 0.5))
end

local function getPlayerPathwayId(target: Player): string?
	local s = PlayerDataService.getSession(target)
	return if s then s.profile.activePathwayId else nil
end

local function hasSelfDuoResonance(player: Player, session: any): boolean
	if not AllyService or type(AllyService.hasSelfOnlyDuoResonance) ~= "function" then
		return false
	end
	local myPathway = session.profile.activePathwayId
	if not myPathway then return false end
	local ok, result = pcall(AllyService.hasSelfOnlyDuoResonance, player, myPathway, getPlayerPathwayId)
	return ok and result == true
end

local function getPassiveMods(session: any): { critBonus: number, cdMult: number, lifestealPct: number, dmgBonus: number, drBonus: number, swimBonus: number, energyBonus: number }
	local out = { critBonus = 0, cdMult = 1, lifestealPct = 0, dmgBonus = 0, drBonus = 0, swimBonus = 0, energyBonus = 0 }
	local pid = (session.profile :: any).activePassiveId
	local def = if typeof(pid) == "string" then (AccessoriesAndPassives.getPassive(pid) :: any) else nil
	if def then
		if typeof(def.critBonus) == "number" then out.critBonus = def.critBonus end
		if typeof(def.cdMult) == "number" then out.cdMult = def.cdMult end
		if typeof(def.lifestealPct) == "number" then out.lifestealPct = def.lifestealPct end
		if typeof(def.dmgBonus) == "number" then out.dmgBonus = def.dmgBonus end
		if typeof(def.drBonus) == "number" then out.drBonus = def.drBonus end
		if typeof(def.swimBonus) == "number" then out.swimBonus = def.swimBonus end
		if typeof(def.energyBonus) == "number" then out.energyBonus = def.energyBonus end
	end
	return out
end

local function syncSwimBonusAttr(player: Player, session: any)
	local lin = AccessoriesAndPassives.getLineage((session.profile :: any).lineageId)
	local pMods = getPassiveMods(session)
	player:SetAttribute("SwimBonus", (lin.swimBonus or 0) + pMods.swimBonus)
end

Remotes.getEvent("CombatAction").OnServerEvent:Connect(function(player: Player, payload: any)
	if typeof(payload) ~= "table" then return end
	local session = PlayerDataService.getSession(player)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not session or not hum or not hrp or hum.Health <= 0 then return end

	local action = payload.action
	local now = os.clock()
	local derived = StatConfig.computeDerived(session.profile.stats)
	local dualRes = PathwayRegistry.hasDualTagResonance(session.profile.activePathwayId, session.profile.activeDevilFruitId)
	local duoSelf = hasSelfDuoResonance(player, session)
	local resMult = (if dualRes then (1 + PathwayRegistry.DUAL_TAG_BONUS) else 1.0) * (if duoSelf then 1.04 else 1.0)
	local pMods = getPassiveMods(session)
	local sAny = session :: any

	if action == "SelectHotbar" and typeof(payload.slot) == "number" then
		if LoadoutExclusivityService.selectHotbarSlot(session :: any, math.floor(payload.slot)) then
			PlayerDataService.attachSlot3Model(player)
			PlayerDataService.syncClient(player)
		end

	elseif action == "SprintStart" then
		if session.energy >= CombatConfig.SPRINT_MIN_STAMINA and not session.sprinting then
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

	elseif action == "ToggleBuso" then
		if session.profile.busoHakiStage < 1 then
			PlayerDataService.notify(player, "Unlock Busoshoku Haki on Island #2 Windmill Gale-Terrace (25,000 V|)!", Color3.fromRGB(255, 148, 92))
			return
		end
		session.busoActive = not session.busoActive
		PlayerDataService.updateVisuals(player)
		PlayerDataService.syncClient(player)

	elseif action == "ToggleInstinct" then
		if not session.profile.observationUnlocked then
			PlayerDataService.notify(player, "Find the hidden Fake Library Wall on #5 Brass Astrolabe (750,000 V|)!", Color3.fromRGB(128, 224, 255))
			return
		end
		session.instinctActive = not session.instinctActive
		player:SetAttribute("InstinctActive", session.instinctActive)
		PlayerDataService.syncClient(player)

	elseif action == "Parry" then
		if now < session.parryCooldownUntil then return end
		session.parryUntil = now + CombatConfig.PARRY_WINDOW_SEC
		session.parryCooldownUntil = now + CombatConfig.PARRY_COOLDOWN_SEC
		Remotes.getEvent("CombatFeedback"):FireAllClients({ kind = "ParryStance", position = hrp.Position, color = Color3.fromRGB(255, 224, 96) })

	elseif action == "Dodge" then
		if now < session.dodgeCooldownUntil or session.energy < CombatConfig.DODGE_STAMINA_COST then return end
		session.energy -= CombatConfig.DODGE_STAMINA_COST
		local extraIframe = if (session.profile :: any).activePassiveId == "nocturne" then 0.35 else 0
		session.iframeUntil = now + CombatConfig.DODGE_IFRAME_SEC + extraIframe
		session.dodgeCooldownUntil = now + CombatConfig.DODGE_COOLDOWN_SEC
		PlayerDataService.syncClient(player)

	elseif action == "Melee" then
		local cd = CombatConfig.COMBO_COOLDOWN_SEC * derived.m1RecoveryMult * pMods.cdMult
		if now - session.lastSwingTime < cd then return end
		if now - session.lastSwingTime > CombatConfig.COMBO_WINDOW_SEC then
			session.comboStep = 1
		else
			session.comboStep = (session.comboStep % CombatConfig.COMBO_HITS) + 1
		end
		session.lastSwingTime = now

		local slot = session.activeHotbarSlot
		local baseDmg = 18
		local statMult = derived.meleeMult
		local masteryKey = "melee:combat"
		local swingCol = Color3.fromRGB(235, 212, 142)
		local isGunShot = false
		local gunRange = 95
		local reachMult = 1.0

		if session.zoanTransformed and session.profile.activeDevilFruitId then
			local zp = ZoanRigBuilder.getProfile(session.profile.activeDevilFruitId)
			if zp and zp.m1ReachMult then
				reachMult = zp.m1ReachMult
			end
		end

		if slot == 2 and session.profile.activeDevilFruitId then
			local f = DevilFruitRegistry.get(session.profile.activeDevilFruitId)
			if f then
				baseDmg = 22 * (1 + DevilFruitRegistry.getM1RarityBonus(f.id))
				statMult = derived.fruitMult * resMult
				masteryKey = "fruit:" .. f.id
				swingCol = f.color
			end
		elseif slot == 3 then
			if session.profile.equippedWeapon == TingenHarborGrapple.id and session.profile.ownedGrapple then
				baseDmg = 24
				statMult = derived.swordMult
				masteryKey = "weapon:tingen_harbor_grapple"
				swingCol = TingenHarborGrapple.spoolAccentColor
			else
				local wpn = WeaponsCatalog.getWeapon(session.profile.equippedWeapon)
				baseDmg = wpn.baseDamage
				statMult = derived.swordMult
				masteryKey = "weapon:" .. wpn.id
				swingCol = wpn.bladeColor
				if wpn.category == "Gun" then
					isGunShot = true
					gunRange = wpn.range or 105
				end
			end
		elseif slot == 4 and session.profile.activePathwayId then
			local p = PathwayRegistry.get(session.profile.activePathwayId)
			if p then
				baseDmg = 22
				statMult = derived.pathwayMult * resMult
				masteryKey = "pathway:" .. p.id
				swingCol = PathwayRegistry.hexToColor3(p.hex[1])
			end
		end

		local isPowerBomb = (session.comboStep == CombatConfig.POWER_BOMB_STEP)
		local hakiMult = if session.busoActive then (1.12 + session.profile.busoHakiStage * 0.04 + derived.hakiCoatingBonus) else 1.0
		local isCrit = isPowerBomb or (math.random() < (derived.critChance + pMods.critBonus))
		local dmg = baseDmg * statMult * hakiMult * (1 + pMods.dmgBonus) * (if isPowerBomb then 1.55 else 1.0) * (if isCrit then derived.critDamageMult else 1.0)

		if isGunShot then
			-- First Sea Gun attack: raycast toward targetPos or LookVector
			local aimDir = hrp.CFrame.LookVector
			if typeof(payload.targetPos) == "Vector3" then
				local d = payload.targetPos - hrp.Position
				if d.Magnitude > 0.5 then aimDir = d.Unit end
			end
			local rayParams = RaycastParams.new()
			rayParams.FilterType = Enum.RaycastFilterType.Exclude
			rayParams.FilterDescendantsInstances = { char }
			local hit = Workspace:Raycast(hrp.Position + Vector3.new(0, 1.2, 0), aimDir * gunRange, rayParams)
			local endPos = if hit then hit.Position else (hrp.Position + aimDir * gunRange)

			local hitAny = false
			if hit and hit.Instance then
				local model = hit.Instance:FindFirstAncestorOfClass("Model")
				if model then
					local enemy = EnemyAIServer.getEnemyFromModel(model)
					if enemy and enemy.alive then
						EnemyAIServer.damageEnemy(enemy, player, dmg, masteryKey, isCrit, if isCrit then "HEADSHOT!" else nil)
						hitAny = true
					end
				end
			end
			if hitAny then
				addFury(player, sAny, if session.zoanTransformed then 5.5 else 3.5)
				if pMods.lifestealPct > 0 then
					hum.Health = math.min(hum.MaxHealth, hum.Health + dmg * pMods.lifestealPct)
				end
			end
			Remotes.getEvent("CombatFeedback"):FireAllClients({
				kind = "PathwaySkill",
				skillKey = "Z",
				origin = hrp.Position + Vector3.new(0, 1.2, 0),
				targetPos = endPos,
				radius = 4,
				color = swingCol,
			})
			return
		end

		local strikeCenter = hrp.Position + hrp.CFrame.LookVector * (5.5 * math.min(reachMult, 1.8))
		local hitRadius = (if isPowerBomb then 13 else 10) * math.min(reachMult, 2.2)
		local landed = false
		for _, enemy in ipairs(findEnemiesInRadius(strikeCenter, hitRadius)) do
			landed = true
			EnemyAIServer.damageEnemy(enemy, player, dmg, masteryKey, isCrit, if isPowerBomb then "POWER BOMB!" else nil)
			if isPowerBomb then
				applyKnockback(enemy, hrp.Position, 48)
			end
			if session.busoActive then
				session.profile.busoHakiHits += 1
				local newStage = math.min(5, 1 + math.floor(session.profile.busoHakiHits / 150))
				if newStage > session.profile.busoHakiStage then
					session.profile.busoHakiStage = newStage
					if newStage >= 3 then TitleService.unlock(player, session.profile :: any, "t024") end
					if newStage >= 5 then TitleService.unlock(player, session.profile :: any, "t025") end
					PlayerDataService.updateVisuals(player)
					PlayerDataService.notify(player, "BUSOSHOKU HAKI EVOLVED -> Stage " .. tostring(newStage) .. "!", Color3.fromRGB(178, 102, 255))
				end
			end
		end

		if landed then
			addFury(player, sAny, if session.zoanTransformed then 5.5 else 3.5)
			if pMods.lifestealPct > 0 then
				hum.Health = math.min(hum.MaxHealth, hum.Health + dmg * pMods.lifestealPct)
			end
		end

		Remotes.getEvent("CombatFeedback"):FireAllClients({
			kind = "MeleeSwing",
			position = strikeCenter,
			comboStep = session.comboStep, -- P0 FIX: exact 1..5 (5 on Power Bomb!)
			color = swingCol,
			shockwave = isPowerBomb,
		})
		PlayerDataService.syncClient(player)

	elseif action == "Skill" and typeof(payload.key) == "string" then
		local key = payload.key -- "Z" | "X" | "C" | "V" | "F" | "G"
		local energyCosts = { Z = 16, X = 24, C = 32, V = 40, F = 18, G = 52 }
		local cds = { Z = 2.5, X = 4.5, C = 6.5, V = 9.0, F = 4.0, G = 13.0 }
		local baseDmgs = { Z = 32, X = 46, C = 60, V = 78, F = 24, G = 115 }
		local cost = energyCosts[key] or 20
		if now < (session.skillCooldowns[key] or 0) then return end
		if session.energy < cost then
			PlayerDataService.notify(player, "Not enough Blue Energy!", Color3.fromRGB(112, 204, 255))
			return
		end

		local slot = session.activeHotbarSlot
		local col = Color3.fromRGB(168, 112, 255)
		local statMult = derived.meleeMult
		local masteryKey = "melee:combat"

		if slot == 2 and session.profile.activeDevilFruitId then
			local f = DevilFruitRegistry.get(session.profile.activeDevilFruitId)
			if f then
				col = f.color
				statMult = derived.fruitMult * resMult
				masteryKey = "fruit:" .. f.id
				if key == "V" and f.family == "Zoan" then
					local curForm: string = sAny.zoanForm or (if session.zoanTransformed then "Hybrid" else "Base")
					local nextForm = if curForm == "Base" then "Hybrid" elseif curForm == "Hybrid" then "FullBeast" else "Base"
					local minFury = if nextForm == "FullBeast" then 50 elseif nextForm == "Hybrid" then 25 else 0
					if getFury(sAny) < minFury then
						PlayerDataService.notify(player, string.format("Need %d Fury for %s Form!", minFury, nextForm), Color3.fromRGB(255, 178, 86))
					else
						sAny.zoanForm = nextForm
						session.zoanTransformed = (nextForm ~= "Base")
						ZoanRigBuilder.applyTransformation(char, f.id, nextForm :: any)
						PlayerDataService.notify(player, string.format("%s FORM: %s", string.upper(f.name), nextForm), f.accentColor)
						if f.rarity == "Mythical" or f.rarity == "Legendary" then
							TitleService.unlock(player, session.profile :: any, "t081")
						end
					end
				end
			end
		elseif slot == 3 then
			statMult = derived.swordMult
			masteryKey = "weapon:" .. session.profile.equippedWeapon
			col = Color3.fromRGB(245, 206, 98)
		elseif slot == 4 and session.profile.activePathwayId then
			local p = PathwayRegistry.get(session.profile.activePathwayId)
			if p then
				col = PathwayRegistry.hexToColor3(p.hex[1])
				statMult = derived.pathwayMult * resMult
				masteryKey = "pathway:" .. p.id
			end
		end

		session.energy -= cost
		local duoHaste = if duoSelf then 0.96 else 1.0 -- strictly self-only +4% Duo Resonance haste
		session.skillCooldowns[key] = now + (cds[key] or 4.0) * derived.skillHasteMult * pMods.cdMult * duoHaste

		-- Apply Busoshoku Haki bonus to skills as well!
		local hakiMult = if session.busoActive then (1.12 + session.profile.busoHakiStage * 0.04 + derived.hakiCoatingBonus) else 1.0
		local radius = if key == "G" then 26 elseif key == "V" or key == "C" then 18 elseif key == "F" then 16 else 12
		local targetDist = if key == "Z" then 32 elseif key == "C" then 28 elseif key == "X" then 20 else 12
		local targetPos = hrp.Position + hrp.CFrame.LookVector * targetDist
		local dmg = (baseDmgs[key] or 35) * statMult * hakiMult * (1 + pMods.dmgBonus)
		local landed = false
		for _, enemy in ipairs(findEnemiesInRadius(targetPos, radius)) do
			landed = true
			EnemyAIServer.damageEnemy(enemy, player, dmg, masteryKey, key == "G", if key == "G" then "GIANT HEAVY!" else nil)
			if key == "V" or key == "G" then
				applyKnockback(enemy, targetPos, if key == "G" then 64 else 42)
			end
		end

		if landed then
			addFury(player, sAny, if session.zoanTransformed then 10 else 8)
			if pMods.lifestealPct > 0 then
				hum.Health = math.min(hum.MaxHealth, hum.Health + dmg * pMods.lifestealPct)
			end
		end

		Remotes.getEvent("CombatFeedback"):FireAllClients({
			kind = "PathwaySkill",
			skillKey = key, -- UN-COLLAPSED exact key: Z | X | C | V | F | G
			origin = hrp.Position,
			targetPos = targetPos,
			radius = radius,
			color = col,
		})
		PlayerDataService.syncClient(player)
	end
end)

-- 4. 10-Stat Allocation (9 pts/level) & 2,500 Tarots Refund
Remotes.getEvent("StatAction").OnServerEvent:Connect(function(player: Player, payload: any)
	if typeof(payload) ~= "table" then return end
	local session = PlayerDataService.getSession(player)
	if not session then return end

	if payload.action == "Allocate" and typeof(payload.statKey) == "string" then
		local amt = if typeof(payload.amount) == "number" then payload.amount else 1
		local ok, rem, msg = StatService.allocate(session.profile.stats, session.profile.statPoints, payload.statKey, amt)
		if ok then
			session.profile.statPoints = rem
			session.dirty = true
			PlayerDataService.applyDerivedStats(player, true)
			PlayerDataService.syncClient(player)
		else
			PlayerDataService.notify(player, msg, Color3.fromRGB(255, 128, 128))
		end

	elseif payload.action == "Refund" then
		if session.profile.tarots < StatConfig.REFUND_TAROT_COST then
			PlayerDataService.notify(player, "Need 2,500 Tarots to refund stats!", Color3.fromRGB(255, 128, 128))
			return
		end
		session.profile.tarots -= StatConfig.REFUND_TAROT_COST
		local fresh, pts = StatService.refundAll(session.profile.level, session.profile.stats)
		session.profile.stats = fresh
		session.profile.statPoints = pts + StatConfig.POINTS_PER_LEVEL
		session.dirty = true
		TitleService.unlock(player, session.profile :: any, "t010")
		PlayerDataService.applyDerivedStats(player, false)
		PlayerDataService.notify(player, "Stat Points refunded via 2,500 Tarots!", Color3.fromRGB(206, 147, 216))
		PlayerDataService.syncClient(player)
	end
end)

-- 5. Pathway Gacha (1/30 Equal Odds, Strict 1-Pathway Limit) & Eraser
Remotes.getEvent("PathwayAction").OnServerEvent:Connect(function(player: Player, payload: any)
	if typeof(payload) ~= "table" then return end
	local session = PlayerDataService.getSession(player)
	if not session then return end

	if payload.action == "RollGacha" then
		local useTarots = payload.currency == "Tarots"
		if useTarots then
			if session.profile.tarots < PathwayRegistry.GACHA_TAROT_COST then
				PlayerDataService.notify(player, "Need 150 Tarots for instant Pathway Reroll!", Color3.fromRGB(255, 128, 128))
				return
			end
			session.profile.tarots -= PathwayRegistry.GACHA_TAROT_COST
		else
			local vCost = PathwayRegistry.getGachaVeritCost(session.profile.level)
			if session.profile.verits < vCost then
				PlayerDataService.notify(player, string.format("Need %d V| to roll Pathway Gacha!", vCost), Color3.fromRGB(255, 128, 128))
				return
			end
			session.profile.verits -= vCost
		end
		local rolled = PathwayRegistry.rollGacha()
		local ok, msg = LoadoutExclusivityService.setActivePathway(session.profile :: any, session :: any, rolled.id)
		if ok then
			session.dirty = true
			TitleService.unlock(player, session.profile :: any, "t031")
			PlayerDataService.updateVisuals(player)
			PlayerDataService.notify(player, "ROLLED PATHWAY: " .. rolled.name .. " (Seq 9)!", PathwayRegistry.hexToColor3(rolled.hex[1]))
			PlayerDataService.syncClient(player)
		else
			PlayerDataService.notify(player, msg, Color3.fromRGB(255, 128, 128))
		end

	elseif payload.action == "ErasePathway" then
		local ok, msg = LoadoutExclusivityService.erasePathway(session.profile :: any)
		if ok then
			session.dirty = true
			TitleService.unlock(player, session.profile :: any, "t083")
			PlayerDataService.updateVisuals(player)
			PlayerDataService.syncClient(player)
		end
		PlayerDataService.notify(player, msg, Color3.fromRGB(178, 223, 219))
	end
end)

-- 6. Devil Fruit Gacha, Stock Trader (Verits V|), Physical Consumption & Eraser (Strict 1-Fruit Limit)
Remotes.getEvent("FruitAction").OnServerEvent:Connect(function(player: Player, payload: any)
	if typeof(payload) ~= "table" then return end
	local session = PlayerDataService.getSession(player)
	if not session then return end

	if payload.action == "RollGacha" then
		local cost = DevilFruitRegistry.getGachaVeritCost(session.profile.level)
		if session.profile.verits < cost then
			PlayerDataService.notify(player, string.format("Need %d V| for Devil Fruit Gacha!", cost), Color3.fromRGB(255, 128, 128))
			return
		end
		session.profile.verits -= cost
		local f = DevilFruitRegistry.rollGacha()
		session.profile.fruitStorageBag[f.id] = (session.profile.fruitStorageBag[f.id] or 0) + 1
		session.dirty = true
		if f.rarity == "Mythical" then TitleService.unlock(player, session.profile :: any, "t075") end
		if f.rarity == "Legendary" then TitleService.unlock(player, session.profile :: any, "t076") end
		PlayerDataService.notify(player, string.format("FRUIT GACHA: [%s] %s stored in your Bag!", f.rarity, f.name), f.color)
		PlayerDataService.syncClient(player)

	elseif payload.action == "ConsumePhysical" and typeof(payload.fruitId) == "string" then
		local ok, msg = LoadoutExclusivityService.consumePhysicalFruit(session.profile :: any, session :: any, payload.fruitId)
		if ok then
			session.dirty = true
			TitleService.unlock(player, session.profile :: any, "t073")
			PlayerDataService.updateVisuals(player)
			PlayerDataService.syncClient(player)
		end
		PlayerDataService.notify(player, msg, Color3.fromRGB(192, 102, 255))

	elseif payload.action == "EraseFruit" then
		local ok, msg = LoadoutExclusivityService.eraseDevilFruit(session.profile :: any)
		if ok then
			session.zoanTransformed = false
			session.dirty = true
			TitleService.unlock(player, session.profile :: any, "t082")
			PlayerDataService.updateVisuals(player)
			PlayerDataService.syncClient(player)
		end
		PlayerDataService.notify(player, msg, Color3.fromRGB(236, 239, 241))
	end
end)

-- 7. Sword Sellers & Single 100 V| Tingen Harbor Grapple
Remotes.getEvent("WeaponAction").OnServerEvent:Connect(function(player: Player, payload: any)
	if typeof(payload) ~= "table" or typeof(payload.weaponId) ~= "string" then return end
	local session = PlayerDataService.getSession(player)
	if not session then return end

	if payload.weaponId == TingenHarborGrapple.id then
		if payload.action == "Buy" then
			if session.profile.ownedGrapple then return end
			if session.profile.verits < TingenHarborGrapple.veritPrice then
				PlayerDataService.notify(player, "Need 100 V| for Tingen Harbor Grapple!", Color3.fromRGB(255, 128, 128))
				return
			end
			session.profile.verits -= TingenHarborGrapple.veritPrice
			session.profile.ownedGrapple = true
			session.profile.equippedWeapon = TingenHarborGrapple.id
			session.dirty = true
			PlayerDataService.attachSlot3Model(player)
			PlayerDataService.notify(player, "Purchased & Equipped Tingen Harbor Grapple (100 V|) in Slot [3]!", TingenHarborGrapple.spoolAccentColor)
			PlayerDataService.syncClient(player)
		elseif payload.action == "Equip" and session.profile.ownedGrapple then
			session.profile.equippedWeapon = TingenHarborGrapple.id
			PlayerDataService.attachSlot3Model(player)
			PlayerDataService.syncClient(player)
		end
		return
	end

	local wpn = WeaponsCatalog.WEAPONS[payload.weaponId]
	if not wpn then return end
	if payload.action == "Buy" then
		if session.profile.ownedWeapons[wpn.id] then return end
		if session.profile.verits < wpn.veritPrice then
			PlayerDataService.notify(player, string.format("Need %d V| to buy %s!", wpn.veritPrice, wpn.name), Color3.fromRGB(255, 128, 128))
			return
		end
		session.profile.verits -= wpn.veritPrice
		session.profile.ownedWeapons[wpn.id] = true
		session.profile.equippedWeapon = wpn.id
		session.dirty = true
		PlayerDataService.attachSlot3Model(player)
		PlayerDataService.notify(player, "Purchased & Equipped " .. wpn.name .. "!", Color3.fromRGB(245, 206, 98))
		PlayerDataService.syncClient(player)
	elseif payload.action == "Equip" and session.profile.ownedWeapons[wpn.id] then
		session.profile.equippedWeapon = wpn.id
		PlayerDataService.attachSlot3Model(player)
		PlayerDataService.syncClient(player)
	end
end)

-- 8. Quest Giver (Strict Quest-Only Verits V| & Boss Tarots)
Remotes.getEvent("QuestAction").OnServerEvent:Connect(function(player: Player, payload: any)
	if typeof(payload) ~= "table" then return end
	local session = PlayerDataService.getSession(player)
	if not session then return end

	if payload.action == "Abandon" then
		session.profile.activeQuest = nil
		PlayerDataService.syncClient(player)
	elseif payload.action == "Accept" and typeof(payload.islandIndex) == "number" then
		local isl = Islands.getByIndex(math.floor(payload.islandIndex))
		if not isl or isl.index == 0 then return end
		local isBoss = (payload.kind == "Boss")
		session.profile.activeQuest = {
			islandIndex = isl.index,
			kind = if isBoss then "Boss" else "Mob",
			targetName = if isBoss then (isl.bossName or "Boss") else (isl.name .. " Raider"),
			required = if isBoss then 1 else 5,
			progress = 0,
		}
		PlayerDataService.notify(player, "Quest Accepted: Defeat " .. session.profile.activeQuest.targetName .. "!", Color3.fromRGB(245, 206, 98))
		PlayerDataService.syncClient(player)
	end
end)

-- 9. Harbor Boats (6 Tiers), Persistent Home Anchor & Island Chart Sailing
Remotes.getEvent("HarborAction").OnServerEvent:Connect(function(player: Player, payload: any)
	if typeof(payload) ~= "table" then return end
	local session = PlayerDataService.getSession(player)
	if not session then return end

	if payload.action == "SetHomePoint" and typeof(payload.islandId) == "string" then
		local isl = Islands.getById(payload.islandId)
		if isl then
			session.profile.homeIslandId = isl.id
			session.dirty = true
			PlayerDataService.notify(player, "HOME POINT ANCHORED: " .. isl.name .. " (Saved to DataStore!)", Color3.fromRGB(98, 232, 255))
			PlayerDataService.syncClient(player)
		end

	elseif payload.action == "SpawnBoat" and typeof(payload.islandId) == "string" then
		local boatId = if typeof(payload.boatId) == "string" then payload.boatId else "dinghy"
		local tier = Islands.getBoatTier(boatId)
		if tier.veritPrice > 0 then
			if session.profile.verits < tier.veritPrice then
				PlayerDataService.notify(player, string.format("Need %d V| to launch %s!", tier.veritPrice, tier.name), Color3.fromRGB(255, 128, 128))
				return
			end
			session.profile.verits -= tier.veritPrice
			if tier.id == "cannon_galleon" or tier.id == "sentinel_speedboat" then
				TitleService.unlock(player, session.profile :: any, "t071")
			end
		end
		WorldBuilder.spawnBoat(payload.islandId, tier.id)
		PlayerDataService.notify(player, "Launched " .. tier.name .. " at the dock!", Color3.fromRGB(98, 224, 255))
		PlayerDataService.syncClient(player)

	elseif payload.action == "WarpIsland" and typeof(payload.islandId) == "string" then
		local isl = Islands.getById(payload.islandId)
		if isl and player.Character then
			player.Character:PivotTo(CFrame.new(Islands.getHomeSpawnPosition(isl)))
			PlayerDataService.notify(player, "Arrived at #" .. tostring(isl.index) .. " " .. isl.name .. "!", isl.accentColor)
		end
	end
end)

-- 10. Title Specialist NPC (Safe-Zone Only) & Promo Codes (NO '/' commands!)
Remotes.getEvent("TitleAction").OnServerEvent:Connect(function(player: Player, payload: any)
	local session = PlayerDataService.getSession(player)
	if not session then return end
	local ok, msg = TitleService.handleAction(player, session.profile :: any, payload)
	if ok then
		session.dirty = true
		PlayerDataService.syncClient(player)
	end
	PlayerDataService.notify(player, msg, if ok then Color3.fromRGB(245, 206, 98) else Color3.fromRGB(255, 128, 128))
end)

local PROMO_CODES: { [string]: (Player, PlayerDataService.RuntimeSession) -> string } = {
	FIRSTSEA = function(_p, s) s.profile.verits += 5000 return "+5,000 Verits (V|)!" end,
	VERITBOOST = function(_p, s) s.profile.verits += 15000 return "+15,000 Verits (V|)!" end,
	TAROTS500 = function(_p, s) s.profile.tarots += 500 return "+500 Tarots!" end,
	STATRESET = function(_p, s)
		local fresh, pts = StatService.refundAll(s.profile.level, s.profile.stats)
		s.profile.stats = fresh
		s.profile.statPoints = pts + StatConfig.POINTS_PER_LEVEL
		return "Free Stat Reset applied!"
	end,
	AURA2X = function(_p, s) s.profile.aura += 25000 return "+25,000 Aura!" end,
}

Remotes.getEvent("PromoCodeAction").OnServerEvent:Connect(function(player: Player, payload: any)
	if typeof(payload) ~= "table" or typeof(payload.code) ~= "string" then return end
	local session = PlayerDataService.getSession(player)
	if not session then return end
	local code = string.upper(string.gsub(payload.code, "%s+", ""))
	if session.profile.redeemedCodes[code] then
		PlayerDataService.notify(player, "Promo Code already redeemed!", Color3.fromRGB(255, 148, 92))
		return
	end
	local handler = PROMO_CODES[code]
	if not handler then
		PlayerDataService.notify(player, "Invalid Promo Code.", Color3.fromRGB(255, 118, 118))
		return
	end
	session.profile.redeemedCodes[code] = true
	local rewardText = handler(player, session)
	session.dirty = true
	TitleService.unlock(player, session.profile :: any, "t072")
	PlayerDataService.applyDerivedStats(player, true)
	PlayerDataService.notify(player, "CODE REDEEMED (" .. code .. "): " .. rewardText, Color3.fromRGB(102, 238, 162))
	PlayerDataService.syncClient(player)
end)

-- 10b. Blox Fruits & King Legacy Feature Actions (Passives #20, Lineages #21, Aura Colors #22, Daily #49, Conqueror #31, FlashStep #6)
local conquerorCooldowns: { [Player]: number } = {}
local flashStepCooldowns: { [Player]: number } = {}

Remotes.getEvent("FeatureAction").OnServerEvent:Connect(function(player: Player, payload: any)
	if typeof(payload) ~= "table" then return end
	local session = PlayerDataService.getSession(player)
	if not session then return end
	local p = session.profile :: any
	local action = payload.action
	local now = os.clock()

	if action == "ConquerorBurst" then
		-- #31 Conqueror's Aura Shockwave (H) — gated at Level 50+ or unlocked
		if session.profile.level < CombatConfig.CONQUEROR_UNLOCK_LEVEL and p.conquerorUnlocked ~= true then
			PlayerDataService.notify(player, string.format("Conqueror's Aura unlocks at Lv.%d!", CombatConfig.CONQUEROR_UNLOCK_LEVEL), Color3.fromRGB(255, 168, 92))
			return
		end
		if now < (conquerorCooldowns[player] or 0) then
			PlayerDataService.notify(player, string.format("Conqueror's Aura recharging (%.1fs)", (conquerorCooldowns[player] or 0) - now), Color3.fromRGB(255, 168, 92))
			return
		end
		if session.energy < CombatConfig.CONQUEROR_ENERGY_COST then return end
		session.energy -= CombatConfig.CONQUEROR_ENERGY_COST
		conquerorCooldowns[player] = now + CombatConfig.CONQUEROR_COOLDOWN_SEC
		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if hrp then
			Remotes.getEvent("CombatFeedback"):FireAllClients({
				kind = "ImpactBurst",
				position = hrp.Position,
				radius = 55,
				color = Color3.fromRGB(186, 48, 255),
			})
			local stunned = 0
			for _, enemy in ipairs(findEnemiesInRadius(hrp.Position, CombatConfig.CONQUEROR_RADIUS)) do
				enemy.staggeredUntil = now + CombatConfig.CONQUEROR_STAGGER_SEC
				EnemyAIServer.damageEnemy(enemy, player, 28 + session.profile.level * 1.4, "melee:combat", true, "CONQUEROR!")
				stunned += 1
			end
			PlayerDataService.notify(player, string.format("CONQUEROR'S AURA BURST! (%d foes overwhelmed)", stunned), Color3.fromRGB(212, 132, 255))
		end
		PlayerDataService.syncClient(player)

	elseif action == "FlashStep" and typeof(payload.targetPos) == "Vector3" then
		-- #6 Flash-Step (Soru / T) with raycast wall-clamp & ocean check
		if now < (flashStepCooldowns[player] or 0) then return end
		if session.energy < CombatConfig.FLASH_STEP_ENERGY_COST then return end
		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not hrp then return end
		local delta = payload.targetPos - hrp.Position
		local maxDist = CombatConfig.FLASH_STEP_MAX_RANGE
		if delta.Magnitude > maxDist then
			delta = delta.Unit * maxDist
		end
		local rayParams = RaycastParams.new()
		rayParams.FilterType = Enum.RaycastFilterType.Exclude
		rayParams.FilterDescendantsInstances = { char }
		local hit = Workspace:Raycast(hrp.Position, delta, rayParams)
		local dest = if hit then (hit.Position - delta.Unit * 3.0) else (hrp.Position + delta)
		if dest.Y < Islands.OCEAN_Y + 3.0 then
			dest = Vector3.new(dest.X, Islands.OCEAN_Y + 3.0, dest.Z)
		end

		session.energy -= CombatConfig.FLASH_STEP_ENERGY_COST
		flashStepCooldowns[player] = now + CombatConfig.FLASH_STEP_COOLDOWN_SEC
		Remotes.getEvent("CombatFeedback"):FireAllClients({ kind = "DodgeFlash", position = hrp.Position })
		char:PivotTo(CFrame.new(dest, dest + hrp.CFrame.LookVector))
		Remotes.getEvent("CombatFeedback"):FireAllClients({ kind = "DodgeFlash", position = dest })
		PlayerDataService.syncClient(player)

	elseif action == "ToggleZoanForm" then
		local fid = session.profile.activeDevilFruitId
		local f = if fid then DevilFruitRegistry.get(fid) else nil
		local char = player.Character
		if not f or f.family ~= "Zoan" or not char then
			PlayerDataService.notify(player, "Equip a Zoan Devil Fruit to transform!", Color3.fromRGB(255, 168, 92))
			return
		end
		local sAny = session :: any
		local curForm: string = sAny.zoanForm or (if session.zoanTransformed then "Hybrid" else "Base")
		local targetForm: string = if typeof(payload.form) == "string" and (payload.form == "Base" or payload.form == "Hybrid" or payload.form == "FullBeast")
			then payload.form
			elseif curForm == "Base" then "Hybrid"
			elseif curForm == "Hybrid" then "FullBeast"
			else "Base"
		local minFury = if targetForm == "FullBeast" then 50 elseif targetForm == "Hybrid" then 25 else 0
		if getFury(sAny) < minFury then
			PlayerDataService.notify(player, string.format("Need %d Fury for %s Form! (Current: %d)", minFury, targetForm, math.floor(getFury(sAny))), Color3.fromRGB(255, 178, 86))
			return
		end
		sAny.zoanForm = targetForm
		session.zoanTransformed = (targetForm ~= "Base")
		ZoanRigBuilder.applyTransformation(char, f.id, targetForm :: any)
		PlayerDataService.notify(player, string.format("%s FORM: %s", string.upper(f.name), targetForm), f.accentColor)
		PlayerDataService.syncClient(player)

	elseif action == "SaveSettings" then
		if typeof(payload.mobileUiScale) == "number" then
			p.mobileUiScale = math.clamp(payload.mobileUiScale, 0.75, 1.25)
		end
		if typeof(payload.fastMode) == "boolean" then
			p.fastMode = payload.fastMode
		end
		session.dirty = true
		PlayerDataService.syncClient(player)

	elseif action == "RollPassive" then
		-- #20 Rollable Combat Passive (100 Tarots)
		if session.profile.tarots < 100 then
			PlayerDataService.notify(player, "Need 100 Tarots to roll a Combat Passive!", Color3.fromRGB(255, 132, 132))
			return
		end
		session.profile.tarots -= 100
		local pickId = AccessoriesAndPassives.PASSIVE_ORDER[math.random(1, #AccessoriesAndPassives.PASSIVE_ORDER)]
		p.activePassiveId = pickId
		local def = AccessoriesAndPassives.getPassive(pickId)
		session.dirty = true
		syncSwimBonusAttr(player, session)
		PlayerDataService.notify(player, "ROLLED PASSIVE: " .. (if def then def.name else pickId) .. "!", if def then def.color else Color3.new(1, 1, 1))
		PlayerDataService.syncClient(player)

	elseif action == "RollLineage" then
		-- #21 Rollable Lineage / Race (100 Tarots)
		if session.profile.tarots < 100 then
			PlayerDataService.notify(player, "Need 100 Tarots to reroll Lineage!", Color3.fromRGB(255, 132, 132))
			return
		end
		session.profile.tarots -= 100
		local pickId = AccessoriesAndPassives.LINEAGE_ORDER[math.random(1, #AccessoriesAndPassives.LINEAGE_ORDER)]
		p.lineageId = pickId
		p.lineageTier = math.max(1, p.lineageTier or 1)
		local def = AccessoriesAndPassives.getLineage(pickId)
		session.dirty = true
		syncSwimBonusAttr(player, session)
		PlayerDataService.applyDerivedStats(player, false)
		PlayerDataService.notify(player, "LINEAGE AWAKENED: " .. def.name .. " (V" .. tostring(p.lineageTier) .. ")!", def.color)
		PlayerDataService.syncClient(player)

	elseif action == "BuyAuraColor" and typeof(payload.colorId) == "string" then
		-- #22 Custom Busoshoku Aura Color
		local def = AccessoriesAndPassives.AURA_COLORS[payload.colorId]
		if not def then return end
		p.ownedAuraColors = p.ownedAuraColors or { obsidian = true }
		if not p.ownedAuraColors[def.id] then
			if session.profile.tarots < def.tarotCost then
				PlayerDataService.notify(player, string.format("Need %d Tarots for %s Aura!", def.tarotCost, def.name), Color3.fromRGB(255, 132, 132))
				return
			end
			session.profile.tarots -= def.tarotCost
			p.ownedAuraColors[def.id] = true
		end
		p.activeAuraColorId = def.id
		session.dirty = true
		PlayerDataService.updateVisuals(player)
		PlayerDataService.notify(player, "AURA COLOR EQUIPPED: " .. def.name, def.color)
		PlayerDataService.syncClient(player)

	elseif action == "ClaimDaily" then
		-- #49 7-Day Daily Login Reward
		local today = math.floor(os.time() / 86400)
		if p.lastDailyClaimDay == today then
			PlayerDataService.notify(player, "Daily Reward already claimed today! Come back tomorrow.", Color3.fromRGB(255, 186, 92))
			return
		end
		p.dailyStreak = ((p.dailyStreak or 0) % 7) + 1
		p.lastDailyClaimDay = today
		local rew = AccessoriesAndPassives.DAILY_REWARDS[p.dailyStreak]
		session.profile.verits += rew.verits
		session.profile.tarots += rew.tarots
		session.dirty = true
		PlayerDataService.notify(player, "DAILY REWARD CLAIMED: " .. rew.label, Color3.fromRGB(102, 238, 162))
		PlayerDataService.syncClient(player)
	end
end)

-- 11. Single Merged Blue Energy Regen + Fury Drain + Sprint Drain + Auto-Save Loop
task.spawn(function()
	local saveTimer = 0
	local syncTimer = 0
	while true do
		local dt = 0.25
		task.wait(dt)
		saveTimer += dt
		syncTimer += dt
		local allowSync = (syncTimer >= 0.5)
		if allowSync then
			syncTimer = 0
		end

		for _, player in ipairs(Players:GetPlayers()) do
			local session = PlayerDataService.getSession(player)
			if session then
				local sAny = session :: any
				local changed = false
				local char = player.Character
				local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
				local isMoving = hrp ~= nil and Vector3.new(hrp.AssemblyLinearVelocity.X, 0, hrp.AssemblyLinearVelocity.Z).Magnitude > 2.5

				if session.sprinting and isMoving then
					session.energy = math.max(0, session.energy - CombatConfig.SPRINT_STAMINA_DRAIN_PER_SEC * dt)
					changed = true
					if session.energy <= 0 then
						session.sprinting = false
						PlayerDataService.applyDerivedStats(player, false)
						PlayerDataService.syncClient(player)
					end
				elseif session.energy < session.maxEnergy then
					session.energy = math.min(session.maxEnergy, session.energy + CombatConfig.STAMINA_REGEN_PER_SEC * dt)
					changed = true
				end

				-- FuryMeter drain/regen via lightweight attribute (no full StateSync!)
				local fid = session.profile.activeDevilFruitId
				local f = if fid then DevilFruitRegistry.get(fid) else nil
				if f and f.family == "Zoan" then
					if session.zoanTransformed then
						local form = sAny.zoanForm or "Hybrid"
						local drain = if form == "FullBeast" then 3.5 else 1.5
						addFury(player, sAny, -drain * dt)
						if getFury(sAny) <= 0 then
							sAny.zoanForm = "Base"
							session.zoanTransformed = false
							if char then
								ZoanRigBuilder.clearTransformation(char)
							end
							PlayerDataService.notify(player, "Fury depleted — reverted to Base form.", Color3.fromRGB(255, 198, 128))
						end
					elseif (f.rarity == "Legendary" or f.rarity == "Mythical") and getFury(sAny) < 100 then
						addFury(player, sAny, 1.5 * dt)
					end
				end

				if changed and allowSync then
					PlayerDataService.syncClient(player)
				end
			end
		end

		if saveTimer >= 60 then
			saveTimer = 0
			for _, p in ipairs(Players:GetPlayers()) do
				local s = PlayerDataService.getSession(p)
				if s and s.dirty then PlayerDataService.savePlayer(p) end
			end
		end
	end
end)
