--!strict
-- Client Modal Renderer for Checkpoint 5:
--   * Secret Orders (Crews): 5,000 V| founding, 30 members, ship heraldry tint swatches, invites,
--     15m PvP Mercy Shield status/clear, 10% Aura Bounty Contracts & #0 DPS Dummy Mode toggle
--   * Full 8-Tab Discovery Codex with 25% / 50% / 75% / 100% Tarot Milestone claim buttons
-- Zero glowing text (TextStrokeTransparency = 1); every UIStroke uses ApplyStrokeMode.Border.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))
local SecretOrderConfig = require(Shared:WaitForChild("SecretOrderConfig"))
local DiscoveryCodexConfig = require(Shared:WaitForChild("DiscoveryCodexConfig"))
local Islands = require(Shared:WaitForChild("Islands"))
local BossAccessoryRegistry = require(Shared:WaitForChild("BossAccessoryRegistry"))
local BoundRelicRegistry = require(Shared:WaitForChild("BoundRelicRegistry"))
local NavalVesselRegistry = require(Shared:WaitForChild("NavalVesselRegistry"))
local TitleRegistry = require(Shared:WaitForChild("TitleRegistry"))
local HerbsFolder = Shared:WaitForChild("Herbs")
local SpiritHerbRegistry = require(HerbsFolder:WaitForChild("SpiritHerbRegistry"))
local PathwaysFolder = Shared:WaitForChild("Pathways")
local PathwayRegistry = require(PathwaysFolder:WaitForChild("PathwayRegistry"))
local TarosStyleSheet = require(script.Parent:WaitForChild("TarosStyleSheet"))

local SocialAndCodexUI = {}

local latestSync: any = nil
local selectedCodexTab = "Islands"
local draftOrderName: string = ""

local SHORT_CODEX_LABELS: { [string]: string } = {
	["Boss Accessories"] = "Accessories",
	["Bound Relics"] = "Relics",
	["Spirit Herbs"] = "Herbs",
	["Naval Vessels"] = "Ships",
}

local function styleCorner(parent: GuiObject, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

local function styleBorder(parent: GuiObject, col: Color3, thickness: number)
	local st = Instance.new("UIStroke")
	st.Color = col
	st.Thickness = thickness
	st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	st.Parent = parent
end

local function addHeader(sc: Instance, txt: string, col: Color3)
	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(1, -8, 0, 22)
	lbl.BackgroundTransparency = 1
	lbl.TextSize = 12
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.TextStrokeTransparency = 1
	lbl.TextColor3 = col
	lbl.Text = txt
	lbl.Parent = sc
	TarosStyleSheet.tag(lbl, "TarosTitle")
end

local function addButton(sc: Instance, txt: string, bg: Color3?, fg: Color3, borderCol: Color3, h: number, onClick: () -> (), styleClass: string?)
	local btnH = math.max(44, h)
	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(1, -8, 0, btnH)
	if bg then
		btn.BackgroundColor3 = bg
	end
	btn.BorderSizePixel = 0
	btn.TextSize = 12
	btn.TextWrapped = true
	btn.TextStrokeTransparency = 1
	btn.TextColor3 = fg
	btn.Text = txt
	btn.Parent = sc
	styleCorner(btn, 6)
	styleBorder(btn, borderCol, 1)
	TarosStyleSheet.tag(btn, styleClass or "TarosButton")
	btn.MouseButton1Click:Connect(onClick)
	return btn
end

local function addCodexEntryRow(sc: Instance, unlocked: boolean, titleText: string, hintText: string)
	local row = Instance.new("Frame")
	row.Size = UDim2.new(1, -8, 0, 48)
	if unlocked then
		row.BackgroundColor3 = Color3.fromRGB(26, 44, 36)
	end
	row.BorderSizePixel = 0
	row.Parent = sc
	styleCorner(row, 6)
	styleBorder(row, if unlocked then Color3.fromRGB(92, 184, 132) else Color3.fromRGB(68, 76, 94), 1)
	TarosStyleSheet.tag(row, "TarosCard")

	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 10)
	pad.PaddingRight = UDim.new(0, 10)
	pad.PaddingTop = UDim.new(0, 4)
	pad.PaddingBottom = UDim.new(0, 4)
	pad.Parent = row

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Size = UDim2.new(1, 0, 0, 20)
	titleLbl.Position = UDim2.fromOffset(0, 0)
	titleLbl.BackgroundTransparency = 1
	titleLbl.TextSize = 12
	titleLbl.TextXAlignment = Enum.TextXAlignment.Left
	titleLbl.TextTruncate = Enum.TextTruncate.AtEnd
	titleLbl.TextStrokeTransparency = 1
	titleLbl.TextColor3 = if unlocked then Color3.fromRGB(204, 216, 198) else Color3.fromRGB(162, 170, 184)
	titleLbl.Text = (if unlocked then "[UNLOCKED] " else "[LOCKED] ") .. titleText
	titleLbl.Parent = row
	TarosStyleSheet.tag(titleLbl, "TarosBody")

	local hintLbl = Instance.new("TextLabel")
	hintLbl.Size = UDim2.new(1, 0, 0, 18)
	hintLbl.Position = UDim2.fromOffset(0, 21)
	hintLbl.BackgroundTransparency = 1
	hintLbl.TextSize = 11
	hintLbl.TextXAlignment = Enum.TextXAlignment.Left
	hintLbl.TextTruncate = Enum.TextTruncate.AtEnd
	hintLbl.TextStrokeTransparency = 1
	hintLbl.TextColor3 = if unlocked then Color3.fromRGB(152, 186, 168) else Color3.fromRGB(124, 134, 150)
	hintLbl.Text = hintText
	hintLbl.Parent = row
	TarosStyleSheet.tag(hintLbl, "TarosCaption")
