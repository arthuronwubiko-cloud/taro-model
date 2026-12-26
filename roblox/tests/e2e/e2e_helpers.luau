--!nonstrict
-- Shared Opaque-Box E2E Test Runner, Assertions, Fixtures & Hybrid UI Locators

local rootEnv = getfenv(0)
local MockEnv = rootEnv.MockEnv
local DT = MockEnv.getDatatypes()
local nativePrint = print

local E2E = {}

local suiteState = {
	tier = 0,
	name = "",
	total = 0,
	passed = 0,
	failed = 0,
	areaOrder = {},
	areas = {},
	features = {},
}

function E2E.resetSuite(tierNum, tierName)
	suiteState = {
		tier = tierNum,
		name = tierName or ("Tier " .. tostring(tierNum)),
		total = 0,
		passed = 0,
		failed = 0,
		areaOrder = {},
		areas = {},
		features = {},
	}
end

local function recordArea(area)
	if not suiteState.areas[area] then
		suiteState.areas[area] = { total = 0, passed = 0, failed = 0 }
		table.insert(suiteState.areaOrder, area)
	end
	return suiteState.areas[area]
end

local function recordFeatures(featureTag)
	if type(featureTag) ~= "string" then return end
	for tok in featureTag:gmatch("[^,%s/+]+") do
		suiteState.features[tok] = true
	end
end

local function cleanErrorMessage(rawErr)
	local s = tostring(rawErr or "unknown error")
	-- Strip noisy leading chunk path if present, keep first diagnostic line
	local firstLine = s:match("^([^\n]+)") or s
	firstLine = firstLine:gsub("^[^:]+:%d+:%s*", "")
	if #firstLine > 240 then
		firstLine = firstLine:sub(1, 237) .. "..."
	end
	return firstLine
end

function E2E.test(id, area, featureTag, fn)
	suiteState.total += 1
	local aRec = recordArea(area)
	aRec.total += 1
	recordFeatures(featureTag)

	local ok, err = xpcall(fn, function(e)
		return tostring(e)
	end)

	if ok then
		suiteState.passed += 1
		aRec.passed += 1
		if rootEnv.__E2E_VERBOSE then
			nativePrint(string.format("E2E_TEST_PASS: %s | %s | %s", id, area, featureTag))
		end
	else
		suiteState.failed += 1
		aRec.failed += 1
		nativePrint(
			string.format(
				"E2E_TEST_FAIL: %s | %s | %s | %s",
				id,
				area,
				featureTag,
				cleanErrorMessage(err)
			)
		)
	end
end

function E2E.finish()
	for i = 1, #suiteState.areaOrder do
		local aName = suiteState.areaOrder[i]
		local rec = suiteState.areas[aName]
		nativePrint(
			string.format(
				"E2E_AREA_SUMMARY: tier=%d area=%s total=%d passed=%d failed=%d",
				suiteState.tier,
				aName,
				rec.total,
				rec.passed,
				rec.failed
			)
		)
	end

	local fList = {}
	for k in pairs(suiteState.features) do
		table.insert(fList, k)
	end
	table.sort(fList)
	nativePrint("E2E_FEATURES_COVERED: " .. table.concat(fList, ", "))
	nativePrint(
		string.format(
			"E2E_TIER_SUMMARY: tier=%d total=%d passed=%d failed=%d",
			suiteState.tier,
			suiteState.total,
			suiteState.passed,
			suiteState.failed
		)
	)
end

-- ============================================================================
-- Assertion Library (NEVER swallows failures!)
-- ============================================================================
function E2E.fail(msg)
	error(tostring(msg or "assertion failed"), 2)
end

function E2E.assertTrue(cond, msg)
	if not cond then
		error(tostring(msg or "expected truthy value, got " .. tostring(cond)), 2)
	end
end

function E2E.assertFalse(cond, msg)
	if cond then
		error(tostring(msg or "expected falsy value, got " .. tostring(cond)), 2)
	end
end

function E2E.assertEq(actual, expected, msg)
	if actual ~= expected then
		local prefix = if msg then (tostring(msg) .. " — ") else ""
		error(
			string.format("%sexpected %s, got %s", prefix, tostring(expected), tostring(actual)),
			2
		)
	end
end

