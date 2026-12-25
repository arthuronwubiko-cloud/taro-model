--!strict
-- Safe-Zone Trading Table Server Service
--   * Distance check <= 25 studs from a Safe-Zone Trading Table (#0, #6, or unvaulted #21)
--   * Max 4 items per side (physical fruitStorageBag items)
--   * <= 40% value-parity cap: math.abs(valA - valB) / math.max(1, valA, valB) <= 0.40
--   * 3s Ready -> Confirm countdown (resets immediately on any offer edit)
--   * Atomic swap & unlocks Title #069 (t069 "Honest Merchant")

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))
local Fruits = Shared:WaitForChild("Fruits")
local DevilFruitRegistry = require(Fruits:WaitForChild("DevilFruitRegistry"))
local TitleService = require(script.Parent:WaitForChild("TitleService"))

type TradeOffer = { string }

type TradeSession = {
	id: number,
	pA: Player,
	pB: Player,
	offerA: TradeOffer,
	offerB: TradeOffer,
	readyA: boolean,
	readyB: boolean,
	countdownEndsAt: number?,
	countdownToken: number,
	tablePos: Vector3,
}

local MAX_TABLE_DISTANCE = 25
local MAX_ITEMS_PER_SIDE = 4
local MAX_PARITY_DIFF = 0.40
local COUNTDOWN_SECONDS = 3.0

local TradingService = {}

local activeTradeByPlayer: { [Player]: TradeSession } = {}
local nextTradeId = 1
local initialized = false
local playerDataServiceRef: any = nil

local function getItemValue(fruitId: string): number
	local f = DevilFruitRegistry.get(fruitId)
	if not f then return 0 end
	return math.max(0, tonumber(f.veritPrice) or 0)
end

local function computeOfferValue(offer: TradeOffer): number
	local total = 0
	for _, fid in ipairs(offer) do
		total += getItemValue(fid)
	end
	return total
end

local function computeParityRatio(valA: number, valB: number): number
	if valA == 0 and valB == 0 then
		return 0
	end
	return math.abs(valA - valB) / math.max(1, valA, valB)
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
	if tablePos then
		return (hrp.Position - tablePos).Magnitude <= MAX_TABLE_DISTANCE, tablePos
	end
	local nearest, dist = findNearestTradingTable(hrp.Position)
	if nearest and dist <= MAX_TABLE_DISTANCE then
		return true, nearest
	end
	return false, nearest
end

local function validateOfferOwnership(player: Player, offer: TradeOffer): boolean
	local session = playerDataServiceRef and playerDataServiceRef.getSession(player)
	if not session then return false end
	if #offer > MAX_ITEMS_PER_SIDE then return false end

	local needed: { [string]: number } = {}
	for _, fid in ipairs(offer) do
		if not DevilFruitRegistry.get(fid) then
			return false
		end
		needed[fid] = (needed[fid] or 0) + 1
	end
	for fid, qty in pairs(needed) do
		if (session.profile.fruitStorageBag[fid] or 0) < qty then
			return false
		end
	end
	return true
end

local function notify(player: Player, text: string, color: Color3?)
	Remotes.getEvent("ToastMessage"):FireClient(player, {
		text = text,
		color = color or Color3.fromRGB(102, 232, 168),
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
	local countdownLeft = 0
	if trade.countdownEndsAt then
		countdownLeft = math.max(0, math.ceil(trade.countdownEndsAt - os.clock()))
	end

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
		parityOk = parity <= MAX_PARITY_DIFF,
		myReady = if isA then trade.readyA else trade.readyB,
		theirReady = if isA then trade.readyB else trade.readyA,
		countdown = countdownLeft,
	})
end

local function syncTrade(trade: TradeSession)
	if trade.pA and trade.pA.Parent then syncTradeSide(trade, trade.pA) end
	if trade.pB and trade.pB.Parent then syncTradeSide(trade, trade.pB) end
end

