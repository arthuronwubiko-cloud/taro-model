--!strict
-- Client-Side Off-Axis ViewportFrame Crater Stencil Pool
-- Zero server geometry mutation: all pooled anchors live under Workspace.CurrentCamera
-- with Archivable = false, CanCollide = false, CanTouch = false, CanQuery = false, CastShadow = false.
-- Strict matte visual guardrails:
--   * SurfaceGui.Brightness = 1.0 (<= 1.0)
--   * SurfaceGui.LightInfluence = 0.30 (>= 0.25)
--   * RGB <= 217 across all crater shards & ambient lighting
--   * Zero reflective glow materials, zero legacy Sound
--   * Single per-frame Workspace:BulkMoveTo flush for checked-out/parked anchors
--   * Auto-recycles after 8.0s

local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

export type CraterNode = {
	anchor: BasePart,
	surfaceGui: SurfaceGui,
	viewport: ViewportFrame,
	camera: Camera,
	shards: { BasePart },
	basin: BasePart,
	active: boolean,
	spawnedAt: number,
	expiresAt: number,
	hitPos: Vector3,
	hitNormal: Vector3,
	baseCF: CFrame,
	radius: number,
}

local ViewportCraterStencil = {}

local POOL_CAPACITY = 16
local CRATER_TTL_SEC = 8.0
local FADE_WINDOW_SEC = 1.8
local SURFACE_OFFSET = 0.03
local MAX_PARALLAX_OFFSET = 1.35
local PARKED_CFRAME = CFrame.new(0, -5000, 0)
local MATTE_CAP_BYTE = 217

local initialized = false
local craterFolder: Folder? = nil
local pool: { CraterNode } = {}
local cursor = 1
local stepConn: RBXScriptConnection? = nil

-- Pre-allocated BulkMoveTo batch queues (Pyseph/ObjectCache pattern)
local bulkParts: { BasePart } = table.create(POOL_CAPACITY)
local bulkCFrames: { CFrame } = table.create(POOL_CAPACITY)
local bulkCount = 0

local function clampMatteColor(c: Color3?): Color3
	if typeof(c) ~= "Color3" then
		return Color3.fromRGB(92, 86, 82)
	end
	return Color3.fromRGB(
		math.clamp(math.floor(c.R * 255 + 0.5), 14, MATTE_CAP_BYTE),
		math.clamp(math.floor(c.G * 255 + 0.5), 14, MATTE_CAP_BYTE),
		math.clamp(math.floor(c.B * 255 + 0.5), 14, MATTE_CAP_BYTE)
	)
end

local function darkenMatteColor(c: Color3, factor: number): Color3
	local safeF = math.clamp(factor, 0.15, 1.0)
	return Color3.fromRGB(
		math.clamp(math.floor(c.R * 255 * safeF + 0.5), 12, MATTE_CAP_BYTE),
		math.clamp(math.floor(c.G * 255 * safeF + 0.5), 12, MATTE_CAP_BYTE),
		math.clamp(math.floor(c.B * 255 * safeF + 0.5), 12, MATTE_CAP_BYTE)
	)
end

-- Pure math helper: aligns CFrame.UpVector strictly with raycast hitNormal
-- (works on horizontal floors, vertical walls, and inverted ceilings without collinearity).
function ViewportCraterStencil.buildNormalAlignedCFrame(hitPos: Vector3, hitNormal: Vector3?): CFrame
	local n = if hitNormal and hitNormal.Magnitude > 0.001 then hitNormal.Unit else Vector3.yAxis
	local ref = if math.abs(n.Y) < 0.92 then Vector3.yAxis else Vector3.zAxis
	local right = ref:Cross(n)
	if right.Magnitude < 0.001 then
		right = Vector3.xAxis
	else
		right = right.Unit
	end
	local back = right:Cross(n).Unit
	return CFrame.fromMatrix(hitPos + n * SURFACE_OFFSET, right, n, back)
end

local function queueBulkMove(part: BasePart, cf: CFrame)
	bulkCount += 1
	bulkParts[bulkCount] = part
	bulkCFrames[bulkCount] = cf
end

function ViewportCraterStencil.flushBulkMoves(): number
	if bulkCount == 0 then
		return 0
	end
	local moved = bulkCount
	local ok = pcall(function()
		local moveMode = if Enum and Enum.BulkMoveMode then Enum.BulkMoveMode.FireCFrameChanged else nil
		if moveMode ~= nil then
			Workspace:BulkMoveTo(bulkParts, bulkCFrames, moveMode)
		else
			Workspace:BulkMoveTo(bulkParts, bulkCFrames)
		end
	end)
	if not ok then
		for i = 1, moved do
			local p = bulkParts[i]
			pcall(function()
				if p and p.Parent then
					p.CFrame = bulkCFrames[i]
				end
			end)
		end
	end
	table.clear(bulkParts)
	table.clear(bulkCFrames)
	bulkCount = 0
	return moved
end

