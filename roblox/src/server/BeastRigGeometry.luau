--!strict
-- Beast Morph Geometry & 4 Anatomical Rig Family Builders
-- Extracted from BeastRigBuilder.luau so both modules stay strictly < 1,050 LOC.
-- 4 Anatomical Beast Families (covering all 21 core BEAST_PROFILES):
--   1. ColossalHumanoid    (2-group AnimIK foot-planting)
--   2. SerpentineSpline    (v750 Bone.Transform spine wave / BindToAnimation fallback)
--   3. DigitigradePredator (reverse-hock AnimIK step arcs)
--   4. WingedRaptor        (3-segment folding wing spars: Wing{L,R}1..3)
-- ZERO Neon, ZERO RGB > 217, ZERO branching-node terms.

local AssetService = game:GetService("AssetService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local PbrPalette = require(Shared:WaitForChild("PbrPalette"))

local FrozenMeshArchetypeCache: any = nil
do
	local ok, mod = pcall(function()
		local c = Shared:FindFirstChild("FrozenMeshArchetypeCache")
		return if c then require(c) else nil
	end)
	if ok then FrozenMeshArchetypeCache = mod end
end

export type BeastFamily = "ColossalHumanoid" | "SerpentineSpline" | "DigitigradePredator" | "WingedRaptor"
export type BeastSculptKind = "Horn" | "WingPlate" | "DorsalFin"

export type FamilyRigMetadata = {
	family: BeastFamily,
	familyScale: number,
	ikGroups: { string },
	footPlanting: boolean,
	usesSplineBones: boolean,
	boneDriver: string?,
	reverseHock: boolean,
	hockStepArcOffset: Vector3?,
	wingSegments: number,
	m1FloorExtendY: number,
	smartBoneMaxActors: number,
	smartBoneMaxSubsteps: number,
}

export type DorsalMountRig = {
	weldModel: Model,
	driverProxy: BasePart,
	passengerSockets: { BasePart },
	prompts: { ProximityPrompt },
}

type EditableMeshApi = {
	BatchAdd: ((self: EditableMeshApi, attr: unknown, values: unknown) -> { unknown }?)?,
	AddVertex: ((self: EditableMeshApi, pos: Vector3) -> unknown)?,
	AddTriangle: ((self: EditableMeshApi, a: unknown, b: unknown, c: unknown) -> unknown)?,
	Destroy: ((self: EditableMeshApi) -> ())?,
}

type AssetServiceGeomExt = {
	CreateEditableMesh: ((self: AssetServiceGeomExt) -> EditableMeshApi?)?,
	CreateDataModelContentAsync: ((self: AssetServiceGeomExt, em: unknown) -> unknown)?,
	CreateMeshPartAsync: ((self: AssetServiceGeomExt, content: unknown) -> unknown)?,
}

type ContentGeomExt = {
	fromObject: ((obj: unknown) -> unknown)?,
}

local BeastRigGeometry = {}

BeastRigGeometry.SMARTBONE2_CONFIG = {
	MAX_ACTORS = 4,
	MAX_SUBSTEPS = 8,
}
BeastRigGeometry.ARMOR_SHELL_OFFSETS = {
	min = 0.035,
	max = 0.105,
}
BeastRigGeometry.MAX_MOUNT_ALLIES = 4
BeastRigGeometry.MOUNT_COLLISION_GROUP = "BeastMountAlly"

BeastRigGeometry.BEAST_FAMILIES = {
	"ColossalHumanoid",
	"SerpentineSpline",
	"DigitigradePredator",
	"WingedRaptor",
} :: { BeastFamily }

BeastRigGeometry.FAMILY_BY_HERB_ID = {
	-- 1. Colossal Humanoids (3.20x, -7.6 st floor-extended M1 box, 2-group AnimIK foot-planting)
	golden_giant = "ColossalHumanoid",
	human = "ColossalHumanoid",
	turtle = "ColossalHumanoid",
	mole = "ColossalHumanoid",
	rhino = "ColossalHumanoid",
	elephant = "ColossalHumanoid",
	mammoth = "ColossalHumanoid",
	bison = "ColossalHumanoid",
	brachiosaurus = "ColossalHumanoid",
	-- 2. Serpentine Spline Flyers (3.60x, v750 Bone.Transform / BindToAnimation fallback)
	serpent = "SerpentineSpline",
	axolotl = "SerpentineSpline",
	blue_dragon = "SerpentineSpline",
	giraffe = "SerpentineSpline",
	-- 3. Digitigrade Predators (1.25x, reverse-hock AnimIK step arcs)
	rabbit = "DigitigradePredator",
	lion = "DigitigradePredator",
	leopard = "DigitigradePredator",
	allosaurus = "DigitigradePredator",
	-- 4. Winged Raptors (1.45x, 3-segment folding wing spars)
	falcon = "WingedRaptor",
	phoenix = "WingedRaptor",
	pteranodon = "WingedRaptor",
	hatching = "WingedRaptor",
} :: { [string]: BeastFamily }

local MATERIAL_TO_PRESET: { [Enum.Material]: string } = {
	[Enum.Material.Metal] = "TarosForgedSteel",
	[Enum.Material.Glass] = "TarosEmissiveCore",
	[Enum.Material.Fabric] = "TarosSailCanvas",
	[Enum.Material.Slate] = "TarosWeatheredSlate",
	[Enum.Material.WoodPlanks] = "TarosAgedTimber",
	[Enum.Material.Basalt] = "TarosVolcanicBasalt",
	[Enum.Material.Ice] = "TarosGlacierIce",
	[Enum.Material.Marble] = "TarosMarbleTemple",
	[Enum.Material.Brick] = "TarosVictorianBrick",
	[Enum.Material.Cobblestone] = "TarosCarvedStone",
	[Enum.Material.LeafyGrass] = "TarosBiomeLeaf",
	[Enum.Material.SmoothPlastic] = "TarosWarmPlaster",
}

local SCULPT_TO_CACHE_ID: { [BeastSculptKind]: string } = {
	Horn = "SculptHornPlate",
	WingPlate = "SculptWingSpar",
	DorsalFin = "SculptDorsalFin",
}

local editableBeastCache: { [BeastSculptKind]: BasePart? } = {}
local editableBeastAttempted: { [BeastSculptKind]: boolean } = {}

function BeastRigGeometry.getBeastFamily(herbId: string): BeastFamily return BeastRigGeometry.FAMILY_BY_HERB_ID[herbId] or "ColossalHumanoid" end

function BeastRigGeometry.getFamilyRigMetadata(family: BeastFamily): FamilyRigMetadata
	if family == "ColossalHumanoid" then
		return {
			family = family,
			familyScale = 3.20,
			ikGroups = { "LeftFootPlantIK", "RightFootPlantIK" },
			footPlanting = true,
			usesSplineBones = false,
			boneDriver = nil,
			reverseHock = false,
			hockStepArcOffset = nil,
			wingSegments = 0,
			m1FloorExtendY = -7.6,
			smartBoneMaxActors = BeastRigGeometry.SMARTBONE2_CONFIG.MAX_ACTORS,
			smartBoneMaxSubsteps = BeastRigGeometry.SMARTBONE2_CONFIG.MAX_SUBSTEPS,
		}
	elseif family == "SerpentineSpline" then
		return {
			family = family,
			familyScale = 3.60,
			ikGroups = {},
			footPlanting = false,
			usesSplineBones = true,
			boneDriver = "v750_BoneTransform_BindToAnimationFallback",
			reverseHock = false,
			hockStepArcOffset = nil,
			wingSegments = 0,
			m1FloorExtendY = -2.2,
			smartBoneMaxActors = BeastRigGeometry.SMARTBONE2_CONFIG.MAX_ACTORS,
			smartBoneMaxSubsteps = BeastRigGeometry.SMARTBONE2_CONFIG.MAX_SUBSTEPS,
		}
	elseif family == "DigitigradePredator" then
		return {
			family = family,
			familyScale = 1.25,
			ikGroups = { "LeftHockArcIK", "RightHockArcIK" },
			footPlanting = true,
			usesSplineBones = false,
			boneDriver = nil,
			reverseHock = true,
			hockStepArcOffset = Vector3.new(0, 0.42, 0.35),
			wingSegments = 0,
			m1FloorExtendY = -1.8,
			smartBoneMaxActors = BeastRigGeometry.SMARTBONE2_CONFIG.MAX_ACTORS,
			smartBoneMaxSubsteps = BeastRigGeometry.SMARTBONE2_CONFIG.MAX_SUBSTEPS,
		}
	else
		return {
			family = family,
			familyScale = 1.45,
			ikGroups = { "LeftTalonPlantIK", "RightTalonPlantIK" },
			footPlanting = false,
			usesSplineBones = false,
			boneDriver = nil,
			reverseHock = false,
			hockStepArcOffset = nil,
			wingSegments = 3,
			m1FloorExtendY = -2.0,
			smartBoneMaxActors = BeastRigGeometry.SMARTBONE2_CONFIG.MAX_ACTORS,
			smartBoneMaxSubsteps = BeastRigGeometry.SMARTBONE2_CONFIG.MAX_SUBSTEPS,
		}
	end
end

-- 4-Ally Middle-Man WeldModel Dorsal Saddle Mount (0 Seat / VehicleSeat instances!)
function BeastRigGeometry.buildDorsalMountWeldModel(beastChar: Model, anchorPart: BasePart, beastPlayer: Player?, scaleMult: number): DorsalMountRig
	local old = beastChar:FindFirstChild("TarosBeastMountWeldModel")
	if old then old:Destroy() end

	local weldModel = Instance.new("Model")
	weldModel.Name = "TarosBeastMountWeldModel"
	weldModel:SetAttribute("ZeroSeats", true)
	weldModel:SetAttribute("MaxMountAllies", BeastRigGeometry.MAX_MOUNT_ALLIES)
	weldModel:SetAttribute("SmartBoneMaxActors", BeastRigGeometry.SMARTBONE2_CONFIG.MAX_ACTORS)
	weldModel:SetAttribute("SmartBoneMaxSubsteps", BeastRigGeometry.SMARTBONE2_CONFIG.MAX_SUBSTEPS)

	local s = math.max(1.0, scaleMult)
	local driverProxy = Instance.new("Part")
	driverProxy.Name = "DriverProxyPart"
	driverProxy.Size = Vector3.new(1.8, 0.6, 2.8)
	driverProxy.Transparency = 1
	driverProxy.CanCollide = false
	driverProxy.CanQuery = false
	driverProxy.CanTouch = false
	driverProxy.Massless = true
	driverProxy.CastShadow = false
	driverProxy.CFrame = anchorPart.CFrame * CFrame.new(0, 1.35 * s, 0.55 * s)
	driverProxy.Parent = weldModel

	local proxyWeld = Instance.new("WeldConstraint")
	proxyWeld.Name = "DriverProxySaddleWeld"
	proxyWeld.Part0 = anchorPart
	proxyWeld.Part1 = driverProxy
	proxyWeld.Parent = driverProxy

	weldModel.PrimaryPart = driverProxy
	weldModel.Parent = beastChar

	if beastPlayer then pcall(function() driverProxy:SetNetworkOwner(beastPlayer) end) end

	local socketOffsets: { Vector3 } = {
		Vector3.new(-1.05 * s, 0.55, 0.35 * s),
		Vector3.new(1.05 * s, 0.55, 0.35 * s),
		Vector3.new(-1.15 * s, 0.45, 1.65 * s),
		Vector3.new(1.15 * s, 0.45, 1.65 * s),
	}
	local passengerSockets: { BasePart } = {}
	local prompts: { ProximityPrompt } = {}

	for idx = 1, BeastRigGeometry.MAX_MOUNT_ALLIES do
		local sock = Instance.new("Part")
		sock.Name = "PassengerSocket_" .. tostring(idx)
		sock.Size = Vector3.new(0.8, 0.4, 0.8)
		sock.Transparency = 1
		sock.CanCollide = false
		sock.CanQuery = false
		sock.CanTouch = false
		sock.Massless = true
		sock.CastShadow = false
		sock.CFrame = driverProxy.CFrame * CFrame.new(socketOffsets[idx])
		sock:SetAttribute("MountSocketIndex", idx)
		sock:SetAttribute("OccupiedByUserId", 0)
		sock.Parent = weldModel

		local sockWeld = Instance.new("WeldConstraint")
		sockWeld.Name = "PassengerSocketWeld_" .. tostring(idx)
		sockWeld.Part0 = driverProxy
		sockWeld.Part1 = sock
		sockWeld.Parent = sock

		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "MountSocketPrompt_" .. tostring(idx)
		prompt.ActionText = "Mount Dorsal Saddle"
		prompt.ObjectText = "Ally Saddle #" .. tostring(idx)
		prompt.KeyboardKeyCode = Enum.KeyCode.E
		prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
		prompt.HoldDuration = 0.15
		prompt.MaxActivationDistance = 12
		prompt.RequiresLineOfSight = false
		pcall(function() (prompt :: any).CollisionGroup = BeastRigGeometry.MOUNT_COLLISION_GROUP end)
		prompt:SetAttribute("MountSocketIndex", idx)
		prompt.Parent = sock

		table.insert(passengerSockets, sock)
		table.insert(prompts, prompt)
	end

	return {
		weldModel = weldModel,
		driverProxy = driverProxy,
		passengerSockets = passengerSockets,
		prompts = prompts,
	}
end

-- v750 Bone.Transform serpentine driver with BindToAnimation fallback
function BeastRigGeometry.updateSerpentineSpline(overlay: Model, phaseRad: number, ampDeg: number?): number
	local amp = math.rad(ampDeg or 18)
	local updated = 0
	pcall(function()
		local segs: { Instance } = {}
		for _, desc in ipairs(overlay:GetDescendants()) do
			if desc:GetAttribute("SerpentineBoneIndex") ~= nil then table.insert(segs, desc) end
		end
		table.sort(segs, function(a, b) return (a:GetAttribute("SerpentineBoneIndex") :: number) < (b:GetAttribute("SerpentineBoneIndex") :: number) end)
		local total = math.max(1, #segs)
		for i, seg in ipairs(segs) do
			local yaw = math.sin(phaseRad - i * 0.72) * amp * (0.55 + (i / total) * 0.65)
			local pitch = math.cos(phaseRad * 0.5 - i * 0.45) * amp * 0.22
			local cf = CFrame.Angles(pitch, yaw, 0)
			local bone = seg:FindFirstChildOfClass("Bone")
			if bone then
				bone.Transform = cf
				updated += 1
			else
				local motor = seg:FindFirstChildOfClass("Motor6D")
				if motor then
					local baseC0 = (motor:GetAttribute("BaseC0") :: CFrame?) or motor.C0
					motor.C0 = baseC0 * cf
					updated += 1
				end
			end
		end
	end)
	return updated
end

function BeastRigGeometry.createOverlayPart(parent: Instance, name: string, size: Vector3, color: Color3, material: Enum.Material, shape: Enum.PartType?, isWedge: boolean?): BasePart
	local p: BasePart
	if isWedge then
		p = Instance.new("WedgePart")
	else
		local bp = Instance.new("Part")
		if shape then bp.Shape = shape end
		p = bp
	end
	p.Name = name
	p.Size = size
	local safeMat = if PbrPalette.isSafeBasePartMaterial(material) then material else Enum.Material.Slate
	local presetName = MATERIAL_TO_PRESET[safeMat] or "TarosWarmPlaster"
	if not PbrPalette.applySurface(p, presetName, color) then
		p.Material = safeMat
		if safeMat == Enum.Material.Glass then
			p.Color = Color3.new(math.clamp(color.R, 0.04, 0.85), math.clamp(color.G, 0.04, 0.85), math.clamp(color.B, 0.04, 0.85))
			p.Transparency = 0.16
		else
			p.Color = PbrPalette.clampAlbedo(color, safeMat == Enum.Material.Metal)
		end
	end
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.Parent = parent
	return p
end

local function buildAndFreezeMeshPart(verts: { Vector3 }, tris: { { number } }): BasePart?
	local assetSvc = (AssetService :: unknown) :: AssetServiceGeomExt
	local createEmFn = assetSvc.CreateEditableMesh
	local createMpFn = assetSvc.CreateMeshPartAsync
	if type(createEmFn) ~= "function" or type(createMpFn) ~= "function" then return nil end

	local ok, meshPart = pcall(function(): BasePart?
		local em = createEmFn(assetSvc)
		if not em then return nil end
		local liveEm = em :: EditableMeshApi

		local vertIds: { unknown } = {}
		local batchFn = liveEm.BatchAdd
		local vBatchOk, vBatchRes = pcall(function(): { unknown }?
			local attrEnum = (Enum :: any).MeshAttribute
			if type(batchFn) == "function" and attrEnum and attrEnum.Vertex then return batchFn(liveEm, attrEnum.Vertex, verts) end
			return nil
		end)
		if vBatchOk and type(vBatchRes) == "table" and #vBatchRes == #verts then
			vertIds = vBatchRes
		else
			local addVertFn = liveEm.AddVertex
			if type(addVertFn) == "function" then
				for i = 1, #verts do
					vertIds[i] = addVertFn(liveEm, verts[i])
				end
			end
		end

		local faceTuples: { { unknown } } = {}
		for i = 1, #tris do
			local tri = tris[i]
			faceTuples[i] = { vertIds[tri[1]], vertIds[tri[2]], vertIds[tri[3]] }
		end
		local fBatchOk, fBatchRes = pcall(function(): { unknown }?
			local attrEnum = (Enum :: any).MeshAttribute
			if type(batchFn) == "function" and attrEnum and attrEnum.Face then return batchFn(liveEm, attrEnum.Face, faceTuples) end
			return nil
		end)
		if not (fBatchOk and type(fBatchRes) == "table" and #fBatchRes == #faceTuples) then
			local addTriFn = liveEm.AddTriangle
			if type(addTriFn) == "function" then
				for i = 1, #faceTuples do
					local ft = faceTuples[i]
					addTriFn(liveEm, ft[1], ft[2], ft[3])
				end
			end
		end

		local contentObj: unknown = nil
		local freezeFn = assetSvc.CreateDataModelContentAsync
		if type(freezeFn) == "function" then
			local freezeOk, frozen = pcall(freezeFn, assetSvc, liveEm)
			if freezeOk and frozen ~= nil then contentObj = frozen end
		end
		if contentObj == nil then
			local contentApi = (Content :: unknown) :: ContentGeomExt?
			local fromObjFn = if contentApi then contentApi.fromObject else nil
			if type(fromObjFn) == "function" then
				local cOk, cRes = pcall(fromObjFn, liveEm)
				if cOk and cRes ~= nil then contentObj = cRes end
			end
		end

		local mp: BasePart? = nil
		if contentObj ~= nil then
			local mpOk, built = pcall(createMpFn, assetSvc, contentObj)
			if mpOk and typeof(built) == "Instance" and (built :: Instance):IsA("BasePart") then mp = built :: BasePart end
		end

		local destroyFn = liveEm.Destroy
		if type(destroyFn) == "function" then pcall(destroyFn, liveEm) end
		return mp
	end)
	return if ok then meshPart else nil
end

function BeastRigGeometry.resetEditableCache()
	table.clear(editableBeastCache)
	table.clear(editableBeastAttempted)
end

local function isEditableMeshBudgetAvailable(): boolean
	local assetSvc = (AssetService :: unknown) :: AssetServiceGeomExt
	local createEmFn = assetSvc.CreateEditableMesh
	if type(createEmFn) ~= "function" then return false end
	local ok, available = pcall(function(): boolean
		local probe = createEmFn(assetSvc)
		if not probe then return false end
		local destroyFn = probe.Destroy
		if type(destroyFn) == "function" then pcall(destroyFn, probe) end
		return true
	end)
	return ok and available == true
end

local function getEditableBeastTemplate(kind: BeastSculptKind): BasePart?
	if editableBeastAttempted[kind] then return editableBeastCache[kind] end
	editableBeastAttempted[kind] = true
	if not isEditableMeshBudgetAvailable() then
		editableBeastCache[kind] = nil
		return nil
	end
	if FrozenMeshArchetypeCache and type(FrozenMeshArchetypeCache.getOrBake) == "function" then
		local cacheId = SCULPT_TO_CACHE_ID[kind]
		local ok, tmpl = pcall(function() return FrozenMeshArchetypeCache.getOrBake(cacheId) end)
		if ok and tmpl and tmpl:IsA("BasePart") and tmpl:GetAttribute("FrozenFallback") ~= true then
			editableBeastCache[kind] = tmpl
			return tmpl
		end
	end

	local mp: BasePart? = nil
	if kind == "Horn" then
		mp = buildAndFreezeMeshPart({
			Vector3.new(-0.5, -0.5, -0.5),
			Vector3.new(0.5, -0.5, -0.5),
			Vector3.new(0.5, -0.5, 0.5),
			Vector3.new(-0.5, -0.5, 0.5),
			Vector3.new(0.0, 0.5, -0.22),
		}, {
			{ 1, 2, 5 },
			{ 2, 3, 5 },
			{ 3, 4, 5 },
			{ 4, 1, 5 },
			{ 1, 3, 2 },
			{ 1, 4, 3 },
		})
	elseif kind == "WingPlate" then
		mp = buildAndFreezeMeshPart({
			Vector3.new(-0.5, 0.15, -0.35),
			Vector3.new(-0.5, -0.15, 0.35),
			Vector3.new(0.05, 0.28, -0.5),
			Vector3.new(0.05, -0.18, 0.48),
			Vector3.new(0.5, 0.08, -0.12),
			Vector3.new(0.5, -0.05, 0.22),
		}, {
			{ 1, 3, 4 },
			{ 1, 4, 2 },
			{ 3, 5, 6 },
			{ 3, 6, 4 },
			{ 4, 3, 1 },
			{ 2, 4, 1 },
			{ 6, 5, 3 },
			{ 4, 6, 3 },
		})
	else
		mp = buildAndFreezeMeshPart({
			Vector3.new(-0.5, -0.5, 0.5),
			Vector3.new(0.5, -0.5, 0.5),
			Vector3.new(0.0, -0.5, -0.5),
			Vector3.new(0.0, 0.5, 0.25),
		}, {
			{ 1, 2, 4 },
			{ 2, 3, 4 },
			{ 3, 1, 4 },
			{ 1, 3, 2 },
		})
	end
	editableBeastCache[kind] = mp
	return mp
end

local function inferBeastSculptKind(partName: string): BeastSculptKind?
	if string.find(partName, "Horn", 1, true) or string.find(partName, "Antler", 1, true) or string.find(partName, "Claw", 1, true) or string.find(partName, "Tusk", 1, true) then
		return "Horn"
	elseif string.find(partName, "Wing", 1, true) or string.find(partName, "Feather", 1, true) then
		return "WingPlate"
	elseif string.find(partName, "Crest", 1, true) or string.find(partName, "Fin", 1, true) or string.find(partName, "Spine", 1, true) then
		return "DorsalFin"
	end
	return nil
end

function BeastRigGeometry.createSculptedOverlayPart(parent: Instance, name: string, kind: BeastSculptKind?, size: Vector3, color: Color3, material: Enum.Material, fallbackShape: Enum.PartType?, fallbackWedge: boolean?): BasePart
	if kind ~= nil then
		local tmpl = getEditableBeastTemplate(kind)
		if tmpl ~= nil then
			local clone = tmpl:Clone()
			clone.Name = name
			clone.Size = size
			clone.Color = PbrPalette.clampAlbedo(color, material == Enum.Material.Metal)
			clone.Material = if PbrPalette.isSafeBasePartMaterial(material) then material else Enum.Material.Slate
			clone.CanCollide = false
			clone.CanQuery = false
			clone.CanTouch = false
			clone.Massless = true
			clone.Parent = parent
			return clone
		end
	end
	return BeastRigGeometry.createOverlayPart(parent, name, size, color, material, fallbackShape, fallbackWedge)
end

function BeastRigGeometry.addWeldPart(parent: Instance, anchor: BasePart, name: string, size: Vector3, offset: CFrame, color: Color3, material: Enum.Material, shape: Enum.PartType?, isWedge: boolean?): BasePart
	local p = BeastRigGeometry.createSculptedOverlayPart(parent, name, inferBeastSculptKind(name), size, color, material, shape, isWedge)
	p.CFrame = anchor.CFrame * offset
	local w = Instance.new("WeldConstraint")
	w.Part0 = anchor
	w.Part1 = p
	w.Parent = p
	return p
end

function BeastRigGeometry.addMotorPart(parent: Instance, anchor: BasePart, name: string, motorName: string, size: Vector3, c0: CFrame, c1: CFrame?, color: Color3, material: Enum.Material, shape: Enum.PartType?, isWedge: boolean?): BasePart
	local p = BeastRigGeometry.createSculptedOverlayPart(parent, name, inferBeastSculptKind(name), size, color, material, shape, isWedge)
	local resolvedC1 = c1 or CFrame.new()
	p.CFrame = anchor.CFrame * c0 * resolvedC1:Inverse()
	local m = Instance.new("Motor6D")
	m.Name = motorName
	m.Part0 = anchor
	m.Part1 = p
	m.C0 = c0
	m.C1 = resolvedC1
	m:SetAttribute("BaseC0", c0)
	m.Parent = p
	return p
end

-- 3-Segment Folding Wing Spars for WingedRaptor & Dragon morphs (Wing{L,R}1 -> 2 -> 3)
function BeastRigGeometry.buildArticulatedWings(overlay: Model, torso: BasePart, isFullBeast: boolean, g: number, innerSpan: number, outerSpan: number, height: number, color: Color3, accent: Color3, wingMat: Enum.Material)
	for _, side in ipairs({ -1, 1 }) do
		local sName = if side < 0 then "L" else "R"
		local w1 = BeastRigGeometry.addMotorPart(
			overlay,
			torso,
			"Wing" .. sName .. "1",
			"Wing" .. sName .. "1",
			Vector3.new(innerSpan, height * g, 0.28),
			CFrame.new(side * 0.95, 0.55, 0.72) * CFrame.Angles(0, math.rad(-side * 18), math.rad(-side * 12)),
			CFrame.new(-side * innerSpan * 0.5, 0, 0),
			color,
			wingMat
		)
		w1:SetAttribute("WingFoldSegment", 1)
		local w2 = BeastRigGeometry.addMotorPart(
			overlay,
			w1,
			"Wing" .. sName .. "2",
			"Wing" .. sName .. "2",
			Vector3.new(outerSpan * (if isFullBeast then 1.0 else 0.72), height * 0.86 * g, 0.22),
			CFrame.new(side * innerSpan * 0.48, 0.12, 0.08) * CFrame.Angles(0, math.rad(-side * 14), math.rad(-side * 8)),
			CFrame.new(-side * outerSpan * 0.5, 0, 0),
			accent,
			wingMat
		)
		w2:SetAttribute("WingFoldSegment", 2)
		local tipSpan = outerSpan * (if isFullBeast then 0.68 else 0.46)
		local w3 = BeastRigGeometry.addMotorPart(
			overlay,
			w2,
			"Wing" .. sName .. "3",
			"Wing" .. sName .. "3",
			Vector3.new(tipSpan, height * 0.64 * g, 0.16),
			CFrame.new(side * outerSpan * 0.44, -0.04, 0.06) * CFrame.Angles(0, math.rad(-side * 22), math.rad(-side * 16)),
			CFrame.new(-side * tipSpan * 0.5, 0, 0),
			accent,
			wingMat
		)
		w3:SetAttribute("WingFoldSegment", 3)
	end
end

function BeastRigGeometry.buildArticulatedTail(overlay: Model, torso: BasePart, segCount: number, segLen: number, g: number, baseColor: Color3, tipColor: Color3, mat: Enum.Material, tipMat: Enum.Material, isSerpentine: boolean?)
	local prev: BasePart = torso
	local prevLen = 0.7
	for i = 1, segCount do
		local isTip = (i == segCount)
		local thickness = math.max(0.28, (0.58 - (i - 1) * 0.09)) * g
		local curLen = segLen * (1 - (i - 1) * 0.12)
		local c0 = if i == 1 then CFrame.new(0, -0.72, 0.78) * CFrame.Angles(math.rad(-22), 0, 0) else CFrame.new(0, 0, prevLen * 0.48) * CFrame.Angles(math.rad(14), 0, 0)
		local seg = BeastRigGeometry.addMotorPart(
			overlay,
			prev,
			if isTip then "TailTip" else ("Tail" .. tostring(i)),
			"Tail" .. tostring(i),
			Vector3.new(thickness, thickness, curLen),
			c0,
			CFrame.new(0, 0, -curLen * 0.48),
			if isTip then tipColor else baseColor,
			if isTip then tipMat else mat
		)
		if isSerpentine then seg:SetAttribute("SerpentineBoneIndex", i) end
		prev = seg
		prevLen = curLen
	end
end

-- Reverse-hock shin brace accents for DigitigradePredator morphs
function BeastRigGeometry.attachDigitigradeHocks(overlay: Model, character: Model, g: number, baseCol: Color3, accentCol: Color3, mat: Enum.Material)
	for _, side in ipairs({ { "LeftLowerLeg", "Left Leg", "L" }, { "RightLowerLeg", "Right Leg", "R" } }) do
		local leg = (character:FindFirstChild(side[1]) or character:FindFirstChild(side[2])) :: BasePart?
		if leg then
			local hock = BeastRigGeometry.addMotorPart(
				overlay,
				leg,
				"DigitigradeHock" .. side[3],
				"HockJoint" .. side[3],
				Vector3.new(0.46 * g, 0.92 * g, 0.56 * g),
				CFrame.new(0, -0.18 * g, 0.38 * g) * CFrame.Angles(math.rad(-28), 0, 0),
				CFrame.new(0, 0.32 * g, 0),
				baseCol,
				mat
			)
			hock:SetAttribute("ReverseHockLeg", side[3])
			BeastRigGeometry.addWeldPart(overlay, hock, "HockTendon" .. side[3], Vector3.new(0.18 * g, 0.72 * g, 0.16 * g), CFrame.new(0, -0.15 * g, 0.22 * g), accentCol, mat)
		end
	end
end

function BeastRigGeometry.makeAuraAnchor(parentModel: Model, torso: BasePart, name: string): BasePart
	local anchor = Instance.new("Part")
	anchor.Name = name
	anchor.Size = Vector3.new(0.2, 0.2, 0.2)
	anchor.Transparency = 1
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Massless = true
	anchor.CastShadow = false
	anchor.CFrame = torso.CFrame
	anchor.Parent = parentModel
	local w = Instance.new("WeldConstraint")
	w.Part0 = torso
	w.Part1 = anchor
	w.Parent = anchor
	return anchor
end

function BeastRigGeometry.buildSpeciesSilhouette(
	overlay: Model,
	character: Model,
	head: BasePart,
	torso: BasePart,
	lHand: BasePart?,
	rHand: BasePart?,
	def: any,
	isFullBeast: boolean,
	g: number,
	baseCol: Color3,
	accentCol: Color3,
	mat: Enum.Material,
	glowMat: Enum.Material,
	ivory: Color3
)
	local addWeldPart = BeastRigGeometry.addWeldPart
	local addMotorPart = BeastRigGeometry.addMotorPart
	local buildArticulatedWings = BeastRigGeometry.buildArticulatedWings
	local buildArticulatedTail = BeastRigGeometry.buildArticulatedTail
	local family = BeastRigGeometry.getBeastFamily(def.id)

	if family == "DigitigradePredator" then BeastRigGeometry.attachDigitigradeHocks(overlay, character, g, baseCol, accentCol, mat) end

	if def.id == "rabbit" then
		addMotorPart(overlay, head, "EarL", "EarL", Vector3.new(0.24 * g, 1.45 * g, 0.34 * g), CFrame.new(-0.34, 0.68, 0.12) * CFrame.Angles(math.rad(-26), 0, math.rad(14)), CFrame.new(0, -0.68 * g, 0), baseCol, mat)
		addMotorPart(overlay, head, "EarR", "EarR", Vector3.new(0.24 * g, 1.45 * g, 0.34 * g), CFrame.new(0.34, 0.68, 0.12) * CFrame.Angles(math.rad(-26), 0, math.rad(-14)), CFrame.new(0, -0.68 * g, 0), baseCol, mat)
		addWeldPart(overlay, head, "CheekTuftL", Vector3.new(0.36 * g, 0.24 * g, 0.28 * g), CFrame.new(-0.66, -0.18, -0.15), accentCol, mat, nil, true)
		addWeldPart(overlay, head, "CheekTuftR", Vector3.new(0.36 * g, 0.24 * g, 0.28 * g), CFrame.new(0.66, -0.18, -0.15), accentCol, mat, nil, true)
		addMotorPart(overlay, torso, "TailPuff", "TailPuff", Vector3.new(0.75 * g, 0.75 * g, 0.75 * g), CFrame.new(0, -0.78, 0.85), CFrame.new(), accentCol, Enum.Material.SmoothPlastic, Enum.PartType.Ball)
		if isFullBeast then
			addWeldPart(overlay, torso, "HaunchL", Vector3.new(0.95 * g, 1.35 * g, 1.35 * g), CFrame.new(-0.88, -1.15, 0.25), baseCol, mat)
			addWeldPart(overlay, torso, "HaunchR", Vector3.new(0.95 * g, 1.35 * g, 1.35 * g), CFrame.new(0.88, -1.15, 0.25), baseCol, mat)
		end
	elseif def.id == "lion" then
		local manePivot = addMotorPart(overlay, head, "ManeRingPivot", "ManeRing", Vector3.new(0.1, 0.1, 0.1), CFrame.new(0, 0, 0.15), CFrame.new(), accentCol, mat)
		manePivot.Transparency = 1
		for i = 1, 8 do
			local ang = ((i - 1) / 8) * math.pi * 2
			addWeldPart(
				overlay,
				manePivot,
				"ManeSpike_" .. tostring(i),
				Vector3.new(0.55 * g, 0.85 * g, 0.55 * g),
				CFrame.new(math.cos(ang) * 0.82 * g, math.sin(ang) * 0.82 * g, 0) * CFrame.Angles(0, 0, ang - math.pi * 0.5),
				accentCol,
				mat,
				nil,
				true
			)
		end
		if isFullBeast then
			addMotorPart(overlay, head, "Jaw", "Jaw", Vector3.new(1.12 * g, 0.38 * g, 0.95 * g), CFrame.new(0, -0.45, -0.45), CFrame.new(0, 0, 0.3), baseCol, mat)
			addWeldPart(overlay, torso, "LionChestWedge", Vector3.new(2.35 * g, 1.15 * g, 0.85 * g), CFrame.new(0, 0.45, -0.42), accentCol, mat, nil, true)
		end
		buildArticulatedTail(overlay, torso, if isFullBeast then 3 else 2, 1.35, g, baseCol, accentCol, mat, mat, false)
	elseif def.id == "falcon" then
		addWeldPart(overlay, head, "BeakVisor", Vector3.new(0.38 * g, 0.34 * g, 0.85 * g), CFrame.new(0, 0.04, -0.78) * CFrame.Angles(math.rad(-14), 0, 0), accentCol, Enum.Material.Metal, nil, true)
		buildArticulatedWings(overlay, torso, isFullBeast, g, if isFullBeast then 3.0 else 3.8, 2.6, 2.0, baseCol, accentCol, mat)
		addMotorPart(overlay, torso, "TailFan", "TailFan", Vector3.new(1.45 * g, 0.16 * g, 1.35 * g), CFrame.new(0, -0.82, 0.92) * CFrame.Angles(math.rad(-18), 0, 0), CFrame.new(0, 0, -0.55), accentCol, mat)
	elseif def.id == "mole" then
		addMotorPart(overlay, head, "Snout", "Snout", Vector3.new(0.42 * g, 0.42 * g, 0.88 * g), CFrame.new(0, -0.1, -0.78), CFrame.new(0, 0, 0.35), accentCol, Enum.Material.Metal, nil, true)
		if isFullBeast then addWeldPart(overlay, torso, "MoleBackRidge", Vector3.new(2.35 * g, 1.15 * g, 1.85 * g), CFrame.new(0, 0.48, 0.32), baseCol, mat) end
		for _, pair in ipairs({ { lHand, "L" }, { rHand, "R" } }) do
			if pair[1] then
				addMotorPart(
					overlay,
					pair[1] :: BasePart,
					"SpadeGauntlet_" .. (pair[2] :: string),
					"ClawMount" .. (pair[2] :: string),
					Vector3.new(1.25 * g, 0.65 * g, 1.55 * g),
					CFrame.new(0, -0.25, -0.45),
					CFrame.new(0, 0, 0.45),
					accentCol,
					Enum.Material.Metal
				)
			end
		end
	elseif def.id == "turtle" then
		local shell = addMotorPart(overlay, torso, "CarapaceDome", "ShellMount", Vector3.new(2.65 * g, 2.55 * g, 1.35 * g), CFrame.new(0, 0.08, 0.92), CFrame.new(), baseCol, mat, if isFullBeast then Enum.PartType.Ball else nil)
		addWeldPart(overlay, shell, "ShellRim", Vector3.new(2.82 * g, 0.28 * g, 1.48 * g), CFrame.new(0, -0.95 * g, -0.05), accentCol, Enum.Material.Metal)
		for _, pair in ipairs({ { lHand, "L" }, { rHand, "R" } }) do
			if pair[1] then addWeldPart(overlay, pair[1] :: BasePart, "ArmScute_" .. (pair[2] :: string), Vector3.new(1.05 * g, 0.72 * g, 1.05 * g), CFrame.new(0, 0.1, 0), accentCol, mat) end
		end
		addMotorPart(overlay, torso, "TailStub", "TailStub", Vector3.new(0.45 * g, 0.42 * g, 0.95 * g), CFrame.new(0, -0.95, 1.05), CFrame.new(0, 0, -0.35), baseCol, mat)
	elseif def.id == "axolotl" then
		for _, side in ipairs({ -1, 1 }) do
			local sName = if side < 0 then "L" else "R"
			for j = 1, 3 do
				addMotorPart(
					overlay,
					head,
					"Gill" .. sName .. tostring(j),
					"Gill" .. sName .. tostring(j),
					Vector3.new(0.85 * g, 0.18 * g, 0.18 * g),
					CFrame.new(side * 0.62, 0.12 + (j - 2) * 0.22, 0.05) * CFrame.Angles(0, math.rad(-side * 16), math.rad((j - 2) * 28)),
					CFrame.new(-side * 0.4, 0, 0),
					accentCol,
					glowMat
				)
			end
		end
		if isFullBeast then addWeldPart(overlay, torso, "DorsalCrestFin", Vector3.new(0.18 * g, 0.95 * g, 2.2 * g), CFrame.new(0, 0.35, 1.02), accentCol, glowMat, nil, true) end
		buildArticulatedTail(overlay, torso, if isFullBeast then 3 else 2, 1.45, g, baseCol, accentCol, mat, glowMat, true)
	elseif def.id == "bison" then
		addWeldPart(overlay, torso, "ShoulderHump", Vector3.new(2.55 * g, 1.15 * g, 1.55 * g), CFrame.new(0, 0.65, 0.15), baseCol, mat)
		local neckHead = addMotorPart(overlay, head, "BisonHornMount", "HeadNeck", Vector3.new(0.1, 0.1, 0.1), CFrame.new(0, 0.42, -0.25), CFrame.new(), baseCol, mat)
		neckHead.Transparency = 1
		addWeldPart(overlay, neckHead, "BisonHornL", Vector3.new(0.28 * g, 1.15 * g, 0.28 * g), CFrame.new(-0.78, 0.05, 0) * CFrame.Angles(math.rad(-48), 0, math.rad(42)), ivory, Enum.Material.SmoothPlastic)
		addWeldPart(overlay, neckHead, "BisonHornR", Vector3.new(0.28 * g, 1.15 * g, 0.28 * g), CFrame.new(0.78, 0.05, 0) * CFrame.Angles(math.rad(-48), 0, math.rad(-42)), ivory, Enum.Material.SmoothPlastic)
		if isFullBeast then addWeldPart(overlay, torso, "HeavyHump", Vector3.new(2.75 * g, 1.38 * g, 1.95 * g), CFrame.new(0, 0.88, -0.15), baseCol, mat) end
		addMotorPart(overlay, torso, "TailTuft", "TailTuft", Vector3.new(0.32 * g, 0.32 * g, 1.45 * g), CFrame.new(0, -0.78, 0.92) * CFrame.Angles(math.rad(-32), 0, 0), CFrame.new(0, 0, -0.6), accentCol, mat)
	elseif def.id == "giraffe" then
		local n1 = addMotorPart(overlay, torso, "Neck1", "Neck1", Vector3.new(0.78 * g, 1.35 * g, 0.78 * g), CFrame.new(0, 1.05, -0.12), CFrame.new(0, -0.58 * g, 0), baseCol, mat)
		n1:SetAttribute("SerpentineBoneIndex", 1)
		if isFullBeast then
			local n2 = addMotorPart(overlay, n1, "Neck2", "Neck2", Vector3.new(0.66 * g, 1.45 * g, 0.66 * g), CFrame.new(0, 0.68 * g, 0), CFrame.new(0, -0.65 * g, 0), accentCol, mat)
			n2:SetAttribute("SerpentineBoneIndex", 2)
		end
		addWeldPart(overlay, head, "OssiconeL", Vector3.new(0.18 * g, 0.68 * g, 0.18 * g), CFrame.new(-0.32, 0.82, 0.05), accentCol, mat)
		addWeldPart(overlay, head, "OssiconeR", Vector3.new(0.18 * g, 0.68 * g, 0.18 * g), CFrame.new(0.32, 0.82, 0.05), accentCol, mat)
		buildArticulatedTail(overlay, torso, 2, 1.3, g, baseCol, accentCol, mat, mat, true)
	elseif def.id == "rhino" then
		local hTilt = addMotorPart(overlay, head, "RhinoHornMount", "HeadTilt", Vector3.new(0.1, 0.1, 0.1), CFrame.new(0, -0.05, -0.68), CFrame.new(), baseCol, mat)
		hTilt.Transparency = 1
		addWeldPart(overlay, hTilt, "FrontRamHorn", Vector3.new(0.34 * g, (if isFullBeast then 1.45 else 1.05) * g, 0.42 * g), CFrame.new(0, 0.35, -0.25) * CFrame.Angles(math.rad(-32), 0, 0), ivory, Enum.Material.SmoothPlastic, nil, true)
		addWeldPart(overlay, hTilt, "RearHorn", Vector3.new(0.24 * g, 0.58 * g, 0.28 * g), CFrame.new(0, 0.22, 0.15) * CFrame.Angles(math.rad(-18), 0, 0), ivory, Enum.Material.SmoothPlastic, nil, true)
		if isFullBeast then
			addWeldPart(overlay, torso, "FlankSlabL", Vector3.new(0.42 * g, 1.65 * g, 1.58 * g), CFrame.new(-1.22, -0.1, 0), baseCol, Enum.Material.Metal)
			addWeldPart(overlay, torso, "FlankSlabR", Vector3.new(0.42 * g, 1.65 * g, 1.58 * g), CFrame.new(1.22, -0.1, 0), baseCol, Enum.Material.Metal)
		end
		addMotorPart(overlay, torso, "TailStub", "TailStub", Vector3.new(0.32 * g, 0.32 * g, 0.92 * g), CFrame.new(0, -0.82, 0.92), CFrame.new(0, 0, -0.35), baseCol, mat)
	elseif def.id == "elephant" or def.id == "mammoth" then
		local tuskLen = if def.id == "mammoth" then (if isFullBeast then 2.15 else 1.75) else 1.45
		if def.id == "mammoth" then addWeldPart(overlay, torso, "ShaggyMantle", Vector3.new(2.65 * g, 1.32 * g, 1.85 * g), CFrame.new(0, 0.65, 0.12), baseCol, Enum.Material.Fabric) end
		addWeldPart(overlay, head, "TuskL", Vector3.new(0.28 * g, tuskLen * g, 0.28 * g), CFrame.new(-0.58, -0.32, -0.92) * CFrame.Angles(math.rad(-66), 0, math.rad(16)), ivory, Enum.Material.SmoothPlastic)
		addWeldPart(overlay, head, "TuskR", Vector3.new(0.28 * g, tuskLen * g, 0.28 * g), CFrame.new(0.58, -0.32, -0.92) * CFrame.Angles(math.rad(-66), 0, math.rad(-16)), ivory, Enum.Material.SmoothPlastic)
		local t1 = addMotorPart(overlay, head, "Trunk1", "Trunk1", Vector3.new(0.52 * g, 0.52 * g, 1.25 * g), CFrame.new(0, -0.22, -0.82) * CFrame.Angles(math.rad(16), 0, 0), CFrame.new(0, 0, 0.5), baseCol, mat)
		local t2 = addMotorPart(overlay, t1, "Trunk2", "Trunk2", Vector3.new(0.42 * g, 0.42 * g, 1.05 * g), CFrame.new(0, 0, -0.62) * CFrame.Angles(math.rad(28), 0, 0), CFrame.new(0, 0, 0.46), baseCol, mat)
		if isFullBeast then addMotorPart(overlay, t2, "Trunk3", "Trunk3", Vector3.new(0.34 * g, 0.34 * g, 0.88 * g), CFrame.new(0, 0, -0.52) * CFrame.Angles(math.rad(24), 0, 0), CFrame.new(0, 0, 0.4), accentCol, mat) end
		local earW = if isFullBeast then 1.45 else 1.10
		addMotorPart(overlay, head, "EarFlapL", "EarFlapL", Vector3.new(earW * g, 1.28 * g, 0.22), CFrame.new(-0.68, 0.12, 0.16) * CFrame.Angles(0, math.rad(24), 0), CFrame.new(earW * 0.46 * g, 0, 0), baseCol, mat)
		addMotorPart(overlay, head, "EarFlapR", "EarFlapR", Vector3.new(earW * g, 1.28 * g, 0.22), CFrame.new(0.68, 0.12, 0.16) * CFrame.Angles(0, math.rad(-24), 0), CFrame.new(-earW * 0.46 * g, 0, 0), baseCol, mat)
	elseif def.id == "serpent" then
		addMotorPart(overlay, torso, "HoodFlare", "HoodFlare", Vector3.new(2.75 * g, 1.85 * g, 0.28 * g), CFrame.new(0, 0.65, 0.48), CFrame.new(0, -0.5, 0), accentCol, mat)
		addMotorPart(overlay, head, "Jaw", "Jaw", Vector3.new(0.95 * g, 0.28 * g, 0.92 * g), CFrame.new(0, -0.42, -0.48), CFrame.new(0, 0, 0.35), baseCol, mat)
		addWeldPart(overlay, head, "FangL", Vector3.new(0.12 * g, 0.45 * g, 0.12 * g), CFrame.new(-0.32, -0.35, -0.82) * CFrame.Angles(math.rad(168), 0, 0), ivory, Enum.Material.SmoothPlastic, nil, true)
		addWeldPart(overlay, head, "FangR", Vector3.new(0.12 * g, 0.45 * g, 0.12 * g), CFrame.new(0.32, -0.35, -0.82) * CFrame.Angles(math.rad(168), 0, 0), ivory, Enum.Material.SmoothPlastic, nil, true)
		buildArticulatedTail(overlay, torso, if isFullBeast then 4 else 2, 1.65, g, baseCol, accentCol, mat, glowMat, true)
	elseif def.id == "hatching" then
		addMotorPart(
			overlay,
			head,
			"CrestPlume",
			"CrestPlume",
			Vector3.new(0.28 * g, (if isFullBeast then 1.35 else 0.95) * g, 0.88 * g),
			CFrame.new(0, 0.82, 0.12) * CFrame.Angles(math.rad(-22), 0, 0),
			CFrame.new(0, -0.4 * g, 0),
			accentCol,
			glowMat,
			nil,
			true
		)
		addWeldPart(overlay, head, "HatchBeak", Vector3.new(0.38 * g, 0.32 * g, 0.72 * g), CFrame.new(0, 0, -0.78), accentCol, Enum.Material.Metal, nil, true)
		addWeldPart(overlay, torso, "ShellPauldronL", Vector3.new(1.55 * g, 1.15 * g, 1.55 * g), CFrame.new(-1.45, 0.55, 0), ivory, Enum.Material.SmoothPlastic)
		addWeldPart(overlay, torso, "ShellPauldronR", Vector3.new(1.55 * g, 1.15 * g, 1.55 * g), CFrame.new(1.45, 0.55, 0), ivory, Enum.Material.SmoothPlastic)
		buildArticulatedWings(overlay, torso, isFullBeast, g, 1.95, 1.65, 1.25, baseCol, accentCol, mat)
	elseif def.id == "human" then
		addMotorPart(overlay, torso, "SashStrip", "SashStrip", Vector3.new(0.62 * g, 2.8 * g, 0.14), CFrame.new(0, 0.15, 0.78) * CFrame.Angles(math.rad(14), 0, 0), CFrame.new(0, 1.3 * g, 0), accentCol, Enum.Material.Fabric)
		if isFullBeast then
			addWeldPart(overlay, head, "AntlerL", Vector3.new(0.22 * g, 1.65 * g, 0.22 * g), CFrame.new(-0.56, 0.88, 0) * CFrame.Angles(math.rad(-18), 0, math.rad(32)), ivory, Enum.Material.SmoothPlastic)
			addWeldPart(overlay, head, "AntlerR", Vector3.new(0.22 * g, 1.65 * g, 0.22 * g), CFrame.new(0.56, 0.88, 0) * CFrame.Angles(math.rad(-18), 0, math.rad(-32)), ivory, Enum.Material.SmoothPlastic)
		end
	elseif def.id == "golden_giant" then
		local haloCount = if isFullBeast then 3 else 1
		local radii = { 1.95 * g, 2.55 * g, 3.15 * g }
		for rIdx = 1, haloCount do
			local pivot = addMotorPart(
				overlay,
				torso,
				"GiantHaloPivot_" .. tostring(rIdx),
				"HaloPivot" .. (if rIdx == 1 then "" else tostring(rIdx)),
				Vector3.new(0.1, 0.1, 0.1),
				CFrame.new(0, 0.7, 1.25 + (rIdx - 1) * 0.24),
				CFrame.new(),
				accentCol,
				mat
			)
			pivot.Transparency = 1
			pivot:SetAttribute("SpinDir", if rIdx % 2 == 1 then 1 else -1)
			local rad = radii[rIdx]
			for i = 1, 10 do
				local ang = ((i - 1) / 10) * math.pi * 2
				local seg = addWeldPart(
					overlay,
					pivot,
					"GiantHalo_" .. tostring(rIdx) .. "_" .. tostring(i),
					Vector3.new(1.25 * g * (0.85 + rIdx * 0.15), 0.16 * g, 0.16 * g),
					CFrame.new(math.cos(ang) * rad, math.sin(ang) * rad, 0) * CFrame.Angles(0, 0, ang + math.pi * 0.5),
					accentCol,
					glowMat
				)
				if rIdx >= 2 then seg.Transparency = 0.35 end
			end
		end
	elseif def.id == "phoenix" then
		addMotorPart(overlay, head, "CrestPlume", "CrestPlume", Vector3.new(0.26 * g, 1.15 * g, 0.9 * g), CFrame.new(0, 0.85, 0.25) * CFrame.Angles(math.rad(-24), 0, 0), CFrame.new(0, -0.45 * g, 0), accentCol, glowMat, nil, true)
		buildArticulatedWings(overlay, torso, isFullBeast, g, if isFullBeast then 3.2 else 4.0, 2.8, 2.2, baseCol, accentCol, glowMat)
		for pIdx = 1, (if isFullBeast then 3 else 1) do
			addMotorPart(
				overlay,
				torso,
				"TailPlume_" .. tostring(pIdx),
				"TailPlume" .. tostring(pIdx),
				Vector3.new(0.32 * g, 0.24 * g, 2.6 * g),
				CFrame.new((pIdx - 2) * 0.35, -0.78, 0.85) * CFrame.Angles(math.rad(-14), math.rad((pIdx - 2) * 18), 0),
				CFrame.new(0, 0, -1.2),
				accentCol,
				glowMat
			)
		end
		local phoenixAnchor = BeastRigGeometry.makeAuraAnchor(overlay, torso, "PhoenixAuraAnchor")
		local ember = Instance.new("ParticleEmitter")
		ember.Name = "PhoenixEmbers"
		ember.Rate = 10
		ember.Lifetime = NumberRange.new(0.5, 1.0)
		ember.Speed = NumberRange.new(2, 4)
		ember.Color = ColorSequence.new(baseCol, accentCol)
		ember.Size = NumberSequence.new(0.35, 0.05)
		ember.LightEmission = 0.22
		ember.Brightness = 1.0
		ember.Parent = phoenixAnchor
	elseif def.id == "allosaurus" then
		addWeldPart(overlay, head, "DinoCrest", Vector3.new(0.34 * g, 0.52 * g, 1.35 * g), CFrame.new(0, 0.72, -0.15), accentCol, mat, nil, true)
		addMotorPart(overlay, head, "JawVisor", "Jaw", Vector3.new(1.38 * g, 0.42 * g, 1.15 * g), CFrame.new(0, -0.35, -0.35), CFrame.new(0, 0, 0.35), baseCol, Enum.Material.Metal)
		for i = 1, (if isFullBeast then 4 else 2) do
			addWeldPart(overlay, torso, "Spine_" .. tostring(i), Vector3.new(0.24 * g, 0.54 * g, 0.44 * g), CFrame.new(0, 0.75 - i * 0.45, 0.72), accentCol, mat, nil, true)
		end
		buildArticulatedTail(overlay, torso, if isFullBeast then 3 else 2, 1.65, g, baseCol, accentCol, mat, mat, false)
	elseif def.id == "pteranodon" then
		addMotorPart(overlay, head, "HeadCrest", "HeadCrest", Vector3.new(0.24 * g, 0.62 * g, 1.95 * g), CFrame.new(0, 0.55, 0.52) * CFrame.Angles(math.rad(18), 0, 0), CFrame.new(0, 0, -0.75), baseCol, mat, nil, true)
		addWeldPart(overlay, head, "BeakVisor", Vector3.new(0.32 * g, 0.34 * g, 1.45 * g), CFrame.new(0, 0.02, -1.05), accentCol, mat, nil, true)
		buildArticulatedWings(overlay, torso, isFullBeast, g, if isFullBeast then 3.3 else 4.0, 2.9, 2.0, baseCol, accentCol, mat)
	elseif def.id == "brachiosaurus" then
		addWeldPart(overlay, torso, "ShoulderMantle", Vector3.new(2.55 * g, 1.25 * g, 1.65 * g), CFrame.new(0, 0.72, 0.05), baseCol, mat)
		addWeldPart(overlay, head, "DomedCrest", Vector3.new(0.68 * g, 0.62 * g, 0.92 * g), CFrame.new(0, 0.72, -0.15), accentCol, mat, Enum.PartType.Ball)
		local prevN: BasePart = torso
		for i = 1, (if isFullBeast then 3 else 2) do
			local c0 = if i == 1 then CFrame.new(0, 1.0, -0.12) else CFrame.new(0, 0.78 * g, 0)
			prevN = addMotorPart(overlay, prevN, "Neck" .. tostring(i), "Neck" .. tostring(i), Vector3.new((0.92 - i * 0.1) * g, 1.35 * g, (0.92 - i * 0.1) * g), c0, CFrame.new(0, -0.6 * g, 0), baseCol, mat)
		end
		buildArticulatedTail(overlay, torso, if isFullBeast then 3 else 2, 1.75, g, baseCol, accentCol, mat, mat, false)
	elseif def.id == "leopard" then
		addMotorPart(overlay, head, "EarL", "EarL", Vector3.new(0.32 * g, 0.48 * g, 0.24 * g), CFrame.new(-0.48, 0.68, 0.05) * CFrame.Angles(0, 0, math.rad(18)), CFrame.new(0, -0.2 * g, 0), baseCol, mat, nil, true)
		addMotorPart(overlay, head, "EarR", "EarR", Vector3.new(0.32 * g, 0.48 * g, 0.24 * g), CFrame.new(0.48, 0.68, 0.05) * CFrame.Angles(0, 0, math.rad(-18)), CFrame.new(0, -0.2 * g, 0), baseCol, mat, nil, true)
		addMotorPart(overlay, head, "Jaw", "Jaw", Vector3.new(1.02 * g, 0.30 * g, 0.78 * g), CFrame.new(0, -0.4, -0.42), CFrame.new(0, 0, 0.28), accentCol, mat)
		addWeldPart(overlay, torso, "SpotPadL", Vector3.new(0.55 * g, 0.55 * g, 0.12), CFrame.new(-0.55, 0.28, -0.68), Color3.fromRGB(48, 36, 28), mat)
		addWeldPart(overlay, torso, "SpotPadR", Vector3.new(0.55 * g, 0.55 * g, 0.12), CFrame.new(0.55, -0.18, -0.68), Color3.fromRGB(48, 36, 28), mat)
		buildArticulatedTail(overlay, torso, if isFullBeast then 3 else 2, 1.55, g, baseCol, accentCol, mat, glowMat, false)
	elseif def.id == "blue_dragon" then
		addWeldPart(overlay, head, "AntlerL", Vector3.new(0.24 * g, 1.75 * g, 0.24 * g), CFrame.new(-0.5, 0.85, 0.1) * CFrame.Angles(math.rad(-26), 0, math.rad(28)), accentCol, glowMat)
		addWeldPart(overlay, head, "AntlerR", Vector3.new(0.24 * g, 1.75 * g, 0.24 * g), CFrame.new(0.5, 0.85, 0.1) * CFrame.Angles(math.rad(-26), 0, math.rad(-28)), accentCol, glowMat)
		addMotorPart(overlay, head, "WhiskerL", "WhiskerL", Vector3.new(1.35 * g, 0.10 * g, 0.10 * g), CFrame.new(-0.52, -0.12, -0.58) * CFrame.Angles(0, math.rad(22), math.rad(-14)), CFrame.new(0.62 * g, 0, 0), accentCol, glowMat)
		addMotorPart(overlay, head, "WhiskerR", "WhiskerR", Vector3.new(1.35 * g, 0.10 * g, 0.10 * g), CFrame.new(0.52, -0.12, -0.58) * CFrame.Angles(0, math.rad(-22), math.rad(14)), CFrame.new(-0.62 * g, 0, 0), accentCol, glowMat)
		for i = 1, 3 do
			addWeldPart(overlay, torso, "SpineScale_" .. tostring(i), Vector3.new(0.24, 0.58 * g, 0.48), CFrame.new(0, 0.7 - i * 0.55, 0.72), accentCol, glowMat, nil, true)
		end
		buildArticulatedWings(overlay, torso, isFullBeast, g, if isFullBeast then 3.2 else 4.0, 2.8, 2.2, baseCol, accentCol, glowMat)
		buildArticulatedTail(overlay, torso, if isFullBeast then 4 else 2, 1.65, g, baseCol, accentCol, mat, glowMat, true)
	else
		buildArticulatedTail(overlay, torso, 2, 1.5, g, baseCol, accentCol, mat, if def.rarity == "Mythical" then glowMat else mat, false)
	end
end

-- 4-Ally Middle-Man WeldModel Dorsal Saddle Mount Session Orchestration (0 Seats)
export type MutualAllyPredicate = (beastChar: Model, riderChar: Model) -> boolean
type SavedPartMountState = { canCollide: boolean, massless: boolean }
type RiderMountRecord = { beastChar: Model, riderChar: Model, socketIndex: number, socketPart: BasePart, weld: WeldConstraint, savedEvalStateMachine: boolean, savedParts: { [BasePart]: SavedPartMountState }, conns: { RBXScriptConnection } }
type BeastMountSession = { rig: DorsalMountRig, hrp: BasePart, savedRootPriority: number, socketRiders: { [number]: RiderMountRecord }, conns: { RBXScriptConnection } }

local activeMountSessions: { [Model]: BeastMountSession } = setmetatable({}, { __mode = "k" }) :: any
local activeRiderRecords: { [Model]: RiderMountRecord } = setmetatable({}, { __mode = "k" }) :: any

local function disconnectList(conns: { RBXScriptConnection })
	for _, c in ipairs(conns) do
		pcall(function() c:Disconnect() end)
	end
	table.clear(conns)
end

local function ejectMountedRiderTool(riderChar: Model, tool: Tool)
	pcall(function()
		local hum = riderChar:FindFirstChildOfClass("Humanoid")
		if hum then hum:UnequipTools() end
		local plr = Players:GetPlayerFromCharacter(riderChar)
		local backpack = if plr then plr:FindFirstChildOfClass("Backpack") else nil
		if tool.Parent == riderChar then tool.Parent = backpack end
	end)
end

function BeastRigGeometry.dismountAllyFromBeast(riderChar: Model): boolean
	local rec = activeRiderRecords[riderChar]
	if not rec then return false end
	activeRiderRecords[riderChar] = nil
	disconnectList(rec.conns)
	pcall(function() rec.weld:Destroy() end)
	local session = activeMountSessions[rec.beastChar]
	if session and session.socketRiders[rec.socketIndex] == rec then session.socketRiders[rec.socketIndex] = nil end
	pcall(function() rec.socketPart:SetAttribute("OccupiedByUserId", 0) end)
	local hum = riderChar:FindFirstChildOfClass("Humanoid")
	if hum then pcall(function() hum.EvaluateStateMachine = rec.savedEvalStateMachine end) end
	for part, prev in pairs(rec.savedParts) do
		pcall(function()
			part.CanCollide, part.Massless = prev.canCollide, prev.massless
			part:SetAttribute("WasCanCollideEnabledBeforeWeld", nil)
		end)
	end
	pcall(function()
		riderChar:SetAttribute("MountToolLock", false)
		riderChar:SetAttribute("MountedOnBeast", nil)
		riderChar:SetAttribute("WasCanCollideEnabledBeforeWeld", nil)
	end)
	return true
end

function BeastRigGeometry.dismountAllAllies(beastChar: Model): number
	local session = activeMountSessions[beastChar]
	if not session then return 0 end
	local toDismount: { Model } = {}
	for _, rec in pairs(session.socketRiders) do
		table.insert(toDismount, rec.riderChar)
	end
	local count = 0
	for _, rider in ipairs(toDismount) do
		if BeastRigGeometry.dismountAllyFromBeast(rider) then
			count += 1
		end
	end
	return count
end

function BeastRigGeometry.destroyDorsalMountRig(beastChar: Model)
	BeastRigGeometry.dismountAllAllies(beastChar)
	local session = activeMountSessions[beastChar]
	if session then
		activeMountSessions[beastChar] = nil
		disconnectList(session.conns)
		pcall(function() session.hrp.RootPriority = session.savedRootPriority end)
		pcall(function() session.rig.weldModel:Destroy() end)
	else
		local leftover = beastChar:FindFirstChild("TarosBeastMountWeldModel")
		if leftover then leftover:Destroy() end
	end
end

function BeastRigGeometry.createDorsalMountRig(beastChar: Model, beastPlayer: Player?, scaleMult: number?): DorsalMountRig?
	BeastRigGeometry.destroyDorsalMountRig(beastChar)
	local hrp = beastChar:FindFirstChild("HumanoidRootPart")
	local torso = (beastChar:FindFirstChild("UpperTorso") or beastChar:FindFirstChild("Torso") or hrp)
	if not hrp or not hrp:IsA("BasePart") or not torso or not torso:IsA("BasePart") then return nil end

	local savedPri = 0
	pcall(function() savedPri = hrp.RootPriority end)
	pcall(function() hrp.RootPriority = 127 end)

	local rig = BeastRigGeometry.buildDorsalMountWeldModel(beastChar, torso, beastPlayer, scaleMult or 1.5)
	local conns: { RBXScriptConnection } = {}
	local hum = beastChar:FindFirstChildOfClass("Humanoid")
	if hum then
		local ok, c = pcall(function()
			return hum.Died:Connect(function() BeastRigGeometry.destroyDorsalMountRig(beastChar) end)
		end)
		if ok and c then table.insert(conns, c) end
	end
	local okD, cD = pcall(function()
		return beastChar.Destroying:Connect(function() BeastRigGeometry.destroyDorsalMountRig(beastChar) end)
	end)
	if okD and cD then table.insert(conns, cD) end

	activeMountSessions[beastChar] = { rig = rig, hrp = hrp, savedRootPriority = savedPri, socketRiders = {}, conns = conns }
	return rig
end

function BeastRigGeometry.mountAllyOnBeast(beastChar: Model, riderChar: Model, socketIndex: number?, isMutualAllyFn: MutualAllyPredicate?): (boolean, string?)
	if beastChar == riderChar then return false, "CannotMountSelf" end
	if activeRiderRecords[riderChar] then return false, "AlreadyMounted" end
	local session = activeMountSessions[beastChar]
	if not session then return false, "NoDorsalMountRig" end
	if isMutualAllyFn and not isMutualAllyFn(beastChar, riderChar) then return false, "NotMutualAlly" end

	local riderHrp = riderChar:FindFirstChild("HumanoidRootPart")
	local riderHum = riderChar:FindFirstChildOfClass("Humanoid")
	if not riderHrp or not riderHrp:IsA("BasePart") or not riderHum then return false, "InvalidRiderRig" end

	local chosenIdx: number? = nil
	if socketIndex ~= nil then
		if socketIndex >= 1 and socketIndex <= BeastRigGeometry.MAX_MOUNT_ALLIES and not session.socketRiders[socketIndex] then chosenIdx = socketIndex end
	else
		for i = 1, BeastRigGeometry.MAX_MOUNT_ALLIES do
			if not session.socketRiders[i] then
				chosenIdx = i
				break
			end
		end
	end
	if not chosenIdx then return false, "MountFull" end

	local sockPart = session.rig.passengerSockets[chosenIdx]
	if not sockPart then return false, "SocketMissing" end

	local savedEval = true
	pcall(function() savedEval = riderHum.EvaluateStateMachine end)
	pcall(function() riderHum.EvaluateStateMachine = false end)
	pcall(function() riderHum:UnequipTools() end)
	for _, child in ipairs(riderChar:GetChildren()) do
		if child:IsA("Tool") then ejectMountedRiderTool(riderChar, child) end
	end

	local savedParts: { [BasePart]: SavedPartMountState } = {}
	for _, desc in ipairs(riderChar:GetDescendants()) do
		if desc:IsA("BasePart") then
			savedParts[desc] = { canCollide = desc.CanCollide, massless = desc.Massless }
			desc:SetAttribute("WasCanCollideEnabledBeforeWeld", true)
			desc.CanCollide = false
			desc.Massless = true
		end
	end
	riderHrp.CFrame = sockPart.CFrame * CFrame.new(0, 1.4, 0)

	local weld = Instance.new("WeldConstraint")
	weld.Name = "BeastSaddleRiderWeld"
	weld.Part0 = sockPart
	weld.Part1 = riderHrp
	weld.Parent = riderHrp

	local rConns: { RBXScriptConnection } = {}
	local okTool, cTool = pcall(function()
		return riderChar.ChildAdded:Connect(function(child: Instance)
			if child:IsA("Tool") and activeRiderRecords[riderChar] ~= nil then ejectMountedRiderTool(riderChar, child) end
		end)
	end)
	if okTool and cTool then table.insert(rConns, cTool) end
	local okDie, cDie = pcall(function()
		return riderHum.Died:Connect(function() BeastRigGeometry.dismountAllyFromBeast(riderChar) end)
	end)
	if okDie and cDie then table.insert(rConns, cDie) end
	local okDest, cDest = pcall(function()
		return riderChar.Destroying:Connect(function() BeastRigGeometry.dismountAllyFromBeast(riderChar) end)
	end)
	if okDest and cDest then table.insert(rConns, cDest) end

	local rec: RiderMountRecord = { beastChar = beastChar, riderChar = riderChar, socketIndex = chosenIdx, socketPart = sockPart, weld = weld, savedEvalStateMachine = savedEval, savedParts = savedParts, conns = rConns }
	session.socketRiders[chosenIdx] = rec
	activeRiderRecords[riderChar] = rec

	local riderUserId = 0
	pcall(function()
		local rp = Players:GetPlayerFromCharacter(riderChar)
		if rp then riderUserId = rp.UserId end
	end)
	sockPart:SetAttribute("OccupiedByUserId", riderUserId)
	riderChar:SetAttribute("MountToolLock", true)
	riderChar:SetAttribute("MountedOnBeast", beastChar.Name)
	riderChar:SetAttribute("WasCanCollideEnabledBeforeWeld", true)
	return true, nil
end

function BeastRigGeometry.getMountedAllies(beastChar: Model): { Model }
	local out: { Model } = {}
	local session = activeMountSessions[beastChar]
	if not session then return out end
	for i = 1, BeastRigGeometry.MAX_MOUNT_ALLIES do
		local rec = session.socketRiders[i]
		if rec then table.insert(out, rec.riderChar) end
	end
	return out
end

return BeastRigGeometry
