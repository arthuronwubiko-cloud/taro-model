--!strict
-- Client Matte VFX Renderer for All 15 Marquee Set-Pieces (+ Seer of Fog Mist-Decoy Swap)
-- Strict visual guardrails: matte Glass / SmoothPlastic / ForceField materials only,
-- RGB <= 217, spatial AudioCatalog cues routed through VfxController.playFoley,
-- segment/particle counts scaled via ThermalFpsGovernor.getVfxScale().

local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

type PoolSlot = {
	part: BasePart,
	inUse: boolean,
	token: number,
	expiresAt: number,
	activeTween: Tween?,
}

local MarqueeSetPieceVfx = {}

local MAX_CLIENT_PARTS = 140
local PARKED_CFRAME = CFrame.new(0, -5000, 0)
local SCREEN_TINT_WATCHDOG_SEC = 6.0

local pool: { PoolSlot } = {}
local poolCursor = 1
local bulkParts: { BasePart } = table.create(MAX_CLIENT_PARTS) :: { BasePart }
local bulkCFrames: { CFrame } = table.create(MAX_CLIENT_PARTS) :: { CFrame }
local bulkCount = 0
local stepConn: RBXScriptConnection? = nil

-- 6.0s Screen-Tint Watchdog (prevents interrupted marquee tints from sticking permanently)
local marqueeTintCC: ColorCorrectionEffect? = nil
local tintToken = 0
local tintStartedAt = 0.0
local tintExpiresAt = 0.0
local tintActive = false

local vfxFolder: Folder? = nil
local cachedVfxController: any = nil
local cachedGovernor: any = nil
local cachedCraterStencil: any = nil
local craterChecked = false
local initialized = false

local function clampMatteColor(c: any, fallback: Color3): Color3
	if typeof(c) ~= "Color3" then return fallback end
	local cap = 217 / 255
	return Color3.new(math.min(cap, c.R), math.min(cap, c.G), math.min(cap, c.B))
end

local function ensureMarqueeTintCC(): ColorCorrectionEffect?
	if marqueeTintCC and marqueeTintCC.Parent then return marqueeTintCC end
	local existing = Lighting:FindFirstChild("TarosMarqueeTintCC")
	if existing and existing:IsA("ColorCorrectionEffect") then
		marqueeTintCC = existing
		return existing
	end
	local ok, created = pcall(function()
		local cc = Instance.new("ColorCorrectionEffect")
		cc.Name = "TarosMarqueeTintCC"
		cc.Enabled = false
		cc.Brightness = 0
		cc.Contrast = 0
		cc.Saturation = 0
		cc.TintColor = Color3.fromRGB(217, 217, 217)
		cc.Parent = Lighting
		return cc
	end)
	if ok and created then
		marqueeTintCC = created
		return created
	end
	return nil
end

function MarqueeSetPieceVfx.clearScreenTint()
	tintToken += 1
	tintActive = false
	tintStartedAt = 0.0
	tintExpiresAt = 0.0
	local cc = marqueeTintCC or (Lighting:FindFirstChild("TarosMarqueeTintCC") :: ColorCorrectionEffect?)
	if cc then pcall(function()
		cc.Brightness = 0
		cc.Contrast = 0
		cc.Saturation = 0
		cc.TintColor = Color3.fromRGB(217, 217, 217)
		cc.Enabled = false
	end) end
end

function MarqueeSetPieceVfx.triggerScreenTint(tintColor: Color3?, durationSec: number?, saturation: number?, contrast: number?)
	local cc = ensureMarqueeTintCC()
	if not cc then return end
	local safeDur = math.clamp(tonumber(durationSec) or 1.4, 0.15, SCREEN_TINT_WATCHDOG_SEC)
	local now = os.clock()
	tintToken += 1
	local myToken = tintToken
	tintStartedAt = now
	tintExpiresAt = now + safeDur
	tintActive = true

	local safeTint = clampMatteColor(tintColor, Color3.fromRGB(204, 208, 217))
	pcall(function()
		cc.TintColor = safeTint
		cc.Brightness = 0.01
		cc.Saturation = math.clamp(tonumber(saturation) or -0.18, -0.6, 0.1)
		cc.Contrast = math.clamp(tonumber(contrast) or 0.14, -0.2, 0.45)
		cc.Enabled = true
	end)
	task.delay(safeDur, function()
		if tintToken == myToken then MarqueeSetPieceVfx.clearScreenTint() end
	end)
end

