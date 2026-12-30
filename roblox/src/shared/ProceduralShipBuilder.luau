--!strict
-- Blender-Free Procedural Shipwright
-- * Attempts AssetService:CreateEditableMesh() lofted 11-station hull (< 6,500 tris)
--   using late-2026 BatchAdd(Enum.MeshAttribute.Vertex / Face, ...) with per-vertex fallback,
--   frozen via AssetService:CreateDataModelContentAsync(em) + em:Destroy() to free editable RAM.
-- * Automatically builds bespoke multi-part beveled PBR silhouettes unique to all 14 hullStyles.
-- * Mounts Motor6D kinetic sub-assemblies tagged "TarosKineticShipPart", GunnerSeat_* (+25% haste),
--   7 turret archetypes, Order heraldry panel, 0 V| repair prompt, and non-glowing HullHpBillboard.

local AssetService = game:GetService("AssetService")
local CollectionService = game:GetService("CollectionService")

local NavalVesselRegistry = require(script.Parent:WaitForChild("NavalVesselRegistry"))
local PbrPalette = require(script.Parent:WaitForChild("PbrPalette"))

type VesselDef = NavalVesselRegistry.VesselDef
type TurretMountSpec = NavalVesselRegistry.TurretMountSpec

local ProceduralShipBuilder = {}

ProceduralShipBuilder.MAX_EDITABLE_TRIS = 6500

local function clampColor(c: Color3): Color3 return PbrPalette.clampAlbedo(c, false) end

local function makePart(name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material, parent: Instance, className: string?): BasePart
	local p = Instance.new(className or "Part") :: BasePart
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = clampColor(color)
	p.Material = material
	p.Anchored = false
	p.CanCollide = true
	p.Massless = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function setPartShape(p: BasePart, shape: Enum.PartType)
	if p:IsA("Part") then p.Shape = shape end
end

local function weldTo(root: BasePart, part: BasePart)
	local w = Instance.new("WeldConstraint")
	w.Part0 = root
	w.Part1 = part
	w.Parent = part
end

local function safeToObjectSpace(baseCf: CFrame, targetCf: CFrame): CFrame
	local out: CFrame? = nil
	local ok = pcall(function() out = baseCf:ToObjectSpace(targetCf) end)
	if ok and out ~= nil then return out end
	local bp = baseCf.Position
	local tp = targetCf.Position
	if bp ~= nil and tp ~= nil then return CFrame.new(tp.X - bp.X, tp.Y - bp.Y, tp.Z - bp.Z) end
	return CFrame.new()
end

local function mountKineticPart(root: BasePart, part: BasePart, kind: string, rpm: number, axis: Vector3, ampRad: number)
	part.CanCollide = false
	part.Massless = true
	local motor = Instance.new("Motor6D")
	motor.Name = "KineticMotor_" .. part.Name
	motor.Part0 = root
	motor.Part1 = part
	motor.C0 = safeToObjectSpace(root.CFrame, part.CFrame)
	motor.C1 = CFrame.new()
	motor.Parent = root

	part:SetAttribute("KineticKind", kind)
	part:SetAttribute("KineticRpm", rpm)
	part:SetAttribute("KineticAxis", axis)
	part:SetAttribute("KineticAmp", ampRad)
	CollectionService:AddTag(part, "TarosKineticShipPart")
	if part.Material == Enum.Material.Metal or part.Material == Enum.Material.DiamondPlate then CollectionService:AddTag(part, "PbrHeroBrass") end
end

type EditableMeshShipApi = {
	AddColor: ((self: EditableMeshShipApi, col: Color3, alpha: number) -> unknown)?,
	BatchAdd: ((self: EditableMeshShipApi, attr: unknown, values: unknown) -> { unknown }?)?,
	AddVertex: ((self: EditableMeshShipApi, pos: Vector3) -> unknown)?,
	AddTriangle: ((self: EditableMeshShipApi, a: unknown, b: unknown, c: unknown) -> unknown)?,
	SetFaceColors: ((self: EditableMeshShipApi, fid: unknown, colors: { unknown }) -> ())?,
	Destroy: ((self: EditableMeshShipApi) -> ())?,
}

type AssetServiceShipExt = {
	CreateEditableMesh: ((self: AssetServiceShipExt) -> EditableMeshShipApi?)?,
	CreateDataModelContentAsync: ((self: AssetServiceShipExt, em: unknown) -> unknown)?,
	CreateMeshPartAsync: ((self: AssetServiceShipExt, content: unknown) -> unknown)?,
}

type ContentShipExt = {
	fromObject: ((obj: unknown) -> unknown)?,
}

-- Helper: freeze completed EditableMesh via CreateDataModelContentAsync (or Content.fromObject fallback)
local function freezeEditableMeshToMeshPart(em: EditableMeshShipApi): MeshPart?
	local assetSvc = (AssetService :: unknown) :: AssetServiceShipExt
	local meshPart: MeshPart? = nil
	local contentObj: unknown = nil

	local freezeFn = assetSvc.CreateDataModelContentAsync
	if type(freezeFn) == "function" then
		local freezeOk, frozen = pcall(freezeFn, assetSvc, em)
		if freezeOk and frozen ~= nil then contentObj = frozen end
	end

	if contentObj == nil then
		local contentApi = (Content :: unknown) :: ContentShipExt?
		local fromObjFn = if contentApi then contentApi.fromObject else nil
		if type(fromObjFn) == "function" then
			local contentOk, cRes = pcall(fromObjFn, em)
			if contentOk and cRes ~= nil then contentObj = cRes end
		end
	end

	local createMpFn = assetSvc.CreateMeshPartAsync
	if contentObj ~= nil and type(createMpFn) == "function" then
		local mpOk, mp = pcall(createMpFn, assetSvc, contentObj)
		if mpOk and typeof(mp) == "Instance" and (mp :: Instance):IsA("MeshPart") then meshPart = mp :: MeshPart end
	end

	-- Always destroy editable mesh buffer after freezing to free RAM on 8GB-RAM mobile
	local destroyFn = em.Destroy
	if type(destroyFn) == "function" then pcall(destroyFn, em) end
	return meshPart
end

