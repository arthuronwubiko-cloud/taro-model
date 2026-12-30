--!strict
-- Consensual 1v1 / 2v2 Sparring Circles & 3 Named Safe-Zone Build Presets Service.
-- Sparring rings on #0 Tarot Sanctuary & Sea2_00 Grand Port ("SparringRingPad"):
--   * 0 Aura risked on win/loss
--   * Auto-heals HP/Energy & resets skill cooldowns on ring exit / match end
--   * NEVER consumes or modifies the 15-minute PvP Mercy Shield (pvpMercyUntil)
-- Build Presets ("PvP", "Boss Farm", "Naval"):
--   * Validates Safe Zone + owned permanent herbs, combat styles, weapons, accessories, relics & stat budget
--   * Atomic RemoteSanitizer.withPlayerTxLock + persists in profile.buildPresets

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SparringAndPresetsService = {}

export type SparringMode = "1v1" | "2v2"

export type SparringMatch = {
	id: string,
	mode: SparringMode,
	ringIslandId: string,
	teamA: { number },
	teamB: { number },
	startedAt: number,
	active: boolean,
}

export type PendingInvite = {
	fromUserId: number,
	toUserId: number,
	mode: SparringMode,
	ringIslandId: string,
	expiresAt: number,
}

export type BuildPresetSlot = "PvP" | "Boss Farm" | "Naval"

export type BuildPresetRecord = {
	slotName: string,
	savedAt: number,
	activeHerbId: string,
	activeCombatStyleId: string,
	equippedWeapon: string,
	equippedAccessoryId: string,
	activeRelicId: string,
	statMelee: number,
	statDefense: number,
	statSword: number,
	statGun: number,
	statSpiritHerb: number,
	statPathwaySpirituality: number,
	statAuraResonance: number,
	statTempoAgility: number,
	statTenacityWillpower: number,
	statPrecisionFerocity: number,
	awakenedMoveToggles: { [string]: { [string]: boolean } }?,
}

export type Deps = {
	players: any?,
	remotes: any?,
	playerDataService: any?,
	remoteSanitizer: any?,
	islands: any?,
	statConfig: any?,
	collectionService: any?,
	abilityCooldownService: any?,
	marqueeSetPieceService: any?,
	nowFn: (() -> number)?,
	clockFn: (() -> number)?,
}

SparringAndPresetsService.PRESET_SLOTS = { "PvP", "Boss Farm", "Naval" } :: { BuildPresetSlot }
SparringAndPresetsService.SPARRING_RING_ISLANDS = {
	tarot_sanctuary = true,
	Sea2_00 = true,
	grand_port_hub = true,
}
SparringAndPresetsService.INVITE_TTL_SEC = 30
SparringAndPresetsService.MAX_RING_RADIUS = 24

local VALID_PRESET_SET: { [string]: boolean } = {
	PvP = true,
	["Boss Farm"] = true,
	Naval = true,
}

local STAT_FIELD_MAP: { { profileKey: string, presetKey: string } } = {
	{ profileKey = "Melee", presetKey = "statMelee" },
	{ profileKey = "Defense", presetKey = "statDefense" },
	{ profileKey = "Sword", presetKey = "statSword" },
	{ profileKey = "Gun", presetKey = "statGun" },
	{ profileKey = "SpiritHerb", presetKey = "statSpiritHerb" },
	{ profileKey = "PathwaySpirituality", presetKey = "statPathwaySpirituality" },
	{ profileKey = "AuraResonance", presetKey = "statAuraResonance" },
	{ profileKey = "TempoAgility", presetKey = "statTempoAgility" },
	{ profileKey = "TenacityWillpower", presetKey = "statTenacityWillpower" },
	{ profileKey = "PrecisionFerocity", presetKey = "statPrecisionFerocity" },
}

local initialized = false
local depsPlayers: any = Players
local depsRemotes: any = nil
local depsPds: any = nil
local depsSanitizer: any = nil
local depsIslands: any = nil
local depsStatConfig: any = nil
local depsCollection: any = CollectionService
local depsCooldown: any = nil
local depsMarquee: any = nil
local nowFn: () -> number = function(): number return os.time() end
local clockFn: () -> number = function(): number return os.clock() end

local matchSeq = 0
local activeMatches: { [string]: SparringMatch } = {}
local userToMatchId: { [number]: string } = {}
local pendingInvites: { [number]: PendingInvite } = {}
local pendingAllyConsents: { [number]: { forUserId: number, expiresAt: number } } = {}

local function safeRequireChild(parent: Instance?, childName: string): any
	if not parent then return nil end
	local mod = parent:FindFirstChild(childName)
	if not mod then return nil end
	local ok, loaded = pcall(require, mod)
	if ok then return loaded end
	return nil
end

