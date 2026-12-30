--!strict
-- Pure-Luau Headless R15 Pose Solver & Track Blender (Split Orchestrator < 600 LOC)
-- Delegates math & CubicV2 compilation to PoseClips_Combat.luau and track stepping,
-- marker dispatch, priority blending, & FK to PoseClips_BeastAndNav.luau.
-- Supports frozen virtualTime hit-stop for Feb 2027 AJU UseFixedSimulation compatibility.

local PoseClips_Combat = require(script.Parent:WaitForChild("PoseClips_Combat"))
local PoseClips_BeastAndNav = require(script.Parent:WaitForChild("PoseClips_BeastAndNav"))

export type PoseSpec = PoseClips_Combat.PoseSpec
export type MarkerName = "HitFrame" | "ParryWindow" | "Footstep" | "GuardBreak"
export type MarkerSpec = PoseClips_Combat.MarkerSpec
export type KeyframeSpec = PoseClips_Combat.KeyframeSpec
export type ClipDef = PoseClips_Combat.ClipDef
export type CompiledMarker = PoseClips_Combat.CompiledMarker
export type CompiledJointTrack = PoseClips_Combat.CompiledJointTrack
export type CompiledClip = PoseClips_Combat.CompiledClip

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
	restPx: { number },
	restPy: { number },
	restPz: { number },
	localPx: { number },
	localPy: { number },
	localPz: { number },
	localQx: { number },
	localQy: { number },
	localQz: { number },
	localQw: { number },
	basePx: { number },
	basePy: { number },
	basePz: { number },
	baseQx: { number },
	baseQy: { number },
	baseQz: { number },
	baseQw: { number },
	remWeight: { number },
	addPx: { number },
	addPy: { number },
	addPz: { number },
	addQx: { number },
	addQy: { number },
	addQz: { number },
	addQw: { number },
	worldPx: { number },
	worldPy: { number },
	worldPz: { number },
	worldQx: { number },
	worldQy: { number },
	worldQz: { number },
	worldQw: { number },
	tracks: { TrackSlot },
	sortedTrackIdx: { number },
	activeTrackCount: number,
	clipToSlot: { [string]: number },
	hitStopRemaining: number,
	virtualTime: number,
	fkDirty: boolean,
	seqCounter: number,
	markerListeners: { MarkerCallback },
	windowListeners: { [string]: { MarkerCallback } },
	pendingClipId: { string },
	pendingName: { string },
	pendingValue: { string },
	pendingTime: { number },
	pendingCb: { MarkerCallback? },
}

local HeadlessPoseSolver = {}

local MAX_TRACKS = 16
local EPSILON = PoseClips_Combat.EPSILON
local QUANT_SCALE = 256
local INT16_MAX = 32767
local INT16_MIN = -32767

HeadlessPoseSolver.QUANT_SCALE = QUANT_SCALE
HeadlessPoseSolver.MAX_TRACKS = MAX_TRACKS
HeadlessPoseSolver.PRIORITY_MAP = PoseClips_Combat.PRIORITY_MAP

type RestJointDef = { name: string, parent: string, x: number, y: number, z: number }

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

local compiledClips: { [string]: CompiledClip } = {}
local globalJointIndex: { [string]: number } = {}
local globalJointNames: { string } = {}
local globalParentIndex: { number } = {}
local globalRestPx: { number } = {}
local globalRestPy: { number } = {}
local globalRestPz: { number } = {}

local function registerGlobalJoint(name: string, parentName: string, rx: number, ry: number, rz: number): number
	local existing = globalJointIndex[name]
	if existing then return existing end
	local pIdx = 0
	if parentName ~= "" then
		local foundParent = globalJointIndex[parentName]
		if not foundParent then foundParent = registerGlobalJoint(parentName, "HumanoidRootPart", 0, 0, 0) end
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
function HeadlessPoseSolver.dequantizeScalar(q: number): number return q / QUANT_SCALE end

