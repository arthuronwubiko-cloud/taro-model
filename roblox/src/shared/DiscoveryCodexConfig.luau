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
	entriesReq: number,
	pctReq: number,
	tarotsReward: number,
	veritBonusPct: number,
	luckBonusPct: number,
	titleReward: string,
	pvpNeutral: boolean,
	label: string,
}

export type CodexBonusSummary = {
	veritBonusPct: number,
	luckBonusPct: number,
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

-- Backward-compatible percentage-based Tarot milestones (25%, 50%, 75%, 100%).
-- Q5 capped PvP-neutral entry milestones (+1%..+4% Verit/Luck + Titles at 50/150/300/420)
-- are exposed via ENTRY_MILESTONES / ENTRY_MILESTONE_BY_ID / getClaimedBonuses.
DiscoveryCodexConfig.MAX_CODEX_VERIT_BONUS_PCT = 0.04
DiscoveryCodexConfig.MAX_CODEX_LUCK_BONUS_PCT = 0.04

DiscoveryCodexConfig.MILESTONES = {
	{
		id = "codex_25",
		entriesReq = 105,
		pctReq = 25,
		tarotsReward = 100,
		veritBonusPct = 0.01,
		luckBonusPct = 0.01,
		titleReward = "Archivist Apprentice",
		pvpNeutral = true,
		label = "25% Codex Explorer (+100 Tarots)",
	},
	{
		id = "codex_50",
		entriesReq = 210,
		pctReq = 50,
		tarotsReward = 250,
		veritBonusPct = 0.02,
		luckBonusPct = 0.02,
		titleReward = "Chart-Keeper",
		pvpNeutral = true,
		label = "50% Codex Archivist (+250 Tarots)",
	},
	{
		id = "codex_75",
		entriesReq = 315,
		pctReq = 75,
		tarotsReward = 500,
		veritBonusPct = 0.03,
		luckBonusPct = 0.03,
		titleReward = "Atlas Scholar",
		pvpNeutral = true,
		label = "75% Codex Luminary (+500 Tarots)",
	},
	{
		id = "codex_100",
		entriesReq = 420,
		pctReq = 100,
		tarotsReward = 1200,
		veritBonusPct = 0.04,
		luckBonusPct = 0.04,
		titleReward = "Grand Chronicler",
		pvpNeutral = true,
		label = "100% Omniscient Chronicler (+1,200 Tarots)",
	},
} :: { CodexMilestoneDef }

DiscoveryCodexConfig.MILESTONE_BY_ID = {} :: { [string]: CodexMilestoneDef }
for _, m in ipairs(DiscoveryCodexConfig.MILESTONES) do
	DiscoveryCodexConfig.MILESTONE_BY_ID[m.id] = m
end

DiscoveryCodexConfig.ENTRY_MILESTONES = {
	{
		id = "codex_entries_50",
		entriesReq = 50,
		pctReq = 12,
		tarotsReward = 100,
		veritBonusPct = 0.01,
		luckBonusPct = 0.01,
		titleReward = "Archivist Apprentice",
		pvpNeutral = true,
		label = "50 Entries · +1% Verit/Luck · Title: Archivist Apprentice",
	},
	{
		id = "codex_entries_150",
		entriesReq = 150,
		pctReq = 36,
		tarotsReward = 250,
		veritBonusPct = 0.02,
		luckBonusPct = 0.02,
		titleReward = "Chart-Keeper",
		pvpNeutral = true,
		label = "150 Entries · +2% Verit/Luck · Title: Chart-Keeper",
	},
	{
		id = "codex_entries_300",
		entriesReq = 300,
		pctReq = 71,
		tarotsReward = 500,
		veritBonusPct = 0.03,
		luckBonusPct = 0.03,
		titleReward = "Atlas Scholar",
		pvpNeutral = true,
		label = "300 Entries · +3% Verit/Luck · Title: Atlas Scholar",
	},
	{
		id = "codex_entries_420",
		entriesReq = 420,
		pctReq = 100,
		tarotsReward = 1200,
		veritBonusPct = 0.04,
		luckBonusPct = 0.04,
		titleReward = "Grand Chronicler",
		pvpNeutral = true,
		label = "420 Entries · +4% Verit/Luck · Title: Grand Chronicler",
	},
} :: { CodexMilestoneDef }

DiscoveryCodexConfig.ENTRY_MILESTONE_BY_ID = {} :: { [string]: CodexMilestoneDef }
for _, m in ipairs(DiscoveryCodexConfig.ENTRY_MILESTONES) do
	DiscoveryCodexConfig.ENTRY_MILESTONE_BY_ID[m.id] = m
end

function DiscoveryCodexConfig.getClaimedBonuses(claimedMilestones: { [string]: boolean }?): CodexBonusSummary
	local bestVerit = 0
	local bestLuck = 0
	local seenTitles: { [string]: boolean } = {}
	local titles: { string } = {}
	if typeof(claimedMilestones) == "table" then
		for _, m in ipairs(DiscoveryCodexConfig.ENTRY_MILESTONES) do
			if claimedMilestones[m.id] == true then
				if m.veritBonusPct > bestVerit then bestVerit = m.veritBonusPct end
				if m.luckBonusPct > bestLuck then bestLuck = m.luckBonusPct end
				if not seenTitles[m.titleReward] then
					seenTitles[m.titleReward] = true
					table.insert(titles, m.titleReward)
				end
			end
		end
		for _, m in ipairs(DiscoveryCodexConfig.MILESTONES) do
			if claimedMilestones[m.id] == true then
				if m.veritBonusPct > bestVerit then bestVerit = m.veritBonusPct end
				if m.luckBonusPct > bestLuck then bestLuck = m.luckBonusPct end
				if not seenTitles[m.titleReward] then
					seenTitles[m.titleReward] = true
					table.insert(titles, m.titleReward)
				end
			end
		end
	end
	return {
		veritBonusPct = math.min(DiscoveryCodexConfig.MAX_CODEX_VERIT_BONUS_PCT, bestVerit),
		luckBonusPct = math.min(DiscoveryCodexConfig.MAX_CODEX_LUCK_BONUS_PCT, bestLuck),
		unlockedTitles = titles,
	}
end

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

return DiscoveryCodexConfig
