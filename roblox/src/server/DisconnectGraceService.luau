--!strict
-- 90s PvE Disconnect Grace Ledger
-- Persists active Boss damage shares, quest progress, and event participation across accidental disconnects
-- via MemoryStoreService HashMap (90s TTL) with an in-memory fallback for Studio / headless tests.
-- Strictly excludes PvP combat-logging (inPvpCombat == true -> refuses grace snapshot).

local MemoryStoreService = game:GetService("MemoryStoreService")

export type GraceSnapshot = {
	userId: number,
	bossDamage: { [string]: number },
	questState: { [string]: any }?,
	eventIds: { [string]: boolean },
	savedAt: number,
}

type MockEntry = {
	snapshot: GraceSnapshot,
	expiresAt: number,
}

local GRACE_MAP_NAME = "TarosDisconnectGrace_v1"
local GRACE_TTL_SEC = 90

local DisconnectGraceService = {}
DisconnectGraceService.GRACE_TTL_SEC = GRACE_TTL_SEC

local graceMap: MemoryStoreHashMap? = nil
local mockStore: { [string]: MockEntry } = {}

local stagedBossDamage: { [number]: { [string]: number } } = {}
local stagedQuestState: { [number]: { [string]: any } } = {}
local stagedEventIds: { [number]: { [string]: boolean } } = {}

do
	local ok, mapOrErr = pcall(function()
		return MemoryStoreService:GetHashMap(GRACE_MAP_NAME)
	end)
	if ok and mapOrErr ~= nil then
		graceMap = mapOrErr
	end
end

local function makeKey(userId: number): string
	return "grace_" .. tostring(math.floor(userId))
end

local function cloneShallowTable(src: { [string]: any }): { [string]: any }
	local out: { [string]: any } = {}
	for k, v in pairs(src) do
		if type(v) == "table" then
			out[k] = cloneShallowTable(v)
		else
			out[k] = v
		end
	end
	return out
end

function DisconnectGraceService.recordBossDamage(userId: number, bossId: string, pct: number)
	if type(userId) ~= "number" or userId ~= userId or type(bossId) ~= "string" or bossId == "" then
		return
	end
	if type(pct) ~= "number" or pct ~= pct or pct <= 0 then
		return
	end
	local bucket = stagedBossDamage[userId]
	if not bucket then
		bucket = {}
		stagedBossDamage[userId] = bucket
	end
	bucket[bossId] = math.clamp(pct, 0, 100)
end

function DisconnectGraceService.recordQuestProgress(userId: number, questState: { [string]: any })
	if type(userId) ~= "number" or userId ~= userId or type(questState) ~= "table" then
		return
	end
	stagedQuestState[userId] = cloneShallowTable(questState)
end

function DisconnectGraceService.recordEventParticipation(userId: number, eventId: string)
	if type(userId) ~= "number" or userId ~= userId or type(eventId) ~= "string" or eventId == "" then
		return
	end
	local bucket = stagedEventIds[userId]
	if not bucket then
		bucket = {}
		stagedEventIds[userId] = bucket
	end
	bucket[eventId] = true
end

function DisconnectGraceService.clearPlayer(userId: number)
	stagedBossDamage[userId] = nil
	stagedQuestState[userId] = nil
	stagedEventIds[userId] = nil
end

function DisconnectGraceService.saveGraceOnDisconnect(userId: number, inPvpCombat: boolean): boolean
	if type(userId) ~= "number" or userId ~= userId then
		return false
	end
	-- Strictly exclude PvP combat-logging: never save grace state during active PvP combat.
	if inPvpCombat == true then
		DisconnectGraceService.clearPlayer(userId)
		mockStore[makeKey(userId)] = nil
		return false
	end

	local bMap = stagedBossDamage[userId]
	local qState = stagedQuestState[userId]
	local eMap = stagedEventIds[userId]
	local hasBoss = bMap ~= nil and next(bMap) ~= nil
	local hasQuest = qState ~= nil and next(qState) ~= nil
	local hasEvent = eMap ~= nil and next(eMap) ~= nil
	if not hasBoss and not hasQuest and not hasEvent then
		DisconnectGraceService.clearPlayer(userId)
		return false
	end

	local bossCopy: { [string]: number } = {}
	if bMap then
		for k, v in pairs(bMap) do
			bossCopy[k] = v
		end
	end
	local eventCopy: { [string]: boolean } = {}
	if eMap then
		for k, v in pairs(eMap) do
			if v == true then
				eventCopy[k] = true
			end
		end
	end

	local now = os.time()
	local snapshot: GraceSnapshot = {
		userId = userId,
		bossDamage = bossCopy,
		questState = if qState then cloneShallowTable(qState) else nil,
		eventIds = eventCopy,
		savedAt = now,
	}

	local key = makeKey(userId)
	local storedRemote = false
	local hm = graceMap
	if hm then
		local ok = pcall(function()
			hm:SetAsync(key, snapshot, GRACE_TTL_SEC)
		end)
		storedRemote = ok
	end
	if not storedRemote then
		mockStore[key] = {
			snapshot = snapshot,
			expiresAt = now + GRACE_TTL_SEC,
		}
	end

	DisconnectGraceService.clearPlayer(userId)
	return true
end

function DisconnectGraceService.restoreGraceOnJoin(userId: number): GraceSnapshot?
	if type(userId) ~= "number" or userId ~= userId then
		return nil
	end
	local key = makeKey(userId)
	local now = os.time()
	local hm = graceMap
	if hm then
		local ok, val = pcall(function()
			local snap = hm:GetAsync(key)
			if snap ~= nil then
				hm:RemoveAsync(key)
			end
			return snap
		end)
		if ok and type(val) == "table" and type(val.savedAt) == "number" then
			if (now - val.savedAt) <= GRACE_TTL_SEC then
				return val :: GraceSnapshot
			end
			return nil
		end
	end

	local entry = mockStore[key]
	if entry then
		mockStore[key] = nil
		if now <= entry.expiresAt then
			return entry.snapshot
		end
	end
	return nil
end

return DisconnectGraceService