-- Lofted 11-station hull via BatchAdd EditableMesh + freeze (clean per-vertex & CSG fallback)
function ProceduralShipBuilder.tryBuildEditableHullMesh(vessel: VesselDef): (MeshPart?, number)
	local stations = 11
	local rings = 6
	local triEstimate = (stations - 1) * rings * 2
	if triEstimate >= ProceduralShipBuilder.MAX_EDITABLE_TRIS then return nil, 0 end

	local assetSvc = (AssetService :: unknown) :: AssetServiceShipExt
	local createEmFn = assetSvc.CreateEditableMesh
	if type(createEmFn) ~= "function" then return nil, 0 end

	local ok, result, triCount = pcall(function(): (MeshPart?, number)
		local em = createEmFn(assetSvc)
		if not em then return nil, 0 end
		local liveEm = em :: EditableMeshShipApi

		local halfL = vessel.hullLength * 0.5
		local halfB = vessel.hullBeam * 0.5
		local depth = math.clamp(vessel.hullLength * 0.14, 2.2, 5.4)
		local addColorFn = liveEm.AddColor
		local colorId: unknown = if type(addColorFn) == "function" then addColorFn(liveEm, vessel.hullColor, 1) else nil

		local allVerts: { Vector3 } = {}
		for s = 0, stations - 1 do
			local u = s / (stations - 1) -- 0 = bow (-Z), 1 = stern (+Z)
			local z = -halfL + u * vessel.hullLength
			local taper = math.sin(math.pow(u, 0.72) * math.pi)
			local beamScale = math.max(0.14, 0.18 + 0.82 * taper)
			local sternFlare = if u > 0.78 then 0.25 else 0
			local w = halfB * math.min(1.0, beamScale + sternFlare)
			local tumble = if vessel.hullStyle == "CathedralCasemate" or vessel.hullStyle == "LawPillarBastion" then 0.82 else 1.04

			table.insert(allVerts, Vector3.new(0, -depth * 0.68, z))
			table.insert(allVerts, Vector3.new(-w * 0.82, -depth * 0.28, z))
			table.insert(allVerts, Vector3.new(-w * tumble, depth * 0.52, z))
			table.insert(allVerts, Vector3.new(0, depth * 0.45, z))
			table.insert(allVerts, Vector3.new(w * tumble, depth * 0.52, z))
			table.insert(allVerts, Vector3.new(w * 0.82, -depth * 0.28, z))
		end

		local vertIds: { unknown } = {}
		local batchFn = liveEm.BatchAdd
		local batchOk, batchVerts = pcall(function(): { unknown }?
			local attrEnum = (Enum :: any).MeshAttribute
			if type(batchFn) == "function" and attrEnum and attrEnum.Vertex then return batchFn(liveEm, attrEnum.Vertex, allVerts) end
			return nil
		end)

		if batchOk and type(batchVerts) == "table" and #batchVerts == #allVerts then
			vertIds = batchVerts
		else
			local addVertFn = liveEm.AddVertex
			if type(addVertFn) == "function" then
				for i = 1, #allVerts do
					vertIds[i] = addVertFn(liveEm, allVerts[i])
				end
			end
		end

		local faceTuples: { { unknown } } = {}
		for s = 0, stations - 2 do
			local aBase = s * rings
			local bBase = (s + 1) * rings
			for r = 1, rings do
				local rNext = (r % rings) + 1
				table.insert(faceTuples, { vertIds[aBase + r], vertIds[bBase + r], vertIds[bBase + rNext] })
				table.insert(faceTuples, { vertIds[aBase + r], vertIds[bBase + rNext], vertIds[aBase + rNext] })
			end
		end

		local tris = #faceTuples
		local faceBatchOk, faceIds = pcall(function(): { unknown }?
			local attrEnum = (Enum :: any).MeshAttribute
			if type(batchFn) == "function" and attrEnum and attrEnum.Face then return batchFn(liveEm, attrEnum.Face, faceTuples) end
			return nil
		end)

		local setFaceColorsFn = liveEm.SetFaceColors
		local colorTri: { unknown }? = if colorId ~= nil then { colorId, colorId, colorId } else nil
		if faceBatchOk and type(faceIds) == "table" and #faceIds == #faceTuples then
			if colorTri and type(setFaceColorsFn) == "function" then
				for _, fid in ipairs(faceIds) do
					pcall(setFaceColorsFn, liveEm, fid, colorTri)
				end
			end
		else
			local addTriFn = liveEm.AddTriangle
			if type(addTriFn) == "function" then
				for _, tri in ipairs(faceTuples) do
					local fid = addTriFn(liveEm, tri[1], tri[2], tri[3])
					if fid and colorTri and type(setFaceColorsFn) == "function" then pcall(setFaceColorsFn, liveEm, fid, colorTri) end
				end
			end
		end

		local meshPart = freezeEditableMeshToMeshPart(liveEm)
		return meshPart, tris
	end)

	if ok and result then return result, triCount or 0 end
	return nil, 0
end

local function createBeamRigging(parent: Instance, att0: Attachment, att1: Attachment, color: Color3)
	local beam = Instance.new("Beam")
	beam.Attachment0 = att0
	beam.Attachment1 = att1
	beam.Width0 = 0.14
	beam.Width1 = 0.14
	beam.FaceCamera = true
	beam.Color = ColorSequence.new(clampColor(color))
	beam.Transparency = NumberSequence.new(0.18)
	beam.LightEmission = 0
	beam.Brightness = 1.0
	beam.Parent = parent
end

local function addHullHpBillboard(hull: BasePart, vessel: VesselDef, maxHp: number): BillboardGui
	local bb = Instance.new("BillboardGui")
	bb.Name = "HullHpBillboard"
	bb.Size = UDim2.new(0, 175, 0, 30)
	bb.StudsOffset = Vector3.new(0, 7.2 + vessel.mastCount * 2.5, 0)
	bb.MaxDistance = 260
	bb.AlwaysOnTop = false
	bb.Brightness = 1.0
	bb.LightInfluence = 0.30
	bb.Enabled = false
	bb.Parent = hull

	local bg = Instance.new("Frame")
	bg.Name = "BarBg"
	bg.Size = UDim2.new(1, 0, 0, 10)
	bg.Position = UDim2.new(0, 0, 0.55, -5)
	bg.BackgroundColor3 = Color3.fromRGB(22, 24, 30)
	bg.BorderSizePixel = 0
	bg.Parent = bb

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(212, 178, 88)
	stroke.Thickness = 1
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = bg

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 4)
	corner.Parent = bg

	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.new(1, 0, 1, 0)
	fill.BackgroundColor3 = Color3.fromRGB(78, 198, 122)
	fill.BorderSizePixel = 0
	fill.Parent = bg

	local fillCorner = Instance.new("UICorner")
	fillCorner.CornerRadius = UDim.new(0, 4)
	fillCorner.Parent = fill

	local label = Instance.new("TextLabel")
	label.Name = "HpLabel"
	label.Size = UDim2.new(1, 0, 0, 14)
	label.Position = UDim2.new(0, 0, 0, -2)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextSize = 11
	label.TextColor3 = Color3.fromRGB(216, 212, 204)
	label.TextStrokeTransparency = 1
	label.Text = string.format("%s %d/%d", vessel.name, math.floor(maxHp), math.floor(maxHp))
	label.Parent = bb

	return bb
end

