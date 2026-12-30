--!strict
-- Pillar V Zero-Trust RBAC Administration, Moderation (BanAsync), Cross-Server LiveOps & Immutable Audit Log
-- Acyclic module: requires ONLY Remotes, RemoteSanitizer, TelemetryService, AdminWhitelist. PlayerDataService is injected via init().
-- Zero '/' chat commands for normal players. Moderation banning must be enabled in Studio Explorer Properties.

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local MessagingService = game:GetService("MessagingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))
local RemoteSanitizer = require(Shared:WaitForChild("RemoteSanitizer"))
local TelemetryService = require(script.Parent:WaitForChild("TelemetryService"))
local AdminWhitelist = require(script.Parent:WaitForChild("AdminWhitelist"))

export type RoleName = "None" | "QA" | "GameModerator" | "LeadDev" | "Owner"

export type LiveOpsFlags = {
	xpMult: number,
	veritsMult: number,
	tarotsMult: number,
	masteryMult: number,
	gachaEnabled: boolean,
	tradingEnabled: boolean,
	maintenanceDrainActive: boolean,
	maintenanceMessage: string,
}

export type AuditEntry = {
	id: string,
	timestamp: number,
	actorUserId: number,
	actorRole: RoleName,
	action: string,
	targetUserId: number?,
	detail: string,
}

local ROLE_RANK: { [string]: number } = {
	None = 0,
	QA = 1,
	GameModerator = 2,
	LeadDev = 3,
	Owner = 4,
}

local LIVEOPS_TOPIC = "TarosLiveOps_v1"
local AUDIT_STORE_NAME = "TarosAuditLog_v1"
local MAX_AUDIT_BUFFER = 200
local MAX_DISPLAY_REASON = 400
local MAX_PRIVATE_REASON = 1000

local AdminRBACService = {}

AdminRBACService.RBAC_CONFIG = {
	OWNER_USER_IDS = {} :: { [number]: boolean },
	ROLE_BY_USER_ID = {} :: { [number]: RoleName },
	GROUP_ID = AdminWhitelist.GROUP_ID,
	GROUP_ROLE_THRESHOLDS = {
		Owner = AdminWhitelist.GROUP_ROLE_THRESHOLDS.Owner,
		LeadDev = AdminWhitelist.GROUP_ROLE_THRESHOLDS.LeadDev,
		GameModerator = AdminWhitelist.GROUP_ROLE_THRESHOLDS.GameModerator,
		QA = AdminWhitelist.GROUP_ROLE_THRESHOLDS.QA,
	},
}

for uid, enabled in pairs(AdminWhitelist.OWNER_USER_IDS) do
	if enabled == true then AdminRBACService.RBAC_CONFIG.OWNER_USER_IDS[uid] = true end
end
for uid, enabled in pairs(AdminWhitelist.LEAD_DEV_USER_IDS) do
	if enabled == true and not AdminRBACService.RBAC_CONFIG.ROLE_BY_USER_ID[uid] then AdminRBACService.RBAC_CONFIG.ROLE_BY_USER_ID[uid] = "LeadDev" end
end
for uid, r in pairs(AdminWhitelist.ROLE_BY_USER_ID) do
	if ROLE_RANK[r] ~= nil then AdminRBACService.RBAC_CONFIG.ROLE_BY_USER_ID[uid] = r :: RoleName end
end

local function isUserCreatorType(): boolean
	local okCt, ct = pcall(function() return (game :: any).CreatorType end)
	if not okCt or ct == nil then return true end
	local okEq, eq = pcall(function() return ct == Enum.CreatorType.User end)
	if okEq and eq == true then return true end
	local okGrp, isGrp = pcall(function() return ct == Enum.CreatorType.Group end)
	if okGrp and isGrp == true then return false end
	local okName, name = pcall(function() return ct.Name end)
	if okName and typeof(name) == "string" then return name == "User" end
	if type(ct) == "string" then return ct == "User" end
	return true
end

-- Auto-authorize place creator as Owner when running in a user-owned published universe
if isUserCreatorType() and game.CreatorId > 0 then AdminRBACService.RBAC_CONFIG.OWNER_USER_IDS[game.CreatorId] = true end

local liveOpsFlags: LiveOpsFlags = {
	xpMult = 1.0,
	veritsMult = 1.0,
	tarotsMult = 1.0,
	masteryMult = 1.0,
	gachaEnabled = true,
	tradingEnabled = true,
	maintenanceDrainActive = false,
	maintenanceMessage = "",
}

type DebugHooks = {
	questSet: ((Player, string) -> (boolean, string))?,
	questComplete: ((Player) -> ())?,
	grantPotion: ((Player, string, number) -> (boolean, string))?,
	grantReagents: ((Player, string, number, number) -> (boolean, string))?,
	simulateBossDrop: ((Player, number) -> (boolean, string))?,
	equipShinmei: ((Player, Player) -> (boolean, string))?,
	equipDevPathway: ((Player, Player) -> (boolean, string))?,
	setRank: ((Player, Player, number) -> (boolean, string))?,
	releaseStun: ((Player, Player) -> (boolean, string))?,
	setDevFlags: ((Player, { [string]: any }) -> (boolean, string))?,
	setDevCooldownSim: ((Player, boolean) -> (boolean, string))?,
	getDevStatus: ((Player) -> { [string]: any }?)?,
}

local auditBuffer: { AuditEntry } = {}
local auditStore: DataStore? = nil
local playerDataServiceRef: any = nil
local debugHooksRef: DebugHooks? = nil
local initialized = false

local function initAuditStore()
	local ok, store = pcall(function() return DataStoreService:GetDataStore(AUDIT_STORE_NAME) end)
	if ok then auditStore = store end
end

local function appendAudit(actor: Player?, role: RoleName, action: string, targetUserId: number?, detail: string)
	local entry: AuditEntry = {
		id = HttpService:GenerateGUID(false),
		timestamp = os.time(),
		actorUserId = if actor then actor.UserId else 0,
		actorRole = role,
		action = string.sub(action, 1, 64),
		targetUserId = targetUserId,
		detail = string.sub(detail, 1, 300),
	}
	table.insert(auditBuffer, entry)
	if #auditBuffer > MAX_AUDIT_BUFFER then table.remove(auditBuffer, 1) end

	local ds = auditStore
	if ds then
		task.spawn(function()
			pcall(function()
				local dayKey = "audit_" .. tostring(math.floor(entry.timestamp / 86400))
				ds:UpdateAsync(dayKey, function(old: any)
					local list: { any } = if typeof(old) == "table" then old else {}
					table.insert(list, entry)
					while #list > MAX_AUDIT_BUFFER do
						table.remove(list, 1)
					end
					return list
				end)
			end)
		end)
	end
end

local function clampReason(text: any, maxLen: number, fallback: string): string
	local cleaned = RemoteSanitizer.cleanString(text, maxLen)
	if not cleaned then return fallback end
	local trimmed = string.gsub(cleaned, "^%s*(.-)%s*$", "%1")
	if trimmed == "" then return fallback end
	return trimmed
end

local function isCreatorUserOwner(userId: number): boolean
	if userId <= 0 then return false end
	return isUserCreatorType() and game.CreatorId > 0 and userId == game.CreatorId
end

local function roleOfUserId(userId: number): RoleName
	if userId <= 0 then return "None" end
	if isCreatorUserOwner(userId) then return "Owner" end
	if AdminRBACService.RBAC_CONFIG.OWNER_USER_IDS[userId] == true then return "Owner" end
	local mapped = AdminRBACService.RBAC_CONFIG.ROLE_BY_USER_ID[userId]
	if mapped and ROLE_RANK[mapped] ~= nil then return mapped end
	return "None"
end

local function resolveGroupRole(player: Player, groupId: number): RoleName
	local groupRank: number? = nil
	-- Prefer modern v723 GroupService:GetRolesInGroupAsync(userId)
	local okGs, gs = pcall(function() return game:GetService("GroupService") end)
	if okGs and gs then
		local okRoles, roles = pcall(function() return (gs :: any):GetRolesInGroupAsync(player.UserId) end)
		if okRoles and type(roles) == "table" then
			for _, rawEntry in ipairs(roles) do
				if type(rawEntry) == "table" then
					local entry = rawEntry :: { [string]: any }
					if tonumber(entry.GroupId) == groupId then
						local r = tonumber(entry.Rank)
						if r and (groupRank == nil or r > (groupRank :: number)) then groupRank = r end
					end
				end
			end
		end
	end
	-- Fallback for headless mocks / older engines
	if groupRank == nil then
		local okRank, r = pcall(function() return player:GetRankInGroup(groupId) end)
		if okRank and typeof(r) == "number" then groupRank = r end
	end
	if groupRank == nil then return "None" end
	local th = AdminRBACService.RBAC_CONFIG.GROUP_ROLE_THRESHOLDS
	if groupRank >= th.Owner then
		return "Owner"
	elseif groupRank >= th.LeadDev then
		return "LeadDev"
	elseif groupRank >= th.GameModerator then
		return "GameModerator"
	elseif groupRank >= th.QA then
		return "QA"
	end
	return "None"
end

function AdminRBACService.getExplicitRole(player: Player): RoleName
	local bestRole: RoleName = roleOfUserId(player.UserId)
	local bestRank = ROLE_RANK[bestRole] or 0

	local groupId = AdminRBACService.RBAC_CONFIG.GROUP_ID
	if groupId > 0 and player.UserId > 0 then
		local groupRole = resolveGroupRole(player, groupId)
		if (ROLE_RANK[groupRole] or 0) > bestRank then
			bestRole = groupRole
			bestRank = ROLE_RANK[groupRole] or 0
		end
	end
	return bestRole
end

function AdminRBACService.isExplicitAdmin(player: Player): boolean
	local r = AdminRBACService.getExplicitRole(player)
	return (ROLE_RANK[r] or 0) >= ROLE_RANK.LeadDev
end

function AdminRBACService.getRole(player: Player): RoleName
	local bestRole: RoleName = AdminRBACService.getExplicitRole(player)
	local bestRank = ROLE_RANK[bestRole] or 0

	-- Studio-only local solo test fallback (never granted on live servers)
	if bestRank == 0 and AdminWhitelist.STUDIO_LOCAL_OWNER_FALLBACK and RunService:IsStudio() then return "Owner" end
	return bestRole
end

function AdminRBACService.hasRole(player: Player, minRole: RoleName): boolean
	local curRank = ROLE_RANK[AdminRBACService.getRole(player)] or 0
	local reqRank = ROLE_RANK[minRole] or 99
	return curRank >= reqRank
end

function AdminRBACService.isAdmin(player: Player): boolean return AdminRBACService.hasRole(player, "QA") end

function AdminRBACService.getRankWeight(player: Player): number return ROLE_RANK[AdminRBACService.getRole(player)] or 0 end

function AdminRBACService.isAuthorizedDeveloper(player: Player): boolean return AdminRBACService.hasRole(player, "LeadDev") end

function AdminRBACService.isAuthorizedDeveloperUserId(userId: number): boolean
	local r = roleOfUserId(userId)
	return (ROLE_RANK[r] or 0) >= ROLE_RANK.LeadDev
end

-- Profile-safe Server Kick immunity check (protects Universe Creator & equal/higher-rank staff)
function AdminRBACService.canEvictTarget(caster: Player, target: Player): (boolean, string)
	if not AdminRBACService.isAuthorizedDeveloper(caster) then return false, "[RBAC GUARD] Unauthorized Developer action." end
	if caster == target or caster.UserId == target.UserId then return false, "[RBAC GUARD] Cannot evict yourself." end
	if isCreatorUserOwner(target.UserId) then return false, "[RBAC GUARD] Cannot kick Universe Creator or equal/higher-tier Developer." end
	if AdminRBACService.getRankWeight(caster) <= AdminRBACService.getRankWeight(target) then return false, "[RBAC GUARD] Cannot kick Universe Creator or equal/higher-tier Developer." end
	return true, "OK"
end

function AdminRBACService.recordAudit(actor: Player?, role: RoleName, action: string, targetUserId: number?, detail: string) appendAudit(actor, role, action, targetUserId, detail) end

-- Creator/Admin Self-Ban Guard (protects Creator, Owners, and configured/group-ranked staff from accidental/hostile bans)
function AdminRBACService.isProtectedFromBan(targetUserId: number, actor: Player?): boolean
	if not RemoteSanitizer.isFiniteNumber(targetUserId) or targetUserId <= 0 then return true end
	local uid = math.floor(targetUserId)
	if isCreatorUserOwner(uid) then return true end
	if actor and actor.UserId == uid then return true end
	if AdminRBACService.RBAC_CONFIG.OWNER_USER_IDS[uid] == true then return true end
	if AdminRBACService.RBAC_CONFIG.ROLE_BY_USER_ID[uid] ~= nil then return true end
	-- Enforce group-rank hierarchy for in-server staff (prevents GroupMod banning GroupOwner/LeadDev/equal-or-higher)
	local targetPlayer = Players:GetPlayerByUserId(uid)
	if targetPlayer then
		local targetRole = AdminRBACService.getRole(targetPlayer)
		local targetWeight = ROLE_RANK[targetRole] or 0
		if targetWeight > 0 then
			if not actor then return true end
			local actorWeight = AdminRBACService.getRankWeight(actor)
			if actorWeight <= targetWeight or targetRole == "Owner" or targetRole == "LeadDev" then return true end
		end
	end
	return false
end

function AdminRBACService.isProtectedFromActorBan(actor: Player?, targetUserId: number): boolean return AdminRBACService.isProtectedFromBan(targetUserId, actor) end

function AdminRBACService.getLiveOpsFlags(): LiveOpsFlags
	return {
		xpMult = liveOpsFlags.xpMult,
		veritsMult = liveOpsFlags.veritsMult,
		tarotsMult = liveOpsFlags.tarotsMult,
		masteryMult = liveOpsFlags.masteryMult,
		gachaEnabled = liveOpsFlags.gachaEnabled,
		tradingEnabled = liveOpsFlags.tradingEnabled,
		maintenanceDrainActive = liveOpsFlags.maintenanceDrainActive,
		maintenanceMessage = liveOpsFlags.maintenanceMessage,
	}
end

function AdminRBACService.getAuditBuffer(): { AuditEntry }
	local copy: { AuditEntry } = {}
	for i, e in ipairs(auditBuffer) do
		copy[i] = e
	end
	return copy
end

local function broadcastLiveOps()
	local ev = Remotes.getEvent("LiveOpsSync")
	local snap = AdminRBACService.getLiveOpsFlags()
	ev:FireAllClients(snap)
end

local function applyLiveOpsFlagLocal(flagName: string, value: any): boolean
	local flagsAny: any = liveOpsFlags
	if flagName == "xpMult" or flagName == "veritsMult" or flagName == "tarotsMult" or flagName == "masteryMult" then
		if not RemoteSanitizer.isFiniteNumber(value) then return false end
		flagsAny[flagName] = math.clamp(value :: number, 0.5, 5.0)
		return true
	elseif flagName == "gachaEnabled" or flagName == "tradingEnabled" then
		if typeof(value) ~= "boolean" then return false end
		flagsAny[flagName] = value
		return true
	elseif flagName == "maintenanceMessage" then
		if typeof(value) ~= "string" then return false end
		liveOpsFlags.maintenanceMessage = clampReason(value, 180, "")
		return true
	end
	return false
end

local function triggerMaintenanceDrainLocal(message: string)
	local safeMsg = clampReason(message, 180, "SERVER MAINTENANCE DRAIN: Saving all profiles...")
	liveOpsFlags.maintenanceDrainActive = true
	liveOpsFlags.maintenanceMessage = safeMsg
	broadcastLiveOps()
	for _, p in ipairs(Players:GetPlayers()) do
		Remotes.getEvent("ToastMessage"):FireClient(p, {
			text = safeMsg,
			color = Color3.fromRGB(217, 152, 68),
		})
	end
	if playerDataServiceRef and type(playerDataServiceRef.saveAll) == "function" then task.spawn(playerDataServiceRef.saveAll) end
end

local function publishLiveOpsMessage(msg: { [string]: any })
	pcall(function() MessagingService:PublishAsync(LIVEOPS_TOPIC, msg) end)
end

function AdminRBACService.banPlayer(actor: Player?, targetUserId: number, durationSec: number, displayReason: string, privateReason: string, applyDeviceBlock: boolean?): (boolean, string)
	local actorRole: RoleName = if actor then AdminRBACService.getRole(actor) else "Owner"
	if actor and not AdminRBACService.hasRole(actor, "GameModerator") then return false, "Insufficient RBAC role (requires GameModerator+)." end
	if not RemoteSanitizer.isFiniteNumber(targetUserId) then return false, "Invalid target UserId." end
	local uid = math.floor(targetUserId)
	if AdminRBACService.isProtectedFromBan(uid) or AdminRBACService.isProtectedFromActorBan(actor, uid) then
		appendAudit(actor, actorRole, "BanBlockedGuard", uid, "Blocked by Creator/Admin Self-Ban Guard")
		return false, "Blocked by Creator/Admin Self-Ban Guard."
	end
	-- Roblox BanAsync rejects Duration == 0; must be -1 (permanent) or >= 60 seconds
	if not RemoteSanitizer.isFiniteNumber(durationSec) or (durationSec ~= -1 and durationSec < 60) then return false, "Invalid ban duration (must be -1 for permanent or >= 60 seconds)." end

	local safeDisplay = clampReason(displayReason, MAX_DISPLAY_REASON, "Suspended by moderation.")
	local safePrivate = clampReason(privateReason, MAX_PRIVATE_REASON, "No private note provided.")
	local deviceBlock = (applyDeviceBlock ~= false)

	local config = {
		UserIds = { uid },
		ApplyToUniverse = true,
		Duration = math.floor(durationSec),
		DisplayReason = safeDisplay,
		PrivateReason = safePrivate,
		ExcludeAltAccounts = false,
		ApplyDeviceBlock = deviceBlock,
	}

	local playersAny: any = Players
	local ok, err = pcall(function() playersAny:BanAsync(config) end)
	if not ok then
		appendAudit(actor, actorRole, "BanAsyncError", uid, tostring(err))
		return false, "BanAsync failed: " .. tostring(err)
	end

	appendAudit(actor, actorRole, "BanUser", uid, string.format("dur=%d deviceBlock=%s reason=%s", config.Duration, tostring(deviceBlock), safePrivate))
	if actor then TelemetryService.logCustom(actor, "AdminBanAsync", 1) end
	return true, string.format("Banned UserId %d (dur=%ds).", uid, config.Duration)
end

function AdminRBACService.unbanPlayer(actor: Player, targetUserId: number): (boolean, string)
	local actorRole = AdminRBACService.getRole(actor)
	if not AdminRBACService.hasRole(actor, "LeadDev") then return false, "Insufficient RBAC role (requires LeadDev+)." end
	if not RemoteSanitizer.isFiniteNumber(targetUserId) or targetUserId <= 0 then return false, "Invalid target UserId." end
	local uid = math.floor(targetUserId)

	local playersAny: any = Players
	local ok, err = pcall(function()
		playersAny:UnbanAsync({
			UserIds = { uid },
			ApplyToUniverse = true,
		})
	end)
	if not ok then
		appendAudit(actor, actorRole, "UnbanAsyncError", uid, tostring(err))
		return false, "UnbanAsync failed: " .. tostring(err)
	end

	appendAudit(actor, actorRole, "UnbanUser", uid, "Universe unban applied")
	TelemetryService.logCustom(actor, "AdminUnbanAsync", 1)
	return true, string.format("Unbanned UserId %d.", uid)
end

-- Production-server-only API (fails safely in Studio / client contexts)
function AdminRBACService.getBanHistory(actor: Player, targetUserId: number): (boolean, any)
	if not AdminRBACService.hasRole(actor, "GameModerator") then return false, "Insufficient RBAC role (requires GameModerator+)." end
	if not RemoteSanitizer.isFiniteNumber(targetUserId) or targetUserId <= 0 then return false, "Invalid target UserId." end
	local uid = math.floor(targetUserId)
	local playersAny: any = Players
	local ok, pages = pcall(function() return playersAny:GetBanHistoryAsync(uid) end)
	if not ok then return false, "GetBanHistoryAsync unavailable (production servers only): " .. tostring(pages) end
	return true, pages
end

local function notifyAdmin(player: Player, text: string, ok: boolean)
	Remotes.getEvent("ToastMessage"):FireClient(player, {
		text = "[RBAC] " .. text,
		color = if ok then Color3.fromRGB(102, 206, 217) else Color3.fromRGB(217, 108, 108),
	})
end

function AdminRBACService.init(pds: any?)
	if initialized then return end
	initialized = true
	playerDataServiceRef = pds
	initAuditStore()

	if not RunService:IsStudio() and AdminWhitelist.GROUP_ID == 0 and next(AdminWhitelist.OWNER_USER_IDS) == nil then
		warn("[Taros RBAC] Live server booted with GROUP_ID == 0 and empty OWNER_USER_IDS; only game.CreatorId (" .. tostring(game.CreatorId) .. ") is auto-authorized as Owner. Configure AdminWhitelist before scaling staff.")
	end

	pcall(function()
		MessagingService:SubscribeAsync(LIVEOPS_TOPIC, function(envelope: any)
			local data = if typeof(envelope) == "table" then envelope.Data else nil
			if typeof(data) ~= "table" then return end
			if data.kind == "MaintenanceDrain" then
				triggerMaintenanceDrainLocal(data.message)
			elseif data.kind == "SetLiveOpsFlag" and typeof(data.flag) == "string" then
				if applyLiveOpsFlagLocal(data.flag, data.value) then broadcastLiveOps() end
			end
		end)
	end)

	Remotes.getEvent("AdminAction").OnServerEvent:Connect(function(player: Player, payload: any)
		if not RemoteSanitizer.checkRateLimit("AdminAction", player.UserId, 12, 2.0) then return end
		if not RemoteSanitizer.assertSafeTable(payload, 3, 24) then return end
		if not AdminRBACService.hasRole(player, "QA") then
			warn("[Taros RBAC] Rejected unauthorized AdminAction from", player.Name, player.UserId)
			return
		end

		local action = RemoteSanitizer.cleanString(payload.action, 32)
		if not action then return end
		local actorRole = AdminRBACService.getRole(player)

		if action == "GetStatus" then
			local snap = AdminRBACService.getLiveOpsFlags() :: { [string]: any }
			snap.role = actorRole
			snap.auditCount = #auditBuffer
			Remotes.getEvent("LiveOpsSync"):FireClient(player, snap)
		elseif action == "SetLiveOpsFlag" then
			if not AdminRBACService.hasRole(player, "LeadDev") then
				notifyAdmin(player, "Requires LeadDev+ role.", false)
				return
			end
			local flagName = RemoteSanitizer.cleanString(payload.flag, 32)
			if not flagName then
				notifyAdmin(player, "Missing flag name.", false)
				return
			end
			if not applyLiveOpsFlagLocal(flagName, payload.value) then
				notifyAdmin(player, "Invalid flag or value: " .. flagName, false)
				return
			end
			local appliedVal = (liveOpsFlags :: any)[flagName]
			appendAudit(player, actorRole, "SetLiveOpsFlag", nil, flagName .. "=" .. tostring(appliedVal))
			broadcastLiveOps()
			publishLiveOpsMessage({ kind = "SetLiveOpsFlag", flag = flagName, value = appliedVal })
			notifyAdmin(player, string.format("LiveOps %s updated -> %s", flagName, tostring(appliedVal)), true)
		elseif action == "DrainServer" then
			if not AdminRBACService.hasRole(player, "Owner") then
				notifyAdmin(player, "Requires Owner role.", false)
				return
			end
			local msg = clampReason(payload.message, 180, "SERVER MAINTENANCE DRAIN: Saving all profiles...")
			appendAudit(player, actorRole, "DrainServer", nil, msg)
			triggerMaintenanceDrainLocal(msg)
			publishLiveOpsMessage({ kind = "MaintenanceDrain", message = msg })
			notifyAdmin(player, "Maintenance drain broadcast & saveAll triggered.", true)
		elseif action == "BanUser" then
			local ok, msg = AdminRBACService.banPlayer(player, payload.targetUserId, payload.durationSec, payload.displayReason, payload.privateReason, payload.applyDeviceBlock)
			notifyAdmin(player, msg, ok)
		elseif action == "UnbanUser" then
			local ok, msg = AdminRBACService.unbanPlayer(player, payload.targetUserId)
			notifyAdmin(player, msg, ok)
		elseif action == "InspectProfile" then
			local uid = RemoteSanitizer.intRange(payload.targetUserId, 1, 9007199254740991)
			if not uid then
				notifyAdmin(player, "Invalid targetUserId.", false)
				return
			end
			local target = Players:GetPlayerByUserId(uid)
			if not target then
				notifyAdmin(player, "Target player is not in this server.", false)
				return
			end
			local getSessFn: ((Player) -> any)? = if playerDataServiceRef and type(playerDataServiceRef.getSession) == "function" then playerDataServiceRef.getSession else nil
			local sess = if getSessFn then getSessFn(target) else nil
			if not sess then
				notifyAdmin(player, "Target session not loaded.", false)
				return
			end
			local p = sess.profile
			local summary = string.format(
				"%s | Lv.%d | V|=%d | T=%d | Aura=%d | Herb=%s | Pathway=%s",
				target.Name,
				tonumber(p.level) or 1,
				tonumber(p.verits) or 0,
				tonumber(p.tarots) or 0,
				tonumber(p.aura) or 0,
				tostring(p.activeHerbId or "None"),
				tostring(p.activePathwayId or "Unawakened")
			)
			appendAudit(player, actorRole, "InspectProfile", target.UserId, summary)
			notifyAdmin(player, summary, true)
		elseif action == "QuestSet" then
			if not AdminRBACService.hasRole(player, "QA") then
				notifyAdmin(player, "Requires QA+ role.", false)
				return
			end
			local h = debugHooksRef
			local qid = RemoteSanitizer.cleanString(payload.questId, 48)
			if h and h.questSet and qid then
				local uid = RemoteSanitizer.intRange(payload.targetUserId, 1, 9007199254740991)
				local target = if uid then Players:GetPlayerByUserId(uid) else player
				if target then
					local ok, msg = h.questSet(target, qid)
					appendAudit(player, actorRole, "QuestSet", target.UserId, qid)
					notifyAdmin(player, tostring(msg), ok == true)
				end
			end
		elseif action == "QuestComplete" then
			if not AdminRBACService.hasRole(player, "QA") then
				notifyAdmin(player, "Requires QA+ role.", false)
				return
			end
			local h = debugHooksRef
			if h and h.questComplete then
				local uid = RemoteSanitizer.intRange(payload.targetUserId, 1, 9007199254740991)
				local target = if uid then Players:GetPlayerByUserId(uid) else player
				if target then
					h.questComplete(target)
					appendAudit(player, actorRole, "QuestComplete", target.UserId, "forced completion")
					notifyAdmin(player, "Completed active quest for " .. target.Name, true)
				end
			end
		elseif action == "GrantPotion" then
			if not AdminRBACService.hasRole(player, "LeadDev") then
				notifyAdmin(player, "Requires LeadDev+ role.", false)
				return
			end
			local h = debugHooksRef
			local pid = RemoteSanitizer.cleanString(payload.pathwayId, 48)
			local rank = RemoteSanitizer.intRange(payload.rank, 1, 9)
			if h and h.grantPotion and pid and rank then
				local uid = RemoteSanitizer.intRange(payload.targetUserId, 1, 9007199254740991)
				local target = if uid then Players:GetPlayerByUserId(uid) else player
				if target then
					local ok, msg = h.grantPotion(target, pid, rank)
					appendAudit(player, actorRole, "GrantPotion", target.UserId, pid .. "_Rank" .. tostring(rank))
					notifyAdmin(player, tostring(msg), ok == true)
				end
			end
		elseif action == "GrantReagents" then
			if not AdminRBACService.hasRole(player, "LeadDev") then
				notifyAdmin(player, "Requires LeadDev+ role.", false)
				return
			end
			local h = debugHooksRef
			local fam = RemoteSanitizer.cleanString(payload.family, 32)
			local grade = RemoteSanitizer.intRange(payload.grade, 1, 9)
			local count = RemoteSanitizer.intRange(payload.count, 1, 999)
			if h and h.grantReagents and fam and grade and count then
				local uid = RemoteSanitizer.intRange(payload.targetUserId, 1, 9007199254740991)
				local target = if uid then Players:GetPlayerByUserId(uid) else player
				if target then
					local ok, msg = h.grantReagents(target, fam, grade, count)
					appendAudit(player, actorRole, "GrantReagents", target.UserId, fam .. "_G" .. tostring(grade) .. "x" .. tostring(count))
					notifyAdmin(player, tostring(msg), ok == true)
				end
			end
		elseif action == "SimulateBossDrop" then
			if not AdminRBACService.hasRole(player, "QA") then
				notifyAdmin(player, "Requires QA+ role.", false)
				return
			end
			local h = debugHooksRef
			local islIdx = RemoteSanitizer.intRange(payload.islandIndex, 0, 30)
			if h and h.simulateBossDrop and islIdx then
				local uid = RemoteSanitizer.intRange(payload.targetUserId, 1, 9007199254740991)
				local target = if uid then Players:GetPlayerByUserId(uid) else player
				if target then
					local ok, msg = h.simulateBossDrop(target, islIdx)
					appendAudit(player, actorRole, "SimulateBossDrop", target.UserId, "island=" .. tostring(islIdx))
					notifyAdmin(player, tostring(msg), ok == true)
				end
			end
		elseif action == "EquipShinmei" then
			if not AdminRBACService.isAuthorizedDeveloper(player) then
				notifyAdmin(player, "[RBAC GUARD] Requires LeadDev+ role.", false)
				return
			end
			local h = debugHooksRef
			if h and h.equipShinmei then
				local uid = RemoteSanitizer.intRange(payload.targetUserId, 1, 9007199254740991)
				local target = if uid then Players:GetPlayerByUserId(uid) else player
				if target then
					local ok, msg = h.equipShinmei(player, target)
					appendAudit(player, actorRole, "EquipShinmei", target.UserId, tostring(msg))
					notifyAdmin(player, tostring(msg), ok == true)
				end
			end
		elseif action == "EquipDevPathway" then
			if not AdminRBACService.isAuthorizedDeveloper(player) then
				notifyAdmin(player, "[RBAC GUARD] Requires LeadDev+ role.", false)
				return
			end
			local h = debugHooksRef
			if h and h.equipDevPathway then
				local uid = RemoteSanitizer.intRange(payload.targetUserId, 1, 9007199254740991)
				local target = if uid then Players:GetPlayerByUserId(uid) else player
				if target then
					local ok, msg = h.equipDevPathway(player, target)
					appendAudit(player, actorRole, "EquipDevPathway", target.UserId, tostring(msg))
					notifyAdmin(player, tostring(msg), ok == true)
				end
			end
		elseif action == "SetRank" then
			if not AdminRBACService.isAuthorizedDeveloper(player) then
				notifyAdmin(player, "[RBAC GUARD] Requires LeadDev+ role.", false)
				return
			end
			local h = debugHooksRef
			local rank = RemoteSanitizer.intRange(payload.rank, 0, 9)
			if h and h.setRank and rank ~= nil then
				local uid = RemoteSanitizer.intRange(payload.targetUserId, 1, 9007199254740991)
				local target = if uid then Players:GetPlayerByUserId(uid) else player
				if target then
					local ok, msg = h.setRank(player, target, rank)
					appendAudit(player, actorRole, "SetRank", target.UserId, "rank=" .. tostring(rank))
					notifyAdmin(player, tostring(msg), ok == true)
				end
			end
		elseif action == "ReleaseStun" then
			if not AdminRBACService.isAuthorizedDeveloper(player) then
				notifyAdmin(player, "[RBAC GUARD] Requires LeadDev+ role.", false)
				return
			end
			local h = debugHooksRef
			if h and h.releaseStun then
				local uid = RemoteSanitizer.intRange(payload.targetUserId, 1, 9007199254740991)
				local target = if uid then Players:GetPlayerByUserId(uid) else player
				if target then
					local ok, msg = h.releaseStun(player, target)
					appendAudit(player, actorRole, "ReleaseStun", target.UserId, tostring(msg))
					notifyAdmin(player, tostring(msg), ok == true)
				end
			end
		elseif action == "SetDevFlags" then
			if not AdminRBACService.isAuthorizedDeveloper(player) then
				notifyAdmin(player, "[RBAC GUARD] Requires LeadDev+ role.", false)
				return
			end
			local h = debugHooksRef
			if h and h.setDevFlags and typeof(payload.flags) == "table" then
				local ok, msg = h.setDevFlags(player, payload.flags)
				appendAudit(player, actorRole, "SetDevFlags", player.UserId, tostring(msg))
				notifyAdmin(player, tostring(msg), ok == true)
			end
		elseif action == "SetDevCooldownSim" then
			if not AdminRBACService.isAuthorizedDeveloper(player) then
				notifyAdmin(player, "[RBAC GUARD] Requires LeadDev+ role.", false)
				return
			end
			local h = debugHooksRef
			if h and h.setDevCooldownSim then
				local enabled = payload.enabled == true
				local ok, msg = h.setDevCooldownSim(player, enabled)
				appendAudit(player, actorRole, "SetDevCooldownSim", player.UserId, "enabled=" .. tostring(enabled))
				notifyAdmin(player, tostring(msg), ok == true)
			end
		elseif action == "GetDevStatus" then
			if not AdminRBACService.isAuthorizedDeveloper(player) then
				notifyAdmin(player, "[RBAC GUARD] Requires LeadDev+ role.", false)
				return
			end
			local h = debugHooksRef
			if h and h.getDevStatus then
				local snap = h.getDevStatus(player)
				if snap then Remotes.getEvent("DevArsenalSync"):FireClient(player, snap) end
			end
		end
	end)
end

function AdminRBACService.executeConchCommand(player: Player, cmd: string, args: { any }?): (boolean, string)
	if not AdminRBACService.isAuthorizedDeveloper(player) then return false, "[RBAC GUARD] Unauthorized Conch command." end
	local h = debugHooksRef
	if not h then return false, "Debug hooks unavailable." end
	local a = args or {}
	local low = string.lower(cmd)
	local target = if typeof(a[1]) == "Instance" and a[1]:IsA("Player") then a[1] else player
	if low == "shinmei" or low == "dev_fruit" then
		if h.equipShinmei then return h.equipShinmei(player, target) end
	elseif low == "dev_pathway" then
		if h.equipDevPathway then return h.equipDevPathway(player, target) end
	elseif low == "set_rank" then
		local rank = RemoteSanitizer.intRange(a[2] or a[1], 0, 9)
		if h.setRank and rank ~= nil then return h.setRank(player, target, rank) end
	elseif low == "release_stun" then
		if h.releaseStun then return h.releaseStun(player, target) end
	elseif low == "dev_cd_sim" then
		if h.setDevCooldownSim then
			local tok = if typeof(a[1]) == "string" then string.lower(a[1]) else ""
			local enabled = (tok == "on" or tok == "true" or tok == "1" or a[1] == true)
			return h.setDevCooldownSim(player, enabled)
		end
	end
	return false, "Unknown developer command: " .. cmd
end

function AdminRBACService.registerDebugHooks(hooks: { [string]: any }) debugHooksRef = hooks end

return AdminRBACService