function E2E.assertNeq(actual, unexpected, msg)
	if actual == unexpected then
		local prefix = if msg then (tostring(msg) .. " — ") else ""
		error(string.format("%sdid not expect %s", prefix, tostring(unexpected)), 2)
	end
end

function E2E.assertNear(actual, expected, tol, msg)
	tol = tol or 1e-3
	if type(actual) ~= "number" or math.abs(actual - expected) > tol then
		local prefix = if msg then (tostring(msg) .. " — ") else ""
		error(
			string.format(
				"%sexpected %s ± %s, got %s",
				prefix,
				tostring(expected),
				tostring(tol),
				tostring(actual)
			),
			2
		)
	end
end

function E2E.assertGte(actual, minVal, msg)
	if type(actual) ~= "number" or actual < minVal then
		local prefix = if msg then (tostring(msg) .. " — ") else ""
		error(
			string.format("%sexpected >= %s, got %s", prefix, tostring(minVal), tostring(actual)),
			2
		)
	end
end

function E2E.assertLte(actual, maxVal, msg)
	if type(actual) ~= "number" or actual > maxVal then
		local prefix = if msg then (tostring(msg) .. " — ") else ""
		error(
			string.format("%sexpected <= %s, got %s", prefix, tostring(maxVal), tostring(actual)),
			2
		)
	end
end

function E2E.assertNil(val, msg)
	if val ~= nil then
		local prefix = if msg then (tostring(msg) .. " — ") else ""
		error(string.format("%sexpected nil, got %s", prefix, tostring(val)), 2)
	end
end

function E2E.assertNotNil(val, msg)
	if val == nil then
		error(tostring(msg or "expected non-nil value, got nil"), 2)
	end
end

function E2E.assertContains(haystack, needle, msg)
	local s = tostring(haystack or "")
	if not string.find(s, tostring(needle), 1, true) then
		local prefix = if msg then (tostring(msg) .. " — ") else ""
		error(
			string.format("%sexpected %q to contain %q", prefix, s:sub(1, 140), tostring(needle)),
			2
		)
	end
end

function E2E.assertNotContains(haystack, needle, msg)
	local s = tostring(haystack or "")
	if string.find(s, tostring(needle), 1, true) then
		local prefix = if msg then (tostring(msg) .. " — ") else ""
		error(
			string.format("%sdid not expect %q to contain %q", prefix, s:sub(1, 140), tostring(needle)),
			2
		)
	end
end

function E2E.assertThrows(fn, expectedSubstr, msg)
	local ok, err = pcall(fn)
	if ok then
		error(tostring(msg or "expected function to throw an error, but it succeeded"), 2)
	end
	if expectedSubstr then
		local errStr = tostring(err)
		if not string.find(errStr, expectedSubstr, 1, true) then
			error(
				string.format(
					"%s — expected error containing %q, got %q",
					tostring(msg or "assertThrows"),
					expectedSubstr,
					errStr
				),
				2
			)
		end
	end
	return tostring(err)
end

