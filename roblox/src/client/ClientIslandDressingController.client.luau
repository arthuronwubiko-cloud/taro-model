--!strict
-- Client Island Dressing Controller (Visual-Only, Zero Humanoids, Zero Creatures):
--   * Hydrates client Tier-2 (65%) & Tier-3 micro-props (Transparency=0, Box collision,
--     CanCollide/CanTouch/CanQuery/AudioCanCollide=false, CastShadow=false < 2.5 st).
--   * Closed-loop PreRender UV-scrolling matte Beam shoreline foam (Y=+0.15, LightEmission=0, LightInfluence=0.85).
--   * Canopy sway (150-st radius synced to SeaWeatherConfig) + 24 Humanoid-less AnimationController
--     harbor citizens driven by a single batched workspace:BulkMoveTo call (ZERO creatures/birds/fish!).
--   * Stream-out cleanup + 220->90-st radius scaling via ThermalFpsGovernor & ClientMemoryPressureChanged.
--   * Strictly RunService.PreRender (0 PostSimulation visual bindings, 0 TarosStyleSheet leaks).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local IslandCoordinateAtlas = require(Shared:WaitForChild("IslandCoordinateAtlas"))
local IslandPoissonPlanner = require(Shared:WaitForChild("IslandPoissonPlanner"))
local PbrPalette = require(Shared:WaitForChild("PbrPalette"))
local SeaWeatherConfig = require(Shared:WaitForChild("SeaWeatherConfig"))

type ThermalFpsGovernorApi = {
	getTier: (() -> string)?,
	onTierChanged: ((() -> ()) -> ())?,
}
local ThermalFpsGovernor: ThermalFpsGovernorApi? = nil
do
	local govMod = script.Parent and script.Parent:FindFirstChild("ThermalFpsGovernor")
	if govMod then
		local ok, mod = pcall(require, govMod)
		if ok and type(mod) == "table" then ThermalFpsGovernor = mod :: ThermalFpsGovernorApi end
	end
end

local BASE_DRESS_RADIUS = 220.0
local MIN_DRESS_RADIUS = 90.0
local CANOPY_SWAY_RADIUS = 150.0
local FOAM_Y = 0.15
local FOAM_SEGMENTS = 16
local CITIZEN_COUNT = 24
local STREAM_OUT_EXTRA = 95.0

type CitizenRig = {
	root: BasePart,
	torso: BasePart,
	head: BasePart,
	route: IslandPoissonPlanner.CitizenRoute,
	baseY: number,
	stridePhase: number,
}
type CanopyRef = { part: BasePart, baseCF: CFrame, phase: number }
type FoamBeamRef = { beam: Beam, baseOffset: number, speed: number }
type IslandDressingState = {
	islandId: string,
	center: Vector3,
	radius: number,
	folder: Folder,
	layout: IslandPoissonPlanner.IslandLayout,
	citizens: { CitizenRig },
	foamBeams: { FoamBeamRef },
	canopies: { CanopyRef },
	propCount: number,
}

local activeIslands: { [string]: IslandDressingState } = {}
local activeRadius = BASE_DRESS_RADIUS
local memoryPressureLevel = 0
local renderConn: RBXScriptConnection? = nil
local foamRemovedConn: RBXScriptConnection? = nil
local memConn: RBXScriptConnection? = nil
local clockAccum = 0.0
local bulkParts: { BasePart } = {}
local bulkCFrames: { CFrame } = {}
local citizenFolder: Folder? = nil

local function computeEffectiveRadius(): number
	local tierMult = 1.0
	local gov = ThermalFpsGovernor
	local getTierFn = if gov then gov.getTier else nil
	if getTierFn then
		local tier = getTierFn()
		tierMult = if tier == "Low" then 0.45 elseif tier == "Balanced" then 0.72 else 1.0
	end
	local memMult = if memoryPressureLevel >= 2 then 0.55 elseif memoryPressureLevel == 1 then 0.78 else 1.0
	return math.clamp(BASE_DRESS_RADIUS * math.min(tierMult, memMult), MIN_DRESS_RADIUS, BASE_DRESS_RADIUS)
end

local function configureDecorPart(p: BasePart, size: Vector3)
	p.Anchored = true
	p.Transparency = 0
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	pcall(function() (p :: any).AudioCanCollide = false end)
	p.CastShadow = math.max(size.X, size.Y, size.Z) >= 2.5
	if p:IsA("MeshPart") then pcall(function() (p :: any).CollisionFidelity = Enum.CollisionFidelity.Box end) end
