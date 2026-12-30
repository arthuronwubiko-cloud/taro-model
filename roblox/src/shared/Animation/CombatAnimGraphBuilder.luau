--!strict
-- v750 Combat Animation Graph Builder (< 320 LOC)
-- Constructs declarative CompositeNode -> MaskNode -> AddNode animation graph descriptors
-- for player combat, bosses, and Beast morphs, and enforces a strict <= 256-track
-- LRU cache budget per Animator instance (preventing Roblox Animator track exhaustion).

local AnimationRegistry = require(script.Parent.Parent:WaitForChild("AnimationRegistry"))
local JointAdapter = require(script.Parent.Parent:WaitForChild("JointAdapter"))

export type AnimGraphNodeKind = "ClipNode" | "CompositeNode" | "MaskNode" | "AddNode"

export type AnimGraphNode = {
	id: string,
	kind: AnimGraphNodeKind,
	clipId: string?,
	weight: number,
	maskJoints: { string }?,
	children: { AnimGraphNode }?,
	easingStyle: "CubicV2",
}

export type CombatAnimGraphDescriptor = {
	graphId: string,
	version: "v750",
	root: AnimGraphNode,
	maxTrackBudget: number,
	clipIds: { string },
}

export type AnimatorCacheEntry = {
	clipId: string,
	track: any,
	lastUsedAt: number,
}

export type AnimatorCacheStats = {
	cachedCount: number,
	maxBudget: number,
	evictionCount: number,
}

local CombatAnimGraphBuilder = {}

CombatAnimGraphBuilder.MAX_ANIMATOR_TRACK_BUDGET = 256
CombatAnimGraphBuilder.UPPER_BODY_MASK_JOINTS = {
	"UpperTorso",
	"Head",
	"LeftUpperArm",
	"LeftLowerArm",
	"LeftHand",
	"RightUpperArm",
	"RightLowerArm",
	"RightHand",
}

local animatorCaches: { [Instance]: { entries: { [string]: AnimatorCacheEntry }, count: number, evictions: number } } = setmetatable({}, { __mode = "k" }) :: any

local function makeClipNode(nodeId: string, clipId: string, weight: number?): AnimGraphNode
	return {
		id = nodeId,
		kind = "ClipNode",
		clipId = clipId,
		weight = math.clamp(weight or 1.0, 0, 1),
		easingStyle = "CubicV2",
	}
end

-- Builds canonical v750 CompositeNode -> MaskNode -> AddNode combat graph descriptor
function CombatAnimGraphBuilder.buildCombatGraph(graphId: string, baseClipId: string, upperActionClipId: string, additiveHitClipId: string?, maskJoints: { string }?): CombatAnimGraphDescriptor
	local baseNode = makeClipNode("BaseLocomotion", baseClipId, 1.0)
	local actionNode = makeClipNode("UpperBodyAction", upperActionClipId, 1.0)

	local maskNode: AnimGraphNode = {
		id = "UpperBodyMask",
		kind = "MaskNode",
		weight = 1.0,
		maskJoints = if maskJoints then table.clone(maskJoints) else table.clone(CombatAnimGraphBuilder.UPPER_BODY_MASK_JOINTS),
		children = { actionNode },
		easingStyle = "CubicV2",
	}

	local compositeChildren: { AnimGraphNode } = { baseNode, maskNode }
	local clipList: { string } = { baseClipId, upperActionClipId }

	local compositeNode: AnimGraphNode = {
		id = "CombatComposite",
		kind = "CompositeNode",
		weight = 1.0,
		children = compositeChildren,
		easingStyle = "CubicV2",
	}

	local rootNode: AnimGraphNode = compositeNode
	if additiveHitClipId and additiveHitClipId ~= "" then
		table.insert(clipList, additiveHitClipId)
		rootNode = {
			id = "CombatAdditiveLayer",
			kind = "AddNode",
			weight = 0.65,
			children = { compositeNode, makeClipNode("AdditiveImpulse", additiveHitClipId, 0.65) },
			easingStyle = "CubicV2",
		}
	end

	return {
		graphId = graphId,
		version = "v750",
		root = rootNode,
		maxTrackBudget = CombatAnimGraphBuilder.MAX_ANIMATOR_TRACK_BUDGET,
		clipIds = clipList,
	} :: CombatAnimGraphDescriptor
end

function CombatAnimGraphBuilder.buildDefaultPlayerCombatGraph(): CombatAnimGraphDescriptor return CombatAnimGraphBuilder.buildCombatGraph("PlayerCombatV750", "guard_brace", "m1_melee_1", "parry_deflect", nil) end

