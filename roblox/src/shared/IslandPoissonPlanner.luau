--!strict
--!native
-- Deterministic Bridson 2D Fast Poisson-Disc Island Dressing Planner
-- 4x4-stud buffer bitmask, 35% negative-space exclusions (boss/mob arenas, sparring rings,
-- 14-st NPC/Map-Board halos, >=45-st piers) vs 65% 70-20-10 dressed perimeter:
--   * Tier-1 macro anchors (r = 36 st, ~220/island at 5x radii)
--   * Tier-2 meso props (3.2/anchor -> 35% server / 65% client)
--   * Tier-3 client micro-props (7.5/anchor)
--   * Catmull-Rom spline curbs/railings/ropes + 24 Humanoid-less harbor citizen patrol routes
-- Leaf module (zero internal requires). Preserves ISLAND_SIZE_MULTIPLIER = 5.

export type ExclusionZone = { x: number, z: number, radius: number, kind: string? }
export type PropPlacement = {
	x: number,
	z: number,
	yaw: number,
	scale: number,
	tier: number,
	kind: string,
	serverOwned: boolean,
	anchorIndex: number,
	castShadow: boolean,
}
export type SplineSegment = { ax: number, az: number, bx: number, bz: number, kind: string }
export type CitizenRoute = { routeId: number, speed: number, phase: number, points: { Vector3 } }
export type LayoutStats = {
	islandId: string,
	radius: number,
	gridDim: number,
	cellSize: number,
	tier1Count: number,
	tier2ServerCount: number,
	tier2ClientCount: number,
	tier3ClientCount: number,
	splineSegmentCount: number,
	citizenRouteCount: number,
	totalElements: number,
	exclusionCoveragePct: number,
	dressedCoveragePct: number,
}
export type IslandLayout = {
	islandId: string,
	radius: number,
	cellSize: number,
	gridDim: number,
	halfSpan: number,
	maskBuffer: buffer,
	exclusions: { ExclusionZone },
	tier1Anchors: { PropPlacement },
	tier2Server: { PropPlacement },
	tier2Client: { PropPlacement },
	tier3Client: { PropPlacement },
	splineSegments: { SplineSegment },
	citizenRoutes: { CitizenRoute },
	stats: LayoutStats,
}

local IslandPoissonPlanner = {}
IslandPoissonPlanner.MASK_CELL_SIZE = 4.0
IslandPoissonPlanner.TIER1_RADIUS = 36.0
IslandPoissonPlanner.TIER1_TARGET_CAP = 220
IslandPoissonPlanner.TIER2_PER_ANCHOR = 3.2
IslandPoissonPlanner.TIER2_SERVER_RATIO = 0.35
IslandPoissonPlanner.TIER3_PER_ANCHOR = 7.5
IslandPoissonPlanner.NPC_HALO_RADIUS = 14.0
IslandPoissonPlanner.MIN_PIER_CLEARANCE = 45.0
IslandPoissonPlanner.DEFAULT_CITIZEN_ROUTES = 24
IslandPoissonPlanner.BRIDSON_K = 24
IslandPoissonPlanner.ISLAND_SIZE_MULTIPLIER = 5

local function hashSeed(str: string): number
	local h = 2166136261
	for i = 1, #str do
		h = bit32.band(bit32.bxor(h, string.byte(str, i)) * 16777619, 0xFFFFFFFF)
	end
	return if h == 0 then 0x9E3779B9 else h
end

local function makeRng(seed: number): () -> number
	local state = bit32.band(seed, 0xFFFFFFFF)
	if state == 0 then state = 0x6D2B79F5 end
	return function(): number
		state = bit32.bxor(state, bit32.lshift(state, 13))
		state = bit32.bxor(state, bit32.rshift(state, 17))
		state = bit32.band(bit32.bxor(state, bit32.lshift(state, 5)), 0xFFFFFFFF)
		return state / 4294967296.0
	end
end

local function setMaskBit(buf: buffer, gridDim: number, gx: number, gz: number)
	if gx < 0 or gz < 0 or gx >= gridDim or gz >= gridDim then return end
	local bitIdx = gz * gridDim + gx
	local byteIdx = bit32.rshift(bitIdx, 3)
	buffer.writeu8(buf, byteIdx, bit32.bor(buffer.readu8(buf, byteIdx), bit32.lshift(1, bit32.band(bitIdx, 7))))