local function resolveDefaultDeps()
	local shared = ReplicatedStorage:FindFirstChild("Shared")
	local serverFolder = if script and script.Parent then script.Parent else nil
	if not depsRemotes then depsRemotes = safeRequireChild(shared, "Remotes") end
	if not depsSanitizer then depsSanitizer = safeRequireChild(shared, "RemoteSanitizer") end
	if not depsIslands then depsIslands = safeRequireChild(shared, "Islands") end
	if not depsStatConfig then depsStatConfig = safeRequireChild(shared, "StatConfig") end
	if not depsPds then depsPds = safeRequireChild(serverFolder, "PlayerDataService") end
	if not depsCooldown then depsCooldown = safeRequireChild(serverFolder, "AbilityCooldownService") end
	if not depsMarquee then depsMarquee = safeRequireChild(serverFolder, "MarqueeSetPieceService") end
end

local function getAllPlayers(): { any }
	if depsPlayers and type(depsPlayers.GetPlayers) == "function" then
		local ok, list = pcall(function() return depsPlayers:GetPlayers() end)
		if ok and type(list) == "table" then return list end
	end
	return {}
end

local function findPlayerByUserId(userId: number): any
	for _, p in ipairs(getAllPlayers()) do
		if p and p.UserId == userId then return p end
	end
	return nil
end

local function getSession(player: any): any
	if not player or not depsPds or type(depsPds.getSession) ~= "function" then return nil end
	local ok, sess = pcall(depsPds.getSession, player)
	if ok then return sess end
	return nil
end

local function notify(player: any, text: string, color: Color3?)
	local col = color or Color3.fromRGB(214, 192, 98)
	if depsPds and type(depsPds.notify) == "function" then
		pcall(depsPds.notify, player, text, col)
		return
	end
	if depsRemotes and type(depsRemotes.getEvent) == "function" then pcall(function()
		depsRemotes.getEvent("ToastMessage"):FireClient(player, {
			text = text,
			color = col,
		})
	end) end
end

local function withTxLock(userId: number, txName: string, fn: () -> (boolean, string)): (boolean, string)
	local lockFn: ((number, string, () -> (boolean, string)) -> (boolean, any, any))? = if depsSanitizer and type(depsSanitizer.withPlayerTxLock) == "function" then depsSanitizer.withPlayerTxLock else nil
	if lockFn then
		local lockedOk, r1, r2 = lockFn(userId, txName, fn)
		if not lockedOk then return false, "Transaction busy. Please retry." end
		return r1 == true, tostring(r2 or "")
	end
	return fn()
end

local function isInSafeZone(player: any, session: any): boolean
	if player and type(player.GetAttribute) == "function" then
		local getAttr: (any, string) -> any = player.GetAttribute
		if getAttr(player, "InSafeZone") == true then return true end
		local islandAttr = getAttr(player, "CurrentIslandId")
		if typeof(islandAttr) == "string" and depsIslands and type(depsIslands.getById) == "function" then
			local ok, isl = pcall(depsIslands.getById, islandAttr)
			if ok and isl and isl.isSafeZone == true then return true end
		end
	end
	if session and session.profile and typeof(session.profile.lastIslandId) == "string" then
		local lastId = session.profile.lastIslandId
		if lastId == "tarot_sanctuary" or lastId == "north_docks" or lastId == "wrecked_galley" or lastId == "Sea2_00" or lastId == "Sea2_01" or lastId == "Sea3_01" then return true end
		if depsIslands and type(depsIslands.getById) == "function" then
			local ok, isl = pcall(depsIslands.getById, lastId)
			if ok and isl and isl.isSafeZone == true then return true end
		end
	end
	if player and player.Character and depsIslands and type(depsIslands.getNearestIsland) == "function" then
		local hrp = player.Character:FindFirstChild("HumanoidRootPart")
		if hrp and hrp.Position then
			local ok, isl = pcall(depsIslands.getNearestIsland, hrp.Position)
			if ok and isl and isl.isSafeZone == true then
				local dx = hrp.Position.X - isl.center.X
				local dz = hrp.Position.Z - isl.center.Z
				if math.sqrt(dx * dx + dz * dz) <= (isl.radius + 90) then return true end
			end
		end
	end
	return false
end

