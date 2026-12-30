--!strict
-- Immutable Dialogue DAG type definitions (LuauSolverV2 strict read-only records).
-- Leaf module: zero internal requires.

export type DialogueSpeaker = {
	read id: string,
	read name: string,
	read role: string,
	read accentHex: string?,
}

export type DialogueEdge = {
	read id: string,
	read label: string,
	read targetNodeId: string?,
	read conditionId: string?,
	read serverActionId: string?,
	read isExit: boolean?,
	read rumourIslandId: string?,
	read rumourBitIndex: number?,
}

export type DialogueNode = {
	read id: string,
	read speakerId: string,
	read text: string,
	read cueId: string?,
	read edges: { read DialogueEdge },
}

export type DialogueGraph = {
	read id: string,
	read npcId: string,
	read islandId: string,
	read entryNodeId: string,
	read speaker: DialogueSpeaker,
	read nodes: { read [string]: DialogueNode },
}

export type DialogueSessionState = {
	graphId: string,
	currentNodeId: string,
	startedAt: number,
	visitedNodes: { [string]: boolean },
}

export type DialogueViewEdge = {
	id: string,
	label: string,
	isExit: boolean,
}

export type DialogueViewPayload = {
	graphId: string,
	nodeId: string,
	speaker: {
		id: string,
		name: string,
		role: string,
		accentHex: string?,
	},
	text: string,
	cueId: string?,
	rumourText: string?,
	edges: { DialogueViewEdge },
	isClosed: boolean,
	actionId: string?,
	actionResult: string?,
}

export type EdgeResolution = {
	ok: boolean,
	reason: string?,
	edge: DialogueEdge?,
	nextNodeId: string?,
	serverActionId: string?,
	isClosed: boolean,
}

export type ConditionFn = (player: any, context: any?) -> boolean
export type ActionFn = (player: any, edge: DialogueEdge, context: any?) -> (boolean, string?)

local DialogueDagTypes = {}

DialogueDagTypes.DECLINE_LABELS = table.freeze({
	nevermind = true,
	["never mind"] = true,
	leave = true,
	goodbye = true,
	farewell = true,
	close = true,
	["step away"] = true,
	["not now"] = true,
	decline = true,
	exit = true,
	cancel = true,
}) :: { read [string]: boolean }

return DialogueDagTypes
