--!strict
-- Naval Boat Dealer Showroom Modal (14 Collector Vessels: 9 First Sea + 5 Sea 2/3 Horizon)
-- Preserves BoatSeaFilterBar, BoatFilter_0..2, SpawnLastOwnedBoatBtn + GamepadPrimaryAction.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local NavalVesselRegistry = require(Shared:WaitForChild("NavalVesselRegistry"))
local Remotes = require(Shared:WaitForChild("Remotes"))

local BoatDealerModalUI = {}

function BoatDealerModalUI.render(ctx: any, sc: ScrollingFrame, meta: any)
	local refs = ctx.getModalRefs()
	local modalTitle = refs.modalTitle
	local modalSub = refs.modalSub
	local state = ctx.getLatestState()
	local p = state and state.profile

	local islId = (meta and meta.islandId) or "north_docks"
	local ownedBoats = (p and p.ownedBoats) or { Ship_Dinghy = true }
	local curSea = (p and p.currentSeaId) or 1
	local activeBoatSeaFilter = ctx.getTabFilters().activeBoatSeaFilter

	modalTitle.Text = "NICHE NAVAL SHOWROOM (14 COLLECTOR VESSELS)"
	modalSub.Text = "Permanent unlocks · 0 V| recall & 0 V| OOC deck repair at every dock."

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
		fBtn.TextSize = 11
		fBtn.TextWrapped = true
		fBtn.TextStrokeTransparency = 1
		fBtn.Text = fDef.label
		fBtn.Parent = seaBar
		ctx.styleCorner(fBtn, 6)
		ctx.styleStroke(fBtn, if isSel then Color3.fromRGB(208, 178, 86) else Color3.fromRGB(72, 82, 106), 1.2)
		ctx.tag(fBtn, if isSel then "TarosButtonPrimary" else "TarosButton")
		fBtn.MouseButton1Click:Connect(function()
			ctx.setActiveBoatSeaFilter(fDef.id)
			ctx.resetModalScroll("BoatDealer")
			ctx.rerenderCurrentModal()
		end)
	end

	local taggedPrimaryBoat = false
	local function addVesselCard(v: any)
		local isOwned = v.id == "Ship_Dinghy" or ownedBoats[v.id] == true
		local seaLocked = (not isOwned) and v.seaId > curSea
		local priceStr = if isOwned
			then "LAUNCH (0 V|)"
			elseif seaLocked then string.format(
				"SEA %d HORIZON (%d V|%s)",
				v.seaId,
				v.veritPrice,
				if v.tarotPrice > 0 then string.format(" + %d 𝕋", v.tarotPrice) else ""
			)
			elseif v.tarotPrice > 0 then string.format("UNLOCK %d V| + %d 𝕋", v.veritPrice, v.tarotPrice)
			elseif v.veritPrice == 0 then "UNLOCK FREE"
			else string.format("UNLOCK %d V|", v.veritPrice)

		local armTag = if v.isArmed then string.format("ARMED (%d)", #v.turrets) else "UNARMED"
		local btn = Instance.new("TextButton")
		if isOwned and not taggedPrimaryBoat then
			taggedPrimaryBoat = true
			btn.Name = "SpawnLastOwnedBoatBtn"
			btn:SetAttribute("GamepadPrimaryAction", true)
		else
			btn.Name = "VesselBtn_" .. v.id
		end
		btn.Size = UDim2.new(1, -8, 0, 62)
		btn.BorderSizePixel = 0
		btn.TextSize = 12
		btn.TextWrapped = true
		btn.TextXAlignment = Enum.TextXAlignment.Left
		btn.TextStrokeTransparency = 1
		btn.Text = string.format(
			"  %s [%s · %d s/s · %d HP · %.0f%% Arm · %d Seats] — %s\n  %s",
			v.name, armTag, v.speed, v.maxHullHp, v.armorPct * 100, v.seatCount, priceStr, v.kineticFeatureDesc
		)
		btn.Parent = sc
		ctx.styleCorner(btn, 6)
		ctx.styleStroke(
			btn,
			if isOwned then Color3.fromRGB(98, 198, 142) elseif v.tarotPrice > 0 then Color3.fromRGB(204, 172, 82) else Color3.fromRGB(92, 128, 162),
			1.1
		)
		ctx.tag(btn, if isOwned then "TarosPanelAlt" else "TarosCard")
		ctx.tag(btn, if isOwned then "TarosBody" elseif seaLocked then "TarosCaption" else "TarosBody")

		btn.MouseButton1Click:Connect(function()
			if isOwned then
				Remotes.getEvent("NavalAction"):FireServer({ action = "SpawnBoat", islandId = islId, boatId = v.id })
				ctx.closeModal()
			elseif not seaLocked then
				Remotes.getEvent("NavalAction"):FireServer({ action = "BuyBoat", islandId = islId, boatId = v.id })
				ctx.closeModal()
			end
		end)
	end

	if activeBoatSeaFilter == 0 or activeBoatSeaFilter == 1 then
		ctx.addHeader(sc, "FIRST SEA FLEET (9 VESSELS)", Color3.fromRGB(214, 186, 98), 22)
		for _, v in ipairs(NavalVesselRegistry.getBySea(1)) do
			addVesselCard(v)
		end
	end
	if activeBoatSeaFilter == 0 or activeBoatSeaFilter == 2 then
		ctx.addHeader(sc, "SECOND & THIRD SEA HORIZON (5 VESSELS)", Color3.fromRGB(164, 142, 212), 22)
		for _, v in ipairs(NavalVesselRegistry.getBySea(2)) do
			addVesselCard(v)
		end
		for _, v in ipairs(NavalVesselRegistry.getBySea(3)) do
			addVesselCard(v)
		end
	end
end

return BoatDealerModalUI
