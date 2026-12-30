--!strict
-- Client Cutscene Camera Controller (De Casteljau Bezier on RunService.PreRender).
--   * Strictly uses RunService.PreRender for camera evaluation (zero physics-step camera hooks)
--   * Saves & restores PreviousCameraType / PreviousCameraSubject / PreviousCameraCFrame
--   * Skippable on solo boss intros (Space / Enter / ButtonA)
--   * Sets CutsceneShieldActive attribute on LocalPlayer & Character for white shield HP bar
--   * Full Trove-style cleanup on End, Skip, Died, and AncestryChanged

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

type CleanupTask = () -> ()

type ActivePlayback = {
	cutsceneId: string,
	mode: string,
	startedAt: number,
	durationSec: number,
	skippable: boolean,
	shieldDr: number,
	lookTarget: Vector3,
	controlPoints: { Vector3 },
	previousCameraType: Enum.CameraType,
	previousCameraSubject: (BasePart | Humanoid)?,
	previousCameraCFrame: CFrame,
}

local function setAttrSafe(inst: any, key: string, val: any)
	if inst and type(inst.SetAttribute) == "function" then
		local instAny: any = inst
		pcall(function() instAny:SetAttribute(key, val) end)
	end
end

local function isReducedMotion(): boolean
	local lp = Players.LocalPlayer
	if lp and type(lp.GetAttribute) == "function" then
		local ok, val = pcall(function() return lp:GetAttribute("ReducedMotionEnabled") == true end)
		if ok and val then return true end
	end
	return false
end

-- Pure De Casteljau evaluation for any degree >= 1 Bezier curve.
local function evalDeCasteljau(points: { Vector3 }, rawT: number): Vector3
	local n = #points
	if n == 0 then return Vector3.zero end
	if n == 1 then return points[1] end
	local t = math.clamp(rawT, 0, 1)
	local work: { Vector3 } = table.create(n, Vector3.zero)
	for i = 1, n do
		work[i] = points[i]
	end
	for level = n - 1, 1, -1 do
		for i = 1, level do
			local a = work[i]
			local b = work[i + 1]
			work[i] = a:Lerp(b, t)
		end
	end
	return work[1]
end

local function easeInOutQuad(t: number): number
	local c = math.clamp(t, 0, 1)
	if c < 0.5 then return 2 * c * c end
	return 1 - ((-2 * c + 2) ^ 2) / 2
end

local active: ActivePlayback? = nil
local cleanupTasks: { CleanupTask } = {}
local preRenderConn: RBXScriptConnection? = nil
local skipConn: RBXScriptConnection? = nil

local function addCleanup(taskFn: CleanupTask) table.insert(cleanupTasks, taskFn) end

local function drainCleanup()
	for i = #cleanupTasks, 1, -1 do
		local fn = cleanupTasks[i]
		cleanupTasks[i] = nil
		pcall(fn)
	end
end

local function setShieldAttr(enabled: boolean, dr: number)
	local lp = Players.LocalPlayer
	if lp then
		setAttrSafe(lp, "CutsceneShieldActive", enabled)
		setAttrSafe(lp, "CutsceneExternalDR", if enabled then dr else 0)
		local ch = lp.Character
		if ch then
			setAttrSafe(ch, "CutsceneShieldActive", enabled)
			setAttrSafe(ch, "CutsceneExternalDR", if enabled then dr else 0)
		end
	end
end

local function stopCutscene(_reason: string)
	local playback = active
	if not playback then
		drainCleanup()
		setShieldAttr(false, 0)
		return
	end
	active = nil

	if preRenderConn then
		preRenderConn:Disconnect()
		preRenderConn = nil
	end
	if skipConn then
		skipConn:Disconnect()
		skipConn = nil
	end
	drainCleanup()

	local cam = Workspace.CurrentCamera
	if cam then pcall(function()
		cam.CameraType = playback.previousCameraType
		if playback.previousCameraSubject then cam.CameraSubject = playback.previousCameraSubject end
		cam.CFrame = playback.previousCameraCFrame
	end) end
	setShieldAttr(false, 0)
end

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))

local function sendSkipRequest(cutsceneId: string)
	local cutsceneSyncEv = Remotes.getEvent("CutsceneSync")
	pcall(function() cutsceneSyncEv:FireServer({ action = "Skip", cutsceneId = cutsceneId }) end)
end

