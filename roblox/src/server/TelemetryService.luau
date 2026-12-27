--!strict
-- Pillar V Telemetry Wrapper (2026 AnalyticsService Standard)
-- Leaf module (zero internal requires) so any server service can log events without require cycles.
-- All calls are pcall-guarded so unpublished Studio places never throw.

local AnalyticsService = game:GetService("AnalyticsService")

local TelemetryService = {}

local function resolveTransactionType(txType: string): Enum.AnalyticsEconomyTransactionType
	local asAny = Enum.AnalyticsEconomyTransactionType :: any
	local ok, enumItem = pcall(function()
		return asAny[txType]
	end)
	if ok and enumItem ~= nil then
		return enumItem
	end
	return Enum.AnalyticsEconomyTransactionType.Gameplay
end

function TelemetryService.logEconomy(
	player: Player,
	flow: "Source" | "Sink",
	currency: "Verits" | "Tarots",
	amount: number,
	endingBalance: number,
	transactionType: string,
	itemSku: string?
)
	local safeAmount = math.max(0, math.floor(tonumber(amount) or 0))
	if safeAmount <= 0 then
		return
	end
	local safeBalance = math.max(0, math.floor(tonumber(endingBalance) or 0))
	local flowEnum = if flow == "Sink"
		then Enum.AnalyticsEconomyFlowType.Sink
		else Enum.AnalyticsEconomyFlowType.Source
	local txEnum = resolveTransactionType(transactionType)

	local asAny: any = AnalyticsService
	pcall(function()
		asAny:LogEconomyEvent(
			player,
			flowEnum,
			currency,
			safeAmount,
			safeBalance,
			txEnum.Name,
			itemSku
		)
	end)
end

function TelemetryService.logProgressionStart(
	player: Player,
	pathName: string,
	level: number,
	levelName: string
)
	local safeLevel = math.max(1, math.floor(tonumber(level) or 1))
	local asAny: any = AnalyticsService
	pcall(function()
		asAny:LogProgressionStartEvent(player, pathName, safeLevel, levelName)
	end)
end

function TelemetryService.logProgressionComplete(
	player: Player,
	pathName: string,
	level: number,
	levelName: string
)
	local safeLevel = math.max(1, math.floor(tonumber(level) or 1))
	local asAny: any = AnalyticsService
	pcall(function()
		asAny:LogProgressionCompleteEvent(player, pathName, safeLevel, levelName)
	end)
end

function TelemetryService.logFunnelStep(
	player: Player,
	funnelName: string,
	stepNumber: number,
	stepName: string
)
	local safeStep = math.max(1, math.floor(tonumber(stepNumber) or 1))
	local asAny: any = AnalyticsService
	pcall(function()
		asAny:LogFunnelStepEvent(player, funnelName, nil, safeStep, stepName)
	end)
end

local MAX_JOURNEY_COMBINATIONS = 8000
local seenJourneyKeys: { [string]: boolean } = {}
local seenJourneyCount = 0

local function sanitizeJourneyToken(raw: any, maxLen: number): string
	local s = if type(raw) == "string" then raw else tostring(raw or "node")
	-- Strip commas, quotes, newlines, control chars, and whitespace
	s = string.gsub(s, "[,'\"\r\n\t%z\1-\31\127]", "_")
	s = string.gsub(s, "%s+", "_")
	-- Disallow leading double-underscore reserved prefix
	while string.sub(s, 1, 2) == "__" do
		s = string.sub(s, 3)
	end
	if #s == 0 then
		s = "node"
	end
	if #s > maxLen then
		s = string.sub(s, 1, maxLen)
	end
	return s
end

local function sanitizeCustomFields(fields: { [string]: any }?): { [string]: any }?
	if type(fields) ~= "table" then
		return nil
	end
	local out: { [string]: any } = {}
	local count = 0
	for k, v in pairs(fields) do
		if count >= 8 then
			break
		end
		if type(k) == "string" and #k > 0 then
			local safeKey = sanitizeJourneyToken(k, 32)
			local vt = type(v)
			if vt == "string" then
				out[safeKey] = sanitizeJourneyToken(v, 48)
				count += 1
			elseif vt == "number" and v == v and v ~= math.huge and v ~= -math.huge then
				out[safeKey] = v
				count += 1
			elseif vt == "boolean" then
				out[safeKey] = v
				count += 1
			end
		end
	end
	if count == 0 then
		return nil
	end
	return out
end

