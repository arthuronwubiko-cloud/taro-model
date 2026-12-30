--!strict
-- Items & Physical Spirit Herb Storage Bag Modal (4 Sub-Tabs + Owned Only Filter + 20-Row Virtualizer)
-- Preserves ItemsTabBar, ItemsSubTab_*, ItemsOwnedFilterBtn, VirtualizedAccessoriesScroller,
-- herbStorageBag, and ItemTooltipComponent cap monitor & cards.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local BossAccessoryRegistry = require(Shared:WaitForChild("BossAccessoryRegistry"))
local ItemEffectCatalog = require(Shared:WaitForChild("ItemEffectCatalog"))
local WeaponsCatalog = require(Shared:WaitForChild("WeaponsCatalog"))
local HarborGrappleConfig = require(Shared:WaitForChild("HarborGrappleConfig"))
local PotionRegistry = require(Shared:WaitForChild("PotionRegistry"))
local Herbs = Shared:WaitForChild("Herbs")
local SpiritHerbRegistry = require(Herbs:WaitForChild("SpiritHerbRegistry"))
local Remotes = require(Shared:WaitForChild("Remotes"))

local TarosStyleSheet = require(script.Parent.Parent:WaitForChild("TarosStyleSheet"))
local ItemTooltipComponent = require(script.Parent.Parent:WaitForChild("ItemTooltipComponent"))

local InventoryBagTabUI = {}

