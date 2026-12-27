--!strict
-- Server-Authoritative Post-Use Effective Ability Cooldown Service.
--   * Zero-trust developer exemption via AdminRBACService.isAuthorizedDeveloper(player)
--   * Default 0.0s cooldown for developers (dev_cd_sim = false), with 0.03s anti-double-packet guard
--   * True 2-state lifecycle: InUseLock -> CommitPostUseCooldown (using Workspace:GetServerTimeNow())
--   * MAX_IN_USE_LOCK_SEC = 12.0 failsafe expiry + forced clear on PlayerRemoving, Humanoid.Died, and hotbar unequip
--   * Pre-hitbox interrupt grace recovery (<= 1.5s or 25% of EffectiveCD)
--   * Anti-swap persistence keyed by [userId][skillUid], never by Tool instances
--   * PvE death clears CDs; PvP death keeps active endServerTime timers

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CooldownCalculator = require(Shared:WaitForChild("CooldownCalculator"))
local CooldownConfig = require(Shared:WaitForChild("CooldownConfig"))
local Remotes = require(Shared:WaitForChild("Remotes"))

local AdminRBACService = require(script.Parent:WaitForChild("AdminRBACService"))

local BinaryPacketCodec: any = nil
do
	local codecMod = Shared:FindFirstChild("BinaryPacketCodec")
	if codecMod then
		local ok, mod = pcall(require, codecMod)
		if ok then
			BinaryPacketCodec = mod
		end
	end
end

local RemoteSanitizer: any = nil
do
	local rsMod = Shared:FindFirstChild("RemoteSanitizer")
	if rsMod then
		local ok, mod = pcall(require, rsMod)
		if ok then
			RemoteSanitizer = mod
		end
	end
end

local function assertBinaryBuf(buf: any, maxBytes: number): boolean
	if RemoteSanitizer and type(RemoteSanitizer.assertBinaryBuffer) == "function" then
		return RemoteSanitizer.assertBinaryBuffer(buf, maxBytes)
	end
	if typeof(buf) ~= "buffer" then
		return false
	end
	local ok, n = pcall(buffer.len, buf)
	return ok and type(n) == "number" and n > 0 and n <= maxBytes
end

local function getUnreliableCooldownEvent(): any?
	local fn = (Remotes :: any).getUnreliableEvent
	if type(fn) ~= "function" then
		return nil
	end
	local ok, ev = pcall(fn, "CooldownSyncUnreliable")
	if ok then
		return ev
	end
	return nil
end

export type CooldownEntry = {
	endServerTime: number,
	totalDuration: number,
	isInUse: boolean,
	startedAt: number,
	lastDevCastAt: number,
}

type TokenBucket = {
	tokens: number,
	lastRefill: number,
}

local MAX_IN_USE_LOCK_SEC = CooldownConfig.MAX_IN_USE_LOCK_SEC or 12.0

local AbilityCooldownService = {}
AbilityCooldownService.MAX_IN_USE_LOCK_SEC = MAX_IN_USE_LOCK_SEC

local playerCooldowns: { [number]: { [string]: CooldownEntry } } = {}
local devSimulateCooldowns: { [number]: boolean } = {}
local tokenBuckets: { [number]: TokenBucket } = {}
local charConns: { [number]: { RBXScriptConnection } } = {}
local initialized = false

local function getServerNow(): number
	if Workspace and type((Workspace :: any).GetServerTimeNow) == "function" then
		return Workspace:GetServerTimeNow()
	end
	return os.clock()
end

local function hashSkillUid(skillUid: string): number
	local h = 2166136261
	for i = 1, #skillUid do
		h = bit32.bxor(h, string.byte(skillUid, i))
		h = (h * 16777619) % 4294967296
	end
	return h
end

local function getEntry(userId: number, skillUid: string): CooldownEntry
	local map = playerCooldowns[userId]
	if not map then
		map = {}
		playerCooldowns[userId] = map
	end
	local entry = map[skillUid]
	if not entry then
		entry = {
			endServerTime = 0,
			totalDuration = 0,
			isInUse = false,
			startedAt = 0,
			lastDevCastAt = -10,
		}
		map[skillUid] = entry
	end
	return entry
