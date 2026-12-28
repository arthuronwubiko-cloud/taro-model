--!strict
-- Concise 4.0s Post-Death Combat Breakdown Pill (Client Widget)
-- Listens to CombatRecapSync and renders killer, top damage sources %, and counter tip.
-- Strict UI Laws: DeviceSafeInsets, matte RGB <= 217, TextStrokeTransparency = 1,
-- ApplyStrokeMode = Enum.ApplyStrokeMode.Border, TarosStyleSheet.tag, >= 44px dismiss button,
-- Name = "CombatRecapWidget" matching EasyGamepadUINavigator.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))
local TarosStyleSheet = require(script.Parent:WaitForChild("TarosStyleSheet"))

export type RecapSource = {
	attackerName: string,
	sourceLabel: string,
	damage: number,
	hits: number,
	percent: number,
}

export type DeathRecap = {
	killerName: string,
	totalDamage: number,
	hitCount: number,
	topSources: { RecapSource },
	counterTip: string,
	displayDurationSec: number?,
	timestamp: number?,
}

local CombatRecapWidget = {}

CombatRecapWidget.AUTO_HIDE_SEC = 4.0
CombatRecapWidget.WIDGET_NAME = "CombatRecapWidget"
CombatRecapWidget.MAX_ROWS = 3

-- Strictly matte palette (every channel <= 217)
local COL_BG = Color3.fromRGB(18, 20, 28)
local COL_ROW_BG = Color3.fromRGB(28, 32, 44)
local COL_BORDER = Color3.fromRGB(168, 72, 76)
local COL_ACCENT = Color3.fromRGB(208, 168, 78)
local COL_TITLE = Color3.fromRGB(214, 108, 104)
local COL_BODY = Color3.fromRGB(212, 212, 214)
local COL_BAR_TRACK = Color3.fromRGB(36, 40, 52)
local COL_BAR_FILL = Color3.fromRGB(188, 76, 78)
local COL_TIP_BG = Color3.fromRGB(26, 30, 42)
local COL_TIP_TEXT = Color3.fromRGB(208, 188, 112)
local COL_BTN_BG = Color3.fromRGB(38, 44, 60)
local COL_BTN_BORDER = Color3.fromRGB(142, 152, 176)

local screenGui: ScreenGui? = nil
local pillFrame: Frame? = nil
local titleLabel: TextLabel? = nil
local tipLabel: TextLabel? = nil
local timerFill: Frame? = nil
local rowFrames: { { root: Frame, nameLbl: TextLabel, pctLbl: TextLabel, barFill: Frame } } = {}
local remoteConn: RBXScriptConnection? = nil
local dismissToken = 0
local timerTween: Tween? = nil
local focusedByWidget = false
local initialized = false