function InventoryBagTabUI.render(ctx: any)
	local refs = ctx.getModalRefs()
	local modalContent = refs.modalContent
	local modalTitle = refs.modalTitle
	local modalSub = refs.modalSub

	ctx.clearChildren(modalContent)
	local state = ctx.getLatestState()
	local p = state and state.profile
	if not p then return end

	local filters = ctx.getTabFilters()
	local activeItemsTab = filters.activeItemsTab
	local itemsOwnedOnly = filters.itemsOwnedOnly

	modalTitle.Text = "ITEMS, SWORDS & HERB STORAGE BAG"
	modalSub.Text = "Equip Slot [3] Gear, eat a stored Spirit Herb (1-Herb Limit), brew Alchemy, or equip Accessories."

	local sc = ctx.makeScroller(modalContent)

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
		{ id = "Gear", label = "Weapons & Herbs" },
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
		tBtn.TextSize = 11
		tBtn.TextWrapped = true
		tBtn.TextStrokeTransparency = 1
		tBtn.Text = tabDef.label
		tBtn.Parent = itemsTabBar
		ctx.styleCorner(tBtn, 6)
		ctx.styleStroke(tBtn, if isSel then Color3.fromRGB(208, 178, 86) else Color3.fromRGB(72, 82, 106), 1.2)
		ctx.tag(tBtn, if isSel then "TarosButtonPrimary" else "TarosButton")
		tBtn.MouseButton1Click:Connect(function()
			ctx.setActiveItemsTab(tabDef.id)
			ctx.resetModalScroll("Items")
			InventoryBagTabUI.render(ctx)
		end)
	end

	-- Owned Only Filter Toggle (>= 44px)
	local filterBtn = Instance.new("TextButton")
	filterBtn.Name = "ItemsOwnedFilterBtn"
	filterBtn.Size = UDim2.new(1, -8, 0, 44)
	filterBtn.TextSize = 11
	filterBtn.TextWrapped = true
	filterBtn.TextStrokeTransparency = 1
	filterBtn.Text = if itemsOwnedOnly then "FILTER: OWNED ONLY [ON] (Tap to Show All)" else "FILTER: SHOWING ALL (Tap for Owned Only)"
	filterBtn.Parent = sc
	ctx.styleCorner(filterBtn, 6)
	ctx.styleStroke(filterBtn, if itemsOwnedOnly then Color3.fromRGB(92, 198, 138) else Color3.fromRGB(78, 88, 112), 1.2)
	ctx.tag(filterBtn, if itemsOwnedOnly then "TarosButtonPrimary" else "TarosButton")
	filterBtn.MouseButton1Click:Connect(function()
		ctx.setItemsOwnedOnly(not itemsOwnedOnly)
		ctx.resetModalScroll("Items")
		InventoryBagTabUI.render(ctx)
	end)

	if activeItemsTab == "Gear" then
		local anyGear = false
		if p.ownedGrapple then
			anyGear = true
			local isEq = (p.equippedWeapon == HarborGrappleConfig.id)
			local gRow = Instance.new("TextButton")
			gRow.Name = "EquipGrappleBtn"
			gRow.Size = UDim2.new(1, -8, 0, 48)
			gRow.TextSize = 13
			gRow.TextWrapped = true
			gRow.TextStrokeTransparency = 1
			gRow.Text = "Slot [3] Harbor Grapple (240-stud Swing · [Z] Zip-Blitz · [X] Whiplash) — " .. (if isEq then "EQUIPPED" else "CLICK TO EQUIP")
			gRow.Parent = sc
			ctx.styleCorner(gRow, 7)
			ctx.styleStroke(gRow, ctx.clampMatteInk(HarborGrappleConfig.spoolAccentColor), 1.2)
			ctx.tag(gRow, if isEq then "TarosPanelAlt" else "TarosButton")
			gRow.TextColor3 = ctx.clampMatteInk(HarborGrappleConfig.spoolAccentColor)
			gRow.MouseButton1Click:Connect(function() Remotes.getEvent("WeaponAction"):FireServer({ action = "Equip", weaponId = HarborGrappleConfig.id }) end)
		end

		for _, wid in ipairs(WeaponsCatalog.ORDER) do
			if p.ownedWeapons[wid] then
				anyGear = true
				local w = (WeaponsCatalog.WEAPONS :: { [string]: any })[wid]
				local isEq = (p.equippedWeapon == wid)
				local btn = Instance.new("TextButton")
				btn.Name = "EquipWeapon_" .. wid
				btn.Size = UDim2.new(1, -8, 0, 46)
				btn.TextSize = 12
				btn.TextWrapped = true
				btn.TextStrokeTransparency = 1
				btn.Text = string.format("[%s] %s (%d DMG) — %s", w.rarity, w.name, w.baseDamage, if isEq then "EQUIPPED (Slot 3)" else "CLICK TO EQUIP")
				btn.Parent = sc
				ctx.styleCorner(btn, 6)
				ctx.styleStroke(btn, if isEq then Color3.fromRGB(98, 198, 138) else Color3.fromRGB(72, 78, 98), 1.1)
				ctx.tag(btn, if isEq then "TarosPanelAlt" else "TarosButton")
				ctx.tag(btn, TarosStyleSheet.getRarityClass(w.rarity))
				btn.MouseButton1Click:Connect(function() Remotes.getEvent("WeaponAction"):FireServer({ action = "Equip", weaponId = wid }) end)
			end
		end

		for fidRaw, qtyRaw in pairs((p.herbStorageBag or {}) :: { [string]: number }) do
			local fid = tostring(fidRaw)
			local qty = tonumber(qtyRaw) or 0
			if qty > 0 then
				local f = SpiritHerbRegistry.get(fid)
				if f then
					anyGear = true
					local btn = Instance.new("TextButton")
					btn.Name = "BagHerb_" .. fid
					btn.Size = UDim2.new(1, -8, 0, 48)
					btn.TextSize = 12
					btn.TextWrapped = true
					btn.TextStrokeTransparency = 1
					btn.Text = string.format("HERB BAG x%d: [%s] %s — CLICK TO EAT (Replaces Active Herb)", qty, f.rarity, f.name)
					btn.Parent = sc
					ctx.styleCorner(btn, 6)
					ctx.styleStroke(btn, ctx.clampMatteInk(f.color), 1.5)
					ctx.tag(btn, "TarosCard")
					ctx.tag(btn, TarosStyleSheet.getRarityClass(f.rarity))
					btn.MouseButton1Click:Connect(function() Remotes.getEvent("FruitAction"):FireServer({ action = "ConsumePhysical", fruitId = fid }) end)
				end
			end
		end

		if not anyGear then ctx.addLabel(sc, "No owned weapons or stored herbs yet. Visit the Sword Seller or Spirit Herb Trader!", 32, "TarosCaption") end
	elseif activeItemsTab == "Alchemy" then
		ctx.addHeader(sc, "ELIXIR VAULT (READY-TO-DRINK RANK POTIONS)", Color3.fromRGB(112, 212, 184), 22)

		local hasVault = false
		for potKeyRaw, qtyRaw in pairs((p.elixirVault or {}) :: { [string]: number }) do
			local potKey = tostring(potKeyRaw)
			local qty = tonumber(qtyRaw) or 0
			if qty > 0 then
				hasVault = true
				local kCopy = potKey
				ctx.addButton(
					sc,
					string.format("POTION x%d: %s — CLICK TO DRINK & ASCEND", qty, kCopy),
					44,
					"TarosButtonPrimary",
					function() Remotes.getEvent("AlchemyAction"):FireServer({ action = "DrinkPotion", potionKey = kCopy }) end,
					nil,
					Color3.fromRGB(96, 212, 184)
				)
			end
		end
		if not hasVault then ctx.addLabel(sc, "No Rank Potions stored. Brew at Alchemist Reid on #2 Seagull Lighthouse or loot Bosses.", 24, "TarosCaption") end

		-- Out-of-Combat Phial Sip & Salt Mastery Buff Actions
		local utilRow = Instance.new("Frame")
		utilRow.Size = UDim2.new(1, -8, 0, 44)
		utilRow.BackgroundTransparency = 1
		utilRow.Parent = sc

		local sipBtn = Instance.new("TextButton")
		sipBtn.Name = "SipPhialBtn"
		sipBtn.Size = UDim2.new(0.49, -2, 1, 0)
		sipBtn.Position = UDim2.fromOffset(0, 0)
		sipBtn.TextSize = 11
		sipBtn.TextWrapped = true
		sipBtn.TextStrokeTransparency = 1
		sipBtn.Text = "SIP PHIAL (OOC ENERGY · 30s CD)"
		sipBtn.Parent = utilRow
		ctx.styleCorner(sipBtn, 6)
		ctx.styleStroke(sipBtn, Color3.fromRGB(82, 162, 206), 1.1)
		ctx.tag(sipBtn, "TarosButton")
		sipBtn.MouseButton1Click:Connect(function() Remotes.getEvent("ItemAction"):FireServer({ action = "SipPhial", reagentId = "SpiritEtherPhial_S1" }) end)

		local saltBtn = Instance.new("TextButton")
		saltBtn.Name = "ConsumeSaltBuffBtn"
		saltBtn.Size = UDim2.new(0.49, -2, 1, 0)
		saltBtn.Position = UDim2.new(0.51, 0, 0, 0)
		saltBtn.TextSize = 11
		saltBtn.TextWrapped = true
		saltBtn.TextStrokeTransparency = 1
		saltBtn.Text = "USE 2x TAROT SALT (+MASTERY)"
		saltBtn.Parent = utilRow
		ctx.styleCorner(saltBtn, 6)
		ctx.styleStroke(saltBtn, Color3.fromRGB(204, 174, 86), 1.1)
		ctx.tag(saltBtn, "TarosButton")
		saltBtn.MouseButton1Click:Connect(function() Remotes.getEvent("ItemAction"):FireServer({ action = "ConsumeSaltBuff", reagentId = "TarotSalt_S1" }) end)

		ctx.addHeader(sc, "ALCHEMY REAGENTS & CHARACTERISTICS", Color3.fromRGB(214, 186, 102), 22)

		local hasReag = false
		for ridRaw, qtyRaw in pairs((p.alchemyReagents or {}) :: { [string]: number }) do
			local rid = tostring(ridRaw)
			local qty = tonumber(qtyRaw) or 0
			if qty > 0 then
				hasReag = true
				local rLbl = Instance.new("TextLabel")
				rLbl.Size = UDim2.new(1, -8, 0, 24)
				rLbl.TextXAlignment = Enum.TextXAlignment.Left
				rLbl.TextSize = 11
				rLbl.TextStrokeTransparency = 1
				rLbl.Text = string.format("  • %s  x%d", PotionRegistry.getReagentDisplayName(rid), qty)
				rLbl.Parent = sc
				ctx.styleCorner(rLbl, 4)
				ctx.tag(rLbl, "TarosCard")
				ctx.tag(rLbl, "TarosBody")
			end
		end
		if not hasReag then ctx.addLabel(sc, "No Alchemy Reagents yet. Defeat humanoid mobs & complete Quests.", 24, "TarosCaption") end
	elseif activeItemsTab == "Utility" then
		ctx.addHeader(sc, "PASSIVE EQUIPMENT CAP MONITOR (AGGREGATED)", Color3.fromRGB(208, 178, 86), 22)
		ItemTooltipComponent.renderCapBar(sc, state and state.aggregatedEquip)
		ctx.addHeader(sc, "SPECIAL UTILITY ITEMS & TOKENS (7)", Color3.fromRGB(162, 206, 214), 22)

		local specMap = p.specialItems or {}
		local hgRem = tonumber(p.masteryHourglassSecRemaining) or 0
		if hgRem > 0 then
			local hgLbl = Instance.new("TextLabel")
			hgLbl.Size = UDim2.new(1, -8, 0, 24)
			hgLbl.TextSize = 11
			hgLbl.TextStrokeTransparency = 1
			hgLbl.Text = string.format("Chronos Hourglass Active: 2.0x Mastery EXP (%dm %ds left)", math.floor(hgRem / 60), hgRem % 60)
			hgLbl.Parent = sc
			ctx.styleCorner(hgLbl, 4)
			ctx.tag(hgLbl, "TarosPanelAlt")
			ctx.tag(hgLbl, "TarosTitle")
		end

		local shownSpec = 0
		for _, sp in ipairs(ItemEffectCatalog.SPECIAL_ITEMS) do
			local qty = tonumber(specMap[sp.id]) or 0
			if itemsOwnedOnly and qty <= 0 then continue end
			shownSpec += 1
			local card = ItemTooltipComponent.createCard(sc, sp, {
				height = if qty > 0 then 96 else 84,
				rightBadge = if qty > 0 then ("x" .. tostring(qty)) else "x0",
				actionPadRight = if qty > 0 then 104 else 0,
			})
			ctx.tag(card, "TarosCard")
			if qty > 0 then
				local useBtn = Instance.new("TextButton")
				useBtn.Size = UDim2.fromOffset(92, 44)
				useBtn.Position = UDim2.new(1, -100, 1, -50)
				useBtn.TextSize = 11
				useBtn.TextStrokeTransparency = 1
				useBtn.Text = "USE"
				useBtn.Parent = card
				ctx.styleCorner(useBtn, 5)
				ctx.styleStroke(useBtn, Color3.fromRGB(112, 204, 148), 1.0)
				ctx.tag(useBtn, "TarosButtonPrimary")
				local spId = sp.id
				useBtn.MouseButton1Click:Connect(function() Remotes.getEvent("ItemAction"):FireServer({ action = "UseSpecialItem", itemId = spId }) end)
			end
		end
		if shownSpec == 0 then ctx.addLabel(sc, "No owned special utility items yet. Toggle Owned Only off to inspect all 7.", 28, "TarosCaption") end
	else
		-- Wardrobe (60 Boss Accessories, 20-Row Virtualized)
		ctx.addHeader(sc, "PASSIVE EQUIPMENT CAP MONITOR (AGGREGATED)", Color3.fromRGB(208, 178, 86), 22)
		ItemTooltipComponent.renderCapBar(sc, state and state.aggregatedEquip)
		ctx.addHeader(sc, "BOSS WEARABLE ACCESSORIES WARDROBE (60 · 1 SLOT · AUTO-SALVAGE DUPES)", Color3.fromRGB(192, 148, 214), 22)

		local ownedAccMap = p.ownedAccessories or {}
		local accPityMap = p.bossAccessoryPity or {}
		local eqAccId = p.equippedAccessoryId
		local filteredAccs: { any } = {}
		for _, bAcc in ipairs(BossAccessoryRegistry.ALL) do
			local isOwned = ownedAccMap[bAcc.id] == true
			local isEq = (eqAccId == bAcc.id)
			if not itemsOwnedOnly or isOwned or isEq then table.insert(filteredAccs, bAcc) end
		end

		if #filteredAccs == 0 then
			ctx.addLabel(sc, "No owned Boss Accessories yet. Toggle Owned Only off to inspect all 60.", 28, "TarosCaption")
		else
			ctx.renderVirtualizedWindow(sc, "VirtualizedAccessoriesScroller", filteredAccs, 96, 6, 360, function(slotFrame: Frame, bAcc: any, dataIdx: number)
				local isOwned = ownedAccMap[bAcc.id] == true
				local isEq = (eqAccId == bAcc.id)
				local card = ItemTooltipComponent.createCard(slotFrame, bAcc, {
					layoutOrder = dataIdx,
					height = 96,
					owned = isOwned,
					equipped = isEq,
					pityCurrent = accPityMap[bAcc.id] or 0,
					pityMax = bAcc.hardPityKills,
					actionPadRight = if isOwned or isEq then 104 else 0,
				})
				card.Size = UDim2.fromScale(1, 1)
				ctx.tag(card, "TarosCard")
				ctx.tag(card, TarosStyleSheet.getRarityClass(bAcc.rarity))
				if isOwned or isEq then
					local eqBtn = Instance.new("TextButton")
					eqBtn.Size = UDim2.fromOffset(92, 44)
					eqBtn.Position = UDim2.new(1, -100, 1, -50)
					eqBtn.TextSize = 11
					eqBtn.TextStrokeTransparency = 1
					eqBtn.Text = if isEq then "UNEQUIP" else "EQUIP"
					eqBtn.Parent = card
					ctx.styleCorner(eqBtn, 5)
					ctx.styleStroke(eqBtn, if isEq then Color3.fromRGB(204, 102, 108) else Color3.fromRGB(112, 204, 148), 1.0)
					ctx.tag(eqBtn, if isEq then "TarosButtonDanger" else "TarosButtonPrimary")
					local aId = bAcc.id
					eqBtn.MouseButton1Click:Connect(function()
						Remotes.getEvent("ItemAction"):FireServer({
							action = if isEq then "UnequipAccessory" else "EquipAccessory",
							accessoryId = aId,
						})
					end)
				end
			end)
		end
	end
end

return InventoryBagTabUI
