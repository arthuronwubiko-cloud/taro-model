--!strict
-- QuickBvhZone: @native static AABB/cylinder/ring BVH for O(log Z) point queries.
-- Zero physics GetPartsInPart/.Touched calls and zero per-frame allocations on query hot paths.
-- Leaf module (zero internal requires).

export type ZoneShape = "AABB" | "Cylinder" | "Ring"

export type ZoneDef = {
	id: string,
	shape: ZoneShape,
	minX: number,
	minY: number,
	minZ: number,
	maxX: number,
	maxY: number,
	maxZ: number,
	cx: number,
	cy: number,
	cz: number,
	innerRadiusSq: number,
	outerRadiusSq: number,
	priority: number,
	band: number,
	tag: string,
	meta: any?,
}

type BvhNode = {
	minX: number,
	minY: number,
	minZ: number,
	maxX: number,
	maxY: number,
	maxZ: number,
	left: number, -- 0 means leaf
	right: number,
	startIdx: number,
	count: number,
}

export type QuickBvhZoneIndex = {
	zones: { ZoneDef },
	order: { number },
	nodes: { BvhNode },
	root: number,
	stack: { number },
	built: boolean,
	defaultZone: ZoneDef?,
	addAABB: (
		self: QuickBvhZoneIndex,
		id: string,
		minPos: Vector3,
		maxPos: Vector3,
		priority: number?,
		band: number?,
		tag: string?,
		meta: any?
	) -> ZoneDef,
	addCylinder: (
		self: QuickBvhZoneIndex,
		id: string,
		center: Vector3,
		radius: number,
		halfHeight: number,
		priority: number?,
		band: number?,
		tag: string?,
		meta: any?
	) -> ZoneDef,
	addRing: (
		self: QuickBvhZoneIndex,
		id: string,
		center: Vector3,
		innerRadius: number,
		outerRadius: number,
		halfHeight: number,
		priority: number?,
		band: number?,
		tag: string?,
		meta: any?
	) -> ZoneDef,
	build: (self: QuickBvhZoneIndex) -> (),
	queryPoint: (self: QuickBvhZoneIndex, x: number, y: number, z: number, outList: { ZoneDef }) -> number,
	queryFirst: (self: QuickBvhZoneIndex, x: number, y: number, z: number) -> ZoneDef?,
	queryHighestPriority: (self: QuickBvhZoneIndex, x: number, y: number, z: number) -> ZoneDef?,
	queryLowestBand: (self: QuickBvhZoneIndex, x: number, y: number, z: number) -> ZoneDef?,
	queryContains: (self: QuickBvhZoneIndex, zoneId: string, x: number, y: number, z: number) -> boolean,
	queryCount: (self: QuickBvhZoneIndex) -> number,
}

local QuickBvhZone = {}

QuickBvhZone.DEFAULT_HALF_HEIGHT = 4096

@native
local function pointInAabb(
	x: number,
	y: number,
	z: number,
	minX: number,
	minY: number,
	minZ: number,
	maxX: number,
	maxY: number,
	maxZ: number
): boolean
	return x >= minX and x <= maxX and y >= minY and y <= maxY and z >= minZ and z <= maxZ
end

@native
local function pointInZone(zone: ZoneDef, x: number, y: number, z: number): boolean
	if y < zone.minY or y > zone.maxY then
		return false
	end
	if zone.shape == "AABB" then
		return x >= zone.minX and x <= zone.maxX and z >= zone.minZ and z <= zone.maxZ
	end
	local dx = x - zone.cx
	local dz = z - zone.cz
	local distSq = dx * dx + dz * dz
	if zone.shape == "Cylinder" then
		return distSq <= zone.outerRadiusSq
	end
	-- Ring
	return distSq >= zone.innerRadiusSq and distSq <= zone.outerRadiusSq
end

QuickBvhZone.pointInZone = pointInZone

