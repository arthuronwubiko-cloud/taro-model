--!nonstrict
-- Sandbox Worker 4 Adversarial UI, Gamepad IAS, Theme-Switch & Audio VM Probe
-- Strictly READ-ONLY against roblox/src/. Run via s4_ui_perf_static.py which bundles
-- all real roblox/src modules into __SANDBOX_MODULES.

local _origType = type
local _g = getfenv(0)
assert(_origType(_g.__SANDBOX_MODULES) == "table", "Must run via s4_ui_perf_static.py")

local _checks = {}
local _findings = {}
local _metrics = {}

local function jsonEscape(s)
	s = tostring(s)
	s = string.gsub(s, "\\", "\\\\")
	s = string.gsub(s, '"', '\\"')
	s = string.gsub(s, "\n", "\\n")
	s = string.gsub(s, "\r", "\\r")
	s = string.gsub(s, "\t", "\\t")
	return '"' .. s .. '"'
end

local function jsonEncode(v)
	local t = _origType(v)
	if v == nil then
		return "null"
	elseif t == "boolean" then
		return if v then "true" else "false"
	elseif t == "number" then
		if v ~= v or v == math.huge or v == -math.huge then
			return "null"
		end
		return tostring(v)
	elseif t == "string" then
		return jsonEscape(v)
	elseif t == "table" then
		local isArr = true
		local maxIdx = 0
		local count = 0
		for k in pairs(v) do
			count += 1
			if _origType(k) ~= "number" or k < 1 or math.floor(k) ~= k then
				isArr = false
				break
			end
			if k > maxIdx then
				maxIdx = k
			end
		end
		if count == 0 then
			return "[]"
		end
		if isArr and maxIdx == count then
			local parts = {}
			for i = 1, maxIdx do
				parts[i] = jsonEncode(v[i])
			end
			return "[" .. table.concat(parts, ",") .. "]"
		else
			local parts = {}
			for k, val in pairs(v) do
				table.insert(parts, jsonEscape(tostring(k)) .. ":" .. jsonEncode(val))
			end
			table.sort(parts)
			return "{" .. table.concat(parts, ",") .. "}"
		end
	end
	return jsonEscape(tostring(v))
end

local function recordCheck(group, id, ok, detail)
	table.insert(_checks, {
		group = group,
		id = id,
		ok = ok == true,
		detail = tostring(detail or ""),
	})
end

local function recordFinding(severity, fileLine, repro, actual, expected, impact)
	table.insert(_findings, {
		severity = severity,
		file_line = fileLine,
		repro = repro,
		actual = actual,
		expected = expected,
		impact = impact,
	})
end

-- =========================================================================
-- HEADLESS ROBLOX SHIM (with real InputContext, StyleSheet, ScreenInsets)
-- =========================================================================
local makeColor3
local Color3MT = {
	__index = {
		Lerp = function(self, other, a)
			a = math.clamp(a or 0, 0, 1)
			return makeColor3(self.R + (other.R - self.R) * a, self.G + (other.G - self.G) * a, self.B + (other.B - self.B) * a)
		end,
	},
	__eq = function(a, b)
		if _origType(a) ~= "table" or _origType(b) ~= "table" then return false end
		return math.abs((a.R or 0) - (b.R or 0)) < 0.004
			and math.abs((a.G or 0) - (b.G or 0)) < 0.004
			and math.abs((a.B or 0) - (b.B or 0)) < 0.004
	end,
	__tostring = function(self)
		return string.format("RGB(%d,%d,%d)", math.floor(self.R * 255 + 0.5), math.floor(self.G * 255 + 0.5), math.floor(self.B * 255 + 0.5))
	end,
}
makeColor3 = function(r, g, b)
	return setmetatable({ R = r or 0, G = g or 0, B = b or 0, __rbxType = "Color3" }, Color3MT)
end
Color3 = {
	new = function(r, g, b) return makeColor3(r or 0, g or 0, b or 0) end,
	fromRGB = function(r, g, b) return makeColor3((r or 0) / 255, (g or 0) / 255, (b or 0) / 255) end,
	fromHSV = function(_h, _s, v) return makeColor3(v or 0, v or 0, v or 0) end,
}

local function makeVec2(x, y)
	local mt = {
		__add = function(a, b) return makeVec2(a.X + b.X, a.Y + b.Y) end,
		__sub = function(a, b) return makeVec2(a.X - b.X, a.Y - b.Y) end,
		__index = function(self, k)
			if k == "Magnitude" then return math.sqrt(self.X * self.X + self.Y * self.Y) end
			return nil
		end,
	}
	return setmetatable({ X = x or 0, Y = y or 0, __rbxType = "Vector2" }, mt)
end
Vector2 = { new = makeVec2, zero = makeVec2(0, 0) }

local makeVec3
local Vec3MT = {
	__add = function(a, b) return makeVec3(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end,
	__sub = function(a, b) return makeVec3(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end,
	__mul = function(a, b)
		if _origType(b) == "number" then return makeVec3(a.X * b, a.Y * b, a.Z * b) end
		if _origType(a) == "number" then return makeVec3(b.X * a, b.Y * a, b.Z * a) end
		return makeVec3(a.X * b.X, a.Y * b.Y, a.Z * b.Z)
	end,
	__unm = function(a) return makeVec3(-a.X, -a.Y, -a.Z) end,
	__index = function(self, k)
		if k == "Magnitude" then return math.sqrt(self.X * self.X + self.Y * self.Y + self.Z * self.Z) end
		if k == "Unit" then
			local m = math.sqrt(self.X * self.X + self.Y * self.Y + self.Z * self.Z)
			if m < 1e-6 then return makeVec3(0, 0, 0) end
			return makeVec3(self.X / m, self.Y / m, self.Z / m)
		end
		if k == "Dot" then
			return function(a, b) return a.X * b.X + a.Y * b.Y + a.Z * b.Z end
		end
		if k == "Cross" then
			return function(a, b) return makeVec3(a.Y * b.Z - a.Z * b.Y, a.Z * b.X - a.X * b.Z, a.X * b.Y - a.Y * b.X) end
		end
		return nil
	end,
}
makeVec3 = function(x, y, z)
	return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0, __rbxType = "Vector3" }, Vec3MT)
end
Vector3 = { new = makeVec3, zero = makeVec3(0, 0, 0) }

local function makeCF(pos, look)
	pos = pos or makeVec3(0, 0, 0)
	look = look or makeVec3(0, 0, -1)
	local l = look.Unit
	if l.Magnitude < 1e-4 then l = makeVec3(0, 0, -1) end
	local r = l:Cross(makeVec3(0, 1, 0))
	if r.Magnitude < 1e-4 then r = makeVec3(1, 0, 0) else r = r.Unit end
	local u = r:Cross(l).Unit
	return {
		Position = pos,
		LookVector = l,
		RightVector = r,
		UpVector = u,
		Lerp = function(self, other, alpha)
			local a = math.clamp(alpha or 0, 0, 1)
			return makeCF(
				makeVec3(self.Position.X + (other.Position.X - self.Position.X) * a, self.Position.Y + (other.Position.Y - self.Position.Y) * a, self.Position.Z + (other.Position.Z - self.Position.Z) * a),
				makeVec3(self.LookVector.X + (other.LookVector.X - self.LookVector.X) * a, self.LookVector.Y + (other.LookVector.Y - self.LookVector.Y) * a, self.LookVector.Z + (other.LookVector.Z - self.LookVector.Z) * a)
			)
		end,
	}
