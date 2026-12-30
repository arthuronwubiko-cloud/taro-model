--!strict
-- Reusable Non-Glowing Item Tooltip Card & Global Cap Preview Bar (CP3B)
-- Strict UI Laws: TextStrokeTransparency = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, RGB <= 217.

local TarosStyleSheet = require(script.Parent:WaitForChild("TarosStyleSheet"))

local ItemTooltipComponent = {}

local RARITY_COLORS: { [string]: Color3 } = {
	Common = Color3.fromRGB(168, 178, 192),
	Uncommon = Color3.fromRGB(82, 188, 128),
	Rare = Color3.fromRGB(78, 162, 214),
	Legendary = Color3.fromRGB(204, 152, 68),
	Mythical = Color3.fromRGB(186, 98, 206),
}

local function addBorderStroke(parent: GuiObject, color: Color3, thickness: number)
	local st = Instance.new("UIStroke")
	st.Color = color
	st.Thickness = thickness
	st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	st.Parent = parent
end

local function addCorner(parent: GuiObject, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

local function getAccent(rarity: string?): Color3
	if typeof(rarity) == "string" then
		if RARITY_COLORS[rarity] then return RARITY_COLORS[rarity] end
		if string.find(rarity, "Grade 0") then
			return Color3.fromRGB(204, 168, 72)
		elseif string.find(rarity, "Grade 1") then
			return Color3.fromRGB(178, 108, 208)
		elseif string.find(rarity, "Grade 2") then
			return Color3.fromRGB(98, 168, 212)
		end
	end
	return Color3.fromRGB(142, 152, 168)
end

local function makeLabel(parent: Instance, text: string, size: UDim2, pos: UDim2, styleClass: string, textSize: number, color: Color3, wrap: boolean?): TextLabel
	local lbl = Instance.new("TextLabel")
	lbl.Size = size
	lbl.Position = pos
	lbl.BackgroundTransparency = 1
	lbl.TextSize = textSize
	lbl.TextStrokeTransparency = 1
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.TextYAlignment = Enum.TextYAlignment.Top
	lbl.TextWrapped = wrap == true
	lbl.Text = text
	lbl.Parent = parent
	TarosStyleSheet.tag(lbl, styleClass)
	TarosStyleSheet.setSemanticInk(lbl, color)
	return lbl
end

export type CardOptions = {
	layoutOrder: number?,
	height: number?,
	pityCurrent: number?,
	pityMax: number?,
	owned: boolean?,
	equipped: boolean?,
	quirkText: string?,
	rightBadge: string?,
	actionPadRight: number?,
}

function ItemTooltipComponent.createCard(parent: Instance, itemDef: any, opts: CardOptions?): Frame
	local o: CardOptions = (opts or {}) :: CardOptions
	local actPad = tonumber(o.actionPadRight) or 0
	local rarity = if typeof(itemDef.rarity) == "string" then itemDef.rarity elseif typeof(itemDef.grade) == "string" then itemDef.grade else "Common"
	local accent = getAccent(rarity)
	local cardH = o.height or (if o.quirkText or itemDef.drawbackDesc then 102 else 84)

	local card = Instance.new("Frame")
	card.Name = "ItemCard_" .. tostring(itemDef.id or "unknown")
	card.Size = UDim2.new(1, -6, 0, cardH)
	card.BorderSizePixel = 0
	card.LayoutOrder = o.layoutOrder or 0
	card.Parent = parent
	addCorner(card, 7)
	addBorderStroke(card, if o.equipped then Color3.fromRGB(208, 178, 86) else accent, if o.equipped then 1.8 else 1.1)
	TarosStyleSheet.tag(card, if o.equipped then "TarosTooltipChip" else "TarosCard")

	local seaStr = if itemDef.seaId then string.format("S%d", itemDef.seaId) else "S1"
	local header = string.format("[%s · %s] %s", rarity, seaStr, tostring(itemDef.name or itemDef.id))
	local hdrLbl = makeLabel(card, header, UDim2.new(1, -116, 0, 20), UDim2.fromOffset(8, 5), "TarosTitle", 12, accent, false)
	hdrLbl.TextTruncate = Enum.TextTruncate.AtEnd
	if RARITY_COLORS[rarity] then TarosStyleSheet.tag(hdrLbl, "Rarity" .. rarity) end

	local statusText = o.rightBadge or (if o.equipped then "EQUIPPED" elseif o.owned then "OWNED" else "")
	if statusText ~= "" then
		local badge = makeLabel(card, statusText, UDim2.fromOffset(102, 18), UDim2.new(1, -110, 0, 6), "TarosTitle", 11, if o.equipped then Color3.fromRGB(212, 186, 98) else Color3.fromRGB(118, 208, 152), false)
		badge.TextXAlignment = Enum.TextXAlignment.Right
	end

	-- Green stat buffs
	local buffText = tostring(itemDef.buffDesc or itemDef.tooltipDescription or "")
	local buffLbl = makeLabel(card, buffText, UDim2.new(1, -16 - actPad, 0, 30), UDim2.fromOffset(8, 26), "TarosBody", 11, Color3.fromRGB(122, 208, 146), true)
	buffLbl.TextTruncate = Enum.TextTruncate.AtEnd

	local yOff = 58
	-- Amber drawback / quirk if present
	local quirk = o.quirkText or itemDef.drawbackDesc
	if typeof(quirk) == "string" and quirk ~= "" then
		local quirkLbl = makeLabel(card, "Quirk: " .. quirk, UDim2.new(1, -16 - actPad, 0, 18), UDim2.fromOffset(8, yOff), "TarosBody", 11, Color3.fromRGB(214, 162, 72), false)
		quirkLbl.TextTruncate = Enum.TextTruncate.AtEnd
		yOff += 18
	end

	-- Source + 0.5x rate + live Pity counter
	local src = if typeof(itemDef.sourceLabel) == "string"
		then itemDef.sourceLabel
		elseif typeof(itemDef.bossName) == "string" then string.format("%s (%.1f%%)", itemDef.bossName, (tonumber(itemDef.dropChance) or 0) * 100)
		else "First Sea Compendium"
	local pityMax = o.pityMax or tonumber(itemDef.hardPityKills) or 0
	if pityMax > 0 then
		local pityCur = math.floor(tonumber(o.pityCurrent) or 0)
		src = string.format("%s · Pity %d/%d", src, pityCur, pityMax)
	end
	local srcLbl = makeLabel(card, src, UDim2.new(1, -16 - actPad, 0, 18), UDim2.fromOffset(8, yOff), "TarosCaption", 11, Color3.fromRGB(168, 178, 196), false)
	srcLbl.TextTruncate = Enum.TextTruncate.AtEnd

	return card
end

function ItemTooltipComponent.renderCapBar(parent: Instance, agg: any): Frame
	local a = if typeof(agg) == "table" then agg else {}
	local flags = if typeof(a.capFlags) == "table" then a.capFlags else {}
	local bar = Instance.new("Frame")
	bar.Name = "GlobalCapBar"
	bar.Size = UDim2.new(1, -6, 0, 38)
	bar.BorderSizePixel = 0
	bar.Parent = parent
	addCorner(bar, 6)
	local anyCapped = (flags.cdrCapped == true) or (flags.drCapped == true) or (flags.dodgeCapped == true)
	addBorderStroke(bar, if anyCapped then Color3.fromRGB(212, 178, 72) else Color3.fromRGB(82, 102, 132), if anyCapped then 1.6 else 1.0)
	TarosStyleSheet.tag(bar, "TarosPanelAlt")

	local cdrPct = math.floor((tonumber(a.cdr) or 0) * 100 + 0.5)
	local drPct = math.floor((tonumber(a.passiveDr) or 0) * 100 + 0.5)
	local bonusDodges = math.floor(tonumber(a.bonusForesightDodges or a.bonusInstinctDodges) or 0)

	local cdrCol = if flags.cdrCapped then Color3.fromRGB(214, 184, 78) else Color3.fromRGB(162, 208, 216)
	local drCol = if flags.drCapped then Color3.fromRGB(214, 184, 78) else Color3.fromRGB(122, 208, 146)
	local dgCol = if flags.dodgeCapped then Color3.fromRGB(214, 184, 78) else Color3.fromRGB(178, 168, 214)

	local l1 = makeLabel(bar, string.format("CDR: -%d%% / -28%%", cdrPct), UDim2.new(0.33, -6, 1, 0), UDim2.fromOffset(8, 0), "TarosBody", 11, cdrCol, false)
	l1.TextXAlignment = Enum.TextXAlignment.Center
	l1.TextYAlignment = Enum.TextYAlignment.Center
	local l2 = makeLabel(bar, string.format("DR: %d%% / 45%%", drPct), UDim2.new(0.33, -6, 1, 0), UDim2.new(0.33, 3, 0, 0), "TarosBody", 11, drCol, false)
	l2.TextXAlignment = Enum.TextXAlignment.Center
	l2.TextYAlignment = Enum.TextYAlignment.Center
	local l3 = makeLabel(bar, string.format("Dodges: +%d / +4", bonusDodges), UDim2.new(0.34, -8, 1, 0), UDim2.new(0.66, 0, 0, 0), "TarosBody", 11, dgCol, false)
	l3.TextXAlignment = Enum.TextXAlignment.Center
	l3.TextYAlignment = Enum.TextYAlignment.Center

	return bar
end

return ItemTooltipComponent
