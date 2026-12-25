--!strict
-- Unified First Sea Blox-Fruits-Style Mobile & Desktop UI/UX Controller
--   * Clean 4-Slot Isolated Hotbar ([1: Melee], [2: 1 Fruit], [3: Sword/Gun/100 V| Tingen Grapple], [4: 1 Pathway])
--   * Stacked Green Health, Single Blue Energy, Level EXP & Active Tool Mastery Bars + Diamond Level Badge
--   * Verits (V|) & Tarots (T) & Aura Counters + Active Quest Card + Collapsible Left Menu Drawer
--   * Right-Side Contextual Skill Stack (Z-G / Z-X), Haki Side-Pills (Buso J / Instinct K), Green Crosshair Toggle
--   * Modals: 10-Stat (9 Pts/Lv), Items/Fruit Bag, Single-Pathway Sacred Tree, 105-Title Vault, Codes, JourneyMap,
--             Boat Dealer (6 Tiers), Quest Giver, Sword Seller (+ 100 V| Grapple), Fruit/Pathway Gacha, Settings (UI Scale + Fast Mode)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Islands = require(Shared:WaitForChild("Islands"))
local MobScalingFormula = require(Shared:WaitForChild("MobScalingFormula"))
local StatConfig = require(Shared:WaitForChild("StatConfig"))
local AccessoriesAndPassives = require(Shared:WaitForChild("AccessoriesAndPassives"))
local WeaponsCatalog = require(Shared:WaitForChild("WeaponsCatalog"))
local TingenHarborGrapple = require(Shared:WaitForChild("TingenHarborGrapple"))
local TitleRegistry = require(Shared:WaitForChild("TitleRegistry"))
local Fruits = Shared:WaitForChild("Fruits")
local DevilFruitRegistry = require(Fruits:WaitForChild("DevilFruitRegistry"))
local PathwaysFolder = Shared:WaitForChild("Pathways")
local PathwayRegistry = require(PathwaysFolder:WaitForChild("PathwayRegistry"))
local Remotes = require(Shared:WaitForChild("Remotes"))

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
local settingsLoadedFromServer = false
local mobileSprintOn = false
local zoanFormOn = false

-- UI References
local screenGui: ScreenGui
local uiScaleObj: UIScale
local islandBanner: TextLabel
local clockBanner: TextLabel
local bossFrame: Frame
local bossTitle: TextLabel
local bossHpFill: Frame
local bossHpText: TextLabel
local toastLabel: TextLabel
local crosshairFrame: Frame

-- Bottom-Left & Left-Edge Refs
local veritsLabel: TextLabel
local tarotsLabel: TextLabel
local auraLabel: TextLabel
local levelValueLabel: TextLabel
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
local menuDrawer: Frame

-- 4-Slot Hotbar & Right-Side Contextual Skills + Haki Pills
local hotbarButtons: { TextButton } = {}
local resonanceBadge: TextLabel
local skillStackFrame: Frame
local busoPill: TextButton
local instinctPill: TextButton
local mobileCluster: Frame
local mobileSprintBtn: TextButton?
local mobileZoanBtn: TextButton?

-- Center Modal Refs
local modalBackdrop: Frame
local modalFrame: Frame
local modalTitle: TextLabel
local modalSub: TextLabel
local modalContent: Frame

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

local function clearChildren(c: Instance)
	for _, ch in ipairs(c:GetChildren()) do ch:Destroy() end
end

local function makeScroller(parent: Instance): ScrollingFrame
	local s = Instance.new("ScrollingFrame")
	s.Size = UDim2.fromScale(1, 1)
	s.BackgroundTransparency = 1
	s.ScrollBarThickness = 6
	s.AutomaticCanvasSize = Enum.AutomaticSize.Y
	s.CanvasSize = UDim2.fromOffset(0, 0)
	s.Parent = parent
	local l = Instance.new("UIListLayout")
	l.Padding = UDim.new(0, 8)
	l.Parent = s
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
	modalSub.Text = string.format("Available Stat Points: %d  ·  Level: %d / 1,850  ·  Tarots: %d", p.statPoints, p.level, p.tarots)

	local sc = makeScroller(modalContent)
	for _, key in ipairs(StatConfig.ORDER) do
		local meta = StatConfig.META[key]
		local val = (p.stats :: any)[key] or 1

		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, -8, 0, 44)
		row.BackgroundColor3 = Color3.fromRGB(22, 24, 34)
		row.Parent = sc
		styleCorner(row, 6)
		styleStroke(row, meta.color, 1.2)

		local lbl = Instance.new("TextLabel")
		lbl.Position = UDim2.fromOffset(12, 4)
		lbl.Size = UDim2.new(0.56, -12, 0, 20)
		lbl.BackgroundTransparency = 1
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.Font = Enum.Font.GothamBlack
		lbl.TextSize = 14
		lbl.TextColor3 = meta.color
		lbl.Text = string.format("[%s] %s — Lv.%d", meta.category, meta.label, val)
		lbl.Parent = row

		local desc = Instance.new("TextLabel")
		desc.Position = UDim2.fromOffset(12, 24)
		desc.Size = UDim2.new(0.58, -12, 0, 16)
		desc.BackgroundTransparency = 1
		desc.TextXAlignment = Enum.TextXAlignment.Left
		desc.Font = Enum.Font.Gotham
		desc.TextSize = 11
		desc.TextColor3 = Color3.fromRGB(186, 194, 212)
		desc.Text = meta.desc
		desc.Parent = row

		for idx, amt in ipairs({ 1, 9, 50 }) do
			local b = Instance.new("TextButton")
			b.Position = UDim2.new(0.60 + (idx - 1) * 0.13, 0, 0.5, -14)
			b.Size = UDim2.new(0.12, -4, 0, 28)
			b.BackgroundColor3 = if p.statPoints >= amt then Color3.fromRGB(224, 174, 48) else Color3.fromRGB(48, 50, 64)
			b.Font = Enum.Font.GothamBlack
			b.TextSize = 12
			b.TextColor3 = if p.statPoints >= amt then Color3.fromRGB(16, 16, 22) else Color3.fromRGB(142, 148, 164)
			b.Text = "+" .. tostring(amt)
			b.Parent = row
			styleCorner(b, 5)
			b.MouseButton1Click:Connect(function()
				Remotes.getEvent("StatAction"):FireServer({ action = "Allocate", statKey = key, amount = amt })
			end)
		end
	end

	local refundBtn = Instance.new("TextButton")
	refundBtn.Size = UDim2.new(1, -8, 0, 38)
	refundBtn.BackgroundColor3 = Color3.fromRGB(158, 48, 92)
	refundBtn.Font = Enum.Font.GothamBlack
	refundBtn.TextSize = 13
	refundBtn.TextColor3 = Color3.fromRGB(255, 244, 250)
	refundBtn.Text = "REFUND ALL STAT POINTS (2,500 TAROTS)"
	refundBtn.Parent = sc
	styleCorner(refundBtn, 7)
	refundBtn.MouseButton1Click:Connect(function()
		Remotes.getEvent("StatAction"):FireServer({ action = "Refund" })
	end)
end

-- 2. Items & Physical Fruit Storage Bag (Equip Slot [3] Gear or Eat 1 Stored Fruit)
local function renderItemsModal()
	clearChildren(modalContent)
	local p = latestState and latestState.profile
	if not p then return end
	modalTitle.Text = "ITEMS, SWORDS & FRUIT STORAGE BAG"
	modalSub.Text = "Equip owned Weapons / Tingen Grapple in Slot [3], or eat a stored Devil Fruit (Strict 1-Fruit Limit)."

	local sc = makeScroller(modalContent)

	if p.ownedGrapple then
		local gRow = Instance.new("TextButton")
		gRow.Size = UDim2.new(1, -8, 0, 46)
		gRow.BackgroundColor3 = if p.equippedWeapon == TingenHarborGrapple.id then Color3.fromRGB(58, 92, 64) else Color3.fromRGB(32, 36, 48)
		gRow.Font = Enum.Font.GothamBlack
		gRow.TextSize = 14
		gRow.TextColor3 = TingenHarborGrapple.spoolAccentColor
		gRow.Text = "Slot [3] Tingen Harbor Grapple (240-stud Swing · [Z] Zip-Blitz · [X] Whiplash) — " .. (if p.equippedWeapon == TingenHarborGrapple.id then "EQUIPPED" else "CLICK TO EQUIP")
		gRow.Parent = sc
		styleCorner(gRow, 7)
		gRow.MouseButton1Click:Connect(function()
			Remotes.getEvent("WeaponAction"):FireServer({ action = "Equip", weaponId = TingenHarborGrapple.id })
		end)
	end

	for _, wid in ipairs(WeaponsCatalog.ORDER) do
		if p.ownedWeapons[wid] then
			local w = WeaponsCatalog.WEAPONS[wid]
			local isEq = (p.equippedWeapon == wid)
			local btn = Instance.new("TextButton")
			btn.Size = UDim2.new(1, -8, 0, 44)
			btn.BackgroundColor3 = if isEq then Color3.fromRGB(52, 92, 66) else Color3.fromRGB(28, 30, 42)
			btn.Font = Enum.Font.GothamBold
			btn.TextSize = 13
			btn.TextColor3 = Color3.fromRGB(245, 246, 252)
			btn.Text = string.format("[%s] %s (%d DMG) — %s", w.rarity, w.name, w.baseDamage, if isEq then "EQUIPPED (Slot 3)" else "CLICK TO EQUIP")
			btn.Parent = sc
			styleCorner(btn, 6)
			btn.MouseButton1Click:Connect(function()
				Remotes.getEvent("WeaponAction"):FireServer({ action = "Equip", weaponId = wid })
			end)
		end
	end

	for fid, qty in pairs(p.fruitStorageBag) do
		if qty > 0 then
			local f = DevilFruitRegistry.get(fid)
			if f then
				local btn = Instance.new("TextButton")
				btn.Size = UDim2.new(1, -8, 0, 48)
				btn.BackgroundColor3 = Color3.fromRGB(46, 28, 62)
				btn.Font = Enum.Font.GothamBlack
				btn.TextSize = 13
				btn.TextColor3 = f.color
				btn.Text = string.format("FRUIT BAG x%d: [%s] %s — CLICK TO EAT (Replaces Active Fruit)", qty, f.rarity, f.name)
				btn.Parent = sc
				styleCorner(btn, 6)
				styleStroke(btn, f.color, 1.5)
				btn.MouseButton1Click:Connect(function()
					Remotes.getEvent("FruitAction"):FireServer({ action = "ConsumePhysical", fruitId = fid })
				end)
			end
		end
	end
end

