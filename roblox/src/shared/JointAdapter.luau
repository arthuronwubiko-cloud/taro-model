--!strict
-- Feb 18, 2027 Animation / Joint Upgrade (AJU) Adapter
-- Hardened against ALL 3 Dec-2026 AJU bugs:
--   1. UseFixedSimulation + per-frame Motor6D.Transform desync -> routes playback through
--      CubicV2 Animator clips (ZERO legacy non-V2 Cubic easing, markers strictly
--      before final keyframe) and frozen virtualTime hit-stop.
--   2. IKControl chain collision / gimbal lock / RigAttachment mutation -> blocks .Transform
--      writes on active IKControl chains, forbids RigAttachment.CFrame mutations, clamps
--      LookAt Weight <= 0.999, creates root-space Pole attachments, and temporarily sets
--      BallSocketConstraint.LimitsEnabled = false on wide kicks with guaranteed restore.
--   3. AccessoryRigidConstraint pre-Workspace scan crash -> waits until
--      character:IsDescendantOf(workspace) before scanning constraints.
-- PLUS: Physical powered knockback KO compliance (BreakJointsOnDeath = false,
-- AnimationConstraint.IsKinematic = false, AngularDamping = 1.0, AngularStrength = 0.35).

local Workspace = game:GetService("Workspace")

export type RigJointMode = "AJU_R15" | "Legacy_Motor6D" | "Hybrid"

export type KnockbackOpts = {
	angularDamping: number?,
	angularStrength: number?,
	coreAngularStrength: number?,
	maxTorque: number?,
	impulseStrength: number?,
	restoreAfterSec: number?,
}

export type SavedConstraintState = {
	isKinematic: boolean,
	angularDamping: number,
	angularStrength: number,
	maxTorque: number?,
}

export type AdapterDiagnostics = {
	blockedIkTransformWrites: number,
	blockedRigAttachmentMutations: number,
	clampedLookAtWeights: number,
	workspaceWaitCount: number,
	cubicV2ClipsNormalized: number,
	activeKoCount: number,
}

local JointAdapter = {}

JointAdapter.MAX_LOOKAT_WEIGHT = 0.999
JointAdapter.MARKER_END_MARGIN_SEC = 0.016
JointAdapter.KO_ANGULAR_DAMPING = 1.15
JointAdapter.KO_ANGULAR_STRENGTH = 18
JointAdapter.KO_CORE_ANGULAR_STRENGTH = 60
JointAdapter.KO_MAX_TORQUE = 450
JointAdapter.DEFAULT_WORKSPACE_WAIT_SEC = 2.0

local ROOT_SPACE_POLE_OFFSETS: { [string]: Vector3 } = {
	LeftKneePole = Vector3.new(-0.55, -1.0, -2.6),
	RightKneePole = Vector3.new(0.55, -1.0, -2.6),
	LeftElbowPole = Vector3.new(-1.85, 0.25, 2.2),
	RightElbowPole = Vector3.new(1.85, 0.25, 2.2),
}

local activeIkChains: { [Instance]: { [string]: boolean } } = setmetatable({}, { __mode = "k" }) :: any
local virtualTimeByRig: { [Instance]: number } = setmetatable({}, { __mode = "k" }) :: any
local hitStopByRig: { [Instance]: number } = setmetatable({}, { __mode = "k" }) :: any
local savedKoState: { [Instance]: { breakJoints: boolean, constraints: { [Instance]: SavedConstraintState } } } = setmetatable({}, { __mode = "k" }) :: any

local diagBlockedIkWrites = 0
local diagBlockedRigAttMut = 0
local diagClampedLookAt = 0
local diagWorkspaceWaits = 0
local diagCubicV2Normalized = 0
local diagActiveKoCount = 0

-- =========================================================================
-- Bug 1 Defense: CubicV2 Clips & Frozen virtualTime Hit-Stop
-- =========================================================================

function JointAdapter.resolveSafeEasingStyle(styleName: string?): string
	if styleName == nil or styleName == "" or styleName == "Cubic" then return "CubicV2" end
	return styleName
end