local function isNearSparringRing(player: any): (boolean, string)
	local attrIsland: any = nil
	if player and type(player.GetAttribute) == "function" then
		local getAttr: (any, string) -> any = player.GetAttribute
		attrIsland = getAttr(player, "CurrentIslandId")
	end
	if typeof(attrIsland) == "string" and SparringAndPresetsService.SPARRING_RING_ISLANDS[attrIsland] then return true, attrIsland end
	if depsCollection and type(depsCollection.GetTagged) == "function" and player and player.Character then
		local hrp = player.Character:FindFirstChild("HumanoidRootPart")
		if hrp and hrp.Position then
			local ok, pads = pcall(function() return depsCollection:GetTagged("SparringRingPad") end)
			if ok and type(pads) == "table" then
				for _, rawPad in ipairs(pads) do
					local pos: Vector3? = nil
					if typeof(rawPad) == "Instance" then
						local padInst: Instance = rawPad :: Instance
						if padInst:IsA("BasePart") then
							pos = padInst.Position
						elseif padInst:IsA("Model") and padInst.PrimaryPart then
							pos = padInst.PrimaryPart.Position
						end
						if pos then
							local dist = (hrp.Position - pos).Magnitude
							local rad = tonumber(padInst:GetAttribute("Radius")) or SparringAndPresetsService.MAX_RING_RADIUS
							if dist <= (rad + 14) then
								local islId = tostring(padInst:GetAttribute("IslandId") or "tarot_sanctuary")
								return true, islId
							end
						end
					end
				end
			end
		end
	end
	local sess = getSession(player)
	if sess and sess.profile and SparringAndPresetsService.SPARRING_RING_ISLANDS[sess.profile.lastIslandId] then return true, sess.profile.lastIslandId end
	return false, ""
end

local function restoreParticipantVitals(userId: number)
	local player = findPlayerByUserId(userId)
	if depsCooldown then
		local target: any = if player then player else userId
		local resetRan = false
		if type(depsCooldown.resetCooldownsForSpar) == "function" then
			pcall(depsCooldown.resetCooldownsForSpar, target)
			resetRan = true
		elseif type(depsCooldown.clearPlayer) == "function" then
			pcall(depsCooldown.clearPlayer, userId)
		elseif player and type(depsCooldown.clearAll) == "function" then
			pcall(depsCooldown.clearAll, player)
		end
		if not resetRan then
			if type(depsCooldown.releaseInUseLock) == "function" then
				pcall(depsCooldown.releaseInUseLock, target, nil)
			elseif player and type(depsCooldown.clearInUseLocks) == "function" then
				pcall(depsCooldown.clearInUseLocks, player, nil)
			end
		end
	end
	if not player then return end
	local sess = getSession(player)
	if sess then
		sess.energy = sess.maxEnergy or sess.energy or 100
		sess.stunUntil = 0
		sess.parryCooldownUntil = 0
		sess.dodgeCooldownUntil = 0
		sess.channelLockUntil = 0
		sess.activeCastingUid = nil
		sess.skillCooldowns = {}
		sess.combatTagUntil = 0
		sess.pvpCombatTagUntil = 0
		sess.pveCombatTagUntil = 0
		if depsPds and type(depsPds.syncClient) == "function" then pcall(depsPds.syncClient, player) end
	end
	if player.Character then
		local hum = player.Character:FindFirstChildOfClass("Humanoid")
		if hum and hum.MaxHealth and hum.MaxHealth > 0 then pcall(function() hum.Health = hum.MaxHealth end) end
	end
	if type(player.SetAttribute) == "function" then
		local setAttr: (any, string, any) -> () = player.SetAttribute
		pcall(function() setAttr(player, "InSparringMatch", false) end)
	end
end

local function emitSparringUpdate(match: SparringMatch, status: string, winnerTeam: string?)
	if not depsRemotes or type(depsRemotes.getEvent) ~= "function" then return end
	local payload = {
		action = "MatchUpdate",
		matchId = match.id,
		mode = match.mode,
		ringIslandId = match.ringIslandId,
		teamA = table.clone(match.teamA),
		teamB = table.clone(match.teamB),
		status = status,
		winnerTeam = winnerTeam,
		auraRisked = 0,
		mercyShieldConsumed = false,
	}
	local allIds: { number } = {}
	for _, uid in ipairs(match.teamA) do
		table.insert(allIds, uid)
	end
	for _, uid in ipairs(match.teamB) do
		table.insert(allIds, uid)
	end
	for _, uid in ipairs(allIds) do
		local p = findPlayerByUserId(uid)
		if p then pcall(function() depsRemotes.getEvent("SparringAction"):FireClient(p, payload) end) end
	end
end

local function endMatch(matchId: string, status: string, winnerTeam: string?)
	local match = activeMatches[matchId]
	if not match or not match.active then return end
	match.active = false
	activeMatches[matchId] = nil

	local participants: { number } = {}
	for _, uid in ipairs(match.teamA) do
		table.insert(participants, uid)
		if userToMatchId[uid] == matchId then userToMatchId[uid] = nil end
	end
	for _, uid in ipairs(match.teamB) do
		table.insert(participants, uid)
		if userToMatchId[uid] == matchId then userToMatchId[uid] = nil end
	end

	-- Auto-heal, reset cooldowns, despawn duel set-pieces, keep Aura & 15m Mercy Shield 100% untouched!
	for _, uid in ipairs(participants) do
		restoreParticipantVitals(uid)
		if depsMarquee and type(depsMarquee.clearPlayer) == "function" then pcall(depsMarquee.clearPlayer, uid) end
		local p = findPlayerByUserId(uid)
		if p then notify(p, string.format("Sparring %s! Vitals restored, cooldowns reset, 0 Aura risked, Mercy Shield untouched.", status), Color3.fromRGB(128, 198, 162)) end
	end

	emitSparringUpdate(match, status, winnerTeam)
