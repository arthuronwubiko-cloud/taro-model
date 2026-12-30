--!strict
-- Easy-to-Use Gamepad UI Navigator & One-Press NPC Modal Focus
--   * Custom matte gilded Tarot SelectionImageObject (RGB <= 217, ApplyStrokeMode.Border)
--   * Instant smart default GuiService.SelectedObject focus on Quest Givers, Alchemist Reid, Madam Clara, Boat Dealers, Herb Gacha, Sea Map Board
--   * Consistent L1/R1 main tab switching, L2/R2 sub-tab cycling, Right-Stick scroll/3D spin, ButtonB close
--   * Hybrid GamepadService Virtual Cursor on JourneyMap & TradingTable, ALWAYS calling DisableGamepadCursor() on close

local GamepadService = game:GetService("GamepadService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local TarosInputRegistry = require(Shared:WaitForChild("TarosInputRegistry"))

local EasyGamepadUINavigator = {}

local selectionBox: Frame? = nil
local activeModalName: string? = nil
local _activeModalFrame: Frame? = nil
local activeScroller: ScrollingFrame? = nil
local initialized = false
local renderConn: RBXScriptConnection? = nil
local rightStickY = 0
local rightStickX = 0

local callbacks: {
	cycleMenuTab: ((dir: number) -> ())?,
	cycleSubTab: ((dir: number) -> ())?,
	closeModal: (() -> ())?,
	rotateViewport: ((dx: number) -> ())?,
} = {}

local FREE_CURSOR_MODALS: { [string]: boolean } = {
	JourneyMap = true,
	TradingTable = true,
}

local PRIMARY_PATTERNS_BY_MODAL: { [string]: { string } } = {
	QuestGiver = { "ACCEPTRECOMMENDED", "ACCEPT RECOMMENDED", "ACCEPT" },
	ApothecaryCauldron = { "DRINKPOTION", "DRINK RANK", "BREWPOTION", "BREW NEXT", "BREW" },
	PathwaySanctum = { "AWAKENPATHWAY", "AWAKEN PATHWAY", "5,000", "INITIATE" },
	BoatDealer = { "SPAWNLASTOWNED", "SPAWN LAST OWNED", "SPAWN", "LAUNCH" },
	HerbGacha = { "ROLLHERB", "ROLL RANDOM", "ROLL" },
	HerbTrader = { "ROLLHERB", "ROLL RANDOM", "ROLL" },
	FruitGacha = { "ROLLHERB", "ROLLFRUIT", "ROLL RANDOM", "ROLL" },
	FruitTrader = { "ROLLHERB", "ROLLFRUIT", "ROLL RANDOM", "ROLL" },
	BossRematch = { "SUMMON REMATCH", "SUMMON" },
	SeaMapBoardModal = { "PINRECOMMENDED", "RECOMMENDEDPIN", "RECOMMENDED", "PIN WAYPOINT", "PIN" },
	SeaMapBoard = { "PINRECOMMENDED", "RECOMMENDEDPIN", "RECOMMENDED", "PIN WAYPOINT", "PIN" },
	WorldPulseWidget = { "TRACKFLASHPOINT", "TRACK", "PIN", "TELEPORT", "VIEW", "DISMISS", "CLOSE" },
	CombatRecapWidget = { "REMATCH", "RETRY", "PRESET", "DISMISS", "CLOSE" },
	HeldHerbPod = { "CONSUME", "EAT", "STORE", "KEEP", "DROP", "CLOSE" },
}

local function ensureSelectionObject(): Frame
	if selectionBox and selectionBox.Parent then return selectionBox end
	local f = Instance.new("Frame")
	f.Name = "TarosGamepadSelection"
	f.Size = UDim2.fromScale(1, 1)
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0

	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 8)
	c.Parent = f

	local s = Instance.new("UIStroke")
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Color = Color3.fromRGB(214, 178, 72)
	s.Thickness = 2.4
	s.Parent = f

	selectionBox = f
	return f
end

