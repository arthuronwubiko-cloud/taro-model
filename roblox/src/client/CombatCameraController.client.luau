--!strict
-- Combat Camera Controller (PreRender ONLY — ZERO PostSimulation visual bindings!)
--   * Exponential damping: alpha = 1 - math.exp(-k * dt)
--       k = 10.0 combat / 5.5 explore, pitch clamped strictly to 5..80 deg
--   * 5-ray / spherecast whisker deoccluder:
--       instant pull-in on solid walls, k = 7.0 ease-out recovery, ignoring CanQuery=false decor/limbs
--   * +1.65-stud right-shoulder counter-framing offset
--   * Automatic 14.0 -> 26.6..29.0-stud 68% Boss/Beast frustum boom
--       FOV: 72 deg explore -> 78 deg combat/sprint -> 82 deg naval
--   * Soft / crosshair lock auto-break on > 45-stud teleport or decoy swap
--   * Squirrel Eiserloh 3D rotational-only Perlin trauma^2 shake:
--       1.5/s unscaled wall-clock decay (os.clock()), 0.20x multiplier under ReducedMotion
--   * Server-Authority Clock-Margin Watchdog:
--       monitors Workspace:GetAttribute("ServerSimClock") and cycles pcall-guarded
--       RunService:SetPredictionMode(hrp, Off -> On) across 2 frames on negative clock margin

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

export type CameraState = {
	trauma: number,
	combatActive: boolean,
	sprintActive: boolean,
	navalActive: boolean,
	reducedMotion: boolean,
	currentBoom: number,
	targetBoom: number,
	currentFov: number,
	targetFov: number,
	pitchDeg: number,
	yawDeg: number,
	clockWatchdogResets: number,
	lockBrokenReason: string?,
	zLockActive: boolean,
}

local CombatCameraController = {}

-- Locked Q19/Q20 tuning constants
local K_COMBAT = 10.0
local K_EXPLORE = 5.5
local K_BOOM_RECOVER = 7.0
local K_FOV = 6.5
local MIN_PITCH_DEG = 5.0
local MAX_PITCH_DEG = 80.0
local SHOULDER_OFFSET_RIGHT = 1.65
local BASE_BOOM_STUDS = 14.0
local BOSS_BOOM_MIN_STUDS = 26.6
local BOSS_BOOM_MAX_STUDS = 29.0
local BOSS_FRUSTUM_FILL = 0.68
local FOV_EXPLORE = 72.0
local FOV_COMBAT = 78.0
local FOV_NAVAL = 82.0
local TELEPORT_BREAK_STUDS = 45.0
local TRAUMA_DECAY_PER_SEC = 1.5
local REDUCED_MOTION_SHAKE_MULT = 0.20
local MAX_SHAKE_PITCH_DEG = 3.2
local MAX_SHAKE_YAW_DEG = 3.2
local MAX_SHAKE_ROLL_DEG = 2.4
local WHISKER_SPHERE_RADIUS = 0.55
local WHISKER_OFFSET = 0.85
local WALL_CLEARANCE = 0.55
local MIN_BOOM_STUDS = 2.8

local localPlayer = Players.LocalPlayer
local renderConn: RBXScriptConnection? = nil
local inputConn: RBXScriptConnection? = nil

-- Dynamic state
local initialized = false
local trauma = 0.0
local lastWallClock = os.clock()
local combatActive = false
local sprintActive = false
local navalActive = false
local manualReducedMotion: boolean? = nil
local focusModel: Model? = nil
local focusLastPos: Vector3? = nil
local _focusPoint: Vector3? = nil
local lockBrokenReason: string? = nil
local zLockActive = false
local Z_LOCK_RANGE_STUDS = 90.0

local yawDeg = 0.0
local pitchDeg = 18.0
local currentBoom = BASE_BOOM_STUDS
local targetBoom = BASE_BOOM_STUDS
local smoothedCamPos: Vector3? = nil
local currentFov = FOV_EXPLORE
local targetFov = FOV_EXPLORE

