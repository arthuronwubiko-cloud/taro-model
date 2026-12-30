--!strict
-- Safe-Zone Trading Table Server Service
--   * Distance check <= 25 studs from a Safe-Zone Trading Table (#0, #6, or unvaulted #21)
--   * Explicit Invite -> AcceptInvite / DeclineInvite consent handshake (15s expiry; Start aliases Invite)
--   * Strict loadFailed session guard (blocks read-only dupe exploits across invite, offer, ready & swap)
--   * Max 4 items per side (physical herbStorageBag items)
--   * Rejects (0, 0) empty trades & enforces <= 40% value-parity cap
--   * 3s Ready -> Confirm countdown (resets immediately on any offer edit)
--   * Atomic swap with shared tradeId + immediate savePlayer on both traders & unlocks Title #069

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))
local RemoteSanitizer = require(Shared:WaitForChild("RemoteSanitizer"))
local DevArsenalConfig = require(Shared:WaitForChild("DevArsenalConfig"))
local Herbs = Shared:WaitForChild("Herbs")
local SpiritHerbRegistry = require(Herbs:WaitForChild("SpiritHerbRegistry"))
local TitleService = require(script.Parent:WaitForChild("TitleService"))
local TradingWalCoordinator = require(script.Parent:WaitForChild("TradingWalCoordinator"))

type TradeOffer = { string }

export type TradeAuditEntry = {
	tradeId: string,
	timestamp: number,
	userA: number,
	userB: number,
	offerA: { string },
	offerB: { string },
	valueA: number,
	valueB: number,
	phase: string,
}

type PendingTradeInvite = {
	fromUserId: number,
	toUserId: number,
	expiresAt: number,
	tablePos: Vector3,
}

type TradeSession = {
	id: number,
	pA: Player,
	pB: Player,
	offerA: TradeOffer,
	offerB: TradeOffer,
	offerStateVersion: number,
	stage2LockStartedAt: number?,
	readyA: boolean,
	readyB: boolean,
	countdownEndsAt: number?,
	countdownToken: number,
	tablePos: Vector3,
	swapping: boolean,
}

local MAX_TABLE_DISTANCE = 25
local MAX_ITEMS_PER_SIDE = 4
local MAX_PARITY_DIFF = 0.40
local COUNTDOWN_SECONDS = TradingWalCoordinator.STAGE2_LOCK_SECONDS
local INVITE_EXPIRY_SEC = 15.0
local MAX_AUDIT_ENTRIES = 50
local TRADE_AUDIT_STORE_NAME = "TarosTradeAudit_v1"

local TradingService = {}

local activeTradeByPlayer: { [Player]: TradeSession } = {}
local swapBusyByPlayer: { [Player]: boolean } = {}
local pendingInvitesByTarget: { [number]: { [number]: PendingTradeInvite } } = {}
local auditRingBuffer: { TradeAuditEntry } = {}
local auditStore: DataStore? = nil
local nextTradeId = 1
local initialized = false
local playerDataServiceRef: any = nil

local function recordTradeAudit(entry: TradeAuditEntry)
	table.insert(auditRingBuffer, entry)
	while #auditRingBuffer > MAX_AUDIT_ENTRIES do
		table.remove(auditRingBuffer, 1)
	end
	local ds = auditStore
	if ds then
		task.spawn(function()
			pcall(function()
				ds:UpdateAsync("recent_trades", function(old: any)
					local list: { any } = if typeof(old) == "table" then old else {}
					table.insert(list, entry)
					while #list > MAX_AUDIT_ENTRIES do
						table.remove(list, 1)
					end
					return list
				end)
			end)
		end)
	end
end

local function getItemValue(herbId: string): number
	local h = SpiritHerbRegistry.get(herbId)
	if not h then return 0 end
	return math.max(0, tonumber(h.veritPrice) or 0)
end

local function computeOfferValue(offer: TradeOffer): number
	local total = 0
	for _, hid in ipairs(offer) do
		total += getItemValue(hid)
	end
	return total
end

local function hasNonEmptyOffer(offerA: TradeOffer, offerB: TradeOffer): boolean
	if #offerA == 0 and #offerB == 0 then return false end
	local valA = computeOfferValue(offerA)
	local valB = computeOfferValue(offerB)
	return (valA > 0 or valB > 0)
end

local function computeParityRatio(valA: number, valB: number): number
	if valA == 0 and valB == 0 then
		return 1.0 -- Empty (0, 0) trades are invalid
	end
	return math.abs(valA - valB) / math.max(1, valA, valB)
end

