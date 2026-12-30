--!strict
-- 3-Phase Synchronized Grab & Boss Cutscene Protocol (Server)
-- Phases: Windup -> Action -> Recovery
-- Enforces CutsceneToolLock = true, CutsceneStagePart anchor,
-- 85% PvP / 100% PvE external damage reduction, and deterministic Trove teardown
-- on Died, AncestryChanged, PlayerRemoving, and task.delay safety timeout.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DialogueDagTypes = require(Shared:WaitForChild("DialogueDagTypes"))
local Remotes = require(Shared:WaitForChild("Remotes"))

export type CutscenePhase = DialogueDagTypes.CutscenePhase
export type CutsceneSyncPayload = DialogueDagTypes.CutsceneSyncPayload

export type CutsceneConfig = {
	cutsceneType: "Grab" | "BossIntro" | "Finisher",
	participants: { Player },
	isPvp: boolean,
	originCFrame: CFrame,
	controlPoints: { Vector3 }?,
	durationSec: number?,
}

type TroveTask = (() -> ()) | RBXScriptConnection | Instance

type LocalTrove = {
	tasks: { TroveTask },
	destroyed: boolean,
	add: (self: LocalTrove, item: TroveTask) -> TroveTask,
	destroy: (self: LocalTrove) -> (),
}

type ActiveCutscene = {
	sessionId: string,
	cutsceneType: "Grab" | "BossIntro" | "Finisher",
	phase: CutscenePhase,
	participants: { Player },
	isPvp: boolean,
	externalDrPct: number,
	stagePart: Part?,
	durationSec: number,
	startedAt: number,
	trove: LocalTrove,
}

local SynchronizedCutsceneService = {}

SynchronizedCutsceneService.TOOL_LOCK_ATTR = "CutsceneToolLock"
SynchronizedCutsceneService.EXTERNAL_DR_ATTR = "CutsceneExternalDR"
SynchronizedCutsceneService.SHIELD_ACTIVE_ATTR = "CutsceneShieldActive"
SynchronizedCutsceneService.STAGE_PART_NAME = "CutsceneStagePart"
SynchronizedCutsceneService.EXTERNAL_DR_PVP = 0.85
SynchronizedCutsceneService.EXTERNAL_DR_PVE = 1.00

local CUTSCENE_SYNC_EVENT = "CutsceneSync"
local DEFAULT_DURATION_SEC = 4.0
local MAX_DURATION_SEC = 10.0

local activeBySession: { [string]: ActiveCutscene } = {}
local sessionByUserId: { [number]: string } = {}
local initialized = false

local function newTrove(): LocalTrove
	local t: LocalTrove = {
		tasks = {},
		destroyed = false,
		add = function(self: LocalTrove, item: TroveTask): TroveTask
			if self.destroyed then
				if typeof(item) == "RBXScriptConnection" then
					item:Disconnect()
				elseif typeof(item) == "Instance" then
					item:Destroy()
				elseif type(item) == "function" then
					pcall(item)
				end
				return item
			end
			table.insert(self.tasks, item)
			return item
		end,
		destroy = function(self: LocalTrove)
			if self.destroyed then return end
			self.destroyed = true
			for i = #self.tasks, 1, -1 do
				local item = self.tasks[i]
				self.tasks[i] = nil
				if typeof(item) == "RBXScriptConnection" then
					item:Disconnect()
				elseif typeof(item) == "Instance" then
					item:Destroy()
				elseif type(item) == "function" then
					pcall(item)
				end
			end
		end,
	}
	return t
end

local function getSyncEvent(): RemoteEvent return Remotes.getEvent(CUTSCENE_SYNC_EVENT) end

local function applyPlayerCutsceneAttrs(player: Player, locked: boolean, externalDr: number)
	player:SetAttribute(SynchronizedCutsceneService.TOOL_LOCK_ATTR, locked)
	player:SetAttribute(SynchronizedCutsceneService.EXTERNAL_DR_ATTR, externalDr)
	player:SetAttribute(SynchronizedCutsceneService.SHIELD_ACTIVE_ATTR, locked)
	local char = player.Character
	if char then
		char:SetAttribute(SynchronizedCutsceneService.TOOL_LOCK_ATTR, locked)
		char:SetAttribute(SynchronizedCutsceneService.EXTERNAL_DR_ATTR, externalDr)
		char:SetAttribute(SynchronizedCutsceneService.SHIELD_ACTIVE_ATTR, locked)
	end
end

function SynchronizedCutsceneService.isPlayerLocked(player: Player): boolean return sessionByUserId[player.UserId] ~= nil or player:GetAttribute(SynchronizedCutsceneService.TOOL_LOCK_ATTR) == true end

function SynchronizedCutsceneService.getExternalDamageMultiplier(target: Player | Model): number
	local dr = target:GetAttribute(SynchronizedCutsceneService.EXTERNAL_DR_ATTR)
	if type(dr) == "number" and dr > 0 then return math.clamp(1.0 - dr, 0.0, 1.0) end
	return 1.0
end

local function broadcastToParticipants(participants: { Player }, payload: CutsceneSyncPayload)
	local ev = getSyncEvent()
	for _, player in ipairs(participants) do
		if player.Parent == Players then ev:FireClient(player, payload) end
	end
