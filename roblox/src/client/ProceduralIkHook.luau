--!strict
-- Lightweight R15 IKControl Aim-Tilt & Foot-Planting Compatibility Hook
-- Clean pcall-guarded no-op on R6 rigs, older Studio builds, or headless tests.
-- Safely handles deferred CharacterAdded / CharacterRemoving / Destroying teardown.
-- Hardened invariants:
--   * Clamps ALL Enum.IKControlType.LookAt Weight to <= 0.999 (prevents Weight == 1.0 gimbal lock)
--   * Attaches verified root-space knee & elbow Pole offsets relative to HumanoidRootPart

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

type JointAdapterApi = {
	clampLookAtWeight: (weight: number) -> number,
	registerIkChain: (rig: Instance, jointNames: { string }) -> (),
	unregisterIkChain: (rig: Instance, jointNames: { string }?) -> (),
}

local JointAdapter: JointAdapterApi? = nil
do
	local ok, mod = pcall(function(): JointAdapterApi return require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("JointAdapter")) end)
	if ok and type(mod) == "table" then JointAdapter = mod end
end

local ProceduralIkHook = {}

local FOOT_RAY_UP = 2.2
local FOOT_RAY_LEN = 5.4
local AIM_TARGET_DIST = 28
local MAX_FOOT_WEIGHT = 0.72
local MAX_AIM_WEIGHT = 0.45
local MAX_LOOKAT_WEIGHT = 0.999 -- Strict anti-gimbal-lock ceiling for IKControlType.LookAt

-- Root-space Pole offsets relative to HumanoidRootPart (forward = -Z, back = +Z)
local POLE_OFFSETS: { [string]: Vector3 } = {
	LeftKneePole = Vector3.new(-0.55, -1.0, -2.6),
	RightKneePole = Vector3.new(0.55, -1.0, -2.6),
	LeftElbowPole = Vector3.new(-1.85, 0.25, 2.2),
	RightElbowPole = Vector3.new(1.85, 0.25, 2.2),
}

local initialized = false
local activeCharacter: Model? = nil
local renderConn: RBXScriptConnection? = nil
local charConns: { RBXScriptConnection } = {}
local playerConns: { RBXScriptConnection } = {}

local ikFolder: Folder? = nil
local leftFootTarget: Attachment? = nil
local rightFootTarget: Attachment? = nil
local aimTarget: Attachment? = nil
local leftKneePole: Attachment? = nil
local rightKneePole: Attachment? = nil
local leftElbowPole: Attachment? = nil
local rightElbowPole: Attachment? = nil
local leftFootIk: any = nil
local rightFootIk: any = nil
local aimIk: any = nil
local rayParams: RaycastParams? = nil

-- Strict weight clamp: LookAt IKControls MUST NEVER reach Weight == 1.0 (gimbal lock hazard).
function ProceduralIkHook.clampWeight(ikType: any, weight: number): number
	local w = tonumber(weight) or 0
	if w ~= w then w = 0 end
	local isLookAt = false
	pcall(function() isLookAt = (ikType == Enum.IKControlType.LookAt) end)
	if isLookAt then
		local adapter = JointAdapter
		if adapter and type(adapter.clampLookAtWeight) == "function" then return adapter.clampLookAtWeight(w) end
		return math.clamp(w, 0, MAX_LOOKAT_WEIGHT)
	end
	return math.clamp(w, 0, 1.0)
end

function ProceduralIkHook.getPoleOffsets(): { [string]: Vector3 }
	return {
		LeftKneePole = POLE_OFFSETS.LeftKneePole,
		RightKneePole = POLE_OFFSETS.RightKneePole,
		LeftElbowPole = POLE_OFFSETS.LeftElbowPole,
		RightElbowPole = POLE_OFFSETS.RightElbowPole,
	}
end

local function clearConnections(list: { RBXScriptConnection })
	for _, conn in ipairs(list) do
		pcall(function() conn:Disconnect() end)
	end
	table.clear(list)
end

local function destroyPoleAttachment(att: Attachment?)
	if att then pcall(function()
		if att.Parent then att:Destroy() end
	end) end
end

local function cleanupRig()
	local charToClear = activeCharacter
	local adapter = JointAdapter
	if charToClear and adapter and type(adapter.unregisterIkChain) == "function" then pcall(adapter.unregisterIkChain, charToClear, nil) end
	clearConnections(charConns)
	destroyPoleAttachment(leftFootTarget)
	destroyPoleAttachment(rightFootTarget)
	destroyPoleAttachment(aimTarget)
	destroyPoleAttachment(leftKneePole)
	destroyPoleAttachment(rightKneePole)
	destroyPoleAttachment(leftElbowPole)
	destroyPoleAttachment(rightElbowPole)
	local folder = ikFolder
	if folder then pcall(function()
		if folder.Parent then folder:Destroy() end
	end) end
	ikFolder = nil
	leftFootTarget = nil
	rightFootTarget = nil
	aimTarget = nil
	leftKneePole = nil
	rightKneePole = nil
	leftElbowPole = nil
	rightElbowPole = nil
	leftFootIk = nil
	rightFootIk = nil
	aimIk = nil
	activeCharacter = nil