end
CFrame = {
	new = function(a, b, c)
		if _origType(a) == "table" then return makeCF(a) end
		return makeCF(makeVec3(a or 0, b or 0, c or 0))
	end,
	lookAt = function(eye, tgt)
		return makeCF(eye, tgt - eye)
	end,
}

local function makeUDim(s, o) return { Scale = s or 0, Offset = o or 0, __rbxType = "UDim" } end
UDim = { new = makeUDim }
local function makeUDim2(xs, xo, ys, yo)
	return { X = makeUDim(xs, xo), Y = makeUDim(ys, yo), __rbxType = "UDim2" }
end
UDim2 = {
	new = makeUDim2,
	fromOffset = function(x, y) return makeUDim2(0, x, 0, y) end,
	fromScale = function(x, y) return makeUDim2(x, 0, y, 0) end,
}

ColorSequenceKeypoint = { new = function(t, c) return { Time = t, Value = c } end }
ColorSequence = { new = function(a) return { Keypoints = if _origType(a) == "table" then a else {} } end }
NumberSequenceKeypoint = { new = function(t, v) return { Time = t, Value = v } end }
NumberSequence = { new = function(a) return { Keypoints = if _origType(a) == "table" then a else {} } end }
NumberRange = { new = function(a, b) return { Min = a or 0, Max = b or a or 0 } end }
TweenInfo = { new = function(...) return { ... } end }
Rect = { new = function(a, b, c, d) return { Min = makeVec2(a, b), Max = makeVec2(c, d) } end }
Font = { fromEnum = function(e) return e end, new = function(f) return f end }

local function makeEnumGroup(name, items)
	local grp = {}
	for _, k in ipairs(items) do
		grp[k] = { Name = k, EnumType = name, __isEnum = true }
	end
	return setmetatable(grp, {
		__index = function(self, k)
			local v = { Name = k, EnumType = name, __isEnum = true }
			rawset(self, k, v)
			return v
		end,
	})
end
Enum = setmetatable({
	Font = makeEnumGroup("Font", { "Gotham", "GothamBold", "GothamBlack", "GothamMedium", "SourceSans", "SourceSansBold", "RobotoMono", "Antique", "Bodoni", "Merriweather", "Garamond" }),
	ApplyStrokeMode = makeEnumGroup("ApplyStrokeMode", { "Border", "Contextual" }),
	ScreenInsets = makeEnumGroup("ScreenInsets", { "DeviceSafeInsets", "CoreUISafeInsets", "TopbarSafeInsets", "None" }),
	TextXAlignment = makeEnumGroup("TextXAlignment", { "Left", "Center", "Right" }),
	TextYAlignment = makeEnumGroup("TextYAlignment", { "Top", "Center", "Bottom" }),
	TextTruncate = makeEnumGroup("TextTruncate", { "None", "AtEnd", "SplitWord" }),
	FillDirection = makeEnumGroup("FillDirection", { "Horizontal", "Vertical" }),
	HorizontalAlignment = makeEnumGroup("HorizontalAlignment", { "Left", "Center", "Right" }),
	VerticalAlignment = makeEnumGroup("VerticalAlignment", { "Top", "Center", "Bottom" }),
	SortOrder = makeEnumGroup("SortOrder", { "LayoutOrder", "Name" }),
	AutomaticSize = makeEnumGroup("AutomaticSize", { "None", "X", "Y", "XY" }),
	ScaleType = makeEnumGroup("ScaleType", { "Stretch", "Slice", "Tile", "Fit", "Crop" }),
	UserInputType = makeEnumGroup("UserInputType", { "Keyboard", "MouseButton1", "MouseMovement", "Touch", "Gamepad1", "Gamepad2", "Gamepad3", "Gamepad4", "Gamepad5", "Gamepad6", "Gamepad7", "Gamepad8" }),
	PreferredInput = makeEnumGroup("PreferredInput", { "KeyboardAndMouse", "Touch", "Gamepad" }),
	KeyCode = makeEnumGroup("KeyCode", { "ButtonA", "ButtonB", "ButtonX", "ButtonY", "ButtonL1", "ButtonR1", "ButtonL2", "ButtonR2", "ButtonL3", "ButtonR3", "ButtonStart", "ButtonSelect", "DPadUp", "DPadDown", "DPadLeft", "DPadRight", "Thumbstick1", "Thumbstick2", "Space", "Q", "R", "T", "E", "F", "G", "Z", "X", "C", "V", "J", "K", "M", "Tab", "Escape" }),
	ZIndexBehavior = makeEnumGroup("ZIndexBehavior", { "Sibling", "Global" }),
	ScrollBarInset = makeEnumGroup("ScrollBarInset", { "None", "ScrollBar", "Always" }),
	ScrollingDirection = makeEnumGroup("ScrollingDirection", { "X", "Y", "XY" }),
	BulkMoveMode = makeEnumGroup("BulkMoveMode", { "FireAllEvents", "FireCFrameChanged" }),
	Material = makeEnumGroup("Material", { "Plastic", "SmoothPlastic", "Wood", "Metal", "Stone", "Neon", "Slate", "Cobblestone" }),
	HighlightDepthMode = makeEnumGroup("HighlightDepthMode", { "AlwaysOnTop", "Occluded" }),
}, {
	__index = function(self, k)
		local grp = makeEnumGroup(k, {})
		rawset(self, k, grp)
		return grp
	end,
})

typeof = function(v)
	if _origType(v) == "table" then
		if v.__rbxType then return v.__rbxType end
		if v.__isEnum then return "EnumItem" end
		if v.ClassName then return "Instance" end
	end
	return _origType(v)
end

local function makeSignal()
	local conns = {}
	return {
		Connect = function(_, fn)
			local c = { Connected = true, _fn = fn }
			function c:Disconnect()
				c.Connected = false
			end
			table.insert(conns, c)
			return c
		end,
		Fire = function(_, ...)
			for _, c in ipairs(conns) do
				if c.Connected then
					pcall(c._fn, ...)
				end
			end
		end,
		Wait = function() return nil end,
	}
end

local _viewportSize = makeVec2(800, 360)
local _touchEnabled = true
local _preferredInput = Enum.PreferredInput.Touch
local _clockOffset = 0
local _origOs = os
local _origClock = _origOs.clock
os = setmetatable({
	clock = function() return _origClock() + _clockOffset end,
}, { __index = _origOs })
local _firedEvents = {}
local _styleRules = {}

task = {
	spawn = function(fn, ...) fn(...) end,
	defer = function(fn, ...) fn(...) end,
	delay = function(_t, fn, ...) return { _fn = fn } end,
	cancel = function() end,
	wait = function() return 0.016 end,
}

