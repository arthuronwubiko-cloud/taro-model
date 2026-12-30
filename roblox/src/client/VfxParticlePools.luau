--!strict
-- Reusable Client VFX Object Pools & EditableMesh Template Cache
-- Extracted from VfxController.luau so both modules stay well under 1,000 LOC.
-- Pools: Rings:40, Orbs:30, LightningSegs:40, Rocks:24, SlashArcs:20, Beams:16, DamageAnchors:16
-- Uses single per-frame Workspace:BulkMoveTo flush on Heartbeat (ZERO PostSimulation bindings!).
-- Strict matte visual guardrails: zero Neon, RGB <= 217, pure TarosStyleSheet tagging.

local AssetService = game:GetService("AssetService")
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

export type PoolEntry = {
	part: BasePart,
	inUse: boolean,
	token: number,
	activeTween: Tween?,
	extraTween: Tween?,
	billboard: BillboardGui?,
	label: TextLabel?,
}

export type PartPool = {
	entries: { PoolEntry },
	cursor: number,
	capacity: number,
}

export type PoolStats = {
	rings: number,
	orbs: number,
	lightning: number,
	rocks: number,
	slashArcs: number,
	beams: number,
	damageAnchors: number,
	queuedBulkMoves: number,
}

local VfxParticlePools = {}

local TarosStyleSheet: any = nil
do
	local mod = script.Parent and script.Parent:FindFirstChild("TarosStyleSheet")
	if mod then
		local ok, loaded = pcall(require, mod)
		if ok then TarosStyleSheet = loaded end
	end
end

local DAMAGE_POPUP_CLASSES = { "TarosDamageNormal", "TarosDamageCrit" }
local PARKED_CFRAME = CFrame.new(0, -5000, 0)

local fastMode = false
local cameraShakeCb: ((intensity: number, duration: number?) -> ())? = nil
local initialized = false
local vfxFolder: Folder? = nil

local function styleSetClass(inst: Instance?, cls: string, group: { string }?)
	if TarosStyleSheet and type(TarosStyleSheet.setClass) == "function" then pcall(TarosStyleSheet.setClass, inst, cls, group) end
end

local function resolveTransientVfxParent(): Instance
	local cam = Workspace.CurrentCamera
	if cam then return cam end
	return Workspace
end

local function ensureVfxFolder(): Folder
	local targetParent = resolveTransientVfxParent()
	local existingFolder = vfxFolder
	if existingFolder and existingFolder.Parent then
		if existingFolder.Parent ~= targetParent and targetParent == Workspace.CurrentCamera then pcall(function() existingFolder.Parent = targetParent end) end
		return existingFolder
	end
	local existing = targetParent:FindFirstChild("TarosVfxPool")
	if existing and existing:IsA("Folder") then
		existing.Archivable = false
		vfxFolder = existing
		return existing
	end
	local f = Instance.new("Folder")
	f.Name = "TarosVfxPool"
	f.Archivable = false
	f.Parent = targetParent
	vfxFolder = f
	return f
end

-- Pyseph/ObjectCache BulkMoveTo batch pool: single per-frame flush for checked-out/returned VFX parts
local bulkMoveParts: { BasePart } = {}
local bulkMoveCFrames: { CFrame } = {}
local bulkMoveCount = 0
local bulkFlushBound = false

function VfxParticlePools.queueBulkMove(part: BasePart, cf: CFrame)
	bulkMoveCount += 1
	bulkMoveParts[bulkMoveCount] = part
	bulkMoveCFrames[bulkMoveCount] = cf
end

function VfxParticlePools.flushBulkMoves(): number
	if bulkMoveCount == 0 then return 0 end
	local moved = bulkMoveCount
	local ok = pcall(function()
		local moveMode = if Enum and Enum.BulkMoveMode then Enum.BulkMoveMode.FireCFrameChanged else nil
		if moveMode ~= nil then
			Workspace:BulkMoveTo(bulkMoveParts, bulkMoveCFrames, moveMode)
		else
			Workspace:BulkMoveTo(bulkMoveParts, bulkMoveCFrames)
		end
	end)
	if not ok then
		for i = 1, moved do
			local p = bulkMoveParts[i]
			pcall(function()
				if p and p.Parent then p.CFrame = bulkMoveCFrames[i] end
			end)
		end
	end
	table.clear(bulkMoveParts)
	table.clear(bulkMoveCFrames)
	bulkMoveCount = 0
	return moved
