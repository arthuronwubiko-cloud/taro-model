--!strict
-- Complete 63-Island Three-Sea Quest-Giver Atlas (27 Sea 1 + 19 Sea 2 + 17 Sea 3)
-- 100% Humanoid targets, strict Per-Sea Characteristic Grade caps (Sea 1 >= 7, Sea 2 >= 4, Sea 3 >= 1).
-- Leaf module: zero internal requires.

local QuestGiverAtlas = {}

local function xpForNextLevel(level: number): number return math.floor(75 + (math.max(1, level) ^ 1.42) * 28) end

local function charId(family: string, grade: number): string return string.format("Char_%s_G%d", family, grade) end

local function phialIdForSea(seaId: number): string
	if seaId == 2 then return "HighHarborPhial_S2" end
	if seaId == 3 then return "StarlightPhial_S3" end
	return "SpiritEtherPhial_S1"
end

local function saltIdForSea(seaId: number): string
	if seaId == 2 then return "QuicksilverTarotSalt_S2" end
	if seaId == 3 then return "AstralAmbrosia_S3" end
	return "TarotSalt_S1"
end

local function mkMob(islandId: string, seaId: number, tier: number, lv: number, title: string, targetName: string, kills: number, verits: number, xp: number, family: string, grade: number?, tarots: number?)
	local reagents = {
		{
			ReagentId = phialIdForSea(seaId),
			MinCount = 1,
			MaxCount = if tier >= 3 then 2 else 1,
			DropChance = if tier >= 3 then 0.55 else 0.40,
		},
	}
	if tier >= 2 then table.insert(reagents, { ReagentId = saltIdForSea(seaId), MinCount = 1, MaxCount = 1, DropChance = 0.25 + tier * 0.05 }) end
	if tier >= 4 and grade then table.insert(reagents, { ReagentId = charId(family, grade), MinCount = 1, MaxCount = 1, DropChance = 0.25 }) end
	return {
		QuestId = string.format("%s_Q%d", islandId, tier),
		TierIndex = tier,
		Title = title,
		Category = "MobSweep",
		RequiredLevel = lv,
		TargetNPCIds = { targetName },
		RequiredKills = kills,
		RewardVerits = verits,
		RewardTarots = tarots or 0,
		RewardEXP = xp,
		ReagentRewards = reagents,
		CompassTargetTag = string.format("MobCamp_%s_T%d", islandId, tier),
	}
end

local function mkBoss(islandId: string, suffix: string, seaId: number, tier: number, lv: number, bossName: string, verits: number, tarots: number, xp: number, family: string, grade: number?, saltBonus: number?)
	local reagents = {
		{ ReagentId = phialIdForSea(seaId), MinCount = 2, MaxCount = 2, DropChance = 1.0 },
		{ ReagentId = saltIdForSea(seaId), MinCount = saltBonus or 1, MaxCount = saltBonus or 2, DropChance = 1.0 },
	}
	if grade then table.insert(reagents, { ReagentId = charId(family, grade), MinCount = 1, MaxCount = 1, DropChance = 0.65 }) end
	return {
		QuestId = string.format("%s_Q%s", islandId, suffix),
		TierIndex = tier,
		Title = "Warrant: " .. bossName,
		Category = "BossWarrant",
		RequiredLevel = lv,
		TargetNPCIds = { bossName },
		RequiredKills = 1,
		RewardVerits = verits,
		RewardTarots = tarots,
		RewardEXP = xp,
		ReagentRewards = reagents,
		CompassTargetTag = "BossArena_" .. islandId,
	}
end

local function mkProgIsland(spec: {
	id: string,
	sea: number,
	name: string,
	npcId: string,
	npcName: string,
	role: string,
	pier: string,
	hex: string,
	family: string,
	grade: number,
	spline: boolean?,
	mirrored: boolean?,
	lvs: { number },
	mobs: { string },
	kills: { number },
	verits: { number },
	mobTarots: { number }?,
	bossLv: number,
	bossName: string,
	bossV: number,
	bossT: number,
	extraBosses: { any }?,
	hub: boolean?,
	phenom: boolean?,
})
	local quests = {}
	for i = 1, #spec.mobs do
		local xp = math.max(280, math.floor(spec.verits[i] * 1.9), math.floor(xpForNextLevel(spec.lvs[i]) * 3.8))
		local mTarots = if spec.mobTarots then (spec.mobTarots[i] or 0) else 0
		table.insert(quests, mkMob(spec.id, spec.sea, i, spec.lvs[i], spec.mobs[i], spec.mobs[i], spec.kills[i], spec.verits[i], xp, spec.family, spec.grade, mTarots))
	end
	if spec.extraBosses and #spec.extraBosses > 0 then
		for bi, b in ipairs(spec.extraBosses) do
			table.insert(quests, mkBoss(spec.id, b.suffix, spec.sea, 4 + bi, b.lv, b.name, b.v, b.t, math.max(4800, math.floor(b.v * 1.85), math.floor(xpForNextLevel(b.lv) * 7.5)), b.family or spec.family, b.grade or spec.grade, 2))
		end
	else
		local bossXp = math.max(4800, math.floor(spec.bossV * 1.85), math.floor(xpForNextLevel(spec.bossLv) * 7.5))
		table.insert(quests, mkBoss(spec.id, "5", spec.sea, 5, spec.bossLv, spec.bossName, spec.bossV, spec.bossT, bossXp, spec.family, spec.grade, if spec.sea == 1 then 1 else 2))
	end
	return {
		IslandId = spec.id,
		SeaId = spec.sea,
		IslandDisplayName = spec.name,
		IsPhenomenon = spec.phenom == true,
		IsPeacefulHub = spec.hub == true,
		NPCId = spec.npcId,
		NPCDisplayName = spec.npcName,
		NPCRoleTitle = spec.role,
		SafePierName = spec.pier,
		SplineAttachedIsland = spec.spline,
		MirroredLockGates = spec.mirrored,
		FactionTintHex = spec.hex,
		ArchetypeDropFamily = spec.family,
		CharacteristicGrade = spec.grade,
		Quests = quests,
	}
