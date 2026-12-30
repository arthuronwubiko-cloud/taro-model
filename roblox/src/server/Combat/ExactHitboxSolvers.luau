--!strict
-- ExactHitboxSolvers.luau
-- Server-authoritative exact spatial hitbox solvers reusing persistent OverlapParams & RaycastParams.
-- Implements:
--   1. querySweptBox(originCF, size, delta, params)         — t=0 GetPartBoundsInBox unioned with swept Blockcast
--   2. queryFrontalCone(originCF, radius, halfAngleDeg, yMin, yMax, params)
--                                                           — R=22.0 st, 37.5 deg half-angle, Y in [-3.5,+4.5] + 2.2-st point-blank sphere
--   3. queryAnnularRing(center, innerR, outerR, slabHeight, params)
--                                                           — jumpable H=3.2 st (< 7.2 st R15 jump apex), v=65.0 st/s (1.08 st/frame < 5.5 st width)
--   4. queryChainedBeam(origin, dir, totalLen, radius, params)
--                                                           — t=0 muzzle GetPartBoundsInRadius + chained <=1,000-st Spherecast segments piercing >1,024 st

local Workspace = game:GetService("Workspace")

export type HitboxQueryParams = {
	excludeInstances: { Instance }?,
	includeInstances: { Instance }?,
	ExcludeInstances: { Instance }?,
	IncludeInstances: { Instance }?,
	collisionGroup: string?,
	maxParts: number?,
	respectCanCollide: boolean?,
	ignoreWater: boolean?,
	bruteForceAllSlow: boolean?,
	pierce: boolean?,
	maxPierceHits: number?,
}

export type SweptBoxResult = {
	parts: { BasePart },
	models: { Model },
	t0Count: number,
	sweepHit: RaycastResult?,
	segmentCount: number,
	endCFrame: CFrame,
}

export type ConeQueryResult = {
	parts: { BasePart },
	models: { Model },
	pointBlankCount: number,
	coneCount: number,
	radius: number,
	halfAngleDeg: number,
	yMin: number,
	yMax: number,
}

export type AnnularRingResult = {
	parts: { BasePart },
	models: { Model },
	innerRadius: number,
	outerRadius: number,
	slabHeight: number,
}

export type BeamSegment = {
	index: number,
	origin: Vector3,
	delta: Vector3,
	length: number,
}

export type ChainedBeamResult = {
	parts: { BasePart },
	models: { Model },
	muzzleCount: number,
	segmentHits: { RaycastResult },
	segments: { BeamSegment },
	endPosition: Vector3,
	totalLength: number,
}

local ExactHitboxSolvers = {}

-- Canonical Combat Hitbox Constants
ExactHitboxSolvers.M1_SWEPT_BOX_SIZE = Vector3.new(6.5, 5.5, 6.5)
ExactHitboxSolvers.RUSH_GRAB_BOX_SIZE = Vector3.new(8.5, 6.0, 4.5)
ExactHitboxSolvers.RUSH_GRAB_SPEED = 140.0

ExactHitboxSolvers.DEFAULT_CONE_RADIUS = 22.0
ExactHitboxSolvers.DEFAULT_CONE_HALF_ANGLE_DEG = 37.5
ExactHitboxSolvers.DEFAULT_CONE_Y_MIN = -3.5
ExactHitboxSolvers.DEFAULT_CONE_Y_MAX = 4.5
ExactHitboxSolvers.CONE_POINT_BLANK_RADIUS = 2.2

ExactHitboxSolvers.DEFAULT_RING_SLAB_HEIGHT = 3.2
ExactHitboxSolvers.R15_JUMP_APEX_STUDS = 7.2
ExactHitboxSolvers.DEFAULT_RING_EXPAND_SPEED = 65.0
ExactHitboxSolvers.DEFAULT_RING_BAND_WIDTH = 5.5
ExactHitboxSolvers.RING_FRAME_STEP_60HZ = 65.0 / 60.0 -- 1.083 st/frame < 5.5 st width

ExactHitboxSolvers.MAX_SPHERECAST_SEGMENT_STUDS = 1000.0
ExactHitboxSolvers.ENGINE_SHAPECAST_LIMIT_STUDS = 1024.0
ExactHitboxSolvers.DEFAULT_MAX_PARTS = 128

-- Persistent reusable OverlapParams & RaycastParams (zero per-query allocation)
-- Sentinel instance ensures FilterDescendantsInstances is never assigned an empty `{}` table.
local FILTER_SENTINEL: Instance = Instance.new("Folder")
FILTER_SENTINEL.Name = "_ExactHitboxFilterSentinel"
local SENTINEL_LIST: { Instance } = { FILTER_SENTINEL }