local function clearTrade(trade: TradeSession, reason: string?)
	if activeTradeByPlayer[trade.pA] == trade then
		activeTradeByPlayer[trade.pA] = nil
	end
	if activeTradeByPlayer[trade.pB] == trade then
		activeTradeByPlayer[trade.pB] = nil
	end
	trade.countdownToken += 1
	trade.countdownEndsAt = nil

	for _, p in ipairs({ trade.pA, trade.pB }) do
		if p and p.Parent then
			Remotes.getEvent("TradeSync"):FireClient(p, { active = false })
			if reason then
				notify(p, reason, Color3.fromRGB(245, 186, 98))
			end
		end
	end
end

local function resetReady(trade: TradeSession)
	trade.readyA = false
	trade.readyB = false
	trade.countdownEndsAt = nil
	trade.countdownToken += 1
end

local function executeAtomicSwap(trade: TradeSession)
	local pA, pB = trade.pA, trade.pB
	if not pA.Parent or not pB.Parent then
		clearTrade(trade, "Trade cancelled: partner left.")
		return
	end
	if not isNearTable(pA, trade.tablePos) or not isNearTable(pB, trade.tablePos) then
		clearTrade(trade, "Trade cancelled: moved too far from Trading Table (>25 studs).")
		return
	end

	local valA = computeOfferValue(trade.offerA)
	local valB = computeOfferValue(trade.offerB)
	if computeParityRatio(valA, valB) > MAX_PARITY_DIFF then
		resetReady(trade)
		syncTrade(trade)
		notify(pA, "Trade rejected: value difference exceeds 40% cap.", Color3.fromRGB(255, 102, 102))
		notify(pB, "Trade rejected: value difference exceeds 40% cap.", Color3.fromRGB(255, 102, 102))
		return
	end
	if not validateOfferOwnership(pA, trade.offerA) or not validateOfferOwnership(pB, trade.offerB) then
		clearTrade(trade, "Trade cancelled: offered items changed.")
		return
	end

	local sesA = playerDataServiceRef.getSession(pA)
	local sesB = playerDataServiceRef.getSession(pB)
	if not sesA or not sesB then
		clearTrade(trade, "Trade cancelled: session unavailable.")
		return
	end

	-- Atomic synchronous swap
	for _, fid in ipairs(trade.offerA) do
		local c = sesA.profile.fruitStorageBag[fid] or 0
		sesA.profile.fruitStorageBag[fid] = if c > 1 then c - 1 else nil
	end
	for _, fid in ipairs(trade.offerB) do
		local c = sesB.profile.fruitStorageBag[fid] or 0
		sesB.profile.fruitStorageBag[fid] = if c > 1 then c - 1 else nil
	end
	for _, fid in ipairs(trade.offerB) do
		sesA.profile.fruitStorageBag[fid] = (sesA.profile.fruitStorageBag[fid] or 0) + 1
	end
	for _, fid in ipairs(trade.offerA) do
		sesB.profile.fruitStorageBag[fid] = (sesB.profile.fruitStorageBag[fid] or 0) + 1
	end

	sesA.dirty = true
	sesB.dirty = true

	-- Unlock Title #069 ("Honest Merchant")
	TitleService.unlock(pA, sesA.profile :: any, "t069")
	TitleService.unlock(pB, sesB.profile :: any, "t069")

	playerDataServiceRef.syncClient(pA)
	playerDataServiceRef.syncClient(pB)

	clearTrade(trade, "Safe-Zone Trade completed!")
end

local function maybeStartCountdown(trade: TradeSession)
	if not (trade.readyA and trade.readyB) then
		trade.countdownEndsAt = nil
		trade.countdownToken += 1
		return
	end
	local valA = computeOfferValue(trade.offerA)
	local valB = computeOfferValue(trade.offerB)
	if computeParityRatio(valA, valB) > MAX_PARITY_DIFF then
		resetReady(trade)
		notify(trade.pA, "Value difference exceeds 40% parity cap!", Color3.fromRGB(255, 102, 102))
		notify(trade.pB, "Value difference exceeds 40% parity cap!", Color3.fromRGB(255, 102, 102))
		return
	end

	trade.countdownToken += 1
	local myToken = trade.countdownToken
	trade.countdownEndsAt = os.clock() + COUNTDOWN_SECONDS

	task.spawn(function()
		for _ = 1, COUNTDOWN_SECONDS do
			task.wait(1)
			if trade.countdownToken ~= myToken or activeTradeByPlayer[trade.pA] ~= trade then
				return
			end
			syncTrade(trade)
		end
		if trade.countdownToken == myToken and activeTradeByPlayer[trade.pA] == trade then
			executeAtomicSwap(trade)
		end
	end)
