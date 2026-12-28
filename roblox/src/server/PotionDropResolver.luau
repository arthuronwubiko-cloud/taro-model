--!strict
-- Humanoid Reagent Loot Tables & Personalized Boss Full-Tonic Smart-Drop Resolver
-- Zero creatures/animals/crops. Enforces hard Per-Sea caps, Soft/Hard Pity ceilings,
-- and Zero-Waste Distilled Arcana Cache fallbacks.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local PathwaySanctumConfig = require(Shared:WaitForChild("PathwaySanctumConfig"))
local PotionRegistry = require(Shared:WaitForChild("PotionRegistry"))
local QuestGiverAtlas = require(Shared:WaitForChild("QuestGiverAtlas"))

local PlayerDataService = require(script.Parent:WaitForChild("PlayerDataService"))
local TelemetryService = require(script.Parent:WaitForChild("TelemetryService"))
local TitleService = require(script.Parent:WaitForChild("TitleService"))

local PotionDropResolver = {}

local function getSeaSuppIds(seaId: number): (string, string)
	if seaId == 2 then
		return "HighHarborPhial_S2", "QuicksilverTarotSalt_S2"
	elseif seaId == 3 then
		return "StarlightPhial_S3", "AstralAmbrosia_S3"
	end
	return "SpiritEtherPhial_S1", "TarotSalt_S1"
end

