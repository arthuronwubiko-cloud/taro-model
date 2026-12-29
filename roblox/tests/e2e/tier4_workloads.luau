--!nonstrict
-- Tier 4: Requirement-Driven Opaque-Box Realistic End-to-End Player Workloads
-- 16 distinct multi-step full end-to-end journeys spanning server, shared, and client layers.

local rootEnv = getfenv(0)
local MockEnv = rootEnv.MockEnv
local E2E = rootEnv.E2E
local DT = MockEnv.getDatatypes()
local PROJ = rootEnv.__E2E_PROJECT_JSON or {}
local MANIFEST = rootEnv.__E2E_FILE_MANIFEST or {}
local COMPILE = rootEnv.__E2E_COMPILE_CHECK or {}
local SCAN = rootEnv.__E2E_STATIC_SCAN or {}

E2E.resetSuite(4, "Tier 4 — End-to-End Player Workloads")

local W_AREA = "End-to-End Player Workloads"

E2E.test("T4_W01", W_AREA, "F29,F30,F31,F32,F33,F34", function()
	-- Journey 1: Fresh Lv 1 First-Join — WorldBuilder builds 21/21 islands + 6 phenomena -> BootScreen 0..100% -> Smart CTA Enter -> Dock spawn + FirstJoinFocus!
	E2E.assertTrue(MANIFEST["src/replicatedFirst/BootScreen.client.luau"] == true, "BootScreen.client.luau not yet implemented")
	MockEnv.reset({ isServer = true, isClient = true })
	local Remotes = MockEnv.requireModule("shared/Remotes")
	Remotes.getFolder()
	local ws = MockEnv.getService("Workspace")
	local lp = MockEnv.getService("Players").LocalPlayer

	-- Start client boot screen & HUD + onboarding listener
	MockEnv.setViewport(1920, 1080, nil, DT.Enum.PreferredInput.KeyboardAndMouse, false)
	MockEnv.setRunContext(false, true, true)
	MockEnv.runScript("replicatedFirst/BootScreen")
	local Hud = MockEnv.requireModule("client/HudAndMenus")
	local QUI = MockEnv.requireModule("client/QuestAndApothecaryUI")
	Hud.init()
	local firstJoinCompassCount = 0
	QUI.bindCallbacks(function() end, function() firstJoinCompassCount += 1 end, function() end)

	-- Boot server Main (builds all 21 islands + 6 phenomena, loads Lv 1 player)
	MockEnv.setRunContext(true, true, true)
	MockEnv.runScript("server/Main")
	for _ = 1, 10 do
		MockEnv.stepTime(0.1)
	end

	E2E.assertEq(ws:GetAttribute("WorldIslandsBuilt"), 21, "All 21 islands must finish building")
	E2E.assertEq(ws:GetAttribute("WorldReady"), true, "WorldReady must be true")
	E2E.assertEq(MockEnv.getService("Lighting").FogEnd, 18000, "Horizon FogEnd must be 18000")
	E2E.assertEq(lp:GetAttribute("BootScreenActive"), true, "BootScreen must stay active until Enter clicked")
	E2E.assertEq(firstJoinCompassCount, 0, "FirstJoinFocus onCompassTarget must remain buffered until player enters")
	E2E.assertNil(ws:FindFirstChild("OnboardingBeamStart"), "OnboardingBeamStart must stay buffered while BootScreenActive == true")

	local bootGui = nil
	for _, c in ipairs(lp.PlayerGui:GetChildren()) do
		if c.ClassName == "ScreenGui" and c.Name ~= "TarosHud" and c.Name ~= "NavalHelmHud" and c.Name ~= "TarosTitleBannerGui" then
			bootGui = c
			break
		end
	end
	E2E.assertNotNil(bootGui, "BootScreen ScreenGui missing")
	local enterBtn = E2E.findButtonByText(bootGui, "ENTER", true)
	E2E.assertNotNil(enterBtn, "Smart CTA Enter button missing")
	MockEnv.clickButton(enterBtn)
	for _ = 1, 5 do
		MockEnv.stepTime(0.1)
	end

	E2E.assertEq(lp:GetAttribute("BootScreenActive"), false, "BootScreenActive must clear after Enter")
	E2E.assertEq(ws.CurrentCamera.CameraType, DT.Enum.CameraType.Custom, "Orbiting camera must hand back to Custom")
	E2E.assertTrue(lp.PlayerGui:FindFirstChild("TarosHud").Enabled == true, "TarosHud must enable after Enter")
	E2E.assertGte(firstJoinCompassCount, 1, "Buffered FirstJoinFocus must invoke onCompassTarget right after BootScreen closes")
	E2E.assertNotNil(ws:FindFirstChild("OnboardingBeamStart"), "Buffered FirstJoinFocus must spawn OnboardingBeamStart after BootScreen closes")
end)

E2E.test("T4_W02", W_AREA, "F31,F06,F29,F30", function()
	-- Journey 2: Island Exploration, lastIslandId Persistence & Rejoin Smart Spawn Routing
	E2E.bootFullServer()
	local PDS = MockEnv.requireModule("server/PlayerDataService")
	local Islands = MockEnv.requireModule("shared/Islands")
	local Remotes = MockEnv.requireModule("shared/Remotes")
	local bootEv = Remotes.getFolder():FindFirstChild("BootAction")
	E2E.assertNotNil(bootEv, "BootAction remote missing")
	local lp = MockEnv.getService("Players").LocalPlayer

	-- Enter world -> explore #3 Smog Foundry -> #8 Aegis Bastion
	bootEv:FireServer({ action = "EnterWorld", fastMode = false })
	local socEv = Remotes.getEvent("SocialCodexAction")
	socEv:FireServer({ action = "RecordIslandDiscovery", islandId = "iron_foundry" })
	socEv:FireServer({ action = "RecordIslandDiscovery", islandId = "stonewall_fort" })
	E2E.assertEq(PDS.getSession(lp).profile.lastIslandId, "stonewall_fort")

	-- Disconnect (save) & rejoin
	PDS.savePlayer(lp, true)
	PDS.unloadPlayer(lp)
	PDS.loadPlayer(lp)
	E2E.assertEq(PDS.getSession(lp).profile.lastIslandId, "stonewall_fort")
	E2E.assertEq(lp:GetAttribute("LastIslandId"), "stonewall_fort")

	-- Click Enter on rejoin -> spawns at #8 Aegis Bastion dock or home spawn anchor
	bootEv:FireServer({ action = "EnterWorld", fastMode = false })
	local isl8 = Islands.getById("stonewall_fort")
	local pos = lp.Character.HumanoidRootPart.Position
	local distToDock = (pos - Islands.getDockPosition(isl8)).Magnitude
	local distToHomeSpawn = (pos - Islands.getHomeSpawnPosition(isl8)).Magnitude
	E2E.assertLte(math.min(distToDock, distToHomeSpawn), 45, "Rejoin Enter must spawn at #8 Aegis Bastion dock or home spawn anchor (<= 45 studs)")
end)

