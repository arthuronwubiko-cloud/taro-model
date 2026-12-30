--!strict
-- Server-Authoritative Dialogue DAG Session Service.
--   * Tracks (graphId, currentNodeId) strictly per player on the server
--   * Validates edge adjacency & conditionId inside RemoteSanitizer.withPlayerTxLock
--     BEFORE firing any serverActionId
--   * Guarantees decline/exit edges ("Nevermind") close with serverActionId = nil
--   * Injects deterministic PhenomenaClockService-keyed NPC Rumour hints
--   * Cleans up sessions on PlayerRemoving

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DialogueDagTypes = require(Shared:WaitForChild("DialogueDagTypes"))
local DialogueDagEngine = require(Shared:WaitForChild("DialogueDagEngine"))

export type DialogueGraph = DialogueDagTypes.DialogueGraph
export type DialogueEdge = DialogueDagTypes.DialogueEdge
export type DialogueSessionState = DialogueDagTypes.DialogueSessionState
export type DialogueViewPayload = DialogueDagTypes.DialogueViewPayload
export type ConditionFn = DialogueDagTypes.ConditionFn
export type ActionFn = DialogueDagTypes.ActionFn

export type Deps = {
	players: any?,
	remotes: any?,
	remoteSanitizer: any?,
	playerDataService: any?,
	questService: any?,
	phenomenaClockService: any?,
	clockFn: (() -> number)?,
}

local DialogueService = {}

local initialized = false
local depsPlayers: any = Players
local depsRemotes: any = nil
local depsSanitizer: any = nil
local depsPds: any = nil
local depsQuest: any = nil
local depsClockSvc: any = nil
local clockFn: () -> number = os.clock

local activeSessions: { [number]: DialogueSessionState } = {}
local customConditions: { [string]: ConditionFn } = {}
local customActions: { [string]: ActionFn } = {}
local playerRemovingConn: RBXScriptConnection? = nil
local actionRemoteConn: RBXScriptConnection? = nil

local function safeRequireChild(parent: Instance?, childName: string): any
	if not parent then return nil end
	local mod = parent:FindFirstChild(childName)
	if not mod then return nil end
	local ok, loaded = pcall(require, mod)
	if ok then return loaded end
	return nil
end

local function resolveDefaultDeps()
	local serverFolder = if script and script.Parent then script.Parent else nil
	if not depsRemotes then depsRemotes = safeRequireChild(Shared, "Remotes") end
	if not depsSanitizer then depsSanitizer = safeRequireChild(Shared, "RemoteSanitizer") end
	if not depsPds then depsPds = safeRequireChild(serverFolder, "PlayerDataService") end
	if not depsQuest then depsQuest = safeRequireChild(serverFolder, "QuestService") end
	if not depsClockSvc then depsClockSvc = safeRequireChild(serverFolder, "PhenomenaClockService") end
end

local function getSessionProfile(player: any): any?
	if not depsPds or type(depsPds.getSession) ~= "function" then return nil end
	local ok, sess = pcall(depsPds.getSession, player)
	if ok and sess and sess.profile then return sess.profile end
	return nil
end

local function fireDialogueSync(player: any, payload: DialogueViewPayload)
	if not depsRemotes then depsRemotes = safeRequireChild(Shared, "Remotes") end
	if not depsRemotes or type(depsRemotes.getEvent) ~= "function" then return end
	-- "DialogueSync" is declared in Remotes.EVENT_NAMES; retrieve it via getEvent.
	local ok, ev = pcall(depsRemotes.getEvent, "DialogueSync")
	if ok and ev and player then pcall(function() ev:FireClient(player, payload) end) end
end

local function fireOpenStation(player: any, stationKind: string, meta: { [string]: any }?)
	if not depsRemotes or type(depsRemotes.getEvent) ~= "function" then return end
	local ok, ev = pcall(depsRemotes.getEvent, "OpenStation")
	if ok and ev and player then pcall(function() ev:FireClient(player, stationKind, meta or {}) end) end
end

local function resolveRumourForEdge(edge: DialogueEdge): string?
	if not edge.rumourIslandId then return nil end
	local qSvc: any = depsQuest
	if qSvc and type(qSvc.getNpcSecretRumour) == "function" then
		local ok, hint = pcall(qSvc.getNpcSecretRumour, edge.rumourIslandId, edge.rumourBitIndex)
		if ok and type(hint) == "string" and hint ~= "" then return hint :: string end
	end
	local qAtlas: any = safeRequireChild(Shared, "QuestGiverAtlas")
	if qAtlas and type(qAtlas.getIslandSecretHintForPhase) == "function" then
		local isNight = false
		local isFullMoon = false
		local phenomId: string? = nil
		local cSvc: any = depsClockSvc
		if cSvc and type(cSvc.getSnapshot) == "function" then
			local okSnap, snap = pcall(cSvc.getSnapshot)
			if okSnap and snap then
				isNight = snap.isNight == true
				isFullMoon = snap.isFullMoon == true
				phenomId = snap.activePhenomenonId
			end
		end
		local okHint, hint = pcall(qAtlas.getIslandSecretHintForPhase, edge.rumourIslandId, edge.rumourBitIndex or 0, isNight, isFullMoon, phenomId)
		if okHint and type(hint) == "string" and hint ~= "" then return hint :: string end
	end
	return nil
