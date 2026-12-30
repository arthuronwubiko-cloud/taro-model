--!strict
-- Safe-Zone Held Spirit Herb Pod Action Card ("HeldHerbPod")
--   * Matches EasyGamepadUINavigator modal name "HeldHerbPod"
--   * Contextual card ONLY while holding a Spirit Herb pod (never adds a 5th permanent hotbar slot)
--   * [Eat], [Store in Herb Vault], [Inspect Lore/Moves] buttons (>= 44px touch targets)
--   * 100% pure TarosStyleSheet consumer (ZERO inline BackgroundColor3/TextColor3/Font writes
--     outside `else` fallback blocks); DeviceSafeInsets, TextStrokeTransparency = 1, ApplyStrokeMode.Border.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))
local TarosStyleSheet = require(script.Parent:WaitForChild("TarosStyleSheet"))

local styleEngineAvailable = type(TarosStyleSheet) == "table" and type(TarosStyleSheet.tag) == "function"

local EasyGamepadUINavigator: any = nil
do
	local navMod = script.Parent:FindFirstChild("EasyGamepadUINavigator")
	if navMod then
		local ok, loaded = pcall(require, navMod)
		if ok then EasyGamepadUINavigator = loaded end
	end
end

local localPlayer = Players.LocalPlayer
if not localPlayer then return end

local playerGui = localPlayer:WaitForChild("PlayerGui") :: PlayerGui
local genreAction = Remotes.getEvent("GenreAction") :: RemoteEvent

local COL_BG = Color3.fromRGB(16, 18, 26)
local COL_PANEL_ALT = Color3.fromRGB(22, 26, 38)
local COL_GOLD = Color3.fromRGB(214, 174, 54)
local COL_GOLD_TEXT = Color3.fromRGB(16, 18, 24)
local COL_INK = Color3.fromRGB(214, 214, 216)
local COL_STROKE = Color3.fromRGB(82, 96, 124)

local function applyStyleClass(inst: GuiObject, styleClass: string, fallbackBg: Color3?, fallbackText: Color3?, fallbackFont: Enum.Font?)
	if styleEngineAvailable then
		TarosStyleSheet.tag(inst, styleClass)
	else
		local g: any = inst
		if fallbackBg then g.BackgroundColor3 = fallbackBg end
		if fallbackText then g.TextColor3 = fallbackText end
		if fallbackFont then g.Font = fallbackFont end
	end
end

local function setStatusClass(lbl: TextLabel, styleClass: string, exclusive: { string }, fallbackColor: Color3)
	if styleEngineAvailable then
		TarosStyleSheet.setClass(lbl, styleClass, exclusive)
	else
		lbl.TextColor3 = fallbackColor
	end
end

