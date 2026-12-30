--!strict
-- Gamepad Smart Assists & 1-Click Lock-On (Active strictly on PreferredInput == Gamepad & Assist == "Assisted")
--   * 1-Click R3 Smart Boss/Enemy Lock-On (<= 160 studs, right-stick swap, auto-release on death/range)
--   * Smart Melee & Lunge Facing (<= 28 studs, 55-deg forward camera cone)
--   * Auto-Highlighted 100 V| Grapple marker ([RT / R2 • GRAPPLE]) with seawater rescue priority
--   * Gentle Ranged Aim Magnetism (-25% stick slowdown <= 150 studs, 4-deg locked-target magnetism)
-- Enforces zero glow (TextStrokeTransparency = 1), ApplyStrokeMode.Border, matte RGB <= 217, and zero undefined player.Character leaks.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GamepadComfortConfig = require(Shared:WaitForChild("GamepadComfortConfig"))
local TarosInputRegistry = require(Shared:WaitForChild("TarosInputRegistry"))

local TarosStyleSheet: any = nil
do
	local mod = script.Parent and script.Parent:FindFirstChild("TarosStyleSheet")
	if mod then
		local ok, loaded = pcall(require, mod)
		if ok then TarosStyleSheet = loaded end
	end
end

local localPlayer = Players.LocalPlayer

local GamepadSmartAssist = {}

local TELEPORT_BREAK_STUDS = 45.0

local assistMode: GamepadComfortConfig.ControllerAssistMode = GamepadComfortConfig.DEFAULT_ASSIST_MODE
local lockedModel: Model? = nil
local lockedPart: BasePart? = nil
local lockedLastPos: Vector3? = nil
local lastLockSwapAt = 0
local reticleGui: BillboardGui? = nil
local grappleMarkerPart: BasePart? = nil
local grappleMarkerGui: BillboardGui? = nil
local activeGrappleTargetPos: Vector3? = nil
local activeGrappleTargetUserId: number? = nil
local activeGrappleRef: any = nil
local initialized = false
local renderConn: RBXScriptConnection? = nil

local function styleAttach(gui: Instance)
	if TarosStyleSheet and type(TarosStyleSheet.attach) == "function" then pcall(TarosStyleSheet.attach, gui) end
end

local function styleTag(inst: Instance, cls: string)
	if TarosStyleSheet and type(TarosStyleSheet.tag) == "function" then pcall(TarosStyleSheet.tag, inst, cls) end
end

local function makeMatteBorder(parent: GuiObject, color: Color3, thickness: number)
	local s = Instance.new("UIStroke")
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Color = color
	s.Thickness = thickness
	s.Parent = parent
end

