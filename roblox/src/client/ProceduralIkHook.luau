--!strict
-- Lightweight R15 IKControl Aim-Tilt & Foot-Planting Compatibility Hook
-- Clean pcall-guarded no-op on R6 rigs, older Studio builds, or headless tests.
-- Safely handles deferred CharacterAdded / CharacterRemoving / Destroying teardown.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local ProceduralIkHook = {}

local FOOT_RAY_UP = 2.2
local FOOT_RAY_LEN = 5.4
local AIM_TARGET_DIST = 28
local MAX_FOOT_WEIGHT = 0.72
local MAX_AIM_WEIGHT = 0.45

local initialized = false
local activeCharacter: Model? = nil
local renderConn: RBXScriptConnection? = nil
local charConns: { RBXScriptConnection } = {}
local playerConns: { RBXScriptConnection } = {}

local ikFolder: Folder? = nil
local leftFootTarget: Attachment? = nil
local rightFootTarget: Attachment? = nil
local aimTarget: Attachment? = nil
local leftFootIk: any = nil
local rightFootIk: any = nil
local aimIk: any = nil
local rayParams: RaycastParams? = nil

local function clearConnections(list: { RBXScriptConnection })
	for _, conn in ipairs(list) do
		pcall(function()
			conn:Disconnect()
		end)
	end
	table.clear(list)
end

local function cleanupRig()
	clearConnections(charConns)
	if ikFolder then
		pcall(function()
			if ikFolder.Parent then
				ikFolder:Destroy()
			end
		end)
	end
	ikFolder = nil
	leftFootTarget = nil
	rightFootTarget = nil
	aimTarget = nil
	leftFootIk = nil
	rightFootIk = nil
	aimIk = nil
	activeCharacter = nil
end

local function makeTargetAttachment(parentPart: BasePart, name: string): Attachment?
	local ok, att = pcall(function()
		local a = Instance.new("Attachment")
		a.Name = name
		a.Parent = parentPart
		return a
	end)
	if ok and att then
		return att
	end
	return nil
end

local function createIkControl(
	parent: Instance,
	name: string,
	ikType: Enum.IKControlType,
	chainRoot: Instance,
	endEffector: Instance,
	target: Instance,
	weight: number
): any
	local ok, ctrl = pcall(function()
		local ik: any = Instance.new("IKControl")
		ik.Name = name
		ik.Type = ikType
		ik.ChainRoot = chainRoot
		ik.EndEffector = endEffector
		ik.Target = target
		ik.Weight = weight
		ik.SmoothTime = 0.08
		ik.Enabled = true
		ik.Parent = parent
		return ik
	end)
	if ok then
		return ctrl
	end
	return nil
end