local persistentOverlapExclude = OverlapParams.new()
persistentOverlapExclude.FilterType = Enum.RaycastFilterType.Exclude
persistentOverlapExclude.FilterDescendantsInstances = SENTINEL_LIST
persistentOverlapExclude.MaxParts = ExactHitboxSolvers.DEFAULT_MAX_PARTS

local persistentOverlapInclude = OverlapParams.new()
persistentOverlapInclude.FilterType = Enum.RaycastFilterType.Include
persistentOverlapInclude.FilterDescendantsInstances = SENTINEL_LIST
persistentOverlapInclude.MaxParts = ExactHitboxSolvers.DEFAULT_MAX_PARTS

local persistentRaycastExclude = RaycastParams.new()
persistentRaycastExclude.FilterType = Enum.RaycastFilterType.Exclude
persistentRaycastExclude.FilterDescendantsInstances = SENTINEL_LIST
persistentRaycastExclude.IgnoreWater = true

local persistentRaycastInclude = RaycastParams.new()
persistentRaycastInclude.FilterType = Enum.RaycastFilterType.Include
persistentRaycastInclude.FilterDescendantsInstances = SENTINEL_LIST
persistentRaycastInclude.IgnoreWater = true

local function resolveFilterLists(params: HitboxQueryParams?): (boolean, { Instance })
	if params then
		local inc = params.includeInstances or params.IncludeInstances
		if inc and #inc > 0 then return true, inc end
		local exc = params.excludeInstances or params.ExcludeInstances
		if exc and #exc > 0 then return false, exc end
	end
	return false, SENTINEL_LIST
end

local function configureOverlapParams(params: HitboxQueryParams?): OverlapParams
	local useInclude, list = resolveFilterLists(params)
	local op = if useInclude then persistentOverlapInclude else persistentOverlapExclude
	op.FilterDescendantsInstances = list
	op.CollisionGroup = if params and params.collisionGroup then params.collisionGroup else "Default"
	op.MaxParts = if params and params.maxParts then math.max(1, math.floor(params.maxParts)) else ExactHitboxSolvers.DEFAULT_MAX_PARTS
	op.RespectCanCollide = if params and params.respectCanCollide ~= nil then params.respectCanCollide else false
	op.BruteForceAllSlow = if params and params.bruteForceAllSlow ~= nil then params.bruteForceAllSlow else false
	return op
end

local function configureRaycastParams(params: HitboxQueryParams?, extraExcludes: { Instance }?): RaycastParams
	local useInclude, list = resolveFilterLists(params)
	local rp = if useInclude then persistentRaycastInclude else persistentRaycastExclude
	if not useInclude and extraExcludes and #extraExcludes > 0 then
		local merged: { Instance } = table.clone(list)
		for _, inst in ipairs(extraExcludes) do
			table.insert(merged, inst)
		end
		rp.FilterDescendantsInstances = merged
	else
		rp.FilterDescendantsInstances = list
	end
	rp.CollisionGroup = if params and params.collisionGroup then params.collisionGroup else "Default"
	rp.IgnoreWater = if params and params.ignoreWater ~= nil then params.ignoreWater else true
	rp.RespectCanCollide = if params and params.respectCanCollide ~= nil then params.respectCanCollide else false
	rp.BruteForceAllSlow = if params and params.bruteForceAllSlow ~= nil then params.bruteForceAllSlow else false
	return rp
end

local function extractCharacterModel(part: BasePart): Model?
	local ancestor = part:FindFirstAncestorOfClass("Model")
	if ancestor and ancestor:FindFirstChildOfClass("Humanoid") then return ancestor end
	return nil
end

local function recordPartHit(part: BasePart, seenParts: { [BasePart]: boolean }, partsOut: { BasePart }, seenModels: { [Model]: boolean }, modelsOut: { Model }): boolean
	if seenParts[part] then return false end
	seenParts[part] = true
	table.insert(partsOut, part)
	local mdl = extractCharacterModel(part)
	if mdl and not seenModels[mdl] then
		seenModels[mdl] = true
		table.insert(modelsOut, mdl)
	end
	return true
end

local function safePartBoundsInBox(cf: CFrame, size: Vector3, op: OverlapParams): { BasePart }
	local ok, result = pcall(function(): { BasePart } return Workspace:GetPartBoundsInBox(cf, size, op) end)
	if ok and type(result) == "table" then return result end
	return {}
end

