--!strict
-- Native 2026 Input Action System (IAS) Registry & Plug-and-Play Icon Badge Helper
-- Strictly flat sibling InputContext containers (ZERO nested InputContexts).
-- Strictly separate KeyboardBinding / GamepadBinding InputBinding leaves (ZERO mixed KeyCode + UIButton).
-- Reserved console buttons ButtonStart & ButtonSelect are NEVER bound here.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

export type ActionSpec = {
	name: string,
	keyboardKey: Enum.KeyCode?,
	gamepadKey: Enum.KeyCode?,
	fallbackText: string,
}

export type ContextSpec = {
	name: string,
	priority: number,
	sink: boolean,
	defaultEnabled: boolean,
	actions: { ActionSpec },
}

local TarosInputRegistry = {}

TarosInputRegistry.CONTEXT_SPECS = {
	{
		name = "CoreHudInputContext",
		priority = 1000,
		sink = false,
		defaultEnabled = true,
		actions = {
			{
				name = "RepeatOrMenu",
				keyboardKey = Enum.KeyCode.Tab,
				gamepadKey = Enum.KeyCode.DPadLeft,
				fallbackText = "D-LEFT",
			},
			{
				name = "JourneyMapToggle",
				keyboardKey = Enum.KeyCode.M,
				gamepadKey = Enum.KeyCode.DPadDown,
				fallbackText = "D-DOWN",
			},
		},
	},
	{
		name = "CoreCombatInputContext",
		priority = 2000,
		sink = false,
		defaultEnabled = true,
		actions = {
			{ name = "AttackOrGrapple", keyboardKey = nil, gamepadKey = Enum.KeyCode.ButtonR2, fallbackText = "R2" },
			{
				name = "DefenseParryBlock",
				keyboardKey = Enum.KeyCode.R,
				gamepadKey = Enum.KeyCode.ButtonX,
				fallbackText = "X",
			},
			{ name = "Dash", keyboardKey = Enum.KeyCode.Q, gamepadKey = Enum.KeyCode.ButtonB, fallbackText = "B" },
			{
				name = "JumpAirStep",
				keyboardKey = Enum.KeyCode.Space,
				gamepadKey = Enum.KeyCode.ButtonA,
				fallbackText = "A",
			},
			{
				name = "InteractOrRepair",
				keyboardKey = Enum.KeyCode.E,
				gamepadKey = Enum.KeyCode.ButtonY,
				fallbackText = "Y",
			},
			{ name = "SlotPrev", keyboardKey = nil, gamepadKey = Enum.KeyCode.ButtonL1, fallbackText = "L1" },
			{ name = "SlotNext", keyboardKey = nil, gamepadKey = Enum.KeyCode.ButtonR1, fallbackText = "R1" },
			{ name = "LockOn", keyboardKey = nil, gamepadKey = Enum.KeyCode.ButtonR3, fallbackText = "R3" },
			{
				name = "FlashStep",
				keyboardKey = Enum.KeyCode.T,
				gamepadKey = Enum.KeyCode.ButtonL3,
				fallbackText = "L3",
			},
			{
				name = "AuraOrBeast",
				keyboardKey = Enum.KeyCode.J,
				gamepadKey = Enum.KeyCode.DPadUp,
				fallbackText = "D-UP",
			},
			{
				name = "InstinctOrRace",
				keyboardKey = Enum.KeyCode.K,
				gamepadKey = Enum.KeyCode.DPadRight,
				fallbackText = "D-RIGHT",
			},
			{ name = "SkillPaletteHold", keyboardKey = nil, gamepadKey = Enum.KeyCode.ButtonL2, fallbackText = "L2" },
		},
	},
	{
		name = "SkillPaletteContext",
		priority = 2200,
		sink = true,
		defaultEnabled = false,
		actions = {
			{ name = "SkillZ", keyboardKey = Enum.KeyCode.Z, gamepadKey = Enum.KeyCode.ButtonX, fallbackText = "X" },
			{ name = "SkillX", keyboardKey = Enum.KeyCode.X, gamepadKey = Enum.KeyCode.ButtonY, fallbackText = "Y" },
			{ name = "SkillC", keyboardKey = Enum.KeyCode.C, gamepadKey = Enum.KeyCode.ButtonB, fallbackText = "B" },
			{ name = "SkillV", keyboardKey = Enum.KeyCode.V, gamepadKey = Enum.KeyCode.ButtonA, fallbackText = "A" },
			{ name = "SkillF", keyboardKey = Enum.KeyCode.F, gamepadKey = Enum.KeyCode.ButtonR1, fallbackText = "R1" },
			{ name = "SkillG", keyboardKey = Enum.KeyCode.G, gamepadKey = Enum.KeyCode.ButtonR2, fallbackText = "R2" },
		},
	},
	{
		name = "MenuInputContext",
		priority = 3000,
		sink = true,
		defaultEnabled = false,
		actions = {
			{
				name = "MenuBack",
				keyboardKey = Enum.KeyCode.Escape,
				gamepadKey = Enum.KeyCode.ButtonB,
				fallbackText = "B",
			},
			{ name = "MenuTabPrev", keyboardKey = nil, gamepadKey = Enum.KeyCode.ButtonL1, fallbackText = "L1" },
			{ name = "MenuTabNext", keyboardKey = nil, gamepadKey = Enum.KeyCode.ButtonR1, fallbackText = "R1" },
			{ name = "MenuSubPrev", keyboardKey = nil, gamepadKey = Enum.KeyCode.ButtonL2, fallbackText = "L2" },
			{ name = "MenuSubNext", keyboardKey = nil, gamepadKey = Enum.KeyCode.ButtonR2, fallbackText = "R2" },
		},
	},
	{
		name = "StasisInputContext",
		priority = 5000,
		sink = true,
		defaultEnabled = false,
		actions = {},
	},
} :: { ContextSpec }

