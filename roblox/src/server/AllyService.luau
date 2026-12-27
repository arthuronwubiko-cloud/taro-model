--!strict
-- Mutual Ally Service
--   * Symmetric mutual allies (Invite -> Accept / Decline, Unally)
--   * Rate-limited invites (5s per target) + 20s pending expiry
--   * Friendly-fire gate: AllyService.canDamage(attacker, target)
--   * Mutual-Ally-Only Stacking Duo-Pathway Resonance (180 studs):
--       +6% full self bonus when paired with a Mutual Ally + +3% (50% diminished)
--       radiated buff per active paired Mutual Ally in range (capped at 6 stacks).
--       NEVER triggers from or buffs enemies or strangers.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))
local RemoteSanitizer = require(Shared:WaitForChild("RemoteSanitizer"))
local PathwaysFolder = Shared:WaitForChild("Pathways")
local PathwayRegistry = require(PathwaysFolder:WaitForChild("PathwayRegistry"))

export type PendingInvite = {
	fromUserId: number,
	expiresAt: number,
}

export type DuoResonanceState = {
	active: boolean,
	selfActive: boolean,
	selfBonus: number,
	radiatedStacks: number,
	radiatedBonus: number,
	totalBonus: number,
}

local INVITE_RATE_LIMIT_SEC = 5
local INVITE_EXPIRY_SEC = 20

local AllyService = {}

local allyPairs: { [number]: { [number]: boolean } } = {}
local pendingByTarget: { [number]: { [number]: PendingInvite } } = {}
local lastInviteSent: { [number]: { [number]: number } } = {}
local initialized = false

local function ensureSet(userId: number): { [number]: boolean }
	local s = allyPairs[userId]
	if not s then
		s = {}
		allyPairs[userId] = s
	end
	return s
end

local function pruneExpired(targetUserId: number)
	local bucket = pendingByTarget[targetUserId]
	if not bucket then return end
	local now = os.clock()
	for fromId, inv in pairs(bucket) do
		if now >= inv.expiresAt then
			bucket[fromId] = nil
		end
	end
end

local function setMutualAllies(uidA: number, uidB: number, allied: boolean)
	if uidA == uidB then return end
	if allied then
		ensureSet(uidA)[uidB] = true
		ensureSet(uidB)[uidA] = true
	else
		if allyPairs[uidA] then allyPairs[uidA][uidB] = nil end
		if allyPairs[uidB] then allyPairs[uidB][uidA] = nil end
	end
end

function AllyService.areAllies(pA: Player, pB: Player): boolean
	if pA == pB then return true end
	local s = allyPairs[pA.UserId]
	if s ~= nil and s[pB.UserId] == true then
		return true
	end
	local ordMod = script.Parent:FindFirstChild("SocialCodexService")
	if ordMod then
		local ok, svc = pcall(require, ordMod)
		if ok and svc and type((svc :: any).areOrderMembers) == "function" then
			return (svc :: any).areOrderMembers(pA, pB) == true
		end
	end
	return false
end

function AllyService.canDamage(attacker: Player?, target: Player?): boolean
	if not attacker or not target then
		return true
	end
	if attacker == target then
		return false
	end
	return not AllyService.areAllies(attacker, target)
end

function AllyService.getAllies(player: Player): { Player }
	local out: { Player } = {}
	local set = allyPairs[player.UserId]
	if not set then return out end
	for _, other in ipairs(Players:GetPlayers()) do
		if other ~= player and set[other.UserId] then
			table.insert(out, other)
		end
	end
	return out
end

-- Returns true iff `subject` has an active Pathway paired with at least one Mutual Ally within range.
local function hasOwnMatchingAllyPair(
	subject: Player,
	range: number,
	getPlayerPathwayIdFn: (Player) -> string?
): boolean
	local subjectPath = getPlayerPathwayIdFn(subject)
	if not subjectPath or subjectPath == "" then
		return false
	end
	local sChar = subject.Character
	local sHrp = if sChar then sChar:FindFirstChild("HumanoidRootPart") else nil
	if not sHrp or not sHrp:IsA("BasePart") then
		return false
	end
	for _, other in ipairs(Players:GetPlayers()) do
		if other ~= subject and other.Parent == Players and AllyService.areAllies(subject, other) then
			local oChar = other.Character
			local oHrp = if oChar then oChar:FindFirstChild("HumanoidRootPart") else nil
			if oHrp and oHrp:IsA("BasePart") and (oHrp.Position - sHrp.Position).Magnitude <= range then
				local otherPath = getPlayerPathwayIdFn(other)
				if otherPath and otherPath ~= "" and PathwayRegistry.hasPartyDuoResonance(subjectPath, otherPath) then
					return true
				end
			end
		end
	end
	return false
end

