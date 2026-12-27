--!strict
-- Complete 63-Island Three-Sea Quest-Giver Atlas (27 Sea 1 + 19 Sea 2 + 17 Sea 3)
-- 100% Humanoid targets, strict Per-Sea Characteristic Grade caps (Sea 1 >= 7, Sea 2 >= 4, Sea 3 >= 1).
-- Leaf module: zero internal requires.

local QuestGiverAtlas = {}

local function xpForNextLevel(level: number): number
	return math.floor(75 + (math.max(1, level) ^ 1.42) * 28)
end

local function charId(family: string, grade: number): string
	return string.format("Char_%s_G%d", family, grade)
end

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

local function mkMob(
	islandId: string,
	seaId: number,
	tier: number,
	lv: number,
	title: string,
	targetName: string,
	kills: number,
	verits: number,
	xp: number,
	family: string,
	grade: number?,
	tarots: number?
)
	local reagents = {
		{ ReagentId = phialIdForSea(seaId), MinCount = 1, MaxCount = if tier >= 3 then 2 else 1, DropChance = if tier >= 3 then 0.55 else 0.40 },
	}
	if tier >= 2 then
		table.insert(reagents, { ReagentId = saltIdForSea(seaId), MinCount = 1, MaxCount = 1, DropChance = 0.25 + tier * 0.05 })
	end
	if tier >= 4 and grade then
		table.insert(reagents, { ReagentId = charId(family, grade), MinCount = 1, MaxCount = 1, DropChance = 0.25 })
	end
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

local function mkBoss(
	islandId: string,
	suffix: string,
	seaId: number,
	tier: number,
	lv: number,
	bossName: string,
	verits: number,
	tarots: number,
	xp: number,
	family: string,
	grade: number?,
	saltBonus: number?
)
	local reagents = {
		{ ReagentId = phialIdForSea(seaId), MinCount = 2, MaxCount = 2, DropChance = 1.0 },
		{ ReagentId = saltIdForSea(seaId), MinCount = saltBonus or 1, MaxCount = saltBonus or 2, DropChance = 1.0 },
	}
	if grade then
		table.insert(reagents, { ReagentId = charId(family, grade), MinCount = 1, MaxCount = 1, DropChance = 0.65 })
	end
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
			{ ReagentId = charId(family, grade), MinCount = 1, MaxCount = if id == "Sea1_P6" then 2 else 1, DropChance = 1.0 },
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