end

local function getMaskBit(buf: buffer, gridDim: number, gx: number, gz: number): boolean
	if gx < 0 or gz < 0 or gx >= gridDim or gz >= gridDim then return false end
	local bitIdx = gz * gridDim + gx
	return bit32.band(buffer.readu8(buf, bit32.rshift(bitIdx, 3)), bit32.lshift(1, bit32.band(bitIdx, 7))) ~= 0
end

local function isExcluded(x: number, z: number, exclusions: { ExclusionZone }, pad: number): boolean
	for i = 1, #exclusions do
		local ex = exclusions[i]
		local dx, dz, r = x - ex.x, z - ex.z, ex.radius + pad
		if (dx * dx + dz * dz) <= (r * r) then return true end
	end
	return false
end

local function buildDefaultExclusions(radius: number): { ExclusionZone }
	local ringR = math.max(36.0, radius * 0.25)
	return {
		{ x = 0, z = radius * 0.38, radius = math.max(45.0, radius * 0.25), kind = "plaza" },
		{
			x = 0,
			z = radius * 0.84,
			radius = math.max(IslandPoissonPlanner.MIN_PIER_CLEARANCE, radius * 0.20),
			kind = "pier",
		},
		{ x = 0, z = -radius * 0.38, radius = math.max(58.0, radius * 0.28), kind = "boss_arena" },
		{ x = -radius * 0.38, z = 0, radius = ringR, kind = "mob_arena" },
		{ x = radius * 0.38, z = 0, radius = ringR, kind = "mob_arena" },
		{ x = -28, z = radius * 0.56, radius = IslandPoissonPlanner.NPC_HALO_RADIUS, kind = "npc_halo" },
		{ x = 28, z = radius * 0.56, radius = IslandPoissonPlanner.NPC_HALO_RADIUS, kind = "map_board_halo" },
	}
end

local function evalCatmullRomXZ(p0x: number, p0z: number, p1x: number, p1z: number, p2x: number, p2z: number, p3x: number, p3z: number, u: number): (number, number)
	local u2, u3 = u * u, u * u * u
	local x = 0.5 * ((2 * p1x) + (-p0x + p2x) * u + (2 * p0x - 5 * p1x + 4 * p2x - p3x) * u2 + (-p0x + 3 * p1x - 3 * p2x + p3x) * u3)
	local z = 0.5 * ((2 * p1z) + (-p0z + p2z) * u + (2 * p0z - 5 * p1z + 4 * p2z - p3z) * u2 + (-p0z + 3 * p1z - 3 * p2z + p3z) * u3)
	return x, z
end

function IslandPoissonPlanner.sampleCatmullRom(pts: { Vector3 }, u: number): Vector3
	local n = #pts
	if n == 0 then
		return Vector3.new(0, 0, 0)
	elseif n == 1 then
		return pts[1]
	end
	local wrapped = (u % 1.0) * n
	local seg = math.floor(wrapped)
	local frac = wrapped - seg
	local p0, p1 = pts[((seg - 1) % n) + 1], pts[(seg % n) + 1]
	local p2, p3 = pts[((seg + 1) % n) + 1], pts[((seg + 2) % n) + 1]
	local x, z = evalCatmullRomXZ(p0.X, p0.Z, p1.X, p1.Z, p2.X, p2.Z, p3.X, p3.Z, frac)
	return Vector3.new(x, p1.Y + (p2.Y - p1.Y) * frac, z)
end

function IslandPoissonPlanner.getCitizenRoutePoint(route: CitizenRoute, t: number): (Vector3, Vector3)
	if #route.points < 2 then return Vector3.new(0, 0, 0), Vector3.new(0, 0, -1) end
	local u = (route.phase + t * route.speed) % 1.0
	local pos = IslandPoissonPlanner.sampleCatmullRom(route.points, u)
	local ahead = IslandPoissonPlanner.sampleCatmullRom(route.points, (u + 0.025) % 1.0)
	local dx, dz = ahead.X - pos.X, ahead.Z - pos.Z
	local mag = math.sqrt(dx * dx + dz * dz)
	return pos, if mag > 1e-4 then Vector3.new(dx / mag, 0, dz / mag) else Vector3.new(0, 0, -1)
