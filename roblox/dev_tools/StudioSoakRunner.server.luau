--!strict
-- Dev-Only 1-Click Live Roblox Studio Soak Runner (14 Checks + TargetSeaId 1/2/3 Switcher).
-- STRICT GUARD: Refuses to run unless BOTH RunService:IsStudio() AND Workspace:GetAttribute("DevTestingMode") == true.
-- Mounted ONLY by roblox/dev.project.json under ServerScriptService/DevTools (excluded from all production builds).

local HttpService = game:GetService("HttpService")
local Lighting = game:GetService("Lighting")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local SoundService = game:GetService("SoundService")
local StarterGui = game:GetService("StarterGui")
local Workspace = game:GetService("Workspace")

-- Hard production safety gate: refuse to create remotes or execute outside Studio + DevTestingMode
if not RunService:IsStudio() or Workspace:GetAttribute("DevTestingMode") ~= true then return end

local StudioSoakVisualChecks = require("./StudioSoakVisualChecks")

type CheckResult = StudioSoakVisualChecks.CheckResult
type ClientSnapshot = StudioSoakVisualChecks.ClientSnapshot

local REMOTE_NAME = "TarosDevSoakRemote"
local TOTAL_CHECKS = 14
local MAX_SAMPLES = 5

local remoteInst = ReplicatedStorage:FindFirstChild(REMOTE_NAME)
local soakRemote: RemoteEvent
if remoteInst and remoteInst:IsA("RemoteEvent") then
	soakRemote = remoteInst
else
	local created = Instance.new("RemoteEvent")
	created.Name = REMOTE_NAME
	created.Parent = ReplicatedStorage
	soakRemote = created
end

local isRunning = false
local lastRunAt = 0

local function pushSample(list: { string }, text: string)
	if #list < MAX_SAMPLES then table.insert(list, text) end
end

local function safeRequireModule(parent: Instance?, name: string): (boolean, any, string?)
	if not parent then return false, nil, "parent missing" end
	local mod = parent:FindFirstChild(name)
	if not mod or not mod:IsA("ModuleScript") then return false, nil, "module missing: " .. name end
	local ok, result = pcall(require, mod)
	if not ok then return false, nil, tostring(result) end
	return true, result, nil
end

local function emitProgress(player: Player, checkIndex: number, id: string, name: string, status: string, detail: string)
	pcall(function()
		soakRemote:FireClient(player, {
			kind = "progress",
			checkIndex = checkIndex,
			totalChecks = TOTAL_CHECKS,
			id = id,
			name = name,
			status = status,
			detail = detail,
		})
	end)
end

