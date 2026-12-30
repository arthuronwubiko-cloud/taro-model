--!strict
-- StatusBarsOverlayUI — extracted top HUD chrome, boss bar, toast/trade banners, menu drawer,
-- quest card, status strip, resonance/suppression badges, HP/Energy/XP/Mastery bars,
-- matte parchment-white IframeIndicator, 4-slot hotbar, Aura/Foresight pills & pips.
-- Extracted from HotbarAndBarsUI.luau so both stay < 1,050 LOC post-stylua. Zero inline StyleSheet leaks.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))

local StatusBarsOverlayUI = {}

local AIM_CLASSES = { "TarosStateActiveSoft", "TarosStateIdleGreen" }

export type BuildChromeDeps = {
	ctx: any,
	screenGui: ScreenGui,
	uiExtras: any,
	mk: (className: string, parent: Instance, props: { [string]: any }) -> any,
	makeBar: (ctx: any, parent: Instance, pos: UDim2, size: UDim2, barClass: string, fallbackCol: Color3, txt: string) -> (Frame, TextLabel),
	styleSetClass: (inst: Instance?, cls: string, group: { string }?) -> (),
	styleSetInk: (inst: Instance?, color: Color3?) -> (),
	hasStyleSheet: () -> boolean,
	toggleCrosshair: () -> (),
}

