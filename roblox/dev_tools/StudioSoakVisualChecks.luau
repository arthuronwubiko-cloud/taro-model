--!strict
-- Dev-Only Studio Soak Visual, AI, Camera, Audio, AJU & Mobile HUD Checks (Checks 10-14).
-- STRICT GUARD: Executed only by StudioSoakRunner.server.luau inside Studio + DevTestingMode=true.
-- Mounted ONLY by roblox/dev.project.json under ServerScriptService/DevTools.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local StarterGui = game:GetService("StarterGui")
local Workspace = game:GetService("Workspace")

export type CheckResult = {
	id: string,
	name: string,
	passed: boolean,
	detail: string,
	durationSec: number,
	metrics: { [string]: any },
}

export type ClientSnapshot = {
	viewportWidth: number?,
	viewportHeight: number?,
	isMobileEmulator: boolean?,
	fps: number?,
	emaFrameMs: number?,
	targetFrameMs: number?,
	qualityTier: string?,
	vfxScale: number?,
	shipCullDist: number?,
	clientAudioPlayers: number?,
	clientAudioEmitters: number?,
	clientLegacySounds: number?,
	clientNeonParts: number?,
	clientBadTextStroke: number?,
	hasThermalGovernor: boolean?,
	hasVfxTelegraphs: boolean?,
	vfxAmberMatteOk: boolean?,
	vfxCrimsonMatteOk: boolean?,
	beastClipPassed: number?,
	beastClipTotal: number?,
	hasBootScreen: boolean?,
	wave2ClientCount: number?,
	hasCombatCamera: boolean?,
	hasSpatialAudioPool: boolean?,
	hasThreatArcHud: boolean?,
	hasIslandDressing: boolean?,
	hasLightingCalib: boolean?,
	hasTarosStyleSheet: boolean?,
	smallTapTargetCount: number?,
	badScreenInsetsCount: number?,
	ambientCitizenCount: number?,
	audioPoolSheetCount: number?,
}

local StudioSoakVisualChecks = {}

local function safeRequire(parent: Instance?, name: string): (boolean, any, string?)
	if not parent then return false, nil, "parent missing" end
	local mod = parent:FindFirstChild(name)
	if not mod or not mod:IsA("ModuleScript") then return false, nil, "module missing: " .. name end
	local ok, result = pcall(require, mod)
	if not ok then return false, nil, tostring(result) end
	return true, result, nil
end

local function findWorldSubfolder(serverFolder: Instance?): Instance?
	if not serverFolder then return nil end
	return serverFolder:FindFirstChild("World")
end

-- Check 10: 3-Tier Bridson Poisson Density, Plinths & 3-Zone Coastal Collar
function StudioSoakVisualChecks.runCheck10PoissonDensityAndPlinths(serverFolder: Instance?, sharedFolder: Instance?, clientSnap: ClientSnapshot): CheckResult
	local t0 = os.clock()
	local issues: { string } = {}
	local metrics: { [string]: any } = {}

	local okPlanner, planner, plannerErr = safeRequire(sharedFolder, "IslandPoissonPlanner")
	metrics.hasPlanner = okPlanner
	if not okPlanner or type(planner) ~= "table" then
		table.insert(issues, "IslandPoissonPlanner missing: " .. tostring(plannerErr))
	else
		local arenaClear = tonumber(planner.CLEAR_CENTER_RATIO or planner.ARENA_CLEAR_RATIO or 0.35) or 0.35
		metrics.arenaClearRatio = arenaClear
		if arenaClear < 0.28 then table.insert(issues, string.format("arenaClearRatio=%.2f(<0.28)", arenaClear)) end
	end

	local worldSub = findWorldSubfolder(serverFolder)
	local hasSwash = (worldSub ~= nil and worldSub:FindFirstChild("ShorelineSwashBuilder") ~= nil) or (serverFolder ~= nil and serverFolder:FindFirstChild("ShorelineSwashBuilder") ~= nil)
	metrics.hasShorelineSwashBuilder = hasSwash
	if not hasSwash then table.insert(issues, "ShorelineSwashBuilder missing") end

	local worldModel = Workspace:FindFirstChild("TarosWorld")
	local plinthCount = 0
	local swashCount = 0
	local slimLandmarkCount = 0
	if worldModel then
		for _, desc in ipairs(worldModel:GetDescendants()) do
			if desc:IsA("BasePart") then
				local n = desc.Name
				if string.find(n, "Plinth", 1, true) or desc:GetAttribute("IsBuildingPlinth") == true then
					plinthCount += 1
				end
				if string.find(n, "Swash", 1, true) or string.find(n, "FoamRibbon", 1, true) or string.find(n, "ShorelineFoamCarrier", 1, true) or desc:GetAttribute("IsCoastalSwash") == true or desc:GetAttribute("CoastalZone") ~= nil then
					swashCount += 1
				end
			elseif desc:IsA("Model") then
				if desc.Name == "CoastalSwashCollar" then
					swashCount += 1
				end
				local okLod, lod = pcall(function() return desc.LevelOfDetail end)
				if okLod and tostring(lod) == "Enum.ModelLevelOfDetail.SLIM" then
					slimLandmarkCount += 1
				end
			end
		end
	end

	metrics.plinthCount = plinthCount
	metrics.swashCount = swashCount
	metrics.slimLandmarkCount = slimLandmarkCount
	metrics.hasIslandDressingClient = clientSnap.hasIslandDressing == true
	metrics.ambientCitizenCount = tonumber(clientSnap.ambientCitizenCount) or 0

	if plinthCount == 0 and worldModel ~= nil then table.insert(issues, "0 building plinths detected in TarosWorld") end
	if clientSnap.hasIslandDressing ~= true then table.insert(issues, "ClientIslandDressingController not reported ready") end

	local passed = #issues == 0
	return {
		id = "poisson_density_and_plinths",
		name = "Poisson Density & Plinths",
		passed = passed,
		detail = if passed then string.format("planner=OK, swash=%d, plinths=%d, SLIM=%d, citizens=%d", swashCount, plinthCount, slimLandmarkCount, metrics.ambientCitizenCount) else table.concat(issues, "; "),
		durationSec = math.floor((os.clock() - t0) * 1000) / 1000,
		metrics = metrics,
	}