local function computeBounds(zones: { ZoneDef }, order: { number }, startIdx: number, count: number): (number, number, number, number, number, number)
	local first = zones[order[startIdx]]
	local minX = first.minX
	local minY = first.minY
	local minZ = first.minZ
	local maxX = first.maxX
	local maxY = first.maxY
	local maxZ = first.maxZ
	for i = startIdx + 1, startIdx + count - 1 do
		local z = zones[order[i]]
		if z.minX < minX then minX = z.minX end
		if z.minY < minY then minY = z.minY end
		if z.minZ < minZ then minZ = z.minZ end
		if z.maxX > maxX then maxX = z.maxX end
		if z.maxY > maxY then maxY = z.maxY end
		if z.maxZ > maxZ then maxZ = z.maxZ end
	end
	return minX, minY, minZ, maxX, maxY, maxZ
end

local function partitionByAxis(zones: { ZoneDef }, order: { number }, startIdx: number, count: number, axis: number, splitVal: number): number
	local i = startIdx
	local j = startIdx + count - 1
	while i <= j do
		local z = zones[order[i]]
		local c = if axis == 1 then z.cx elseif axis == 2 then z.cy else z.cz
		if c < splitVal then
			i += 1
		else
			order[i], order[j] = order[j], order[i]
			j -= 1
		end
	end
	local leftCount = i - startIdx
	if leftCount <= 0 or leftCount >= count then
		return math.floor(count / 2)
	end
	return leftCount
end

local LEAF_MAX_ZONES = 4

local function buildRecursive(zones: { ZoneDef }, order: { number }, nodes: { BvhNode }, startIdx: number, count: number): number
	local minX, minY, minZ, maxX, maxY, maxZ = computeBounds(zones, order, startIdx, count)
	local nodeIdx = #nodes + 1
	local node: BvhNode = {
		minX = minX,
		minY = minY,
		minZ = minZ,
		maxX = maxX,
		maxY = maxY,
		maxZ = maxZ,
		left = 0,
		right = 0,
		startIdx = startIdx,
		count = count,
	}
	nodes[nodeIdx] = node

	if count <= LEAF_MAX_ZONES then
		return nodeIdx
	end

	local extX = maxX - minX
	local extY = maxY - minY
	local extZ = maxZ - minZ
	local axis = 1
	local splitVal = (minX + maxX) * 0.5
	if extZ >= extX and extZ >= extY then
		axis = 3
		splitVal = (minZ + maxZ) * 0.5
	elseif extY >= extX and extY >= extZ then
		axis = 2
		splitVal = (minY + maxY) * 0.5
	end

	local leftCount = partitionByAxis(zones, order, startIdx, count, axis, splitVal)
	node.left = buildRecursive(zones, order, nodes, startIdx, leftCount)
	node.right = buildRecursive(zones, order, nodes, startIdx + leftCount, count - leftCount)
	node.count = 0 -- mark internal node
	return nodeIdx
end

local IndexMethods = {}
IndexMethods.__index = IndexMethods

function IndexMethods.addAABB(
	self: QuickBvhZoneIndex,
	id: string,
	minPos: Vector3,
	maxPos: Vector3,
	priority: number?,
	band: number?,
	tag: string?,
	meta: any?
): ZoneDef
	local minX = math.min(minPos.X, maxPos.X)
	local minY = math.min(minPos.Y, maxPos.Y)
	local minZ = math.min(minPos.Z, maxPos.Z)
	local maxX = math.max(minPos.X, maxPos.X)
	local maxY = math.max(minPos.Y, maxPos.Y)
	local maxZ = math.max(minPos.Z, maxPos.Z)
	local zone: ZoneDef = {
		id = id,
		shape = "AABB",
		minX = minX,
		minY = minY,
		minZ = minZ,
		maxX = maxX,
		maxY = maxY,
		maxZ = maxZ,
		cx = (minX + maxX) * 0.5,
		cy = (minY + maxY) * 0.5,
		cz = (minZ + maxZ) * 0.5,
		innerRadiusSq = 0,
		outerRadiusSq = 0,
		priority = priority or 0,
		band = band or 0,
		tag = tag or "",
		meta = meta,
	}
	table.insert(self.zones, zone)
	self.built = false
	return zone
end