local function makeInstance(className, name)
	local children = {}
	local attrs = {}
	local tags = {}
	local attrSignals = {}
	local propSignals = {}
	local raw = {
		ClassName = className,
		Name = name or className,
		Parent = nil,
		Visible = true,
		Active = true,
		Enabled = true,
		BorderSizePixel = 0,
		BackgroundTransparency = 0,
		BackgroundColor3 = Color3.fromRGB(163, 162, 165),
		TextColor3 = Color3.fromRGB(27, 42, 53),
		TextStrokeTransparency = 1,
		Text = "",
		TextSize = 14,
		TextWrapped = false,
		TextScaled = false,
		TextTruncate = Enum.TextTruncate.None,
		Font = Enum.Font.Gotham,
		Size = UDim2.fromOffset(0, 0),
		Position = UDim2.fromOffset(0, 0),
		AnchorPoint = makeVec2(0, 0),
		CanvasPosition = makeVec2(0, 0),
		CanvasSize = UDim2.fromOffset(0, 0),
		AutomaticSize = Enum.AutomaticSize.None,
		AutomaticCanvasSize = Enum.AutomaticSize.None,
		Scale = 1,
		ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets,
		IgnoreGuiInset = false,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual,
		Color = Color3.fromRGB(0, 0, 0),
		Thickness = 1,
		CFrame = makeCF(),
		Position3 = makeVec3(0, 0, 0),
		MouseButton1Click = makeSignal(),
		CharacterAdded = makeSignal(),
		Died = makeSignal(),
		Activated = makeSignal(),
		FocusLost = makeSignal(),
		Pressed = makeSignal(),
		Released = makeSignal(),
		OnClientEvent = makeSignal(),
		_explicitProps = {},
		_props = {},
	}
	local inst
	local methods = {}
	function methods:IsA(cls)
		if self.ClassName == cls then return true end
		if cls == "GuiObject" then
			return self.ClassName == "Frame" or self.ClassName == "TextLabel" or self.ClassName == "TextButton"
				or self.ClassName == "TextBox" or self.ClassName == "ImageLabel" or self.ClassName == "ImageButton"
				or self.ClassName == "ScrollingFrame" or self.ClassName == "ViewportFrame" or self.ClassName == "CanvasGroup"
				or self.ClassName == "InputActionLabel"
		end
		if cls == "BasePart" then return self.ClassName == "Part" or self.ClassName == "MeshPart" end
		return false
	end
	function methods:GetChildren() return children end
	function methods:GetDescendants()
		local out = {}
		local function walk(n)
			for _, ch in ipairs(n:GetChildren()) do
				table.insert(out, ch)
				walk(ch)
			end
		end
		walk(self)
		return out
	end
	function methods:FindFirstChild(n, recursive)
		for _, ch in ipairs(children) do
			if ch.Name == n then return ch end
		end
		if recursive then
			for _, ch in ipairs(children) do
				local f = ch:FindFirstChild(n, true)
				if f then return f end
			end
		end
		return nil
	end
	function methods:FindFirstChildOfClass(cls)
		for _, ch in ipairs(children) do
			if ch.ClassName == cls then return ch end
		end
		return nil
	end
	function methods:FindFirstChildWhichIsA(cls, recursive)
		for _, ch in ipairs(children) do
			if ch:IsA(cls) then return ch end
		end
		if recursive then
			for _, ch in ipairs(children) do
				local f = ch:FindFirstChildWhichIsA(cls, true)
				if f then return f end
			end
		end
		return nil
	end
	function methods:WaitForChild(n, _t) return self:FindFirstChild(n) end
	function methods:SetAttribute(k, v)
		attrs[k] = v
		if attrSignals[k] then attrSignals[k]:Fire(v) end
	end
	function methods:GetAttribute(k) return attrs[k] end
	function methods:GetAttributeChangedSignal(k)
		if not attrSignals[k] then attrSignals[k] = makeSignal() end
		return attrSignals[k]
	end
	function methods:GetPropertyChangedSignal(k)
		if not propSignals[k] then propSignals[k] = makeSignal() end
		return propSignals[k]
	end
	function methods:AddTag(t) tags[t] = true end
	function methods:RemoveTag(t) tags[t] = nil end
	function methods:HasTag(t) return tags[t] == true end
	function methods:GetTags()
		local out = {}
		for k in pairs(tags) do table.insert(out, k) end
		return out
	end
	function methods:SetProperty(k, v)
		raw._props[k] = v
	end
	function methods:SetProperties(tbl)
		if _origType(tbl) == "table" then
			for k, v in pairs(tbl) do raw._props[k] = v end
		end
	end
	function methods:GetProperty(k) return raw._props[k] end
	function methods:GetProperties() return raw._props end
	function methods:FireServer(payload)
		table.insert(_firedEvents, { remote = raw.Name, payload = payload })
	end
	function methods:Destroy()
		if raw.Parent then
			local pChildren = raw.Parent:GetChildren()
			for i = #pChildren, 1, -1 do
				if pChildren[i] == self then table.remove(pChildren, i) end
			end
		end
		raw.Parent = nil
	end
	function methods:ClearAllChildren()
		for i = #children, 1, -1 do
			children[i].Parent = nil
			children[i] = nil
		end
	end

	local function resolveRect(node)
		if node.ClassName == "ScreenGui" then
			local safe = node.ScreenInsets == Enum.ScreenInsets.DeviceSafeInsets
			if safe and _viewportSize.X <= 900 and _viewportSize.Y <= 480 then
				return 44, 0, _viewportSize.X - 88, _viewportSize.Y - 12
			end
			return 0, 0, _viewportSize.X, _viewportSize.Y
		end
		local px, py, pw, ph = 0, 0, _viewportSize.X, _viewportSize.Y
		local uiScale = 1
		if node.Parent and node.Parent:IsA("GuiObject") then
			px, py, pw, ph = resolveRect(node.Parent)
		elseif node.Parent and node.Parent.ClassName == "ScreenGui" then
			px, py, pw, ph = resolveRect(node.Parent)
		end
		local scObj = node:FindFirstChildOfClass("UIScale")
		if scObj then uiScale = scObj.Scale or 1 end
		local sz = raw.Size
		local pos = raw.Position
		local ap = raw.AnchorPoint
		local w = (sz.X.Scale * pw + sz.X.Offset) * uiScale
		local h = (sz.Y.Scale * ph + sz.Y.Offset) * uiScale
		local x = px + (pos.X.Scale * pw + pos.X.Offset) - ap.X * w
		local y = py + (pos.Y.Scale * ph + pos.Y.Offset) - ap.Y * h
		return x, y, w, h
	end

	inst = setmetatable({}, {
		__index = function(_, k)
			if k == "AbsolutePosition" then
				local x, y = resolveRect(inst)
				return makeVec2(x, y)
			elseif k == "AbsoluteSize" then
				local _, _, w, h = resolveRect(inst)
				return makeVec2(w, h)
			end
			if raw[k] ~= nil then return raw[k] end
			if methods[k] then return methods[k] end
			return nil
		end,
		__newindex = function(_, k, v)
			if k == "Parent" then
				if raw.Parent and raw.Parent ~= v then
					local oldC = raw.Parent:GetChildren()
					for i = #oldC, 1, -1 do
						if oldC[i] == inst then table.remove(oldC, i) end
					end
				end
				raw.Parent = v
				if v and _origType(v.GetChildren) == "function" then
					table.insert(v:GetChildren(), inst)
				end
				return
			end
			if k == "BackgroundColor3" or k == "TextColor3" or k == "Font" then
				raw._explicitProps[k] = v
			end
			raw[k] = v
			if propSignals[k] then propSignals[k]:Fire(v) end
		end,
	})
	if className == "StyleRule" then
		table.insert(_styleRules, inst)
	end
	return inst
