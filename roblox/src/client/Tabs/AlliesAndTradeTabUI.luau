--!strict
-- Mutual Allies Modal (+6% Self / +3%xN Radiated Duo Resonance) & Safe-Zone Trading Table Modal (<= 40% Parity)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Herbs = Shared:WaitForChild("Herbs")
local SpiritHerbRegistry = require(Herbs:WaitForChild("SpiritHerbRegistry"))
local Remotes = require(Shared:WaitForChild("Remotes"))

local AlliesAndTradeTabUI = {}

local function makePersonRow(ctx: any, parent: Instance, text: string, strokeCol: Color3, padRight: number): Frame
	local row = ctx.addRowCard(parent, 56, strokeCol)
	local lbl = Instance.new("TextLabel")
	lbl.Position = UDim2.fromOffset(10, 0)
	lbl.Size = UDim2.new(1, -padRight, 1, 0)
	lbl.BackgroundTransparency = 1
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.TextWrapped = true
	lbl.TextTruncate = Enum.TextTruncate.AtEnd
	lbl.TextSize = 12
	lbl.TextStrokeTransparency = 1
	lbl.Text = text
	lbl.Parent = row
	ctx.tag(lbl, "TarosBody")
	return row
end

local function makeRowActionBtn(ctx: any, parent: Instance, text: string, offsetX: number, width: number, className: string, onClick: () -> ()): TextButton
	local b = Instance.new("TextButton")
	b.Position = UDim2.new(1, offsetX, 0.5, -22)
	b.Size = UDim2.fromOffset(width, 44)
	b.TextSize = 11
	b.TextStrokeTransparency = 1
	b.Text = text
	b.Parent = parent
	ctx.styleCorner(b, 5)
	ctx.styleStroke(b, Color3.fromRGB(24, 30, 40), 1.0)
	ctx.tag(b, className)
	b.MouseButton1Click:Connect(onClick)
	return b
end

