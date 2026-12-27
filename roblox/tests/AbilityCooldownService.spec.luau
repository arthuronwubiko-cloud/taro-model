--!nonstrict
-- Comprehensive 4-Group Unit & Integration Spec for the Server-Authoritative
-- Post-Use Effective Ability Cooldown System (Players Only — Developers Exempt).
-- Executed headlessly via roblox/tests/run_cooldown_spec.py (live src/ bundled).

local virtualServerTime = 1000.0
local isStudioMock = false
local creatorIdMock = 1001
local firedEvents = {}

local function makeSignal()
	local conns = {}
	return {
		Connect = function(_, fn)
			local c = { Connected = true, _fn = fn }
			function c:Disconnect() self.Connected = false end
			table.insert(conns, c)
			return c
		end,
		Fire = function(_, ...)
			for _, c in ipairs(conns) do
				if c.Connected then c._fn(...) end
			end
		end,
	}
end

local function makeEvent(name)
	local ev = { Name = name, OnClientEvent = makeSignal(), OnServerEvent = makeSignal() }
	function ev:FireClient(player, payload)
		table.insert(firedEvents, { event = name, player = player.UserId, payload = payload })
		self.OnClientEvent:Fire(payload)
	end
	function ev:FireAllClients(payload)
		table.insert(firedEvents, { event = name, player = "ALL", payload = payload })
	end
	return ev
end

local eventMap = {}
local MockRemotes = {
	getEvent = function(name)
		if not eventMap[name] then
			eventMap[name] = makeEvent(name)
		end
		return eventMap[name]
	end,
	getFolder = function()
		return { Name = "TarosRemotes" }
	end,
}

local function makeMockInstance(className, name)
	local attrs = {}
	local children = {}
	local inst = { ClassName = className, Name = name or className, Parent = nil }
	function inst:SetAttribute(k, v) attrs[k] = v end
	function inst:GetAttribute(k) return attrs[k] end
	function inst:FindFirstChild(n) return children[n] end
	function inst:WaitForChild(n) return children[n] end
	function inst:FindFirstChildOfClass(c)
		for _, ch in pairs(children) do
			if ch.ClassName == c then return ch end
		end
		return nil
	end
	function inst:IsA(c) return self.ClassName == c end
	function inst:Destroy() self.Parent = nil end
	inst._children = children
	return inst
end

local playerRemovingSig = makeSignal()
local playersList = {}

local PlayersMock = {
	PlayerRemoving = playerRemovingSig,
	GetPlayers = function() return playersList end,
	GetPlayerByUserId = function(_, uid)
		for _, p in ipairs(playersList) do
			if p.UserId == uid then return p end
		end
		return nil
	end,
}

local WorkspaceMock = {
	GetServerTimeNow = function() return virtualServerTime end,
}

local RunServiceMock = {
	IsStudio = function() return isStudioMock end,
	IsServer = function() return true end,
	IsClient = function() return false end,
}

local GroupServiceMock = {
	GetGroupsAsync = function() return {} end,
}

local HttpServiceMock = {
	JSONEncode = function(_, v) return tostring(v) end,
	JSONDecode = function(_, s) return {} end,
}

local DataStoreServiceMock = {
	GetDataStore = function()
		return {
			GetAsync = function() return nil end,
			SetAsync = function() error("FORBIDDEN DataStore write in cooldown spec") end,
			UpdateAsync = function() error("FORBIDDEN DataStore write in cooldown spec") end,
		}
	end,
}

local ReplicatedStorageMock = makeMockInstance("ReplicatedStorage", "ReplicatedStorage")
local SharedDir = makeMockInstance("Folder", "Shared")
local ServerDir = makeMockInstance("Folder", "Server")
ReplicatedStorageMock._children.Shared = SharedDir

local __g = getfenv(0)
local __mods = __g.__SANDBOX_MODULES
local __dirs = __g.__SANDBOX_MODULE_DIRS
local __cache = { Remotes = MockRemotes }

local function makeDirProxy(dirName)
	local p = { Name = dirName, __mockDir = true }
	function p:WaitForChild(n) return n end
	function p:FindFirstChild(n)
		if __mods[n] or __cache[n] then return n end
		return nil
	end
	return p
end

local sharedProxy = makeDirProxy("Shared")
local pathwaysProxy = makeDirProxy("Pathways")
local serverProxy = makeDirProxy("Server")
SharedDir.WaitForChild = function(_, n)
	if n == "Pathways" then return pathwaysProxy end
	return n
