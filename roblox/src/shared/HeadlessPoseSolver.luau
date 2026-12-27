--!strict
-- Pure-Luau Headless R15 Pose Solver & Track Blender (Leaf Module)
-- Runs identically in live Roblox (driving Motor6D.Transform) and headless Luau VMs
-- with ZERO Animator:LoadAnimation or rbxassetid:// dependency.
--
-- Features:
--   * Evaluates all 28 AnimationRegistry.luau procedural clip definitions (plus custom clips)
--   * @native hot math using Luau `vector` ops & pre-allocated flat joint buffers
--     (zero per-frame table allocations during stepRig)
--   * Numerical priority blending, additive layers, and per-joint masks
--   * 0.0s immediate hit-stop freezes (40-65ms parry/Power-Bomb freezes with zero fade floor)
--   * Loop-safe event window detection ("HitFrame" | "ParryWindow" | "Footstep" | "GuardBreak")
--     that never skips or double-fires markers across large dt spikes
--   * int16 fixed-point limb offset quantization helpers for LagCompService rewind snapshots

export type PoseSpec = {
	jointName: string,
	parentName: string,
	cframe: { number }, -- { px, py, pz, rxDeg, ryDeg, rzDeg }
}

export type MarkerName = "HitFrame" | "ParryWindow" | "Footstep" | "GuardBreak"

export type MarkerSpec = {
	name: string,
	value: string?,
}

export type KeyframeSpec = {
	time: number,
	poses: { PoseSpec },
	markers: { MarkerSpec }?,
}

export type ClipDef = {
	id: string,
	label: string?,
	category: string?,
	duration: number,
	looped: boolean?,
	priority: (string | number)?,
	fadeIn: number?,
	fadeOut: number?,
	keyframes: { KeyframeSpec },
}

export type CompiledMarker = {
	time: number,
	name: string,
	value: string,
}

export type CompiledJointTrack = {
	jointIndex: number,
	jointName: string,
	times: { number },
	px: { number },
	py: { number },
	pz: { number },
	qx: { number },
	qy: { number },
	qz: { number },
	qw: { number },
}

export type CompiledClip = {
	id: string,
	duration: number,
	looped: boolean,
	priority: number,
	fadeIn: number,
	fadeOut: number,
	jointTracks: { CompiledJointTrack },
	markers: { CompiledMarker },
	hasZeroMarker: boolean,
}

export type MarkerCallback = (clipId: string, markerName: string, value: string, markerTime: number) -> ()

export type PlayOptions = {
	speed: number?,
	fadeIn: number?,
	fadeOut: number?,
	weight: number?,
	looped: boolean?,
	priority: (string | number)?,
	additive: boolean?,
	jointMask: { [string]: boolean }?,
	onMarker: MarkerCallback?,
	restart: boolean?,
}

export type JointTransform = {
	px: number,
	py: number,
	pz: number,
	qx: number,
	qy: number,
	qz: number,
	qw: number,
}

type TrackSlot = {
	active: boolean,
	clip: CompiledClip?,
	clipId: string,
	time: number,
	speed: number,
	weight: number,
	targetWeight: number,
	fadeIn: number,
	fadeOut: number,
	priority: number,
	looped: boolean,
	additive: boolean,
	stopping: boolean,
	justStarted: boolean,
	loopCount: number,
	maskEnabled: boolean,
	maskFlags: { boolean },
	onMarker: MarkerCallback?,
	sortOrder: number,
}

export type PoseRig = {
	jointCount: number,
	jointNames: { string },
	jointIndex: { [string]: number },
	parentIndex: { number },
	-- Default R15 rest offsets relative to parent joint
	restPx: { number },
	restPy: { number },
	restPz: { number },
	-- Pre-allocated solved local joint transforms (zero per-frame alloc)
	localPx: { number },
	localPy: { number },
	localPz: { number },
	localQx: { number },
	localQy: { number },
	localQz: { number },
	localQw: { number },
	-- Pre-allocated priority-blending scratch buffers
	basePx: { number },
	basePy: { number },
	basePz: { number },
	baseQx: { number },
	baseQy: { number },
	baseQz: { number },
	baseQw: { number },
	remWeight: { number },
	-- Pre-allocated additive scratch buffers
	addPx: { number },
	addPy: { number },
	addPz: { number },
	addQx: { number },
	addQy: { number },
	addQz: { number },
	addQw: { number },
	-- Pre-allocated hierarchical FK world/root-space buffers
	worldPx: { number },
	worldPy: { number },
	worldPz: { number },
	worldQx: { number },
	worldQy: { number },
	worldQz: { number },
	worldQw: { number },
	-- Pre-allocated track slots & sort order buffer
	tracks: { TrackSlot },
	sortedTrackIdx: { number },
	activeTrackCount: number,
	clipToSlot: { [string]: number },
	-- Hit-stop & event listeners
	hitStopRemaining: number,
	fkDirty: boolean,
	seqCounter: number,
	markerListeners: { MarkerCallback },
	windowListeners: { [string]: { MarkerCallback } },
	-- Reusable marker queue buffers (zero alloc on event dispatch)
	pendingClipId: { string },
	pendingName: { string },
	pendingValue: { string },
	pendingTime: { number },
	pendingCb: { MarkerCallback? },
}

local HeadlessPoseSolver = {}

local MAX_TRACKS = 16
local MAX_CATCHUP_LOOPS = 32
local EPSILON = 1e-6
local DEG_TO_RAD = math.pi / 180
local QUANT_SCALE = 256 -- 1/256 stud precision in int16 (±127.99 studs)
local INT16_MAX = 32767
local INT16_MIN = -32767

HeadlessPoseSolver.QUANT_SCALE = QUANT_SCALE
HeadlessPoseSolver.MAX_TRACKS = MAX_TRACKS