function IndexMethods.addCylinder(
	self: QuickBvhZoneIndex,
	id: string,
	center: Vector3,
	radius: number,
	halfHeight: number,
	priority: number?,
	band: number?,
	tag: string?,
	meta: any?
): ZoneDef
	local r = math.max(0, radius)
	local hh = math.max(0, halfHeight)
	local zone: ZoneDef = {
		id = id,
		shape = "Cylinder",
		minX = center.X - r,
		minY = center.Y - hh,
		minZ = center.Z - r,
		maxX = center.X + r,
		maxY = center.Y + hh,
		maxZ = center.Z + r,
		cx = center.X,
		cy = center.Y,
		cz = center.Z,
		innerRadiusSq = 0,
		outerRadiusSq = r * r,
		priority = priority or 0,
		band = band or 0,
		tag = tag or "",
		meta = meta,
	}
	table.insert(self.zones, zone)
	self.built = false
	return zone
end

function IndexMethods.addRing(
	self: QuickBvhZoneIndex,
	id: string,
	center: Vector3,
	innerRadius: number,
	outerRadius: number,
	halfHeight: number,
	priority: number?,
	band: number?,
	tag: string?,
	meta: any?
): ZoneDef
	local rIn = math.max(0, innerRadius)
	local rOut = math.max(rIn, outerRadius)
	local hh = math.max(0, halfHeight)
	local zone: ZoneDef = {
		id = id,
		shape = "Ring",
		minX = center.X - rOut,
		minY = center.Y - hh,
		minZ = center.Z - rOut,
		maxX = center.X + rOut,
		maxY = center.Y + hh,
		maxZ = center.Z + rOut,
		cx = center.X,
		cy = center.Y,
		cz = center.Z,
		innerRadiusSq = rIn * rIn,
		outerRadiusSq = rOut * rOut,
		priority = priority or 0,
		band = band or 0,
		tag = tag or "",
		meta = meta,
	}
	table.insert(self.zones, zone)
	self.built = false
	return zone
end

function IndexMethods.build(self: QuickBvhZoneIndex)
	local n = #self.zones
	table.clear(self.nodes)
	table.clear(self.order)
	if n == 0 then
		self.root = 0
		self.built = true
		return
	end
	for i = 1, n do
		self.order[i] = i
	end
	self.root = buildRecursive(self.zones, self.order, self.nodes, 1, n)
	self.built = true
end

function IndexMethods.queryCount(self: QuickBvhZoneIndex): number
	return #self.zones
end

@native
function IndexMethods.queryPoint(self: QuickBvhZoneIndex, x: number, y: number, z: number, outList: { ZoneDef }): number
	table.clear(outList)
	if not self.built then
		self:build()
	end
	if self.root == 0 then
		return 0
	end
	local stack = self.stack
	local nodes = self.nodes
	local zones = self.zones
	local order = self.order
	local sp = 1
	stack[1] = self.root
	local found = 0

	while sp > 0 do
		local nodeIdx = stack[sp]
		sp -= 1
		local node = nodes[nodeIdx]
		if pointInAabb(x, y, z, node.minX, node.minY, node.minZ, node.maxX, node.maxY, node.maxZ) then
			if node.left == 0 then
				local stopIdx = node.startIdx + node.count - 1
				for i = node.startIdx, stopIdx do
					local zone = zones[order[i]]
					if pointInZone(zone, x, y, z) then
						found += 1
						outList[found] = zone
					end
				end
			else
				sp += 1
				stack[sp] = node.left
				sp += 1
				stack[sp] = node.right
			end
		end
	end

	return found
end

@native
function IndexMethods.queryFirst(self: QuickBvhZoneIndex, x: number, y: number, z: number): ZoneDef?
	if not self.built then
		self:build()
	end
	if self.root == 0 then
		return self.defaultZone
	end
	local stack = self.stack
	local nodes = self.nodes
	local zones = self.zones
	local order = self.order
	local sp = 1
	stack[1] = self.root

	while sp > 0 do
		local nodeIdx = stack[sp]
		sp -= 1
		local node = nodes[nodeIdx]
		if pointInAabb(x, y, z, node.minX, node.minY, node.minZ, node.maxX, node.maxY, node.maxZ) then
			if node.left == 0 then
				local stopIdx = node.startIdx + node.count - 1
				for i = node.startIdx, stopIdx do
					local zone = zones[order[i]]
					if pointInZone(zone, x, y, z) then
						return zone
					end
				end
			else
				sp += 1
				stack[sp] = node.left
				sp += 1
				stack[sp] = node.right
			end
		end
	end

	return self.defaultZone