end
SharedDir.FindFirstChild = function(_, n)
	if n == "Pathways" then return pathwaysProxy end
	if __mods[n] or __cache[n] then return n end
	return nil
end

__g.game = {
	CreatorId = creatorIdMock,
	CreatorType = { Name = "User" },
	GetService = function(_, sName)
		if sName == "Players" then return PlayersMock end
		if sName == "Workspace" then return WorkspaceMock end
		if sName == "RunService" then return RunServiceMock end
		if sName == "ReplicatedStorage" then return ReplicatedStorageMock end
		if sName == "GroupService" then return GroupServiceMock end
		if sName == "HttpService" then return HttpServiceMock end
		if sName == "DataStoreService" then return DataStoreServiceMock end
		return makeMockInstance("Folder", sName)
	end,
}

__g.Enum = {
	CreatorType = { User = { Name = "User" }, Group = { Name = "Group" } },
	ApplyStrokeMode = { Border = "Border" },
	Font = { GothamBlack = "GothamBlack", GothamBold = "GothamBold" },
	TextXAlignment = { Left = "Left", Center = "Center", Right = "Right" },
}

__g.Color3 = {
	fromRGB = function(r, g, b) return { R = r / 255, G = g / 255, B = b / 255 } end,
	new = function(r, g, b) return { R = r, G = g, B = b } end,
}
__g.Vector2 = { new = function(x, y) return { X = x or 0, Y = y or 0 } end }
__g.Vector3 = {
	new = function(x, y, z) return { X = x or 0, Y = y or 0, Z = z or 0, Magnitude = math.sqrt((x or 0)^2 + (y or 0)^2 + (z or 0)^2) } end,
}
__g.UDim = { new = function(s, o) return { Scale = s, Offset = o } end }
__g.UDim2 = {
	new = function(sx, ox, sy, oy) return { X = { Scale = sx, Offset = ox }, Y = { Scale = sy, Offset = oy } } end,
	fromScale = function(sx, sy) return { X = { Scale = sx, Offset = 0 }, Y = { Scale = sy, Offset = 0 } } end,
	fromOffset = function(ox, oy) return { X = { Scale = 0, Offset = ox }, Y = { Scale = 0, Offset = oy } } end,
}
__g.typeof = function(v)
	if type(v) == "table" and v._isInstance then return "Instance" end
	return type(v)
end
__g.Instance = {
	new = function(cn)
		local i = makeMockInstance(cn, cn)
		i._isInstance = true
		return i
	end,
}

__g.require = function(target)
	local leaf = if type(target) == "string" then target elseif type(target) == "table" then target.Name else nil
	if not leaf then error("Cannot require " .. tostring(target)) end
	if __cache[leaf] ~= nil then return __cache[leaf] end
	local fn = __mods[leaf]
	if not fn then error("Missing module in cooldown spec: " .. tostring(leaf)) end
	local prevScript = __g.script
	local dir = __dirs[leaf]
	__g.script = {
		Name = leaf,
		Parent = if dir == "server" then serverProxy else sharedProxy,
	}
	setfenv(fn, __g)
	local res = fn()
	__g.script = prevScript
	__cache[leaf] = res
	return res
end

local function makePlayer(uid, name)
	local p = makeMockInstance("Player", name)
	p._isInstance = true
	p.UserId = uid
	p.Parent = PlayersMock
	p.Character = nil
	function p:GetRankInGroup() return 0 end
	table.insert(playersList, p)
	return p
end

local passed = 0
local failed = 0
local function check(cond, label, detail)
	if cond then
		passed += 1
	else
		failed += 1
		print(string.format("[FAIL] %s -- %s", label, tostring(detail or "")))
	end
end

-- Load live modules
local CombatConfig = require("CombatConfig")
local CooldownConfig = require("CooldownConfig")
local CooldownCalculator = require("CooldownCalculator")
local DevArsenalConfig = require("DevArsenalConfig")
local AdminRBACService = require("AdminRBACService")
local AllyService = require("AllyService")
local PresenceSuppressionService = require("PresenceSuppressionService")
local AbilityCooldownService = require("AbilityCooldownService")

AbilityCooldownService.init()

-- Configure RBAC roles strictly on server
AdminRBACService.RBAC_CONFIG.ROLE_BY_USER_ID[2001] = "LeadDev"
AdminRBACService.RBAC_CONFIG.ROLE_BY_USER_ID[2002] = "GameModerator"
AdminRBACService.RBAC_CONFIG.ROLE_BY_USER_ID[2003] = "QA"

