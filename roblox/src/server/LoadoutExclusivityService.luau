--!strict
-- Strict Single-Herb & Single-Pathway Exclusivity Enforcement
-- Guarantees every player has AT MOST 1 Active Spirit Herb (no exceptions)
-- and AT MOST 1 Active Pathway, plus 4-Slot Hotbar Channeling Isolation.

export type ExclusivityProfile = {
	activeHerbId: string?,
	ownedPermHerbs: { [string]: boolean },
	herbStorageBag: { [string]: number }, -- Physical un-used herbs for Safe-Zone Trading ONLY (zero combat buffs)
	activePathwayId: string?, -- nil = "Unawakened"
	pathwayRank: number?, -- 9..1 (0 = Server AdminWhitelist only)
	demigodUnlocked: boolean?, -- Required to advance past Rank 5 into Rank 4..1
	masteryArchive: { [string]: number }, -- Preserves earned Mastery per herb/pathway/weapon ID
	archivedPathways: {
		[string]: {
			rank: number,
			masteryLevel: number,
			masteryExp: number,
			masteryTuningProgress: number,
			moveProficiency: { [string]: number },
		},
	}?,
	moveProficiency: { [string]: number }?,
	rank7MasteryPct: number?,
}

export type ExclusivityRuntime = {
	activeHotbarSlot: number, -- 1: FightingStyle, 2: SpiritHerb, 3: Weapon/Gun/HarborGrapple, 4: Pathway
	combatTagUntil: number,
	permHerbSwapCooldownUntil: number,
	channelLockUntil: number,
}

local LoadoutExclusivityService = {}

LoadoutExclusivityService.PERM_SWAP_COOLDOWN_SEC = 10
LoadoutExclusivityService.COMBAT_TAG_DURATION_SEC = 15

export type AdminSwapHook = (player: any, profile: ExclusivityProfile, opts: { reason: string?, hotSwap: boolean? }?) -> boolean
local _adminSwapHook: AdminSwapHook? = nil

function LoadoutExclusivityService.setAdminSwapHook(cb: AdminSwapHook?) _adminSwapHook = cb end

local function invokeAdminSwapHook(player: any?, profile: ExclusivityProfile, reason: string)
	local hook = _adminSwapHook
	if hook and player ~= nil then
		local opts: { reason: string?, hotSwap: boolean? } = { reason = reason, hotSwap = true }
		pcall(hook, player, profile, opts)
	end
end

function LoadoutExclusivityService.isInCombat(rt: ExclusivityRuntime): boolean return os.clock() < rt.combatTagUntil end

function LoadoutExclusivityService.tagCombat(rt: ExclusivityRuntime) rt.combatTagUntil = os.clock() + LoadoutExclusivityService.COMBAT_TAG_DURATION_SEC end

-- Equip/Use a physical Spirit Herb (strictly replaces activeHerbId; preserves old Mastery in archive)
function LoadoutExclusivityService.consumePhysicalHerb(profile: ExclusivityProfile, rt: ExclusivityRuntime, herbId: string, player: any?): (boolean, string)
	if LoadoutExclusivityService.isInCombat(rt) then return false, "Cannot use a Spirit Herb while in combat!" end
	local count = profile.herbStorageBag[herbId] or 0
	if count <= 0 then return false, "You do not have a physical copy of this herb in your Herb Storage Bag." end
	profile.herbStorageBag[herbId] = if count > 1 then count - 1 else nil
	profile.activeHerbId = herbId
	if not profile.masteryArchive["herb:" .. herbId] then profile.masteryArchive["herb:" .. herbId] = 1 end
	invokeAdminSwapHook(player, profile, "HerbSwap")
	return true, "Used " .. herbId .. " (Active Spirit Herb slot updated; Mastery Archive preserved)."
end

-- Swap between owned Permanent Spirit Herbs (out of combat + 10s cooldown, strictly 1 active)
function LoadoutExclusivityService.equipPermanentHerb(profile: ExclusivityProfile, rt: ExclusivityRuntime, herbId: string, player: any?): (boolean, string)
	if not profile.ownedPermHerbs[herbId] then return false, "You do not own the Permanent version of this Spirit Herb." end
	if LoadoutExclusivityService.isInCombat(rt) then return false, "Cannot swap Permanent Spirit Herbs while in combat!" end
	local now = os.clock()
	if now < (rt.permHerbSwapCooldownUntil or 0) then
		local rem = math.ceil((rt.permHerbSwapCooldownUntil or 0) - now)
		return false, string.format("Permanent Herb swap on cooldown (%ds remaining).", rem)
	end
	profile.activeHerbId = herbId
	rt.permHerbSwapCooldownUntil = now + LoadoutExclusivityService.PERM_SWAP_COOLDOWN_SEC
	if not profile.masteryArchive["herb:" .. herbId] then profile.masteryArchive["herb:" .. herbId] = 1 end
	invokeAdminSwapHook(player, profile, "PermHerbSwap")
	return true, "Equipped Permanent Herb: " .. herbId .. " (1 Active Herb max)."