end

local function registerDefaultConditions()
	if customConditions.has_5000_verits == nil then customConditions.has_5000_verits = function(player: any): boolean
		local profile = getSessionProfile(player)
		return profile ~= nil and (tonumber(profile.verits) or 0) >= 5000
	end end
	if customConditions.ftue_manifest_ready == nil then
		customConditions.ftue_manifest_ready = function(player: any): boolean
			local profile = getSessionProfile(player)
			if not profile then return false end
			local ftue = profile.ftueStepsDone
			if type(ftue) == "table" and ftue.manifest_recovered == true then return true end
			return (tonumber(profile.onboardingFunnelStep) or 0) >= 2
		end
	end
	if customConditions.not_has_pathway == nil then customConditions.not_has_pathway = function(player: any): boolean
		local profile = getSessionProfile(player)
		return profile ~= nil and profile.activePathwayId == nil
	end end
	if customConditions.has_active_quest == nil then customConditions.has_active_quest = function(player: any): boolean
		local profile = getSessionProfile(player)
		return profile ~= nil and profile.activeQuest ~= nil
	end end
end

local function registerDefaultActions()
	local function callQuest(methodName: string, ...: any): (boolean, string?)
		local qSvc: any = depsQuest
		if qSvc and type(qSvc[methodName]) == "function" then
			local ok, msg = qSvc[methodName](...)
			return ok == true, tostring(msg or "")
		end
		return false, "QUEST_SERVICE_UNAVAILABLE"
	end
	if customActions.ftue_accept_drill == nil then
		customActions.ftue_accept_drill = function(player: any): (boolean, string?)
			local qSvc: any = depsQuest
			if qSvc and type(qSvc.acceptQuestById) == "function" then return callQuest("acceptQuestById", player, "Sea1_01_Q1", true) end
			return true, "DRILL_READY"
		end
	end
	if customActions.ftue_pin_lighthouse == nil then
		customActions.ftue_pin_lighthouse = function(player: any): (boolean, string?)
			local qSvc: any = depsQuest
			if qSvc and type(qSvc.recordFtueAction) == "function" then return callQuest("recordFtueAction", player, "lighthouse_pinned") end
			return true, "LIGHTHOUSE_PINNED"
		end
	end
	if customActions.ftue_deliver_manifest == nil then
		customActions.ftue_deliver_manifest = function(player: any): (boolean, string?)
			local qSvc: any = depsQuest
			if qSvc and type(qSvc.recordFtueAction) == "function" then return callQuest("recordFtueAction", player, "manifest_delivered") end
			return true, "MANIFEST_DELIVERED"
		end
	end
	if customActions.accept_sea1_01_q1 == nil then customActions.accept_sea1_01_q1 = function(player: any): (boolean, string?) return callQuest("acceptQuestById", player, "Sea1_01_Q1", false) end end
	if customActions.accept_sea1_02_q1 == nil then customActions.accept_sea1_02_q1 = function(player: any): (boolean, string?) return callQuest("acceptQuestById", player, "Sea1_02_Q1", false) end end
	if customActions.sanctum_open_initiation == nil then
		customActions.sanctum_open_initiation = function(player: any): (boolean, string?)
			fireOpenStation(player, "PathwaySanctum", { islandIndex = 2 })
			return true, "OPENED_SANCTUM"
		end
	end
	if customActions.open_codex == nil then customActions.open_codex = function(player: any): (boolean, string?)
		fireOpenStation(player, "DiscoveryCodex", {})
		return true, "OPENED_CODEX"
	end end
end

local function evaluateCondition(player: any, conditionId: string): boolean
	local fn = customConditions[conditionId]
	if not fn then return false end
	local ok, res = pcall(fn, player, nil)
	return ok and res == true
end

function DialogueService.registerCondition(conditionId: string, fn: ConditionFn)
	if type(conditionId) == "string" and conditionId ~= "" and type(fn) == "function" then customConditions[conditionId] = fn end
end

function DialogueService.registerAction(actionId: string, fn: ActionFn)
	if type(actionId) == "string" and actionId ~= "" and type(fn) == "function" then customActions[actionId] = fn end
end

function DialogueService.getSession(player: any): DialogueSessionState?
	if not player or type(player.UserId) ~= "number" then return nil end
	return activeSessions[player.UserId]