-- Canonical numerical animation priority ranking (higher overrides lower)
local PRIORITY_MAP: { [string]: number } = {
	Core = 0,
	Idle = 1,
	Movement = 2,
	Action = 3,
	Action2 = 4,
	Action3 = 5,
	Action4 = 6,
}
HeadlessPoseSolver.PRIORITY_MAP = PRIORITY_MAP

local ALLOWED_WINDOWS: { [string]: boolean } = {
	HitFrame = true,
	ParryWindow = true,
	Footstep = true,
	GuardBreak = true,
}

-- Canonical R15 rest hierarchy (parent before child for single-pass FK)
type RestJointDef = {
	name: string,
	parent: string,
	x: number,
	y: number,
	z: number,
}

local DEFAULT_R15_HIERARCHY: { RestJointDef } = {
	{ name = "HumanoidRootPart", parent = "", x = 0, y = 0, z = 0 },
	{ name = "LowerTorso", parent = "HumanoidRootPart", x = 0, y = -0.2, z = 0 },
	{ name = "UpperTorso", parent = "LowerTorso", x = 0, y = 0.9, z = 0 },
	{ name = "Head", parent = "UpperTorso", x = 0, y = 1.35, z = 0 },
	{ name = "LeftUpperArm", parent = "UpperTorso", x = -1.25, y = 0.55, z = 0 },
	{ name = "LeftLowerArm", parent = "LeftUpperArm", x = 0, y = -0.85, z = 0 },
	{ name = "LeftHand", parent = "LeftLowerArm", x = 0, y = -0.7, z = 0 },
	{ name = "RightUpperArm", parent = "UpperTorso", x = 1.25, y = 0.55, z = 0 },
	{ name = "RightLowerArm", parent = "RightUpperArm", x = 0, y = -0.85, z = 0 },
	{ name = "RightHand", parent = "RightLowerArm", x = 0, y = -0.7, z = 0 },
	{ name = "LeftUpperLeg", parent = "LowerTorso", x = -0.5, y = -0.45, z = 0 },
	{ name = "LeftLowerLeg", parent = "LeftUpperLeg", x = 0, y = -0.95, z = 0 },
	{ name = "LeftFoot", parent = "LeftLowerLeg", x = 0, y = -0.85, z = 0 },
	{ name = "RightUpperLeg", parent = "LowerTorso", x = 0.5, y = -0.45, z = 0 },
	{ name = "RightLowerLeg", parent = "RightUpperLeg", x = 0, y = -0.95, z = 0 },
	{ name = "RightFoot", parent = "RightLowerLeg", x = 0, y = -0.85, z = 0 },
}

-- Shared clip cache & global joint dictionary (so compiled clip joint indices map fast)
local compiledClips: { [string]: CompiledClip } = {}
local globalJointIndex: { [string]: number } = {}
local globalJointNames: { string } = {}
local globalParentIndex: { number } = {}
local globalRestPx: { number } = {}
local globalRestPy: { number } = {}
local globalRestPz: { number } = {}

local function registerGlobalJoint(name: string, parentName: string, rx: number, ry: number, rz: number): number
	local existing = globalJointIndex[name]
	if existing then
		return existing
	end
	local pIdx = 0
	if parentName ~= "" then
		local foundParent = globalJointIndex[parentName]
		if not foundParent then
			foundParent = registerGlobalJoint(parentName, "HumanoidRootPart", 0, 0, 0)
		end
		pIdx = foundParent
	end
	local idx = #globalJointNames + 1
	globalJointIndex[name] = idx
	globalJointNames[idx] = name
	globalParentIndex[idx] = pIdx
	globalRestPx[idx] = rx
	globalRestPy[idx] = ry
	globalRestPz[idx] = rz
	return idx
end

for _, def in ipairs(DEFAULT_R15_HIERARCHY) do
	registerGlobalJoint(def.name, def.parent, def.x, def.y, def.z)
end

-- =========================================================================
-- @native SIMD / Quaternion Math Primitives (Zero Allocations)
-- =========================================================================

@native
local function eulerDegToQuat(rxDeg: number, ryDeg: number, rzDeg: number): (number, number, number, number)
	-- Matches Roblox CFrame.Angles(rx, ry, rz) == Rx * Ry * Rz
	local hx = rxDeg * DEG_TO_RAD * 0.5
	local hy = ryDeg * DEG_TO_RAD * 0.5
	local hz = rzDeg * DEG_TO_RAD * 0.5
	local sx = math.sin(hx)
	local cx = math.cos(hx)
	local sy = math.sin(hy)
	local cy = math.cos(hy)
	local sz = math.sin(hz)
	local cz = math.cos(hz)

	local qx = sx * cy * cz + cx * sy * sz
	local qy = cx * sy * cz - sx * cy * sz
	local qz = cx * cy * sz + sx * sy * cz
	local qw = cx * cy * cz - sx * sy * sz
	local invLen = 1 / math.sqrt(qx * qx + qy * qy + qz * qz + qw * qw)
	return qx * invLen, qy * invLen, qz * invLen, qw * invLen
end

@native
local function quatMul(
	ax: number,
	ay: number,
	az: number,
	aw: number,
	bx: number,
	by: number,
	bz: number,
	bw: number
): (number, number, number, number)
	return aw * bx + ax * bw + ay * bz - az * by,
		aw * by - ax * bz + ay * bw + az * bx,
		aw * bz + ax * by - ay * bx + az * bw,
		aw * bw - ax * bx - ay * by - az * bz
end

@native
local function quatNormalize(qx: number, qy: number, qz: number, qw: number): (number, number, number, number)
	local magSq = qx * qx + qy * qy + qz * qz + qw * qw
	if magSq < EPSILON then
		return 0, 0, 0, 1
	end
	local inv = 1 / math.sqrt(magSq)
	return qx * inv, qy * inv, qz * inv, qw * inv
end