-- 3. Single-Pathway Sacred Development Tree (Seq 9 -> Seq 1) + 1/30 Equal-Odds Gacha
local function renderPathwayModal()
	clearChildren(modalContent)
	local p = latestState and latestState.profile
	if not p then return end

	local sc = makeScroller(modalContent)
	if not p.activePathwayId then
		modalTitle.Text = "UNAWAKENED MORTAL · 1/30 PATHWAY GACHA"
		modalSub.Text = "Strict 1-Pathway Maximum! Roll an equal-odds (3.333%) Sequence 9 Pathway using Verits (V|) or Tarots."

		local vCost = PathwayRegistry.getGachaVeritCost(p.level)
		local rollV = Instance.new("TextButton")
		rollV.Size = UDim2.new(1, -8, 0, 48)
		rollV.BackgroundColor3 = Color3.fromRGB(82, 186, 255)
		rollV.Font = Enum.Font.GothamBlack
		rollV.TextSize = 15
		rollV.TextColor3 = Color3.fromRGB(12, 18, 28)
		rollV.Text = string.format("ROLL 1/30 PATHWAY GACHA (%d V|)", vCost)
		rollV.Parent = sc
		styleCorner(rollV, 8)
		rollV.MouseButton1Click:Connect(function()
			Remotes.getEvent("PathwayAction"):FireServer({ action = "RollGacha", currency = "Verits" })
		end)

		local rollT = Instance.new("TextButton")
		rollT.Size = UDim2.new(1, -8, 0, 48)
		rollT.BackgroundColor3 = Color3.fromRGB(168, 92, 245)
		rollT.Font = Enum.Font.GothamBlack
		rollT.TextSize = 15
		rollT.TextColor3 = Color3.fromRGB(255, 255, 255)
		rollT.Text = "INSTANT PATHWAY REROLL (150 TAROTS)"
		rollT.Parent = sc
		styleCorner(rollT, 8)
		rollT.MouseButton1Click:Connect(function()
			Remotes.getEvent("PathwayAction"):FireServer({ action = "RollGacha", currency = "Tarots" })
		end)
		return
	end

	local path = PathwayRegistry.get(p.activePathwayId)
	if not path then return end
	local mastery = p.masteryArchive["pathway:" .. path.id] or 1
	local seq = p.pathwaySequence or 9
	local col = PathwayRegistry.hexToColor3(path.hex[1])

	modalTitle.Text = string.upper(path.name) .. " · SEQUENCE DEVELOPMENT (SEQ 9 -> 1)"
	modalSub.Text = string.format("Current: Sequence %d (%s) · Mastery: %d · Passive: %s", seq, path.sequences[seq] and path.sequences[seq].title or "", mastery, path.passive)

	local m1Box = Instance.new("TextLabel")
	m1Box.Size = UDim2.new(1, -8, 0, 44)
	m1Box.BackgroundColor3 = Color3.fromRGB(26, 24, 38)
	m1Box.Font = Enum.Font.GothamBold
	m1Box.TextSize = 12
	m1Box.TextWrapped = true
	m1Box.TextColor3 = col
	m1Box.Text = string.format("M1 MODIFIER [%s]: %s", path.m1Mod.name, path.m1Mod.desc)
	m1Box.Parent = sc
	styleCorner(m1Box, 6)
	styleStroke(m1Box, col, 1.4)

	for s = 9, 1, -1 do
		local info = path.sequences[s]
		local reached = seq <= s
		local card = Instance.new("Frame")
		card.Size = UDim2.new(1, -8, 0, 44)
		card.BackgroundColor3 = if seq == s then Color3.fromRGB(48, 42, 68) elseif reached then Color3.fromRGB(28, 38, 34) else Color3.fromRGB(20, 22, 30)
		card.Parent = sc
		styleCorner(card, 6)
		if reached then styleStroke(card, col, if seq == s then 2.2 else 1.2) end

		local moveParts: { string } = {}
		for k, v in pairs(info.moves) do
			table.insert(moveParts, k .. ": " .. v)
		end

		local lbl = Instance.new("TextLabel")
		lbl.Position = UDim2.fromOffset(12, 0)
		lbl.Size = UDim2.new(1, -24, 1, 0)
		lbl.BackgroundTransparency = 1
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.TextWrapped = true
		lbl.Font = if seq == s then Enum.Font.GothamBlack else Enum.Font.GothamBold
		lbl.TextSize = 12
		lbl.TextColor3 = if reached then Color3.fromRGB(246, 246, 252) else Color3.fromRGB(132, 138, 156)
		lbl.Text = string.format("Seq %d · %s (Mas.%d) — %s", s, info.title, (9 - s) * 50, table.concat(moveParts, " | "))
		lbl.Parent = card
	end
end

-- 4. 105-Title Specialist Vault
local function renderTitlesModal()
	clearChildren(modalContent)
	local p = latestState and latestState.profile
	if not p then return end

	local count = 0
	for _, v in pairs(p.unlockedTitles) do if v then count += 1 end end
	modalTitle.Text = "TITLE SPECIALIST VAULT (105+ TITLES)"
	modalSub.Text = string.format("Unlocked: %d / 105  ·  Equip/Unequip in #0 Sanctuary or #6 Baratie Safe Zone", count)

	local sc = makeScroller(modalContent)

	local topRow = Instance.new("Frame")
	topRow.Size = UDim2.new(1, -8, 0, 36)
	topRow.BackgroundTransparency = 1
	topRow.Parent = sc

	local uneq = Instance.new("TextButton")
	uneq.Size = UDim2.new(0.48, 0, 1, 0)
	uneq.BackgroundColor3 = Color3.fromRGB(148, 48, 56)
	uneq.Font = Enum.Font.GothamBlack
	uneq.TextSize = 12
	uneq.TextColor3 = Color3.new(1, 1, 1)
	uneq.Text = "UNEQUIP TITLE"
	uneq.Parent = topRow
	styleCorner(uneq, 6)
	uneq.MouseButton1Click:Connect(function()
		Remotes.getEvent("TitleAction"):FireServer({ action = "Unequip" })
	end)

	local whiteBtn = Instance.new("TextButton")
	whiteBtn.Position = UDim2.new(0.52, 0, 0, 0)
	whiteBtn.Size = UDim2.new(0.48, 0, 1, 0)
	whiteBtn.BackgroundColor3 = Color3.fromRGB(62, 68, 86)
	whiteBtn.Font = Enum.Font.GothamBlack
	whiteBtn.TextSize = 12
	whiteBtn.TextColor3 = Color3.new(1, 1, 1)
	whiteBtn.Text = if p.titlePlainWhite then "COLOR MODE: PLAIN WHITE" else "COLOR MODE: CUSTOM / GRADIENT"
	whiteBtn.Parent = topRow
	styleCorner(whiteBtn, 6)
	whiteBtn.MouseButton1Click:Connect(function()
		Remotes.getEvent("TitleAction"):FireServer({ action = "TogglePlainWhite" })
	end)

	for _, def in ipairs(TitleRegistry.LIST) do
		local isUnlocked = p.unlockedTitles[def.id] == true
		local isEq = (p.equippedTitleId == def.id)
		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, -8, 0, 44)
		row.BackgroundColor3 = if isEq then Color3.fromRGB(48, 44, 68) elseif isUnlocked then Color3.fromRGB(26, 30, 42) else Color3.fromRGB(18, 20, 28)
		row.Parent = sc
		styleCorner(row, 6)

		local lbl = Instance.new("TextLabel")
		lbl.Position = UDim2.fromOffset(10, 4)
		lbl.Size = UDim2.new(0.72, -12, 0, 18)
		lbl.BackgroundTransparency = 1
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.Font = Enum.Font.GothamBlack
		lbl.TextSize = 13
		lbl.TextColor3 = if isUnlocked then TitleRegistry.hexToColor3(def.hex) else Color3.fromRGB(118, 124, 142)
		lbl.Text = string.format("%s %s (%s)", def.number, def.name, def.category)
		lbl.Parent = row

		local req = Instance.new("TextLabel")
		req.Position = UDim2.fromOffset(10, 22)
		req.Size = UDim2.new(0.72, -12, 0, 18)
		req.BackgroundTransparency = 1
		req.TextXAlignment = Enum.TextXAlignment.Left
		req.Font = Enum.Font.Gotham
		req.TextSize = 11
		req.TextColor3 = Color3.fromRGB(168, 174, 192)
		req.Text = def.requirement
		req.Parent = row

		local btn = Instance.new("TextButton")
		btn.Position = UDim2.new(0.75, 0, 0.5, -14)
		btn.Size = UDim2.new(0.23, -6, 0, 28)
		btn.BackgroundColor3 = if isEq then Color3.fromRGB(62, 162, 98) elseif isUnlocked then Color3.fromRGB(224, 174, 48) else Color3.fromRGB(42, 44, 56)
		btn.Font = Enum.Font.GothamBlack
		btn.TextSize = 11
		btn.TextColor3 = if isUnlocked and not isEq then Color3.fromRGB(16, 16, 22) else Color3.new(1, 1, 1)
		btn.Text = if isEq then "EQUIPPED" elseif isUnlocked then "EQUIP" else "LOCKED"
		btn.Parent = row
		styleCorner(btn, 5)
		if isUnlocked and not isEq then
			btn.MouseButton1Click:Connect(function()
				Remotes.getEvent("TitleAction"):FireServer({ action = "Equip", titleId = def.id })
			end)
		end
	end
end

-- 5. Promo Codes Modal (Zero Normal-Player '/' Commands!)
local function renderCodesModal()
	clearChildren(modalContent)
	modalTitle.Text = "REDEEM PROMO CODES"
	modalSub.Text = "Try: FIRSTSEA · VERITBOOST · TAROTS500 · STATRESET · AURA2X (One-time per account)"

	local box = Instance.new("TextBox")
	box.Position = UDim2.fromOffset(10, 20)
	box.Size = UDim2.new(0.68, -14, 0, 44)
	box.BackgroundColor3 = Color3.fromRGB(26, 28, 40)
	box.Font = Enum.Font.GothamBlack
	box.TextSize = 16
	box.TextColor3 = Color3.new(1, 1, 1)
	box.PlaceholderText = "Enter Promo Code (e.g. TAROTS500)..."
	box.Text = ""
	box.Parent = modalContent
	styleCorner(box, 8)
	styleStroke(box, Color3.fromRGB(102, 232, 248), 1.5)

	local btn = Instance.new("TextButton")
	btn.Position = UDim2.new(0.70, 0, 0, 20)
	btn.Size = UDim2.new(0.28, -10, 0, 44)
	btn.BackgroundColor3 = Color3.fromRGB(68, 204, 118)
	btn.Font = Enum.Font.GothamBlack
	btn.TextSize = 15
	btn.TextColor3 = Color3.fromRGB(12, 22, 16)
	btn.Text = "REDEEM"
	btn.Parent = modalContent
	styleCorner(btn, 8)
	btn.MouseButton1Click:Connect(function()
		if box.Text ~= "" then
			Remotes.getEvent("PromoCodeAction"):FireServer({ code = box.Text })
			box.Text = ""
		end
	end)
end