end

local function ensureBulkFlushBound()
	if bulkFlushBound then return end
	bulkFlushBound = true
	pcall(function()
		local sig = RunService.Heartbeat or RunService.PreRender
		if sig then sig:Connect(function()
			ensureVfxFolder()
			VfxParticlePools.flushBulkMoves()
		end) end
	end)
end

-- ViewportCraterStencil lazy bridge
local craterStencilRef: any = nil
local craterStencilChecked = false

local function getCraterStencil(): any?
	if craterStencilChecked then return craterStencilRef end
	craterStencilChecked = true
	pcall(function()
		local parent = script.Parent
		local mod = parent and parent:FindFirstChild("ViewportCraterStencil")
		if mod then
			local reqOk, reqMod = pcall(require :: any, mod)
			if reqOk then craterStencilRef = reqMod end
			if craterStencilRef and type(craterStencilRef.init) == "function" then craterStencilRef.init() end
		end
	end)
	return craterStencilRef
end

function VfxParticlePools.spawnImpactCrater(originPos: Vector3, radius: number, themeColor: Color3?, hitNormalOverride: Vector3?)
	local stencil = getCraterStencil()
	if not stencil or type(stencil.spawnCrater) ~= "function" then return end
	local hitPos = originPos
	local hitNormal = hitNormalOverride or Vector3.yAxis
	if not hitNormalOverride then
		pcall(function()
			local rp = RaycastParams.new()
			rp.FilterType = Enum.RaycastFilterType.Exclude
			local exclude: { Instance } = {}
			if vfxFolder then table.insert(exclude, vfxFolder) end
			local cam = Workspace.CurrentCamera
			if cam then table.insert(exclude, cam) end
			rp.FilterDescendantsInstances = exclude
			rp.IgnoreWater = true
			local hit = Workspace:Raycast(originPos + Vector3.new(0, 3.0, 0), Vector3.new(0, -14.0, 0), rp)
			if hit then
				hitPos = hit.Position
				hitNormal = hit.Normal
			end
		end)
	end
	pcall(stencil.spawnCrater, hitPos, hitNormal, radius, themeColor)
end

