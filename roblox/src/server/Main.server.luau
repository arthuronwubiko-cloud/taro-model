--!strict
-- Unified First Sea Server Bootstrap Façade
-- Orchestrates modular server services: CombatService, EconomyAndShopService,
-- CrossServerBroadcastService, WildHerbTreeService, PlayerDataService, WorldBuilder & LiveOps.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BoundRelicRegistry = require(Shared:WaitForChild("BoundRelicRegistry"))
local CombatConfig = require(Shared:WaitForChild("CombatConfig"))
local CooldownCalculator = require(Shared:WaitForChild("CooldownCalculator"))
local CooldownConfig = require(Shared:WaitForChild("CooldownConfig"))
local DevArsenalConfig = require(Shared:WaitForChild("DevArsenalConfig"))
local EquipmentStatAggregator = require(Shared:WaitForChild("EquipmentStatAggregator"))
local FrozenMeshArchetypeCache = require(Shared:WaitForChild("FrozenMeshArchetypeCache"))
local Herbs = Shared:WaitForChild("Herbs")
local SpiritHerbRegistry = require(Herbs:WaitForChild("SpiritHerbRegistry"))
local Islands = require(Shared:WaitForChild("Islands"))
local PathwaySanctumConfig = require(Shared:WaitForChild("PathwaySanctumConfig"))
local PotionRegistry = require(Shared:WaitForChild("PotionRegistry"))
local ProfileSchema = require(Shared:WaitForChild("ProfileSchema"))
local RaceRegistry = require(Shared:WaitForChild("RaceRegistry"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local RemoteSanitizer = require(Shared:WaitForChild("RemoteSanitizer"))
local StatConfig = require(Shared:WaitForChild("StatConfig"))

local AbilityCooldownService = require(script.Parent:WaitForChild("AbilityCooldownService"))
local AdminRBACService = require(script.Parent:WaitForChild("AdminRBACService"))
local BeastRigBuilder = require(script.Parent:WaitForChild("BeastRigBuilder"))
local CombatService = require(script.Parent:WaitForChild("CombatService"))
local CrossServerBroadcastService = require(script.Parent:WaitForChild("CrossServerBroadcastService"))
local CrowdCombatDirector = require(script.Parent:WaitForChild("CrowdCombatDirector"))
local DeveloperArsenalService = require(script.Parent:WaitForChild("DeveloperArsenalService"))
local DialogueService = require(script.Parent:WaitForChild("DialogueService"))
local EconomyAndShopService = require(script.Parent:WaitForChild("EconomyAndShopService"))
local EnemyAIServer = require(script.Parent:WaitForChild("EnemyAIServer"))
local LoadoutExclusivityService = require(script.Parent:WaitForChild("LoadoutExclusivityService"))
local PathwayDivinerService = require(script.Parent:WaitForChild("PathwayDivinerService"))
local PhenomenaClockService = require(script.Parent:WaitForChild("PhenomenaClockService"))
local PlayerDataService = require(script.Parent:WaitForChild("PlayerDataService"))
local PotionAlchemyService = require(script.Parent:WaitForChild("PotionAlchemyService"))
local PotionDropResolver = require(script.Parent:WaitForChild("PotionDropResolver"))
local PresenceSuppressionService = require(script.Parent:WaitForChild("PresenceSuppressionService"))
local QuestService = require(script.Parent:WaitForChild("QuestService"))
local SkillPhaseSpatialDispatch = require(script.Parent:WaitForChild("SkillPhaseSpatialDispatch"))
local SpawnStreamGuard = require(script.Parent:WaitForChild("SpawnStreamGuard"))
local StatService = require(script.Parent:WaitForChild("StatService"))
local SynchronizedCutsceneService = require(script.Parent:WaitForChild("SynchronizedCutsceneService"))
local TelemetryService = require(script.Parent:WaitForChild("TelemetryService"))
local TitleService = require(script.Parent:WaitForChild("TitleService"))
local WildHerbTreeService = require(script.Parent:WaitForChild("WildHerbTreeService"))
local WorldBuilder = require(script.Parent:WaitForChild("WorldBuilder"))

local NPC_PROXIMITY_RADIUS = 60

-- Keep canonical schema/relic modules warmed during bootstrap
local _schemaVer = ProfileSchema.SCHEMA_VERSION
local _relicCount = if BoundRelicRegistry.ALL then #BoundRelicRegistry.ALL else 0
local _ = _schemaVer + _relicCount

-- 1. Boot Remotes (reliable + unreliable channels)
Remotes.init()

-- #3 Treasure Chest Reward Callback
WorldBuilder.onChestOpened = function(player: Player, tier: string, verits: number, tarots: number)
	local session = PlayerDataService.getSession(player)
	if not session or session.loadFailed then return end
	session.profile.verits += verits
	session.profile.tarots += tarots
	session.dirty = true
	PlayerDataService.notify(player, string.format("%s CHEST OPENED! +%d V|%s", string.upper(tier), verits, if tarots > 0 then (" +" .. tostring(tarots) .. " Tarots") else ""), Color3.fromRGB(217, 198, 72))
	PlayerDataService.syncClient(player)
end

local function isFiniteNum(n: number): boolean return n == n and n ~= math.huge and n ~= -math.huge end

local function safeBoot(label: string, fn: () -> ())
	local ok, err = xpcall(function(): string?
		fn()
		return nil
	end, function(e: any): string? return debug.traceback(tostring(e)) end)
	if not ok then
		warn("[Taros] Boot error in " .. label .. ":\n" .. tostring(err))
		TelemetryService.recordServerError(label, tostring(err))
	end
end

type OptionalService = {
	init: ((...any) -> ...any)?,
	clearPlayer: ((...any) -> ...any)?,
	clearPlayerOnSafeZoneOrTransit: ((...any) -> ...any)?,
	clearCargoInRadius: ((...any) -> ...any)?,
	handleGenreAction: ((...any) -> any)?,
	readyCitadel: ((...any) -> ...any)?,
	leaveCitadel: ((...any) -> ...any)?,
	getActivePortal: ((...any) -> any)?,
	handlePortalStep: ((...any) -> ...any)?,
	createCombatSetPieceHook: ((...any) -> any)?,
	getHook: ((...any) -> any)?,
	enforceSafeZonePodGuard: ((...any) -> ...any)?,
	syncPlayer: ((...any) -> ...any)?,
	tick: ((...any) -> ...any)?,
	routeToSavedSea: ((Player, number) -> (boolean, string, boolean))?,
}?

local function tryRequireService(serviceName: string): OptionalService
	local mod = script.Parent:FindFirstChild(serviceName)
	if not mod then return nil end
	local ok, result = pcall(require, mod)
	if ok then return result :: OptionalService end
	warn("[Taros] Failed to require " .. serviceName .. ": " .. tostring(result))
	TelemetryService.recordServerError("require:" .. serviceName, tostring(result))
	return nil
end

-- Core World & Engine Services
safeBoot("AbilityCooldownService.init", AbilityCooldownService.init)
safeBoot("CrossServerBroadcastService.init", function() CrossServerBroadcastService.init(Remotes) end)
safeBoot("FrozenMeshArchetypeCache.init", function() pcall(FrozenMeshArchetypeCache.init, nil) end)
safeBoot("WorldBuilder.build", WorldBuilder.build)
safeBoot("QuestService.init", QuestService.init)
safeBoot("CrowdCombatDirector.init", function() CrowdCombatDirector.init() end)
safeBoot("EnemyAIServer.start", EnemyAIServer.start)

-- Register RBAC-only QA/LeadDev testing hooks (zero '/' chat commands for normal players)
AdminRBACService.registerDebugHooks({
	questSet = function(target: Player, questId: string) return QuestService.acceptQuestById(target, questId, true) end,
	questComplete = function(target: Player) QuestService.completeActiveQuest(target) end,
	grantPotion = function(target: Player, pathwayId: string, rank: number)
		local potKey = PotionRegistry.getPotionKey(pathwayId, rank)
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
	equipShinmei = function(actor: Player, target: Player) return DeveloperArsenalService.equipShinmei(actor, target) end,
	equipDevPathway = function(actor: Player, target: Player) return DeveloperArsenalService.equipDevPathway(actor, target) end,
	setRank = function(actor: Player, target: Player, rank: number) return DeveloperArsenalService.setRank(actor, target, rank) end,
	releaseStun = function(actor: Player, target: Player) return DeveloperArsenalService.releaseDeveloperTrueStun(actor, target) end,
	setDevFlags = function(actor: Player, flags: { [string]: any }) return DeveloperArsenalService.setDevFlags(actor, flags) end,
	setDevCooldownSim = function(actor: Player, enabled: boolean) return DeveloperArsenalService.setDevCooldownSim(actor, enabled) end,
	getDevStatus = function(actor: Player) return DeveloperArsenalService.getDevStatus(actor) end,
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
				PlayerDataService.notify(p, "20-DAY EVENT OPENED: " .. snap.activePhenomenonName .. " (40m)!", Color3.fromRGB(217, 186, 82))
			end
		end
	end)
end)

safeBoot("WildHerbTreeService.start", function()
	WildHerbTreeService.start(function() return PhenomenaClockService.getSnapshot().daySlot end, function(player, herbDef)
		local session = PlayerDataService.getSession(player)
		if not session or session.loadFailed then return end
		session.profile.herbStorageBag[herbDef.id] = (session.profile.herbStorageBag[herbDef.id] or 0) + 1
		session.profile.wildHerbsClaimed += 1
		session.dirty = true
		TitleService.unlock(player, session.profile :: any, "t077")
		if session.profile.wildHerbsClaimed >= 15 then TitleService.unlock(player, session.profile :: any, "t078") end
		TitleService.checkFeatureUnlocks(player, session.profile :: any, { herbsCollected = session.profile.wildHerbsClaimed })
		PlayerDataService.notify(player, string.format("CLAIMED WILD HERB: [%s] %s (Stored in Bag!)", herbDef.rarity, herbDef.name), herbDef.color)
		PlayerDataService.syncClient(player)
	end)
end)

safeBoot("BeastRigBuilder.initCleanup", function()
	if type(BeastRigBuilder.initCleanup) == "function" then BeastRigBuilder.initCleanup() end
end)

-- Optional modular services
local AllyService = tryRequireService("AllyService")
local BoatService = tryRequireService("BoatService")
local SeaDangerService = tryRequireService("SeaDangerService")
local GrappleService = tryRequireService("GrappleService")
local TradingService = tryRequireService("TradingService")
local SeaRouterService = tryRequireService("SeaRouterService")
local SeaMapBoardService = tryRequireService("SeaMapBoardService")
local LagCompService = tryRequireService("LagCompService")
local SocialCodexService = tryRequireService("SocialCodexService")
local TrialCitadelService = tryRequireService("TrialCitadelService")

safeBoot("AllyService.init", function()
	if AllyService and type(AllyService.init) == "function" then AllyService.init() end
end)
safeBoot("BoatService.init", function()
	if BoatService and type(BoatService.init) == "function" then BoatService.init(PlayerDataService.getSession) end
end)
safeBoot("SeaRouterService.init", function()
	if SeaRouterService and type(SeaRouterService.init) == "function" then SeaRouterService.init() end
end)
safeBoot("SeaMapBoardService.init", function()
	if SeaMapBoardService and type(SeaMapBoardService.init) == "function" then SeaMapBoardService.init(Remotes) end
end)
safeBoot("SeaDangerService.init", function()
	if SeaDangerService and type(SeaDangerService.init) == "function" then SeaDangerService.init() end
end)
safeBoot("GrappleService.init", function()
	if GrappleService and type(GrappleService.init) == "function" then GrappleService.init(PlayerDataService.getSession) end
end)
safeBoot("TradingService.init", function()
	if TradingService and type(TradingService.init) == "function" then TradingService.init(PlayerDataService) end
end)
safeBoot("AdminRBACService.init", function()
	if AdminRBACService and type(AdminRBACService.init) == "function" then AdminRBACService.init(PlayerDataService) end
end)
safeBoot("LagCompService.init", function()
	if LagCompService and type(LagCompService.init) == "function" then LagCompService.init() end
end)
safeBoot("SocialCodexService.init", function()
	if SocialCodexService and type(SocialCodexService.init) == "function" then SocialCodexService.init() end
end)

-- Wave 2 Genre & Set-Piece Services (Marquee Powers, Melee Depth, Cargo/Scrolls/Mods, Pods/Awakenings, Flashpoints, Sparring/Presets)
local MarqueeSetPieceService = tryRequireService("MarqueeSetPieceService")
local MeleeDepthService = tryRequireService("MeleeDepthService")
local NavalCargoAndScrollService = tryRequireService("NavalCargoAndScrollService")
local HerbPodAndAwakeningService = tryRequireService("HerbPodAndAwakeningService")
local ServerFlashpointService = tryRequireService("ServerFlashpointService")
local SparringAndPresetsService = tryRequireService("SparringAndPresetsService")

-- Extracted Core Domain Services (Combat + Economy/Shops)
safeBoot(
	"CombatService.init",
	function()
		CombatService.init({
			PlayerDataService = PlayerDataService,
			EnemyAIServer = EnemyAIServer,
			AbilityCooldownService = AbilityCooldownService,
			PresenceSuppressionService = PresenceSuppressionService,
			PhenomenaClockService = PhenomenaClockService,
			DeveloperArsenalService = DeveloperArsenalService,
			LoadoutExclusivityService = LoadoutExclusivityService,
			AdminRBACService = AdminRBACService,
			TitleService = TitleService,
			BeastRigBuilder = BeastRigBuilder,
			AllyService = AllyService,
			SeaDangerService = SeaDangerService,
			LagCompService = LagCompService,
			SocialCodexService = SocialCodexService,
			WorldBuilder = WorldBuilder,
			MeleeDepthService = MeleeDepthService,
		})
	end
)

safeBoot(
	"SkillPhaseSpatialDispatch.init",
	function()
		SkillPhaseSpatialDispatch.init({
			EnemyAIServer = EnemyAIServer,
			PlayerDataService = PlayerDataService,
			CombatService = CombatService,
			LoadoutExclusivityService = LoadoutExclusivityService,
			SeaDangerService = SeaDangerService,
			SocialCodexService = SocialCodexService,
			applyPvpDamage = CombatService.applyPvpDamage,
			fireFeedback = EnemyAIServer.fireCombatFeedbackNearby,
		})
	end
)

safeBoot(
	"EconomyAndShopService.init",
	function()
		EconomyAndShopService.init({
			PlayerDataService = PlayerDataService,
			CombatService = CombatService,
			PhenomenaClockService = PhenomenaClockService,
			LoadoutExclusivityService = LoadoutExclusivityService,
			StatService = StatService,
			TitleService = TitleService,
			TelemetryService = TelemetryService,
			SpawnStreamGuard = SpawnStreamGuard,
			WorldBuilder = WorldBuilder,
			CrossServerBroadcastService = CrossServerBroadcastService,
			BoatService = BoatService,
		})
	end
)

safeBoot("Wave2GenreServices.init", function()
	if MarqueeSetPieceService and type(MarqueeSetPieceService.init) == "function" then
		MarqueeSetPieceService.init({
			PlayerDataService = PlayerDataService,
			Remotes = Remotes,
			onVfxBroadcast = function(origin: Vector3, radius: number, payload: { [string]: any }) EnemyAIServer.fireCombatFeedbackNearby(origin, radius, payload, {}) end,
			onHeal = function(player: Player, amount: number)
				local char = player.Character
				local hum = char and char:FindFirstChildOfClass("Humanoid")
				if hum and hum.Health > 0 and amount > 0 then hum.Health = math.min(hum.MaxHealth, hum.Health + amount) end
			end,
			onEnergyRestore = function(player: Player, amount: number)
				local s = PlayerDataService.getSession(player)
				if s and not s.loadFailed and amount > 0 then
					s.energy = math.min(s.maxEnergy or 100, (s.energy or 0) + amount)
					PlayerDataService.syncClient(player)
				end
			end,
			onDamageArea = function(player: Player, center: Vector3, radius: number, damageMult: number, label: string)
				local s = PlayerDataService.getSession(player)
				if not s or s.loadFailed then return end
				local sAny = s :: any
				local derived = StatConfig.computeDerived(s.profile.stats)
				local slot = s.activeHotbarSlot
				local statMult = if slot == 4 then derived.pathwayMult else derived.herbMult
				local raceDmgMult = if os.clock() < (sAny.raceActiveBuffUntil or 0) then (1 + (sAny.raceActiveDmgBonus or 0)) else 1
				local masteryKey = if slot == 4 and s.profile.activePathwayId then ("pathway:" .. s.profile.activePathwayId) elseif s.profile.activeHerbId then ("herb:" .. s.profile.activeHerbId) else "herb:marquee"
				local rawDmg = math.max(1, 32 * math.max(0.1, damageMult) * statMult * raceDmgMult)
				local hitPve = false
				for _, enemy in ipairs(CombatService.findEnemiesInRadius(center, radius)) do
					EnemyAIServer.damageEnemy(enemy, player, rawDmg, masteryKey, false, label)
					hitPve = true
				end
				if hitPve then PlayerDataService.tagPveCombat(player) end
				for _, pvpTarget in ipairs(CombatService.findPvpTargetsInRadius(player, center, radius)) do
					if CombatService.applyPvpDamage(player, pvpTarget, rawDmg, masteryKey, false, false, label, false) then
						PlayerDataService.tagPvpCombat(player)
						PlayerDataService.tagPvpCombat(pvpTarget)
					end
				end
			end,
			getPlayerState = function(player: Player)
				local char = player.Character
				local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
				local hum = char and char:FindFirstChildOfClass("Humanoid")
				local s = PlayerDataService.getSession(player)
				return (if hrp then hrp.Position else nil), (if hum then hum.Health else nil), (if hum then hum.MaxHealth else nil), (if s then s.energy else nil)
			end,
			getPlayerPowerId = function(player: Player, _skillKey: string): string?
				local s = PlayerDataService.getSession(player)
				if not s or not s.profile then return nil end
				if s.activeHotbarSlot == 2 then
					return s.profile.activeHerbId
				elseif s.activeHotbarSlot == 4 then
					return s.profile.activePathwayId
				end
				return nil
			end,
			getNearbyTargets = function(origin: Vector3, radius: number, excludeUserId: number)
				local out: { Vector3 } = {}
				for _, enemy in ipairs(CombatService.findEnemiesInRadius(origin, radius)) do
					if enemy.root then table.insert(out, enemy.root.Position) end
				end
				for _, plr in ipairs(Players:GetPlayers()) do
					if plr.UserId ~= excludeUserId then
						local hrp = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
						if hrp and (hrp.Position - origin).Magnitude <= radius then table.insert(out, hrp.Position) end
					end
				end
				return out
			end,
			teleportPlayer = function(player: Player, destination: Vector3, lookDir: Vector3?)
				local char = player.Character
				if not char then return false end
				local ok = pcall(function()
					if lookDir and lookDir.Magnitude > 0.001 then
						char:PivotTo(CFrame.new(destination, destination + lookDir.Unit))
					else
						char:PivotTo(CFrame.new(destination))
					end
				end)
				return ok
			end,
		})
		if type(MarqueeSetPieceService.createCombatSetPieceHook) == "function" then CombatService.registerSetPieceHook(MarqueeSetPieceService.createCombatSetPieceHook()) end
	end
	if MeleeDepthService and type(MeleeDepthService.init) == "function" then
		MeleeDepthService.init({ PlayerDataService = PlayerDataService, Remotes = Remotes })
		if type(MeleeDepthService.getHook) == "function" then CombatService.registerMeleeHook(MeleeDepthService.getHook()) end
	end
	if NavalCargoAndScrollService and type(NavalCargoAndScrollService.init) == "function" then
		NavalCargoAndScrollService.init({
			PlayerDataService = PlayerDataService,
			BoatService = BoatService,
			SeaDangerService = SeaDangerService,
			TelemetryService = TelemetryService,
			Remotes = Remotes,
		})
		local clearCargo = NavalCargoAndScrollService.clearCargoInRadius
		if type(PhenomenaClockService.setCargoCleanupCallback) == "function" and clearCargo then
			PhenomenaClockService.setCargoCleanupCallback(function(center: Vector3, radius: number) clearCargo(center, radius, "phenomenon_evacuation") end)
		end
	end
	if HerbPodAndAwakeningService and type(HerbPodAndAwakeningService.init) == "function" then
		HerbPodAndAwakeningService.init({
			PlayerDataService = PlayerDataService,
			LoadoutExclusivityService = LoadoutExclusivityService,
			CombatService = CombatService,
			AbilityCooldownService = AbilityCooldownService,
			WorldBuilder = WorldBuilder,
			Remotes = Remotes,
		})
	end
	if TrialCitadelService and type(TrialCitadelService.init) == "function" then TrialCitadelService.init({
		PlayerDataService = PlayerDataService,
		Remotes = Remotes,
		RemoteSanitizer = RemoteSanitizer,
	}) end
	if ServerFlashpointService and type(ServerFlashpointService.init) == "function" then
		ServerFlashpointService.init({
			PlayerDataService = PlayerDataService,
			SeaMapBoardService = SeaMapBoardService,
			PhenomenaClockService = PhenomenaClockService,
			Remotes = Remotes,
		})
	end
	if SparringAndPresetsService and type(SparringAndPresetsService.init) == "function" then
		SparringAndPresetsService.init({
			PlayerDataService = PlayerDataService,
			CombatService = CombatService,
			AbilityCooldownService = AbilityCooldownService,
			Remotes = Remotes,
		})
	end
end)

safeBoot(
	"DialogueService.init",
	function() DialogueService.init({ players = Players, remotes = Remotes, remoteSanitizer = RemoteSanitizer, playerDataService = PlayerDataService, questService = QuestService, phenomenaClockService = PhenomenaClockService }) end
)

safeBoot(
	"SynchronizedCutsceneService.init",
	function()
		SynchronizedCutsceneService.init({
			players = Players,
			workspace = Workspace,
			remotes = Remotes,
			lagCompService = LagCompService,
			abilityCooldownService = AbilityCooldownService,
			sparringService = SparringAndPresetsService,
			herbPodService = HerbPodAndAwakeningService,
			islands = Islands,
		})
	end
)

Remotes.getEvent("GenreAction").OnServerEvent:Connect(function(player: Player, payload: any)
	if not RemoteSanitizer.checkRateLimit("GenreAction", player.UserId, 12, 1.5) then return end
	if not RemoteSanitizer.assertSafeTable(payload, 3, 16) then return end
	local gAct = RemoteSanitizer.cleanString(payload.action, 32)
	if gAct == "ReadyCitadel" and TrialCitadelService and type(TrialCitadelService.readyCitadel) == "function" then
		local cid = RemoteSanitizer.cleanString(payload.citadelId, 64)
		if cid then TrialCitadelService.readyCitadel(player, cid) end
		return
	elseif gAct == "LeaveCitadel" and TrialCitadelService and type(TrialCitadelService.leaveCitadel) == "function" then
		TrialCitadelService.leaveCitadel(player)
		return
	elseif gAct == "PortalStep" and MarqueeSetPieceService and type(MarqueeSetPieceService.handlePortalStep) == "function" then
		local portalId = RemoteSanitizer.cleanString(payload.portalId, 64)
		local sess = PlayerDataService.getSession(player)
		if not portalId or not sess or sess.loadFailed then return end
		local portal: any = if type(MarqueeSetPieceService.getActivePortal) == "function" then MarqueeSetPieceService.getActivePortal(portalId) else nil
		local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local pRadius = if portal and type(portal.radius) == "number" then portal.radius else 0
		if portal and hrp and typeof(portal.position) == "Vector3" and (hrp.Position - portal.position).Magnitude <= (pRadius + 8) then MarqueeSetPieceService.handlePortalStep(player, portalId) end
		return
	end
	if NavalCargoAndScrollService and type(NavalCargoAndScrollService.handleGenreAction) == "function" then
		if NavalCargoAndScrollService.handleGenreAction(player, payload) then return end
	end
	if HerbPodAndAwakeningService and type(HerbPodAndAwakeningService.handleGenreAction) == "function" then
		if HerbPodAndAwakeningService.handleGenreAction(player, payload) then return end
	end
	if SparringAndPresetsService and type(SparringAndPresetsService.handleGenreAction) == "function" then SparringAndPresetsService.handleGenreAction(player, payload) end
end)

-- 2. Player Lifecycle & Handshakes
local onboardingFunnelLogged: { [Player]: boolean } = {}

Remotes.getEvent("ClientReady").OnServerEvent:Connect(function(player: Player)
	if not RemoteSanitizer.checkRateLimit("ClientReady", player.UserId, 4, 2.0) then return end
	if not PlayerDataService.getSession(player) then
		PlayerDataService.loadPlayer(player)
	else
		local s = PlayerDataService.getSession(player)
		if s and DeveloperArsenalService.ensureAdminFullMasteryAndEquip(player, s.profile, { reason = "ClientReady" }) then s.dirty = true end
	end
	PlayerDataService.syncClient(player)
	if SocialCodexService and type(SocialCodexService.syncPlayer) == "function" then SocialCodexService.syncPlayer(player) end
	Remotes.getEvent("ClockSync"):FireClient(player, PhenomenaClockService.getSnapshot())
	if AdminRBACService and type(AdminRBACService.getLiveOpsFlags) == "function" then Remotes.getEvent("LiveOpsSync"):FireClient(player, AdminRBACService.getLiveOpsFlags()) end
	AbilityCooldownService.sendSnapshot(player)
	if AdminRBACService.isAuthorizedDeveloper(player) then
		local devSnap = DeveloperArsenalService.getDevStatus(player)
		if devSnap then Remotes.getEvent("DevArsenalSync"):FireClient(player, devSnap) end
	end
	if not onboardingFunnelLogged[player] then
		onboardingFunnelLogged[player] = true
		TelemetryService.logFunnelStep(player, "FirstSeaOnboarding", 1, "JoinedFirstSea")
	end
end)

Remotes.getEvent("BootAction").OnServerEvent:Connect(function(player: Player, payload: any)
	if not RemoteSanitizer.checkRateLimit("BootAction", player.UserId, 4, 2.0) then return end
	if not RemoteSanitizer.assertSafeTable(payload, 2, 12) then return end
	if payload.action ~= "EnterWorld" then return end
	if not PlayerDataService.getSession(player) then PlayerDataService.loadPlayer(player) end
	local session = PlayerDataService.getSession(player)
	if not session then return end
	if typeof(payload.fastMode) == "boolean" then
		session.profile.fastMode = payload.fastMode
		session.dirty = true
	end
	local savedSea = math.floor(tonumber(session.profile.currentSeaId) or 1)
	local bootEv = Remotes.getEvent("BootAction")
	local routeFn = if SeaRouterService then SeaRouterService.routeToSavedSea else nil
	if (savedSea == 2 or savedSea == 3) and routeFn then
		local didTp, statusText, isFallback = routeFn(player, savedSea)
		if didTp then
			session.bootEntered = true
			bootEv:FireClient(player, { action = "RoutingSea", seaId = savedSea, statusText = statusText })
			return
		end
		if isFallback then
			local isl = PlayerDataService.teleportToIsland(player, session.profile.lastIslandId)
			if MarqueeSetPieceService and type(MarqueeSetPieceService.clearPlayerOnSafeZoneOrTransit) == "function" then pcall(MarqueeSetPieceService.clearPlayerOnSafeZoneOrTransit, player.UserId, "hub_warp") end
			session.bootEntered = true
			bootEv:FireClient(player, {
				action = "Entered",
				seaId = 1,
				islandId = if isl then isl.id else "north_docks",
				islandName = if isl then isl.name else "North Docks",
				studioFallbackSeaId = savedSea,
				statusText = statusText,
			})
			PlayerDataService.notify(player, statusText, Color3.fromRGB(214, 186, 98))
			PlayerDataService.syncClient(player)
			return
		end
	end
	local isl = PlayerDataService.teleportToIsland(player, session.profile.lastIslandId)
	if MarqueeSetPieceService and type(MarqueeSetPieceService.clearPlayerOnSafeZoneOrTransit) == "function" then pcall(MarqueeSetPieceService.clearPlayerOnSafeZoneOrTransit, player.UserId, "hub_warp") end
	session.bootEntered = true
	bootEv:FireClient(player, {
		action = "Entered",
		seaId = 1,
		islandId = if isl then isl.id else "north_docks",
		islandName = if isl then isl.name else "North Docks",
	})
	PlayerDataService.syncClient(player)
end)

Players.PlayerAdded:Connect(function(p) task.spawn(PlayerDataService.loadPlayer, p) end)
for _, p in ipairs(Players:GetPlayers()) do
	task.spawn(PlayerDataService.loadPlayer, p)
end
Players.PlayerRemoving:Connect(function(leaving: Player)
	onboardingFunnelLogged[leaving] = nil
	CombatService.cleanupPlayer(leaving)
	EconomyAndShopService.cleanupPlayer(leaving)
	RemoteSanitizer.clearPlayer(leaving.UserId)
	PathwayDivinerService.cleanupPlayer(leaving)
	PotionAlchemyService.cleanupPlayer(leaving)
	QuestService.cleanupPlayer(leaving)
	DialogueService.cleanupPlayer(leaving)
	SynchronizedCutsceneService.cleanupPlayer(leaving)
	if MarqueeSetPieceService and type(MarqueeSetPieceService.clearPlayer) == "function" then MarqueeSetPieceService.clearPlayer(leaving.UserId) end
	if MeleeDepthService and type(MeleeDepthService.clearPlayer) == "function" then MeleeDepthService.clearPlayer(leaving.UserId) end
	if NavalCargoAndScrollService and type(NavalCargoAndScrollService.clearPlayer) == "function" then NavalCargoAndScrollService.clearPlayer(leaving.UserId) end
	if HerbPodAndAwakeningService and type(HerbPodAndAwakeningService.clearPlayer) == "function" then HerbPodAndAwakeningService.clearPlayer(leaving) end
	if ServerFlashpointService and type(ServerFlashpointService.clearPlayer) == "function" then ServerFlashpointService.clearPlayer(leaving.UserId) end
	if SparringAndPresetsService and type(SparringAndPresetsService.clearPlayer) == "function" then SparringAndPresetsService.clearPlayer(leaving.UserId) end
	PlayerDataService.unloadPlayer(leaving)
end)
game:BindToClose(PlayerDataService.saveAll)

-- 3. Remaining Thin Domain Remotes (Stats, Pathway, Quests, Alchemy)
local function isNearQuestNpc(player: Player, isl: Islands.IslandDef): boolean
	if CombatService.isNearPosition(player, Islands.getHomeSpawnPosition(isl), NPC_PROXIMITY_RADIUS) then return true end
	local world = Workspace:FindFirstChild("TarosWorld")
	if world then
		local npc = world:FindFirstChild(string.format("Quest Giver (#%d)", isl.index), true)
		local primary = if npc and npc:IsA("Model") then npc.PrimaryPart else nil
		if primary then return CombatService.isNearPosition(player, primary.Position, NPC_PROXIMITY_RADIUS) end
	end
	return false
end

Remotes.getEvent("StatAction").OnServerEvent:Connect(function(player: Player, payload: any)
	if not RemoteSanitizer.checkRateLimit("StatAction", player.UserId, 10, 1.5) then return end
	if not RemoteSanitizer.assertSafeTable(payload, 2, 12) then return end
	local session = PlayerDataService.getSession(player)
	if not session or session.loadFailed then return end
	if payload.action == "Allocate" and typeof(payload.statKey) == "string" then
		local amt = if typeof(payload.amount) == "number" then payload.amount else 1
		local ok, rem, msg = StatService.allocate(session.profile.stats, session.profile.statPoints, payload.statKey, amt)
		if ok then
			session.profile.statPoints = rem
			session.dirty = true
			PlayerDataService.applyDerivedStats(player, true)
			CombatService.applyExtraEquipmentStats(player, session)
			PlayerDataService.syncClient(player)
		else
			PlayerDataService.notify(player, msg, Color3.fromRGB(217, 128, 128))
		end
	elseif payload.action == "Refund" then
		if session.profile.tarots < StatConfig.REFUND_TAROT_COST then
			PlayerDataService.notify(player, "Need 2,500 Tarots to refund stats!", Color3.fromRGB(217, 128, 128))
			return
		end
		session.profile.tarots -= StatConfig.REFUND_TAROT_COST
		local fresh, pts = StatService.refundAll(session.profile.level, session.profile.stats)
		session.profile.stats = fresh
		session.profile.statPoints = pts + StatConfig.POINTS_PER_LEVEL
		session.dirty = true
		TitleService.unlock(player, session.profile :: any, "t010")
		PlayerDataService.applyDerivedStats(player, false)
		CombatService.applyExtraEquipmentStats(player, session)
		PlayerDataService.notify(player, "Stat Points refunded via 2,500 Tarots!", Color3.fromRGB(206, 147, 216))
		PlayerDataService.syncClient(player)
	end
end)

Remotes.getEvent("PathwayAction").OnServerEvent:Connect(function(player: Player, payload: any)
	PathwayDivinerService.handleAction(player, payload, function(p: Player): boolean
		local isl2 = Islands.getByIndex(PathwaySanctumConfig.SANCTUM_ISLAND_INDEX)
		return isl2 ~= nil and CombatService.isNearPosition(p, isl2.center, isl2.radius + 55)
	end, function(p: Player): boolean
		local snap = PhenomenaClockService.getSnapshot()
		return snap.activePhenomenonId == PathwaySanctumConfig.ERASER_PHENOMENON_ID and snap.activePhenomenonCenter ~= nil and CombatService.isNearPosition(p, snap.activePhenomenonCenter, 220)
	end)
end)

Remotes.getEvent("QuestAction").OnServerEvent:Connect(function(player: Player, payload: any) QuestService.handleAction(player, payload, isNearQuestNpc) end)

Remotes.getEvent("AlchemyAction").OnServerEvent:Connect(function(player: Player, payload: any)
	PotionAlchemyService.handleAction(player, payload, function(p: Player): boolean
		local isl2 = Islands.getByIndex(PathwaySanctumConfig.SANCTUM_ISLAND_INDEX)
		return isl2 ~= nil and CombatService.isNearPosition(p, isl2.center, isl2.radius + 55)
	end)
end)

-- 4. Feature Combat Bursts & Merged 0.25s Simulation (single 60s autosave loop owned by PlayerDataService)
local function getSupPenalty(player: Player): number
	if AbilityCooldownService.isDeveloperExempt(player) then return 0 end
	local okSup, supState = pcall(PresenceSuppressionService.evaluateForPlayer, player, PlayerDataService.getAllSessions())
	return if okSup and supState and supState.active then (tonumber(supState.cooldownPenalty) or 0) else 0
end

local function clearRaceActiveBuff(player: Player, sAny: any)
	sAny.raceActiveBuffUntil = 0
	sAny.raceActiveBuffSpec = nil
	sAny.raceActiveSpeedMult = 1.0
	sAny.raceActiveDmgBonus = 0
	sAny.raceActiveDrBonus = 0
	sAny.raceActiveDashBonus = 0
	player:SetAttribute("RaceActiveBuff", "")
	player:SetAttribute("RaceActiveBuffUntil", 0)
	player:SetAttribute("RaceActiveSpeedMult", 1.0)
	player:SetAttribute("RaceActiveDmgBonus", 0)
	player:SetAttribute("RaceActiveDrBonus", 0)
	player:SetAttribute("RaceActiveDashBonus", 0)
end

local function handleFeatureCombat(player: Player, session: any, action: string, payload: any): boolean
	if action ~= "ConquerorBurst" and action ~= "FlashStep" and action ~= "ToggleBeastForm" and action ~= "RaceActive" then return false end
	if session.loadFailed then return true end
	if HerbPodAndAwakeningService and type(HerbPodAndAwakeningService.enforceSafeZonePodGuard) == "function" then pcall(HerbPodAndAwakeningService.enforceSafeZonePodGuard, player, "combat") end
	if not AbilityCooldownService.checkRateLimit(player) then return true end
	local p, sAny, now = session.profile :: any, session :: any, os.clock()
	if action == "ConquerorBurst" then
		if p.level < CombatConfig.CONQUEROR_UNLOCK_LEVEL and p.conquerorUnlocked ~= true then
			PlayerDataService.notify(player, string.format("Conqueror's Aura unlocks at Lv.%d!", CombatConfig.CONQUEROR_UNLOCK_LEVEL), Color3.fromRGB(217, 168, 92))
			return true
		end
		local allowed, rem = AbilityCooldownService.canStart(player, "Footwork_Conqueror")
		if not allowed then
			if rem > 0 then PlayerDataService.notify(player, string.format("Conqueror's Aura recharging (%.1fs)", rem), Color3.fromRGB(217, 168, 92)) end
			return true
		end
		if session.energy < CombatConfig.CONQUEROR_ENERGY_COST or not AbilityCooldownService.beginUse(player, "Footwork_Conqueror") then return true end
		session.energy -= CombatConfig.CONQUEROR_ENERGY_COST
		local effCd = CooldownCalculator.ComputeEffectiveCooldown({
			baseCooldown = CombatConfig.CONQUEROR_COOLDOWN_SEC,
			suppressionPenalty = getSupPenalty(player),
			isUltimate = true,
		})
		local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if hrp then
			local raceDmgMult = if now < (sAny.raceActiveBuffUntil or 0) then (1 + (sAny.raceActiveDmgBonus or 0)) else 1
			local conqDmg = (45 + p.level * 2.1) * (1 + StatConfig.computeDerived(p.stats).auraArmorPierce) * raceDmgMult
			EnemyAIServer.fireCombatFeedbackNearby(hrp.Position, CombatConfig.SPATIAL_VFX_RADIUS, { kind = "ImpactBurst", position = hrp.Position, radius = 55, color = Color3.fromRGB(178, 56, 217) }, { player })
			local stunned, hitPve, hitPvp = 0, false, false
			for _, enemy in ipairs(CombatService.findEnemiesInRadius(hrp.Position, CombatConfig.CONQUEROR_RADIUS)) do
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
				hitPve = true
			end
			for _, pvpTarget in ipairs(CombatService.findPvpTargetsInRadius(player, hrp.Position, CombatConfig.CONQUEROR_RADIUS)) do
				if CombatService.applyPvpDamage(player, pvpTarget, conqDmg, "melee:combat", true, false, "CONQUEROR!", true) then
					stunned += 1
					hitPvp = true
					PlayerDataService.tagPvpCombat(pvpTarget)
				end
			end
			if hitPve then PlayerDataService.tagPveCombat(player) end
			if hitPvp then PlayerDataService.tagPvpCombat(player) end
			if stunned > 0 then LoadoutExclusivityService.tagCombat(session :: any) end
			PlayerDataService.notify(player, string.format("CONQUEROR'S AURA BURST! (%d foes overwhelmed)", stunned), Color3.fromRGB(198, 132, 217))
		end
		AbilityCooldownService.commitPostUse(player, "Footwork_Conqueror", effCd)
		PlayerDataService.syncClient(player)
	elseif action == "FlashStep" and typeof(payload.targetPos) == "Vector3" then
		if p.flashStepUnlocked ~= true then
			PlayerDataService.notify(player, "Learn Flash-Step [T] (100,000 V|) behind Island #3's Boiler Wall!", Color3.fromRGB(217, 168, 92))
			return true
		end
		local tPos: Vector3 = payload.targetPos
		if not (isFiniteNum(tPos.X) and isFiniteNum(tPos.Y) and isFiniteNum(tPos.Z)) then return true end
		if session.energy < CombatConfig.FLASH_STEP_ENERGY_COST then return true end
		local char = player.Character
		local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		if not char or not hrp then return true end
		local delta = tPos - hrp.Position
		if not isFiniteNum(delta.Magnitude) or delta.Magnitude < 1e-4 then return true end
		if not AbilityCooldownService.beginUse(player, "Footwork_FlashStep") then return true end
		local dir = delta.Unit
		if delta.Magnitude > CombatConfig.FLASH_STEP_MAX_RANGE then delta = dir * CombatConfig.FLASH_STEP_MAX_RANGE end
		local rp = RaycastParams.new()
		rp.FilterType = Enum.RaycastFilterType.Exclude
		rp.FilterDescendantsInstances = { char }
		local hit = Workspace:Raycast(hrp.Position, delta, rp)
		local dest = if hit then (hit.Position - dir * 3.0) else (hrp.Position + delta)
		if dest.Y < Islands.OCEAN_Y + 3.0 then dest = Vector3.new(dest.X, Islands.OCEAN_Y + 3.0, dest.Z) end
		local fsAgg = EquipmentStatAggregator.recalculate(p, nil)
		session.energy -= CombatConfig.FLASH_STEP_ENERGY_COST
		local effCd = CooldownCalculator.ComputeEffectiveCooldown({
			baseCooldown = CombatConfig.FLASH_STEP_COOLDOWN_SEC,
			flatReductionSeconds = math.max(0, -fsAgg.flashStepCdDelta),
			suppressionPenalty = getSupPenalty(player),
			overrideFloorSec = 1.5,
		})
		EnemyAIServer.fireCombatFeedbackNearby(hrp.Position, CombatConfig.SPATIAL_VFX_RADIUS, { kind = "DodgeFlash", position = hrp.Position }, { player })
		char:PivotTo(CFrame.new(dest, dest + hrp.CFrame.LookVector))
		EnemyAIServer.fireCombatFeedbackNearby(dest, CombatConfig.SPATIAL_VFX_RADIUS, { kind = "DodgeFlash", position = dest }, { player })
		AbilityCooldownService.commitPostUse(player, "Footwork_FlashStep", effCd)
		PlayerDataService.syncClient(player)
	elseif action == "ToggleBeastForm" then
		local f = if p.activeHerbId then SpiritHerbRegistry.get(p.activeHerbId) else nil
		local char = player.Character
		if not f or f.family ~= "Beast" or not char then
			PlayerDataService.notify(player, "Equip a Beast Spirit Herb to transform!", Color3.fromRGB(217, 168, 92))
			return true
		end
		local curForm: string = sAny.beastForm or (if session.beastTransformed then "Hybrid" else "Base")
		local targetForm = if typeof(payload.form) == "string" and (payload.form == "Base" or payload.form == "Hybrid" or payload.form == "FullBeast")
			then payload.form
			elseif curForm == "Base" then "Hybrid"
			elseif curForm == "Hybrid" then "FullBeast"
			else "Base"
		local minFury = if targetForm == "FullBeast" then 50 elseif targetForm == "Hybrid" then 25 else 0
		if CombatService.getFury(sAny) < minFury then
			PlayerDataService.notify(player, string.format("Need %d Fury for %s Form!", minFury, targetForm), Color3.fromRGB(217, 178, 86))
			return true
		end
		if not AbilityCooldownService.beginUse(player, "Footwork_BeastTransform") then return true end
		sAny.beastForm, session.beastTransformed = targetForm, (targetForm ~= "Base")
		BeastRigBuilder.applyTransformation(char, f.id, targetForm :: any)
		AbilityCooldownService.commitPostUse(player, "Footwork_BeastTransform", CooldownConfig.BEAST_TOGGLE_BASE_CD)
		PlayerDataService.notify(player, string.format("%s FORM: %s", string.upper(f.name), targetForm), f.accentColor)
		PlayerDataService.syncClient(player)
	elseif action == "RaceActive" then
		if session.loadFailed then return true end
		if (p.currentSeaId or 1) < CooldownConfig.RACE_ACTIVE_SEA_REQ then
			PlayerDataService.notify(player, "Race Active [U] unlocks in the Second Sea (Lv 1,850+)!", Color3.fromRGB(214, 178, 92))
			return true
		end
		local allowed, rem = AbilityCooldownService.canStart(player, "Footwork_RaceActive")
		if not allowed then
			if rem > 0 then PlayerDataService.notify(player, string.format("Race Active [U] recharging (%.1fs)", rem), Color3.fromRGB(214, 178, 92)) end
			return true
		end
		if not AbilityCooldownService.beginUse(player, "Footwork_RaceActive") then return true end
		local rId = p.raceId or p.lineageId or "mortal_vanguard"
		local rDef = RaceRegistry.get(rId)
		local spec = RaceRegistry.getActiveBuffSpec(rId)
		local char = player.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local vfxColor = if spec and spec.color then spec.color elseif rDef then rDef.color else Color3.fromRGB(214, 186, 98)

		-- Apply self sustain & posture recovery
		if hum and hum.Health > 0 and spec.healPct > 0 then hum.Health = math.min(hum.MaxHealth, hum.Health + hum.MaxHealth * spec.healPct) end
		if spec.energyRestorePct > 0 then
			local maxEn = math.max(1, session.maxEnergy or 100)
			session.energy = math.min(maxEn, (session.energy or 0) + maxEn * spec.energyRestorePct)
		end
		if spec.postureRestore > 0 then sAny.posture = math.max(0, (sAny.posture or 0) - spec.postureRestore) end

		-- Activate timed buff window (speed maintained in tickPlayer; dmg/dr/dash exposed via session + attributes)
		local buffUntil = now + spec.durationSec
		sAny.raceActiveBuffUntil = buffUntil
		sAny.raceActiveBuffSpec = spec
		sAny.raceActiveSpeedMult = spec.speedMult
		sAny.raceActiveDmgBonus = spec.dmgBonus
		sAny.raceActiveDrBonus = spec.drBonus
		sAny.raceActiveDashBonus = spec.dashRangeBonus
		player:SetAttribute("RaceActiveBuff", spec.id)
		player:SetAttribute("RaceActiveBuffUntil", buffUntil)
		player:SetAttribute("RaceActiveSpeedMult", spec.speedMult)
		player:SetAttribute("RaceActiveDmgBonus", spec.dmgBonus)
		player:SetAttribute("RaceActiveDrBonus", spec.drBonus)
		player:SetAttribute("RaceActiveDashBonus", spec.dashRangeBonus)
		CombatService.applyExtraEquipmentStats(player, session)
		if hum and spec.speedMult > 1.0 then hum.WalkSpeed = hum.WalkSpeed * spec.speedMult end

		-- Radial combat burst (strictly skipped inside safe zones)
		local hitCount, hitPve, hitPvp = 0, false, false
		local inSafeZone = CombatService.isPlayerInSafeZone(player)
		if hrp then
			EnemyAIServer.fireCombatFeedbackNearby(hrp.Position, CombatConfig.SPATIAL_VFX_RADIUS, { kind = "ImpactBurst", position = hrp.Position, radius = spec.radius, color = vfxColor }, { player })
			if not inSafeZone and spec.baseDamage > 0 and spec.radius > 0 then
				local derived = StatConfig.computeDerived(p.stats)
				local statMult = math.max(derived.meleeMult, derived.herbMult, derived.pathwayMult)
				local raceBurstDmg = math.max(1, spec.baseDamage * statMult * (1 + spec.dmgBonus))
				for _, enemy in ipairs(CombatService.findEnemiesInRadius(hrp.Position, spec.radius)) do
					EnemyAIServer.damageEnemy(enemy, player, raceBurstDmg, "melee:combat", false, string.upper(spec.name))
					hitCount += 1
					hitPve = true
				end
				for _, pvpTarget in ipairs(CombatService.findPvpTargetsInRadius(player, hrp.Position, spec.radius)) do
					if CombatService.applyPvpDamage(player, pvpTarget, raceBurstDmg, "melee:combat", false, false, string.upper(spec.name), false) then
						hitCount += 1
						hitPvp = true
						PlayerDataService.tagPvpCombat(pvpTarget)
					end
				end
				if hitPve then PlayerDataService.tagPveCombat(player) end
				if hitPvp then PlayerDataService.tagPvpCombat(player) end
				if hitCount > 0 then LoadoutExclusivityService.tagCombat(session :: any) end
			end
		end

		local baseCd = math.max(CooldownConfig.RACE_ACTIVE_BASE_CD, spec.cooldownSec or CooldownConfig.RACE_ACTIVE_BASE_CD)
		local effCd = CooldownCalculator.ComputeEffectiveCooldown({
			baseCooldown = baseCd,
			suppressionPenalty = getSupPenalty(player),
			isUltimate = true,
		})
		AbilityCooldownService.commitPostUse(player, "Footwork_RaceActive", effCd)
		local msg = if inSafeZone
			then string.format("%s V%d: %s! (Safe zone: buffs only)", string.upper(if rDef then rDef.name else rId), p.raceVersion or 1, spec.name)
			else string.format("%s V%d: %s! (%d hit)", string.upper(if rDef then rDef.name else rId), p.raceVersion or 1, spec.name, hitCount)
		PlayerDataService.notify(player, msg, vfxColor)
		PlayerDataService.syncClient(player)
	end
	return true
end
CombatService.setFeatureCombatHandler(handleFeatureCombat)

local function tickPlayer(player: Player, session: any, now: number, dt: number, allowSync: boolean)
	local sAny, p, changed = session :: any, session.profile :: any, false
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local isMoving = hrp ~= nil and Vector3.new(hrp.AssemblyLinearVelocity.X, 0, hrp.AssemblyLinearVelocity.Z).Magnitude > 2.5
	if (p.masteryHourglassSecRemaining or 0) > 0 then p.masteryHourglassSecRemaining = math.max(0, p.masteryHourglassSecRemaining - dt) end
	local supState = PresenceSuppressionService.evaluateForPlayer(player, PlayerDataService.getAllSessions())
	local prevSup = (sAny.presenceSuppressionState ~= nil and sAny.presenceSuppressionState.active == true)
	sAny.presenceSuppressionState, sAny.suppressionSpeedPenalty, sAny.suppressionPostureRegenPenalty = supState, supState.speedPenalty, supState.postureRegenPenalty
	if supState.active ~= prevSup then changed = true end
	local devStunUntil = sAny.devTrueStunUntil or 0
	if now < devStunUntil then
		if hum then
			hum.WalkSpeed, hum.JumpHeight = 0, 0
		end
		if hrp then
			hrp.AssemblyLinearVelocity, hrp.AssemblyAngularVelocity = Vector3.zero, Vector3.zero
		end
	else
		if devStunUntil > 0 then
			sAny.devTrueStunUntil, sAny.devTrueStunCasterId = 0, nil
			player:SetAttribute("DevTrueStunned", false)
			PlayerDataService.applyDerivedStats(player, false)
			if hrp then EnemyAIServer.fireCombatFeedbackNearby(hrp.Position, 160, { kind = "ShinmeiStasisRelease", targetUserId = player.UserId, position = hrp.Position }, {}) end
			changed = true
		end
		CombatService.applyExtraEquipmentStats(player, session)
		local raceBuffUntil = sAny.raceActiveBuffUntil or 0
		if raceBuffUntil > 0 then
			if now < raceBuffUntil then
				local raceSpdMult = sAny.raceActiveSpeedMult or 1.0
				if hum and raceSpdMult > 1.0 then hum.WalkSpeed = hum.WalkSpeed * raceSpdMult end
			else
				clearRaceActiveBuff(player, sAny)
				changed = true
			end
		end
	end
	if sAny.devFlags and sAny.devFlags.infiniteEnergy == true and AdminRBACService.isAuthorizedDeveloper(player) then session.energy = session.maxEnergy end
	local tAgg = EquipmentStatAggregator.recalculate(p, {
		lowHp = hum ~= nil and (hum.Health / math.max(1, hum.MaxHealth)) <= 0.45,
		isNight = PhenomenaClockService.getSnapshot().isNight,
	})
	local lowHpStylish = (p.activePassiveId == "stylish_heal" and hum ~= nil and hum.Health > 0 and (hum.Health / math.max(1, hum.MaxHealth)) <= 0.5)
	local enRegenMult = math.max(0.4, tAgg.energyRegenMult * (if lowHpStylish then 2.0 else 1.0))
	local hpRegenMult = math.max(0.4, tAgg.hpRegenMult * (if lowHpStylish then 2.0 else 1.0))
	local maxDodges = CombatConfig.INSTINCT_MAX_DODGES + tAgg.bonusInstinctDodges
	if session.auraActive and p.auraStage >= 1 then
		session.energy = math.max(0, session.energy - CombatConfig.AURA_SPIRIT_DRAIN_PER_SEC * (if p.auraStage >= 5 then 0.5 else 1.0) * dt)
		changed = true
		if session.energy <= 0 then
			session.auraActive = false
			PlayerDataService.updateVisuals(player)
			PlayerDataService.notify(player, "Aura deactivated (Blue Energy depleted).", Color3.fromRGB(217, 168, 92))
			PlayerDataService.syncClient(player)
		end
	end
	if session.sprinting and isMoving then
		session.energy = math.max(0, session.energy - CombatConfig.SPRINT_STAMINA_DRAIN_PER_SEC * dt)
		changed = true
		if session.energy <= 0 then
			session.sprinting = false
			PlayerDataService.applyDerivedStats(player, false)
			CombatService.applyExtraEquipmentStats(player, session)
			PlayerDataService.syncClient(player)
		end
	elseif not session.auraActive and session.energy < session.maxEnergy then
		session.energy = math.min(session.maxEnergy, session.energy + CombatConfig.STAMINA_REGEN_PER_SEC * enRegenMult * dt)
		changed = true
	end
	if hum and hum.Health > 0 and hum.Health < hum.MaxHealth and (lowHpStylish or hpRegenMult > 1.0) then hum.Health = math.min(hum.MaxHealth, hum.Health + (hum.MaxHealth * 0.008 * hpRegenMult) * dt) end
	if not sAny.blocking and (sAny.posture or 0) > 0 and (now - (sAny.lastPostureHitTime or 0)) >= 1.2 then sAny.posture = math.max(0, (sAny.posture or 0) - 25 * math.max(0.60, 1.0 - (sAny.suppressionPostureRegenPenalty or 0)) * dt) end
	if p.foresightUnlocked and not session.foresightActive and session.foresightDodges < maxDodges and now >= (sAny.foresightLockedUntil or 0) then
		sAny.foresightRegenAccum = (sAny.foresightRegenAccum or 0) + dt
		if sAny.foresightRegenAccum >= CombatConfig.INSTINCT_REGEN_SEC then
			sAny.foresightRegenAccum -= CombatConfig.INSTINCT_REGEN_SEC
			session.foresightDodges = math.min(maxDodges, session.foresightDodges + 1)
			changed = true
		end
	end
	local f = if p.activeHerbId then SpiritHerbRegistry.get(p.activeHerbId) else nil
	if sAny.isFlying then
		local isShinmei = DevArsenalConfig.isDeveloperFruit(p.activeHerbId)
		if not ((isShinmei or (f ~= nil and f.mobility == "Flight")) and hum ~= nil and hum.Health > 0 and now >= (session.stunUntil or 0)) then
			CombatService.setPlayerFlying(player, session, false, 0)
			changed = true
		elseif not isShinmei then
			session.energy = math.max(0, session.energy - 4.0 * dt)
			changed = true
			if session.energy <= 0 then
				CombatService.setPlayerFlying(player, session, false, 0)
				PlayerDataService.notify(player, "Flight ended (Blue Energy depleted).", Color3.fromRGB(217, 168, 92))
			end
		end
	end
	if f and f.family == "Elemental" then
		local elMax = math.min(CombatConfig.ELEMENTAL_BAR_MAX_SCALED, CombatConfig.ELEMENTAL_BAR_MAX + p.auraStage + math.min(5, math.floor((p.masteryArchive["herb:" .. f.id] or 1) / 80)))
		if typeof(sAny.elementalBar) ~= "number" then sAny.elementalBar = elMax end
		sAny.elementalBarMax = elMax
		if sAny.elementalBar < elMax and now >= (session.stunUntil or 0) then
			sAny.elementalRegenAccum = (sAny.elementalRegenAccum or 0) + dt
			if sAny.elementalRegenAccum >= CombatConfig.ELEMENTAL_BAR_REGEN_SEC then
				sAny.elementalRegenAccum -= CombatConfig.ELEMENTAL_BAR_REGEN_SEC
				sAny.elementalBar = math.min(elMax, sAny.elementalBar + 1)
				changed = true
			end
		end
		player:SetAttribute("ElementalCharges", math.floor(sAny.elementalBar))
		player:SetAttribute("ElementalMax", math.floor(elMax))
	elseif f and f.family == "Beast" then
		if session.beastTransformed then
			CombatService.addFury(player, sAny, -(if (sAny.beastForm or "Hybrid") == "FullBeast" then 3.5 else 1.5) * dt)
			if CombatService.getFury(sAny) <= 0 then
				sAny.beastForm, session.beastTransformed = "Base", false
				player:SetAttribute("BeastForm", "Base")
				if char then BeastRigBuilder.clearTransformation(char) end
				PlayerDataService.notify(player, "Fury depleted — reverted to Base form.", Color3.fromRGB(217, 198, 128))
			end
		elseif (f.rarity == "Legendary" or f.rarity == "Mythical") and CombatService.getFury(sAny) < 100 then
			CombatService.addFury(player, sAny, 1.5 * dt)
		end
		player:SetAttribute("BeastForm", sAny.beastForm or "Base")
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
	if allowSync then
		local okSz, inSafe = pcall(CombatService.isPlayerInSafeZone, player)
		if okSz then
			local wasSafe = (sAny.inSafeZoneLast == true)
			sAny.inSafeZoneLast = (inSafe == true)
			if inSafe == true and not wasSafe and MarqueeSetPieceService and type(MarqueeSetPieceService.clearPlayerOnSafeZoneOrTransit) == "function" then
				pcall(MarqueeSetPieceService.clearPlayerOnSafeZoneOrTransit, player.UserId, "safe_zone")
			end
		end
		if HerbPodAndAwakeningService and type(HerbPodAndAwakeningService.enforceSafeZonePodGuard) == "function" then pcall(HerbPodAndAwakeningService.enforceSafeZonePodGuard, player) end
	end
	if changed and allowSync then PlayerDataService.syncClient(player) end
end

PlayerDataService.registerPreSaveTeardown(function(player: Player)
	SkillPhaseSpatialDispatch.cleanupPlayer(player.UserId)
	CrowdCombatDirector.cleanupTarget(player)
	if MarqueeSetPieceService and type(MarqueeSetPieceService.clearPlayer) == "function" then MarqueeSetPieceService.clearPlayer(player.UserId) end
	local s = PlayerDataService.getSession(player)
	if s then clearRaceActiveBuff(player, s :: any) end
end)

RunService.Heartbeat:Connect(function()
	local okClock, srvNow = pcall(function() return Workspace:GetServerTimeNow() end)
	if okClock and type(srvNow) == "number" then Workspace:SetAttribute("ServerSimClock", srvNow) end
end)

local VOID_SWEEP_CONTAINERS = { "TarosVfxPool", "WildSpiritHerbs", "SpawnedBoats", "SeaWreckageBuoys", "SeaDangerPatrols", "TarosEnemies" }
local function sweepVoidedDynamicProps()
	for _, containerName in ipairs(VOID_SWEEP_CONTAINERS) do
		local container = Workspace:FindFirstChild(containerName)
		if container then
			for _, child in ipairs(container:GetChildren()) do
				local isPlayerChar = child:IsA("Model") and Players:GetPlayerFromCharacter(child) ~= nil
				if not isPlayerChar and child:GetAttribute("SeabedSkirt") ~= true and child:GetAttribute("IsIsland") ~= true then
					local posY: number? = nil
					if child:IsA("BasePart") then
						posY = child.Position.Y
					elseif child:IsA("Model") then
						local p = child.PrimaryPart or child:FindFirstChildWhichIsA("BasePart", true)
						if p then posY = p.Position.Y end
					end
					if posY and posY < -250 then child:Destroy() end
				end
			end
		end
	end
end

task.spawn(function()
	local marqueeTick = if MarqueeSetPieceService then MarqueeSetPieceService.tick else nil
	local flashpointTick = if ServerFlashpointService then ServerFlashpointService.tick else nil
	local syncTimer, voidSweepTimer = 0, 0
	while true do
		local dt = 0.25
		task.wait(dt)
		syncTimer += dt
		voidSweepTimer += dt
		local now = os.clock()
		WorldBuilder.updateTitanTurtleShrine(now)
		if marqueeTick then marqueeTick(dt) end
		if flashpointTick then flashpointTick(dt) end
		if voidSweepTimer >= 5.0 then
			voidSweepTimer = 0
			sweepVoidedDynamicProps()
		end
		local allowSync = (syncTimer >= 0.5)
		if allowSync then syncTimer = 0 end
		for _, player in ipairs(Players:GetPlayers()) do
			local session = PlayerDataService.getSession(player)
			if session then tickPlayer(player, session, now, dt, allowSync) end
		end
	end
end)