end

Instance = { new = makeInstance }

local PlayerGui = makeInstance("PlayerGui", "PlayerGui")
local LocalPlayer = makeInstance("Player", "LocalPlayer")
LocalPlayer.UserId = 1001
LocalPlayer.Name = "SandboxTester"
LocalPlayer.DisplayName = "SandboxTester"
LocalPlayer.Character = nil
LocalPlayer:SetAttribute("UiScale", 1.0)
local _origGetChildOfClass = LocalPlayer.FindFirstChildOfClass
LocalPlayer.FindFirstChildOfClass = function(self, cls)
	if cls == "PlayerGui" then return PlayerGui end
	return _origGetChildOfClass(self, cls)
end

local PlayersService = makeInstance("Folder", "Players")
PlayersService.LocalPlayer = LocalPlayer
PlayersService.GetPlayers = function() return { LocalPlayer } end
PlayersService.GetPlayerFromCharacter = function() return nil end

local CameraObj = makeInstance("Camera", "CurrentCamera")
CameraObj.ViewportSize = _viewportSize
CameraObj.CFrame = makeCF(makeVec3(0, 14, 15))
Workspace = makeInstance("Folder", "Workspace")
Workspace.CurrentCamera = CameraObj
Workspace.GetServerTimeNow = function() return 100000 end

local _mockGlyphMode = "Xbox" -- toggled to "PlayStation" to test glyph switching
local UserInputServiceMock = makeInstance("Folder", "UserInputService")
UserInputServiceMock.TouchEnabled = _touchEnabled
UserInputServiceMock.PreferredInput = _preferredInput
UserInputServiceMock.InputBegan = makeSignal()
UserInputServiceMock.InputChanged = makeSignal()
UserInputServiceMock.InputEnded = makeSignal()
UserInputServiceMock.GetFocusedTextBox = function() return nil end
UserInputServiceMock.GetLastInputType = function()
	if _preferredInput == Enum.PreferredInput.Gamepad then return Enum.UserInputType.Gamepad1 end
	if _preferredInput == Enum.PreferredInput.Touch then return Enum.UserInputType.Touch end
	return Enum.UserInputType.Keyboard
end
UserInputServiceMock.GetStringForKeyCode = function(_, kc)
	if _mockGlyphMode == "PlayStation" then
		if kc == Enum.KeyCode.ButtonA then return "Cross" end
		if kc == Enum.KeyCode.ButtonB then return "Circle" end
		if kc == Enum.KeyCode.ButtonX then return "Square" end
		if kc == Enum.KeyCode.ButtonY then return "Triangle" end
		if kc == Enum.KeyCode.ButtonR1 then return "R1" end
		if kc == Enum.KeyCode.ButtonR2 then return "R2" end
	else
		if kc == Enum.KeyCode.ButtonA then return "A" end
		if kc == Enum.KeyCode.ButtonB then return "B" end
		if kc == Enum.KeyCode.ButtonX then return "X" end
		if kc == Enum.KeyCode.ButtonY then return "Y" end
	end
	return kc.Name
end
UserInputServiceMock.GetImageForKeyCode = function(_, kc)
	if _mockGlyphMode == "PlayStation" then
		return "rbxasset://textures/ui/Controls/PlayStationController/" .. kc.Name .. ".png"
	end
	return "rbxasset://textures/ui/Controls/XboxController/" .. kc.Name .. ".png"
end

local GamepadServiceMock = {
	_cursorEnabled = false,
	_enableCount = 0,
	_disableCount = 0,
	EnableGamepadCursor = function(self) self._cursorEnabled = true; self._enableCount += 1 end,
	DisableGamepadCursor = function(self) self._cursorEnabled = false; self._disableCount += 1 end,
}
local GuiServiceMock = { SelectedObject = nil }
local RunServiceMock = {
	IsStudio = function() return true end,
	IsClient = function() return true end,
	IsServer = function() return false end,
	RenderStepped = makeSignal(),
	PreRender = makeSignal(),
	Heartbeat = makeSignal(),
}
local TweenServiceMock = {
	Create = function(_, inst, _info, goals)
		local c = makeSignal()
		return {
			Completed = c,
			Play = function()
				for k, v in pairs(goals) do inst[k] = v end
				c:Fire()
			end,
			Cancel = function() end,
		}
	end,
}
local CollectionServiceMock = {
	_tagged = {},
	GetTagged = function(self, t) return self._tagged[t] or {} end,
	AddTag = function(self, i, t) self._tagged[t] = self._tagged[t] or {}; table.insert(self._tagged[t], i); i:AddTag(t) end,
	GetInstanceAddedSignal = function() return makeSignal() end,
	GetInstanceRemovedSignal = function() return makeSignal() end,
}
local ContextActionServiceMock = {
	_bound = {},
	BindActionAtPriority = function(self, n, fn, _b, p, ...) self._bound[n] = { fn = fn, prio = p, keys = { ... } } end,
	UnbindAction = function(self, n) self._bound[n] = nil end,
}

local RemotesMap = {}
local MockRemotes = {
	getEvent = function(name)
		if not RemotesMap[name] then RemotesMap[name] = makeInstance("RemoteEvent", name) end
		return RemotesMap[name]
	end,
	getUnreliableEvent = function(name)
		if not RemotesMap[name] then RemotesMap[name] = makeInstance("UnreliableRemoteEvent", name) end
		return RemotesMap[name]
	end,
}

local function makeDirProxy(name)
	local p = { Name = name, __mockDir = true }
	function p:WaitForChild(n) return if n == "Herbs" or n == "Pathways" or n == "Tabs" then makeDirProxy(n) else n end
	function p:FindFirstChild(n)
		if n == "Herbs" or n == "Pathways" or n == "Tabs" then return makeDirProxy(n) end
		if _g.__SANDBOX_MODULES[n] then return n end
		return nil
	end
	return p
end
local SharedProxy = makeDirProxy("Shared")
local ClientProxy = makeDirProxy("Client")
local ReplicatedStorageMock = makeInstance("Folder", "ReplicatedStorage")
ReplicatedStorageMock.WaitForChild = function(_, n) return if n == "Shared" then SharedProxy else makeInstance("Folder", n) end
ReplicatedStorageMock.FindFirstChild = function(_, n) return if n == "Shared" then SharedProxy else nil end

local SERVICES = {
	Players = PlayersService,
	ReplicatedStorage = ReplicatedStorageMock,
	Workspace = Workspace,
	UserInputService = UserInputServiceMock,
	GamepadService = GamepadServiceMock,
	GuiService = GuiServiceMock,
	RunService = RunServiceMock,
	TweenService = TweenServiceMock,
	CollectionService = CollectionServiceMock,
	ContextActionService = ContextActionServiceMock,
	SoundService = makeInstance("Folder", "SoundService"),
	TextChatService = makeInstance("Folder", "TextChatService"),
	Lighting = makeInstance("Folder", "Lighting"),
}
game = { GetService = function(_, n) return SERVICES[n] or makeInstance("Folder", n) end }