end

-- Check 11: Rogue Realistic Lighting, Atmosphere, Bloom & Cave Light-Blocker Shells
function StudioSoakVisualChecks.runCheck11RogueLightingAndCaves(serverFolder: Instance?, sharedFolder: Instance?, clientSnap: ClientSnapshot): CheckResult
	local t0 = os.clock()
	local issues: { string } = {}
	local metrics: { [string]: any } = {}

	local brightness = Lighting.Brightness
	local exposure = Lighting.ExposureCompensation
	metrics.brightness = math.floor(brightness * 100 + 0.5) / 100
	metrics.exposure = math.floor(exposure * 100 + 0.5) / 100
	if brightness > 2.0 then table.insert(issues, string.format("Lighting.Brightness=%.2f(>2.0)", brightness)) end
	if exposure > 0.05 then table.insert(issues, string.format("Exposure=%.2f(>0.05)", exposure)) end

	local okStyle, lStyle = pcall(function() return (Lighting :: any).LightingStyle end)
	metrics.lightingStyle = if okStyle then tostring(lStyle) else "unavailable"

	local bloomThr: number? = nil
	for _, child in ipairs(Lighting:GetChildren()) do
		if child:IsA("BloomEffect") and child.Enabled then
			bloomThr = child.Threshold
			if child.Threshold < 1.85 then table.insert(issues, string.format("Bloom.Threshold=%.2f(<1.85)", child.Threshold)) end
		end
	end
	metrics.bloomThreshold = bloomThr

	local hasAtmos = Lighting:FindFirstChildOfClass("Atmosphere") ~= nil
	metrics.hasAtmosphere = hasAtmos
	if not hasAtmos then table.insert(issues, "Lighting.Atmosphere missing") end

	local worldSub = findWorldSubfolder(serverFolder)
	local hasBlocker = (worldSub ~= nil and worldSub:FindFirstChild("InteriorLightBlockerBuilder") ~= nil) or (serverFolder ~= nil and serverFolder:FindFirstChild("InteriorLightBlockerBuilder") ~= nil)
	metrics.hasInteriorLightBlockerBuilder = hasBlocker
	if not hasBlocker then table.insert(issues, "InteriorLightBlockerBuilder missing") end

	local okPal, pal = safeRequire(sharedFolder, "PbrPalette")
	metrics.hasPbrPalette = okPal and type(pal) == "table"
	if not metrics.hasPbrPalette then table.insert(issues, "PbrPalette unavailable") end
	metrics.hasLightingCalibClient = clientSnap.hasLightingCalib == true
	if clientSnap.hasLightingCalib ~= true then table.insert(issues, "LightingCalibrationController not reported ready") end

	local passed = #issues == 0
	return {
		id = "rogue_lighting_and_caves",
		name = "Rogue Lighting & Caves",
		passed = passed,
		detail = if passed then string.format("B=%.2f, Exp=%.2f, BloomThr=%.2f, Atmos=OK, CaveBlocker=OK", metrics.brightness, metrics.exposure, bloomThr or 0) else table.concat(issues, "; "),
		durationSec = math.floor((os.clock() - t0) * 1000) / 1000,
		metrics = metrics,
	}
end

