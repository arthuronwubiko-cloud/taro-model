--!strict
-- Pure Dialogue DAG Engine & Registry
-- Validates graph integrity, adjacency transitions, condition gates, and
-- "Nevermind" exit edges (targetNodeId = nil and serverActionId = nil).

local DialogueDagTypes = require(script.Parent:WaitForChild("DialogueDagTypes"))

export type DialogueEdge = DialogueDagTypes.DialogueEdge
export type DialogueNode = DialogueDagTypes.DialogueNode
export type DialogueGraph = DialogueDagTypes.DialogueGraph
export type DialogueClientChoice = DialogueDagTypes.DialogueClientChoice
export type DialogueValidationResult = DialogueDagTypes.DialogueValidationResult
export type ConditionEvaluator = (conditionId: string) -> boolean

local DialogueDagEngine = {}

local graphsById: { [string]: DialogueGraph } = {}
local graphsByNpcId: { [string]: DialogueGraph } = {}

function DialogueDagEngine.isNevermindExitEdge(edge: DialogueEdge): boolean
	if edge.isExit == true then return true end
	local lower = string.lower(edge.label)
	return lower == "nevermind" or lower == "farewell" or lower == "leave"
end

function DialogueDagEngine.validateGraph(graph: DialogueGraph): (boolean, string?)
	if graph.id == "" then return false, "Graph id must be non-empty" end
	if graph.entryNodeId == "" then return false, "Graph entryNodeId must be non-empty" end
	if graph.nodes[graph.entryNodeId] == nil then return false, string.format("Graph '%s' missing entry node '%s'", graph.id, graph.entryNodeId) end

	for nodeKey, node in pairs(graph.nodes) do
		if node.id ~= nodeKey then return false, string.format("Graph '%s' node key mismatch: '%s' ~= '%s'", graph.id, nodeKey, node.id) end
		if #node.edges == 0 then return false, string.format("Graph '%s' node '%s' has no outgoing edges", graph.id, node.id) end
		local seenEdgeIds: { [string]: boolean } = {}
		for _, edge in ipairs(node.edges) do
			if edge.id == "" then return false, string.format("Graph '%s' node '%s' has empty edge id", graph.id, node.id) end
			if seenEdgeIds[edge.id] then return false, string.format("Graph '%s' node '%s' duplicate edge id '%s'", graph.id, node.id, edge.id) end
			seenEdgeIds[edge.id] = true

			if DialogueDagEngine.isNevermindExitEdge(edge) then
				if edge.targetNodeId ~= nil then return false, string.format("Exit edge '%s.%s' must have targetNodeId = nil", node.id, edge.id) end
				if edge.serverActionId ~= nil then return false, string.format("Exit edge '%s.%s' must have serverActionId = nil", node.id, edge.id) end
			elseif edge.targetNodeId ~= nil then
				if graph.nodes[edge.targetNodeId] == nil then return false, string.format("Edge '%s.%s' points to missing node '%s'", node.id, edge.id, edge.targetNodeId) end
			end
		end
	end

	return true, nil
end

function DialogueDagEngine.registerGraph(graph: DialogueGraph): (boolean, string?)
	local ok, err = DialogueDagEngine.validateGraph(graph)
	if not ok then return false, err end
	graphsById[graph.id] = graph
	if graph.npcId ~= nil and graph.npcId ~= "" then graphsByNpcId[graph.npcId] = graph end
	return true, nil
end

function DialogueDagEngine.getGraph(graphId: string): DialogueGraph? return graphsById[graphId] end

function DialogueDagEngine.getGraphForNpc(npcId: string): DialogueGraph? return graphsByNpcId[npcId] end

function DialogueDagEngine.getNode(graphId: string, nodeId: string): DialogueNode?
	local graph = graphsById[graphId]
	if not graph then return nil end
	return graph.nodes[nodeId]
end

