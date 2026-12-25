--!strict
-- Unified 30-Pathway Registry, Equal 1/30 (3.333%) Gacha Roller, 50-Mastery Sequence Ladder,
-- and Dual-Tag Fruit-Pathway Resonance (+5%) + Party Duo Resonance (+4% within 180 studs)

local Batch1 = require(script.Parent:WaitForChild("Pathways_01_10"))
local Batch2 = require(script.Parent:WaitForChild("Pathways_11_20"))
local Batch3 = require(script.Parent:WaitForChild("Pathways_21_30"))

local PathwayRegistry = {}

PathwayRegistry.ALL = {} :: { any }
PathwayRegistry.BY_ID = {} :: { [string]: any }
PathwayRegistry.BY_NAME = {} :: { [string]: any }

local function ingest(batch: { any })
	for _, p in ipairs(batch) do
		table.insert(PathwayRegistry.ALL, p)
		PathwayRegistry.BY_ID[p.id] = p
		PathwayRegistry.BY_NAME[p.name] = p
	end
end

ingest(Batch1)
ingest(Batch2)
ingest(Batch3)

PathwayRegistry.GACHA_TAROT_COST = 150
PathwayRegistry.DUAL_TAG_BONUS = 0.05          -- +5% Fruit/Pathway dmg & M1 modifier potency
PathwayRegistry.PARTY_DUO_SELF_BONUS = 0.06      -- +6% full self buff when paired with Mutual Ally within 180 studs
PathwayRegistry.PARTY_DUO_RADIATED_BONUS = 0.03  -- +3% (50% diminished) radiated per active paired Mutual Ally within 180 studs (stacking)
PathwayRegistry.PARTY_DUO_MAX_RADIATED_STACKS = 6 -- Anti-exploit cap across max ally roster (+18% radiated max, +24% total max)
PathwayRegistry.PARTY_DUO_BONUS = 0.06           -- Backward-compatible alias to PARTY_DUO_SELF_BONUS
PathwayRegistry.PARTY_DUO_RANGE = 180

function PathwayRegistry.get(idOrName: string): any?
	return PathwayRegistry.BY_ID[idOrName] or PathwayRegistry.BY_NAME[idOrName]
end