function PotionDropResolver.resolveHumanoidKillDrops(
	player: Player,
	islandIndex: number,
	isBoss: boolean,
	bossDamageShare: number,
	mobTierIndex: number?,
	rngRoll: (() -> number)?
): { [string]: any }
	local summary: { [string]: any } = { reagents = {}, fullPotionKey = nil, cacheAwarded = false }
	local session = PlayerDataService.getSession(player)
	if not session or session.loadFailed then
		return summary
	end
	local roll = rngRoll or math.random
	local profile = session.profile
	local atlasEntry = QuestGiverAtlas.getByFirstSeaIndex(islandIndex)
	local seaId = if atlasEntry then atlasEntry.SeaId else (profile.currentSeaId or 1)
	local islandFamily = if atlasEntry then atlasEntry.ArchetypeDropFamily else "Trickster"
	local islandGrade = PotionRegistry.getSeaGradeClamp(seaId, if atlasEntry and atlasEntry.CharacteristicGrade then atlasEntry.CharacteristicGrade else 8)
	local phialId, saltId = getSeaSuppIds(seaId)

	if not isBoss then
		local tier = math.clamp(math.floor(mobTierIndex or 1), 1, 4)
		local phialChance = if tier >= 3 then PotionRegistry.MOB_PHIAL_T34_DROP_CHANCE else PotionRegistry.MOB_PHIAL_DROP_CHANCE
		if roll() <= phialChance then
			PlayerDataService.addReagent(player, phialId, 1)
			summary.reagents[phialId] = 1
		end
		local saltChance = if tier >= 4
			then PotionRegistry.MOB_SALT_T4_DROP_CHANCE
			elseif tier >= 2 then PotionRegistry.MOB_SALT_DROP_CHANCE
			else 0
		if saltChance > 0 and roll() <= saltChance then
			PlayerDataService.addReagent(player, saltId, 1)
			summary.reagents[saltId] = 1
		end
		local charChance = if tier >= 4
			then PotionRegistry.MOB_T4_CHAR_DROP_CHANCE
			elseif tier == 3 then PotionRegistry.MOB_T3_CHAR_DROP_CHANCE
			else 0
		if charChance > 0 and roll() <= charChance then
			local cId = PotionRegistry.getCharReagentId(islandFamily, islandGrade)
			PlayerDataService.addReagent(player, cId, 1)
			summary.reagents[cId] = 1
		end
		return summary
	end

	-- Apex / Timed Event Boss Full-Tonic Smart-Drop Evaluation (>= 10% damage share)
	if bossDamageShare < PotionRegistry.BOSS_POTION_MIN_DAMAGE_SHARE then
		return summary
	end

	local pid = profile.activePathwayId
	local curRank = profile.pathwayRank or 9
	local seaCeiling = PotionRegistry.getSeaRankCeiling(seaId)
	local isOuterRim = (islandIndex >= 15 and islandIndex <= 20) or (islandIndex >= 22 and islandIndex <= 26)
	local targetRank = PotionRegistry.resolveSmartTargetRank(curRank, seaId, islandGrade)
	local pityKey = tostring(targetRank)
	local curPity = profile.bossPotionPity[pityKey] or 0
	local effRate = PotionRegistry.getEffectiveBossDropRate(targetRank, curPity, isOuterRim)

	if roll() <= effRate then
		-- Reset pity on successful Full-Tonic roll
		profile.bossPotionPity[pityKey] = nil
		local isUnawakened = (pid == nil)
		local atSeaCeiling = (curRank <= seaCeiling)
		local alreadySurpassed = (not isUnawakened) and (targetRank >= curRank)
		local potKey = if pid then PotionRegistry.getPotionKey(pid, targetRank) else nil
		local alreadyOwned = (potKey ~= nil and (profile.elixirVault[potKey] or 0) > 0)

		if isUnawakened or atSeaCeiling or alreadySurpassed or alreadyOwned then
			-- Zero-Waste Distilled Arcana Cache fallback (S1: 75-200, S2: 250-450, S3: 500-900 Tarots)
			local fam = if pid then PathwaySanctumConfig.getFamilyForPathway(pid) else islandFamily
			local cacheCharId = PotionRegistry.getCharReagentId(fam, seaCeiling)
			local tRange = PotionRegistry.DISTILLED_ARCANA_CACHE.tarotRanges[seaId] or { min = 75, max = 200 }
			local bonusTarots = math.clamp(math.floor(tRange.min + roll() * (tRange.max - tRange.min + 1)), tRange.min, tRange.max)
			PlayerDataService.addReagent(player, cacheCharId, 2)
			profile.tarots += bonusTarots
			TelemetryService.logEconomy(player, "Source", "Tarots", bonusTarots, profile.tarots, "Gameplay", "arcana_cache_" .. tostring(islandIndex))
			summary.cacheAwarded = true
			summary.reagents[cacheCharId] = 2
			summary.bonusTarots = bonusTarots
			session.dirty = true
			PlayerDataService.notify(
				player,
				string.format("DISTILLED ARCANA CACHE! +2x %s & +%d Tarots!", PotionRegistry.getReagentDisplayName(cacheCharId), bonusTarots),
				Color3.fromRGB(217, 186, 82)
			)
		elseif potKey then
			PlayerDataService.addElixir(player, potKey, 1)
			profile.lootedBossFullPotion = true
			TitleService.unlock(player, profile :: any, "t147")
			summary.fullPotionKey = potKey
			session.dirty = true
			PlayerDataService.notify(
				player,
				string.format("FULL TONIC DROP! %s (Rank %d) added to Tonic Vault!", potKey, targetRank),
				Color3.fromRGB(178, 122, 217)
			)
		end
	else
		-- Miss: increment Boss pity & roll consolation Shard drop
		profile.bossPotionPity[pityKey] = curPity + 1
		session.dirty = true
		if roll() <= PotionRegistry.BOSS_CONSOLATION_CHAR_CHANCE then
			local cId = PotionRegistry.getCharReagentId(islandFamily, islandGrade)
			PlayerDataService.addReagent(player, cId, 1)
			summary.reagents[cId] = 1
			PlayerDataService.notify(
				player,
				string.format("Consolation Reagent: +1x %s (Boss Pity %d)", PotionRegistry.getReagentDisplayName(cId), curPity + 1),
				Color3.fromRGB(156, 206, 217)
			)
		end
	end

	PlayerDataService.syncClient(player)
	return summary
end

return PotionDropResolver