end

local function handleTradeAction(player: Player, payload: any)
	if typeof(payload) ~= "table" then return end
	local action = tostring(payload.action or "")

	if action == "Start" then
		if activeTradeByPlayer[player] then
			syncTradeSide(activeTradeByPlayer[player], player)
			return
		end
		local near, tablePos = isNearTable(player, nil)
		if not near or not tablePos then
			notify(player, "Stand within 25 studs of a Safe-Zone Trading Table (#0, #6, or #21).", Color3.fromRGB(255, 168, 92))
			return
		end
		local targetUid = tonumber(payload.partnerUserId)
		local partner: Player? = if targetUid then Players:GetPlayerByUserId(targetUid) else nil
		if not partner then
			-- Auto-match nearest eligible player standing at the same Trading Table
			local myHrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if myHrp then
				local bestD = MAX_TABLE_DISTANCE
				for _, other in ipairs(Players:GetPlayers()) do
					if other ~= player and not activeTradeByPlayer[other] then
						local oHrp = other.Character and other.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
						if oHrp and (oHrp.Position - tablePos).Magnitude <= MAX_TABLE_DISTANCE then
							local d = (oHrp.Position - myHrp.Position).Magnitude
							if d <= bestD then
								bestD = d
								partner = other
							end
						end
					end
				end
			end
		end
		if not partner or partner == player or activeTradeByPlayer[partner] then
			notify(player, "No available trading partner at this Trading Table.", Color3.fromRGB(245, 206, 98))
			return
		end
		if not isNearTable(partner, tablePos) then
			notify(player, partner.Name .. " is too far from the Trading Table (>25 studs).", Color3.fromRGB(255, 168, 92))
			return
		end

		local trade: TradeSession = {
			id = nextTradeId,
			pA = player,
			pB = partner,
			offerA = {},
			offerB = {},
			readyA = false,
			readyB = false,
			countdownEndsAt = nil,
			countdownToken = 0,
			tablePos = tablePos,
		}
		nextTradeId += 1
		activeTradeByPlayer[player] = trade
		activeTradeByPlayer[partner] = trade
		syncTrade(trade)
		return
	end

	local trade = activeTradeByPlayer[player]
	if not trade then return end

	if action == "Cancel" then
		clearTrade(trade, "Trade cancelled by " .. player.Name .. ".")
		return
	end

	if not isNearTable(trade.pA, trade.tablePos) or not isNearTable(trade.pB, trade.tablePos) then
		clearTrade(trade, "Trade cancelled: moved too far from Trading Table.")
		return
	end

	local isA = (player == trade.pA)

	if action == "SetOffer" then
		local rawOffer = payload.items
		if typeof(rawOffer) ~= "table" then return end
		local sanitized: TradeOffer = {}
		for _, item in ipairs(rawOffer) do
			if #sanitized >= MAX_ITEMS_PER_SIDE then break end
			if typeof(item) == "string" and DevilFruitRegistry.get(item) then
				table.insert(sanitized, item)
			end
		end
		if not validateOfferOwnership(player, sanitized) then
			notify(player, "You do not own all offered items in your Fruit Storage Bag.", Color3.fromRGB(255, 112, 112))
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

	Remotes.getEvent("TradeAction").OnServerEvent:Connect(handleTradeAction)
	Players.PlayerRemoving:Connect(function(p)
		local trade = activeTradeByPlayer[p]
		if trade then
			clearTrade(trade, "Trade cancelled: " .. p.Name .. " left the server.")
		end
	end)
end

return TradingService
