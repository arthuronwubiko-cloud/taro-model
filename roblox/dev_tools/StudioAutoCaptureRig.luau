--!strict
-- Dev-Only 4-Pillar Automated Roblox Studio GPU Capture Rig.
-- STRICT GUARD: Refuses to run unless BOTH RunService:IsStudio() AND Workspace:GetAttribute("DevTestingMode") == true.
-- Mounted ONLY by roblox/dev.project.json under ServerScriptService/DevTools (excluded from all production builds).
-- Supports all 4 visual benchmark pillars (690 total camera viewpoints):
--   1. Islands         (63 islands  x 3 angles = 189 shots)
--   2. Fruits          (114 pods    x 3 angles = 342 shots)
--   3. VFX_Suites      (32 suites   x 3 angles =  96 shots)
--   4. Transformations (21 morphs   x 3 angles =  63 shots)

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

-- Hard production safety gate
if not RunService:IsStudio() or Workspace:GetAttribute("DevTestingMode") ~= true then return {} end

export type CaptureMode = "Islands" | "Fruits" | "VFX_Suites" | "Transformations"

export type CaptureShot = {
	mode: CaptureMode,
	subjectId: string,
	subjectIndex: number,
	angleName: string,
	outputRelPath: string,
	cameraCFrame: CFrame,
	fov: number,
	frameIndex: number,
}

export type CapturePlan = {
	mode: CaptureMode,
	subjectCount: number,
	anglesPerSubject: number,
	totalShots: number,
	shots: { CaptureShot },
}

export type CaptureProgressCallback = (shot: CaptureShot, done: number, total: number) -> ()

export type CaptureSummary = {
	mode: CaptureMode,
	completed: number,
	failed: number,
	total: number,
	elapsedSec: number,
	manifestJson: string,
}

local StudioAutoCaptureRig = {}

StudioAutoCaptureRig.DEFAULT_SETTLE_FRAMES = 3
StudioAutoCaptureRig.MODES = { "Islands", "Fruits", "VFX_Suites", "Transformations" } :: { CaptureMode }

local ISLAND_ANGLES: { { name: string, yawDeg: number, pitchDeg: number, distMult: number, fov: number } } = {
	{ name = "01_establishing", yawDeg = 35, pitchDeg = 22, distMult = 1.65, fov = 55 },
	{ name = "02_harbor_dock", yawDeg = 180, pitchDeg = 14, distMult = 1.05, fov = 62 },
	{ name = "03_aerial_topdown", yawDeg = 0, pitchDeg = 72, distMult = 1.9, fov = 52 },
}

local FRUIT_ANGLES: { { name: string, yawDeg: number, pitchDeg: number, distMult: number, fov: number } } = {
	{ name = "01_pedestal_turntable", yawDeg = 32, pitchDeg = 18, distMult = 2.6, fov = 36 },
	{ name = "02_rear_silhouette", yawDeg = 212, pitchDeg = 16, distMult = 2.6, fov = 36 },
	{ name = "03_hero_closeup", yawDeg = 15, pitchDeg = 8, distMult = 1.7, fov = 32 },
}

local VFX_ANGLES: { { name: string, yawDeg: number, pitchDeg: number, distMult: number, fov: number } } = {
	{ name = "01_peak_frame", yawDeg = 28, pitchDeg = 18, distMult = 1.85, fov = 52 },
	{ name = "02_hitbox_overlay", yawDeg = 0, pitchDeg = 68, distMult = 2.1, fov = 50 },
	{ name = "03_action_angle", yawDeg = 135, pitchDeg = 12, distMult = 1.6, fov = 56 },
}

local TRANSFORM_ANGLES: { { name: string, yawDeg: number, pitchDeg: number, distMult: number, fov: number } } = {
	{ name = "01_three_quarter", yawDeg = 38, pitchDeg = 14, distMult = 2.25, fov = 45 },
	{ name = "02_side_profile", yawDeg = 90, pitchDeg = 8, distMult = 2.35, fov = 44 },
	{ name = "03_rear_dorsal", yawDeg = 195, pitchDeg = 24, distMult = 2.4, fov = 46 },
}

local function safeRequireShared(name: string): any
	local sharedFolder = ReplicatedStorage:FindFirstChild("Shared")
	if not sharedFolder then return nil end
	local mod = sharedFolder:FindFirstChild(name)
	if not mod or not mod:IsA("ModuleScript") then return nil end
	local ok, result = pcall(require, mod)
	if ok then return result end
	return nil
end