local ownerPlr = makePlayer(1001, "UniverseOwner")
local leadDevPlr = makePlayer(2001, "LeadDeveloper")
local modPlr = makePlayer(2002, "Moderator")
local qaPlr = makePlayer(2003, "QATester")
local normPlr = makePlayer(9001, "NormalPlayer")
local normAllyPlr = makePlayer(9002, "MutualAlly")

-- =========================================================================
-- GROUP 1: Post-Use Lifecycle, Hold/Channel InUseLock & Interrupt Grace
-- =========================================================================
print("=== Group 1: Post-Use Lifecycle, InUseLock & Interrupt Grace ===")
virtualServerTime = 1000.0
local uidZ = CooldownConfig.forSlotSkill(2, "light", "Z")
local okStart, _, rsn = AbilityCooldownService.canStart(normPlr, uidZ)
check(okStart and rsn == "Ready", "Normal player starts Ready on Slot2_light_Z")

check(AbilityCooldownService.beginUse(normPlr, uidZ) == true, "beginUse acquires InUseLock")
check(AbilityCooldownService.isInUse(normPlr, uidZ) == true, "isInUse true while holding/channeling")
local okDouble, _, rsnDouble = AbilityCooldownService.canStart(normPlr, uidZ)
check(not okDouble and rsnDouble == "InUse", "InUseLock rejects double-cast mid-hold", rsnDouble)

-- Hold for 1.5s: cooldown must NOT start until commitPostUse
virtualServerTime += 1.5
check(AbilityCooldownService.getEndServerTime(normPlr, uidZ) == 0, "Cooldown timer does NOT start during hold")
local committedEnd = AbilityCooldownService.commitPostUse(normPlr, uidZ, 5.0)
check(math.abs(committedEnd - (1001.5 + 5.0)) < 1e-6, "Post-use cooldown starts strictly at release timestamp (1006.5)", tostring(committedEnd))
check(AbilityCooldownService.isInUse(normPlr, uidZ) == false, "isInUse clears after commitPostUse")

-- Advance 4.9s -> still locked; advance +0.2s -> ready
virtualServerTime = 1006.4
local okEarly, remEarly, rsnEarly = AbilityCooldownService.canStart(normPlr, uidZ)
check(not okEarly and rsnEarly == "OnCooldown" and math.abs(remEarly - 0.1) < 1e-4, "Skill locked at 4.9s/5.0s", tostring(remEarly))
virtualServerTime = 1006.6
check(AbilityCooldownService.canStart(normPlr, uidZ) == true, "Skill ready at 5.1s/5.0s")

-- FlightChannel stays InUse while airborne (< MAX_IN_USE_LOCK_SEC=12.0s failsafe), then auto-expires
local uidF = CooldownConfig.forSlotSkill(2, "light", "F")
check(AbilityCooldownService.beginUse(normPlr, uidF) == true, "FlightChannel acquires InUseLock")
virtualServerTime += 11.5
check(AbilityCooldownService.isInUse(normPlr, uidF) == true, "FlightChannel stays InUse while airborne (< 12s failsafe)")
local flightEnd = AbilityCooldownService.commitPostUse(normPlr, uidF, 10.0)
check(math.abs(flightEnd - (virtualServerTime + 10.0)) < 1e-6, "FlightChannel commits 10s CD on toggle-off")

-- Stuck InUseLock auto-expires at MAX_IN_USE_LOCK_SEC (12.0s)
local uidStuck = CooldownConfig.forSlotSkill(2, "light", "C")
check(AbilityCooldownService.beginUse(normPlr, uidStuck) == true, "Stuck lock acquires InUseLock")
virtualServerTime += 12.1
check(AbilityCooldownService.isInUse(normPlr, uidStuck) == false, "MAX_IN_USE_LOCK_SEC (12.0s) failsafe clears stuck InUseLock")

-- Pre-hitbox interrupt grace: min(1.5, 0.25 * effCd)
local uidG = CooldownConfig.forSlotSkill(4, "seer_of_fog", "G")
AbilityCooldownService.beginUse(normPlr, uidG)
local gGrace = AbilityCooldownService.commitInterruptGrace(normPlr, uidG, 28.0)
check(math.abs((gGrace - virtualServerTime) - 1.5) < 1e-6, "Interrupt grace caps 28s ult at 1.5s", tostring(gGrace - virtualServerTime))