-- EditableMesh freeze helper (BatchAdd + CreateDataModelContentAsync + immediate Destroy)
local function freezeMeshGeometry(verts: { Vector3 }, tris: { { number } }): BasePart?
	local ok, mp = pcall(function()
		local createFn = (AssetService :: any).CreateEditableMesh
		local createMeshPartFn = (AssetService :: any).CreateMeshPartAsync
		if type(createFn) ~= "function" or type(createMeshPartFn) ~= "function" then return nil end
		local em = (AssetService :: any):CreateEditableMesh()
		if not em then return nil end

		local vertIds: { any } = {}
		local vOk, vRes = pcall(function()
			local batchFn = em.BatchAdd
			local attrEnum = (Enum :: any).MeshAttribute
			if type(batchFn) == "function" and attrEnum and attrEnum.Vertex then return batchFn(em, attrEnum.Vertex, verts) end
			return nil
		end)
		if vOk and type(vRes) == "table" and #vRes == #verts then
			vertIds = vRes
		else
			for i = 1, #verts do
				vertIds[i] = em:AddVertex(verts[i])
			end
		end

		local faceTuples: { { any } } = {}
		for i = 1, #tris do
			local tri = tris[i]
			faceTuples[i] = { vertIds[tri[1]], vertIds[tri[2]], vertIds[tri[3]] }
		end
		local fOk, fRes = pcall(function()
			local batchFn = em.BatchAdd
			local attrEnum = (Enum :: any).MeshAttribute
			if type(batchFn) == "function" and attrEnum and attrEnum.Face then return batchFn(em, attrEnum.Face, faceTuples) end
			return nil
		end)
		if not (fOk and type(fRes) == "table" and #fRes == #faceTuples) then
			for i = 1, #faceTuples do
				local ft = faceTuples[i]
				em:AddTriangle(ft[1], ft[2], ft[3])
			end
		end

		local contentObj: any = nil
		local freezeOk, frozen = pcall(function()
			local asAny = AssetService :: any
			local freezeFn: ((any, any) -> any)? = if type(asAny.CreateDataModelContentAsync) == "function" then asAny.CreateDataModelContentAsync else nil
			if freezeFn then return freezeFn(asAny, em) end
			return nil
		end)
		if freezeOk and frozen ~= nil then contentObj = frozen end
		if contentObj == nil then
			local cOk, cRes = pcall(function()
				local contentLib = Content :: any
				local fromObj: ((any) -> any)? = if type(contentLib) == "table" and type(contentLib.fromObject) == "function" then contentLib.fromObject else nil
				if fromObj then return fromObj(em) end
				return nil
			end)
			if cOk and cRes ~= nil then contentObj = cRes end
		end

		local built: any = nil
		if contentObj ~= nil then
			local bOk, res = pcall(function() return (AssetService :: any):CreateMeshPartAsync(contentObj) end)
			if bOk and res and res:IsA("BasePart") then built = res end
		end
		pcall(function() em:Destroy() end)
		return built
	end)
	if ok and mp ~= nil then return mp end
	return nil
end

local cachedShockwaveRingTemplate: BasePart? = nil
local shockwaveRingAttempted = false

local function getShockwaveRingTemplate(): BasePart?
	if shockwaveRingAttempted then return cachedShockwaveRingTemplate end
	shockwaveRingAttempted = true
	local segs = 12
	local innerR = 0.36
	local outerR = 0.50
	local halfH = 0.08
	local verts: { Vector3 } = {}
	local tris: { { number } } = {}
	for i = 1, segs do
		local a = ((i - 1) / segs) * math.pi * 2
		local ca = math.cos(a)
		local sa = math.sin(a)
		table.insert(verts, Vector3.new(ca * innerR, halfH, sa * innerR))
		table.insert(verts, Vector3.new(ca * outerR, halfH * 0.45, sa * outerR))
		table.insert(verts, Vector3.new(ca * outerR, -halfH, sa * outerR))
	end
	for i = 1, segs do
		local nxt = (i % segs) + 1
		local i0 = (i - 1) * 3 + 1
		local n0 = (nxt - 1) * 3 + 1
		table.insert(tris, { i0, i0 + 1, n0 + 1 })
		table.insert(tris, { i0, n0 + 1, n0 })
		table.insert(tris, { i0 + 1, i0 + 2, n0 + 2 })
		table.insert(tris, { i0 + 1, n0 + 2, n0 + 1 })
	end
	cachedShockwaveRingTemplate = freezeMeshGeometry(verts, tris)
	return cachedShockwaveRingTemplate
end

local cachedHerbPodTemplate: BasePart? = nil
local herbPodAttempted = false

local function getFacetedHerbPodTemplate(): BasePart?
	if herbPodAttempted then return cachedHerbPodTemplate end
	herbPodAttempted = true
	local ribs = 6
	local verts: { Vector3 } = {
		Vector3.new(0, 0.72, 0),
		Vector3.new(0, -0.68, 0),
	}
	for i = 1, ribs do
		local a = ((i - 1) / ribs) * math.pi * 2
		local ca = math.cos(a)
		local sa = math.sin(a)
		table.insert(verts, Vector3.new(ca * 0.34, 0.34, sa * 0.34))
		table.insert(verts, Vector3.new(ca * 0.48, 0.0, sa * 0.48))
		table.insert(verts, Vector3.new(ca * 0.32, -0.34, sa * 0.32))
	end
	local tris: { { number } } = {}
	for i = 1, ribs do
		local nxt = (i % ribs) + 1
		local bi = 2 + (i - 1) * 3
		local bn = 2 + (nxt - 1) * 3
		table.insert(tris, { 1, bi + 1, bn + 1 })
		table.insert(tris, { bi + 1, bi + 2, bn + 2 })
		table.insert(tris, { bi + 1, bn + 2, bn + 1 })
		table.insert(tris, { bi + 2, bi + 3, bn + 3 })
		table.insert(tris, { bi + 2, bn + 3, bn + 2 })
		table.insert(tris, { bi + 3, 2, bn + 3 })
	end
	cachedHerbPodTemplate = freezeMeshGeometry(verts, tris)
	return cachedHerbPodTemplate
end

function VfxParticlePools.buildFacetedHerbPod(parent: Instance, primaryColor: Color3, accentColor: Color3?): Model
	local podModel = Instance.new("Model")
	podModel.Name = "FacetedSpiritHerbPod"
	local safeCol = Color3.fromRGB(math.clamp(math.floor(primaryColor.R * 255), 16, 217), math.clamp(math.floor(primaryColor.G * 255), 16, 217), math.clamp(math.floor(primaryColor.B * 255), 16, 217))
	local ribCol = if accentColor then Color3.fromRGB(math.clamp(math.floor(accentColor.R * 255), 16, 217), math.clamp(math.floor(accentColor.G * 255), 16, 217), math.clamp(math.floor(accentColor.B * 255), 16, 217)) else safeCol

	local tmpl = getFacetedHerbPodTemplate()
	local body: BasePart
	if tmpl ~= nil then
		body = tmpl:Clone()
		body.Name = "HerbPodCore"
		body.Size = Vector3.new(1.3, 1.8, 1.3)
	else
		local p = Instance.new("Part")
		p.Name = "HerbPodCore"
		p.Shape = Enum.PartType.Block
		p.Size = Vector3.new(1.05, 1.45, 1.05)
		body = p
	end
	body.Color = safeCol
	body.Material = Enum.Material.SmoothPlastic
	body.Anchored = true
	body.CanCollide = false
	body.CastShadow = false
	CollectionService:AddTag(body, "PbrHeroHerbPod")
	body.Parent = podModel
	podModel.PrimaryPart = body

	for r = 1, 3 do
		local rib = Instance.new("Part")
		rib.Name = "HerbPodRib_" .. tostring(r)
		rib.Size = Vector3.new(1.18, 0.22, 0.22)
		rib.Color = ribCol
		rib.Material = Enum.Material.LeafyGrass
		rib.Anchored = true
		rib.CanCollide = false
		rib.CastShadow = false
		rib.CFrame = CFrame.Angles(0, math.rad((r - 1) * 60), 0)
		rib.Parent = podModel
	end

	local stem = Instance.new("Part")
	stem.Name = "HerbPodStem"
	stem.Size = Vector3.new(0.20, 0.55, 0.20)
	stem.Color = Color3.fromRGB(78, 108, 62)
	stem.Material = Enum.Material.WoodPlanks
	stem.Anchored = true
	stem.CanCollide = false
	stem.CastShadow = false
	stem.CFrame = CFrame.new(0, 1.0, 0)
	stem.Parent = podModel

	podModel.Parent = parent
	return podModel
end

function VfxParticlePools.hasEditableRingMesh(): boolean return getShockwaveRingTemplate() ~= nil end

local function makeBaseVfxPart(name: string, shape: Enum.PartType, material: Enum.Material, useShockwaveMesh: boolean?): BasePart
	local folder = ensureVfxFolder()
	if useShockwaveMesh then
		local tmpl = getShockwaveRingTemplate()
		if tmpl ~= nil then
			local mp = tmpl:Clone()
			mp.Name = name
			mp.Archivable = false
			mp.Anchored = true
			mp.CanCollide = false
			mp.CanQuery = false
			mp.CanTouch = false
			mp.CastShadow = false
			mp.Material = material
			mp.Transparency = 1
			mp.Size = Vector3.new(0.2, 0.2, 0.2)
			mp.CFrame = PARKED_CFRAME
			mp.Parent = folder
			return mp
		end
	end
	local p = Instance.new("Part")
	p.Name = name
	p.Archivable = false
	p.Shape = shape
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = material
	p.Transparency = 1
	p.Size = Vector3.new(0.2, 0.2, 0.2)
	p.CFrame = PARKED_CFRAME
	p.Parent = folder
	return p
end

local function createPool(name: string, count: number, shape: Enum.PartType, material: Enum.Material, withDamageGui: boolean?): PartPool
	local useShockwave = (name == "Ring")
	local entries: { PoolEntry } = {}
	for i = 1, count do
		local part = makeBaseVfxPart(name .. "_" .. tostring(i), shape, material, useShockwave)
		local bb: BillboardGui? = nil
		local lbl: TextLabel? = nil
		if withDamageGui then
			bb = Instance.new("BillboardGui")
			bb.Size = UDim2.fromOffset(140, 44)
			bb.AlwaysOnTop = true
			bb.Brightness = 1.0
			bb.LightInfluence = 0.85
			bb.Enabled = false
			bb.Adornee = part
			bb.Parent = part

			lbl = Instance.new("TextLabel")
			lbl.Size = UDim2.fromScale(1, 1)
			lbl.BackgroundTransparency = 1
			lbl.TextScaled = true
			lbl.TextStrokeTransparency = 1
			lbl.TextTransparency = 1
			lbl.Text = ""
			lbl.Parent = bb
			if TarosStyleSheet then
				styleSetClass(lbl, "TarosDamageNormal", DAMAGE_POPUP_CLASSES)
			else
				lbl.Font = Enum.Font.GothamBlack
			end
		end
		table.insert(entries, {
			part = part,
			inUse = false,
			token = 0,
			activeTween = nil,
			extraTween = nil,
			billboard = bb,
			label = lbl,
		})
	end
	return { entries = entries, cursor = 1, capacity = count }
end

local ringPool: PartPool
local orbPool: PartPool
local lightningPool: PartPool
local rockPool: PartPool
local slashArcPool: PartPool
local beamPool: PartPool
local damagePool: PartPool

local function ensurePools()
	if ringPool then return end
	ensureVfxFolder()
	ensureBulkFlushBound()
	ringPool = createPool("Ring", 40, Enum.PartType.Cylinder, Enum.Material.Glass)
	orbPool = createPool("Orb", 30, Enum.PartType.Ball, Enum.Material.Glass)
	lightningPool = createPool("LightningSeg", 40, Enum.PartType.Block, Enum.Material.SmoothPlastic)
	rockPool = createPool("CraterRock", 24, Enum.PartType.Block, Enum.Material.Slate)
	slashArcPool = createPool("SlashArc", 20, Enum.PartType.Block, Enum.Material.Glass)
	beamPool = createPool("BeamPart", 16, Enum.PartType.Block, Enum.Material.SmoothPlastic)
	damagePool = createPool("DmgAnchor", 16, Enum.PartType.Block, Enum.Material.SmoothPlastic, true)
end

local function acquirePoolEntry(pool: PartPool): (PoolEntry, number)
	for _ = 1, pool.capacity do
		local entry = pool.entries[pool.cursor]
		pool.cursor = (pool.cursor % pool.capacity) + 1
		if not entry.inUse then
			entry.inUse = true
			entry.token += 1
			return entry, entry.token
		end
	end
	local recycled = pool.entries[pool.cursor]
	pool.cursor = (pool.cursor % pool.capacity) + 1
	if recycled.activeTween then
		recycled.activeTween:Cancel()
		recycled.activeTween = nil
	end
	if recycled.extraTween then
		recycled.extraTween:Cancel()
		recycled.extraTween = nil
	end
	recycled.inUse = true
	recycled.token += 1
	return recycled, recycled.token
end

local function releasePoolEntry(entry: PoolEntry, token: number)
	if entry.token ~= token then return end
	entry.activeTween = nil
	entry.extraTween = nil
	entry.part.Transparency = 1
	VfxParticlePools.queueBulkMove(entry.part, PARKED_CFRAME)
	if entry.billboard then entry.billboard.Enabled = false end
	if entry.label then
		entry.label.TextTransparency = 1
		entry.label.TextStrokeTransparency = 1
	end
	entry.inUse = false
end

function VfxParticlePools.animateAndRelease(entry: PoolEntry, token: number, info: TweenInfo, goal: { [string]: any })
	local tw = TweenService:Create(entry.part, info, goal)
	entry.activeTween = tw
	tw.Completed:Connect(function() releasePoolEntry(entry, token) end)
	tw:Play()
end

function VfxParticlePools.acquireOrb(): (PoolEntry, number)
	ensurePools()
	return acquirePoolEntry(orbPool)
end

function VfxParticlePools.spawnRing(position: Vector3, startRadius: number, endRadius: number, color: Color3, duration: number, tiltAngles: CFrame?, startTransparency: number?, startHeight: number?, endHeight: number?)
	ensurePools()
	local entry, token = acquirePoolEntry(ringPool)
	local p = entry.part
	p.Color = color
	p.Transparency = startTransparency or 0.2
	p.Size = Vector3.new(startHeight or 0.28, startRadius * 2, startRadius * 2)
	VfxParticlePools.queueBulkMove(p, CFrame.new(position) * (tiltAngles or CFrame.Angles(0, 0, math.rad(90))))
	VfxParticlePools.animateAndRelease(entry, token, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(endHeight or 0.12, endRadius * 2, endRadius * 2),
		Transparency = 1,
	})
