--!strict
-- ExactHitboxSolvers (Server-Authoritative Spatial Hitbox Solvers)
-- Reuses module-level OverlapParams & RaycastParams (0 per-cast allocations) across:
--   1. Swept melee / rush boxes: t=0 GetPartBoundsInBox + swept Blockcast pierce loop
--   2. Frontal cones: R=22 st, halfAngle=37.5 deg (75 deg full), Y in [-3.5, +4.5], 2.2-st point-blank
--   3. Jumpable annular rings: H=3.2 st vertical clearance band
--   4. Multi-segment chained Spherecast beams: <= 1,000 st per segment piercing > 1,024 st

local Workspace = game:GetService("Workspace")

export type HitRecord = {
	model: Model?,
	part: BasePart,
	position: Vector3,
	normal: Vector3,
	distance: number,
	t0Overlap: boolean,
}

export type BeamSegment = {
	index: number,
	origin: Vector3,
	endPosition: Vector3,
	length: number,
}

export type BeamResult = {
	segments: { BeamSegment },
	hits: { HitRecord },
	endPosition: Vector3,
	totalDistance: number,
	blockedByWorld: boolean,
}

local ExactHitboxSolvers = {}

-- Canonical Q19 Solver Constants
ExactHitboxSolvers.CONE_DEFAULT_RADIUS = 22.0
ExactHitboxSolvers.CONE_DEFAULT_HALF_ANGLE_DEG = 37.5
ExactHitboxSolvers.CONE_Y_MIN = -3.5
ExactHitboxSolvers.CONE_Y_MAX = 4.5
ExactHitboxSolvers.CONE_POINT_BLANK_RADIUS = 2.2

ExactHitboxSolvers.RING_DEFAULT_HEIGHT = 3.2
ExactHitboxSolvers.RING_Y_BELOW_TOLERANCE = -0.5

ExactHitboxSolvers.BEAM_MAX_SEGMENT_STUDS = 1000.0
ExactHitboxSolvers.BEAM_DEFAULT_MAX_RANGE = 1600.0
ExactHitboxSolvers.DEFAULT_MAX_HITS = 24

-- Module-level reused spatial query parameters (mutated in place, never re-allocated per cast)
local sharedOverlapParams = OverlapParams.new()
sharedOverlapParams.FilterType = Enum.RaycastFilterType.Exclude
sharedOverlapParams.RespectCanCollide = false

local sharedRaycastParams = RaycastParams.new()
sharedRaycastParams.FilterType = Enum.RaycastFilterType.Exclude
sharedRaycastParams.RespectCanCollide = false

local scratchFilter: { Instance } = {}

local function populateFilter(excludeList: { Instance }?): { Instance }
	table.clear(scratchFilter)
	if excludeList then
		for i = 1, #excludeList do
			scratchFilter[i] = excludeList[i]
		end
	end
	return scratchFilter
end

function ExactHitboxSolvers.getSharedOverlapParams(excludeList: { Instance }?): OverlapParams
	sharedOverlapParams.FilterDescendantsInstances = populateFilter(excludeList)
	return sharedOverlapParams
end

function ExactHitboxSolvers.getSharedRaycastParams(excludeList: { Instance }?): RaycastParams
	sharedRaycastParams.FilterDescendantsInstances = populateFilter(excludeList)
	return sharedRaycastParams
end

local function findCharacterModel(inst: Instance?): Model?
	local cur = inst
	while cur and cur ~= Workspace do
		if cur:IsA("Model") and cur:FindFirstChildOfClass("Humanoid") ~= nil then return cur end
		cur = cur.Parent
	end
	return nil
end

-- ============================================================
-- 1. SWEPT MELEE / RUSH BOXES (t=0 GetPartBoundsInBox + Blockcast)
-- ============================================================