local function isParityValid(offerA: TradeOffer, offerB: TradeOffer): boolean
	if not hasNonEmptyOffer(offerA, offerB) then return false end
	local valA = computeOfferValue(offerA)
	local valB = computeOfferValue(offerB)
	return computeParityRatio(valA, valB) <= MAX_PARITY_DIFF
end

local function isSessionTradeable(player: Player): (boolean, any?, string?)
	if swapBusyByPlayer[player] then return false, nil, "A previous trade is still saving. Please wait." end
	local session = playerDataServiceRef and playerDataServiceRef.getSession(player)
	if not session or not session.profile then return false, nil, "Player data session is unavailable." end
	if session.loadFailed == true then return false, nil, player.Name .. "'s data is in read-only mode (loadFailed); trading blocked." end
	return true, session, nil
end

local function findNearestTradingTable(pos: Vector3): (Vector3?, number)
	local bestPos: Vector3? = nil
	local bestDist = math.huge

	for _, desc in ipairs(Workspace:GetDescendants()) do
		if desc.Name == "Safe-Zone Trading Table" or desc:GetAttribute("Station") == "TradingTable" then
			local p: Vector3? = nil
			if desc:IsA("BasePart") then
				p = desc.Position
			elseif desc:IsA("Model") then
				local ok, cf = pcall(function() return desc:GetPivot() end)
				if ok then p = cf.Position end
			end
			if p then
				local d = (p - pos).Magnitude
				if d < bestDist then
					bestDist = d
					bestPos = p
				end
			end
		end
	end
	return bestPos, bestDist
end

local function isNearTable(player: Player, tablePos: Vector3?): (boolean, Vector3?)
	local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp then return false, nil end
	if tablePos then return (hrp.Position - tablePos).Magnitude <= MAX_TABLE_DISTANCE, tablePos end
	local nearest, dist = findNearestTradingTable(hrp.Position)
	if nearest and dist <= MAX_TABLE_DISTANCE then return true, nearest end
	return false, nearest
end

local function validateOfferOwnership(player: Player, offer: TradeOffer): boolean
	local ok, session = isSessionTradeable(player)
	if not ok or not session then return false end
	if #offer > MAX_ITEMS_PER_SIDE then return false end

	local bag = session.profile.herbStorageBag or {}
	local needed: { [string]: number } = {}
	for _, hid in ipairs(offer) do
		if DevArsenalConfig.isDeveloperId(hid) or not SpiritHerbRegistry.get(hid) then return false end
		needed[hid] = (needed[hid] or 0) + 1
	end
	for hid, qty in pairs(needed) do
		if (bag[hid] or 0) < qty then return false end
	end
	return true
end

local function notify(player: Player, text: string, color: Color3?)
	Remotes.getEvent("ToastMessage"):FireClient(player, {
		text = text,
		color = color or Color3.fromRGB(102, 217, 168),
	})
end

local function pruneExpiredInvites(targetUserId: number)
	local bucket = pendingInvitesByTarget[targetUserId]
	if not bucket then return end
	local now = os.clock()
	for fromId, inv in pairs(bucket) do
		if now >= inv.expiresAt then bucket[fromId] = nil end
	end
	if next(bucket) == nil then pendingInvitesByTarget[targetUserId] = nil end
end

local function buildIncomingInviteList(player: Player): { { fromUserId: number, fromName: string, expiresIn: number } }
	pruneExpiredInvites(player.UserId)
	local out: { { fromUserId: number, fromName: string, expiresIn: number } } = {}
	local bucket = pendingInvitesByTarget[player.UserId]
	if not bucket then return out end
	local now = os.clock()
	for fromId, inv in pairs(bucket) do
		local sender = Players:GetPlayerByUserId(fromId)
		if sender and sender.Parent == Players and now < inv.expiresAt then table.insert(out, {
			fromUserId = fromId,
			fromName = sender.Name,
			expiresIn = math.max(0, math.ceil(inv.expiresAt - now)),
		}) end
	end
	return out
end

local function syncIdleInvites(player: Player)
	if not player or not player.Parent or activeTradeByPlayer[player] then return end
	Remotes.getEvent("TradeSync"):FireClient(player, {
		active = false,
		incomingInvites = buildIncomingInviteList(player),
	})
end

