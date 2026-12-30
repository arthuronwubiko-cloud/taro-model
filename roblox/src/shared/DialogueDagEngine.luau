--!strict
-- Pure, deeply frozen Dialogue DAG engine & canonical First-Sea NPC graphs.
-- Enforces strict decline/exit safety: every exit/decline edge ("Nevermind", etc.)
-- MUST have targetNodeId == nil and serverActionId == nil.
-- Uses 100% cleanroom canonical NPC names aligned with QuestGiverAtlas & LighthouseSanctumBuilder.

local DialogueDagTypes = require(script.Parent:WaitForChild("DialogueDagTypes"))

export type DialogueSpeaker = DialogueDagTypes.DialogueSpeaker
export type DialogueEdge = DialogueDagTypes.DialogueEdge
export type DialogueNode = DialogueDagTypes.DialogueNode
export type DialogueGraph = DialogueDagTypes.DialogueGraph
export type DialogueViewEdge = DialogueDagTypes.DialogueViewEdge
export type DialogueViewPayload = DialogueDagTypes.DialogueViewPayload
export type EdgeResolution = DialogueDagTypes.EdgeResolution

local DialogueDagEngine = {}

local function normalizeLabel(label: string): string
	local trimmed = string.gsub(label, "^%s*(.-)%s*$", "%1")
	local lowered = string.lower(trimmed)
	local cleaned = string.gsub(lowered, "[%.!?,;:]+$", "")
	return cleaned
end

function DialogueDagEngine.isDeclineLabel(label: string?): boolean
	if type(label) ~= "string" then return false end
	local norm = normalizeLabel(label)
	return DialogueDagTypes.DECLINE_LABELS[norm] == true
end

local function deepFreeze<T>(value: T): T
	local tbl: any = value
	if type(tbl) ~= "table" then return value end
	if not table.isfrozen(tbl) then
		for k, v in tbl do
			if type(k) == "table" then deepFreeze(k) end
			if type(v) == "table" then deepFreeze(v) end
		end
		table.freeze(tbl)
	end
	return value
end

function DialogueDagEngine.validateGraph(graph: DialogueGraph): (boolean, string)
	if type(graph) ~= "table" then return false, "Graph must be a table" end
	if type(graph.id) ~= "string" or graph.id == "" then return false, "Graph id missing" end
	if type(graph.nodes) ~= "table" then return false, graph.id .. ": nodes table missing" end
	if type(graph.entryNodeId) ~= "string" or graph.nodes[graph.entryNodeId] == nil then return false, string.format("%s: entryNodeId '%s' missing", graph.id, tostring(graph.entryNodeId)) end

	for nodeKey, node in graph.nodes do
		if node.id ~= nodeKey then return false, string.format("%s: node key '%s' mismatches id '%s'", graph.id, nodeKey, tostring(node.id)) end
		if type(node.text) ~= "string" or node.text == "" then return false, string.format("%s.%s: empty node text", graph.id, nodeKey) end
		if type(node.edges) ~= "table" or #node.edges == 0 then return false, string.format("%s.%s: node must have >= 1 edge", graph.id, nodeKey) end

		local seenEdgeIds: { [string]: boolean } = {}
		for _, edge in node.edges do
			if type(edge.id) ~= "string" or edge.id == "" then return false, string.format("%s.%s: edge id missing", graph.id, nodeKey) end
			if seenEdgeIds[edge.id] then return false, string.format("%s.%s: duplicate edge id '%s'", graph.id, nodeKey, edge.id) end
			seenEdgeIds[edge.id] = true

			local declineLike = edge.isExit == true or DialogueDagEngine.isDeclineLabel(edge.label)
			if declineLike then
				if edge.targetNodeId ~= nil then return false, string.format("%s.%s.%s: decline/exit edge must have targetNodeId = nil", graph.id, nodeKey, edge.id) end
				if edge.serverActionId ~= nil then return false, string.format("%s.%s.%s: decline/exit edge must have serverActionId = nil", graph.id, nodeKey, edge.id) end
			elseif edge.targetNodeId ~= nil and graph.nodes[edge.targetNodeId] == nil then
				return false, string.format("%s.%s.%s: missing targetNodeId '%s'", graph.id, nodeKey, edge.id, edge.targetNodeId)
			end
		end
	end

	return true, string.format("%s OK", graph.id)