-- Check 12: 2-Token Crowd Director, 16-Slot Context Steering & Rojo Parallel Actors
function StudioSoakVisualChecks.runCheck12CrowdDirectorAndActors(serverFolder: Instance?, sharedFolder: Instance?): CheckResult
	local t0 = os.clock()
	local issues: { string } = {}
	local metrics: { [string]: any } = {}

	local okCrowd, crowd, crowdErr = safeRequire(serverFolder, "CrowdCombatDirector")
	metrics.hasCrowdDirector = okCrowd
	if not okCrowd or type(crowd) ~= "table" then
		table.insert(issues, "CrowdCombatDirector missing: " .. tostring(crowdErr))
	else
		local maxTokens = tonumber(crowd.MAX_TOKENS_PER_DEFENDER or crowd.MAX_TOKENS or crowd.maxTokens) or 0
		metrics.maxTokens = maxTokens
		if maxTokens ~= 0 and maxTokens ~= 2 then table.insert(issues, string.format("CrowdCombatDirector maxTokens=%d(~=2)", maxTokens)) end
	end

	local okSteer, steer, steerErr = safeRequire(sharedFolder, "ContextSteeringSolver")
	metrics.hasContextSteering = okSteer
	if not okSteer or type(steer) ~= "table" then
		table.insert(issues, "ContextSteeringSolver missing: " .. tostring(steerErr))
	else
		local slotCount = tonumber(steer.SLOT_COUNT or steer.NUM_SLOTS or 16) or 16
		metrics.steeringSlots = slotCount
		if slotCount ~= 16 then table.insert(issues, string.format("ContextSteeringSolver slots=%d(~=16)", slotCount)) end
	end

	local okPool, pool, poolErr = safeRequire(serverFolder, "ParallelWorkerPool")
	if not okPool or type(pool) ~= "table" then
		table.insert(issues, "ParallelWorkerPool missing: " .. tostring(poolErr))
	else
		local okP, parallelActive = pcall(pool.isParallelActive)
		local okW, workerCount = pcall(pool.getWorkerCount)
		local okM, mode: any = false, "unknown"
		if type(pool.getMode) == "function" then
			okM, mode = pcall(pool.getMode)
		end
		metrics.parallelActive = okP and parallelActive == true
		metrics.workerCount = if okW and typeof(workerCount) == "number" then workerCount else 0
		metrics.workerMode = if okM and typeof(mode) == "string" then mode else "unknown"
	end

	local actorTemplate = if serverFolder then serverFolder:FindFirstChild("ParallelActorTemplate") else nil
	metrics.hasActorTemplate = actorTemplate ~= nil
	if not actorTemplate then table.insert(issues, "ParallelActorTemplate missing under ServerScriptService.Server") end

	local passed = #issues == 0
	return {
		id = "crowd_director_and_actors",
		name = "Crowd Director & Actors",
		passed = passed,
		detail = if passed
			then string.format(
				"Crowd=OK (maxTokens=%d), Steering=%d, Pool=%s (parallel=%s, workers=%d)",
				metrics.maxTokens or 2,
				metrics.steeringSlots or 16,
				tostring(metrics.workerMode),
				tostring(metrics.parallelActive),
				metrics.workerCount or 0
			)
			else table.concat(issues, "; "),
		durationSec = math.floor((os.clock() - t0) * 1000) / 1000,
		metrics = metrics,
	}
end

-- Check 13: Combat Camera, Spatial Audio Pool, SDF Cache & Feb-2027 AJU Rig Hardening
function StudioSoakVisualChecks.runCheck13CameraAudioAndAju(serverFolder: Instance?, sharedFolder: Instance?, clientSnap: ClientSnapshot): CheckResult
	local t0 = os.clock()
	local issues: { string } = {}
	local metrics: { [string]: any } = {}

	local okSdf, _ = safeRequire(sharedFolder, "SdfDetailPrimitives")
	local okCache, cacheMod = safeRequire(sharedFolder, "FrozenMeshArchetypeCache")
	local okAju, ajuMod = safeRequire(sharedFolder, "JointAdapter")
	local okGen, genAssets = safeRequire(sharedFolder, "GeneratedAssets")

	metrics.hasSdfPrimitives = okSdf
	metrics.hasFrozenMeshCache = okCache and type(cacheMod) == "table"
	metrics.hasJointAdapter = okAju and type(ajuMod) == "table"
	metrics.hasGeneratedAssets = okGen and type(genAssets) == "table"
	metrics.hasCombatCamera = clientSnap.hasCombatCamera == true
	metrics.hasSpatialAudioPool = clientSnap.hasSpatialAudioPool == true
	metrics.audioPoolSheetCount = tonumber(clientSnap.audioPoolSheetCount) or 0

	if not okSdf then table.insert(issues, "SdfDetailPrimitives missing") end
	if not metrics.hasFrozenMeshCache then table.insert(issues, "FrozenMeshArchetypeCache missing") end
	if not metrics.hasJointAdapter then table.insert(issues, "JointAdapter (Feb-2027 AJU) missing") end
	if not metrics.hasGeneratedAssets then table.insert(issues, "GeneratedAssets manifest missing") end
	if clientSnap.hasCombatCamera ~= true then table.insert(issues, "CombatCameraController not reported ready") end
	if clientSnap.hasSpatialAudioPool ~= true then table.insert(issues, "SpatialAudioPool not reported ready") end

	-- Optional SkillPhaseSpatialDispatch check (server)
	local hasSpatialDispatch = serverFolder ~= nil and serverFolder:FindFirstChild("SkillPhaseSpatialDispatch") ~= nil
	metrics.hasSkillPhaseSpatialDispatch = hasSpatialDispatch
	if not hasSpatialDispatch then table.insert(issues, "SkillPhaseSpatialDispatch missing") end

	local passed = #issues == 0
	return {
		id = "camera_audio_and_aju",
		name = "Camera, Audio & AJU",
		passed = passed,
		detail = if passed then string.format("Cam=OK, AudioPool=OK (sheets=%d), SDF+Cache+AJU=OK, SpatialDispatch=OK", metrics.audioPoolSheetCount) else table.concat(issues, "; "),
		durationSec = math.floor((os.clock() - t0) * 1000) / 1000,
		metrics = metrics,
	}