function DialogueDagEngine.evaluateTransition(graph: DialogueGraph, currentNodeId: string, edgeId: string, conditionEval: ConditionEvaluator?): DialogueValidationResult
	local node = graph.nodes[currentNodeId]
	if not node then return {
		ok = false,
		reason = "INVALID_CURRENT_NODE",
		isExit = false,
		targetNodeId = nil,
		serverActionId = nil,
	} end

	local matchedEdge: DialogueEdge? = nil
	for _, edge in ipairs(node.edges) do
		if edge.id == edgeId then
			matchedEdge = edge
			break
		end
	end

	if not matchedEdge then return {
		ok = false,
		reason = "NON_ADJACENT_EDGE",
		isExit = false,
		targetNodeId = nil,
		serverActionId = nil,
	} end

	if matchedEdge.conditionId ~= nil then
		if conditionEval == nil or not conditionEval(matchedEdge.conditionId) then
			return {
				ok = false,
				reason = "CONDITION_FAILED:" .. matchedEdge.conditionId,
				isExit = false,
				targetNodeId = nil,
				serverActionId = nil,
			}
		end
	end

	if DialogueDagEngine.isNevermindExitEdge(matchedEdge) then return {
		ok = true,
		reason = nil,
		isExit = true,
		targetNodeId = nil,
		serverActionId = nil,
	} end

	local targetNodeId = matchedEdge.targetNodeId
	if targetNodeId == nil then return {
		ok = true,
		reason = nil,
		isExit = true,
		targetNodeId = nil,
		serverActionId = matchedEdge.serverActionId,
	} end

	if graph.nodes[targetNodeId] == nil then return {
		ok = false,
		reason = "MISSING_TARGET_NODE",
		isExit = false,
		targetNodeId = nil,
		serverActionId = nil,
	} end

	return {
		ok = true,
		reason = nil,
		isExit = false,
		targetNodeId = targetNodeId,
		serverActionId = matchedEdge.serverActionId,
	}
end

function DialogueDagEngine.buildClientChoices(node: DialogueNode, conditionEval: ConditionEvaluator?): { DialogueClientChoice }
	local choices: { DialogueClientChoice } = {}
	for _, edge in ipairs(node.edges) do
		local allowed = true
		if edge.conditionId ~= nil then allowed = if conditionEval ~= nil then conditionEval(edge.conditionId) else false end
		if allowed then table.insert(choices, {
			id = edge.id,
			label = edge.label,
			isExit = DialogueDagEngine.isNevermindExitEdge(edge) or edge.targetNodeId == nil,
		}) end
	end
	return choices
end

local function makeNevermindEdge(id: string): DialogueEdge
	return {
		id = id,
		label = "Nevermind",
		targetNodeId = nil,
		serverActionId = nil,
		conditionId = nil,
		isExit = true,
	}
end

