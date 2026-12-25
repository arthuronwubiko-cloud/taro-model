--!strict
-- Island #2 Gull-Cry Lighthouse — Consolidated Pathway Diviner (Madame Daly),
-- Council of Six Order Mentors, Air-Walk (Geppo) Teacher & #22 Pathway Eraser Service.
-- Acyclic module: depends only on Shared/*, LoadoutExclusivityService, PlayerDataService, TelemetryService, TitleService.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local PathwaysFolder = Shared:WaitForChild("Pathways")
local PathwayRegistry = require(PathwaysFolder:WaitForChild("PathwayRegistry"))
local PathwaySanctumConfig = require(Shared:WaitForChild("PathwaySanctumConfig"))
local MasteryConfig = require(Shared:WaitForChild("MasteryConfig"))
local Remotes = require(Shared:WaitForChild("Remotes"))

local LoadoutExclusivityService = require(script.Parent:WaitForChild("LoadoutExclusivityService"))
local PlayerDataService = require(script.Parent:WaitForChild("PlayerDataService"))
local TelemetryService = require(script.Parent:WaitForChild("TelemetryService"))
local TitleService = require(script.Parent:WaitForChild("TitleService"))

local PathwayDivinerService = {}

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

function PathwayDivinerService.cleanupPlayer(player: Player)
	lastCallAt[player] = nil
end

local function performRollOrInitiate(player: Player, session: any, currency: string, isNearSanctum: boolean)
	if not isNearSanctum then
		PlayerDataService.notify(player, "Sail to Madame Daly on Island #2 Gull-Cry Lighthouse to awaken or reroll your Pathway!", Color3.fromRGB(255, 186, 96))
		return
	end

	local profile = session.profile
	local isFirstTime = (profile.activePathwayId == nil)
	local useTarots = (not isFirstTime) and (currency == "Tarots")
	local cost = if isFirstTime
		then PathwaySanctumConfig.PATHWAY_INITIATION_COST_VERITS
		elseif useTarots then PathwaySanctumConfig.PATHWAY_REROLL_COST_TAROTS
		else PathwaySanctumConfig.PATHWAY_REROLL_COST_VERITS

	if useTarots then
		if profile.tarots < cost then
			PlayerDataService.notify(player, string.format("Need %d Tarots for Pathway Reroll!", cost), Color3.fromRGB(255, 128, 128))
			return
		end
	else
		if profile.verits < cost then
			local label = if isFirstTime then "Pathway Initiation" else "Pathway Reroll"
			PlayerDataService.notify(player, string.format("Need %d V| for %s!", cost, label), Color3.fromRGB(255, 128, 128))
			return
		end
	end

	-- Verify exclusivity switch succeeds BEFORE deducting currency (zero currency loss on combat-tag failure!)
	local rolled = PathwayRegistry.rollGacha()
	local ok, msg = LoadoutExclusivityService.setActivePathway(profile :: any, session :: any, rolled.id)
	if not ok then
		PlayerDataService.notify(player, msg, Color3.fromRGB(255, 128, 128))
		return
	end

	if useTarots then
		profile.tarots -= cost
		TelemetryService.logEconomy(player, "Sink", "Tarots", cost, profile.tarots, "Shop", "pathway_reroll")
	else
		profile.verits -= cost
		local ctx = if isFirstTime then "PathwayInitiation" else "pathway_reroll"
		TelemetryService.logEconomy(player, "Sink", "Verits", cost, profile.verits, "Shop", ctx)
	end

	if isFirstTime then
		profile.onboardingFunnelStep = math.max(profile.onboardingFunnelStep or 1, 5)
		TelemetryService.logFunnelStep(player, "FirstSeaOnboarding", 5, "AwakenedPathwayAtGullCry")
		-- Grant Seq 9 Starter Potion archive entry
		local potKey = rolled.id .. "_Seq9"
		profile.elixirVault[potKey] = nil
	end

	session.dirty = true
	TitleService.unlock(player, profile :: any, "t031")
	PlayerDataService.updateVisuals(player)
	local seqNow = profile.pathwaySequence or 9
	local col = PathwayRegistry.hexToColor3(rolled.hex[1])
	PlayerDataService.notify(
		player,
		string.format(
			"%s: %s (Seq %d)! %s",
			if isFirstTime then "PATHWAY AWAKENED" else "PATHWAY SWITCHED",
			rolled.name,
			seqNow,
			if isFirstTime then "Seq 9 Starter Potion administered." else "Previous Pathway Mastery archived."
		),
		col
	)
	Remotes.getEvent("OnboardingSync"):FireClient(player, {
		kind = "PathwayAwakened",
		pathwayId = rolled.id,
		pathwayName = rolled.name,
		sequence = seqNow,
	})
	PlayerDataService.syncClient(player)
end

function PathwayDivinerService.handleAction(
	player: Player,
	payload: any,
	isNearSanctumFn: (Player) -> boolean,
	isNearPhenom22Fn: (Player) -> boolean
)
	if typeof(payload) ~= "table" or typeof(payload.action) ~= "string" then
		return
	end
	if not checkRateLimit(player) then
		return
	end
	local session = PlayerDataService.getSession(player)
	if not session then
		return
	end
	local action = payload.action
	local profile = session.profile

	if action == "Initiate" then
		performRollOrInitiate(player, session, "Verits", isNearSanctumFn(player))

	elseif action == "RollGacha" then
		local cur = if payload.currency == "Tarots" then "Tarots" else "Verits"
		performRollOrInitiate(player, session, cur, isNearSanctumFn(player))

	elseif action == "LearnGeppo" then
		if not isNearSanctumFn(player) then
			PlayerDataService.notify(player, "Visit the spiral stair gallery on Island #2 Gull-Cry Lighthouse!", Color3.fromRGB(255, 186, 96))
			return
		end
		if profile.airJumpUnlocked == true then
			PlayerDataService.notify(player, "You have already mastered Air-Walk (Geppo)!", Color3.fromRGB(168, 224, 255))
			return
		end
		local price = PathwaySanctumConfig.GEPPO_TEACHER_COST_VERITS
		if profile.verits < price then
			PlayerDataService.notify(player, string.format("Need %d V| to learn Air-Walk (Geppo)!", price), Color3.fromRGB(255, 128, 128))
			return
		end
		profile.verits -= price
		profile.airJumpUnlocked = true
		session.dirty = true
		TelemetryService.logEconomy(player, "Sink", "Verits", price, profile.verits, "Shop", "learn_geppo")
		PlayerDataService.notify(player, "AIR-WALK (GEPPO) MASTERED! Chain Jump [Space] mid-air!", Color3.fromRGB(112, 245, 198))
		PlayerDataService.syncClient(player)

	elseif action == "InspectMentor" then
		local mentor = PathwaySanctumConfig.getMentorForPathway(profile.activePathwayId)
		local dig = math.floor((profile.seq7DigestionPct or 0) + 0.5)
		PlayerDataService.notify(
			player,
			string.format("[%s] Digestion: %d%% — %s", mentor.mentorName, dig, mentor.digestionPrinciple),
			mentor.accentColor
		)

	elseif action == "ClaimSea2Seal" then
		if not isNearSanctumFn(player) then
			PlayerDataService.notify(player, "Speak to your Order Mentor inside #2 Gull-Cry Lighthouse Sanctum!", Color3.fromRGB(255, 186, 96))
			return
		end
		if profile.sea2AscensionSeal == true then
			PlayerDataService.notify(player, "You already hold the Second-Sea Ascension Seal! Sail to #20 Sefirah Astral Throne.", Color3.fromRGB(255, 224, 112))
			return
		end
		local lvOk = profile.level >= 1850
		local seqOk = profile.pathwaySequence ~= nil and profile.pathwaySequence <= 7
		local digOk = (profile.seq7DigestionPct or 0) >= 100
		if not (lvOk and seqOk and digOk) then
			PlayerDataService.notify(
				player,
				string.format("Seal requires Lv 1,850 (%d), Seq 7 (%s), and 100%% Digestion (%d%%).", profile.level, tostring(profile.pathwaySequence or "Mortal"), math.floor(profile.seq7DigestionPct or 0)),
				Color3.fromRGB(255, 168, 92)
			)
			return
		end
		profile.sea2AscensionSeal = true
		session.dirty = true
		PlayerDataService.notify(player, "SECOND-SEA ASCENSION SEAL GRANTED! Sail to #20 Sefirah Astral Throne's Astral Ferryman!", Color3.fromRGB(255, 224, 96))
		PlayerDataService.syncClient(player)

	elseif action == "DemigodRitual" then
		if (profile.currentSeaId or 1) == 1 then
			PlayerDataService.notify(player, "First Sea caps Players at Sequence 7! Demigod Rituals (Seq 6–4) unlock in Second Sea (Place 2).", Color3.fromRGB(255, 198, 92))
			return
		end
		local pid = profile.activePathwayId
		if not pid then
			PlayerDataService.notify(player, "Bind a Pathway before performing the Demigod Ritual!", Color3.fromRGB(255, 148, 92))
			return
		end
		if profile.demigodUnlocked == true then
			PlayerDataService.notify(player, "The Demigod Ritual is already complete!", Color3.fromRGB(255, 212, 92))
			return
		end
		local mastery = profile.masteryArchive["pathway:" .. pid] or 1
		if mastery < 200 then
			PlayerDataService.notify(player, string.format("Reach Pathway Mastery 200 first! (Current: %d/200)", mastery), Color3.fromRGB(255, 168, 92))
			return
		end
		if profile.tarots < 500 then
			PlayerDataService.notify(player, "Need 500 Tarots to complete the Demigod Ritual!", Color3.fromRGB(255, 128, 128))
			return
		end
		profile.tarots -= 500
		profile.demigodUnlocked = true
		profile.pathwaySequence = PathwayRegistry.getSequenceFromMastery(mastery, true, profile.currentSeaId or 1)
		session.dirty = true
		TelemetryService.logEconomy(player, "Sink", "Tarots", 500, profile.tarots, "Shop", "demigod_ritual")
		TitleService.unlock(player, profile :: any, "t032")
		PlayerDataService.updateVisuals(player)
		local seaCap = MasteryConfig.getMasteryCap(profile.currentSeaId or 2)
		PlayerDataService.notify(player, string.format("DEMIGOD RITUAL COMPLETE! (Sea cap Mas %d, Seq %d)", seaCap, profile.pathwaySequence or 4), Color3.fromRGB(255, 212, 72))
		PlayerDataService.syncClient(player)

	elseif action == "ErasePathway" then
		if not isNearPhenom22Fn(player) then
			PlayerDataService.notify(player, "The Pathway Eraser appears exclusively at #22 Calderon's Drifting Graveyard (Day 2 Phenomenon)!", Color3.fromRGB(255, 168, 96))
			return
		end
		local ok, msg = LoadoutExclusivityService.erasePathway(profile :: any)
		if ok then
			session.dirty = true
			TitleService.unlock(player, profile :: any, "t083")
			PlayerDataService.updateVisuals(player)
			PlayerDataService.syncClient(player)
		end
		PlayerDataService.notify(player, msg, Color3.fromRGB(178, 223, 219))
	end
end

return PathwayDivinerService
