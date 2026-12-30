--!strict
-- T06: Flat Pathway Ranks & Elixir Ledger (Linear Rank 9 -> Rank 1, ZERO branching, ZERO skill points).
-- Styled strictly with TarosStyleSheet tags, matte RGB <= 217, TextStrokeTransparency = 1,
-- ApplyStrokeMode.Border, and >= 44px interactive touch targets.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local PathwaysFolder = Shared:WaitForChild("Pathways")
local PathwayRegistry = require(PathwaysFolder:WaitForChild("PathwayRegistry"))
local PathwaySanctumConfig = require(Shared:WaitForChild("PathwaySanctumConfig"))
local PotionRegistry = require(Shared:WaitForChild("PotionRegistry"))
local MoveAwakeningConfig = require(Shared:WaitForChild("MoveAwakeningConfig"))
local DevArsenalConfig = require(Shared:WaitForChild("DevArsenalConfig"))
local Remotes = require(Shared:WaitForChild("Remotes"))

local PathwayRankTabUI = {}
local LINEAR_SLOTS: { string } = { "Z", "X", "C", "V", "F" }

local function makeLabel(ctx: any, parent: Instance, text: string, pos: UDim2, size: UDim2, textSize: number, tag: string, align: Enum.TextXAlignment?, wrap: boolean?): TextLabel
	local lbl = Instance.new("TextLabel")
	lbl.Position = pos
	lbl.Size = size
	lbl.BackgroundTransparency = 1
	lbl.TextXAlignment = align or Enum.TextXAlignment.Left
	lbl.TextWrapped = wrap == true
	lbl.TextTruncate = Enum.TextTruncate.AtEnd
	lbl.TextSize = textSize
	lbl.TextStrokeTransparency = 1
	lbl.Text = text
	lbl.Parent = parent
	ctx.tag(lbl, tag)
	return lbl
end

local function makeBtn(ctx: any, parent: Instance, name: string, text: string, size: UDim2, tag: string, strokeCol: Color3?, onClick: () -> ()): TextButton
	local btn = Instance.new("TextButton")
	btn.Name = name
	btn.Size = size
	btn.TextSize = 11
	btn.TextWrapped = true
	btn.TextStrokeTransparency = 1
	btn.Text = text
	btn.Parent = parent
	ctx.styleCorner(btn, 6)
	local s = Instance.new("UIStroke")
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Thickness = 1.2
	if strokeCol then
		s.Color = ctx.clampMatteInk(strokeCol)
	else
		s.Color = Color3.fromRGB(72, 82, 106)
	end
	s.Parent = btn
	ctx.tag(btn, tag)
	btn.MouseButton1Click:Connect(onClick)
	return btn
end

local function pinSeagullLighthouse() Remotes.getEvent("SeaMapBoardAction"):FireServer({ action = "PinWaypoint", islandId = "seagull_lighthouse" }) end

local function isTrialToggleOn(profile: any, trial: any): boolean
	local t = profile.awakenedMoveToggles
	if typeof(t) == "table" and typeof(t[trial.sourceId]) == "table" and typeof(t[trial.sourceId][trial.slotKey]) == "boolean" then return t[trial.sourceId][trial.slotKey] end
	return true
end

local function resolveSlotMove(path: any, curRank: number, slot: string): (string, number)
	local best, firstRank, found = "Locked", 9, false
	for s = 9, 1, -1 do
		local entry = path.ranks and path.ranks[s]
		local mv = entry and entry.moves and entry.moves[slot]
		if typeof(mv) == "string" and mv ~= "" then
			if not found then
				found = true
				firstRank = s
				best = mv
			elseif curRank <= s then
				best = mv
			end
		end
	end
	return best, firstRank
end