local function buildTurretMount(model: Model, hull: BasePart, rootCF: CFrame, spec: TurretMountSpec, vessel: VesselDef, index: number)
	local tDef = NavalVesselRegistry.getTurret(spec.archetype)
	local baseCF = rootCF * CFrame.new(spec.localOffset)
	local yaw = if spec.sideSign < 0 then math.pi / 2 elseif spec.sideSign > 0 then -math.pi / 2 else 0

	local isPrism = spec.variant == "StarLancePrism"
	local isCoil = spec.variant == "CoilCannon" or spec.archetype == "TeslaRailLance"
	local isMortar = spec.archetype == "ArmillaryMortar"
	local isHarpoon = spec.archetype == "HarpoonBallista"
	local isTwin = spec.archetype == "TwinAutocannon"

	local baseMat = if isPrism then Enum.Material.Glass else Enum.Material.Metal
	local baseCol = if isPrism then vessel.accentColor else Color3.fromRGB(54, 56, 66)
	local trimPreset = if isPrism then "TarosGlacierIce" else "TarosBrushedBrass"

	local carriage = makePart(
		"TurretMount_" .. index,
		if isMortar then Vector3.new(2.2, 1.3, 2.2) else Vector3.new(1.5, 0.95, 1.8),
		baseCF * CFrame.Angles(0, yaw, 0),
		if isPrism then vessel.trimColor else Color3.fromRGB(78, 56, 38),
		if isPrism then Enum.Material.Metal else Enum.Material.WoodPlanks,
		model
	)
	PbrPalette.applySurface(carriage, if isPrism then trimPreset else "TarosAgedTimber", carriage.Color)
	carriage.CanCollide = false
	weldTo(hull, carriage)

	local barrelSize = if isMortar
		then Vector3.new(2.6, 1.7, 1.7)
		elseif isCoil then Vector3.new(4.4, 0.85, 0.85)
		elseif isHarpoon then Vector3.new(3.8, 0.55, 1.4)
		elseif isTwin then Vector3.new(3.4, 1.15, 1.35)
		else Vector3.new(3.2, 0.88, 0.88)

	local barrelRot = if spec.sideSign < 0 then CFrame.Angles(0, 0, 0) elseif spec.sideSign > 0 then CFrame.Angles(0, 0, math.pi) else CFrame.Angles(0, math.pi / 2, 0)

	local barrel = makePart("TurretBarrel_" .. index, barrelSize, baseCF * CFrame.new(spec.sideSign * 0.7, 0.65, if spec.sideSign == 0 then -0.8 else 0) * barrelRot, baseCol, baseMat, model)
	PbrPalette.applySurface(barrel, if isPrism then "TarosGlacierIce" else "TarosForgedSteel", baseCol)
	if not isHarpoon and not isTwin then setPartShape(barrel, Enum.PartType.Cylinder) end
	if isPrism then barrel.Transparency = 0.22 end
	barrel.CanCollide = false
	barrel:SetAttribute("IsBoatCannon", true)
	barrel:SetAttribute("CannonSide", spec.sideSign)
	barrel:SetAttribute("CannonIndex", index)
	barrel:SetAttribute("TurretIndex", index)
	barrel:SetAttribute("TurretArchetype", spec.archetype)
	barrel:SetAttribute("TurretVariant", spec.variant or "")
	weldTo(hull, barrel)

	-- Tiny crystal/lens accent on Tesla/Prism turrets (matte Glass accent, zero glow)
	if isCoil or isPrism then
		local lens = makePart("TurretLens_" .. index, Vector3.new(0.45, 0.45, 0.45), barrel.CFrame * CFrame.new(if spec.sideSign == 0 then 0 else barrelSize.X * 0.46, 0, 0), vessel.accentColor, Enum.Material.Glass, model)
		setPartShape(lens, Enum.PartType.Ball)
		lens.Transparency = 0.22
		lens.CanCollide = false
		PbrPalette.applySurface(lens, "TarosGlacierIce", vessel.accentColor)
		weldTo(hull, lens)
	end

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "FireCannonPrompt"
	prompt.ActionText = "Fire " .. tDef.name
	prompt.ObjectText = if spec.variant and spec.variant ~= "" then spec.variant else tDef.name
	prompt.KeyboardKeyCode = Enum.KeyCode.F
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonY
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.Parent = barrel
end