local function isSelectableButton(inst: Instance): boolean
	if not (inst:IsA("TextButton") or inst:IsA("ImageButton")) then return false end
	local go = inst :: GuiObject
	if not go.Visible then return false end
	local cur: Instance? = go.Parent
	while cur and not cur:IsA("ScreenGui") do
		if cur:IsA("GuiObject") and not (cur :: GuiObject).Visible then return false end
		cur = cur.Parent
	end
	return true
end

function EasyGamepadUINavigator.resolvePrimaryButton(modalName: string, container: Instance): GuiObject?
	-- 1. Explicit GamepadPrimaryAction attribute wins first
	for _, d in ipairs(container:GetDescendants()) do
		if isSelectableButton(d) and d:GetAttribute("GamepadPrimaryAction") == true then return d :: GuiObject end
	end

	-- 2. Modal-specific smart text/name match
	local patterns = PRIMARY_PATTERNS_BY_MODAL[modalName]
	if patterns then
		for _, pat in ipairs(patterns) do
			local upPat = string.upper(pat)
			for _, d in ipairs(container:GetDescendants()) do
				if isSelectableButton(d) then
					local nm = string.upper(d.Name)
					local tx = if d:IsA("TextButton") then string.upper(d.Text) else ""
					if string.find(nm, upPat, 1, true) or string.find(tx, upPat, 1, true) then return d :: GuiObject end
				end
			end
		end
	end

	-- 3. Fallback: first visible interactive button whose Name does not contain "CLOSE" (else close button)
	local closeFallback: GuiObject? = nil
	for _, d in ipairs(container:GetDescendants()) do
		if isSelectableButton(d) then
			local nm = string.upper(d.Name)
			if string.find(nm, "CLOSE", 1, true) then
				if not closeFallback then closeFallback = d :: GuiObject end
			else
				return d :: GuiObject
			end
		end
	end
	return closeFallback
end

function EasyGamepadUINavigator.onModalOpened(modalName: string, modalFrame: Frame?, scroller: ScrollingFrame?, explicitPrimary: GuiObject?)
	activeModalName = modalName
	_activeModalFrame = modalFrame
	activeScroller = scroller
	TarosInputRegistry.setContextEnabled("MenuInputContext", true)

	if modalFrame then pcall(function()
		local mfAny: any = modalFrame
		mfAny.SelectionGroup = true
	end) end

	local selObj = ensureSelectionObject()
	local target: GuiObject? = explicitPrimary
	if not target and modalFrame then target = EasyGamepadUINavigator.resolvePrimaryButton(modalName, modalFrame) end
	if target then pcall(function()
		local tAny: any = target
		tAny.SelectionImageObject = selObj
	end) end

	if TarosInputRegistry.isGamepadPreferred() then
		if FREE_CURSOR_MODALS[modalName] then
			pcall(function()
				if target then
					GamepadService:EnableGamepadCursor(target)
				elseif modalFrame then
					GamepadService:EnableGamepadCursor(modalFrame)
				end
			end)
		else
			pcall(function() GamepadService:DisableGamepadCursor() end)
		end
		if target then pcall(function() GuiService.SelectedObject = target end) end
	end
end

function EasyGamepadUINavigator.focusOptionalModal(modalName: string, root: Instance?): boolean
	local target: Instance? = root
	if not target then
		local ok, found = pcall(function(): Instance?
			local lp = Players.LocalPlayer
			local pgui = if lp then lp:FindFirstChildOfClass("PlayerGui") else nil
			return if pgui then pgui:FindFirstChild(modalName, true) else nil
		end)
		if ok then target = found end
	end
	if not target then return false end
	local frame: Frame? = if target:IsA("Frame") then target :: Frame else nil
	if frame and not frame.Visible then return false end
	local scroller: ScrollingFrame? = nil
	if target:IsA("ScrollingFrame") then
		scroller = target :: ScrollingFrame
	else
		local s = target:FindFirstChildWhichIsA("ScrollingFrame", true)
		if s and s:IsA("ScrollingFrame") then scroller = s :: ScrollingFrame end
	end
	local primary = EasyGamepadUINavigator.resolvePrimaryButton(modalName, target)
	EasyGamepadUINavigator.onModalOpened(modalName, frame, scroller, primary)
	return primary ~= nil