-- Mutual-Ally-Only Stacking Diminished Duo-Pathway Resonance:
--   * Self paired with a Mutual Ally within 180 studs -> +6% (PARTY_DUO_SELF_BONUS)
--   * Each Mutual Ally within 180 studs who has an active paired Mutual Ally radiates +3% (50% diminished),
--     stacking up to PARTY_DUO_MAX_RADIATED_STACKS (6).
--   * NEVER triggers from or radiates to enemies or unallied players.
function AllyService.computeDuoResonance(
	player: Player,
	getPlayerPathwayIdFn: (Player) -> string?
): DuoResonanceState
	local range = PathwayRegistry.PARTY_DUO_RANGE or 180
	local selfBonusVal = PathwayRegistry.PARTY_DUO_SELF_BONUS or 0.06
	local radBonusVal = PathwayRegistry.PARTY_DUO_RADIATED_BONUS or 0.03
	local maxStacks = PathwayRegistry.PARTY_DUO_MAX_RADIATED_STACKS or 6

	local myChar = player.Character
	local myHrp = if myChar then myChar:FindFirstChild("HumanoidRootPart") else nil
	if not myHrp or not myHrp:IsA("BasePart") then
		return {
			active = false,
			selfActive = false,
			selfBonus = 0,
			radiatedStacks = 0,
			radiatedBonus = 0,
			totalBonus = 0,
		}
	end

	local selfActive = hasOwnMatchingAllyPair(player, range, getPlayerPathwayIdFn)
	local selfBonus = if selfActive then selfBonusVal else 0

	local radiatedStacks = 0
	for _, ally in ipairs(Players:GetPlayers()) do
		if ally ~= player and ally.Parent == Players and AllyService.areAllies(player, ally) then
			local aChar = ally.Character
			local aHrp = if aChar then aChar:FindFirstChild("HumanoidRootPart") else nil
			if aHrp and aHrp:IsA("BasePart") and (aHrp.Position - myHrp.Position).Magnitude <= range then
				if hasOwnMatchingAllyPair(ally, range, getPlayerPathwayIdFn) then
					radiatedStacks += 1
					if radiatedStacks >= maxStacks then
						break
					end
				end
			end
		end
	end

	local radiatedBonus = radiatedStacks * radBonusVal
	local totalBonus = selfBonus + radiatedBonus
	return {
		active = totalBonus > 0,
		selfActive = selfActive,
		selfBonus = selfBonus,
		radiatedStacks = radiatedStacks,
		radiatedBonus = radiatedBonus,
		totalBonus = totalBonus,
	}
end

-- Backward-compatible wrapper delegating to computeDuoResonance.
function AllyService.hasSelfOnlyDuoResonance(
	player: Player,
	_myPathwayId: string?,
	getPlayerPathwayIdFn: (Player) -> string?
): boolean
	return AllyService.computeDuoResonance(player, getPlayerPathwayIdFn).active
end

function AllyService.syncPlayer(player: Player)
	if not player or not player.Parent then return end
	pruneExpired(player.UserId)

	local alliesList: { { userId: number, name: string, distance: number } } = {}
	local myHrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local set = allyPairs[player.UserId]
	if set then
		for _, other in ipairs(Players:GetPlayers()) do
			if other ~= player and set[other.UserId] then
				local dist = -1
				local oHrp = other.Character and other.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
				if myHrp and oHrp then
					dist = math.floor((oHrp.Position - myHrp.Position).Magnitude + 0.5)
				end
				table.insert(alliesList, {
					userId = other.UserId,
					name = other.Name,
					distance = dist,
				})
			end
		end
	end

	local pendingList: { { userId: number, name: string, expiresIn: number } } = {}
	local bucket = pendingByTarget[player.UserId]
	if bucket then
		local now = os.clock()
		for fromId, inv in pairs(bucket) do
			local sender = Players:GetPlayerByUserId(fromId)
			if sender and now < inv.expiresAt then
				table.insert(pendingList, {
					userId = fromId,
					name = sender.Name,
					expiresIn = math.max(0, math.ceil(inv.expiresAt - now)),
				})
			end
		end
	end

	Remotes.getEvent("AllySync"):FireClient(player, {
		allies = alliesList,
		pendingInvites = pendingList,
	})
end

local function notify(player: Player, text: string, color: Color3?)
	Remotes.getEvent("ToastMessage"):FireClient(player, {
		text = text,
		color = color or Color3.fromRGB(102, 232, 248),
	})
end