-- Equal 1/30 (3.333%) Gacha Odds
function PathwayRegistry.rollGacha(): any
	return PathwayRegistry.ALL[math.random(1, #PathwayRegistry.ALL)]
end

function PathwayRegistry.getGachaVeritCost(playerLevel: number): number
	return 50000 + playerLevel * 200
end

-- First-Sea skill unlock schedule across Seq 9 (1/25) -> Seq 8 (60/90) -> Seq 7 (120/150)
PathwayRegistry.SEA1_SKILL_UNLOCKS = {
	Z = 1,
	X = 25,
	C = 60,
	V = 90,
	F = 120,
	G = 150,
}

-- Mastery -> Sequence Ladder (Per-Sea capped: Sea 1 max Seq 7, Sea 2 max Seq 4, Sea 3/nil full Seq 9..1)
function PathwayRegistry.getSequenceFromMastery(mastery: number, demigodUnlocked: boolean?, seaId: number?): number
	local m = math.max(0, tonumber(mastery) or 0)
	if seaId == 1 then
		if m < 60 then return 9 end
		if m < 120 then return 8 end
		return 7
	elseif seaId == 2 then
		local raw2 = math.max(4, 9 - math.floor(m / 65))
		if raw2 <= 4 and not demigodUnlocked then
			return 5
		end
		return raw2
	end
	local raw = math.max(1, 9 - math.floor(m / 50))
	if raw <= 4 and not demigodUnlocked then
		return 5 -- Caps at Seq 5 until Hidden Sanctuary Tarots Demigod Ritual is completed
	end
	return raw
end

-- Passive & M1 Modifier Escalation: Seq 9 = 1.0x, Seq 7 = 1.15x, Seq 4 = 1.30x, Seq 2/1 = 1.50x, Seq 0 (Dev True Deity) = 2.00x
function PathwayRegistry.getSequencePassiveMult(seq: number): number
	if seq <= 0 then return 2.00 end
	if seq <= 2 then return 1.50 end
	if seq <= 4 then return 1.30 end
	if seq <= 7 then return 1.15 end
	return 1.00
end

-- Check [+5% DUAL-TAG RESONANCE] between player's 1 active Devil Fruit and 1 active Pathway
function PathwayRegistry.hasDualTagResonance(pathwayId: string?, fruitId: string?): boolean
	if not pathwayId or not fruitId then
		return false
	end
	local p = PathwayRegistry.get(pathwayId)
	if not p or typeof(p.synergyFruits) ~= "table" then
		return false
	end
	for _, fid in ipairs(p.synergyFruits) do
		if fid == fruitId then
			return true
		end
	end
	return false
end

-- Check Mutual-Ally-Only Duo-Pathway pairing for the evaluating player against one mutual Ally's Pathway.
-- Paired players receive +6% full self buff (PARTY_DUO_SELF_BONUS), and each active paired Mutual Ally within
-- 180 studs radiates a 50% diminished +3% buff (PARTY_DUO_RADIATED_BONUS), stacking up to 6 stacks.
-- NEVER triggers from or radiates to enemies or unallied players.
function PathwayRegistry.hasPartyDuoResonance(pathwayA: string?, pathwayB: string?): boolean
	if not pathwayA or not pathwayB then
		return false
	end
	local pA = PathwayRegistry.get(pathwayA)
	if not pA or typeof(pA.duoPathways) ~= "table" then
		return false
	end
	for _, did in ipairs(pA.duoPathways) do
		if did == pathwayB then
			return true
		end
	end
	return false
end

export type ActingPrinciple = {
	pathwayId: string,
	sequence: number,
	title: string,
	principle: string,
	objective: string,
	bonusMastery: number,
}

PathwayRegistry.ACTING_BONUS_MASTERY = 10

local ACTING_TEMPLATES_BY_SEQ: { [number]: { principle: string, objective: string } } = {
	[9] = { principle = "First Imprint", objective = "Land 3 clean Parry (R) or Dodge counters before striking back." },
	[8] = { principle = "Methodical Rhythm", objective = "Chain 5 skills within 1.5s of cooldown reset." },
	[7] = { principle = "Domain Presence", objective = "Defeat 3 island foes while keeping your Pathway aura active." },
	[6] = { principle = "Adaptive Stride", objective = "Close 50+ studs using Dash (Q) or Flash-Step (T) before a Power Bomb." },
	[5] = { principle = "Threshold of Sanity", objective = "Clear 1 Main Island Boss bounty while staying above 40% HP." },
	[4] = { principle = "Demigod Vow", objective = "Trigger your Demigod Passive effect 3 times during one fight." },
	[3] = { principle = "Saintly Echo", objective = "Land 2 upgraded V+/F+ casts back-to-back without missing." },
	[2] = { principle = "Angelic Decree", objective = "Finish a Boss phase using your Sequence G+ finisher." },
	[1] = { principle = "Sovereign Authority", objective = "Hold unbroken combat tempo through a full combo + G+ rotation." },
}

local ACTING_OVERRIDES: { [string]: { [number]: { principle: string, objective: string } } } = {
	seer_of_fog = {
		[9] = { principle = "Observe Before Acting", objective = "Trigger 3 Parry/Dodge counters before hitting back." },
	},
	chronos_weaver = {
		[9] = { principle = "Measure Every Second", objective = "Land 5 skills within 1.5s of cooldown reset." },
	},
	rift_walker = {
		[9] = { principle = "Cross Every Seam", objective = "Close 50+ studs with Dash/Flash-Step before M1." },
	},
	solar_herald = {
		[8] = { principle = "Bear the Dawn", objective = "Land 3 Power Bombs against night or shadow targets." },
	},
	law_arbiter = {
		[9] = { principle = "Enforce the Verdict", objective = "Break an enemy's guard or parry 2 strikes cleanly." },
	},
	penitent_shade = {
		[9] = { principle = "Walk Unseen", objective = "Open 3 fights with a backstab or Dash ambush." },
	},
}

-- LOTM-inspired Acting Method micro-goal for Sequence Digestion (+10 bonus Pathway Mastery)
function PathwayRegistry.getActingPrinciple(pathwayId: string?, seq: number?): ActingPrinciple?
	if not pathwayId or pathwayId == "" then
		return nil
	end
	local p = PathwayRegistry.get(pathwayId)
	if not p then
		return nil
	end
	local clampedSeq = math.clamp(math.floor(tonumber(seq) or 9), 1, 9)
	local seqEntry = p.sequences and p.sequences[clampedSeq]
	local seqTitle = if seqEntry and seqEntry.title then seqEntry.title else ("Sequence " .. tostring(clampedSeq))
	local override = ACTING_OVERRIDES[p.id] and ACTING_OVERRIDES[p.id][clampedSeq]
	local tpl = override or ACTING_TEMPLATES_BY_SEQ[clampedSeq] or ACTING_TEMPLATES_BY_SEQ[9]
	return {
		pathwayId = p.id,
		sequence = clampedSeq,
		title = seqTitle,
		principle = tpl.principle,
		objective = tpl.objective,
		bonusMastery = PathwayRegistry.ACTING_BONUS_MASTERY,
	}
end

function PathwayRegistry.hexToColor3(hex: string): Color3
	local clean = string.gsub(hex, "#", "")
	local r = tonumber(string.sub(clean, 1, 2), 16) or 255
	local g = tonumber(string.sub(clean, 3, 4), 16) or 255
	local b = tonumber(string.sub(clean, 5, 6), 16) or 255
	return Color3.fromRGB(r, g, b)
end

return PathwayRegistry