local function safePartBoundsInRadius(pos: Vector3, radius: number, op: OverlapParams): { BasePart }
	local ok, result = pcall(function(): { BasePart } return Workspace:GetPartBoundsInRadius(pos, radius, op) end)
	if ok and type(result) == "table" then return result end
	return {}
end

local function safeBlockcast(cf: CFrame, size: Vector3, delta: Vector3, rp: RaycastParams): RaycastResult?
	local ok, result = pcall(function(): RaycastResult? return Workspace:Blockcast(cf, size, delta, rp) end)
	if ok then return result end
	return nil
end

local function safeSpherecast(origin: Vector3, radius: number, delta: Vector3, rp: RaycastParams): RaycastResult?
	local ok, result = pcall(function(): RaycastResult? return Workspace:Spherecast(origin, radius, delta, rp) end)
	if ok then return result end
	return nil
end

-- Exposes persistent parameter instances for diagnostics & verification
function ExactHitboxSolvers.getPersistentParams(): (OverlapParams, OverlapParams, RaycastParams, RaycastParams) return persistentOverlapExclude, persistentOverlapInclude, persistentRaycastExclude, persistentRaycastInclude end

-- ============================================================
-- PURE GEOMETRIC HELPERS (Headless-Testable Exact Math)
-- ============================================================

function ExactHitboxSolvers.isPointInFrontalCone(originCF: CFrame, point: Vector3, radius: number?, halfAngleDeg: number?, yMin: number?, yMax: number?, pointBlankRadius: number?): boolean
	local r = math.max(0.1, radius or ExactHitboxSolvers.DEFAULT_CONE_RADIUS)
	local halfDeg = math.clamp(halfAngleDeg or ExactHitboxSolvers.DEFAULT_CONE_HALF_ANGLE_DEG, 1.0, 179.0)
	local loY = yMin or ExactHitboxSolvers.DEFAULT_CONE_Y_MIN
	local hiY = yMax or ExactHitboxSolvers.DEFAULT_CONE_Y_MAX
	local pbR = math.max(0.0, pointBlankRadius or ExactHitboxSolvers.CONE_POINT_BLANK_RADIUS)

	local localPos = originCF:PointToObjectSpace(point)
	if localPos.Magnitude <= pbR then return true end
	if localPos.Y < loY or localPos.Y > hiY then return false end
	if localPos.Magnitude > r then return false end

	-- In Roblox CFrame object space, forward is -Z
	local flatLen = math.sqrt(localPos.X * localPos.X + localPos.Z * localPos.Z)
	if flatLen <= 1e-4 then return true end
	local forwardDot = -localPos.Z / flatLen
	local cosThreshold = math.cos(math.rad(halfDeg))
	return forwardDot >= cosThreshold
end

function ExactHitboxSolvers.isPointInAnnularRing(center: Vector3, point: Vector3, innerR: number, outerR: number, slabHeight: number?): boolean
	local h = math.max(0.1, slabHeight or ExactHitboxSolvers.DEFAULT_RING_SLAB_HEIGHT)
	if math.abs(point.Y - center.Y) > h * 0.5 then return false end
	local dx = point.X - center.X
	local dz = point.Z - center.Z
	local distXZ = math.sqrt(dx * dx + dz * dz)
	local lo = math.max(0, math.min(innerR, outerR))
	local hi = math.max(innerR, outerR)
	return distXZ >= lo and distXZ <= hi
end

function ExactHitboxSolvers.computeRingBandAtTime(elapsedSec: number, expandSpeed: number?, bandWidth: number?): (number, number)
	local t = math.max(0, elapsedSec)
	local v = math.max(1.0, expandSpeed or ExactHitboxSolvers.DEFAULT_RING_EXPAND_SPEED)
	local w = math.max(0.5, bandWidth or ExactHitboxSolvers.DEFAULT_RING_BAND_WIDTH)
	local outerR = v * t
	local innerR = math.max(0, outerR - w)
	return innerR, outerR
end

function ExactHitboxSolvers.planChainedBeamSegments(origin: Vector3, dir: Vector3, totalLen: number, maxSegLen: number?): { BeamSegment }
	local segments: { BeamSegment } = {}
	local len = math.max(0, totalLen)
	if len <= 1e-4 or dir.Magnitude <= 1e-5 then return segments end
	local unitDir = dir.Unit
	local segCap = math.clamp(maxSegLen or ExactHitboxSolvers.MAX_SPHERECAST_SEGMENT_STUDS, 1.0, ExactHitboxSolvers.MAX_SPHERECAST_SEGMENT_STUDS)
	local remaining = len
	local cursor = origin
	local idx = 0
	while remaining > 1e-4 do
		idx += 1
		local step = math.min(remaining, segCap)
		local segDelta = unitDir * step
		table.insert(segments, {
			index = idx,
			origin = cursor,
			delta = segDelta,
			length = step,
		})
		cursor += segDelta
		remaining -= step
	end
	return segments
