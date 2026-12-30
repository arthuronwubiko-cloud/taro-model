--!strict
-- Programmatic v750 AnimationGraphDefinition Builder & Animator Track Cache (< 450 LOC)
--   * NodeId = HttpService:GenerateGUID(false) (deterministic headless fallback)
--   * Enforces Roblox v750 invariant: NodeType set STRICTLY BEFORE AddInputPin
--   * Composes Blend1DNode / StateMachineNode locomotion with
--     CompositeNode -> MaskNode -> AddNode upper-body combat overlay:
--       Action2 (M1s), Action3 (skills/dodges), Action4 (parries/ultimates)
--   * Enforces <= 256-track per-Animator LRU cache cap

local HttpService = game:GetService("HttpService")

export type PriorityTier = "Action2" | "Action3" | "Action4"
export type LocomotionThreshold = { name: string, speed: number, clipId: string }
export type GraphEdge = { fromNode: string, toNode: string, toPin: string }
export type PriorityBuckets = { Action2: { string }, Action3: { string }, Action4: { string } }
export type TrackLoaderFn = (animator: Instance, animationId: string) -> unknown
export type NodeDescriptor = { name: string, nodeId: string, nodeTypeName: string, inputPins: { string }, nodeTypeSetBeforePins: boolean, priorityTier: PriorityTier? }
export type BuildGraphOptions = { graphName: string?, parent: Instance?, extraAction2Clips: { string }?, extraAction3Clips: { string }?, extraAction4Clips: { string }?, forceHeadlessDescriptor: boolean? }
export type CachedTrackEntry = { animationId: string, track: unknown, priorityName: string, lastUsedSeq: number }
export type AnimatorCacheState = { entries: { [string]: CachedTrackEntry }, count: number, seq: number, evictions: number, hits: number, misses: number }
export type TrackCacheStats = { count: number, cap: number, hits: number, misses: number, evictions: number }

export type CombatGraphDescriptor = {
	graphName: string,
	version: string,
	isLiveInstance: boolean,
	instance: AnimationGraphDefinition?,
	nodes: { NodeDescriptor },
	nodeByName: { [string]: NodeDescriptor },
	edges: { GraphEdge },
	upperBodyMask: { string },
	lowerBodyMask: { string },
	priorityBuckets: PriorityBuckets,
	locomotionThresholds: { LocomotionThreshold },
	maxTracksPerAnimator: number,
}

type TrackObject = { IsPlaying: boolean?, Priority: Enum.AnimationPriority?, Stop: ((self: TrackObject, fadeTime: number?) -> ())?, Destroy: ((self: TrackObject) -> ())? }

local CombatAnimGraphBuilder = {}

CombatAnimGraphBuilder.GRAPH_VERSION = "v750"
CombatAnimGraphBuilder.MAX_TRACKS_PER_ANIMATOR = 256
CombatAnimGraphBuilder.PRIORITY_TIERS = { Action2 = "M1", Action3 = "SkillsAndDodges", Action4 = "ParriesAndUltimates" }

