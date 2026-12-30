--!strict
-- Full 8-Tab Explorer Discovery Codex
-- Tracks: Islands (21), Bosses (20), Accessories (60), Relics (12),
--         Herbs (108), Pathways (30), Ships (14), and Titles (155).
-- Claimable Tarot milestones at 25%, 50%, 75%, and 100% overall completion.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Islands = require(Shared:WaitForChild("Islands"))
local BossAccessoryRegistry = require(Shared:WaitForChild("BossAccessoryRegistry"))
local BoundRelicRegistry = require(Shared:WaitForChild("BoundRelicRegistry"))
local NavalVesselRegistry = require(Shared:WaitForChild("NavalVesselRegistry"))
local TitleRegistry = require(Shared:WaitForChild("TitleRegistry"))
local HerbsFolder = Shared:WaitForChild("Herbs")
local SpiritHerbRegistry = require(HerbsFolder:WaitForChild("SpiritHerbRegistry"))
local PathwaysFolder = Shared:WaitForChild("Pathways")
local PathwayRegistry = require(PathwaysFolder:WaitForChild("PathwayRegistry"))

export type CodexCategorySummary = {
	id: string,
	label: string,
	unlocked: number,
	total: number,
	pct: number,
}

export type CodexMilestoneDef = {
	id: string,
	pctReq: number,
	tarotsReward: number,
	label: string,
}

export type CodexEntryMilestoneDef = {
	read id: string,
	read entriesReq: number,
	read veritFindBonusPct: number,
	read pveReagentLuckPct: number,
	read titleId: string,
	read titleName: string,
	read pvpDistortionPct: number,
	read label: string,
}

export type CodexEntryBonusSummary = {
	unlockedCount: number,
	veritFindBonusPct: number,
	pveReagentLuckPct: number,
	pvpDistortionPct: number,
	unlockedMilestoneIds: { string },
	unlockedTitles: { string },
}

export type CodexSummary = {
	categories: { CodexCategorySummary },
	byId: { [string]: CodexCategorySummary },
	totalUnlocked: number,
	totalEntries: number,
	overallPct: number,
}

local DiscoveryCodexConfig = {}

DiscoveryCodexConfig.MAX_VERIT_FIND_BONUS_PCT = 4
DiscoveryCodexConfig.MAX_PVE_REAGENT_LUCK_PCT = 4

DiscoveryCodexConfig.TAB_ORDER = {
	"Islands",
	"Bosses",
	"Accessories",
	"Relics",
	"Herbs",
	"Pathways",
	"Ships",
	"Titles",
}

DiscoveryCodexConfig.MILESTONES = {
	{ id = "codex_25", pctReq = 25, tarotsReward = 100, label = "25% Codex Explorer (+100 Tarots)" },
	{ id = "codex_50", pctReq = 50, tarotsReward = 250, label = "50% Codex Archivist (+250 Tarots)" },
	{ id = "codex_75", pctReq = 75, tarotsReward = 500, label = "75% Codex Luminary (+500 Tarots)" },
	{ id = "codex_100", pctReq = 100, tarotsReward = 1200, label = "100% Omniscient Chronicler (+1,200 Tarots)" },
} :: { CodexMilestoneDef }

DiscoveryCodexConfig.MILESTONE_BY_ID = {} :: { [string]: CodexMilestoneDef }
for _, m in ipairs(DiscoveryCodexConfig.MILESTONES) do
	DiscoveryCodexConfig.MILESTONE_BY_ID[m.id] = m
end