-- ============================================================================
-- Fixture & Profile Builders
-- ============================================================================
function E2E.makeFullCodexProfile(includeAdminTitles)
	local Islands = MockEnv.requireModule("shared/Islands")
	local DevilFruitRegistry = MockEnv.requireModule("shared/Fruits/DevilFruitRegistry")
	local PathwayRegistry = MockEnv.requireModule("shared/Pathways/PathwayRegistry")
	local NavalVesselRegistry = MockEnv.requireModule("shared/NavalVesselRegistry")
	local TitleRegistry = MockEnv.requireModule("shared/TitleRegistry")
	local BossAccessoryRegistry = MockEnv.requireModule("shared/BossAccessoryRegistry")
	local SealedRelicRegistry = MockEnv.requireModule("shared/SealedRelicRegistry")

	local discoveredIslands = {}
	for _, isl in ipairs(Islands.LIST) do
		discoveredIslands[isl.id] = true
	end
	local defeatedBossIslands = {}
	for i = 1, 20 do
		defeatedBossIslands[tostring(i)] = true
	end
	local ownedAccessories = {}
	for _, acc in ipairs(BossAccessoryRegistry.ALL or {}) do
		ownedAccessories[acc.id] = true
	end
	local ownedArtifacts = {}
	for _, rel in ipairs(SealedRelicRegistry.ALL or {}) do
		ownedArtifacts[rel.id] = true
	end
	local ownedPermFruits = {}
	local discoveredFruits = {}
	for _, f in ipairs(DevilFruitRegistry.PLAYABLE or {}) do
		ownedPermFruits[f.id] = true
		discoveredFruits[f.id] = true
	end
	local discoveredPathways = {}
	for _, p in ipairs(PathwayRegistry.ALL or {}) do
		discoveredPathways[p.id] = true
	end
	local ownedBoats = {}
	for _, v in ipairs(NavalVesselRegistry.ALL or {}) do
		ownedBoats[v.id] = true
	end
	local unlockedTitles = {}
	for _, t in ipairs(TitleRegistry.LIST or {}) do
		if includeAdminTitles or not t.adminOnly then
			unlockedTitles[t.id] = true
		end
	end

	return {
		level = 1850,
		verits = 500000,
		tarots = 5000,
		aura = 250000,
		currentSeaId = 1,
		homeIslandId = "tingen_docks",
		lastIslandId = "tingen_docks",
		discoveredIslands = discoveredIslands,
		defeatedBossIslands = defeatedBossIslands,
		ownedAccessories = ownedAccessories,
		ownedArtifacts = ownedArtifacts,
		ownedPermFruits = ownedPermFruits,
		discoveredFruits = discoveredFruits,
		discoveredPathways = discoveredPathways,
		ownedBoats = ownedBoats,
		unlockedTitles = unlockedTitles,
		claimedCodexMilestones = {},
	}
end

function E2E.makeSampleState(overrides)
	local StatConfig = MockEnv.requireModule("shared/StatConfig")
	local EquipmentStatAggregator = MockEnv.requireModule("shared/EquipmentStatAggregator")

	local profile = {
		level = 50,
		xp = 120,
		verits = 45000,
		tarots = 320,
		aura = 12500,
		statPoints = 27,
		stats = StatConfig.createDefaultAllocation(),
		currentSeaId = 1,
		unlockedSeas = { sea1 = true },
		homeIslandId = "tingen_docks",
		lastIslandId = "tingen_docks",
		activeDevilFruitId = "phoenix",
		ownedPermFruits = { phoenix = true },
		fruitStorageBag = { kilo = 1, spring = 1 },
		activePathwayId = "seer_of_fog",
		pathwaySequence = 8,
		seq7DigestionPct = 45,
		demigodUnlocked = false,
		equippedWeapon = "tingen_harbor_grapple",
		ownedGrapple = true,
		ownedWeapons = { iron_shortsword = true, cutlass = true },
		weaponTemperLevel = { tingen_harbor_grapple = 1 },
		ownedBoats = { Ship_Dinghy = true, Ship_HornacisYacht = true },
		selectedAmmoType = "Iron",
		ownedAccessories = { acc_amon_monocle = true },
		equippedAccessoryId = "acc_amon_monocle",
		ownedArtifacts = { relic_khamsin_hourglass = true },
		activeArtifactId = "relic_khamsin_hourglass",
		raceId = "mortal_vanguard",
		raceVersion = 1,
		showRaceOrnament = true,
		activeCombatStyleId = "tingen_street_brawling",
		ownedCombatStyles = { tingen_street_brawling = true },
		busoHakiStage = 2,
		observationUnlocked = true,
		airJumpUnlocked = true,
		flashStepUnlocked = true,
		masteryArchive = {
			["fruit:phoenix"] = 120,
			["pathway:seer_of_fog"] = 85,
			["weapon:tingen_harbor_grapple"] = 25,
			["weapon:iron_shortsword"] = 60,
			["melee:combat"] = 60,
		},
		moveProficiency = {},
		archivedPathways = {},
		unlockedTitles = { t001 = true, t002 = true },
		equippedTitleId = "t001",
		titlePlainWhite = false,
		alchemyReagents = { char_Trickster_g8 = 2 },
		elixirVault = { ["seer_of_fog_Seq8"] = 1 },
		specialItems = {},
		bossPotionPity = {},
		bossAccessoryPity = {},
		sealedRelicPity = {},
		completedIslandQuests = {},
		defeatedBossIslands = {},
		discoveredIslands = { tingen_docks = true, sanctuary_tarot = true },
		discoveredFruits = { phoenix = true },
		discoveredPathways = { seer_of_fog = true },
		claimedCodexMilestones = {},
		fruitGachaPity = { rare = 3, legendary = 12, mythical = 45 },
		mobileUiScale = 1.0,
		fastMode = false,
		uiTheme = "VictorianTarotGold",
		activeQuest = {
			id = "q_tingen_mob_1",
			name = "Clear Dockside Ruffians",
			title = "Clear Dockside Ruffians",
			progress = 2,
			target = 6,
			rewardVerits = 1200,
			rewardXp = 600,
		},
	}

	if overrides and overrides.profile then
		for k, v in pairs(overrides.profile) do
			profile[k] = v
		end
	end

	local agg = EquipmentStatAggregator.recalculate(profile)
	local state = {
		profile = profile,
		hp = 480,
		maxHp = 500,
		energy = 260,
		maxEnergy = 300,
		activeHotbarSlot = 2,
		busoActive = false,
		instinctActive = false,
		instinctDodges = 3 + (agg.bonusInstinctDodges or 0),
		maxInstinctDodges = 3 + (agg.bonusInstinctDodges or 0),
		blocking = false,
		zoanTransformed = false,
		zoanForm = "Base",
		furyMeter = 25,
		posture = 100,
		postureMax = 100,
		aggregatedEquip = agg,
		xpForNext = StatConfig.getXpForNextLevel(profile.level),
	}

	if overrides then
		for k, v in pairs(overrides) do
			if k ~= "profile" then
				state[k] = v
			end
		end
	end
	return state
