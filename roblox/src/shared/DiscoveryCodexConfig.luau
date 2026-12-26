--!strict
-- Full 8-Tab Beyonder Discovery Codex (Checkpoint 5D)
-- Tracks: Islands (21), Bosses (20), Accessories (60), Relics (12),
--         Fruits (108), Pathways (30), Ships (14), and Titles (153).
-- Claimable Tarot milestones at 25%, 50%, 75%, and 100% overall completion.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Islands = require(Shared:WaitForChild("Islands"))
local BossAccessoryRegistry = require(Shared:WaitForChild("BossAccessoryRegistry"))
local SealedRelicRegistry = require(Shared:WaitForChild("SealedRelicRegistry"))
local NavalVesselRegistry = require(Shared:WaitForChild("NavalVesselRegistry"))
local TitleRegistry = require(Shared:WaitForChild("TitleRegistry"))
local FruitsFolder = Shared:WaitForChild("Fruits")
local DevilFruitRegistry = require(FruitsFolder:WaitForChild("DevilFruitRegistry"))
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
	"Fruits",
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

local function countTrueMap(tbl: any, validCheck: ((string) -> boolean)?): number
	if typeof(tbl) ~= "table" then
		return 0
	end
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
	local unlockedAcc = math.min(totalAcc, countTrueMap(p.ownedAccessories, function(id)
		return BossAccessoryRegistry.get(id) ~= nil
	end))

	local totalRelics = #SealedRelicRegistry.ALL -- 12
	local unlockedRelics = math.min(totalRelics, countTrueMap(p.ownedArtifacts, function(id)
		return SealedRelicRegistry.get(id) ~= nil
	end))

	local totalFruits = #(DevilFruitRegistry.PLAYABLE or {}) -- 108
	local fruitSeen: { [string]: boolean } = {}
	if typeof(p.discoveredFruits) == "table" then
		for k, v in pairs(p.discoveredFruits) do
			if v == true and typeof(k) == "string" then fruitSeen[k] = true end
		end
	end
	if typeof(p.activeDevilFruitId) == "string" and p.activeDevilFruitId ~= "" and DevilFruitRegistry.get(p.activeDevilFruitId) then
		fruitSeen[p.activeDevilFruitId] = true
	end
	if typeof(p.ownedPermFruits) == "table" then
		for k, v in pairs(p.ownedPermFruits) do
			if v == true and typeof(k) == "string" and DevilFruitRegistry.get(k) then fruitSeen[k] = true end
		end
	end
	local unlockedFruits = math.min(totalFruits, countTrueMap(fruitSeen))

	local totalPathways = #(PathwayRegistry.ALL or {}) -- 30
	local pathSeen: { [string]: boolean } = {}
	if typeof(p.discoveredPathways) == "table" then
		for k, v in pairs(p.discoveredPathways) do
			if v == true and typeof(k) == "string" then pathSeen[k] = true end
		end
	end
	if typeof(p.activePathwayId) == "string" and p.activePathwayId ~= "" and PathwayRegistry.get(p.activePathwayId) then
		pathSeen[p.activePathwayId] = true
	end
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
			if v == true and typeof(k) == "string" and NavalVesselRegistry.BY_ID[k] then
				shipSeen[k] = true
			end
		end
	end
	local unlockedShips = math.min(totalShips, countTrueMap(shipSeen))

	local totalTitles = 0
	for _, titleDef in ipairs(TitleRegistry.LIST or {}) do
		if titleDef.adminOnly ~= true then
			totalTitles += 1
		end
	end
	local unlockedTitles = math.min(totalTitles, countTrueMap(p.unlockedTitles, function(id)
		local def = TitleRegistry.get(id)
		return def ~= nil and def.adminOnly ~= true
	end))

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
		makeCat("Relics", "Sealed Relics", unlockedRelics, totalRelics),
		makeCat("Fruits", "Devil Fruits", unlockedFruits, totalFruits),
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