local function syncTradeSide(trade: TradeSession, player: Player)
	local isA = (player == trade.pA)
	local partner = if isA then trade.pB else trade.pA
	local myOffer = if isA then trade.offerA else trade.offerB
	local theirOffer = if isA then trade.offerB else trade.offerA
	local myVal = computeOfferValue(myOffer)
	local theirVal = computeOfferValue(theirOffer)
	local parity = computeParityRatio(myVal, theirVal)
	local parityOk = isParityValid(myOffer, theirOffer)
	local countdownLeft = 0
	if trade.countdownEndsAt then countdownLeft = math.max(0, math.ceil(trade.countdownEndsAt - os.clock())) end

	Remotes.getEvent("TradeSync"):FireClient(player, {
		active = true,
		tradeId = trade.id,
		partnerName = partner.Name,
		partnerUserId = partner.UserId,
		myOffer = myOffer,
		theirOffer = theirOffer,
		myValue = myVal,
		theirValue = theirVal,
		parityRatio = parity,
		parityOk = parityOk,
		myReady = if isA then trade.readyA else trade.readyB,
		theirReady = if isA then trade.readyB else trade.readyA,
		offerStateVersion = trade.offerStateVersion,
		stage2LockRemaining = TradingWalCoordinator.getStage2LockRemaining(trade.stage2LockStartedAt, os.clock()),
		countdown = countdownLeft,
	})
end

local function syncTrade(trade: TradeSession)
	if trade.pA and trade.pA.Parent then syncTradeSide(trade, trade.pA) end
	if trade.pB and trade.pB.Parent then syncTradeSide(trade, trade.pB) end
end

local function clearTrade(trade: TradeSession, reason: string?)
	if activeTradeByPlayer[trade.pA] == trade then activeTradeByPlayer[trade.pA] = nil end
	if activeTradeByPlayer[trade.pB] == trade then activeTradeByPlayer[trade.pB] = nil end
	trade.countdownToken += 1
	trade.countdownEndsAt = nil
	trade.stage2LockStartedAt = nil

	for _, p in ipairs({ trade.pA, trade.pB }) do
		if p and p.Parent then
			Remotes.getEvent("TradeSync"):FireClient(p, {
				active = false,
				incomingInvites = buildIncomingInviteList(p),
			})
			if reason then notify(p, reason, Color3.fromRGB(217, 186, 98)) end
		end
	end
end

local function resetReady(trade: TradeSession)
	trade.readyA = false
	trade.readyB = false
	trade.offerStateVersion = (trade.offerStateVersion or 1) + 1
	trade.stage2LockStartedAt = nil
	trade.countdownEndsAt = nil
	trade.countdownToken += 1
end

