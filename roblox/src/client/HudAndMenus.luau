--!strict
-- Unified First Sea Sea Action RPG Mobile & Desktop UI/UX Coordinator Façade (< 650 LOC)
-- Delegates rendering to 10 modular roblox/src/client/Tabs/* modules with pure-token TarosStyleSheet tagging.
-- Preserves all public exports, ScreenGui/Modal/Button names, virtualized 20-row window pool,
-- ForesightPill pips/break/regen, UiBurstFx hooks, DeviceSafeInsets, and >= 44px ergonomic targets.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GamepadComfortConfig = require(Shared:WaitForChild("GamepadComfortConfig"))
local Islands = require(Shared:WaitForChild("Islands"))
local ProfileSchema = require(Shared:WaitForChild("ProfileSchema"))
local Remotes = require(Shared:WaitForChild("Remotes"))

local TarosStyleSheet = require(script.Parent:WaitForChild("TarosStyleSheet"))
local CooldownHUDController = require(script.Parent:WaitForChild("CooldownHUDController"))
local EasyGamepadUINavigator = require(script.Parent:WaitForChild("EasyGamepadUINavigator"))
local QuestAndApothecaryUI = require(script.Parent:WaitForChild("QuestAndApothecaryUI"))
local SocialAndCodexUI = require(script.Parent:WaitForChild("SocialAndCodexUI"))

local TabsFolder = script.Parent:WaitForChild("Tabs")
local HotbarAndBarsUI = require(TabsFolder:WaitForChild("HotbarAndBarsUI"))
local StatsTabUI = require(TabsFolder:WaitForChild("StatsTabUI"))
local InventoryBagTabUI = require(TabsFolder:WaitForChild("InventoryBagTabUI"))
local PathwayRankTabUI = require(TabsFolder:WaitForChild("PathwayRankTabUI"))
local TitlesTabUI = require(TabsFolder:WaitForChild("TitlesTabUI"))
local MarketShopTabUI = require(TabsFolder:WaitForChild("MarketShopTabUI"))
local AlliesAndTradeTabUI = require(TabsFolder:WaitForChild("AlliesAndTradeTabUI"))
local CodesAndSettingsTabUI = require(TabsFolder:WaitForChild("CodesAndSettingsTabUI"))
local BoatDealerModalUI = require(TabsFolder:WaitForChild("BoatDealerModalUI"))
local JourneyMapTabUI = require(TabsFolder:WaitForChild("JourneyMapTabUI"))

local HudAndMenus = {}

-- Shared Coordinator & Per-Tab Filter State
local latestState: any = nil
local latestClock: any = nil
local latestAllySync: any = { allies = {}, pendingInvites = {} }
local latestTradeSync: any = { active = false }
local latestDevArsenal: any = nil
local myTradeOffer: { string } = {}
local activeModalName: string? = nil
local activeModalMeta: any = nil
local lastRenderedModalName: string? = nil
local savedModalScrollY: { [string]: number } = {}
local menuDrawerOpen = false
local isNavalHelmSeated = false
local isAuthDevLocal = false
local mobileScale = 1.0
local fastMode = false
local uiTheme: string = ProfileSchema.DEFAULT_UI_THEME
local controllerSkillMode: GamepadComfortConfig.ControllerSkillMode = GamepadComfortConfig.DEFAULT_SKILL_MODE
local controllerAssistMode: GamepadComfortConfig.ControllerAssistMode = GamepadComfortConfig.DEFAULT_ASSIST_MODE
local hapticStrength = GamepadComfortConfig.DEFAULT_HAPTIC_STRENGTH
local gamepadHideMobile = false
local mobilePreviewOverride: boolean? = nil
local settingsLoadedFromServer = false
local controllerSettingsCb: ((string, string, number) -> ())? = nil
local repeatWindowActive = false
local repeatToken = 0
local lastRepeatQuestId: string? = nil
local compassTargetPos: Vector3? = nil
local compassTargetLabel: string? = nil
local activeBannerInviteUserId: number? = nil
local activeItemsTab = "Gear"
local itemsOwnedOnly = false
local titleSearchQuery = ""
local titleUnlockedOnly = false
local titleCategoryFilter = "All"
local activeBoatSeaFilter = 0

local MENU_TAB_ORDER = { "Stats", "Items", "Pathways", "Powers", "Titles", "JourneyMap", "Codes", "Allies", "Settings" }
local ITEMS_TAB_ORDER = { "Gear", "Alchemy", "Utility", "Wardrobe" }

local screenGui: ScreenGui
local uiScaleObj: UIScale
local modalBackdrop: Frame
local modalFrame: Frame
local modalTitle: TextLabel
local modalSub: TextLabel
local modalContent: Frame
local uiExtras: any = {
	uiBurst = require(script.Parent:WaitForChild("UiBurstFx")),
	foresightPipFrame = nil,
	foresightPips = {},
	foresightRegenFill = nil,
	foresightBreakCrack = nil,
	prevPotionReady = false,
	prevPathwayRank = nil,
}

local MATTE_MAX = 217 / 255
local function clampMatteInk(c: Color3): Color3 return Color3.new(math.min(c.R, MATTE_MAX), math.min(c.G, MATTE_MAX), math.min(c.B, MATTE_MAX)) end
local function styleCorner(inst: GuiObject, r: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r)
	c.Parent = inst
end
local function styleStroke(inst: GuiObject, col: Color3, t: number?)
	local s = Instance.new("UIStroke")
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Color = clampMatteInk(col)
	s.Thickness = t or 1.5
	s.Parent = inst
end
local function isTouchPreferred(): boolean
	local prefKnown, prefTouch = false, false
	pcall(function()
		local pref = (UserInputService :: any).PreferredInput
		if pref ~= nil then
			prefKnown = true
			if pref == (Enum :: any).PreferredInput.Touch then prefTouch = true end
		end
	end)
	return if prefKnown then prefTouch else UserInputService.TouchEnabled
end
local function isCompactLayout(): boolean
	if isTouchPreferred() then return true end
	local cam = Workspace.CurrentCamera
	return cam ~= nil and (cam.ViewportSize.X <= 960 or cam.ViewportSize.Y <= 520)
end
local function applyUiScale(newScale: number)
	mobileScale = math.clamp(newScale, 0.75, 1.25)
	if uiScaleObj then uiScaleObj.Scale = mobileScale end
	Players.LocalPlayer:SetAttribute("UiScale", mobileScale)
end
local function captureActiveModalScroll()
	local modalName = activeModalName
	if not modalContent or not modalName then return end
	local prevSc = modalContent:FindFirstChild("ModalScroller", true) or modalContent:FindFirstChildOfClass("ScrollingFrame")
	if prevSc and prevSc:IsA("ScrollingFrame") then savedModalScrollY[modalName] = prevSc.CanvasPosition.Y end
end
local function isModalTextBoxFocused(): boolean
	local ok, focused = pcall(function() return UserInputService:GetFocusedTextBox() end)
	return ok and focused ~= nil and modalContent ~= nil and focused:IsDescendantOf(modalContent)
end
local function clearChildren(c: Instance)
	for _, ch in ipairs(c:GetChildren()) do
		ch:Destroy()
	end
end

local function makeScroller(parent: Instance): ScrollingFrame
	local s = Instance.new("ScrollingFrame")
	s.Name = "ModalScroller"
	s.Size = UDim2.fromScale(1, 1)
	s.BackgroundTransparency = 1
	s.ScrollBarThickness = 6
	s.AutomaticCanvasSize = Enum.AutomaticSize.Y
	s.CanvasSize = UDim2.fromOffset(0, 0)
	s.Parent = parent
	local l = Instance.new("UIListLayout")
	l.Padding = UDim.new(0, 8)
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.Parent = s
	if parent == modalContent and activeModalName and lastRenderedModalName == activeModalName then
		local savedY = savedModalScrollY[activeModalName]
		if savedY and savedY > 0 then
			local keyCopy = activeModalName
			s.CanvasPosition = Vector2.new(0, savedY)
			task.defer(function()
				if s.Parent and activeModalName == keyCopy then s.CanvasPosition = Vector2.new(0, savedY) end
			end)
		end
	end
	return s
end

-- Windowed 20-row ScrollingFrame virtualization pool (keeps mobile RAM & layout time O(20))
function uiExtras.renderVirtualizedWindow(parent: Instance, name: string, items: { any }, rowHeight: number, gapY: number, viewportHeightPx: number, bindRow: (slotFrame: Frame, item: any, dataIndex: number) -> ()): ScrollingFrame
	local step, totalCount = rowHeight + gapY, #items
	local totalHeight = math.max(rowHeight, totalCount * step - gapY)
	local vf = Instance.new("ScrollingFrame")
	vf.Name = name
	vf.Size = UDim2.new(1, -6, 0, math.min(viewportHeightPx, math.max(rowHeight + 12, totalHeight + 8)))
	vf.BackgroundTransparency = 1
	vf.BorderSizePixel = 0
	vf.ScrollBarThickness = 6
	vf.ScrollingDirection = Enum.ScrollingDirection.Y
	vf.AutomaticCanvasSize = Enum.AutomaticSize.None
	vf.CanvasSize = UDim2.fromOffset(0, totalHeight + 8)
	vf.Parent = parent
	local poolCount = math.min(totalCount, 20)
	local slots: { { frame: Frame, boundIndex: number } } = {}
	for i = 1, poolCount do
		local slot = Instance.new("Frame")
		slot.Name = "VRow_" .. tostring(i)
		slot.Size = UDim2.new(1, -10, 0, rowHeight)
		slot.Position = UDim2.fromOffset(2, 0)
		slot.BackgroundTransparency = 1
		slot.BorderSizePixel = 0
		slot.Visible = false
		slot.Parent = vf
		table.insert(slots, { frame = slot, boundIndex = -1 })
	end
	local function refreshWindow()
		if not vf.Parent or poolCount == 0 then return end
		local firstIdx = math.clamp(math.floor(math.max(0, vf.CanvasPosition.Y) / step) + 1, 1, math.max(1, totalCount - poolCount + 1))
		for i = 1, poolCount do
			local rec, dIdx = slots[i], firstIdx + i - 1
			if dIdx >= 1 and dIdx <= totalCount then
				rec.frame.Visible = true
				rec.frame.Position = UDim2.fromOffset(2, (dIdx - 1) * step)
				if rec.boundIndex ~= dIdx then
					rec.boundIndex = dIdx
					clearChildren(rec.frame)
					bindRow(rec.frame, items[dIdx], dIdx)
				end
			else
				rec.frame.Visible = false
				rec.boundIndex = -1
			end
		end
	end
	vf:GetPropertyChangedSignal("CanvasPosition"):Connect(refreshWindow)
	refreshWindow()
	return vf
end

local ctx: any = {}

local function renderStationModal(name: string, meta: any)
	clearChildren(modalContent)
	local sc = makeScroller(modalContent)
	local p = latestState and latestState.profile
	if name == "QuestGiver" then
		QuestAndApothecaryUI.renderQuestGiverModal(sc, modalTitle, modalSub, meta, p, HudAndMenus.closeModal)
	elseif name == "PathwaySanctum" or name == "OrderMentor" then
		local m = meta or {}
		activeModalMeta = m
		QuestAndApothecaryUI.renderPathwaySanctumModal(sc, modalTitle, modalSub, m, p, function() renderStationModal(name, m) end)
	elseif name == "ApothecaryCauldron" then
		QuestAndApothecaryUI.renderApothecaryModal(sc, modalTitle, modalSub, p, function() renderStationModal(name, meta) end)
	elseif name == "SecretOrder" then
		SocialAndCodexUI.renderSecretOrderModal(sc, modalTitle, modalSub, p, HudAndMenus.closeModal)
	elseif name == "Codex" then
		SocialAndCodexUI.renderDiscoveryCodexModal(sc, modalTitle, modalSub, p, function()
			if activeModalName == "Codex" and modalBackdrop.Visible then
				captureActiveModalScroll()
				renderStationModal("Codex", activeModalMeta)
				lastRenderedModalName = "Codex"
			end
		end)
	elseif name == "BoatDealer" then
		BoatDealerModalUI.render(ctx, sc, meta)
	elseif name == "DevArsenal" then
		MarketShopTabUI.renderDevArsenal(ctx, sc)
	elseif name == "SwordSeller" then
		MarketShopTabUI.renderSwordSeller(ctx, sc, meta)
	elseif name == "HerbGacha" or name == "HerbTrader" or name == "FruitGacha" or name == "FruitTrader" then
		MarketShopTabUI.renderHerbTraderOrGacha(ctx, sc, name, meta)
	elseif name == "PathwayAwakener" then
		MarketShopTabUI.renderPathwayAwakener(ctx, sc, meta)
	elseif name == "BlackMarket" then
		MarketShopTabUI.renderBlackMarket(ctx, sc, meta)
	elseif name == "PhenomenonVault" then
		MarketShopTabUI.renderPhenomenonVault(ctx, sc, meta)
	elseif name == "Sea2FerrymanGate" then
		MarketShopTabUI.renderSea2Gate(ctx, sc)
	elseif name == "Sea2PreviewChamber" then
		MarketShopTabUI.renderSea2Preview(ctx, sc)
	elseif name == "CombatStyleTrainer" then
		MarketShopTabUI.renderCombatStyleTrainer(ctx, sc, meta)
	elseif name == "BlacksmithForge" then
		MarketShopTabUI.renderBlacksmithForge(ctx, sc)
	elseif name == "RaceAndArtifacts" then
		MarketShopTabUI.renderRaceAndArtifacts(ctx, sc)
	elseif name == "Settings" then
		CodesAndSettingsTabUI.renderSettings(ctx, sc)
	end
end

local function rerenderActiveModal()
	if not activeModalName then return end
	local nm = activeModalName
	if nm == "Stats" then
		StatsTabUI.render(ctx)
	elseif nm == "Items" then
		InventoryBagTabUI.render(ctx)
	elseif nm == "Pathways" then
		PathwayRankTabUI.render(ctx)
	elseif nm == "Titles" then
		TitlesTabUI.render(ctx)
	elseif nm == "Codes" then
		CodesAndSettingsTabUI.renderCodes(ctx)
	elseif nm == "JourneyMap" then
		JourneyMapTabUI.render(ctx)
	elseif nm == "Allies" then
		AlliesAndTradeTabUI.renderAllies(ctx)
	elseif nm == "TradingTable" then
		AlliesAndTradeTabUI.renderTradingTable(ctx)
	elseif nm == "Powers" then
		MarketShopTabUI.renderPowers(ctx)
	else
		renderStationModal(nm, activeModalMeta)
	end
end

local function wireCtx()
	ctx.styleCorner = styleCorner
	ctx.styleStroke = styleStroke
	ctx.clampMatteInk = clampMatteInk
	ctx.tag = TarosStyleSheet.tag
	ctx.clearChildren = clearChildren
	ctx.makeScroller = makeScroller
	ctx.renderVirtualizedWindow = uiExtras.renderVirtualizedWindow
	ctx.isTouchPreferred = isTouchPreferred
	ctx.isCompactLayout = isCompactLayout
	ctx.isAuthDev = function() return isAuthDevLocal end
	ctx.isMenuDrawerOpen = function() return menuDrawerOpen end
	ctx.isNavalHelmSeated = function() return isNavalHelmSeated end
	ctx.isRepeatQuestAvailable = HudAndMenus.isRepeatQuestAvailable
	ctx.isGamepadHideMobile = function() return gamepadHideMobile end
	ctx.getMobilePreviewOverride = function() return mobilePreviewOverride end
	ctx.getMobileClusterVisible = function()
		local r = HotbarAndBarsUI.getRefs()
		return r.mobileCluster ~= nil and r.mobileCluster.Visible == true
	end
	ctx.setMobilePreview = function(v: boolean)
		mobilePreviewOverride = v
		local r = HotbarAndBarsUI.getRefs()
		if r.mobileCluster then r.mobileCluster.Visible = v end
	end
	ctx.setMenuDrawerOpen = function(open: boolean)
		menuDrawerOpen = open
		local r = HotbarAndBarsUI.getRefs()
		if r.menuDrawer then r.menuDrawer.Visible = open end
		HotbarAndBarsUI.syncQuestCardVisibility(ctx)
	end
	ctx.toggleMenuDrawer = HudAndMenus.toggleMenuDrawer
	ctx.triggerRepeatQuest = HudAndMenus.triggerRepeatQuest
	ctx.openModal = HudAndMenus.openModal
	ctx.closeModal = HudAndMenus.closeModal
	ctx.rerenderCurrentModal = rerenderActiveModal
	ctx.resetModalScroll = function(nm: string) savedModalScrollY[nm] = 0 end
	ctx.getLatestState = function() return latestState end
	ctx.getLatestClock = function() return latestClock end
	ctx.getLatestAllySync = function() return latestAllySync end
	ctx.getLatestTradeSync = function() return latestTradeSync end
	ctx.setLatestTradeSync = function(v: any) latestTradeSync = v end
	ctx.getMyTradeOffer = function() return myTradeOffer end
	ctx.setMyTradeOffer = function(items: { string }) myTradeOffer = items end
	ctx.getLatestDevArsenal = function() return latestDevArsenal end
	ctx.getUiExtras = function() return uiExtras end
	ctx.getModalRefs = function()
		return {
			modalBackdrop = modalBackdrop,
			modalFrame = modalFrame,
			modalTitle = modalTitle,
			modalSub = modalSub,
			modalContent = modalContent,
			tradeInviteBanner = HotbarAndBarsUI.getRefs().tradeInviteBanner,
		}
	end
	ctx.getSettings = function()
		return {
			mobileScale = mobileScale,
			fastMode = fastMode,
			uiTheme = uiTheme,
			controllerSkillMode = controllerSkillMode,
			controllerAssistMode = controllerAssistMode,
			hapticStrength = hapticStrength,
		}
	end
	ctx.applyUiScale = applyUiScale
	ctx.setFastMode = function(v: boolean) fastMode = v end
	ctx.setUiTheme = function(t: string) uiTheme = t end
	ctx.setControllerSettings = function(sm: any, am: any, hs: number)
		controllerSkillMode = sm
		controllerAssistMode = am
		hapticStrength = hs
		local cb = controllerSettingsCb
		if cb then pcall(function() cb(sm, am, hs) end) end
	end
	ctx.getTabFilters = function()
		return {
			activeItemsTab = activeItemsTab,
			itemsOwnedOnly = itemsOwnedOnly,
			titleSearchQuery = titleSearchQuery,
			titleUnlockedOnly = titleUnlockedOnly,
			titleCategoryFilter = titleCategoryFilter,
			activeBoatSeaFilter = activeBoatSeaFilter,
		}
	end
	ctx.setActiveItemsTab = function(v: string) activeItemsTab = v end
	ctx.setItemsOwnedOnly = function(v: boolean) itemsOwnedOnly = v end
	ctx.setTitleSearchQuery = function(v: string) titleSearchQuery = v end
	ctx.setTitleUnlockedOnly = function(v: boolean) titleUnlockedOnly = v end
	ctx.setTitleCategoryFilter = function(v: string) titleCategoryFilter = v end
	ctx.setActiveBoatSeaFilter = function(v: number) activeBoatSeaFilter = v end
	ctx.acceptBannerTrade = function()
		local r = HotbarAndBarsUI.getRefs()
		if r.tradeInviteBanner then r.tradeInviteBanner.Visible = false end
		if activeBannerInviteUserId then
			myTradeOffer = {}
			Remotes.getEvent("TradeAction"):FireServer({ action = "AcceptInvite", partnerUserId = activeBannerInviteUserId })
		end
	end
	ctx.declineBannerTrade = function()
		local r = HotbarAndBarsUI.getRefs()
		if r.tradeInviteBanner then r.tradeInviteBanner.Visible = false end
		local uid = activeBannerInviteUserId
		activeBannerInviteUserId = nil
		latestTradeSync = { active = false }
		if uid then Remotes.getEvent("TradeAction"):FireServer({ action = "DeclineInvite", partnerUserId = uid }) end
	end
	ctx.addHeader = function(parent: Instance, text: string, color: Color3?, height: number?): TextLabel
		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.new(1, -8, 0, height or 22)
		lbl.BackgroundTransparency = 1
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.TextTruncate = Enum.TextTruncate.AtEnd
		lbl.TextSize = 12
		lbl.TextStrokeTransparency = 1
		lbl.Text = text
		lbl.Parent = parent
		TarosStyleSheet.tag(lbl, "TarosTitle")
		if color then TarosStyleSheet.setSemanticInk(lbl, clampMatteInk(color)) end
		return lbl
	end
	ctx.addLabel = function(parent: Instance, text: string, height: number?, className: string?): TextLabel
		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.new(1, -8, 0, height or 28)
		lbl.BackgroundTransparency = 1
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.TextWrapped = true
		lbl.TextSize = 11
		lbl.TextStrokeTransparency = 1
		lbl.Text = text
		lbl.Parent = parent
		TarosStyleSheet.tag(lbl, className or "TarosCaption")
		return lbl
	end
	ctx.addRowCard = function(parent: Instance, height: number, strokeCol: Color3?): Frame
		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, -8, 0, height)
		row.Parent = parent
		styleCorner(row, 6)
		styleStroke(row, strokeCol or Color3.fromRGB(72, 82, 106), 1.2)
		TarosStyleSheet.tag(row, "TarosCard")
		return row
	end
	ctx.addButton = function(parent: Instance, text: string, height: number?, className: string?, onClick: (() -> ())?, _bgOverride: Color3?, strokeCol: Color3?): TextButton
		local btn = Instance.new("TextButton")
		btn.Size = UDim2.new(1, -8, 0, math.max(44, height or 44))
		btn.TextSize = 12
		btn.TextWrapped = true
		btn.TextStrokeTransparency = 1
		btn.Text = text
		btn.Parent = parent
		styleCorner(btn, 6)
		styleStroke(btn, strokeCol or Color3.fromRGB(72, 82, 106), 1.2)
		TarosStyleSheet.tag(btn, className or "TarosButton")
		if onClick then btn.MouseButton1Click:Connect(onClick) end
		return btn
	end
end

-- PUBLIC API (100% Backward Compatible)
function HudAndMenus.openModal(name: string, meta: any?)
	if name == "SetHomePoint" and meta and meta.islandId then
		Remotes.getEvent("HarborAction"):FireServer({ action = "SetHomePoint", islandId = meta.islandId })
		return
	elseif name == "PathwayEraser" then
		Remotes.getEvent("PathwayAction"):FireServer({ action = "ErasePathway" })
		return
	elseif name == "FruitEraser" then
		Remotes.getEvent("FruitAction"):FireServer({ action = "EraseFruit" })
		return
	elseif name == "StatRefund" then
		Remotes.getEvent("StatAction"):FireServer({ action = "Refund" })
		return
	elseif name == "PathwayGacha" then
		name = "PathwaySanctum"
	elseif name == "TitleSpecialist" then
		name = "Titles"
	end

	if activeModalName == name and modalBackdrop.Visible then
		HudAndMenus.closeModal()
		return
	end
	if lastRenderedModalName ~= name then savedModalScrollY[name] = 0 end
	activeModalName = name
	activeModalMeta = meta or {}
	modalBackdrop.Visible = true
	pcall(function()
		local pg = Players.LocalPlayer and Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
		local menuCtx = pg and pg:FindFirstChild("TarosInputContexts") and (pg:FindFirstChild("TarosInputContexts") :: Instance):FindFirstChild("MenuInputContext") :: any
		if menuCtx then menuCtx.Enabled = true end
	end)
	if name == "Allies" then
		Remotes.getEvent("AllyAction"):FireServer({ action = "Refresh" })
	elseif name == "TradingTable" then
		local r = HotbarAndBarsUI.getRefs()
		if r.tradeInviteBanner then r.tradeInviteBanner.Visible = false end
		Remotes.getEvent("TradeAction"):FireServer({ action = "Open" })
	end
	rerenderActiveModal()
	lastRenderedModalName = name
	EasyGamepadUINavigator.onModalOpened(name, modalFrame, modalContent:FindFirstChildOfClass("ScrollingFrame"))
end

function HudAndMenus.closeModal()
	QuestAndApothecaryUI.stopVialSpin()
	activeModalName = nil
	activeModalMeta = nil
	lastRenderedModalName = nil
	if modalBackdrop then modalBackdrop.Visible = false end
	EasyGamepadUINavigator.onModalClosed()
	pcall(function()
		local pg = Players.LocalPlayer and Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
		local menuCtx = pg and pg:FindFirstChild("TarosInputContexts") and (pg:FindFirstChild("TarosInputContexts") :: Instance):FindFirstChild("MenuInputContext") :: any
		if menuCtx then menuCtx.Enabled = false end
	end)
end

function HudAndMenus.setControllerSettingsCallback(fn: (string, string, number) -> ()) controllerSettingsCb = fn end
function HudAndMenus.setGamepadSkillHudVisible(gamepadActive: boolean)
	gamepadHideMobile = gamepadActive == true
	local r = HotbarAndBarsUI.getRefs()
	if r.mobileCluster then r.mobileCluster.Visible = if gamepadHideMobile then false elseif mobilePreviewOverride ~= nil then (mobilePreviewOverride == true) else isTouchPreferred() end
end
function HudAndMenus.cycleMenuTab(dir: number)
	if not activeModalName then
		HudAndMenus.openModal(MENU_TAB_ORDER[1])
		return
	end
	local curIdx = 1
	for i, nm in ipairs(MENU_TAB_ORDER) do
		if nm == activeModalName then
			curIdx = i
			break
		end
	end
	HudAndMenus.openModal(MENU_TAB_ORDER[((curIdx - 1 + (if dir >= 0 then 1 else -1)) % #MENU_TAB_ORDER) + 1])
end
function HudAndMenus.cycleModalSubTab(dir: number)
	local step = if dir >= 0 then 1 else -1
	if activeModalName == "Items" then
		local curIdx = 1
		for i, id in ipairs(ITEMS_TAB_ORDER) do
			if id == activeItemsTab then
				curIdx = i
				break
			end
		end
		activeItemsTab = ITEMS_TAB_ORDER[((curIdx - 1 + step) % #ITEMS_TAB_ORDER) + 1]
		savedModalScrollY["Items"] = 0
		InventoryBagTabUI.render(ctx)
	elseif activeModalName == "BoatDealer" then
		activeBoatSeaFilter = (activeBoatSeaFilter + step) % 3
		savedModalScrollY["BoatDealer"] = 0
		renderStationModal("BoatDealer", activeModalMeta)
	end
end
function HudAndMenus.isRepeatQuestAvailable(): boolean return repeatWindowActive == true and lastRepeatQuestId ~= nil and lastRepeatQuestId ~= "" end
function HudAndMenus.triggerRepeatQuest(): boolean
	if not HudAndMenus.isRepeatQuestAvailable() then return false end
	local qid = lastRepeatQuestId
	repeatWindowActive = false
	HotbarAndBarsUI.syncQuestCardVisibility(ctx)
	Remotes.getEvent("QuestAction"):FireServer({ action = "Repeat", questId = qid })
	return true
end
function HudAndMenus.toggleMenuDrawer()
	menuDrawerOpen = not menuDrawerOpen
	local r = HotbarAndBarsUI.getRefs()
	if r.menuDrawer then r.menuDrawer.Visible = menuDrawerOpen end
	HotbarAndBarsUI.syncQuestCardVisibility(ctx)
end
function HudAndMenus.getCurrentSkillSlots() return HotbarAndBarsUI.getCurrentSkillSlots() end
function HudAndMenus.refreshSocialCodexModal()
	if modalBackdrop and modalBackdrop.Visible and (activeModalName == "SecretOrder" or activeModalName == "Codex") and not isModalTextBoxFocused() then
		captureActiveModalScroll()
		renderStationModal(activeModalName, activeModalMeta)
		lastRenderedModalName = activeModalName
	end
end
function HudAndMenus.isModalOpen(): boolean return modalBackdrop ~= nil and modalBackdrop.Visible end
function HudAndMenus.isCrosshairEnabled(): boolean return HotbarAndBarsUI.isCrosshairEnabled() end
function HudAndMenus.setBufferedCounterKey(key: string?, stunDuration: number?) HotbarAndBarsUI.setBufferedCounterState(key, stunDuration) end
function HudAndMenus.updateDevArsenal(snap: any)
	latestDevArsenal = snap
	CooldownHUDController.updateDevState(snap)
	if typeof(snap) == "table" and snap.authorized == true then
		isAuthDevLocal = true
		local r = HotbarAndBarsUI.getRefs()
		if r.devArsenalBtn then r.devArsenalBtn.Visible = true end
		HotbarAndBarsUI.syncQuestCardVisibility(ctx)
	end
	if modalBackdrop and modalBackdrop.Visible and activeModalName == "DevArsenal" then
		captureActiveModalScroll()
		renderStationModal("DevArsenal", activeModalMeta)
		lastRenderedModalName = "DevArsenal"
	end
end
function HudAndMenus.updateClock(snap: any)
	latestClock = snap
	HotbarAndBarsUI.updateClock(snap)
end
function HudAndMenus.updateBoss(payload: any) HotbarAndBarsUI.updateBoss(payload) end
function HudAndMenus.showToast(text: string, color: Color3?) HotbarAndBarsUI.showToast(ctx, text, color) end

function HudAndMenus.updateState(state: any)
	latestState = state
	if not screenGui or typeof(state) ~= "table" or typeof(state.profile) ~= "table" then return end
	local p = state.profile
	if typeof(state.isAuthorizedDev) == "boolean" then isAuthDevLocal = state.isAuthorizedDev end
	HotbarAndBarsUI.updateState(ctx, state)
	if not settingsLoadedFromServer then
		settingsLoadedFromServer = true
		local srvScale = tonumber(state.mobileUiScale) or tonumber(p.mobileUiScale)
		if srvScale then applyUiScale(srvScale) end
		if typeof(state.fastMode) == "boolean" then
			fastMode = state.fastMode
		elseif typeof(p.fastMode) == "boolean" then
			fastMode = p.fastMode
		end
		local srvTheme = if typeof(state.uiTheme) == "string" then state.uiTheme elseif typeof(p.uiTheme) == "string" then p.uiTheme else nil
		if srvTheme then
			uiTheme = ProfileSchema.sanitizeUiTheme(srvTheme)
			TarosStyleSheet.applyTheme(TarosStyleSheet.getBaseSheet(), uiTheme)
		end
		controllerSkillMode = GamepadComfortConfig.sanitizeSkillMode(if state.controllerSkillMode ~= nil then state.controllerSkillMode else p.controllerSkillMode)
		controllerAssistMode = GamepadComfortConfig.sanitizeAssistMode(if state.controllerAssistMode ~= nil then state.controllerAssistMode else p.controllerAssistMode)
		hapticStrength = GamepadComfortConfig.sanitizeHapticStrength(if state.hapticStrength ~= nil then state.hapticStrength else p.hapticStrength)
		local cb = controllerSettingsCb
		if cb then pcall(function() cb(controllerSkillMode, controllerAssistMode, hapticStrength) end) end
	end
	if modalBackdrop.Visible and activeModalName and activeModalName ~= "Codes" and activeModalName ~= "Settings" and not isModalTextBoxFocused() then
		captureActiveModalScroll()
		rerenderActiveModal()
		lastRenderedModalName = activeModalName
	end
end

local function extractIncomingInvite(payload: any): { userId: number, name: string }?
	if typeof(payload) ~= "table" then return nil end
	local raw: any = payload.incomingInvite or payload.pendingInvite
	if not raw and typeof(payload.incomingInvites) == "table" and #payload.incomingInvites > 0 then raw = payload.incomingInvites[1] end
	if not raw and typeof(payload.pendingInvites) == "table" and #payload.pendingInvites > 0 then raw = payload.pendingInvites[1] end
	if typeof(raw) ~= "table" then return nil end
	local uid = tonumber(raw.fromUserId) or tonumber(raw.userId)
	return if uid then { userId = uid, name = tostring(raw.fromName or raw.name or "Player") } else nil
end

function HudAndMenus.init()
	wireCtx()
	local player = Players.LocalPlayer
	local playerGui = player:WaitForChild("PlayerGui")
	local old = playerGui:FindFirstChild("TarosHud")
	if old then old:Destroy() end
	screenGui = Instance.new("ScreenGui")
	screenGui.Name = "TarosHud"
	screenGui.ResetOnSpawn = false
	screenGui.IgnoreGuiInset = false
	screenGui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	screenGui.Enabled = (player:GetAttribute("BootScreenActive") ~= true)
	screenGui.Parent = playerGui
	player:GetAttributeChangedSignal("BootScreenActive"):Connect(function()
		if screenGui then screenGui.Enabled = (player:GetAttribute("BootScreenActive") ~= true) end
	end)

	local baseSheet = TarosStyleSheet.attach(screenGui)
	CooldownHUDController.init(screenGui)
	uiScaleObj = Instance.new("UIScale")
	uiScaleObj.Name = "TarosHudScale"
	uiScaleObj.Scale = 1.0
	uiScaleObj.Parent = screenGui
	applyUiScale(tonumber(player:GetAttribute("UiScale")) or mobileScale)
	player:GetAttributeChangedSignal("UiScale"):Connect(function()
		local attr = tonumber(player:GetAttribute("UiScale"))
		if attr then
			mobileScale = math.clamp(attr, 0.75, 1.25)
			if uiScaleObj then uiScaleObj.Scale = mobileScale end
		end
	end)
	isNavalHelmSeated = player:GetAttribute("NavalHelmSeated") == true
	player:GetAttributeChangedSignal("NavalHelmSeated"):Connect(function()
		isNavalHelmSeated = player:GetAttribute("NavalHelmSeated") == true
		HotbarAndBarsUI.syncQuestCardVisibility(ctx)
	end)

	QuestAndApothecaryUI.init()
	QuestAndApothecaryUI.bindCallbacks(function(questId: string, title: string, durationSec: number)
		repeatToken += 1
		local myTok = repeatToken
		lastRepeatQuestId = questId
		repeatWindowActive = true
		local r = HotbarAndBarsUI.getRefs()
		if r.questRepeatBtn then r.questRepeatBtn.Text = string.format("[REPEAT] %s", title) end
		HotbarAndBarsUI.syncQuestCardVisibility(ctx)
		task.delay(math.max(1, durationSec), function()
			if repeatToken == myTok then
				repeatWindowActive = false
				HotbarAndBarsUI.syncQuestCardVisibility(ctx)
			end
		end)
	end, function(targetPos: Vector3?, label: string?)
		compassTargetPos = targetPos
		compassTargetLabel = label
	end, function(text: string, color: Color3) HudAndMenus.showToast(text, color) end)

	HotbarAndBarsUI.build(ctx, screenGui)

	modalBackdrop = Instance.new("Frame")
	modalBackdrop.Name = "ModalBackdrop"
	modalBackdrop.Size = UDim2.fromScale(1, 1)
	modalBackdrop.BackgroundTransparency = 0.42
	modalBackdrop.Visible = false
	modalBackdrop.ZIndex = 20
	modalBackdrop.Parent = screenGui
	TarosStyleSheet.tag(modalBackdrop, "TarosBackdropScrim")
	modalFrame = Instance.new("Frame")
	modalFrame.Name = "ModalFrame"
	modalFrame.AnchorPoint = Vector2.new(0.5, 0.5)
	modalFrame.Position = UDim2.fromScale(0.5, 0.5)
	modalFrame.Size = UDim2.fromScale(0.86, 0.80)
	modalFrame.ZIndex = 21
	modalFrame.Parent = modalBackdrop
	styleCorner(modalFrame, 12)
	styleStroke(modalFrame, Color3.fromRGB(214, 174, 48), 2)
	TarosStyleSheet.tag(modalFrame, "TarosSurface")
	TarosStyleSheet.tag(modalFrame, "TarosPanel")
	TarosStyleSheet.tag(modalFrame, "TarosAccentStroke")
	local mLim = Instance.new("UISizeConstraint")
	mLim.MinSize = Vector2.new(320, 256)
	mLim.MaxSize = Vector2.new(820, 520)
	mLim.Parent = modalFrame
	local mAsp = Instance.new("UIAspectRatioConstraint")
	mAsp.AspectRatio = 1.59
	mAsp.DominantAxis = Enum.DominantAxis.Width
	mAsp.AspectType = Enum.AspectType.FitWithinMaxSize
	mAsp.Parent = modalFrame
	modalTitle = Instance.new("TextLabel")
	modalTitle.Name = "ModalTitle"
	modalTitle.Position = UDim2.fromOffset(16, 10)
	modalTitle.Size = UDim2.new(1, -76, 0, 26)
	modalTitle.BackgroundTransparency = 1
	modalTitle.TextXAlignment = Enum.TextXAlignment.Left
	modalTitle.TextTruncate = Enum.TextTruncate.AtEnd
	modalTitle.TextSize = 16
	modalTitle.TextStrokeTransparency = 1
	modalTitle.ZIndex = 22
	modalTitle.Parent = modalFrame
	TarosStyleSheet.tag(modalTitle, "TarosModalTitle")
	TarosStyleSheet.tag(modalTitle, "TarosTitle")
	modalSub = Instance.new("TextLabel")
	modalSub.Name = "ModalSub"
	modalSub.Position = UDim2.fromOffset(16, 36)
	modalSub.Size = UDim2.new(1, -76, 0, 22)
	modalSub.BackgroundTransparency = 1
	modalSub.TextXAlignment = Enum.TextXAlignment.Left
	modalSub.TextTruncate = Enum.TextTruncate.AtEnd
	modalSub.TextSize = 11
	modalSub.TextStrokeTransparency = 1
	modalSub.ZIndex = 22
	modalSub.Parent = modalFrame
	TarosStyleSheet.tag(modalSub, "TarosCaption")
	local closeBtn = Instance.new("TextButton")
	closeBtn.Name = "ModalCloseBtn"
	closeBtn.Size = UDim2.fromOffset(44, 44)
	closeBtn.Position = UDim2.new(1, -52, 0, 8)
	closeBtn.TextSize = 16
	closeBtn.TextStrokeTransparency = 1
	closeBtn.Text = "X"
	closeBtn.ZIndex = 22
	closeBtn.Parent = modalFrame
	styleCorner(closeBtn, 6)
	styleStroke(closeBtn, Color3.fromRGB(204, 86, 94), 1.2)
	TarosStyleSheet.tag(closeBtn, "TarosButtonDanger")
	closeBtn.MouseButton1Click:Connect(HudAndMenus.closeModal)
	modalContent = Instance.new("Frame")
	modalContent.Name = "ModalContent"
	modalContent.Position = UDim2.fromOffset(14, 62)
	modalContent.Size = UDim2.new(1, -28, 1, -74)
	modalContent.BackgroundTransparency = 1
	modalContent.ZIndex = 22
	modalContent.Parent = modalFrame

	HotbarAndBarsUI.applyResponsiveLayout(ctx)
	TarosStyleSheet.applyTheme(baseSheet, uiTheme)

	Remotes.getEvent("LiveOpsSync").OnClientEvent:Connect(function(payload: any)
		if typeof(payload) == "table" and payload.maintenanceDrainActive == true then
			HudAndMenus.showToast(if typeof(payload.maintenanceMessage) == "string" and payload.maintenanceMessage ~= "" then payload.maintenanceMessage else "SERVER MAINTENANCE DRAIN: Saving all profiles...", Color3.fromRGB(214, 162, 72))
		end
	end)
	local cam = Workspace.CurrentCamera
	if cam then cam:GetPropertyChangedSignal("ViewportSize"):Connect(function() HotbarAndBarsUI.applyResponsiveLayout(ctx) end) end
	pcall(function()
		UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(function() HotbarAndBarsUI.applyResponsiveLayout(ctx) end)
	end)

	Remotes.getEvent("CombatFeedback").OnClientEvent:Connect(function(payload: any)
		if typeof(payload) ~= "table" then return end
		local kind = payload.kind
		if kind == "BufferedStun" or kind == "CounterQueued" or kind == "Stun" or kind == "BufferedCounter" or (typeof(payload.bufferedCounterKey) == "string" and payload.bufferedCounterKey ~= "") then
			local targetUid = tonumber(payload.targetUserId) or tonumber(payload.userId)
			if not targetUid or targetUid == player.UserId then
				HotbarAndBarsUI.setBufferedCounterState(payload.bufferedCounterKey or payload.skillKey or payload.key, tonumber(payload.duration) or 1.75)
				local r = HotbarAndBarsUI.getRefs()
				if r.skillStackFrame and r.skillStackFrame.Parent then uiExtras.uiBurst.playPowerBombSlash(r.skillStackFrame) end
			end
		end
	end)
	Remotes.getEvent("AllySync").OnClientEvent:Connect(function(payload: any)
		if typeof(payload) == "table" then
			latestAllySync = payload
			if modalBackdrop.Visible and activeModalName == "Allies" then
				captureActiveModalScroll()
				AlliesAndTradeTabUI.renderAllies(ctx)
				lastRenderedModalName = "Allies"
			end
		end
	end)
	Remotes.getEvent("TradeSync").OnClientEvent:Connect(function(payload: any)
		if typeof(payload) ~= "table" then return end
		latestTradeSync = payload
		local r = HotbarAndBarsUI.getRefs()
		if payload.active then
			if r.tradeInviteBanner then r.tradeInviteBanner.Visible = false end
			activeBannerInviteUserId = nil
			if typeof(payload.myOffer) == "table" then myTradeOffer = payload.myOffer end
			if modalBackdrop.Visible and activeModalName == "TradingTable" then
				captureActiveModalScroll()
				AlliesAndTradeTabUI.renderTradingTable(ctx)
				lastRenderedModalName = "TradingTable"
			elseif not modalBackdrop.Visible then
				HudAndMenus.openModal("TradingTable")
			end
		else
			myTradeOffer = {}
			local incoming = extractIncomingInvite(payload)
			if incoming then
				activeBannerInviteUserId = incoming.userId
				if r.tradeInviteLabel then r.tradeInviteLabel.Text = string.format("Trade Invite: %s", incoming.name) end
				if r.tradeInviteBanner then r.tradeInviteBanner.Visible = not (modalBackdrop.Visible and activeModalName == "TradingTable") end
			else
				activeBannerInviteUserId = nil
				if r.tradeInviteBanner then r.tradeInviteBanner.Visible = false end
			end
			if modalBackdrop.Visible and activeModalName == "TradingTable" then
				captureActiveModalScroll()
				AlliesAndTradeTabUI.renderTradingTable(ctx)
				lastRenderedModalName = "TradingTable"
			end
		end
	end)

	local function hookAirStep(char: Model?)
		if not char or not char.Parent then return end
		local hum = char:FindFirstChildOfClass("Humanoid") or (char:WaitForChild("Humanoid", 5) :: Humanoid?)
		if not hum or hum.Health <= 0 then return end
		hum.StateChanged:Connect(function(_old, ns)
			if ns == Enum.HumanoidStateType.Landed or ns == Enum.HumanoidStateType.Running or ns == Enum.HumanoidStateType.RunningNoPhysics or ns == Enum.HumanoidStateType.Swimming then HotbarAndBarsUI.resetMobileAirJumps() end
		end)
	end
	if player.Character and player.Character.Parent then task.spawn(hookAirStep, player.Character) end
	player.CharacterAdded:Connect(function(newChar: Model)
		task.defer(function()
			if newChar.Parent and player.Character == newChar then hookAirStep(newChar) end
		end)
	end)

	task.spawn(function()
		while screenGui and screenGui.Parent do
			task.wait(0.4)
			local ch = player.Character
			local hrp = if ch then ch:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
			local r = HotbarAndBarsUI.getRefs()
			local banner = r.islandBanner :: TextLabel?
			if hrp and banner then
				local isl = Islands.getNearestIsland(hrp.Position)
				local txt = string.format("#%d %s (Lv %d-%d)", isl.index, isl.name, isl.minLevel, isl.maxLevel)
				local tPos, tLbl = compassTargetPos, compassTargetLabel
				if tPos and tLbl then
					txt ..= string.format(" · -> %s (%dst)", tLbl, math.floor((tPos - hrp.Position).Magnitude))
				end
				banner.Text = txt
				TarosStyleSheet.setSemanticInk(banner, clampMatteInk(isl.accentColor))
			end
		end
	end)
end

return HudAndMenus
