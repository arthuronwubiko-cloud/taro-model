--!strict
-- Promo Codes & UX Settings Modals (75-125% Scale, Live Pure-Token Theme Toggle, Fast Mode, Gamepad Comfort)
-- Preserves all named Settings controls tested by w6_ui_ux_audit & test_easy_gamepad_ux.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local GamepadComfortConfig = require(Shared:WaitForChild("GamepadComfortConfig"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local TarosStyleSheet = require(script.Parent.Parent:WaitForChild("TarosStyleSheet"))

local CodesAndSettingsTabUI = {}

function CodesAndSettingsTabUI.renderCodes(ctx: any)
	local refs = ctx.getModalRefs()
	local modalContent = refs.modalContent
	local modalTitle = refs.modalTitle
	local modalSub = refs.modalSub

	ctx.clearChildren(modalContent)
	local state = ctx.getLatestState()
	local p = state and state.profile
	local redeemedMap = (p and p.redeemedCodes) or {}

	modalTitle.Text = "REDEEM PROMO CODES"
	modalSub.Text = "Enter a Promo Code or tap a starter pill below (One-time per account · Zero '/' chat commands)."

	local sc = ctx.makeScroller(modalContent)

	local inputRow = Instance.new("Frame")
	inputRow.Size = UDim2.new(1, -8, 0, 46)
	inputRow.BackgroundTransparency = 1
	inputRow.Parent = sc

	local box = Instance.new("TextBox")
	box.Name = "PromoCodeInputBox"
	box.Position = UDim2.fromOffset(0, 1)
	box.Size = UDim2.new(0.68, -6, 0, 44)
	box.TextSize = 15
	box.TextStrokeTransparency = 1
	box.PlaceholderColor3 = Color3.fromRGB(132, 142, 158)
	box.PlaceholderText = "Enter Promo Code (e.g. TAROTS500)..."
	box.ClearTextOnFocus = false
	box.Text = ""
	box.Parent = inputRow
	ctx.styleCorner(box, 8)
	ctx.styleStroke(box, Color3.fromRGB(98, 198, 214), 1.5)
	ctx.tag(box, "TarosPanelAlt")
	ctx.tag(box, "TarosBody")

	local function submitCode()
		local trimmed = string.gsub(box.Text, "^%s*(.-)%s*$", "%1")
		if trimmed ~= "" then
			Remotes.getEvent("PromoCodeAction"):FireServer({ code = trimmed })
			box.Text = ""
		end
	end

	local btn = Instance.new("TextButton")
	btn.Name = "PromoCodeRedeemBtn"
	btn.Position = UDim2.new(0.68, 0, 0, 1)
	btn.Size = UDim2.new(0.32, 0, 0, 44)
	btn.TextSize = 14
	btn.TextStrokeTransparency = 1
	btn.Text = "REDEEM"
	btn.Parent = inputRow
	ctx.styleCorner(btn, 8)
	ctx.styleStroke(btn, Color3.fromRGB(108, 212, 148), 1.2)
	ctx.tag(btn, "TarosButtonPrimary")
	btn.MouseButton1Click:Connect(submitCode)
	box.FocusLost:Connect(function(enterPressed: boolean)
		if enterPressed then submitCode() end
	end)

	ctx.addHeader(sc, "STARTER PROMO CODES (TIER 1: LV 1 · TIER 2: LV 55 · TIER 3: LV 350):", Color3.fromRGB(214, 186, 98), 22)

	local playerLevel = math.floor(tonumber(p and p.level) or 1)
	local starterCodes: { { code: string, tier: number, minLevel: number } } = {
		{ code = "FIRSTSEA", tier = 1, minLevel = 1 },
		{ code = "HARBORTONIC", tier = 1, minLevel = 1 },
		{ code = "STATRESET", tier = 1, minLevel = 1 },
		{ code = "RELICHUNTER", tier = 2, minLevel = 55 },
		{ code = "FIRSTSEA2026", tier = 3, minLevel = 350 },
		{ code = "VERITSBOOST", tier = 3, minLevel = 350 },
		{ code = "LINEAGEREROLL", tier = 3, minLevel = 350 },
		{ code = "TAROTS500", tier = 3, minLevel = 350 },
		{ code = "AURA2X", tier = 3, minLevel = 350 },
	}
	local pillGridFrame = Instance.new("Frame")
	local pRows = math.ceil(#starterCodes / 2)
	pillGridFrame.Size = UDim2.new(1, -8, 0, pRows * 44 + (pRows - 1) * 6)
	pillGridFrame.BackgroundTransparency = 1
	pillGridFrame.Parent = sc

	local pGrid = Instance.new("UIGridLayout")
	pGrid.CellSize = UDim2.new(0.5, -4, 0, 44)
	pGrid.CellPadding = UDim2.fromOffset(6, 6)
	pGrid.FillDirection = Enum.FillDirection.Horizontal
	pGrid.FillDirectionMaxCells = 2
	pGrid.SortOrder = Enum.SortOrder.LayoutOrder
	pGrid.Parent = pillGridFrame

	for idx, entry in ipairs(starterCodes) do
		local codeStr = entry.code
		local isUsed = redeemedMap[codeStr] == true
		local isLocked = (not isUsed) and (playerLevel < entry.minLevel)
		local pill = Instance.new("TextButton")
		pill.Name = "PromoPill_" .. codeStr
		pill.LayoutOrder = idx
		pill.Size = UDim2.new(0.5, -4, 0, 44)
		pill.TextSize = 10
		pill.TextWrapped = true
		pill.TextStrokeTransparency = 1
		if isUsed then
			pill.Text = string.format("T%d · %s [REDEEMED]", entry.tier, codeStr)
		elseif isLocked then
			pill.Text = string.format("T%d · %s\n[UNLOCKS AT LV %d]", entry.tier, codeStr, entry.minLevel)
		else
			pill.Text = string.format("T%d · %s", entry.tier, codeStr)
		end
		pill.Parent = pillGridFrame
		ctx.styleCorner(pill, 6)
		ctx.styleStroke(pill, if isUsed then Color3.fromRGB(64, 70, 82) elseif isLocked then Color3.fromRGB(96, 86, 64) else Color3.fromRGB(96, 152, 198), 1.1)
		ctx.tag(pill, if isUsed or isLocked then "TarosCard" else "TarosButton")
		if isUsed or isLocked then ctx.tag(pill, "TarosCaption") end
		pill.MouseButton1Click:Connect(function()
			if not isUsed and not isLocked then box.Text = codeStr end
		end)
	end
end

function CodesAndSettingsTabUI.renderSettings(ctx: any, sc: ScrollingFrame)
	local refs = ctx.getModalRefs()
	local modalTitle = refs.modalTitle
	local modalSub = refs.modalSub
	local s = ctx.getSettings()

	modalTitle.Text = "UX SETTINGS · MOBILE SCALE, THEME & FAST MODE"
	modalSub.Text = "UI Scale (75% - 125% across all HUDs), StyleSheet Theme, Fast Mode & Controls Legend"

	local function saveSettings()
		local cur = ctx.getSettings()
		Remotes.getEvent("FeatureAction"):FireServer({
			action = "SaveSettings",
			mobileUiScale = cur.mobileScale,
			fastMode = cur.fastMode,
			uiTheme = cur.uiTheme,
			controllerSkillMode = cur.controllerSkillMode,
			controllerAssistMode = cur.controllerAssistMode,
			hapticStrength = cur.hapticStrength,
		})
	end

	ctx.addHeader(sc, "UI SCALE (75% – 125% · PROPAGATED TO ALL HUDS)", Color3.fromRGB(214, 186, 98), 20)

	local scaleRow = Instance.new("Frame")
	scaleRow.Name = "SettingsScaleRow"
	scaleRow.Size = UDim2.new(1, -8, 0, 44)
	scaleRow.BackgroundTransparency = 1
	scaleRow.Parent = sc

	for idx, pct in ipairs({ 75, 90, 100, 110, 125 }) do
		local activePct = math.floor(s.mobileScale * 100 + 0.5) == pct
		local b = Instance.new("TextButton")
		b.Name = "ScalePreset_" .. tostring(pct)
		b.Position = UDim2.new((idx - 1) * 0.20, 2, 0, 0)
		b.Size = UDim2.new(0.20, -4, 0, 44)
		b.TextSize = 12
		b.TextStrokeTransparency = 1
		b.Text = tostring(pct) .. "%"
		b.Parent = scaleRow
		ctx.styleCorner(b, 6)
		ctx.styleStroke(b, if activePct then Color3.fromRGB(214, 194, 108) else Color3.fromRGB(72, 82, 106), 1.2)
		ctx.tag(b, if activePct then "TarosButtonPrimary" else "TarosButton")
		b.MouseButton1Click:Connect(function()
			ctx.applyUiScale(pct / 100)
			saveSettings()
			ctx.rerenderCurrentModal()
		end)
	end

	local thBtn = ctx.addButton(sc, "UI Theme: " .. (if s.uiTheme == "HighContrastPvP" then "High-Contrast PvP" else "Victorian Tarot Gold"), 44, "TarosButtonPrimary", function()
		local nextTheme = if s.uiTheme == "HighContrastPvP" then "VictorianTarotGold" else "HighContrastPvP"
		ctx.setUiTheme(nextTheme)
		-- Instantaneous live StyleRule:SetProperty re-skin with zero frame rebuild
		TarosStyleSheet.applyTheme(TarosStyleSheet.getBaseSheet(), nextTheme)
		saveSettings()
		ctx.rerenderCurrentModal()
	end, nil, Color3.fromRGB(168, 148, 88))
	thBtn.Name = "SettingsThemeToggleBtn"

	local fmBtn = ctx.addButton(sc, "Fast Mode (Low VFX for 8GB/Mobile): " .. (if s.fastMode then "ON" else "OFF"), 44, if s.fastMode then "TarosButtonPrimary" else "TarosButton", function()
		ctx.setFastMode(not s.fastMode)
		saveSettings()
		ctx.rerenderCurrentModal()
	end, nil, Color3.fromRGB(92, 112, 132))
	fmBtn.Name = "SettingsFastModeBtn"

	local mobVis = ctx.getMobileClusterVisible()
	local mtBtn = ctx.addButton(sc, "Studio Mobile Touch Controls Preview: " .. (if mobVis then "ON" else "OFF"), 44, if mobVis then "TarosButtonPrimary" else "TarosButton", function()
		ctx.setMobilePreview(not mobVis)
		ctx.rerenderCurrentModal()
	end, nil, Color3.fromRGB(92, 132, 198))
	mtBtn.Name = "SettingsMobilePreviewBtn"

	local gpHdr = ctx.addHeader(sc, "CONTROLLER COMFORT SETTINGS (PLUG-AND-PLAY)", Color3.fromRGB(214, 186, 98), 20)
	gpHdr.Name = "ControllerComfortHeader"

	local skillModeBtn = ctx.addButton(
		sc,
		"Skill Cast Style (Hold L2): " .. (if s.controllerSkillMode == "Radial" then "6-Slice Radial Wheel" else "Face-Button Diamond (Easy)"),
		44,
		if s.controllerSkillMode == "Radial" then "TarosButton" else "TarosButtonPrimary",
		function()
			local nextMode = if s.controllerSkillMode == "Radial" then "Diamond" else "Radial"
			ctx.setControllerSettings(nextMode, s.controllerAssistMode, s.hapticStrength)
			saveSettings()
			ctx.rerenderCurrentModal()
		end,
		nil,
		Color3.fromRGB(196, 166, 78)
	)
	skillModeBtn.Name = "ControllerSkillModeBtn"

	local assistBtn = ctx.addButton(
		sc,
		"Camera & Lock-On Assist: " .. (if s.controllerAssistMode == "Assisted" then "Assisted (Auto-Face & Magnet)" else "Manual"),
		44,
		if s.controllerAssistMode == "Assisted" then "TarosButtonPrimary" else "TarosButton",
		function()
			local nextAssist = if s.controllerAssistMode == "Assisted" then "Manual" else "Assisted"
			ctx.setControllerSettings(s.controllerSkillMode, nextAssist, s.hapticStrength)
			saveSettings()
			ctx.rerenderCurrentModal()
		end,
		nil,
		Color3.fromRGB(112, 178, 138)
	)
	assistBtn.Name = "ControllerAssistModeBtn"

	local hapHdr = ctx.addHeader(sc, "HAPTIC VIBRATION STRENGTH", Color3.fromRGB(204, 194, 148), 18)
	hapHdr.Name = "HapticStrengthHeader"

	local hapRow = Instance.new("Frame")
	hapRow.Name = "SettingsHapticRow"
	hapRow.Size = UDim2.new(1, -8, 0, 44)
	hapRow.BackgroundTransparency = 1
	hapRow.Parent = sc

	local activeHapPct = math.floor(s.hapticStrength * 100 + 0.5)
	for idx, pct in ipairs(GamepadComfortConfig.HAPTIC_PRESETS) do
		local isSel = math.abs(activeHapPct - pct) <= 12
		local hb = Instance.new("TextButton")
		hb.Name = "HapticPreset_" .. tostring(pct)
		hb.Position = UDim2.new((idx - 1) * 0.20, 2, 0, 0)
		hb.Size = UDim2.new(0.20, -4, 0, 44)
		hb.TextSize = 12
		hb.TextStrokeTransparency = 1
		hb.Text = tostring(pct) .. "%"
		hb.Parent = hapRow
		ctx.styleCorner(hb, 6)
		ctx.styleStroke(hb, if isSel then Color3.fromRGB(214, 194, 108) else Color3.fromRGB(72, 82, 106), 1.2)
		ctx.tag(hb, if isSel then "TarosButtonPrimary" else "TarosButton")
		hb.MouseButton1Click:Connect(function()
			ctx.setControllerSettings(s.controllerSkillMode, s.controllerAssistMode, pct / 100)
			saveSettings()
			ctx.rerenderCurrentModal()
		end)
	end

	local legendCard = Instance.new("Frame")
	legendCard.Name = "ControlsLegendCard"
	legendCard.Size = UDim2.new(1, -8, 0, 68)
	legendCard.Parent = sc
	ctx.styleCorner(legendCard, 6)
	ctx.styleStroke(legendCard, Color3.fromRGB(128, 152, 188), 1.2)
	ctx.tag(legendCard, "TarosCard")

	local legendTitle = Instance.new("TextLabel")
	legendTitle.Position = UDim2.fromOffset(10, 6)
	legendTitle.Size = UDim2.new(1, -20, 0, 16)
	legendTitle.BackgroundTransparency = 1
	legendTitle.TextXAlignment = Enum.TextXAlignment.Left
	legendTitle.TextSize = 11
	legendTitle.TextStrokeTransparency = 1
	legendTitle.Text = "CONTROLS LEGEND (KEYBOARD & NAVAL HELM)"
	legendTitle.Parent = legendCard
	ctx.tag(legendTitle, "TarosTitle")

	local legendBody = Instance.new("TextLabel")
	legendBody.Position = UDim2.fromOffset(10, 24)
	legendBody.Size = UDim2.new(1, -20, 0, 38)
	legendBody.BackgroundTransparency = 1
	legendBody.TextXAlignment = Enum.TextXAlignment.Left
	legendBody.TextWrapped = true
	legendBody.TextSize = 11
	legendBody.TextStrokeTransparency = 1
	legendBody.Text = "[1-4] Hotbar · [Z/X/C/V/F/G] Skills · [B] BLOCK · [R] Parry · [Q] Dash · [J/K] Aura/Foresight · [Y] Beast · [U] Race (Sea 2+) · [Space x6] Air Step · [T] Flash-Step · [H] Conqueror"
	legendBody.Parent = legendCard
	ctx.tag(legendBody, "TarosCaption")
end

return CodesAndSettingsTabUI
