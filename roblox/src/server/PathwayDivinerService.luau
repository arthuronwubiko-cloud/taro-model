--!strict
-- Island #2 Seagull Lighthouse — Consolidated Pathway Diviner (Madam Clara),
-- Council of Six Order Mentors, Air Step Teacher & #22 Pathway Eraser Service.
-- Acyclic module: depends only on Shared/*, LoadoutExclusivityService, PlayerDataService, TelemetryService, TitleService.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local PathwaysFolder = Shared:WaitForChild("Pathways")
local PathwayRegistry = require(PathwaysFolder:WaitForChild("PathwayRegistry"))
local PathwaySanctumConfig = require(Shared:WaitForChild("PathwaySanctumConfig"))
local MasteryConfig = require(Shared:WaitForChild("MasteryConfig"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local RemoteSanitizer = require(Shared:WaitForChild("RemoteSanitizer"))

local LoadoutExclusivityService = require(script.Parent:WaitForChild("LoadoutExclusivityService"))
local PlayerDataService = require(script.Parent:WaitForChild("PlayerDataService"))
local TelemetryService = require(script.Parent:WaitForChild("TelemetryService"))
local TitleService = require(script.Parent:WaitForChild("TitleService"))

local PathwayDivinerService = {}

function PathwayDivinerService.cleanupPlayer(player: Player)
	RemoteSanitizer.clearPlayer(player.UserId)
end

local function performRollOrInitiate(player: Player, session: any, currency: string, isNearSanctum: boolean)
	if not isNearSanctum then
		PlayerDataService.notify(player, "Sail to Madam Clara on Island #2 Seagull Lighthouse to awaken or reroll your Pathway!", Color3.fromRGB(217, 168, 86))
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
			PlayerDataService.notify(player, string.format("Need %d Tarots for Pathway Reroll!", cost), Color3.fromRGB(217, 114, 114))
			return
		end
	else
		if profile.verits < cost then
			local label = if isFirstTime then "Pathway Initiation" else "Pathway Reroll"
			PlayerDataService.notify(player, string.format("Need %d V| for %s!", cost, label), Color3.fromRGB(217, 114, 114))
			return
		end
	end

	-- Verify exclusivity switch succeeds BEFORE deducting currency (zero currency loss on combat-tag failure!)
	local rolled = PathwayRegistry.rollGacha()
	local ok, msg = LoadoutExclusivityService.setActivePathway(profile :: any, session :: any, rolled.id)
	if not ok then
		PlayerDataService.notify(player, msg, Color3.fromRGB(217, 114, 114))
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
		TelemetryService.logFunnelStep(player, "FirstSeaOnboarding", 5, "AwakenedPathwayAtLighthouse")
		local potKey = rolled.id .. "_Rank9"
		profile.elixirVault[potKey] = nil
	end

	session.dirty = true
	TitleService.unlock(player, profile :: any, "t031")
	PlayerDataService.updateVisuals(player)
	local rankNow = profile.pathwayRank or 9
	local col = PathwayRegistry.hexToColor3(rolled.hex[1])
	PlayerDataService.notify(
		player,
		string.format(
			"%s: %s (Rank %d)! %s",
			if isFirstTime then "PATHWAY AWAKENED" else "PATHWAY SWITCHED",
			rolled.name,
			rankNow,
			if isFirstTime then "Rank 9 Starter Tonic administered." else "Previous Pathway Mastery archived."
		),
		col
	)
	Remotes.getEvent("OnboardingSync"):FireClient(player, {
		kind = "PathwayAwakened",
		pathwayId = rolled.id,
		pathwayName = rolled.name,
		rank = rankNow,
	})
	PlayerDataService.syncClient(player)
end

function PathwayDivinerService.handleAction(
	player: Player,
	payload: any,
	isNearSanctumFn: (Player) -> boolean,
	isNearPhenom22Fn: (Player) -> boolean
)
	if not RemoteSanitizer.checkRateLimit("PathwayAction", player.UserId, 3, 1.0) then
		return
	end
	if not RemoteSanitizer.assertSafeTable(payload, 2, 12) then
		return
	end
	local action = RemoteSanitizer.cleanString(payload.action, 32)
	if not action then
		return
	end

	RemoteSanitizer.withPlayerTxLock(player.UserId, "Pathway_" .. action, function()
		local session = PlayerDataService.getSession(player)
		if not session or session.loadFailed then
			return
		end
		local profile = session.profile

		if action == "Initiate" then
			performRollOrInitiate(player, session, "Verits", isNearSanctumFn(player))

		elseif action == "RollGacha" then
			local cur = if payload.currency == "Tarots" then "Tarots" else "Verits"
			performRollOrInitiate(player, session, cur, isNearSanctumFn(player))

		elseif action == "LearnAirStep" then
			if not isNearSanctumFn(player) then
				PlayerDataService.notify(player, "Visit the curved stair gallery on Island #2 Seagull Lighthouse!", Color3.fromRGB(217, 168, 86))
				return
			end
			if profile.airJumpUnlocked == true then
				PlayerDataService.notify(player, "You have already mastered Air Step!", Color3.fromRGB(156, 206, 217))
				return
			end
			local price = PathwaySanctumConfig.AIR_STEP_TEACHER_COST_VERITS or 10000
			if profile.verits < price then
				PlayerDataService.notify(player, string.format("Need %d V| to learn Air Step!", price), Color3.fromRGB(217, 114, 114))
				return
			end
			profile.verits -= price
			profile.airJumpUnlocked = true
			session.dirty = true
			TelemetryService.logEconomy(player, "Sink", "Verits", price, profile.verits, "Shop", "learn_air_step")
			PlayerDataService.notify(player, "AIR STEP MASTERED! Chain Jump [Space] mid-air!", Color3.fromRGB(108, 212, 178))
			PlayerDataService.syncClient(player)

		elseif action == "InspectMentor" then
			local mentor = PathwaySanctumConfig.getMentorForPathway(profile.activePathwayId)
			local tunePct = math.floor((profile.rank7MasteryPct or 0) + 0.5)
			PlayerDataService.notify(
				player,
				string.format("[%s] Tuning: %d%% — %s", mentor.mentorName, tunePct, mentor.tuningPrinciple or mentor.principle or "Master your Path."),
				mentor.accentColor
			)

		elseif action == "ClaimSea2Seal" then
			if not isNearSanctumFn(player) then
				PlayerDataService.notify(player, "Speak to your Order Mentor inside #2 Seagull Lighthouse Sanctum!", Color3.fromRGB(217, 168, 86))
				return
			end
			if profile.sea2AscensionSeal == true then
				PlayerDataService.notify(player, "You already hold the Second-Sea Ascension Seal! Sail to #20 Starlight Throne.", Color3.fromRGB(217, 198, 98))
				return
			end
			local lvOk = profile.level >= 1850
			local rankOk = profile.pathwayRank ~= nil and profile.pathwayRank <= 7
			local tuneOk = (profile.rank7MasteryPct or 0) >= 100
			if not (lvOk and rankOk and tuneOk) then
				PlayerDataService.notify(
					player,
					string.format("Seal requires Lv 1,850 (%d), Rank 7 (%s), and 100%% Tuning (%d%%).", profile.level, tostring(profile.pathwayRank or "Unawakened"), math.floor(profile.rank7MasteryPct or 0)),
					Color3.fromRGB(217, 152, 86)
				)
				return
			end
			profile.sea2AscensionSeal = true
			session.dirty = true
			PlayerDataService.notify(player, "SECOND-SEA ASCENSION SEAL GRANTED! Sail to #20 Starlight Throne's Ferryman!", Color3.fromRGB(217, 198, 86))
			PlayerDataService.syncClient(player)

		elseif action == "DemigodRitual" then
			if (profile.currentSeaId or 1) == 1 then
				PlayerDataService.notify(player, "First Sea caps Players at Rank 7! High-Rank Rituals (Rank 6–4) unlock in Second Sea (Place 2).", Color3.fromRGB(217, 178, 86))
				return
			end
			local pid = profile.activePathwayId
			if not pid then
				PlayerDataService.notify(player, "Bind a Pathway before performing the High-Rank Ritual!", Color3.fromRGB(217, 134, 86))
				return
			end
			if profile.demigodUnlocked == true then
				PlayerDataService.notify(player, "The High-Rank Ritual is already complete!", Color3.fromRGB(217, 190, 86))
				return
			end
			local mastery = profile.masteryArchive["pathway:" .. pid] or 1
			if mastery < 200 then
				PlayerDataService.notify(player, string.format("Reach Pathway Mastery 200 first! (Current: %d/200)", mastery), Color3.fromRGB(217, 152, 86))
				return
			end
			if profile.tarots < 500 then
				PlayerDataService.notify(player, "Need 500 Tarots to complete the High-Rank Ritual!", Color3.fromRGB(217, 114, 114))
				return
			end
			profile.tarots -= 500
			profile.demigodUnlocked = true
			-- Mandatory Rank Tonic Gate: NEVER auto-promote pathwayRank on ritual alone;
			-- player must brew/drink Rank 6->4 tonics via Alchemist Reid (PotionAlchemyService).
			session.dirty = true
			TelemetryService.logEconomy(player, "Sink", "Tarots", 500, profile.tarots, "Shop", "high_rank_ritual")
			TitleService.unlock(player, profile :: any, "t032")
			PlayerDataService.updateVisuals(player)
			local seaCap = MasteryConfig.getMasteryCap(profile.currentSeaId or 2)
			PlayerDataService.notify(player, string.format("HIGH-RANK RITUAL COMPLETE! (Sea cap Mas %d — brew & drink your next Rank Tonic at Alchemist Reid!)", seaCap), Color3.fromRGB(217, 186, 68))
			PlayerDataService.syncClient(player)

		elseif action == "ErasePathway" then
			if not isNearPhenom22Fn(player) then
				PlayerDataService.notify(player, "The Pathway Eraser appears exclusively at #22 Sunken Graveyard (Day 2 Event)!", Color3.fromRGB(217, 152, 86))
				return
			end
			local ok, msg = LoadoutExclusivityService.erasePathway(profile :: any)
			if ok then
				session.dirty = true
				TitleService.unlock(player, profile :: any, "t083")
				PlayerDataService.updateVisuals(player)
				PlayerDataService.syncClient(player)
			end
			PlayerDataService.notify(player, msg, Color3.fromRGB(168, 208, 204))
		end
	end)
end

return PathwayDivinerService
