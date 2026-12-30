--!strict
-- Client Cutscene Camera Controller (PreRender cubic Bézier spline)
-- Zero PostSimulation visual hooks. Deterministic Trove teardown on
-- End, Died, AncestryChanged, and safety delay timeout.
-- Matte RGB <= 217 strictly enforced for shield indicator.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DialogueDagTypes = require(Shared:WaitForChild("DialogueDagTypes"))
local Remotes = require(Shared:WaitForChild("Remotes"))

type CutsceneSyncPayload = DialogueDagTypes.CutsceneSyncPayload

type TroveTask = (() -> ()) | RBXScriptConnection

type LocalTrove = {
	tasks: { TroveTask },
	destroyed: boolean,
	add: (self: LocalTrove, item: TroveTask) -> TroveTask,
	destroy: (self: LocalTrove) -> (),
}

local localPlayer = Players.LocalPlayer
local CUTSCENE_SYNC_EVENT = "CutsceneSync"
local MATTE_SHIELD_COLOR = Color3.fromRGB(217, 217, 217)

local activeSessionId: string? = nil
local activeTrove: LocalTrove? = nil
local savedCameraType: Enum.CameraType? = nil

local function newTrove(): LocalTrove
	local t: LocalTrove = {
		tasks = {},
		destroyed = false,
		add = function(self: LocalTrove, item: TroveTask): TroveTask
			if self.destroyed then
				if typeof(item) == "RBXScriptConnection" then
					item:Disconnect()
				elseif type(item) == "function" then
					pcall(item)
				end
				return item
			end
			table.insert(self.tasks, item)
			return item
		end,
		destroy = function(self: LocalTrove)
			if self.destroyed then return end
			self.destroyed = true
			for i = #self.tasks, 1, -1 do
				local item = self.tasks[i]
				self.tasks[i] = nil
				if typeof(item) == "RBXScriptConnection" then
					item:Disconnect()
				elseif type(item) == "function" then
					pcall(item)
				end
			end
		end,
	}
	return t
end

local function cubicBezier(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: number): Vector3
	local u = 1.0 - t
	local tt = t * t
	local uu = u * u
	local uuu = uu * u
	local ttt = tt * t
	return p0 * uuu + p1 * (3 * uu * t) + p2 * (3 * u * tt) + p3 * ttt
end

local function teardownCutscene()
	if activeTrove ~= nil then
		activeTrove:destroy()
		activeTrove = nil
	end
	activeSessionId = nil

	local cam = Workspace.CurrentCamera
	if cam ~= nil and savedCameraType ~= nil then cam.CameraType = savedCameraType end
	savedCameraType = nil

	pcall(function() StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, true) end)
	localPlayer:SetAttribute("CutsceneShieldColor", nil)
end

local function beginCutscene(payload: CutsceneSyncPayload)
	teardownCutscene()
	activeSessionId = payload.sessionId
	local trove = newTrove()
	activeTrove = trove

	local cam = Workspace.CurrentCamera
	if cam == nil then return end
	savedCameraType = cam.CameraType
	cam.CameraType = Enum.CameraType.Scriptable

	if localPlayer:GetAttribute("CutsceneToolLock") == true then pcall(function() StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false) end) end

	if payload.shieldActive == true then localPlayer:SetAttribute("CutsceneShieldColor", MATTE_SHIELD_COLOR) end

	local stagePart = if payload.stagePartName ~= nil then Workspace:FindFirstChild(payload.stagePartName) else nil
	local originCf = if stagePart ~= nil and stagePart:IsA("BasePart") then stagePart.CFrame elseif payload.originCFrame ~= nil then payload.originCFrame else CFrame.identity

	local pts = payload.controlPoints
	local p0 = if pts and pts[1] then pts[1] else originCf:PointToWorldSpace(Vector3.new(-10, 6, 14))
	local p1 = if pts and pts[2] then pts[2] else originCf:PointToWorldSpace(Vector3.new(-4, 4.5, 9))
	local p2 = if pts and pts[3] then pts[3] else originCf:PointToWorldSpace(Vector3.new(6, 5.5, 10))
	local p3 = if pts and pts[4] then pts[4] else originCf:PointToWorldSpace(Vector3.new(11, 7, 15))
	local focusPos = originCf.Position + Vector3.new(0, 2.5, 0)

	local duration = math.clamp(payload.durationSec or 4.0, 0.5, 12.0)
	local elapsed = 0

	trove:add(RunService.PreRender:Connect(function(dt: number)
		if activeSessionId ~= payload.sessionId then
			teardownCutscene()
			return
		end
		elapsed += dt
		local alpha = math.clamp(elapsed / duration, 0, 1)
		local camPos = cubicBezier(p0, p1, p2, p3, alpha)
		local currentCam = Workspace.CurrentCamera
		if currentCam ~= nil then currentCam.CFrame = CFrame.lookAt(camPos, focusPos) end
	end))

	local char = localPlayer.Character
	if char ~= nil then
		local hum = char:FindFirstChildOfClass("Humanoid")
		if hum ~= nil then trove:add(hum.Died:Connect(teardownCutscene)) end
		trove:add(char.AncestryChanged:Connect(function(_, newParent)
			if newParent == nil then teardownCutscene() end
		end))
	end

	local cancelled = false
	trove:add(function() cancelled = true end)
	task.delay(duration + 1.0, function()
		if not cancelled and activeSessionId == payload.sessionId then teardownCutscene() end
	end)
end

local syncEv = Remotes.getEvent(CUTSCENE_SYNC_EVENT)
syncEv.OnClientEvent:Connect(function(payload: any)
	if type(payload) ~= "table" then return end
	if payload.kind == "Begin" then
		beginCutscene(payload :: CutsceneSyncPayload)
	elseif payload.kind == "End" then
		if activeSessionId == nil or payload.sessionId == activeSessionId then teardownCutscene() end
	end
end)
