--!strict
-- Server-Authoritative Post-Use Effective Ability Cooldown Service.
--   * Zero-trust developer exemption via AdminRBACService.isAuthorizedDeveloper(player)
--   * Default 0.0s cooldown for developers (dev_cd_sim = false), with 0.03s anti-double-packet guard
--   * True 2-state lifecycle: InUseLock -> CommitPostUseCooldown (using Workspace:GetServerTimeNow())
--   * Pre-hitbox interrupt grace recovery (<= 1.5s or 25% of EffectiveCD)
--   * Anti-swap persistence keyed by [UserId][SkillUid], never by Tool instances
--   * PvE death clears CDs; PvP death keeps active endServerTime timers

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CooldownCalculator = require(Shared:WaitForChild("CooldownCalculator"))
local CooldownConfig = require(Shared:WaitForChild("CooldownConfig"))
local Remotes = require(Shared:WaitForChild("Remotes"))

local AdminRBACService = require(script.Parent:WaitForChild("AdminRBACService"))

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

local AbilityCooldownService = {}

local playerCooldowns: { [number]: { [string]: CooldownEntry } } = {}
local devSimulateCooldowns: { [number]: boolean } = {}
local tokenBuckets: { [number]: TokenBucket } = {}
local initialized = false

local function getServerNow(): number
	if Workspace and type((Workspace :: any).GetServerTimeNow) == "function" then
		return Workspace:GetServerTimeNow()
	end
	return os.clock()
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
	local ok, ev = pcall(Remotes.getEvent, "CooldownSync")
	if ok and ev and player.Parent then
		pcall(function()
			ev:FireClient(player, payload)
		end)
	end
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
	fireSync(player, {
		kind = "Cancel",
		skillUid = skillUid,
		inUse = false,
		endServerTime = entry.endServerTime,
		totalDuration = entry.totalDuration,
		devExempt = AbilityCooldownService.isDeveloperExempt(player),
	})
end

function AbilityCooldownService.isInUse(player: Player, skillUid: string): boolean
	if AbilityCooldownService.isDeveloperExempt(player) then
		return false
	end
	local map = playerCooldowns[player.UserId]
	local entry = if map then map[skillUid] else nil
	return entry ~= nil and entry.isInUse == true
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

function AbilityCooldownService.cleanupPlayer(player: Player)
	local uid = player.UserId
	playerCooldowns[uid] = nil
	devSimulateCooldowns[uid] = nil
	tokenBuckets[uid] = nil
end

function AbilityCooldownService.init()
	if initialized then
		return
	end
	initialized = true
	if Players.PlayerRemoving then
		Players.PlayerRemoving:Connect(function(plr: Player)
			AbilityCooldownService.cleanupPlayer(plr)
		end)
	end
end

return AbilityCooldownService