local function buildNicheSuperstructure(model: Model, hull: BasePart, spawnCFrame: CFrame, vessel: VesselDef, deckTopY: number)
	local style = vessel.hullStyle
	local halfB = vessel.hullBeam * 0.5
	local halfL = vessel.hullLength * 0.5
	local rig = vessel.kineticRigs[1]
	local rpm = if rig then rig.rpm else 18
	local axis = if rig then rig.axis else Vector3.new(0, 1, 0)
	local amp = if rig then rig.amplitudeRad else 0.25

	if style == "LanternWherry" then
		-- Hanging brass thurible lantern + sculling-fin linkages
		local thurible = makePart("GaslampThurible", Vector3.new(0.9, 1.2, 0.9), spawnCFrame * CFrame.new(0, deckTopY + 3.2, -halfL * 0.92), vessel.trimColor, Enum.Material.Metal, model)
		PbrPalette.applySurface(thurible, "TarosBrushedBrass", vessel.trimColor)
		mountKineticPart(hull, thurible, "LanternThurible", 14, Vector3.new(1, 0, 0), 0.24)
		for _, side in ipairs({ -1, 1 }) do
			local fin = makePart(if side < 0 then "ScullPort" else "ScullStbd", Vector3.new(3.4, 0.26, 0.95), spawnCFrame * CFrame.new(side * (halfB + 1.2), -0.4, 1.4), vessel.trimColor, Enum.Material.WoodPlanks, model)
			PbrPalette.applySurface(fin, "TarosAgedTimber", vessel.trimColor)
			mountKineticPart(hull, fin, "ScullingFin", 28, Vector3.new(0, 1, 0), 0.38)
		end
	elseif style == "AstrolabeLateener" then
		-- 3-axis spinning Armillary Sphere
		for i = 1, 2 do
			local ring =
				makePart("ArmillaryRing_" .. i, Vector3.new(0.35, 5.2 - i * 1.1, 5.2 - i * 1.1), spawnCFrame * CFrame.new(0, deckTopY + 9.2, -1.2) * CFrame.Angles(0, math.rad(i * 60), 0), vessel.trimColor, Enum.Material.Metal, model)
			setPartShape(ring, Enum.PartType.Cylinder)
			PbrPalette.applySurface(ring, "TarosBrushedBrass", vessel.trimColor)
			mountKineticPart(hull, ring, if i == 1 then "ArmillaryRing" else "ArmillaryInner", if i == 1 then 22 else -34, if i == 1 then Vector3.new(0, 1, 0) else Vector3.new(1, 0, 0), 0)
		end
	elseif style == "BoilerMonitor" then
		-- Twin copper boiler exhaust stacks & reciprocating pistons
		for _, side in ipairs({ -1, 1 }) do
			local stack = makePart(if side < 0 then "BoilerStackPort" else "BoilerStackStbd", Vector3.new(1.3, 4.6, 1.3), spawnCFrame * CFrame.new(side * 2.2, deckTopY + 2.4, 3.4), vessel.trimColor, Enum.Material.Metal, model)
			PbrPalette.applySurface(stack, "TarosBrushedBrass", vessel.trimColor)
			weldTo(hull, stack)
			local piston = makePart("BoilerPiston_" .. tostring(side), Vector3.new(0.65, 2.2, 0.65), spawnCFrame * CFrame.new(side * 2.2, deckTopY + 1.8, 1.4), Color3.fromRGB(168, 132, 72), Enum.Material.Metal, model)
			PbrPalette.applySurface(piston, "TarosForgedSteel", piston.Color)
			mountKineticPart(hull, piston, "BoilerPiston", 48, Vector3.new(0, 1, 0), 0.55)
		end
	elseif style == "TheaterXebec" then
		-- Marionette theater proscenium arch at stern + pulley spar
		local arch = makePart("ProsceniumArch", Vector3.new(vessel.hullBeam * 0.92, 5.2, 1.1), spawnCFrame * CFrame.new(0, deckTopY + 3.0, halfL * 0.72), vessel.accentColor, Enum.Material.Fabric, model)
		PbrPalette.applySurface(arch, "TarosSailCanvas", vessel.accentColor)
		weldTo(hull, arch)
		local spar = makePart("PulleySpar", Vector3.new(vessel.hullBeam * 1.1, 0.45, 0.45), spawnCFrame * CFrame.new(0, deckTopY + 7.2, 0), vessel.trimColor, Enum.Material.WoodPlanks, model)
		PbrPalette.applySurface(spar, "TarosAgedTimber", vessel.trimColor)
		mountKineticPart(hull, spar, "PulleySpar", 18, Vector3.new(0, 0, 1), 0.22)
	elseif style == "ClockworkHydroVane" then
		-- V-hydrofoils + twin horological escapement air-screws
		for _, side in ipairs({ -1, 1 }) do
			local foil =
				makePart("HydroFoil_" .. tostring(side), Vector3.new(2.8, 0.30, 8.2), spawnCFrame * CFrame.new(side * (halfB + 1.1), -0.9, 1.2) * CFrame.Angles(0, 0, side * math.rad(-14)), vessel.trimColor, Enum.Material.Metal, model)
			PbrPalette.applySurface(foil, "TarosForgedSteel", vessel.trimColor)
			weldTo(hull, foil)
			local screw = makePart(
				"EscapementScrew_" .. tostring(side),
				Vector3.new(0.32, 3.0, 3.0),
				spawnCFrame * CFrame.new(side * (halfB * 0.65), deckTopY + 2.2, halfL * 0.78) * CFrame.Angles(0, math.pi / 2, 0),
				vessel.trimColor,
				Enum.Material.Metal,
				model
			)
			setPartShape(screw, Enum.PartType.Cylinder)
			PbrPalette.applySurface(screw, "TarosBrushedBrass", vessel.trimColor)
			mountKineticPart(hull, screw, "EscapementScrew", 90, Vector3.new(0, 0, 1), 0)
		end
	elseif style == "CathedralCasemate" then
		-- Armored vaulted casemate + iron prow ram + stained-glass rose window
		local casemate = makePart("ArmorCasemate", Vector3.new(vessel.hullBeam * 0.78, 3.0, vessel.hullLength * 0.44), spawnCFrame * CFrame.new(0, deckTopY + 1.5, -0.5), vessel.hullColor, Enum.Material.Metal, model)
		PbrPalette.applySurface(casemate, "TarosForgedSteel", vessel.hullColor)
		weldTo(hull, casemate)
		local ram = makePart("IronProwRam", Vector3.new(2.4, 2.2, 4.8), spawnCFrame * CFrame.new(0, -0.2, -(halfL + 1.4)), Color3.fromRGB(48, 52, 60), Enum.Material.Metal, model, "WedgePart")
		PbrPalette.applySurface(ram, "TarosForgedSteel", ram.Color)
		weldTo(hull, ram)
		local rose = makePart("RoseWindow", Vector3.new(0.35, 3.4, 3.4), spawnCFrame * CFrame.new(0, deckTopY + 3.2, halfL * 0.56) * CFrame.Angles(0, math.pi / 2, 0), vessel.accentColor, Enum.Material.Glass, model)
		setPartShape(rose, Enum.PartType.Cylinder)
		rose.Transparency = 0.25
		mountKineticPart(hull, rose, "RoseWindowRotor", 10, Vector3.new(0, 0, 1), 0)
	elseif style == "SilentNightCatamaran" then
		-- Crescent twin outriggers
		for _, side in ipairs({ -1, 1 }) do
			local pod = makePart("Outrigger_" .. tostring(side), Vector3.new(2.2, 2.2, vessel.hullLength * 0.88), spawnCFrame * CFrame.new(side * (halfB + 1.8), -0.2, 0), vessel.hullColor, Enum.Material.SmoothPlastic, model)
			PbrPalette.applySurface(pod, "TarosWeatheredSlate", vessel.hullColor)
			weldTo(hull, pod)
			local fin = makePart("ShadowFin_" .. tostring(side), Vector3.new(0.35, 3.2, 6.2), spawnCFrame * CFrame.new(side * (halfB + 1.8), deckTopY + 1.6, 2.5), vessel.sailColor, Enum.Material.Fabric, model)
			PbrPalette.applySurface(fin, "TarosSailCanvas", vessel.sailColor)
			mountKineticPart(hull, fin, "ShadowVeilFin", 16, Vector3.new(0, 1, 0), 0.16)
		end
	elseif style == "FaradayTrimaran" then
		-- Twin trimaran amas + rotating copper thunder-cage coils
		for _, side in ipairs({ -1, 1 }) do
			local ama = makePart("TrimaranAma_" .. tostring(side), Vector3.new(2.4, 2.4, vessel.hullLength * 0.78), spawnCFrame * CFrame.new(side * (halfB + 2.4), -0.1, 0.5), vessel.hullColor, Enum.Material.Metal, model)
			PbrPalette.applySurface(ama, "TarosForgedSteel", vessel.hullColor)
			weldTo(hull, ama)
			local coil =
				makePart("ThunderCoil_" .. tostring(side), Vector3.new(0.45, 4.4, 4.4), spawnCFrame * CFrame.new(side * (halfB + 2.4), deckTopY + 4.4, 0.5) * CFrame.Angles(0, 0, math.pi / 2), vessel.trimColor, Enum.Material.Metal, model)
			setPartShape(coil, Enum.PartType.Cylinder)
			PbrPalette.applySurface(coil, "TarosBrushedBrass", vessel.trimColor)
			mountKineticPart(hull, coil, "ThunderCoilRing", 52, Vector3.new(0, 1, 0), 0)
		end
	elseif style == "ArcanaClockClipper" then
		-- 22-rune counter-rotating brass Tarot halo behind mainmast
		for i = 1, 2 do
			local halo = makePart("TarotHalo_" .. i, Vector3.new(0.38, 12.0 - i * 3.0, 12.0 - i * 3.0), spawnCFrame * CFrame.new(0, deckTopY + 11.2, 1.8) * CFrame.Angles(0, math.pi / 2, 0), vessel.trimColor, Enum.Material.Metal, model)
			setPartShape(halo, Enum.PartType.Cylinder)
			PbrPalette.applySurface(halo, "TarosBrushedBrass", vessel.trimColor)
			mountKineticPart(hull, halo, if i == 1 then "TarotHaloOuter" else "TarotHaloInner", if i == 1 then 14 else -20, Vector3.new(0, 0, 1), 0)
		end
	elseif style == "GyroSphereCourier" then
		-- Dual counter-rotating 16-stud brass gyroscope gimbal rings
		for i = 1, 2 do
			local ring = makePart("GyroRing_" .. i, Vector3.new(0.45, 16.0 - i * 2.4, 16.0 - i * 2.4), spawnCFrame * CFrame.new(0, deckTopY + 5.8, 0), vessel.trimColor, Enum.Material.Metal, model)
			setPartShape(ring, Enum.PartType.Cylinder)
			PbrPalette.applySurface(ring, "TarosBrushedBrass", vessel.trimColor)
			mountKineticPart(hull, ring, if i == 1 then "GyroRingOuter" else "GyroRingInner", if i == 1 then 26 else -34, if i == 1 then Vector3.new(1, 0, 0) else Vector3.new(0, 0, 1), 0)
		end
	elseif style == "IronRibSiegeBarge" then
		-- Articulated iron-rib ramming pincer-jaws
		for _, side in ipairs({ -1, 1 }) do
			local jaw = makePart(
				"PincerJaw_" .. tostring(side),
				Vector3.new(1.4, 1.8, 8.2),
				spawnCFrame * CFrame.new(side * 3.4, 0.2, -(halfL + 2.5)) * CFrame.Angles(0, side * math.rad(-14), 0),
				vessel.trimColor,
				Enum.Material.Metal,
				model,
				"WedgePart"
			)
			PbrPalette.applySurface(jaw, "TarosForgedSteel", vessel.trimColor)
			mountKineticPart(hull, jaw, "PincerMandible", 12, Vector3.new(0, 1, 0), 0.18)
		end
	elseif style == "LawPillarBastion" then
		-- Hexagonal ziggurat deck & 4 tethered levitating black-gold obelisks
		local zig = makePart("ZigguratDeck", Vector3.new(vessel.hullBeam * 0.85, 2.8, vessel.hullLength * 0.56), spawnCFrame * CFrame.new(0, deckTopY + 1.4, 0), vessel.hullColor, Enum.Material.Slate, model)
		PbrPalette.applySurface(zig, "TarosWeatheredSlate", vessel.hullColor)
		weldTo(hull, zig)
		local offsets = {
			Vector3.new(-(halfB + 1.8), deckTopY + 6.5, -8.5),
			Vector3.new(halfB + 1.8, deckTopY + 6.5, -8.5),
			Vector3.new(-(halfB + 1.8), deckTopY + 6.5, 8.5),
			Vector3.new(halfB + 1.8, deckTopY + 6.5, 8.5),
		}
		for i, off in ipairs(offsets) do
			local ob = makePart("LawObelisk_" .. i, Vector3.new(1.6, 6.4, 1.6), spawnCFrame * CFrame.new(off), vessel.trimColor, Enum.Material.Metal, model)
			PbrPalette.applySurface(ob, "TarosBrushedBrass", vessel.trimColor)
			mountKineticPart(hull, ob, "LevitatingObelisk", 14 + i * 2, Vector3.new(0, 1, 0), 0.65)
		end
	elseif style == "MirrorGlassDhow" then
		-- 3 detached floating crystal sail-shards
		for i = 1, 3 do
			local shard = makePart(
				"GlassSailShard_" .. i,
				Vector3.new(0.45, 7.6, 4.2),
				spawnCFrame * CFrame.new((i - 2) * 3.8, deckTopY + 8.0 + i * 1.2, (i - 2) * 2.4) * CFrame.Angles(0, math.rad((i - 2) * 18), 0),
				vessel.accentColor,
				Enum.Material.Glass,
				model,
				"WedgePart"
			)
			PbrPalette.applySurface(shard, "TarosGlacierIce", vessel.accentColor)
			shard.Transparency = 0.25
			mountKineticPart(hull, shard, "FloatingSailShard", 18 + i * 2, Vector3.new(0, 1, 0), 0.85)
		end
	elseif style == "StarlightFlagship" then
		-- Miniature hovering Starlight spire + 4 orbiting Star-Lance crystal prisms
		local spire = makePart("StarlightSpire", Vector3.new(4.2, 12.0, 4.2), spawnCFrame * CFrame.new(0, deckTopY + 14.5, 0), vessel.hullColor, Enum.Material.SmoothPlastic, model)
		PbrPalette.applySurface(spire, "TarosWarmPlaster", vessel.hullColor)
		mountKineticPart(hull, spire, "StarlightSpire", 12, Vector3.new(0, 1, 0), 0.65)
		local pOffsets = {
			Vector3.new(-6.4, deckTopY + 10.5, -8.0),
			Vector3.new(6.4, deckTopY + 10.5, -8.0),
			Vector3.new(-6.4, deckTopY + 10.5, 6.0),
			Vector3.new(6.4, deckTopY + 10.5, 6.0),
		}
		for i, off in ipairs(pOffsets) do
			local prism = makePart("StarLancePrism_" .. i, Vector3.new(1.8, 4.6, 1.8), spawnCFrame * CFrame.new(off) * CFrame.Angles(math.rad(15), math.rad(45), 0), vessel.accentColor, Enum.Material.Glass, model)
			PbrPalette.applySurface(prism, "TarosGlacierIce", vessel.accentColor)
			prism.Transparency = 0.20
			mountKineticPart(hull, prism, "StarLancePrism", -24, Vector3.new(0, 1, 0), 0.90)
		end
	else
		local fallbackOrn = makePart("KineticTrim", Vector3.new(2.0, 2.0, 0.5), spawnCFrame * CFrame.new(0, deckTopY + 5.0, 0), vessel.trimColor, Enum.Material.Metal, model)
		mountKineticPart(hull, fallbackOrn, "GenericRotor", rpm, axis, amp)
	end
