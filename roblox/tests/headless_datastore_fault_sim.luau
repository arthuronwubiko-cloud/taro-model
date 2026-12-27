--!strict
-- Headless DataStore & Session-Lock Fault Injection Simulator
-- Runnable directly via `/tmp/luau_bin/luau roblox/tests/headless_datastore_fault_sim.luau` AND Lune!
--
-- Verifies 4 critical persistence invariants:
--   (a) SeaRouterService TeleportAsync failure re-acquires session lock via savePlayer(player, false)
--       (and respects foreign fresh-lock write guard if stolen mid-gap).
--   (b) DisconnectGraceService 90s PvE TTL expiry vs. PvP combat-log rejection.
--   (c) TradingService 2PC mid-commit DataStore throttling rollback (zero dupe, zero item loss).
--   (d) rbxoc-compatible ActiveSession metadata structure & JSON-safety + 600s stale-lock takeover.

local LOCK_STALE_SEC = 600
local GRACE_TTL_SEC = 90
local SCHEMA_VERSION = 3

local passed = 0
local failed = 0

local function assertTrue(cond: boolean, label: string)
	if cond then
		passed += 1
		print("[PASS] " .. label)
	else
		failed += 1
		print("[FAIL] " .. label)
	end
end

local function assertEq(actual: any, expected: any, label: string)
	if actual == expected then
		passed += 1
		print("[PASS] " .. label)
	else
		failed += 1
		print(string.format("[FAIL] %s (expected=%s actual=%s)", label, tostring(expected), tostring(actual)))
	end
end

local function deepCopy(val: any): any
	if type(val) ~= "table" then
		return val
	end
	local out: { [any]: any } = {}
	for k, v in pairs(val) do
		out[k] = deepCopy(v)
	end
	return out
end

local function isJsonSafe(val: any, depth: number): (boolean, string?)
	if depth > 12 then
		return false, "max depth exceeded"
	end
	local t = type(val)
	if t == "string" or t == "boolean" or t == "nil" then
		return true, nil
	end
	if t == "number" then
		if val ~= val or val == math.huge or val == -math.huge then
			return false, "non-finite number"
		end
		return true, nil
	end
	if t == "table" then
		for k, v in pairs(val) do
			if type(k) ~= "string" then
				return false, "non-string table key: " .. type(k)
			end
			local ok, err = isJsonSafe(v, depth + 1)
			if not ok then
				return false, err
			end
		end
		return true, nil
	end
	return false, "unsupported type: " .. t
end

-- ============================================================================
-- Deterministic Mock Clock + DataStore + ActiveSession Model
-- ============================================================================

type ActiveSessionMeta = {
	placeId: number,
	jobId: string,
	serverLockId: string,
	acquiredAtUtc: number,
	heartbeatAtUtc: number,
	expiresAtUtc: number,
	schemaVersion: number,
	seaId: number,
}

type MockSession = {
	userId: number,
	sessionLockId: string,
	placeId: number,
	seaId: number,
	acquiredAtUtc: number,
	dirty: boolean,
	loadFailed: boolean,
	lastLockRefresh: number,
	profile: { [string]: any },
}

local nowUtc = 1766858400 -- Fixed deterministic Unix timestamp (2026-12-27)

local function buildActiveSession(session: MockSession): ActiveSessionMeta
	return {
		placeId = session.placeId,
		jobId = session.sessionLockId,
		serverLockId = session.sessionLockId,
		acquiredAtUtc = session.acquiredAtUtc,
		heartbeatAtUtc = nowUtc,
		expiresAtUtc = nowUtc + LOCK_STALE_SEC,
		schemaVersion = SCHEMA_VERSION,
		seaId = session.seaId,
	}
end

local function makeMockDataStore()
	local raw: { [string]: any } = {}
	local throttleFailKeys: { [string]: boolean } = {}
	local ds = {}

	function ds.setThrottle(key: string, shouldFail: boolean)
		throttleFailKeys[key] = shouldFail
	end

	function ds.peek(key: string): any
		return deepCopy(raw[key])
	end

	function ds.seed(key: string, val: any)
		raw[key] = deepCopy(val)
	end

	function ds.UpdateAsync(key: string, transformFn: (any) -> any): any
		if throttleFailKeys[key] then
			error("502: DataStore request throttled for key=" .. key)
		end
		local prev = deepCopy(raw[key])
		local nextVal = transformFn(prev)
		if nextVal ~= nil then
			raw[key] = deepCopy(nextVal)
		end
		return deepCopy(raw[key])
	end

	return ds