-- Horizontal PvE/QoL entry milestones (50 / 150 / 300 / 420) — strictly 0% PvP distortion.
DiscoveryCodexConfig.ENTRY_MILESTONES = table.freeze({
	table.freeze({
		id = "codex_entry_50",
		entriesReq = 50,
		veritFindBonusPct = 1,
		pveReagentLuckPct = 1,
		titleId = "codex_seeker_50",
		titleName = "Archival Seeker",
		pvpDistortionPct = 0,
		label = "50 Entries: +1% Verit Find / +1% PvE Reagent Luck · Title: Archival Seeker",
	}),
	table.freeze({
		id = "codex_entry_150",
		entriesReq = 150,
		veritFindBonusPct = 2,
		pveReagentLuckPct = 2,
		titleId = "codex_curator_150",
		titleName = "Lantern Curator",
		pvpDistortionPct = 0,
		label = "150 Entries: +2% Verit Find / +2% PvE Reagent Luck · Title: Lantern Curator",
	}),
	table.freeze({
		id = "codex_entry_300",
		entriesReq = 300,
		veritFindBonusPct = 3,
		pveReagentLuckPct = 3,
		titleId = "codex_savant_300",
		titleName = "Astral Cataloguer",
		pvpDistortionPct = 0,
		label = "300 Entries: +3% Verit Find / +3% PvE Reagent Luck · Title: Astral Cataloguer",
	}),
	table.freeze({
		id = "codex_entry_420",
		entriesReq = 420,
		veritFindBonusPct = 4,
		pveReagentLuckPct = 4,
		titleId = "codex_omniscient_420",
		titleName = "Omniscient Chronicler",
		pvpDistortionPct = 0,
		label = "420 Entries: +4% Verit Find / +4% PvE Reagent Luck · Title: Omniscient Chronicler",
	}),
}) :: { read CodexEntryMilestoneDef }

local entryById: { [string]: CodexEntryMilestoneDef } = {}
for _, em in DiscoveryCodexConfig.ENTRY_MILESTONES do
	entryById[em.id] = em
end
DiscoveryCodexConfig.ENTRY_MILESTONE_BY_ID = table.freeze(entryById) :: { read [string]: CodexEntryMilestoneDef }

local function countTrueMap(tbl: any, validCheck: ((string) -> boolean)?): number
	if typeof(tbl) ~= "table" then return 0 end
	local n = 0
	for k, v in pairs(tbl) do
		if v == true and typeof(k) == "string" then
			if not validCheck or validCheck(k) then
				n += 1
			end
		end
	end
	return n
end