@native
function HeadlessPoseSolver.quantizeOffset(x: number, y: number, z: number): (number, number, number) return HeadlessPoseSolver.quantizeScalar(x), HeadlessPoseSolver.quantizeScalar(y), HeadlessPoseSolver.quantizeScalar(z) end

@native
function HeadlessPoseSolver.dequantizeOffset(qx: number, qy: number, qz: number): (number, number, number) return qx / QUANT_SCALE, qy / QUANT_SCALE, qz / QUANT_SCALE end

function HeadlessPoseSolver.loadClip(clipDef: ClipDef): CompiledClip
	local compiled = PoseClips_Combat.compileClip(clipDef, registerGlobalJoint)
	compiledClips[clipDef.id] = compiled
	return compiled
end

function HeadlessPoseSolver.getClip(clipId: string): CompiledClip? return compiledClips[clipId] end

function HeadlessPoseSolver.getLoadedClipCount(): number
	local n = 0
	for _ in pairs(compiledClips) do
		n += 1
	end
	return n
end

function HeadlessPoseSolver.loadRegistry(animRegistry: any): number
	if type(animRegistry) ~= "table" or type(animRegistry.CLIPS) ~= "table" then return 0 end
	local count = 0
	for _, def in pairs(animRegistry.CLIPS) do
		if type(def) == "table" and type((def :: any).id) == "string" and type((def :: any).keyframes) == "table" then
			HeadlessPoseSolver.loadClip(def :: ClipDef)
			count += 1
		end
	end
	return count
end

local function syncRigJointCapacity(rig: PoseRig)
	local targetCount = #globalJointNames
	if rig.jointCount >= targetCount then return end
	for i = rig.jointCount + 1, targetCount do
		rig.jointNames[i] = globalJointNames[i]
		rig.jointIndex[globalJointNames[i]] = i
		rig.parentIndex[i] = globalParentIndex[i]
		rig.restPx[i], rig.restPy[i], rig.restPz[i] = globalRestPx[i], globalRestPy[i], globalRestPz[i]
		rig.localPx[i], rig.localPy[i], rig.localPz[i] = 0, 0, 0
		rig.localQx[i], rig.localQy[i], rig.localQz[i], rig.localQw[i] = 0, 0, 0, 1
		rig.basePx[i], rig.basePy[i], rig.basePz[i] = 0, 0, 0
		rig.baseQx[i], rig.baseQy[i], rig.baseQz[i], rig.baseQw[i] = 0, 0, 0, 1
		rig.remWeight[i] = 1
		rig.addPx[i], rig.addPy[i], rig.addPz[i] = 0, 0, 0
		rig.addQx[i], rig.addQy[i], rig.addQz[i], rig.addQw[i] = 0, 0, 0, 1
		rig.worldPx[i], rig.worldPy[i], rig.worldPz[i] = 0, 0, 0
		rig.worldQx[i], rig.worldQy[i], rig.worldQz[i], rig.worldQw[i] = 0, 0, 0, 1
		for s = 1, MAX_TRACKS do
			rig.tracks[s].maskFlags[i] = false
		end
	end
	rig.jointCount = targetCount
	rig.fkDirty = true
end