end

local function makeTargetAttachment(parentPart: BasePart, name: string, localOffset: Vector3?): Attachment?
	local ok, att = pcall(function()
		local a = Instance.new("Attachment")
		a.Name = name
		if localOffset then a.Position = localOffset end
		a.Parent = parentPart
		return a
	end)
	if ok and att then return att end
	return nil
end

local function createIkControl(parent: Instance, name: string, ikType: Enum.IKControlType, chainRoot: Instance, endEffector: Instance, target: Instance, weight: number, pole: Attachment?): any
	local safeWeight = ProceduralIkHook.clampWeight(ikType, weight)
	local ok, ctrl = pcall(function()
		local ik: any = Instance.new("IKControl")
		ik.Name = name
		ik.Type = ikType
		ik.ChainRoot = chainRoot
		ik.EndEffector = endEffector
		ik.Target = target
		if pole then ik.Pole = pole end
		ik.Weight = safeWeight
		ik.SmoothTime = 0.08
		ik.Enabled = true
		ik.Parent = parent
		return ik
	end)
	if ok then return ctrl end
	return nil
end

local function bindCharacter(char: Model?)
	cleanupRig()
	if not char or not char.Parent then return end

	local hum = char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then return end

	-- Strict R15 gate: cleanly skip R6 rigs without errors
	local isR15 = false
	pcall(function() isR15 = hum.RigType == Enum.HumanoidRigType.R15 end)
	if not isR15 then return end

	local hrp = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local upperTorso = char:FindFirstChild("UpperTorso")
	local head = char:FindFirstChild("Head")
	local leftUpperLeg = char:FindFirstChild("LeftUpperLeg")
	local leftFoot = char:FindFirstChild("LeftFoot") :: BasePart?
	local rightUpperLeg = char:FindFirstChild("RightUpperLeg")
	local rightFoot = char:FindFirstChild("RightFoot") :: BasePart?

	if not hrp or not hrp:IsA("BasePart") then return end

	local ok = pcall(function()
		local folder = Instance.new("Folder")
		folder.Name = "TarosProceduralIk"
		folder.Parent = char
		ikFolder = folder

		-- Pre-create root-space knee & elbow pole attachments on HumanoidRootPart
		leftKneePole = makeTargetAttachment(hrp, "IkLeftKneePole", POLE_OFFSETS.LeftKneePole)
		rightKneePole = makeTargetAttachment(hrp, "IkRightKneePole", POLE_OFFSETS.RightKneePole)
		leftElbowPole = makeTargetAttachment(hrp, "IkLeftElbowPole", POLE_OFFSETS.LeftElbowPole)
		rightElbowPole = makeTargetAttachment(hrp, "IkRightElbowPole", POLE_OFFSETS.RightElbowPole)

		if upperTorso and head then
			aimTarget = makeTargetAttachment(hrp, "IkAimTarget")
			if aimTarget then aimIk = createIkControl(folder, "AimTiltIK", Enum.IKControlType.LookAt, upperTorso, head, aimTarget, 0, nil) end
		end

		if leftUpperLeg and leftFoot and leftFoot:IsA("BasePart") then
			leftFootTarget = makeTargetAttachment(hrp, "IkLeftFootTarget")
			if leftFootTarget then leftFootIk = createIkControl(folder, "LeftFootPlantIK", Enum.IKControlType.Position, leftUpperLeg, leftFoot, leftFootTarget, 0, leftKneePole) end
		end

		if rightUpperLeg and rightFoot and rightFoot:IsA("BasePart") then
			rightFootTarget = makeTargetAttachment(hrp, "IkRightFootTarget")
			if rightFootTarget then rightFootIk = createIkControl(folder, "RightFootPlantIK", Enum.IKControlType.Position, rightUpperLeg, rightFoot, rightFootTarget, 0, rightKneePole) end
		end

		local rp = RaycastParams.new()
		rp.FilterType = Enum.RaycastFilterType.Exclude
		rp.FilterDescendantsInstances = { char }
		rp.IgnoreWater = true
		rayParams = rp
	end)

	if not ok or (not aimIk and not leftFootIk and not rightFootIk) then
		cleanupRig()
		return
	end

	activeCharacter = char
	local adapter = JointAdapter
	if adapter and type(adapter.registerIkChain) == "function" then
		local lockedJoints: { string } = {}
		if aimIk then
			table.insert(lockedJoints, "UpperTorso")
			table.insert(lockedJoints, "Head")
		end
		if leftFootIk then
			table.insert(lockedJoints, "LeftUpperLeg")
			table.insert(lockedJoints, "LeftLowerLeg")
			table.insert(lockedJoints, "LeftFoot")
		end
		if rightFootIk then
			table.insert(lockedJoints, "RightUpperLeg")
			table.insert(lockedJoints, "RightLowerLeg")
			table.insert(lockedJoints, "RightFoot")
		end
		pcall(adapter.registerIkChain, char, lockedJoints)
	end
	table.insert(
		charConns,
		char.Destroying:Connect(function()
			if activeCharacter == char then cleanupRig() end
		end)
	)
	table.insert(
		charConns,
		hum.Died:Connect(function()
			if activeCharacter == char then cleanupRig() end
		end)
	)