local uidShort = CooldownConfig.forSlotSkill(1, "combat", "Z")
AbilityCooldownService.beginUse(normPlr, uidShort)
local sGrace = AbilityCooldownService.commitInterruptGrace(normPlr, uidShort, 4.0)
check(math.abs((sGrace - virtualServerTime) - 1.0) < 1e-6, "Interrupt grace sets 4.0s move to 1.0s (25%)", tostring(sGrace - virtualServerTime))

-- =========================================================================
-- GROUP 2: Effective Cooldown Formula, Caps, Suppression & Parry
-- =========================================================================
print("=== Group 2: Formula, Caps, Presence Suppression & Parry ===")
local flatCapped = CooldownCalculator.ComputeEffectiveCooldown({
	baseCooldown = 10.0,
	flatReductionSeconds = 99.0, -- capped to 3.0s -> 7.0s
})
check(math.abs(flatCapped - 7.0) < 1e-6, "Flat reduction capped at 3.0s (10 -> 7)", tostring(flatCapped))

local cdrCapped = CooldownCalculator.ComputeEffectiveCooldown({
	baseCooldown = 10.0,
	cdrPct = 0.80, -- capped to 28% -> 7.2s
})
check(math.abs(cdrCapped - 7.2) < 1e-6, "CDR capped at 28% (10 -> 7.2)", tostring(cdrCapped))

local floorRatio = CooldownCalculator.ComputeEffectiveCooldown({
	baseCooldown = 10.0,
	flatReductionSeconds = 3.0,
	cdrPct = 0.28,
	skillHasteMult = 0.5,
	proficiencyCdMult = 0.85,
	duoHasteMult = 0.72,
})
check(math.abs(floorRatio - 5.5) < 1e-6, "Normal 0.55x ratio floor clamps 10s -> 5.5s", tostring(floorRatio))

local ultFloor = CooldownCalculator.ComputeEffectiveCooldown({
	baseCooldown = 9.0,
	flatReductionSeconds = 3.0,
	cdrPct = 0.28,
	isUltimate = true,
})
check(math.abs(ultFloor - 6.0) < 1e-6, "Ultimate 6.0s absolute floor clamps 9s -> 6.0s", tostring(ultFloor))

local normalMinFloor = CooldownCalculator.ComputeEffectiveCooldown({
	baseCooldown = 0.8,
	flatReductionSeconds = 0.5,
})
check(math.abs(normalMinFloor - 0.5) < 1e-6, "Normal 0.5s minimum floor clamps 0.8s -> 0.5s", tostring(normalMinFloor))

-- Presence Suppression cooldownPenalty
local activeSup, gap, _, _, cdPen = PresenceSuppressionService.computeSuppressionForPair(5, 7, true, false, false, 1.0, 1.0)
check(activeSup and gap == 2 and math.abs(cdPen - 0.065) < 1e-6, "Suppression gap=2 adds +6.5% CD penalty", tostring(cdPen))
local activeAlly, _, _, _, cdPenAlly = PresenceSuppressionService.computeSuppressionForPair(5, 9, true, true, false, 1.0, 1.0)
check(not activeAlly and cdPenAlly == 0, "Mutual allies receive 0 suppression CD penalty")
local _, _, _, _, cdPenCap = PresenceSuppressionService.computeSuppressionForPair(0, 9, true, false, true, 2.0, 1.5)
check(cdPenCap <= 0.25 and cdPenCap > 0.24, "Suppression CD penalty strictly capped at 0.25", tostring(cdPenCap))

-- Parry exact CDs
check(CombatConfig.PARRY_RESET_COOLDOWN_SEC == 0.85, "PARRY_RESET_COOLDOWN_SEC == 0.85s")
check(CombatConfig.PARRY_COOLDOWN_SEC == 2.8, "PARRY_COOLDOWN_SEC == 2.8s")
local deflectEff = CooldownCalculator.ComputeEffectiveCooldown({
	baseCooldown = CombatConfig.PARRY_RESET_COOLDOWN_SEC,
	isParryDeflect = true,
})
check(math.abs(deflectEff - 0.85) < 1e-6, "Parry deflect effective CD stays 0.85s", tostring(deflectEff))

