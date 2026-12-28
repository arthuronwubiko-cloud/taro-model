--!strict
-- Canonical ClockSync Payload Schema shared across PhenomenaClockService,
-- SeaMapBoardService, StarterSeaMapBoardController, and Main.server.luau.
-- Keeps legacy alias fields populated during transition so every listener reads one truth.

export type ClockSyncPayload = {
	-- Canonical keys
	daySlot: number, -- 0..19
	isNight: boolean,
	clockTime: number, -- 0..24
	secondsRemainingInDay: number,
	moonPhase: string,
	isFullMoon: boolean,
	activePhenomenonId: string?,
	activePhenomenonName: string?,
	activePhenomenonCenter: Vector3?,
	-- Transition aliases (mirror canonical keys identically)
	dayIndex: number,
	remainingSec: number,
	activeEventName: string?,
	phenomenonName: string?,
}

local PhenomenaClockSchema = {}

PhenomenaClockSchema.CANONICAL_KEYS = {
	"daySlot",
	"isNight",
	"clockTime",
	"secondsRemainingInDay",
	"moonPhase",
	"isFullMoon",
	"activePhenomenonId",
	"activePhenomenonName",
	"activePhenomenonCenter",
}

function PhenomenaClockSchema.buildPayload(
	daySlot: number,
	isNight: boolean,
	clockTime: number,
	secondsRemainingInDay: number,
	moonPhase: string,
	isFullMoon: boolean,
	activePhenomenonId: string?,
	activePhenomenonName: string?,
	activePhenomenonCenter: Vector3?
): ClockSyncPayload
	local safeDay = math.max(0, math.floor(daySlot))
	local safeRem = math.max(0, math.floor(secondsRemainingInDay))
	local phName = if type(activePhenomenonName) == "string" and activePhenomenonName ~= ""
		then activePhenomenonName
		else nil
	return {
		daySlot = safeDay,
		isNight = isNight == true,
		clockTime = clockTime,
		secondsRemainingInDay = safeRem,
		moonPhase = moonPhase,
		isFullMoon = isFullMoon == true,
		activePhenomenonId = activePhenomenonId,
		activePhenomenonName = phName,
		activePhenomenonCenter = activePhenomenonCenter,
		dayIndex = safeDay,
		remainingSec = safeRem,
		activeEventName = phName,
		phenomenonName = phName,
	}
end

function PhenomenaClockSchema.normalizePayload(raw: any): ClockSyncPayload?
	if type(raw) ~= "table" then
		return nil
	end
	local rawDay = tonumber(raw.daySlot) or tonumber(raw.dayIndex) or 0
	local rawRem = tonumber(raw.secondsRemainingInDay) or tonumber(raw.remainingSec) or 0
	local phName: string? = nil
	if type(raw.activePhenomenonName) == "string" and raw.activePhenomenonName ~= "" then
		phName = raw.activePhenomenonName
	elseif type(raw.activeEventName) == "string" and raw.activeEventName ~= "" then
		phName = raw.activeEventName
	elseif type(raw.phenomenonName) == "string" and raw.phenomenonName ~= "" then
		phName = raw.phenomenonName
	end
	return PhenomenaClockSchema.buildPayload(
		rawDay,
		raw.isNight == true,
		tonumber(raw.clockTime) or 12,
		rawRem,
		if type(raw.moonPhase) == "string" then raw.moonPhase else "New Moon",
		raw.isFullMoon == true,
		if type(raw.activePhenomenonId) == "string" and raw.activePhenomenonId ~= "" then raw.activePhenomenonId else nil,
		phName,
		if typeof(raw.activePhenomenonCenter) == "Vector3" then raw.activePhenomenonCenter else nil
	)
end

return PhenomenaClockSchema