end

-- ============================================================
-- 1. SWEPT BOX SOLVER (t=0 Overlap Union + Swept Blockcast)
-- ============================================================

function ExactHitboxSolvers.querySweptBox(originCF: CFrame, size: Vector3, delta: Vector3, params: HitboxQueryParams?): SweptBoxResult
	local op = configureOverlapParams(params)
	local rp = configureRaycastParams(params, nil)

	local parts: { BasePart } = {}
	local models: { Model } = {}
	local seenParts: { [BasePart]: boolean } = {}
	local seenModels: { [Model]: boolean } = {}

	-- t = 0 overlap check prevents zero-distance miss when target starts inside hitbox
	local t0Parts = safePartBoundsInBox(originCF, size, op)
	local t0Count = 0
	for _, p in ipairs(t0Parts) do
		if recordPartHit(p, seenParts, parts, seenModels, models) then
			t0Count += 1
		end
	end

	-- Swept Blockcast chained in <= 1,000-st segments for long rushes
	local sweepHit: RaycastResult? = nil
	local segmentCount = 0
	local endCF = originCF + delta
	local totalMag = delta.Magnitude
	if totalMag > 1e-4 then
		local unitDir = delta.Unit
		local remaining = totalMag
		local cursorCF = originCF
		while remaining > 1e-4 do
			segmentCount += 1
			local step = math.min(remaining, ExactHitboxSolvers.MAX_SPHERECAST_SEGMENT_STUDS)
			local segDelta = unitDir * step
			local hit = safeBlockcast(cursorCF, size, segDelta, rp)
			if hit then
				sweepHit = hit
				if hit.Instance and hit.Instance:IsA("BasePart") then recordPartHit(hit.Instance, seenParts, parts, seenModels, models) end
				endCF = cursorCF + unitDir * hit.Distance
				break
			end
			cursorCF = cursorCF + segDelta
			remaining -= step
		end
	end

	return {
		parts = parts,
		models = models,
		t0Count = t0Count,
		sweepHit = sweepHit,
		segmentCount = segmentCount,
		endCFrame = endCF,
	}
end

-- ============================================================
-- 2. FRONTAL CONE SOLVER (R=22, 37.5 deg, Y in [-3.5,+4.5] + 2.2-st PB)
-- ============================================================

function ExactHitboxSolvers.queryFrontalCone(originCF: CFrame, radius: number?, halfAngleDeg: number?, yMin: number?, yMax: number?, params: HitboxQueryParams?): ConeQueryResult
	local r = math.max(0.1, radius or ExactHitboxSolvers.DEFAULT_CONE_RADIUS)
	local halfDeg = math.clamp(halfAngleDeg or ExactHitboxSolvers.DEFAULT_CONE_HALF_ANGLE_DEG, 1.0, 179.0)
	local loY = yMin or ExactHitboxSolvers.DEFAULT_CONE_Y_MIN
	local hiY = yMax or ExactHitboxSolvers.DEFAULT_CONE_Y_MAX
	local pbR = ExactHitboxSolvers.CONE_POINT_BLANK_RADIUS

	local op = configureOverlapParams(params)
	local parts: { BasePart } = {}
	local models: { Model } = {}
	local seenParts: { [BasePart]: boolean } = {}
	local seenModels: { [Model]: boolean } = {}

	-- 2.2-stud point-blank sphere catches targets hugging the caster's hurtbox
	local pbCount = 0
	for _, p in ipairs(safePartBoundsInRadius(originCF.Position, pbR, op)) do
		if recordPartHit(p, seenParts, parts, seenModels, models) then
			pbCount += 1
		end
	end

	-- Broadphase sphere filtered by exact cone half-angle & Y slab
	local coneCount = 0
	for _, p in ipairs(safePartBoundsInRadius(originCF.Position, r, op)) do
		if not seenParts[p] and ExactHitboxSolvers.isPointInFrontalCone(originCF, p.Position, r, halfDeg, loY, hiY, pbR) then
			if recordPartHit(p, seenParts, parts, seenModels, models) then
				coneCount += 1
			end
		end
	end

	return {
		parts = parts,
		models = models,
		pointBlankCount = pbCount,
		coneCount = coneCount,
		radius = r,
		halfAngleDeg = halfDeg,
		yMin = loY,
		yMax = hiY,
	}