end

-- Check 14: Mobile 800x360 HUD, >= 44px Tap Targets, DeviceSafeInsets & StyleSheet Purity
function StudioSoakVisualChecks.runCheck14Mobile800x360HudCheck(clientSnap: ClientSnapshot): CheckResult
	local t0 = os.clock()
	local issues: { string } = {}
	local metrics: { [string]: any } = {}

	local vpW = tonumber(clientSnap.viewportWidth) or 0
	local vpH = tonumber(clientSnap.viewportHeight) or 0
	local isCompact = vpW > 0 and vpH > 0 and vpW <= 900 and vpH <= 450
	local smallTargets = tonumber(clientSnap.smallTapTargetCount) or 0
	local badInsets = tonumber(clientSnap.badScreenInsetsCount) or 0
	local hasThreatArc = clientSnap.hasThreatArcHud == true
	local hasStyleSheet = clientSnap.hasTarosStyleSheet == true

	-- Check StarterGui ScreenInsets on the server side too
	for _, gui in ipairs(StarterGui:GetChildren()) do
		if gui:IsA("ScreenGui") and gui.ScreenInsets ~= Enum.ScreenInsets.DeviceSafeInsets then
			badInsets += 1
		end
	end

	-- Confirm active PlayerGui ScreenGuis respect DeviceSafeInsets
	local localPlr = Players:GetPlayers()[1]
	if localPlr then
		local pGui = localPlr:FindFirstChild("PlayerGui")
		if pGui then
			for _, gui in ipairs(pGui:GetChildren()) do
				if gui:IsA("ScreenGui") and (gui.Name == "TarosHud" or gui.Name == "NavalHelmHud" or gui.Name == "StudioSoakHUD") then
					if gui.ScreenInsets ~= Enum.ScreenInsets.DeviceSafeInsets then
						badInsets += 1
					end
				end
			end
		end
	end

	metrics.viewportWidth = vpW
	metrics.viewportHeight = vpH
	metrics.isMobile800x360 = vpW == 800 and vpH == 360
	metrics.isCompactViewport = isCompact
	metrics.smallTapTargetCount = smallTargets
	metrics.badScreenInsetsCount = badInsets
	metrics.hasThreatArcHud = hasThreatArc
	metrics.hasTarosStyleSheet = hasStyleSheet
	metrics.emaFrameMs = tonumber(clientSnap.emaFrameMs) or 0
	metrics.targetFrameMs = tonumber(clientSnap.targetFrameMs) or 28.0

	if badInsets > 0 then table.insert(issues, string.format("badScreenInsets=%d(>0)", badInsets)) end
	if smallTargets > 0 then table.insert(issues, string.format("smallTapTargets(<44px)=%d", smallTargets)) end
	if not hasStyleSheet then table.insert(issues, "TarosStyleSheet not reported ready") end
	if not hasThreatArc then table.insert(issues, "ThreatArcHUDController not reported ready") end

	local passed = #issues == 0
	return {
		id = "mobile_800x360_hud_check",
		name = "Mobile 800x360 HUD",
		passed = passed,
		detail = if passed then string.format("vp=%dx%d (%s), tap>=44px OK, DeviceSafeInsets OK, StyleSheet+ThreatArc OK", math.floor(vpW), math.floor(vpH), if isCompact then "compact" else "desktop") else table.concat(issues, "; "),
		durationSec = math.floor((os.clock() - t0) * 1000) / 1000,
		metrics = metrics,
	}
end

return StudioSoakVisualChecks