local function executeAtomicSwap(trade: TradeSession)
	if trade.swapping then return end
	local pA, pB = trade.pA, trade.pB
	if not pA.Parent or not pB.Parent then
		clearTrade(trade, "Trade cancelled: partner left.")
		return
	end
	if not isNearTable(pA, trade.tablePos) or not isNearTable(pB, trade.tablePos) then
		clearTrade(trade, "Trade cancelled: moved too far from Trading Table (>25 studs).")
		return
	end

	local okA, sesA, errA = isSessionTradeable(pA)
	local okB, sesB, errB = isSessionTradeable(pB)
	if not okA or not sesA or not okB or not sesB then
		clearTrade(trade, "Trade cancelled: " .. tostring(errA or errB or "session unavailable."))
		return
	end

	if not hasNonEmptyOffer(trade.offerA, trade.offerB) then
		resetReady(trade)
		syncTrade(trade)
		notify(pA, "Trade rejected: at least 1 valued item must be offered.", Color3.fromRGB(217, 102, 102))
		notify(pB, "Trade rejected: at least 1 valued item must be offered.", Color3.fromRGB(217, 102, 102))
		return
	end

	if not isParityValid(trade.offerA, trade.offerB) then
		resetReady(trade)
		syncTrade(trade)
		notify(pA, "Trade rejected: value difference exceeds 40% cap.", Color3.fromRGB(217, 102, 102))
		notify(pB, "Trade rejected: value difference exceeds 40% cap.", Color3.fromRGB(217, 102, 102))
		return
	end

	if not validateOfferOwnership(pA, trade.offerA) or not validateOfferOwnership(pB, trade.offerB) then
		clearTrade(trade, "Trade cancelled: offered items changed.")
		return
	end

	-- Verify recipient maxUnlockedSeaId & BoundUntradeable gates on both directions
	for _, hid in ipairs(trade.offerA) do
		local okRecv, reason = TradingWalCoordinator.canRecipientReceiveItem(sesB.profile, SpiritHerbRegistry.get(hid))
		if not okRecv then
			clearTrade(trade, "Trade rejected: partner cannot receive " .. hid .. " (" .. tostring(reason) .. ").")
			return
		end
	end
	for _, hid in ipairs(trade.offerB) do
		local okRecv, reason = TradingWalCoordinator.canRecipientReceiveItem(sesA.profile, SpiritHerbRegistry.get(hid))
		if not okRecv then
			clearTrade(trade, "Trade rejected: you cannot receive " .. hid .. " (" .. tostring(reason) .. ").")
			return
		end
	end

	trade.swapping = true
	swapBusyByPlayer[pA] = true
	swapBusyByPlayer[pB] = true

	-- Detach from activeTradeByPlayer immediately so neither player can enter a second trade mid-save
	if activeTradeByPlayer[pA] == trade then activeTradeByPlayer[pA] = nil end
	if activeTradeByPlayer[pB] == trade then activeTradeByPlayer[pB] = nil end
	trade.countdownToken += 1
	trade.countdownEndsAt = nil
	trade.stage2LockStartedAt = nil

	local sharedTradeId = string.format("%d_%d_%d", trade.id, os.time(), math.random(1000, 9999))
	local valA = computeOfferValue(trade.offerA)
	local valB = computeOfferValue(trade.offerB)
	local auditTime = os.time()

	-- Coordinator WAL Phase 1: PREPARED + Escrow staging (UseCache = false on recovery reads)
	TradingWalCoordinator.writeWal(sharedTradeId, "PREPARED", pA.UserId, pB.UserId, trade.offerA, trade.offerB, trade.offerStateVersion, nil)
	TradingWalCoordinator.stageEscrow(sharedTradeId, pA.UserId, trade.offerA, false)
	TradingWalCoordinator.stageEscrow(sharedTradeId, pB.UserId, trade.offerB, false)

	recordTradeAudit({
		tradeId = sharedTradeId,
		timestamp = auditTime,
		userA = pA.UserId,
		userB = pB.UserId,
		offerA = table.clone(trade.offerA),
		offerB = table.clone(trade.offerB),
		valueA = valA,
		valueB = valB,
		phase = "prepare",
	})

	-- Atomic synchronous swap under per-player lock with compensating rollback on DataStore failure
	local bagA: { [string]: number? } = sesA.profile.herbStorageBag or {}
	local bagB: { [string]: number? } = sesB.profile.herbStorageBag or {}
	sesA.profile.herbStorageBag = bagA
	sesB.profile.herbStorageBag = bagB

	local prevBagA: { [string]: number } = table.clone(bagA :: any)
	local prevBagB: { [string]: number } = table.clone(bagB :: any)
	local prevTradeIdA = sesA.profile.lastTradeId
	local prevTradeIdB = sesB.profile.lastTradeId

	for _, hid in ipairs(trade.offerA) do
		local c = bagA[hid] or 0
		if c > 1 then
			bagA[hid] = c - 1
		else
			bagA[hid] = nil
		end
	end
	for _, hid in ipairs(trade.offerB) do
		local c = bagB[hid] or 0
		if c > 1 then
			bagB[hid] = c - 1
		else
			bagB[hid] = nil
		end
	end
	for _, hid in ipairs(trade.offerB) do
		bagA[hid] = (bagA[hid] or 0) + 1
	end
	for _, hid in ipairs(trade.offerA) do
		bagB[hid] = (bagB[hid] or 0) + 1
	end

	sesA.profile.lastTradeId = sharedTradeId
	sesB.profile.lastTradeId = sharedTradeId
	sesA.dirty = true
	sesB.dirty = true

	local function trySaveTrader(plr: Player): (boolean, string?)
		if typeof(playerDataServiceRef.savePlayer) ~= "function" then return true, nil end
		local callOk, saveOk, saveErr = pcall(playerDataServiceRef.savePlayer, plr, false)
		if not callOk then return false, tostring(saveOk) end
		if saveOk == false then return false, tostring(saveErr or "save_failed") end
		return true, nil
	end

	-- Immediate persisted save on both traders with restore-before-resave conservation
	local saveOkA, saveErrA = trySaveTrader(pA)
	if not saveOkA then
		TradingWalCoordinator.restoreBeforeResave(sesA, sesB, prevBagA, prevBagB, prevTradeIdA, prevTradeIdB)
		TradingWalCoordinator.writeWal(sharedTradeId, "ABORTED", pA.UserId, pB.UserId, trade.offerA, trade.offerB, trade.offerStateVersion, "trader_a_save_failed")
		TradingWalCoordinator.releaseEscrow(sharedTradeId, pA.UserId)
		TradingWalCoordinator.releaseEscrow(sharedTradeId, pB.UserId)
		warn("[TradingService] Trade rollback (Trader A save failed):", sharedTradeId, saveErrA)
		recordTradeAudit({
			tradeId = sharedTradeId,
			timestamp = os.time(),
			userA = pA.UserId,
			userB = pB.UserId,
			offerA = table.clone(trade.offerA),
			offerB = table.clone(trade.offerB),
			valueA = valA,
			valueB = valB,
			phase = "rollback",
		})
		swapBusyByPlayer[pA] = nil
		swapBusyByPlayer[pB] = nil
		if pA.Parent then playerDataServiceRef.syncClient(pA) end
		if pB.Parent then playerDataServiceRef.syncClient(pB) end
		clearTrade(trade, "Trade rolled back: DataStore save failed; all items restored.")
		return
	end

	local saveOkB, saveErrB = trySaveTrader(pB)
	if not saveOkB then
		-- Restore both profiles BEFORE compensating re-save on Trader A to eliminate DataStore duplication
		TradingWalCoordinator.restoreBeforeResave(sesA, sesB, prevBagA, prevBagB, prevTradeIdA, prevTradeIdB)
		local rbOkA, rbErrA = trySaveTrader(pA)
		if not rbOkA then warn("[TradingService] Critical: Trader A rollback re-save failed:", sharedTradeId, rbErrA) end
		TradingWalCoordinator.writeWal(sharedTradeId, "ABORTED", pA.UserId, pB.UserId, trade.offerA, trade.offerB, trade.offerStateVersion, "trader_b_save_failed")
		TradingWalCoordinator.releaseEscrow(sharedTradeId, pA.UserId)
		TradingWalCoordinator.releaseEscrow(sharedTradeId, pB.UserId)
		warn("[TradingService] Trade rollback (Trader B save failed):", sharedTradeId, saveErrB)
		recordTradeAudit({
			tradeId = sharedTradeId,
			timestamp = os.time(),
			userA = pA.UserId,
			userB = pB.UserId,
			offerA = table.clone(trade.offerA),
			offerB = table.clone(trade.offerB),
			valueA = valA,
			valueB = valB,
			phase = "rollback",
		})
		swapBusyByPlayer[pA] = nil
		swapBusyByPlayer[pB] = nil
		if pA.Parent then playerDataServiceRef.syncClient(pA) end
		if pB.Parent then playerDataServiceRef.syncClient(pB) end
		clearTrade(trade, "Trade rolled back: partner DataStore save failed; all items restored.")
		return
	end

	-- Coordinator WAL Phase 2: COMMITTED & escrow release
	TradingWalCoordinator.writeWal(sharedTradeId, "COMMITTED", pA.UserId, pB.UserId, trade.offerA, trade.offerB, trade.offerStateVersion, nil)
	TradingWalCoordinator.releaseEscrow(sharedTradeId, pA.UserId)
	TradingWalCoordinator.releaseEscrow(sharedTradeId, pB.UserId)

	-- Unlock Title #069 ("Honest Merchant") only after both saves commit
	TitleService.unlock(pA, sesA.profile :: any, "t069")
	TitleService.unlock(pB, sesB.profile :: any, "t069")

	recordTradeAudit({
		tradeId = sharedTradeId,
		timestamp = os.time(),
		userA = pA.UserId,
		userB = pB.UserId,
		offerA = table.clone(trade.offerA),
		offerB = table.clone(trade.offerB),
		valueA = valA,
		valueB = valB,
		phase = "commit",
	})

	swapBusyByPlayer[pA] = nil
	swapBusyByPlayer[pB] = nil

	if pA.Parent then playerDataServiceRef.syncClient(pA) end
	if pB.Parent then playerDataServiceRef.syncClient(pB) end

	clearTrade(trade, "Safe-Zone Trade completed! (" .. sharedTradeId .. ")")
