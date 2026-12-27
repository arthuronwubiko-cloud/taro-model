--!strict
-- Rank Potion Alchemy & Cauldron Service (Alchemist Reid on Island #2 Seagull Lighthouse + Sea 2/3 Cauldrons)
-- Enforces Mandatory Rank Potion Gate (Rank 8 -> Rank 1), 3:1 Shard Transmutation,
-- 1.6s non-vocal Ascension Ceremony with i-frames, and Titles #146/#148/#149/#150.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local PathwaysFolder = Shared:WaitForChild("Pathways")
local PathwayRegistry = require(PathwaysFolder:WaitForChild("PathwayRegistry"))
local PathwaySanctumConfig = require(Shared:WaitForChild("PathwaySanctumConfig"))
local PotionRegistry = require(Shared:WaitForChild("PotionRegistry"))
local DevArsenalConfig = require(Shared:WaitForChild("DevArsenalConfig"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local RemoteSanitizer = require(Shared:WaitForChild("RemoteSanitizer"))

local LoadoutExclusivityService = require(script.Parent:WaitForChild("LoadoutExclusivityService"))
local PlayerDataService = require(script.Parent:WaitForChild("PlayerDataService"))
local TelemetryService = require(script.Parent:WaitForChild("TelemetryService"))
local TitleService = require(script.Parent:WaitForChild("TitleService"))

local PotionAlchemyService = {}

function PotionAlchemyService.cleanupPlayer(player: Player)
	RemoteSanitizer.clearPlayer(player.UserId)
end

function PotionAlchemyService.brewPotion(player: Player, isNearCauldron: boolean): (boolean, string)
	if not isNearCauldron then
		return false, "Visit Alchemist Reid's Cauldron on Island #2 Seagull Lighthouse!"
	end
	local session = PlayerDataService.getSession(player)
	if not session then
		return false, "Session unavailable."
	end
	local profile = session.profile
	local pid = profile.activePathwayId
	if not pid then
		return false, "Awaken a Rank 9 Pathway with Madam Clara first (5,000 V|)."
	end
	if DevArsenalConfig.isDeveloperPathway(pid) or (profile.pathwayRank or 9) <= 0 then
		return false, "Rank 0 / Developer Pathways are excluded from public cauldron alchemy."
	end
	local curRank = profile.pathwayRank or 9
	local targetRank = curRank - 1
	local seaId = profile.currentSeaId or 1
	local seaCeiling = PotionRegistry.getSeaRankCeiling(seaId)
	if targetRank < 1 then
		return false, "You have already reached Arch-Rank 1!"
	end
	if targetRank < seaCeiling then
		return false, string.format("Sea %d caps Rank Potion brewing at Rank %d!", seaId, seaCeiling)
	end
	local recipe = PotionRegistry.getRecipe(targetRank)
	if not recipe then
		return false, "No recipe found for Rank " .. tostring(targetRank)
	end
	local fam = PathwaySanctumConfig.getFamilyForPathway(pid)
	local reqCharId = PotionRegistry.getCharReagentId(fam, recipe.charGrade)
	local reagents = profile.alchemyReagents
	local haveChar = reagents[reqCharId] or 0
	local havePhial = reagents[recipe.phialId] or 0
	local haveSalt = reagents[recipe.saltId] or 0
	if haveChar < recipe.charCount then
		return false, string.format("Need %dx %s (have %d).", recipe.charCount, PotionRegistry.getReagentDisplayName(reqCharId), haveChar)
	end
	if havePhial < recipe.phialCount then
		return false, string.format("Need %dx %s (have %d).", recipe.phialCount, PotionRegistry.getReagentDisplayName(recipe.phialId), havePhial)
	end
	if haveSalt < recipe.saltCount then
		return false, string.format("Need %dx %s (have %d).", recipe.saltCount, PotionRegistry.getReagentDisplayName(recipe.saltId), haveSalt)
	end
	if profile.verits < recipe.veritCost then
		return false, string.format("Need %d V| brewing fee!", recipe.veritCost)
	end
	if profile.tarots < recipe.tarotCost then
		return false, string.format("Need %d Tarots brewing fee!", recipe.tarotCost)
	end

	-- Atomic reagent & currency deduction
	reagents[reqCharId] = if haveChar - recipe.charCount > 0 then haveChar - recipe.charCount else nil
	reagents[recipe.phialId] = if havePhial - recipe.phialCount > 0 then havePhial - recipe.phialCount else nil
	reagents[recipe.saltId] = if haveSalt - recipe.saltCount > 0 then haveSalt - recipe.saltCount else nil
	if recipe.veritCost > 0 then
		profile.verits -= recipe.veritCost
		TelemetryService.logEconomy(player, "Sink", "Verits", recipe.veritCost, profile.verits, "Alchemy", "brew_rank_" .. tostring(targetRank))
	end
	if recipe.tarotCost > 0 then
		profile.tarots -= recipe.tarotCost
		TelemetryService.logEconomy(player, "Sink", "Tarots", recipe.tarotCost, profile.tarots, "Alchemy", "brew_rank_" .. tostring(targetRank))
	end

	local potKey = PotionRegistry.getPotionKey(pid, targetRank)
	profile.elixirVault[potKey] = (profile.elixirVault[potKey] or 0) + 1
	profile.brewedPotionsCareerCount = (profile.brewedPotionsCareerCount or 0) + 1
	session.dirty = true

	TitleService.unlock(player, profile :: any, "t146")
	if profile.brewedPotionsCareerCount >= 10 then
		TitleService.unlock(player, profile :: any, "t149")
	end

	local pDef = PathwayRegistry.get(pid)
	local pName = if pDef then pDef.name else pid
	return true, string.format("BREWED: %s Rank %d Tonic! Stored in Tonic Vault.", pName, targetRank)
end

function PotionAlchemyService.transmuteCharacteristic(
	player: Player,
	sourceFamily: string,
	grade: number,
	isNearCauldron: boolean
): (boolean, string)
	if not isNearCauldron then
		return false, "Visit Alchemist Reid's Cauldron on #2 Seagull Lighthouse!"
	end
	local session = PlayerDataService.getSession(player)
	if not session then
		return false, "Session unavailable."
	end
	local profile = session.profile
	local pid = profile.activePathwayId
	if not pid then
		return false, "Awaken a Pathway first so the Cauldron knows your target Family!"
	end
	local targetFam = PathwaySanctumConfig.getFamilyForPathway(pid)
	if sourceFamily == targetFam then
		return false, "Choose a DIFFERENT Archetype Family to transmute into your own."
	end
	if not PotionRegistry.FAMILY_CHAR_NAMES[sourceFamily] then
		return false, "Unknown Shard family."
	end
	local seaId = profile.currentSeaId or 1
	local clampedGrade = PotionRegistry.getSeaGradeClamp(seaId, grade)
	local srcId = PotionRegistry.getCharReagentId(sourceFamily, clampedGrade)
	local dstId = PotionRegistry.getCharReagentId(targetFam, clampedGrade)
	local haveSrc = profile.alchemyReagents[srcId] or 0
	if haveSrc < PotionRegistry.TRANSMUTE_INPUT_COUNT then
		return false, string.format("Need %dx %s (have %d).", PotionRegistry.TRANSMUTE_INPUT_COUNT, PotionRegistry.getReagentDisplayName(srcId), haveSrc)
	end
	if profile.tarots < PotionRegistry.TRANSMUTE_TAROT_COST then
		return false, string.format("Need %d Tarots for 3:1 Transmutation!", PotionRegistry.TRANSMUTE_TAROT_COST)
	end

	profile.alchemyReagents[srcId] = if haveSrc - PotionRegistry.TRANSMUTE_INPUT_COUNT > 0
		then haveSrc - PotionRegistry.TRANSMUTE_INPUT_COUNT
		else nil
	profile.alchemyReagents[dstId] = (profile.alchemyReagents[dstId] or 0) + 1
	profile.tarots -= PotionRegistry.TRANSMUTE_TAROT_COST
	profile.brewedPotionsCareerCount = (profile.brewedPotionsCareerCount or 0) + 1
	session.dirty = true
	TelemetryService.logEconomy(player, "Sink", "Tarots", PotionRegistry.TRANSMUTE_TAROT_COST, profile.tarots, "Alchemy", "transmute_g" .. tostring(clampedGrade))

	if profile.brewedPotionsCareerCount >= 10 then
		TitleService.unlock(player, profile :: any, "t149")
	end

	return true, string.format("TRANSMUTED 3x -> 1x %s!", PotionRegistry.getReagentDisplayName(dstId))
end

function PotionAlchemyService.drinkPotion(player: Player): (boolean, string)
	local session = PlayerDataService.getSession(player)
	if not session then
		return false, "Session unavailable."
	end
	if LoadoutExclusivityService.isInCombat(session :: any) then
		return false, "Leave combat before drinking a Rank Tonic!"
	end
	local profile = session.profile
	local pid = profile.activePathwayId
	if not pid then
		return false, "You have no active Pathway."
	end
	if DevArsenalConfig.isDeveloperPathway(pid) or (profile.pathwayRank or 9) <= 0 then
		return false, "Rank 0 / Developer Pathways cannot consume public Rank Tonics."
	end
	local curRank = profile.pathwayRank or 9
	local targetRank = curRank - 1
	local seaId = profile.currentSeaId or 1
	local seaCeiling = PotionRegistry.getSeaRankCeiling(seaId)
	if targetRank < seaCeiling then
		return false, string.format("Sea %d caps your Pathway at Rank %d!", seaId, seaCeiling)
	end
	local potKey = PotionRegistry.getPotionKey(pid, targetRank)
	local ownedCount = profile.elixirVault[potKey] or 0
	if ownedCount <= 0 then
		return false, string.format("You do not hold a Rank %d Tonic in your Tonic Vault!", targetRank)
	end
	local recipe = PotionRegistry.getRecipe(targetRank)
	if not recipe then
		return false, "Invalid tonic recipe."
	end
	local mastery = profile.masteryArchive["pathway:" .. pid] or 1
	if mastery < recipe.masteryReq then
		return false, string.format("Need Pathway Mastery Lv %d before drinking Rank %d Tonic (current: %d)!", recipe.masteryReq, targetRank, mastery)
	end
	local tuningReq = recipe.tuningReq or recipe.progressReq or 0
	if tuningReq > 0 and (profile.rank7MasteryPct or 0) < tuningReq then
		return false, string.format("Need %d%% Path Tuning before drinking Rank %d Tonic!", tuningReq, targetRank)
	end

	-- Consume 1 vial and execute 1.6s i-frame non-vocal Ascension Ceremony
	profile.elixirVault[potKey] = if ownedCount > 1 then ownedCount - 1 else nil
	profile.pathwayRank = targetRank
	session.iframeUntil = math.max(session.iframeUntil or 0, os.clock() + 1.6)
	session.dirty = true

	if targetRank == 7 then
		TitleService.unlock(player, profile :: any, "t148")
	elseif targetRank == 1 then
		TitleService.unlock(player, profile :: any, "t150")
		local pDef = PathwayRegistry.get(pid)
		if pDef and pDef.archTitleId then
			TitleService.unlock(player, profile :: any, pDef.archTitleId)
		end
	end

	local pDef = PathwayRegistry.get(pid)
	local hexA = if pDef and pDef.hex and pDef.hex[1] then pDef.hex[1] else "#D4AF37"
	local hexB = if pDef and pDef.hex and pDef.hex[2] then pDef.hex[2] else "#64DFDF"
	local vialCol = PotionRegistry.computeOklabVialColor(hexA, hexB, 0.5)
	local char = player.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
	if hrp and hrp:IsA("BasePart") then
		Remotes.getEvent("CombatFeedback"):FireClient(player, {
			kind = "PotionAscension",
			position = hrp.Position,
			color = vialCol,
			duration = 1.6,
		})
	end

	PlayerDataService.updateVisuals(player)
	return true, string.format("ASCENDED TO RANK %d! (%s)", targetRank, if pDef then pDef.name else pid)
end

function PotionAlchemyService.handleAction(
	player: Player,
	payload: any,
	isNearCauldronFn: (Player) -> boolean
)
	if not RemoteSanitizer.checkRateLimit("AlchemyAction", player.UserId, 4, 1.0) then
		return
	end
	if not RemoteSanitizer.assertSafeTable(payload, 2, 12) then
		return
	end
	local action = RemoteSanitizer.cleanString(payload.action, 32)
	if not action then
		return
	end

	RemoteSanitizer.withPlayerTxLock(player.UserId, "Alchemy_" .. action, function()
		if action == "BrewPotion" then
			local ok, msg = PotionAlchemyService.brewPotion(player, isNearCauldronFn(player))
			PlayerDataService.notify(player, msg, if ok then Color3.fromRGB(102, 206, 198) else Color3.fromRGB(217, 134, 96))
			PlayerDataService.syncClient(player)
		elseif action == "TransmuteCharacteristic" then
			local fam = RemoteSanitizer.cleanString(payload.sourceFamily, 32)
			local grade = RemoteSanitizer.intRange(payload.grade, 1, 9)
			if not fam or not grade then
				return
			end
			local ok, msg = PotionAlchemyService.transmuteCharacteristic(player, fam, grade, isNearCauldronFn(player))
			PlayerDataService.notify(player, msg, if ok then Color3.fromRGB(156, 206, 217) else Color3.fromRGB(217, 134, 96))
			PlayerDataService.syncClient(player)
		elseif action == "DrinkPotion" then
			local ok, msg = PotionAlchemyService.drinkPotion(player)
			PlayerDataService.notify(player, msg, if ok then Color3.fromRGB(217, 198, 86) else Color3.fromRGB(217, 134, 96))
			PlayerDataService.syncClient(player)
		elseif action == "InspectCompendium" then
			local session = PlayerDataService.getSession(player)
			if session then
				PlayerDataService.syncClient(player)
			end
		end
	end)
end

return PotionAlchemyService