end

function VfxParticlePools.spawnOrbBurst(position: Vector3, startSize: number, endSize: number, color: Color3, duration: number, startTransparency: number?)
	ensurePools()
	local entry, token = acquirePoolEntry(orbPool)
	local p = entry.part
	p.Color = color
	p.Transparency = startTransparency or 0.25
	p.Size = Vector3.new(startSize, startSize, startSize)
	VfxParticlePools.queueBulkMove(p, CFrame.new(position))
	VfxParticlePools.animateAndRelease(entry, token, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(endSize, endSize, endSize),
		Transparency = 1,
	})
end

function VfxParticlePools.spawnLightningSegments(origin: Vector3, targetPos: Vector3, color: Color3, count: number)
	if fastMode then return end
	ensurePools()
	local segments = math.clamp(count, 3, 5)
	local pts: { Vector3 } = { origin }
	for i = 1, segments - 1 do
		local t = i / segments
		local jitter = Vector3.new((math.random() - 0.5) * 3.2, (math.random() - 0.5) * 2.4, (math.random() - 0.5) * 3.2)
		table.insert(pts, origin:Lerp(targetPos, t) + jitter)
	end
	table.insert(pts, targetPos)

	for i = 1, #pts - 1 do
		local a, b = pts[i], pts[i + 1]
		local len = math.max(0.2, (b - a).Magnitude)
		local entry, token = acquirePoolEntry(lightningPool)
		local seg = entry.part
		seg.Color = if i % 2 == 0 then Color3.fromRGB(217, 217, 217) else color
		seg.Transparency = 0.05
		seg.Size = Vector3.new(0.24, 0.24, len)
		VfxParticlePools.queueBulkMove(seg, CFrame.lookAt(a:Lerp(b, 0.5), b))
		VfxParticlePools.animateAndRelease(entry, token, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Transparency = 1,
		})
	end