local function bindCharacter(char: Model?)
	cleanupRig()
	if not char or not char.Parent then
		return
	end

	local hum = char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then
		return
	end

	-- Strict R15 gate: cleanly skip R6 rigs without errors
	local isR15 = false
	pcall(function()
		isR15 = hum.RigType == Enum.HumanoidRigType.R15
	end)
	if not isR15 then
		return
	end

	local hrp = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local upperTorso = char:FindFirstChild("UpperTorso")
	local head = char:FindFirstChild("Head")
	local leftUpperLeg = char:FindFirstChild("LeftUpperLeg")
	local leftFoot = char:FindFirstChild("LeftFoot") :: BasePart?
	local rightUpperLeg = char:FindFirstChild("RightUpperLeg")
	local rightFoot = char:FindFirstChild("RightFoot") :: BasePart?

	if not hrp or not hrp:IsA("BasePart") then
		return
	end

	local ok = pcall(function()
		local folder = Instance.new("Folder")
		folder.Name = "TarosProceduralIk"
		folder.Parent = char
		ikFolder = folder

		if upperTorso and head then
			aimTarget = makeTargetAttachment(hrp, "IkAimTarget")
			if aimTarget then
				aimIk = createIkControl(
					folder,
					"AimTiltIK",
					Enum.IKControlType.LookAt,
					upperTorso,
					head,
					aimTarget,
					0
				)
			end
		end

		if leftUpperLeg and leftFoot and leftFoot:IsA("BasePart") then
			leftFootTarget = makeTargetAttachment(hrp, "IkLeftFootTarget")
			if leftFootTarget then
				leftFootIk = createIkControl(
					folder,
					"LeftFootPlantIK",
					Enum.IKControlType.Position,
					leftUpperLeg,
					leftFoot,
					leftFootTarget,
					0
				)
			end
		end

		if rightUpperLeg and rightFoot and rightFoot:IsA("BasePart") then
			rightFootTarget = makeTargetAttachment(hrp, "IkRightFootTarget")
			if rightFootTarget then
				rightFootIk = createIkControl(
					folder,
					"RightFootPlantIK",
					Enum.IKControlType.Position,
					rightUpperLeg,
					rightFoot,
					rightFootTarget,
					0
				)
			end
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
	table.insert(charConns, char.Destroying:Connect(function()
		if activeCharacter == char then
			cleanupRig()
		end
	end))
	table.insert(charConns, hum.Died:Connect(function()
		if activeCharacter == char then
			cleanupRig()
		end
	end))
end

local function updateFootTarget(
	char: Model,
	footName: string,
	targetAtt: Attachment?,
	ikCtrl: any,
	grounded: boolean,
	rp: RaycastParams?
)
	if not ikCtrl or not targetAtt then
		return
	end
	if not grounded or not rp then
		pcall(function()
			ikCtrl.Weight = 0
		end)
		return
	end
	local foot = char:FindFirstChild(footName) :: BasePart?
	if not foot or not foot:IsA("BasePart") then
		pcall(function()
			ikCtrl.Weight = 0
		end)
		return
	end

	local origin = foot.Position + Vector3.new(0, FOOT_RAY_UP, 0)
	local hit = Workspace:Raycast(origin, Vector3.new(0, -FOOT_RAY_LEN, 0), rp)
	if hit then
		pcall(function()
			targetAtt.WorldPosition = hit.Position + Vector3.new(0, 0.12, 0)
			ikCtrl.Weight = MAX_FOOT_WEIGHT
		end)
	else
		pcall(function()
			ikCtrl.Weight = 0
		end)
	end
end

function ProceduralIkHook.step(_dt: number)
	local char = activeCharacter
	if not char or not char.Parent then
		return
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	local hrp = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hum or hum.Health <= 0 or not hrp or not hrp:IsA("BasePart") then
		cleanupRig()
		return
	end

	local seated = hum.SeatPart ~= nil
	local grounded = (not seated) and hum.FloorMaterial ~= Enum.Material.Air and hum.MoveDirection.Magnitude < 0.25

	-- Subtle camera-facing aim tilt while active on foot
	if aimIk and aimTarget then
		local cam = Workspace.CurrentCamera
		if cam and not seated then
			pcall(function()
				aimTarget.WorldPosition = cam.CFrame.Position + cam.CFrame.LookVector * AIM_TARGET_DIST
				aimIk.Weight = MAX_AIM_WEIGHT
			end)
		else
			pcall(function()
				aimIk.Weight = 0
			end)
		end
	end

	updateFootTarget(char, "LeftFoot", leftFootTarget, leftFootIk, grounded, rayParams)
	updateFootTarget(char, "RightFoot", rightFootTarget, rightFootIk, grounded, rayParams)
end

function ProceduralIkHook.isActive(): boolean
	return activeCharacter ~= nil and ikFolder ~= nil
end

function ProceduralIkHook.init()
	if initialized then
		return
	end
	initialized = true
	local lp = Players.LocalPlayer
	if not lp then
		return
	end

	if lp.Character and lp.Character.Parent then
		task.defer(function()
			bindCharacter(lp.Character)
		end)
	end

	table.insert(playerConns, lp.CharacterAdded:Connect(function(newChar: Model)
		task.defer(function()
			if newChar and newChar.Parent then
				bindCharacter(newChar)
			end
		end)
	end))

	table.insert(playerConns, lp.CharacterRemoving:Connect(function()
		cleanupRig()
	end))

	local sig = RunService.PreRender or RunService.RenderStepped
	if sig then
		renderConn = sig:Connect(function(dt: number)
			ProceduralIkHook.step(dt)
		end)
	end
end

function ProceduralIkHook.destroy()
	if renderConn then
		pcall(function()
			renderConn:Disconnect()
		end)
		renderConn = nil
	end
	clearConnections(playerConns)
	cleanupRig()
	initialized = false
end

return ProceduralIkHook