local ALL: { any } = {
	-- =====================================================================
	-- FIRST SEA — UNIFIED HORIZON (27 Islands: Sea1_00..Sea1_20 + Sea1_P1..P6)
	-- =====================================================================
	{
		IslandId = "Sea1_00", SeaId = 1, IslandDisplayName = "Sanctuary of the Tarot",
		IsPhenomenon = false, IsPeacefulHub = true,
		NPCId = "npc_forsythe", NPCDisplayName = "Grand Chronicler Claraythe", NPCRoleTitle = "FIRST-SEA HUB CHRONICLER",
		SafePierName = "Central Astrolabe Plaza", FactionTintHex = "#D8B86C", ArchetypeDropFamily = "Psionic", CharacteristicGrade = 8,
		Quests = {
			{ QuestId = "Sea1_00_Q1", TierIndex = 1, Title = "Next Horizon Breadcrumb", Category = "Breadcrumb", RequiredLevel = 1, TargetNPCIds = { "Waypoint" }, RequiredKills = 1, RewardVerits = 1500, RewardTarots = 0, RewardEXP = 600, ReagentRewards = {}, CompassTargetTag = "NextIsland" },
			{ QuestId = "Sea1_00_Q2", TierIndex = 2, Title = "Open-Sea Corsair Sweep", Category = "NavalSweep", RequiredLevel = 55, TargetNPCIds = { "Privateer Ship" }, RequiredKills = 2, RewardVerits = 18000, RewardTarots = 35, RewardEXP = 6500, ReagentRewards = { { ReagentId = "SpiritEtherPhial_S1", MinCount = 3, MaxCount = 3, DropChance = 1.0 } }, CompassTargetTag = "OpenSea_Corsair" },
			{ QuestId = "Sea1_00_Q3", TierIndex = 3, Title = "Ghost-Galleon Bounty", Category = "NavalSweep", RequiredLevel = 250, TargetNPCIds = { "Fog-Marionette Captain" }, RequiredKills = 1, RewardVerits = 42000, RewardTarots = 70, RewardEXP = 15000, ReagentRewards = { { ReagentId = charId("Umbral", 7), MinCount = 1, MaxCount = 1, DropChance = 0.75 } }, CompassTargetTag = "OpenSea_Ghost" },
			{ QuestId = "Sea1_00_Q4", TierIndex = 4, Title = "Phenomenon Urgent Dispatch", Category = "PhenomenonUrgent", RequiredLevel = 1, TargetNPCIds = { "Active Phenomenon" }, RequiredKills = 1, RewardVerits = 5000, RewardTarots = 25, RewardEXP = 2500, ReagentRewards = {}, CompassTargetTag = "ActivePhenomenon" },
		},
	},
	-- Exact Section 3B Island #1 Onboarding Ladder (Lv 1 -> 25)
	{
		IslandId = "Sea1_01", SeaId = 1, IslandDisplayName = "North Docks",
		IsPhenomenon = false, IsPeacefulHub = true,
		NPCId = "npc_captain_cole", NPCDisplayName = "Captain Cole", NPCRoleTitle = "NORTH DOCKS WATCH DISPATCHER",
		SafePierName = "North Docks Pier Safe Plaza", FactionTintHex = "#C8A458", ArchetypeDropFamily = "Trickster", CharacteristicGrade = 8,
		Quests = {
			{ QuestId = "Sea1_01_Q1", TierIndex = 1, Title = "Wharf Alley Sweep", Category = "MobSweep", RequiredLevel = 1, TargetNPCIds = { "North Docks Dock-Thugs" }, RequiredKills = 5, RewardVerits = 150, RewardTarots = 0, RewardEXP = 1100, ReagentRewards = { { ReagentId = "SpiritEtherPhial_S1", MinCount = 1, MaxCount = 1, DropChance = 0.45 } }, CompassTargetTag = "MobCamp_Sea1_01_T1" },
			{ QuestId = "Sea1_01_Q2", TierIndex = 2, Title = "Cutlass Smugglers", Category = "MobSweep", RequiredLevel = 7, TargetNPCIds = { "Harbor Cutlass-Runners" }, RequiredKills = 6, RewardVerits = 350, RewardTarots = 0, RewardEXP = 2700, ReagentRewards = { { ReagentId = "SpiritEtherPhial_S1", MinCount = 1, MaxCount = 1, DropChance = 0.50 }, { ReagentId = "TarotSalt_S1", MinCount = 1, MaxCount = 1, DropChance = 0.30 } }, CompassTargetTag = "MobCamp_Sea1_01_T2" },
			{ QuestId = "Sea1_01_Q3", TierIndex = 3, Title = "Gaslamp Marksmen", Category = "MobSweep", RequiredLevel = 13, TargetNPCIds = { "Gaslamp Flintlock-Lookouts" }, RequiredKills = 7, RewardVerits = 650, RewardTarots = 0, RewardEXP = 4200, ReagentRewards = { { ReagentId = "SpiritEtherPhial_S1", MinCount = 1, MaxCount = 2, DropChance = 0.55 }, { ReagentId = "TarotSalt_S1", MinCount = 1, MaxCount = 1, DropChance = 0.35 } }, CompassTargetTag = "MobCamp_Sea1_01_T3" },
			{ QuestId = "Sea1_01_Q4", TierIndex = 4, Title = "Black-Coat Tarot Squires", Category = "MobSweep", RequiredLevel = 18, TargetNPCIds = { "North Docks Tarot-Squires" }, RequiredKills = 8, RewardVerits = 1050, RewardTarots = 0, RewardEXP = 5000, ReagentRewards = { { ReagentId = "SpiritEtherPhial_S1", MinCount = 1, MaxCount = 2, DropChance = 0.60 }, { ReagentId = charId("Trickster", 8), MinCount = 1, MaxCount = 1, DropChance = 0.25 } }, CompassTargetTag = "MobCamp_Sea1_01_T4" },
			{ QuestId = "Sea1_01_Q5", TierIndex = 5, Title = "Warrant: Inspector Gray", Category = "BossWarrant", RequiredLevel = 22, TargetNPCIds = { "Inspector Gray" }, RequiredKills = 1, RewardVerits = 2500, RewardTarots = 15, RewardEXP = 9000, ReagentRewards = { { ReagentId = "SpiritEtherPhial_S1", MinCount = 2, MaxCount = 2, DropChance = 1.0 }, { ReagentId = "TarotSalt_S1", MinCount = 1, MaxCount = 1, DropChance = 1.0 }, { ReagentId = charId("Trickster", 8), MinCount = 1, MaxCount = 1, DropChance = 0.65 } }, CompassTargetTag = "BossArena_Sea1_01" },
		},
	},
	mkProgIsland({ id = "Sea1_02", sea = 1, name = "Seagull Lighthouse", npcId = "npc_wendel", npcName = "Keeper Wendel", role = "CAUSEWAY LIGHT-KEEPER", pier = "Causeway Safe Gate", hex = "#D4AE52", family = "Bulwark", grade = 8, lvs = { 25, 32, 39, 46 }, mobs = { "Reef-Clubbers", "Oilskin Sabre-Guards", "Beacon Musket-Hands", "Gale-Bell Wardens" }, kills = { 5, 6, 7, 8 }, verits = { 600, 1050, 1600, 2200 }, bossLv = 51, bossName = "Warden Marrow", bossV = 4200, bossT = 20 }),
	mkProgIsland({ id = "Sea1_03", sea = 1, name = "Iron Foundry", npcId = "npc_harlan", npcName = "Union Steward Harlan", role = "FOUNDRY WHARF STEWARD", pier = "Foundry Wharf Office", hex = "#C6943E", family = "Bulwark", grade = 8, lvs = { 55, 65, 75, 85 }, mobs = { "Wrench-Rioters", "Rivet-Gunners", "Boiler-Shield Foremen", "Blast-Cap Alchemists" }, kills = { 6, 6, 7, 8 }, verits = { 1200, 1900, 2700, 3600 }, bossLv = 90, bossName = "Foreman Vulcan", bossV = 6500, bossT = 25 }),
	mkProgIsland({ id = "Sea1_04", sea = 1, name = "Whisper Marsh", npcId = "npc_sylas", npcName = "Bog-Warden Sylas", role = "STILT-PIER WARDEN", pier = "Stilt-Pier Post", hex = "#6AB88A", family = "SanguineVerdant", grade = 8, lvs = { 95, 107, 120, 132 }, mobs = { "Mire-Machete Brigands", "Blowpipe Skirmishers", "Root-Aura Zealots", "Briar-Fruit Druids" }, kills = { 6, 7, 7, 8 }, verits = { 2000, 3000, 4100, 5400 }, bossLv = 140, bossName = "Elder Vane", bossV = 9500, bossT = 30 }),
	mkProgIsland({ id = "Sea1_05", sea = 1, name = "Compass Atoll", npcId = "npc_dorian", npcName = "Curator Dorian", role = "ARCHIVAL CURATOR", pier = "Marble Promenade", hex = "#C29A30", family = "Psionic", grade = 8, lvs = { 145, 158, 172, 185 }, mobs = { "Tomb-Looters", "Crossbow Archivists", "Ink-Blade Scholars", "Wax-Seal Prelates" }, kills = { 6, 7, 7, 8 }, verits = { 3200, 4600, 6100, 7800 }, bossLv = 194, bossName = "Dean Cole", bossV = 13500, bossT = 35 }),
	mkProgIsland({ id = "Sea1_06", sea = 1, name = "Wrecked Galley", npcId = "npc_patty_iron", npcName = "Sous-Captain Cook Miller-Iron", role = "GALLEY FOREDECK STEWARD", pier = "Galley Foredeck", hex = "#D4B236", family = "Cataclysm", grade = 8, hub = true, lvs = { 200, 216, 232, 248 }, mobs = { "Cleaver-Corsairs", "Flambe Gunners", "Iron-Skillet Brawlers", "Ember-Heel Sous-Chefs" }, kills = { 6, 7, 8, 8 }, verits = { 4500, 6300, 8300, 10500 }, bossLv = 258, bossName = "Chef Brann", bossV = 18000, bossT = 40 }),
	mkProgIsland({ id = "Sea1_07", sea = 1, name = "White Sand Dunes", npcId = "npc_tariq", npcName = "Caravan Master Tariq", role = "OASIS JETTY MASTER", pier = "Oasis Jetty", hex = "#D69458", family = "Trickster", grade = 8, lvs = { 265, 283, 302, 320 }, mobs = { "Dune-Scimitars", "Jezail Snipers", "Mirage-Step Dervishes", "Sand-Spire Acolytes" }, kills = { 6, 7, 8, 8 }, verits = { 6200, 8600, 11200, 14000 }, bossLv = 332, bossName = "Emir Khamsin", bossV = 24000, bossT = 45 }),
	mkProgIsland({ id = "Sea1_08", sea = 1, name = "Stonewall Fort", npcId = "npc_vance", npcName = "Quartermaster Vance", role = "SEA-WALL QUARTERMASTER", pier = "Sea-Wall Post", hex = "#D6A22A", family = "Bulwark", grade = 7, lvs = { 340, 361, 382, 403 }, mobs = { "Bastion Pikemen", "Cannon-Musketeers", "Iron-Cestus Lieutenants", "Barrier Wardens" }, kills = { 6, 7, 8, 8 }, verits = { 8500, 11700, 15200, 19000 }, bossLv = 417, bossName = "Commodore Magnus", bossV = 32000, bossT = 55 }),
	mkProgIsland({ id = "Sea1_09", sea = 1, name = "Hanging Woods", npcId = "npc_lyra", npcName = "Root-Seer Lyra", role = "CANOPY DECK SEER", pier = "Anchor-Root Deck", hex = "#C43A3A", family = "SanguineVerdant", grade = 7, lvs = { 425, 447, 470, 492 }, mobs = { "Canopy Glaive-Runners", "Thorn-Arbalests", "Sky-Root Monks", "Iron-Claw Vanguards" }, kills = { 6, 7, 8, 8 }, verits = { 11000, 15200, 19800, 25000 }, bossLv = 507, bossName = "Chief Briar", bossV = 42000, bossT = 65 }),
	mkProgIsland({ id = "Sea1_10", sea = 1, name = "Puppet Stage Isle", npcId = "npc_bell", npcName = "Stagehand Director Bell", role = "VELVET PIER DIRECTOR", pier = "Velvet Ticket Pier", hex = "#CCD0D6", family = "Trickster", grade = 7, lvs = { 515, 540, 565, 590 }, mobs = { "Masquerade Fencers", "Wire-Dagger Throwers", "Chorister Illusionists", "Thread-Puppet Elites" }, kills = { 6, 7, 8, 8 }, verits = { 14500, 19800, 25600, 32000 }, bossLv = 606, bossName = "Master Ren", bossV = 54000, bossT = 75 }),
	mkProgIsland({ id = "Sea1_11", sea = 1, name = "Stone Turtle Isle", npcId = "npc_shen", npcName = "Pilgrim Prior Shen", role = "MOVING SHRINE PRIOR", pier = "Flipper Safe Shrine", hex = "#4AB2D4", family = "Psionic", grade = 7, spline = true, lvs = { 615, 642, 670, 697 }, mobs = { "Shell-Staff Novices", "Rune-Slingers", "Carapace Aura-Monks", "Fortune-Wheel Elders" }, kills = { 6, 7, 8, 8 }, verits = { 18500, 25000, 32200, 40000 }, bossLv = 715, bossName = "Abbot Xuan", bossV = 68000, bossT = 85 }),
	mkProgIsland({ id = "Sea1_12", sea = 1, name = "Storm Cathedral", npcId = "npc_valeriana", npcName = "Deaconess Valeriana", role = "BREAKWATER DEACONESS", pier = "Breakwater Bell-Arch", hex = "#2A70A8", family = "Cataclysm", grade = 7, lvs = { 725, 755, 785, 815 }, mobs = { "Trident Acolytes", "Harpoon Coil-Gunners", "Galvanic-Claw Templars", "Thunder-Choir Prelates" }, kills = { 6, 7, 8, 8 }, verits = { 23000, 31200, 40200, 50000 }, bossLv = 835, bossName = "Bishop Vance", bossV = 85000, bossT = 100 }),
	mkProgIsland({ id = "Sea1_13", sea = 1, name = "Ash Crater Isle", npcId = "npc_cassian", npcName = "Trench-Envoy Cassian", role = "BASALT LANDING ENVOY", pier = "Basalt Landing", hex = "#C02630", family = "Bulwark", grade = 7, lvs = { 845, 876, 908, 940 }, mobs = { "Slag-Pike Legionaries", "Mortar-Fusiliers", "Red-Banner Centurions", "Magma-Fist Vanguards" }, kills = { 6, 7, 8, 9 }, verits = { 28500, 38800, 50000, 62000 }, bossLv = 960, bossName = "Centurion Kane Vanguard", bossV = 105000, bossT = 115 }),
	mkProgIsland({ id = "Sea1_14", sea = 1, name = "Crystal Glacier", npcId = "npc_freya", npcName = "Glacier Scout Freya", role = "THERMAL PIER SCOUT", pier = "Thermal Brazier Pier", hex = "#B8A4C6", family = "Cataclysm", grade = 7, lvs = { 970, 1002, 1035, 1068 }, mobs = { "Ice-Pick Watchmen", "Cryo-Riflemen", "Tide-Palm Inquisitors", "Hoarfrost Witches" }, kills = { 6, 7, 8, 9 }, verits = { 35000, 47200, 60500, 75000 }, bossLv = 1090, bossName = "Matron Aurelius", bossV = 128000, bossT = 130 }),
	mkProgIsland({ id = "Sea1_15", sea = 1, name = "Red Moon Reef", npcId = "npc_gawain", npcName = "Apothecary Envoy Gawain", role = "CORAL WATCH ENVOY", pier = "Coral Safe Watch", hex = "#D02A4E", family = "SanguineVerdant", grade = 7, lvs = { 1100, 1132, 1165, 1198 }, mobs = { "Reef-Rapier Corsairs", "Blood-Shot Buccaneers", "Velvet-Fang Assassins", "Venom-Tide Nobles" }, kills = { 7, 7, 8, 9 }, verits = { 42000, 56500, 72500, 90000 }, bossLv = 1220, bossName = "Countess Carmilla", bossV = 155000, bossT = 150 }),
	mkProgIsland({ id = "Sea1_16", sea = 1, name = "Skyfall Trench", npcId = "npc_caelum", npcName = "Astrolabe Pilot Caelum", role = "LOCK-GATE PILOT", pier = "Lower & Upper Waterfall Locks", hex = "#2ACAB4", family = "Trickster", grade = 7, mirrored = true, lvs = { 1230, 1262, 1295, 1328 }, mobs = { "Trench Boarding-Hands", "Astrolabe Carbines", "Air Step Sky-Corsairs", "Rift-Door Navigators" }, kills = { 7, 7, 8, 9 }, verits = { 50000, 67500, 86800, 108000 }, bossLv = 1350, bossName = "Navigator Clara", bossV = 185000, bossT = 170 }),
	mkProgIsland({ id = "Sea1_17", sea = 1, name = "Iron Lock Prison", npcId = "npc_orpheus", npcName = "Lantern-Keeper Orpheus", role = "FERRYMAN QUAY KEEPER", pier = "Ferryman's Stone Quay", hex = "#2AC4AE", family = "Umbral", grade = 7, lvs = { 1360, 1392, 1425, 1458 }, mobs = { "Crypt-Scythe Wardens", "Soul-Lock Marksmen", "Ashen Briarmen", "Pale-Flame Prelates" }, kills = { 7, 7, 8, 9 }, verits = { 60000, 80500, 103000, 128000 }, bossLv = 1480, bossName = "Consul Grant Envoy", bossV = 220000, bossT = 195 }),
	mkProgIsland({ id = "Sea1_18", sea = 1, name = "Sky Pagodas", npcId = "npc_jinsei", npcName = "Retainer Jinsei", role = "TORII TERRACE RETAINER", pier = "Torii Safe Terrace", hex = "#D67A2A", family = "Bulwark", grade = 7, lvs = { 1490, 1521, 1552, 1584 }, mobs = { "Crag Ashigaru", "Matchlock Snipers", "Wyrm-Talon Hatamoto", "Falcon-Beast Samurai" }, kills = { 7, 7, 8, 9 }, verits = { 72000, 96000, 122000, 150000 }, bossLv = 1605, bossName = "Blade Master Kenji", bossV = 260000, bossT = 220 }),
	mkProgIsland({ id = "Sea1_19", sea = 1, name = "Glow Trench Isle", npcId = "npc_nereus", npcName = "Trench-Watcher Nereus", role = "DIVING-BELL WATCHER", pier = "Diving-Bell Pier", hex = "#C098D8", family = "Umbral", grade = 7, lvs = { 1615, 1645, 1675, 1705 }, mobs = { "Abyssal Cult-Blades", "Harpoon Shadow-Rifles", "Umbral-Step Reapers", "Dark-Vortex Priors" }, kills = { 7, 8, 8, 9 }, verits = { 85000, 113000, 143000, 175000 }, bossLv = 1725, bossName = "Prior Tenebris", bossV = 310000, bossT = 250 }),
	mkProgIsland({
		id = "Sea1_20", sea = 1, name = "Starlight Throne", npcId = "npc_melchior", npcName = "Firmament Herald Melchior", role = "ASTRAL STAIR HERALD", pier = "Astral Stair Threshold", hex = "#D69E2A", family = "Psionic", grade = 7,
		lvs = { 1735, 1765, 1795, 1820 }, mobs = { "Throne Halberdiers", "Starlight Arquebusiers", "Clock-Hand Praetorians", "Starlight Inquisitors" }, kills = { 7, 8, 8, 9 }, verits = { 100000, 134000, 170000, 210000 },
		bossLv = 1840, bossName = "Timekeeper Leo", bossV = 400000, bossT = 325,
		extraBosses = {
			{ suffix = "5A", lv = 1840, name = "Timekeeper Leo", v = 400000, t = 325, family = "Trickster", grade = 7 },
			{ suffix = "5B", lv = 1840, name = "High Scribe Liam", v = 400000, t = 325, family = "Psionic", grade = 7 },
		},
	}),

	-- 6 First-Sea Vaulted 20-Day Phenomena (#21..#26)
	mkPhenom("Sea1_P1", 1, "Floating Market", "npc_edmond", "Factor Edmond", "BAZAAR FACTOR", "Bazaar Safe Jetty", "#D4B236", "Psionic", 7, "Salvage Manifest Delivery", 1, 25000, 120, "Rare Reagent Appraisal", 40000, 200, true),
	mkPhenom("Sea1_P2", 1, "Sunken Graveyard", "npc_salazar", "Grave-Warden Salazar", "GRAVEYARD WARDEN", "Bone-Lantern Pier", "#52B084", "Umbral", 7, "Sunken Revenant-Guards", 10, 85000, 150, "Seq-6 Bone Warden", 160000, 260, false),
	mkPhenom("Sea1_P3", 1, "Boiling Salt Flats & Mirage Geysers", "npc_zari", "Mirage-Scout Zari", "SALT-FLAT SCOUT", "Brine-Crust Pier", "#D69E56", "Cataclysm", 7, "Salt-Mirage Marauders", 10, 95000, 160, "Seq-6 Cinder Nomad Boss", 175000, 280, false),
	mkPhenom("Sea1_P4", 1, "Sunken Sea Ribs", "npc_queequeg", "Harpoon-Master Queequeg", "CARCASS HARPOONER", "Rib-Arch Landing", "#CC4458", "SanguineVerdant", 7, "Carcass Salvage-Zealots", 10, 110000, 180, "Seq-6 Abyssal Butcher Boss", 195000, 310, false),
	mkPhenom("Sea1_P5", 1, "Northern Ice Ribbon", "npc_ingrid", "Frost-Watch Ingrid", "RIBBON WATCHER", "Aurora Slipway", "#56CEBA", "Trickster", 7, "Aurora Skate-Lancers", 10, 125000, 200, "Seq-6 Frost-Witch Boss", 220000, 340, false),
	mkPhenom("Sea1_P6", 1, "Grand Clock Isle", "npc_klaus", "Horologist Klaus", "CHRONOS HOROLOGIST", "Pendulum Safe Arch", "#D6BA62", "Trickster", 7, "Escapement Guard-Captains", 12, 150000, 300, "Seq-6 Avatar of the Twelfth Hour", 250000, 450, false),

	-- =====================================================================
	-- SECOND SEA — FOG-SHATTERED ARCHIPELAGO (19 Islands: Sea2_00..14 + P1..P4)
	-- =====================================================================
	{
		IslandId = "Sea2_00", SeaId = 2, IslandDisplayName = "Grand Port Grand Promenade",
		IsPhenomenon = false, IsPeacefulHub = true,
		NPCId = "npc_machiavel", NPCDisplayName = "High Prefect Machiavel", NPCRoleTitle = "GRAND PORT PREFECT",
		SafePierName = "Clock-Arch Safe Plaza", FactionTintHex = "#90E0EF", ArchetypeDropFamily = "Psionic", CharacteristicGrade = 6,
		Quests = {
			{ QuestId = "Sea2_00_Q1", TierIndex = 1, Title = "Sea-2 Bracket Breadcrumb", Category = "Breadcrumb", RequiredLevel = 1850, TargetNPCIds = { "Waypoint" }, RequiredKills = 1, RewardVerits = 25000, RewardTarots = 0, RewardEXP = 12000, ReagentRewards = {}, CompassTargetTag = "NextIsland_S2" },
			{ QuestId = "Sea2_00_Q2", TierIndex = 2, Title = "Steam-Privateer Fleet Sweep", Category = "NavalSweep", RequiredLevel = 1850, TargetNPCIds = { "Ironclad Steam-Privateer" }, RequiredKills = 2, RewardVerits = 115000, RewardTarots = 110, RewardEXP = 65000, ReagentRewards = { { ReagentId = "HighHarborPhial_S2", MinCount = 4, MaxCount = 4, DropChance = 1.0 } }, CompassTargetTag = "OpenSea_S2_Corsair" },
			{ QuestId = "Sea2_00_Q3", TierIndex = 3, Title = "Puppet Stage Ghost-Dreadnought Captain", Category = "NavalSweep", RequiredLevel = 2200, TargetNPCIds = { "Puppet Stage Ghost-Dreadnought" }, RequiredKills = 1, RewardVerits = 180000, RewardTarots = 185, RewardEXP = 110000, ReagentRewards = { { ReagentId = charId("Umbral", 5), MinCount = 1, MaxCount = 1, DropChance = 0.75 } }, CompassTargetTag = "OpenSea_S2_Ghost" },
			{ QuestId = "Sea2_00_Q4", TierIndex = 4, Title = "Grand Port Phenomenon Dispatch", Category = "PhenomenonUrgent", RequiredLevel = 1850, TargetNPCIds = { "Active Sea-2 Phenomenon" }, RequiredKills = 1, RewardVerits = 45000, RewardTarots = 65, RewardEXP = 24000, ReagentRewards = {}, CompassTargetTag = "ActivePhenom_S2" },
		},
	},
	mkProgIsland({ id = "Sea2_01", sea = 2, name = "East-Borough Clockwork Slums", npcId = "npc_hollis", npcName = "Watch-Inspector Hollis", role = "SLUMS INSPECTOR", pier = "East-Borough Gate", hex = "#B48C54", family = "Bulwark", grade = 6, lvs = { 1850, 1875, 1900, 1925 }, mobs = { "Steam-Alley Bruisers", "Brass-Pipe Gunners", "Gear-Thief Captains", "Syndicate Enforcers" }, kills = { 7, 8, 8, 9 }, verits = { 115000, 145000, 178000, 215000 }, mobTarots = { 0, 0, 15, 35 }, bossLv = 1940, bossName = "Chief Inspector Walsh", bossV = 420000, bossT = 400 }),
	mkProgIsland({ id = "Sea2_02", sea = 2, name = "Red-Chimney Blast-Foundry", npcId = "npc_greta", npcName = "Forewoman Greta", role = "BLAST-FOUNDRY STEWARD", pier = "Smelter Quay", hex = "#C8523A", family = "Cataclysm", grade = 6, lvs = { 1945, 1970, 1995, 2020 }, mobs = { "Cinder-Shovel Crew", "Flue-Gas Marksmen", "Crucible Overseers", "Ignis-Core Techs" }, kills = { 7, 8, 8, 9 }, verits = { 122000, 154000, 188000, 226000 }, mobTarots = { 0, 0, 16, 38 }, bossLv = 2035, bossName = "Baroness Katarina", bossV = 445000, bossT = 435 }),
	mkProgIsland({ id = "Sea2_03", sea = 2, name = "Emerald Plateau - Hall of Eight Lineages", npcId = "npc_taliesin", npcName = "Lineage Herald Taliesin", role = "LINEAGE HALL HERALD", pier = "Emerald Arch Pier", hex = "#58B884", family = "SanguineVerdant", grade = 6, lvs = { 2040, 2065, 2090, 2115 }, mobs = { "Sylvan Duelists", "Briar-Bow Rangers", "Moss-Guard Druids", "Lineage Champions" }, kills = { 7, 8, 8, 9 }, verits = { 129000, 163000, 198000, 238000 }, mobTarots = { 0, 0, 18, 42 }, bossLv = 2130, bossName = "High Druidess Elowen", bossV = 470000, bossT = 475 }),
	mkProgIsland({ id = "Sea2_04", sea = 2, name = "Sunken Rose Cathedral", npcId = "npc_mordecai", npcName = "Sacristan Mordecai", role = "CATHEDRAL SACRISTAN", pier = "Velvet Nave Steps", hex = "#B63A64", family = "SanguineVerdant", grade = 5, lvs = { 2135, 2160, 2185, 2210 }, mobs = { "Velvet Choir Blades", "Thorn-Crossbowmen", "Crimson Cantors", "Rose-Viscount Guards" }, kills = { 7, 8, 9, 9 }, verits = { 136000, 172000, 209000, 250000 }, mobTarots = { 0, 0, 20, 45 }, bossLv = 2230, bossName = "Crimson Duke Julian", bossV = 495000, bossT = 515 }),
	mkProgIsland({ id = "Sea2_05", sea = 2, name = "Royal Bullion Mint-Fortress", npcId = "npc_sterling", npcName = "Exchequer Auditor Sterling", role = "MINT AUDITOR", pier = "Bullion Vault Dock", hex = "#D4B84A", family = "Psionic", grade = 5, lvs = { 2235, 2260, 2285, 2310 }, mobs = { "Vault Halberdiers", "Ledger Sharpshooters", "Gilded Bailiffs", "Crown Inquisitors" }, kills = { 7, 8, 9, 9 }, verits = { 144000, 181000, 220000, 263000 }, mobTarots = { 0, 0, 22, 48 }, bossLv = 2330, bossName = "Lord Chancellor Pound", bossV = 520000, bossT = 560 }),
	mkProgIsland({ id = "Sea2_06", sea = 2, name = "Storm-Wracked Pelagic Oil-Rig", npcId = "npc_caspian", npcName = "Rig-Master Caspian", role = "OFFSHORE RIG-MASTER", pier = "Helideck Safe Platform", hex = "#3E8AC4", family = "Cataclysm", grade = 5, lvs = { 2335, 2360, 2385, 2410 }, mobs = { "Derrick Deckhands", "Flare-Lance Gunners", "Arc-Coil Mechanics", "Tempest Salvagers" }, kills = { 7, 8, 9, 9 }, verits = { 152000, 191000, 232000, 276000 }, mobTarots = { 0, 0, 24, 52 }, bossLv = 2430, bossName = "Tide Admiral Nolan", bossV = 545000, bossT = 610 }),
	mkProgIsland({ id = "Sea2_07", sea = 2, name = "Prism-Forge Sky-Citadels", npcId = "npc_bramwell", npcName = "Guild-Artificer Bramwell", role = "SKY-CITADEL ARTIFICER", pier = "Aether Dock Ring", hex = "#84C4D8", family = "Bulwark", grade = 5, lvs = { 2435, 2460, 2488, 2515 }, mobs = { "Clockwork Squires", "Prism-Rifle Guards", "Automaton Lancers", "Artificer Knights" }, kills = { 8, 8, 9, 9 }, verits = { 160000, 201000, 244000, 290000 }, mobTarots = { 0, 0, 26, 56 }, bossLv = 2535, bossName = "Master Artificer Owen", bossV = 570000, bossT = 660 }),
	mkProgIsland({ id = "Sea2_08", sea = 2, name = "Inverted Mirage Colosseum", npcId = "npc_marcellus", npcName = "Lanista Marcellus", role = "COLOSSEUM LANISTA", pier = "Sandstone Gate", hex = "#D49844", family = "Bulwark", grade = 4, lvs = { 2540, 2566, 2592, 2618 }, mobs = { "Pit Myrmidons", "Sling-Mirage Guards", "Arena Net-Keepers", "Bronze Champions" }, kills = { 8, 8, 9, 10 }, verits = { 168000, 211000, 256000, 305000 }, mobTarots = { 0, 0, 28, 60 }, bossLv = 2640, bossName = "Elder Champion Vera", bossV = 600000, bossT = 715 }),
	mkProgIsland({ id = "Sea2_09", sea = 2, name = "Black-Ice Fjord of North Puppet Stage", npcId = "npc_torvald", npcName = "Ice-Marshal Torvald", role = "FJORD MARSHAL", pier = "Icebreaker Quay", hex = "#7898C4", family = "Umbral", grade = 4, lvs = { 2645, 2672, 2698, 2724 }, mobs = { "Frost-Wraith Guards", "Bone-Harpooners", "Glacier Revenants", "Phantom Captains" }, kills = { 8, 8, 9, 10 }, verits = { 177000, 222000, 269000, 320000 }, mobTarots = { 0, 0, 30, 64 }, bossLv = 2745, bossName = "Phantom General Mara", bossV = 630000, bossT = 775 }),
	mkProgIsland({ id = "Sea2_10", sea = 2, name = "Floating Grimoire Library", npcId = "npc_hypatia", npcName = "Index-Keeper Hypatia", role = "GRIMOIRE INDEX-KEEPER", pier = "Quill-Bridge Landing", hex = "#A892D4", family = "Psionic", grade = 4, lvs = { 2750, 2778, 2805, 2832 }, mobs = { "Tome-Wardens", "Glyph-Bolt Scholars", "Cognizer Duelists", "Prophet Acolytes" }, kills = { 8, 9, 9, 10 }, verits = { 186000, 234000, 283000, 336000 }, mobTarots = { 0, 0, 32, 68 }, bossLv = 2855, bossName = "Prophet Lucas Reed", bossV = 660000, bossT = 840 }),
	mkProgIsland({ id = "Sea2_11", sea = 2, name = "Ashen Red-Priest War-Trench", npcId = "npc_dragomir", npcName = "Commissar Dragomir", role = "TRENCH COMMISSAR", pier = "Iron Bunker Quay", hex = "#C43238", family = "Cataclysm", grade = 4, lvs = { 2860, 2888, 2915, 2942 }, mobs = { "Trench Fusiliers", "Iron-Blood Sappers", "Flame-Lance Officers", "Marshal Guards" }, kills = { 8, 9, 9, 10 }, verits = { 195000, 246000, 298000, 354000 }, mobTarots = { 0, 0, 35, 72 }, bossLv = 2965, bossName = "Field-Marshal Corbin", bossV = 690000, bossT = 910 }),
	mkProgIsland({ id = "Sea2_12", sea = 2, name = "Lucid Reverie Cloud-Atoll", npcId = "npc_seraphina", npcName = "Oneiric Envoy Seraphina", role = "REVERIE ENVOY", pier = "Cloud-Silk Pier", hex = "#D4A4C8", family = "Trickster", grade = 4, lvs = { 2970, 2998, 3028, 3056 }, mobs = { "Dream-Step Watchers", "Star-Glass Snipers", "Lucid Duelists", "Oneiric Prelates" }, kills = { 8, 9, 9, 10 }, verits = { 205000, 258000, 313000, 372000 }, mobTarots = { 0, 0, 38, 78 }, bossLv = 3080, bossName = "Arch-Hypnotist Hvin Sol", bossV = 720000, bossT = 985 }),
	mkProgIsland({ id = "Sea2_13", sea = 2, name = "Mausoleum of Iron & Briars", npcId = "npc_alaric", npcName = "Warden-Confessor Alaric", role = "MAUSOLEUM CONFESSOR", pier = "Barbed-Gate Pier", hex = "#A84452", family = "SanguineVerdant", grade = 4, lvs = { 3085, 3106, 3128, 3150 }, mobs = { "Barbed Flagellants", "Iron-Bolt Penitents", "Briar-Chain Guards", "Martyr Champions" }, kills = { 8, 9, 10, 10 }, verits = { 215000, 271000, 329000, 390000 }, mobTarots = { 0, 0, 42, 84 }, bossLv = 3165, bossName = "Warden Talia", bossV = 750000, bossT = 1070 }),
	mkProgIsland({ id = "Sea2_14", sea = 2, name = "Court of the Sunken Crown", npcId = "npc_corvus", npcName = "Imperial Justiciar Corvus", role = "SUNKEN COURT JUSTICIAR", pier = "Black-Marble Quay", hex = "#D8B248", family = "Bulwark", grade = 4, lvs = { 3170, 3190, 3210, 3230 }, mobs = { "Crown Halberdiers", "Order Musketeers", "Emperor Praetorians", "Justiciar Elites" }, kills = { 8, 9, 10, 10 }, verits = { 225000, 285000, 345000, 410000 }, mobTarots = { 0, 0, 45, 90 }, bossLv = 3245, bossName = "King Victor Solomon", bossV = 780000, bossT = 1200 }),

	-- 4 Second-Sea Vaulted Phenomena (Sea2_P1..P4)
	mkPhenom("Sea2_P1", 2, "Grand Port Zeppelin", "npc_vespera", "Broker Vespera", "ZEPPELIN BROKER", "Airship Gangway", "#D4B24A", "Psionic", 4, "Airship Manifest Run", 1, 90000, 280, "Grand Port Curio Appraisal", 140000, 420, true),
	mkPhenom("Sea2_P2", 2, "Sunken Dreadnought", "npc_rourke", "Salvage-Captain Rourke", "DREADNOUGHT SALVAGER", "Flooded Bulkhead", "#58A8B8", "Umbral", 5, "Dreadnought Marine-Wraiths", 10, 210000, 350, "Dreadnought Admiral Boss", 360000, 550, false),
	mkPhenom("Sea2_P3", 2, "Meteorite Salt-Caldera", "npc_kaelen", "Geometer Kaelen", "CALDERA GEOMETER", "Glass-Crust Camp", "#D4884C", "Cataclysm", 4, "Meteorite Zealots", 10, 240000, 400, "Star-Forged Warden Boss", 420000, 600, false),
	mkPhenom("Sea2_P4", 2, "Brass Escapement", "npc_bernard", "Chronometer Keeper Bernard", "ESCAPEMENT KEEPER", "Gear-Arch Threshold", "#D8C068", "Trickster", 4, "Pendulum Automaton-Guards", 12, 320000, 500, "Second-Hour Warden Boss", 550000, 750, false),

	-- =====================================================================
	-- THIRD SEA — ASTRAL RIM & ABYSSAL CROWN (17 Islands: Sea3_00..12 + P1..P4)
	-- =====================================================================
	{
		IslandId = "Sea3_00", SeaId = 3, IslandDisplayName = "Starlight Star-Harbor",
		IsPhenomenon = false, IsPeacefulHub = true,
		NPCId = "npc_ptolemy", NPCDisplayName = "Astral Legate Ptolemy", NPCRoleTitle = "STAR-HARBOR LEGATE",
		SafePierName = "Nebula Safe Rotunda", FactionTintHex = "#C77DFF", ArchetypeDropFamily = "Psionic", CharacteristicGrade = 3,
		Quests = {
			{ QuestId = "Sea3_00_Q1", TierIndex = 1, Title = "Sea-3 Saint & Angel Breadcrumb", Category = "Breadcrumb", RequiredLevel = 3250, TargetNPCIds = { "Waypoint" }, RequiredKills = 1, RewardVerits = 65000, RewardTarots = 0, RewardEXP = 45000, ReagentRewards = {}, CompassTargetTag = "NextIsland_S3" },
			{ QuestId = "Sea3_00_Q2", TierIndex = 2, Title = "Astral Inquisitor Fleet Sweep", Category = "NavalSweep", RequiredLevel = 3250, TargetNPCIds = { "Astral Inquisitor Ship" }, RequiredKills = 2, RewardVerits = 350000, RewardTarots = 260, RewardEXP = 240000, ReagentRewards = { { ReagentId = "AstralAmbrosia_S3", MinCount = 2, MaxCount = 2, DropChance = 1.0 } }, CompassTargetTag = "OpenSea_S3_Corsair" },
			{ QuestId = "Sea3_00_Q3", TierIndex = 3, Title = "Void-Galleon Sovereign Captain", Category = "NavalSweep", RequiredLevel = 3600, TargetNPCIds = { "Void-Galleon Sovereign" }, RequiredKills = 1, RewardVerits = 520000, RewardTarots = 430, RewardEXP = 360000, ReagentRewards = { { ReagentId = charId("Umbral", 2), MinCount = 1, MaxCount = 1, DropChance = 0.75 } }, CompassTargetTag = "OpenSea_S3_Ghost" },
			{ QuestId = "Sea3_00_Q4", TierIndex = 4, Title = "Astral Cataclysm Dispatch", Category = "PhenomenonUrgent", RequiredLevel = 3250, TargetNPCIds = { "Active Sea-3 Phenomenon" }, RequiredKills = 1, RewardVerits = 120000, RewardTarots = 140, RewardEXP = 90000, ReagentRewards = {}, CompassTargetTag = "ActivePhenom_S3" },
		},
	},
	mkProgIsland({ id = "Sea3_01", sea = 3, name = "Ruins of the Dusk Colossus's Court", npcId = "npc_derrick", npcName = "Elder Watchman Derrick", role = "SILVER-COURT WATCHMAN", pier = "Silver-Gate Landing", hex = "#C8D0DC", family = "Bulwark", grade = 3, lvs = { 3250, 3278, 3306, 3334 }, mobs = { "Silver-Court Guards", "Dawn-Lance Watchmen", "Giant-Armor Sentinels", "Twilight Paladins" }, kills = { 8, 9, 9, 10 }, verits = { 250000, 315000, 385000, 460000 }, mobTarots = { 0, 0, 50, 110 }, bossLv = 3360, bossName = "General Colin", bossV = 860000, bossT = 1850 }),
	mkProgIsland({ id = "Sea3_02", sea = 3, name = "Progenitor's Dragon-Crucible", npcId = "npc_ignis", npcName = "Scale-Chronicler Ignis", role = "CRUCIBLE CHRONICLER", pier = "Obsidian Scale Pier", hex = "#D49E48", family = "Psionic", grade = 3, lvs = { 3365, 3394, 3422, 3450 }, mobs = { "Mind-Guard Initiates", "Scale-Rifle Scholars", "Draconic Templars", "Progenitor Oracles" }, kills = { 8, 9, 9, 10 }, verits = { 268000, 337000, 412000, 492000 }, mobTarots = { 0, 0, 55, 120 }, bossLv = 3475, bossName = "Elder Sage Ari", bossV = 920000, bossT = 2050 }),
	mkProgIsland({ id = "Sea3_03", sea = 3, name = "Maelstrom of Eternal Lightning", npcId = "npc_zephyrus", npcName = "Storm-Tribune Zephyrus", role = "SUPERCELL TRIBUNE", pier = "Fulmination Quay", hex = "#4EA8DE", family = "Cataclysm", grade = 2, lvs = { 3480, 3508, 3536, 3565 }, mobs = { "Supercell Lancers", "Volt-Carbines", "Storm-Wing Zealots", "Tyrant Prelates" }, kills = { 8, 9, 10, 10 }, verits = { 286000, 360000, 439000, 524000 }, mobTarots = { 0, 0, 60, 130 }, bossLv = 3590, bossName = "Calamity Angel Tyr", bossV = 980000, bossT = 2280 }),
	mkProgIsland({ id = "Sea3_04", sea = 3, name = "Delta of the Pale River Styx", npcId = "npc_charon_vail", npcName = "Ferry-Master Charon-Vail", role = "STYX FERRY-MASTER", pier = "Bone-Oar Jetty", hex = "#6AB8A4", family = "Umbral", grade = 2, lvs = { 3595, 3624, 3652, 3680 }, mobs = { "Styx Gatekeepers", "Soul-Shot Briarmen", "Death-Flame Consuls", "Underworld Judges" }, kills = { 8, 9, 10, 10 }, verits = { 305000, 384000, 468000, 558000 }, mobTarots = { 0, 0, 65, 145 }, bossLv = 3705, bossName = "Pale Warden Grant (Awakened)", bossV = 1045000, bossT = 2520 }),
	mkProgIsland({ id = "Sea3_05", sea = 3, name = "Quicksilver Silver Loop Atoll", npcId = "npc_moira", npcName = "Oracle-Scribe Moira", role = "SILVER LOOP SCRIBE", pier = "Mercury Ring Pier", hex = "#D8DCE2", family = "Trickster", grade = 2, lvs = { 3710, 3738, 3766, 3795 }, mobs = { "Probability Guards", "Silver-Die Snipers", "Cycle-Blade Acolytes", "Wheel-Of-Fate Priests" }, kills = { 8, 9, 10, 10 }, verits = { 325000, 409000, 498000, 594000 }, mobTarots = { 0, 0, 70, 160 }, bossLv = 3820, bossName = "Silver Fate Herald", bossV = 1110000, bossT = 2780 }),
	mkProgIsland({ id = "Sea3_06", sea = 3, name = "Eighth-Pit Obsidian Abyss", npcId = "npc_malakor", npcName = "Abyss-Warden Malakor", role = "EIGHTH-PIT WARDEN", pier = "Obsidian Rim Pier", hex = "#9448B8", family = "SanguineVerdant", grade = 2, lvs = { 3825, 3854, 3882, 3910 }, mobs = { "Hadal Chain-Guards", "Brimstone Marksmen", "Abyssal Butchers", "Dark-Throne Nobles" }, kills = { 9, 9, 10, 10 }, verits = { 346000, 435000, 530000, 632000 }, mobTarots = { 0, 0, 75, 175 }, bossLv = 3935, bossName = "Deep-Pit Lord", bossV = 1180000, bossT = 3060 }),
	mkProgIsland({ id = "Sea3_07", sea = 3, name = "Scarlet Brood-Moon Cathedral", npcId = "npc_valerius", npcName = "Sanguine Justiciar Valerius", role = "BROOD-MOON JUSTICIAR", pier = "Scarlet Belfry Dock", hex = "#D83864", family = "SanguineVerdant", grade = 2, lvs = { 3940, 3970, 4000, 4030 }, mobs = { "Scarlet Earls", "Crimson-Shard Gunners", "Blood-Moon Duelists", "Velvet-Chalice Saints" }, kills = { 9, 9, 10, 11 }, verits = { 368000, 462000, 563000, 671000 }, mobTarots = { 0, 0, 82, 190 }, bossLv = 4055, bossName = "Crimson Envoy Rina", bossV = 1250000, bossT = 3360 }),
	mkProgIsland({ id = "Sea3_08", sea = 3, name = "Orbital Dyson-Forge of Emperor", npcId = "npc_bernhardt", npcName = "Chief Mechanist Bernhardt", role = "DYSON-FORGE MECHANIST", pier = "Orbital Brass Ring", hex = "#D4A448", family = "Bulwark", grade = 2, lvs = { 4060, 4090, 4120, 4150 }, mobs = { "Steam-Mecha Guards", "Rail-Brass Gunners", "Turbine Knights", "Imperial Engineers" }, kills = { 9, 9, 10, 11 }, verits = { 390000, 490000, 597000, 711000 }, mobTarots = { 0, 0, 90, 205 }, bossLv = 4175, bossName = "Starlight Emperor", bossV = 1325000, bossT = 3700 }),
	mkProgIsland({ id = "Sea3_09", sea = 3, name = "Silent Night Velvet Cloister", npcId = "npc_noctis", npcName = "Nocturne Prior Noctis", role = "CLOISTER PRIOR", pier = "Starless Veil Pier", hex = "#8E44A8", family = "Umbral", grade = 1, lvs = { 4180, 4210, 4240, 4270 }, mobs = { "Concealment Monks", "Nocturne Crossbows", "Velvet-Scythe Sisters", "Midnight Saints" }, kills = { 9, 10, 10, 11 }, verits = { 414000, 519000, 632000, 752000 }, mobTarots = { 0, 0, 98, 220 }, bossLv = 4295, bossName = "Matriarch Sera", bossV = 1400000, bossT = 4080 }),
	mkProgIsland({ id = "Sea3_10", sea = 3, name = "Red-Sky Armageddon Caldera", npcId = "npc_hector", npcName = "Banner-Lord Hector", role = "CALDERA BANNER-LORD", pier = "Iron-Banner Quay", hex = "#D42C38", family = "Bulwark", grade = 1, lvs = { 4300, 4330, 4360, 4390 }, mobs = { "Conqueror Vanguard", "Siege-Flare Gunners", "Red-Iron Centurions", "Armageddon Marshals" }, kills = { 9, 10, 10, 11 }, verits = { 438000, 549000, 668000, 794000 }, mobTarots = { 0, 0, 105, 235 }, bossLv = 4415, bossName = "Red-Angel Red Marshal Vanguard", bossV = 1480000, bossT = 4500 }),
	mkProgIsland({ id = "Sea3_11", sea = 3, name = "Mirror Peaks Misty Summit", npcId = "npc_old_peaks_shade", npcName = "Fog-Envoy Old Peaks-Shade", role = "MIRROR PEAKS ENVOY", pier = "Silver-Mist Ridge Quay", hex = "#B4A8D8", family = "Trickster", grade = 1, lvs = { 4420, 4448, 4476, 4505 }, mobs = { "Bizarro-Knight Guards", "Fog-Mirage Snipers", "Spirit-Thread Adepts", "Ancient Scholars" }, kills = { 9, 10, 11, 11 }, verits = { 464000, 580000, 704000, 837000 }, mobTarots = { 0, 0, 112, 248 }, bossLv = 4530, bossName = "Keeper of Mist", bossV = 1560000, bossT = 5000 }),
	mkProgIsland({
		id = "Sea3_12", sea = 3, name = "The Astral Firmament Throne", npcId = "npc_metatron", npcName = "Supreme Arbiter Metatron", role = "FIRMAMENT ARBITER", pier = "Astral Crown Gate", hex = "#D8B852", family = "Psionic", grade = 1,
		lvs = { 4535, 4564, 4592, 4620 }, mobs = { "Star-Warden Halberdiers", "Firmament Arquebuses", "Throne Arbiters", "Astral Archangels" }, kills = { 9, 10, 11, 12 }, verits = { 490000, 610000, 740000, 880000 }, mobTarots = { 0, 0, 120, 260 },
		bossLv = 4645, bossName = "Star Key Warden", bossV = 1650000, bossT = 5500,
		extraBosses = {
			{ suffix = "XIIA", lv = 4645, name = "Star Key Warden", v = 1650000, t = 5500, family = "Trickster", grade = 1 },
			{ suffix = "XIIB", lv = 4645, name = "Sun Herald Solon", v = 1650000, t = 5500, family = "Cataclysm", grade = 1 },
			{ suffix = "XIIC", lv = 4645, name = "All-Seeing Brass Sage", v = 1650000, t = 5500, family = "Psionic", grade = 1 },
		},
	}),

	-- 4 Third-Sea Vaulted Cataclysm Phenomena (Sea3_P1..P4)
	mkPhenom("Sea3_P1", 3, "Astral Caravan Bazaar", "npc_cassiopeia", "Grand Factor Cassiopeia", "CARAVAN FACTOR", "Nebula Market Dock", "#D8C068", "Psionic", 1, "Astral Manifest Run", 1, 180000, 550, "Arch-Relic Appraisal", 260000, 800, true),
	mkPhenom("Sea3_P2", 3, "Storm Sea Rupture", "npc_uriel", "Seal-Bearer Uriel", "RUPTURE SEAL-BEARER", "Rift-Wall Platform", "#9D4EDD", "Umbral", 2, "Rupture Shade-Sentinels", 10, 420000, 750, "Chaos-Seal Warden Boss", 680000, 1100, false),
	mkPhenom("Sea3_P3", 3, "Fallen Star-Key Crater", "npc_astrophel", "Key-Warden Astrophel", "CRATER KEY-WARDEN", "Star-Glass Rim", "#4EA8DE", "Trickster", 1, "Star-Key Crusaders", 10, 480000, 800, "Star-Key Archon Boss", 760000, 1150, false),
	mkPhenom("Sea3_P4", 3, "Temple of the Astral Eclipse", "npc_solon", "Eclipse Hierophant Solon", "ECLIPSE HIEROPHANT", "Eclipse Threshold", "#FFD166", "Cataclysm", 1, "Eclipse Choir-Guards", 12, 550000, 850, "Astral Eclipse Sovereign", 880000, 1250, false),
}

QuestGiverAtlas.ALL = ALL
QuestGiverAtlas.BY_ISLAND_ID = {} :: { [string]: any }
QuestGiverAtlas.QUESTS_BY_ID = {} :: { [string]: { entry: any, quest: any } }

QuestGiverAtlas.FIRST_SEA_INDEX_TO_ID = {
	[0] = "Sea1_00",
	[1] = "Sea1_01", [2] = "Sea1_02", [3] = "Sea1_03", [4] = "Sea1_04", [5] = "Sea1_05",
	[6] = "Sea1_06", [7] = "Sea1_07", [8] = "Sea1_08", [9] = "Sea1_09", [10] = "Sea1_10",
	[11] = "Sea1_11", [12] = "Sea1_12", [13] = "Sea1_13", [14] = "Sea1_14", [15] = "Sea1_15",
	[16] = "Sea1_16", [17] = "Sea1_17", [18] = "Sea1_18", [19] = "Sea1_19", [20] = "Sea1_20",
	[21] = "Sea1_P1", [22] = "Sea1_P2", [23] = "Sea1_P3", [24] = "Sea1_P4", [25] = "Sea1_P5", [26] = "Sea1_P6",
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

function QuestGiverAtlas.getByIslandId(islandId: string): any?
	return QuestGiverAtlas.BY_ISLAND_ID[islandId]
end

function QuestGiverAtlas.getByFirstSeaIndex(idx: number): any?
	local id = QuestGiverAtlas.FIRST_SEA_INDEX_TO_ID[math.floor(idx)]
	return if id then QuestGiverAtlas.BY_ISLAND_ID[id] else nil
end

function QuestGiverAtlas.getQuestById(questId: string): (any?, any?)
	local rec = QuestGiverAtlas.QUESTS_BY_ID[questId]
	if rec then
		return rec.entry, rec.quest
	end
	return nil, nil
end

function QuestGiverAtlas.getRecommendedQuest(islandId: string, playerLevel: number): any?
	local entry = QuestGiverAtlas.BY_ISLAND_ID[islandId]
	if not entry or #entry.Quests == 0 then
		return nil
	end
	local best = entry.Quests[1]
	for _, q in ipairs(entry.Quests) do
		if playerLevel >= q.RequiredLevel and q.RequiredLevel >= best.RequiredLevel then
			best = q
		end
	end
	return best
end

function QuestGiverAtlas.assertEveryIslandAcrossAllSeasHasQuestGiver(): (boolean, string)
	local counts = { [1] = 0, [2] = 0, [3] = 0 }
	local totalQuests = 0
	for _, entry in ipairs(ALL) do
		local sea = entry.SeaId
		if sea ~= 1 and sea ~= 2 and sea ~= 3 then
			return false, "Invalid SeaId on " .. tostring(entry.IslandId)
		end
		counts[sea] += 1
		if not entry.Quests or #entry.Quests < 2 then
			return false, string.format("%s has fewer than 2 quests", tostring(entry.IslandId))
		end
		totalQuests += #entry.Quests
		if entry.CharacteristicGrade ~= nil then
			local minGrade = if sea == 1 then 7 elseif sea == 2 then 4 else 1
			if entry.CharacteristicGrade < minGrade or entry.CharacteristicGrade > 8 then
				return false, string.format("%s grade %d violates Sea %d ceiling >= %d", entry.IslandId, entry.CharacteristicGrade, sea, minGrade)
			end
		end
	end
	if #ALL ~= 63 then
		return false, string.format("Expected 63 islands, got %d", #ALL)
	end
	if counts[1] ~= 27 or counts[2] ~= 19 or counts[3] ~= 17 then
		return false, string.format("Unexpected sea counts: S1=%d S2=%d S3=%d", counts[1], counts[2], counts[3])
	end
	if totalQuests < 270 then
		return false, string.format("Expected >=270 quests across 63 islands, got %d", totalQuests)
	end
	return true, string.format("63 islands OK (S1=%d, S2=%d, S3=%d, totalQuests=%d)", counts[1], counts[2], counts[3], totalQuests)
end

return QuestGiverAtlas