-- Clock-margin watchdog state
local clockWatchdogResets = 0
local predictionResetPhase = 0 -- 0 idle, 1 set Off done, 2 wait 1 frame -> restore On
local predictionResetHrp: BasePart? = nil

local function isReducedMotionEnabled(): boolean
	if manualReducedMotion ~= nil then return manualReducedMotion end
	if localPlayer then
		local attr = localPlayer:GetAttribute("ReducedMotion")
		if typeof(attr) == "boolean" then return attr end
	end
	local ok, val = pcall(function()
		local gsAny: any = GuiService
		return gsAny.ReducedMotionEnabled == true
	end)
	if ok and val then return true end
	return false
end

local function isAuthorityModeServer(): boolean
	local ok, isSrv = pcall(function()
		local wsAny: any = Workspace
		local enumAuth = (Enum :: any).AuthorityMode
		if enumAuth and wsAny.AuthorityMode == enumAuth.Server then return true end
		return wsAny.AuthorityMode == "Server"
	end)
	return ok and isSrv
end

local function tickClockMarginWatchdog(hrp: BasePart?)
	-- Complete pending 2-frame Off -> On recovery cycle first
	if predictionResetPhase > 0 then
		predictionResetPhase += 1
		if predictionResetPhase >= 3 then
			local target = predictionResetHrp or hrp
			if target and target.Parent then
				pcall(function()
					local rsAny: any = RunService
					local enumPred = (Enum :: any).PredictionMode
					if type(rsAny.SetPredictionMode) == "function" and enumPred then (rsAny.SetPredictionMode :: (any, any, any) -> ())(rsAny, target, enumPred.On) end
				end)
			end
			predictionResetPhase = 0
			predictionResetHrp = nil
		end
		return
	end

	if not hrp or not hrp.Parent then return end
	if not isAuthorityModeServer() then return end

	local serverSimClock = Workspace:GetAttribute("ServerSimClock")
	if typeof(serverSimClock) ~= "number" then return end
	local okNow, clientNow = pcall(function() return Workspace:GetServerTimeNow() end)
	if not okNow or typeof(clientNow) ~= "number" then return end

	local margin = serverSimClock - clientNow
	if margin < -0.025 then
		local cycled = pcall(function()
			local rsAny: any = RunService
			local enumPred = (Enum :: any).PredictionMode
			if type(rsAny.SetPredictionMode) == "function" and enumPred then (rsAny.SetPredictionMode :: (any, any, any) -> ())(rsAny, hrp, enumPred.Off) end
		end)
		if cycled then
			predictionResetPhase = 1
			predictionResetHrp = hrp
			clockWatchdogResets += 1
		end
	end
end

-- Computes the frustum boom distance that frames `targetHeight` across ~68% of vertical viewport
function CombatCameraController.computeBoomDistance(targetHeight: number, fovDeg: number?): number
	local h = math.max(4.0, tonumber(targetHeight) or 6.0)
	local fov = math.clamp(tonumber(fovDeg) or FOV_COMBAT, 45.0, 100.0)
	local halfRad = math.rad(fov * 0.5)
	local denom = math.max(0.25, 2.0 * BOSS_FRUSTUM_FILL * math.tan(halfRad))
	local raw = h / denom
	if h >= 12.0 then return math.clamp(raw, BOSS_BOOM_MIN_STUDS, BOSS_BOOM_MAX_STUDS) end
	return math.clamp(raw, BASE_BOOM_STUDS, BOSS_BOOM_MAX_STUDS)
end

local function estimateModelHeight(model: Model?): number
	if not model or not model.Parent then return 6.0 end
	local ok, size = pcall(function() return model:GetExtentsSize() end)
	if ok and typeof(size) == "Vector3" then return math.max(4.0, size.Y) end
	return 6.0
end

local function isBossOrBeastModel(model: Model?): boolean
	if not model then return false end
	if model:GetAttribute("IsBoss") == true or model:GetAttribute("IsBeast") == true or model:GetAttribute("BossArchetype") ~= nil then return true end
	return estimateModelHeight(model) >= 12.0
end

