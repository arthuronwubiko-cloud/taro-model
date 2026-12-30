--!strict
-- Unified Vendor, Shop, Gacha, Forge, Style Trainer, Race/Relics, Sea 2 Gate, Powers & Dev Arsenal Modals
-- Preserves RollHerbBtn, VirtualizedHerbsScroller (20-row window), BuyMarketRelic / marketTarotPrice /
-- BossOrMarket, LearnFlashStepBtn, RollRaceBtn, OrnamentToggleBtn, harbor_street_brawling, BoundRelicRegistry.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local AccessoriesAndPassives = require(Shared:WaitForChild("AccessoriesAndPassives"))
local BoundRelicRegistry = require(Shared:WaitForChild("BoundRelicRegistry"))
local CombatStyleRegistry = require(Shared:WaitForChild("CombatStyleRegistry"))
local DevArsenalConfig = require(Shared:WaitForChild("DevArsenalConfig"))
local HarborGrappleConfig = require(Shared:WaitForChild("HarborGrappleConfig"))
local Herbs = Shared:WaitForChild("Herbs")
local SpiritHerbRegistry = require(Herbs:WaitForChild("SpiritHerbRegistry"))
local MasteryConfig = require(Shared:WaitForChild("MasteryConfig"))
local ProfileSchema = require(Shared:WaitForChild("ProfileSchema"))
local RaceRegistry = require(Shared:WaitForChild("RaceRegistry"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local WeaponsCatalog = require(Shared:WaitForChild("WeaponsCatalog"))
local TarosStyleSheet = require(script.Parent.Parent:WaitForChild("TarosStyleSheet"))

local MarketShopTabUI = {}

-- Deterministic 4-hour LCG Spirit Herb stock fallback (synced with os.time() 4h window)
local function getFourHourHerbStock(): { any }
	local playable = SpiritHerbRegistry.PLAYABLE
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
		local f = playable[(seed % #playable) + 1]
		if f and not seen[f.id] then
			seen[f.id] = true
			table.insert(picked, f)
		end
	end
	return picked
end

local function makeCardText(ctx: any, parent: Instance, pos: UDim2, size: UDim2, text: string, textSize: number, className: string, colorOverride: Color3?, wrapped: boolean?): TextLabel
	local lbl = Instance.new("TextLabel")
	lbl.Position = pos
	lbl.Size = size
	lbl.BackgroundTransparency = 1
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.TextTruncate = Enum.TextTruncate.AtEnd
	lbl.TextWrapped = wrapped == true
	lbl.TextSize = textSize
	lbl.TextStrokeTransparency = 1
	lbl.Text = text
	lbl.Parent = parent
	ctx.tag(lbl, className)
	if colorOverride then
		local setInk = TarosStyleSheet and TarosStyleSheet.setSemanticInk
		if setInk then
			setInk(lbl, ctx.clampMatteInk(colorOverride))
		else
			lbl.TextColor3 = ctx.clampMatteInk(colorOverride)
		end
	end
	return lbl
end

local function makeRightBtn(ctx: any, parent: Instance, text: string, width: number, className: string, strokeCol: Color3, onClick: (() -> ())?): TextButton
	local b = Instance.new("TextButton")
	b.Position = UDim2.new(1, -(width + 8), 0.5, -22)
	b.Size = UDim2.fromOffset(width, 44)
	b.TextSize = 11
	b.TextWrapped = true
	b.TextStrokeTransparency = 1
	b.Text = text
	b.Parent = parent
	ctx.styleCorner(b, 5)
	ctx.styleStroke(b, ctx.clampMatteInk(strokeCol), 1.1)
	ctx.tag(b, className)
	if onClick then b.MouseButton1Click:Connect(onClick) end
	return b
end

function MarketShopTabUI.renderPowers(ctx: any)
	local refs = ctx.getModalRefs()
	local modalContent = refs.modalContent
	ctx.clearChildren(modalContent)
	local sc = ctx.makeScroller(modalContent)
	local state = ctx.getLatestState()
	local p: any = (state and state.profile) or {}
	local race = RaceRegistry.get(p.raceId or p.lineageId)
	local pas = AccessoriesAndPassives.getPassive(p.activePassiveId)
	local auraCol = AccessoriesAndPassives.getAuraColor(p.activeAuraColorId)

	refs.modalTitle.Text = "POWERS, 8 RACES, AURA COLORS & DAILY STREAK"
	refs.modalSub.Text = string.format("Race: %s | Passive: %s | Aura: %s | [B] BLOCK · [Y] Beast · [Space x6] Air Step · [T] Flash-Step · [H] Conqueror", race.name, if pas then pas.name else "None", auraCol.name)

	local function addActionRow(text: string, col: Color3, payload: { [string]: any })
		local btn = ctx.addButton(sc, text, 44, "TarosButton", function() Remotes.getEvent("FeatureAction"):FireServer(payload) end, nil, col)
		local okMod, mod = pcall(function() return script and script.Parent and script.Parent.Parent and script.Parent.Parent:FindFirstChild("TarosStyleSheet") end)
		if okMod and mod then
			local ok, ss = pcall(require, mod)
			if ok and ss and type(ss.setSemanticInk) == "function" then pcall(ss.setSemanticInk, btn, ctx.clampMatteInk(col)) end
		end
	end

	addActionRow("CLAIM 7-DAY DAILY LOGIN REWARD (Verits V| + Tarots)", Color3.fromRGB(118, 214, 162), { action = "ClaimDaily" })
	addActionRow("ROLL COMBAT PASSIVE (100 Tarots) — Current: " .. (if pas then (pas.name .. " — " .. pas.desc) else "None"), Color3.fromRGB(198, 162, 216), { action = "RollPassive" })
	addActionRow(string.format("ROLL RACE — 150 Tarots (8 Races) — Current: %s (%s)", race.name, race.v1Desc), race.color, { action = "RollLineage" })

	ctx.addButton(sc, "OPEN RACES & BOUND RELICS (8 RACES · 12 RELICS)", 44, "TarosButtonPrimary", function() ctx.openModal("RaceAndArtifacts") end, nil, Color3.fromRGB(168, 128, 212))

	for _, cid in ipairs(AccessoriesAndPassives.AURA_COLOR_ORDER) do
		local cdef = AccessoriesAndPassives.AURA_COLORS[cid]
		addActionRow(string.format("ARMORING AURA COLOR: %s (%d Tarots) — CLICK TO BUY/EQUIP", cdef.name, cdef.tarotCost), cdef.color, { action = "BuyAuraColor", colorId = cid })
	end
end

function MarketShopTabUI.renderDevArsenal(ctx: any, sc: ScrollingFrame)
	local refs = ctx.getModalRefs()
	if not ctx.isAuthDev() then
		refs.modalTitle.Text = "ACCESS DENIED"
		refs.modalSub.Text = "Requires Server AdminWhitelist LeadDev/Owner authorization."
		return
	end
	local state = ctx.getLatestState()
	local p = state and state.profile
	local devSnap = ctx.getLatestDevArsenal()
	local flags = (devSnap and devSnap.devFlags) or (state and state.devFlags) or DevArsenalConfig.createDefaultDevFlags()
	local shinmeiOn = DevArsenalConfig.isDeveloperFruit(p and p.activeHerbId)
	local dpOn = DevArsenalConfig.isDeveloperPathway(p and p.activePathwayId)

	refs.modalTitle.Text = "DEVELOPER ARSENAL · SHINMEI & PATHWAY #31"
	refs.modalSub.Text = string.format("Rank: %d · Zero '/' chat commands · Server-verified AdminWhitelist RBAC", (p and p.pathwayRank) or 9)

	local function addDev(text: string, strokeCol: Color3, actionTbl: { [string]: any })
		ctx.addButton(sc, text, 44, "TarosButton", function() Remotes.getEvent("AdminAction"):FireServer(actionTbl) end, nil, strokeCol)
	end

	local gold = Color3.fromRGB(217, 206, 174)
	addDev(if shinmeiOn then "UNEQUIP SHINMEI FRUIT (Restore Archived Fruit)" else "EQUIP SHINMEI FRUIT [Slot 2]", gold, { action = "EquipShinmei" })
	addDev(if dpOn then "UNEQUIP PATHWAY #31 (Restore Archived Pathway)" else "EQUIP PATHWAY #31: CROWN OF THE SKY (Rank 0)", Color3.fromRGB(143, 123, 168), { action = "EquipDevPathway" })
	addDev("SET RANK -> 0 (TRUE DEITY · 2.00x PASSIVE)", gold, { action = "SetRank", rank = 0 })
	addDev("SET RANK -> 7 (FIRST SEA APEX TEST)", Color3.fromRGB(138, 178, 212), { action = "SetRank", rank = 7 })
	addDev("RELEASE SHINMEI STASIS ON SELF", Color3.fromRGB(128, 212, 164), { action = "ReleaseStun" })
	addDev("M1 MODE: " .. (if flags.m1OneShot then "TRUE ONE-SHOT [ON]" else "1 HP INSPECT [SAFE DEFAULT]"), gold, { action = "SetDevFlags", flags = { m1OneShot = not flags.m1OneShot } })
	addDev("SEQ 0 PRESENCE SUPPRESSION: " .. (if flags.seq0Suppression then "ON" else "OFF (DEFAULT)"), Color3.fromRGB(168, 146, 208), { action = "SetDevFlags", flags = { seq0Suppression = not flags.seq0Suppression } })
	local simOn = flags.simulatePlayerCooldowns == true
	addDev("SIMULATE NORMAL PLAYER COOLDOWNS: " .. (if simOn then "ON (QA TEST)" else "OFF (DEFAULT: 0.0s DEV EXEMPT)"), Color3.fromRGB(118, 188, 214), { action = "SetDevCooldownSim", enabled = not simOn })
	addDev("INFINITE BLUE ENERGY: " .. (if flags.infiniteEnergy then "ON" else "OFF"), Color3.fromRGB(88, 198, 216), { action = "SetDevFlags", flags = { infiniteEnergy = not flags.infiniteEnergy } })
	addDev("CELESTIAL FLIGHT PHASE (NOCLIP): " .. (if flags.flightPhase then "ON" else "OFF"), Color3.fromRGB(217, 198, 112), { action = "SetDevFlags", flags = { flightPhase = not flags.flightPhase } })
end

function MarketShopTabUI.renderSwordSeller(ctx: any, sc: ScrollingFrame, meta: any)
	local refs = ctx.getModalRefs()
	local state = ctx.getLatestState()
	local p = state and state.profile
	local idx = (meta and meta.islandIndex) or 1

	refs.modalTitle.Text = "SWORD SELLER & HARBOR GRAPPLE"
	refs.modalSub.Text = "39 Slot [3] Weapons & Guns + 100 V| Harbor Grapple (Verits V| & Tarots 𝕋)"

	if idx == 0 or idx == 1 then
		local gBtn = ctx.addButton(
			sc,
			if p and p.ownedGrapple then "Harbor Grapple — OWNED (Slot 3)" else "BUY Harbor Grapple (Slot 3) — 100 V|",
			50,
			if p and p.ownedGrapple then "TarosPanelAlt" else "TarosButtonPrimary",
			function() Remotes.getEvent("WeaponAction"):FireServer({ action = "Buy", weaponId = HarborGrappleConfig.id }) end,
			nil,
			HarborGrappleConfig.spoolAccentColor
		)
		gBtn.Name = "BuyHarborGrappleBtn"
		gBtn.TextColor3 = ctx.clampMatteInk(HarborGrappleConfig.spoolAccentColor)
	end

	for _, w in ipairs(WeaponsCatalog.getWeaponsByIsland(idx)) do
		local owned = p and p.ownedWeapons[w.id]
		local wTarots = w.tarotPrice or 0
		local wPriceStr = if owned then "OWNED" elseif wTarots > 0 then string.format("%d V| + %d 𝕋", w.veritPrice, wTarots) else string.format("%d V|", w.veritPrice)
		local btn = ctx.addButton(
			sc,
			string.format("[%s] %s (%d DMG) — %s", w.rarity, w.name, w.baseDamage, wPriceStr),
			46,
			if owned then "TarosPanelAlt" else "TarosButton",
			function() Remotes.getEvent("WeaponAction"):FireServer({ action = if owned then "Equip" else "Buy", weaponId = w.id }) end,
			nil,
			Color3.fromRGB(72, 82, 108)
		)
		ctx.tag(btn, TarosStyleSheet.getRarityClass(w.rarity))
	end
end

function MarketShopTabUI.renderHerbTraderOrGacha(ctx: any, sc: ScrollingFrame, name: string, meta: any)
	local refs = ctx.getModalRefs()
	local state = ctx.getLatestState()
	local p = state and state.profile
	local lv = if p then p.level else 1
	local gCost = SpiritHerbRegistry.getGachaVeritCost(lv)
	local permMap = (state and state.ownedPermHerbs) or (p and p.ownedPermHerbs) or {}
	local resetSec = state and tonumber(state.herbStockResetIn or state.fruitStockResetIn)
	local resetTxt = if resetSec and resetSec > 0 then string.format("Resets in %dh %dm", math.floor(resetSec / 3600), math.floor((resetSec % 3600) / 60)) else "ROTATES EVERY 4H"
	local pityTbl = p and (p.herbGachaPity or p.fruitGachaPity)
	local rp = (typeof(pityTbl) == "table" and tonumber(pityTbl.rare)) or 0
	local lp = (typeof(pityTbl) == "table" and tonumber(pityTbl.legendary)) or 0
	local mp = (typeof(pityTbl) == "table" and tonumber(pityTbl.mythical)) or 0

	refs.modalTitle.Text = if name == "HerbTrader" or name == "FruitTrader" then "SPIRIT HERB TRADER · 4H STOCK, PERMS & GACHA" else "SPIRIT HERB GACHA & SECOND-SEA AWAKENING PREVIEW"
	refs.modalSub.Text = string.format("113 Spirit Herbs · Odds 55.3%%/27%%/14%%/3.2%%/0.5%% · Pity: Rare %d/10 · Leg %d/30 · Myth %d/120", rp, lp, mp)

	local rollBtn = ctx.addButton(
		sc,
		string.format("ROLL RANDOM SPIRIT HERB (%d V|)", gCost),
		48,
		"TarosButtonPrimary",
		function() Remotes.getEvent("FruitAction"):FireServer({ action = "RollGacha" }) end,
		nil,
		Color3.fromRGB(198, 152, 216)
	)
	rollBtn.Name = "RollHerbBtn"
	rollBtn:SetAttribute("GamepadPrimaryAction", true)

	ctx.addHeader(sc, string.format("LIVE 4-HOUR SPIRIT HERB STOCK (%s · VERITS V|)", resetTxt), Color3.fromRGB(82, 212, 138), 22)

	local stockList: { any } = {}
	local rawStock = (meta and typeof(meta.stock) == "table" and #meta.stock > 0 and meta.stock)
		or (state and typeof(state.herbStock) == "table" and #state.herbStock > 0 and state.herbStock)
		or (state and typeof(state.fruitStock) == "table" and #state.fruitStock > 0 and state.fruitStock)
	if rawStock then
		for _, item in ipairs(rawStock) do
			local hid: any = if typeof(item) == "string" then item elseif typeof(item) == "table" then ((item :: { [string]: any }).id or (item :: { [string]: any }).herbId or (item :: { [string]: any }).fruitId) else nil
			local hd = if typeof(hid) == "string" then SpiritHerbRegistry.get(hid) else nil
			if hd then table.insert(stockList, hd) end
		end
	end
	if #stockList == 0 then stockList = getFourHourHerbStock() end

	for _, sf in ipairs(stockList) do
		local row = ctx.addRowCard(sc, 56, sf.color)
		ctx.tag(row, TarosStyleSheet.getRarityClass(sf.rarity))
		makeCardText(ctx, row, UDim2.fromOffset(10, 4), UDim2.new(1, -138, 1, -8), string.format("[%s] %s (%s) · %d V|", sf.rarity, sf.name, sf.family, sf.veritPrice), 12, "TarosBody", sf.color, true)
		makeRightBtn(ctx, row, "BUY STOCK", 116, "TarosButtonPrimary", Color3.fromRGB(112, 212, 152), function() Remotes.getEvent("FruitAction"):FireServer({ action = "BuyStock", fruitId = sf.id }) end)
	end

	ctx.addHeader(sc, string.format("FULL SPIRIT HERB CATALOG (%d HERBS · 20-ROW VIRTUALIZED)", #SpiritHerbRegistry.ALL), Color3.fromRGB(214, 174, 48), 22)

	local allHerbsOrdered: { any } = {}
	for _, f in ipairs(SpiritHerbRegistry.ALL) do
		if not f.secondSeaPreviewOnly then table.insert(allHerbsOrdered, f) end
	end
	for _, f in ipairs(SpiritHerbRegistry.ALL) do
		if f.secondSeaPreviewOnly then table.insert(allHerbsOrdered, f) end
	end

	ctx.renderVirtualizedWindow(sc, "VirtualizedHerbsScroller", allHerbsOrdered, 58, 6, 360, function(slotFrame: Frame, f: any)
		local isPreview = f.secondSeaPreviewOnly == true
		local ownsPerm = permMap[f.id] == true
		local isEquipped = p and p.activeHerbId == f.id
		local card = Instance.new("Frame")
		card.Size = UDim2.fromScale(1, 1)
		card.Parent = slotFrame
		ctx.styleCorner(card, 6)
		ctx.styleStroke(card, if isPreview then Color3.fromRGB(88, 72, 128) else Color3.fromRGB(56, 62, 82), 1.1)
		ctx.tag(card, "TarosCard")
		ctx.tag(card, TarosStyleSheet.getRarityClass(f.rarity))

		local padW = if isPreview then -20 else -138
		makeCardText(
			ctx,
			card,
			UDim2.fromOffset(10, 4),
			UDim2.new(1, padW, 0, 20),
			if isPreview then string.format("[LOCKED] %s [%s] %s", f.num, f.rarity, f.name) else string.format("%s [%s] %s (%s) · %d V|", f.num, f.rarity, f.name, f.family, f.veritPrice),
			12,
			"TarosBody",
			f.color,
			false
		)
		local awkG = if f.moves and f.moves.awakenedPreview then f.moves.awakenedPreview.g else "TBA"
		makeCardText(
			ctx,
			card,
			UDim2.fromOffset(10, 26),
			UDim2.new(1, padW, 0, 28),
			if isPreview then string.format("Unlocks in Second Sea · Awakened G Preview: %s", awkG) else string.format("Awakened G: %s · Unlocks in Second Sea", awkG),
			11,
			"TarosCaption",
			nil,
			true
		)
		if not isPreview then
			makeRightBtn(
				ctx,
				card,
				if isEquipped then "EQUIPPED" elseif ownsPerm then "EQUIP PERM" else "BUY PERM",
				116,
				if isEquipped then "TarosPanelAlt" elseif ownsPerm then "TarosButtonPrimary" else "TarosButton",
				if ownsPerm then Color3.fromRGB(128, 196, 216) else Color3.fromRGB(214, 184, 86),
				function() Remotes.getEvent("FruitAction"):FireServer({ action = if ownsPerm then "EquipPerm" else "BuyPerm", fruitId = f.id }) end
			)
		end
	end)
end

function MarketShopTabUI.renderPathwayAwakener(ctx: any, sc: ScrollingFrame, meta: any)
	local refs = ctx.getModalRefs()
	local state = ctx.getLatestState()
	local p = state and state.profile
	local idx = (meta and meta.islandIndex) or 0
	local pathId = p and p.activePathwayId
	local pathMas = if pathId and p and p.masteryArchive then (p.masteryArchive["pathway:" .. pathId] or 1) else 0
	local demigodDone = (state and state.demigodUnlocked == true) or (p and p.demigodUnlocked == true)
	local obsDone = (state and state.observationUnlocked == true) or (p and p.observationUnlocked == true)

	refs.modalTitle.Text = if idx == 5 then "SANCTUARY II · DEMIGOD RITUAL & FORESIGHT MASTER" else "HIDDEN SANCTUARY · DEMIGOD RITUAL (RANK 4 UNLOCK)"
	refs.modalSub.Text = string.format("Pathway Mastery: %d / 200  ·  Tarots: %d  ·  Verits: %d V|", pathMas, (p and p.tarots) or 0, (p and p.verits) or 0)

	local demiCard = ctx.addRowCard(sc, 88, Color3.fromRGB(214, 184, 72))
	makeCardText(
		ctx,
		demiCard,
		UDim2.fromOffset(12, 8),
		UDim2.new(1, -24, 0, 22),
		if demigodDone then "DEMIGOD RITUAL — COMPLETE (Rank 4–1 Unlocked)" else "DEMIGOD RITUAL · Unlock Rank 4–1",
		13,
		"TarosTitle",
		Color3.fromRGB(214, 188, 92),
		false
	)
	makeCardText(ctx, demiCard, UDim2.fromOffset(12, 30), UDim2.new(1, -176, 0, 50), "Requires Pathway Mastery 200+ & 500 Tarots. Breaks the Rank 5 cap so Mastery unlocks Rank 4–1 Mythic Ranks.", 11, "TarosCaption", nil, true)
	makeRightBtn(ctx, demiCard, if demigodDone then "UNLOCKED" else "PERFORM RITUAL\n500 TAROTS", 148, if demigodDone then "TarosPanelAlt" else "TarosButtonPrimary", Color3.fromRGB(214, 192, 112), function()
		if not demigodDone then Remotes.getEvent("PathwayAction"):FireServer({ action = "DemigodRitual", sanctuaryId = meta and meta.sanctuaryId }) end
	end)

	if idx == 5 then
		local obsCard = ctx.addRowCard(sc, 88, Color3.fromRGB(82, 194, 216))
		makeCardText(ctx, obsCard, UDim2.fromOffset(12, 8), UDim2.new(1, -24, 0, 22), if obsDone then "FORESIGHT [K] — MASTERED" else "FORESIGHT MASTER [K] · 750,000 V|", 13, "TarosTitle", Color3.fromRGB(128, 204, 216), false)
		makeCardText(ctx, obsCard, UDim2.fromOffset(12, 30), UDim2.new(1, -176, 0, 50), "Unlocks Foresight [K] auto-dodges (4/4), 0.18s Quick-Sense grace, and Fake Wall shimmer sight!", 11, "TarosCaption", nil, true)
		makeRightBtn(ctx, obsCard, if obsDone then "MASTERED" else "LEARN FORESIGHT\n750,000 V|", 148, if obsDone then "TarosPanelAlt" else "TarosButtonPrimary", Color3.fromRGB(122, 198, 216), function()
			if not obsDone then Remotes.getEvent("FeatureAction"):FireServer({ action = "BuyObservation" }) end
		end)
	end
end

function MarketShopTabUI.renderBlackMarket(ctx: any, sc: ScrollingFrame, meta: any)
	local refs = ctx.getModalRefs()
	refs.modalTitle.Text = "PHENOMENON #21 · FLOATING BLACK-MARKET BAZAAR"
	refs.modalSub.Text = "Auction Wares (Days 0, 5, 10, 15 · Verits V| & Tarots) · Safe Harbor Zone"
	local deals = {
		{
			id = "aura_cask",
			name = "Condensed Aura Cask (+18,000 Aura)",
			cost = "120,000 V|",
			col = Color3.fromRGB(98, 204, 216),
		},
		{
			id = "tarot_bundle",
			name = "Ciphered Tarot Pack (+120 Tarots)",
			cost = "250,000 V|",
			col = Color3.fromRGB(192, 146, 214),
		},
		{
			id = "xp_catalyst",
			name = "Astrolabe Chronicle (+25,000 XP)",
			cost = "85,000 V|",
			col = Color3.fromRGB(118, 212, 152),
		},
		{
			id = "mastery_scroll",
			name = "Savant's Practice Scroll (+30 Mastery)",
			cost = "200 Tarots",
			col = Color3.fromRGB(214, 182, 86),
		},
		{
			id = "stat_tome",
			name = "Scholar's Refund Tome (Stat Reset)",
			cost = "350 Tarots",
			col = Color3.fromRGB(214, 122, 132),
		},
	}
	if meta and typeof(meta.items) == "table" and #meta.items > 0 then deals = meta.items end
	for _, deal in ipairs(deals) do
		local dCol = if deal.col then ctx.clampMatteInk(deal.col) else Color3.fromRGB(214, 174, 48)
		local row = ctx.addRowCard(sc, 58, dCol)
		makeCardText(ctx, row, UDim2.fromOffset(10, 6), UDim2.new(1, -142, 1, -12), string.format("%s  —  %s", tostring(deal.name or deal.id), tostring(deal.cost or "")), 12, "TarosBody", dCol, true)
		makeRightBtn(ctx, row, "PURCHASE", 118, "TarosButtonPrimary", Color3.fromRGB(214, 184, 102), function() Remotes.getEvent("FeatureAction"):FireServer({ action = "BuyBlackMarket", itemId = deal.id }) end)
	end
end

function MarketShopTabUI.renderPhenomenonVault(ctx: any, sc: ScrollingFrame, meta: any)
	local refs = ctx.getModalRefs()
	local latestClock = ctx.getLatestClock()
	local phId = (meta and meta.phenomenonId) or (latestClock and latestClock.activePhenomenonId) or "active"
	local phName = (latestClock and latestClock.activePhenomenonName) or tostring(phId)
	refs.modalTitle.Text = "PHENOMENON REWARD VAULT"
	refs.modalSub.Text = string.format("Active Phenomenon: %s · Claim your Verits (V|), Tarots & Aura vault reward!", phName)

	local card = ctx.addRowCard(sc, 118, Color3.fromRGB(214, 184, 72))
	makeCardText(ctx, card, UDim2.fromOffset(14, 12), UDim2.new(1, -28, 0, 44), string.format("Vault ID: %s — Sealed treasure left behind by the timed sea phenomenon. Claim once per cycle!", tostring(phId)), 12, "TarosBody", nil, true)
	local claimBtn = Instance.new("TextButton")
	claimBtn.Position = UDim2.fromOffset(14, 64)
	claimBtn.Size = UDim2.new(1, -28, 0, 44)
	claimBtn.TextSize = 13
	claimBtn.TextWrapped = true
	claimBtn.TextStrokeTransparency = 1
	claimBtn.Text = "CLAIM PHENOMENON VAULT REWARD"
	claimBtn.Parent = card
	ctx.styleCorner(claimBtn, 6)
	ctx.styleStroke(claimBtn, Color3.fromRGB(118, 212, 162), 1.3)
	ctx.tag(claimBtn, "TarosButtonPrimary")
	claimBtn.MouseButton1Click:Connect(function() Remotes.getEvent("FeatureAction"):FireServer({ action = "ClaimPhenomenonVault", phenomenonId = phId }) end)
end

function MarketShopTabUI.renderSea2Gate(ctx: any, sc: ScrollingFrame)
	local refs = ctx.getModalRefs()
	local state = ctx.getLatestState()
	local p = state and state.profile
	local eligible, checklist = ProfileSchema.checkSea2Eligibility(p or {})
	local unlockedSea2 = (p and p.unlockedSeas and p.unlockedSeas.sea2 == true) or eligible

	refs.modalTitle.Text = "ISLAND #20 · SECOND SEA ASTRAL FERRYMAN GATE"
	refs.modalSub.Text = if unlockedSea2 then "Passage Unlocked! Depart from Place 1 (First Sea) to Place 2: The Fog-Shattered Archipelago." else "Complete all 4 First-Sea milestones to unlock Second Sea (Place 2: Lv 1,850 - 3,250)."

	for _, item in ipairs(checklist) do
		local row = ctx.addRowCard(sc, 44, if item.met then Color3.fromRGB(82, 212, 148) else Color3.fromRGB(168, 128, 72))
		makeCardText(
			ctx,
			row,
			UDim2.fromOffset(12, 0),
			UDim2.new(0.68, -12, 1, 0),
			string.format("[%s] %s — %s", if item.met then "DONE" else "LOCKED", item.label, item.currentText),
			12,
			"TarosBody",
			if item.met then Color3.fromRGB(132, 214, 168) else Color3.fromRGB(214, 198, 158),
			false
		)
		local reqLbl = makeCardText(ctx, row, UDim2.new(0.68, 0, 0, 0), UDim2.new(0.32, -12, 1, 0), "Req: " .. item.requiredText, 11, "TarosCaption", nil, false)
		reqLbl.TextXAlignment = Enum.TextXAlignment.Right
	end

	ctx.addButton(sc, "CHECK GATE STATUS", 44, "TarosButton", function() Remotes.getEvent("SeaRouterAction"):FireServer({ action = "InspectGate" }) end, nil, Color3.fromRGB(102, 196, 216))
	ctx.addButton(
		sc,
		if unlockedSea2 then "SAIL TO SECOND SEA (PLACE 2)" else "SECOND SEA SEALED (COMPLETE CHECKLIST)",
		44,
		if unlockedSea2 then "TarosButtonPrimary" else "TarosButton",
		function() Remotes.getEvent("SeaRouterAction"):FireServer({ action = "TravelToSea", targetSeaId = 2 }) end,
		nil,
		if unlockedSea2 then Color3.fromRGB(118, 214, 168) else Color3.fromRGB(98, 92, 118)
	)
end

function MarketShopTabUI.renderSea2Preview(ctx: any, sc: ScrollingFrame)
	local refs = ctx.getModalRefs()
	local state = ctx.getLatestState()
	local p = state and state.profile

	refs.modalTitle.Text = "LOCKED SECOND-SEA AWAKENING & RACE V2–V4 PREVIEW CHAMBER"
	refs.modalSub.Text = "Horizon Roadmap (Pocket-Arena Crucibles + Tarots Rituals in Place 2 & Place 3)."

	local activeF = if p and p.activeHerbId then SpiritHerbRegistry.get(p.activeHerbId) else nil
	if activeF and activeF.moves and activeF.moves.awakenedPreview then
		local ap = activeF.moves.awakenedPreview
		local actCard = ctx.addRowCard(sc, 88, activeF.color)
		makeCardText(ctx, actCard, UDim2.fromOffset(12, 8), UDim2.new(1, -24, 0, 22), string.format("YOUR ACTIVE HERB AWAKENING PREVIEW: %s [LOCKED · SEA 2]", activeF.name), 13, "TarosTitle", activeF.color, false)
		makeCardText(
			ctx,
			actCard,
			UDim2.fromOffset(12, 32),
			UDim2.new(1, -24, 0, 48),
			string.format(
				"Z: %s  ·  X: %s  ·  C: %s  ·  V: %s  ·  F: %s  ·  G: %s\nPocket-Arena Crucible Cost Preview: Tarots",
				tostring(ap.z or "?"),
				tostring(ap.x or "?"),
				tostring(ap.c or "?"),
				tostring(ap.v or "?"),
				tostring(ap.f or "?"),
				tostring(ap.g or "?")
			),
			11,
			"TarosCaption",
			nil,
			true
		)
	end

	local roadCard = ctx.addRowCard(sc, 74, Color3.fromRGB(214, 174, 48))
	makeCardText(
		ctx,
		roadCard,
		UDim2.fromOffset(12, 8),
		UDim2.new(1, -24, 0, 20),
		string.format("RACE EVOLUTION HORIZON (Current: %s · V%d)", tostring((p and p.raceId) or "mortal_vanguard"), tonumber(p and p.raceVersion) or 1),
		12,
		"TarosTitle",
		Color3.fromRGB(214, 186, 98),
		false
	)
	makeCardText(ctx, roadCard, UDim2.fromOffset(12, 30), UDim2.new(1, -24, 0, 36), "V1: Active in First Sea  →  V2 & V3: Place 2 (Fog-Shattered Archipelago)  →  V4: Place 3 (Astral Rim & Abyssal Crown).", 11, "TarosCaption", nil, true)

	ctx.addHeader(sc, "LOCKED SECOND-SEA PREVIEW HERBS (5)", Color3.fromRGB(192, 148, 216), 24)
	for _, f in ipairs(SpiritHerbRegistry.ALL) do
		if f.secondSeaPreviewOnly then
			local fCard = ctx.addRowCard(sc, 46, Color3.fromRGB(108, 86, 158))
			makeCardText(ctx, fCard, UDim2.fromOffset(10, 4), UDim2.new(1, -20, 0, 18), string.format("[LOCKED] %s [%s] %s", f.num, f.rarity, f.name), 12, "TarosBody", f.color, false)
			makeCardText(ctx, fCard, UDim2.fromOffset(10, 23), UDim2.new(1, -20, 0, 18), string.format("Sea 2 Awakened G Preview: %s", tostring(f.moves.awakenedPreview.g)), 11, "TarosCaption", nil, false)
		end
	end
end

function MarketShopTabUI.renderCombatStyleTrainer(ctx: any, sc: ScrollingFrame, meta: any)
	local refs = ctx.getModalRefs()
	local state = ctx.getLatestState()
	local p = state and state.profile
	local islIdx = tonumber(meta and meta.islandIndex) or 0
	local trainerStyle = if islIdx > 0 then CombatStyleRegistry.getByTrainerIsland(islIdx) else nil
	local owned = (p and p.ownedCombatStyles) or { harbor_street_brawling = true }
	local activeStyleId = (p and p.activeCombatStyleId) or "harbor_street_brawling"
	local mArchive = (p and p.masteryArchive) or {}

	refs.modalTitle.Text = if islIdx == 0 then "COMBAT STYLE MASTER (#0 SANCTUARY)" else string.format("ISLAND #%d · COMBAT STYLE TRAINER", islIdx)
	refs.modalSub.Text = "First-Sea Tier-1 Styles cost Verits (V|) ONLY (0 Tarots). Swap owned styles here or at #0 Sanctuary."

	if trainerStyle then
		local card = ctx.addRowCard(sc, 96, trainerStyle.accentColor)
		local preM = if trainerStyle.prereqStyleId then (mArchive["melee:" .. trainerStyle.prereqStyleId] or 1) else 0
		makeCardText(ctx, card, UDim2.fromOffset(12, 8), UDim2.new(1, -154, 0, 22), string.format("%s (%d V|)", trainerStyle.name, trainerStyle.veritPrice), 13, "TarosTitle", trainerStyle.accentColor, false)
		makeCardText(
			ctx,
			card,
			UDim2.fromOffset(12, 32),
			UDim2.new(1, -154, 0, 56),
			string.format("%s\nReq: %s Mastery %d (You: %d)", trainerStyle.desc, tostring(trainerStyle.prereqStyleId or "None"), trainerStyle.prereqMastery, preM),
			11,
			"TarosCaption",
			nil,
			true
		)
		local alreadyOwned = owned[trainerStyle.id] == true
		local isEq = activeStyleId == trainerStyle.id
		makeRightBtn(
			ctx,
			card,
			if isEq then "EQUIPPED" elseif alreadyOwned then "EQUIP" else "BUY (" .. tostring(trainerStyle.veritPrice) .. " V|)",
			124,
			if isEq then "TarosPanelAlt" elseif alreadyOwned then "TarosButton" else "TarosButtonPrimary",
			Color3.fromRGB(72, 82, 108),
			function()
				if alreadyOwned and not isEq then
					Remotes.getEvent("CombatStyleAction"):FireServer({ action = "Equip", styleId = trainerStyle.id })
				elseif not alreadyOwned then
					Remotes.getEvent("CombatStyleAction"):FireServer({ action = "Buy", styleId = trainerStyle.id })
				end
			end
		)
	end

	ctx.addHeader(sc, "YOUR OWNED COMBAT STYLES (MAX MASTERY 180 IN SEA 1)", Color3.fromRGB(214, 186, 98), 22)
	for _, stDef in ipairs(CombatStyleRegistry.ALL) do
		if owned[stDef.id] == true then
			local isActive = (activeStyleId == stDef.id)
			local row = ctx.addRowCard(sc, 56, if isActive then Color3.fromRGB(82, 212, 148) else Color3.fromRGB(78, 86, 112))
			makeCardText(
				ctx,
				row,
				UDim2.fromOffset(12, 0),
				UDim2.new(1, -124, 1, 0),
				string.format("%s · Mas %d/%d", stDef.name, mArchive["melee:" .. stDef.id] or 1, MasteryConfig.getMasteryCap(p and p.currentSeaId or 1)),
				12,
				"TarosBody",
				stDef.accentColor,
				false
			)
			makeRightBtn(ctx, row, if isActive then "ACTIVE" else "EQUIP", 96, if isActive then "TarosPanelAlt" else "TarosButtonPrimary", Color3.fromRGB(72, 82, 108), function()
				if not isActive then Remotes.getEvent("CombatStyleAction"):FireServer({ action = "Equip", styleId = stDef.id }) end
			end)
		end
	end
end

function MarketShopTabUI.renderBlacksmithForge(ctx: any, sc: ScrollingFrame)
	local refs = ctx.getModalRefs()
	local state = ctx.getLatestState()
	local p = state and state.profile
	local seaId = (p and p.currentSeaId) or 1
	local cap = MasteryConfig.getWeaponTemperCap(seaId)
	local ownedWpns = (p and p.ownedWeapons) or { iron_shortsword = true }
	local temperMap = (p and p.weaponTemperLevel) or {}

	refs.modalTitle.Text = "FOUNDRY MASTER BLACKSMITH (#3 SMOG-FOUNDRY)"
	refs.modalSub.Text = string.format("100%% Deterministic Star-Tempering (+1..+%d in First Sea · Zero Breaking). +4/+5 unlock in Sea 2/3.", cap)

	local hasFlashStep = (p and p.flashStepUnlocked == true)
	local fsBtn = ctx.addButton(sc, if hasFlashStep then "FLASH-STEP [T] UNLOCKED" else "LEARN FLASH-STEP [T] (100,000 V|)", 44, if hasFlashStep then "TarosPanelAlt" else "TarosButtonPrimary", function()
		if not hasFlashStep then Remotes.getEvent("FeatureAction"):FireServer({ action = "LearnFlashStep" }) end
	end, nil, Color3.fromRGB(72, 128, 178))
	fsBtn.Name = "LearnFlashStepBtn"

	for _, wid in ipairs(WeaponsCatalog.ORDER) do
		if ownedWpns[wid] == true then
			local wpn = (WeaponsCatalog.WEAPONS :: { [string]: any })[wid]
			if wpn then
				local curStar = tonumber(temperMap[wid]) or 0
				local nextRecipe = MasteryConfig.getTemperRecipe(curStar + 1)
				local canSea = nextRecipe ~= nil and (curStar + 1) <= cap
				local row = ctx.addRowCard(sc, 62, if curStar >= cap then Color3.fromRGB(214, 186, 98) else Color3.fromRGB(168, 108, 62))
				makeCardText(ctx, row, UDim2.fromOffset(12, 6), UDim2.new(1, -172, 0, 22), string.format("%s  [+%d ★]", wpn.name, curStar), 13, "TarosTitle", Color3.fromRGB(214, 192, 122), false)
				local subTxt = if canSea and nextRecipe
					then string.format(
						"Next +%d (+%d%% DMG · Mas %d): %d V|%s (100%%)",
						nextRecipe.star,
						nextRecipe.bonusPct,
						nextRecipe.masteryReq,
						nextRecipe.verits,
						if nextRecipe.tarots > 0 then (" + " .. tostring(nextRecipe.tarots) .. " 𝕋") else ""
					)
					else string.format("First-Sea Cap Reached (+%d) — +4/+5 in Sea 2/3", cap)
				makeCardText(ctx, row, UDim2.fromOffset(12, 30), UDim2.new(1, -172, 0, 24), subTxt, 11, "TarosCaption", nil, true)
				makeRightBtn(
					ctx,
					row,
					if canSea and nextRecipe then string.format("TEMPER +%d (100%%)", nextRecipe.star) else "MAXED (SEA 1)",
					146,
					if canSea then "TarosButtonPrimary" else "TarosPanelAlt",
					Color3.fromRGB(72, 82, 108),
					function()
						if canSea then Remotes.getEvent("BlacksmithAction"):FireServer({ action = "TemperWeapon", weaponId = wid }) end
					end
				)
			end
		end
	end
end

function MarketShopTabUI.renderRaceAndArtifacts(ctx: any, sc: ScrollingFrame)
	local refs = ctx.getModalRefs()
	local state = ctx.getLatestState()
	local p = state and state.profile
	if not p then return end

	local curRaceId = p.raceId or p.lineageId or ProfileSchema.DEFAULT_RACE_ID
	local curRace = RaceRegistry.get(curRaceId)
	local ornOn = (p.showRaceOrnament ~= false)
	local ownedArt = p.ownedArtifacts or {}
	local relicPityMap = p.sealedRelicPity or {}
	local activeArtId = p.activeArtifactId

	refs.modalTitle.Text = "8 EQUAL-ODDS RACES & 12 SEALED RELICS (GRADE 2/1/0)"
	refs.modalSub.Text = string.format("Race: %s (%s) | Ornament: %s | Tarots: %d 𝕋", curRace.name, curRace.v1Desc, if ornOn then "ON" else "OFF", tonumber(p.tarots) or 0)

	local raceCard = ctx.addRowCard(sc, 104, curRace.color)
	raceCard.Name = "RaceHeaderCard"
	makeCardText(
		ctx,
		raceCard,
		UDim2.fromOffset(10, 6),
		UDim2.new(1, -20, 0, 20),
		string.format("ACTIVE RACE: %s (1 of 8 · Families: %s)", string.upper(curRace.name), table.concat(curRace.families, " / ")),
		13,
		"TarosTitle",
		curRace.color,
		false
	)
	makeCardText(ctx, raceCard, UDim2.fromOffset(10, 26), UDim2.new(1, -20, 0, 24), string.format("V1 Trait: %s | Ornament: %s", curRace.v1Desc, curRace.ornamentName), 11, "TarosCaption", nil, true)

	local rollBtn = Instance.new("TextButton")
	rollBtn.Name = "RollRaceBtn"
	rollBtn.Position = UDim2.new(0, 10, 0, 54)
	rollBtn.Size = UDim2.new(0.54, -14, 0, 44)
	rollBtn.TextSize = 11
	rollBtn.TextWrapped = true
	rollBtn.TextStrokeTransparency = 1
	rollBtn.Text = string.format("ROLL RACE (%d TAROTS · 1/8 ODDS)", RaceRegistry.REROLL_TAROT_COST)
	rollBtn.Parent = raceCard
	ctx.styleCorner(rollBtn, 5)
	ctx.styleStroke(rollBtn, ctx.clampMatteInk(curRace.color), 1.2)
	ctx.tag(rollBtn, "TarosButton")
	rollBtn.MouseButton1Click:Connect(function() Remotes.getEvent("RaceArtifactAction"):FireServer({ action = "RollRace" }) end)

	local ornBtn = Instance.new("TextButton")
	ornBtn.Name = "OrnamentToggleBtn"
	ornBtn.Position = UDim2.new(0.54, 4, 0, 54)
	ornBtn.Size = UDim2.new(0.46, -14, 0, 44)
	ornBtn.TextSize = 11
	ornBtn.TextWrapped = true
	ornBtn.TextStrokeTransparency = 1
	ornBtn.Text = if ornOn then "V1 ORNAMENT: VISIBLE" else "V1 ORNAMENT: HIDDEN"
	ornBtn.Parent = raceCard
	ctx.styleCorner(ornBtn, 5)
	ctx.styleStroke(ornBtn, if ornOn then Color3.fromRGB(108, 212, 148) else Color3.fromRGB(132, 132, 148), 1.1)
	ctx.tag(ornBtn, if ornOn then "TarosButtonPrimary" else "TarosButton")
	ornBtn.MouseButton1Click:Connect(function() Remotes.getEvent("RaceArtifactAction"):FireServer({ action = "ToggleOrnament" }) end)

	for _, art in ipairs(BoundRelicRegistry.ALL) do
		local owned = ownedArt[art.id] == true
		local equipped = (activeArtId == art.id)
		local isMarket = (art.sourceType == "BossOrMarket" and (art.marketTarotPrice or 0) > 0)
		local curPity = tonumber(relicPityMap[art.id]) or 0
		local maxPity = art.hardPityKills or 8
		local row = ctx.addRowCard(sc, 92, if equipped then Color3.fromRGB(214, 184, 86) else art.accentColor)
		makeCardText(
			ctx,
			row,
			UDim2.fromOffset(10, 6),
			UDim2.new(1, -158, 0, 18),
			string.format("[%s] %s%s", art.grade or "Relic", art.name, if equipped then " · EQUIPPED" elseif owned then " · OWNED" else ""),
			12,
			"TarosTitle",
			art.accentColor,
			false
		)
		makeCardText(ctx, row, UDim2.fromOffset(10, 26), UDim2.new(1, -158, 0, 18), "Buff: " .. art.buffDesc, 11, "TarosBody", Color3.fromRGB(132, 212, 160), false)
		makeCardText(ctx, row, UDim2.fromOffset(10, 46), UDim2.new(1, -158, 0, 18), "Quirk: " .. art.drawbackDesc, 11, "TarosCaption", Color3.fromRGB(214, 162, 72), false)
		makeCardText(ctx, row, UDim2.fromOffset(10, 66), UDim2.new(1, -158, 0, 18), string.format("%s · Pity %d/%d", art.sourceLabel, curPity, maxPity), 11, "TarosCaption", nil, false)

		local btnTxt = if equipped then "UNEQUIP" elseif owned then "EQUIP RELIC" elseif isMarket then string.format("MARKET BUY %d 𝕋", art.marketTarotPrice) else string.format("BOSS %.1f%% (P%d)", (art.dropChance or 0.15) * 100, maxPity)
		local btnCls = if equipped then "TarosButtonDanger" elseif owned or isMarket then "TarosButtonPrimary" else "TarosButton"
		makeRightBtn(ctx, row, btnTxt, 136, btnCls, if equipped then Color3.fromRGB(214, 184, 86) else art.accentColor, function()
			if equipped then
				Remotes.getEvent("RaceArtifactAction"):FireServer({ action = "UnequipArtifact" })
			elseif owned then
				Remotes.getEvent("RaceArtifactAction"):FireServer({ action = "EquipArtifact", artifactId = art.id })
			elseif isMarket then
				Remotes.getEvent("ItemAction"):FireServer({ action = "BuyMarketRelic", relicId = art.id })
			end
		end)
	end
end

return MarketShopTabUI
