--!strict
-- Client Naval Helm & Turret Controller (Checkpoint 4):
--   * RunService.PreRender Motor6D kinetic ship driver (420-stud cull radius, zero per-frame allocs)
--   * Contextual InputContext (Priority = 2500, Sink = true) with separate Keyboard/Gamepad/Mobile UIButton
--     child InputBinding leaves (+ pcall ContextActionService fallback)
--   * Sleek non-glowing helm panel ONLY while seated (TextStrokeTransparency = 1, ApplyStrokeMode.Border)
--   * Parabolic Beam aiming arc preview, FireSalvo/FireTurret, Iron/Chain/Grape ammo cycle,
--     0 V| OOC Deck Repair, Stormwake [Z] Phase-Slip, and live Sea Danger + Weather Cell badge
--   * Leaves personal 4-slot hotbar (1-4) 100% untouched!

local CollectionService = game:GetService("CollectionService")
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))
local BinaryPacketCodec = require(Shared:WaitForChild("BinaryPacketCodec"))
local NavalVesselRegistry = require(Shared:WaitForChild("NavalVesselRegistry"))
local SeaWeatherConfig = require(Shared:WaitForChild("SeaWeatherConfig"))
local GamepadComfortConfig = require(Shared:WaitForChild("GamepadComfortConfig"))
local TarosStyleSheet = require(script.Parent:WaitForChild("TarosStyleSheet"))
local ThermalFpsGovernor = require(script.Parent:WaitForChild("ThermalFpsGovernor"))

local NavalTurretHUD = {}

local KINETIC_CULL_DIST = 420
local TURRET_AIM_SEND_INTERVAL = 0.10
local initialized = false
local seatedBoat: Model? = nil
local isGunner = false
local currentWeatherName = "Calm Seas"
local currentDangerLevel = 0
local currentAmmo = "Iron"
local lastTurretAimSentAt = 0
local inputCtxInst: Instance? = nil
local casBound = false
local fallbackClickConns: { RBXScriptConnection } = {}
local trackedConns: { RBXScriptConnection } = {}
local HP_BAR_CLASSES = { "BarHealth", "TarosBarWarn", "TarosBarDanger" }

local AMMO_CODES: { [string]: number } = {
	Iron = 0,
	Chain = 1,
	Grape = 2,
}

local function hashShipId(boat: Model): number
	local attrId = boat:GetAttribute("ShipId")
	if typeof(attrId) == "number" then return math.clamp(math.floor(attrId), 0, 0xFFFFFFFF) end
	local str = tostring(boat:GetAttribute("OwnerUserId") or boat.Name)
	local h = 5381
	for i = 1, #str do
		h = (h * 33 + string.byte(str, i)) % 0xFFFFFFFF
	end
	return h
end

local function sendTurretAimPacket(boat: Model, aimDir: Vector3, turretIdx: number)
	local okEv, ev = pcall(function(): any
		local remotesApi: { [string]: any } = Remotes :: any
		local fn: ((name: string) -> any)? = remotesApi.getUnreliableEvent
		if type(fn) == "function" then return fn("TurretAimUnreliable") end
		return nil
	end)
	if not okEv or not ev then return end
	local ammoCode = AMMO_CODES[currentAmmo] or 0
	local nowSec = os.clock()
	pcall(function() nowSec = Workspace:GetServerTimeNow() end)
	local okBuf, buf = pcall(BinaryPacketCodec.packTurretFire, hashShipId(boat), turretIdx, ammoCode, aimDir.X, aimDir.Y, aimDir.Z, nowSec)
	if okBuf and buf then pcall(function() ev:FireServer(buf) end) end
end

local screenGui: ScreenGui? = nil
local hudUiScale: UIScale? = nil
local panelFrame: Frame? = nil
local shipNameLbl: TextLabel? = nil
local shipMetaLbl: TextLabel? = nil
local hpBgFrame: Frame? = nil
local hpFill: Frame? = nil
local hpTextLbl: TextLabel? = nil
local ammoBtn: TextButton? = nil
local fireBtn: TextButton? = nil
local repairBtn: TextButton? = nil
local slipBtn: TextButton? = nil
local weatherLbl: TextLabel? = nil
local cruiseBadge: TextLabel? = nil

local arcAtt0: Attachment? = nil
local arcAtt1: Attachment? = nil
local arcBeam: Beam? = nil
local arcAnchor: Part? = nil

local kineticParts: { [BasePart]: Motor6D? } = {}

local function registerKinetic(inst: Instance)
	if not inst:IsA("BasePart") then return end
	local motor: Motor6D? = nil
	local model = inst:FindFirstAncestorOfClass("Model")
	if model and model.PrimaryPart then
		local m = model.PrimaryPart:FindFirstChild("KineticMotor_" .. inst.Name)
		if m and m:IsA("Motor6D") then motor = m end
	end
	kineticParts[inst] = motor
end

local function styleBorder(parent: GuiObject, col: Color3, thickness: number)
	local st = Instance.new("UIStroke")
	st.Color = col
	st.Thickness = thickness
	st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	st.Parent = parent