local _modCache = { Remotes = MockRemotes }
require = function(target)
	local key = if _origType(target) == "string" then target elseif _origType(target) == "table" and target.Name then target.Name else tostring(target)
	if _modCache[key] ~= nil then return _modCache[key] end
	local fn = _g.__SANDBOX_MODULES[key]
	if not fn then error("Missing sandbox module: " .. tostring(key)) end
	local prev = _g.script
	local dir = _g.__SANDBOX_MODULE_DIRS[key] or "shared"
	_g.script = {
		Name = key,
		Parent = makeDirProxy(dir),
	}
	setfenv(fn, _g)
	local res = fn()
	_g.script = prev
	_modCache[key] = res
	return res
end

-- =========================================================================
-- 1. AUDIO CATALOG REALITY CHECK
-- =========================================================================
local AudioCatalog = require("AudioCatalog")
local totalCues = AudioCatalog.getCueCount()
local preloadIds = AudioCatalog.getPreloadIds()
local idUseCount = {}
local totalLayerRefs = 0
local vocalHits = {}
local vocalWords = { "grunt", "scream", "voice", "vocal", "groan", "shout", "yell", "cry", "moan", "gasp", "laugh" }
for _, cid in ipairs(AudioCatalog.CUE_ORDER) do
	local def = AudioCatalog.CUES[cid]
	local lower = string.lower((def.id or "") .. " " .. (def.label or ""))
	for _, w in ipairs(vocalWords) do
		if string.find(lower, w, 1, true) then
			table.insert(vocalHits, cid .. ":" .. w)
		end
	end
	for _, ly in ipairs(def.layers) do
		totalLayerRefs += 1
		idUseCount[ly.assetId] = (idUseCount[ly.assetId] or 0) + 1
	end