end

local function teamContains(team: { number }, userId: number): boolean
	for _, uid in ipairs(team) do
		if uid == userId then return true end
	end
	return false
end

function SparringAndPresetsService.isInSparringMatch(userId: number): boolean
	local matchId = userToMatchId[userId]
	if not matchId then return false end
	local match = activeMatches[matchId]
	return match ~= nil and match.active == true
end

function SparringAndPresetsService.areSparringOpponents(userIdA: number, userIdB: number): boolean
	if userIdA == userIdB then return false end
	local matchIdA = userToMatchId[userIdA]
	if not matchIdA or matchIdA ~= userToMatchId[userIdB] then return false end
	local match = activeMatches[matchIdA]
	if not match or not match.active then return false end
	local aInA = teamContains(match.teamA, userIdA)
	local bInA = teamContains(match.teamA, userIdB)
	return aInA ~= bInA
end

function SparringAndPresetsService.isThirdPartyBlocked(attackerUserId: number, targetUserId: number): boolean
	local aInSpar = SparringAndPresetsService.isInSparringMatch(attackerUserId)
	local tInSpar = SparringAndPresetsService.isInSparringMatch(targetUserId)
	if not aInSpar and not tInSpar then return false end
	return not SparringAndPresetsService.areSparringOpponents(attackerUserId, targetUserId)
end

function SparringAndPresetsService.finishMatchForKnockout(winnerUserId: number, defeatedUserId: number): boolean
	local matchId = userToMatchId[defeatedUserId] or userToMatchId[winnerUserId]
	if not matchId then return false end
	local match = activeMatches[matchId]
	if not match or not match.active then return false end
	local winnerTeam = if teamContains(match.teamA, winnerUserId) then "TeamA" else "TeamB"
	endMatch(matchId, "Completed", winnerTeam)
	return true
end

function SparringAndPresetsService.getMatchForPlayer(userId: number): SparringMatch?
	local matchId = userToMatchId[userId]
	if not matchId then return nil end
	return activeMatches[matchId]
end

local function startMatch(teamA: { number }, teamB: { number }, mode: SparringMode, ringIslandId: string): SparringMatch
	matchSeq += 1
	local matchId = string.format("spar_%d", matchSeq)
	local match: SparringMatch = {
		id = matchId,
		mode = mode,
		ringIslandId = ringIslandId,
		teamA = teamA,
		teamB = teamB,
		startedAt = nowFn(),
		active = true,
	}
	activeMatches[matchId] = match

	for _, uid in ipairs(teamA) do
		userToMatchId[uid] = matchId
		local p = findPlayerByUserId(uid)
		if p and type(p.SetAttribute) == "function" then
			local setAttr: (any, string, any) -> () = p.SetAttribute
			pcall(function() setAttr(p, "InSparringMatch", true) end)
		end
	end
	for _, uid in ipairs(teamB) do
		userToMatchId[uid] = matchId
		local p = findPlayerByUserId(uid)
		if p and type(p.SetAttribute) == "function" then
			local setAttr: (any, string, any) -> () = p.SetAttribute
			pcall(function() setAttr(p, "InSparringMatch", true) end)
		end
	end

	emitSparringUpdate(match, "Started", nil)
	return match
end