end

local function buildSplineSegments(radius: number, rand: () -> number): { SplineSegment }
	local segs: { SplineSegment } = {}
	local loops = {
		{ rx = radius * 0.24, rz = radius * 0.16, cz = radius * 0.44, ctrl = 8, subdiv = 4, kind = "curb" },
		{ rx = radius * 0.62, rz = radius * 0.56, cz = 0, ctrl = 10, subdiv = 3, kind = "railing" },
	}
	for _, loop in ipairs(loops) do
		local cpx: { number }, cpz: { number } = {}, {}
		for i = 1, loop.ctrl do
			local ang = ((i - 1) / loop.ctrl) * math.pi * 2
			local j = 0.94 + rand() * 0.12
			cpx[i], cpz[i] = math.cos(ang) * loop.rx * j, loop.cz + math.sin(ang) * loop.rz * j
		end
		local total, px, pz = loop.ctrl * loop.subdiv, cpx[1], cpz[1]
		for s = 1, total do
			local f = (s / total) * loop.ctrl
			local idx = math.floor(f)
			local nx, nz = evalCatmullRomXZ(
				cpx[((idx - 1) % loop.ctrl) + 1],
				cpz[((idx - 1) % loop.ctrl) + 1],
				cpx[(idx % loop.ctrl) + 1],
				cpz[(idx % loop.ctrl) + 1],
				cpx[((idx + 1) % loop.ctrl) + 1],
				cpz[((idx + 1) % loop.ctrl) + 1],
				cpx[((idx + 2) % loop.ctrl) + 1],
				cpz[((idx + 2) % loop.ctrl) + 1],
				f - idx
			)
			table.insert(segs, { ax = px, az = pz, bx = nx, bz = nz, kind = if s % 4 == 0 then "rope" else loop.kind })
			px, pz = nx, nz
		end
	end
	return segs
end

local function buildCitizenRoutes(radius: number, rand: () -> number): { CitizenRoute }
	local routes: { CitizenRoute } = {}
	local count, plazaZ, maxR = IslandPoissonPlanner.DEFAULT_CITIZEN_ROUTES, radius * 0.44, radius * 0.84
	for rIdx = 1, count do
		local loopR = math.max(18.0, radius * (0.18 + ((rIdx - 1) % 6) * 0.09) * 0.55)
		local ba = ((rIdx - 1) / count) * math.pi * 2
		local cx, cz = math.cos(ba) * radius * 0.22, plazaZ * 0.55 + math.sin(ba) * radius * 0.22
		local pts: { Vector3 } = {}
		for p = 1, 5 do
			local ang = ((p - 1) / 5) * math.pi * 2 + rand() * 0.35
			local rad = loopR * (0.75 + rand() * 0.45)
			local px, pz = cx + math.cos(ang) * rad, cz + math.sin(ang) * rad
			local dist = math.sqrt(px * px + pz * pz)
			if dist > maxR and dist > 0.01 then
				px *= maxR / dist
				pz *= maxR / dist
			end
			table.insert(pts, Vector3.new(px, 0, pz))
		end
		table.insert(routes, { routeId = rIdx, speed = 0.025 + rand() * 0.022, phase = rand(), points = pts })
	end
	return routes
end

local function pick702010(roll: number): string return if roll < 0.70 then "cluster" elseif roll < 0.90 then "detail" else "hero" end

local layoutCache: { [string]: IslandLayout } = {}

function IslandPoissonPlanner.clearCache() table.clear(layoutCache) end

