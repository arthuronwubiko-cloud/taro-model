--!strict
-- Shared type definitions for server-validated Dialogue DAG, client typewriter,
-- and synchronized grab/boss cutscene protocols.
-- Pure leaf module: zero internal requires.

export type DialogueNodeId = string
export type DialogueGraphId = string
export type ServerActionId = string
export type ConditionId = string

export type DialogueEdge = {
	id: string,
	label: string,
	targetNodeId: DialogueNodeId?,
	serverActionId: ServerActionId?,
	conditionId: ConditionId?,
	isExit: boolean?,
}

export type DialogueNode = {
	id: DialogueNodeId,
	speaker: string,
	roleTitle: string?,
	text: string,
	edges: { DialogueEdge },
	audioTickId: string?,
}

export type DialogueGraph = {
	id: DialogueGraphId,
	title: string,
	npcId: string?,
	entryNodeId: DialogueNodeId,
	nodes: { [DialogueNodeId]: DialogueNode },
}

export type DialogueSessionState = {
	graphId: DialogueGraphId,
	currentNodeId: DialogueNodeId,
	npcId: string?,
	openedAt: number,
	turnCount: number,
}

export type DialogueClientChoice = {
	id: string,
	label: string,
	isExit: boolean,
}

export type DialogueSyncKind = "Open" | "Advance" | "Close" | "Error"

export type DialogueSyncPayload = {
	kind: DialogueSyncKind,
	graphId: DialogueGraphId?,
	nodeId: DialogueNodeId?,
	speaker: string?,
	roleTitle: string?,
	text: string?,
	choices: { DialogueClientChoice }?,
	audioTickId: string?,
	reason: string?,
}

export type DialogueActionKind = "Open" | "Choose" | "Close"

export type DialogueActionPayload = {
	action: DialogueActionKind,
	graphId: DialogueGraphId?,
	edgeId: string?,
}

export type DialogueValidationResult = {
	ok: boolean,
	reason: string?,
	isExit: boolean,
	targetNodeId: DialogueNodeId?,
	serverActionId: ServerActionId?,
}

export type CutscenePhase = "Windup" | "Action" | "Recovery"

export type CutsceneSyncPayload = {
	kind: "Begin" | "Phase" | "End",
	sessionId: string,
	phase: CutscenePhase?,
	cutsceneType: "Grab" | "BossIntro" | "Finisher" | nil,
	durationSec: number?,
	stagePartName: string?,
	originCFrame: CFrame?,
	controlPoints: { Vector3 }?,
	externalDrPct: number?,
	shieldActive: boolean?,
	reason: string?,
}

local DialogueDagTypes = {}

return DialogueDagTypes