end

local function fireSync(player: Player, payload: { [string]: any })
	local binaryPkt: buffer? = nil
	if BinaryPacketCodec and type(BinaryPacketCodec.packCooldownSync) == "function" and typeof(payload.skillUid) == "string" then
		local flags = if payload.inUse then 1 else 0
		if payload.devExempt then
			flags += 2
		end
		local okPack, pkt = pcall(BinaryPacketCodec.packCooldownSync, hashSkillUid(payload.skillUid), tonumber(payload.endServerTime) or 0, flags)
		if okPack and pkt and assertBinaryBuf(pkt, 10) then
			binaryPkt = pkt
			payload.packet = pkt
		end
	end
	if binaryPkt and player.Parent then
		local unrelEv = getUnreliableCooldownEvent()
		if unrelEv then
			pcall(function()
				unrelEv:FireClient(player, binaryPkt)
			end)
		end
	end
	local ok, ev = pcall(Remotes.getEvent, "CooldownSync")
	if ok and ev and player.Parent then
		pcall(function()
			ev:FireClient(player, payload)
		end)
	end
end

local function expireStaleInUseLock(player: Player, skillUid: string, entry: CooldownEntry, now: number): boolean
	if not entry.isInUse then
		return false
	end
	if entry.startedAt <= 0 then
		entry.startedAt = now
		return false
	end
	if (now - entry.startedAt) >= MAX_IN_USE_LOCK_SEC then
		entry.isInUse = false
		entry.startedAt = 0
		fireSync(player, {
			kind = "Cancel",
			skillUid = skillUid,
			inUse = false,
			endServerTime = entry.endServerTime,
			totalDuration = entry.totalDuration,
			devExempt = AbilityCooldownService.isDeveloperExempt(player),
		})
		return true
	end
	return false
end

function AbilityCooldownService.getServerTimeNow(): number
	return getServerNow()
end

function AbilityCooldownService.isDeveloperExempt(player: Player): boolean
	if not AdminRBACService.isAuthorizedDeveloper(player) then
		return false
	end
	return devSimulateCooldowns[player.UserId] ~= true
end

function AbilityCooldownService.isDevSimulatingCooldowns(player: Player): boolean
	return devSimulateCooldowns[player.UserId] == true
end

function AbilityCooldownService.checkRateLimit(player: Player): boolean
	if AbilityCooldownService.isDeveloperExempt(player) then
		return true
	end
	local now = getServerNow()
	local b = tokenBuckets[player.UserId]
	if not b then
		b = { tokens = CooldownConfig.TOKEN_BUCKET_BURST, lastRefill = now }
		tokenBuckets[player.UserId] = b
	end
	local dt = math.max(0, now - b.lastRefill)
	b.lastRefill = now
	b.tokens = math.min(CooldownConfig.TOKEN_BUCKET_BURST, b.tokens + dt * CooldownConfig.TOKEN_BUCKET_REFILL_PER_SEC)
	if b.tokens < 1 then
		return false
	end
	b.tokens -= 1
	return true
end

function AbilityCooldownService.canStart(player: Player, skillUid: string): (boolean, number, string)
	local now = getServerNow()
	local entry = getEntry(player.UserId, skillUid)
	if AbilityCooldownService.isDeveloperExempt(player) then
		if (now - entry.lastDevCastAt) < CooldownConfig.REENTRANCY_GUARD_SEC then
			return false, 0, "ReentrancyGuard"
		end
		return true, 0, "DevExempt"
	end
	expireStaleInUseLock(player, skillUid, entry, now)
	if entry.isInUse then
		return false, 0, "InUse"
	end
	if now < entry.endServerTime then
		return false, entry.endServerTime - now, "OnCooldown"
	end
	return true, 0, "Ready"
end

