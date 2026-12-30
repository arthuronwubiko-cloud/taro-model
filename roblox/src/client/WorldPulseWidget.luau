--!strict
-- Collapsible Top-Bar World Pulse Widget (Name = "WorldPulseWidget" matching EasyGamepadUINavigator).
-- Displays compact 4h Spirit Herb Stock countdown, active Sea Weather cell, active 25m Flashpoint,
-- and 40m Event countdown. Expands cleanly on click/tap/ButtonA.
-- 2026 UI Guardrails: DeviceSafeInsets, >= 44px targets, TarosStyleSheet.tag,
-- TextStrokeTransparency = 1, ApplyStrokeMode.Border, matte RGB <= 217.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))
local TarosStyleSheet: any = nil
do
	local mod = script.Parent:FindFirstChild("TarosStyleSheet")
	if mod then
		local ok, loaded = pcall(require, mod)
		if ok then TarosStyleSheet = loaded end
	end
end

export type WorldPulsePayload = {
	kind: string?,
	active: boolean?,
	flashpoint: {
		id: string?,
		kind: string?,
		name: string?,
		summary: string?,
		islandId: string?,
		x: number?,
		z: number?,
		remainingSec: number?,
		durationSec: number?,
		wave: number?,
		maxWaves: number?,
	}?,
	nextFlashpointSec: number?,
	herbStockRemainingSec: number?,
	weatherCell: string?,
	weatherDisplayName: string?,
	weatherStormBonusPct: number?,
	eventName: string?,
	eventRemainingSec: number?,
	dayRemainingSec: number?,
	isNight: boolean?,
	text: string?,
}

local WorldPulseWidget = {}

local gui: ScreenGui? = nil
local rootFrame: Frame? = nil
local expandedPanel: Frame? = nil
local compactSummaryLabel: TextLabel? = nil
local stockRowLabel: TextLabel? = nil
local weatherRowLabel: TextLabel? = nil
local flashpointRowLabel: TextLabel? = nil
local eventRowLabel: TextLabel? = nil
local featRowLabel: TextLabel? = nil
local isExpanded = false
local lastPayload: WorldPulsePayload? = nil
local lastFeatText = "No cross-server feats yet."
local pulseConn: RBXScriptConnection? = nil

local function formatMMSS(totalSec: number?): string
	local s = math.max(0, math.floor(tonumber(totalSec) or 0))
	local h = math.floor(s / 3600)
	local m = math.floor((s % 3600) / 60)
	local sec = s % 60
	if h > 0 then return string.format("%dh %02dm", h, m) end
	return string.format("%02d:%02d", m, sec)
end

local function tag(inst: Instance?, className: string)
	if TarosStyleSheet and type(TarosStyleSheet.tag) == "function" then pcall(TarosStyleSheet.tag, inst, className) end
end

local function addBorderStroke(parent: GuiObject, color: Color3, thickness: number): UIStroke
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = color
	stroke.Thickness = thickness
	stroke.Parent = parent
	return stroke
end

local function addCorner(parent: GuiObject, radiusPx: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radiusPx)
	corner.Parent = parent
end

local PULSE_FALLBACK_TOKENS = {
	panel = Color3.fromRGB(16, 18, 26),
	card = Color3.fromRGB(22, 24, 34),
	buttonBg = Color3.fromRGB(30, 34, 48),
	primaryBg = Color3.fromRGB(214, 172, 48),
	primaryInk = Color3.fromRGB(16, 16, 22),
	titleInk = Color3.fromRGB(214, 186, 98),
	bodyInk = Color3.fromRGB(214, 214, 216),
}

local function hasStyleSheet(): boolean return TarosStyleSheet ~= nil and type(TarosStyleSheet.tag) == "function" end