end

function DialogueService.cleanupPlayer(playerOrUserId: any)
	local uid: number? = if type(playerOrUserId) == "number" then playerOrUserId elseif playerOrUserId and type(playerOrUserId.UserId) == "number" then playerOrUserId.UserId else nil
	if uid == nil then return end
	activeSessions[uid] = nil
	if depsSanitizer and type(depsSanitizer.clearPlayer) == "function" then pcall(depsSanitizer.clearPlayer, uid) end
end

function DialogueService.closeDialogue(player: any, reason: string?): boolean
	if not player or type(player.UserId) ~= "number" then return false end
	local uid = player.UserId
	local prev = activeSessions[uid]
	activeSessions[uid] = nil
	if prev then
		local graph = DialogueDagEngine.getGraph(prev.graphId)
		if graph then
			local payload: DialogueViewPayload = {
				graphId = graph.id,
				nodeId = prev.currentNodeId,
				speaker = {
					id = graph.speaker.id,
					name = graph.speaker.name,
					role = graph.speaker.role,
					accentHex = graph.speaker.accentHex,
				},
				text = "",
				edges = {},
				isClosed = true,
				actionResult = reason or "CLOSED",
			}
			fireDialogueSync(player, payload)
		end
	end
	return true
end

function DialogueService.startDialogue(player: any, graphId: string): (boolean, DialogueViewPayload | string)
	if not player or type(player.UserId) ~= "number" then return false, "INVALID_PLAYER" end
	if type(graphId) ~= "string" then return false, "INVALID_GRAPH_ID" end
	local graph = DialogueDagEngine.getGraph(graphId) or DialogueDagEngine.getGraphByNpcId(graphId)
	if not graph then return false, "UNKNOWN_GRAPH" end

	local uid = player.UserId
	local session: DialogueSessionState = {
		graphId = graph.id,
		currentNodeId = graph.entryNodeId,
		startedAt = clockFn(),
		visitedNodes = { [graph.entryNodeId] = true },
	}
	activeSessions[uid] = session

	local view = DialogueDagEngine.buildView(graph, graph.entryNodeId, function(cid: string): boolean return evaluateCondition(player, cid) end)
	if not view then
		activeSessions[uid] = nil
		return false, "INVALID_ENTRY_NODE"
	end
	fireDialogueSync(player, view)
	return true, view
end

local function callIfFn(fn: any, ...: any): (boolean, ...any)
	if type(fn) ~= "function" then return false end
	return pcall(fn, ...)
end

local function withTxLock(userId: number, txName: string, fn: () -> (boolean, any)): (boolean, any)
	local san: any = depsSanitizer
	local lockFn: any = if san then san.withPlayerTxLock else nil
	if type(lockFn) == "function" then
		local callOk, lockOk, resOk, resVal = callIfFn(lockFn, userId, txName, fn)
		if not callOk then return false, tostring(lockOk or "TX_LOCK_ERROR") end
		if not lockOk then return false, tostring(resOk or "TX_LOCK_BUSY") end
		return resOk == true, resVal
	end
	return fn()
end