end

local function maybeStartCountdown(trade: TradeSession)
	if trade.swapping then return end
	if not (trade.readyA and trade.readyB) then
		trade.countdownEndsAt = nil
		trade.stage2LockStartedAt = nil
		trade.countdownToken += 1
		return
	end
	if not hasNonEmptyOffer(trade.offerA, trade.offerB) then
		resetReady(trade)
		notify(trade.pA, "Cannot confirm an empty (0, 0) trade.", Color3.fromRGB(217, 102, 102))
		notify(trade.pB, "Cannot confirm an empty (0, 0) trade.", Color3.fromRGB(217, 102, 102))
		return
	end
	if not isParityValid(trade.offerA, trade.offerB) then
		resetReady(trade)
		notify(trade.pA, "Value difference exceeds 40% parity cap!", Color3.fromRGB(217, 102, 102))
		notify(trade.pB, "Value difference exceeds 40% parity cap!", Color3.fromRGB(217, 102, 102))
		return
	end

	trade.countdownToken += 1
	local myToken = trade.countdownToken
	local now = os.clock()
	trade.stage2LockStartedAt = now
	trade.countdownEndsAt = now + COUNTDOWN_SECONDS

	task.spawn(function()
		for _ = 1, COUNTDOWN_SECONDS do
			task.wait(1)
			if trade.swapping or trade.countdownToken ~= myToken or activeTradeByPlayer[trade.pA] ~= trade then return end
			syncTrade(trade)
		end
		if not trade.swapping and trade.countdownToken == myToken and activeTradeByPlayer[trade.pA] == trade then executeAtomicSwap(trade) end
	end)
