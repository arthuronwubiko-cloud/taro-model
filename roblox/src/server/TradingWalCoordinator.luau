--!strict
-- Coordinator Write-Ahead Log (2PC) & Escrow Module for Safe-Zone Trading
-- Stores:
--   * TarosTradeWal_v1 (PREPARED -> COMMITTED / ABORTED state transitions)
--   * TarosTradeEscrow_v1 (DataStoreGetOptions UseCache = false for crash-safe escrow reconciliation)
-- Enforces:
--   * Restore-before-resave item conservation on rollback
--   * 5.0s Stage-2 OfferStateVersion lock
--   * Recipient maxUnlockedSeaId gate & BoundUntradeable reversal protection

local DataStoreService = game:GetService("DataStoreService")

export type WalState = "PREPARED" | "COMMITTED" | "ABORTED"

export type WalRecord = {
	tradeId: string,
	state: WalState,
	userA: number,
	userB: number,
	offerA: { string },
	offerB: { string },
	offerStateVersion: number,
	createdAt: number,
	updatedAt: number,
	reason: string?,
}

export type EscrowRecord = {
	tradeId: string,
	ownerUserId: number,
	items: { string },
	boundUntradeable: boolean,
	released: boolean,
	timestamp: number,
}

local TradingWalCoordinator = {}

TradingWalCoordinator.WAL_STORE_NAME = "TarosTradeWal_v1"
TradingWalCoordinator.ESCROW_STORE_NAME = "TarosTradeEscrow_v1"
TradingWalCoordinator.STAGE2_LOCK_SECONDS = 5.0

local walStore: DataStore? = nil
local escrowStore: DataStore? = nil
local inMemoryWal: { [string]: WalRecord } = {}
local inMemoryEscrow: { [string]: EscrowRecord } = {}

local function makeUncachedGetOptions(): any?
	local ok, opts = pcall(function()
		local o = Instance.new("DataStoreGetOptions")
		o.UseCache = false
		return o
	end)
	return if ok then opts else nil
end

function TradingWalCoordinator.init()
	if not walStore then
		local okWal, storeWal = pcall(function() return DataStoreService:GetDataStore(TradingWalCoordinator.WAL_STORE_NAME) end)
		if okWal then walStore = storeWal end
	end
	if not escrowStore then
		local okEsc, storeEsc = pcall(function() return DataStoreService:GetDataStore(TradingWalCoordinator.ESCROW_STORE_NAME) end)
		if okEsc then escrowStore = storeEsc end
	end
end

function TradingWalCoordinator.getMaxUnlockedSeaId(profile: any): number
	if typeof(profile) ~= "table" then return 1 end
	local maxSea = 1
	if typeof(profile.unlockedSeas) == "table" then
		if profile.unlockedSeas.sea3 == true then
			return 3
		elseif profile.unlockedSeas.sea2 == true then
			maxSea = 2
		end
	end
	local cur = tonumber(profile.currentSeaId)
	if cur and cur >= 1 and cur <= 3 then maxSea = math.max(maxSea, math.floor(cur)) end
	return maxSea
end

function TradingWalCoordinator.isBoundUntradeable(itemDef: any): boolean
	if typeof(itemDef) ~= "table" then return false end
	return itemDef.BoundUntradeable == true or itemDef.boundUntradeable == true
end

function TradingWalCoordinator.canRecipientReceiveItem(recipientProfile: any, itemDef: any): (boolean, string?)
	if TradingWalCoordinator.isBoundUntradeable(itemDef) then return false, "item_bound_untradeable" end
	local reqSea = if typeof(itemDef) == "table" then tonumber(itemDef.requiredSeaId) or tonumber(itemDef.minSeaId) or 1 else 1
	local maxSea = TradingWalCoordinator.getMaxUnlockedSeaId(recipientProfile)
	if reqSea > maxSea then return false, string.format("recipient_sea_locked_requires_sea_%d", math.floor(reqSea)) end
	return true, nil