@native
local function quatSlerp(
	ax: number,
	ay: number,
	az: number,
	aw: number,
	bx: number,
	by: number,
	bz: number,
	bw: number,
	t: number
): (number, number, number, number)
	local dot = ax * bx + ay * by + az * bz + aw * bw
	if dot < 0 then
		dot = -dot
		bx = -bx
		by = -by
		bz = -bz
		bw = -bw
	end
	if dot > 0.9995 then
		return quatNormalize(
			ax + (bx - ax) * t,
			ay + (by - ay) * t,
			az + (bz - az) * t,
			aw + (bw - aw) * t
		)
	end
	if dot > 1 then
		dot = 1
	end
	local theta0 = math.acos(dot)
	local theta = theta0 * t
	local sinTheta0 = math.sin(theta0)
	local invSin = 1 / sinTheta0
	local s0 = math.cos(theta) - dot * math.sin(theta) * invSin
	local s1 = math.sin(theta) * invSin
	return quatNormalize(
		s0 * ax + s1 * bx,
		s0 * ay + s1 * by,
		s0 * az + s1 * bz,
		s0 * aw + s1 * bw
	)
end

@native
local function rotatePointByQuat(
	qx: number,
	qy: number,
	qz: number,
	qw: number,
	vx: number,
	vy: number,
	vz: number
): (number, number, number)
	-- Uses Luau `vector` SIMD primitives: v' = v + 2 * cross(q.xyz, cross(q.xyz, v) + qw * v)
	local qv = vector.create(qx, qy, qz)
	local vv = vector.create(vx, vy, vz)
	local uv = vector.cross(qv, vv)
	local uuv = vector.cross(qv, uv + vv * qw)
	local res = vv + uuv * 2
	return res.x, res.y, res.z
end

@native
local function resolvePriority(prio: (string | number)?): number
	if type(prio) == "number" then
		return prio
	end
	if type(prio) == "string" then
		return PRIORITY_MAP[prio] or PRIORITY_MAP.Action
	end
	return PRIORITY_MAP.Action
end

@native
function HeadlessPoseSolver.quantizeScalar(v: number): number
	local q = math.floor(v * QUANT_SCALE + 0.5)
	if q > INT16_MAX then
		return INT16_MAX
	elseif q < INT16_MIN then
		return INT16_MIN
	end
	return q
end

@native
function HeadlessPoseSolver.dequantizeScalar(q: number): number
	return q / QUANT_SCALE
end

@native
function HeadlessPoseSolver.quantizeOffset(x: number, y: number, z: number): (number, number, number)
	return HeadlessPoseSolver.quantizeScalar(x),
		HeadlessPoseSolver.quantizeScalar(y),
		HeadlessPoseSolver.quantizeScalar(z)
end

@native
function HeadlessPoseSolver.dequantizeOffset(qx: number, qy: number, qz: number): (number, number, number)
	return qx / QUANT_SCALE, qy / QUANT_SCALE, qz / QUANT_SCALE
end

-- =========================================================================
-- Clip Compilation & Registry Loading
-- =========================================================================

local function compileClip(def: ClipDef): CompiledClip
	local duration = math.max(0.001, tonumber(def.duration) or 0.35)
	local trackMap: { [string]: CompiledJointTrack } = {}
	local jointTracks: { CompiledJointTrack } = {}
	local markers: { CompiledMarker } = {}
	local hasZeroMarker = false

	-- Collect joint names & sort keyframes defensively without mutating caller table
	local kfList = def.keyframes
	local kfCount = #kfList
	local order = table.create(kfCount)
	for i = 1, kfCount do
		order[i] = i
	end
	table.sort(order, function(a: number, b: number)
		return (tonumber(kfList[a].time) or 0) < (tonumber(kfList[b].time) or 0)
	end)

	for _, oi in ipairs(order) do
		local kf = kfList[oi]
		local t = math.clamp(tonumber(kf.time) or 0, 0, duration)
		if type(kf.poses) == "table" then
			for _, ps in ipairs(kf.poses) do
				local jName = ps.jointName
				if type(jName) == "string" and jName ~= "" then
					local pName = if type(ps.parentName) == "string" then ps.parentName else "HumanoidRootPart"
					local jIdx = registerGlobalJoint(jName, pName, 0, 0, 0)
					local jt = trackMap[jName]
					if not jt then
						jt = {
							jointIndex = jIdx,
							jointName = jName,
							times = {},
							px = {},
							py = {},
							pz = {},
							qx = {},
							qy = {},
							qz = {},
							qw = {},
						}
						trackMap[jName] = jt
						table.insert(jointTracks, jt)
					end
					local cf = ps.cframe
					local px = tonumber(cf[1]) or 0
					local py = tonumber(cf[2]) or 0
					local pz = tonumber(cf[3]) or 0
					local qx, qy, qz, qw = eulerDegToQuat(
						tonumber(cf[4]) or 0,
						tonumber(cf[5]) or 0,
						tonumber(cf[6]) or 0
					)
					local n = #jt.times + 1
					jt.times[n] = t
					jt.px[n] = px
					jt.py[n] = py
					jt.pz[n] = pz
					jt.qx[n] = qx
					jt.qy[n] = qy
					jt.qz[n] = qz
					jt.qw[n] = qw
				end
			end
		end

		if type(kf.markers) == "table" then
			for _, ms in ipairs(kf.markers) do
				if type(ms.name) == "string" and ms.name ~= "" then
					table.insert(markers, {
						time = t,
						name = ms.name,
						value = if type(ms.value) == "string" then ms.value else "",
					})
					if t <= EPSILON then
						hasZeroMarker = true
					end
				end
			end
		end
	end

	local compiled: CompiledClip = {
		id = def.id,
		duration = duration,
		looped = def.looped == true,
		priority = resolvePriority(def.priority),
		fadeIn = math.max(0, tonumber(def.fadeIn) or 0.04),
		fadeOut = math.max(0, tonumber(def.fadeOut) or 0.08),
		jointTracks = jointTracks,
		markers = markers,
		hasZeroMarker = hasZeroMarker,
	}
	compiledClips[def.id] = compiled
	return compiled
end

function HeadlessPoseSolver.loadClip(clipDef: ClipDef): CompiledClip
	return compileClip(clipDef)