end

function E2E.spawnEnemyHelper(islandIndex, isBoss, pos)
	local EnemyAI = MockEnv.requireModule("server/EnemyAIServer")
	local folder = EnemyAI.getEnemiesFolder()
	if not folder then
		EnemyAI.start()
		folder = EnemyAI.getEnemiesFolder()
	end
	local before = {}
	for _, c in ipairs(folder:GetChildren()) do
		before[c] = true
	end
	if isBoss then
		EnemyAI.spawnIslandBoss(islandIndex, pos)
	else
		EnemyAI.spawnIslandMob(islandIndex, pos)
	end
	for _, c in ipairs(folder:GetChildren()) do
		if not before[c] then
			return EnemyAI.getEnemyFromModel(c)
		end
	end
	return nil
end

-- ============================================================================
-- Server & Client Boot Helpers
-- ============================================================================
function E2E.bootFullServer(opts)
	opts = opts or {}
	MockEnv.reset({
		isServer = true,
		isClient = if opts.isClient ~= nil then opts.isClient else true,
		isStudio = if opts.isStudio ~= nil then opts.isStudio else true,
		keepDataStore = opts.keepDataStore,
		editableMeshMode = opts.editableMeshMode,
		dataStoreFailMode = opts.dataStoreFailMode,
	})
	if opts.skipInitialPlayerLoad then
		-- Clear players before Main.server runs its initial GetPlayers loop if desired
		local S = MockEnv.get()
		S.playersList = {}
	end
	MockEnv.runScript("server/Main")
	MockEnv.flushDefer()
	return MockEnv.get()
end