local function findIslandModel(worldModel: Instance?, islandIndex: number, islandId: string): Model?
	if not worldModel then return nil end
	local exact = worldModel:FindFirstChild(string.format("Island_%02d_%s", islandIndex, islandId))
	if exact and exact:IsA("Model") then return exact end
	local prefix = string.format("Island_%02d_", islandIndex)
	for _, child in ipairs(worldModel:GetChildren()) do
		if child:IsA("Model") and string.sub(child.Name, 1, #prefix) == prefix then return child end
	end
	return nil
end

local function getIslandStopCFrame(worldModel: Instance?, Islands: any, islandIndex: number, islandId: string): CFrame?
	local islModel = findIslandModel(worldModel, islandIndex, islandId)
	if islModel then
		local plaza = islModel:FindFirstChild("TownPlaza")
		if plaza and plaza:IsA("BasePart") then return CFrame.new(plaza.Position.X, plaza.Position.Y + plaza.Size.Y * 0.5 + 1.5, plaza.Position.Z) end
		local spawnLoc = islModel:FindFirstChildWhichIsA("SpawnLocation", true)
		if spawnLoc then return CFrame.new(spawnLoc.Position.X, spawnLoc.Position.Y + spawnLoc.Size.Y * 0.5 + 1.5, spawnLoc.Position.Z) end
		local pier = islModel:FindFirstChild("WoodenPier", true)
		if pier and pier:IsA("BasePart") then return CFrame.new(pier.Position.X, pier.Position.Y + pier.Size.Y * 0.5 + 2.5, pier.Position.Z) end
	end
	if string.sub(islandId, 1, 3) == "Sea" then
		local atlasInst = ReplicatedStorage:WaitForChild("Shared"):FindFirstChild("IslandCoordinateAtlas")
		if atlasInst and atlasInst:IsA("ModuleScript") then
			local okA, atlas = pcall(require, atlasInst)
			if okA and type(atlas) == "table" and type((atlas :: any).getById) == "function" then
				local e = ((atlas :: any).getById :: (string) -> any)(islandId)
				if e and typeof(e.center) == "Vector3" then return CFrame.new(e.center.X, e.center.Y + 8.0, e.center.Z) end
			end
		end
	end
	if type(Islands) == "table" and type((Islands :: any).getByIndex) == "function" then
		local isl: any = Islands
		local def = (isl.getByIndex :: (number) -> any)(islandIndex)
		if def then
			local fn = if type(isl.getHomeSpawnPosition) == "function" then isl.getHomeSpawnPosition elseif type(isl.getDockPosition) == "function" then isl.getDockPosition else nil
			local p: Vector3 = if fn then (fn :: (any) -> Vector3)(def) else def.center
			return CFrame.new(p.X, if fn then math.max(p.Y, 6.5) + 1.5 else p.Y + 8.0, p.Z)
		end
	end
	return nil
end

local function makeResult(id: string, name: string, issues: { string }, okDetail: string, t0: number, metrics: { [string]: any }): CheckResult
	local passed = #issues == 0
	return {
		id = id,
		name = name,
		passed = passed,
		detail = if passed then okDetail else table.concat(issues, "; "),
		durationSec = math.floor((os.clock() - t0) * 1000) / 1000,
		metrics = metrics,
	}
end

-- Check 1: World & Streaming (#1 pier Y, #2 Sanctum NPCs, #11 Catmull-Rom delta, #16 waterfall climb)
local function runCheck1WorldAndStreaming(serverFolder: Instance?, sharedFolder: Instance?): CheckResult
	local t0 = os.clock()
	local issues: { string } = {}
	local metrics: { [string]: any } = {}
	local worldReady = Workspace:GetAttribute("WorldReady") == true
	local islandsBuilt = tonumber(Workspace:GetAttribute("WorldIslandsBuilt")) or 0
	metrics.worldReady = worldReady
	metrics.islandsBuilt = islandsBuilt
	if not worldReady then table.insert(issues, "WorldReady~=true") end
	local worldModel = Workspace:FindFirstChild("TarosWorld")
	if not worldModel then table.insert(issues, "TarosWorld missing") end
	local seaLevelY = 0
	local okAtlas, atlas = safeRequireModule(sharedFolder, "IslandCoordinateAtlas")
	if okAtlas and type(atlas) == "table" and tonumber(atlas.SEA_LEVEL_Y) then seaLevelY = tonumber(atlas.SEA_LEVEL_Y) :: number end

	local targetSeaId = tonumber(Workspace:GetAttribute("TargetSeaId")) or 1
	if targetSeaId == 2 or targetSeaId == 3 then
		local minIslands = if targetSeaId == 2 then 15 else 13
		metrics.targetSeaId = targetSeaId
		if islandsBuilt < minIslands then table.insert(issues, string.format("WorldIslandsBuilt=%d(<%d)", islandsBuilt, minIslands)) end
		local hubId, starterId = string.format("Sea%d_00", targetSeaId), string.format("Sea%d_01", targetSeaId)
		local hubModel = findIslandModel(worldModel, 0, hubId)
		metrics.hasHub = hubModel ~= nil
		if not hubModel then table.insert(issues, hubId .. " missing") end
		local starterModel, pierAboveSea = findIslandModel(worldModel, 1, starterId), nil
		local pier = if starterModel then starterModel:FindFirstChild("WoodenPier", true) else nil
		if not starterModel then
			table.insert(issues, starterId .. " missing")
		elseif pier and pier:IsA("BasePart") then
			pierAboveSea = (pier.Position.Y + pier.Size.Y * 0.5) - seaLevelY
			metrics.starterPierY = math.floor(pierAboveSea * 100 + 0.5) / 100
			if pierAboveSea < 6.0 then table.insert(issues, string.format("%s PierY=%.2f(<6.0)", starterId, pierAboveSea)) end
		else
			table.insert(issues, starterId .. " WoodenPier missing")
		end
		return makeResult("world_streaming", "World & Streaming", issues, string.format("Sea%d ready=true, islands=%d, hub=%s, pierY=%.2f", targetSeaId, islandsBuilt, hubId, pierAboveSea or 0), t0, metrics)
	end

	if islandsBuilt < 21 then table.insert(issues, string.format("WorldIslandsBuilt=%d(<21)", islandsBuilt)) end

	local isl1 = findIslandModel(worldModel, 1, "north_docks")
	local pierAboveSea: number? = nil
	if isl1 then
		local pier = isl1:FindFirstChild("WoodenPier", true)
		if pier and pier:IsA("BasePart") then
			pierAboveSea = (pier.Position.Y + pier.Size.Y * 0.5) - seaLevelY
			metrics.northDocksPierY = math.floor(pierAboveSea * 100 + 0.5) / 100
			if pierAboveSea < 6.0 then table.insert(issues, string.format("#1 PierY=%.2f(<6.0)", pierAboveSea)) end
		else
			table.insert(issues, "#1 WoodenPier missing")
		end
	else
		table.insert(issues, "Island_01_north_docks missing")
	end

	local isl2 = findIslandModel(worldModel, 2, "seagull_lighthouse")
	local foundClara, foundReid, sanctumNpcCount = false, false, 0
	if isl2 then
		for _, desc in ipairs(isl2:GetDescendants()) do
			if desc:IsA("Model") and desc:FindFirstChildOfClass("Humanoid") then
				sanctumNpcCount += 1
				if desc.Name == "Madam Clara" then
					foundClara = true
				elseif desc.Name == "Alchemist Reid" then
					foundReid = true
				end
			end
		end
		metrics.sanctumNpcCount = sanctumNpcCount
		metrics.hasMadamClara = foundClara
		metrics.hasAlchemistReid = foundReid
		if not foundClara or not foundReid then table.insert(issues, string.format("#2 Sanctum NPCs missing (Clara=%s, Reid=%s)", tostring(foundClara), tostring(foundReid))) end
	else
		table.insert(issues, "Island_02_seagull_lighthouse missing")
	end

	local isl11 = findIslandModel(worldModel, 11, "stone_turtle_isle")
	local motionDelta = 0
	if isl11 then
		local hasMotionRig = isl11:GetAttribute("HasMotionRig") == true
		metrics.stoneTurtleHasMotionRig = hasMotionRig
		if not hasMotionRig then table.insert(issues, "#11 HasMotionRig~=true") end
		local shrineModel: Model? = nil
		for _, desc in ipairs(isl11:GetDescendants()) do
			if desc:IsA("Model") and desc:GetAttribute("IsMotionShrine") == true then
				shrineModel = desc
				break
			end
		end
		if not shrineModel then
			local okWb, wb = safeRequireModule(serverFolder, "WorldBuilder")
			if okWb and type(wb) == "table" and wb.TITAN_TURTLE_SHRINE and wb.TITAN_TURTLE_SHRINE.model then shrineModel = wb.TITAN_TURTLE_SHRINE.model end
		end
		if shrineModel and shrineModel.Parent then
			local pos1 = shrineModel:GetPivot().Position
			task.wait(0.5)
			local pos2 = shrineModel:GetPivot().Position
			motionDelta = (pos2 - pos1).Magnitude
			metrics.stoneTurtleDeltaStuds = math.floor(motionDelta * 1000 + 0.5) / 1000
			if motionDelta <= 0.01 then table.insert(issues, string.format("#11 motionDelta=%.4f(<=0.01)", motionDelta)) end
		else
			table.insert(issues, "#11 motion shrine model missing")
		end
	else
		table.insert(issues, "Island_11_stone_turtle_isle missing")
	end

	local isl16 = findIslandModel(worldModel, 16, "skyfall_trench")
	if isl16 then
		local vol = isl16:FindFirstChild("WaterfallClimbVolume", true)
		local hasVolume = vol ~= nil and vol:IsA("BasePart")
		local truss = isl16:FindFirstChild("WaterfallClimbTruss", true)
		local hasTruss = (truss ~= nil and truss:IsA("TrussPart")) or isl16:FindFirstChildWhichIsA("TrussPart", true) ~= nil
		metrics.hasWaterfallVolume = hasVolume
		metrics.hasWaterfallTruss = hasTruss
		if not hasVolume then table.insert(issues, "#16 WaterfallClimbVolume missing") end
		if not hasTruss then table.insert(issues, "#16 TrussPart missing") end
	else
		table.insert(issues, "Island_16_skyfall_trench missing")
	end

	return makeResult(
		"world_streaming",
		"World & Streaming",
		issues,
		string.format("ready=true, islands=%d, pierY=%.2f, #2NPCs=%d, #11delta=%.3f, #16vol+truss=OK", islandsBuilt, pierAboveSea or 0, sanctumNpcCount, motionDelta),
		t0,
		metrics
	)
end

-- Check 2: Sea Map Boards & Waypoint (#1 North Docks + #0 Tarot Sanctuary 16x10 @ 48 px/stud)
local function runCheck2SeaMapBoards(serverFolder: Instance?): CheckResult
	local t0 = os.clock()
	local issues: { string } = {}
	local metrics: { [string]: any } = {}
	local okSvc, boardSvc, svcErr = safeRequireModule(serverFolder, "SeaMapBoardService")
	metrics.serviceLoaded = okSvc
	if not okSvc or type(boardSvc) ~= "table" or type(boardSvc.buildStarterBoards) ~= "function" then table.insert(issues, "SeaMapBoardService unavailable: " .. tostring(svcErr)) end
	local remotesFolder = ReplicatedStorage:FindFirstChild("TarosRemotes")
	local hasActionRemote = remotesFolder ~= nil and remotesFolder:FindFirstChild("SeaMapBoardAction") ~= nil
	local hasSyncRemote = remotesFolder ~= nil and remotesFolder:FindFirstChild("SeaMapBoardSync") ~= nil
	metrics.hasActionRemote = hasActionRemote
	metrics.hasSyncRemote = hasSyncRemote
	if not hasActionRemote or not hasSyncRemote then table.insert(issues, string.format("Board remotes missing (action=%s, sync=%s)", tostring(hasActionRemote), tostring(hasSyncRemote))) end

	local worldModel = Workspace:FindFirstChild("TarosWorld")
	local searchRoot: Instance? = (if worldModel then worldModel:FindFirstChild("SeaMapBoards") else nil) or worldModel
	local targetSeaId = tonumber(Workspace:GetAttribute("TargetSeaId")) or 1
	local requiredBoards = if targetSeaId == 2
		then { { modelName = "SeaMapBoard_board_sea2_hub", label = "Sea2_00 Hub" }, { modelName = "SeaMapBoard_board_grand_port", label = "Sea2_01" } }
		elseif targetSeaId == 3 then { { modelName = "SeaMapBoard_board_sea3_hub", label = "Sea3_00 Hub" }, { modelName = "SeaMapBoard_board_star_harbor", label = "Sea3_01" } }
		else { { modelName = "SeaMapBoard_board_north_docks", label = "#1 North Docks" }, { modelName = "SeaMapBoard_board_tarot_sanctuary", label = "#0 Tarot Sanctuary" } }
	local verifiedBoards = 0
	for _, req in ipairs(requiredBoards) do
		local boardModel: Instance? = if searchRoot then searchRoot:FindFirstChild(req.modelName, true) else nil
		if not boardModel then
			table.insert(issues, req.label .. " board model missing")
		else
			local face = boardModel:FindFirstChild("ChartDisplayFace", true)
			local sg = boardModel:FindFirstChild("SeaMapBoardSurface", true)
			local prompt = boardModel:FindFirstChild("InspectSeaMapPrompt", true)
			local sizeOk = face ~= nil and face:IsA("BasePart") and math.abs(face.Size.X - 16) <= 0.25 and math.abs(face.Size.Y - 10) <= 0.25
			local guiOk = sg ~= nil and sg:IsA("SurfaceGui") and sg.SizingMode == Enum.SurfaceGuiSizingMode.PixelsPerStud and sg.PixelsPerStud == 48
			local promptOk = prompt ~= nil and prompt:IsA("ProximityPrompt")
			metrics[req.modelName] = { faceSizeOk = sizeOk, surfaceGui48 = guiOk, hasPrompt = promptOk }
			if not sizeOk then table.insert(issues, req.label .. " ChartDisplayFace~=16x10") end
			if not guiOk then table.insert(issues, req.label .. " SurfaceGui~=48px/stud") end
			if not promptOk then table.insert(issues, req.label .. " InspectSeaMapPrompt missing") end
			if sizeOk and guiOk and promptOk then
				verifiedBoards += 1
			end
		end
	end
	metrics.verifiedBoards = verifiedBoards
	return makeResult("sea_map_boards", "Sea Map Boards & Waypoint", issues, "2/2 pavilions verified (16x10 SurfaceGui @ 48 px/stud + prompts + remotes)", t0, metrics)
end

-- Check 3: Audio, PBR, HDR & Matte Guardrails
local function runCheck3AudioPbrMatte(clientSnap: ClientSnapshot): CheckResult
	local t0 = os.clock()
	local issues: { string } = {}
	local neonCount, legacySoundCount, badStrokeCount = 0, 0, 0
	local badLightCount, badLightEmissionCount, badSurfaceGuiCount = 0, 0, 0
	local serverAudioPlayers, serverAudioEmitters = 0, 0
	local neonSamples, soundSamples, strokeSamples = {}, {}, {}
	local lightSamples, emissionSamples, surfaceGuiSamples = {}, {}, {}

	local function scanContainer(root: Instance)
		for _, desc in ipairs(root:GetDescendants()) do
			if desc:IsA("BasePart") and desc.Material == Enum.Material.Neon then
				neonCount += 1
				pushSample(neonSamples, desc:GetFullName())
			elseif desc:IsA("Sound") then
				legacySoundCount += 1
				pushSample(soundSamples, desc:GetFullName())
			elseif desc:IsA("AudioPlayer") then
				serverAudioPlayers += 1
			elseif desc:IsA("AudioEmitter") then
				serverAudioEmitters += 1
			elseif (desc:IsA("PointLight") or desc:IsA("SpotLight") or desc:IsA("SurfaceLight")) and desc.Brightness > 1.25 then
				badLightCount += 1
				pushSample(lightSamples, string.format("%s(%.2f)", desc:GetFullName(), desc.Brightness))
			elseif (desc:IsA("ParticleEmitter") or desc:IsA("Beam") or desc:IsA("Trail")) and desc.LightEmission > 0.35 then
				badLightEmissionCount += 1
				pushSample(emissionSamples, string.format("%s(%.2f)", desc:GetFullName(), desc.LightEmission))
			elseif desc:IsA("SurfaceGui") and desc.Brightness > 1.0 then
				badSurfaceGuiCount += 1
				pushSample(surfaceGuiSamples, string.format("%s(%.2f)", desc:GetFullName(), desc.Brightness))
			elseif (desc:IsA("TextLabel") or desc:IsA("TextButton") or desc:IsA("TextBox")) and desc.TextStrokeTransparency == 0 then
				badStrokeCount += 1
				pushSample(strokeSamples, desc:GetFullName())
			end
		end
	end
	scanContainer(Workspace)
	scanContainer(StarterGui)

	local activeBloomCount, minBloomThreshold = 0, 99
	for _, child in ipairs(Lighting:GetChildren()) do
		if child:IsA("BloomEffect") and child.Enabled then
			activeBloomCount += 1
			if child.Threshold < minBloomThreshold then minBloomThreshold = child.Threshold end
			if child.Threshold < 1.85 then table.insert(issues, string.format("BloomEffect %s Threshold=%.2f (<1.85)", child.Name, child.Threshold)) end
		end
	end
	if activeBloomCount > 1 then table.insert(issues, string.format("ActiveBloom=%d (>1)", activeBloomCount)) end
	if Lighting.ExposureCompensation > 0 then table.insert(issues, string.format("ExposureCompensation=%.2f (>0.0)", Lighting.ExposureCompensation)) end

	for _, desc in ipairs(SoundService:GetDescendants()) do
		if desc:IsA("AudioPlayer") then
			serverAudioPlayers += 1
		elseif desc:IsA("AudioEmitter") then
			serverAudioEmitters += 1
		end
	end

	local clientPlayers = tonumber(clientSnap.clientAudioPlayers) or 0
	local clientEmitters = tonumber(clientSnap.clientAudioEmitters) or 0
	local totalPlayers, totalEmitters = serverAudioPlayers + clientPlayers, serverAudioEmitters + clientEmitters

	if neonCount > 0 then table.insert(issues, string.format("Neon=%d (%s)", neonCount, table.concat(neonSamples, ", "))) end
	if legacySoundCount > 0 then table.insert(issues, string.format("LegacySound=%d (%s)", legacySoundCount, table.concat(soundSamples, ", "))) end
	if badStrokeCount > 0 then table.insert(issues, string.format("TextStroke0=%d (%s)", badStrokeCount, table.concat(strokeSamples, ", "))) end
	if badLightCount > 0 then table.insert(issues, string.format("HotLights=%d (%s)", badLightCount, table.concat(lightSamples, ", "))) end
	if badLightEmissionCount > 0 then table.insert(issues, string.format("HotLightEmission=%d (%s)", badLightEmissionCount, table.concat(emissionSamples, ", "))) end
	if badSurfaceGuiCount > 0 then table.insert(issues, string.format("HotSurfaceGui=%d (%s)", badSurfaceGuiCount, table.concat(surfaceGuiSamples, ", "))) end
	if totalPlayers == 0 or totalEmitters == 0 then table.insert(issues, string.format("AudioAPI missing (AudioPlayer=%d, AudioEmitter=%d)", totalPlayers, totalEmitters)) end

	local metrics: { [string]: any } = {
		neonCount = neonCount,
		legacySoundCount = legacySoundCount,
		badTextStrokeCount = badStrokeCount,
		activeBloomCount = activeBloomCount,
		minBloomThreshold = if activeBloomCount > 0 then minBloomThreshold else 0,
		exposureCompensation = Lighting.ExposureCompensation,
		badLightCount = badLightCount,
		badLightEmissionCount = badLightEmissionCount,
		badSurfaceGuiCount = badSurfaceGuiCount,
		serverAudioPlayers = serverAudioPlayers,
		serverAudioEmitters = serverAudioEmitters,
		clientAudioPlayers = clientPlayers,
		clientAudioEmitters = clientEmitters,
		clientLegacySounds = tonumber(clientSnap.clientLegacySounds) or 0,
		clientNeonParts = tonumber(clientSnap.clientNeonParts) or 0,
		clientBadTextStroke = tonumber(clientSnap.clientBadTextStroke) or 0,
	}
	return makeResult(
		"audio_pbr_matte",
		"Audio, PBR & Matte Guardrails",
		issues,
		string.format(
			"0 Neon, 0 legacy Sound, 0 TextStroke=0, Bloom=%d (Thr>=%.2f), Exp=%.2f, AudioPlayer=%d, AudioEmitter=%d",
			activeBloomCount,
			if activeBloomCount > 0 then minBloomThreshold else 1.85,
			Lighting.ExposureCompensation,
			totalPlayers,
			totalEmitters
		),
		t0,
		metrics
	)
end

-- Check 4: Character Route Teleport & SpawnStreamGuard (#1 -> #2 -> #11 -> #16 -> #0)
local function runCheck4RouteTeleport(player: Player, serverFolder: Instance?, sharedFolder: Instance?): CheckResult
	local t0 = os.clock()
	local issues: { string } = {}
	local stopResults: { [string]: any } = {}
	local metrics: { [string]: any } = { stops = stopResults }

	local okGuard, guardMod, guardErr = safeRequireModule(serverFolder, "SpawnStreamGuard")
	if not okGuard or type(guardMod) ~= "table" or type(guardMod.safeSpawnCharacter) ~= "function" then
		return makeResult("route_teleport", "Character Route Teleport", { "SpawnStreamGuard unavailable: " .. tostring(guardErr) }, "", t0, metrics)
	end
	local _, Islands = safeRequireModule(sharedFolder, "Islands")
	local character = player.Character
	if not character or not character.Parent then return makeResult("route_teleport", "Character Route Teleport", { "Player character not spawned yet" }, "", t0, metrics) end
	local hrp = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = character:FindFirstChildOfClass("Humanoid")
	if not hrp or not hum then return makeResult("route_teleport", "Character Route Teleport", { "HumanoidRootPart or Humanoid missing" }, "", t0, metrics) end

	local worldModel = Workspace:FindFirstChild("TarosWorld")
	local targetSeaId = tonumber(Workspace:GetAttribute("TargetSeaId")) or 1
	local route = if targetSeaId == 2 or targetSeaId == 3
		then {
			{ index = 1, id = string.format("Sea%d_01", targetSeaId), label = "S_01" },
			{ index = 2, id = string.format("Sea%d_02", targetSeaId), label = "S_02" },
			{ index = 3, id = string.format("Sea%d_03", targetSeaId), label = "S_03" },
			{ index = 4, id = string.format("Sea%d_04", targetSeaId), label = "S_04" },
			{ index = 0, id = string.format("Sea%d_00", targetSeaId), label = "S_00" },
		}
		else {
			{ index = 1, id = "north_docks", label = "#1 North Docks" },
			{ index = 2, id = "seagull_lighthouse", label = "#2 Seagull Lighthouse" },
			{ index = 11, id = "stone_turtle_isle", label = "#11 Stone Turtle Isle" },
			{ index = 16, id = "skyfall_trench", label = "#16 Skyfall Trench" },
			{ index = 0, id = "tarot_sanctuary", label = "#0 Tarot Sanctuary" },
		}
	local stopsPassed = 0
	for _, stop in ipairs(route) do
		local targetCF = getIslandStopCFrame(worldModel, Islands, stop.index, stop.id)
		if not targetCF then
			table.insert(issues, stop.label .. " target CFrame missing")
			stopResults[stop.id] = { ok = false, reason = "no target CFrame" }
		else
			local safeSpawnFn: (Player, Model, CFrame) -> boolean = (guardMod :: any).safeSpawnCharacter
			local okCall, grounded = pcall(function() return safeSpawnFn(player, character, targetCF) end)
			local landY = if hrp and hrp.Parent then hrp.Position.Y else -999
			local unanchored = if hrp and hrp.Parent then not hrp.Anchored else false
			local alive = if hum and hum.Parent then hum.Health > 0 else false
			local stopOk = okCall and grounded == true and landY > -20 and unanchored and alive
			stopResults[stop.id] = {
				ok = stopOk,
				grounded = grounded == true,
				landY = math.floor(landY * 100 + 0.5) / 100,
				unanchored = unanchored,
				alive = alive,
			}
			if stopOk then
				stopsPassed += 1
			else
				table.insert(issues, string.format("%s failed (Y=%.1f)", stop.label, landY))
			end
			task.wait(0.25)
		end
	end
	metrics.stopsPassed = stopsPassed
	metrics.stopsTotal = #route
	return makeResult("route_teleport", "Character Route Teleport", issues, string.format("%d/%d grounded non-void stops (#1 -> #2 -> #11 -> #16 -> #0)", stopsPassed, #route), t0, metrics)
end

-- Check 5: Wave 2 Systems Smoke
local function runCheck5Wave2Smoke(serverFolder: Instance?): CheckResult
	local t0 = os.clock()
	local issues: { string } = {}
	local serviceStatus: { [string]: any } = {}
	local metrics: { [string]: any } = { services = serviceStatus }
	local specs = {
		{
			name = "SparringAndPresetsService",
			methods = { "isInSparringMatch", "isThirdPartyBlocked", "handleSparringAction" },
			probe = function(m: any)
				local ok, v = pcall(m.isInSparringMatch, -1)
				return ok and typeof(v) == "boolean", "isInSparringMatch=" .. tostring(v)
			end,
		},
		{
			name = "HerbPodAndAwakeningService",
			methods = { "getHeldPod", "getAwakeningProgress", "recordAwakeningFeat" },
			probe = function(m: any) return type(m.inspectHeldPod) == "function" and type(m.grantHeldPod) == "function", "API ready" end,
		},
		{
			name = "NavalCargoAndScrollService",
			methods = { "getActiveCargo", "buyCargoCrate", "deliverCargo" },
			probe = function(m: any)
				local ok, v = pcall(m.getActiveCargo, -1)
				return ok and v == nil, "getActiveCargo=" .. tostring(v)
			end,
		},
		{
			name = "ServerFlashpointService",
			methods = { "getSnapshot", "getRotationOrder" },
			probe = function(m: any)
				local ok, s = pcall(m.getSnapshot)
				local okO, o = pcall(m.getRotationOrder)
				local cnt = if okO and type(o) == "table" then #o else 0
				return ok and type(s) == "table" and cnt > 0, "rotation=" .. tostring(cnt)
			end,
		},
		{
			name = "MarqueeSetPieceService",
			methods = { "getActiveCount", "tick" },
			probe = function(m: any)
				local ok, c = pcall(m.getActiveCount)
				return ok and typeof(c) == "number", "active=" .. tostring(c)
			end,
		},
		{
			name = "ParallelWorkerPool",
			methods = { "isParallelActive", "getWorkerCount" },
			probe = function(m: any)
				local okA, p = pcall(m.isParallelActive)
				local okW, w = pcall(m.getWorkerCount)
				return okA and typeof(p) == "boolean" and okW and typeof(w) == "number", string.format("parallel=%s, workers=%s", tostring(p), tostring(w))
			end,
		},
	}
	local loadedCount = 0
	for _, spec in ipairs(specs) do
		local okReq, mod, reqErr = safeRequireModule(serverFolder, spec.name)
		if not okReq or type(mod) ~= "table" then
			table.insert(issues, spec.name .. " load error: " .. tostring(reqErr))
			serviceStatus[spec.name] = { ok = false, reason = tostring(reqErr) }
		else
			local missing: { string } = {}
			for _, mName in ipairs(spec.methods) do
				if type(mod[mName]) ~= "function" then table.insert(missing, mName) end
			end
			if #missing > 0 then
				table.insert(issues, spec.name .. " missing: " .. table.concat(missing, ", "))
				serviceStatus[spec.name] = { ok = false, missing = missing }
			else
				local pOk, pInfo = spec.probe(mod)
				serviceStatus[spec.name] = { ok = pOk, info = pInfo }
				if pOk then
					loadedCount += 1
				else
					table.insert(issues, spec.name .. " probe failed: " .. pInfo)
				end
			end
		end
	end
	metrics.loadedCount = loadedCount
	metrics.totalServices = #specs
	return makeResult("wave2_smoke", "Wave 2 Systems Smoke", issues, string.format("%d/%d Wave 2 services loaded & responsive", loadedCount, #specs), t0, metrics)
end

-- Check 6: T25-T28 Wave-2 UI Surface Readiness
local function runCheck6Wave2UiSurfaces(serverFolder: Instance?, clientSnap: ClientSnapshot): CheckResult
	local t0 = os.clock()
	local issues: { string } = {}
	local metrics: { [string]: any } = {}
	local surfaceMap = {
		{
			tag = "T25",
			name = "SparringRingChallengeAndDuelHUD",
			svc = "SparringAndPresetsService",
			fn = "handleSparringAction",
		},
		{ tag = "T26", name = "BuildPresetsQuickSwapStrip", svc = "SparringAndPresetsService", fn = "loadBuildPreset" },
		{
			tag = "T27",
			name = "HarborCargoAndRiddleScrollHUD",
			svc = "NavalCargoAndScrollService",
			fn = "getActiveCargo",
		},
		{
			tag = "T28",
			name = "MoveAwakeningTrialAndHeldPodPrompt",
			svc = "HerbPodAndAwakeningService",
			fn = "getHeldPod",
		},
	}
	for _, spec in ipairs(surfaceMap) do
		local okReq, mod = safeRequireModule(serverFolder, spec.svc)
		local okFn = okReq and type(mod) == "table" and type(mod[spec.fn]) == "function"
		metrics[spec.tag] = { surface = spec.name, backendReady = okFn }
		if not okFn then table.insert(issues, string.format("%s missing %s.%s", spec.tag, spec.svc, spec.fn)) end
	end
	local clientWave2 = tonumber(clientSnap.wave2ClientCount) or 0
	metrics.wave2ClientCount = clientWave2
	if clientWave2 < 3 then table.insert(issues, string.format("Wave-2 client modules=%d(<3)", clientWave2)) end
	return makeResult("wave2_ui_surfaces", "T25-T28 Wave-2 UI Ready", issues, string.format("4/4 T25-T28 backends + %d Wave-2 client modules ready", clientWave2), t0, metrics)
end

-- Check 7: Boss Matte Amber (ParryWindow) / Crimson (GuardBreak) Ground Telegraphs
local function runCheck7BossTelegraphs(serverFolder: Instance?, clientSnap: ClientSnapshot): CheckResult
	local t0 = os.clock()
	local issues: { string } = {}
	local okAi, aiMod, aiErr = safeRequireModule(serverFolder, "EnemyAIServer")
	if not okAi or type(aiMod) ~= "table" then table.insert(issues, "EnemyAIServer unavailable: " .. tostring(aiErr)) end
	local hasVfx = clientSnap.hasVfxTelegraphs == true
	local amberOk, crimsonOk = clientSnap.vfxAmberMatteOk == true, clientSnap.vfxCrimsonMatteOk == true
	if not hasVfx then table.insert(issues, string.format("VfxController telegraphs invalid (amber=%s, crimson=%s)", tostring(amberOk), tostring(crimsonOk))) end
	return makeResult("boss_telegraphs", "Boss Amber/Crimson Cues", issues, "ParryWindow(AmberRing) + GuardBreak(CrimsonWedge) matte PBR ready", t0, {
		enemyAiLoaded = okAi,
		hasVfxTelegraphs = hasVfx,
		amberMatteOk = amberOk,
		crimsonMatteOk = crimsonOk,
		markers = { "ParryWindow", "GuardBreak" },
		shapes = { "AmberRing", "CrimsonWedge" },
	})
end

-- Check 8: 21-Beast Morph Joint & HipHeight Retarget Verification
local function runCheck8BeastMorphRetargets(serverFolder: Instance?, clientSnap: ClientSnapshot): CheckResult
	local t0 = os.clock()
	local issues: { string } = {}
	local metrics: { [string]: any } = {}
	local okBr, brMod, brErr = safeRequireModule(serverFolder, "BeastRigBuilder")
	if not okBr or type(brMod) ~= "table" or type(brMod.verifyAllMorphJointRetargets) ~= "function" then
		table.insert(issues, "BeastRigBuilder.verifyAllMorphJointRetargets unavailable: " .. tostring(brErr))
	else
		local okAudit, resAudit = pcall(brMod.verifyAllMorphJointRetargets)
		if not okAudit or type(resAudit) ~= "table" then
			table.insert(issues, "verifyAllMorphJointRetargets errored: " .. tostring(resAudit))
		else
			local total, passedCnt = tonumber(resAudit.total) or 0, tonumber(resAudit.passed) or 0
			local failedList = if type(resAudit.failed) == "table" then resAudit.failed else {}
			metrics.total, metrics.passed, metrics.failedCount = total, passedCnt, #failedList
			metrics.hipHeightBounds = resAudit.hipHeightBounds
			if total ~= 21 or passedCnt ~= 21 or #failedList > 0 then table.insert(issues, string.format("morphs=%d/%d (failed=%d)", passedCnt, total, #failedList)) end
		end
	end
	local clipTotal, clipPassed = tonumber(clientSnap.beastClipTotal) or 0, tonumber(clientSnap.beastClipPassed) or 0
	metrics.clientBeastClipPassed, metrics.clientBeastClipTotal = clipPassed, clipTotal
	if clipTotal > 0 and clipPassed < clipTotal then table.insert(issues, string.format("clientBeastClips=%d/%d", clipPassed, clipTotal)) end
	return makeResult("beast_morph_retargets", "21-Beast Morph Retargets", issues, string.format("21/21 morph joints & HipHeight verified (clips=%d/%d)", clipPassed, clipTotal), t0, metrics)
end

-- Check 9: BootScreen 4.5s PreloadAsync Watchdog Readiness
local function runCheck9BootWatchdog(clientSnap: ClientSnapshot): CheckResult
	local t0 = os.clock()
	local issues: { string } = {}
	local hasServerBoot = ReplicatedFirst:FindFirstChild("BootScreen") ~= nil
	local hasClientBoot = clientSnap.hasBootScreen == true
	local remotesFolder = ReplicatedStorage:FindFirstChild("TarosRemotes")
	local hasBootAction = remotesFolder ~= nil and remotesFolder:FindFirstChild("BootAction") ~= nil
	local worldReady = Workspace:GetAttribute("WorldReady") == true
	if not hasServerBoot and not hasClientBoot then table.insert(issues, "ReplicatedFirst.BootScreen missing") end
	if not hasBootAction then table.insert(issues, "TarosRemotes.BootAction missing") end
	if not worldReady then table.insert(issues, "WorldReady~=true after boot") end
	return makeResult("boot_watchdog", "BootScreen 4.5s Watchdog", issues, "BootScreen + BootAction + WorldReady=true (4.5s PreloadAsync watchdog target)", t0, {
		hasServerBoot = hasServerBoot,
		hasClientBoot = hasClientBoot,
		hasBootAction = hasBootAction,
		worldReady = worldReady,
		expectedTimeoutSec = 4.5,
	})
end

local function buildFrameBudgetNote(clientSnap: ClientSnapshot): string
	local fps, emaMs, targetMs = tonumber(clientSnap.fps) or 0, tonumber(clientSnap.emaFrameMs) or 0, tonumber(clientSnap.targetFrameMs) or 28.0
	local tier = tostring(clientSnap.qualityTier or "Unknown")
	local vpW, vpH = tonumber(clientSnap.viewportWidth) or 0, tonumber(clientSnap.viewportHeight) or 0
	local emu = if clientSnap.isMobileEmulator then "mobile-emu" else "desktop"
	if fps <= 0 and emaMs <= 0 then return string.format("client frame telemetry unavailable (target <= %.1fms)", targetMs) end
	local budgetState = if emaMs <= targetMs then "within budget" else "over budget"
	return string.format("%.1f FPS | %.2fms EMA (target <= %.1fms, %s) | Tier=%s | %dx%d %s", fps, emaMs, targetMs, budgetState, tier, math.floor(vpW), math.floor(vpH), emu)
end

local function sanitizeClientSnapshot(raw: any): ClientSnapshot
	if type(raw) ~= "table" then return {} end
	return {
		viewportWidth = tonumber(raw.viewportWidth),
		viewportHeight = tonumber(raw.viewportHeight),
		isMobileEmulator = raw.isMobileEmulator == true,
		fps = tonumber(raw.fps),
		emaFrameMs = tonumber(raw.emaFrameMs),
		targetFrameMs = tonumber(raw.targetFrameMs),
		qualityTier = if type(raw.qualityTier) == "string" then string.sub(raw.qualityTier, 1, 24) else nil,
		vfxScale = tonumber(raw.vfxScale),
		shipCullDist = tonumber(raw.shipCullDist),
		clientAudioPlayers = tonumber(raw.clientAudioPlayers),
		clientAudioEmitters = tonumber(raw.clientAudioEmitters),
		clientLegacySounds = tonumber(raw.clientLegacySounds),
		clientNeonParts = tonumber(raw.clientNeonParts),
		clientBadTextStroke = tonumber(raw.clientBadTextStroke),
		hasThermalGovernor = raw.hasThermalGovernor == true,
		hasVfxTelegraphs = raw.hasVfxTelegraphs == true,
		vfxAmberMatteOk = raw.vfxAmberMatteOk == true,
		vfxCrimsonMatteOk = raw.vfxCrimsonMatteOk == true,
		beastClipPassed = tonumber(raw.beastClipPassed),
		beastClipTotal = tonumber(raw.beastClipTotal),
		hasBootScreen = raw.hasBootScreen == true,
		wave2ClientCount = tonumber(raw.wave2ClientCount),
		hasCombatCamera = raw.hasCombatCamera == true,
		hasSpatialAudioPool = raw.hasSpatialAudioPool == true,
		hasThreatArcHud = raw.hasThreatArcHud == true,
		hasIslandDressing = raw.hasIslandDressing == true,
		hasLightingCalib = raw.hasLightingCalib == true,
		hasTarosStyleSheet = raw.hasTarosStyleSheet == true,
		smallTapTargetCount = tonumber(raw.smallTapTargetCount),
		badScreenInsetsCount = tonumber(raw.badScreenInsetsCount),
		ambientCitizenCount = tonumber(raw.ambientCitizenCount),
		audioPoolSheetCount = tonumber(raw.audioPoolSheetCount),
	}
end

local function runSoakSequence(player: Player, clientSnap: ClientSnapshot)
	local seqStart = os.clock()
	local serverFolder = ServerScriptService:FindFirstChild("Server")
	local sharedFolder = ReplicatedStorage:FindFirstChild("Shared")
	local checks: { CheckResult } = {}
	local passedCount, failedCount = 0, 0

	local runners = {
		{ id = "world_streaming", name = "World & Streaming", fn = function() return runCheck1WorldAndStreaming(serverFolder, sharedFolder) end },
		{ id = "sea_map_boards", name = "Sea Map Boards & Waypoint", fn = function() return runCheck2SeaMapBoards(serverFolder) end },
		{ id = "audio_pbr_matte", name = "Audio, PBR & Matte Guardrails", fn = function() return runCheck3AudioPbrMatte(clientSnap) end },
		{ id = "route_teleport", name = "Character Route Teleport", fn = function() return runCheck4RouteTeleport(player, serverFolder, sharedFolder) end },
		{ id = "wave2_smoke", name = "Wave 2 Systems Smoke", fn = function() return runCheck5Wave2Smoke(serverFolder) end },
		{ id = "wave2_ui_surfaces", name = "T25-T28 Wave-2 UI Ready", fn = function() return runCheck6Wave2UiSurfaces(serverFolder, clientSnap) end },
		{ id = "boss_telegraphs", name = "Boss Amber/Crimson Cues", fn = function() return runCheck7BossTelegraphs(serverFolder, clientSnap) end },
		{ id = "beast_morph_retargets", name = "21-Beast Morph Retargets", fn = function() return runCheck8BeastMorphRetargets(serverFolder, clientSnap) end },
		{ id = "boot_watchdog", name = "BootScreen 4.5s Watchdog", fn = function() return runCheck9BootWatchdog(clientSnap) end },
		{ id = "poisson_density_and_plinths", name = "Poisson Density & Plinths", fn = function() return StudioSoakVisualChecks.runCheck10PoissonDensityAndPlinths(serverFolder, sharedFolder, clientSnap) end },
		{ id = "rogue_lighting_and_caves", name = "Rogue Lighting & Caves", fn = function() return StudioSoakVisualChecks.runCheck11RogueLightingAndCaves(serverFolder, sharedFolder, clientSnap) end },
		{
			id = "crowd_director_and_actors",
			name = "Crowd Director & Actors",
			fn = function() return StudioSoakVisualChecks.runCheck12CrowdDirectorAndActors(serverFolder, sharedFolder) end,
		},
		{
			id = "camera_audio_and_aju",
			name = "Camera, Audio & AJU",
			fn = function() return StudioSoakVisualChecks.runCheck13CameraAudioAndAju(serverFolder, sharedFolder, clientSnap) end,
		},
		{
			id = "mobile_800x360_hud_check",
			name = "Mobile 800x360 HUD",
			fn = function() return StudioSoakVisualChecks.runCheck14Mobile800x360HudCheck(clientSnap) end,
		},
	}

	for idx, entry in ipairs(runners) do
		emitProgress(player, idx, entry.id, entry.name, "running", "Running...")
		local ok, resOrErr = pcall(entry.fn)
		local res: CheckResult
		if ok and type(resOrErr) == "table" then
			res = resOrErr :: CheckResult
		else
			res = {
				id = entry.id,
				name = entry.name,
				passed = false,
				detail = "Exception: " .. tostring(resOrErr),
				durationSec = 0,
				metrics = {},
			}
		end
		table.insert(checks, res)
		if res.passed then
			passedCount += 1
		else
			failedCount += 1
		end
		emitProgress(player, idx, res.id, res.name, if res.passed then "pass" else "fail", res.detail)
	end

	local report = {
		tag = "STUDIO_SOAK_RESULT",
		overall = if failedCount == 0 then "PASS" else "FAIL",
		passed = passedCount,
		failed = failedCount,
		totalChecks = #checks,
		durationSec = math.floor((os.clock() - seqStart) * 1000) / 1000,
		targetSeaId = tonumber(Workspace:GetAttribute("TargetSeaId")) or 1,
		streamingEnabled = Workspace.StreamingEnabled,
		avgFrameBudgetNote = buildFrameBudgetNote(clientSnap),
		clientSnapshot = clientSnap,
		checks = checks,
	}
	local okJson, jsonText = pcall(function() return HttpService:JSONEncode(report) end)
	if okJson then
		print("[STUDIO_SOAK_RESULT] " .. jsonText)
	else
		warn("[STUDIO_SOAK_RESULT] JSONEncode failed: " .. tostring(jsonText))
	end
	pcall(function() soakRemote:FireClient(player, { kind = "result", report = report }) end)
end

soakRemote.OnServerEvent:Connect(function(player: Player, payload: any)
	if not RunService:IsStudio() or Workspace:GetAttribute("DevTestingMode") ~= true then return end
	if type(payload) ~= "table" then return end
	-- Studio-only TargetSeaId (1/2/3) hot-reload switcher
	if payload.action == "setSea" then
		if isRunning then return end
		local seaId = math.floor(tonumber(payload.targetSeaId) or 1)
		if seaId < 1 or seaId > 3 then return end
		isRunning = true
		Workspace:SetAttribute("TargetSeaId", seaId)
		local serverFolder, sharedFolder = ServerScriptService:FindFirstChild("Server"), ReplicatedStorage:FindFirstChild("Shared")
		local okWb, wb = safeRequireModule(serverFolder, "WorldBuilder")
		local reloaded = okWb and type(wb) == "table" and type(wb.build) == "function" and pcall(wb.build, seaId)
		local character, hubId = player.Character, if seaId == 1 then "tarot_sanctuary" else string.format("Sea%d_00", seaId)
		if character and character.Parent then
			local _, Islands = safeRequireModule(sharedFolder, "Islands")
			local okG, guardMod = safeRequireModule(serverFolder, "SpawnStreamGuard")
			local hubCF = getIslandStopCFrame(Workspace:FindFirstChild("TarosWorld"), Islands, 0, hubId)
			if okG and type(guardMod) == "table" and type(guardMod.safeSpawnCharacter) == "function" and hubCF then pcall(guardMod.safeSpawnCharacter, player, character, hubCF) end
		end
		isRunning = false
		pcall(function() soakRemote:FireClient(player, { kind = "seaChanged", targetSeaId = seaId, hotReloaded = reloaded, islandsBuilt = tonumber(Workspace:GetAttribute("WorldIslandsBuilt")) or 0 }) end)
		return
	end
	if payload.action ~= "run" then return end
	local now = os.clock()
	if isRunning or (now - lastRunAt) < 1.0 then
		pcall(function()
			soakRemote:FireClient(player, {
				kind = "busy",
				detail = if isRunning then "Soak sequence already running..." else "Please wait a moment before re-running.",
			})
		end)
		return
	end
	isRunning = true
	lastRunAt = now
	local clientSnap = sanitizeClientSnapshot(payload.client)
	task.spawn(function()
		local ok, err = pcall(runSoakSequence, player, clientSnap)
		if not ok then
			warn("[STUDIO_SOAK_RESULT] Fatal soak runner error: " .. tostring(err))
			pcall(function() soakRemote:FireClient(player, { kind = "error", detail = tostring(err) }) end)
		end
		isRunning = false
	end)
end)

print("[StudioSoakRunner] Ready (14 checks, Studio + DevTestingMode=true). Remote: ReplicatedStorage/" .. REMOTE_NAME)