end

function SynchronizedCutsceneService.endCutscene(sessionId: string, reason: string?): boolean
	local active = activeBySession[sessionId]
	if not active then return false end
	activeBySession[sessionId] = nil

	for _, player in ipairs(active.participants) do
		if sessionByUserId[player.UserId] == sessionId then sessionByUserId[player.UserId] = nil end
		if player.Parent == Players then applyPlayerCutsceneAttrs(player, false, 0) end
	end

	broadcastToParticipants(active.participants, {
		kind = "End",
		sessionId = sessionId,
		phase = "Recovery",
		externalDrPct = 0,
		shieldActive = false,
		reason = reason or "COMPLETE",
	})

	active.trove:destroy()
	return true
end

function SynchronizedCutsceneService.advancePhase(sessionId: string, nextPhase: CutscenePhase): boolean
	local active = activeBySession[sessionId]
	if not active then return false end
	active.phase = nextPhase
	broadcastToParticipants(active.participants, {
		kind = "Phase",
		sessionId = sessionId,
		phase = nextPhase,
		externalDrPct = active.externalDrPct,
		shieldActive = true,
	})
	return true
end

function SynchronizedCutsceneService.startCutscene(config: CutsceneConfig): (boolean, string)
	if #config.participants == 0 then return false, "NO_PARTICIPANTS" end

	for _, player in ipairs(config.participants) do
		if sessionByUserId[player.UserId] ~= nil then return false, "PARTICIPANT_BUSY" end
	end

	local sessionId = HttpService:GenerateGUID(false)
	local duration = math.clamp(config.durationSec or DEFAULT_DURATION_SEC, 0.5, MAX_DURATION_SEC)
	local externalDr = if config.isPvp then SynchronizedCutsceneService.EXTERNAL_DR_PVP else SynchronizedCutsceneService.EXTERNAL_DR_PVE

	local trove = newTrove()

	-- Ephemeral invisible stage anchor
	local stagePart = Instance.new("Part")
	stagePart.Name = SynchronizedCutsceneService.STAGE_PART_NAME
	stagePart.Size = Vector3.new(1, 1, 1)
	stagePart.Anchored = true
	stagePart.CanCollide = false
	stagePart.CanTouch = false
	stagePart.CanQuery = false
	stagePart.Transparency = 1
	stagePart.CFrame = config.originCFrame
	stagePart.Parent = Workspace
	trove:add(stagePart)

	local active: ActiveCutscene = {
		sessionId = sessionId,
		cutsceneType = config.cutsceneType,
		phase = "Windup",
		participants = table.clone(config.participants),
		isPvp = config.isPvp,
		externalDrPct = externalDr,
		stagePart = stagePart,
		durationSec = duration,
		startedAt = os.clock(),
		trove = trove,
	}

	activeBySession[sessionId] = active

	for _, player in ipairs(active.participants) do
		sessionByUserId[player.UserId] = sessionId
		applyPlayerCutsceneAttrs(player, true, externalDr)

		local char = player.Character
		if char then
			local hum = char:FindFirstChildOfClass("Humanoid")
			if hum then trove:add(hum.Died:Connect(function() SynchronizedCutsceneService.endCutscene(sessionId, "HUMANOID_DIED") end)) end
			trove:add(char.AncestryChanged:Connect(function(_, newParent)
				if newParent == nil then SynchronizedCutsceneService.endCutscene(sessionId, "CHARACTER_REMOVED") end
			end))
		end
	end

	trove:add(Players.PlayerRemoving:Connect(function(removingPlayer: Player)
		if sessionByUserId[removingPlayer.UserId] == sessionId then SynchronizedCutsceneService.endCutscene(sessionId, "PLAYER_REMOVING") end
	end))

	broadcastToParticipants(active.participants, {
		kind = "Begin",
		sessionId = sessionId,
		phase = "Windup",
		cutsceneType = config.cutsceneType,
		durationSec = duration,
		stagePartName = stagePart.Name,
		originCFrame = config.originCFrame,
		controlPoints = config.controlPoints,
		externalDrPct = externalDr,
		shieldActive = true,
	})

	-- Deterministic phase & safety teardown via task.delay
	local cancelled = false
	trove:add(function() cancelled = true end)

	task.delay(duration * 0.25, function()
		if not cancelled and activeBySession[sessionId] ~= nil then SynchronizedCutsceneService.advancePhase(sessionId, "Action") end
	end)
	task.delay(duration * 0.80, function()
		if not cancelled and activeBySession[sessionId] ~= nil then SynchronizedCutsceneService.advancePhase(sessionId, "Recovery") end
	end)
	task.delay(duration + 0.5, function()
		if not cancelled and activeBySession[sessionId] ~= nil then SynchronizedCutsceneService.endCutscene(sessionId, "TIMEOUT") end
	end)

	return true, sessionId
end

function SynchronizedCutsceneService.init()
	if initialized then return end
	initialized = true
	Remotes.getEvent(CUTSCENE_SYNC_EVENT)
end

return SynchronizedCutsceneService