end

local function resolveInvitePartner(player: Player, tablePos: Vector3, explicitTargetUid: number?): Player?
	if explicitTargetUid then
		local explicit = Players:GetPlayerByUserId(explicitTargetUid)
		if explicit and explicit ~= player and explicit.Parent == Players then return explicit end
		return nil
	end
	-- When Start/Invite omits targetUserId, pick nearest eligible player at the same table to send an INVITE (never force-open!)
	local myHrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not myHrp then return nil end
	local bestD = MAX_TABLE_DISTANCE
	local bestP: Player? = nil
	for _, other in ipairs(Players:GetPlayers()) do
		if other ~= player and other.Parent == Players and not activeTradeByPlayer[other] and not swapBusyByPlayer[other] then
			local oHrp = other.Character and other.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if oHrp and (oHrp.Position - tablePos).Magnitude <= MAX_TABLE_DISTANCE then
				local d = (oHrp.Position - myHrp.Position).Magnitude
				if d <= bestD then
					bestD = d
					bestP = other
				end
			end
		end
	end
	return bestP
end

local function sendTradeInvite(player: Player, explicitTargetUid: number?)
	if activeTradeByPlayer[player] then
		syncTradeSide(activeTradeByPlayer[player], player)
		return
	end
	local okSelf, _, errSelf = isSessionTradeable(player)
	if not okSelf then
		notify(player, tostring(errSelf or "Trading is currently unavailable."), Color3.fromRGB(217, 112, 112))
		return
	end
	local near, tablePos = isNearTable(player, nil)
	if not near or not tablePos then
		notify(player, "Stand within 25 studs of a Safe-Zone Trading Table (#0, #6, or #21).", Color3.fromRGB(217, 168, 92))
		return
	end

	local partner = resolveInvitePartner(player, tablePos, explicitTargetUid)
	if not partner or partner == player then
		notify(player, "No available trading partner at this Trading Table.", Color3.fromRGB(217, 206, 98))
		return
	end
	if activeTradeByPlayer[partner] or swapBusyByPlayer[partner] then
		notify(player, partner.Name .. " is already in a trade.", Color3.fromRGB(217, 206, 98))
		return
	end
	if not isNearTable(partner, tablePos) then
		notify(player, partner.Name .. " is too far from the Trading Table (>25 studs).", Color3.fromRGB(217, 168, 92))
		return
	end
	local okPartner, _, errPartner = isSessionTradeable(partner)
	if not okPartner then
		notify(player, tostring(errPartner or "Partner cannot trade right now."), Color3.fromRGB(217, 112, 112))
		return
	end

	local bucket = pendingInvitesByTarget[partner.UserId]
	if not bucket then
		bucket = {}
		pendingInvitesByTarget[partner.UserId] = bucket
	end
	local targetUid = partner.UserId
	local fromUid = player.UserId
	bucket[fromUid] = {
		fromUserId = fromUid,
		toUserId = targetUid,
		expiresAt = os.clock() + INVITE_EXPIRY_SEC,
		tablePos = tablePos,
	}

	notify(player, "Trade invite sent to " .. partner.Name .. " (expires in 15s).", Color3.fromRGB(98, 217, 152))
	notify(partner, player.Name .. " invited you to trade at the Safe-Zone Table! Open Trade to Accept or Decline (15s).", Color3.fromRGB(102, 217, 217))
	syncIdleInvites(partner)

	task.delay(INVITE_EXPIRY_SEC + 0.1, function()
		pruneExpiredInvites(targetUid)
		local t = Players:GetPlayerByUserId(targetUid)
		if t then syncIdleInvites(t) end
	end)
end