function AbilityCooldownService.beginUse(player: Player, skillUid: string): boolean
	local allowed, _rem, _reason = AbilityCooldownService.canStart(player, skillUid)
	if not allowed then
		return false
	end
	local now = getServerNow()
	local entry = getEntry(player.UserId, skillUid)
	entry.lastDevCastAt = now
	if AbilityCooldownService.isDeveloperExempt(player) then
		-- Developers remain unlocked for instant re-cast after the 0.03s re-entrancy guard
		return true
	end
	entry.isInUse = true
	entry.startedAt = now
	fireSync(player, {
		kind = "InUse",
		skillUid = skillUid,
		inUse = true,
		devExempt = false,
	})
	return true
end

function AbilityCooldownService.commitPostUse(player: Player, skillUid: string, effectiveCd: number): number
	local now = getServerNow()
	local entry = getEntry(player.UserId, skillUid)
	entry.isInUse = false
	entry.startedAt = 0
	if AbilityCooldownService.isDeveloperExempt(player) then
		entry.endServerTime = 0
		entry.totalDuration = 0
		fireSync(player, {
			kind = "Cooldown",
			skillUid = skillUid,
			endServerTime = 0,
			totalDuration = 0,
			inUse = false,
			devExempt = true,
		})
		return 0
	end
	local dur = math.max(0, tonumber(effectiveCd) or 0)
	local endTime = if dur > 0 then now + dur else 0
	entry.endServerTime = endTime
	entry.totalDuration = dur
	fireSync(player, {
		kind = "Cooldown",
		skillUid = skillUid,
		endServerTime = endTime,
		totalDuration = dur,
		inUse = false,
		devExempt = false,
	})
	return endTime
end

function AbilityCooldownService.commitInterruptGrace(player: Player, skillUid: string, effectiveCd: number): number
	local grace = CooldownCalculator.ComputeInterruptGrace(effectiveCd)
	return AbilityCooldownService.commitPostUse(player, skillUid, grace)
end

function AbilityCooldownService.cancelUse(player: Player, skillUid: string)
	local map = playerCooldowns[player.UserId]
	local entry = if map then map[skillUid] else nil
	if not entry then
		return
	end
	entry.isInUse = false
	entry.startedAt = 0
	fireSync(player, {
		kind = "Cancel",
		skillUid = skillUid,
		inUse = false,
		endServerTime = entry.endServerTime,
		totalDuration = entry.totalDuration,
		devExempt = AbilityCooldownService.isDeveloperExempt(player),
	})
end