local function buildDeocclusionExcludeList(myChar: Model?): { Instance }
	local exclude: { Instance } = {}
	if myChar then table.insert(exclude, myChar) end
	if focusModel and focusModel.Parent then table.insert(exclude, focusModel) end
	local cam = Workspace.CurrentCamera
	if cam then table.insert(exclude, cam) end
	local enemies = Workspace:FindFirstChild("TarosEnemies")
	if enemies then table.insert(exclude, enemies) end
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Character and p.Character ~= myChar then table.insert(exclude, p.Character) end
	end
	return exclude
end

-- Returns closest solid obstacle distance ignoring CanQuery=false decor and character limbs
local function castWhiskerDistance(origin: Vector3, dirUnit: Vector3, maxDist: number, params: RaycastParams): number
	local result: RaycastResult? = nil
	local okSphere, sHit = pcall(function()
		local wsAny: any = Workspace
		if type(wsAny.Spherecast) == "function" then return (wsAny.Spherecast :: (any, Vector3, number, Vector3, RaycastParams) -> RaycastResult?)(wsAny, origin, WHISKER_SPHERE_RADIUS, dirUnit * maxDist, params) end
		return nil
	end)
	if okSphere and sHit then
		result = sHit
	else
		local okRay, rHit = pcall(function() return Workspace:Raycast(origin, dirUnit * maxDist, params) end)
		if okRay and rHit then result = rHit end
	end
	if result and result.Instance then
		local inst = result.Instance
		if inst:IsA("BasePart") and inst.CanQuery ~= false and inst.CanCollide then return math.max(MIN_BOOM_STUDS, result.Distance - WALL_CLEARANCE) end
	end
	return maxDist
end

-- 5-ray / spherecast whisker deoccluder (center + 4 diagonal cross offsets)
local function solveDeoccludedDistance(origin: Vector3, camCF: CFrame, desiredDist: number, myChar: Model?): number
	local backDir = -camCF.LookVector
	if backDir.Magnitude < 0.001 then return desiredDist end
	local unitBack = backDir.Unit
	local right = camCF.RightVector
	local up = camCF.UpVector

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = buildDeocclusionExcludeList(myChar)
	params.IgnoreWater = true
	pcall(function() (params :: any).RespectCanCollide = true end)

	local best = castWhiskerDistance(origin, unitBack, desiredDist, params)
	local offsets = {
		right * WHISKER_OFFSET + up * (WHISKER_OFFSET * 0.65),
		-right * WHISKER_OFFSET + up * (WHISKER_OFFSET * 0.65),
		right * WHISKER_OFFSET - up * (WHISKER_OFFSET * 0.55),
		-right * WHISKER_OFFSET - up * (WHISKER_OFFSET * 0.55),
	}
	for i = 1, 4 do
		local d = castWhiskerDistance(origin + offsets[i], unitBack, desiredDist, params)
		if d < best then best = d end
	end
	return math.clamp(best, MIN_BOOM_STUDS, desiredDist)
end

-- Breaks soft/crosshair lock if target teleports > 45 studs in a single frame or becomes a decoy
local function validateFocusTarget(): boolean
	if not focusModel then return false end
	if not focusModel.Parent then
		focusModel = nil
		focusLastPos = nil
		lockBrokenReason = "destroyed"
		return false
	end
	if focusModel:GetAttribute("IsDecoy") == true or focusModel:GetAttribute("MistDecoy") == true then
		focusModel = nil
		focusLastPos = nil
		lockBrokenReason = "decoy"
		return false
	end
	local hum = focusModel:FindFirstChildOfClass("Humanoid")
	if hum and hum.Health <= 0 then
		focusModel = nil
		focusLastPos = nil
		lockBrokenReason = "defeated"
		return false
	end
	local part = (focusModel:FindFirstChild("HumanoidRootPart") or focusModel.PrimaryPart) :: BasePart?
	if not part or not part:IsA("BasePart") then
		focusModel = nil
		focusLastPos = nil
		lockBrokenReason = "missing_root"
		return false
	end
	local curPos = part.Position
	if focusLastPos and (curPos - focusLastPos).Magnitude > TELEPORT_BREAK_STUDS then
		focusModel = nil
		focusLastPos = nil
		lockBrokenReason = "teleport_exceeded_45st"
		return false
	end
	focusLastPos = curPos
	return true