function MarqueeSetPieceVfx.getScreenTintWatchdogRemaining(): number
	if not tintActive then return 0 end
	local rem = math.min(tintExpiresAt, tintStartedAt + SCREEN_TINT_WATCHDOG_SEC) - os.clock()
	return math.max(0, rem)
end

local function ensureFolder(): Folder?
	local cam = Workspace.CurrentCamera
	local targetParent: Instance = cam or Workspace
	local f = vfxFolder
	if f and f.Parent then
		if cam and f.Parent ~= cam then pcall(function() f.Parent = cam end) end
		return f
	end
	local existing = targetParent:FindFirstChild("MarqueeSetPieceVfx")
	if existing and existing:IsA("Folder") then
		existing.Archivable = false
		vfxFolder = existing
		return existing
	end
	local ok, created = pcall(function()
		local f = Instance.new("Folder")
		f.Name = "MarqueeSetPieceVfx"
		f.Archivable = false
		f.Parent = targetParent
		return f
	end)
	if ok and created then
		vfxFolder = created
		return created
	end
	return nil
end

local function queueBulkMove(part: BasePart, cf: CFrame)
	bulkCount += 1
	bulkParts[bulkCount] = part
	bulkCFrames[bulkCount] = cf
end

function MarqueeSetPieceVfx.flushBulkMoves(): number
	if bulkCount == 0 then return 0 end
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
				if p and p.Parent then p.CFrame = bulkCFrames[i] end
			end)
		end
	end
	table.clear(bulkParts)
	table.clear(bulkCFrames)
	bulkCount = 0
	return moved
end

local function recycleSlot(slot: PoolSlot)
	if not slot.inUse then return end
	if slot.activeTween then
		pcall(function() slot.activeTween:Cancel() end)
		slot.activeTween = nil
	end
	slot.inUse = false
	slot.token += 1
	slot.expiresAt = 0
	pcall(function() slot.part.Transparency = 1 end)
	queueBulkMove(slot.part, PARKED_CFRAME)
end

local function stepPool()
	local now = os.clock()
	if tintActive and (now >= tintExpiresAt or (now - tintStartedAt) >= SCREEN_TINT_WATCHDOG_SEC) then MarqueeSetPieceVfx.clearScreenTint() end
	for i = 1, #pool do
		local slot = pool[i]
		if slot.inUse and now >= slot.expiresAt then recycleSlot(slot) end
	end
	MarqueeSetPieceVfx.flushBulkMoves()
end

local function ensureStepper()
	if stepConn then return end
	pcall(function()
		local sig = RunService.Heartbeat or RunService.PreRender
		if sig then stepConn = sig:Connect(function() stepPool() end) end
	end)
end

