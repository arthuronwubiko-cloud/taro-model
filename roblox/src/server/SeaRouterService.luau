--!strict
-- Cross-Sea Router Service (Place 1 -> Place 2 / Place 3 Horizon)
-- Uses TeleportService:TeleportAsync exclusively (zero deprecated Teleport / TeleportPartyAsync / TeleportToPlaceAsync).
-- Releases DataStore session lock cleanly under an atomic transaction mutex before teleporting and tolerates single-place Studio mode safely.

local HttpService = game:GetService("HttpService")
local MemoryStoreService = game:GetService("MemoryStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TeleportService = game:GetService("TeleportService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Islands = require(Shared:WaitForChild("Islands"))
local ProfileSchema = require(Shared:WaitForChild("ProfileSchema"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local RemoteSanitizer = require(Shared:WaitForChild("RemoteSanitizer"))

local PlayerDataService = require(script.Parent:WaitForChild("PlayerDataService"))

local TRANSIT_MAP_NAME = "TarosSeaTransit_v1"
local TRANSIT_TTL_SEC = 45
local GATE_PROXIMITY_STUDS = 140
local SEA2_MIN_LEVEL = 1850
local SEA3_MIN_LEVEL = 3250

local SeaRouterService = {}
local initialized = false
local transitMap: MemoryStoreHashMap? = nil
local inSeaTransitByUser: { [number]: boolean } = {}

local function setInSeaTransit(player: Player, active: boolean)
	inSeaTransitByUser[player.UserId] = if active then true else nil
	pcall(function() player:SetAttribute("InSeaTransit", active) end)
end

function SeaRouterService.isInSeaTransit(player: Player): boolean return inSeaTransitByUser[player.UserId] == true or player:GetAttribute("InSeaTransit") == true end

function SeaRouterService.getCurrentSeaId(): number
	local attr = nil
	pcall(function() attr = Workspace:GetAttribute("TargetSeaId") end)
	local parsed = RemoteSanitizer.intRange(attr, 1, 3)
	if parsed then return parsed end
	local curPlaceId = 0
	pcall(function() curPlaceId = game.PlaceId end)
	if curPlaceId > 0 then
		for seaId = 1, 3 do
			if ProfileSchema.getPlaceId(seaId) == curPlaceId then return seaId end
		end
	end
	return 1
end

do
	local ok, mapOrErr = pcall(function() return MemoryStoreService:GetHashMap(TRANSIT_MAP_NAME) end)
	if ok then transitMap = mapOrErr end
end

local function isNearSeaGate(player: Player, targetSeaId: number, alreadyUnlocked: boolean): boolean
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp then return false end
	local gateIsl = Islands.getByIndex(20)
	if gateIsl then
		local d = (Vector3.new(hrp.Position.X, 0, hrp.Position.Z) - Vector3.new(gateIsl.center.X, 0, gateIsl.center.Z)).Magnitude
		if d <= (gateIsl.radius + GATE_PROXIMITY_STUDS) then return true end
	end
	if alreadyUnlocked and targetSeaId >= 2 then
		local hub = Islands.getByIndex(0)
		if hub then
			local d = (Vector3.new(hrp.Position.X, 0, hrp.Position.Z) - Vector3.new(hub.center.X, 0, hub.center.Z)).Magnitude
			if d <= (hub.radius + GATE_PROXIMITY_STUDS) then return true end
		end
	end
	return false
end

local function summarizeChecklist(checklist: { ProfileSchema.EligibilityItem }): string
	local missing: { string } = {}
	for _, item in ipairs(checklist) do
		if not item.met then table.insert(missing, string.format("%s (%s / %s)", item.label, item.currentText, item.requiredText)) end
	end
	if #missing == 0 then return "All Second Sea requirements met!" end
	return "Missing: " .. table.concat(missing, ", ")
end

local function handleSeaRouterAction(player: Player, payload: any)
	if not RemoteSanitizer.checkRateLimit("SeaRouterAction", player.UserId, 3, 2.0) then return end
	if not RemoteSanitizer.assertSafeTable(payload, 2, 12) then return end
	local action = RemoteSanitizer.cleanString(payload.action, 24)
	if not action then return end

	RemoteSanitizer.withPlayerTxLock(player.UserId, "SeaRouter_" .. action, function()
		local session = PlayerDataService.getSession(player)
		if not session then return end

		if action == "InspectGate" then
			local eligible, checklist = ProfileSchema.checkSea2Eligibility(session.profile)
			if eligible and session.profile.unlockedSeas.sea2 ~= true then
				session.profile.unlockedSeas.sea2 = true
				session.dirty = true
				PlayerDataService.notify(player, "SECOND SEA GATE UNLOCKED! All 4 Sea Ferryman requirements complete.", Color3.fromRGB(98, 212, 156))
			elseif eligible then
				PlayerDataService.notify(player, "Second Sea passage is open. Speak to the Sea Ferryman on #20 Starlight Throne to depart.", Color3.fromRGB(102, 206, 217))
			else
				PlayerDataService.notify(player, summarizeChecklist(checklist), Color3.fromRGB(217, 178, 86))
			end
			PlayerDataService.syncClient(player)
			return
		end

		if action ~= "TravelToSea" then return end

		local targetSeaId = RemoteSanitizer.intRange(payload.targetSeaId, 2, 3)
		if not targetSeaId then
			PlayerDataService.notify(player, "Invalid destination Sea.", Color3.fromRGB(217, 114, 114))
			return
		end

		if session.loadFailed then
			PlayerDataService.notify(player, "Cloud save unavailable (read-only session) — cross-sea travel blocked to protect your data.", Color3.fromRGB(217, 140, 86))
			return
		end

		if os.clock() < (session.combatTagUntil or 0) then
			local rem = math.ceil((session.combatTagUntil or 0) - os.clock())
			PlayerDataService.notify(player, string.format("Cannot cross seas while in combat! Wait %ds.", math.max(1, rem)), Color3.fromRGB(217, 114, 114))
			return
		end

		local activeSeaId = SeaRouterService.getCurrentSeaId()
		if activeSeaId == targetSeaId then
			PlayerDataService.notify(player, string.format("You are already sailing in Sea %d.", targetSeaId), Color3.fromRGB(102, 206, 217))
			return
		end

		local seaDef = ProfileSchema.getSea(targetSeaId)
		local alreadyUnlocked = session.profile.unlockedSeas[seaDef.key] == true

		if not isNearSeaGate(player, targetSeaId, alreadyUnlocked) then
			PlayerDataService.notify(player, "Approach the Sea Ferryman Gate on #20 Starlight Throne to depart.", Color3.fromRGB(217, 178, 86))
			return
		end

		local targetLevel = tonumber(session.profile.level) or 1
		if targetSeaId == 2 then
			local eligible, checklist = ProfileSchema.checkSea2Eligibility(session.profile)
			if not alreadyUnlocked and (not eligible or targetLevel < SEA2_MIN_LEVEL) then
				local msg = if targetLevel < SEA2_MIN_LEVEL then string.format("Second Sea requires Level %d (current: %d).", SEA2_MIN_LEVEL, targetLevel) else summarizeChecklist(checklist)
				PlayerDataService.notify(player, msg, Color3.fromRGB(217, 152, 86))
				return
			end
			if eligible and targetLevel >= SEA2_MIN_LEVEL and not alreadyUnlocked then
				session.profile.unlockedSeas.sea2 = true
				session.dirty = true
				alreadyUnlocked = true
			end
		elseif targetSeaId == 3 and (not alreadyUnlocked or targetLevel < SEA3_MIN_LEVEL) then
			PlayerDataService.notify(player, string.format("Third Sea (Place 3) requires Second Sea completion and Level %d (current: %d).", SEA3_MIN_LEVEL, targetLevel), Color3.fromRGB(186, 138, 217))
			return
		end

		-- Create ephemeral 45s transit ticket (never store currency/items inside TeleportData!)
		local ticketId = ProfileSchema.sanitizeAttributeString(HttpService:GenerateGUID(false))
		session.profile.transitTicketId = ticketId
		session.dirty = true

		if transitMap then
			local map = transitMap :: MemoryStoreHashMap
			pcall(function()
				map:SetAsync(ticketId, {
					userId = player.UserId,
					fromSeaId = activeSeaId,
					toSeaId = targetSeaId,
					issuedAt = os.time(),
				}, TRANSIT_TTL_SEC)
			end)
		end

		local targetPlaceId = ProfileSchema.getPlaceId(targetSeaId)
		if targetPlaceId <= 0 then
			PlayerDataService.savePlayer(player, false)
			local seaLabel = if targetSeaId == 3 then "Third Sea" else "Second Sea"
			local placeLabel = if targetSeaId == 3 then "Place 3" else "Place 2"
			local attrName = if targetSeaId == 3 then "Sea3PlaceId" else "Sea2PlaceId"
			PlayerDataService.notify(player, string.format("%s passage UNLOCKED! Publish %s & set Workspace attribute '%s' to enable live TeleportAsync.", seaLabel, placeLabel, attrName), Color3.fromRGB(102, 212, 158))
			PlayerDataService.syncClient(player)
			return
		end

		-- Tear down marquee set-pieces before cross-sea transit
		local spMod = script.Parent and script.Parent:FindFirstChild("MarqueeSetPieceService")
		if spMod then
			local okSp, spSvc = pcall(require, spMod)
			if okSp and spSvc and type(spSvc.clearPlayerOnSafeZoneOrTransit) == "function" then pcall(spSvc.clearPlayerOnSafeZoneOrTransit, player.UserId, "transit") end
		end

		-- Lock player in transit and release DataStore session lock BEFORE TeleportAsync handoff
		setInSeaTransit(player, true)
		PlayerDataService.endSessionAndSave(player)

		local options = Instance.new("TeleportOptions")
		options:SetTeleportData({
			transitTicketId = ticketId,
			fromSeaId = activeSeaId,
			toSeaId = targetSeaId,
		})

		local ok, err = pcall(function() TeleportService:TeleportAsync(targetPlaceId, { player }, options) end)
		if not ok then
			setInSeaTransit(player, false)
			warn("[Taros] SeaRouterService TeleportAsync failed for", player.Name, err)
			local recovered = SeaRouterService._recoverOrKickAfterTeleportFailure(player, session, "Sea " .. tostring(targetSeaId))
			if recovered then PlayerDataService.notify(player, "Cross-sea TeleportAsync failed — please retry at the Sea Ferryman Gate.", Color3.fromRGB(217, 108, 108)) end
		end
	end)
end

-- Safely re-acquire session lock after a failed TeleportAsync; if lock recovery fails or leaves
-- the player in read-only loadFailed state, kick cleanly with a retry message rather than stranding them.
function SeaRouterService._recoverOrKickAfterTeleportFailure(player: Player, _oldSession: any, destLabel: string): boolean
	local reacquired: any = nil
	local okReacquire = false
	local pdsAny: any = PlayerDataService

	if type(pdsAny.reacquireSessionLock) == "function" then
		local ok, res = pcall(pdsAny.reacquireSessionLock, player)
		if ok and res == true then
			okReacquire = true
			reacquired = PlayerDataService.getSession(player)
		end
	elseif type(pdsAny.loadPlayer) == "function" then
		local ok = pcall(pdsAny.loadPlayer, player)
		if ok then
			reacquired = PlayerDataService.getSession(player)
			if reacquired and reacquired.loadFailed ~= true then okReacquire = true end
		end
	end

	if okReacquire and reacquired and reacquired.loadFailed ~= true then
		reacquired.dirty = true
		pcall(PlayerDataService.savePlayer, player, false)
		return true
	end

	pcall(function() player:Kick(string.format("Cross-sea transfer to %s failed and your save lock could not be restored. Please rejoin to protect your progress.", destLabel)) end)
	return false
end

function SeaRouterService.routeToSavedSea(player: Player, targetSeaId: number): (boolean, string, boolean)
	local seaId = RemoteSanitizer.intRange(targetSeaId, 1, 3) or 1
	local activeSeaId = SeaRouterService.getCurrentSeaId()
	if seaId == activeSeaId then return false, string.format("Already in Sea %d", seaId), false end
	if seaId ~= 2 and seaId ~= 3 then return false, "First Sea local spawn", false end
	local lockedOk, r1, r2, r3 = RemoteSanitizer.withPlayerTxLock(player.UserId, "SeaRouter_AutoRoute", function()
		local session = PlayerDataService.getSession(player)
		if not session then return false, "Player session unavailable.", false end

		local ticketId = ProfileSchema.sanitizeAttributeString(HttpService:GenerateGUID(false))
		session.profile.transitTicketId = ticketId
		session.dirty = true

		if transitMap then
			local map = transitMap :: MemoryStoreHashMap
			pcall(function()
				map:SetAsync(ticketId, {
					userId = player.UserId,
					fromSeaId = activeSeaId,
					toSeaId = seaId,
					issuedAt = os.time(),
				}, TRANSIT_TTL_SEC)
			end)
		end

		local targetPlaceId = ProfileSchema.getPlaceId(seaId)
		if targetPlaceId <= 0 then
			PlayerDataService.savePlayer(player, false)
			local attrName = if seaId == 3 then "Sea3PlaceId" else "Sea2PlaceId"
			return false, string.format("Studio Mode: Sea %d PlaceId unpublished (%s == 0) — entering First Sea locally.", seaId, attrName), true
		end

		-- Tear down marquee set-pieces before cross-sea transit
		local spMod = script.Parent and script.Parent:FindFirstChild("MarqueeSetPieceService")
		if spMod then
			local okSp, spSvc = pcall(require, spMod)
			if okSp and spSvc and type(spSvc.clearPlayerOnSafeZoneOrTransit) == "function" then pcall(spSvc.clearPlayerOnSafeZoneOrTransit, player.UserId, "transit") end
		end

		setInSeaTransit(player, true)
		PlayerDataService.endSessionAndSave(player)

		local options = Instance.new("TeleportOptions")
		options:SetTeleportData({
			transitTicketId = ticketId,
			fromSeaId = activeSeaId,
			toSeaId = seaId,
		})

		local ok, err = pcall(function() TeleportService:TeleportAsync(targetPlaceId, { player }, options) end)
		if not ok then
			setInSeaTransit(player, false)
			warn("[Taros] SeaRouterService routeToSavedSea failed for", player.Name, err)
			local recovered = SeaRouterService._recoverOrKickAfterTeleportFailure(player, session, "Sea " .. tostring(seaId))
			if recovered then return false, string.format("Cross-sea TeleportAsync to Sea %d failed — entering First Sea locally.", seaId), false end
			return false, string.format("Cross-sea TeleportAsync to Sea %d failed — player kicked to protect save lock.", seaId), false
		end
		return true, string.format("Routing to Sea %d...", seaId), false
	end)
	if not lockedOk then return false, "Sea transfer already in progress.", false end
	return r1 == true, tostring(r2 or ""), r3 == true
end

function SeaRouterService.init()
	if initialized then return end
	initialized = true
	Remotes.getEvent("SeaRouterAction").OnServerEvent:Connect(handleSeaRouterAction)
	pcall(function()
		local sig = (TeleportService :: any).TeleportInitFailed
		local connectFn: ((any, (Player, any, any) -> ()) -> any)? = if sig and type(sig.Connect) == "function" then sig.Connect else nil
		if connectFn then
			connectFn(sig, function(player: Player, _result: any, errMsg: any)
				setInSeaTransit(player, false)
				warn("[Taros] TeleportInitFailed for", player.Name, tostring(errMsg))
				local session = PlayerDataService.getSession(player)
				SeaRouterService._recoverOrKickAfterTeleportFailure(player, session, "destination Sea")
			end)
		end
	end)
	Players.PlayerRemoving:Connect(function(p)
		inSeaTransitByUser[p.UserId] = nil
		RemoteSanitizer.clearPlayer(p.UserId)
	end)
end

return SeaRouterService