function DiscoveryCodexConfig.computeSummary(profile: any): CodexSummary
	local p = if typeof(profile) == "table" then profile else {}

	local totalIslands = #Islands.LIST -- 21
	local unlockedIslands = math.min(totalIslands, countTrueMap(p.discoveredIslands))

	local totalBosses = 20
	local unlockedBosses = math.min(totalBosses, countTrueMap(p.defeatedBossIslands))

	local totalAcc = #BossAccessoryRegistry.ALL -- 60
	local unlockedAcc = math.min(totalAcc, countTrueMap(p.ownedAccessories, function(id) return BossAccessoryRegistry.get(id) ~= nil end))

	local totalRelics = #BoundRelicRegistry.ALL -- 12
	local ownedRelicsMap = if typeof(p.ownedRelics) == "table" then p.ownedRelics else p.ownedArtifacts
	local unlockedRelics = math.min(totalRelics, countTrueMap(ownedRelicsMap, function(id) return BoundRelicRegistry.get(id) ~= nil end))

	local totalHerbs = #(SpiritHerbRegistry.PLAYABLE or {}) -- 108
	local herbSeen: { [string]: boolean } = {}
	local rawDiscovered = if typeof(p.discoveredHerbs) == "table" then p.discoveredHerbs else p.discoveredFruits
	if typeof(rawDiscovered) == "table" then
		for k, v in pairs(rawDiscovered) do
			if v == true and typeof(k) == "string" then herbSeen[k] = true end
		end
	end
	local activeHerb = p.activeHerbId
	if typeof(activeHerb) == "string" and activeHerb ~= "" and SpiritHerbRegistry.get(activeHerb) then herbSeen[activeHerb] = true end
	local ownedPerm = if typeof(p.ownedPermHerbs) == "table" then p.ownedPermHerbs else p.ownedPermFruits
	if typeof(ownedPerm) == "table" then
		for k, v in pairs(ownedPerm) do
			if v == true and typeof(k) == "string" and SpiritHerbRegistry.get(k) then herbSeen[k] = true end
		end
	end
	local unlockedHerbs = math.min(totalHerbs, countTrueMap(herbSeen))

	local totalPathways = #(PathwayRegistry.ALL or {}) -- 30
	local pathSeen: { [string]: boolean } = {}
	if typeof(p.discoveredPathways) == "table" then
		for k, v in pairs(p.discoveredPathways) do
			if v == true and typeof(k) == "string" then pathSeen[k] = true end
		end
	end
	if typeof(p.activePathwayId) == "string" and p.activePathwayId ~= "" and PathwayRegistry.get(p.activePathwayId) then pathSeen[p.activePathwayId] = true end
	if typeof(p.archivedPathways) == "table" then
		for k in pairs(p.archivedPathways) do
			if typeof(k) == "string" and PathwayRegistry.get(k) then pathSeen[k] = true end
		end
	end
	local unlockedPathways = math.min(totalPathways, countTrueMap(pathSeen))

	local totalShips = #NavalVesselRegistry.ALL -- 14
	local shipSeen: { [string]: boolean } = { Ship_Dinghy = true }
	if typeof(p.ownedBoats) == "table" then
		for k, v in pairs(p.ownedBoats) do
			if v == true and typeof(k) == "string" and NavalVesselRegistry.BY_ID[k] then shipSeen[k] = true end
		end
	end
	local unlockedShips = math.min(totalShips, countTrueMap(shipSeen))

	local totalTitles = 0
	for _, titleDef in ipairs(TitleRegistry.LIST or {}) do
		if titleDef.adminOnly ~= true then
			totalTitles += 1
		end
	end
	local unlockedTitles = math.min(
		totalTitles,
		countTrueMap(p.unlockedTitles, function(id)
			local def = TitleRegistry.get(id)
			return def ~= nil and def.adminOnly ~= true
		end)
	)

	local function makeCat(id: string, label: string, u: number, tot: number): CodexCategorySummary
		return {
			id = id,
			label = label,
			unlocked = u,
			total = tot,
			pct = if tot > 0 then math.floor((u / tot) * 100 + 0.5) else 0,
		}
	end

	local categories: { CodexCategorySummary } = {
		makeCat("Islands", "Islands", unlockedIslands, totalIslands),
		makeCat("Bosses", "Bosses", unlockedBosses, totalBosses),
		makeCat("Accessories", "Boss Accessories", unlockedAcc, totalAcc),
		makeCat("Relics", "Bound Relics", unlockedRelics, totalRelics),
		makeCat("Herbs", "Spirit Herbs", unlockedHerbs, totalHerbs),
		makeCat("Pathways", "Pathways", unlockedPathways, totalPathways),
		makeCat("Ships", "Naval Vessels", unlockedShips, totalShips),
		makeCat("Titles", "Titles", unlockedTitles, totalTitles),
	}

	local byId: { [string]: CodexCategorySummary } = {}
	local sumU = 0
	local sumT = 0
	for _, c in ipairs(categories) do
		byId[c.id] = c
		sumU += c.unlocked
		sumT += c.total
	end

	local overallPct = if sumT > 0 then math.floor((sumU / sumT) * 1000 + 0.5) / 10 else 0
	return {
		categories = categories,
		byId = byId,
		totalUnlocked = sumU,
		totalEntries = sumT,
		overallPct = overallPct,
	}
end

-- Computes capped horizontal PvE/QoL Codex bonuses (+1%..+4% Verit Find / PvE Reagent Luck, 0% PvP distortion).
function DiscoveryCodexConfig.computeEntryBonuses(profileOrUnlockedCount: any): CodexEntryBonusSummary
	local unlockedCount = 0
	if type(profileOrUnlockedCount) == "number" then
		unlockedCount = math.max(0, math.floor(profileOrUnlockedCount))
	elseif typeof(profileOrUnlockedCount) == "table" then
		unlockedCount = DiscoveryCodexConfig.computeSummary(profileOrUnlockedCount).totalUnlocked
	end

	local veritBonus = 0
	local reagentLuck = 0
	local ids: { string } = {}
	local titles: { string } = {}
	for _, em in DiscoveryCodexConfig.ENTRY_MILESTONES do
		if unlockedCount >= em.entriesReq then
			veritBonus = math.max(veritBonus, em.veritFindBonusPct)
			reagentLuck = math.max(reagentLuck, em.pveReagentLuckPct)
			table.insert(ids, em.id)
			table.insert(titles, em.titleName)
		end
	end

	return {
		unlockedCount = unlockedCount,
		veritFindBonusPct = math.min(DiscoveryCodexConfig.MAX_VERIT_FIND_BONUS_PCT, veritBonus),
		pveReagentLuckPct = math.min(DiscoveryCodexConfig.MAX_PVE_REAGENT_LUCK_PCT, reagentLuck),
		pvpDistortionPct = 0,
		unlockedMilestoneIds = ids,
		unlockedTitles = titles,
	}
end

return DiscoveryCodexConfig