local function acquireSlot(folder: Folder): PoolSlot?
	if #pool < MAX_CLIENT_PARTS then
		-- Lazy pool growth capped strictly at MAX_CLIENT_PARTS (Pyseph/ObjectCache pattern)
		local ok, part = pcall(function()
			local p = Instance.new("Part")
			p.Name = "MarqueeVfx_" .. tostring(#pool + 1)
			p.Archivable = false
			p.Anchored = true
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
			p.CastShadow = false
			p.Material = Enum.Material.SmoothPlastic
			p.Transparency = 1
			p.Size = Vector3.new(1, 1, 1)
			p.CFrame = PARKED_CFRAME
			p.Parent = folder
			return p
		end)
		if ok and part then
			local slot: PoolSlot = {
				part = part,
				inUse = true,
				token = 1,
				expiresAt = 0,
				activeTween = nil,
			}
			table.insert(pool, slot)
			return slot
		end
	end

	-- Prefer free slot
	for _ = 1, #pool do
		local cand = pool[poolCursor]
		poolCursor = (poolCursor % #pool) + 1
		if not cand.inUse then
			cand.inUse = true
			cand.token += 1
			return cand
		end
	end
	if #pool == 0 then return nil end
	-- Saturated: recycle oldest slot cleanly with zero Instance.new churn
	local recycled = pool[poolCursor]
	poolCursor = (poolCursor % #pool) + 1
	if recycled.activeTween then
		pcall(function() recycled.activeTween:Cancel() end)
		recycled.activeTween = nil
	end
	recycled.inUse = true
	recycled.token += 1
	return recycled
end

local function getCraterStencil(): any?
	if craterChecked then return cachedCraterStencil end
	craterChecked = true
	pcall(function()
		local mod = script.Parent:FindFirstChild("ViewportCraterStencil")
		if mod and mod:IsA("ModuleScript") then
			local loaded = (require :: (ModuleScript) -> any)(mod)
			cachedCraterStencil = loaded
			if loaded and type(loaded.init) == "function" then (loaded.init :: () -> ())() end
		end
	end)
	return cachedCraterStencil
end

local function spawnImpactCrater(originPos: Vector3, radius: number, themeColor: Color3?)
	local stencil = getCraterStencil()
	if not stencil or type(stencil.spawnCrater) ~= "function" then return end
	local hitPos = originPos
	local hitNormal = Vector3.yAxis
	pcall(function()
		local rp = RaycastParams.new()
		rp.FilterType = Enum.RaycastFilterType.Exclude
		local exclude: { Instance } = {}
		if vfxFolder then table.insert(exclude, vfxFolder) end
		local cam = Workspace.CurrentCamera
		if cam then table.insert(exclude, cam) end
		rp.FilterDescendantsInstances = exclude
		rp.IgnoreWater = true
		local hit = Workspace:Raycast(originPos + Vector3.new(0, 4.0, 0), Vector3.new(0, -18.0, 0), rp)
		if hit then
			hitPos = hit.Position
			hitNormal = hit.Normal
		end
	end)
	pcall(stencil.spawnCrater, hitPos, hitNormal, radius, themeColor)
end

local function getVfxScale(): number
	if cachedGovernor == nil then
		local ok, mod = pcall(function() return require(script.Parent:WaitForChild("ThermalFpsGovernor", 2)) end)
		cachedGovernor = if ok and mod then mod else false
	end
	if cachedGovernor and type(cachedGovernor.getVfxScale) == "function" then
		local ok, scale = pcall(cachedGovernor.getVfxScale)
		if ok and type(scale) == "number" and scale > 0 then return math.clamp(scale, 0.25, 1.0) end
	end
	return 1.0
end

local function triggerCue(cueId: any, worldPos: Vector3?)
	if type(cueId) ~= "string" or cueId == "" then return end
	if cachedVfxController == nil then
		local ok, mod = pcall(function() return require(script.Parent:WaitForChild("VfxController", 2)) end)
		cachedVfxController = if ok and mod then mod else false
	end
	if cachedVfxController and type(cachedVfxController.playFoley) == "function" then pcall(cachedVfxController.playFoley, cueId, worldPos) end
end

local function spawnMattePart(size: Vector3, cf: CFrame, color: Color3, material: Enum.Material, transparency: number, shape: Enum.PartType?, ttlSec: number): BasePart?
	local folder = ensureFolder()
	if not folder then return nil end
	ensureStepper()
	local slot = acquireSlot(folder)
	if not slot then return nil end
	local p = slot.part
	slot.expiresAt = os.clock() + math.max(0.15, ttlSec)
	pcall(function()
		p.Archivable = false
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Size = size
		p.Color = color
		p.Material = material
		p.Transparency = transparency
		if shape and p:IsA("Part") then p.Shape = shape end
	end)
	queueBulkMove(p, cf)
	return p
end

local function tweenFade(part: BasePart?, goalSize: Vector3, goalTransparency: number, duration: number)
	if not part then return end
	pcall(function()
		local info = TweenInfo.new(math.max(0.1, duration), Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		local tw = TweenService:Create(part, info, {
			Size = goalSize,
			Transparency = goalTransparency,
		})
		for i = 1, #pool do
			if pool[i].part == part then
				pool[i].activeTween = tw
				break
			end
		end
		tw:Play()
	end)
end

local function spawnBeamSegment(a: Vector3, b: Vector3, thickness: number, color: Color3, material: Enum.Material, ttl: number)
	local diff = b - a
	local len = diff.Magnitude
	if len < 0.2 then return end
	local mid = (a + b) * 0.5
	local seg = spawnMattePart(Vector3.new(thickness, thickness, len), CFrame.lookAt(mid, b), color, material, 0.25, Enum.PartType.Block, ttl)
	tweenFade(seg, Vector3.new(thickness * 0.2, thickness * 0.2, len), 1, ttl)
end

local function scaledCount(baseCount: number, minCount: number): number
	local scale = getVfxScale()
	return math.max(minCount, math.floor(baseCount * scale + 0.5))
end

local function renderSpatialDome(payload: { [string]: any }, primary: Color3, accent: Color3)
	local origin = if typeof(payload.origin) == "Vector3" then payload.origin else Vector3.new(0, 5, 0)
	local radius = if type(payload.radius) == "number" then payload.radius else 42
	if payload.swapped == true and typeof(payload.targetPos) == "Vector3" then
		spawnBeamSegment(origin, payload.targetPos, 0.9, accent, Enum.Material.Glass, 0.45)
		local burst = spawnMattePart(Vector3.new(2, 2, 2), CFrame.new(payload.targetPos), primary, Enum.Material.ForceField, 0.35, Enum.PartType.Ball, 0.4)
		tweenFade(burst, Vector3.new(10, 10, 10), 1, 0.4)
		return
	end
	local ttl = math.min(6.0, if type(payload.durationSec) == "number" then payload.durationSec else 5.0)
	local dome = spawnMattePart(Vector3.new(4, 4, 4), CFrame.new(origin), primary, Enum.Material.ForceField, 0.72, Enum.PartType.Ball, ttl)
	tweenFade(dome, Vector3.new(radius * 2, radius * 2, radius * 2), 0.94, ttl)
	local ring = spawnMattePart(Vector3.new(0.6, radius * 2, radius * 2), CFrame.new(origin) * CFrame.Angles(0, 0, math.pi * 0.5), accent, Enum.Material.Glass, 0.45, Enum.PartType.Cylinder, ttl)
	tweenFade(ring, Vector3.new(0.2, radius * 2.08, radius * 2.08), 1, ttl)
end

local function renderTwoWayPortal(payload: { [string]: any }, primary: Color3, accent: Color3)
	local posA = payload.portalAPos or payload.origin
	local posB = payload.portalBPos or payload.destination
	local ttl = if payload.traversed == true then 0.55 else math.min(8.0, if type(payload.durationSec) == "number" then payload.durationSec else 6.0)
	local radius = if type(payload.radius) == "number" then payload.radius else 6.5
	local spots = { posA, posB }
	for _, spot in ipairs(spots) do
		if typeof(spot) == "Vector3" then
			local frame = spawnMattePart(Vector3.new(1.2, radius * 2, radius * 2), CFrame.new(spot), primary, Enum.Material.Glass, 0.35, Enum.PartType.Cylinder, ttl)
			tweenFade(frame, Vector3.new(0.4, radius * 2.1, radius * 2.1), 1, ttl)
			local veil = spawnMattePart(Vector3.new(0.4, radius * 1.6, radius * 1.6), CFrame.new(spot), accent, Enum.Material.ForceField, 0.55, Enum.PartType.Cylinder, ttl)
			tweenFade(veil, Vector3.new(0.15, radius * 1.7, radius * 1.7), 1, ttl)
		end
	end
	if typeof(posA) == "Vector3" and typeof(posB) == "Vector3" then spawnBeamSegment(posA, posB, 0.35, accent, Enum.Material.ForceField, 0.5) end
end

local function renderGiantShockwave(payload: { [string]: any }, primary: Color3, accent: Color3)
	local origin = if typeof(payload.origin) == "Vector3" then payload.origin else Vector3.new(0, 5, 0)
	local radius = if type(payload.radius) == "number" then payload.radius else 30
	local rings = scaledCount(if type(payload.shockRings) == "number" then payload.shockRings else 3, 1)
	for i = 1, rings do
		local ttl = 0.55 + i * 0.18
		local ring =
			spawnMattePart(Vector3.new(1.1, 4, 4), CFrame.new(origin + Vector3.new(0, i * 0.4, 0)) * CFrame.Angles(0, 0, math.pi * 0.5), if i % 2 == 1 then primary else accent, Enum.Material.ForceField, 0.32, Enum.PartType.Cylinder, ttl)
		tweenFade(ring, Vector3.new(0.25, radius * (1.7 + i * 0.28), radius * (1.7 + i * 0.28)), 1, ttl)
	end
	local shards = scaledCount(8, 3)
	for i = 1, shards do
		local ang = (i / shards) * math.pi * 2
		local p = origin + Vector3.new(math.cos(ang) * 6, 1.5, math.sin(ang) * 6)
		local shard = spawnMattePart(Vector3.new(1.6, 3.8, 1.6), CFrame.new(p) * CFrame.Angles(0.3, ang, 0), accent, Enum.Material.SmoothPlastic, 0.15, Enum.PartType.Block, 0.75)
		tweenFade(shard, Vector3.new(0.6, 1.2, 0.6), 1, 0.75)
	end
	spawnImpactCrater(origin, math.clamp(radius * 0.65, 4, 20), primary)
end

local function renderSplineFlight(payload: { [string]: any }, primary: Color3, accent: Color3)
	local pts = payload.splinePoints
	if type(pts) ~= "table" or #pts < 2 then return end
	local step = if getVfxScale() < 0.5 then 2 else 1
	local i = 1
	while i < #pts do
		local a = pts[i]
		local b = pts[math.min(#pts, i + step)]
		if typeof(a) == "Vector3" and typeof(b) == "Vector3" then
			spawnBeamSegment(a, b, 2.2, primary, Enum.Material.SmoothPlastic, 1.1)
			spawnBeamSegment(a + Vector3.new(0, 0.8, 0), b + Vector3.new(0, 0.8, 0), 1.0, accent, Enum.Material.Glass, 0.9)
		end
		i += step
	end
end

local function renderFractureTidal(payload: { [string]: any }, primary: Color3, accent: Color3)
	local origin = if typeof(payload.waveOrigin) == "Vector3" then payload.waveOrigin elseif typeof(payload.origin) == "Vector3" then payload.origin else Vector3.new(0, 5, 0)
	local dir = if typeof(payload.waveDir) == "Vector3" then payload.waveDir else Vector3.new(0, 0, -1)
	local planes = scaledCount(if type(payload.fracturePlanes) == "number" then payload.fracturePlanes else 5, 2)
	for i = 1, planes do
		local offset = dir * (4 + i * 2.5) + Vector3.new(0, 3 + (i % 2) * 2, 0)
		local p = spawnMattePart(Vector3.new(6, 7, 0.4), CFrame.lookAt(origin + offset, origin + offset + dir) * CFrame.Angles(0.15 * i, 0.25 * (i - 2), 0.35), primary, Enum.Material.Glass, 0.35, Enum.PartType.Block, 0.95)
		tweenFade(p, Vector3.new(12, 11, 0.15), 1, 0.95)
	end
	local w = if type(payload.waveWidth) == "number" then payload.waveWidth else 28
	local crest = spawnMattePart(Vector3.new(w, 8, 4), CFrame.lookAt(origin + dir * 8, origin + dir * 24), accent, Enum.Material.ForceField, 0.42, Enum.PartType.Block, 1.35)
	tweenFade(crest, Vector3.new(w * 1.25, 11, 6), 1, 1.35)
end

local function renderGravityMeteor(payload: { [string]: any }, primary: Color3, accent: Color3)
	local target = if typeof(payload.meteorEnd) == "Vector3" then payload.meteorEnd elseif typeof(payload.targetPos) == "Vector3" then payload.targetPos else Vector3.new(0, 5, 0)
	local start = if typeof(payload.meteorStart) == "Vector3" then payload.meteorStart else target + Vector3.new(0, 80, 0)
	local descent = if type(payload.descentSec) == "number" then payload.descentSec else 0.85
	local radius = if type(payload.radius) == "number" then payload.radius else 32
	local rock = spawnMattePart(Vector3.new(10, 10, 10), CFrame.new(start), Color3.fromRGB(92, 82, 108), Enum.Material.SmoothPlastic, 0.08, Enum.PartType.Ball, descent + 0.5)
	if rock then pcall(function()
		TweenService:Create(rock, TweenInfo.new(descent, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			CFrame = CFrame.new(target),
			Transparency = 0.85,
		}):Play()
	end) end
	local well = spawnMattePart(Vector3.new(0.8, radius * 2, radius * 2), CFrame.new(target) * CFrame.Angles(0, 0, math.pi * 0.5), primary, Enum.Material.ForceField, 0.52, Enum.PartType.Cylinder, 2.2)
	tweenFade(well, Vector3.new(0.3, radius * 0.3, radius * 0.3), 1, 2.2)
	spawnBeamSegment(start, target, 1.2, accent, Enum.Material.Glass, descent)
	task.delay(descent, function() spawnImpactCrater(target, math.clamp(radius * 0.72, 4, 22), primary) end)
end

local function renderWheelBarrage(payload: { [string]: any }, primary: Color3, accent: Color3)
	local path = payload.dashPath
	local endPos = if typeof(payload.targetPos) == "Vector3" then payload.targetPos elseif typeof(payload.origin) == "Vector3" then payload.origin else Vector3.new(0, 5, 0)
	if type(path) == "table" then
		local step = if getVfxScale() < 0.5 then 2 else 1
		local i = 1
		while i <= #path do
			local pt = path[i]
			if typeof(pt) == "Vector3" then
				local wheel = spawnMattePart(Vector3.new(2.2, 6, 6), CFrame.new(pt), primary, Enum.Material.SmoothPlastic, 0.25, Enum.PartType.Cylinder, 0.55)
				tweenFade(wheel, Vector3.new(1.0, 8, 8), 1, 0.55)
			end
			i += step
		end
	end
	local burst = scaledCount(if type(payload.barrageCount) == "number" then payload.barrageCount else 12, 4)
	for i = 1, burst do
		local ang = (i / burst) * math.pi * 2
		local outer = endPos + Vector3.new(math.cos(ang) * 14, 1.2, math.sin(ang) * 14)
		spawnBeamSegment(endPos, outer, 1.1, accent, Enum.Material.Glass, 0.5)
	end
end

local function renderAfterimagePounce(payload: { [string]: any }, primary: Color3, accent: Color3)
	local pts = payload.pouncePoints
	if type(pts) ~= "table" or #pts < 2 then return end
	local ttl = if type(payload.afterimageTtlSec) == "number" then payload.afterimageTtlSec else 0.65
	for i = 1, #pts - 1 do
		local a = pts[i]
		local b = pts[i + 1]
		if typeof(a) == "Vector3" and typeof(b) == "Vector3" then
			local ghost = spawnMattePart(Vector3.new(2.4, 5.2, 1.8), CFrame.lookAt(a, b), primary, Enum.Material.Glass, 0.45, Enum.PartType.Block, ttl)
			tweenFade(ghost, Vector3.new(2.8, 5.6, 2.0), 1, ttl)
			spawnBeamSegment(a, b, 0.85, accent, Enum.Material.ForceField, ttl)
		end
	end
end

local function renderHealGlideRebirth(payload: { [string]: any }, primary: Color3, accent: Color3)
	local origin = if typeof(payload.origin) == "Vector3" then payload.origin else Vector3.new(0, 5, 0)
	local wingMat = if payload.ashShieldTriggered == true then Enum.Material.ForceField else Enum.Material.Glass
	for side = -1, 1, 2 do
		local wing = spawnMattePart(
			Vector3.new(12, 1.2, 4.5),
			CFrame.new(origin + Vector3.new(side * 6.5, 2.2, 0)) * CFrame.Angles(0, side * 0.25, side * 0.28),
			if payload.ashShieldTriggered == true then accent else primary,
			wingMat,
			0.35,
			Enum.PartType.Block,
			0.95
		)
		tweenFade(wing, Vector3.new(16, 0.6, 6.5), 1, 0.95)
	end
	local aura = spawnMattePart(Vector3.new(3, 3, 3), CFrame.new(origin), accent, Enum.Material.ForceField, 0.48, Enum.PartType.Ball, 0.85)
	tweenFade(aura, Vector3.new(18, 18, 18), 1, 0.85)
end

local function renderTemporalRewind(payload: { [string]: any }, primary: Color3, accent: Color3)
	local origin = if typeof(payload.origin) == "Vector3" then payload.origin else Vector3.new(0, 5, 0)
	local rewindPos = if typeof(payload.rewindPos) == "Vector3" then payload.rewindPos else origin
	local outer = spawnMattePart(Vector3.new(0.45, 16, 16), CFrame.new(origin) * CFrame.Angles(0, 0, math.pi * 0.5), primary, Enum.Material.ForceField, 0.35, Enum.PartType.Cylinder, 1.0)
	tweenFade(outer, Vector3.new(0.2, 22, 22), 1, 1.0)
	local inner = spawnMattePart(Vector3.new(0.45, 10, 10), CFrame.new(rewindPos) * CFrame.Angles(0, 0, math.pi * 0.5), accent, Enum.Material.Glass, 0.4, Enum.PartType.Cylinder, 1.0)
	tweenFade(inner, Vector3.new(0.2, 14, 14), 1, 1.0)
	if payload.rewound == true then spawnBeamSegment(origin, rewindPos, 0.75, primary, Enum.Material.Glass, 0.75) end
end

local function renderCorridorStarCage(payload: { [string]: any }, primary: Color3, accent: Color3)
	local startPos = if typeof(payload.tunnelStart) == "Vector3" then payload.tunnelStart else payload.origin
	local endPos = if typeof(payload.tunnelEnd) == "Vector3" then payload.tunnelEnd else payload.targetPos
	if typeof(startPos) == "Vector3" and typeof(endPos) == "Vector3" then spawnBeamSegment(startPos, endPos, 1.5, primary, Enum.Material.ForceField, 1.0) end
	if typeof(endPos) == "Vector3" then
		local r = if type(payload.cageRadius) == "number" then payload.cageRadius else 18
		local posts = scaledCount(if type(payload.cagePosts) == "number" then payload.cagePosts else 8, 4)
		for i = 1, posts do
			local ang = (i / posts) * math.pi * 2
			local postPos = endPos + Vector3.new(math.cos(ang) * r, 5, math.sin(ang) * r)
			local post = spawnMattePart(Vector3.new(0.85, 12, 0.85), CFrame.new(postPos), accent, Enum.Material.Glass, 0.35, Enum.PartType.Block, 2.2)
			tweenFade(post, Vector3.new(0.35, 13, 0.35), 1, 2.2)
		end
	end
end

local function renderStealthDomain(payload: { [string]: any }, primary: Color3, accent: Color3)
	local origin = if typeof(payload.origin) == "Vector3" then payload.origin else Vector3.new(0, 5, 0)
	local radius = if type(payload.radius) == "number" then payload.radius else 28
	local floorDisc = spawnMattePart(Vector3.new(0.6, radius * 2, radius * 2), CFrame.new(origin) * CFrame.Angles(0, 0, math.pi * 0.5), primary, Enum.Material.ForceField, 0.55, Enum.PartType.Cylinder, 2.8)
	tweenFade(floorDisc, Vector3.new(0.25, radius * 2.05, radius * 2.05), 1, 2.8)
	local clones = payload.clonePositions
	if type(clones) == "table" then
		local cap = scaledCount(#clones, 1)
		for i = 1, math.min(#clones, cap) do
			local cp = clones[i]
			if typeof(cp) == "Vector3" then
				local fig = spawnMattePart(Vector3.new(2.2, 5.4, 1.8), CFrame.new(cp + Vector3.new(0, 2.5, 0)), accent, Enum.Material.SmoothPlastic, 0.42, Enum.PartType.Block, 2.4)
				tweenFade(fig, Vector3.new(2.2, 5.4, 1.8), 1, 2.4)
			end
		end
	end
end

local function renderLawPillarsBeam(payload: { [string]: any }, primary: Color3, accent: Color3)
	local origin = if typeof(payload.origin) == "Vector3" then payload.origin else Vector3.new(0, 5, 0)
	local dir = if typeof(payload.aimDir) == "Vector3" then payload.aimDir else Vector3.new(0, 0, -1)
	local pillars = payload.pillarPositions
	if type(pillars) == "table" then
		local cap = scaledCount(#pillars, 2)
		for i = 1, math.min(#pillars, cap) do
			local pp = pillars[i]
			if typeof(pp) == "Vector3" then
				local pil = spawnMattePart(Vector3.new(2.2, 14, 2.2), CFrame.new(pp + Vector3.new(0, 7, 0)), primary, Enum.Material.SmoothPlastic, 0.25, Enum.PartType.Block, 2.0)
				tweenFade(pil, Vector3.new(1.2, 16, 1.2), 1, 2.0)
			end
		end
	end
	local beamLen = if type(payload.beamLength) == "number" then payload.beamLength else 52
	spawnBeamSegment(origin + Vector3.new(0, 2, 0), origin + Vector3.new(0, 2, 0) + dir * beamLen, 1.6, accent, Enum.Material.Glass, 0.85)
end

local function renderCycloneChainLightning(payload: { [string]: any }, primary: Color3, accent: Color3)
	local center = if typeof(payload.cycloneStart) == "Vector3" then payload.cycloneStart elseif typeof(payload.origin) == "Vector3" then payload.origin else Vector3.new(0, 5, 0)
	local rings = scaledCount(if type(payload.ringCount) == "number" then payload.ringCount else 5, 2)
	for i = 1, rings do
		local w = 6 + i * 3.8
		local ring = spawnMattePart(Vector3.new(0.8, w, w), CFrame.new(center + Vector3.new(0, i * 2.4, 0)) * CFrame.Angles(0.08 * (i % 2), 0, math.pi * 0.5), primary, Enum.Material.ForceField, 0.45, Enum.PartType.Cylinder, 1.8)
		tweenFade(ring, Vector3.new(0.3, w * 1.4, w * 1.4), 1, 1.8)
	end
	local hops = payload.hopPoints
	if type(hops) == "table" and #hops >= 2 then
		for i = 1, #hops - 1 do
			local a = hops[i]
			local b = hops[i + 1]
			if typeof(a) == "Vector3" and typeof(b) == "Vector3" then spawnBeamSegment(a, b, 0.65, accent, Enum.Material.Glass, 0.45) end
		end
	end
end

local function renderSunPillarLance(payload: { [string]: any }, primary: Color3, accent: Color3)
	local origin = if typeof(payload.origin) == "Vector3" then payload.origin else Vector3.new(0, 5, 0)
	local r = if type(payload.domeRadius) == "number" then payload.domeRadius else 22
	local pillar = spawnMattePart(Vector3.new(44, r * 1.3, r * 1.3), CFrame.new(origin + Vector3.new(0, 22, 0)) * CFrame.Angles(0, 0, math.pi * 0.5), primary, Enum.Material.ForceField, 0.55, Enum.PartType.Cylinder, 1.8)
	tweenFade(pillar, Vector3.new(52, r * 1.5, r * 1.5), 1, 1.8)
	if typeof(payload.lanceStart) == "Vector3" and typeof(payload.lanceEnd) == "Vector3" then
		local lw = if type(payload.lanceWidth) == "number" then payload.lanceWidth else 5.5
		spawnBeamSegment(payload.lanceStart, payload.lanceEnd, lw * 0.45, accent, Enum.Material.Glass, 0.8)
	end
	spawnImpactCrater(origin, math.clamp(r * 0.72, 4, 22), primary)
end

local function renderMistDecoySwap(payload: { [string]: any }, primary: Color3, accent: Color3)
	local decoyPos = if typeof(payload.decoyPos) == "Vector3" then payload.decoyPos elseif typeof(payload.origin) == "Vector3" then payload.origin else Vector3.new(0, 5, 0)
	local newPos = if typeof(payload.newPos) == "Vector3" then payload.newPos else decoyPos
	local veil = spawnMattePart(Vector3.new(5, 6, 5), CFrame.new(decoyPos + Vector3.new(0, 2.5, 0)), primary, Enum.Material.Glass, 0.5, Enum.PartType.Ball, 1.4)
	tweenFade(veil, Vector3.new(12, 10, 12), 1, 1.4)
	local decoy = spawnMattePart(Vector3.new(2.2, 5.2, 1.8), CFrame.new(decoyPos + Vector3.new(0, 2.6, 0)), accent, Enum.Material.SmoothPlastic, 0.45, Enum.PartType.Block, 1.8)
	tweenFade(decoy, Vector3.new(2.2, 5.2, 1.8), 1, 1.8)
	spawnBeamSegment(decoyPos, newPos, 0.5, primary, Enum.Material.ForceField, 0.45)
end

local RENDERERS: { [string]: ({ [string]: any }, Color3, Color3) -> () } = {
	SpatialDome = renderSpatialDome,
	TwoWayPortal = renderTwoWayPortal,
	GiantShockwave = renderGiantShockwave,
	SplineFlight = renderSplineFlight,
	FractureTidal = renderFractureTidal,
	GravityMeteor = renderGravityMeteor,
	WheelBarrage = renderWheelBarrage,
	AfterimagePounce = renderAfterimagePounce,
	HealGlideRebirth = renderHealGlideRebirth,
	TemporalRewind = renderTemporalRewind,
	CorridorStarCage = renderCorridorStarCage,
	StealthDomain = renderStealthDomain,
	LawPillarsBeam = renderLawPillarsBeam,
	CycloneChainLightning = renderCycloneChainLightning,
	SunPillarLance = renderSunPillarLance,
	MistDecoySwap = renderMistDecoySwap,
}

function MarqueeSetPieceVfx.playSetPieceVfx(payload: { [string]: any }): boolean
	if type(payload) ~= "table" then return false end
	local kind = payload.kind
	if type(kind) ~= "string" then return false end
	local renderer = RENDERERS[kind]
	if not renderer then return false end
	local primary = clampMatteColor(payload.color, Color3.fromRGB(164, 186, 208))
	local accent = clampMatteColor(payload.accentColor, Color3.fromRGB(204, 210, 217))
	local pos = if typeof(payload.origin) == "Vector3" then payload.origin else nil
	triggerCue(payload.cueId, pos)
	if kind == "SpatialDome" or kind == "GravityMeteor" or kind == "SunPillarLance" or kind == "StealthDomain" or kind == "TemporalRewind" then MarqueeSetPieceVfx.triggerScreenTint(primary, 1.2) end
	renderer(payload, primary, accent)
	return true
end

function MarqueeSetPieceVfx.getActivePartCount(): number
	local now = os.clock()
	local count = 0
	for i = 1, #pool do
		local slot = pool[i]
		if slot.inUse then
			if now >= slot.expiresAt then
				recycleSlot(slot)
			else
				count += 1
			end
		end
	end
	return count
end

function MarqueeSetPieceVfx.getPoolCapacity(): number return MAX_CLIENT_PARTS end

function MarqueeSetPieceVfx.clearAll()
	MarqueeSetPieceVfx.clearScreenTint()
	for i = 1, #pool do
		recycleSlot(pool[i])
	end
	MarqueeSetPieceVfx.flushBulkMoves()
end

function MarqueeSetPieceVfx.init()
	if initialized then return end
	initialized = true
	ensureFolder()
	ensureStepper()
end

return MarqueeSetPieceVfx