end

@native
function IndexMethods.queryHighestPriority(self: QuickBvhZoneIndex, x: number, y: number, z: number): ZoneDef?
	if not self.built then
		self:build()
	end
	if self.root == 0 then
		return self.defaultZone
	end
	local stack = self.stack
	local nodes = self.nodes
	local zones = self.zones
	local order = self.order
	local sp = 1
	stack[1] = self.root
	local best: ZoneDef? = nil
	local bestPrio = -math.huge

	while sp > 0 do
		local nodeIdx = stack[sp]
		sp -= 1
		local node = nodes[nodeIdx]
		if pointInAabb(x, y, z, node.minX, node.minY, node.minZ, node.maxX, node.maxY, node.maxZ) then
			if node.left == 0 then
				local stopIdx = node.startIdx + node.count - 1
				for i = node.startIdx, stopIdx do
					local zone = zones[order[i]]
					if zone.priority > bestPrio and pointInZone(zone, x, y, z) then
						best = zone
						bestPrio = zone.priority
					end
				end
			else
				sp += 1
				stack[sp] = node.left
				sp += 1
				stack[sp] = node.right
			end
		end
	end

	return best or self.defaultZone
end

@native
function IndexMethods.queryLowestBand(self: QuickBvhZoneIndex, x: number, y: number, z: number): ZoneDef?
	if not self.built then
		self:build()
	end
	if self.root == 0 then
		return self.defaultZone
	end
	local stack = self.stack
	local nodes = self.nodes
	local zones = self.zones
	local order = self.order
	local sp = 1
	stack[1] = self.root
	local best: ZoneDef? = nil
	local bestBand = math.huge

	while sp > 0 do
		local nodeIdx = stack[sp]
		sp -= 1
		local node = nodes[nodeIdx]
		if pointInAabb(x, y, z, node.minX, node.minY, node.minZ, node.maxX, node.maxY, node.maxZ) then
			if node.left == 0 then
				local stopIdx = node.startIdx + node.count - 1
				for i = node.startIdx, stopIdx do
					local zone = zones[order[i]]
					if zone.band < bestBand and pointInZone(zone, x, y, z) then
						best = zone
						bestBand = zone.band
					end
				end
			else
				sp += 1
				stack[sp] = node.left
				sp += 1
				stack[sp] = node.right
			end
		end
	end

	return best or self.defaultZone
end

@native
function IndexMethods.queryContains(self: QuickBvhZoneIndex, zoneId: string, x: number, y: number, z: number): boolean
	if not self.built then
		self:build()
	end
	if self.root == 0 then
		return false
	end
	local stack = self.stack
	local nodes = self.nodes
	local zones = self.zones
	local order = self.order
	local sp = 1
	stack[1] = self.root

	while sp > 0 do
		local nodeIdx = stack[sp]
		sp -= 1
		local node = nodes[nodeIdx]
		if pointInAabb(x, y, z, node.minX, node.minY, node.minZ, node.maxX, node.maxY, node.maxZ) then
			if node.left == 0 then
				local stopIdx = node.startIdx + node.count - 1
				for i = node.startIdx, stopIdx do
					local zone = zones[order[i]]
					if zone.id == zoneId and pointInZone(zone, x, y, z) then
						return true
					end
				end
			else
				sp += 1
				stack[sp] = node.left
				sp += 1
				stack[sp] = node.right
			end
		end
	end

	return false
end

function QuickBvhZone.new(defaultZone: ZoneDef?): QuickBvhZoneIndex
	local obj = {
		zones = {},
		order = {},
		nodes = {},
		root = 0,
		stack = table.create(64, 0),
		built = false,
		defaultZone = defaultZone,
	}
	setmetatable(obj, IndexMethods)
	return (obj :: any) :: QuickBvhZoneIndex
end

return QuickBvhZone