local function ensureFolder(): Folder?
	local cam = Workspace.CurrentCamera
	local targetParent: Instance = cam or Workspace
	if craterFolder and craterFolder.Parent then
		if cam and craterFolder.Parent ~= cam then
			pcall(function()
				craterFolder.Parent = cam
			end)
		end
		return craterFolder
	end
	local ok, folder = pcall(function()
		local f = Instance.new("Folder")
		f.Name = "TarosCraterStencilPool"
		f.Archivable = false
		f.Parent = targetParent
		return f
	end)
	if ok and folder then
		craterFolder = folder
		return folder
	end
	return nil
end

local function createCraterNode(index: number, parent: Folder): CraterNode?
	local ok, node = pcall(function(): CraterNode
		local anchor = Instance.new("Part")
		anchor.Name = "CraterStencil_" .. tostring(index)
		anchor.Archivable = false
		anchor.Anchored = true
		anchor.CanCollide = false
		anchor.CanQuery = false
		anchor.CanTouch = false
		anchor.CastShadow = false
		anchor.Transparency = 1
		anchor.Material = Enum.Material.SmoothPlastic
		anchor.Size = Vector3.new(10, 0.05, 10)
		anchor.CFrame = PARKED_CFRAME
		anchor.Parent = parent

		local sg = Instance.new("SurfaceGui")
		sg.Name = "CraterSurfaceGui"
		sg.Archivable = false
		sg.Face = Enum.NormalId.Top
		sg.Brightness = 1.0
		sg.LightInfluence = 0.30
		sg.AlwaysOnTop = false
		sg.ClipsDescendants = true
		sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		sg.PixelsPerStud = 20
		sg.Enabled = false
		sg.Adornee = anchor
		sg.Parent = anchor

		local vp = Instance.new("ViewportFrame")
		vp.Name = "CraterViewport"
		vp.Archivable = false
		vp.Size = UDim2.fromScale(1, 1)
		vp.BackgroundTransparency = 1
		vp.ImageTransparency = 0
		vp.Ambient = Color3.fromRGB(165, 165, 174)
		vp.LightColor = Color3.fromRGB(205, 200, 192)
		vp.LightDirection = Vector3.new(-0.35, -1, -0.25)
		vp.Parent = sg

		local vpCam = Instance.new("Camera")
		vpCam.Name = "CraterOffAxisCam"
		vpCam.Archivable = false
		vpCam.FieldOfView = 48
		vpCam.CFrame = CFrame.lookAt(Vector3.new(0, 7.5, 0.05), Vector3.zero, Vector3.new(0, 0, -1))
		vpCam.Parent = vp
		vp.CurrentCamera = vpCam

		-- Recessed crater geometry inside ViewportFrame (matte Slate/SmoothPlastic, RGB <= 217)
		local basin = Instance.new("Part")
		basin.Name = "CraterBasin"
		basin.Archivable = false
		basin.Anchored = true
		basin.CanCollide = false
		basin.CanQuery = false
		basin.CanTouch = false
		basin.CastShadow = false
		basin.Shape = Enum.PartType.Cylinder
		basin.Material = Enum.Material.Slate
		basin.Color = Color3.fromRGB(36, 34, 38)
		basin.Size = Vector3.new(0.4, 5.2, 5.2)
		basin.CFrame = CFrame.new(0, -0.65, 0) * CFrame.Angles(0, 0, math.pi * 0.5)
		basin.Parent = vp

		local shards: { BasePart } = {}
		local shardCount = 8
		for s = 1, shardCount do
			local ang = ((s - 1) / shardCount) * math.pi * 2
			local r = 2.65
			local shard = Instance.new("Part")
			shard.Name = "CraterRimShard_" .. tostring(s)
			shard.Archivable = false
			shard.Anchored = true
			shard.CanCollide = false
			shard.CanQuery = false
			shard.CanTouch = false
			shard.CastShadow = false
			shard.Material = Enum.Material.Slate
			shard.Color = Color3.fromRGB(88, 82, 78)
			shard.Size = Vector3.new(2.15, 0.65, 1.35)
			shard.CFrame = CFrame.new(math.cos(ang) * r, -0.22, math.sin(ang) * r)
				* CFrame.Angles(0.28, -ang + math.pi * 0.5, 0.12)
			shard.Parent = vp
			table.insert(shards, shard)
		end

		return {
			anchor = anchor,
			surfaceGui = sg,
			viewport = vp,
			camera = vpCam,
			shards = shards,
			basin = basin,
			active = false,
			spawnedAt = 0,
			expiresAt = 0,
			hitPos = Vector3.zero,
			hitNormal = Vector3.yAxis,
			baseCF = PARKED_CFRAME,
			radius = 5,
		}
	end)
	if ok and node then
		return node
	end
	return nil
end

local function ensurePool()
	local folder = ensureFolder()
	if not folder or #pool > 0 then
		return
	end
	for i = 1, POOL_CAPACITY do
		local node = createCraterNode(i, folder)
		if node then
			table.insert(pool, node)
		end
	end
end

