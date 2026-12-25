--!strict
-- Strict Single-Fruit & Single-Pathway Exclusivity Enforcement
-- Guarantees every player has AT MOST 1 Active Devil Fruit (no Dark #70 exception)
-- and AT MOST 1 Active Pathway, plus 4-Slot Hotbar Channeling Isolation.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local PathwaysFolder = Shared:WaitForChild("Pathways")
local PathwayRegistry = require(PathwaysFolder:WaitForChild("PathwayRegistry"))

export type ExclusivityProfile = {
	activeDevilFruitId: string?,
	ownedPermFruits: { [string]: boolean },
	fruitStorageBag: { [string]: number }, -- Physical un-eaten fruits for Safe-Zone Trading ONLY (zero combat buffs)
	activePathwayId: string?,              -- nil = "UnawakenedMortal"
	pathwaySequence: number?,              -- 9..1 (0 = Server AdminWhitelist only)
	demigodUnlocked: boolean?,             -- Required to advance past Sequence 5 into Seq 4..1
	masteryArchive: { [string]: number },  -- Preserves earned Mastery per fruit/pathway/weapon ID
	archivedPathways: { [string]: { sequence: number, masteryLevel: number, masteryExp: number, digestionProgress: number, moveProficiency: { [string]: number } } }?,
	moveProficiency: { [string]: number }?,
	seq7DigestionPct: number?,
}

export type ExclusivityRuntime = {
	activeHotbarSlot: number, -- 1: FightingStyle, 2: DevilFruit, 3: Weapon/Gun/TingenGrapple, 4: Pathway
	combatTagUntil: number,
	permFruitSwapCooldownUntil: number,
	channelLockUntil: number,
}

local LoadoutExclusivityService = {}

LoadoutExclusivityService.PERM_SWAP_COOLDOWN_SEC = 10
LoadoutExclusivityService.COMBAT_TAG_DURATION_SEC = 15

function LoadoutExclusivityService.isInCombat(rt: ExclusivityRuntime): boolean
	return os.clock() < rt.combatTagUntil
end

function LoadoutExclusivityService.tagCombat(rt: ExclusivityRuntime)
	rt.combatTagUntil = os.clock() + LoadoutExclusivityService.COMBAT_TAG_DURATION_SEC
end

-- Equip/Eat a physical Devil Fruit (strictly replaces activeDevilFruitId; preserves old Mastery in archive)
function LoadoutExclusivityService.consumePhysicalFruit(
	profile: ExclusivityProfile,
	rt: ExclusivityRuntime,
	fruitId: string
): (boolean, string)
	if LoadoutExclusivityService.isInCombat(rt) then
		return false, "Cannot consume a Devil Fruit while in combat!"
	end
	local count = profile.fruitStorageBag[fruitId] or 0
	if count <= 0 then
		return false, "You do not have a physical copy of this fruit in your Fruit Storage Bag."
	end
	profile.fruitStorageBag[fruitId] = if count > 1 then count - 1 else nil
	profile.activeDevilFruitId = fruitId
	if not profile.masteryArchive["fruit:" .. fruitId] then
		profile.masteryArchive["fruit:" .. fruitId] = 1
	end
	return true, "Consumed " .. fruitId .. " (Active Devil Fruit slot updated; Mastery Archive preserved)."
end

-- Swap between owned Permanent Robux Fruits (out of combat + 10s cooldown, strictly 1 active)
function LoadoutExclusivityService.equipPermanentFruit(
	profile: ExclusivityProfile,
	rt: ExclusivityRuntime,
	fruitId: string
): (boolean, string)
	if not profile.ownedPermFruits[fruitId] then
		return false, "You do not own the Permanent version of this Devil Fruit."
	end
	if LoadoutExclusivityService.isInCombat(rt) then
		return false, "Cannot swap Permanent Devil Fruits while in combat!"
	end
	local now = os.clock()
	if now < rt.permFruitSwapCooldownUntil then
		local rem = math.ceil(rt.permFruitSwapCooldownUntil - now)
		return false, string.format("Permanent Fruit swap on cooldown (%ds remaining).", rem)
	end
	profile.activeDevilFruitId = fruitId
	rt.permFruitSwapCooldownUntil = now + LoadoutExclusivityService.PERM_SWAP_COOLDOWN_SEC
	if not profile.masteryArchive["fruit:" .. fruitId] then
		profile.masteryArchive["fruit:" .. fruitId] = 1
	end
	return true, "Equipped Permanent Fruit: " .. fruitId .. " (1 Active Fruit max)."
end

-- Complete Fruit Removal (Fruit Eraser NPC on #24 The Leviathan Carcass, Day 12)
function LoadoutExclusivityService.eraseDevilFruit(profile: ExclusivityProfile): (boolean, string)
	if not profile.activeDevilFruitId then
		return false, "You have no active Devil Fruit to erase."
	end
	local old = profile.activeDevilFruitId
	profile.activeDevilFruitId = nil
	return true, "Erased " .. old .. ". Seawater weakness removed (Mastery Archive preserved)."
end

local function archiveCurrentPathway(profile: ExclusivityProfile)
	local oldId = profile.activePathwayId
	if not oldId then
		return
	end
	profile.archivedPathways = profile.archivedPathways or {}
	local arch = profile.archivedPathways :: { [string]: any }
	local oldMastery = profile.masteryArchive["pathway:" .. oldId] or 1
	local mpCopy: { [string]: number } = {}
	if typeof(profile.moveProficiency) == "table" then
		local prefix = "pathway:" .. oldId .. ":"
		for mk, mv in pairs(profile.moveProficiency :: any) do
			if typeof(mk) == "string" and string.sub(mk, 1, #prefix) == prefix then
				mpCopy[mk] = mv
			end
		end
	end
	arch[oldId] = {
		sequence = math.clamp(math.floor(profile.pathwaySequence or 9), 1, 9),
		masteryLevel = oldMastery,
		masteryExp = 0,
		digestionProgress = math.clamp(profile.seq7DigestionPct or 0, 0, 100),
		moveProficiency = mpCopy,
	}
end

-- Bind / Overwrite single Active Pathway (strictly 1 Pathway at a time; archives old & restores saved Sequence)
function LoadoutExclusivityService.setActivePathway(
	profile: ExclusivityProfile,
	rt: ExclusivityRuntime,
	pathwayId: string
): (boolean, string)
	if LoadoutExclusivityService.isInCombat(rt) then
		return false, "Cannot awaken or switch Pathways while in combat!"
	end
	if profile.activePathwayId and profile.activePathwayId ~= pathwayId then
		archiveCurrentPathway(profile)
	end
	profile.activePathwayId = pathwayId
	local arch = profile.archivedPathways
	local restored = if arch then arch[pathwayId] else nil
	if restored then
		profile.masteryArchive["pathway:" .. pathwayId] = math.max(1, restored.masteryLevel or 1)
		profile.pathwaySequence = math.clamp(math.floor(restored.sequence or 9), 1, 9)
		profile.seq7DigestionPct = math.clamp(restored.digestionProgress or 0, 0, 100)
		if typeof(restored.moveProficiency) == "table" then
			profile.moveProficiency = profile.moveProficiency or {}
			for mk, mv in pairs(restored.moveProficiency) do
				(profile.moveProficiency :: any)[mk] = mv
			end
		end
		return true, string.format("Restored Pathway: %s (Sequence %d · Mastery %d).", pathwayId, profile.pathwaySequence or 9, profile.masteryArchive["pathway:" .. pathwayId] or 1)
	end

	local savedMastery = profile.masteryArchive["pathway:" .. pathwayId] or 1
	profile.masteryArchive["pathway:" .. pathwayId] = savedMastery
	-- Mandatory Sequence Potion Gate: brand-new Pathway always begins at Sequence 9!
	profile.pathwaySequence = 9
	profile.seq7DigestionPct = 0
	return true, string.format("Bound to Pathway: %s (Sequence 9 · Mastery %d).", pathwayId, savedMastery)
end

-- Complete Pathway Reset to UnawakenedMortal (Pathway Eraser NPC on #22 Calderon's Graveyard, Day 2)
function LoadoutExclusivityService.erasePathway(profile: ExclusivityProfile): (boolean, string)
	if not profile.activePathwayId then
		return false, "You are already an Unawakened Mortal."
	end
	local old = profile.activePathwayId
	archiveCurrentPathway(profile)
	profile.activePathwayId = nil
	profile.pathwaySequence = nil
	return true, "Erased " .. old .. ". Returned to Unawakened Mortal (progress archived)."
end

-- 4-Slot Hotbar Channeling Isolation (1 active tool in hand at a time: [1] Melee, [2] Fruit, [3] Weapon/Grapple, [4] Pathway)
function LoadoutExclusivityService.selectHotbarSlot(rt: ExclusivityRuntime, slot: number): boolean
	if slot < 1 or slot > 4 then
		return false
	end
	if os.clock() < rt.channelLockUntil then
		return false
	end
	rt.activeHotbarSlot = slot
	return true
end

function LoadoutExclusivityService.lockChannel(rt: ExclusivityRuntime, durationSec: number)
	rt.channelLockUntil = math.max(rt.channelLockUntil, os.clock() + durationSec)
end

return LoadoutExclusivityService