local function makeCorner(parent: GuiObject, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

local function ensureLockReticle(): BillboardGui?
	local existing = reticleGui
	if existing and existing.Parent then return existing end
	local pg = localPlayer and localPlayer:FindFirstChildOfClass("PlayerGui")
	if not pg then return nil end
	local bb = Instance.new("BillboardGui")
	bb.Name = "GamepadLockOnReticle"
	bb.Size = UDim2.fromOffset(72, 28)
	bb.AlwaysOnTop = true
	bb.MaxDistance = GamepadComfortConfig.LOCK_ON_RANGE + 20
	bb.Enabled = false
	bb.Parent = pg
	styleAttach(bb)

	local plate = Instance.new("Frame")
	plate.Size = UDim2.fromScale(1, 1)
	plate.BackgroundTransparency = 0.25
	plate.BorderSizePixel = 0
	plate.Parent = bb
	if TarosStyleSheet then
		styleTag(plate, "TarosPanel")
	else
		plate.BackgroundColor3 = Color3.fromRGB(16, 18, 28)
	end
	makeCorner(plate, 6)
	makeMatteBorder(plate, Color3.fromRGB(214, 178, 72), 1.6)

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundTransparency = 1
	lbl.TextSize = 10
	lbl.TextStrokeTransparency = 1
	lbl.Text = "LOCKED"
	lbl.Parent = plate
	if TarosStyleSheet then
		styleTag(lbl, "TarosTitle")
	else
		lbl.Font = Enum.Font.GothamBlack
		lbl.TextColor3 = Color3.fromRGB(214, 186, 98)
	end

	reticleGui = bb
	return bb
end

local function ensureGrappleMarker(): (BasePart, BillboardGui)
	local existingPart = grappleMarkerPart
	local existingGui = grappleMarkerGui
	if existingPart and existingPart.Parent and existingGui then return existingPart, existingGui end
	local p = Instance.new("Part")
	p.Name = "GrappleSmartMarkerAnchor"
	p.Size = Vector3.new(0.4, 0.4, 0.4)
	p.Transparency = 1
	p.Anchored = true
	p.CanCollide = false
	p.CastShadow = false
	p.Parent = Workspace

	local bb = Instance.new("BillboardGui")
	bb.Name = "GrappleSmartMarker"
	bb.Size = UDim2.fromOffset(128, 26)
	bb.AlwaysOnTop = true
	bb.MaxDistance = GamepadComfortConfig.GRAPPLE_SCAN_RANGE + 20
	bb.Enabled = false
	bb.Adornee = p
	bb.Parent = p
	styleAttach(bb)

	local plate = Instance.new("Frame")
	plate.Size = UDim2.fromScale(1, 1)
	plate.BackgroundTransparency = 0.18
	plate.BorderSizePixel = 0
	plate.Parent = bb
	if TarosStyleSheet then
		styleTag(plate, "TarosPanel")
	else
		plate.BackgroundColor3 = Color3.fromRGB(16, 18, 28)
	end
	makeCorner(plate, 6)
	makeMatteBorder(plate, Color3.fromRGB(214, 178, 72), 1.4)

	local lbl = Instance.new("TextLabel")
	lbl.Name = "MarkerText"
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundTransparency = 1
	lbl.TextSize = 10
	lbl.TextStrokeTransparency = 1
	lbl.Text = "[RT / R2 • GRAPPLE]"
	lbl.Parent = plate
	if TarosStyleSheet then
		styleTag(lbl, "TarosTitle")
	else
		lbl.Font = Enum.Font.GothamBlack
		lbl.TextColor3 = Color3.fromRGB(214, 192, 108)
	end

	grappleMarkerPart = p
	grappleMarkerGui = bb
	return p, bb
end

function GamepadSmartAssist.setAssistMode(mode: any)
	assistMode = GamepadComfortConfig.sanitizeAssistMode(mode)
	if assistMode ~= "Assisted" then
		activeGrappleTargetPos = nil
		activeGrappleTargetUserId = nil
		if grappleMarkerGui then grappleMarkerGui.Enabled = false end
	end
end

function GamepadSmartAssist.getAssistMode(): GamepadComfortConfig.ControllerAssistMode return assistMode end

function GamepadSmartAssist.isAssistActive(): boolean return assistMode == "Assisted" and TarosInputRegistry.isGamepadPreferred() end

function GamepadSmartAssist.setGrappleController(grappleRef: any) activeGrappleRef = grappleRef end

local function isAliveHostileModel(model: Model): (boolean, BasePart?)
	local myChar = localPlayer and localPlayer.Character
	if model == myChar then return false, nil end
	local hum = model:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then return false, nil end
	local hrp = (model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart) :: BasePart?
	if not hrp or not hrp:IsA("BasePart") then return false, nil end
	local plr = Players:GetPlayerFromCharacter(model)
	if plr and plr == localPlayer then return false, nil end
	return true, hrp
end

local function collectHostileCandidates(maxRange: number): { { model: Model, part: BasePart, dist: number, angleDeg: number } }
	local out: { { model: Model, part: BasePart, dist: number, angleDeg: number } } = {}
	local myChar = localPlayer and localPlayer.Character
	local myHrp = myChar and myChar:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not myHrp then return out end
	local cam = Workspace.CurrentCamera
	local camLook = if cam then cam.CFrame.LookVector else myHrp.CFrame.LookVector
	local flatLook = Vector3.new(camLook.X, 0, camLook.Z)
	if flatLook.Magnitude < 1e-4 then
		flatLook = Vector3.new(0, 0, -1)
	else
		flatLook = flatLook.Unit
	end

	local function considerModel(m: Instance)
		if not m:IsA("Model") then return end
		local ok, part = isAliveHostileModel(m)
		if not ok or not part then return end
		local offset = part.Position - myHrp.Position
		local dist = offset.Magnitude
		if dist > maxRange or dist < 0.1 then return end
		local flatOff = Vector3.new(offset.X, 0, offset.Z)
		local angleDeg = 0
		if flatOff.Magnitude > 1e-4 then angleDeg = math.deg(math.acos(math.clamp(flatLook:Dot(flatOff.Unit), -1, 1))) end
		table.insert(out, { model = m, part = part, dist = dist, angleDeg = angleDeg })
	end

	local enemiesFolder = Workspace:FindFirstChild("TarosEnemies")
	if enemiesFolder then
		for _, child in ipairs(enemiesFolder:GetChildren()) do
			considerModel(child)
		end
	end
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= localPlayer and p.Character then considerModel(p.Character) end
	end

	table.sort(out, function(a: { model: Model, part: BasePart, dist: number, angleDeg: number }, b: { model: Model, part: BasePart, dist: number, angleDeg: number }): boolean
		if math.abs(a.angleDeg - b.angleDeg) > 12 then return a.angleDeg < b.angleDeg end
		return a.dist < b.dist
	end)
	return out
end

function GamepadSmartAssist.clearLockOn()
	lockedModel = nil
	lockedPart = nil
	lockedLastPos = nil
	if reticleGui then
		reticleGui.Enabled = false
		reticleGui.Adornee = nil
	end
end

function GamepadSmartAssist.getLockedTarget(): (Model?, BasePart?)
	local lModel = lockedModel
	local lPart = lockedPart
	if not lModel or not lModel.Parent or not lPart or not lPart.Parent then
		GamepadSmartAssist.clearLockOn()
		return nil, nil
	end
	if lModel:GetAttribute("IsDecoy") == true or lModel:GetAttribute("MistDecoy") == true then
		GamepadSmartAssist.clearLockOn()
		return nil, nil
	end
	local alive = isAliveHostileModel(lModel)
	local myChar = localPlayer and localPlayer.Character
	local myHrp = myChar and myChar:FindFirstChild("HumanoidRootPart") :: BasePart?
	local curPos = lPart.Position
	if lockedLastPos and (curPos - lockedLastPos).Magnitude > TELEPORT_BREAK_STUDS then
		GamepadSmartAssist.clearLockOn()
		return nil, nil
	end
	if not alive or not myHrp or (curPos - myHrp.Position).Magnitude > GamepadComfortConfig.LOCK_ON_RANGE then
		GamepadSmartAssist.clearLockOn()
		return nil, nil
	end
	lockedLastPos = curPos
	return lModel, lPart
end

function GamepadSmartAssist.toggleLockOn(): boolean
	local curM = GamepadSmartAssist.getLockedTarget()
	if curM then
		GamepadSmartAssist.clearLockOn()
		return false
	end
	local cands = collectHostileCandidates(GamepadComfortConfig.LOCK_ON_RANGE)
	if #cands == 0 then return false end
	lockedModel = cands[1].model
	lockedPart = cands[1].part
	lockedLastPos = cands[1].part.Position
	local bb = ensureLockReticle()
	if bb then
		bb.Adornee = lockedPart
		bb.Enabled = true
	end
	return true
end

function GamepadSmartAssist.swapLockTarget(dirSign: number): boolean
	if not lockedModel then return false end
	local now = os.clock()
	if (now - lastLockSwapAt) < GamepadComfortConfig.LOCK_SWAP_COOLDOWN_SEC then return false end
	local myChar = localPlayer and localPlayer.Character
	local myHrp = myChar and myChar:FindFirstChild("HumanoidRootPart") :: BasePart?
	local cam = Workspace.CurrentCamera
	if not myHrp or not cam then return false end
	local cands = collectHostileCandidates(GamepadComfortConfig.LOCK_ON_RANGE)
	if #cands <= 1 then return false end
	local right = cam.CFrame.RightVector
	local bestCand: { model: Model, part: BasePart, dist: number, angleDeg: number }? = nil
	local bestScore = math.huge
	local curPos = if lockedPart then lockedPart.Position else myHrp.Position
	for _, c in ipairs(cands) do
		if c.model ~= lockedModel then
			local delta = c.part.Position - curPos
			local side = delta:Dot(right)
			if (dirSign > 0 and side > 0.25) or (dirSign < 0 and side < -0.25) then
				local score = math.abs(side) + c.dist * 0.15
				if score < bestScore then
					bestScore = score
					bestCand = c
				end
			end
		end
	end
	if bestCand then
		lastLockSwapAt = now
		lockedModel = bestCand.model
		lockedPart = bestCand.part
		lockedLastPos = bestCand.part.Position
		local bb = ensureLockReticle()
		if bb then
			bb.Adornee = lockedPart
			bb.Enabled = true
		end
		return true
	end
	return false
end

-- Smart Melee Facing (<= 28 studs, 55-deg forward camera cone)
function GamepadSmartAssist.orientMeleeIfAssisted(char: Model?): boolean
	if not GamepadSmartAssist.isAssistActive() then return false end
	local c = char or (localPlayer and localPlayer.Character)
	local hrp = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp then return false end
	local _, lPart = GamepadSmartAssist.getLockedTarget()
	if lPart and (lPart.Position - hrp.Position).Magnitude <= GamepadComfortConfig.MELEE_ASSIST_RANGE then
		local tgt = Vector3.new(lPart.Position.X, hrp.Position.Y, lPart.Position.Z)
		if (tgt - hrp.Position).Magnitude > 0.2 then
			hrp.CFrame = CFrame.lookAt(hrp.Position, tgt)
			return true
		end
	end
	local cands = collectHostileCandidates(GamepadComfortConfig.MELEE_ASSIST_RANGE)
	for _, cand in ipairs(cands) do
		if cand.angleDeg <= GamepadComfortConfig.MELEE_ASSIST_CONE_DEG then
			local tgt = Vector3.new(cand.part.Position.X, hrp.Position.Y, cand.part.Position.Z)
			if (tgt - hrp.Position).Magnitude > 0.2 then
				hrp.CFrame = CFrame.lookAt(hrp.Position, tgt)
				return true
			end
		end
	end
	return false
end

-- Gentle Ranged Aim Magnetism (4 deg toward locked target or reticle-aligned hostile)
function GamepadSmartAssist.getAssistedAimPos(maxRange: number): Vector3
	local cam = Workspace.CurrentCamera
	local myChar = localPlayer and localPlayer.Character
	local myHrp = myChar and myChar:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not cam then
		if myHrp then return myHrp.Position + myHrp.CFrame.LookVector * maxRange end
		return Vector3.new(0, 0, -maxRange)
	end
	local origin = cam.CFrame.Position
	local look = cam.CFrame.LookVector
	if look.Magnitude < 1e-4 then
		look = Vector3.new(0, 0, -1)
	else
		look = look.Unit
	end
	if GamepadSmartAssist.isAssistActive() then
		local _, lPart = GamepadSmartAssist.getLockedTarget()
		if lPart then
			local toTarget = lPart.Position - origin
			if toTarget.Magnitude > 0.5 and toTarget.Magnitude <= maxRange then
				local dir = toTarget.Unit
				local deg = math.deg(math.acos(math.clamp(look:Dot(dir), -1, 1)))
				if deg <= GamepadComfortConfig.LOCK_MAGNETISM_DEG + 12 then return lPart.Position end
			end
		end
		local cands = collectHostileCandidates(math.min(maxRange, GamepadComfortConfig.AIM_SLOWDOWN_RANGE))
		for _, cand in ipairs(cands) do
			local toTarget = cand.part.Position - origin
			if toTarget.Magnitude > 0.5 then
				local deg = math.deg(math.acos(math.clamp(look:Dot(toTarget.Unit), -1, 1)))
				if deg <= GamepadComfortConfig.LOCK_MAGNETISM_DEG then return cand.part.Position end
			end
		end
	end
	return origin + look * maxRange
end

function GamepadSmartAssist.isReticleOverHostile(): boolean
	if not GamepadSmartAssist.isAssistActive() then return false end
	local cam = Workspace.CurrentCamera
	if not cam then return false end
	local origin = cam.CFrame.Position
	local look = cam.CFrame.LookVector
	if look.Magnitude < 1e-4 then return false end
	look = look.Unit
	local cands = collectHostileCandidates(GamepadComfortConfig.AIM_SLOWDOWN_RANGE)
	for _, cand in ipairs(cands) do
		local toTarget = cand.part.Position - origin
		if toTarget.Magnitude > 0.5 then
			local deg = math.deg(math.acos(math.clamp(look:Dot(toTarget.Unit), -1, 1)))
			if deg <= 6.5 then return true end
		end
	end
	return false
end

function GamepadSmartAssist.getStickSensitivityMult(): number
	if GamepadSmartAssist.isReticleOverHostile() then return GamepadComfortConfig.AIM_SLOWDOWN_MULT end
	return 1.0
end

function GamepadSmartAssist.getHighlightedGrappleTarget(): (Vector3?, number?) return activeGrappleTargetPos, activeGrappleTargetUserId end

function GamepadSmartAssist.updateGrappleMarker(): (Vector3?, number?)
	local myChar = localPlayer and localPlayer.Character
	local myHrp = myChar and myChar:FindFirstChild("HumanoidRootPart") :: BasePart?
	local isEqFn: (() -> boolean)? = if activeGrappleRef ~= nil and typeof(activeGrappleRef.isEquipped) == "function" then activeGrappleRef.isEquipped else nil
	local active = GamepadSmartAssist.isAssistActive() and myHrp ~= nil and isEqFn ~= nil and isEqFn() == true
	if not active or not myHrp then
		activeGrappleTargetPos = nil
		activeGrappleTargetUserId = nil
		if grappleMarkerGui then grappleMarkerGui.Enabled = false end
		return nil, nil
	end

	local activeHerb = localPlayer:GetAttribute("ActiveHerbId")
	local hasHerb = typeof(activeHerb) == "string" and activeHerb ~= ""
	local fallingToWater = hasHerb and myHrp.Position.Y <= GamepadComfortConfig.SEAWATER_RESCUE_Y_THRESHOLD and myHrp.AssemblyLinearVelocity.Y < -4

	local tgtPos: Vector3? = nil
	local tgtUid: number? = nil
	local findFn: ((number, boolean) -> (Vector3?, number?))? = if activeGrappleRef ~= nil and typeof(activeGrappleRef.findSmartTarget) == "function" then activeGrappleRef.findSmartTarget else nil
	if findFn then
		tgtPos, tgtUid = findFn(GamepadComfortConfig.GRAPPLE_MAGNET_RADIUS, fallingToWater)
	end
	activeGrappleTargetPos = tgtPos
	activeGrappleTargetUserId = tgtUid

	if tgtPos then
		local anchor, bb = ensureGrappleMarker()
		anchor.Position = tgtPos + Vector3.new(0, 1.5, 0)
		bb.Enabled = true
	elseif grappleMarkerGui then
		grappleMarkerGui.Enabled = false
	end
	return tgtPos, tgtUid
end

function GamepadSmartAssist.updateCameraFrame(_dt: number)
	local _, lPart = GamepadSmartAssist.getLockedTarget()
	local myChar = localPlayer and localPlayer.Character
	local myHrp = myChar and myChar:FindFirstChild("HumanoidRootPart") :: BasePart?
	local cam = Workspace.CurrentCamera
	if lPart and myHrp and cam and TarosInputRegistry.isGamepadPreferred() then
		local eye = cam.CFrame.Position
		local tgt = lPart.Position + Vector3.new(0, 1.2, 0)
		if (tgt - eye).Magnitude > 1.0 then
			local desired = CFrame.lookAt(eye, tgt)
			cam.CFrame = cam.CFrame:Lerp(desired, 0.22)
		end
	elseif reticleGui and reticleGui.Enabled and not lPart then
		reticleGui.Enabled = false
	end
	GamepadSmartAssist.updateGrappleMarker()
end

function GamepadSmartAssist.init()
	if initialized then return end
	initialized = true
	local sig = RunService.PreRender or RunService.RenderStepped
	if sig then renderConn = sig:Connect(GamepadSmartAssist.updateCameraFrame) end
end

function GamepadSmartAssist.destroy()
	local rc = renderConn
	if rc then
		pcall(function() rc:Disconnect() end)
		renderConn = nil
	end
	GamepadSmartAssist.clearLockOn()
	initialized = false
end

return GamepadSmartAssist