local function handleAcceptInvite(player: Player, fromUserIdArg: number?)
	if activeTradeByPlayer[player] then
		syncTradeSide(activeTradeByPlayer[player], player)
		return
	end
	pruneExpiredInvites(player.UserId)
	local bucket = pendingInvitesByTarget[player.UserId]
	if not bucket then
		notify(player, "No pending trade invite found (or invite expired).", Color3.fromRGB(217, 148, 92))
		syncIdleInvites(player)
		return
	end

	local inv: PendingTradeInvite? = nil
	if fromUserIdArg then
		inv = bucket[fromUserIdArg]
	else
		-- Allow unambiguous AcceptInvite without specifying sender when only one invite exists
		local count = 0
		for _, candidate in pairs(bucket) do
			count += 1
			inv = candidate
		end
		if count ~= 1 then inv = nil end
	end
	if not inv then
		notify(player, "Trade invite expired or not found.", Color3.fromRGB(217, 148, 92))
		syncIdleInvites(player)
		return
	end

	bucket[inv.fromUserId] = nil
	if next(bucket) == nil then pendingInvitesByTarget[player.UserId] = nil end

	local inviter = Players:GetPlayerByUserId(inv.fromUserId)
	if not inviter or inviter.Parent ~= Players then
		notify(player, "Inviter left the server.", Color3.fromRGB(217, 112, 112))
		syncIdleInvites(player)
		return
	end
	if activeTradeByPlayer[inviter] then
		notify(player, inviter.Name .. " is already in another trade.", Color3.fromRGB(217, 206, 98))
		syncIdleInvites(player)
		return
	end

	local okSelf, _, errSelf = isSessionTradeable(player)
	local okInviter, _, errInviter = isSessionTradeable(inviter)
	if not okSelf or not okInviter then
		notify(player, tostring(errSelf or errInviter or "Trading is unavailable."), Color3.fromRGB(217, 112, 112))
		syncIdleInvites(player)
		return
	end

	if not isNearTable(player, inv.tablePos) or not isNearTable(inviter, inv.tablePos) then
		notify(player, "Both players must stay within 25 studs of the Trading Table.", Color3.fromRGB(217, 168, 92))
		syncIdleInvites(player)
		return
	end

	local trade: TradeSession = {
		id = nextTradeId,
		pA = inviter,
		pB = player,
		offerA = {},
		offerB = {},
		offerStateVersion = 1,
		stage2LockStartedAt = nil,
		readyA = false,
		readyB = false,
		countdownEndsAt = nil,
		countdownToken = 0,
		tablePos = inv.tablePos,
		swapping = false,
	}
	nextTradeId += 1
	activeTradeByPlayer[inviter] = trade
	activeTradeByPlayer[player] = trade
	syncTrade(trade)
end

local function handleDeclineInvite(player: Player, fromUserIdArg: number?)
	pruneExpiredInvites(player.UserId)
	local bucket = pendingInvitesByTarget[player.UserId]
	if not bucket then
		syncIdleInvites(player)
		return
	end
	if fromUserIdArg then
		if bucket[fromUserIdArg] then
			bucket[fromUserIdArg] = nil
			local inviter = Players:GetPlayerByUserId(fromUserIdArg)
			if inviter then notify(inviter, player.Name .. " declined your trade invite.", Color3.fromRGB(217, 168, 98)) end
		end
	else
		for fromId, _ in pairs(bucket) do
			local inviter = Players:GetPlayerByUserId(fromId)
			if inviter then notify(inviter, player.Name .. " declined your trade invite.", Color3.fromRGB(217, 168, 98)) end
		end
		table.clear(bucket)
	end
	if next(bucket) == nil then pendingInvitesByTarget[player.UserId] = nil end
	syncIdleInvites(player)
end