end

local function updateFootTarget(char: Model, footName: string, targetAtt: Attachment?, ikCtrl: any, grounded: boolean, rp: RaycastParams?)
	if not ikCtrl or not targetAtt then return end
	if not grounded or not rp then
		pcall(function() ikCtrl.Weight = 0 end)
		return
	end
	local foot = char:FindFirstChild(footName) :: BasePart?
	if not foot or not foot:IsA("BasePart") then
		pcall(function() ikCtrl.Weight = 0 end)
		return
	end

	local origin = foot.Position + Vector3.new(0, FOOT_RAY_UP, 0)
	local hit = Workspace:Raycast(origin, Vector3.new(0, -FOOT_RAY_LEN, 0), rp)
	if hit then
		pcall(function()
			targetAtt.WorldPosition = hit.Position + Vector3.new(0, 0.12, 0)
			ikCtrl.Weight = ProceduralIkHook.clampWeight(Enum.IKControlType.Position, MAX_FOOT_WEIGHT)
		end)
	else
		pcall(function() ikCtrl.Weight = 0 end)
	end
end

function ProceduralIkHook.step(_dt: number)
	local char = activeCharacter
	if not char or not char.Parent then return end
	local hum = char:FindFirstChildOfClass("Humanoid")
	local hrp = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hum or hum.Health <= 0 or not hrp or not hrp:IsA("BasePart") then
		cleanupRig()
		return
	end

	local seated = hum.SeatPart ~= nil
	local grounded = (not seated) and hum.FloorMaterial ~= Enum.Material.Air and hum.MoveDirection.Magnitude < 0.25

	-- Subtle camera-facing aim tilt while active on foot (strictly <= 0.999 LookAt cap)
	local targetAtt = aimTarget
	if aimIk and targetAtt then
		local cam = Workspace.CurrentCamera
		if cam and not seated then
			pcall(function()
				targetAtt.WorldPosition = cam.CFrame.Position + cam.CFrame.LookVector * AIM_TARGET_DIST
				aimIk.Weight = ProceduralIkHook.clampWeight(Enum.IKControlType.LookAt, MAX_AIM_WEIGHT)
			end)
		else
			pcall(function() aimIk.Weight = 0 end)
		end
	end

	updateFootTarget(char, "LeftFoot", leftFootTarget, leftFootIk, grounded, rayParams)
	updateFootTarget(char, "RightFoot", rightFootTarget, rightFootIk, grounded, rayParams)
end

function ProceduralIkHook.isActive(): boolean return activeCharacter ~= nil and ikFolder ~= nil end

function ProceduralIkHook.getElbowPole(side: "Left" | "Right"): Attachment? return if side == "Left" then leftElbowPole else rightElbowPole end

function ProceduralIkHook.getKneePole(side: "Left" | "Right"): Attachment? return if side == "Left" then leftKneePole else rightKneePole end

function ProceduralIkHook.init()
	if initialized then return end
	initialized = true
	local lp = Players.LocalPlayer
	if not lp then return end

	if lp.Character and lp.Character.Parent then task.defer(function() bindCharacter(lp.Character) end) end

	table.insert(
		playerConns,
		lp.CharacterAdded:Connect(function(newChar: Model)
			task.defer(function()
				if newChar and newChar.Parent then bindCharacter(newChar) end
			end)
		end)
	)

	table.insert(playerConns, lp.CharacterRemoving:Connect(function() cleanupRig() end))

	local sig = RunService.PreRender or RunService.RenderStepped
	if sig then renderConn = sig:Connect(function(dt: number) ProceduralIkHook.step(dt) end) end
end

function ProceduralIkHook.destroy()
	local conn = renderConn
	if conn then
		pcall(function() conn:Disconnect() end)
		renderConn = nil
	end
	clearConnections(playerConns)
	cleanupRig()
	initialized = false
end

return ProceduralIkHook