function HeadlessPoseSolver.createRig(): PoseRig
	local n = #globalJointNames
	local tracks: { TrackSlot } = table.create(MAX_TRACKS) :: any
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
			priority = PoseClips_Combat.PRIORITY_MAP.Action,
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
		jointNames = table.create(n) :: { string },
		jointIndex = {},
		parentIndex = table.create(n) :: { number },
		restPx = table.create(n) :: { number },
		restPy = table.create(n) :: { number },
		restPz = table.create(n) :: { number },
		localPx = table.create(n) :: { number },
		localPy = table.create(n) :: { number },
		localPz = table.create(n) :: { number },
		localQx = table.create(n) :: { number },
		localQy = table.create(n) :: { number },
		localQz = table.create(n) :: { number },
		localQw = table.create(n) :: { number },
		basePx = table.create(n) :: { number },
		basePy = table.create(n) :: { number },
		basePz = table.create(n) :: { number },
		baseQx = table.create(n) :: { number },
		baseQy = table.create(n) :: { number },
		baseQz = table.create(n) :: { number },
		baseQw = table.create(n) :: { number },
		remWeight = table.create(n) :: { number },
		addPx = table.create(n) :: { number },
		addPy = table.create(n) :: { number },
		addPz = table.create(n) :: { number },
		addQx = table.create(n) :: { number },
		addQy = table.create(n) :: { number },
		addQz = table.create(n) :: { number },
		addQw = table.create(n) :: { number },
		worldPx = table.create(n) :: { number },
		worldPy = table.create(n) :: { number },
		worldPz = table.create(n) :: { number },
		worldQx = table.create(n) :: { number },
		worldQy = table.create(n) :: { number },
		worldQz = table.create(n) :: { number },
		worldQw = table.create(n) :: { number },
		tracks = tracks,
		sortedTrackIdx = table.create(MAX_TRACKS, 0),
		activeTrackCount = 0,
		clipToSlot = {},
		hitStopRemaining = 0,
		virtualTime = 0,
		fkDirty = true,
		seqCounter = 0,
		markerListeners = {},
		windowListeners = {},
		pendingClipId = table.create(16) :: { string },
		pendingName = table.create(16) :: { string },
		pendingValue = table.create(16) :: { string },
		pendingTime = table.create(16) :: { number },
		pendingCb = table.create(16) :: { ((string, string, string, number) -> ())? },
	}
	syncRigJointCapacity(rig)
	return rig
end

local function findSlotForClip(rig: PoseRig, clipId: string): number
	local existing = rig.clipToSlot[clipId]
	if existing and rig.tracks[existing] and rig.tracks[existing].clipId == clipId then return existing end
	for i = 1, MAX_TRACKS do
		if not rig.tracks[i].active then return i end
	end
	local bestIdx, bestPrio, bestSeq = 1, rig.tracks[1].priority, rig.tracks[1].sortOrder
	for i = 2, MAX_TRACKS do
		local tr = rig.tracks[i]
		if tr.priority < bestPrio or (tr.priority == bestPrio and tr.sortOrder < bestSeq) then
			bestIdx, bestPrio, bestSeq = i, tr.priority, tr.sortOrder
		end
	end
	local evicted = rig.tracks[bestIdx]
	if evicted.clipId ~= "" and rig.clipToSlot[evicted.clipId] == bestIdx then rig.clipToSlot[evicted.clipId] = nil end
	return bestIdx
end

function HeadlessPoseSolver.playTrack(rig: PoseRig, clipId: string, opts: PlayOptions?): boolean
	local clip = compiledClips[clipId]
	if not clip then return false end
	syncRigJointCapacity(rig)

	local slotIdx = findSlotForClip(rig, clipId)
	local tr = rig.tracks[slotIdx]
	rig.seqCounter += 1

	local restart = if opts and opts.restart ~= nil then opts.restart else true
	local fadeIn = if opts and opts.fadeIn ~= nil then math.max(0, opts.fadeIn) else clip.fadeIn
	local fadeOut = if opts and opts.fadeOut ~= nil then math.max(0, opts.fadeOut) else clip.fadeOut
	local targetWeight = if opts and opts.weight ~= nil then math.clamp(opts.weight, 0, 1) else 1

	local wasActive = tr.active
	tr.active = true
	tr.clip = clip
	tr.clipId = clipId
	if restart or not wasActive then
		tr.time = 0
		tr.justStarted = true
		tr.loopCount = 0
	end
	tr.speed = if opts and opts.speed ~= nil then math.max(0, opts.speed) else 1
	tr.targetWeight = targetWeight
	tr.fadeIn = fadeIn
	tr.fadeOut = fadeOut
	tr.weight = if fadeIn <= EPSILON then targetWeight else 0
	tr.priority = if opts and opts.priority ~= nil then PoseClips_Combat.resolvePriority(opts.priority) else clip.priority
	tr.looped = if opts and opts.looped ~= nil then opts.looped else clip.looped
	tr.additive = if opts and opts.additive ~= nil then opts.additive else false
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
	local function stopSlot(i: number, tr: TrackSlot)
		local fOut = if fadeOutOverride ~= nil then math.max(0, fadeOutOverride) else tr.fadeOut
		if fOut <= EPSILON then
			if tr.clipId ~= "" and rig.clipToSlot[tr.clipId] == i then rig.clipToSlot[tr.clipId] = nil end
			tr.active, tr.clip, tr.weight, tr.onMarker = false, nil, 0, nil
		else
			tr.stopping, tr.fadeOut, tr.targetWeight = true, fOut, 0
		end
	end

	if clipId then
		local slotIdx = rig.clipToSlot[clipId]
		if not slotIdx then return false end
		local tr = rig.tracks[slotIdx]
		if not tr.active or tr.clipId ~= clipId then return false end
		stopSlot(slotIdx, tr)
		return true
	end
	for i = 1, MAX_TRACKS do
		if rig.tracks[i].active then stopSlot(i, rig.tracks[i]) end
	end
	return true