E2E.test("T4_W03", W_AREA, "F31,F25,F29,F30", function()
	-- Journey 3: Sea 2 Production TeleportAsync + Sea 3 Studio Fallback Boot Routing
	E2E.bootFullServer()
	local ws = MockEnv.getService("Workspace")
	local PDS = MockEnv.requireModule("server/PlayerDataService")
	local Remotes = MockEnv.requireModule("shared/Remotes")
	local bootEv = Remotes.getFolder():FindFirstChild("BootAction")
	E2E.assertNotNil(bootEv, "BootAction remote missing")
	local lp = MockEnv.getService("Players").LocalPlayer
	local sess = PDS.getSession(lp)

	-- Part A: Sea 2 with live Sea2PlaceId > 0 -> TeleportAsync + transitTicketId
	ws:SetAttribute("Sea2PlaceId", 99002)
	sess.profile.currentSeaId = 2
	bootEv:FireServer({ action = "EnterWorld" })
	E2E.assertEq(#MockEnv.get().teleportLog, 1, "Live Sea 2 PlaceId must route via TeleportAsync")
	E2E.assertEq(MockEnv.get().teleportLog[1].placeId, 99002)
	E2E.assertNotNil(MockEnv.get().teleportLog[1].teleportData.transitTicketId)

	-- Part B: Sea 3 in Studio (Sea3PlaceId == 0) -> smooth First-Sea spawn + Sea 3 fallback banner
	E2E.bootFullServer()
	local PDS2 = MockEnv.requireModule("server/PlayerDataService")
	local Remotes2 = MockEnv.requireModule("shared/Remotes")
	local lp2 = MockEnv.getService("Players").LocalPlayer
	local sess2 = PDS2.getSession(lp2)
	sess2.profile.currentSeaId = 3
	sess2.profile.lastIslandId = "seagull_lighthouse"
	MockEnv.clearRemoteLogs()
	Remotes2.getEvent("BootAction"):FireServer({ action = "EnterWorld" })
	E2E.assertEq(#MockEnv.get().teleportLog, 0, "Studio Sea3PlaceId==0 must not teleport")
	local replies = MockEnv.getRemoteLogs("BootAction", "S2C")
	E2E.assertGte(#replies, 1)
	E2E.assertEq(replies[1].args[1].studioFallbackSeaId, 3)
	E2E.assertEq(replies[1].args[1].islandId, "seagull_lighthouse")
end)

E2E.test("T4_W04", W_AREA, "F23,F24,F28,GUARDRAIL", function()
	-- Journey 4: Mortal -> Quest -> Level Up (+9 pts) -> Grade-8 Boss -> Brew/Drink Seq 8 -> Repeat Boss (Anti-Duplicate Cache)
	MockEnv.reset({ isServer = true, isClient = false })
	MockEnv.requireModule("shared/Remotes").getFolder()
	local PDS = MockEnv.requireModule("server/PlayerDataService")
	local QS = MockEnv.requireModule("server/QuestService")
	local EnemyAI = MockEnv.requireModule("server/EnemyAIServer")
	local PDR = MockEnv.requireModule("server/PotionDropResolver")
	local Alchemy = MockEnv.requireModule("server/PotionAlchemyService")
	QS.init()

	local lp = MockEnv.getService("Players").LocalPlayer
	PDS.loadPlayer(lp)
	local sess = PDS.getSession(lp)

	-- Lv 1 cannot accept #1 Boss quest, CAN accept #1 Mob quest
	QS.handleAction(lp, { action = "Accept", islandIndex = 1, kind = "Boss" }, function() return true end)
	E2E.assertNil(sess.profile.activeQuest, "Lv 1 must be blocked from Boss quest")
	QS.handleAction(lp, { action = "Accept", islandIndex = 1, kind = "Mob" }, function() return true end)
	E2E.assertNotNil(sess.profile.activeQuest)

	local targetCount = sess.profile.activeQuest.target or 6
	for i = 1, targetCount do
		local mob = E2E.spawnEnemyHelper(1, false, DT.Vector3.new(20 + i * 2, 5, 0))
		EnemyAI.damageEnemy(mob, lp, mob.maxHp + 500, "melee:combat", true)
	end
	E2E.assertNil(sess.profile.activeQuest, "Mob quest must auto-complete")

	-- Awaken Seer of Fog at Seq 9 -> kill Grade-8 Boss -> receive Seq 8 full potion -> drink -> Seq 8
	local PR = MockEnv.requireModule("shared/PotionRegistry")
	local recipe = PR.getRecipe(8)
	sess.profile.activePathwayId = "seer_of_fog"
	sess.profile.pathwayRank = 9
	sess.profile.rank7MasteryPct = 100
	sess.profile.masteryArchive["pathway:seer_of_fog"] = math.max(60, (recipe and recipe.masteryReq) or 60)
	local d1 = PDR.resolveHumanoidKillDrops(lp, 1, true, 1.0, nil, function() return 0.001 end)
	E2E.assertNotNil(d1.fullPotionKey, "Mortal/Seq 9 must loot Seq 8 potion")
	MockEnv.advanceClock(16.0)
	sess.combatTagUntil = 0
	E2E.assertTrue(Alchemy.drinkPotion(lp))
	E2E.assertEq(sess.profile.pathwayRank, 8)

	-- Kill Grade-8 Boss again as Seq 8 -> MUST award Distilled Arcana Cache (NO duplicate Seq 8 potion!)
	local tBefore = sess.profile.tarots
	local d2 = PDR.resolveHumanoidKillDrops(lp, 1, true, 1.0, nil, function() return 0.001 end)
	E2E.assertNil(d2.fullPotionKey, "Seq 8 must NOT loot duplicate Seq 8 potion")
	E2E.assertTrue(d2.cacheAwarded == true)
	E2E.assertTrue(sess.profile.tarots > tBefore)
end)

E2E.test("T4_W05", W_AREA, "F16,F17,F18,F19,F28", function()
	-- Journey 5: Full Two-Player Combat Match (M1 1.12/1.24/1.36, 0.28s Parry, [B] Block, 1.75s Power Bomb, Instinct 3->7, LagComp >0.22s reject)
	E2E.bootFullServer()
	local PDS = MockEnv.requireModule("server/PlayerDataService")
	local LagComp = MockEnv.requireModule("server/LagCompService")
	local Remotes = MockEnv.requireModule("shared/Remotes")
	local p1 = MockEnv.getService("Players").LocalPlayer
	local p2 = MockEnv.createPlayer(4005, "DuelistTwo", { position = DT.Vector3.new(2200, 10, 2200), fireAdded = true })
	p1.Character:PivotTo(DT.CFrame.new(2200, 10, 2203))
	p2.Character:PivotTo(DT.CFrame.new(2200, 10, 2200))
	local s1, s2 = PDS.getSession(p1), PDS.getSession(p2)
	s1.profile.stats.Melee = 120
	s2.profile.foresightUnlocked = true
	s2.profile.equippedAccessoryId = "acc_brass_eye"
	s2.profile.activeRelicId = "relic_khamsin_hourglass"
	PDS.applyDerivedStats(p2, false)
	s2.hp = 50000; s2.maxHp = 50000
	p2.Character.Humanoid.MaxHealth = 50000; p2.Character.Humanoid.Health = 50000
	p1.Character.Humanoid.MaxHealth = 50000; p1.Character.Humanoid.Health = 50000

	-- Phase 1: Escalating M1 steps 1..4 on a PvE dummy nearby (deterministic RNG, zero crit flake)
	local mob = E2E.spawnEnemyHelper(1, false, DT.Vector3.new(2200, 10, 2206))
	mob.humanoid.MaxHealth = 50000; mob.humanoid.Health = 50000
	local d = {}
	MockEnv.setFixedRandom(0.99)
	local okM1, errM1 = pcall(function()
		for step = 1, 4 do
			local b = mob.humanoid.Health
			Remotes.getEvent("CombatAction"):FireServer({ action = "Melee" })
			d[step] = b - mob.humanoid.Health
			MockEnv.advanceClock(0.38)
		end
	end)
	MockEnv.setFixedRandom(nil)
	if not okM1 then error(errM1) end
	local hit123Ok = d[2] > d[1] and d[3] > d[2]
	local hit4Ok = d[4] > d[3] or (d[4] > 0 and d[4] <= d[3] * 0.45) -- Q11: Tier-3/4 reactive F-Guard after 3 light M1s (0.25x)
	E2E.assertTrue(hit123Ok and hit4Ok, string.format("M1 steps 1-3 must scale 1.0/1.12/1.24 & step 4 unblocked 1.36x or Q11 F-Guard 0.25x (got %.1f/%.1f/%.1f/%.1f)", d[1] or -1, d[2] or -1, d[3] or -1, d[4] or -1))

	-- Phase 2: 5th-hit Power Bomb inflicts 1.75s BUFFERED_STUN_SEC on p2
	local t0 = MockEnv.get().virtualClock
	Remotes.getEvent("CombatAction"):FireServer({ action = "Melee", targetPos = DT.Vector3.new(2200, 10, 2200) })
	E2E.assertGte((s2.stunUntil or 0) - t0, 1.65, "Power Bomb must apply 1.75s buffered stun")
	MockEnv.advanceClock(2.5)

	-- Phase 3: Instinct 3 -> 7 Dodges via EquipmentStatAggregator + ToggleInstinct
	MockEnv.clearRemoteLogs()
	PDS.syncClient(p2)
	local p2Syncs = MockEnv.getRemoteLogs("StateSync", "S2C")
	E2E.assertGte(#p2Syncs, 1, "syncClient(p2) must emit StateSync")
	E2E.assertEq(p2Syncs[#p2Syncs].args[1].maxForesightDodges, 7, "Base 3 + Herabergen(+3) + Khamsin(+1) must sync maxForesightDodges == 7")
	s2.foresightDodges = 7
	MockEnv.setLocalPlayer(p2)
	Remotes.getEvent("CombatAction"):FireServer({ action = "ToggleInstinct" })
	E2E.assertTrue(s2.foresightActive == true, "ToggleInstinct must activate Instinct on p2")
	MockEnv.setLocalPlayer(p1)
	local hp0 = p2.Character.Humanoid.Health
	Remotes.getEvent("CombatAction"):FireServer({ action = "Melee", targetPos = DT.Vector3.new(2200, 10, 2200) })
	E2E.assertEq(p2.Character.Humanoid.Health, hp0, "Active Instinct must dodge incoming Melee hit with 0 damage")
	E2E.assertEq(s2.foresightDodges, 6, "Active Instinct dodge must decrement foresightDodges from 7 to 6")
	MockEnv.setLocalPlayer(p2)
	Remotes.getEvent("CombatAction"):FireServer({ action = "ToggleInstinct" })
	E2E.assertFalse(s2.foresightActive == true, "Second ToggleInstinct must disable Instinct before Parry phase")

	-- Phase 4: 0.28s Parry window at +0.26s reflects damage & increments parriesLanded
	MockEnv.advanceClock(1.5)
	MockEnv.setLocalPlayer(p2)
	Remotes.getEvent("CombatAction"):FireServer({ action = "Parry" })
	MockEnv.advanceClock(0.26)
	local p1Hp0 = p1.Character.Humanoid.Health
	MockEnv.setLocalPlayer(p1)
	Remotes.getEvent("CombatAction"):FireServer({ action = "Melee", targetPos = DT.Vector3.new(2200, 10, 2200) })
	E2E.assertTrue(p1.Character.Humanoid.Health < p1Hp0, "0.28s Parry at +0.26s must reflect damage back to attacker")
	E2E.assertEq(s2.profile.parriesLanded, 1, "Successful Parry must increment parriesLanded to 1")

	-- Phase 5: [B] HoldBlock mitigates damage & absorbs posture
	MockEnv.advanceClock(2.5)
	MockEnv.setLocalPlayer(p2)
	Remotes.getEvent("CombatAction"):FireServer({ action = "BlockStart" })
	E2E.assertEq(p2:GetAttribute("IsBlocking"), true, "BlockStart must set IsBlocking = true on p2")
	s2.posture = 0
	local p2HpBeforeBlock = p2.Character.Humanoid.Health
	MockEnv.setLocalPlayer(p1)
	Remotes.getEvent("CombatAction"):FireServer({ action = "Melee", targetPos = DT.Vector3.new(2200, 10, 2200) })
	E2E.assertTrue((s2.posture or 0) > 0, "Blocked Melee hit must build posture on defender")
	E2E.assertTrue(p2.Character.Humanoid.Health < p2HpBeforeBlock, "Blocked Melee hit must still deal reduced chip damage")
	MockEnv.setLocalPlayer(p2)
	Remotes.getEvent("CombatAction"):FireServer({ action = "BlockStop" })
	E2E.assertEq(p2:GetAttribute("IsBlocking"), false, "BlockStop must clear IsBlocking on p2")

	-- Phase 6: LagComp spoof rejection (>0.22s) vs valid rewind (0.18s)
	MockEnv.setLocalPlayer(p1)
	MockEnv.advanceClock(2.0)
	for _ = 1, 10 do MockEnv.stepHeartbeat(1 / 60) end
	p2.Character:PivotTo(DT.CFrame.new(2212, 10, 2200))
	MockEnv.stepHeartbeat(1 / 60)
	p1._networkPing = 0.50 -- 0.25s > 0.22s spoof!
	E2E.assertFalse(LagComp.validateHitSphere(p1, p2, DT.Vector3.new(2200, 10, 2200), 4), "Spoofed 0.25s ping must reject")
	p1._networkPing = 0.36 -- 0.18s valid
	E2E.assertTrue(LagComp.validateHitSphere(p1, p2, DT.Vector3.new(2200, 10, 2200), 4), "Valid 0.18s ping must accept")
end)

E2E.test("T4_W06", W_AREA, "F20,F21,F22,F28", function()
	-- Journey 6: Movement Unlocks (Geppo + Flash-Step), DataStore Persistence, Grapple Mastery 1->15 & #3 Blacksmith +3 (Mastery 150)
	E2E.bootFullServer()
	local PDS = MockEnv.requireModule("server/PlayerDataService")
	local Islands = MockEnv.requireModule("shared/Islands")
	local Remotes = MockEnv.requireModule("shared/Remotes")
	local lp = MockEnv.getService("Players").LocalPlayer
	local sess = PDS.getSession(lp)

	-- Start locked
	E2E.assertEq(sess.profile.airJumpUnlocked, false)
	E2E.assertEq(sess.profile.flashStepUnlocked, false)

	-- Unlock Geppo at #2 (10k V|) & Flash-Step at #3 (100k V|)
	sess.profile.verits = 500000
	sess.profile.tarots = 500
	local isl2 = Islands.getByIndex(2)
	lp.Character:PivotTo(DT.CFrame.new(isl2.center.X, isl2.center.Y + 4, isl2.center.Z))
	Remotes.getEvent("PathwayAction"):FireServer({ action = "LearnAirStep" })
	local isl3 = Islands.getByIndex(3)
	lp.Character:PivotTo(DT.CFrame.new(isl3.center.X, isl3.center.Y + 4, isl3.center.Z))
	Remotes.getEvent("FeatureAction"):FireServer({ action = "LearnFlashStep" })
	E2E.assertTrue(sess.profile.airJumpUnlocked and sess.profile.flashStepUnlocked)

	-- Equip Grapple -> SkySlam blocked at 14, succeeds at 15 -> Temper Grapple +3 at Mastery 150
	sess.profile.ownedGrapple = true
	sess.profile.equippedWeapon = "harbor_grapple"
	sess.profile.masteryArchive["weapon:harbor_grapple"] = 14
	sess.energy = 200
	MockEnv.clearRemoteLogs()
	Remotes.getEvent("GrappleCast"):FireServer({ action = "SkySlam", targetPos = lp.Character.HumanoidRootPart.Position + DT.Vector3.new(20, 0, 0) })
	E2E.assertEq(#MockEnv.getRemoteLogs("GrappleSync", "S2All"), 0, "SkySlam blocked at mastery 14")

	sess.profile.masteryArchive["weapon:harbor_grapple"] = 150
	for star = 1, 3 do
		Remotes.getEvent("BlacksmithAction"):FireServer({ action = "TemperWeapon", weaponId = "harbor_grapple" })
		E2E.assertEq(sess.profile.weaponTemperLevel["harbor_grapple"], star)
	end

	-- Save & rejoin -> all unlocks & +3 temper persist!
	PDS.savePlayer(lp, true)
	PDS.unloadPlayer(lp)
	PDS.loadPlayer(lp)
	local p2 = PDS.getSession(lp).profile
	E2E.assertTrue(p2.airJumpUnlocked and p2.flashStepUnlocked)
	E2E.assertEq(p2.weaponTemperLevel["harbor_grapple"], 3)
end)

E2E.test("T4_W07", W_AREA, "F26,F28,F09", function()
	-- Journey 7: Devil Fruit 10/30/120 Gacha Pity -> Zero Shinmei -> Zoan EditableMesh (3 templates) -> Clear back to Base
	MockEnv.reset({ isServer = true, isClient = false, editableMeshMode = "Enabled" })
	local DFR = MockEnv.requireModule("shared/Herbs/SpiritHerbRegistry")
	local Zoan = MockEnv.requireFresh("server/BeastRigBuilder")
	E2E.assertNotNil(DFR.rollGachaWithPity, "rollGachaWithPity missing")

	local pity = { rare = 0, legendary = 0, mythical = 0 }
	local sawRarePlus, sawLegPlus, sawMyth = false, false, false
	MockEnv.setFixedRandom(0.99) -- r = 99 -> guaranteed natural Common, proving 10/30/120 hard pity!
	local okLoop, loopErr = pcall(function()
		for i = 1, 120 do
			local f, _, np = DFR.rollGachaWithPity(pity)
			E2E.assertNeq(f.id, "DevFruit_Shinmei")
			E2E.assertFalse(f.secondSeaPreviewOnly == true)
			if f.rarity == "Rare" or f.rarity == "Legendary" or f.rarity == "Mythical" then sawRarePlus = true end
			if f.rarity == "Legendary" or f.rarity == "Mythical" then sawLegPlus = true end
			if f.rarity == "Mythical" then sawMyth = true end
			pity = np
			if i == 10 then E2E.assertTrue(sawRarePlus, "Must hit Rare+ by pull 10") end
			if i == 30 then E2E.assertTrue(sawLegPlus, "Must hit Legendary+ by pull 30") end
		end
	end)
	MockEnv.setFixedRandom(nil)
	if not okLoop then error(loopErr) end
	E2E.assertTrue(sawMyth, "Must guarantee Mythical by pull 120")

	local S = MockEnv.get()
	for _, fid in ipairs({ "phoenix", "falcon", "blue_dragon" }) do
		local ch = S.buildCharacterModel("ZoanJ_" .. fid)
		E2E.assertTrue(Zoan.applyTransformation(ch, fid, "Hybrid"))
		Zoan.clearTransformation(ch)
		E2E.assertNil(ch:FindFirstChild("TarosBeastOverlay"))
	end
	E2E.assertGte(S.editableMeshCalls, 3)
	E2E.assertGte(S.editableMeshPartCalls, 3)
end)

E2E.test("T4_W08", W_AREA, "F01,F13,F27,GUARDRAIL", function()
	-- Journey 8: Naval Ownership -> Free 0 V| Launch -> 712x324 Mobile Helm Dock -> Single-Shot Salvo (0 Dual-Fire) -> [Z] Phase-Slip -> Free OOC Repair
	MockEnv.reset({ isServer = true, isClient = true })
	MockEnv.requireModule("shared/Remotes").getFolder()
	MockEnv.setViewport(800, 360, { left = 44, top = 36, right = 44, bottom = 0 }, DT.Enum.PreferredInput.Touch, true)
	local PDS = MockEnv.requireModule("server/PlayerDataService")
	local BS = MockEnv.requireModule("server/BoatService")
	BS.init(PDS.getSession)
	local lp = MockEnv.getService("Players").LocalPlayer
	local raider = MockEnv.createPlayer(4008, "Raider")
	PDS.loadPlayer(lp)
	PDS.loadPlayer(raider)
	local sess = PDS.getSession(lp)
	sess.profile.currentSeaId = 3 -- Ship_MirrorGlassDhow is a Sea 3 flagship with Phase-Slip
	sess.profile.verits = 5000000
	sess.profile.tarots = 5000
	E2E.assertTrue(BS.buyVessel(lp, "Ship_MirrorGlassDhow"))
	local vAfterBuy = sess.profile.verits
	E2E.assertTrue(BS.spawnOwnedBoat(lp, "Ship_MirrorGlassDhow", "north_docks"))
	E2E.assertEq(sess.profile.verits, vAfterBuy, "Dock launch costs 0 V|")
	local boat = BS.getActiveBoats()[1]
	boat:PivotTo(DT.CFrame.new(9500, -3, 9500)) -- Open sea

	-- Boot client HUDs & seat player
	MockEnv.setRunContext(false, true, true)
	local Hud = MockEnv.requireModule("client/HudAndMenus")
	local NavalHUD = MockEnv.requireModule("client/NavalTurretHUD")
	Hud.init()
	NavalHUD.init()
	Hud.updateState(E2E.makeSampleState())
	lp.Character:FindFirstChildOfClass("Humanoid").SeatPart = boat:FindFirstChild("HelmSeat", true)
	MockEnv.stepPreRender(0.05)

	local tarosHud = lp.PlayerGui:FindFirstChild("TarosHud")
	local navalHud = lp.PlayerGui:FindFirstChild("NavalHelmHud")
	MockEnv.computeLayout(tarosHud)
	MockEnv.computeLayout(navalHud)
	local w = E2E.findTarosHudWidgets(tarosHud)
	local helmPanel = navalHud:FindFirstChild("HelmPanel", true)
	E2E.assertFalse(MockEnv.rectsOverlap(MockEnv.getGuiRect(helmPanel), MockEnv.getGuiRect(w.mobileCluster)), "0px mobile overlap while seated")

	-- Click FireBtn -> exact 1 FireSalvo (no dual-fire)
	MockEnv.clearRemoteLogs()
	MockEnv.clickButton(helmPanel:FindFirstChild("FireBtn", true))
	local salvos = 0
	for _, r in ipairs(MockEnv.getRemoteLogs("NavalAction", "C2S")) do
		if r.args[1] and r.args[1].action == "FireSalvo" then salvos += 1 end
	end
	E2E.assertEq(salvos, 1, "Exact 1 FireSalvo per FireBtn click")

	-- Activate [Z] Phase-Slip -> blocks incoming cannon damage -> wait -> free OOC repair
	MockEnv.pressKey(DT.Enum.KeyCode.Z)
	MockEnv.releaseKey(DT.Enum.KeyCode.Z)
	local hp0 = boat:GetAttribute("HullHp")
	BS.applyHullDamage(boat, 250, raider, false, false)
	E2E.assertEq(boat:GetAttribute("HullHp"), hp0, "Phase-Slip blocked hull damage")
	MockEnv.advanceClock(10)
	boat:SetAttribute("HullHp", 200)
	boat:SetAttribute("LastDamageTick", MockEnv.get().virtualClock - 14)
	MockEnv.clickButton(helmPanel:FindFirstChild("RepairBtn", true))
	E2E.assertTrue(boat:GetAttribute("HullHp") > 200, "Free OOC repair restored hull HP")
	E2E.assertEq(sess.profile.verits, vAfterBuy)
end)

E2E.test("T4_W09", W_AREA, "F03,F06,F07,F14", function()
	-- Journey 9: Secret Order + #0 DPS Dummy (#138/#139) + 100% (420/420) Public Codex + Live UI Refresh & Tab Clicks
	MockEnv.reset({ isServer = true, isClient = true })
	local Remotes = MockEnv.requireModule("shared/Remotes")
	Remotes.getFolder()
	local PDS = MockEnv.requireModule("server/PlayerDataService")
	local SCS = MockEnv.requireModule("server/SocialCodexService")
	local DCC = MockEnv.requireModule("shared/DiscoveryCodexConfig")
	SCS.init()
	local lp = MockEnv.getService("Players").LocalPlayer
	PDS.loadPlayer(lp)
	local sess = PDS.getSession(lp)
	sess.profile.verits = 50000

	-- Found Order + train on #0 Dummy -> unlock #138 & #139
	Remotes.getEvent("SocialCodexAction"):FireServer({ action = "CreateOrder", name = "Major Arcana", colorId = "crimson" })
	local pos = DT.Vector3.new(10, 5, 10)
	SCS.spawnTrainingDummy(MockEnv.getService("Workspace"), pos)
	SCS.damageDummyInRadius(lp, pos, 15, 11000, true, false)
	E2E.assertTrue(sess.profile.unlockedTitles["t138"] == true and sess.profile.unlockedTitles["t139"] == true)

	-- Complete all 420 public entries -> claim codex_100 (+1,200 Tarots + #144)
	local full = E2E.makeFullCodexProfile(false)
	for k, v in pairs(full) do sess.profile[k] = v end
	local summary = DCC.computeSummary(sess.profile)
	E2E.assertEq(summary.totalEntries, 420)
	E2E.assertEq(summary.totalUnlocked, 420)
	local beforeT = sess.profile.tarots
	Remotes.getEvent("SocialCodexAction"):FireServer({ action = "ClaimCodexMilestone", milestoneId = "codex_100" })
	E2E.assertEq(sess.profile.tarots, beforeT + 1200)
	E2E.assertTrue(sess.profile.unlockedTitles["t144"] == true)

	-- Client Codex modal: click through tabs without modal closing
	MockEnv.setViewport(800, 360, { left = 44, top = 36, right = 44, bottom = 0 }, DT.Enum.PreferredInput.Touch, true)
	MockEnv.setRunContext(false, true, true)
	local Hud = MockEnv.requireModule("client/HudAndMenus")
	local SocialUI = MockEnv.requireModule("client/SocialAndCodexUI")
	Hud.init()
	Hud.updateState(E2E.makeSampleState({ profile = sess.profile }))
	SocialUI.updateSync({ codex = summary, claimedMilestones = sess.profile.claimedCodexMilestones, mercyRemainingSec = 0, dummyMode = "Unarmored" })
	Hud.openModal("Codex")
	for _, tabName in ipairs({ "Islands", "Bosses", "Herbs", "Titles" }) do
		local w = E2E.findTarosHudWidgets(lp.PlayerGui:FindFirstChild("TarosHud"))
		local btn = E2E.findButtonByText(w.modalFrame, tabName, true)
		E2E.assertNotNil(btn, "Codex tab missing: " .. tabName)
		MockEnv.clickButton(btn)
		E2E.assertTrue(Hud.isModalOpen(), "Codex modal closed when clicking tab " .. tabName)
	end
end)

E2E.test("T4_W10", W_AREA, "F08,F09,F10,F11,F12,F13,F14,F15,F27", function()
	-- Journey 10: Full Compact Notch Mobile 800x360 (712x324 @1.0x & @1.25x) Sweep Across Base HUD, Drawer, Modals, Naval & Banner
	for _, scale in ipairs({ 1.0, 1.25 }) do
		local ctx = E2E.bootClientHud({ device = "mobile", width = 800, height = 360, uiScale = scale })
		local SocialUI = MockEnv.requireModule("client/SocialAndCodexUI")
		local DCC = MockEnv.requireModule("shared/DiscoveryCodexConfig")
		SocialUI.updateSync({
			codex = DCC.computeSummary(ctx.state.profile),
			claimedMilestones = {},
			mercyRemainingSec = 0,
			dummyMode = "Unarmored",
		})
		local safe = MockEnv.computeLayout(ctx.tarosHud)
		E2E.assertEq(ctx.tarosHud.ScreenInsets, DT.Enum.ScreenInsets.DeviceSafeInsets)
		local w = E2E.findTarosHudWidgets(ctx.tarosHud)
		local thumbRect = E2E.getMobileThumbstickRect(safe)
		-- 1. Base HUD collision & >=44px touch targets
		E2E.assertFalse(MockEnv.rectsOverlap(MockEnv.getGuiRect(w.skillStackFrame), MockEnv.getGuiRect(w.mobileCluster)), "skillStack vs mobileCluster @scale=" .. scale)
		E2E.assertFalse(MockEnv.rectsOverlap(MockEnv.getGuiRect(w.bottomCenter), MockEnv.getGuiRect(w.mobileCluster)), "bottomCenter vs mobileCluster @scale=" .. scale)
		E2E.assertFalse(MockEnv.rectsOverlap(MockEnv.getGuiRect(w.bottomCenter), thumbRect), "bottomCenter vs thumbstick @scale=" .. scale)
		for _, c in ipairs(E2E.collectInteractiveControls(ctx.tarosHud)) do
			E2E.assertGte(c.minDim, 44 - 0.5, "Base HUD control < 44px @scale=" .. scale .. ": " .. c.name .. " (" .. c.text .. ")")
		end
		local viol = MockEnv.scanTreeViolations(ctx.tarosHud)
		E2E.assertEq(#viol.glowingText, 0, "0 glowing text @scale=" .. scale)
		E2E.assertEq(#viol.nonBorderStroke, 0, "0 non-Border strokes @scale=" .. scale)

		-- 2. menuDrawer vs virtual thumbstick + >=44px drawer buttons
		E2E.assertNotNil(w.menuToggleBtn, "menuToggleBtn missing @scale=" .. scale)
		MockEnv.clickButton(w.menuToggleBtn)
		MockEnv.computeLayout(ctx.tarosHud)
		local wMenu = E2E.findTarosHudWidgets(ctx.tarosHud)
		E2E.assertNotNil(wMenu.menuDrawer, "menuDrawer missing @scale=" .. scale)
		E2E.assertTrue(E2E.isEffectivelyVisible(wMenu.menuDrawer), "menuDrawer must open @scale=" .. scale)
		E2E.assertFalse(MockEnv.rectsOverlap(MockEnv.getGuiRect(wMenu.menuDrawer), thumbRect), "menuDrawer vs thumbstick overlap @scale=" .. scale)
		for _, c in ipairs(E2E.collectInteractiveControls(wMenu.menuDrawer)) do
			E2E.assertGte(c.minDim, 44 - 0.5, "menuDrawer cell < 44px @scale=" .. scale .. ": " .. c.text)
		end
		MockEnv.clickButton(wMenu.menuToggleBtn)

		-- 3. 8 Representative Modals: >=44px, no right-edge clip, 0 glow, 0 non-Border stroke
		for _, mName in ipairs({ "Stats", "Items", "Titles", "Codex", "RaceAndArtifacts", "Settings", "SecretOrder", "TradingTable" }) do
			ctx.HudAndMenus.openModal(mName, { islandIndex = 1, islandId = "north_docks" })
			E2E.assertTrue(ctx.HudAndMenus.isModalOpen(), "Modal failed to open @scale=" .. scale .. ": " .. mName)
			MockEnv.computeLayout(ctx.tarosHud)
			local wm = E2E.findTarosHudWidgets(ctx.tarosHud)
			E2E.assertNotNil(wm.modalFrame, "modalFrame missing @scale=" .. scale .. ": " .. mName)
			local modalRect = MockEnv.getGuiRect(wm.modalFrame)
			for _, c in ipairs(E2E.collectInteractiveControls(wm.modalFrame)) do
				E2E.assertGte(c.minDim, 44 - 0.5, mName .. " control < 44px @scale=" .. scale .. ": " .. c.text)
				local inHorizScroller = false
				local anc = c.inst and c.inst.Parent
				while anc and anc ~= wm.modalFrame do
					if anc.ClassName == "ScrollingFrame"
						and (anc.ScrollingDirection == DT.Enum.ScrollingDirection.X or anc.ScrollingDirection == DT.Enum.ScrollingDirection.XY)
					then
						inHorizScroller = true
						break
					end
					anc = anc.Parent
				end
				if not inHorizScroller then
					E2E.assertLte(c.rect.x + c.rect.w, modalRect.x + modalRect.w + 4, mName .. " control clips right edge @scale=" .. scale .. ": " .. c.text)
				end
			end
			local mv = MockEnv.scanTreeViolations(wm.modalFrame)
			E2E.assertEq(#mv.glowingText, 0, mName .. " glowing text @scale=" .. scale)
			E2E.assertEq(#mv.nonBorderStroke, 0, mName .. " non-Border stroke @scale=" .. scale)
			ctx.HudAndMenus.closeModal()
		end

		-- 4. Seated NavalTurretHUD (Ship_FoundryGunboat)
		local NVR = MockEnv.requireModule("shared/NavalVesselRegistry")
		local PSB = MockEnv.requireModule("shared/ProceduralShipBuilder")
		local boat = PSB.buildShipModel(NVR.get("Ship_FoundryGunboat"), DT.CFrame.identity, ctx.player)
		boat.Parent = MockEnv.getService("Workspace")
		local hum = ctx.player.Character:FindFirstChildOfClass("Humanoid")
		hum.SeatPart = boat:FindFirstChild("HelmSeat", true)
		MockEnv.stepTime(0.05)
		MockEnv.computeLayout(ctx.tarosHud)
		MockEnv.computeLayout(ctx.navalHud)
		E2E.assertEq(ctx.navalHud.ScreenInsets, DT.Enum.ScreenInsets.DeviceSafeInsets, "NavalHelmHud DeviceSafeInsets @scale=" .. scale)
		local helmPanel = ctx.navalHud:FindFirstChild("HelmPanel", true)
		E2E.assertNotNil(helmPanel, "HelmPanel missing @scale=" .. scale)
		E2E.assertTrue(E2E.isEffectivelyVisible(helmPanel), "HelmPanel must be visible when seated @scale=" .. scale)
		local wSeat = E2E.findTarosHudWidgets(ctx.tarosHud)
		E2E.assertFalse(E2E.isEffectivelyVisible(wSeat.skillStackFrame), "skillStackFrame must hide when seated @scale=" .. scale)
		local hRect = MockEnv.getGuiRect(helmPanel)
		E2E.assertFalse(MockEnv.rectsOverlap(hRect, MockEnv.getGuiRect(wSeat.mobileCluster)), "HelmPanel vs mobileCluster @scale=" .. scale)
		E2E.assertFalse(MockEnv.rectsOverlap(hRect, MockEnv.getGuiRect(wSeat.bottomCenter)), "HelmPanel vs bottomCenter @scale=" .. scale)
		E2E.assertFalse(MockEnv.rectsOverlap(hRect, thumbRect), "HelmPanel vs thumbstick @scale=" .. scale)
		for _, c in ipairs(E2E.collectInteractiveControls(helmPanel)) do
			E2E.assertGte(c.minDim, 44 - 0.5, "HelmPanel button < 44px @scale=" .. scale .. ": " .. c.name)
		end
		hum.SeatPart = nil
		MockEnv.stepTime(0.05)

		-- 5. TarosTitleBannerGui responsive <= 65% width + matte-ink
		MockEnv.requireModule("shared/Remotes").getEvent("TitleUnlocked"):FireClient(ctx.player, { id = "t001", number = 1, name = "Novice", hex = "#C8A858" })
		MockEnv.flushDefer()
		local bannerGui = ctx.playerGui:FindFirstChild("TarosTitleBannerGui")
		E2E.assertNotNil(bannerGui, "TarosTitleBannerGui missing @scale=" .. scale)
		E2E.assertEq(bannerGui.ScreenInsets, DT.Enum.ScreenInsets.DeviceSafeInsets, "TarosTitleBannerGui DeviceSafeInsets @scale=" .. scale)
		local bSafe = MockEnv.computeLayout(bannerGui)
		local bannerFrame = bannerGui:FindFirstChild("TitleUnlockBanner") or bannerGui:FindFirstChildWhichIsA("Frame")
		E2E.assertNotNil(bannerFrame, "TitleUnlockBanner missing @scale=" .. scale)
		E2E.assertLte(bannerFrame.AbsoluteSize.X, bSafe.w * 0.65 + 1, "TitleUnlockBanner width > 65% @scale=" .. scale)
		local bv = MockEnv.scanTreeViolations(bannerGui)
		E2E.assertEq(#bv.glowingText, 0, "TitleBanner glowing text @scale=" .. scale)
		E2E.assertEq(#bv.nonBorderStroke, 0, "TitleBanner non-Border stroke @scale=" .. scale)
		E2E.assertEq(#bv.uiRgbOver217, 0, "TitleBanner RGB > 217 @scale=" .. scale)
	end
end)

E2E.test("T4_W11", W_AREA, "F09,F11,F19,F27", function()
	-- Journey 11: Desktop 1920x1080 + Windows Touch Laptop + Theme Switch + Live Resize Round-Trip
	local ctx = E2E.bootClientHud({
		device = "desktop",
		width = 1920,
		height = 1080,
		preferredInput = DT.Enum.PreferredInput.KeyboardAndMouse,
		touchEnabled = true,
	})
	local w = E2E.findTarosHudWidgets(ctx.tarosHud)
	E2E.assertFalse(E2E.isEffectivelyVisible(w.mobileCluster), "Touch laptop desktop mode hides mobileCluster")
	E2E.assertNotNil(w.desktopZoanBtn, "Desktop Zoan pill present")
	E2E.assertTrue(E2E.isEffectivelyVisible(w.desktopZoanBtn))

	-- Theme switch HighContrastPvP -> VictorianTarotGold
	local Style = MockEnv.requireModule("client/TarosStyleSheet")
	Style.applyTheme("HighContrastPvP")
	E2E.assertEq(Style.getTheme(), "HighContrastPvP")
	Style.applyTheme("VictorianTarotGold")
	E2E.assertEq(Style.getTheme(), "VictorianTarotGold")

	-- Switch to Touch 800x360 -> mobileCluster + mobileBeastBtn appear -> switch back to Desktop -> hides again
	MockEnv.setViewport(800, 360, { left = 44, top = 36, right = 44, bottom = 0 }, DT.Enum.PreferredInput.Touch, true)
	MockEnv.flushDefer()
	local wMob = E2E.findTarosHudWidgets(ctx.tarosHud)
	E2E.assertTrue(E2E.isEffectivelyVisible(wMob.mobileCluster))
	E2E.assertTrue(E2E.isEffectivelyVisible(wMob.mobileBeastBtn))
	MockEnv.setViewport(1920, 1080, nil, DT.Enum.PreferredInput.KeyboardAndMouse, true)
	MockEnv.flushDefer()
	E2E.assertFalse(E2E.isEffectivelyVisible(wMob.mobileCluster))
end)

E2E.test("T4_W12", W_AREA, "F01,F05,F32,F33,F34,GUARDRAIL", function()
	-- Journey 12: Complete All-21-Islands Horizon Tour & World Integrity Audit
	MockEnv.reset({ isServer = true, isClient = false })
	MockEnv.requireModule("shared/Remotes").getFolder()
	local Islands = MockEnv.requireModule("shared/Islands")
	local WB = MockEnv.requireModule("server/WorldBuilder")
	WB.build()

	local ws = MockEnv.getService("Workspace")
	local lighting = MockEnv.getService("Lighting")
	local ss = MockEnv.getService("ServerStorage")
	E2E.assertEq(ws:GetAttribute("WorldIslandsBuilt"), 21)
	E2E.assertEq(ws:GetAttribute("WorldReady"), true)
	E2E.assertEq(lighting.FogEnd, 18000)
	local atmo = lighting:FindFirstChildOfClass("Atmosphere")
	E2E.assertNotNil(atmo)
	E2E.assertNear(atmo.Density, 0.14, 0.01)

	local world = ws:FindFirstChild("TarosWorld")
	E2E.assertNotNil(world)
	for _, isl in ipairs(Islands.LIST) do
		local m = world:FindFirstChild(string.format("Island_%02d_%s", isl.index, isl.id))
		E2E.assertNotNil(m, "Island missing: " .. isl.id)
		local bbg = E2E.findSkyBeaconGui(m)
		E2E.assertNotNil(bbg, "SkyBeacon BillboardGui missing on #" .. isl.index)
		E2E.assertGte(bbg.MaxDistance, 4500, "MaxDistance < 4500 on #" .. isl.index)
	end
	local vp = ss:FindFirstChild("VaultedPhenomena")
	E2E.assertNotNil(vp)
	E2E.assertEq(#vp:GetChildren(), 6, "Must build all 6/6 Vaulted Phenomena")
	local viol = MockEnv.scanTreeViolations(world)
	E2E.assertEq(#viol.glowingText, 0, "0 glowing text in TarosWorld")
	E2E.assertEq(#viol.pbrRgbOver217, 0, "0 non-emissive PBR parts > RGB 217 in TarosWorld")
end)

E2E.test("T4_W13", W_AREA, "GUARDRAIL,F06,F05", function()
	-- Journey 13: Two-Player Mutual Alliance (+Duo Resonance) -> Atomic Parity Trade -> Unally -> PvP Mercy Shield
	MockEnv.reset({ isServer = true, isClient = false })
	local Remotes = MockEnv.requireModule("shared/Remotes")
	Remotes.getFolder()
	local PDS = MockEnv.requireModule("server/PlayerDataService")
	local Ally = MockEnv.requireModule("server/AllyService")
	local TS = MockEnv.requireModule("server/TradingService")
	local SCS = MockEnv.requireModule("server/SocialCodexService")
	Ally.init()
	TS.init(PDS)
	SCS.init()

	local tbl = MockEnv.getEnv().Instance.new("Part", MockEnv.getService("Workspace"))
	tbl.Name = "Safe-Zone Trading Table"
	tbl:SetAttribute("Station", "TradingTable")
	tbl.Position = DT.Vector3.new(0, 5, 0)

	local p1 = MockEnv.getService("Players").LocalPlayer
	local p2 = MockEnv.createPlayer(4013, "SocialPartner")
	PDS.loadPlayer(p1)
	PDS.loadPlayer(p2)
	p1.Character:PivotTo(DT.CFrame.new(2, 5, 0))
	p2.Character:PivotTo(DT.CFrame.new(4, 5, 0))

	-- 1. Mutual Alliance + Duo Resonance
	Remotes.getEvent("AllyAction"):FireServer({ action = "Invite", targetUserId = p2.UserId })
	MockEnv.setLocalPlayer(p2)
	Remotes.getEvent("AllyAction"):FireServer({ action = "Accept", targetUserId = p1.UserId })
	E2E.assertFalse(Ally.canDamage(p1, p2))
	local duo = Ally.computeDuoResonance(p1, function(p) return if p == p1 then "seer_of_fog" else "chronos_weaver" end)
	E2E.assertTrue(duo.totalBonus > 0)

	-- 2. Parity Trade
	local s1, s2 = PDS.getSession(p1), PDS.getSession(p2)
	s1.profile.herbStorageBag = { weight = 1 }
	s2.profile.herbStorageBag = { mini = 1 }
	local tev = Remotes.getEvent("TradeAction")
	MockEnv.setLocalPlayer(p1); tev:FireServer({ action = "Invite", targetUserId = p2.UserId })
	MockEnv.setLocalPlayer(p2); tev:FireServer({ action = "AcceptInvite", targetUserId = p1.UserId })
	MockEnv.setLocalPlayer(p1); tev:FireServer({ action = "SetOffer", items = { "weight" } })
	MockEnv.setLocalPlayer(p2); tev:FireServer({ action = "SetOffer", items = { "mini" } })
	MockEnv.setLocalPlayer(p1); tev:FireServer({ action = "ToggleReady" })
	MockEnv.setLocalPlayer(p2); tev:FireServer({ action = "ToggleReady" })
	for _ = 1, 5 do MockEnv.stepTime(1.0) end
	E2E.assertEq(s1.profile.herbStorageBag["mini"], 1)
	E2E.assertEq(s2.profile.herbStorageBag["weight"], 1)

	-- 3. Unally -> PvP kill grants 900s Mercy Shield -> ClearMercyShield opts out
	MockEnv.setLocalPlayer(p1)
	Remotes.getEvent("AllyAction"):FireServer({ action = "Unally", targetUserId = p2.UserId })
	E2E.assertTrue(Ally.canDamage(p1, p2))
	SCS.onPvpKill(p1, p2)
	E2E.assertTrue(SCS.hasMercyShield(p2))
	MockEnv.setLocalPlayer(p2)
	Remotes.getEvent("SocialCodexAction"):FireServer({ action = "ClearMercyShield" })
	E2E.assertFalse(SCS.hasMercyShield(p2))
end)

E2E.test("T4_W14", W_AREA, "F01,F32,GUARDRAIL", function()
	-- Journey 14: 20-Day Vaulted Phenomena Clock Rotation (Day 0 Bazaar -> Day 2 #22 Pathway Eraser -> Day 12 #24 Fruit Eraser -> Day 20 Wrap)
	MockEnv.reset({ isServer = true, isClient = false })
	MockEnv.requireModule("shared/Remotes").getFolder()
	local WB = MockEnv.requireModule("server/WorldBuilder")
	WB.build()
	local Clock = MockEnv.requireModule("server/PhenomenaClockService")
	Clock.start()

	local checks = {
		{ day = 0, expected = "floating_market" },
		{ day = 2, expected = "sunken_graveyard" },
		{ day = 12, expected = "sunken_sea_ribs" },
		{ day = 20, expected = "floating_market" }, -- wraps cleanly back to Day 0
	}
	for _, ch in ipairs(checks) do
		MockEnv.get().virtualClock = 1000.0 + ch.day * 2400 + 30
		MockEnv.stepTime(2.5)
		local snap = Clock.getSnapshot()
		E2E.assertEq(snap.activePhenomenonId, ch.expected, "Day " .. ch.day .. " expected phenomenon " .. ch.expected)
	end
	E2E.assertEq(#MockEnv.get().spawnErrors, 0, "Zero coroutine errors across full 20-day cycle")
end)

E2E.test("T4_W15", W_AREA, "F04,F05,F14,F28", function()
	-- Journey 15: Real VFX Schemas, Non-Vocal Foley, Valid Haptics, EditableMesh Ring, Weather Sync & Responsive Title Presentation
	MockEnv.reset({ isServer = true, isClient = true, editableMeshMode = "Enabled" })
	local Remotes = MockEnv.requireModule("shared/Remotes")
	Remotes.getFolder()
	MockEnv.setViewport(800, 360, { left = 44, top = 36, right = 44, bottom = 0 }, DT.Enum.PreferredInput.Touch, true)
	local lighting = MockEnv.getService("Lighting")
	local atmo = MockEnv.getEnv().Instance.new("Atmosphere", lighting)
	atmo.Density = 0.14
	MockEnv.setRunContext(false, true, true)
	local Vfx = MockEnv.requireModule("client/VfxController")
	local ChatCtrl = MockEnv.requireModule("client/ChatAndOverheadTitleController")
	ChatCtrl.init()
	local S = MockEnv.get()

	for _, ev in ipairs({
		{ kind = "DamageNumber", position = DT.Vector3.new(0, 5, 0), amount = 420, isCrit = true, label = "POWER BOMB!" },
		{ kind = "MeleeSwing", position = DT.Vector3.new(2, 5, 0), comboStep = 5, shockwave = true },
		{ kind = "ParryFlash", position = DT.Vector3.new(4, 5, 0) },
		{ kind = "ImpactBurst", position = DT.Vector3.new(6, 5, 0), radius = 12 },
		{ kind = "ShinmeiErasure", position = DT.Vector3.new(8, 5, 0) },
	}) do
		Vfx.handleFeedback(ev)
	end

	-- Verify EditableMesh shockwave ring, pooled DamageNumber, Haptics & Foley
	E2E.assertTrue(Vfx.hasEditableRingMesh(), "F28: VfxController shockwave ring EditableMesh must build")
	E2E.assertGte(S.editableMeshCalls, 1, "F28: VfxController must call CreateEditableMesh >= 1 time")
	local ws = MockEnv.getService("Workspace")
	local pool = (ws.CurrentCamera and ws.CurrentCamera:FindFirstChild("TarosVfxPool")) or ws:FindFirstChild("TarosVfxPool")
	local saw420 = false
	if pool then
		for _, d in ipairs(pool:GetDescendants()) do
			if d.ClassName == "TextLabel" and string.find(tostring(d.Text or ""), "420", 1, true) then
				saw420 = true
				break
			end
		end
	end
	E2E.assertTrue(saw420, "DamageNumber must render '420' in TarosVfxPool (CurrentCamera)")
	E2E.assertGte(#S.hapticLog, 4, "VFX feedback must emit >= 4 HapticEffects (got " .. #S.hapticLog .. ")")
	local sawPB, sawParry, sawHeavy = false, false, false
	for _, h in ipairs(S.hapticLog) do
		E2E.assertNeq(h.name, "TarosHaptic_GameplayExplosion", "Forbidden GameplayExplosion haptic emitted (F04)")
		if h.name == "TarosHaptic_PowerBomb" then sawPB = true end
		if h.name == "TarosHaptic_Parry" then sawParry = true end
		if h.name == "TarosHaptic_HeavyImpact" then sawHeavy = true end
	end
	E2E.assertTrue(sawPB and sawParry and sawHeavy, "Must emit PowerBomb, Parry, and HeavyImpact haptics")
	E2E.assertGte(#S.soundLog, 4, "VFX feedback must play >= 4 non-vocal foley sounds (got " .. #S.soundLog .. ")")

	-- Weather sync with real SeaWeatherConfig schema
	local soundsBeforeWeather = #S.soundLog
	Vfx.handleWeatherSync({ cellId = "StormChoirTempest", fogDensity = 0.25, foleyKey = "TempestThunder" }, 0)
	E2E.assertNear(atmo.Density, 0.25, 1e-3, "handleWeatherSync must update Lighting.Atmosphere.Density to 0.25")
	E2E.assertTrue(#S.soundLog > soundsBeforeWeather, "handleWeatherSync must play TempestThunder non-vocal foley")

	-- TitleUnlocked banner + OverheadTitleGui responsive & matte-ink checks
	local lp = MockEnv.getService("Players").LocalPlayer
	Remotes.getEvent("TitleUnlocked"):FireClient(lp, { id = "t001", number = 1, name = "Lord of the Mysteries", hex = "#C8A858" })
	lp:SetAttribute("EquippedTitleText", "Lord of the Mysteries")
	lp:SetAttribute("EquippedTitleHex", "#C8A858")
	MockEnv.stepTime(0.1)

	local overhead = lp.Character:FindFirstChild("OverheadTitleGui", true)
	E2E.assertNotNil(overhead, "OverheadTitleGui must attach on Head")
	E2E.assertEq(overhead.MaxDistance, 140, "OverheadTitleGui MaxDistance must be 140")
	local bannerGui = lp.PlayerGui:FindFirstChild("TarosTitleBannerGui")
	E2E.assertNotNil(bannerGui, "TarosTitleBannerGui missing after TitleUnlocked")
	E2E.assertEq(bannerGui.ScreenInsets, DT.Enum.ScreenInsets.DeviceSafeInsets, "TarosTitleBannerGui must use DeviceSafeInsets (F14)")
	local bSafe = MockEnv.computeLayout(bannerGui)
	local bannerFrame = bannerGui:FindFirstChild("TitleUnlockBanner") or bannerGui:FindFirstChildWhichIsA("Frame")
	E2E.assertNotNil(bannerFrame, "TitleUnlockBanner frame missing")
	E2E.assertLte(bannerFrame.AbsoluteSize.X, bSafe.w * 0.65 + 1, "TitleUnlockBanner width must be <= 65% of safe area (F14)")

	local violWs = MockEnv.scanTreeViolations(ws)
	local violGui = MockEnv.scanTreeViolations(lp.PlayerGui)
	E2E.assertEq(#violWs.glowingText, 0, "Zero glowing text in Workspace VFX / Overheads")
	E2E.assertEq(#violGui.glowingText, 0, "Zero glowing text in Title Banner GUI")
	E2E.assertEq(#S.violations.glowingText, 0, "Zero write-time glowing text violations (catches transient pool glow)")
	E2E.assertEq(#violWs.uiRgbOver217, 0, "Zero RGB > 217 UI violations in Workspace")
	E2E.assertEq(#violGui.uiRgbOver217, 0, "Zero RGB > 217 UI violations in PlayerGui")
end)

E2E.test("T4_W16", W_AREA, "F02,F04,F25,F34,GUARDRAIL", function()
	-- Journey 16: Endgame Sea-2 Eligibility & Astral Ferryman Gate + Release-Gate Static/Compile/Manifest + 5 Crash Traps
	-- Part A: Endgame Sea-2 Eligibility & Astral Ferryman Gate Journey
	E2E.bootFullServer()
	local PDS = MockEnv.requireModule("server/PlayerDataService")
	local Islands = MockEnv.requireModule("shared/Islands")
	local PS2 = MockEnv.requireModule("shared/ProfileSchema")
	local StatConfig = MockEnv.requireModule("shared/StatConfig")
	local Remotes = MockEnv.requireModule("shared/Remotes")
	E2E.assertEq(StatConfig.POINTS_PER_LEVEL, 9, "Locked override: StatConfig.POINTS_PER_LEVEL must stay 9")

	local lp = MockEnv.getService("Players").LocalPlayer
	local sess = PDS.getSession(lp)
	local isl20 = Islands.getByIndex(20)
	lp.Character:PivotTo(DT.CFrame.new(isl20.center.X, isl20.center.Y + 4, isl20.center.Z))

	-- Lv 1 player at #20 Gate cannot unlock Sea 2 or teleport
	local seaEv = Remotes.getEvent("SeaRouterAction")
	seaEv:FireServer({ action = "InspectGate" })
	seaEv:FireServer({ action = "TravelToSea", targetSeaId = 2 })
	E2E.assertFalse(sess.profile.unlockedSeas.sea2 == true, "Lv 1 player must NOT unlock Sea 2")
	E2E.assertEq(#MockEnv.get().teleportLog, 0, "Lv 1 player must NOT teleport to Sea 2")

	-- Fulfill all 4 Sea-2 criteria -> InspectGate unlocks Sea 2
	sess.profile.level = 1850
	sess.profile.activePathwayId = "seer_of_fog"
	sess.profile.pathwayRank = 7
	sess.profile.rank7MasteryPct = 100
	sess.profile.defeatedBossIslands["20"] = true
	E2E.assertTrue(PS2.checkSea2Eligibility(sess.profile) == true, "Profile meeting all 4 criteria must pass checkSea2Eligibility")
	seaEv:FireServer({ action = "InspectGate" })
	E2E.assertTrue(sess.profile.unlockedSeas.sea2 == true, "InspectGate at #20 must unlock Sea 2")

	-- Verify Sea 3 Studio fallback toast copy (F25)
	sess.profile.level = 3250
	sess.profile.unlockedSeas.sea3 = true
	MockEnv.clearRemoteLogs()
	MockEnv.stepTime(2.1)
	seaEv:FireServer({ action = "TravelToSea", targetSeaId = 3 })
	E2E.assertEq(#MockEnv.get().teleportLog, 0, "Sea 3 PlaceId==0 in Studio must not call TeleportAsync")
	local s3Toast = ""
	for _, r in ipairs(MockEnv.getRemoteLogs("ToastMessage", "S2C")) do
		local a = r.args[1]
		s3Toast ..= " " .. tostring(if type(a) == "table" then (a.text or "") else a)
	end
	E2E.assertContains(s3Toast, "Sea3PlaceId", "F25: Sea 3 Studio fallback toast must reference Sea3PlaceId")

	-- Verify live Sea 2 TeleportAsync when Sea2PlaceId > 0
	MockEnv.getService("Workspace"):SetAttribute("Sea2PlaceId", 88002)
	MockEnv.stepTime(2.1)
	seaEv:FireServer({ action = "TravelToSea", targetSeaId = 2 })
	E2E.assertEq(#MockEnv.get().teleportLog, 1, "Live Sea2PlaceId > 0 must call TeleportAsync once")
	E2E.assertEq(MockEnv.get().teleportLog[1].placeId, 88002)
	E2E.assertNotNil(MockEnv.get().teleportLog[1].teleportData and MockEnv.get().teleportLog[1].teleportData.transitTicketId, "Must attach transitTicketId")

	-- Part B: Release-Gate Static + Compile + Manifest Guardrails
	E2E.assertEq(PROJ.streamingEnabled, true, "Workspace.StreamingEnabled must remain true")
	E2E.assertEq(PROJ.fogEnd, 18000, "default.project.json FogEnd must be 18000")
	E2E.assertTrue(PROJ.hasReplicatedFirst == true, "default.project.json must wire ReplicatedFirst")
	E2E.assertEq(COMPILE.failedCount, 0, "100% of roblox/src/**/*.luau must pass luau-compile --binary")
	E2E.assertEq(#(SCAN.keyboardCodeHits or {}), 0, "0 .KeyboardCode hits")
	E2E.assertEq(#(SCAN.textStrokeHits or {}), 0, "0 TextStrokeTransparency < 1 hits")
	E2E.assertEq(#(SCAN.lightingTechnologyHits or {}), 0, "0 runtime Lighting.Technology writes")
	E2E.assertEq(#(SCAN.basePartForbiddenMatHits or {}), 0, "0 forbidden BasePart materials")
	E2E.assertEq(#(SCAN.color3FromHexSharedHits or {}), 0, "0 Color3.fromHex in shared leaf modules")
	E2E.assertEq(#(SCAN.numericSingletonUnionHits or {}), 0, "0 numeric singleton union types")
	E2E.assertEq(#(SCAN.carrotsCurrencyHits or {}), 0, "0 'Carrots' currency strings outside migration")
	E2E.assertEq(#(SCAN.slashCommandHits or {}), 0, "0 player '/' chat commands")
	E2E.assertEq(#(SCAN.microchipRaidHits or {}), 0, "0 Microchip Raids")
	E2E.assertEq(#(SCAN.gameplayExplosionHits or {}), 0, "0 GameplayExplosion haptic literal hits (F04)")

	-- Part C: Confirm all 5 runtime crash traps fire in mock_roblox_e2e.luau
	MockEnv.reset()
	local env = MockEnv.getEnv()
	E2E.assertThrows(function() env.Instance.new("ProximityPrompt").KeyboardCode = DT.Enum.KeyCode.E end)
	E2E.assertThrows(function() MockEnv.getService("Lighting").Technology = DT.Enum.Technology.Voxel end)
	E2E.assertThrows(function() env.Instance.new("Part").Material = DT.Enum.Material.Rock end)
	E2E.assertThrows(function()
		local a = env.Instance.new("InputContext")
		env.Instance.new("InputContext").Parent = a
	end)
	E2E.assertThrows(function()
		local b = env.Instance.new("InputBinding")
		b.KeyCode = DT.Enum.KeyCode.Z
		b.UIButton = env.Instance.new("TextButton")
	end)
end)

E2E.finish()
