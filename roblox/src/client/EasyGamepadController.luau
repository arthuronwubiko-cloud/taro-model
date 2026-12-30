--!strict
-- Pick-Up-and-Play Gamepad / Controller UX Controller
--   * Zero-config PreferredInput auto-detection + 5.0s matte 4-icon Welcome Strip
--   * Forgiving everyday controls (0.14 deadzone + Auto-Sprint, Hold-to-Combo R2 M1 / smart Grapple,
--     Tap=Parry / Hold=Block X, D-Pad Tap/Hold combos [Hold DPadUp = Beast Form], L1/R1 slot cycle)
--   * Hold ButtonL2 -> Face-Button Diamond (default, 1.10x UIScale) OR 6-slice Radial Stick-Flick Wheel
--   * Strict matte palette (RGB <= 217), zero glow (TextStrokeTransparency = 1), ApplyStrokeMode.Border,
--     zero ButtonStart/ButtonSelect bindings, hidden whenever PreferredInput ~= Gamepad.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GamepadComfortConfig = require(Shared:WaitForChild("GamepadComfortConfig"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local TarosInputRegistry = require(Shared:WaitForChild("TarosInputRegistry"))
local TarosStyleSheet: any = nil
do
	local mod = script.Parent and script.Parent:FindFirstChild("TarosStyleSheet")
	if mod then
		local ok, loaded = pcall(require, mod)
		if ok then TarosStyleSheet = loaded end
	end
end

local function styleTag(inst: Instance?, cls: string)
	if TarosStyleSheet and type(TarosStyleSheet.tag) == "function" then pcall(TarosStyleSheet.tag, inst, cls) end
end

local function styleSetClass(inst: Instance?, cls: string, group: { string }?)
	if TarosStyleSheet and type(TarosStyleSheet.setClass) == "function" then pcall(TarosStyleSheet.setClass, inst, cls, group) end
end

local SKILL_BTN_CLASSES = { "TarosButton", "TarosStateCounter", "TarosStateLocked", "TarosStateSelected" }
local L3_FALLBACK_ACTION = "TarosFlashStepL3Fallback"
local l3CasBound = false

local localPlayer = Players.LocalPlayer

export type SkillSlotDescriptor = {
	key: string,
	name: string,
	skillUid: string?,
	locked: boolean?,
}

export type InitOptions = {
	getSkillSlots: (() -> { SkillSlotDescriptor })?,
	onSkillBegin: ((key: string, aimPos: Vector3?) -> ())?,
	onSkillEnd: ((key: string, aimPos: Vector3?) -> ())?,
	onM1: ((aimPos: Vector3?) -> ())?,
	onDash: (() -> ())?,
	onParry: (() -> ())?,
	onBlockStart: (() -> ())?,
	onBlockEnd: (() -> ())?,
	onFlashStep: ((aimPos: Vector3?) -> ())?,
	onSprintStart: (() -> ())?,
	onSprintEnd: (() -> ())?,
	onCycleSlot: ((dir: number) -> ())?,
	onToggleAura: (() -> ())?,
	onToggleBeastForm: (() -> ())?,
	onToggleInstinct: (() -> ())?,
	onRaceActive: (() -> ())?,
	onToggleJourneyMap: (() -> ())?,
	onRepeatOrMenu: (() -> ())?,
	onPreferredInputChanged: ((isGamepad: boolean) -> ())?,
	grappleController: any?,
	smartAssist: any?,
	uiNavigator: any?,
	cooldownHud: any?,
	vfxController: any?,
}

local EasyGamepadController = {}

local initialized = false
local opts: InitOptions = {}
local skillMode: GamepadComfortConfig.ControllerSkillMode = GamepadComfortConfig.DEFAULT_SKILL_MODE
local gamepadActive = false
local welcomeShown = false
local welcomeHideAt = 0

local _screenGui: ScreenGui? = nil
local welcomeStrip: Frame? = nil
local diamondFrame: Frame? = nil
local diamondScale: UIScale? = nil
local diamondBtns: { [string]: TextButton } = {}
local radialFrame: Frame? = nil
local radialBtns: { [string]: TextButton } = {}
local radialCenterLbl: TextLabel? = nil

local l2Held = false
local r2Held = false
local r2NextComboAt = 0
local r2IsGrapple = false
local autoSprinting = false

local xDownAt: number? = nil
local xBlocking = false
local yDownAt: number? = nil
local yRepairFired = false
local dpadUpDownAt: number? = nil
local dpadUpHoldFired = false
local dpadRightDownAt: number? = nil
local dpadRightHoldFired = false

local activeRadialSlice: GamepadComfortConfig.SkillSlotKey? = nil
local bufferedCounterKey: string? = nil
local bufferedCounterUntil = 0
local heldSkillKeys: { [string]: boolean } = {}
local renderConn: RBXScriptConnection? = nil
local trackedConns: { RBXScriptConnection } = {}

local MATTE_BG = Color3.fromRGB(16, 18, 28)
local MATTE_BTN_BG = Color3.fromRGB(26, 30, 44)
local MATTE_GOLD = Color3.fromRGB(214, 178, 72)
local MATTE_GOLD_SOFT = Color3.fromRGB(168, 138, 62)
local MATTE_INK = Color3.fromRGB(214, 214, 216)
local MATTE_CYAN = Color3.fromRGB(76, 178, 206)
local MATTE_LOCKED_BG = Color3.fromRGB(20, 22, 30)

local DIAMOND_KEY_TO_BTN = {
	Z = "ButtonX",
	X = "ButtonY",
	C = "ButtonB",
	V = "ButtonA",
	F = "ButtonR1",
	G = "ButtonR2",
}

local DIAMOND_KEY_TO_KEYCODE: { [string]: Enum.KeyCode } = {
	Z = Enum.KeyCode.ButtonX,
	X = Enum.KeyCode.ButtonY,
	C = Enum.KeyCode.ButtonB,
	V = Enum.KeyCode.ButtonA,
	F = Enum.KeyCode.ButtonR1,
	G = Enum.KeyCode.ButtonR2,
}

local SKILL_ACTION_BY_KEY: { [string]: string } = {
	Z = "SkillZ",
	X = "SkillX",
	C = "SkillC",
	V = "SkillV",
	F = "SkillF",
	G = "SkillG",
}

local DIAMOND_BTN_TO_KEY: { [Enum.KeyCode]: GamepadComfortConfig.SkillSlotKey } = {
	[Enum.KeyCode.ButtonX] = "Z",
	[Enum.KeyCode.ButtonY] = "X",
	[Enum.KeyCode.ButtonB] = "C",
	[Enum.KeyCode.ButtonA] = "V",
	[Enum.KeyCode.ButtonR1] = "F",
	[Enum.KeyCode.ButtonR2] = "G",
}

local function resolveButtonGlyph(key: string, fallbackLabel: string): string
	local kc = DIAMOND_KEY_TO_KEYCODE[key]
	if kc then
		local _imgUri, displayTxt = TarosInputRegistry.getPromptIconOrText(kc, fallbackLabel)
		if typeof(displayTxt) == "string" and displayTxt ~= "" then return displayTxt end
	end
	return fallbackLabel
end

local DIAMOND_POSITIONS: { [string]: UDim2 } = {
	X = UDim2.fromOffset(82, 6), -- Top (Y / Triangle)
	Z = UDim2.fromOffset(10, 62), -- Left (X / Square)
	C = UDim2.fromOffset(154, 62), -- Right (B / Circle)
	V = UDim2.fromOffset(82, 118), -- Bottom (A / Cross)
	F = UDim2.fromOffset(10, 166), -- Bottom-Left shoulder hint (R1)
	G = UDim2.fromOffset(154, 166), -- Bottom-Right trigger hint (R2)
}

local RADIAL_POSITIONS: { [string]: UDim2 } = {
	X = UDim2.fromOffset(88, 6),
	F = UDim2.fromOffset(162, 48),
	C = UDim2.fromOffset(162, 128),
	V = UDim2.fromOffset(88, 170),
	Z = UDim2.fromOffset(14, 128),
	G = UDim2.fromOffset(14, 48),
}

local function makeCorner(parent: GuiObject, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

local function makeBorder(parent: GuiObject, color: Color3, thickness: number): UIStroke
	local s = Instance.new("UIStroke")
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Color = color
	s.Thickness = thickness
	s.Parent = parent
	return s
end

local function isGamepadInputType(ut: Enum.UserInputType): boolean
	return ut == Enum.UserInputType.Gamepad1
		or ut == Enum.UserInputType.Gamepad2
		or ut == Enum.UserInputType.Gamepad3
		or ut == Enum.UserInputType.Gamepad4
		or ut == Enum.UserInputType.Gamepad5
		or ut == Enum.UserInputType.Gamepad6
		or ut == Enum.UserInputType.Gamepad7
		or ut == Enum.UserInputType.Gamepad8
end

local function getAimPos(range: number): Vector3?
	local sa = opts.smartAssist
	local fn: ((r: number) -> Vector3?)? = if sa then sa.getAssistedAimPos else nil
	if typeof(fn) == "function" then return fn(range) end
	return nil
end

local function isBlockedByState(): boolean
	if not localPlayer then return true end
	if localPlayer:GetAttribute("BootScreenActive") == true then return true end
	if localPlayer:GetAttribute("DevTrueStunned") == true then return true end
	if localPlayer:GetAttribute("NavalHelmSeated") == true then return true end
	return false
end

local function isModalOpen(): boolean
	local nav = opts.uiNavigator
	local fn: (() -> boolean)? = if nav then nav.isModalActive else nil
	return typeof(fn) == "function" and fn() == true
end

local function playUiTick()
	local vfx = opts.vfxController
	local fn: ((cue: string) -> ())? = if vfx then vfx.playHaptic else nil
	if typeof(fn) == "function" then pcall(fn, "UIClick") end
end

local function buildSkillButton(parent: GuiObject, name: string, key: string, glyph: string, pos: UDim2, size: UDim2): TextButton
	local b = Instance.new("TextButton")
	b.Name = name
	b.Position = pos
	b.Size = size
	b.BackgroundTransparency = 0.08
	b.BorderSizePixel = 0
	b.TextSize = 10
	b.TextWrapped = true
	b.TextStrokeTransparency = 1
	b.Text = string.format("[%s] %s\n%s", glyph, key, key)
	b.Parent = parent
	makeCorner(b, 8)
	makeBorder(b, MATTE_GOLD_SOFT, 1.4)
	if TarosStyleSheet then
		styleSetClass(b, "TarosButton", SKILL_BTN_CLASSES)
	else
		b.BackgroundColor3 = MATTE_BTN_BG
		b.Font = Enum.Font.GothamBlack
		b.TextColor3 = MATTE_INK
	end
	return b
end

local function buildGui()
	local pg = localPlayer and (localPlayer:FindFirstChildOfClass("PlayerGui") or localPlayer:WaitForChild("PlayerGui", 3))
	if not pg then return end
	local old = pg:FindFirstChild("TarosGamepadHud")
	if old then old:Destroy() end

	local sg = Instance.new("ScreenGui")
	sg.Name = "TarosGamepadHud"
	sg.ResetOnSpawn = false
	sg.IgnoreGuiInset = false
	sg.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	sg.DisplayOrder = 18
	sg.Parent = pg
	_screenGui = sg

	-- Non-blocking 5.0s matte 4-icon Welcome Strip (top-center, hidden unless PreferredInput == Gamepad)
	local ws = Instance.new("Frame")
	ws.Name = "WelcomeStrip"
	ws.AnchorPoint = Vector2.new(0.5, 0)
	ws.Position = UDim2.new(0.5, 0, 0, 12)
	ws.Size = UDim2.fromOffset(520, 34)
	ws.BackgroundTransparency = 0.10
	ws.BorderSizePixel = 0
	ws.Active = false
	ws.Visible = false
	ws.Parent = sg
	makeCorner(ws, 8)
	makeBorder(ws, MATTE_GOLD, 1.5)
	if TarosStyleSheet then
		styleTag(ws, "TarosPanel")
	else
		ws.BackgroundColor3 = MATTE_BG
	end

	local wsLbl = Instance.new("TextLabel")
	wsLbl.Name = "WelcomeText"
	wsLbl.Size = UDim2.new(1, -40, 1, 0)
	wsLbl.Position = UDim2.fromOffset(34, 0)
	wsLbl.BackgroundTransparency = 1
	wsLbl.TextSize = 11
	wsLbl.TextStrokeTransparency = 1
	wsLbl.Text = "[R2] Attack/Grapple  •  [Hold L2] Skills  •  [L1/R1] Switch Slot  •  [R3] Lock-On"
	wsLbl.Active = false
	wsLbl.Parent = ws
	if TarosStyleSheet then
		styleTag(wsLbl, "TarosTitle")
	else
		wsLbl.Font = Enum.Font.GothamBlack
		wsLbl.TextColor3 = MATTE_GOLD
	end
	pcall(function()
		local badge = TarosInputRegistry.createInputBadge(ws, "SkillPaletteHold", Enum.KeyCode.ButtonL2, "L2", UDim2.fromOffset(24, 20))
		badge.Position = UDim2.fromOffset(6, 7)
	end)
	welcomeStrip = ws

	-- Face-Button Diamond Skill Palette (224x216, bottom-right, hidden until Gamepad + L2 held)
	local df = Instance.new("Frame")
	df.Name = "GamepadDiamondFrame"
	df.AnchorPoint = Vector2.new(1, 1)
	df.Position = UDim2.new(1, -18, 1, -22)
	df.Size = UDim2.fromOffset(224, 216)
	df.BackgroundTransparency = 0.18
	df.BorderSizePixel = 0
	df.Visible = false
	df.Parent = sg
	makeCorner(df, 14)
	makeBorder(df, MATTE_GOLD, 1.6)
	if TarosStyleSheet then
		styleTag(df, "TarosPanel")
	else
		df.BackgroundColor3 = MATTE_BG
	end

	local dScale = Instance.new("UIScale")
	dScale.Name = "DiamondScale"
	dScale.Scale = 1.0
	dScale.Parent = df
	diamondScale = dScale
	diamondFrame = df

	table.clear(diamondBtns)
	for _, spec in ipairs(GamepadComfortConfig.DIAMOND_ORDER) do
		local pos = DIAMOND_POSITIONS[spec.key] or UDim2.fromOffset(82, 62)
		local glyph = resolveButtonGlyph(spec.key, spec.label)
		local btn = buildSkillButton(df, "Diamond_" .. spec.key, spec.key, glyph, pos, UDim2.fromOffset(60, 44))
		diamondBtns[spec.key] = btn
	end

	-- 6-Slice Radial Stick-Flick Wheel (236x222, bottom-right, hidden until Gamepad + Radial + L2 held)
	local rf = Instance.new("Frame")
	rf.Name = "GamepadRadialWheel"
	rf.AnchorPoint = Vector2.new(1, 1)
	rf.Position = UDim2.new(1, -18, 1, -22)
	rf.Size = UDim2.fromOffset(236, 222)
	rf.BackgroundTransparency = 0.14
	rf.BorderSizePixel = 0
	rf.Visible = false
	rf.Parent = sg
	makeCorner(rf, 111)
	makeBorder(rf, MATTE_GOLD, 1.8)
	if TarosStyleSheet then
		styleTag(rf, "TarosPanel")
	else
		rf.BackgroundColor3 = MATTE_BG
	end
	radialFrame = rf

	local rCenter = Instance.new("TextLabel")
	rCenter.Name = "RadialCenter"
	rCenter.AnchorPoint = Vector2.new(0.5, 0.5)
	rCenter.Position = UDim2.fromScale(0.5, 0.5)
	rCenter.Size = UDim2.fromOffset(74, 44)
	rCenter.BackgroundTransparency = 1
	rCenter.TextSize = 10
	rCenter.TextWrapped = true
	rCenter.TextStrokeTransparency = 1
	rCenter.Text = "FLICK RS\nTO AIM"
	rCenter.Parent = rf
	if TarosStyleSheet then
		styleTag(rCenter, "TarosTitle")
	else
		rCenter.Font = Enum.Font.GothamBlack
		rCenter.TextColor3 = MATTE_GOLD
	end
	radialCenterLbl = rCenter

	table.clear(radialBtns)
	for _, key in ipairs(GamepadComfortConfig.RADIAL_SLICES) do
		local pos = RADIAL_POSITIONS[key] or UDim2.fromOffset(88, 6)
		local fallbackGlyph = string.gsub(DIAMOND_KEY_TO_BTN[key] or key, "Button", "")
		local glyph = resolveButtonGlyph(key, fallbackGlyph)
		local btn = buildSkillButton(rf, "Radial_" .. key, key, glyph, pos, UDim2.fromOffset(60, 44))
		radialBtns[key] = btn
	end
end

local function refreshPaletteVisibility()
	local show = gamepadActive and l2Held and not isBlockedByState() and not isModalOpen()
	TarosInputRegistry.setContextEnabled("SkillPaletteContext", show)
	if diamondFrame then diamondFrame.Visible = show and skillMode == "Diamond" end
	if diamondScale then diamondScale.Scale = if show and skillMode == "Diamond" then 1.10 else 1.0 end
	if radialFrame then radialFrame.Visible = show and skillMode == "Radial" end
	if not show then
		activeRadialSlice = nil
	else
		EasyGamepadController.updateSkillLabels()
	end
end

function EasyGamepadController.updateSkillLabels()
	local slots: { SkillSlotDescriptor } = {}
	if opts.getSkillSlots then
		local ok, res = pcall(opts.getSkillSlots)
		if ok and typeof(res) == "table" then slots = res end
	end
	local byKey: { [string]: SkillSlotDescriptor } = {}
	for _, s in ipairs(slots) do
		byKey[s.key] = s
	end
	local counterActive = bufferedCounterKey ~= nil and os.clock() < bufferedCounterUntil
	local cooldownHud = opts.cooldownHud
	local clearSecFn: (() -> ())? = if cooldownHud then cooldownHud.clearSecondaryBindings else nil
	if typeof(clearSecFn) == "function" then pcall(clearSecFn) end

	local function paintMap(map: { [string]: TextButton }, highlightSlice: string?)
		for _, spec in ipairs(GamepadComfortConfig.DIAMOND_ORDER) do
			local btn = map[spec.key]
			if not btn then continue end
			local info = byKey[spec.key]
			local isLocked = info ~= nil and info.locked == true
			local isCounter = counterActive and bufferedCounterKey == spec.key
			local isSelected = highlightSlice == spec.key
			local glyph = resolveButtonGlyph(spec.key, spec.label)
			local shortName = if info and typeof(info.name) == "string" and info.name ~= "" then info.name else spec.key
			if #shortName > 11 then shortName = string.sub(shortName, 1, 10) .. "." end
			if isCounter then
				btn.Text = string.format("[%s] %s\nCOUNTER", glyph, spec.key)
				if TarosStyleSheet then
					styleSetClass(btn, "TarosStateCounter", SKILL_BTN_CLASSES)
				else
					btn.BackgroundColor3 = Color3.fromRGB(24, 68, 88)
				end
			elseif isLocked then
				btn.Text = string.format("[%s] %s\nLOCKED", glyph, spec.key)
				if TarosStyleSheet then
					styleSetClass(btn, "TarosStateLocked", SKILL_BTN_CLASSES)
				else
					btn.BackgroundColor3 = MATTE_LOCKED_BG
				end
			else
				btn.Text = string.format("[%s] %s\n%s", glyph, spec.key, shortName)
				if TarosStyleSheet then
					styleSetClass(btn, if isSelected then "TarosStateSelected" else "TarosButton", SKILL_BTN_CLASSES)
				else
					btn.BackgroundColor3 = if isSelected then Color3.fromRGB(58, 48, 22) else MATTE_BTN_BG
				end
			end
			local st = btn:FindFirstChildOfClass("UIStroke")
			if st then
				st.Color = if isCounter then MATTE_CYAN elseif isSelected then MATTE_GOLD else MATTE_GOLD_SOFT
				st.Thickness = if isSelected or isCounter then 2.2 else 1.4
			end
			local regSecFn: ((uid: string, b: TextButton) -> ())? = if cooldownHud then cooldownHud.registerSecondaryButton else nil
			if info and info.skillUid and typeof(regSecFn) == "function" then pcall(regSecFn, info.skillUid, btn) end
		end
	end

	paintMap(diamondBtns, nil)
	paintMap(radialBtns, activeRadialSlice)
	if radialCenterLbl then radialCenterLbl.Text = if activeRadialSlice then ("CAST [" .. activeRadialSlice .. "]\nREL L2 / R2") else "FLICK RS\nTO AIM" end
end

local function setGamepadActive(active: boolean)
	local changed = active ~= gamepadActive
	gamepadActive = active
	if active and not welcomeShown then
		welcomeShown = true
		welcomeHideAt = os.clock() + GamepadComfortConfig.WELCOME_STRIP_SEC
		if welcomeStrip then welcomeStrip.Visible = true end
	elseif not active and welcomeStrip then
		welcomeStrip.Visible = false
	end
	if active then EasyGamepadController.updateSkillLabels() end
	if changed then
		local prefCb = opts.onPreferredInputChanged
		if prefCb then pcall(function() prefCb(active) end) end
		refreshPaletteVisibility()
	end
end

local function releaseAllHeldSkills()
	local endCb = opts.onSkillEnd
	for k, active in pairs(heldSkillKeys) do
		if active then
			heldSkillKeys[k] = false
			if endCb then endCb(k, getAimPos(320)) end
		end
	end
end

local function fireSkillTap(key: string)
	local aim = getAimPos(320)
	if opts.onSkillBegin then opts.onSkillBegin(key, aim) end
	if opts.onSkillEnd then opts.onSkillEnd(key, aim) end
end

local function releaseL2()
	if not l2Held then return end
	if skillMode == "Radial" and activeRadialSlice then
		fireSkillTap(activeRadialSlice)
		activeRadialSlice = nil
	end
	releaseAllHeldSkills()
	l2Held = false
	refreshPaletteVisibility()
end

function EasyGamepadController.setSkillMode(mode: any)
	skillMode = GamepadComfortConfig.sanitizeSkillMode(mode)
	refreshPaletteVisibility()
end

function EasyGamepadController.getSkillMode(): GamepadComfortConfig.ControllerSkillMode return skillMode end

function EasyGamepadController.isWelcomeStripVisible(): boolean return welcomeStrip ~= nil and welcomeStrip.Visible end

function EasyGamepadController.isPaletteOpen(): boolean return (diamondFrame ~= nil and diamondFrame.Visible) or (radialFrame ~= nil and radialFrame.Visible) end

function EasyGamepadController.isGamepadActive(): boolean return gamepadActive end

function EasyGamepadController.setBufferedCounterKey(key: string?, stunDuration: number?)
	bufferedCounterKey = key
	bufferedCounterUntil = if key then os.clock() + (tonumber(stunDuration) or 1.75) else 0
	EasyGamepadController.updateSkillLabels()
end

function EasyGamepadController.onInputBegan(input: InputObject, gameProcessed: boolean)
	if isGamepadInputType(input.UserInputType) then
		setGamepadActive(true)
	else
		return
	end

	-- Route modal inputs directly to EasyGamepadUINavigator
	if isModalOpen() then
		if l2Held then releaseL2() end
		local nav = opts.uiNavigator
		local handleFn: ((inp: InputObject) -> boolean)? = if nav then nav.handleModalInput else nil
		if typeof(handleFn) == "function" then handleFn(input) end
		return
	end

	local kc = input.KeyCode
	local isL2PaletteButton = l2Held and (DIAMOND_BTN_TO_KEY[kc] ~= nil or (skillMode == "Radial" and kc == Enum.KeyCode.ButtonR2))
	if gameProcessed and not isL2PaletteButton then return end

	if isBlockedByState() then
		if l2Held then releaseL2() end
		return
	end

	-- Never touch reserved console system buttons
	if kc == Enum.KeyCode.ButtonStart or kc == Enum.KeyCode.ButtonSelect then return end

	-- Skill Palette Modifier (Hold ButtonL2)
	if kc == Enum.KeyCode.ButtonL2 then
		l2Held = true
		activeRadialSlice = nil
		refreshPaletteVisibility()
		return
	end

	-- While L2 is held, sink face buttons + R1/R2 into Diamond / Radial Skill casting
	if l2Held then
		if skillMode == "Diamond" then
			local skillKey = DIAMOND_BTN_TO_KEY[kc]
			if skillKey then
				if not heldSkillKeys[skillKey] then
					heldSkillKeys[skillKey] = true
					if opts.onSkillBegin then opts.onSkillBegin(skillKey, getAimPos(320)) end
				end
				return
			end
		elseif skillMode == "Radial" and kc == Enum.KeyCode.ButtonR2 and activeRadialSlice then
			fireSkillTap(activeRadialSlice)
			activeRadialSlice = nil
			refreshPaletteVisibility()
			return
		end
		return
	end

	-- Everyday Forgiving Controls (L2 Released)
	if kc == Enum.KeyCode.ButtonR2 then
		local textFocused = false
		pcall(function() textFocused = UserInputService:GetFocusedTextBox() ~= nil end)
		local pointerOverGui = false
		pcall(function()
			local lp = localPlayer
			local pg = lp and lp:FindFirstChildOfClass("PlayerGui")
			local pgAny: any = pg
			local getObjsFn: ((self: any, x: number, y: number) -> { Instance })? = if pgAny then pgAny.GetGuiObjectsAtPosition else nil
			if type(getObjsFn) == "function" then
				local mp = UserInputService:GetMouseLocation()
				local objs = getObjsFn(pgAny, mp.X, mp.Y)
				if typeof(objs) == "table" and #objs > 0 then
					for _, obj in ipairs(objs) do
						if typeof(obj) == "Instance" and obj:IsA("GuiButton") and obj.Visible then
							pointerOverGui = true
							break
						end
					end
				end
			end
		end)
		if textFocused or pointerOverGui then return end
		local gc = opts.grappleController
		local isEqFn: (() -> boolean)? = if gc then gc.isEquipped else nil
		if typeof(isEqFn) == "function" and isEqFn() then
			r2IsGrapple = true
			local tgtPos: Vector3? = nil
			local tgtUid: number? = nil
			local sa = opts.smartAssist
			local getTgtFn: (() -> (Vector3?, number?))? = if sa then sa.getHighlightedGrappleTarget else nil
			if typeof(getTgtFn) == "function" then
				tgtPos, tgtUid = getTgtFn()
			end
			local latchFn: ((pos: Vector3?, uid: number?) -> ())? = if gc then gc.triggerGamepadSmartLatch else nil
			if typeof(latchFn) == "function" then latchFn(tgtPos, tgtUid) end
		else
			r2IsGrapple = false
			r2Held = true
			r2NextComboAt = os.clock() + GamepadComfortConfig.HOLD_COMBO_INTERVAL_SEC
			local sa = opts.smartAssist
			local orientFn: (() -> ())? = if sa then sa.orientMeleeIfAssisted else nil
			if typeof(orientFn) == "function" then orientFn() end
			if opts.onM1 then opts.onM1(getAimPos(28)) end
		end
	elseif kc == Enum.KeyCode.ButtonB then
		if opts.onDash then opts.onDash() end
	elseif kc == Enum.KeyCode.ButtonX then
		xDownAt = os.clock()
		xBlocking = false
	elseif kc == Enum.KeyCode.ButtonY then
		yDownAt = os.clock()
		yRepairFired = false
	elseif kc == Enum.KeyCode.ButtonL1 then
		playUiTick()
		if opts.onCycleSlot then opts.onCycleSlot(-1) end
	elseif kc == Enum.KeyCode.ButtonR1 then
		playUiTick()
		if opts.onCycleSlot then opts.onCycleSlot(1) end
	elseif kc == Enum.KeyCode.ButtonL3 then
		if opts.onFlashStep then opts.onFlashStep(getAimPos(65)) end
	elseif kc == Enum.KeyCode.ButtonR3 then
		local sa = opts.smartAssist
		local lockFn: (() -> ())? = if sa then sa.toggleLockOn else nil
		if typeof(lockFn) == "function" then lockFn() end
	elseif kc == Enum.KeyCode.DPadUp then
		dpadUpDownAt = os.clock()
		dpadUpHoldFired = false
	elseif kc == Enum.KeyCode.DPadRight then
		dpadRightDownAt = os.clock()
		dpadRightHoldFired = false
	elseif kc == Enum.KeyCode.DPadLeft then
		if opts.onRepeatOrMenu then opts.onRepeatOrMenu() end
	elseif kc == Enum.KeyCode.DPadDown then
		if opts.onToggleJourneyMap then opts.onToggleJourneyMap() end
	end
end

function EasyGamepadController.onInputEnded(input: InputObject)
	if not isGamepadInputType(input.UserInputType) then return end
	local kc = input.KeyCode

	if kc == Enum.KeyCode.ButtonL2 then
		releaseL2()
		return
	end

	if l2Held and skillMode == "Diamond" then
		local skillKey = DIAMOND_BTN_TO_KEY[kc]
		if skillKey and heldSkillKeys[skillKey] then
			heldSkillKeys[skillKey] = false
			if opts.onSkillEnd then opts.onSkillEnd(skillKey, getAimPos(320)) end
			return
		end
	end

	if kc == Enum.KeyCode.ButtonR2 then
		if r2IsGrapple then
			r2IsGrapple = false
			local gc = opts.grappleController
			local relFn: (() -> ())? = if gc then gc.releaseGamepadSwing else nil
			if typeof(relFn) == "function" then relFn() end
		end
		r2Held = false
	elseif kc == Enum.KeyCode.ButtonX then
		if xBlocking then
			xBlocking = false
			if opts.onBlockEnd then opts.onBlockEnd() end
		elseif xDownAt ~= nil then
			if opts.onParry then opts.onParry() end
		end
		xDownAt = nil
	elseif kc == Enum.KeyCode.ButtonY then
		yDownAt = nil
		yRepairFired = false
	elseif kc == Enum.KeyCode.DPadUp then
		if dpadUpDownAt ~= nil and not dpadUpHoldFired then
			if opts.onToggleAura then opts.onToggleAura() end
		end
		dpadUpDownAt = nil
		dpadUpHoldFired = false
	elseif kc == Enum.KeyCode.DPadRight then
		if dpadRightDownAt ~= nil and not dpadRightHoldFired then
			if opts.onToggleInstinct then opts.onToggleInstinct() end
		end
		dpadRightDownAt = nil
		dpadRightHoldFired = false
	end
end

function EasyGamepadController.onInputChanged(input: InputObject)
	if not isGamepadInputType(input.UserInputType) then return end
	if isModalOpen() or isBlockedByState() then return end

	if input.KeyCode == Enum.KeyCode.Thumbstick1 then
		local nx, ny = GamepadComfortConfig.applyRadialDeadzone(input.Position.X, input.Position.Y, GamepadComfortConfig.STICK_DEADZONE)
		local tilt = math.sqrt(nx * nx + ny * ny)
		if tilt >= GamepadComfortConfig.AUTO_SPRINT_TILT and not autoSprinting then
			autoSprinting = true
			if opts.onSprintStart then opts.onSprintStart() end
		elseif tilt < GamepadComfortConfig.AUTO_SPRINT_RELEASE_TILT and autoSprinting then
			autoSprinting = false
			if opts.onSprintEnd then opts.onSprintEnd() end
		end
	elseif input.KeyCode == Enum.KeyCode.Thumbstick2 then
		if l2Held and skillMode == "Radial" then
			local slice = GamepadComfortConfig.resolveRadialSlice(input.Position.X, input.Position.Y)
			if slice ~= activeRadialSlice then
				activeRadialSlice = slice
				EasyGamepadController.updateSkillLabels()
			end
		elseif not l2Held and math.abs(input.Position.X) >= GamepadComfortConfig.LOCK_SWAP_DEADZONE then
			local sa = opts.smartAssist
			local swapFn: ((dir: number) -> ())? = if sa then sa.swapLockTarget else nil
			if typeof(swapFn) == "function" then swapFn(if input.Position.X > 0 then 1 else -1) end
		end
	end
end

function EasyGamepadController.step(_dt: number)
	local now = os.clock()
	if welcomeStrip and welcomeStrip.Visible and now >= welcomeHideAt then welcomeStrip.Visible = false end

	if isBlockedByState() or isModalOpen() then
		if l2Held then releaseL2() end
		r2Held = false
		return
	end

	if r2Held and not l2Held and now >= r2NextComboAt then
		r2NextComboAt = now + GamepadComfortConfig.HOLD_COMBO_INTERVAL_SEC
		local sa = opts.smartAssist
		local orientFn: (() -> ())? = if sa then sa.orientMeleeIfAssisted else nil
		if typeof(orientFn) == "function" then orientFn() end
		if opts.onM1 then opts.onM1(getAimPos(28)) end
	end

	if xDownAt ~= nil and not xBlocking and (now - xDownAt) > GamepadComfortConfig.PARRY_TAP_MAX_SEC then
		xBlocking = true
		if opts.onBlockStart then opts.onBlockStart() end
	end

	if yDownAt ~= nil and not yRepairFired and (now - yDownAt) >= GamepadComfortConfig.REPAIR_HOLD_SEC then
		yRepairFired = true
		pcall(function() Remotes.getEvent("NavalAction"):FireServer({ action = "RepairHull" }) end)
	end

	if dpadUpDownAt ~= nil and not dpadUpHoldFired and (now - dpadUpDownAt) >= GamepadComfortConfig.DPAD_HOLD_SEC then
		dpadUpHoldFired = true
		if opts.onToggleBeastForm then opts.onToggleBeastForm() end
	end

	if dpadRightDownAt ~= nil and not dpadRightHoldFired and (now - dpadRightDownAt) >= GamepadComfortConfig.DPAD_HOLD_SEC then
		dpadRightHoldFired = true
		if opts.onRaceActive then opts.onRaceActive() end
	end
end

local function bindSkillPaletteActions()
	for skillKey, actionName in pairs(SKILL_ACTION_BY_KEY) do
		local action = TarosInputRegistry.getAction(actionName)
		if action then
			local actAny: any = action
			pcall(function()
				if actAny.Pressed then
					local pConn = actAny.Pressed:Connect(function()
						if not l2Held or isBlockedByState() or isModalOpen() then return end
						if skillMode == "Diamond" then
							if not heldSkillKeys[skillKey] then
								heldSkillKeys[skillKey] = true
								if opts.onSkillBegin then opts.onSkillBegin(skillKey, getAimPos(320)) end
							end
						elseif skillMode == "Radial" and skillKey == "G" and activeRadialSlice then
							fireSkillTap(activeRadialSlice)
							activeRadialSlice = nil
							refreshPaletteVisibility()
						end
					end)
					if pConn then table.insert(trackedConns, pConn) end
				end
				if actAny.Released then
					local rConn = actAny.Released:Connect(function()
						if heldSkillKeys[skillKey] then
							heldSkillKeys[skillKey] = false
							if opts.onSkillEnd then opts.onSkillEnd(skillKey, getAimPos(320)) end
						end
					end)
					if rConn then table.insert(trackedConns, rConn) end
				end
			end)
		end
	end
end

function EasyGamepadController.init(initOpts: InitOptions?)
	if initOpts then opts = initOpts end
	if initialized then return end
	initialized = true
	TarosInputRegistry.ensureContexts()
	buildGui()
	bindSkillPaletteActions()

	-- Detect current PreferredInput immediately
	setGamepadActive(TarosInputRegistry.isGamepadPreferred())
	pcall(function()
		local prefConn = UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(function() setGamepadActive(TarosInputRegistry.isGamepadPreferred()) end)
		if prefConn then table.insert(trackedConns, prefConn) end
	end)

	table.insert(trackedConns, UserInputService.InputBegan:Connect(EasyGamepadController.onInputBegan))
	table.insert(trackedConns, UserInputService.InputEnded:Connect(EasyGamepadController.onInputEnded))
	table.insert(trackedConns, UserInputService.InputChanged:Connect(EasyGamepadController.onInputChanged))

	-- Close active modal strictly on MenuBack .Released (prevents bleed-through into combat)
	local menuBackAction = TarosInputRegistry.getAction("MenuBack")
	if menuBackAction then
		pcall(function()
			local mbAny: any = menuBackAction
			if mbAny.Released then
				local mbConn = mbAny.Released:Connect(function()
					local nav = opts.uiNavigator
					local relFn: (() -> boolean)? = if nav then nav.onMenuBackReleased else nil
					local closeFn: (() -> ())? = if nav then nav.onModalClosed else nil
					if typeof(relFn) == "function" then
						relFn()
					elseif typeof(closeFn) == "function" then
						closeFn()
					end
				end)
				if mbConn then table.insert(trackedConns, mbConn) end
			end
		end)
	end

	-- Death / respawn modal & L2 hold auto-close
	local function hookCharacterDeath(char: Model)
		local hum = char:FindFirstChildOfClass("Humanoid")
		if hum then
			table.insert(
				trackedConns,
				hum.Died:Connect(function()
					if l2Held then releaseL2() end
					r2Held = false
					local nav = opts.uiNavigator
					local closeFn: (() -> ())? = if nav then nav.onModalClosed else nil
					if typeof(closeFn) == "function" then closeFn() end
				end)
			)
		end
	end
	if localPlayer then
		if localPlayer.Character then hookCharacterDeath(localPlayer.Character) end
		table.insert(
			trackedConns,
			localPlayer.CharacterAdded:Connect(function(newChar: Model)
				if l2Held then releaseL2() end
				r2Held = false
				local nav = opts.uiNavigator
				local closeFn: (() -> ())? = if nav then nav.onModalClosed else nil
				if typeof(closeFn) == "function" then closeFn() end
				hookCharacterDeath(newChar)
			end)
		)
	end

	-- L3 CAS fallback in case default sprint or platform overlay intercepts Thumbstick1 click
	if not l3CasBound then
		local okCas = pcall(function()
			ContextActionService:BindActionAtPriority(L3_FALLBACK_ACTION, function(_name: string, state: Enum.UserInputState, _inputObj: InputObject)
				if state ~= Enum.UserInputState.Begin then return Enum.ContextActionResult.Pass end
				if l2Held or isBlockedByState() or isModalOpen() then return Enum.ContextActionResult.Pass end
				if opts.onFlashStep then
					opts.onFlashStep(getAimPos(65))
					return Enum.ContextActionResult.Sink
				end
				return Enum.ContextActionResult.Pass
			end, false, 2000, Enum.KeyCode.ButtonL3)
		end)
		if okCas then l3CasBound = true end
	end

	local sig = RunService.PreRender or RunService.RenderStepped
	if sig then renderConn = sig:Connect(EasyGamepadController.step) end
end

function EasyGamepadController.destroy()
	local rc = renderConn
	if rc then
		renderConn = nil
		pcall(function() rc:Disconnect() end)
	end
	if l3CasBound then
		l3CasBound = false
		pcall(function() ContextActionService:UnbindAction(L3_FALLBACK_ACTION) end)
	end
	for _, conn in ipairs(trackedConns) do
		pcall(function() conn:Disconnect() end)
	end
	table.clear(trackedConns)
	releaseL2()
	initialized = false
end

return EasyGamepadController