end

-- Squirrel Eiserloh 3D rotational-only Perlin trauma^2 shake (zero positional nausea)
local function computeRotationalShakeCFrame(wallNow: number): CFrame
	local dtWall = math.clamp(wallNow - lastWallClock, 0.0, 0.1)
	lastWallClock = wallNow
	if trauma <= 0.0005 then
		trauma = 0.0
		return CFrame.identity
	end
	local mult = if isReducedMotionEnabled() then REDUCED_MOTION_SHAKE_MULT else 1.0
	local shake = (trauma * trauma) * mult
	local t = wallNow * 24.0
	local nPitch = math.noise(t, 1.37, 0.11)
	local nYaw = math.noise(t, 7.91, 2.53)
	local nRoll = math.noise(t, 13.43, 5.19)
	local rx = math.rad(nPitch * MAX_SHAKE_PITCH_DEG * shake)
	local ry = math.rad(nYaw * MAX_SHAKE_YAW_DEG * shake)
	local rz = math.rad(nRoll * MAX_SHAKE_ROLL_DEG * shake)
	trauma = math.max(0.0, trauma - TRAUMA_DECAY_PER_SEC * dtWall)
	return CFrame.Angles(rx, ry, rz)
end

local function stepCamera(dt: number)
	local safeDt = math.clamp(tonumber(dt) or (1 / 60), 0.001, 0.1)
	local wallNow = os.clock()
	local char = localPlayer and localPlayer.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil

	tickClockMarginWatchdog(hrp)

	-- Pull dynamic attributes so other LocalScripts can coordinate without require cycles
	if localPlayer then
		local attrCombat = localPlayer:GetAttribute("InCombat")
		if typeof(attrCombat) == "boolean" then combatActive = attrCombat end
		local attrNaval = localPlayer:GetAttribute("InNavalMode")
		if typeof(attrNaval) == "boolean" then navalActive = attrNaval end
	end

	local cam = Workspace.CurrentCamera
	if not cam or not hrp then return end

	local hasFocus = validateFocusTarget()
	local bossFocus = hasFocus and isBossOrBeastModel(focusModel)

	-- Desired FOV: 72 explore -> 78 combat/sprint/boss -> 82 naval
	targetFov = if navalActive then FOV_NAVAL elseif combatActive or sprintActive or bossFocus then FOV_COMBAT else FOV_EXPLORE

	local alphaFov = 1.0 - math.exp(-K_FOV * safeDt)
	currentFov = currentFov + (targetFov - currentFov) * alphaFov
	pcall(function() cam.FieldOfView = currentFov end)

	-- Automatic 14.0 -> 26.6..29.0-stud 68% Boss/Beast frustum boom
	if bossFocus then
		targetBoom = CombatCameraController.computeBoomDistance(estimateModelHeight(focusModel), targetFov)
	elseif navalActive then
		targetBoom = BOSS_BOOM_MIN_STUDS
	else
		targetBoom = BASE_BOOM_STUDS
	end

	-- Sync yaw/pitch from current camera look when no manual focus lock overrides it
	local look = cam.CFrame.LookVector
	if hasFocus and focusLastPos then
		local toTgt = focusLastPos - hrp.Position
		if toTgt.Magnitude > 1.0 then
			local unit = toTgt.Unit
			yawDeg = math.deg(math.atan2(-unit.X, -unit.Z))
			local rawPitch = math.deg(math.asin(math.clamp(-unit.Y, -0.98, 0.98)))
			pitchDeg = math.clamp(rawPitch, MIN_PITCH_DEG, MAX_PITCH_DEG)
		end
	elseif look.Magnitude > 0.01 then
		yawDeg = math.deg(math.atan2(-look.X, -look.Z))
		local rawPitch = math.deg(math.asin(math.clamp(-look.Y, -0.98, 0.98)))
		pitchDeg = math.clamp(rawPitch, MIN_PITCH_DEG, MAX_PITCH_DEG)
	end

	local rot = CFrame.fromOrientation(math.rad(-pitchDeg), math.rad(yawDeg), 0)
	local shoulderOrigin = hrp.Position + Vector3.new(0, 2.25, 0) + rot.RightVector * SHOULDER_OFFSET_RIGHT
	local probeDist = solveDeoccludedDistance(shoulderOrigin, rot, targetBoom, char)

	-- Instant pull-in on solid wall occlusion; k = 7.0 damped ease-out recovery
	if probeDist < currentBoom then
		currentBoom = probeDist
	else
		local recoverAlpha = 1.0 - math.exp(-K_BOOM_RECOVER * safeDt)
		currentBoom = currentBoom + (probeDist - currentBoom) * recoverAlpha
	end

	local desiredPos = shoulderOrigin - rot.LookVector * currentBoom
	local kMove = if combatActive or bossFocus then K_COMBAT else K_EXPLORE
	local moveAlpha = 1.0 - math.exp(-kMove * safeDt)
	if smoothedCamPos == nil then
		smoothedCamPos = desiredPos
	else
		smoothedCamPos = smoothedCamPos:Lerp(desiredPos, moveAlpha)
	end

	local shakeRot = computeRotationalShakeCFrame(wallNow)
	local finalPos = smoothedCamPos :: Vector3
	local baseCF = CFrame.lookAt(finalPos, shoulderOrigin + rot.LookVector * 8.0)
	local finalCF = baseCF * shakeRot

	-- Only take direct camera CFrame ownership when combat focus or trauma shake is active,
	-- preserving default Roblox Scriptable/Custom mouse orbit seamlessly when idle.
	if hasFocus or trauma > 0.0005 or bossFocus then pcall(function() cam.CFrame = finalCF end) end