function ExactHitboxSolvers.solveSweptBox(startCFrame: CFrame, boxSize: Vector3, displacement: Vector3, excludeList: { Instance }?, maxHits: number?): { HitRecord }
	local cap = math.max(1, maxHits or ExactHitboxSolvers.DEFAULT_MAX_HITS)
	local hits: { HitRecord } = {}
	local seenModels: { [Model]: boolean } = {}
	local seenParts: { [BasePart]: boolean } = {}
	local localFilter = populateFilter(excludeList)

	-- Step 1: t = 0 overlap check (Blockcast misses initially overlapping geometry)
	sharedOverlapParams.FilterDescendantsInstances = localFilter
	local okOverlap, initialParts = pcall(function(): { BasePart } return Workspace:GetPartBoundsInBox(startCFrame, boxSize, sharedOverlapParams) end)
	if okOverlap and type(initialParts) == "table" then
		for i = 1, #initialParts do
			if #hits >= cap then break end
			local part = initialParts[i]
			if part and part:IsA("BasePart") and not seenParts[part] then
				local model = findCharacterModel(part)
				if model then
					if not seenModels[model] then
						seenModels[model] = true
						seenParts[part] = true
						table.insert(localFilter, model)
						table.insert(hits, {
							model = model,
							part = part,
							position = part.Position,
							normal = if displacement.Magnitude > 1e-4 then -displacement.Unit else Vector3.new(0, 1, 0),
							distance = 0,
							t0Overlap = true,
						})
					end
				end
			end
		end
	end

	-- Step 2: Swept Blockcast pierce loop across displacement
	local dispMag = displacement.Magnitude
	if dispMag > 1e-4 and #hits < cap then
		local maxIters = math.min(cap - #hits, 16)
		for _ = 1, maxIters do
			sharedRaycastParams.FilterDescendantsInstances = localFilter
			local okCast, res = pcall(function(): RaycastResult? return Workspace:Blockcast(startCFrame, boxSize, displacement, sharedRaycastParams) end)
			if not okCast or not res then break end
			local hitPart = res.Instance
			if not hitPart or not hitPart:IsA("BasePart") then break end
			local model = findCharacterModel(hitPart)
			if model then
				if not seenModels[model] then
					seenModels[model] = true
					seenParts[hitPart] = true
					table.insert(localFilter, model)
					table.insert(hits, {
						model = model,
						part = hitPart,
						position = res.Position,
						normal = res.Normal,
						distance = res.Distance,
						t0Overlap = false,
					})
					if #hits >= cap then break end
				else
					table.insert(localFilter, model)
				end
			else
				-- Static world wall stops the swept melee/rush box
				break
			end
		end
	end

	return hits
end

-- ============================================================
-- 2. FRONTAL CONES (R=22, halfAngle=37.5 deg, Y in [-3.5,+4.5], 2.2-st point-blank)
-- ============================================================

function ExactHitboxSolvers.isPointInFrontalCone(origin: Vector3, forwardDir: Vector3, targetPos: Vector3, radius: number?, halfAngleDeg: number?, yMin: number?, yMax: number?, pointBlankRadius: number?): boolean
	local r = radius or ExactHitboxSolvers.CONE_DEFAULT_RADIUS
	local halfDeg = halfAngleDeg or ExactHitboxSolvers.CONE_DEFAULT_HALF_ANGLE_DEG
	local minY = if yMin ~= nil then yMin else ExactHitboxSolvers.CONE_Y_MIN
	local maxY = if yMax ~= nil then yMax else ExactHitboxSolvers.CONE_Y_MAX
	local pbR = if pointBlankRadius ~= nil then pointBlankRadius else ExactHitboxSolvers.CONE_POINT_BLANK_RADIUS

	local delta = targetPos - origin
	if delta.Y < minY or delta.Y > maxY then return false end

	local horizSq = delta.X * delta.X + delta.Z * delta.Z
	if horizSq <= pbR * pbR then return true end
	if horizSq > r * r then return false end

	local flatFwd = Vector3.new(forwardDir.X, 0, forwardDir.Z)
	if flatFwd.Magnitude < 1e-4 then return false end
	local fwdUnit = flatFwd.Unit
	local horizDist = math.sqrt(horizSq)
	local dot = (delta.X / horizDist) * fwdUnit.X + (delta.Z / horizDist) * fwdUnit.Z
	local cosHalf = math.cos(math.rad(math.clamp(halfDeg, 1, 180)))
	return dot >= cosHalf
end

function ExactHitboxSolvers.filterCandidatesInFrontalCone<T>(
	candidates: { { item: T, position: Vector3 } },
	origin: Vector3,
	forwardDir: Vector3,
	radius: number?,
	halfAngleDeg: number?,
	yMin: number?,
	yMax: number?,
	pointBlankRadius: number?
): { T }
	local out: { T } = {}
	for i = 1, #candidates do
		local c = candidates[i]
		if ExactHitboxSolvers.isPointInFrontalCone(origin, forwardDir, c.position, radius, halfAngleDeg, yMin, yMax, pointBlankRadius) then table.insert(out, c.item) end
	end
	return out
end

function ExactHitboxSolvers.queryFrontalCone(origin: Vector3, forwardDir: Vector3, radius: number?, halfAngleDeg: number?, yMin: number?, yMax: number?, pointBlankRadius: number?, excludeList: { Instance }?): { HitRecord }
	local r = radius or ExactHitboxSolvers.CONE_DEFAULT_RADIUS
	local hits: { HitRecord } = {}
	local seenModels: { [Model]: boolean } = {}

	sharedOverlapParams.FilterDescendantsInstances = populateFilter(excludeList)
	local ok, parts = pcall(function(): { BasePart } return Workspace:GetPartBoundsInRadius(origin, r + 2.5, sharedOverlapParams) end)
	if not ok or type(parts) ~= "table" then return hits end

	for i = 1, #parts do
		local part = parts[i]
		if part and part:IsA("BasePart") then
			local model = findCharacterModel(part)
			if model and not seenModels[model] then
				local hrp = model:FindFirstChild("HumanoidRootPart")
				local samplePos = if hrp and hrp:IsA("BasePart") then hrp.Position else part.Position
				if ExactHitboxSolvers.isPointInFrontalCone(origin, forwardDir, samplePos, r, halfAngleDeg, yMin, yMax, pointBlankRadius) then
					seenModels[model] = true
					local d = samplePos - origin
					table.insert(hits, {
						model = model,
						part = if hrp and hrp:IsA("BasePart") then hrp else part,
						position = samplePos,
						normal = if d.Magnitude > 1e-4 then -d.Unit else Vector3.new(0, 1, 0),
						distance = d.Magnitude,
						t0Overlap = d.Magnitude <= (pointBlankRadius or ExactHitboxSolvers.CONE_POINT_BLANK_RADIUS),
					})
				end
			end
		end
	end
	return hits
end

-- ============================================================
-- 3. JUMPABLE ANNULAR RINGS (H = 3.2 st)
-- ============================================================

function ExactHitboxSolvers.isPointInAnnularRing(origin: Vector3, targetPos: Vector3, innerRadius: number, outerRadius: number, height: number?): boolean
	local h = height or ExactHitboxSolvers.RING_DEFAULT_HEIGHT
	local minR = math.max(0, innerRadius)
	local maxR = math.max(minR, outerRadius)
	local dy = targetPos.Y - origin.Y
	if dy < ExactHitboxSolvers.RING_Y_BELOW_TOLERANCE or dy > h then return false end
	local dx = targetPos.X - origin.X
	local dz = targetPos.Z - origin.Z
	local horizSq = dx * dx + dz * dz
	return horizSq >= (minR * minR) and horizSq <= (maxR * maxR)
end

function ExactHitboxSolvers.filterCandidatesInAnnularRing<T>(candidates: { { item: T, position: Vector3 } }, origin: Vector3, innerRadius: number, outerRadius: number, height: number?): { T }
	local out: { T } = {}
	for i = 1, #candidates do
		local c = candidates[i]
		if ExactHitboxSolvers.isPointInAnnularRing(origin, c.position, innerRadius, outerRadius, height) then table.insert(out, c.item) end
	end
	return out
end

function ExactHitboxSolvers.queryAnnularRing(origin: Vector3, innerRadius: number, outerRadius: number, height: number?, excludeList: { Instance }?): { HitRecord }
	local maxR = math.max(0, outerRadius)
	local hits: { HitRecord } = {}
	local seenModels: { [Model]: boolean } = {}

	sharedOverlapParams.FilterDescendantsInstances = populateFilter(excludeList)
	local ok, parts = pcall(function(): { BasePart } return Workspace:GetPartBoundsInRadius(origin, maxR + 2.0, sharedOverlapParams) end)
	if not ok or type(parts) ~= "table" then return hits end

	for i = 1, #parts do
		local part = parts[i]
		if part and part:IsA("BasePart") then
			local model = findCharacterModel(part)
			if model and not seenModels[model] then
				local hrp = model:FindFirstChild("HumanoidRootPart")
				local samplePos = if hrp and hrp:IsA("BasePart") then hrp.Position else part.Position
				if ExactHitboxSolvers.isPointInAnnularRing(origin, samplePos, innerRadius, maxR, height) then
					seenModels[model] = true
					local d = samplePos - origin
					table.insert(hits, {
						model = model,
						part = if hrp and hrp:IsA("BasePart") then hrp else part,
						position = samplePos,
						normal = Vector3.new(0, 1, 0),
						distance = d.Magnitude,
						t0Overlap = false,
					})
				end
			end
		end
	end
	return hits
end

-- ============================================================
-- 4. MULTI-SEGMENT CHAINED SPHERECAST BEAMS (<= 1,000 st/seg, piercing > 1,024 st)
-- ============================================================

function ExactHitboxSolvers.computeBeamSegments(origin: Vector3, direction: Vector3, totalRange: number, maxSegmentStuds: number?): { BeamSegment }
	local segCap = math.clamp(maxSegmentStuds or ExactHitboxSolvers.BEAM_MAX_SEGMENT_STUDS, 1.0, ExactHitboxSolvers.BEAM_MAX_SEGMENT_STUDS)
	local remaining = math.max(0, totalRange)
	local dirUnit = if direction.Magnitude > 1e-4 then direction.Unit else Vector3.new(0, 0, -1)
	local segments: { BeamSegment } = {}
	local curOrigin = origin
	local idx = 0

	while remaining > 1e-4 do
		idx += 1
		local segLen = math.min(segCap, remaining)
		local segEnd = curOrigin + dirUnit * segLen
		table.insert(segments, {
			index = idx,
			origin = curOrigin,
			endPosition = segEnd,
			length = segLen,
		})
		curOrigin = segEnd
		remaining -= segLen
	end

	return segments
end

function ExactHitboxSolvers.isPointInBeamSegment(segOrigin: Vector3, segEnd: Vector3, beamRadius: number, targetPos: Vector3): boolean
	local ab = segEnd - segOrigin
	local abLenSq = ab:Dot(ab)
	if abLenSq <= 1e-6 then return (targetPos - segOrigin).Magnitude <= beamRadius end
	local t = math.clamp((targetPos - segOrigin):Dot(ab) / abLenSq, 0, 1)
	local closest = segOrigin + ab * t
	return (targetPos - closest).Magnitude <= beamRadius
end

function ExactHitboxSolvers.castChainedSphereBeam(origin: Vector3, direction: Vector3, totalRange: number, beamRadius: number, excludeList: { Instance }?, pierceTargets: boolean?, maxHits: number?): BeamResult
	local dirUnit = if direction.Magnitude > 1e-4 then direction.Unit else Vector3.new(0, 0, -1)
	local clampedRange = math.max(0, totalRange)
	local rad = math.max(0.25, beamRadius)
	local cap = math.max(1, maxHits or ExactHitboxSolvers.DEFAULT_MAX_HITS)
	local doPierce = if pierceTargets ~= nil then pierceTargets else true

	local plannedSegments = ExactHitboxSolvers.computeBeamSegments(origin, dirUnit, clampedRange, ExactHitboxSolvers.BEAM_MAX_SEGMENT_STUDS)
	local executedSegments: { BeamSegment } = {}
	local hits: { HitRecord } = {}
	local seenModels: { [Model]: boolean } = {}
	local localFilter = populateFilter(excludeList)

	-- t = 0 point-blank overlap at beam origin
	sharedOverlapParams.FilterDescendantsInstances = localFilter
	local okOrigin, originParts = pcall(function(): { BasePart } return Workspace:GetPartBoundsInRadius(origin, rad, sharedOverlapParams) end)
	if okOrigin and type(originParts) == "table" then
		for i = 1, #originParts do
			if #hits >= cap then break end
			local part = originParts[i]
			if part and part:IsA("BasePart") then
				local model = findCharacterModel(part)
				if model and not seenModels[model] then
					seenModels[model] = true
					table.insert(localFilter, model)
					table.insert(hits, {
						model = model,
						part = part,
						position = part.Position,
						normal = -dirUnit,
						distance = 0,
						t0Overlap = true,
					})
				end
			end
		end
	end

	local finalEnd = origin
	local traveled = 0
	local blockedByWorld = false

	for sIdx = 1, #plannedSegments do
		local seg = plannedSegments[sIdx]
		local segStart = seg.origin
		local segRemaining = seg.length
		local segTravel = 0

		while segRemaining > 1e-3 do
			sharedRaycastParams.FilterDescendantsInstances = localFilter
			local okCast, res = pcall(function(): RaycastResult? return Workspace:Spherecast(segStart, rad, dirUnit * segRemaining, sharedRaycastParams) end)
			if not okCast or not res then
				segTravel += segRemaining
				finalEnd = segStart + dirUnit * segRemaining
				segRemaining = 0
				break
			end

			local hitPart = res.Instance
			local dist = math.clamp(res.Distance, 0, segRemaining)
			local model = if hitPart then findCharacterModel(hitPart) else nil
			if model and hitPart and hitPart:IsA("BasePart") then
				if not seenModels[model] and #hits < cap then
					seenModels[model] = true
					table.insert(hits, {
						model = model,
						part = hitPart,
						position = res.Position,
						normal = res.Normal,
						distance = traveled + segTravel + dist,
						t0Overlap = false,
					})
				end
				table.insert(localFilter, model)
				if not doPierce or #hits >= cap then
					segTravel += dist
					finalEnd = res.Position
					segRemaining = 0
					break
				end
				-- Continue remaining segment after excluding pierced character model
				local step = math.max(0.1, dist)
				segStart = segStart + dirUnit * step
				segTravel += step
				segRemaining = math.max(0, segRemaining - step)
			else
				-- Blocked by solid world geometry
				segTravel += dist
				finalEnd = res.Position
				blockedByWorld = true
				break
			end
		end

		table.insert(executedSegments, {
			index = seg.index,
			origin = seg.origin,
			endPosition = finalEnd,
			length = segTravel,
		})
		traveled += segTravel

		if blockedByWorld or (not doPierce and #hits > 0) or #hits >= cap then break end
	end

	return {
		segments = executedSegments,
		hits = hits,
		endPosition = finalEnd,
		totalDistance = traveled,
		blockedByWorld = blockedByWorld,
	}
end

return ExactHitboxSolvers
