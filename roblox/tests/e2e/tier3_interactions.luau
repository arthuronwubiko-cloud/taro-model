--!nonstrict
-- Tier 3: Requirement-Driven Opaque-Box Cross-Feature Pairwise Interaction Scenarios
-- 42 distinct cross-module interaction tests (6 per area across all 7 areas).

local rootEnv = getfenv(0)
local MockEnv = rootEnv.MockEnv
local E2E = rootEnv.E2E
local DT = MockEnv.getDatatypes()
local MANIFEST = rootEnv.__E2E_FILE_MANIFEST or {}

E2E.resetSuite(3, "Tier 3 — Cross-Feature Interactions")

local A1 = "Area 1: World, All-21-Islands & Horizon"
local A2 = "Area 2: Victorian Tarot Boot-Up & Routing"
local A3 = "Area 3: Combat, LagComp, Parry & Instinct"
local A4 = "Area 4: Movement, Grapple & #3 Blacksmith"
local A5 = "Area 5: Progression, Alchemy, Pity & Powers"
local A6 = "Area 6: Social, Codex, Titles, Naval & VFX"
local A7 = "Area 7: Responsive UI/UX & 2026 Modernization"

-- ============================================================================
-- AREA 1 INTERACTIONS (6)
-- ============================================================================
local function runArea1()
	E2E.test("T3_A1_01", A1, "F32,F29", function()
		-- WorldBuilder live attributes -> BootScreen 0..100% progress & Enter readiness
		E2E.assertTrue(MANIFEST["src/replicatedFirst/BootScreen.client.luau"] == true, "BootScreen.client.luau not yet implemented")
		MockEnv.reset({ isServer = true, isClient = true })
		MockEnv.requireModule("shared/Remotes").getFolder()
		local ws = MockEnv.getService("Workspace")
		local lp = MockEnv.getService("Players").LocalPlayer
		lp:SetAttribute("LastIslandId", "north_docks")
		lp:SetAttribute("CurrentSeaId", 1)
		MockEnv.setRunContext(false, true, true)
		MockEnv.runScript("replicatedFirst/BootScreen")
		MockEnv.setRunContext(true, true, true)
		local WB = MockEnv.requireModule("server/WorldBuilder")
		WB.build()
		for _ = 1, 10 do
			MockEnv.stepTime(0.1)
		end
		E2E.assertEq(ws:GetAttribute("WorldIslandsBuilt"), 21)
		E2E.assertEq(ws:GetAttribute("WorldReady"), true)
		local bootGui = lp.PlayerGui:FindFirstChildWhichIsA("ScreenGui")
		E2E.assertNotNil(bootGui, "BootScreen ScreenGui missing")
		E2E.assertEq(bootGui.ScreenInsets, DT.Enum.ScreenInsets.DeviceSafeInsets, "BootScreen must use DeviceSafeInsets")
		local enterBtn = E2E.findButtonByText(bootGui, "ENTER", true)
		E2E.assertNotNil(enterBtn, "BootScreen Enter CTA must appear once WorldBuilder sets WorldReady=true")
		E2E.assertTrue(E2E.isEffectivelyVisible(enterBtn), "BootScreen Enter CTA must be visible once WorldReady=true")
		E2E.assertEq(#MockEnv.scanTreeViolations(bootGui).glowingText, 0, "BootScreen must have 0 glowing text")
	end)

	E2E.test("T3_A1_02", A1, "F32,F23", function()
		-- WorldBuilder Quest Giver NPCs <-> QuestService proximity + QuestGiverAtlas
		MockEnv.reset({ isServer = true, isClient = false })
		MockEnv.requireModule("shared/Remotes").getFolder()
		local Islands = MockEnv.requireModule("shared/Islands")
		local WB = MockEnv.requireModule("server/WorldBuilder")
		WB.build()
		local PDS = MockEnv.requireModule("server/PlayerDataService")
		local QS = MockEnv.requireModule("server/QuestService")
		local Atlas = MockEnv.requireModule("shared/QuestGiverAtlas")
		QS.init()
		local lp = MockEnv.getService("Players").LocalPlayer
		PDS.loadPlayer(lp)
		local sess = PDS.getSession(lp)
		sess.profile.level = 1850
		local world = MockEnv.getService("Workspace"):FindFirstChild("TarosWorld")
		for idx = 1, 20 do
			local isl = Islands.getByIndex(idx)
			local islModel = world:FindFirstChild(string.format("Island_%02d_%s", isl.index, isl.id))
			E2E.assertNotNil(islModel, "WorldBuilder missing Island #" .. idx)
			local hasQuestPrompt = false
			for _, d in ipairs(islModel:GetDescendants()) do
				if d.ClassName == "ProximityPrompt" and (d:GetAttribute("Station") == "QuestGiver" or d.Name == "QuestGiver" or string.find(tostring(d.ActionText or ""), "Quest", 1, true)) then
					hasQuestPrompt = true
					break
				end
			end
			E2E.assertTrue(hasQuestPrompt, "WorldBuilder Island #" .. idx .. " missing QuestGiver ProximityPrompt")
			local atl = Atlas.getByFirstSeaIndex(idx)
			E2E.assertNotNil(atl, "QuestGiverAtlas missing island #" .. idx)
		end
		QS.handleAction(lp, { action = "Accept", islandIndex = 5, kind = "Mob" }, function() return true end)
		E2E.assertNotNil(sess.profile.activeQuest, "QuestService must accept quest aligned with WorldBuilder island #5")
	end)

	E2E.test("T3_A1_03", A1, "F32,F01", function()
		-- WorldBuilder VaultedPhenomena <-> PhenomenaClockService active rotation
		MockEnv.reset({ isServer = true, isClient = false })
		MockEnv.requireModule("shared/Remotes").getFolder()
		local WB = MockEnv.requireModule("server/WorldBuilder")
		WB.build()
		local Clock = MockEnv.requireModule("server/PhenomenaClockService")
		-- Set virtual time to Day 2 (active phenomenon: #22 Sunken Graveyard)
		MockEnv.get().virtualClock = 1000.0 + 2 * 2400 + 60
		Clock.start()
		MockEnv.stepTime(2.5)
		local snap = Clock.getSnapshot()
		E2E.assertEq(snap.daySlot, 2)
		E2E.assertEq(snap.activePhenomenonId, "sunken_graveyard")
		local activeFolder = MockEnv.getService("Workspace"):FindFirstChild("ActivePhenomena")
		E2E.assertNotNil(activeFolder and activeFolder:FindFirstChild("Phenomenon_sunken_graveyard"), "Day 2 must deploy Sunken Graveyard into Workspace.ActivePhenomena")
	end)

	E2E.test("T3_A1_04", A1, "F32,F01", function()
		-- WorldBuilder FRUIT_SPAWN_TREES <-> WildHerbTreeService spawn & prompt claim
		MockEnv.reset({ isServer = true, isClient = false })
		MockEnv.requireModule("shared/Remotes").getFolder()
		local WB = MockEnv.requireModule("server/WorldBuilder")
		WB.build()
		local WF = MockEnv.requireFresh("server/WildHerbTreeService")
		local claimedFruit = nil
		WF.start(function() return 0 end, function(_plr, fDef)
			claimedFruit = fDef
		end)
		local wfFolder = MockEnv.getService("Workspace"):FindFirstChild("WildSpiritHerbs")
		E2E.assertNotNil(wfFolder)
		local firstModel = wfFolder:GetChildren()[1]
		E2E.assertNotNil(firstModel)
		local prompt = firstModel:FindFirstChildWhichIsA("ProximityPrompt", true)
		E2E.assertNotNil(prompt)
		E2E.assertEq(prompt.KeyboardKeyCode, DT.Enum.KeyCode.E)
		prompt.Triggered:Fire(MockEnv.getService("Players").LocalPlayer)
		E2E.assertNotNil(claimedFruit, "Triggering WildFruit prompt must invoke onClaim callback with fruitDef")
	end)

	E2E.test("T3_A1_05", A1, "F32,F07", function()
		-- WorldBuilder Island #0 SanctuaryDpsDummy <-> SocialCodexService damage + TitleService #138/#139
		MockEnv.reset({ isServer = true, isClient = false })
		MockEnv.requireModule("shared/Remotes").getFolder()
		local WB = MockEnv.requireModule("server/WorldBuilder")
		WB.build()
		local PDS = MockEnv.requireModule("server/PlayerDataService")
		local SCS = MockEnv.requireModule("server/SocialCodexService")
		SCS.init()
		local lp = MockEnv.getService("Players").LocalPlayer
		PDS.loadPlayer(lp)
		local world = MockEnv.getService("Workspace"):FindFirstChild("TarosWorld")
		local dummy = world and world:FindFirstChild("SanctuaryDpsDummy", true)
		E2E.assertNotNil(dummy, "WorldBuilder Island #0 must create SanctuaryDpsDummy")
		local pos = dummy:GetPivot().Position
		E2E.assertTrue(SCS.damageDummyInRadius(lp, pos, 18, 12000, true, false, "TestCombo"))
		local prof = PDS.getSession(lp).profile
		E2E.assertTrue(prof.unlockedTitles["t138"] == true and prof.unlockedTitles["t139"] == true, "Damaging built #0 SanctuaryDpsDummy must unlock #138 and #139")
	end)

	E2E.test("T3_A1_06", A1, "F32,F28", function()
		-- WorldBuilder ISLAND_BOSS_SPAWNS <-> EnemyAIServer <-> BossArchetypeConfig <-> QuestGiverAtlas
		MockEnv.reset({ isServer = true, isClient = false })
		MockEnv.requireModule("shared/Remotes").getFolder()
		local WB = MockEnv.requireModule("server/WorldBuilder")
		WB.build()
		local BAC = MockEnv.requireModule("shared/BossArchetypeConfig")
		local Atlas = MockEnv.requireModule("shared/QuestGiverAtlas")
		for _, idx in ipairs({ 1, 3, 6, 10, 15, 20 }) do
			local bossPos = WB.ISLAND_BOSS_SPAWNS[idx]
			local boss = E2E.spawnEnemyHelper(idx, true, bossPos)
			E2E.assertNotNil(boss, "Failed to spawn boss at WorldBuilder island #" .. idx)
			local atl = Atlas.getByFirstSeaIndex(idx)
			E2E.assertEq(
				boss.archetypeFamily or BAC.ISLAND_BOSS_FAMILY[idx],
				atl.ArchetypeDropFamily,
				"Spawned Boss archetypeFamily on #" .. idx .. " must match QuestGiverAtlas"
			)
		end
	end)
end

-- ============================================================================
-- AREA 2 INTERACTIONS (6)
-- ============================================================================
local function runArea2()
	E2E.test("T3_A2_01", A2, "F29,F31", function()
		-- BootScreenActive == true buffers QuestAndApothecaryUI OnboardingSync("FirstJoinFocus") until false!
		MockEnv.reset({ isServer = true, isClient = true })
		local Remotes = MockEnv.requireModule("shared/Remotes")
		Remotes.getFolder()
		MockEnv.setRunContext(false, true, true)
		local lp = MockEnv.getService("Players").LocalPlayer
		local ws = MockEnv.getService("Workspace")
		local QUI = MockEnv.requireModule("client/QuestAndApothecaryUI")
		QUI.init()
		local compassCalls = 0
		QUI.bindCallbacks(function() end, function() compassCalls += 1 end, function() end)
		lp:SetAttribute("BootScreenActive", true)
		local bootCamCf = DT.CFrame.new(123, 45, 67)
		ws.CurrentCamera.CameraType = DT.Enum.CameraType.Scriptable
		ws.CurrentCamera.CFrame = bootCamCf
		Remotes.getEvent("OnboardingSync"):FireClient(lp, {
			kind = "FirstJoinFocus",
			spawnPos = DT.Vector3.new(-7500, 10, 4000),
			targetPos = DT.Vector3.new(-7480, 10, 4000),
			showPierBeam = true,
		})
		for _ = 1, 3 do MockEnv.stepTime(0.05) end
		E2E.assertTrue((ws.CurrentCamera.CFrame.Position - bootCamCf.Position).Magnitude < 1, "FirstJoinFocus camera must be buffered while BootScreenActive == true")
		E2E.assertEq(compassCalls, 0, "FirstJoinFocus onCompassTarget must be buffered while BootScreenActive == true")
		E2E.assertNil(ws:FindFirstChild("OnboardingBeamStart"), "OnboardingBeamStart must be deferred while BootScreenActive == true")
		-- Exit boot screen -> buffered FirstJoinFocus executes immediately!
		lp:SetAttribute("BootScreenActive", false)
		for _ = 1, 3 do MockEnv.stepTime(0.05) end
		E2E.assertGte(compassCalls, 1, "Buffered FirstJoinFocus must invoke onCompassTarget once BootScreenActive becomes false")
		E2E.assertNotNil(ws:FindFirstChild("OnboardingBeamStart"), "Buffered FirstJoinFocus must spawn OnboardingBeamStart once BootScreenActive becomes false")
		E2E.assertTrue((ws.CurrentCamera.CFrame.Position - bootCamCf.Position).Magnitude > 10, "Buffered FirstJoinFocus must frame camera toward Sergeant Dunn")
	end)

	E2E.test("T3_A2_02", A2, "F29,F08", function()
		-- HudAndMenus hides TarosHud while BootScreenActive == true and restores on false
		local ctx = E2E.bootClientHud({ device = "desktop" })
		ctx.player:SetAttribute("BootScreenActive", true)
		MockEnv.flushDefer()
		E2E.assertFalse(ctx.tarosHud.Enabled == true, "TarosHud must hide while BootScreenActive == true")
		ctx.player:SetAttribute("BootScreenActive", false)
		MockEnv.flushDefer()
		E2E.assertTrue(ctx.tarosHud.Enabled == true, "TarosHud must re-enable when BootScreenActive == false")
	end)

	E2E.test("T3_A2_03", A2, "F30,F19", function()
		-- Main.client suppresses combat/menu inputs while BootScreenActive == true
		MockEnv.reset({ isServer = true, isClient = true })
		MockEnv.requireModule("shared/Remotes").getFolder()
		MockEnv.setViewport(1920, 1080, nil, DT.Enum.PreferredInput.KeyboardAndMouse, false)
		MockEnv.setRunContext(false, true, true)
		local lp = MockEnv.getService("Players").LocalPlayer
		lp:SetAttribute("BootScreenActive", true)
		MockEnv.runScript("client/Main")
		MockEnv.flushDefer()
		MockEnv.clearRemoteLogs()
		MockEnv.pressKey(DT.Enum.KeyCode.Z)
		MockEnv.pressKey(DT.Enum.KeyCode.B)
		MockEnv.pressKey(DT.Enum.KeyCode.R)
		E2E.assertEq(#MockEnv.getRemoteLogs("CombatAction", "C2S"), 0, "Main.client must suppress combat keys while BootScreenActive == true")
	end)

	E2E.test("T3_A2_04", A2, "F31,F06", function()
		-- BootAction EnterWorld -> bootEntered=true -> RecordIslandDiscovery updates lastIslandId -> persists across rejoin!
		E2E.bootFullServer()
		local PDS = MockEnv.requireModule("server/PlayerDataService")
		local Remotes = MockEnv.requireModule("shared/Remotes")
		local bootEv = Remotes.getFolder():FindFirstChild("BootAction")
		E2E.assertNotNil(bootEv, "BootAction remote missing")
		local lp = MockEnv.getService("Players").LocalPlayer
		bootEv:FireServer({ action = "EnterWorld", fastMode = false })
		Remotes.getEvent("SocialCodexAction"):FireServer({ action = "RecordIslandDiscovery", islandId = "whisper_marsh" })
		E2E.assertEq(PDS.getSession(lp).profile.lastIslandId, "whisper_marsh", "Post-boot island arrival must update lastIslandId")
		E2E.assertEq(lp:GetAttribute("LastIslandId"), "whisper_marsh")
		PDS.savePlayer(lp, true)
		PDS.unloadPlayer(lp)
		PDS.loadPlayer(lp)
		E2E.assertEq(PDS.getSession(lp).profile.lastIslandId, "whisper_marsh", "Updated lastIslandId must survive DataStore rejoin")
	end)

	E2E.test("T3_A2_05", A2, "F31,F25", function()
		-- Saved Sea 2 player clicking EnterWorld with Sea2PlaceId > 0 -> SeaRouterService.routeToSavedSea -> savePlayer + MemoryStore + TeleportAsync
		E2E.bootFullServer()
		local ws = MockEnv.getService("Workspace")
		ws:SetAttribute("Sea2PlaceId", 77002)
		local PDS = MockEnv.requireModule("server/PlayerDataService")
		local Remotes = MockEnv.requireModule("shared/Remotes")
		local bootEv = Remotes.getFolder():FindFirstChild("BootAction")
		E2E.assertNotNil(bootEv, "BootAction remote missing")
		local lp = MockEnv.getService("Players").LocalPlayer
		PDS.getSession(lp).profile.currentSeaId = 2
		local writesBefore = MockEnv.get().dataStoreWrites
		bootEv:FireServer({ action = "EnterWorld" })
		E2E.assertTrue(MockEnv.get().dataStoreWrites > writesBefore, "Saved Sea 2 routing must save profile before teleport")
		E2E.assertEq(#MockEnv.get().teleportLog, 1, "Saved Sea 2 EnterWorld must invoke TeleportAsync")
		E2E.assertEq(MockEnv.get().teleportLog[1].placeId, 77002)
	end)

	E2E.test("T3_A2_06", A2, "F31,F25", function()
		-- Saved Sea 3 player clicking EnterWorld with Sea3PlaceId == 0 -> Studio fallback spawn at First-Sea lastIslandId + Sea 3 banner!
		E2E.bootFullServer()
		local PDS = MockEnv.requireModule("server/PlayerDataService")
		local Remotes = MockEnv.requireModule("shared/Remotes")
		local bootEv = Remotes.getFolder():FindFirstChild("BootAction")
		E2E.assertNotNil(bootEv, "BootAction remote missing")
		local lp = MockEnv.getService("Players").LocalPlayer
		local sess = PDS.getSession(lp)
		sess.profile.currentSeaId = 3
		sess.profile.lastIslandId = "stonewall_fort"
		MockEnv.clearRemoteLogs()
		bootEv:FireServer({ action = "EnterWorld" })
		E2E.assertEq(#MockEnv.get().teleportLog, 0, "Studio PlaceId==0 must not call TeleportAsync")
		local replies = MockEnv.getRemoteLogs("BootAction", "S2C")
		E2E.assertGte(#replies, 1, "Must reply with Entered + Studio fallback banner")
		E2E.assertEq(replies[1].args[1].studioFallbackSeaId, 3)
		E2E.assertContains(tostring(replies[1].args[1].statusText or ""), "3")
	end)
end

-- ============================================================================
-- AREA 3 INTERACTIONS (6)
-- ============================================================================
local function runArea3()
	E2E.test("T3_A3_01", A3, "F17", function()
		-- CombatConfig + EquipmentStatAggregator + PlayerDataService + StateSync (3 -> 7 dodges with Herabergen + Khamsin)
		MockEnv.reset({ isServer = true, isClient = false })
		MockEnv.requireModule("shared/Remotes").getFolder()
		local PDS = MockEnv.requireModule("server/PlayerDataService")
		local lp = MockEnv.getService("Players").LocalPlayer
		PDS.loadPlayer(lp)
		local sess = PDS.getSession(lp)
		sess.profile.equippedAccessoryId = "acc_brass_eye"
		sess.profile.activeRelicId = "relic_khamsin_hourglass"
		PDS.applyDerivedStats(lp, false)
		MockEnv.clearRemoteLogs()
		PDS.syncClient(lp)
		local sync = MockEnv.getRemoteLogs("StateSync", "S2C")[1].args[1]
		E2E.assertEq(sync.maxForesightDodges, 7, "Base 3 + Herabergen(+3) + Khamsin(+1) must sync maxForesightDodges == 7")
		E2E.assertEq(sync.aggregatedEquip.bonusInstinctDodges, 4)
	end)

	E2E.test("T3_A3_02", A3, "F17,F11", function()
		-- EquipmentStatAggregator output -> ItemTooltipComponent.renderCapBar live display
		MockEnv.reset({ isServer = false, isClient = true })
		local ESA = MockEnv.requireModule("shared/EquipmentStatAggregator")
		local Tooltip = MockEnv.requireModule("client/ItemTooltipComponent")
		local agg = ESA.recalculate({ equippedAccessoryId = "acc_brass_eye", activeRelicId = "relic_khamsin_hourglass" })
		local bar = Tooltip.renderCapBar(MockEnv.getEnv().Instance.new("Frame"), agg)
		local textAll = ""
		for _, d in ipairs(bar:GetDescendants()) do
			if d.ClassName == "TextLabel" then textAll ..= " " .. tostring(d.Text or "") end
		end
		E2E.assertContains(textAll, "+4", "Cap bar must display live +4 bonus dodges")
		E2E.assertContains(textAll, "+4", "Cap bar must display +4 dodge cap")
	end)

	E2E.test("T3_A3_03", A3, "F18,F04,F05", function()
		-- Main.server Power Bomb (1.75s) -> HudAndMenus CounterQueued -> VfxController real schemas + zero-glow + valid haptics
		E2E.bootFullServer({ isClient = true })
		local PDS = MockEnv.requireModule("server/PlayerDataService")
		local Remotes = MockEnv.requireModule("shared/Remotes")
		local lp = MockEnv.getService("Players").LocalPlayer
		lp.Character:PivotTo(DT.CFrame.new(3000, 10, 3000))
		local attacker = MockEnv.createPlayer(3303, "PowerBombAttacker", { position = DT.Vector3.new(3000, 10, 3003), fireAdded = true })
		attacker.Character:PivotTo(DT.CFrame.lookAt(DT.Vector3.new(3000, 10, 3003), DT.Vector3.new(3000, 10, 3000)))
		local dSess = PDS.getSession(lp)
		local aSess = PDS.getSession(attacker)
		E2E.assertNotNil(dSess and aSess, "Both defender and attacker sessions must load")
		local dHum = lp.Character:FindFirstChildOfClass("Humanoid")
		dHum.MaxHealth = 50000
		dHum.Health = 50000
		dSess.hp = 50000
		dSess.maxHp = 50000
		aSess.comboStep = 4
		aSess.lastSwingTime = MockEnv.get().virtualClock - 0.5

		-- Init client HudAndMenus & VfxController listening on CombatFeedback
		MockEnv.setViewport(1920, 1080, nil, DT.Enum.PreferredInput.KeyboardAndMouse, false)
		local Hud = MockEnv.requireModule("client/HudAndMenus")
		Hud.init()
		Hud.updateState(E2E.makeSampleState({ activeHotbarSlot = 2 }))
		local Vfx = MockEnv.requireModule("client/VfxController")
		local cfEv = Remotes.getEvent("CombatFeedback")
		cfEv.OnClientEvent:Connect(function(payload)
			Vfx.handleFeedback(payload)
		end)

		local S = MockEnv.get()
		MockEnv.clearRemoteLogs()
		local hapticsBefore = #S.hapticLog
		local soundsBefore = #S.soundLog
		local t0 = S.virtualClock

		-- Attacker executes 5th-hit Power Bomb on defender lp
		MockEnv.setLocalPlayer(attacker)
		Remotes.getEvent("CombatAction"):FireServer({ action = "Melee", targetPos = DT.Vector3.new(3000, 10, 3000) })
		MockEnv.setLocalPlayer(lp)

		E2E.assertGte((dSess.stunUntil or 0) - t0, 1.65, "Main.server Power Bomb must inflict 1.75s BUFFERED_STUN_SEC (F18)")

		local sawBufferedStun, sawStep5Swing, sawDmgNum = false, false, false
		local toDeliver = {}
		for _, r in ipairs(MockEnv.getRemoteLogs("CombatFeedback", "S2C")) do
			local p = r.args[1]
			if type(p) == "table" then
				if p.kind == "BufferedStun" and (tonumber(p.duration) or 0) >= 1.65 then sawBufferedStun = true end
				if p.kind == "MeleeSwing" and p.comboStep == 5 and p.shockwave == true then sawStep5Swing = true end
				if p.kind == "DamageNumber" and (tonumber(p.amount) or 0) > 0 then sawDmgNum = true end
				if r.player == lp then
					table.insert(toDeliver, p)
				end
			end
		end
		E2E.assertTrue(sawBufferedStun, "Power Bomb must broadcast CombatFeedback BufferedStun (duration >= 1.65)")
		E2E.assertTrue(sawStep5Swing, "Power Bomb must broadcast CombatFeedback MeleeSwing (comboStep=5, shockwave=true)")
		E2E.assertTrue(sawDmgNum, "Power Bomb must broadcast CombatFeedback DamageNumber (amount > 0)")
		for _, p in ipairs(toDeliver) do
			cfEv:FireClient(lp, p)
		end

		-- Defender queues [Z] counter while stunned -> HudAndMenus flashes [COUNTER QUEUED]
		dSess.activeHotbarSlot = 2
		dSess.profile.activeHerbId = "phoenix"
		dSess.profile.masteryArchive["fruit:phoenix"] = 300
		dSess.energy = dSess.maxEnergy
		Remotes.getEvent("CombatAction"):FireServer({ action = "Skill", key = "Z" })
		MockEnv.flushDefer()
		E2E.assertEq(dSess.bufferedCounterKey, "Z", "Stunned defender must queue [Z] buffered counter")
		local tarosHud = lp.PlayerGui:FindFirstChild("TarosHud")
		local w = E2E.findTarosHudWidgets(tarosHud)
		local sawQueuedHud = false
		for _, d in ipairs((w.skillStackFrame or tarosHud):GetDescendants()) do
			if (d.ClassName == "TextLabel" or d.ClassName == "TextButton") and E2E.isEffectivelyVisible(d) then
				if string.find(string.upper(tostring(d.Text or "")), "COUNTER QUEUED", 1, true) then
					sawQueuedHud = true
					break
				end
			end
		end
		E2E.assertTrue(sawQueuedHud, "HudAndMenus must display visible [COUNTER QUEUED] indicator on CounterQueued feedback")

		-- Verify real VfxController DamageNumber & ShinmeiErasure schemas (F04 & F05)
		Vfx.handleFeedback({ kind = "DamageNumber", position = DT.Vector3.new(3000, 12, 3000), amount = 420, isCrit = true, label = "POWER BOMB!" })
		Vfx.handleFeedback({ kind = "ShinmeiErasure", position = DT.Vector3.new(3000, 10, 3000) })
		E2E.assertTrue(#S.hapticLog > hapticsBefore, "Power Bomb + ShinmeiErasure VFX must emit HapticEffects")
		E2E.assertTrue(#S.soundLog > soundsBefore, "Power Bomb + ShinmeiErasure VFX must play non-vocal foley sounds")
		local sawPowerBombHaptic, sawHeavyImpactHaptic = false, false
		for _, h in ipairs(S.hapticLog) do
			E2E.assertNeq(h.name, "TarosHaptic_GameplayExplosion", "Forbidden GameplayExplosion haptic emitted (F04)")
			if h.name == "TarosHaptic_PowerBomb" then sawPowerBombHaptic = true end
			if h.name == "TarosHaptic_HeavyImpact" then sawHeavyImpactHaptic = true end
		end
		E2E.assertTrue(sawPowerBombHaptic, "Power Bomb must emit TarosHaptic_PowerBomb")
		E2E.assertTrue(sawHeavyImpactHaptic, "ShinmeiErasure must emit TarosHaptic_HeavyImpact (F04)")
		local ws = MockEnv.getService("Workspace")
		local vfxPool = (ws.CurrentCamera and ws.CurrentCamera:FindFirstChild("TarosVfxPool")) or ws:FindFirstChild("TarosVfxPool")
		local saw420 = false
		if vfxPool then
			for _, d in ipairs(vfxPool:GetDescendants()) do
				if d.ClassName == "TextLabel" and string.find(tostring(d.Text or ""), "420", 1, true) then
					saw420 = true
					break
				end
			end
		end
		E2E.assertTrue(saw420, "VfxController DamageNumber must render '420' inside TarosVfxPool (CurrentCamera)")
		E2E.assertEq(#MockEnv.scanTreeViolations(ws).glowingText, 0, "Workspace VFX must remain zero-glow")
		E2E.assertEq(#S.violations.glowingText, 0, "Zero write-time glowing text violations (F05)")
	end)

	E2E.test("T3_A3_04", A3, "F16,F28", function()
		-- LagCompService ring-buffer Heartbeat sampling + validateHitSphere across moving target
		MockEnv.reset({ isServer = true, isClient = false })
		local LagComp = MockEnv.requireModule("server/LagCompService")
		LagComp.init()
		local atk = MockEnv.getService("Players").LocalPlayer
		local tgt = MockEnv.createPlayer(3304, "Runner", { position = DT.Vector3.new(0, 5, 0) })
		-- Record 10 ticks at (0,5,0)
		for _ = 1, 10 do MockEnv.stepHeartbeat(1 / 60) end
		-- Runner dashes to (14,5,0)
		tgt.Character:PivotTo(DT.CFrame.new(14, 5, 0))
		MockEnv.stepHeartbeat(1 / 60)
		-- Legit player (0.32s RTT = 0.16s one-way) lands rewound hit; spoofer (0.52s RTT = 0.26s) is rejected!
		atk._networkPing = 0.32
		E2E.assertTrue(LagComp.validateHitSphere(atk, tgt, DT.Vector3.new(0, 5, 0), 4), "Legit 0.16s player must land rewound hit")
		atk._networkPing = 0.52
		E2E.assertFalse(LagComp.validateHitSphere(atk, tgt, DT.Vector3.new(0, 5, 0), 4), "Spoofed 0.26s player must be rejected")
	end)

	E2E.test("T3_A3_05", A3, "F17,F19", function()
		-- Client [R] Parry -> Server Parry window (0.28s) -> incoming PvP strike at +0.26s reflects 65% & staggers attacker
		E2E.bootFullServer()
		local PDS = MockEnv.requireModule("server/PlayerDataService")
		local Remotes = MockEnv.requireModule("shared/Remotes")
		local defender = MockEnv.getService("Players").LocalPlayer
		local attacker = MockEnv.createPlayer(3305, "ParryAttacker", { position = DT.Vector3.new(3000, 10, 3003), fireAdded = true })
		defender.Character:PivotTo(DT.CFrame.new(3000, 10, 3000))
		attacker.Character:PivotTo(DT.CFrame.new(3000, 10, 3003))
		Remotes.getEvent("CombatAction"):FireServer({ action = "Parry" })
		MockEnv.advanceClock(0.26) -- Inside 0.28s window (would fail old 0.24s!)
		local aHum = attacker.Character:FindFirstChildOfClass("Humanoid")
		local aHp0 = aHum.Health
		MockEnv.setLocalPlayer(attacker)
		Remotes.getEvent("CombatAction"):FireServer({ action = "Melee", targetPos = DT.Vector3.new(3000, 10, 3000) })
		E2E.assertTrue(aHum.Health < aHp0, "Parry at +0.26s inside 0.28s window must reflect damage back to attacker")
		E2E.assertEq(PDS.getSession(defender).profile.parriesLanded, 1, "Successful parry must increment parriesLanded")
	end)

	E2E.test("T3_A3_06", A3, "F19,F18", function()
		-- Client [B] HoldBlock -> Server IsBlocking attribute -> release [B] clears IsBlocking + Desktop [B] BLOCK legend (F19)
		E2E.bootFullServer({ isClient = true })
		MockEnv.setViewport(1920, 1080, nil, DT.Enum.PreferredInput.KeyboardAndMouse, false)
		MockEnv.runScript("client/Main")
		MockEnv.flushDefer()
		local lp = MockEnv.getService("Players").LocalPlayer
		MockEnv.clearRemoteLogs()
		MockEnv.pressKey(DT.Enum.KeyCode.B)
		local sawStart = false
		for _, r in ipairs(MockEnv.getRemoteLogs("CombatAction", "C2S")) do
			if r.args[1] and (r.args[1].action == "BlockStart" or (r.args[1].action == "HoldBlock" and r.args[1].active == true)) then
				sawStart = true
			end
		end
		E2E.assertTrue(sawStart, "Pressing [B] in client/Main must fire CombatAction BlockStart")
		E2E.assertEq(lp:GetAttribute("IsBlocking"), true, "BlockStart must replicate IsBlocking=true on Player")
		E2E.assertEq(lp.Character:GetAttribute("IsBlocking"), true, "BlockStart must replicate IsBlocking=true on Character")

		MockEnv.clearRemoteLogs()
		MockEnv.releaseKey(DT.Enum.KeyCode.B)
		local sawStop = false
		for _, r in ipairs(MockEnv.getRemoteLogs("CombatAction", "C2S")) do
			if r.args[1] and (r.args[1].action == "BlockStop" or (r.args[1].action == "HoldBlock" and r.args[1].active == false)) then
				sawStop = true
			end
		end
		E2E.assertTrue(sawStop, "Releasing [B] in client/Main must fire CombatAction BlockStop")
		E2E.assertEq(lp:GetAttribute("IsBlocking"), false, "BlockStop must replicate IsBlocking=false on Player")
		E2E.assertEq(lp.Character:GetAttribute("IsBlocking"), false, "BlockStop must replicate IsBlocking=false on Character")

		-- Verify visible Desktop [B] BLOCK legend (excludes hidden mobileCluster)
		local Hud = MockEnv.requireModule("client/HudAndMenus")
		local tarosHud = lp.PlayerGui:FindFirstChild("TarosHud")
		E2E.assertNotNil(tarosHud, "TarosHud missing")
		local function hasVisibleBlockLegend(root)
			for _, d in ipairs(root:GetDescendants()) do
				if (d.ClassName == "TextLabel" or d.ClassName == "TextButton") and E2E.isEffectivelyVisible(d) then
					local upper = string.upper(tostring(d.Text or ""))
					if string.find(upper, "[B]", 1, true) and string.find(upper, "BLOCK", 1, true) then
						return true
					end
				end
			end
			return false
		end
		local foundLegend = hasVisibleBlockLegend(tarosHud)
		if not foundLegend then
			for _, mName in ipairs({ "Settings", "Powers" }) do
				Hud.openModal(mName)
				MockEnv.flushDefer()
				if hasVisibleBlockLegend(tarosHud) then
					foundLegend = true
				end
				Hud.closeModal()
				if foundLegend then break end
			end
		end
		E2E.assertTrue(foundLegend, "F19: Desktop HUD or Settings/Powers must display visible '[B] BLOCK' legend")
	end)
end

-- ============================================================================
-- AREA 4 INTERACTIONS (6)
-- ============================================================================
local function runArea4()
	E2E.test("T3_A4_01", A4, "F20", function()
		-- Default locked Geppo -> LearnAirStep at #2 -> DataStore save/rejoin -> Geppo succeeds & deducts 8 energy
		E2E.bootFullServer()
		local PDS = MockEnv.requireModule("server/PlayerDataService")
		local Islands = MockEnv.requireModule("shared/Islands")
		local Remotes = MockEnv.requireModule("shared/Remotes")
		local lp = MockEnv.getService("Players").LocalPlayer
		local sess = PDS.getSession(lp)
		E2E.assertEq(sess.profile.airJumpUnlocked, false, "Must start locked")
		sess.energy = 100
		Remotes.getEvent("CombatAction"):FireServer({ action = "AirStep" })
		E2E.assertEq(sess.energy, 100, "Locked Geppo must fail")
		sess.profile.verits = 20000
		local isl2 = Islands.getByIndex(2)
		lp.Character:PivotTo(DT.CFrame.new(isl2.center.X, isl2.center.Y + 4, isl2.center.Z))
		Remotes.getEvent("PathwayAction"):FireServer({ action = "LearnAirStep" })
		E2E.assertEq(sess.profile.airJumpUnlocked, true)
		PDS.savePlayer(lp, true)
		PDS.unloadPlayer(lp)
		PDS.loadPlayer(lp)
		local sess2 = PDS.getSession(lp)
		E2E.assertEq(sess2.profile.airJumpUnlocked, true, "Geppo unlock must survive rejoin")
		sess2.energy = 100
		Remotes.getEvent("CombatAction"):FireServer({ action = "AirStep" })
		E2E.assertEq(sess2.energy, 92, "Unlocked Geppo after rejoin must deduct 8 energy")
	end)

	E2E.test("T3_A4_02", A4, "F20", function()
		-- Default locked Flash-Step -> LearnFlashStep at #3 -> DataStore save/rejoin -> FlashStep succeeds
		E2E.bootFullServer()
		local PDS = MockEnv.requireModule("server/PlayerDataService")
		local Islands = MockEnv.requireModule("shared/Islands")
		local Remotes = MockEnv.requireModule("shared/Remotes")
		local lp = MockEnv.getService("Players").LocalPlayer
		local sess = PDS.getSession(lp)
		E2E.assertEq(sess.profile.flashStepUnlocked, false, "FlashStep must start locked")
		sess.profile.verits = 120000
		local isl3 = Islands.getByIndex(3)
		lp.Character:PivotTo(DT.CFrame.new(isl3.center.X, isl3.center.Y + 4, isl3.center.Z))
		Remotes.getEvent("FeatureAction"):FireServer({ action = "LearnFlashStep" })
		E2E.assertEq(sess.profile.flashStepUnlocked, true)
		PDS.savePlayer(lp, true)
		PDS.unloadPlayer(lp)
		PDS.loadPlayer(lp)
		local sess2 = PDS.getSession(lp)
		E2E.assertEq(sess2.profile.flashStepUnlocked, true, "FlashStep unlock must survive rejoin")
		sess2.energy = 100
		lp.Character:PivotTo(DT.CFrame.new(500, 120, 500))
		Remotes.getEvent("FeatureAction"):FireServer({ action = "FlashStep", targetPos = DT.Vector3.new(540, 120, 500) })
		E2E.assertEq(sess2.energy, 88)
	end)

	E2E.test("T3_A4_03", A4, "F21,F22", function()
		-- Grapple [X] SkySlam + Pathway M1 inheritance + #3 Blacksmith +2 Temper combined scaling!
		local function castSkySlam(temperedStars, pathwayId)
			E2E.bootFullServer()
			local PDS = MockEnv.requireModule("server/PlayerDataService")
			local Remotes = MockEnv.requireModule("shared/Remotes")
			local lp = MockEnv.getService("Players").LocalPlayer
			local sess = PDS.getSession(lp)
			sess.profile.ownedGrapple = true
			sess.profile.equippedWeapon = "harbor_grapple"
			sess.profile.masteryArchive["weapon:harbor_grapple"] = 125
			sess.profile.weaponTemperLevel["harbor_grapple"] = temperedStars
			sess.profile.activePathwayId = pathwayId
			sess.profile.pathwayRank = if pathwayId then 7 else 10
			sess.profile.stats.Sword = 200
			sess.profile.stats.PathwaySpirituality = 400
			sess.energy = 200
			lp.Character:PivotTo(DT.CFrame.new(1000, 120, 1000))
			local enemy = E2E.spawnEnemyHelper(1, false, DT.Vector3.new(1020, 120, 1000))
			E2E.assertNotNil(enemy)
			enemy.humanoid.MaxHealth = 20000
			enemy.humanoid.Health = 20000
			Remotes.getEvent("GrappleCast"):FireServer({ action = "SkySlam", targetPos = DT.Vector3.new(1020, 120, 1000) })
			MockEnv.advanceClock(0.5)
			return 20000 - enemy.humanoid.Health
		end
		local base = castSkySlam(0, nil)
		local boosted = castSkySlam(2, "seer_of_fog")
		E2E.assertTrue(base > 0, "Base SkySlam must deal damage")
		E2E.assertTrue(boosted > base, string.format("Pathway + Tempered SkySlam (%g) must exceed untempered mortal (%g)", boosted, base))
	end)

	E2E.test("T3_A4_04", A4, "F21", function()
		-- Client GrappleController + Main.client: pressing Z/X with Grapple equipped fires GrappleCast ONLY (0 CombatAction double-casts!)
		MockEnv.reset({ isServer = true, isClient = true })
		local Remotes = MockEnv.requireModule("shared/Remotes")
		Remotes.getFolder()
		MockEnv.setViewport(1920, 1080, nil, DT.Enum.PreferredInput.KeyboardAndMouse, false)
		MockEnv.setRunContext(false, true, true)
		local lp = MockEnv.getService("Players").LocalPlayer
		local ws = MockEnv.getService("Workspace")
		lp.Character:PivotTo(DT.CFrame.new(0, 10, 0))
		ws.CurrentCamera.CFrame = DT.CFrame.lookAt(DT.Vector3.new(0, 12, 5), DT.Vector3.new(0, 12, -40))
		local targetPart = MockEnv.getEnv().Instance.new("Part")
		targetPart.Name = "GrappleWall"
		targetPart.Size = DT.Vector3.new(20, 20, 4)
		targetPart.Position = DT.Vector3.new(0, 12, -40)
		targetPart.Anchored = true
		targetPart.CanQuery = true
		targetPart.Parent = ws
		MockEnv.runScript("client/Main")
		MockEnv.flushDefer()
		Remotes.getEvent("StateSync"):FireClient(lp, E2E.makeSampleState({
			activeHotbarSlot = 3,
			profile = {
				ownedGrapple = true,
				equippedWeapon = "harbor_grapple",
				masteryArchive = { ["weapon:harbor_grapple"] = 30 },
			},
		}))
		MockEnv.flushDefer()
		MockEnv.advanceClock(10)
		for _, pair in ipairs({
			{ kc = DT.Enum.KeyCode.Z, expectAction = "ZipBlitz" },
			{ kc = DT.Enum.KeyCode.X, expectAction = "SkySlam" },
		}) do
			MockEnv.clearRemoteLogs()
			MockEnv.pressKey(pair.kc)
			MockEnv.releaseKey(pair.kc)
			local grappleCasts = 0
			for _, r in ipairs(MockEnv.getRemoteLogs("GrappleCast", "C2S")) do
				if r.args[1] and r.args[1].action == pair.expectAction then
					grappleCasts += 1
				end
			end
			E2E.assertGte(grappleCasts, 1, "Grapple [" .. pair.kc.Name .. "] must fire GrappleCast " .. pair.expectAction)
			local combatSkills = 0
			for _, r in ipairs(MockEnv.getRemoteLogs("CombatAction", "C2S")) do
				if r.args[1] and r.args[1].action == "Skill" then combatSkills += 1 end
			end
			E2E.assertEq(combatSkills, 0, "Grapple [" .. pair.kc.Name .. "] must not double-cast CombatAction Skill")
		end
	end)

	E2E.test("T3_A4_05", A4, "F22", function()
		-- Blacksmith +3 Temper (mastery 150) -> unified bonusPct across MasteryConfig & EquipmentStatAggregator
		E2E.bootFullServer()
		local PDS = MockEnv.requireModule("server/PlayerDataService")
		local MC = MockEnv.requireModule("shared/MasteryConfig")
		local ESA = MockEnv.requireModule("shared/EquipmentStatAggregator")
		local Islands = MockEnv.requireModule("shared/Islands")
		local Remotes = MockEnv.requireModule("shared/Remotes")
		local lp = MockEnv.getService("Players").LocalPlayer
		local sess = PDS.getSession(lp)
		sess.profile.ownedWeapons = { cutlass = true }
		sess.profile.equippedWeapon = "cutlass"
		sess.profile.masteryArchive["weapon:cutlass"] = 150
		sess.profile.verits = 500000
		sess.profile.tarots = 500
		local isl3 = Islands.getByIndex(3)
		lp.Character:PivotTo(DT.CFrame.new(isl3.center.X, isl3.center.Y + 4, isl3.center.Z))
		for _ = 1, 3 do
			Remotes.getEvent("BlacksmithAction"):FireServer({ action = "TemperWeapon", weaponId = "cutlass" })
		end
		E2E.assertEq(sess.profile.weaponTemperLevel["cutlass"], 3)
		local split = MC.computeSplitScalingBonus(150, 0, 3)
		local agg = ESA.recalculate(sess.profile)
		E2E.assertNear(split.temperBonus, 0.09, 1e-4, "MasteryConfig +3 temperBonus must equal 0.09")
		E2E.assertNear((agg.temperDamageBonusPct or 0), 9, 0.1, "EquipmentStatAggregator +3 temperDamageBonusPct must match 9%")
	end)

	E2E.test("T3_A4_06", A4, "F22,F28", function()
		-- PlayerDataService.grantCharacterXp mastery gain unlocks Slot [3] weapon [X] skill dynamically
		E2E.bootFullServer()
		local PDS = MockEnv.requireModule("server/PlayerDataService")
		local WC = MockEnv.requireModule("shared/WeaponsCatalog")
		local Remotes = MockEnv.requireModule("shared/Remotes")
		local lp = MockEnv.getService("Players").LocalPlayer
		local sess = PDS.getSession(lp)
		local wpn = WC.getWeapon("cutlass")
		sess.profile.ownedWeapons["cutlass"] = true
		sess.profile.equippedWeapon = "cutlass"
		sess.profile.masteryArchive["weapon:cutlass"] = math.max(1, wpn.xMastery - 1)
		sess.activeHotbarSlot = 3
		sess.energy = sess.maxEnergy -- Stay within Lv 1 maxEnergy (100) so grantCharacterXp never clamps energy down
		local energyBeforeLocked = sess.energy
		Remotes.getEvent("CombatAction"):FireServer({ action = "Skill", key = "X" })
		E2E.assertEq(sess.energy, energyBeforeLocked, "Must block [X] at xMastery - 1")
		-- Level up weapon mastery by +2 via grantCharacterXp
		PDS.grantCharacterXp(lp, 50, "weapon:cutlass", 2)
		E2E.assertGte(sess.profile.masteryArchive["weapon:cutlass"] or 0, wpn.xMastery, "grantCharacterXp must push cutlass mastery to >= xMastery")
		sess.energy = sess.maxEnergy
		local energyBeforeSecond = sess.energy
		E2E.assertGte(energyBeforeSecond, 30, "Must have enough energy for [X] cast")
		MockEnv.advanceClock(10)
		Remotes.getEvent("CombatAction"):FireServer({ action = "Skill", key = "X" })
		E2E.assertTrue(sess.energy < energyBeforeSecond, "Must unlock [X] and spend energy once mastery reaches xMastery")
	end)
end

-- ============================================================================
-- AREA 5 INTERACTIONS (6)
-- ============================================================================
local function runArea5()
	E2E.test("T3_A5_01", A5, "F23,GUARDRAIL", function()
		-- QuestService + EnemyAIServer + PlayerDataService: accept quest -> kill mobs -> auto-complete + level-up (+9 stat points!)
		MockEnv.reset({ isServer = true, isClient = false })
		MockEnv.requireModule("shared/Remotes").getFolder()
		local PDS = MockEnv.requireModule("server/PlayerDataService")
		local QS = MockEnv.requireModule("server/QuestService")
		local EnemyAI = MockEnv.requireModule("server/EnemyAIServer")
		QS.init()
		local lp = MockEnv.getService("Players").LocalPlayer
		PDS.loadPlayer(lp)
		local sess = PDS.getSession(lp)
		local startVerits = sess.profile.verits
		QS.handleAction(lp, { action = "Accept", islandIndex = 1, kind = "Mob" }, function() return true end)
		E2E.assertNotNil(sess.profile.activeQuest, "Lv 1 player must accept Island #1 Mob quest")
		local needed = sess.profile.activeQuest.target or 6
		for i = 1, needed do
			local mob = E2E.spawnEnemyHelper(1, false, DT.Vector3.new(10 + i * 2, 5, 0))
			EnemyAI.damageEnemy(mob, lp, mob.maxHp + 1000, "melee:combat", true)
		end
		E2E.assertNil(sess.profile.activeQuest, "Killing required mobs must auto-complete quest")
		E2E.assertTrue(sess.profile.verits > startVerits, "Completed quest must pay Verits")
		E2E.assertGte(sess.profile.level, 2, "Completing Island #1 Mob quest must level Lv 1 player to >= Lv 2")
		E2E.assertGte(sess.profile.statPoints, 9 * sess.profile.level, "Level-up must grant locked 9 stat points/level")
	end)

	E2E.test("T3_A5_02", A5, "F24", function()
		-- PotionDropResolver + PotionAlchemyService: Mortal -> Seq 8 potion -> drink -> repeat Grade-8 boss -> Distilled Arcana Cache!
		MockEnv.reset({ isServer = true, isClient = false })
		MockEnv.requireModule("shared/Remotes").getFolder()
		local PDS = MockEnv.requireModule("server/PlayerDataService")
		local PR = MockEnv.requireModule("shared/PotionRegistry")
		local PDR = MockEnv.requireModule("server/PotionDropResolver")
		local Alchemy = MockEnv.requireModule("server/PotionAlchemyService")
		local lp = MockEnv.getService("Players").LocalPlayer
		PDS.loadPlayer(lp)
		local sess = PDS.getSession(lp)
		sess.profile.activePathwayId = "seer_of_fog"
		sess.profile.pathwayRank = 9
		sess.profile.rank7MasteryPct = 100
		local recipe = PR.getRecipe(8)
		sess.profile.masteryArchive["pathway:seer_of_fog"] = math.max(60, (recipe and recipe.masteryReq) or 60)
		local s1 = PDR.resolveHumanoidKillDrops(lp, 1, true, 1.0, nil, function() return 0.001 end)
		E2E.assertNotNil(s1.fullPotionKey, "Seq 9 boss kill must award Seq 8 full potion")
		local okDrink, drinkMsg = Alchemy.drinkPotion(lp)
		E2E.assertTrue(okDrink, "Drinking looted Seq 8 potion must succeed: " .. tostring(drinkMsg))
		E2E.assertEq(sess.profile.pathwayRank, 8)
		local s2 = PDR.resolveHumanoidKillDrops(lp, 1, true, 1.0, nil, function() return 0.001 end)
		E2E.assertNil(s2.fullPotionKey, "Repeat Grade-8 boss kill as Seq 8 must NOT grant duplicate Seq 8 potion")
		E2E.assertTrue(s2.cacheAwarded == true, "Must convert duplicate to Distilled Arcana Cache")
	end)

	E2E.test("T3_A5_03", A5, "F26", function()
		-- SpiritHerbRegistry pity + Main.server FruitAction RollGacha + DataStore persistence
		E2E.bootFullServer()
		local PDS = MockEnv.requireModule("server/PlayerDataService")
		local DFR = MockEnv.requireModule("shared/Herbs/SpiritHerbRegistry")
		local Remotes = MockEnv.requireModule("shared/Remotes")
		E2E.assertNotNil(DFR.rollGachaWithPity, "SpiritHerbRegistry.rollGachaWithPity missing")
		local lp = MockEnv.getService("Players").LocalPlayer
		local sess = PDS.getSession(lp)
		sess.profile.verits = 50000000
		sess.profile.herbGachaPity = { rare = 9, legendary = 9, mythical = 9 }
		Remotes.getEvent("FruitAction"):FireServer({ action = "RollGacha" })
		E2E.assertEq(sess.profile.herbGachaPity.rare, 0, "10th server Gacha roll must trigger Rare+ pity and reset rare counter")
		PDS.savePlayer(lp, true)
		PDS.unloadPlayer(lp)
		PDS.loadPlayer(lp)
		E2E.assertNotNil(PDS.getSession(lp).profile.herbGachaPity, "herbGachaPity must persist cleanly across rejoin")
	end)

	E2E.test("T3_A5_04", A5, "F28,F09", function()
		-- Main.server ToggleBeastForm + BeastRigBuilder EditableMesh + StateSync -> HudAndMenus Desktop Zoan pill & mobileBeastBtn
		E2E.bootFullServer({ editableMeshMode = "Enabled", isClient = true })
		MockEnv.setViewport(1920, 1080, nil, DT.Enum.PreferredInput.KeyboardAndMouse, false)
		local Hud = MockEnv.requireModule("client/HudAndMenus")
		Hud.init()
		local PDS = MockEnv.requireModule("server/PlayerDataService")
		local Remotes = MockEnv.requireModule("shared/Remotes")
		local lp = MockEnv.getService("Players").LocalPlayer
		local sess = PDS.getSession(lp)
		sess.profile.activeHerbId = "phoenix"
		MockEnv.clearRemoteLogs()
		local S = MockEnv.get()
		Remotes.getEvent("FeatureAction"):FireServer({ action = "ToggleBeastForm", form = "Hybrid" })
		E2E.assertTrue(sess.beastTransformed == true, "ToggleBeastForm must activate Zoan transformation")
		E2E.assertNotNil(lp.Character:FindFirstChild("TarosBeastOverlay"), "BeastRigBuilder must mount TarosBeastOverlay on server ToggleBeastForm")
		E2E.assertGte(S.editableMeshCalls, 1, "F28: Phoenix Zoan WingPlate must instantiate EditableMesh template")
		E2E.assertGte(S.editableMeshPartCalls, 1, "F28: Phoenix Zoan WingPlate must instantiate EditableMesh MeshPart")
		local syncs = MockEnv.getRemoteLogs("StateSync", "S2C")
		E2E.assertGte(#syncs, 1, "ToggleBeastForm must broadcast StateSync")
		local lastSync = syncs[#syncs].args[1]
		E2E.assertTrue(lastSync.beastTransformed == true, "StateSync must report beastTransformed == true")
		Hud.updateState(lastSync)
		MockEnv.flushDefer()
		local w = E2E.findTarosHudWidgets(lp.PlayerGui:FindFirstChild("TarosHud"))
		E2E.assertNotNil(w.desktopZoanBtn, "F09: Desktop Zoan pill must exist")
		E2E.assertTrue(E2E.isEffectivelyVisible(w.desktopZoanBtn), "F09: Desktop Zoan pill must be visible when Zoan fruit equipped")
		E2E.assertContains(string.upper(tostring(w.desktopZoanBtn.Text or "")), "HYBRID", "Desktop Zoan pill must reflect Hybrid state from StateSync")
		E2E.assertNotNil(w.mobileBeastBtn, "F09: mobileBeastBtn must remain intact")
	end)

	E2E.test("T3_A5_05", A5, "GUARDRAIL", function()
		-- PathwayDivinerService + Day-2 #22 Pathway Eraser + LoadoutExclusivityService
		MockEnv.reset({ isServer = true, isClient = false })
		MockEnv.requireModule("shared/Remotes").getFolder()
		local PDS = MockEnv.requireModule("server/PlayerDataService")
		local Diviner = MockEnv.requireModule("server/PathwayDivinerService")
		local lp = MockEnv.getService("Players").LocalPlayer
		PDS.loadPlayer(lp)
		local sess = PDS.getSession(lp)
		sess.profile.verits = 100000
		-- Initiate first pathway (5,000 V|)
		Diviner.handleAction(lp, { action = "Initiate" }, function() return true end, function() return false end)
		E2E.assertNotNil(sess.profile.activePathwayId, "Initiate must awaken a Pathway")
		-- Erase at Day-2 #22 Sunken Graveyard
		MockEnv.advanceClock(1)
		Diviner.handleAction(lp, { action = "ErasePathway" }, function() return false end, function() return true end)
		E2E.assertNil(sess.profile.activePathwayId, "Day-2 #22 ErasePathway must clear activePathwayId cleanly")
	end)

	E2E.test("T3_A5_06", A5, "F28,F24", function()
		-- BossArchetypeConfig + QuestGiverAtlas + PotionDropResolver reagent family alignment
		MockEnv.reset({ isServer = true, isClient = false })
		MockEnv.requireModule("shared/Remotes").getFolder()
		local PDS = MockEnv.requireModule("server/PlayerDataService")
		local PDR = MockEnv.requireModule("server/PotionDropResolver")
		local BAC = MockEnv.requireModule("shared/BossArchetypeConfig")
		local Atlas = MockEnv.requireModule("shared/QuestGiverAtlas")
		local lp = MockEnv.getService("Players").LocalPlayer
		PDS.loadPlayer(lp)
		local sess = PDS.getSession(lp)
		sess.profile.activePathwayId = "seer_of_fog"
		sess.profile.pathwayRank = 9
		local expectedFamily = Atlas.getByFirstSeaIndex(3).ArchetypeDropFamily
		E2E.assertEq(expectedFamily, "Bulwark", "Island #3 QuestGiverAtlas ArchetypeDropFamily must be Bulwark")
		E2E.assertEq(BAC.ISLAND_BOSS_FAMILY[3], expectedFamily, "Island #3 BossArchetypeConfig vs QuestGiverAtlas mismatch")
		local summary = PDR.resolveHumanoidKillDrops(lp, 3, true, 1.0, nil, function() return 0.5 end)
		local matchedQty = 0
		for reagentKey, qty in pairs(summary.reagents or {}) do
			if type(reagentKey) == "string" and string.find(reagentKey, expectedFamily, 1, true) and (tonumber(qty) or 0) >= 1 then
				matchedQty += qty
			end
		end
		E2E.assertGte(matchedQty, 1, "Island #3 boss consolation drop must award >= 1 " .. expectedFamily .. " reagent")
	end)
end

-- ============================================================================
-- AREA 6 INTERACTIONS (6)
-- ============================================================================
local function runArea6()
	E2E.test("T3_A6_01", A6, "F06,F07", function()
		-- SocialCodexService #0 Dummy -> TitleService #138/#139 -> DiscoveryCodexConfig public title count rises!
		MockEnv.reset({ isServer = true, isClient = false })
		MockEnv.requireModule("shared/Remotes").getFolder()
		local PDS = MockEnv.requireModule("server/PlayerDataService")
		local SCS = MockEnv.requireModule("server/SocialCodexService")
		local DCC = MockEnv.requireModule("shared/DiscoveryCodexConfig")
		SCS.init()
		local lp = MockEnv.getService("Players").LocalPlayer
		PDS.loadPlayer(lp)
		local prof = PDS.getSession(lp).profile
		local before = DCC.computeSummary(prof).byId["Titles"].unlocked
		local pos = DT.Vector3.new(10, 5, 10)
		SCS.spawnTrainingDummy(MockEnv.getService("Workspace"), pos)
		SCS.damageDummyInRadius(lp, pos, 15, 12000, true, false)
		local after = DCC.computeSummary(prof).byId["Titles"].unlocked
		E2E.assertGte(after, before + 2, "Unlocking #138 & #139 on #0 Dummy must increment Codex public Titles by >= 2")
	end)

	E2E.test("T3_A6_02", A6, "F03,F14", function()
		-- Open Codex modal -> live SocialCodexSync updates open modal DOM in place without closing!
		local ctx = E2E.bootClientFull({ device = "mobile", width = 800, height = 360 })
		local Remotes = MockEnv.requireModule("shared/Remotes")
		local DCC = MockEnv.requireModule("shared/DiscoveryCodexConfig")
		local syncEv = Remotes.getEvent("SocialCodexSync")
		syncEv:FireClient(ctx.player, {
			codex = DCC.computeSummary(ctx.state.profile),
			claimedMilestones = {},
			mercyRemainingSec = 0,
			dummyMode = "Unarmored",
		})
		MockEnv.flushDefer()
		ctx.HudAndMenus.openModal("Codex")
		E2E.assertTrue(ctx.HudAndMenus.isModalOpen(), "Codex modal must open")
		local w = E2E.findTarosHudWidgets(ctx.tarosHud)
		E2E.assertNotNil(w.modalFrame, "Codex modalFrame missing")
		local islesTab = w.modalFrame:FindFirstChild("CodexTab_Islands", true)
			or E2E.findButtonByText(w.modalFrame, "Islands", true)
		E2E.assertNotNil(islesTab, "Codex Islands tab button missing")
		MockEnv.clickButton(islesTab)
		local function gatherModalText(frame)
			local parts = {}
			for _, d in ipairs(frame:GetDescendants()) do
				if d.ClassName == "TextLabel" or d.ClassName == "TextButton" then
					table.insert(parts, tostring(d.Text or ""))
				end
			end
			return table.concat(parts, "\n")
		end
		local textBefore = gatherModalText(w.modalFrame)
		E2E.assertNotContains(textBefore, "[UNLOCKED] #3 Iron Foundry", "Precondition: iron_foundry should start locked")
		E2E.assertNotContains(textBefore, "CLAIMED", "Precondition: codex_25 should not start CLAIMED")
		-- Push live SocialCodexSync with new discovery + claimed milestone
		ctx.state.profile.discoveredIslands["iron_foundry"] = true
		ctx.state.profile.claimedCodexMilestones["codex_25"] = true
		local updatedSummary = DCC.computeSummary(ctx.state.profile)
		syncEv:FireClient(ctx.player, {
			codex = updatedSummary,
			claimedMilestones = { codex_25 = true },
			mercyRemainingSec = 0,
			dummyMode = "Unarmored",
		})
		MockEnv.flushDefer()
		E2E.assertTrue(ctx.HudAndMenus.isModalOpen(), "Live SocialCodexSync must keep Codex modal open and refresh in place")
		local textAfter = gatherModalText(w.modalFrame)
		E2E.assertNeq(textAfter, textBefore, "Live SocialCodexSync must re-render open Codex DOM (F14)")
		E2E.assertContains(textAfter, "CLAIMED", "Live SocialCodexSync must display codex_25 CLAIMED")
		E2E.assertContains(
			textAfter,
			tostring(updatedSummary.totalUnlocked) .. " / " .. tostring(updatedSummary.totalEntries),
			"Live SocialCodexSync must update unlocked count"
		)
		E2E.assertContains(textAfter, "[UNLOCKED] #3 Iron Foundry", "Live SocialCodexSync must flip iron_foundry to [UNLOCKED]")
	end)

	E2E.test("T3_A6_03", A6, "F01,GUARDRAIL", function()
		-- Secret Order heraldry tint propagates to BoatService launched vessel + AllyService friendly-fire block
		MockEnv.reset({ isServer = true, isClient = false })
		local Remotes = MockEnv.requireModule("shared/Remotes")
		Remotes.getFolder()
		local PDS = MockEnv.requireModule("server/PlayerDataService")
		local SCS = MockEnv.requireModule("server/SocialCodexService")
		local Ally = MockEnv.requireModule("server/AllyService")
		local BS = MockEnv.requireModule("server/BoatService")
		SCS.init()
		Ally.init()
		BS.init(PDS.getSession)
		local p1 = MockEnv.getService("Players").LocalPlayer
		local p2 = MockEnv.createPlayer(6303, "OrderCrew")
		PDS.loadPlayer(p1)
		PDS.loadPlayer(p2)
		PDS.getSession(p1).profile.verits = 50000
		Remotes.getEvent("SocialCodexAction"):FireServer({ action = "CreateOrder", name = "Iron Tarot", colorId = "crimson" })
		Remotes.getEvent("SocialCodexAction"):FireServer({ action = "InviteOrder", targetUserId = p2.UserId })
		MockEnv.setLocalPlayer(p2)
		Remotes.getEvent("SocialCodexAction"):FireServer({ action = "AcceptOrder" })
		E2E.assertFalse(Ally.canDamage(p1, p2), "Secret Order members must be protected from friendly fire via AllyService")
		local ship = BS.spawnBoat("Ship_FoundryGunboat", DT.CFrame.new(8000, -3, 8000), p1)
		E2E.assertNotNil(ship)
		E2E.assertEq(ship:GetAttribute("BoatTierId"), "Ship_FoundryGunboat", "Must build real Ship_FoundryGunboat (not Dinghy fallback)")
		E2E.assertNotNil(ship:FindFirstChild("FireCannonPrompt", true), "Armed Ship_FoundryGunboat must build FireCannonPrompt")
		E2E.assertNotNil(ship:FindFirstChild("OrderHeraldryPanel", true), "Ship must include OrderHeraldryPanel for Secret Order tint")
	end)

	E2E.test("T3_A6_04", A6, "F13,F01", function()
		-- BoatService (server) + NavalTurretHUD (client loopback): seated [Z] PhaseSlip protects hull from incoming damage!
		MockEnv.reset({ isServer = true, isClient = true })
		MockEnv.requireModule("shared/Remotes").getFolder()
		MockEnv.setViewport(800, 360, { left = 44, top = 36, right = 44, bottom = 0 }, DT.Enum.PreferredInput.Touch, true)
		local PDS = MockEnv.requireModule("server/PlayerDataService")
		local BS = MockEnv.requireModule("server/BoatService")
		BS.init(PDS.getSession)
		local lp = MockEnv.getService("Players").LocalPlayer
		local attacker = MockEnv.createPlayer(6304, "SeaRaider")
		PDS.loadPlayer(lp)
		PDS.loadPlayer(attacker)
		local boat = BS.spawnBoat("Ship_MirrorGlassDhow", DT.CFrame.new(9000, -3, 9000), lp)
		-- Init client NavalTurretHUD and seat player
		MockEnv.setRunContext(false, true, true)
		local NavalHUD = MockEnv.requireModule("client/NavalTurretHUD")
		NavalHUD.init()
		lp.Character:FindFirstChildOfClass("Humanoid").SeatPart = boat:FindFirstChild("HelmSeat", true)
		MockEnv.stepTime(0.05)
		-- Press [Z] -> fires NavalAction ActivatePhaseSlip -> server sets PhaseSlipUntil!
		MockEnv.pressKey(DT.Enum.KeyCode.Z)
		MockEnv.releaseKey(DT.Enum.KeyCode.Z)
		local hp0 = boat:GetAttribute("HullHp")
		BS.applyHullDamage(boat, 300, attacker, false, false)
		E2E.assertEq(boat:GetAttribute("HullHp"), hp0, "Client [Z] NavalPhaseSlip must trigger server hull immunity!")
	end)

	E2E.test("T3_A6_05", A6, "F05,F14", function()
		-- TitleService unlock+equip -> TitleUnlocked banner + OverheadTitleGui both zero-glow & responsive
		MockEnv.reset({ isServer = true, isClient = true })
		MockEnv.requireModule("shared/Remotes").getFolder()
		local TS = MockEnv.requireModule("server/TitleService")
		local ChatCtrl = MockEnv.requireModule("client/ChatAndOverheadTitleController")
		MockEnv.setViewport(800, 360, { left = 44, top = 36, right = 44, bottom = 0 }, DT.Enum.PreferredInput.Touch, true)
		ChatCtrl.init()
		local lp = MockEnv.getService("Players").LocalPlayer
		lp.Character:PivotTo(DT.CFrame.new(0, 3, -30)) -- At #0 Title Specialist
		local slice = { unlockedTitles = {}, equippedTitleId = nil }
		E2E.assertTrue(TS.unlock(lp, slice, "t001"))
		E2E.assertTrue(TS.handleAction(lp, slice, { action = "Equip", titleId = "t001" }))
		MockEnv.stepTime(0.1)
		local bannerGui = lp.PlayerGui:FindFirstChild("TarosTitleBannerGui")
		E2E.assertNotNil(bannerGui, "TarosTitleBannerGui missing")
		E2E.assertEq(bannerGui.ScreenInsets, DT.Enum.ScreenInsets.DeviceSafeInsets, "TarosTitleBannerGui must use DeviceSafeInsets (F14)")
		local safe = MockEnv.computeLayout(bannerGui)
		local bannerFrame = bannerGui:FindFirstChild("TitleUnlockBanner") or bannerGui:FindFirstChildWhichIsA("Frame")
		E2E.assertNotNil(bannerFrame, "TitleUnlockBanner frame must spawn on TitleUnlocked")
		E2E.assertLte(bannerFrame.AbsoluteSize.X, safe.w * 0.65 + 1, "TitleUnlockBanner width must be <= 65% of safe area (F14)")
		E2E.assertNotNil(lp.Character:FindFirstChild("OverheadTitleGui", true), "Equipping title must spawn OverheadTitleGui on Head")
		local bViol = MockEnv.scanTreeViolations(bannerGui)
		E2E.assertEq(#bViol.glowingText, 0, "TitleBanner must have 0 glowing text")
		E2E.assertEq(#bViol.uiRgbOver217, 0, "TitleBanner must stay matte-ink RGB <= 217")
		E2E.assertEq(#MockEnv.scanTreeViolations(lp.Character).glowingText, 0, "OverheadTitleGui must have 0 glowing text")
		E2E.assertEq(#MockEnv.get().violations.glowingText, 0, "Zero write-time glowing text violations")
	end)

	E2E.test("T3_A6_06", A6, "GUARDRAIL", function()
		-- TradingService + PlayerDataService + TitleService: atomic swap persists across DataStore reload!
		MockEnv.reset({ isServer = true, isClient = false })
		local Remotes = MockEnv.requireModule("shared/Remotes")
		Remotes.getFolder()
		local PDS = MockEnv.requireModule("server/PlayerDataService")
		local TS = MockEnv.requireModule("server/TradingService")
		TS.init(PDS)
		local tbl = MockEnv.getEnv().Instance.new("Part", MockEnv.getService("Workspace"))
		tbl.Name = "Safe-Zone Trading Table"
		tbl:SetAttribute("Station", "TradingTable")
		tbl.Position = DT.Vector3.new(0, 5, 0)
		local p1 = MockEnv.getService("Players").LocalPlayer
		local p2 = MockEnv.createPlayer(6306, "PersistTrader")
		PDS.loadPlayer(p1)
		PDS.loadPlayer(p2)
		p1.Character:PivotTo(DT.CFrame.new(2, 5, 0))
		p2.Character:PivotTo(DT.CFrame.new(4, 5, 0))
		PDS.getSession(p1).profile.herbStorageBag = { weight = 1 }
		PDS.getSession(p2).profile.herbStorageBag = { mini = 1 }
		local ev = Remotes.getEvent("TradeAction")
		ev:FireServer({ action = "Invite", targetUserId = p2.UserId })
		MockEnv.setLocalPlayer(p2)
		ev:FireServer({ action = "AcceptInvite", targetUserId = p1.UserId })
		MockEnv.setLocalPlayer(p1)
		ev:FireServer({ action = "SetOffer", items = { "weight" } })
		MockEnv.setLocalPlayer(p2)
		ev:FireServer({ action = "SetOffer", items = { "mini" } })
		MockEnv.setLocalPlayer(p1)
		ev:FireServer({ action = "ToggleReady" })
		MockEnv.setLocalPlayer(p2)
		ev:FireServer({ action = "ToggleReady" })
		for _ = 1, 5 do MockEnv.stepTime(1.0) end
		-- Reload both players from DataStore and confirm atomic persistence
		PDS.unloadPlayer(p1)
		PDS.unloadPlayer(p2)
		PDS.loadPlayer(p1)
		PDS.loadPlayer(p2)
		E2E.assertEq(PDS.getSession(p1).profile.herbStorageBag["mini"], 1, "Swapped fruit must persist in Trader 1 DataStore")
		E2E.assertEq(PDS.getSession(p2).profile.herbStorageBag["weight"], 1, "Swapped fruit must persist in Trader 2 DataStore")
	end)
end

-- ============================================================================
-- AREA 7 INTERACTIONS (6)
-- ============================================================================
local function runArea7()
	E2E.test("T3_A7_01", A7, "F27,F08", function()
		-- TarosStyleSheet + HudAndMenus live theme toggle with styleEngineAvailable=true
		local ctx = E2E.bootClientHud({ device = "desktop", styleEngineAvailable = true })
		local Style = MockEnv.requireModule("client/TarosStyleSheet")
		local w = E2E.findTarosHudWidgets(ctx.tarosHud)
		E2E.assertNotNil(w.modalFrame, "modalFrame missing")
		local sentinel = DT.Color3.fromRGB(111, 122, 133)
		w.modalFrame.BackgroundColor3 = sentinel
		Style.applyTheme("HighContrastPvP")
		E2E.assertEq(Style.getTheme(), "HighContrastPvP")
		local derive = ctx.tarosHud:FindFirstChild("ActiveThemeDerive", true)
		E2E.assertNotNil(derive, "StyleDerive ActiveThemeDerive missing")
		E2E.assertNotNil(derive.StyleSheet, "ActiveThemeDerive.StyleSheet nil")
		E2E.assertEq(derive.StyleSheet.Name, "HighContrastPvPSheet", "StyleDerive must point to HighContrastPvPSheet (Q7 3-sheet StyleDerive)")
		E2E.assertTrue(w.modalFrame.BackgroundColor3 == sentinel, "applyFallbackColors must be skipped when styleEngineAvailable == true (F27)")
		local cs = MockEnv.getService("CollectionService")
		E2E.assertTrue(cs:HasTag(w.modalFrame, "TarosSurface"), "modalFrame must be tagged TarosSurface for StyleSheet rules")
		local limit = 217 / 255 + 1e-3
		for tName, toks in pairs(Style.THEMES or {}) do
			for k, col in pairs(toks) do
				if DT.typeof(col) == "Color3" then
					E2E.assertLte(math.max(col.R, col.G, col.B), limit, "TarosStyleSheet.THEMES." .. tName .. "." .. k .. " exceeds RGB 217")
				end
			end
		end
		local viol = MockEnv.scanTreeViolations(ctx.tarosHud)
		E2E.assertEq(#viol.glowingText, 0)
		E2E.assertEq(#viol.nonBorderStroke, 0)
		E2E.assertEq(#viol.uiRgbOver217, 0, "TarosHud + HighContrastPvP must stay matte-ink RGB <= 217")
	end)

	E2E.test("T3_A7_02", A7, "F12,F13,F14", function()
		-- UiScale attribute change propagates synchronously across TarosHud, NavalHelmHud & TarosTitleBannerGui
		local ctx = E2E.bootClientHud({ device = "mobile" })
		MockEnv.requireModule("shared/Remotes").getEvent("TitleUnlocked"):FireClient(ctx.player, { id = "t001", number = 1, name = "Novice", hex = "#C8A858" })
		ctx.player:SetAttribute("UiScale", 1.15)
		MockEnv.flushDefer()
		local bannerGui = ctx.playerGui:FindFirstChild("TarosTitleBannerGui")
		local tScale = ctx.tarosHud:FindFirstChildWhichIsA("UIScale", true)
		local nScale = ctx.navalHud:FindFirstChildWhichIsA("UIScale", true)
		local bScale = bannerGui and bannerGui:FindFirstChildWhichIsA("UIScale", true)
		E2E.assertNotNil(tScale, "TarosHud missing UIScale")
		E2E.assertNotNil(nScale, "NavalHelmHud missing UIScale")
		E2E.assertNotNil(bScale, "TarosTitleBannerGui missing UIScale")
		E2E.assertNear(tScale.Scale, 1.15, 0.01, "TarosHud UIScale must sync to 1.15")
		E2E.assertNear(nScale.Scale, 1.15, 0.01, "NavalHelmHud UIScale must sync to 1.15")
		E2E.assertNear(bScale.Scale, 1.15, 0.01, "TarosTitleBannerGui UIScale must sync to 1.15")
	end)

	E2E.test("T3_A7_03", A7, "F27,F08,F09", function()
		-- Live device switch: Desktop 1920x1080 -> Compact Notch Mobile 800x360 -> 0 collisions + mobileBeastBtn visible
		local ctx = E2E.bootClientHud({ device = "desktop", width = 1920, height = 1080 })
		local wDesk = E2E.findTarosHudWidgets(ctx.tarosHud)
		E2E.assertFalse(E2E.isEffectivelyVisible(wDesk.mobileCluster), "Desktop starts without mobileCluster")
		MockEnv.setViewport(800, 360, { left = 44, top = 36, right = 44, bottom = 0 }, DT.Enum.PreferredInput.Touch, true)
		MockEnv.flushDefer()
		MockEnv.computeLayout(ctx.tarosHud)
		local wMob = E2E.findTarosHudWidgets(ctx.tarosHud)
		E2E.assertTrue(E2E.isEffectivelyVisible(wMob.mobileCluster), "Switching to Touch must show mobileCluster")
		E2E.assertTrue(E2E.isEffectivelyVisible(wMob.mobileBeastBtn), "mobileBeastBtn must appear on Touch switch")
		local ov = MockEnv.rectsOverlap(MockEnv.getGuiRect(wMob.skillStackFrame), MockEnv.getGuiRect(wMob.mobileCluster))
		E2E.assertFalse(ov, "Live resize to 800x360 must produce 0 skillStack vs mobileCluster overlap")
	end)

	E2E.test("T3_A7_04", A7, "F11", function()
		-- Titles modal CanvasPosition survives multiple live StateSync ticks while keeping dynamic 156 count
		local ctx = E2E.bootClientHud({ device = "mobile" })
		ctx.HudAndMenus.openModal("Titles")
		local w = E2E.findTarosHudWidgets(ctx.tarosHud)
		E2E.assertNotNil(w.activeScroller)
		w.activeScroller.CanvasPosition = DT.Vector2.new(0, 310)
		for i = 1, 3 do
			ctx.state.hp = 480 - i * 10
			ctx.HudAndMenus.updateState(ctx.state)
		end
		local w2 = E2E.findTarosHudWidgets(ctx.tarosHud)
		E2E.assertNear(w2.activeScroller.CanvasPosition.Y, 310, 1.0, "CanvasPosition must survive repeated StateSync updates")
		local hdr = (w2.modalTitle and w2.modalTitle.Text or "") .. " " .. (w2.modalSub and w2.modalSub.Text or "")
		E2E.assertContains(hdr, "158")
	end)

	E2E.test("T3_A7_05", A7, "F13,F27", function()
		-- NavalHelmInputContext (Sink=true) vs CoreCombatInputContext: seated [Z] fires NavalPhaseSlip ONLY, NOT land CombatAction [Z]!
		MockEnv.reset({ isServer = true, isClient = true })
		MockEnv.requireModule("shared/Remotes").getFolder()
		MockEnv.setViewport(1920, 1080, nil, DT.Enum.PreferredInput.KeyboardAndMouse, false)
		MockEnv.setRunContext(false, true, true)
		MockEnv.runScript("client/Main")
		MockEnv.flushDefer()
		local lp = MockEnv.getService("Players").LocalPlayer
		local NVR = MockEnv.requireModule("shared/NavalVesselRegistry")
		local PSB = MockEnv.requireModule("shared/ProceduralShipBuilder")
		local boat = PSB.buildShipModel(NVR.get("Ship_MirrorGlassDhow"), DT.CFrame.identity, lp)
		boat.Parent = MockEnv.getService("Workspace")
		lp.Character:FindFirstChildOfClass("Humanoid").SeatPart = boat:FindFirstChild("HelmSeat", true)
		MockEnv.stepPreRender(0.05)
		MockEnv.clearRemoteLogs()
		MockEnv.pressKey(DT.Enum.KeyCode.Z)
		MockEnv.releaseKey(DT.Enum.KeyCode.Z)
		local navalSlips = 0
		for _, r in ipairs(MockEnv.getRemoteLogs("NavalAction", "C2S")) do
			if r.args[1] and r.args[1].action == "ActivatePhaseSlip" then navalSlips += 1 end
		end
		local landZ = 0
		for _, r in ipairs(MockEnv.getRemoteLogs("CombatAction", "C2S")) do
			if r.args[1] and r.args[1].action == "Skill" and r.args[1].key == "Z" then landZ += 1 end
		end
		E2E.assertEq(navalSlips, 1, "Seated [Z] must trigger NavalPhaseSlip")
		E2E.assertEq(landZ, 0, "Seated NavalHelmInputContext (Sink=true) must block land CombatAction [Z] skill!")
	end)

	E2E.test("T3_A7_06", A7, "F03,F10,F11,F12,F14", function()
		-- Rapid cycling across QuestGiver -> PathwaySanctum -> ApothecaryCauldron -> Codex (tab click) -> SecretOrder -> RaceAndArtifacts
		local ctx = E2E.bootClientHud({ device = "mobile", width = 800, height = 360 })
		local SocialUI = MockEnv.requireModule("client/SocialAndCodexUI")
		local DCC = MockEnv.requireModule("shared/DiscoveryCodexConfig")
		SocialUI.updateSync({ codex = DCC.computeSummary(ctx.state.profile), claimedMilestones = {}, mercyRemainingSec = 0, dummyMode = "Unarmored" })
		for _, mName in ipairs({ "QuestGiver", "PathwaySanctum", "ApothecaryCauldron", "Codex", "SecretOrder", "RaceAndArtifacts" }) do
			ctx.HudAndMenus.openModal(mName, { islandIndex = 1, islandId = "north_docks" })
			E2E.assertTrue(ctx.HudAndMenus.isModalOpen(), "Failed to open modal " .. mName)
			if mName == "Codex" then
				local w = E2E.findTarosHudWidgets(ctx.tarosHud)
				E2E.assertNotNil(w.modalFrame, "Codex modalFrame missing")
				local tab = E2E.findButtonByText(w.modalFrame, "Naval Vessels", true)
					or w.modalFrame:FindFirstChild("CodexTab_Ships", true)
					or E2E.findButtonByText(w.modalFrame, "Ships", true)
				E2E.assertNotNil(tab, "Codex Naval Vessels / Ships tab button missing")
				MockEnv.clickButton(tab)
				E2E.assertTrue(ctx.HudAndMenus.isModalOpen(), "Codex must remain open after clicking Naval Vessels tab")
				local allTxt = ""
				for _, d in ipairs(w.modalFrame:GetDescendants()) do
					if d.ClassName == "TextLabel" or d.ClassName == "TextButton" then
						allTxt ..= " " .. tostring(d.Text or "")
					end
				end
				E2E.assertTrue(
					string.find(string.upper(allTxt), "NAVAL VESSELS ENTRIES", 1, true) ~= nil
						or string.find(allTxt, "Lantern-Wherry", 1, true) ~= nil,
					"Clicking Naval Vessels / Ships Codex tab must render Naval Vessels entries"
				)
			end
			local viol = MockEnv.scanTreeViolations(ctx.tarosHud)
			E2E.assertEq(#viol.glowingText, 0, "Glow leak during modal cycle at " .. mName)
			ctx.HudAndMenus.closeModal()
		end
		E2E.assertFalse(ctx.HudAndMenus.isModalOpen(), "Final closeModal must close cleanly")
	end)
end

runArea1()
runArea2()
runArea3()
runArea4()
runArea5()
runArea6()
runArea7()

E2E.finish()