-- 6. JourneyMap Nautical Chart (All 21 Islands + Home Anchor Pin + Active Phenomenon)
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
	for _, isl in ipairs(Islands.LIST) do
		local isHome = (isl.id == homeId)
		local distTag = ""
		if playerPos then
			local d = math.floor((Vector3.new(playerPos.X, 0, playerPos.Z) - Vector3.new(isl.center.X, 0, isl.center.Z)).Magnitude)
			distTag = string.format(" · %d studs", d)
		end
		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, -8, 0, 46)
		row.BackgroundColor3 = if isHome then Color3.fromRGB(28, 48, 62) else Color3.fromRGB(22, 26, 38)
		row.Parent = sc
		styleCorner(row, 6)
		styleStroke(row, isl.accentColor, if isHome then 2.2 else 1.2)

		local lbl = Instance.new("TextLabel")
		lbl.Position = UDim2.fromOffset(12, 0)
		lbl.Size = UDim2.new(0.72, -16, 1, 0)
		lbl.BackgroundTransparency = 1
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.Font = Enum.Font.GothamBold
		lbl.TextSize = 13
		lbl.TextColor3 = isl.accentColor
		local tag = if isHome then " [HOME]" elseif isl.hasCaves then " [CAVES]" else ""
		lbl.Text = string.format("#%d %s (Lv %d-%d)%s%s", isl.index, isl.name, isl.minLevel, isl.maxLevel, distTag, tag)
		lbl.Parent = row

		local sail = Instance.new("TextButton")
		sail.Position = UDim2.new(0.76, 0, 0.5, -14)
		sail.Size = UDim2.new(0.22, -6, 0, 28)
		sail.BackgroundColor3 = Color3.fromRGB(224, 174, 48)
		sail.Font = Enum.Font.GothamBlack
		sail.TextSize = 11
		sail.TextColor3 = Color3.fromRGB(16, 16, 22)
		sail.Text = "SAIL TO"
		sail.Parent = row
		styleCorner(sail, 5)
		sail.MouseButton1Click:Connect(function()
			Remotes.getEvent("HarborAction"):FireServer({ action = "WarpIsland", islandId = isl.id })
			HudAndMenus.closeModal()
		end)
	end
end