local activeFolder: Folder? = nil
local contextMap: { [string]: Instance } = {}
local actionMap: { [string]: Instance } = {}

local function addBinding(actionInst: Instance, name: string, keyCode: Enum.KeyCode)
	if actionInst:FindFirstChild(name) then return end
	pcall(function()
		local binding = Instance.new("InputBinding")
		binding.Name = name
		binding.KeyCode = keyCode
		pcall(function()
			(binding :: any).PressedThreshold = 0.5
			(binding :: any).ReleasedThreshold = 0.2
		end)
		binding.Parent = actionInst
	end)
end

function TarosInputRegistry.ensureContexts(parentOverride: Instance?): Folder?
	local targetParent = parentOverride
	if not targetParent then
		local lp = Players.LocalPlayer
		if lp then targetParent = lp:FindFirstChildOfClass("PlayerGui") or lp:WaitForChild("PlayerGui", 3) end
	end
	if not targetParent then return nil end

	local folder: Folder? = targetParent:FindFirstChild("TarosInputContexts") :: Folder?
	local resolvedFolder: Folder
	if not folder then
		local createdFolder = Instance.new("Folder")
		createdFolder.Name = "TarosInputContexts"
		createdFolder.Parent = targetParent
		resolvedFolder = createdFolder
	else
		resolvedFolder = folder
	end
	activeFolder = resolvedFolder

	for _, spec in ipairs(TarosInputRegistry.CONTEXT_SPECS) do
		local ic = resolvedFolder:FindFirstChild(spec.name)
		if not ic then
			local ok, created = pcall(function()
				local inst = Instance.new("InputContext")
				inst.Name = spec.name
				inst.Priority = spec.priority
				inst.Sink = spec.sink
				inst.Enabled = spec.defaultEnabled
				inst.Parent = resolvedFolder
				return inst
			end)
			if ok and created then ic = created end
		end
		if ic then
			contextMap[spec.name] = ic
			for _, aSpec in ipairs(spec.actions) do
				local act = ic:FindFirstChild(aSpec.name)
				if not act then
					local okA, createdA = pcall(function()
						local a = Instance.new("InputAction")
						a.Name = aSpec.name
						a.Parent = ic
						return a
					end)
					if okA and createdA then act = createdA end
				end
				if act then
					actionMap[aSpec.name] = act
					if aSpec.keyboardKey then addBinding(act, "KeyboardBinding", aSpec.keyboardKey) end
					if aSpec.gamepadKey then addBinding(act, "GamepadBinding", aSpec.gamepadKey) end
				end
			end
		end
	end

	-- Optional shared ReplicatedStorage/Inputs mirror for Studio Input Action Manager visibility
	pcall(function()
		local inputsFolder = ReplicatedStorage:FindFirstChild("Inputs")
		if not inputsFolder then
			local f = Instance.new("Folder")
			f.Name = "Inputs"
			f.Parent = ReplicatedStorage
		end
	end)

	return resolvedFolder
end