end

function CombatCameraController.addTrauma(amount: number)
	local add = math.clamp(tonumber(amount) or 0.0, 0.0, 1.0)
	if add <= 0 then return end
	trauma = math.min(1.0, trauma + add)
end

function CombatCameraController.setCombatFocus(target: (Model | Vector3)?, active: boolean?)
	if active == false or target == nil then
		focusModel = nil
		focusLastPos = nil
		_focusPoint = nil
		zLockActive = false
		if active ~= nil then combatActive = active end
		return
	end
	lockBrokenReason = nil
	combatActive = true
	if typeof(target) == "Instance" and target:IsA("Model") then
		focusModel = target
		local part = (target:FindFirstChild("HumanoidRootPart") or target.PrimaryPart) :: BasePart?
		focusLastPos = if part and part:IsA("BasePart") then part.Position else nil
		_focusPoint = focusLastPos
	elseif typeof(target) == "Vector3" then
		focusModel = nil
		focusLastPos = nil
		_focusPoint = target
	end
end

function CombatCameraController.setSprintState(active: boolean) sprintActive = active == true end

function CombatCameraController.setNavalMode(active: boolean) navalActive = active == true end

function CombatCameraController.setReducedMotion(enabled: boolean?) manualReducedMotion = enabled end

local function findNearestZLockTarget(): Model?
	local char = localPlayer and localPlayer.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	if not hrp then return nil end
	local cam = Workspace.CurrentCamera
	local look = if cam then cam.CFrame.LookVector else hrp.CFrame.LookVector
	local best: Model? = nil
	local bestScore = math.huge

	local function considerModel(m: Model)
		if m == char or not m.Parent then return end
		if m:GetAttribute("IsDecoy") == true or m:GetAttribute("MistDecoy") == true then return end
		local hum = m:FindFirstChildOfClass("Humanoid")
		if hum and hum.Health <= 0 then return end
		local part = (m:FindFirstChild("HumanoidRootPart") or m.PrimaryPart) :: BasePart?
		if not part or not part:IsA("BasePart") then return end
		local delta = part.Position - hrp.Position
		local dist = delta.Magnitude
		if dist < 1.0 or dist > Z_LOCK_RANGE_STUDS then return end
		local align = delta.Unit:Dot(look)
		if align < -0.15 then return end
		local score = dist * (1.25 - align * 0.45)
		if score < bestScore then
			bestScore = score
			best = m
		end
	end

	local enemies = Workspace:FindFirstChild("TarosEnemies")
	if enemies then
		for _, child in ipairs(enemies:GetChildren()) do
			if child:IsA("Model") then considerModel(child) end
		end
	end
	if not best then
		for _, p in ipairs(Players:GetPlayers()) do
			if p ~= localPlayer and p.Character then considerModel(p.Character) end
		end
	end
	return best