local function addCorner(parent: GuiObject, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

local function addBorderStroke(parent: GuiObject, color: Color3, thickness: number)
	local st = Instance.new("UIStroke")
	st.Color = color
	st.Thickness = thickness
	st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	st.Parent = parent
end

local function makeLabel(
	parent: Instance,
	name: string,
	text: string,
	size: UDim2,
	pos: UDim2,
	textSize: number,
	color: Color3,
	styleClass: string,
	alignX: Enum.TextXAlignment?,
	wrapped: boolean?
): TextLabel
	local lbl = Instance.new("TextLabel")
	lbl.Name = name
	lbl.Size = size
	lbl.Position = pos
	lbl.BackgroundTransparency = 1
	lbl.Text = text
	lbl.TextSize = textSize
	lbl.TextStrokeTransparency = 1
	lbl.TextXAlignment = alignX or Enum.TextXAlignment.Left
	lbl.TextYAlignment = Enum.TextYAlignment.Center
	lbl.TextWrapped = wrapped == true
	lbl.TextTruncate = Enum.TextTruncate.AtEnd
	lbl.Parent = parent
	local styleTag = TarosStyleSheet and TarosStyleSheet.tag
	if styleTag then
		styleTag(lbl, styleClass)
	else
		lbl.TextColor3 = color
		lbl.Font = Enum.Font.GothamBold
	end
	return lbl
end

local function getGamepadNavigator(): any?
	local mod = script.Parent:FindFirstChild("EasyGamepadUINavigator")
	if not mod then
		return nil
	end
	local ok, nav = pcall(require, mod)
	if ok then
		return nav
	end
	return nil
end

local function cancelTimerTween()
	if timerTween then
		local tw = timerTween
		timerTween = nil
		pcall(function()
			tw:Cancel()
		end)
	end
end

local function buildUi(targetParent: Instance)
	if screenGui and screenGui.Parent then
		return
	end
	local styleTag = TarosStyleSheet and TarosStyleSheet.tag

	local sg = Instance.new("ScreenGui")
	sg.Name = "CombatRecapScreenGui"
	sg.ResetOnSpawn = false
	sg.IgnoreGuiInset = false
	sg.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	sg.DisplayOrder = 45
	sg.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	sg.Parent = targetParent
	screenGui = sg

	local pill = Instance.new("Frame")
	pill.Name = CombatRecapWidget.WIDGET_NAME
	pill.AnchorPoint = Vector2.new(0.5, 0)
	pill.Position = UDim2.new(0.5, 0, 0, 64)
	pill.Size = UDim2.new(0, 344, 0, 166)
	pill.BackgroundTransparency = 0.06
	pill.BorderSizePixel = 0
	pill.ClipsDescendants = true
	pill.Visible = false
	pill.Parent = sg
	addCorner(pill, 10)
	addBorderStroke(pill, COL_BORDER, 1.5)
	if styleTag then
		styleTag(pill, "TarosPanel")
	else
		pill.BackgroundColor3 = COL_BG
	end
	pillFrame = pill

	local sizeConstraint = Instance.new("UISizeConstraint")
	sizeConstraint.MinSize = Vector2.new(280, 152)
	sizeConstraint.MaxSize = Vector2.new(380, 184)
	sizeConstraint.Parent = pill

	local hdr = makeLabel(
		pill,
		"Headline",
		"COMBAT RECAP",
		UDim2.new(1, -110, 0, 34),
		UDim2.fromOffset(12, 6),
		12,
		COL_TITLE,
		"TarosTitle",
		Enum.TextXAlignment.Left,
		false
	)
	titleLabel = hdr

	local dismissBtn = Instance.new("TextButton")
	dismissBtn.Name = "DismissButton"
	dismissBtn.AnchorPoint = Vector2.new(1, 0)
	dismissBtn.Position = UDim2.new(1, -8, 0, 4)
	dismissBtn.Size = UDim2.fromOffset(88, 44)
	dismissBtn.BorderSizePixel = 0
	dismissBtn.AutoButtonColor = true
	dismissBtn.Text = "DISMISS"
	dismissBtn.TextSize = 11
	dismissBtn.TextStrokeTransparency = 1
	dismissBtn.Parent = pill
	addCorner(dismissBtn, 8)
	addBorderStroke(dismissBtn, COL_BTN_BORDER, 1.2)
	if styleTag then
		styleTag(dismissBtn, "TarosButton")
	else
		dismissBtn.BackgroundColor3 = COL_BTN_BG
		dismissBtn.Font = Enum.Font.GothamBold
		dismissBtn.TextColor3 = COL_BODY
	end

	dismissBtn.Activated:Connect(function()
		CombatRecapWidget.dismiss()
	end)

	rowFrames = {}
	for i = 1, CombatRecapWidget.MAX_ROWS do
		local row = Instance.new("Frame")
		row.Name = "SourceRow_" .. tostring(i)
		row.Size = UDim2.new(1, -24, 0, 22)
		row.Position = UDim2.fromOffset(12, 48 + (i - 1) * 25)
		row.BorderSizePixel = 0
		row.Visible = false
		row.Parent = pill
		addCorner(row, 5)
		addBorderStroke(row, COL_BAR_TRACK, 1)
		if styleTag then
			styleTag(row, "TarosCard")
		else
			row.BackgroundColor3 = COL_ROW_BG
		end

		local track = Instance.new("Frame")
		track.Name = "BarTrack"
		track.Size = UDim2.new(1, 0, 1, 0)
		track.BackgroundTransparency = 1
		track.BorderSizePixel = 0
		track.ClipsDescendants = true
		track.Parent = row
		addCorner(track, 5)

		local fill = Instance.new("Frame")
		fill.Name = "BarFill"
		fill.Size = UDim2.fromScale(0, 1)
		fill.BackgroundTransparency = 0.72
		fill.BorderSizePixel = 0
		fill.Parent = track
		addCorner(fill, 5)
		if styleTag then
			styleTag(fill, "BarMastery")
		else
			fill.BackgroundColor3 = COL_BAR_FILL
		end

		local nameLbl = makeLabel(
			row,
			"SourceName",
			"",
			UDim2.new(1, -96, 1, 0),
			UDim2.fromOffset(8, 0),
			11,
			COL_BODY,
			"TarosBody",
			Enum.TextXAlignment.Left,
			false
		)

		local pctLbl = makeLabel(
			row,
			"SourcePct",
			"",
			UDim2.fromOffset(84, 22),
			UDim2.new(1, -90, 0, 0),
			11,
			COL_ACCENT,
			"TarosCaption",
			Enum.TextXAlignment.Right,
			false
		)

		table.insert(rowFrames, {
			root = row,
			nameLbl = nameLbl,
			pctLbl = pctLbl,
			barFill = fill,
		})
	end

	local tipBox = Instance.new("Frame")
	tipBox.Name = "CounterTipBox"
	tipBox.Size = UDim2.new(1, -24, 0, 28)
	tipBox.Position = UDim2.fromOffset(12, 126)
	tipBox.BorderSizePixel = 0
	tipBox.Parent = pill
	addCorner(tipBox, 6)
	addBorderStroke(tipBox, COL_ACCENT, 1)
	if styleTag then
		styleTag(tipBox, "TarosPanelAlt")
	else
		tipBox.BackgroundColor3 = COL_TIP_BG
	end

	local tipLbl = makeLabel(
		tipBox,
		"CounterTip",
		"TIP: Mix R-Parry (0.28s) and Q-Dodge i-frames.",
		UDim2.new(1, -12, 1, 0),
		UDim2.fromOffset(6, 0),
		10,
		COL_TIP_TEXT,
		"TarosCaption",
		Enum.TextXAlignment.Left,
		true
	)
	tipLabel = tipLbl

	local timerTrack = Instance.new("Frame")
	timerTrack.Name = "AutoHideTrack"
	timerTrack.AnchorPoint = Vector2.new(0, 1)
	timerTrack.Position = UDim2.new(0, 12, 1, -6)
	timerTrack.Size = UDim2.new(1, -24, 0, 3)
	timerTrack.BorderSizePixel = 0
	timerTrack.Parent = pill
	addCorner(timerTrack, 2)
	if styleTag then
		styleTag(timerTrack, "TarosDivider")
	else
		timerTrack.BackgroundColor3 = COL_BAR_TRACK
	end

	local tFill = Instance.new("Frame")
	tFill.Name = "AutoHideFill"
	tFill.Size = UDim2.fromScale(1, 1)
	tFill.BorderSizePixel = 0
	tFill.Parent = timerTrack
	addCorner(tFill, 2)
	if styleTag then
		styleTag(tFill, "BarMastery")
	else
		tFill.BackgroundColor3 = COL_ACCENT
	end
	timerFill = tFill
end

function CombatRecapWidget.dismiss()
	dismissToken += 1
	cancelTimerTween()
	if pillFrame then
		pillFrame.Visible = false
	end
	if focusedByWidget then
		focusedByWidget = false
		local nav = getGamepadNavigator()
		if nav and type(nav.onModalClosed) == "function" then
			pcall(nav.onModalClosed)
		end
	end
end

function CombatRecapWidget.show(recap: DeathRecap)
	if type(recap) ~= "table" then
		return
	end
	local pill = pillFrame
	if not pill then
		return
	end

	dismissToken += 1
	local myToken = dismissToken
	cancelTimerTween()

	local killer = if type(recap.killerName) == "string" and recap.killerName ~= "" then recap.killerName else "Unknown"
	local total = if type(recap.totalDamage) == "number" then math.floor(recap.totalDamage + 0.5) else 0
	if titleLabel then
		titleLabel.Text = string.format("DEFEATED · %s (%d DMG)", string.upper(killer), total)
	end

	local sources = if type(recap.topSources) == "table" then recap.topSources else {}
	for i, row in ipairs(rowFrames) do
		local src = sources[i]
		if src and type(src) == "table" then
			local sLabel = if type(src.sourceLabel) == "string" then src.sourceLabel else "Attack"
			local sDmg = if type(src.damage) == "number" then math.floor(src.damage + 0.5) else 0
			local sPct = if type(src.percent) == "number" then math.clamp(src.percent, 0, 100) else 0
			row.nameLbl.Text = sLabel
			row.pctLbl.Text = string.format("%d (%.0f%%)", sDmg, sPct)
			row.barFill.Size = UDim2.fromScale(sPct / 100, 1)
			row.root.Visible = true
		else
			row.root.Visible = false
		end
	end

	if tipLabel then
		local tip = if type(recap.counterTip) == "string" and recap.counterTip ~= ""
			then recap.counterTip
			else "Mix R-Parry (0.28s) and Q-Dodge i-frames."
		tipLabel.Text = "TIP: " .. tip
	end

	local duration = if type(recap.displayDurationSec) == "number" and recap.displayDurationSec > 0
		then recap.displayDurationSec
		else CombatRecapWidget.AUTO_HIDE_SEC

	pill.Visible = true

	if timerFill then
		timerFill.Size = UDim2.fromScale(1, 1)
		local ok, tw = pcall(function()
			local tweenInfo = TweenInfo.new(duration, Enum.EasingStyle.Linear, Enum.EasingDirection.Out)
			return TweenService:Create(timerFill :: Frame, tweenInfo, { Size = UDim2.fromScale(0, 1) })
		end)
		if ok and tw then
			timerTween = tw
			pcall(function()
				tw:Play()
			end)
		end
	end

	local nav = getGamepadNavigator()
	if nav and type(nav.focusOptionalModal) == "function" then
		local okFocus, focused = pcall(nav.focusOptionalModal, CombatRecapWidget.WIDGET_NAME, pill)
		focusedByWidget = okFocus and focused == true
	else
		focusedByWidget = false
	end

	task.delay(duration, function()
		if dismissToken == myToken then
			CombatRecapWidget.dismiss()
		end
	end)
end

function CombatRecapWidget.init(parentGui: Instance?)
	if initialized then
		return
	end
	initialized = true

	local target = parentGui
	if not target then
		local ok, pgui = pcall(function(): Instance?
			local lp = Players.LocalPlayer
			if not lp then
				return nil
			end
			return lp:WaitForChild("PlayerGui", 10)
		end)
		if ok then
			target = pgui
		end
	end
	if target then
		buildUi(target)
	end

	local okEv, ev = pcall(function()
		return Remotes.getEvent("CombatRecapSync")
	end)
	if okEv and ev then
		remoteConn = ev.OnClientEvent:Connect(function(payload: any)
			if type(payload) == "table" then
				CombatRecapWidget.show(payload :: DeathRecap)
			end
		end)
	end
end

function CombatRecapWidget.isVisible(): boolean
	return pillFrame ~= nil and pillFrame.Visible == true
end

function CombatRecapWidget.destroy()
	dismissToken += 1
	cancelTimerTween()
	if remoteConn then
		pcall(function()
			remoteConn:Disconnect()
		end)
		remoteConn = nil
	end
	if screenGui then
		pcall(function()
			screenGui:Destroy()
		end)
		screenGui = nil
	end
	pillFrame = nil
	titleLabel = nil
	tipLabel = nil
	timerFill = nil
	if focusedByWidget then
		focusedByWidget = false
		local nav = getGamepadNavigator()
		if nav and type(nav.onModalClosed) == "function" then
			pcall(nav.onModalClosed)
		end
	end
	rowFrames = {}
	initialized = false
end

return CombatRecapWidget