end

local function savePlayer(ds: any, session: MockSession, releaseLock: boolean): (boolean, string?)
	if session.loadFailed then
		return false, "read_only_load_failed"
	end
	local key = "firstsea_" .. tostring(session.userId)
	local lostLock = false

	local ok, err = pcall(function()
		ds.UpdateAsync(key, function(old: any)
			if type(old) == "table" then
				local lockId = old._sessionLockId
				local lockTime = tonumber(old._sessionLockTime) or 0
				if
					type(lockId) == "string"
					and lockId ~= ""
					and lockId ~= session.sessionLockId
					and (nowUtc - lockTime) < LOCK_STALE_SEC
				then
					lostLock = true
					return nil
				end
			end
			local snap: { [string]: any } = deepCopy(session.profile)
			if releaseLock then
				snap._sessionLockId = nil
				snap._sessionLockTime = nil
				snap.ActiveSession = nil
			else
				snap._sessionLockId = session.sessionLockId
				snap._sessionLockTime = nowUtc
				snap.ActiveSession = buildActiveSession(session)
			end
			return snap
		end)
	end)

	if lostLock then
		session.loadFailed = true
		return false, "lock_owned_by_other_server"
	end
	if not ok then
		return false, tostring(err)
	end
	session.dirty = false
	session.lastLockRefresh = nowUtc
	return true, nil
end

local function endSessionAndSave(ds: any, session: MockSession): (boolean, string?)
	return savePlayer(ds, session, true)
end

-- ============================================================================
-- (a) SeaRouterService TeleportAsync Failure -> Session Lock Re-Acquisition
-- ============================================================================
print("\n--- Scenario (a): SeaRouterService TeleportAsync failure recovery ---")
do
	local ds = makeMockDataStore()
	local ses: MockSession = {
		userId = 4201,
		sessionLockId = "job-sea1-01",
		placeId = 100001,
		seaId = 1,
		acquiredAtUtc = nowUtc,
		dirty = true,
		loadFailed = false,
		lastLockRefresh = nowUtc,
		profile = {
			verits = 250000,
			tarots = 1200,
			herbStorageBag = { breeze_mint = 1 },
			transitTicketId = "ticket-001",
		},
	}

	-- Initial locked save
	local okInit = savePlayer(ds, ses, false)
	assertTrue(okInit, "(a1) Initial save acquires session lock")
	local beforeSnap = ds.peek("firstsea_4201")
	assertEq(beforeSnap._sessionLockId, "job-sea1-01", "(a1) Initial _sessionLockId set")

	-- SeaRouterService releases lock prior to TeleportAsync
	local okRel = endSessionAndSave(ds, ses)
	assertTrue(okRel, "(a2) endSessionAndSave releases lock cleanly")
	local releasedSnap = ds.peek("firstsea_4201")
	assertEq(releasedSnap._sessionLockId, nil, "(a2) _sessionLockId cleared before TeleportAsync")
	assertEq(releasedSnap.ActiveSession, nil, "(a2) ActiveSession cleared before TeleportAsync")

	-- Inject TeleportAsync failure & run SeaRouterService recovery branch
	nowUtc += 5
	local tpOk = pcall(function()
		error("TeleportInitFailed: target server unavailable")
	end)
	assertTrue(not tpOk, "(a3) TeleportAsync failure injected")
	if not tpOk then
		ses.dirty = true
		local reOk = savePlayer(ds, ses, false)
		assertTrue(reOk, "(a3) Recovery savePlayer(player, false) succeeds")
	end
	local recoveredSnap = ds.peek("firstsea_4201")
	assertEq(recoveredSnap._sessionLockId, "job-sea1-01", "(a3) Lock re-acquired by originating Sea 1 server")
	assertEq(recoveredSnap._sessionLockTime, nowUtc, "(a3) Lock timestamp refreshed on re-acquire")
	assertEq(ses.dirty, false, "(a3) session.dirty cleared after recovery save")
	assertEq(ses.loadFailed, false, "(a3) session remains writable after recovery")

	-- Adversarial sub-case: another server steals lock during teleport gap
	local okRel2 = endSessionAndSave(ds, ses)
	assertTrue(okRel2, "(a4) Second endSessionAndSave releases lock")
	nowUtc += 2
	ds.UpdateAsync("firstsea_4201", function(old: any)
		old._sessionLockId = "job-sea2-99"
		old._sessionLockTime = nowUtc
		old.ActiveSession = {
			placeId = 100002,
			jobId = "job-sea2-99",
			serverLockId = "job-sea2-99",
			acquiredAtUtc = nowUtc,
			heartbeatAtUtc = nowUtc,
			expiresAtUtc = nowUtc + LOCK_STALE_SEC,
			schemaVersion = SCHEMA_VERSION,
			seaId = 2,
		}
		return old
	end)
	ses.dirty = true
	local stolenOk, stolenErr = savePlayer(ds, ses, false)
	assertTrue(not stolenOk, "(a4) Recovery aborts when foreign fresh lock detected")
	assertEq(stolenErr, "lock_owned_by_other_server", "(a4) Error reports foreign lock owner")
	assertEq(ses.loadFailed, true, "(a4) session.loadFailed flips true to prevent split-brain writes")
	assertEq(ds.peek("firstsea_4201")._sessionLockId, "job-sea2-99", "(a4) Foreign server lock left intact")