local function startCutscene(payload: any)
	if type(payload) ~= "table" then return end
	local cutsceneId = if type(payload.cutsceneId) == "string" then payload.cutsceneId else ""
	if cutsceneId == "" then return end

	if active then stopCutscene("SUPERSEDED") end

	local cam = Workspace.CurrentCamera
	if not cam then return end

	local duration = if type(payload.durationSec) == "number" and payload.durationSec > 0 then payload.durationSec else 1.5
	local shieldDr = if type(payload.shieldDr) == "number" then math.clamp(payload.shieldDr, 0, 1) else 0.85
	local skippable = payload.skippable == true and payload.mode == "pve_boss_intro"
	local stageCf: CFrame = if typeof(payload.stageCFrame) == "CFrame" then payload.stageCFrame else cam.CFrame
	local lookTarget: Vector3 = stageCf.Position + Vector3.new(0, 2.5, 0)

	local pts: { Vector3 } = {}
	if type(payload.curveControlPoints) == "table" then
		for _, p in ipairs(payload.curveControlPoints) do
			if typeof(p) == "Vector3" then table.insert(pts, p) end
		end
	end
	if #pts < 2 then pts = {
		lookTarget + Vector3.new(14, 7, 14),
		lookTarget + Vector3.new(6, 5, -10),
		lookTarget + Vector3.new(-10, 6, -6),
		lookTarget + Vector3.new(-8, 4, 10),
	} end

	local prevType = cam.CameraType
	local prevSubject = cam.CameraSubject
	local prevCf = cam.CFrame

	active = {
		cutsceneId = cutsceneId,
		mode = tostring(payload.mode or "pvp_grab"),
		startedAt = os.clock(),
		durationSec = duration,
		skippable = skippable,
		shieldDr = shieldDr,
		lookTarget = lookTarget,
		controlPoints = pts,
		previousCameraType = prevType,
		previousCameraSubject = prevSubject,
		previousCameraCFrame = prevCf,
	}

	setShieldAttr(true, shieldDr)
	pcall(function() cam.CameraType = Enum.CameraType.Scriptable end)

	local lp = Players.LocalPlayer
	if lp and lp.Character then
		local ch = lp.Character
		local hum = ch:FindFirstChildOfClass("Humanoid")
		if hum then
			local diedConn = hum.Died:Connect(function() stopCutscene("DIED") end)
			addCleanup(function() diedConn:Disconnect() end)
		end
		local ancConn = ch.AncestryChanged:Connect(function(_child: Instance, newParent: Instance?)
			if newParent == nil then stopCutscene("ANCESTRY_CHANGED") end
		end)
		addCleanup(function() ancConn:Disconnect() end)
	end

	if skippable then
		skipConn = UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
			if gameProcessed then return end
			local cur = active
			if not cur or not cur.skippable then return end
			local kc = input.KeyCode
			if kc == Enum.KeyCode.Space or kc == Enum.KeyCode.Return or kc == Enum.KeyCode.ButtonA then
				local id = cur.cutsceneId
				stopCutscene("SOLO_SKIP")
				sendSkipRequest(id)
			end
		end)
	end

	-- Camera curves strictly on RunService.PreRender (zero physics-step hooks)
	preRenderConn = RunService.PreRender:Connect(function()
		local cur = active
		if not cur then return end
		local currentCam = Workspace.CurrentCamera
		if not currentCam then return end

		local elapsed = os.clock() - cur.startedAt
		local rawT = math.clamp(elapsed / cur.durationSec, 0, 1)
		local easedT = if isReducedMotion() then rawT else easeInOutQuad(rawT)
		local pos = evalDeCasteljau(cur.controlPoints, easedT)
		pcall(function() currentCam.CFrame = CFrame.lookAt(pos, cur.lookTarget) end)

		if elapsed >= cur.durationSec + 0.15 then stopCutscene("LOCAL_TIMEOUT") end
	end)
end

local function onCutsceneSync(payload: any)
	if type(payload) ~= "table" then return end
	local kind = payload.kind
	if kind == "Start" then
		startCutscene(payload)
	elseif kind == "End" then
		if active == nil or payload.cutsceneId == nil or payload.cutsceneId == active.cutsceneId then stopCutscene(tostring(payload.reason or "SERVER_END")) end
	end
end

local function bindRemotes()
	local folder = ReplicatedStorage:FindFirstChild("TarosRemotes")
	if not folder then folder = ReplicatedStorage:WaitForChild("TarosRemotes", 15) end
	if not folder then return end
	local ev = folder:FindFirstChild("CutsceneSync")
	if not ev then ev = folder:WaitForChild("CutsceneSync", 10) end
	if ev and ev:IsA("RemoteEvent") then ev.OnClientEvent:Connect(onCutsceneSync) end
end

task.spawn(bindRemotes)