end

function VfxParticlePools.spawnCraterRocks(center: Vector3, radius: number, count: number)
	ensurePools()
	if fastMode then count = math.max(2, math.floor(count * 0.4)) end
	for i = 1, count do
		local ang = ((i - 1) / count) * math.pi * 2 + (math.random() - 0.5) * 0.35
		local dist = radius * (0.45 + math.random() * 0.35)
		local entry, token = acquirePoolEntry(rockPool)
		local rock = entry.part
		rock.Color = Color3.fromRGB(68, 66, 74)
		rock.Transparency = 0
		local sz = 1.1 + math.random() * 1.4
		rock.Size = Vector3.new(sz, sz * 0.68, sz * 1.2)
		local startCF = CFrame.new(center + Vector3.new(math.cos(ang) * dist, -0.35, math.sin(ang) * dist)) * CFrame.Angles(math.rad(math.random(-30, 30)), -ang, math.rad(math.random(-25, 25)))
		VfxParticlePools.queueBulkMove(rock, startCF)
		VfxParticlePools.animateAndRelease(entry, token, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			Transparency = 1,
			CFrame = startCF - Vector3.new(0, 0.8, 0),
		})
	end
end

function VfxParticlePools.spawnSlashArc(position: Vector3, color: Color3, step: number)
	ensurePools()
	local entry, token = acquirePoolEntry(slashArcPool)
	local arc = entry.part
	arc.Color = color
	arc.Transparency = 0.15
	local width = if step >= 5 then 10.5 else 6.8
	arc.Size = Vector3.new(width, 0.22, 1.35)
	local tilt = if step % 2 == 0 then math.rad(28) else math.rad(-28)
	local yaw = math.rad(math.random(-25, 25))
	local startCF = CFrame.new(position + Vector3.new(0, 1.2, 0)) * CFrame.Angles(tilt, yaw, 0)
	VfxParticlePools.queueBulkMove(arc, startCF)
	local dur = if step >= 5 then 0.26 else 0.22
	VfxParticlePools.animateAndRelease(entry, token, TweenInfo.new(dur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(width * 1.55, 0.08, 0.35),
		Transparency = 1,
		CFrame = startCF * CFrame.Angles(0, math.rad(55), 0),
	})