end

local function mkPhenom(
	id: string,
	sea: number,
	name: string,
	npcId: string,
	npcName: string,
	role: string,
	pier: string,
	hex: string,
	family: string,
	grade: number,
	q1Title: string,
	q1Kills: number,
	q1V: number,
	q1T: number,
	q2Boss: string,
	q2V: number,
	q2T: number,
	isSafe: boolean
)
	local pId = phialIdForSea(sea)
	local sId = saltIdForSea(sea)
	local q1 = {
		QuestId = id .. "_Q1",
		TierIndex = 1,
		Title = q1Title,
		Category = if isSafe then "SafeCourier" else "PhenomenonUrgent",
		RequiredLevel = if sea == 3 then 3250 elseif sea == 2 then 1850 else 1,
		TargetNPCIds = { q1Title },
		RequiredKills = if isSafe then 1 else q1Kills,
		RewardVerits = q1V,
		RewardTarots = q1T,
		RewardEXP = math.max(1200, q1T * 18),
		ReagentRewards = {
			{ ReagentId = pId, MinCount = 2, MaxCount = 3, DropChance = 1.0 },
		},
		CompassTargetTag = "Phenomenon_" .. id,
	}
	local q2 = {
		QuestId = id .. "_Q2",
		TierIndex = 2,
		Title = if isSafe then q2Boss else ("Warrant: " .. q2Boss),
		Category = if isSafe then "SafeCourier" else "BossWarrant",
		RequiredLevel = if sea == 3 then 3250 elseif sea == 2 then 1850 else 1,
		TargetNPCIds = { q2Boss },
		RequiredKills = 1,
		RewardVerits = q2V,
		RewardTarots = q2T,
		RewardEXP = math.max(2400, q2T * 24),
		ReagentRewards = {
			{ ReagentId = sId, MinCount = 2, MaxCount = 2, DropChance = 1.0 },
			{
				ReagentId = charId(family, grade),
				MinCount = 1,
				MaxCount = if id == "Sea1_P6" then 2 else 1,
				DropChance = 1.0,
			},
		},
		CompassTargetTag = "PhenomenonBoss_" .. id,
	}
	return {
		IslandId = id,
		SeaId = sea,
		IslandDisplayName = name,
		IsPhenomenon = true,
		IsPeacefulHub = isSafe,
		NPCId = npcId,
		NPCDisplayName = npcName,
		NPCRoleTitle = role,
		SafePierName = pier,
		FactionTintHex = hex,
		ArchetypeDropFamily = family,
		CharacteristicGrade = grade,
		Quests = { q1, q2 },
	}
end

local QuestGiverAtlas_Sea23 = require(script.Parent:WaitForChild("QuestGiverAtlas_Sea23"))