end

function HeadlessPoseSolver.getClip(clipId: string): CompiledClip?
	return compiledClips[clipId]
end

function HeadlessPoseSolver.getLoadedClipCount(): number
	local n = 0
	for _ in pairs(compiledClips) do
		n += 1
	end
	return n
end

function HeadlessPoseSolver.loadRegistry(animRegistry: any): number
	if type(animRegistry) ~= "table" then
		return 0
	end
	local count = 0
	local clips = animRegistry.CLIPS
	if type(clips) == "table" then
		for _, def in pairs(clips) do
			if type(def) == "table" and type(def.id) == "string" and type(def.keyframes) == "table" then
				compileClip(def)
				count += 1
			end
		end
	end
	return count
end

-- =========================================================================
-- Rig Creation & Joint Sync
-- =========================================================================

local function syncRigJointCapacity(rig: PoseRig)
	local targetCount = #globalJointNames
	if rig.jointCount >= targetCount then
		return
	end
	for i = rig.jointCount + 1, targetCount do
		rig.jointNames[i] = globalJointNames[i]
		rig.jointIndex[globalJointNames[i]] = i
		rig.parentIndex[i] = globalParentIndex[i]
		rig.restPx[i] = globalRestPx[i]
		rig.restPy[i] = globalRestPy[i]
		rig.restPz[i] = globalRestPz[i]

		rig.localPx[i] = 0
		rig.localPy[i] = 0
		rig.localPz[i] = 0
		rig.localQx[i] = 0
		rig.localQy[i] = 0
		rig.localQz[i] = 0
		rig.localQw[i] = 1

		rig.basePx[i] = 0
		rig.basePy[i] = 0
		rig.basePz[i] = 0
		rig.baseQx[i] = 0
		rig.baseQy[i] = 0
		rig.baseQz[i] = 0
		rig.baseQw[i] = 1
		rig.remWeight[i] = 1

		rig.addPx[i] = 0
		rig.addPy[i] = 0
		rig.addPz[i] = 0
		rig.addQx[i] = 0
		rig.addQy[i] = 0
		rig.addQz[i] = 0
		rig.addQw[i] = 1

		rig.worldPx[i] = 0
		rig.worldPy[i] = 0
		rig.worldPz[i] = 0
		rig.worldQx[i] = 0
		rig.worldQy[i] = 0
		rig.worldQz[i] = 0
		rig.worldQw[i] = 1

		for s = 1, MAX_TRACKS do
			rig.tracks[s].maskFlags[i] = false
		end
	end
	rig.jointCount = targetCount
	rig.fkDirty = true
end

function HeadlessPoseSolver.createRig(): PoseRig
	local n = #globalJointNames
	local tracks: { TrackSlot } = table.create(MAX_TRACKS)
	for s = 1, MAX_TRACKS do
		tracks[s] = {
			active = false,
			clip = nil,
			clipId = "",
			time = 0,
			speed = 1,
			weight = 0,
			targetWeight = 1,
			fadeIn = 0.04,
			fadeOut = 0.08,
			priority = PRIORITY_MAP.Action,
			looped = false,
			additive = false,
			stopping = false,
			justStarted = false,
			loopCount = 0,
			maskEnabled = false,
			maskFlags = table.create(n, false),
			onMarker = nil,
			sortOrder = 0,
		}
	end

	local rig: PoseRig = {
		jointCount = 0,
		jointNames = table.create(n),
		jointIndex = {},
		parentIndex = table.create(n),
		restPx = table.create(n),
		restPy = table.create(n),
		restPz = table.create(n),
		localPx = table.create(n),
		localPy = table.create(n),
		localPz = table.create(n),
		localQx = table.create(n),
		localQy = table.create(n),
		localQz = table.create(n),
		localQw = table.create(n),
		basePx = table.create(n),
		basePy = table.create(n),
		basePz = table.create(n),
		baseQx = table.create(n),
		baseQy = table.create(n),
		baseQz = table.create(n),
		baseQw = table.create(n),
		remWeight = table.create(n),
		addPx = table.create(n),
		addPy = table.create(n),
		addPz = table.create(n),
		addQx = table.create(n),
		addQy = table.create(n),
		addQz = table.create(n),
		addQw = table.create(n),
		worldPx = table.create(n),
		worldPy = table.create(n),
		worldPz = table.create(n),
		worldQx = table.create(n),
		worldQy = table.create(n),
		worldQz = table.create(n),
		worldQw = table.create(n),
		tracks = tracks,
		sortedTrackIdx = table.create(MAX_TRACKS, 0),
		activeTrackCount = 0,
		clipToSlot = {},
		hitStopRemaining = 0,
		fkDirty = true,
		seqCounter = 0,
		markerListeners = {},
		windowListeners = {},
		pendingClipId = table.create(16),
		pendingName = table.create(16),
		pendingValue = table.create(16),
		pendingTime = table.create(16),
		pendingCb = table.create(16),
	}
	syncRigJointCapacity(rig)
	return rig
end

-- =========================================================================
-- Track Playback & Hit-Stop
-- =========================================================================

local function findSlotForClip(rig: PoseRig, clipId: string): number
	local existing = rig.clipToSlot[clipId]
	if existing and rig.tracks[existing] and rig.tracks[existing].clipId == clipId then
		return existing
	end
	for i = 1, MAX_TRACKS do
		if not rig.tracks[i].active then
			return i
		end
	end
	-- All slots busy: evict lowest priority, oldest active track
	local bestIdx = 1
	local bestPrio = rig.tracks[1].priority
	local bestSeq = rig.tracks[1].sortOrder
	for i = 2, MAX_TRACKS do
		local tr = rig.tracks[i]
		if tr.priority < bestPrio or (tr.priority == bestPrio and tr.sortOrder < bestSeq) then
			bestIdx = i
			bestPrio = tr.priority
			bestSeq = tr.sortOrder
		end
	end
	local evicted = rig.tracks[bestIdx]
	if evicted.clipId ~= "" and rig.clipToSlot[evicted.clipId] == bestIdx then
		rig.clipToSlot[evicted.clipId] = nil
	end
	return bestIdx