end
_metrics.audio = {
	total_cues = totalCues,
	unique_ids = #preloadIds,
	total_layer_refs = totalLayerRefs,
	vocal_hits = vocalHits,
	id_use_count = idUseCount,
}
recordCheck("audio", "cue_count_64", totalCues == 64, "cues=" .. tostring(totalCues))
recordCheck("audio", "zero_vocal_cues", #vocalHits == 0, "vocal_hits=" .. tostring(#vocalHits))
recordCheck("audio", "unique_id_diversity", #preloadIds >= 32, string.format("unique=%d/%d cues (%.1f%% reuse ratio)", #preloadIds, totalCues, (1 - #preloadIds / math.max(1, totalCues)) * 100))

-- =========================================================================
-- 2. GAMEPAD / CONTROLLER IAS AUDIT
-- =========================================================================
local TarosInputRegistry = require("TarosInputRegistry")
local GamepadComfortConfig = require("GamepadComfortConfig")
local EasyGamepadController = require("EasyGamepadController")
local EasyGamepadUINavigator = require("EasyGamepadUINavigator")
local GamepadSmartAssist = require("GamepadSmartAssist")

local folder = TarosInputRegistry.ensureContexts(PlayerGui)
local nestedContexts = 0
local mixedBindings = 0
local reservedBound = {}
local contextsMeta = {}
for _, ic in ipairs(folder:GetChildren()) do
	if ic.ClassName == "InputContext" then
		local actionCount = 0
		for _, child in ipairs(ic:GetChildren()) do
			if child.ClassName == "InputContext" then nestedContexts += 1 end
			if child.ClassName == "InputAction" then
				actionCount += 1
				for _, b in ipairs(child:GetChildren()) do
					if b.ClassName == "InputContext" then nestedContexts += 1 end
					if b.ClassName == "InputBinding" then
						if b.KeyCode ~= nil and b.UIButton ~= nil then mixedBindings += 1 end
						if b.KeyCode == Enum.KeyCode.ButtonStart or b.KeyCode == Enum.KeyCode.ButtonSelect then
							table.insert(reservedBound, ic.Name .. "." .. child.Name)
						end
					end
				end
			end
		end
		table.insert(contextsMeta, {
			name = ic.Name,
			priority = ic.Priority,
			sink = ic.Sink,
			default_enabled = ic.Enabled,
			action_count = actionCount,
		})
	end
end
recordCheck("gamepad", "flat_sibling_inputcontexts", nestedContexts == 0, "nested=" .. tostring(nestedContexts))
recordCheck("gamepad", "isolated_inputbindings", mixedBindings == 0, "mixed=" .. tostring(mixedBindings))
recordCheck("gamepad", "no_reserved_start_select", #reservedBound == 0, "reserved=" .. tostring(#reservedBound))

-- Test L2 + A under live Studio IAS Sink (gameProcessed = true) vs mock (gameProcessed = false)
local firedSkillsMock = {}
local firedSkillsLiveSink = {}
local m1Count = 0
_preferredInput = Enum.PreferredInput.Gamepad
UserInputServiceMock.PreferredInput = Enum.PreferredInput.Gamepad

local useLiveSinkFlag = false
EasyGamepadController.init({
	getSkillSlots = function()
		return {
			{ key = "Z", name = "Iron Jab", skillUid = "s_Z", locked = false },
			{ key = "X", name = "Helm Slam", skillUid = "s_X", locked = false },
			{ key = "C", name = "Gale Cut", skillUid = "s_C", locked = false },
			{ key = "V", name = "Awakened Finale", skillUid = "s_V", locked = false },
			{ key = "F", name = "Air Vault", skillUid = "s_F", locked = false },
			{ key = "G", name = "Chrono Shift", skillUid = "s_G", locked = false },
		}
	end,
	onSkillBegin = function(k)
		if useLiveSinkFlag then table.insert(firedSkillsLiveSink, k) else table.insert(firedSkillsMock, k) end
	end,
	onM1 = function() m1Count += 1 end,
})

local function gpInput(kc)
	return { UserInputType = Enum.UserInputType.Gamepad1, KeyCode = kc, Position = makeVec3(0, 0, 0) }
end

-- Hold R2 auto-combo
EasyGamepadController.onInputBegan(gpInput(Enum.KeyCode.ButtonR2), false)
_clockOffset += 0.30
EasyGamepadController.step(0.016)
_clockOffset += 0.30
EasyGamepadController.step(0.016)
EasyGamepadController.onInputEnded(gpInput(Enum.KeyCode.ButtonR2))
recordCheck("gamepad", "hold_r2_auto_combo", m1Count >= 3, "m1_fired=" .. tostring(m1Count))

-- Hold L2 + ButtonA with gameProcessed = false (mock case)
useLiveSinkFlag = false
EasyGamepadController.onInputBegan(gpInput(Enum.KeyCode.ButtonL2), false)
local palCtx = TarosInputRegistry.getContext("SkillPaletteContext")
local palEnabledOnL2 = palCtx and palCtx.Enabled == true
EasyGamepadController.onInputBegan(gpInput(Enum.KeyCode.ButtonA), false)
EasyGamepadController.onInputEnded(gpInput(Enum.KeyCode.ButtonA))
EasyGamepadController.onInputEnded(gpInput(Enum.KeyCode.ButtonL2))
recordCheck("gamepad", "hold_l2_diamond_mock_gp_false", #firedSkillsMock == 1 and firedSkillsMock[1] == "V", "fired=" .. table.concat(firedSkillsMock, ","))

-- Hold L2 + ButtonA with gameProcessed = true (LIVE STUDIO IAS Sink=true behavior!)
useLiveSinkFlag = true
EasyGamepadController.onInputBegan(gpInput(Enum.KeyCode.ButtonL2), false)
local palSinksLive = palCtx and palCtx.Sink == true and palCtx.Enabled == true
EasyGamepadController.onInputBegan(gpInput(Enum.KeyCode.ButtonA), palSinksLive)
EasyGamepadController.onInputEnded(gpInput(Enum.KeyCode.ButtonA))
EasyGamepadController.onInputEnded(gpInput(Enum.KeyCode.ButtonL2))
local l2SinkBug = palSinksLive and (#firedSkillsLiveSink == 0)
recordCheck("gamepad", "hold_l2_diamond_live_ias_sink", not l2SinkBug, "palSink=" .. tostring(palSinksLive) .. " fired_with_gameProcessed_true=" .. tostring(#firedSkillsLiveSink))
if l2SinkBug then
	recordFinding(
		"HIGH",
		"roblox/src/client/EasyGamepadController.luau:520-522",
		"Hold ButtonL2 (enables SkillPaletteContext with Sink=true, Priority=2200) then press ButtonA (SkillV) when Roblox IAS marks gameProcessedEvent=true",
		"InputBegan returns early at line 520 (`if gameProcessed then return end`); 0 skills fired. TarosInputRegistry.getAction() is never connected to InputAction.Pressed/Released anywhere in src/.",
		"Diamond/Radial skill buttons Z/X/C/V/F/G fire reliably while SkillPaletteContext sinks ButtonA from jumping.",
		"In live Roblox Studio with PlayerScriptsUseInputActionSystem=Enabled, Hold-L2 + A/B/X/Y/R1/R2 risks dropping all skill casts silently, even though headless tests pass because they pass gameProcessed=false."
	)
end

-- PlayStation glyph switching check
_mockGlyphMode = "PlayStation"
EasyGamepadController.onInputBegan(gpInput(Enum.KeyCode.ButtonL2), false)
local gpHud = PlayerGui:FindFirstChild("TarosGamepadHud")
local diamondVBtn = gpHud and gpHud:FindFirstChild("Diamond_V", true)
local diamondVText = if diamondVBtn then diamondVBtn.Text else ""
EasyGamepadController.onInputEnded(gpInput(Enum.KeyCode.ButtonL2))
local hasPsGlyph = string.find(string.lower(diamondVText), "cross", 1, true) ~= nil or string.find(diamondVText, "×", 1, true) ~= nil
recordCheck("gamepad", "ps_glyph_auto_switch", hasPsGlyph, "Diamond_V.Text=" .. string.gsub(diamondVText, "\n", "\\n"))
if not hasPsGlyph then
	recordFinding(
		"MED",
		"roblox/src/client/EasyGamepadController.luau:291-295,376-407",
		"Mock UserInputService:GetStringForKeyCode(ButtonA) -> 'Cross' and GetImageForKeyCode -> PlayStationController icon, then open Hold-L2 Diamond palette",
		"Diamond_V.Text remains hardcoded Xbox label: '" .. string.gsub(diamondVText, "\n", " / ") .. "' (uses GamepadComfortConfig.DIAMOND_ORDER[i].label = X/Y/B/A). TarosInputRegistry.getPromptIconOrText / createInputBadge are never called anywhere outside TarosInputRegistry.luau.",
		"Buttons adapt dynamically to PlayStation glyphs (Square/Triangle/Circle/Cross) via GetImageForKeyCode / GetStringForKeyCode / InputActionLabel.",
		"PlayStation (PS4/PS5) players see Xbox face-button labels in the skill palette and welcome strip."
	)
end

-- Cruise control & Camera-Smart Broadside checks
local c0 = 0
local c1 = GamepadComfortConfig.nextCruiseMode(c0)
local c2 = GamepadComfortConfig.nextCruiseMode(c1)
local c3 = GamepadComfortConfig.nextCruiseMode(c2)
recordCheck("gamepad", "l3_cruise_cycle", c1 == 1.0 and c2 == 0.5 and c3 == 0.0, string.format("%.1f->%.1f->%.1f->%.1f", c0, c1, c2, c3))
local sBow = GamepadComfortConfig.resolveCameraSideFilter(makeVec3(0, 0, -1), makeVec3(1, 0, 0), makeVec3(0, 0, -1))
local sPort = GamepadComfortConfig.resolveCameraSideFilter(makeVec3(0, 0, -1), makeVec3(1, 0, 0), makeVec3(-1, 0, 0))
local sStbd = GamepadComfortConfig.resolveCameraSideFilter(makeVec3(0, 0, -1), makeVec3(1, 0, 0), makeVec3(1, 0, 0))
recordCheck("gamepad", "camera_smart_broadside", sBow == "Bow" and sPort == "Port" and sStbd == "Starboard", string.format("bow=%s port=%s stbd=%s", sBow, sPort, sStbd))

-- EasyGamepadUINavigator 1-press A focus & DisableGamepadCursor on close
EasyGamepadUINavigator.init({})
local seaModal = makeInstance("Frame", "SeaMapBoardModal")
local pinBtn = makeInstance("TextButton", "PinRecommendedBtn")
pinBtn.Text = "PIN WAYPOINT"
pinBtn.Parent = seaModal
local closeBtn = makeInstance("TextButton", "CloseBtn")
closeBtn.Text = "CLOSE"
closeBtn.Parent = seaModal
EasyGamepadUINavigator.onModalOpened("SeaMapBoardModal", seaModal, nil, nil)
local focusedPin = GuiServiceMock.SelectedObject == pinBtn
EasyGamepadUINavigator.onModalClosed()
local cursorOff = GamepadServiceMock._cursorEnabled == false and GamepadServiceMock._disableCount >= 1
local tradeModal = makeInstance("Frame", "TradingTable")
local tradeBtn = makeInstance("TextButton", "ConfirmBtn")
tradeBtn.Parent = tradeModal
EasyGamepadUINavigator.onModalOpened("TradingTable", tradeModal, nil, nil)
local cursorOnTrade = GamepadServiceMock._cursorEnabled == true
EasyGamepadUINavigator.onModalClosed()
local cursorOffTrade = GamepadServiceMock._cursorEnabled == false
recordCheck("gamepad", "seamap_1press_default_focus", focusedPin, "focused_pin_btn=" .. tostring(focusedPin))
recordCheck("gamepad", "virtual_cursor_disable_on_close", cursorOff and cursorOnTrade and cursorOffTrade, string.format("onTrade=%s offAfter=%s disableCalls=%d", tostring(cursorOnTrade), tostring(cursorOffTrade), GamepadServiceMock._disableCount))

_metrics.gamepad = {
	contexts = contextsMeta,
	nested_contexts = nestedContexts,
	mixed_bindings = mixedBindings,
	reserved_bound = reservedBound,
	l2_enabled_on_hold = palEnabledOnL2,
	l2_sink_drops_skills_live = l2SinkBug,
	ps_glyph_switch_works = hasPsGlyph,
}

-- =========================================================================
-- 3. ADVERSARIAL UI OVERFLOW, MOBILE 800x360@1.25x & LIVE THEME-SWITCH TEST
-- =========================================================================
local TarosStyleSheet = require("TarosStyleSheet")
local PathwayRankTabUI = require("PathwayRankTabUI")
local WorldPulseWidget = require("WorldPulseWidget")
local CombatRecapWidget = require("CombatRecapWidget")
local SpiritHerbRegistry = require("SpiritHerbRegistry")
local TitleRegistry = require("TitleRegistry")
local BossAccessoryRegistry = require("BossAccessoryRegistry")

local allHerbIds = {}
for _, h in ipairs(SpiritHerbRegistry.ALL or {}) do table.insert(allHerbIds, h.id) end
local allTitleIds = {}
for _, t in ipairs(TitleRegistry.LIST or {}) do table.insert(allTitleIds, t.id) end
local allAccIds = {}
for id in pairs(BossAccessoryRegistry.BY_ID or {}) do table.insert(allAccIds, id) end
local PathwayRegistry = require("PathwayRegistry")
local samplePathwayId = "chronos_weaver"
if not PathwayRegistry.get(samplePathwayId) then
	for pid in pairs(PathwayRegistry.BY_ID or {}) do
		samplePathwayId = pid
		break
	end
end

-- Build stress profile with 999,999,999 V|, 113 Herbs, 158 Titles, 60 Accessories
local stressProfile = {
	level = 4650,
	verits = 999999999,
	tarots = 999999999,
	bounty = 999999999,
	activePathwayId = samplePathwayId,
	pathwayId = samplePathwayId,
	pathwayRank = 1,
	currentRank = 1,
	pathwayMastery = 600,
	masteryArchive = { ["pathway:" .. samplePathwayId] = 600 },
	activeHerbId = allHerbIds[1],
	ownedHerbs = allHerbIds,
	unlockedTitles = allTitleIds,
	ownedAccessories = allAccIds,
	awakenedMoveToggles = {},
	awakenedMoves = { samplePathwayId .. ":Z", samplePathwayId .. ":X" },
	elixirsConsumed = { 9, 8, 7, 6, 5, 4, 3, 2, 1 },
	currentSeaId = 3,
}

local function makeUiCtx(modalW, modalH)
	local content = makeInstance("Frame", "ModalContent")
	content.Size = UDim2.fromOffset(modalW, modalH)
	local title = makeInstance("TextLabel", "ModalTitle")
	local sub = makeInstance("TextLabel", "ModalSub")
	local ctx = {
		getModalRefs = function() return { modalContent = content, modalTitle = title, modalSub = sub } end,
		getLatestState = function() return { profile = stressProfile, isAuthorizedDev = true, isDev = true } end,
		clearChildren = function(inst) inst:ClearAllChildren() end,
		makeScroller = function(parent)
			local s = makeInstance("ScrollingFrame", "Scroller")
			s.Size = UDim2.fromScale(1, 1)
			s.Parent = parent
			return s
		end,
		tag = function(inst, cls) TarosStyleSheet.tag(inst, cls) end,
		styleCorner = function(inst, r)
			local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, r); c.Parent = inst
		end,
		clampMatteInk = function(c) return c end,
		closeModal = function() end,
		addHeader = function(parent, text, _color, h)
			local l = makeInstance("TextLabel", "Header")
			l.Size = UDim2.new(1, -8, 0, h or 22)
			l.Text = text
			l.TextWrapped = true
			l.Parent = parent
			TarosStyleSheet.tag(l, "TarosTitle")
			return l
		end,
		addLabel = function(parent, text, h, tagName)
			local l = makeInstance("TextLabel", "Label")
			l.Size = UDim2.new(1, -8, 0, h or 24)
			l.Text = text
			l.TextWrapped = true
			l.Parent = parent
			if tagName then TarosStyleSheet.tag(l, tagName) end
			return l
		end,
	}
	return ctx, content
end

local _probeSg = makeInstance("ScreenGui", "ProbeStyleRoot")
_probeSg.Parent = PlayerGui
pcall(TarosStyleSheet.attach, _probeSg)

local matrixResults = {}
local viewports = {
	{ name = "1920x1080", w = 1920, h = 1080, touch = false },
	{ name = "1024x768", w = 1024, h = 768, touch = false },
	{ name = "800x360", w = 800, h = 360, touch = true },
}
local scales = { 0.75, 1.0, 1.25 }

local smallestRankPillW = math.huge
local overflowFindingsCount = 0
local explicitStyleBlocks = 0

local function estimateTextWidth(text, textSize)
	return #tostring(text) * (textSize * 0.56)
end

local function checkContainerOverflow(root, label, scale)
	local overflows = {}
	for _, d in ipairs(root:GetDescendants()) do
		if d.Visible and (d.ClassName == "TextLabel" or d.ClassName == "TextButton") then
			local txt = tostring(d.Text or "")
			if txt ~= "" and not d.TextWrapped and d.TextTruncate == Enum.TextTruncate.None then
				local aw = d.AbsoluteSize.X
				if aw > 0 then
					local estW = estimateTextWidth(txt, d.TextSize or 12)
					if estW > aw * 1.12 then
						table.insert(overflows, {
							name = d.Name,
							text = string.sub(txt, 1, 40),
							est_px = math.floor(estW + 0.5),
							avail_px = math.floor(aw + 0.5),
						})
					end
				end
			end
			-- Check inline explicit colors that block StyleSheet theme switching
			if d._explicitProps and (d._explicitProps.BackgroundColor3 ~= nil or d._explicitProps.TextColor3 ~= nil) then
				if #d:GetTags() > 0 then
					explicitStyleBlocks += 1
				end
			end
		end
	end
	if #overflows > 0 then
		overflowFindingsCount += #overflows
	end
	return overflows
end

for _, vp in ipairs(viewports) do
	_viewportSize = makeVec2(vp.w, vp.h)
	CameraObj.ViewportSize = _viewportSize
	for _, sc in ipairs(scales) do
		LocalPlayer:SetAttribute("UiScale", sc)
		-- Test PathwayRankTabUI (T06) inside proportional safe modal width
		local safeW = if vp.w <= 900 then vp.w - 88 else vp.w - 40
		local modalW = math.min(680, math.floor(safeW * 0.92))
		local modalH = math.min(440, math.floor((vp.h - 40) * 0.85))
		local ctx, content = makeUiCtx(modalW, modalH)
		local okR, errR = pcall(PathwayRankTabUI.render, ctx)
		local pillsTooNarrow = 0
		if okR then
			for _, d in ipairs(content:GetDescendants()) do
				if string.find(d.Name, "RankPill_", 1, true) then
					local pw = d.AbsoluteSize.X
					if pw > 0 and pw < smallestRankPillW then smallestRankPillW = pw end
					if pw > 0 and pw < 32 then pillsTooNarrow += 1 end
				end
			end
		end
		local ov = if okR then checkContainerOverflow(content, "PathwayRankTabUI_" .. vp.name, sc) else {}
		table.insert(matrixResults, {
			surface = "T06_PathwayRankTabUI",
			viewport = vp.name,
			ui_scale = sc,
			ok = okR,
			err = if okR then nil else tostring(errR),
			modal_w = modalW,
			pills_under_32px = pillsTooNarrow,
			text_overflows = #ov,
			sample_overflows = ov[1],
		})
	end
end

-- Check WorldPulseWidget & CombatRecapWidget with extreme strings + live theme switch
_viewportSize = makeVec2(800, 360)
CameraObj.ViewportSize = _viewportSize
LocalPlayer:SetAttribute("UiScale", 1.25)

local wpGui = nil
local okWp, errWp = pcall(function()
	wpGui = WorldPulseWidget.init(PlayerGui)
	WorldPulseWidget.setExpanded(true)
	WorldPulseWidget.applyPayload({
		herbStockRemainingSec = 14399,
		weatherDisplayName = "TEMPEST MAELSTROM OVERDRIVE",
		weatherStormBonusPct = 45,
		eventName = "Leviathan Observatory Eclipse Event",
		eventRemainingSec = 2399,
		flashpoint = {
			name = "Grand Harbor Defense: Iron Lock Citadel",
			summary = "Extreme overflow payload test 999,999,999 V| · 113 Herbs · 158 Titles · 60 Accessories",
			remainingSec = 1499,
			wave = 5,
			maxWaves = 5,
		},
	})
end)
local wpOv = if wpGui then checkContainerOverflow(wpGui, "WorldPulseWidget", 1.25) else {}
recordCheck("ui_stress", "world_pulse_init_and_overflow", okWp and wpGui ~= nil, string.format("ok=%s overflows=%d err=%s", tostring(okWp), #wpOv, tostring(errWp or "")))

local okCr, errCr = pcall(function()
	CombatRecapWidget.init(PlayerGui)
	CombatRecapWidget.show({
		killerName = "Grandmaster Sovereign of the Endless Clockwork Horizon",
		totalDamage = 999999999,
		hitCount = 99,
		topSources = {
			{ attackerName = "Sovereign", sourceLabel = "Awakened Astral Chronomancer Finale", damage = 500000000, hits = 40, percent = 50 },
			{ attackerName = "Sovereign", sourceLabel = "Twin Clockwork Revolver Burst", damage = 300000000, hits = 35, percent = 30 },
			{ attackerName = "Sovereign", sourceLabel = "Maelstrom Tidal Slam", damage = 199999999, hits = 24, percent = 20 },
		},
		counterTip = "Parry [R] during the golden ring telegraph before the second horizontal cleave.",
		displayDurationSec = 4.0,
	})
end)
local crGui = PlayerGui:FindFirstChild("CombatRecapScreenGui") or PlayerGui:FindFirstChild("CombatRecapWidget", true)
local crOv = if crGui then checkContainerOverflow(crGui, "CombatRecapWidget", 1.25) else {}
-- Count how many tagged elements in CombatRecapWidget ALSO set explicit inline colors (blocking StyleSheet!)
local crBlocked = 0
local crTagged = 0
if crGui then
	for _, d in ipairs(crGui:GetDescendants()) do
		if d:IsA("GuiObject") and #d:GetTags() > 0 then
			crTagged += 1
			if d._explicitProps and (d._explicitProps.BackgroundColor3 ~= nil or d._explicitProps.TextColor3 ~= nil) then
				crBlocked += 1
			end
		end
	end
end
recordCheck("ui_stress", "combat_recap_style_sheet_live_switch", crBlocked == 0, string.format("tagged=%d inline_override_blocked=%d overflows=%d", crTagged, crBlocked, #crOv))
if crBlocked > 0 then
	recordFinding(
		"MED",
		"roblox/src/client/CombatRecapWidget.luau:41-52,99",
		"Call CombatRecapWidget.init() then TarosStyleSheet.applyTheme('HighContrastPvP')",
		string.format("%d/%d tagged GuiObjects in CombatRecapWidget explicitly assign BackgroundColor3/TextColor3 inline (hardcoded COL_* palette), overriding StyleSheet StyleRule selectors.", crBlocked, crTagged),
		"Zero inline BackgroundColor3/TextColor3 assignments on StyleSheet-tagged widgets so HighContrastPvP live-recolors every panel instantaneously.",
		"Switching themes leaves CombatRecapWidget stuck in Victorian dark crimson/gold colors instead of High-Contrast PvP cyan/obsidian."
	)
end

-- Check live theme switching in TarosStyleSheet itself
local okTheme1 = pcall(TarosStyleSheet.applyTheme, "VictorianTarotGold")
local okTheme2 = pcall(TarosStyleSheet.applyTheme, "HighContrastPvP")
local activeThemeId = TarosStyleSheet.getTheme()
recordCheck("ui_stress", "stylesheet_rule_mutation", okTheme1 and okTheme2 and activeThemeId == "HighContrastPvP", "theme=" .. tostring(activeThemeId) .. " rules=" .. tostring(#_styleRules))

-- Also test T06 smallest rank pill width on 800x360
recordCheck("ui_stress", "t06_rank_pills_800x360", smallestRankPillW >= 28 or smallestRankPillW == math.huge, string.format("smallest_rank_pill_w=%.1fpx", if smallestRankPillW == math.huge then -1 else smallestRankPillW))
if smallestRankPillW < 36 and smallestRankPillW ~= math.huge then
	recordFinding(
		"LOW",
		"roblox/src/client/Tabs/PathwayRankTabUI.luau:78-84",
		"Render T06 PathwayRankTabUI at 800x360 with showRank0=true (10 rank pills R9..R0* inside PathwayRankPillStrip)",
		string.format("Smallest rank pill width = %.1fpx (< 44px touch guideline; readable but tight on compact phones).", smallestRankPillW),
		"Compact rank pills remain clearly legible (>= 36px) with zero text truncation.",
		"Minor readability squeeze on narrow notch phones when all 10 pills (R9..R0*) are rendered."
	)
end

-- Check PathwayRankTabUI header purity (should be near-100% tagged)
local t06Ctx, t06Content = makeUiCtx(680, 440)
pcall(PathwayRankTabUI.render, t06Ctx)
local t06Tagged, t06Blocked = 0, 0
for _, d in ipairs(t06Content:GetDescendants()) do
	if d:IsA("GuiObject") and #d:GetTags() > 0 then
		t06Tagged += 1
		if d._explicitProps and (d._explicitProps.BackgroundColor3 ~= nil or d._explicitProps.TextColor3 ~= nil or d._explicitProps.Font ~= nil) then
			t06Blocked += 1
		end
	end
end
recordCheck("ui_stress", "t06_stylesheet_purity", t06Blocked == 0, string.format("tagged=%d inline_override_blocked=%d", t06Tagged, t06Blocked))

_metrics.ui_stress = {
	herbs_loaded = #allHerbIds,
	titles_loaded = #allTitleIds,
	accessories_loaded = #allAccIds,
	matrix_runs = #matrixResults,
	matrix_results = matrixResults,
	smallest_rank_pill_w = if smallestRankPillW == math.huge then nil else smallestRankPillW,
	overflow_hits = overflowFindingsCount,
	tagged_inline_override_hits = explicitStyleBlocks,
	combat_recap_tagged = crTagged,
	combat_recap_blocked = crBlocked,
	t06_tagged = t06Tagged,
	t06_blocked = t06Blocked,
	world_pulse_overflows = #wpOv,
	combat_recap_overflows = #crOv,
}

local payload = {
	checks = _checks,
	findings = _findings,
	metrics = _metrics,
}
print("S4_JSON_BEGIN")
print(jsonEncode(payload))
print("S4_JSON_END")