function AlliesAndTradeTabUI.renderAllies(ctx: any)
	local refs = ctx.getModalRefs()
	local modalContent = refs.modalContent
	local modalTitle = refs.modalTitle
	local modalSub = refs.modalSub

	ctx.clearChildren(modalContent)
	local latestState = ctx.getLatestState()
	local latestAllySync = ctx.getLatestAllySync() or { allies = {}, pendingInvites = {} }
	local duoActive = latestState and latestState.selfDuoResonance == true
	local selfB = (latestState and tonumber(latestState.duoSelfBonus)) or 0
	local radStacks = (latestState and tonumber(latestState.duoRadiatedStacks)) or 0
	local radB = (latestState and tonumber(latestState.duoRadiatedBonus)) or 0
	local totalB = (latestState and tonumber(latestState.duoTotalBonus)) or 0

	modalTitle.Text = "MUTUAL ALLIES & INVITES"
	modalSub.Text = if duoActive
		then string.format("ALLY DUO ACTIVE: +%d%% TOTAL (+%d%% Self + +%d%%×%d Radiated · <=180 studs · Mutual Allies only)", math.floor(totalB * 100 + 0.5), math.floor(selfB * 100 + 0.5), 3, radStacks)
		else "Mutual Allies only (<=180 studs): +6% Self when paired + +3%×N diminished aura from active paired Allies (zero enemy/stranger buff)."

	local sc = ctx.makeScroller(modalContent)
	local allySet: { [number]: boolean } = {}
	local allies: { { [string]: any } } = latestAllySync.allies or {}
	local pending: { { [string]: any } } = latestAllySync.pendingInvites or {}

	if #pending > 0 then
		ctx.addHeader(sc, "PENDING ALLY INVITES", Color3.fromRGB(102, 206, 216), 24)
		for _, inv in ipairs(pending) do
			local row = makePersonRow(ctx, sc, string.format("%s (%ds left)", tostring(inv.name), tonumber(inv.expiresIn) or 0), Color3.fromRGB(102, 206, 216), 184)
			makeRowActionBtn(ctx, row, "ACCEPT", -172, 80, "TarosButtonPrimary", function() Remotes.getEvent("AllyAction"):FireServer({ action = "Accept", targetUserId = inv.userId }) end)
			makeRowActionBtn(ctx, row, "DECLINE", -84, 76, "TarosButtonDanger", function() Remotes.getEvent("AllyAction"):FireServer({ action = "Decline", targetUserId = inv.userId }) end)
		end
	end

	ctx.addHeader(sc, string.format("CURRENT MUTUAL ALLIES (%d) · Radiated: +%d%%", #allies, math.floor(radB * 100 + 0.5)), Color3.fromRGB(118, 214, 152), 24)
	if #allies == 0 then
		ctx.addLabel(sc, "No mutual allies yet. Invite a player below.", 34, "TarosCaption")
	else
		for _, a in ipairs(allies) do
			local uid = tonumber(a.userId)
			if uid then allySet[uid] = true end
			local distNum = tonumber(a.distance) or -1
			local inRange = (distNum >= 0 and distNum <= 180)
			local distTxt = if distNum >= 0 then string.format("%d studs", distNum) else "—"
			local tagTxt = if duoActive and inRange then string.format(" · [ALLY DUO +%d%%]", math.floor(totalB * 100 + 0.5)) elseif inRange then " · [<=180 studs]" else " · [>180 studs]"
			local sCol = if duoActive and inRange then Color3.fromRGB(82, 212, 148) elseif inRange then Color3.fromRGB(72, 178, 118) else Color3.fromRGB(68, 78, 96)
			local row = makePersonRow(ctx, sc, string.format("%s · %s%s", tostring(a.name), distTxt, tagTxt), sCol, 112)
			makeRowActionBtn(ctx, row, "UNALLY", -98, 90, "TarosButtonDanger", function() Remotes.getEvent("AllyAction"):FireServer({ action = "Unally", targetUserId = a.userId }) end)
		end
	end

	ctx.addHeader(sc, "PLAYERS IN SERVER", Color3.fromRGB(214, 186, 98), 24)
	local localP = Players.LocalPlayer
	local myHrp = localP.Character and localP.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local foundOther = false
	for _, other in ipairs(Players:GetPlayers()) do
		if other ~= localP and not allySet[other.UserId] then
			foundOther = true
			local oHrp = other.Character and other.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local distStr = if myHrp and oHrp then string.format("%d studs", math.floor((oHrp.Position - myHrp.Position).Magnitude + 0.5)) else "—"
			local row = makePersonRow(ctx, sc, string.format("%s · %s", other.Name, distStr), Color3.fromRGB(72, 82, 106), 112)
			makeRowActionBtn(ctx, row, "INVITE", -98, 90, "TarosButtonPrimary", function() Remotes.getEvent("AllyAction"):FireServer({ action = "Invite", targetUserId = other.UserId }) end)
		end
	end
	if not foundOther then ctx.addLabel(sc, "No other unallied players currently in this server.", 32, "TarosCaption") end
end

function AlliesAndTradeTabUI.renderTradingTable(ctx: any)
	local refs = ctx.getModalRefs()
	local modalContent = refs.modalContent
	local modalTitle = refs.modalTitle
	local modalSub = refs.modalSub
	local tradeInviteBanner = refs.tradeInviteBanner

	ctx.clearChildren(modalContent)
	local latestState = ctx.getLatestState()
	local p = latestState and latestState.profile
	local t = ctx.getLatestTradeSync() or { active = false }

	modalTitle.Text = "SAFE-ZONE TRADING TABLE (MAX 4 ITEMS · <= 40% PARITY)"
	if not t.active then
		modalSub.Text = "Stand within 25 studs of a Safe-Zone Trading Table (#0, #6, or unvaulted #21) and send/accept a Trade Invite."
		local sc = ctx.makeScroller(modalContent)

		local invites: { { userId: number, name: string, expiresIn: number } } = {}
		local listRaw = t.incomingInvites or t.pendingInvites
		if typeof(listRaw) == "table" then
			for _, invRaw in ipairs(listRaw) do
				if typeof(invRaw) == "table" then
					local inv = invRaw :: { [string]: any }
					local uid = tonumber(inv.fromUserId) or tonumber(inv.userId)
					if uid then table.insert(invites, {
						userId = uid,
						name = tostring(inv.fromName or inv.name or "Player"),
						expiresIn = tonumber(inv.expiresIn) or 15,
					}) end
				end
			end
		elseif typeof(t.incomingInvite) == "table" or typeof(t.pendingInvite) == "table" then
			local inv: { [string]: any } = t.incomingInvite or t.pendingInvite
			local uid = tonumber(inv.fromUserId) or tonumber(inv.userId)
			if uid then table.insert(invites, {
				userId = uid,
				name = tostring(inv.fromName or inv.name or "Player"),
				expiresIn = tonumber(inv.expiresIn) or 15,
			}) end
		end

		if #invites > 0 then
			ctx.addHeader(sc, "INCOMING TRADE INVITES", Color3.fromRGB(82, 206, 216), 22)
			for _, inv in ipairs(invites) do
				local row = makePersonRow(ctx, sc, string.format("%s invited you to trade (%ds)", inv.name, math.max(0, math.floor(inv.expiresIn))), Color3.fromRGB(82, 206, 216), 184)
				makeRowActionBtn(ctx, row, "ACCEPT", -172, 80, "TarosButtonPrimary", function()
					ctx.setMyTradeOffer({})
					if tradeInviteBanner then tradeInviteBanner.Visible = false end
					Remotes.getEvent("TradeAction"):FireServer({ action = "AcceptInvite", partnerUserId = inv.userId })
				end)
				makeRowActionBtn(ctx, row, "DECLINE", -84, 76, "TarosButtonDanger", function()
					if tradeInviteBanner then tradeInviteBanner.Visible = false end
					ctx.setLatestTradeSync({ active = false })
					Remotes.getEvent("TradeAction"):FireServer({ action = "DeclineInvite", partnerUserId = inv.userId })
					AlliesAndTradeTabUI.renderTradingTable(ctx)
				end)
			end
		end

		ctx.addButton(sc, "INVITE NEAREST PLAYER AT TRADING TABLE", 46, "TarosButtonPrimary", function()
			ctx.setMyTradeOffer({})
			Remotes.getEvent("TradeAction"):FireServer({ action = "Invite" })
		end, nil, Color3.fromRGB(118, 212, 162))

		ctx.addHeader(sc, "SEND TRADE INVITE", Color3.fromRGB(214, 174, 48), 22)
		local localP = Players.LocalPlayer
		local myHrp = localP.Character and localP.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local anyOther = false
		for _, other in ipairs(Players:GetPlayers()) do
			if other ~= localP then
				anyOther = true
				local oHrp = other.Character and other.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
				local distStr = if myHrp and oHrp then string.format("%d studs", math.floor((oHrp.Position - myHrp.Position).Magnitude + 0.5)) else "—"
				local pRow = makePersonRow(ctx, sc, string.format("%s · %s", other.Name, distStr), Color3.fromRGB(64, 72, 96), 112)
				makeRowActionBtn(ctx, pRow, "INVITE", -98, 90, "TarosButtonPrimary", function()
					ctx.setMyTradeOffer({})
					Remotes.getEvent("TradeAction"):FireServer({ action = "Invite", partnerUserId = other.UserId })
				end)
			end
		end
		if not anyOther then ctx.addLabel(sc, "No other players currently in this server.", 30, "TarosCaption") end
		return
	end

	local parityRatio = tonumber(t.parityRatio) or 0
	local parityPct = math.floor(parityRatio * 100 + 0.5)
	local parityOk = t.parityOk ~= false
	modalSub.Text = string.format("Trading with %s  ·  Value Diff: %d%% (%s)", tostring(t.partnerName or "Partner"), parityPct, if parityOk then "OK <= 40%" else "BLOCKED > 40%")

	local tradeSc = ctx.makeScroller(modalContent)
	tradeSc.Size = UDim2.new(1, 0, 1, -50)

	local offersRow = Instance.new("Frame")
	offersRow.Size = UDim2.new(1, -8, 0, 132)
	offersRow.BackgroundTransparency = 1
	offersRow.Parent = tradeSc

	local offerLeft = Instance.new("Frame")
	offerLeft.Size = UDim2.new(0.49, -4, 1, 0)
	offerLeft.Parent = offersRow
	ctx.styleCorner(offerLeft, 8)
	ctx.styleStroke(offerLeft, if t.myReady then Color3.fromRGB(98, 212, 148) else Color3.fromRGB(78, 92, 128), 1.5)
	ctx.tag(offerLeft, "TarosCard")

	local offerRight = Instance.new("Frame")
	offerRight.Position = UDim2.new(0.51, 4, 0, 0)
	offerRight.Size = UDim2.new(0.49, -4, 1, 0)
	offerRight.Parent = offersRow
	ctx.styleCorner(offerRight, 8)
	ctx.styleStroke(offerRight, if t.theirReady then Color3.fromRGB(98, 212, 148) else Color3.fromRGB(78, 92, 128), 1.5)
	ctx.tag(offerRight, "TarosCard")

	local function fillOfferList(parent: Frame, title: string, items: { string }, val: number, isMine: boolean)
		local hdr = Instance.new("TextLabel")
		hdr.Position = UDim2.fromOffset(8, 4)
		hdr.Size = UDim2.new(1, -16, 0, 20)
		hdr.BackgroundTransparency = 1
		hdr.TextXAlignment = Enum.TextXAlignment.Left
		hdr.TextTruncate = Enum.TextTruncate.AtEnd
		hdr.TextSize = 11
		hdr.TextStrokeTransparency = 1
		hdr.Text = string.format("%s (%d/4) · %d V|", title, #items, val)
		hdr.Parent = parent
		ctx.tag(hdr, "TarosTitle")

		local listSc = Instance.new("ScrollingFrame")
		listSc.Position = UDim2.fromOffset(4, 26)
		listSc.Size = UDim2.new(1, -8, 1, -30)
		listSc.BackgroundTransparency = 1
		listSc.ScrollBarThickness = 4
		listSc.AutomaticCanvasSize = Enum.AutomaticSize.Y
		listSc.CanvasSize = UDim2.fromOffset(0, 0)
		listSc.Parent = parent
		local listLay = Instance.new("UIListLayout")
		listLay.Padding = UDim.new(0, 4)
		listLay.Parent = listSc

		for i, fid in ipairs(items) do
			local f = SpiritHerbRegistry.get(fid)
			local label = if f then f.name else fid
			local itemBtn = Instance.new("TextButton")
			itemBtn.Size = UDim2.new(1, -6, 0, 44)
			itemBtn.TextSize = 11
			itemBtn.TextWrapped = true
			itemBtn.TextStrokeTransparency = 1
			itemBtn.Text = if isMine then (label .. "  [REMOVE]") else label
			itemBtn.Parent = listSc
			ctx.styleCorner(itemBtn, 5)
			ctx.styleStroke(itemBtn, Color3.fromRGB(72, 82, 108), 1.0)
			ctx.tag(itemBtn, "TarosButton")
			if f then
				local okMod, mod = pcall(function() return script and script.Parent and script.Parent.Parent and script.Parent.Parent:FindFirstChild("TarosStyleSheet") end)
				if okMod and mod then
					local ok, ss = pcall(require, mod)
					if ok and ss and type(ss.setSemanticInk) == "function" then pcall(ss.setSemanticInk, itemBtn, ctx.clampMatteInk(f.color)) end
				end
			end
			if isMine then
				itemBtn.MouseButton1Click:Connect(function()
					local nextOffer: { string } = {}
					for idx, id in ipairs(ctx.getMyTradeOffer()) do
						if idx ~= i then table.insert(nextOffer, id) end
					end
					ctx.setMyTradeOffer(nextOffer)
					Remotes.getEvent("TradeAction"):FireServer({ action = "SetOffer", items = nextOffer })
				end)
			end
		end
	end

	fillOfferList(offerLeft, "YOUR OFFER" .. (if t.myReady then " [READY]" else ""), t.myOffer or {}, tonumber(t.myValue) or 0, true)
	fillOfferList(offerRight, "PARTNER OFFER" .. (if t.theirReady then " [READY]" else ""), t.theirOffer or {}, tonumber(t.theirValue) or 0, false)

	-- Live <= 40% Parity Meter
	local meterBg = Instance.new("Frame")
	meterBg.Name = "TradeParityMeter"
	meterBg.Size = UDim2.new(1, -8, 0, 24)
	meterBg.Parent = tradeSc
	ctx.styleCorner(meterBg, 5)
	ctx.styleStroke(meterBg, if parityOk then Color3.fromRGB(82, 208, 132) else Color3.fromRGB(214, 68, 72), 1.4)
	ctx.tag(meterBg, "TarosPanelAlt")

	local meterFill = Instance.new("Frame")
	meterFill.Size = UDim2.fromScale(math.clamp(parityRatio / 0.40, 0, 1), 1)
	meterFill.BorderSizePixel = 0
	meterFill.Parent = meterBg
	ctx.styleCorner(meterFill, 4)
	ctx.tag(meterFill, if parityOk then "TarosParityOk" else "TarosParityBad")

	local meterTxt = Instance.new("TextLabel")
	meterTxt.Size = UDim2.fromScale(1, 1)
	meterTxt.BackgroundTransparency = 1
	meterTxt.TextSize = 11
	meterTxt.TextStrokeTransparency = 1
	local cd = tonumber(t.countdown) or 0
	meterTxt.Text = if cd > 0 then string.format("STAGE 2: LOCKED COUNTDOWN (%ds)...", cd) elseif t.myReady and t.theirReady then "STAGE 2: LOCKING TRADE..." else string.format("PARITY: %d%% / 40%% MAX · STAGE 1: READY", parityPct)
	meterTxt.Parent = meterBg
	ctx.tag(meterTxt, "TarosBody")

	if p and p.herbStorageBag then
		local herbBag: { [string]: number } = p.herbStorageBag
		for fid, qty in pairs(herbBag) do
			if qty > 0 then
				local f = SpiritHerbRegistry.get(fid)
				local addBtn = ctx.addButton(tradeSc, string.format("ADD: %s (x%d) — %d V|", if f then f.name else fid, qty, if f then f.veritPrice else 0), 44, "TarosButton", function()
					local curOffer = ctx.getMyTradeOffer()
					if #curOffer < 4 then
						table.insert(curOffer, fid)
						ctx.setMyTradeOffer(curOffer)
						Remotes.getEvent("TradeAction"):FireServer({ action = "SetOffer", items = curOffer })
					end
				end, nil, Color3.fromRGB(92, 74, 128))
				if f then addBtn.TextColor3 = ctx.clampMatteInk(f.color) end
			end
		end
	end

	-- Pinned Bottom CTA Bar (44px tall)
	local readyBtn = Instance.new("TextButton")
	readyBtn.Name = "TradeReadyBtn"
	readyBtn.Position = UDim2.new(0, 0, 1, -44)
	readyBtn.Size = UDim2.new(0.68, -4, 0, 44)
	readyBtn.TextSize = 12
	readyBtn.TextWrapped = true
	readyBtn.TextStrokeTransparency = 1
	readyBtn.Text = if not parityOk then "EXCEEDS 40% PARITY CAP" elseif cd > 0 then string.format("LOCKED (%ds) — CLICK TO ABORT", cd) elseif t.myReady then "READY (CLICK TO UNREADY)" else "READY / CONFIRM"
	readyBtn.AutoButtonColor = parityOk
	readyBtn.Parent = modalContent
	ctx.styleCorner(readyBtn, 6)
	ctx.styleStroke(readyBtn, Color3.fromRGB(28, 32, 44), 1.1)
	ctx.tag(readyBtn, if not parityOk then "TarosButtonDanger" else "TarosButtonPrimary")
	readyBtn.MouseButton1Click:Connect(function()
		if not parityOk then return end
		Remotes.getEvent("TradeAction"):FireServer({ action = "ToggleReady" })
	end)

	local cancelBtn = Instance.new("TextButton")
	cancelBtn.Name = "TradeCancelBtn"
	cancelBtn.Position = UDim2.new(0.70, 4, 1, -44)
	cancelBtn.Size = UDim2.new(0.30, -4, 0, 44)
	cancelBtn.TextSize = 12
	cancelBtn.TextStrokeTransparency = 1
	cancelBtn.Text = "CANCEL"
	cancelBtn.Parent = modalContent
	ctx.styleCorner(cancelBtn, 6)
	ctx.styleStroke(cancelBtn, Color3.fromRGB(204, 86, 94), 1.1)
	ctx.tag(cancelBtn, "TarosButtonDanger")
	cancelBtn.MouseButton1Click:Connect(function()
		ctx.setMyTradeOffer({})
		Remotes.getEvent("TradeAction"):FireServer({ action = "Cancel" })
	end)
end

return AlliesAndTradeTabUI