local function handleTradeAction(player: Player, payload: any)
	if not RemoteSanitizer.checkRateLimit("TradeAction", player.UserId, 10, 2.0) then return end
	if not RemoteSanitizer.assertSafeTable(payload, 3, 24) then return end
	local action = RemoteSanitizer.cleanString(payload.action, 24)
	if not action then return end

	if action == "Open" then
		local existing = activeTradeByPlayer[player]
		if existing then
			syncTradeSide(existing, player)
		else
			syncIdleInvites(player)
		end
		return
	elseif action == "Invite" or action == "Start" then
		local targetUid = RemoteSanitizer.intRange(payload.targetUserId or payload.partnerUserId, 1, 9007199254740991)
		sendTradeInvite(player, targetUid)
		return
	elseif action == "AcceptInvite" then
		local fromUid = RemoteSanitizer.intRange(payload.fromUserId or payload.inviterUserId or payload.targetUserId or payload.partnerUserId, 1, 9007199254740991)
		handleAcceptInvite(player, fromUid)
		return
	elseif action == "DeclineInvite" then
		local fromUid = RemoteSanitizer.intRange(payload.fromUserId or payload.inviterUserId or payload.targetUserId or payload.partnerUserId, 1, 9007199254740991)
		handleDeclineInvite(player, fromUid)
		return
	end

	local trade = activeTradeByPlayer[player]
	if not trade or trade.swapping then return end

	if action == "Cancel" then
		clearTrade(trade, "Trade cancelled by " .. player.Name .. ".")
		return
	end

	if not isNearTable(trade.pA, trade.tablePos) or not isNearTable(trade.pB, trade.tablePos) then
		clearTrade(trade, "Trade cancelled: moved too far from Trading Table.")
		return
	end

	local okA, _, errA = isSessionTradeable(trade.pA)
	local okB, _, errB = isSessionTradeable(trade.pB)
	if not okA or not okB then
		clearTrade(trade, "Trade cancelled: " .. tostring(errA or errB or "session unavailable."))
		return
	end

	local isA = (player == trade.pA)

	if action == "SetOffer" then
		local rawOffer = payload.items
		if typeof(rawOffer) ~= "table" then return end
		local sanitized: TradeOffer = {}
		for _, item in ipairs(rawOffer) do
			if #sanitized >= MAX_ITEMS_PER_SIDE then break end
			local cleanId = RemoteSanitizer.cleanString(item, 48)
			local herbDef = if cleanId then SpiritHerbRegistry.get(cleanId) else nil
			if cleanId and herbDef and not TradingWalCoordinator.isBoundUntradeable(herbDef) then table.insert(sanitized, cleanId) end
		end
		if not validateOfferOwnership(player, sanitized) then
			notify(player, "You do not own all offered items in your Herb Storage Bag.", Color3.fromRGB(217, 108, 108))
			return
		end
		if isA then
			trade.offerA = sanitized
		else
			trade.offerB = sanitized
		end
		resetReady(trade) -- Reset 3s countdown on ANY edit!
		syncTrade(trade)
	elseif action == "ToggleReady" then
		if not isParityValid(trade.offerA, trade.offerB) then
			resetReady(trade)
			notify(player, "Add at least 1 valued item within the 40% parity cap before readying.", Color3.fromRGB(217, 108, 108))
			syncTrade(trade)
			return
		end
		if isA then
			trade.readyA = not trade.readyA
		else
			trade.readyB = not trade.readyB
		end
		if trade.readyA and trade.readyB then
			maybeStartCountdown(trade)
		else
			trade.countdownEndsAt = nil
			trade.countdownToken += 1
		end
		syncTrade(trade)
	elseif action == "Confirm" then
		if not isParityValid(trade.offerA, trade.offerB) then
			resetReady(trade)
			notify(player, "Add at least 1 valued item within the 40% parity cap before confirming.", Color3.fromRGB(217, 108, 108))
			syncTrade(trade)
			return
		end
		if isA then
			trade.readyA = true
		else
			trade.readyB = true
		end
		maybeStartCountdown(trade)
		syncTrade(trade)
	end
end

function TradingService.init(pds: any)
	if initialized then return end
	initialized = true
	playerDataServiceRef = pds
	TradingWalCoordinator.init()
	local okStore, store = pcall(function() return DataStoreService:GetDataStore(TRADE_AUDIT_STORE_NAME) end)
	if okStore then auditStore = store end

	Remotes.getEvent("TradeAction").OnServerEvent:Connect(handleTradeAction)
	Players.PlayerRemoving:Connect(function(p)
		local uid = p.UserId
		pendingInvitesByTarget[uid] = nil
		for targetUid, bucket in pairs(pendingInvitesByTarget) do
			if bucket[uid] then
				bucket[uid] = nil
				if next(bucket) == nil then pendingInvitesByTarget[targetUid] = nil end
				local target = Players:GetPlayerByUserId(targetUid)
				if target then syncIdleInvites(target) end
			end
		end
		swapBusyByPlayer[p] = nil
		RemoteSanitizer.clearPlayer(uid)
		local trade = activeTradeByPlayer[p]
		if trade then clearTrade(trade, "Trade cancelled: " .. p.Name .. " left the server.") end
	end)
end

function TradingService.getRecentTradeAudits(): { TradeAuditEntry }
	local out: { TradeAuditEntry } = {}
	for _, entry in ipairs(auditRingBuffer) do
		table.insert(out, {
			tradeId = entry.tradeId,
			timestamp = entry.timestamp,
			userA = entry.userA,
			userB = entry.userB,
			offerA = table.clone(entry.offerA),
			offerB = table.clone(entry.offerB),
			valueA = entry.valueA,
			valueB = entry.valueB,
			phase = entry.phase,
		})
	end
	return out
end

function TradingService.cancelActiveTradeFor(player: Player, reason: string?): boolean
	local uid = player.UserId
	pendingInvitesByTarget[uid] = nil
	for targetUid, bucket in pairs(pendingInvitesByTarget) do
		if bucket[uid] then
			bucket[uid] = nil
			if next(bucket) == nil then pendingInvitesByTarget[targetUid] = nil end
			local target = Players:GetPlayerByUserId(targetUid)
			if target then syncIdleInvites(target) end
		end
	end
	local trade = activeTradeByPlayer[player]
	if trade then
		clearTrade(trade, reason or ("Trade cancelled: " .. player.Name .. " was removed from the server."))
		return true
	end
	return false
end

return TradingService