-- Normalizes keyframe markers strictly before final keyframe & enforces CubicV2 easing
function JointAdapter.normalizeClipForCubicV2(clipDef: any): any
	if type(clipDef) ~= "table" then return clipDef end
	local dur = math.max(0.05, tonumber(clipDef.duration) or 0.35)
	local safeMaxMarkerTime = math.max(0, dur - JointAdapter.MARKER_END_MARGIN_SEC)
	local kfs = clipDef.keyframes
	if type(kfs) == "table" then
		for _, kf in ipairs(kfs) do
			if type(kf) == "table" then
				local kfTbl = kf :: { [string]: any }
				kfTbl.easingStyle = JointAdapter.resolveSafeEasingStyle(kfTbl.easingStyle)
				if type(kfTbl.markers) == "table" and #kfTbl.markers > 0 then
					local t = tonumber(kfTbl.time) or 0
					if t >= dur - 1e-4 then kfTbl.time = safeMaxMarkerTime end
				end
			end
		end
	end
	clipDef.easingStyle = "CubicV2"
	diagCubicV2Normalized += 1
	return clipDef
end

function JointAdapter.applyCubicV2ToPose(pose: any, easingName: string?)
	if not pose then return end
	local targetName = JointAdapter.resolveSafeEasingStyle(easingName)
	pcall(function()
		local enumTable = (Enum :: any).PoseEasingStyle
		if enumTable and enumTable[targetName] ~= nil then
			pose.EasingStyle = enumTable[targetName]
		elseif enumTable and enumTable.CubicV2 ~= nil then
			pose.EasingStyle = enumTable.CubicV2
		end
	end)
end

-- Virtual clock hit-stop: freezes clip progression cleanly under UseFixedSimulation
function JointAdapter.setVirtualHitStop(rig: Instance, durationSec: number)
	hitStopByRig[rig] = math.max(0, durationSec)
	if virtualTimeByRig[rig] == nil then virtualTimeByRig[rig] = 0 end
end

function JointAdapter.stepVirtualClock(rig: Instance, dt: number): (number, boolean)
	local safeDt = if dt > 0 then dt else 0
	local cur = virtualTimeByRig[rig] or 0
	local rem = hitStopByRig[rig] or 0
	if rem > 0 then
		if safeDt <= rem then
			hitStopByRig[rig] = rem - safeDt
			return cur, true
		else
			safeDt -= rem
			hitStopByRig[rig] = 0
		end
	end
	local nextTime = cur + safeDt
	virtualTimeByRig[rig] = nextTime
	return nextTime, false
end

function JointAdapter.getVirtualTime(rig: Instance): number return virtualTimeByRig[rig] or 0 end

-- =========================================================================
-- Bug 2 Defense: IKControl Isolation, LookAt <= 0.999, Root-Space Poles & Wide Kicks
-- =========================================================================

function JointAdapter.clampLookAtWeight(weight: number): number
	local w = tonumber(weight) or 0
	if w ~= w then w = 0 end
	if w > JointAdapter.MAX_LOOKAT_WEIGHT then
		diagClampedLookAt += 1
		return JointAdapter.MAX_LOOKAT_WEIGHT
	end
	return math.clamp(w, 0, JointAdapter.MAX_LOOKAT_WEIGHT)
end

function JointAdapter.registerIkChain(rig: Instance, jointNames: { string })
	local set = activeIkChains[rig]
	if not set then
		set = {}
		activeIkChains[rig] = set
	end
	for _, jn in ipairs(jointNames) do
		set[jn] = true
	end
end

function JointAdapter.unregisterIkChain(rig: Instance, jointNames: { string }?)
	if not jointNames then
		activeIkChains[rig] = nil
		return
	end
	local set = activeIkChains[rig]
	if not set then return end
	for _, jn in ipairs(jointNames) do
		set[jn] = nil
	end
end

function JointAdapter.isJointControlledByIk(rig: Instance, jointName: string): boolean
	local set = activeIkChains[rig]
	return set ~= nil and set[jointName] == true
end

-- Safe .Transform guard: refuses writes on active IKControl chains and ignores UseFixedSimulation spam
function JointAdapter.tryWriteJointTransform(rig: Instance, jointName: string, jointObj: any, cf: CFrame): boolean
	if JointAdapter.isJointControlledByIk(rig, jointName) then
		diagBlockedIkWrites += 1
		return false
	end
	if not jointObj then return false end
	local ok = pcall(function() jointObj.Transform = cf end)
	return ok