function E2E.bootClientHud(opts)
	opts = opts or {}
	MockEnv.reset({
		isServer = true,
		isClient = true,
		isStudio = true,
		styleEngineAvailable = opts.styleEngineAvailable,
	})
	-- Create Remotes folder first (server side)
	local Remotes = MockEnv.requireModule("shared/Remotes")
	Remotes.getFolder()

	-- Configure viewport & input device
	local mode = opts.device or "mobile"
	if mode == "mobile" then
		MockEnv.setViewport(
			opts.width or 800,
			opts.height or 360,
			opts.insets or { left = 44, top = 36, right = 44, bottom = 0 },
			opts.preferredInput or DT.Enum.PreferredInput.Touch,
			if opts.touchEnabled ~= nil then opts.touchEnabled else true
		)
	else
		MockEnv.setViewport(
			opts.width or 1920,
			opts.height or 1080,
			opts.insets or { left = 0, top = 0, right = 0, bottom = 0 },
			opts.preferredInput or DT.Enum.PreferredInput.KeyboardAndMouse,
			if opts.touchEnabled ~= nil then opts.touchEnabled else false
		)
	end

	-- Switch to client run context for client modules
	MockEnv.setRunContext(false, true, true)

	local lp = MockEnv.getService("Players").LocalPlayer
	if opts.uiScale then
		lp:SetAttribute("UiScale", opts.uiScale)
	end

	local HudAndMenus = MockEnv.requireModule("client/HudAndMenus")
	local NavalTurretHUD = MockEnv.requireModule("client/NavalTurretHUD")
	local ChatAndOverheadTitleController = MockEnv.requireModule("client/ChatAndOverheadTitleController")

	ChatAndOverheadTitleController.init()
	HudAndMenus.init()
	NavalTurretHUD.init()
	MockEnv.flushDefer()

	local state = E2E.makeSampleState(opts.stateOverrides)
	if opts.uiScale then
		state.profile.mobileUiScale = opts.uiScale
	end
	HudAndMenus.updateState(state)
	MockEnv.flushDefer()

	local pGui = lp:FindFirstChild("PlayerGui")
	local tarosHud = pGui and pGui:FindFirstChild("TarosHud")
	local navalHud = pGui and (pGui:FindFirstChild("NavalHelmHud") or pGui:FindFirstChild("NavalTurretHUD"))
	local titleBannerGui = pGui and pGui:FindFirstChild("TarosTitleBannerGui")

	if tarosHud then MockEnv.computeLayout(tarosHud) end
	if navalHud then MockEnv.computeLayout(navalHud) end
	if titleBannerGui then MockEnv.computeLayout(titleBannerGui) end

	return {
		HudAndMenus = HudAndMenus,
		NavalTurretHUD = NavalTurretHUD,
		ChatAndOverheadTitleController = ChatAndOverheadTitleController,
		state = state,
		player = lp,
		playerGui = pGui,
		tarosHud = tarosHud,
		navalHud = navalHud,
		titleBannerGui = titleBannerGui,
	}
end

function E2E.bootClientFull(opts)
	opts = opts or {}
	MockEnv.reset({
		isServer = true,
		isClient = true,
		isStudio = if opts.isStudio ~= nil then opts.isStudio else true,
		styleEngineAvailable = opts.styleEngineAvailable,
		editableMeshMode = opts.editableMeshMode,
	})
	local Remotes = MockEnv.requireModule("shared/Remotes")
	Remotes.getFolder()

	local mode = opts.device or "desktop"
	if mode == "mobile" then
		MockEnv.setViewport(
			opts.width or 800,
			opts.height or 360,
			opts.insets or { left = 44, top = 36, right = 44, bottom = 0 },
			opts.preferredInput or DT.Enum.PreferredInput.Touch,
			if opts.touchEnabled ~= nil then opts.touchEnabled else true
		)
	else
		MockEnv.setViewport(
			opts.width or 1920,
			opts.height or 1080,
			opts.insets or { left = 0, top = 0, right = 0, bottom = 0 },
			opts.preferredInput or DT.Enum.PreferredInput.KeyboardAndMouse,
			if opts.touchEnabled ~= nil then opts.touchEnabled else false
		)
	end

	MockEnv.setRunContext(false, true, if opts.isStudio ~= nil then opts.isStudio else true)
	local lp = MockEnv.getService("Players").LocalPlayer
	if opts.uiScale then
		lp:SetAttribute("UiScale", opts.uiScale)
	end

	MockEnv.runScript("client/Main")
	MockEnv.flushDefer()

	local HudAndMenus = MockEnv.requireModule("client/HudAndMenus")
	local NavalTurretHUD = MockEnv.requireModule("client/NavalTurretHUD")
	local ChatAndOverheadTitleController = MockEnv.requireModule("client/ChatAndOverheadTitleController")

	local state = E2E.makeSampleState(opts.stateOverrides)
	if opts.uiScale then
		state.profile.mobileUiScale = opts.uiScale
	end
	if opts.skipInitialStateSync ~= true then
		Remotes.getEvent("StateSync"):FireClient(lp, state)
		MockEnv.flushDefer()
	end

	local pGui = lp:FindFirstChild("PlayerGui")
	local tarosHud = pGui and pGui:FindFirstChild("TarosHud")
	local navalHud = pGui and (pGui:FindFirstChild("NavalHelmHud") or pGui:FindFirstChild("NavalTurretHUD"))
	local titleBannerGui = pGui and pGui:FindFirstChild("TarosTitleBannerGui")

	if tarosHud then MockEnv.computeLayout(tarosHud) end
	if navalHud then MockEnv.computeLayout(navalHud) end
	if titleBannerGui then MockEnv.computeLayout(titleBannerGui) end

	return {
		HudAndMenus = HudAndMenus,
		NavalTurretHUD = NavalTurretHUD,
		ChatAndOverheadTitleController = ChatAndOverheadTitleController,
		state = state,
		player = lp,
		playerGui = pGui,
		tarosHud = tarosHud,
		navalHud = navalHud,
		titleBannerGui = titleBannerGui,
	}