end

function DialogueDagEngine.buildView(graph: DialogueGraph, nodeId: string, evalCondition: ((conditionId: string) -> boolean)?, rumourText: string?, actionId: string?, actionResult: string?): DialogueViewPayload?
	local node = graph.nodes[nodeId]
	if not node then return nil end

	local edges: { DialogueViewEdge } = {}
	for _, edge in node.edges do
		local allowed = true
		if edge.conditionId ~= nil and evalCondition ~= nil then allowed = evalCondition(edge.conditionId) == true end
		if allowed then table.insert(edges, {
			id = edge.id,
			label = edge.label,
			isExit = edge.isExit == true or DialogueDagEngine.isDeclineLabel(edge.label),
		}) end
	end

	return {
		graphId = graph.id,
		nodeId = node.id,
		speaker = {
			id = graph.speaker.id,
			name = graph.speaker.name,
			role = graph.speaker.role,
			accentHex = graph.speaker.accentHex,
		},
		text = node.text,
		cueId = node.cueId,
		rumourText = rumourText,
		edges = edges,
		isClosed = false,
		actionId = actionId,
		actionResult = actionResult,
	}
end

function DialogueDagEngine.resolveEdge(graph: DialogueGraph, currentNodeId: string, edgeId: string, evalCondition: ((conditionId: string) -> boolean)?): EdgeResolution
	local node = graph.nodes[currentNodeId]
	if not node then return { ok = false, reason = "INVALID_CURRENT_NODE", edge = nil, nextNodeId = nil, serverActionId = nil, isClosed = true } end

	local found: DialogueEdge? = nil
	for _, edge in node.edges do
		if edge.id == edgeId then
			found = edge
			break
		end
	end
	if not found then return { ok = false, reason = "EDGE_NOT_ADJACENT", edge = nil, nextNodeId = nil, serverActionId = nil, isClosed = false } end

	if found.conditionId ~= nil and evalCondition ~= nil and evalCondition(found.conditionId) ~= true then
		return { ok = false, reason = "CONDITION_FAILED:" .. found.conditionId, edge = found, nextNodeId = nil, serverActionId = nil, isClosed = false }
	end

	if found.isExit == true or DialogueDagEngine.isDeclineLabel(found.label) then return { ok = true, reason = "EXIT", edge = found, nextNodeId = nil, serverActionId = nil, isClosed = true } end

	local nextId = found.targetNodeId
	if nextId ~= nil and graph.nodes[nextId] == nil then return { ok = false, reason = "TARGET_MISSING", edge = found, nextNodeId = nil, serverActionId = nil, isClosed = false } end

	return {
		ok = true,
		reason = nil,
		edge = found,
		nextNodeId = nextId,
		serverActionId = found.serverActionId,
		isClosed = nextId == nil,
	}
end

local function makeGraph(graph: DialogueGraph): DialogueGraph
	local ok, err = DialogueDagEngine.validateGraph(graph)
	if not ok then error("[DialogueDagEngine] Invalid graph: " .. err, 2) end
	return deepFreeze(graph)
end