local function recycleNode(node: CraterNode)
	if not node.active then
		return
	end
	node.active = false
	pcall(function()
		node.surfaceGui.Enabled = false
		node.viewport.ImageTransparency = 0
	end)
	queueBulkMove(node.anchor, PARKED_CFRAME)
end

function ViewportCraterStencil.init()
	if initialized then
		return
	end
	initialized = true
	ensurePool()
	pcall(function()
		local sig = RunService.RenderStepped or RunService.Heartbeat
		if sig then
			stepConn = sig:Connect(function(dt: number)
				ViewportCraterStencil.step(dt)
			end)
		end
	end)
end

function ViewportCraterStencil.spawnCrater(
	hitPos: Vector3,
	hitNormal: Vector3?,
	radius: number?,
	themeColor: Color3?
): boolean
	if typeof(hitPos) ~= "Vector3" then
		return false
	end
	ensurePool()
	if #pool == 0 then
		return false
	end

	-- Prefer free slot, otherwise recycle oldest slot
	local chosen: CraterNode? = nil
	for _ = 1, #pool do
		local cand = pool[cursor]
		cursor = (cursor % #pool) + 1
		if not cand.active then
			chosen = cand
			break
		end
	end
	if not chosen then
		chosen = pool[cursor]
		cursor = (cursor % #pool) + 1
	end
	local node = chosen :: CraterNode

	local safeRadius = math.clamp(tonumber(radius) or 6.0, 2.0, 22.0)
	local diameter = safeRadius * 2.0
	local alignedCF = ViewportCraterStencil.buildNormalAlignedCFrame(hitPos, hitNormal)
	local baseCol = clampMatteColor(themeColor)
	local darkCol = darkenMatteColor(baseCol, 0.36)
	local rimCol = darkenMatteColor(baseCol, 0.78)
	local now = os.clock()

	node.active = true
	node.spawnedAt = now
	node.expiresAt = now + CRATER_TTL_SEC
	node.hitPos = hitPos
	node.hitNormal = if hitNormal and hitNormal.Magnitude > 0.001 then hitNormal.Unit else Vector3.yAxis
	node.baseCF = alignedCF
	node.radius = safeRadius

	pcall(function()
		node.anchor.Size = Vector3.new(diameter, 0.05, diameter)
		node.basin.Color = darkCol
		for i = 1, #node.shards do
			node.shards[i].Color = if i % 2 == 0 then rimCol else baseCol
		end
		node.surfaceGui.Brightness = 1.0
		node.surfaceGui.LightInfluence = 0.30
		node.viewport.ImageTransparency = 0
		node.surfaceGui.Enabled = true
	end)

	queueBulkMove(node.anchor, alignedCF)
	return true
end

function ViewportCraterStencil.step(_dt: number?)
	ensureFolder()
	local now = os.clock()
	local cam = Workspace.CurrentCamera
	local camPos = if cam then cam.CFrame.Position else nil

	for i = 1, #pool do
		local node = pool[i]
		if node.active then
			local remaining = node.expiresAt - now
			if remaining <= 0 then
				recycleNode(node)
			else
				-- Smooth fade out in final 1.8s of the 8s TTL
				if remaining < FADE_WINDOW_SEC then
					local alpha = 1 - math.clamp(remaining / FADE_WINDOW_SEC, 0, 1)
					pcall(function()
						node.viewport.ImageTransparency = alpha
					end)
				end

				-- Off-axis oblique parallax projection based on viewer angle in crater local space
				if camPos then
					local rel = node.baseCF:PointToObjectSpace(camPos)
					local ox = math.clamp(-rel.X * 0.08, -MAX_PARALLAX_OFFSET, MAX_PARALLAX_OFFSET)
					local oz = math.clamp(-rel.Z * 0.08, -MAX_PARALLAX_OFFSET, MAX_PARALLAX_OFFSET)
					pcall(function()
						node.camera.CFrame = CFrame.lookAt(
							Vector3.new(ox, 7.2, oz + 0.05),
							Vector3.new(-ox * 0.25, -0.55, -oz * 0.25),
							Vector3.new(0, 0, -1)
						)
					end)
				end
			end
		end
	end

	ViewportCraterStencil.flushBulkMoves()
end

function ViewportCraterStencil.getActiveCount(): number
	local n = 0
	for i = 1, #pool do
		if pool[i].active then
			n += 1
		end
	end
	return n
end

function ViewportCraterStencil.getPoolCapacity(): number
	return POOL_CAPACITY
end

function ViewportCraterStencil.clearAll()
	for i = 1, #pool do
		recycleNode(pool[i])
	end
	ViewportCraterStencil.flushBulkMoves()
end

function ViewportCraterStencil.destroy()
	if stepConn then
		pcall(function()
			stepConn:Disconnect()
		end)
		stepConn = nil
	end
	ViewportCraterStencil.clearAll()
	if craterFolder then
		pcall(function()
			if craterFolder.Parent then
				craterFolder:Destroy()
			end
		end)
		craterFolder = nil
	end
	table.clear(pool)
	initialized = false
end

return ViewportCraterStencil