local function renderRankStrip(ctx: any, parent: Instance, curRank: number, seaCeiling: number, showRank0: boolean)
	local strip = Instance.new("Frame")
	strip.Name = "PathwayRankPillStrip"
	strip.Size = UDim2.new(1, -8, 0, 36)
	strip.BorderSizePixel = 0
	strip.Parent = parent
	ctx.styleCorner(strip, 6)
	ctx.tag(strip, "TarosSurface")
	ctx.tag(strip, "TarosAccentStroke")
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 4)
	pad.PaddingRight = UDim.new(0, 4)
	pad.PaddingTop = UDim.new(0, 4)
	pad.PaddingBottom = UDim.new(0, 4)
	pad.Parent = strip
	local lay = Instance.new("UIListLayout")
	lay.FillDirection = Enum.FillDirection.Horizontal
	lay.HorizontalAlignment = Enum.HorizontalAlignment.Center
	lay.VerticalAlignment = Enum.VerticalAlignment.Center
	lay.Padding = UDim.new(0, 3)
	lay.SortOrder = Enum.SortOrder.LayoutOrder
	lay.Parent = strip

	local minR = if showRank0 then 0 else 1
	local count = 10 - minR
	for r = 9, minR, -1 do
		local locked = (r < seaCeiling and r > 0)
		local pill = Instance.new("TextLabel")
		pill.Name = "RankPill_" .. tostring(r)
		pill.LayoutOrder = 10 - r
		pill.Size = UDim2.new(1 / count, -3, 1, 0)
		pill.TextSize = 10
		pill.TextStrokeTransparency = 1
		pill.Text = if r == 0 then "R0*" elseif locked then ("R" .. tostring(r) .. "x") else ("R" .. tostring(r))
		pill.Parent = strip
		ctx.styleCorner(pill, 4)
		if curRank == r then
			ctx.tag(pill, "TarosButtonPrimary")
			ctx.tag(pill, "TarosAccentStroke")
		elseif curRank <= r then
			ctx.tag(pill, "TarosPanel")
			ctx.tag(pill, "TarosTitle")
		else
			ctx.tag(pill, "TarosPanelAlt")
			ctx.tag(pill, "TarosCaption")
		end
	end
end

local function renderTrialRow(ctx: any, parent: Instance, p: any, trial: any, accentCol: Color3)
	local active = isTrialToggleOn(p, trial)
	local row = Instance.new("Frame")
	row.Name = "AwakeningRow_" .. trial.sourceId .. "_" .. trial.slotKey
	row.Size = UDim2.new(1, -8, 0, 56)
	row.Parent = parent
	ctx.styleCorner(row, 6)
	ctx.tag(row, "TarosPanel")
	ctx.tag(row, "TarosAccentStroke")
	local kindTag = if trial.sourceType == "herb" then "HERB" else "PATH"
	makeLabel(
		ctx,
		row,
		string.format("[%s %s] %s · %s", kindTag, trial.slotKey, if active then trial.awakenedTitle else trial.moveName, if active then "Awakened Active" else "Base Form"),
		UDim2.fromOffset(10, 6),
		UDim2.new(1, -138, 1, -12),
		11,
		if active then "TarosTitle" else "TarosCaption",
		Enum.TextXAlignment.Left,
		true
	)
	local btn = makeBtn(
		ctx,
		row,
		"ToggleAwakened_" .. trial.slotKey,
		if active then "[* AWAKENED]" else "[BASE]",
		UDim2.fromOffset(118, 44),
		if active then "TarosButtonPrimary" else "TarosButton",
		if active then accentCol else nil,
		function()
			Remotes.getEvent("GenreAction"):FireServer({
				action = "ToggleMoveAwakened",
				moveKey = trial.moveKey,
				sourceType = trial.sourceType,
				sourceId = trial.sourceId,
				slotKey = trial.slotKey,
				enabled = not active,
			})
		end
	)
	btn.Position = UDim2.new(1, -124, 0.5, -22)
end

