--!strict
-- Sequence Potion Alchemy & Cauldron Service (Old Neil on Island #2 Gull-Cry Lighthouse + Sea 2/3 Cauldrons)
-- Enforces Mandatory Sequence Potion Gate (Seq 8 -> Seq 1), 3:1 Characteristic Transmutation,
-- 1.6s non-vocal Ascension Ceremony with i-frames, and Titles #146/#148/#149/#150.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local PathwaysFolder = Shared:WaitForChild("Pathways")
local PathwayRegistry = require(PathwaysFolder:WaitForChild("PathwayRegistry"))
local PathwaySanctumConfig = require(Shared:WaitForChild("PathwaySanctumConfig"))
local PotionRegistry = require(Shared:WaitForChild("PotionRegistry"))
local DevArsenalConfig = require(Shared:WaitForChild("DevArsenalConfig"))
local Remotes = require(Shared:WaitForChild("Remotes"))

local LoadoutExclusivityService = require(script.Parent:WaitForChild("LoadoutExclusivityService"))
local PlayerDataService = require(script.Parent:WaitForChild("PlayerDataService"))
local TelemetryService = require(script.Parent:WaitForChild("TelemetryService"))
local TitleService = require(script.Parent:WaitForChild("TitleService"))

local PotionAlchemyService = {}

local RATE_LIMIT_SEC = 0.35
local lastCallAt: { [Player]: number } = {}

local function checkRateLimit(player: Player): boolean
	local now = os.clock()
	local prev = lastCallAt[player] or 0
	if now - prev < RATE_LIMIT_SEC then
		return false
	end
	lastCallAt[player] = now
	return true
end

function PotionAlchemyService.cleanupPlayer(player: Player)
	lastCallAt[player] = nil
end

function PotionAlchemyService.brewPotion(player: Player, isNearCauldron: boolean): (boolean, string)
	if not isNearCauldron then
		return false, "Visit Master Apothecary Old Neil's Alembic Cauldron on Island #2 Gull-Cry Lighthouse!"
	end
	local session = PlayerDataService.getSession(player)
	if not session then
		return false, "Session unavailable."
	end
	local profile = session.profile
	local pid = profile.activePathwayId
	if not pid then
		return false, "Awaken a Sequence 9 Pathway with Madame Daly first (5,000 V|)."
	end
	if DevArsenalConfig.isDeveloperPathway(pid) or (profile.pathwaySequence or 9) <= 0 then
		return false, "Sequence 0 / Developer Pathways are excluded from public cauldron alchemy."
	end
	local curSeq = profile.pathwaySequence or 9
	local targetSeq = curSeq - 1
	local seaId = profile.currentSeaId or 1
	local seaCeiling = PotionRegistry.getSeaSequenceCeiling(seaId)
	if targetSeq < 1 then
		return false, "You have already reached Arch-Sequence 1!"
	end
	if targetSeq < seaCeiling then
		return false, string.format("Sea %d caps Sequence Potion brewing at Sequence %d!", seaId, seaCeiling)
	end
	local recipe = PotionRegistry.getRecipe(targetSeq)
	if not recipe then
		return false, "No recipe found for Sequence " .. tostring(targetSeq)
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
		TelemetryService.logEconomy(player, "Sink", "Verits", recipe.veritCost, profile.verits, "Alchemy", "brew_seq_" .. tostring(targetSeq))
	end
	if recipe.tarotCost > 0 then
		profile.tarots -= recipe.tarotCost
		TelemetryService.logEconomy(player, "Sink", "Tarots", recipe.tarotCost, profile.tarots, "Alchemy", "brew_seq_" .. tostring(targetSeq))
	end

	local potKey = PotionRegistry.getPotionKey(pid, targetSeq)
	profile.elixirVault[potKey] = (profile.elixirVault[potKey] or 0) + 1
	profile.brewedPotionsCareerCount = (profile.brewedPotionsCareerCount or 0) + 1
	session.dirty = true

	TitleService.unlock(player, profile :: any, "t146")
	if profile.brewedPotionsCareerCount >= 10 then
		TitleService.unlock(player, profile :: any, "t149")
	end

	local pDef = PathwayRegistry.get(pid)
	local pName = if pDef then pDef.name else pid
	return true, string.format("CONCOCTED: %s Sequence %d Potion! Stored in Elixir Vault.", pName, targetSeq)
end

function PotionAlchemyService.transmuteCharacteristic(
	player: Player,
	sourceFamily: string,
	grade: number,
	isNearCauldron: boolean
): (boolean, string)
	if not isNearCauldron then
		return false, "Visit Master Apothecary Old Neil's Alembic Cauldron on #2 Gull-Cry Lighthouse!"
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
		return false, "Unknown Characteristic family."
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
		return false, "Leave combat before drinking a Sequence Potion!"
	end
	local profile = session.profile
	local pid = profile.activePathwayId
	if not pid then
		return false, "You have no active Pathway."
	end
	if DevArsenalConfig.isDeveloperPathway(pid) or (profile.pathwaySequence or 9) <= 0 then
		return false, "Sequence 0 / Developer Pathways cannot consume public Sequence Potions."
	end
	local curSeq = profile.pathwaySequence or 9
	local targetSeq = curSeq - 1
	local seaId = profile.currentSeaId or 1
	local seaCeiling = PotionRegistry.getSeaSequenceCeiling(seaId)
	if targetSeq < seaCeiling then
		return false, string.format("Sea %d caps your Pathway at Sequence %d!", seaId, seaCeiling)
	end
	local potKey = PotionRegistry.getPotionKey(pid, targetSeq)
	local ownedCount = profile.elixirVault[potKey] or 0
	if ownedCount <= 0 then
		return false, string.format("You do not hold a Sequence %d Potion in your Elixir Vault!", targetSeq)
	end
	local recipe = PotionRegistry.getRecipe(targetSeq)
	if not recipe then
		return false, "Invalid potion recipe."
	end
	local mastery = profile.masteryArchive["pathway:" .. pid] or 1
	if mastery < recipe.masteryReq then
		return false, string.format("Need Pathway Mastery Lv %d before drinking Seq %d Potion (current: %d)!", recipe.masteryReq, targetSeq, mastery)
	end
	if recipe.digestionReq > 0 and (profile.seq7DigestionPct or 0) < recipe.digestionReq then
		return false, string.format("Need %d%% Acting Digestion before drinking Seq %d Potion!", recipe.digestionReq, targetSeq)
	end

	-- Consume 1 vial and execute 1.6s i-frame non-vocal Ascension Ceremony
	profile.elixirVault[potKey] = if ownedCount > 1 then ownedCount - 1 else nil
	profile.pathwaySequence = targetSeq
	session.iframeUntil = math.max(session.iframeUntil or 0, os.clock() + 1.6)
	session.dirty = true

	if targetSeq == 7 then
		TitleService.unlock(player, profile :: any, "t148")
	elseif targetSeq == 1 then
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
	return true, string.format("ASCENDED TO SEQUENCE %d! (%s)", targetSeq, if pDef then pDef.name else pid)
end

function PotionAlchemyService.handleAction(
	player: Player,
	payload: any,
	isNearCauldronFn: (Player) -> boolean
)
	if typeof(payload) ~= "table" or typeof(payload.action) ~= "string" then
		return
	end
	if not checkRateLimit(player) then
		return
	end
	local action = payload.action
	if action == "BrewPotion" then
		local ok, msg = PotionAlchemyService.brewPotion(player, isNearCauldronFn(player))
		PlayerDataService.notify(player, msg, if ok then Color3.fromRGB(102, 232, 212) else Color3.fromRGB(255, 148, 102))
		PlayerDataService.syncClient(player)
	elseif action == "TransmuteCharacteristic" then
		if typeof(payload.sourceFamily) ~= "string" or typeof(payload.grade) ~= "number" then
			return
		end
		local ok, msg = PotionAlchemyService.transmuteCharacteristic(player, payload.sourceFamily, payload.grade, isNearCauldronFn(player))
		PlayerDataService.notify(player, msg, if ok then Color3.fromRGB(168, 224, 255) else Color3.fromRGB(255, 148, 102))
		PlayerDataService.syncClient(player)
	elseif action == "DrinkPotion" then
		local ok, msg = PotionAlchemyService.drinkPotion(player)
		PlayerDataService.notify(player, msg, if ok then Color3.fromRGB(255, 224, 96) else Color3.fromRGB(255, 148, 102))
		PlayerDataService.syncClient(player)
	elseif action == "InspectCompendium" then
		local session = PlayerDataService.getSession(player)
		if session then
			PlayerDataService.syncClient(player)
		end
	end
end

return PotionAlchemyService
