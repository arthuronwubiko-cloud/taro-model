--!strict
-- Single-Pathway Sacred Development Tree Modal (Rank 9 -> Rank 1) + #2 Gull-Cry Lighthouse Guidance
-- Uses TarosStyleSheet tags for zero-rebuild theme swapping and matte RGB <= 217 styling.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local PathwaysFolder = Shared:WaitForChild("Pathways")
local PathwayRegistry = require(PathwaysFolder:WaitForChild("PathwayRegistry"))
local PathwaySanctumConfig = require(Shared:WaitForChild("PathwaySanctumConfig"))
local DevArsenalConfig = require(Shared:WaitForChild("DevArsenalConfig"))
local Remotes = require(Shared:WaitForChild("Remotes"))

local PathwayTreeTabUI = {}

function PathwayTreeTabUI.render(ctx: any)
	local refs = ctx.getModalRefs()
	local modalContent = refs.modalContent
	local modalTitle = refs.modalTitle
	local modalSub = refs.modalSub

	ctx.clearChildren(modalContent)
	local state = ctx.getLatestState()
	local p = state and state.profile
	if not p then
		return
	end

	local sc = ctx.makeScroller(modalContent)
	if not p.activePathwayId then
		modalTitle.Text = "UNAWAKENED MORTAL · #2 GULL-CRY LIGHTHOUSE"
		modalSub.Text = string.format(
			"Visit Madam Clara on Island #2 Seagull Lighthouse for your %d V| Rank 9 Initiation (1/30 Equal Odds).",
			PathwaySanctumConfig.PATHWAY_INITIATION_COST_VERITS
		)

		local initBtn = Instance.new("TextButton")
		initBtn.Name = "PathwayInitiateBtn"
		initBtn.Size = UDim2.new(1, -8, 0, 48)
		initBtn.TextSize = 14
		initBtn.TextWrapped = true
		initBtn.TextStrokeTransparency = 1
		initBtn.Text = string.format(
			"AWAKEN RANK 9 (%d V| — AT #2 GULL-CRY LIGHTHOUSE)",
			PathwaySanctumConfig.PATHWAY_INITIATION_COST_VERITS
		)
		initBtn.Parent = sc
		ctx.styleCorner(initBtn, 8)
		ctx.styleStroke(initBtn, Color3.fromRGB(198, 146, 216), 1.2)
		ctx.tag(initBtn, "TarosButton")
		initBtn.MouseButton1Click:Connect(function()
			Remotes.getEvent("PathwayAction"):FireServer({ action = "Initiate" })
		end)

		local sailBtn = Instance.new("TextButton")
		sailBtn.Name = "PathwaySailSanctumBtn"
		sailBtn.Size = UDim2.new(1, -8, 0, 46)
		sailBtn.TextSize = 14
		sailBtn.TextWrapped = true
		sailBtn.TextStrokeTransparency = 1
		sailBtn.Text = "SAIL TO #2 GULL-CRY LIGHTHOUSE"
		sailBtn.Parent = sc
		ctx.styleCorner(sailBtn, 8)
		ctx.styleStroke(sailBtn, Color3.fromRGB(186, 148, 52), 1.2)
		ctx.tag(sailBtn, "TarosButtonPrimary")
		sailBtn.MouseButton1Click:Connect(function()
			Remotes.getEvent("HarborAction"):FireServer({ action = "WarpIsland", islandId = "gull_cry_lighthouse" })
			ctx.closeModal()
		end)
		return
	end

	if DevArsenalConfig.isDeveloperPathway(p.activePathwayId) then
		local dp = DevArsenalConfig.GRAY_FOG_PATHWAY_DEF
		modalTitle.Text = string.upper(dp.name) .. " (#31 · RANK 0 DEV CROWN)"
		modalSub.Text = dp.passive

		local info = Instance.new("TextLabel")
		info.Size = UDim2.new(1, -8, 0, 0)
		info.AutomaticSize = Enum.AutomaticSize.Y
		info.TextSize = 12
		info.TextWrapped = true
		info.TextXAlignment = Enum.TextXAlignment.Left
		info.TextStrokeTransparency = 1
		info.Text = string.format(
			"M1: %s\n[Z] %s\n[X] %s (30.0s Stasis)\n[C] %s (Safe Kick)\n[V] %s\n[F] %s\n[G] %s",
			dp.m1Mod.name, dp.moves.Z, dp.moves.X, dp.moves.C, dp.moves.V, dp.moves.F, dp.moves.G
		)
		info.Parent = sc
		local infoLim = Instance.new("UISizeConstraint")
		infoLim.MinSize = Vector2.new(0, 120)
		infoLim.Parent = info
		local infoPad = Instance.new("UIPadding")
		infoPad.PaddingLeft = UDim.new(0, 8)
		infoPad.PaddingRight = UDim.new(0, 8)
		infoPad.PaddingTop = UDim.new(0, 8)
		infoPad.PaddingBottom = UDim.new(0, 8)
		infoPad.Parent = info
		ctx.styleCorner(info, 8)
		ctx.styleStroke(info, ctx.clampMatteInk(dp.accentColor), 1.6)
		ctx.tag(info, "TarosCard")
		ctx.tag(info, "TarosBody")
		info.TextColor3 = ctx.clampMatteInk(dp.primaryColor)
		return
	end

	local path = PathwayRegistry.get(p.activePathwayId)
	if not path then
		return
	end
	local mastery = p.masteryArchive["pathway:" .. path.id] or 1
	local curRank = p.pathwayRank or 9
	local col = ctx.clampMatteInk(PathwayRegistry.hexToColor3(path.hex[1]))

	modalTitle.Text = string.upper(path.name) .. " · RANK DEVELOPMENT (RANK 9 -> 1)"
	modalSub.Text = string.format(
		"Current: Rank %d (%s) · Mastery: %d · Passive: %s",
		curRank,
		path.ranks[curRank] and path.ranks[curRank].title or "",
		mastery,
		path.passive
	)

	-- Mastery Progress Bar toward next Rank
	local nextRank = math.max(1, curRank - 1)
	local nextReq = (9 - nextRank) * 50
	local progRatio = if curRank <= 1 then 1 else math.clamp(mastery / math.max(1, nextReq), 0, 1)

	local progBg = Instance.new("Frame")
	progBg.Name = "PathwayMasteryBar"
	progBg.Size = UDim2.new(1, -8, 0, 28)
	progBg.BorderSizePixel = 0
	progBg.Parent = sc
	ctx.styleCorner(progBg, 6)
	ctx.styleStroke(progBg, col, 1.2)
	ctx.tag(progBg, "TarosPanelAlt")

	local progFill = Instance.new("Frame")
	progFill.Size = UDim2.fromScale(progRatio, 1)
	progFill.BorderSizePixel = 0
	progFill.Parent = progBg
	ctx.styleCorner(progFill, 5)
	ctx.tag(progFill, "BarMastery")

	local progTxt = Instance.new("TextLabel")
	progTxt.Size = UDim2.fromScale(1, 1)
	progTxt.BackgroundTransparency = 1
	progTxt.TextSize = 11
	progTxt.TextStrokeTransparency = 1
	progTxt.Text = if curRank <= 1
		then string.format("MAX RANK REACHED · Mastery %d", mastery)
		else string.format("Mastery %d / %d -> Rank %d", mastery, nextReq, nextRank)
	progTxt.Parent = progBg
	ctx.tag(progTxt, "TarosBody")

	local m1Box = Instance.new("TextLabel")
	m1Box.Size = UDim2.new(1, -8, 0, 0)
	m1Box.AutomaticSize = Enum.AutomaticSize.Y
	m1Box.TextSize = 12
	m1Box.TextXAlignment = Enum.TextXAlignment.Left
	m1Box.TextWrapped = true
	m1Box.TextStrokeTransparency = 1
	m1Box.Text = string.format("M1 MODIFIER [%s]: %s", path.m1Mod.name, path.m1Mod.desc)
	m1Box.Parent = sc
	local m1Lim = Instance.new("UISizeConstraint")
	m1Lim.MinSize = Vector2.new(0, 48)
	m1Lim.Parent = m1Box
	local m1Pad = Instance.new("UIPadding")
	m1Pad.PaddingLeft = UDim.new(0, 10)
	m1Pad.PaddingRight = UDim.new(0, 10)
	m1Pad.PaddingTop = UDim.new(0, 8)
	m1Pad.PaddingBottom = UDim.new(0, 8)
	m1Pad.Parent = m1Box
	ctx.styleCorner(m1Box, 6)
	ctx.styleStroke(m1Box, col, 1.4)
	ctx.tag(m1Box, "TarosCard")
	ctx.tag(m1Box, "TarosBody")
	m1Box.TextColor3 = col

	for s = 9, 1, -1 do
		local info = path.ranks[s]
		local reached = curRank <= s
		local card = Instance.new("Frame")
		card.Name = "PathwayRankCard_" .. tostring(s)
		card.Size = UDim2.new(1, -8, 0, 0)
		card.AutomaticSize = Enum.AutomaticSize.Y
		card.Parent = sc
		local cLim = Instance.new("UISizeConstraint")
		cLim.MinSize = Vector2.new(0, 48)
		cLim.Parent = card
		local cPad = Instance.new("UIPadding")
		cPad.PaddingLeft = UDim.new(0, 12)
		cPad.PaddingRight = UDim.new(0, 12)
		cPad.PaddingTop = UDim.new(0, 8)
		cPad.PaddingBottom = UDim.new(0, 8)
		cPad.Parent = card
		ctx.styleCorner(card, 6)
		ctx.tag(card, if curRank == s then "TarosPanelAlt" else "TarosCard")
		if reached then
			ctx.styleStroke(card, col, if curRank == s then 2.2 else 1.2)
		end

		local moveParts: { string } = {}
		for k, v in pairs(info.moves) do
			table.insert(moveParts, k .. ": " .. v)
		end

		local lbl = Instance.new("TextLabel")
		lbl.Position = UDim2.fromOffset(0, 0)
		lbl.Size = UDim2.new(1, 0, 0, 0)
		lbl.AutomaticSize = Enum.AutomaticSize.Y
		lbl.BackgroundTransparency = 1
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.TextWrapped = true
		lbl.TextSize = 12
		lbl.TextStrokeTransparency = 1
		lbl.Text = string.format("Rank %d · %s (Mas.%d) — %s", s, info.title, (9 - s) * 50, table.concat(moveParts, " | "))
		lbl.Parent = card
		ctx.tag(lbl, if curRank == s then "TarosTitle" elseif reached then "TarosBody" else "TarosCaption")
	end
end

return PathwayTreeTabUI