end

-- ============================================================================
-- (b) DisconnectGraceService 90s PvE TTL Expiry vs. PvP Rejection
-- ============================================================================
print("\n--- Scenario (b): DisconnectGraceService 90s PvE TTL vs PvP rejection ---")
do
	local graceStore: { [string]: { snapshot: { [string]: any }, expiresAt: number } } = {}
	local stagedBoss: { [number]: { [string]: number } } = {}
	local stagedQuest: { [number]: { [string]: any } } = {}
	local stagedEvent: { [number]: { [string]: boolean } } = {}

	local function graceKey(uid: number): string
		return "grace_" .. tostring(math.floor(uid))
	end

	local function clearStaged(uid: number)
		stagedBoss[uid] = nil
		stagedQuest[uid] = nil
		stagedEvent[uid] = nil
	end

	local function saveGrace(uid: number, inPvp: boolean): boolean
		if inPvp then
			clearStaged(uid)
			graceStore[graceKey(uid)] = nil
			return false
		end
		local hasData = (stagedBoss[uid] ~= nil) or (stagedQuest[uid] ~= nil) or (stagedEvent[uid] ~= nil)
		if not hasData then
			return false
		end
		graceStore[graceKey(uid)] = {
			snapshot = {
				userId = uid,
				bossDamage = deepCopy(stagedBoss[uid] or {}),
				questState = deepCopy(stagedQuest[uid]),
				eventIds = deepCopy(stagedEvent[uid] or {}),
				savedAt = nowUtc,
			},
			expiresAt = nowUtc + GRACE_TTL_SEC,
		}
		clearStaged(uid)
		return true
	end

	local function restoreGrace(uid: number): { [string]: any }?
		local entry = graceStore[graceKey(uid)]
		if not entry then
			return nil
		end
		graceStore[graceKey(uid)] = nil
		if nowUtc <= entry.expiresAt then
			return entry.snapshot
		end
		return nil
	end

	-- PvE disconnect within 90s TTL -> restores once & consumes
	local uid = 9001
	stagedBoss[uid] = { boss_sea1_20 = 37.5 }
	stagedQuest[uid] = { questId = "Sea1_20_Q1", progress = 4 }
	stagedEvent[uid] = { flashpoint_17 = true }
	local savedPve = saveGrace(uid, false)
	assertTrue(savedPve, "(b1) PvE disconnect persists 90s grace snapshot")
	nowUtc += 89
	local restored = restoreGrace(uid)
	assertTrue(restored ~= nil, "(b1) Rejoin at +89s restores PvE grace snapshot")
	if restored ~= nil then
		assertEq(restored.bossDamage.boss_sea1_20, 37.5, "(b1) Boss damage share preserved")
		assertEq(restored.questState.progress, 4, "(b1) Quest progress preserved")
		assertEq(restored.eventIds.flashpoint_17, true, "(b1) Event participation preserved")
	end
	assertEq(restoreGrace(uid), nil, "(b1) Grace snapshot consumed after first restore")

	-- PvE disconnect past 90s TTL -> returns nil (expired)
	stagedBoss[uid] = { boss_sea1_10 = 20.0 }
	assertTrue(saveGrace(uid, false), "(b2) Second PvE disconnect saved")
	nowUtc += 91
	assertEq(restoreGrace(uid), nil, "(b2) Rejoin at +91s expires grace snapshot cleanly")

	-- PvP disconnect -> refused & purges any existing snapshot
	stagedBoss[uid] = { boss_sea1_15 = 55.0 }
	assertTrue(saveGrace(uid, false), "(b3) Pre-existing PvE snapshot seeded")
	stagedBoss[uid] = { boss_sea1_15 = 80.0 }
	local savedPvp = saveGrace(uid, true)
	assertTrue(not savedPvp, "(b3) PvP disconnect strictly refuses grace snapshot")
	assertEq(restoreGrace(uid), nil, "(b3) PvP disconnect purges prior grace entry")
	assertEq(stagedBoss[uid], nil, "(b3) PvP disconnect clears staged damage buffer")
