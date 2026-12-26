--!strict
-- Unified First Sea Server Bootstrap:
--   * 21 Organic Islands + 6 Vaulted Phenomena + 40m Day/20-Day Clock
--   * 3/Day Wild Devil Fruit Trees + 112 Fruits + 30 Verbatim Pathways
--   * 10 Stats (9 pts/lv), Strict 1-Fruit/1-Pathway, 4-Slot Hotbar, 100 V| Tingen Grapple
--   * Quest-Only Verits (V|), Boss Tarots, Promo Codes (NO normal-player '/' commands!), 105 Titles

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CombatConfig = require(Shared:WaitForChild("CombatConfig"))
local CombatStyleRegistry = require(Shared:WaitForChild("CombatStyleRegistry"))
local Islands = require(Shared:WaitForChild("Islands"))
local MasteryConfig = require(Shared:WaitForChild("MasteryConfig"))
local StatConfig = require(Shared:WaitForChild("StatConfig"))
local AccessoriesAndPassives = require(Shared:WaitForChild("AccessoriesAndPassives"))
local BossAccessoryRegistry = require(Shared:WaitForChild("BossAccessoryRegistry"))
local EquipmentStatAggregator = require(Shared:WaitForChild("EquipmentStatAggregator"))
local ItemEffectCatalog = require(Shared:WaitForChild("ItemEffectCatalog"))
local WeaponsCatalog = require(Shared:WaitForChild("WeaponsCatalog"))
local TingenHarborGrapple = require(Shared:WaitForChild("TingenHarborGrapple"))
local Fruits = Shared:WaitForChild("Fruits")
local DevilFruitTypes = require(Fruits:WaitForChild("DevilFruitTypes"))
local DevilFruitRegistry = require(Fruits:WaitForChild("DevilFruitRegistry"))
local PathwaysFolder = Shared:WaitForChild("Pathways")
local PathwayRegistry = require(PathwaysFolder:WaitForChild("PathwayRegistry"))
local PathwaySanctumConfig = require(Shared:WaitForChild("PathwaySanctumConfig"))
local PotionRegistry = require(Shared:WaitForChild("PotionRegistry"))
local RaceRegistry = require(Shared:WaitForChild("RaceRegistry"))
local SealedArtifactRegistry = require(Shared:WaitForChild("SealedArtifactRegistry"))
local CooldownConfig = require(Shared:WaitForChild("CooldownConfig"))
local CooldownCalculator = require(Shared:WaitForChild("CooldownCalculator"))
local GamepadComfortConfig = require(Shared:WaitForChild("GamepadComfortConfig"))
local DevArsenalConfig = require(Shared:WaitForChild("DevArsenalConfig"))
local ProfileSchema_v2 = require(Shared:WaitForChild("ProfileSchema_v2"))
local QuestGiverAtlas = require(Shared:WaitForChild("QuestGiverAtlas"))
local Remotes = require(Shared:WaitForChild("Remotes"))

local AdminRBACService = require(script.Parent:WaitForChild("AdminRBACService"))
local AbilityCooldownService = require(script.Parent:WaitForChild("AbilityCooldownService"))
local WorldBuilder = require(script.Parent:WaitForChild("WorldBuilder"))
local PlayerDataService = require(script.Parent:WaitForChild("PlayerDataService"))
local PresenceSuppressionService = require(script.Parent:WaitForChild("PresenceSuppressionService"))
local EnemyAIServer = require(script.Parent:WaitForChild("EnemyAIServer"))
local DeveloperArsenalService = require(script.Parent:WaitForChild("DeveloperArsenalService"))
local PathwayDivinerService = require(script.Parent:WaitForChild("PathwayDivinerService"))
local PhenomenaClockService = require(script.Parent:WaitForChild("PhenomenaClockService"))
local PotionAlchemyService = require(script.Parent:WaitForChild("PotionAlchemyService"))
local PotionDropResolver = require(script.Parent:WaitForChild("PotionDropResolver"))
local QuestService = require(script.Parent:WaitForChild("QuestService"))
local WildFruitTreeService = require(script.Parent:WaitForChild("WildFruitTreeService"))
local LoadoutExclusivityService = require(script.Parent:WaitForChild("LoadoutExclusivityService"))
local StatService = require(script.Parent:WaitForChild("StatService"))
local TitleService = require(script.Parent:WaitForChild("TitleService"))
local TelemetryService = require(script.Parent:WaitForChild("TelemetryService"))

-- 1. Boot Remotes, World, Quest Atlas, Clock, Wild Fruit Trees & Humanoid Enemies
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

safeBoot("AbilityCooldownService.init", AbilityCooldownService.init)
safeBoot("WorldBuilder.build", WorldBuilder.build)
safeBoot("QuestService.init", QuestService.init)
safeBoot("EnemyAIServer.start", EnemyAIServer.start)

-- Register RBAC-only QA/LeadDev testing hooks (zero '/' chat commands for normal players)
AdminRBACService.registerDebugHooks({
	questSet = function(target: Player, questId: string)
		return QuestService.acceptQuestById(target, questId, true)
	end,
	questComplete = function(target: Player)
		QuestService.completeActiveQuest(target)
	end,
	grantPotion = function(target: Player, pathwayId: string, seq: number)
		local potKey = PotionRegistry.getPotionKey(pathwayId, seq)
		PlayerDataService.addElixir(target, potKey, 1)
		PlayerDataService.syncClient(target)
		return true, "Granted potion " .. potKey
	end,
	grantReagents = function(target: Player, family: string, grade: number, count: number)
		local rid = PotionRegistry.getCharReagentId(family, math.clamp(grade, 1, 8))
		PlayerDataService.addReagent(target, rid, math.max(1, count))
		PlayerDataService.syncClient(target)
		return true, string.format("Granted %dx %s", math.max(1, count), rid)
	end,
	simulateBossDrop = function(target: Player, islandIndex: number)
		PotionDropResolver.resolveHumanoidKillDrops(target, islandIndex, true, 1.0, 4)
		return true, "Simulated Boss drop for island #" .. tostring(islandIndex)
	end,
	equipShinmei = function(actor: Player, target: Player)
		return DeveloperArsenalService.equipShinmei(actor, target)
	end,
	equipDevPathway = function(actor: Player, target: Player)
		return DeveloperArsenalService.equipDevPathway(actor, target)
	end,
	setSequence = function(actor: Player, target: Player, seq: number)
		return DeveloperArsenalService.setSequence(actor, target, seq)
	end,
	releaseStun = function(actor: Player, target: Player)
		return DeveloperArsenalService.releaseDeveloperTrueStun(actor, target)
	end,
	setDevFlags = function(actor: Player, flags: { [string]: any })
		return DeveloperArsenalService.setDevFlags(actor, flags)
	end,
	setDevCooldownSim = function(actor: Player, enabled: boolean)
		return DeveloperArsenalService.setDevCooldownSim(actor, enabled)
	end,
	getDevStatus = function(actor: Player)
		return DeveloperArsenalService.getDevStatus(actor)
	end,
})

