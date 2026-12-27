--!strict
-- Dynamic 158-Title Specialist Vault Modal (Search, Unlocked Filter, 4-Col Category Grid & 20-Row Virtualizer)
-- Preserves VirtualizedTitlesScroller, TitlesSearchBox, TitlesUnlockedFilterBtn, TitleCat_*, TitleRow_*.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local TitleRegistry = require(Shared:WaitForChild("TitleRegistry"))
local Remotes = require(Shared:WaitForChild("Remotes"))

local TitlesTabUI = {}

function TitlesTabUI.render(ctx: any)
	local refs = ctx.getModalRefs()
	local modalContent = refs.modalContent
	local modalTitle = refs.modalTitle
	local modalSub = refs.modalSub

	ctx.clearChildren(modalContent)
	local state = ctx.getLatestState()
	local p = state and state.profile
	if not p then
		return
	end

	local filters = ctx.getTabFilters()
	local titleSearchQuery = filters.titleSearchQuery
	local titleUnlockedOnly = filters.titleUnlockedOnly
	local titleCategoryFilter = filters.titleCategoryFilter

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
	modalSub.Text = string.format(
		"Unlocked: %d / %d (%d / %d Public Codex) · Equip in #0 Sanctuary or #6 Wrecked Galley",
		unlockedCount, totalTitles, publicUnlocked, publicTotal
	)

	local sc = ctx.makeScroller(modalContent)

	local topRow = Instance.new("Frame")
	topRow.Size = UDim2.new(1, -8, 0, 44)
	topRow.BackgroundTransparency = 1
	topRow.Parent = sc

	local uneq = Instance.new("TextButton")
	uneq.Name = "TitlesUnequipBtn"
	uneq.Size = UDim2.new(0.49, -2, 0, 44)
	uneq.TextSize = 12
	uneq.TextWrapped = true
	uneq.TextStrokeTransparency = 1
	uneq.Text = "UNEQUIP TITLE"
	uneq.Parent = topRow
	ctx.styleCorner(uneq, 6)
	ctx.styleStroke(uneq, Color3.fromRGB(196, 86, 94), 1.1)
	ctx.tag(uneq, "TarosButtonDanger")
	uneq.MouseButton1Click:Connect(function()
		Remotes.getEvent("TitleAction"):FireServer({ action = "Unequip" })
	end)

	local whiteBtn = Instance.new("TextButton")
	whiteBtn.Name = "TitlesPlainWhiteBtn"
	whiteBtn.Position = UDim2.new(0.51, 2, 0, 0)
	whiteBtn.Size = UDim2.new(0.49, -2, 0, 44)
	whiteBtn.TextSize = 12
	whiteBtn.TextWrapped = true
	whiteBtn.TextStrokeTransparency = 1
	whiteBtn.Text = if p.titlePlainWhite then "COLOR MODE: PLAIN WHITE" else "COLOR MODE: CUSTOM / GRADIENT"
	whiteBtn.Parent = topRow
	ctx.styleCorner(whiteBtn, 6)
	ctx.styleStroke(whiteBtn, Color3.fromRGB(112, 122, 146), 1.1)
	ctx.tag(whiteBtn, "TarosButton")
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
	searchBox.TextSize = 12
	searchBox.TextStrokeTransparency = 1
	searchBox.PlaceholderColor3 = Color3.fromRGB(132, 142, 158)
	searchBox.PlaceholderText = "Search titles (name, #, category)..."
	searchBox.ClearTextOnFocus = false
	searchBox.Text = titleSearchQuery
	searchBox.Parent = filterRow
	ctx.styleCorner(searchBox, 6)
	ctx.styleStroke(searchBox, Color3.fromRGB(96, 152, 198), 1.2)
	ctx.tag(searchBox, "TarosPanelAlt")
	ctx.tag(searchBox, "TarosBody")
	searchBox.FocusLost:Connect(function()
		ctx.setTitleSearchQuery(searchBox.Text)
		ctx.resetModalScroll("Titles")
		TitlesTabUI.render(ctx)
	end)

	local unlockedBtn = Instance.new("TextButton")
	unlockedBtn.Name = "TitlesUnlockedFilterBtn"
	unlockedBtn.Position = UDim2.new(0.65, 0, 0, 0)
	unlockedBtn.Size = UDim2.new(0.35, 0, 0, 44)
	unlockedBtn.TextSize = 11
	unlockedBtn.TextWrapped = true
	unlockedBtn.TextStrokeTransparency = 1
	unlockedBtn.Text = if titleUnlockedOnly then "UNLOCKED ONLY [ON]" else "UNLOCKED ONLY"
	unlockedBtn.Parent = filterRow
	ctx.styleCorner(unlockedBtn, 6)
	ctx.styleStroke(unlockedBtn, if titleUnlockedOnly then Color3.fromRGB(92, 198, 138) else Color3.fromRGB(78, 88, 112), 1.2)
	ctx.tag(unlockedBtn, if titleUnlockedOnly then "TarosButtonPrimary" else "TarosButton")
	unlockedBtn.MouseButton1Click:Connect(function()
		ctx.setTitleUnlockedOnly(not titleUnlockedOnly)
		ctx.resetModalScroll("Titles")
		TitlesTabUI.render(ctx)
	end)

	-- Wrapped 4-Column Category Filter Grid (single vertical ModalScroller, zero horizontal clip)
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
		cBtn.TextSize = 10
		cBtn.TextWrapped = true
		cBtn.TextTruncate = Enum.TextTruncate.AtEnd
		cBtn.TextStrokeTransparency = 1
		cBtn.Text = catName
		cBtn.Parent = catGridFrame
		ctx.styleCorner(cBtn, 6)
		ctx.styleStroke(cBtn, if isSel then Color3.fromRGB(208, 178, 86) else Color3.fromRGB(72, 82, 106), 1.2)
		ctx.tag(cBtn, if isSel then "TarosButtonPrimary" else "TarosButton")
		cBtn.MouseButton1Click:Connect(function()
			ctx.setTitleCategoryFilter(catName)
			ctx.resetModalScroll("Titles")
			TitlesTabUI.render(ctx)
		end)
	end

	local queryLower = string.lower(string.gsub(titleSearchQuery, "^%s*(.-)%s*$", "%1"))
	local filteredTitles: { any } = {}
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
		table.insert(filteredTitles, def)
	end

	if #filteredTitles == 0 then
		ctx.addLabel(sc, "No titles match your current search or filter.", 28, "TarosCaption")
	else
		ctx.renderVirtualizedWindow(sc, "VirtualizedTitlesScroller", filteredTitles, 56, 6, 360, function(slotFrame: Frame, def: any)
			local isUnlocked = p.unlockedTitles and p.unlockedTitles[def.id] == true
			local isEq = (p.equippedTitleId == def.id)
			local row = Instance.new("Frame")
			row.Name = "TitleRow_" .. def.id
			row.Size = UDim2.fromScale(1, 1)
			row.Parent = slotFrame
			ctx.styleCorner(row, 6)
			ctx.styleStroke(
				row,
				if isEq then Color3.fromRGB(112, 198, 142) elseif isUnlocked then Color3.fromRGB(82, 92, 118) else Color3.fromRGB(44, 48, 62),
				1.0
			)
			ctx.tag(row, if isEq then "TarosPanelAlt" else "TarosCard")

			local lbl = Instance.new("TextLabel")
			lbl.Position = UDim2.fromOffset(10, 6)
			lbl.Size = UDim2.new(1, -116, 0, 20)
			lbl.BackgroundTransparency = 1
			lbl.TextXAlignment = Enum.TextXAlignment.Left
			lbl.TextTruncate = Enum.TextTruncate.AtEnd
			lbl.TextSize = 13
			lbl.TextStrokeTransparency = 1
			lbl.Text = string.format("%s %s (%s)", def.number, def.name, def.category)
			lbl.Parent = row
			ctx.tag(lbl, if isUnlocked then "TarosTitle" else "TarosCaption")
			if isUnlocked then
				lbl.TextColor3 = ctx.clampMatteInk(TitleRegistry.hexToColor3(def.hex))
			end

			local req = Instance.new("TextLabel")
			req.Position = UDim2.fromOffset(10, 28)
			req.Size = UDim2.new(1, -116, 0, 22)
			req.BackgroundTransparency = 1
			req.TextXAlignment = Enum.TextXAlignment.Left
			req.TextWrapped = true
			req.TextTruncate = Enum.TextTruncate.AtEnd
			req.TextSize = 11
			req.TextStrokeTransparency = 1
			req.Text = def.requirement
			req.Parent = row
			ctx.tag(req, "TarosCaption")

			local btn = Instance.new("TextButton")
			btn.Position = UDim2.new(1, -100, 0.5, -22)
			btn.Size = UDim2.fromOffset(92, 44)
			btn.TextSize = 11
			btn.TextStrokeTransparency = 1
			btn.Text = if isEq then "EQUIPPED" elseif isUnlocked then "EQUIP" else "LOCKED"
			btn.Parent = row
			ctx.styleCorner(btn, 5)
			ctx.styleStroke(btn, Color3.fromRGB(28, 32, 44), 1.0)
			ctx.tag(btn, if isUnlocked and not isEq then "TarosButtonPrimary" else "TarosButton")
			if isUnlocked and not isEq then
				btn.MouseButton1Click:Connect(function()
					Remotes.getEvent("TitleAction"):FireServer({ action = "Equip", titleId = def.id })
				end)
			end
		end)
	end
end

return TitlesTabUI