-- =========================================================================
-- GROUP 3: Anti-Swap Persistence, Power Bomb Buffer & Respawn Rules
-- =========================================================================
print("=== Group 3: Anti-Swap, Power Bomb 1.75s Buffer & Respawn ===")
AbilityCooldownService.clearAll(normPlr)
local swapUid = CooldownConfig.forSlotSkill(4, "seer_of_fog", "C")
local otherSlotUid = CooldownConfig.forSlotSkill(1, "combat", "C")
AbilityCooldownService.beginUse(normPlr, swapUid)
AbilityCooldownService.commitPostUse(normPlr, swapUid, 12.0)
check(AbilityCooldownService.canStart(normPlr, otherSlotUid) == true, "Slot1_C unaffected by Slot4_C cooldown")
check(AbilityCooldownService.canStart(normPlr, swapUid) == false, "Slot4_C cooldown persists across hotbar swap")

-- Power Bomb 1.75s buffer check
local bufUid = CooldownConfig.forFootwork("Parry")
AbilityCooldownService.beginUse(normPlr, bufUid)
AbilityCooldownService.commitPostUse(normPlr, bufUid, 1.78) -- remaining at +1.75s = 0.03s <= 0.05s
local remOk = AbilityCooldownService.getRemainingAtTime(normPlr, bufUid, virtualServerTime + 1.75)
check(remOk <= CooldownConfig.BUFFER_ALLOWANCE_SEC, "Buffer allows skill with <= 0.05s left at stunEnd", tostring(remOk))

AbilityCooldownService.commitPostUse(normPlr, bufUid, 2.80) -- remaining at +1.75s = 1.05s > 0.05s
local remNo = AbilityCooldownService.getRemainingAtTime(normPlr, bufUid, virtualServerTime + 1.75)
check(remNo > CooldownConfig.BUFFER_ALLOWANCE_SEC, "Buffer rejects skill with > 0.05s left at stunEnd", tostring(remNo))

-- PvP death keeps active endServerTime & clears stuck InUse; PvE death clears all
local stuckUid = CooldownConfig.forSlotSkill(2, "magma", "V")
AbilityCooldownService.beginUse(normPlr, stuckUid) -- stuck InUse
AbilityCooldownService.onPlayerRespawn(normPlr, true) -- PvP death
check(AbilityCooldownService.isInUse(normPlr, stuckUid) == false, "PvP respawn clears stuck InUse lock")
check(AbilityCooldownService.getRemainingAtTime(normPlr, swapUid, virtualServerTime) > 10.0, "PvP respawn preserves active cooldown timers")

AbilityCooldownService.onPlayerRespawn(normPlr, false) -- PvE death
check(AbilityCooldownService.getRemainingAtTime(normPlr, swapUid, virtualServerTime) == 0, "PvE respawn clears all active cooldown timers")

-- =========================================================================
-- GROUP 4: Zero-Trust Developer Exemption & Anti-Spoof Security
-- =========================================================================
print("=== Group 4: Zero-Trust Developer Exemption & Anti-Spoof ===")
local dFlags = DevArsenalConfig.createDefaultDevFlags()
check(dFlags.zeroCooldown == true and dFlags.simulatePlayerCooldowns == false, "DevArsenalConfig defaults zeroCooldown=true, simulatePlayerCooldowns=false")

check(AbilityCooldownService.isDeveloperExempt(ownerPlr) == true, "Universe Owner exempt by default")
check(AbilityCooldownService.isDeveloperExempt(leadDevPlr) == true, "LeadDev exempt by default")
check(AbilityCooldownService.isDeveloperExempt(modPlr) == false, "GameModerator NOT exempt")
check(AbilityCooldownService.isDeveloperExempt(qaPlr) == false, "QA NOT exempt")
check(AbilityCooldownService.isDeveloperExempt(normPlr) == false, "NormalPlayer NOT exempt")

-- Client attribute spoof attempt
normPlr:SetAttribute("ZeroCooldown", true)
normPlr:SetAttribute("IsDev", true)
normPlr:SetAttribute("AdminRole", "Owner")
check(AbilityCooldownService.isDeveloperExempt(normPlr) == false, "Client attribute spoofing CANNOT bypass cooldowns")
check(AbilityCooldownService.setDevSimulateCooldowns(normPlr, false) == false, "Normal player CANNOT call setDevSimulateCooldowns")