end

-- ============================================================================
-- Hybrid UI Widget Locators (Name-first + Structural/Text Fallback)
-- ============================================================================
function E2E.isEffectivelyVisible(inst)
	local cur = inst
	while cur do
		local cls = rawget(cur, "ClassName")
		if cls == "ScreenGui" then
			return cur.Enabled ~= false
		elseif cur:IsA("GuiObject") then
			if cur.Visible == false then
				return false
			end
		end
		cur = cur.Parent
	end
	return true
end

function E2E.collectInteractiveControls(root)
	local out = {}
	if not root then return out end
	local sg = if root.ClassName == "ScreenGui" then root else root:FindFirstAncestorOfClass("ScreenGui")
	if sg then
		MockEnv.computeLayout(sg)
	end
	local desc = root:GetDescendants()
	for i = 1, #desc do
		local d = desc[i]
		local cls = d.ClassName
		if (cls == "TextButton" or cls == "ImageButton" or cls == "TextBox") and E2E.isEffectivelyVisible(d) then
			local sz = d.AbsoluteSize
			local pos = d.AbsolutePosition
			-- Ignore zero-sized hidden placeholders if Active == false and size == 0
			if sz.X > 0 or sz.Y > 0 then
				table.insert(out, {
					inst = d,
					name = d.Name,
					text = tostring(d.Text or ""),
					pos = pos,
					size = sz,
					minDim = math.min(sz.X, sz.Y),
					rect = { x = pos.X, y = pos.Y, w = sz.X, h = sz.Y },
				})
			end
		end
	end
	return out
end

function E2E.findButtonByText(root, substr, caseInsensitive)
	if not root then return nil end
	local needle = if caseInsensitive then string.lower(substr) else substr
	local desc = root:GetDescendants()
	for i = 1, #desc do
		local d = desc[i]
		if (d.ClassName == "TextButton" or d.ClassName == "ImageButton") and E2E.isEffectivelyVisible(d) then
			local txt = tostring(d.Text or "")
			local cmp = if caseInsensitive then string.lower(txt) else txt
			if string.find(cmp, needle, 1, true) then
				return d
			end
		end
	end
	return nil
end

function E2E.findAllButtonsByText(root, substr, caseInsensitive)
	local out = {}
	if not root then return out end
	local needle = if caseInsensitive then string.lower(substr) else substr
	local desc = root:GetDescendants()
	for i = 1, #desc do
		local d = desc[i]
		if (d.ClassName == "TextButton" or d.ClassName == "ImageButton") and E2E.isEffectivelyVisible(d) then
			local txt = tostring(d.Text or "")
			local cmp = if caseInsensitive then string.lower(txt) else txt
			if string.find(cmp, needle, 1, true) then
				table.insert(out, d)
			end
		end
	end
	return out
end

local function hasDescendantText(frame, substr)
	local desc = frame:GetDescendants()
	for i = 1, #desc do
		local d = desc[i]
		if (d.ClassName == "TextLabel" or d.ClassName == "TextButton") then
			if string.find(tostring(d.Text or ""), substr, 1, true) then
				return true
			end
		end
	end
	return false
end