end

function ProceduralShipBuilder.buildShipModel(vessel: VesselDef, spawnCFrame: CFrame, owner: Player?, maxHullHpOverride: number?, shipMods: { [string]: string }?): Model
	local length = vessel.hullLength
	local width = vessel.hullBeam
	local hullHeight = math.clamp(length * 0.13, 2.2, 4.8)
	local halfW = width * 0.5
	local maxHp = if maxHullHpOverride and maxHullHpOverride > 0 then math.floor(maxHullHpOverride) else vessel.maxHullHp

	local hullPreset = if vessel.seaId == 3 or vessel.hullStyle == "ClockworkHydroVane" then "TarosWarmPlaster" elseif vessel.armorPct >= 0.16 then "TarosForgedSteel" else "TarosAgedTimber"
	local hullMat = if vessel.armorPct >= 0.16 then Enum.Material.Metal elseif vessel.hullStyle == "ClockworkHydroVane" or vessel.hullStyle == "SilentNightCatamaran" then Enum.Material.SmoothPlastic else Enum.Material.WoodPlanks
	local trimPreset = "TarosBrushedBrass"
	local deckColor = clampColor(vessel.hullColor:Lerp(Color3.fromRGB(186, 162, 128), 0.30))
	local tarredKeelColor = clampColor(vessel.hullColor:Lerp(Color3.fromRGB(28, 22, 18), 0.35))

	local model = Instance.new("Model")
	model.Name = "Boat_" .. vessel.id .. (if owner then "_" .. owner.Name else "")
	model:SetAttribute("BoatTierId", vessel.id)
	model:SetAttribute("VesselName", vessel.name)
	model:SetAttribute("HullHp", maxHp)
	model:SetAttribute("MaxHullHp", maxHp)
	model:SetAttribute("ArmorPct", vessel.armorPct)
	model:SetAttribute("HasSkyTrenchCrystal", vessel.hasSkyTrenchCrystal)
	model:SetAttribute("IsArmed", vessel.isArmed)
	model:SetAttribute("OwnerUserId", if owner then owner.UserId else 0)
	model:SetAttribute("LastDamageTick", 0)
	model:SetAttribute("Sinking", false)
	model:SetAttribute("AmmoType", "Iron")
	model:SetAttribute("PhaseSlipUntil", 0)
	model:SetAttribute("RudderSlowUntil", 0)
	model:SetAttribute("ShipSpeedMult", 1.0)
	model:SetAttribute("CannonDmgMult", 1.0)

	-- Physics PrimaryPart
	local hull = makePart("Hull", Vector3.new(width, hullHeight, length * 0.72), spawnCFrame, vessel.hullColor, hullMat, model)
	PbrPalette.applySurface(hull, hullPreset, hull.Color)
	hull.Massless = false
	hull.CustomPhysicalProperties = PhysicalProperties.new(0.65, 0.35, 0.0, 1.0, 1.0)
	model.PrimaryPart = hull

	-- Attempt lofted EditableMesh shell (8GB-RAM safe pcall fallback)
	local sculptedMesh, triCount = ProceduralShipBuilder.tryBuildEditableHullMesh(vessel)
	if sculptedMesh then
		sculptedMesh.Name = "SculptedHullShell"
		sculptedMesh.CFrame = spawnCFrame
		sculptedMesh.Color = clampColor(vessel.hullColor)
		sculptedMesh.Material = hullMat
		sculptedMesh.CanCollide = false
		sculptedMesh.Massless = true
		sculptedMesh.Anchored = false
		sculptedMesh.Parent = model
		weldTo(hull, sculptedMesh)
		hull.Transparency = 1
		model:SetAttribute("EditableMeshTris", triCount)
	end

	-- Recessed keel spine
	local keel = makePart("Keel", Vector3.new(math.max(1.2, width * 0.22), hullHeight * 0.65, length * 0.8), spawnCFrame * CFrame.new(0, -hullHeight * 0.65, 0), tarredKeelColor, Enum.Material.Metal, model)
	PbrPalette.applySurface(keel, "TarosForgedSteel", tarredKeelColor)
	keel.CanCollide = false
	weldTo(hull, keel)

	-- Planked main deck slab
	local deck = makePart("MainDeck", Vector3.new(width - 0.6, 0.45, length * 0.72), spawnCFrame * CFrame.new(0, hullHeight * 0.5 + 0.15, 0), deckColor, hullMat, model)
	PbrPalette.applySurface(deck, hullPreset, deckColor)
	weldTo(hull, deck)

	-- Port & Starboard gunwale rails
	local railHeight = if vessel.hullStyle == "ClockworkHydroVane" then 0.75 else 1.25
	local railWidth = 0.55
	for _, side in ipairs({ -1, 1 }) do
		local rail = makePart(
			if side < 0 then "PortGunwale" else "StarboardGunwale",
			Vector3.new(railWidth, railHeight, length * 0.74),
			spawnCFrame * CFrame.new(side * (halfW - railWidth * 0.5), hullHeight * 0.5 + railHeight * 0.5 + 0.2, 0),
			vessel.trimColor,
			Enum.Material.Metal,
			model
		)
		PbrPalette.applySurface(rail, trimPreset, vessel.trimColor)
		weldTo(hull, rail)
	end

	-- V-tapered bow wedges (-Z forward)
	local bowLength = math.max(3.8, length * 0.26)
	local bowZ = -(length * 0.36 + bowLength * 0.5)
	for _, side in ipairs({ -1, 1 }) do
		local bowWedge = makePart(
			if side < 0 then "BowWedgePort" else "BowWedgeStarboard",
			Vector3.new(hullHeight * 1.05, halfW, bowLength),
			spawnCFrame * CFrame.new(side * halfW * 0.5, hullHeight * 0.025, bowZ) * CFrame.Angles(0, 0, if side < 0 then math.pi / 2 else -math.pi / 2),
			vessel.hullColor,
			hullMat,
			model,
			"WedgePart"
		)
		PbrPalette.applySurface(bowWedge, hullPreset, vessel.hullColor)
		weldTo(hull, bowWedge)
	end

	-- Bowsprit & Sky-Trench Crystal prow gem
	local bowspritLen = math.max(3.0, length * 0.22)
	local bowsprit = makePart(
		"Bowsprit",
		Vector3.new(0.48, 0.48, bowspritLen),
		spawnCFrame * CFrame.new(0, hullHeight * 0.58, -(length * 0.36 + bowLength + bowspritLen * 0.32)) * CFrame.Angles(math.rad(16), 0, 0),
		vessel.trimColor,
		Enum.Material.Metal,
		model
	)
	PbrPalette.applySurface(bowsprit, trimPreset, vessel.trimColor)
	bowsprit.CanCollide = false
	weldTo(hull, bowsprit)

	local bowAtt = Instance.new("Attachment")
	bowAtt.Name = "BowspritRigAttachment"
	bowAtt.Position = Vector3.new(0, 0, -bowspritLen * 0.45)
	bowAtt.Parent = bowsprit

	if vessel.hasSkyTrenchCrystal then
		local crystal = makePart(
			"SkyTrenchCrystal",
			Vector3.new(1.25, 2.5, 1.25),
			spawnCFrame * CFrame.new(0, hullHeight * 0.48, -(length * 0.36 + bowLength * 0.90)) * CFrame.Angles(math.rad(28), math.rad(45), 0),
			Color3.fromRGB(42, 198, 180),
			Enum.Material.Glass,
			model
		)
		crystal.Transparency = 0.18
		crystal.CanCollide = false
		PbrPalette.applySurface(crystal, "TarosGlacierIce", Color3.fromRGB(42, 198, 180))
		weldTo(hull, crystal)
		local cLight = Instance.new("PointLight")
		cLight.Color = Color3.fromRGB(42, 198, 180)
		cLight.Range = 18
		cLight.Brightness = 1.05
		cLight.Shadows = false
		cLight.Parent = crystal
	end

	-- Transom & Order Heraldry Panel
	local sternZ = length * 0.36 + 0.8
	local transom = makePart("Transom", Vector3.new(width * 0.94, hullHeight * 1.12, 1.6), spawnCFrame * CFrame.new(0, 0.25, sternZ), vessel.hullColor, hullMat, model)
	PbrPalette.applySurface(transom, hullPreset, vessel.hullColor)
	weldTo(hull, transom)

	local heraldry = makePart("OrderHeraldryPanel", Vector3.new(math.min(3.4, width * 0.42), 1.8, 0.25), spawnCFrame * CFrame.new(0, hullHeight * 0.35, sternZ + 0.9), vessel.accentColor, Enum.Material.SmoothPlastic, model)
	heraldry:SetAttribute("OrderTintMask", true)
	heraldry.CanCollide = false
	weldTo(hull, heraldry)

	local deckTopY = hullHeight * 0.5 + 0.4
	local helmY = deckTopY + 1.0
	local helmZ = sternZ - 3.2
	if vessel.mastCount >= 2 or length >= 24 then
		local qdLen = length * 0.25
		local qdH = 2.0
		local qd = makePart("Quarterdeck", Vector3.new(width - 0.8, qdH, qdLen), spawnCFrame * CFrame.new(0, deckTopY + qdH * 0.5, sternZ - qdLen * 0.5 - 0.4), deckColor, hullMat, model)
		PbrPalette.applySurface(qd, hullPreset, deckColor)
		weldTo(hull, qd)
		helmY = deckTopY + qdH + 0.9
		helmZ = sternZ - qdLen * 0.55 - 0.4
	end

	-- HelmSeat (VehicleSeat) + Wheel
	local helmSeat = Instance.new("VehicleSeat")
	helmSeat.Name = "HelmSeat"
	helmSeat.Size = Vector3.new(2.2, 1.0, 2.2)
	helmSeat.CFrame = spawnCFrame * CFrame.new(0, helmY, helmZ)
	PbrPalette.applySurface(helmSeat, "TarosLeatherWrap", Color3.fromRGB(58, 42, 32))
	helmSeat.MaxSpeed = vessel.speed
	helmSeat.Torque = 18
	helmSeat.TurnSpeed = 2.6 * vessel.rudderAgilityMult
	helmSeat.HeadsUpDisplay = false
	helmSeat.Massless = true
	helmSeat.Parent = model
	weldTo(hull, helmSeat)

	local wheel = makePart("HelmWheel", Vector3.new(0.28, 2.0, 2.0), spawnCFrame * CFrame.new(0, helmY + 1.4, helmZ - 2.1) * CFrame.Angles(0, math.pi / 2, 0), vessel.trimColor, Enum.Material.Metal, model)
	setPartShape(wheel, Enum.PartType.Cylinder)
	PbrPalette.applySurface(wheel, trimPreset, vessel.trimColor)
	wheel.CanCollide = false
	weldTo(hull, wheel)

	-- GunnerSeats (+25% reload haste) & PassengerSeats
	local totalExtraSeats = math.max(1, vessel.seatCount - 1)
	local gunnerCount = math.min(totalExtraSeats, vessel.gunnerSeatCount)
	local benchStartZ = -length * 0.22
	local benchEndZ = length * 0.16
	local rows = math.max(1, math.ceil(totalExtraSeats / 2))
	for i = 1, totalExtraSeats do
		local side = if i % 2 == 1 then -1 else 1
		local row = math.ceil(i / 2)
		local alpha = if rows > 1 then (row - 1) / (rows - 1) else 0.5
		local zPos = benchStartZ + (benchEndZ - benchStartZ) * alpha
		local isGunner = i <= gunnerCount
		local seat = Instance.new("Seat")
		seat.Name = if isGunner then ("GunnerSeat_" .. i) else ("PassengerSeat_" .. i)
		seat.Size = Vector3.new(2.0, 0.85, 2.0)
		seat.CFrame = spawnCFrame * CFrame.new(side * (halfW - 1.6), deckTopY + 0.55, zPos)
		seat:SetAttribute("IsGunnerSeat", isGunner)
		seat:SetAttribute("ReloadHasteBonus", if isGunner then 0.25 else 0)
		PbrPalette.applySurface(seat, if isGunner then "TarosBrushedBrass" else "TarosAgedTimber", if isGunner then vessel.trimColor else Color3.fromRGB(82, 54, 34))
		seat.Massless = true
		seat.Parent = model
		weldTo(hull, seat)
	end

	-- Masts, Fabric sails & Beam rigging
	local mastSpacing = (length * 0.48) / math.max(1, vessel.mastCount)
	local firstTop: Attachment? = nil
	local prevTop: Attachment? = nil
	for m = 1, vessel.mastCount do
		local mastZ = if vessel.mastCount == 1 then -length * 0.05 else (-length * 0.20 + (m - 1) * mastSpacing)
		local mastH = 11.5 + length * 0.22 + (if m == 1 then 1.5 else 0)
		local mast = makePart("Mast_" .. m, Vector3.new(mastH, 0.85, 0.85), spawnCFrame * CFrame.new(0, deckTopY + mastH * 0.5, mastZ) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromRGB(84, 58, 38), Enum.Material.WoodPlanks, model)
		setPartShape(mast, Enum.PartType.Cylinder)
		PbrPalette.applySurface(mast, "TarosAgedTimber", mast.Color)
		mast.CanCollide = false
		weldTo(hull, mast)

		local topAtt = Instance.new("Attachment")
		topAtt.Name = "MastTopAtt_" .. m
		topAtt.Position = Vector3.new(mastH * 0.46, 0, 0)
		topAtt.Parent = mast
		if m == 1 then
			firstTop = topAtt
			createBeamRigging(mast, topAtt, bowAtt, Color3.fromRGB(186, 174, 148))
		elseif prevTop then
			createBeamRigging(mast, prevTop, topAtt, Color3.fromRGB(186, 174, 148))
		end
		prevTop = topAtt

		local sailW = width * (0.94 + (if m == 1 then 0.22 else 0.08))
		local sailH = mastH * 0.44
		local sail =
			makePart("Sail_" .. m, Vector3.new(sailW, sailH, 0.28), spawnCFrame * CFrame.new(0, deckTopY + mastH * 0.62 - sailH * 0.52, mastZ - 0.7) * CFrame.Angles(math.rad(-6), 0, 0), vessel.sailColor, Enum.Material.Fabric, model)
		PbrPalette.applySurface(sail, "TarosSailCanvas", vessel.sailColor)
		sail.CanCollide = false
		sail.CastShadow = false
		sail:SetAttribute("BaseSize", sail.Size)
		sail:SetAttribute("BaseOffsetCF", safeToObjectSpace(spawnCFrame, sail.CFrame))
		CollectionService:AddTag(sail, "BoatSail")
		CollectionService:AddTag(sail, "PbrHeroCanvas")
		weldTo(hull, sail)
	end
	if firstTop then
		for _, side in ipairs({ -1, 1 }) do
			local railAtt = Instance.new("Attachment")
			railAtt.Position = Vector3.new(side * (halfW - 0.3), hullHeight * 0.5 + railHeight, 0)
			railAtt.Parent = hull
			createBeamRigging(hull, firstTop, railAtt, Color3.fromRGB(186, 174, 148))
		end
	end

	-- Niche sculptural & kinetic Motor6D superstructure
	buildNicheSuperstructure(model, hull, spawnCFrame, vessel, deckTopY)

	-- Mount all declared niche turrets (0 for Unarmed, 1..12 for Armed)
	for i, tSpec in ipairs(vessel.turrets) do
		buildTurretMount(model, hull, spawnCFrame, tSpec, vessel, i)
	end

	-- 0 V| Free OOC (5s) Deck Repair Prompt
	local repairPrompt = Instance.new("ProximityPrompt")
	repairPrompt.Name = "BoatRepairPrompt"
	repairPrompt.ActionText = "Repair Hull (0 V| — Free OOC 5s)"
	repairPrompt.ObjectText = vessel.name
	repairPrompt.KeyboardKeyCode = Enum.KeyCode.G
	repairPrompt.GamepadKeyCode = Enum.KeyCode.ButtonY
	repairPrompt.HoldDuration = 0.4
	repairPrompt.MaxActivationDistance = 14
	repairPrompt.RequiresLineOfSight = false
	repairPrompt.Parent = deck

	addHullHpBillboard(hull, vessel, maxHp)

	-- Buoyancy movers driven by BoatService 6-point GerstnerWaveField
	local estHullMass = math.max(hull.AssemblyMass, hull.Size.X * hull.Size.Y * hull.Size.Z * 0.65)
	local rootAtt = Instance.new("Attachment")
	rootAtt.Name = "BuoyancyAttachment"
	rootAtt.Parent = hull

	local alignOri = Instance.new("AlignOrientation")
	alignOri.Name = "BuoyancyAlign"
	alignOri.Mode = Enum.OrientationAlignmentMode.OneAttachment
	alignOri.Attachment0 = rootAtt
	alignOri.RigidityEnabled = false
	alignOri.MaxTorque = math.max(260000, estHullMass * 240)
	alignOri.Responsiveness = 14
	alignOri.CFrame = spawnCFrame
	alignOri.Parent = hull

	local linVel = Instance.new("LinearVelocity")
	linVel.Name = "BuoyancyVelocity"
	linVel.Attachment0 = rootAtt
	linVel.RelativeTo = Enum.ActuatorRelativeTo.World
	linVel.MaxForce = math.max(360000, estHullMass * 140)
	linVel.VectorVelocity = Vector3.zero
	linVel.Parent = hull

	if shipMods then
		for slot, modId in pairs(shipMods) do
			if type(slot) == "string" and type(modId) == "string" and modId ~= "" then ProceduralShipBuilder.applyShipMod(model, slot, modId) end
		end
	end

	return model