function DialogueService.selectEdge(player: any, rawEdgeId: string): (boolean, DialogueViewPayload | string)
	if not player or type(player.UserId) ~= "number" then return false, "INVALID_PLAYER" end
	local uid = player.UserId

	local edgeId: string? = rawEdgeId
	if depsSanitizer then
		local san: any = depsSanitizer
		local rateFn: any = san.checkRateLimit
		local cleanFn: any = san.cleanString
		if type(rateFn) == "function" then
			local okR, allowed = callIfFn(rateFn, "DialogueAction", uid, 10, 1.0)
			if not okR or not allowed then return false, "RATE_LIMITED" end
		end
		if type(cleanFn) == "function" then
			local okC, cleaned = callIfFn(cleanFn, rawEdgeId, 64)
			edgeId = if okC and type(cleaned) == "string" then cleaned else nil
		end
	end
	if not edgeId or edgeId == "" then return false, "INVALID_EDGE_ID" end

	return withTxLock(uid, "DialogueSelectEdge", function(): (boolean, any)
		local session = activeSessions[uid]
		if not session then return false, "NO_ACTIVE_SESSION" end
		local graph = DialogueDagEngine.getGraph(session.graphId)
		if not graph then
			activeSessions[uid] = nil
			return false, "GRAPH_NOT_FOUND"
		end

		local resolution = DialogueDagEngine.resolveEdge(graph, session.currentNodeId, edgeId :: string, function(cid: string): boolean return evaluateCondition(player, cid) end)
		if not resolution.ok then return false, resolution.reason or "EDGE_REJECTED" end

		local resolvedEdge = resolution.edge
		if not resolvedEdge then return false, "EDGE_MISSING" end

		local actionResult: string? = nil
		local firedActionId: string? = nil
		-- Strict safety: only fire serverActionId AFTER adjacency + condition validation,
		-- and NEVER on decline/exit edges (engine already guarantees nil there).
		if not resolution.isClosed and resolution.serverActionId ~= nil then
			firedActionId = resolution.serverActionId
			local actionFn = customActions[resolution.serverActionId]
			if actionFn then
				local okCall, okRes, msg = pcall(actionFn, player, resolvedEdge, nil)
				if not okCall then
					actionResult = "ACTION_ERROR"
				elseif okRes == false then
					return false, tostring(msg or "ACTION_DENIED")
				else
					actionResult = if type(msg) == "string" then msg else "OK"
				end
			else
				actionResult = "ACTION_UNREGISTERED"
			end
		end

		if resolution.isClosed or resolution.nextNodeId == nil then
			activeSessions[uid] = nil
			local closePayload: DialogueViewPayload = {
				graphId = graph.id,
				nodeId = session.currentNodeId,
				speaker = {
					id = graph.speaker.id,
					name = graph.speaker.name,
					role = graph.speaker.role,
					accentHex = graph.speaker.accentHex,
				},
				text = "",
				edges = {},
				isClosed = true,
				actionId = firedActionId,
				actionResult = actionResult or resolution.reason or "CLOSED",
			}
			fireDialogueSync(player, closePayload)
			return true, closePayload
		end

		local nextNodeId = resolution.nextNodeId :: string
		session.currentNodeId = nextNodeId
		session.visitedNodes[nextNodeId] = true

		local rumourText = resolveRumourForEdge(resolvedEdge)
		local view = DialogueDagEngine.buildView(graph, nextNodeId, function(cid: string): boolean return evaluateCondition(player, cid) end, rumourText, firedActionId, actionResult)
		if not view then
			activeSessions[uid] = nil
			return false, "NEXT_NODE_MISSING"
		end

		fireDialogueSync(player, view)
		return true, view
	end)
end

local function handleRemoteAction(player: any, payload: any)
	if not player or type(payload) ~= "table" then return end
	local san: any = depsSanitizer
	local safeTblFn: any = if san then san.assertSafeTable else nil
	local cleanFn: any = if san then san.cleanString else nil
	if type(safeTblFn) == "function" then
		local okT, safe = callIfFn(safeTblFn, payload, 2, 8)
		if not okT or not safe then return end
	end
	local rawAction = payload.action
	local action: string? = if type(rawAction) == "string" then rawAction else nil
	if type(cleanFn) == "function" then
		local okA, cleanedA = callIfFn(cleanFn, rawAction, 24)
		action = if okA and type(cleanedA) == "string" then cleanedA else nil
	end
	if action == "Start" then
		local gId: string? = if type(payload.graphId) == "string" then payload.graphId else nil
		if type(cleanFn) == "function" then
			local okG, cleanedG = callIfFn(cleanFn, payload.graphId, 64)
			gId = if okG and type(cleanedG) == "string" then cleanedG else nil
		end
		if gId then DialogueService.startDialogue(player, gId) end
	elseif action == "SelectEdge" then
		local eId = payload.edgeId
		if type(eId) == "string" then DialogueService.selectEdge(player, eId) end
	elseif action == "Close" then
		DialogueService.closeDialogue(player, "CLIENT_CLOSE")
	end
end

function DialogueService.init(deps: Deps?)
	if deps then
		if deps.players ~= nil then depsPlayers = deps.players end
		if deps.remotes ~= nil then depsRemotes = deps.remotes end
		if deps.remoteSanitizer ~= nil then depsSanitizer = deps.remoteSanitizer end
		if deps.playerDataService ~= nil then depsPds = deps.playerDataService end
		if deps.questService ~= nil then depsQuest = deps.questService end
		if deps.phenomenaClockService ~= nil then depsClockSvc = deps.phenomenaClockService end
		if deps.clockFn ~= nil then clockFn = deps.clockFn end
	end
	resolveDefaultDeps()
	registerDefaultConditions()
	registerDefaultActions()

	if not initialized then
		initialized = true
		if depsPlayers and depsPlayers.PlayerRemoving and type(depsPlayers.PlayerRemoving.Connect) == "function" then
			playerRemovingConn = depsPlayers.PlayerRemoving:Connect(function(leaving: any) DialogueService.cleanupPlayer(leaving) end)
		end
		if depsRemotes and type(depsRemotes.getEvent) == "function" then
			local ok, ev = pcall(depsRemotes.getEvent, "DialogueAction")
			if ok and ev and ev.OnServerEvent then actionRemoteConn = ev.OnServerEvent:Connect(handleRemoteAction) end
		end
	end

	local _ = playerRemovingConn
	local _ = actionRemoteConn
end

return DialogueService