local function handleAllyAction(player: Player, payload: any)
	if not RemoteSanitizer.checkRateLimit("AllyAction", player.UserId, 8, 2.0) then
		return
	end
	if not RemoteSanitizer.assertSafeTable(payload, 2, 16) then
		return
	end
	local action = RemoteSanitizer.cleanString(payload.action, 24)
	if not action then
		return
	end

	if action == "Refresh" then
		AllyService.syncPlayer(player)
		return
	end

	local targetUserId = RemoteSanitizer.intRange(payload.targetUserId, 1, 9007199254740991)
	if not targetUserId or targetUserId == player.UserId then
		return
	end
	local target = Players:GetPlayerByUserId(targetUserId)

	if action == "Invite" then
		if not target then
			notify(player, "Player is no longer in this server.", Color3.fromRGB(255, 112, 112))
			return
		end
		if AllyService.areAllies(player, target) then
			notify(player, "Already allied with " .. target.Name .. ".", Color3.fromRGB(245, 206, 98))
			return
		end
		local now = os.clock()
		local sentMap = lastInviteSent[player.UserId]
		if not sentMap then
			sentMap = {}
			lastInviteSent[player.UserId] = sentMap
		end
		if sentMap[targetUserId] and (now - sentMap[targetUserId]) < INVITE_RATE_LIMIT_SEC then
			local rem = math.ceil(INVITE_RATE_LIMIT_SEC - (now - sentMap[targetUserId]))
			notify(player, string.format("Wait %ds before inviting %s again.", rem, target.Name), Color3.fromRGB(255, 168, 92))
			return
		end
		sentMap[targetUserId] = now

		local bucket = pendingByTarget[targetUserId]
		if not bucket then
			bucket = {}
			pendingByTarget[targetUserId] = bucket
		end
		bucket[player.UserId] = {
			fromUserId = player.UserId,
			expiresAt = now + INVITE_EXPIRY_SEC,
		}
		notify(player, "Sent Ally invite to " .. target.Name .. ".", Color3.fromRGB(98, 232, 152))
		notify(target, player.Name .. " invited you to become Mutual Allies! Open Allies menu to Accept.", Color3.fromRGB(102, 232, 248))
		AllyService.syncPlayer(target)

		task.delay(INVITE_EXPIRY_SEC + 0.1, function()
			pruneExpired(targetUserId)
			local t = Players:GetPlayerByUserId(targetUserId)
			if t then
				AllyService.syncPlayer(t)
			end
		end)

	elseif action == "Accept" then
		pruneExpired(player.UserId)
		local bucket = pendingByTarget[player.UserId]
		if not bucket or not bucket[targetUserId] then
			notify(player, "Ally invite expired or not found.", Color3.fromRGB(255, 148, 92))
			AllyService.syncPlayer(player)
			return
		end
		bucket[targetUserId] = nil
		if not target then
			notify(player, "Inviter left the server.", Color3.fromRGB(255, 112, 112))
			AllyService.syncPlayer(player)
			return
		end
		setMutualAllies(player.UserId, targetUserId, true)
		notify(player, "You and " .. target.Name .. " are now Mutual Allies!", Color3.fromRGB(98, 242, 142))
		notify(target, "You and " .. player.Name .. " are now Mutual Allies!", Color3.fromRGB(98, 242, 142))
		AllyService.syncPlayer(player)
		AllyService.syncPlayer(target)

	elseif action == "Decline" then
		local bucket = pendingByTarget[player.UserId]
		if bucket then
			bucket[targetUserId] = nil
		end
		if target then
			notify(target, player.Name .. " declined your Ally invite.", Color3.fromRGB(245, 168, 98))
		end
		AllyService.syncPlayer(player)

	elseif action == "Unally" then
		setMutualAllies(player.UserId, targetUserId, false)
		notify(player, "Mutual Ally removed.", Color3.fromRGB(245, 186, 98))
		if target then
			notify(target, player.Name .. " ended your Mutual Ally pact.", Color3.fromRGB(245, 168, 98))
			AllyService.syncPlayer(target)
		end
		AllyService.syncPlayer(player)
	end
end

local function cleanupPlayer(player: Player)
	local uid = player.UserId
	local oldAllies = allyPairs[uid]
	allyPairs[uid] = nil
	pendingByTarget[uid] = nil
	lastInviteSent[uid] = nil

	for otherUid, set in pairs(allyPairs) do
		if set[uid] then
			set[uid] = nil
			local other = Players:GetPlayerByUserId(otherUid)
			if other then
				AllyService.syncPlayer(other)
			end
		end
	end
	for targetUid, bucket in pairs(pendingByTarget) do
		if bucket[uid] then
			bucket[uid] = nil
			local target = Players:GetPlayerByUserId(targetUid)
			if target then
				AllyService.syncPlayer(target)
			end
		end
	end
	if oldAllies then
		for otherUid, _ in pairs(oldAllies) do
			local other = Players:GetPlayerByUserId(otherUid)
			if other then
				AllyService.syncPlayer(other)
			end
		end
	end
end

function AllyService.init()
	if initialized then return end
	initialized = true

	Remotes.getEvent("AllyAction").OnServerEvent:Connect(handleAllyAction)
	Players.PlayerRemoving:Connect(cleanupPlayer)
	Players.PlayerAdded:Connect(function(p)
		task.defer(function()
			AllyService.syncPlayer(p)
		end)
	end)
end

return AllyService
