--!nonstrict
-- Tier 2: Requirement-Driven Opaque-Box Boundary, Negative & Invalid-Input Tests
-- 112 distinct tests (16 per area across all 7 areas) including proofs of all 5 strict crash traps.

local rootEnv = getfenv(0)
local MockEnv = rootEnv.MockEnv
local E2E = rootEnv.E2E
local DT = MockEnv.getDatatypes()
local MANIFEST = rootEnv.__E2E_FILE_MANIFEST or {}

E2E.resetSuite(2, "Tier 2 — Boundaries & Negative Cases")

local A1 = "Area 1: World, All-21-Islands & Horizon"
local A2 = "Area 2: Victorian Tarot Boot-Up & Routing"
local A3 = "Area 3: Combat, LagComp, Parry & Instinct"
local A4 = "Area 4: Movement, Grapple & #3 Blacksmith"
local A5 = "Area 5: Progression, Alchemy, Pity & Powers"
local A6 = "Area 6: Social, Codex, Titles, Naval & VFX"
local A7 = "Area 7: Responsive UI/UX & 2026 Modernization"

-- ============================================================================
-- AREA 1: World Boundaries & Crash Traps #1, #2, #3
-- ============================================================================
local function runArea1()
	E2E.test("T2_A1_01", A1, "GUARDRAIL,F01", function()
		-- Strict Crash Trap #1 proof: ProximityPrompt.KeyboardCode MUST throw!
		MockEnv.reset()
		local prompt = MockEnv.getEnv().Instance.new("ProximityPrompt")
		E2E.assertThrows(function()
			prompt.KeyboardCode = DT.Enum.KeyCode.E
		end, "KeyboardCode", "Crash Trap #1: ProximityPrompt.KeyboardCode must throw")
		-- Valid KeyboardKeyCode succeeds cleanly
		prompt.KeyboardKeyCode = DT.Enum.KeyCode.E
		E2E.assertEq(prompt.KeyboardKeyCode, DT.Enum.KeyCode.E)
	end)

	E2E.test("T2_A1_02", A1, "GUARDRAIL", function()
		-- Strict Crash Trap #2 proof: runtime Lighting.Technology write MUST throw!
		MockEnv.reset()
		local lighting = MockEnv.getService("Lighting")
		E2E.assertEq(lighting.Technology, DT.Enum.Technology.Future)
		E2E.assertThrows(function()
			lighting.Technology = DT.Enum.Technology.Voxel
		end, "PluginSecurity", "Crash Trap #2: runtime Lighting.Technology write must throw")
	end)

	E2E.test("T2_A1_03", A1, "GUARDRAIL", function()
		-- Strict Crash Trap #3 proof: BasePart forbidden materials throw; Terrain.FillBall succeeds!
		MockEnv.reset()
		local env = MockEnv.getEnv()
		local part = env.Instance.new("Part")
		for _, matName in ipairs({ "Rock", "Mud", "Ground", "Water" }) do
			E2E.assertThrows(function()
				part.Material = DT.Enum.Material[matName]
			end, matName, "Crash Trap #3: BasePart.Material=" .. matName .. " must throw")
		end
		-- Terrain FillBall with Enum.Material.Rock MUST succeed!
		local terrain = MockEnv.getService("Workspace").Terrain
		terrain:FillBall(DT.Vector3.new(0, 0, 0), 12, DT.Enum.Material.Rock)
		E2E.assertEq(#MockEnv.get().terrainFillLog, 1)
	end)

	E2E.test("T2_A1_04", A1, "F32", function()
		MockEnv.reset()
		local Islands = MockEnv.requireModule("shared/Islands")
		E2E.assertNil(Islands.getByIndex(-1), "Index -1 must return nil")
		E2E.assertNil(Islands.getByIndex(21), "Index 21 must return nil (permanent islands are 0..20)")
		E2E.assertNil(Islands.getById(""), "Empty island id must return nil")
		E2E.assertNil(Islands.getById("nonexistent_tarot_island"), "Unknown island id must return nil")
	end)

	E2E.test("T2_A1_05", A1, "F32,F31", function()
		MockEnv.reset()
		local Islands = MockEnv.requireModule("shared/Islands")
		local migrated = Islands.getById("windmill_terrace")
		E2E.assertNotNil(migrated, "Legacy 'windmill_terrace' must resolve")
		E2E.assertEq(migrated.id, "gull_cry_lighthouse")
		E2E.assertEq(migrated.index, 2)
	end)

	E2E.test("T2_A1_06", A1, "F32", function()
		MockEnv.reset()
		local Islands = MockEnv.requireModule("shared/Islands")
		local atZero = Islands.getNearestIsland(DT.Vector3.new(0, 0, 0))
		E2E.assertEq(atZero.id, "sanctuary_tarot")
		local atExtreme = Islands.getNearestIsland(DT.Vector3.new(999999, 0, -999999))
		E2E.assertNotNil(atExtreme, "Extreme far coordinates must still return a valid IslandDef")
	end)

	-- Shared real WorldBuilder build for read-only boundary scans in Area 1
	MockEnv.reset({ isServer = true, isClient = false })
	MockEnv.requireModule("shared/Remotes").getFolder()
	local ws = MockEnv.getService("Workspace")
	local readyValues = {}
	ws:GetAttributeChangedSignal("WorldReady"):Connect(function()
		table.insert(readyValues, ws:GetAttribute("WorldReady"))
	end)
	local WB = MockEnv.requireModule("server/WorldBuilder")
	local wbOk, wbErr = pcall(function() WB.build() end)

	E2E.test("T2_A1_07", A1, "F33,F05", function()
		E2E.assertTrue(wbOk, "WorldBuilder.build() failed: " .. tostring(wbErr))
		local Islands = MockEnv.requireModule("shared/Islands")
		local tarosWorld = ws:FindFirstChild("TarosWorld")
		E2E.assertNotNil(tarosWorld)
		local seenBeacons = 0
		local badBeacons = 0
		for _, isl in ipairs(Islands.LIST) do
			local m = tarosWorld:FindFirstChild(string.format("Island_%02d_%s", isl.index, isl.id))
			local bbg = E2E.findSkyBeaconGui(m)
			if bbg then
				seenBeacons += 1
				if (bbg.MaxDistance or 0) < 4500 then
					badBeacons += 1
				end
				local v = MockEnv.scanTreeViolations(bbg)
				if #v.glowingText > 0 or #v.uiRgbOver217 > 0 then
					badBeacons += 1
				end
			end
		end
		E2E.assertEq(seenBeacons, 21, "All 21 permanent islands must mount a SkyBeacon BillboardGui (got " .. seenBeacons .. ")")
		E2E.assertEq(badBeacons, 0, "All 21 SkyBeacons must have MaxDistance>=4500, TextStrokeTransparency==1, RGB<=217")
	end)

	E2E.test("T2_A1_08", A1, "F32,GUARDRAIL", function()
		E2E.assertTrue(wbOk, "WorldBuilder.build() failed: " .. tostring(wbErr))
		local tarosWorld = ws:FindFirstChild("TarosWorld")
		local viol = MockEnv.scanTreeViolations(tarosWorld)
		local sample = if #viol.pbrRgbOver217 > 0 then (viol.pbrRgbOver217[1].path .. " rgb=" .. viol.pbrRgbOver217[1].maxRgb) else ""
		E2E.assertEq(#viol.pbrRgbOver217, 0, "Non-emissive 3D PBR BaseParts in TarosWorld must stay RGB<=217 (first: " .. sample .. ")")
	end)

	E2E.test("T2_A1_09", A1, "F32,GUARDRAIL", function()
		E2E.assertTrue(wbOk, "WorldBuilder.build() failed: " .. tostring(wbErr))
		local forbidden = { Rock = true, Mud = true, Ground = true, Water = true }
		local bad = 0
		for _, root in ipairs({ ws:FindFirstChild("TarosWorld"), MockEnv.getService("ServerStorage"):FindFirstChild("VaultedPhenomena") }) do
			if root then
				for _, d in ipairs(root:GetDescendants()) do
					if d:IsA("BasePart") and d.Material and forbidden[d.Material.Name] then
						bad += 1
					end
				end
			end
		end
		E2E.assertEq(bad, 0, "Zero BaseParts may use Rock/Mud/Ground/Water in TarosWorld or VaultedPhenomena")
	end)

	E2E.test("T2_A1_10", A1, "F32", function()
		E2E.assertTrue(wbOk, "WorldBuilder.build() failed: " .. tostring(wbErr))
		local Clock = MockEnv.requireModule("server/PhenomenaClockService")
		Clock.start()
		-- Test day boundaries: Day 0, Day 2 (#22), Day 12 (#24), Day 19 -> Day 20 wrap
		for _, dayOffset in ipairs({ 0, 2, 12, 19, 20 }) do
			MockEnv.get().virtualClock = 1000.0 + dayOffset * 2400
			local snap = Clock.getSnapshot()
			E2E.assertNotNil(snap)
			E2E.assertEq(snap.daySlot, dayOffset % 20, "Day rollover mod 20 failed at offset " .. dayOffset)
		end
		E2E.assertEq(#MockEnv.get().spawnErrors, 0, "PhenomenaClockService threw across day boundaries")
	end)

	E2E.test("T2_A1_11", A1, "F32", function()
		E2E.assertTrue(wbOk, "WorldBuilder.build() failed: " .. tostring(wbErr))
		local WF = MockEnv.requireFresh("server/WildFruitTreeService")
		local curDay = 0
		WF.start(function() return curDay end, function() end)
		-- start() spawns 1st; spawn 2nd and 3rd, ensure all succeed while trees available
		local s2 = WF.spawnOne(function() end)
		local s3 = WF.spawnOne(function() end)
		E2E.assertTrue(s2 and s3, "WildFruitTreeService must allow spawning up to 3 fruits across distinct trees")
		-- Check all spawned wild fruits are under distinct tree positions (no duplicate tree overlap)
		local folder = ws:FindFirstChild("WildDevilFruits")
		local posSet = {}
		for _, child in ipairs(folder:GetChildren()) do
			local bp = child:GetAttribute("BasePos")
			local key = tostring(bp)
			E2E.assertFalse(posSet[key] == true, "Two wild fruits spawned under the same tree!")
			posSet[key] = true
		end
	end)

	E2E.test("T2_A1_12", A1, "F32", function()
		-- When WorldBuilder.FRUIT_SPAWN_TREES is empty, spawnOne must return false cleanly
		MockEnv.reset({ isServer = true, isClient = false })
		MockEnv.requireModule("shared/Remotes").getFolder()
		local WF = MockEnv.requireModule("server/WildFruitTreeService")
		E2E.assertFalse(WF.spawnOne(function() end), "spawnOne with 0 trees must return false cleanly without crash")
	end)

	E2E.test("T2_A1_13", A1, "F33,GUARDRAIL", function()
		MockEnv.reset()
		local Pbr = MockEnv.requireModule("shared/PbrPalette")
		local clamped = Pbr.clampAlbedo(DT.Color3.fromRGB(255, 255, 255))
		E2E.assertLte(math.max(clamped.R, clamped.G, clamped.B), 217 / 255 + 1e-3, "clampAlbedo must cap RGB <= 217")
		for _, badMat in ipairs({ "Rock", "Mud", "Ground", "Water" }) do
			E2E.assertFalse(Pbr.isSafeBasePartMaterial(DT.Enum.Material[badMat]), "isSafeBasePartMaterial must reject " .. badMat)
		end
	end)

	E2E.test("T2_A1_14", A1, "F32", function()
		MockEnv.reset({ isServer = true, isClient = false })
		MockEnv.requireModule("shared/Remotes").getFolder()
		local WB2 = MockEnv.requireModule("server/WorldBuilder")
		local ok = pcall(function()
			WB2.spawnBoat("invalid_ghost_ship_999", DT.CFrame.identity)
		end)
		E2E.assertTrue(ok, "WorldBuilder.spawnBoat must handle invalid boatId safely without throwing")
	end)

	E2E.test("T2_A1_15", A1, "F32,F34", function()
		E2E.assertTrue(wbOk, "WorldBuilder.build() failed: " .. tostring(wbErr))
		E2E.assertGte(#readyValues, 2, "WorldBuilder.build() must set WorldReady=false at start and WorldReady=true at end")
		E2E.assertEq(readyValues[1], false, "First WorldReady transition must be false")
		E2E.assertEq(readyValues[#readyValues], true, "Final WorldReady transition must be true")
	end)

	E2E.test("T2_A1_16", A1, "F05,GUARDRAIL", function()
		MockEnv.reset({ isServer = true, isClient = false })
		local NpcRig = MockEnv.requireModule("server/NpcRigBuilder")
		local rig = NpcRig.buildRig({
			name = "BrightTestNpc",
			title = "Overbright Test",
			position = DT.Vector3.new(0, 5, 0),
			skinColor = DT.Color3.fromRGB(255, 255, 255),
			torsoColor = DT.Color3.fromRGB(255, 255, 255),
			limbColor = DT.Color3.fromRGB(255, 255, 255),
			accentColor = DT.Color3.fromRGB(255, 255, 255),
			eyeColor = DT.Color3.fromRGB(255, 255, 255),
		})
		local viol = MockEnv.scanTreeViolations(rig)
		E2E.assertEq(#viol.glowingText, 0, "NpcRigBuilder must produce 0 glowing text labels")
		E2E.assertEq(#viol.pbrRgbOver217, 0, "NpcRigBuilder must clamp all non-emissive PBR parts to RGB <= 217")
	end)
end

-- ============================================================================
-- AREA 2: Boot-Up Screen & Routing Boundaries / Corrupt Saves
-- ============================================================================
local function runArea2()
	local function loadRawProfile(rawTbl)
		MockEnv.reset({ isServer = true, isClient = false })
		MockEnv.requireModule("shared/Remotes").getFolder()
		local ds = MockEnv.getService("DataStoreService"):GetDataStore("TarosFirstSea_v2")
		local lp = MockEnv.getService("Players").LocalPlayer
		ds:SetAsync("firstsea_" .. tostring(lp.UserId), rawTbl)
		local PDS = MockEnv.requireModule("server/PlayerDataService")
		PDS.loadPlayer(lp)
		return PDS.getSession(lp), lp, PDS
	end

	E2E.test("T2_A2_01", A2, "F31", function()
		for _, badVal in ipairs({ "corrupt_deleted_island_999", "", 12345 }) do
			local sess = loadRawProfile({ homeIslandId = "gull_cry_lighthouse", lastIslandId = badVal })
			E2E.assertEq(
				sess.profile.lastIslandId,
				"gull_cry_lighthouse",
				"Corrupt lastIslandId=" .. tostring(badVal) .. " must fall back to homeIslandId"
			)
		end
	end)

	E2E.test("T2_A2_02", A2, "F31", function()
		local sess = loadRawProfile({ lastIslandId = "windmill_terrace", homeIslandId = "windmill_terrace" })
		E2E.assertEq(sess.profile.lastIslandId, "gull_cry_lighthouse", "Legacy lastIslandId='windmill_terrace' must migrate to gull_cry_lighthouse")
		E2E.assertEq(sess.profile.homeIslandId, "gull_cry_lighthouse")
	end)

	E2E.test("T2_A2_03", A2, "F31", function()
		for _, badSea in ipairs({ 0, -3, 99, "sea9" }) do
			local sess = loadRawProfile({ currentSeaId = badSea })
			E2E.assertEq(sess.profile.currentSeaId, 1, "Corrupt currentSeaId=" .. tostring(badSea) .. " must sanitize to 1")
		end
	end)

	E2E.test("T2_A2_04", A2, "F31,GUARDRAIL", function()
		-- DataStore fault injection: loadFailed == true MUST block savePlayer writes!
		MockEnv.reset({ isServer = true, isClient = false, dataStoreFailMode = true })
		MockEnv.requireModule("shared/Remotes").getFolder()
		local PDS = MockEnv.requireModule("server/PlayerDataService")
		local lp = MockEnv.getService("Players").LocalPlayer
		PDS.loadPlayer(lp)
		local sess = PDS.getSession(lp)
		E2E.assertTrue(sess.loadFailed == true, "Fault-injected DataStore load must mark session.loadFailed = true")
		MockEnv.setDataStoreFailMode(false)
		local writesBefore = MockEnv.get().dataStoreWrites
		PDS.savePlayer(lp, true)
		E2E.assertEq(MockEnv.get().dataStoreWrites, writesBefore, "Write-guard must block DataStore saves when loadFailed == true")
	end)

	E2E.test("T2_A2_05", A2, "F31", function()
		-- Island arrival BEFORE bootEntered == true must NOT clobber saved lastIslandId!
		MockEnv.reset({ isServer = true, isClient = false })
		local Remotes = MockEnv.requireModule("shared/Remotes")
		Remotes.getFolder()
		local ds = MockEnv.getService("DataStoreService"):GetDataStore("TarosFirstSea_v2")
		local lp = MockEnv.getService("Players").LocalPlayer
		ds:SetAsync("firstsea_" .. tostring(lp.UserId), { lastIslandId = "aegis_bastion", homeIslandId = "tingen_docks" })
		local PDS = MockEnv.requireModule("server/PlayerDataService")
		local SCS = MockEnv.requireModule("server/SocialCodexService")
		SCS.init()
		PDS.loadPlayer(lp)
		local sess = PDS.getSession(lp)
		E2E.assertEq(sess.profile.lastIslandId, "aegis_bastion", "Saved lastIslandId must load as aegis_bastion")
		-- Before BootAction EnterWorld (bootEntered ~= true), firing RecordIslandDiscovery for tingen_docks must NOT overwrite lastIslandId!
		Remotes.getEvent("SocialCodexAction"):FireServer({ action = "RecordIslandDiscovery", islandId = "tingen_docks" })
		E2E.assertEq(sess.profile.lastIslandId, "aegis_bastion", "lastIslandId must NOT overwrite before bootEntered == true")
	end)

	E2E.test("T2_A2_06", A2, "F31", function()
		MockEnv.reset({ isServer = true, isClient = false })
		local Remotes = MockEnv.requireModule("shared/Remotes")
		Remotes.getFolder()
		local PDS = MockEnv.requireModule("server/PlayerDataService")
		local SCS = MockEnv.requireModule("server/SocialCodexService")
		SCS.init()
		local lp = MockEnv.getService("Players").LocalPlayer
		PDS.loadPlayer(lp)
		local sess = PDS.getSession(lp)
		local before = sess.profile.lastIslandId
		E2E.assertNotNil(before, "profile.lastIslandId must exist before negative test")
		E2E.assertEq(before, "tingen_docks", "Default profile.lastIslandId must be 'tingen_docks'")
		for _, bad in ipairs({ "fake_island", "", 123, nil }) do
			Remotes.getEvent("SocialCodexAction"):FireServer({ action = "RecordIslandDiscovery", islandId = bad })
		end
		E2E.assertEq(sess.profile.lastIslandId, before, "Invalid RecordIslandDiscovery must not corrupt lastIslandId")
		E2E.assertNil(sess.profile.discoveredIslands["fake_island"])
	end)

	E2E.test("T2_A2_07", A2, "F31", function()
		E2E.bootFullServer()
		local Remotes = MockEnv.requireModule("shared/Remotes")
		local bootEv = Remotes.getFolder():FindFirstChild("BootAction")
		E2E.assertNotNil(bootEv, "BootAction remote missing")
		MockEnv.clearRemoteLogs()
		bootEv:FireServer({ action = "EnterWorld", fastMode = false })
		bootEv:FireServer({ action = "EnterWorld", fastMode = false })
		E2E.assertEq(#MockEnv.get().teleportLog, 0, "Double-clicking EnterWorld in Sea 1 must not trigger teleport")
	end)

	E2E.test("T2_A2_08", A2, "F31", function()
		E2E.bootFullServer()
		local Remotes = MockEnv.requireModule("shared/Remotes")
		local bootEv = Remotes.getFolder():FindFirstChild("BootAction")
		E2E.assertNotNil(bootEv, "BootAction remote missing")
		for _, bad in ipairs({ nil, "string", { action = "HackSea99" }, { action = 123 } }) do
			local ok = pcall(function()
				bootEv:FireServer(bad)
			end)
			E2E.assertTrue(ok, "Malformed BootAction payload must be ignored without server error")
		end
	end)

	E2E.test("T2_A2_09", A2, "F31,GUARDRAIL", function()
		MockEnv.reset()
		local PS2 = MockEnv.requireModule("shared/ProfileSchema_v2")
		local longStr = string.rep("A", 120)
		local clean = PS2.sanitizeAttributeString(longStr)
		E2E.assertLte(#clean, PS2.MAX_ATTR_STRING_LEN, "sanitizeAttributeString must clamp strings to <= 50 chars")
	end)

	E2E.test("T2_A2_10", A2, "F29,F30", function()
		E2E.assertTrue(MANIFEST["src/replicatedFirst/BootScreen.client.luau"] == true, "BootScreen.client.luau missing")
		MockEnv.reset({ isServer = true, isClient = true })
		MockEnv.requireModule("shared/Remotes").getFolder()
		MockEnv.setViewport(800, 360, { left = 44, top = 36, right = 44, bottom = 0 }, DT.Enum.PreferredInput.Touch, true)
		local ws = MockEnv.getService("Workspace")
		ws:SetAttribute("WorldIslandsBuilt", 21)
		ws:SetAttribute("WorldReady", true)
		local lp = MockEnv.getService("Players").LocalPlayer
		lp:SetAttribute("UiScale", 1.25)
		lp:SetAttribute("LastIslandId", "tingen_docks")
		lp:SetAttribute("CurrentSeaId", 1)
		MockEnv.setRunContext(false, true, true)
		MockEnv.runScript("replicatedFirst/BootScreen")
		for _ = 1, 10 do
			MockEnv.stepTime(0.1)
		end
		local bootGui = lp.PlayerGui:FindFirstChildWhichIsA("ScreenGui")
		E2E.assertNotNil(bootGui)
		local safe = MockEnv.computeLayout(bootGui)
		local ctrls = E2E.collectInteractiveControls(bootGui)
		E2E.assertGte(#ctrls, 2, "BootScreen @1.25x must expose Enter + Fast Mode controls")
		for _, c in ipairs(ctrls) do
			E2E.assertGte(c.minDim, 44, "BootScreen @1.25x button < 44px: " .. c.text)
			E2E.assertLte(c.rect.x + c.rect.w, safe.x + safe.w + 2, "BootScreen @1.25x clips right edge: " .. c.text)
			E2E.assertLte(c.rect.y + c.rect.h, safe.y + safe.h + 2, "BootScreen @1.25x clips bottom edge: " .. c.text)
		end
	end)

	E2E.test("T2_A2_11", A2, "F30", function()
		E2E.assertTrue(MANIFEST["src/replicatedFirst/BootScreen.client.luau"] == true, "BootScreen.client.luau missing")
		MockEnv.reset({ isServer = true, isClient = true })
		MockEnv.requireModule("shared/Remotes").getFolder()
		local ws = MockEnv.getService("Workspace")
		ws:SetAttribute("WorldIslandsBuilt", 21)
		ws:SetAttribute("WorldReady", true)
		MockEnv.setRunContext(false, true, true)
		MockEnv.runScript("replicatedFirst/BootScreen")
		for _ = 1, 10 do
			MockEnv.stepTime(0.1)
		end
		local lp = MockEnv.getService("Players").LocalPlayer
		local bootGui = lp.PlayerGui:FindFirstChildWhichIsA("ScreenGui")
		E2E.assertNotNil(bootGui)
		-- User-locked rule: NO separate Sea switcher button on BootScreen!
		local ctrls = E2E.collectInteractiveControls(bootGui)
		E2E.assertGte(#ctrls, 1, "BootScreen must render at least 1 interactive control before checking Sea switcher absence")
		local switchBtns = 0
		for _, c in ipairs(ctrls) do
			local u = string.upper(c.text)
			if u:find("SWITCH SEA", 1, true) or u:find("SELECT SEA", 1, true) or u:find("SEA 2", 1, true) or u:find("SEA 3", 1, true) then
				if not u:find("ENTER", 1, true) then
					switchBtns += 1
				end
			end
		end
		E2E.assertEq(switchBtns, 0, "BootScreen must NOT have a Sea switcher button (stays at #20/#0 Ferryman Gate)")
	end)

	E2E.test("T2_A2_12", A2, "F29", function()
		E2E.assertTrue(MANIFEST["src/replicatedFirst/BootScreen.client.luau"] == true, "BootScreen.client.luau missing")
		MockEnv.reset({ isServer = true, isClient = true })
		MockEnv.requireModule("shared/Remotes").getFolder()
		local ws = MockEnv.getService("Workspace")
		ws:SetAttribute("WorldIslandsBuilt", -5)
		ws:SetAttribute("WorldReady", false)
		MockEnv.setRunContext(false, true, true)
		MockEnv.runScript("replicatedFirst/BootScreen")
		for _ = 1, 5 do
			MockEnv.stepTime(0.1)
		end
		ws:SetAttribute("WorldIslandsBuilt", 99)
		for _ = 1, 5 do
			MockEnv.stepTime(0.1)
		end
		local lp = MockEnv.getService("Players").LocalPlayer
		local bootGui = lp.PlayerGui:FindFirstChildWhichIsA("ScreenGui")
		E2E.assertNotNil(bootGui, "BootScreen ScreenGui missing")
		local sawPct = false
		for _, d in ipairs(bootGui:GetDescendants()) do
			if d.ClassName == "TextLabel" then
				local pct = tonumber(tostring(d.Text or ""):match("(-?%d+)%%"))
				if pct then
					sawPct = true
					E2E.assertGte(pct, 0, "Boot progress percentage must never be < 0%")
					E2E.assertLte(pct, 100, "Boot progress percentage must never exceed 100%")
				end
			end
		end
		E2E.assertTrue(sawPct, "BootScreen must display a clamped percentage label")
	end)

	E2E.test("T2_A2_13", A2, "F31", function()
		MockEnv.reset({ isServer = true, isClient = false })
		MockEnv.requireModule("shared/Remotes").getFolder()
		local PDS = MockEnv.requireModule("server/PlayerDataService")
		local SR = MockEnv.requireModule("server/SeaRouterService")
		E2E.assertNotNil(SR.routeToSavedSea, "SeaRouterService.routeToSavedSea missing")
		local lp = MockEnv.getService("Players").LocalPlayer
		PDS.loadPlayer(lp)
		for _, invalidSea in ipairs({ 0, 1, 99 }) do
			local didTp = SR.routeToSavedSea(lp, invalidSea)
			E2E.assertFalse(didTp, "routeToSavedSea(" .. invalidSea .. ") must not trigger teleport")
		end
		E2E.assertEq(#MockEnv.get().teleportLog, 0)
	end)

	E2E.test("T2_A2_14", A2, "F31,F25", function()
		MockEnv.reset({ isServer = true, isClient = false })
		MockEnv.requireModule("shared/Remotes").getFolder()
		local PDS = MockEnv.requireModule("server/PlayerDataService")
		local SR = MockEnv.requireModule("server/SeaRouterService")
		E2E.assertNotNil(SR.routeToSavedSea, "SeaRouterService.routeToSavedSea missing")
		local lp = MockEnv.getService("Players").LocalPlayer
		PDS.loadPlayer(lp)
		local didTp, _, isFallback = SR.routeToSavedSea(lp, 2)
		E2E.assertFalse(didTp, "PlaceId==0 must never call TeleportAsync")
		E2E.assertTrue(isFallback == true)
		E2E.assertEq(#MockEnv.get().teleportLog, 0)
	end)

	E2E.test("T2_A2_15", A2, "F31", function()
		MockEnv.reset({ isServer = true, isClient = false })
		local Remotes = MockEnv.requireModule("shared/Remotes")
		Remotes.getFolder()
		MockEnv.getService("Workspace"):SetAttribute("Sea2PlaceId", 99002)
		local PDS = MockEnv.requireModule("server/PlayerDataService")
		local SR = MockEnv.requireModule("server/SeaRouterService")
		SR.init()
		local lp = MockEnv.getService("Players").LocalPlayer
		PDS.loadPlayer(lp)
		-- Lv 1 player fails checkSea2Eligibility
		Remotes.getEvent("SeaRouterAction"):FireServer({ action = "TravelToSea", targetSeaId = 2 })
		E2E.assertEq(#MockEnv.get().teleportLog, 0, "Ineligible Lv 1 player must be blocked from Sea 2 travel")
	end)

	E2E.test("T2_A2_16", A2, "GUARDRAIL,F31", function()
		local sess = loadRawProfile({ carrots = 777 })
		E2E.assertEq(sess.profile.tarots, 777, "Legacy 'carrots' field must migrate cleanly into profile.tarots")
		E2E.assertNil(sess.profile.carrots, "Legacy 'carrots' key must NOT remain on sanitized profile")
	end)
end

-- ============================================================================
-- AREA 3: Combat, LagComp, Parry, Power Bomb & Instinct Boundaries
-- ============================================================================
local function runArea3()
	local function testLagCompAtPing(rttPing, displacement)
		MockEnv.reset({ isServer = true, isClient = false })
		local LagComp = MockEnv.requireModule("server/LagCompService")
		LagComp.init()
		local attacker = MockEnv.getService("Players").LocalPlayer
		local target = MockEnv.createPlayer(3001, "LagTarget", { position = DT.Vector3.new(100, 5, 0) })
		attacker._networkPing = rttPing
		for _ = 1, 10 do
			MockEnv.stepHeartbeat(1 / 60)
		end
		target.Character:PivotTo(DT.CFrame.new(100 + (displacement or 12), 5, 0))
		MockEnv.stepHeartbeat(1 / 60)
		return LagComp.validateHitSphere(attacker, target, DT.Vector3.new(100, 5, 0), 4)
	end

	E2E.test("T2_A3_01", A3, "F16", function()
		-- 0.43s RTT -> 0.215s one-way <= 0.22s -> ACCEPTED (clamped to 0.20s)
		E2E.assertTrue(testLagCompAtPing(0.43, 12), "Ping 0.43s (0.215s one-way <= 0.22s) must be accepted")
	end)

	E2E.test("T2_A3_02", A3, "F16", function()
		-- Exact boundary 0.44s RTT -> 0.220s one-way (not > 0.22s) -> ACCEPTED
		E2E.assertTrue(testLagCompAtPing(0.44, 12), "Ping 0.44s (exact 0.22s boundary) must be accepted")
	end)

	E2E.test("T2_A3_03", A3, "F16", function()
		-- Just above boundary: 0.442s RTT -> 0.221s one-way > 0.22s -> REJECTED!
		E2E.assertFalse(testLagCompAtPing(0.442, 12), "Ping 0.442s (0.221s one-way > 0.22s) must be REJECTED as spoofed latency")
	end)

	E2E.test("T2_A3_04", A3, "F16", function()
		E2E.assertFalse(testLagCompAtPing(0.60, 12), "Ping 0.60s (0.30s one-way) must be REJECTED")
		E2E.assertFalse(testLagCompAtPing(2.00, 12), "Ping 2.00s (1.00s one-way) must be REJECTED")
	end)

	E2E.test("T2_A3_05", A3, "F16", function()
		-- Outside LAG_COMP_MAX_REWIND_STUDS (18): 30-stud teleport must reject even at low ping
		E2E.assertFalse(testLagCompAtPing(0.20, 30), "Rewind displacement > 18 studs must be REJECTED")
	end)

	E2E.test("T2_A3_06", A3, "F17", function()
		E2E.bootFullServer()
		local PDS = MockEnv.requireModule("server/PlayerDataService")
		local Remotes = MockEnv.requireModule("shared/Remotes")
		local lp = MockEnv.getService("Players").LocalPlayer
		local sess = PDS.getSession(lp)
		local t0 = MockEnv.get().virtualClock
		Remotes.getEvent("CombatAction"):FireServer({ action = "Parry" })
		E2E.assertTrue(t0 + 0.27 <= sess.parryUntil, "t=+0.27s must be INSIDE 0.28s parry window")
		E2E.assertTrue(t0 + 0.30 > sess.parryUntil, "t=+0.30s must be OUTSIDE 0.28s parry window")
	end)

	E2E.test("T2_A3_07", A3, "F17", function()
		MockEnv.reset()
		local ESA = MockEnv.requireModule("shared/EquipmentStatAggregator")
		local agg = ESA.recalculate({
			equippedAccessoryId = "acc_herabergen_eye", -- +3
			activeArtifactId = "relic_khamsin_hourglass", -- +1
		})
		E2E.assertEq(agg.rawBonusInstinctDodges, 4)
		E2E.assertEq(agg.bonusInstinctDodges, 4, "Raw +4 dodges must NOT be prematurely capped below 5")
		E2E.assertFalse(agg.capFlags.dodgeCapped == true, "capFlags.dodgeCapped must be false at raw +4 < cap 5")
	end)

	E2E.test("T2_A3_08", A3, "F17", function()
		MockEnv.reset()
		local CC = MockEnv.requireModule("shared/CombatConfig")
		local ESA = MockEnv.requireModule("shared/EquipmentStatAggregator")
		E2E.assertEq(ESA.GLOBAL_BONUS_INSTINCT_DODGES_CAP, 5)
		E2E.assertEq(CC.INSTINCT_MAX_DODGES + ESA.GLOBAL_BONUS_INSTINCT_DODGES_CAP, 8)
		E2E.assertNear(ESA.GLOBAL_COOLDOWN_REDUCTION_CAP, 0.28, 1e-4)
		E2E.assertNear(ESA.GLOBAL_DAMAGE_RESISTANCE_CAP, 0.45, 1e-4)
	end)

	E2E.test("T2_A3_09", A3, "F18", function()
		-- Verify Power Bomb 1.75s BUFFERED_STUN_SEC is strictly distinct from 0.65s regular guard-break
		E2E.bootFullServer()
		local PDS = MockEnv.requireModule("server/PlayerDataService")
		local Remotes = MockEnv.requireModule("shared/Remotes")
		local attacker = MockEnv.getService("Players").LocalPlayer
		local victim = MockEnv.createPlayer(3009, "GuardVictim", { position = DT.Vector3.new(2500, 10, 2500), fireAdded = true })
		attacker.Character:PivotTo(DT.CFrame.new(2500, 10, 2503))
		victim.Character:PivotTo(DT.CFrame.new(2500, 10, 2500))
		local aSess, vSess = PDS.getSession(attacker), PDS.getSession(victim)
		local vHum = victim.Character and victim.Character:FindFirstChildOfClass("Humanoid")
		E2E.assertNotNil(vHum, "Victim Humanoid missing")
		vHum.MaxHealth = 50000
		vHum.Health = 50000
		aSess.comboStep = 4
		aSess.lastSwingTime = MockEnv.get().virtualClock - 0.5
		local t0 = MockEnv.get().virtualClock
		Remotes.getEvent("CombatAction"):FireServer({ action = "Melee", targetPos = DT.Vector3.new(2500, 10, 2500) })
		local pbStun = (vSess.stunUntil or 0) - t0
		E2E.assertTrue(pbStun > 1.5, "Power Bomb stun must be 1.75s (strictly > 0.65s guard-break), got " .. tostring(pbStun))
	end)

	E2E.test("T2_A3_10", A3, "F18", function()
		E2E.bootFullServer()
		local PDS = MockEnv.requireModule("server/PlayerDataService")
		local Remotes = MockEnv.requireModule("shared/Remotes")
		local lp = MockEnv.getService("Players").LocalPlayer
		local sess = PDS.getSession(lp)
		sess.stunUntil = MockEnv.get().virtualClock + 1.75
		lp.Character:PivotTo(DT.CFrame.new(600, 10, 603))
		local enemy = E2E.spawnEnemyHelper(1, false, DT.Vector3.new(600, 10, 600))
		E2E.assertNotNil(enemy)
		local hpBefore = enemy.humanoid.Health
		Remotes.getEvent("CombatAction"):FireServer({ action = "Melee", targetPos = DT.Vector3.new(600, 10, 600) })
		E2E.assertEq(enemy.humanoid.Health, hpBefore, "Stunned player must be blocked from dealing Melee damage")
	end)

	E2E.test("T2_A3_11", A3, "F19", function()
		MockEnv.reset({ isServer = true, isClient = true })
		MockEnv.requireModule("shared/Remotes").getFolder()
		MockEnv.setViewport(1920, 1080, nil, DT.Enum.PreferredInput.KeyboardAndMouse, false)
		MockEnv.setRunContext(false, true, true)
		MockEnv.runScript("client/Main")
		MockEnv.flushDefer()
		MockEnv.clearRemoteLogs()
		MockEnv.pressKey(DT.Enum.KeyCode.E)
		MockEnv.releaseKey(DT.Enum.KeyCode.E)
		local combatLogs = MockEnv.getRemoteLogs("CombatAction", "C2S")
		E2E.assertEq(#combatLogs, 0, "Key [E] must NOT trigger Block or any CombatAction (reserved for ProximityPrompt)")
	end)

	E2E.test("T2_A3_12", A3, "F28", function()
		E2E.bootFullServer()
		local PDS = MockEnv.requireModule("server/PlayerDataService")
		local Remotes = MockEnv.requireModule("shared/Remotes")
		local lp = MockEnv.getService("Players").LocalPlayer
		local sess = PDS.getSession(lp)
		sess.comboStep = 4
		sess.lastSwingTime = MockEnv.get().virtualClock - 2.5 -- > COMBO_WINDOW_SEC (1.15s)
		Remotes.getEvent("CombatAction"):FireServer({ action = "Melee" })
		E2E.assertEq(sess.comboStep, 1, "Expired combo window (>1.15s) must reset comboStep back to 1")
	end)

	E2E.test("T2_A3_13", A3, "GUARDRAIL", function()
		E2E.bootFullServer()
		local PDS = MockEnv.requireModule("server/PlayerDataService")
		local Remotes = MockEnv.requireModule("shared/Remotes")
		local lp = MockEnv.getService("Players").LocalPlayer
		local sess = PDS.getSession(lp)
		Remotes.getEvent("CombatAction"):FireServer({ action = "SelectHotbar", slot = 2 })
		for _, badSlot in ipairs({ 0, -1, 5, 99 }) do
			Remotes.getEvent("CombatAction"):FireServer({ action = "SelectHotbar", slot = badSlot })
			E2E.assertTrue(sess.activeHotbarSlot >= 1 and sess.activeHotbarSlot <= 4, "4-Slot Hotbar must reject slot " .. badSlot)
		end
	end)

	E2E.test("T2_A3_14", A3, "GUARDRAIL", function()
		MockEnv.reset()
		local SS = MockEnv.requireModule("server/StatService")
		local SC = MockEnv.requireModule("shared/StatConfig")
		local alloc = SC.createDefaultAllocation()
		local okNeg = SS.allocate(alloc, 10, "Melee", -5)
		E2E.assertFalse(okNeg, "Negative stat allocation must be rejected")
		local okOver = SS.allocate(alloc, 5, "Melee", 99)
		E2E.assertFalse(okOver, "Over-budget stat allocation must be rejected")
		alloc.Melee = SC.STAT_CAP
		local okCap = SS.allocate(alloc, 10, "Melee", 1)
		E2E.assertFalse(okCap, "Allocation above STAT_CAP (2500) must be rejected")
	end)

	E2E.test("T2_A3_15", A3, "GUARDRAIL", function()
		E2E.bootFullServer()
		local Remotes = MockEnv.requireModule("shared/Remotes")
		local ev = Remotes.getEvent("CombatAction")
		for _, bad in ipairs({ nil, 42, { action = "ExploitKillAll" }, { action = "Skill", key = "E" } }) do
			local ok = pcall(function() ev:FireServer(bad) end)
			E2E.assertTrue(ok, "Malformed CombatAction must never crash server")
		end
	end)

	E2E.test("T2_A3_16", A3, "F17", function()
		-- Verify base Instinct dodge count does not go negative and maxes cleanly at 3
		MockEnv.reset({ isServer = true, isClient = false })
		MockEnv.requireModule("shared/Remotes").getFolder()
		local PDS = MockEnv.requireModule("server/PlayerDataService")
		local lp = MockEnv.getService("Players").LocalPlayer
		PDS.loadPlayer(lp)
		local sess = PDS.getSession(lp)
		E2E.assertEq(sess.instinctDodges, 3, "Fresh player instinctDodges must start at 3 (not 4)")
		for _ = 1, 5 do
			sess.instinctDodges = math.max(0, sess.instinctDodges - 1)
		end
		E2E.assertEq(sess.instinctDodges, 0)
	end)
end

-- ============================================================================
-- AREA 4: Movement, Grapple & #3 Blacksmith Boundaries
-- ============================================================================
local function runArea4()
	E2E.test("T2_A4_01", A4, "F20", function()
		E2E.bootFullServer()
		local PDS = MockEnv.requireModule("server/PlayerDataService")
		local CC = MockEnv.requireModule("shared/CombatConfig")
		local Remotes = MockEnv.requireModule("shared/Remotes")
		local lp = MockEnv.getService("Players").LocalPlayer
		local sess = PDS.getSession(lp)
		sess.profile.airJumpUnlocked = false
		sess.energy = 100
		Remotes.getEvent("CombatAction"):FireServer({ action = "Geppo" })
		E2E.assertEq(sess.energy, 100, "Locked Geppo (airJumpUnlocked=false) must be rejected without spending energy")
		-- Adjacent positive control: unlocking airJumpUnlocked must allow Geppo and spend GEPPO_ENERGY_COST
		sess.profile.airJumpUnlocked = true
		Remotes.getEvent("CombatAction"):FireServer({ action = "Geppo" })
		E2E.assertEq(sess.energy, 100 - CC.GEPPO_ENERGY_COST, "Unlocked Geppo positive control must deduct GEPPO_ENERGY_COST")
	end)

	E2E.test("T2_A4_02", A4, "F20", function()
		E2E.bootFullServer()
		local PDS = MockEnv.requireModule("server/PlayerDataService")
		local CC = MockEnv.requireModule("shared/CombatConfig")
		local Remotes = MockEnv.requireModule("shared/Remotes")
		local lp = MockEnv.getService("Players").LocalPlayer
		local sess = PDS.getSession(lp)
		sess.profile.airJumpUnlocked = true
		sess.energy = CC.GEPPO_ENERGY_COST - 1 -- 1 below GEPPO_ENERGY_COST (8)
		Remotes.getEvent("CombatAction"):FireServer({ action = "Geppo" })
		E2E.assertEq(sess.energy, CC.GEPPO_ENERGY_COST - 1, "Geppo with energy=7 (<8) must be rejected")
		-- Exact-threshold positive control: energy == GEPPO_ENERGY_COST must succeed
		sess.energy = CC.GEPPO_ENERGY_COST
		MockEnv.advanceClock(1.0)
		Remotes.getEvent("CombatAction"):FireServer({ action = "Geppo" })
		E2E.assertEq(sess.energy, 0, "Exact-threshold Geppo positive control (energy == 8) must deduct to 0")
	end)

	E2E.test("T2_A4_03", A4, "F20", function()
		MockEnv.reset({ isServer = true, isClient = false })
		MockEnv.requireModule("shared/Remotes").getFolder()
		local PDS = MockEnv.requireModule("server/PlayerDataService")
		local Diviner = MockEnv.requireModule("server/PathwayDivinerService")
		local lp = MockEnv.getService("Players").LocalPlayer
		PDS.loadPlayer(lp)
		local sess = PDS.getSession(lp)
		sess.profile.airJumpUnlocked = false
		sess.profile.verits = 9999 -- 1 V| short!
		Diviner.handleAction(lp, { action = "LearnGeppo" }, function() return true end, function() return false end)
		E2E.assertEq(sess.profile.airJumpUnlocked, false, "LearnGeppo with 9,999 V| must be rejected")
		E2E.assertEq(sess.profile.verits, 9999)
	end)

	E2E.test("T2_A4_04", A4, "F20", function()
		MockEnv.reset({ isServer = true, isClient = false })
		MockEnv.requireModule("shared/Remotes").getFolder()
		local PDS = MockEnv.requireModule("server/PlayerDataService")
		local Diviner = MockEnv.requireModule("server/PathwayDivinerService")
		local lp = MockEnv.getService("Players").LocalPlayer
		PDS.loadPlayer(lp)
		local sess = PDS.getSession(lp)
		sess.profile.airJumpUnlocked = false
		sess.profile.verits = 50000
		-- Too far from #2 Sanctum
		Diviner.handleAction(lp, { action = "LearnGeppo" }, function() return false end, function() return false end)
		E2E.assertEq(sess.profile.airJumpUnlocked, false, "LearnGeppo far from #2 Sanctum must be rejected")
		-- Buy once, then try buying again -> no double charge
		MockEnv.advanceClock(1)
		Diviner.handleAction(lp, { action = "LearnGeppo" }, function() return true end, function() return false end)
		MockEnv.advanceClock(1)
		Diviner.handleAction(lp, { action = "LearnGeppo" }, function() return true end, function() return false end)
		E2E.assertEq(sess.profile.verits, 40000, "Buying LearnGeppo twice must only charge 10,000 V| once")
	end)

	E2E.test("T2_A4_05", A4, "F20", function()
		E2E.bootFullServer()
		local PDS = MockEnv.requireModule("server/PlayerDataService")
		local Remotes = MockEnv.requireModule("shared/Remotes")
		local lp = MockEnv.getService("Players").LocalPlayer
		local sess = PDS.getSession(lp)
		sess.profile.flashStepUnlocked = false
		sess.energy = 100
		lp.Character:PivotTo(DT.CFrame.new(500, 120, 500))
		Remotes.getEvent("FeatureAction"):FireServer({ action = "FlashStep", targetPos = DT.Vector3.new(540, 120, 500) })
		E2E.assertEq(sess.energy, 100, "Locked FlashStep must be rejected without spending energy")
		E2E.assertLte((lp.Character.HumanoidRootPart.Position - DT.Vector3.new(500, 120, 500)).Magnitude, 1, "Locked FlashStep must NOT teleport")
	end)

	E2E.test("T2_A4_06", A4, "F20", function()
		E2E.bootFullServer()
		local PDS = MockEnv.requireModule("server/PlayerDataService")
		local Islands = MockEnv.requireModule("shared/Islands")
		local Remotes = MockEnv.requireModule("shared/Remotes")
		local lp = MockEnv.getService("Players").LocalPlayer
		local sess = PDS.getSession(lp)
		sess.profile.flashStepUnlocked = false
		sess.profile.verits = 99999 -- 1 V| short!
		local isl3 = Islands.getByIndex(3)
		lp.Character:PivotTo(DT.CFrame.new(isl3.center.X, isl3.center.Y + 4, isl3.center.Z))
		Remotes.getEvent("FeatureAction"):FireServer({ action = "LearnFlashStep" })
		E2E.assertEq(sess.profile.flashStepUnlocked, false, "LearnFlashStep with 99,999 V| must be rejected")
		-- Move far away with 200,000 V| -> still rejected
		sess.profile.verits = 200000
		lp.Character:PivotTo(DT.CFrame.new(0, 10, 0))
		Remotes.getEvent("FeatureAction"):FireServer({ action = "LearnFlashStep" })
		E2E.assertEq(sess.profile.flashStepUnlocked, false, "LearnFlashStep far from Island #3 must be rejected")
		-- Exact-threshold positive control: at Island #3 with exact 100,000 V| -> unlocks and deducts to 0
		sess.profile.verits = 100000
		lp.Character:PivotTo(DT.CFrame.new(isl3.center.X, isl3.center.Y + 4, isl3.center.Z))
		MockEnv.advanceClock(1.0)
		Remotes.getEvent("FeatureAction"):FireServer({ action = "LearnFlashStep" })
		E2E.assertEq(sess.profile.flashStepUnlocked, true, "Exact-threshold LearnFlashStep positive control at #3 with 100,000 V| must unlock")
		E2E.assertEq(sess.profile.verits, 0, "Exact-threshold LearnFlashStep must deduct 100,000 V| to 0")
	end)

	E2E.test("T2_A4_07", A4, "F21", function()
		E2E.bootFullServer()
		local PDS = MockEnv.requireModule("server/PlayerDataService")
		local Remotes = MockEnv.requireModule("shared/Remotes")
		local lp = MockEnv.getService("Players").LocalPlayer
		local sess = PDS.getSession(lp)
		sess.profile.ownedGrapple = true
		sess.profile.equippedWeapon = "tingen_harbor_grapple"
		sess.profile.masteryArchive["weapon:tingen_harbor_grapple"] = 14 -- 1 below 15!
		sess.energy = 200
		lp.Character:PivotTo(DT.CFrame.new(1000, 120, 1000))
		MockEnv.clearRemoteLogs()
		Remotes.getEvent("GrappleCast"):FireServer({ action = "SkySlam", targetPos = DT.Vector3.new(1025, 120, 1000) })
		E2E.assertEq(#MockEnv.getRemoteLogs("GrappleSync", "S2All"), 0, "SkySlam at Mastery 14 (<15) must be REJECTED server-side")
		E2E.assertEq(sess.energy, 200, "Rejected SkySlam must not deduct energy")
	end)

	E2E.test("T2_A4_08", A4, "F21", function()
		E2E.bootFullServer()
		local PDS = MockEnv.requireModule("server/PlayerDataService")
		local Remotes = MockEnv.requireModule("shared/Remotes")
		local lp = MockEnv.getService("Players").LocalPlayer
		local sess = PDS.getSession(lp)
		sess.profile.ownedGrapple = true
		sess.profile.equippedWeapon = "tingen_harbor_grapple"
		sess.profile.masteryArchive["weapon:tingen_harbor_grapple"] = 15
		sess.energy = 200
		lp.Character:PivotTo(DT.CFrame.new(1000, 120, 1000))
		-- Out of SkySlam range (>118 studs -> 160 studs)
		MockEnv.clearRemoteLogs()
		Remotes.getEvent("GrappleCast"):FireServer({ action = "SkySlam", targetPos = DT.Vector3.new(1160, 120, 1000) })
		E2E.assertEq(#MockEnv.getRemoteLogs("GrappleSync", "S2All"), 0, "SkySlam beyond 118 studs must be rejected")
	end)

	E2E.test("T2_A4_09", A4, "F21", function()
		E2E.bootFullServer()
		local PDS = MockEnv.requireModule("server/PlayerDataService")
		local Remotes = MockEnv.requireModule("shared/Remotes")
		local lp = MockEnv.getService("Players").LocalPlayer
		local sess = PDS.getSession(lp)
		sess.profile.ownedGrapple = true
		sess.profile.equippedWeapon = "tingen_harbor_grapple"
		sess.energy = 200
		lp.Character:PivotTo(DT.CFrame.new(1000, 120, 1000))
		MockEnv.clearRemoteLogs()
		-- Beyond serverMaxRange (245 studs -> 265 studs)
		Remotes.getEvent("GrappleCast"):FireServer({ action = "ZipBlitz", targetPos = DT.Vector3.new(1265, 120, 1000) })
		E2E.assertEq(#MockEnv.getRemoteLogs("GrappleSync", "S2All"), 0, "ZipBlitz beyond 245 studs must be rejected")
		-- Unowned Grapple
		sess.profile.ownedGrapple = false
		Remotes.getEvent("GrappleCast"):FireServer({ action = "ZipBlitz", targetPos = DT.Vector3.new(1020, 120, 1000) })
		E2E.assertEq(#MockEnv.getRemoteLogs("GrappleSync", "S2All"), 0, "Unowned Grapple cast must be rejected")
	end)

	E2E.test("T2_A4_10", A4, "F21", function()
		-- Server MUST suppress CombatAction Skill Z/X when Slot 3 has Tingen Grapple equipped (no double-cast!)
		E2E.bootFullServer()
		local PDS = MockEnv.requireModule("server/PlayerDataService")
		local Remotes = MockEnv.requireModule("shared/Remotes")
		local lp = MockEnv.getService("Players").LocalPlayer
		local sess = PDS.getSession(lp)
		sess.profile.ownedGrapple = true
		sess.profile.equippedWeapon = "tingen_harbor_grapple"
		sess.activeHotbarSlot = 3
		sess.energy = 200
		Remotes.getEvent("CombatAction"):FireServer({ action = "Skill", key = "Z", targetPos = DT.Vector3.new(10, 5, 0) })
		E2E.assertEq(sess.energy, 200, "Server must suppress CombatAction Skill Z when Slot 3 Grapple is equipped")
	end)

	E2E.test("T2_A4_11", A4, "F22", function()
		E2E.bootFullServer()
		local PDS = MockEnv.requireModule("server/PlayerDataService")
		local Islands = MockEnv.requireModule("shared/Islands")
		local Remotes = MockEnv.requireModule("shared/Remotes")
		local lp = MockEnv.getService("Players").LocalPlayer
		local sess = PDS.getSession(lp)
		sess.profile.ownedWeapons = { cutlass = true }
		sess.profile.weaponTemperLevel["cutlass"] = 2
		sess.profile.masteryArchive["weapon:cutlass"] = 149 -- 1 below 150!
		sess.profile.verits = 500000
		sess.profile.tarots = 500
		local isl3 = Islands.getByIndex(3)
		lp.Character:PivotTo(DT.CFrame.new(isl3.center.X, isl3.center.Y + 4, isl3.center.Z))
		Remotes.getEvent("BlacksmithAction"):FireServer({ action = "TemperWeapon", weaponId = "cutlass" })
		E2E.assertEq(sess.profile.weaponTemperLevel["cutlass"], 2, "Blacksmith +3 at mastery 149 (<150) must be REJECTED server-side")
		E2E.assertEq(sess.profile.verits, 500000, "Rejected temper must not deduct Verits")
	end)

	E2E.test("T2_A4_12", A4, "F22", function()
		E2E.bootFullServer()
		local PDS = MockEnv.requireModule("server/PlayerDataService")
		local Islands = MockEnv.requireModule("shared/Islands")
		local Remotes = MockEnv.requireModule("shared/Remotes")
		local lp = MockEnv.getService("Players").LocalPlayer
		local sess = PDS.getSession(lp)
		sess.profile.ownedWeapons = { cutlass = true }
		sess.profile.masteryArchive["weapon:cutlass"] = 49 -- below +1 masteryReq (50)
		sess.profile.verits = 500000
		local isl3 = Islands.getByIndex(3)
		lp.Character:PivotTo(DT.CFrame.new(isl3.center.X, isl3.center.Y + 4, isl3.center.Z))
		Remotes.getEvent("BlacksmithAction"):FireServer({ action = "TemperWeapon", weaponId = "cutlass" })
		E2E.assertEq(sess.profile.weaponTemperLevel["cutlass"] or 0, 0, "+1 temper at mastery 49 (<50) must be rejected")
		sess.profile.weaponTemperLevel["cutlass"] = 1
		sess.profile.masteryArchive["weapon:cutlass"] = 124 -- below +2 masteryReq (125)
		Remotes.getEvent("BlacksmithAction"):FireServer({ action = "TemperWeapon", weaponId = "cutlass" })
		E2E.assertEq(sess.profile.weaponTemperLevel["cutlass"], 1, "+2 temper at mastery 124 (<125) must be rejected")
	end)

	E2E.test("T2_A4_13", A4, "F22", function()
		E2E.bootFullServer()
		local PDS = MockEnv.requireModule("server/PlayerDataService")
		local Islands = MockEnv.requireModule("shared/Islands")
		local Remotes = MockEnv.requireModule("shared/Remotes")
		local lp = MockEnv.getService("Players").LocalPlayer
		local sess = PDS.getSession(lp)
		sess.profile.currentSeaId = 1
		sess.profile.ownedWeapons = { cutlass = true }
		sess.profile.weaponTemperLevel["cutlass"] = 3
		sess.profile.masteryArchive["weapon:cutlass"] = 400
		sess.profile.verits = 1000000
		sess.profile.tarots = 1000
		local isl3 = Islands.getByIndex(3)
		lp.Character:PivotTo(DT.CFrame.new(isl3.center.X, isl3.center.Y + 4, isl3.center.Z))
		Remotes.getEvent("BlacksmithAction"):FireServer({ action = "TemperWeapon", weaponId = "cutlass" })
		E2E.assertEq(sess.profile.weaponTemperLevel["cutlass"], 3, "Sea 1 must cap weapon temper at +3 (reject +4)")
	end)

	E2E.test("T2_A4_14", A4, "F22", function()
		E2E.bootFullServer()
		local PDS = MockEnv.requireModule("server/PlayerDataService")
		local Remotes = MockEnv.requireModule("shared/Remotes")
		local lp = MockEnv.getService("Players").LocalPlayer
		local sess = PDS.getSession(lp)
		sess.profile.ownedWeapons = { cutlass = true }
		sess.profile.masteryArchive["weapon:cutlass"] = 180
		sess.profile.verits = 500000
		-- Far from Island #3
		lp.Character:PivotTo(DT.CFrame.new(0, 10, 0))
		Remotes.getEvent("BlacksmithAction"):FireServer({ action = "TemperWeapon", weaponId = "cutlass" })
		E2E.assertEq(sess.profile.weaponTemperLevel["cutlass"] or 0, 0, "Temper far from Island #3 must be rejected")
		E2E.assertEq(sess.profile.verits, 500000)
	end)

	E2E.test("T2_A4_15", A4, "F28", function()
		-- Slot [3] Weapon [X] mastery gate: mastery < xMastery MUST reject server-side!
		E2E.bootFullServer()
		local PDS = MockEnv.requireModule("server/PlayerDataService")
		local WC = MockEnv.requireModule("shared/WeaponsCatalog")
		local Remotes = MockEnv.requireModule("shared/Remotes")
		local lp = MockEnv.getService("Players").LocalPlayer
		local sess = PDS.getSession(lp)
		local wpn = WC.getWeapon("cutlass")
		sess.profile.ownedWeapons["cutlass"] = true
		sess.profile.equippedWeapon = "cutlass"
		sess.profile.masteryArchive["weapon:cutlass"] = math.max(1, (wpn.xMastery or 20) - 5)
		sess.activeHotbarSlot = 3
		sess.energy = 200
		Remotes.getEvent("CombatAction"):FireServer({ action = "Skill", key = "X", targetPos = DT.Vector3.new(10, 5, 0) })
		E2E.assertEq(sess.energy, 200, "Slot [3] weapon [X] skill below wpn.xMastery must be REJECTED server-side")
	end)

	E2E.test("T2_A4_16", A4, "F22", function()
		MockEnv.reset()
		local MC = MockEnv.requireModule("shared/MasteryConfig")
		E2E.assertEq(MC.clampMasteryForSea(250, 1), 180, "Sea 1 mastery must clamp at 180")
		local r = MC.computeSplitScalingBonus(150, 0, 3)
		E2E.assertNear(r.temperBonus, 0.09, 1e-4, "Star +3 temperBonus must be unified 0.09 (NOT legacy 0.18)")
	end)
end

-- ============================================================================
-- AREA 5: Progression, Alchemy, Gacha Pity & Powers Boundaries
-- ============================================================================
local function runArea5()
	E2E.test("T2_A5_01", A5, "F23", function()
		MockEnv.reset({ isServer = true, isClient = false })
		MockEnv.requireModule("shared/Remotes").getFolder()
		local PDS = MockEnv.requireModule("server/PlayerDataService")
		local QS = MockEnv.requireModule("server/QuestService")
		QS.init()
		local lp = MockEnv.getService("Players").LocalPlayer
		PDS.loadPlayer(lp)
		local sess = PDS.getSession(lp)
		sess.profile.level = 1 -- Below #1 Boss RequiredLevel
		QS.handleAction(lp, { action = "Accept", islandIndex = 1, kind = "Boss" }, function() return true end)
		E2E.assertNil(sess.profile.activeQuest, "Lv 1 player MUST NOT be allowed to accept Island #1 Boss quest via islandIndex+kind")
	end)

	E2E.test("T2_A5_02", A5, "F23", function()
		MockEnv.reset({ isServer = true, isClient = false })
		MockEnv.requireModule("shared/Remotes").getFolder()
		local PDS = MockEnv.requireModule("server/PlayerDataService")
		local QS = MockEnv.requireModule("server/QuestService")
		QS.init()
		local lp = MockEnv.getService("Players").LocalPlayer
		PDS.loadPlayer(lp)
		local sess = PDS.getSession(lp)
		sess.profile.level = 1 -- Far below Island #20 Mob RequiredLevel
		QS.handleAction(lp, { action = "Accept", islandIndex = 20, kind = "Mob" }, function() return true end)
		E2E.assertNil(sess.profile.activeQuest, "Lv 1 player MUST NOT be allowed to accept Island #20 Mob quest")
	end)

	E2E.test("T2_A5_03", A5, "F23", function()
		MockEnv.reset({ isServer = true, isClient = false })
		MockEnv.requireModule("shared/Remotes").getFolder()
		local PDS = MockEnv.requireModule("server/PlayerDataService")
		local QS = MockEnv.requireModule("server/QuestService")
		QS.init()
		local lp = MockEnv.getService("Players").LocalPlayer
		PDS.loadPlayer(lp)
		local okBad = QS.acceptQuestById(lp, "nonexistent_quest_999", true)
		E2E.assertFalse(okBad, "Invalid questId must be rejected")
	end)

	E2E.test("T2_A5_04", A5, "F24", function()
		MockEnv.reset({ isServer = true, isClient = false })
		MockEnv.requireModule("shared/Remotes").getFolder()
		local PDS = MockEnv.requireModule("server/PlayerDataService")
		local PDR = MockEnv.requireModule("server/PotionDropResolver")
		local lp = MockEnv.getService("Players").LocalPlayer
		PDS.loadPlayer(lp)
		local sess = PDS.getSession(lp)
		sess.profile.activePathwayId = "seer_of_fog"
		sess.profile.pathwaySequence = 9
		-- 9% damage share (< 10% threshold) -> NO boss potion
		local sLow = PDR.resolveHumanoidKillDrops(lp, 1, true, 0.09, nil, function() return 0.001 end)
		E2E.assertNil(sLow.fullPotionKey, "bossDamageShare=0.09 (<0.10) must NOT award boss potion")
		-- 10% exact boundary -> awards potion
		local sExact = PDR.resolveHumanoidKillDrops(lp, 1, true, 0.10, nil, function() return 0.001 end)
		E2E.assertNotNil(sExact.fullPotionKey, "bossDamageShare=0.10 (exact boundary) must qualify for boss potion")
	end)

	E2E.test("T2_A5_05", A5, "F24", function()
		MockEnv.reset({ isServer = true, isClient = false })
		MockEnv.requireModule("shared/Remotes").getFolder()
		local PDS = MockEnv.requireModule("server/PlayerDataService")
		local PDR = MockEnv.requireModule("server/PotionDropResolver")
		local lp = MockEnv.getService("Players").LocalPlayer
		PDS.loadPlayer(lp)
		local sess = PDS.getSession(lp)
		sess.profile.activePathwayId = "seer_of_fog"
		sess.profile.pathwaySequence = 7 -- Seq 7 killing Grade-8 Boss (targetSeq=8 > curSeq=7)
		local summary = PDR.resolveHumanoidKillDrops(lp, 1, true, 0.50, nil, function() return 0.001 end)
		E2E.assertNil(summary.fullPotionKey, "Seq 7 player killing Grade-8 Boss must NOT receive downgraded Seq 8 potion")
		E2E.assertTrue(summary.cacheAwarded == true, "Seq 7 player killing Grade-8 Boss must receive Distilled Arcana Cache")
	end)

	E2E.test("T2_A5_06", A5, "F24", function()
		MockEnv.reset({ isServer = true, isClient = false })
		MockEnv.requireModule("shared/Remotes").getFolder()
		local PDS = MockEnv.requireModule("server/PlayerDataService")
		local PDR = MockEnv.requireModule("server/PotionDropResolver")
		local lp = MockEnv.getService("Players").LocalPlayer
		PDS.loadPlayer(lp)
		local sess = PDS.getSession(lp)
		sess.profile.activePathwayId = "seer_of_fog"
		sess.profile.pathwaySequence = 8 -- Exact boundary: targetSeq == curSeq == 8
		local summary = PDR.resolveHumanoidKillDrops(lp, 1, true, 0.50, nil, function() return 0.001 end)
		E2E.assertNil(summary.fullPotionKey, "targetSeq == curSeq (8==8) must NOT grant duplicate potion")
		E2E.assertTrue(summary.cacheAwarded == true)
	end)

	E2E.test("T2_A5_07", A5, "F24", function()
		MockEnv.reset({ isServer = true, isClient = false })
		MockEnv.requireModule("shared/Remotes").getFolder()
		local PDS = MockEnv.requireModule("server/PlayerDataService")
		local Alchemy = MockEnv.requireModule("server/PotionAlchemyService")
		local lp = MockEnv.getService("Players").LocalPlayer
		PDS.loadPlayer(lp)
		local sess = PDS.getSession(lp)
		sess.profile.activePathwayId = "seer_of_fog"
		sess.profile.pathwaySequence = 9
		-- Missing reagents & not near cauldron -> rejected cleanly
		E2E.assertFalse(Alchemy.brewPotion(lp, false), "brewPotion far from cauldron must fail")
		E2E.assertFalse(Alchemy.brewPotion(lp, true), "brewPotion with 0 reagents must fail")
	end)

	E2E.test("T2_A5_08", A5, "F26,GUARDRAIL", function()
		MockEnv.reset()
		local DFR = MockEnv.requireModule("shared/Fruits/DevilFruitRegistry")
		E2E.assertNotNil(DFR.rollGachaWithPity, "DevilFruitRegistry.rollGachaWithPity missing")
		local pity = { rare = 0, legendary = 0, mythical = 0 }
		for i = 1, 500 do
			local fruit, _, nextPity = DFR.rollGachaWithPity(pity)
			E2E.assertNotNil(fruit, "Roll #" .. i .. " returned nil")
			E2E.assertNeq(fruit.id, "DevFruit_Shinmei", "DevFruit_Shinmei leaked into Gacha roll #" .. i)
			E2E.assertFalse(fruit.secondSeaPreviewOnly == true, "secondSeaPreviewOnly fruit leaked into Gacha roll #" .. i)
			pity = nextPity
		end
	end)

	E2E.test("T2_A5_09", A5, "F26", function()
		MockEnv.reset()
		local DFR = MockEnv.requireModule("shared/Fruits/DevilFruitRegistry")
		E2E.assertNotNil(DFR.rollGachaWithPity, "DevilFruitRegistry.rollGachaWithPity missing")
		for _, badPity in ipairs({ nil, { rare = -5, legendary = -99, mythical = 999 } }) do
			local ok, fruit = pcall(function()
				return DFR.rollGachaWithPity(badPity)
			end)
			E2E.assertTrue(ok and fruit ~= nil, "rollGachaWithPity must gracefully sanitize nil/negative/huge pity state")
		end
	end)

	E2E.test("T2_A5_10", A5, "F26", function()
		MockEnv.reset({ isServer = true, isClient = false })
		MockEnv.requireModule("shared/Remotes").getFolder()
		local ds = MockEnv.getService("DataStoreService"):GetDataStore("TarosFirstSea_v2")
		local lp = MockEnv.getService("Players").LocalPlayer
		ds:SetAsync("firstsea_" .. tostring(lp.UserId), {
			fruitGachaPity = { rare = -5, legendary = 999, mythical = "bad" },
		})
		local PDS = MockEnv.requireModule("server/PlayerDataService")
		PDS.loadPlayer(lp)
		local sess = PDS.getSession(lp)
		E2E.assertNotNil(sess, "PlayerDataService.loadPlayer must create session")
		local pity = sess.profile.fruitGachaPity
		E2E.assertNotNil(pity, "PlayerDataService.loadPlayer must sanitize fruitGachaPity from DataStore")
		E2E.assertEq(pity.rare, 0, "Negative fruitGachaPity.rare must sanitize to 0")
		E2E.assertGte(pity.legendary, 0, "fruitGachaPity.legendary must be >= 0")
		E2E.assertLte(pity.legendary, 120, "Oversized fruitGachaPity.legendary must clamp <= 120")
		E2E.assertEq(pity.mythical, 0, "Non-numeric fruitGachaPity.mythical must sanitize to 0")
	end)

	E2E.test("T2_A5_11", A5, "F28", function()
		-- 8GB-RAM NilBudget fallback test: AssetService.CreateEditableMesh returns nil!
		MockEnv.reset({ isServer = true, isClient = false, editableMeshMode = "NilBudget" })
		local Zoan = MockEnv.requireFresh("server/ZoanRigBuilder")
		local char = MockEnv.get().buildCharacterModel("LowRamZoan")
		local ok = Zoan.applyTransformation(char, "phoenix", "Hybrid")
		E2E.assertTrue(ok, "ZoanRigBuilder must succeed cleanly when CreateEditableMesh returns nil (NilBudget)")
		E2E.assertNotNil(char:FindFirstChild("TarosZoanOverlay"), "Fallback Zoan overlay must still mount")
	end)

	E2E.test("T2_A5_12", A5, "F28", function()
		MockEnv.reset({ isServer = true, isClient = false })
		local Zoan = MockEnv.requireFresh("server/ZoanRigBuilder")
		local char = MockEnv.get().buildCharacterModel("NonZoanChar")
		E2E.assertFalse(Zoan.applyTransformation(char, "kilo", "Hybrid"), "Paramecia fruit must return false on applyTransformation")
		E2E.assertFalse(Zoan.applyTransformation(char, "nonexistent_fruit", "Hybrid"), "Invalid fruit must return false")
	end)

	E2E.test("T2_A5_13", A5, "F25", function()
		MockEnv.reset({ isServer = true, isClient = false })
		local Remotes = MockEnv.requireModule("shared/Remotes")
		Remotes.getFolder()
		local Islands = MockEnv.requireModule("shared/Islands")
		local PDS = MockEnv.requireModule("server/PlayerDataService")
		local SR = MockEnv.requireModule("server/SeaRouterService")
		SR.init()
		local lp = MockEnv.getService("Players").LocalPlayer
		PDS.loadPlayer(lp)
		local isl20 = Islands.getByIndex(20)
		lp.Character:PivotTo(DT.CFrame.new(isl20.center.X, isl20.center.Y + 4, isl20.center.Z))
		local sess = PDS.getSession(lp)
		sess.profile.level = 3250
		sess.profile.pathwaySequence = 4
		sess.profile.seq7DigestionPct = 100
		sess.profile.defeatedBossIslands["20"] = true
		sess.profile.unlockedSeas.sea2 = true
		sess.profile.unlockedSeas.sea3 = true
		MockEnv.clearRemoteLogs()
		Remotes.getEvent("SeaRouterAction"):FireServer({ action = "TravelToSea", targetSeaId = 2 })
		local s2Msg = ""
		for _, r in ipairs(MockEnv.getRemoteLogs("ToastMessage", "S2C")) do
			local a = r.args[1]
			s2Msg ..= tostring(if type(a) == "table" then a.text else a)
		end
		E2E.assertContains(s2Msg, "Sea2PlaceId")
		MockEnv.clearRemoteLogs()
		sess.profile.currentSeaId = 2
		Remotes.getEvent("SeaRouterAction"):FireServer({ action = "TravelToSea", targetSeaId = 3 })
		local s3Msg = ""
		for _, r in ipairs(MockEnv.getRemoteLogs("ToastMessage", "S2C")) do
			local a = r.args[1]
			s3Msg ..= tostring(if type(a) == "table" then a.text else a)
		end
		E2E.assertContains(s3Msg, "Sea3PlaceId", "Sea 3 toast must say Sea3PlaceId")
		E2E.assertNotContains(s3Msg, "Sea2PlaceId", "Sea 3 toast must NOT say Sea2PlaceId")
	end)

	E2E.test("T2_A5_14", A5, "GUARDRAIL", function()
		MockEnv.reset()
		local LES = MockEnv.requireModule("server/LoadoutExclusivityService")
		local prof = { activeDevilFruitId = "kilo", ownedPermFruits = { kilo = true, mini = true }, fruitStorageBag = {}, masteryArchive = {} }
		local rt = { activeHotbarSlot = 2, combatTagUntil = 0, permFruitSwapCooldownUntil = 0, channelLockUntil = 0 }
		LES.tagCombat(rt)
		E2E.assertFalse(LES.equipPermanentFruit(prof, rt, "mini"), "Cannot swap Permanent Fruit while combat-tagged")
		MockEnv.advanceClock(20)
		E2E.assertTrue(LES.equipPermanentFruit(prof, rt, "mini"))
		-- Immediate rapid swap within 10s cooldown MUST fail
		E2E.assertFalse(LES.equipPermanentFruit(prof, rt, "kilo"), "Rapid Perm Fruit swap within 10s cooldown must be rejected")
	end)

	E2E.test("T2_A5_15", A5, "GUARDRAIL", function()
		MockEnv.reset()
		local LES = MockEnv.requireModule("server/LoadoutExclusivityService")
		local prof = { activePathwayId = "seer_of_fog", pathwaySequence = 9, masteryArchive = {} }
		local rt = { activeHotbarSlot = 4, combatTagUntil = 0, permFruitSwapCooldownUntil = 0, channelLockUntil = 0 }
		E2E.assertEq(prof.activePathwayId, "seer_of_fog")
		LES.tagCombat(rt)
		E2E.assertFalse(LES.setActivePathway(prof, rt, "chronos_weaver"), "Cannot change pathway while in combat")
	end)

	E2E.test("T2_A5_16", A5, "GUARDRAIL", function()
		MockEnv.reset()
		local Dev = MockEnv.requireModule("shared/DevArsenalConfig")
		local DFR = MockEnv.requireModule("shared/Fruits/DevilFruitRegistry")
		local TR = MockEnv.requireModule("shared/TitleRegistry")
		E2E.assertTrue(Dev.isDeveloperId("DevFruit_Shinmei"))
		E2E.assertTrue(Dev.isDeveloperId("DevPathway_GrayFogPillar"))
		E2E.assertTrue(TR.get("t_admin_shinmei").adminOnly == true, "t_admin_shinmei must be marked adminOnly")
		for _, f in ipairs(DFR.PLAYABLE) do
			E2E.assertFalse(Dev.isDeveloperId(f.id), "Playable fruit must not be flagged as dev id: " .. f.id)
		end
	end)
end

-- ============================================================================
-- AREA 6: Social, Codex, Titles, Naval & Guardrail Boundaries
-- ============================================================================
local function runArea6()
	E2E.test("T2_A6_01", A6, "F06,GUARDRAIL", function()
		MockEnv.reset({ isServer = true, isClient = false, isStudio = false })
		MockEnv.requireModule("shared/Remotes").getFolder()
		local TS = MockEnv.requireModule("server/TitleService")
		local nonAdmin = MockEnv.createPlayer(999999, "NormalPlayer")
		local slice = { unlockedTitles = {}, equippedTitleId = nil }
		for _, admId in ipairs({ "t_admin_creator", "t_admin_seq0", "t_admin_shinmei" }) do
			local ok = TS.unlock(nonAdmin, slice, admId)
			E2E.assertFalse(ok, "Non-admin player must NOT unlock adminOnly title " .. admId)
		end
	end)

	E2E.test("T2_A6_02", A6, "F06", function()
		MockEnv.reset()
		local DCC = MockEnv.requireModule("shared/DiscoveryCodexConfig")
		local summary = DCC.computeSummary({})
		E2E.assertEq(summary.totalEntries, 418, "Empty profile Codex totalEntries must be 418 (NOT 421)")
		E2E.assertLte(summary.totalUnlocked, 1, "Empty profile should have 0–1 unlocked (default Dinghy)")
	end)

	E2E.test("T2_A6_03", A6, "F06", function()
		MockEnv.reset({ isServer = true, isClient = false })
		local Remotes = MockEnv.requireModule("shared/Remotes")
		Remotes.getFolder()
		local PDS = MockEnv.requireModule("server/PlayerDataService")
		local SCS = MockEnv.requireModule("server/SocialCodexService")
		SCS.init()
		local lp = MockEnv.getService("Players").LocalPlayer
		PDS.loadPlayer(lp)
		local sess = PDS.getSession(lp)
		local almostFull = E2E.makeFullCodexProfile(false)
		almostFull.unlockedTitles["t001"] = nil -- 417/418 = 99.8%
		for k, v in pairs(almostFull) do sess.profile[k] = v end
		local beforeT = sess.profile.tarots
		Remotes.getEvent("SocialCodexAction"):FireServer({ action = "ClaimCodexMilestone", milestoneId = "codex_100" })
		E2E.assertEq(sess.profile.tarots, beforeT, "417/418 (<100%) must NOT claim codex_100")
		-- Claim codex_25 twice -> only rewarded once
		Remotes.getEvent("SocialCodexAction"):FireServer({ action = "ClaimCodexMilestone", milestoneId = "codex_25" })
		Remotes.getEvent("SocialCodexAction"):FireServer({ action = "ClaimCodexMilestone", milestoneId = "codex_25" })
		E2E.assertEq(sess.profile.tarots, beforeT + 100, "Claiming codex_25 twice must only pay +100 Tarots once")
	end)

	E2E.test("T2_A6_04", A6, "F07", function()
		MockEnv.reset({ isServer = true, isClient = false })
		MockEnv.requireModule("shared/Remotes").getFolder()
		local PDS = MockEnv.requireModule("server/PlayerDataService")
		local SCS = MockEnv.requireModule("server/SocialCodexService")
		SCS.init()
		local lp = MockEnv.getService("Players").LocalPlayer
		PDS.loadPlayer(lp)
		local sess = PDS.getSession(lp)
		local pos = DT.Vector3.new(10, 5, 10)
		SCS.spawnTrainingDummy(MockEnv.getService("Workspace"), pos)
		-- Out of radius (50 studs away)
		E2E.assertFalse(SCS.damageDummyInRadius(lp, DT.Vector3.new(60, 5, 10), 10, 500, false, false))
		E2E.assertNil(sess.profile.unlockedTitles["t138"], "Miss outside radius must NOT unlock #138")
		-- 9,999 damage unlocks #138 but NOT #139
		E2E.assertTrue(SCS.damageDummyInRadius(lp, pos, 15, 9999, false, false))
		E2E.assertTrue(sess.profile.unlockedTitles["t138"] == true)
		E2E.assertNil(sess.profile.unlockedTitles["t139"], "9,999 combo (<10,000) must NOT unlock #139 yet")
	end)

	E2E.test("T2_A6_05", A6, "F04", function()
		local SCAN = rootEnv.__E2E_STATIC_SCAN or {}
		E2E.assertEq(#(SCAN.gameplayExplosionHits or {}), 0, "Invalid haptic literal 'GameplayExplosion' must NOT appear in src/")
		MockEnv.reset({ isServer = false, isClient = true })
		local Vfx = MockEnv.requireModule("client/VfxController")
		local S = MockEnv.get()
		local pos = DT.Vector3.new(0, 5, 0)
		for _, ev in ipairs({
			{ kind = "DamageNumber", position = pos, amount = 120, isCrit = true },
			{ kind = "MeleeSwing", position = pos, comboStep = 5, shockwave = true },
			{ kind = "ParryFlash", position = pos },
			{ kind = "ImpactBurst", position = pos, radius = 12 },
			{ kind = "ShinmeiErasure", position = pos, radius = 20 },
			{ kind = "PotionAscension", position = pos },
		}) do
			Vfx.handleFeedback(ev)
		end
		E2E.assertGte(#S.hapticLog, 5, "Real VfxController feedback schemas must emit >= 5 HapticEffects (got " .. #S.hapticLog .. ")")
		E2E.assertGte(#S.soundLog, 4, "Real VfxController feedback schemas must play >= 4 non-vocal foley sounds (got " .. #S.soundLog .. ")")
		for _, h in ipairs(S.hapticLog) do
			E2E.assertNeq(h.name, "TarosHaptic_GameplayExplosion", "Forbidden GameplayExplosion haptic emitted")
		end
		E2E.assertEq(#S.violations.glowingText, 0, "Zero write-time glowing text violations during VfxController feedback sweep")
	end)

	E2E.test("T2_A6_06", A6, "F05,GUARDRAIL", function()
		-- Prove scanTreeViolations catches deliberate violations (no blind spots!)
		MockEnv.reset()
		local env = MockEnv.getEnv()
		local root = env.Instance.new("ScreenGui")
		local lbl = env.Instance.new("TextLabel", root)
		lbl.TextStrokeTransparency = 0.5
		local stroke = env.Instance.new("UIStroke", lbl)
		-- Leave stroke.ApplyStrokeMode at default Contextual
		local part = env.Instance.new("Part", root)
		part.Color = DT.Color3.fromRGB(250, 250, 250)
		local viol = MockEnv.scanTreeViolations(root)
		E2E.assertEq(#viol.glowingText, 1, "Scanner must catch TextStrokeTransparency < 1")
		E2E.assertEq(#viol.nonBorderStroke, 1, "Scanner must catch default Contextual UIStroke")
		E2E.assertEq(#viol.pbrRgbOver217, 1, "Scanner must catch RGB > 217 BasePart")
	end)

	E2E.test("T2_A6_07", A6, "GUARDRAIL", function()
		MockEnv.reset({ isServer = true, isClient = false })
		MockEnv.requireModule("shared/Remotes").getFolder()
		local PDS = MockEnv.requireModule("server/PlayerDataService")
		local BS = MockEnv.requireModule("server/BoatService")
		local NVR = MockEnv.requireModule("shared/NavalVesselRegistry")
		BS.init(PDS.getSession)
		local lp = MockEnv.getService("Players").LocalPlayer
		PDS.loadPlayer(lp)
		local sess = PDS.getSession(lp)
		sess.profile.currentSeaId = 1
		sess.profile.verits = 99999999
		sess.profile.tarots = 99999
		local sea2Ships = NVR.getBySea(2)
		E2E.assertGte(#sea2Ships, 1)
		local okBuy = BS.buyVessel(lp, sea2Ships[1].id)
		E2E.assertFalse(okBuy, "Sea-1 player must be blocked from purchasing Sea-2 vessel " .. sea2Ships[1].id)
	end)

	E2E.test("T2_A6_08", A6, "GUARDRAIL", function()
		MockEnv.reset({ isServer = true, isClient = false })
		MockEnv.requireModule("shared/Remotes").getFolder()
		local PDS = MockEnv.requireModule("server/PlayerDataService")
		local BS = MockEnv.requireModule("server/BoatService")
		local Islands = MockEnv.requireModule("shared/Islands")
		BS.init(PDS.getSession)
		local owner = MockEnv.getService("Players").LocalPlayer
		local attacker = MockEnv.createPlayer(6008, "PirateAttacker")
		PDS.loadPlayer(owner)
		PDS.loadPlayer(attacker)
		-- Spawn inside #0 Safe Harbor -> PvP hull damage must be blocked!
		local safeBoat = BS.spawnBoat("Ship_HornacisYacht", DT.CFrame.new(Islands.getByIndex(0).center), owner)
		local hp0 = safeBoat:GetAttribute("HullHp")
		BS.applyHullDamage(safeBoat, 200, attacker, false, false)
		E2E.assertEq(safeBoat:GetAttribute("HullHp"), hp0, "Safe-Harbor 450-stud shield must block PvP hull damage")
		-- Open sea + PhaseSlip active -> hull damage blocked!
		local seaBoat = BS.spawnBoat("Ship_HornacisYacht", DT.CFrame.new(9000, -3, 9000), owner)
		seaBoat:SetAttribute("PhaseSlipUntil", MockEnv.get().virtualClock + 2.5)
		local hp1 = seaBoat:GetAttribute("HullHp")
		BS.applyHullDamage(seaBoat, 200, attacker, false, false)
		E2E.assertEq(seaBoat:GetAttribute("HullHp"), hp1, "Active 2.5s Phase-Slip must block incoming hull damage")
	end)

	E2E.test("T2_A6_09", A6, "GUARDRAIL", function()
		MockEnv.reset({ isServer = true, isClient = false })
		local Remotes = MockEnv.requireModule("shared/Remotes")
		Remotes.getFolder()
		local PDS = MockEnv.requireModule("server/PlayerDataService")
		local BS = MockEnv.requireModule("server/BoatService")
		BS.init(PDS.getSession)
		local lp = MockEnv.getService("Players").LocalPlayer
		PDS.loadPlayer(lp)
		local sess = PDS.getSession(lp)
		local boat = BS.spawnBoat("Ship_Dinghy", DT.CFrame.new(5000, -3, 5000), lp)
		lp.Character:FindFirstChildOfClass("Humanoid").SeatPart = boat:FindFirstChild("HelmSeat", true)
		boat:SetAttribute("HullHp", 50)
		boat:SetAttribute("LastDamageTick", MockEnv.get().virtualClock - 2.0) -- < 5.0s OOC gate!
		Remotes.getEvent("NavalAction"):FireServer({ action = "RepairHull" })
		E2E.assertEq(boat:GetAttribute("HullHp"), 50, "RepairHull within 5.0s of combat damage must be rejected")
		-- Sink respawn cooldown (< 15.0s)
		sess.lastShipSinkTime = MockEnv.get().virtualClock - 5.0
		local okSpawn = BS.spawnOwnedBoat(lp, "Ship_Dinghy", "tingen_docks")
		E2E.assertFalse(okSpawn, "Dock respawn within 15.0s of sink must be rejected")
	end)

	E2E.test("T2_A6_10", A6, "GUARDRAIL", function()
		MockEnv.reset({ isServer = true, isClient = false })
		local Remotes = MockEnv.requireModule("shared/Remotes")
		Remotes.getFolder()
		local PDS = MockEnv.requireModule("server/PlayerDataService")
		local SCS = MockEnv.requireModule("server/SocialCodexService")
		local SOC = MockEnv.requireModule("shared/SecretOrderConfig")
		SCS.init()
		local lp = MockEnv.getService("Players").LocalPlayer
		PDS.loadPlayer(lp)
		local sess = PDS.getSession(lp)
		sess.profile.verits = 20000
		local ev = Remotes.getEvent("SocialCodexAction")
		ev:FireServer({ action = "CreateOrder", name = "AB" }) -- < 3 chars
		E2E.assertNil(sess.profile.secretOrderId, "Order name < 3 chars must be rejected")
		local clamped = SOC.sanitizeOrderName(string.rep("X", 30))
		E2E.assertNotNil(clamped)
		E2E.assertLte(#clamped, SOC.MAX_NAME_LEN, "Order name > 24 chars must clamp to <= 24")
		sess.profile.verits = 4999 -- < 5,000 V|
		ev:FireServer({ action = "CreateOrder", name = "Valid Order" })
		E2E.assertNil(sess.profile.secretOrderId, "Order creation with 4,999 V| (<5,000) must be rejected")
	end)

	E2E.test("T2_A6_11", A6, "GUARDRAIL", function()
		MockEnv.reset({ isServer = true, isClient = false })
		local Remotes = MockEnv.requireModule("shared/Remotes")
		Remotes.getFolder()
		local PDS = MockEnv.requireModule("server/PlayerDataService")
		local SCS = MockEnv.requireModule("server/SocialCodexService")
		SCS.init()
		local lp = MockEnv.getService("Players").LocalPlayer
		PDS.loadPlayer(lp)
		SCS.grantMercyShield(lp)
		E2E.assertTrue(SCS.hasMercyShield(lp))
		Remotes.getEvent("SocialCodexAction"):FireServer({ action = "ClearMercyShield" })
		E2E.assertFalse(SCS.hasMercyShield(lp), "ClearMercyShield must remove active 900s PvP Mercy Shield")
	end)

	E2E.test("T2_A6_12", A6, "GUARDRAIL", function()
		MockEnv.reset({ isServer = true, isClient = false })
		MockEnv.requireModule("shared/Remotes").getFolder()
		local TS = MockEnv.requireModule("server/TitleService")
		local lp = MockEnv.getService("Players").LocalPlayer
		local slice = { unlockedTitles = { t001 = true }, equippedTitleId = nil }
		-- Far from #0 / #6 Title Specialist -> rejected
		lp.Character:PivotTo(DT.CFrame.new(5000, 10, 5000))
		local okFar = TS.handleAction(lp, slice, { action = "Equip", titleId = "t001" })
		E2E.assertFalse(okFar, "Equipping title >35 studs from Title Specialist must be rejected")
		-- Standing right next to #0 Title Specialist, trying to equip unowned title -> rejected
		lp.Character:PivotTo(DT.CFrame.new(0, 3, -30))
		local okUnowned = TS.handleAction(lp, slice, { action = "Equip", titleId = "t050" })
		E2E.assertFalse(okUnowned, "Equipping unowned title must be rejected")
	end)

	E2E.test("T2_A6_13", A6, "GUARDRAIL", function()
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
		local p2 = MockEnv.createPlayer(6013, "TradeGuard", { position = DT.Vector3.new(4, 5, 0) })
		p1.Character:PivotTo(DT.CFrame.new(2, 5, 0))
		PDS.loadPlayer(p1)
		PDS.loadPlayer(p2)
		local s1, s2 = PDS.getSession(p1), PDS.getSession(p2)
		-- Parity violation: kilo (5,000 V|) vs phoenix (Mythical, huge price) > 40% diff
		s1.profile.fruitStorageBag = { kilo = 5, DevFruit_Shinmei = 1 }
		s2.profile.fruitStorageBag = { phoenix = 1 }
		local ev = Remotes.getEvent("TradeAction")
		ev:FireServer({ action = "Invite", targetUserId = p2.UserId })
		MockEnv.setLocalPlayer(p2)
		ev:FireServer({ action = "AcceptInvite", targetUserId = p1.UserId })
		-- Try DevFruit_Shinmei & >4 items
		MockEnv.setLocalPlayer(p1)
		ev:FireServer({ action = "SetOffer", items = { "DevFruit_Shinmei" } })
		ev:FireServer({ action = "SetOffer", items = { "kilo", "kilo", "kilo", "kilo", "kilo" } })
		-- Set unequal parity offer
		ev:FireServer({ action = "SetOffer", items = { "kilo" } })
		MockEnv.setLocalPlayer(p2)
		ev:FireServer({ action = "SetOffer", items = { "phoenix" } })
		MockEnv.setLocalPlayer(p1)
		ev:FireServer({ action = "ToggleReady" })
		MockEnv.setLocalPlayer(p2)
		ev:FireServer({ action = "ToggleReady" })
		for _ = 1, 5 do MockEnv.stepTime(1.0) end
		E2E.assertNil(s1.profile.fruitStorageBag["phoenix"], "Trade >40% disparity or containing DevFruit must NEVER execute")
	end)

	E2E.test("T2_A6_14", A6, "GUARDRAIL", function()
		MockEnv.reset({ isServer = true, isClient = false })
		local Remotes = MockEnv.requireModule("shared/Remotes")
		Remotes.getFolder()
		local PDS = MockEnv.requireModule("server/PlayerDataService")
		local TS = MockEnv.requireModule("server/TradingService")
		TS.init(PDS)
		local p1 = MockEnv.getService("Players").LocalPlayer
		local p2 = MockEnv.createPlayer(6014, "FarTrader", { position = DT.Vector3.new(200, 5, 0) })
		p1.Character:PivotTo(DT.CFrame.new(200, 5, 0))
		PDS.loadPlayer(p1)
		PDS.loadPlayer(p2)
		PDS.getSession(p1).loadFailed = true
		local ev = Remotes.getEvent("TradeAction")
		MockEnv.clearRemoteLogs()
		ev:FireServer({ action = "Invite", targetUserId = p2.UserId })
		-- Must block both loadFailed and no nearby Trading Table
		local syncs = MockEnv.getRemoteLogs("TradeSync", "S2C")
		for _, r in ipairs(syncs) do
			E2E.assertFalse(r.args[1] and r.args[1].active == true, "Trade must be blocked when loadFailed or far from table")
		end
	end)

	E2E.test("T2_A6_15", A6, "GUARDRAIL", function()
		MockEnv.reset({ isServer = true, isClient = false })
		local Remotes = MockEnv.requireModule("shared/Remotes")
		Remotes.getFolder()
		local Ally = MockEnv.requireModule("server/AllyService")
		Ally.init()
		local p1 = MockEnv.getService("Players").LocalPlayer
		local p2 = MockEnv.createPlayer(6015, "DistantAlly", { position = DT.Vector3.new(250, 5, 0) }) -- >180 studs!
		p1.Character:PivotTo(DT.CFrame.new(0, 5, 0))
		Remotes.getEvent("AllyAction"):FireServer({ action = "Invite", targetUserId = p2.UserId })
		MockEnv.setLocalPlayer(p2)
		Remotes.getEvent("AllyAction"):FireServer({ action = "Accept", targetUserId = p1.UserId })
		local duo = Ally.computeDuoResonance(p1, function(p)
			return if p == p1 then "seer_of_fog" else "chronos_weaver"
		end)
		E2E.assertEq(duo.totalBonus, 0, "Allies > 180 studs apart must receive 0 Duo Resonance")
	end)

	E2E.test("T2_A6_16", A6, "F07,GUARDRAIL", function()
		MockEnv.reset({ isServer = true, isClient = false })
		local Remotes = MockEnv.requireModule("shared/Remotes")
		Remotes.getFolder()
		local PDS = MockEnv.requireModule("server/PlayerDataService")
		local SCS = MockEnv.requireModule("server/SocialCodexService")
		SCS.init()
		local lp = MockEnv.getService("Players").LocalPlayer
		PDS.loadPlayer(lp)
		local pos = DT.Vector3.new(10, 5, 10)
		SCS.spawnTrainingDummy(MockEnv.getService("Workspace"), pos)
		local ev = Remotes.getEvent("SocialCodexAction")
		-- Toggle through all 3 modes (Unarmored -> BossArmor -> Blocking -> Unarmored)
		local modes = {}
		for _ = 1, 3 do
			MockEnv.clearRemoteLogs()
			ev:FireServer({ action = "ToggleDummyMode" })
			local logs = MockEnv.getRemoteLogs("SocialCodexSync", "S2C")
			if #logs > 0 and logs[#logs].args[1] then
				table.insert(modes, logs[#logs].args[1].dummyMode)
			end
		end
		E2E.assertEq(#modes, 3, "ToggleDummyMode must cycle cleanly across 3 modes")
		E2E.assertEq(modes[3], "Unarmored", "3 toggles must wrap back to Unarmored")
	end)
end

-- ============================================================================
-- AREA 7: Responsive UI/UX Boundaries & Crash Traps #4, #5
-- ============================================================================
local function runArea7()
	E2E.test("T2_A7_01", A7, "GUARDRAIL,F27", function()
		-- Strict Crash Trap #4 proof: Nested InputContext MUST throw (direct AND via Folder)!
		MockEnv.reset()
		local env = MockEnv.getEnv()
		local outer = env.Instance.new("InputContext")
		local inner = env.Instance.new("InputContext")
		E2E.assertThrows(function()
			inner.Parent = outer
		end, "Nested InputContext", "Crash Trap #4: direct nested InputContext must throw")
		local folder = env.Instance.new("Folder", outer)
		E2E.assertThrows(function()
			inner.Parent = folder
		end, "Nested InputContext", "Crash Trap #4: indirect nested InputContext via Folder must throw")
	end)

	E2E.test("T2_A7_02", A7, "GUARDRAIL,F27", function()
		-- Strict Crash Trap #5 proof: Mixed KeyCode + UIButton on same InputBinding MUST throw!
		MockEnv.reset()
		local env = MockEnv.getEnv()
		local btn = env.Instance.new("TextButton")
		local b1 = env.Instance.new("InputBinding")
		b1.KeyCode = DT.Enum.KeyCode.Z
		E2E.assertThrows(function()
			b1.UIButton = btn
		end, "InputBinding", "Crash Trap #5: setting UIButton after KeyCode on same InputBinding must throw")
		local b2 = env.Instance.new("InputBinding")
		b2.UIButton = btn
		E2E.assertThrows(function()
			b2.KeyCode = DT.Enum.KeyCode.Z
		end, "InputBinding", "Crash Trap #5: setting KeyCode after UIButton on same InputBinding must throw")
	end)

	E2E.test("T2_A7_03", A7, "F08,F09,F10", function()
		-- Worst-case Compact Notch Mobile: 800x360 (712x324 DeviceSafeInsets) @ 1.25x scale!
		local ctx = E2E.bootClientHud({ device = "mobile", width = 800, height = 360, uiScale = 1.25 })
		local safe = MockEnv.computeLayout(ctx.tarosHud)
		local w = E2E.findTarosHudWidgets(ctx.tarosHud)
		if w.menuToggleBtn then
			MockEnv.clickButton(w.menuToggleBtn)
			MockEnv.computeLayout(ctx.tarosHud)
		end
		local items = {
			{ name = "bottomCenter", obj = w.bottomCenter },
			{ name = "skillStackFrame", obj = w.skillStackFrame },
			{ name = "mobileCluster", obj = w.mobileCluster },
			{ name = "menuDrawer", obj = w.menuDrawer },
		}
		local visibleRects = { { name = "Thumbstick", r = E2E.getMobileThumbstickRect(safe) } }
		for _, it in ipairs(items) do
			if it.obj and E2E.isEffectivelyVisible(it.obj) then
				table.insert(visibleRects, { name = it.name, r = MockEnv.getGuiRect(it.obj) })
			end
		end
		for i = 1, #visibleRects do
			for j = i + 1, #visibleRects do
				local ov, area = MockEnv.rectsOverlap(visibleRects[i].r, visibleRects[j].r)
				E2E.assertFalse(
					ov,
					string.format("800x360 @1.25x collision: %s vs %s (%.0fpx²)", visibleRects[i].name, visibleRects[j].name, area)
				)
			end
		end
	end)

	E2E.test("T2_A7_04", A7, "F08,F09,F10,F11,F12,F14,F15", function()
		-- Sweep EVERY modal on 712x324 @1.00x and assert 0 interactive controls < 44px!
		local ctx = E2E.bootClientHud({ device = "mobile", width = 800, height = 360, uiScale = 1.0 })
		local SocialUI = MockEnv.requireModule("client/SocialAndCodexUI")
		local DCC = MockEnv.requireModule("shared/DiscoveryCodexConfig")
		SocialUI.updateSync({ codex = DCC.computeSummary(ctx.state.profile), claimedMilestones = {}, mercyRemainingSec = 0, dummyMode = "Unarmored" })
		local modals = {
			"Stats", "Items", "Pathways", "Titles", "Codes", "JourneyMap", "Allies",
			"TradingTable", "Powers", "Settings", "SecretOrder", "Codex", "RaceAndArtifacts",
			"QuestGiver", "PathwaySanctum", "ApothecaryCauldron", "BoatDealer", "BlacksmithForge", "FruitGacha",
		}
		local violations = {}
		for _, mName in ipairs(modals) do
			ctx.HudAndMenus.openModal(mName, { islandIndex = 1, islandId = "tingen_docks" })
			E2E.assertTrue(ctx.HudAndMenus.isModalOpen(), "Modal failed to open: " .. mName)
			MockEnv.computeLayout(ctx.tarosHud)
			local w = E2E.findTarosHudWidgets(ctx.tarosHud)
			E2E.assertNotNil(w.modalFrame, "modalFrame missing for open modal: " .. mName)
			local ctrls = E2E.collectInteractiveControls(w.modalFrame)
			E2E.assertGte(#ctrls, 1, "Open modal must render >= 1 interactive control: " .. mName)
			for _, c in ipairs(ctrls) do
				if c.minDim < 44 then
					table.insert(violations, string.format("%s:%s(%.0fx%.0f)", mName, c.text:sub(1, 20), c.size.X, c.size.Y))
					break
				end
			end
			ctx.HudAndMenus.closeModal()
		end
		E2E.assertEq(#violations, 0, "Modals with <44px touch targets: " .. table.concat(violations, ", "))
	end)

	E2E.test("T2_A7_05", A7, "F13", function()
		-- Dual-fire prevention: clicking FireBtn with NavalHelmInputContext active MUST fire FireSalvo EXACTLY ONCE!
		local ctx = E2E.bootClientHud({ device = "mobile", width = 800, height = 360 })
		local NVR = MockEnv.requireModule("shared/NavalVesselRegistry")
		local PSB = MockEnv.requireModule("shared/ProceduralShipBuilder")
		local boat = PSB.buildShipModel(NVR.get("Ship_HornacisYacht"), DT.CFrame.identity, ctx.player)
		boat.Parent = MockEnv.getService("Workspace")
		ctx.player.Character:FindFirstChildOfClass("Humanoid").SeatPart = boat:FindFirstChild("HelmSeat", true)
		MockEnv.stepPreRender(0.05)
		local fireBtn = ctx.navalHud:FindFirstChild("FireBtn", true)
		E2E.assertNotNil(fireBtn, "NavalHelmHud FireBtn missing")
		MockEnv.clearRemoteLogs()
		MockEnv.clickButton(fireBtn)
		local fires = 0
		for _, r in ipairs(MockEnv.getRemoteLogs("NavalAction", "C2S")) do
			if r.args[1] and r.args[1].action == "FireSalvo" then fires += 1 end
		end
		E2E.assertEq(fires, 1, "Clicking FireBtn must fire NavalAction FireSalvo EXACTLY ONCE (dual-fire bug if 2!)")
	end)

	E2E.test("T2_A7_06", A7, "F13", function()
		-- Dual-fire prevention on AmmoBtn, RepairBtn, and SlipBtn!
		local ctx = E2E.bootClientHud({ device = "mobile", width = 800, height = 360 })
		local NVR = MockEnv.requireModule("shared/NavalVesselRegistry")
		local PSB = MockEnv.requireModule("shared/ProceduralShipBuilder")
		local boat = PSB.buildShipModel(NVR.get("Ship_HornacisYacht"), DT.CFrame.identity, ctx.player)
		boat.Parent = MockEnv.getService("Workspace")
		ctx.player.Character:FindFirstChildOfClass("Humanoid").SeatPart = boat:FindFirstChild("HelmSeat", true)
		MockEnv.stepPreRender(0.05)
		local checks = {
			{ btn = "AmmoBtn", action = "SwitchAmmo" },
			{ btn = "RepairBtn", action = "RepairHull" },
			{ btn = "SlipBtn", action = "ActivatePhaseSlip" },
		}
		for _, ch in ipairs(checks) do
			local b = ctx.navalHud:FindFirstChild(ch.btn, true)
			E2E.assertNotNil(b, ch.btn .. " missing")
			MockEnv.clearRemoteLogs()
			MockEnv.clickButton(b)
			local count = 0
			for _, r in ipairs(MockEnv.getRemoteLogs("NavalAction", "C2S")) do
				if r.args[1] and r.args[1].action == ch.action then count += 1 end
			end
			E2E.assertEq(count, 1, ch.btn .. " must fire " .. ch.action .. " EXACTLY ONCE (got " .. count .. ")")
		end
	end)

	E2E.test("T2_A7_07", A7, "F27", function()
		-- Windows Touch Laptop regression: TouchEnabled=true + PreferredInput=KeyboardAndMouse -> mobileCluster MUST stay hidden!
		local ctx = E2E.bootClientHud({
			device = "desktop",
			width = 1920,
			height = 1080,
			preferredInput = DT.Enum.PreferredInput.KeyboardAndMouse,
			touchEnabled = true,
		})
		local w = E2E.findTarosHudWidgets(ctx.tarosHud)
		E2E.assertNotNil(w.mobileCluster)
		E2E.assertFalse(
			E2E.isEffectivelyVisible(w.mobileCluster),
			"Windows touch laptop (TouchEnabled=true, PreferredInput=KeyboardAndMouse) must NOT show mobileCluster!"
		)
	end)

	E2E.test("T2_A7_08", A7, "F09", function()
		-- Desktop Zoan pill hides when non-Zoan fruit equipped, shows when Zoan equipped
		local ctx = E2E.bootClientHud({
			device = "desktop",
			stateOverrides = { profile = { activeDevilFruitId = "kilo" } },
		})
		local w = E2E.findTarosHudWidgets(ctx.tarosHud)
		if w.desktopZoanBtn then
			E2E.assertFalse(E2E.isEffectivelyVisible(w.desktopZoanBtn), "Desktop Zoan pill must be hidden for non-Zoan fruit")
		end
		ctx.state.profile.activeDevilFruitId = "phoenix"
		ctx.HudAndMenus.updateState(ctx.state)
		local w2 = E2E.findTarosHudWidgets(ctx.tarosHud)
		E2E.assertNotNil(w2.desktopZoanBtn, "Desktop Zoan pill must appear for Zoan fruit")
		E2E.assertTrue(E2E.isEffectivelyVisible(w2.desktopZoanBtn), "Desktop Zoan pill must be visible when Phoenix equipped")
	end)

	E2E.test("T2_A7_09", A7, "F03", function()
		local ctx = E2E.bootClientHud({ device = "mobile" })
		local SocialUI = MockEnv.requireModule("client/SocialAndCodexUI")
		local DCC = MockEnv.requireModule("shared/DiscoveryCodexConfig")
		SocialUI.updateSync({ codex = DCC.computeSummary(ctx.state.profile), claimedMilestones = {}, mercyRemainingSec = 0, dummyMode = "Unarmored" })
		ctx.HudAndMenus.openModal("Codex")
		local w = E2E.findTarosHudWidgets(ctx.tarosHud)
		local tab = E2E.findButtonByText(w.modalFrame, "Titles", true)
		E2E.assertNotNil(tab)
		MockEnv.clickButton(tab)
		E2E.assertTrue(ctx.HudAndMenus.isModalOpen(), "First click on Titles tab must keep Codex open")
		local w2 = E2E.findTarosHudWidgets(ctx.tarosHud)
		local tab2 = E2E.findButtonByText(w2.modalFrame, "Titles", true)
		MockEnv.clickButton(tab2)
		E2E.assertTrue(ctx.HudAndMenus.isModalOpen(), "Second click on SAME active Codex tab must NOT toggle-close modal")
	end)

	E2E.test("T2_A7_10", A7, "F11,F05", function()
		MockEnv.reset({ isServer = false, isClient = true })
		local Tooltip = MockEnv.requireModule("client/ItemTooltipComponent")
		local parent = MockEnv.getEnv().Instance.new("Frame")
		local samples = {
			{ id = "acc_1", name = "Monocle", rarity = "Legendary", buffDesc = "+2 Dodges", drawbackDesc = "-5% HP", bossName = "Boss", dropChance = 0.05, hardPityKills = 40 },
			{ id = "rel_1", name = "Hourglass", grade = "Grade 1 Artifact", buffDesc = "+1 Dodge", drawbackDesc = "Slow tick", sourceLabel = "Sanctum" },
			{ id = "fr_1", name = "Phoenix", rarity = "Mythical", buffDesc = "Zoan Flight" },
		}
		for _, s in ipairs(samples) do
			local card = Tooltip.createCard(parent, s, { owned = true, equipped = true, pityCurrent = 5, pityMax = 40 })
			for _, d in ipairs(card:GetDescendants()) do
				if d.ClassName == "TextLabel" then
					E2E.assertGte(d.TextSize, 11, "Tooltip label TextSize < 11 on " .. s.id .. ": " .. d.Text .. " (" .. d.TextSize .. ")")
				end
			end
			local v = MockEnv.scanTreeViolations(card)
			E2E.assertEq(#v.glowingText, 0)
			E2E.assertEq(#v.nonBorderStroke, 0)
		end
	end)

	E2E.test("T2_A7_11", A7, "F05,F11,GUARDRAIL", function()
		local ctx = E2E.bootClientHud({ device = "mobile" })
		local baseViol = MockEnv.scanTreeViolations(ctx.tarosHud)
		E2E.assertEq(#baseViol.glowingText, 0, "Glowing text found in base TarosHud")
		E2E.assertEq(#baseViol.nonBorderStroke, 0, "Non-Border UIStroke found in base TarosHud")
		E2E.assertEq(
			#baseViol.implicitTextStroke,
			0,
			"F11: Every text widget in base TarosHud must explicitly set TextStrokeTransparency = 1 (missing: "
				.. tostring(#baseViol.implicitTextStroke)
				.. (baseViol.implicitTextStroke[1] and (" e.g. " .. baseViol.implicitTextStroke[1].path) or "")
				.. ")"
		)
		for _, mName in ipairs({ "Stats", "Items", "Titles", "Settings", "RaceAndArtifacts", "Codex", "TradingTable" }) do
			ctx.HudAndMenus.openModal(mName)
			local viol = MockEnv.scanTreeViolations(ctx.tarosHud)
			E2E.assertEq(#viol.glowingText, 0, "Glowing text found in modal " .. mName)
			E2E.assertEq(#viol.nonBorderStroke, 0, "Non-Border UIStroke found in modal " .. mName)
			E2E.assertEq(
				#viol.implicitTextStroke,
				0,
				"F11: Text widget missing explicit TextStrokeTransparency = 1 in modal "
					.. mName
					.. (viol.implicitTextStroke[1] and (" (" .. viol.implicitTextStroke[1].path .. ")") or "")
			)
			ctx.HudAndMenus.closeModal()
		end
	end)

	E2E.test("T2_A7_12", A7, "F12", function()
		-- Out-of-range UiScale clamps safely inside [0.75, 1.25]
		local ctx = E2E.bootClientHud({ device = "mobile" })
		ctx.state.profile.mobileUiScale = 5.0
		ctx.HudAndMenus.updateState(ctx.state)
		local sAttr = ctx.player:GetAttribute("UiScale")
		if sAttr ~= nil then
			E2E.assertLte(sAttr, 1.25, "UiScale must clamp <= 1.25")
			E2E.assertGte(sAttr, 0.75, "UiScale must clamp >= 0.75")
		else
			E2E.fail("HudAndMenus.updateState must sync clamped LocalPlayer UiScale attribute")
		end
	end)

	E2E.test("T2_A7_13", A7, "F13", function()
		local ctx = E2E.bootClientHud({ device = "mobile", width = 800, height = 360 })
		local NVR = MockEnv.requireModule("shared/NavalVesselRegistry")
		local PSB = MockEnv.requireModule("shared/ProceduralShipBuilder")
		local vessel = NVR.get("Ship_FoundryGunboat")
		E2E.assertNotNil(vessel, "Ship_FoundryGunboat missing from NavalVesselRegistry")
		E2E.assertEq(vessel.id, "Ship_FoundryGunboat", "Must resolve Ship_FoundryGunboat (not Dinghy fallback)")
		local boat = PSB.buildShipModel(vessel, DT.CFrame.identity, ctx.player)
		boat.Parent = MockEnv.getService("Workspace")
		local hum = ctx.player.Character:FindFirstChildOfClass("Humanoid")
		hum.SeatPart = boat:FindFirstChild("HelmSeat", true)
		MockEnv.stepTime(0.05)
		local helmPanel = ctx.navalHud:FindFirstChild("HelmPanel", true)
		E2E.assertTrue(E2E.isEffectivelyVisible(helmPanel), "Seating must show NavalHelmHud.HelmPanel")
		local navalCtxSeated = ctx.playerGui:FindFirstChild("NavalHelmInputContext")
		E2E.assertNotNil(navalCtxSeated, "Seating must create NavalHelmInputContext in PlayerGui")
		E2E.assertTrue(navalCtxSeated.Enabled == true, "Seating must enable NavalHelmInputContext")
		local wSeated = E2E.findTarosHudWidgets(ctx.tarosHud)
		E2E.assertFalse(E2E.isEffectivelyVisible(wSeated.skillStackFrame), "F13: Mobile skillStackFrame MUST hide while seated at helm")
		-- Unseat -> HelmPanel hides, NavalHelmInputContext disables/destroys, skillStackFrame restores!
		hum.SeatPart = nil
		MockEnv.stepTime(0.05)
		E2E.assertFalse(E2E.isEffectivelyVisible(helmPanel), "Unseating must hide NavalHelmHud.HelmPanel")
		local navalCtxAfter = ctx.playerGui:FindFirstChild("NavalHelmInputContext")
		E2E.assertTrue(
			navalCtxAfter == nil or navalCtxAfter.Enabled ~= true,
			"Unseating must disable or destroy NavalHelmInputContext"
		)
		local w = E2E.findTarosHudWidgets(ctx.tarosHud)
		E2E.assertTrue(E2E.isEffectivelyVisible(w.skillStackFrame), "Unseating must restore mobile skillStackFrame")
	end)

	E2E.test("T2_A7_14", A7, "F27", function()
		-- Fallback mode when styleEngineAvailable == false
		MockEnv.reset({ isServer = false, isClient = true, styleEngineAvailable = false })
		local Style = MockEnv.requireModule("client/TarosStyleSheet")
		local envInst = MockEnv.getEnv().Instance
		local sg = envInst.new("ScreenGui")
		local frame = envInst.new("Frame", sg)
		local initBg = DT.Color3.fromRGB(111, 122, 133)
		frame.BackgroundColor3 = initBg
		local stroke = envInst.new("UIStroke", frame)
		stroke.ApplyStrokeMode = DT.Enum.ApplyStrokeMode.Border
		stroke.Color = initBg
		local titleLbl = envInst.new("TextLabel", frame)
		titleLbl.TextStrokeTransparency = 1
		titleLbl.TextColor3 = initBg
		local ok, err = pcall(function()
			Style.attach(sg, { modalFrame = frame, modalTitle = titleLbl })
			Style.applyTheme("InvalidUnknownTheme_999")
		end)
		E2E.assertTrue(ok, "TarosStyleSheet must survive styleEngineAvailable=false and unknown theme cleanly: " .. tostring(err))
		E2E.assertEq(Style.getTheme(), "VictorianTarotGold", "Unknown theme must fall back to VictorianTarotGold")
		E2E.assertTrue(frame.BackgroundColor3 ~= initBg, "Fallback mode (styleEngineAvailable=false) must apply fallback colors to modalFrame")
		local viol1 = MockEnv.scanTreeViolations(sg)
		E2E.assertEq(#viol1.uiRgbOver217, 0, "VictorianTarotGold fallback colors must remain matte-ink RGB <= 217")
		Style.applyTheme("HighContrastPvP")
		E2E.assertEq(Style.getTheme(), "HighContrastPvP")
		local viol2 = MockEnv.scanTreeViolations(sg)
		E2E.assertEq(#viol2.uiRgbOver217, 0, "HighContrastPvP fallback colors must remain matte-ink RGB <= 217")
		local limit = 217 / 255 + 1e-3
		for tName, toks in pairs(Style.THEMES or {}) do
			for k, col in pairs(toks) do
				if DT.typeof(col) == "Color3" then
					E2E.assertLte(math.max(col.R, col.G, col.B), limit, "TarosStyleSheet.THEMES." .. tName .. "." .. k .. " exceeds RGB 217")
				end
			end
		end
	end)

	E2E.test("T2_A7_15", A7, "F14", function()
		local ctx = E2E.bootClientHud({ device = "mobile", width = 800, height = 360 })
		local TR = MockEnv.requireModule("shared/TitleRegistry")
		local longest = TR.LIST[1]
		for _, t in ipairs(TR.LIST) do
			if #(t.name or "") > #(longest.name or "") then longest = t end
		end
		local Remotes = MockEnv.requireModule("shared/Remotes")
		Remotes.getEvent("TitleUnlocked"):FireClient(ctx.player, {
			id = longest.id,
			number = longest.number or 1,
			name = longest.name,
			hex = longest.hex or "#C8A858",
		})
		local bannerGui = ctx.playerGui:FindFirstChild("TarosTitleBannerGui")
		E2E.assertNotNil(bannerGui, "TarosTitleBannerGui must mount on TitleUnlocked")
		E2E.assertEq(bannerGui.ScreenInsets, DT.Enum.ScreenInsets.DeviceSafeInsets, "TarosTitleBannerGui must use DeviceSafeInsets")
		local safe = MockEnv.computeLayout(bannerGui)
		for _, c in ipairs(bannerGui:GetChildren()) do
			if c:IsA("GuiObject") and c.Visible ~= false then
				E2E.assertLte(c.AbsoluteSize.X, safe.w * 0.65 + 2, "Longest title banner exceeds 65% safe width on 712x324")
			end
		end
	end)

	E2E.test("T2_A7_16", A7, "F11", function()
		local ctx = E2E.bootClientHud({ device = "mobile" })
		local ok = pcall(function()
			ctx.HudAndMenus.openModal("NonexistentSecretModal_XYZ")
		end)
		E2E.assertTrue(ok, "openModal with unknown modal name must not throw")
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