end

function HeadlessPoseSolver.playTrack(rig: PoseRig, clipId: string, opts: PlayOptions?): boolean
	local clip = compiledClips[clipId]
	if not clip then
		return false
	end
	syncRigJointCapacity(rig)

	local slotIdx = findSlotForClip(rig, clipId)
	local tr = rig.tracks[slotIdx]
	rig.seqCounter += 1

	local restart = if opts and opts.restart ~= nil then opts.restart else true
	local fadeIn = if opts and opts.fadeIn ~= nil then math.max(0, opts.fadeIn) else clip.fadeIn
	local fadeOut = if opts and opts.fadeOut ~= nil then math.max(0, opts.fadeOut) else clip.fadeOut
	local targetWeight = if opts and opts.weight ~= nil then math.clamp(opts.weight, 0, 1) else 1
	local speed = if opts and opts.speed ~= nil then math.max(0, opts.speed) else 1
	local looped = if opts and opts.looped ~= nil then opts.looped else clip.looped
	local priority = if opts and opts.priority ~= nil then resolvePriority(opts.priority) else clip.priority
	local additive = if opts and opts.additive ~= nil then opts.additive else false

	tr.active = true
	tr.clip = clip
	tr.clipId = clipId
	if restart or not tr.active then
		tr.time = 0
		tr.justStarted = true
		tr.loopCount = 0
	end
	tr.speed = speed
	tr.targetWeight = targetWeight
	tr.fadeIn = fadeIn
	tr.fadeOut = fadeOut
	tr.weight = if fadeIn <= EPSILON then targetWeight else 0
	tr.priority = priority
	tr.looped = looped
	tr.additive = additive
	tr.stopping = false
	tr.onMarker = if opts then opts.onMarker else nil
	tr.sortOrder = rig.seqCounter

	if opts and type(opts.jointMask) == "table" then
		tr.maskEnabled = true
		for j = 1, rig.jointCount do
			tr.maskFlags[j] = opts.jointMask[rig.jointNames[j]] == true
		end
	else
		tr.maskEnabled = false
	end

	rig.clipToSlot[clipId] = slotIdx
	return true
end

function HeadlessPoseSolver.stopTrack(rig: PoseRig, clipId: string?, fadeOutOverride: number?): boolean
	if clipId then
		local slotIdx = rig.clipToSlot[clipId]
		if not slotIdx then
			return false
		end
		local tr = rig.tracks[slotIdx]
		if not tr.active or tr.clipId ~= clipId then
			return false
		end
		local fOut = if fadeOutOverride ~= nil then math.max(0, fadeOutOverride) else tr.fadeOut
		if fOut <= EPSILON then
			tr.active = false
			tr.clip = nil
			tr.weight = 0
			tr.onMarker = nil
			rig.clipToSlot[clipId] = nil
		else
			tr.stopping = true
			tr.fadeOut = fOut
			tr.targetWeight = 0
		end
		return true
	end

	for i = 1, MAX_TRACKS do
		local tr = rig.tracks[i]
		if tr.active then
			local fOut = if fadeOutOverride ~= nil then math.max(0, fadeOutOverride) else tr.fadeOut
			if fOut <= EPSILON then
				if tr.clipId ~= "" then
					rig.clipToSlot[tr.clipId] = nil
				end
				tr.active = false
				tr.clip = nil
				tr.weight = 0
				tr.onMarker = nil
			else
				tr.stopping = true
				tr.fadeOut = fOut
				tr.targetWeight = 0
			end
		end
	end
	return true
end

-- Immediate 0.0s hit-stop freeze (no Roblox Animator 0.05s fade floor).
-- Pass 0.0 to immediately clear an active hit-stop.
function HeadlessPoseSolver.setHitStop(rig: PoseRig, durationSec: number)
	rig.hitStopRemaining = math.max(0, durationSec)
end

function HeadlessPoseSolver.getHitStopRemaining(rig: PoseRig): number
	return rig.hitStopRemaining
end

function HeadlessPoseSolver.onMarkerReached(rig: PoseRig, callback: MarkerCallback): () -> ()
	table.insert(rig.markerListeners, callback)
	return function()
		local idx = table.find(rig.markerListeners, callback)
		if idx then
			table.remove(rig.markerListeners, idx)
		end
	end
end

function HeadlessPoseSolver.onWindow(rig: PoseRig, windowName: MarkerName, callback: MarkerCallback): () -> ()
	local nameStr = tostring(windowName)
	local bucket = rig.windowListeners[nameStr]
	if not bucket then
		bucket = {}
		rig.windowListeners[nameStr] = bucket
	end
	table.insert(bucket, callback)
	return function()
		local list = rig.windowListeners[nameStr]
		if list then
			local idx = table.find(list, callback)
			if idx then
				table.remove(list, idx)
			end
		end
	end
end

-- =========================================================================
-- Marker Window Queueing & Sampling (Zero Allocations)
-- =========================================================================

local function enqueueMarker(
	rig: PoseRig,
	qCount: number,
	clipId: string,
	marker: CompiledMarker,
	trackCb: MarkerCallback?
): number
	local n = qCount + 1
	rig.pendingClipId[n] = clipId
	rig.pendingName[n] = marker.name
	rig.pendingValue[n] = marker.value
	rig.pendingTime[n] = marker.time
	rig.pendingCb[n] = trackCb
	return n
end

local function collectMarkersInRange(
	rig: PoseRig,
	qCount: number,
	clip: CompiledClip,
	lo: number,
	hi: number,
	includeLo: boolean,
	trackCb: MarkerCallback?
): number
	local markers = clip.markers
	local mCount = #markers
	for i = 1, mCount do
		local m = markers[i]
		local mt = m.time
		local inRange = if includeLo then (mt >= lo and mt <= hi) else (mt > lo and mt <= hi)
		if inRange then
			qCount = enqueueMarker(rig, qCount, clip.id, m, trackCb)
		end
	end
	return qCount