local prevActivePhenomId: string? = nil
safeBoot("PhenomenaClockService.start", function()
	PhenomenaClockService.start(function(snap)
		if prevActivePhenomId and prevActivePhenomId ~= snap.activePhenomenonId then
			for _, ph in ipairs(Islands.PHENOMENA) do
				if ph.id == prevActivePhenomId then
					QuestService.onPhenomenonDespawn(ph.index)
					break
				end
			end
		end
		prevActivePhenomId = snap.activePhenomenonId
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
local SeaRouterService = tryRequireService("SeaRouterService")
local LagCompService = tryRequireService("LagCompService")
local SocialCodexService = tryRequireService("SocialCodexService")

safeBoot("AllyService.init", function()
	if AllyService and type(AllyService.init) == "function" then
		AllyService.init()
	end
end)
safeBoot("BoatService.init", function()
	if BoatService and type(BoatService.init) == "function" then
		BoatService.init(PlayerDataService.getSession)
	end
end)
safeBoot("SeaRouterService.init", function()
	if SeaRouterService and type(SeaRouterService.init) == "function" then
		SeaRouterService.init()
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
safeBoot("AdminRBACService.init", function()
	if AdminRBACService and type(AdminRBACService.init) == "function" then
		AdminRBACService.init(PlayerDataService)
	end
end)
safeBoot("LagCompService.init", function()
	if LagCompService and type(LagCompService.init) == "function" then
		LagCompService.init()
	end
end)
safeBoot("SocialCodexService.init", function()
	if SocialCodexService and type(SocialCodexService.init) == "function" then
		SocialCodexService.init()
	end
end)

-- 2. Player Lifecycle & ClientReady Handshake
local onboardingFunnelLogged: { [Player]: boolean } = {}
Remotes.getEvent("ClientReady").OnServerEvent:Connect(function(player: Player)
	if not PlayerDataService.getSession(player) then
		PlayerDataService.loadPlayer(player)
	end
	PlayerDataService.syncClient(player)
	if SocialCodexService and type(SocialCodexService.syncPlayer) == "function" then
		SocialCodexService.syncPlayer(player)
	end
	Remotes.getEvent("ClockSync"):FireClient(player, PhenomenaClockService.getSnapshot())
	if AdminRBACService and type(AdminRBACService.getLiveOpsFlags) == "function" then
		Remotes.getEvent("LiveOpsSync"):FireClient(player, AdminRBACService.getLiveOpsFlags())
	end
	AbilityCooldownService.sendSnapshot(player)
	if AdminRBACService.isAuthorizedDeveloper(player) then
		local devSnap = DeveloperArsenalService.getDevStatus(player)
		if devSnap then
			Remotes.getEvent("DevArsenalSync"):FireClient(player, devSnap)
		end
	end
	if not onboardingFunnelLogged[player] then
		onboardingFunnelLogged[player] = true
		TelemetryService.logFunnelStep(player, "FirstSeaOnboarding", 1, "JoinedFirstSea")
	end
end)

Remotes.getEvent("BootAction").OnServerEvent:Connect(function(player: Player, payload: any)
	if typeof(payload) ~= "table" or payload.action ~= "EnterWorld" then
		return
	end
	if not PlayerDataService.getSession(player) then
		PlayerDataService.loadPlayer(player)
	end
	local session = PlayerDataService.getSession(player)
	if not session then
		return
	end

	if typeof(payload.fastMode) == "boolean" then
		session.profile.fastMode = payload.fastMode
		session.dirty = true
	end

	local savedSea = math.floor(tonumber(session.profile.currentSeaId) or 1)
	local bootEv = Remotes.getEvent("BootAction")
	if savedSea == 2 or savedSea == 3 then
		local didTp, statusText, isFallback = SeaRouterService.routeToSavedSea(player, savedSea)
		if didTp then
			session.bootEntered = true
			bootEv:FireClient(player, {
				action = "RoutingSea",
				seaId = savedSea,
				statusText = statusText,
			})
			return
		end
		if isFallback then
			local isl = PlayerDataService.teleportToIsland(player, session.profile.lastIslandId)
			local islId = if isl then isl.id else "tingen_docks"
			local islName = if isl then isl.name else "Tethered Docks of Tingen"
			session.bootEntered = true
			bootEv:FireClient(player, {
				action = "Entered",
				seaId = 1,
				islandId = islId,
				islandName = islName,
				studioFallbackSeaId = savedSea,
				statusText = statusText,
			})
			PlayerDataService.notify(player, statusText, Color3.fromRGB(214, 186, 98))
			PlayerDataService.syncClient(player)
			return
		end
	end

	local isl = PlayerDataService.teleportToIsland(player, session.profile.lastIslandId)
	local islId = if isl then isl.id else "tingen_docks"
	local islName = if isl then isl.name else "Tethered Docks of Tingen"
	session.bootEntered = true
	bootEv:FireClient(player, {
		action = "Entered",
		seaId = 1,
		islandId = islId,
		islandName = islName,
	})
	PlayerDataService.syncClient(player)
end)

Players.PlayerAdded:Connect(function(p)
	task.spawn(PlayerDataService.loadPlayer, p)
end)
for _, p in ipairs(Players:GetPlayers()) do
	task.spawn(PlayerDataService.loadPlayer, p)
end
Players.PlayerRemoving:Connect(function(p)
	onboardingFunnelLogged[p] = nil
	PlayerDataService.unloadPlayer(p)
end)
game:BindToClose(PlayerDataService.saveAll)

-- 2b. Idempotent MarketplaceService.ProcessReceipt Handler for Permanent Robux Fruits
-- Map live Roblox Developer Product IDs here (or attach devProductId on a DevilFruitDef).
local PERM_FRUIT_PRODUCT_IDS: { [number]: string } = {}
for _, fruitDef in ipairs(DevilFruitRegistry.ALL or {}) do
	local prodId = (fruitDef :: any).devProductId
	if typeof(prodId) == "number" and prodId > 0 then
		PERM_FRUIT_PRODUCT_IDS[prodId] = fruitDef.id
	end
end

MarketplaceService.ProcessReceipt = function(receiptInfo: any): Enum.ProductPurchaseDecision
	local player = Players:GetPlayerByUserId(receiptInfo.PlayerId)
	if not player then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local session = PlayerDataService.getSession(player)
	if not session or session.loadFailed then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	local receiptId = tostring(receiptInfo.PurchaseId)
	local p = session.profile
	p.processedReceipts = p.processedReceipts or {}
	if p.processedReceipts[receiptId] == true then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end

	local fruitId = PERM_FRUIT_PRODUCT_IDS[receiptInfo.ProductId]
	if not fruitId then
		warn("[Taros] ProcessReceipt: unknown ProductId", receiptInfo.ProductId, "for", player.Name)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	local alreadyOwned = (session.profile.ownedPermFruits[fruitId] == true)
	session.profile.ownedPermFruits[fruitId] = true
	p.processedReceipts[receiptId] = true
	session.dirty = true

	-- Persist atomically before returning PurchaseGranted
	PlayerDataService.savePlayer(player, false)
	if session.dirty then
		-- Save failed or DataStore unavailable; roll back in-memory state so retry grants cleanly
		p.processedReceipts[receiptId] = nil
		if not alreadyOwned then
			session.profile.ownedPermFruits[fruitId] = nil
		end
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	TelemetryService.logCustom(player, "PermFruitPurchase_" .. fruitId, 1)
	local fDef = DevilFruitRegistry.get(fruitId)
	local fName = if fDef then fDef.name else fruitId
	PlayerDataService.notify(player, "PERMANENT FRUIT UNLOCKED: " .. fName .. "!", if fDef then fDef.color else Color3.fromRGB(255, 212, 72))
	PlayerDataService.syncClient(player)
	return Enum.ProductPurchaseDecision.PurchaseGranted
end

-- 3. Combat Action Handler (4-Slot Hotbar, M1, R-Parry, HoldBlock, Q-Dash, Shift-Sprint, J/K Haki, Z-G Skills)
local Workspace = game:GetService("Workspace")
local warpCooldowns: { [Player]: number } = {}
local NPC_PROXIMITY_RADIUS = 60

local function isNearPosition(player: Player, targetPos: Vector3, maxRadius: number): boolean
	local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp then return false end
	return (hrp.Position - targetPos).Magnitude <= maxRadius
end

local function isNearIslandArea(player: Player, islandIndex: number): boolean
	local isl = Islands.getByIndex(islandIndex)
	if not isl then return false end
	return isNearPosition(player, isl.center, isl.radius + 50)
end

local function isNearQuestNpc(player: Player, isl: Islands.IslandDef): boolean
	if isNearPosition(player, Islands.getHomeSpawnPosition(isl), NPC_PROXIMITY_RADIUS) then
		return true
	end
	local world = Workspace:FindFirstChild("TarosWorld")
	if world then
		local qName = string.format("Quest Giver (#%d)", isl.index)
		local npc = world:FindFirstChild(qName, true)
		if npc and npc:IsA("Model") and npc.PrimaryPart then
			return isNearPosition(player, npc.PrimaryPart.Position, NPC_PROXIMITY_RADIUS)
		end
	end
	return false
end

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

local function isPositionInSafeZone(pos: Vector3): boolean
	for _, isl in ipairs(Islands.LIST) do
		if isl.isSafeZone then
			local dx = pos.X - isl.center.X
			local dz = pos.Z - isl.center.Z
			local r = isl.radius + 35
			if (dx * dx + dz * dz) <= (r * r) then
				return true
			end
		end
	end
	local activePh = Workspace:FindFirstChild("ActivePhenomena")
	if activePh then
		for _, ph in ipairs(Islands.PHENOMENA) do
			if ph.isSafeZone and activePh:FindFirstChild("Phenomenon_" .. ph.id) then
				local dx = pos.X - ph.center.X
				local dz = pos.Z - ph.center.Z
				local r = ph.radius + 35
				if (dx * dx + dz * dz) <= (r * r) then
					return true
				end
			end
		end
	end
	return false
end

local function isPlayerInSafeZone(target: Player): boolean
	local char = target.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp then
		return false
	end
	return isPositionInSafeZone(hrp.Position)
end

local function canPvpDamage(attacker: Player, target: Player): boolean
	if attacker == target then
		return false
	end
	if isPlayerInSafeZone(attacker) or isPlayerInSafeZone(target) then
		return false
	end
	if SocialCodexService and type(SocialCodexService.hasMercyShield) == "function" then
		if SocialCodexService.hasMercyShield(target) then
			return false
		end
		if SocialCodexService.hasMercyShield(attacker) and type(SocialCodexService.clearMercyShield) == "function" then
			SocialCodexService.clearMercyShield(attacker, "PvP Mercy Shield broken because you attacked another player!")
		end
	end
	if AllyService and type(AllyService.canDamage) == "function" then
		local ok, allowed = pcall(AllyService.canDamage, attacker, target)
		if ok then
			return allowed == true
		end
	end
	return true
end

local function findPvpTargetsInRadius(attacker: Player, origin: Vector3, radius: number): { Player }
	local targets: { Player } = {}
	if isPlayerInSafeZone(attacker) or isPositionInSafeZone(origin) then
		return targets
	end
	for _, other in ipairs(Players:GetPlayers()) do
		if other ~= attacker and other.Parent == Players then
			local oChar = other.Character
			local oHum = oChar and oChar:FindFirstChildOfClass("Humanoid")
			local oHrp = oChar and oChar:FindFirstChild("HumanoidRootPart") :: BasePart?
			if oHum and oHum.Health > 0 and oHrp then
				local inRange = if LagCompService and type(LagCompService.validateHitSphere) == "function"
					then LagCompService.validateHitSphere(attacker, other, origin, radius)
					else ((oHrp.Position - origin).Magnitude <= radius)
				if inRange and canPvpDamage(attacker, other) then
					table.insert(targets, other)
				end
			end
		end
	end
	return targets
end

local function setPlayerFlying(player: Player, session: any, flying: boolean, speed: number?)
	local sAny = session :: any
	sAny.isFlying = flying
	local baseSpeed = if flying then math.max(0, speed or 0) else 0
	player:SetAttribute("IsFlying", flying)
	player:SetAttribute("BaseFlightSpeed", baseSpeed)
end

local function getCurrentFruitStockIds(): { string }
	local allIds: { string } = {}
	for _, fDef in ipairs(DevilFruitRegistry.PLAYABLE or {}) do
		table.insert(allIds, fDef.id)
	end
	local stockIds = AccessoriesAndPassives.getRotatingFruitStock(Workspace:GetServerTimeNow(), allIds)
	return stockIds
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

-- Applies PvP damage with 0.38x damping, full defensive grammar, Safe-Zone/Ally gates, and 15s combat tags.
local function applyPvpDamage(
	attacker: Player,
	target: Player,
	rawDamage: number,
	_masteryKey: string,
	isCrit: boolean,
	isGuardBreak: boolean,
	label: string?,
	auraRatioCheck: boolean?,
	isPowerBomb: boolean?
): boolean
	if not canPvpDamage(attacker, target) then
		return false
	end
	local aSession = PlayerDataService.getSession(attacker)
	local tSession = PlayerDataService.getSession(target)
	local aChar = attacker.Character
	local tChar = target.Character
	local aHum = aChar and aChar:FindFirstChildOfClass("Humanoid")
	local tHum = tChar and tChar:FindFirstChildOfClass("Humanoid")
	local tHrp = tChar and tChar:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not aSession or not tSession or not tHum or tHum.Health <= 0 or not tHrp then
		return false
	end

	local now = os.clock()
	local tAny = tSession :: any
	local tLowHp = (tHum.Health / math.max(1, tHum.MaxHealth)) <= 0.45
	local aAgg = EquipmentStatAggregator.recalculate(aSession.profile, nil)
	local tAgg = EquipmentStatAggregator.recalculate(tSession.profile, { lowHp = tLowHp })
	local tMaxDodges = CombatConfig.INSTINCT_MAX_DODGES + tAgg.bonusInstinctDodges
	local pvpDmg = math.max(1, math.floor(rawDamage * 0.38 * math.max(0.5, 1.0 + aAgg.pvpDmgDelta) + 0.5))

	-- 1. CounterShield (slip / barrier / calm X): absorbs & reflects 55% + staggers attacker
	if now < (tAny.counterShieldUntil or 0) then
		tAny.counterShieldUntil = 0
		local reflectDmg = math.max(1, math.floor(pvpDmg * 0.55 + 0.5))
		if aHum and aHum.Health > 0 then
			aHum:TakeDamage(reflectDmg)
		end
		aSession.stunUntil = math.max(aSession.stunUntil or 0, now + 0.9)
		EnemyAIServer.fireCombatFeedbackNearby(tHrp.Position, CombatConfig.SPATIAL_VFX_RADIUS, {
			kind = "ParryFlash",
			position = tHrp.Position,
		}, { attacker, target })
		PlayerDataService.notify(target, "COUNTER SHIELD REFLECT!", Color3.fromRGB(112, 232, 255))
		PlayerDataService.notify(attacker, "Attack reflected by Counter Shield!", Color3.fromRGB(255, 132, 132))
		return false
	end

	local activeFruitId = tSession.profile.activeDevilFruitId
	local activeFruit = if activeFruitId then DevilFruitRegistry.get(activeFruitId) else nil
	local inKenTrick = typeof(tAny.instinctToggledOnAt) == "number" and (now - tAny.instinctToggledOnAt) <= CombatConfig.KEN_TRICK_GRACE_SEC
	local inParryWhiff = now < (tAny.parryWhiffUntil or 0)

	-- 2. Logia Elemental Reflex Bar (pierced by Busoshoku Haki or higher-level attacker)
	if activeFruit and activeFruit.family == "Logia" and not aSession.busoActive and tSession.profile.level >= aSession.profile.level and (tAny.logiaBar or 0) >= 1 and now >= (tSession.stunUntil or 0) then
		tAny.logiaBar = math.max(0, (tAny.logiaBar or 1) - 1)
		tAny.logiaLastChipTime = now
		EnemyAIServer.fireCombatFeedbackNearby(tHrp.Position, CombatConfig.SPATIAL_VFX_RADIUS, { kind = "DodgeFlash", position = tHrp.Position }, { attacker, target })
		PlayerDataService.notify(target, string.format("ELEMENTAL REFLEX! (%d left)", tAny.logiaBar), activeFruit.color)
		return false
	end

	-- 3. Dodge i-Frames (Q)
	if now < (tSession.iframeUntil or 0) then
		EnemyAIServer.fireCombatFeedbackNearby(tHrp.Position, CombatConfig.SPATIAL_VFX_RADIUS, { kind = "DodgeFlash", position = tHrp.Position }, { attacker, target })
		return false
	end

	-- 4. Observation Haki Instinct (K)
	if tSession.instinctActive and (tSession.instinctDodges > 0 or inKenTrick) then
		if isGuardBreak then
			tSession.instinctActive = false
			tSession.instinctDodges = 0
			tAny.instinctLockedUntil = now + 4.0
			target:SetAttribute("InstinctActive", false)
			PlayerDataService.notify(target, "INSTINCT BROKEN! (Locked 4s)", Color3.fromRGB(255, 78, 86))
		else
			tSession.instinctDodges = math.max(0, tSession.instinctDodges - 1)
			tAny.lastInstinctDodgeTime = now
			PlayerDataService.notify(target, string.format("INSTINCT DODGE! (%d/%d left)", tSession.instinctDodges, tMaxDodges), Color3.fromRGB(128, 224, 255))
			PlayerDataService.syncClient(target)
			return false
		end
	end

	-- 5. Critical Parry (R)
	if not isGuardBreak and not inParryWhiff and now <= (tSession.parryUntil or 0) then
		tSession.parryUntil = 0
		tAny.parryWhiffUntil = 0
		local pEnd = AbilityCooldownService.commitPostUse(target, "Footwork_Parry", CombatConfig.PARRY_RESET_COOLDOWN_SEC)
		tSession.parryCooldownUntil = if pEnd > 0 then (now + CombatConfig.PARRY_RESET_COOLDOWN_SEC) else 0
		tSession.profile.parriesLanded = (tSession.profile.parriesLanded or 0) + 1
		local reflectDmg = math.max(1, math.floor(pvpDmg * CombatConfig.PARRY_REFLECT_RATIO + 0.5))
		if aHum and aHum.Health > 0 then
			aHum:TakeDamage(reflectDmg)
		end
		aSession.stunUntil = math.max(aSession.stunUntil or 0, now + CombatConfig.PARRY_STAGGER_SEC * 0.75)
		EnemyAIServer.fireCombatFeedbackNearby(tHrp.Position, CombatConfig.SPATIAL_VFX_RADIUS, { kind = "ParryFlash", position = tHrp.Position }, { attacker, target })
		PlayerDataService.notify(target, "CRITICAL PARRY!", Color3.fromRGB(255, 224, 96))
		PlayerDataService.syncClient(target)
		return false
	end

	-- 6. HoldBlock & Posture (100 base * postureMaxMult)
	if tAny.blocking == true and not isGuardBreak and now >= (tAny.guardBrokenUntil or 0) and now >= (tSession.stunUntil or 0) then
		local tPostureMax = math.floor(CombatConfig.HOLD_BLOCK_POSTURE_MAX * (1 + tAgg.postureMaxMult) + 0.5)
		local postureMult = (if inParryWhiff then 1.2 else 1.0) * tAgg.postureTakenMult * (1 + aAgg.postureChipPct / 100)
		tAny.posture = (tAny.posture or 0) + 22 * postureMult
		tAny.lastPostureHitTime = now
		if tAny.posture >= tPostureMax then
			tAny.posture = 0
			tAny.blocking = false
			tAny.guardBrokenUntil = now + CombatConfig.GUARD_BREAK_STAGGER_SEC
			tSession.stunUntil = math.max(tSession.stunUntil or 0, now + CombatConfig.GUARD_BREAK_STAGGER_SEC)
			PlayerDataService.notify(target, "GUARD BROKEN! (Staggered 1.4s)", Color3.fromRGB(255, 46, 58))
			EnemyAIServer.fireCombatFeedbackNearby(tHrp.Position, CombatConfig.SPATIAL_VFX_RADIUS, {
				kind = "BufferedStun",
				position = tHrp.Position,
				duration = CombatConfig.GUARD_BREAK_STAGGER_SEC,
			}, { attacker, target })
		else
			local chipDmg = math.max(1, math.floor(pvpDmg * 0.10 + 0.5))
			tHum:TakeDamage(chipDmg)
			LoadoutExclusivityService.tagCombat(aSession :: any)
			LoadoutExclusivityService.tagCombat(tSession :: any)
			PlayerDataService.notify(target, string.format("BLOCKED (%d/%d posture)", math.floor(tAny.posture), tPostureMax), Color3.fromRGB(204, 224, 245))
			PlayerDataService.syncClient(target)
			return true
		end
	end

	-- 7. Mitigated PvP Damage (passive DR <= 0.45 before Buso DR, total DR <= 0.65)
	local busoDr = if tSession.busoActive then (CombatConfig.AURA_BASE_DR + tSession.profile.busoHakiStage * 0.03) else 0
	local totalDr = math.min(0.65, busoDr + tAgg.passiveDr)
	local mitigated = math.max(1, math.floor(pvpDmg * (1 - totalDr) + 0.5))

	if inParryWhiff then
		tAny.posture = math.min(CombatConfig.HOLD_BLOCK_POSTURE_MAX, (tAny.posture or 0) + 18 * 1.2)
		tAny.lastPostureHitTime = now
	end

	tHum:TakeDamage(mitigated)
	tAny.lastDamageTakenAt = now
	LoadoutExclusivityService.tagCombat(aSession :: any)
	LoadoutExclusivityService.tagCombat(tSession :: any)

	if tHum.Health <= 0 then
		tAny.lastDeathWasPvp = true
		if SocialCodexService and type(SocialCodexService.onPvpKill) == "function" then
			SocialCodexService.onPvpKill(attacker, target)
		end
	end

	-- Aggregated reflect damage (e.g. reflect_strike passive + Boss Accessory reflectPct)
	if tAgg.reflectPct > 0 and aHum and aHum.Health > 0 then
		aHum:TakeDamage(math.max(1, math.floor(mitigated * tAgg.reflectPct + 0.5)))
	end

	-- Guard-break / Power Bomb BufferedStun or Conqueror Aura-ratio stagger
	if isPowerBomb or isGuardBreak then
		if isGuardBreak then
			tAny.blocking = false
		end
		if tAny.activeCastingUid and AbilityCooldownService.isInUse(target, tAny.activeCastingUid) then
			AbilityCooldownService.commitInterruptGrace(target, tAny.activeCastingUid, tAny.activeCastingEffCd or 4.0)
			tAny.activeCastingUid = nil
		end
		local stunDur = if isPowerBomb then CombatConfig.BUFFERED_STUN_SEC else 0.65
		tSession.stunUntil = math.max(tSession.stunUntil or 0, now + stunDur)
		EnemyAIServer.fireCombatFeedbackNearby(tHrp.Position, CombatConfig.SPATIAL_VFX_RADIUS, {
			kind = "BufferedStun",
			position = tHrp.Position,
			duration = stunDur,
		}, { attacker, target })
	elseif auraRatioCheck then
		local aAura = aSession.profile.aura or 0
		local tAura = math.max(1, tSession.profile.aura or 0)
		if aAura >= tAura * 1.5 or aSession.profile.level >= tSession.profile.level + 25 then
			if tAny.activeCastingUid and AbilityCooldownService.isInUse(target, tAny.activeCastingUid) then
				AbilityCooldownService.commitInterruptGrace(target, tAny.activeCastingUid, tAny.activeCastingEffCd or 4.0)
				tAny.activeCastingUid = nil
			end
			local st = CombatConfig.CONQUEROR_STAGGER_SEC * 0.6
			tSession.stunUntil = math.max(tSession.stunUntil or 0, now + st)
			EnemyAIServer.fireCombatFeedbackNearby(tHrp.Position, CombatConfig.SPATIAL_VFX_RADIUS, {
				kind = "BufferedStun",
				position = tHrp.Position,
				duration = st,
			}, { attacker, target })
		end
	end

	EnemyAIServer.fireCombatFeedbackNearby(tHrp.Position, CombatConfig.SPATIAL_DMG_RADIUS, {
		kind = "DamageNumber",
		position = tHrp.Position + Vector3.new(0, 2.5, 0),
		amount = mitigated,
		isCrit = isCrit,
		label = label or (if isCrit then "PVP CRIT" else nil),
	}, { attacker, target })

	return true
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

local function getDuoResonanceState(player: Player, _session: any): {
	active: boolean,
	selfActive: boolean,
	selfBonus: number,
	radiatedStacks: number,
	radiatedBonus: number,
	totalBonus: number,
}
	if not AllyService or type(AllyService.computeDuoResonance) ~= "function" then
		return {
			active = false,
			selfActive = false,
			selfBonus = 0,
			radiatedStacks = 0,
			radiatedBonus = 0,
			totalBonus = 0,
		}
	end
	local ok, result = pcall(AllyService.computeDuoResonance, player, getPlayerPathwayId)
	if ok and typeof(result) == "table" then
		return result
	end
	return {
		active = false,
		selfActive = false,
		selfBonus = 0,
		radiatedStacks = 0,
		radiatedBonus = 0,
		totalBonus = 0,
	}
end

-- Wire Accessory (60+11) + Sealed Relic (12) + 8-Race + Passive + Temper via EquipmentStatAggregator
local function applyExtraEquipmentStats(player: Player, session: any)
	local derived = StatConfig.computeDerived(session.profile.stats)
	local p = session.profile :: any
	local sAny = session :: any
	local raceDef = RaceRegistry.get(p.raceId or p.lineageId)
	local isNight = PhenomenaClockService.getSnapshot().isNight
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local lowHp = hum ~= nil and (hum.Health / math.max(1, hum.MaxHealth)) <= 0.45
	local agg = EquipmentStatAggregator.recalculate(p, { lowHp = lowHp, isNight = isNight })

	local desiredMaxEn = math.max(50, math.floor((derived.maxEnergy + agg.flatEnergy) * math.max(0.6, 1.0 + agg.energyMultDelta) + 0.5))
	if math.abs(session.maxEnergy - desiredMaxEn) > 0.5 then
		session.maxEnergy = desiredMaxEn
		session.energy = math.min(session.energy, session.maxEnergy)
	end

	if hum then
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
		local now = os.clock()
		local swiftMult = if p.activePassiveId == "swift" and (now - (sAny.lastDamageTakenAt or -10)) <= 4.0 then 1.35 else 1.0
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
end

-- P0 Additive Damage Bucket Cap (1 + min(0.85, haki + triTag + allyDuoTotal + seq + aggregatedEquip + passive))
-- P1 last_stand strictly gated on HP <= 20%!
local function computeAdditiveDamageMult(
	player: Player,
	session: any,
	hum: Humanoid,
	derived: StatConfig.DerivedCombatStats,
	isFruitOrPathway: boolean,
	slot: number
): (number, number)
	local p = session.profile :: any
	local hpRatio = hum.Health / math.max(1, hum.MaxHealth)
	local agg = EquipmentStatAggregator.recalculate(p, { lowHp = hpRatio <= 0.45 })

	-- Busoshoku Haki bonus
	local hakiBonus = if session.busoActive
		then (CombatConfig.AURA_BASE_DAMAGE_BONUS + session.profile.busoHakiStage * CombatConfig.AURA_STAGE_BONUS + derived.hakiCoatingBonus * 0.5)
		else 0

	-- Tri-Tag Sovereign Resonance (+3% LineagePair / +5% DualTag / +8% SovereignTri) & Mutual-Ally Duo
	local hasDual = PathwayRegistry.hasDualTagResonance(session.profile.activePathwayId, session.profile.activeDevilFruitId)
	local activeF = if session.profile.activeDevilFruitId and not DevArsenalConfig.isDeveloperFruit(session.profile.activeDevilFruitId)
		then DevilFruitRegistry.get(session.profile.activeDevilFruitId)
		else nil
	local fruitFam = if activeF then RaceRegistry.getFruitAffinityFamily(activeF) else nil
	local pathFam = if session.profile.activePathwayId and not DevArsenalConfig.isDeveloperPathway(session.profile.activePathwayId)
		then PathwaySanctumConfig.getFamilyForPathway(session.profile.activePathwayId)
		else nil
	local triTag = RaceRegistry.computeTriTagResonance(p.raceId or p.lineageId, fruitFam, pathFam, hasDual)
	local triTagBonus = if isFruitOrPathway then triTag.bonus else 0
	local duoState = if isFruitOrPathway then getDuoResonanceState(player, session) else nil
	local selfDuo = if duoState then duoState.totalBonus else 0

	-- Pathway Sequence passive escalation (+ M1 potency for Pathway slot)
	local seqBonus = 0
	if session.profile.activePathwayId then
		local seq = session.profile.pathwaySequence or 9
		local rawSeqBonus = PathwayRegistry.getSequencePassiveMult(seq) - 1.0
		seqBonus = if slot == 4 then rawSeqBonus else (rawSeqBonus * 0.45)
		if slot == 4 then
			seqBonus += (derived.pathwayM1Potency - 1.0) * 0.35
		end
	end

	-- Slot-specific aggregated Accessory + Sealed Relic + Race bonuses
	local equipDmgBonus = agg.dmgDelta
	if slot == 1 then
		equipDmgBonus += agg.meleeDmg
	elseif slot == 2 then
		equipDmgBonus += agg.fruitDmg
	elseif slot == 3 then
		local wpn = WeaponsCatalog.getWeapon(p.equippedWeapon)
		equipDmgBonus += agg.weaponDmg + (if p.equippedWeapon == TingenHarborGrapple.id then agg.grappleDmg elseif wpn.category == "Gun" then agg.gunDmg else agg.swordDmg)
	elseif slot == 4 then
		equipDmgBonus += agg.pathwayDmg
	end

	-- Passive damageBonus (P1 FIX: last_stand strictly requires HP <= 20%!)
	local pMods = getPassiveMods(session)
	local passiveBonus = pMods.dmgBonus
	if p.activePassiveId == "last_stand" and hpRatio > 0.20 then
		passiveBonus = 0
	end

	-- Mortal Vanguard V2/V3 tier escalation (Race V1 dmgBonus already summed in agg.dmgDelta)
	local raceDef = RaceRegistry.get(p.raceId or p.lineageId)
	local raceTierExtra = 0
	if raceDef.id == "mortal_vanguard" then
		local tier = p.lineageTier or 1
		if tier >= 3 then
			raceTierExtra = 0.20 * (1 - hpRatio)
		elseif tier == 2 then
			raceTierExtra = 0.05
		end
	end

	local rawBaseBonus = math.max(0, hakiBonus + triTagBonus + selfDuo + seqBonus + equipDmgBonus + passiveBonus + raceTierExtra)
	local cappedBonus = math.min(CombatConfig.ADDITIVE_BONUS_CAP, rawBaseBonus)
	return 1.0 + cappedBonus, rawBaseBonus
end

-- Returns (pveMult, pvpMult, proficiencyCdMult) using 3-layer split scaling (Mastery + Proficiency + #3 Star-Tempering)
local function computeSplitDamageMults(
	player: Player,
	session: any,
	hum: Humanoid,
	derived: StatConfig.DerivedCombatStats,
	isFruitOrPathway: boolean,
	slot: number,
	masteryKey: string,
	moveKey: string,
	temperWeaponId: string?
): (number, number, number)
	local _, rawBaseBonus = computeAdditiveDamageMult(player, session, hum, derived, isFruitOrPathway, slot)
	local mastery = (session.profile.masteryArchive and session.profile.masteryArchive[masteryKey]) or 1
	local profKey = masteryKey .. ":" .. moveKey
	local profPct = (session.profile.moveProficiency and session.profile.moveProficiency[profKey]) or 0
	local temperLv = if temperWeaponId and session.profile.weaponTemperLevel
		then (session.profile.weaponTemperLevel[temperWeaponId] or 0)
		else 0
	local split = MasteryConfig.computeSplitScalingBonus(mastery, profPct, temperLv)
	local pveBonus = MasteryConfig.resolveAdditiveBonus(rawBaseBonus, split.totalSplitBonus, false, CombatConfig.ADDITIVE_BONUS_CAP)
	local pvpBonus = MasteryConfig.resolveAdditiveBonus(rawBaseBonus, split.totalSplitBonus, true, CombatConfig.ADDITIVE_BONUS_CAP)
	return 1.0 + pveBonus, 1.0 + pvpBonus, split.proficiencyCdMult
end

local function syncSwimBonusAttr(player: Player, session: any)
	local p = session.profile :: any
	local raceDef = RaceRegistry.get(p.raceId or p.lineageId)
	local pMods = getPassiveMods(session)
	player:SetAttribute("SwimBonus", (raceDef.swimBonus or 0) + pMods.swimBonus)
end

local function processCombatAction(player: Player, payload: any, isBufferedReplay: boolean?)
	if typeof(payload) ~= "table" then return end
	local session = PlayerDataService.getSession(player)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not session or not hum or not hrp or hum.Health <= 0 then return end

	local action = payload.action
	local now = os.clock()
	local sAny = session :: any
	local derived = StatConfig.computeDerived(session.profile.stats)
	local duoState = getDuoResonanceState(player, session)
	local pMods = getPassiveMods(session)

	-- Allow releasing block even while normally stunned (unless sealed by unbreakable DeveloperTrueStun)
	if now < ((session :: any).devTrueStunUntil or 0) then
		return
	end

	if action == "BlockStop" or (action == "HoldBlock" and payload.active == false) then
		if sAny.blocking then
			sAny.blocking = false
			player:SetAttribute("IsBlocking", false)
			char:SetAttribute("IsBlocking", false)
			applyExtraEquipmentStats(player, session)
			PlayerDataService.syncClient(player)
		end
		return
	end

	-- Helper closures for deterministic cooldown Uids & suppression cooldown penalty
	local function resolveActiveSlotItemId(): string
		local s = session.activeHotbarSlot
		if s == 1 then
			return session.profile.activeCombatStyleId or "combat"
		elseif s == 2 then
			return session.profile.activeDevilFruitId or "none"
		elseif s == 3 then
			return session.profile.equippedWeapon or "none"
		elseif s == 4 then
			return session.profile.activePathwayId or "none"
		end
		return "default"
	end

	local function resolveSlotSkillUid(keyStr: string): string
		return CooldownConfig.forSlotSkill(session.activeHotbarSlot, resolveActiveSlotItemId(), keyStr)
	end

	local function getSuppressionCdPenalty(): number
		if AbilityCooldownService.isDeveloperExempt(player) then
			return 0
		end
		local okSup, supState = pcall(PresenceSuppressionService.evaluateForPlayer, player, PlayerDataService.getAllSessions())
		if okSup and supState and supState.active then
			return tonumber(supState.cooldownPenalty) or 0
		end
		return 0
	end

	-- BufferedStun (1.75s) Frame-1 Counter Queue for Q (Dodge), R (Parry), and Skills (Z-G)
	if not isBufferedReplay and now < (session.stunUntil or 0) then
		if action == "Dodge" or action == "Parry" or (action == "Skill" and typeof(payload.key) == "string") then
			local queueKey = if action == "Skill" then string.upper(tostring(payload.key)) else action
			local bufferUid = if action == "Dodge"
				then CooldownConfig.forFootwork("Dodge")
				elseif action == "Parry" then CooldownConfig.forFootwork("Parry")
				else resolveSlotSkillUid(queueKey)
			local stunEndServer = AbilityCooldownService.getServerTimeNow() + math.max(0, session.stunUntil - now)
			local remAtEnd = AbilityCooldownService.getRemainingAtTime(player, bufferUid, stunEndServer)
			if remAtEnd > CooldownConfig.BUFFER_ALLOWANCE_SEC then
				EnemyAIServer.fireCombatFeedbackNearby(hrp.Position, CombatConfig.SPATIAL_VFX_RADIUS, {
					kind = "BufferRejected",
					position = hrp.Position,
					key = queueKey,
					remaining = remAtEnd,
				}, { player })
				return
			end
			session.bufferedCounterKey = queueKey
			sAny.bufferedCounterPayload = payload
			EnemyAIServer.fireCombatFeedbackNearby(hrp.Position, CombatConfig.SPATIAL_VFX_RADIUS, {
				kind = "CounterQueued",
				position = hrp.Position,
				key = queueKey,
			}, { player })
			local delaySec = math.max(0.01, (session.stunUntil - now))
			local scheduledFor = session.stunUntil
			task.delay(delaySec, function()
				local liveSession = PlayerDataService.getSession(player)
				if not liveSession then return end
				if os.clock() < ((liveSession :: any).devTrueStunUntil or 0) then return end
				local lAny = liveSession :: any
				if liveSession.stunUntil == scheduledFor and liveSession.bufferedCounterKey == queueKey and lAny.bufferedCounterPayload then
					local replay = lAny.bufferedCounterPayload
					liveSession.bufferedCounterKey = nil
					lAny.bufferedCounterPayload = nil
					processCombatAction(player, replay, true)
				end
			end)
		end
		return
	end

	-- Token-bucket rate limit for non-exempt players
	if action == "SkillBegin" or action == "Skill" or action == "Parry" or action == "Dodge" then
		if not AbilityCooldownService.checkRateLimit(player) then
			return
		end
	end

	if action == "SelectHotbar" and typeof(payload.slot) == "number" then
		if LoadoutExclusivityService.selectHotbarSlot(session :: any, math.floor(payload.slot)) then
			sAny.blocking = false
			player:SetAttribute("IsBlocking", false)
			char:SetAttribute("IsBlocking", false)
			PlayerDataService.attachSlot3Model(player)
			applyExtraEquipmentStats(player, session)
			PlayerDataService.syncClient(player)
		end

	elseif action == "SkillBegin" and typeof(payload.key) == "string" then
		local key = string.upper(payload.key)
		local uid = resolveSlotSkillUid(key)
		if not AbilityCooldownService.beginUse(player, uid) then
			return
		end
		local baseCd = ((CombatConfig.SKILLS :: any)[key] and (CombatConfig.SKILLS :: any)[key].cooldown) or 4.0
		sAny.activeCastingUid = uid
		sAny.activeCastingEffCd = baseCd
		local token = (sAny.activeCastingToken or 0) + 1
		sAny.activeCastingToken = token
		-- Safety auto-cancel if client never sends Skill release within 2.5s
		task.delay(2.5, function()
			local liveSession = PlayerDataService.getSession(player)
			if not liveSession then return end
			local lAny = liveSession :: any
			if lAny.activeCastingToken == token and lAny.activeCastingUid == uid then
				lAny.activeCastingUid = nil
				AbilityCooldownService.cancelUse(player, uid)
			end
		end)

	elseif action == "SprintStart" then
		if session.energy >= CombatConfig.SPRINT_MIN_STAMINA and not session.sprinting then
			session.sprinting = true
			PlayerDataService.applyDerivedStats(player, false)
			applyExtraEquipmentStats(player, session)
			PlayerDataService.syncClient(player)
		end

	elseif action == "SprintStop" then
		if session.sprinting then
			session.sprinting = false
			PlayerDataService.applyDerivedStats(player, false)
			applyExtraEquipmentStats(player, session)
			PlayerDataService.syncClient(player)
		end

	elseif action == "BlockStart" or (action == "HoldBlock" and payload.active == true) then
		if now < (sAny.guardBrokenUntil or 0) then return end
		sAny.blocking = true
		player:SetAttribute("IsBlocking", true)
		char:SetAttribute("IsBlocking", true)
		applyExtraEquipmentStats(player, session)
		PlayerDataService.syncClient(player)

	elseif action == "ToggleBuso" then
		if session.profile.busoHakiStage < 1 then
			PlayerDataService.notify(player, "Unlock Busoshoku Haki on Island #2 Gull-Cry Lighthouse (25,000 V|)!", Color3.fromRGB(255, 148, 92))
			return
		end
		if not session.busoActive and session.energy < CombatConfig.AURA_SPIRIT_DRAIN_PER_SEC then
			PlayerDataService.notify(player, "Not enough Blue Energy to activate Busoshoku Haki!", Color3.fromRGB(112, 204, 255))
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
		if not session.instinctActive and now < (sAny.instinctLockedUntil or 0) then
			PlayerDataService.notify(player, string.format("Instinct recovering (%.1fs)!", sAny.instinctLockedUntil - now), Color3.fromRGB(255, 128, 128))
			return
		end
		session.instinctActive = not session.instinctActive
		if session.instinctActive then
			sAny.instinctToggledOnAt = now
		end
		player:SetAttribute("InstinctActive", session.instinctActive)
		PlayerDataService.syncClient(player)

	elseif action == "Parry" then
		if now < (sAny.parryWhiffUntil or 0) or now < (sAny.guardBrokenUntil or 0) then return end
		if not AbilityCooldownService.beginUse(player, "Footwork_Parry") then return end
		sAny.blocking = false
		local activeEnd = now + CombatConfig.PARRY_ACTIVE_SEC
		session.parryUntil = activeEnd
		session.parryCooldownUntil = if AbilityCooldownService.isDeveloperExempt(player) then 0 else (now + CombatConfig.PARRY_ACTIVE_SEC + CombatConfig.PARRY_COOLDOWN_SEC)
		EnemyAIServer.fireCombatFeedbackNearby(hrp.Position, CombatConfig.SPATIAL_VFX_RADIUS, {
			kind = "ParryStance",
			position = hrp.Position,
			color = Color3.fromRGB(255, 224, 96),
		}, { player })
		-- Schedule ParryWhiff (0.42s) & commit 2.8s post-use whiff CD if unconsumed
		task.delay(CombatConfig.PARRY_ACTIVE_SEC, function()
			local liveSession = PlayerDataService.getSession(player)
			if liveSession and liveSession.parryUntil == activeEnd then
				liveSession.parryUntil = 0
				local lAny = liveSession :: any
				lAny.parryWhiffUntil = os.clock() + CombatConfig.PARRY_WHIFF_SEC
				local pEnd = AbilityCooldownService.commitPostUse(player, "Footwork_Parry", CombatConfig.PARRY_COOLDOWN_SEC)
				liveSession.parryCooldownUntil = if pEnd > 0 then (os.clock() + CombatConfig.PARRY_COOLDOWN_SEC) else 0
			end
		end)

	elseif action == "Dodge" then
		if session.energy < CombatConfig.DODGE_STAMINA_COST then return end
		if not AbilityCooldownService.beginUse(player, "Footwork_Dodge") then return end
		sAny.blocking = false
		session.energy -= CombatConfig.DODGE_STAMINA_COST
		local dAgg = EquipmentStatAggregator.recalculate(session.profile, nil)
		local extraIframe = if (session.profile :: any).activePassiveId == "nocturne" then 0.35 else 0
		session.iframeUntil = now + CombatConfig.DODGE_IFRAME_SEC + extraIframe
		local effDodgeCd = CooldownCalculator.ComputeEffectiveCooldown({
			baseCooldown = CombatConfig.DODGE_COOLDOWN_SEC,
			flatReductionSeconds = math.max(0, -dAgg.dashCdDelta),
			suppressionPenalty = getSuppressionCdPenalty(),
			overrideFloorSec = 0.45,
		})
		session.dodgeCooldownUntil = if AbilityCooldownService.isDeveloperExempt(player) then 0 else (now + CombatConfig.DODGE_DURATION_SEC + effDodgeCd)
		task.delay(CombatConfig.DODGE_DURATION_SEC, function()
			if player.Parent then
				AbilityCooldownService.commitPostUse(player, "Footwork_Dodge", effDodgeCd)
			end
		end)
		PlayerDataService.syncClient(player)

	elseif action == "Geppo" then
		if session.profile.airJumpUnlocked ~= true then
			return
		end
		local cost = CombatConfig.GEPPO_ENERGY_COST or 8
		if session.energy < cost then
			return
		end
		session.energy -= cost
		PlayerDataService.syncClient(player)

	elseif action == "Melee" then
		sAny.blocking = false
		local slot = session.activeHotbarSlot
		if (slot == 2 and DevArsenalConfig.isDeveloperFruit(session.profile.activeDevilFruitId))
			or (slot == 4 and DevArsenalConfig.isDeveloperPathway(session.profile.activePathwayId))
		then
			local aimPos = if typeof(payload.targetPos) == "Vector3"
				then payload.targetPos
				elseif typeof(payload.aimPos) == "Vector3"
				then payload.aimPos
				else (hrp.Position + hrp.CFrame.LookVector * 14)
			DeveloperArsenalService.handleDevM1(player, session, aimPos, slot == 4)
			return
		end
		local activeStyle = CombatStyleRegistry.get(session.profile.activeCombatStyleId)
		local baseDmg = activeStyle.baseDamage
		local statMult = derived.meleeMult
		local masteryKey = "melee:" .. activeStyle.id
		local swingCol = activeStyle.accentColor
		local styleSpeedMult = activeStyle.m1SpeedMult or 1.0
		local temperWeaponId: string? = nil
		local isGunShot = false
		local gunDef: WeaponsCatalog.WeaponDef? = nil
		local gunRange = 95
		local reachMult = 1.0
		local isFruitOrPathway = false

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
				statMult = derived.fruitMult
				masteryKey = "fruit:" .. f.id
				swingCol = f.color
				isFruitOrPathway = true
			end
		elseif slot == 3 then
			if session.profile.equippedWeapon == TingenHarborGrapple.id and session.profile.ownedGrapple then
				baseDmg = 24
				statMult = derived.swordMult
				masteryKey = "weapon:tingen_harbor_grapple"
				temperWeaponId = TingenHarborGrapple.id
				swingCol = TingenHarborGrapple.spoolAccentColor
			else
				local wpn = WeaponsCatalog.getWeapon(session.profile.equippedWeapon)
				baseDmg = wpn.baseDamage
				masteryKey = "weapon:" .. wpn.id
				temperWeaponId = wpn.id
				swingCol = wpn.bladeColor
				if wpn.category == "Gun" then
					-- P0 FIX: Guns scale off derived.gunMult (NOT derived.swordMult)!
					statMult = derived.gunMult
					isGunShot = true
					gunDef = wpn
					gunRange = wpn.range or 105
				else
					statMult = derived.swordMult
				end
			end
		elseif slot == 4 and session.profile.activePathwayId then
			local p = PathwayRegistry.get(session.profile.activePathwayId)
			if p then
				baseDmg = 22
				statMult = derived.pathwayMult
				masteryKey = "pathway:" .. p.id
				swingCol = PathwayRegistry.hexToColor3(p.hex[1])
				isFruitOrPathway = true
			end
		end

		-- Gun fireRate / magazineSize reload & cadence check
		if isGunShot and gunDef then
			local magSize = gunDef.magazineSize or 1
			local fireRate = gunDef.fireRate or 0.8
			local reloadSec = math.max(1.0, fireRate * 1.15)
			if sAny.gunWeaponId ~= gunDef.id then
				sAny.gunWeaponId = gunDef.id
				sAny.gunMag = magSize
				sAny.gunReloadUntil = 0
				sAny.gunNextShotAt = 0
			end
			if now < (sAny.gunReloadUntil or 0) then
				return
			end
			if (sAny.gunMag or 0) <= 0 then
				sAny.gunMag = magSize
			end
			if now < (sAny.gunNextShotAt or 0) then
				return
			end
			sAny.gunNextShotAt = now + fireRate * derived.m1RecoveryMult * pMods.cdMult
			sAny.gunMag = math.max(0, (sAny.gunMag or magSize) - 1)
			if sAny.gunMag <= 0 then
				sAny.gunReloadUntil = now + reloadSec
				PlayerDataService.notify(player, string.format("Reloading %s (%.1fs)...", gunDef.name, reloadSec), Color3.fromRGB(224, 212, 168))
			end
		else
			local slotSpeed = if slot == 1 then math.max(0.8, styleSpeedMult) else 1.0
			local cd = (CombatConfig.COMBO_COOLDOWN_SEC / slotSpeed) * derived.m1RecoveryMult * pMods.cdMult
			if now - session.lastSwingTime < cd then return end
			-- Wire COMBO_STAMINA_COST safely without locking basic attacks at 0 energy
			if session.energy > 0 then
				session.energy = math.max(0, session.energy - CombatConfig.COMBO_STAMINA_COST)
			end
		end

		if now - session.lastSwingTime > CombatConfig.COMBO_WINDOW_SEC then
			session.comboStep = 1
		else
			session.comboStep = (session.comboStep % CombatConfig.COMBO_HITS) + 1
		end
		session.lastSwingTime = now

		local isPowerBomb = (not isGunShot) and (session.comboStep == CombatConfig.POWER_BOMB_STEP)
		local pveBonusMult, pvpBonusMult = computeSplitDamageMults(player, session, hum, derived, isFruitOrPathway, slot, masteryKey, "M1", temperWeaponId)
		local isCrit = isPowerBomb or (math.random() < (derived.critChance + pMods.critBonus))
		local comboMult = if isGunShot then 1.0 else (CombatConfig.COMBO_MULTIPLIERS[session.comboStep] or 1.0)
		local coreDmg = baseDmg * statMult * comboMult * (if isCrit then derived.critDamageMult else 1.0)
		local dmg = coreDmg * pveBonusMult
		local pvpDmg = coreDmg * pvpBonusMult

		if isGunShot then
			-- First Sea Gun attack: raycast toward client crosshair targetPos (clamped to gunRange) or LookVector
			local aimDir = hrp.CFrame.LookVector
			if typeof(payload.targetPos) == "Vector3" then
				local d = payload.targetPos - (hrp.Position + Vector3.new(0, 1.2, 0))
				if d.Magnitude > 0.5 then
					aimDir = d.Unit
				end
			end
			local rayOrigin = hrp.Position + Vector3.new(0, 1.2, 0)
			local rayParams = RaycastParams.new()
			rayParams.FilterType = Enum.RaycastFilterType.Exclude
			rayParams.FilterDescendantsInstances = { char }
			local hit = Workspace:Raycast(rayOrigin, aimDir * gunRange, rayParams)
			local endPos = if hit then hit.Position else (rayOrigin + aimDir * gunRange)

			local hitAny = false
			if hit and hit.Instance then
				local model = hit.Instance:FindFirstAncestorOfClass("Model")
				if model then
					local enemy = EnemyAIServer.getEnemyFromModel(model)
					if enemy and enemy.alive then
						EnemyAIServer.damageEnemy(enemy, player, dmg, masteryKey, isCrit, if isCrit then "HEADSHOT!" else nil)
						hitAny = true
					else
						local hitPlayer = Players:GetPlayerFromCharacter(model)
						if hitPlayer and hitPlayer ~= player then
							hitAny = applyPvpDamage(player, hitPlayer, pvpDmg, masteryKey, isCrit, false, if isCrit then "HEADSHOT!" else nil, false)
						end
					end
				end
			end
			if hitAny then
				LoadoutExclusivityService.tagCombat(session :: any)
				PlayerDataService.recordMoveProficiency(player, masteryKey .. ":M1", 1.2)
				addFury(player, sAny, if session.zoanTransformed then 5.5 else 3.5)
				if pMods.lifestealPct > 0 then
					hum.Health = math.min(hum.MaxHealth, hum.Health + dmg * pMods.lifestealPct)
				end
			end
			EnemyAIServer.fireCombatFeedbackNearby(hrp.Position, CombatConfig.SPATIAL_VFX_RADIUS, {
				kind = "PathwaySkill",
				skillKey = "Z",
				origin = rayOrigin,
				targetPos = endPos,
				radius = 4,
				color = swingCol,
			}, { player })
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
		for _, pvpTarget in ipairs(findPvpTargetsInRadius(player, strikeCenter, hitRadius)) do
			if applyPvpDamage(player, pvpTarget, pvpDmg, masteryKey, isCrit, isPowerBomb, if isPowerBomb then "POWER BOMB!" else nil, false, isPowerBomb) then
				landed = true
			end
		end
		if SeaDangerService and type(SeaDangerService.damagePatrolsInRadius) == "function" then
			if SeaDangerService.damagePatrolsInRadius(strikeCenter, hitRadius, dmg, player) then
				landed = true
			end
		end
		if SocialCodexService and type(SocialCodexService.damageDummyInRadius) == "function" then
			SocialCodexService.damageDummyInRadius(player, strikeCenter, hitRadius, dmg, isCrit, isPowerBomb, if isPowerBomb then "POWER BOMB!" else nil)
		end

		if landed then
			LoadoutExclusivityService.tagCombat(session :: any)
			PlayerDataService.recordMoveProficiency(player, masteryKey .. ":M1", if isPowerBomb then 2.5 else 1.0)
			addFury(player, sAny, if session.zoanTransformed then 5.5 else 3.5)
			if pMods.lifestealPct > 0 then
				hum.Health = math.min(hum.MaxHealth, hum.Health + dmg * pMods.lifestealPct)
			end
		end

		EnemyAIServer.fireCombatFeedbackNearby(strikeCenter, CombatConfig.SPATIAL_VFX_RADIUS, {
			kind = "MeleeSwing",
			position = strikeCenter,
			comboStep = session.comboStep,
			color = swingCol,
			shockwave = isPowerBomb,
		}, { player })
		PlayerDataService.syncClient(player)

	elseif action == "Skill" and typeof(payload.key) == "string" then
		sAny.blocking = false
		local key = string.upper(payload.key) -- "Z" | "X" | "C" | "V" | "F" | "G"
		local energyCosts = { Z = 16, X = 24, C = 32, V = 40, F = 18, G = 52 }
		local cds = { Z = 2.5, X = 4.5, C = 6.5, V = 9.0, F = 4.0, G = 13.0 }
		local baseDmgs = { Z = 32, X = 46, C = 60, V = 78, F = 24, G = 115 }

		local slot = session.activeHotbarSlot
		if (slot == 2 and DevArsenalConfig.isDeveloperFruit(session.profile.activeDevilFruitId))
			or (slot == 4 and DevArsenalConfig.isDeveloperPathway(session.profile.activePathwayId))
		then
			DeveloperArsenalService.handleDevSkill(player, session, slot, key, payload, setPlayerFlying)
			return
		end
		local activeStyle = CombatStyleRegistry.get(session.profile.activeCombatStyleId)
		local styleMove: CombatStyleRegistry.CombatStyleMove? = nil
		local temperWeaponId: string? = nil
		local col = activeStyle.accentColor
		local statMult = derived.meleeMult
		local masteryKey = "melee:" .. activeStyle.id
		local isFruitOrPathway = false
		local fruitDef: any = nil
		local skillSpec: any = nil

		if slot == 1 then
			styleMove = CombatStyleRegistry.getMove(activeStyle.id, key)
			if not styleMove then
				return
			end
			local curStyleMas = (session.profile.masteryArchive and session.profile.masteryArchive[masteryKey]) or 1
			if curStyleMas < styleMove.masteryReq then
				sAny.activeCastingUid = nil
				AbilityCooldownService.cancelUse(player, resolveSlotSkillUid(key))
				PlayerDataService.notify(player, string.format("Need Mastery %d on %s for [%s] %s! (Current: %d)", styleMove.masteryReq, activeStyle.name, key, styleMove.name, curStyleMas), Color3.fromRGB(255, 168, 92))
				return
			end
		elseif slot == 2 and session.profile.activeDevilFruitId then
			local f = DevilFruitRegistry.get(session.profile.activeDevilFruitId)
			if f then
				fruitDef = f
				skillSpec = DevilFruitRegistry.getSkillSpec(f.id, key)
				col = f.color
				statMult = derived.fruitMult
				masteryKey = "fruit:" .. f.id
				isFruitOrPathway = true

				-- Allow toggling Flight OFF instantly with zero CD/energy gate & commit post-use Flight CD
				if skillSpec and skillSpec.behavior == "FlightChannel" and sAny.isFlying == true then
					setPlayerFlying(player, session, false, 0)
					local fUid = sAny.flightSkillUid or resolveSlotSkillUid(key)
					local fCd = sAny.flightEffCd or skillSpec.cd or 10.0
					sAny.flightSkillUid = nil
					sAny.flightEffCd = nil
					local endT = AbilityCooldownService.commitPostUse(player, fUid, fCd)
					session.skillCooldowns[key] = if endT > 0 then (now + fCd) else 0
					PlayerDataService.notify(player, f.name .. " Flight ended.", f.accentColor)
					PlayerDataService.syncClient(player)
					return
				end

				-- Enforce MASTERY_UNLOCKS (graceful starter allowance for [Z] at Mastery >= 1)
				local tierUnlocks = DevilFruitTypes.MASTERY_UNLOCKS[f.masteryTier] or DevilFruitTypes.MASTERY_UNLOCKS.Standard
				local reqMastery = if skillSpec and typeof(skillSpec.masteryReq) == "number" then skillSpec.masteryReq else ((tierUnlocks :: any)[key] or 10)
				if key == "Z" then
					reqMastery = math.min(reqMastery, 1)
				end
				local currentMastery = session.profile.masteryArchive[masteryKey] or 1
				if currentMastery < reqMastery then
					sAny.activeCastingUid = nil
					AbilityCooldownService.cancelUse(player, resolveSlotSkillUid(key))
					PlayerDataService.notify(player, string.format("Need Mastery %d on %s to unlock [%s]! (Current: %d)", reqMastery, f.name, key, currentMastery), Color3.fromRGB(255, 168, 92))
					return
				end
			end
		elseif slot == 3 then
			if session.profile.equippedWeapon == TingenHarborGrapple.id and session.profile.ownedGrapple then
				if key == "Z" or key == "X" then
					return
				end
				statMult = derived.swordMult
				masteryKey = "weapon:tingen_harbor_grapple"
				temperWeaponId = TingenHarborGrapple.id
				col = TingenHarborGrapple.spoolAccentColor
			else
				local wpn = WeaponsCatalog.getWeapon(session.profile.equippedWeapon)
				statMult = if wpn.category == "Gun" then derived.gunMult else derived.swordMult
				masteryKey = "weapon:" .. wpn.id
				temperWeaponId = wpn.id
				col = wpn.bladeColor
				local reqWMas = if key == "Z" then (wpn.zMastery or 1) elseif key == "X" then (wpn.xMastery or 1) else 1
				local curWMas = (session.profile.masteryArchive and session.profile.masteryArchive[masteryKey]) or 1
				if (key == "Z" or key == "X") and curWMas < reqWMas then
					sAny.activeCastingUid = nil
					AbilityCooldownService.cancelUse(player, resolveSlotSkillUid(key))
					PlayerDataService.notify(player, string.format("Need Mastery %d on %s for [%s]! (Current: %d)", reqWMas, wpn.name, key, curWMas), Color3.fromRGB(255, 168, 92))
					return
				end
			end
		elseif slot == 4 and session.profile.activePathwayId then
			local p = PathwayRegistry.get(session.profile.activePathwayId)
			if p then
				col = PathwayRegistry.hexToColor3(p.hex[1])
				statMult = derived.pathwayMult
				masteryKey = "pathway:" .. p.id
				isFruitOrPathway = true
				if (session.profile.currentSeaId or 1) == 1 then
					local reqMas = (PathwayRegistry.SEA1_SKILL_UNLOCKS :: any)[key] or 1
					local curPMas = session.profile.masteryArchive[masteryKey] or 1
					if curPMas < reqMas then
						sAny.activeCastingUid = nil
						AbilityCooldownService.cancelUse(player, resolveSlotSkillUid(key))
						PlayerDataService.notify(player, string.format("Need Pathway Mastery %d to unlock [%s] in First Sea! (Current: %d)", reqMas, key, curPMas), Color3.fromRGB(255, 168, 92))
						return
					end
				end
			end
		end

		local isDev = AdminRBACService.isAuthorizedDeveloper(player)
		local isDevExempt = AbilityCooldownService.isDeveloperExempt(player)
		local dFlags = if isDev then (session :: any).devFlags else nil
		local infEnergy = dFlags ~= nil and dFlags.infiniteEnergy == true

		local sAgg = EquipmentStatAggregator.recalculate(session.profile, {
			lowHp = (hum.Health / math.max(1, hum.MaxHealth)) <= 0.45,
			isNight = PhenomenaClockService.getSnapshot().isNight,
		})
		local rawCost = if styleMove then styleMove.energy elseif skillSpec then skillSpec.energy else (energyCosts[key] or 20)
		local cost = if infEnergy then 0 else math.max(1, math.floor(rawCost * sAgg.energyCostMult + 0.5))
		local baseCd = if styleMove then styleMove.cd elseif skillSpec then skillSpec.cd else (cds[key] or 4.0)
		local skillUid = resolveSlotSkillUid(key)
		local alreadyInUse = (sAny.activeCastingUid == skillUid and AbilityCooldownService.isInUse(player, skillUid))
		if not alreadyInUse then
			if not AbilityCooldownService.beginUse(player, skillUid) then
				return
			end
		end
		if not infEnergy and session.energy < cost then
			sAny.activeCastingUid = nil
			AbilityCooldownService.cancelUse(player, skillUid)
			PlayerDataService.notify(player, "Not enough Blue Energy!", Color3.fromRGB(112, 204, 255))
			return
		end

		local pveBonusMult, pvpBonusMult, profCdMult = computeSplitDamageMults(player, session, hum, derived, isFruitOrPathway, slot, masteryKey, key, temperWeaponId)
		if not infEnergy then
			session.energy -= cost
		end
		if sAgg.selfHpCostPct > 0 and hum.Health > 1 then
			local hpDrain = math.floor(hum.Health * sAgg.selfHpCostPct + 0.5)
			if hpDrain > 0 then
				hum.Health = math.max(1, hum.Health - hpDrain)
			end
		end
		local duoHaste = math.max(0.76, 1.0 - duoState.totalBonus) -- Mutual-Ally stacking +6% self / +3%xN radiated haste
		local effCd = CooldownCalculator.ComputeEffectiveCooldown({
			baseCooldown = baseCd,
			cdrPct = math.clamp(1 - sAgg.cdMult, 0, CooldownConfig.GLOBAL_CDR_CAP),
			skillHasteMult = derived.skillHasteMult,
			proficiencyCdMult = profCdMult,
			duoHasteMult = duoHaste,
			suppressionPenalty = getSuppressionCdPenalty(),
			isUltimate = CooldownConfig.isUltimateUid(skillUid),
		})
		sAny.activeCastingUid = nil
		if isDevExempt then
			session.skillCooldowns[key] = 0
		end

		local behavior = if styleMove then styleMove.archetype elseif skillSpec then skillSpec.behavior else (if key == "G" then "GiantFinisher" elseif key == "C" then "PiercingBeam" elseif key == "X" then "LinearDash" elseif key == "V" then "GrabSlam" else "Projectile")
		local chargeSec = if typeof(payload.chargeDuration) == "number" and payload.chargeDuration == payload.chargeDuration then math.clamp(payload.chargeDuration, 0, 1.2) else 0
		local chargeMult = 1 + (chargeSec / 1.2) * 0.18
		local specRange = if styleMove then styleMove.range elseif skillSpec then skillSpec.range else (if key == "Z" then 32 elseif key == "C" then 28 elseif key == "X" then 20 else 14)
		local radius = if styleMove then styleMove.radius elseif skillSpec then skillSpec.radius else (if key == "G" then 26 elseif key == "V" or key == "C" then 18 elseif key == "F" then 16 else 12)
		local isGuardBreak = (styleMove ~= nil and styleMove.guardBreak == true) or (skillSpec ~= nil and skillSpec.guardBreak == true) or key == "G"

		local aimDir = hrp.CFrame.LookVector
		if typeof(payload.targetPos) == "Vector3" then
			local d = payload.targetPos - hrp.Position
			if d.Magnitude > 0.5 then
				aimDir = d.Unit
			end
		end
		local targetPos = hrp.Position + aimDir * specRange
		if typeof(payload.targetPos) == "Vector3" then
			local delta = payload.targetPos - hrp.Position
			if delta.Magnitude <= specRange then
				targetPos = payload.targetPos
			end
		end

		local isCrit = (behavior == "GiantFinisher" or key == "G") or (math.random() < (derived.critChance + pMods.critBonus))
		local basePower = if styleMove then styleMove.baseDamage elseif skillSpec then (28 * skillSpec.dmgMult) else (baseDmgs[key] or 35)
		local coreSkillDmg = basePower * statMult * chargeMult * (if isCrit then derived.critDamageMult else 1.0)
		local dmg = coreSkillDmg * pveBonusMult
		local pvpDmg = coreSkillDmg * pvpBonusMult
		local landed = false

		local function applySkillHitAt(center: Vector3, hitRad: number, hitPveDmg: number, hitPvpDmg: number, hitLabel: string?)
			for _, enemy in ipairs(findEnemiesInRadius(center, hitRad)) do
				landed = true
				EnemyAIServer.damageEnemy(enemy, player, hitPveDmg, masteryKey, isCrit, hitLabel)
				if behavior == "GrabSlam" or behavior == "GiantFinisher" or key == "V" or key == "G" then
					applyKnockback(enemy, center, if behavior == "GiantFinisher" then 64 else 42)
				end
			end
			for _, pvpTarget in ipairs(findPvpTargetsInRadius(player, center, hitRad)) do
				if applyPvpDamage(player, pvpTarget, hitPvpDmg, masteryKey, isCrit, isGuardBreak, hitLabel, false) then
					landed = true
				end
			end
			if SeaDangerService and type(SeaDangerService.damagePatrolsInRadius) == "function" then
				if SeaDangerService.damagePatrolsInRadius(center, hitRad, hitPveDmg, player) then
					landed = true
				end
			end
			if SocialCodexService and type(SocialCodexService.damageDummyInRadius) == "function" then
				SocialCodexService.damageDummyInRadius(player, center, hitRad, hitPveDmg, isCrit, isGuardBreak, hitLabel)
			end
		end

		-- Dispatch all 10 DevilFruit SkillBehaviorTypes cleanly
		if behavior == "FlightChannel" and fruitDef then
			local fSpeed = fruitDef.flightSpeed or specRange or 140
			sAny.flightSkillUid = skillUid
			sAny.flightEffCd = effCd
			setPlayerFlying(player, session, true, fSpeed)
			PlayerDataService.notify(player, string.format("%s FLIGHT ACTIVE (%d studs/s)!", string.upper(fruitDef.name), math.floor(fSpeed)), fruitDef.accentColor)
			PlayerDataService.syncClient(player)
			return

		elseif behavior == "ToggleTransform" and fruitDef and fruitDef.family == "Zoan" then
			local curForm: string = sAny.zoanForm or (if session.zoanTransformed then "Hybrid" else "Base")
			local nextForm = if curForm == "Base" then "Hybrid" elseif curForm == "Hybrid" then "FullBeast" else "Base"
			local minFury = if nextForm == "FullBeast" then 50 elseif nextForm == "Hybrid" then 25 else 0
			if getFury(sAny) < minFury then
				PlayerDataService.notify(player, string.format("Need %d Fury for %s Form!", minFury, nextForm), Color3.fromRGB(255, 178, 86))
			else
				sAny.zoanForm = nextForm
				session.zoanTransformed = (nextForm ~= "Base")
				player:SetAttribute("ZoanForm", nextForm)
				ZoanRigBuilder.applyTransformation(char, fruitDef.id, nextForm :: any)
				PlayerDataService.notify(player, string.format("%s FORM: %s", string.upper(fruitDef.name), nextForm), fruitDef.accentColor)
				if fruitDef.rarity == "Mythical" or fruitDef.rarity == "Legendary" then
					TitleService.unlock(player, session.profile :: any, "t081")
				end
			end
			applySkillHitAt(hrp.Position, radius, dmg * 0.45, pvpDmg * 0.45, "TRANSFORM!")

		elseif behavior == "CounterShield" then
			local dur = if skillSpec and skillSpec.duration then skillSpec.duration else 0.75
			sAny.counterShieldUntil = now + dur
			session.parryUntil = math.max(session.parryUntil or 0, now + dur)
			local endT = AbilityCooldownService.commitPostUse(player, skillUid, effCd)
			session.skillCooldowns[key] = if endT > 0 then (now + effCd) else 0
			PlayerDataService.notify(player, "COUNTER SHIELD ACTIVE!", col)
			EnemyAIServer.fireCombatFeedbackNearby(hrp.Position, CombatConfig.SPATIAL_VFX_RADIUS, {
				kind = "ParryStance",
				position = hrp.Position,
				color = col,
			}, { player })
			PlayerDataService.syncClient(player)
			return

		elseif behavior == "SureHitTeleport" then
			local desiredDelta = targetPos - hrp.Position
			if desiredDelta.Magnitude > specRange then
				desiredDelta = desiredDelta.Unit * specRange
			end
			local rayParams = RaycastParams.new()
			rayParams.FilterType = Enum.RaycastFilterType.Exclude
			rayParams.FilterDescendantsInstances = { char }
			local hit = Workspace:Raycast(hrp.Position, desiredDelta, rayParams)
			local dest = if hit then (hit.Position - desiredDelta.Unit * 3.0) else (hrp.Position + desiredDelta)
			if dest.Y < Islands.OCEAN_Y + 3.0 then
				dest = Vector3.new(dest.X, Islands.OCEAN_Y + 3.0, dest.Z)
			end
			-- Block crossing Safe Zone boundary while combat-tagged
			if LoadoutExclusivityService.isInCombat(session :: any) and (isPositionInSafeZone(dest) ~= isPositionInSafeZone(hrp.Position)) then
				AbilityCooldownService.cancelUse(player, skillUid)
				PlayerDataService.notify(player, "Cannot blink across a Safe Zone boundary during combat!", Color3.fromRGB(255, 132, 132))
				PlayerDataService.syncClient(player)
				return
			end
			EnemyAIServer.fireCombatFeedbackNearby(hrp.Position, CombatConfig.SPATIAL_VFX_RADIUS, { kind = "DodgeFlash", position = hrp.Position }, { player })
			char:PivotTo(CFrame.new(dest, dest + aimDir))
			EnemyAIServer.fireCombatFeedbackNearby(dest, CombatConfig.SPATIAL_VFX_RADIUS, { kind = "DodgeFlash", position = dest }, { player })
			-- Delayed sure-hit slash around destination
			local delayedDmg = dmg
			local delayedPvpDmg = pvpDmg
			local delayedRad = radius
			task.delay(0.15, function()
				local liveSession = PlayerDataService.getSession(player)
				if not liveSession then return end
				for _, enemy in ipairs(findEnemiesInRadius(dest, delayedRad)) do
					EnemyAIServer.damageEnemy(enemy, player, delayedDmg, masteryKey, isCrit, "SURE-HIT!")
				end
				for _, pvpTarget in ipairs(findPvpTargetsInRadius(player, dest, delayedRad)) do
					applyPvpDamage(player, pvpTarget, delayedPvpDmg, masteryKey, isCrit, isGuardBreak, "SURE-HIT!", false)
				end
			end)
			landed = true

		elseif behavior == "ZoneDomain" then
			local zoneDur = math.clamp(if skillSpec and skillSpec.duration then skillSpec.duration else 4.0, 2.0, 6.0)
			local tickInterval = 0.65
			local ticks = math.max(2, math.floor(zoneDur / tickInterval))
			local tickDmg = dmg / ticks
			local tickPvpDmg = pvpDmg / ticks
			local zonePos = targetPos

			local zoneRing = Instance.new("Part")
			zoneRing.Name = "TarosDomainZone"
			zoneRing.Shape = Enum.PartType.Cylinder
			zoneRing.Anchored = true
			zoneRing.CanCollide = false
			zoneRing.Material = Enum.Material.Neon
			zoneRing.Color = col
			zoneRing.Transparency = 0.72
			zoneRing.Size = Vector3.new(0.4, radius * 2, radius * 2)
			zoneRing.CFrame = CFrame.new(zonePos.X, math.max(Islands.OCEAN_Y + 0.5, zonePos.Y - 2.0), zonePos.Z) * CFrame.Angles(0, 0, math.rad(90))
			zoneRing.Parent = Workspace
			task.delay(zoneDur + 0.1, function()
				if zoneRing and zoneRing.Parent then
					zoneRing:Destroy()
				end
			end)

			task.spawn(function()
				for _ = 1, ticks do
					if not zoneRing.Parent then break end
					for _, enemy in ipairs(findEnemiesInRadius(zonePos, radius)) do
						EnemyAIServer.damageEnemy(enemy, player, tickDmg, masteryKey, false, nil)
						if enemy.humanoid and not enemy.isBoss and enemy.humanoid.WalkSpeed > 8 then
							local origSpd = enemy.humanoid.WalkSpeed
							enemy.humanoid.WalkSpeed = origSpd * 0.65
							task.delay(0.55, function()
								if enemy.humanoid and enemy.humanoid.Parent then
									enemy.humanoid.WalkSpeed = origSpd
								end
							end)
						end
					end
					for _, pvpTarget in ipairs(findPvpTargetsInRadius(player, zonePos, radius)) do
						applyPvpDamage(player, pvpTarget, tickPvpDmg, masteryKey, false, false, nil, false)
					end
					task.wait(tickInterval)
				end
			end)
			landed = true

		elseif behavior == "LinearDash" then
			local lungeDist = math.min(specRange, 36)
			local dashDelta = aimDir * lungeDist
			local rayParams = RaycastParams.new()
			rayParams.FilterType = Enum.RaycastFilterType.Exclude
			rayParams.FilterDescendantsInstances = { char }
			local hit = Workspace:Raycast(hrp.Position, dashDelta, rayParams)
			local dest = if hit then (hit.Position - aimDir * 3.0) else (hrp.Position + dashDelta)
			if dest.Y < Islands.OCEAN_Y + 3.0 then
				dest = Vector3.new(dest.X, Islands.OCEAN_Y + 3.0, dest.Z)
			end
			char:PivotTo(CFrame.new(dest, dest + aimDir))
			targetPos = dest
			applySkillHitAt(dest, radius, dmg, pvpDmg, if isCrit then "DASH CRIT!" else nil)

		elseif behavior == "PiercingBeam" then
			local beamOrigin = hrp.Position
			local beamLen = specRange
			local hitSet: { [any]: boolean } = {}
			for _, enemy in ipairs(findEnemiesInRadius(beamOrigin + aimDir * (beamLen * 0.5), beamLen * 0.5 + radius)) do
				local rel = enemy.root.Position - beamOrigin
				local proj = math.clamp(rel:Dot(aimDir), 0, beamLen)
				local closest = beamOrigin + aimDir * proj
				if (enemy.root.Position - closest).Magnitude <= radius and not hitSet[enemy] then
					hitSet[enemy] = true
					landed = true
					EnemyAIServer.damageEnemy(enemy, player, dmg, masteryKey, isCrit, "BEAM!")
				end
			end
			for _, pvpTarget in ipairs(findPvpTargetsInRadius(player, beamOrigin + aimDir * (beamLen * 0.5), beamLen * 0.5 + radius)) do
				local oHrp = pvpTarget.Character and pvpTarget.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
				if oHrp then
					local rel = oHrp.Position - beamOrigin
					local proj = math.clamp(rel:Dot(aimDir), 0, beamLen)
					local closest = beamOrigin + aimDir * proj
					if (oHrp.Position - closest).Magnitude <= radius then
						if applyPvpDamage(player, pvpTarget, pvpDmg, masteryKey, isCrit, isGuardBreak, "BEAM!", false) then
							landed = true
						end
					end
				end
			end

		else
			-- Projectile, GrabSlam, GiantFinisher
			local lbl = if behavior == "GiantFinisher" then "GIANT HEAVY!" elseif behavior == "GrabSlam" then "SLAM!" else nil
			applySkillHitAt(targetPos, radius, dmg, pvpDmg, lbl)
		end

		if landed then
			LoadoutExclusivityService.tagCombat(session :: any)
			PlayerDataService.recordMoveProficiency(player, masteryKey .. ":" .. key, 2.5)
			addFury(player, sAny, if session.zoanTransformed then 10 else 8)
			if sAgg.lifestealPct > 0 then
				hum.Health = math.min(hum.MaxHealth, hum.Health + dmg * sAgg.lifestealPct)
			end
		end

		local skillEndT = AbilityCooldownService.commitPostUse(player, skillUid, effCd)
		session.skillCooldowns[key] = if skillEndT > 0 then (now + effCd) else 0
		EnemyAIServer.fireCombatFeedbackNearby(hrp.Position, CombatConfig.SPATIAL_VFX_RADIUS, {
			kind = "PathwaySkill",
			skillKey = key,
			origin = hrp.Position,
			targetPos = targetPos,
			radius = radius,
			color = col,
		}, { player })
		PlayerDataService.syncClient(player)
	end
end

Remotes.getEvent("CombatAction").OnServerEvent:Connect(function(player: Player, payload: any)
	processCombatAction(player, payload, false)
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
			applyExtraEquipmentStats(player, session)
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
		applyExtraEquipmentStats(player, session)
		PlayerDataService.notify(player, "Stat Points refunded via 2,500 Tarots!", Color3.fromRGB(206, 147, 216))
		PlayerDataService.syncClient(player)
	end
end)

-- 5. Pathway Diviner (#2 Gull-Cry Lighthouse: 5,000 V| Init, 30,000 V|/150 T Reroll) & #22 Eraser
Remotes.getEvent("PathwayAction").OnServerEvent:Connect(function(player: Player, payload: any)
	PathwayDivinerService.handleAction(
		player,
		payload,
		function(p: Player): boolean
			local isl2 = Islands.getByIndex(PathwaySanctumConfig.SANCTUM_ISLAND_INDEX)
			return isl2 ~= nil and isNearPosition(p, isl2.center, isl2.radius + 55)
		end,
		function(p: Player): boolean
			local snap = PhenomenaClockService.getSnapshot()
			if snap.activePhenomenonId == PathwaySanctumConfig.ERASER_PHENOMENON_ID and snap.activePhenomenonCenter then
				return isNearPosition(p, snap.activePhenomenonCenter, 220)
			end
			return false
		end
	)
end)

-- 6. Devil Fruit Gacha, Stock Trader (Verits V|), Permanent Fruits, Physical Consumption & Eraser (Strict 1-Fruit Limit)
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
		local pAny = session.profile :: any
		local curPity = if typeof(pAny.fruitGachaPity) == "table"
			then pAny.fruitGachaPity
			else {
				rare = pAny.fruitGachaRarePity or 0,
				legendary = pAny.fruitGachaLegPity or 0,
				mythical = pAny.fruitGachaMythPity or 0,
			}
		local f, triggeredRarity, nextPity = DevilFruitRegistry.rollGachaWithPity(curPity)
		pAny.fruitGachaPity = nextPity
		pAny.fruitGachaRarePity = nextPity.rare
		pAny.fruitGachaLegPity = nextPity.legendary
		pAny.fruitGachaMythPity = nextPity.mythical
		session.profile.fruitStorageBag[f.id] = (session.profile.fruitStorageBag[f.id] or 0) + 1
		session.dirty = true
		if f.rarity == "Mythical" then TitleService.unlock(player, session.profile :: any, "t075") end
		if f.rarity == "Legendary" then TitleService.unlock(player, session.profile :: any, "t076") end
		local pTag = if triggeredRarity then (" [PITY: " .. tostring(triggeredRarity) .. "!]") else ""
		PlayerDataService.notify(player, string.format("FRUIT GACHA%s: [%s] %s stored in your Bag!", pTag, f.rarity, f.name), f.color)
		PlayerDataService.syncClient(player)

	elseif payload.action == "BuyStock" and typeof(payload.fruitId) == "string" then
		if LoadoutExclusivityService.isInCombat(session :: any) then
			PlayerDataService.notify(player, "Cannot buy/equip Stock Fruit while in combat!", Color3.fromRGB(255, 128, 128))
			return
		end
		local f = DevilFruitRegistry.get(payload.fruitId)
		if not f or f.secondSeaPreviewOnly then
			PlayerDataService.notify(player, "Invalid Devil Fruit.", Color3.fromRGB(255, 128, 128))
			return
		end
		local stockIds = getCurrentFruitStockIds()
		local inStock = false
		for _, sid in ipairs(stockIds) do
			if sid == f.id then
				inStock = true
				break
			end
		end
		if not inStock then
			PlayerDataService.notify(player, f.name .. " is not in the current 4-hour stock rotation!", Color3.fromRGB(255, 168, 92))
			return
		end
		if session.profile.verits < f.veritPrice then
			PlayerDataService.notify(player, string.format("Need %d V| for %s!", f.veritPrice, f.name), Color3.fromRGB(255, 128, 128))
			return
		end
		session.profile.verits -= f.veritPrice
		session.profile.activeDevilFruitId = f.id
		if not session.profile.masteryArchive["fruit:" .. f.id] then
			session.profile.masteryArchive["fruit:" .. f.id] = 1
		end
		setPlayerFlying(player, session, false, 0)
		session.zoanTransformed = false
		local sAnyReset = session :: any
		sAnyReset.zoanForm = "Base"
		player:SetAttribute("ZoanForm", "Base")
		session.dirty = true
		TitleService.unlock(player, session.profile :: any, "t073")
		PlayerDataService.updateVisuals(player)
		PlayerDataService.notify(player, string.format("STOCK PURCHASE: Equipped [%s] %s!", f.rarity, f.name), f.color)
		PlayerDataService.syncClient(player)

	elseif payload.action == "BuyPerm" and typeof(payload.fruitId) == "string" then
		local f = DevilFruitRegistry.get(payload.fruitId)
		if not f or f.secondSeaPreviewOnly then
			return
		end
		if session.profile.ownedPermFruits[f.id] then
			PlayerDataService.notify(player, "You already own Permanent " .. f.name .. "!", Color3.fromRGB(255, 212, 92))
			return
		end
		local prodId = (f :: any).devProductId
		if typeof(prodId) == "number" and prodId > 0 then
			local ok, err = pcall(function()
				MarketplaceService:PromptProductPurchase(player, prodId)
			end)
			if not ok then
				warn("[Taros] PromptProductPurchase failed:", err)
				PlayerDataService.notify(player, "Store prompt failed. Try again shortly.", Color3.fromRGB(255, 128, 128))
			end
		elseif RunService:IsStudio() then
			-- Graceful Studio test fallback when Developer Product IDs are not configured yet
			session.profile.ownedPermFruits[f.id] = true
			session.dirty = true
			PlayerDataService.notify(player, "[Studio] Unlocked Permanent " .. f.name .. "!", f.color)
			PlayerDataService.syncClient(player)
		else
			PlayerDataService.notify(player, "Permanent Robux Product ID not configured yet for " .. f.name .. ".", Color3.fromRGB(255, 186, 92))
		end

	elseif payload.action == "EquipPerm" and typeof(payload.fruitId) == "string" then
		local ok, msg = LoadoutExclusivityService.equipPermanentFruit(session.profile :: any, session :: any, payload.fruitId)
		if ok then
			setPlayerFlying(player, session, false, 0)
			session.zoanTransformed = false
			local sAnyReset = session :: any
			sAnyReset.zoanForm = "Base"
			player:SetAttribute("ZoanForm", "Base")
			session.dirty = true
			PlayerDataService.updateVisuals(player)
			PlayerDataService.syncClient(player)
		end
		PlayerDataService.notify(player, msg, if ok then Color3.fromRGB(112, 232, 255) else Color3.fromRGB(255, 128, 128))

	elseif payload.action == "ConsumePhysical" and typeof(payload.fruitId) == "string" then
		local ok, msg = LoadoutExclusivityService.consumePhysicalFruit(session.profile :: any, session :: any, payload.fruitId)
		if ok then
			setPlayerFlying(player, session, false, 0)
			session.zoanTransformed = false
			local sAnyReset = session :: any
			sAnyReset.zoanForm = "Base"
			player:SetAttribute("ZoanForm", "Base")
			session.dirty = true
			TitleService.unlock(player, session.profile :: any, "t073")
			PlayerDataService.updateVisuals(player)
			PlayerDataService.syncClient(player)
		end
		PlayerDataService.notify(player, msg, Color3.fromRGB(192, 102, 255))

	elseif payload.action == "EraseFruit" then
		local ok, msg = LoadoutExclusivityService.eraseDevilFruit(session.profile :: any)
		if ok then
			setPlayerFlying(player, session, false, 0)
			session.zoanTransformed = false
			local sAnyReset = session :: any
			sAnyReset.zoanForm = "Base"
			player:SetAttribute("ZoanForm", "Base")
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
			if (session.profile.onboardingFunnelStep or 1) < 3 then
				session.profile.onboardingFunnelStep = 3
				TelemetryService.logFunnelStep(player, "FirstSeaOnboarding", 3, "BoughtTingenGrapple")
			end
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
		local tPrice = wpn.tarotPrice or 0
		if session.profile.verits < wpn.veritPrice then
			PlayerDataService.notify(player, string.format("Need %d V| to buy %s!", wpn.veritPrice, wpn.name), Color3.fromRGB(255, 128, 128))
			return
		end
		if tPrice > 0 and session.profile.tarots < tPrice then
			PlayerDataService.notify(player, string.format("Need %d Tarots to buy %s!", tPrice, wpn.name), Color3.fromRGB(255, 128, 128))
			return
		end
		session.profile.verits -= wpn.veritPrice
		if tPrice > 0 then
			session.profile.tarots -= tPrice
			TelemetryService.logEconomy(player, "Sink", "Tarots", tPrice, session.profile.tarots, "Shop", "weapon_" .. wpn.id)
		end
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

-- 8. 63-Island Three-Sea Quest Service (Strict Quest-Only Verits V| & Boss Tarots, Safe-Pier Proximity Auth)
Remotes.getEvent("QuestAction").OnServerEvent:Connect(function(player: Player, payload: any)
	QuestService.handleAction(player, payload, isNearQuestNpc)
end)

-- 8b. Old Neil Alembic Cauldron & Sequence Potion Ascension (Island #2 Gull-Cry Lighthouse)
Remotes.getEvent("AlchemyAction").OnServerEvent:Connect(function(player: Player, payload: any)
	PotionAlchemyService.handleAction(player, payload, function(p: Player): boolean
		local isl2 = Islands.getByIndex(PathwaySanctumConfig.SANCTUM_ISLAND_INDEX)
		return isl2 ~= nil and isNearPosition(p, isl2.center, isl2.radius + 55)
	end)
end)

-- 9. Harbor Boats (6 Tiers), Persistent Home Anchor & Island Chart Sailing (Auth-Gated)
Remotes.getEvent("HarborAction").OnServerEvent:Connect(function(player: Player, payload: any)
	if typeof(payload) ~= "table" then return end
	local session = PlayerDataService.getSession(player)
	if not session then return end

	if payload.action == "SetHomePoint" and typeof(payload.islandId) == "string" then
		local isl = Islands.getById(payload.islandId)
		if isl then
			local nearAnchor = isNearPosition(player, Islands.getDockPosition(isl), NPC_PROXIMITY_RADIUS)
				or isNearPosition(player, Islands.getHomeSpawnPosition(isl), NPC_PROXIMITY_RADIUS)
			if not nearAnchor then
				PlayerDataService.notify(player, "Move closer to the island's Home Point Anchor!", Color3.fromRGB(255, 148, 92))
				return
			end
			session.profile.homeIslandId = isl.id
			session.dirty = true
			PlayerDataService.notify(player, "HOME POINT ANCHORED: " .. isl.name .. " (Saved to DataStore!)", Color3.fromRGB(98, 232, 255))
			PlayerDataService.syncClient(player)
		end

	elseif payload.action == "SpawnBoat" and typeof(payload.islandId) == "string" then
		local boatId = if typeof(payload.boatId) == "string" then payload.boatId else "Ship_Dinghy"
		if BoatService and type(BoatService.buyVessel) == "function" and type(BoatService.spawnOwnedBoat) == "function" then
			local owned = session.profile.ownedBoats and session.profile.ownedBoats[boatId] == true
			if not owned then
				local tier = Islands.getBoatTier(boatId)
				if session.profile.ownedBoats and session.profile.ownedBoats[tier.id] == true then
					BoatService.spawnOwnedBoat(player, tier.id, payload.islandId)
					return
				end
				local ok = BoatService.buyVessel(player, tier.id)
				if not ok then
					return
				end
			end
			BoatService.spawnOwnedBoat(player, boatId, payload.islandId)
			return
		end
		local tier = Islands.getBoatTier(boatId)
		local isl = Islands.getById(payload.islandId)
		if isl then
			WorldBuilder.spawnBoat(tier.id, CFrame.new(Islands.getBoatSpawnPosition(isl)), player)
		else
			WorldBuilder.spawnBoat(payload.islandId, tier.id, player)
		end
		PlayerDataService.notify(player, "Launched " .. tier.name .. " at the dock!", Color3.fromRGB(98, 224, 255))
		PlayerDataService.syncClient(player)

	elseif payload.action == "WarpIsland" and typeof(payload.islandId) == "string" then
		-- P0 FIX: Gate WarpIsland behind out-of-combat check & short cooldown!
		if LoadoutExclusivityService.isInCombat(session :: any) then
			local rem = math.max(1, math.ceil((session.combatTagUntil or 0) - os.clock()))
			PlayerDataService.notify(player, string.format("Cannot warp while in combat (%ds remaining)!", rem), Color3.fromRGB(255, 128, 128))
			return
		end
		local now = os.clock()
		if now < (warpCooldowns[player] or 0) then
			PlayerDataService.notify(player, string.format("Warp recharging (%.1fs)!", (warpCooldowns[player] or 0) - now), Color3.fromRGB(255, 168, 92))
			return
		end
		local isl = Islands.getById(payload.islandId)
		if isl and player.Character then
			warpCooldowns[player] = now + 5.0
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
	FIRSTSEA2026 = function(_p, s)
		s.profile.verits += 10000
		s.profile.tarots += 100
		return "+10,000 Verits (V|) & +100 Tarots!"
	end,
	VERITBOOST = function(_p, s) s.profile.verits += 15000 return "+15,000 Verits (V|)!" end,
	VERITSBOOST = function(_p, s) s.profile.verits += 15000 return "+15,000 Verits (V|)!" end,
	TAROTS500 = function(_p, s) s.profile.tarots += 500 return "+500 Tarots!" end,
	LINEAGEREROLL = function(_p, s) s.profile.tarots += 100 return "+100 Tarots (Race/Lineage Reroll)!" end,
	STATRESET = function(_p, s)
		local fresh, pts = StatService.refundAll(s.profile.level, s.profile.stats)
		s.profile.stats = fresh
		s.profile.statPoints = pts + StatConfig.POINTS_PER_LEVEL
		return "Free Stat Reset applied!"
	end,
	RELICHUNTER = function(_p, s)
		s.profile.tarots += 75
		s.profile.verits += 5000
		return "+75 Tarots & +5,000 Verits (V|)!"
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
	local beforeVerits = session.profile.verits
	local beforeTarots = session.profile.tarots
	local rewardText = handler(player, session)
	local dVerits = session.profile.verits - beforeVerits
	local dTarots = session.profile.tarots - beforeTarots
	if dVerits > 0 then
		TelemetryService.logEconomy(player, "Source", "Verits", dVerits, session.profile.verits, "TimedReward", "promo_" .. code)
	end
	if dTarots > 0 then
		TelemetryService.logEconomy(player, "Source", "Tarots", dTarots, session.profile.tarots, "TimedReward", "promo_" .. code)
	end
	session.dirty = true
	TitleService.unlock(player, session.profile :: any, "t072")
	PlayerDataService.applyDerivedStats(player, true)
	applyExtraEquipmentStats(player, session)
	PlayerDataService.notify(player, "CODE REDEEMED (" .. code .. "): " .. rewardText, Color3.fromRGB(102, 238, 162))
	PlayerDataService.syncClient(player)
end)

-- 10b. Blox Fruits & King Legacy Feature Actions (Passives #20, Lineages #21, Aura Colors #22, Daily #49, Conqueror #31, FlashStep #6)
local conquerorCooldowns: { [Player]: number } = {}
local flashStepCooldowns: { [Player]: number } = {}
Players.PlayerRemoving:Connect(function(leaving: Player)
	warpCooldowns[leaving] = nil
	conquerorCooldowns[leaving] = nil
	flashStepCooldowns[leaving] = nil
	PathwayDivinerService.cleanupPlayer(leaving)
	PotionAlchemyService.cleanupPlayer(leaving)
	QuestService.cleanupPlayer(leaving)
end)

Remotes.getEvent("FeatureAction").OnServerEvent:Connect(function(player: Player, payload: any)
	if typeof(payload) ~= "table" then return end
	local session = PlayerDataService.getSession(player)
	if not session then return end
	local p = session.profile :: any
	local action = payload.action
	local now = os.clock()

	if action == "ConquerorBurst" or action == "FlashStep" or action == "ToggleZoanForm" or action == "RaceActive" then
		if not AbilityCooldownService.checkRateLimit(player) then
			return
		end
	end

	local function getFeatSuppPenalty(): number
		if AbilityCooldownService.isDeveloperExempt(player) then
			return 0
		end
		local okS, sup = pcall(PresenceSuppressionService.evaluateForPlayer, player, PlayerDataService.getAllSessions())
		if okS and sup and sup.active then
			return tonumber(sup.cooldownPenalty) or 0
		end
		return 0
	end

	if action == "ConquerorBurst" then
		-- #31 Conqueror's Aura Shockwave (H) — gated at Level 50+ or unlocked
		if session.profile.level < CombatConfig.CONQUEROR_UNLOCK_LEVEL and p.conquerorUnlocked ~= true then
			PlayerDataService.notify(player, string.format("Conqueror's Aura unlocks at Lv.%d!", CombatConfig.CONQUEROR_UNLOCK_LEVEL), Color3.fromRGB(255, 168, 92))
			return
		end
		local allowed, rem = AbilityCooldownService.canStart(player, "Footwork_Conqueror")
		if not allowed then
			if rem > 0 then
				PlayerDataService.notify(player, string.format("Conqueror's Aura recharging (%.1fs)", rem), Color3.fromRGB(255, 168, 92))
			end
			return
		end
		if session.energy < CombatConfig.CONQUEROR_ENERGY_COST then return end
		if not AbilityCooldownService.beginUse(player, "Footwork_Conqueror") then return end
		session.energy -= CombatConfig.CONQUEROR_ENERGY_COST
		local effConqCd = CooldownCalculator.ComputeEffectiveCooldown({
			baseCooldown = CombatConfig.CONQUEROR_COOLDOWN_SEC,
			suppressionPenalty = getFeatSuppPenalty(),
			isUltimate = true,
		})
		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if hrp then
			local derived = StatConfig.computeDerived(session.profile.stats)
			-- P1 FIX: Scaled Conqueror's Haki damage * hakiArmorPierce + Boss 0.35x stagger & 30s CC immunity ICD
			local conqDmg = (45 + session.profile.level * 2.1) * (1 + derived.hakiArmorPierce)
			EnemyAIServer.fireCombatFeedbackNearby(hrp.Position, CombatConfig.SPATIAL_VFX_RADIUS, {
				kind = "ImpactBurst",
				position = hrp.Position,
				radius = 55,
				color = Color3.fromRGB(186, 48, 255),
			}, { player })
			local stunned = 0
			for _, enemy in ipairs(findEnemiesInRadius(hrp.Position, CombatConfig.CONQUEROR_RADIUS)) do
				if enemy.isBoss then
					if now >= (enemy.ccImmuneUntil or 0) then
						enemy.staggeredUntil = now + CombatConfig.CONQUEROR_STAGGER_SEC * CombatConfig.CONQUEROR_BOSS_STAGGER_MULT
						enemy.ccImmuneUntil = now + CombatConfig.CONQUEROR_BOSS_CC_ICD_SEC
					end
				else
					enemy.staggeredUntil = now + CombatConfig.CONQUEROR_STAGGER_SEC
				end
				EnemyAIServer.damageEnemy(enemy, player, conqDmg, "melee:combat", true, "CONQUEROR!")
				stunned += 1
			end
			for _, pvpTarget in ipairs(findPvpTargetsInRadius(player, hrp.Position, CombatConfig.CONQUEROR_RADIUS)) do
				if applyPvpDamage(player, pvpTarget, conqDmg, "melee:combat", true, false, "CONQUEROR!", true) then
					stunned += 1
				end
			end
			if stunned > 0 then
				LoadoutExclusivityService.tagCombat(session :: any)
			end
			PlayerDataService.notify(player, string.format("CONQUEROR'S AURA BURST! (%d foes overwhelmed)", stunned), Color3.fromRGB(212, 132, 255))
		end
		local conqEnd = AbilityCooldownService.commitPostUse(player, "Footwork_Conqueror", effConqCd)
		conquerorCooldowns[player] = if conqEnd > 0 then (now + effConqCd) else 0
		PlayerDataService.syncClient(player)

	elseif action == "FlashStep" and typeof(payload.targetPos) == "Vector3" then
		-- #6 Flash-Step (Soru / T) with unlock gate, raycast wall-clamp & ocean check
		if session.profile.flashStepUnlocked ~= true then
			PlayerDataService.notify(player, "Learn Flash-Step [T] (100,000 V|) behind Island #3's Boiler Wall!", Color3.fromRGB(255, 168, 92))
			return
		end
		if session.energy < CombatConfig.FLASH_STEP_ENERGY_COST then return end
		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not hrp then return end
		if not AbilityCooldownService.beginUse(player, "Footwork_FlashStep") then return end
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

		local fsAgg = EquipmentStatAggregator.recalculate(session.profile, nil)
		session.energy -= CombatConfig.FLASH_STEP_ENERGY_COST
		local effFsCd = CooldownCalculator.ComputeEffectiveCooldown({
			baseCooldown = CombatConfig.FLASH_STEP_COOLDOWN_SEC,
			flatReductionSeconds = math.max(0, -fsAgg.flashStepCdDelta),
			suppressionPenalty = getFeatSuppPenalty(),
			overrideFloorSec = 1.5,
		})
		EnemyAIServer.fireCombatFeedbackNearby(hrp.Position, CombatConfig.SPATIAL_VFX_RADIUS, { kind = "DodgeFlash", position = hrp.Position }, { player })
		char:PivotTo(CFrame.new(dest, dest + hrp.CFrame.LookVector))
		EnemyAIServer.fireCombatFeedbackNearby(dest, CombatConfig.SPATIAL_VFX_RADIUS, { kind = "DodgeFlash", position = dest }, { player })
		local fsEnd = AbilityCooldownService.commitPostUse(player, "Footwork_FlashStep", effFsCd)
		flashStepCooldowns[player] = if fsEnd > 0 then (now + effFsCd) else 0
		PlayerDataService.syncClient(player)

	elseif action == "LearnFlashStep" then
		if not isNearIslandArea(player, 3) then
			PlayerDataService.notify(player, "Visit behind the Boiler Wall on Island #3 Ironclad Smog-Foundry to learn Flash-Step [T]!", Color3.fromRGB(255, 182, 92))
			return
		end
		if session.profile.flashStepUnlocked == true then
			PlayerDataService.notify(player, "Flash-Step [T] is already unlocked!", Color3.fromRGB(168, 224, 255))
			return
		end
		local cost = 100000
		if session.profile.verits < cost then
			PlayerDataService.notify(player, "Need 100,000 V| to learn Flash-Step [T]!", Color3.fromRGB(255, 128, 128))
			return
		end
		session.profile.verits -= cost
		session.profile.flashStepUnlocked = true
		session.dirty = true
		TelemetryService.logEconomy(player, "Sink", "Verits", cost, session.profile.verits, "Shop", "learn_flash_step")
		PlayerDataService.notify(player, "FLASH-STEP [T] UNLOCKED! Press [T] to blink toward your aim!", Color3.fromRGB(112, 245, 198))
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
		if not AbilityCooldownService.beginUse(player, "Footwork_ZoanTransform") then return end
		sAny.zoanForm = targetForm
		session.zoanTransformed = (targetForm ~= "Base")
		ZoanRigBuilder.applyTransformation(char, f.id, targetForm :: any)
		AbilityCooldownService.commitPostUse(player, "Footwork_ZoanTransform", CooldownConfig.ZOAN_TOGGLE_BASE_CD)
		PlayerDataService.notify(player, string.format("%s FORM: %s", string.upper(f.name), targetForm), f.accentColor)
		PlayerDataService.syncClient(player)

	elseif action == "RaceActive" then
		-- Sea 2+ Race Active [U] (kept separate from Desktop Zoan [Y])
		if (session.profile.currentSeaId or 1) < CooldownConfig.RACE_ACTIVE_SEA_REQ then
			PlayerDataService.notify(player, "Race Active [U] unlocks in the Second Sea (Lv 1,850+)!", Color3.fromRGB(214, 178, 92))
			return
		end
		local allowed, rem = AbilityCooldownService.canStart(player, "Footwork_RaceActive")
		if not allowed then
			if rem > 0 then
				PlayerDataService.notify(player, string.format("Race Active [U] recharging (%.1fs)", rem), Color3.fromRGB(214, 178, 92))
			end
			return
		end
		if not AbilityCooldownService.beginUse(player, "Footwork_RaceActive") then return end
		local rId = p.raceId or p.lineageId or "mortal_vanguard"
		local rDef = RaceRegistry.get(rId)
		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if hrp then
			EnemyAIServer.fireCombatFeedbackNearby(hrp.Position, CombatConfig.SPATIAL_VFX_RADIUS, {
				kind = "ImpactBurst",
				position = hrp.Position,
				radius = 28,
				color = if rDef then rDef.color else Color3.fromRGB(214, 186, 98),
			}, { player })
		end
		local effRaceCd = CooldownCalculator.ComputeEffectiveCooldown({
			baseCooldown = CooldownConfig.RACE_ACTIVE_BASE_CD,
			suppressionPenalty = getFeatSuppPenalty(),
			isUltimate = true,
		})
		AbilityCooldownService.commitPostUse(player, "Footwork_RaceActive", effRaceCd)
		PlayerDataService.notify(player, string.format("%s V%d ACTIVE BURST!", string.upper(if rDef then rDef.name else rId), p.raceVersion or 1), if rDef then rDef.color else Color3.fromRGB(214, 186, 98))
		PlayerDataService.syncClient(player)

	elseif action == "SaveSettings" then
		if typeof(payload.mobileUiScale) == "number" then
			p.mobileUiScale = math.clamp(payload.mobileUiScale, 0.75, 1.25)
		end
		if typeof(payload.fastMode) == "boolean" then
			p.fastMode = payload.fastMode
		end
		if typeof(payload.uiTheme) == "string" then
			p.uiTheme = ProfileSchema_v2.sanitizeUiTheme(payload.uiTheme)
		end
		if payload.controllerSkillMode ~= nil then
			p.controllerSkillMode = GamepadComfortConfig.sanitizeSkillMode(payload.controllerSkillMode)
		end
		if payload.controllerAssistMode ~= nil then
			p.controllerAssistMode = GamepadComfortConfig.sanitizeAssistMode(payload.controllerAssistMode)
		end
		if payload.hapticStrength ~= nil then
			p.hapticStrength = GamepadComfortConfig.sanitizeHapticStrength(payload.hapticStrength)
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
		applyExtraEquipmentStats(player, session)
		PlayerDataService.notify(player, "ROLLED PASSIVE: " .. (if def then def.name else pickId) .. "!", if def then def.color else Color3.new(1, 1, 1))
		PlayerDataService.syncClient(player)

	elseif action == "RollLineage" then
		-- 8 Equal-Odds First-Sea Races (150 Tarots)
		local cost = RaceRegistry.REROLL_TAROT_COST
		if session.profile.tarots < cost then
			PlayerDataService.notify(player, string.format("Need %d Tarots to reroll Race!", cost), Color3.fromRGB(255, 132, 132))
			return
		end
		session.profile.tarots -= cost
		local picked = RaceRegistry.rollEqualOdds(p.raceId or p.lineageId)
		p.lineageId = picked.id
		p.raceId = picked.id
		p.lineageTier = math.max(1, p.lineageTier or 1)
		p.raceVersion = math.max(1, p.raceVersion or 1)
		TelemetryService.logEconomy(player, "Sink", "Tarots", cost, session.profile.tarots, "Shop", "race_roll_" .. picked.id)
		session.dirty = true
		syncSwimBonusAttr(player, session)
		PlayerDataService.applyDerivedStats(player, false)
		applyExtraEquipmentStats(player, session)
		PlayerDataService.updateVisuals(player)
		PlayerDataService.notify(player, string.format("RACE AWAKENED: %s (1/8 · V%d)!", picked.name, p.raceVersion), picked.color)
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

	elseif action == "BuyObservation" then
		-- Island #5 Observation Haki Master (Fake Library Wall, 750,000 V|)
		if session.profile.observationUnlocked then
			PlayerDataService.notify(player, "Observation Haki (K) is already unlocked!", Color3.fromRGB(128, 224, 255))
			return
		end
		local obsCost = 750000
		if session.profile.verits < obsCost then
			PlayerDataService.notify(player, "Need 750,000 V| to learn Observation Haki (K)!", Color3.fromRGB(255, 128, 128))
			return
		end
		session.profile.verits -= obsCost
		session.profile.observationUnlocked = true
		session.instinctDodges = CombatConfig.INSTINCT_MAX_DODGES
		session.dirty = true
		TitleService.unlock(player, session.profile :: any, "t026")
		PlayerDataService.notify(player, "OBSERVATION HAKI (K) UNLOCKED! Title #026 earned.", Color3.fromRGB(128, 224, 255))
		PlayerDataService.syncClient(player)

	elseif action == "BuyBlackMarket" and typeof(payload.itemId) == "string" then
		-- Phenomenon #21 Floating Black-Market Bazaar (Days 0, 5, 10, 15, Safe Zone)
		local snap = PhenomenaClockService.getSnapshot()
		if snap.activePhenomenonId ~= "floating_bazaar" then
			PlayerDataService.notify(player, "Floating Black-Market Bazaar (#21) is currently vaulted! Returns on Days 0, 5, 10, 15.", Color3.fromRGB(255, 186, 92))
			return
		end
		local bazaarPos = snap.activePhenomenonCenter or Vector3.new(0, 0, 30000)
		if not isNearPosition(player, bazaarPos, 210) then
			PlayerDataService.notify(player, "Visit the Floating Black-Market Bazaar (#21) to purchase auction wares!", Color3.fromRGB(255, 168, 92))
			return
		end
		local catalog: { [string]: { name: string, verits: number, tarots: number, aura: number?, addTarots: number?, xp: number?, mastery: number?, refundStats: boolean?, relicId: string? } } = {
			aura_cask = { name = "Condensed Aura Cask", verits = 120000, tarots = 0, aura = 18000 },
			tarot_bundle = { name = "Ciphered Tarot Pack", verits = 250000, tarots = 0, addTarots = 120 },
			xp_catalyst = { name = "Astrolabe Chronicle", verits = 85000, tarots = 0, xp = 25000 },
			mastery_scroll = { name = "Savant's Practice Scroll", verits = 0, tarots = 200, mastery = 30 },
			stat_tome = { name = "Scholar's Refund Tome", verits = 0, tarots = 350, refundStats = true },
			relic_blasphemy_monocle = { name = "Blasphemy Monocle Shard (0-08)", verits = 0, tarots = 350, relicId = "relic_blasphemy_monocle" },
			relic_alzuhod_quill = { name = "Quill of Alzuhod Replica (0-05)", verits = 0, tarots = 350, relicId = "relic_alzuhod_quill" },
		}
		local item = catalog[payload.itemId]
		if not item then
			PlayerDataService.notify(player, "Unknown Black-Market item.", Color3.fromRGB(255, 128, 128))
			return
		end
		if item.relicId then
			p.ownedArtifacts = p.ownedArtifacts or {}
			if p.ownedArtifacts[item.relicId] then
				PlayerDataService.notify(player, item.name .. " is already owned!", Color3.fromRGB(168, 224, 184))
				return
			end
		end
		if item.verits > 0 and session.profile.verits < item.verits then
			PlayerDataService.notify(player, string.format("Need %d V| for %s!", item.verits, item.name), Color3.fromRGB(255, 128, 128))
			return
		end
		if item.tarots > 0 and session.profile.tarots < item.tarots then
			PlayerDataService.notify(player, string.format("Need %d Tarots for %s!", item.tarots, item.name), Color3.fromRGB(255, 128, 128))
			return
		end
		session.profile.verits -= item.verits
		session.profile.tarots -= item.tarots
		if item.aura then
			session.profile.aura += item.aura
		end
		if item.addTarots then
			session.profile.tarots += item.addTarots
		end
		if item.xp then
			session.profile.xp += item.xp
			while session.profile.level < StatConfig.MAX_LEVEL and session.profile.xp >= StatConfig.getXpForNextLevel(session.profile.level) do
				session.profile.xp -= StatConfig.getXpForNextLevel(session.profile.level)
				session.profile.level += 1
				session.profile.statPoints += StatConfig.POINTS_PER_LEVEL
			end
		end
		if item.mastery then
			local mKey = "melee:" .. CombatStyleRegistry.get(session.profile.activeCombatStyleId).id
			if session.activeHotbarSlot == 2 and session.profile.activeDevilFruitId then
				mKey = "fruit:" .. session.profile.activeDevilFruitId
			elseif session.activeHotbarSlot == 3 then
				mKey = "weapon:" .. session.profile.equippedWeapon
			elseif session.activeHotbarSlot == 4 and session.profile.activePathwayId then
				mKey = "pathway:" .. session.profile.activePathwayId
			end
			local seaId = session.profile.currentSeaId or 1
			local newMastery = MasteryConfig.clampMasteryForSea((session.profile.masteryArchive[mKey] or 1) + item.mastery, seaId)
			session.profile.masteryArchive[mKey] = newMastery
			if string.sub(mKey, 1, 8) == "pathway:" and session.profile.activePathwayId then
				session.profile.pathwaySequence = PathwayRegistry.getSequenceFromMastery(newMastery, session.profile.demigodUnlocked == true, seaId)
			end
		end
		if item.refundStats then
			local fresh, pts = StatService.refundAll(session.profile.level, session.profile.stats)
			session.profile.stats = fresh
			session.profile.statPoints = pts + StatConfig.POINTS_PER_LEVEL
			PlayerDataService.applyDerivedStats(player, false)
			applyExtraEquipmentStats(player, session)
		end
		if item.relicId then
			p.ownedArtifacts = p.ownedArtifacts or {}
			p.ownedArtifacts[item.relicId] = true
			p.activeArtifactId = item.relicId
			applyExtraEquipmentStats(player, session)
			PlayerDataService.notify(player, "SEALED RELIC ACQUIRED & EQUIPPED: " .. item.name .. "!", Color3.fromRGB(214, 186, 98))
		end
		session.dirty = true
		PlayerDataService.notify(player, "BLACK-MARKET PURCHASE: " .. item.name .. "!", Color3.fromRGB(255, 212, 92))
		PlayerDataService.syncClient(player)

	elseif action == "ClaimPhenomenonVault" then
		-- Phenomena #23 Boiling Salt-Flats, #25 Aurora Ice-Ribbon, #26 Grand Clock of Chronos
		local snap = PhenomenaClockService.getSnapshot()
		local rewards: { [string]: { tarots: number, verits: number, aura: number, label: string } } = {
			boiling_salt_flats = { tarots = 150, verits = 65000, aura = 15000, label = "Salt-Flat Tarot Vault" },
			aurora_ice_ribbon = { tarots = 225, verits = 110000, aura = 25000, label = "Aurora Sky-Cache" },
			grand_clock_chronos = { tarots = 350, verits = 200000, aura = 45000, label = "Chronos Apex Clocktower Vault" },
		}
		local phId = snap.activePhenomenonId
		local rew = if phId then rewards[phId] else nil
		if not rew or not snap.activePhenomenonCenter then
			PlayerDataService.notify(player, "No vaulted Phenomenon Reward (#23/#25/#26) is currently open!", Color3.fromRGB(255, 186, 92))
			return
		end
		if not isNearPosition(player, snap.activePhenomenonCenter, 240) then
			PlayerDataService.notify(player, "Travel to " .. (snap.activePhenomenonName or "the active Phenomenon") .. " to claim its Vault!", Color3.fromRGB(255, 168, 92))
			return
		end
		local dayKey = math.floor(Workspace:GetServerTimeNow() / 2400)
		if p.lastPhenomenonVaultDay == dayKey then
			PlayerDataService.notify(player, "You have already claimed today's Phenomenon Vault!", Color3.fromRGB(255, 186, 92))
			return
		end
		p.lastPhenomenonVaultDay = dayKey
		session.profile.tarots += rew.tarots
		session.profile.verits += rew.verits
		session.profile.aura += rew.aura
		session.dirty = true
		PlayerDataService.notify(player, string.format("%s CLAIMED! +%d Tarots, +%d V|, +%d Aura!", string.upper(rew.label), rew.tarots, rew.verits, rew.aura), Color3.fromRGB(255, 224, 96))
		PlayerDataService.syncClient(player)
	end
end)

-- 10b. First-Sea Combat Style Trainers (Starter #1 + 6 Tier-1 Styles, Verits V| ONLY)
Remotes.getEvent("CombatStyleAction").OnServerEvent:Connect(function(player: Player, payload: any)
	if typeof(payload) ~= "table" or typeof(payload.action) ~= "string" or typeof(payload.styleId) ~= "string" then return end
	local session = PlayerDataService.getSession(player)
	if not session then return end
	local styleDef = CombatStyleRegistry.BY_ID[payload.styleId]
	if not styleDef then return end
	if styleDef.lockedInSea1 then
		PlayerDataService.notify(player, styleDef.name .. " unlocks in the Sea 2/3 Horizon!", Color3.fromRGB(255, 178, 96))
		return
	end

	if payload.action == "Buy" then
		if session.profile.ownedCombatStyles[styleDef.id] then return end
		if not isNearIslandArea(player, styleDef.trainerIsland) then
			PlayerDataService.notify(player, string.format("Visit the style trainer on Island #%d to learn %s!", styleDef.trainerIsland, styleDef.name), Color3.fromRGB(255, 182, 92))
			return
		end
		if styleDef.prereqStyleId and styleDef.prereqMastery > 0 then
			local prereqMas = session.profile.masteryArchive["melee:" .. styleDef.prereqStyleId] or 0
			if prereqMas < styleDef.prereqMastery then
				local prereqDef = CombatStyleRegistry.get(styleDef.prereqStyleId)
				PlayerDataService.notify(player, string.format("Need %s Mastery Lv %d first (currently Lv %d)!", prereqDef.name, styleDef.prereqMastery, prereqMas), Color3.fromRGB(255, 152, 96))
				return
			end
		end
		if session.profile.verits < styleDef.veritPrice then
			PlayerDataService.notify(player, string.format("Need %d V| to learn %s!", styleDef.veritPrice, styleDef.name), Color3.fromRGB(255, 128, 128))
			return
		end
		if styleDef.veritPrice > 0 then
			session.profile.verits -= styleDef.veritPrice
			TelemetryService.logEconomy(player, "Sink", "Verits", styleDef.veritPrice, session.profile.verits, "Shop", "style_" .. styleDef.id)
		end
		session.profile.ownedCombatStyles[styleDef.id] = true
		session.profile.masteryArchive["melee:" .. styleDef.id] = math.max(1, session.profile.masteryArchive["melee:" .. styleDef.id] or 1)
		session.profile.activeCombatStyleId = styleDef.id
		session.dirty = true
		PlayerDataService.notify(player, "Learned & Equipped " .. styleDef.name .. "!", styleDef.accentColor)
		PlayerDataService.syncClient(player)
	elseif payload.action == "Equip" then
		if not session.profile.ownedCombatStyles[styleDef.id] then
			PlayerDataService.notify(player, "You have not learned " .. styleDef.name .. " yet.", Color3.fromRGB(255, 152, 96))
			return
		end
		if LoadoutExclusivityService.isInCombat(session :: any) then
			PlayerDataService.notify(player, "Leave combat before switching Fighting Style!", Color3.fromRGB(255, 128, 128))
			return
		end
		if not (isNearIslandArea(player, 0) or isNearIslandArea(player, styleDef.trainerIsland)) then
			PlayerDataService.notify(player, string.format("Visit #0 Sanctuary or Island #%d trainer to swap Fighting Style!", styleDef.trainerIsland), Color3.fromRGB(255, 182, 92))
			return
		end
		session.profile.activeCombatStyleId = styleDef.id
		session.dirty = true
		PlayerDataService.notify(player, "Equipped Fighting Style: " .. styleDef.name .. "!", styleDef.accentColor)
		PlayerDataService.syncClient(player)
	end
end)

-- 10c. Deterministic #3 Smog-Foundry Blacksmith Star-Tempering (100% Success, Zero Break)
Remotes.getEvent("BlacksmithAction").OnServerEvent:Connect(function(player: Player, payload: any)
	if typeof(payload) ~= "table" or typeof(payload.action) ~= "string" then return end
	local session = PlayerDataService.getSession(player)
	if not session then return end

	if payload.action == "TemperWeapon" then
		if typeof(payload.weaponId) ~= "string" then return end
		local wid = payload.weaponId
		local isOwned = (session.profile.ownedWeapons[wid] == true)
			or (wid == TingenHarborGrapple.id and session.profile.ownedGrapple == true)
		if not isOwned then
			PlayerDataService.notify(player, "You do not own this weapon.", Color3.fromRGB(255, 130, 120))
			return
		end
		if not isNearIslandArea(player, 3) then
			PlayerDataService.notify(player, "Visit the Foundry Master Blacksmith on Island #3 Ironclad Smog-Foundry!", Color3.fromRGB(255, 182, 92))
			return
		end
		local seaId = session.profile.currentSeaId or 1
		local cap = MasteryConfig.getWeaponTemperCap(seaId)
		local currentStar = session.profile.weaponTemperLevel[wid] or 0
		local nextStar = currentStar + 1
		if nextStar > cap then
			PlayerDataService.notify(player, string.format("Already tempered to max +%d for Sea %d!", cap, seaId), Color3.fromRGB(255, 196, 92))
			return
		end
		local recipe = MasteryConfig.getTemperRecipe(nextStar)
		if not recipe then return end
		local curMas = (session.profile.masteryArchive and session.profile.masteryArchive["weapon:" .. wid]) or 1
		if curMas < recipe.masteryReq then
			PlayerDataService.notify(player, string.format("Need Weapon Mastery %d for +%d temper! (Current: %d)", recipe.masteryReq, nextStar, curMas), Color3.fromRGB(255, 168, 92))
			return
		end
		if session.profile.verits < recipe.verits or session.profile.tarots < recipe.tarots then
			PlayerDataService.notify(player, string.format("Need %d V| & %d Tarots for +%d temper!", recipe.verits, recipe.tarots, nextStar), Color3.fromRGB(255, 128, 128))
			return
		end
		if recipe.verits > 0 then
			session.profile.verits -= recipe.verits
			TelemetryService.logEconomy(player, "Sink", "Verits", recipe.verits, session.profile.verits, "Shop", "temper_" .. wid .. "_" .. tostring(nextStar))
		end
		if recipe.tarots > 0 then
			session.profile.tarots -= recipe.tarots
			TelemetryService.logEconomy(player, "Sink", "Tarots", recipe.tarots, session.profile.tarots, "Shop", "temper_" .. wid .. "_" .. tostring(nextStar))
		end
		session.profile.weaponTemperLevel[wid] = nextStar
		session.dirty = true
		local dispName = if wid == TingenHarborGrapple.id
			then "Tingen Harbor Grapple"
			elseif WeaponsCatalog.WEAPONS[wid]
			then WeaponsCatalog.WEAPONS[wid].name
			else wid
		PlayerDataService.notify(player, string.format("STAR-TEMPERED %s -> +%d! (+%d%% DMG, 100%% success)", dispName, nextStar, recipe.bonusPct), Color3.fromRGB(255, 206, 96))
		PlayerDataService.syncClient(player)
	end
end)

-- 10d. Checkpoint 3: 8 Equal-Odds Races (150 Tarots), V1 Ornament Toggle & 12 Sealed Artifacts
Remotes.getEvent("RaceArtifactAction").OnServerEvent:Connect(function(player: Player, payload: any)
	if typeof(payload) ~= "table" or typeof(payload.action) ~= "string" then return end
	local session = PlayerDataService.getSession(player)
	if not session then return end
	local p = session.profile :: any
	local action = payload.action

	if action == "RollRace" then
		local cost = RaceRegistry.REROLL_TAROT_COST
		if session.profile.tarots < cost then
			PlayerDataService.notify(player, string.format("Need %d Tarots to reroll Race!", cost), Color3.fromRGB(255, 132, 132))
			return
		end
		session.profile.tarots -= cost
		local picked = RaceRegistry.rollEqualOdds(p.raceId or p.lineageId)
		p.raceId = picked.id
		p.lineageId = picked.id
		p.raceVersion = math.max(1, p.raceVersion or 1)
		p.lineageTier = math.max(1, p.lineageTier or 1)
		TelemetryService.logEconomy(player, "Sink", "Tarots", cost, session.profile.tarots, "Shop", "race_roll_" .. picked.id)
		session.dirty = true
		syncSwimBonusAttr(player, session)
		PlayerDataService.applyDerivedStats(player, false)
		applyExtraEquipmentStats(player, session)
		PlayerDataService.updateVisuals(player)
		PlayerDataService.notify(player, string.format("RACE AWAKENED: %s (1/8 · V%d)!", picked.name, p.raceVersion), picked.color)
		PlayerDataService.syncClient(player)

	elseif action == "ToggleOrnament" then
		p.showRaceOrnament = not (p.showRaceOrnament ~= false)
		session.dirty = true
		PlayerDataService.updateVisuals(player)
		PlayerDataService.notify(player, if p.showRaceOrnament then "V1 Race Ornament: VISIBLE" else "V1 Race Ornament: HIDDEN", Color3.fromRGB(204, 214, 232))
		PlayerDataService.syncClient(player)

	elseif action == "BuyArtifact" and typeof(payload.artifactId) == "string" then
		local def = SealedArtifactRegistry.get(payload.artifactId)
		if not def or def.sourceType ~= "BossOrBazaar" or (def.bazaarTarotPrice or 0) <= 0 then
			PlayerDataService.notify(player, "That Sealed Relic drops strictly from its Island Boss (Pity 8)!", Color3.fromRGB(255, 168, 92))
			return
		end
		local snap = PhenomenaClockService.getSnapshot()
		if snap.activePhenomenonId ~= "floating_bazaar" then
			PlayerDataService.notify(player, "Bazaar Sealed Relics can only be bought while #21 Floating Bazaar is active!", Color3.fromRGB(255, 168, 92))
			return
		end
		local bazaarPos = snap.activePhenomenonCenter or Vector3.new(0, 0, 30000)
		if not isNearPosition(player, bazaarPos, 240) then
			PlayerDataService.notify(player, "Travel to #21 Floating Bazaar to purchase this Sealed Relic!", Color3.fromRGB(255, 168, 92))
			return
		end
		p.ownedArtifacts = p.ownedArtifacts or {}
		if p.ownedArtifacts[def.id] then
			PlayerDataService.notify(player, def.name .. " is already owned — click Equip!", Color3.fromRGB(168, 224, 184))
			return
		end
		if session.profile.tarots < def.bazaarTarotPrice then
			PlayerDataService.notify(player, string.format("Need %d Tarots for %s!", def.bazaarTarotPrice, def.name), Color3.fromRGB(255, 132, 132))
			return
		end
		session.profile.tarots -= def.bazaarTarotPrice
		p.ownedArtifacts[def.id] = true
		p.activeArtifactId = def.id
		TelemetryService.logEconomy(player, "Sink", "Tarots", def.bazaarTarotPrice, session.profile.tarots, "Shop", "artifact_" .. def.id)
		session.dirty = true
		applyExtraEquipmentStats(player, session)
		PlayerDataService.notify(player, "SEALED RELIC ACQUIRED & EQUIPPED: " .. def.name .. "!", def.accentColor)
		PlayerDataService.syncClient(player)

	elseif action == "EquipArtifact" and typeof(payload.artifactId) == "string" then
		local def = SealedArtifactRegistry.get(payload.artifactId)
		p.ownedArtifacts = p.ownedArtifacts or {}
		if not def or not p.ownedArtifacts[def.id] then
			PlayerDataService.notify(player, "You do not own that Sealed Relic yet.", Color3.fromRGB(255, 132, 132))
			return
		end
		p.activeArtifactId = def.id
		session.dirty = true
		applyExtraEquipmentStats(player, session)
		PlayerDataService.notify(player, "EQUIPPED SEALED RELIC: " .. def.name, def.accentColor)
		PlayerDataService.syncClient(player)

	elseif action == "UnequipArtifact" then
		p.activeArtifactId = nil
		session.dirty = true
		applyExtraEquipmentStats(player, session)
		PlayerDataService.notify(player, "Sealed Relic unequipped.", Color3.fromRGB(196, 204, 218))
		PlayerDataService.syncClient(player)
	end
end)

-- 10c. CP3B Item Compendium Actions (Accessories, Phial Sips, Salt Digestion Buff, 7 Special Items, Bazaar Relics)
local phialSipCooldowns: { [Player]: number } = {}
Remotes.getEvent("ItemAction").OnServerEvent:Connect(function(player: Player, payload: any)
	if typeof(payload) ~= "table" or typeof(payload.action) ~= "string" then return end
	local session = PlayerDataService.getSession(player)
	if not session then return end
	local p = session.profile :: any
	local action = payload.action
	local now = os.clock()

	if action == "EquipAccessory" and typeof(payload.accessoryId) == "string" then
		local bAcc = BossAccessoryRegistry.get(payload.accessoryId)
		local lAcc = if not bAcc then AccessoriesAndPassives.getAccessory(payload.accessoryId) else nil
		p.ownedAccessories = p.ownedAccessories or {}
		if (not bAcc and not lAcc) or not p.ownedAccessories[payload.accessoryId] then
			PlayerDataService.notify(player, "You do not own that Boss Accessory yet.", Color3.fromRGB(255, 132, 132))
			return
		end
		p.equippedAccessoryId = payload.accessoryId
		session.dirty = true
		applyExtraEquipmentStats(player, session)
		PlayerDataService.updateVisuals(player)
		local accName = if bAcc then bAcc.name elseif lAcc then lAcc.name else payload.accessoryId
		PlayerDataService.notify(player, "EQUIPPED ACCESSORY: " .. accName, if bAcc then bAcc.accentColor else Color3.fromRGB(212, 186, 98))
		PlayerDataService.syncClient(player)

	elseif action == "UnequipAccessory" then
		p.equippedAccessoryId = nil
		session.dirty = true
		applyExtraEquipmentStats(player, session)
		PlayerDataService.updateVisuals(player)
		PlayerDataService.notify(player, "Boss Accessory unequipped.", Color3.fromRGB(196, 204, 218))
		PlayerDataService.syncClient(player)

	elseif action == "SipPhial" and typeof(payload.reagentId) == "string" then
		if LoadoutExclusivityService.isInCombat(session :: any) then
			PlayerDataService.notify(player, "Cannot sip a Spirit Phial while in combat!", Color3.fromRGB(255, 132, 132))
			return
		end
		local cdUntil = phialSipCooldowns[player] or 0
		if now < cdUntil then
			PlayerDataService.notify(player, string.format("Phial sip on cooldown (%.1fs left).", cdUntil - now), Color3.fromRGB(255, 186, 92))
			return
		end
		local sipRates: { [string]: number } = {
			SpiritEtherPhial_S1 = 0.50,
			BacklundAetherPhial_S2 = 0.75,
			SefirahStarPhial_S3 = 1.00,
		}
		local pct = sipRates[payload.reagentId]
		if not pct then return end
		p.alchemyReagents = p.alchemyReagents or {}
		local have = p.alchemyReagents[payload.reagentId] or 0
		if have < 1 then
			PlayerDataService.notify(player, "No " .. PotionRegistry.getReagentDisplayName(payload.reagentId) .. " available!", Color3.fromRGB(255, 132, 132))
			return
		end
		p.alchemyReagents[payload.reagentId] = if have - 1 > 0 then have - 1 else nil
		phialSipCooldowns[player] = now + PotionRegistry.PHIAL_SIP_COOLDOWN_SEC
		session.energy = math.min(session.maxEnergy, session.energy + session.maxEnergy * pct)
		session.dirty = true
		PlayerDataService.notify(player, string.format("Phial Sipped! +%d%% Blue Energy (30s CD).", math.floor(pct * 100)), Color3.fromRGB(112, 204, 224))
		PlayerDataService.syncClient(player)

	elseif action == "ConsumeSaltBuff" and typeof(payload.reagentId) == "string" then
		local saltSpecs: { [string]: { qty: number, bonus: number, sec: number } } = {
			TarotSalt_S1 = { qty = 2, bonus = 0.15, sec = 900 },
			QuicksilverTarotSalt_S2 = { qty = 2, bonus = 0.20, sec = 1200 },
			AstralAmbrosia_S3 = { qty = 1, bonus = 0.25, sec = 1500 },
		}
		local spec = saltSpecs[payload.reagentId]
		if not spec then return end
		p.alchemyReagents = p.alchemyReagents or {}
		local have = p.alchemyReagents[payload.reagentId] or 0
		if have < spec.qty then
			PlayerDataService.notify(player, string.format("Need %dx %s for Digestion Buff!", spec.qty, PotionRegistry.getReagentDisplayName(payload.reagentId)), Color3.fromRGB(255, 132, 132))
			return
		end
		p.alchemyReagents[payload.reagentId] = if have - spec.qty > 0 then have - spec.qty else nil
		p.digestionBuffBonusPct = spec.bonus
		p.digestionBuffExpiresAt = os.time() + spec.sec
		session.dirty = true
		PlayerDataService.notify(player, string.format("Digestion Buff Active: +%d%% for %dm!", math.floor(spec.bonus * 100), math.floor(spec.sec / 60)), Color3.fromRGB(214, 186, 92))
		PlayerDataService.syncClient(player)

	elseif action == "UseSpecialItem" and typeof(payload.itemId) == "string" then
		local sp = ItemEffectCatalog.getSpecial(payload.itemId)
		p.specialItems = p.specialItems or {}
		local have = p.specialItems[payload.itemId] or 0
		if not sp or have < 1 then
			PlayerDataService.notify(player, "You do not have that Special Utility Item.", Color3.fromRGB(255, 132, 132))
			return
		end
		p.specialItems[payload.itemId] = if have - 1 > 0 then have - 1 else nil
		if sp.id == "naval_tarot_chest" then
			local tGain = math.random(25, 65)
			local phGain = math.random(1, 2)
			local seaId = p.currentSeaId or 1
			local phId = if seaId == 3 then "SefirahStarPhial_S3" elseif seaId == 2 then "BacklundAetherPhial_S2" else "SpiritEtherPhial_S1"
			p.tarots = (p.tarots or 0) + tGain
			PlayerDataService.addReagent(player, phId, phGain)
			TelemetryService.logEconomy(player, "Source", "Tarots", tGain, p.tarots, "Gameplay", "naval_tarot_chest")
			PlayerDataService.notify(player, string.format("Naval Tarot Chest Opened: +%d Tarots & +%dx Phial!", tGain, phGain), sp.accentColor)
		elseif sp.id == "sealed_accessory_coffer" then
			p.ownedAccessories = p.ownedAccessories or {}
			local seaId = p.currentSeaId or 1
			local pool = {}
			for _, a in ipairs(BossAccessoryRegistry.BY_SEA[seaId] or BossAccessoryRegistry.BY_SEA[1]) do
				if not p.ownedAccessories[a.id] then
					table.insert(pool, a)
				end
			end
			if #pool > 0 then
				local picked = pool[math.random(1, #pool)]
				p.ownedAccessories[picked.id] = true
				PlayerDataService.notify(player, string.format("Accessory Coffer Opened: %s!", picked.name), picked.accentColor)
			else
				p.tarots = (p.tarots or 0) + 175
				TelemetryService.logEconomy(player, "Source", "Tarots", 175, p.tarots, "Gameplay", "coffer_complete_salvage")
				PlayerDataService.notify(player, "Accessory Coffer Salvage (Set Complete): +175 Tarots!", sp.accentColor)
			end
		elseif sp.id == "arcane_stat_token" then
			local fresh, pts = StatService.refundAll(p.level, p.stats)
			p.stats = fresh
			p.statPoints = pts + StatConfig.POINTS_PER_LEVEL
			PlayerDataService.applyDerivedStats(player, false)
			applyExtraEquipmentStats(player, session)
			PlayerDataService.notify(player, "Arcane Stat Token Used: All Stat Points Refunded (0 Tarots)!", sp.accentColor)
		elseif sp.id == "lineage_reroll_sigil" then
			local picked = RaceRegistry.rollEqualOdds(p.raceId or p.lineageId)
			p.raceId = picked.id
			p.lineageId = picked.id
			syncSwimBonusAttr(player, session)
			PlayerDataService.applyDerivedStats(player, false)
			applyExtraEquipmentStats(player, session)
			PlayerDataService.updateVisuals(player)
			PlayerDataService.notify(player, "Lineage Sigil Used: Race Awakened -> " .. picked.name .. "!", picked.color)
		elseif sp.id == "chronos_mastery_hourglass" then
			p.masteryHourglassSecRemaining = math.min(86400, (p.masteryHourglassSecRemaining or 0) + 1800)
			PlayerDataService.notify(player, "Chronos Mastery Hourglass Active: +30m of 2.0x Mastery EXP!", sp.accentColor)
		elseif sp.id == "calderon_purification_candle" then
			if p.activePathwayId then
				p.archivedPathways = p.archivedPathways or {}
				p.archivedPathways[p.activePathwayId] = {
					sequence = p.pathwaySequence or 9,
					masteryLevel = (p.masteryArchive and p.masteryArchive["pathway:" .. p.activePathwayId]) or 1,
					masteryExp = 0,
					digestionProgress = p.seq7DigestionPct or 0,
					moveProficiency = {},
				}
			end
			p.activePathwayId = nil
			p.pathwaySequence = nil
			p.seq7DigestionPct = 0
			PlayerDataService.updateVisuals(player)
			PlayerDataService.notify(player, "Purification Candle Used: Pathway Archived & Reset to Mortal.", sp.accentColor)
		elseif sp.id == "leviathan_brine_heart" then
			p.seq7DigestionPct = math.min(100, (p.seq7DigestionPct or 0) + 10)
			session.energy = session.maxEnergy
			local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
			if hum then hum.Health = hum.MaxHealth end
			PlayerDataService.notify(player, string.format("Leviathan Brine Heart: +10%% Digestion (%d%%) & Full Restore!", math.floor(p.seq7DigestionPct)), sp.accentColor)
		end
		session.dirty = true
		PlayerDataService.syncClient(player)

	elseif action == "BuyBazaarRelic" and typeof(payload.relicId) == "string" then
		local rel = SealedArtifactRegistry.get(payload.relicId)
		if not rel or rel.sourceType ~= "BossOrBazaar" or (rel.bazaarTarotPrice or 0) <= 0 then
			PlayerDataService.notify(player, "That Sealed Relic is not sold in #21 Floating Bazaar.", Color3.fromRGB(255, 132, 132))
			return
		end
		local snap = PhenomenaClockService.getSnapshot()
		if snap.activePhenomenonId ~= "floating_bazaar" then
			PlayerDataService.notify(player, "Floating Bazaar (#21) is currently vaulted!", Color3.fromRGB(255, 168, 92))
			return
		end
		local bazaarPos = snap.activePhenomenonCenter or Vector3.new(0, 0, 30000)
		if not isNearPosition(player, bazaarPos, 240) then
			PlayerDataService.notify(player, "Travel to #21 Floating Bazaar to buy this Sealed Relic!", Color3.fromRGB(255, 168, 92))
			return
		end
		p.ownedArtifacts = p.ownedArtifacts or {}
		if p.ownedArtifacts[rel.id] then
			PlayerDataService.notify(player, rel.name .. " is already owned!", Color3.fromRGB(168, 224, 184))
			return
		end
		if (p.tarots or 0) < rel.bazaarTarotPrice then
			PlayerDataService.notify(player, string.format("Need %d Tarots for %s!", rel.bazaarTarotPrice, rel.name), Color3.fromRGB(255, 132, 132))
			return
		end
		p.tarots -= rel.bazaarTarotPrice
		p.ownedArtifacts[rel.id] = true
		p.activeArtifactId = rel.id
		TelemetryService.logEconomy(player, "Sink", "Tarots", rel.bazaarTarotPrice, p.tarots, "Shop", "bazaar_relic_" .. rel.id)
		session.dirty = true
		applyExtraEquipmentStats(player, session)
		PlayerDataService.notify(player, string.format("BAZAAR RELIC ACQUIRED: [%s] %s!", rel.grade, rel.name), rel.accentColor)
		PlayerDataService.syncClient(player)
	end
end)

-- 11. Single Merged Blue Energy Regen + Buso Drain + Logia/Instinct Regen + Posture Decay + Fury Drain + Auto-Save Loop
task.spawn(function()
	local saveTimer = 0
	local syncTimer = 0
	while true do
		local dt = 0.25
		task.wait(dt)
		saveTimer += dt
		syncTimer += dt
		local now = os.clock()
		WorldBuilder.updateTitanTurtleShrine(now)
		local allowSync = (syncTimer >= 0.5)
		if allowSync then
			syncTimer = 0
		end

		for _, player in ipairs(Players:GetPlayers()) do
			local session = PlayerDataService.getSession(player)
			if session then
				local sAny = session :: any
				local p = session.profile :: any
				local changed = false
				local char = player.Character
				local hum = char and char:FindFirstChildOfClass("Humanoid")
				local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
				local isMoving = hrp ~= nil and Vector3.new(hrp.AssemblyLinearVelocity.X, 0, hrp.AssemblyLinearVelocity.Z).Magnitude > 2.5

				-- Tick Chronos Mastery Hourglass while online
				if (p.masteryHourglassSecRemaining or 0) > 0 then
					p.masteryHourglassSecRemaining = math.max(0, p.masteryHourglassSecRemaining - dt)
				end

				-- 135-stud Same-Pathway Higher-Sequence Presence Suppression (Mutual Allies 100% immune)
				local supState = PresenceSuppressionService.evaluateForPlayer(player, PlayerDataService.getAllSessions())
				local prevSupActive = (sAny.presenceSuppressionState ~= nil and sAny.presenceSuppressionState.active == true)
				sAny.presenceSuppressionState = supState
				sAny.suppressionSpeedPenalty = supState.speedPenalty
				sAny.suppressionPostureRegenPenalty = supState.postureRegenPenalty
				if supState.active ~= prevSupActive then
					changed = true
				end

				-- Keep Accessory / Race / Artifact / Swift / HoldBlock stats applied cleanly (unless locked by DeveloperTrueStun)
				local devStunUntil = (session :: any).devTrueStunUntil or 0
				if now < devStunUntil then
					if hum then
						hum.WalkSpeed = 0
						hum.JumpHeight = 0
					end
					if hrp then
						hrp.AssemblyLinearVelocity = Vector3.zero
						hrp.AssemblyAngularVelocity = Vector3.zero
					end
				else
					if devStunUntil > 0 then
						(session :: any).devTrueStunUntil = 0
						(session :: any).devTrueStunCasterId = nil
						player:SetAttribute("DevTrueStunned", false)
						PlayerDataService.applyDerivedStats(player, false)
						if hrp then
							EnemyAIServer.fireCombatFeedbackNearby(hrp.Position, 160, {
								kind = "ShinmeiStasisRelease",
								targetUserId = player.UserId,
								position = hrp.Position,
							}, {})
						end
						changed = true
					end
					applyExtraEquipmentStats(player, session)
				end

				local devFlags = (session :: any).devFlags
				if devFlags and devFlags.infiniteEnergy == true and AdminRBACService.isAuthorizedDeveloper(player) then
					session.energy = session.maxEnergy
				end

				local tAgg = EquipmentStatAggregator.recalculate(p, {
					lowHp = hum ~= nil and (hum.Health / math.max(1, hum.MaxHealth)) <= 0.45,
					isNight = PhenomenaClockService.getSnapshot().isNight,
				})
				local lowHpStylish = (p.activePassiveId == "stylish_heal" and hum ~= nil and hum.Health > 0 and (hum.Health / math.max(1, hum.MaxHealth)) <= 0.5)
				local duoTick = getDuoResonanceState(player, session)
				local enRegenMult = math.max(0.4, tAgg.energyRegenMult * (if lowHpStylish then 2.0 else 1.0) * (1.0 + duoTick.totalBonus))
				local hpRegenMult = math.max(0.4, tAgg.hpRegenMult * (if lowHpStylish then 2.0 else 1.0) * (1.0 + duoTick.totalBonus))
				local maxDodges = CombatConfig.INSTINCT_MAX_DODGES + tAgg.bonusInstinctDodges

				-- Busoshoku Haki spirit drain (AURA_SPIRIT_DRAIN_PER_SEC, halved at Stage 5!)
				if session.busoActive and session.profile.busoHakiStage >= 1 then
					local drainPerSec = CombatConfig.AURA_SPIRIT_DRAIN_PER_SEC * (if session.profile.busoHakiStage >= 5 then 0.5 else 1.0)
					session.energy = math.max(0, session.energy - drainPerSec * dt)
					changed = true
					if session.energy <= 0 then
						session.busoActive = false
						PlayerDataService.updateVisuals(player)
						PlayerDataService.notify(player, "Busoshoku deactivated (Blue Energy depleted).", Color3.fromRGB(255, 168, 92))
						PlayerDataService.syncClient(player)
					end
				end

				if session.sprinting and isMoving then
					session.energy = math.max(0, session.energy - CombatConfig.SPRINT_STAMINA_DRAIN_PER_SEC * dt)
					changed = true
					if session.energy <= 0 then
						session.sprinting = false
						PlayerDataService.applyDerivedStats(player, false)
						applyExtraEquipmentStats(player, session)
						PlayerDataService.syncClient(player)
					end
				elseif not session.busoActive and session.energy < session.maxEnergy then
					session.energy = math.min(session.maxEnergy, session.energy + CombatConfig.STAMINA_REGEN_PER_SEC * enRegenMult * dt)
					changed = true
				end

				-- Subtle stylish_heal / Race / Accessory HP regen when injured
				if hum and hum.Health > 0 and hum.Health < hum.MaxHealth and (lowHpStylish or hpRegenMult > 1.0) then
					hum.Health = math.min(hum.MaxHealth, hum.Health + (hum.MaxHealth * 0.008 * hpRegenMult) * dt)
				end

				-- Posture decay when not blocking (25/s after 1.2s out of block hit; scaled by Presence Suppression)
				if not sAny.blocking and (sAny.posture or 0) > 0 and (now - (sAny.lastPostureHitTime or 0)) >= 1.2 then
					local posRegenMult = math.max(0.60, 1.0 - (sAny.suppressionPostureRegenPenalty or 0))
					sAny.posture = math.max(0, (sAny.posture or 0) - 25 * posRegenMult * dt)
				end

				-- Observation Instinct dodge regen (1 per 6.0s while OFF, capped by base + bonusInstinctDodges)
				if session.profile.observationUnlocked and not session.instinctActive and session.instinctDodges < maxDodges then
					if now >= (sAny.instinctLockedUntil or 0) then
						sAny.instinctRegenAccum = (sAny.instinctRegenAccum or 0) + dt
						if sAny.instinctRegenAccum >= CombatConfig.INSTINCT_REGEN_SEC then
							sAny.instinctRegenAccum -= CombatConfig.INSTINCT_REGEN_SEC
							session.instinctDodges = math.min(maxDodges, session.instinctDodges + 1)
							changed = true
						end
					end
				end

				-- FuryMeter drain/regen & Logia Bar regen (1/1.2s out of hitstun) + Flight channel drain
				local fid = session.profile.activeDevilFruitId
				local f = if fid then DevilFruitRegistry.get(fid) else nil

				if sAny.isFlying then
					local isShinmei = DevArsenalConfig.isDeveloperFruit(fid)
					local stillCanFly = (isShinmei or (f ~= nil and f.mobility == "Flight")) and hum ~= nil and hum.Health > 0 and now >= (session.stunUntil or 0)
					if not stillCanFly then
						setPlayerFlying(player, session, false, 0)
						changed = true
					elseif not isShinmei then
						session.energy = math.max(0, session.energy - 4.0 * dt)
						changed = true
						if session.energy <= 0 then
							setPlayerFlying(player, session, false, 0)
							PlayerDataService.notify(player, "Flight ended (Blue Energy depleted).", Color3.fromRGB(255, 168, 92))
						end
					end
				end

				if f and f.family == "Logia" then
					local fMastery = session.profile.masteryArchive["fruit:" .. f.id] or 1
					local logiaMax = math.min(
						CombatConfig.LOGIA_BAR_MAX_SCALED,
						CombatConfig.LOGIA_BAR_MAX + session.profile.busoHakiStage + math.min(5, math.floor(fMastery / 80))
					)
					if typeof(sAny.logiaBar) ~= "number" then
						sAny.logiaBar = logiaMax
					end
					sAny.logiaBarMax = logiaMax
					if sAny.logiaBar < logiaMax and now >= (session.stunUntil or 0) then
						sAny.logiaRegenAccum = (sAny.logiaRegenAccum or 0) + dt
						if sAny.logiaRegenAccum >= CombatConfig.LOGIA_BAR_REGEN_SEC then
							sAny.logiaRegenAccum -= CombatConfig.LOGIA_BAR_REGEN_SEC
							sAny.logiaBar = math.min(logiaMax, sAny.logiaBar + 1)
							changed = true
						end
					end
					player:SetAttribute("LogiaCharges", math.floor(sAny.logiaBar))
					player:SetAttribute("LogiaMax", math.floor(logiaMax))
				elseif f and f.family == "Zoan" then
					if session.zoanTransformed then
						local form = sAny.zoanForm or "Hybrid"
						local drain = if form == "FullBeast" then 3.5 else 1.5
						addFury(player, sAny, -drain * dt)
						if getFury(sAny) <= 0 then
							sAny.zoanForm = "Base"
							session.zoanTransformed = false
							player:SetAttribute("ZoanForm", "Base")
							if char then
								ZoanRigBuilder.clearTransformation(char)
							end
							PlayerDataService.notify(player, "Fury depleted — reverted to Base form.", Color3.fromRGB(255, 198, 128))
						end
					elseif (f.rarity == "Legendary" or f.rarity == "Mythical") and getFury(sAny) < 100 then
						addFury(player, sAny, 1.5 * dt)
					end
					player:SetAttribute("ZoanForm", sAny.zoanForm or "Base")
				end

				local isStunnedNow = now < (session.stunUntil or 0)
				local isBlockingNow = sAny.blocking == true and not isStunnedNow
				player:SetAttribute("Posture", math.floor(sAny.posture or 0))
				player:SetAttribute("IsBlocking", isBlockingNow)
				player:SetAttribute("IsStunned", isStunnedNow)
				if char then
					char:SetAttribute("IsBlocking", isBlockingNow)
					char:SetAttribute("IsStunned", isStunnedNow)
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
