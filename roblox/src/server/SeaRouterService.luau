--!strict
-- Cross-Sea Router Service (Place 1 -> Place 2 / Place 3 Horizon)
-- Uses TeleportService:TeleportAsync exclusively (zero deprecated Teleport / TeleportPartyAsync / TeleportToPlaceAsync).
-- Releases DataStore session lock cleanly before teleporting and tolerates single-place Studio mode safely.

local HttpService = game:GetService("HttpService")
local MemoryStoreService = game:GetService("MemoryStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TeleportService = game:GetService("TeleportService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Islands = require(Shared:WaitForChild("Islands"))
local ProfileSchema_v2 = require(Shared:WaitForChild("ProfileSchema_v2"))
local Remotes = require(Shared:WaitForChild("Remotes"))

local PlayerDataService = require(script.Parent:WaitForChild("PlayerDataService"))

local TRANSIT_MAP_NAME = "TarosSeaTransit_v1"
local TRANSIT_TTL_SEC = 45
local GATE_PROXIMITY_STUDS = 140

local SeaRouterService = {}
local initialized = false
local transitMap: MemoryStoreHashMap? = nil

do
	local ok, mapOrErr = pcall(function()
		return MemoryStoreService:GetHashMap(TRANSIT_MAP_NAME)
	end)
	if ok then
		transitMap = mapOrErr
	end
end

local function isNearSeaGate(player: Player, targetSeaId: number, alreadyUnlocked: boolean): boolean
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp then
		return false
	end
	local gateIsl = Islands.getByIndex(20)
	if gateIsl then
		local d = (Vector3.new(hrp.Position.X, 0, hrp.Position.Z) - Vector3.new(gateIsl.center.X, 0, gateIsl.center.Z)).Magnitude
		if d <= (gateIsl.radius + GATE_PROXIMITY_STUDS) then
			return true
		end
	end
	if alreadyUnlocked and targetSeaId >= 2 then
		local hub = Islands.getByIndex(0)
		if hub then
			local d = (Vector3.new(hrp.Position.X, 0, hrp.Position.Z) - Vector3.new(hub.center.X, 0, hub.center.Z)).Magnitude
			if d <= (hub.radius + GATE_PROXIMITY_STUDS) then
				return true
			end
		end
	end
	return false
end

local function summarizeChecklist(checklist: { ProfileSchema_v2.EligibilityItem }): string
	local missing: { string } = {}
	for _, item in ipairs(checklist) do
		if not item.met then
			table.insert(missing, string.format("%s (%s / %s)", item.label, item.currentText, item.requiredText))
		end
	end
	if #missing == 0 then
		return "All Second Sea requirements met!"
	end
	return "Missing: " .. table.concat(missing, ", ")
end

local function handleSeaRouterAction(player: Player, payload: any)
	if typeof(payload) ~= "table" then
		return
	end
	local session = PlayerDataService.getSession(player)
	if not session then
		return
	end

	local action = tostring(payload.action or "")
	if action == "InspectGate" then
		local eligible, checklist = ProfileSchema_v2.checkSea2Eligibility(session.profile)
		if eligible and session.profile.unlockedSeas.sea2 ~= true then
			session.profile.unlockedSeas.sea2 = true
			session.dirty = true
			PlayerDataService.notify(
				player,
				"SECOND SEA GATE UNLOCKED! All 4 Astral Ferryman requirements complete.",
				Color3.fromRGB(98, 242, 162)
			)
		elseif eligible then
			PlayerDataService.notify(
				player,
				"Second Sea passage is open. Speak to the Astral Ferryman on #20 to depart.",
				Color3.fromRGB(102, 232, 248)
			)
		else
			PlayerDataService.notify(
				player,
				summarizeChecklist(checklist),
				Color3.fromRGB(245, 192, 92)
			)
		end
		PlayerDataService.syncClient(player)
		return
	end

	if action ~= "TravelToSea" then
		return
	end

	local targetSeaId = math.floor(tonumber(payload.targetSeaId) or 2)
	if targetSeaId ~= 2 and targetSeaId ~= 3 then
		PlayerDataService.notify(player, "Invalid destination Sea.", Color3.fromRGB(255, 128, 128))
		return
	end

	if session.loadFailed then
		PlayerDataService.notify(
			player,
			"Cloud save unavailable (read-only session) — cross-sea travel blocked to protect your data.",
			Color3.fromRGB(255, 148, 92)
		)
		return
	end

	if os.clock() < (session.combatTagUntil or 0) then
		local rem = math.ceil((session.combatTagUntil or 0) - os.clock())
		PlayerDataService.notify(
			player,
			string.format("Cannot cross seas while in combat! Wait %ds.", math.max(1, rem)),
			Color3.fromRGB(255, 128, 128)
		)
		return
	end

	local seaDef = ProfileSchema_v2.getSea(targetSeaId)
	local alreadyUnlocked = session.profile.unlockedSeas[seaDef.key] == true

	if not isNearSeaGate(player, targetSeaId, alreadyUnlocked) then
		PlayerDataService.notify(
			player,
			"Approach the Astral Ferryman Gate on #20 Sefirah Astral Throne to depart.",
			Color3.fromRGB(245, 192, 92)
		)
		return
	end

	if targetSeaId == 2 then
		local eligible, checklist = ProfileSchema_v2.checkSea2Eligibility(session.profile)
		if not alreadyUnlocked and not eligible then
			PlayerDataService.notify(player, summarizeChecklist(checklist), Color3.fromRGB(255, 168, 92))
			return
		end
		if eligible and not alreadyUnlocked then
			session.profile.unlockedSeas.sea2 = true
			session.dirty = true
			alreadyUnlocked = true
		end
	elseif targetSeaId == 3 and not alreadyUnlocked then
		PlayerDataService.notify(
			player,
			"Third Sea (Place 3) is sealed until Second Sea completion.",
			Color3.fromRGB(204, 152, 255)
		)
		return
	end

	-- Create ephemeral 45s transit ticket (never store currency/items inside TeleportData!)
	local ticketId = ProfileSchema_v2.sanitizeAttributeString(HttpService:GenerateGUID(false))
	session.profile.transitTicketId = ticketId
	session.dirty = true

	if transitMap then
		local map = transitMap :: MemoryStoreHashMap
		pcall(function()
			map:SetAsync(ticketId, {
				userId = player.UserId,
				fromSeaId = session.profile.currentSeaId,
				toSeaId = targetSeaId,
				issuedAt = os.time(),
			}, TRANSIT_TTL_SEC)
		end)
	end

	local targetPlaceId = ProfileSchema_v2.getPlaceId(targetSeaId)
	if targetPlaceId <= 0 then
		-- Graceful single-place Studio fallback (no crash when Place 2/3 IDs aren't configured yet)
		PlayerDataService.savePlayer(player, false)
		local seaLabel = if targetSeaId == 3 then "Third Sea" else "Second Sea"
		local placeLabel = if targetSeaId == 3 then "Place 3" else "Place 2"
		local attrName = if targetSeaId == 3 then "Sea3PlaceId" else "Sea2PlaceId"
		PlayerDataService.notify(
			player,
			string.format("%s passage UNLOCKED! Publish %s & set Workspace attribute '%s' to enable live TeleportAsync.", seaLabel, placeLabel, attrName),
			Color3.fromRGB(102, 238, 168)
		)
		PlayerDataService.syncClient(player)
		return
	end

	-- Save & release DataStore session lock BEFORE TeleportAsync handoff
	PlayerDataService.savePlayer(player, true)

	local options = Instance.new("TeleportOptions")
	options:SetTeleportData({
		transitTicketId = ticketId,
		fromSeaId = session.profile.currentSeaId,
		toSeaId = targetSeaId,
	})

	local ok, err = pcall(function()
		TeleportService:TeleportAsync(targetPlaceId, { player }, options)
	end)
	if not ok then
		warn("[Taros] SeaRouterService TeleportAsync failed for", player.Name, err)
		session.dirty = true
		PlayerDataService.notify(
			player,
			"Cross-sea TeleportAsync failed — please retry at the Astral Ferryman Gate.",
			Color3.fromRGB(255, 118, 118)
		)
	end
end

function SeaRouterService.routeToSavedSea(player: Player, targetSeaId: number): (boolean, string, boolean)
	local seaId = math.floor(tonumber(targetSeaId) or 1)
	if seaId ~= 2 and seaId ~= 3 then
		return false, "First Sea local spawn", false
	end
	local session = PlayerDataService.getSession(player)
	if not session then
		return false, "Player session unavailable.", false
	end

	local ticketId = ProfileSchema_v2.sanitizeAttributeString(HttpService:GenerateGUID(false))
	session.profile.transitTicketId = ticketId
	session.dirty = true

	if transitMap then
		local map = transitMap :: MemoryStoreHashMap
		pcall(function()
			map:SetAsync(ticketId, {
				userId = player.UserId,
				fromSeaId = session.profile.currentSeaId or 1,
				toSeaId = seaId,
				issuedAt = os.time(),
			}, TRANSIT_TTL_SEC)
		end)
	end

	local targetPlaceId = ProfileSchema_v2.getPlaceId(seaId)
	if targetPlaceId <= 0 then
		PlayerDataService.savePlayer(player, false)
		local attrName = if seaId == 3 then "Sea3PlaceId" else "Sea2PlaceId"
		return false, string.format("Studio Mode: Sea %d PlaceId unpublished (%s == 0) — entering First Sea locally.", seaId, attrName), true
	end

	PlayerDataService.savePlayer(player, true)

	local options = Instance.new("TeleportOptions")
	options:SetTeleportData({
		transitTicketId = ticketId,
		fromSeaId = session.profile.currentSeaId or 1,
		toSeaId = seaId,
	})

	local ok, err = pcall(function()
		TeleportService:TeleportAsync(targetPlaceId, { player }, options)
	end)
	if not ok then
		warn("[Taros] SeaRouterService routeToSavedSea failed for", player.Name, err)
		session.dirty = true
		return false, string.format("Cross-sea TeleportAsync to Sea %d failed — entering First Sea locally.", seaId), false
	end
	return true, string.format("Routing to Sea %d...", seaId), false
end

function SeaRouterService.init()
	if initialized then
		return
	end
	initialized = true
	Remotes.getEvent("SeaRouterAction").OnServerEvent:Connect(handleSeaRouterAction)
	Players.PlayerRemoving:Connect(function(_p)
		-- Transit tickets expire naturally after TRANSIT_TTL_SEC
	end)
end

return SeaRouterService
