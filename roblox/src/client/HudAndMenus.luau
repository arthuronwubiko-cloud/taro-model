--!strict
-- Unified First Sea Blox-Fruits-Style Mobile & Desktop UI/UX Controller
--   * Clean 4-Slot Isolated Hotbar ([1: Melee], [2: 1 Fruit], [3: Sword/Gun/100 V| Tingen Grapple], [4: 1 Pathway])
--   * Stacked Green Health, Single Blue Energy, Level EXP & Active Tool Mastery Bars + Diamond Level Badge
--   * Verits (V|) & Tarots (T) & Aura Counters + Active Quest Card + Collapsible Left Menu Drawer
--   * Right-Side Contextual Skill Stack (Z-G / Z-X), Haki Side-Pills (Buso J / Instinct K), Green Crosshair Toggle
--   * Modals: 10-Stat (9 Pts/Lv), Items/Fruit Bag, Single-Pathway Sacred Tree, Dynamic 156-Title Vault, Codes, JourneyMap,
--             Boat Dealer (14 Vessels), Quest Giver, Sword Seller (+ 100 V| Grapple), Fruit/Pathway Gacha, Settings (UI Scale + Fast Mode)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CombatConfig = require(Shared:WaitForChild("CombatConfig"))
local CombatStyleRegistry = require(Shared:WaitForChild("CombatStyleRegistry"))
local Islands = require(Shared:WaitForChild("Islands"))
local NavalVesselRegistry = require(Shared:WaitForChild("NavalVesselRegistry"))
local MasteryConfig = require(Shared:WaitForChild("MasteryConfig"))
local MobScalingFormula = require(Shared:WaitForChild("MobScalingFormula"))
local StatConfig = require(Shared:WaitForChild("StatConfig"))
local AccessoriesAndPassives = require(Shared:WaitForChild("AccessoriesAndPassives"))
local BossAccessoryRegistry = require(Shared:WaitForChild("BossAccessoryRegistry"))
local ItemEffectCatalog = require(Shared:WaitForChild("ItemEffectCatalog"))
local WeaponsCatalog = require(Shared:WaitForChild("WeaponsCatalog"))
local TingenHarborGrapple = require(Shared:WaitForChild("TingenHarborGrapple"))
local TitleRegistry = require(Shared:WaitForChild("TitleRegistry"))
local Fruits = Shared:WaitForChild("Fruits")
local DevilFruitRegistry = require(Fruits:WaitForChild("DevilFruitRegistry"))
local PathwaysFolder = Shared:WaitForChild("Pathways")
local PathwayRegistry = require(PathwaysFolder:WaitForChild("PathwayRegistry"))
local ProfileSchema_v2 = require(Shared:WaitForChild("ProfileSchema_v2"))
local PathwaySanctumConfig = require(Shared:WaitForChild("PathwaySanctumConfig"))
local PotionRegistry = require(Shared:WaitForChild("PotionRegistry"))
local RaceRegistry = require(Shared:WaitForChild("RaceRegistry"))
local SealedArtifactRegistry = require(Shared:WaitForChild("SealedArtifactRegistry"))
local QuestGiverAtlas = require(Shared:WaitForChild("QuestGiverAtlas"))
local CooldownConfig = require(Shared:WaitForChild("CooldownConfig"))
local DevArsenalConfig = require(Shared:WaitForChild("DevArsenalConfig"))
local GamepadComfortConfig = require(Shared:WaitForChild("GamepadComfortConfig"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local TarosStyleSheet = require(script.Parent:WaitForChild("TarosStyleSheet"))
local CooldownHUDController = require(script.Parent:WaitForChild("CooldownHUDController"))
local EasyGamepadUINavigator = require(script.Parent:WaitForChild("EasyGamepadUINavigator"))
local ItemTooltipComponent = require(script.Parent:WaitForChild("ItemTooltipComponent"))
local QuestAndApothecaryUI = require(script.Parent:WaitForChild("QuestAndApothecaryUI"))
local SocialAndCodexUI = require(script.Parent:WaitForChild("SocialAndCodexUI"))

local HudAndMenus = {}

local latestState: any = nil
local latestClock: any = nil
local latestAllySync: any = { allies = {}, pendingInvites = {} }
local latestTradeSync: any = { active = false }
local myTradeOffer: { string } = {}
local activeModalName: string? = nil
local activeModalMeta: any = nil
local menuDrawerOpen = false
local crosshairEnabled = false
local mobileScale = 1.0
local fastMode = false
local uiTheme: string = ProfileSchema_v2.DEFAULT_UI_THEME
local controllerSkillMode: GamepadComfortConfig.ControllerSkillMode = GamepadComfortConfig.DEFAULT_SKILL_MODE
local controllerAssistMode: GamepadComfortConfig.ControllerAssistMode = GamepadComfortConfig.DEFAULT_ASSIST_MODE
local hapticStrength = GamepadComfortConfig.DEFAULT_HAPTIC_STRENGTH
local gamepadHideMobile = false
local controllerSettingsCb: ((string, string, number) -> ())? = nil
local latestSkillDescriptors: { { key: string, name: string, skillUid: string?, locked: boolean? } } = {}
local MENU_TAB_ORDER = { "Stats", "Items", "Pathways", "Powers", "Titles", "JourneyMap", "Codes", "Allies", "Settings" }
local ITEMS_TAB_ORDER = { "Gear", "Alchemy", "Utility", "Wardrobe" }
local settingsLoadedFromServer = false
local mobileSprintOn = false
local zoanFormOn = false
local zoanFormName = "Base"
local localEnergy = 100
local mobileBlockHeld = false
local hasActiveQuest = false
local lastSkillSig = ""
local isNavalHelmSeated = false
local activeItemsTab: string = "Gear" -- "Gear" | "Alchemy" | "Utility" | "Wardrobe"
local itemsOwnedOnly = false
local titleSearchQuery = ""
local titleUnlockedOnly = false
local titleCategoryFilter = "All"
local activeBoatSeaFilter = 0 -- 0 = ALL (14), 1 = SEA 1 (9), 2 = SEA 2/3 (5)
local mobilePreviewOverride: boolean? = nil

local function getGrappleController(): any
	local mod = script.Parent and script.Parent:FindFirstChild("GrappleController")
	if not mod then return nil end
	local ok, ctrl = pcall(require, mod)
	return if ok then ctrl else nil
end

local function getVfxController(): any
	local mod = script.Parent and script.Parent:FindFirstChild("VfxController")
	if not mod then return nil end
	local ok, ctrl = pcall(require, mod)
	return if ok then ctrl else nil
end

-- Deterministic 4-hour LCG Fruit Stock fallback (synced with os.time() 4h window)
local function getFourHourFruitStock(): { any }
	local playable = DevilFruitRegistry.PLAYABLE
	if not playable or #playable == 0 then return {} end
	local bucket = math.floor(os.time() / 14400)
	local seed = (bucket * 1103515245 + 12345) % 2147483648
	local picked: { any } = {}
	local seen: { [string]: boolean } = {}
	local targetCount = math.min(6, #playable)
	local guard = 0
	while #picked < targetCount and guard < 80 do
		guard += 1
		seed = (seed * 1103515245 + 12345) % 2147483648
		local idx = (seed % #playable) + 1
		local f = playable[idx]
		if f and not seen[f.id] then
			seen[f.id] = true
			table.insert(picked, f)
		end
	end
	return picked
end

-- Stun / buffered counter queue state (1.75s stun cyan #00E5FF flash)
local localStunUntil = 0
local bufferedCounterKey: string? = nil
local stunResetToken = 0
local skillButtonsByKey: { [string]: TextButton } = {}
local skillBaseTextByKey: { [string]: string } = {}

-- Mobile Geppo air-jump tracking
local mobileAirJumpsUsed = 0
local mobileLastAirJump = 0
local MAX_MOBILE_AIR_JUMPS = 6
local mobileLastDodge = 0

-- UI References
local screenGui: ScreenGui
local uiScaleObj: UIScale
local islandBanner: TextLabel
local clockBanner: TextLabel
local bossFrame: Frame
local bossSizeLimit: UISizeConstraint
local bossTitle: TextLabel
local bossHpFill: Frame
local bossHpText: TextLabel
local toastLabel: TextLabel
local crosshairFrame: Frame
local tradeInviteBanner: Frame
local tradeInviteLabel: TextLabel

-- Left-Edge & Bottom-Center Refs
local leftCol: Frame
local currencyCard: Frame
local menuToggleBtn: TextButton
local veritsLabel: TextLabel
local tarotsLabel: TextLabel
local auraLabel: TextLabel
local levelValueLabel: TextLabel
local diamondBadge: Frame
local bottomCenter: Frame
local bcLimit: UISizeConstraint
local barsArea: Frame
local hpBgFrame: Frame
local energyBgFrame: Frame
local xpBgFrame: Frame
local masteryBgFrame: Frame
local hotbarRow: Frame
local hbLayout: UIListLayout
local energyFill: Frame
local energyText: TextLabel
local xpFill: Frame
local xpText: TextLabel
local hpFill: Frame
local hpText: TextLabel
local masteryFill: Frame
local masteryText: TextLabel
local questCard: Frame
local questText: TextLabel
local questProgFill: Frame
local questRepeatBtn: TextButton
local potionReadyBadge: TextLabel
local repeatWindowActive = false
local repeatToken = 0
local lastRepeatQuestId: string? = nil
local compassTargetPos: Vector3? = nil
local compassTargetLabel: string? = nil
local devArsenalBtn: TextButton? = nil
local latestDevArsenal: any = nil
local isAuthDevLocal = false
local menuDrawer: Frame
local drawerGrid: UIGridLayout
local drawerPadding: UIPadding
local controlsLegendLabel: TextLabel

-- Compact contextual status micro-bars (Fury / LogiaBar / Posture)
local statusStrip: Frame
local furyBg: Frame
local furyFill: Frame
local furyText: TextLabel
local logiaBg: Frame
local logiaFill: Frame
local logiaText: TextLabel
local postureBg: Frame
local postureFill: Frame
local postureText: TextLabel

-- 4-Slot Hotbar & Right-Side Contextual Skills + Haki Pills
local hotbarButtons: { TextButton } = {}
local resonanceBadge: TextLabel
local selfDuoBadge: TextLabel
local suppressionBadge: TextLabel
local rightTop: Frame
local aimBtn: TextButton
local desktopZoanBtn: TextButton
local skillStackFrame: Frame
local busoPill: TextButton
local instinctPill: TextButton
local mobileCluster: Frame
local mobileSprintBtn: TextButton?
local mobileZoanBtn: TextButton?
local mobileBlockBtn: TextButton?
local mobileShiftLockBtn: TextButton?

-- Center Modal Refs
local modalBackdrop: Frame
local modalFrame: Frame
local modalTitle: TextLabel
local modalSub: TextLabel
local modalContent: Frame

local function isTouchPreferred(): boolean
	local prefKnown = false
	local prefTouch = false
	pcall(function()
		local pref = (UserInputService :: any).PreferredInput
		if pref ~= nil then
			prefKnown = true
			if pref == (Enum :: any).PreferredInput.Touch then
				prefTouch = true
			end
		end
	end)
	if prefKnown then
		return prefTouch
	end
	return UserInputService.TouchEnabled
end

local function isCompactLayout(): boolean
	if isTouchPreferred() then
		return true
	end
	local cam = Workspace.CurrentCamera
	if cam then
		local vp = cam.ViewportSize
		if vp.X <= 960 or vp.Y <= 520 then
			return true
		end
	end
	return false
end

local function styleCorner(inst: GuiObject, r: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r)
	c.Parent = inst
end

local function styleStroke(inst: GuiObject, col: Color3, t: number?)
	local s = Instance.new("UIStroke")
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Color = col
	s.Thickness = t or 1.5
	s.Parent = inst
end

local MATTE_MAX = 217 / 255
local function clampMatteInk(c: Color3): Color3
	return Color3.new(
		math.min(c.R, MATTE_MAX),
		math.min(c.G, MATTE_MAX),
		math.min(c.B, MATTE_MAX)
	)
end

local function applyUiScale(newScale: number)
	mobileScale = math.clamp(newScale, 0.75, 1.25)
	if uiScaleObj then
		uiScaleObj.Scale = mobileScale
	end
	Players.LocalPlayer:SetAttribute("UiScale", mobileScale)
end

local savedModalScrollY: { [string]: number } = {}
local lastRenderedModalName: string? = nil

local function captureActiveModalScroll()
	if not modalContent or not activeModalName then return end
	local prevSc = modalContent:FindFirstChild("ModalScroller", true) or modalContent:FindFirstChildOfClass("ScrollingFrame")
	if prevSc and prevSc:IsA("ScrollingFrame") then
		savedModalScrollY[activeModalName] = prevSc.CanvasPosition.Y
	end
end

local function isModalTextBoxFocused(): boolean
	local ok, focused = pcall(function()
		return UserInputService:GetFocusedTextBox()
	end)
	return ok and focused ~= nil and modalContent ~= nil and focused:IsDescendantOf(modalContent)
end

local function clearChildren(c: Instance)
	for _, ch in ipairs(c:GetChildren()) do ch:Destroy() end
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
				if s.Parent and activeModalName == keyCopy then
					s.CanvasPosition = Vector2.new(0, savedY)
				end
			end)
		end
	end
	return s
end

-- =========================================================================
-- MODAL RENDERERS
-- =========================================================================

-- 1. 10-Stat Allocation (9 Pts / Level + 2,500 Tarots Refund)
local function renderStatsModal()
	clearChildren(modalContent)
	local p = latestState and latestState.profile
	if not p then return end
	modalTitle.Text = "CHARACTER STATS (9 POINTS / LEVEL)"
	modalSub.Text = string.format("Points: %d · Lv %d/1,850 · Tarots: %d · Soft-Caps: 1-800 (1.00x) · 801-2,000 (0.72x) · 2,001+ (0.48x)", p.statPoints, p.level, p.tarots)

	local sc = makeScroller(modalContent)
	for _, key in ipairs(StatConfig.ORDER) do
		local meta = StatConfig.META[key]
		local val = (p.stats :: any)[key] or 1
		local effTxt = if val > (StatConfig.SOFT_CAP_TIER1 + 1)
			then string.format(" (Eff %.0f)", StatConfig.getEffectiveStatPoints(val) + 1)
			else ""

		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, -8, 0, 56)
		row.BackgroundColor3 = Color3.fromRGB(22, 24, 34)
		row.Parent = sc
		styleCorner(row, 6)
		styleStroke(row, clampMatteInk(meta.color), 1.2)

		local lbl = Instance.new("TextLabel")
		lbl.Position = UDim2.fromOffset(10, 6)
		lbl.Size = UDim2.new(1, -174, 0, 22)
		lbl.BackgroundTransparency = 1
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.TextTruncate = Enum.TextTruncate.AtEnd
		lbl.Font = Enum.Font.GothamBlack
		lbl.TextSize = 13
		lbl.TextStrokeTransparency = 1
		lbl.TextColor3 = clampMatteInk(meta.color)
		lbl.Text = string.format("[%s] %s — Lv.%d%s", meta.category, meta.label, val, effTxt)
		lbl.Parent = row

		local desc = Instance.new("TextLabel")
		desc.Position = UDim2.fromOffset(10, 28)
		desc.Size = UDim2.new(1, -174, 0, 22)
		desc.BackgroundTransparency = 1
		desc.TextXAlignment = Enum.TextXAlignment.Left
		desc.TextWrapped = true
		desc.TextTruncate = Enum.TextTruncate.AtEnd
		desc.Font = Enum.Font.Gotham
		desc.TextSize = 11
		desc.TextStrokeTransparency = 1
		desc.TextColor3 = Color3.fromRGB(186, 194, 212)
		desc.Text = meta.desc
		desc.Parent = row

		for idx, amt in ipairs({ 1, 9, 50 }) do
			local b = Instance.new("TextButton")
			b.Position = UDim2.new(1, -158 + (idx - 1) * 52, 0.5, -22)
			b.Size = UDim2.fromOffset(48, 44)
			b.BackgroundColor3 = if p.statPoints >= amt then Color3.fromRGB(214, 172, 48) else Color3.fromRGB(48, 50, 64)
			b.Font = Enum.Font.GothamBlack
			b.TextSize = 12
			b.TextStrokeTransparency = 1
			b.TextColor3 = if p.statPoints >= amt then Color3.fromRGB(16, 16, 22) else Color3.fromRGB(142, 148, 164)
			b.Text = "+" .. tostring(amt)
			b.Parent = row
			styleCorner(b, 5)
			styleStroke(b, Color3.fromRGB(28, 32, 46), 1.0)
			b.MouseButton1Click:Connect(function()
				Remotes.getEvent("StatAction"):FireServer({ action = "Allocate", statKey = key, amount = amt })
			end)
		end
	end

	local refundBtn = Instance.new("TextButton")
	refundBtn.Size = UDim2.new(1, -8, 0, 44)
	refundBtn.BackgroundColor3 = Color3.fromRGB(158, 48, 92)
	refundBtn.Font = Enum.Font.GothamBlack
	refundBtn.TextSize = 13
	refundBtn.TextWrapped = true
	refundBtn.TextStrokeTransparency = 1
	refundBtn.TextColor3 = Color3.fromRGB(214, 208, 214)
	refundBtn.Text = "REFUND ALL STAT POINTS (2,500 TAROTS)"
	refundBtn.Parent = sc
	styleCorner(refundBtn, 7)
	styleStroke(refundBtn, Color3.fromRGB(198, 92, 128), 1.1)
	refundBtn.MouseButton1Click:Connect(function()
		Remotes.getEvent("StatAction"):FireServer({ action = "Refund" })
	end)
end

-- 2. Items & Physical Fruit Storage Bag (4 Sub-Tabs + Owned Only Filter)
local function renderItemsModal()
	clearChildren(modalContent)
	local p = latestState and latestState.profile
	if not p then return end
	modalTitle.Text = "ITEMS, SWORDS & FRUIT STORAGE BAG"
	modalSub.Text = "Equip Slot [3] Gear, eat a stored Fruit (1-Fruit Limit), brew Alchemy, or equip Accessories."

	local sc = makeScroller(modalContent)

	-- 4-Tab Bar (all >= 44px)
	local itemsTabBar = Instance.new("Frame")
	itemsTabBar.Name = "ItemsTabBar"
	itemsTabBar.Size = UDim2.new(1, -8, 0, 44)
	itemsTabBar.BackgroundTransparency = 1
	itemsTabBar.Parent = sc
	local tabLayout = Instance.new("UIListLayout")
	tabLayout.FillDirection = Enum.FillDirection.Horizontal
	tabLayout.Padding = UDim.new(0, 4)
	tabLayout.SortOrder = Enum.SortOrder.LayoutOrder
	tabLayout.Parent = itemsTabBar

	local subTabs = {
		{ id = "Gear", label = "Weapons & Fruits" },
		{ id = "Alchemy", label = "Elixirs & Reagents" },
		{ id = "Utility", label = "Special Items (7)" },
		{ id = "Wardrobe", label = "Accessories (60)" },
	}
	for idx, tabDef in ipairs(subTabs) do
		local isSel = activeItemsTab == tabDef.id
		local tBtn = Instance.new("TextButton")
		tBtn.Name = "ItemsSubTab_" .. tabDef.id
		tBtn.LayoutOrder = idx
		tBtn.Size = UDim2.new(0.25, -3, 0, 44)
		tBtn.BackgroundColor3 = if isSel then Color3.fromRGB(58, 72, 98) else Color3.fromRGB(26, 30, 44)
		tBtn.Font = Enum.Font.GothamBlack
		tBtn.TextSize = 11
		tBtn.TextWrapped = true
		tBtn.TextStrokeTransparency = 1
		tBtn.TextColor3 = if isSel then Color3.fromRGB(214, 196, 112) else Color3.fromRGB(196, 204, 214)
		tBtn.Text = tabDef.label
		tBtn.Parent = itemsTabBar
		styleCorner(tBtn, 6)
		styleStroke(tBtn, if isSel then Color3.fromRGB(208, 178, 86) else Color3.fromRGB(72, 82, 106), 1.2)
		tBtn.MouseButton1Click:Connect(function()
			activeItemsTab = tabDef.id
			savedModalScrollY["Items"] = 0
			renderItemsModal()
		end)
	end

	-- Owned Only Filter Toggle (>= 44px)
	local filterBtn = Instance.new("TextButton")
	filterBtn.Name = "ItemsOwnedFilterBtn"
	filterBtn.Size = UDim2.new(1, -8, 0, 44)
	filterBtn.BackgroundColor3 = if itemsOwnedOnly then Color3.fromRGB(36, 78, 62) else Color3.fromRGB(28, 32, 46)
	filterBtn.Font = Enum.Font.GothamBold
	filterBtn.TextSize = 11
	filterBtn.TextWrapped = true
	filterBtn.TextStrokeTransparency = 1
	filterBtn.TextColor3 = if itemsOwnedOnly then Color3.fromRGB(182, 216, 194) else Color3.fromRGB(196, 204, 214)
	filterBtn.Text = if itemsOwnedOnly
		then "FILTER: OWNED ONLY [ON] (Tap to Show All)"
		else "FILTER: SHOWING ALL (Tap for Owned Only)"
	filterBtn.Parent = sc
	styleCorner(filterBtn, 6)
	styleStroke(filterBtn, if itemsOwnedOnly then Color3.fromRGB(92, 198, 138) else Color3.fromRGB(78, 88, 112), 1.2)
	filterBtn.MouseButton1Click:Connect(function()
		itemsOwnedOnly = not itemsOwnedOnly
		savedModalScrollY["Items"] = 0
		renderItemsModal()
	end)

	if activeItemsTab == "Gear" then
		local anyGear = false
		if p.ownedGrapple then
			anyGear = true
			local gRow = Instance.new("TextButton")
			gRow.Size = UDim2.new(1, -8, 0, 48)
			gRow.BackgroundColor3 = if p.equippedWeapon == TingenHarborGrapple.id then Color3.fromRGB(58, 92, 64) else Color3.fromRGB(32, 36, 48)
			gRow.Font = Enum.Font.GothamBlack
			gRow.TextSize = 13
			gRow.TextWrapped = true
			gRow.TextStrokeTransparency = 1
			gRow.TextColor3 = clampMatteInk(TingenHarborGrapple.spoolAccentColor)
			gRow.Text = "Slot [3] Tingen Harbor Grapple (240-stud Swing · [Z] Zip-Blitz · [X] Whiplash) — " .. (if p.equippedWeapon == TingenHarborGrapple.id then "EQUIPPED" else "CLICK TO EQUIP")
			gRow.Parent = sc
			styleCorner(gRow, 7)
			styleStroke(gRow, clampMatteInk(TingenHarborGrapple.spoolAccentColor), 1.2)
			gRow.MouseButton1Click:Connect(function()
				Remotes.getEvent("WeaponAction"):FireServer({ action = "Equip", weaponId = TingenHarborGrapple.id })
			end)
		end

		for _, wid in ipairs(WeaponsCatalog.ORDER) do
			if p.ownedWeapons[wid] then
				anyGear = true
				local w = WeaponsCatalog.WEAPONS[wid]
				local isEq = (p.equippedWeapon == wid)
				local btn = Instance.new("TextButton")
				btn.Size = UDim2.new(1, -8, 0, 46)
				btn.BackgroundColor3 = if isEq then Color3.fromRGB(52, 92, 66) else Color3.fromRGB(28, 30, 42)
				btn.Font = Enum.Font.GothamBold
				btn.TextSize = 12
				btn.TextWrapped = true
				btn.TextStrokeTransparency = 1
				btn.TextColor3 = Color3.fromRGB(214, 214, 216)
				btn.Text = string.format("[%s] %s (%d DMG) — %s", w.rarity, w.name, w.baseDamage, if isEq then "EQUIPPED (Slot 3)" else "CLICK TO EQUIP")
				btn.Parent = sc
				styleCorner(btn, 6)
				styleStroke(btn, if isEq then Color3.fromRGB(98, 198, 138) else Color3.fromRGB(72, 78, 98), 1.1)
				btn.MouseButton1Click:Connect(function()
					Remotes.getEvent("WeaponAction"):FireServer({ action = "Equip", weaponId = wid })
				end)
			end
		end

		for fid, qty in pairs(p.fruitStorageBag or {}) do
			if qty > 0 then
				local f = DevilFruitRegistry.get(fid)
				if f then
					anyGear = true
					local btn = Instance.new("TextButton")
					btn.Size = UDim2.new(1, -8, 0, 48)
					btn.BackgroundColor3 = Color3.fromRGB(46, 28, 62)
					btn.Font = Enum.Font.GothamBlack
					btn.TextSize = 12
					btn.TextWrapped = true
					btn.TextStrokeTransparency = 1
					btn.TextColor3 = clampMatteInk(f.color)
					btn.Text = string.format("FRUIT BAG x%d: [%s] %s — CLICK TO EAT (Replaces Active Fruit)", qty, f.rarity, f.name)
					btn.Parent = sc
					styleCorner(btn, 6)
					styleStroke(btn, clampMatteInk(f.color), 1.5)
					btn.MouseButton1Click:Connect(function()
						Remotes.getEvent("FruitAction"):FireServer({ action = "ConsumePhysical", fruitId = fid })
					end)
				end
			end
		end

		if not anyGear then
			local emptyG = Instance.new("TextLabel")
			emptyG.Size = UDim2.new(1, -8, 0, 32)
			emptyG.BackgroundTransparency = 1
			emptyG.TextXAlignment = Enum.TextXAlignment.Left
			emptyG.TextWrapped = true
			emptyG.Font = Enum.Font.GothamBold
			emptyG.TextSize = 11
			emptyG.TextStrokeTransparency = 1
			emptyG.TextColor3 = Color3.fromRGB(162, 174, 192)
			emptyG.Text = "No owned weapons or stored fruits yet. Visit the Sword Seller or Devil Fruit Trader!"
			emptyG.Parent = sc
		end

	elseif activeItemsTab == "Alchemy" then
		-- Elixir Vault (Sequence Potions) & Alchemy Reagents
		local vaultHdr = Instance.new("TextLabel")
		vaultHdr.Size = UDim2.new(1, -8, 0, 22)
		vaultHdr.BackgroundTransparency = 1
		vaultHdr.TextXAlignment = Enum.TextXAlignment.Left
		vaultHdr.Font = Enum.Font.GothamBlack
		vaultHdr.TextSize = 12
		vaultHdr.TextStrokeTransparency = 1
		vaultHdr.TextColor3 = Color3.fromRGB(112, 212, 184)
		vaultHdr.Text = "ELIXIR VAULT (READY-TO-DRINK SEQUENCE POTIONS)"
		vaultHdr.Parent = sc

		local hasVault = false
		for potKey, qty in pairs(p.elixirVault or {}) do
			if qty > 0 then
				hasVault = true
				local kCopy = potKey
				local btn = Instance.new("TextButton")
				btn.Size = UDim2.new(1, -8, 0, 44)
				btn.BackgroundColor3 = Color3.fromRGB(28, 62, 58)
				btn.Font = Enum.Font.GothamBlack
				btn.TextSize = 12
				btn.TextWrapped = true
				btn.TextStrokeTransparency = 1
				btn.TextColor3 = Color3.fromRGB(214, 216, 214)
				btn.Text = string.format("POTION x%d: %s — CLICK TO DRINK & ASCEND", qty, kCopy)
				btn.Parent = sc
				styleCorner(btn, 6)
				styleStroke(btn, Color3.fromRGB(96, 212, 184), 1.4)
				btn.MouseButton1Click:Connect(function()
					Remotes.getEvent("AlchemyAction"):FireServer({ action = "DrinkPotion", potionKey = kCopy })
				end)
			end
		end
		if not hasVault then
			local emptyV = Instance.new("TextLabel")
			emptyV.Size = UDim2.new(1, -8, 0, 24)
			emptyV.BackgroundTransparency = 1
			emptyV.TextXAlignment = Enum.TextXAlignment.Left
			emptyV.TextWrapped = true
			emptyV.Font = Enum.Font.GothamBold
			emptyV.TextSize = 11
			emptyV.TextStrokeTransparency = 1
			emptyV.TextColor3 = Color3.fromRGB(162, 174, 192)
			emptyV.Text = "No Sequence Potions stored. Brew at Old Neil on #2 Gull-Cry Lighthouse or loot Bosses."
			emptyV.Parent = sc
		end

		-- CP3B: Phial Out-of-Combat Energy Sip & Salt Digestion Buff Actions
		local utilRow = Instance.new("Frame")
		utilRow.Size = UDim2.new(1, -8, 0, 44)
		utilRow.BackgroundTransparency = 1
		utilRow.Parent = sc

		local sipBtn = Instance.new("TextButton")
		sipBtn.Size = UDim2.new(0.49, -2, 1, 0)
		sipBtn.Position = UDim2.fromOffset(0, 0)
		sipBtn.BackgroundColor3 = Color3.fromRGB(32, 68, 92)
		sipBtn.Font = Enum.Font.GothamBold
		sipBtn.TextSize = 11
		sipBtn.TextWrapped = true
		sipBtn.TextStrokeTransparency = 1
		sipBtn.TextColor3 = Color3.fromRGB(204, 214, 216)
		sipBtn.Text = "SIP PHIAL (OOC ENERGY · 30s CD)"
		sipBtn.Parent = utilRow
		styleCorner(sipBtn, 6)
		styleStroke(sipBtn, Color3.fromRGB(82, 162, 206), 1.1)
		sipBtn.MouseButton1Click:Connect(function()
			Remotes.getEvent("ItemAction"):FireServer({ action = "SipPhial", reagentId = "SpiritEtherPhial_S1" })
		end)

		local saltBtn = Instance.new("TextButton")
		saltBtn.Size = UDim2.new(0.49, -2, 1, 0)
		saltBtn.Position = UDim2.new(0.51, 0, 0, 0)
		saltBtn.BackgroundColor3 = Color3.fromRGB(68, 56, 32)
		saltBtn.Font = Enum.Font.GothamBold
		saltBtn.TextSize = 11
		saltBtn.TextWrapped = true
		saltBtn.TextStrokeTransparency = 1
		saltBtn.TextColor3 = Color3.fromRGB(214, 208, 186)
		saltBtn.Text = "USE 2x TAROT SALT (+DIGESTION)"
		saltBtn.Parent = utilRow
		styleCorner(saltBtn, 6)
		styleStroke(saltBtn, Color3.fromRGB(204, 174, 86), 1.1)
		saltBtn.MouseButton1Click:Connect(function()
			Remotes.getEvent("ItemAction"):FireServer({ action = "ConsumeSaltBuff", reagentId = "TarotSalt_S1" })
		end)

		local reagHdr = Instance.new("TextLabel")
		reagHdr.Size = UDim2.new(1, -8, 0, 22)
		reagHdr.BackgroundTransparency = 1
		reagHdr.TextXAlignment = Enum.TextXAlignment.Left
		reagHdr.Font = Enum.Font.GothamBlack
		reagHdr.TextSize = 12
		reagHdr.TextStrokeTransparency = 1
		reagHdr.TextColor3 = Color3.fromRGB(214, 186, 102)
		reagHdr.Text = "ALCHEMY REAGENTS & CHARACTERISTICS"
		reagHdr.Parent = sc

		local hasReag = false
		for rid, qty in pairs(p.alchemyReagents or {}) do
			if qty > 0 then
				hasReag = true
				local rLbl = Instance.new("TextLabel")
				rLbl.Size = UDim2.new(1, -8, 0, 24)
				rLbl.BackgroundColor3 = Color3.fromRGB(24, 28, 38)
				rLbl.TextXAlignment = Enum.TextXAlignment.Left
				rLbl.Font = Enum.Font.GothamBold
				rLbl.TextSize = 11
				rLbl.TextStrokeTransparency = 1
				rLbl.TextColor3 = Color3.fromRGB(214, 212, 198)
				rLbl.Text = string.format("  • %s  x%d", PotionRegistry.getReagentDisplayName(rid), qty)
				rLbl.Parent = sc
				styleCorner(rLbl, 4)
			end
		end
		if not hasReag then
			local emptyR = Instance.new("TextLabel")
			emptyR.Size = UDim2.new(1, -8, 0, 24)
			emptyR.BackgroundTransparency = 1
			emptyR.TextXAlignment = Enum.TextXAlignment.Left
			emptyR.Font = Enum.Font.GothamBold
			emptyR.TextSize = 11
			emptyR.TextStrokeTransparency = 1
			emptyR.TextColor3 = Color3.fromRGB(162, 174, 192)
			emptyR.Text = "No Alchemy Reagents yet. Defeat humanoid mobs & complete Quests."
			emptyR.Parent = sc
		end

	elseif activeItemsTab == "Utility" then
		local capHdr = Instance.new("TextLabel")
		capHdr.Size = UDim2.new(1, -8, 0, 22)
		capHdr.BackgroundTransparency = 1
		capHdr.TextXAlignment = Enum.TextXAlignment.Left
		capHdr.Font = Enum.Font.GothamBlack
		capHdr.TextSize = 12
		capHdr.TextStrokeTransparency = 1
		capHdr.TextColor3 = Color3.fromRGB(208, 178, 86)
		capHdr.Text = "PASSIVE EQUIPMENT CAP MONITOR (AGGREGATED)"
		capHdr.Parent = sc
		ItemTooltipComponent.renderCapBar(sc, latestState and latestState.aggregatedEquip)

		local spHdr = Instance.new("TextLabel")
		spHdr.Size = UDim2.new(1, -8, 0, 22)
		spHdr.BackgroundTransparency = 1
		spHdr.TextXAlignment = Enum.TextXAlignment.Left
		spHdr.Font = Enum.Font.GothamBlack
		spHdr.TextSize = 12
		spHdr.TextStrokeTransparency = 1
		spHdr.TextColor3 = Color3.fromRGB(162, 206, 214)
		spHdr.Text = "SPECIAL UTILITY ITEMS & TOKENS (7)"
		spHdr.Parent = sc

		local specMap = p.specialItems or {}
		local hgRem = tonumber(p.masteryHourglassSecRemaining) or 0
		if hgRem > 0 then
			local hgLbl = Instance.new("TextLabel")
			hgLbl.Size = UDim2.new(1, -8, 0, 24)
			hgLbl.BackgroundColor3 = Color3.fromRGB(48, 42, 24)
			hgLbl.Font = Enum.Font.GothamBold
			hgLbl.TextSize = 11
			hgLbl.TextStrokeTransparency = 1
			hgLbl.TextColor3 = Color3.fromRGB(214, 186, 92)
			hgLbl.Text = string.format("Chronos Hourglass Active: 2.0x Mastery EXP (%dm %ds left)", math.floor(hgRem / 60), hgRem % 60)
			hgLbl.Parent = sc
			styleCorner(hgLbl, 4)
		end

		local shownSpec = 0
		for _, sp in ipairs(ItemEffectCatalog.SPECIAL_ITEMS) do
			local qty = tonumber(specMap[sp.id]) or 0
			if itemsOwnedOnly and qty <= 0 then
				continue
			end
			shownSpec += 1
			local card = ItemTooltipComponent.createCard(sc, sp, {
				height = if qty > 0 then 96 else 84,
				rightBadge = if qty > 0 then ("x" .. tostring(qty)) else "x0",
				actionPadRight = if qty > 0 then 104 else 0,
			})
			if qty > 0 then
				local useBtn = Instance.new("TextButton")
				useBtn.Size = UDim2.fromOffset(92, 44)
				useBtn.Position = UDim2.new(1, -100, 1, -50)
				useBtn.BackgroundColor3 = Color3.fromRGB(42, 96, 72)
				useBtn.Font = Enum.Font.GothamBlack
				useBtn.TextSize = 11
				useBtn.TextStrokeTransparency = 1
				useBtn.TextColor3 = Color3.fromRGB(214, 216, 214)
				useBtn.Text = "USE"
				useBtn.Parent = card
				styleCorner(useBtn, 5)
				styleStroke(useBtn, Color3.fromRGB(112, 204, 148), 1.0)
				local spId = sp.id
				useBtn.MouseButton1Click:Connect(function()
					Remotes.getEvent("ItemAction"):FireServer({ action = "UseSpecialItem", itemId = spId })
				end)
			end
		end
		if shownSpec == 0 then
			local emptyS = Instance.new("TextLabel")
			emptyS.Size = UDim2.new(1, -8, 0, 28)
			emptyS.BackgroundTransparency = 1
			emptyS.TextXAlignment = Enum.TextXAlignment.Left
			emptyS.Font = Enum.Font.GothamBold
			emptyS.TextSize = 11
			emptyS.TextStrokeTransparency = 1
			emptyS.TextColor3 = Color3.fromRGB(162, 174, 192)
			emptyS.Text = "No owned special utility items yet. Toggle Owned Only off to inspect all 7."
			emptyS.Parent = sc
		end

	else
		-- Wardrobe (60 Boss Accessories)
		local capHdr = Instance.new("TextLabel")
		capHdr.Size = UDim2.new(1, -8, 0, 22)
		capHdr.BackgroundTransparency = 1
		capHdr.TextXAlignment = Enum.TextXAlignment.Left
		capHdr.Font = Enum.Font.GothamBlack
		capHdr.TextSize = 12
		capHdr.TextStrokeTransparency = 1
		capHdr.TextColor3 = Color3.fromRGB(208, 178, 86)
		capHdr.Text = "PASSIVE EQUIPMENT CAP MONITOR (AGGREGATED)"
		capHdr.Parent = sc
		ItemTooltipComponent.renderCapBar(sc, latestState and latestState.aggregatedEquip)

		local accHdr = Instance.new("TextLabel")
		accHdr.Size = UDim2.new(1, -8, 0, 22)
		accHdr.BackgroundTransparency = 1
		accHdr.TextXAlignment = Enum.TextXAlignment.Left
		accHdr.Font = Enum.Font.GothamBlack
		accHdr.TextSize = 12
		accHdr.TextStrokeTransparency = 1
		accHdr.TextColor3 = Color3.fromRGB(192, 148, 214)
		accHdr.Text = "BOSS WEARABLE ACCESSORIES WARDROBE (60 · 1 SLOT · AUTO-SALVAGE DUPES)"
		accHdr.Parent = sc

		local ownedAccMap = p.ownedAccessories or {}
		local accPityMap = p.bossAccessoryPity or {}
		local eqAccId = p.equippedAccessoryId
		local shownAcc = 0
		for _, bAcc in ipairs(BossAccessoryRegistry.ALL) do
			local isOwned = ownedAccMap[bAcc.id] == true
			local isEq = (eqAccId == bAcc.id)
			if itemsOwnedOnly and not (isOwned or isEq) then
				continue
			end
			shownAcc += 1
			local card = ItemTooltipComponent.createCard(sc, bAcc, {
				height = if (isOwned or isEq) then 96 else 84,
				owned = isOwned,
				equipped = isEq,
				pityCurrent = accPityMap[bAcc.id] or 0,
				pityMax = bAcc.hardPityKills,
				actionPadRight = if (isOwned or isEq) then 104 else 0,
			})
			if isOwned or isEq then
				local eqBtn = Instance.new("TextButton")
				eqBtn.Size = UDim2.fromOffset(92, 44)
				eqBtn.Position = UDim2.new(1, -100, 1, -50)
				eqBtn.BackgroundColor3 = if isEq then Color3.fromRGB(122, 48, 56) else Color3.fromRGB(36, 98, 68)
				eqBtn.Font = Enum.Font.GothamBlack
				eqBtn.TextSize = 11
				eqBtn.TextStrokeTransparency = 1
				eqBtn.TextColor3 = Color3.fromRGB(214, 214, 216)
				eqBtn.Text = if isEq then "UNEQUIP" else "EQUIP"
				eqBtn.Parent = card
				styleCorner(eqBtn, 5)
				styleStroke(eqBtn, if isEq then Color3.fromRGB(204, 102, 108) else Color3.fromRGB(112, 204, 148), 1.0)
				local aId = bAcc.id
				eqBtn.MouseButton1Click:Connect(function()
					Remotes.getEvent("ItemAction"):FireServer({ action = if isEq then "UnequipAccessory" else "EquipAccessory", accessoryId = aId })
				end)
			end
		end
		if shownAcc == 0 then
			local emptyA = Instance.new("TextLabel")
			emptyA.Size = UDim2.new(1, -8, 0, 28)
			emptyA.BackgroundTransparency = 1
			emptyA.TextXAlignment = Enum.TextXAlignment.Left
			emptyA.Font = Enum.Font.GothamBold
			emptyA.TextSize = 11
			emptyA.TextStrokeTransparency = 1
			emptyA.TextColor3 = Color3.fromRGB(162, 174, 192)
			emptyA.Text = "No owned Boss Accessories yet. Toggle Owned Only off to inspect all 60."
			emptyA.Parent = sc
		end
	end
end

-- 3. Single-Pathway Sacred Development Tree (Seq 9 -> Seq 1) + #2 Gull-Cry Lighthouse Guidance
local function renderPathwayModal()
	clearChildren(modalContent)
	local p = latestState and latestState.profile
	if not p then return end

	local sc = makeScroller(modalContent)
	if not p.activePathwayId then
		modalTitle.Text = "UNAWAKENED MORTAL · #2 GULL-CRY LIGHTHOUSE"
		modalSub.Text = string.format("Visit Madame Daly on Island #2 Gull-Cry Lighthouse for your %d V| Sequence 9 Initiation (1/30 Equal Odds).", PathwaySanctumConfig.PATHWAY_INITIATION_COST_VERITS)

		local initBtn = Instance.new("TextButton")
		initBtn.Size = UDim2.new(1, -8, 0, 48)
		initBtn.BackgroundColor3 = Color3.fromRGB(168, 92, 214)
		initBtn.Font = Enum.Font.GothamBlack
		initBtn.TextSize = 14
		initBtn.TextWrapped = true
		initBtn.TextStrokeTransparency = 1
		initBtn.TextColor3 = Color3.fromRGB(214, 214, 216)
		initBtn.Text = string.format("AWAKEN SEQUENCE 9 (%d V| — AT #2 GULL-CRY LIGHTHOUSE)", PathwaySanctumConfig.PATHWAY_INITIATION_COST_VERITS)
		initBtn.Parent = sc
		styleCorner(initBtn, 8)
		styleStroke(initBtn, Color3.fromRGB(198, 146, 216), 1.2)
		initBtn.MouseButton1Click:Connect(function()
			Remotes.getEvent("PathwayAction"):FireServer({ action = "Initiate" })
		end)

		local sailBtn = Instance.new("TextButton")
		sailBtn.Size = UDim2.new(1, -8, 0, 46)
		sailBtn.BackgroundColor3 = Color3.fromRGB(214, 172, 48)
		sailBtn.Font = Enum.Font.GothamBlack
		sailBtn.TextSize = 14
		sailBtn.TextWrapped = true
		sailBtn.TextStrokeTransparency = 1
		sailBtn.TextColor3 = Color3.fromRGB(16, 18, 24)
		sailBtn.Text = "SAIL TO #2 GULL-CRY LIGHTHOUSE"
		sailBtn.Parent = sc
		styleCorner(sailBtn, 8)
		styleStroke(sailBtn, Color3.fromRGB(186, 148, 52), 1.2)
		sailBtn.MouseButton1Click:Connect(function()
			Remotes.getEvent("HarborAction"):FireServer({ action = "WarpIsland", islandId = "gull_cry_lighthouse" })
			HudAndMenus.closeModal()
		end)
		return
	end

	if DevArsenalConfig.isDeveloperPathway(p.activePathwayId) then
		local dp = DevArsenalConfig.GRAY_FOG_PATHWAY_DEF
		modalTitle.Text = string.upper(dp.name) .. " (#31 · SEQUENCE 0 TRUE DEITY)"
		modalSub.Text = dp.passive
		local info = Instance.new("TextLabel")
		info.Size = UDim2.new(1, -8, 0, 0)
		info.AutomaticSize = Enum.AutomaticSize.Y
		info.BackgroundColor3 = Color3.fromRGB(32, 26, 44)
		info.Font = Enum.Font.GothamBold
		info.TextSize = 12
		info.TextWrapped = true
		info.TextXAlignment = Enum.TextXAlignment.Left
		info.TextStrokeTransparency = 1
		info.TextColor3 = clampMatteInk(dp.primaryColor)
		info.Text = string.format(
			"M1: %s\n[Z] %s\n[X] %s (30.0s Stasis)\n[C] %s (Safe Kick)\n[V] %s\n[F] %s\n[G] %s",
			dp.m1Mod.name, dp.moves.Z, dp.moves.X, dp.moves.C, dp.moves.V, dp.moves.F, dp.moves.G
		)
		info.Parent = sc
		local infoLim = Instance.new("UISizeConstraint")
		infoLim.MinSize = Vector2.new(0, 120)
		infoLim.Parent = info
		local infoPad = Instance.new("UIPadding")
		infoPad.PaddingLeft = UDim.new(0, 8)
		infoPad.PaddingRight = UDim.new(0, 8)
		infoPad.PaddingTop = UDim.new(0, 8)
		infoPad.PaddingBottom = UDim.new(0, 8)
		infoPad.Parent = info
		styleCorner(info, 8)
		styleStroke(info, clampMatteInk(dp.accentColor), 1.6)
		return
	end

	local path = PathwayRegistry.get(p.activePathwayId)
	if not path then return end
	local mastery = p.masteryArchive["pathway:" .. path.id] or 1
	local seq = p.pathwaySequence or 9
	local col = clampMatteInk(PathwayRegistry.hexToColor3(path.hex[1]))

	modalTitle.Text = string.upper(path.name) .. " · SEQUENCE DEVELOPMENT (SEQ 9 -> 1)"
	modalSub.Text = string.format("Current: Sequence %d (%s) · Mastery: %d · Passive: %s", seq, path.sequences[seq] and path.sequences[seq].title or "", mastery, path.passive)

	-- Compact Mastery Progress Bar toward next Sequence
	local nextSeq = math.max(1, seq - 1)
	local nextReq = (9 - nextSeq) * 50
	local progRatio = if seq <= 1 then 1 else math.clamp(mastery / math.max(1, nextReq), 0, 1)
	local progBg = Instance.new("Frame")
	progBg.Name = "PathwayMasteryBar"
	progBg.Size = UDim2.new(1, -8, 0, 28)
	progBg.BackgroundColor3 = Color3.fromRGB(20, 24, 34)
	progBg.BorderSizePixel = 0
	progBg.Parent = sc
	styleCorner(progBg, 6)
	styleStroke(progBg, col, 1.2)
	local progFill = Instance.new("Frame")
	progFill.Size = UDim2.fromScale(progRatio, 1)
	progFill.BackgroundColor3 = Color3.fromRGB(58, 96, 138)
	progFill.BorderSizePixel = 0
	progFill.Parent = progBg
	styleCorner(progFill, 5)
	local progTxt = Instance.new("TextLabel")
	progTxt.Size = UDim2.fromScale(1, 1)
	progTxt.BackgroundTransparency = 1
	progTxt.Font = Enum.Font.GothamBlack
	progTxt.TextSize = 11
	progTxt.TextStrokeTransparency = 1
	progTxt.TextColor3 = Color3.fromRGB(214, 214, 216)
	progTxt.Text = if seq <= 1
		then string.format("MAX SEQUENCE REACHED · Mastery %d", mastery)
		else string.format("Mastery %d / %d -> Sequence %d", mastery, nextReq, nextSeq)
	progTxt.Parent = progBg

	local m1Box = Instance.new("TextLabel")
	m1Box.Size = UDim2.new(1, -8, 0, 0)
	m1Box.AutomaticSize = Enum.AutomaticSize.Y
	m1Box.BackgroundColor3 = Color3.fromRGB(26, 24, 38)
	m1Box.Font = Enum.Font.GothamBold
	m1Box.TextSize = 12
	m1Box.TextXAlignment = Enum.TextXAlignment.Left
	m1Box.TextWrapped = true
	m1Box.TextStrokeTransparency = 1
	m1Box.TextColor3 = col
	m1Box.Text = string.format("M1 MODIFIER [%s]: %s", path.m1Mod.name, path.m1Mod.desc)
	m1Box.Parent = sc
	local m1Lim = Instance.new("UISizeConstraint")
	m1Lim.MinSize = Vector2.new(0, 48)
	m1Lim.Parent = m1Box
	local m1Pad = Instance.new("UIPadding")
	m1Pad.PaddingLeft = UDim.new(0, 10)
	m1Pad.PaddingRight = UDim.new(0, 10)
	m1Pad.PaddingTop = UDim.new(0, 8)
	m1Pad.PaddingBottom = UDim.new(0, 8)
	m1Pad.Parent = m1Box
	styleCorner(m1Box, 6)
	styleStroke(m1Box, col, 1.4)

	for s = 9, 1, -1 do
		local info = path.sequences[s]
		local reached = seq <= s
		local card = Instance.new("Frame")
		card.Size = UDim2.new(1, -8, 0, 0)
		card.AutomaticSize = Enum.AutomaticSize.Y
		card.BackgroundColor3 = if seq == s then Color3.fromRGB(48, 42, 68) elseif reached then Color3.fromRGB(28, 38, 34) else Color3.fromRGB(20, 22, 30)
		card.Parent = sc
		local cLim = Instance.new("UISizeConstraint")
		cLim.MinSize = Vector2.new(0, 48)
		cLim.Parent = card
		local cPad = Instance.new("UIPadding")
		cPad.PaddingLeft = UDim.new(0, 12)
		cPad.PaddingRight = UDim.new(0, 12)
		cPad.PaddingTop = UDim.new(0, 8)
		cPad.PaddingBottom = UDim.new(0, 8)
		cPad.Parent = card
		styleCorner(card, 6)
		if reached then styleStroke(card, col, if seq == s then 2.2 else 1.2) end

		local moveParts: { string } = {}
		for k, v in pairs(info.moves) do
			table.insert(moveParts, k .. ": " .. v)
		end

		local lbl = Instance.new("TextLabel")
		lbl.Position = UDim2.fromOffset(0, 0)
		lbl.Size = UDim2.new(1, 0, 0, 0)
		lbl.AutomaticSize = Enum.AutomaticSize.Y
		lbl.BackgroundTransparency = 1
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.TextWrapped = true
		lbl.Font = if seq == s then Enum.Font.GothamBlack else Enum.Font.GothamBold
		lbl.TextSize = 12
		lbl.TextStrokeTransparency = 1
		lbl.TextColor3 = if reached then Color3.fromRGB(214, 214, 216) else Color3.fromRGB(132, 138, 156)
		lbl.Text = string.format("Seq %d · %s (Mas.%d) — %s", s, info.title, (9 - s) * 50, table.concat(moveParts, " | "))
		lbl.Parent = card
	end
end

-- 4. Dynamic 156-Title Specialist Vault (Search, Unlocked Filter & Category Strip)
local function renderTitlesModal()
	clearChildren(modalContent)
	local p = latestState and latestState.profile
	if not p then return end

	local totalTitles = #TitleRegistry.LIST
	local publicTotal, publicUnlocked, unlockedCount = 0, 0, 0
	local categories: { string } = { "All" }
	local seenCat: { [string]: boolean } = { All = true }
	for _, def in ipairs(TitleRegistry.LIST) do
		local isU = p.unlockedTitles and p.unlockedTitles[def.id] == true
		if isU then unlockedCount += 1 end
		if def.adminOnly ~= true then
			publicTotal += 1
			if isU then publicUnlocked += 1 end
		end
		if typeof(def.category) == "string" and def.category ~= "" and not seenCat[def.category] then
			seenCat[def.category] = true
			table.insert(categories, def.category)
		end
	end
	modalTitle.Text = string.format("TITLE SPECIALIST VAULT (%d TITLES)", totalTitles)
	modalSub.Text = string.format("Unlocked: %d / %d (%d / %d Public Codex) · Equip in #0 Sanctuary or #6 Baratie", unlockedCount, totalTitles, publicUnlocked, publicTotal)

	local sc = makeScroller(modalContent)

	local topRow = Instance.new("Frame")
	topRow.Size = UDim2.new(1, -8, 0, 44)
	topRow.BackgroundTransparency = 1
	topRow.Parent = sc

	local uneq = Instance.new("TextButton")
	uneq.Size = UDim2.new(0.49, -2, 0, 44)
	uneq.BackgroundColor3 = Color3.fromRGB(148, 48, 56)
	uneq.Font = Enum.Font.GothamBlack
	uneq.TextSize = 12
	uneq.TextWrapped = true
	uneq.TextStrokeTransparency = 1
	uneq.TextColor3 = Color3.fromRGB(214, 214, 216)
	uneq.Text = "UNEQUIP TITLE"
	uneq.Parent = topRow
	styleCorner(uneq, 6)
	styleStroke(uneq, Color3.fromRGB(196, 86, 94), 1.1)
	uneq.MouseButton1Click:Connect(function()
		Remotes.getEvent("TitleAction"):FireServer({ action = "Unequip" })
	end)

	local whiteBtn = Instance.new("TextButton")
	whiteBtn.Position = UDim2.new(0.51, 2, 0, 0)
	whiteBtn.Size = UDim2.new(0.49, -2, 0, 44)
	whiteBtn.BackgroundColor3 = Color3.fromRGB(62, 68, 86)
	whiteBtn.Font = Enum.Font.GothamBlack
	whiteBtn.TextSize = 12
	whiteBtn.TextWrapped = true
	whiteBtn.TextStrokeTransparency = 1
	whiteBtn.TextColor3 = Color3.fromRGB(214, 214, 216)
	whiteBtn.Text = if p.titlePlainWhite then "COLOR MODE: PLAIN WHITE" else "COLOR MODE: CUSTOM / GRADIENT"
	whiteBtn.Parent = topRow
	styleCorner(whiteBtn, 6)
	styleStroke(whiteBtn, Color3.fromRGB(112, 122, 146), 1.1)
	whiteBtn.MouseButton1Click:Connect(function()
		Remotes.getEvent("TitleAction"):FireServer({ action = "TogglePlainWhite" })
	end)

	-- Search + Unlocked Only Row (>= 44px)
	local filterRow = Instance.new("Frame")
	filterRow.Name = "TitlesFilterRow"
	filterRow.Size = UDim2.new(1, -8, 0, 44)
	filterRow.BackgroundTransparency = 1
	filterRow.Parent = sc

	local searchBox = Instance.new("TextBox")
	searchBox.Name = "TitlesSearchBox"
	searchBox.Position = UDim2.fromOffset(0, 0)
	searchBox.Size = UDim2.new(0.64, -4, 0, 44)
	searchBox.BackgroundColor3 = Color3.fromRGB(24, 28, 40)
	searchBox.Font = Enum.Font.GothamBold
	searchBox.TextSize = 12
	searchBox.TextStrokeTransparency = 1
	searchBox.TextColor3 = Color3.fromRGB(214, 214, 216)
	searchBox.PlaceholderColor3 = Color3.fromRGB(132, 142, 158)
	searchBox.PlaceholderText = "Search titles (name, #, category)..."
	searchBox.ClearTextOnFocus = false
	searchBox.Text = titleSearchQuery
	searchBox.Parent = filterRow
	styleCorner(searchBox, 6)
	styleStroke(searchBox, Color3.fromRGB(96, 152, 198), 1.2)
	searchBox.FocusLost:Connect(function()
		titleSearchQuery = searchBox.Text
		savedModalScrollY["Titles"] = 0
		renderTitlesModal()
	end)

	local unlockedBtn = Instance.new("TextButton")
	unlockedBtn.Name = "TitlesUnlockedFilterBtn"
	unlockedBtn.Position = UDim2.new(0.65, 0, 0, 0)
	unlockedBtn.Size = UDim2.new(0.35, 0, 0, 44)
	unlockedBtn.BackgroundColor3 = if titleUnlockedOnly then Color3.fromRGB(36, 78, 62) else Color3.fromRGB(30, 34, 48)
	unlockedBtn.Font = Enum.Font.GothamBlack
	unlockedBtn.TextSize = 11
	unlockedBtn.TextWrapped = true
	unlockedBtn.TextStrokeTransparency = 1
	unlockedBtn.TextColor3 = if titleUnlockedOnly then Color3.fromRGB(186, 216, 196) else Color3.fromRGB(198, 206, 214)
	unlockedBtn.Text = if titleUnlockedOnly then "UNLOCKED ONLY [ON]" else "UNLOCKED ONLY"
	unlockedBtn.Parent = filterRow
	styleCorner(unlockedBtn, 6)
	styleStroke(unlockedBtn, if titleUnlockedOnly then Color3.fromRGB(92, 198, 138) else Color3.fromRGB(78, 88, 112), 1.2)
	unlockedBtn.MouseButton1Click:Connect(function()
		titleUnlockedOnly = not titleUnlockedOnly
		savedModalScrollY["Titles"] = 0
		renderTitlesModal()
	end)

	-- Wrapped 4-Column Category Filter Grid (single vertical ModalScroller, zero horizontal clip!)
	local catCols = 4
	local catRows = math.max(1, math.ceil(#categories / catCols))
	local catGridFrame = Instance.new("Frame")
	catGridFrame.Name = "TitlesCategoryGrid"
	catGridFrame.Size = UDim2.new(1, -8, 0, catRows * 44 + (catRows - 1) * 4)
	catGridFrame.BackgroundTransparency = 1
	catGridFrame.Parent = sc
	local catGrid = Instance.new("UIGridLayout")
	catGrid.CellSize = UDim2.new(0.25, -3, 0, 44)
	catGrid.CellPadding = UDim2.fromOffset(4, 4)
	catGrid.FillDirection = Enum.FillDirection.Horizontal
	catGrid.FillDirectionMaxCells = catCols
	catGrid.SortOrder = Enum.SortOrder.LayoutOrder
	catGrid.Parent = catGridFrame

	for cIdx, catName in ipairs(categories) do
		local isSel = titleCategoryFilter == catName
		local cBtn = Instance.new("TextButton")
		cBtn.Name = "TitleCat_" .. catName
		cBtn.LayoutOrder = cIdx
		cBtn.Size = UDim2.new(0.25, -3, 0, 44)
		cBtn.BackgroundColor3 = if isSel then Color3.fromRGB(58, 72, 98) else Color3.fromRGB(26, 30, 44)
		cBtn.Font = Enum.Font.GothamBold
		cBtn.TextSize = 10
		cBtn.TextWrapped = true
		cBtn.TextTruncate = Enum.TextTruncate.AtEnd
		cBtn.TextStrokeTransparency = 1
		cBtn.TextColor3 = if isSel then Color3.fromRGB(214, 196, 112) else Color3.fromRGB(196, 204, 214)
		cBtn.Text = catName
		cBtn.Parent = catGridFrame
		styleCorner(cBtn, 6)
		styleStroke(cBtn, if isSel then Color3.fromRGB(208, 178, 86) else Color3.fromRGB(72, 82, 106), 1.2)
		cBtn.MouseButton1Click:Connect(function()
			titleCategoryFilter = catName
			savedModalScrollY["Titles"] = 0
			renderTitlesModal()
		end)
	end

	local queryLower = string.lower(string.gsub(titleSearchQuery, "^%s*(.-)%s*$", "%1"))
	local shownTitles = 0
	for _, def in ipairs(TitleRegistry.LIST) do
		local isUnlocked = p.unlockedTitles and p.unlockedTitles[def.id] == true
		if titleUnlockedOnly and not isUnlocked then
			continue
		end
		if titleCategoryFilter ~= "All" and def.category ~= titleCategoryFilter then
			continue
		end
		if queryLower ~= "" then
			local haystack = string.lower(string.format("%s %s %s %s", tostring(def.number), tostring(def.name), tostring(def.category), tostring(def.requirement)))
			if not string.find(haystack, queryLower, 1, true) then
				continue
			end
		end
		shownTitles += 1
		local isEq = (p.equippedTitleId == def.id)
		local row = Instance.new("Frame")
		row.Name = "TitleRow_" .. def.id
		row.Size = UDim2.new(1, -8, 0, 56)
		row.BackgroundColor3 = if isEq then Color3.fromRGB(48, 44, 68) elseif isUnlocked then Color3.fromRGB(26, 30, 42) else Color3.fromRGB(18, 20, 28)
		row.Parent = sc
		styleCorner(row, 6)
		styleStroke(row, if isEq then Color3.fromRGB(112, 198, 142) elseif isUnlocked then Color3.fromRGB(82, 92, 118) else Color3.fromRGB(44, 48, 62), 1.0)

		local lbl = Instance.new("TextLabel")
		lbl.Position = UDim2.fromOffset(10, 6)
		lbl.Size = UDim2.new(1, -116, 0, 20)
		lbl.BackgroundTransparency = 1
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.TextTruncate = Enum.TextTruncate.AtEnd
		lbl.Font = Enum.Font.GothamBlack
		lbl.TextSize = 13
		lbl.TextStrokeTransparency = 1
		lbl.TextColor3 = if isUnlocked then clampMatteInk(TitleRegistry.hexToColor3(def.hex)) else Color3.fromRGB(118, 124, 142)
		lbl.Text = string.format("%s %s (%s)", def.number, def.name, def.category)
		lbl.Parent = row

		local req = Instance.new("TextLabel")
		req.Position = UDim2.fromOffset(10, 28)
		req.Size = UDim2.new(1, -116, 0, 22)
		req.BackgroundTransparency = 1
		req.TextXAlignment = Enum.TextXAlignment.Left
		req.TextWrapped = true
		req.TextTruncate = Enum.TextTruncate.AtEnd
		req.Font = Enum.Font.Gotham
		req.TextSize = 11
		req.TextStrokeTransparency = 1
		req.TextColor3 = Color3.fromRGB(168, 174, 192)
		req.Text = def.requirement
		req.Parent = row

		local btn = Instance.new("TextButton")
		btn.Position = UDim2.new(1, -100, 0.5, -22)
		btn.Size = UDim2.fromOffset(92, 44)
		btn.BackgroundColor3 = if isEq then Color3.fromRGB(62, 162, 98) elseif isUnlocked then Color3.fromRGB(214, 172, 48) else Color3.fromRGB(42, 44, 56)
		btn.Font = Enum.Font.GothamBlack
		btn.TextSize = 11
		btn.TextStrokeTransparency = 1
		btn.TextColor3 = if isUnlocked and not isEq then Color3.fromRGB(16, 16, 22) else Color3.fromRGB(214, 214, 216)
		btn.Text = if isEq then "EQUIPPED" elseif isUnlocked then "EQUIP" else "LOCKED"
		btn.Parent = row
		styleCorner(btn, 5)
		styleStroke(btn, Color3.fromRGB(28, 32, 44), 1.0)
		if isUnlocked and not isEq then
			btn.MouseButton1Click:Connect(function()
				Remotes.getEvent("TitleAction"):FireServer({ action = "Equip", titleId = def.id })
			end)
		end
	end

	if shownTitles == 0 then
		local emptyT = Instance.new("TextLabel")
		emptyT.Size = UDim2.new(1, -8, 0, 28)
		emptyT.BackgroundTransparency = 1
		emptyT.TextXAlignment = Enum.TextXAlignment.Left
		emptyT.Font = Enum.Font.GothamBold
		emptyT.TextSize = 11
		emptyT.TextStrokeTransparency = 1
		emptyT.TextColor3 = Color3.fromRGB(162, 174, 192)
		emptyT.Text = "No titles match your current search or filter."
		emptyT.Parent = sc
	end
end

-- 5. Promo Codes Modal (Zero Normal-Player '/' Commands!)
local function renderCodesModal()
	clearChildren(modalContent)
	local p = latestState and latestState.profile
	local redeemedMap = (p and p.redeemedCodes) or {}
	modalTitle.Text = "REDEEM PROMO CODES"
	modalSub.Text = "Enter a Promo Code or tap a starter pill below (One-time per account · Zero '/' chat commands)."

	local sc = makeScroller(modalContent)

	local inputRow = Instance.new("Frame")
	inputRow.Size = UDim2.new(1, -8, 0, 46)
	inputRow.BackgroundTransparency = 1
	inputRow.Parent = sc

	local box = Instance.new("TextBox")
	box.Position = UDim2.fromOffset(0, 1)
	box.Size = UDim2.new(0.68, -6, 0, 44)
	box.BackgroundColor3 = Color3.fromRGB(26, 28, 40)
	box.Font = Enum.Font.GothamBlack
	box.TextSize = 15
	box.TextStrokeTransparency = 1
	box.TextColor3 = Color3.fromRGB(214, 214, 216)
	box.PlaceholderColor3 = Color3.fromRGB(132, 142, 158)
	box.PlaceholderText = "Enter Promo Code (e.g. TAROTS500)..."
	box.ClearTextOnFocus = false
	box.Text = ""
	box.Parent = inputRow
	styleCorner(box, 8)
	styleStroke(box, Color3.fromRGB(98, 198, 214), 1.5)

	local function submitCode()
		local trimmed = string.gsub(box.Text, "^%s*(.-)%s*$", "%1")
		if trimmed ~= "" then
			Remotes.getEvent("PromoCodeAction"):FireServer({ code = trimmed })
			box.Text = ""
		end
	end

	local btn = Instance.new("TextButton")
	btn.Position = UDim2.new(0.68, 0, 0, 1)
	btn.Size = UDim2.new(0.32, 0, 0, 44)
	btn.BackgroundColor3 = Color3.fromRGB(68, 196, 118)
	btn.Font = Enum.Font.GothamBlack
	btn.TextSize = 14
	btn.TextStrokeTransparency = 1
	btn.TextColor3 = Color3.fromRGB(12, 22, 16)
	btn.Text = "REDEEM"
	btn.Parent = inputRow
	styleCorner(btn, 8)
	styleStroke(btn, Color3.fromRGB(108, 212, 148), 1.2)
	btn.MouseButton1Click:Connect(submitCode)
	box.FocusLost:Connect(function(enterPressed: boolean)
		if enterPressed then
			submitCode()
		end
	end)

	local pillsHdr = Instance.new("TextLabel")
	pillsHdr.Size = UDim2.new(1, -8, 0, 22)
	pillsHdr.BackgroundTransparency = 1
	pillsHdr.TextXAlignment = Enum.TextXAlignment.Left
	pillsHdr.Font = Enum.Font.GothamBlack
	pillsHdr.TextSize = 11
	pillsHdr.TextStrokeTransparency = 1
	pillsHdr.TextColor3 = Color3.fromRGB(214, 186, 98)
	pillsHdr.Text = "STARTER PROMO CODES (TAP TO FILL):"
	pillsHdr.Parent = sc

	local starterCodes = {
		"FIRSTSEA2026",
		"RELICHUNTER",
		"TAROTS500",
		"VERITSBOOST",
		"STATRESET",
		"LINEAGEREROLL",
		"AURA2X",
	}
	local pillGridFrame = Instance.new("Frame")
	local pRows = math.ceil(#starterCodes / 2)
	pillGridFrame.Size = UDim2.new(1, -8, 0, pRows * 44 + (pRows - 1) * 6)
	pillGridFrame.BackgroundTransparency = 1
	pillGridFrame.Parent = sc
	local pGrid = Instance.new("UIGridLayout")
	pGrid.CellSize = UDim2.new(0.5, -4, 0, 44)
	pGrid.CellPadding = UDim2.fromOffset(6, 6)
	pGrid.FillDirection = Enum.FillDirection.Horizontal
	pGrid.FillDirectionMaxCells = 2
	pGrid.SortOrder = Enum.SortOrder.LayoutOrder
	pGrid.Parent = pillGridFrame

	for idx, codeStr in ipairs(starterCodes) do
		local isUsed = redeemedMap[codeStr] == true
		local pill = Instance.new("TextButton")
		pill.LayoutOrder = idx
		pill.Size = UDim2.new(0.5, -4, 0, 44)
		pill.BackgroundColor3 = if isUsed then Color3.fromRGB(28, 32, 40) else Color3.fromRGB(32, 42, 58)
		pill.Font = Enum.Font.GothamBold
		pill.TextSize = 11
		pill.TextWrapped = true
		pill.TextStrokeTransparency = 1
		pill.TextColor3 = if isUsed then Color3.fromRGB(132, 140, 154) else Color3.fromRGB(204, 214, 216)
		pill.Text = if isUsed then (codeStr .. " [REDEEMED]") else codeStr
		pill.Parent = pillGridFrame
		styleCorner(pill, 6)
		styleStroke(pill, if isUsed then Color3.fromRGB(64, 70, 82) else Color3.fromRGB(96, 152, 198), 1.1)
		pill.MouseButton1Click:Connect(function()
			if not isUsed then
				box.Text = codeStr
			end
		end)
	end
end

-- 6. JourneyMap Nautical Chart (All 21 Islands + 2D Mini-Chart + Home Anchor Pin + Active Phenomenon)
local function renderJourneyMapModal()
	clearChildren(modalContent)
	local p = latestState and latestState.profile
	local homeId = if p then p.homeIslandId else "tingen_docks"
	local dayInfo = if latestClock
		then string.format("Day %d/20 (%s) · Phenomenon: %s", latestClock.daySlot, if latestClock.isNight then "Night" else "Daylight", latestClock.activePhenomenonName or "None (Quiet Day)")
		else "First Sea Chart"

	modalTitle.Text = "JOURNEYMAP · FIRST SEA NAUTICAL CHART (21 ISLANDS)"
	modalSub.Text = dayInfo

	local playerPos: Vector3? = nil
	local ch = Players.LocalPlayer.Character
	local hrp = if ch then ch:FindFirstChild("HumanoidRootPart") else nil
	if hrp and hrp:IsA("BasePart") then
		playerPos = hrp.Position
	end

	local sc = makeScroller(modalContent)

	-- Compact 2D Nautical Mini-Chart Header
	local minX, maxX, minZ, maxZ = math.huge, -math.huge, math.huge, -math.huge
	for _, isl in ipairs(Islands.LIST) do
		minX = math.min(minX, isl.center.X)
		maxX = math.max(maxX, isl.center.X)
		minZ = math.min(minZ, isl.center.Z)
		maxZ = math.max(maxZ, isl.center.Z)
	end
	local spanX = math.max(1, maxX - minX)
	local spanZ = math.max(1, maxZ - minZ)
	local chart = Instance.new("Frame")
	chart.Name = "NauticalMiniChart"
	chart.Size = UDim2.new(1, -8, 0, 88)
	chart.BackgroundColor3 = Color3.fromRGB(14, 24, 36)
	chart.BorderSizePixel = 0
	chart.Parent = sc
	styleCorner(chart, 7)
	styleStroke(chart, Color3.fromRGB(82, 128, 162), 1.2)
	local chartLbl = Instance.new("TextLabel")
	chartLbl.Position = UDim2.fromOffset(8, 3)
	chartLbl.Size = UDim2.new(1, -16, 0, 14)
	chartLbl.BackgroundTransparency = 1
	chartLbl.TextXAlignment = Enum.TextXAlignment.Left
	chartLbl.Font = Enum.Font.GothamBlack
	chartLbl.TextSize = 10
	chartLbl.TextStrokeTransparency = 1
	chartLbl.TextColor3 = Color3.fromRGB(168, 198, 214)
	chartLbl.Text = "FIRST SEA 2D CHART (21 ISLANDS · GOLD = YOU)"
	chartLbl.Parent = chart

	for _, isl in ipairs(Islands.LIST) do
		local nx = 0.06 + ((isl.center.X - minX) / spanX) * 0.88
		local nz = 0.22 + ((isl.center.Z - minZ) / spanZ) * 0.68
		local pin = Instance.new("Frame")
		pin.AnchorPoint = Vector2.new(0.5, 0.5)
		pin.Position = UDim2.fromScale(nx, nz)
		pin.Size = if isl.id == homeId then UDim2.fromOffset(7, 7) else UDim2.fromOffset(5, 5)
		pin.BackgroundColor3 = if isl.id == homeId then Color3.fromRGB(112, 212, 168) else clampMatteInk(isl.accentColor)
		pin.BorderSizePixel = 0
		pin.Parent = chart
		styleCorner(pin, 4)
	end
	if playerPos then
		local px = math.clamp(0.06 + ((playerPos.X - minX) / spanX) * 0.88, 0.04, 0.96)
		local pz = math.clamp(0.22 + ((playerPos.Z - minZ) / spanZ) * 0.68, 0.18, 0.92)
		local youPin = Instance.new("Frame")
		youPin.AnchorPoint = Vector2.new(0.5, 0.5)
		youPin.Position = UDim2.fromScale(px, pz)
		youPin.Size = UDim2.fromOffset(8, 8)
		youPin.BackgroundColor3 = Color3.fromRGB(216, 188, 72)
		youPin.BorderSizePixel = 0
		youPin.ZIndex = 3
		youPin.Parent = chart
		styleCorner(youPin, 4)
	end

	for _, isl in ipairs(Islands.LIST) do
		local isHome = (isl.id == homeId)
		local distTag = ""
		if playerPos then
			local d = math.floor((Vector3.new(playerPos.X, 0, playerPos.Z) - Vector3.new(isl.center.X, 0, isl.center.Z)).Magnitude)
			distTag = string.format(" · %d studs", d)
		end
		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, -8, 0, 60)
		row.BackgroundColor3 = if isHome then Color3.fromRGB(28, 48, 62) else Color3.fromRGB(22, 26, 38)
		row.Parent = sc
		styleCorner(row, 6)
		styleStroke(row, clampMatteInk(isl.accentColor), if isHome then 2.2 else 1.2)

		local lbl = Instance.new("TextLabel")
		lbl.Position = UDim2.fromOffset(10, 6)
		lbl.Size = UDim2.new(1, -116, 0, 22)
		lbl.BackgroundTransparency = 1
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.TextTruncate = Enum.TextTruncate.AtEnd
		lbl.Font = Enum.Font.GothamBlack
		lbl.TextSize = 12
		lbl.TextStrokeTransparency = 1
		lbl.TextColor3 = if isl.index == 2 then Color3.fromRGB(214, 186, 88) else clampMatteInk(isl.accentColor)
		lbl.Text = string.format("#%d %s (Lv %d-%d)%s", isl.index, isl.name, isl.minLevel, isl.maxLevel, distTag)
		lbl.Parent = row

		local metaParts: { string } = {}
		if isHome then
			table.insert(metaParts, "[HOME]")
		elseif isl.hasCaves then
			table.insert(metaParts, "[CAVES]")
		end
		local qEntry = QuestGiverAtlas.getByFirstSeaIndex(isl.index)
		if qEntry then
			local doneMap = (p and p.completedIslandQuests and p.completedIslandQuests[qEntry.IslandId]) or {}
			local doneCnt = 0
			for _, qSpec in ipairs(qEntry.Quests) do
				if (doneMap[qSpec.QuestId] or 0) > 0 then
					doneCnt += 1
				end
			end
			table.insert(metaParts, string.format("[!] (%d/%d)", doneCnt, #qEntry.Quests))
		end
		if isl.index == 2 then
			table.insert(metaParts, "[TAROT+ALEMBIC SANCTUM]")
		end
		if #metaParts == 0 then
			table.insert(metaParts, "First Sea Harbor")
		end

		local subLbl = Instance.new("TextLabel")
		subLbl.Position = UDim2.fromOffset(10, 30)
		subLbl.Size = UDim2.new(1, -116, 0, 22)
		subLbl.BackgroundTransparency = 1
		subLbl.TextXAlignment = Enum.TextXAlignment.Left
		subLbl.TextTruncate = Enum.TextTruncate.AtEnd
		subLbl.Font = Enum.Font.Gotham
		subLbl.TextSize = 11
		subLbl.TextStrokeTransparency = 1
		subLbl.TextColor3 = Color3.fromRGB(174, 186, 204)
		subLbl.Text = table.concat(metaParts, " · ")
		subLbl.Parent = row

		local sail = Instance.new("TextButton")
		sail.Position = UDim2.new(1, -100, 0.5, -22)
		sail.Size = UDim2.fromOffset(92, 44)
		sail.BackgroundColor3 = Color3.fromRGB(214, 172, 48)
		sail.Font = Enum.Font.GothamBlack
		sail.TextSize = 11
		sail.TextStrokeTransparency = 1
		sail.TextColor3 = Color3.fromRGB(16, 16, 22)
		sail.Text = "SAIL TO"
		sail.Parent = row
		styleCorner(sail, 5)
		styleStroke(sail, Color3.fromRGB(28, 32, 44), 1.0)
		sail.MouseButton1Click:Connect(function()
			Remotes.getEvent("HarborAction"):FireServer({ action = "WarpIsland", islandId = isl.id })
			HudAndMenus.closeModal()
		end)
	end
end

-- 6B. Mutual Allies Modal (Blox-Fruits Style + Stacking +6% Self / +3% Radiated Duo Resonance)
local function renderAlliesModal()
	clearChildren(modalContent)
	local duoActive = latestState and latestState.selfDuoResonance == true
	local selfB = (latestState and tonumber(latestState.duoSelfBonus)) or 0
	local radStacks = (latestState and tonumber(latestState.duoRadiatedStacks)) or 0
	local radB = (latestState and tonumber(latestState.duoRadiatedBonus)) or 0
	local totalB = (latestState and tonumber(latestState.duoTotalBonus)) or 0
	modalTitle.Text = "MUTUAL ALLIES & INVITES"
	modalSub.Text = if duoActive
		then string.format("ALLY DUO ACTIVE: +%d%% TOTAL (+%d%% Self + +%d%%×%d Radiated · <=180 studs · Mutual Allies only)", math.floor(totalB * 100 + 0.5), math.floor(selfB * 100 + 0.5), 3, radStacks)
		else "Mutual Allies only (<=180 studs): +6% Self when paired + +3%×N diminished aura from active paired Allies (zero enemy/stranger buff)."

	local sc = makeScroller(modalContent)
	local allySet: { [number]: boolean } = {}
	local allies = (latestAllySync and latestAllySync.allies) or {}
	local pending = (latestAllySync and latestAllySync.pendingInvites) or {}

	if #pending > 0 then
		local pHdr = Instance.new("TextLabel")
		pHdr.Size = UDim2.new(1, -8, 0, 24)
		pHdr.BackgroundTransparency = 1
		pHdr.TextXAlignment = Enum.TextXAlignment.Left
		pHdr.Font = Enum.Font.GothamBlack
		pHdr.TextSize = 12
		pHdr.TextStrokeTransparency = 1
		pHdr.TextColor3 = Color3.fromRGB(102, 206, 216)
		pHdr.Text = "PENDING ALLY INVITES"
		pHdr.Parent = sc

		for _, inv in ipairs(pending) do
			local row = Instance.new("Frame")
			row.Size = UDim2.new(1, -8, 0, 56)
			row.BackgroundColor3 = Color3.fromRGB(24, 34, 48)
			row.Parent = sc
			styleCorner(row, 6)
			styleStroke(row, Color3.fromRGB(102, 206, 216), 1.3)

			local lbl = Instance.new("TextLabel")
			lbl.Position = UDim2.fromOffset(10, 0)
			lbl.Size = UDim2.new(1, -184, 1, 0)
			lbl.BackgroundTransparency = 1
			lbl.TextXAlignment = Enum.TextXAlignment.Left
			lbl.TextTruncate = Enum.TextTruncate.AtEnd
			lbl.Font = Enum.Font.GothamBold
			lbl.TextSize = 12
			lbl.TextStrokeTransparency = 1
			lbl.TextColor3 = Color3.fromRGB(214, 214, 216)
			lbl.Text = string.format("%s (%ds left)", tostring(inv.name), tonumber(inv.expiresIn) or 0)
			lbl.Parent = row

			local acc = Instance.new("TextButton")
			acc.Position = UDim2.new(1, -172, 0.5, -22)
			acc.Size = UDim2.fromOffset(80, 44)
			acc.BackgroundColor3 = Color3.fromRGB(58, 178, 98)
			acc.Font = Enum.Font.GothamBlack
			acc.TextSize = 11
			acc.TextStrokeTransparency = 1
			acc.TextColor3 = Color3.fromRGB(214, 214, 216)
			acc.Text = "ACCEPT"
			acc.Parent = row
			styleCorner(acc, 5)
			styleStroke(acc, Color3.fromRGB(24, 30, 40), 1.0)
			acc.MouseButton1Click:Connect(function()
				Remotes.getEvent("AllyAction"):FireServer({ action = "Accept", targetUserId = inv.userId })
			end)

			local dec = Instance.new("TextButton")
			dec.Position = UDim2.new(1, -84, 0.5, -22)
			dec.Size = UDim2.fromOffset(76, 44)
			dec.BackgroundColor3 = Color3.fromRGB(168, 52, 62)
			dec.Font = Enum.Font.GothamBlack
			dec.TextSize = 11
			dec.TextStrokeTransparency = 1
			dec.TextColor3 = Color3.fromRGB(214, 214, 216)
			dec.Text = "DECLINE"
			dec.Parent = row
			styleCorner(dec, 5)
			styleStroke(dec, Color3.fromRGB(24, 30, 40), 1.0)
			dec.MouseButton1Click:Connect(function()
				Remotes.getEvent("AllyAction"):FireServer({ action = "Decline", targetUserId = inv.userId })
			end)
		end
	end

	local aHdr = Instance.new("TextLabel")
	aHdr.Size = UDim2.new(1, -8, 0, 24)
	aHdr.BackgroundTransparency = 1
	aHdr.TextXAlignment = Enum.TextXAlignment.Left
	aHdr.Font = Enum.Font.GothamBlack
	aHdr.TextSize = 12
	aHdr.TextStrokeTransparency = 1
	aHdr.TextColor3 = Color3.fromRGB(118, 214, 152)
	aHdr.Text = string.format("CURRENT MUTUAL ALLIES (%d) · Radiated: +%d%%", #allies, math.floor(radB * 100 + 0.5))
	aHdr.Parent = sc

	if #allies == 0 then
		local empty = Instance.new("TextLabel")
		empty.Size = UDim2.new(1, -8, 0, 34)
		empty.BackgroundColor3 = Color3.fromRGB(22, 24, 34)
		empty.Font = Enum.Font.Gotham
		empty.TextSize = 12
		empty.TextStrokeTransparency = 1
		empty.TextColor3 = Color3.fromRGB(164, 172, 192)
		empty.Text = "No mutual allies yet. Invite a player below."
		empty.Parent = sc
		styleCorner(empty, 6)
	else
		for _, a in ipairs(allies) do
			allySet[a.userId] = true
			local distNum = tonumber(a.distance) or -1
			local inRange = (distNum >= 0 and distNum <= 180)
			local distTxt = if distNum >= 0 then string.format("%d studs", distNum) else "—"
			local row = Instance.new("Frame")
			row.Size = UDim2.new(1, -8, 0, 56)
			row.BackgroundColor3 = if duoActive and inRange
				then Color3.fromRGB(20, 46, 36)
				elseif inRange then Color3.fromRGB(22, 36, 32)
				else Color3.fromRGB(22, 26, 34)
			row.Parent = sc
			styleCorner(row, 6)
			styleStroke(row, if duoActive and inRange
				then Color3.fromRGB(82, 212, 148)
				elseif inRange then Color3.fromRGB(72, 178, 118)
				else Color3.fromRGB(68, 78, 96), if duoActive and inRange then 1.6 else 1.2)

			local lbl = Instance.new("TextLabel")
			lbl.Position = UDim2.fromOffset(10, 0)
			lbl.Size = UDim2.new(1, -112, 1, 0)
			lbl.BackgroundTransparency = 1
			lbl.TextXAlignment = Enum.TextXAlignment.Left
			lbl.TextWrapped = true
			lbl.TextTruncate = Enum.TextTruncate.AtEnd
			lbl.Font = Enum.Font.GothamBold
			lbl.TextSize = 12
			lbl.TextStrokeTransparency = 1
			lbl.TextColor3 = if inRange then Color3.fromRGB(204, 216, 208) else Color3.fromRGB(168, 178, 194)
			lbl.Text = string.format("%s · %s%s", tostring(a.name), distTxt, if duoActive and inRange then string.format(" · [ALLY DUO +%d%%]", math.floor(totalB * 100 + 0.5)) else (if inRange then " · [<=180 studs]" else " · [>180 studs]"))
			lbl.Parent = row

			local unally = Instance.new("TextButton")
			unally.Position = UDim2.new(1, -98, 0.5, -22)
			unally.Size = UDim2.fromOffset(90, 44)
			unally.BackgroundColor3 = Color3.fromRGB(168, 52, 62)
			unally.Font = Enum.Font.GothamBlack
			unally.TextSize = 11
			unally.TextStrokeTransparency = 1
			unally.TextColor3 = Color3.fromRGB(214, 214, 216)
			unally.Text = "UNALLY"
			unally.Parent = row
			styleCorner(unally, 5)
			styleStroke(unally, Color3.fromRGB(24, 30, 40), 1.0)
			unally.MouseButton1Click:Connect(function()
				Remotes.getEvent("AllyAction"):FireServer({ action = "Unally", targetUserId = a.userId })
			end)
		end
	end

	local nHdr = Instance.new("TextLabel")
	nHdr.Size = UDim2.new(1, -8, 0, 24)
	nHdr.BackgroundTransparency = 1
	nHdr.TextXAlignment = Enum.TextXAlignment.Left
	nHdr.Font = Enum.Font.GothamBlack
	nHdr.TextSize = 12
	nHdr.TextStrokeTransparency = 1
	nHdr.TextColor3 = Color3.fromRGB(214, 186, 98)
	nHdr.Text = "PLAYERS IN SERVER"
	nHdr.Parent = sc

	local localP = Players.LocalPlayer
	local myHrp = localP.Character and localP.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local foundOther = false
	for _, other in ipairs(Players:GetPlayers()) do
		if other ~= localP and not allySet[other.UserId] then
			foundOther = true
			local oHrp = other.Character and other.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local distStr = if myHrp and oHrp then string.format("%d studs", math.floor((oHrp.Position - myHrp.Position).Magnitude + 0.5)) else "—"
			local row = Instance.new("Frame")
			row.Size = UDim2.new(1, -8, 0, 56)
			row.BackgroundColor3 = Color3.fromRGB(22, 24, 34)
			row.Parent = sc
			styleCorner(row, 6)

			local lbl = Instance.new("TextLabel")
			lbl.Position = UDim2.fromOffset(10, 0)
			lbl.Size = UDim2.new(1, -112, 1, 0)
			lbl.BackgroundTransparency = 1
			lbl.TextXAlignment = Enum.TextXAlignment.Left
			lbl.TextTruncate = Enum.TextTruncate.AtEnd
			lbl.Font = Enum.Font.GothamBold
			lbl.TextSize = 12
			lbl.TextStrokeTransparency = 1
			lbl.TextColor3 = Color3.fromRGB(214, 214, 216)
			lbl.Text = string.format("%s · %s", other.Name, distStr)
			lbl.Parent = row

			local invBtn = Instance.new("TextButton")
			invBtn.Position = UDim2.new(1, -98, 0.5, -22)
			invBtn.Size = UDim2.fromOffset(90, 44)
			invBtn.BackgroundColor3 = Color3.fromRGB(68, 152, 214)
			invBtn.Font = Enum.Font.GothamBlack
			invBtn.TextSize = 11
			invBtn.TextStrokeTransparency = 1
			invBtn.TextColor3 = Color3.fromRGB(214, 214, 216)
			invBtn.Text = "INVITE"
			invBtn.Parent = row
			styleCorner(invBtn, 5)
			styleStroke(invBtn, Color3.fromRGB(24, 30, 40), 1.0)
			invBtn.MouseButton1Click:Connect(function()
				Remotes.getEvent("AllyAction"):FireServer({ action = "Invite", targetUserId = other.UserId })
			end)
		end
	end
	if not foundOther then
		local solo = Instance.new("TextLabel")
		solo.Size = UDim2.new(1, -8, 0, 32)
		solo.BackgroundTransparency = 1
		solo.Font = Enum.Font.Gotham
		solo.TextSize = 12
		solo.TextStrokeTransparency = 1
		solo.TextColor3 = Color3.fromRGB(164, 172, 192)
		solo.Text = "No other unallied players currently in this server."
		solo.Parent = sc
	end
end

-- 6C. Safe-Zone Trading Table Modal (2-Column Offer + <= 40% Parity Meter + 3s Countdown)
local function renderTradingTableModal()
	clearChildren(modalContent)
	local p = latestState and latestState.profile
	local t = latestTradeSync or { active = false }

	modalTitle.Text = "SAFE-ZONE TRADING TABLE (MAX 4 ITEMS · <= 40% PARITY)"
	if not t.active then
		modalSub.Text = "Stand within 25 studs of a Safe-Zone Trading Table (#0, #6, or unvaulted #21) and send/accept a Trade Invite."
		local sc = makeScroller(modalContent)

		-- Gather incoming invites defensively (TradingService sends incomingInvites)
		local invites: { { userId: number, name: string, expiresIn: number } } = {}
		local listRaw = t.incomingInvites or t.pendingInvites
		if typeof(listRaw) == "table" then
			for _, inv in ipairs(listRaw) do
				if typeof(inv) == "table" then
					local uid = tonumber(inv.fromUserId) or tonumber(inv.userId)
					if uid then
						table.insert(invites, {
							userId = uid,
							name = tostring(inv.fromName or inv.name or "Player"),
							expiresIn = tonumber(inv.expiresIn) or 15,
						})
					end
				end
			end
		elseif typeof(t.incomingInvite) == "table" then
			local inv = t.incomingInvite
			local uid = tonumber(inv.fromUserId) or tonumber(inv.userId)
			if uid then
				table.insert(invites, {
					userId = uid,
					name = tostring(inv.fromName or inv.name or "Player"),
					expiresIn = tonumber(inv.expiresIn) or 15,
				})
			end
		elseif typeof(t.pendingInvite) == "table" then
			local inv = t.pendingInvite
			local uid = tonumber(inv.fromUserId) or tonumber(inv.userId)
			if uid then
				table.insert(invites, {
					userId = uid,
					name = tostring(inv.fromName or inv.name or "Player"),
					expiresIn = tonumber(inv.expiresIn) or 15,
				})
			end
		end

		if #invites > 0 then
			local iHdr = Instance.new("TextLabel")
			iHdr.Size = UDim2.new(1, -8, 0, 22)
			iHdr.BackgroundTransparency = 1
			iHdr.TextXAlignment = Enum.TextXAlignment.Left
			iHdr.Font = Enum.Font.GothamBlack
			iHdr.TextSize = 12
			iHdr.TextStrokeTransparency = 1
			iHdr.TextColor3 = Color3.fromRGB(82, 206, 216)
			iHdr.Text = "INCOMING TRADE INVITES"
			iHdr.Parent = sc

			for _, inv in ipairs(invites) do
				local row = Instance.new("Frame")
				row.Size = UDim2.new(1, -8, 0, 56)
				row.BackgroundColor3 = Color3.fromRGB(20, 34, 48)
				row.Parent = sc
				styleCorner(row, 6)
				styleStroke(row, Color3.fromRGB(82, 206, 216), 1.5)

				local lbl = Instance.new("TextLabel")
				lbl.Position = UDim2.fromOffset(10, 0)
				lbl.Size = UDim2.new(1, -184, 1, 0)
				lbl.BackgroundTransparency = 1
				lbl.TextXAlignment = Enum.TextXAlignment.Left
				lbl.TextTruncate = Enum.TextTruncate.AtEnd
				lbl.Font = Enum.Font.GothamBold
				lbl.TextSize = 12
				lbl.TextStrokeTransparency = 1
				lbl.TextColor3 = Color3.fromRGB(214, 214, 216)
				lbl.Text = string.format("%s invited you to trade (%ds)", inv.name, math.max(0, math.floor(inv.expiresIn)))
				lbl.Parent = row

				local accBtn = Instance.new("TextButton")
				accBtn.Position = UDim2.new(1, -172, 0.5, -22)
				accBtn.Size = UDim2.fromOffset(80, 44)
				accBtn.BackgroundColor3 = Color3.fromRGB(48, 178, 98)
				accBtn.Font = Enum.Font.GothamBlack
				accBtn.TextSize = 11
				accBtn.TextStrokeTransparency = 1
				accBtn.TextColor3 = Color3.fromRGB(214, 214, 216)
				accBtn.Text = "ACCEPT"
				accBtn.Parent = row
				styleCorner(accBtn, 5)
				styleStroke(accBtn, Color3.fromRGB(14, 16, 24), 1.2)
				accBtn.MouseButton1Click:Connect(function()
					myTradeOffer = {}
					tradeInviteBanner.Visible = false
					Remotes.getEvent("TradeAction"):FireServer({ action = "AcceptInvite", partnerUserId = inv.userId })
				end)

				local decBtn = Instance.new("TextButton")
				decBtn.Position = UDim2.new(1, -84, 0.5, -22)
				decBtn.Size = UDim2.fromOffset(76, 44)
				decBtn.BackgroundColor3 = Color3.fromRGB(168, 52, 62)
				decBtn.Font = Enum.Font.GothamBlack
				decBtn.TextSize = 11
				decBtn.TextStrokeTransparency = 1
				decBtn.TextColor3 = Color3.fromRGB(214, 214, 216)
				decBtn.Text = "DECLINE"
				decBtn.Parent = row
				styleCorner(decBtn, 5)
				styleStroke(decBtn, Color3.fromRGB(14, 16, 24), 1.2)
				decBtn.MouseButton1Click:Connect(function()
					tradeInviteBanner.Visible = false
					latestTradeSync = { active = false }
					Remotes.getEvent("TradeAction"):FireServer({ action = "DeclineInvite", partnerUserId = inv.userId })
					renderTradingTableModal()
				end)
			end
		end

		local inviteNearest = Instance.new("TextButton")
		inviteNearest.Size = UDim2.new(1, -8, 0, 46)
		inviteNearest.BackgroundColor3 = Color3.fromRGB(58, 168, 112)
		inviteNearest.Font = Enum.Font.GothamBlack
		inviteNearest.TextSize = 13
		inviteNearest.TextWrapped = true
		inviteNearest.TextStrokeTransparency = 1
		inviteNearest.TextColor3 = Color3.fromRGB(214, 214, 216)
		inviteNearest.Text = "INVITE NEAREST PLAYER AT TRADING TABLE"
		inviteNearest.Parent = sc
		styleCorner(inviteNearest, 8)
		styleStroke(inviteNearest, Color3.fromRGB(118, 212, 162), 1.5)
		inviteNearest.MouseButton1Click:Connect(function()
			myTradeOffer = {}
			Remotes.getEvent("TradeAction"):FireServer({ action = "Invite" })
		end)

		local pHdr = Instance.new("TextLabel")
		pHdr.Size = UDim2.new(1, -8, 0, 22)
		pHdr.BackgroundTransparency = 1
		pHdr.TextXAlignment = Enum.TextXAlignment.Left
		pHdr.Font = Enum.Font.GothamBlack
		pHdr.TextSize = 12
		pHdr.TextStrokeTransparency = 1
		pHdr.TextColor3 = Color3.fromRGB(214, 174, 48)
		pHdr.Text = "SEND TRADE INVITE"
		pHdr.Parent = sc

		local localP = Players.LocalPlayer
		local myHrp = localP.Character and localP.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local anyOther = false
		for _, other in ipairs(Players:GetPlayers()) do
			if other ~= localP then
				anyOther = true
				local oHrp = other.Character and other.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
				local distStr = if myHrp and oHrp then string.format("%d studs", math.floor((oHrp.Position - myHrp.Position).Magnitude + 0.5)) else "—"
				local pRow = Instance.new("Frame")
				pRow.Size = UDim2.new(1, -8, 0, 56)
				pRow.BackgroundColor3 = Color3.fromRGB(22, 24, 34)
				pRow.Parent = sc
				styleCorner(pRow, 6)
				styleStroke(pRow, Color3.fromRGB(64, 72, 96), 1.2)

				local plbl = Instance.new("TextLabel")
				plbl.Position = UDim2.fromOffset(10, 0)
				plbl.Size = UDim2.new(1, -112, 1, 0)
				plbl.BackgroundTransparency = 1
				plbl.TextXAlignment = Enum.TextXAlignment.Left
				plbl.TextTruncate = Enum.TextTruncate.AtEnd
				plbl.Font = Enum.Font.GothamBold
				plbl.TextSize = 12
				plbl.TextStrokeTransparency = 1
				plbl.TextColor3 = Color3.fromRGB(214, 214, 216)
				plbl.Text = string.format("%s · %s", other.Name, distStr)
				plbl.Parent = pRow

				local invBtn = Instance.new("TextButton")
				invBtn.Position = UDim2.new(1, -98, 0.5, -22)
				invBtn.Size = UDim2.fromOffset(90, 44)
				invBtn.BackgroundColor3 = Color3.fromRGB(68, 152, 214)
				invBtn.Font = Enum.Font.GothamBlack
				invBtn.TextSize = 11
				invBtn.TextStrokeTransparency = 1
				invBtn.TextColor3 = Color3.fromRGB(214, 214, 216)
				invBtn.Text = "INVITE"
				invBtn.Parent = pRow
				styleCorner(invBtn, 5)
				styleStroke(invBtn, Color3.fromRGB(24, 30, 40), 1.0)
				invBtn.MouseButton1Click:Connect(function()
					myTradeOffer = {}
					Remotes.getEvent("TradeAction"):FireServer({ action = "Invite", partnerUserId = other.UserId })
				end)
			end
		end
		if not anyOther then
			local none = Instance.new("TextLabel")
			none.Size = UDim2.new(1, -8, 0, 30)
			none.BackgroundTransparency = 1
			none.Font = Enum.Font.Gotham
			none.TextSize = 12
			none.TextStrokeTransparency = 1
			none.TextColor3 = Color3.fromRGB(164, 172, 192)
			none.Text = "No other players currently in this server."
			none.Parent = sc
		end
		return
	end

	local parityRatio = tonumber(t.parityRatio) or 0
	local parityPct = math.floor(parityRatio * 100 + 0.5)
	local parityOk = t.parityOk ~= false
	modalSub.Text = string.format("Trading with %s  ·  Value Diff: %d%% (%s)", tostring(t.partnerName or "Partner"), parityPct, if parityOk then "OK <= 40%" else "BLOCKED > 40%")

	-- Upper scrollable body (prevents bottom CTA clip on 712x324)
	local tradeSc = makeScroller(modalContent)
	tradeSc.Size = UDim2.new(1, 0, 1, -50)

	local offersRow = Instance.new("Frame")
	offersRow.Size = UDim2.new(1, -8, 0, 132)
	offersRow.BackgroundTransparency = 1
	offersRow.Parent = tradeSc

	local offerLeft = Instance.new("Frame")
	offerLeft.Size = UDim2.new(0.49, -4, 1, 0)
	offerLeft.BackgroundColor3 = Color3.fromRGB(22, 26, 38)
	offerLeft.Parent = offersRow
	styleCorner(offerLeft, 8)
	styleStroke(offerLeft, if t.myReady then Color3.fromRGB(98, 212, 148) else Color3.fromRGB(78, 92, 128), 1.5)

	local offerRight = Instance.new("Frame")
	offerRight.Position = UDim2.new(0.51, 4, 0, 0)
	offerRight.Size = UDim2.new(0.49, -4, 1, 0)
	offerRight.BackgroundColor3 = Color3.fromRGB(22, 26, 38)
	offerRight.Parent = offersRow
	styleCorner(offerRight, 8)
	styleStroke(offerRight, if t.theirReady then Color3.fromRGB(98, 212, 148) else Color3.fromRGB(78, 92, 128), 1.5)

	local function fillOfferList(parent: Frame, title: string, items: { string }, val: number, isMine: boolean)
		local hdr = Instance.new("TextLabel")
		hdr.Position = UDim2.fromOffset(8, 4)
		hdr.Size = UDim2.new(1, -16, 0, 20)
		hdr.BackgroundTransparency = 1
		hdr.TextXAlignment = Enum.TextXAlignment.Left
		hdr.TextTruncate = Enum.TextTruncate.AtEnd
		hdr.Font = Enum.Font.GothamBlack
		hdr.TextSize = 11
		hdr.TextStrokeTransparency = 1
		hdr.TextColor3 = Color3.fromRGB(214, 186, 98)
		hdr.Text = string.format("%s (%d/4) · %d V|", title, #items, val)
		hdr.Parent = parent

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
			local f = DevilFruitRegistry.get(fid)
			local label = if f then f.name else fid
			local itemBtn = Instance.new("TextButton")
			itemBtn.Size = UDim2.new(1, -6, 0, 44)
			itemBtn.BackgroundColor3 = Color3.fromRGB(34, 38, 56)
			itemBtn.Font = Enum.Font.GothamBold
			itemBtn.TextSize = 11
			itemBtn.TextWrapped = true
			itemBtn.TextStrokeTransparency = 1
			itemBtn.TextColor3 = if f then clampMatteInk(f.color) else Color3.fromRGB(214, 214, 216)
			itemBtn.Text = if isMine then (label .. "  [REMOVE]") else label
			itemBtn.Parent = listSc
			styleCorner(itemBtn, 5)
			styleStroke(itemBtn, Color3.fromRGB(72, 82, 108), 1.0)
			if isMine then
				itemBtn.MouseButton1Click:Connect(function()
					local nextOffer: { string } = {}
					for idx, id in ipairs(myTradeOffer) do
						if idx ~= i then table.insert(nextOffer, id) end
					end
					myTradeOffer = nextOffer
					Remotes.getEvent("TradeAction"):FireServer({ action = "SetOffer", items = myTradeOffer })
				end)
			end
		end
	end

	fillOfferList(offerLeft, "YOUR OFFER" .. (if t.myReady then " [READY]" else ""), t.myOffer or {}, tonumber(t.myValue) or 0, true)
	fillOfferList(offerRight, "PARTNER OFFER" .. (if t.theirReady then " [READY]" else ""), t.theirOffer or {}, tonumber(t.theirValue) or 0, false)

	-- Live <= 40% Parity Meter
	local meterBg = Instance.new("Frame")
	meterBg.Size = UDim2.new(1, -8, 0, 24)
	meterBg.BackgroundColor3 = Color3.fromRGB(14, 16, 22)
	meterBg.Parent = tradeSc
	styleCorner(meterBg, 5)
	styleStroke(meterBg, if parityOk then Color3.fromRGB(82, 208, 132) else Color3.fromRGB(214, 68, 72), 1.4)

	local meterFill = Instance.new("Frame")
	meterFill.Size = UDim2.fromScale(math.clamp(parityRatio / 0.40, 0, 1), 1)
	meterFill.BackgroundColor3 = if parityOk then Color3.fromRGB(58, 198, 108) else Color3.fromRGB(208, 56, 62)
	meterFill.BorderSizePixel = 0
	meterFill.Parent = meterBg
	styleCorner(meterFill, 4)

	local meterTxt = Instance.new("TextLabel")
	meterTxt.Size = UDim2.fromScale(1, 1)
	meterTxt.BackgroundTransparency = 1
	meterTxt.Font = Enum.Font.GothamBlack
	meterTxt.TextSize = 11
	meterTxt.TextStrokeTransparency = 1
	meterTxt.TextColor3 = Color3.fromRGB(214, 214, 216)
	local cd = tonumber(t.countdown) or 0
	meterTxt.Text = if cd > 0
		then string.format("STAGE 2: LOCKED COUNTDOWN (%ds)...", cd)
		elseif t.myReady and t.theirReady then "STAGE 2: LOCKING TRADE..."
		else string.format("PARITY: %d%% / 40%% MAX · STAGE 1: READY", parityPct)
	meterTxt.Parent = meterBg

	-- Fruit Storage Bag Picker directly in tradeSc (>= 44px rows)
	if p and p.fruitStorageBag then
		for fid, qty in pairs(p.fruitStorageBag) do
			if qty > 0 then
				local f = DevilFruitRegistry.get(fid)
				local addBtn = Instance.new("TextButton")
				addBtn.Size = UDim2.new(1, -8, 0, 44)
				addBtn.BackgroundColor3 = Color3.fromRGB(36, 28, 52)
				addBtn.Font = Enum.Font.GothamBold
				addBtn.TextSize = 11
				addBtn.TextWrapped = true
				addBtn.TextStrokeTransparency = 1
				addBtn.TextColor3 = if f then clampMatteInk(f.color) else Color3.fromRGB(214, 214, 216)
				addBtn.Text = string.format("ADD: %s (x%d) — %d V|", if f then f.name else fid, qty, if f then f.veritPrice else 0)
				addBtn.Parent = tradeSc
				styleCorner(addBtn, 5)
				styleStroke(addBtn, Color3.fromRGB(92, 74, 128), 1.0)
				addBtn.MouseButton1Click:Connect(function()
					if #myTradeOffer < 4 then
						table.insert(myTradeOffer, fid)
						Remotes.getEvent("TradeAction"):FireServer({ action = "SetOffer", items = myTradeOffer })
					end
				end)
			end
		end
	end

	-- Pinned Bottom CTA Bar: Ready/Confirm + Cancel Buttons (44px tall)
	local readyBtn = Instance.new("TextButton")
	readyBtn.Position = UDim2.new(0, 0, 1, -44)
	readyBtn.Size = UDim2.new(0.68, -4, 0, 44)
	readyBtn.BackgroundColor3 = if not parityOk then Color3.fromRGB(78, 52, 56) elseif t.myReady then Color3.fromRGB(52, 168, 92) else Color3.fromRGB(214, 172, 48)
	readyBtn.Font = Enum.Font.GothamBlack
	readyBtn.TextSize = 12
	readyBtn.TextWrapped = true
	readyBtn.TextStrokeTransparency = 1
	readyBtn.TextColor3 = if not parityOk then Color3.fromRGB(196, 152, 156) elseif t.myReady then Color3.fromRGB(214, 214, 216) else Color3.fromRGB(16, 16, 22)
	readyBtn.Text = if not parityOk then "EXCEEDS 40% PARITY CAP" elseif cd > 0 then string.format("LOCKED (%ds) — CLICK TO ABORT", cd) elseif t.myReady then "READY (CLICK TO UNREADY)" else "READY / CONFIRM"
	readyBtn.AutoButtonColor = parityOk
	readyBtn.Parent = modalContent
	styleCorner(readyBtn, 6)
	styleStroke(readyBtn, Color3.fromRGB(28, 32, 44), 1.1)
	readyBtn.MouseButton1Click:Connect(function()
		if not parityOk then return end
		Remotes.getEvent("TradeAction"):FireServer({ action = "ToggleReady" })
	end)

	local cancelBtn = Instance.new("TextButton")
	cancelBtn.Position = UDim2.new(0.70, 4, 1, -44)
	cancelBtn.Size = UDim2.new(0.30, -4, 0, 44)
	cancelBtn.BackgroundColor3 = Color3.fromRGB(168, 48, 58)
	cancelBtn.Font = Enum.Font.GothamBlack
	cancelBtn.TextSize = 12
	cancelBtn.TextStrokeTransparency = 1
	cancelBtn.TextColor3 = Color3.fromRGB(214, 214, 216)
	cancelBtn.Text = "CANCEL"
	cancelBtn.Parent = modalContent
	styleCorner(cancelBtn, 6)
	styleStroke(cancelBtn, Color3.fromRGB(204, 86, 94), 1.1)
	cancelBtn.MouseButton1Click:Connect(function()
		myTradeOffer = {}
		Remotes.getEvent("TradeAction"):FireServer({ action = "Cancel" })
	end)
end

-- 7. NPC Station Modals (Quest Giver, Boat Dealer, Sword Seller + 100 V| Grapple, Fruit Gacha/Trader, Settings)
local function renderStationModal(name: string, meta: any)
	clearChildren(modalContent)
	local sc = makeScroller(modalContent)
	local p = latestState and latestState.profile

	if name == "QuestGiver" then
		QuestAndApothecaryUI.renderQuestGiverModal(sc, modalTitle, modalSub, meta, p, HudAndMenus.closeModal)

	elseif name == "PathwaySanctum" or name == "OrderMentor" then
		local m = meta or {}
		activeModalMeta = m
		QuestAndApothecaryUI.renderPathwaySanctumModal(sc, modalTitle, modalSub, m, p, function()
			renderStationModal(name, m)
		end)

	elseif name == "ApothecaryCauldron" then
		QuestAndApothecaryUI.renderApothecaryModal(sc, modalTitle, modalSub, p, function()
			renderStationModal(name, meta)
		end)

	elseif name == "DevArsenal" then
		if not isAuthDevLocal then
			modalTitle.Text = "ACCESS DENIED"
			modalSub.Text = "Requires Server AdminWhitelist LeadDev/Owner authorization."
			return
		end
		local flags = (latestDevArsenal and latestDevArsenal.devFlags) or (latestState and latestState.devFlags) or DevArsenalConfig.createDefaultDevFlags()
		local shinmeiOn = DevArsenalConfig.isDeveloperFruit(p and p.activeDevilFruitId)
		local dpOn = DevArsenalConfig.isDeveloperPathway(p and p.activePathwayId)
		modalTitle.Text = "DEVELOPER ARSENAL · SHINMEI & PATHWAY #31"
		modalSub.Text = string.format("Seq: %d · Zero '/' chat commands · Server-verified AdminWhitelist RBAC", (p and p.pathwaySequence) or 9)

		local function addDevBtn(text: string, bg: Color3, borderCol: Color3, onClick: () -> ())
			local b = Instance.new("TextButton")
			b.Size = UDim2.new(1, -8, 0, 44)
			b.BackgroundColor3 = bg
			b.Font = Enum.Font.GothamBlack
			b.TextSize = 12
			b.TextWrapped = true
			b.TextStrokeTransparency = 1
			b.TextColor3 = Color3.fromRGB(214, 214, 216)
			b.Text = text
			b.Parent = sc
			styleCorner(b, 6)
			styleStroke(b, clampMatteInk(borderCol), 1.4)
			b.MouseButton1Click:Connect(onClick)
		end

		addDevBtn(if shinmeiOn then "UNEQUIP SHINMEI FRUIT (Restore Archived Fruit)" else "EQUIP SHINMEI FRUIT [Slot 2]", if shinmeiOn then Color3.fromRGB(138, 48, 86) else Color3.fromRGB(72, 56, 38), Color3.fromRGB(217, 206, 174), function()
			Remotes.getEvent("AdminAction"):FireServer({ action = "EquipShinmei" })
		end)
		addDevBtn(if dpOn then "UNEQUIP PATHWAY #31 (Restore Archived Pathway)" else "EQUIP PATHWAY #31: PILLAR OF THE GRAY FOG (Seq 0)", if dpOn then Color3.fromRGB(98, 62, 138) else Color3.fromRGB(54, 42, 76), Color3.fromRGB(143, 123, 168), function()
			Remotes.getEvent("AdminAction"):FireServer({ action = "EquipDevPathway" })
		end)
		addDevBtn("SET SEQUENCE -> 0 (TRUE DEITY · 2.00x PASSIVE)", Color3.fromRGB(62, 48, 82), Color3.fromRGB(217, 206, 174), function()
			Remotes.getEvent("AdminAction"):FireServer({ action = "SetSequence", sequence = 0 })
		end)
		addDevBtn("SET SEQUENCE -> 7 (FIRST SEA APEX TEST)", Color3.fromRGB(40, 56, 74), Color3.fromRGB(138, 178, 212), function()
			Remotes.getEvent("AdminAction"):FireServer({ action = "SetSequence", sequence = 7 })
		end)
		addDevBtn("RELEASE SHINMEI STASIS ON SELF", Color3.fromRGB(48, 92, 68), Color3.fromRGB(128, 212, 164), function()
			Remotes.getEvent("AdminAction"):FireServer({ action = "ReleaseStun" })
		end)
		addDevBtn("M1 MODE: " .. (if flags.m1OneShot then "TRUE ONE-SHOT [ON]" else "1 HP INSPECT [SAFE DEFAULT]"), if flags.m1OneShot then Color3.fromRGB(148, 42, 58) else Color3.fromRGB(42, 62, 54), Color3.fromRGB(217, 206, 174), function()
			Remotes.getEvent("AdminAction"):FireServer({ action = "SetDevFlags", flags = { m1OneShot = not flags.m1OneShot } })
		end)
		addDevBtn("SEQ 0 PRESENCE SUPPRESSION: " .. (if flags.seq0Suppression then "ON" else "OFF (DEFAULT)"), Color3.fromRGB(44, 38, 62), Color3.fromRGB(168, 146, 208), function()
			Remotes.getEvent("AdminAction"):FireServer({ action = "SetDevFlags", flags = { seq0Suppression = not flags.seq0Suppression } })
		end)
		local simOn = flags.simulatePlayerCooldowns == true
		addDevBtn("SIMULATE NORMAL PLAYER COOLDOWNS: " .. (if simOn then "ON (QA TEST)" else "OFF (DEFAULT: 0.0s DEV EXEMPT)"), if simOn then Color3.fromRGB(132, 84, 34) else Color3.fromRGB(36, 56, 68), Color3.fromRGB(118, 188, 214), function()
			Remotes.getEvent("AdminAction"):FireServer({ action = "SetDevCooldownSim", enabled = not simOn })
		end)
		addDevBtn("INFINITE BLUE ENERGY: " .. (if flags.infiniteEnergy then "ON" else "OFF"), Color3.fromRGB(36, 62, 86), Color3.fromRGB(88, 198, 216), function()
			Remotes.getEvent("AdminAction"):FireServer({ action = "SetDevFlags", flags = { infiniteEnergy = not flags.infiniteEnergy } })
		end)
		addDevBtn("CELESTIAL FLIGHT PHASE (NOCLIP): " .. (if flags.flightPhase then "ON" else "OFF"), Color3.fromRGB(52, 48, 36), Color3.fromRGB(217, 198, 112), function()
			Remotes.getEvent("AdminAction"):FireServer({ action = "SetDevFlags", flags = { flightPhase = not flags.flightPhase } })
		end)

	elseif name == "BoatDealer" then
		local islId = (meta and meta.islandId) or "tingen_docks"
		local ownedBoats = (p and p.ownedBoats) or { Ship_Dinghy = true }
		local curSea = (p and p.currentSeaId) or 1
		modalTitle.Text = "NICHE NAVAL SHOWROOM (14 COLLECTOR VESSELS)"
		modalSub.Text = "Permanent unlocks · 0 V| recall & 0 V| OOC deck repair at every dock."

		local function addSeaHeader(txt: string, col: Color3)
			local hdr = Instance.new("TextLabel")
			hdr.Size = UDim2.new(1, -8, 0, 22)
			hdr.BackgroundTransparency = 1
			hdr.Font = Enum.Font.GothamBlack
			hdr.TextSize = 12
			hdr.TextXAlignment = Enum.TextXAlignment.Left
			hdr.TextStrokeTransparency = 1
			hdr.TextColor3 = col
			hdr.Text = txt
			hdr.Parent = sc
		end

		local taggedPrimaryBoat = false
		local function addVesselCard(v: any)
			local isOwned = v.id == "Ship_Dinghy" or ownedBoats[v.id] == true
			local seaLocked = (not isOwned) and v.seaId > curSea
			local priceStr = if isOwned
				then "LAUNCH (0 V|)"
				elseif seaLocked then string.format("SEA %d HORIZON (%d V|%s)", v.seaId, v.veritPrice, if v.tarotPrice > 0 then string.format(" + %d 𝕋", v.tarotPrice) else "")
				elseif v.tarotPrice > 0 then string.format("UNLOCK %d V| + %d 𝕋", v.veritPrice, v.tarotPrice)
				elseif v.veritPrice == 0 then "UNLOCK FREE"
				else string.format("UNLOCK %d V|", v.veritPrice)

			local armTag = if v.isArmed then string.format("ARMED (%d)", #v.turrets) else "UNARMED"
			local btn = Instance.new("TextButton")
			if isOwned and not taggedPrimaryBoat then
				taggedPrimaryBoat = true
				btn.Name = "SpawnLastOwnedBoatBtn"
				btn:SetAttribute("GamepadPrimaryAction", true)
			end
			btn.Size = UDim2.new(1, -8, 0, 62)
			btn.BackgroundColor3 = if isOwned
				then Color3.fromRGB(26, 56, 48)
				elseif seaLocked then Color3.fromRGB(34, 30, 42)
				else Color3.fromRGB(28, 42, 62)
			btn.BorderSizePixel = 0
			btn.Font = Enum.Font.GothamBold
			btn.TextSize = 12
			btn.TextWrapped = true
			btn.TextXAlignment = Enum.TextXAlignment.Left
			btn.TextStrokeTransparency = 1
			btn.TextColor3 = if isOwned then Color3.fromRGB(168, 216, 186) elseif seaLocked then Color3.fromRGB(168, 158, 186) else Color3.fromRGB(214, 216, 216)
			btn.Text = string.format(
				"  %s [%s · %d s/s · %d HP · %.0f%% Arm · %d Seats] — %s\n  %s",
				v.name, armTag, v.speed, v.maxHullHp, v.armorPct * 100, v.seatCount, priceStr, v.kineticFeatureDesc
			)
			btn.Parent = sc
			styleCorner(btn, 6)
			local st = Instance.new("UIStroke")
			st.Color = if isOwned then Color3.fromRGB(98, 198, 142) elseif v.tarotPrice > 0 then Color3.fromRGB(204, 172, 82) else Color3.fromRGB(92, 128, 162)
			st.Thickness = 1
			st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
			st.Parent = btn

			btn.MouseButton1Click:Connect(function()
				if isOwned then
					Remotes.getEvent("NavalAction"):FireServer({ action = "SpawnBoat", islandId = islId, boatId = v.id })
					HudAndMenus.closeModal()
				elseif not seaLocked then
					Remotes.getEvent("NavalAction"):FireServer({ action = "BuyBoat", islandId = islId, boatId = v.id })
					HudAndMenus.closeModal()
				end
			end)
		end

		local seaBar = Instance.new("Frame")
		seaBar.Name = "BoatSeaFilterBar"
		seaBar.Size = UDim2.new(1, -8, 0, 44)
		seaBar.BackgroundTransparency = 1
		seaBar.Parent = sc
		local seaLay = Instance.new("UIListLayout")
		seaLay.FillDirection = Enum.FillDirection.Horizontal
		seaLay.Padding = UDim.new(0, 4)
		seaLay.SortOrder = Enum.SortOrder.LayoutOrder
		seaLay.Parent = seaBar
		for fIdx, fDef in ipairs({
			{ id = 0, label = "ALL (14)" },
			{ id = 1, label = "SEA 1 (9)" },
			{ id = 2, label = "SEA 2/3 (5)" },
		}) do
			local isSel = activeBoatSeaFilter == fDef.id
			local fBtn = Instance.new("TextButton")
			fBtn.Name = "BoatFilter_" .. tostring(fDef.id)
			fBtn.LayoutOrder = fIdx
			fBtn.Size = UDim2.new(0.333, -3, 0, 44)
			fBtn.BackgroundColor3 = if isSel then Color3.fromRGB(48, 68, 92) else Color3.fromRGB(26, 30, 44)
			fBtn.Font = Enum.Font.GothamBlack
			fBtn.TextSize = 11
			fBtn.TextWrapped = true
			fBtn.TextStrokeTransparency = 1
			fBtn.TextColor3 = if isSel then Color3.fromRGB(214, 196, 112) else Color3.fromRGB(196, 204, 214)
			fBtn.Text = fDef.label
			fBtn.Parent = seaBar
			styleCorner(fBtn, 6)
			styleStroke(fBtn, if isSel then Color3.fromRGB(208, 178, 86) else Color3.fromRGB(72, 82, 106), 1.2)
			fBtn.MouseButton1Click:Connect(function()
				activeBoatSeaFilter = fDef.id
				savedModalScrollY["BoatDealer"] = 0
				renderStationModal("BoatDealer", meta)
			end)
		end

		if activeBoatSeaFilter == 0 or activeBoatSeaFilter == 1 then
			addSeaHeader("FIRST SEA FLEET (9 VESSELS)", Color3.fromRGB(214, 186, 98))
			for _, v in ipairs(NavalVesselRegistry.getBySea(1)) do
				addVesselCard(v)
			end
		end
		if activeBoatSeaFilter == 0 or activeBoatSeaFilter == 2 then
			addSeaHeader("SECOND & THIRD SEA HORIZON (5 VESSELS)", Color3.fromRGB(164, 142, 212))
			for _, v in ipairs(NavalVesselRegistry.getBySea(2)) do
				addVesselCard(v)
			end
			for _, v in ipairs(NavalVesselRegistry.getBySea(3)) do
				addVesselCard(v)
			end
		end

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

	elseif name == "SwordSeller" then
		local idx = (meta and meta.islandIndex) or 1
		modalTitle.Text = "SWORD SELLER & TINGEN HARBOR GRAPPLE"
		modalSub.Text = "39 Slot [3] Weapons & Guns + 100 V| Tingen Harbor Grapple (Verits V| & Tarots 𝕋)"

		-- Single 100 V| Tingen Harbor Grapple on #0 and #1!
		if idx == 0 or idx == 1 then
			local gBtn = Instance.new("TextButton")
			gBtn.Size = UDim2.new(1, -8, 0, 50)
			gBtn.BackgroundColor3 = Color3.fromRGB(48, 56, 38)
			gBtn.Font = Enum.Font.GothamBlack
			gBtn.TextSize = 13
			gBtn.TextWrapped = true
			gBtn.TextStrokeTransparency = 1
			gBtn.TextColor3 = clampMatteInk(TingenHarborGrapple.spoolAccentColor)
			gBtn.Text = if p and p.ownedGrapple then "Tingen Harbor Grapple — OWNED (Slot 3)" else "BUY Tingen Harbor Grapple (Slot 3) — 100 V|"
			gBtn.Parent = sc
			styleCorner(gBtn, 7)
			styleStroke(gBtn, clampMatteInk(TingenHarborGrapple.spoolAccentColor), 1.2)
			gBtn.MouseButton1Click:Connect(function()
				Remotes.getEvent("WeaponAction"):FireServer({ action = "Buy", weaponId = TingenHarborGrapple.id })
			end)
		end

		for _, w in ipairs(WeaponsCatalog.getWeaponsByIsland(idx)) do
			local owned = p and p.ownedWeapons[w.id]
			local wTarots = w.tarotPrice or 0
			local wPriceStr = if owned
				then "OWNED"
				elseif wTarots > 0 then string.format("%d V| + %d 𝕋", w.veritPrice, wTarots)
				else string.format("%d V|", w.veritPrice)
			local btn = Instance.new("TextButton")
			btn.Size = UDim2.new(1, -8, 0, 46)
			btn.BackgroundColor3 = Color3.fromRGB(30, 32, 46)
			btn.Font = Enum.Font.GothamBold
			btn.TextSize = 12
			btn.TextWrapped = true
			btn.TextStrokeTransparency = 1
			btn.TextColor3 = Color3.fromRGB(214, 214, 216)
			btn.Text = string.format("[%s] %s (%d DMG) — %s", w.rarity, w.name, w.baseDamage, wPriceStr)
			btn.Parent = sc
			styleCorner(btn, 6)
			styleStroke(btn, Color3.fromRGB(72, 82, 108), 1.0)
			btn.MouseButton1Click:Connect(function()
				Remotes.getEvent("WeaponAction"):FireServer({ action = if owned then "Equip" else "Buy", weaponId = w.id })
			end)
		end

	elseif name == "FruitGacha" or name == "FruitTrader" then
		local lv = if p then p.level else 1
		local gCost = DevilFruitRegistry.getGachaVeritCost(lv)
		local permMap = (latestState and latestState.ownedPermFruits) or (p and (p.ownedPermFruits or p.permFruits)) or {}
		local resetSec = latestState and tonumber(latestState.fruitStockResetIn)
		local resetTxt = if resetSec and resetSec > 0
			then string.format("Resets in %dh %dm", math.floor(resetSec / 3600), math.floor((resetSec % 3600) / 60))
			else "ROTATES EVERY 4H"
		local pityTbl = p and p.fruitGachaPity
		local rp = (typeof(pityTbl) == "table" and tonumber(pityTbl.rare)) or (p and tonumber(p.fruitGachaRarePity)) or 0
		local lp = (typeof(pityTbl) == "table" and tonumber(pityTbl.legendary)) or (p and tonumber(p.fruitGachaLegPity)) or 0
		local mp = (typeof(pityTbl) == "table" and tonumber(pityTbl.mythical)) or (p and tonumber(p.fruitGachaMythPity)) or 0
		modalTitle.Text = if name == "FruitTrader" then "DEVIL FRUIT TRADER · 4H STOCK, PERMS & GACHA" else "DEVIL FRUIT GACHA & SECOND-SEA AWAKENING PREVIEW"
		modalSub.Text = string.format("108 Fruits · Odds 55.3%%/27%%/14%%/3.2%%/0.5%% · Pity: Rare %d/10 · Leg %d/30 · Myth %d/120", rp, lp, mp)

		local rollBtn = Instance.new("TextButton")
		rollBtn.Name = "RollFruitBtn"
		rollBtn:SetAttribute("GamepadPrimaryAction", true)
		rollBtn.Size = UDim2.new(1, -8, 0, 48)
		rollBtn.BackgroundColor3 = Color3.fromRGB(158, 72, 214)
		rollBtn.Font = Enum.Font.GothamBlack
		rollBtn.TextSize = 14
		rollBtn.TextWrapped = true
		rollBtn.TextStrokeTransparency = 1
		rollBtn.TextColor3 = Color3.fromRGB(214, 214, 216)
		rollBtn.Text = string.format("ROLL RANDOM DEVIL FRUIT (%d V|)", gCost)
		rollBtn.Parent = sc
		styleCorner(rollBtn, 8)
		styleStroke(rollBtn, Color3.fromRGB(198, 152, 216), 1.2)
		rollBtn.MouseButton1Click:Connect(function()
			Remotes.getEvent("FruitAction"):FireServer({ action = "RollGacha" })
		end)

		-- Live 4-Hour LCG Fruit Stock (BuyStock)
		local sHdr = Instance.new("TextLabel")
		sHdr.Size = UDim2.new(1, -8, 0, 22)
		sHdr.BackgroundTransparency = 1
		sHdr.TextXAlignment = Enum.TextXAlignment.Left
		sHdr.Font = Enum.Font.GothamBlack
		sHdr.TextSize = 12
		sHdr.TextStrokeTransparency = 1
		sHdr.TextColor3 = Color3.fromRGB(82, 212, 138)
		sHdr.Text = string.format("LIVE 4-HOUR FRUIT STOCK (%s · VERITS V|)", resetTxt)
		sHdr.Parent = sc

		local stockList: { any } = {}
		local rawStock = (meta and typeof(meta.stock) == "table" and #meta.stock > 0 and meta.stock)
			or (latestState and typeof(latestState.fruitStock) == "table" and #latestState.fruitStock > 0 and latestState.fruitStock)
		if rawStock then
			for _, item in ipairs(rawStock) do
				local fid = if typeof(item) == "string" then item else (item.id or item.fruitId)
				local fd = if typeof(fid) == "string" then DevilFruitRegistry.get(fid) else nil
				if fd then table.insert(stockList, fd) end
			end
		end
		if #stockList == 0 then
			stockList = getFourHourFruitStock()
		end

		for _, sf in ipairs(stockList) do
			local row = Instance.new("Frame")
			row.Size = UDim2.new(1, -8, 0, 56)
			row.BackgroundColor3 = Color3.fromRGB(20, 28, 30)
			row.Parent = sc
			styleCorner(row, 6)
			styleStroke(row, clampMatteInk(sf.color), 1.2)

			local lbl = Instance.new("TextLabel")
			lbl.Position = UDim2.fromOffset(10, 4)
			lbl.Size = UDim2.new(1, -138, 1, -8)
			lbl.BackgroundTransparency = 1
			lbl.TextXAlignment = Enum.TextXAlignment.Left
			lbl.TextWrapped = true
			lbl.TextTruncate = Enum.TextTruncate.AtEnd
			lbl.Font = Enum.Font.GothamBold
			lbl.TextSize = 12
			lbl.TextStrokeTransparency = 1
			lbl.TextColor3 = clampMatteInk(sf.color)
			lbl.Text = string.format("[%s] %s (%s) · %d V|", sf.rarity, sf.name, sf.family, sf.veritPrice)
			lbl.Parent = row

			local buyBtn = Instance.new("TextButton")
			buyBtn.Position = UDim2.new(1, -124, 0.5, -22)
			buyBtn.Size = UDim2.fromOffset(116, 44)
			buyBtn.BackgroundColor3 = Color3.fromRGB(42, 138, 78)
			buyBtn.Font = Enum.Font.GothamBlack
			buyBtn.TextSize = 11
			buyBtn.TextStrokeTransparency = 1
			buyBtn.TextColor3 = Color3.fromRGB(214, 214, 216)
			buyBtn.Text = "BUY STOCK"
			buyBtn.Parent = row
			styleCorner(buyBtn, 5)
			styleStroke(buyBtn, Color3.fromRGB(112, 212, 152), 1.1)
			buyBtn.MouseButton1Click:Connect(function()
				Remotes.getEvent("FruitAction"):FireServer({ action = "BuyStock", fruitId = sf.id })
			end)
		end

		-- Playable Mythical & Legendary Fruit Prices + Permanent Fruit Actions
		local pHdr = Instance.new("TextLabel")
		pHdr.Size = UDim2.new(1, -8, 0, 22)
		pHdr.BackgroundTransparency = 1
		pHdr.TextXAlignment = Enum.TextXAlignment.Left
		pHdr.Font = Enum.Font.GothamBlack
		pHdr.TextSize = 12
		pHdr.TextStrokeTransparency = 1
		pHdr.TextColor3 = Color3.fromRGB(214, 174, 48)
		pHdr.Text = "FIRST SEA · MYTHICAL & LEGENDARY CATALOG (PERMANENT FRUITS)"
		pHdr.Parent = sc

		local previewFruits: { any } = {}
		for _, f in ipairs(DevilFruitRegistry.ALL) do
			if f.rarity == "Mythical" or f.rarity == "Legendary" then
				if f.secondSeaPreviewOnly then
					table.insert(previewFruits, f)
				else
					local ownsPerm = permMap[f.id] == true
					local isEquipped = p and p.activeDevilFruitId == f.id
					local card = Instance.new("Frame")
					card.Size = UDim2.new(1, -8, 0, 58)
					card.BackgroundColor3 = Color3.fromRGB(22, 24, 34)
					card.Parent = sc
					styleCorner(card, 6)
					styleStroke(card, Color3.fromRGB(56, 62, 82), 1.1)

					local topLbl = Instance.new("TextLabel")
					topLbl.Position = UDim2.fromOffset(10, 4)
					topLbl.Size = UDim2.new(1, -138, 0, 20)
					topLbl.BackgroundTransparency = 1
					topLbl.TextXAlignment = Enum.TextXAlignment.Left
					topLbl.TextTruncate = Enum.TextTruncate.AtEnd
					topLbl.Font = Enum.Font.GothamBold
					topLbl.TextSize = 12
					topLbl.TextStrokeTransparency = 1
					topLbl.TextColor3 = clampMatteInk(f.color)
					topLbl.Text = string.format("%s [%s] %s · %d V| / %d R$", f.num, f.rarity, f.name, f.veritPrice, f.robuxPrice)
					topLbl.Parent = card

					local subLbl = Instance.new("TextLabel")
					subLbl.Position = UDim2.fromOffset(10, 26)
					subLbl.Size = UDim2.new(1, -138, 0, 28)
					subLbl.BackgroundTransparency = 1
					subLbl.TextXAlignment = Enum.TextXAlignment.Left
					subLbl.TextWrapped = true
					subLbl.TextTruncate = Enum.TextTruncate.AtEnd
					subLbl.Font = Enum.Font.Gotham
					subLbl.TextSize = 11
					subLbl.TextStrokeTransparency = 1
					subLbl.TextColor3 = Color3.fromRGB(168, 176, 196)
					subLbl.Text = string.format("[LOCKED] Awakened G: %s — Unlocks in Second Sea", f.moves.awakenedPreview.g)
					subLbl.Parent = card

					local permBtn = Instance.new("TextButton")
					permBtn.Position = UDim2.new(1, -124, 0.5, -22)
					permBtn.Size = UDim2.fromOffset(116, 44)
					permBtn.BackgroundColor3 = if isEquipped
						then Color3.fromRGB(68, 92, 58)
						elseif ownsPerm then Color3.fromRGB(48, 118, 198)
						else Color3.fromRGB(132, 82, 32)
					permBtn.Font = Enum.Font.GothamBlack
					permBtn.TextSize = 11
					permBtn.TextStrokeTransparency = 1
					permBtn.TextColor3 = Color3.fromRGB(214, 214, 216)
					permBtn.Text = if isEquipped then "EQUIPPED" elseif ownsPerm then "EQUIP PERM" else "BUY PERM"
					permBtn.Parent = card
					styleCorner(permBtn, 5)
					styleStroke(permBtn, if ownsPerm then Color3.fromRGB(128, 196, 216) else Color3.fromRGB(214, 184, 86), 1.1)
					permBtn.MouseButton1Click:Connect(function()
						Remotes.getEvent("FruitAction"):FireServer({
							action = if ownsPerm then "EquipPerm" else "BuyPerm",
							fruitId = f.id,
						})
					end)
				end
			end
		end

		if #previewFruits > 0 then
			local lockHdr = Instance.new("TextLabel")
			lockHdr.Size = UDim2.new(1, -8, 0, 28)
			lockHdr.BackgroundColor3 = Color3.fromRGB(28, 24, 42)
			lockHdr.TextXAlignment = Enum.TextXAlignment.Left
			lockHdr.Font = Enum.Font.GothamBlack
			lockHdr.TextSize = 12
			lockHdr.TextStrokeTransparency = 1
			lockHdr.TextColor3 = Color3.fromRGB(214, 174, 48)
			lockHdr.Text = "  LOCKED AWAKENING PREVIEWS · Unlocks in Second Sea"
			lockHdr.Parent = sc
			styleCorner(lockHdr, 6)
			styleStroke(lockHdr, Color3.fromRGB(116, 92, 162), 1.3)

			for _, f in ipairs(previewFruits) do
				local card = Instance.new("Frame")
				card.Size = UDim2.new(1, -8, 0, 56)
				card.BackgroundColor3 = Color3.fromRGB(20, 20, 32)
				card.Parent = sc
				styleCorner(card, 6)
				styleStroke(card, Color3.fromRGB(88, 72, 128), 1.2)

				local topLbl = Instance.new("TextLabel")
				topLbl.Position = UDim2.fromOffset(10, 4)
				topLbl.Size = UDim2.new(1, -20, 0, 20)
				topLbl.BackgroundTransparency = 1
				topLbl.TextXAlignment = Enum.TextXAlignment.Left
				topLbl.TextTruncate = Enum.TextTruncate.AtEnd
				topLbl.Font = Enum.Font.GothamBlack
				topLbl.TextSize = 12
				topLbl.TextStrokeTransparency = 1
				topLbl.TextColor3 = clampMatteInk(f.color)
				topLbl.Text = string.format("[LOCKED] %s [%s] %s", f.num, f.rarity, f.name)
				topLbl.Parent = card

				local subLbl = Instance.new("TextLabel")
				subLbl.Position = UDim2.fromOffset(10, 26)
				subLbl.Size = UDim2.new(1, -20, 0, 26)
				subLbl.BackgroundTransparency = 1
				subLbl.TextXAlignment = Enum.TextXAlignment.Left
				subLbl.TextWrapped = true
				subLbl.TextTruncate = Enum.TextTruncate.AtEnd
				subLbl.Font = Enum.Font.Gotham
				subLbl.TextSize = 11
				subLbl.TextStrokeTransparency = 1
				subLbl.TextColor3 = Color3.fromRGB(178, 172, 204)
				subLbl.Text = string.format("Unlocks in Second Sea · Awakened G Preview: %s", f.moves.awakenedPreview.g)
				subLbl.Parent = card
			end
		end

	elseif name == "PathwayAwakener" then
		local idx = (meta and meta.islandIndex) or 0
		local pathId = p and p.activePathwayId
		local pathMas = if pathId and p and p.masteryArchive then (p.masteryArchive["pathway:" .. pathId] or 1) else 0
		local demigodDone = (latestState and latestState.demigodUnlocked == true) or (p and p.demigodUnlocked == true)
		local tarotsNow = (p and p.tarots) or 0
		local veritsNow = (p and p.verits) or 0
		local obsDone = (latestState and latestState.observationUnlocked == true) or (p and p.observationUnlocked == true)

		modalTitle.Text = if idx == 5
			then "SANCTUARY II · DEMIGOD RITUAL & OBSERVATION MASTER"
			else "HIDDEN SANCTUARY · DEMIGOD RITUAL (SEQ 4 UNLOCK)"
		modalSub.Text = string.format("Pathway Mastery: %d / 200  ·  Tarots: %d  ·  Verits: %d V|", pathMas, tarotsNow, veritsNow)

		local demiCard = Instance.new("Frame")
		demiCard.Size = UDim2.new(1, -8, 0, 88)
		demiCard.BackgroundColor3 = Color3.fromRGB(28, 22, 42)
		demiCard.Parent = sc
		styleCorner(demiCard, 8)
		styleStroke(demiCard, Color3.fromRGB(214, 184, 72), 1.6)

		local dTitle = Instance.new("TextLabel")
		dTitle.Position = UDim2.fromOffset(12, 8)
		dTitle.Size = UDim2.new(1, -24, 0, 22)
		dTitle.BackgroundTransparency = 1
		dTitle.TextXAlignment = Enum.TextXAlignment.Left
		dTitle.TextTruncate = Enum.TextTruncate.AtEnd
		dTitle.Font = Enum.Font.GothamBlack
		dTitle.TextSize = 13
		dTitle.TextStrokeTransparency = 1
		dTitle.TextColor3 = Color3.fromRGB(214, 188, 92)
		dTitle.Text = if demigodDone then "DEMIGOD RITUAL — COMPLETE (Seq 4–1 Unlocked)" else "DEMIGOD RITUAL · Unlock Sequence 4–1"
		dTitle.Parent = demiCard

		local dDesc = Instance.new("TextLabel")
		dDesc.Position = UDim2.fromOffset(12, 30)
		dDesc.Size = UDim2.new(1, -176, 0, 50)
		dDesc.BackgroundTransparency = 1
		dDesc.TextWrapped = true
		dDesc.TextXAlignment = Enum.TextXAlignment.Left
		dDesc.Font = Enum.Font.GothamBold
		dDesc.TextSize = 11
		dDesc.TextStrokeTransparency = 1
		dDesc.TextColor3 = Color3.fromRGB(198, 194, 214)
		dDesc.Text = "Requires Pathway Mastery 200+ & 500 Tarots. Breaks the Seq 5 cap so Mastery unlocks Seq 4–1 Arch-Sequences."
		dDesc.Parent = demiCard

		local dBtn = Instance.new("TextButton")
		dBtn.Position = UDim2.new(1, -158, 0.5, -22)
		dBtn.Size = UDim2.fromOffset(148, 44)
		dBtn.BackgroundColor3 = if demigodDone then Color3.fromRGB(48, 128, 76) else Color3.fromRGB(196, 142, 32)
		dBtn.Font = Enum.Font.GothamBlack
		dBtn.TextSize = 11
		dBtn.TextWrapped = true
		dBtn.TextStrokeTransparency = 1
		dBtn.TextColor3 = Color3.fromRGB(214, 214, 216)
		dBtn.Text = if demigodDone then "UNLOCKED" else "PERFORM RITUAL\n500 TAROTS"
		dBtn.Parent = demiCard
		styleCorner(dBtn, 6)
		styleStroke(dBtn, Color3.fromRGB(214, 192, 112), 1.2)
		dBtn.MouseButton1Click:Connect(function()
			if not demigodDone then
				Remotes.getEvent("PathwayAction"):FireServer({ action = "DemigodRitual", sanctuaryId = meta and meta.sanctuaryId })
			end
		end)

		if idx == 5 then
			local obsCard = Instance.new("Frame")
			obsCard.Size = UDim2.new(1, -8, 0, 88)
			obsCard.BackgroundColor3 = Color3.fromRGB(18, 32, 46)
			obsCard.Parent = sc
			styleCorner(obsCard, 8)
			styleStroke(obsCard, Color3.fromRGB(82, 194, 216), 1.6)

			local oTitle = Instance.new("TextLabel")
			oTitle.Position = UDim2.fromOffset(12, 8)
			oTitle.Size = UDim2.new(1, -24, 0, 22)
			oTitle.BackgroundTransparency = 1
			oTitle.TextXAlignment = Enum.TextXAlignment.Left
			oTitle.TextTruncate = Enum.TextTruncate.AtEnd
			oTitle.Font = Enum.Font.GothamBlack
			oTitle.TextSize = 13
			oTitle.TextStrokeTransparency = 1
			oTitle.TextColor3 = Color3.fromRGB(128, 204, 216)
			oTitle.Text = if obsDone then "OBSERVATION HAKI [K] — MASTERED" else "OBSERVATION HAKI MASTER [K] · 750,000 V|"
			oTitle.Parent = obsCard

			local oDesc = Instance.new("TextLabel")
			oDesc.Position = UDim2.fromOffset(12, 30)
			oDesc.Size = UDim2.new(1, -176, 0, 50)
			oDesc.BackgroundTransparency = 1
			oDesc.TextWrapped = true
			oDesc.TextXAlignment = Enum.TextXAlignment.Left
			oDesc.Font = Enum.Font.GothamBold
			oDesc.TextSize = 11
			oDesc.TextStrokeTransparency = 1
			oDesc.TextColor3 = Color3.fromRGB(186, 208, 216)
			oDesc.Text = "Unlocks Instinct [K] auto-dodges (4/4), 0.18s Ken-Trick grace, and Fake Wall shimmer sight!"
			oDesc.Parent = obsCard

			local oBtn = Instance.new("TextButton")
			oBtn.Position = UDim2.new(1, -158, 0.5, -22)
			oBtn.Size = UDim2.fromOffset(148, 44)
			oBtn.BackgroundColor3 = if obsDone then Color3.fromRGB(48, 128, 76) else Color3.fromRGB(36, 128, 198)
			oBtn.Font = Enum.Font.GothamBlack
			oBtn.TextSize = 11
			oBtn.TextWrapped = true
			oBtn.TextStrokeTransparency = 1
			oBtn.TextColor3 = Color3.fromRGB(214, 214, 216)
			oBtn.Text = if obsDone then "MASTERED" else "LEARN INSTINCT\n750,000 V|"
			oBtn.Parent = obsCard
			styleCorner(oBtn, 6)
			styleStroke(oBtn, Color3.fromRGB(122, 198, 216), 1.2)
			oBtn.MouseButton1Click:Connect(function()
				if not obsDone then
					Remotes.getEvent("FeatureAction"):FireServer({ action = "BuyObservation" })
				end
			end)
		end

	elseif name == "BlackMarket" then
		modalTitle.Text = "PHENOMENON #21 · FLOATING BLACK-MARKET BAZAAR"
		modalSub.Text = "Auction Wares (Days 0, 5, 10, 15 · Verits V| & Tarots) · Safe Harbor Zone"
		local deals = {
			{ id = "aura_cask", name = "Condensed Aura Cask (+18,000 Aura)", cost = "120,000 V|", col = Color3.fromRGB(98, 204, 216) },
			{ id = "tarot_bundle", name = "Ciphered Tarot Pack (+120 Tarots)", cost = "250,000 V|", col = Color3.fromRGB(192, 146, 214) },
			{ id = "xp_catalyst", name = "Astrolabe Chronicle (+25,000 XP)", cost = "85,000 V|", col = Color3.fromRGB(118, 212, 152) },
			{ id = "mastery_scroll", name = "Savant's Practice Scroll (+30 Mastery)", cost = "200 Tarots", col = Color3.fromRGB(214, 182, 86) },
			{ id = "stat_tome", name = "Scholar's Refund Tome (Stat Reset)", cost = "350 Tarots", col = Color3.fromRGB(214, 122, 132) },
		}
		if meta and typeof(meta.items) == "table" and #meta.items > 0 then
			deals = meta.items
		end
		for _, deal in ipairs(deals) do
			local row = Instance.new("Frame")
			row.Size = UDim2.new(1, -8, 0, 58)
			row.BackgroundColor3 = Color3.fromRGB(24, 20, 32)
			row.Parent = sc
			styleCorner(row, 7)
			styleStroke(row, if deal.col then clampMatteInk(deal.col) else Color3.fromRGB(214, 174, 48), 1.3)

			local lbl = Instance.new("TextLabel")
			lbl.Position = UDim2.fromOffset(10, 6)
			lbl.Size = UDim2.new(1, -142, 1, -12)
			lbl.BackgroundTransparency = 1
			lbl.TextXAlignment = Enum.TextXAlignment.Left
			lbl.TextWrapped = true
			lbl.TextTruncate = Enum.TextTruncate.AtEnd
			lbl.Font = Enum.Font.GothamBold
			lbl.TextSize = 12
			lbl.TextStrokeTransparency = 1
			lbl.TextColor3 = if deal.col then clampMatteInk(deal.col) else Color3.fromRGB(214, 212, 216)
			lbl.Text = string.format("%s  —  %s", tostring(deal.name or deal.id), tostring(deal.cost or ""))
			lbl.Parent = row

			local buyBtn = Instance.new("TextButton")
			buyBtn.Position = UDim2.new(1, -126, 0.5, -22)
			buyBtn.Size = UDim2.fromOffset(118, 44)
			buyBtn.BackgroundColor3 = Color3.fromRGB(168, 92, 42)
			buyBtn.Font = Enum.Font.GothamBlack
			buyBtn.TextSize = 12
			buyBtn.TextStrokeTransparency = 1
			buyBtn.TextColor3 = Color3.fromRGB(214, 214, 216)
			buyBtn.Text = "PURCHASE"
			buyBtn.Parent = row
			styleCorner(buyBtn, 5)
			styleStroke(buyBtn, Color3.fromRGB(214, 184, 102), 1.1)
			buyBtn.MouseButton1Click:Connect(function()
				Remotes.getEvent("FeatureAction"):FireServer({ action = "BuyBlackMarket", itemId = deal.id })
			end)
		end

	elseif name == "PhenomenonVault" then
		local phId = (meta and meta.phenomenonId) or (latestClock and latestClock.activePhenomenonId) or "active"
		local phName = (latestClock and latestClock.activePhenomenonName) or tostring(phId)
		modalTitle.Text = "PHENOMENON REWARD VAULT"
		modalSub.Text = string.format("Active Phenomenon: %s · Claim your Verits (V|), Tarots & Aura vault reward!", phName)

		local card = Instance.new("Frame")
		card.Size = UDim2.new(1, -8, 0, 118)
		card.BackgroundColor3 = Color3.fromRGB(24, 28, 44)
		card.Parent = sc
		styleCorner(card, 9)
		styleStroke(card, Color3.fromRGB(214, 184, 72), 1.8)

		local vDesc = Instance.new("TextLabel")
		vDesc.Position = UDim2.fromOffset(14, 12)
		vDesc.Size = UDim2.new(1, -28, 0, 44)
		vDesc.BackgroundTransparency = 1
		vDesc.TextWrapped = true
		vDesc.TextXAlignment = Enum.TextXAlignment.Left
		vDesc.Font = Enum.Font.GothamBold
		vDesc.TextSize = 12
		vDesc.TextStrokeTransparency = 1
		vDesc.TextColor3 = Color3.fromRGB(208, 212, 216)
		vDesc.Text = string.format("Vault ID: %s — Sealed treasure left behind by the timed sea phenomenon. Claim once per cycle!", tostring(phId))
		vDesc.Parent = card

		local claimBtn = Instance.new("TextButton")
		claimBtn.Position = UDim2.fromOffset(14, 64)
		claimBtn.Size = UDim2.new(1, -28, 0, 44)
		claimBtn.BackgroundColor3 = Color3.fromRGB(48, 152, 92)
		claimBtn.Font = Enum.Font.GothamBlack
		claimBtn.TextSize = 13
		claimBtn.TextWrapped = true
		claimBtn.TextStrokeTransparency = 1
		claimBtn.TextColor3 = Color3.fromRGB(214, 214, 216)
		claimBtn.Text = "CLAIM PHENOMENON VAULT REWARD"
		claimBtn.Parent = card
		styleCorner(claimBtn, 6)
		styleStroke(claimBtn, Color3.fromRGB(118, 212, 162), 1.3)
		claimBtn.MouseButton1Click:Connect(function()
			Remotes.getEvent("FeatureAction"):FireServer({ action = "ClaimPhenomenonVault", phenomenonId = phId })
		end)

	elseif name == "Sea2FerrymanGate" then
		local eligible, checklist = ProfileSchema_v2.checkSea2Eligibility(p or {})
		local unlockedSea2 = (p and p.unlockedSeas and p.unlockedSeas.sea2 == true) or eligible
		modalTitle.Text = "ISLAND #20 · SECOND SEA ASTRAL FERRYMAN GATE"
		modalSub.Text = if unlockedSea2
			then "Passage Unlocked! Depart from Place 1 (First Sea) to Place 2: The Fog-Shattered Archipelago."
			else "Complete all 4 First-Sea milestones to unlock Second Sea (Place 2: Lv 1,850 - 3,250)."

		for _, item in ipairs(checklist) do
			local row = Instance.new("Frame")
			row.Size = UDim2.new(1, -8, 0, 44)
			row.BackgroundColor3 = if item.met then Color3.fromRGB(20, 44, 34) else Color3.fromRGB(28, 22, 34)
			row.Parent = sc
			styleCorner(row, 6)
			styleStroke(row, if item.met then Color3.fromRGB(82, 212, 148) else Color3.fromRGB(168, 128, 72), 1.3)

			local lbl = Instance.new("TextLabel")
			lbl.Position = UDim2.fromOffset(12, 0)
			lbl.Size = UDim2.new(0.68, -12, 1, 0)
			lbl.BackgroundTransparency = 1
			lbl.TextXAlignment = Enum.TextXAlignment.Left
			lbl.TextTruncate = Enum.TextTruncate.AtEnd
			lbl.Font = Enum.Font.GothamBold
			lbl.TextSize = 12
			lbl.TextStrokeTransparency = 1
			lbl.TextColor3 = if item.met then Color3.fromRGB(132, 214, 168) else Color3.fromRGB(214, 198, 158)
			lbl.Text = string.format("[%s] %s — %s", if item.met then "DONE" else "LOCKED", item.label, item.currentText)
			lbl.Parent = row

			local reqLbl = Instance.new("TextLabel")
			reqLbl.Position = UDim2.new(0.68, 0, 0, 0)
			reqLbl.Size = UDim2.new(0.32, -12, 1, 0)
			reqLbl.BackgroundTransparency = 1
			reqLbl.TextXAlignment = Enum.TextXAlignment.Right
			reqLbl.TextTruncate = Enum.TextTruncate.AtEnd
			reqLbl.Font = Enum.Font.Gotham
			reqLbl.TextSize = 11
			reqLbl.TextStrokeTransparency = 1
			reqLbl.TextColor3 = Color3.fromRGB(186, 194, 212)
			reqLbl.Text = "Req: " .. item.requiredText
			reqLbl.Parent = row
		end

		local checkBtn = Instance.new("TextButton")
		checkBtn.Size = UDim2.new(1, -8, 0, 44)
		checkBtn.BackgroundColor3 = Color3.fromRGB(36, 74, 108)
		checkBtn.Font = Enum.Font.GothamBlack
		checkBtn.TextSize = 13
		checkBtn.TextWrapped = true
		checkBtn.TextStrokeTransparency = 1
		checkBtn.TextColor3 = Color3.fromRGB(214, 214, 216)
		checkBtn.Text = "CHECK GATE STATUS"
		checkBtn.Parent = sc
		styleCorner(checkBtn, 6)
		styleStroke(checkBtn, Color3.fromRGB(102, 196, 216), 1.3)
		checkBtn.MouseButton1Click:Connect(function()
			Remotes.getEvent("SeaRouterAction"):FireServer({ action = "InspectGate" })
		end)

		local travelBtn = Instance.new("TextButton")
		travelBtn.Size = UDim2.new(1, -8, 0, 44)
		travelBtn.BackgroundColor3 = if unlockedSea2 then Color3.fromRGB(48, 156, 98) else Color3.fromRGB(58, 52, 68)
		travelBtn.Font = Enum.Font.GothamBlack
		travelBtn.TextSize = 13
		travelBtn.TextWrapped = true
		travelBtn.TextStrokeTransparency = 1
		travelBtn.TextColor3 = if unlockedSea2 then Color3.fromRGB(214, 214, 216) else Color3.fromRGB(168, 162, 182)
		travelBtn.Text = if unlockedSea2 then "SAIL TO SECOND SEA (PLACE 2)" else "SECOND SEA SEALED (COMPLETE CHECKLIST)"
		travelBtn.Parent = sc
		styleCorner(travelBtn, 7)
		styleStroke(travelBtn, if unlockedSea2 then Color3.fromRGB(118, 214, 168) else Color3.fromRGB(98, 92, 118), 1.5)
		travelBtn.MouseButton1Click:Connect(function()
			Remotes.getEvent("SeaRouterAction"):FireServer({ action = "TravelToSea", targetSeaId = 2 })
		end)

	elseif name == "Sea2PreviewChamber" then
		modalTitle.Text = "LOCKED SECOND-SEA AWAKENING & RACE V2–V4 PREVIEW CHAMBER"
		modalSub.Text = "Horizon Roadmap (Pocket-Arena Crucibles + Tarots Rituals in Place 2 & Place 3)."

		local activeF = if p and p.activeDevilFruitId then DevilFruitRegistry.get(p.activeDevilFruitId) else nil
		if activeF and activeF.moves and activeF.moves.awakenedPreview then
			local ap = activeF.moves.awakenedPreview
			local actCard = Instance.new("Frame")
			actCard.Size = UDim2.new(1, -8, 0, 88)
			actCard.BackgroundColor3 = Color3.fromRGB(30, 22, 46)
			actCard.Parent = sc
			styleCorner(actCard, 8)
			styleStroke(actCard, clampMatteInk(activeF.color), 1.6)

			local aTop = Instance.new("TextLabel")
			aTop.Position = UDim2.fromOffset(12, 8)
			aTop.Size = UDim2.new(1, -24, 0, 22)
			aTop.BackgroundTransparency = 1
			aTop.TextXAlignment = Enum.TextXAlignment.Left
			aTop.TextTruncate = Enum.TextTruncate.AtEnd
			aTop.Font = Enum.Font.GothamBlack
			aTop.TextSize = 13
			aTop.TextStrokeTransparency = 1
			aTop.TextColor3 = clampMatteInk(activeF.color)
			aTop.Text = string.format("YOUR ACTIVE FRUIT AWAKENING PREVIEW: %s [LOCKED · SEA 2]", activeF.name)
			aTop.Parent = actCard

			local aMoves = Instance.new("TextLabel")
			aMoves.Position = UDim2.fromOffset(12, 32)
			aMoves.Size = UDim2.new(1, -24, 0, 48)
			aMoves.BackgroundTransparency = 1
			aMoves.TextWrapped = true
			aMoves.TextXAlignment = Enum.TextXAlignment.Left
			aMoves.Font = Enum.Font.Gotham
			aMoves.TextSize = 11
			aMoves.TextStrokeTransparency = 1
			aMoves.TextColor3 = Color3.fromRGB(204, 198, 216)
			aMoves.Text = string.format("Z: %s  ·  X: %s  ·  C: %s  ·  V: %s  ·  F: %s  ·  G: %s\nPocket-Arena Crucible Cost Preview: Tarots",
				tostring(ap.z or "?"), tostring(ap.x or "?"), tostring(ap.c or "?"), tostring(ap.v or "?"), tostring(ap.f or "?"), tostring(ap.g or "?"))
			aMoves.Parent = actCard
		end

		local roadCard = Instance.new("Frame")
		roadCard.Size = UDim2.new(1, -8, 0, 74)
		roadCard.BackgroundColor3 = Color3.fromRGB(22, 26, 40)
		roadCard.Parent = sc
		styleCorner(roadCard, 7)
		styleStroke(roadCard, Color3.fromRGB(214, 174, 48), 1.3)

		local rTop = Instance.new("TextLabel")
		rTop.Position = UDim2.fromOffset(12, 8)
		rTop.Size = UDim2.new(1, -24, 0, 20)
		rTop.BackgroundTransparency = 1
		rTop.TextXAlignment = Enum.TextXAlignment.Left
		rTop.TextTruncate = Enum.TextTruncate.AtEnd
		rTop.Font = Enum.Font.GothamBlack
		rTop.TextSize = 12
		rTop.TextStrokeTransparency = 1
		rTop.TextColor3 = Color3.fromRGB(214, 186, 98)
		rTop.Text = string.format("RACE EVOLUTION HORIZON (Current: %s · V%d)", tostring((p and p.raceId) or "mortal_vanguard"), tonumber(p and p.raceVersion) or 1)
		rTop.Parent = roadCard

		local rDesc = Instance.new("TextLabel")
		rDesc.Position = UDim2.fromOffset(12, 30)
		rDesc.Size = UDim2.new(1, -24, 0, 36)
		rDesc.BackgroundTransparency = 1
		rDesc.TextWrapped = true
		rDesc.TextXAlignment = Enum.TextXAlignment.Left
		rDesc.Font = Enum.Font.Gotham
		rDesc.TextSize = 11
		rDesc.TextStrokeTransparency = 1
		rDesc.TextColor3 = Color3.fromRGB(198, 206, 216)
		rDesc.Text = "V1: Active in First Sea  →  V2 & V3: Place 2 (Fog-Shattered Archipelago)  →  V4: Place 3 (Astral Rim & Abyssal Crown)."
		rDesc.Parent = roadCard

		local prevHdr = Instance.new("TextLabel")
		prevHdr.Size = UDim2.new(1, -8, 0, 24)
		prevHdr.BackgroundTransparency = 1
		prevHdr.TextXAlignment = Enum.TextXAlignment.Left
		prevHdr.Font = Enum.Font.GothamBlack
		prevHdr.TextSize = 12
		prevHdr.TextStrokeTransparency = 1
		prevHdr.TextColor3 = Color3.fromRGB(192, 148, 216)
		prevHdr.Text = "LOCKED SECOND-SEA PREVIEW FRUITS (5)"
		prevHdr.Parent = sc

		for _, f in ipairs(DevilFruitRegistry.ALL) do
			if f.secondSeaPreviewOnly then
				local fCard = Instance.new("Frame")
				fCard.Size = UDim2.new(1, -8, 0, 46)
				fCard.BackgroundColor3 = Color3.fromRGB(20, 20, 32)
				fCard.Parent = sc
				styleCorner(fCard, 6)
				styleStroke(fCard, Color3.fromRGB(108, 86, 158), 1.2)

				local fLbl = Instance.new("TextLabel")
				fLbl.Position = UDim2.fromOffset(10, 4)
				fLbl.Size = UDim2.new(1, -20, 0, 18)
				fLbl.BackgroundTransparency = 1
				fLbl.TextXAlignment = Enum.TextXAlignment.Left
				fLbl.TextTruncate = Enum.TextTruncate.AtEnd
				fLbl.Font = Enum.Font.GothamBlack
				fLbl.TextSize = 12
				fLbl.TextStrokeTransparency = 1
				fLbl.TextColor3 = clampMatteInk(f.color)
				fLbl.Text = string.format("[LOCKED] %s [%s] %s", f.num, f.rarity, f.name)
				fLbl.Parent = fCard

				local fSub = Instance.new("TextLabel")
				fSub.Position = UDim2.fromOffset(10, 23)
				fSub.Size = UDim2.new(1, -20, 0, 18)
				fSub.BackgroundTransparency = 1
				fSub.TextXAlignment = Enum.TextXAlignment.Left
				fSub.Font = Enum.Font.Gotham
				fSub.TextSize = 11
				fSub.TextStrokeTransparency = 1
				fSub.TextColor3 = Color3.fromRGB(178, 172, 204)
				fSub.Text = string.format("Sea 2 Awakened G Preview: %s", tostring(f.moves.awakenedPreview.g))
				fSub.Parent = fCard
			end
		end

	elseif name == "CombatStyleTrainer" then
		local islIdx = tonumber(meta and meta.islandIndex) or 0
		local isHub = (islIdx == 0)
		local trainerStyle = if islIdx > 0 then CombatStyleRegistry.getByTrainerIsland(islIdx) else nil
		local owned = (p and p.ownedCombatStyles) or { tingen_street_brawling = true }
		local activeStyleId = (p and p.activeCombatStyleId) or "tingen_street_brawling"
		local mArchive = (p and p.masteryArchive) or {}

		modalTitle.Text = if isHub then "COMBAT STYLE MASTER (#0 SANCTUARY)" else string.format("ISLAND #%d · COMBAT STYLE TRAINER", islIdx)
		modalSub.Text = "First-Sea Tier-1 Styles cost Verits (V|) ONLY (0 Tarots). Swap owned styles here or at #0 Sanctuary."

		if trainerStyle then
			local card = Instance.new("Frame")
			card.Size = UDim2.new(1, -8, 0, 96)
			card.BackgroundColor3 = Color3.fromRGB(24, 24, 38)
			card.Parent = sc
			styleCorner(card, 8)
			styleStroke(card, clampMatteInk(trainerStyle.accentColor), 1.5)

			local tName = Instance.new("TextLabel")
			tName.Position = UDim2.fromOffset(12, 8)
			tName.Size = UDim2.new(1, -154, 0, 22)
			tName.BackgroundTransparency = 1
			tName.TextXAlignment = Enum.TextXAlignment.Left
			tName.TextTruncate = Enum.TextTruncate.AtEnd
			tName.Font = Enum.Font.GothamBlack
			tName.TextSize = 13
			tName.TextStrokeTransparency = 1
			tName.TextColor3 = clampMatteInk(trainerStyle.accentColor)
			tName.Text = string.format("%s (%d V|)", trainerStyle.name, trainerStyle.veritPrice)
			tName.Parent = card

			local preM = if trainerStyle.prereqStyleId then (mArchive["melee:" .. trainerStyle.prereqStyleId] or 1) else 0
			local tDesc = Instance.new("TextLabel")
			tDesc.Position = UDim2.fromOffset(12, 32)
			tDesc.Size = UDim2.new(1, -154, 0, 56)
			tDesc.BackgroundTransparency = 1
			tDesc.TextWrapped = true
			tDesc.TextXAlignment = Enum.TextXAlignment.Left
			tDesc.Font = Enum.Font.Gotham
			tDesc.TextSize = 11
			tDesc.TextStrokeTransparency = 1
			tDesc.TextColor3 = Color3.fromRGB(198, 206, 216)
			tDesc.Text = string.format("%s\nReq: %s Mastery %d (You: %d)", trainerStyle.desc, tostring(trainerStyle.prereqStyleId or "None"), trainerStyle.prereqMastery, preM)
			tDesc.Parent = card

			local actBtn = Instance.new("TextButton")
			actBtn.Position = UDim2.new(1, -134, 0.5, -22)
			actBtn.Size = UDim2.fromOffset(124, 44)
			local alreadyOwned = owned[trainerStyle.id] == true
			local isEq = activeStyleId == trainerStyle.id
			actBtn.BackgroundColor3 = if isEq then Color3.fromRGB(48, 128, 86) elseif alreadyOwned then Color3.fromRGB(52, 92, 168) else Color3.fromRGB(186, 132, 38)
			actBtn.Font = Enum.Font.GothamBlack
			actBtn.TextSize = 11
			actBtn.TextWrapped = true
			actBtn.TextStrokeTransparency = 1
			actBtn.TextColor3 = Color3.fromRGB(214, 214, 216)
			actBtn.Text = if isEq then "EQUIPPED" elseif alreadyOwned then "EQUIP" else "BUY (" .. tostring(trainerStyle.veritPrice) .. " V|)"
			actBtn.Parent = card
			styleCorner(actBtn, 6)
			styleStroke(actBtn, Color3.fromRGB(28, 32, 44), 1.0)
			actBtn.MouseButton1Click:Connect(function()
				if alreadyOwned and not isEq then
					Remotes.getEvent("CombatStyleAction"):FireServer({ action = "Equip", styleId = trainerStyle.id })
				elseif not alreadyOwned then
					Remotes.getEvent("CombatStyleAction"):FireServer({ action = "Buy", styleId = trainerStyle.id })
				end
			end)
		end

		local hdr = Instance.new("TextLabel")
		hdr.Size = UDim2.new(1, -8, 0, 22)
		hdr.BackgroundTransparency = 1
		hdr.TextXAlignment = Enum.TextXAlignment.Left
		hdr.Font = Enum.Font.GothamBlack
		hdr.TextSize = 12
		hdr.TextStrokeTransparency = 1
		hdr.TextColor3 = Color3.fromRGB(214, 186, 98)
		hdr.Text = "YOUR OWNED COMBAT STYLES (MAX MASTERY 180 IN SEA 1)"
		hdr.Parent = sc

		for _, stDef in ipairs(CombatStyleRegistry.ALL) do
			if owned[stDef.id] == true then
				local row = Instance.new("Frame")
				row.Size = UDim2.new(1, -8, 0, 56)
				row.BackgroundColor3 = if activeStyleId == stDef.id then Color3.fromRGB(24, 48, 36) else Color3.fromRGB(22, 24, 34)
				row.Parent = sc
				styleCorner(row, 6)
				styleStroke(row, if activeStyleId == stDef.id then Color3.fromRGB(82, 212, 148) else Color3.fromRGB(78, 86, 112), 1.2)

				local lbl = Instance.new("TextLabel")
				lbl.Position = UDim2.fromOffset(12, 0)
				lbl.Size = UDim2.new(1, -124, 1, 0)
				lbl.BackgroundTransparency = 1
				lbl.TextXAlignment = Enum.TextXAlignment.Left
				lbl.TextTruncate = Enum.TextTruncate.AtEnd
				lbl.Font = Enum.Font.GothamBold
				lbl.TextSize = 12
				lbl.TextStrokeTransparency = 1
				lbl.TextColor3 = clampMatteInk(stDef.accentColor)
				lbl.Text = string.format("%s · Mas %d/%d", stDef.name, mArchive["melee:" .. stDef.id] or 1, MasteryConfig.getMasteryCap(p and p.currentSeaId or 1))
				lbl.Parent = row

				local eqBtn = Instance.new("TextButton")
				eqBtn.Position = UDim2.new(1, -104, 0.5, -22)
				eqBtn.Size = UDim2.fromOffset(96, 44)
				eqBtn.BackgroundColor3 = if activeStyleId == stDef.id then Color3.fromRGB(52, 128, 78) else Color3.fromRGB(52, 86, 152)
				eqBtn.Font = Enum.Font.GothamBlack
				eqBtn.TextSize = 11
				eqBtn.TextStrokeTransparency = 1
				eqBtn.TextColor3 = Color3.fromRGB(214, 214, 216)
				eqBtn.Text = if activeStyleId == stDef.id then "ACTIVE" else "EQUIP"
				eqBtn.Parent = row
				styleCorner(eqBtn, 5)
				styleStroke(eqBtn, Color3.fromRGB(28, 32, 44), 1.0)
				eqBtn.MouseButton1Click:Connect(function()
					if activeStyleId ~= stDef.id then
						Remotes.getEvent("CombatStyleAction"):FireServer({ action = "Equip", styleId = stDef.id })
					end
				end)
			end
		end

	elseif name == "BlacksmithForge" then
		local seaId = (p and p.currentSeaId) or 1
		local cap = MasteryConfig.getWeaponTemperCap(seaId)
		local ownedWpns = (p and p.ownedWeapons) or { iron_shortsword = true }
		local temperMap = (p and p.weaponTemperLevel) or {}

		modalTitle.Text = "FOUNDRY MASTER BLACKSMITH (#3 SMOG-FOUNDRY)"
		modalSub.Text = string.format("100%% Deterministic Star-Tempering (+1..+%d in First Sea · Zero Breaking). +4/+5 unlock in Sea 2/3.", cap)

		local hasFlashStep = (p and p.flashStepUnlocked == true)
		local fsBtn = Instance.new("TextButton")
		fsBtn.Name = "LearnFlashStepBtn"
		fsBtn.Size = UDim2.new(1, -8, 0, 44)
		fsBtn.BackgroundColor3 = if hasFlashStep then Color3.fromRGB(48, 56, 68) else Color3.fromRGB(48, 128, 178)
		fsBtn.Font = Enum.Font.GothamBlack
		fsBtn.TextSize = 12
		fsBtn.TextWrapped = true
		fsBtn.TextStrokeTransparency = 1
		fsBtn.TextColor3 = Color3.fromRGB(214, 214, 216)
		fsBtn.Text = if hasFlashStep then "FLASH-STEP [T] UNLOCKED" else "LEARN FLASH-STEP [T] (100,000 V|)"
		fsBtn.Parent = sc
		styleCorner(fsBtn, 6)
		styleStroke(fsBtn, Color3.fromRGB(28, 32, 44), 1.0)
		fsBtn.MouseButton1Click:Connect(function()
			if not hasFlashStep then
				Remotes.getEvent("FeatureAction"):FireServer({ action = "LearnFlashStep" })
			end
		end)

		for _, wid in ipairs(WeaponsCatalog.ORDER) do
			if ownedWpns[wid] == true then
				local wpn = WeaponsCatalog.WEAPONS[wid]
				if wpn then
					local curStar = tonumber(temperMap[wid]) or 0
					local nextRecipe = MasteryConfig.getTemperRecipe(curStar + 1)
					local canSea = nextRecipe ~= nil and (curStar + 1) <= cap

					local row = Instance.new("Frame")
					row.Size = UDim2.new(1, -8, 0, 62)
					row.BackgroundColor3 = Color3.fromRGB(26, 22, 24)
					row.Parent = sc
					styleCorner(row, 6)
					styleStroke(row, if curStar >= cap then Color3.fromRGB(214, 186, 98) else Color3.fromRGB(168, 108, 62), 1.3)

					local lbl = Instance.new("TextLabel")
					lbl.Position = UDim2.fromOffset(12, 6)
					lbl.Size = UDim2.new(1, -172, 0, 22)
					lbl.BackgroundTransparency = 1
					lbl.TextXAlignment = Enum.TextXAlignment.Left
					lbl.TextTruncate = Enum.TextTruncate.AtEnd
					lbl.Font = Enum.Font.GothamBlack
					lbl.TextSize = 13
					lbl.TextStrokeTransparency = 1
					lbl.TextColor3 = Color3.fromRGB(214, 192, 122)
					lbl.Text = string.format("%s  [+%d ★]", wpn.name, curStar)
					lbl.Parent = row

					local sub = Instance.new("TextLabel")
					sub.Position = UDim2.fromOffset(12, 30)
					sub.Size = UDim2.new(1, -172, 0, 24)
					sub.BackgroundTransparency = 1
					sub.TextXAlignment = Enum.TextXAlignment.Left
					sub.TextWrapped = true
					sub.TextTruncate = Enum.TextTruncate.AtEnd
					sub.Font = Enum.Font.Gotham
					sub.TextSize = 11
					sub.TextStrokeTransparency = 1
					sub.TextColor3 = Color3.fromRGB(204, 196, 188)
					if canSea and nextRecipe then
						local tCostStr = if nextRecipe.tarots > 0 then (" + " .. tostring(nextRecipe.tarots) .. " 𝕋") else ""
						sub.Text = string.format("Next +%d (+%d%% DMG · Mas %d): %d V|%s (100%%)", nextRecipe.star, nextRecipe.bonusPct, nextRecipe.masteryReq, nextRecipe.verits, tCostStr)
					else
						sub.Text = string.format("First-Sea Cap Reached (+%d) — +4/+5 in Sea 2/3", cap)
					end
					sub.Parent = row

					local btn = Instance.new("TextButton")
					btn.Position = UDim2.new(1, -154, 0.5, -22)
					btn.Size = UDim2.fromOffset(146, 44)
					btn.BackgroundColor3 = if canSea then Color3.fromRGB(186, 98, 36) else Color3.fromRGB(58, 52, 56)
					btn.Font = Enum.Font.GothamBlack
					btn.TextSize = 11
					btn.TextWrapped = true
					btn.TextStrokeTransparency = 1
					btn.TextColor3 = Color3.fromRGB(214, 214, 216)
					btn.Text = if canSea and nextRecipe then string.format("TEMPER +%d (100%%)", nextRecipe.star) else "MAXED (SEA 1)"
					btn.Parent = row
					styleCorner(btn, 6)
					styleStroke(btn, Color3.fromRGB(28, 32, 44), 1.0)
					btn.MouseButton1Click:Connect(function()
						if canSea then
							Remotes.getEvent("BlacksmithAction"):FireServer({ action = "TemperWeapon", weaponId = wid })
						end
					end)
				end
			end
		end

	elseif name == "RaceAndArtifacts" then
		local curRaceId = p.raceId or p.lineageId or ProfileSchema_v2.DEFAULT_RACE_ID
		local curRace = RaceRegistry.get(curRaceId)
		local ornOn = (p.showRaceOrnament ~= false)
		local ownedArt = p.ownedArtifacts or {}
		local relicPityMap = p.sealedRelicPity or {}
		local activeArtId = p.activeArtifactId
		modalTitle.Text = "8 EQUAL-ODDS RACES & 12 SEALED RELICS (GRADE 2/1/0)"
		modalSub.Text = string.format("Race: %s (%s) | Ornament: %s | Tarots: %d 𝕋", curRace.name, curRace.v1Desc, if ornOn then "ON" else "OFF", tonumber(p.tarots) or 0)

		local raceCard = Instance.new("Frame")
		raceCard.Name = "RaceHeaderCard"
		raceCard.Size = UDim2.new(1, -8, 0, 104)
		raceCard.BackgroundColor3 = Color3.fromRGB(24, 26, 40)
		raceCard.Parent = sc
		styleCorner(raceCard, 6)
		styleStroke(raceCard, clampMatteInk(curRace.color), 1.5)

		local rName = Instance.new("TextLabel")
		rName.Position = UDim2.fromOffset(10, 6)
		rName.Size = UDim2.new(1, -20, 0, 20)
		rName.BackgroundTransparency = 1
		rName.TextXAlignment = Enum.TextXAlignment.Left
		rName.TextTruncate = Enum.TextTruncate.AtEnd
		rName.Font = Enum.Font.GothamBlack
		rName.TextSize = 13
		rName.TextStrokeTransparency = 1
		rName.TextColor3 = clampMatteInk(curRace.color)
		rName.Text = string.format("ACTIVE RACE: %s (1 of 8 · Families: %s)", string.upper(curRace.name), table.concat(curRace.families, " / "))
		rName.Parent = raceCard

		local rDesc = Instance.new("TextLabel")
		rDesc.Position = UDim2.fromOffset(10, 26)
		rDesc.Size = UDim2.new(1, -20, 0, 24)
		rDesc.BackgroundTransparency = 1
		rDesc.TextXAlignment = Enum.TextXAlignment.Left
		rDesc.TextWrapped = true
		rDesc.TextTruncate = Enum.TextTruncate.AtEnd
		rDesc.Font = Enum.Font.Gotham
		rDesc.TextSize = 11
		rDesc.TextStrokeTransparency = 1
		rDesc.TextColor3 = Color3.fromRGB(204, 208, 216)
		rDesc.Text = string.format("V1 Trait: %s | Ornament: %s", curRace.v1Desc, curRace.ornamentName)
		rDesc.Parent = raceCard

		local rollBtn = Instance.new("TextButton")
		rollBtn.Name = "RollRaceBtn"
		rollBtn.Position = UDim2.new(0, 10, 0, 54)
		rollBtn.Size = UDim2.new(0.54, -14, 0, 44)
		rollBtn.BackgroundColor3 = Color3.fromRGB(72, 44, 112)
		rollBtn.Font = Enum.Font.GothamBlack
		rollBtn.TextSize = 11
		rollBtn.TextWrapped = true
		rollBtn.TextStrokeTransparency = 1
		rollBtn.TextColor3 = Color3.fromRGB(214, 206, 216)
		rollBtn.Text = string.format("ROLL RACE (%d TAROTS · 1/8 ODDS)", RaceRegistry.REROLL_TAROT_COST)
		rollBtn.Parent = raceCard
		styleCorner(rollBtn, 5)
		styleStroke(rollBtn, clampMatteInk(curRace.color), 1.2)
		rollBtn.MouseButton1Click:Connect(function()
			Remotes.getEvent("RaceArtifactAction"):FireServer({ action = "RollRace" })
		end)

		local ornBtn = Instance.new("TextButton")
		ornBtn.Name = "OrnamentToggleBtn"
		ornBtn.Position = UDim2.new(0.54, 4, 0, 54)
		ornBtn.Size = UDim2.new(0.46, -14, 0, 44)
		ornBtn.BackgroundColor3 = if ornOn then Color3.fromRGB(34, 92, 62) else Color3.fromRGB(58, 52, 62)
		ornBtn.Font = Enum.Font.GothamBlack
		ornBtn.TextSize = 11
		ornBtn.TextWrapped = true
		ornBtn.TextStrokeTransparency = 1
		ornBtn.TextColor3 = Color3.fromRGB(214, 214, 216)
		ornBtn.Text = if ornOn then "V1 ORNAMENT: VISIBLE" else "V1 ORNAMENT: HIDDEN"
		ornBtn.Parent = raceCard
		styleCorner(ornBtn, 5)
		styleStroke(ornBtn, if ornOn then Color3.fromRGB(108, 212, 148) else Color3.fromRGB(132, 132, 148), 1.1)
		ornBtn.MouseButton1Click:Connect(function()
			Remotes.getEvent("RaceArtifactAction"):FireServer({ action = "ToggleOrnament" })
		end)

		for _, art in ipairs(SealedArtifactRegistry.ALL) do
			local owned = ownedArt[art.id] == true
			local equipped = (activeArtId == art.id)
			local isBazaar = (art.sourceType == "BossOrBazaar" and (art.bazaarTarotPrice or 0) > 0)
			local curPity = tonumber(relicPityMap[art.id]) or 0
			local maxPity = art.hardPityKills or 8
			local row = Instance.new("Frame")
			row.Size = UDim2.new(1, -8, 0, 92)
			row.BackgroundColor3 = if equipped then Color3.fromRGB(30, 38, 48) else Color3.fromRGB(22, 24, 34)
			row.Parent = sc
			styleCorner(row, 6)
			styleStroke(row, if equipped then Color3.fromRGB(214, 184, 86) else clampMatteInk(art.accentColor), 1.3)

			local titleLbl = Instance.new("TextLabel")
			titleLbl.Position = UDim2.fromOffset(10, 6)
			titleLbl.Size = UDim2.new(1, -158, 0, 18)
			titleLbl.BackgroundTransparency = 1
			titleLbl.TextXAlignment = Enum.TextXAlignment.Left
			titleLbl.TextTruncate = Enum.TextTruncate.AtEnd
			titleLbl.Font = Enum.Font.GothamBlack
			titleLbl.TextSize = 12
			titleLbl.TextStrokeTransparency = 1
			titleLbl.TextColor3 = clampMatteInk(art.accentColor)
			titleLbl.Text = string.format("[%s] %s%s", art.grade or "Relic", art.name, if equipped then " · EQUIPPED" elseif owned then " · OWNED" else "")
			titleLbl.Parent = row

			local buffLbl = Instance.new("TextLabel")
			buffLbl.Position = UDim2.fromOffset(10, 26)
			buffLbl.Size = UDim2.new(1, -158, 0, 18)
			buffLbl.BackgroundTransparency = 1
			buffLbl.TextXAlignment = Enum.TextXAlignment.Left
			buffLbl.TextTruncate = Enum.TextTruncate.AtEnd
			buffLbl.Font = Enum.Font.GothamBold
			buffLbl.TextSize = 11
			buffLbl.TextStrokeTransparency = 1
			buffLbl.TextColor3 = Color3.fromRGB(132, 212, 160)
			buffLbl.Text = "Buff: " .. art.buffDesc
			buffLbl.Parent = row

			local drawLbl = Instance.new("TextLabel")
			drawLbl.Position = UDim2.fromOffset(10, 46)
			drawLbl.Size = UDim2.new(1, -158, 0, 18)
			drawLbl.BackgroundTransparency = 1
			drawLbl.TextXAlignment = Enum.TextXAlignment.Left
			drawLbl.TextTruncate = Enum.TextTruncate.AtEnd
			drawLbl.Font = Enum.Font.Gotham
			drawLbl.TextSize = 11
			drawLbl.TextStrokeTransparency = 1
			drawLbl.TextColor3 = Color3.fromRGB(214, 162, 72)
			drawLbl.Text = "Quirk: " .. art.drawbackDesc
			drawLbl.Parent = row

			local srcLbl = Instance.new("TextLabel")
			srcLbl.Position = UDim2.fromOffset(10, 66)
			srcLbl.Size = UDim2.new(1, -158, 0, 18)
			srcLbl.BackgroundTransparency = 1
			srcLbl.TextXAlignment = Enum.TextXAlignment.Left
			srcLbl.TextTruncate = Enum.TextTruncate.AtEnd
			srcLbl.Font = Enum.Font.Gotham
			srcLbl.TextSize = 11
			srcLbl.TextStrokeTransparency = 1
			srcLbl.TextColor3 = Color3.fromRGB(172, 180, 198)
			srcLbl.Text = string.format("%s · Pity %d/%d", art.sourceLabel, curPity, maxPity)
			srcLbl.Parent = row

			local actBtn = Instance.new("TextButton")
			actBtn.Position = UDim2.new(1, -144, 0.5, -22)
			actBtn.Size = UDim2.fromOffset(136, 44)
			actBtn.Font = Enum.Font.GothamBlack
			actBtn.TextSize = 11
			actBtn.TextWrapped = true
			actBtn.TextStrokeTransparency = 1
			actBtn.TextColor3 = Color3.fromRGB(214, 214, 216)
			if equipped then
				actBtn.BackgroundColor3 = Color3.fromRGB(132, 52, 58)
				actBtn.Text = "UNEQUIP"
				actBtn.MouseButton1Click:Connect(function()
					Remotes.getEvent("RaceArtifactAction"):FireServer({ action = "UnequipArtifact" })
				end)
			elseif owned then
				actBtn.BackgroundColor3 = Color3.fromRGB(36, 118, 72)
				actBtn.Text = "EQUIP RELIC"
				actBtn.MouseButton1Click:Connect(function()
					Remotes.getEvent("RaceArtifactAction"):FireServer({ action = "EquipArtifact", artifactId = art.id })
				end)
			elseif isBazaar then
				actBtn.BackgroundColor3 = Color3.fromRGB(112, 68, 162)
				actBtn.Text = string.format("BAZAAR BUY %d 𝕋", art.bazaarTarotPrice)
				actBtn.MouseButton1Click:Connect(function()
					Remotes.getEvent("ItemAction"):FireServer({ action = "BuyBazaarRelic", relicId = art.id })
				end)
			else
				actBtn.BackgroundColor3 = Color3.fromRGB(54, 54, 68)
				actBtn.Text = string.format("BOSS %.1f%% (P%d)", (art.dropChance or 0.15) * 100, maxPity)
			end
			actBtn.Parent = row
			styleCorner(actBtn, 6)
			styleStroke(actBtn, if equipped then Color3.fromRGB(214, 184, 86) else clampMatteInk(art.accentColor), 1.1)
		end

	elseif name == "Settings" then
		modalTitle.Text = "UX SETTINGS · MOBILE SCALE, THEME & FAST MODE"
		modalSub.Text = "UI Scale (75% - 125% across all HUDs), StyleSheet Theme, Fast Mode & Controls Legend"

		local scaleHdr = Instance.new("TextLabel")
		scaleHdr.Size = UDim2.new(1, -8, 0, 20)
		scaleHdr.BackgroundTransparency = 1
		scaleHdr.TextXAlignment = Enum.TextXAlignment.Left
		scaleHdr.Font = Enum.Font.GothamBlack
		scaleHdr.TextSize = 11
		scaleHdr.TextStrokeTransparency = 1
		scaleHdr.TextColor3 = Color3.fromRGB(214, 186, 98)
		scaleHdr.Text = "UI SCALE (75% – 125% · PROPAGATED TO ALL HUDS)"
		scaleHdr.Parent = sc

		local scaleRow = Instance.new("Frame")
		scaleRow.Name = "SettingsScaleRow"
		scaleRow.Size = UDim2.new(1, -8, 0, 44)
		scaleRow.BackgroundTransparency = 1
		scaleRow.Parent = sc

		for idx, pct in ipairs({ 75, 90, 100, 110, 125 }) do
			local activePct = math.floor(mobileScale * 100 + 0.5) == pct
			local b = Instance.new("TextButton")
			b.Name = "ScalePreset_" .. tostring(pct)
			b.Position = UDim2.new((idx - 1) * 0.20, 2, 0, 0)
			b.Size = UDim2.new(0.20, -4, 0, 44)
			b.BackgroundColor3 = if activePct then Color3.fromRGB(214, 172, 48) else Color3.fromRGB(32, 34, 48)
			b.Font = Enum.Font.GothamBlack
			b.TextSize = 12
			b.TextStrokeTransparency = 1
			b.TextColor3 = if activePct then Color3.fromRGB(16, 18, 24) else Color3.fromRGB(214, 214, 216)
			b.Text = tostring(pct) .. "%"
			b.Parent = scaleRow
			styleCorner(b, 6)
			styleStroke(b, if activePct then Color3.fromRGB(214, 194, 108) else Color3.fromRGB(72, 82, 106), 1.2)
			b.MouseButton1Click:Connect(function()
				applyUiScale(pct / 100)
				Remotes.getEvent("FeatureAction"):FireServer({
					action = "SaveSettings",
					mobileUiScale = mobileScale,
					fastMode = fastMode,
					uiTheme = uiTheme,
					controllerSkillMode = controllerSkillMode,
					controllerAssistMode = controllerAssistMode,
					hapticStrength = hapticStrength,
				})
				renderStationModal("Settings", nil)
			end)
		end

		local thBtn = Instance.new("TextButton")
		thBtn.Size = UDim2.new(1, -8, 0, 44)
		thBtn.BackgroundColor3 = if uiTheme == "HighContrastPvP" then Color3.fromRGB(22, 104, 126) else Color3.fromRGB(118, 86, 28)
		thBtn.Font = Enum.Font.GothamBlack
		thBtn.TextSize = 12
		thBtn.TextWrapped = true
		thBtn.TextStrokeTransparency = 1
		thBtn.TextColor3 = Color3.fromRGB(214, 214, 216)
		thBtn.Text = "UI Theme: " .. (if uiTheme == "HighContrastPvP" then "High-Contrast PvP" else "Victorian Tarot Gold")
		thBtn.Parent = sc
		styleCorner(thBtn, 6)
		styleStroke(thBtn, Color3.fromRGB(168, 148, 88), 1.1)
		thBtn.MouseButton1Click:Connect(function()
			uiTheme = if uiTheme == "HighContrastPvP" then "VictorianTarotGold" else "HighContrastPvP"
			TarosStyleSheet.applyTheme(uiTheme)
			Remotes.getEvent("FeatureAction"):FireServer({
				action = "SaveSettings",
				mobileUiScale = mobileScale,
				fastMode = fastMode,
				uiTheme = uiTheme,
				controllerSkillMode = controllerSkillMode,
				controllerAssistMode = controllerAssistMode,
				hapticStrength = hapticStrength,
			})
			renderStationModal("Settings", nil)
		end)

		local fm = Instance.new("TextButton")
		fm.Size = UDim2.new(1, -8, 0, 44)
		fm.BackgroundColor3 = if fastMode then Color3.fromRGB(62, 162, 98) else Color3.fromRGB(52, 54, 70)
		fm.Font = Enum.Font.GothamBlack
		fm.TextSize = 12
		fm.TextWrapped = true
		fm.TextStrokeTransparency = 1
		fm.TextColor3 = Color3.fromRGB(214, 214, 216)
		fm.Text = "Fast Mode (Low VFX for 8GB/Mobile): " .. (if fastMode then "ON" else "OFF")
		fm.Parent = sc
		styleCorner(fm, 6)
		styleStroke(fm, Color3.fromRGB(92, 112, 132), 1.1)
		fm.MouseButton1Click:Connect(function()
			fastMode = not fastMode
			Remotes.getEvent("FeatureAction"):FireServer({
				action = "SaveSettings",
				mobileUiScale = mobileScale,
				fastMode = fastMode,
				uiTheme = uiTheme,
				controllerSkillMode = controllerSkillMode,
				controllerAssistMode = controllerAssistMode,
				hapticStrength = hapticStrength,
			})
			renderStationModal("Settings", nil)
		end)

		local mt = Instance.new("TextButton")
		mt.Size = UDim2.new(1, -8, 0, 44)
		mt.BackgroundColor3 = if mobileCluster.Visible then Color3.fromRGB(68, 122, 212) else Color3.fromRGB(52, 54, 70)
		mt.Font = Enum.Font.GothamBlack
		mt.TextSize = 12
		mt.TextWrapped = true
		mt.TextStrokeTransparency = 1
		mt.TextColor3 = Color3.fromRGB(214, 214, 216)
		mt.Text = "Studio Mobile Touch Controls Preview: " .. (if mobileCluster.Visible then "ON" else "OFF")
		mt.Parent = sc
		styleCorner(mt, 6)
		styleStroke(mt, Color3.fromRGB(92, 132, 198), 1.1)
		mt.MouseButton1Click:Connect(function()
			mobilePreviewOverride = not mobileCluster.Visible
			mobileCluster.Visible = mobilePreviewOverride == true
			renderStationModal("Settings", nil)
		end)

		local function pushControllerSettings()
			if controllerSettingsCb then
				pcall(function()
					controllerSettingsCb(controllerSkillMode, controllerAssistMode, hapticStrength)
				end)
			end
			Remotes.getEvent("FeatureAction"):FireServer({
				action = "SaveSettings",
				mobileUiScale = mobileScale,
				fastMode = fastMode,
				uiTheme = uiTheme,
				controllerSkillMode = controllerSkillMode,
				controllerAssistMode = controllerAssistMode,
				hapticStrength = hapticStrength,
			})
		end

		local gpHdr = Instance.new("TextLabel")
		gpHdr.Name = "ControllerComfortHeader"
		gpHdr.Size = UDim2.new(1, -8, 0, 20)
		gpHdr.BackgroundTransparency = 1
		gpHdr.TextXAlignment = Enum.TextXAlignment.Left
		gpHdr.Font = Enum.Font.GothamBlack
		gpHdr.TextSize = 11
		gpHdr.TextStrokeTransparency = 1
		gpHdr.TextColor3 = Color3.fromRGB(214, 186, 98)
		gpHdr.Text = "CONTROLLER COMFORT SETTINGS (PLUG-AND-PLAY)"
		gpHdr.Parent = sc

		local skillModeBtn = Instance.new("TextButton")
		skillModeBtn.Name = "ControllerSkillModeBtn"
		skillModeBtn.Size = UDim2.new(1, -8, 0, 44)
		skillModeBtn.BackgroundColor3 = if controllerSkillMode == "Radial" then Color3.fromRGB(48, 68, 96) else Color3.fromRGB(88, 68, 28)
		skillModeBtn.Font = Enum.Font.GothamBlack
		skillModeBtn.TextSize = 12
		skillModeBtn.TextWrapped = true
		skillModeBtn.TextStrokeTransparency = 1
		skillModeBtn.TextColor3 = Color3.fromRGB(214, 214, 216)
		skillModeBtn.Text = "Skill Cast Style (Hold L2): " .. (if controllerSkillMode == "Radial" then "6-Slice Radial Wheel" else "Face-Button Diamond (Easy)")
		skillModeBtn.Parent = sc
		styleCorner(skillModeBtn, 6)
		styleStroke(skillModeBtn, Color3.fromRGB(196, 166, 78), 1.2)
		skillModeBtn.MouseButton1Click:Connect(function()
			controllerSkillMode = if controllerSkillMode == "Radial" then "Diamond" else "Radial"
			pushControllerSettings()
			renderStationModal("Settings", nil)
		end)

		local assistBtn = Instance.new("TextButton")
		assistBtn.Name = "ControllerAssistModeBtn"
		assistBtn.Size = UDim2.new(1, -8, 0, 44)
		assistBtn.BackgroundColor3 = if controllerAssistMode == "Assisted" then Color3.fromRGB(36, 92, 68) else Color3.fromRGB(52, 54, 70)
		assistBtn.Font = Enum.Font.GothamBlack
		assistBtn.TextSize = 12
		assistBtn.TextWrapped = true
		assistBtn.TextStrokeTransparency = 1
		assistBtn.TextColor3 = Color3.fromRGB(214, 214, 216)
		assistBtn.Text = "Camera & Lock-On Assist: " .. (if controllerAssistMode == "Assisted" then "Assisted (Auto-Face & Magnet)" else "Manual")
		assistBtn.Parent = sc
		styleCorner(assistBtn, 6)
		styleStroke(assistBtn, Color3.fromRGB(112, 178, 138), 1.2)
		assistBtn.MouseButton1Click:Connect(function()
			controllerAssistMode = if controllerAssistMode == "Assisted" then "Manual" else "Assisted"
			pushControllerSettings()
			renderStationModal("Settings", nil)
		end)

		local hapHdr = Instance.new("TextLabel")
		hapHdr.Name = "HapticStrengthHeader"
		hapHdr.Size = UDim2.new(1, -8, 0, 18)
		hapHdr.BackgroundTransparency = 1
		hapHdr.TextXAlignment = Enum.TextXAlignment.Left
		hapHdr.Font = Enum.Font.GothamBlack
		hapHdr.TextSize = 11
		hapHdr.TextStrokeTransparency = 1
		hapHdr.TextColor3 = Color3.fromRGB(204, 194, 148)
		hapHdr.Text = "HAPTIC VIBRATION STRENGTH"
		hapHdr.Parent = sc

		local hapRow = Instance.new("Frame")
		hapRow.Name = "SettingsHapticRow"
		hapRow.Size = UDim2.new(1, -8, 0, 44)
		hapRow.BackgroundTransparency = 1
		hapRow.Parent = sc

		local activeHapPct = math.floor(hapticStrength * 100 + 0.5)
		for idx, pct in ipairs(GamepadComfortConfig.HAPTIC_PRESETS) do
			local isSel = math.abs(activeHapPct - pct) <= 12
			local hb = Instance.new("TextButton")
			hb.Name = "HapticPreset_" .. tostring(pct)
			hb.Position = UDim2.new((idx - 1) * 0.20, 2, 0, 0)
			hb.Size = UDim2.new(0.20, -4, 0, 44)
			hb.BackgroundColor3 = if isSel then Color3.fromRGB(214, 172, 48) else Color3.fromRGB(32, 34, 48)
			hb.Font = Enum.Font.GothamBlack
			hb.TextSize = 12
			hb.TextStrokeTransparency = 1
			hb.TextColor3 = if isSel then Color3.fromRGB(16, 18, 24) else Color3.fromRGB(214, 214, 216)
			hb.Text = tostring(pct) .. "%"
			hb.Parent = hapRow
			styleCorner(hb, 6)
			styleStroke(hb, if isSel then Color3.fromRGB(214, 194, 108) else Color3.fromRGB(72, 82, 106), 1.2)
			hb.MouseButton1Click:Connect(function()
				hapticStrength = pct / 100
				pushControllerSettings()
				renderStationModal("Settings", nil)
			end)
		end

		local legendCard = Instance.new("Frame")
		legendCard.Name = "ControlsLegendCard"
		legendCard.Size = UDim2.new(1, -8, 0, 68)
		legendCard.BackgroundColor3 = Color3.fromRGB(22, 26, 38)
		legendCard.Parent = sc
		styleCorner(legendCard, 6)
		styleStroke(legendCard, Color3.fromRGB(128, 152, 188), 1.2)
		local legendTitle = Instance.new("TextLabel")
		legendTitle.Position = UDim2.fromOffset(10, 6)
		legendTitle.Size = UDim2.new(1, -20, 0, 16)
		legendTitle.BackgroundTransparency = 1
		legendTitle.TextXAlignment = Enum.TextXAlignment.Left
		legendTitle.Font = Enum.Font.GothamBlack
		legendTitle.TextSize = 11
		legendTitle.TextStrokeTransparency = 1
		legendTitle.TextColor3 = Color3.fromRGB(214, 186, 98)
		legendTitle.Text = "CONTROLS LEGEND (KEYBOARD & NAVAL HELM)"
		legendTitle.Parent = legendCard
		local legendBody = Instance.new("TextLabel")
		legendBody.Position = UDim2.fromOffset(10, 24)
		legendBody.Size = UDim2.new(1, -20, 0, 38)
		legendBody.BackgroundTransparency = 1
		legendBody.TextXAlignment = Enum.TextXAlignment.Left
		legendBody.TextWrapped = true
		legendBody.Font = Enum.Font.GothamBold
		legendBody.TextSize = 11
		legendBody.TextStrokeTransparency = 1
		legendBody.TextColor3 = Color3.fromRGB(196, 206, 216)
		legendBody.Text = "[1-4] Hotbar · [Z/X/C/V/F/G] Skills · [B] BLOCK · [R] Parry · [Q] Dash · [J/K] Buso/Instinct · [Y] Zoan · [U] Race (Sea 2+) · [Space x6] Geppo · [T] Flash-Step · [H] Conqueror"
		legendBody.Parent = legendCard
	end
end

-- =========================================================================
-- PUBLIC MODAL & STATE API
-- =========================================================================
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
	if lastRenderedModalName ~= name then
		savedModalScrollY[name] = 0
	end
	activeModalName = name
	activeModalMeta = meta or {}
	modalBackdrop.Visible = true
	pcall(function()
		local pg = Players.LocalPlayer and Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
		local folder = pg and pg:FindFirstChild("TarosInputContexts")
		local menuCtx = folder and folder:FindFirstChild("MenuInputContext") :: any
		if menuCtx then menuCtx.Enabled = true end
	end)

	if name == "Stats" then renderStatsModal()
	elseif name == "Items" then renderItemsModal()
	elseif name == "Pathways" then renderPathwayModal()
	elseif name == "Titles" then renderTitlesModal()
	elseif name == "Codes" then renderCodesModal()
	elseif name == "JourneyMap" then renderJourneyMapModal()
	elseif name == "Allies" then
		Remotes.getEvent("AllyAction"):FireServer({ action = "Refresh" })
		renderAlliesModal()
	elseif name == "TradingTable" then
		if tradeInviteBanner then tradeInviteBanner.Visible = false end
		Remotes.getEvent("TradeAction"):FireServer({ action = "Open" })
		renderTradingTableModal()
	elseif name == "Powers" then
		clearChildren(modalContent)
		local sc = makeScroller(modalContent)
		local p: any = (latestState and latestState.profile) or {}
		local race = RaceRegistry.get(p.raceId or p.lineageId)
		local pas = AccessoriesAndPassives.getPassive(p.activePassiveId)
		local auraCol = AccessoriesAndPassives.getAuraColor(p.activeAuraColorId)
		modalTitle.Text = "POWERS, 8 RACES, AURA COLORS & DAILY STREAK"
		modalSub.Text = string.format("Race: %s | Passive: %s | Aura: %s | [B] BLOCK · [Y] Zoan · [Space x6] Geppo · [T] Flash-Step · [H] Conqueror", race.name, if pas then pas.name else "None", auraCol.name)

		local function addActionRow(text: string, bg: Color3, col: Color3, payload: { [string]: any })
			local btn = Instance.new("TextButton")
			btn.Size = UDim2.new(1, -8, 0, 44)
			btn.BackgroundColor3 = bg
			btn.Font = Enum.Font.GothamBold
			btn.TextSize = 12
			btn.TextWrapped = true
			btn.TextStrokeTransparency = 1
			btn.TextColor3 = clampMatteInk(col)
			btn.Text = text
			btn.Parent = sc
			styleCorner(btn, 6)
			styleStroke(btn, clampMatteInk(col), 1.3)
			btn.MouseButton1Click:Connect(function()
				Remotes.getEvent("FeatureAction"):FireServer(payload)
			end)
		end

		addActionRow("CLAIM 7-DAY DAILY LOGIN REWARD (Verits V| + Tarots)", Color3.fromRGB(28, 72, 48), Color3.fromRGB(118, 214, 162), { action = "ClaimDaily" })
		addActionRow("ROLL COMBAT PASSIVE (100 Tarots) — Current: " .. (if pas then (pas.name .. " — " .. pas.desc) else "None"), Color3.fromRGB(48, 32, 74), Color3.fromRGB(198, 162, 216), { action = "RollPassive" })
		addActionRow(string.format("ROLL RACE — 150 Tarots (8 Races) — Current: %s (%s)", race.name, race.v1Desc), Color3.fromRGB(28, 48, 74), race.color, { action = "RollLineage" })

		local raBtn = Instance.new("TextButton")
		raBtn.Size = UDim2.new(1, -8, 0, 44)
		raBtn.BackgroundColor3 = Color3.fromRGB(46, 34, 68)
		raBtn.Font = Enum.Font.GothamBlack
		raBtn.TextSize = 12
		raBtn.TextWrapped = true
		raBtn.TextStrokeTransparency = 1
		raBtn.TextColor3 = Color3.fromRGB(204, 186, 216)
		raBtn.Text = "OPEN RACES & SEALED ARTIFACTS (8 RACES · 12 RELICS)"
		raBtn.Parent = sc
		styleCorner(raBtn, 6)
		styleStroke(raBtn, Color3.fromRGB(168, 128, 212), 1.4)
		raBtn.MouseButton1Click:Connect(function()
			HudAndMenus.openModal("RaceAndArtifacts")
		end)

		for _, cid in ipairs(AccessoriesAndPassives.AURA_COLOR_ORDER) do
			local cdef = AccessoriesAndPassives.AURA_COLORS[cid]
			addActionRow(string.format("BUSO AURA COLOR: %s (%d Tarots) — CLICK TO BUY/EQUIP", cdef.name, cdef.tarotCost), Color3.fromRGB(26, 28, 40), cdef.color, { action = "BuyAuraColor", colorId = cid })
		end
	else renderStationModal(name, activeModalMeta) end
	lastRenderedModalName = name
	local scroller = modalContent:FindFirstChildOfClass("ScrollingFrame")
	EasyGamepadUINavigator.onModalOpened(name, modalFrame, scroller)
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
		local folder = pg and pg:FindFirstChild("TarosInputContexts")
		local menuCtx = folder and folder:FindFirstChild("MenuInputContext") :: any
		if menuCtx then menuCtx.Enabled = false end
	end)
end

function HudAndMenus.setControllerSettingsCallback(fn: (string, string, number) -> ())
	controllerSettingsCb = fn
end

function HudAndMenus.setGamepadSkillHudVisible(gamepadActive: boolean)
	gamepadHideMobile = gamepadActive == true
	if mobileCluster then
		if gamepadHideMobile then
			mobileCluster.Visible = false
		elseif mobilePreviewOverride ~= nil then
			mobileCluster.Visible = mobilePreviewOverride == true
		else
			mobileCluster.Visible = isTouchPreferred()
		end
	end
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
	local step = if dir >= 0 then 1 else -1
	local nextIdx = ((curIdx - 1 + step) % #MENU_TAB_ORDER) + 1
	HudAndMenus.openModal(MENU_TAB_ORDER[nextIdx])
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
		local nextIdx = ((curIdx - 1 + step) % #ITEMS_TAB_ORDER) + 1
		activeItemsTab = ITEMS_TAB_ORDER[nextIdx]
		savedModalScrollY["Items"] = 0
		renderItemsModal()
	elseif activeModalName == "BoatDealer" then
		local nextFilter = (activeBoatSeaFilter + step) % 3
		activeBoatSeaFilter = nextFilter
		savedModalScrollY["BoatDealer"] = 0
		renderStationModal("BoatDealer", activeModalMeta)
	end
end

function HudAndMenus.isRepeatQuestAvailable(): boolean
	return repeatWindowActive == true and lastRepeatQuestId ~= nil and lastRepeatQuestId ~= ""
end

function HudAndMenus.triggerRepeatQuest(): boolean
	if not HudAndMenus.isRepeatQuestAvailable() then
		return false
	end
	local qid = lastRepeatQuestId
	repeatWindowActive = false
	syncQuestCardVisibility()
	Remotes.getEvent("QuestAction"):FireServer({ action = "Repeat", questId = qid })
	return true
end

function HudAndMenus.toggleMenuDrawer()
	menuDrawerOpen = not menuDrawerOpen
	if menuDrawer then
		menuDrawer.Visible = menuDrawerOpen
	end
	syncQuestCardVisibility()
end

function HudAndMenus.getCurrentSkillSlots(): { { key: string, name: string, skillUid: string?, locked: boolean? } }
	return latestSkillDescriptors
end

function HudAndMenus.refreshSocialCodexModal()
	if not modalBackdrop or not modalBackdrop.Visible then return end
	if activeModalName == "SecretOrder" or activeModalName == "Codex" then
		if isModalTextBoxFocused() then return end
		captureActiveModalScroll()
		renderStationModal(activeModalName, activeModalMeta)
		lastRenderedModalName = activeModalName
	end
end

function HudAndMenus.isModalOpen(): boolean
	return modalBackdrop ~= nil and modalBackdrop.Visible
end

function HudAndMenus.isCrosshairEnabled(): boolean
	return crosshairEnabled
end

local function refreshSkillStunVisuals()
	local now = os.clock()
	local stunned = now < localStunUntil
	for key, btn in pairs(skillButtonsByKey) do
		if btn and btn.Parent then
			local baseTxt = skillBaseTextByKey[key] or ("[" .. key .. "]")
			local st = btn:FindFirstChildOfClass("UIStroke")
			local queued = stunned and bufferedCounterKey == key
			if queued then
				btn.Text = string.format("[%s]\n[COUNTER QUEUED]", key)
				btn.TextColor3 = Color3.fromRGB(64, 198, 216)
				btn.BackgroundColor3 = Color3.fromRGB(16, 44, 58)
				if st then
					st.Color = Color3.fromRGB(64, 198, 216)
					st.Thickness = 2.2
				end
			else
				btn.Text = baseTxt
				btn.TextColor3 = Color3.fromRGB(214, 214, 216)
				btn.BackgroundColor3 = Color3.fromRGB(22, 26, 38)
				if st then
					st.Color = Color3.fromRGB(98, 112, 148)
					st.Thickness = 1.4
				end
			end
		end
	end
end

local function setBufferedCounterState(key: string?, stunDur: number?)
	local dur = math.clamp(tonumber(stunDur) or 1.75, 0.25, 3.0)
	localStunUntil = os.clock() + dur
	if key and key ~= "" then
		bufferedCounterKey = string.upper(key)
	end
	stunResetToken += 1
	local myTok = stunResetToken
	refreshSkillStunVisuals()
	task.delay(dur + 0.05, function()
		if stunResetToken == myTok then
			localStunUntil = 0
			bufferedCounterKey = nil
			refreshSkillStunVisuals()
		end
	end)
end

function HudAndMenus.setBufferedCounterKey(key: string?, stunDuration: number?)
	setBufferedCounterState(key, stunDuration)
end

local function toggleCrosshair()
	crosshairEnabled = not crosshairEnabled
	if crosshairFrame then
		crosshairFrame.Visible = crosshairEnabled
	end
	if aimBtn then
		aimBtn.BackgroundColor3 = if crosshairEnabled then Color3.fromRGB(40, 96, 54) else Color3.fromRGB(28, 48, 34)
		aimBtn.Text = if crosshairEnabled then "AIM: ON" else "AIM"
	end
	if mobileShiftLockBtn then
		mobileShiftLockBtn.BackgroundColor3 = if crosshairEnabled then Color3.fromRGB(40, 128, 68) else Color3.fromRGB(36, 48, 42)
		mobileShiftLockBtn.Text = if crosshairEnabled then "LOCK\nON" else "LOCK\nAIM"
		local st = mobileShiftLockBtn:FindFirstChildOfClass("UIStroke")
		if st then
			st.Color = if crosshairEnabled then Color3.fromRGB(68, 214, 118) else Color3.fromRGB(16, 16, 24)
		end
	end
end

local function syncQuestCardVisibility()
	local compact = isCompactLayout()
	if skillStackFrame then
		skillStackFrame.Visible = (not isNavalHelmSeated) and (not (compact and menuDrawerOpen))
	end
	if rightTop then
		rightTop.Visible = not (compact and menuDrawerOpen)
	end
	if not questCard then return end
	local devVis = isAuthDevLocal and devArsenalBtn ~= nil and devArsenalBtn.Visible
	if questRepeatBtn then
		local showRepeat = repeatWindowActive and not hasActiveQuest and not isNavalHelmSeated
		questRepeatBtn.Visible = showRepeat and (not compact or not menuDrawerOpen)
		if compact then
			if devVis then
				questRepeatBtn.Position = UDim2.fromOffset(50, 48)
				questRepeatBtn.Size = UDim2.fromOffset(120, 44)
			else
				questRepeatBtn.Position = UDim2.fromOffset(0, 48)
				questRepeatBtn.Size = UDim2.fromOffset(170, 44)
			end
		else
			questRepeatBtn.Position = UDim2.fromOffset(0, if menuDrawerOpen then 424 else 122)
			questRepeatBtn.Size = UDim2.fromOffset(220, 44)
		end
	end
	if not hasActiveQuest or isNavalHelmSeated then
		questCard.Visible = false
		return
	end
	if compact then
		if devVis then
			questCard.Position = UDim2.fromOffset(50, 48)
			questCard.Size = UDim2.fromOffset(120, 48)
		else
			questCard.Position = UDim2.fromOffset(0, 48)
			questCard.Size = UDim2.fromOffset(170, 48)
		end
		questCard.Visible = not menuDrawerOpen
	else
		questCard.Position = UDim2.fromOffset(0, if menuDrawerOpen then 424 else 122)
		questCard.Size = UDim2.fromOffset(220, 56)
		questCard.Visible = true
	end
end

local function rebuildContextualSkills(slot: number, profile: any)
	local compact = isCompactLayout()
	local sig = string.format("%d|%s|%s|%s|%s",
		slot,
		tostring(profile.activeDevilFruitId or ""),
		tostring(profile.equippedWeapon or ""),
		tostring(profile.activePathwayId or ""),
		tostring(compact)
	)
	if sig == lastSkillSig then
		refreshSkillStunVisuals()
		return
	end
	lastSkillSig = sig

	clearChildren(skillStackFrame)
	CooldownHUDController.clearBindings()
	table.clear(latestSkillDescriptors)
	skillButtonsByKey = {}
	skillBaseTextByKey = {}

	local skills: { { key: string, label: string } } = {}

	if slot == 1 then
		local style = CombatStyleRegistry.get(profile.activeCombatStyleId)
		local styleMas = (profile.masteryArchive and profile.masteryArchive["melee:" .. style.id]) or 1
		skills = {}
		for _, mv in ipairs(style.moves) do
			local lockedTag = if styleMas < mv.masteryReq then (" (M" .. tostring(mv.masteryReq) .. ")") else ""
			table.insert(skills, { key = mv.key, label = mv.name .. lockedTag })
		end
	elseif slot == 2 and profile.activeDevilFruitId then
		if DevArsenalConfig.isDeveloperFruit(profile.activeDevilFruitId) then
			local m = DevArsenalConfig.SHINMEI_FRUIT_DEF.moves
			skills = {
				{ key = "Z", label = m.z },
				{ key = "X", label = m.x },
				{ key = "C", label = m.c },
				{ key = "V", label = m.v },
				{ key = "F", label = m.f },
				{ key = "G", label = m.g },
			}
		else
			local f = DevilFruitRegistry.get(profile.activeDevilFruitId)
			if f then
				skills = {
					{ key = "Z", label = f.moves.z },
					{ key = "X", label = f.moves.x },
					{ key = "C", label = f.moves.c },
					{ key = "V", label = f.moves.v },
					{ key = "F", label = f.moves.f },
					{ key = "G", label = f.moves.g },
				}
			end
		end
	elseif slot == 3 then
		if profile.equippedWeapon == TingenHarborGrapple.id and profile.ownedGrapple then
			skills = {
				{ key = "Z", label = TingenHarborGrapple.zMove.name },
				{ key = "X", label = TingenHarborGrapple.xMove.name },
			}
		else
			local w = WeaponsCatalog.getWeapon(profile.equippedWeapon)
			skills = {
				{ key = "Z", label = w.zMoveName },
				{ key = "X", label = w.xMoveName },
			}
		end
	elseif slot == 4 and profile.activePathwayId then
		if DevArsenalConfig.isDeveloperPathway(profile.activePathwayId) then
			local m = DevArsenalConfig.GRAY_FOG_PATHWAY_DEF.moves
			skills = {
				{ key = "Z", label = m.Z },
				{ key = "X", label = m.X },
				{ key = "C", label = m.C },
				{ key = "V", label = m.V },
				{ key = "F", label = m.F },
				{ key = "G", label = m.G },
			}
		else
			local path = PathwayRegistry.get(profile.activePathwayId)
			if path then
				local pMas = (profile.masteryArchive and profile.masteryArchive["pathway:" .. path.id]) or 1
				local u = PathwayRegistry.SEA1_SKILL_UNLOCKS
				local function lblWithLock(k: string, rawName: string): string
					local req = (u :: any)[k] or 1
					return if pMas < req then (rawName .. " (M" .. tostring(req) .. ")") else rawName
				end
				skills = {
					{ key = "Z", label = lblWithLock("Z", path.sequences[9].moves.Z) },
					{ key = "X", label = lblWithLock("X", path.sequences[9].moves.X) },
					{ key = "C", label = lblWithLock("C", path.sequences[8].moves.C) },
					{ key = "V", label = lblWithLock("V", path.sequences[8].moves.V) },
					{ key = "F", label = lblWithLock("F", path.sequences[7].moves.F) },
					{ key = "G", label = lblWithLock("G", path.sequences[7].moves.G) },
				}
			end
		end
	end

	if compact then
		local grid = Instance.new("UIGridLayout")
		grid.CellSize = UDim2.fromOffset(60, 44)
		grid.CellPadding = UDim2.fromOffset(4, 4)
		grid.FillDirection = Enum.FillDirection.Horizontal
		grid.FillDirectionMaxCells = 3
		grid.HorizontalAlignment = Enum.HorizontalAlignment.Right
		grid.SortOrder = Enum.SortOrder.LayoutOrder
		grid.Parent = skillStackFrame
	else
		local layout = Instance.new("UIListLayout")
		layout.Padding = UDim.new(0, 6)
		layout.SortOrder = Enum.SortOrder.LayoutOrder
		layout.Parent = skillStackFrame
	end

	for idx, sk in ipairs(skills) do
		local btn = Instance.new("TextButton")
		btn.LayoutOrder = idx
		btn.Size = if compact then UDim2.fromOffset(60, 44) else UDim2.new(1, 0, 0, 44)
		btn.BackgroundColor3 = Color3.fromRGB(22, 26, 38)
		btn.BackgroundTransparency = 0.14
		btn.ClipsDescendants = true
		btn.Font = Enum.Font.GothamBlack
		btn.TextSize = if compact then 10 else 12
		btn.TextWrapped = true
		btn.TextTruncate = Enum.TextTruncate.AtEnd
		btn.TextStrokeTransparency = 1
		btn.TextColor3 = Color3.fromRGB(214, 214, 216)
		local displayText = if compact then string.format("[%s]\n%s", sk.key, string.sub(sk.label, 1, 8)) else string.format("[%s] %s", sk.key, sk.label)
		btn.Text = displayText
		btn.AutoButtonColor = false
		btn.Parent = skillStackFrame
		styleCorner(btn, 6)
		local triData = if latestState then latestState.triTagResonance else nil
		local rimColor = if triData and triData.tier and triData.tier ~= "None" and triData.color then clampMatteInk(triData.color) else Color3.fromRGB(98, 112, 148)
		styleStroke(btn, rimColor, if triData and triData.tier and triData.tier ~= "None" then 1.7 else 1.4)

		local activeSlotItemId = if slot == 1
			then (profile.activeCombatStyleId or "combat")
			elseif slot == 2 then (profile.activeDevilFruitId or "none")
			elseif slot == 3 then (profile.equippedWeapon or "none")
			elseif slot == 4 then (profile.activePathwayId or "none")
			else "default"
		local skillUid = if slot == 3 and profile.equippedWeapon == TingenHarborGrapple.id and profile.ownedGrapple
			then CooldownConfig.forGrapple(sk.key)
			else CooldownConfig.forSlotSkill(slot, activeSlotItemId, sk.key)
		CooldownHUDController.registerButton(skillUid, btn)
		table.insert(latestSkillDescriptors, {
			key = sk.key,
			name = sk.label,
			skillUid = skillUid,
			locked = (string.find(sk.label, "(M", 1, true) ~= nil),
		})

		-- Tap-hold linear charge indicator (0.0s -> 1.2s)
		local chargeFill = Instance.new("Frame")
		chargeFill.Name = "ChargeFill"
		chargeFill.Size = UDim2.fromScale(0, 1)
		chargeFill.BackgroundColor3 = Color3.fromRGB(214, 172, 48)
		chargeFill.BackgroundTransparency = 0.62
		chargeFill.BorderSizePixel = 0
		chargeFill.ZIndex = 1
		chargeFill.Parent = btn
		styleCorner(chargeFill, 5)
		btn.ZIndex = 2

		local holding = false
		local holdStart = 0
		local chargeTween: Tween? = nil
		local activeInput: InputObject? = nil

		local function cancelCharge()
			holding = false
			activeInput = nil
			if chargeTween then
				chargeTween:Cancel()
				chargeTween = nil
			end
			if chargeFill.Parent then
				chargeFill.Size = UDim2.fromScale(0, 1)
			end
		end

		local function finishAndDispatch()
			if not holding then return end
			local elapsed = math.clamp(os.clock() - holdStart, 0, 1.2)
			cancelCharge()
			if slot == 3 and profile.equippedWeapon == TingenHarborGrapple.id and profile.ownedGrapple and (sk.key == "Z" or sk.key == "X") then
				local gc = getGrappleController()
				if gc and type(gc.triggerMobile) == "function" then
					gc.triggerMobile(sk.key)
					return
				end
			end
			if os.clock() < localStunUntil then
				bufferedCounterKey = sk.key
				refreshSkillStunVisuals()
			end
			Remotes.getEvent("CombatAction"):FireServer({
				action = "Skill",
				key = sk.key,
				chargeDuration = elapsed,
			})
		end

		btn.InputBegan:Connect(function(input: InputObject)
			if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then
				return
			end
			if holding then return end
			if not CooldownHUDController.canAttemptUse(skillUid, if os.clock() < localStunUntil then localStunUntil else nil) then
				return
			end
			holding = true
			activeInput = input
			holdStart = os.clock()
			if not (slot == 3 and profile.equippedWeapon == TingenHarborGrapple.id and profile.ownedGrapple and (sk.key == "Z" or sk.key == "X")) then
				Remotes.getEvent("CombatAction"):FireServer({
					action = "SkillBegin",
					key = sk.key,
				})
			end
			chargeFill.Size = UDim2.fromScale(0, 1)
			local tw = TweenService:Create(chargeFill, TweenInfo.new(1.2, Enum.EasingStyle.Linear), {
				Size = UDim2.fromScale(1, 1),
			})
			chargeTween = tw
			tw:Play()
		end)

		btn.InputEnded:Connect(function(input: InputObject)
			if holding and (input == activeInput or input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
				finishAndDispatch()
			end
		end)

		btn.Destroying:Connect(cancelCharge)

		skillButtonsByKey[sk.key] = btn
		skillBaseTextByKey[sk.key] = displayText
	end

	refreshSkillStunVisuals()
end

local function applyResponsiveLayout()
	if not screenGui then return end
	local compact = isCompactLayout()

	if islandBanner then
		islandBanner.Position = if compact then UDim2.new(0.485, 0, 0, 2) else UDim2.new(0.5, 0, 0, 2)
		islandBanner.Size = if compact then UDim2.fromOffset(192, 18) else UDim2.fromOffset(332, 22)
		islandBanner.TextSize = if compact then 11 else 12
	end
	if clockBanner then
		clockBanner.Position = if compact then UDim2.new(0.485, 0, 0, 21) else UDim2.new(0.5, 0, 0, 25)
		clockBanner.Size = if compact then UDim2.fromOffset(192, 15) else UDim2.fromOffset(332, 16)
	end
	if bossFrame and bossSizeLimit then
		if compact then
			bossFrame.Position = UDim2.new(0.485, 0, 0, 38)
			bossFrame.Size = UDim2.new(0.34, 0, 0, 36)
			bossSizeLimit.MinSize = Vector2.new(180, 36)
			bossSizeLimit.MaxSize = Vector2.new(192, 36)
		else
			bossFrame.Position = UDim2.new(0.5, 0, 0, 44)
			bossFrame.Size = UDim2.fromScale(0.56, 0.08)
			bossSizeLimit.MinSize = Vector2.new(240, 38)
			bossSizeLimit.MaxSize = Vector2.new(440, 46)
		end
	end

	if leftCol then
		leftCol.Position = if compact then UDim2.fromOffset(4, 2) else UDim2.fromOffset(14, 16)
		leftCol.Size = if compact then UDim2.fromOffset(170, 96) else UDim2.fromOffset(220, 500)
	end
	if currencyCard then
		currencyCard.Size = if compact then UDim2.fromOffset(108, 44) else UDim2.fromOffset(180, 66)
		if veritsLabel then
			veritsLabel.Position = if compact then UDim2.fromOffset(6, 2) else UDim2.fromOffset(8, 3)
			veritsLabel.Size = if compact then UDim2.new(1, -12, 0, 14) else UDim2.new(1, -16, 0, 18)
			veritsLabel.TextSize = if compact then 11 else 14
		end
		if tarotsLabel then
			tarotsLabel.Position = if compact then UDim2.fromOffset(6, 15) else UDim2.fromOffset(8, 21)
			tarotsLabel.Size = if compact then UDim2.new(1, -12, 0, 14) else UDim2.new(1, -16, 0, 17)
			tarotsLabel.TextSize = if compact then 10 else 13
		end
		if auraLabel then
			auraLabel.Position = if compact then UDim2.fromOffset(6, 29) else UDim2.fromOffset(8, 38)
			auraLabel.Size = if compact then UDim2.new(1, -12, 0, 13) else UDim2.new(1, -16, 0, 16)
			auraLabel.TextSize = if compact then 10 else 11
		end
	end
	if menuToggleBtn then
		menuToggleBtn.Position = if compact then UDim2.fromOffset(112, 0) else UDim2.fromOffset(0, 72)
		menuToggleBtn.Size = if compact then UDim2.fromOffset(58, 44) else UDim2.fromOffset(104, 44)
	end
	if devArsenalBtn then
		devArsenalBtn.Position = if compact then UDim2.fromOffset(0, 48) else UDim2.fromOffset(110, 72)
		devArsenalBtn.Size = if compact then UDim2.fromOffset(46, 44) else UDim2.fromOffset(70, 44)
	end
	if menuDrawer and drawerGrid and drawerPadding then
		if compact then
			menuDrawer.AnchorPoint = Vector2.new(0.5, 0)
			menuDrawer.Position = UDim2.new(0.5, 0, 0, 2)
			menuDrawer.Size = UDim2.fromOffset(518, 96)
			drawerPadding.PaddingLeft = UDim.new(0, 4)
			drawerPadding.PaddingRight = UDim.new(0, 4)
			drawerPadding.PaddingTop = UDim.new(0, 2)
			drawerPadding.PaddingBottom = UDim.new(0, 2)
			drawerGrid.CellSize = UDim2.fromOffset(82, 44)
			drawerGrid.CellPadding = UDim2.fromOffset(3, 2)
			drawerGrid.FillDirectionMaxCells = 6
		else
			menuDrawer.AnchorPoint = Vector2.new(0, 0)
			menuDrawer.Position = UDim2.fromOffset(14, 138)
			menuDrawer.Size = UDim2.fromOffset(220, 294)
			drawerPadding.PaddingLeft = UDim.new(0, 4)
			drawerPadding.PaddingRight = UDim.new(0, 4)
			drawerPadding.PaddingTop = UDim.new(0, 4)
			drawerPadding.PaddingBottom = UDim.new(0, 4)
			drawerGrid.CellSize = UDim2.fromOffset(102, 44)
			drawerGrid.CellPadding = UDim2.fromOffset(4, 4)
			drawerGrid.FillDirectionMaxCells = 2
		end
	end
	syncQuestCardVisibility()

	if bottomCenter and bcLimit then
		if compact then
			bottomCenter.Position = UDim2.new(0.44, 0, 1, -4)
			bottomCenter.Size = UDim2.new(0.34, 0, 0, 82)
			bcLimit.MinSize = Vector2.new(196, 82)
			bcLimit.MaxSize = Vector2.new(290, 86)
		else
			bottomCenter.Position = UDim2.new(0.5, 0, 1, -8)
			bottomCenter.Size = UDim2.new(0.52, 0, 0, 112)
			bcLimit.MinSize = Vector2.new(340, 108)
			bcLimit.MaxSize = Vector2.new(540, 120)
		end
	end
	if statusStrip then
		statusStrip.AnchorPoint = Vector2.new(0.5, 0)
		if compact then
			statusStrip.Position = UDim2.new(0.5, 0, 0, -18)
			statusStrip.Size = UDim2.new(1, 0, 0, 16)
		else
			statusStrip.Position = UDim2.new(0.5, 30, 0, -19)
			statusStrip.Size = UDim2.new(1, -60, 0, 16)
		end
	end
	if barsArea then
		if compact then
			barsArea.Position = UDim2.fromOffset(38, 0)
			barsArea.Size = UDim2.new(1, -42, 0, 34)
		else
			barsArea.Position = UDim2.fromOffset(60, 0)
			barsArea.Size = UDim2.new(1, -60, 0, 40)
		end
	end
	if hpBgFrame and energyBgFrame and xpBgFrame and masteryBgFrame then
		if compact then
			hpBgFrame.Position = UDim2.new(0, 0, 0, 0)
			hpBgFrame.Size = UDim2.new(0.5, -2, 0, 17)
			energyBgFrame.Position = UDim2.new(0.5, 2, 0, 0)
			energyBgFrame.Size = UDim2.new(0.5, -2, 0, 17)
			xpBgFrame.Position = UDim2.new(0, 0, 0, 19)
			xpBgFrame.Size = UDim2.new(0.5, -2, 0, 13)
			masteryBgFrame.Position = UDim2.new(0.5, 2, 0, 19)
			masteryBgFrame.Size = UDim2.new(0.5, -2, 0, 13)
		else
			hpBgFrame.Position = UDim2.new(0, 0, 0, 0)
			hpBgFrame.Size = UDim2.new(0.5, -3, 0, 20)
			energyBgFrame.Position = UDim2.new(0.5, 3, 0, 0)
			energyBgFrame.Size = UDim2.new(0.5, -3, 0, 20)
			xpBgFrame.Position = UDim2.new(0, 0, 0, 23)
			xpBgFrame.Size = UDim2.new(0.5, -3, 0, 13)
			masteryBgFrame.Position = UDim2.new(0.5, 3, 0, 23)
			masteryBgFrame.Size = UDim2.new(0.5, -3, 0, 13)
		end
	end
	if diamondBadge then
		local sz = if compact then 22 else 40
		diamondBadge.Size = UDim2.fromOffset(sz, sz)
		diamondBadge.Position = if compact then UDim2.fromOffset(18, 16) else UDim2.fromOffset(26, 18)
	end
	if levelValueLabel then
		levelValueLabel.Position = if compact then UDim2.fromOffset(18, 16) else UDim2.fromOffset(26, 18)
		levelValueLabel.Size = if compact then UDim2.fromOffset(30, 20) else UDim2.fromOffset(44, 28)
		levelValueLabel.TextSize = if compact then 12 else 16
	end
	if hotbarRow and hbLayout then
		hotbarRow.Position = if compact then UDim2.fromOffset(0, 36) else UDim2.fromOffset(0, 48)
		hotbarRow.Size = if compact then UDim2.new(1, 0, 0, 44) else UDim2.new(1, 0, 0, 62)
		hbLayout.Padding = if compact then UDim.new(0, 4) else UDim.new(0, 6)
		for i = 1, 4 do
			local b = hotbarButtons[i]
			if b then
				b.Size = if compact then UDim2.new(0.25, -3, 1, 0) else UDim2.new(0.25, -4.5, 1, 0)
				b.TextSize = if compact then 10 else 11
			end
		end
	end

	if rightTop and busoPill and instinctPill and aimBtn then
		rightTop.AnchorPoint = Vector2.new(1, 0)
		if compact then
			rightTop.Position = UDim2.new(1, -4, 0, 2)
			rightTop.Size = UDim2.fromOffset(192, 44)
			busoPill.Position = UDim2.fromOffset(0, 0)
			busoPill.Size = UDim2.fromOffset(94, 44)
			instinctPill.Position = UDim2.fromOffset(98, 0)
			instinctPill.Size = UDim2.fromOffset(94, 44)
			aimBtn.Visible = false
			if desktopZoanBtn then desktopZoanBtn.Visible = false end
		else
			rightTop.Position = UDim2.new(1, -14, 0, 48)
			rightTop.Size = UDim2.fromOffset(212, 144)
			busoPill.Position = UDim2.fromOffset(0, 0)
			busoPill.Size = UDim2.fromOffset(212, 44)
			instinctPill.Position = UDim2.fromOffset(0, 48)
			instinctPill.Size = UDim2.fromOffset(142, 44)
			aimBtn.Position = UDim2.fromOffset(146, 48)
			aimBtn.Size = UDim2.fromOffset(66, 44)
			aimBtn.Visible = true
			if desktopZoanBtn then
				desktopZoanBtn.Position = UDim2.fromOffset(0, 96)
				desktopZoanBtn.Size = UDim2.fromOffset(212, 44)
				local p = latestState and latestState.profile
				local activeFDef = if p and p.activeDevilFruitId then DevilFruitRegistry.get(p.activeDevilFruitId) else nil
				desktopZoanBtn.Visible = (activeFDef ~= nil and activeFDef.family == "Zoan")
			end
		end
	end

	if skillStackFrame then
		skillStackFrame.AnchorPoint = Vector2.new(1, 0)
		skillStackFrame.Visible = (not isNavalHelmSeated) and (not (compact and menuDrawerOpen))
		if compact then
			-- 3x2 compact grid at y: 50..142px (192x92) -> clear of rightTop (2..46) & mobileCluster (bottom 96px) even at 712x324 @1.25x
			skillStackFrame.Position = UDim2.new(1, -4, 0, 50)
			skillStackFrame.Size = UDim2.fromOffset(192, 92)
		else
			skillStackFrame.Position = UDim2.new(1, -14, 0, 200)
			skillStackFrame.Size = UDim2.fromOffset(212, 294)
		end
	end
	CooldownHUDController.updateLayout(compact)

	if rightTop then
		rightTop.Visible = not (compact and menuDrawerOpen)
	end

	if mobileCluster and mobilePreviewOverride == nil then
		mobileCluster.Visible = (not gamepadHideMobile) and isTouchPreferred()
	end

	if controlsLegendLabel then
		controlsLegendLabel.Visible = not compact
	end

	if latestState and latestState.profile then
		local slot = tonumber(latestState.activeHotbarSlot) or 1
		rebuildContextualSkills(slot, latestState.profile)
	end
end

function HudAndMenus.updateDevArsenal(snap: any)
	latestDevArsenal = snap
	CooldownHUDController.updateDevState(snap)
	if typeof(snap) == "table" and snap.authorized == true then
		isAuthDevLocal = true
		if devArsenalBtn then
			devArsenalBtn.Visible = true
		end
		syncQuestCardVisibility()
	end
	if modalBackdrop and modalBackdrop.Visible and activeModalName == "DevArsenal" then
		captureActiveModalScroll()
		renderStationModal("DevArsenal", activeModalMeta)
		lastRenderedModalName = "DevArsenal"
	end
end

function HudAndMenus.updateState(state: any)
	latestState = state
	if not screenGui or typeof(state) ~= "table" or typeof(state.profile) ~= "table" then return end
	local p = state.profile
	if typeof(state.isAuthorizedDev) == "boolean" then
		isAuthDevLocal = state.isAuthorizedDev
		if devArsenalBtn then
			devArsenalBtn.Visible = isAuthDevLocal
		end
	end

	veritsLabel.Text = "V| " .. tostring(p.verits)
	tarotsLabel.Text = "𝕋 " .. tostring(p.tarots) .. " Tarots"
	auraLabel.Text = "Aura " .. tostring(p.aura)
	levelValueLabel.Text = tostring(p.level)

	local hp = tonumber(state.hp) or 100
	local maxHp = math.max(1, tonumber(state.maxHp) or 100)
	local en = tonumber(state.energy) or 100
	local maxEn = math.max(1, tonumber(state.maxEnergy) or 100)
	local xpNext = math.max(1, tonumber(state.xpForNext) or 80)
	localEnergy = en

	hpFill.Size = UDim2.fromScale(math.clamp(hp / maxHp, 0, 1), 1)
	hpText.Text = string.format("Health %d / %d", hp, maxHp)
	energyFill.Size = UDim2.fromScale(math.clamp(en / maxEn, 0, 1), 1)
	energyText.Text = string.format("Energy %d / %d", en, maxEn)
	xpFill.Size = UDim2.fromScale(math.clamp(p.xp / xpNext, 0, 1), 1)
	xpText.Text = string.format("XP %d / %d", p.xp, xpNext)

	local slot = tonumber(state.activeHotbarSlot) or 1
	local mKey = if slot == 2 and p.activeDevilFruitId then ("fruit:" .. p.activeDevilFruitId)
		elseif slot == 3 then ("weapon:" .. p.equippedWeapon)
		elseif slot == 4 and p.activePathwayId then ("pathway:" .. p.activePathwayId)
		else "melee:combat"
	local mas = p.masteryArchive[mKey] or 1
	masteryFill.Size = UDim2.fromScale(math.clamp((mas % 50) / 50, 0.08, 1), 1)
	masteryText.Text = "Mastery Lv " .. tostring(mas)

	-- Update 4-Slot Hotbar Labels & Active Gold Highlight
	local slot3Name = if p.equippedWeapon == TingenHarborGrapple.id and p.ownedGrapple
		then "Tingen Grapple"
		else WeaponsCatalog.getWeapon(p.equippedWeapon).name
	local activeFDef = if p.activeDevilFruitId then DevilFruitRegistry.get(p.activeDevilFruitId) else nil
	local fruitName = if DevArsenalConfig.isDeveloperFruit(p.activeDevilFruitId)
		then DevArsenalConfig.SHINMEI_FRUIT_DEF.name
		elseif activeFDef then activeFDef.name
		else "No Fruit"
	local pathName = if DevArsenalConfig.isDeveloperPathway(p.activePathwayId)
		then "Gray Fog Pillar"
		elseif p.activePathwayId and PathwayRegistry.get(p.activePathwayId)
		then (PathwayRegistry.get(p.activePathwayId) :: any).name
		else "Mortal"
	local labels = { "[1] Melee", "[2] " .. fruitName, "[3] " .. slot3Name, "[4] " .. pathName }
	for i = 1, 4 do
		local b = hotbarButtons[i]
		if b then
			b.Text = labels[i]
			b.BackgroundColor3 = if i == slot then Color3.fromRGB(58, 48, 22) else Color3.fromRGB(18, 20, 30)
			local st = b:FindFirstChildOfClass("UIStroke")
			if st then
				st.Color = if i == slot then Color3.fromRGB(214, 184, 72) else Color3.fromRGB(72, 78, 98)
				st.Thickness = if i == slot then 2.4 else 1.4
			end
		end
	end

	-- Contextual Fury / LogiaBar / Posture micro-bars (shown ONLY when relevant)
	local showFury = (activeFDef ~= nil and activeFDef.family == "Zoan")
	local showLogia = (activeFDef ~= nil and activeFDef.family == "Logia")
	local postureVal = tonumber(state.posture) or 0
	local postureMax = math.max(1, tonumber(state.postureMax) or CombatConfig.HOLD_BLOCK_POSTURE_MAX or 100)
	local showPosture = (state.blocking == true) or (postureVal > 0.5)

	local stripAny = showFury or showLogia or showPosture
	if statusStrip then
		statusStrip.Visible = stripAny
	end
	if furyBg then
		furyBg.Visible = showFury
		if showFury then
			local fv = tonumber(state.furyMeter) or tonumber(state.fury) or 0
			local fmax = math.max(1, tonumber(state.furyMax) or 100)
			furyFill.Size = UDim2.fromScale(math.clamp(fv / fmax, 0, 1), 1)
			furyText.Text = string.format("FURY %d/%d", math.floor(fv + 0.5), math.floor(fmax + 0.5))
		end
	end
	if logiaBg then
		logiaBg.Visible = showLogia
		if showLogia then
			local lv = tonumber(state.logiaCharges) or tonumber(state.logiaBar) or 0
			local lmax = math.max(1, tonumber(state.logiaMax) or tonumber(state.logiaBarMax) or 1)
			logiaFill.Size = UDim2.fromScale(math.clamp(lv / lmax, 0, 1), 1)
			logiaText.Text = string.format("LOGIA %d/%d", math.floor(lv + 0.5), math.floor(lmax + 0.5))
		end
	end
	if postureBg then
		postureBg.Visible = showPosture
		if showPosture then
			postureFill.Size = UDim2.fromScale(math.clamp(postureVal / postureMax, 0, 1), 1)
			postureText.Text = string.format("POSTURE %d/%d", math.floor(postureVal + 0.5), math.floor(postureMax + 0.5))
		end
	end

	-- Tri-Tag Sovereign Resonance (+3%/+5%/+8% Oklab) & Mutual-Ally Duo & Presence Suppression badges
	local badgeY = if stripAny then -21 else -4
	local triData = state.triTagResonance
	local triOn = (triData ~= nil and triData.tier ~= nil and triData.tier ~= "None" and triData.label ~= "")
	local dualOn = triOn or (state.dualTagResonance == true)
	local allyOn = (state.selfDuoResonance == true)
	resonanceBadge.Visible = dualOn
	if triOn and triData then
		resonanceBadge.Text = triData.label
		if triData.color then
			resonanceBadge.TextColor3 = clampMatteInk(triData.color)
			local rs = resonanceBadge:FindFirstChildOfClass("UIStroke")
			if rs then rs.Color = clampMatteInk(triData.color) end
		end
	elseif state.dualTagResonance == true then
		resonanceBadge.Text = "[DUAL-TAG RESONANCE +5%]"
	end
	selfDuoBadge.Visible = allyOn
	if allyOn then
		local totPct = math.floor(((tonumber(state.duoTotalBonus) or 0.06) * 100) + 0.5)
		local stacks = tonumber(state.duoRadiatedStacks) or 0
		if stacks > 0 then
			selfDuoBadge.Text = string.format("[ALLY DUO +%d%% (%dx)]", totPct, stacks)
		else
			selfDuoBadge.Text = string.format("[ALLY DUO +%d%%]", totPct)
		end
	end
	if dualOn and allyOn then
		resonanceBadge.Position = UDim2.new(0.5, -108, 0, badgeY)
		selfDuoBadge.Position = UDim2.new(0.5, 108, 0, badgeY)
	else
		resonanceBadge.Position = UDim2.new(0.5, 0, 0, badgeY)
		selfDuoBadge.Position = UDim2.new(0.5, 0, 0, badgeY)
	end

	if suppressionBadge then
		local sup = state.presenceSuppression
		local supOn = (sup ~= nil and sup.active == true)
		suppressionBadge.Visible = supOn
		if supOn and sup then
			local spdPct = math.floor(((tonumber(sup.speedPenalty) or 0) * 100) + 0.5)
			local posPct = math.floor(((tonumber(sup.postureRegenPenalty) or 0) * 100) + 0.5)
			suppressionBadge.Text = string.format("[SUPPRESSED · -%d%% SPD / -%d%% POSTURE REGEN]", spdPct, posPct)
			suppressionBadge.Position = UDim2.new(0.5, 0, 0, if (dualOn or allyOn) then (badgeY - 19) else badgeY)
		end
	end

	if typeof(state.bufferedCounterKey) == "string" and state.bufferedCounterKey ~= "" then
		setBufferedCounterState(state.bufferedCounterKey, tonumber(state.stunRemaining) or 1.75)
	end

	rebuildContextualSkills(slot, p)

	-- Haki Side-Pills
	local compact = isCompactLayout()
	busoPill.Text = if compact
		then (if state.busoActive then "[J] Buso: ON" else "[J] Buso: OFF")
		else (if state.busoActive then "[J] Aura/Buso: ON" else "[J] Aura/Buso: OFF")
	busoPill.BackgroundColor3 = if state.busoActive then Color3.fromRGB(118, 42, 186) else Color3.fromRGB(26, 28, 40)
	instinctPill.Text = string.format("[K] Instinct (%d/%d)", tonumber(state.instinctDodges) or 0, tonumber(state.maxInstinctDodges) or 4)
	instinctPill.BackgroundColor3 = if state.instinctActive then Color3.fromRGB(32, 132, 186) else Color3.fromRGB(26, 28, 40)

	-- Active Quest Tracker Card & Progress Bar
	if p.activeQuest then
		hasActiveQuest = true
		local qTitle = p.activeQuest.title or p.activeQuest.targetName or "Quest"
		local qProg = tonumber(p.activeQuest.progress) or 0
		local qReq = math.max(1, tonumber(p.activeQuest.required) or 1)
		questText.Text = string.format("%s (%d / %d)", qTitle, qProg, qReq)
		if questProgFill then
			questProgFill.Size = UDim2.fromScale(math.clamp(qProg / qReq, 0, 1), 1)
		end
	else
		hasActiveQuest = false
		if questProgFill then
			questProgFill.Size = UDim2.fromScale(0, 1)
		end
	end
	if potionReadyBadge then
		potionReadyBadge.Visible = (state.potionReady == true)
	end
	syncQuestCardVisibility()

	if not settingsLoadedFromServer then
		settingsLoadedFromServer = true
		local srvScale = tonumber(state.mobileUiScale) or tonumber(p.mobileUiScale)
		if srvScale then
			applyUiScale(srvScale)
		end
		if typeof(state.fastMode) == "boolean" then
			fastMode = state.fastMode
		elseif typeof(p.fastMode) == "boolean" then
			fastMode = p.fastMode
		end
		local srvTheme = if typeof(state.uiTheme) == "string" then state.uiTheme elseif typeof(p.uiTheme) == "string" then p.uiTheme else nil
		if srvTheme then
			uiTheme = ProfileSchema_v2.sanitizeUiTheme(srvTheme)
			TarosStyleSheet.applyTheme(uiTheme)
		end
		local rawSm = if state.controllerSkillMode ~= nil then state.controllerSkillMode else p.controllerSkillMode
		local rawAm = if state.controllerAssistMode ~= nil then state.controllerAssistMode else p.controllerAssistMode
		local rawHs = if state.hapticStrength ~= nil then state.hapticStrength else p.hapticStrength
		controllerSkillMode = GamepadComfortConfig.sanitizeSkillMode(rawSm)
		controllerAssistMode = GamepadComfortConfig.sanitizeAssistMode(rawAm)
		hapticStrength = GamepadComfortConfig.sanitizeHapticStrength(rawHs)
		if controllerSettingsCb then
			pcall(function()
				controllerSettingsCb(controllerSkillMode, controllerAssistMode, hapticStrength)
			end)
		end
	else
		local changed = false
		if state.controllerSkillMode ~= nil or p.controllerSkillMode ~= nil then
			local nextSm = GamepadComfortConfig.sanitizeSkillMode(if state.controllerSkillMode ~= nil then state.controllerSkillMode else p.controllerSkillMode)
			if nextSm ~= controllerSkillMode then
				controllerSkillMode = nextSm
				changed = true
			end
		end
		if state.controllerAssistMode ~= nil or p.controllerAssistMode ~= nil then
			local nextAm = GamepadComfortConfig.sanitizeAssistMode(if state.controllerAssistMode ~= nil then state.controllerAssistMode else p.controllerAssistMode)
			if nextAm ~= controllerAssistMode then
				controllerAssistMode = nextAm
				changed = true
			end
		end
		if state.hapticStrength ~= nil or p.hapticStrength ~= nil then
			local nextHs = GamepadComfortConfig.sanitizeHapticStrength(if state.hapticStrength ~= nil then state.hapticStrength else p.hapticStrength)
			if math.abs(nextHs - hapticStrength) > 0.005 then
				hapticStrength = nextHs
				changed = true
			end
		end
		if changed and controllerSettingsCb then
			pcall(function()
				controllerSettingsCb(controllerSkillMode, controllerAssistMode, hapticStrength)
			end)
		end
	end

	local isZoan = (activeFDef ~= nil and activeFDef.family == "Zoan")
	local srvForm = if typeof(state.zoanForm) == "string"
		then state.zoanForm
		elseif state.zoanTransformed == true then "Hybrid"
		else "Base"
	if isZoan then
		zoanFormName = srvForm
		zoanFormOn = (srvForm ~= "Base")
	end
	if mobileZoanBtn then
		mobileZoanBtn.Visible = isZoan
		if isZoan then
			if srvForm == "FullBeast" then
				mobileZoanBtn.Text = "ZOAN\nBEAST"
				mobileZoanBtn.BackgroundColor3 = Color3.fromRGB(204, 56, 36)
			elseif srvForm == "Hybrid" then
				mobileZoanBtn.Text = "ZOAN\nHYBRID"
				mobileZoanBtn.BackgroundColor3 = Color3.fromRGB(214, 138, 42)
			else
				mobileZoanBtn.Text = "ZOAN\nBASE"
				mobileZoanBtn.BackgroundColor3 = Color3.fromRGB(142, 74, 38)
			end
		end
	end
	if desktopZoanBtn then
		desktopZoanBtn.Visible = (not compact) and isZoan
		if isZoan then
			if srvForm == "FullBeast" then
				desktopZoanBtn.Text = "[Y] ZOAN: BEAST"
				desktopZoanBtn.BackgroundColor3 = Color3.fromRGB(204, 56, 36)
			elseif srvForm == "Hybrid" then
				desktopZoanBtn.Text = "[Y] ZOAN: HYBRID"
				desktopZoanBtn.BackgroundColor3 = Color3.fromRGB(214, 138, 42)
			else
				desktopZoanBtn.Text = "[Y] ZOAN: BASE"
				desktopZoanBtn.BackgroundColor3 = Color3.fromRGB(142, 74, 38)
			end
		end
	end

	-- Live refresh open modal (preserves CanvasPosition & skips while TextBox is focused)
	if modalBackdrop.Visible and activeModalName and not isModalTextBoxFocused() then
		captureActiveModalScroll()
		if activeModalName == "Stats" then renderStatsModal()
		elseif activeModalName == "Items" then renderItemsModal()
		elseif activeModalName == "Pathways" then renderPathwayModal()
		elseif activeModalName == "Titles" then renderTitlesModal()
		elseif activeModalName == "JourneyMap" then renderJourneyMapModal()
		elseif activeModalName == "Allies" then renderAlliesModal()
		elseif activeModalName == "TradingTable" then renderTradingTableModal()
		elseif activeModalName == "QuestGiver"
			or activeModalName == "PathwaySanctum"
			or activeModalName == "OrderMentor"
			or activeModalName == "ApothecaryCauldron"
			or activeModalName == "DevArsenal"
			or activeModalName == "PathwayAwakener"
			or activeModalName == "BlackMarket"
			or activeModalName == "PhenomenonVault"
			or activeModalName == "FruitTrader"
			or activeModalName == "FruitGacha"
			or activeModalName == "BoatDealer"
			or activeModalName == "SwordSeller"
			or activeModalName == "Sea2FerrymanGate"
			or activeModalName == "Sea2PreviewChamber"
			or activeModalName == "CombatStyleTrainer"
			or activeModalName == "BlacksmithForge"
			or activeModalName == "RaceAndArtifacts"
		then
			renderStationModal(activeModalName, activeModalMeta)
		end
		lastRenderedModalName = activeModalName
	end
end

function HudAndMenus.updateClock(snap: any)
	latestClock = snap
	if not clockBanner or typeof(snap) ~= "table" then return end
	local mins = math.floor((tonumber(snap.secondsRemainingInDay) or 0) / 60)
	clockBanner.Text = string.format("Day %d/20 (%s · %dm left) | %s", snap.daySlot or 0, if snap.isNight then "Night" else "Day", mins, snap.activePhenomenonName or "Calm Seas")
end

function HudAndMenus.updateBoss(payload: any)
	if not bossFrame then return end
	if typeof(payload) ~= "table" or not payload.active then
		bossFrame.Visible = false
		return
	end
	bossFrame.Visible = true
	local hp = tonumber(payload.hp) or 0
	local maxHp = math.max(1, tonumber(payload.maxHp) or 1)
	local archTag = if typeof(payload.archetype) == "string" and payload.archetype ~= "" then (" " .. payload.archetype) else ""
	bossTitle.Text = string.format("%s%s · PHASE %d%s", tostring(payload.name or "BOSS"), archTag, tonumber(payload.phase) or 1, if payload.staggered then " [STAGGERED!]" else "")
	bossHpFill.Size = UDim2.fromScale(math.clamp(hp / maxHp, 0, 1), 1)
	bossHpText.Text = string.format("%d / %d", hp, maxHp)
end

local toastToken = 0
function HudAndMenus.showToast(text: string, color: Color3?)
	if not toastLabel then return end
	toastToken += 1
	local myToken = toastToken
	toastLabel.Text = text
	toastLabel.TextColor3 = if color then clampMatteInk(color) else Color3.fromRGB(214, 186, 92)
	toastLabel.Visible = true
	task.delay(3.5, function()
		if toastToken == myToken and toastLabel then toastLabel.Visible = false end
	end)
end

local function makeBar(parent: Instance, pos: UDim2, size: UDim2, col: Color3, txt: string): (Frame, TextLabel)
	local bg = Instance.new("Frame")
	bg.Position = pos
	bg.Size = size
	bg.BackgroundColor3 = Color3.fromRGB(14, 16, 22)
	bg.BorderSizePixel = 0
	bg.Parent = parent
	styleCorner(bg, 5)
	styleStroke(bg, Color3.fromRGB(10, 10, 14), 1.8)

	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = clampMatteInk(col)
	fill.BorderSizePixel = 0
	fill.Parent = bg
	styleCorner(fill, 4)

	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.GothamBlack
	t.TextSize = 11
	t.TextTruncate = Enum.TextTruncate.AtEnd
	t.TextColor3 = Color3.fromRGB(214, 214, 216)
	t.TextStrokeTransparency = 1
	t.Text = txt
	t.Parent = bg
	return fill, t
end

local function extractIncomingInvite(payload: any): { userId: number, name: string }?
	if typeof(payload) ~= "table" then return nil end
	local raw: any = payload.incomingInvite or payload.pendingInvite
	if not raw and typeof(payload.incomingInvites) == "table" and #payload.incomingInvites > 0 then
		raw = payload.incomingInvites[1]
	end
	if not raw and typeof(payload.pendingInvites) == "table" and #payload.pendingInvites > 0 then
		raw = payload.pendingInvites[1]
	end
	if typeof(raw) ~= "table" then return nil end
	local uid = tonumber(raw.fromUserId) or tonumber(raw.userId)
	if not uid then return nil end
	return {
		userId = uid,
		name = tostring(raw.fromName or raw.name or "Player"),
	}
end

local function spawnMobileGeppoRing(pos: Vector3)
	local ring = Instance.new("Part")
	ring.Shape = Enum.PartType.Cylinder
	ring.Size = Vector3.new(0.18, 3.2, 3.2)
	ring.Color = Color3.fromRGB(224, 244, 255)
	ring.Material = Enum.Material.Neon
	ring.Transparency = 0.25
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CanTouch = false
	ring.CastShadow = false
	ring.CFrame = CFrame.new(pos - Vector3.new(0, 2.8, 0)) * CFrame.Angles(0, 0, math.rad(90))
	ring.Parent = Workspace
	local tw = TweenService:Create(ring, TweenInfo.new(0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.08, 8.5, 8.5),
		Transparency = 1,
	})
	tw.Completed:Connect(function()
		if ring.Parent then ring:Destroy() end
	end)
	tw:Play()
end

function HudAndMenus.init()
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
		if screenGui then
			screenGui.Enabled = (player:GetAttribute("BootScreenActive") ~= true)
		end
	end)
	CooldownHUDController.init(screenGui)

	uiScaleObj = Instance.new("UIScale")
	uiScaleObj.Name = "TarosHudScale"
	uiScaleObj.Scale = 1.0
	uiScaleObj.Parent = screenGui
	local initialAttrScale = tonumber(player:GetAttribute("UiScale"))
	applyUiScale(initialAttrScale or mobileScale)
	player:GetAttributeChangedSignal("UiScale"):Connect(function()
		local attr = tonumber(player:GetAttribute("UiScale"))
		if attr then
			local clamped = math.clamp(attr, 0.75, 1.25)
			mobileScale = clamped
			if uiScaleObj then
				uiScaleObj.Scale = clamped
			end
		end
	end)

	isNavalHelmSeated = player:GetAttribute("NavalHelmSeated") == true
	player:GetAttributeChangedSignal("NavalHelmSeated"):Connect(function()
		isNavalHelmSeated = player:GetAttribute("NavalHelmSeated") == true
		syncQuestCardVisibility()
	end)

	QuestAndApothecaryUI.init()
	QuestAndApothecaryUI.bindCallbacks(
		function(questId: string, title: string, durationSec: number)
			repeatToken += 1
			local myTok = repeatToken
			lastRepeatQuestId = questId
			repeatWindowActive = true
			if questRepeatBtn then
				questRepeatBtn.Text = string.format("[REPEAT] %s", title)
			end
			syncQuestCardVisibility()
			task.delay(math.max(1, durationSec), function()
				if repeatToken == myTok then
					repeatWindowActive = false
					syncQuestCardVisibility()
				end
			end)
		end,
		function(targetPos: Vector3?, label: string?)
			compassTargetPos = targetPos
			compassTargetLabel = label
		end,
		function(text: string, color: Color3)
			HudAndMenus.showToast(text, color)
		end
	)

	-- Reset mobile Geppo air-jump counter on land
	local function hookGeppoCharacter(char: Model)
		local hum = char:FindFirstChildOfClass("Humanoid") or char:WaitForChild("Humanoid", 5) :: Humanoid?
		if not hum then return end
		hum.StateChanged:Connect(function(_old, newState)
			if newState == Enum.HumanoidStateType.Landed
				or newState == Enum.HumanoidStateType.Running
				or newState == Enum.HumanoidStateType.RunningNoPhysics
				or newState == Enum.HumanoidStateType.Swimming
			then
				mobileAirJumpsUsed = 0
			end
		end)
	end
	if player.Character then task.spawn(hookGeppoCharacter, player.Character) end
	player.CharacterAdded:Connect(hookGeppoCharacter)

	-- Top Island Compass & 20-Day Clock (boxed matte ink, zero-glow typography)
	islandBanner = Instance.new("TextLabel")
	islandBanner.Name = "IslandBanner"
	islandBanner.AnchorPoint = Vector2.new(0.5, 0)
	islandBanner.Size = UDim2.fromOffset(332, 22)
	islandBanner.Position = UDim2.new(0.5, 0, 0, 2)
	islandBanner.BackgroundColor3 = Color3.fromRGB(14, 16, 24)
	islandBanner.BackgroundTransparency = 0.16
	islandBanner.Font = Enum.Font.GothamBlack
	islandBanner.TextSize = 12
	islandBanner.TextTruncate = Enum.TextTruncate.AtEnd
	islandBanner.TextStrokeTransparency = 1
	islandBanner.TextColor3 = Color3.fromRGB(214, 174, 48)
	islandBanner.Text = "#1 Tethered Docks of Tingen"
	islandBanner.Parent = screenGui
	styleCorner(islandBanner, 6)
	styleStroke(islandBanner, Color3.fromRGB(56, 62, 82), 1.0)

	clockBanner = Instance.new("TextLabel")
	clockBanner.Name = "ClockBanner"
	clockBanner.AnchorPoint = Vector2.new(0.5, 0)
	clockBanner.Size = UDim2.fromOffset(332, 16)
	clockBanner.Position = UDim2.new(0.5, 0, 0, 25)
	clockBanner.BackgroundColor3 = Color3.fromRGB(14, 16, 24)
	clockBanner.BackgroundTransparency = 0.36
	clockBanner.Font = Enum.Font.GothamBold
	clockBanner.TextSize = 10
	clockBanner.TextTruncate = Enum.TextTruncate.AtEnd
	clockBanner.TextColor3 = Color3.fromRGB(198, 208, 216)
	clockBanner.TextStrokeTransparency = 1
	clockBanner.Text = "Day 0/20 (Daylight) | First Sea"
	clockBanner.Parent = screenGui
	styleCorner(clockBanner, 4)

	-- Boss Bar (responsive)
	bossFrame = Instance.new("Frame")
	bossFrame.Name = "BossFrame"
	bossFrame.AnchorPoint = Vector2.new(0.5, 0)
	bossFrame.Size = UDim2.fromScale(0.56, 0.08)
	bossFrame.Position = UDim2.new(0.5, 0, 0, 44)
	bossFrame.BackgroundColor3 = Color3.fromRGB(16, 16, 24)
	bossFrame.Visible = false
	bossFrame.Parent = screenGui
	styleCorner(bossFrame, 8)
	styleStroke(bossFrame, Color3.fromRGB(214, 162, 52), 1.5)
	bossSizeLimit = Instance.new("UISizeConstraint")
	bossSizeLimit.MinSize = Vector2.new(240, 38)
	bossSizeLimit.MaxSize = Vector2.new(440, 46)
	bossSizeLimit.Parent = bossFrame

	bossTitle = Instance.new("TextLabel")
	bossTitle.Size = UDim2.new(1, -12, 0, 16)
	bossTitle.Position = UDim2.fromOffset(6, 2)
	bossTitle.BackgroundTransparency = 1
	bossTitle.Font = Enum.Font.GothamBlack
	bossTitle.TextSize = 11
	bossTitle.TextTruncate = Enum.TextTruncate.AtEnd
	bossTitle.TextStrokeTransparency = 1
	bossTitle.TextColor3 = Color3.fromRGB(214, 192, 98)
	bossTitle.Text = "BOSS"
	bossTitle.Parent = bossFrame
	bossHpFill, bossHpText = makeBar(bossFrame, UDim2.fromOffset(8, 19), UDim2.new(1, -16, 0, 15), Color3.fromRGB(208, 48, 58), "100 / 100")

	toastLabel = Instance.new("TextLabel")
	toastLabel.AnchorPoint = Vector2.new(0.5, 0)
	toastLabel.Size = UDim2.fromScale(0.68, 0.05)
	toastLabel.Position = UDim2.new(0.5, 0, 0, 94)
	toastLabel.BackgroundColor3 = Color3.fromRGB(14, 15, 22)
	toastLabel.BackgroundTransparency = 0.16
	toastLabel.Font = Enum.Font.GothamBold
	toastLabel.TextSize = 12
	toastLabel.TextStrokeTransparency = 1
	toastLabel.TextWrapped = true
	toastLabel.Visible = false
	toastLabel.Parent = screenGui
	styleCorner(toastLabel, 6)
	styleStroke(toastLabel, Color3.fromRGB(64, 72, 96), 1.2)
	local toastSizeLimit = Instance.new("UISizeConstraint")
	toastSizeLimit.MinSize = Vector2.new(240, 26)
	toastSizeLimit.MaxSize = Vector2.new(500, 34)
	toastSizeLimit.Parent = toastLabel

	-- Non-blocking incoming Trade Invite Banner (ACCEPT / DECLINE >= 44px)
	local activeBannerInviteUserId: number? = nil
	tradeInviteBanner = Instance.new("Frame")
	tradeInviteBanner.Name = "TradeInviteBanner"
	tradeInviteBanner.AnchorPoint = Vector2.new(0.5, 0)
	tradeInviteBanner.Position = UDim2.new(0.5, 0, 0, 94)
	tradeInviteBanner.Size = UDim2.fromOffset(330, 52)
	tradeInviteBanner.BackgroundColor3 = Color3.fromRGB(16, 28, 40)
	tradeInviteBanner.Visible = false
	tradeInviteBanner.ZIndex = 12
	tradeInviteBanner.Parent = screenGui
	styleCorner(tradeInviteBanner, 7)
	styleStroke(tradeInviteBanner, Color3.fromRGB(82, 206, 216), 1.6)

	tradeInviteLabel = Instance.new("TextLabel")
	tradeInviteLabel.Position = UDim2.fromOffset(10, 0)
	tradeInviteLabel.Size = UDim2.new(1, -172, 1, 0)
	tradeInviteLabel.BackgroundTransparency = 1
	tradeInviteLabel.TextXAlignment = Enum.TextXAlignment.Left
	tradeInviteLabel.Font = Enum.Font.GothamBold
	tradeInviteLabel.TextSize = 11
	tradeInviteLabel.TextStrokeTransparency = 1
	tradeInviteLabel.TextTruncate = Enum.TextTruncate.AtEnd
	tradeInviteLabel.TextColor3 = Color3.fromRGB(214, 214, 216)
	tradeInviteLabel.Text = "Trade Invite"
	tradeInviteLabel.ZIndex = 13
	tradeInviteLabel.Parent = tradeInviteBanner

	local bannerAcc = Instance.new("TextButton")
	bannerAcc.Position = UDim2.new(1, -160, 0.5, -22)
	bannerAcc.Size = UDim2.fromOffset(76, 44)
	bannerAcc.BackgroundColor3 = Color3.fromRGB(48, 178, 98)
	bannerAcc.Font = Enum.Font.GothamBlack
	bannerAcc.TextSize = 11
	bannerAcc.TextStrokeTransparency = 1
	bannerAcc.TextColor3 = Color3.fromRGB(214, 214, 216)
	bannerAcc.Text = "ACCEPT"
	bannerAcc.ZIndex = 13
	bannerAcc.Parent = tradeInviteBanner
	styleCorner(bannerAcc, 5)
	styleStroke(bannerAcc, Color3.fromRGB(24, 30, 40), 1.0)
	bannerAcc.MouseButton1Click:Connect(function()
		tradeInviteBanner.Visible = false
		if activeBannerInviteUserId then
			myTradeOffer = {}
			Remotes.getEvent("TradeAction"):FireServer({ action = "AcceptInvite", partnerUserId = activeBannerInviteUserId })
		end
	end)

	local bannerDec = Instance.new("TextButton")
	bannerDec.Position = UDim2.new(1, -80, 0.5, -22)
	bannerDec.Size = UDim2.fromOffset(76, 44)
	bannerDec.BackgroundColor3 = Color3.fromRGB(168, 52, 62)
	bannerDec.Font = Enum.Font.GothamBlack
	bannerDec.TextSize = 11
	bannerDec.TextStrokeTransparency = 1
	bannerDec.TextColor3 = Color3.fromRGB(214, 214, 216)
	bannerDec.Text = "DECLINE"
	bannerDec.ZIndex = 13
	bannerDec.Parent = tradeInviteBanner
	styleCorner(bannerDec, 5)
	styleStroke(bannerDec, Color3.fromRGB(24, 30, 40), 1.0)
	bannerDec.MouseButton1Click:Connect(function()
		tradeInviteBanner.Visible = false
		local uid = activeBannerInviteUserId
		activeBannerInviteUserId = nil
		latestTradeSync = { active = false }
		if uid then
			Remotes.getEvent("TradeAction"):FireServer({ action = "DeclineInvite", partnerUserId = uid })
		end
	end)

	-- Center Green Crosshair (22px matte-green reticle)
	crosshairFrame = Instance.new("Frame")
	crosshairFrame.AnchorPoint = Vector2.new(0.5, 0.5)
	crosshairFrame.Position = UDim2.fromScale(0.5, 0.5)
	crosshairFrame.Size = UDim2.fromOffset(22, 22)
	crosshairFrame.BackgroundTransparency = 1
	crosshairFrame.Visible = false
	crosshairFrame.Parent = screenGui
	styleCorner(crosshairFrame, 11)
	styleStroke(crosshairFrame, Color3.fromRGB(68, 214, 118), 2.5)

	-- Left-Edge Currencies (Verits V|, Tarots, Aura), Menu Toggle & Compact Quest Chip (zero thumbstick overlap!)
	leftCol = Instance.new("Frame")
	leftCol.Name = "LeftCol"
	leftCol.Position = UDim2.fromOffset(4, 2)
	leftCol.Size = UDim2.fromOffset(170, 96)
	leftCol.BackgroundTransparency = 1
	leftCol.Parent = screenGui

	currencyCard = Instance.new("Frame")
	currencyCard.Name = "CurrencyCard"
	currencyCard.Size = UDim2.fromOffset(108, 44)
	currencyCard.BackgroundColor3 = Color3.fromRGB(16, 18, 28)
	currencyCard.BackgroundTransparency = 0.16
	currencyCard.Parent = leftCol
	styleCorner(currencyCard, 6)
	styleStroke(currencyCard, Color3.fromRGB(64, 72, 96), 1.2)

	veritsLabel = Instance.new("TextLabel")
	veritsLabel.Position = UDim2.fromOffset(6, 2)
	veritsLabel.Size = UDim2.new(1, -12, 0, 14)
	veritsLabel.BackgroundTransparency = 1
	veritsLabel.TextXAlignment = Enum.TextXAlignment.Left
	veritsLabel.TextTruncate = Enum.TextTruncate.AtEnd
	veritsLabel.Font = Enum.Font.GothamBold
	veritsLabel.TextSize = 11
	veritsLabel.TextColor3 = Color3.fromRGB(82, 212, 112)
	veritsLabel.TextStrokeTransparency = 1
	veritsLabel.Text = "V| 250"
	veritsLabel.Parent = currencyCard

	tarotsLabel = Instance.new("TextLabel")
	tarotsLabel.Position = UDim2.fromOffset(6, 15)
	tarotsLabel.Size = UDim2.new(1, -12, 0, 14)
	tarotsLabel.BackgroundTransparency = 1
	tarotsLabel.TextXAlignment = Enum.TextXAlignment.Left
	tarotsLabel.TextTruncate = Enum.TextTruncate.AtEnd
	tarotsLabel.Font = Enum.Font.GothamBold
	tarotsLabel.TextSize = 10
	tarotsLabel.TextColor3 = Color3.fromRGB(192, 146, 216)
	tarotsLabel.TextStrokeTransparency = 1
	tarotsLabel.Text = "𝕋 0 Tarots"
	tarotsLabel.Parent = currencyCard

	auraLabel = Instance.new("TextLabel")
	auraLabel.Position = UDim2.fromOffset(6, 29)
	auraLabel.Size = UDim2.new(1, -12, 0, 13)
	auraLabel.BackgroundTransparency = 1
	auraLabel.TextXAlignment = Enum.TextXAlignment.Left
	auraLabel.TextTruncate = Enum.TextTruncate.AtEnd
	auraLabel.Font = Enum.Font.GothamMedium
	auraLabel.TextSize = 10
	auraLabel.TextColor3 = Color3.fromRGB(214, 186, 98)
	auraLabel.TextStrokeTransparency = 1
	auraLabel.Text = "Aura 0"
	auraLabel.Parent = currencyCard

	menuToggleBtn = Instance.new("TextButton")
	menuToggleBtn.Name = "MenuToggleBtn"
	menuToggleBtn.Position = UDim2.fromOffset(112, 0)
	menuToggleBtn.Size = UDim2.fromOffset(58, 44)
	menuToggleBtn.BackgroundColor3 = Color3.fromRGB(214, 172, 48)
	menuToggleBtn.Font = Enum.Font.GothamBold
	menuToggleBtn.TextSize = 12
	menuToggleBtn.TextColor3 = Color3.fromRGB(16, 16, 22)
	menuToggleBtn.TextStrokeTransparency = 1
	menuToggleBtn.Text = "Menu"
	menuToggleBtn.Parent = leftCol
	styleCorner(menuToggleBtn, 5)
	styleStroke(menuToggleBtn, Color3.fromRGB(16, 16, 20), 1.5)

	-- Collapsible Menu Drawer (top-center 6x2 tray on Compact, 2x6 sidebar on Desktop; zero thumbstick overlap!)
	menuDrawer = Instance.new("Frame")
	menuDrawer.Name = "MenuDrawer"
	menuDrawer.AnchorPoint = Vector2.new(0.5, 0)
	menuDrawer.Position = UDim2.new(0.5, 0, 0, 2)
	menuDrawer.Size = UDim2.fromOffset(518, 96)
	menuDrawer.BackgroundColor3 = Color3.fromRGB(16, 18, 28)
	menuDrawer.BackgroundTransparency = 0.06
	menuDrawer.Visible = false
	menuDrawer.ZIndex = 15
	menuDrawer.Parent = screenGui
	styleCorner(menuDrawer, 8)
	styleStroke(menuDrawer, Color3.fromRGB(208, 174, 62), 1.5)

	drawerPadding = Instance.new("UIPadding")
	drawerPadding.PaddingLeft = UDim.new(0, 4)
	drawerPadding.PaddingRight = UDim.new(0, 4)
	drawerPadding.PaddingTop = UDim.new(0, 2)
	drawerPadding.PaddingBottom = UDim.new(0, 2)
	drawerPadding.Parent = menuDrawer

	drawerGrid = Instance.new("UIGridLayout")
	drawerGrid.CellSize = UDim2.fromOffset(82, 44)
	drawerGrid.CellPadding = UDim2.fromOffset(3, 2)
	drawerGrid.FillDirection = Enum.FillDirection.Horizontal
	drawerGrid.FillDirectionMaxCells = 6
	drawerGrid.SortOrder = Enum.SortOrder.LayoutOrder
	drawerGrid.Parent = menuDrawer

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
		local b = Instance.new("TextButton")
		b.Name = "DrawerItem_" .. item.key
		b.LayoutOrder = idx
		b.BackgroundColor3 = Color3.fromRGB(32, 36, 52)
		b.Font = Enum.Font.GothamBlack
		b.TextSize = 11
		b.TextWrapped = true
		b.TextStrokeTransparency = 1
		b.TextColor3 = Color3.fromRGB(214, 214, 216)
		b.Text = item.label
		b.ZIndex = 16
		b.Parent = menuDrawer
		styleCorner(b, 5)
		styleStroke(b, Color3.fromRGB(214, 174, 52), 1.3)
		b.MouseButton1Click:Connect(function()
			if isCompactLayout() then
				menuDrawerOpen = false
				menuDrawer.Visible = false
				syncQuestCardVisibility()
			end
			HudAndMenus.openModal(item.key)
		end)
	end

	local closeDrawerBtn = Instance.new("TextButton")
	closeDrawerBtn.Name = "DrawerCloseBtn"
	closeDrawerBtn.LayoutOrder = 12
	closeDrawerBtn.BackgroundColor3 = Color3.fromRGB(132, 42, 48)
	closeDrawerBtn.Font = Enum.Font.GothamBlack
	closeDrawerBtn.TextSize = 11
	closeDrawerBtn.TextWrapped = true
	closeDrawerBtn.TextStrokeTransparency = 1
	closeDrawerBtn.TextColor3 = Color3.fromRGB(214, 214, 216)
	closeDrawerBtn.Text = "CLOSE [X]"
	closeDrawerBtn.ZIndex = 16
	closeDrawerBtn.Parent = menuDrawer
	styleCorner(closeDrawerBtn, 5)
	styleStroke(closeDrawerBtn, Color3.fromRGB(196, 86, 94), 1.3)
	closeDrawerBtn.MouseButton1Click:Connect(function()
		menuDrawerOpen = false
		menuDrawer.Visible = false
		syncQuestCardVisibility()
	end)

	menuToggleBtn.MouseButton1Click:Connect(function()
		menuDrawerOpen = not menuDrawerOpen
		menuDrawer.Visible = menuDrawerOpen
		syncQuestCardVisibility()
	end)

	-- Hidden RBAC-only Developer Arsenal trigger (zero '/' chat commands; shown strictly when server confirms LeadDev/Owner)
	devArsenalBtn = Instance.new("TextButton")
	devArsenalBtn.Name = "DevArsenalBtn"
	devArsenalBtn.Position = UDim2.fromOffset(0, 48)
	devArsenalBtn.Size = UDim2.fromOffset(46, 44)
	devArsenalBtn.BackgroundColor3 = Color3.fromRGB(68, 42, 86)
	devArsenalBtn.Font = Enum.Font.GothamBlack
	devArsenalBtn.TextSize = 10
	devArsenalBtn.TextStrokeTransparency = 1
	devArsenalBtn.TextColor3 = Color3.fromRGB(214, 198, 146)
	devArsenalBtn.Text = "[DEV]"
	devArsenalBtn.Visible = isAuthDevLocal
	devArsenalBtn.Parent = leftCol
	styleCorner(devArsenalBtn, 5)
	styleStroke(devArsenalBtn, Color3.fromRGB(217, 206, 174), 1.3)
	devArsenalBtn.MouseButton1Click:Connect(function()
		if isAuthDevLocal then
			HudAndMenus.openModal("DevArsenal")
		end
	end)

	-- Compact Active Quest Chip (anchored in upper-left below currency/menu, clear of thumbstick!)
	questCard = Instance.new("Frame")
	questCard.Name = "QuestCard"
	questCard.Position = UDim2.fromOffset(0, 48)
	questCard.Size = UDim2.fromOffset(170, 48)
	questCard.BackgroundColor3 = Color3.fromRGB(16, 20, 30)
	questCard.BackgroundTransparency = 0.14
	questCard.Visible = false
	questCard.Parent = leftCol
	styleCorner(questCard, 6)
	styleStroke(questCard, Color3.fromRGB(214, 174, 48), 1.4)

	questText = Instance.new("TextLabel")
	questText.Position = UDim2.fromOffset(6, 3)
	questText.Size = UDim2.new(1, -54, 1, -12)
	questText.BackgroundTransparency = 1
	questText.TextWrapped = true
	questText.TextTruncate = Enum.TextTruncate.AtEnd
	questText.TextXAlignment = Enum.TextXAlignment.Left
	questText.Font = Enum.Font.GothamBold
	questText.TextSize = 10
	questText.TextStrokeTransparency = 1
	questText.TextColor3 = Color3.fromRGB(214, 198, 136)
	questText.Text = ""
	questText.Parent = questCard

	local questProgBg = Instance.new("Frame")
	questProgBg.Position = UDim2.new(0, 6, 1, -7)
	questProgBg.Size = UDim2.new(1, -54, 0, 4)
	questProgBg.BackgroundColor3 = Color3.fromRGB(28, 34, 48)
	questProgBg.BorderSizePixel = 0
	questProgBg.Parent = questCard
	styleCorner(questProgBg, 2)

	questProgFill = Instance.new("Frame")
	questProgFill.Size = UDim2.fromScale(0, 1)
	questProgFill.BackgroundColor3 = Color3.fromRGB(214, 184, 72)
	questProgFill.BorderSizePixel = 0
	questProgFill.Parent = questProgBg
	styleCorner(questProgFill, 2)

	local ab = Instance.new("TextButton")
	ab.Name = "QuestAbandonBtn"
	ab.Position = UDim2.new(1, -46, 0.5, -22)
	ab.Size = UDim2.fromOffset(44, 44)
	ab.BackgroundColor3 = Color3.fromRGB(168, 46, 54)
	ab.Font = Enum.Font.GothamBlack
	ab.TextSize = 12
	ab.TextStrokeTransparency = 1
	ab.TextColor3 = Color3.fromRGB(214, 214, 216)
	ab.Text = "X"
	ab.Parent = questCard
	styleCorner(ab, 5)
	styleStroke(ab, Color3.fromRGB(204, 86, 94), 1.0)
	ab.MouseButton1Click:Connect(function()
		Remotes.getEvent("QuestAction"):FireServer({ action = "Abandon" })
	end)

	questRepeatBtn = Instance.new("TextButton")
	questRepeatBtn.Name = "QuestRepeatBtn"
	questRepeatBtn.Position = UDim2.fromOffset(0, 48)
	questRepeatBtn.Size = UDim2.fromOffset(170, 44)
	questRepeatBtn.BackgroundColor3 = Color3.fromRGB(48, 92, 66)
	questRepeatBtn.Font = Enum.Font.GothamBlack
	questRepeatBtn.TextSize = 11
	questRepeatBtn.TextWrapped = true
	questRepeatBtn.TextStrokeTransparency = 1
	questRepeatBtn.TextColor3 = Color3.fromRGB(214, 216, 214)
	questRepeatBtn.Text = "[REPEAT QUEST]"
	questRepeatBtn.Visible = false
	questRepeatBtn.Parent = leftCol
	styleCorner(questRepeatBtn, 6)
	styleStroke(questRepeatBtn, Color3.fromRGB(112, 212, 152), 1.4)
	questRepeatBtn.MouseButton1Click:Connect(function()
		local qid = lastRepeatQuestId
		repeatWindowActive = false
		syncQuestCardVisibility()
		Remotes.getEvent("QuestAction"):FireServer({ action = "Repeat", questId = qid })
	end)

	-- Bottom-Center 4-Slot Hotbar + Stacked HP / Energy / XP / Mastery Bars (Responsive, zero overlap with thumbstick & mobileCluster)
	bottomCenter = Instance.new("Frame")
	bottomCenter.Name = "BottomCenter"
	bottomCenter.AnchorPoint = Vector2.new(0.5, 1)
	bottomCenter.Position = UDim2.new(0.44, 0, 1, -4)
	bottomCenter.Size = UDim2.new(0.34, 0, 0, 82)
	bottomCenter.BackgroundTransparency = 1
	bottomCenter.Parent = screenGui
	bcLimit = Instance.new("UISizeConstraint")
	bcLimit.MinSize = Vector2.new(196, 82)
	bcLimit.MaxSize = Vector2.new(290, 86)
	bcLimit.Parent = bottomCenter

	-- Compact contextual status micro-bars (Fury / LogiaBar / Posture — 16px tall, TextSize 10)
	statusStrip = Instance.new("Frame")
	statusStrip.Name = "StatusStrip"
	statusStrip.AnchorPoint = Vector2.new(0.5, 0)
	statusStrip.Position = UDim2.new(0.5, 0, 0, -18)
	statusStrip.Size = UDim2.new(1, 0, 0, 16)
	statusStrip.BackgroundTransparency = 1
	statusStrip.Visible = false
	statusStrip.Parent = bottomCenter

	local stripLayout = Instance.new("UIListLayout")
	stripLayout.FillDirection = Enum.FillDirection.Horizontal
	stripLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	stripLayout.Padding = UDim.new(0, 6)
	stripLayout.Parent = statusStrip

	local function makeMicroBar(col: Color3, txt: string): (Frame, Frame, TextLabel)
		local bg = Instance.new("Frame")
		bg.Size = UDim2.new(0.32, 0, 1, 0)
		bg.BackgroundColor3 = Color3.fromRGB(14, 16, 24)
		bg.BorderSizePixel = 0
		bg.Visible = false
		bg.Parent = statusStrip
		styleCorner(bg, 4)
		styleStroke(bg, Color3.fromRGB(54, 60, 78), 1.0)

		local fill = Instance.new("Frame")
		fill.Size = UDim2.fromScale(0, 1)
		fill.BackgroundColor3 = clampMatteInk(col)
		fill.BorderSizePixel = 0
		fill.Parent = bg
		styleCorner(fill, 3)

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.fromScale(1, 1)
		lbl.BackgroundTransparency = 1
		lbl.Font = Enum.Font.GothamBlack
		lbl.TextSize = 10
		lbl.TextTruncate = Enum.TextTruncate.AtEnd
		lbl.TextStrokeTransparency = 1
		lbl.TextColor3 = Color3.fromRGB(214, 214, 216)
		lbl.Text = txt
		lbl.Parent = bg
		return bg, fill, lbl
	end

	furyBg, furyFill, furyText = makeMicroBar(Color3.fromRGB(214, 128, 36), "FURY 0/100")
	logiaBg, logiaFill, logiaText = makeMicroBar(Color3.fromRGB(56, 196, 216), "LOGIA 0/0")
	postureBg, postureFill, postureText = makeMicroBar(Color3.fromRGB(208, 72, 72), "POSTURE 0/100")

	-- Distinct Dual-Tag (+5%) & Self-Only Ally Duo (+6%) badges
	resonanceBadge = Instance.new("TextLabel")
	resonanceBadge.AnchorPoint = Vector2.new(0.5, 1)
	resonanceBadge.Position = UDim2.new(0.5, 0, 0, -4)
	resonanceBadge.Size = UDim2.fromOffset(204, 17)
	resonanceBadge.BackgroundColor3 = Color3.fromRGB(16, 44, 48)
	resonanceBadge.Font = Enum.Font.GothamBlack
	resonanceBadge.TextSize = 10
	resonanceBadge.TextStrokeTransparency = 1
	resonanceBadge.TextColor3 = Color3.fromRGB(72, 212, 198)
	resonanceBadge.Text = "[DUAL-TAG RESONANCE +5%]"
	resonanceBadge.Visible = false
	resonanceBadge.Parent = bottomCenter
	styleCorner(resonanceBadge, 4)
	styleStroke(resonanceBadge, Color3.fromRGB(72, 198, 186), 1.0)

	selfDuoBadge = Instance.new("TextLabel")
	selfDuoBadge.AnchorPoint = Vector2.new(0.5, 1)
	selfDuoBadge.Position = UDim2.new(0.5, 0, 0, -4)
	selfDuoBadge.Size = UDim2.fromOffset(204, 17)
	selfDuoBadge.BackgroundColor3 = Color3.fromRGB(18, 42, 32)
	selfDuoBadge.Font = Enum.Font.GothamBlack
	selfDuoBadge.TextSize = 10
	selfDuoBadge.TextStrokeTransparency = 1
	selfDuoBadge.TextColor3 = Color3.fromRGB(82, 212, 138)
	selfDuoBadge.Text = "[ALLY DUO +6%]"
	selfDuoBadge.Visible = false
	selfDuoBadge.Parent = bottomCenter
	styleCorner(selfDuoBadge, 4)
	styleStroke(selfDuoBadge, Color3.fromRGB(82, 212, 138), 1.0)

	suppressionBadge = Instance.new("TextLabel")
	suppressionBadge.AnchorPoint = Vector2.new(0.5, 1)
	suppressionBadge.Position = UDim2.new(0.5, 0, 0, -23)
	suppressionBadge.Size = UDim2.fromOffset(296, 17)
	suppressionBadge.BackgroundColor3 = Color3.fromRGB(48, 22, 34)
	suppressionBadge.Font = Enum.Font.GothamBlack
	suppressionBadge.TextSize = 10
	suppressionBadge.TextStrokeTransparency = 1
	suppressionBadge.TextColor3 = Color3.fromRGB(214, 148, 168)
	suppressionBadge.Text = "[SUPPRESSED · -10% SPD / -15% POSTURE REGEN]"
	suppressionBadge.Visible = false
	suppressionBadge.Parent = bottomCenter
	styleCorner(suppressionBadge, 4)
	styleStroke(suppressionBadge, Color3.fromRGB(198, 72, 108), 1.0)

	-- Bars Area container (clears rotated Diamond Level Badge on both Compact & Desktop!)
	barsArea = Instance.new("Frame")
	barsArea.Name = "BarsArea"
	barsArea.Position = UDim2.fromOffset(38, 0)
	barsArea.Size = UDim2.new(1, -42, 0, 34)
	barsArea.BackgroundTransparency = 1
	barsArea.Parent = bottomCenter

	hpFill, hpText           = makeBar(barsArea, UDim2.new(0, 0, 0, 0),    UDim2.new(0.5, -2, 0, 17), Color3.fromRGB(48, 204, 62),  "Health 100 / 100")
	energyFill, energyText   = makeBar(barsArea, UDim2.new(0.5, 2, 0, 0),  UDim2.new(0.5, -2, 0, 17), Color3.fromRGB(28, 178, 214), "Energy 100 / 100")
	xpFill, xpText           = makeBar(barsArea, UDim2.new(0, 0, 0, 19),   UDim2.new(0.5, -2, 0, 13), Color3.fromRGB(156, 72, 214), "XP 0 / 80")
	masteryFill, masteryText = makeBar(barsArea, UDim2.new(0.5, 2, 0, 19), UDim2.new(0.5, -2, 0, 13), Color3.fromRGB(214, 172, 48), "Mastery Lv 1")
	hpBgFrame = hpFill.Parent :: Frame
	energyBgFrame = energyFill.Parent :: Frame
	xpBgFrame = xpFill.Parent :: Frame
	masteryBgFrame = masteryFill.Parent :: Frame

	-- Diamond Level Badge (22x22 compact / 40x40 desktop, rotated 45deg, zero bar overlap)
	diamondBadge = Instance.new("Frame")
	diamondBadge.AnchorPoint = Vector2.new(0.5, 0.5)
	diamondBadge.Position = UDim2.fromOffset(18, 16)
	diamondBadge.Size = UDim2.fromOffset(22, 22)
	diamondBadge.Rotation = 45
	diamondBadge.BackgroundColor3 = Color3.fromRGB(76, 86, 108)
	diamondBadge.ZIndex = 4
	diamondBadge.Parent = bottomCenter
	styleStroke(diamondBadge, Color3.fromRGB(14, 16, 24), 2.2)

	levelValueLabel = Instance.new("TextLabel")
	levelValueLabel.AnchorPoint = Vector2.new(0.5, 0.5)
	levelValueLabel.Position = UDim2.fromOffset(18, 16)
	levelValueLabel.Size = UDim2.fromOffset(30, 20)
	levelValueLabel.BackgroundTransparency = 1
	levelValueLabel.Font = Enum.Font.GothamBlack
	levelValueLabel.TextSize = 12
	levelValueLabel.TextStrokeTransparency = 1
	levelValueLabel.TextColor3 = Color3.fromRGB(214, 214, 216)
	levelValueLabel.Text = "1"
	levelValueLabel.ZIndex = 5
	levelValueLabel.Parent = bottomCenter

	-- 4-Slot Isolated Hotbar Row (NO Slot 5! >= 46x44 even at 712x324 @1.25x)
	hotbarRow = Instance.new("Frame")
	hotbarRow.Name = "HotbarRow"
	hotbarRow.Position = UDim2.fromOffset(0, 36)
	hotbarRow.Size = UDim2.new(1, 0, 0, 44)
	hotbarRow.BackgroundTransparency = 1
	hotbarRow.Parent = bottomCenter
	hbLayout = Instance.new("UIListLayout")
	hbLayout.FillDirection = Enum.FillDirection.Horizontal
	hbLayout.Padding = UDim.new(0, 4)
	hbLayout.Parent = hotbarRow

	hotbarButtons = {}
	for i = 1, 4 do
		local b = Instance.new("TextButton")
		b.Name = "HotbarSlot_" .. tostring(i)
		b.Size = UDim2.new(0.25, -3, 1, 0)
		b.BackgroundColor3 = Color3.fromRGB(18, 20, 30)
		b.TextWrapped = true
		b.TextTruncate = Enum.TextTruncate.AtEnd
		b.Font = Enum.Font.GothamBlack
		b.TextSize = 10
		b.TextStrokeTransparency = 1
		b.TextColor3 = Color3.fromRGB(214, 214, 216)
		b.Text = "[" .. tostring(i) .. "]"
		b.Parent = hotbarRow
		styleCorner(b, 7)
		styleStroke(b, Color3.fromRGB(72, 78, 98), 1.5)
		b.MouseButton1Click:Connect(function()
			Remotes.getEvent("CombatAction"):FireServer({ action = "SelectHotbar", slot = i })
		end)
		if i == 4 then
			potionReadyBadge = Instance.new("TextLabel")
			potionReadyBadge.AnchorPoint = Vector2.new(0.5, 1)
			potionReadyBadge.Position = UDim2.new(0.5, 0, 0, -2)
			potionReadyBadge.Size = UDim2.new(1, 4, 0, 16)
			potionReadyBadge.BackgroundColor3 = Color3.fromRGB(36, 118, 92)
			potionReadyBadge.Font = Enum.Font.GothamBlack
			potionReadyBadge.TextSize = 10
			potionReadyBadge.TextStrokeTransparency = 1
			potionReadyBadge.TextColor3 = Color3.fromRGB(214, 216, 214)
			potionReadyBadge.Text = "POTION READY!"
			potionReadyBadge.Visible = false
			potionReadyBadge.ZIndex = 6
			potionReadyBadge.Parent = b
			styleCorner(potionReadyBadge, 4)
			styleStroke(potionReadyBadge, Color3.fromRGB(118, 212, 176), 1.0)
		end
		hotbarButtons[i] = b
	end

	-- Desktop Controls Legend (bottom-left, hidden on compact mobile)
	controlsLegendLabel = Instance.new("TextLabel")
	controlsLegendLabel.Name = "ControlsLegendLabel"
	controlsLegendLabel.AnchorPoint = Vector2.new(0, 1)
	controlsLegendLabel.Position = UDim2.new(0, 14, 1, -8)
	controlsLegendLabel.Size = UDim2.fromOffset(396, 22)
	controlsLegendLabel.BackgroundColor3 = Color3.fromRGB(14, 16, 24)
	controlsLegendLabel.BackgroundTransparency = 0.28
	controlsLegendLabel.Font = Enum.Font.GothamBold
	controlsLegendLabel.TextSize = 10
	controlsLegendLabel.TextStrokeTransparency = 1
	controlsLegendLabel.TextColor3 = Color3.fromRGB(192, 202, 214)
	controlsLegendLabel.Text = "[B] BLOCK · [R] PARRY · [Q] DASH · [Z-G] SKILLS · [Y] ZOAN · [U] RACE (SEA 2+)"
	controlsLegendLabel.Visible = false
	controlsLegendLabel.Parent = screenGui
	styleCorner(controlsLegendLabel, 5)
	styleStroke(controlsLegendLabel, Color3.fromRGB(56, 62, 82), 1.0)

	-- Right-Side Haki Toggle Pills + Green Crosshair Toggle + Desktop Zoan Button + Contextual Skill Stack
	rightTop = Instance.new("Frame")
	rightTop.Name = "RightTop"
	rightTop.AnchorPoint = Vector2.new(1, 0)
	rightTop.Position = UDim2.new(1, -4, 0, 2)
	rightTop.Size = UDim2.fromOffset(192, 44)
	rightTop.BackgroundTransparency = 1
	rightTop.Parent = screenGui

	busoPill = Instance.new("TextButton")
	busoPill.Name = "BusoPill"
	busoPill.Size = UDim2.fromOffset(94, 44)
	busoPill.BackgroundColor3 = Color3.fromRGB(26, 28, 40)
	busoPill.Font = Enum.Font.GothamBlack
	busoPill.TextSize = 10
	busoPill.TextWrapped = true
	busoPill.TextStrokeTransparency = 1
	busoPill.TextColor3 = Color3.fromRGB(214, 214, 216)
	busoPill.Text = "[J] Buso: OFF"
	busoPill.Parent = rightTop
	styleCorner(busoPill, 10)
	styleStroke(busoPill, Color3.fromRGB(168, 92, 214), 1.4)
	busoPill.MouseButton1Click:Connect(function()
		Remotes.getEvent("CombatAction"):FireServer({ action = "ToggleBuso" })
	end)

	instinctPill = Instance.new("TextButton")
	instinctPill.Name = "InstinctPill"
	instinctPill.Position = UDim2.fromOffset(98, 0)
	instinctPill.Size = UDim2.fromOffset(94, 44)
	instinctPill.BackgroundColor3 = Color3.fromRGB(26, 28, 40)
	instinctPill.Font = Enum.Font.GothamBlack
	instinctPill.TextSize = 10
	instinctPill.TextWrapped = true
	instinctPill.TextStrokeTransparency = 1
	instinctPill.TextColor3 = Color3.fromRGB(214, 214, 216)
	instinctPill.Text = "[K] Instinct (3/3)"
	instinctPill.Parent = rightTop
	styleCorner(instinctPill, 10)
	styleStroke(instinctPill, Color3.fromRGB(82, 194, 216), 1.4)
	instinctPill.MouseButton1Click:Connect(function()
		Remotes.getEvent("CombatAction"):FireServer({ action = "ToggleInstinct" })
	end)

	aimBtn = Instance.new("TextButton")
	aimBtn.Name = "AimBtn"
	aimBtn.Position = UDim2.fromOffset(146, 48)
	aimBtn.Size = UDim2.fromOffset(66, 44)
	aimBtn.BackgroundColor3 = Color3.fromRGB(28, 48, 34)
	aimBtn.Font = Enum.Font.GothamBlack
	aimBtn.TextSize = 11
	aimBtn.TextStrokeTransparency = 1
	aimBtn.TextColor3 = Color3.fromRGB(98, 214, 138)
	aimBtn.Text = "AIM"
	aimBtn.Parent = rightTop
	styleCorner(aimBtn, 10)
	styleStroke(aimBtn, Color3.fromRGB(68, 212, 118), 1.4)
	aimBtn.MouseButton1Click:Connect(toggleCrosshair)

	desktopZoanBtn = Instance.new("TextButton")
	desktopZoanBtn.Name = "DesktopZoanBtn"
	desktopZoanBtn.Position = UDim2.fromOffset(0, 96)
	desktopZoanBtn.Size = UDim2.fromOffset(212, 44)
	desktopZoanBtn.BackgroundColor3 = Color3.fromRGB(142, 74, 38)
	desktopZoanBtn.Font = Enum.Font.GothamBlack
	desktopZoanBtn.TextSize = 11
	desktopZoanBtn.TextStrokeTransparency = 1
	desktopZoanBtn.TextColor3 = Color3.fromRGB(214, 214, 216)
	desktopZoanBtn.Text = "[Y] ZOAN: BASE"
	desktopZoanBtn.Visible = false
	desktopZoanBtn.Parent = rightTop
	styleCorner(desktopZoanBtn, 10)
	styleStroke(desktopZoanBtn, Color3.fromRGB(214, 168, 78), 1.4)
	desktopZoanBtn.MouseButton1Click:Connect(function()
		Remotes.getEvent("FeatureAction"):FireServer({ action = "ToggleZoanForm" })
	end)

	skillStackFrame = Instance.new("Frame")
	skillStackFrame.Name = "SkillStackFrame"
	skillStackFrame.AnchorPoint = Vector2.new(1, 0)
	skillStackFrame.Position = UDim2.new(1, -4, 0, 50)
	skillStackFrame.Size = UDim2.fromOffset(192, 92)
	skillStackFrame.BackgroundTransparency = 1
	skillStackFrame.Parent = screenGui

	-- Bottom-Right Mobile Ergonomic 4x2 Compact Grid (192x96px, 8 buttons @ 44x44, zero overlap at 712x324 @1.25x)
	mobileCluster = Instance.new("Frame")
	mobileCluster.Name = "MobileCluster"
	mobileCluster.AnchorPoint = Vector2.new(1, 1)
	mobileCluster.Position = UDim2.new(1, -4, 1, -4)
	mobileCluster.Size = UDim2.fromOffset(192, 96)
	mobileCluster.BackgroundTransparency = 1
	mobileCluster.Visible = isTouchPreferred()
	mobileCluster.Parent = screenGui

	local function makeCircleBtn(txt: string, x: number, y: number, sz: number, col: Color3): TextButton
		local b = Instance.new("TextButton")
		b.Position = UDim2.fromOffset(x, y)
		b.Size = UDim2.fromOffset(sz, sz)
		b.BackgroundColor3 = clampMatteInk(col)
		b.Font = Enum.Font.GothamBlack
		b.TextSize = 10
		b.TextWrapped = true
		b.TextStrokeTransparency = 1
		b.TextColor3 = Color3.fromRGB(214, 214, 216)
		b.Text = txt
		b.Parent = mobileCluster
		styleCorner(b, math.floor(sz / 2))
		styleStroke(b, Color3.fromRGB(16, 16, 24), 2)
		return b
	end

	-- 1. JUMP / GEPPO (44x44 Row 2 Col 4)
	local jumpBtn = makeCircleBtn("JUMP\nGEPPO", 146, 50, 44, Color3.fromRGB(58, 152, 198))
	jumpBtn.InputBegan:Connect(function(input: InputObject)
		if input.UserInputType ~= Enum.UserInputType.Touch and input.UserInputType ~= Enum.UserInputType.MouseButton1 then
			return
		end
		local ch = player.Character
		local hum = if ch then ch:FindFirstChildOfClass("Humanoid") else nil
		local hrp = if ch then ch:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		if not hum or not hrp or hum.Health <= 0 then return end
		local st = hum:GetState()
		if st == Enum.HumanoidStateType.Freefall or st == Enum.HumanoidStateType.Jumping then
			if player:GetAttribute("AirJumpUnlocked") ~= true then return end
			local now = os.clock()
			local geppoCost = CombatConfig.GEPPO_ENERGY_COST or 8
			if mobileAirJumpsUsed < MAX_MOBILE_AIR_JUMPS and (now - mobileLastAirJump) > 0.22 and localEnergy >= geppoCost then
				mobileAirJumpsUsed += 1
				mobileLastAirJump = now
				localEnergy = math.max(0, localEnergy - geppoCost)
				Remotes.getEvent("CombatAction"):FireServer({ action = "Geppo" })
				hrp.AssemblyLinearVelocity = Vector3.new(hrp.AssemblyLinearVelocity.X, 54, hrp.AssemblyLinearVelocity.Z)
				hum:ChangeState(Enum.HumanoidStateType.Jumping)
				local vfx = getVfxController()
				if vfx and type(vfx.playFoley) == "function" then
					vfx.playFoley("GeppoPop")
				end
				spawnMobileGeppoRing(hrp.Position)
			end
		else
			hum.Jump = true
		end
	end)

	-- 2. PARRY [R] (44x44 Row 2 Col 2)
	local parryBtn = makeCircleBtn("PARRY\n[R]", 50, 50, 44, Color3.fromRGB(214, 172, 48))
	parryBtn.MouseButton1Click:Connect(function()
		Remotes.getEvent("CombatAction"):FireServer({ action = "Parry" })
	end)

	-- 3. DASH [Q] (44x44 Row 2 Col 1)
	local dashBtn = makeCircleBtn("DASH\n[Q]", 2, 50, 44, Color3.fromRGB(48, 148, 214))
	dashBtn.MouseButton1Click:Connect(function()
		local now = os.clock()
		if now - mobileLastDodge < CombatConfig.DODGE_COOLDOWN_SEC then return end
		local ch = player.Character
		local hum = ch and ch:FindFirstChildOfClass("Humanoid")
		local hrp = if ch then ch:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		if not hum or not hrp or hum.Health <= 0 then return end

		mobileLastDodge = now
		Remotes.getEvent("CombatAction"):FireServer({ action = "Dodge" })

		local dir = hum.MoveDirection
		if dir.Magnitude < 0.1 then dir = hrp.CFrame.LookVector end
		local flat = Vector3.new(dir.X, 0, dir.Z)
		local flatDir = if flat.Magnitude > 0.001 then flat.Unit else Vector3.new(0, 0, -1)

		local att = Instance.new("Attachment")
		att.Parent = hrp
		local lv = Instance.new("LinearVelocity")
		lv.Attachment0 = att
		lv.MaxForce = 50000
		lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
		lv.PrimaryTangentAxis = Vector3.new(1, 0, 0)
		lv.SecondaryTangentAxis = Vector3.new(0, 0, 1)
		lv.PlaneVelocity = Vector2.new(flatDir.X, flatDir.Z) * CombatConfig.DODGE_SPEED
		lv.Parent = hrp

		task.delay(CombatConfig.DODGE_DURATION_SEC, function()
			if lv and lv.Parent then lv:Destroy() end
			if att and att.Parent then att:Destroy() end
		end)
	end)

	-- 4. FLASH [T] (44x44 Row 2 Col 3)
	local flashBtn = makeCircleBtn("FLASH\n[T]", 98, 50, 44, Color3.fromRGB(132, 78, 214))
	flashBtn.MouseButton1Click:Connect(function()
		local ch = player.Character
		local hrp = if ch then ch:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		local cam = Workspace.CurrentCamera
		if hrp and cam then
			local targetPos = hrp.Position + cam.CFrame.LookVector * 65
			Remotes.getEvent("FeatureAction"):FireServer({ action = "FlashStep", targetPos = targetPos })
		end
	end)

	-- 5. SPRINT: ON/OFF (44x44 Row 1 Col 3)
	local sprintBtn = makeCircleBtn("SPRINT:\nOFF", 98, 2, 44, Color3.fromRGB(58, 128, 86))
	mobileSprintBtn = sprintBtn
	sprintBtn.MouseButton1Click:Connect(function()
		mobileSprintOn = not mobileSprintOn
		sprintBtn.Text = if mobileSprintOn then "SPRINT:\nON" else "SPRINT:\nOFF"
		sprintBtn.BackgroundColor3 = if mobileSprintOn then Color3.fromRGB(68, 208, 112) else Color3.fromRGB(58, 128, 86)
		Remotes.getEvent("CombatAction"):FireServer({ action = if mobileSprintOn then "SprintStart" else "SprintStop" })
	end)

	-- 6. SHIFT-LOCK GREEN CROSSHAIR TOGGLE (44x44 Row 1 Col 2)
	local shiftLockBtn = makeCircleBtn("LOCK\nAIM", 50, 2, 44, Color3.fromRGB(36, 48, 42))
	shiftLockBtn.TextColor3 = Color3.fromRGB(108, 214, 146)
	mobileShiftLockBtn = shiftLockBtn
	shiftLockBtn.MouseButton1Click:Connect(toggleCrosshair)

	-- 7. BLOCK [B] HOLD BUTTON (44x44 Row 1 Col 1)
	local blockBtn = makeCircleBtn("BLOCK\n[B]", 2, 2, 44, Color3.fromRGB(82, 92, 118))
	mobileBlockBtn = blockBtn
	blockBtn.InputBegan:Connect(function(input: InputObject)
		if input.UserInputType ~= Enum.UserInputType.Touch and input.UserInputType ~= Enum.UserInputType.MouseButton1 then
			return
		end
		if not mobileBlockHeld then
			mobileBlockHeld = true
			blockBtn.BackgroundColor3 = Color3.fromRGB(132, 156, 212)
			blockBtn.Text = "HOLD\nBLOCK"
			Remotes.getEvent("CombatAction"):FireServer({ action = "BlockStart" })
		end
	end)
	blockBtn.InputEnded:Connect(function(input: InputObject)
		if input.UserInputType ~= Enum.UserInputType.Touch and input.UserInputType ~= Enum.UserInputType.MouseButton1 then
			return
		end
		if mobileBlockHeld then
			mobileBlockHeld = false
			blockBtn.BackgroundColor3 = Color3.fromRGB(82, 92, 118)
			blockBtn.Text = "BLOCK\n[B]"
			Remotes.getEvent("CombatAction"):FireServer({ action = "BlockStop" })
		end
	end)

	-- 8. ZOAN FORM (44x44 Row 1 Col 4, visible iff Zoan equipped; synced strictly from StateSync.zoanForm)
	local zoanBtn = makeCircleBtn("ZOAN\nBASE", 146, 2, 44, Color3.fromRGB(142, 74, 38))
	zoanBtn.Visible = false
	mobileZoanBtn = zoanBtn
	zoanBtn.MouseButton1Click:Connect(function()
		Remotes.getEvent("FeatureAction"):FireServer({ action = "ToggleZoanForm" })
	end)

	-- Shared Center Modal Window (Responsive)
	modalBackdrop = Instance.new("Frame")
	modalBackdrop.Name = "ModalBackdrop"
	modalBackdrop.Size = UDim2.fromScale(1, 1)
	modalBackdrop.BackgroundColor3 = Color3.fromRGB(6, 8, 14)
	modalBackdrop.BackgroundTransparency = 0.42
	modalBackdrop.Visible = false
	modalBackdrop.ZIndex = 20
	modalBackdrop.Parent = screenGui

	modalFrame = Instance.new("Frame")
	modalFrame.Name = "ModalFrame"
	modalFrame.AnchorPoint = Vector2.new(0.5, 0.5)
	modalFrame.Position = UDim2.fromScale(0.5, 0.5)
	modalFrame.Size = UDim2.fromScale(0.86, 0.80)
	modalFrame.BackgroundColor3 = Color3.fromRGB(16, 18, 26)
	modalFrame.ZIndex = 21
	modalFrame.Parent = modalBackdrop
	styleCorner(modalFrame, 12)
	styleStroke(modalFrame, Color3.fromRGB(214, 174, 48), 2)
	local modalSizeConstraint = Instance.new("UISizeConstraint")
	modalSizeConstraint.MinSize = Vector2.new(320, 256)
	modalSizeConstraint.MaxSize = Vector2.new(820, 520)
	modalSizeConstraint.Parent = modalFrame
	local modalAspect = Instance.new("UIAspectRatioConstraint")
	modalAspect.AspectRatio = 1.59
	modalAspect.DominantAxis = Enum.DominantAxis.Width
	modalAspect.AspectType = Enum.AspectType.FitWithinMaxSize
	modalAspect.Parent = modalFrame

	modalTitle = Instance.new("TextLabel")
	modalTitle.Name = "ModalTitle"
	modalTitle.Position = UDim2.fromOffset(16, 10)
	modalTitle.Size = UDim2.new(1, -76, 0, 26)
	modalTitle.BackgroundTransparency = 1
	modalTitle.TextXAlignment = Enum.TextXAlignment.Left
	modalTitle.TextTruncate = Enum.TextTruncate.AtEnd
	modalTitle.Font = Enum.Font.GothamBlack
	modalTitle.TextSize = 16
	modalTitle.TextStrokeTransparency = 1
	modalTitle.TextColor3 = Color3.fromRGB(214, 192, 98)
	modalTitle.ZIndex = 22
	modalTitle.Parent = modalFrame

	modalSub = Instance.new("TextLabel")
	modalSub.Position = UDim2.fromOffset(16, 36)
	modalSub.Size = UDim2.new(1, -76, 0, 22)
	modalSub.BackgroundTransparency = 1
	modalSub.TextXAlignment = Enum.TextXAlignment.Left
	modalSub.TextTruncate = Enum.TextTruncate.AtEnd
	modalSub.Font = Enum.Font.GothamBold
	modalSub.TextSize = 11
	modalSub.TextStrokeTransparency = 1
	modalSub.TextColor3 = Color3.fromRGB(192, 200, 214)
	modalSub.ZIndex = 22
	modalSub.Parent = modalFrame

	local closeBtn = Instance.new("TextButton")
	closeBtn.Name = "ModalCloseBtn"
	closeBtn.Size = UDim2.fromOffset(44, 44)
	closeBtn.Position = UDim2.new(1, -52, 0, 8)
	closeBtn.BackgroundColor3 = Color3.fromRGB(178, 48, 58)
	closeBtn.Font = Enum.Font.GothamBlack
	closeBtn.TextSize = 16
	closeBtn.TextStrokeTransparency = 1
	closeBtn.TextColor3 = Color3.fromRGB(214, 214, 216)
	closeBtn.Text = "X"
	closeBtn.ZIndex = 22
	closeBtn.Parent = modalFrame
	styleCorner(closeBtn, 6)
	styleStroke(closeBtn, Color3.fromRGB(204, 86, 94), 1.2)
	closeBtn.MouseButton1Click:Connect(HudAndMenus.closeModal)

	modalContent = Instance.new("Frame")
	modalContent.Name = "ModalContent"
	modalContent.Position = UDim2.fromOffset(14, 62)
	modalContent.Size = UDim2.new(1, -28, 1, -74)
	modalContent.BackgroundTransparency = 1
	modalContent.ZIndex = 22
	modalContent.Parent = modalFrame

	applyResponsiveLayout()
	TarosStyleSheet.attach(screenGui, {
		modalFrame = modalFrame,
		currencyCard = currencyCard,
		islandBanner = islandBanner,
		clockBanner = clockBanner,
		modalTitle = modalTitle,
	})
	TarosStyleSheet.applyTheme(uiTheme)

	Remotes.getEvent("LiveOpsSync").OnClientEvent:Connect(function(payload: any)
		if typeof(payload) ~= "table" then return end
		if payload.maintenanceDrainActive == true then
			local msg = if typeof(payload.maintenanceMessage) == "string" and payload.maintenanceMessage ~= ""
				then payload.maintenanceMessage
				else "SERVER MAINTENANCE DRAIN: Saving all profiles..."
			HudAndMenus.showToast(msg, Color3.fromRGB(214, 162, 72))
		end
	end)

	local cam = Workspace.CurrentCamera
	if cam then
		cam:GetPropertyChangedSignal("ViewportSize"):Connect(applyResponsiveLayout)
	end
	pcall(function()
		UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(applyResponsiveLayout)
	end)

	-- Listen for BufferedStun / CounterQueued Feedback directly so cyan [COUNTER QUEUED] flashes cleanly
	Remotes.getEvent("CombatFeedback").OnClientEvent:Connect(function(payload: any)
		if typeof(payload) ~= "table" then return end
		local kind = payload.kind
		if kind == "BufferedStun"
			or kind == "CounterQueued"
			or kind == "Stun"
			or kind == "BufferedCounter"
			or (typeof(payload.bufferedCounterKey) == "string" and payload.bufferedCounterKey ~= "")
		then
			local targetUid = tonumber(payload.targetUserId) or tonumber(payload.userId)
			if not targetUid or targetUid == player.UserId then
				setBufferedCounterState(payload.bufferedCounterKey or payload.skillKey or payload.key or bufferedCounterKey, tonumber(payload.duration) or 1.75)
			end
		end
	end)

	-- Listen for live AllySync & TradeSync updates (preserving CanvasPosition)
	Remotes.getEvent("AllySync").OnClientEvent:Connect(function(payload: any)
		if typeof(payload) == "table" then
			latestAllySync = payload
			if modalBackdrop.Visible and activeModalName == "Allies" then
				captureActiveModalScroll()
				renderAlliesModal()
				lastRenderedModalName = "Allies"
			end
		end
	end)

	Remotes.getEvent("TradeSync").OnClientEvent:Connect(function(payload: any)
		if typeof(payload) == "table" then
			latestTradeSync = payload
			if payload.active then
				tradeInviteBanner.Visible = false
				activeBannerInviteUserId = nil
				if typeof(payload.myOffer) == "table" then
					myTradeOffer = payload.myOffer
				end
				if modalBackdrop.Visible and activeModalName == "TradingTable" then
					captureActiveModalScroll()
					renderTradingTableModal()
					lastRenderedModalName = "TradingTable"
				elseif not modalBackdrop.Visible then
					HudAndMenus.openModal("TradingTable")
				end
			else
				myTradeOffer = {}
				local incoming = extractIncomingInvite(payload)
				if incoming then
					activeBannerInviteUserId = incoming.userId
					tradeInviteLabel.Text = string.format("Trade Invite: %s", incoming.name)
					tradeInviteBanner.Visible = not (modalBackdrop.Visible and activeModalName == "TradingTable")
				else
					activeBannerInviteUserId = nil
					tradeInviteBanner.Visible = false
				end
				if modalBackdrop.Visible and activeModalName == "TradingTable" then
					captureActiveModalScroll()
					renderTradingTableModal()
					lastRenderedModalName = "TradingTable"
				end
			end
		end
	end)

	-- Live Island Compass Tracker
	task.spawn(function()
		while screenGui and screenGui.Parent do
			task.wait(0.4)
			local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if hrp then
				local isl = Islands.getNearestIsland(hrp.Position)
				local txt = string.format("#%d %s (Lv %d-%d)", isl.index, isl.name, isl.minLevel, isl.maxLevel)
				if compassTargetPos and compassTargetLabel then
					local dist = math.floor((compassTargetPos - hrp.Position).Magnitude)
					txt ..= string.format(" · -> %s (%dst)", compassTargetLabel, dist)
				end
				islandBanner.Text = txt
				islandBanner.TextColor3 = clampMatteInk(isl.accentColor)
			end
		end
	end)
end

return HudAndMenus