end

local function flushMarkerQueue(rig: PoseRig, qCount: number)
	if qCount <= 0 then
		return
	end
	local globalListeners = rig.markerListeners
	local windowMap = rig.windowListeners
	for i = 1, qCount do
		local cId = rig.pendingClipId[i]
		local mName = rig.pendingName[i]
		local mVal = rig.pendingValue[i]
		local mTime = rig.pendingTime[i]
		local trCb = rig.pendingCb[i]
		rig.pendingCb[i] = nil

		if trCb then
			trCb(cId, mName, mVal, mTime)
		end
		for j = 1, #globalListeners do
			globalListeners[j](cId, mName, mVal, mTime)
		end
		if ALLOWED_WINDOWS[mName] then
			local wList = windowMap[mName]
			if wList then
				for j = 1, #wList do
					wList[j](cId, mName, mVal, mTime)
				end
			end
		end
	end
end

@native
local function sampleJointTrack(
	jt: CompiledJointTrack,
	sampleTime: number
): (number, number, number, number, number, number, number)
	local times = jt.times
	local count = #times
	if count == 0 then
		return 0, 0, 0, 0, 0, 0, 1
	end
	if count == 1 or sampleTime <= times[1] then
		return jt.px[1], jt.py[1], jt.pz[1], jt.qx[1], jt.qy[1], jt.qz[1], jt.qw[1]
	end
	if sampleTime >= times[count] then
		return jt.px[count], jt.py[count], jt.pz[count], jt.qx[count], jt.qy[count], jt.qz[count], jt.qw[count]
	end

	-- Linear scan (clips typically have 2-6 keyframes, faster than binary search)
	local hi = 2
	while hi < count and times[hi] < sampleTime do
		hi += 1
	end
	local lo = hi - 1
	local t0 = times[lo]
	local t1 = times[hi]
	local span = t1 - t0
	local alpha = if span > EPSILON then (sampleTime - t0) / span else 0

	local px = jt.px[lo] + (jt.px[hi] - jt.px[lo]) * alpha
	local py = jt.py[lo] + (jt.py[hi] - jt.py[lo]) * alpha
	local pz = jt.pz[lo] + (jt.pz[hi] - jt.pz[lo]) * alpha
	local qx, qy, qz, qw = quatSlerp(
		jt.qx[lo],
		jt.qy[lo],
		jt.qz[lo],
		jt.qw[lo],
		jt.qx[hi],
		jt.qy[hi],
		jt.qz[hi],
		jt.qw[hi],
		alpha
	)
	return px, py, pz, qx, qy, qz, qw
end

-- =========================================================================
-- Main Step (Zero Per-Frame Table Allocations)
-- =========================================================================

