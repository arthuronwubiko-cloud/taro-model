--!strict
-- Zero-Trust RBAC Developer Arsenal Service:
--   * Slot [2] Shinmei Fruit (DevFruit_Shinmei)
--   * Slot [4] Pathway #31 Crown of the Sky (DevPathway_SkyCrown, Rank 0)
--   * 30.0s Unbreakable DeveloperTrueStun (overrides HitStunDecay & 1.75s Power Bomb counter-buffer)
--   * Guaranteed cleanup of DevTrueStunned & StasisInputContext (Priority = 5000) on PlayerRemoving, CharacterRemoving, and Humanoid.Died
--   * Profile-safe [C] Server Kick with Creator & peer-rank immunity guard
-- Strictly acyclic: depends only on Shared/* + AdminRBACService, PlayerDataService, TradingService, EnemyAIServer, TitleService.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CooldownConfig = require(Shared:WaitForChild("CooldownConfig"))
local DevArsenalConfig = require(Shared:WaitForChild("DevArsenalConfig"))
local MasteryConfig = require(Shared:WaitForChild("MasteryConfig"))
local Remotes = require(Shared:WaitForChild("Remotes"))

local AbilityCooldownService = require(script.Parent:WaitForChild("AbilityCooldownService"))
local AdminRBACService = require(script.Parent:WaitForChild("AdminRBACService"))
local EnemyAIServer = require(script.Parent:WaitForChild("EnemyAIServer"))
local LoadoutExclusivityService = require(script.Parent:WaitForChild("LoadoutExclusivityService"))
local PlayerDataService = require(script.Parent:WaitForChild("PlayerDataService"))
local TitleService = require(script.Parent:WaitForChild("TitleService"))
local TradingService = require(script.Parent:WaitForChild("TradingService"))

local DeveloperArsenalService = {}

local DEV_PATHWAY_ID: string = (DevArsenalConfig :: any).SKY_CROWN_PATHWAY_ID or "DevPathway_SkyCrown"
local DEV_PATHWAY_DEF: any = (DevArsenalConfig :: any).SKY_CROWN_PATHWAY_DEF or {
	id = DEV_PATHWAY_ID,
	name = "Crown of the Sky",
	accentColor = Color3.fromRGB(168, 182, 210),
	primaryColor = Color3.fromRGB(217, 206, 174),
}

local stasisCharConns: { [number]: { RBXScriptConnection } } = {}
local initialized = false

local ADMIN_MOVE_KEYS: { string } = { "Z", "X", "C", "V", "F", "G" }

local function isDevAuthorized(player: Player): boolean
	local rbacAny = AdminRBACService :: any
	local methodFn: ((any, Player) -> boolean)? = if type(rbacAny.IsAuthorizedDeveloper) == "function" then rbacAny.IsAuthorizedDeveloper else nil
	if methodFn then return methodFn(rbacAny, player) == true end
	return AdminRBACService.isAuthorizedDeveloper(player)
end

-- Q21 Auto-Loadout Eligibility:
--   * Explicit AdminWhitelist / CreatorType.User CreatorId / GetRolesInGroupAsync LeadDev+Owner (incl. 3696431759)
--   * Local Studio solo test UserId <= 0 OR explicit Workspace.StudioGrantAllAdminLoadout == true
--   * Strictly EXCLUDES un-whitelisted positive mock FTUE UserIds (101, 201, 800005, etc.) unless opted in!
function DeveloperArsenalService.isEligibleForAdminAutoLoadout(player: Player): boolean
	if not player then return false end
	local rbacAny = AdminRBACService :: any
	local explicitFn: ((Player) -> boolean)? = if type(rbacAny.isExplicitAdmin) == "function" then rbacAny.isExplicitAdmin else nil
	if explicitFn then
		if explicitFn(player) then return true end
	elseif isDevAuthorized(player) and not RunService:IsStudio() then
		return true
	end
	if RunService:IsStudio() then
		local uid = tonumber(player.UserId) or 0
		if uid <= 0 then return true end
		local optIn = false
		pcall(function() optIn = (Workspace:GetAttribute("StudioGrantAllAdminLoadout") == true) end)
		return optIn
	end
	return false
end

-- Grants verified auto-loadout Admins Slot [2] (DevFruit_Shinmei or already-chosen Herb) and
-- Slot [4] (DevPathway_SkyCrown @ Rank 0 or already-chosen Pathway @ Rank 1) with 600 Mastery
-- and all Rank V (*) move awakenings unlocked/enabled. Strips tampered dev IDs from non-admins.
function DeveloperArsenalService.ensureAdminFullMasteryAndEquip(player: Player, profileData: any, _opts: { reason: string?, hotSwap: boolean? }?): boolean
	if type(profileData) ~= "table" then return false end
	local changed = false
	if not DeveloperArsenalService.isEligibleForAdminAutoLoadout(player) then
		-- Zero public/trade leakage: strip any tampered developer IDs or Rank 0 on non-eligible players
		local explicitAdmin = false
		local rbacAny = AdminRBACService :: any
		local explicitFn: ((Player) -> boolean)? = if type(rbacAny.isExplicitAdmin) == "function" then rbacAny.isExplicitAdmin else nil
		if explicitFn then
			explicitAdmin = explicitFn(player) == true
		elseif not RunService:IsStudio() then
			explicitAdmin = isDevAuthorized(player)
		end
		if not explicitAdmin then
			if DevArsenalConfig.isDeveloperFruit(profileData.activeHerbId) then
				profileData.activeHerbId = profileData.archivedDevPrevHerbId
				changed = true
			end
			if DevArsenalConfig.isDeveloperPathway(profileData.activePathwayId) then
				profileData.activePathwayId = profileData.archivedDevPrevPathwayId
				local seaMinRank = MasteryConfig.SEA_PLAYER_MIN_RANK[profileData.currentSeaId or 1] or 7
				profileData.pathwayRank = math.max(seaMinRank, profileData.archivedDevPrevRank or 9)
				changed = true
			elseif profileData.pathwayRank == 0 then
				profileData.pathwayRank = MasteryConfig.SEA_PLAYER_MIN_RANK[profileData.currentSeaId or 1] or 7
				changed = true
			end
			if type(profileData.unlockedTitles) == "table" and profileData.unlockedTitles[DevArsenalConfig.SHINMEI_TITLE_ID] then
				profileData.unlockedTitles[DevArsenalConfig.SHINMEI_TITLE_ID] = nil
				changed = true
			end
		end
		return changed
	end

	-- Slot [2]: DevFruit_Shinmei (preserve already-chosen Spirit Herb)
	if type(profileData.activeHerbId) ~= "string" or profileData.activeHerbId == "" then
		profileData.activeHerbId = DevArsenalConfig.SHINMEI_FRUIT_ID
		changed = true
	end
	local herbId: string = profileData.activeHerbId

	-- Slot [4]: DevPathway_SkyCrown @ Rank 0 (or preserve already-chosen public Pathway @ Rank 1)
	if type(profileData.activePathwayId) ~= "string" or profileData.activePathwayId == "" then
		profileData.activePathwayId = DEV_PATHWAY_ID
		profileData.pathwayRank = 0
		changed = true
	elseif DevArsenalConfig.isDeveloperPathway(profileData.activePathwayId) or profileData.activePathwayId == DEV_PATHWAY_ID then
		if profileData.pathwayRank ~= 0 then
			profileData.pathwayRank = 0
			changed = true
		end
	else
		if profileData.pathwayRank ~= 1 then
			profileData.pathwayRank = 1
			changed = true
		end
	end
	local pathwayId: string = profileData.activePathwayId

	-- Grant 600 Mastery & Demigod unlock
	profileData.masteryArchive = profileData.masteryArchive or {}
	local herbKey = "herb:" .. herbId
	local pathKey = "pathway:" .. pathwayId
	if (profileData.masteryArchive[herbKey] or 0) < 600 then
		profileData.masteryArchive[herbKey] = 600
		changed = true
	end
	if (profileData.masteryArchive[pathKey] or 0) < 600 then
		profileData.masteryArchive[pathKey] = 600
		changed = true
	end
	if profileData.demigodUnlocked ~= true then
		profileData.demigodUnlocked = true
		changed = true
	end

	-- Unlock & enable ALL Rank V (*) move awakenings for active Herb & Pathway
	profileData.awakenedMoves = profileData.awakenedMoves or {}
	profileData.awakenedMoveToggles = profileData.awakenedMoveToggles or {}
	profileData.awakenedMoveToggles[herbKey] = profileData.awakenedMoveToggles[herbKey] or {}
	profileData.awakenedMoveToggles[pathKey] = profileData.awakenedMoveToggles[pathKey] or {}
	for _, mk in ipairs(ADMIN_MOVE_KEYS) do
		local hMoveKey = herbKey .. ":" .. mk
		local pMoveKey = pathKey .. ":" .. mk
		if profileData.awakenedMoves[hMoveKey] ~= true then
			profileData.awakenedMoves[hMoveKey] = true
			changed = true
		end
		if profileData.awakenedMoves[pMoveKey] ~= true then
			profileData.awakenedMoves[pMoveKey] = true
			changed = true
		end
		if profileData.awakenedMoveToggles[herbKey][mk] ~= true then
			profileData.awakenedMoveToggles[herbKey][mk] = true
			changed = true
		end
		if profileData.awakenedMoveToggles[pathKey][mk] ~= true then
			profileData.awakenedMoveToggles[pathKey][mk] = true
			changed = true
		end
	end

	profileData.unlockedTitles = profileData.unlockedTitles or {}
	if profileData.unlockedTitles[DevArsenalConfig.SHINMEI_TITLE_ID] ~= true then
		profileData.unlockedTitles[DevArsenalConfig.SHINMEI_TITLE_ID] = true
		changed = true
	end

	pcall(function() player:SetAttribute("AdminFullMasteryReady", true) end)
	return changed
end

local function disableStasisInputContext(player: Player)
	pcall(function()
		local pg = player:FindFirstChildOfClass("PlayerGui")
		local folder = pg and pg:FindFirstChild("TarosInputContexts")
		local ctx = folder and folder:FindFirstChild("StasisInputContext")
		if ctx then
			local ctxAny: any = ctx
			ctxAny.Enabled = false
		end
	end)
end

local function disconnectStasisConns(userId: number)
	local list = stasisCharConns[userId]
	if list then
		for _, conn in ipairs(list) do
			conn:Disconnect()
		end
		stasisCharConns[userId] = nil
	end
end

local function fireVfxNearby(pos: Vector3, radius: number, payload: { [string]: any }) EnemyAIServer.fireCombatFeedbackNearby(pos, radius, payload, {}) end

local function isTargetProtected(caster: Player, targetPlayer: Player): boolean
	if caster == targetPlayer then return true end
	local isUserCreator = true
	local okCt, ct = pcall(function() return (game :: any).CreatorType end)
	if okCt and ct ~= nil then
		local okEq, eq = pcall(function() return ct == Enum.CreatorType.User end)
		if okEq and eq == true then
			isUserCreator = true
		else
			local okGrp, isGrp = pcall(function() return ct == Enum.CreatorType.Group end)
			if okGrp and isGrp == true then
				isUserCreator = false
			else
				local okName, name = pcall(function() return ct.Name end)
				if okName and typeof(name) == "string" then
					isUserCreator = (name == "User")
				elseif type(ct) == "string" then
					isUserCreator = (ct == "User")
				end
			end
		end
	end
	if isUserCreator and game.CreatorId > 0 and targetPlayer.UserId == game.CreatorId then return true end
	return AdminRBACService.getRankWeight(caster) <= AdminRBACService.getRankWeight(targetPlayer)
end

local function findNearestPlayerTarget(caster: Player, aimPos: Vector3, maxRange: number, maxConeDist: number): Player?
	local casterChar = caster.Character
	local cHrp = casterChar and casterChar:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not cHrp then return nil end

	local best: Player? = nil
	local bestScore = math.huge
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= caster and p.Character then
			local hrp = p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local hum = p.Character:FindFirstChildOfClass("Humanoid")
			if hrp and hum and hum.Health > 0 then
				local fromCaster = (hrp.Position - cHrp.Position).Magnitude
				local fromAim = (hrp.Position - aimPos).Magnitude
				if fromCaster <= maxRange and fromAim <= maxConeDist and fromAim < bestScore then
					bestScore = fromAim
					best = p
				end
			end
		end
	end
	return best
end

local function findPlayersInRadius(caster: Player, center: Vector3, radius: number): { Player }
	local out: { Player } = {}
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= caster and p.Character then
			local hrp = p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local hum = p.Character:FindFirstChildOfClass("Humanoid")
			if hrp and hum and hum.Health > 0 and (hrp.Position - center).Magnitude <= radius then table.insert(out, p) end
		end
	end
	return out
end

function DeveloperArsenalService.getDevStatus(player: Player): { [string]: any }?
	if not isDevAuthorized(player) then return nil end
	local sess = PlayerDataService.getSession(player)
	if not sess then return nil end
	local p = sess.profile :: any
	return {
		authorized = true,
		role = AdminRBACService.getRole(player),
		shinmeiEquipped = DevArsenalConfig.isDeveloperFruit(p.activeHerbId),
		devPathwayEquipped = DevArsenalConfig.isDeveloperPathway(p.activePathwayId) or p.activePathwayId == DEV_PATHWAY_ID,
		pathwayRank = p.pathwayRank or 9,
		devFlags = sess.devFlags,
		simulatePlayerCooldowns = AbilityCooldownService.isDevSimulatingCooldowns(player),
		devCooldownExempt = AbilityCooldownService.isDeveloperExempt(player),
	}
end

local function pushDevStatus(player: Player)
	local snap = DeveloperArsenalService.getDevStatus(player)
	if snap then Remotes.getEvent("DevArsenalSync"):FireClient(player, snap) end
end

function DeveloperArsenalService.clearStasisState(target: Player, emitReleaseVfx: boolean?)
	local sess = PlayerDataService.getSession(target)
	if sess then
		sess.devTrueStunUntil = 0
		sess.devTrueStunCasterId = nil
		sess.stunUntil = 0
	end
	pcall(function() target:SetAttribute("DevTrueStunned", false) end)
	disableStasisInputContext(target)
	if target.Parent then
		if sess then pcall(PlayerDataService.applyDerivedStats, target, false) end
		if emitReleaseVfx then
			local char = target.Character
			local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
			if hrp then fireVfxNearby(hrp.Position, 160, {
				kind = "ShinmeiStasisRelease",
				targetUserId = target.UserId,
				position = hrp.Position,
			}) end
		end
		if sess then pcall(PlayerDataService.syncClient, target) end
	end
end

local function bindStasisLifecycle(player: Player)
	disconnectStasisConns(player.UserId)
	local list: { RBXScriptConnection } = {}
	stasisCharConns[player.UserId] = list

	local function onCharacter(char: Model)
		local hum = char:FindFirstChildOfClass("Humanoid") or char:WaitForChild("Humanoid", 3)
		if hum and hum:IsA("Humanoid") and hum.Parent then table.insert(list, hum.Died:Connect(function() DeveloperArsenalService.clearStasisState(player, false) end)) end
	end

	if player.Character then task.spawn(onCharacter, player.Character) end
	if player.CharacterAdded then table.insert(list, player.CharacterAdded:Connect(onCharacter)) end
	if player.CharacterRemoving then table.insert(list, player.CharacterRemoving:Connect(function() DeveloperArsenalService.clearStasisState(player, false) end)) end
end

function DeveloperArsenalService.init()
	if initialized then return end
	initialized = true
	LoadoutExclusivityService.setAdminSwapHook(function(plr: any, prof: any, opts: any) return DeveloperArsenalService.ensureAdminFullMasteryAndEquip(plr, prof, opts) end)
	if type(Players.GetPlayers) == "function" then
		for _, plr in ipairs(Players:GetPlayers()) do
			bindStasisLifecycle(plr)
		end
	end
	if Players.PlayerAdded then Players.PlayerAdded:Connect(function(plr: Player) bindStasisLifecycle(plr) end) end
	if Players.PlayerRemoving then Players.PlayerRemoving:Connect(function(plr: Player)
		DeveloperArsenalService.clearStasisState(plr, false)
		disconnectStasisConns(plr.UserId)
	end) end
end

function DeveloperArsenalService.equipShinmei(actor: Player, target: Player?): (boolean, string)
	if not isDevAuthorized(actor) then return false, "[RBAC GUARD] Requires LeadDev+ role." end
	local t = target or actor
	if not isDevAuthorized(t) then return false, "[RBAC GUARD] Shinmei Fruit can only be equipped by authorized Developers." end
	local sess = PlayerDataService.getSession(t)
	if not sess then return false, "Target session not loaded." end
	local p = sess.profile :: any
	if DevArsenalConfig.isDeveloperFruit(p.activeHerbId) then
		-- Toggle OFF -> restore archived normal Spirit Herb
		p.activeHerbId = p.archivedDevPrevHerbId
		p.archivedDevPrevHerbId = nil
		sess.dirty = true
		PlayerDataService.updateVisuals(t)
		PlayerDataService.syncClient(t)
		pushDevStatus(t)
		return true, "Shinmei Fruit unequipped (previous Spirit Herb restored)."
	end

	p.archivedDevPrevHerbId = p.activeHerbId
	p.activeHerbId = DevArsenalConfig.SHINMEI_FRUIT_ID
	sess.activeHotbarSlot = 2
	sess.dirty = true
	TitleService.unlock(t, p, DevArsenalConfig.SHINMEI_TITLE_ID)
	PlayerDataService.updateVisuals(t)
	PlayerDataService.syncClient(t)
	pushDevStatus(t)
	return true, "Equipped Shinmei Fruit [Slot 2] (previous Spirit Herb archived)."
end

function DeveloperArsenalService.equipDevPathway(actor: Player, target: Player?): (boolean, string)
	if not isDevAuthorized(actor) then return false, "[RBAC GUARD] Requires LeadDev+ role." end
	local t = target or actor
	if not isDevAuthorized(t) then return false, "[RBAC GUARD] Pathway #31 can only be equipped by authorized Developers." end
	local sess = PlayerDataService.getSession(t)
	if not sess then return false, "Target session not loaded." end
	local p = sess.profile :: any
	if DevArsenalConfig.isDeveloperPathway(p.activePathwayId) or p.activePathwayId == DEV_PATHWAY_ID then
		-- Toggle OFF -> restore archived normal Pathway & Rank
		p.activePathwayId = p.archivedDevPrevPathwayId
		p.pathwayRank = p.archivedDevPrevRank or 9
		p.archivedDevPrevPathwayId = nil
		p.archivedDevPrevRank = nil
		sess.dirty = true
		PlayerDataService.updateVisuals(t)
		PlayerDataService.syncClient(t)
		pushDevStatus(t)
		return true, "Pathway #31 unequipped (previous Pathway & Rank restored)."
	end

	p.archivedDevPrevPathwayId = p.activePathwayId
	p.archivedDevPrevRank = p.pathwayRank or 9
	p.activePathwayId = DEV_PATHWAY_ID
	p.pathwayRank = 0
	p.masteryArchive["pathway:" .. DEV_PATHWAY_ID] = 600
	sess.activeHotbarSlot = 4
	sess.dirty = true
	TitleService.unlock(t, p, DevArsenalConfig.SHINMEI_TITLE_ID)
	PlayerDataService.updateVisuals(t)
	PlayerDataService.syncClient(t)
	pushDevStatus(t)
	return true, "Equipped Pathway #31: Crown of the Sky (Rank 0) [Slot 4]."
end

function DeveloperArsenalService.setRank(actor: Player, target: Player, rank: number): (boolean, string)
	if not isDevAuthorized(actor) then return false, "[RBAC GUARD] Requires LeadDev+ role." end
	local sess = PlayerDataService.getSession(target)
	if not sess then return false, "Target session not loaded." end
	local p = sess.profile :: any
	local clamped = math.clamp(math.floor(rank), 0, 9)
	if clamped == 0 and not isDevAuthorized(target) then return false, "[RBAC GUARD] Rank 0 is strictly restricted to authorized Developers." end
	if clamped == 0 then
		p.pathwayRank = 0
		TitleService.unlock(target, p, DevArsenalConfig.SHINMEI_TITLE_ID)
	else
		local seaLimits = (MasteryConfig :: any).SEA_PLAYER_MIN_RANK or {}
		local seaMin = seaLimits[p.currentSeaId or 1] or 7
		if not isDevAuthorized(target) then clamped = math.max(seaMin, clamped) end
		p.pathwayRank = clamped
	end
	sess.dirty = true
	PlayerDataService.syncClient(target)
	pushDevStatus(target)
	return true, string.format("Set %s Pathway Rank -> %d.", target.Name, clamped)
end

function DeveloperArsenalService.setDevCooldownSim(actor: Player, enabled: boolean): (boolean, string)
	if not isDevAuthorized(actor) then return false, "[RBAC GUARD] Requires LeadDev+ role." end
	local sess = PlayerDataService.getSession(actor)
	if not sess then return false, "Session unavailable." end
	local flag = enabled == true
	sess.devFlags.simulatePlayerCooldowns = flag
	sess.devFlags.zeroCooldown = not flag
	AbilityCooldownService.setDevSimulateCooldowns(actor, flag)
	PlayerDataService.syncClient(actor)
	pushDevStatus(actor)
	return true, if flag then "QA Mode: Simulating Normal Player Cooldowns [ON]" else "Developer Zero-Cooldown Exemption RESTORED [0.0s CD]"
end

function DeveloperArsenalService.setDevFlags(actor: Player, patch: { [string]: any }): (boolean, string)
	if not isDevAuthorized(actor) then return false, "[RBAC GUARD] Requires LeadDev+ role." end
	local sess = PlayerDataService.getSession(actor)
	if not sess then return false, "Session unavailable." end
	local curFlags = sess.devFlags :: any
	local merged: { [string]: any } = {
		m1OneShot = if typeof(patch.m1OneShot) == "boolean" then patch.m1OneShot else curFlags.m1OneShot,
		infiniteEnergy = if typeof(patch.infiniteEnergy) == "boolean" then patch.infiniteEnergy else curFlags.infiniteEnergy,
		rank0Suppression = if typeof(patch.rank0Suppression) == "boolean" then patch.rank0Suppression else curFlags.rank0Suppression,
		flightPhase = if typeof(patch.flightPhase) == "boolean" then patch.flightPhase else curFlags.flightPhase,
		flightSpeed = if typeof(patch.flightSpeed) == "number" then patch.flightSpeed else curFlags.flightSpeed,
	}
	if typeof(patch.simulatePlayerCooldowns) == "boolean" then
		merged.simulatePlayerCooldowns = patch.simulatePlayerCooldowns
		merged.zeroCooldown = not patch.simulatePlayerCooldowns
	elseif typeof(patch.zeroCooldown) == "boolean" then
		merged.zeroCooldown = patch.zeroCooldown
		merged.simulatePlayerCooldowns = not patch.zeroCooldown
	else
		merged.simulatePlayerCooldowns = curFlags.simulatePlayerCooldowns == true
		merged.zeroCooldown = not merged.simulatePlayerCooldowns
	end
	sess.devFlags = DevArsenalConfig.sanitizeDevFlags(merged)
	local sanitized = sess.devFlags :: any
	AbilityCooldownService.setDevSimulateCooldowns(actor, sanitized.simulatePlayerCooldowns)
	actor:SetAttribute("FlightPhase", sanitized.flightPhase)
	PlayerDataService.syncClient(actor)
	pushDevStatus(actor)
	return true,
		string.format(
			"Flags: M1OneShot=%s ZeroCD=%s SimCD=%s InfEnergy=%s Rank0Supp=%s Phase=%s",
			tostring(sanitized.m1OneShot),
			tostring(sanitized.zeroCooldown),
			tostring(sanitized.simulatePlayerCooldowns),
			tostring(sanitized.infiniteEnergy),
			tostring(sanitized.rank0Suppression),
			tostring(sanitized.flightPhase)
		)
end

function DeveloperArsenalService.releaseDeveloperTrueStun(_actor: Player?, target: Player): (boolean, string)
	local sess = PlayerDataService.getSession(target)
	if not sess then
		DeveloperArsenalService.clearStasisState(target, false)
		return false, "Target session not loaded."
	end
	DeveloperArsenalService.clearStasisState(target, true)
	return true, "Released Shinmei Stasis on " .. target.Name
end

-- Unbreakable 30.0s DeveloperTrueStun: overrides HitStunDecay, clears 1.75s counter-buffer, blocks cleanses/mobility.
-- Recasting on an already-sealed target acts as an early-release toggle.
function DeveloperArsenalService.applyDeveloperTrueStun(target: Player, durationSec: number, caster: Player): (boolean, string)
	if not isDevAuthorized(caster) then return false, "[RBAC GUARD] Unauthorized True Stun." end
	local tSess = PlayerDataService.getSession(target)
	if not tSess then return false, "Target session not loaded." end
	local now = os.clock()
	if now < (tSess.devTrueStunUntil or 0) then return DeveloperArsenalService.releaseDeveloperTrueStun(caster, target) end
	if isTargetProtected(caster, target) then return false, "[RBAC GUARD] Cannot seal Universe Creator or equal/higher-tier Developer." end
	if not stasisCharConns[target.UserId] then bindStasisLifecycle(target) end
	local dur = math.max(1.0, durationSec)
	tSess.devTrueStunUntil = now + dur
	tSess.devTrueStunCasterId = caster.UserId
	tSess.stunUntil = now + dur
	tSess.bufferedCounterKey = nil
	local tSessAny: any = tSess
	tSessAny.bufferedCounterPayload = nil
	tSess.sprinting = false
	tSessAny.blocking = false
	target:SetAttribute("DevTrueStunned", true)
	target:SetAttribute("IsBlocking", false)

	local char = target.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if hum then
		hum.WalkSpeed = 0
		hum.JumpHeight = 0
	end
	if hrp then
		hrp.AssemblyLinearVelocity = Vector3.zero
		hrp.AssemblyAngularVelocity = Vector3.zero
		fireVfxNearby(hrp.Position, 200, {
			kind = "ShinmeiStasisLock",
			targetUserId = target.UserId,
			position = hrp.Position,
			duration = dur,
		})
	end
	PlayerDataService.syncClient(target)
	return true, string.format("Sealed %s in Shinmei Stasis (%.1fs).", target.Name, dur)
end

local function executeErasureOnHumanoid(hum: Humanoid, pos: Vector3, isPlayer: boolean)
	if hum.Health <= 0 then return end
	if isPlayer then pcall(function() hum.BreakJointsOnDeath = false end) end
	hum.Health = 0
	fireVfxNearby(pos, 260, {
		kind = "ShinmeiErasure",
		position = pos,
		color = DevArsenalConfig.SHINMEI_FRUIT_DEF.primaryColor,
	})
end

function DeveloperArsenalService.handleDevM1(player: Player, session: any, aimPos: Vector3, isSlot4: boolean): boolean
	if not isDevAuthorized(player) then return false end
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp then return false end

	local oneShot = session.devFlags and session.devFlags.m1OneShot == true
	local hitPos = hrp.Position + (if (aimPos - hrp.Position).Magnitude > 0.1 then (aimPos - hrp.Position).Unit else hrp.CFrame.LookVector) * 14
	local col = if isSlot4 then DEV_PATHWAY_DEF.accentColor else DevArsenalConfig.SHINMEI_FRUIT_DEF.primaryColor
	fireVfxNearby(hitPos, 140, {
		kind = "SkillVfx",
		key = "Z",
		position = hrp.Position,
		targetPos = hitPos,
		color = col,
		radius = 12,
	})

	-- NPC targets
	for _, m in ipairs(EnemyAIServer.getEnemiesFolder():GetChildren()) do
		if m:IsA("Model") then
			local e = EnemyAIServer.getEnemyFromModel(m)
			if e and e.alive and (e.root.Position - hitPos).Magnitude <= 16 then
				if oneShot then
					executeErasureOnHumanoid(e.humanoid, e.root.Position, false)
				else
					local dmg = math.max(0, e.humanoid.Health - 1)
					if dmg > 0 then e.humanoid.Health = 1 end
				end
			end
		end
	end

	-- Player targets (default 1 HP Inspect mode; True One-Shot only when toggled ON)
	for _, tp in ipairs(findPlayersInRadius(player, hitPos, 16)) do
		if not isTargetProtected(player, tp) then
			local tHum = tp.Character and tp.Character:FindFirstChildOfClass("Humanoid")
			local tHrp = tp.Character and tp.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if tHum and tHrp then
				if oneShot then
					executeErasureOnHumanoid(tHum, tHrp.Position, true)
				else
					tHum.Health = math.max(1, tHum.Health - math.min(tHum.Health - 1, math.max(1, tHum.MaxHealth * 0.25)))
				end
			end
		end
	end
	return true
end

function DeveloperArsenalService.handleDevSkill(player: Player, session: any, slot: number, key: string, payload: any, setFlyingFn: (Player, any, boolean, number?) -> ()): boolean
	if not isDevAuthorized(player) then
		AdminRBACService.recordAudit(player, "None", "UnauthorizedDevSkill", player.UserId, "slot=" .. tostring(slot) .. " key=" .. key)
		return false
	end
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp then return false end

	local devItemId = if slot == 4 then DEV_PATHWAY_ID else DevArsenalConfig.SHINMEI_FRUIT_ID
	local skillUid = CooldownConfig.forSlotSkill(slot, devItemId, key)
	if not AbilityCooldownService.beginUse(player, skillUid) then return false end
	local simCd = (CooldownConfig.SIM_DEV_SKILL_CDS :: any)[string.upper(key)] or 5.0
	local function finishDevCast(): boolean
		AbilityCooldownService.commitPostUse(player, skillUid, simCd)
		return true
	end

	local aimPos = if typeof(payload.targetPos) == "Vector3" then payload.targetPos elseif typeof(payload.aimPos) == "Vector3" then payload.aimPos else (hrp.Position + hrp.CFrame.LookVector * 60)
	local isHold = (tonumber(payload.chargeDuration) or 0) >= 0.35
	local isPathway = (slot == 4)

	if key == "Z" then
		-- [Z] Absolute Erasure / Sky Crown Decree (True One-Shot)
		local rad = if isHold then (if isPathway then DevArsenalConfig.DECREE_HOLD_RADIUS else DevArsenalConfig.ERASURE_HOLD_RADIUS) else 22
		local targetCenter = aimPos
		if (targetCenter - hrp.Position).Magnitude > DevArsenalConfig.ERASURE_RANGE then targetCenter = hrp.Position + (targetCenter - hrp.Position).Unit * DevArsenalConfig.ERASURE_RANGE end
		fireVfxNearby(targetCenter, 280, {
			kind = "ShinmeiErasure",
			position = targetCenter,
			radius = rad,
			color = if isPathway then DEV_PATHWAY_DEF.accentColor else DevArsenalConfig.SHINMEI_FRUIT_DEF.primaryColor,
		})
		for _, m in ipairs(EnemyAIServer.getEnemiesFolder():GetChildren()) do
			if m:IsA("Model") then
				local e = EnemyAIServer.getEnemyFromModel(m)
				if e and e.alive and (e.root.Position - targetCenter).Magnitude <= rad then executeErasureOnHumanoid(e.humanoid, e.root.Position, false) end
			end
		end
		for _, tp in ipairs(findPlayersInRadius(player, targetCenter, rad)) do
			if not isTargetProtected(player, tp) then
				local tHum = tp.Character and tp.Character:FindFirstChildOfClass("Humanoid")
				local tHrp = tp.Character and tp.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
				if tHum and tHrp then executeErasureOnHumanoid(tHum, tHrp.Position, true) end
			end
		end
		return finishDevCast()
	elseif key == "X" then
		-- [X] Thirty-Second Stasis / Sky Seal (30.0s Unbreakable True Stun + early-release toggle)
		local targets: { Player } = {}
		if isHold then
			targets = findPlayersInRadius(player, aimPos, DevArsenalConfig.STASIS_AOE_RADIUS)
		else
			local single = findNearestPlayerTarget(player, aimPos, DevArsenalConfig.STASIS_RANGE, 40)
			if single then table.insert(targets, single) end
		end
		for _, tp in ipairs(targets) do
			local ok, msg = DeveloperArsenalService.applyDeveloperTrueStun(tp, DevArsenalConfig.TRUE_STUN_DURATION_SEC, player)
			PlayerDataService.notify(player, msg, if ok then Color3.fromRGB(217, 198, 112) else Color3.fromRGB(217, 118, 118))
		end
		if #targets == 0 then PlayerDataService.notify(player, "Shinmei Stasis: no player target in range.", Color3.fromRGB(212, 204, 174)) end
		return finishDevCast()
	elseif key == "C" then
		-- [C] Divine Banishment / Sky Rift Eviction (Profile-Safe Single-Session Kick)
		local target = findNearestPlayerTarget(player, aimPos, DevArsenalConfig.BANISHMENT_RANGE, 42)
		if not target then
			PlayerDataService.notify(player, "Divine Banishment: aim at a Player target within 280 studs.", Color3.fromRGB(217, 192, 98))
			AbilityCooldownService.cancelUse(player, skillUid)
			return true
		end
		local canKick, reason = AdminRBACService.canEvictTarget(player, target)
		if not canKick then
			PlayerDataService.notify(player, reason, Color3.fromRGB(217, 112, 112))
			AbilityCooldownService.cancelUse(player, skillUid)
			return true
		end
		local tHrp = target.Character and target.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if tHrp then fireVfxNearby(tHrp.Position, 260, {
			kind = "ShinmeiBanishment",
			position = tHrp.Position,
			targetUserId = target.UserId,
		}) end
		local casterRole = AdminRBACService.getRole(player)
		local casterId = player.UserId
		local targetId = target.UserId
		local kickMsg = if isPathway then "You have been evicted from this server by the Crown of the Sky." else "You have been banished from this server by the Shinmei Fruit."
		task.delay(DevArsenalConfig.KICK_WITNESS_DELAY_SEC, function()
			if not target or not target.Parent then return end
			DeveloperArsenalService.clearStasisState(target, false)
			TradingService.cancelActiveTradeFor(target, "Trade cancelled: partner was removed from the server.")
			PlayerDataService.endSessionAndSave(target)
			AdminRBACService.recordAudit(player, casterRole, "ShinmeiServerKick", targetId, "ModeratorId=" .. tostring(casterId))
			target:Kick(kickMsg)
		end)
		PlayerDataService.notify(player, string.format("Banishing %s (profile-safe single-session kick)...", target.Name), Color3.fromRGB(217, 198, 118))
		return finishDevCast()
	elseif key == "V" then
		if isPathway then
			if isHold then
				local newState = not (session.devFlags and session.devFlags.rank0Suppression == true)
				DeveloperArsenalService.setDevFlags(player, { rank0Suppression = newState })
				PlayerDataService.notify(player, "Rank 0 Presence Suppression: " .. (if newState then "ON" else "OFF"), Color3.fromRGB(196, 182, 217))
			else
				for _, tp in ipairs(Players:GetPlayers()) do
					local tHrp = tp.Character and tp.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
					local tHum = tp.Character and tp.Character:FindFirstChildOfClass("Humanoid")
					if tHrp and tHum and (tHrp.Position - hrp.Position).Magnitude <= DevArsenalConfig.RESTORATION_RADIUS then
						tHum.Health = tHum.MaxHealth
						local ts = PlayerDataService.getSession(tp)
						if ts then
							ts.energy = ts.maxEnergy
							table.clear(ts.skillCooldowns)
							AbilityCooldownService.clearAll(tp)
							PlayerDataService.syncClient(tp)
						end
					end
				end
				PlayerDataService.notify(player, "Sky Crown Restoration: healed & reset cooldowns within 120 studs.", Color3.fromRGB(156, 217, 192))
			end
		else
			local count = EnemyAIServer.purgeNear(hrp.Position, DevArsenalConfig.HORIZON_PURGE_RADIUS)
			PlayerDataService.notify(player, string.format("Shinmei Horizon Purge: cleared %d hostile NPC(s) within 250 studs.", count), Color3.fromRGB(217, 198, 128))
		end
		return finishDevCast()
	elseif key == "F" then
		if isPathway then
			-- Sky Vault Step: instant zero-CD teleport to cursor
			local dest = aimPos + Vector3.new(0, 4, 0)
			if (dest - hrp.Position).Magnitude > 600 then dest = hrp.Position + (dest - hrp.Position).Unit * 600 end
			hrp.CFrame = CFrame.new(dest)
			fireVfxNearby(dest, 160, { kind = "DodgeFlash", position = dest })
		else
			local speed = (session.devFlags and session.devFlags.flightSpeed) or DevArsenalConfig.FLIGHT_SPEED_DEFAULT
			local currentlyFlying = (session :: any).isFlying == true
			setFlyingFn(player, session, not currentlyFlying, speed)
			player:SetAttribute("FlightPhase", (not currentlyFlying) and session.devFlags.flightPhase == true)
		end
		return finishDevCast()
	elseif key == "G" then
		if isPathway then
			fireVfxNearby(hrp.Position + Vector3.new(0, 18, 0), 280, {
				kind = "SkyCrownCanopy",
				position = hrp.Position + Vector3.new(0, 18, 0),
				radius = DevArsenalConfig.CATHEDRAL_CANOPY_RADIUS,
			})
			PlayerDataService.notify(player, "Crown of the Sky canopy manifested (180-stud canopy).", Color3.fromRGB(217, 206, 174))
		else
			local frozen = EnemyAIServer.freezeDome(hrp.Position, DevArsenalConfig.CHRONOS_DOME_RADIUS, DevArsenalConfig.CHRONOS_DOME_DURATION)
			fireVfxNearby(hrp.Position, 360, {
				kind = "ShinmeiChronosDome",
				position = hrp.Position,
				radius = DevArsenalConfig.CHRONOS_DOME_RADIUS,
				duration = DevArsenalConfig.CHRONOS_DOME_DURATION,
			})
			PlayerDataService.notify(player, string.format("Chronos Freeze Dome: paused %d NPC(s) for %.0fs.", frozen, DevArsenalConfig.CHRONOS_DOME_DURATION), Color3.fromRGB(217, 198, 138))
		end
		return finishDevCast()
	end

	AbilityCooldownService.cancelUse(player, skillUid)
	return false
end

return DeveloperArsenalService