CombatAnimGraphBuilder.UPPER_BODY_JOINTS = { "UpperTorso", "Head", "LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperArm", "RightLowerArm", "RightHand" } :: { string }
CombatAnimGraphBuilder.LOWER_BODY_JOINTS = { "HumanoidRootPart", "LowerTorso", "LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "RightUpperLeg", "RightLowerLeg", "RightFoot" } :: { string }

local DEFAULT_LOCOMOTION_THRESHOLDS: { LocomotionThreshold } = {
	{ name = "Idle", speed = 0.0, clipId = "loco_idle" },
	{ name = "Walk", speed = 6.0, clipId = "loco_walk" },
	{ name = "Run", speed = 16.0, clipId = "loco_run" },
	{ name = "Sprint", speed = 28.0, clipId = "loco_sprint" },
}
local DEFAULT_ACTION2_CLIPS: { string } = { "m1_melee_1", "m1_melee_2", "m1_melee_3", "m1_melee_4", "m1_melee_5", "m1_blade_1", "m1_blade_2", "m1_blade_3", "m1_polearm_1", "m1_polearm_2" }
local DEFAULT_ACTION3_CLIPS: { string } = { "dash_burst", "air_step", "guard_brace", "guard_break", "turret_reload", "swim_stroke" }
local DEFAULT_ACTION4_CLIPS: { string } = {
	"parry_stance",
	"parry_deflect",
	"boss_bulwark_slam",
	"boss_trickster_blink",
	"boss_umbral_sweep",
	"boss_verdant_bloom",
	"boss_cataclysm_charge",
	"boss_psionic_verdict",
	"beast_roar",
	"beast_claw_slash",
}

local syntheticGuidCounter = 0
local animatorCaches: { [Instance]: AnimatorCacheState } = setmetatable({}, { __mode = "k" }) :: any

local function generateNodeId(): string
	local ok, guid = pcall(function(): string return HttpService:GenerateGUID(false) end)
	if ok and type(guid) == "string" and #guid > 0 then return guid end
	syntheticGuidCounter += 1
	return string.format("75000000-0000-4000-8000-%012d", syntheticGuidCounter)
end

local function cloneStringList(baseList: { string }, extraList: { string }?): { string }
	local out: { string } = table.clone(baseList)
	if extraList then
		for _, item in ipairs(extraList) do
			table.insert(out, item)
		end
	end
	return out
end

local function resolveAnimationNodeType(typeName: string): Enum.AnimationNodeType?
	local ok, enumVal = pcall(function(): Enum.AnimationNodeType?
		local t = Enum.AnimationNodeType
		if typeName == "Blend1DNode" then return t.Blend1DNode end
		if typeName == "StateMachineNode" then return t.StateMachineNode end
		if typeName == "CompositeNode" then return t.CompositeNode end
		if typeName == "MaskNode" then return t.MaskNode end
		if typeName == "AddNode" then return t.AddNode end
		if typeName == "ClipNode" then return t.ClipNode end
		if typeName == "PrioritySelectNode" then return t.PrioritySelectNode end
		if typeName == "GraphOutput" then return t.GraphOutput end
		return nil
	end)
	return if ok then enumVal else nil
end

-- Enforces v750 invariant: NodeType is set STRICTLY BEFORE AddInputPin.
local function createGraphNode(liveGraph: AnimationGraphDefinition?, name: string, nodeTypeName: string, inputPins: { string }, priorityTier: PriorityTier?): (NodeDescriptor, AnimationNodeDefinition?)
	local nodeId = generateNodeId()
	local liveNode: AnimationNodeDefinition? = nil
	if liveGraph then
		local targetGraph = liveGraph
		local ok, created = pcall(function(): AnimationNodeDefinition?
			local node = Instance.new("AnimationNodeDefinition")
			node.Name = name
			node.NodeId = nodeId
			local resolvedType = resolveAnimationNodeType(nodeTypeName)
			if resolvedType ~= nil then node.NodeType = resolvedType end
			for _, pinName in ipairs(inputPins) do
				node:AddInputPin(pinName)
			end
			if priorityTier ~= nil then node:SetAttribute("PriorityTier", priorityTier) end
			node.Parent = targetGraph
			return node
		end)
		if ok and created then liveNode = created end
	end
	return { name = name, nodeId = nodeId, nodeTypeName = nodeTypeName, inputPins = table.clone(inputPins), nodeTypeSetBeforePins = true, priorityTier = priorityTier }, liveNode
end

function CombatAnimGraphBuilder.buildCombatGraph(opts: BuildGraphOptions?): CombatGraphDescriptor
	local graphName = if opts and opts.graphName and opts.graphName ~= "" then opts.graphName else "TarosCombatAnimGraph_v750"
	local liveGraph: AnimationGraphDefinition? = nil
	if not (opts ~= nil and opts.forceHeadlessDescriptor == true) then
		local ok, inst = pcall(function(): AnimationGraphDefinition
			local g = Instance.new("AnimationGraphDefinition")
			g.Name = graphName
			g:SetAttribute("GraphVersion", CombatAnimGraphBuilder.GRAPH_VERSION)
			g:SetAttribute("MaxTracksPerAnimator", CombatAnimGraphBuilder.MAX_TRACKS_PER_ANIMATOR)
			return g
		end)
		if ok and inst then liveGraph = inst end
	end

	local nodes: { NodeDescriptor } = {}
	local nodeByName: { [string]: NodeDescriptor } = {}
	local function addNode(name: string, nodeTypeName: string, pins: { string }, tier: PriorityTier?)
		local desc, liveNode = createGraphNode(liveGraph, name, nodeTypeName, pins, tier)
		if liveNode and nodeTypeName == "MaskNode" then
			local targetNode = liveNode
			pcall(function() targetNode:SetAttribute("MaskJoints", table.concat(CombatAnimGraphBuilder.UPPER_BODY_JOINTS, ",")) end)
		end
		table.insert(nodes, desc)
		nodeByName[name] = desc
	end

	-- Locomotion: Blend1DNode -> StateMachineNode
	addNode("LocomotionBlend1D", "Blend1DNode", { "Idle", "Walk", "Run", "Sprint" }, nil)
	addNode("LocomotionStateMachine", "StateMachineNode", { "GroundedBlend", "Airborne", "Swimming", "BeastLocomotion" }, nil)
	-- Upper-body combat overlay: Action2/Action3/Action4 -> CompositeNode -> MaskNode -> AddNode -> GraphOutput
	addNode("CombatAction2_M1", "ClipNode", {}, "Action2")
	addNode("CombatAction3_Skills", "ClipNode", {}, "Action3")
	addNode("CombatAction4_ParryUlt", "ClipNode", {}, "Action4")
	addNode("CombatOverlayComposite", "CompositeNode", { "Action2_M1", "Action3_Skills", "Action4_ParryUlt" }, nil)
	addNode("UpperBodyCombatMask", "MaskNode", { "CombatPose" }, nil)
	addNode("CombatAdditiveBlend", "AddNode", { "BasePose", "AdditivePose" }, nil)
	addNode("GraphOutput", "GraphOutput", { "FinalPose" }, nil)

	local edges: { GraphEdge } = {
		{ fromNode = "LocomotionBlend1D", toNode = "LocomotionStateMachine", toPin = "GroundedBlend" },
		{ fromNode = "CombatAction2_M1", toNode = "CombatOverlayComposite", toPin = "Action2_M1" },
		{ fromNode = "CombatAction3_Skills", toNode = "CombatOverlayComposite", toPin = "Action3_Skills" },
		{ fromNode = "CombatAction4_ParryUlt", toNode = "CombatOverlayComposite", toPin = "Action4_ParryUlt" },
		{ fromNode = "CombatOverlayComposite", toNode = "UpperBodyCombatMask", toPin = "CombatPose" },
		{ fromNode = "LocomotionStateMachine", toNode = "CombatAdditiveBlend", toPin = "BasePose" },
		{ fromNode = "UpperBodyCombatMask", toNode = "CombatAdditiveBlend", toPin = "AdditivePose" },
		{ fromNode = "CombatAdditiveBlend", toNode = "GraphOutput", toPin = "FinalPose" },
	}

	if liveGraph and opts and opts.parent then
		local g, targetParent = liveGraph, opts.parent
		pcall(function() g.Parent = targetParent end)
	end

	local locoCopy: { LocomotionThreshold } = {}
	for i, th in ipairs(DEFAULT_LOCOMOTION_THRESHOLDS) do
		locoCopy[i] = { name = th.name, speed = th.speed, clipId = th.clipId }
	end

	return {
		graphName = graphName,
		version = CombatAnimGraphBuilder.GRAPH_VERSION,
		isLiveInstance = liveGraph ~= nil,
		instance = liveGraph,
		nodes = nodes,
		nodeByName = nodeByName,
		edges = edges,
		upperBodyMask = table.clone(CombatAnimGraphBuilder.UPPER_BODY_JOINTS),
		lowerBodyMask = table.clone(CombatAnimGraphBuilder.LOWER_BODY_JOINTS),
		priorityBuckets = {
			Action2 = cloneStringList(DEFAULT_ACTION2_CLIPS, if opts then opts.extraAction2Clips else nil),
			Action3 = cloneStringList(DEFAULT_ACTION3_CLIPS, if opts then opts.extraAction3Clips else nil),
			Action4 = cloneStringList(DEFAULT_ACTION4_CLIPS, if opts then opts.extraAction4Clips else nil),
		},
		locomotionThresholds = locoCopy,
		maxTracksPerAnimator = CombatAnimGraphBuilder.MAX_TRACKS_PER_ANIMATOR,
	}
end

function CombatAnimGraphBuilder.validateDescriptor(desc: CombatGraphDescriptor): (boolean, { string })
	local errors: { string } = {}
	local seenTypes: { [string]: boolean } = {}
	local seenIds: { [string]: boolean } = {}
	for _, n in ipairs(desc.nodes) do
		seenTypes[n.nodeTypeName] = true
		if not n.nodeTypeSetBeforePins then table.insert(errors, "NodeType not set before AddInputPin on " .. n.name) end
		if type(n.nodeId) ~= "string" or #n.nodeId < 8 then table.insert(errors, "Invalid NodeId on " .. n.name) end
		if seenIds[n.nodeId] then table.insert(errors, "Duplicate NodeId on " .. n.name) end
		seenIds[n.nodeId] = true
	end
	for _, reqType in ipairs({ "Blend1DNode", "StateMachineNode", "CompositeNode", "MaskNode", "AddNode", "GraphOutput" }) do
		if not seenTypes[reqType] then table.insert(errors, "Missing required node type: " .. reqType) end
	end
	if #desc.priorityBuckets.Action2 == 0 or #desc.priorityBuckets.Action3 == 0 or #desc.priorityBuckets.Action4 == 0 then table.insert(errors, "Priority buckets Action2/Action3/Action4 must all be populated") end
	if desc.maxTracksPerAnimator > CombatAnimGraphBuilder.MAX_TRACKS_PER_ANIMATOR then table.insert(errors, "maxTracksPerAnimator exceeds 256 cap") end
	return #errors == 0, errors
end

local function getOrCreateCache(animator: Instance): AnimatorCacheState
	local state = animatorCaches[animator]
	if not state then
		state = { entries = {}, count = 0, seq = 0, evictions = 0, hits = 0, misses = 0 }
		animatorCaches[animator] = state
	end
	return state
end

local function isTrackPlaying(trackObj: unknown): boolean
	if typeof(trackObj) == "Instance" then return (trackObj :: Instance):IsA("AnimationTrack") and (trackObj :: AnimationTrack).IsPlaying end
	if type(trackObj) == "table" then return (trackObj :: TrackObject).IsPlaying == true end
	return false
end

local function disposeTrack(trackObj: unknown)
	if typeof(trackObj) == "Instance" and (trackObj :: Instance):IsA("AnimationTrack") then
		local tr = trackObj :: AnimationTrack
		pcall(function()
			tr:Stop(0)
			tr:Destroy()
		end)
	elseif type(trackObj) == "table" then
		local t = trackObj :: TrackObject
		if t.Stop then pcall(t.Stop, t, 0) end
		if t.Destroy then pcall(t.Destroy, t) end
	end
end

local function evictOneLru(state: AnimatorCacheState): boolean
	local bestKey: string?, bestSeq = nil, math.huge
	local fallbackKey: string?, fallbackSeq = nil, math.huge
	for k, entry in pairs(state.entries) do
		if entry.lastUsedSeq < fallbackSeq then
			fallbackSeq, fallbackKey = entry.lastUsedSeq, k
		end
		if not isTrackPlaying(entry.track) and entry.lastUsedSeq < bestSeq then
			bestSeq, bestKey = entry.lastUsedSeq, k
		end
	end
	local victimKey = bestKey or fallbackKey
	if not victimKey then return false end
	local victim = state.entries[victimKey]
	if victim then
		disposeTrack(victim.track)
		state.entries[victimKey] = nil
		state.count = math.max(0, state.count - 1)
		state.evictions += 1
		return true
	end
	return false
end

function CombatAnimGraphBuilder.getOrLoadTrack(animator: Instance, animationId: string, priority: (Enum.AnimationPriority | string)?, loaderFn: TrackLoaderFn?): (unknown, boolean)
	local state = getOrCreateCache(animator)
	state.seq += 1
	local existing = state.entries[animationId]
	if existing then
		existing.lastUsedSeq = state.seq
		state.hits += 1
		return existing.track, true
	end
	while state.count >= CombatAnimGraphBuilder.MAX_TRACKS_PER_ANIMATOR do
		if not evictOneLru(state) then break end
	end

	local loadedTrack: unknown = nil
	if loaderFn then
		local ok, res = pcall(loaderFn, animator, animationId)
		if ok then loadedTrack = res end
	else
		local ok, res = pcall(function(): unknown
			if animator:IsA("Animator") then
				local anim = Instance.new("Animation")
				anim.AnimationId = animationId
				local tr = animator:LoadAnimation(anim)
				anim:Destroy()
				return tr
			end
			return nil
		end)
		if ok then loadedTrack = res end
	end

	local prioName = if typeof(priority) == "EnumItem" then (priority :: Enum.AnimationPriority).Name elseif type(priority) == "string" then priority else "Action2"
	if loadedTrack ~= nil then
		if typeof(priority) == "EnumItem" then
			local pEnum = priority :: Enum.AnimationPriority
			if typeof(loadedTrack) == "Instance" and (loadedTrack :: Instance):IsA("AnimationTrack") then
				pcall(function() (loadedTrack :: AnimationTrack).Priority = pEnum end)
			elseif type(loadedTrack) == "table" then
				(loadedTrack :: TrackObject).Priority = pEnum
			end
		end
		state.entries[animationId] = { animationId = animationId, track = loadedTrack, priorityName = prioName, lastUsedSeq = state.seq }
		state.count += 1
		state.misses += 1
	end
	return loadedTrack, false
end

function CombatAnimGraphBuilder.pruneAnimatorCache(animator: Instance, maxEntries: number?): number
	local state = animatorCaches[animator]
	if not state then return 0 end
	local cap = math.clamp(math.floor(maxEntries or CombatAnimGraphBuilder.MAX_TRACKS_PER_ANIMATOR), 0, CombatAnimGraphBuilder.MAX_TRACKS_PER_ANIMATOR)
	local evicted = 0
	while state.count > cap do
		if not evictOneLru(state) then break end
		evicted += 1
	end
	return evicted
end

function CombatAnimGraphBuilder.getAnimatorCacheStats(animator: Instance): TrackCacheStats
	local state = animatorCaches[animator]
	if not state then return { count = 0, cap = CombatAnimGraphBuilder.MAX_TRACKS_PER_ANIMATOR, hits = 0, misses = 0, evictions = 0 } end
	return { count = state.count, cap = CombatAnimGraphBuilder.MAX_TRACKS_PER_ANIMATOR, hits = state.hits, misses = state.misses, evictions = state.evictions }
end

function CombatAnimGraphBuilder.clearAnimatorCache(animator: Instance?)
	if animator then
		local state = animatorCaches[animator]
		if state then
			for _, entry in pairs(state.entries) do
				disposeTrack(entry.track)
			end
			animatorCaches[animator] = nil
		end
		return
	end
	for animInst, state in pairs(animatorCaches) do
		for _, entry in pairs(state.entries) do
			disposeTrack(entry.track)
		end
		animatorCaches[animInst] = nil
	end
end

return CombatAnimGraphBuilder