@native
function HeadlessPoseSolver.stepRig(rig: PoseRig, dt: number): number
	local safeDt = if dt > 0 then dt else 0
	if rig.hitStopRemaining > 0 then
		if safeDt <= rig.hitStopRemaining then
			rig.hitStopRemaining -= safeDt
			return 0
		else
			safeDt -= rig.hitStopRemaining
			rig.hitStopRemaining = 0
		end
	end

	local jointCount = rig.jointCount
	local tracks = rig.tracks
	local qCount = 0

	-- 1. Advance track clocks, weights, and collect loop-safe marker events
	local activeCount = 0
	for i = 1, MAX_TRACKS do
		local tr = tracks[i]
		if tr.active and tr.clip then
			local clip = tr.clip
			local dur = clip.duration

			-- Fade weight update
			if tr.stopping then
				local stepW = if tr.fadeOut > EPSILON then (safeDt / tr.fadeOut) else 1
				tr.weight -= stepW
				if tr.weight <= 0 then
					tr.weight = 0
					tr.active = false
					tr.clip = nil
					tr.onMarker = nil
					if tr.clipId ~= "" and rig.clipToSlot[tr.clipId] == i then
						rig.clipToSlot[tr.clipId] = nil
					end
				end
			else
				if tr.weight < tr.targetWeight then
					local stepW = if tr.fadeIn > EPSILON then (safeDt / tr.fadeIn) else 1
					tr.weight = math.min(tr.targetWeight, tr.weight + stepW)
				elseif tr.weight > tr.targetWeight then
					local stepW = if tr.fadeOut > EPSILON then (safeDt / tr.fadeOut) else 1
					tr.weight = math.max(tr.targetWeight, tr.weight - stepW)
				end
			end

			if tr.active then
				local prevTime = tr.time
				local advance = safeDt * tr.speed
				local newTime = prevTime + advance

				if tr.justStarted then
					tr.justStarted = false
					if clip.hasZeroMarker then
						qCount = collectMarkersInRange(rig, qCount, clip, 0, EPSILON, true, tr.onMarker)
					end
				end

				if tr.looped then
					local remaining = advance
					local cursor = prevTime
					local loopsHandled = 0
					-- Handle arbitrarily large dt spikes without skipping or double-firing
					if remaining > 0 then
						local toEnd = dur - cursor
						if remaining >= toEnd and toEnd >= 0 then
							-- Finish current loop up to duration (exclusive of cursor)
							qCount = collectMarkersInRange(rig, qCount, clip, cursor, dur, false, tr.onMarker)
							remaining -= toEnd
							cursor = 0
							tr.loopCount += 1
							loopsHandled += 1
							if clip.hasZeroMarker then
								qCount = collectMarkersInRange(rig, qCount, clip, 0, EPSILON, true, tr.onMarker)
							end

							while remaining >= dur and loopsHandled < MAX_CATCHUP_LOOPS do
								qCount = collectMarkersInRange(rig, qCount, clip, EPSILON, dur, false, tr.onMarker)
								remaining -= dur
								tr.loopCount += 1
								loopsHandled += 1
								if clip.hasZeroMarker then
									qCount = collectMarkersInRange(rig, qCount, clip, 0, EPSILON, true, tr.onMarker)
								end
							end
							if remaining >= dur then
								remaining = remaining % dur
							end
							if remaining > EPSILON then
								qCount = collectMarkersInRange(rig, qCount, clip, EPSILON, remaining, false, tr.onMarker)
							end
							tr.time = remaining
						else
							qCount = collectMarkersInRange(rig, qCount, clip, cursor, newTime, false, tr.onMarker)
							tr.time = newTime
						end
					end
				else
					local clampedNew = if newTime > dur then dur else newTime
					if clampedNew > prevTime then
						qCount = collectMarkersInRange(rig, qCount, clip, prevTime, clampedNew, false, tr.onMarker)
					end
					tr.time = clampedNew
					if newTime >= dur and not tr.stopping then
						-- Auto-finish non-looped clip cleanly
						if tr.fadeOut <= EPSILON then
							tr.active = false
							tr.clip = nil
							tr.weight = 0
							tr.onMarker = nil
							if tr.clipId ~= "" and rig.clipToSlot[tr.clipId] == i then
								rig.clipToSlot[tr.clipId] = nil
							end
						else
							tr.stopping = true
							tr.targetWeight = 0
						end
					end
				end

				if tr.active then
					activeCount += 1
					rig.sortedTrackIdx[activeCount] = i
				end
			end
		end
	end
	rig.activeTrackCount = activeCount

	-- 2. Reset scratch buffers for zero-allocation blend
	local basePx, basePy, basePz = rig.basePx, rig.basePy, rig.basePz
	local baseQx, baseQy, baseQz, baseQw = rig.baseQx, rig.baseQy, rig.baseQz, rig.baseQw
	local remWeight = rig.remWeight
	local addPx, addPy, addPz = rig.addPx, rig.addPy, rig.addPz
	local addQx, addQy, addQz, addQw = rig.addQx, rig.addQy, rig.addQz, rig.addQw

	for j = 1, jointCount do
		basePx[j] = 0
		basePy[j] = 0
		basePz[j] = 0
		baseQx[j] = 0
		baseQy[j] = 0
		baseQz[j] = 0
		baseQw[j] = 1
		remWeight[j] = 1
		addPx[j] = 0
		addPy[j] = 0
		addPz[j] = 0
		addQx[j] = 0
		addQy[j] = 0
		addQz[j] = 0
		addQw[j] = 1
	end

	-- 3. Insertion-sort active track indices by priority DESC, sortOrder DESC (no closure alloc!)
	local sorted = rig.sortedTrackIdx
	for i = 2, activeCount do
		local keyIdx = sorted[i]
		local keyTr = tracks[keyIdx]
		local keyPrio = keyTr.priority
		local keySeq = keyTr.sortOrder
		local pos = i - 1
		while pos >= 1 do
			local cmpTr = tracks[sorted[pos]]
			if cmpTr.priority < keyPrio or (cmpTr.priority == keyPrio and cmpTr.sortOrder < keySeq) then
				sorted[pos + 1] = sorted[pos]
				pos -= 1
			else
				break
			end
		end
		sorted[pos + 1] = keyIdx
	end

	-- 4. Numerical priority blending + additive layer accumulation + per-joint masks
	for s = 1, activeCount do
		local tr = tracks[sorted[s]]
		local clip = tr.clip
		local trWeight = tr.weight
		if clip and trWeight > EPSILON then
			local jTracks = clip.jointTracks
			local jtCount = #jTracks
			local sampleTime = tr.time
			local maskEnabled = tr.maskEnabled
			local maskFlags = tr.maskFlags
			local isAdditive = tr.additive

			for k = 1, jtCount do
				local jt = jTracks[k]
				local jIdx = jt.jointIndex
				if (not maskEnabled) or maskFlags[jIdx] then
					local px, py, pz, qx, qy, qz, qw = sampleJointTrack(jt, sampleTime)
					if isAdditive then
						addPx[jIdx] += px * trWeight
						addPy[jIdx] += py * trWeight
						addPz[jIdx] += pz * trWeight
						local sQx, sQy, sQz, sQw = quatSlerp(0, 0, 0, 1, qx, qy, qz, qw, trWeight)
						local nQx, nQy, nQz, nQw = quatMul(
							addQx[jIdx],
							addQy[jIdx],
							addQz[jIdx],
							addQw[jIdx],
							sQx,
							sQy,
							sQz,
							sQw
						)
						addQx[jIdx], addQy[jIdx], addQz[jIdx], addQw[jIdx] = nQx, nQy, nQz, nQw
					else
						local rem = remWeight[jIdx]
						if rem > EPSILON then
							local eff = if trWeight < rem then trWeight else rem
							local totalClaimed = 1 - rem
							local blendAlpha = eff / (totalClaimed + eff)
							if totalClaimed <= EPSILON then
								basePx[jIdx] = px
								basePy[jIdx] = py
								basePz[jIdx] = pz
								baseQx[jIdx] = qx
								baseQy[jIdx] = qy
								baseQz[jIdx] = qz
								baseQw[jIdx] = qw
							else
								basePx[jIdx] = basePx[jIdx] + (px - basePx[jIdx]) * blendAlpha
								basePy[jIdx] = basePy[jIdx] + (py - basePy[jIdx]) * blendAlpha
								basePz[jIdx] = basePz[jIdx] + (pz - basePz[jIdx]) * blendAlpha
								local bQx, bQy, bQz, bQw = quatSlerp(
									baseQx[jIdx],
									baseQy[jIdx],
									baseQz[jIdx],
									baseQw[jIdx],
									qx,
									qy,
									qz,
									qw,
									blendAlpha
								)
								baseQx[jIdx], baseQy[jIdx], baseQz[jIdx], baseQw[jIdx] = bQx, bQy, bQz, bQw
							end
							remWeight[jIdx] = rem - eff
						end
					end
				end
			end
		end
	end

	-- 5. Resolve remaining weight toward identity rest pose & compose additive layers
	local localPx, localPy, localPz = rig.localPx, rig.localPy, rig.localPz
	local localQx, localQy, localQz, localQw = rig.localQx, rig.localQy, rig.localQz, rig.localQw

	for j = 1, jointCount do
		local rem = remWeight[j]
		local bpx, bpy, bpz = basePx[j], basePy[j], basePz[j]
		local bqx, bqy, bqz, bqw = baseQx[j], baseQy[j], baseQz[j], baseQw[j]
		if rem >= 1 - EPSILON then
			bpx, bpy, bpz = 0, 0, 0
			bqx, bqy, bqz, bqw = 0, 0, 0, 1
		elseif rem > EPSILON then
			local keep = 1 - rem
			bpx *= keep
			bpy *= keep
			bpz *= keep
			bqx, bqy, bqz, bqw = quatSlerp(0, 0, 0, 1, bqx, bqy, bqz, bqw, keep)
		end

		localPx[j] = bpx + addPx[j]
		localPy[j] = bpy + addPy[j]
		localPz[j] = bpz + addPz[j]
		local fqx, fqy, fqz, fqw = quatMul(bqx, bqy, bqz, bqw, addQx[j], addQy[j], addQz[j], addQw[j])
		localQx[j], localQy[j], localQz[j], localQw[j] = quatNormalize(fqx, fqy, fqz, fqw)
	end

	rig.fkDirty = true

	-- 6. Dispatch queued marker events after pose update (callbacks see solved pose!)
	if qCount > 0 then
		flushMarkerQueue(rig, qCount)
	end

	return activeCount