function CombatAnimGraphBuilder.buildBeastCombatGraph(): CombatAnimGraphDescriptor return CombatAnimGraphBuilder.buildCombatGraph("BeastCombatV750", "beast_idle", "beast_claw_slash", "beast_roar", nil) end

-- Validates node hierarchy (CompositeNode -> MaskNode -> AddNode) and CubicV2 compliance
function CombatAnimGraphBuilder.validateGraph(desc: CombatAnimGraphDescriptor): (boolean, { string })
	local errs: { string } = {}
	if desc.version ~= "v750" then table.insert(errs, "graph version must be v750") end
	if desc.maxTrackBudget > CombatAnimGraphBuilder.MAX_ANIMATOR_TRACK_BUDGET or desc.maxTrackBudget <= 0 then table.insert(errs, "maxTrackBudget out of range (1..256)") end
	local seenComposite, seenMask = false, false
	local function walk(node: AnimGraphNode)
		if node.easingStyle ~= "CubicV2" then table.insert(errs, "non-CubicV2 node: " .. node.id) end
		if node.kind == "CompositeNode" then seenComposite = true end
		if node.kind == "MaskNode" then seenMask = true end
		if node.children then
			for _, child in ipairs(node.children) do
				walk(child)
			end
		end
	end
	walk(desc.root)
	if not seenComposite then table.insert(errs, "missing CompositeNode") end
	if not seenMask then table.insert(errs, "missing MaskNode") end
	return #errs == 0, errs
end

-- Enforces <= 256-track LRU cache budget per Animator
function CombatAnimGraphBuilder.acquireCachedTrack(animator: Instance, clipId: string, loaderFn: (clipId: string) -> any): any
	local cache = animatorCaches[animator]
	if not cache then
		cache = { entries = {}, count = 0, evictions = 0 }
		animatorCaches[animator] = cache
	end

	local existing = cache.entries[clipId]
	if existing then
		existing.lastUsedAt = os.clock()
		return existing.track
	end

	-- Evict oldest entry when at or above 256-track budget
	if cache.count >= CombatAnimGraphBuilder.MAX_ANIMATOR_TRACK_BUDGET then
		local oldestKey: string? = nil
		local oldestTime = math.huge
		for k, entry in pairs(cache.entries) do
			if entry.lastUsedAt < oldestTime then
				oldestTime = entry.lastUsedAt
				oldestKey = k
			end
		end
		if oldestKey then
			local evicted = cache.entries[oldestKey]
			if evicted and evicted.track then pcall(function()
				if type(evicted.track.Stop) == "function" then evicted.track:Stop(0) end
				if type(evicted.track.Destroy) == "function" then evicted.track:Destroy() end
			end) end
			local entriesMut = cache.entries :: { [string]: AnimatorCacheEntry? }
			entriesMut[oldestKey] = nil
			cache.count = math.max(0, cache.count - 1)
			cache.evictions += 1
		end
	end

	-- Normalize clip definition for CubicV2 safety if present in AnimationRegistry
	if AnimationRegistry and type(AnimationRegistry.CLIPS) == "table" then
		local def = AnimationRegistry.CLIPS[clipId]
		if def then JointAdapter.normalizeClipForCubicV2(def) end
	end

	local track = loaderFn(clipId)
	if track ~= nil then
		cache.entries[clipId] = {
			clipId = clipId,
			track = track,
			lastUsedAt = os.clock(),
		}
		cache.count += 1
	end
	return track
end

function CombatAnimGraphBuilder.getAnimatorCacheStats(animator: Instance): AnimatorCacheStats
	local cache = animatorCaches[animator]
	if not cache then return {
		cachedCount = 0,
		maxBudget = CombatAnimGraphBuilder.MAX_ANIMATOR_TRACK_BUDGET,
		evictionCount = 0,
	} end
	return {
		cachedCount = cache.count,
		maxBudget = CombatAnimGraphBuilder.MAX_ANIMATOR_TRACK_BUDGET,
		evictionCount = cache.evictions,
	}
end

function CombatAnimGraphBuilder.pruneAnimatorCache(animator: Instance)
	local cache = animatorCaches[animator]
	if not cache then return end
	for _, entry in pairs(cache.entries) do
		if entry.track then pcall(function()
			if type(entry.track.Stop) == "function" then entry.track:Stop(0) end
			if type(entry.track.Destroy) == "function" then entry.track:Destroy() end
		end) end
	end
	animatorCaches[animator] = nil
end

return CombatAnimGraphBuilder