-- Seeded canonical First-Sea Dialogue Graphs (0 prohibited IP names)
local GRAPHS: { [string]: DialogueGraph } = {
	north_docks_captain_cole = makeGraph({
		id = "north_docks_captain_cole",
		npcId = "npc_captain_cole",
		islandId = "Sea1_01",
		entryNodeId = "root",
		speaker = {
			id = "npc_captain_cole",
			name = "Captain Cole",
			role = "NORTH DOCKS WATCH DISPATCHER",
			accentHex = "#C8A458",
		},
		nodes = {
			root = {
				id = "root",
				speakerId = "npc_captain_cole",
				text = "Hold the lantern steady, recruit.{p=0.30} <font color='#D8B86C'>North Docks</font> doesn't grant harbor writs to empty hands. Need a drill, a contract, or dockside whispers?",
				cueId = "clockwork_tick_1",
				edges = {
					{ id = "to_ftue", label = "Show me the Harbor Drill.", targetNodeId = "ftue_drill" },
					{ id = "to_manifest", label = "Tell me about the Sealed Tarot Manifest.", targetNodeId = "ftue_manifest" },
					{ id = "to_rumour", label = "Heard any harbour rumours?", targetNodeId = "rumour", rumourIslandId = "Sea1_01", rumourBitIndex = 0 },
					{ id = "exit_root", label = "Nevermind", targetNodeId = nil, serverActionId = nil, isExit = true },
				},
			},
			ftue_drill = {
				id = "ftue_drill",
				speakerId = "npc_captain_cole",
				text = "Step to the dockside sparring post.{p=0.25} Land one clean <b>R-Parry</b> or a <b>Hit-3 Uptilt</b>. That earns <b>150 V|</b>—enough to lash a <font color='#D8B86C'>Harbor Grapple</font> for 100 V|.",
				cueId = "clockwork_latch",
				edges = {
					{ id = "accept_drill", label = "Begin the Drill & Wharf Sweep.", targetNodeId = "accepted", serverActionId = "ftue_accept_drill" },
					{ id = "back_drill", label = "Back to topics.", targetNodeId = "root" },
					{ id = "exit_drill", label = "Nevermind", targetNodeId = nil, serverActionId = nil, isExit = true },
				},
			},
			ftue_manifest = {
				id = "ftue_manifest",
				speakerId = "npc_captain_cole",
				text = "Cutthroats lifted our <i>Sealed Tarot Manifest</i> off the coal pier.{p=0.35} Recover it, then pin <font color='#D4AE52'>#2 Seagull Lighthouse</font> on the Sea Map Board and deliver the parcel to the Order Mentor.",
				cueId = "clockwork_tick_2",
				edges = {
					{ id = "pin_lighthouse", label = "Pin #2 Seagull Lighthouse on my map.", targetNodeId = "lighthouse_pinned", conditionId = "ftue_manifest_ready", serverActionId = "ftue_pin_lighthouse" },
					{ id = "accept_q1", label = "Take the Wharf Alley Sweep bounty.", targetNodeId = "accepted", serverActionId = "accept_sea1_01_q1" },
					{ id = "back_manifest", label = "Back to topics.", targetNodeId = "root" },
					{ id = "exit_manifest", label = "Nevermind", targetNodeId = nil, serverActionId = nil, isExit = true },
				},
			},
			accepted = {
				id = "accepted",
				speakerId = "npc_captain_cole",
				text = "Stamped and logged.{p=0.20} Keep your guard crisp—Inspector Gray doesn't wait for slow blades.",
				cueId = "clockwork_chime_high",
				edges = {
					{ id = "exit_accepted", label = "Leave", targetNodeId = nil, serverActionId = nil, isExit = true },
				},
			},
			lighthouse_pinned = {
				id = "lighthouse_pinned",
				speakerId = "npc_captain_cole",
				text = "Brass pin set.{p=0.25} Follow the lantern bearing to <b>#2 Seagull Lighthouse</b>. Bring <b>5,000 V|</b> when you're ready for your Rank 9 initiation.",
				cueId = "clockwork_chime_low",
				edges = {
					{ id = "exit_pinned", label = "Farewell", targetNodeId = nil, serverActionId = nil, isExit = true },
				},
			},
			rumour = {
				id = "rumour",
				speakerId = "npc_captain_cole",
				text = "Watch the pier brasswork when the tide bell turns.{p=0.35} Three sealed caches sit beneath every harbour—listen to the clock.",
				cueId = "clockwork_pendulum",
				edges = {
					{ id = "rumour_next", label = "Any other secrets?", targetNodeId = "rumour_deep", rumourIslandId = "Sea1_01", rumourBitIndex = 1 },
					{ id = "back_rumour", label = "Back to topics.", targetNodeId = "root" },
					{ id = "exit_rumour", label = "Nevermind", targetNodeId = nil, serverActionId = nil, isExit = true },
				},
			},
			rumour_deep = {
				id = "rumour_deep",
				speakerId = "npc_captain_cole",
				text = "The bell tower remembers what the fog hides.{p=0.30} Claim all three seals before the phenomenon rolls past.",
				cueId = "clockwork_gear_turn",
				edges = {
					{ id = "back_rumour_deep", label = "Back to topics.", targetNodeId = "root" },
					{ id = "exit_rumour_deep", label = "Nevermind", targetNodeId = nil, serverActionId = nil, isExit = true },
				},
			},
		},
	}),

	lighthouse_madam_clara = makeGraph({
		id = "lighthouse_madam_clara",
		npcId = "npc_madam_clara",
		islandId = "Sea1_02",
		entryNodeId = "root",
		speaker = {
			id = "npc_madam_clara",
			name = "Madam Clara",
			role = "PATHWAY SANCTUM KEEPER",
			accentHex = "#D4AE52",
		},
		nodes = {
			root = {
				id = "root",
				speakerId = "npc_madam_clara",
				text = "Salt air clings to your coat.{p=0.35} Inside <font color='#D4AE52'>Seagull Lighthouse</font>, the Council of Six weighs every oath before the phial is poured.",
				cueId = "clockwork_chime_high",
				edges = {
					{ id = "deliver_manifest", label = "Deliver the Sealed Tarot Manifest.", targetNodeId = "manifest_received", conditionId = "ftue_manifest_ready", serverActionId = "ftue_deliver_manifest" },
					{ id = "to_initiation", label = "Ask about Rank 9 Pathway Initiation.", targetNodeId = "initiation_info" },
					{ id = "to_mentors", label = "Consult the Council of Six Mentors.", targetNodeId = "council_overview" },
					{ id = "to_rumour", label = "Hear the causeway rumour.", targetNodeId = "rumour", rumourIslandId = "Sea1_02", rumourBitIndex = 0 },
					{ id = "exit_root", label = "Nevermind", targetNodeId = nil, serverActionId = nil, isExit = true },
				},
			},
			manifest_received = {
				id = "manifest_received",
				speakerId = "npc_madam_clara",
				text = "The wax seal holds.{p=0.30} Captain Cole sent word you parried true at the docks. The Sanctum stands open—when your purse holds <b>5,000 V|</b>, step forward for initiation.",
				cueId = "clockwork_chime_low",
				edges = {
					{ id = "open_init_after", label = "Begin Initiation (5,000 V|).", targetNodeId = "initiated", conditionId = "has_5000_verits", serverActionId = "sanctum_open_initiation" },
					{ id = "back_manifest", label = "Back to topics.", targetNodeId = "root" },
					{ id = "exit_manifest", label = "Leave", targetNodeId = nil, serverActionId = nil, isExit = true },
				},
			},
			initiation_info = {
				id = "initiation_info",
				speakerId = "npc_madam_clara",
				text = "Thirty pathways wait in six orders.{p=0.25} Initiation costs <b>5,000 V|</b>; keep your ledger straight and never rush a rank above your anchor.",
				cueId = "clockwork_tick_1",
				edges = {
					{ id = "open_init", label = "Open the Pathway Sanctum.", targetNodeId = "initiated", conditionId = "has_5000_verits", serverActionId = "sanctum_open_initiation" },
					{ id = "back_init", label = "Back to topics.", targetNodeId = "root" },
					{ id = "exit_init", label = "Nevermind", targetNodeId = nil, serverActionId = nil, isExit = true },
				},
			},
			initiated = {
				id = "initiated",
				speakerId = "npc_madam_clara",
				text = "The astrolabe aligns.{p=0.20} Choose your path inside the Sanctum altar.",
				cueId = "clockwork_latch",
				edges = {
					{ id = "exit_initiated", label = "Close", targetNodeId = nil, serverActionId = nil, isExit = true },
				},
			},
			council_overview = {
				id = "council_overview",
				speakerId = "npc_madam_clara",
				text = "Bulwark, Trickster, Umbral, Sanguine, Cataclysm, and Psionic.{p=0.35} Each alcove upstairs keeps a mentor ready to sharpen your posture.",
				cueId = "clockwork_spring_wind",
				edges = {
					{ id = "take_lh_quest", label = "Ask Keeper Wendel's causeway posting.", targetNodeId = "accepted_lh", serverActionId = "accept_sea1_02_q1" },
					{ id = "back_council", label = "Back to topics.", targetNodeId = "root" },
					{ id = "exit_council", label = "Nevermind", targetNodeId = nil, serverActionId = nil, isExit = true },
				},
			},
			accepted_lh = {
				id = "accepted_lh",
				speakerId = "npc_madam_clara",
				text = "Causeway Reef-Clubbers gather by the south arch.{p=0.20} Clear them and Warden Marrow will take notice.",
				cueId = "clockwork_tick_2",
				edges = {
					{ id = "exit_lh", label = "Leave", targetNodeId = nil, serverActionId = nil, isExit = true },
				},
			},
			rumour = {
				id = "rumour",
				speakerId = "npc_madam_clara",
				text = "The lantern glass hums loudest when the sea clock shifts phase.{p=0.35} Three hidden brass locks sleep along the causeway cliff.",
				cueId = "clockwork_pendulum",
				edges = {
					{ id = "back_rumour", label = "Back to topics.", targetNodeId = "root" },
					{ id = "exit_rumour", label = "Nevermind", targetNodeId = nil, serverActionId = nil, isExit = true },
				},
			},
		},
	}),

	lighthouse_keeper_wendel = makeGraph({
		id = "lighthouse_keeper_wendel",
		npcId = "npc_wendel",
		islandId = "Sea1_02",
		entryNodeId = "root",
		speaker = {
			id = "npc_wendel",
			name = "Keeper Wendel",
			role = "CAUSEWAY LIGHT-KEEPER",
			accentHex = "#D4AE52",
		},
		nodes = {
			root = {
				id = "root",
				speakerId = "npc_wendel",
				text = "Mind the wet flagstones.{p=0.25} Reef-Clubbers have been fouling the oil winches since last bell.",
				cueId = "clockwork_tick_2",
				edges = {
					{ id = "accept_q1", label = "I'll clear the Reef-Clubbers.", targetNodeId = "accepted", serverActionId = "accept_sea1_02_q1" },
					{ id = "to_rumour", label = "Any tide-glass rumours?", targetNodeId = "rumour", rumourIslandId = "Sea1_02", rumourBitIndex = 1 },
					{ id = "exit_root", label = "Nevermind", targetNodeId = nil, serverActionId = nil, isExit = true },
				},
			},
			accepted = {
				id = "accepted",
				speakerId = "npc_wendel",
				text = "Good hunting.{p=0.20} Return before the wick runs dry.",
				cueId = "clockwork_latch",
				edges = {
					{ id = "exit_accepted", label = "Leave", targetNodeId = nil, serverActionId = nil, isExit = true },
				},
			},
			rumour = {
				id = "rumour",
				speakerId = "npc_wendel",
				text = "When the prism swings past midnight, listen for the hollow stone under the beacon stairs.",
				cueId = "clockwork_pendulum",
				edges = {
					{ id = "back_rumour", label = "Back to topics.", targetNodeId = "root" },
					{ id = "exit_rumour", label = "Nevermind", targetNodeId = nil, serverActionId = nil, isExit = true },
				},
			},
		},
	}),

	sanctuary_guide_claraythe = makeGraph({
		id = "sanctuary_guide_claraythe",
		npcId = "npc_forsythe",
		islandId = "Sea1_00",
		entryNodeId = "root",
		speaker = {
			id = "npc_forsythe",
			name = "Grand Chronicler Claraythe",
			role = "FIRST-SEA HUB CHRONICLER",
			accentHex = "#D8B86C",
		},
		nodes = {
			root = {
				id = "root",
				speakerId = "npc_forsythe",
				text = "Welcome to the <font color='#D8B86C'>Sanctuary of the Tarot</font>.{p=0.35} Twenty-one permanent shores and six vaulted phenomena turn on the great brass clock.",
				cueId = "clockwork_chime_high",
				edges = {
					{ id = "to_codex", label = "Inspect the Discovery Codex.", targetNodeId = "codex_opened", serverActionId = "open_codex" },
					{ id = "to_map", label = "Where should I sail first?", targetNodeId = "map_guide" },
					{ id = "to_rumour", label = "Share a Sanctuary rumour.", targetNodeId = "rumour", rumourIslandId = "Sea1_01", rumourBitIndex = 2 },
					{ id = "exit_root", label = "Nevermind", targetNodeId = nil, serverActionId = nil, isExit = true },
				},
			},
			codex_opened = {
				id = "codex_opened",
				speakerId = "npc_forsythe",
				text = "Every island, relic, herb, vessel, and title you archive strengthens your luck against the sea.{p=0.25} Milestones wait at 50, 150, 300, and 420 entries—purely horizontal craft, never warping a duel.",
				cueId = "clockwork_tick_1",
				edges = {
					{ id = "back_codex", label = "Back to topics.", targetNodeId = "root" },
					{ id = "exit_codex", label = "Farewell", targetNodeId = nil, serverActionId = nil, isExit = true },
				},
			},
			map_guide = {
				id = "map_guide",
				speakerId = "npc_forsythe",
				text = "Start at <b>#1 North Docks</b> for the parry drill and grapple,{p=0.30} then pin <b>#2 Seagull Lighthouse</b> on the Sea Map Board to awaken your first Pathway.",
				cueId = "clockwork_gear_turn",
				edges = {
					{ id = "back_map", label = "Back to topics.", targetNodeId = "root" },
					{ id = "exit_map", label = "Nevermind", targetNodeId = nil, serverActionId = nil, isExit = true },
				},
			},
			rumour = {
				id = "rumour",
				speakerId = "npc_forsythe",
				text = "The ink in my margin shifts whenever the moon changes face.{p=0.35} Ask harbour keepers about their three seals—every island hides its own triad.",
				cueId = "clockwork_pendulum",
				edges = {
					{ id = "back_rumour", label = "Back to topics.", targetNodeId = "root" },
					{ id = "exit_rumour", label = "Nevermind", targetNodeId = nil, serverActionId = nil, isExit = true },
				},
			},
		},
	}),
}

DialogueDagEngine.GRAPHS = table.freeze(GRAPHS) :: { read [string]: DialogueGraph }

local BY_NPC_ID: { [string]: DialogueGraph } = {}
for _, graph in pairs(GRAPHS) do
	BY_NPC_ID[graph.npcId] = graph
end
DialogueDagEngine.BY_NPC_ID = table.freeze(BY_NPC_ID) :: { read [string]: DialogueGraph }

function DialogueDagEngine.getGraph(graphId: string): DialogueGraph?
	if type(graphId) ~= "string" then return nil end
	return DialogueDagEngine.GRAPHS[graphId]
end

function DialogueDagEngine.getGraphByNpcId(npcId: string): DialogueGraph?
	if type(npcId) ~= "string" then return nil end
	return DialogueDagEngine.BY_NPC_ID[npcId]
end

return DialogueDagEngine