function SparringAndPresetsService.handleSparringAction(player: any, payload: any): (boolean, string)
	if not player or typeof(payload) ~= "table" then return false, "Invalid sparring request." end
	local rateLimitFn: ((string, number, number, number) -> boolean)? = if depsSanitizer and type(depsSanitizer.checkRateLimit) == "function" then depsSanitizer.checkRateLimit else nil
	if rateLimitFn and not rateLimitFn("SparringAction", player.UserId, 8, 2.0) then return false, "Rate limited." end
	local action = payload.action
	if typeof(action) ~= "string" then return false, "Missing sparring action." end

	if action == "Invite" then
		local nearRing, ringIslandId = isNearSparringRing(player)
		if not nearRing then return false, "Stand inside a Sparring Ring (#0 Sanctuary or Grand Port) to challenge." end
		if SparringAndPresetsService.isInSparringMatch(player.UserId) then return false, "You are already in a sparring match." end
		local targetUid = tonumber(payload.targetUserId)
		if not targetUid or targetUid == player.UserId then return false, "Invalid sparring opponent." end
		local target = findPlayerByUserId(targetUid)
		if not target then return false, "Opponent not in server." end
		if SparringAndPresetsService.isInSparringMatch(targetUid) then return false, "Opponent is already sparring." end
		local mode: SparringMode = if payload.mode == "2v2" then "2v2" else "1v1"
		pendingInvites[targetUid] = {
			fromUserId = player.UserId,
			toUserId = targetUid,
			mode = mode,
			ringIslandId = ringIslandId,
			expiresAt = nowFn() + SparringAndPresetsService.INVITE_TTL_SEC,
		}
		notify(target, string.format("%s challenged you to a consensual %s Spar! (0 Aura risked)", tostring(player.DisplayName or player.Name), mode), Color3.fromRGB(214, 192, 98))
		return true, "Sparring invite sent."
	elseif action == "Accept" then
		local invite = pendingInvites[player.UserId]
		if not invite or nowFn() > invite.expiresAt then
			pendingInvites[player.UserId] = nil
			return false, "No active sparring invite."
		end
		local fromPlayer = findPlayerByUserId(invite.fromUserId)
		if not fromPlayer then
			pendingInvites[player.UserId] = nil
			return false, "Challenger left the server."
		end
		if SparringAndPresetsService.isInSparringMatch(player.UserId) or SparringAndPresetsService.isInSparringMatch(invite.fromUserId) then
			pendingInvites[player.UserId] = nil
			return false, "One of the players is already in a match."
		end
		pendingInvites[player.UserId] = nil
		local teamA = { invite.fromUserId }
		local teamB = { player.UserId }
		if invite.mode == "2v2" and typeof(payload.allyUserId) == "number" and payload.allyUserId ~= player.UserId and payload.allyUserId ~= invite.fromUserId then
			local allyUid = math.floor(payload.allyUserId)
			local allyPlayer = findPlayerByUserId(allyUid)
			local consent = pendingAllyConsents[allyUid]
			local hasConsent = consent ~= nil and consent.forUserId == player.UserId and nowFn() <= consent.expiresAt
			local allyNearRing = if allyPlayer then isNearSparringRing(allyPlayer) else false
			if allyPlayer and hasConsent and allyNearRing and not SparringAndPresetsService.isInSparringMatch(allyUid) then
				pendingAllyConsents[allyUid] = nil
				table.insert(teamB, allyUid)
			end
		end
		startMatch(teamA, teamB, invite.mode, invite.ringIslandId)
		return true, "Sparring match started."
	elseif action == "ConsentAlly" then
		local nearRing = isNearSparringRing(player)
		if not nearRing then return false, "Stand inside a Sparring Ring to consent as a 2v2 ally." end
		local partnerUid = tonumber(payload.partnerUserId)
		if not partnerUid or partnerUid == player.UserId then return false, "Invalid sparring partner." end
		pendingAllyConsents[player.UserId] = {
			forUserId = math.floor(partnerUid),
			expiresAt = nowFn() + SparringAndPresetsService.INVITE_TTL_SEC,
		}
		return true, "2v2 ally consent recorded."
	elseif action == "Decline" then
		pendingInvites[player.UserId] = nil
		pendingAllyConsents[player.UserId] = nil
		return true, "Sparring invite declined."
	elseif action == "Forfeit" or action == "LeaveRing" then
		local matchId = userToMatchId[player.UserId]
		if not matchId then return false, "Not in an active sparring match." end
		local match = activeMatches[matchId]
		local winner = if match and teamContains(match.teamA, player.UserId) then "TeamB" else "TeamA"
		endMatch(matchId, if action == "Forfeit" then "Forfeit" else "RingExit", winner)
		return true, "Match ended; vitals restored."
	elseif action == "MatchEnd" then
		-- Match completion is strictly server-authoritative (finishMatchForKnockout / Forfeit / LeaveRing / Disconnect).
		return false, "Match completion is server-authoritative."
	end

	return false, "Unknown sparring action."
end

-- ============================================================
-- 3 Named Safe-Zone Build Presets ("PvP", "Boss Farm", "Naval")
-- ============================================================