function E2E.findTarosHudWidgets(tarosHud)
	local w = {}
	if not tarosHud then return w end
	MockEnv.computeLayout(tarosHud)

	-- Named lookups first
	w.bottomCenter = tarosHud:FindFirstChild("BottomCenter", true) or tarosHud:FindFirstChild("bottomCenter", true)
	w.skillStackFrame = tarosHud:FindFirstChild("SkillStackFrame", true) or tarosHud:FindFirstChild("skillStackFrame", true)
	w.rightTop = tarosHud:FindFirstChild("RightTop", true) or tarosHud:FindFirstChild("rightTop", true)
	w.mobileCluster = tarosHud:FindFirstChild("MobileCluster", true) or tarosHud:FindFirstChild("mobileCluster", true)
	w.mobileZoanBtn = tarosHud:FindFirstChild("MobileZoanBtn", true) or tarosHud:FindFirstChild("mobileZoanBtn", true)
	w.desktopZoanBtn = tarosHud:FindFirstChild("DesktopZoanBtn", true) or tarosHud:FindFirstChild("desktopZoanBtn", true)
	w.leftCol = tarosHud:FindFirstChild("LeftCol", true) or tarosHud:FindFirstChild("leftCol", true)
	w.menuDrawer = tarosHud:FindFirstChild("MenuDrawer", true) or tarosHud:FindFirstChild("menuDrawer", true)
	w.menuToggleBtn = tarosHud:FindFirstChild("MenuToggleBtn", true) or tarosHud:FindFirstChild("menuToggleBtn", true)
	w.questCard = tarosHud:FindFirstChild("QuestCard", true) or tarosHud:FindFirstChild("questCard", true)
	w.bossFrame = tarosHud:FindFirstChild("BossFrame", true) or tarosHud:FindFirstChild("bossFrame", true)
	w.modalBackdrop = tarosHud:FindFirstChild("ModalBackdrop", true) or tarosHud:FindFirstChild("modalBackdrop", true)
	w.modalFrame = tarosHud:FindFirstChild("ModalFrame", true) or tarosHud:FindFirstChild("modalFrame", true)
	w.modalContent = tarosHud:FindFirstChild("ModalContent", true) or tarosHud:FindFirstChild("modalContent", true)

	-- Structural fallbacks among direct children of tarosHud
	local topChildren = tarosHud:GetChildren()
	for i = 1, #topChildren do
		local c = topChildren[i]
		if c.ClassName == "Frame" then
			local ap = c.AnchorPoint or DT.Vector2.zero
			if not w.bottomCenter and math.abs(ap.X - 0.5) < 0.05 and math.abs(ap.Y - 1.0) < 0.05 and hasDescendantText(c, "[1]") then
				w.bottomCenter = c
			elseif not w.mobileCluster and math.abs(ap.X - 1.0) < 0.05 and math.abs(ap.Y - 1.0) < 0.05 and (hasDescendantText(c, "PARRY") or hasDescendantText(c, "GEPPO") or hasDescendantText(c, "JUMP")) then
				w.mobileCluster = c
			elseif not w.skillStackFrame and math.abs(ap.X - 1.0) < 0.05 and hasDescendantText(c, "[Z]") and hasDescendantText(c, "[X]") then
				w.skillStackFrame = c
			elseif not w.rightTop and math.abs(ap.X - 1.0) < 0.05 and math.abs(ap.Y) < 0.05 and (hasDescendantText(c, "Buso") or hasDescendantText(c, "Instinct") or hasDescendantText(c, "BUSO")) then
				w.rightTop = c
			elseif not w.leftCol and math.abs(ap.X) < 0.05 and math.abs(ap.Y) < 0.05 and (hasDescendantText(c, "V|") or hasDescendantText(c, "Menu")) then
				w.leftCol = c
			elseif not w.bossFrame and math.abs(ap.X - 0.5) < 0.05 and math.abs(ap.Y) < 0.05 and hasDescendantText(c, "BOSS") then
				w.bossFrame = c
			elseif not w.modalBackdrop and (c.ZIndex or 1) >= 20 and c.Size.X.Scale >= 0.99 and c.Size.Y.Scale >= 0.99 then
				w.modalBackdrop = c
			end
		end
	end

	-- Locate sub-widgets inside containers
	if w.mobileCluster and not w.mobileZoanBtn then
		local desc = w.mobileCluster:GetDescendants()
		for i = 1, #desc do
			local d = desc[i]
			if d.ClassName == "TextButton" and string.find(string.upper(tostring(d.Text or "")), "ZOAN", 1, true) then
				w.mobileZoanBtn = d
				break
			end
		end
	end
	if not w.desktopZoanBtn then
		local function findDesktopZoanIn(root)
			if not root then return nil end
			local desc = root:GetDescendants()
			for i = 1, #desc do
				local d = desc[i]
				if d.ClassName == "TextButton" and d ~= w.mobileZoanBtn
					and (not w.mobileCluster or not d:IsDescendantOf(w.mobileCluster))
					and (string.find(string.upper(tostring(d.Text or "")), "ZOAN", 1, true) or string.find(tostring(d.Text or ""), "[Y]", 1, true))
				then
					return d
				end
			end
			return nil
		end
		w.desktopZoanBtn = findDesktopZoanIn(w.rightTop) or findDesktopZoanIn(tarosHud)
	end
	if w.leftCol then
		local desc = w.leftCol:GetDescendants()
		for i = 1, #desc do
			local d = desc[i]
			if not w.menuToggleBtn and d.ClassName == "TextButton" and string.find(string.upper(tostring(d.Text or "")), "MENU", 1, true) then
				w.menuToggleBtn = d
			elseif not w.menuDrawer and d.ClassName == "Frame" and d:FindFirstChildOfClass("UIGridLayout") then
				w.menuDrawer = d
			elseif not w.questRepeatBtn and d.ClassName == "TextButton" and string.find(string.upper(tostring(d.Text or "")), "REPEAT", 1, true) then
				w.questRepeatBtn = d
			elseif not w.questCard and d.ClassName == "Frame" and (hasDescendantText(d, "QUEST") or hasDescendantText(d, "Dockside")) and d:FindFirstChildOfClass("TextButton") then
				w.questCard = d
			end
		end
	end
	if w.bottomCenter then
		local slots = {}
		local desc = w.bottomCenter:GetDescendants()
		for i = 1, #desc do
			local d = desc[i]
			if d.ClassName == "TextButton" then
				local t = tostring(d.Text or "")
				if t:find("[1]", 1, true) or t:find("[2]", 1, true) or t:find("[3]", 1, true) or t:find("[4]", 1, true) then
					table.insert(slots, d)
				end
			end
		end
		w.hotbarSlots = slots
	end
	if w.modalBackdrop then
		if not w.modalFrame then
			for _, c in ipairs(w.modalBackdrop:GetChildren()) do
				if c.ClassName == "Frame" then
					w.modalFrame = c
					break
				end
			end
		end
		if w.modalFrame then
			local namedScroller = w.modalFrame:FindFirstChild("ModalScroller", true)
			if namedScroller and namedScroller.ClassName == "ScrollingFrame" and E2E.isEffectivelyVisible(namedScroller) then
				w.activeScroller = namedScroller
			end
			local labels = {}
			local fallbackScroller = nil
			for _, d in ipairs(w.modalFrame:GetDescendants()) do
				if d.ClassName == "TextButton" and tostring(d.Text or "") == "X" and not w.closeBtn then
					w.closeBtn = d
				elseif d.ClassName == "ScrollingFrame" and E2E.isEffectivelyVisible(d) then
					if not fallbackScroller then fallbackScroller = d end
					if not w.activeScroller and d.ScrollingDirection ~= DT.Enum.ScrollingDirection.X then
						w.activeScroller = d
					end
				elseif d.ClassName == "TextLabel" and d.Parent == w.modalFrame then
					table.insert(labels, d)
				end
			end
			w.activeScroller = w.activeScroller or fallbackScroller
			-- Pick largest/first header labels
			table.sort(labels, function(a, b) return a.AbsolutePosition.Y < b.AbsolutePosition.Y end)
			w.modalTitle = w.modalTitle or labels[1]
			w.modalSub = w.modalSub or labels[2]
			if not w.modalContent and w.activeScroller then
				w.modalContent = w.activeScroller.Parent
			end
		end
	end

	return w
end

function E2E.getMobileThumbstickRect(safeRect)
	return {
		x = safeRect.x,
		y = safeRect.y + safeRect.h - 150,
		w = 160,
		h = 150,
	}
end

function E2E.findSkyBeaconGui(islandModel)
	if not islandModel then return nil end
	local sb = islandModel:FindFirstChild("SkyBeacon", true)
	if sb then
		if sb.ClassName == "BillboardGui" then return sb end
		local childBb = sb:FindFirstChildOfClass("BillboardGui")
		if childBb then return childBb end
	end
	local byGuiName = islandModel:FindFirstChild("SkyBeaconGui", true)
	if byGuiName and byGuiName.ClassName == "BillboardGui" then
		return byGuiName
	end
	return nil
end

return E2E