function PathwayRankTabUI.render(ctx: any)
	local refs = ctx.getModalRefs()
	local modalContent, modalTitle, modalSub = refs.modalContent, refs.modalTitle, refs.modalSub
	ctx.clearChildren(modalContent)
	local state = ctx.getLatestState()
	local p = state and state.profile
	if not p then return end

	local sc = ctx.makeScroller(modalContent)
	local isAuthDev = (state.isAuthorizedDev == true)
	local seaId = math.floor(tonumber(p.currentSeaId) or 1)
	local seaCeiling = PotionRegistry.getSeaRankCeiling(seaId)

	if not p.activePathwayId then
		modalTitle.Text = "PATHWAY RANKS · UNAWAKENED MORTAL"
		modalSub.Text = string.format("Sea %d Ceiling: Rank %d · Madam Clara on #2 Seagull Lighthouse (%d V|).", seaId, seaCeiling, PathwaySanctumConfig.PATHWAY_INITIATION_COST_VERITS)
		renderRankStrip(ctx, sc, 10, seaCeiling, isAuthDev)
		makeBtn(
			ctx,
			sc,
			"PathwayInitiateBtn",
			string.format("AWAKEN RANK 9 (%d V|)", PathwaySanctumConfig.PATHWAY_INITIATION_COST_VERITS),
			UDim2.new(1, -8, 0, 48),
			"TarosButtonPrimary",
			nil,
			function() Remotes.getEvent("PathwayAction"):FireServer({ action = "Initiate" }) end
		)
		makeBtn(ctx, sc, "PinLighthouseBtn", "[PIN #2 SEAGULL LIGHTHOUSE]", UDim2.new(1, -8, 0, 44), "TarosButton", nil, pinSeagullLighthouse)
		makeBtn(ctx, sc, "PathwaySailSanctumBtn", "SAIL TO #2 SEAGULL LIGHTHOUSE", UDim2.new(1, -8, 0, 44), "TarosButton", nil, function()
			Remotes.getEvent("HarborAction"):FireServer({ action = "WarpIsland", islandId = "seagull_lighthouse" })
			ctx.closeModal()
		end)
		return
	end

	if DevArsenalConfig.isDeveloperPathway(p.activePathwayId) and isAuthDev then
		local devCfg: { [string]: any } = DevArsenalConfig :: any
		local dp = devCfg.GRAY_FOG_PATHWAY_DEF or devCfg.SKY_CROWN_PATHWAY_DEF
		modalTitle.Text = string.upper(dp.name) .. " · RANK 0 DEV CROWN"
		modalSub.Text = dp.passive
		renderRankStrip(ctx, sc, 0, seaCeiling, true)
		local txt = string.format("M1: %s\n[Z] %s | [X] %s | [C] %s | [V] %s | [F] %s | [G] %s", dp.m1Mod.name, dp.moves.Z, dp.moves.X, dp.moves.C, dp.moves.V, dp.moves.F, dp.moves.G)
		local card = Instance.new("Frame")
		card.Size = UDim2.new(1, -8, 0, 76)
		card.Parent = sc
		ctx.styleCorner(card, 6)
		ctx.tag(card, "TarosPanel")
		ctx.tag(card, "TarosAccentStroke")
		makeLabel(ctx, card, txt, UDim2.fromOffset(10, 8), UDim2.new(1, -20, 1, -16), 11, "TarosTitle", Enum.TextXAlignment.Left, true)
		return
	end

	local path = PathwayRegistry.get(p.activePathwayId)
	if not path then return end

	local mastery = (p.masteryArchive and p.masteryArchive["pathway:" .. path.id]) or 1
	local curRank = math.clamp(math.floor(tonumber(p.pathwayRank) or 9), 0, 9)
	local targetRank = curRank - 1
	local col = ctx.clampMatteInk(PathwayRegistry.hexToColor3(path.hex[1]))
	local rankTitle = if path.ranks[curRank] then path.ranks[curRank].title else ("Rank " .. tostring(curRank))
	modalTitle.Text = string.format("%s · PATHWAY RANKS & ELIXIR LEDGER", string.upper(path.name))
	modalSub.Text = string.format("Rank %d (%s) · Sea %d Cap: Rank %d · %s", curRank, rankTitle, seaId, seaCeiling, path.passive)

	-- 1. Linear Rank 9 -> Rank 1 Top Strip
	renderRankStrip(ctx, sc, curRank, seaCeiling, isAuthDev)

	-- 2. Soul Readiness & Elixir Card
	local card = Instance.new("Frame")
	card.Name = "SoulReadinessCard"
	card.Size = UDim2.new(1, -8, 0, 148)
	card.Parent = sc
	ctx.styleCorner(card, 8)
	ctx.tag(card, "TarosPanel")
	ctx.tag(card, "TarosAccentStroke")
	makeLabel(ctx, card, string.format("%s · %s", string.upper(path.name), PathwaySanctumConfig.getFamilyForPathway(path.id)), UDim2.fromOffset(10, 8), UDim2.new(1, -20, 0, 18), 12, "TarosTitle")

	local barBg = Instance.new("Frame")
	barBg.Name = "PathwayMasteryBar"
	barBg.Position = UDim2.fromOffset(10, 30)
	barBg.Size = UDim2.new(1, -20, 0, 22)
	barBg.BorderSizePixel = 0
	barBg.Parent = card
	ctx.styleCorner(barBg, 5)
	ctx.tag(barBg, "TarosSurface")
	local barFill = Instance.new("Frame")
	barFill.Size = UDim2.fromScale(math.clamp(mastery / 600, 0, 1), 1)
	barFill.BorderSizePixel = 0
	barFill.Parent = barBg
	ctx.styleCorner(barFill, 5)
	ctx.tag(barFill, "BarMastery")
	makeLabel(ctx, barBg, string.format("Pathway Mastery: %d / 600", mastery), UDim2.fromOffset(0, 0), UDim2.fromScale(1, 1), 10, "TarosTitle", Enum.TextXAlignment.Center)

	local recipe = if targetRank >= 1 then PotionRegistry.getRecipe(targetRank) else nil
	local potKey = if targetRank >= 1 then PotionRegistry.getPotionKey(path.id, targetRank) else "MAX"
	local bottles = if p.elixirVault and targetRank >= 1 then (tonumber(p.elixirVault[potKey]) or 0) else 0
	local tunePct = math.floor((tonumber(p.rank7MasteryPct) or 0) + 0.5)
	local tunePrin = PathwayRegistry.getTuningPrinciple(path.id, curRank)
	local readyMas = if recipe then (mastery >= recipe.masteryReq) else false
	local readyTune = if recipe then ((recipe.tuningReq or 0) <= 0 or tunePct >= recipe.tuningReq) else false
	local readyAll = (bottles > 0 and readyMas and readyTune and targetRank >= seaCeiling)
	local status = if targetRank < seaCeiling
		then string.format("Sea %d Ceiling Reached (Rank %d) · Next Sea unlocks Rank %d", seaId, seaCeiling, math.max(1, seaCeiling - 1))
		elseif recipe then string.format("Focus Readiness: %s (Mas %d/%d · Focus %d%%) · %s: %d bottle(s)", if readyMas and readyTune then "READY" else "TRAINING", mastery, recipe.masteryReq, tunePct, potKey, bottles)
		else "Apex Rank Reached"
	makeLabel(ctx, card, if tunePrin then (status .. "\nFocus Goal: " .. tunePrin.principle) else status, UDim2.fromOffset(10, 56), UDim2.new(1, -20, 0, 34), 10, "TarosCaption", Enum.TextXAlignment.Left, true)

	local drinkBtn = makeBtn(
		ctx,
		card,
		"DrinkSequencePotionBtn",
		"[DRINK RANK POTION]",
		UDim2.new(0.5, -14, 0, 44),
		if readyAll then "TarosButtonPrimary" else "TarosButton",
		col,
		function() Remotes.getEvent("AlchemyAction"):FireServer({ action = "DrinkPotion" }) end
	)
	drinkBtn.Position = UDim2.new(0, 10, 1, -52)
	local pinBtn = makeBtn(ctx, card, "PinSeagullBtn", "[PIN #2 SEAGULL LIGHTHOUSE]", UDim2.new(0.5, -14, 0, 44), "TarosButton", nil, pinSeagullLighthouse)
	pinBtn.Position = UDim2.new(0.5, 4, 1, -52)

	-- 3. Flat Move & Awakening Ledger (Z, X, C, V, F + cleared Rank V (*) trials)
	ctx.addHeader(sc, "FLAT MOVE & AWAKENING LEDGER (Z, X, C, V, F)", nil, 22)
	local skillUnlocks: { [string]: number } = PathwayRegistry.SEA1_SKILL_UNLOCKS :: any
	for _, slot in ipairs(LINEAR_SLOTS) do
		local mvName, reqRank = resolveSlotMove(path, curRank, slot)
		local masReq = skillUnlocks[slot] or ((9 - reqRank) * 50)
		local unlocked = (curRank <= reqRank) or (mastery >= masReq)
		local row = Instance.new("Frame")
		row.Name = "LinearMoveRow_" .. slot
		row.Size = UDim2.new(1, -8, 0, 44)
		row.Parent = sc
		ctx.styleCorner(row, 6)
		ctx.tag(row, if unlocked then "TarosPanel" else "TarosPanelAlt")
		makeLabel(
			ctx,
			row,
			string.format("[%s] %s · %s (Rank %d · Mas %d)", slot, mvName, if unlocked then "UNLOCKED" else "LOCKED", reqRank, masReq),
			UDim2.fromOffset(10, 4),
			UDim2.new(1, -20, 1, -8),
			11,
			if unlocked then "TarosTitle" else "TarosCaption"
		)
	end

	local awakenedMap, seen, count = p.awakenedMoves or {}, {} :: { [string]: boolean }, 0
	for _, trial in ipairs(MoveAwakeningConfig.getTrialsForSource("pathway", path.id)) do
		if awakenedMap[trial.moveKey] == true and not seen[trial.moveKey] then
			seen[trial.moveKey] = true
			count += 1
			renderTrialRow(ctx, sc, p, trial, col)
		end
	end
	if typeof(p.activeHerbId) == "string" and p.activeHerbId ~= "" then
		for _, trial in ipairs(MoveAwakeningConfig.getTrialsForSource("herb", p.activeHerbId)) do
			if awakenedMap[trial.moveKey] == true and not seen[trial.moveKey] then
				seen[trial.moveKey] = true
				count += 1
				renderTrialRow(ctx, sc, p, trial, col)
			end
		end
	end
	if count == 0 then ctx.addLabel(sc, "No Rank V (*) Awakening Trials cleared yet. Clear any of the 18 open-world trials to toggle [* AWAKENED] <-> [BASE].", 30, "TarosCaption") end
end

return PathwayRankTabUI