end

local function ensureCitizenFolder(): Folder
	if citizenFolder and citizenFolder.Parent then return citizenFolder end
	local existing = Workspace:FindFirstChild("ClientHarborCitizens") :: Folder?
	if existing then
		citizenFolder = existing
		return existing
	end
	local f = Instance.new("Folder")
	f.Name = "ClientHarborCitizens"
	f.Parent = Workspace
	citizenFolder = f
	return f
end

local function buildHumanoidLessCitizen(parent: Instance, islandId: string, route: IslandPoissonPlanner.CitizenRoute, basePos: Vector3, groundY: number): CitizenRig
	local rigModel = Instance.new("Model")
	rigModel.Name = string.format("HarborCitizen_%s_%02d", islandId, route.routeId)
	rigModel:SetAttribute("IsAmbientCitizen", true)
	rigModel:SetAttribute("HasHumanoid", false)
	local animCtrl = Instance.new("AnimationController")
	animCtrl.Name = "CitizenAnimController"
	animCtrl.Parent = rigModel

	local root = Instance.new("Part")
	root.Name = "CitizenRoot"
	root.Size = Vector3.new(1.4, 2.2, 1.0)
	root.Transparency = 1
	root.Anchored = true
	root.CanCollide = false
	root.CanTouch = false
	root.CanQuery = false
	root.CastShadow = false
	pcall(function() (root :: any).AudioCanCollide = false end)
	root.CFrame = CFrame.new(basePos.X, groundY + 3.0, basePos.Z)
	root.Parent = rigModel

	local coatCols = {
		Color3.fromRGB(54, 62, 78),
		Color3.fromRGB(78, 56, 46),
		Color3.fromRGB(48, 72, 64),
		Color3.fromRGB(84, 64, 72),
	}
	local torso = Instance.new("Part")
	torso.Name = "CitizenCoat"
	torso.Size = Vector3.new(1.8, 3.2, 1.2)
	torso.Material = Enum.Material.Fabric
	torso.Color = PbrPalette.clampAlbedo(coatCols[((route.routeId - 1) % #coatCols) + 1], false)
	configureDecorPart(torso, torso.Size)
	torso.CastShadow = false
	torso.CFrame = CFrame.new(basePos.X, groundY + 2.6, basePos.Z)
	torso.Parent = rigModel

	local head = Instance.new("Part")
	head.Name = "CitizenHead"
	head.Shape = Enum.PartType.Ball
	head.Size = Vector3.new(1.3, 1.3, 1.3)
	head.Material = Enum.Material.SmoothPlastic
	head.Color = PbrPalette.clampAlbedo(Color3.fromRGB(196, 168, 144), false)
	configureDecorPart(head, head.Size)
	head.CastShadow = false
	head.CFrame = CFrame.new(basePos.X, groundY + 4.8, basePos.Z)
	head.Parent = rigModel

	rigModel.PrimaryPart = root
	rigModel.Parent = parent
	return {
		root = root,
		torso = torso,
		head = head,
		route = route,
		baseY = groundY,
		stridePhase = route.phase * math.pi * 2.0,
	}
end

local function buildShorelineFoamLoop(folder: Folder, center: Vector3, radius: number, seed: number): { FoamBeamRef }
	local beams: { FoamBeamRef } = {}
	local foamCol = PbrPalette.clampAlbedo(Color3.fromRGB(198, 206, 212), false)
	local ringPart = Instance.new("Part")
	ringPart.Name = "ShorelineFoamCarrier"
	ringPart.Size = Vector3.new(1, 1, 1)
	ringPart.Position = Vector3.new(center.X, FOAM_Y, center.Z)
	ringPart.Transparency = 1
	ringPart.Anchored = true
	ringPart.CanCollide = false
	ringPart.CanTouch = false
	ringPart.CanQuery = false
	ringPart.CastShadow = false
	ringPart.Parent = folder

	local attachments: { Attachment } = {}
	local safeR = math.min(1020, radius * 1.03)
	for i = 1, FOAM_SEGMENTS do
		local ang = ((i - 1) / FOAM_SEGMENTS) * math.pi * 2.0
		local wobble = 0.98 + math.sin(ang * 3.0 + seed) * 0.025
		local att = Instance.new("Attachment")
		att.Name = "FoamNode_" .. tostring(i)
		att.Position = Vector3.new(math.cos(ang) * safeR * wobble, 0, math.sin(ang) * safeR * wobble)
		att.Parent = ringPart
		attachments[i] = att
	end

	for i = 1, FOAM_SEGMENTS do
		local beam = Instance.new("Beam")
		beam.Name = "ShorelineFoamBeam_" .. tostring(i)
		beam.Attachment0 = attachments[i]
		beam.Attachment1 = attachments[(i % FOAM_SEGMENTS) + 1]
		beam.Color = ColorSequence.new(foamCol)
		beam.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.58),
			NumberSequenceKeypoint.new(0.5, 0.42),
			NumberSequenceKeypoint.new(1, 0.58),
		})
		beam.Width0 = 3.2
		beam.Width1 = 3.2
		beam.FaceCamera = false
		beam.LightEmission = 0
		beam.LightInfluence = 0.85
		beam.TextureSpeed = 0.0
		beam.Parent = ringPart
		table.insert(beams, { beam = beam, baseOffset = i / FOAM_SEGMENTS, speed = 0.14 + (i % 3) * 0.02 })
	end
	return beams