function AbilityCooldownService.clearInUseLocks(player: Player, skillPrefix: string?)
	local map = playerCooldowns[player.UserId]
	if not map then
		return
	end
	local devExempt = AbilityCooldownService.isDeveloperExempt(player)
	for uid, entry in pairs(map) do
		if entry.isInUse and (not skillPrefix or string.sub(uid, 1, #skillPrefix) == skillPrefix) then
			entry.isInUse = false
			entry.startedAt = 0
			fireSync(player, {
				kind = "Cancel",
				skillUid = uid,
				inUse = false,
				endServerTime = entry.endServerTime,
				totalDuration = entry.totalDuration,
				devExempt = devExempt,
			})
		end
	end
end

-- Forced InUseLock cleanup on hotbar slot switch/unequip (preserves active endServerTime timers)
function AbilityCooldownService.onHotbarUnequip(player: Player, previousSlot: number?)
	if typeof(previousSlot) == "number" and previousSlot >= 1 then
		AbilityCooldownService.clearInUseLocks(player, string.format("Slot%d_", math.floor(previousSlot)))
	else
		AbilityCooldownService.clearInUseLocks(player, nil)
	end
end

local function resolveUserIdAndPlayer(playerOrUserId: Player | number): (number?, Player?)
	if typeof(playerOrUserId) == "number" then
		local uid = playerOrUserId
		local plr: Player? = nil
		if Players and type(Players.GetPlayerByUserId) == "function" then
			local ok, found = pcall(function()
				return Players:GetPlayerByUserId(uid)
			end)
			if ok and found then
				plr = found
			end
		end
		return uid, plr
	elseif playerOrUserId ~= nil and type((playerOrUserId :: any).UserId) == "number" then
		return (playerOrUserId :: any).UserId, playerOrUserId :: Player
	end
	return nil, nil
end

-- Releases a specific skillUid InUseLock (or all InUseLocks if skillUid is nil) without starting a full cooldown
function AbilityCooldownService.releaseInUseLock(playerOrUserId: Player | number, skillUid: string?): number
	local uid, plr = resolveUserIdAndPlayer(playerOrUserId)
	if not uid then
		return 0
	end
	local map = playerCooldowns[uid]
	if not map then
		return 0
	end
	local devExempt = if plr then AbilityCooldownService.isDeveloperExempt(plr) else false
	local released = 0
	if typeof(skillUid) == "string" and skillUid ~= "" then
		local entry = map[skillUid]
		if entry and entry.isInUse then
			entry.isInUse = false
			entry.startedAt = 0
			released = 1
			if plr then
				fireSync(plr, {
					kind = "Cancel",
					skillUid = skillUid,
					inUse = false,
					endServerTime = entry.endServerTime,
					totalDuration = entry.totalDuration,
					devExempt = devExempt,
				})
			end
		end
	else
		for keyUid, entry in pairs(map) do
			if entry.isInUse then
				entry.isInUse = false
				entry.startedAt = 0
				released += 1
				if plr then
					fireSync(plr, {
						kind = "Cancel",
						skillUid = keyUid,
						inUse = false,
						endServerTime = entry.endServerTime,
						totalDuration = entry.totalDuration,
						devExempt = devExempt,
					})
				end
			end
		end
	end
	return released
end

-- Clears all cooldowns and InUseLocks cleanly for sparring ring exit / match end
function AbilityCooldownService.resetCooldownsForSpar(playerOrUserId: Player | number)
	local uid, plr = resolveUserIdAndPlayer(playerOrUserId)
	if not uid then
		return
	end
	local map = playerCooldowns[uid]
	if map then
		for _, entry in pairs(map) do
			entry.isInUse = false
			entry.startedAt = 0
			entry.endServerTime = 0
			entry.totalDuration = 0
		end
	end
	playerCooldowns[uid] = {}
	if plr then
		fireSync(plr, {
			kind = "ClearAll",
			devExempt = AbilityCooldownService.isDeveloperExempt(plr),
			simulatePlayerCooldowns = devSimulateCooldowns[uid] == true,
		})
	end
end

function AbilityCooldownService.isInUse(player: Player, skillUid: string): boolean
	if AbilityCooldownService.isDeveloperExempt(player) then
		return false
	end
	local map = playerCooldowns[player.UserId]
	local entry = if map then map[skillUid] else nil
	if not entry or not entry.isInUse then
		return false
	end
	expireStaleInUseLock(player, skillUid, entry, getServerNow())
	return entry.isInUse == true
end

function AbilityCooldownService.getRemainingAtTime(player: Player, skillUid: string, futureServerTime: number?): number
	if AbilityCooldownService.isDeveloperExempt(player) then
		return 0
	end
	local map = playerCooldowns[player.UserId]
	local entry = if map then map[skillUid] else nil
	if not entry then
		return 0
	end
	local t = futureServerTime or getServerNow()
	return math.max(0, entry.endServerTime - t)
end

function AbilityCooldownService.getEndServerTime(player: Player, skillUid: string): number
	if AbilityCooldownService.isDeveloperExempt(player) then
		return 0
	end
	local map = playerCooldowns[player.UserId]
	local entry = if map then map[skillUid] else nil
	return if entry then entry.endServerTime else 0
end

function AbilityCooldownService.syncBypassState(player: Player)
	fireSync(player, {
		kind = "BypassState",
		devExempt = AbilityCooldownService.isDeveloperExempt(player),
		simulatePlayerCooldowns = devSimulateCooldowns[player.UserId] == true,
	})
end

function AbilityCooldownService.sendSnapshot(player: Player)
	local now = getServerNow()
	local map = playerCooldowns[player.UserId]
	local timers: { [string]: { endServerTime: number, totalDuration: number, isInUse: boolean } } = {}
	if map and not AbilityCooldownService.isDeveloperExempt(player) then
		for uid, entry in pairs(map) do
			expireStaleInUseLock(player, uid, entry, now)
			if entry.isInUse or entry.endServerTime > now then
				timers[uid] = {
					endServerTime = entry.endServerTime,
					totalDuration = entry.totalDuration,
					isInUse = entry.isInUse,
				}
			end
		end
	end
	fireSync(player, {
		kind = "Snapshot",
		timers = timers,
		devExempt = AbilityCooldownService.isDeveloperExempt(player),
		simulatePlayerCooldowns = devSimulateCooldowns[player.UserId] == true,
	})
end

function AbilityCooldownService.clearAll(player: Player)
	playerCooldowns[player.UserId] = {}
	fireSync(player, {
		kind = "ClearAll",
		devExempt = AbilityCooldownService.isDeveloperExempt(player),
		simulatePlayerCooldowns = devSimulateCooldowns[player.UserId] == true,
	})
end

function AbilityCooldownService.onPlayerRespawn(player: Player, wasPvpDeath: boolean)
	local map = playerCooldowns[player.UserId]
	if not map then
		AbilityCooldownService.syncBypassState(player)
		return
	end
	if not wasPvpDeath then
		-- PvE death clears all active cooldowns
		AbilityCooldownService.clearAll(player)
		return
	end
	-- PvP death clears stuck InUse locks while preserving active endServerTime timers
	for _, entry in pairs(map) do
		entry.isInUse = false
		entry.startedAt = 0
	end
	AbilityCooldownService.sendSnapshot(player)
end

function AbilityCooldownService.setDevSimulateCooldowns(player: Player, enabled: boolean): boolean
	if not AdminRBACService.isAuthorizedDeveloper(player) then
		return false
	end
	local flag = enabled == true
	devSimulateCooldowns[player.UserId] = flag
	if not flag then
		-- Returning to default exempt mode immediately clears simulated locks
		playerCooldowns[player.UserId] = {}
		fireSync(player, {
			kind = "ClearAll",
			devExempt = true,
			simulatePlayerCooldowns = false,
		})
	else
		AbilityCooldownService.syncBypassState(player)
	end
	return true
end

local function disconnectCharConns(userId: number)
	local list = charConns[userId]
	if list then
		for _, conn in ipairs(list) do
			conn:Disconnect()
		end
		charConns[userId] = nil
	end
end

local function bindPlayerLifecycle(player: Player)
	disconnectCharConns(player.UserId)
	local list: { RBXScriptConnection } = {}
	charConns[player.UserId] = list

	local function onCharacter(char: Model)
		local hum = char:FindFirstChildOfClass("Humanoid") or char:WaitForChild("Humanoid", 3)
		if hum and hum:IsA("Humanoid") and hum.Parent then
			table.insert(list, hum.Died:Connect(function()
				AbilityCooldownService.clearInUseLocks(player, nil)
			end))
		end
	end

	if player.Character then
		task.spawn(onCharacter, player.Character)
	end
	if player.CharacterAdded then
		table.insert(list, player.CharacterAdded:Connect(onCharacter))
	end
	if player.CharacterRemoving then
		table.insert(list, player.CharacterRemoving:Connect(function()
			AbilityCooldownService.clearInUseLocks(player, nil)
		end))
	end
end

function AbilityCooldownService.cleanupPlayer(player: Player)
	local uid = player.UserId
	disconnectCharConns(uid)
	playerCooldowns[uid] = nil
	devSimulateCooldowns[uid] = nil
	tokenBuckets[uid] = nil
end

function AbilityCooldownService.init()
	if initialized then
		return
	end
	initialized = true
	if type(Players.GetPlayers) == "function" then
		for _, plr in ipairs(Players:GetPlayers()) do
			bindPlayerLifecycle(plr)
		end
	end
	if Players.PlayerAdded then
		Players.PlayerAdded:Connect(function(plr: Player)
			bindPlayerLifecycle(plr)
		end)
	end
	if Players.PlayerRemoving then
		Players.PlayerRemoving:Connect(function(plr: Player)
			AbilityCooldownService.cleanupPlayer(plr)
		end)
	end
end

return AbilityCooldownService