function TelemetryService.logJourney(
	player: Player,
	journeyName: string,
	nodeName: string,
	journeySessionId: string?,
	customFields: { [string]: any }?
)
	local safeJourney = sanitizeJourneyToken(journeyName, 40)
	local safeNode = sanitizeJourneyToken(nodeName, 40)
	local comboKey = safeJourney .. ":" .. safeNode
	if not seenJourneyKeys[comboKey] then
		if seenJourneyCount >= MAX_JOURNEY_COMBINATIONS then
			return
		end
		seenJourneyKeys[comboKey] = true
		seenJourneyCount += 1
	end

	local safeSessionId = if type(journeySessionId) == "string" and #journeySessionId > 0
		then sanitizeJourneyToken(journeySessionId, 48)
		else ("sess_" .. tostring(player.UserId) .. "_" .. tostring(math.floor(os.time() / 3600)))
	local safeFields = sanitizeCustomFields(customFields)

	local asAny = AnalyticsService :: any
	pcall(function()
		if type(asAny.LogJourneyEvent) == "function" then
			asAny:LogJourneyEvent(player, safeJourney, safeNode, safeSessionId, safeFields)
		else
			asAny:LogCustomEvent(player, "Journey_" .. safeJourney .. "_" .. string.sub(safeNode, 1, 24), 1)
		end
	end)
end

function TelemetryService.logMapWaypointPinned(player: Player, islandId: string, boardId: string?, sessionId: string?)
	TelemetryService.logJourney(player, "SeaMapNavigation", "WaypointPinned", sessionId, {
		islandId = sanitizeJourneyToken(islandId, 32),
		boardId = sanitizeJourneyToken(boardId or "starter_board", 32),
	})
end

function TelemetryService.logMapWaypointArrived(player: Player, islandId: string, distanceMeters: number?, sessionId: string?)
	TelemetryService.logJourney(player, "SeaMapNavigation", "WaypointArrived", sessionId, {
		islandId = sanitizeJourneyToken(islandId, 32),
		distance = if type(distanceMeters) == "number" and distanceMeters == distanceMeters then math.max(0, math.floor(distanceMeters)) else 0,
	})
end

function TelemetryService.logCustom(
	player: Player,
	eventName: string,
	value: number?
)
	local safeVal = if typeof(value) == "number" and value == value then value else 1
	local asAny: any = AnalyticsService
	pcall(function()
		asAny:LogCustomEvent(player, eventName, safeVal)
	end)
end

-- Server-Only Structured Error Aggregation Buffer (NEVER callable from client remotes)
export type ErrorBucket = {
	source: string,
	message: string,
	count: number,
	firstAt: number,
	lastAt: number,
}

local MAX_ERROR_BUCKETS = 64
local errorBuckets: { [string]: ErrorBucket } = {}
local errorOrder: { string } = {}
local totalServerErrors = 0

function TelemetryService.recordServerError(source: string, msg: any)
	local cleanSrc = sanitizeJourneyToken(source, 48)
	local rawMsg = if typeof(msg) == "string" then msg else tostring(msg or "unknown_error")
	local cleanMsg = string.gsub(rawMsg, "[%z\1-\8\11\12\14-\31\127]", "")
	if #cleanMsg > 180 then
		cleanMsg = string.sub(cleanMsg, 1, 180)
	end
	local now = os.time()
	local key = cleanSrc .. "|" .. string.sub(cleanMsg, 1, 64)
	totalServerErrors += 1
	local existing = errorBuckets[key]
	if existing then
		existing.count += 1
		existing.lastAt = now
		return
	end
	if #errorOrder >= MAX_ERROR_BUCKETS then
		local evicted = table.remove(errorOrder, 1)
		if evicted then
			errorBuckets[evicted] = nil
		end
	end
	table.insert(errorOrder, key)
	errorBuckets[key] = {
		source = cleanSrc,
		message = cleanMsg,
		count = 1,
		firstAt = now,
		lastAt = now,
	}
end

function TelemetryService.getErrorSummary(): { total: number, unique: number, entries: { ErrorBucket } }
	local out: { ErrorBucket } = {}
	for _, key in ipairs(errorOrder) do
		local b = errorBuckets[key]
		if b then
			table.insert(out, {
				source = b.source,
				message = b.message,
				count = b.count,
				firstAt = b.firstAt,
				lastAt = b.lastAt,
			})
		end
	end
	table.sort(out, function(a, b)
		if a.count ~= b.count then
			return a.count > b.count
		end
		return a.lastAt > b.lastAt
	end)
	return {
		total = totalServerErrors,
		unique = #out,
		entries = out,
	}
end

return TelemetryService