local function isFiniteInt(v: any): boolean return type(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge and v == math.floor(v) end

local function computeStatTotal(stats: { [string]: any }): number
	local sum = 0
	for _, entry in ipairs(STAT_FIELD_MAP) do
		local raw = tonumber(stats[entry.profileKey])
		local val = if raw and raw == raw and raw ~= math.huge and raw ~= -math.huge then math.max(1, math.floor(raw)) else 1
		sum += val - 1
	end
	return sum
end

local function cloneAwakenedToggles(raw: any): { [string]: { [string]: boolean } }
	local out: { [string]: { [string]: boolean } } = {}
	if typeof(raw) ~= "table" then return out end
	for powerId, moves in pairs(raw) do
		if typeof(powerId) == "string" and powerId ~= "" and typeof(moves) == "table" then
			local bucket: { [string]: boolean } = {}
			local hasAny = false
			for moveKey, enabled in pairs(moves) do
				if typeof(moveKey) == "string" and moveKey ~= "" and typeof(enabled) == "boolean" then
					bucket[moveKey] = enabled
					hasAny = true
				end
			end
			if hasAny then out[powerId] = bucket end
		end
	end
	return out
end

local function isPowerOwnedForToggle(profile: any, powerId: string): boolean
	if profile.activeHerbId == powerId then return true end
	if profile.activePathwayId == powerId then return true end
	if typeof(profile.ownedPermHerbs) == "table" and profile.ownedPermHerbs[powerId] == true then return true end
	if typeof(profile.archivedPathways) == "table" and profile.archivedPathways[powerId] ~= nil then return true end
	return false
end

function SparringAndPresetsService.saveBuildPreset(player: any, slotName: string): (boolean, string)
	if not VALID_PRESET_SET[slotName] then return false, "Invalid preset slot. Use PvP, Boss Farm, or Naval." end
	return withTxLock(player.UserId, "SaveBuildPreset_" .. slotName, function()
		local sess = getSession(player)
		if not sess or not sess.profile then return false, "Profile not loaded." end
		if not isInSafeZone(player, sess) then return false, "Build presets can only be saved in a Safe Zone." end
		local p = sess.profile
		if typeof(p.buildPresets) ~= "table" then p.buildPresets = { PvP = {}, ["Boss Farm"] = {}, Naval = {} } end
		local stats = if typeof(p.stats) == "table" then p.stats else {}
		local record: BuildPresetRecord = {
			slotName = slotName,
			savedAt = math.floor(nowFn()),
			activeHerbId = if typeof(p.activeHerbId) == "string" then p.activeHerbId else "",
			activeCombatStyleId = if typeof(p.activeCombatStyleId) == "string" then p.activeCombatStyleId else "harbor_street_brawling",
			equippedWeapon = if typeof(p.equippedWeapon) == "string" then p.equippedWeapon else "",
			equippedAccessoryId = if typeof(p.equippedAccessoryId) == "string" then p.equippedAccessoryId else "",
			activeRelicId = if typeof(p.activeRelicId) == "string" then p.activeRelicId else "",
			statMelee = math.max(1, math.floor(tonumber(stats.Melee) or 1)),
			statDefense = math.max(1, math.floor(tonumber(stats.Defense) or 1)),
			statSword = math.max(1, math.floor(tonumber(stats.Sword) or 1)),
			statGun = math.max(1, math.floor(tonumber(stats.Gun) or 1)),
			statSpiritHerb = math.max(1, math.floor(tonumber(stats.SpiritHerb) or 1)),
			statPathwaySpirituality = math.max(1, math.floor(tonumber(stats.PathwaySpirituality) or 1)),
			statAuraResonance = math.max(1, math.floor(tonumber(stats.AuraResonance) or 1)),
			statTempoAgility = math.max(1, math.floor(tonumber(stats.TempoAgility) or 1)),
			statTenacityWillpower = math.max(1, math.floor(tonumber(stats.TenacityWillpower) or 1)),
			statPrecisionFerocity = math.max(1, math.floor(tonumber(stats.PrecisionFerocity) or 1)),
			awakenedMoveToggles = cloneAwakenedToggles(p.awakenedMoveToggles),
		}
		p.buildPresets[slotName] = record
		sess.dirty = true
		if depsPds and type(depsPds.syncClient) == "function" then pcall(depsPds.syncClient, player) end
		notify(player, string.format("Saved build preset [%s]!", slotName), Color3.fromRGB(132, 198, 152))
		return true, string.format("Saved preset %s.", slotName)
	end)
end

function SparringAndPresetsService.loadBuildPreset(player: any, slotName: string): (boolean, string)
	if not VALID_PRESET_SET[slotName] then return false, "Invalid preset slot. Use PvP, Boss Farm, or Naval." end
	return withTxLock(player.UserId, "LoadBuildPreset_" .. slotName, function()
		local sess = getSession(player)
		if not sess or not sess.profile then return false, "Profile not loaded." end
		if not isInSafeZone(player, sess) then return false, "Build presets can only be loaded in a Safe Zone." end
		if math.max(sess.combatTagUntil or 0, sess.pvpCombatTagUntil or 0, sess.pveCombatTagUntil or 0) > clockFn() then return false, "Cannot swap build preset while in combat." end
		local p = sess.profile
		if typeof(p.buildPresets) ~= "table" or typeof(p.buildPresets[slotName]) ~= "table" then return false, "No saved preset in that slot." end
		local slot = p.buildPresets[slotName]
		if typeof(slot.savedAt) ~= "number" or slot.savedAt <= 0 then return false, "Preset slot is empty." end

		local warnings: { string } = {}

		-- 1. Permanent Herb ownership validation
		if typeof(slot.activeHerbId) == "string" and slot.activeHerbId ~= "" then
			local ownedPerm = typeof(p.ownedPermHerbs) == "table" and p.ownedPermHerbs[slot.activeHerbId] == true
			if ownedPerm or p.activeHerbId == slot.activeHerbId then
				p.activeHerbId = slot.activeHerbId
			else
				table.insert(warnings, "herb unowned")
			end
		end

		-- 2. Combat Style ownership validation
		if typeof(slot.activeCombatStyleId) == "string" and slot.activeCombatStyleId ~= "" then
			local ownedStyle = slot.activeCombatStyleId == "harbor_street_brawling" or (typeof(p.ownedCombatStyles) == "table" and p.ownedCombatStyles[slot.activeCombatStyleId] == true)
			if ownedStyle then
				p.activeCombatStyleId = slot.activeCombatStyleId
			else
				table.insert(warnings, "style unowned")
			end
		end

		-- 3. Weapon ownership validation
		if typeof(slot.equippedWeapon) == "string" and slot.equippedWeapon ~= "" then
			if typeof(p.ownedWeapons) == "table" and p.ownedWeapons[slot.equippedWeapon] == true then
				p.equippedWeapon = slot.equippedWeapon
			else
				table.insert(warnings, "weapon unowned")
			end
		end

		-- 4. Accessory ownership validation (standard OR boss accessory table)
		if typeof(slot.equippedAccessoryId) == "string" and slot.equippedAccessoryId ~= "" then
			local ownedStd = typeof(p.ownedAccessories) == "table" and p.ownedAccessories[slot.equippedAccessoryId] == true
			local ownedBoss = typeof(p.ownedBossAccessories) == "table" and p.ownedBossAccessories[slot.equippedAccessoryId] == true
			if ownedStd or ownedBoss then
				p.equippedAccessoryId = slot.equippedAccessoryId
			else
				table.insert(warnings, "accessory unowned")
			end
		elseif slot.equippedAccessoryId == "" then
			p.equippedAccessoryId = nil
		end

		-- 5. Bound Relic ownership validation
		if typeof(slot.activeRelicId) == "string" and slot.activeRelicId ~= "" then
			if typeof(p.ownedRelics) == "table" and p.ownedRelics[slot.activeRelicId] == true then
				p.activeRelicId = slot.activeRelicId
			else
				table.insert(warnings, "relic unowned")
			end
		elseif slot.activeRelicId == "" then
			p.activeRelicId = nil
		end

		-- 6. Stat allocation validation (finite integers, per-Sea STAT_CAP, never exceeds total budget)
		local maxSeaId = 1
		if typeof(p.currentSeaId) == "number" then maxSeaId = math.max(maxSeaId, math.clamp(math.floor(p.currentSeaId), 1, 3)) end
		if typeof(p.unlockedSeas) == "table" then
			if p.unlockedSeas.sea3 == true then
				maxSeaId = 3
			elseif p.unlockedSeas.sea2 == true then
				maxSeaId = math.max(maxSeaId, 2)
			end
		end
		local statsCap = 2500
		local getCapFn: ((number) -> number)? = if depsStatConfig and type(depsStatConfig.getStatCapForSea) == "function" then depsStatConfig.getStatCapForSea else nil
		if getCapFn then
			local seaCap = getCapFn(maxSeaId)
			if type(seaCap) == "number" and seaCap == seaCap and seaCap ~= math.huge then statsCap = math.max(1, math.floor(seaCap)) end
		elseif depsStatConfig and type(depsStatConfig.STAT_CAP) == "number" and depsStatConfig.STAT_CAP == depsStatConfig.STAT_CAP and depsStatConfig.STAT_CAP ~= math.huge then
			statsCap = math.max(1, math.floor(depsStatConfig.STAT_CAP))
		end
		if typeof(p.stats) ~= "table" then p.stats = {} end
		local rawFreePts = tonumber(p.statPoints)
		local freePts = if rawFreePts and rawFreePts == rawFreePts and rawFreePts ~= math.huge and rawFreePts ~= -math.huge then math.max(0, math.floor(rawFreePts)) else 0
		local totalBudget = computeStatTotal(p.stats) + freePts
		local requestedStats: { [string]: number } = {}
		local requestedInvested = 0
		local statsValid = true
		for _, entry in ipairs(STAT_FIELD_MAP) do
			local rawVal = slot[entry.presetKey]
			if rawVal == nil then
				requestedStats[entry.profileKey] = 1
			elseif not isFiniteInt(rawVal) or rawVal < 1 or rawVal > statsCap then
				statsValid = false
				break
			else
				requestedStats[entry.profileKey] = rawVal
				requestedInvested += (rawVal - 1)
			end
		end
		if not statsValid then
			table.insert(warnings, "stats invalid")
		elseif requestedInvested <= totalBudget then
			for _, entry in ipairs(STAT_FIELD_MAP) do
				p.stats[entry.profileKey] = requestedStats[entry.profileKey]
			end
			p.statPoints = totalBudget - requestedInvested
		else
			table.insert(warnings, "stats exceed budget")
		end

		-- 7. Awakened move toggles (live ownership checks; flat non-branching keys)
		if typeof(slot.awakenedMoveToggles) == "table" then
			local validatedToggles: { [string]: { [string]: boolean } } = {}
			local skippedUnownedToggle = false
			for powerId, moves in pairs(slot.awakenedMoveToggles) do
				if typeof(powerId) == "string" and powerId ~= "" and typeof(moves) == "table" then
					if isPowerOwnedForToggle(p, powerId) then
						local bucket: { [string]: boolean } = {}
						local hasAny = false
						for moveKey, enabled in pairs(moves) do
							if typeof(moveKey) == "string" and moveKey ~= "" and typeof(enabled) == "boolean" then
								bucket[moveKey] = enabled
								hasAny = true
							end
						end
						if hasAny then validatedToggles[powerId] = bucket end
					else
						skippedUnownedToggle = true
					end
				end
			end
			p.awakenedMoveToggles = validatedToggles
			if skippedUnownedToggle then table.insert(warnings, "awakened toggle unowned") end
		end

		sess.dirty = true
		if depsPds and type(depsPds.applyDerivedStats) == "function" then pcall(depsPds.applyDerivedStats, player, true) end
		if depsPds and type(depsPds.syncClient) == "function" then pcall(depsPds.syncClient, player) end

		local msg = if #warnings > 0 then string.format("Loaded [%s] (skipped: %s).", slotName, table.concat(warnings, ", ")) else string.format("Loaded build preset [%s]!", slotName)
		notify(player, msg, Color3.fromRGB(132, 198, 152))
		return true, msg
	end)
end

function SparringAndPresetsService.handleGenreAction(player: any, payload: any): (boolean, string)
	if not player or typeof(payload) ~= "table" then return false, "Invalid genre action." end
	local rateLimitFn: ((string, number, number, number) -> boolean)? = if depsSanitizer and type(depsSanitizer.checkRateLimit) == "function" then depsSanitizer.checkRateLimit else nil
	if rateLimitFn and not rateLimitFn("GenrePresetAction", player.UserId, 6, 2.0) then return false, "Rate limited." end
	local action = payload.action
	if action == "SaveBuildPreset" and typeof(payload.slotName) == "string" then
		return SparringAndPresetsService.saveBuildPreset(player, payload.slotName)
	elseif action == "LoadBuildPreset" and typeof(payload.slotName) == "string" then
		return SparringAndPresetsService.loadBuildPreset(player, payload.slotName)
	end
	return false, "Unhandled preset action."
end

function SparringAndPresetsService.clearPlayer(userId: number)
	pendingInvites[userId] = nil
	pendingAllyConsents[userId] = nil
	for allyUid, consent in pairs(pendingAllyConsents) do
		if consent.forUserId == userId then pendingAllyConsents[allyUid] = nil end
	end
	for targetUid, inv in pairs(pendingInvites) do
		if inv.fromUserId == userId then pendingInvites[targetUid] = nil end
	end
	local matchId = userToMatchId[userId]
	if matchId then
		local match = activeMatches[matchId]
		local winner = if match and teamContains(match.teamA, userId) then "TeamB" else "TeamA"
		endMatch(matchId, "Disconnect", winner)
	end
end

function SparringAndPresetsService.init(deps: Deps?)
	if deps then
		local d = deps :: any
		if deps.players or d.Players then depsPlayers = deps.players or d.Players end
		if deps.remotes or d.Remotes then depsRemotes = deps.remotes or d.Remotes end
		if deps.playerDataService or d.PlayerDataService then depsPds = deps.playerDataService or d.PlayerDataService end
		if deps.remoteSanitizer or d.RemoteSanitizer then depsSanitizer = deps.remoteSanitizer or d.RemoteSanitizer end
		if deps.islands or d.Islands then depsIslands = deps.islands or d.Islands end
		if deps.statConfig or d.StatConfig then depsStatConfig = deps.statConfig or d.StatConfig end
		if deps.collectionService or d.CollectionService then depsCollection = deps.collectionService or d.CollectionService end
		if deps.abilityCooldownService or d.AbilityCooldownService then depsCooldown = deps.abilityCooldownService or d.AbilityCooldownService end
		if deps.marqueeSetPieceService or d.MarqueeSetPieceService then depsMarquee = deps.marqueeSetPieceService or d.MarqueeSetPieceService end
		if deps.nowFn then nowFn = deps.nowFn end
		if deps.clockFn then clockFn = deps.clockFn end
	end
	resolveDefaultDeps()

	if initialized then return end
	initialized = true

	if depsRemotes and type(depsRemotes.getEvent) == "function" then
		pcall(function()
			local sparEv = depsRemotes.getEvent("SparringAction")
			sparEv.OnServerEvent:Connect(function(player: any, payload: any)
				local ok, msg = SparringAndPresetsService.handleSparringAction(player, payload)
				if not ok and msg ~= "" then notify(player, msg, Color3.fromRGB(204, 118, 108)) end
			end)
		end)
	end
end

return SparringAndPresetsService
