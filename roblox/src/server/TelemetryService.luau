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

	pcall(function()
		(AnalyticsService :: any):LogEconomyEvent(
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
	pcall(function()
		(AnalyticsService :: any):LogProgressionStartEvent(player, pathName, safeLevel, levelName)
	end)
end

function TelemetryService.logProgressionComplete(
	player: Player,
	pathName: string,
	level: number,
	levelName: string
)
	local safeLevel = math.max(1, math.floor(tonumber(level) or 1))
	pcall(function()
		(AnalyticsService :: any):LogProgressionCompleteEvent(player, pathName, safeLevel, levelName)
	end)
end

function TelemetryService.logFunnelStep(
	player: Player,
	funnelName: string,
	stepNumber: number,
	stepName: string
)
	local safeStep = math.max(1, math.floor(tonumber(stepNumber) or 1))
	pcall(function()
		(AnalyticsService :: any):LogFunnelStepEvent(player, funnelName, nil, safeStep, stepName)
	end)
end

function TelemetryService.logJourney(
	player: Player,
	category: string,
	detail: string
)
	local asAny = AnalyticsService :: any
	pcall(function()
		if type(asAny.LogJourneyEvent) == "function" then
			asAny:LogJourneyEvent(player, category, detail)
		else
			asAny:LogCustomEvent(player, "Journey_" .. category .. "_" .. string.sub(detail, 1, 24), 1)
		end
	end)
end

function TelemetryService.logCustom(
	player: Player,
	eventName: string,
	value: number?
)
	local safeVal = if typeof(value) == "number" and value == value then value else 1
	pcall(function()
		(AnalyticsService :: any):LogCustomEvent(player, eventName, safeVal)
	end)
end

return TelemetryService