-- 0.0s CD + 0.03s re-entrancy guard across ALL action scopes for LeadDev
local devScopes = {
	CooldownConfig.forSlotSkill(1, "combat", "G"),
	CooldownConfig.forSlotSkill(2, DevArsenalConfig.SHINMEI_FRUIT_ID, "Z"),
	CooldownConfig.forSlotSkill(4, DevArsenalConfig.GRAY_FOG_PATHWAY_ID, "G"),
	CooldownConfig.forFootwork("Parry"),
	CooldownConfig.forFootwork("Dodge"),
	CooldownConfig.forFootwork("FlashStep"),
	CooldownConfig.forFootwork("Conqueror"),
	CooldownConfig.forFootwork("ZoanTransform"),
	CooldownConfig.forFootwork("RaceActive"),
	CooldownConfig.forGrapple("Z"),
	CooldownConfig.forNaval("FireSalvo"),
	CooldownConfig.forNaval("PhaseSlip"),
}
for _, sUid in ipairs(devScopes) do
	virtualServerTime += 0.10
	check(AbilityCooldownService.beginUse(leadDevPlr, sUid) == true, "Dev begins " .. sUid)
	local endDev = AbilityCooldownService.commitPostUse(leadDevPlr, sUid, 28.0)
	check(endDev == 0, "Dev gets 0.0s CD on " .. sUid)
end

-- 0.03s anti-double-packet re-entrancy guard
local rgUid = CooldownConfig.forSlotSkill(2, DevArsenalConfig.SHINMEI_FRUIT_ID, "X")
virtualServerTime += 1.0
check(AbilityCooldownService.beginUse(ownerPlr, rgUid) == true, "Owner first cast allowed")
virtualServerTime += 0.01
local okRe, _, rsnRe = AbilityCooldownService.canStart(ownerPlr, rgUid)
check(not okRe and rsnRe == "ReentrancyGuard", "0.01s double-packet blocked by 0.03s guard", rsnRe)
virtualServerTime += 0.03
check(AbilityCooldownService.beginUse(ownerPlr, rgUid) == true, "Owner recast allowed after >= 0.03s")

-- dev_cd_sim toggle ON -> enforces simulated CDs; toggle OFF -> restores 0.0s & clears
check(AbilityCooldownService.setDevSimulateCooldowns(ownerPlr, true) == true, "Owner enables dev_cd_sim")
check(AbilityCooldownService.isDeveloperExempt(ownerPlr) == false, "dev_cd_sim disables exemption temporarily")
virtualServerTime += 1.0
AbilityCooldownService.beginUse(ownerPlr, rgUid)
local simEnd = AbilityCooldownService.commitPostUse(ownerPlr, rgUid, 8.5)
check(simEnd > virtualServerTime + 8.0, "dev_cd_sim applies real 8.5s cooldown to dev")
check(AbilityCooldownService.canStart(ownerPlr, rgUid) == false, "dev_cd_sim blocks recast while cooling")
check(AbilityCooldownService.setDevSimulateCooldowns(ownerPlr, false) == true, "Owner disables dev_cd_sim")
check(AbilityCooldownService.isDeveloperExempt(ownerPlr) == true, "disabling dev_cd_sim restores exemption")
check(AbilityCooldownService.getRemainingAtTime(ownerPlr, rgUid, virtualServerTime) == 0, "disabling dev_cd_sim clears simulated timer immediately")

-- Conch dev_cd_sim command verification
local conchSimFlag = false
AdminRBACService.registerDebugHooks({
	setDevCooldownSim = function(actor, enabled)
		conchSimFlag = enabled
		return AbilityCooldownService.setDevSimulateCooldowns(actor, enabled), "ok"
	end,
})
local okNormConch = AdminRBACService.executeConchCommand(normPlr, "dev_cd_sim", { "on" })
check(okNormConch == false, "Normal player rejected from Conch dev_cd_sim")
local okOwnerOn = AdminRBACService.executeConchCommand(ownerPlr, "dev_cd_sim", { "on" })
check(okOwnerOn == true and conchSimFlag == true and not AbilityCooldownService.isDeveloperExempt(ownerPlr), "Conch dev_cd_sim on activates simulation")
local okOwnerOff = AdminRBACService.executeConchCommand(ownerPlr, "dev_cd_sim", { "off" })
check(okOwnerOff == true and conchSimFlag == false and AbilityCooldownService.isDeveloperExempt(ownerPlr), "Conch dev_cd_sim off restores 0s exemption")

-- Client cleanup on leave
playerRemovingSig:Fire(normAllyPlr)

print("================================================================")
print(string.format("ABILITY COOLDOWN SPEC SUMMARY: %d PASSED, %d FAILED", passed, failed))
print("================================================================")
if failed > 0 then
	error(string.format("AbilityCooldownService.spec failed with %d failures!", failed))
end
