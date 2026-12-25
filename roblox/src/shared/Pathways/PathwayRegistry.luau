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
PathwayRegistry.DUAL_TAG_BONUS = 0.05  -- +5% Fruit/Pathway dmg & M1 modifier potency
PathwayRegistry.PARTY_DUO_BONUS = 0.04 -- +4% Energy Regen & Cooldown Haste within 180 studs (STRICTLY self-only for mutual Ally)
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

-- Mastery -> Sequence 9..1 (+50 Mastery = next Sequence; Seq 4 = Lv 250, Seq 1 = Lv 400)
function PathwayRegistry.getSequenceFromMastery(mastery: number, demigodUnlocked: boolean?): number
	local raw = math.max(1, 9 - math.floor(math.max(0, mastery) / 50))
	if raw <= 4 and not demigodUnlocked then
		return 5 -- Caps at Seq 5 until Hidden Sanctuary Tarots Demigod Ritual is completed
	end
	return raw
end

-- Passive & M1 Modifier Escalation: Seq 9 = 1.0x, Seq 7 = 1.15x, Seq 4 = 1.30x, Seq 2/1 = 1.50x
function PathwayRegistry.getSequencePassiveMult(seq: number): number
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

-- Check [+4% SELF-ONLY DUO RESONANCE] for the evaluating player against one mutual Ally's Pathway.
-- Zero outgoing buff sharing: each player evaluates independently via AllyService.hasSelfOnlyDuoResonance.
-- NEVER triggers from enemies or unallied players, and never pushes buffs onto pathwayB's owner.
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

function PathwayRegistry.hexToColor3(hex: string): Color3
	local clean = string.gsub(hex, "#", "")
	local r = tonumber(string.sub(clean, 1, 2), 16) or 255
	local g = tonumber(string.sub(clean, 3, 4), 16) or 255
	local b = tonumber(string.sub(clean, 5, 6), 16) or 255
	return Color3.fromRGB(r, g, b)
end

return PathwayRegistry
