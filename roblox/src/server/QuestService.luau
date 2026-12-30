--!strict
-- 63-Island Three-Sea Quest Service:
--   * Boot validator: assertEveryIslandAcrossAllSeasHasQuestGiver()
--   * Party (Mutual Ally) shared kill credit (<= 180 studs, >= 15% damage share)
--   * 6-second remote [REPEAT QUEST] window & Lv 25 #2 Seagull Lighthouse breadcrumb
--   * Discovery Codex full-island bonus & Guild Titles #151/#152/#153
--   * 40m Timed Event despawn 50% prorated Tarots consolation

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Islands = require(Shared:WaitForChild("Islands"))
local IslandCoordinateAtlas = require(Shared:WaitForChild("IslandCoordinateAtlas"))
local QuestGiverAtlas = require(Shared:WaitForChild("QuestGiverAtlas"))
local BoundRelicRegistry = require(Shared:WaitForChild("BoundRelicRegistry"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local RemoteSanitizer = require(Shared:WaitForChild("RemoteSanitizer"))

local AllyService = require(script.Parent:WaitForChild("AllyService"))
local DisconnectGraceService = require(script.Parent:WaitForChild("DisconnectGraceService"))
local PlayerDataService = require(script.Parent:WaitForChild("PlayerDataService"))
local TelemetryService = require(script.Parent:WaitForChild("TelemetryService"))
local TitleService = require(script.Parent:WaitForChild("TitleService"))

local QuestService = {}

local REPEAT_WINDOW_SEC = 6.0
local PARTY_CREDIT_RADIUS = 180
local PARTY_CREDIT_MIN_SHARE = 0.15
local NPC_PROXIMITY_MARGIN = 160

local PHENOM_INDEX_TO_CLOCK_ID: { [number]: string } = {
	[21] = "floating_market",
	[22] = "sunken_graveyard",
	[23] = "boiling_salt_flats",
	[24] = "sunken_sea_ribs",
	[25] = "northern_ice_ribbon",
	[26] = "grand_clock_isle",
}

local function getActivePhenomenonSnapshot(): any?
	local clockMod = script.Parent:FindFirstChild("PhenomenaClockService")
	if not clockMod then return nil end
	local ok, clockSvc = pcall(require, clockMod)
	if ok and clockSvc and type(clockSvc.getSnapshot) == "function" then
		local okSnap, snap = pcall(clockSvc.getSnapshot)
		if okSnap then return snap end
	end
	return nil
end

local function isPlayerNearPosition(player: Player, targetPos: Vector3, maxDist: number): boolean
	local ch = player.Character
	local hrp = if ch then ch:FindFirstChild("HumanoidRootPart") else nil
	if not hrp or not hrp:IsA("BasePart") then return false end
	return (hrp.Position - targetPos).Magnitude <= maxDist
end

function QuestService.isPlayerNearQuestGiver(player: Player, entry: any, isNearIslandQuestNpcFn: ((Player, Islands.IslandDef) -> boolean)?, isNearPhenomenonFn: ((Player, string) -> boolean)?): (boolean, string?)
	if not entry then return false, "Quest giver location unavailable." end
	local islIdx = QuestGiverAtlas.ID_TO_FIRST_SEA_INDEX[entry.IslandId]
	-- Sea 1 permanent islands (#0..#20)
	if islIdx ~= nil and islIdx <= 20 then
		local isl = Islands.getByIndex(islIdx)
		if isl and isNearIslandQuestNpcFn and not isNearIslandQuestNpcFn(player, isl) then return false, "Move closer to " .. entry.NPCDisplayName .. " to accept quests!" end
		return true, nil
	end

	-- Sea 1 vaulted Phenomenon islands (#21..#26)
	if islIdx ~= nil and islIdx >= 21 then
		local clockId = PHENOM_INDEX_TO_CLOCK_ID[islIdx]
		if isNearPhenomenonFn then
			if not isNearPhenomenonFn(player, clockId or entry.IslandId) then return false, "Travel to the active " .. entry.IslandDisplayName .. " Phenomenon to accept quests!" end
			return true, nil
		end
		local snap = getActivePhenomenonSnapshot()
		if not snap or snap.activePhenomenonId ~= clockId or not snap.activePhenomenonCenter then return false, entry.IslandDisplayName .. " is currently vaulted — wait for its Phenomenon window!" end
		local atlasEntry = if clockId then IslandCoordinateAtlas.getById(clockId) else nil
		local radius = (if atlasEntry then atlasEntry.radius else 650) + NPC_PROXIMITY_MARGIN
		if not isPlayerNearPosition(player, snap.activePhenomenonCenter, radius) then return false, "Sail closer to " .. entry.NPCDisplayName .. " on " .. entry.IslandDisplayName .. "!" end
		return true, nil
	end

	-- Sea 2 & Sea 3 quests (islIdx == nil): resolve via IslandCoordinateAtlas + Phenomenon sockets
	local atlasEntry = IslandCoordinateAtlas.getById(entry.IslandId)
	if not atlasEntry then return false, "Quest giver location unavailable." end
	if entry.IsPhenomenon == true then
		if isNearPhenomenonFn then
			if not isNearPhenomenonFn(player, entry.IslandId) then return false, "Travel to the active " .. entry.IslandDisplayName .. " Phenomenon to accept quests!" end
			return true, nil
		end
		local snap = getActivePhenomenonSnapshot()
		if snap and snap.activePhenomenonId ~= nil and snap.activePhenomenonId ~= entry.IslandId then return false, entry.IslandDisplayName .. " is currently vaulted — wait for its Phenomenon window!" end
		local targetCenter = if snap and snap.activePhenomenonId == entry.IslandId and snap.activePhenomenonCenter then snap.activePhenomenonCenter else atlasEntry.center
		if not isPlayerNearPosition(player, targetCenter, atlasEntry.radius + NPC_PROXIMITY_MARGIN) then return false, "Sail closer to " .. entry.NPCDisplayName .. " on " .. entry.IslandDisplayName .. "!" end
		return true, nil
	end

	if not isPlayerNearPosition(player, atlasEntry.center, atlasEntry.radius + NPC_PROXIMITY_MARGIN) then return false, "Move closer to " .. entry.NPCDisplayName .. " on " .. entry.IslandDisplayName .. "!" end
	return true, nil
end

local lastCompleted: { [Player]: { questId: string, expiresAt: number } } = {}
local lv25BreadcrumbSent: { [Player]: boolean } = {}

function QuestService.cleanupPlayer(player: Player)
	lastCompleted[player] = nil
	lv25BreadcrumbSent[player] = nil
	RemoteSanitizer.clearPlayer(player.UserId)
end

function QuestService.init()
	local ok, msg = QuestGiverAtlas.assertEveryIslandAcrossAllSeasHasQuestGiver()
	if ok then
		print("[Taros QuestService] Atlas validated:", msg)
	else
		warn("[Taros QuestService] ATLAS VALIDATION ERROR:", msg)
	end
end

local function checkGuildTitles(player: Player, profile: any)
	local completed = profile.completedIslandQuests or {}
	local s1Done = 0
	local s1EventDone = false
	local s2Done = 0
	local s2EventDone = false
	local s3Done = 0
	local s3EventDone = false

	for _, entry in ipairs(QuestGiverAtlas.ALL) do
		local qMap = completed[entry.IslandId]
		local hasAny = false
		if type(qMap) == "table" then
			for _, cnt in pairs(qMap :: { [string]: any }) do
				if (tonumber(cnt) or 0) > 0 then
					hasAny = true
					break
				end
			end
		end
		if hasAny then
			if entry.SeaId == 1 then
				if entry.IsPhenomenon then
					s1EventDone = true
				else
					s1Done += 1
				end
			elseif entry.SeaId == 2 then
				if entry.IsPhenomenon then
					s2EventDone = true
				else
					s2Done += 1
				end
			elseif entry.SeaId == 3 then
				if entry.IsPhenomenon then
					s3EventDone = true
				else
					s3Done += 1
				end
			end
		end
	end

	if s1Done >= 21 then TitleService.unlock(player, profile, "t151") end
	if s2Done >= 15 then TitleService.unlock(player, profile, "t152") end
	if s1Done >= 21 and s2Done >= 15 and s3Done >= 13 and s1EventDone and s2EventDone and s3EventDone then TitleService.unlock(player, profile, "t153") end
end

local function setQuestFromAtlas(player: Player, session: any, entry: any, quest: any)
	local islandIndex = QuestGiverAtlas.ID_TO_FIRST_SEA_INDEX[entry.IslandId] or 1
	local kind: string = if quest.Category == "BossWarrant"
		then "Boss"
		elseif quest.Category == "NavalSweep" then "Naval"
		elseif quest.Category == "Breadcrumb" then "Breadcrumb"
		elseif quest.Category == "PhenomenonUrgent" then "Event"
		elseif quest.Category == "SafeCourier" then "Courier"
		else "Mob"

	local qState = {
		questId = quest.QuestId,
		islandId = entry.IslandId,
		islandIndex = islandIndex,
		kind = kind,
		targetName = quest.TargetNPCIds[1] or quest.Title,
		title = quest.Title,
		required = quest.RequiredKills,
		progress = 0,
		acceptedAt = os.time(),
	}
	session.profile.activeQuest = qState
	DisconnectGraceService.recordQuestProgress(player.UserId, qState)
	session.dirty = true

	if quest.QuestId == "Sea1_01_Q1" and (session.profile.onboardingFunnelStep or 1) < 2 then
		session.profile.onboardingFunnelStep = 2
		TelemetryService.logFunnelStep(player, "FirstSeaOnboarding", 2, "AcceptedSea1_01_Q1")
	end

	PlayerDataService.notify(player, string.format("QUEST ACCEPTED: %s (%d %s)", quest.Title, quest.RequiredKills, quest.TargetNPCIds[1] or "targets"), Color3.fromRGB(217, 186, 88))
	PlayerDataService.syncClient(player)
end

function QuestService.acceptQuestById(player: Player, questId: string, skipProximity: boolean?): (boolean, string)
	local session = PlayerDataService.getSession(player)
	if not session or session.loadFailed then return false, "Session unavailable." end
	local entry, quest = QuestGiverAtlas.getQuestById(questId)
	if not entry or not quest then return false, "Unknown QuestId: " .. questId end
	if not skipProximity and session.profile.level < quest.RequiredLevel then return false, string.format("Requires Level %d for %s.", quest.RequiredLevel, quest.Title) end
	setQuestFromAtlas(player, session, entry, quest)
	return true, "Accepted " .. quest.QuestId
end

function QuestService.completeActiveQuest(player: Player)
	local session = PlayerDataService.getSession(player)
	if not session or not session.profile.activeQuest then return end
	local q = session.profile.activeQuest
	local entry: any = nil
	local quest: any = nil
	if q.questId then
		entry, quest = QuestGiverAtlas.getQuestById(q.questId)
	end
	if not entry or not quest then
		entry = QuestGiverAtlas.getByFirstSeaIndex(q.islandIndex)
		if entry then quest = if q.kind == "Boss" then entry.Quests[#entry.Quests] else entry.Quests[1] end
	end
	if not entry or not quest then
		session.profile.activeQuest = nil
		PlayerDataService.syncClient(player)
		return
	end

	local profile = session.profile
	local artMods = BoundRelicRegistry.getModifiers((profile :: any).activeRelicId)
	local baseV = quest.RewardVerits or 0
	local vGain = math.floor(baseV * (1.0 + (artMods.veritsBonusPct or 0)) + 0.5)
	local tGain = quest.RewardTarots or 0
	local xpGain = quest.RewardEXP or 0

	profile.verits += vGain
	profile.tarots += tGain
	if vGain > 0 then TelemetryService.logEconomy(player, "Source", "Verits", vGain, profile.verits, "Gameplay", "quest_" .. quest.QuestId) end
	if tGain > 0 then TelemetryService.logEconomy(player, "Source", "Tarots", tGain, profile.tarots, "Gameplay", "quest_" .. quest.QuestId) end
	if quest.Category == "BossWarrant" then
		local aGain = math.max(500, math.floor(tGain * 120))
		if profile.aura < 2500000 then profile.aura = math.min(2500000, profile.aura + aGain) end
		TelemetryService.logProgressionComplete(player, "QuestAtlasBoss", q.islandIndex, entry.IslandDisplayName)
	end
	if quest.Category == "BossWarrant" or string.sub(tostring(quest.QuestId or ""), -3) == "_Q5" then
		-- Optional Wave 2 hook for NavalCargoAndScrollService.awardRiddleScroll(player, ctx)
		local scrollMod = script.Parent:FindFirstChild("NavalCargoAndScrollService")
		if scrollMod then
			local okScroll, scrollSvc = pcall(require, scrollMod)
			if okScroll and scrollSvc and type(scrollSvc.awardRiddleScroll) == "function" then pcall(scrollSvc.awardRiddleScroll, player, {
				questId = quest.QuestId,
				islandId = entry.IslandId,
				seaId = entry.SeaId,
			}) end
		end
	end

	-- Roll Reagent Reward Pouches
	local reagentNotes: { string } = {}
	if typeof(quest.ReagentRewards) == "table" then
		local rewardList: { any } = quest.ReagentRewards
		for _, spec in ipairs(rewardList) do
			if math.random() <= (tonumber(spec.DropChance) or 0) then
				local cnt = math.random(tonumber(spec.MinCount) or 1, tonumber(spec.MaxCount) or 1)
				local rId = tostring(spec.ReagentId or "")
				if rId ~= "" then
					PlayerDataService.addReagent(player, rId, cnt)
					table.insert(reagentNotes, string.format("+%dx %s", cnt, rId))
				end
			end
		end
	end

	-- Track Completed Island Quests & Discovery Codex full-island bonus
	profile.completedIslandQuests[entry.IslandId] = profile.completedIslandQuests[entry.IslandId] or {}
	local qMap = profile.completedIslandQuests[entry.IslandId]
	local prevCount = qMap[quest.QuestId] or 0
	qMap[quest.QuestId] = prevCount + 1
	if prevCount == 0 then
		local allDone = true
		local entryQuests: { any } = entry.Quests
		for _, qt in ipairs(entryQuests) do
			if (qMap[tostring(qt.QuestId or "")] or 0) <= 0 then
				allDone = false
				break
			end
		end
		if allDone then
			local codexBonus = if entry.SeaId == 3 then 100 elseif entry.SeaId == 2 then 50 else 25
			profile.tarots += codexBonus
			TelemetryService.logEconomy(player, "Source", "Tarots", codexBonus, profile.tarots, "Gameplay", "codex_" .. entry.IslandId)
			PlayerDataService.notify(player, string.format("DISCOVERY CODEX COMPLETE: %s! +%d Bonus Tarots!", entry.IslandDisplayName, codexBonus), Color3.fromRGB(217, 198, 86))
		end
	end

	if entry.IslandId == "Sea1_01" then TitleService.unlock(player, profile :: any, "t001") end
	if quest.QuestId == "Sea1_01_Q1" then
		local pAny: any = profile
		pAny.ftueStepsDone = if type(pAny.ftueStepsDone) == "table" then pAny.ftueStepsDone else {}
		if pAny.ftueStepsDone.manifest_recovered ~= true then
			pAny.ftueStepsDone.manifest_recovered = true
			if (profile.onboardingFunnelStep or 1) < 3 then
				profile.onboardingFunnelStep = 3
				TelemetryService.logFunnelStep(player, "FirstSeaOnboarding", 3, "RecoveredSealedManifest")
			end
			PlayerDataService.notify(player, "SEALED TAROT MANIFEST RECOVERED! Pin #2 Seagull Lighthouse on the Sea Map Board.", Color3.fromRGB(214, 174, 82))
		end
	end
	if quest.QuestId == "Sea1_01_Q5" and (profile.onboardingFunnelStep or 1) < 4 then
		profile.onboardingFunnelStep = 4
		TelemetryService.logFunnelStep(player, "FirstSeaOnboarding", 4, "DefeatedInspectorGray")
	end

	checkGuildTitles(player, profile)
	profile.activeQuest = nil
	DisconnectGraceService.recordQuestProgress(player.UserId, {})
	session.dirty = true

	-- Open 6-second remote [REPEAT QUEST] window for repeatable quests
	if quest.Category == "MobSweep" or quest.Category == "NavalSweep" or quest.Category == "BossWarrant" then
		lastCompleted[player] = {
			questId = quest.QuestId,
			expiresAt = os.clock() + REPEAT_WINDOW_SEC,
		}
		Remotes.getEvent("OnboardingSync"):FireClient(player, {
			kind = "QuestRepeatWindow",
			questId = quest.QuestId,
			title = quest.Title,
			durationSec = REPEAT_WINDOW_SEC,
		})
	end

	local msg = string.format("QUEST COMPLETE: %s! +%d V|", quest.Title, vGain)
	if tGain > 0 then
		msg ..= string.format(" · +%d Tarots", tGain)
	end
	if #reagentNotes > 0 then
		msg ..= " · " .. table.concat(reagentNotes, ", ")
	end
	PlayerDataService.notify(player, msg, Color3.fromRGB(102, 212, 142))
	PlayerDataService.grantCharacterXp(player, xpGain, nil, nil)

	-- Lv 25 #2 Seagull Lighthouse Breadcrumb
	if not lv25BreadcrumbSent[player] and (profile.level >= 25 or quest.QuestId == "Sea1_01_Q5") and profile.activePathwayId == nil then
		lv25BreadcrumbSent[player] = true
		Remotes.getEvent("OnboardingSync"):FireClient(player, {
			kind = "Lv25SanctumHint",
			islandIndex = 2,
			text = "[AWAKENING READY] Sail to #2 Seagull Lighthouse — Awaken Your Rank 9 Pathway for 5,000 V|!",
		})
	end
end

local function advanceQuestIfMatching(player: Player, enemyIslandIndex: number, isBoss: boolean)
	local session = PlayerDataService.getSession(player)
	if not session or not session.profile.activeQuest then return end
	local q = session.profile.activeQuest
	if q.islandIndex ~= enemyIslandIndex then return end
	if (q.kind == "Boss") ~= isBoss then return end
	q.progress += 1
	DisconnectGraceService.recordQuestProgress(player.UserId, q :: any)
	if q.progress >= q.required then
		QuestService.completeActiveQuest(player)
	else
		session.dirty = true
		PlayerDataService.syncClient(player)
	end
end

function QuestService.onEnemyKilled(killer: Player, enemyIslandIndex: number, isBoss: boolean, contributors: { [Player]: { dmg: number, masteryKey: string } }, totalDamage: number, enemyPos: Vector3)
	advanceQuestIfMatching(killer, enemyIslandIndex, isBoss)
	local safeTotal = math.max(1, totalDamage)
	for ally, info in pairs(contributors) do
		if ally ~= killer and ally.Parent == Players then
			local share = info.dmg / safeTotal
			if share >= PARTY_CREDIT_MIN_SHARE and AllyService.areAllies(killer, ally) then
				local ch = ally.Character
				local hrp = if ch then ch:FindFirstChild("HumanoidRootPart") else nil
				if hrp and hrp:IsA("BasePart") and (hrp.Position - enemyPos).Magnitude <= PARTY_CREDIT_RADIUS then advanceQuestIfMatching(ally, enemyIslandIndex, isBoss) end
			end
		end
	end
end

local function matchesNavalArchetype(questId: string?, targetName: string?, archetype: string): boolean
	local qid = questId or ""
	local tLower = string.lower(targetName or "")
	if archetype == "ghost" then return qid == "Sea1_00_Q3" or string.find(tLower, "ghost") ~= nil or string.find(tLower, "puppet") ~= nil or string.find(tLower, "phantom") ~= nil end
	return qid == "Sea1_00_Q2" or string.find(tLower, "privateer") ~= nil or string.find(tLower, "corsair") ~= nil or string.find(tLower, "skiff") ~= nil or string.find(tLower, "gunboat") ~= nil
end

local function advanceNavalQuestIfMatching(player: Player, archetype: string)
	local session = PlayerDataService.getSession(player)
	if not session or not session.profile.activeQuest then return end
	local q = session.profile.activeQuest
	if q.kind ~= "Naval" then return end
	if not matchesNavalArchetype(q.questId, q.targetName, archetype) then return end
	q.progress += 1
	DisconnectGraceService.recordQuestProgress(player.UserId, q :: any)
	if q.progress >= q.required then
		QuestService.completeActiveQuest(player)
	else
		session.dirty = true
		PlayerDataService.syncClient(player)
	end
end

function QuestService.onNavalFleetSunk(killer: Player, archetype: string, contributors: { [Player]: number }, totalDamage: number, sinkPos: Vector3)
	advanceNavalQuestIfMatching(killer, archetype)
	local safeTotal = math.max(1, totalDamage)
	for ally, dmg in pairs(contributors) do
		if ally ~= killer and ally.Parent == Players then
			local share = dmg / safeTotal
			if share >= PARTY_CREDIT_MIN_SHARE and AllyService.areAllies(killer, ally) then
				local ch = ally.Character
				local hrp = if ch then ch:FindFirstChild("HumanoidRootPart") else nil
				if hrp and hrp:IsA("BasePart") and (hrp.Position - sinkPos).Magnitude <= 240 then advanceNavalQuestIfMatching(ally, archetype) end
			end
		end
	end
end

function QuestService.onPhenomenonDespawn(phenomenonIndex: number)
	local islandId = QuestGiverAtlas.FIRST_SEA_INDEX_TO_ID[phenomenonIndex]
	if not islandId then return end
	for _, player in ipairs(Players:GetPlayers()) do
		local session = PlayerDataService.getSession(player)
		local q = if session then session.profile.activeQuest else nil
		if session and q and q.islandId == islandId then
			local ratio = q.progress / math.max(1, q.required)
			if ratio >= 0.5 then
				local quest: any = nil
				if q.questId then
					_, quest = QuestGiverAtlas.getQuestById(q.questId)
				end
				local fullT = if quest then (quest.RewardTarots or 0) else 0
				local halfT = math.floor(fullT * 0.5)
				if halfT > 0 then
					session.profile.tarots += halfT
					TelemetryService.logEconomy(player, "Source", "Tarots", halfT, session.profile.tarots, "TimedReward", "event_consolation_" .. islandId)
					PlayerDataService.notify(player, string.format("Timed Event closed — 50%% consolation awarded: +%d Tarots!", halfT), Color3.fromRGB(217, 186, 98))
				end
			end
			session.profile.activeQuest = nil
			session.dirty = true
			PlayerDataService.syncClient(player)
		end
	end
end

local function extractProfileTable(playerOrProfile: any): any?
	if typeof(playerOrProfile) ~= "table" and typeof(playerOrProfile) ~= "Instance" then return nil end
	local okSess, sess = pcall(function() return PlayerDataService.getSession(playerOrProfile) end)
	if okSess and sess and typeof(sess.profile) == "table" then return sess.profile end
	if typeof(playerOrProfile) == "table" then
		if typeof((playerOrProfile :: any).profile) == "table" then return (playerOrProfile :: any).profile end
		return playerOrProfile
	end
	return nil
end

function QuestService.getIslandSecretBits(playerOrProfile: any, islandId: string): number
	if type(islandId) ~= "string" or islandId == "" then return 0 end
	local profile = extractProfileTable(playerOrProfile)
	if not profile or typeof(profile.IslandSecretsMask) ~= "table" then return 0 end
	local raw = tonumber(profile.IslandSecretsMask[islandId]) or 0
	return bit32.band(math.floor(raw), 7)
end

function QuestService.hasIslandSecretBit(playerOrProfile: any, islandId: string, bitIndex: number): boolean
	if type(bitIndex) ~= "number" or bitIndex < 0 or bitIndex > 2 or bitIndex ~= math.floor(bitIndex) then return false end
	local mask = QuestService.getIslandSecretBits(playerOrProfile, islandId)
	return bit32.band(mask, bit32.lshift(1, bitIndex)) ~= 0
end

function QuestService.claimIslandSecretBit(player: Player, islandId: string, bitIndex: number, expectedPuzzleId: string?): (boolean, string, number)
	if type(islandId) ~= "string" or islandId == "" then return false, "INVALID_ISLAND", 0 end
	if type(bitIndex) ~= "number" or bitIndex < 0 or bitIndex > 2 or bitIndex ~= math.floor(bitIndex) then return false, "INVALID_BIT_INDEX", 0 end
	local desc = QuestGiverAtlas.getIslandSecretDescriptor(islandId, bitIndex)
	if not desc then return false, "UNKNOWN_SECRET", 0 end
	if expectedPuzzleId ~= nil and expectedPuzzleId ~= desc.puzzleId then return false, "PUZZLE_ID_MISMATCH", 0 end

	local session = PlayerDataService.getSession(player)
	if not session or session.loadFailed then return false, "SESSION_UNAVAILABLE", 0 end

	local lockOk, statusOrErr, newMask = RemoteSanitizer.withPlayerTxLock(player.UserId, "ClaimIslandSecret", function(): (string, number)
		local pAny: any = session.profile
		pAny.IslandSecretsMask = if typeof(pAny.IslandSecretsMask) == "table" then pAny.IslandSecretsMask else {}
		local cur = bit32.band(math.floor(tonumber(pAny.IslandSecretsMask[islandId]) or 0), 7)
		local bitVal = bit32.lshift(1, bitIndex)
		if bit32.band(cur, bitVal) ~= 0 then return "ALREADY_CLAIMED", cur end

		local updated = bit32.band(bit32.bor(cur, bitVal), 7)
		pAny.IslandSecretsMask[islandId] = updated
		local vGain = tonumber(desc.rewardVerits) or 0
		local tGain = tonumber(desc.rewardTarots) or 0
		if vGain > 0 then
			session.profile.verits += vGain
			TelemetryService.logEconomy(player, "Source", "Verits", vGain, session.profile.verits, "Gameplay", "island_secret_" .. desc.puzzleId)
		end
		if tGain > 0 then
			session.profile.tarots += tGain
			TelemetryService.logEconomy(player, "Source", "Tarots", tGain, session.profile.tarots, "Gameplay", "island_secret_" .. desc.puzzleId)
		end
		session.dirty = true
		PlayerDataService.notify(player, string.format("ISLAND SEAL UNLOCKED: %s! +%d V|%s", desc.title, vGain, if tGain > 0 then string.format(" · +%d Tarots", tGain) else ""), Color3.fromRGB(214, 186, 88))
		PlayerDataService.syncClient(player)
		return "CLAIMED", updated
	end)

	if not lockOk then return false, tostring(statusOrErr), QuestService.getIslandSecretBits(player, islandId) end
	return true, tostring(statusOrErr), tonumber(newMask) or 0
end

function QuestService.getNpcSecretRumour(islandId: string, bitIndex: number?): string?
	local snap = getActivePhenomenonSnapshot()
	local isNight = if snap then snap.isNight == true else false
	local isFullMoon = if snap then snap.isFullMoon == true else false
	local phenomId = if snap and type(snap.activePhenomenonId) == "string" then snap.activePhenomenonId else nil
	local idx = if type(bitIndex) == "number" and bitIndex >= 0 and bitIndex <= 2 then math.floor(bitIndex) else 0
	return QuestGiverAtlas.getIslandSecretHintForPhase(islandId, idx, isNight, isFullMoon, phenomId)
end

function QuestService.getFtueStepState(player: Player): { [string]: boolean }
	local session = PlayerDataService.getSession(player)
	if not session or not session.profile then return { parry_or_uptilt = false, manifest_recovered = false, lighthouse_pinned = false, manifest_delivered = false } end
	local pAny: any = session.profile
	local ftue = if typeof(pAny.ftueStepsDone) == "table" then pAny.ftueStepsDone else {}
	return {
		parry_or_uptilt = ftue.parry_or_uptilt == true,
		manifest_recovered = ftue.manifest_recovered == true,
		lighthouse_pinned = ftue.lighthouse_pinned == true,
		manifest_delivered = ftue.manifest_delivered == true,
	}
end

function QuestService.recordFtueAction(player: Player, stepKind: string): (boolean, string)
	local session = PlayerDataService.getSession(player)
	if not session or session.loadFailed then return false, "SESSION_UNAVAILABLE" end
	local lockOk, okRes, statusMsg = RemoteSanitizer.withPlayerTxLock(player.UserId, "FtueMicroStep", function(): (boolean, string)
		local pAny: any = session.profile
		pAny.ftueStepsDone = if typeof(pAny.ftueStepsDone) == "table" then pAny.ftueStepsDone else {}
		local ftue = pAny.ftueStepsDone

		if stepKind == "parry_or_uptilt" then
			if ftue.parry_or_uptilt == true then return true, "ALREADY_DONE" end
			ftue.parry_or_uptilt = true
			session.profile.verits += 150
			TelemetryService.logEconomy(player, "Source", "Verits", 150, session.profile.verits, "Gameplay", "ftue_parry_or_uptilt_drill")
			if (session.profile.onboardingFunnelStep or 1) < 2 then
				session.profile.onboardingFunnelStep = 2
				TelemetryService.logFunnelStep(player, "FirstSeaOnboarding", 2, "CompletedParryOrUptiltDrill")
			end
			session.dirty = true
			PlayerDataService.notify(player, "DRILL COMPLETE! +150 V| — Lash your Harbor Grapple (100 V|) at the dock!", Color3.fromRGB(118, 206, 142))
			PlayerDataService.syncClient(player)
			return true, "DRILL_COMPLETE"
		elseif stepKind == "manifest_recovered" then
			if ftue.manifest_recovered == true then return true, "ALREADY_DONE" end
			ftue.manifest_recovered = true
			if (session.profile.onboardingFunnelStep or 1) < 3 then
				session.profile.onboardingFunnelStep = 3
				TelemetryService.logFunnelStep(player, "FirstSeaOnboarding", 3, "RecoveredSealedManifest")
			end
			session.dirty = true
			PlayerDataService.notify(player, "SEALED TAROT MANIFEST RECOVERED! Pin #2 Seagull Lighthouse on the Sea Map Board.", Color3.fromRGB(214, 174, 82))
			PlayerDataService.syncClient(player)
			return true, "MANIFEST_RECOVERED"
		elseif stepKind == "lighthouse_pinned" then
			if ftue.lighthouse_pinned == true then return true, "ALREADY_DONE" end
			ftue.lighthouse_pinned = true
			session.dirty = true
			Remotes.getEvent("OnboardingSync"):FireClient(player, {
				kind = "LighthousePinHint",
				islandIndex = 2,
				text = "Bearing set to #2 Seagull Lighthouse — deliver the Sealed Tarot Manifest to the Order Mentor (5,000 V| initiation).",
			})
			PlayerDataService.syncClient(player)
			return true, "LIGHTHOUSE_PINNED"
		elseif stepKind == "manifest_delivered" then
			if ftue.manifest_recovered ~= true then return false, "MANIFEST_NOT_RECOVERED" end
			if ftue.manifest_delivered == true then return true, "ALREADY_DONE" end
			ftue.manifest_delivered = true
			if (session.profile.onboardingFunnelStep or 1) < 5 then
				session.profile.onboardingFunnelStep = 5
				TelemetryService.logFunnelStep(player, "FirstSeaOnboarding", 5, "DeliveredManifestToLighthouse")
			end
			session.dirty = true
			PlayerDataService.notify(player, "MANIFEST DELIVERED! #2 Seagull Lighthouse Sanctum unlocked (5,000 V| initiation).", Color3.fromRGB(214, 186, 88))
			PlayerDataService.syncClient(player)
			return true, "MANIFEST_DELIVERED"
		end
		return false, "UNKNOWN_FTUE_STEP"
	end)
	if not lockOk then return false, tostring(okRes) end
	return okRes == true, tostring(statusMsg or "")
end

function QuestService.handleAction(player: Player, payload: any, isNearIslandQuestNpcFn: (Player, Islands.IslandDef) -> boolean, isNearPhenomenonFn: ((Player, string) -> boolean)?)
	if not RemoteSanitizer.checkRateLimit("QuestAction", player.UserId, 5, 1.5) then return end
	if not RemoteSanitizer.assertSafeTable(payload, 2, 12) then return end
	local action = RemoteSanitizer.cleanString(payload.action, 24)
	if not action then return end
	local session = PlayerDataService.getSession(player)
	if not session or session.loadFailed then return end

	if action == "Abandon" then
		session.profile.activeQuest = nil
		lastCompleted[player] = nil
		session.dirty = true
		DisconnectGraceService.recordQuestProgress(player.UserId, {})
		PlayerDataService.syncClient(player)
	elseif action == "Repeat" then
		local rec = lastCompleted[player]
		if not rec or os.clock() > rec.expiresAt then
			PlayerDataService.notify(player, "Repeat window expired — return to the Quest Giver!", Color3.fromRGB(217, 152, 86))
			return
		end
		lastCompleted[player] = nil
		QuestService.acceptQuestById(player, rec.questId, false)
	elseif action == "FtueStep" then
		local stepKind = RemoteSanitizer.cleanString(payload.stepKind, 32)
		if stepKind then QuestService.recordFtueAction(player, stepKind) end
	elseif action == "ClaimIslandSecret" then
		local islId = RemoteSanitizer.cleanString(payload.islandId, 32)
		local bitIdx = RemoteSanitizer.intRange(payload.bitIndex, 0, 2)
		local puzId = if payload.puzzleId ~= nil then RemoteSanitizer.cleanString(payload.puzzleId, 48) else nil
		if islId and bitIdx ~= nil then QuestService.claimIslandSecretBit(player, islId, bitIdx, puzId) end
	elseif action == "GetSecretHint" then
		local islId = RemoteSanitizer.cleanString(payload.islandId, 32)
		local bitIdx = RemoteSanitizer.intRange(payload.bitIndex, 0, 2)
		if islId then
			local hint = QuestService.getNpcSecretRumour(islId, bitIdx)
			if hint then PlayerDataService.notify(player, "RUMOUR: " .. hint, Color3.fromRGB(204, 186, 128)) end
		end
	elseif action == "Accept" then
		local qid = RemoteSanitizer.cleanString(payload.questId, 48)
		if qid then
			local entry, quest = QuestGiverAtlas.getQuestById(qid)
			if not entry or not quest then return end
			local nearOk, nearErr = QuestService.isPlayerNearQuestGiver(player, entry, isNearIslandQuestNpcFn, isNearPhenomenonFn)
			if not nearOk then
				PlayerDataService.notify(player, nearErr or ("Move closer to " .. entry.NPCDisplayName .. " to accept quests!"), Color3.fromRGB(217, 134, 86))
				return
			end
			if session.profile.level < quest.RequiredLevel then
				PlayerDataService.notify(player, string.format("Requires Level %d for %s!", quest.RequiredLevel, quest.Title), Color3.fromRGB(217, 134, 86))
				return
			end
			setQuestFromAtlas(player, session, entry, quest)
			return
		end

		local islIdx = RemoteSanitizer.intRange(payload.islandIndex, 0, 26)
		if islIdx ~= nil then
			local entry = QuestGiverAtlas.getByFirstSeaIndex(islIdx)
			if not entry then return end
			local nearOk, nearErr = QuestService.isPlayerNearQuestGiver(player, entry, isNearIslandQuestNpcFn, isNearPhenomenonFn)
			if not nearOk then
				PlayerDataService.notify(player, nearErr or "Move closer to the Island Quest Giver NPC to accept quests!", Color3.fromRGB(217, 134, 86))
				return
			end
			local kindStr = RemoteSanitizer.cleanString(payload.kind, 16)
			local chosen = if kindStr == "Boss" then entry.Quests[#entry.Quests] else (QuestGiverAtlas.getRecommendedQuest(entry.IslandId, session.profile.level) or entry.Quests[1])
			if (session.profile.level or 1) < (chosen.RequiredLevel or 1) then
				PlayerDataService.notify(player, string.format("Requires Level %d for %s!", chosen.RequiredLevel, chosen.Title), Color3.fromRGB(217, 134, 86))
				return
			end
			setQuestFromAtlas(player, session, entry, chosen)
		end
	end
end

return QuestService