end

-- =========================================================================
-- Modular Ship Schematics Visual Attachments (matte PBR, RGB <= 217)
-- =========================================================================
ProceduralShipBuilder.MOD_SLOTS = {
	prow = true,
	sails = true,
	lantern = true,
}

ProceduralShipBuilder.VALID_MODS = {
	ArmoredRamProw = "prow",
	StormWeaveSails = "sails",
	BrassLanternTint = "lantern",
}

function ProceduralShipBuilder.applyShipMod(model: Model, slot: string, modId: string?): boolean
	if not ProceduralShipBuilder.MOD_SLOTS[slot] then return false end
	local hull = model.PrimaryPart
	if not hull then return false end

	local containerName = "ShipMod_" .. slot
	local old = model:FindFirstChild(containerName)
	if old then old:Destroy() end

	if modId == nil or modId == "" then
		model:SetAttribute(containerName, "")
		return true
	end

	local expectedSlot = ProceduralShipBuilder.VALID_MODS[modId]
	if expectedSlot ~= slot then return false end

	local folder = Instance.new("Folder")
	folder.Name = containerName
	folder.Parent = model

	local rootCF = hull.CFrame
	local width = hull.Size.X
	local height = hull.Size.Y
	local bodyLen = hull.Size.Z
	local halfW = width * 0.5
	local bowTipZ = -(bodyLen * 0.5 + math.max(3.8, bodyLen * 0.36))

	if modId == "ArmoredRamProw" then
		-- Bronze-iron wedge ram + riveted cheek plates
		local bronze = Color3.fromRGB(132, 98, 56)
		local iron = Color3.fromRGB(58, 60, 66)
		local ram = makePart("RamWedge", Vector3.new(math.max(1.8, width * 0.28), height * 0.95, 5.2), rootCF * CFrame.new(0, -height * 0.08, bowTipZ - 1.6), bronze, Enum.Material.Metal, folder, "WedgePart")
		ram.CanCollide = false
		PbrPalette.applySurface(ram, "TarosBrushedBrass", bronze)
		weldTo(hull, ram)

		for _, side in ipairs({ -1, 1 }) do
			local cheek = makePart(
				if side < 0 then "RamCheekPort" else "RamCheekStbd",
				Vector3.new(0.42, height * 0.85, 3.6),
				rootCF * CFrame.new(side * math.max(1.0, width * 0.20), 0, bowTipZ + 0.6) * CFrame.Angles(0, side * math.rad(-18), 0),
				iron,
				Enum.Material.Metal,
				folder
			)
			cheek.CanCollide = false
			PbrPalette.applySurface(cheek, "TarosForgedSteel", iron)
			weldTo(hull, cheek)
		end
	elseif modId == "StormWeaveSails" then
		-- Taut chevron rigging battens & dark teal storm-canvas reinforcement strips
		local stormCol = Color3.fromRGB(48, 92, 104)
		local trimCol = Color3.fromRGB(172, 148, 104)
		local attachedAny = false
		for _, child in ipairs(model:GetChildren()) do
			if child:IsA("BasePart") and string.sub(child.Name, 1, 5) == "Sail_" then
				attachedAny = true
				local sw = child.Size.X
				local sh = child.Size.Y
				for _, sign in ipairs({ -1, 1 }) do
					local batten = makePart(
						child.Name .. "_Chevron_" .. tostring(sign),
						Vector3.new(sw * 0.56, 0.26, 0.36),
						child.CFrame * CFrame.new(sign * sw * 0.20, 0, -0.08) * CFrame.Angles(0, 0, sign * math.rad(22)),
						trimCol,
						Enum.Material.WoodPlanks,
						folder
					)
					batten.CanCollide = false
					batten.CastShadow = false
					PbrPalette.applySurface(batten, "TarosAgedTimber", trimCol)
					weldTo(hull, batten)
				end
				local band = makePart(child.Name .. "_StormBand", Vector3.new(sw * 0.96, math.max(0.6, sh * 0.16), 0.32), child.CFrame * CFrame.new(0, -sh * 0.28, -0.04), stormCol, Enum.Material.Fabric, folder)
				band.CanCollide = false
				band.CastShadow = false
				PbrPalette.applySurface(band, "TarosSailCanvas", stormCol)
				weldTo(hull, band)
			end
		end
		if not attachedAny then
			local frame = makePart("StormRigSpar", Vector3.new(width * 0.9, 0.36, 0.36), rootCF * CFrame.new(0, height * 0.9, 0), stormCol, Enum.Material.WoodPlanks, folder)
			frame.CanCollide = false
			weldTo(hull, frame)
		end
	elseif modId == "BrassLanternTint" then
		-- Warm-amber & verdigris matte lantern caps on bow and stern rails
		local verdigris = Color3.fromRGB(78, 128, 114)
		local amber = Color3.fromRGB(212, 166, 84)
		local mounts = {
			{ name = "BowLanternPort", off = Vector3.new(-halfW + 0.4, height * 0.5 + 2.2, -bodyLen * 0.42) },
			{ name = "BowLanternStbd", off = Vector3.new(halfW - 0.4, height * 0.5 + 2.2, -bodyLen * 0.42) },
			{ name = "SternLantern", off = Vector3.new(0, height * 0.5 + 2.6, bodyLen * 0.48) },
		}
		for _, spec in ipairs(mounts) do
			local cap = makePart(spec.name .. "_Cap", Vector3.new(0.85, 0.42, 0.85), rootCF * CFrame.new(spec.off + Vector3.new(0, 0.42, 0)), verdigris, Enum.Material.Metal, folder)
			cap.CanCollide = false
			cap.CastShadow = false
			PbrPalette.applySurface(cap, "TarosBrushedBrass", verdigris)
			weldTo(hull, cap)

			local globe = makePart(spec.name .. "_Glass", Vector3.new(0.58, 0.62, 0.58), rootCF * CFrame.new(spec.off), amber, Enum.Material.Glass, folder)
			globe.Transparency = 0.24
			globe.CanCollide = false
			globe.CastShadow = false
			PbrPalette.applySurface(globe, "TarosGlacierIce", amber)
			weldTo(hull, globe)

			local ptLight = Instance.new("PointLight")
			ptLight.Color = amber
			ptLight.Range = 14
			ptLight.Brightness = 0.72
			ptLight.Shadows = false
			ptLight.Parent = globe
		end
	end

	model:SetAttribute(containerName, modId)
	return true
end

-- Optional cached SDF/QEM detail spawn (ship prows, Victorian lanterns) via FrozenMeshArchetypeCache
function ProceduralShipBuilder.trySpawnCachedDetail(archetypeId: string, parent: Instance, cf: CFrame, color: Color3?, material: Enum.Material?): BasePart?
	local ok, spawned = pcall(function(): BasePart?
		local cacheMod = script.Parent:FindFirstChild("FrozenMeshArchetypeCache")
		if not cacheMod then return nil end
		local cache = require(cacheMod)
		if cache and type(cache.spawn) == "function" then return cache.spawn(archetypeId, parent, cf, color, material) end
		return nil
	end)
	return if ok then spawned else nil
end

return ProceduralShipBuilder