end

function CombatCameraController.toggleZLock(): boolean
	if zLockActive or focusModel ~= nil then
		zLockActive = false
		CombatCameraController.setCombatFocus(nil, false)
		return false
	end
	local target = findNearestZLockTarget()
	if not target then
		zLockActive = false
		return false
	end
	zLockActive = true
	CombatCameraController.setCombatFocus(target, true)
	return true
end

function CombatCameraController.isZLockActive(): boolean return zLockActive and focusModel ~= nil end

function CombatCameraController.getState(): CameraState
	return {
		trauma = trauma,
		combatActive = combatActive,
		sprintActive = sprintActive,
		navalActive = navalActive,
		reducedMotion = isReducedMotionEnabled(),
		currentBoom = currentBoom,
		targetBoom = targetBoom,
		currentFov = currentFov,
		targetFov = targetFov,
		pitchDeg = pitchDeg,
		yawDeg = yawDeg,
		clockWatchdogResets = clockWatchdogResets,
		lockBrokenReason = lockBrokenReason,
		zLockActive = zLockActive and focusModel ~= nil,
	}
end

function CombatCameraController.step(dt: number) stepCamera(dt) end

function CombatCameraController.init()
	if initialized then return end
	initialized = true
	lastWallClock = os.clock()

	-- Strictly PreRender (fallback RenderStepped) — ZERO PostSimulation visual bindings!
	pcall(function()
		local sig = RunService.PreRender or RunService.RenderStepped
		if sig then renderConn = sig:Connect(function(dt: number) stepCamera(dt) end) end
	end)

	-- Track optional camera trauma / focus attributes pushed by remote handlers
	if localPlayer then
		pcall(function()
			localPlayer:GetAttributeChangedSignal("CameraTraumaPulse"):Connect(function()
				local raw = localPlayer:GetAttribute("CameraTraumaPulse")
				if typeof(raw) == "number" and raw > 0 then
					CombatCameraController.addTrauma(raw)
					localPlayer:SetAttribute("CameraTraumaPulse", 0)
				end
			end)
		end)
	end

	-- Optional PC Z-lock toggle (MiddleMouse / LeftAlt) + Escape break lock
	pcall(function()
		inputConn = UserInputService.InputBegan:Connect(function(input: InputObject, gp: boolean)
			if gp then return end
			if input.KeyCode == Enum.KeyCode.Escape and focusModel ~= nil then
				zLockActive = false
				CombatCameraController.setCombatFocus(nil, false)
			elseif input.UserInputType == Enum.UserInputType.MouseButton3 or input.KeyCode == Enum.KeyCode.LeftAlt then
				CombatCameraController.toggleZLock()
			end
		end)
	end)

	-- Expose lightweight global handle for peer client scripts without require cycles
	pcall(function() (_G :: any).TarosCombatCamera = CombatCameraController end)
end

function CombatCameraController.destroy()
	local rc = renderConn
	if rc then
		pcall(function() rc:Disconnect() end)
		renderConn = nil
	end
	local ic = inputConn
	if ic then
		pcall(function() ic:Disconnect() end)
		inputConn = nil
	end
	smoothedCamPos = nil
	focusModel = nil
	focusLastPos = nil
	_focusPoint = nil
	trauma = 0.0
	initialized = false
end

CombatCameraController.init()

return CombatCameraController