local function makeLabel(parent: Instance, name: string, size: UDim2, pos: UDim2, text: string, styleClass: string, textSize: number, alignX: Enum.TextXAlignment?): TextLabel
	local lbl = Instance.new("TextLabel")
	lbl.Name = name
	lbl.Size = size
	lbl.Position = pos
	lbl.BackgroundTransparency = 1
	lbl.Text = text
	lbl.TextSize = textSize
	lbl.TextStrokeTransparency = 1
	lbl.TextWrapped = true
	lbl.TextTruncate = Enum.TextTruncate.AtEnd
	lbl.ClipsDescendants = true
	lbl.TextXAlignment = alignX or Enum.TextXAlignment.Left
	lbl.TextYAlignment = Enum.TextYAlignment.Center
	lbl.Parent = parent
	if hasStyleSheet() then
		tag(lbl, styleClass)
	else
		lbl.TextColor3 = PULSE_FALLBACK_TOKENS.bodyInk
	end
	return lbl
end

local function updateUiText()
	local data = lastPayload
	if not data then return end
	local stockText = formatMMSS(data.herbStockRemainingSec)
	local weatherName = if typeof(data.weatherDisplayName) == "string" and data.weatherDisplayName ~= "" then data.weatherDisplayName else "Calm Seas"
	local bonusPct = math.floor(tonumber(data.weatherStormBonusPct) or 0)
	local weatherDetail = if bonusPct > 0 then string.format("%s (+%d%% Loot)", weatherName, bonusPct) else weatherName

	local fpText = string.format("Next in %s", formatMMSS(data.nextFlashpointSec))
	if data.flashpoint and typeof(data.flashpoint.name) == "string" then fpText = string.format("%s (%s)", data.flashpoint.name, formatMMSS(data.flashpoint.remainingSec)) end

	local eventName = if typeof(data.eventName) == "string" and data.eventName ~= "" then data.eventName else "Quiet Tide"
	local eventText = string.format("%s (%s)", eventName, formatMMSS(data.eventRemainingSec or data.dayRemainingSec))

	if compactSummaryLabel then
		local compactFp = if data.flashpoint and typeof(data.flashpoint.remainingSec) == "number" then ("FP " .. formatMMSS(data.flashpoint.remainingSec)) else ("FP " .. formatMMSS(data.nextFlashpointSec))
		compactSummaryLabel.Text = string.format("Stock %s  |  %s  |  %s", stockText, weatherName, compactFp)
	end
	if stockRowLabel then stockRowLabel.Text = "Herb Stock (4h): " .. stockText end
	if weatherRowLabel then weatherRowLabel.Text = "Sea Weather: " .. weatherDetail end
	if flashpointRowLabel then flashpointRowLabel.Text = "Flashpoint (25m): " .. fpText end
	if eventRowLabel then eventRowLabel.Text = "Sea Event (40m): " .. eventText end
	if featRowLabel then featRowLabel.Text = lastFeatText end
end

function WorldPulseWidget.setExpanded(expand: boolean)
	isExpanded = expand
	if expandedPanel then expandedPanel.Visible = expand end
	if rootFrame then
		rootFrame.Size = if expand then UDim2.fromOffset(336, 224) else UDim2.fromOffset(336, 48)
		local toggle = rootFrame:FindFirstChild("ToggleWorldPulseButton")
		local badge = toggle and toggle:FindFirstChild("ExpandBadge")
		if badge and badge:IsA("TextLabel") then badge.Text = if expand then "-" else "+" end
	end
end

function WorldPulseWidget.toggleExpanded() WorldPulseWidget.setExpanded(not isExpanded) end

function WorldPulseWidget.applyPayload(payload: WorldPulsePayload)
	if typeof(payload) ~= "table" then return end
	if payload.kind == "GlobalFeat" then
		if typeof(payload.text) == "string" and payload.text ~= "" then
			lastFeatText = string.sub(payload.text, 1, 120)
			if featRowLabel then featRowLabel.Text = lastFeatText end
		end
		return
	end
	lastPayload = payload
	updateUiText()
end