end

function EasyGamepadUINavigator.onModalClosed()
	activeModalName = nil
	_activeModalFrame = nil
	activeScroller = nil
	rightStickY = 0
	rightStickX = 0
	TarosInputRegistry.setContextEnabled("MenuInputContext", false)
	pcall(function() GamepadService:DisableGamepadCursor() end)
	pcall(function() GuiService.SelectedObject = nil end)
end

function EasyGamepadUINavigator.handleModalInput(input: InputObject): boolean
	if not activeModalName then return false end
	local kc = input.KeyCode
	if kc == Enum.KeyCode.ButtonB then
		if callbacks.closeModal then
			callbacks.closeModal()
		else
			EasyGamepadUINavigator.onModalClosed()
		end
		return true
	elseif kc == Enum.KeyCode.ButtonL1 then
		if callbacks.cycleMenuTab then callbacks.cycleMenuTab(-1) end
		return true
	elseif kc == Enum.KeyCode.ButtonR1 then
		if callbacks.cycleMenuTab then callbacks.cycleMenuTab(1) end
		return true
	elseif kc == Enum.KeyCode.ButtonL2 then
		if callbacks.cycleSubTab then callbacks.cycleSubTab(-1) end
		return true
	elseif kc == Enum.KeyCode.ButtonR2 then
		if callbacks.cycleSubTab then callbacks.cycleSubTab(1) end
		return true
	end
	return false
end

function EasyGamepadUINavigator.isModalActive(): boolean return activeModalName ~= nil end

local inputChangedConn: RBXScriptConnection? = nil

function EasyGamepadUINavigator.onMenuBackReleased(): boolean
	if not activeModalName then return false end
	if callbacks.closeModal then callbacks.closeModal() end
	EasyGamepadUINavigator.onModalClosed()
	return true
end

function EasyGamepadUINavigator.init(opts: {
	cycleMenuTab: ((dir: number) -> ())?,
	cycleSubTab: ((dir: number) -> ())?,
	closeModal: (() -> ())?,
	rotateViewport: ((dx: number) -> ())?,
}?)
	if opts then
		callbacks.cycleMenuTab = opts.cycleMenuTab
		callbacks.cycleSubTab = opts.cycleSubTab
		callbacks.closeModal = opts.closeModal
		callbacks.rotateViewport = opts.rotateViewport
	end
	if initialized then return end
	initialized = true
	ensureSelectionObject()

	inputChangedConn = UserInputService.InputChanged:Connect(function(input: InputObject)
		if not activeModalName then return end
		if input.KeyCode == Enum.KeyCode.Thumbstick2 then
			rightStickX = if math.abs(input.Position.X) > 0.16 then input.Position.X else 0
			rightStickY = if math.abs(input.Position.Y) > 0.16 then input.Position.Y else 0
		end
	end)

	local sig = RunService.PreRender or RunService.RenderStepped
	if sig then
		renderConn = sig:Connect(function(dt: number)
			if not activeModalName then return end
			if activeScroller and math.abs(rightStickY) > 0.16 then
				local cur = activeScroller.CanvasPosition
				local nextY = math.max(0, cur.Y - rightStickY * 460 * (tonumber(dt) or 0.016))
				activeScroller.CanvasPosition = Vector2.new(cur.X, nextY)
			end
			if callbacks.rotateViewport and math.abs(rightStickX) > 0.16 then callbacks.rotateViewport(rightStickX * 1.8 * (tonumber(dt) or 0.016)) end
		end)
	end
end

function EasyGamepadUINavigator.destroy()
	local ic = inputChangedConn
	if ic then
		inputChangedConn = nil
		pcall(function() ic:Disconnect() end)
	end
	local rc = renderConn
	if rc then
		renderConn = nil
		pcall(function() rc:Disconnect() end)
	end
	EasyGamepadUINavigator.onModalClosed()
	initialized = false
end

return EasyGamepadUINavigator