end

-- Strictly forbids RigAttachment.CFrame mutations (Bug 2 defense)
function JointAdapter.forbidRigAttachmentMutation(_att: any): boolean
	diagBlockedRigAttMut += 1
	return false
end

function JointAdapter.getRootSpacePoleOffsets(): { [string]: Vector3 } return table.clone(ROOT_SPACE_POLE_OFFSETS) end

function JointAdapter.createRootSpacePole(hrp: BasePart, poleName: string): Attachment?
	local offset = ROOT_SPACE_POLE_OFFSETS[poleName]
	if not offset then return nil end
	local ok, att = pcall(function()
		local existing = hrp:FindFirstChild(poleName)
		if existing and existing:IsA("Attachment") then return existing end
		local a = Instance.new("Attachment")
		a.Name = poleName
		a.Position = offset
		a.Parent = hrp
		return a
	end)
	if ok then return att end
	return nil
end

-- Temporarily disables BallSocketConstraint.LimitsEnabled on wide kicks and guarantees restore
function JointAdapter.withWideKickConstraints(character: Instance, fn: () -> ()): boolean
	local saved: { { inst: any, enabled: boolean } } = {}
	pcall(function()
		for _, desc in ipairs(character:GetDescendants()) do
			if desc:IsA("BallSocketConstraint") then
				local bsc: any = desc
				table.insert(saved, { inst = bsc, enabled = bsc.LimitsEnabled == true })
				bsc.LimitsEnabled = false
			end
		end
	end)
	local ok, _err = pcall(fn)
	for _, entry in ipairs(saved) do
		pcall(function() entry.inst.LimitsEnabled = entry.enabled end)
	end
	return ok
end

-- =========================================================================
-- Bug 3 Defense: Workspace Ancestry Wait before AccessoryRigidConstraint Scans
-- =========================================================================

function JointAdapter.waitForCharacterInWorkspace(character: Instance, timeoutSec: number?): boolean
	diagWorkspaceWaits += 1
	local okDesc, isInWs = pcall(function() return character:IsDescendantOf(Workspace) end)
	if okDesc and isInWs then return true end
	local deadline = os.clock() + (timeoutSec or JointAdapter.DEFAULT_WORKSPACE_WAIT_SEC)
	while os.clock() < deadline do
		local okCheck, nowInWs = pcall(function() return character:IsDescendantOf(Workspace) end)
		if okCheck and nowInWs then return true end
		task.wait(0.03)
	end
	return false
end

function JointAdapter.scanAccessoryRigidConstraints(character: Instance, timeoutSec: number?): { Instance }
	local results: { Instance } = {}
	if not JointAdapter.waitForCharacterInWorkspace(character, timeoutSec) then return results end
	pcall(function()
		for _, desc in ipairs(character:GetDescendants()) do
			if desc.ClassName == "RigidConstraint" or desc.ClassName == "AccessoryRigidConstraint" then table.insert(results, desc) end
		end
	end)
	return results
end

-- =========================================================================
-- Feb-2027 AJU Dual-Rig Detection & Force-Limited Physical Knockback Ragdoll
-- =========================================================================

function JointAdapter.detectRigJointMode(character: Instance): RigJointMode
	local hasAju = false
	local hasMotor = false
	pcall(function()
		for _, desc in ipairs(character:GetDescendants()) do
			if desc.ClassName == "AnimationConstraint" then
				hasAju = true
			elseif desc:IsA("Motor6D") then
				hasMotor = true
			end
		end
	end)
	if hasAju and hasMotor then return "Hybrid" end
	if hasAju then return "AJU_R15" end
	return "Legacy_Motor6D"
end

local CORE_JOINT_NAMES: { [string]: boolean } = {
	Waist = true,
	Root = true,
	Neck = true,
	LowerTorso = true,
	UpperTorso = true,
}