function WorldPulseWidget.init(parentPlayerGui: PlayerGui?): ScreenGui?
	if gui and gui.Parent then return gui end
	local localPlayer = Players.LocalPlayer
	local playerGui = parentPlayerGui or (if localPlayer then localPlayer:WaitForChild("PlayerGui") :: PlayerGui else nil)
	if not playerGui then return nil end
	local styled = hasStyleSheet()

	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "WorldPulseWidget"
	screenGui.ResetOnSpawn = false
	screenGui.DisplayOrder = 14
	screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	pcall(function() screenGui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets end)
	screenGui.Parent = playerGui

	local container = Instance.new("Frame")
	container.Name = "WorldPulseContainer"
	container.AnchorPoint = Vector2.new(0.5, 0)
	container.Position = UDim2.new(0.5, 0, 0, 8)
	container.Size = UDim2.fromOffset(336, 48)
	container.BackgroundTransparency = 0.08
	container.BorderSizePixel = 0
	container.ClipsDescendants = true
	container.Parent = screenGui
	addCorner(container, 10)
	addBorderStroke(container, Color3.fromRGB(178, 148, 68), 1.5)
	if styled then
		tag(container, "TarosPanel")
	else
		container.BackgroundColor3 = PULSE_FALLBACK_TOKENS.panel
	end

	local sizeConstraint = Instance.new("UISizeConstraint")
	sizeConstraint.MinSize = Vector2.new(260, 48)
	sizeConstraint.MaxSize = Vector2.new(360, 232)
	sizeConstraint.Parent = container

	-- Compact toggle button (>= 44px height for mobile/gamepad comfort)
	local toggleBtn = Instance.new("TextButton")
	toggleBtn.Name = "ToggleWorldPulseButton"
	toggleBtn.Size = UDim2.new(1, 0, 0, 48)
	toggleBtn.Position = UDim2.fromOffset(0, 0)
	toggleBtn.BackgroundTransparency = 1
	toggleBtn.BorderSizePixel = 0
	toggleBtn.Text = ""
	toggleBtn.TextStrokeTransparency = 1
	toggleBtn.ClipsDescendants = true
	toggleBtn.Selectable = true
	toggleBtn.AutoButtonColor = false
	toggleBtn.Parent = container
	tag(toggleBtn, "TarosButton")
	toggleBtn.Activated:Connect(function() WorldPulseWidget.toggleExpanded() end)

	compactSummaryLabel = makeLabel(toggleBtn, "CompactSummary", UDim2.new(1, -56, 1, 0), UDim2.fromOffset(12, 0), "Stock --:--  |  Calm Seas  |  FP --:--", "TarosBody", 13, Enum.TextXAlignment.Left)

	local expandBadge = makeLabel(toggleBtn, "ExpandBadge", UDim2.fromOffset(36, 44), UDim2.new(1, -42, 0, 2), "+", "TarosTitle", 16, Enum.TextXAlignment.Center)
	if styled then
		tag(expandBadge, "TarosTitle")
	else
		expandBadge.TextColor3 = PULSE_FALLBACK_TOKENS.titleInk
	end

	-- Expanded detail drawer
	local panel = Instance.new("Frame")
	panel.Name = "WorldPulseDetails"
	panel.Size = UDim2.new(1, -16, 0, 166)
	panel.Position = UDim2.fromOffset(8, 52)
	panel.BorderSizePixel = 0
	panel.ClipsDescendants = true
	panel.Visible = false
	panel.Parent = container
	addCorner(panel, 8)
	addBorderStroke(panel, Color3.fromRGB(72, 82, 106), 1)
	if styled then
		tag(panel, "TarosCard")
	else
		panel.BackgroundColor3 = PULSE_FALLBACK_TOKENS.card
	end

	stockRowLabel = makeLabel(panel, "StockRow", UDim2.new(1, -16, 0, 22), UDim2.fromOffset(8, 6), "Herb Stock (4h): --:--", "TarosBody", 12)
	weatherRowLabel = makeLabel(panel, "WeatherRow", UDim2.new(1, -16, 0, 22), UDim2.fromOffset(8, 28), "Sea Weather: Calm Seas", "TarosBody", 12)
	flashpointRowLabel = makeLabel(panel, "FlashpointRow", UDim2.new(1, -16, 0, 22), UDim2.fromOffset(8, 50), "Flashpoint (25m): --:--", "TarosTitle", 12)
	eventRowLabel = makeLabel(panel, "EventRow", UDim2.new(1, -16, 0, 22), UDim2.fromOffset(8, 72), "Sea Event (40m): Quiet Tide", "TarosBody", 12)
	featRowLabel = makeLabel(panel, "FeatRow", UDim2.new(1, -16, 0, 22), UDim2.fromOffset(8, 94), lastFeatText, "TarosCaption", 11)

	-- Action buttons (>= 44px height; names aligned with EasyGamepadUINavigator)
	local trackBtn = Instance.new("TextButton")
	trackBtn.Name = "TrackFlashpointButton"
	trackBtn.Size = UDim2.new(0.48, -4, 0, 44)
	trackBtn.Position = UDim2.fromOffset(8, 118)
	trackBtn.Text = "Track Flashpoint"
	trackBtn.TextSize = 12
	trackBtn.TextTruncate = Enum.TextTruncate.AtEnd
	trackBtn.ClipsDescendants = true
	trackBtn.TextStrokeTransparency = 1
	trackBtn.BorderSizePixel = 0
	trackBtn.Selectable = true
	trackBtn.Parent = panel
	addCorner(trackBtn, 6)
	addBorderStroke(trackBtn, Color3.fromRGB(178, 142, 42), 1)
	if styled then
		tag(trackBtn, "TarosButtonPrimary")
	else
		trackBtn.BackgroundColor3 = PULSE_FALLBACK_TOKENS.primaryBg
		trackBtn.TextColor3 = PULSE_FALLBACK_TOKENS.primaryInk
	end
	trackBtn.Activated:Connect(function()
		local fp = if lastPayload then lastPayload.flashpoint else nil
		if fp and typeof(fp.islandId) == "string" and fp.islandId ~= "" then pcall(function()
			Remotes.getEvent("SeaMapBoardAction"):FireServer({
				action = "PinWaypoint",
				islandId = fp.islandId,
			})
		end) end
	end)

	local dismissBtn = Instance.new("TextButton")
	dismissBtn.Name = "DismissButton"
	dismissBtn.Size = UDim2.new(0.48, -4, 0, 44)
	dismissBtn.Position = UDim2.new(0.52, -4, 0, 118)
	dismissBtn.Text = "Collapse"
	dismissBtn.TextSize = 12
	dismissBtn.TextTruncate = Enum.TextTruncate.AtEnd
	dismissBtn.ClipsDescendants = true
	dismissBtn.TextStrokeTransparency = 1
	dismissBtn.BorderSizePixel = 0
	dismissBtn.Selectable = true
	dismissBtn.Parent = panel
	addCorner(dismissBtn, 6)
	addBorderStroke(dismissBtn, Color3.fromRGB(72, 82, 106), 1)
	if styled then
		tag(dismissBtn, "TarosButton")
	else
		dismissBtn.BackgroundColor3 = PULSE_FALLBACK_TOKENS.buttonBg
		dismissBtn.TextColor3 = PULSE_FALLBACK_TOKENS.bodyInk
	end
	dismissBtn.Activated:Connect(function() WorldPulseWidget.setExpanded(false) end)

	gui = screenGui
	rootFrame = container
	expandedPanel = panel

	-- Bind WorldPulseSync remote
	pcall(function()
		if pulseConn then pulseConn:Disconnect() end
		local ev = Remotes.getEvent("WorldPulseSync")
		pulseConn = ev.OnClientEvent:Connect(function(payload: any)
			if typeof(payload) == "table" then WorldPulseWidget.applyPayload(payload) end
		end)
	end)

	return screenGui
end

function WorldPulseWidget.destroy()
	if pulseConn then
		pulseConn:Disconnect()
		pulseConn = nil
	end
	if gui then
		gui:Destroy()
		gui = nil
	end
	rootFrame = nil
	expandedPanel = nil
	compactSummaryLabel = nil
	stockRowLabel = nil
	weatherRowLabel = nil
	flashpointRowLabel = nil
	eventRowLabel = nil
	featRowLabel = nil
end

return WorldPulseWidget