-- 6B. Mutual Allies Modal (Blox-Fruits Style + Self-Only +4% Duo Resonance Badge)
local function renderAlliesModal()
	clearChildren(modalContent)
	local selfDuo = latestState and latestState.selfDuoResonance == true
	modalTitle.Text = "MUTUAL ALLIES & INVITES"
	modalSub.Text = if selfDuo
		then "SELF-ONLY +4% DUO RESONANCE ACTIVE (Mutual Ally within 180 studs · Zero outgoing buff sharing)"
		else "Invite nearby players to disable friendly fire. Paired Pathways grant SELF-ONLY +4% within 180 studs."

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
		pHdr.TextColor3 = Color3.fromRGB(102, 232, 248)
		pHdr.Text = "PENDING ALLY INVITES"
		pHdr.Parent = sc

		for _, inv in ipairs(pending) do
			local row = Instance.new("Frame")
			row.Size = UDim2.new(1, -8, 0, 42)
			row.BackgroundColor3 = Color3.fromRGB(24, 34, 48)
			row.Parent = sc
			styleCorner(row, 6)
			styleStroke(row, Color3.fromRGB(102, 232, 248), 1.3)

			local lbl = Instance.new("TextLabel")
			lbl.Position = UDim2.fromOffset(10, 0)
			lbl.Size = UDim2.new(0.56, -12, 1, 0)
			lbl.BackgroundTransparency = 1
			lbl.TextXAlignment = Enum.TextXAlignment.Left
			lbl.Font = Enum.Font.GothamBold
			lbl.TextSize = 12
			lbl.TextColor3 = Color3.new(1, 1, 1)
			lbl.Text = string.format("%s (%ds left)", tostring(inv.name), tonumber(inv.expiresIn) or 0)
			lbl.Parent = row

			local acc = Instance.new("TextButton")
			acc.Position = UDim2.new(0.58, 0, 0.5, -13)
			acc.Size = UDim2.new(0.20, -4, 0, 26)
			acc.BackgroundColor3 = Color3.fromRGB(58, 178, 98)
			acc.Font = Enum.Font.GothamBlack
			acc.TextSize = 11
			acc.TextColor3 = Color3.new(1, 1, 1)
			acc.Text = "ACCEPT"
			acc.Parent = row
			styleCorner(acc, 5)
			acc.MouseButton1Click:Connect(function()
				Remotes.getEvent("AllyAction"):FireServer({ action = "Accept", targetUserId = inv.userId })
			end)

			local dec = Instance.new("TextButton")
			dec.Position = UDim2.new(0.79, 0, 0.5, -13)
			dec.Size = UDim2.new(0.19, -4, 0, 26)
			dec.BackgroundColor3 = Color3.fromRGB(168, 52, 62)
			dec.Font = Enum.Font.GothamBlack
			dec.TextSize = 11
			dec.TextColor3 = Color3.new(1, 1, 1)
			dec.Text = "DECLINE"
			dec.Parent = row
			styleCorner(dec, 5)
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
	aHdr.TextColor3 = Color3.fromRGB(118, 242, 162)
	aHdr.Text = string.format("CURRENT MUTUAL ALLIES (%d)", #allies)
	aHdr.Parent = sc

	if #allies == 0 then
		local empty = Instance.new("TextLabel")
		empty.Size = UDim2.new(1, -8, 0, 34)
		empty.BackgroundColor3 = Color3.fromRGB(22, 24, 34)
		empty.Font = Enum.Font.Gotham
		empty.TextSize = 12
		empty.TextColor3 = Color3.fromRGB(164, 172, 192)
		empty.Text = "No mutual allies yet. Invite a player below."
		empty.Parent = sc
		styleCorner(empty, 6)
	else
		for _, a in ipairs(allies) do
			allySet[a.userId] = true
			local row = Instance.new("Frame")
			row.Size = UDim2.new(1, -8, 0, 42)
			row.BackgroundColor3 = Color3.fromRGB(22, 36, 32)
			row.Parent = sc
			styleCorner(row, 6)
			styleStroke(row, Color3.fromRGB(82, 218, 138), 1.2)

			local distTxt = if (tonumber(a.distance) or -1) >= 0 then string.format("%d studs", a.distance) else "—"
			local lbl = Instance.new("TextLabel")
			lbl.Position = UDim2.fromOffset(10, 0)
			lbl.Size = UDim2.new(0.72, -12, 1, 0)
			lbl.BackgroundTransparency = 1
			lbl.TextXAlignment = Enum.TextXAlignment.Left
			lbl.Font = Enum.Font.GothamBold
			lbl.TextSize = 12
			lbl.TextColor3 = Color3.fromRGB(232, 248, 238)
			lbl.Text = string.format("%s · %s%s", tostring(a.name), distTxt, if selfDuo and (tonumber(a.distance) or 999) <= 180 then " · [+4% SELF]" else "")
			lbl.Parent = row

			local unally = Instance.new("TextButton")
			unally.Position = UDim2.new(0.76, 0, 0.5, -13)
			unally.Size = UDim2.new(0.22, -6, 0, 26)
			unally.BackgroundColor3 = Color3.fromRGB(168, 52, 62)
			unally.Font = Enum.Font.GothamBlack
			unally.TextSize = 11
			unally.TextColor3 = Color3.new(1, 1, 1)
			unally.Text = "UNALLY"
			unally.Parent = row
			styleCorner(unally, 5)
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
	nHdr.TextColor3 = Color3.fromRGB(245, 206, 98)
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
			row.Size = UDim2.new(1, -8, 0, 40)
			row.BackgroundColor3 = Color3.fromRGB(22, 24, 34)
			row.Parent = sc
			styleCorner(row, 6)

			local lbl = Instance.new("TextLabel")
			lbl.Position = UDim2.fromOffset(10, 0)
			lbl.Size = UDim2.new(0.72, -12, 1, 0)
			lbl.BackgroundTransparency = 1
			lbl.TextXAlignment = Enum.TextXAlignment.Left
			lbl.Font = Enum.Font.GothamBold
			lbl.TextSize = 12
			lbl.TextColor3 = Color3.new(1, 1, 1)
			lbl.Text = string.format("%s · %s", other.Name, distStr)
			lbl.Parent = row

			local invBtn = Instance.new("TextButton")
			invBtn.Position = UDim2.new(0.76, 0, 0.5, -13)
			invBtn.Size = UDim2.new(0.22, -6, 0, 26)
			invBtn.BackgroundColor3 = Color3.fromRGB(68, 152, 224)
			invBtn.Font = Enum.Font.GothamBlack
			invBtn.TextSize = 11
			invBtn.TextColor3 = Color3.new(1, 1, 1)
			invBtn.Text = "INVITE"
			invBtn.Parent = row
			styleCorner(invBtn, 5)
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
		modalSub.Text = "Stand within 25 studs of a Safe-Zone Trading Table (#0, #6, or unvaulted #21) to trade."
		local startBtn = Instance.new("TextButton")
		startBtn.Position = UDim2.fromOffset(10, 18)
		startBtn.Size = UDim2.new(1, -20, 0, 48)
		startBtn.BackgroundColor3 = Color3.fromRGB(58, 168, 112)
		startBtn.Font = Enum.Font.GothamBlack
		startBtn.TextSize = 14
		startBtn.TextColor3 = Color3.new(1, 1, 1)
		startBtn.Text = "START TRADE WITH NEAREST PLAYER AT TABLE"
		startBtn.Parent = modalContent
		styleCorner(startBtn, 8)
		styleStroke(startBtn, Color3.fromRGB(118, 242, 168), 1.5)
		startBtn.MouseButton1Click:Connect(function()
			myTradeOffer = {}
			Remotes.getEvent("TradeAction"):FireServer({ action = "Start" })
		end)
		return
	end

	local parityRatio = tonumber(t.parityRatio) or 0
	local parityPct = math.floor(parityRatio * 100 + 0.5)
	local parityOk = t.parityOk ~= false
	modalSub.Text = string.format("Trading with %s  ·  Value Diff: %d%% (%s)", tostring(t.partnerName or "Partner"), parityPct, if parityOk then "OK <= 40%" else "BLOCKED > 40%")

	-- 2-Column Offers
	local leftCol = Instance.new("Frame")
	leftCol.Size = UDim2.new(0.49, -4, 0.52, 0)
	leftCol.BackgroundColor3 = Color3.fromRGB(22, 26, 38)
	leftCol.Parent = modalContent
	styleCorner(leftCol, 8)
	styleStroke(leftCol, if t.myReady then Color3.fromRGB(98, 242, 152) else Color3.fromRGB(78, 92, 128), 1.5)

	local rightCol = Instance.new("Frame")
	rightCol.Position = UDim2.new(0.51, 4, 0, 0)
	rightCol.Size = UDim2.new(0.49, -4, 0.52, 0)
	rightCol.BackgroundColor3 = Color3.fromRGB(22, 26, 38)
	rightCol.Parent = modalContent
	styleCorner(rightCol, 8)
	styleStroke(rightCol, if t.theirReady then Color3.fromRGB(98, 242, 152) else Color3.fromRGB(78, 92, 128), 1.5)

	local function fillOfferList(parent: Frame, title: string, items: { string }, val: number, isMine: boolean)
		local hdr = Instance.new("TextLabel")
		hdr.Position = UDim2.fromOffset(8, 4)
		hdr.Size = UDim2.new(1, -16, 0, 22)
		hdr.BackgroundTransparency = 1
		hdr.TextXAlignment = Enum.TextXAlignment.Left
		hdr.Font = Enum.Font.GothamBlack
		hdr.TextSize = 11
		hdr.TextColor3 = Color3.fromRGB(245, 212, 102)
		hdr.Text = string.format("%s (%d/4) · %d V|", title, #items, val)
		hdr.Parent = parent

		for i, fid in ipairs(items) do
			local f = DevilFruitRegistry.get(fid)
			local label = if f then f.name else fid
			local itemBtn = Instance.new("TextButton")
			itemBtn.Position = UDim2.fromOffset(8, 28 + (i - 1) * 28)
			itemBtn.Size = UDim2.new(1, -16, 0, 24)
			itemBtn.BackgroundColor3 = Color3.fromRGB(34, 38, 56)
			itemBtn.Font = Enum.Font.GothamBold
			itemBtn.TextSize = 11
			itemBtn.TextColor3 = if f then f.color else Color3.new(1, 1, 1)
			itemBtn.Text = if isMine then (label .. "  [REMOVE]") else label
			itemBtn.Parent = parent
			styleCorner(itemBtn, 5)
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

	fillOfferList(leftCol, "YOUR OFFER" .. (if t.myReady then " [READY]" else ""), t.myOffer or {}, tonumber(t.myValue) or 0, true)
	fillOfferList(rightCol, "PARTNER OFFER" .. (if t.theirReady then " [READY]" else ""), t.theirOffer or {}, tonumber(t.theirValue) or 0, false)

	-- Live <= 40% Parity Meter
	local meterBg = Instance.new("Frame")
	meterBg.Position = UDim2.new(0, 0, 0.55, 0)
	meterBg.Size = UDim2.new(1, 0, 0, 22)
	meterBg.BackgroundColor3 = Color3.fromRGB(14, 16, 22)
	meterBg.Parent = modalContent
	styleCorner(meterBg, 5)
	styleStroke(meterBg, if parityOk then Color3.fromRGB(82, 228, 132) else Color3.fromRGB(238, 68, 72), 1.4)

	local meterFill = Instance.new("Frame")
	meterFill.Size = UDim2.fromScale(math.clamp(parityRatio / 0.40, 0, 1), 1)
	meterFill.BackgroundColor3 = if parityOk then Color3.fromRGB(58, 198, 108) else Color3.fromRGB(218, 56, 62)
	meterFill.BorderSizePixel = 0
	meterFill.Parent = meterBg
	styleCorner(meterFill, 4)

	local meterTxt = Instance.new("TextLabel")
	meterTxt.Size = UDim2.fromScale(1, 1)
	meterTxt.BackgroundTransparency = 1
	meterTxt.Font = Enum.Font.GothamBlack
	meterTxt.TextSize = 11
	meterTxt.TextColor3 = Color3.new(1, 1, 1)
	local cd = tonumber(t.countdown) or 0
	meterTxt.Text = if cd > 0 then string.format("LOCKING SWAP IN %ds...", cd) else string.format("PARITY: %d%% / 40%% MAX", parityPct)
	meterTxt.Parent = meterBg

	-- Fruit Storage Bag Picker
	local bagFrame = Instance.new("Frame")
	bagFrame.Position = UDim2.new(0, 0, 0.63, 0)
	bagFrame.Size = UDim2.new(1, 0, 0.22, 0)
	bagFrame.BackgroundTransparency = 1
	bagFrame.Parent = modalContent
	local bagScroll = makeScroller(bagFrame)

	if p and p.fruitStorageBag then
		for fid, qty in pairs(p.fruitStorageBag) do
			if qty > 0 then
				local f = DevilFruitRegistry.get(fid)
				local addBtn = Instance.new("TextButton")
				addBtn.Size = UDim2.new(1, -8, 0, 28)
				addBtn.BackgroundColor3 = Color3.fromRGB(36, 28, 52)
				addBtn.Font = Enum.Font.GothamBold
				addBtn.TextSize = 11
				addBtn.TextColor3 = if f then f.color else Color3.new(1, 1, 1)
				addBtn.Text = string.format("ADD: %s (x%d) — %d V|", if f then f.name else fid, qty, if f then f.veritPrice else 0)
				addBtn.Parent = bagScroll
				styleCorner(addBtn, 5)
				addBtn.MouseButton1Click:Connect(function()
					if #myTradeOffer < 4 then
						table.insert(myTradeOffer, fid)
						Remotes.getEvent("TradeAction"):FireServer({ action = "SetOffer", items = myTradeOffer })
					end
				end)
			end
		end
	end

	-- Ready/Confirm + Cancel Buttons
	local readyBtn = Instance.new("TextButton")
	readyBtn.Position = UDim2.new(0, 0, 0.88, 0)
	readyBtn.Size = UDim2.new(0.68, -4, 0, 34)
	readyBtn.BackgroundColor3 = if not parityOk then Color3.fromRGB(78, 52, 56) elseif t.myReady then Color3.fromRGB(52, 168, 92) else Color3.fromRGB(224, 174, 48)
	readyBtn.Font = Enum.Font.GothamBlack
	readyBtn.TextSize = 12
	readyBtn.TextColor3 = if not parityOk then Color3.fromRGB(196, 152, 156) elseif t.myReady then Color3.new(1, 1, 1) else Color3.fromRGB(16, 16, 22)
	readyBtn.Text = if not parityOk then "EXCEEDS 40% PARITY CAP" elseif cd > 0 then string.format("CONFIRMING (%ds)...", cd) elseif t.myReady then "READY (CLICK TO UNREADY)" else "READY / CONFIRM"
	readyBtn.AutoButtonColor = parityOk
	readyBtn.Parent = modalContent
	styleCorner(readyBtn, 6)
	readyBtn.MouseButton1Click:Connect(function()
		if not parityOk then return end
		Remotes.getEvent("TradeAction"):FireServer({ action = "ToggleReady" })
	end)

	local cancelBtn = Instance.new("TextButton")
	cancelBtn.Position = UDim2.new(0.70, 4, 0.88, 0)
	cancelBtn.Size = UDim2.new(0.30, -4, 0, 34)
	cancelBtn.BackgroundColor3 = Color3.fromRGB(168, 48, 58)
	cancelBtn.Font = Enum.Font.GothamBlack
	cancelBtn.TextSize = 12
	cancelBtn.TextColor3 = Color3.new(1, 1, 1)
	cancelBtn.Text = "CANCEL"
	cancelBtn.Parent = modalContent
	styleCorner(cancelBtn, 6)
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
		local idx = (meta and meta.islandIndex) or 1
		local isl = Islands.getByIndex(idx) or Islands.LIST[2]
		local tier = MobScalingFormula.getIslandCombatTier(isl.index, isl.minLevel, isl.maxLevel)
		modalTitle.Text = string.format("QUEST GIVER · #%d %s", isl.index, isl.name)
		modalSub.Text = "STRICT QUEST-ONLY VERITS (V|) & BOSS TAROTS (NO RAIDS)"

		local mobBtn = Instance.new("TextButton")
		mobBtn.Size = UDim2.new(1, -8, 0, 56)
		mobBtn.BackgroundColor3 = Color3.fromRGB(36, 48, 72)
		mobBtn.Font = Enum.Font.GothamBlack
		mobBtn.TextSize = 14
		mobBtn.TextColor3 = Color3.fromRGB(245, 212, 102)
		mobBtn.Text = string.format("MOB HUNT: Defeat 5 %s Raiders  ->  +%d V|  ·  +%d XP", isl.name, tier.questVeritsMob, tier.questXpMob)
		mobBtn.Parent = sc
		styleCorner(mobBtn, 8)
		mobBtn.MouseButton1Click:Connect(function()
			Remotes.getEvent("QuestAction"):FireServer({ action = "Accept", islandIndex = isl.index, kind = "Mob" })
			HudAndMenus.closeModal()
		end)

		local bossBtn = Instance.new("TextButton")
		bossBtn.Size = UDim2.new(1, -8, 0, 56)
		bossBtn.BackgroundColor3 = Color3.fromRGB(72, 32, 42)
		bossBtn.Font = Enum.Font.GothamBlack
		bossBtn.TextSize = 14
		bossBtn.TextColor3 = Color3.fromRGB(255, 198, 112)
		bossBtn.Text = string.format("BOSS BOUNTY: Defeat %s  ->  +%d V| · +%d Tarots · +%d Aura", isl.bossName or "Boss", tier.questVeritsBoss, tier.questTarotsBoss, tier.questAuraBoss)
		bossBtn.Parent = sc
		styleCorner(bossBtn, 8)
		bossBtn.MouseButton1Click:Connect(function()
			Remotes.getEvent("QuestAction"):FireServer({ action = "Accept", islandIndex = isl.index, kind = "Boss" })
			HudAndMenus.closeModal()
		end)

	elseif name == "BoatDealer" then
		local islId = (meta and meta.islandId) or "tingen_docks"
		modalTitle.Text = "6-TIER BOAT DEALER (VERITS V|)"
		modalSub.Text = "Launch a boat at the dock or open JourneyMap to sail across the 21 islands."
		for _, b in ipairs(Islands.BOAT_TIERS) do
			local btn = Instance.new("TextButton")
			btn.Size = UDim2.new(1, -8, 0, 46)
			btn.BackgroundColor3 = Color3.fromRGB(28, 42, 62)
			btn.Font = Enum.Font.GothamBlack
			btn.TextSize = 13
			btn.TextColor3 = Color3.fromRGB(232, 246, 255)
			btn.Text = string.format("%s  (%d s/s)  —  %s", b.name, b.speed, if b.veritPrice == 0 then "FREE" else (tostring(b.veritPrice) .. " V|"))
			btn.Parent = sc
			styleCorner(btn, 6)
			btn.MouseButton1Click:Connect(function()
				Remotes.getEvent("HarborAction"):FireServer({ action = "SpawnBoat", islandId = islId, boatId = b.id })
				HudAndMenus.closeModal()
			end)
		end

	elseif name == "SwordSeller" then
		local idx = (meta and meta.islandIndex) or 1
		modalTitle.Text = "SWORD SELLER & TINGEN HARBOR GRAPPLE"
		modalSub.Text = "All 9 Preserved Standard Weapons + Blox-Fruits Sword Catalog (Verits V|)"

		-- Single 100 V| Tingen Harbor Grapple on #0 and #1!
		if idx == 0 or idx == 1 then
			local gBtn = Instance.new("TextButton")
			gBtn.Size = UDim2.new(1, -8, 0, 50)
			gBtn.BackgroundColor3 = Color3.fromRGB(48, 56, 38)
			gBtn.Font = Enum.Font.GothamBlack
			gBtn.TextSize = 14
			gBtn.TextColor3 = TingenHarborGrapple.spoolAccentColor
			gBtn.Text = if p and p.ownedGrapple then "Tingen Harbor Grapple — OWNED (Slot 3)" else "BUY Tingen Harbor Grapple (Slot 3) — 100 V|"
			gBtn.Parent = sc
			styleCorner(gBtn, 7)
			gBtn.MouseButton1Click:Connect(function()
				Remotes.getEvent("WeaponAction"):FireServer({ action = "Buy", weaponId = TingenHarborGrapple.id })
			end)
		end

		for _, w in ipairs(WeaponsCatalog.getWeaponsByIsland(idx)) do
			local owned = p and p.ownedWeapons[w.id]
			local btn = Instance.new("TextButton")
			btn.Size = UDim2.new(1, -8, 0, 46)
			btn.BackgroundColor3 = Color3.fromRGB(30, 32, 46)
			btn.Font = Enum.Font.GothamBold
			btn.TextSize = 13
			btn.TextColor3 = Color3.new(1, 1, 1)
			btn.Text = string.format("[%s] %s (%d DMG) — %s", w.rarity, w.name, w.baseDamage, if owned then "OWNED" else (tostring(w.veritPrice) .. " V|"))
			btn.Parent = sc
			styleCorner(btn, 6)
			btn.MouseButton1Click:Connect(function()
				Remotes.getEvent("WeaponAction"):FireServer({ action = if owned then "Equip" else "Buy", weaponId = w.id })
			end)
		end

	elseif name == "FruitGacha" or name == "FruitTrader" then
		local lv = if p then p.level else 1
		local gCost = DevilFruitRegistry.getGachaVeritCost(lv)
		modalTitle.Text = "DEVIL FRUIT GACHA & SECOND-SEA AWAKENING PREVIEW"
		modalSub.Text = "108 Playable Fruits (Strict 1-Fruit Limit) · Odds: 55.3% / 27% / 14% / 3.2% / 0.5% Mythical (2x Prices)"

		local rollBtn = Instance.new("TextButton")
		rollBtn.Size = UDim2.new(1, -8, 0, 50)
		rollBtn.BackgroundColor3 = Color3.fromRGB(168, 72, 232)
		rollBtn.Font = Enum.Font.GothamBlack
		rollBtn.TextSize = 15
		rollBtn.TextColor3 = Color3.new(1, 1, 1)
		rollBtn.Text = string.format("ROLL RANDOM DEVIL FRUIT (%d V|)", gCost)
		rollBtn.Parent = sc
		styleCorner(rollBtn, 8)
		rollBtn.MouseButton1Click:Connect(function()
			Remotes.getEvent("FruitAction"):FireServer({ action = "RollGacha" })
		end)

		-- Preview Mythical & Legendary Prices + Locked Second-Sea Awakening Teaser
		for _, f in ipairs(DevilFruitRegistry.ALL) do
			if f.rarity == "Mythical" or f.rarity == "Legendary" then
				local row = Instance.new("TextLabel")
				row.Size = UDim2.new(1, -8, 0, 40)
				row.BackgroundColor3 = Color3.fromRGB(24, 24, 36)
				row.TextXAlignment = Enum.TextXAlignment.Left
				row.Font = Enum.Font.GothamBold
				row.TextSize = 12
				row.TextColor3 = f.color
				local tag = if f.secondSeaPreviewOnly then " [LOCKED SECOND-SEA PREVIEW]" else string.format(" · %d V| / %d R$", f.veritPrice, f.robuxPrice)
				row.Text = string.format("  %s [%s] %s%s  |  Awakened G: %s (Locked)", f.num, f.rarity, f.name, tag, f.moves.awakenedPreview.g)
				row.Parent = sc
				styleCorner(row, 6)
			end
		end

	elseif name == "Settings" then
		modalTitle.Text = "UX SETTINGS · MOBILE SCALE & FAST MODE"
		modalSub.Text = "Clean Blox-Fruits-style UI Scale (75% - 125%) & 8GB-RAM Fast Mode (Saved to Profile)"

		for _, pct in ipairs({ 75, 90, 100, 110, 125 }) do
			local b = Instance.new("TextButton")
			b.Size = UDim2.new(1, -8, 0, 40)
			b.BackgroundColor3 = if math.floor(mobileScale * 100 + 0.5) == pct then Color3.fromRGB(224, 174, 48) else Color3.fromRGB(32, 34, 48)
			b.Font = Enum.Font.GothamBlack
			b.TextSize = 13
			b.TextColor3 = Color3.new(1, 1, 1)
			b.Text = "UI Scale: " .. tostring(pct) .. "%"
			b.Parent = sc
			styleCorner(b, 6)
			b.MouseButton1Click:Connect(function()
				mobileScale = math.clamp(pct / 100, 0.75, 1.25)
				if uiScaleObj then uiScaleObj.Scale = mobileScale end
				Remotes.getEvent("FeatureAction"):FireServer({
					action = "SaveSettings",
					mobileUiScale = mobileScale,
					fastMode = fastMode,
				})
				renderStationModal("Settings", nil)
			end)
		end

		local fm = Instance.new("TextButton")
		fm.Size = UDim2.new(1, -8, 0, 42)
		fm.BackgroundColor3 = if fastMode then Color3.fromRGB(62, 162, 98) else Color3.fromRGB(52, 54, 70)
		fm.Font = Enum.Font.GothamBlack
		fm.TextSize = 13
		fm.TextColor3 = Color3.new(1, 1, 1)
		fm.Text = "Fast Mode (Low VFX for 8GB/Mobile): " .. (if fastMode then "ON" else "OFF")
		fm.Parent = sc
		styleCorner(fm, 6)
		fm.MouseButton1Click:Connect(function()
			fastMode = not fastMode
			Remotes.getEvent("FeatureAction"):FireServer({
				action = "SaveSettings",
				mobileUiScale = mobileScale,
				fastMode = fastMode,
			})
			renderStationModal("Settings", nil)
		end)

		local mt = Instance.new("TextButton")
		mt.Size = UDim2.new(1, -8, 0, 42)
		mt.BackgroundColor3 = if mobileCluster.Visible then Color3.fromRGB(68, 122, 212) else Color3.fromRGB(52, 54, 70)
		mt.Font = Enum.Font.GothamBlack
		mt.TextSize = 13
		mt.TextColor3 = Color3.new(1, 1, 1)
		mt.Text = "Studio Mobile Touch Controls Preview: " .. (if mobileCluster.Visible then "ON" else "OFF")
		mt.Parent = sc
		styleCorner(mt, 6)
		mt.MouseButton1Click:Connect(function()
			mobileCluster.Visible = not mobileCluster.Visible
			renderStationModal("Settings", nil)
		end)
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
		name = "Pathways"
	elseif name == "TitleSpecialist" then
		name = "Titles"
	end

	if activeModalName == name and modalBackdrop.Visible then
		HudAndMenus.closeModal()
		return
	end
	activeModalName = name
	activeModalMeta = meta
	modalBackdrop.Visible = true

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
		renderTradingTableModal()
	elseif name == "Powers" then
		clearChildren(modalContent)
		local sc = makeScroller(modalContent)
		local p: any = (latestState and latestState.profile) or {}
		local lin = AccessoriesAndPassives.getLineage(p.lineageId)
		local pas = AccessoriesAndPassives.getPassive(p.activePassiveId)
		local auraCol = AccessoriesAndPassives.getAuraColor(p.activeAuraColorId)
		modalTitle.Text = "POWERS, LINEAGE, AURA COLORS & DAILY STREAK"
		modalSub.Text = string.format("Lineage: %s | Passive: %s | Aura: %s | Controls: [Space x6] Geppo · [T] Flash-Step · [H] Conqueror Burst", lin.name, if pas then pas.name else "None", auraCol.name)

		local function addActionRow(text: string, bg: Color3, col: Color3, payload: { [string]: any })
			local btn = Instance.new("TextButton")
			btn.Size = UDim2.new(1, -8, 0, 44)
			btn.BackgroundColor3 = bg
			btn.Font = Enum.Font.GothamBold
			btn.TextSize = 13
			btn.TextColor3 = col
			btn.Text = text
			btn.Parent = sc
			styleCorner(btn, 6)
			styleStroke(btn, col, 1.3)
			btn.MouseButton1Click:Connect(function()
				Remotes.getEvent("FeatureAction"):FireServer(payload)
			end)
		end

		addActionRow("CLAIM 7-DAY DAILY LOGIN REWARD (Verits V| + Tarots)", Color3.fromRGB(28, 72, 48), Color3.fromRGB(118, 255, 168), { action = "ClaimDaily" })
		addActionRow("ROLL COMBAT PASSIVE (100 Tarots) — Current: " .. (if pas then (pas.name .. " — " .. pas.desc) else "None"), Color3.fromRGB(48, 32, 74), Color3.fromRGB(218, 168, 255), { action = "RollPassive" })
		addActionRow("ROLL LINEAGE / RACE (100 Tarots) — Current: " .. lin.name .. " (" .. lin.v1Desc .. ")", Color3.fromRGB(28, 48, 74), lin.color, { action = "RollLineage" })

		for _, cid in ipairs(AccessoriesAndPassives.AURA_COLOR_ORDER) do
			local cdef = AccessoriesAndPassives.AURA_COLORS[cid]
			addActionRow(string.format("BUSO AURA COLOR: %s (%d Tarots) — CLICK TO BUY/EQUIP", cdef.name, cdef.tarotCost), Color3.fromRGB(26, 28, 40), cdef.color, { action = "BuyAuraColor", colorId = cid })
		end
	else renderStationModal(name, meta) end
end

function HudAndMenus.closeModal()
	activeModalName = nil
	activeModalMeta = nil
	if modalBackdrop then modalBackdrop.Visible = false end
end

function HudAndMenus.isModalOpen(): boolean
	return modalBackdrop ~= nil and modalBackdrop.Visible
end

function HudAndMenus.isCrosshairEnabled(): boolean
	return crosshairEnabled
end

local function rebuildContextualSkills(slot: number, profile: any)
	clearChildren(skillStackFrame)
	local skills: { { key: string, label: string } } = {}

	if slot == 1 then
		skills = { { key = "Z", label = "Combo Strike" }, { key = "X", label = "Meteor Fist" }, { key = "C", label = "Gale Uppercut" } }
	elseif slot == 2 and profile.activeDevilFruitId then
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
		local path = PathwayRegistry.get(profile.activePathwayId)
		if path then
			skills = {
				{ key = "Z", label = path.sequences[9].moves.Z },
				{ key = "X", label = path.sequences[9].moves.X },
				{ key = "C", label = path.sequences[8].moves.C },
				{ key = "V", label = path.sequences[7].moves.V },
				{ key = "F", label = path.sequences[6].moves.F },
				{ key = "G", label = path.sequences[5].moves.G },
			}
		end
	end

	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 6)
	layout.Parent = skillStackFrame

	for _, sk in ipairs(skills) do
		local btn = Instance.new("TextButton")
		btn.Size = UDim2.new(1, 0, 0, 32)
		btn.BackgroundColor3 = Color3.fromRGB(22, 26, 38)
		btn.BackgroundTransparency = 0.14
		btn.Font = Enum.Font.GothamBlack
		btn.TextSize = 12
		btn.TextColor3 = Color3.fromRGB(246, 248, 255)
		btn.Text = string.format("[%s] %s", sk.key, sk.label)
		btn.Parent = skillStackFrame
		styleCorner(btn, 6)
		styleStroke(btn, Color3.fromRGB(98, 112, 148), 1.4)
		btn.MouseButton1Click:Connect(function()
			Remotes.getEvent("CombatAction"):FireServer({ action = "Skill", key = sk.key })
		end)
	end
end

function HudAndMenus.updateState(state: any)
	latestState = state
	if not screenGui or typeof(state) ~= "table" or typeof(state.profile) ~= "table" then return end
	local p = state.profile

	veritsLabel.Text = "V| " .. tostring(p.verits)
	tarotsLabel.Text = "T " .. tostring(p.tarots) .. " Tarots"
	auraLabel.Text = "Aura " .. tostring(p.aura)
	levelValueLabel.Text = tostring(p.level)

	local hp = tonumber(state.hp) or 100
	local maxHp = math.max(1, tonumber(state.maxHp) or 100)
	local en = tonumber(state.energy) or 100
	local maxEn = math.max(1, tonumber(state.maxEnergy) or 100)
	local xpNext = math.max(1, tonumber(state.xpForNext) or 80)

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
	local fruitName = if p.activeDevilFruitId and DevilFruitRegistry.get(p.activeDevilFruitId)
		then (DevilFruitRegistry.get(p.activeDevilFruitId) :: any).name
		else "No Fruit"
	local pathName = if p.activePathwayId and PathwayRegistry.get(p.activePathwayId)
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
				st.Color = if i == slot then Color3.fromRGB(248, 208, 72) else Color3.fromRGB(72, 78, 98)
				st.Thickness = if i == slot then 2.4 else 1.4
			end
		end
	end

	resonanceBadge.Visible = (state.dualTagResonance == true)
	rebuildContextualSkills(slot, p)

	-- Haki Side-Pills
	busoPill.Text = if state.busoActive then "[J] Aura/Buso: ON" else "[J] Aura/Buso: OFF"
	busoPill.BackgroundColor3 = if state.busoActive then Color3.fromRGB(118, 42, 186) else Color3.fromRGB(26, 28, 40)
	instinctPill.Text = string.format("[K] Instinct (%d/4)", tonumber(state.instinctDodges) or 0)
	instinctPill.BackgroundColor3 = if state.instinctActive then Color3.fromRGB(32, 132, 186) else Color3.fromRGB(26, 28, 40)

	-- Active Quest Tracker Card
	if p.activeQuest then
		questCard.Visible = true
		questText.Text = string.format("QUEST: %s (%d / %d)", p.activeQuest.targetName, p.activeQuest.progress, p.activeQuest.required)
	else
		questCard.Visible = false
	end

	if not settingsLoadedFromServer then
		settingsLoadedFromServer = true
		local srvScale = tonumber(state.mobileUiScale) or tonumber(p.mobileUiScale)
		if srvScale then
			mobileScale = math.clamp(srvScale, 0.75, 1.25)
			if uiScaleObj then uiScaleObj.Scale = mobileScale end
		end
		if typeof(state.fastMode) == "boolean" then
			fastMode = state.fastMode
		elseif typeof(p.fastMode) == "boolean" then
			fastMode = p.fastMode
		end
	end

	if mobileZoanBtn then
		local activeF = if p.activeDevilFruitId then DevilFruitRegistry.get(p.activeDevilFruitId) else nil
		mobileZoanBtn.Visible = (activeF ~= nil and activeF.family == "Zoan")
	end

	-- Live refresh open modal
	if modalBackdrop.Visible and activeModalName then
		if activeModalName == "Stats" then renderStatsModal()
		elseif activeModalName == "Items" then renderItemsModal()
		elseif activeModalName == "Pathways" then renderPathwayModal()
		elseif activeModalName == "Titles" then renderTitlesModal()
		elseif activeModalName == "JourneyMap" then renderJourneyMapModal()
		elseif activeModalName == "Allies" then renderAlliesModal()
		elseif activeModalName == "TradingTable" then renderTradingTableModal()
		end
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
	bossTitle.Text = string.format("%s · PHASE %d%s", tostring(payload.name or "BOSS"), tonumber(payload.phase) or 1, if payload.staggered then " [STAGGERED!]" else "")
	bossHpFill.Size = UDim2.fromScale(math.clamp(hp / maxHp, 0, 1), 1)
	bossHpText.Text = string.format("%d / %d", hp, maxHp)
end

local toastToken = 0
function HudAndMenus.showToast(text: string, color: Color3?)
	if not toastLabel then return end
	toastToken += 1
	local myToken = toastToken
	toastLabel.Text = text
	toastLabel.TextColor3 = color or Color3.fromRGB(245, 206, 98)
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
	fill.BackgroundColor3 = col
	fill.BorderSizePixel = 0
	fill.Parent = bg
	styleCorner(fill, 4)

	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.GothamBlack
	t.TextSize = 12
	t.TextColor3 = Color3.new(1, 1, 1)
	t.TextStrokeTransparency = 0.25
	t.Text = txt
	t.Parent = bg
	return fill, t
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
	screenGui.Parent = playerGui

	uiScaleObj = Instance.new("UIScale")
	uiScaleObj.Scale = 1.0
	uiScaleObj.Parent = screenGui

	-- Top Island Compass & 20-Day Clock
	islandBanner = Instance.new("TextLabel")
	islandBanner.Size = UDim2.fromOffset(360, 24)
	islandBanner.Position = UDim2.new(0.5, -180, 0, 4)
	islandBanner.BackgroundColor3 = Color3.fromRGB(14, 16, 24)
	islandBanner.BackgroundTransparency = 0.28
	islandBanner.Font = Enum.Font.GothamBlack
	islandBanner.TextSize = 13
	islandBanner.TextColor3 = Color3.fromRGB(245, 212, 102)
	islandBanner.Text = "#1 Tethered Docks of Tingen"
	islandBanner.Parent = screenGui
	styleCorner(islandBanner, 6)

	clockBanner = Instance.new("TextLabel")
	clockBanner.Size = UDim2.fromOffset(360, 18)
	clockBanner.Position = UDim2.new(0.5, -180, 0, 30)
	clockBanner.BackgroundTransparency = 1
	clockBanner.Font = Enum.Font.GothamBold
	clockBanner.TextSize = 11
	clockBanner.TextColor3 = Color3.fromRGB(196, 214, 238)
	clockBanner.TextStrokeTransparency = 0.3
	clockBanner.Text = "Day 0/20 (Daylight) | First Sea"
	clockBanner.Parent = screenGui

	-- Boss Bar (responsive)
	bossFrame = Instance.new("Frame")
	bossFrame.AnchorPoint = Vector2.new(0.5, 0)
	bossFrame.Size = UDim2.fromScale(0.62, 0.08)
	bossFrame.Position = UDim2.new(0.5, 0, 0, 52)
	bossFrame.BackgroundColor3 = Color3.fromRGB(16, 16, 24)
	bossFrame.Visible = false
	bossFrame.Parent = screenGui
	styleCorner(bossFrame, 8)
	styleStroke(bossFrame, Color3.fromRGB(245, 168, 52), 1.5)
	local bossSizeLimit = Instance.new("UISizeConstraint")
	bossSizeLimit.MinSize = Vector2.new(240, 40)
	bossSizeLimit.MaxSize = Vector2.new(460, 48)
	bossSizeLimit.Parent = bossFrame

	bossTitle = Instance.new("TextLabel")
	bossTitle.Size = UDim2.new(1, -12, 0, 18)
	bossTitle.Position = UDim2.fromOffset(6, 2)
	bossTitle.BackgroundTransparency = 1
	bossTitle.Font = Enum.Font.GothamBlack
	bossTitle.TextSize = 12
	bossTitle.TextColor3 = Color3.fromRGB(255, 212, 102)
	bossTitle.Text = "BOSS"
	bossTitle.Parent = bossFrame
	bossHpFill, bossHpText = makeBar(bossFrame, UDim2.fromOffset(8, 22), UDim2.new(1, -16, 0, 18), Color3.fromRGB(218, 48, 58), "100 / 100")

	toastLabel = Instance.new("TextLabel")
	toastLabel.AnchorPoint = Vector2.new(0.5, 0)
	toastLabel.Size = UDim2.fromScale(0.74, 0.05)
	toastLabel.Position = UDim2.new(0.5, 0, 0, 102)
	toastLabel.BackgroundColor3 = Color3.fromRGB(14, 15, 22)
	toastLabel.BackgroundTransparency = 0.2
	toastLabel.Font = Enum.Font.GothamBold
	toastLabel.TextSize = 13
	toastLabel.TextWrapped = true
	toastLabel.Visible = false
	toastLabel.Parent = screenGui
	styleCorner(toastLabel, 6)
	local toastSizeLimit = Instance.new("UISizeConstraint")
	toastSizeLimit.MinSize = Vector2.new(240, 28)
	toastSizeLimit.MaxSize = Vector2.new(540, 36)
	toastSizeLimit.Parent = toastLabel

	-- Center Green Crosshair (Blox-Fruits Aim Lock!)
	crosshairFrame = Instance.new("Frame")
	crosshairFrame.AnchorPoint = Vector2.new(0.5, 0.5)
	crosshairFrame.Position = UDim2.fromScale(0.5, 0.5)
	crosshairFrame.Size = UDim2.fromOffset(22, 22)
	crosshairFrame.BackgroundTransparency = 1
	crosshairFrame.Visible = false
	crosshairFrame.Parent = screenGui
	styleCorner(crosshairFrame, 11)
	styleStroke(crosshairFrame, Color3.fromRGB(68, 255, 118), 2.5)

	-- Left-Edge Currencies (Verits V|, Tarots, Aura), Quest Card & Collapsible Menu Drawer
	local leftCol = Instance.new("Frame")
	leftCol.Position = UDim2.fromOffset(14, 128)
	leftCol.Size = UDim2.fromOffset(210, 290)
	leftCol.BackgroundTransparency = 1
	leftCol.Parent = screenGui

	local currencyCard = Instance.new("Frame")
	currencyCard.Size = UDim2.fromOffset(180, 66)
	currencyCard.BackgroundColor3 = Color3.fromRGB(16, 18, 28)
	currencyCard.BackgroundTransparency = 0.2
	currencyCard.Parent = leftCol
	styleCorner(currencyCard, 6)
	styleStroke(currencyCard, Color3.fromRGB(64, 72, 96), 1.2)

	veritsLabel = Instance.new("TextLabel")
	veritsLabel.Position = UDim2.fromOffset(8, 4)
	veritsLabel.Size = UDim2.fromOffset(164, 20)
	veritsLabel.BackgroundTransparency = 1
	veritsLabel.TextXAlignment = Enum.TextXAlignment.Left
	veritsLabel.Font = Enum.Font.GothamBold
	veritsLabel.TextSize = 15
	veritsLabel.TextColor3 = Color3.fromRGB(82, 232, 112)
	veritsLabel.TextStrokeTransparency = 1
	veritsLabel.Text = "V| 250"
	veritsLabel.Parent = currencyCard

	tarotsLabel = Instance.new("TextLabel")
	tarotsLabel.Position = UDim2.fromOffset(8, 24)
	tarotsLabel.Size = UDim2.fromOffset(164, 19)
	tarotsLabel.BackgroundTransparency = 1
	tarotsLabel.TextXAlignment = Enum.TextXAlignment.Left
	tarotsLabel.Font = Enum.Font.GothamBold
	tarotsLabel.TextSize = 14
	tarotsLabel.TextColor3 = Color3.fromRGB(204, 150, 255)
	tarotsLabel.TextStrokeTransparency = 1
	tarotsLabel.Text = "T 0 Tarots"
	tarotsLabel.Parent = currencyCard

	auraLabel = Instance.new("TextLabel")
	auraLabel.Position = UDim2.fromOffset(8, 44)
	auraLabel.Size = UDim2.fromOffset(164, 18)
	auraLabel.BackgroundTransparency = 1
	auraLabel.TextXAlignment = Enum.TextXAlignment.Left
	auraLabel.Font = Enum.Font.GothamMedium
	auraLabel.TextSize = 12
	auraLabel.TextColor3 = Color3.fromRGB(248, 210, 108)
	auraLabel.TextStrokeTransparency = 1
	auraLabel.Text = "Aura 0"
	auraLabel.Parent = currencyCard

	local menuToggle = Instance.new("TextButton")
	menuToggle.Position = UDim2.fromOffset(0, 74)
	menuToggle.Size = UDim2.fromOffset(104, 28)
	menuToggle.BackgroundColor3 = Color3.fromRGB(216, 174, 34)
	menuToggle.Font = Enum.Font.GothamBold
	menuToggle.TextSize = 13
	menuToggle.TextColor3 = Color3.fromRGB(16, 16, 22)
	menuToggle.TextStrokeTransparency = 1
	menuToggle.Text = "Menu"
	menuToggle.Parent = leftCol
	styleCorner(menuToggle, 5)
	styleStroke(menuToggle, Color3.fromRGB(16, 16, 20), 1.5)

	menuDrawer = Instance.new("Frame")
	menuDrawer.Position = UDim2.fromOffset(0, 108)
	menuDrawer.Size = UDim2.fromOffset(208, 164)
	menuDrawer.BackgroundTransparency = 1
	menuDrawer.Visible = false
	menuDrawer.Parent = leftCol
	local drawerGrid = Instance.new("UIGridLayout")
	drawerGrid.CellSize = UDim2.fromOffset(100, 26)
	drawerGrid.CellPadding = UDim2.fromOffset(6, 6)
	drawerGrid.Parent = menuDrawer

	for _, item in ipairs({
		{ label = "Stats (9/Lv)", key = "Stats" },
		{ label = "Items / Bag", key = "Items" },
		{ label = "Pathway", key = "Pathways" },
		{ label = "Titles", key = "Titles" },
		{ label = "Powers/Daily", key = "Powers" },
		{ label = "Allies", key = "Allies" },
		{ label = "Codes", key = "Codes" },
		{ label = "JourneyMap", key = "JourneyMap" },
		{ label = "Settings", key = "Settings" },
	}) do
		local b = Instance.new("TextButton")
		b.BackgroundColor3 = Color3.fromRGB(32, 36, 52)
		b.Font = Enum.Font.GothamBlack
		b.TextSize = 11
		b.TextColor3 = Color3.fromRGB(246, 248, 255)
		b.Text = item.label
		b.Parent = menuDrawer
		styleCorner(b, 5)
		styleStroke(b, Color3.fromRGB(224, 178, 52), 1.3)
		b.MouseButton1Click:Connect(function()
			HudAndMenus.openModal(item.key)
		end)
	end

	menuToggle.MouseButton1Click:Connect(function()
		menuDrawerOpen = not menuDrawerOpen
		menuDrawer.Visible = menuDrawerOpen
	end)

	-- Compact Active Quest Card
	questCard = Instance.new("Frame")
	questCard.Position = UDim2.fromOffset(0, 278)
	questCard.Size = UDim2.fromOffset(210, 48)
	questCard.BackgroundColor3 = Color3.fromRGB(16, 20, 30)
	questCard.BackgroundTransparency = 0.15
	questCard.Visible = false
	questCard.Parent = leftCol
	styleCorner(questCard, 6)
	styleStroke(questCard, Color3.fromRGB(245, 206, 98), 1.4)

	questText = Instance.new("TextLabel")
	questText.Position = UDim2.fromOffset(6, 4)
	questText.Size = UDim2.new(1, -46, 1, -8)
	questText.BackgroundTransparency = 1
	questText.TextWrapped = true
	questText.TextXAlignment = Enum.TextXAlignment.Left
	questText.Font = Enum.Font.GothamBold
	questText.TextSize = 11
	questText.TextColor3 = Color3.fromRGB(252, 232, 148)
	questText.Text = ""
	questText.Parent = questCard

	local ab = Instance.new("TextButton")
	ab.Position = UDim2.new(1, -36, 0.5, -12)
	ab.Size = UDim2.fromOffset(30, 24)
	ab.BackgroundColor3 = Color3.fromRGB(168, 46, 54)
	ab.Font = Enum.Font.GothamBlack
	ab.TextSize = 12
	ab.TextColor3 = Color3.new(1, 1, 1)
	ab.Text = "X"
	ab.Parent = questCard
	styleCorner(ab, 4)
	ab.MouseButton1Click:Connect(function()
		Remotes.getEvent("QuestAction"):FireServer({ action = "Abandon" })
	end)

	-- Bottom-Center 4-Slot Hotbar + Stacked HP / Energy / XP / Mastery Bars (Responsive)
	local bottomCenter = Instance.new("Frame")
	bottomCenter.AnchorPoint = Vector2.new(0.5, 1)
	bottomCenter.Position = UDim2.new(0.5, 0, 1, -10)
	bottomCenter.Size = UDim2.fromScale(0.72, 0.16)
	bottomCenter.BackgroundTransparency = 1
	bottomCenter.Parent = screenGui
	local bcLimit = Instance.new("UISizeConstraint")
	bcLimit.MinSize = Vector2.new(300, 92)
	bcLimit.MaxSize = Vector2.new(540, 120)
	bcLimit.Parent = bottomCenter

	resonanceBadge = Instance.new("TextLabel")
	resonanceBadge.AnchorPoint = Vector2.new(0.5, 1)
	resonanceBadge.Position = UDim2.new(0.5, 0, 0, -4)
	resonanceBadge.Size = UDim2.fromOffset(220, 18)
	resonanceBadge.BackgroundColor3 = Color3.fromRGB(24, 52, 58)
	resonanceBadge.Font = Enum.Font.GothamBlack
	resonanceBadge.TextSize = 11
	resonanceBadge.TextColor3 = Color3.fromRGB(0, 245, 212)
	resonanceBadge.Text = "[DUAL-TAG RESONANCE +5%]"
	resonanceBadge.Visible = false
	resonanceBadge.Parent = bottomCenter
	styleCorner(resonanceBadge, 4)

	hpFill, hpText           = makeBar(bottomCenter, UDim2.new(0.12, 0, 0, 0),  UDim2.new(0.43, 0, 0, 20), Color3.fromRGB(48, 204, 62), "Health 100 / 100")
	energyFill, energyText   = makeBar(bottomCenter, UDim2.new(0.56, 0, 0, 0),  UDim2.new(0.44, 0, 0, 20), Color3.fromRGB(28, 206, 245), "Energy 100 / 100")
	xpFill, xpText           = makeBar(bottomCenter, UDim2.new(0.12, 0, 0, 24), UDim2.new(0.43, 0, 0, 15), Color3.fromRGB(156, 72, 242), "XP 0 / 80")
	masteryFill, masteryText = makeBar(bottomCenter, UDim2.new(0.56, 0, 0, 24), UDim2.new(0.44, 0, 0, 15), Color3.fromRGB(238, 178, 42), "Mastery Lv 1")

	-- Diamond Level Badge
	local diamond = Instance.new("Frame")
	diamond.AnchorPoint = Vector2.new(0.5, 0.5)
	diamond.Position = UDim2.fromOffset(28, 20)
	diamond.Size = UDim2.fromOffset(42, 42)
	diamond.Rotation = 45
	diamond.BackgroundColor3 = Color3.fromRGB(96, 108, 128)
	diamond.ZIndex = 4
	diamond.Parent = bottomCenter
	styleStroke(diamond, Color3.fromRGB(14, 16, 24), 2.5)

	levelValueLabel = Instance.new("TextLabel")
	levelValueLabel.Position = UDim2.fromOffset(6, 4)
	levelValueLabel.Size = UDim2.fromOffset(44, 32)
	levelValueLabel.BackgroundTransparency = 1
	levelValueLabel.Font = Enum.Font.GothamBlack
	levelValueLabel.TextSize = 18
	levelValueLabel.TextColor3 = Color3.new(1, 1, 1)
	levelValueLabel.Text = "1"
	levelValueLabel.ZIndex = 5
	levelValueLabel.Parent = bottomCenter

	-- 4-Slot Isolated Hotbar Row (NO Slot 5!)
	local hotbarRow = Instance.new("Frame")
	hotbarRow.Position = UDim2.fromOffset(0, 48)
	hotbarRow.Size = UDim2.new(1, 0, 0, 62)
	hotbarRow.BackgroundTransparency = 1
	hotbarRow.Parent = bottomCenter
	local hbLayout = Instance.new("UIListLayout")
	hbLayout.FillDirection = Enum.FillDirection.Horizontal
	hbLayout.Padding = UDim.new(0, 8)
	hbLayout.Parent = hotbarRow

	hotbarButtons = {}
	for i = 1, 4 do
		local b = Instance.new("TextButton")
		b.Size = UDim2.new(0.25, -6, 1, 0)
		b.BackgroundColor3 = Color3.fromRGB(18, 20, 30)
		b.TextWrapped = true
		b.Font = Enum.Font.GothamBlack
		b.TextSize = 12
		b.TextColor3 = Color3.fromRGB(246, 248, 255)
		b.Text = "[" .. tostring(i) .. "]"
		b.Parent = hotbarRow
		styleCorner(b, 8)
		styleStroke(b, Color3.fromRGB(72, 78, 98), 1.5)
		b.MouseButton1Click:Connect(function()
			Remotes.getEvent("CombatAction"):FireServer({ action = "SelectHotbar", slot = i })
		end)
		hotbarButtons[i] = b
	end

	-- Right-Side Haki Toggle Pills + Green Crosshair Toggle + Contextual Skill Stack
	local rightTop = Instance.new("Frame")
	rightTop.Position = UDim2.new(1, -214, 0, 64)
	rightTop.Size = UDim2.fromOffset(202, 72)
	rightTop.BackgroundTransparency = 1
	rightTop.Parent = screenGui

	busoPill = Instance.new("TextButton")
	busoPill.Size = UDim2.fromOffset(200, 26)
	busoPill.BackgroundColor3 = Color3.fromRGB(26, 28, 40)
	busoPill.Font = Enum.Font.GothamBlack
	busoPill.TextSize = 11
	busoPill.TextColor3 = Color3.new(1, 1, 1)
	busoPill.Text = "[J] Aura/Buso: OFF"
	busoPill.Parent = rightTop
	styleCorner(busoPill, 13)
	styleStroke(busoPill, Color3.fromRGB(168, 92, 245), 1.4)
	busoPill.MouseButton1Click:Connect(function()
		Remotes.getEvent("CombatAction"):FireServer({ action = "ToggleBuso" })
	end)

	instinctPill = Instance.new("TextButton")
	instinctPill.Position = UDim2.fromOffset(0, 32)
	instinctPill.Size = UDim2.fromOffset(132, 26)
	instinctPill.BackgroundColor3 = Color3.fromRGB(26, 28, 40)
	instinctPill.Font = Enum.Font.GothamBlack
	instinctPill.TextSize = 11
	instinctPill.TextColor3 = Color3.new(1, 1, 1)
	instinctPill.Text = "[K] Instinct (4/4)"
	instinctPill.Parent = rightTop
	styleCorner(instinctPill, 13)
	styleStroke(instinctPill, Color3.fromRGB(82, 204, 255), 1.4)
	instinctPill.MouseButton1Click:Connect(function()
		Remotes.getEvent("CombatAction"):FireServer({ action = "ToggleInstinct" })
	end)

	local aimBtn = Instance.new("TextButton")
	aimBtn.Position = UDim2.fromOffset(138, 32)
	aimBtn.Size = UDim2.fromOffset(62, 26)
	aimBtn.BackgroundColor3 = Color3.fromRGB(28, 48, 34)
	aimBtn.Font = Enum.Font.GothamBlack
	aimBtn.TextSize = 11
	aimBtn.TextColor3 = Color3.fromRGB(98, 255, 138)
	aimBtn.Text = "AIM"
	aimBtn.Parent = rightTop
	styleCorner(aimBtn, 13)
	styleStroke(aimBtn, Color3.fromRGB(68, 232, 118), 1.4)
	aimBtn.MouseButton1Click:Connect(function()
		crosshairEnabled = not crosshairEnabled
		crosshairFrame.Visible = crosshairEnabled
	end)

	skillStackFrame = Instance.new("Frame")
	skillStackFrame.Position = UDim2.new(1, -214, 0, 144)
	skillStackFrame.Size = UDim2.fromOffset(202, 240)
	skillStackFrame.BackgroundTransparency = 1
	skillStackFrame.Parent = screenGui

	-- Bottom-Right Mobile Ergonomic Thumb Cluster (Dash Q, Parry R, Sprint Toggle, Flash-Step T, Zoan Form)
	mobileCluster = Instance.new("Frame")
	mobileCluster.Position = UDim2.new(1, -196, 1, -196)
	mobileCluster.Size = UDim2.fromOffset(186, 184)
	mobileCluster.BackgroundTransparency = 1
	mobileCluster.Visible = UserInputService.TouchEnabled
	mobileCluster.Parent = screenGui

	local function makeCircleBtn(txt: string, x: number, y: number, col: Color3): TextButton
		local b = Instance.new("TextButton")
		b.Position = UDim2.fromOffset(x, y)
		b.Size = UDim2.fromOffset(54, 54)
		b.BackgroundColor3 = col
		b.Font = Enum.Font.GothamBlack
		b.TextSize = 10
		b.TextColor3 = Color3.new(1, 1, 1)
		b.Text = txt
		b.Parent = mobileCluster
		styleCorner(b, 27)
		styleStroke(b, Color3.fromRGB(16, 16, 24), 2)
		return b
	end

	local dashBtn = makeCircleBtn("DASH\n[Q]", 0, 114, Color3.fromRGB(48, 148, 218))
	dashBtn.MouseButton1Click:Connect(function()
		Remotes.getEvent("CombatAction"):FireServer({ action = "Dodge" })
	end)

	local parryBtn = makeCircleBtn("PARRY\n[R]", 64, 62, Color3.fromRGB(224, 174, 48))
	parryBtn.MouseButton1Click:Connect(function()
		Remotes.getEvent("CombatAction"):FireServer({ action = "Parry" })
	end)

	local sprintBtn = makeCircleBtn("SPRINT:\nOFF", 124, 114, Color3.fromRGB(58, 128, 86))
	mobileSprintBtn = sprintBtn
	sprintBtn.MouseButton1Click:Connect(function()
		mobileSprintOn = not mobileSprintOn
		sprintBtn.Text = if mobileSprintOn then "SPRINT:\nON" else "SPRINT:\nOFF"
		sprintBtn.BackgroundColor3 = if mobileSprintOn then Color3.fromRGB(68, 208, 112) else Color3.fromRGB(58, 128, 86)
		Remotes.getEvent("CombatAction"):FireServer({ action = if mobileSprintOn then "SprintStart" else "SprintStop" })
	end)

	local flashBtn = makeCircleBtn("FLASH\n[T]", 124, 46, Color3.fromRGB(132, 78, 224))
	flashBtn.MouseButton1Click:Connect(function()
		local ch = player.Character
		local hrp = if ch then ch:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		local cam = workspace.CurrentCamera
		if hrp and cam then
			local targetPos = hrp.Position + cam.CFrame.LookVector * 65
			Remotes.getEvent("FeatureAction"):FireServer({ action = "FlashStep", targetPos = targetPos })
		end
	end)

	local zoanBtn = makeCircleBtn("ZOAN\nFORM", 0, 46, Color3.fromRGB(218, 98, 42))
	zoanBtn.Visible = false
	mobileZoanBtn = zoanBtn
	zoanBtn.MouseButton1Click:Connect(function()
		zoanFormOn = not zoanFormOn
		zoanBtn.BackgroundColor3 = if zoanFormOn then Color3.fromRGB(248, 152, 42) else Color3.fromRGB(218, 98, 42)
		Remotes.getEvent("CombatAction"):FireServer({ action = "ToggleZoan" })
	end)

	-- Shared Center Modal Window (Responsive)
	modalBackdrop = Instance.new("Frame")
	modalBackdrop.Size = UDim2.fromScale(1, 1)
	modalBackdrop.BackgroundColor3 = Color3.fromRGB(6, 8, 14)
	modalBackdrop.BackgroundTransparency = 0.42
	modalBackdrop.Visible = false
	modalBackdrop.ZIndex = 20
	modalBackdrop.Parent = screenGui

	modalFrame = Instance.new("Frame")
	modalFrame.AnchorPoint = Vector2.new(0.5, 0.5)
	modalFrame.Position = UDim2.fromScale(0.5, 0.5)
	modalFrame.Size = UDim2.fromScale(0.86, 0.80)
	modalFrame.BackgroundColor3 = Color3.fromRGB(16, 18, 26)
	modalFrame.ZIndex = 21
	modalFrame.Parent = modalBackdrop
	styleCorner(modalFrame, 12)
	styleStroke(modalFrame, Color3.fromRGB(238, 194, 78), 2)
	local modalSizeConstraint = Instance.new("UISizeConstraint")
	modalSizeConstraint.MinSize = Vector2.new(320, 260)
	modalSizeConstraint.MaxSize = Vector2.new(820, 520)
	modalSizeConstraint.Parent = modalFrame
	local modalAspect = Instance.new("UIAspectRatioConstraint")
	modalAspect.AspectRatio = 1.59
	modalAspect.DominantAxis = Enum.DominantAxis.Width
	modalAspect.AspectType = Enum.AspectType.FitWithinMaxSize
	modalAspect.Parent = modalFrame

	modalTitle = Instance.new("TextLabel")
	modalTitle.Position = UDim2.fromOffset(16, 10)
	modalTitle.Size = UDim2.new(1, -66, 0, 26)
	modalTitle.BackgroundTransparency = 1
	modalTitle.TextXAlignment = Enum.TextXAlignment.Left
	modalTitle.Font = Enum.Font.GothamBlack
	modalTitle.TextSize = 17
	modalTitle.TextColor3 = Color3.fromRGB(252, 218, 108)
	modalTitle.ZIndex = 22
	modalTitle.Parent = modalFrame

	modalSub = Instance.new("TextLabel")
	modalSub.Position = UDim2.fromOffset(16, 38)
	modalSub.Size = UDim2.new(1, -32, 0, 20)
	modalSub.BackgroundTransparency = 1
	modalSub.TextXAlignment = Enum.TextXAlignment.Left
	modalSub.Font = Enum.Font.GothamBold
	modalSub.TextSize = 11
	modalSub.TextColor3 = Color3.fromRGB(196, 204, 224)
	modalSub.ZIndex = 22
	modalSub.Parent = modalFrame

	local closeBtn = Instance.new("TextButton")
	closeBtn.Size = UDim2.fromOffset(32, 32)
	closeBtn.Position = UDim2.new(1, -42, 0, 10)
	closeBtn.BackgroundColor3 = Color3.fromRGB(178, 48, 58)
	closeBtn.Font = Enum.Font.GothamBlack
	closeBtn.TextSize = 16
	closeBtn.TextColor3 = Color3.new(1, 1, 1)
	closeBtn.Text = "X"
	closeBtn.ZIndex = 22
	closeBtn.Parent = modalFrame
	styleCorner(closeBtn, 6)
	closeBtn.MouseButton1Click:Connect(HudAndMenus.closeModal)

	modalContent = Instance.new("Frame")
	modalContent.Position = UDim2.fromOffset(14, 66)
	modalContent.Size = UDim2.new(1, -28, 1, -80)
	modalContent.BackgroundTransparency = 1
	modalContent.ZIndex = 22
	modalContent.Parent = modalFrame

	-- Listen for live AllySync & TradeSync updates
	Remotes.getEvent("AllySync").OnClientEvent:Connect(function(payload: any)
		if typeof(payload) == "table" then
			latestAllySync = payload
			if modalBackdrop.Visible and activeModalName == "Allies" then
				renderAlliesModal()
			end
		end
	end)

	Remotes.getEvent("TradeSync").OnClientEvent:Connect(function(payload: any)
		if typeof(payload) == "table" then
			latestTradeSync = payload
			if not payload.active then
				myTradeOffer = {}
			elseif typeof(payload.myOffer) == "table" then
				myTradeOffer = payload.myOffer
			end
			if modalBackdrop.Visible and activeModalName == "TradingTable" then
				renderTradingTableModal()
			elseif payload.active and not modalBackdrop.Visible then
				HudAndMenus.openModal("TradingTable")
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
				islandBanner.Text = string.format("#%d %s (Lv %d-%d)", isl.index, isl.name, isl.minLevel, isl.maxLevel)
				islandBanner.TextColor3 = isl.accentColor
			end
		end
	end)
end

return HudAndMenus