function TarosInputRegistry.getContext(name: string): Instance?
	if contextMap[name] and contextMap[name].Parent then return contextMap[name] end
	if activeFolder and activeFolder.Parent then
		local found = activeFolder:FindFirstChild(name)
		if found then
			contextMap[name] = found
			return found
		end
	end
	local lp = Players.LocalPlayer
	local pg = lp and lp:FindFirstChildOfClass("PlayerGui")
	if pg then
		local folder = pg:FindFirstChild("TarosInputContexts")
		local found = folder and folder:FindFirstChild(name)
		if found then
			contextMap[name] = found
			return found
		end
		local direct = pg:FindFirstChild(name)
		if direct then
			contextMap[name] = direct
			return direct
		end
	end
	return nil
end

function TarosInputRegistry.getAction(actionName: string): Instance?
	if actionMap[actionName] and actionMap[actionName].Parent then return actionMap[actionName] end
	return nil
end

function TarosInputRegistry.setContextEnabled(name: string, enabled: boolean)
	local ic = TarosInputRegistry.getContext(name)
	if ic then pcall(function()
		local icAny: any = ic
		icAny.Enabled = enabled == true
	end) end
end

function TarosInputRegistry.getActiveContexts(): { [string]: Instance }
	local out: { [string]: Instance } = {}
	for k, v in pairs(contextMap) do
		if v and v.Parent then out[k] = v end
	end
	return out
end

function TarosInputRegistry.isGamepadPreferred(): boolean
	local prefKnown = false
	local prefGp = false
	pcall(function()
		local pref = (UserInputService :: any).PreferredInput
		if pref ~= nil then
			prefKnown = true
			if pref == (Enum :: any).PreferredInput.Gamepad then prefGp = true end
		end
	end)
	if prefKnown then return prefGp end
	return false
end

function TarosInputRegistry.getPromptIconOrText(keyCode: Enum.KeyCode, fallbackText: string): (string?, string)
	local imgUri: string? = nil
	pcall(function()
		local res = (UserInputService :: any):GetImageForKeyCode(keyCode)
		if typeof(res) == "string" and res ~= "" then imgUri = res end
	end)
	local displayTxt = fallbackText
	pcall(function()
		local str = (UserInputService :: any):GetStringForKeyCode(keyCode)
		if typeof(str) == "string" and str ~= "" then displayTxt = str end
	end)
	return imgUri, displayTxt
end

-- Creates a native InputActionLabel when available, else GetImageForKeyCode ImageLabel, else matte TextLabel.
function TarosInputRegistry.createInputBadge(parent: Instance, actionName: string, fallbackKeyCode: Enum.KeyCode, fallbackLabel: string, size: UDim2?): GuiObject
	local badgeSize = size or UDim2.fromOffset(26, 20)
	local act = TarosInputRegistry.getAction(actionName)
	if act then
		local ok, lbl = pcall(function()
			local inst = Instance.new("InputActionLabel") :: any
			inst.Name = "InputBadge_" .. actionName
			inst.InputAction = act
			inst.Size = badgeSize
			inst.BackgroundTransparency = 1
			inst.TextColor3 = Color3.fromRGB(214, 186, 98)
			inst.TextStrokeTransparency = 1
			inst.Font = Enum.Font.GothamBlack
			inst.TextSize = 11
			inst.Parent = parent
			return inst
		end)
		if ok and lbl then return lbl :: GuiObject end
	end

	local imgUri, resolvedText = TarosInputRegistry.getPromptIconOrText(fallbackKeyCode, fallbackLabel)
	if imgUri then
		local img = Instance.new("ImageLabel")
		img.Name = "InputBadge_" .. actionName
		img.Size = badgeSize
		img.BackgroundTransparency = 1
		img.Image = imgUri
		img.ScaleType = Enum.ScaleType.Fit
		img.Parent = parent
		return img
	end

	local txt = Instance.new("TextLabel")
	txt.Name = "InputBadge_" .. actionName
	txt.Size = badgeSize
	txt.BackgroundColor3 = Color3.fromRGB(28, 32, 46)
	txt.BorderSizePixel = 0
	txt.Font = Enum.Font.GothamBlack
	txt.TextSize = 10
	txt.TextColor3 = Color3.fromRGB(214, 186, 98)
	txt.TextStrokeTransparency = 1
	txt.Text = resolvedText
	txt.Parent = parent
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 4)
	corner.Parent = txt
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = Color3.fromRGB(168, 138, 62)
	stroke.Thickness = 1
	stroke.Parent = txt
	return txt
end

return TarosInputRegistry
