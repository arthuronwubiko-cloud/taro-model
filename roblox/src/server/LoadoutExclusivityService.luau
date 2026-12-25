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

-- Bind / Overwrite single Active Pathway (strictly 1 Pathway at a time)
function LoadoutExclusivityService.setActivePathway(
	profile: ExclusivityProfile,
	rt: ExclusivityRuntime,
	pathwayId: string
): (boolean, string)
	if LoadoutExclusivityService.isInCombat(rt) then
		return false, "Cannot awaken or switch Pathways while in combat!"
	end
	profile.activePathwayId = pathwayId
	local savedMastery = profile.masteryArchive["pathway:" .. pathwayId] or 1
	profile.masteryArchive["pathway:" .. pathwayId] = savedMastery
	-- Derive Sequence 9..1 from Mastery honoring demigodUnlocked (caps at Seq 5 until Ritual is completed)
	local demigodUnlocked = profile.demigodUnlocked == true
	local seq = PathwayRegistry.getSequenceFromMastery(savedMastery, demigodUnlocked)
	profile.pathwaySequence = seq
	local capNote = if savedMastery >= 200 and not demigodUnlocked then " [Capped at Seq 5: Demigod Ritual required]" else ""
	return true, string.format("Bound to Pathway: %s (Sequence %d · Mastery %d).%s", pathwayId, seq, savedMastery, capNote)
end

-- Complete Pathway Reset to UnawakenedMortal (Pathway Eraser NPC on #22 Calderón's Graveyard, Day 2)
function LoadoutExclusivityService.erasePathway(profile: ExclusivityProfile): (boolean, string)
	if not profile.activePathwayId then
		return false, "You are already an Unawakened Mortal."
	end
	local old = profile.activePathwayId
	profile.activePathwayId = nil
	profile.pathwaySequence = nil
	return true, "Erased " .. old .. ". Returned to Unawakened Mortal."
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