end

function VfxParticlePools.spawnBeamBlock(cf: CFrame, startSize: Vector3, endSize: Vector3, color: Color3, startTrans: number, duration: number)
	ensurePools()
	local entry, token = acquirePoolEntry(beamPool)
	local p = entry.part
	p.Color = color
	p.Transparency = startTrans
	p.Size = startSize
	VfxParticlePools.queueBulkMove(p, cf)
	VfxParticlePools.animateAndRelease(entry, token, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = endSize,
		Transparency = 1,
	})
end

function VfxParticlePools.spawnDamageNumber(position: Vector3, amount: number, isCrit: boolean, label: string?)
	ensurePools()
	local entry, token = acquirePoolEntry(damagePool)
	local anchor = entry.part
	local bb = entry.billboard
	local lbl = entry.label
	if not bb or not lbl then
		releasePoolEntry(entry, token)
		return
	end

	anchor.Transparency = 1
	local startPos = position + Vector3.new(math.random(-12, 12) * 0.1, 0, math.random(-12, 12) * 0.1)
	VfxParticlePools.queueBulkMove(anchor, CFrame.new(startPos))
	bb.Enabled = true

	lbl.Text = if label then (label .. " " .. tostring(amount)) else tostring(amount)
	if TarosStyleSheet then
		styleSetClass(lbl, if isCrit then "TarosDamageCrit" else "TarosDamageNormal", DAMAGE_POPUP_CLASSES)
	else
		lbl.TextColor3 = if isCrit then Color3.fromRGB(217, 186, 68) else Color3.fromRGB(217, 210, 200)
	end
	lbl.TextTransparency = 0
	lbl.TextStrokeTransparency = 1

	if isCrit and cameraShakeCb then cameraShakeCb(0.32, 0.14) end

	local twMove = TweenService:Create(anchor, TweenInfo.new(0.75, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		CFrame = CFrame.new(startPos + Vector3.new(0, 4.2, 0)),
	})
	local twFade = TweenService:Create(lbl, TweenInfo.new(0.75, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		TextTransparency = 1,
	})
	entry.activeTween = twMove
	entry.extraTween = twFade
	twMove.Completed:Connect(function() releasePoolEntry(entry, token) end)
	twMove:Play()
	twFade:Play()
end

function VfxParticlePools.setFastMode(enabled: boolean) fastMode = enabled == true end

function VfxParticlePools.setCameraShakeCallback(cb: ((intensity: number, duration: number?) -> ())?) cameraShakeCb = cb end

function VfxParticlePools.getFolder(): Folder return ensureVfxFolder() end

function VfxParticlePools.getPoolStats(): PoolStats
	ensurePools()
	return {
		rings = ringPool.capacity,
		orbs = orbPool.capacity,
		lightning = lightningPool.capacity,
		rocks = rockPool.capacity,
		slashArcs = slashArcPool.capacity,
		beams = beamPool.capacity,
		damageAnchors = damagePool.capacity,
		queuedBulkMoves = bulkMoveCount,
	}
end

function VfxParticlePools.init()
	if initialized then return end
	initialized = true
	ensurePools()
end

VfxParticlePools.init()

return VfxParticlePools