end

function HeadlessPoseSolver.setHitStop(rig: PoseRig, durationSec: number) rig.hitStopRemaining = math.max(0, durationSec) end

function HeadlessPoseSolver.getHitStopRemaining(rig: PoseRig): number return rig.hitStopRemaining end

function HeadlessPoseSolver.getVirtualTime(rig: PoseRig): number return rig.virtualTime end

function HeadlessPoseSolver.onMarkerReached(rig: PoseRig, callback: MarkerCallback): () -> ()
	table.insert(rig.markerListeners, callback)
	return function()
		local idx = table.find(rig.markerListeners, callback)
		if idx then table.remove(rig.markerListeners, idx) end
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
			if idx then table.remove(list, idx) end
		end
	end
end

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
	rig.virtualTime += safeDt

	local activeCount, qCount = PoseClips_BeastAndNav.stepTracksAndBlend(rig, safeDt, MAX_TRACKS)
	rig.fkDirty = true
	if qCount > 0 then PoseClips_BeastAndNav.flushMarkerQueue(rig, qCount) end
	return activeCount
end

function HeadlessPoseSolver.getJointTransformRaw(rig: PoseRig, jointName: string): (number, number, number, number, number, number, number)
	local idx = rig.jointIndex[jointName]
	if not idx then return 0, 0, 0, 0, 0, 0, 1 end
	return rig.localPx[idx], rig.localPy[idx], rig.localPz[idx], rig.localQx[idx], rig.localQy[idx], rig.localQz[idx], rig.localQw[idx]
end

function HeadlessPoseSolver.getJointTransform(rig: PoseRig, jointName: string): JointTransform
	local px, py, pz, qx, qy, qz, qw = HeadlessPoseSolver.getJointTransformRaw(rig, jointName)
	return { px = px, py = py, pz = pz, qx = qx, qy = qy, qz = qz, qw = qw }
end

function HeadlessPoseSolver.getLimbOffsetRaw(rig: PoseRig, limbName: string): (number, number, number)
	PoseClips_BeastAndNav.ensureForwardKinematics(rig)
	local idx = rig.jointIndex[limbName]
	if not idx then return 0, 0, 0 end
	return rig.worldPx[idx], rig.worldPy[idx], rig.worldPz[idx]
end

function HeadlessPoseSolver.getLimbOffset(rig: PoseRig, limbName: string): vector
	local x, y, z = HeadlessPoseSolver.getLimbOffsetRaw(rig, limbName)
	return vector.create(x, y, z)
end

function HeadlessPoseSolver.isTrackActive(rig: PoseRig, clipId: string): boolean
	local slotIdx = rig.clipToSlot[clipId]
	if not slotIdx then return false end
	local tr = rig.tracks[slotIdx]
	return tr.active and tr.clipId == clipId
end

function HeadlessPoseSolver.getActiveTrackCount(rig: PoseRig): number return rig.activeTrackCount end

return HeadlessPoseSolver