local ALL: { any } = {
	-- =====================================================================
	-- FIRST SEA — UNIFIED HORIZON (27 Islands: Sea1_00..Sea1_20 + Sea1_P1..P6)
	-- =====================================================================
	{
		IslandId = "Sea1_00",
		SeaId = 1,
		IslandDisplayName = "Sanctuary of the Tarot",
		IsPhenomenon = false,
		IsPeacefulHub = true,
		NPCId = "npc_forsythe",
		NPCDisplayName = "Grand Chronicler Claraythe",
		NPCRoleTitle = "FIRST-SEA HUB CHRONICLER",
		SafePierName = "Central Astrolabe Plaza",
		FactionTintHex = "#D8B86C",
		ArchetypeDropFamily = "Psionic",
		CharacteristicGrade = 8,
		Quests = {
			{
				QuestId = "Sea1_00_Q1",
				TierIndex = 1,
				Title = "Next Horizon Breadcrumb",
				Category = "Breadcrumb",
				RequiredLevel = 1,
				TargetNPCIds = { "Waypoint" },
				RequiredKills = 1,
				RewardVerits = 1500,
				RewardTarots = 0,
				RewardEXP = 600,
				ReagentRewards = {},
				CompassTargetTag = "NextIsland",
			},
			{
				QuestId = "Sea1_00_Q2",
				TierIndex = 2,
				Title = "Open-Sea Corsair Sweep",
				Category = "NavalSweep",
				RequiredLevel = 55,
				TargetNPCIds = { "Privateer Ship" },
				RequiredKills = 2,
				RewardVerits = 18000,
				RewardTarots = 35,
				RewardEXP = 6500,
				ReagentRewards = { { ReagentId = "SpiritEtherPhial_S1", MinCount = 3, MaxCount = 3, DropChance = 1.0 } },
				CompassTargetTag = "OpenSea_Corsair",
			},
			{
				QuestId = "Sea1_00_Q3",
				TierIndex = 3,
				Title = "Ghost-Galleon Bounty",
				Category = "NavalSweep",
				RequiredLevel = 250,
				TargetNPCIds = { "Fog-Marionette Captain" },
				RequiredKills = 1,
				RewardVerits = 42000,
				RewardTarots = 70,
				RewardEXP = 15000,
				ReagentRewards = { { ReagentId = charId("Umbral", 7), MinCount = 1, MaxCount = 1, DropChance = 0.75 } },
				CompassTargetTag = "OpenSea_Ghost",
			},
			{
				QuestId = "Sea1_00_Q4",
				TierIndex = 4,
				Title = "Phenomenon Urgent Dispatch",
				Category = "PhenomenonUrgent",
				RequiredLevel = 1,
				TargetNPCIds = { "Active Phenomenon" },
				RequiredKills = 1,
				RewardVerits = 5000,
				RewardTarots = 25,
				RewardEXP = 2500,
				ReagentRewards = {},
				CompassTargetTag = "ActivePhenomenon",
			},
		},
	},
	-- Exact Section 3B Island #1 Onboarding Ladder (Lv 1 -> 25)
	{
		IslandId = "Sea1_01",
		SeaId = 1,
		IslandDisplayName = "North Docks",
		IsPhenomenon = false,
		IsPeacefulHub = true,
		NPCId = "npc_captain_cole",
		NPCDisplayName = "Captain Cole",
		NPCRoleTitle = "NORTH DOCKS WATCH DISPATCHER",
		SafePierName = "North Docks Pier Safe Plaza",
		FactionTintHex = "#C8A458",
		ArchetypeDropFamily = "Trickster",
		CharacteristicGrade = 8,
		Quests = {
			{
				QuestId = "Sea1_01_Q1",
				TierIndex = 1,
				Title = "Wharf Alley Sweep",
				Category = "MobSweep",
				RequiredLevel = 1,
				TargetNPCIds = { "North Docks Dock-Thugs" },
				RequiredKills = 5,
				RewardVerits = 150,
				RewardTarots = 0,
				RewardEXP = 1100,
				ReagentRewards = {
					{ ReagentId = "SpiritEtherPhial_S1", MinCount = 1, MaxCount = 1, DropChance = 0.45 },
				},
				CompassTargetTag = "MobCamp_Sea1_01_T1",
				MicroChain = {
					{
						stepId = "parry_or_uptilt",
						index = 1,
						title = "Dockside Sparring Post Drill",
						objective = "Land 1 R-Parry or Hit-3 Uptilt on the dockside sparring post.",
						rewardVerits = 150,
						unlockHint = "harbor_grapple (100 V|)",
					},
					{
						stepId = "manifest_recovery",
						index = 2,
						title = "Sealed Tarot Manifest",
						objective = "Recover the Sealed Tarot Manifest from Dockside Cutthroats.",
						targetItem = "Sealed Tarot Manifest",
						rewardVerits = 0,
					},
					{
						stepId = "pin_lighthouse_deliver",
						index = 3,
						title = "Sail to #2 Seagull Lighthouse",
						objective = "Pin #2 Seagull Lighthouse on the Sea Map Board and deliver the manifest to the #2 Order Mentor.",
						targetIslandId = "Sea1_02",
						initiationCostVerits = 5000,
					},
				},
			},
			{
				QuestId = "Sea1_01_Q2",
				TierIndex = 2,
				Title = "Cutlass Smugglers",
				Category = "MobSweep",
				RequiredLevel = 7,
				TargetNPCIds = { "Harbor Cutlass-Runners" },
				RequiredKills = 6,
				RewardVerits = 350,
				RewardTarots = 0,
				RewardEXP = 2700,
				ReagentRewards = {
					{ ReagentId = "SpiritEtherPhial_S1", MinCount = 1, MaxCount = 1, DropChance = 0.50 },
					{ ReagentId = "TarotSalt_S1", MinCount = 1, MaxCount = 1, DropChance = 0.30 },
				},
				CompassTargetTag = "MobCamp_Sea1_01_T2",
			},
			{
				QuestId = "Sea1_01_Q3",
				TierIndex = 3,
				Title = "Gaslamp Marksmen",
				Category = "MobSweep",
				RequiredLevel = 13,
				TargetNPCIds = { "Gaslamp Flintlock-Lookouts" },
				RequiredKills = 7,
				RewardVerits = 650,
				RewardTarots = 0,
				RewardEXP = 4200,
				ReagentRewards = {
					{ ReagentId = "SpiritEtherPhial_S1", MinCount = 1, MaxCount = 2, DropChance = 0.55 },
					{ ReagentId = "TarotSalt_S1", MinCount = 1, MaxCount = 1, DropChance = 0.35 },
				},
				CompassTargetTag = "MobCamp_Sea1_01_T3",
			},
			{
				QuestId = "Sea1_01_Q4",
				TierIndex = 4,
				Title = "Black-Coat Tarot Squires",
				Category = "MobSweep",
				RequiredLevel = 18,
				TargetNPCIds = { "North Docks Tarot-Squires" },
				RequiredKills = 8,
				RewardVerits = 1050,
				RewardTarots = 0,
				RewardEXP = 5000,
				ReagentRewards = {
					{ ReagentId = "SpiritEtherPhial_S1", MinCount = 1, MaxCount = 2, DropChance = 0.60 },
					{ ReagentId = charId("Trickster", 8), MinCount = 1, MaxCount = 1, DropChance = 0.25 },
				},
				CompassTargetTag = "MobCamp_Sea1_01_T4",
			},
			{
				QuestId = "Sea1_01_Q5",
				TierIndex = 5,
				Title = "Warrant: Inspector Gray",
				Category = "BossWarrant",
				RequiredLevel = 22,
				TargetNPCIds = { "Inspector Gray" },
				RequiredKills = 1,
				RewardVerits = 2500,
				RewardTarots = 15,
				RewardEXP = 9000,
				ReagentRewards = {
					{ ReagentId = "SpiritEtherPhial_S1", MinCount = 2, MaxCount = 2, DropChance = 1.0 },
					{ ReagentId = "TarotSalt_S1", MinCount = 1, MaxCount = 1, DropChance = 1.0 },
					{ ReagentId = charId("Trickster", 8), MinCount = 1, MaxCount = 1, DropChance = 0.65 },
				},
				CompassTargetTag = "BossArena_Sea1_01",
			},
		},
	},
	mkProgIsland({
		id = "Sea1_02",
		sea = 1,
		name = "Seagull Lighthouse",
		npcId = "npc_wendel",
		npcName = "Keeper Wendel",
		role = "CAUSEWAY LIGHT-KEEPER",
		pier = "Causeway Safe Gate",
		hex = "#D4AE52",
		family = "Bulwark",
		grade = 8,
		lvs = { 25, 32, 39, 46 },
		mobs = { "Reef-Clubbers", "Oilskin Sabre-Guards", "Beacon Musket-Hands", "Gale-Bell Wardens" },
		kills = { 5, 6, 7, 8 },
		verits = { 600, 1050, 1600, 2200 },
		bossLv = 51,
		bossName = "Warden Marrow",
		bossV = 4200,
		bossT = 20,
	}),
	mkProgIsland({
		id = "Sea1_03",
		sea = 1,
		name = "Iron Foundry",
		npcId = "npc_harlan",
		npcName = "Union Steward Harlan",
		role = "FOUNDRY WHARF STEWARD",
		pier = "Foundry Wharf Office",
		hex = "#C6943E",
		family = "Bulwark",
		grade = 8,
		lvs = { 55, 65, 75, 85 },
		mobs = { "Wrench-Rioters", "Rivet-Gunners", "Boiler-Shield Foremen", "Blast-Cap Alchemists" },
		kills = { 6, 6, 7, 8 },
		verits = { 1200, 1900, 2700, 3600 },
		bossLv = 90,
		bossName = "Foreman Vulcan",
		bossV = 6500,
		bossT = 25,
	}),
	mkProgIsland({
		id = "Sea1_04",
		sea = 1,
		name = "Whisper Marsh",
		npcId = "npc_sylas",
		npcName = "Bog-Warden Sylas",
		role = "STILT-PIER WARDEN",
		pier = "Stilt-Pier Post",
		hex = "#6AB88A",
		family = "SanguineVerdant",
		grade = 8,
		lvs = { 95, 107, 120, 132 },
		mobs = { "Mire-Machete Brigands", "Blowpipe Skirmishers", "Root-Aura Zealots", "Briar-Fruit Druids" },
		kills = { 6, 7, 7, 8 },
		verits = { 2000, 3000, 4100, 5400 },
		bossLv = 140,
		bossName = "Elder Vane",
		bossV = 9500,
		bossT = 30,
	}),
	mkProgIsland({
		id = "Sea1_05",
		sea = 1,
		name = "Compass Atoll",
		npcId = "npc_dorian",
		npcName = "Curator Dorian",
		role = "ARCHIVAL CURATOR",
		pier = "Marble Promenade",
		hex = "#C29A30",
		family = "Psionic",
		grade = 8,
		lvs = { 145, 158, 172, 185 },
		mobs = { "Tomb-Looters", "Crossbow Archivists", "Ink-Blade Scholars", "Wax-Seal Prelates" },
		kills = { 6, 7, 7, 8 },
		verits = { 3200, 4600, 6100, 7800 },
		bossLv = 194,
		bossName = "Dean Cole",
		bossV = 13500,
		bossT = 35,
	}),
	mkProgIsland({
		id = "Sea1_06",
		sea = 1,
		name = "Wrecked Galley",
		npcId = "npc_patty_iron",
		npcName = "Sous-Captain Cook Miller-Iron",
		role = "GALLEY FOREDECK STEWARD",
		pier = "Galley Foredeck",
		hex = "#D4B236",
		family = "Cataclysm",
		grade = 8,
		hub = true,
		lvs = { 200, 216, 232, 248 },
		mobs = { "Cleaver-Corsairs", "Flambe Gunners", "Iron-Skillet Brawlers", "Ember-Heel Sous-Chefs" },
		kills = { 6, 7, 8, 8 },
		verits = { 4500, 6300, 8300, 10500 },
		bossLv = 258,
		bossName = "Chef Brann",
		bossV = 18000,
		bossT = 40,
	}),
	mkProgIsland({
		id = "Sea1_07",
		sea = 1,
		name = "White Sand Dunes",
		npcId = "npc_tariq",
		npcName = "Caravan Master Tariq",
		role = "OASIS JETTY MASTER",
		pier = "Oasis Jetty",
		hex = "#D69458",
		family = "Trickster",
		grade = 8,
		lvs = { 265, 283, 302, 320 },
		mobs = { "Dune-Scimitars", "Jezail Snipers", "Mirage-Step Dervishes", "Sand-Spire Acolytes" },
		kills = { 6, 7, 8, 8 },
		verits = { 6200, 8600, 11200, 14000 },
		bossLv = 332,
		bossName = "Emir Khamsin",
		bossV = 24000,
		bossT = 45,
	}),
	mkProgIsland({
		id = "Sea1_08",
		sea = 1,
		name = "Stonewall Fort",
		npcId = "npc_vance",
		npcName = "Quartermaster Vance",
		role = "SEA-WALL QUARTERMASTER",
		pier = "Sea-Wall Post",
		hex = "#D6A22A",
		family = "Bulwark",
		grade = 7,
		lvs = { 340, 361, 382, 403 },
		mobs = { "Bastion Pikemen", "Cannon-Musketeers", "Iron-Cestus Lieutenants", "Barrier Wardens" },
		kills = { 6, 7, 8, 8 },
		verits = { 8500, 11700, 15200, 19000 },
		bossLv = 417,
		bossName = "Commodore Magnus",
		bossV = 32000,
		bossT = 55,
	}),
	mkProgIsland({
		id = "Sea1_09",
		sea = 1,
		name = "Hanging Woods",
		npcId = "npc_lyra",
		npcName = "Root-Seer Lyra",
		role = "CANOPY DECK SEER",
		pier = "Anchor-Root Deck",
		hex = "#C43A3A",
		family = "SanguineVerdant",
		grade = 7,
		lvs = { 425, 447, 470, 492 },
		mobs = { "Canopy Glaive-Runners", "Thorn-Arbalests", "Sky-Root Monks", "Iron-Claw Vanguards" },
		kills = { 6, 7, 8, 8 },
		verits = { 11000, 15200, 19800, 25000 },
		bossLv = 507,
		bossName = "Chief Briar",
		bossV = 42000,
		bossT = 65,
	}),
	mkProgIsland({
		id = "Sea1_10",
		sea = 1,
		name = "Puppet Stage Isle",
		npcId = "npc_bell",
		npcName = "Stagehand Director Bell",
		role = "VELVET PIER DIRECTOR",
		pier = "Velvet Ticket Pier",
		hex = "#CCD0D6",
		family = "Trickster",
		grade = 7,
		lvs = { 515, 540, 565, 590 },
		mobs = { "Masquerade Fencers", "Wire-Dagger Throwers", "Chorister Illusionists", "Thread-Puppet Elites" },
		kills = { 6, 7, 8, 8 },
		verits = { 14500, 19800, 25600, 32000 },
		bossLv = 606,
		bossName = "Master Ren",
		bossV = 54000,
		bossT = 75,
	}),
	mkProgIsland({
		id = "Sea1_11",
		sea = 1,
		name = "Stone Turtle Isle",
		npcId = "npc_shen",
		npcName = "Pilgrim Prior Shen",
		role = "MOVING SHRINE PRIOR",
		pier = "Flipper Safe Shrine",
		hex = "#4AB2D4",
		family = "Psionic",
		grade = 7,
		spline = true,
		lvs = { 615, 642, 670, 697 },
		mobs = { "Shell-Staff Novices", "Rune-Slingers", "Carapace Aura-Monks", "Fortune-Wheel Elders" },
		kills = { 6, 7, 8, 8 },
		verits = { 18500, 25000, 32200, 40000 },
		bossLv = 715,
		bossName = "Abbot Xuan",
		bossV = 68000,
		bossT = 85,
	}),
	mkProgIsland({
		id = "Sea1_12",
		sea = 1,
		name = "Storm Cathedral",
		npcId = "npc_valeriana",
		npcName = "Deaconess Valeriana",
		role = "BREAKWATER DEACONESS",
		pier = "Breakwater Bell-Arch",
		hex = "#2A70A8",
		family = "Cataclysm",
		grade = 7,
		lvs = { 725, 755, 785, 815 },
		mobs = { "Trident Acolytes", "Harpoon Coil-Gunners", "Galvanic-Claw Templars", "Thunder-Choir Prelates" },
		kills = { 6, 7, 8, 8 },
		verits = { 23000, 31200, 40200, 50000 },
		bossLv = 835,
		bossName = "Bishop Vance",
		bossV = 85000,
		bossT = 100,
	}),
	mkProgIsland({
		id = "Sea1_13",
		sea = 1,
		name = "Ash Crater Isle",
		npcId = "npc_cassian",
		npcName = "Trench-Envoy Cassian",
		role = "BASALT LANDING ENVOY",
		pier = "Basalt Landing",
		hex = "#C02630",
		family = "Bulwark",
		grade = 7,
		lvs = { 845, 876, 908, 940 },
		mobs = { "Slag-Pike Legionaries", "Mortar-Fusiliers", "Red-Banner Centurions", "Magma-Fist Vanguards" },
		kills = { 6, 7, 8, 9 },
		verits = { 28500, 38800, 50000, 62000 },
		bossLv = 960,
		bossName = "Centurion Kane Vanguard",
		bossV = 105000,
		bossT = 115,
	}),
	mkProgIsland({
		id = "Sea1_14",
		sea = 1,
		name = "Crystal Glacier",
		npcId = "npc_freya",
		npcName = "Glacier Scout Freya",
		role = "THERMAL PIER SCOUT",
		pier = "Thermal Brazier Pier",
		hex = "#B8A4C6",
		family = "Cataclysm",
		grade = 7,
		lvs = { 970, 1002, 1035, 1068 },
		mobs = { "Ice-Pick Watchmen", "Cryo-Riflemen", "Tide-Palm Inquisitors", "Hoarfrost Witches" },
		kills = { 6, 7, 8, 9 },
		verits = { 35000, 47200, 60500, 75000 },
		bossLv = 1090,
		bossName = "Matron Aurelius",
		bossV = 128000,
		bossT = 130,
	}),
	mkProgIsland({
		id = "Sea1_15",
		sea = 1,
		name = "Red Moon Reef",
		npcId = "npc_gawain",
		npcName = "Apothecary Envoy Gawain",
		role = "CORAL WATCH ENVOY",
		pier = "Coral Safe Watch",
		hex = "#D02A4E",
		family = "SanguineVerdant",
		grade = 7,
		lvs = { 1100, 1132, 1165, 1198 },
		mobs = { "Reef-Rapier Corsairs", "Blood-Shot Buccaneers", "Velvet-Fang Assassins", "Venom-Tide Nobles" },
		kills = { 7, 7, 8, 9 },
		verits = { 42000, 56500, 72500, 90000 },
		bossLv = 1220,
		bossName = "Countess Carmilla",
		bossV = 155000,
		bossT = 150,
	}),
	mkProgIsland({
		id = "Sea1_16",
		sea = 1,
		name = "Skyfall Trench",
		npcId = "npc_caelum",
		npcName = "Astrolabe Pilot Caelum",
		role = "LOCK-GATE PILOT",
		pier = "Lower & Upper Waterfall Locks",
		hex = "#2ACAB4",
		family = "Trickster",
		grade = 7,
		mirrored = true,
		lvs = { 1230, 1262, 1295, 1328 },
		mobs = { "Trench Boarding-Hands", "Astrolabe Carbines", "Air Step Sky-Corsairs", "Rift-Door Navigators" },
		kills = { 7, 7, 8, 9 },
		verits = { 50000, 67500, 86800, 108000 },
		bossLv = 1350,
		bossName = "Navigator Clara",
		bossV = 185000,
		bossT = 170,
	}),
	mkProgIsland({
		id = "Sea1_17",
		sea = 1,
		name = "Iron Lock Prison",
		npcId = "npc_orpheus",
		npcName = "Lantern-Keeper Orpheus",
		role = "FERRYMAN QUAY KEEPER",
		pier = "Ferryman's Stone Quay",
		hex = "#2AC4AE",
		family = "Umbral",
		grade = 7,
		lvs = { 1360, 1392, 1425, 1458 },
		mobs = { "Crypt-Scythe Wardens", "Soul-Lock Marksmen", "Ashen Briarmen", "Pale-Flame Prelates" },
		kills = { 7, 7, 8, 9 },
		verits = { 60000, 80500, 103000, 128000 },
		bossLv = 1480,
		bossName = "Consul Grant Envoy",
		bossV = 220000,
		bossT = 195,
	}),
	mkProgIsland({
		id = "Sea1_18",
		sea = 1,
		name = "Sky Pagodas",
		npcId = "npc_jinsei",
		npcName = "Retainer Jinsei",
		role = "TORII TERRACE RETAINER",
		pier = "Torii Safe Terrace",
		hex = "#D67A2A",
		family = "Bulwark",
		grade = 7,
		lvs = { 1490, 1521, 1552, 1584 },
		mobs = { "Crag Ashigaru", "Matchlock Snipers", "Wyrm-Talon Hatamoto", "Falcon-Beast Samurai" },
		kills = { 7, 7, 8, 9 },
		verits = { 72000, 96000, 122000, 150000 },
		bossLv = 1605,
		bossName = "Blade Master Kenji",
		bossV = 260000,
		bossT = 220,
	}),
	mkProgIsland({
		id = "Sea1_19",
		sea = 1,
		name = "Glow Trench Isle",
		npcId = "npc_nereus",
		npcName = "Trench-Watcher Nereus",
		role = "DIVING-BELL WATCHER",
		pier = "Diving-Bell Pier",
		hex = "#C098D8",
		family = "Umbral",
		grade = 7,
		lvs = { 1615, 1645, 1675, 1705 },
		mobs = { "Abyssal Cult-Blades", "Harpoon Shadow-Rifles", "Umbral-Step Reapers", "Dark-Vortex Priors" },
		kills = { 7, 8, 8, 9 },
		verits = { 85000, 113000, 143000, 175000 },
		bossLv = 1725,
		bossName = "Prior Tenebris",
		bossV = 310000,
		bossT = 250,
	}),
	mkProgIsland({
		id = "Sea1_20",
		sea = 1,
		name = "Starlight Throne",
		npcId = "npc_melchior",
		npcName = "Firmament Herald Melchior",
		role = "ASTRAL STAIR HERALD",
		pier = "Astral Stair Threshold",
		hex = "#D69E2A",
		family = "Psionic",
		grade = 7,
		lvs = { 1735, 1765, 1795, 1820 },
		mobs = { "Throne Halberdiers", "Starlight Arquebusiers", "Clock-Hand Praetorians", "Starlight Inquisitors" },
		kills = { 7, 8, 8, 9 },
		verits = { 100000, 134000, 170000, 210000 },
		bossLv = 1840,
		bossName = "Timekeeper Leo",
		bossV = 400000,
		bossT = 325,
		extraBosses = {
			{ suffix = "5A", lv = 1840, name = "Timekeeper Leo", v = 400000, t = 325, family = "Trickster", grade = 7 },
			{ suffix = "5B", lv = 1840, name = "High Scribe Liam", v = 400000, t = 325, family = "Psionic", grade = 7 },
		},
	}),

	-- 6 First-Sea Vaulted 20-Day Phenomena (#21..#26)
	mkPhenom("Sea1_P1", 1, "Floating Market", "npc_edmond", "Factor Edmond", "BAZAAR FACTOR", "Bazaar Safe Jetty", "#D4B236", "Psionic", 7, "Salvage Manifest Delivery", 1, 25000, 120, "Rare Reagent Appraisal", 40000, 200, true),
	mkPhenom("Sea1_P2", 1, "Sunken Graveyard", "npc_salazar", "Grave-Warden Salazar", "GRAVEYARD WARDEN", "Bone-Lantern Pier", "#52B084", "Umbral", 7, "Sunken Revenant-Guards", 10, 85000, 150, "Seq-6 Bone Warden", 160000, 260, false),
	mkPhenom(
		"Sea1_P3",
		1,
		"Boiling Salt Flats & Mirage Geysers",
		"npc_zari",
		"Mirage-Scout Zari",
		"SALT-FLAT SCOUT",
		"Brine-Crust Pier",
		"#D69E56",
		"Cataclysm",
		7,
		"Salt-Mirage Marauders",
		10,
		95000,
		160,
		"Seq-6 Cinder Nomad Boss",
		175000,
		280,
		false
	),
	mkPhenom(
		"Sea1_P4",
		1,
		"Sunken Sea Ribs",
		"npc_queequeg",
		"Harpoon-Master Queequeg",
		"CARCASS HARPOONER",
		"Rib-Arch Landing",
		"#CC4458",
		"SanguineVerdant",
		7,
		"Carcass Salvage-Zealots",
		10,
		110000,
		180,
		"Seq-6 Abyssal Butcher Boss",
		195000,
		310,
		false
	),
	mkPhenom("Sea1_P5", 1, "Northern Ice Ribbon", "npc_ingrid", "Frost-Watch Ingrid", "RIBBON WATCHER", "Aurora Slipway", "#56CEBA", "Trickster", 7, "Aurora Skate-Lancers", 10, 125000, 200, "Seq-6 Frost-Witch Boss", 220000, 340, false),
	mkPhenom(
		"Sea1_P6",
		1,
		"Grand Clock Isle",
		"npc_klaus",
		"Horologist Klaus",
		"CHRONOS HOROLOGIST",
		"Pendulum Safe Arch",
		"#D6BA62",
		"Trickster",
		7,
		"Escapement Guard-Captains",
		12,
		150000,
		300,
		"Seq-6 Avatar of the Twelfth Hour",
		250000,
		450,
		false
	),

	-- =====================================================================
}

local _sea23 = QuestGiverAtlas_Sea23.build({
	xpForNextLevel = xpForNextLevel,
	charId = charId,
	phialIdForSea = phialIdForSea,
	saltIdForSea = saltIdForSea,
	mkMob = mkMob,
	mkBoss = mkBoss,
	mkProgIsland = mkProgIsland,
	mkPhenom = mkPhenom,
})
for _, entry in ipairs(_sea23) do
	table.insert(ALL, entry)
end

QuestGiverAtlas.ALL = ALL
QuestGiverAtlas.BY_ISLAND_ID = {} :: { [string]: any }
QuestGiverAtlas.QUESTS_BY_ID = {} :: { [string]: { entry: any, quest: any } }

QuestGiverAtlas.FIRST_SEA_INDEX_TO_ID = {
	[0] = "Sea1_00",
	[1] = "Sea1_01",
	[2] = "Sea1_02",
	[3] = "Sea1_03",
	[4] = "Sea1_04",
	[5] = "Sea1_05",
	[6] = "Sea1_06",
	[7] = "Sea1_07",
	[8] = "Sea1_08",
	[9] = "Sea1_09",
	[10] = "Sea1_10",
	[11] = "Sea1_11",
	[12] = "Sea1_12",
	[13] = "Sea1_13",
	[14] = "Sea1_14",
	[15] = "Sea1_15",
	[16] = "Sea1_16",
	[17] = "Sea1_17",
	[18] = "Sea1_18",
	[19] = "Sea1_19",
	[20] = "Sea1_20",
	[21] = "Sea1_P1",
	[22] = "Sea1_P2",
	[23] = "Sea1_P3",
	[24] = "Sea1_P4",
	[25] = "Sea1_P5",
	[26] = "Sea1_P6",
} :: { [number]: string }

QuestGiverAtlas.ID_TO_FIRST_SEA_INDEX = {} :: { [string]: number }
for idx, id in pairs(QuestGiverAtlas.FIRST_SEA_INDEX_TO_ID) do
	QuestGiverAtlas.ID_TO_FIRST_SEA_INDEX[id] = idx
end

for _, entry in ipairs(ALL) do
	QuestGiverAtlas.BY_ISLAND_ID[entry.IslandId] = entry
	for _, q in ipairs(entry.Quests) do
		QuestGiverAtlas.QUESTS_BY_ID[q.QuestId] = { entry = entry, quest = q }
	end
end

function QuestGiverAtlas.getByIslandId(islandId: string): any? return QuestGiverAtlas.BY_ISLAND_ID[islandId] end

function QuestGiverAtlas.getByFirstSeaIndex(idx: number): any?
	local id = QuestGiverAtlas.FIRST_SEA_INDEX_TO_ID[math.floor(idx)]
	return if id then QuestGiverAtlas.BY_ISLAND_ID[id] else nil
end

function QuestGiverAtlas.getQuestById(questId: string): (any?, any?)
	local rec = QuestGiverAtlas.QUESTS_BY_ID[questId]
	if rec then return rec.entry, rec.quest end
	return nil, nil
end

function QuestGiverAtlas.getRecommendedQuest(islandId: string, playerLevel: number): any?
	local entry = QuestGiverAtlas.BY_ISLAND_ID[islandId]
	if not entry or type(entry.Quests) ~= "table" or #entry.Quests == 0 then return nil end
	local quests: { any } = entry.Quests
	local best: any = quests[1]
	for _, q in ipairs(quests) do
		local qReq = tonumber(q.RequiredLevel) or 1
		local bReq = tonumber(best.RequiredLevel) or 1
		if playerLevel >= qReq and qReq >= bReq then best = q end
	end
	return best
end

export type IslandSecretPuzzleDef = {
	bitIndex: number,
	bitValue: number,
	puzzleId: string,
	puzzleKind: string,
	title: string,
	phaseHint: string,
	rumourDay: string,
	rumourNight: string,
	rumourFullMoon: string,
	rumourPhenomenon: string,
	rewardVerits: number,
	rewardTarots: number,
}

local SECRET_KINDS: { string } = {
	"lantern_sequence",
	"pressure_plate",
	"bell_chime",
	"cipher_dial",
	"brass_switch",
	"tide_beacon",
}

local PHASE_HINTS: { string } = { "day", "night", "full_moon", "phenomenon" }

local function buildThreeBitPuzzleSet(islandId: string, displayName: string, islandNum: number, baseVerits: number, baseTarots: number): { IslandSecretPuzzleDef }
	local out: { IslandSecretPuzzleDef } = {}
	for bitIdx = 0, 2 do
		local kindIdx = ((islandNum + bitIdx) % #SECRET_KINDS) + 1
		local phaseIdx = ((islandNum + bitIdx) % #PHASE_HINTS) + 1
		local pKind = SECRET_KINDS[kindIdx]
		local pPhase = PHASE_HINTS[phaseIdx]
		local rewardMult = 1 + bitIdx * 0.5
		table.insert(out, {
			bitIndex = bitIdx,
			bitValue = bit32.lshift(1, bitIdx),
			puzzleId = string.format("%s_sec_%d", islandId, bitIdx),
			puzzleKind = pKind,
			title = string.format("%s Seal %d (%s)", displayName, bitIdx + 1, pKind),
			phaseHint = pPhase,
			rumourDay = string.format("By daylight on %s, inspect the %s markings near seal %d (best phase: %s).", displayName, pKind, bitIdx + 1, pPhase),
			rumourNight = string.format("After dusk on %s, the %s seal %d hums softly in the fog (best phase: %s).", displayName, pKind, bitIdx + 1, pPhase),
			rumourFullMoon = string.format("Under a Full Moon over %s, silver light reveals %s seal %d clearly.", displayName, pKind, bitIdx + 1),
			rumourPhenomenon = string.format("While a Phenomenon turns the clock, %s seal %d (%s) resonates along %s's ridge.", displayName, bitIdx + 1, pKind, displayName),
			rewardVerits = math.floor(baseVerits * rewardMult + 0.5),
			rewardTarots = math.floor(baseTarots * rewardMult + 0.5),
		})
	end
	return out
end

local ISLAND_SECRET_PUZZLES: { [string]: { IslandSecretPuzzleDef } } = {}
for idx = 1, 20 do
	local id = QuestGiverAtlas.FIRST_SEA_INDEX_TO_ID[idx]
	local entry = if id then QuestGiverAtlas.BY_ISLAND_ID[id] else nil
	if id and entry then
		local baseV = math.max(150, idx * 250)
		local baseT = math.max(5, math.floor(idx * 1.5))
		ISLAND_SECRET_PUZZLES[id] = buildThreeBitPuzzleSet(id, tostring(entry.IslandDisplayName or id), idx, baseV, baseT)
	end
end

local hubSecrets = QuestGiverAtlas_Sea23.buildHubSecrets()
for hubId, list in pairs(hubSecrets) do
	ISLAND_SECRET_PUZZLES[hubId] = list :: { IslandSecretPuzzleDef }
end

QuestGiverAtlas.ISLAND_SECRET_PUZZLES = ISLAND_SECRET_PUZZLES

local sea1Q1Entry, sea1Q1 = QuestGiverAtlas.getQuestById("Sea1_01_Q1")
local _ = sea1Q1Entry
QuestGiverAtlas.FTUE_MICRO_CHAIN = if sea1Q1 and type(sea1Q1.MicroChain) == "table" then sea1Q1.MicroChain else {}

function QuestGiverAtlas.getIslandSecretDescriptor(islandId: string, bitIndex: number?): any?
	local list = ISLAND_SECRET_PUZZLES[islandId]
	if not list then return nil end
	if bitIndex == nil then return list end
	for _, d in ipairs(list) do
		if d.bitIndex == bitIndex then return d end
	end
	return nil
end

function QuestGiverAtlas.getIslandSecretHintForPhase(islandId: string, bitIndex: number, isNight: boolean?, isFullMoon: boolean?, activePhenomenonId: string?): string?
	local desc = QuestGiverAtlas.getIslandSecretDescriptor(islandId, bitIndex)
	if not desc then return nil end
	if type(activePhenomenonId) == "string" and activePhenomenonId ~= "" then return desc.rumourPhenomenon end
	if isFullMoon == true then return desc.rumourFullMoon end
	if isNight == true then return desc.rumourNight end
	return desc.rumourDay
end

function QuestGiverAtlas.assertEveryIslandAcrossAllSeasHasQuestGiver(): (boolean, string)
	local counts = { [1] = 0, [2] = 0, [3] = 0 }
	local totalQuests = 0
	for _, entry in ipairs(ALL) do
		local sea = entry.SeaId
		if sea ~= 1 and sea ~= 2 and sea ~= 3 then return false, "Invalid SeaId on " .. tostring(entry.IslandId) end
		counts[sea] += 1
		if not entry.Quests or #entry.Quests < 2 then return false, string.format("%s has fewer than 2 quests", tostring(entry.IslandId)) end
		totalQuests += #entry.Quests
		if entry.CharacteristicGrade ~= nil then
			local minGrade = if sea == 1 then 7 elseif sea == 2 then 4 else 1
			if entry.CharacteristicGrade < minGrade or entry.CharacteristicGrade > 8 then return false, string.format("%s grade %d violates Sea %d ceiling >= %d", entry.IslandId, entry.CharacteristicGrade, sea, minGrade) end
		end
	end
	if #ALL ~= 63 then return false, string.format("Expected 63 islands, got %d", #ALL) end
	if counts[1] ~= 27 or counts[2] ~= 19 or counts[3] ~= 17 then return false, string.format("Unexpected sea counts: S1=%d S2=%d S3=%d", counts[1], counts[2], counts[3]) end
	if totalQuests < 270 then return false, string.format("Expected >=270 quests across 63 islands, got %d", totalQuests) end
	return true, string.format("63 islands OK (S1=%d, S2=%d, S3=%d, totalQuests=%d)", counts[1], counts[2], counts[3], totalQuests)
end

return QuestGiverAtlas