end

-- ============================================================================
-- (c) TradingService 2PC Mid-Commit DataStore Throttling Rollback
-- ============================================================================
print("\n--- Scenario (c): TradingService 2PC mid-commit throttle rollback ---")
do
	local ds = makeMockDataStore()
	local sesA: MockSession = {
		userId = 7001,
		sessionLockId = "job-trade-01",
		placeId = 100001,
		seaId = 1,
		acquiredAtUtc = nowUtc,
		dirty = false,
		loadFailed = false,
		lastLockRefresh = nowUtc,
		profile = {
			herbStorageBag = { ember_lotus = 2, tide_kelp = 1 },
			lastTradeId = "none",
			unlockedTitles = {},
		},
	}
	local sesB: MockSession = {
		userId = 7002,
		sessionLockId = "job-trade-01",
		placeId = 100001,
		seaId = 1,
		acquiredAtUtc = nowUtc,
		dirty = false,
		loadFailed = false,
		lastLockRefresh = nowUtc,
		profile = {
			herbStorageBag = { gale_fern = 1, obsidian_root = 1 },
			lastTradeId = "none",
			unlockedTitles = {},
		},
	}
	assertTrue(savePlayer(ds, sesA, false), "(c0) Seed trader A")
	assertTrue(savePlayer(ds, sesB, false), "(c0) Seed trader B")

	local auditLog: { { tradeId: string, phase: string } } = {}
	local busy: { [number]: boolean } = {}

	local function executeTwoPhaseTrade(
		sA: MockSession,
		sB: MockSession,
		offerA: { string },
		offerB: { string },
		tradeId: string
	): (boolean, string)
		busy[sA.userId] = true
		busy[sB.userId] = true

		local preBagA = deepCopy(sA.profile.herbStorageBag)
		local preBagB = deepCopy(sB.profile.herbStorageBag)
		local preTradeIdA = sA.profile.lastTradeId
		local preTradeIdB = sB.profile.lastTradeId
		local preTitleA = sA.profile.unlockedTitles.t069 == true
		local preTitleB = sB.profile.unlockedTitles.t069 == true

		table.insert(auditLog, { tradeId = tradeId, phase = "prepare" })

		-- Phase 1: Stage swap in memory
		for _, hid in ipairs(offerA) do
			local c = sA.profile.herbStorageBag[hid] or 0
			sA.profile.herbStorageBag[hid] = if c > 1 then c - 1 else nil
		end
		for _, hid in ipairs(offerB) do
			local c = sB.profile.herbStorageBag[hid] or 0
			sB.profile.herbStorageBag[hid] = if c > 1 then c - 1 else nil
		end
		for _, hid in ipairs(offerB) do
			sA.profile.herbStorageBag[hid] = (sA.profile.herbStorageBag[hid] or 0) + 1
		end
		for _, hid in ipairs(offerA) do
			sB.profile.herbStorageBag[hid] = (sB.profile.herbStorageBag[hid] or 0) + 1
		end
		sA.profile.lastTradeId = tradeId
		sB.profile.lastTradeId = tradeId
		sA.profile.unlockedTitles.t069 = true
		sB.profile.unlockedTitles.t069 = true
		sA.dirty = true
		sB.dirty = true

		-- Phase 2: Commit both saves; rollback both on mid-commit failure/throttle
		local okA, errA = savePlayer(ds, sA, false)
		local okB, errB = false, "skipped_due_to_A"
		if okA then
			okB, errB = savePlayer(ds, sB, false)
		end

		if not okA or not okB then
			sA.profile.herbStorageBag = preBagA
			sB.profile.herbStorageBag = preBagB
			sA.profile.lastTradeId = preTradeIdA
			sB.profile.lastTradeId = preTradeIdB
			sA.profile.unlockedTitles.t069 = if preTitleA then true else nil
			sB.profile.unlockedTitles.t069 = if preTitleB then true else nil
			sA.dirty = true
			sB.dirty = true

			-- Re-persist reverted A if A had already written to DataStore
			if okA then
				savePlayer(ds, sA, false)
			end
			table.insert(auditLog, { tradeId = tradeId, phase = "rollback" })
			busy[sA.userId] = nil
			busy[sB.userId] = nil
			return false, tostring(errA or errB)
		end

		table.insert(auditLog, { tradeId = tradeId, phase = "commit" })
		busy[sA.userId] = nil
		busy[sB.userId] = nil
		return true, "commit"
	end

	local function totalItemCount(sA: MockSession, sB: MockSession): number
		local sum = 0
		for _, v in pairs(sA.profile.herbStorageBag) do
			sum += v
		end
		for _, v in pairs(sB.profile.herbStorageBag) do
			sum += v
		end
		return sum
	end

	local initialTotal = totalItemCount(sesA, sesB)
	assertEq(initialTotal, 5, "(c0) Initial conserved item count is 5")

	-- Inject DataStore throttle on trader B mid-commit (after A writes)
	ds.setThrottle("firstsea_7002", true)
	local okFail, failReason = executeTwoPhaseTrade(sesA, sesB, { "ember_lotus" }, { "gale_fern" }, "tr_fail_01")
	assertTrue(not okFail, "(c1) Trade aborts on mid-commit DataStore throttle")
	assertTrue(string.find(failReason, "throttled") ~= nil, "(c1) Failure reason captures throttle")
	assertEq(sesA.profile.herbStorageBag.ember_lotus, 2, "(c1) Trader A ember_lotus rolled back")
	assertEq(sesA.profile.herbStorageBag.gale_fern, nil, "(c1) Trader A gale_fern reverted")
	assertEq(sesB.profile.herbStorageBag.gale_fern, 1, "(c1) Trader B gale_fern rolled back")
	assertEq(sesB.profile.herbStorageBag.ember_lotus, nil, "(c1) Trader B ember_lotus reverted")
	assertEq(sesA.profile.lastTradeId, "none", "(c1) Trader A lastTradeId rolled back")
	assertEq(sesB.profile.lastTradeId, "none", "(c1) Trader B lastTradeId rolled back")
	assertEq(ds.peek("firstsea_7001").herbStorageBag.ember_lotus, 2, "(c1) Persisted trader A DataStore snapshot reverted")
	assertEq(ds.peek("firstsea_7001").lastTradeId, "none", "(c1) Persisted trader A lastTradeId reverted")
	assertEq(totalItemCount(sesA, sesB), initialTotal, "(c1) Zero dupes / zero loss after rollback")
	assertEq(busy[7001], nil, "(c1) Trader A swapBusy cleared")
	assertEq(busy[7002], nil, "(c1) Trader B swapBusy cleared")
	assertEq(auditLog[#auditLog].phase, "rollback", "(c1) Audit log records rollback phase")

	-- Clear throttle and verify clean commit
	ds.setThrottle("firstsea_7002", false)
	local okCommit = executeTwoPhaseTrade(sesA, sesB, { "ember_lotus" }, { "gale_fern" }, "tr_ok_02")
	assertTrue(okCommit, "(c2) Trade commits cleanly once throttle clears")
	assertEq(sesA.profile.herbStorageBag.ember_lotus, 1, "(c2) Trader A ember_lotus decremented")
	assertEq(sesA.profile.herbStorageBag.gale_fern, 1, "(c2) Trader A received gale_fern")
	assertEq(sesB.profile.herbStorageBag.ember_lotus, 1, "(c2) Trader B received ember_lotus")
	assertEq(sesB.profile.herbStorageBag.gale_fern, nil, "(c2) Trader B gale_fern decremented")
	assertEq(sesA.profile.lastTradeId, "tr_ok_02", "(c2) Shared tradeId on A")
	assertEq(sesB.profile.lastTradeId, "tr_ok_02", "(c2) Shared tradeId on B")
	assertEq(sesA.profile.unlockedTitles.t069, true, "(c2) Title t069 unlocked on A")
	assertEq(sesB.profile.unlockedTitles.t069, true, "(c2) Title t069 unlocked on B")
	assertEq(totalItemCount(sesA, sesB), initialTotal, "(c2) Item count conserved after commit")
	assertEq(auditLog[#auditLog].phase, "commit", "(c2) Audit log records commit phase")
end

-- ============================================================================
-- (d) rbxoc-Compatible ActiveSession Metadata Structure & Stale-Lock Takeover
-- ============================================================================
print("\n--- Scenario (d): rbxoc ActiveSession metadata & stale-lock takeover ---")
do
	local ds = makeMockDataStore()
	local ses1: MockSession = {
		userId = 8008,
		sessionLockId = "rbxoc-job-alpha",
		placeId = 100002,
		seaId = 2,
		acquiredAtUtc = nowUtc,
		dirty = true,
		loadFailed = false,
		lastLockRefresh = nowUtc,
		profile = {
			verits = 500000,
			tarots = 4500,
			weaponInscriptions = {},
			awakenedMoveToggles = {},
			auraTransferLedger = {},
		},
	}

	assertTrue(savePlayer(ds, ses1, false), "(d1) Save with rbxoc ActiveSession metadata succeeds")
	local snap = ds.peek("firstsea_8008")
	local safe, safeErr = isJsonSafe(snap, 0)
	assertTrue(safe, "(d1) Entire snapshot is JSON-safe: " .. tostring(safeErr))

	local active = snap.ActiveSession
	assertTrue(type(active) == "table", "(d1) ActiveSession metadata table present")
	assertEq(active.placeId, 100002, "(d1) ActiveSession.placeId matches")
	assertEq(active.jobId, "rbxoc-job-alpha", "(d1) ActiveSession.jobId matches")
	assertEq(active.serverLockId, "rbxoc-job-alpha", "(d1) ActiveSession.serverLockId matches")
	assertEq(active.acquiredAtUtc, ses1.acquiredAtUtc, "(d1) ActiveSession.acquiredAtUtc valid")
	assertEq(active.heartbeatAtUtc, nowUtc, "(d1) ActiveSession.heartbeatAtUtc valid")
	assertEq(active.expiresAtUtc, nowUtc + LOCK_STALE_SEC, "(d1) ActiveSession.expiresAtUtc == +600s")
	assertEq(active.schemaVersion, SCHEMA_VERSION, "(d1) ActiveSession.schemaVersion == 3")
	assertEq(active.seaId, 2, "(d1) ActiveSession.seaId == 2")

	-- Reject takeover while lock is fresh (+300s < 600s)
	nowUtc += 300
	local ses2: MockSession = {
		userId = 8008,
		sessionLockId = "rbxoc-job-beta",
		placeId = 100003,
		seaId = 3,
		acquiredAtUtc = nowUtc,
		dirty = true,
		loadFailed = false,
		lastLockRefresh = nowUtc,
		profile = deepCopy(ses1.profile),
	}
	local rejectedOk, rejectedErr = savePlayer(ds, ses2, false)
	assertTrue(not rejectedOk, "(d2) Foreign server blocked while ActiveSession lock is fresh (+300s)")
	assertEq(rejectedErr, "lock_owned_by_other_server", "(d2) Proper foreign lock rejection code")

	-- Allow takeover after stale lock expires (+601s total >= 600s)
	nowUtc += 301
	ses2.loadFailed = false
	local takeoverOk = savePlayer(ds, ses2, false)
	assertTrue(takeoverOk, "(d3) Foreign server takes over stale lock at +601s")
	local afterSnap = ds.peek("firstsea_8008")
	assertEq(afterSnap.ActiveSession.jobId, "rbxoc-job-beta", "(d3) ActiveSession updated to new owner")
	assertEq(afterSnap.ActiveSession.seaId, 3, "(d3) ActiveSession.seaId updated to Sea 3")
end

print(string.format("\nSUMMARY: %d PASSED, %d FAILED", passed, failed))
if failed > 0 then
	error(string.format("headless_datastore_fault_sim failed with %d assertion failure(s)", failed))
end