function StatusBarsOverlayUI.buildChrome(d: BuildChromeDeps): { [string]: any }
	local ctx, screenGui, uiExtras, mk, makeBar = d.ctx, d.screenGui, d.uiExtras, d.mk, d.makeBar
	local r: { [string]: any } = {}

	local islandBanner = mk("TextLabel", screenGui, {
		Name = "IslandBanner",
		AnchorPoint = Vector2.new(0.5, 0),
		Size = UDim2.fromOffset(332, 22),
		Position = UDim2.new(0.5, 0, 0, 2),
		BackgroundTransparency = 0.16,
		TextSize = 12,
		TextTruncate = Enum.TextTruncate.AtEnd,
		TextStrokeTransparency = 1,
		Text = "#1 North Docks",
	})
	ctx.styleCorner(islandBanner, 6)
	ctx.styleStroke(islandBanner, Color3.fromRGB(56, 62, 82), 1.0)
	ctx.tag(islandBanner, "TarosCard")
	ctx.tag(islandBanner, "TarosTitle")
	r.islandBanner = islandBanner

	local clockBanner = mk("TextLabel", screenGui, {
		Name = "ClockBanner",
		AnchorPoint = Vector2.new(0.5, 0),
		Size = UDim2.fromOffset(332, 16),
		Position = UDim2.new(0.5, 0, 0, 25),
		BackgroundTransparency = 0.36,
		TextSize = 10,
		TextTruncate = Enum.TextTruncate.AtEnd,
		TextStrokeTransparency = 1,
		Text = "Day 0/20 (Daylight) | First Sea",
	})
	ctx.styleCorner(clockBanner, 4)
	ctx.tag(clockBanner, "TarosCard")
	ctx.tag(clockBanner, "TarosCaption")
	r.clockBanner = clockBanner

	local bossFrame = mk("Frame", screenGui, {
		Name = "BossFrame",
		AnchorPoint = Vector2.new(0.5, 0),
		Size = UDim2.fromScale(0.56, 0.08),
		Position = UDim2.new(0.5, 0, 0, 44),
		Visible = false,
	})
	ctx.styleCorner(bossFrame, 8)
	ctx.styleStroke(bossFrame, Color3.fromRGB(214, 162, 52), 1.5)
	ctx.tag(bossFrame, "TarosPanel")
	r.bossFrame = bossFrame
	r.bossSizeLimit = mk("UISizeConstraint", bossFrame, { MinSize = Vector2.new(240, 38), MaxSize = Vector2.new(440, 46) })
	local bossTitle = mk("TextLabel", bossFrame, {
		Size = UDim2.new(1, -12, 0, 16),
		Position = UDim2.fromOffset(6, 2),
		BackgroundTransparency = 1,
		TextSize = 11,
		TextTruncate = Enum.TextTruncate.AtEnd,
		TextStrokeTransparency = 1,
		Text = "BOSS",
	})
	ctx.tag(bossTitle, "TarosTitle")
	r.bossTitle = bossTitle
	r.bossHpFill, r.bossHpText = makeBar(ctx, bossFrame, UDim2.fromOffset(8, 19), UDim2.new(1, -16, 0, 15), "", Color3.fromRGB(208, 48, 58), "100 / 100")

	local toastLabel = mk("TextLabel", screenGui, {
		Name = "ToastLabel",
		AnchorPoint = Vector2.new(0.5, 0),
		Size = UDim2.fromScale(0.68, 0.05),
		Position = UDim2.new(0.5, 0, 0, 94),
		BackgroundTransparency = 0.16,
		TextSize = 12,
		TextStrokeTransparency = 1,
		TextWrapped = true,
		Visible = false,
	})
	ctx.styleCorner(toastLabel, 6)
	ctx.styleStroke(toastLabel, Color3.fromRGB(64, 72, 96), 1.2)
	ctx.tag(toastLabel, "TarosPanelAlt")
	ctx.tag(toastLabel, "TarosBody")
	mk("UISizeConstraint", toastLabel, { MinSize = Vector2.new(240, 26), MaxSize = Vector2.new(500, 34) })
	r.toastLabel = toastLabel

	local tradeInviteBanner = mk("Frame", screenGui, {
		Name = "TradeInviteBanner",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 94),
		Size = UDim2.fromOffset(330, 52),
		Visible = false,
		ZIndex = 12,
	})
	ctx.styleCorner(tradeInviteBanner, 7)
	ctx.styleStroke(tradeInviteBanner, Color3.fromRGB(82, 206, 216), 1.6)
	ctx.tag(tradeInviteBanner, "TarosPanelAlt")
	r.tradeInviteBanner = tradeInviteBanner
	local tradeInviteLabel = mk("TextLabel", tradeInviteBanner, {
		Position = UDim2.fromOffset(10, 0),
		Size = UDim2.new(1, -172, 1, 0),
		BackgroundTransparency = 1,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextSize = 11,
		TextStrokeTransparency = 1,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Text = "Trade Invite",
		ZIndex = 13,
	})
	ctx.tag(tradeInviteLabel, "TarosBody")
	r.tradeInviteLabel = tradeInviteLabel
	local bAcc = mk("TextButton", tradeInviteBanner, {
		Position = UDim2.new(1, -160, 0.5, -22),
		Size = UDim2.fromOffset(76, 44),
		TextSize = 11,
		TextStrokeTransparency = 1,
		Text = "ACCEPT",
		ZIndex = 13,
	})
	ctx.styleCorner(bAcc, 5)
	ctx.styleStroke(bAcc, Color3.fromRGB(24, 30, 40), 1.0)
	ctx.tag(bAcc, "TarosButtonPrimary")
	bAcc.MouseButton1Click:Connect(function() ctx.acceptBannerTrade() end)
	local bDec = mk("TextButton", tradeInviteBanner, {
		Position = UDim2.new(1, -80, 0.5, -22),
		Size = UDim2.fromOffset(76, 44),
		TextSize = 11,
		TextStrokeTransparency = 1,
		Text = "DECLINE",
		ZIndex = 13,
	})
	ctx.styleCorner(bDec, 5)
	ctx.styleStroke(bDec, Color3.fromRGB(24, 30, 40), 1.0)
	ctx.tag(bDec, "TarosButtonDanger")
	bDec.MouseButton1Click:Connect(function() ctx.declineBannerTrade() end)

	local crosshairFrame = mk("Frame", screenGui, {
		Name = "CrosshairReticle",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(22, 22),
		BackgroundTransparency = 1,
		Visible = false,
	})
	ctx.styleCorner(crosshairFrame, 11)
	ctx.styleStroke(crosshairFrame, Color3.fromRGB(68, 214, 118), 2.5)
	r.crosshairFrame = crosshairFrame

	local leftCol = mk("Frame", screenGui, {
		Name = "LeftCol",
		Position = UDim2.fromOffset(4, 2),
		Size = UDim2.fromOffset(170, 96),
		BackgroundTransparency = 1,
	})
	r.leftCol = leftCol
	local currencyCard = mk("Frame", leftCol, { Name = "CurrencyCard", Size = UDim2.fromOffset(108, 44), BackgroundTransparency = 0.16 })
	ctx.styleCorner(currencyCard, 6)
	ctx.styleStroke(currencyCard, Color3.fromRGB(64, 72, 96), 1.2)
	ctx.tag(currencyCard, "TarosCard")
	r.currencyCard = currencyCard
	local function mkCurr(pos: UDim2, sz: UDim2, col: Color3, txt: string, ts: number): TextLabel
		local l = mk("TextLabel", currencyCard, {
			Position = pos,
			Size = sz,
			BackgroundTransparency = 1,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
			TextSize = ts,
			TextStrokeTransparency = 1,
			Text = txt,
		})
		ctx.tag(l, "TarosBody")
		if d.hasStyleSheet() then
			d.styleSetInk(l, col)
		else
			l.TextColor3 = col
		end
		return l
	end
	r.veritsLabel = mkCurr(UDim2.fromOffset(6, 2), UDim2.new(1, -12, 0, 14), Color3.fromRGB(82, 212, 112), "V| 250", 11)
	r.tarotsLabel = mkCurr(UDim2.fromOffset(6, 15), UDim2.new(1, -12, 0, 14), Color3.fromRGB(192, 146, 216), "𝕋 0 Tarots", 10)
	r.auraLabel = mkCurr(UDim2.fromOffset(6, 29), UDim2.new(1, -12, 0, 13), Color3.fromRGB(214, 186, 98), "Aura 0", 10)

	local menuToggleBtn = mk("TextButton", leftCol, {
		Name = "MenuToggleBtn",
		Position = UDim2.fromOffset(112, 0),
		Size = UDim2.fromOffset(58, 44),
		TextSize = 12,
		TextStrokeTransparency = 1,
		Text = "Menu",
	})
	ctx.styleCorner(menuToggleBtn, 5)
	ctx.styleStroke(menuToggleBtn, Color3.fromRGB(16, 16, 20), 1.5)
	ctx.tag(menuToggleBtn, "TarosButtonPrimary")
	menuToggleBtn.MouseButton1Click:Connect(function() ctx.toggleMenuDrawer() end)
	r.menuToggleBtn = menuToggleBtn

	local menuDrawer = mk("Frame", screenGui, {
		Name = "MenuDrawer",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 2),
		Size = UDim2.fromOffset(518, 96),
		BackgroundTransparency = 0.06,
		Visible = false,
		ZIndex = 15,
	})
	ctx.styleCorner(menuDrawer, 8)
	ctx.styleStroke(menuDrawer, Color3.fromRGB(208, 174, 62), 1.5)
	ctx.tag(menuDrawer, "TarosPanel")
	r.menuDrawer = menuDrawer
	r.drawerPadding = mk("UIPadding", menuDrawer, {
		PaddingLeft = UDim.new(0, 4),
		PaddingRight = UDim.new(0, 4),
		PaddingTop = UDim.new(0, 2),
		PaddingBottom = UDim.new(0, 2),
	})
	r.drawerGrid = mk("UIGridLayout", menuDrawer, {
		CellSize = UDim2.fromOffset(82, 44),
		CellPadding = UDim2.fromOffset(3, 2),
		FillDirection = Enum.FillDirection.Horizontal,
		FillDirectionMaxCells = 6,
		SortOrder = Enum.SortOrder.LayoutOrder,
	})
	for idx, item in ipairs({
		{ label = "Stats (9/Lv)", key = "Stats" },
		{ label = "Items / Bag", key = "Items" },
		{ label = "Pathway", key = "Pathways" },
		{ label = "Titles", key = "Titles" },
		{ label = "Powers/Daily", key = "Powers" },
		{ label = "Allies", key = "Allies" },
		{ label = "Order/Bounty", key = "SecretOrder" },
		{ label = "Codex", key = "Codex" },
		{ label = "Codes", key = "Codes" },
		{ label = "JourneyMap", key = "JourneyMap" },
		{ label = "Settings", key = "Settings" },
	}) do
		local b = mk("TextButton", menuDrawer, {
			Name = "DrawerItem_" .. item.key,
			LayoutOrder = idx,
			TextSize = 11,
			TextWrapped = true,
			TextStrokeTransparency = 1,
			Text = item.label,
			ZIndex = 16,
		})
		ctx.styleCorner(b, 5)
		ctx.styleStroke(b, Color3.fromRGB(214, 174, 52), 1.3)
		ctx.tag(b, "TarosButton")
		b.MouseButton1Click:Connect(function()
			if ctx.isCompactLayout() then ctx.setMenuDrawerOpen(false) end
			ctx.openModal(item.key)
		end)
	end
	local closeDrawerBtn = mk("TextButton", menuDrawer, {
		Name = "DrawerCloseBtn",
		LayoutOrder = 12,
		TextSize = 11,
		TextWrapped = true,
		TextStrokeTransparency = 1,
		Text = "CLOSE [X]",
		ZIndex = 16,
	})
	ctx.styleCorner(closeDrawerBtn, 5)
	ctx.styleStroke(closeDrawerBtn, Color3.fromRGB(196, 86, 94), 1.3)
	ctx.tag(closeDrawerBtn, "TarosButtonDanger")
	closeDrawerBtn.MouseButton1Click:Connect(function() ctx.setMenuDrawerOpen(false) end)

	local devArsenalBtn = mk("TextButton", leftCol, {
		Name = "DevArsenalBtn",
		Position = UDim2.fromOffset(0, 48),
		Size = UDim2.fromOffset(46, 44),
		TextSize = 10,
		TextStrokeTransparency = 1,
		Text = "[DEV]",
		Visible = ctx.isAuthDev(),
	})
	ctx.styleCorner(devArsenalBtn, 5)
	ctx.styleStroke(devArsenalBtn, Color3.fromRGB(217, 206, 174), 1.3)
	ctx.tag(devArsenalBtn, "TarosButton")
	devArsenalBtn.MouseButton1Click:Connect(function()
		if ctx.isAuthDev() then ctx.openModal("DevArsenal") end
	end)
	r.devArsenalBtn = devArsenalBtn

	local questCard = mk("Frame", leftCol, {
		Name = "QuestCard",
		Position = UDim2.fromOffset(0, 48),
		Size = UDim2.fromOffset(170, 48),
		BackgroundTransparency = 0.14,
		Visible = false,
	})
	ctx.styleCorner(questCard, 6)
	ctx.styleStroke(questCard, Color3.fromRGB(214, 174, 48), 1.4)
	ctx.tag(questCard, "TarosCard")
	r.questCard = questCard
	local questText = mk("TextLabel", questCard, {
		Position = UDim2.fromOffset(6, 3),
		Size = UDim2.new(1, -54, 1, -12),
		BackgroundTransparency = 1,
		TextWrapped = true,
		TextTruncate = Enum.TextTruncate.AtEnd,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextSize = 10,
		TextStrokeTransparency = 1,
		Text = "",
	})
	ctx.tag(questText, "TarosTitle")
	r.questText = questText
	local qBg = mk("Frame", questCard, { Position = UDim2.new(0, 6, 1, -7), Size = UDim2.new(1, -54, 0, 4), BorderSizePixel = 0 })
	ctx.styleCorner(qBg, 2)
	ctx.tag(qBg, "TarosPanelAlt")
	local questProgFill = mk("Frame", qBg, { Size = UDim2.fromScale(0, 1), BorderSizePixel = 0 })
	ctx.styleCorner(questProgFill, 2)
	ctx.tag(questProgFill, "BarMastery")
	r.questProgFill = questProgFill
	local ab = mk("TextButton", questCard, {
		Name = "QuestAbandonBtn",
		Position = UDim2.new(1, -46, 0.5, -22),
		Size = UDim2.fromOffset(44, 44),
		TextSize = 12,
		TextStrokeTransparency = 1,
		Text = "X",
	})
	ctx.styleCorner(ab, 5)
	ctx.styleStroke(ab, Color3.fromRGB(204, 86, 94), 1.0)
	ctx.tag(ab, "TarosButtonDanger")
	ab.MouseButton1Click:Connect(function() Remotes.getEvent("QuestAction"):FireServer({ action = "Abandon" }) end)
	local questRepeatBtn = mk("TextButton", leftCol, {
		Name = "QuestRepeatBtn",
		Position = UDim2.fromOffset(0, 48),
		Size = UDim2.fromOffset(170, 44),
		TextSize = 11,
		TextWrapped = true,
		TextStrokeTransparency = 1,
		Text = "[REPEAT QUEST]",
		Visible = false,
	})
	ctx.styleCorner(questRepeatBtn, 6)
	ctx.styleStroke(questRepeatBtn, Color3.fromRGB(112, 212, 152), 1.4)
	ctx.tag(questRepeatBtn, "TarosButtonPrimary")
	questRepeatBtn.MouseButton1Click:Connect(function() ctx.triggerRepeatQuest() end)
	r.questRepeatBtn = questRepeatBtn

	local bottomCenter = mk("Frame", screenGui, {
		Name = "BottomCenter",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.44, 0, 1, -4),
		Size = UDim2.new(0.34, 0, 0, 82),
		BackgroundTransparency = 1,
	})
	r.bottomCenter = bottomCenter
	r.bcLimit = mk("UISizeConstraint", bottomCenter, { MinSize = Vector2.new(196, 82), MaxSize = Vector2.new(290, 86) })
	local statusStrip = mk("Frame", bottomCenter, {
		Name = "StatusStrip",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, -18),
		Size = UDim2.new(1, 0, 0, 16),
		BackgroundTransparency = 1,
		Visible = false,
	})
	r.statusStrip = statusStrip
	mk("UIListLayout", statusStrip, {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		Padding = UDim.new(0, 6),
	})
	local function mkMicro(col: Color3, txt: string): (Frame, Frame, TextLabel)
		local bg = mk("Frame", statusStrip, { Size = UDim2.new(0.32, 0, 1, 0), BorderSizePixel = 0, Visible = false })
		ctx.styleCorner(bg, 4)
		ctx.styleStroke(bg, Color3.fromRGB(54, 60, 78), 1.0)
		ctx.tag(bg, "TarosPanelAlt")
		local fill = mk("Frame", bg, { Size = UDim2.fromScale(0, 1), BackgroundColor3 = ctx.clampMatteInk(col), BorderSizePixel = 0 })
		ctx.styleCorner(fill, 3)
		local lbl = mk("TextLabel", bg, {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			TextSize = 10,
			TextTruncate = Enum.TextTruncate.AtEnd,
			TextStrokeTransparency = 1,
			Text = txt,
		})
		ctx.tag(lbl, "TarosBody")
		return bg, fill, lbl
	end
	r.furyBg, r.furyFill, r.furyText = mkMicro(Color3.fromRGB(214, 128, 36), "FURY 0/100")
	r.elementalBg, r.elementalFill, r.elementalText = mkMicro(Color3.fromRGB(56, 196, 216), "ELEM 0/0")
	r.postureBg, r.postureFill, r.postureText = mkMicro(Color3.fromRGB(208, 72, 72), "POSTURE 0/100")
	local function mkBadge(name: string, sz: UDim2, pos: UDim2, bg: Color3, col: Color3, st: Color3, txt: string): TextLabel
		local b = mk("TextLabel", bottomCenter, {
			Name = name,
			AnchorPoint = Vector2.new(0.5, 1),
			Position = pos,
			Size = sz,
			BackgroundColor3 = bg,
			TextSize = 10,
			TextStrokeTransparency = 1,
			Text = txt,
			Visible = false,
		})
		ctx.styleCorner(b, 4)
		ctx.styleStroke(b, st, 1.0)
		ctx.tag(b, "TarosBody")
		if d.hasStyleSheet() then
			d.styleSetInk(b, col)
		else
			b.TextColor3 = col
		end
		return b
	end
	r.resonanceBadge = mkBadge("ResonanceBadge", UDim2.fromOffset(204, 17), UDim2.new(0.5, 0, 0, -4), Color3.fromRGB(16, 44, 48), Color3.fromRGB(72, 212, 198), Color3.fromRGB(72, 198, 186), "[DUAL-TAG RESONANCE +5%]")
	r.selfDuoBadge = mkBadge("SelfDuoBadge", UDim2.fromOffset(204, 17), UDim2.new(0.5, 0, 0, -4), Color3.fromRGB(18, 42, 32), Color3.fromRGB(82, 212, 138), Color3.fromRGB(82, 212, 138), "[ALLY DUO +6%]")
	r.suppressionBadge = mkBadge("SuppressionBadge", UDim2.fromOffset(296, 17), UDim2.new(0.5, 0, 0, -23), Color3.fromRGB(48, 22, 34), Color3.fromRGB(214, 148, 168), Color3.fromRGB(198, 72, 108), "[SUPPRESSED]")

	local barsArea = mk("Frame", bottomCenter, {
		Name = "BarsArea",
		Position = UDim2.fromOffset(38, 0),
		Size = UDim2.new(1, -42, 0, 34),
		BackgroundTransparency = 1,
	})
	r.barsArea = barsArea
	r.hpFill, r.hpText = makeBar(ctx, barsArea, UDim2.new(0, 0, 0, 0), UDim2.new(0.5, -2, 0, 17), "BarHealth", Color3.fromRGB(48, 204, 62), "Health 100 / 100")
	r.energyFill, r.energyText = makeBar(ctx, barsArea, UDim2.new(0.5, 2, 0, 0), UDim2.new(0.5, -2, 0, 17), "BarEnergy", Color3.fromRGB(28, 178, 214), "Energy 100 / 100")
	r.xpFill, r.xpText = makeBar(ctx, barsArea, UDim2.new(0, 0, 0, 19), UDim2.new(0.5, -2, 0, 13), "BarExp", Color3.fromRGB(156, 72, 214), "XP 0 / 80")
	r.masteryFill, r.masteryText = makeBar(ctx, barsArea, UDim2.new(0.5, 2, 0, 19), UDim2.new(0.5, -2, 0, 13), "BarMastery", Color3.fromRGB(214, 172, 48), "Mastery Lv 1")
	r.hpBgFrame = r.hpFill.Parent :: Frame
	r.energyBgFrame = r.energyFill.Parent :: Frame
	r.xpBgFrame = r.xpFill.Parent :: Frame
	r.masteryBgFrame = r.masteryFill.Parent :: Frame
	local iOverlay = mk("Frame", r.hpBgFrame, {
		Name = "IframeIndicator",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 0.25,
		Visible = false,
		ZIndex = 4,
	})
	ctx.styleCorner(iOverlay, 5)
	ctx.styleStroke(iOverlay, Color3.fromRGB(214, 210, 198), 1.6)
	ctx.tag(iOverlay, "TarosIframeBar")
	r.iframeIndicator = iOverlay

	local diamondBadge = mk("Frame", bottomCenter, {
		Name = "LevelDiamondBadge",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(18, 16),
		Size = UDim2.fromOffset(22, 22),
		Rotation = 45,
		ZIndex = 4,
	})
	ctx.styleStroke(diamondBadge, Color3.fromRGB(14, 16, 24), 2.2)
	ctx.tag(diamondBadge, "TarosPanelAlt")
	r.diamondBadge = diamondBadge
	local levelValueLabel = mk("TextLabel", bottomCenter, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(18, 16),
		Size = UDim2.fromOffset(30, 20),
		BackgroundTransparency = 1,
		TextSize = 12,
		TextStrokeTransparency = 1,
		Text = "1",
		ZIndex = 5,
	})
	ctx.tag(levelValueLabel, "TarosTitle")
	r.levelValueLabel = levelValueLabel

	local hotbarRow = mk("Frame", bottomCenter, {
		Name = "HotbarRow",
		Position = UDim2.fromOffset(0, 36),
		Size = UDim2.new(1, 0, 0, 44),
		BackgroundTransparency = 1,
	})
	r.hotbarRow = hotbarRow
	r.hbLayout = mk("UIListLayout", hotbarRow, { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 4) })
	local hotbarButtons: { TextButton } = {}
	for i = 1, 4 do
		local b = mk("TextButton", hotbarRow, {
			Name = "HotbarSlot_" .. tostring(i),
			Size = UDim2.new(0.25, -3, 1, 0),
			TextWrapped = true,
			TextTruncate = Enum.TextTruncate.AtEnd,
			TextSize = 10,
			TextStrokeTransparency = 1,
			Text = "[" .. tostring(i) .. "]",
		})
		ctx.styleCorner(b, 7)
		ctx.styleStroke(b, Color3.fromRGB(72, 78, 98), 1.5)
		ctx.tag(b, "TarosButton")
		b.MouseButton1Click:Connect(function() Remotes.getEvent("CombatAction"):FireServer({ action = "SelectHotbar", slot = i }) end)
		if i == 4 then
			local prb = mk("TextLabel", b, {
				Name = "PotionReadyBadge",
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.new(0.5, 0, 0, -2),
				Size = UDim2.new(1, 4, 0, 16),
				BackgroundColor3 = Color3.fromRGB(36, 118, 92),
				TextSize = 10,
				TextStrokeTransparency = 1,
				Text = "POTION READY!",
				Visible = false,
				ZIndex = 6,
			})
			ctx.styleCorner(prb, 4)
			ctx.styleStroke(prb, Color3.fromRGB(118, 212, 176), 1.0)
			ctx.tag(prb, "TarosBody")
			r.potionReadyBadge = prb
		end
		hotbarButtons[i] = b
	end
	r.hotbarButtons = hotbarButtons

	local controlsLegendLabel = mk("TextLabel", screenGui, {
		Name = "ControlsLegendLabel",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 14, 1, -8),
		Size = UDim2.fromOffset(396, 22),
		BackgroundTransparency = 0.28,
		TextSize = 10,
		TextStrokeTransparency = 1,
		Text = "[B] BLOCK · [R] PARRY · [Q] DASH · [Z-G] SKILLS · [Y] BEAST · [U] RACE (SEA 2+)",
		Visible = false,
	})
	ctx.styleCorner(controlsLegendLabel, 5)
	ctx.styleStroke(controlsLegendLabel, Color3.fromRGB(56, 62, 82), 1.0)
	ctx.tag(controlsLegendLabel, "TarosCard")
	ctx.tag(controlsLegendLabel, "TarosCaption")
	r.controlsLegendLabel = controlsLegendLabel

	local rightTop = mk("Frame", screenGui, {
		Name = "RightTop",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -4, 0, 2),
		Size = UDim2.fromOffset(192, 44),
		BackgroundTransparency = 1,
	})
	r.rightTop = rightTop
	local busoPill = mk("TextButton", rightTop, {
		Name = "AuraPill",
		Size = UDim2.fromOffset(94, 44),
		TextSize = 10,
		TextWrapped = true,
		TextStrokeTransparency = 1,
		Text = "[J] Aura: OFF",
	})
	ctx.styleCorner(busoPill, 10)
	ctx.styleStroke(busoPill, Color3.fromRGB(168, 92, 214), 1.4)
	ctx.tag(busoPill, "TarosButton")
	busoPill.MouseButton1Click:Connect(function() Remotes.getEvent("CombatAction"):FireServer({ action = "ToggleAura" }) end)
	r.busoPill = busoPill

	local instinctPill = mk("TextButton", rightTop, {
		Name = "ForesightPill",
		Position = UDim2.fromOffset(98, 0),
		Size = UDim2.fromOffset(94, 44),
		TextSize = 10,
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextStrokeTransparency = 1,
		Text = "[K] Foresight 4/4",
	})
	ctx.styleCorner(instinctPill, 10)
	ctx.styleStroke(instinctPill, Color3.fromRGB(82, 194, 216), 1.4)
	ctx.tag(instinctPill, "TarosButton")
	instinctPill.MouseButton1Click:Connect(function() Remotes.getEvent("CombatAction"):FireServer({ action = "ToggleInstinct" }) end)
	mk("UIPadding", instinctPill, { PaddingTop = UDim.new(0, 5) })
	r.instinctPill = instinctPill

	local pipContainer = mk("Frame", instinctPill, {
		Name = "ForesightPips",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -8),
		Size = UDim2.new(1, -12, 0, 6),
		BackgroundTransparency = 1,
		Active = false,
	})
	mk("UIListLayout", pipContainer, {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		Padding = UDim.new(0, 2),
	})
	uiExtras.foresightPipFrame = pipContainer
	table.clear(uiExtras.foresightPips)
	for i = 1, 8 do
		local pip = mk("Frame", pipContainer, {
			Name = "Pip_" .. tostring(i),
			Size = UDim2.fromOffset(7, 5),
			BackgroundColor3 = Color3.fromRGB(82, 204, 216),
			BorderSizePixel = 0,
			Active = false,
			Visible = i <= 4,
		})
		ctx.styleCorner(pip, 2)
		table.insert(uiExtras.foresightPips, pip)
	end
	local regenTrack = mk("Frame", instinctPill, {
		Name = "ForesightRegenTrack",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -3),
		Size = UDim2.new(1, -14, 0, 3),
		BackgroundColor3 = Color3.fromRGB(20, 24, 34),
		BorderSizePixel = 0,
		Active = false,
	})
	ctx.styleCorner(regenTrack, 2)
	local rFill = mk("Frame", regenTrack, {
		Name = "Fill",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(82, 204, 216),
		BorderSizePixel = 0,
		Active = false,
	})
	ctx.styleCorner(rFill, 2)
	uiExtras.foresightRegenFill = rFill
	uiExtras.foresightBreakCrack = mk("Frame", instinctPill, {
		Name = "ForesightBreakCrack",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(0.86, 0, 0, 2),
		Rotation = -18,
		BackgroundColor3 = Color3.fromRGB(214, 72, 76),
		BorderSizePixel = 0,
		Visible = false,
		Active = false,
		ZIndex = instinctPill.ZIndex + 2,
	})

	local aimBtn = mk("TextButton", rightTop, {
		Name = "AimBtn",
		Position = UDim2.fromOffset(146, 48),
		Size = UDim2.fromOffset(66, 44),
		TextSize = 11,
		TextStrokeTransparency = 1,
		Text = "AIM",
	})
	ctx.styleCorner(aimBtn, 10)
	ctx.styleStroke(aimBtn, Color3.fromRGB(68, 212, 118), 1.4)
	ctx.tag(aimBtn, "TarosBody")
	if d.hasStyleSheet() then
		d.styleSetClass(aimBtn, "TarosStateIdleGreen", AIM_CLASSES)
		d.styleSetInk(aimBtn, Color3.fromRGB(98, 214, 138))
	else
		aimBtn.BackgroundColor3 = Color3.fromRGB(28, 48, 34)
		aimBtn.TextColor3 = Color3.fromRGB(98, 214, 138)
	end
	aimBtn.MouseButton1Click:Connect(d.toggleCrosshair)
	r.aimBtn = aimBtn

	local desktopBeastBtn = mk("TextButton", rightTop, {
		Name = "DesktopBeastFormBtn",
		Position = UDim2.fromOffset(0, 96),
		Size = UDim2.fromOffset(212, 44),
		BackgroundColor3 = Color3.fromRGB(142, 74, 38),
		TextSize = 11,
		TextStrokeTransparency = 1,
		Text = "[Y] BEAST: BASE",
		Visible = false,
	})
	ctx.styleCorner(desktopBeastBtn, 10)
	ctx.styleStroke(desktopBeastBtn, Color3.fromRGB(214, 168, 78), 1.4)
	ctx.tag(desktopBeastBtn, "TarosBody")
	desktopBeastBtn.MouseButton1Click:Connect(function() Remotes.getEvent("FeatureAction"):FireServer({ action = "ToggleBeastForm" }) end)
	r.desktopBeastBtn = desktopBeastBtn

	local skillStackFrame = mk("Frame", screenGui, {
		Name = "SkillStackFrame",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -4, 0, 50),
		Size = UDim2.fromOffset(192, 92),
		BackgroundTransparency = 1,
	})
	r.skillStackFrame = skillStackFrame

	return r
end

return StatusBarsOverlayUI