end

-- Complete Herb Removal (Herb Eraser NPC on #24 Sunken Sea Ribs, Day 12)
function LoadoutExclusivityService.eraseSpiritHerb(profile: ExclusivityProfile): (boolean, string)
	if not profile.activeHerbId then return false, "You have no active Spirit Herb to erase." end
	local old = profile.activeHerbId
	profile.activeHerbId = nil
	return true, "Erased " .. old .. ". Seawater weakness removed (Mastery Archive preserved)."
end

local function archiveCurrentPathway(profile: ExclusivityProfile)
	local oldId = profile.activePathwayId
	if not oldId then return end
	profile.archivedPathways = profile.archivedPathways or {}
	local arch: any = profile.archivedPathways
	local oldMastery = profile.masteryArchive["pathway:" .. oldId] or 1
	local mpCopy: { [string]: number } = {}
	if typeof(profile.moveProficiency) == "table" then
		local prefix = "pathway:" .. oldId .. ":"
		for mk, mv in pairs(profile.moveProficiency :: any) do
			if typeof(mk) == "string" and string.sub(mk, 1, #prefix) == prefix then mpCopy[mk] = mv end
		end
	end
	arch[oldId] = {
		rank = math.clamp(math.floor(profile.pathwayRank or 9), 1, 9),
		masteryLevel = oldMastery,
		masteryExp = 0,
		masteryTuningProgress = math.clamp(profile.rank7MasteryPct or 0, 0, 100),
		moveProficiency = mpCopy,
	}
end

-- Bind / Overwrite single Active Pathway (strictly 1 Pathway at a time; archives old & restores saved Rank)
function LoadoutExclusivityService.setActivePathway(profile: ExclusivityProfile, rt: ExclusivityRuntime, pathwayId: string, player: any?): (boolean, string)
	if LoadoutExclusivityService.isInCombat(rt) then return false, "Cannot awaken or switch Pathways while in combat!" end
	if profile.activePathwayId and profile.activePathwayId ~= pathwayId then archiveCurrentPathway(profile) end
	profile.activePathwayId = pathwayId
	local arch = profile.archivedPathways
	local restored = if arch then arch[pathwayId] else nil
	if restored then
		profile.masteryArchive["pathway:" .. pathwayId] = math.max(1, restored.masteryLevel or 1)
		profile.pathwayRank = math.clamp(math.floor(restored.rank or 9), 1, 9)
		profile.rank7MasteryPct = math.clamp(restored.masteryTuningProgress or 0, 0, 100)
		if typeof(restored.moveProficiency) == "table" then
			profile.moveProficiency = profile.moveProficiency or {}
			local mpAny: any = profile.moveProficiency
			for mk, mv in pairs(restored.moveProficiency) do
				mpAny[mk] = mv
			end
		end
		invokeAdminSwapHook(player, profile, "PathwayRestore")
		return true, string.format("Restored Pathway: %s (Rank %d · Mastery %d).", pathwayId, profile.pathwayRank or 9, profile.masteryArchive["pathway:" .. pathwayId] or 1)
	end

	local savedMastery = profile.masteryArchive["pathway:" .. pathwayId] or 1
	profile.masteryArchive["pathway:" .. pathwayId] = savedMastery
	-- Mandatory Rank Potion Gate: brand-new Pathway always begins at Rank 9!
	profile.pathwayRank = 9
	profile.rank7MasteryPct = 0
	invokeAdminSwapHook(player, profile, "PathwayBind")
	return true, string.format("Bound to Pathway: %s (Rank 9 · Mastery %d).", pathwayId, savedMastery)
end

-- Complete Pathway Reset to Unawakened (Pathway Eraser NPC on #22 Sunken Graveyard, Day 2)
function LoadoutExclusivityService.erasePathway(profile: ExclusivityProfile): (boolean, string)
	if not profile.activePathwayId then return false, "You are already Unawakened." end
	local old = profile.activePathwayId
	archiveCurrentPathway(profile)
	profile.activePathwayId = nil
	profile.pathwayRank = nil
	return true, "Erased " .. old .. ". Returned to Unawakened (progress archived)."
end

-- 4-Slot Hotbar Channeling Isolation (1 active tool in hand at a time: [1] Melee, [2] Herb, [3] Weapon/Grapple, [4] Pathway)
function LoadoutExclusivityService.selectHotbarSlot(rt: ExclusivityRuntime, slot: number): boolean
	if type(slot) ~= "number" or slot ~= slot or slot < 1 or slot > 4 then return false end
	if os.clock() < rt.channelLockUntil then return false end
	rt.activeHotbarSlot = math.floor(slot)
	return true
end

function LoadoutExclusivityService.lockChannel(rt: ExclusivityRuntime, durationSec: number)
	if type(durationSec) ~= "number" or durationSec ~= durationSec or durationSec < 0 then return end
	rt.channelLockUntil = math.max(rt.channelLockUntil, os.clock() + durationSec)
end

return LoadoutExclusivityService
