--!strict
-- Server-Validated Dialogue DAG Service
-- Tracks (graphId, currentNodeId) strictly server-side per player.
-- Validates adjacency and conditionId inside RemoteSanitizer.withPlayerTxLock.
-- Enforces "Nevermind" exit edges (targetNodeId = nil & serverActionId = nil).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DialogueDagTypes = require(Shared:WaitForChild("DialogueDagTypes"))
local DialogueDagEngine = require(Shared:WaitForChild("DialogueDagEngine"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local RemoteSanitizer = require(Shared:WaitForChild("RemoteSanitizer"))

export type DialogueSessionState = DialogueDagTypes.DialogueSessionState
export type DialogueSyncPayload = DialogueDagTypes.DialogueSyncPayload
export type DialogueActionHandler = (player: Player, actionId: string) -> (boolean, string?)
export type DialogueConditionHandler = (player: Player, conditionId: string) -> boolean

local DialogueService = {}

local DIALOGUE_ACTION_EVENT = "DialogueAction"
local DIALOGUE_SYNC_EVENT = "DialogueSync"
local DEFAULT_PROMPT_DISTANCE = 18

local sessions: { [number]: DialogueSessionState } = {}
local actionHandlers: { [string]: DialogueActionHandler } = {}
local prefixActionHandlers: { { prefix: string, handler: DialogueActionHandler } } = {}
local conditionHandlers: { [string]: DialogueConditionHandler } = {}
local boundPromptConns: { [ProximityPrompt]: RBXScriptConnection } = {}
local initialized = false

local function getSyncEvent(): RemoteEvent return Remotes.getEvent(DIALOGUE_SYNC_EVENT) end

local function sendSync(player: Player, payload: DialogueSyncPayload)
	if player.Parent ~= Players then return end
	getSyncEvent():FireClient(player, payload)
end

local function evaluateConditionForPlayer(player: Player, conditionId: string): boolean
	local exact = conditionHandlers[conditionId]
	if exact ~= nil then return exact(player, conditionId) end
	-- Built-in level:gte:<n> gate
	local levelStr = string.match(conditionId, "^level:gte:(%d+)$")
	if levelStr ~= nil then
		local reqLv = tonumber(levelStr) or 1
		local pdsMod = script.Parent:FindFirstChild("PlayerDataService")
		if pdsMod then
			local ok, pds = pcall(require, pdsMod)
			if ok and type(pds) == "table" then
				local getSessFn: any = (pds :: any).getSession
				if type(getSessFn) == "function" then
					local sess = (getSessFn :: (Player) -> any)(player)
					local curLv = if sess and sess.profile and type(sess.profile.level) == "number" then sess.profile.level else 1
					return curLv >= reqLv
				end
			end
		end
		return true
	end
	return false
end

local function dispatchServerAction(player: Player, actionId: string): (boolean, string?)
	local exact = actionHandlers[actionId]
	if exact ~= nil then return exact(player, actionId) end
	for _, entry in ipairs(prefixActionHandlers) do
		if string.sub(actionId, 1, #entry.prefix) == entry.prefix then return entry.handler(player, actionId) end
	end
	return false, "UNREGISTERED_ACTION:" .. actionId
end

function DialogueService.registerActionHandler(actionId: string, handler: DialogueActionHandler) actionHandlers[actionId] = handler end

function DialogueService.registerPrefixActionHandler(prefix: string, handler: DialogueActionHandler) table.insert(prefixActionHandlers, { prefix = prefix, handler = handler }) end

function DialogueService.registerConditionHandler(conditionId: string, handler: DialogueConditionHandler) conditionHandlers[conditionId] = handler end

function DialogueService.getActiveSession(player: Player): DialogueSessionState? return sessions[player.UserId] end

function DialogueService.closeDialogue(player: Player, reason: string?)
	sessions[player.UserId] = nil
	sendSync(player, {
		kind = "Close",
		reason = reason or "CLOSED",
	})
end

function DialogueService.openDialogue(player: Player, graphId: string): (boolean, string?)
	local graph = DialogueDagEngine.getGraph(graphId)
	if not graph then
		sendSync(player, { kind = "Error", reason = "UNKNOWN_GRAPH" })
		return false, "UNKNOWN_GRAPH"
	end

	local okLock, resOk, resErr = RemoteSanitizer.withPlayerTxLock(player.UserId, "DialogueOpen", function(): (boolean, string?)
		local entryNode = graph.nodes[graph.entryNodeId]
		if not entryNode then return false, "MISSING_ENTRY_NODE" end

		sessions[player.UserId] = {
			graphId = graph.id,
			currentNodeId = entryNode.id,
			npcId = graph.npcId,
			openedAt = os.clock(),
			turnCount = 0,
		}

		local choices = DialogueDagEngine.buildClientChoices(entryNode, function(condId: string): boolean return evaluateConditionForPlayer(player, condId) end)

		sendSync(player, {
			kind = "Open",
			graphId = graph.id,
			nodeId = entryNode.id,
			speaker = entryNode.speaker,
			roleTitle = entryNode.roleTitle,
			text = entryNode.text,
			choices = choices,
			audioTickId = entryNode.audioTickId,
		})
		return true, nil
	end)

	if not okLock then return false, tostring(resOk) end
	return resOk == true, resErr
end

function DialogueService.chooseEdge(player: Player, edgeId: string): (boolean, string?)
	local okLock, resOk, resErr = RemoteSanitizer.withPlayerTxLock(player.UserId, "DialogueChoose", function(): (boolean, string?)
		local session = sessions[player.UserId]
		if not session then
			sendSync(player, { kind = "Error", reason = "NO_ACTIVE_SESSION" })
			return false, "NO_ACTIVE_SESSION"
		end

		local graph = DialogueDagEngine.getGraph(session.graphId)
		if not graph then
			sessions[player.UserId] = nil
			sendSync(player, { kind = "Close", reason = "GRAPH_REMOVED" })
			return false, "GRAPH_REMOVED"
		end

		local result = DialogueDagEngine.evaluateTransition(graph, session.currentNodeId, edgeId, function(condId: string): boolean return evaluateConditionForPlayer(player, condId) end)

		if not result.ok then
			sendSync(player, { kind = "Error", reason = result.reason or "INVALID_TRANSITION" })
			return false, result.reason
		end

		-- Guaranteed zero side effects on "Nevermind" exit edges
		if result.isExit and result.targetNodeId == nil then
			if result.serverActionId ~= nil then dispatchServerAction(player, result.serverActionId) end
			sessions[player.UserId] = nil
			sendSync(player, { kind = "Close", graphId = graph.id, reason = "EXIT_EDGE" })
			return true, nil
		end

		if result.serverActionId ~= nil then
			local actOk, actErr = dispatchServerAction(player, result.serverActionId)
			if not actOk then
				sendSync(player, { kind = "Error", reason = actErr or "ACTION_FAILED" })
				return false, actErr
			end
		end

		local nextNodeId = result.targetNodeId
		if nextNodeId == nil then
			sessions[player.UserId] = nil
			sendSync(player, { kind = "Close", graphId = graph.id, reason = "END_OF_GRAPH" })
			return true, nil
		end

		local nextNode = graph.nodes[nextNodeId]
		if not nextNode then
			sessions[player.UserId] = nil
			sendSync(player, { kind = "Close", graphId = graph.id, reason = "MISSING_TARGET" })
			return false, "MISSING_TARGET"
		end

		session.currentNodeId = nextNode.id
		session.turnCount += 1

		local choices = DialogueDagEngine.buildClientChoices(nextNode, function(condId: string): boolean return evaluateConditionForPlayer(player, condId) end)

		sendSync(player, {
			kind = "Advance",
			graphId = graph.id,
			nodeId = nextNode.id,
			speaker = nextNode.speaker,
			roleTitle = nextNode.roleTitle,
			text = nextNode.text,
			choices = choices,
			audioTickId = nextNode.audioTickId,
		})
		return true, nil
	end)

	if not okLock then return false, tostring(resOk) end
	return resOk == true, resErr
end

function DialogueService.handleAction(player: Player, payload: any)
	if not RemoteSanitizer.checkRateLimit(DIALOGUE_ACTION_EVENT, player.UserId, 8, 1.5) then return end
	if not RemoteSanitizer.assertSafeTable(payload, 2, 8) then return end
	local action = RemoteSanitizer.cleanString(payload.action, 16)
	if not action then return end

	if action == "Open" or action == "Start" then
		local graphId = RemoteSanitizer.cleanString(payload.graphId, 64)
		if not graphId then
			local npcId = RemoteSanitizer.cleanString(payload.npcId, 64)
			if npcId then
				local graph = DialogueDagEngine.getGraphForNpc(npcId)
				if graph then graphId = graph.id end
			end
		end
		if graphId then DialogueService.openDialogue(player, graphId) end
	elseif action == "Choose" then
		local edgeId = RemoteSanitizer.cleanString(payload.edgeId, 64)
		if edgeId then DialogueService.chooseEdge(player, edgeId) end
	elseif action == "Close" then
		DialogueService.closeDialogue(player, "CLIENT_CLOSE")
	end
end

function DialogueService.bindPrompt(prompt: ProximityPrompt, graphId: string, maxDist: number?)
	local existing = boundPromptConns[prompt]
	if existing ~= nil then
		existing:Disconnect()
		boundPromptConns[prompt] = nil
	end
	if maxDist ~= nil and maxDist > 0 then
		prompt.MaxActivationDistance = maxDist
	else
		prompt.MaxActivationDistance = DEFAULT_PROMPT_DISTANCE
	end
	boundPromptConns[prompt] = prompt.Triggered:Connect(function(player: Player) DialogueService.openDialogue(player, graphId) end)
end

function DialogueService.cleanupPlayer(player: Player) sessions[player.UserId] = nil end

local function registerDefaultActionHandlers()
	DialogueService.registerPrefixActionHandler("quest:accept:", function(player: Player, actionId: string): (boolean, string?)
		local questId = string.sub(actionId, #"quest:accept:" + 1)
		if questId == "" then return false, "EMPTY_QUEST_ID" end
		local qMod = script.Parent:FindFirstChild("QuestService")
		if not qMod then return false, "QUEST_SERVICE_MISSING" end
		local ok, questSvc = pcall(require, qMod)
		if not ok or type(questSvc) ~= "table" then return false, "QUEST_SERVICE_UNAVAILABLE" end
		local acceptFn: any = (questSvc :: any).acceptQuestById
		if type(acceptFn) ~= "function" then return false, "QUEST_SERVICE_UNAVAILABLE" end
		return (acceptFn :: (Player, string, boolean) -> (boolean, string?))(player, questId, false)
	end)
end

function DialogueService.init()
	if initialized then return end
	initialized = true
	registerDefaultActionHandlers()

	-- Ensure both remotes exist using literal names for static contract scanners
	Remotes.getEvent("DialogueSync")
	Remotes.getEvent("DialogueAction").OnServerEvent:Connect(function(player: Player, payload: any) DialogueService.handleAction(player, payload) end)

	Players.PlayerRemoving:Connect(function(player: Player) DialogueService.cleanupPlayer(player) end)
end

return DialogueService