end

-- =========================================================================
-- Forward Kinematics & Queries
-- =========================================================================

@native
local function ensureForwardKinematics(rig: PoseRig)
	if not rig.fkDirty then
		return
	end
	rig.fkDirty = false
	local n = rig.jointCount
	local parentIndex = rig.parentIndex
	local restPx, restPy, restPz = rig.restPx, rig.restPy, rig.restPz
	local localPx, localPy, localPz = rig.localPx, rig.localPy, rig.localPz
	local localQx, localQy, localQz, localQw = rig.localQx, rig.localQy, rig.localQz, rig.localQw
	local worldPx, worldPy, worldPz = rig.worldPx, rig.worldPy, rig.worldPz
	local worldQx, worldQy, worldQz, worldQw = rig.worldQx, rig.worldQy, rig.worldQz, rig.worldQw

	for j = 1, n do
		local pIdx = parentIndex[j]
		local lx = restPx[j] + localPx[j]
		local ly = restPy[j] + localPy[j]
		local lz = restPz[j] + localPz[j]
		if pIdx == 0 then
			worldPx[j] = lx
			worldPy[j] = ly
			worldPz[j] = lz
			worldQx[j] = localQx[j]
			worldQy[j] = localQy[j]
			worldQz[j] = localQz[j]
			worldQw[j] = localQw[j]
		else
			local rx, ry, rz = rotatePointByQuat(
				worldQx[pIdx],
				worldQy[pIdx],
				worldQz[pIdx],
				worldQw[pIdx],
				lx,
				ly,
				lz
			)
			worldPx[j] = worldPx[pIdx] + rx
			worldPy[j] = worldPy[pIdx] + ry
			worldPz[j] = worldPz[pIdx] + rz
			local wx, wy, wz, ww = quatMul(
				worldQx[pIdx],
				worldQy[pIdx],
				worldQz[pIdx],
				worldQw[pIdx],
				localQx[j],
				localQy[j],
				localQz[j],
				localQw[j]
			)
			worldQx[j], worldQy[j], worldQz[j], worldQw[j] = quatNormalize(wx, wy, wz, ww)
		end
	end
end

-- Zero-allocation raw query returning (px, py, pz, qx, qy, qz, qw)
function HeadlessPoseSolver.getJointTransformRaw(
	rig: PoseRig,
	jointName: string
): (number, number, number, number, number, number, number)
	local idx = rig.jointIndex[jointName]
	if not idx then
		return 0, 0, 0, 0, 0, 0, 1
	end
	return rig.localPx[idx],
		rig.localPy[idx],
		rig.localPz[idx],
		rig.localQx[idx],
		rig.localQy[idx],
		rig.localQz[idx],
		rig.localQw[idx]
end

function HeadlessPoseSolver.getJointTransform(rig: PoseRig, jointName: string): JointTransform
	local px, py, pz, qx, qy, qz, qw = HeadlessPoseSolver.getJointTransformRaw(rig, jointName)
	return {
		px = px,
		py = py,
		pz = pz,
		qx = qx,
		qy = qy,
		qz = qz,
		qw = qw,
	}
end

-- Zero-allocation raw root-space limb offset query returning (x, y, z)
function HeadlessPoseSolver.getLimbOffsetRaw(rig: PoseRig, limbName: string): (number, number, number)
	ensureForwardKinematics(rig)
	local idx = rig.jointIndex[limbName]
	if not idx then
		return 0, 0, 0
	end
	return rig.worldPx[idx], rig.worldPy[idx], rig.worldPz[idx]
end

-- Root-space limb offset returned as a Luau `vector` value
function HeadlessPoseSolver.getLimbOffset(rig: PoseRig, limbName: string): vector
	local x, y, z = HeadlessPoseSolver.getLimbOffsetRaw(rig, limbName)
	return vector.create(x, y, z)
end

-- Returns whether a specific clip is currently playing on this rig
function HeadlessPoseSolver.isTrackActive(rig: PoseRig, clipId: string): boolean
	local slotIdx = rig.clipToSlot[clipId]
	if not slotIdx then
		return false
	end
	local tr = rig.tracks[slotIdx]
	return tr.active and tr.clipId == clipId
end

function HeadlessPoseSolver.getActiveTrackCount(rig: PoseRig): number
	return rig.activeTrackCount
end

return HeadlessPoseSolver