local function makeOrbitCFrame(target: Vector3, radius: number, yawDeg: number, pitchDeg: number, distMult: number): CFrame
	local dist = math.max(4, radius * distMult)
	local yaw = math.rad(yawDeg)
	local pitch = math.rad(pitchDeg)
	local cosP = math.cos(pitch)
	local offset = Vector3.new(math.sin(yaw) * cosP * dist, math.sin(pitch) * dist, math.cos(yaw) * cosP * dist)
	local eye = target + offset
	return CFrame.lookAt(eye, target)
end

local function buildIslandShots(): { CaptureShot }
	local shots: { CaptureShot } = {}
	local islandsMod = safeRequireShared("Islands")
	local list: { any } = {}
	if typeof(islandsMod) == "table" then
		if typeof(islandsMod.ALL) == "table" then
			list = islandsMod.ALL
		elseif typeof(islandsMod.getAll) == "function" then
			local ok, res = pcall(islandsMod.getAll)
			if ok and typeof(res) == "table" then list = res end
		end
	end

	local count = if #list > 0 then #list else 63
	for i = 1, count do
		local entry = list[i]
		local id = if typeof(entry) == "table" and typeof(entry.id) == "string" then entry.id else string.format("island_%02d", i)
		local center = Vector3.new((i - 1) * 400, 12, 0)
		local radius = 140
		if typeof(entry) == "table" then
			if typeof(entry.center) == "Vector3" then center = entry.center end
			if typeof(entry.radius) == "number" then radius = math.max(60, entry.radius) end
		end
		for _, a in ipairs(ISLAND_ANGLES) do
			local shot: CaptureShot = {
				mode = "Islands",
				subjectId = id,
				subjectIndex = i,
				angleName = a.name,
				outputRelPath = string.format("reports/islands/%02d_%s/%s.png", i, id, a.name),
				cameraCFrame = makeOrbitCFrame(center, radius, a.yawDeg, a.pitchDeg, a.distMult),
				fov = a.fov,
				frameIndex = #shots + 1,
			}
			table.insert(shots, shot)
		end
	end
	return shots
end

local function buildFruitShots(): { CaptureShot }
	local shots: { CaptureShot } = {}
	local herbsFolder = ReplicatedStorage:FindFirstChild("Shared")
	local regMod: Instance? = nil
	if herbsFolder then
		local hf = herbsFolder:FindFirstChild("Herbs")
		if hf then regMod = hf:FindFirstChild("SpiritHerbRegistry") end
	end
	local ids: { string } = {}
	if regMod and regMod:IsA("ModuleScript") then
		local ok, reg = pcall(require, regMod)
		if ok and typeof(reg) == "table" then
			if typeof(reg.ALL_IDS) == "table" then
				ids = reg.ALL_IDS
			elseif typeof(reg.getAllIds) == "function" then
				local ok2, res = pcall(reg.getAllIds)
				if ok2 and typeof(res) == "table" then ids = res end
			end
		end
	end

	local count = if #ids > 0 then #ids else 114
	local pedestalCenter = Vector3.new(0, 6, 0)
	local podRadius = 3.2
	for i = 1, count do
		local id = ids[i] or string.format("herb_%03d", i)
		for _, a in ipairs(FRUIT_ANGLES) do
			local shot: CaptureShot = {
				mode = "Fruits",
				subjectId = id,
				subjectIndex = i,
				angleName = a.name,
				outputRelPath = string.format("reports/fruits/%03d_%s/%s.png", i, id, a.name),
				cameraCFrame = makeOrbitCFrame(pedestalCenter, podRadius, a.yawDeg, a.pitchDeg, a.distMult),
				fov = a.fov,
				frameIndex = #shots + 1,
			}
			table.insert(shots, shot)
		end
	end
	return shots
end

local function buildVfxShots(): { CaptureShot }
	local shots: { CaptureShot } = {}
	local vfxCenter = Vector3.new(0, 5, 0)
	local vfxRadius = 18
	for i = 1, 32 do
		local id = string.format("vfx_%02d", i)
		for _, a in ipairs(VFX_ANGLES) do
			local shot: CaptureShot = {
				mode = "VFX_Suites",
				subjectId = id,
				subjectIndex = i,
				angleName = a.name,
				outputRelPath = string.format("reports/effects/%02d_%s/%s.png", i, id, a.name),
				cameraCFrame = makeOrbitCFrame(vfxCenter, vfxRadius, a.yawDeg, a.pitchDeg, a.distMult),
				fov = a.fov,
				frameIndex = #shots + 1,
			}
			table.insert(shots, shot)
		end
	end
	return shots