local function addCorner(parent: GuiObject, radius: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = parent
end

local function addBorderStroke(parent: GuiObject, color: Color3, thickness: number): UIStroke
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = color
	stroke.Thickness = thickness
	stroke.Parent = parent
	return stroke
end

local function makeLabel(name: string, parent: GuiObject, text: string, size: UDim2, pos: UDim2, textSize: number, styleClass: string, fallbackColor: Color3, fallbackFont: Enum.Font, xAlign: Enum.TextXAlignment?): TextLabel
	local lbl = Instance.new("TextLabel")
	lbl.Name = name
	lbl.Size = size
	lbl.Position = pos
	lbl.BackgroundTransparency = 1
	lbl.BorderSizePixel = 0
	lbl.Text = text
	lbl.TextSize = textSize
	lbl.TextStrokeTransparency = 1
	lbl.TextWrapped = true
	lbl.TextXAlignment = xAlign or Enum.TextXAlignment.Left
	lbl.TextYAlignment = Enum.TextYAlignment.Center
	lbl.Parent = parent
	applyStyleClass(lbl, styleClass, nil, fallbackColor, fallbackFont)
	return lbl
end

local function makeButton(name: string, parent: GuiObject, text: string, size: UDim2, fallbackBg: Color3, fallbackText: Color3, strokeColor: Color3, styleClass: string): TextButton
	local btn = Instance.new("TextButton")
	btn.Name = name
	btn.Size = size
	btn.BorderSizePixel = 0
	btn.AutoButtonColor = true
	btn.Text = text
	btn.TextSize = 14
	btn.TextStrokeTransparency = 1
	btn.TextWrapped = true
	btn.Selectable = true
	btn.Parent = parent
	addCorner(btn, 8)
	addBorderStroke(btn, strokeColor, 1.4)
	applyStyleClass(btn, styleClass, fallbackBg, fallbackText, Enum.Font.GothamBold)
	return btn
end

local existingGui = playerGui:FindFirstChild("HeldHerbPodGui")
if existingGui then existingGui:Destroy() end

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "HeldHerbPodGui"
screenGui.ResetOnSpawn = false
screenGui.IgnoreGuiInset = false
screenGui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screenGui.DisplayOrder = 22
screenGui.Parent = playerGui

if styleEngineAvailable then TarosStyleSheet.attach(screenGui) end

-- Main contextual Action Card (Name MUST match EasyGamepadUINavigator "HeldHerbPod")
local card = Instance.new("Frame")
card.Name = "HeldHerbPod"
card.AnchorPoint = Vector2.new(1, 1)
card.Position = UDim2.new(1, -18, 1, -96)
card.Size = UDim2.fromOffset(324, 246)
card.AutomaticSize = Enum.AutomaticSize.Y
card.BackgroundTransparency = 0.06
card.BorderSizePixel = 0
card.Visible = false
card.Parent = screenGui

addCorner(card, 12)
addBorderStroke(card, COL_GOLD, 1.8)
applyStyleClass(card, "TarosPanel", COL_BG, nil, nil)

local cardPad = Instance.new("UIPadding")
cardPad.PaddingTop = UDim.new(0, 12)
cardPad.PaddingBottom = UDim.new(0, 12)
cardPad.PaddingLeft = UDim.new(0, 14)
cardPad.PaddingRight = UDim.new(0, 14)
cardPad.Parent = card

local cardLayout = Instance.new("UIListLayout")
cardLayout.FillDirection = Enum.FillDirection.Vertical
cardLayout.SortOrder = Enum.SortOrder.LayoutOrder
cardLayout.Padding = UDim.new(0, 8)
cardLayout.Parent = card

-- Header Row
local header = Instance.new("Frame")
header.Name = "HeaderRow"
header.Size = UDim2.new(1, 0, 0, 48)
header.BackgroundTransparency = 1
header.BorderSizePixel = 0
header.LayoutOrder = 1
header.Parent = card

local titleLabel = makeLabel("PodTitle", header, "Spirit Herb Pod", UDim2.new(1, -52, 0, 24), UDim2.fromOffset(0, 0), 16, "TarosTitle", COL_GOLD, Enum.Font.GothamBlack, Enum.TextXAlignment.Left)

local subLabel = makeLabel("PodSubtitle", header, "Vault-Protected · Safe-Zone Action", UDim2.new(1, -52, 0, 20), UDim2.fromOffset(0, 24), 12, "TarosCaption", Color3.fromRGB(118, 198, 146), Enum.Font.Gotham, Enum.TextXAlignment.Left)
setStatusClass(subLabel, "TarosParityOk", { "TarosParityOk", "TarosParityBad" }, Color3.fromRGB(118, 198, 146))

local closeBtn = makeButton("ClosePodButton", header, "X", UDim2.fromOffset(44, 44), Color3.fromRGB(48, 30, 36), COL_INK, COL_STROKE, "TarosButtonDanger")
closeBtn.AnchorPoint = Vector2.new(1, 0)
closeBtn.Position = UDim2.new(1, 0, 0, 0)

-- Rarity / Status line
local statusLabel =
	makeLabel("StatusLabel", card, "Auto-vaults safely into your Herb Vault on death or logout.", UDim2.new(1, 0, 0, 28), UDim2.fromOffset(0, 0), 12, "TarosBody", Color3.fromRGB(172, 184, 202), Enum.Font.Gotham, Enum.TextXAlignment.Left)
statusLabel.LayoutOrder = 2

-- Action Buttons (>= 44px height each)
local actionsFrame = Instance.new("Frame")
actionsFrame.Name = "ActionsFrame"
actionsFrame.Size = UDim2.new(1, 0, 0, 150)
actionsFrame.AutomaticSize = Enum.AutomaticSize.Y
actionsFrame.BackgroundTransparency = 1
actionsFrame.BorderSizePixel = 0
actionsFrame.LayoutOrder = 3
actionsFrame.Parent = card

local actionsLayout = Instance.new("UIListLayout")
actionsLayout.FillDirection = Enum.FillDirection.Vertical
actionsLayout.SortOrder = Enum.SortOrder.LayoutOrder
actionsLayout.Padding = UDim.new(0, 6)
actionsLayout.Parent = actionsFrame

local eatBtn = makeButton("EatPodButton", actionsFrame, "Eat", UDim2.new(1, 0, 0, 46), COL_GOLD, COL_GOLD_TEXT, COL_GOLD, "TarosButtonPrimary")
eatBtn.LayoutOrder = 1
eatBtn:SetAttribute("GamepadPrimaryAction", true)

local storeBtn = makeButton("StorePodButton", actionsFrame, "Store in Herb Vault", UDim2.new(1, 0, 0, 46), Color3.fromRGB(30, 56, 72), COL_INK, COL_STROKE, "TarosButton")
storeBtn.LayoutOrder = 2

local inspectBtn = makeButton("InspectPodButton", actionsFrame, "Inspect Lore/Moves", UDim2.new(1, 0, 0, 46), Color3.fromRGB(38, 42, 62), COL_INK, COL_STROKE, "TarosButton")
inspectBtn.LayoutOrder = 3

-- Collapsible Lore & Moves inspection drawer
local inspectPanel = Instance.new("Frame")
inspectPanel.Name = "InspectPanel"
inspectPanel.Size = UDim2.new(1, 0, 0, 0)
inspectPanel.AutomaticSize = Enum.AutomaticSize.Y
inspectPanel.BorderSizePixel = 0
inspectPanel.LayoutOrder = 4
inspectPanel.Visible = false
inspectPanel.Parent = card

addCorner(inspectPanel, 8)
addBorderStroke(inspectPanel, COL_STROKE, 1.2)
applyStyleClass(inspectPanel, "TarosCard", COL_PANEL_ALT, nil, nil)

local inspectPad = Instance.new("UIPadding")
inspectPad.PaddingTop = UDim.new(0, 8)
inspectPad.PaddingBottom = UDim.new(0, 8)
inspectPad.PaddingLeft = UDim.new(0, 10)
inspectPad.PaddingRight = UDim.new(0, 10)
inspectPad.Parent = inspectPanel

local inspectText = makeLabel("InspectText", inspectPanel, "", UDim2.new(1, 0, 0, 0), UDim2.fromOffset(0, 0), 12, "TarosBody", COL_INK, Enum.Font.Gotham, Enum.TextXAlignment.Left)
inspectText.AutomaticSize = Enum.AutomaticSize.Y
inspectText.TextYAlignment = Enum.TextYAlignment.Top

local currentPodId: string? = nil
local isInspectOpen = false
local charToolConns: { RBXScriptConnection } = {}
local SUB_ZONE_GROUP = { "TarosParityOk", "TarosParityBad" }
local STATUS_GROUP = { "TarosHighlightGold", "TarosParityBad", "TarosBody" }

local function setCardVisible(visible: boolean)
	local wasVisible = card.Visible
	card.Visible = visible
	if not visible then
		inspectPanel.Visible = false
		isInspectOpen = false
	end
	if EasyGamepadUINavigator then
		if visible and not wasVisible then
			EasyGamepadUINavigator.onModalOpened("HeldHerbPod", card, nil, eatBtn)
		elseif not visible and wasVisible then
			EasyGamepadUINavigator.onModalClosed()
		end
	end
end

local function updateCardFromPod(pod: any, notice: string?)
	if typeof(pod) == "table" and pod.herbId then
		currentPodId = tostring(pod.herbId)
		local rarity = tostring(pod.rarity or "Common")
		local podName = tostring(pod.name or currentPodId)
		titleLabel.Text = podName
		local zoneText = if pod.inSafeZone == false then "Outside Safe Zone" else "Safe Zone · Vault-Protected"
		subLabel.Text = string.format("[%s] %s", rarity, zoneText)
		if pod.inSafeZone == false then
			setStatusClass(subLabel, "TarosParityBad", SUB_ZONE_GROUP, Color3.fromRGB(214, 152, 82))
		else
			setStatusClass(subLabel, "TarosParityOk", SUB_ZONE_GROUP, Color3.fromRGB(118, 198, 146))
		end
		if styleEngineAvailable and type(TarosStyleSheet.getRarityClass) == "function" then
			TarosStyleSheet.setClass(card, TarosStyleSheet.getRarityClass(rarity), { "RarityCommon", "RarityUncommon", "RarityRare", "RarityLegendary", "RarityMythical" })
		end
		statusLabel.Text = if notice and notice ~= "" then notice else "Auto-vaults safely into your Herb Vault on death or logout."
		setStatusClass(statusLabel, "TarosBody", STATUS_GROUP, Color3.fromRGB(172, 184, 202))
		setCardVisible(true)
	else
		currentPodId = nil
		setCardVisible(false)
	end
end

local function updateInspectPanel(summary: any)
	if typeof(summary) ~= "table" then return end
	local moves = summary.moves or {}
	local lines = {
		tostring(summary.lore or ""),
		"",
		"M1: " .. tostring(moves.m1Name or "Strike"),
		"Z: " .. tostring(moves.z or "-"),
		"X: " .. tostring(moves.x or "-"),
		"C: " .. tostring(moves.c or "-"),
		"V: " .. tostring(moves.v or "-"),
		"F: " .. tostring(moves.f or "-"),
		"G: " .. tostring(moves.g or "-"),
	}
	if typeof(summary.awakeningTrials) == "table" and #summary.awakeningTrials > 0 then
		table.insert(lines, "")
		table.insert(lines, "Open-World Move Awakening:")
		for _, rawTr in ipairs(summary.awakeningTrials :: { { unlocked: boolean?, awakenedTitle: string?, featLabel: string? } }) do
			local mark = if rawTr.unlocked then "[AWAKENED ★]" else "[Locked]"
			table.insert(lines, string.format("%s %s — %s", mark, tostring(rawTr.awakenedTitle), tostring(rawTr.featLabel)))
		end
	end
	inspectText.Text = table.concat(lines, "\n")
	isInspectOpen = true
	inspectPanel.Visible = true
	if not card.Visible then setCardVisible(true) end
end

eatBtn.Activated:Connect(function()
	statusLabel.Text = "Consuming Spirit Herb pod..."
	genreAction:FireServer({ action = "EatHeldPod" })
end)

storeBtn.Activated:Connect(function()
	statusLabel.Text = "Storing inside Herb Vault..."
	genreAction:FireServer({ action = "StoreHeldPod" })
end)

inspectBtn.Activated:Connect(function()
	if isInspectOpen then
		isInspectOpen = false
		inspectPanel.Visible = false
		return
	end
	statusLabel.Text = "Reading Spirit Herb lore & moves..."
	genreAction:FireServer({ action = "InspectHeldPod" })
end)

closeBtn.Activated:Connect(function() setCardVisible(false) end)

genreAction.OnClientEvent:Connect(function(payload: any)
	if typeof(payload) ~= "table" then return end
	local kind = payload.kind
	if kind == "HeldPodState" then
		updateCardFromPod(payload.pod, payload.notice)
	elseif kind == "HeldPodInspect" then
		updateInspectPanel(payload.summary)
	elseif kind == "AwakeningResult" and payload.message then
		statusLabel.Text = tostring(payload.message)
		if payload.ok then
			setStatusClass(statusLabel, "TarosHighlightGold", STATUS_GROUP, COL_GOLD)
		else
			setStatusClass(statusLabel, "TarosParityBad", STATUS_GROUP, Color3.fromRGB(214, 152, 82))
		end
	end
end)

local function findEquippedPodTool(container: Instance?): Tool?
	if not container then return nil end
	for _, child in ipairs(container:GetChildren()) do
		if child:IsA("Tool") and child:GetAttribute("HeldHerbPodId") ~= nil then return child :: Tool end
	end
	return nil
end

local function refreshFromTools()
	local tool = findEquippedPodTool(localPlayer.Character)
	if tool then
		local herbId = tostring(tool:GetAttribute("HeldHerbPodId"))
		local rarity = tostring(tool:GetAttribute("HeldHerbPodRarity") or "Common")
		if currentPodId ~= herbId or not card.Visible then
			local podInfo = {
				herbId = herbId,
				name = string.gsub(tool.Name, "^HerbPod_", ""),
				rarity = rarity,
				inSafeZone = true,
			}
			updateCardFromPod(podInfo, nil)
		end
		return
	end
	if currentPodId ~= nil and not findEquippedPodTool(localPlayer:FindFirstChildOfClass("Backpack")) then updateCardFromPod(nil, nil) end
end

local function clearToolConns()
	for _, conn in ipairs(charToolConns) do
		pcall(function() conn:Disconnect() end)
	end
	table.clear(charToolConns)
end

local function bindCharacter(char: Model)
	clearToolConns()
	table.insert(
		charToolConns,
		char.ChildAdded:Connect(function(child: Instance)
			if child:IsA("Tool") and child:GetAttribute("HeldHerbPodId") ~= nil then refreshFromTools() end
		end)
	)
	table.insert(
		charToolConns,
		char.ChildRemoved:Connect(function(child: Instance)
			if child:IsA("Tool") and child:GetAttribute("HeldHerbPodId") ~= nil then refreshFromTools() end
		end)
	)
	refreshFromTools()
end

if localPlayer.Character then bindCharacter(localPlayer.Character) end
localPlayer.CharacterAdded:Connect(bindCharacter)