end

-- ============================================================
-- 3. JUMPABLE ANNULAR RING SOLVER (H=3.2 < 7.2 st R15 jump apex)
-- ============================================================

function ExactHitboxSolvers.queryAnnularRing(center: Vector3, innerR: number, outerR: number, slabHeight: number?, params: HitboxQueryParams?): AnnularRingResult
	local loR = math.max(0, math.min(innerR, outerR))
	local hiR = math.max(innerR, outerR)
	local h = math.max(0.1, slabHeight or ExactHitboxSolvers.DEFAULT_RING_SLAB_HEIGHT)

	local op = configureOverlapParams(params)
	local parts: { BasePart } = {}
	local models: { Model } = {}
	local seenParts: { [BasePart]: boolean } = {}
	local seenModels: { [Model]: boolean } = {}

	local boxSize = Vector3.new(hiR * 2, h, hiR * 2)
	for _, p in ipairs(safePartBoundsInBox(CFrame.new(center), boxSize, op)) do
		if ExactHitboxSolvers.isPointInAnnularRing(center, p.Position, loR, hiR, h) then recordPartHit(p, seenParts, parts, seenModels, models) end
	end

	return {
		parts = parts,
		models = models,
		innerRadius = loR,
		outerRadius = hiR,
		slabHeight = h,
	}
end

-- ============================================================
-- 4. CHAINED BEAM SOLVER (t=0 Muzzle + <=1,000-st Spherecast Segments)
-- ============================================================

function ExactHitboxSolvers.queryChainedBeam(origin: Vector3, dir: Vector3, totalLen: number, radius: number, params: HitboxQueryParams?): ChainedBeamResult
	local rad = math.max(0.1, radius)
	local len = math.max(0, totalLen)
	local op = configureOverlapParams(params)

	local parts: { BasePart } = {}
	local models: { Model } = {}
	local seenParts: { [BasePart]: boolean } = {}
	local seenModels: { [Model]: boolean } = {}
	local segmentHits: { RaycastResult } = {}

	-- t = 0 muzzle overlap prevents point-blank beam misses
	local muzzleCount = 0
	for _, p in ipairs(safePartBoundsInRadius(origin, rad, op)) do
		if recordPartHit(p, seenParts, parts, seenModels, models) then
			muzzleCount += 1
		end
	end

	local segments = ExactHitboxSolvers.planChainedBeamSegments(origin, dir, len, ExactHitboxSolvers.MAX_SPHERECAST_SEGMENT_STUDS)
	local endPos = if #segments > 0 then (segments[#segments].origin + segments[#segments].delta) else origin
	local pierce = if params and params.pierce ~= nil then params.pierce else true
	local maxPierce = if params and params.maxPierceHits then math.max(1, math.floor(params.maxPierceHits)) else 12
	local extraExcludes: { Instance } = {}

	for _, seg in ipairs(segments) do
		local segCursor = seg.origin
		local segRemaining = seg.length
		local unitDir = seg.delta.Unit
		local subSteps = 0

		while segRemaining > 1e-3 and subSteps < maxPierce do
			subSteps += 1
			local rp = configureRaycastParams(params, extraExcludes)
			local hit = safeSpherecast(segCursor, rad, unitDir * segRemaining, rp)
			if not hit then break end

			table.insert(segmentHits, hit)
			local hitInst = hit.Instance
			if hitInst and hitInst:IsA("BasePart") then recordPartHit(hitInst, seenParts, parts, seenModels, models) end

			if not pierce or #segmentHits >= maxPierce then
				endPos = hit.Position
				return {
					parts = parts,
					models = models,
					muzzleCount = muzzleCount,
					segmentHits = segmentHits,
					segments = segments,
					endPosition = endPos,
					totalLength = (endPos - origin).Magnitude,
				}
			end

			if hitInst then
				local mdl = if hitInst:IsA("BasePart") then extractCharacterModel(hitInst) else nil
				table.insert(extraExcludes, mdl or hitInst)
			end
			local advance = math.max(0.25, hit.Distance)
			if advance >= segRemaining then break end
			segCursor += unitDir * advance
			segRemaining -= advance
		end
	end

	return {
		parts = parts,
		models = models,
		muzzleCount = muzzleCount,
		segmentHits = segmentHits,
		segments = segments,
		endPosition = endPos,
		totalLength = len,
	}
end

return ExactHitboxSolvers