end

local function buildTransformationShots(): { CaptureShot }
	local shots: { CaptureShot } = {}
	local morphCenter = Vector3.new(0, 9, 0)
	local morphRadius = 14
	for i = 1, 21 do
		local id = string.format("morph_%02d", i)
		for _, a in ipairs(TRANSFORM_ANGLES) do
			local shot: CaptureShot = {
				mode = "Transformations",
				subjectId = id,
				subjectIndex = i,
				angleName = a.name,
				outputRelPath = string.format("reports/transformations/%02d_%s/%s.png", i, id, a.name),
				cameraCFrame = makeOrbitCFrame(morphCenter, morphRadius, a.yawDeg, a.pitchDeg, a.distMult),
				fov = a.fov,
				frameIndex = #shots + 1,
			}
			table.insert(shots, shot)
		end
	end
	return shots
end

function StudioAutoCaptureRig.buildPlan(mode: CaptureMode): CapturePlan
	local shots: { CaptureShot }
	if mode == "Islands" then
		shots = buildIslandShots()
	elseif mode == "Fruits" then
		shots = buildFruitShots()
	elseif mode == "VFX_Suites" then
		shots = buildVfxShots()
	elseif mode == "Transformations" then
		shots = buildTransformationShots()
	else
		error("Unsupported CaptureMode: " .. tostring(mode))
	end
	local subjectCount = math.floor(#shots / 3)
	return {
		mode = mode,
		subjectCount = subjectCount,
		anglesPerSubject = 3,
		totalShots = #shots,
		shots = shots,
	}
end

function StudioAutoCaptureRig.buildAllPlans(): { [CaptureMode]: CapturePlan }
	return {
		Islands = StudioAutoCaptureRig.buildPlan("Islands"),
		Fruits = StudioAutoCaptureRig.buildPlan("Fruits"),
		VFX_Suites = StudioAutoCaptureRig.buildPlan("VFX_Suites"),
		Transformations = StudioAutoCaptureRig.buildPlan("Transformations"),
	}
end

function StudioAutoCaptureRig.getExpectedCounts(): { [string]: number }
	return {
		Islands = 63 * 3,
		Fruits = 114 * 3,
		VFX_Suites = 32 * 3,
		Transformations = 21 * 3,
		Total = (63 + 114 + 32 + 21) * 3,
	}
end

function StudioAutoCaptureRig.runMode(mode: CaptureMode, camera: Camera?, settleFrames: number?, onShot: CaptureProgressCallback?): CaptureSummary
	local plan = StudioAutoCaptureRig.buildPlan(mode)
	local settle = settleFrames or StudioAutoCaptureRig.DEFAULT_SETTLE_FRAMES
	local t0 = os.clock()
	local completed = 0
	local failed = 0
	local prevType: Enum.CameraType? = nil
	local prevCFrame: CFrame? = nil
	local prevFov: number? = nil

	if camera then
		prevType = camera.CameraType
		prevCFrame = camera.CFrame
		prevFov = camera.FieldOfView
		camera.CameraType = Enum.CameraType.Scriptable
	end

	local manifestShots: { { [string]: any } } = {}
	for i, shot in ipairs(plan.shots) do
		local ok = pcall(function()
			if camera then
				camera.CFrame = shot.cameraCFrame
				camera.FieldOfView = shot.fov
				for _ = 1, settle do
					RunService.Heartbeat:Wait()
				end
			end
			if onShot then onShot(shot, i, plan.totalShots) end
		end)
		if ok then
			completed += 1
		else
			failed += 1
		end
		local entry: { [string]: any } = {
			frameIndex = shot.frameIndex,
			subjectIndex = shot.subjectIndex,
			subjectId = shot.subjectId,
			angleName = shot.angleName,
			outputRelPath = shot.outputRelPath,
			fov = shot.fov,
			ok = ok,
		}
		table.insert(manifestShots, entry)
	end

	if camera and prevType and prevCFrame and prevFov then
		camera.CameraType = prevType
		camera.CFrame = prevCFrame
		camera.FieldOfView = prevFov
	end

	local manifest = HttpService:JSONEncode({
		mode = mode,
		subjectCount = plan.subjectCount,
		totalShots = plan.totalShots,
		completed = completed,
		failed = failed,
		shots = manifestShots,
	})

	return {
		mode = mode,
		completed = completed,
		failed = failed,
		total = plan.totalShots,
		elapsedSec = os.clock() - t0,
		manifestJson = manifest,
	}
end

return StudioAutoCaptureRig