function IslandPoissonPlanner.generateLayout(islandId: string, radius: number, exclusions: { ExclusionZone }?): IslandLayout
	local safeRadius = math.max(60.0, radius)
	local useCache = (exclusions == nil or #exclusions == 0)
	local cacheKey = if useCache then string.format("%s:%.2f", islandId, safeRadius) else ""
	if useCache then
		local cached = layoutCache[cacheKey]
		if cached then return cached end
	end
	local rand = makeRng(hashSeed(islandId))
	local cellSize = IslandPoissonPlanner.MASK_CELL_SIZE
	local halfSpan = safeRadius
	local gridDim = math.max(16, math.ceil((safeRadius * 2.0) / cellSize))
	local maskBuf = buffer.create(math.ceil((gridDim * gridDim) / 8))
	local activeExcl = if exclusions and #exclusions > 0 then exclusions else buildDefaultExclusions(safeRadius)

	local playableCells, excludedCells, maxRSq = 0, 0, (safeRadius * 0.92) ^ 2
	for gz = 0, gridDim - 1 do
		local wz = -halfSpan + (gz + 0.5) * cellSize
		for gx = 0, gridDim - 1 do
			local wx = -halfSpan + (gx + 0.5) * cellSize
			if (wx * wx + wz * wz) <= maxRSq then
				playableCells += 1
				if isExcluded(wx, wz, activeExcl, 0) then
					excludedCells += 1
				else
					setMaskBit(maskBuf, gridDim, gx, gz)
				end
			end
		end
	end

	local rMin = IslandPoissonPlanner.TIER1_RADIUS
	local rMinSq, accelSize = rMin * rMin, rMin / math.sqrt(2.0)
	local accelDim = math.max(4, math.ceil((safeRadius * 2.0) / accelSize))
	local accelGrid: { number } = table.create(accelDim * accelDim, 0)
	local tier1: { PropPlacement }, active: { number } = {}, {}

	local function insertAnchor(ax: number, az: number)
		local idx = #tier1 + 1
		tier1[idx] = {
			x = ax,
			z = az,
			yaw = rand() * math.pi * 2,
			scale = 0.88 + rand() * 0.30,
			tier = 1,
			kind = pick702010(rand()),
			serverOwned = true,
			anchorIndex = idx,
			castShadow = true,
		}
		local agx = math.clamp(math.floor((ax + halfSpan) / accelSize) + 1, 1, accelDim)
		local agz = math.clamp(math.floor((az + halfSpan) / accelSize) + 1, 1, accelDim)
		accelGrid[(agz - 1) * accelDim + agx] = idx
		table.insert(active, idx)
	end

	local function isValidAnchor(px: number, pz: number): boolean
		if (px * px + pz * pz) > (safeRadius * 0.86) ^ 2 or isExcluded(px, pz, activeExcl, 4.0) then return false end
		if not getMaskBit(maskBuf, gridDim, math.floor((px + halfSpan) / cellSize), math.floor((pz + halfSpan) / cellSize)) then return false end
		local agx = math.clamp(math.floor((px + halfSpan) / accelSize) + 1, 1, accelDim)
		local agz = math.clamp(math.floor((pz + halfSpan) / accelSize) + 1, 1, accelDim)
		for oz = math.max(1, agz - 2), math.min(accelDim, agz + 2) do
			local row = (oz - 1) * accelDim
			for ox = math.max(1, agx - 2), math.min(accelDim, agx + 2) do
				local oi = accelGrid[row + ox]
				if oi ~= 0 then
					local dx, dz = px - tier1[oi].x, pz - tier1[oi].z
					if (dx * dx + dz * dz) < rMinSq then return false end
				end
			end
		end
		return true
	end

	for _ = 1, 32 do
		local ang, dist = rand() * math.pi * 2, safeRadius * (0.35 + rand() * 0.45)
		local sx, sz = math.cos(ang) * dist, math.sin(ang) * dist
		if isValidAnchor(sx, sz) then
			insertAnchor(sx, sz)
			break
		end
	end

	while #active > 0 and #tier1 < IslandPoissonPlanner.TIER1_TARGET_CAP do
		local pickIdx = math.floor(rand() * #active) + 1
		local origin, placed = tier1[active[pickIdx]], false
		for _ = 1, IslandPoissonPlanner.BRIDSON_K do
			local ang, dist = rand() * math.pi * 2, rMin * (1.0 + rand())
			local nx, nz = origin.x + math.cos(ang) * dist, origin.z + math.sin(ang) * dist
			if isValidAnchor(nx, nz) then
				insertAnchor(nx, nz)
				placed = true
				break
			end
		end
		if not placed then
			active[pickIdx] = active[#active]
			active[#active] = nil
		end
	end

	local tier2Server: { PropPlacement }, tier2Client: { PropPlacement }, tier3Client: { PropPlacement } = {}, {}, {}
	local t2Acc, t3Acc = 0.0, 0.0
	for aIdx = 1, #tier1 do
		local a = tier1[aIdx]
		t2Acc += IslandPoissonPlanner.TIER2_PER_ANCHOR
		local t2N = math.floor(t2Acc)
		t2Acc -= t2N
		for _ = 1, t2N do
			local ang, dist = rand() * math.pi * 2, 5.0 + rand() * 14.0
			local mx, mz = a.x + math.cos(ang) * dist, a.z + math.sin(ang) * dist
			if not isExcluded(mx, mz, activeExcl, 1.5) then
				local isSrv, sc = rand() < IslandPoissonPlanner.TIER2_SERVER_RATIO, 0.72 + rand() * 0.56
				local p: PropPlacement = {
					x = mx,
					z = mz,
					yaw = rand() * math.pi * 2,
					scale = sc,
					tier = 2,
					kind = pick702010(rand()),
					serverOwned = isSrv,
					anchorIndex = aIdx,
					castShadow = sc >= 1.0,
				}
				table.insert(if isSrv then tier2Server else tier2Client, p)
			end
		end
		t3Acc += IslandPoissonPlanner.TIER3_PER_ANCHOR
		local t3N = math.floor(t3Acc)
		t3Acc -= t3N
		for _ = 1, t3N do
			local ang, dist = rand() * math.pi * 2, 3.0 + rand() * 20.0
			local ux, uz = a.x + math.cos(ang) * dist, a.z + math.sin(ang) * dist
			if not isExcluded(ux, uz, activeExcl, 0.5) then
				table.insert(tier3Client, {
					x = ux,
					z = uz,
					yaw = rand() * math.pi * 2,
					scale = 0.45 + rand() * 0.48,
					tier = 3,
					kind = pick702010(rand()),
					serverOwned = false,
					anchorIndex = aIdx,
					castShadow = false,
				})
			end
		end
	end

	local splines, routes = buildSplineSegments(safeRadius, rand), buildCitizenRoutes(safeRadius, rand)
	local exclPct = if playableCells > 0 then (excludedCells / playableCells) * 100.0 else 0.0
	local stats: LayoutStats = {
		islandId = islandId,
		radius = safeRadius,
		gridDim = gridDim,
		cellSize = cellSize,
		tier1Count = #tier1,
		tier2ServerCount = #tier2Server,
		tier2ClientCount = #tier2Client,
		tier3ClientCount = #tier3Client,
		splineSegmentCount = #splines,
		citizenRouteCount = #routes,
		totalElements = #tier1 + #tier2Server + #tier2Client + #tier3Client + #splines + #routes,
		exclusionCoveragePct = exclPct,
		dressedCoveragePct = math.max(0.0, 100.0 - exclPct),
	}
	local layout: IslandLayout = {
		islandId = islandId,
		radius = safeRadius,
		cellSize = cellSize,
		gridDim = gridDim,
		halfSpan = halfSpan,
		maskBuffer = maskBuf,
		exclusions = activeExcl,
		tier1Anchors = tier1,
		tier2Server = tier2Server,
		tier2Client = tier2Client,
		tier3Client = tier3Client,
		splineSegments = splines,
		citizenRoutes = routes,
		stats = stats,
	}
	if useCache then layoutCache[cacheKey] = layout end
	return layout
end

function IslandPoissonPlanner.sampleMask(layout: IslandLayout, x: number, z: number): boolean
	return getMaskBit(layout.maskBuffer, layout.gridDim, math.floor((x + layout.halfSpan) / layout.cellSize), math.floor((z + layout.halfSpan) / layout.cellSize))
end

function IslandPoissonPlanner.getStats(layout: IslandLayout): LayoutStats return layout.stats end

return IslandPoissonPlanner