local function registerDefaultGraphs()
	-- FTUE #1: North Docks (Captain Cole)
	DialogueDagEngine.registerGraph({
		id = "ftue_north_docks",
		title = "North Docks Watch Dispatch",
		npcId = "npc_captain_cole",
		entryNodeId = "root",
		nodes = {
			root = {
				id = "root",
				speaker = "Captain Cole",
				roleTitle = "NORTH DOCKS WATCH DISPATCHER",
				text = "Hold fast, newcomer.{p=0.35} Press <b>R</b> to parry the wharf thugs, uptilt their guard, and clear the alley for <b>150 V|</b>.",
				audioTickId = "dialogue_tick_brass",
				edges = {
					{
						id = "accept_q1",
						label = "Accept Wharf Alley Sweep (150 V|)",
						targetNodeId = "q1_accepted",
						serverActionId = "quest:accept:Sea1_01_Q1",
						conditionId = nil,
						isExit = false,
					},
					{
						id = "ask_grapple",
						label = "What about the Harbor Grapple?",
						targetNodeId = "grapple_info",
						serverActionId = nil,
						conditionId = nil,
						isExit = false,
					},
					makeNevermindEdge("exit_root"),
				},
			},
			q1_accepted = {
				id = "q1_accepted",
				speaker = "Captain Cole",
				roleTitle = "NORTH DOCKS WATCH DISPATCHER",
				text = "Good steel.{p=0.25} Collect your <b>150 V|</b>, claim the <b>100 V|</b> Harbor Grapple on the pier, and watch the beacon toward Seagull Lighthouse.",
				audioTickId = "dialogue_tick_brass",
				edges = {
					{
						id = "grapple_followup",
						label = "Where is Seagull Lighthouse?",
						targetNodeId = "lighthouse_hint",
						serverActionId = nil,
						conditionId = nil,
						isExit = false,
					},
					makeNevermindEdge("exit_accepted"),
				},
			},
			grapple_info = {
				id = "grapple_info",
				speaker = "Captain Cole",
				roleTitle = "NORTH DOCKS WATCH DISPATCHER",
				text = "Once your first bounty pays <b>150 V|</b>,{p=0.30} buy the Harbor Grapple for <b>100 V|</b> at the pier winch to zip straight across rooftops.",
				audioTickId = "dialogue_tick_brass",
				edges = {
					{
						id = "back_to_root",
						label = "Back to the bounty",
						targetNodeId = "root",
						serverActionId = nil,
						conditionId = nil,
						isExit = false,
					},
					makeNevermindEdge("exit_grapple"),
				},
			},
			lighthouse_hint = {
				id = "lighthouse_hint",
				speaker = "Captain Cole",
				roleTitle = "NORTH DOCKS WATCH DISPATCHER",
				text = "Follow the amber pier lantern east.{p=0.35} Keeper Wendel awaits with the <i>Sealed Tarot Manifest</i> for the Map-Board voyage.",
				audioTickId = "dialogue_tick_brass",
				edges = {
					makeNevermindEdge("exit_hint"),
				},
			},
		},
	})

	-- FTUE #2: Seagull Lighthouse (Keeper Wendel)
	DialogueDagEngine.registerGraph({
		id = "ftue_seagull_lighthouse",
		title = "Seagull Lighthouse Causeway",
		npcId = "npc_wendel",
		entryNodeId = "root",
		nodes = {
			root = {
				id = "root",
				speaker = "Keeper Wendel",
				roleTitle = "CAUSEWAY LIGHT-KEEPER",
				text = "You made the crossing.{p=0.35} Pin the <b>Sealed Tarot Manifest</b> on the Sea Map Board to chart every island in the First Sea.",
				audioTickId = "dialogue_tick_quill",
				edges = {
					{
						id = "accept_s2_q1",
						label = "Accept Causeway Sweep",
						targetNodeId = "briefed",
						serverActionId = "quest:accept:Sea1_02_Q1",
						conditionId = "level:gte:25",
						isExit = false,
					},
					{
						id = "ask_manifest",
						label = "How do Island Secrets work?",
						targetNodeId = "secrets_info",
						serverActionId = nil,
						conditionId = nil,
						isExit = false,
					},
					makeNevermindEdge("exit_root"),
				},
			},
			briefed = {
				id = "briefed",
				speaker = "Keeper Wendel",
				roleTitle = "CAUSEWAY LIGHT-KEEPER",
				text = "Keep your guard tight.{p=0.25} Three hidden caches rest around most harbors—mark all three for the Codex ledger.",
				audioTickId = "dialogue_tick_quill",
				edges = {
					makeNevermindEdge("exit_briefed"),
				},
			},
			secrets_info = {
				id = "secrets_info",
				speaker = "Keeper Wendel",
				roleTitle = "CAUSEWAY LIGHT-KEEPER",
				text = "Each charted island hides <b>three</b> sealed curios.{p=0.30} Uncover them to fill your 3-bit harbor seal and climb the Discovery Codex.",
				audioTickId = "dialogue_tick_quill",
				edges = {
					{
						id = "back_root",
						label = "Understood",
						targetNodeId = "root",
						serverActionId = nil,
						conditionId = nil,
						isExit = false,
					},
					makeNevermindEdge("exit_secrets"),
				},
			},
		},
	})

	-- Hub: Sanctuary of the Tarot (Grand Chronicler Claraythe)
	DialogueDagEngine.registerGraph({
		id = "hub_sanctuary_chronicle",
		title = "Sanctuary Chronicler",
		npcId = "npc_forsythe",
		entryNodeId = "root",
		nodes = {
			root = {
				id = "root",
				speaker = "Grand Chronicler Claraythe",
				roleTitle = "FIRST-SEA HUB CHRONICLER",
				text = "Welcome to the Sanctuary.{p=0.35} Every island, bounty, and secret you log expands your Discovery Codex—pure prestige, zero PvP imbalance.",
				audioTickId = "dialogue_tick_quill",
				edges = {
					{
						id = "accept_breadcrumb",
						label = "Take Next Horizon Breadcrumb",
						targetNodeId = "charted",
						serverActionId = "quest:accept:Sea1_00_Q1",
						conditionId = nil,
						isExit = false,
					},
					makeNevermindEdge("exit_root"),
				},
			},
			charted = {
				id = "charted",
				speaker = "Grand Chronicler Claraythe",
				roleTitle = "FIRST-SEA HUB CHRONICLER",
				text = "Your astrolabe is marked.{p=0.25} Claim Codex milestones at 50, 150, 300, and 420 entries for capped Verit and Luck blessings.",
				audioTickId = "dialogue_tick_quill",
				edges = {
					makeNevermindEdge("exit_charted"),
				},
			},
		},
	})
end

registerDefaultGraphs()

return DialogueDagEngine