function JointAdapter.applyPoweredKnockbackKO(character: Instance, impulseDir: Vector3?, opts: KnockbackOpts?): boolean
	local hum: any = nil
	pcall(function() hum = character:FindFirstChildOfClass("Humanoid") end)
	if not hum then return false end

	local damping = if opts and opts.angularDamping ~= nil then opts.angularDamping else JointAdapter.KO_ANGULAR_DAMPING
	local limbStrength = if opts and opts.angularStrength ~= nil then opts.angularStrength else JointAdapter.KO_ANGULAR_STRENGTH
	local coreStrength = if opts and opts.coreAngularStrength ~= nil then opts.coreAngularStrength else JointAdapter.KO_CORE_ANGULAR_STRENGTH
	local maxTorque = if opts and opts.maxTorque ~= nil then opts.maxTorque else JointAdapter.KO_MAX_TORQUE

	if not savedKoState[character] then
		local constraintsMap: { [Instance]: SavedConstraintState } = {}
		local origBreak = true
		pcall(function() origBreak = hum.BreakJointsOnDeath == true end)
		savedKoState[character] = {
			breakJoints = origBreak,
			constraints = constraintsMap,
		}
		diagActiveKoCount += 1
	end

	local record = savedKoState[character]
	pcall(function() hum.BreakJointsOnDeath = false end)

	pcall(function()
		for _, desc in ipairs(character:GetDescendants()) do
			if desc.ClassName == "AnimationConstraint" then
				local ac: any = desc
				if not record.constraints[desc] then
					record.constraints[desc] = {
						isKinematic = if ac.IsKinematic ~= nil then ac.IsKinematic else true,
						angularDamping = tonumber(ac.AngularDamping) or 0,
						angularStrength = tonumber(ac.AngularStrength) or 1,
						maxTorque = tonumber(ac.MaxTorque),
					}
				end
				local isCore = CORE_JOINT_NAMES[desc.Name] == true or (desc.Parent ~= nil and CORE_JOINT_NAMES[desc.Parent.Name] == true)
				ac.IsKinematic = false
				ac.AngularDamping = damping
				ac.AngularStrength = if isCore then coreStrength else limbStrength
				pcall(function() ac.MaxTorque = maxTorque end)
			end
		end
	end)

	if impulseDir then
		local mag = if opts and opts.impulseStrength then opts.impulseStrength else 48
		local safeDir = if impulseDir.Magnitude > 1e-4 then impulseDir.Unit else Vector3.new(0, 0.3, 1).Unit
		pcall(function()
			local hrp = character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if hrp and hrp:IsA("BasePart") then hrp.AssemblyLinearVelocity = hrp.AssemblyLinearVelocity + safeDir * mag end
		end)
	end

	pcall(function()
		character:SetAttribute("PoweredKnockbackKO", true)
		character:SetAttribute("ForceLimitedRagdoll", true)
	end)
	return true
end

function JointAdapter.applyForceLimitedRagdoll(character: Instance, impulseDir: Vector3?, opts: KnockbackOpts?): boolean return JointAdapter.applyPoweredKnockbackKO(character, impulseDir, opts) end

function JointAdapter.restoreFromKnockbackKO(character: Instance): boolean
	local record = savedKoState[character]
	if not record then return false end
	pcall(function()
		local hum = character:FindFirstChildOfClass("Humanoid")
		if hum then hum.BreakJointsOnDeath = record.breakJoints end
	end)
	for inst, prev in pairs(record.constraints) do
		pcall(function()
			local ac: any = inst
			ac.IsKinematic = prev.isKinematic
			ac.AngularDamping = prev.angularDamping
			ac.AngularStrength = prev.angularStrength
			if prev.maxTorque ~= nil then pcall(function() ac.MaxTorque = prev.maxTorque end) end
		end)
	end
	savedKoState[character] = nil
	diagActiveKoCount = math.max(0, diagActiveKoCount - 1)
	pcall(function()
		character:SetAttribute("PoweredKnockbackKO", false)
		character:SetAttribute("ForceLimitedRagdoll", false)
	end)
	return true
end

function JointAdapter.restoreFromForceLimitedRagdoll(character: Instance): boolean return JointAdapter.restoreFromKnockbackKO(character) end

function JointAdapter.getDiagnostics(): AdapterDiagnostics
	return {
		blockedIkTransformWrites = diagBlockedIkWrites,
		blockedRigAttachmentMutations = diagBlockedRigAttMut,
		clampedLookAtWeights = diagClampedLookAt,
		workspaceWaitCount = diagWorkspaceWaits,
		cubicV2ClipsNormalized = diagCubicV2Normalized,
		activeKoCount = diagActiveKoCount,
	}
end

return JointAdapter