end

function SocialAndCodexUI.updateSync(snap: any)
	if typeof(snap) == "table" then
		latestSync = snap
	end
end

function SocialAndCodexUI.renderSecretOrderModal(
	sc: ScrollingFrame,
	modalTitle: TextLabel,
	modalSub: TextLabel,
	profile: any,
	_closeFn: () -> ()
)
	modalTitle.Text = "SECRET ORDERS, AURA CONTRACTS & PVP MERCY"
	modalSub.Text = "5,000 V| founding · Up to 30 members · Auto-ally & Ship Heraldry tinting."

	local ev = Remotes.getEvent("SocialCodexAction")
	local snap = latestSync or {}
	local ord = snap.order

	-- Pending invite banner
	if typeof(snap.pendingInviteOrder) == "string" and snap.pendingInviteOrder ~= "" then
		addButton(
			sc,
			string.format("ACCEPT INVITE: Join [%s] (from %s)", snap.pendingInviteOrder, tostring(snap.pendingInviteFrom or "Leader")),
			Color3.fromRGB(36, 78, 56),
			Color3.fromRGB(186, 216, 194),
			Color3.fromRGB(98, 204, 142),
			44,
			function()
				ev:FireServer({ action = "AcceptOrder" })
			end
		)
	end

	-- 1. Secret Order Section
	if ord then
		addHeader(sc, string.format("ACTIVE ORDER: [%s] (%d/%d Members · %d Aura)", ord.name, ord.memberCount or 1, ord.maxMembers or 30, ord.totalAura or 0), Color3.fromRGB(214, 186, 98))
		addHeader(sc, "SHIP HERALDRY COLOR (TINTS ALL ORDER VESSELS):", Color3.fromRGB(178, 194, 212))
		local heraldryGridFrame = Instance.new("Frame")
		heraldryGridFrame.Name = "HeraldryGrid"
		local rows = math.max(1, math.ceil(#SecretOrderConfig.HERALDRY_COLORS / 2))
		heraldryGridFrame.Size = UDim2.new(1, -8, 0, rows * 44 + (rows - 1) * 6)
		heraldryGridFrame.BackgroundTransparency = 1
		heraldryGridFrame.Parent = sc
		local hGrid = Instance.new("UIGridLayout")
		hGrid.CellSize = UDim2.new(0.5, -4, 0, 44)
		hGrid.CellPadding = UDim2.fromOffset(6, 6)
		hGrid.FillDirection = Enum.FillDirection.Horizontal
		hGrid.FillDirectionMaxCells = 2
		hGrid.SortOrder = Enum.SortOrder.LayoutOrder
		hGrid.Parent = heraldryGridFrame

		for idx, h in ipairs(SecretOrderConfig.HERALDRY_COLORS) do
			local active = ord.colorId == h.id
			local sw = Instance.new("TextButton")
			sw.Name = "Heraldry_" .. h.id
			sw.LayoutOrder = idx
			sw.Size = UDim2.new(0.5, -4, 0, 44)
			if active then
				sw.BackgroundColor3 = Color3.fromRGB(48, 56, 38)
			end
			sw.BorderSizePixel = 0
			sw.TextSize = 11
			sw.TextWrapped = true
			sw.TextStrokeTransparency = 1
			sw.TextColor3 = h.color
			sw.Text = string.format("%s%s", h.name, if active then " [ACTIVE]" else "")
			sw.Parent = heraldryGridFrame
			styleCorner(sw, 6)
			styleBorder(sw, h.color, if active then 2 else 1)
			TarosStyleSheet.tag(sw, if active then "TarosButtonPrimary" else "TarosButton")
			sw.MouseButton1Click:Connect(function()
				ev:FireServer({ action = "SetOrderColor", colorId = h.id })
			end)
		end

		addHeader(sc, "INVITE ONLINE PLAYERS:", Color3.fromRGB(142, 198, 214))
		local lp = Players.LocalPlayer
		for _, plr in ipairs(Players:GetPlayers()) do
			if plr ~= lp then
				addButton(
					sc,
					"Invite " .. plr.Name .. " to " .. ord.name,
					nil,
					Color3.fromRGB(206, 214, 216),
					Color3.fromRGB(96, 148, 196),
					44,
					function()
						ev:FireServer({ action = "InviteOrder", targetUserId = plr.UserId })
					end,
					"TarosButton"
				)
			end
		end

		addButton(
			sc,
			"LEAVE SECRET ORDER",
			Color3.fromRGB(78, 32, 36),
			Color3.fromRGB(216, 178, 178),
			Color3.fromRGB(196, 76, 86),
			44,
			function()
				ev:FireServer({ action = "LeaveOrder" })
			end,
			"TarosButtonDanger"
		)
	else
		addHeader(sc, "FOUND A SECRET ORDER (5,000 V| — 30 MEMBERS MAX)", Color3.fromRGB(214, 186, 98))
		local box = Instance.new("TextBox")
		box.Name = "OrderNameBox"
		box.Size = UDim2.new(1, -8, 0, 44)
		box.BorderSizePixel = 0
		box.TextSize = 13
		box.TextStrokeTransparency = 1
		box.TextColor3 = Color3.fromRGB(216, 214, 206)
		box.PlaceholderText = "Enter Secret Order Name (3-24 chars)..."
		box.PlaceholderColor3 = Color3.fromRGB(132, 142, 156)
		box.Text = draftOrderName
		box.ClearTextOnFocus = false
		box.Parent = sc
		styleCorner(box, 6)
		styleBorder(box, Color3.fromRGB(196, 162, 78), 1)
		TarosStyleSheet.tag(box, "TarosPanelAlt")
		box:GetPropertyChangedSignal("Text"):Connect(function()
			draftOrderName = box.Text
		end)

		addButton(
			sc,
			"FOUND SECRET ORDER (5,000 V|)",
			Color3.fromRGB(48, 62, 42),
			Color3.fromRGB(214, 216, 196),
			Color3.fromRGB(208, 176, 82),
			44,
			function()
				local nm = if #box.Text >= 3 then box.Text else "Tarot Club"
				ev:FireServer({ action = "CreateOrder", name = nm, colorId = "tarot_gold" })
			end,
			"TarosButtonPrimary"
		)
	end

	-- 2. Aura Bounty Contracts & 15m PvP Mercy Shield
	addHeader(sc, "AURA BOUNTY CONTRACTS & 15m PVP MERCY SHIELD", Color3.fromRGB(206, 138, 82))
	local bountyText = if typeof(snap.activeBountyTargetName) == "string" and snap.activeBountyTargetName ~= ""
		then ("ACTIVE CONTRACT: Hunt " .. snap.activeBountyTargetName .. " (+10% Aura + 1,800 V|)")
		else "ACCEPT AURA BOUNTY CONTRACT (+10% Aura + 1,800 V|)"
	addButton(
		sc,
		bountyText,
		Color3.fromRGB(68, 38, 42),
		Color3.fromRGB(216, 198, 178),
		Color3.fromRGB(204, 86, 86),
		44,
		function()
			ev:FireServer({ action = "AcceptBounty" })
		end,
		"TarosButtonDanger"
	)

	local mercySec = tonumber(snap.mercyRemainingSec) or math.max(0, (tonumber(profile and profile.pvpMercyUntil) or 0) - os.time())
	if mercySec > 0 then
		addButton(
			sc,
			string.format("PVP MERCY SHIELD ACTIVE (%dm %ds) — CLICK TO CLEAR EARLY", math.floor(mercySec / 60), mercySec % 60),
			Color3.fromRGB(32, 62, 78),
			Color3.fromRGB(178, 214, 216),
			Color3.fromRGB(98, 188, 208),
			44,
			function()
				ev:FireServer({ action = "ClearMercyShield" })
			end,
			"TarosButton"
		)
	else
		addHeader(sc, "PvP Mercy Shield: Inactive (Grants 15m protection automatically on PvP death).", Color3.fromRGB(152, 168, 182))
	end

	-- 3. #0 DPS Training Dummy Mode Switcher
	local dMode = tostring(snap.dummyMode or "Unarmored")
	addButton(
		sc,
		string.format("#0 DPS DUMMY MODE: %s (Click to Cycle)", dMode),
		nil,
		Color3.fromRGB(214, 198, 148),
		Color3.fromRGB(186, 158, 78),
		44,
		function()
			ev:FireServer({ action = "ToggleDummyMode" })
		end,
		"TarosButton"
	)
end

function SocialAndCodexUI.renderDiscoveryCodexModal(
	sc: ScrollingFrame,
	modalTitle: TextLabel,
	modalSub: TextLabel,
	profile: any,
	reopenFn: () -> ()
)
	local p: any = if typeof(profile) == "table" then profile else {}
	local summary = if latestSync and latestSync.codex then latestSync.codex else DiscoveryCodexConfig.computeSummary(p)
	local claimed = if latestSync and latestSync.claimedMilestones
		then latestSync.claimedMilestones
		else (if typeof(p.claimedCodexMilestones) == "table" then p.claimedCodexMilestones else {})

	modalTitle.Text = string.format("PATH DISCOVERY CODEX (%.1f%%)", summary.overallPct)
	modalSub.Text = string.format("%d / %d Total Entries across 8 Categories · Claim 25/50/75/100%% Tarot Milestones!", summary.totalUnlocked, summary.totalEntries)

	local ev = Remotes.getEvent("SocialCodexAction")

	-- Milestone claim row
	addHeader(sc, "TAROT COMPLETION MILESTONES:", Color3.fromRGB(214, 186, 98))
	for _, m in ipairs(DiscoveryCodexConfig.MILESTONES) do
		local isClaimed = claimed[m.id] == true
		local ready = (not isClaimed) and summary.overallPct >= m.pctReq
		local txt = if isClaimed
			then (m.label .. " — CLAIMED")
			elseif ready then ("CLAIM NOW: " .. m.label)
			else string.format("LOCKED (%d%% req): %s", m.pctReq, m.label)
		addButton(
			sc,
			txt,
			if ready then Color3.fromRGB(48, 72, 42) else nil,
			if ready then Color3.fromRGB(216, 214, 142) else Color3.fromRGB(178, 186, 198),
			if ready then Color3.fromRGB(212, 184, 82) else Color3.fromRGB(82, 92, 112),
			44,
			function()
				if ready then
					ev:FireServer({ action = "ClaimCodexMilestone", milestoneId = m.id })
				end
			end,
			if ready then "TarosButtonPrimary" else "TarosButton"
		)
	end

	-- 8-Tab Category Selector (4x2 responsive pill grid >= 44px)
	addHeader(sc, "8 CODEX CATEGORIES (SELECT TAB):", Color3.fromRGB(148, 196, 214))
	local catGridFrame = Instance.new("Frame")
	catGridFrame.Name = "CodexCategoryGrid"
	catGridFrame.Size = UDim2.new(1, -8, 0, 102)
	catGridFrame.BackgroundTransparency = 1
	catGridFrame.Parent = sc
	local catGrid = Instance.new("UIGridLayout")
	catGrid.CellSize = UDim2.new(0.25, -4, 0, 48)
	catGrid.CellPadding = UDim2.fromOffset(5, 6)
	catGrid.FillDirection = Enum.FillDirection.Horizontal
	catGrid.FillDirectionMaxCells = 4
	catGrid.SortOrder = Enum.SortOrder.LayoutOrder
	catGrid.Parent = catGridFrame

	for idx, cat in ipairs(summary.categories) do
		local isSel = cat.id == selectedCodexTab
		local shortLabel = SHORT_CODEX_LABELS[cat.label] or cat.label
		local pill = Instance.new("TextButton")
		pill.Name = "CodexTab_" .. cat.id
		pill.LayoutOrder = idx
		pill.Size = UDim2.new(0.25, -4, 0, 48)
		if isSel then
			pill.BackgroundColor3 = Color3.fromRGB(44, 58, 78)
		end
		pill.BorderSizePixel = 0
		pill.TextSize = 11
		pill.TextWrapped = true
		pill.TextStrokeTransparency = 1
		pill.TextColor3 = if isSel then Color3.fromRGB(216, 202, 138) else Color3.fromRGB(198, 206, 214)
		pill.Text = string.format("%s%s\n%d/%d (%d%%)", if isSel then "▶ " else "", shortLabel, cat.unlocked, cat.total, cat.pct)
		pill.Parent = catGridFrame
		styleCorner(pill, 6)
		styleBorder(pill, if isSel then Color3.fromRGB(208, 176, 82) else Color3.fromRGB(78, 92, 112), if isSel then 1.8 else 1.0)
		TarosStyleSheet.tag(pill, if isSel then "TarosButtonPrimary" else "TarosButton")
		pill.MouseButton1Click:Connect(function()
			selectedCodexTab = cat.id
			reopenFn()
		end)
	end

	-- Selected Category Entry Checklist (418 Public Entries across 8 Tabs)
	local activeCat = summary.byId[selectedCodexTab] or summary.categories[1]
	local tabId = if activeCat then activeCat.id else "Islands"
	addHeader(
		sc,
		string.format(
			"%s ENTRIES — %d / %d UNLOCKED (%d%%):",
			string.upper(if activeCat then activeCat.label else tabId),
			if activeCat then activeCat.unlocked else 0,
			if activeCat then activeCat.total else 0,
			if activeCat then activeCat.pct else 0
		),
		Color3.fromRGB(214, 186, 98)
	)

	if tabId == "Islands" then
		local discMap = if typeof(p.discoveredIslands) == "table" then p.discoveredIslands else nil
		for _, isl in ipairs(Islands.LIST) do
			local unlocked = discMap ~= nil and discMap[isl.id] == true
			local titleText = string.format("#%d %s", isl.index, isl.name)
			local hintText = if isl.index == 0
				then "Safe Center Hub · Explore Sanctuary of the Tarot"
				else string.format(
					"Lv %d-%d%s · Sail to Island #%d to discover",
					isl.minLevel,
					isl.maxLevel,
					if isl.isSafeZone then " · Safe Zone" else "",
					isl.index
				)
			addCodexEntryRow(sc, unlocked, titleText, hintText)
		end

	elseif tabId == "Bosses" then
		local bossMap = if typeof(p.defeatedBossIslands) == "table" then p.defeatedBossIslands else nil
		for _, isl in ipairs(Islands.LIST) do
			if isl.index >= 1 then
				local bKey = tostring(isl.index)
				local unlocked = bossMap ~= nil and (bossMap[bKey] == true or bossMap["boss_" .. bKey] == true)
				local titleText = string.format("#%d %s", isl.index, isl.bossName or ("Island #" .. bKey .. " Boss"))
				local hintText = string.format(
					"Island #%d %s (Lv %d-%d) · Pathway: %s",
					isl.index,
					isl.name,
					isl.minLevel,
					isl.maxLevel,
					isl.bossPathway or "Unknown"
				)
				addCodexEntryRow(sc, unlocked, titleText, hintText)
			end
		end

	elseif tabId == "Accessories" then
		local accMap = if typeof(p.ownedAccessories) == "table" then p.ownedAccessories else nil
		for _, acc in ipairs(BossAccessoryRegistry.ALL) do
			local unlocked = accMap ~= nil and accMap[acc.id] == true
			local titleText = string.format("#%d %s [%s]", acc.index, acc.name, acc.rarity)
			local loc = if acc.bossIslandIndex
				then string.format("Sea %d #%d", acc.seaId, acc.bossIslandIndex)
				else string.format("Sea %d", acc.seaId)
			local hintText = if unlocked
				then acc.tooltipDescription
				else string.format("%s · %s (%.1f%% · Pity %d)", loc, acc.bossName, acc.dropChance * 100, acc.hardPityKills)
			addCodexEntryRow(sc, unlocked, titleText, hintText)
		end

	elseif tabId == "Relics" then
		local relicMap = if typeof(p.ownedRelics) == "table" then p.ownedRelics else nil
		for _, rel in ipairs(BoundRelicRegistry.ALL) do
			local unlocked = relicMap ~= nil and relicMap[rel.id] == true
			local titleText = string.format("[%s] %s", rel.grade, rel.name)
			local hintText = if unlocked then rel.tooltipDescription else ("Source: " .. rel.sourceLabel)
			addCodexEntryRow(sc, unlocked, titleText, hintText)
		end

	elseif tabId == "Herbs" or tabId == "Fruits" then
		local herbMap = if typeof(p.discoveredHerbs) == "table" then p.discoveredHerbs else nil
		local permMap = if typeof(p.ownedPermHerbs) == "table" then p.ownedPermHerbs else nil
		for _, f in ipairs(SpiritHerbRegistry.PLAYABLE or {}) do
			local unlocked = (herbMap ~= nil and herbMap[f.id] == true)
				or p.activeHerbId == f.id
				or (permMap ~= nil and permMap[f.id] == true)
			local titleText = string.format("%s %s [%s · %s]", f.num, f.name, f.rarity, f.family)
			local hintText = string.format(
				"Gacha / 4h Trader (%d V|) / Wild Trees%s",
				f.veritPrice,
				if f.mobility ~= "None" then (" · " .. f.mobility) else ""
			)
			addCodexEntryRow(sc, unlocked, titleText, hintText)
		end

	elseif tabId == "Pathways" then
		local pwMap = if typeof(p.discoveredPathways) == "table" then p.discoveredPathways else nil
		local archMap = if typeof(p.archivedPathways) == "table" then p.archivedPathways else nil
		for _, pw in ipairs(PathwayRegistry.ALL or {}) do
			local unlocked = (pwMap ~= nil and pwMap[pw.id] == true)
				or p.activePathwayId == pw.id
				or (archMap ~= nil and archMap[pw.id] ~= nil)
			local titleText = string.format("#%02d %s (%s)", tonumber(pw.index) or 0, tostring(pw.name or pw.id), tostring(pw.archTitle or ""))
			local hintText = string.format("%s · Roll at #0/#2 Pathway Sanctum (1/30 odds)", tostring(pw.passive or ""))
			addCodexEntryRow(sc, unlocked, titleText, hintText)
		end

	elseif tabId == "Ships" then
		local boatMap = if typeof(p.ownedBoats) == "table" then p.ownedBoats else nil
		for _, v in ipairs(NavalVesselRegistry.ALL) do
			local unlocked = v.id == "Ship_Dinghy" or (boatMap ~= nil and boatMap[v.id] == true)
			local titleText = string.format("#%d %s [Sea %d · %s]", v.order, v.name, v.seaId, v.category)
			local priceStr = if v.veritPrice <= 0 and v.tarotPrice <= 0
				then "Free Starter"
				elseif v.tarotPrice > 0 then string.format("%d V| + %d 𝕋", v.veritPrice, v.tarotPrice)
				else string.format("%d V|", v.veritPrice)
			local hintText = string.format("%d s/s · %d HP · %s · Dockside Boat Dealer", v.speed, v.maxHullHp, priceStr)
			addCodexEntryRow(sc, unlocked, titleText, hintText)
		end

	elseif tabId == "Titles" then
		local titleMap = if typeof(p.unlockedTitles) == "table" then p.unlockedTitles else nil
		for _, t in ipairs(TitleRegistry.LIST or {}) do
			if t.adminOnly ~= true then
				local unlocked = titleMap ~= nil and titleMap[t.id] == true
				local titleText = string.format("%s %s [%s]", t.number, t.name, t.category)
				addCodexEntryRow(sc, unlocked, titleText, t.requirement)
			end
		end
	end
end

return SocialAndCodexUI