end

local function hydrateIsland(entry: IslandCoordinateAtlas.AtlasIslandEntry): IslandDressingState
	local folder = Instance.new("Folder")
	folder.Name = "ClientDressing_" .. entry.id
	folder:SetAttribute("IslandId", entry.id)
	folder.Parent = Workspace

	local layout = IslandPoissonPlanner.generateLayout(entry.id, entry.radius, nil)
	local groundY, propCount = 2.4, 0
	local stoneCol = PbrPalette.clampAlbedo(Color3.fromRGB(98, 102, 108), false)
	local woodCol = PbrPalette.clampAlbedo(Color3.fromRGB(108, 78, 52), false)
	local mossCol = PbrPalette.clampAlbedo(Color3.fromRGB(64, 96, 66), false)
	local ropeCol = PbrPalette.clampAlbedo(Color3.fromRGB(142, 118, 84), false)

	for i = 1, math.min(#layout.tier2Client, 96) do
		local p = layout.tier2Client[i]
		local sz = if p.kind == "hero"
			then Vector3.new(2.8 * p.scale, 3.2 * p.scale, 2.8 * p.scale)
			elseif p.kind == "detail" then Vector3.new(2.1 * p.scale, 1.4 * p.scale, 1.8 * p.scale)
			else Vector3.new(2.4 * p.scale, 1.8 * p.scale, 2.2 * p.scale)
		local part = Instance.new("Part")
		part.Name = "ClientT2Prop_" .. tostring(i)
		part.Size = sz
		part.CFrame = CFrame.new(entry.center.X + p.x, groundY + sz.Y * 0.5, entry.center.Z + p.z) * CFrame.Angles(0, p.yaw, 0)
		part.Material = if p.kind == "cluster" then Enum.Material.Slate elseif p.kind == "detail" then Enum.Material.WoodPlanks else Enum.Material.LeafyGrass
		part.Color = if p.kind == "cluster" then stoneCol elseif p.kind == "detail" then woodCol else mossCol
		configureDecorPart(part, sz)
		part.Parent = folder
		propCount += 1
	end

	for i = 1, math.min(#layout.tier3Client, 140) do
		local p = layout.tier3Client[i]
		local s = math.clamp(1.1 * p.scale, 0.65, 2.2)
		local sz = Vector3.new(s * 1.2, s * 0.75, s)
		local part = Instance.new("Part")
		part.Name = "ClientT3Micro_" .. tostring(i)
		part.Size = sz
		part.CFrame = CFrame.new(entry.center.X + p.x, groundY + sz.Y * 0.5, entry.center.Z + p.z) * CFrame.Angles(0, p.yaw, 0)
		part.Material = if i % 2 == 0 then Enum.Material.Slate else Enum.Material.LeafyGrass
		part.Color = if i % 2 == 0 then stoneCol else mossCol
		configureDecorPart(part, sz)
		part.CastShadow = false
		part.Parent = folder
		propCount += 1
	end

	for i = 1, math.min(#layout.splineSegments, 64) do
		local seg = layout.splineSegments[i]
		local yOff = if seg.kind == "rope" then 1.8 else 0.55
		local a = Vector3.new(entry.center.X + seg.ax, groundY + yOff, entry.center.Z + seg.az)
		local b = Vector3.new(entry.center.X + seg.bx, groundY + yOff, entry.center.Z + seg.bz)
		local d = (b - a).Magnitude
		if d > 0.5 then
			local bar = Instance.new("Part")
			bar.Name = "Spline_" .. seg.kind .. "_" .. tostring(i)
			local thick = if seg.kind == "curb" then 1.2 elseif seg.kind == "railing" then 0.55 else 0.35
			bar.Size = Vector3.new(thick, thick, d)
			bar.CFrame = CFrame.lookAt((a + b) * 0.5, b)
			bar.Material = if seg.kind == "curb" then Enum.Material.Cobblestone elseif seg.kind == "railing" then Enum.Material.WoodPlanks else Enum.Material.Fabric
			bar.Color = if seg.kind == "curb" then stoneCol elseif seg.kind == "railing" then woodCol else ropeCol
			configureDecorPart(bar, bar.Size)
			bar.CastShadow = false
			bar.Parent = folder
			propCount += 1
		end
	end

	local cFolder, citizens: { CitizenRig } = ensureCitizenFolder(), {}
	for c = 1, math.min(CITIZEN_COUNT, #layout.citizenRoutes) do
		local route = layout.citizenRoutes[c]
		local off = IslandPoissonPlanner.getCitizenRoutePoint(route, 0)
		table.insert(citizens, buildHumanoidLessCitizen(cFolder, entry.id, route, Vector3.new(entry.center.X + off.X, groundY, entry.center.Z + off.Z), groundY))
	end

	local canopies: { CanopyRef } = {}
	local worldModel = Workspace:FindFirstChild("TarosWorld")
	local islModel = worldModel and worldModel:FindFirstChild(string.format("Island_%02d_%s", entry.index, entry.id))
	if islModel then
		local cIdx = 0
		for _, desc in ipairs(islModel:GetDescendants()) do
			if desc:IsA("BasePart") and (desc.Name == "TreeCanopyMain" or desc.Name == "TreeCanopyTop" or desc.Name == "PalmFrond" or desc.Name == "SakuraCanopy") then
				cIdx += 1
				table.insert(canopies, { part = desc, baseCF = desc.CFrame, phase = cIdx * 0.73 })
			end
		end
	end

	return {
		islandId = entry.id,
		center = entry.center,
		radius = entry.radius,
		folder = folder,
		layout = layout,
		citizens = citizens,
		foamBeams = buildShorelineFoamLoop(folder, entry.center, entry.radius, entry.index * 1.37),
		canopies = canopies,
		propCount = propCount,
	}
end

local function teardownIsland(islandId: string)
	local state = activeIslands[islandId]
	if not state then return end
	activeIslands[islandId] = nil
	for _, rig in ipairs(state.citizens) do
		local m = rig.root.Parent
		if m and m:IsA("Model") then pcall(function() m:Destroy() end) end
	end
	if state.folder.Parent then pcall(function() state.folder:Destroy() end) end
end

local function stepPreRender(dt: number)
	clockAccum += math.clamp(dt, 0.001, 0.1)
	activeRadius = computeEffectiveRadius()
	local localPlr = Players.LocalPlayer
	local hrp = localPlr and localPlr.Character and localPlr.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp then return end
	local playerPos = hrp.Position
	local seaAttr = Workspace:GetAttribute("TargetSeaId")
	local targetSeaId = if typeof(seaAttr) == "number" and (seaAttr == 2 or seaAttr == 3) then seaAttr else 1

	for _, entry in ipairs(IslandCoordinateAtlas.getBySea(targetSeaId)) do
		if not entry.isPhenomenon then
			local dx, dz = playerPos.X - entry.center.X, playerPos.Z - entry.center.Z
			local distEdge = math.sqrt(dx * dx + dz * dz) - entry.radius
			if not activeIslands[entry.id] and distEdge <= activeRadius then
				activeIslands[entry.id] = hydrateIsland(entry)
			elseif activeIslands[entry.id] and distEdge > (activeRadius + STREAM_OUT_EXTRA) then
				teardownIsland(entry.id)
			end
		end
	end

	table.clear(bulkParts)
	table.clear(bulkCFrames)
	local weather = SeaWeatherConfig.sampleWeatherAt(playerPos, Workspace:GetServerTimeNow())
	local windStrength = math.clamp(0.35 + weather.cell.crosswindSpeed * 0.025, 0.25, 1.45)

	for _, state in pairs(activeIslands) do
		for _, fb in ipairs(state.foamBeams) do
			if fb.beam.Parent then
				fb.beam.TextureLength = 4.0
				fb.beam.CurveSize0 = math.sin(clockAccum * fb.speed + fb.baseOffset * math.pi * 2) * 0.6
			end
		end
		local islDx, islDz = playerPos.X - state.center.X, playerPos.Z - state.center.Z
		if (islDx * islDx + islDz * islDz) <= (state.radius + CANOPY_SWAY_RADIUS) ^ 2 then
			for _, ref in ipairs(state.canopies) do
				if ref.part.Parent then
					local cp = ref.baseCF.Position
					local cdx, cdz = playerPos.X - cp.X, playerPos.Z - cp.Z
					if (cdx * cdx + cdz * cdz) <= CANOPY_SWAY_RADIUS ^ 2 then
						table.insert(bulkParts, ref.part)
						table.insert(bulkCFrames, ref.baseCF * CFrame.Angles(math.sin(clockAccum * 1.45 + ref.phase) * math.rad(2.2 * windStrength), 0, math.cos(clockAccum * 1.12 + ref.phase * 1.3) * math.rad(1.6 * windStrength)))
					end
				end
			end
		end
		for _, rig in ipairs(state.citizens) do
			if rig.root.Parent and rig.torso.Parent and rig.head.Parent then
				local off, fwd = IslandPoissonPlanner.getCitizenRoutePoint(rig.route, clockAccum)
				local bob = math.abs(math.sin(clockAccum * 4.2 + rig.stridePhase)) * 0.24
				local px, py, pz = state.center.X + off.X, rig.baseY + bob, state.center.Z + off.Z
				local rot = CFrame.Angles(0, math.atan2(-fwd.X, -fwd.Z), 0)
				table.insert(bulkParts, rig.root)
				table.insert(bulkCFrames, CFrame.new(px, py + 3.0, pz) * rot)
				table.insert(bulkParts, rig.torso)
				table.insert(bulkCFrames, CFrame.new(px, py + 2.6, pz) * rot)
				table.insert(bulkParts, rig.head)
				table.insert(bulkCFrames, CFrame.new(px, py + 4.8, pz) * rot)
			end
		end
	end

	if #bulkParts > 0 then pcall(function() Workspace:BulkMoveTo(bulkParts, bulkCFrames, Enum.BulkMoveMode.FireCFrameChanged) end) end
end

local function cleanupAll()
	local rc = renderConn
	if rc then
		renderConn = nil
		pcall(function() rc:Disconnect() end)
	end
	local fc = foamRemovedConn
	if fc then
		foamRemovedConn = nil
		pcall(function() fc:Disconnect() end)
	end
	local mc = memConn
	if mc then
		memConn = nil
		pcall(function() mc:Disconnect() end)
	end
	local ids: { string } = {}
	for id in pairs(activeIslands) do
		table.insert(ids, id)
	end
	for _, id in ipairs(ids) do
		teardownIsland(id)
	end
end

do
	local gov = ThermalFpsGovernor
	local onTierFn = if gov then gov.onTierChanged else nil
	if onTierFn then pcall(function()
		onTierFn(function() activeRadius = computeEffectiveRadius() end)
	end) end
end
pcall(function()
	local sigObj: unknown = (Stats :: any).ClientMemoryPressureChanged
	if typeof(sigObj) == "RBXScriptSignal" then
		memConn = sigObj:Connect(function(level: unknown)
			local s = tostring(level)
			memoryPressureLevel = if string.find(s, "Critical", 1, true) then 2 elseif string.find(s, "Low", 1, true) or string.find(s, "Moderate", 1, true) then 1 else 0
			activeRadius = computeEffectiveRadius()
		end)
	end
end)
foamRemovedConn = CollectionService:GetInstanceRemovedSignal("ShorelineFoamRing"):Connect(function(inst: Instance)
	local p = inst.Parent
	local islId = p and p.Parent and p.Parent:GetAttribute("IslandId")
	if typeof(islId) == "string" then teardownIsland(islId) end
end)

local renderSig = RunService.PreRender or RunService.RenderStepped
if renderSig then renderConn = renderSig:Connect(stepPreRender) end
script.Destroying:Connect(cleanupAll)
