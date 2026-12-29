--!nonstrict
-- Tier 1: Requirement-Driven Opaque-Box Happy-Path Feature Tests
-- 112 distinct tests (16 per area across all 7 areas) covering F01–F34 + all Hard Guardrails.

local rootEnv = getfenv(0)
local MockEnv = rootEnv.MockEnv
local E2E = rootEnv.E2E
local DT = MockEnv.getDatatypes()
local PROJ = rootEnv.__E2E_PROJECT_JSON or {}
local MANIFEST = rootEnv.__E2E_FILE_MANIFEST or {}
local COMPILE = rootEnv.__E2E_COMPILE_CHECK or {}
local SCAN = rootEnv.__E2E_STATIC_SCAN or {}

E2E.resetSuite(1, "Tier 1 — Happy-Path Features")

local A1 = "Area 1: World, All-21-Islands & Horizon"
local A2 = "Area 2: Victorian Tarot Boot-Up & Routing"
local A3 = "Area 3: Combat, LagComp, Parry & Instinct"
local A4 = "Area 4: Movement, Grapple & #3 Blacksmith"
local A5 = "Area 5: Progression, Alchemy, Pity & Powers"
local A6 = "Area 6: Social, Codex, Titles, Naval & VFX"
local A7 = "Area 7: Responsive UI/UX & 2026 Modernization"

