--!strict
-- Client UI & Onboarding Controller for:
--   * 63-Island QuestGiver Dialog (recommended highlight, reagent pouch tags, V|/Tarots/EXP pills)
--   * Island #2 Gull-Cry Lighthouse Consolidated Pathway Sanctum (Madame Daly 5,000 V| Init / 30,000 V| or 150 T Reroll,
--     Council of Six Order Mentors & Digestion bar, Sea 2 Ascension Seal, 10,000 V| Geppo Teacher)
--   * Master Apothecary Old Neil 3-Tab Modal (Spinning 3D Oklab Vial ViewportFrame, 3:1 Transmute, Compendium & Boss Pity)
--   * OnboardingSync (FirstJoinFocus camera framing Sergeant Dunn, Lv 1-5 Pier Guidance Beam, Lv 25 #2 Breadcrumb, 6s Repeat)
-- Enforces TextStrokeTransparency = 1 and UIStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border everywhere.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Islands = require(Shared:WaitForChild("Islands"))
local PathwaySanctumConfig = require(Shared:WaitForChild("PathwaySanctumConfig"))
local PathwaysFolder = Shared:WaitForChild("Pathways")
local PathwayRegistry = require(PathwaysFolder:WaitForChild("PathwayRegistry"))
local PotionRegistry = require(Shared:WaitForChild("PotionRegistry"))
local QuestGiverAtlas = require(Shared:WaitForChild("QuestGiverAtlas"))
local Remotes = require(Shared:WaitForChild("Remotes"))

local QuestAndApothecaryUI = {}

local activeApothecaryTab = 1
local activeTransmuteFamily = "Bulwark"
local activeSpinConn: RBXScriptConnection? = nil
local pierBeamParts: { Instance } = {}
local repeatCallback: ((questId: string, title: string, durationSec: number) -> ())? = nil
local compassCallback: ((targetPos: Vector3?, label: string?) -> ())? = nil
local bannerCallback: ((text: string, color: Color3) -> ())? = nil

local MATTE_MAX = 217 / 255
local function clampMatteInk(c: Color3): Color3
	return Color3.new(
		math.min(c.R, MATTE_MAX),
		math.min(c.G, MATTE_MAX),
		math.min(c.B, MATTE_MAX)
	)
end

local function isCompactViewport(): boolean
	local cam = Workspace.CurrentCamera
	if cam then
		local vp = cam.ViewportSize
		if vp.X <= 960 or vp.Y <= 520 then
			return true
		end
	end
	return false
end

local function styleCorner(parent: GuiObject, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

local function styleBorder(parent: GuiObject, color: Color3, thickness: number)
	local s = Instance.new("UIStroke")
	s.Color = clampMatteInk(color)
	s.Thickness = thickness
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
end

local function makeLabel(parent: Instance, text: string, size: UDim2, textSize: number, color: Color3, bold: boolean?): TextLabel
	local lbl = Instance.new("TextLabel")
	lbl.Size = size
	lbl.BackgroundTransparency = 1
	lbl.Font = if bold then Enum.Font.GothamBlack else Enum.Font.GothamBold
	lbl.TextSize = textSize
	lbl.TextColor3 = clampMatteInk(color)
	lbl.TextStrokeTransparency = 1
	lbl.TextWrapped = true
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.Text = text
	lbl.Parent = parent
	return lbl
end

local function makeButton(parent: Instance, text: string, size: UDim2, bg: Color3, textColor: Color3, textSize: number, onClick: () -> ()): TextButton
	local finalSize = if size.Y.Scale == 0 and size.Y.Offset < 44
		then UDim2.new(size.X.Scale, size.X.Offset, 0, 44)
		else size
	local btn = Instance.new("TextButton")
	btn.Size = finalSize
	btn.BackgroundColor3 = clampMatteInk(bg)
	btn.Font = Enum.Font.GothamBlack
	btn.TextSize = textSize
	btn.TextColor3 = clampMatteInk(textColor)
	btn.TextStrokeTransparency = 1
	btn.TextWrapped = true
	btn.Text = text
	btn.Parent = parent
	styleCorner(btn, 6)
	styleBorder(btn, Color3.fromRGB(92, 108, 134), 1.1)
	btn.MouseButton1Click:Connect(onClick)
	return btn
end

function QuestAndApothecaryUI.stopVialSpin()
	if activeSpinConn then
		activeSpinConn:Disconnect()
		activeSpinConn = nil
	end
end

local function clearPierBeam()
	for _, inst in ipairs(pierBeamParts) do
		if inst and inst.Parent then
			inst:Destroy()
		end
	end
	table.clear(pierBeamParts)
end

local function showPierBeam(spawnPos: Vector3, targetPos: Vector3)
	clearPierBeam()
	local ok = pcall(function()
		local p0 = Instance.new("Part")
		p0.Name = "OnboardingBeamStart"
		p0.Size = Vector3.new(0.4, 0.4, 0.4)
		p0.Position = spawnPos - Vector3.new(0, 2.2, 0)
		p0.Anchored = true
		p0.CanCollide = false
		p0.Transparency = 1
		p0.Parent = Workspace

		local p1 = Instance.new("Part")
		p1.Name = "OnboardingBeamEnd"
		p1.Size = Vector3.new(0.4, 0.4, 0.4)
		p1.Position = targetPos - Vector3.new(0, 1.5, 0)
		p1.Anchored = true
		p1.CanCollide = false
		p1.Transparency = 1
		p1.Parent = Workspace

		local a0 = Instance.new("Attachment")
		a0.Parent = p0
		local a1 = Instance.new("Attachment")
		a1.Parent = p1

		local beam = Instance.new("Beam")
		beam.Attachment0 = a0
		beam.Attachment1 = a1
		beam.Width0 = 1.6
		beam.Width1 = 1.2
		beam.Color = ColorSequence.new(Color3.fromRGB(217, 184, 72))
		beam.FaceCamera = true
		beam.Transparency = NumberSequence.new(0.25)
		beam.Parent = p0

		table.insert(pierBeamParts, p0)
		table.insert(pierBeamParts, p1)
	end)
	if not ok then
		clearPierBeam()
	end
end

function QuestAndApothecaryUI.bindCallbacks(
	onRepeatWindow: (questId: string, title: string, durationSec: number) -> (),
	onCompassTarget: (targetPos: Vector3?, label: string?) -> (),
	onBanner: (text: string, color: Color3) -> ()
)
	repeatCallback = onRepeatWindow
	compassCallback = onCompassTarget
	bannerCallback = onBanner
end

local initialized = false
local pendingFirstJoinFocus: any = nil

local function applyFirstJoinFocus(data: any)
	if typeof(data.spawnPos) == "Vector3" and typeof(data.targetPos) == "Vector3" then
		local cam = Workspace.CurrentCamera
		if cam then
			pcall(function()
				cam.CFrame = CFrame.lookAt(data.spawnPos + Vector3.new(0, 4.5, 0), data.targetPos + Vector3.new(0, 2.5, 0))
			end)
		end
		if data.showPierBeam then
			showPierBeam(data.spawnPos, data.targetPos)
		end
		if compassCallback then
			compassCallback(data.targetPos, "Sergeant Dunn Smith")
		end
	end
end

function QuestAndApothecaryUI.init()
	if initialized then
		return
	end
	initialized = true

	local lp = Players.LocalPlayer
	if lp then
		lp:GetAttributeChangedSignal("BootScreenActive"):Connect(function()
			if lp:GetAttribute("BootScreenActive") ~= true and pendingFirstJoinFocus ~= nil then
				local payload = pendingFirstJoinFocus
				pendingFirstJoinFocus = nil
				applyFirstJoinFocus(payload)
			end
		end)
	end

	Remotes.getEvent("OnboardingSync").OnClientEvent:Connect(function(data: any)
		if typeof(data) ~= "table" then
			return
		end
		if data.kind == "FirstJoinFocus" then
			local curLp = Players.LocalPlayer
			if curLp and curLp:GetAttribute("BootScreenActive") == true then
				pendingFirstJoinFocus = data
				return
			end
			applyFirstJoinFocus(data)
		elseif data.kind == "QuestRepeatWindow" then
			clearPierBeam()
			if repeatCallback and typeof(data.questId) == "string" then
				repeatCallback(data.questId, tostring(data.title or data.questId), tonumber(data.durationSec) or 6.0)
			end
		elseif data.kind == "Lv25SanctumHint" then
			local isl2 = Islands.getByIndex(2)
			if isl2 and compassCallback then
				compassCallback(isl2.center, "#2 Gull-Cry Lighthouse (5,000 V|)")
			end
			if bannerCallback then
				bannerCallback(tostring(data.text or "Sail to #2 Gull-Cry Lighthouse!"), Color3.fromRGB(217, 184, 72))
			end
		elseif data.kind == "PathwayAwakened" then
			clearPierBeam()
			if compassCallback then
				compassCallback(nil, nil)
			end
		end
	end)
end

-- 1. Atlas-Driven Quest Giver Modal (63 Islands, Recommended Highlight & Reagent Pouch Tags)
function QuestAndApothecaryUI.renderQuestGiverModal(
	sc: Instance,
	modalTitle: TextLabel,
	modalSub: TextLabel,
	meta: any,
	profile: any,
	closeModal: () -> ()
)
	QuestAndApothecaryUI.stopVialSpin()
	local idx = (meta and meta.islandIndex) or 1
	local entry = if meta and typeof(meta.islandId) == "string"
		then QuestGiverAtlas.getByIslandId(meta.islandId)
		else QuestGiverAtlas.getByFirstSeaIndex(idx)
	if not entry then
		entry = QuestGiverAtlas.getByFirstSeaIndex(1)
	end
	if not entry then
		return
	end

	local lv = (profile and tonumber(profile.level)) or 1
	local rec = QuestGiverAtlas.getRecommendedQuest(entry.IslandId, lv)
	local recId = if rec then rec.QuestId else ""
	local completedMap = (profile and profile.completedIslandQuests and profile.completedIslandQuests[entry.IslandId]) or {}

	modalTitle.Text = string.format("%s · %s", string.upper(entry.NPCDisplayName), string.upper(entry.IslandDisplayName))
	modalSub.Text = string.format("%s · Safe Zone: %s · Family Drop: %s", entry.NPCRoleTitle, entry.SafePierName, entry.ArchetypeDropFamily)

	for _, q in ipairs(entry.Quests) do
		local isRec = (q.QuestId == recId)
		local unlocked = (lv >= q.RequiredLevel)
		local doneCount = completedMap[q.QuestId] or 0
		local isBoss = (q.Category == "BossWarrant")

		local card = Instance.new("Frame")
		card.Size = UDim2.new(1, -8, 0, 82)
		card.BackgroundColor3 = if isBoss then Color3.fromRGB(58, 28, 36) elseif isRec then Color3.fromRGB(30, 44, 64) else Color3.fromRGB(22, 26, 38)
		card.Parent = sc
		styleCorner(card, 7)
		styleBorder(card, if isRec then Color3.fromRGB(214, 184, 88) elseif isBoss then Color3.fromRGB(204, 84, 94) else Color3.fromRGB(84, 96, 122), if isRec then 2.0 else 1.2)

		local tag = if isRec then " [RECOMMENDED]" elseif doneCount > 0 then string.format(" [CLEARED x%d]", doneCount) else ""
		local titleLbl = makeLabel(card, string.format("[Lv %d+] %s%s", q.RequiredLevel, q.Title, tag), UDim2.new(1, -122, 0, 24), 13, if isRec then Color3.fromRGB(214, 190, 96) else Color3.fromRGB(214, 214, 216), true)
		titleLbl.Position = UDim2.fromOffset(10, 6)
		titleLbl.TextTruncate = Enum.TextTruncate.AtEnd

		local rParts = {
			string.format("%d V|", q.RewardVerits),
			string.format("%d EXP", q.RewardEXP),
		}
		if q.RewardTarots > 0 then
			table.insert(rParts, string.format("%d Tarots", q.RewardTarots))
		end
		if q.ReagentRewards and #q.ReagentRewards > 0 then
			table.insert(rParts, "Reagent Pouch")
		end
		local subLbl = makeLabel(card, string.format("Target: %dx %s  ·  %s", q.RequiredKills, q.TargetNPCIds[1] or q.Title, table.concat(rParts, " · ")), UDim2.new(1, -122, 0, 42), 11, Color3.fromRGB(176, 194, 214), false)
		subLbl.Position = UDim2.fromOffset(10, 32)
		subLbl.TextTruncate = Enum.TextTruncate.AtEnd

		local qIdCopy = q.QuestId
		local btn = makeButton(
			card,
			if unlocked then "ACCEPT" else string.format("LV %d+", q.RequiredLevel),
			UDim2.fromOffset(102, 44),
			if unlocked then (if isBoss then Color3.fromRGB(196, 68, 78) else Color3.fromRGB(214, 172, 48)) else Color3.fromRGB(58, 62, 74),
			if unlocked and not isBoss then Color3.fromRGB(16, 18, 24) else Color3.fromRGB(214, 214, 216),
			12,
			function()
				if not unlocked then
					return
				end
				clearPierBeam()
				Remotes.getEvent("QuestAction"):FireServer({ action = "Accept", questId = qIdCopy })
				closeModal()
			end
		)
		btn.Position = UDim2.new(1, -110, 0.5, -22)
		if isRec and unlocked then
			btn.Name = "AcceptRecommendedBtn"
			btn:SetAttribute("GamepadPrimaryAction", true)
		end
	end
end

-- 2. Island #2 Gull-Cry Lighthouse Consolidated Pathway Sanctum (Madame Daly + Council of Six + Geppo Teacher)
function QuestAndApothecaryUI.renderPathwaySanctumModal(
	sc: Instance,
	modalTitle: TextLabel,
	modalSub: TextLabel,
	meta: any,
	profile: any,
	rerender: () -> ()
)
	QuestAndApothecaryUI.stopVialSpin()
	local pid = profile and profile.activePathwayId
	local isMortal = (pid == nil)
	local initCost = PathwaySanctumConfig.PATHWAY_INITIATION_COST_VERITS
	local rerollV = PathwaySanctumConfig.PATHWAY_REROLL_COST_VERITS
	local rerollT = PathwaySanctumConfig.PATHWAY_REROLL_COST_TAROTS

	modalTitle.Text = "GULL-CRY LIGHTHOUSE · PATHWAY & ORDER SANCTUM"
	modalSub.Text = if isMortal
		then string.format("Madame Daly — First-Time Sequence 9 Initiation: %d V| (1/30 Equal Odds)", initCost)
		else string.format("Repeat Reroll: %d V| or %d Tarots (Prior Mastery & Sequence archived!) · Sea 1 Cap: Seq 7", rerollV, rerollT)

	-- Madame Daly Card
	local dalyCard = Instance.new("Frame")
	dalyCard.Size = UDim2.new(1, -8, 0, 100)
	dalyCard.BackgroundColor3 = Color3.fromRGB(34, 24, 52)
	dalyCard.Parent = sc
	styleCorner(dalyCard, 8)
	styleBorder(dalyCard, Color3.fromRGB(168, 106, 212), 1.6)

	local dTitle = makeLabel(dalyCard, "MADAME DALY · TAROT PATHWAY DIVINER", UDim2.new(1, -20, 0, 24), 13, Color3.fromRGB(202, 172, 216), true)
	dTitle.Position = UDim2.fromOffset(10, 8)

	if isMortal then
		local initBtn = makeButton(dalyCard, string.format("AWAKEN SEQUENCE 9 (%d V|)", initCost), UDim2.new(1, -20, 0, 44), Color3.fromRGB(158, 88, 214), Color3.fromRGB(214, 214, 216), 14, function()
			Remotes.getEvent("PathwayAction"):FireServer({ action = "Initiate" })
		end)
		initBtn.Position = UDim2.fromOffset(10, 44)
		initBtn.Name = "AwakenPathwayBtn"
		initBtn:SetAttribute("GamepadPrimaryAction", true)
	else
		local btnV = makeButton(dalyCard, string.format("REROLL (%d V|)", rerollV), UDim2.new(0.49, -12, 0, 44), Color3.fromRGB(78, 148, 214), Color3.fromRGB(214, 214, 216), 12, function()
			Remotes.getEvent("PathwayAction"):FireServer({ action = "RollGacha", currency = "Verits" })
		end)
		btnV.Position = UDim2.fromOffset(10, 44)
		local btnT = makeButton(dalyCard, string.format("REROLL (%d TAROTS)", rerollT), UDim2.new(0.49, -12, 0, 44), Color3.fromRGB(158, 88, 214), Color3.fromRGB(214, 214, 216), 12, function()
			Remotes.getEvent("PathwayAction"):FireServer({ action = "RollGacha", currency = "Tarots" })
		end)
		btnT.Position = UDim2.new(0.51, 2, 0, 44)
	end

	-- Active Pathway Mentor & Digestion Bar
	local targetFam = if meta and typeof(meta.mentorFamily) == "string"
		then meta.mentorFamily
		else PathwaySanctumConfig.getFamilyForPathway(pid)
	local mentor = PathwaySanctumConfig.getMentorByFamily(targetFam)
	local digPct = math.floor(((profile and tonumber(profile.seq7DigestionPct)) or 0) + 0.5)

	local mCard = Instance.new("Frame")
	mCard.Size = UDim2.new(1, -8, 0, 122)
	mCard.BackgroundColor3 = Color3.fromRGB(22, 28, 38)
	mCard.Parent = sc
	styleCorner(mCard, 8)
	styleBorder(mCard, mentor.accentColor, 1.4)

	local mTitle = makeLabel(mCard, string.format("ALCOVE #%d · %s (%s)", mentor.alcoveIndex, string.upper(mentor.mentorName), mentor.family), UDim2.new(1, -20, 0, 22), 13, mentor.accentColor, true)
	mTitle.Position = UDim2.fromOffset(10, 8)
	local mDesc = makeLabel(mCard, mentor.digestionPrinciple, UDim2.new(1, -20, 0, 32), 11, Color3.fromRGB(196, 206, 216), false)
	mDesc.Position = UDim2.fromOffset(10, 30)

	local sealBtn = makeButton(
		mCard,
		if profile and profile.sea2AscensionSeal then "SEA 2 SEAL OWNED" else string.format("CLAIM SEA 2 SEAL (DIG %d%%)", digPct),
		UDim2.new(0.49, -12, 0, 44),
		Color3.fromRGB(62, 118, 86),
		Color3.fromRGB(214, 214, 216),
		11,
		function()
			Remotes.getEvent("PathwayAction"):FireServer({ action = "ClaimSea2Seal" })
		end
	)
	sealBtn.Position = UDim2.fromOffset(10, 68)

	local geppoBtn = makeButton(
		mCard,
		if profile and profile.airJumpUnlocked then "GEPPO UNLOCKED" else string.format("LEARN GEPPO (%d V|)", PathwaySanctumConfig.GEPPO_TEACHER_COST_VERITS),
		UDim2.new(0.49, -12, 0, 44),
		Color3.fromRGB(48, 124, 138),
		Color3.fromRGB(214, 214, 216),
		11,
		function()
			Remotes.getEvent("PathwayAction"):FireServer({ action = "LearnGeppo" })
		end
	)
	geppoBtn.Position = UDim2.new(0.51, 2, 0, 68)

	-- Council of Six quick switcher
	local cHdr = makeLabel(sc, "COUNCIL OF SIX ORDER MENTORS (CLICK TO INSPECT)", UDim2.new(1, -8, 0, 22), 11, Color3.fromRGB(214, 194, 128), true)
	cHdr.Position = UDim2.fromOffset(4, 0)
	for _, cm in ipairs(PathwaySanctumConfig.COUNCIL_MENTORS) do
		local famCopy = cm.family
		makeButton(sc, string.format("#%d %s — %s", cm.alcoveIndex, cm.mentorName, cm.family), UDim2.new(1, -8, 0, 44), Color3.fromRGB(24, 28, 42), cm.accentColor, 11, function()
			meta.mentorFamily = famCopy
			Remotes.getEvent("PathwayAction"):FireServer({ action = "InspectMentor", family = famCopy })
			rerender()
		end)
	end
end

-- 3. Master Apothecary Old Neil 3-Tab Modal (Spinning 3D Oklab Vial, 3:1 Transmute, Compendium & Boss Pity)
function QuestAndApothecaryUI.renderApothecaryModal(
	sc: Instance,
	modalTitle: TextLabel,
	modalSub: TextLabel,
	profile: any,
	rerender: () -> ()
)
	QuestAndApothecaryUI.stopVialSpin()
	local pid = profile and profile.activePathwayId
	local pDef = if pid then PathwayRegistry.get(pid) else nil
	local curSeq = (profile and profile.pathwaySequence) or 9
	local targetSeq = math.max(1, curSeq - 1)
	local seaId = (profile and profile.currentSeaId) or 1
	local seaCeiling = PotionRegistry.getSeaSequenceCeiling(seaId)
	local activeFam = PathwaySanctumConfig.getFamilyForPathway(pid)
	local reagents = (profile and profile.alchemyReagents) or {}
	local vault = (profile and profile.elixirVault) or {}
	local pity = (profile and profile.bossPotionPity) or {}

	modalTitle.Text = "OLD NEIL · ALEMBIC APOTHECARY (#2 GULL-CRY LIGHTHOUSE)"
	modalSub.Text = string.format(
		"Active: %s (Seq %d · %s) · Brewed: %d · Sea %d Ceiling: Seq %d",
		if pDef then pDef.name else "Unawakened Mortal",
		curSeq,
		activeFam,
		(profile and profile.brewedPotionsCareerCount) or 0,
		seaId,
		seaCeiling
	)

	-- 3-Tab Bar
	local compact = isCompactViewport()
	local tabBar = Instance.new("Frame")
	tabBar.Name = "ApothecaryTabBar"
	tabBar.Size = UDim2.new(1, -8, 0, 44)
	tabBar.BackgroundTransparency = 1
	tabBar.Parent = sc
	local tabNames = if compact
		then { "1. BREW", "2. TRANSMUTE", "3. PITY" }
		else { "1. CONCOCT & DRINK", "2. 3:1 TRANSMUTE", "3. COMPENDIUM & PITY" }
	for ti, tLabel in ipairs(tabNames) do
		local tBtn = makeButton(
			tabBar,
			tLabel,
			UDim2.new(0.325, 0, 0, 44),
			if activeApothecaryTab == ti then Color3.fromRGB(72, 168, 162) else Color3.fromRGB(30, 36, 48),
			Color3.fromRGB(214, 214, 216),
			11,
			function()
				activeApothecaryTab = ti
				rerender()
			end
		)
		tBtn.Position = UDim2.new((ti - 1) * 0.335, 0, 0, 0)
	end

	if activeApothecaryTab == 1 then
		local hexA = if pDef and pDef.hex and pDef.hex[1] then pDef.hex[1] else "#D4AF37"
		local hexB = if pDef and pDef.hex and pDef.hex[2] then pDef.hex[2] else "#64DFDF"
		local oklabCol = clampMatteInk(PotionRegistry.computeOklabVialColor(hexA, hexB, 0.5))

		-- Spinning 3D Faceted Potion Vial ViewportFrame (compact-capped <= 92px)
		local vpH = if compact then 88 else 118
		local vp = Instance.new("ViewportFrame")
		vp.Name = "PotionVialViewport"
		vp.Size = UDim2.new(1, -8, 0, vpH)
		vp.BackgroundColor3 = Color3.fromRGB(16, 20, 30)
		vp.Parent = sc
		styleCorner(vp, 8)
		styleBorder(vp, oklabCol, 1.5)

		pcall(function()
			local cam = Instance.new("Camera")
			cam.CFrame = CFrame.lookAt(Vector3.new(0, 1.2, 5.2), Vector3.new(0, 0.3, 0))
			cam.Parent = vp
			vp.CurrentCamera = cam

			local vialModel = Instance.new("Model")
			vialModel.Parent = vp
			local flask = Instance.new("Part")
			flask.Shape = Enum.PartType.Cylinder
			flask.Size = Vector3.new(2.2, 1.6, 1.6)
			flask.CFrame = CFrame.Angles(0, 0, math.rad(90))
			flask.Color = Color3.fromRGB(196, 206, 216)
			flask.Material = Enum.Material.Glass
			flask.Transparency = 0.45
			flask.Anchored = true
			flask.Parent = vialModel
			local liquid = Instance.new("Part")
			liquid.Shape = Enum.PartType.Cylinder
			liquid.Size = Vector3.new(1.5, 1.25, 1.25)
			liquid.CFrame = CFrame.new(0, -0.25, 0) * CFrame.Angles(0, 0, math.rad(90))
			liquid.Color = oklabCol
			liquid.Material = Enum.Material.Neon
			liquid.Anchored = true
			liquid.Parent = vialModel
			local stopper = Instance.new("Part")
			stopper.Size = Vector3.new(0.7, 0.55, 0.7)
			stopper.CFrame = CFrame.new(0, 1.35, 0)
			stopper.Color = Color3.fromRGB(194, 152, 62)
			stopper.Material = Enum.Material.Metal
			stopper.Anchored = true
			stopper.Parent = vialModel

			local ang = 0
			activeSpinConn = RunService.RenderStepped:Connect(function(dt)
				if not vp.Parent then
					QuestAndApothecaryUI.stopVialSpin()
					return
				end
				ang += dt * 1.4
				vialModel:PivotTo(CFrame.Angles(0.18, ang, 0))
			end)
		end)

		local recipe = PotionRegistry.getRecipe(targetSeq)
		if not pid or not recipe or targetSeq < seaCeiling then
			makeLabel(sc, if not pid then "Awaken a Sequence 9 Pathway with Madame Daly (5,000 V|) to unlock brewing." else string.format("Reached Sea %d ceiling (Sequence %d).", seaId, seaCeiling), UDim2.new(1, -8, 0, 44), 12, Color3.fromRGB(214, 184, 96), true)
		else
			local reqChar = PotionRegistry.getCharReagentId(activeFam, recipe.charGrade)
			local potKey = PotionRegistry.getPotionKey(pid, targetSeq)
			local ownedVials = vault[potKey] or 0
			local mas = (profile.masteryArchive and profile.masteryArchive["pathway:" .. pid]) or 1
			makeLabel(sc, string.format("TARGET: %s Sequence %d Potion  (Vials Owned: %d · Mastery: %d/%d)", pDef.name, targetSeq, ownedVials, mas, recipe.masteryReq), UDim2.new(1, -8, 0, 26), 12, oklabCol, true)
			makeLabel(sc, string.format("• %dx %s (Have %d)\n• %dx %s (Have %d)\n• %dx %s (Have %d)\n• Fee: %d V| & %d Tarots",
				recipe.charCount, PotionRegistry.getReagentDisplayName(reqChar), reagents[reqChar] or 0,
				recipe.phialCount, PotionRegistry.getReagentDisplayName(recipe.phialId), reagents[recipe.phialId] or 0,
				recipe.saltCount, PotionRegistry.getReagentDisplayName(recipe.saltId), reagents[recipe.saltId] or 0,
				recipe.veritCost, recipe.tarotCost
			), UDim2.new(1, -8, 0, 74), 11, Color3.fromRGB(198, 208, 216), false)

			local brewBtn = makeButton(sc, string.format("CONCOCT SEQUENCE %d POTION", targetSeq), UDim2.new(1, -8, 0, 44), Color3.fromRGB(58, 168, 152), Color3.fromRGB(214, 214, 216), 13, function()
				Remotes.getEvent("AlchemyAction"):FireServer({ action = "BrewPotion" })
			end)
			brewBtn.Name = "BrewPotionBtn"
			local drinkBtn = makeButton(sc, string.format("DRINK POTION & ASCEND (%d IN VAULT)", ownedVials), UDim2.new(1, -8, 0, 44), if ownedVials > 0 then Color3.fromRGB(204, 152, 48) else Color3.fromRGB(58, 62, 74), Color3.fromRGB(214, 214, 216), 13, function()
				Remotes.getEvent("AlchemyAction"):FireServer({ action = "DrinkPotion" })
			end)
			drinkBtn.Name = "DrinkPotionBtn"
			if ownedVials > 0 then
				drinkBtn:SetAttribute("GamepadPrimaryAction", true)
			else
				brewBtn:SetAttribute("GamepadPrimaryAction", true)
			end
		end

	elseif activeApothecaryTab == 2 then
		local grade = PotionRegistry.getSeaGradeClamp(seaId, if curSeq >= 9 then 8 else math.max(7, curSeq - 1))
		makeLabel(sc, string.format("3:1 Off-Family Characteristic Transmutation (+%d Tarots -> 1x %s Grade %d)", PotionRegistry.TRANSMUTE_TAROT_COST, activeFam, grade), UDim2.new(1, -8, 0, 36), 12, Color3.fromRGB(146, 204, 216), true)
		for _, fam in ipairs(PathwaySanctumConfig.FAMILIES) do
			if fam ~= activeFam then
				local rid = PotionRegistry.getCharReagentId(fam, grade)
				local have = reagents[rid] or 0
				local famCopy = fam
				makeButton(
					sc,
					string.format("TRANSMUTE 3x %s (Have %d) -> 1x %s", PotionRegistry.getReagentDisplayName(rid), have, activeFam),
					UDim2.new(1, -8, 0, 44),
					if have >= 3 then Color3.fromRGB(64, 128, 186) else Color3.fromRGB(36, 42, 54),
					Color3.fromRGB(214, 214, 216),
					11,
					function()
						activeTransmuteFamily = famCopy
						Remotes.getEvent("AlchemyAction"):FireServer({ action = "TransmuteCharacteristic", sourceFamily = famCopy, grade = grade })
					end
				)
			end
		end

	else
		makeLabel(sc, "BOSS FULL-POTION PITY LEDGER (SOFT -> HARD PITY GUARANTEED)", UDim2.new(1, -8, 0, 22), 12, Color3.fromRGB(214, 184, 88), true)
		for s = 8, seaCeiling, -1 do
			local rec = PotionRegistry.getRecipe(s)
			if rec then
				local cnt = pity[tostring(s)] or 0
				makeLabel(sc, string.format("Seq %d Full Potion: Pity %d / %d (Soft %d · Base %.1f%% · %s)", s, cnt, rec.hardPity, rec.softPity, rec.bossDropBaseRate * 100, rec.stationLabel), UDim2.new(1, -8, 0, 22), 11, Color3.fromRGB(198, 208, 216), false)
			end
		end
		makeLabel(sc, string.format("MATCHING FAMILY DROPS (%s):", string.upper(activeFam)), UDim2.new(1, -8, 0, 24), 12, Color3.fromRGB(112, 212, 184), true)
		for _, entry in ipairs(QuestGiverAtlas.ALL) do
			if entry.SeaId == seaId and entry.ArchetypeDropFamily == activeFam then
				makeLabel(sc, string.format("• %s (%s · Grade %d)", entry.IslandDisplayName, entry.NPCDisplayName, entry.CharacteristicGrade or 8), UDim2.new(1, -8, 0, 18), 11, Color3.fromRGB(188, 202, 216), false)
			end
		end
	end
end

return QuestAndApothecaryUI
