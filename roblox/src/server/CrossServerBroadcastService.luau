--!strict
-- Cross-Server Broadcast Service (MessagingService + Single-Server Studio Fallback)
-- Publishes Secret Order milestones and Mythical Spirit Herb pulls across all live sea servers.

local MessagingService = game:GetService("MessagingService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local TOPIC_NAME = "TarosCrossServerFeats_v1"

local CrossServerBroadcastService = {}

local remotesRef: any = nil
local initialized = false
local subscribed = false
local recentBroadcasts: { { kind: string, text: string, ts: number } } = {}
local MAX_RECENT = 25

local function recordAndEmitLocal(kind: string, text: string, color: Color3)
	table.insert(recentBroadcasts, {
		kind = kind,
		text = text,
		ts = os.time(),
	})
	while #recentBroadcasts > MAX_RECENT do
		table.remove(recentBroadcasts, 1)
	end
	if remotesRef and type(remotesRef.getEvent) == "function" then
		pcall(function()
			remotesRef.getEvent("ServerTicker"):FireAllClients({
				kind = kind,
				text = text,
				color = color,
				crossServer = true,
			})
		end)
		pcall(function()
			remotesRef.getEvent("WorldPulseSync"):FireAllClients({
				kind = "GlobalFeat",
				featKind = kind,
				text = text,
				timestamp = os.time(),
			})
		end)
	end
end

local function publishPayload(kind: string, text: string, color: Color3)
	local payload = {
		kind = kind,
		text = string.sub(text, 1, 200),
		r = math.min(217, math.floor(color.R * 255 + 0.5)),
		g = math.min(217, math.floor(color.G * 255 + 0.5)),
		b = math.min(217, math.floor(color.B * 255 + 0.5)),
		serverId = game.JobId,
		ts = os.time(),
	}
	local ok = pcall(function()
		MessagingService:PublishAsync(TOPIC_NAME, payload)
	end)
	-- Always emit locally in single-server Studio/headless or if MessagingService publish fails
	if not ok or not subscribed or game.JobId == "" then
		recordAndEmitLocal(kind, payload.text, Color3.fromRGB(payload.r, payload.g, payload.b))
	end
end

function CrossServerBroadcastService.init(remotes: any?)
	if remotes then
		remotesRef = remotes
	elseif not remotesRef then
		local ok, mod = pcall(function()
			local shared = ReplicatedStorage:WaitForChild("Shared")
			return require(shared:WaitForChild("Remotes"))
		end)
		if ok then
			remotesRef = mod
		end
	end
	if initialized then
		return
	end
	initialized = true

	local ok = pcall(function()
		MessagingService:SubscribeAsync(TOPIC_NAME, function(envelope: any)
			local data = if typeof(envelope) == "table" then envelope.Data else nil
			if typeof(data) ~= "table" or typeof(data.text) ~= "string" then
				return
			end
			local r = math.clamp(math.floor(tonumber(data.r) or 214), 0, 217)
			local g = math.clamp(math.floor(tonumber(data.g) or 186), 0, 217)
			local b = math.clamp(math.floor(tonumber(data.b) or 98), 0, 217)
			recordAndEmitLocal(tostring(data.kind or "GlobalFeat"), string.sub(data.text, 1, 200), Color3.fromRGB(r, g, b))
		end)
	end)
	subscribed = ok
end

function CrossServerBroadcastService.publishSecretOrderFeat(orderName: string, featText: string)
	local safeOrder = string.sub(tostring(orderName or "Secret Order"), 1, 48)
	local safeFeat = string.sub(tostring(featText or "achieved a milestone!"), 1, 140)
	local msg = string.format("[SECRET ORDER] %s: %s", safeOrder, safeFeat)
	publishPayload("SecretOrderFeat", msg, Color3.fromRGB(214, 186, 98))
end

function CrossServerBroadcastService.publishMythicalHerbPull(playerName: string, herbName: string)
	local safePlayer = string.sub(tostring(playerName or "Traveler"), 1, 40)
	local safeHerb = string.sub(tostring(herbName or "Mythical Herb"), 1, 48)
	local msg = string.format("[MYTHICAL PULL] %s drew [%s] from the Spirit Herb Gacha!", safePlayer, safeHerb)
	publishPayload("MythicalHerbPull", msg, Color3.fromRGB(214, 138, 92))
end

function CrossServerBroadcastService.getRecentBroadcasts(): { { kind: string, text: string, ts: number } }
	return table.clone(recentBroadcasts)
end

return CrossServerBroadcastService
