--!strict
-- JourneyMap Nautical Chart Modal (All 21 Islands + 2D Mini-Chart + Home Anchor Pin + Active Phenomenon)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Islands = require(Shared:WaitForChild("Islands"))
local QuestGiverAtlas = require(Shared:WaitForChild("QuestGiverAtlas"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local TarosStyleSheet: any = nil
do
	local okMod, mod = pcall(function() return script and script.Parent and script.Parent.Parent and script.Parent.Parent:FindFirstChild("TarosStyleSheet") end)
	if okMod and mod then
		local ok, loaded = pcall(require, mod)
		if ok then TarosStyleSheet = loaded end
	end
end
local function styleSetFill(inst: Instance?, c: Color3?)
	if TarosStyleSheet and type(TarosStyleSheet.setSemanticFill) == "function" then pcall(TarosStyleSheet.setSemanticFill, inst, c) end
end
local function styleSetInk(inst: Instance?, c: Color3?)
	if TarosStyleSheet and type(TarosStyleSheet.setSemanticInk) == "function" then pcall(TarosStyleSheet.setSemanticInk, inst, c) end
end

local JourneyMapTabUI = {}

function JourneyMapTabUI.render(ctx: any)
	local refs = ctx.getModalRefs()
	local modalContent = refs.modalContent
	local modalTitle = refs.modalTitle
	local modalSub = refs.modalSub

	ctx.clearChildren(modalContent)
	local state = ctx.getLatestState()
	local latestClock = ctx.getLatestClock()
	local p = state and state.profile
	local homeId = if p then p.homeIslandId else "north_docks"
	local dayInfo = if latestClock
		then string.format("Day %d/20 (%s) · Phenomenon: %s", latestClock.daySlot, if latestClock.isNight then "Night" else "Daylight", latestClock.activePhenomenonName or "None (Quiet Day)")
		else "First Sea Chart"

	modalTitle.Text = "JOURNEYMAP · FIRST SEA NAUTICAL CHART (21 ISLANDS)"
	modalSub.Text = dayInfo

	local playerPos: Vector3? = nil
	local ch = Players.LocalPlayer.Character
	local hrp = if ch then ch:FindFirstChild("HumanoidRootPart") else nil
	if hrp and hrp:IsA("BasePart") then playerPos = hrp.Position end

	local sc = ctx.makeScroller(modalContent)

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
	chart.BorderSizePixel = 0
	chart.Parent = sc
	ctx.styleCorner(chart, 7)
	ctx.styleStroke(chart, Color3.fromRGB(82, 128, 162), 1.2)
	ctx.tag(chart, "TarosPanelAlt")

	local chartLbl = Instance.new("TextLabel")
	chartLbl.Position = UDim2.fromOffset(8, 3)
	chartLbl.Size = UDim2.new(1, -16, 0, 14)
	chartLbl.BackgroundTransparency = 1
	chartLbl.TextXAlignment = Enum.TextXAlignment.Left
	chartLbl.TextSize = 10
	chartLbl.TextStrokeTransparency = 1
	chartLbl.Text = "FIRST SEA 2D CHART (21 ISLANDS · GOLD = YOU)"
	chartLbl.Parent = chart
	ctx.tag(chartLbl, "TarosCaption")

	for _, isl in ipairs(Islands.LIST) do
		local nx = 0.06 + ((isl.center.X - minX) / spanX) * 0.88
		local nz = 0.22 + ((isl.center.Z - minZ) / spanZ) * 0.68
		local pin = Instance.new("Frame")
		pin.AnchorPoint = Vector2.new(0.5, 0.5)
		pin.Position = UDim2.fromScale(nx, nz)
		pin.Size = if isl.id == homeId then UDim2.fromOffset(7, 7) else UDim2.fromOffset(5, 5)
		pin.BorderSizePixel = 0
		pin.Parent = chart
		ctx.styleCorner(pin, 4)
		if isl.id == homeId then
			ctx.tag(pin, "TarosHomePin")
		else
			styleSetFill(pin, ctx.clampMatteInk(isl.accentColor))
		end
	end

	if playerPos then
		local px = math.clamp(0.06 + ((playerPos.X - minX) / spanX) * 0.88, 0.04, 0.96)
		local pz = math.clamp(0.22 + ((playerPos.Z - minZ) / spanZ) * 0.68, 0.18, 0.92)
		local youPin = Instance.new("Frame")
		youPin.AnchorPoint = Vector2.new(0.5, 0.5)
		youPin.Position = UDim2.fromScale(px, pz)
		youPin.Size = UDim2.fromOffset(8, 8)
		youPin.BorderSizePixel = 0
		youPin.ZIndex = 3
		youPin.Parent = chart
		ctx.styleCorner(youPin, 4)
		ctx.tag(youPin, "TarosHighlightGold")
	end

	for _, isl in ipairs(Islands.LIST) do
		local isHome = (isl.id == homeId)
		local distTag = ""
		if playerPos then
			local d = math.floor((Vector3.new(playerPos.X, 0, playerPos.Z) - Vector3.new(isl.center.X, 0, isl.center.Z)).Magnitude)
			distTag = string.format(" · %d studs", d)
		end

		local row = Instance.new("Frame")
		row.Name = "IslandRow_" .. isl.id
		row.Size = UDim2.new(1, -8, 0, 60)
		row.Parent = sc
		ctx.styleCorner(row, 6)
		ctx.styleStroke(row, ctx.clampMatteInk(isl.accentColor), if isHome then 2.2 else 1.2)
		ctx.tag(row, if isHome then "TarosPanelAlt" else "TarosCard")

		local lbl = Instance.new("TextLabel")
		lbl.Position = UDim2.fromOffset(10, 6)
		lbl.Size = UDim2.new(1, -116, 0, 22)
		lbl.BackgroundTransparency = 1
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.TextTruncate = Enum.TextTruncate.AtEnd
		lbl.TextSize = 12
		lbl.TextStrokeTransparency = 1
		lbl.Text = string.format("#%d %s (Lv %d-%d)%s", isl.index, isl.name, isl.minLevel, isl.maxLevel, distTag)
		lbl.Parent = row
		ctx.tag(lbl, "TarosTitle")
		styleSetInk(lbl, if isl.index == 2 then Color3.fromRGB(214, 186, 88) else ctx.clampMatteInk(isl.accentColor))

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
			local questsList: { { [string]: any } } = qEntry.Quests :: any
			for _, qSpec in ipairs(questsList) do
				if (doneMap[qSpec.QuestId] or 0) > 0 then
					doneCnt += 1
				end
			end
			table.insert(metaParts, string.format("[!] (%d/%d)", doneCnt, #qEntry.Quests))
		end
		if isl.index == 2 then table.insert(metaParts, "[TAROT+ALEMBIC SANCTUM]") end
		if #metaParts == 0 then table.insert(metaParts, "First Sea Harbor") end

		local subLbl = Instance.new("TextLabel")
		subLbl.Position = UDim2.fromOffset(10, 30)
		subLbl.Size = UDim2.new(1, -116, 0, 22)
		subLbl.BackgroundTransparency = 1
		subLbl.TextXAlignment = Enum.TextXAlignment.Left
		subLbl.TextTruncate = Enum.TextTruncate.AtEnd
		subLbl.TextSize = 11
		subLbl.TextStrokeTransparency = 1
		subLbl.Text = table.concat(metaParts, " · ")
		subLbl.Parent = row
		ctx.tag(subLbl, "TarosCaption")

		local sail = Instance.new("TextButton")
		sail.Position = UDim2.new(1, -100, 0.5, -22)
		sail.Size = UDim2.fromOffset(92, 44)
		sail.TextSize = 11
		sail.TextStrokeTransparency = 1
		sail.Text = "SAIL TO"
		sail.Parent = row
		ctx.styleCorner(sail, 5)
		ctx.styleStroke(sail, Color3.fromRGB(28, 32, 44), 1.0)
		ctx.tag(sail, "TarosButtonPrimary")
		sail.MouseButton1Click:Connect(function()
			Remotes.getEvent("HarborAction"):FireServer({ action = "WarpIsland", islandId = isl.id })
			ctx.closeModal()
		end)
	end
end

return JourneyMapTabUI