-- ============================================================================
-- AREA 1: World, All-21-Islands Display (#0-#20 + #21-#26) & Horizon Visibility
-- ============================================================================
local function runArea1()
	E2E.test("T1_A1_01", A1, "F32,GUARDRAIL", function()
		E2E.assertEq(PROJ.streamingEnabled, true, "default.project.json Workspace.StreamingEnabled must be true")
		E2E.assertEq(PROJ.technology, "Future", "default.project.json Lighting.Technology must be Future")
	end)

	E2E.test("T1_A1_02", A1, "F33", function()
		E2E.assertEq(PROJ.fogEnd, 18000, "default.project.json Lighting.FogEnd must be 18000")
	end)

	E2E.test("T1_A1_03", A1, "F32", function()
		MockEnv.reset({ isServer = true, isClient = false })
		local Islands = MockEnv.requireModule("shared/Islands")
		E2E.assertEq(Islands.TOTAL_PERMANENT, 21, "TOTAL_PERMANENT must equal 21")
		E2E.assertEq(#Islands.LIST, 21, "Islands.LIST must contain 21 permanent islands (#0..#20)")
		local seen = {}
		for idx = 0, 20 do
			local isl = Islands.getByIndex(idx)
			E2E.assertNotNil(isl, "Missing island index #" .. tostring(idx))
			E2E.assertFalse(seen[isl.id], "Duplicate island id " .. tostring(isl.id))
			seen[isl.id] = true
		end
		E2E.assertEq(Islands.getByIndex(0).id, "tarot_sanctuary")
		E2E.assertEq(Islands.getByIndex(1).id, "north_docks")
		E2E.assertEq(Islands.getByIndex(20).id, "starlight_throne")
	end)

	E2E.test("T1_A1_04", A1, "F32,GUARDRAIL", function()
		MockEnv.reset({ isServer = true, isClient = false })
		local Islands = MockEnv.requireModule("shared/Islands")
		E2E.assertEq(#Islands.PHENOMENA, 6, "Islands.PHENOMENA must define 6 Vaulted Phenomena (#21..#26)")
		local byId = {}
		for _, ph in ipairs(Islands.PHENOMENA) do
			byId[ph.id] = ph
		end
		E2E.assertNotNil(byId["sunken_graveyard"], "Missing Day-2 #22 Sunken Graveyard (Pathway Eraser)")
		E2E.assertNotNil(byId["sunken_sea_ribs"], "Missing Day-12 #24 Leviathan Carcass (Fruit Eraser)")
		E2E.assertNotNil(byId["floating_market"], "Missing #21 Floating Bazaar")
	end)

	-- Shared real WorldBuilder.build() execution for read-only structural inspection in Area 1
	MockEnv.reset({ isServer = true, isClient = false })
	local Remotes = MockEnv.requireModule("shared/Remotes")
	Remotes.getFolder()
	local ws = MockEnv.getService("Workspace")
	local builtProgressTrace = {}
	ws:GetAttributeChangedSignal("WorldIslandsBuilt"):Connect(function()
		table.insert(builtProgressTrace, ws:GetAttribute("WorldIslandsBuilt"))
	end)
	local WorldBuilder = MockEnv.requireModule("server/WorldBuilder")
	local wbOk, wbErr = pcall(function()
		WorldBuilder.build()
	end)

	E2E.test("T1_A1_05", A1, "F32,F01", function()
		E2E.assertTrue(wbOk, "WorldBuilder.build() crashed: " .. tostring(wbErr))
	end)

	E2E.test("T1_A1_06", A1, "F32", function()
		E2E.assertTrue(wbOk, "WorldBuilder.build() failed: " .. tostring(wbErr))
		local Islands = MockEnv.requireModule("shared/Islands")
		local tarosWorld = ws:FindFirstChild("TarosWorld")
		E2E.assertNotNil(tarosWorld, "Workspace.TarosWorld must exist after WorldBuilder.build()")
		for _, isl in ipairs(Islands.LIST) do
			local expectedName = string.format("Island_%02d_%s", isl.index, isl.id)
			local model = tarosWorld:FindFirstChild(expectedName)
			E2E.assertNotNil(model, "Missing built permanent island model: " .. expectedName)
		end
	end)

	E2E.test("T1_A1_07", A1, "F32", function()
		E2E.assertTrue(wbOk, "WorldBuilder.build() failed: " .. tostring(wbErr))
		local Islands = MockEnv.requireModule("shared/Islands")
		local tarosWorld = ws:FindFirstChild("TarosWorld")
		E2E.assertNotNil(tarosWorld, "Workspace.TarosWorld missing")
		for _, isl in ipairs(Islands.LIST) do
			local m = tarosWorld:FindFirstChild(string.format("Island_%02d_%s", isl.index, isl.id))
			E2E.assertNotNil(m, "Island model missing #" .. tostring(isl.index))
			local hasLand = m:FindFirstChild("CorePlateau", true) ~= nil or m:FindFirstChildWhichIsA("BasePart", true) ~= nil
			local hasDock = m:FindFirstChild("WoodenPier", true) ~= nil or m:FindFirstChild("HomePointAnchor", true) ~= nil
			local hasBeacon = E2E.findSkyBeaconGui(m) ~= nil
			E2E.assertTrue(hasLand, "Island #" .. isl.index .. " missing land/terrain parts")
			E2E.assertTrue(hasDock, "Island #" .. isl.index .. " missing dock/pier anchor")
			E2E.assertTrue(hasBeacon, "Island #" .. isl.index .. " missing SkyBeacon")
		end
	end)

	E2E.test("T1_A1_08", A1, "F32", function()
		E2E.assertTrue(wbOk, "WorldBuilder.build() failed: " .. tostring(wbErr))
		local totalMobs, totalBosses = 0, 0
		for i = 1, 20 do
			local mobs = WorldBuilder.ISLAND_MOB_SPAWNS[i]
			E2E.assertNotNil(mobs, "Missing mob spawns for island #" .. tostring(i))
			E2E.assertGte(#mobs, 6, "Island #" .. i .. " needs >= 6 mob spawns")
			totalMobs += #mobs
			E2E.assertNotNil(WorldBuilder.ISLAND_BOSS_SPAWNS[i], "Missing boss spawn for island #" .. tostring(i))
			totalBosses += 1
		end
		E2E.assertGte(totalMobs, 120, "Total mob spawns across #1..#20 must be >= 120")
		E2E.assertEq(totalBosses, 20, "Total boss spawns across #1..#20 must be 20")
		E2E.assertGte(#(WorldBuilder.FRUIT_SPAWN_TREES or {}), 40, "Must have >= 40 fruit spawn trees across #1..#20")
	end)

	E2E.test("T1_A1_09", A1, "F32", function()
		E2E.assertTrue(wbOk, "WorldBuilder.build() failed: " .. tostring(wbErr))
		local Islands = MockEnv.requireModule("shared/Islands")
		local tarosWorld = ws:FindFirstChild("TarosWorld")
		local caveSet = { [5] = true, [7] = true, [11] = true, [13] = true, [14] = true, [15] = true, [19] = true }
		for _, isl in ipairs(Islands.LIST) do
			local m = tarosWorld:FindFirstChild(string.format("Island_%02d_%s", isl.index, isl.id))
			E2E.assertNotNil(m, "Missing island #" .. isl.index)
			local foundCave = false
			for _, d in ipairs(m:GetDescendants()) do
				if string.find(string.lower(d.Name), "cave", 1, true) then
					foundCave = true
					break
				end
			end
			if caveSet[isl.index] then
				E2E.assertTrue(isl.hasCaves == true, "Island #" .. isl.index .. " must have hasCaves == true")
				E2E.assertTrue(foundCave, "Island #" .. isl.index .. " must build cave geometry")
			else
				E2E.assertFalse(isl.hasCaves == true, "Island #" .. isl.index .. " must NOT have hasCaves == true")
			end
		end
	end)

	E2E.test("T1_A1_10", A1, "F32", function()
		E2E.assertTrue(wbOk, "WorldBuilder.build() failed: " .. tostring(wbErr))
		local Islands = MockEnv.requireModule("shared/Islands")
		local ss = MockEnv.getService("ServerStorage")
		local vp = ss:FindFirstChild("VaultedPhenomena")
		E2E.assertNotNil(vp, "ServerStorage.VaultedPhenomena folder missing")
		for _, ph in ipairs(Islands.PHENOMENA) do
			local m = vp:FindFirstChild("Phenomenon_" .. ph.id)
			E2E.assertNotNil(m, "Missing Vaulted Phenomenon model: Phenomenon_" .. ph.id)
		end
	end)

	E2E.test("T1_A1_11", A1, "F32,F34", function()
		E2E.assertTrue(wbOk, "WorldBuilder.build() failed: " .. tostring(wbErr))
		E2E.assertEq(ws:GetAttribute("WorldIslandsBuilt"), 21, "Workspace.WorldIslandsBuilt must reach 21")
		E2E.assertEq(ws:GetAttribute("WorldReady"), true, "Workspace.WorldReady must be true after build")
		E2E.assertGte(#builtProgressTrace, 21, "WorldIslandsBuilt should increment progressively during build")
		E2E.assertTrue(
			MANIFEST["tests/test_boot_and_all_islands.py"] == true,
			"F34: Dedicated All-21-Islands & Boot-Up suite roblox/tests/test_boot_and_all_islands.py must exist"
		)
	end)

	E2E.test("T1_A1_12", A1, "F33", function()
		E2E.assertTrue(wbOk, "WorldBuilder.build() failed: " .. tostring(wbErr))
		local lighting = MockEnv.getService("Lighting")
		E2E.assertEq(lighting.FogEnd, 18000, "Lighting.FogEnd must be 18000 after WorldBuilder.build()")
		local atmo = lighting:FindFirstChildOfClass("Atmosphere")
		E2E.assertNotNil(atmo, "Lighting Atmosphere must exist")
		E2E.assertNear(atmo.Density, 0.14, 0.01, "Base Atmosphere.Density must be 0.14")
	end)

	E2E.test("T1_A1_13", A1, "F33,F05", function()
		E2E.assertTrue(wbOk, "WorldBuilder.build() failed: " .. tostring(wbErr))
		local Islands = MockEnv.requireModule("shared/Islands")
		local Pbr = MockEnv.requireModule("shared/PbrPalette")
		local tarosWorld = ws:FindFirstChild("TarosWorld")
		local limit = 217 / 255 + 1e-3
		local function findTallLandmarkColumn(model)
			for _, d in ipairs(model:GetDescendants()) do
				if d:IsA("BasePart") and (d.Transparency or 0) < 0.95 then
					local sz = d.Size or DT.Vector3.zero
					local h, w
					if d.Shape == DT.Enum.PartType.Cylinder then
						h = sz.X
						w = math.max(sz.Y, sz.Z)
					else
						h = sz.Y
						w = math.max(sz.X, sz.Z)
					end
					if h >= 45 and h > w * 1.5 then
						return d
					end
				end
			end
			return nil
		end
		for _, isl in ipairs(Islands.LIST) do
			local m = tarosWorld:FindFirstChild(string.format("Island_%02d_%s", isl.index, isl.id))
			E2E.assertNotNil(m, "Missing island #" .. isl.index)
			local spire = findTallLandmarkColumn(m)
			E2E.assertNotNil(spire, "Island #" .. isl.index .. " missing structural tall horizon landmark column (height >= 45, aspect > 1.5)")
			E2E.assertTrue(Pbr.isSafeBasePartMaterial(spire.Material), "Island #" .. isl.index .. " landmark column has unsafe BasePart material")
			E2E.assertNeq(spire.Material, DT.Enum.Material.Neon, "Island #" .. isl.index .. " landmark column must not use Neon material")
			local col = spire.Color or DT.Color3.fromRGB(0, 0, 0)
			E2E.assertLte(math.max(col.R, col.G, col.B), limit, "Island #" .. isl.index .. " landmark column exceeds RGB <= 217")
			local bbg = E2E.findSkyBeaconGui(m)
			E2E.assertNotNil(bbg, "Island #" .. isl.index .. " SkyBeacon missing BillboardGui")
			E2E.assertGte(bbg.MaxDistance, 4500, "Island #" .. isl.index .. " SkyBeacon MaxDistance must be >= 4500")
			local viol = MockEnv.scanTreeViolations(bbg)
			E2E.assertEq(#viol.glowingText, 0, "Island #" .. isl.index .. " SkyBeacon has glowing TextStrokeTransparency < 1")
			E2E.assertEq(#viol.uiRgbOver217, 0, "Island #" .. isl.index .. " SkyBeacon exceeds RGB <= 217")
		end
	end)

	E2E.test("T1_A1_14", A1, "F01,F32", function()
		E2E.assertTrue(wbOk, "WorldBuilder.build() failed: " .. tostring(wbErr))
		local PhenomenaClockService = MockEnv.requireModule("server/PhenomenaClockService")
		local snap = PhenomenaClockService.getSnapshot()
		E2E.assertNotNil(snap, "PhenomenaClockService.getSnapshot() must return snapshot")
		E2E.assertNotNil(snap.daySlot, "Snapshot missing daySlot")
		PhenomenaClockService.start()
		MockEnv.stepTime(2.5)
		local errs = MockEnv.get().spawnErrors
		E2E.assertEq(#errs, 0, "PhenomenaClockService loop threw error: " .. (errs[1] and errs[1].err or ""))
	end)

	E2E.test("T1_A1_15", A1, "F01,F32", function()
		E2E.assertTrue(wbOk, "WorldBuilder.build() failed: " .. tostring(wbErr))
		local WildHerbTreeService = MockEnv.requireModule("server/WildHerbTreeService")
		WildHerbTreeService.start(function() return 0 end, function() end)
		local ok = WildHerbTreeService.spawnOne(function() end)
		E2E.assertTrue(ok, "WildHerbTreeService.spawnOne() must succeed with valid KeyboardKeyCode prompt")
		local wildFolder = ws:FindFirstChild("WildSpiritHerbs")
		E2E.assertNotNil(wildFolder, "Workspace.WildSpiritHerbs folder must exist")
		E2E.assertGte(#wildFolder:GetChildren(), 1, "At least 1 wild devil fruit pickup should spawn")
	end)

	E2E.test("T1_A1_16", A1, "GUARDRAIL", function()
		MockEnv.reset({ isServer = true, isClient = false })
		local MaterialRegistryService = MockEnv.requireModule("server/MaterialRegistryService")
		local PbrPalette = MockEnv.requireModule("shared/PbrPalette")
		MaterialRegistryService.init()
		E2E.assertTrue(MaterialRegistryService.isReady(), "MaterialRegistryService.isReady() must be true")
		local ms = MockEnv.getService("MaterialService")
		E2E.assertEq(ms:GetAttribute("MaterialVariantsReady"), true, "MaterialVariantsReady attribute must be true")
		E2E.assertEq(#(PbrPalette.PRESET_NAMES or {}), 15, "PbrPalette must expose 15 presets")
		for _, preset in ipairs(PbrPalette.PRESET_NAMES) do
			local p = MockEnv.getEnv().Instance.new("Part")
			PbrPalette.applySurface(p, preset)
			E2E.assertTrue(PbrPalette.isSafeBasePartMaterial(p.Material), "Unsafe BasePart material on preset " .. preset)
		end
	end)
end

-- ============================================================================
-- AREA 2: Victorian Tarot Boot-Up Screen & Last-Sea / Last-Island Routing
-- ============================================================================
local function runArea2()
	E2E.test("T1_A2_01", A2, "F29", function()
		E2E.assertTrue(PROJ.hasReplicatedFirst == true, "default.project.json must wire ReplicatedFirst")
		E2E.assertEq(PROJ.replicatedFirstPath, "src/replicatedFirst", "ReplicatedFirst.$path must be 'src/replicatedFirst'")
	end)

	E2E.test("T1_A2_02", A2, "F29", function()
		E2E.assertTrue(
			MANIFEST["src/replicatedFirst/BootScreen.client.luau"] == true,
			"Missing roblox/src/replicatedFirst/BootScreen.client.luau"
		)
	end)

	E2E.test("T1_A2_03", A2, "F31", function()
		MockEnv.reset({ isServer = true, isClient = false })
		local Remotes = MockEnv.requireModule("shared/Remotes")
		local folder = Remotes.getFolder()
		E2E.assertNotNil(folder:FindFirstChild("BootAction"), "Remotes.TarosRemotes must include BootAction RemoteEvent")
	end)

	local function bootBootScreen(device, extraAttrs)
		E2E.assertTrue(
			MANIFEST["src/replicatedFirst/BootScreen.client.luau"] == true,
			"BootScreen.client.luau not yet implemented under src/replicatedFirst/"
		)
		MockEnv.reset({ isServer = true, isClient = true })
		local Remotes = MockEnv.requireModule("shared/Remotes")
		Remotes.getFolder()
		if device == "mobile" then
			MockEnv.setViewport(800, 360, { left = 44, top = 36, right = 44, bottom = 0 }, DT.Enum.PreferredInput.Touch, true)
		else
			MockEnv.setViewport(1920, 1080, { left = 0, top = 0, right = 0, bottom = 0 }, DT.Enum.PreferredInput.KeyboardAndMouse, false)
		end
		local ws = MockEnv.getService("Workspace")
		ws:SetAttribute("WorldIslandsBuilt", (extraAttrs and extraAttrs.built) or 0)
		ws:SetAttribute("WorldReady", (extraAttrs and extraAttrs.ready) == true)
		local lp = MockEnv.getService("Players").LocalPlayer
		lp:SetAttribute("LastIslandId", (extraAttrs and extraAttrs.lastIslandId) or "north_docks")
		lp:SetAttribute("HomeIslandId", (extraAttrs and extraAttrs.homeIslandId) or "north_docks")
		lp:SetAttribute("CurrentSeaId", (extraAttrs and extraAttrs.currentSeaId) or 1)
		MockEnv.setRunContext(false, true, true)
		MockEnv.runScript("replicatedFirst/BootScreen")
		for _ = 1, 10 do
			MockEnv.stepTime(0.1)
		end
		local pGui = lp:FindFirstChild("PlayerGui")
		local bootGui = nil
		for _, c in ipairs(pGui:GetChildren()) do
			if c.ClassName == "ScreenGui" then
				bootGui = c
				break
			end
		end
		return bootGui, lp, ws
	end

	E2E.test("T1_A2_04", A2, "F29", function()
		local bootGui = bootBootScreen("desktop", { built = 5, ready = false })
		E2E.assertTrue(MockEnv.get().defaultLoadingScreenRemoved, "BootScreen must call ReplicatedFirst:RemoveDefaultLoadingScreen()")
		E2E.assertNotNil(bootGui, "BootScreen must mount a ScreenGui in PlayerGui")
		E2E.assertEq(bootGui.ScreenInsets, DT.Enum.ScreenInsets.DeviceSafeInsets, "BootScreen must use DeviceSafeInsets")
	end)

	E2E.test("T1_A2_05", A2, "F29,F05", function()
		local bootGui = bootBootScreen("desktop", { built = 21, ready = true })
		E2E.assertNotNil(bootGui, "BootScreen ScreenGui missing")
		local viol = MockEnv.scanTreeViolations(bootGui)
		E2E.assertEq(#viol.glowingText, 0, "BootScreen must have 0 glowing text widgets (TextStrokeTransparency < 1)")
		E2E.assertEq(#viol.nonBorderStroke, 0, "BootScreen must use ApplyStrokeMode.Border on all UIStrokes")
		E2E.assertEq(#viol.uiRgbOver217, 0, "BootScreen must obey matte-ink RGB <= 217")
	end)

	E2E.test("T1_A2_06", A2, "F29", function()
		local bootGui, _, ws = bootBootScreen("desktop", { built = 0, ready = false })
		E2E.assertNotNil(bootGui, "BootScreen ScreenGui missing")
		local function readPercentText()
			for _, d in ipairs(bootGui:GetDescendants()) do
				if d.ClassName == "TextLabel" then
					local pct = tostring(d.Text or ""):match("(%d+)%%")
					if pct then return tonumber(pct) end
				end
			end
			return nil
		end
		local p0 = readPercentText()
		E2E.assertNotNil(p0, "BootScreen must display a live 0–100% progress readout")
		ws:SetAttribute("WorldIslandsBuilt", 10)
		for _ = 1, 5 do
			MockEnv.stepTime(0.1)
		end
		local pMid = readPercentText() or 0
		ws:SetAttribute("WorldIslandsBuilt", 21)
		ws:SetAttribute("WorldReady", true)
		for _ = 1, 5 do
			MockEnv.stepTime(0.1)
		end
		local pEnd = readPercentText() or 0
		E2E.assertTrue(pMid > p0, "Progress must increase as WorldIslandsBuilt climbs from 0 -> 10")
		E2E.assertGte(pEnd, pMid, "Progress must continue climbing to WorldReady=true")
	end)

	E2E.test("T1_A2_07", A2, "F30", function()
		local bootGui, lp, ws = bootBootScreen("desktop", { built = 21, ready = true })
		E2E.assertNotNil(bootGui, "BootScreen missing")
		E2E.assertEq(lp:GetAttribute("BootScreenActive"), true, "BootScreenActive attribute must be true while on boot screen")
		local cam = ws.CurrentCamera
		E2E.assertEq(cam.CameraType, DT.Enum.CameraType.Scriptable, "BootScreen must hold Scriptable orbiting camera")
		local cf1 = cam.CFrame
		MockEnv.stepPreRender(0.5)
		local cf2 = cam.CFrame
		E2E.assertTrue((cf2.Position - cf1.Position).Magnitude > 0.01, "BootScreen orbiting camera should move smoothly over time")
	end)

	E2E.test("T1_A2_08", A2, "F30", function()
		local bootGui = bootBootScreen("desktop", { built = 21, ready = true, lastIslandId = "north_docks", currentSeaId = 1 })
		E2E.assertNotNil(bootGui, "BootScreen missing")
		MockEnv.computeLayout(bootGui)
		local enterBtn = E2E.findButtonByText(bootGui, "ENTER", true)
		E2E.assertNotNil(enterBtn, "BootScreen must display smart CTA button '[ENTER: <LAST SEA> · <LAST ISLAND>]'")
		E2E.assertContains(string.upper(enterBtn.Text), "NORTH DOCKS", "Smart CTA must display saved island name")
		E2E.assertGte(math.min(enterBtn.AbsoluteSize.X, enterBtn.AbsoluteSize.Y), 44, "Enter CTA must be >= 44px")
		local fastBtn = E2E.findButtonByText(bootGui, "FAST", true)
		E2E.assertNotNil(fastBtn, "BootScreen must include optional Fast Mode toggle button")
		E2E.assertGte(math.min(fastBtn.AbsoluteSize.X, fastBtn.AbsoluteSize.Y), 44, "Fast Mode toggle must be >= 44px")
	end)

	E2E.test("T1_A2_09", A2, "F29,F30", function()
		for _, dev in ipairs({ "mobile", "desktop" }) do
			local bootGui = bootBootScreen(dev, { built = 21, ready = true })
			E2E.assertNotNil(bootGui, "BootScreen missing on " .. dev)
			local safe = MockEnv.getSafeRect(bootGui)
			local ctrls = E2E.collectInteractiveControls(bootGui)
			E2E.assertGte(#ctrls, 2, "BootScreen needs Enter + Fast Mode controls on " .. dev)
			for i = 1, #ctrls do
				E2E.assertGte(ctrls[i].minDim, 44, "BootScreen button < 44px on " .. dev .. ": " .. ctrls[i].text)
				E2E.assertGte(ctrls[i].rect.x, safe.x - 1, "BootScreen control clips left edge on " .. dev)
				E2E.assertLte(ctrls[i].rect.x + ctrls[i].rect.w, safe.x + safe.w + 1, "BootScreen control clips right edge on " .. dev)
				for j = i + 1, #ctrls do
					local ov = MockEnv.rectsOverlap(ctrls[i].rect, ctrls[j].rect)
					E2E.assertFalse(ov, "BootScreen controls overlap on " .. dev)
				end
			end
		end
	end)

	E2E.test("T1_A2_10", A2, "F31", function()
		MockEnv.reset({ isServer = true, isClient = false })
		MockEnv.requireModule("shared/Remotes").getFolder()
		local PDS = MockEnv.requireModule("server/PlayerDataService")
		local lp = MockEnv.getService("Players").LocalPlayer
		PDS.loadPlayer(lp)
		local sess = PDS.getSession(lp)
		E2E.assertNotNil(sess, "Player session must exist after loadPlayer")
		E2E.assertEq(sess.profile.lastIslandId, "north_docks", "Default lastIslandId must be 'north_docks'")
		E2E.assertEq(lp:GetAttribute("LastIslandId"), "north_docks", "Player attribute LastIslandId must be published")
		local attrCount = 0
		for _, v in pairs(lp:GetAttributes()) do
			attrCount += 1
			if type(v) == "string" then
				E2E.assertLte(#v, 50, "Player string attribute exceeds MAX_ATTR_STRING_LEN=50")
			end
		end
		E2E.assertLte(attrCount, 64, "Player attributes must stay <= 64")
	end)

	E2E.test("T1_A2_11", A2, "F31", function()
		MockEnv.reset({ isServer = true, isClient = false })
		MockEnv.requireModule("shared/Remotes").getFolder()
		local PDS = MockEnv.requireModule("server/PlayerDataService")
		local lp = MockEnv.getService("Players").LocalPlayer
		PDS.loadPlayer(lp)
		local sess = PDS.getSession(lp)
		sess.profile.lastIslandId = "iron_foundry"
		PDS.savePlayer(lp, true)
		PDS.unloadPlayer(lp)
		PDS.loadPlayer(lp)
		local sess2 = PDS.getSession(lp)
		E2E.assertEq(sess2.profile.lastIslandId, "iron_foundry", "lastIslandId must persist across DataStore save/rejoin")
	end)

	E2E.test("T1_A2_12", A2, "F31", function()
		E2E.bootFullServer()
		local PDS = MockEnv.requireModule("server/PlayerDataService")
		local Islands = MockEnv.requireModule("shared/Islands")
		local Remotes = MockEnv.requireModule("shared/Remotes")
		local bootEv = Remotes.getFolder():FindFirstChild("BootAction")
		E2E.assertNotNil(bootEv, "BootAction remote missing on server")
		local lp = MockEnv.getService("Players").LocalPlayer
		local sess = PDS.getSession(lp)
		sess.profile.lastIslandId = "iron_foundry"
		sess.profile.currentSeaId = 1
		MockEnv.clearRemoteLogs()
		bootEv:FireServer({ action = "EnterWorld", fastMode = true })
		MockEnv.flushDefer()
		local entered = MockEnv.getRemoteLogs("BootAction", "S2C")
		E2E.assertGte(#entered, 1, "Server must reply with BootAction Entered")
		E2E.assertEq(entered[1].args[1].action, "Entered")
		E2E.assertEq(entered[1].args[1].islandId, "iron_foundry")
		local isl = Islands.getById("iron_foundry")
		local expectedDock = Islands.getDockPosition(isl)
		local expectedHome = Islands.getHomeSpawnPosition(isl)
		local hrp = lp.Character and lp.Character:FindFirstChild("HumanoidRootPart")
		E2E.assertNotNil(hrp, "Player HRP missing")
		local minDist = math.min((hrp.Position - expectedDock).Magnitude, (hrp.Position - expectedHome).Magnitude)
		E2E.assertLte(minDist, 45, "Sea-1 EnterWorld must spawn player at saved lastIslandId dock or home anchor (<= 45 studs)")
	end)

	E2E.test("T1_A2_13", A2, "F31", function()
		MockEnv.reset({ isServer = true, isClient = false })
		MockEnv.requireModule("shared/Remotes").getFolder()
		local ws = MockEnv.getService("Workspace")
		ws:SetAttribute("Sea2PlaceId", 88002)
		local PDS = MockEnv.requireModule("server/PlayerDataService")
		local SeaRouter = MockEnv.requireModule("server/SeaRouterService")
		E2E.assertNotNil(SeaRouter.routeToSavedSea, "SeaRouterService must export routeToSavedSea(player, targetSeaId)")
		local lp = MockEnv.getService("Players").LocalPlayer
		PDS.loadPlayer(lp)
		local didTp, status, isFallback = SeaRouter.routeToSavedSea(lp, 2)
		E2E.assertTrue(didTp, "routeToSavedSea(lp, 2) must teleport when Sea2PlaceId > 0")
		E2E.assertFalse(isFallback, "Must not be Studio fallback when Sea2PlaceId > 0")
		E2E.assertNotNil(status)
		local tpLog = MockEnv.get().teleportLog
		E2E.assertEq(#tpLog, 1, "TeleportAsync must be called once")
		E2E.assertEq(tpLog[1].placeId, 88002)
		E2E.assertNotNil(tpLog[1].teleportData and tpLog[1].teleportData.transitTicketId, "Must attach transitTicketId")
	end)

	E2E.test("T1_A2_14", A2, "F31", function()
		MockEnv.reset({ isServer = true, isClient = false })
		MockEnv.requireModule("shared/Remotes").getFolder()
		local ws = MockEnv.getService("Workspace")
		ws:SetAttribute("Sea3PlaceId", 88003)
		local PDS = MockEnv.requireModule("server/PlayerDataService")
		local SeaRouter = MockEnv.requireModule("server/SeaRouterService")
		E2E.assertNotNil(SeaRouter.routeToSavedSea, "SeaRouterService.routeToSavedSea missing")
		local lp = MockEnv.getService("Players").LocalPlayer
		PDS.loadPlayer(lp)
		local didTp, _, isFallback = SeaRouter.routeToSavedSea(lp, 3)
		E2E.assertTrue(didTp, "routeToSavedSea(lp, 3) must teleport when Sea3PlaceId > 0")
		E2E.assertFalse(isFallback)
		E2E.assertEq(MockEnv.get().teleportLog[1].placeId, 88003)
		E2E.assertEq(MockEnv.get().teleportLog[1].teleportData.toSeaId, 3)
	end)

	E2E.test("T1_A2_15", A2, "F31,F25", function()
		MockEnv.reset({ isServer = true, isClient = false })
		MockEnv.requireModule("shared/Remotes").getFolder()
		local PDS = MockEnv.requireModule("server/PlayerDataService")
		local SeaRouter = MockEnv.requireModule("server/SeaRouterService")
		E2E.assertNotNil(SeaRouter.routeToSavedSea, "SeaRouterService.routeToSavedSea missing")
		local lp = MockEnv.getService("Players").LocalPlayer
		PDS.loadPlayer(lp)
		local didTp, status, isFallback = SeaRouter.routeToSavedSea(lp, 3)
		E2E.assertFalse(didTp, "Must not teleport when Sea3PlaceId == 0 in Studio")
		E2E.assertTrue(isFallback, "Must signal isStudioFallback == true")
		E2E.assertContains(tostring(status), "3", "Studio fallback status must identify Sea 3")
	end)

	E2E.test("T1_A2_16", A2, "F31,F30", function()
		local bootGui, lp, ws = bootBootScreen("desktop", { built = 21, ready = true })
		E2E.assertNotNil(bootGui, "BootScreen missing")
		local Remotes = MockEnv.requireModule("shared/Remotes")
		local bootEv = Remotes.getFolder():FindFirstChild("BootAction")
		E2E.assertNotNil(bootEv, "BootAction remote missing")
		bootEv:FireClient(lp, {
			action = "Entered",
			seaId = 1,
			islandId = "north_docks",
			islandName = "Tethered Docks of Tingen",
		})
		for _ = 1, 10 do
			MockEnv.stepTime(0.1)
		end
		E2E.assertEq(lp:GetAttribute("BootScreenActive"), false, "BootScreenActive must become false on Entered")
		E2E.assertEq(ws.CurrentCamera.CameraType, DT.Enum.CameraType.Custom, "CameraType must restore to Custom on Entered")
	end)
end

-- ============================================================================
-- AREA 3: Combat, LagComp, Parry, Power Bomb, Instinct, M1 & Keyboard Lock
-- ============================================================================
local function runArea3()
	E2E.test("T1_A3_01", A3, "F16", function()
		MockEnv.reset()
		local CC = MockEnv.requireModule("shared/CombatConfig")
		E2E.assertNear(CC.LAG_COMP_WINDOW_SEC, 0.20, 1e-4, "LAG_COMP_WINDOW_SEC must be 0.20")
		E2E.assertNear(CC.LAG_COMP_SPOOF_REJECT_SEC, 0.22, 1e-4, "LAG_COMP_SPOOF_REJECT_SEC must be 0.22")
	end)

	E2E.test("T1_A3_02", A3, "F16", function()
		MockEnv.reset({ isServer = true, isClient = false })
		local LagComp = MockEnv.requireModule("server/LagCompService")
		LagComp.init()
		local attacker = MockEnv.getService("Players").LocalPlayer
		local target = MockEnv.createPlayer(2002, "TargetDummy", { position = DT.Vector3.new(100, 5, 0) })
		attacker._networkPing = 0.36 -- one-way 0.18s <= 0.22s
		for _ = 1, 10 do
			MockEnv.stepHeartbeat(1 / 60)
		end
		-- Move target 12 studs away (within 18-stud rewind cap, outside 4-stud live hitRadius)
		target.Character:PivotTo(DT.CFrame.new(112, 5, 0))
		MockEnv.stepHeartbeat(1 / 60)
		local hit = LagComp.validateHitSphere(attacker, target, DT.Vector3.new(100, 5, 0), 4)
		E2E.assertTrue(hit, "Valid one-way 0.18s latency rewind must be accepted")
	end)

	E2E.test("T1_A3_03", A3, "F17", function()
		MockEnv.reset()
		local CC = MockEnv.requireModule("shared/CombatConfig")
		E2E.assertNear(CC.PARRY_ACTIVE_SEC, 0.28, 1e-4, "PARRY_ACTIVE_SEC must be 0.28")
		E2E.assertNear(CC.PARRY_WINDOW_SEC, 0.28, 1e-4, "PARRY_WINDOW_SEC must be 0.28")
	end)

	E2E.test("T1_A3_04", A3, "F17", function()
		E2E.bootFullServer()
		local PDS = MockEnv.requireModule("server/PlayerDataService")
		local Remotes = MockEnv.requireModule("shared/Remotes")
		local lp = MockEnv.getService("Players").LocalPlayer
		local t0 = MockEnv.get().virtualClock
		Remotes.getEvent("CombatAction"):FireServer({ action = "Parry" })
		local sess = PDS.getSession(lp)
		E2E.assertNear(sess.parryUntil - t0, 0.28, 0.02, "Server Parry must open a 0.28s active parry window")
	end)

	E2E.test("T1_A3_05", A3, "F17", function()
		MockEnv.reset()
		local CC = MockEnv.requireModule("shared/CombatConfig")
		local ESA = MockEnv.requireModule("shared/EquipmentStatAggregator")
		E2E.assertEq(CC.INSTINCT_MAX_DODGES, 3, "INSTINCT_MAX_DODGES must be 3")
		E2E.assertEq(ESA.GLOBAL_BONUS_INSTINCT_DODGES_CAP, 4, "GLOBAL_BONUS_INSTINCT_DODGES_CAP must be 4")
		E2E.assertEq(CC.INSTINCT_MAX_DODGES + ESA.GLOBAL_BONUS_INSTINCT_DODGES_CAP, 7, "3 + 4 must equal 7 max dodges")
	end)

	E2E.test("T1_A3_06", A3, "F17", function()
		MockEnv.reset({ isServer = true, isClient = false })
		MockEnv.requireModule("shared/Remotes").getFolder()
		local PDS = MockEnv.requireModule("server/PlayerDataService")
		local lp = MockEnv.getService("Players").LocalPlayer
		PDS.loadPlayer(lp)
		local sess = PDS.getSession(lp)
		E2E.assertEq(sess.foresightDodges, 3, "Base session.foresightDodges must start at 3")
		sess.profile.equippedAccessoryId = "acc_brass_eye"
		sess.profile.activeRelicId = "relic_khamsin_hourglass"
		MockEnv.clearRemoteLogs()
		PDS.syncClient(lp)
		local logs = MockEnv.getRemoteLogs("StateSync", "S2C")
		E2E.assertGte(#logs, 1)
		E2E.assertEq(logs[1].args[1].maxForesightDodges, 7, "Base 3 + Herabergen(+3) + Khamsin(+1) must yield 7 max dodges")
	end)

	E2E.test("T1_A3_07", A3, "F17,F11", function()
		MockEnv.reset({ isServer = false, isClient = true })
		local Tooltip = MockEnv.requireModule("client/ItemTooltipComponent")
		local ESA = MockEnv.requireModule("shared/EquipmentStatAggregator")
		local agg = ESA.recalculate({
			equippedAccessoryId = "acc_brass_eye",
			activeRelicId = "relic_khamsin_hourglass",
		})
		local bar = Tooltip.renderCapBar(MockEnv.getEnv().Instance.new("Frame"), agg)
		local foundCap5 = false
		for _, d in ipairs(bar:GetDescendants()) do
			if d.ClassName == "TextLabel" and string.find(tostring(d.Text or ""), "+4", 1, true) then
				foundCap5 = true
				break
			end
		end
		E2E.assertTrue(foundCap5, "ItemTooltipComponent.renderCapBar must display +4 dodge cap")
	end)

	E2E.test("T1_A3_08", A3, "F18", function()
		MockEnv.reset()
		local CC = MockEnv.requireModule("shared/CombatConfig")
		E2E.assertNear(CC.BUFFERED_STUN_SEC, 1.75, 1e-4, "BUFFERED_STUN_SEC must be 1.75")
		E2E.assertEq(CC.POWER_BOMB_STEP, 5, "POWER_BOMB_STEP must be 5")
	end)

	E2E.test("T1_A3_09", A3, "F18", function()
		E2E.bootFullServer()
		local PDS = MockEnv.requireModule("server/PlayerDataService")
		local Remotes = MockEnv.requireModule("shared/Remotes")
		local attacker = MockEnv.getService("Players").LocalPlayer
		local victim = MockEnv.createPlayer(2009, "PvpVictim", { position = DT.Vector3.new(2000, 10, 2000), fireAdded = true })
		attacker.Character:PivotTo(DT.CFrame.new(2000, 10, 2003))
		victim.Character:PivotTo(DT.CFrame.new(2000, 10, 2000))
		local aSess = PDS.getSession(attacker)
		local vSess = PDS.getSession(victim)
		E2E.assertNotNil(vSess, "Victim session must load")
		aSess.profile.level = 50
		vSess.profile.level = 50
		local vHum = victim.Character and victim.Character:FindFirstChildOfClass("Humanoid")
		E2E.assertNotNil(vHum, "Victim Humanoid missing")
		vHum.MaxHealth = 50000
		vHum.Health = 50000
		vSess.hp = 50000
		vSess.maxHp = 50000
		aSess.comboStep = 4 -- Next hit is 5th-hit Power Bomb
		aSess.lastSwingTime = MockEnv.get().virtualClock - 0.5
		MockEnv.clearRemoteLogs()
		local t0 = MockEnv.get().virtualClock
		Remotes.getEvent("CombatAction"):FireServer({ action = "Melee", targetPos = DT.Vector3.new(2000, 10, 2000) })
		local stunDur = (vSess.stunUntil or 0) - t0
		E2E.assertGte(stunDur, 1.65, "Power Bomb 5th hit must apply 1.75s BUFFERED_STUN_SEC (got " .. tostring(stunDur) .. "s)")
	end)

	E2E.test("T1_A3_10", A3, "F28", function()
		MockEnv.reset()
		local CC = MockEnv.requireModule("shared/CombatConfig")
		E2E.assertNear(CC.COMBO_MULTIPLIERS[1], 1.00, 1e-4)
		E2E.assertNear(CC.COMBO_MULTIPLIERS[2], 1.12, 1e-4)
		E2E.assertNear(CC.COMBO_MULTIPLIERS[3], 1.24, 1e-4)
		E2E.assertNear(CC.COMBO_MULTIPLIERS[4], 1.36, 1e-4)
		E2E.assertNear(CC.COMBO_MULTIPLIERS[5], 1.55, 1e-4)
	end)

	E2E.test("T1_A3_11", A3, "F28", function()
		E2E.bootFullServer()
		local PDS = MockEnv.requireModule("server/PlayerDataService")
		local Remotes = MockEnv.requireModule("shared/Remotes")
		local lp = MockEnv.getService("Players").LocalPlayer
		local sess = PDS.getSession(lp)
		sess.profile.stats.Melee = 100
		lp.Character:PivotTo(DT.CFrame.new(500, 10, 503))
		local enemy = E2E.spawnEnemyHelper(1, false, DT.Vector3.new(500, 10, 500))
		E2E.assertNotNil(enemy, "spawnEnemyHelper must return spawned EnemyInstance")
		enemy.humanoid.MaxHealth = 50000
		enemy.humanoid.Health = 50000
		enemy.maxHp = 50000
		local dmgs = {}
		MockEnv.setFixedRandom(0.99)
		local okLoop, loopErr = pcall(function()
			for step = 1, 4 do
				local before = enemy.humanoid.Health
				Remotes.getEvent("CombatAction"):FireServer({ action = "Melee", targetPos = DT.Vector3.new(500, 10, 500) })
				dmgs[step] = before - enemy.humanoid.Health
				MockEnv.advanceClock(0.45) -- > COMBO_COOLDOWN_SEC (0.34), < COMBO_WINDOW_SEC (1.15)
			end
		end)
		MockEnv.setFixedRandom(nil)
		if not okLoop then error(loopErr) end
		E2E.assertTrue(dmgs[1] > 0, "M1 hit 1 must deal positive damage")
		E2E.assertTrue(dmgs[2] > dmgs[1], "M1 hit 2 (1.12x) must exceed hit 1 (1.00x): " .. dmgs[1] .. " vs " .. dmgs[2])
		E2E.assertTrue(dmgs[3] > dmgs[2], "M1 hit 3 (1.24x) must exceed hit 2 (1.12x)")
		E2E.assertTrue(dmgs[4] > dmgs[3], "M1 hit 4 (1.36x) must exceed hit 3 (1.24x)")
	end)

	E2E.test("T1_A3_12", A3, "F19", function()
		MockEnv.reset({ isServer = true, isClient = true })
		MockEnv.requireModule("shared/Remotes").getFolder()
		MockEnv.setViewport(1920, 1080, nil, DT.Enum.PreferredInput.KeyboardAndMouse, false)
		MockEnv.setRunContext(false, true, true)
		local lp = MockEnv.getService("Players").LocalPlayer
		lp:SetAttribute("EquippedSlot", 2)
		MockEnv.runScript("client/Main")
		MockEnv.flushDefer()
		for _, k in ipairs({ "Z", "X", "C", "V", "F", "G" }) do
			MockEnv.clearRemoteLogs()
			MockEnv.pressKey(DT.Enum.KeyCode[k])
			MockEnv.releaseKey(DT.Enum.KeyCode[k])
			local logs = MockEnv.getRemoteLogs("CombatAction", "C2S")
			local matched = false
			for _, r in ipairs(logs) do
				if r.args[1] and r.args[1].action == "Skill" and r.args[1].key == k then
					matched = true
					break
				end
			end
			E2E.assertTrue(matched, "Key [" .. k .. "] must dispatch CombatAction Skill key=" .. k)
		end
	end)

	E2E.test("T1_A3_13", A3, "F19", function()
		local ctx = E2E.bootClientFull({ device = "desktop", width = 1920, height = 1080 })
		MockEnv.clearRemoteLogs()
		MockEnv.pressKey(DT.Enum.KeyCode.B)
		local starts = MockEnv.getRemoteLogs("CombatAction", "C2S")
		local sawStart = false
		for _, r in ipairs(starts) do
			if r.args[1] and (r.args[1].action == "BlockStart" or (r.args[1].action == "HoldBlock" and r.args[1].active == true)) then
				sawStart = true
			end
		end
		E2E.assertTrue(sawStart, "Pressing [B] must dispatch BlockStart / HoldBlock(true)")
		MockEnv.clearRemoteLogs()
		MockEnv.releaseKey(DT.Enum.KeyCode.B)
		local stops = MockEnv.getRemoteLogs("CombatAction", "C2S")
		local sawStop = false
		for _, r in ipairs(stops) do
			if r.args[1] and (r.args[1].action == "BlockStop" or (r.args[1].action == "HoldBlock" and r.args[1].active == false)) then
				sawStop = true
			end
		end
		E2E.assertTrue(sawStop, "Releasing [B] must dispatch BlockStop / HoldBlock(false)")
		-- F19: Verify visible Desktop [B] BLOCK legend (excludes hidden mobileBlockBtn)
		local function hasVisibleBlockLegend(root)
			if not root then return false end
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
		local foundBlockLegend = hasVisibleBlockLegend(ctx.tarosHud)
		if not foundBlockLegend then
			for _, mName in ipairs({ "Settings", "Powers" }) do
				ctx.HudAndMenus.openModal(mName)
				MockEnv.flushDefer()
				if hasVisibleBlockLegend(ctx.tarosHud) then
					foundBlockLegend = true
				end
				ctx.HudAndMenus.closeModal()
				if foundBlockLegend then break end
			end
		end
		E2E.assertTrue(foundBlockLegend, "F19: Desktop HUD or Settings/Powers controls must display visible '[B] BLOCK' legend")
	end)

	E2E.test("T1_A3_14", A3, "GUARDRAIL", function()
		MockEnv.reset()
		local SC = MockEnv.requireModule("shared/StatConfig")
		E2E.assertEq(SC.POINTS_PER_LEVEL, 9, "Locked override: StatConfig.POINTS_PER_LEVEL must stay 9")
		local d = SC.computeDerived(SC.createDefaultAllocation())
		E2E.assertTrue(d.maxHealth > 0 and d.maxEnergy > 0 and d.meleeMult > 0 and d.swordMult > 0 and d.herbMult > 0)
	end)

	E2E.test("T1_A3_15", A3, "GUARDRAIL", function()
		MockEnv.reset({ isServer = true, isClient = false })
		MockEnv.requireModule("shared/Remotes").getFolder()
		local mob = E2E.spawnEnemyHelper(1, false, DT.Vector3.new(0, 5, 0))
		local boss = E2E.spawnEnemyHelper(1, true, DT.Vector3.new(20, 5, 0))
		for _, e in ipairs({ mob, boss }) do
			E2E.assertNotNil(e and e.model, "Spawned hostile model missing")
			E2E.assertNotNil(e.model:FindFirstChildOfClass("Humanoid"), "Hostile must be Humanoid")
			E2E.assertNotNil(e.model:FindFirstChild("HumanoidRootPart"), "Hostile missing HumanoidRootPart")
			E2E.assertNotNil(e.model:FindFirstChild("Head"), "Hostile missing Head")
			E2E.assertNotNil(e.model:FindFirstChild("Torso"), "Hostile missing Torso")
		end
	end)

	E2E.test("T1_A3_16", A3, "GUARDRAIL", function()
		E2E.bootFullServer()
		local PDS = MockEnv.requireModule("server/PlayerDataService")
		local Remotes = MockEnv.requireModule("shared/Remotes")
		local lp = MockEnv.getService("Players").LocalPlayer
		local sess = PDS.getSession(lp)
		for slot = 1, 4 do
			Remotes.getEvent("CombatAction"):FireServer({ action = "SelectHotbar", slot = slot })
			E2E.assertEq(sess.activeHotbarSlot, slot, "Hotbar must switch cleanly to slot " .. slot)
		end
	end)
end

-- ============================================================================
-- AREA 4: Movement, Grapple & #3 Blacksmith
-- ============================================================================
local function runArea4()
	E2E.test("T1_A4_01", A4, "F20", function()
		MockEnv.reset({ isServer = true, isClient = false })
		MockEnv.requireModule("shared/Remotes").getFolder()
		local PDS = MockEnv.requireModule("server/PlayerDataService")
		local lp = MockEnv.getService("Players").LocalPlayer
		PDS.loadPlayer(lp)
		local sess = PDS.getSession(lp)
		E2E.assertEq(sess.profile.airJumpUnlocked, false, "Brand-new profile must default airJumpUnlocked = false")
		E2E.assertEq(sess.profile.flashStepUnlocked, false, "Brand-new profile must default flashStepUnlocked = false")
		E2E.assertEq(lp:GetAttribute("AirJumpUnlocked"), false, "Player attribute AirJumpUnlocked must default false")
		E2E.assertEq(lp:GetAttribute("FlashStepUnlocked"), false, "Player attribute FlashStepUnlocked must default false")
	end)

	E2E.test("T1_A4_02", A4, "F20", function()
		MockEnv.reset({ isServer = true, isClient = false })
		MockEnv.requireModule("shared/Remotes").getFolder()
		local PDS = MockEnv.requireModule("server/PlayerDataService")
		local Diviner = MockEnv.requireModule("server/PathwayDivinerService")
		local lp = MockEnv.getService("Players").LocalPlayer
		PDS.loadPlayer(lp)
		local sess = PDS.getSession(lp)
		sess.profile.verits = 15000
		Diviner.handleAction(lp, { action = "LearnAirStep" }, function() return true end, function() return false end)
		E2E.assertEq(sess.profile.airJumpUnlocked, true, "LearnAirStep must unlock airJumpUnlocked")
		E2E.assertEq(sess.profile.verits, 5000, "LearnAirStep must deduct exactly 10,000 V|")
		E2E.assertEq(lp:GetAttribute("AirJumpUnlocked"), true, "AirJumpUnlocked attribute must sync true")
	end)

	E2E.test("T1_A4_03", A4, "F20", function()
		MockEnv.reset({ isServer = true, isClient = false })
		MockEnv.requireModule("shared/Remotes").getFolder()
		local PDS = MockEnv.requireModule("server/PlayerDataService")
		local lp = MockEnv.getService("Players").LocalPlayer
		PDS.loadPlayer(lp)
		local sess = PDS.getSession(lp)
		sess.profile.airJumpUnlocked = true
		sess.profile.flashStepUnlocked = true
		PDS.savePlayer(lp, true)
		PDS.unloadPlayer(lp)
		PDS.loadPlayer(lp)
		local sess2 = PDS.getSession(lp)
		E2E.assertEq(sess2.profile.airJumpUnlocked, true, "airJumpUnlocked must survive sanitizeProfile + DataStore rejoin")
		E2E.assertEq(sess2.profile.flashStepUnlocked, true, "flashStepUnlocked must survive sanitizeProfile + DataStore rejoin")
	end)

	E2E.test("T1_A4_04", A4, "F20", function()
		E2E.bootFullServer()
		local PDS = MockEnv.requireModule("server/PlayerDataService")
		local CC = MockEnv.requireModule("shared/CombatConfig")
		local Remotes = MockEnv.requireModule("shared/Remotes")
		local lp = MockEnv.getService("Players").LocalPlayer
		local sess = PDS.getSession(lp)
		sess.profile.airJumpUnlocked = true
		sess.energy = 100
		Remotes.getEvent("CombatAction"):FireServer({ action = "AirStep" })
		E2E.assertEq(sess.energy, 100 - CC.AIR_STEP_ENERGY_COST, "Server Geppo must deduct AIR_STEP_ENERGY_COST (8)")
	end)

	E2E.test("T1_A4_05", A4, "F20", function()
		E2E.bootFullServer()
		local PDS = MockEnv.requireModule("server/PlayerDataService")
		local Islands = MockEnv.requireModule("shared/Islands")
		local Remotes = MockEnv.requireModule("shared/Remotes")
		local lp = MockEnv.getService("Players").LocalPlayer
		local sess = PDS.getSession(lp)
		sess.profile.verits = 120000
		local isl3 = Islands.getByIndex(3)
		lp.Character:PivotTo(DT.CFrame.new(isl3.center.X, isl3.center.Y + 4, isl3.center.Z))
		Remotes.getEvent("FeatureAction"):FireServer({ action = "LearnFlashStep" })
		E2E.assertEq(sess.profile.flashStepUnlocked, true, "LearnFlashStep at Island #3 must unlock flashStepUnlocked")
		E2E.assertEq(sess.profile.verits, 20000, "LearnFlashStep must deduct exactly 100,000 V|")
		E2E.assertEq(lp:GetAttribute("FlashStepUnlocked"), true, "FlashStepUnlocked attribute must sync true")
	end)

	E2E.test("T1_A4_06", A4, "F20", function()
		E2E.bootFullServer()
		local PDS = MockEnv.requireModule("server/PlayerDataService")
		local CC = MockEnv.requireModule("shared/CombatConfig")
		local Remotes = MockEnv.requireModule("shared/Remotes")
		local lp = MockEnv.getService("Players").LocalPlayer
		local sess = PDS.getSession(lp)
		sess.profile.flashStepUnlocked = true
		sess.energy = 100
		lp.Character:PivotTo(DT.CFrame.new(500, 120, 500))
		local target = DT.Vector3.new(540, 120, 500)
		Remotes.getEvent("FeatureAction"):FireServer({ action = "FlashStep", targetPos = target })
		E2E.assertEq(sess.energy, 100 - CC.FLASH_STEP_ENERGY_COST, "FlashStep must deduct FLASH_STEP_ENERGY_COST (12)")
		E2E.assertLte((lp.Character.HumanoidRootPart.Position - target).Magnitude, 8, "FlashStep must teleport player near target")
	end)

	E2E.test("T1_A4_07", A4, "F21", function()
		MockEnv.reset()
		local G = MockEnv.requireModule("shared/HarborGrappleConfig")
		E2E.assertEq(G.slot, 3)
		E2E.assertEq(G.veritPrice, 100)
		E2E.assertEq(G.zMove.masteryUnlock, 1)
		E2E.assertEq(G.xMove.masteryUnlock, 15)
		E2E.assertTrue(G.zMove.inheritsPathwayM1 == true, "Grapple zMove must inherit Pathway M1")
		E2E.assertTrue(G.xMove.inheritsPathwayM1 == true, "Grapple xMove must inherit Pathway M1")
	end)

	E2E.test("T1_A4_08", A4, "F21", function()
		E2E.bootFullServer()
		local PDS = MockEnv.requireModule("server/PlayerDataService")
		local Remotes = MockEnv.requireModule("shared/Remotes")
		local lp = MockEnv.getService("Players").LocalPlayer
		local sess = PDS.getSession(lp)
		sess.profile.ownedGrapple = true
		sess.profile.equippedWeapon = "harbor_grapple"
		sess.profile.masteryArchive["weapon:harbor_grapple"] = 10
		sess.profile.stats.Sword = 400
		sess.energy = 200
		lp.Character:PivotTo(DT.CFrame.new(1000, 120, 1000))
		local enemy = E2E.spawnEnemyHelper(1, false, DT.Vector3.new(1020, 120, 1000))
		E2E.assertNotNil(enemy, "spawnEnemyHelper failed")
		enemy.humanoid.MaxHealth = 10000
		enemy.humanoid.Health = 10000
		MockEnv.clearRemoteLogs()
		Remotes.getEvent("GrappleCast"):FireServer({ action = "ZipBlitz", targetPos = DT.Vector3.new(1020, 120, 1000) })
		MockEnv.advanceClock(0.5)
		local syncs = MockEnv.getRemoteLogs("GrappleSync", "S2All")
		E2E.assertGte(#syncs, 1, "ZipBlitz must broadcast GrappleSync")
		local dmg = 10000 - enemy.humanoid.Health
		E2E.assertTrue(dmg > 40, "ZipBlitz must apply swordMult scaling above unscaled 34 base damage (got " .. dmg .. ")")
	end)

	E2E.test("T1_A4_09", A4, "F21", function()
		E2E.bootFullServer()
		local PDS = MockEnv.requireModule("server/PlayerDataService")
		local Remotes = MockEnv.requireModule("shared/Remotes")
		local lp = MockEnv.getService("Players").LocalPlayer
		local sess = PDS.getSession(lp)
		sess.profile.ownedGrapple = true
		sess.profile.equippedWeapon = "harbor_grapple"
		sess.profile.masteryArchive["weapon:harbor_grapple"] = 15
		sess.energy = 200
		lp.Character:PivotTo(DT.CFrame.new(1000, 120, 1000))
		local enemy = E2E.spawnEnemyHelper(1, false, DT.Vector3.new(1025, 120, 1000))
		E2E.assertNotNil(enemy, "spawnEnemyHelper failed")
		enemy.humanoid.MaxHealth = 10000
		enemy.humanoid.Health = 10000
		Remotes.getEvent("GrappleCast"):FireServer({ action = "SkySlam", targetPos = DT.Vector3.new(1025, 120, 1000) })
		MockEnv.advanceClock(0.5)
		E2E.assertTrue(enemy.humanoid.Health < 10000, "SkySlam at Mastery 15 must succeed and deal damage")
	end)

	E2E.test("T1_A4_10", A4, "F21", function()
		local function measureZipDmg(pathwayId)
			E2E.bootFullServer()
			local PDS = MockEnv.requireModule("server/PlayerDataService")
			local Remotes = MockEnv.requireModule("shared/Remotes")
			local lp = MockEnv.getService("Players").LocalPlayer
			local sess = PDS.getSession(lp)
			sess.profile.ownedGrapple = true
			sess.profile.equippedWeapon = "harbor_grapple"
			sess.profile.masteryArchive["weapon:harbor_grapple"] = 30
			sess.profile.activePathwayId = pathwayId
			sess.profile.pathwayRank = if pathwayId then 7 else 10
			sess.profile.stats.Sword = 100
			sess.profile.stats.PathwaySpirituality = 500
			sess.energy = 200
			lp.Character:PivotTo(DT.CFrame.new(1000, 120, 1000))
			local enemy = E2E.spawnEnemyHelper(1, false, DT.Vector3.new(1020, 120, 1000))
			E2E.assertNotNil(enemy, "spawnEnemyHelper failed")
			enemy.humanoid.MaxHealth = 10000
			enemy.humanoid.Health = 10000
			Remotes.getEvent("GrappleCast"):FireServer({ action = "ZipBlitz", targetPos = DT.Vector3.new(1020, 120, 1000) })
			MockEnv.advanceClock(0.5)
			return 10000 - enemy.humanoid.Health
		end
		local mortalDmg = measureZipDmg(nil)
		local pathwayDmg = measureZipDmg("seer_of_fog")
		E2E.assertTrue(mortalDmg > 0, "Mortal ZipBlitz must deal damage")
		E2E.assertTrue(
			pathwayDmg > mortalDmg,
			string.format("inheritsPathwayM1 must boost Grapple ZipBlitz damage (pathway=%g vs mortal=%g)", pathwayDmg, mortalDmg)
		)
	end)

	E2E.test("T1_A4_11", A4, "F22", function()
		MockEnv.reset()
		local MC = MockEnv.requireModule("shared/MasteryConfig")
		E2E.assertEq(MC.TEMPER_RECIPES[3].masteryReq, 150, "#3 Blacksmith +3 masteryReq must be lowered to 150")
		E2E.assertEq(MC.TEMPER_RECIPES[3].bonusPct, 9, "+3 Temper bonusPct must be 9")
	end)

	E2E.test("T1_A4_12", A4, "F22", function()
		MockEnv.reset()
		local MC = MockEnv.requireModule("shared/MasteryConfig")
		local expected = { 0.03, 0.06, 0.09, 0.11, 0.13 }
		for star = 1, 5 do
			local res = MC.computeSplitScalingBonus(150, 0, star)
			E2E.assertNear(
				res.temperBonus,
				expected[star],
				1e-4,
				"computeSplitScalingBonus star +" .. star .. " temperBonus must match TEMPER_RECIPES[star].bonusPct/100"
			)
		end
	end)

	E2E.test("T1_A4_13", A4, "F22", function()
		E2E.bootFullServer()
		local PDS = MockEnv.requireModule("server/PlayerDataService")
		local Islands = MockEnv.requireModule("shared/Islands")
		local Remotes = MockEnv.requireModule("shared/Remotes")
		local lp = MockEnv.getService("Players").LocalPlayer
		local sess = PDS.getSession(lp)
		sess.profile.ownedWeapons = { cutlass = true }
		sess.profile.masteryArchive["weapon:cutlass"] = 150
		sess.profile.verits = 500000
		sess.profile.tarots = 500
		local isl3 = Islands.getByIndex(3)
		lp.Character:PivotTo(DT.CFrame.new(isl3.center.X, isl3.center.Y + 4, isl3.center.Z))
		for star = 1, 3 do
			Remotes.getEvent("BlacksmithAction"):FireServer({ action = "TemperWeapon", weaponId = "cutlass" })
			E2E.assertEq(sess.profile.weaponTemperLevel["cutlass"], star, "Blacksmith Temper +" .. star .. " must succeed at mastery 150")
		end
	end)

	E2E.test("T1_A4_14", A4, "F22", function()
		MockEnv.reset()
		local WC = MockEnv.requireModule("shared/WeaponsCatalog")
		for id, w in pairs(WC.WEAPONS) do
			local sea = w.seaId or 1
			if sea == 1 then
				E2E.assertLte(w.xMastery or 0, 180, "Sea-1 weapon " .. id .. " xMastery must be <= 180")
			end
		end
	end)

	E2E.test("T1_A4_15", A4, "F28", function()
		E2E.bootFullServer()
		local PDS = MockEnv.requireModule("server/PlayerDataService")
		local WC = MockEnv.requireModule("shared/WeaponsCatalog")
		local Remotes = MockEnv.requireModule("shared/Remotes")
		local lp = MockEnv.getService("Players").LocalPlayer
		local sess = PDS.getSession(lp)
		local wpnId = WC.ORDER[1]
		local wpn = WC.getWeapon(wpnId)
		sess.profile.ownedWeapons[wpnId] = true
		sess.profile.equippedWeapon = wpnId
		sess.profile.masteryArchive["weapon:" .. wpnId] = math.max(wpn.xMastery or 50, 100)
		sess.activeHotbarSlot = 3
		sess.energy = 300
		local beforeE = sess.energy
		Remotes.getEvent("CombatAction"):FireServer({ action = "Skill", key = "X", targetPos = DT.Vector3.new(10, 5, 0) })
		E2E.assertTrue(sess.energy < beforeE, "Slot [3] weapon [X] skill must cast when mastery meets xMastery")
	end)

	E2E.test("T1_A4_16", A4, "F21", function()
		local ctx = E2E.bootClientFull({
			device = "desktop",
			stateOverrides = {
				activeHotbarSlot = 3,
				profile = {
					ownedGrapple = true,
					equippedWeapon = "harbor_grapple",
				},
			},
		})
		local ws = MockEnv.getService("Workspace")
		ctx.player.Character:PivotTo(DT.CFrame.new(0, 10, 0))
		ws.CurrentCamera.CFrame = DT.CFrame.lookAt(DT.Vector3.new(0, 12, 0), DT.Vector3.new(0, 12, -40))
		local targetPart = MockEnv.getEnv().Instance.new("Part")
		targetPart.Name = "GrappleTargetWall"
		targetPart.Size = DT.Vector3.new(12, 12, 12)
		targetPart.Position = DT.Vector3.new(0, 12, -40)
		targetPart.Anchored = true
		targetPart.CanQuery = true
		targetPart.Parent = ws
		local GC = MockEnv.requireModule("client/GrappleController")
		E2E.assertTrue(GC.isEquipped(), "GrappleController.isEquipped() must be true for Slot 3 Grapple")
		MockEnv.advanceClock(10)
		MockEnv.clearRemoteLogs()
		MockEnv.pressKey(DT.Enum.KeyCode.Z)
		MockEnv.releaseKey(DT.Enum.KeyCode.Z)
		E2E.assertGte(#MockEnv.getRemoteLogs("GrappleCast", "C2S"), 1, "Pressing [Z] with Grapple equipped and valid target must fire GrappleCast")
		local combatSkills = 0
		for _, r in ipairs(MockEnv.getRemoteLogs("CombatAction", "C2S")) do
			if r.args[1] and r.args[1].action == "Skill" and r.args[1].key == "Z" then
				combatSkills += 1
			end
		end
		E2E.assertEq(combatSkills, 0, "Pressing [Z] with Grapple equipped must NOT double-cast CombatAction Skill Z")
	end)
end

-- ============================================================================
-- AREA 5: Progression, Alchemy, Gacha Pity & Powers
-- ============================================================================
local function runArea5()
	E2E.test("T1_A5_01", A5, "F23", function()
		MockEnv.reset({ isServer = true, isClient = false })
		MockEnv.requireModule("shared/Remotes").getFolder()
		local PDS = MockEnv.requireModule("server/PlayerDataService")
		local QS = MockEnv.requireModule("server/QuestService")
		QS.init()
		local lp = MockEnv.getService("Players").LocalPlayer
		PDS.loadPlayer(lp)
		local sess = PDS.getSession(lp)
		sess.profile.level = 30
		QS.handleAction(lp, { action = "Accept", islandIndex = 1, kind = "Boss" }, function() return true end)
		E2E.assertNotNil(sess.profile.activeQuest, "Lv 30 player near Island #1 must be allowed to accept Boss quest")
	end)

	E2E.test("T1_A5_02", A5, "F23", function()
		MockEnv.reset()
		local Atlas = MockEnv.requireModule("shared/QuestGiverAtlas")
		Atlas.assertEveryIslandAcrossAllSeasHasQuestGiver()
		E2E.assertEq(#Atlas.ALL, 63, "QuestGiverAtlas must cover all 63 islands (27 S1 + 19 S2 + 17 S3)")
	end)

	E2E.test("T1_A5_03", A5, "F24", function()
		MockEnv.reset({ isServer = true, isClient = false })
		MockEnv.requireModule("shared/Remotes").getFolder()
		local PDS = MockEnv.requireModule("server/PlayerDataService")
		local PDR = MockEnv.requireModule("server/PotionDropResolver")
		local lp = MockEnv.getService("Players").LocalPlayer
		PDS.loadPlayer(lp)
		local sess = PDS.getSession(lp)
		sess.profile.activePathwayId = "seer_of_fog"
		sess.profile.pathwayRank = 9 -- Mortal / Seq 9 eligible for Seq 8
		local summary = PDR.resolveHumanoidKillDrops(lp, 1, true, 0.50, nil, function() return 0.001 end)
		E2E.assertNotNil(summary.fullPotionKey, "Mortal/Seq9 killing Grade-8 boss with deterministic roll must receive Seq 8 potion")
		E2E.assertFalse(summary.cacheAwarded == true, "Eligible Seq 9 player should receive potion, not duplicate cache")
	end)

	E2E.test("T1_A5_04", A5, "F24", function()
		MockEnv.reset({ isServer = true, isClient = false })
		MockEnv.requireModule("shared/Remotes").getFolder()
		local PDS = MockEnv.requireModule("server/PlayerDataService")
		local PDR = MockEnv.requireModule("server/PotionDropResolver")
		local lp = MockEnv.getService("Players").LocalPlayer
		PDS.loadPlayer(lp)
		local sess = PDS.getSession(lp)
		sess.profile.activePathwayId = "seer_of_fog"
		sess.profile.pathwayRank = 8 -- Already Seq 8!
		local beforeTarots = sess.profile.tarots
		local summary = PDR.resolveHumanoidKillDrops(lp, 1, true, 0.50, nil, function() return 0.001 end)
		E2E.assertNil(summary.fullPotionKey, "Seq 8 player killing Grade-8 boss must NOT receive duplicate Seq 8 potion")
		E2E.assertTrue(summary.cacheAwarded == true, "Seq 8 player must receive Distilled Arcana Cache instead")
		E2E.assertTrue(sess.profile.tarots > beforeTarots, "Distilled Arcana Cache must award bonus Tarots")
	end)

	E2E.test("T1_A5_05", A5, "F24", function()
		MockEnv.reset({ isServer = true, isClient = false })
		MockEnv.requireModule("shared/Remotes").getFolder()
		local PDS = MockEnv.requireModule("server/PlayerDataService")
		local PR = MockEnv.requireModule("shared/PotionRegistry")
		local PSC = MockEnv.requireModule("shared/PathwaySanctumConfig")
		local Alchemy = MockEnv.requireModule("server/PotionAlchemyService")
		local lp = MockEnv.getService("Players").LocalPlayer
		PDS.loadPlayer(lp)
		local sess = PDS.getSession(lp)
		sess.profile.activePathwayId = "seer_of_fog"
		sess.profile.pathwayRank = 9
		sess.profile.rank7MasteryPct = 100
		sess.profile.verits = 100000
		sess.profile.tarots = 500
		local recipe = PR.getRecipe(8)
		sess.profile.masteryArchive["pathway:seer_of_fog"] = math.max(60, recipe.masteryReq or 60)
		local fam = PSC.getFamilyForPathway("seer_of_fog")
		local charId = PR.getCharReagentId(fam, recipe.charGrade)
		PDS.addReagent(lp, charId, recipe.charCount)
		PDS.addReagent(lp, recipe.phialId, recipe.phialCount)
		PDS.addReagent(lp, recipe.saltId, recipe.saltCount)
		local okBrew, brewMsg = Alchemy.brewPotion(lp, true)
		E2E.assertTrue(okBrew, "brewPotion must succeed with exact recipe ingredients near cauldron: " .. tostring(brewMsg))
		local okDrink, drinkMsg = Alchemy.drinkPotion(lp)
		E2E.assertTrue(okDrink, "drinkPotion must succeed and advance sequence: " .. tostring(drinkMsg))
		E2E.assertEq(sess.profile.pathwayRank, 8, "Drinking Seq 8 potion must advance player to Sequence 8")
	end)

	E2E.test("T1_A5_06", A5, "F25", function()
		MockEnv.reset({ isServer = true, isClient = false })
		local Remotes = MockEnv.requireModule("shared/Remotes")
		Remotes.getFolder()
		local Islands = MockEnv.requireModule("shared/Islands")
		local PDS = MockEnv.requireModule("server/PlayerDataService")
		local SeaRouter = MockEnv.requireModule("server/SeaRouterService")
		SeaRouter.init()
		local lp = MockEnv.getService("Players").LocalPlayer
		PDS.loadPlayer(lp)
		local isl20 = Islands.getByIndex(20)
		lp.Character:PivotTo(DT.CFrame.new(isl20.center.X, isl20.center.Y + 4, isl20.center.Z))
		local sess = PDS.getSession(lp)
		sess.profile.level = 3250
		sess.profile.pathwayRank = 4
		sess.profile.rank7MasteryPct = 100
		sess.profile.defeatedBossIslands["20"] = true
		sess.profile.currentSeaId = 2
		sess.profile.unlockedSeas.sea2 = true
		sess.profile.unlockedSeas.sea3 = true
		MockEnv.clearRemoteLogs()
		Remotes.getEvent("SeaRouterAction"):FireServer({ action = "TravelToSea", targetSeaId = 3 })
		local toasts = MockEnv.getRemoteLogs("ToastMessage", "S2C")
		local msg = ""
		for _, r in ipairs(toasts) do
			local a = r.args[1]
			msg = msg .. " " .. tostring(if type(a) == "table" then (a.text or "") else a)
		end
		E2E.assertContains(msg, "Sea3PlaceId", "Sea 3 Studio fallback toast must reference Sea3PlaceId (not Sea2PlaceId)")
	end)

	E2E.test("T1_A5_07", A5, "F26,GUARDRAIL", function()
		MockEnv.reset()
		local DFR = MockEnv.requireModule("shared/Herbs/SpiritHerbRegistry")
		E2E.assertEq(#DFR.ALL, 113, "Locked override: #SpiritHerbRegistry.ALL must stay 113 (108 + 5)")
		E2E.assertEq(#DFR.PLAYABLE, 108, "#SpiritHerbRegistry.PLAYABLE must be 108")
		E2E.assertNotNil(DFR.GACHA_HARD_PITY, "SpiritHerbRegistry.GACHA_HARD_PITY must be exported")
		E2E.assertEq(DFR.GACHA_HARD_PITY.Rare, 10)
		E2E.assertEq(DFR.GACHA_HARD_PITY.Legendary, 30)
		E2E.assertEq(DFR.GACHA_HARD_PITY.Mythical, 120)
	end)

	E2E.test("T1_A5_08", A5, "F26", function()
		MockEnv.reset()
		local DFR = MockEnv.requireModule("shared/Herbs/SpiritHerbRegistry")
		E2E.assertNotNil(DFR.rollGachaWithPity, "SpiritHerbRegistry.rollGachaWithPity must be exported")
		local pity = { rare = 9, legendary = 9, mythical = 9 }
		MockEnv.setFixedRandom(0.99)
		local okRoll, fruit, triggered, nextPity = pcall(DFR.rollGachaWithPity, pity)
		MockEnv.setFixedRandom(nil)
		if not okRoll then error(fruit) end
		E2E.assertNotNil(fruit, "10-pull Rare pity must return a fruit")
		E2E.assertTrue(
			fruit.rarity == "Rare" or fruit.rarity == "Legendary" or fruit.rarity == "Mythical",
			"10-pull hard pity must grant Rare+, got " .. tostring(fruit.rarity)
		)
		E2E.assertNotNil(triggered, "10-pull hard pity should report triggered rarity")
		E2E.assertEq(nextPity.rare, 0, "Rare pity counter must reset to 0 after Rare+ pull")
	end)

	E2E.test("T1_A5_09", A5, "F26", function()
		MockEnv.reset()
		local DFR = MockEnv.requireModule("shared/Herbs/SpiritHerbRegistry")
		E2E.assertNotNil(DFR.rollGachaWithPity, "SpiritHerbRegistry.rollGachaWithPity missing")
		local pity = { rare = 9, legendary = 29, mythical = 29 }
		MockEnv.setFixedRandom(0.99)
		local okRoll, fruit, triggered, nextPity = pcall(DFR.rollGachaWithPity, pity)
		MockEnv.setFixedRandom(nil)
		if not okRoll then error(fruit) end
		E2E.assertNotNil(fruit)
		E2E.assertTrue(
			fruit.rarity == "Legendary" or fruit.rarity == "Mythical",
			"30-pull hard pity must grant Legendary+, got " .. tostring(fruit.rarity)
		)
		E2E.assertEq(triggered, "Legendary")
		E2E.assertEq(nextPity.legendary, 0)
		E2E.assertEq(nextPity.rare, 0)
	end)

	E2E.test("T1_A5_10", A5, "F26", function()
		MockEnv.reset()
		local DFR = MockEnv.requireModule("shared/Herbs/SpiritHerbRegistry")
		E2E.assertNotNil(DFR.rollGachaWithPity, "SpiritHerbRegistry.rollGachaWithPity missing")
		local pity = { rare = 9, legendary = 29, mythical = 119 }
		MockEnv.setFixedRandom(0.99)
		local okRoll, fruit, triggered, nextPity = pcall(DFR.rollGachaWithPity, pity)
		MockEnv.setFixedRandom(nil)
		if not okRoll then error(fruit) end
		E2E.assertNotNil(fruit)
		E2E.assertEq(fruit.rarity, "Mythical", "120-pull hard pity must grant Mythical")
		E2E.assertEq(triggered, "Mythical")
		E2E.assertNeq(fruit.id, "DevFruit_Shinmei", "Mythical pity must NEVER roll DevFruit_Shinmei")
		E2E.assertFalse(fruit.secondSeaPreviewOnly == true, "Mythical pity must exclude secondSeaPreviewOnly fruits")
		E2E.assertEq(nextPity.mythical, 0)
		E2E.assertEq(nextPity.legendary, 0)
		E2E.assertEq(nextPity.rare, 0)
	end)

	E2E.test("T1_A5_11", A5, "F26", function()
		E2E.bootFullServer()
		local PDS = MockEnv.requireModule("server/PlayerDataService")
		local Remotes = MockEnv.requireModule("shared/Remotes")
		local lp = MockEnv.getService("Players").LocalPlayer
		local sess = PDS.getSession(lp)
		local beforeVerits = 5000000
		sess.profile.verits = beforeVerits
		sess.profile.herbStorageBag = {}
		sess.profile.herbGachaPity = { rare = 0, legendary = 0, mythical = 0 }
		MockEnv.setFixedRandom(0.99)
		local okRoll, rollErr = pcall(function()
			Remotes.getEvent("FruitAction"):FireServer({ action = "RollGacha" })
		end)
		MockEnv.setFixedRandom(nil)
		if not okRoll then error(rollErr) end
		E2E.assertTrue(sess.profile.verits < beforeVerits, "RollGacha must deduct Verits")
		local bagTotal = 0
		for _, qty in pairs(sess.profile.herbStorageBag or {}) do
			bagTotal += (tonumber(qty) or 0)
		end
		E2E.assertGte(bagTotal, 1, "RollGacha must add >= 1 rolled fruit into herbStorageBag")
		E2E.assertNotNil(sess.profile.herbGachaPity, "herbGachaPity must exist on profile after RollGacha")
		E2E.assertEq(sess.profile.herbGachaPity.rare, 1, "Natural Common RollGacha must increment herbGachaPity.rare to 1")
		E2E.assertEq(sess.profile.herbGachaPity.legendary, 1, "Natural Common RollGacha must increment herbGachaPity.legendary to 1")
		E2E.assertEq(sess.profile.herbGachaPity.mythical, 1, "Natural Common RollGacha must increment herbGachaPity.mythical to 1")
		-- Verify DataStore round-trip persistence
		sess.profile.herbGachaPity = { rare = 4, legendary = 14, mythical = 55 }
		PDS.savePlayer(lp, true)
		PDS.unloadPlayer(lp)
		PDS.loadPlayer(lp)
		local p2 = PDS.getSession(lp).profile.herbGachaPity
		E2E.assertNotNil(p2, "herbGachaPity must persist across DataStore save/rejoin")
		E2E.assertEq(p2.rare, 4)
		E2E.assertEq(p2.legendary, 14)
		E2E.assertEq(p2.mythical, 55)
	end)

	E2E.test("T1_A5_12", A5, "F28", function()
		MockEnv.reset({ isServer = true, isClient = false, editableMeshMode = "Enabled" })
		local Zoan = MockEnv.requireFresh("server/BeastRigBuilder")
		local S = MockEnv.get()
		for _, fid in ipairs({ "phoenix", "falcon", "blue_dragon" }) do
			local char = S.buildCharacterModel("ZoanTester_" .. fid)
			local ok = Zoan.applyTransformation(char, fid, "Hybrid")
			E2E.assertTrue(ok, "BeastRigBuilder.applyTransformation failed for " .. fid)
		end
		E2E.assertGte(S.editableMeshCalls, 3, "All 3 EditableMesh templates (Horn, WingPlate, DorsalFin) must instantiate (got em=" .. S.editableMeshCalls .. ")")
		E2E.assertGte(S.editableMeshPartCalls, 3, "All 3 MeshPart templates must instantiate (got mp=" .. S.editableMeshPartCalls .. ")")
	end)

	E2E.test("T1_A5_13", A5, "F28", function()
		MockEnv.reset({ isServer = true, isClient = false })
		local Zoan = MockEnv.requireFresh("server/BeastRigBuilder")
		local char = MockEnv.get().buildCharacterModel("ZoanClearTest")
		E2E.assertTrue(Zoan.applyTransformation(char, "phoenix", "FullBeast"))
		E2E.assertNotNil(char:FindFirstChild("TarosBeastOverlay"), "TarosBeastOverlay must attach during Zoan form")
		Zoan.clearTransformation(char)
		E2E.assertNil(char:FindFirstChild("TarosBeastOverlay"), "clearTransformation must remove TarosBeastOverlay")
		E2E.assertEq(char:GetAttribute("BeastForm"), "Base")
		E2E.assertNear(char:GetAttribute("ServerHurtboxRadius"), 2.0, 1e-3)
	end)

	E2E.test("T1_A5_14", A5, "F28", function()
		MockEnv.reset()
		local BAC = MockEnv.requireModule("shared/BossArchetypeConfig")
		local Atlas = MockEnv.requireModule("shared/QuestGiverAtlas")
		local mismatches = {}
		for i = 1, 20 do
			local bacFam = BAC.ISLAND_BOSS_FAMILY[i]
			local atlEntry = Atlas.getByFirstSeaIndex(i)
			local atlFam = atlEntry and atlEntry.ArchetypeDropFamily
			if bacFam ~= atlFam then
				table.insert(mismatches, string.format("#%d(%s!=%s)", i, tostring(bacFam), tostring(atlFam)))
			end
		end
		E2E.assertEq(#mismatches, 0, "BossArchetypeConfig vs QuestGiverAtlas mismatches: " .. table.concat(mismatches, ", "))
	end)

	E2E.test("T1_A5_15", A5, "GUARDRAIL", function()
		MockEnv.reset()
		local LES = MockEnv.requireModule("server/LoadoutExclusivityService")
		local prof = {
			activeHerbId = nil,
			activePathwayId = nil,
			ownedPermHerbs = {},
			herbStorageBag = { weight = 1 },
			masteryArchive = {},
		}
		local rt = { activeHotbarSlot = 1, permFruitSwapCooldownUntil = 0, combatTagUntil = 0, channelLockUntil = 0 }
		E2E.assertTrue(LES.consumePhysicalHerb(prof, rt, "weight"))
		E2E.assertEq(prof.activeHerbId, "weight")
		E2E.assertTrue(LES.eraseSpiritHerb(prof))
		E2E.assertNil(prof.activeHerbId)
		E2E.assertTrue(LES.setActivePathway(prof, rt, "seer_of_fog"))
		E2E.assertEq(prof.activePathwayId, "seer_of_fog")
		E2E.assertTrue(LES.erasePathway(prof))
		E2E.assertNil(prof.activePathwayId)
	end)

	E2E.test("T1_A5_16", A5, "GUARDRAIL", function()
		MockEnv.reset()
		local PR = MockEnv.requireModule("shared/Pathways/PathwayRegistry")
		local PSC = MockEnv.requireModule("shared/PathwaySanctumConfig")
		local RR = MockEnv.requireModule("shared/RaceRegistry")
		E2E.assertEq(#PR.ALL, 30, "PathwayRegistry must have 30 pathways")
		E2E.assertEq(PSC.PATHWAY_REROLL_COST_TAROTS, 150, "Locked override: escalated Pathway reroll Tarot cost = 150")
		E2E.assertEq(PSC.PATHWAY_REROLL_COST_VERITS, 30000, "Locked override: escalated Pathway reroll Verit cost = 30,000 V|")
		E2E.assertNear(RR.TRI_TAG_PAIR_BONUS, 0.03, 1e-4)
		E2E.assertNear(RR.TRI_TAG_DUAL_BONUS, 0.05, 1e-4)
		E2E.assertNear(RR.TRI_TAG_SOVEREIGN_BONUS, 0.08, 1e-4)
	end)
end

-- ============================================================================
-- AREA 6: Social, Codex, Titles, Naval, Prompts, VFX & Guardrails
-- ============================================================================
local function runArea6()
	E2E.test("T1_A6_01", A6, "F01,F02", function()
		local hits = SCAN.keyboardCodeHits or {}
		local detail = if #hits > 0 then (hits[1].file .. ":" .. hits[1].line) else ""
		E2E.assertEq(#hits, 0, "Found invalid .KeyboardCode hits in src/ (first: " .. detail .. ")")
	end)

	E2E.test("T1_A6_02", A6, "F01,F05", function()
		MockEnv.reset({ isServer = true, isClient = false })
		local NVR = MockEnv.requireModule("shared/NavalVesselRegistry")
		local PSB = MockEnv.requireModule("shared/ProceduralShipBuilder")
		local vessel = NVR.get("Ship_FoundryGunboat")
		E2E.assertNotNil(vessel, "NavalVesselRegistry.get('Ship_FoundryGunboat') must exist")
		E2E.assertEq(vessel.id, "Ship_FoundryGunboat", "Must resolve armed Ship_FoundryGunboat (not Dinghy fallback)")
		E2E.assertGte(#(vessel.turrets or {}), 1, "Ship_FoundryGunboat must define >= 1 turret")
		local ship = PSB.buildShipModel(vessel, DT.CFrame.new(0, 0, 0), nil)
		E2E.assertNotNil(ship, "ProceduralShipBuilder.buildShipModel must build Ship_FoundryGunboat without KeyboardCode crash")
		E2E.assertNotNil(ship:FindFirstChild("HelmSeat", true), "Ship missing HelmSeat")
		local firePrompt = ship:FindFirstChild("FireCannonPrompt", true)
		E2E.assertNotNil(firePrompt, "Armed Ship_FoundryGunboat missing FireCannonPrompt")
		E2E.assertEq(firePrompt.KeyboardKeyCode, DT.Enum.KeyCode.F, "FireCannonPrompt must bind KeyboardKeyCode = F")
		local repairPrompt = ship:FindFirstChild("BoatRepairPrompt", true)
		E2E.assertNotNil(repairPrompt, "Ship_FoundryGunboat missing BoatRepairPrompt")
		E2E.assertEq(repairPrompt.KeyboardKeyCode, DT.Enum.KeyCode.G, "BoatRepairPrompt must bind KeyboardKeyCode = G")
		local bbg = ship:FindFirstChild("HullHpBillboard", true)
		E2E.assertNotNil(bbg, "Ship_FoundryGunboat missing HullHpBillboard")
		local viol = MockEnv.scanTreeViolations(bbg)
		E2E.assertEq(#viol.glowingText, 0, "HullHpBillboard must have TextStrokeTransparency == 1")
	end)

	E2E.test("T1_A6_03", A6, "F01,F05", function()
		MockEnv.reset({ isServer = true, isClient = false })
		MockEnv.requireModule("shared/Remotes").getFolder()
		local SCS = MockEnv.requireModule("server/SocialCodexService")
		local parent = MockEnv.getService("Workspace")
		local dummy = SCS.spawnTrainingDummy(parent, DT.Vector3.new(0, 5, 0))
		E2E.assertNotNil(dummy, "spawnTrainingDummy must succeed without KeyboardCode crash")
		local prompt = dummy:FindFirstChildOfClass("ProximityPrompt") or dummy:FindFirstChild("DummyModePrompt", true)
		E2E.assertNotNil(prompt, "SanctuaryDpsDummy missing DummyModePrompt")
		E2E.assertEq(prompt.KeyboardKeyCode, DT.Enum.KeyCode.E)
		local viol = MockEnv.scanTreeViolations(dummy)
		E2E.assertEq(#viol.glowingText, 0, "SanctuaryDpsDummy billboard must have TextStrokeTransparency == 1")
	end)

	E2E.test("T1_A6_04", A6, "F06,GUARDRAIL", function()
		MockEnv.reset()
		local TR = MockEnv.requireModule("shared/TitleRegistry")
		local DCC = MockEnv.requireModule("shared/DiscoveryCodexConfig")
		E2E.assertEq(#TR.LIST, 158, "Locked override: #TitleRegistry.LIST must remain 158")
		local summary = DCC.computeSummary(E2E.makeFullCodexProfile(false))
		E2E.assertEq(summary.totalEntries, 420, "DiscoveryCodexConfig totalEntries must exclude 3 adminOnly titles -> 420")
		E2E.assertEq(summary.totalUnlocked, 420, "Non-admin player owning all public items must reach 420/420")
		E2E.assertNear(summary.overallPct, 100, 0.1, "Non-admin player must reach 100% Codex completion")
	end)

	E2E.test("T1_A6_05", A6, "F06", function()
		MockEnv.reset({ isServer = true, isClient = false })
		local Remotes = MockEnv.requireModule("shared/Remotes")
		Remotes.getFolder()
		local PDS = MockEnv.requireModule("server/PlayerDataService")
		local SCS = MockEnv.requireModule("server/SocialCodexService")
		SCS.init()
		local lp = MockEnv.getService("Players").LocalPlayer
		PDS.loadPlayer(lp)
		local sess = PDS.getSession(lp)
		local full = E2E.makeFullCodexProfile(false)
		for k, v in pairs(full) do sess.profile[k] = v end
		local beforeTarots = sess.profile.tarots
		Remotes.getEvent("SocialCodexAction"):FireServer({ action = "ClaimCodexMilestone", milestoneId = "codex_100" })
		E2E.assertEq(sess.profile.tarots, beforeTarots + 1200, "codex_100 must grant +1,200 Tarots for non-admin player")
		E2E.assertTrue(sess.profile.unlockedTitles["t144"] == true, "codex_100 must unlock Title #144 (t144)")
	end)

	E2E.test("T1_A6_06", A6, "F07", function()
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
		E2E.assertTrue(SCS.damageDummyInRadius(lp, pos, 15, 200, false, false, "M1"))
		E2E.assertTrue(sess.profile.unlockedTitles["t138"] == true, "First hit on #0 DPS Dummy must unlock Title #138 (t138)")
		E2E.assertTrue(SCS.damageDummyInRadius(lp, pos, 15, 10500, true, false, "Burst"))
		E2E.assertTrue(sess.profile.unlockedTitles["t139"] == true, ">= 10,000 combo on #0 DPS Dummy must unlock Title #139 (t139)")
	end)

	E2E.test("T1_A6_07", A6, "F04,GUARDRAIL", function()
		MockEnv.reset({ isServer = false, isClient = true })
		local Vfx = MockEnv.requireModule("client/VfxController")
		local S = MockEnv.get()
		local pos = DT.Vector3.new(0, 5, 0)

		-- ShinmeiErasure (actual F04 bug site: must play HeavyImpact, never GameplayExplosion)
		local h0, s0 = #S.hapticLog, #S.soundLog
		Vfx.handleFeedback({ kind = "ShinmeiErasure", position = pos, radius = 22 })
		E2E.assertTrue(#S.hapticLog > h0, "ShinmeiErasure must emit a HapticEffect")
		E2E.assertEq(S.hapticLog[#S.hapticLog].name, "TarosHaptic_HeavyImpact", "ShinmeiErasure must use HeavyImpact haptic (F04)")
		E2E.assertTrue(#S.soundLog > s0, "ShinmeiErasure must play non-vocal foley sound")

		-- MeleeSwing step 5 Power Bomb shockwave
		local h1, s1 = #S.hapticLog, #S.soundLog
		Vfx.handleFeedback({ kind = "MeleeSwing", position = pos, comboStep = 5, shockwave = true })
		E2E.assertTrue(#S.hapticLog > h1, "MeleeSwing step 5 must emit a HapticEffect")
		E2E.assertTrue(#S.soundLog > s1, "MeleeSwing step 5 must play non-vocal foley sound")

		-- ParryFlash
		local h2, s2 = #S.hapticLog, #S.soundLog
		Vfx.handleFeedback({ kind = "ParryFlash", position = pos })
		E2E.assertTrue(#S.hapticLog > h2, "ParryFlash must emit a HapticEffect")
		E2E.assertTrue(#S.soundLog > s2, "ParryFlash must play non-vocal foley sound")

		-- ImpactBurst
		local h3 = #S.hapticLog
		Vfx.handleFeedback({ kind = "ImpactBurst", position = pos, radius = 12 })
		E2E.assertTrue(#S.hapticLog > h3, "ImpactBurst must emit a HapticEffect")

		local beforeH = #S.hapticLog
		Vfx.playHaptic("HeavyImpact")
		E2E.assertGte(#S.hapticLog, beforeH + 1, "playHaptic('HeavyImpact') must emit a valid HapticEffect")
		for _, h in ipairs(S.hapticLog) do
			E2E.assertNeq(h.name, "TarosHaptic_GameplayExplosion", "Forbidden GameplayExplosion haptic emitted")
		end
		local sfxCount = 0
		for _ in pairs(Vfx.SFX_IDS or {}) do sfxCount += 1 end
		E2E.assertGte(sfxCount, 8, "VfxController must define non-vocal foley SFX_IDS")
	end)

	E2E.test("T1_A6_08", A6, "F05,F02", function()
		local hits = SCAN.textStrokeHits or {}
		local detail = if #hits > 0 then (hits[1].file .. ":" .. hits[1].line .. "=" .. tostring(hits[1].value)) else ""
		E2E.assertEq(#hits, 0, "Found TextStrokeTransparency < 1 in src/ (first: " .. detail .. ")")
	end)

	E2E.test("T1_A6_09", A6, "F05", function()
		MockEnv.reset({ isServer = true, isClient = true })
		MockEnv.requireModule("shared/Remotes").getFolder()
		local NpcRig = MockEnv.requireModule("server/NpcRigBuilder")
		local rig = NpcRig.buildRig({
			name = "TestNpc",
			title = "Quest Master",
			position = DT.Vector3.new(0, 5, 0),
			skinColor = DT.Color3.fromRGB(162, 134, 118),
			torsoColor = DT.Color3.fromRGB(48, 38, 46),
			limbColor = DT.Color3.fromRGB(34, 30, 38),
			accentColor = DT.Color3.fromRGB(180, 150, 90),
			eyeColor = DT.Color3.fromRGB(200, 170, 90),
		})
		local violNpc = MockEnv.scanTreeViolations(rig)
		E2E.assertEq(#violNpc.glowingText, 0, "NpcRigBuilder nameplate must have TextStrokeTransparency == 1")
		local Vfx = MockEnv.requireModule("client/VfxController")
		Vfx.handleFeedback({ kind = "DamageNumber", position = DT.Vector3.new(0, 5, 0), amount = 99, isCrit = false })
		local ws = MockEnv.getService("Workspace")
		local foundDmgLabel = false
		for _, d in ipairs(ws:GetDescendants()) do
			if d.ClassName == "BillboardGui" then
				for _, child in ipairs(d:GetDescendants()) do
					if child.ClassName == "TextLabel" and string.find(tostring(child.Text or ""), "99", 1, true) then
						foundDmgLabel = true
						break
					end
				end
			end
			if foundDmgLabel then break end
		end
		E2E.assertTrue(foundDmgLabel, "VfxController DamageNumber must create a BillboardGui TextLabel displaying '99'")
		local violWs = MockEnv.scanTreeViolations(ws)
		E2E.assertEq(#violWs.glowingText, 0, "VfxController floating damage number must have TextStrokeTransparency == 1")
		local ChatCtrl = MockEnv.requireModule("client/ChatAndOverheadTitleController")
		ChatCtrl.init()
		local lp = MockEnv.getService("Players").LocalPlayer
		lp:SetAttribute("EquippedTitleText", "Tarot Sovereign")
		lp:SetAttribute("EquippedTitleHex", "#C8A858")
		MockEnv.stepTime(0.1)
		E2E.assertNotNil(lp.Character:FindFirstChild("OverheadTitleGui", true), "OverheadTitleGui must mount on player character")
		local violChar = MockEnv.scanTreeViolations(lp.Character)
		E2E.assertEq(#violChar.glowingText, 0, "OverheadTitleGui must have TextStrokeTransparency == 1")
		E2E.assertEq(#MockEnv.get().violations.glowingText, 0, "Zero write-time TextStrokeTransparency < 1 violations (catches transient pool glow)")
	end)

	E2E.test("T1_A6_10", A6, "GUARDRAIL,F01", function()
		MockEnv.reset({ isServer = true, isClient = false })
		local Remotes = MockEnv.requireModule("shared/Remotes")
		Remotes.getFolder()
		local PDS = MockEnv.requireModule("server/PlayerDataService")
		local BS = MockEnv.requireModule("server/BoatService")
		BS.init(PDS.getSession)
		local lp = MockEnv.getService("Players").LocalPlayer
		PDS.loadPlayer(lp)
		local sess = PDS.getSession(lp)
		sess.profile.verits = 5000000
		sess.profile.tarots = 5000
		local okBuy, buyMsg = BS.buyVessel(lp, "Ship_AegisCutter")
		E2E.assertTrue(okBuy, "Buying Sea-1 armed Ship_AegisCutter must succeed: " .. tostring(buyMsg))
		local beforeV = sess.profile.verits
		local okSpawn = BS.spawnOwnedBoat(lp, "Ship_AegisCutter", "north_docks")
		E2E.assertTrue(okSpawn, "Launching owned vessel at dock must succeed")
		E2E.assertEq(sess.profile.verits, beforeV, "Dock vessel launch must cost 0 V|")
		local boats = BS.getActiveBoats()
		E2E.assertGte(#boats, 1, "Active boat must exist")
		local boat = boats[1]
		local helm = boat:FindFirstChild("HelmSeat", true)
		lp.Character:FindFirstChildOfClass("Humanoid").SeatPart = helm
		Remotes.getEvent("NavalAction"):FireServer({ action = "SwitchAmmo", ammoType = "Chain" })
		E2E.assertEq(boat:GetAttribute("AmmoType"), "Chain", "SwitchAmmo must cycle to Chain")
		-- Verify Ship_MirrorGlassDhow PhaseSlip activation
		local yacht = BS.spawnBoat("Ship_MirrorGlassDhow", DT.CFrame.new(9000, -3, 9000), lp)
		lp.Character:FindFirstChildOfClass("Humanoid").SeatPart = yacht:FindFirstChild("HelmSeat", true)
		Remotes.getEvent("NavalAction"):FireServer({ action = "ActivatePhaseSlip" })
		E2E.assertTrue((yacht:GetAttribute("PhaseSlipUntil") or 0) > MockEnv.get().virtualClock, "Hornacis Yacht must activate PhaseSlip")
		MockEnv.advanceClock(10)
		yacht:SetAttribute("HullHp", 100)
		yacht:SetAttribute("LastDamageTick", MockEnv.get().virtualClock - 14)
		Remotes.getEvent("NavalAction"):FireServer({ action = "RepairHull" })
		E2E.assertTrue(yacht:GetAttribute("HullHp") > 100, "Free OOC deck repair must restore hull HP")
		E2E.assertEq(sess.profile.verits, beforeV, "OOC deck repair must cost 0 V|")
	end)

	E2E.test("T1_A6_11", A6, "GUARDRAIL", function()
		MockEnv.reset({ isServer = true, isClient = false })
		local Remotes = MockEnv.requireModule("shared/Remotes")
		Remotes.getFolder()
		local PDS = MockEnv.requireModule("server/PlayerDataService")
		local SCS = MockEnv.requireModule("server/SocialCodexService")
		SCS.init()
		local p1 = MockEnv.getService("Players").LocalPlayer
		local p2 = MockEnv.createPlayer(2011, "OrderMate")
		PDS.loadPlayer(p1)
		PDS.loadPlayer(p2)
		PDS.getSession(p1).profile.verits = 20000
		Remotes.getEvent("SocialCodexAction"):FireServer({ action = "CreateOrder", name = "Tarot Club", colorId = "crimson" })
		E2E.assertEq(PDS.getSession(p1).profile.verits, 15000, "CreateOrder must deduct 5,000 V|")
		Remotes.getEvent("SocialCodexAction"):FireServer({ action = "InviteOrder", targetUserId = p2.UserId })
		MockEnv.setLocalPlayer(p2)
		Remotes.getEvent("SocialCodexAction"):FireServer({ action = "AcceptOrder" })
		E2E.assertTrue(SCS.areOrderMembers(p1, p2), "Accepted member must belong to same Secret Order")
		SCS.grantMercyShield(p2)
		E2E.assertTrue(SCS.hasMercyShield(p2), "Mercy Shield must be active after grantMercyShield")
	end)

	E2E.test("T1_A6_12", A6, "GUARDRAIL", function()
		MockEnv.reset({ isServer = true, isClient = false })
		local Remotes = MockEnv.requireModule("shared/Remotes")
		Remotes.getFolder()
		local Ally = MockEnv.requireModule("server/AllyService")
		Ally.init()
		local p1 = MockEnv.getService("Players").LocalPlayer
		local p2 = MockEnv.createPlayer(2012, "AllyTwo", { position = DT.Vector3.new(20, 5, 0) })
		p1.Character:PivotTo(DT.CFrame.new(0, 5, 0))
		Remotes.getEvent("AllyAction"):FireServer({ action = "Invite", targetUserId = p2.UserId })
		MockEnv.setLocalPlayer(p2)
		Remotes.getEvent("AllyAction"):FireServer({ action = "Accept", targetUserId = p1.UserId })
		E2E.assertTrue(Ally.areAllies(p1, p2), "Mutual accept must establish alliance")
		E2E.assertFalse(Ally.canDamage(p1, p2), "Mutual allies must NOT damage each other")
		-- seer_of_fog + chronos_weaver are mutual duoPathways!
		local duo = Ally.computeDuoResonance(p1, function(p)
			return if p == p1 then "seer_of_fog" else "chronos_weaver"
		end)
		E2E.assertNotNil(duo)
		E2E.assertTrue(duo.totalBonus > 0, "Adjacent mutual allies with duo pathways must receive Duo Resonance")
	end)

	E2E.test("T1_A6_13", A6, "GUARDRAIL", function()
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
		local p2 = MockEnv.createPlayer(2013, "TraderTwo")
		PDS.loadPlayer(p1)
		PDS.loadPlayer(p2)
		-- Position both traders right next to the Safe-Zone Trading Table AFTER loadPlayer's home teleport
		p1.Character:PivotTo(DT.CFrame.new(2, 5, 0))
		p2.Character:PivotTo(DT.CFrame.new(4, 5, 0))
		local s1, s2 = PDS.getSession(p1), PDS.getSession(p2)
		-- kilo (5,000 V|) vs mini (7,500 V|): parity diff 33.3% <= 40%!
		s1.profile.herbStorageBag = { weight = 1 }
		s2.profile.herbStorageBag = { mini = 1 }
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
		for _ = 1, 5 do
			MockEnv.stepTime(1.0)
		end
		E2E.assertEq(s1.profile.herbStorageBag["mini"], 1, "Trader 1 must receive mini fruit atomically")
		E2E.assertEq(s2.profile.herbStorageBag["weight"], 1, "Trader 2 must receive kilo fruit atomically")
		E2E.assertTrue(s1.profile.unlockedTitles["t069"] == true and s2.profile.unlockedTitles["t069"] == true, "Completed trade must unlock Title t069")
	end)

	E2E.test("T1_A6_14", A6, "GUARDRAIL", function()
		MockEnv.reset()
		local AW = MockEnv.requireModule("server/AdminWhitelist")
		local ownerCount = 0
		for uid, flag in pairs(AW.OWNER_USER_IDS or {}) do
			if flag == true then ownerCount += 1 end
			E2E.assertEq(uid, 3696431759, "Only locked Owner 3696431759 allowed in OWNER_USER_IDS")
		end
		E2E.assertEq(ownerCount, 1, "Locked override: OWNER_USER_IDS must contain exactly Owner 3696431759")
		E2E.assertTrue(AW.OWNER_USER_IDS[3696431759] == true, "Locked override: OWNER_USER_IDS[3696431759] must be true")
		E2E.assertTrue(next(AW.LEAD_DEV_USER_IDS or {}) == nil, "Locked override: LEAD_DEV_USER_IDS must default empty")
		E2E.assertTrue(next(AW.ROLE_BY_USER_ID or {}) == nil, "Locked override: ROLE_BY_USER_ID must default empty")
		E2E.assertEq(AW.STUDIO_LOCAL_OWNER_FALLBACK, true, "Locked override: STUDIO_LOCAL_OWNER_FALLBACK must stay true")
	end)

	E2E.test("T1_A6_15", A6, "GUARDRAIL", function()
		E2E.assertGte(COMPILE.totalFiles or 0, 80, "Must compile all src/**/*.luau files")
		local errDetail = ""
		if COMPILE.failures and #COMPILE.failures > 0 then
			errDetail = COMPILE.failures[1].file .. ": " .. COMPILE.failures[1].err
		end
		E2E.assertEq(COMPILE.failedCount, 0, "luau-compile --binary failed on src/: " .. errDetail)
	end)

	E2E.test("T1_A6_16", A6, "GUARDRAIL", function()
		E2E.assertEq(#(SCAN.lightingTechnologyHits or {}), 0, "Zero runtime Lighting.Technology writes allowed")
		E2E.assertEq(#(SCAN.basePartForbiddenMatHits or {}), 0, "Zero Rock/Mud/Ground/Water on BasePart allowed")
		E2E.assertEq(#(SCAN.color3FromHexSharedHits or {}), 0, "Zero Color3.fromHex in shared leaf modules allowed")
		E2E.assertEq(#(SCAN.numericSingletonUnionHits or {}), 0, "Zero numeric singleton union types allowed")
		E2E.assertEq(#(SCAN.carrotsCurrencyHits or {}), 0, "Zero 'Carrots' currency strings outside legacy migration")
		E2E.assertEq(#(SCAN.slashCommandHits or {}), 0, "Zero '/' chat commands for normal players")
		E2E.assertEq(#(SCAN.microchipRaidHits or {}), 0, "Zero Microchip Raids allowed")
	end)
end

-- ============================================================================
-- AREA 7: Responsive UI/UX (T01–T19) & 2026 Engine Modernization
-- ============================================================================
local function runArea7()
	E2E.test("T1_A7_01", A7, "F08,F13,F14", function()
		local ctx = E2E.bootClientHud({ device = "mobile" })
		E2E.assertNotNil(ctx.tarosHud, "TarosHud missing")
		E2E.assertEq(ctx.tarosHud.ScreenInsets, DT.Enum.ScreenInsets.DeviceSafeInsets, "TarosHud must use DeviceSafeInsets")
		E2E.assertNotNil(ctx.navalHud, "NavalHelmHud missing")
		E2E.assertEq(ctx.navalHud.ScreenInsets, DT.Enum.ScreenInsets.DeviceSafeInsets, "NavalHelmHud must use DeviceSafeInsets")
		MockEnv.requireModule("shared/Remotes").getEvent("TitleUnlocked"):FireClient(ctx.player, { id = "t001", number = 1, name = "Novice", hex = "#C8A858" })
		local bannerGui = ctx.playerGui:FindFirstChild("TarosTitleBannerGui")
		E2E.assertNotNil(bannerGui, "TarosTitleBannerGui missing after TitleUnlocked")
		E2E.assertEq(bannerGui.ScreenInsets, DT.Enum.ScreenInsets.DeviceSafeInsets, "TarosTitleBannerGui must use DeviceSafeInsets")
	end)

	E2E.test("T1_A7_02", A7, "F08,F09,F15", function()
		local ctx = E2E.bootClientHud({ device = "mobile", width = 800, height = 360 })
		local safe = MockEnv.computeLayout(ctx.tarosHud)
		E2E.assertEq(safe.w, 712, "800x360 DeviceSafeInsets width must be 712")
		E2E.assertEq(safe.h, 324, "800x360 DeviceSafeInsets height must be 324")
		local w = E2E.findTarosHudWidgets(ctx.tarosHud)
		E2E.assertNotNil(w.bottomCenter, "bottomCenter missing")
		E2E.assertNotNil(w.skillStackFrame, "skillStackFrame missing")
		E2E.assertNotNil(w.mobileCluster, "mobileCluster missing")
		E2E.assertEq(#(w.hotbarSlots or {}), 4, "Clean 4-Slot Hotbar must have exactly 4 slots")
		local rects = {
			{ name = "bottomCenter", r = MockEnv.getGuiRect(w.bottomCenter), vis = E2E.isEffectivelyVisible(w.bottomCenter) },
			{ name = "skillStackFrame", r = MockEnv.getGuiRect(w.skillStackFrame), vis = E2E.isEffectivelyVisible(w.skillStackFrame) },
			{ name = "mobileCluster", r = MockEnv.getGuiRect(w.mobileCluster), vis = E2E.isEffectivelyVisible(w.mobileCluster) },
			{ name = "Thumbstick", r = E2E.getMobileThumbstickRect(safe), vis = true },
		}
		for i = 1, #rects do
			for j = i + 1, #rects do
				if rects[i].vis and rects[j].vis then
					local ov, area = MockEnv.rectsOverlap(rects[i].r, rects[j].r)
					E2E.assertFalse(ov, string.format("800x360 HUD collision: %s vs %s (area=%.0fpx²)", rects[i].name, rects[j].name, area))
				end
			end
		end
		E2E.assertTrue(MANIFEST["tests/sandbox/w6_ui_ux_audit.luau"] == true, "F15: roblox/tests/sandbox/w6_ui_ux_audit.luau must exist")
		for _, c in ipairs(E2E.collectInteractiveControls(ctx.tarosHud)) do
			E2E.assertGte(c.minDim, 44, "800x360 mobile HUD interactive control < 44px: " .. c.name .. " (" .. c.text .. ")")
		end
	end)

	E2E.test("T1_A7_03", A7, "F09,GUARDRAIL", function()
		local ctx = E2E.bootClientHud({ device = "mobile", width = 800, height = 360 })
		local w = E2E.findTarosHudWidgets(ctx.tarosHud)
		E2E.assertNotNil(w.mobileBeastBtn, "mobileBeastBtn must remain intact inside mobileCluster")
		E2E.assertTrue(E2E.isEffectivelyVisible(w.mobileBeastBtn), "mobileBeastBtn must be visible when Zoan fruit equipped on Mobile")
		local sz = w.mobileBeastBtn.AbsoluteSize
		E2E.assertGte(math.min(sz.X, sz.Y), 44, "mobileBeastBtn must be >= 44x44px")
		MockEnv.clearRemoteLogs()
		MockEnv.clickButton(w.mobileBeastBtn)
		local logs = MockEnv.getRemoteLogs("FeatureAction", "C2S")
		local sawZoan = false
		for _, r in ipairs(logs) do
			if r.args[1] and r.args[1].action == "ToggleBeastForm" then sawZoan = true end
		end
		E2E.assertTrue(sawZoan, "Clicking mobileBeastBtn must fire FeatureAction ToggleBeastForm")
	end)

	E2E.test("T1_A7_04", A7, "F09", function()
		local ctx = E2E.bootClientFull({ device = "desktop", width = 1920, height = 1080 })
		local w = E2E.findTarosHudWidgets(ctx.tarosHud)
		E2E.assertNotNil(w.desktopZoanBtn, "Desktop Zoan toggle pill must exist when Zoan fruit equipped on Desktop")
		E2E.assertTrue(E2E.isEffectivelyVisible(w.desktopZoanBtn), "Desktop Zoan pill must be visible on Desktop with Zoan fruit")
		E2E.assertGte(math.min(w.desktopZoanBtn.AbsoluteSize.X, w.desktopZoanBtn.AbsoluteSize.Y), 44, "Desktop Zoan pill must be >= 44px")
		MockEnv.clearRemoteLogs()
		MockEnv.pressKey(DT.Enum.KeyCode.Y)
		MockEnv.releaseKey(DT.Enum.KeyCode.Y)
		local sawY = false
		for _, r in ipairs(MockEnv.getRemoteLogs("FeatureAction", "C2S")) do
			if r.args[1] and r.args[1].action == "ToggleBeastForm" then sawY = true end
		end
		E2E.assertTrue(sawY, "Pressing Desktop [Y] keybind must fire FeatureAction ToggleBeastForm")
	end)

	E2E.test("T1_A7_05", A7, "F10", function()
		local ctx = E2E.bootClientHud({ device = "mobile", width = 800, height = 360 })
		local safe = MockEnv.computeLayout(ctx.tarosHud)
		local w = E2E.findTarosHudWidgets(ctx.tarosHud)
		E2E.assertNotNil(w.menuToggleBtn, "menuToggleBtn missing")
		E2E.assertGte(math.min(w.menuToggleBtn.AbsoluteSize.X, w.menuToggleBtn.AbsoluteSize.Y), 44, "menuToggleBtn must be >= 44px")
		MockEnv.clickButton(w.menuToggleBtn)
		MockEnv.computeLayout(ctx.tarosHud)
		E2E.assertNotNil(w.menuDrawer, "menuDrawer missing")
		E2E.assertTrue(E2E.isEffectivelyVisible(w.menuDrawer), "menuDrawer should open on menuToggleBtn click")
		local ov, area = MockEnv.rectsOverlap(MockEnv.getGuiRect(w.menuDrawer), E2E.getMobileThumbstickRect(safe))
		E2E.assertFalse(ov, string.format("menuDrawer overlaps bottom-left virtual thumbstick by %.0fpx²", area))
		local drawerCtrls = E2E.collectInteractiveControls(w.menuDrawer)
		for _, c in ipairs(drawerCtrls) do
			E2E.assertGte(c.minDim, 44, "menuDrawer cell < 44px: " .. c.text)
		end
	end)

	E2E.test("T1_A7_06", A7, "F03,F14", function()
		local ctx = E2E.bootClientHud({ device = "mobile" })
		local SocialUI = MockEnv.requireModule("client/SocialAndCodexUI")
		local DCC = MockEnv.requireModule("shared/DiscoveryCodexConfig")
		SocialUI.updateSync({
			codex = DCC.computeSummary(ctx.state.profile),
			claimedMilestones = {},
			mercyRemainingSec = 0,
			dummyMode = "Unarmored",
		})
		ctx.HudAndMenus.openModal("Codex")
		E2E.assertTrue(ctx.HudAndMenus.isModalOpen(), "Codex modal must open")
		local w = E2E.findTarosHudWidgets(ctx.tarosHud)
		local fruitsTab = E2E.findButtonByText(w.modalFrame, "Herbs", true)
		E2E.assertNotNil(fruitsTab, "Codex Herbs category tab button missing")
		MockEnv.clickButton(fruitsTab)
		E2E.assertTrue(ctx.HudAndMenus.isModalOpen(), "Clicking Codex tab MUST keep modal open (not toggle-close!)")
		-- Verify unlocked/locked entries actually rendered for the selected tab
		local w2 = E2E.findTarosHudWidgets(ctx.tarosHud)
		local entryRows = 0
		for _, d in ipairs((w2.activeScroller or w2.modalFrame):GetDescendants()) do
			if d.ClassName == "TextLabel" then
				local txt = string.upper(tostring(d.Text or ""))
				if txt:find("PHOENIX", 1, true) or txt:find("LOCKED", 1, true) or txt:find("UNLOCKED", 1, true) or txt:find("✓", 1, true) then
					entryRows += 1
				end
			end
		end
		E2E.assertGte(entryRows, 3, "Codex tab must render actual unlocked/locked entry checklist rows")
	end)

	E2E.test("T1_A7_07", A7, "F11", function()
		local ctx = E2E.bootClientHud({ device = "mobile" })
		ctx.HudAndMenus.openModal("Titles")
		local w = E2E.findTarosHudWidgets(ctx.tarosHud)
		local headerTxt = (w.modalTitle and w.modalTitle.Text or "") .. " " .. (w.modalSub and w.modalSub.Text or "")
		E2E.assertContains(headerTxt, "158", "Titles modal header must display dynamic #TitleRegistry.LIST (156)")
		E2E.assertNotContains(headerTxt, "105", "Titles modal must NOT contain stale '105+' copy")
		for _, c in ipairs(E2E.collectInteractiveControls(w.modalFrame)) do
			E2E.assertGte(c.minDim, 44, "Titles modal button < 44px: " .. c.text)
		end
	end)

	E2E.test("T1_A7_08", A7, "F11", function()
		local ctx = E2E.bootClientHud({ device = "mobile" })
		ctx.HudAndMenus.openModal("Items")
		local w = E2E.findTarosHudWidgets(ctx.tarosHud)
		local seenTabs = {}
		local subTabCount = 0
		for _, kw in ipairs({ "All", "Weapon", "Fruit", "Accessor", "Gear", "Material", "Alchemy", "Utility", "Wardrobe", "Relic", "Elixir", "Consumable", "Reagent", "Special" }) do
			local btn = E2E.findButtonByText(w.modalFrame, kw, true)
			if btn and not seenTabs[btn] then
				seenTabs[btn] = true
				subTabCount += 1
			end
		end
		E2E.assertGte(subTabCount, 4, "Items/Bag modal must provide at least 4 distinct category sub-tabs")
		local Tooltip = MockEnv.requireModule("client/ItemTooltipComponent")
		local card = Tooltip.createCard(MockEnv.getEnv().Instance.new("Frame"), {
			id = "acc_amon_monocle",
			name = "Amon's Crystal Monocle",
			rarity = "Legendary",
			desc = "Boosts Instinct dodges and cooldown recovery.",
			stats = { bonusInstinctDodges = 2, cdr = 0.08 },
		})
		for _, d in ipairs(card:GetDescendants()) do
			if d.ClassName == "TextLabel" then
				E2E.assertGte(d.TextSize, 11, "ItemTooltipComponent TextSize must be >= 11 (got " .. tostring(d.TextSize) .. ")")
			end
		end
		local viol = MockEnv.scanTreeViolations(card)
		E2E.assertEq(#viol.glowingText, 0, "ItemTooltipComponent must have 0 glowing text")
		E2E.assertEq(#viol.nonBorderStroke, 0, "ItemTooltipComponent must use ApplyStrokeMode.Border")
		E2E.assertEq(#viol.uiRgbOver217, 0, "ItemTooltipComponent must stay RGB <= 217")
	end)

	E2E.test("T1_A7_09", A7, "F11", function()
		local ctx = E2E.bootClientHud({ device = "mobile" })
		ctx.HudAndMenus.openModal("Titles")
		local w = E2E.findTarosHudWidgets(ctx.tarosHud)
		E2E.assertNotNil(w.activeScroller, "Titles ScrollingFrame missing")
		w.activeScroller.CanvasPosition = DT.Vector2.new(0, 240)
		ctx.HudAndMenus.updateState(ctx.state)
		local w2 = E2E.findTarosHudWidgets(ctx.tarosHud)
		E2E.assertNotNil(w2.activeScroller, "Titles ScrollingFrame missing after StateSync")
		E2E.assertNear(w2.activeScroller.CanvasPosition.Y, 240, 1.0, "StateSync must preserve ScrollingFrame CanvasPosition")
	end)

	E2E.test("T1_A7_10", A7, "F11", function()
		local ctx = E2E.bootClientHud({ device = "mobile", width = 800, height = 360 })
		ctx.HudAndMenus.openModal("RaceAndArtifacts")
		MockEnv.computeLayout(ctx.tarosHud)
		local w = E2E.findTarosHudWidgets(ctx.tarosHud)
		E2E.assertNotNil(w.modalFrame, "RaceAndArtifacts modalFrame missing")
		local contentRect = MockEnv.getGuiRect(w.activeScroller or w.modalContent or w.modalFrame)
		local ctrls = E2E.collectInteractiveControls(w.activeScroller or w.modalFrame)
		for _, c in ipairs(ctrls) do
			E2E.assertLte(
				c.rect.x + c.rect.w,
				contentRect.x + contentRect.w + 2,
				"RaceAndArtifacts button clips right edge of modalContent: " .. c.text
			)
			E2E.assertGte(c.minDim, 44, "RaceAndArtifacts button < 44px: " .. c.text)
		end
	end)

	E2E.test("T1_A7_11", A7, "F12", function()
		local ctx = E2E.bootClientHud({ device = "mobile" })
		ctx.HudAndMenus.openModal("Settings")
		local w = E2E.findTarosHudWidgets(ctx.tarosHud)
		local scaleBtn = E2E.findButtonByText(w.modalFrame, "115%", true)
			or E2E.findButtonByText(w.modalFrame, "125%", true)
			or E2E.findButtonByText(w.modalFrame, "1.15", true)
			or E2E.findButtonByText(w.modalFrame, "1.25", true)
			or E2E.findButtonByText(w.modalFrame, "110%", true)
			or E2E.findButtonByText(w.modalFrame, "SCALE", true)
			or E2E.findButtonByText(w.modalFrame, "+", true)
		E2E.assertNotNil(scaleBtn, "Settings modal must offer UI Scale control")
		MockEnv.clickButton(scaleBtn)
		MockEnv.flushDefer()
		local attrScale = ctx.player:GetAttribute("UiScale")
		E2E.assertNotNil(attrScale, "Settings UiScale must propagate via LocalPlayer:SetAttribute('UiScale', ...)")
		MockEnv.requireModule("shared/Remotes").getEvent("TitleUnlocked"):FireClient(ctx.player, { id = "t001", number = 1, name = "Novice", hex = "#C8A858" })
		local bannerGui = ctx.playerGui:FindFirstChild("TarosTitleBannerGui")
		local navalScale = ctx.navalHud and ctx.navalHud:FindFirstChildWhichIsA("UIScale", true)
		local bannerScale = bannerGui and bannerGui:FindFirstChildWhichIsA("UIScale", true)
		E2E.assertNotNil(navalScale, "NavalHelmHud must have UIScale synced to UiScale")
		E2E.assertNotNil(bannerScale, "TarosTitleBannerGui must have UIScale synced to UiScale")
		E2E.assertNear(navalScale.Scale, attrScale, 0.01)
		E2E.assertNear(bannerScale.Scale, attrScale, 0.01)
	end)

	E2E.test("T1_A7_12", A7, "F13", function()
		local ctx = E2E.bootClientHud({ device = "mobile", width = 800, height = 360 })
		-- Spawn & seat player in Hornacis Yacht
		local NVR = MockEnv.requireModule("shared/NavalVesselRegistry")
		local PSB = MockEnv.requireModule("shared/ProceduralShipBuilder")
		local boat = PSB.buildShipModel(NVR.get("Ship_MirrorGlassDhow"), DT.CFrame.identity, ctx.player)
		boat.Parent = MockEnv.getService("Workspace")
		local helm = boat:FindFirstChild("HelmSeat", true)
		ctx.player.Character:FindFirstChildOfClass("Humanoid").SeatPart = helm
		MockEnv.stepTime(0.05)
		MockEnv.computeLayout(ctx.tarosHud)
		MockEnv.computeLayout(ctx.navalHud)
		local helmPanel = ctx.navalHud:FindFirstChild("HelmPanel", true)
		E2E.assertNotNil(helmPanel, "NavalHelmHud.HelmPanel missing")
		E2E.assertTrue(E2E.isEffectivelyVisible(helmPanel), "HelmPanel must become visible when seated")
		local w = E2E.findTarosHudWidgets(ctx.tarosHud)
		E2E.assertFalse(E2E.isEffectivelyVisible(w.skillStackFrame), "skillStackFrame must hide while seated on mobile")
		local ov = MockEnv.rectsOverlap(MockEnv.getGuiRect(helmPanel), MockEnv.getGuiRect(w.mobileCluster))
		E2E.assertFalse(ov, "Seated HelmPanel must have 0px overlap with mobileCluster on 800x360")
		for _, btnName in ipairs({ "RepairBtn", "SlipBtn" }) do
			local b = helmPanel:FindFirstChild(btnName, true)
			E2E.assertNotNil(b, "HelmPanel missing " .. btnName)
			E2E.assertTrue(E2E.isEffectivelyVisible(b), btnName .. " must be visible on Ship_MirrorGlassDhow")
			E2E.assertGte(math.min(b.AbsoluteSize.X, b.AbsoluteSize.Y), 44, btnName .. " must be >= 44px")
		end
		-- Verify [Z] NavalPhaseSlip InputAction fires ActivatePhaseSlip
		local navalCtx = ctx.playerGui:FindFirstChild("NavalHelmInputContext")
		E2E.assertNotNil(navalCtx, "NavalHelmInputContext missing")
		E2E.assertNotNil(navalCtx:FindFirstChild("NavalPhaseSlip"), "NavalHelmInputContext missing NavalPhaseSlip [Z] InputAction")
		MockEnv.clearRemoteLogs()
		MockEnv.pressKey(DT.Enum.KeyCode.Z)
		MockEnv.releaseKey(DT.Enum.KeyCode.Z)
		local sawSlip = false
		for _, r in ipairs(MockEnv.getRemoteLogs("NavalAction", "C2S")) do
			if r.args[1] and r.args[1].action == "ActivatePhaseSlip" then sawSlip = true end
		end
		E2E.assertTrue(sawSlip, "Pressing [Z] while seated must fire NavalAction ActivatePhaseSlip")
		-- Also seat in armed Ship_FoundryGunboat to verify FireBtn, AmmoBtn & RepairBtn are visible and >= 44px
		local gunboat = PSB.buildShipModel(NVR.get("Ship_FoundryGunboat"), DT.CFrame.new(50, 0, 0), ctx.player)
		gunboat.Parent = MockEnv.getService("Workspace")
		ctx.player.Character:FindFirstChildOfClass("Humanoid").SeatPart = gunboat:FindFirstChild("HelmSeat", true)
		MockEnv.stepTime(0.05)
		MockEnv.computeLayout(ctx.navalHud)
		for _, btnName in ipairs({ "FireBtn", "AmmoBtn", "RepairBtn" }) do
			local b = helmPanel:FindFirstChild(btnName, true)
			E2E.assertNotNil(b, "HelmPanel missing " .. btnName)
			E2E.assertTrue(E2E.isEffectivelyVisible(b), btnName .. " must be visible on armed Ship_FoundryGunboat")
			E2E.assertGte(math.min(b.AbsoluteSize.X, b.AbsoluteSize.Y), 44, btnName .. " must be >= 44px")
		end
	end)

	E2E.test("T1_A7_13", A7, "F14", function()
		local ctx = E2E.bootClientFull({ device = "mobile", width = 800, height = 360 })
		local Remotes = MockEnv.requireModule("shared/Remotes")
		local SocialUI = MockEnv.requireModule("client/SocialAndCodexUI")
		local DCC = MockEnv.requireModule("shared/DiscoveryCodexConfig")
		SocialUI.updateSync({ codex = DCC.computeSummary(ctx.state.profile), claimedMilestones = {}, mercyRemainingSec = 0, dummyMode = "Unarmored" })
		ctx.HudAndMenus.openModal("SecretOrder")
		-- Simulate live SocialCodexSync arriving while SecretOrder modal is open
		local syncEv = Remotes.getEvent("SocialCodexSync")
		syncEv:FireClient(ctx.player, {
			order = { id = "ord_1", name = "Crimson Tarot", colorId = "crimson", memberCount = 2, maxMembers = 30, totalAura = 5000, members = {} },
			codex = DCC.computeSummary(ctx.state.profile),
			claimedMilestones = {},
			mercyRemainingSec = 0,
			dummyMode = "Unarmored",
		})
		MockEnv.flushDefer()
		local w = E2E.findTarosHudWidgets(ctx.tarosHud)
		local foundOrder = false
		for _, d in ipairs(w.modalFrame:GetDescendants()) do
			if d.ClassName == "TextLabel" and string.find(tostring(d.Text or ""), "Crimson Tarot", 1, true) then
				foundOrder = true
				break
			end
		end
		E2E.assertTrue(foundOrder, "SocialCodexSync must live-refresh open SecretOrder modal")
		-- Verify TarosTitleBannerGui width <= 65% of safe viewport width on 712x324
		Remotes.getEvent("TitleUnlocked"):FireClient(ctx.player, { id = "t144", number = 144, name = "Omniscient Codex Archivist", hex = "#C8A858" })
		local bannerGui = ctx.playerGui:FindFirstChild("TarosTitleBannerGui")
		E2E.assertNotNil(bannerGui, "TarosTitleBannerGui missing")
		local safe = MockEnv.computeLayout(bannerGui)
		for _, c in ipairs(bannerGui:GetChildren()) do
			if c:IsA("GuiObject") and c.Visible ~= false then
				E2E.assertLte(c.AbsoluteSize.X, safe.w * 0.65 + 2, "TarosTitleBannerGui width must be <= 65% of safe width")
			end
		end
	end)

	E2E.test("T1_A7_14", A7, "F27", function()
		local ctx = E2E.bootClientHud({ device = "mobile", width = 800, height = 360 })
		local w = E2E.findTarosHudWidgets(ctx.tarosHud)
		E2E.assertTrue(E2E.isEffectivelyVisible(w.mobileCluster), "mobileCluster must be visible when PreferredInput == Touch")
		-- Dynamically switch PreferredInput to KeyboardAndMouse
		MockEnv.setViewport(1920, 1080, nil, DT.Enum.PreferredInput.KeyboardAndMouse, false)
		MockEnv.flushDefer()
		E2E.assertFalse(E2E.isEffectivelyVisible(w.mobileCluster), "mobileCluster must hide when PreferredInput switches to KeyboardAndMouse")
	end)

	E2E.test("T1_A7_15", A7, "F27", function()
		MockEnv.reset({ isServer = false, isClient = true, styleEngineAvailable = true })
		local Style = MockEnv.requireModule("client/TarosStyleSheet")
		local envInst = MockEnv.getEnv().Instance
		local sg = envInst.new("ScreenGui")
		local sentinelFrame = envInst.new("Frame", sg)
		local sentinelColor = DT.Color3.fromRGB(111, 122, 133)
		sentinelFrame.BackgroundColor3 = sentinelColor
		local stroke = envInst.new("UIStroke", sentinelFrame)
		stroke.ApplyStrokeMode = DT.Enum.ApplyStrokeMode.Border
		stroke.Color = sentinelColor
		local titleLabel = envInst.new("TextLabel", sentinelFrame)
		titleLabel.TextStrokeTransparency = 1
		local titleSentinel = DT.Color3.fromRGB(140, 130, 120)
		titleLabel.TextColor3 = titleSentinel
		Style.attach(sg, { modalFrame = sentinelFrame, modalTitle = titleLabel })
		Style.applyTheme("HighContrastPvP")
		E2E.assertEq(Style.getTheme(), "HighContrastPvP")
		local cs = MockEnv.getService("CollectionService")
		E2E.assertTrue(cs:HasTag(sentinelFrame, "TarosSurface"), "TarosStyleSheet must tag modalFrame with TarosSurface")
		-- When styleEngineAvailable == true, applyFallbackColors must NOT clobber inline colors
		E2E.assertTrue(
			sentinelFrame.BackgroundColor3 == sentinelColor,
			"TarosStyleSheet must gate applyFallbackColors behind `not styleEngineAvailable` (modalFrame clobbered)"
		)
		E2E.assertTrue(
			titleLabel.TextColor3 == titleSentinel,
			"TarosStyleSheet must gate applyFallbackColors behind `not styleEngineAvailable` (modalTitle clobbered)"
		)
		local derive = sg:FindFirstChild("ActiveThemeDerive", true)
		E2E.assertNotNil(derive, "ActiveThemeDerive StyleDerive missing")
		E2E.assertNotNil(derive.StyleSheet, "ActiveThemeDerive.StyleSheet must point to active theme StyleSheet")
		local limit = 217 / 255 + 1e-3
		for tName, toks in pairs(Style.THEMES or {}) do
			for k, col in pairs(toks) do
				if DT.typeof(col) == "Color3" then
					E2E.assertLte(math.max(col.R, col.G, col.B), limit, "TarosStyleSheet.THEMES." .. tName .. "." .. k .. " exceeds RGB 217")
				end
			end
		end
	end)

	E2E.test("T1_A7_16", A7, "F27", function()
		MockEnv.reset({ isServer = true, isClient = true })
		MockEnv.requireModule("shared/Remotes").getFolder()
		MockEnv.setViewport(1920, 1080, nil, DT.Enum.PreferredInput.KeyboardAndMouse, false)
		MockEnv.setRunContext(false, true, true)
		MockEnv.runScript("client/Main")
		MockEnv.flushDefer()
		local pGui = MockEnv.getService("Players").LocalPlayer.PlayerGui
		local ctxNames = {}
		for _, d in ipairs(pGui:GetDescendants()) do
			if d.ClassName == "InputContext" then
				ctxNames[d.Name] = true
				E2E.assertNil(d:FindFirstAncestorOfClass("InputContext"), "Nested InputContext found: " .. d.Name)
			end
		end
		for _, reqName in ipairs({ "CoreHudInputContext", "CoreCombatInputContext", "NavalHelmInputContext", "MenuInputContext" }) do
			E2E.assertTrue(ctxNames[reqName] == true, "Missing flat sibling InputContext under PlayerGui: " .. reqName)
		end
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