end

function TradingWalCoordinator.writeWal(tradeId: string, state: WalState, userA: number, userB: number, offerA: { string }, offerB: { string }, offerStateVersion: number, reason: string?): WalRecord
	local now = os.time()
	local existing = inMemoryWal[tradeId]
	local rec: WalRecord = {
		tradeId = tradeId,
		state = state,
		userA = userA,
		userB = userB,
		offerA = table.clone(offerA),
		offerB = table.clone(offerB),
		offerStateVersion = offerStateVersion,
		createdAt = if existing then existing.createdAt else now,
		updatedAt = now,
		reason = reason,
	}
	inMemoryWal[tradeId] = rec

	local ws = walStore
	if ws then pcall(function()
		ws:UpdateAsync("wal_" .. tradeId, function() return rec end)
	end) end
	return rec
end

function TradingWalCoordinator.getWal(tradeId: string): WalRecord?
	local ws = walStore
	if ws then
		local opts = makeUncachedGetOptions()
		local ok, val = pcall(function()
			if opts then return (ws :: any):GetAsync("wal_" .. tradeId, opts) end
			return ws:GetAsync("wal_" .. tradeId)
		end)
		if ok and typeof(val) == "table" then return val :: WalRecord end
	end
	return inMemoryWal[tradeId]
end

function TradingWalCoordinator.stageEscrow(tradeId: string, ownerUserId: number, items: { string }, boundUntradeable: boolean?): EscrowRecord
	local key = "esc_" .. tradeId .. "_" .. tostring(ownerUserId)
	local rec: EscrowRecord = {
		tradeId = tradeId,
		ownerUserId = ownerUserId,
		items = table.clone(items),
		boundUntradeable = boundUntradeable == true,
		released = false,
		timestamp = os.time(),
	}
	inMemoryEscrow[key] = rec

	local es = escrowStore
	if es then pcall(function()
		es:UpdateAsync(key, function() return rec end)
	end) end
	return rec
end

function TradingWalCoordinator.getEscrowUncached(tradeId: string, ownerUserId: number): EscrowRecord?
	local key = "esc_" .. tradeId .. "_" .. tostring(ownerUserId)
	local es = escrowStore
	if es then
		local opts = makeUncachedGetOptions()
		local ok, val = pcall(function()
			if opts then return (es :: any):GetAsync(key, opts) end
			return es:GetAsync(key)
		end)
		if ok and typeof(val) == "table" then return val :: EscrowRecord end
	end
	return inMemoryEscrow[key]
end

function TradingWalCoordinator.releaseEscrow(tradeId: string, ownerUserId: number)
	local key = "esc_" .. tradeId .. "_" .. tostring(ownerUserId)
	local rec = inMemoryEscrow[key]
	if rec then rec.released = true end
	local es = escrowStore
	if es then pcall(function()
		es:UpdateAsync(key, function(old: any)
			if typeof(old) == "table" then
				old.released = true
				return old
			end
			return nil
		end)
	end) end
end

-- Restores both traders' bags and lastTradeId BEFORE issuing any compensating re-save.
function TradingWalCoordinator.restoreBeforeResave(sesA: any, sesB: any, prevBagA: { [string]: number }, prevBagB: { [string]: number }, prevTradeIdA: any, prevTradeIdB: any)
	sesA.profile.herbStorageBag = table.clone(prevBagA)
	sesB.profile.herbStorageBag = table.clone(prevBagB)
	sesA.profile.lastTradeId = prevTradeIdA
	sesB.profile.lastTradeId = prevTradeIdB
	sesA.dirty = true
	sesB.dirty = true
end

function TradingWalCoordinator.getStage2LockRemaining(lockStartedAt: number?, nowClock: number): number
	if not lockStartedAt then return 0 end
	return math.max(0, TradingWalCoordinator.STAGE2_LOCK_SECONDS - (nowClock - lockStartedAt))
end

return TradingWalCoordinator