end

local function styleCorner(parent: GuiObject, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

local function makeBtn(parent: Instance, name: string, text: string, pos: UDim2, size: UDim2, bg: Color3?, fg: Color3, styleClass: string?): TextButton
	local b = Instance.new("TextButton")
	b.Name = name
	b.Position = pos
	b.Size = size
	b.BorderSizePixel = 0
	b.TextSize = 11
	b.TextWrapped = true
	b.TextStrokeTransparency = 1
	b.Text = text
	b.Parent = parent
	styleCorner(b, 6)
	styleBorder(b, Color3.fromRGB(196, 162, 78), 1)
	local styleTag = TarosStyleSheet and TarosStyleSheet.tag
	if styleTag then
		styleTag(b, styleClass or "TarosButton")
	else
		b.BackgroundColor3 = bg or Color3.fromRGB(30, 34, 48)
		b.TextColor3 = fg
	end
	return b
end

local function isCompactViewport(): boolean
	local prefKnown = false
	local prefTouch = false
	pcall(function()
		local pref = (UserInputService :: any).PreferredInput
		if pref ~= nil then
			prefKnown = true
			if pref == (Enum :: any).PreferredInput.Touch then prefTouch = true end
		end
	end)
	if prefKnown then
		if prefTouch then return true end
		local cam = Workspace.CurrentCamera
		if cam then
			local vp = cam.ViewportSize
			if vp.X <= 960 or vp.Y <= 520 then return true end
		end
		return false
	end
	if UserInputService.TouchEnabled then return true end
	local cam = Workspace.CurrentCamera
	if cam then
		local vp = cam.ViewportSize
		if vp.X <= 960 or vp.Y <= 520 then return true end
	end
	return false
end

local function applyHelmLayout()
	local pf = panelFrame
	if not pf then return end
	local cam = Workspace.CurrentCamera
	local vpW = if cam then cam.ViewportSize.X else 1920
	local compact = isCompactViewport()
	local narrowDesktop = (not compact) and (vpW < 1200)
	if compact or narrowDesktop then
		if narrowDesktop then
			pf.AnchorPoint = Vector2.new(1, 1)
			pf.Position = UDim2.new(1, -14, 1, -14)
		else
			pf.AnchorPoint = Vector2.new(1, 0)
			pf.Position = UDim2.new(1, -4, 0, 50)
		end
		pf.Size = UDim2.fromOffset(192, 92)
		if shipNameLbl then
			shipNameLbl.Position = UDim2.fromOffset(6, 2)
			shipNameLbl.Size = UDim2.new(1, -12, 0, 14)
			shipNameLbl.TextSize = 11
			shipNameLbl.TextTruncate = Enum.TextTruncate.AtEnd
		end
		if weatherLbl then
			weatherLbl.Position = UDim2.fromOffset(6, 15)
			weatherLbl.Size = UDim2.new(1, -12, 0, 13)
			weatherLbl.TextSize = 10
			weatherLbl.TextXAlignment = Enum.TextXAlignment.Left
			weatherLbl.TextTruncate = Enum.TextTruncate.AtEnd
		end
		if shipMetaLbl then shipMetaLbl.Visible = false end
		if hpBgFrame then
			hpBgFrame.Position = UDim2.fromOffset(6, 29)
			hpBgFrame.Size = UDim2.new(1, -12, 0, 12)
		end
		if fireBtn then
			fireBtn.Position = UDim2.fromOffset(4, 44)
			fireBtn.Size = UDim2.fromOffset(44, 44)
			fireBtn.TextSize = 10
			fireBtn.Text = "FIRE"
		end
		if ammoBtn then
			ammoBtn.Position = UDim2.fromOffset(50, 44)
			ammoBtn.Size = UDim2.fromOffset(44, 44)
			ammoBtn.TextSize = 10
			ammoBtn.Text = string.upper(currentAmmo)
		end
		if repairBtn then
			repairBtn.Position = UDim2.fromOffset(96, 44)
			repairBtn.Size = UDim2.fromOffset(44, 44)
			repairBtn.TextSize = 10
			repairBtn.Text = "FIX"
		end
		if slipBtn then
			slipBtn.Position = UDim2.fromOffset(142, 44)
			slipBtn.Size = UDim2.fromOffset(44, 44)
			slipBtn.TextSize = 10
			slipBtn.Text = "SLIP"
		end
	else
		pf.AnchorPoint = Vector2.new(1, 1)
		pf.Position = UDim2.new(1, -18, 1, -18)
		pf.Size = UDim2.fromOffset(310, 146)
		if shipNameLbl then
			shipNameLbl.Position = UDim2.fromOffset(8, 6)
			shipNameLbl.Size = UDim2.new(1, -16, 0, 20)
			shipNameLbl.TextSize = 13
			shipNameLbl.TextTruncate = Enum.TextTruncate.AtEnd
		end
		if shipMetaLbl then
			shipMetaLbl.Visible = true
			shipMetaLbl.Position = UDim2.fromOffset(8, 26)
			shipMetaLbl.Size = UDim2.new(1, -16, 0, 16)
			shipMetaLbl.TextSize = 10
		end
		if hpBgFrame then
			hpBgFrame.Position = UDim2.fromOffset(8, 45)
			hpBgFrame.Size = UDim2.new(1, -16, 0, 16)
		end
		if weatherLbl then
			weatherLbl.Position = UDim2.fromOffset(8, 65)
			weatherLbl.Size = UDim2.new(1, -16, 0, 16)
			weatherLbl.TextSize = 10
			weatherLbl.TextXAlignment = Enum.TextXAlignment.Left
			weatherLbl.TextTruncate = Enum.TextTruncate.AtEnd
		end
		if fireBtn then
			fireBtn.Position = UDim2.fromOffset(8, 94)
			fireBtn.Size = UDim2.fromOffset(70, 44)
			fireBtn.TextSize = 11
			fireBtn.Text = "[F] SALVO"
		end
		if ammoBtn then
			ammoBtn.Position = UDim2.fromOffset(82, 94)
			ammoBtn.Size = UDim2.fromOffset(66, 44)
			ammoBtn.TextSize = 11
			ammoBtn.Text = "[E] " .. string.upper(currentAmmo)
		end
		if repairBtn then
			repairBtn.Position = UDim2.fromOffset(152, 94)
			repairBtn.Size = UDim2.fromOffset(78, 44)
			repairBtn.TextSize = 11
			repairBtn.Text = "[G] 0 V| FIX"
		end
		if slipBtn then
			slipBtn.Position = UDim2.fromOffset(234, 94)
			slipBtn.Size = UDim2.fromOffset(68, 44)
			slipBtn.TextSize = 11
			slipBtn.Text = "[Z] SLIP"
		end
	end
end

local function getAimDirection(): Vector3
	local cam = Workspace.CurrentCamera
	if cam then return cam.CFrame.LookVector end
	if seatedBoat and seatedBoat.PrimaryPart then return seatedBoat.PrimaryPart.CFrame.LookVector end
	return Vector3.new(0, 0, -1)
end

local function fireSalvo(explicitSideFilter: string?)
	if not seatedBoat then return end
	local aimDir = getAimDirection()
	local sideFilter = explicitSideFilter
	if not sideFilter and seatedBoat.PrimaryPart then
		local isGp = false
		pcall(function()
			local pref = (UserInputService :: any).PreferredInput
			if pref == (Enum :: any).PreferredInput.Gamepad then isGp = true end
		end)
		if isGp then
			local hullCF = seatedBoat.PrimaryPart.CFrame
			sideFilter = GamepadComfortConfig.resolveCameraSideFilter(hullCF.LookVector, hullCF.RightVector, aimDir)
		end
	end
	sendTurretAimPacket(seatedBoat, aimDir, if sideFilter == "Port" then 1 elseif sideFilter == "Starboard" then 2 else 0)
	Remotes.getEvent("NavalAction"):FireServer({
		action = "FireSalvo",
		aimDir = aimDir,
		sideFilter = sideFilter,
	})
end

local function cycleAmmo() Remotes.getEvent("NavalAction"):FireServer({ action = "SwitchAmmo" }) end

local function requestRepair() Remotes.getEvent("NavalAction"):FireServer({ action = "RepairHull" }) end

local function requestPhaseSlip() Remotes.getEvent("NavalAction"):FireServer({ action = "ActivatePhaseSlip" }) end

local function toggleCruise()
	if not seatedBoat then return end
	local cur = tonumber(seatedBoat:GetAttribute("CruiseThrottle")) or 0
	local nextMode = GamepadComfortConfig.nextCruiseMode(cur)
	Remotes.getEvent("NavalAction"):FireServer({ action = "SetCruiseMode", mode = nextMode })
end

local function firePortSalvo() fireSalvo("Port") end

local function fireStarboardSalvo() fireSalvo("Starboard") end

local function dismountHelm()
	local lp = Players.LocalPlayer
	local char = lp and lp.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum and hum.SeatPart then
		hum.Sit = false
		hum.Jump = true
	end
end

local function ensureArcPreview()
	if arcBeam and arcAnchor and arcAnchor.Parent then return end
	local anchor = Instance.new("Part")
	anchor.Name = "NavalAimArcAnchor"
	anchor.Size = Vector3.new(0.2, 0.2, 0.2)
	anchor.Transparency = 1
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CastShadow = false
	anchor.Parent = Workspace
	local a0 = Instance.new("Attachment")
	a0.Parent = anchor
	local a1 = Instance.new("Attachment")
	a1.Parent = anchor
	local beam = Instance.new("Beam")
	beam.Attachment0 = a0
	beam.Attachment1 = a1
	beam.CurveSize0 = 18
	beam.CurveSize1 = 18
	beam.Width0 = 0.25
	beam.Width1 = 0.35
	beam.FaceCamera = true
	beam.LightEmission = 0
	beam.Brightness = 1.0
	beam.Transparency = NumberSequence.new(0.35)
	beam.Color = ColorSequence.new(Color3.fromRGB(214, 184, 88))
	beam.Enabled = false
	beam.Parent = anchor

	arcAnchor = anchor
	arcAtt0 = a0
	arcAtt1 = a1
	arcBeam = beam
end

local function clearFallbackClicks()
	for _, conn in ipairs(fallbackClickConns) do
		pcall(function() conn:Disconnect() end)
	end
	table.clear(fallbackClickConns)
end

local function ensureNavalInputContext(): Instance?
	if inputCtxInst and inputCtxInst.Parent then return inputCtxInst end
	local ok, ctx = pcall(function()
		local pgui = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui") or Players.LocalPlayer:WaitForChild("PlayerGui", 3)
		local ic = Instance.new("InputContext")
		ic.Name = "NavalHelmInputContext"
		ic.Priority = 2500
		ic.Sink = true
		ic.Enabled = false
		ic.Parent = pgui or Workspace
		return ic
	end)
	if ok and ctx then inputCtxInst = ctx end
	return inputCtxInst
end

local function bindContextualInputs(active: boolean)
	-- Try 2026 InputContext API (Priority = 2500, Sink = true) with separate Keyboard/Gamepad/Mobile UIButton leaves
	if active then
		local ic = ensureNavalInputContext()
		if ic and #ic:GetChildren() == 0 then
			local ok = pcall(function()
				local fireAct = Instance.new("InputAction")
				fireAct.Name = "NavalFireSalvo"
				local kbFire = Instance.new("InputBinding")
				kbFire.KeyCode = Enum.KeyCode.F
				kbFire.Parent = fireAct
				local gpFire = Instance.new("InputBinding")
				gpFire.KeyCode = Enum.KeyCode.ButtonR2
				gpFire.Parent = fireAct
				if fireBtn then
					local mbFire = Instance.new("InputBinding")
					mbFire.UIButton = fireBtn
					mbFire.Parent = fireAct
				end
				table.insert(trackedConns, fireAct.Pressed:Connect(function() fireSalvo(nil) end))
				fireAct.Parent = ic

				local ammoAct = Instance.new("InputAction")
				ammoAct.Name = "NavalCycleAmmo"
				local kbAmmo = Instance.new("InputBinding")
				kbAmmo.KeyCode = Enum.KeyCode.E
				kbAmmo.Parent = ammoAct
				local gpAmmo = Instance.new("InputBinding")
				gpAmmo.KeyCode = Enum.KeyCode.ButtonX
				gpAmmo.Parent = ammoAct
				if ammoBtn then
					local mbAmmo = Instance.new("InputBinding")
					mbAmmo.UIButton = ammoBtn
					mbAmmo.Parent = ammoAct
				end
				table.insert(trackedConns, ammoAct.Pressed:Connect(cycleAmmo))
				ammoAct.Parent = ic

				local repAct = Instance.new("InputAction")
				repAct.Name = "NavalRepairHull"
				local kbRep = Instance.new("InputBinding")
				kbRep.KeyCode = Enum.KeyCode.G
				kbRep.Parent = repAct
				local gpRep = Instance.new("InputBinding")
				gpRep.KeyCode = Enum.KeyCode.DPadDown
				gpRep.Parent = repAct
				if repairBtn then
					local mbRep = Instance.new("InputBinding")
					mbRep.UIButton = repairBtn
					mbRep.Parent = repAct
				end
				table.insert(trackedConns, repAct.Pressed:Connect(requestRepair))
				repAct.Parent = ic

				local slipAct = Instance.new("InputAction")
				slipAct.Name = "NavalPhaseSlip"
				local kbSlip = Instance.new("InputBinding")
				kbSlip.KeyCode = Enum.KeyCode.Z
				kbSlip.Parent = slipAct
				local gpSlip = Instance.new("InputBinding")
				gpSlip.KeyCode = Enum.KeyCode.DPadUp
				gpSlip.Parent = slipAct
				if slipBtn then
					local mbSlip = Instance.new("InputBinding")
					mbSlip.UIButton = slipBtn
					mbSlip.Parent = slipAct
				end
				table.insert(trackedConns, slipAct.Pressed:Connect(requestPhaseSlip))
				slipAct.Parent = ic

				local cruiseAct = Instance.new("InputAction")
				cruiseAct.Name = "NavalCruiseToggle"
				local gpCruise = Instance.new("InputBinding")
				gpCruise.KeyCode = Enum.KeyCode.ButtonL3
				gpCruise.Parent = cruiseAct
				table.insert(trackedConns, cruiseAct.Pressed:Connect(toggleCruise))
				cruiseAct.Parent = ic

				local portAct = Instance.new("InputAction")
				portAct.Name = "NavalPortSalvo"
				local gpPort = Instance.new("InputBinding")
				gpPort.KeyCode = Enum.KeyCode.ButtonL1
				gpPort.Parent = portAct
				table.insert(trackedConns, portAct.Pressed:Connect(firePortSalvo))
				portAct.Parent = ic

				local stbdAct = Instance.new("InputAction")
				stbdAct.Name = "NavalStarboardSalvo"
				local gpStbd = Instance.new("InputBinding")
				gpStbd.KeyCode = Enum.KeyCode.ButtonR1
				gpStbd.Parent = stbdAct
				table.insert(trackedConns, stbdAct.Pressed:Connect(fireStarboardSalvo))
				stbdAct.Parent = ic

				local dismountAct = Instance.new("InputAction")
				dismountAct.Name = "NavalDismount"
				local gpDismount = Instance.new("InputBinding")
				gpDismount.KeyCode = Enum.KeyCode.ButtonY
				gpDismount.Parent = dismountAct
				table.insert(trackedConns, dismountAct.Pressed:Connect(dismountHelm))
				dismountAct.Parent = ic

				local sinkJumpAct = Instance.new("InputAction")
				sinkJumpAct.Name = "NavalSinkJump"
				local gpSinkJump = Instance.new("InputBinding")
				gpSinkJump.KeyCode = Enum.KeyCode.ButtonA
				gpSinkJump.Parent = sinkJumpAct
				sinkJumpAct.Parent = ic

				local icAny: any = ic
				icAny.Enabled = true
			end)
			if ok then
				clearFallbackClicks()
			else
				pcall(function()
					local icAny: any = ic
					icAny.Enabled = false
				end)
				ic = nil
			end
		elseif ic then
			pcall(function()
				local icAny: any = ic
				icAny.Enabled = true
			end)
			clearFallbackClicks()
		end
		if not ic and not casBound then
			casBound = true
			clearFallbackClicks()
			if fireBtn then table.insert(fallbackClickConns, fireBtn.MouseButton1Click:Connect(function() fireSalvo() end)) end
			if ammoBtn then table.insert(fallbackClickConns, ammoBtn.MouseButton1Click:Connect(cycleAmmo)) end
			if repairBtn then table.insert(fallbackClickConns, repairBtn.MouseButton1Click:Connect(requestRepair)) end
			if slipBtn then table.insert(fallbackClickConns, slipBtn.MouseButton1Click:Connect(requestPhaseSlip)) end
			pcall(function()
				ContextActionService:BindActionAtPriority("NavalSalvoFallback", function(_, state)
					if state == Enum.UserInputState.Begin then
						fireSalvo()
						return Enum.ContextActionResult.Sink
					end
					return Enum.ContextActionResult.Pass
				end, false, 2500, Enum.KeyCode.F)
				ContextActionService:BindActionAtPriority("NavalAmmoFallback", function(_, state)
					if state == Enum.UserInputState.Begin then
						cycleAmmo()
						return Enum.ContextActionResult.Sink
					end
					return Enum.ContextActionResult.Pass
				end, false, 2500, Enum.KeyCode.E)
				ContextActionService:BindActionAtPriority("NavalRepairFallback", function(_, state)
					if state == Enum.UserInputState.Begin then
						requestRepair()
						return Enum.ContextActionResult.Sink
					end
					return Enum.ContextActionResult.Pass
				end, false, 2500, Enum.KeyCode.G)
				ContextActionService:BindActionAtPriority("NavalPhaseSlipFallback", function(_, state)
					if state == Enum.UserInputState.Begin then
						requestPhaseSlip()
						return Enum.ContextActionResult.Sink
					end
					return Enum.ContextActionResult.Pass
				end, false, 2500, Enum.KeyCode.Z)
			end)
		end
	elseif not active then
		local curCtx = inputCtxInst
		if curCtx then pcall(function()
			local ctxAny: any = curCtx
			ctxAny.Enabled = false
			for _, ch in ipairs(curCtx:GetChildren()) do
				ch:Destroy()
			end
		end) end
		clearFallbackClicks()
		if casBound then
			casBound = false
			pcall(function()
				ContextActionService:UnbindAction("NavalSalvoFallback")
				ContextActionService:UnbindAction("NavalAmmoFallback")
				ContextActionService:UnbindAction("NavalRepairFallback")
				ContextActionService:UnbindAction("NavalPhaseSlipFallback")
			end)
		end
	end
end

local function buildGui()
	local lp = Players.LocalPlayer
	local pgui = lp:WaitForChild("PlayerGui") :: PlayerGui
	local existing = pgui:FindFirstChild("NavalHelmHud")
	if existing then existing:Destroy() end

	local sg = Instance.new("ScreenGui")
	sg.Name = "NavalHelmHud"
	sg.ResetOnSpawn = false
	sg.IgnoreGuiInset = false
	sg.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	sg.Parent = pgui

	local scaleObj = Instance.new("UIScale")
	scaleObj.Name = "NavalHudScale"
	local initScale = tonumber(lp:GetAttribute("UiScale")) or 1.0
	scaleObj.Scale = math.clamp(initScale, 0.75, 1.25)
	scaleObj.Parent = sg
	hudUiScale = scaleObj
	table.insert(
		trackedConns,
		lp:GetAttributeChangedSignal("UiScale"):Connect(function()
			if hudUiScale and hudUiScale.Parent then
				local s = tonumber(lp:GetAttribute("UiScale")) or 1.0
				hudUiScale.Scale = math.clamp(s, 0.75, 1.25)
			end
		end)
	)

	local pf = Instance.new("Frame")
	pf.Name = "HelmPanel"
	pf.AnchorPoint = Vector2.new(1, 1)
	pf.Position = UDim2.new(1, -18, 1, -18)
	pf.Size = UDim2.fromOffset(310, 146)
	pf.BackgroundTransparency = 0.12
	pf.BorderSizePixel = 0
	pf.Visible = false
	pf.Parent = sg
	styleCorner(pf, 10)
	styleBorder(pf, Color3.fromRGB(204, 172, 82), 1.5)
	TarosStyleSheet.tag(pf, "TarosPanel")

	local nLbl = Instance.new("TextLabel")
	nLbl.Size = UDim2.new(1, -16, 0, 20)
	nLbl.Position = UDim2.fromOffset(8, 6)
	nLbl.BackgroundTransparency = 1
	nLbl.TextSize = 13
	nLbl.TextXAlignment = Enum.TextXAlignment.Left
	nLbl.TextTruncate = Enum.TextTruncate.AtEnd
	nLbl.TextStrokeTransparency = 1
	nLbl.Text = "Vessel"
	nLbl.Parent = pf
	TarosStyleSheet.tag(nLbl, "TarosTitle")

	local mLbl = Instance.new("TextLabel")
	mLbl.Size = UDim2.new(1, -16, 0, 16)
	mLbl.Position = UDim2.fromOffset(8, 26)
	mLbl.BackgroundTransparency = 1
	mLbl.TextSize = 10
	mLbl.TextXAlignment = Enum.TextXAlignment.Left
	mLbl.TextStrokeTransparency = 1
	mLbl.Text = "HELM ACTIVE"
	mLbl.Parent = pf
	TarosStyleSheet.tag(mLbl, "TarosCaption")

	local hpBg = Instance.new("Frame")
	hpBg.Size = UDim2.new(1, -16, 0, 16)
	hpBg.Position = UDim2.fromOffset(8, 45)
	hpBg.BorderSizePixel = 0
	hpBg.Parent = pf
	styleCorner(hpBg, 5)
	styleBorder(hpBg, Color3.fromRGB(112, 124, 138), 1)
	TarosStyleSheet.tag(hpBg, "TarosPanelAlt")

	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(1, 1)
	fill.BorderSizePixel = 0
	fill.Parent = hpBg
	styleCorner(fill, 5)
	TarosStyleSheet.setClass(fill, "BarHealth", HP_BAR_CLASSES)

	local hTxt = Instance.new("TextLabel")
	hTxt.Size = UDim2.fromScale(1, 1)
	hTxt.BackgroundTransparency = 1
	hTxt.TextSize = 10
	hTxt.TextStrokeTransparency = 1
	hTxt.Text = "HULL 500/500"
	hTxt.Parent = hpBg
	TarosStyleSheet.tag(hTxt, "TarosBody")

	local wLbl = Instance.new("TextLabel")
	wLbl.Size = UDim2.new(1, -16, 0, 16)
	wLbl.Position = UDim2.fromOffset(8, 65)
	wLbl.BackgroundTransparency = 1
	wLbl.TextSize = 10
	wLbl.TextXAlignment = Enum.TextXAlignment.Left
	wLbl.TextTruncate = Enum.TextTruncate.AtEnd
	wLbl.TextStrokeTransparency = 1
	wLbl.Text = "Danger 0 · Calm Seas"
	wLbl.Parent = pf
	TarosStyleSheet.tag(wLbl, "TarosCaption")

	local cBadge = Instance.new("TextLabel")
	cBadge.Name = "CruiseBadge"
	cBadge.AnchorPoint = Vector2.new(1, 0)
	cBadge.Position = UDim2.new(1, -8, 0, 6)
	cBadge.Size = UDim2.fromOffset(92, 18)
	cBadge.BorderSizePixel = 0
	cBadge.TextSize = 9
	cBadge.TextStrokeTransparency = 1
	cBadge.Text = "CRUISE: FULL"
	cBadge.Visible = false
	cBadge.Parent = pf
	styleCorner(cBadge, 4)
	styleBorder(cBadge, Color3.fromRGB(214, 178, 72), 1.2)
	TarosStyleSheet.tag(cBadge, "TarosCard")
	TarosStyleSheet.tag(cBadge, "TarosTitle")

	local fBtn = makeBtn(pf, "FireBtn", "[F] SALVO", UDim2.fromOffset(8, 94), UDim2.fromOffset(70, 44), Color3.fromRGB(132, 48, 42), Color3.fromRGB(216, 208, 198), "TarosButtonDanger")
	local aBtn = makeBtn(pf, "AmmoBtn", "[E] IRON", UDim2.fromOffset(82, 94), UDim2.fromOffset(66, 44), nil, Color3.fromRGB(206, 212, 216), "TarosButton")
	local rBtn = makeBtn(pf, "RepairBtn", "[G] 0 V| FIX", UDim2.fromOffset(152, 94), UDim2.fromOffset(78, 44), Color3.fromRGB(42, 88, 62), Color3.fromRGB(206, 216, 208), "TarosButtonPrimary")
	local sBtn = makeBtn(pf, "SlipBtn", "[Z] SLIP", UDim2.fromOffset(234, 94), UDim2.fromOffset(68, 44), Color3.fromRGB(78, 54, 112), Color3.fromRGB(212, 198, 216), "TarosButton")
	sBtn.Visible = true

	screenGui = sg
	panelFrame = pf
	shipNameLbl = nLbl
	shipMetaLbl = mLbl
	hpBgFrame = hpBg
	hpFill = fill
	hpTextLbl = hTxt
	ammoBtn = aBtn
	fireBtn = fBtn
	repairBtn = rBtn
	slipBtn = sBtn
	weatherLbl = wLbl
	cruiseBadge = cBadge

	local function applyHelmTheme()
		local rawTheme = lp:GetAttribute("UiTheme")
		local themeKey = if rawTheme == "HighContrastPvP" then "HighContrastPvP" else TarosStyleSheet.getTheme()
		TarosStyleSheet.applyTheme(themeKey)
	end
	applyHelmTheme()
	table.insert(trackedConns, lp:GetAttributeChangedSignal("UiTheme"):Connect(applyHelmTheme))

	applyHelmLayout()
	local cam = Workspace.CurrentCamera
	if cam then table.insert(trackedConns, cam:GetPropertyChangedSignal("ViewportSize"):Connect(applyHelmLayout)) end
	pcall(function() table.insert(trackedConns, UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(applyHelmLayout)) end)
end

function NavalTurretHUD.updateWeather(payload: any)
	if typeof(payload) ~= "table" then return end
	local cell = SeaWeatherConfig.getCell(payload.cellId)
	currentWeatherName = if typeof(payload.displayName) == "string" then payload.displayName else cell.displayName
	if typeof(payload.dangerLevel) == "number" then currentDangerLevel = payload.dangerLevel end
	if weatherLbl then
		local shieldTag = if payload.inSafeHarbor then " [SAFE HARBOR]" else ""
		weatherLbl.Text = string.format("Danger %d · %s%s", currentDangerLevel, currentWeatherName, shieldTag)
	end
end

function NavalTurretHUD.init()
	if initialized then return end
	initialized = true
	Players.LocalPlayer:SetAttribute("NavalHelmSeated", false)
	buildGui()
	ensureNavalInputContext()
	ensureArcPreview()

	for _, inst in ipairs(CollectionService:GetTagged("TarosKineticShipPart")) do
		registerKinetic(inst)
	end
	table.insert(trackedConns, CollectionService:GetInstanceAddedSignal("TarosKineticShipPart"):Connect(registerKinetic))
	table.insert(
		trackedConns,
		CollectionService:GetInstanceRemovedSignal("TarosKineticShipPart"):Connect(function(inst: Instance)
			if inst:IsA("BasePart") then kineticParts[inst] = nil end
		end)
	)

	-- Client PreRender kinetic Motor6D driver (adaptive ThermalFpsGovernor cull radius) + helm UI updater
	local tAccum = 0
	table.insert(
		trackedConns,
		RunService.PreRender:Connect(function(dt: number)
			tAccum += dt
			local cam = Workspace.CurrentCamera
			local camPos = if cam then cam.CFrame.Position else Vector3.zero
			local cullDist = ThermalFpsGovernor.getShipAnimCullDistance() or KINETIC_CULL_DIST

			for part, motor in pairs(kineticParts) do
				if not part.Parent then
					kineticParts[part] = nil
					continue
				end
				if (part.Position - camPos).Magnitude > cullDist then continue end
				local m = motor
				if not m then
					local model = part:FindFirstAncestorOfClass("Model")
					if model and model.PrimaryPart then
						local found = model.PrimaryPart:FindFirstChild("KineticMotor_" .. part.Name)
						if found and found:IsA("Motor6D") then
							m = found
							kineticParts[part] = found
						end
					end
				end
				if m then
					local kind = (part:GetAttribute("KineticKind") :: string?) or ""
					local rpm = (part:GetAttribute("KineticRpm") :: number?) or 18
					local amp = (part:GetAttribute("KineticAmp") :: number?) or 0
					local omega = (rpm * math.pi * 2) / 60
					if amp > 0 and (kind == "LanternThurible" or kind == "ScullingFin" or kind == "PulleySpar" or kind == "PincerMandible" or kind == "ShadowVeilFin") then
						local angle = math.sin(tAccum * omega) * amp
						m.Transform = CFrame.Angles(0, angle, 0)
					elseif amp > 0 and (kind == "BoilerPiston" or kind == "LevitatingObelisk" or kind == "FloatingSailShard" or kind == "StarSpire" or kind == "StarLancePrism") then
						local bob = math.sin(tAccum * omega) * amp
						m.Transform = CFrame.new(0, bob, 0) * CFrame.Angles(0, tAccum * omega * 0.35, 0)
					else
						local spin = tAccum * omega
						m.Transform = CFrame.Angles(0, spin, 0)
					end
				end
			end

			-- Check player seated boat state
			local lp = Players.LocalPlayer
			local char = lp.Character
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			local seat = hum and hum.SeatPart
			local boat = if seat then seat:FindFirstAncestorOfClass("Model") else nil
			if boat and boat:GetAttribute("BoatTierId") == nil then boat = nil end
			isGunner = seat ~= nil and seat:GetAttribute("IsGunnerSeat") == true

			if boat ~= seatedBoat then
				seatedBoat = boat
				lp:SetAttribute("NavalHelmSeated", boat ~= nil)
				bindContextualInputs(boat ~= nil)
			end

			if panelFrame then panelFrame.Visible = seatedBoat ~= nil end
			if seatedBoat and seatedBoat.PrimaryPart then
				local vessel = NavalVesselRegistry.get((seatedBoat:GetAttribute("BoatTierId") :: string?) or "Ship_Dinghy")
				local hp = (seatedBoat:GetAttribute("HullHp") :: number?) or vessel.maxHullHp
				local maxHp = (seatedBoat:GetAttribute("MaxHullHp") :: number?) or vessel.maxHullHp
				local ratio = math.clamp(hp / math.max(1, maxHp), 0, 1)
				currentAmmo = (seatedBoat:GetAttribute("AmmoType") :: string?) or "Iron"

				if shipNameLbl then shipNameLbl.Text = vessel.name end
				if shipMetaLbl then
					local role = if isGunner then "GUNNER (+25% HASTE)" else "HELM PILOT"
					local armTag = if vessel.isArmed then string.format("%d TURRETS", #vessel.turrets) else "UNARMED"
					shipMetaLbl.Text = string.format("%s · %s · %d s/s", role, armTag, vessel.speed)
				end
				if hpFill then
					hpFill.Size = UDim2.new(ratio, 0, 1, 0)
					local barCls = if ratio > 0.5 then "BarHealth" elseif ratio > 0.25 then "TarosBarWarn" else "TarosBarDanger"
					TarosStyleSheet.setClass(hpFill, barCls, HP_BAR_CLASSES)
				end
				if hpTextLbl then hpTextLbl.Text = string.format("HULL %d / %d (%.0f%% Armor)", math.max(0, math.floor(hp)), math.floor(maxHp), vessel.armorPct * 100) end
				if ammoBtn then
					ammoBtn.Text = if isCompactViewport() then string.upper(currentAmmo) else ("[E] " .. string.upper(currentAmmo))
					ammoBtn.Visible = true
					ammoBtn.BackgroundTransparency = if vessel.isArmed then 0 else 0.45
				end
				if fireBtn then
					fireBtn.Visible = true
					fireBtn.BackgroundTransparency = if vessel.isArmed then 0 else 0.45
				end
				if slipBtn then
					slipBtn.Visible = true
					slipBtn.BackgroundTransparency = if vessel.hasPhaseSlip then 0 else 0.45
				end
				if cruiseBadge then
					local cruiseVal = tonumber(seatedBoat:GetAttribute("CruiseThrottle")) or 0
					if cruiseVal > 0.05 then
						cruiseBadge.Visible = true
						cruiseBadge.Text = if cruiseVal >= 0.75 then "CRUISE: FULL" else "CRUISE: HALF"
					else
						cruiseBadge.Visible = false
					end
				end

				-- Update parabolic Beam aiming arc for armed vessels
				if arcBeam and arcAtt0 and arcAtt1 and vessel.isArmed and cam then
					local startPos = seatedBoat.PrimaryPart.Position + Vector3.new(0, 4.5, 0)
					local aimDir = cam.CFrame.LookVector
					local endPos = startPos + aimDir * 140 - Vector3.new(0, 8, 0)
					arcAtt0.WorldPosition = startPos
					arcAtt1.WorldPosition = endPos
					arcBeam.Enabled = true
					local nowClk = os.clock()
					if (nowClk - lastTurretAimSentAt) >= TURRET_AIM_SEND_INTERVAL then
						lastTurretAimSentAt = nowClk
						sendTurretAimPacket(seatedBoat, aimDir, 0)
					end
				elseif arcBeam then
					arcBeam.Enabled = false
				end
			elseif arcBeam then
				arcBeam.Enabled = false
			end
		end)
	)
end

function NavalTurretHUD.destroy()
	for _, conn in ipairs(trackedConns) do
		pcall(function() conn:Disconnect() end)
	end
	table.clear(trackedConns)
	clearFallbackClicks()
	if casBound then
		casBound = false
		pcall(function()
			ContextActionService:UnbindAction("NavalSalvoFallback")
			ContextActionService:UnbindAction("NavalAmmoFallback")
			ContextActionService:UnbindAction("NavalRepairFallback")
		end)
	end
	local curCtx = inputCtxInst
	if curCtx then
		inputCtxInst = nil
		pcall(function() curCtx:Destroy() end)
	end
	local sg = screenGui
	if sg then
		screenGui = nil
		pcall(function() sg:Destroy() end)
	end
	initialized = false
	seatedBoat = nil
end

return NavalTurretHUD
