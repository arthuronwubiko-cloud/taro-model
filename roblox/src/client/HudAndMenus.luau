--!strict
-- Refined Blox Fruits-inspired HUD + Visual Radial Constellation Skill Tree
-- + Sacred Single-Pathway Development Tree + Grid Inventory + Proximity-Gated Forge/Kiln/Harbor

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Islands = require(Shared:WaitForChild("Islands"))
local Pathways = require(Shared:WaitForChild("Pathways"))
local SkillTree = require(Shared:WaitForChild("SkillTree"))
local WeaponsAndForging = require(Shared:WaitForChild("WeaponsAndForging"))
local Remotes = require(Shared:WaitForChild("Remotes"))

local HudAndMenus = {}

local latestState: any = nil
local activeModalName: string? = nil
local activeStationPos: Vector3? = nil
local selectedSkillNodeId: string = "c_root"

-- HUD refs
local screenGui: ScreenGui
local islandBanner: TextLabel
local bossFrame: Frame
local bossTitle: TextLabel
local bossHpFill: Frame
local bossHpText: TextLabel
local toastLabel: TextLabel

-- Bottom-Left Blox Fruits HUD refs
local goldLabel: TextLabel
local spLabel: TextLabel
local levelValueLabel: TextLabel
local energyFill: Frame
local energyText: TextLabel
local xpFill: Frame
local xpText: TextLabel
local hpFill: Frame
local hpText: TextLabel
local stamFill: Frame
local stamText: TextLabel

-- Bottom-Right Moveset Panel refs
local moveSeqLabel: TextLabel
local movePathLabel: TextLabel
local moveZLabel: TextLabel
local moveXLabel: TextLabel
local moveCLabel: TextLabel
local moveAuraLabel: TextLabel

-- Modal refs
local modalBackdrop: Frame
local modalFrame: Frame
local modalTitle: TextLabel
local modalSub: TextLabel
local modalContent: Frame

local PILLAR_COLORS: { [string]: Color3 } = {
	combat   = Color3.fromRGB(238, 102, 72),
	grapple  = Color3.fromRGB(78, 212, 138),
	waypoint = Color3.fromRGB(82, 186, 255),
	arcane   = Color3.fromRGB(178, 112, 255),
	aura     = Color3.fromRGB(248, 206, 82),
}

local function styleCorner(inst: GuiObject, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = inst
end

local function styleStroke(inst: GuiObject, color: Color3, thickness: number?)
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness or 1.5
	s.Parent = inst
end

local function clearChildren(container: Instance)
	for _, child in ipairs(container:GetChildren()) do
		child:Destroy()
	end
end

local function drawLine(parent: Instance, p1: Vector2, p2: Vector2, color: Color3, thickness: number, transparency: number?)
	local diff = p2 - p1
	local len = diff.Magnitude
	if len < 1 then
		return
	end
	local mid = (p1 + p2) * 0.5
	local line = Instance.new("Frame")
	line.Name = "Edge"
	line.AnchorPoint = Vector2.new(0.5, 0.5)
	line.Position = UDim2.fromOffset(mid.X, mid.Y)
	line.Size = UDim2.fromOffset(len, thickness)
	line.Rotation = math.deg(math.atan2(diff.Y, diff.X))
	line.BackgroundColor3 = color
	line.BackgroundTransparency = transparency or 0
	line.BorderSizePixel = 0
	line.ZIndex = 2
	line.Parent = parent
end

-- =========================================================================
-- 1. RADIAL CONSTELLATION SKILL TREE (Matches reference image_4 & image_5)
-- =========================================================================
local function computeConstellationPositions(canvasW: number, canvasH: number): { [string]: Vector2 }
	local cx = canvasW * 0.5
	local cy = canvasH * 0.5
	local maxR = math.min(canvasW, canvasH) * 0.43
	local positions: { [string]: Vector2 } = {}

	-- 5 Pillars radiating outward at 72-degree intervals
	local branchAngles = {
		combat = -math.pi * 0.5,
		grapple = -math.pi * 0.5 + math.rad(72),
		waypoint = -math.pi * 0.5 + math.rad(144),
		arcane = -math.pi * 0.5 + math.rad(216),
		aura = -math.pi * 0.5 + math.rad(288),
	}

	-- Local layout offsets (radiusFraction, angleOffsetDeg) for the 9 nodes in each pillar
	local slotOffsets: { { r: number, a: number } } = {
		{ r = 0.28, a = 0 },     -- 1: Tier 1 Root
		{ r = 0.50, a = -15 },   -- 2: Tier 2 Left Fork
		{ r = 0.50, a = 15 },    -- 3: Tier 2 Right Fork
		{ r = 0.74, a = -24 },   -- 4: Tier 3 Left-Outer
		{ r = 0.74, a = -7 },    -- 5: Tier 3 Left-Inner
		{ r = 0.74, a = 7 },     -- 6: Tier 3 Right-Inner
		{ r = 0.74, a = 24 },    -- 7: Tier 3 Right-Outer
		{ r = 0.96, a = -15 },   -- 8: Tier 4 Left Keystone
		{ r = 0.96, a = 15 },    -- 9: Tier 4 Right Keystone
	}

	local branchNodeOrders: { [string]: { string } } = {
		combat   = { "c_root", "c_heavy", "c_brawler", "c_breaker", "c_slam", "c_parry", "c_dodge", "c_key_titan", "c_key_duelist" },
		grapple  = { "g_root", "g_zip", "g_glide", "g_cyclone", "g_snare", "g_reach", "g_wall", "g_key_reaper", "g_key_wind" },
		waypoint = { "w_root", "w_blink", "w_anchor", "w_blink_cd", "w_blink_dmg", "w_compass", "w_recall", "w_key_void", "w_key_omni" },
		arcane   = { "p_root", "p_distort", "p_weave", "p_domain", "p_overload", "p_siphon", "p_alchemy", "p_key_cataclysm", "p_key_archon" },
		aura     = { "a_root", "a_arm_power", "a_obs_sense", "a_arm_break", "a_armor_mast", "a_blood_cd", "a_diplomat", "a_key_sovereign", "a_key_sage" },
	}

	for branchId, ids in pairs(branchNodeOrders) do
		local baseAngle = branchAngles[branchId]
		for i, nodeId in ipairs(ids) do
			local slot = slotOffsets[i]
			local ang = baseAngle + math.rad(slot.a)
			local r = maxR * slot.r
			positions[nodeId] = Vector2.new(cx + math.cos(ang) * r, cy + math.sin(ang) * r)
		end
	end

	return positions
end

local function renderSkillTreeModal()
	clearChildren(modalContent)
	local profile = latestState and latestState.profile
	local sp = if profile then profile.skillPoints else 0
	local gold = if profile then profile.gold else 0
	local unlocked = if profile then profile.unlockedSkills else {}
	local bonuses = SkillTree.computeBonuses(unlocked)

	local unlockedCount = 0
	for _, v in pairs(unlocked) do
		if v then unlockedCount += 1 end
	end

	modalTitle.Text = "ASTRAL CONSTELLATION SKILL TREE"
	modalSub.Text = string.format("Skill Points: %d  ·  Illuminated: %d / 45  ·  Gold: %dg  ·  Click any star node to inspect & unlock", sp, unlockedCount, gold)

	-- Left 66%: Radial Star-Map Canvas
	local canvasW, canvasH = 540, 440
	local canvas = Instance.new("Frame")
	canvas.Size = UDim2.fromOffset(canvasW, canvasH)
	canvas.Position = UDim2.fromOffset(0, 0)
	canvas.BackgroundColor3 = Color3.fromRGB(11, 14, 24)
	canvas.ClipsDescendants = true
	canvas.Parent = modalContent
	styleCorner(canvas, 10)
	styleStroke(canvas, Color3.fromRGB(58, 66, 94), 1.5)

	-- Subtle starry background dots
	for i = 1, 28 do
		local dot = Instance.new("Frame")
		dot.Size = UDim2.fromOffset(2, 2)
		dot.Position = UDim2.fromOffset((i * 73) % (canvasW - 10) + 5, (i * 41) % (canvasH - 10) + 5)
		dot.BackgroundColor3 = Color3.fromRGB(180, 196, 240)
		dot.BackgroundTransparency = 0.65
		dot.BorderSizePixel = 0
		dot.ZIndex = 1
		dot.Parent = canvas
	end

	local centerPos = Vector2.new(canvasW * 0.5, canvasH * 0.5)
	local positions = computeConstellationPositions(canvasW, canvasH)

	-- Central Arcane Seal
	local seal = Instance.new("Frame")
	seal.AnchorPoint = Vector2.new(0.5, 0.5)
	seal.Position = UDim2.fromOffset(centerPos.X, centerPos.Y)
	seal.Size = UDim2.fromOffset(58, 58)
	seal.BackgroundColor3 = Color3.fromRGB(24, 26, 42)
	seal.ZIndex = 4
	seal.Parent = canvas
	styleCorner(seal, 29)
	styleStroke(seal, Color3.fromRGB(245, 206, 98), 2.5)

	local sealTxt = Instance.new("TextLabel")
	sealTxt.Size = UDim2.fromScale(1, 1)
	sealTxt.BackgroundTransparency = 1
	sealTxt.Font = Enum.Font.GothamBlack
	sealTxt.TextSize = 11
	sealTxt.TextColor3 = Color3.fromRGB(248, 218, 118)
	sealTxt.Text = tostring(sp) .. " SP"
	sealTxt.ZIndex = 5
	sealTxt.Parent = seal

	-- Draw connecting constellation edges
	for nodeId, node in pairs(SkillTree.NODES) do
		local p2 = positions[nodeId]
		if not p2 then continue end
		local col = PILLAR_COLORS[node.branch] or Color3.fromRGB(200, 200, 220)
		local isNodeUnlocked = unlocked[nodeId] == true

		if #node.requires == 0 then
			drawLine(canvas, centerPos, p2, if isNodeUnlocked then col else Color3.fromRGB(58, 66, 86), if isNodeUnlocked then 3 else 1.5, if isNodeUnlocked then 0.1 else 0.45)
		else
			for _, reqId in ipairs(node.requires) do
				local p1 = positions[reqId]
				if p1 then
					local bothUnlocked = isNodeUnlocked and (unlocked[reqId] == true)
					drawLine(canvas, p1, p2, if bothUnlocked then col else Color3.fromRGB(52, 58, 76), if bothUnlocked then 3 else 1.5, if bothUnlocked then 0.05 else 0.5)
				end
			end
		end
	end

	-- Draw all 45 clickable circular medallion nodes
	for nodeId, node in pairs(SkillTree.NODES) do
		local pos = positions[nodeId]
		if not pos then continue end
		local isUnlocked = unlocked[nodeId] == true
		local canUnlock = SkillTree.canUnlock(nodeId, unlocked, sp)
		local col = PILLAR_COLORS[node.branch] or Color3.fromRGB(220, 220, 230)
		local sz = if node.keystone then 26 else 20

		local btn = Instance.new("TextButton")
		btn.Name = nodeId
		btn.AnchorPoint = Vector2.new(0.5, 0.5)
		btn.Position = UDim2.fromOffset(pos.X, pos.Y)
		btn.Size = UDim2.fromOffset(sz, sz)
		btn.Text = if node.keystone then "★" else ""
		btn.Font = Enum.Font.GothamBlack
		btn.TextSize = 13
		btn.TextColor3 = Color3.fromRGB(255, 244, 198)
		btn.ZIndex = 5
		btn.BackgroundColor3 = if isUnlocked then col elseif canUnlock then Color3.fromRGB(48, 52, 76) else Color3.fromRGB(20, 22, 32)
		btn.Parent = canvas
		styleCorner(btn, sz)

		local strokeCol = if nodeId == selectedSkillNodeId
			then Color3.fromRGB(255, 255, 255)
			elseif isUnlocked then Color3.fromRGB(255, 234, 148)
			elseif canUnlock then col
			else Color3.fromRGB(72, 78, 98)
		styleStroke(btn, strokeCol, if nodeId == selectedSkillNodeId then 2.8 else 1.6)

		btn.MouseButton1Click:Connect(function()
			selectedSkillNodeId = nodeId
			renderSkillTreeModal()
		end)
	end

	-- Pillar Legend Labels around edge
	local legendSpecs = {
		{ text = "VANGUARD", pos = UDim2.fromOffset(270, 12), col = PILLAR_COLORS.combat },
		{ text = "GRAPPLE",  pos = UDim2.fromOffset(482, 142), col = PILLAR_COLORS.grapple },
		{ text = "WAYPOINT", pos = UDim2.fromOffset(445, 422), col = PILLAR_COLORS.waypoint },
		{ text = "ARCANE",   pos = UDim2.fromOffset(92, 422),  col = PILLAR_COLORS.arcane },
		{ text = "AURA",     pos = UDim2.fromOffset(52, 142),  col = PILLAR_COLORS.aura },
	}
	for _, lg in ipairs(legendSpecs) do
		local lbl = Instance.new("TextLabel")
		lbl.AnchorPoint = Vector2.new(0.5, 0.5)
		lbl.Position = lg.pos
		lbl.Size = UDim2.fromOffset(90, 18)
		lbl.BackgroundTransparency = 1
		lbl.Font = Enum.Font.GothamBlack
		lbl.TextSize = 11
		lbl.TextColor3 = lg.col
		lbl.Text = lg.text
		lbl.ZIndex = 6
		lbl.Parent = canvas
	end

	-- Right 34%: Node Inspector + Player Attributes & Stats (Matches image_5!)
	local rightPanel = Instance.new("Frame")
	rightPanel.Position = UDim2.fromOffset(552, 0)
	rightPanel.Size = UDim2.new(1, -552, 0, canvasH)
	rightPanel.BackgroundColor3 = Color3.fromRGB(16, 18, 28)
	rightPanel.Parent = modalContent
	styleCorner(rightPanel, 10)
	styleStroke(rightPanel, Color3.fromRGB(68, 76, 102), 1.5)

	local selNode = SkillTree.NODES[selectedSkillNodeId] or SkillTree.NODES["c_root"]
	local selUnlocked = unlocked[selNode.id] == true
	local selCanUnlock, selReason = SkillTree.canUnlock(selNode.id, unlocked, sp)

	local nTitle = Instance.new("TextLabel")
	nTitle.Position = UDim2.fromOffset(12, 10)
	nTitle.Size = UDim2.new(1, -24, 0, 24)
	nTitle.BackgroundTransparency = 1
	nTitle.TextXAlignment = Enum.TextXAlignment.Left
	nTitle.Font = Enum.Font.GothamBlack
	nTitle.TextSize = 15
	nTitle.TextColor3 = PILLAR_COLORS[selNode.branch] or Color3.fromRGB(255, 218, 96)
	nTitle.Text = selNode.name
	nTitle.Parent = rightPanel

	local nMeta = Instance.new("TextLabel")
	nMeta.Position = UDim2.fromOffset(12, 34)
	nMeta.Size = UDim2.new(1, -24, 0, 18)
	nMeta.BackgroundTransparency = 1
	nMeta.TextXAlignment = Enum.TextXAlignment.Left
	nMeta.Font = Enum.Font.GothamBold
	nMeta.TextSize = 11
	nMeta.TextColor3 = Color3.fromRGB(178, 186, 208)
	nMeta.Text = string.format("Tier %d  ·  Cost: %d SP  ·  %s", selNode.tier, selNode.cost, SkillTree.BRANCH_TITLES[selNode.branch] or selNode.branch)
	nMeta.Parent = rightPanel

	local nDesc = Instance.new("TextLabel")
	nDesc.Position = UDim2.fromOffset(12, 56)
	nDesc.Size = UDim2.new(1, -24, 0, 68)
	nDesc.BackgroundTransparency = 1
	nDesc.TextXAlignment = Enum.TextXAlignment.Left
	nDesc.TextYAlignment = Enum.TextYAlignment.Top
	nDesc.TextWrapped = true
	nDesc.Font = Enum.Font.Gotham
	nDesc.TextSize = 12
	nDesc.TextColor3 = Color3.fromRGB(232, 236, 246)
	nDesc.Text = selNode.desc .. (if not selUnlocked and not selCanUnlock then ("\n[" .. selReason .. "]") else "")
	nDesc.Parent = rightPanel

	local actionBtn = Instance.new("TextButton")
	actionBtn.Position = UDim2.fromOffset(12, 128)
	actionBtn.Size = UDim2.new(1, -24, 0, 34)
	actionBtn.Font = Enum.Font.GothamBlack
	actionBtn.TextSize = 13
	actionBtn.Parent = rightPanel
	styleCorner(actionBtn, 6)

	if selUnlocked then
		local canRefund = SkillTree.canRefundLeaf(selNode.id, unlocked)
		actionBtn.BackgroundColor3 = if canRefund then Color3.fromRGB(152, 74, 48) else Color3.fromRGB(52, 124, 82)
		actionBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
		actionBtn.Text = if canRefund then "REFUND NODE (15g)" else "ILLUMINATED"
		if canRefund then
			actionBtn.MouseButton1Click:Connect(function()
				Remotes.getEvent("SkillTreeAction"):FireServer({ action = "RefundLeaf", nodeId = selNode.id })
			end)
		end
	elseif selCanUnlock then
		actionBtn.BackgroundColor3 = Color3.fromRGB(232, 180, 48)
		actionBtn.TextColor3 = Color3.fromRGB(16, 16, 22)
		actionBtn.Text = "ILLUMINATE (" .. tostring(selNode.cost) .. " SP)"
		actionBtn.MouseButton1Click:Connect(function()
			Remotes.getEvent("SkillTreeAction"):FireServer({ action = "Unlock", nodeId = selNode.id })
		end)
	else
		actionBtn.BackgroundColor3 = Color3.fromRGB(46, 48, 62)
		actionBtn.TextColor3 = Color3.fromRGB(148, 152, 170)
		actionBtn.Text = "LOCKED"
	end

	-- Divider + Player Statistics Summary (from image_5!)
	local statsHdr = Instance.new("TextLabel")
	statsHdr.Position = UDim2.fromOffset(12, 176)
	statsHdr.Size = UDim2.new(1, -24, 0, 20)
	statsHdr.BackgroundTransparency = 1
	statsHdr.TextXAlignment = Enum.TextXAlignment.Left
	statsHdr.Font = Enum.Font.GothamBlack
	statsHdr.TextSize = 13
	statsHdr.TextColor3 = Color3.fromRGB(245, 206, 98)
	statsHdr.Text = "PLAYER STATISTICS"
	statsHdr.Parent = rightPanel

	local statsBody = Instance.new("TextLabel")
	statsBody.Position = UDim2.fromOffset(12, 200)
	statsBody.Size = UDim2.new(1, -24, 0, 185)
	statsBody.BackgroundTransparency = 1
	statsBody.TextXAlignment = Enum.TextXAlignment.Left
	statsBody.TextYAlignment = Enum.TextYAlignment.Top
	statsBody.Font = Enum.Font.Code
	statsBody.TextSize = 12
	statsBody.TextColor3 = Color3.fromRGB(214, 220, 236)
	statsBody.Text = string.format(
		"Max HP Bonus:     +%d\nMax Spirit Bonus: +%d\nMelee Power:      %d%%\nHeavy Finisher:   %d%%\nArcane Power:     %d%%\nDamage Reduction: %d%%\nMove Speed:       %d%%\nGold Bonus:       %d%%\nCooldown Scale:   %d%%",
		bonuses.maxHpBonus,
		bonuses.maxSpiritBonus,
		math.floor(bonuses.meleeMult * 100 + 0.5),
		math.floor(bonuses.heavyFinisherMult * 100 + 0.5),
		math.floor(bonuses.arcaneMult * 100 + 0.5),
		math.floor(bonuses.damageReduction * 100 + 0.5),
		math.floor(bonuses.moveSpeedMult * 100 + 0.5),
		math.floor(bonuses.goldMult * 100 + 0.5),
		math.floor(bonuses.cooldownMult * 100 + 0.5)
	)
	statsBody.Parent = rightPanel

	local respecBtn = Instance.new("TextButton")
	respecBtn.Position = UDim2.fromOffset(12, canvasH - 44)
	respecBtn.Size = UDim2.new(1, -24, 0, 32)
	respecBtn.BackgroundColor3 = Color3.fromRGB(148, 44, 54)
	respecBtn.Font = Enum.Font.GothamBlack
	respecBtn.TextSize = 12
	respecBtn.TextColor3 = Color3.fromRGB(255, 245, 245)
	respecBtn.Text = "FULL CONSTELLATION RESPEC (50g)"
	respecBtn.Parent = rightPanel
	styleCorner(respecBtn, 6)
	respecBtn.MouseButton1Click:Connect(function()
		Remotes.getEvent("SkillTreeAction"):FireServer({ action = "FullRespec" })
	end)
end

-- =========================================================================
-- 2. SINGLE-PATHWAY SACRED DEVELOPMENT TREE (Matches image_6!)
-- =========================================================================
local function renderPathwaysModal()
	clearChildren(modalContent)
	local profile = latestState and latestState.profile
	local curPath = if profile then profile.pathway else "Unawakened Mortal"
	local curSeq = if profile then profile.sequence else 10
	local curXp = if profile then profile.xp else 0

	if curPath == "Unawakened Mortal" then
		-- One-time Awakening Picker (Locked once chosen!)
		modalTitle.Text = "AWAKEN YOUR ONE ARCANE PATHWAY"
		modalSub.Text = "Choose carefully — you can ONLY walk ONE Pathway at a time! Once awakened, this screen shows your Pathway's Sacred Development Tree."

		local scroller = Instance.new("ScrollingFrame")
		scroller.Size = UDim2.fromScale(1, 1)
		scroller.BackgroundTransparency = 1
		scroller.ScrollBarThickness = 6
		scroller.AutomaticCanvasSize = Enum.AutomaticSize.Y
		scroller.CanvasSize = UDim2.fromOffset(0, 0)
		scroller.Parent = modalContent

		local grid = Instance.new("UIGridLayout")
		grid.CellSize = UDim2.fromOffset(258, 56)
		grid.CellPadding = UDim2.fromOffset(8, 8)
		grid.Parent = scroller

		for idx = 2, #Pathways.ORDER do
			local pathName = Pathways.ORDER[idx]
			local pal = Pathways.getPalette(pathName)

			local card = Instance.new("Frame")
			card.BackgroundColor3 = Color3.fromRGB(26, 24, 38)
			card.Parent = scroller
			styleCorner(card, 8)
			styleStroke(card, pal.emissive, 1.5)

			local sw = Instance.new("Frame")
			sw.Size = UDim2.fromOffset(12, 36)
			sw.Position = UDim2.fromOffset(8, 10)
			sw.BackgroundColor3 = pal.emissive
			sw.BorderSizePixel = 0
			sw.Parent = card
			styleCorner(sw, 4)

			local lbl = Instance.new("TextLabel")
			lbl.Position = UDim2.fromOffset(28, 6)
			lbl.Size = UDim2.new(0.62, -28, 1, -12)
			lbl.BackgroundTransparency = 1
			lbl.TextXAlignment = Enum.TextXAlignment.Left
			lbl.TextWrapped = true
			lbl.Font = Enum.Font.GothamBold
			lbl.TextSize = 13
			lbl.TextColor3 = Color3.fromRGB(246, 246, 252)
			lbl.Text = pathName
			lbl.Parent = card

			local btn = Instance.new("TextButton")
			btn.Position = UDim2.new(0.66, 0, 0.5, -15)
			btn.Size = UDim2.new(0.31, 0, 0, 30)
			btn.BackgroundColor3 = pal.emissive
			btn.Font = Enum.Font.GothamBlack
			btn.TextSize = 11
			btn.TextColor3 = Color3.fromRGB(16, 16, 22)
			btn.Text = "BIND"
			btn.Parent = card
			styleCorner(btn, 5)
			btn.MouseButton1Click:Connect(function()
				Remotes.getEvent("PathwayAction"):FireServer({ action = "Select", pathway = pathName })
			end)
		end
		return
	end

	-- Already bound to ONE Pathway -> Show ONLY YOUR Pathway's Sacred Development Tree (Seq 9 -> Seq 0)
	local pal = Pathways.getPalette(curPath)
	local nextCost = Pathways.getBreakthroughXp(curSeq)

	modalTitle.Text = string.upper(curPath) .. " · SACRED DEVELOPMENT TREE"
	modalSub.Text = string.format("Bound Pathway (Single-Path Lock)  ·  Current: %s  ·  Available XP: %d", Pathways.SEQUENCE_TIERS[curSeq] or "", curXp)

	-- Aged Parchment / Sacred Codex Canvas (inspired by image_6!)
	local parchment = Instance.new("Frame")
	parchment.Size = UDim2.new(0.58, -6, 1, 0)
	parchment.BackgroundColor3 = Color3.fromRGB(32, 26, 22)
	parchment.Parent = modalContent
	styleCorner(parchment, 10)
	styleStroke(parchment, pal.emissive, 2)

	-- Draw Sacred Tree Medallions from Sequence 0 (Top Crown) down to Sequence 9 (Base)
	local medPositions: { [number]: Vector2 } = {}
	local w = 450
	for seq = 0, 9 do
		local y = 34 + seq * 40
		local xOffset = if seq == 0 or seq == 5 or seq == 9 then 0 elseif seq % 2 == 1 then -68 else 68
		medPositions[seq] = Vector2.new(w * 0.5 + xOffset, y)
	end

	-- Connect sacred lines (Seq 9 -> 8 -> ... -> 0 plus central spine)
	for seq = 9, 1, -1 do
		local p1 = medPositions[seq]
		local p2 = medPositions[seq - 1]
		local reached = curSeq <= (seq - 1)
		drawLine(parchment, p1, p2, if reached then pal.emissive else Color3.fromRGB(88, 76, 62), if reached then 3 else 1.8, if reached then 0.05 else 0.45)
	end

	for seq = 0, 9 do
		local pos = medPositions[seq]
		local unlockedSeq = curSeq <= seq
		local isCurrent = curSeq == seq
		local ms = Pathways.SEQUENCE_MILESTONES[seq]

		local med = Instance.new("Frame")
		med.AnchorPoint = Vector2.new(0.5, 0.5)
		med.Position = UDim2.fromOffset(pos.X, pos.Y)
		med.Size = UDim2.fromOffset(if seq == 0 then 38 else 30, if seq == 0 then 38 else 30)
		med.BackgroundColor3 = if unlockedSeq then pal.emissive else Color3.fromRGB(44, 38, 34)
		med.ZIndex = 4
		med.Parent = parchment
		styleCorner(med, 20)
		styleStroke(med, if isCurrent then Color3.fromRGB(255, 255, 255) else Color3.fromRGB(224, 188, 108), if isCurrent then 2.8 else 1.5)

		local num = Instance.new("TextLabel")
		num.Size = UDim2.fromScale(1, 1)
		num.BackgroundTransparency = 1
		num.Font = Enum.Font.GothamBlack
		num.TextSize = 13
		num.TextColor3 = if unlockedSeq then Color3.fromRGB(16, 16, 22) else Color3.fromRGB(185, 174, 158)
		num.Text = "S" .. tostring(seq)
		num.ZIndex = 5
		num.Parent = med

		local sideLbl = Instance.new("TextLabel")
		sideLbl.AnchorPoint = Vector2.new(if pos.X < w * 0.5 then 1 else 0, 0.5)
		sideLbl.Position = UDim2.fromOffset(pos.X + (if pos.X < w * 0.5 then -22 else 22), pos.Y)
		sideLbl.Size = UDim2.fromOffset(155, 24)
		sideLbl.BackgroundTransparency = 1
		sideLbl.TextXAlignment = if pos.X < w * 0.5 then Enum.TextXAlignment.Right else Enum.TextXAlignment.Left
		sideLbl.Font = if isCurrent then Enum.Font.GothamBlack else Enum.Font.GothamBold
		sideLbl.TextSize = 12
		sideLbl.TextColor3 = if isCurrent then Color3.fromRGB(255, 226, 108) elseif unlockedSeq then Color3.fromRGB(238, 232, 220) else Color3.fromRGB(138, 130, 122)
		sideLbl.Text = string.format("Seq %d · %s", seq, ms and ms.role or "")
		sideLbl.ZIndex = 5
		sideLbl.Parent = parchment
	end

	-- Right Side: Pathway Ascension & Current Milestone Details
	local infoPanel = Instance.new("Frame")
	infoPanel.Position = UDim2.new(0.58, 6, 0, 0)
	infoPanel.Size = UDim2.new(0.42, -6, 1, 0)
	infoPanel.BackgroundColor3 = Color3.fromRGB(18, 20, 30)
	infoPanel.Parent = modalContent
	styleCorner(infoPanel, 10)
	styleStroke(infoPanel, pal.accent, 1.5)

	local pInfo = Pathways.getInfo(curPath)
	local pHdr = Instance.new("TextLabel")
	pHdr.Position = UDim2.fromOffset(14, 14)
	pHdr.Size = UDim2.new(1, -28, 0, 28)
	pHdr.BackgroundTransparency = 1
	pHdr.TextXAlignment = Enum.TextXAlignment.Left
	pHdr.Font = Enum.Font.GothamBlack
	pHdr.TextSize = 18
	pHdr.TextColor3 = pal.emissive
	pHdr.Text = curPath
	pHdr.Parent = infoPanel

	local curMs = Pathways.SEQUENCE_MILESTONES[curSeq]
	local nextMs = Pathways.SEQUENCE_MILESTONES[curSeq - 1]
	local details = Instance.new("TextLabel")
	details.Position = UDim2.fromOffset(14, 48)
	details.Size = UDim2.new(1, -28, 0, 270)
	details.BackgroundTransparency = 1
	details.TextXAlignment = Enum.TextXAlignment.Left
	details.TextYAlignment = Enum.TextYAlignment.Top
	details.TextWrapped = true
	details.Font = Enum.Font.Gotham
	details.TextSize = 13
	details.TextColor3 = Color3.fromRGB(224, 228, 240)
	details.Text = string.format(
		"Current Rank: %s\nPower Multiplier: %d%%\n\nACTIVE PATHWAY ARTS:\n• [Z] %s\n• [X] %s\n• [C] %s\n\nCurrent Milestone:\n%s\n\nNext Breakthrough:\n%s",
		Pathways.SEQUENCE_TIERS[curSeq] or "",
		math.floor(Pathways.getSequencePowerMultiplier(curSeq) * 100 + 0.5),
		pInfo.boltName,
		pInfo.distortionName,
		pInfo.domainName,
		curMs and curMs.unlock or "Awakened",
		if curSeq <= 0 then "MAX RANK REACHED (True Sovereign!)" else string.format("Seq %d (%s) — %d XP required", curSeq - 1, nextMs and nextMs.role or "", nextCost)
	)
	details.Parent = infoPanel

	local ascBtn = Instance.new("TextButton")
	ascBtn.Position = UDim2.fromOffset(14, 380)
	ascBtn.Size = UDim2.new(1, -28, 0, 44)
	ascBtn.BackgroundColor3 = if curSeq > 0 and curXp >= nextCost then pal.emissive else Color3.fromRGB(54, 56, 72)
	ascBtn.Font = Enum.Font.GothamBlack
	ascBtn.TextSize = 14
	ascBtn.TextColor3 = if curSeq > 0 and curXp >= nextCost then Color3.fromRGB(16, 16, 22) else Color3.fromRGB(168, 174, 192)
	ascBtn.Text = if curSeq <= 0 then "SEQUENCE 0 SOVEREIGN" else string.format("ASCEND TO SEQ %d (%d XP)", curSeq - 1, nextCost)
	ascBtn.Parent = infoPanel
	styleCorner(ascBtn, 8)
	ascBtn.MouseButton1Click:Connect(function()
		Remotes.getEvent("PathwayAction"):FireServer({ action = "Ascend" })
	end)
end

-- =========================================================================
-- 3. BLOX FRUITS GRID INVENTORY (Owned Gear & Materials — NO Forge/Kiln!)
-- =========================================================================
local function renderItemsModal()
	clearChildren(modalContent)
	local profile = latestState and latestState.profile
	local owned = if profile then profile.ownedWeapons else {}
	local equipped = if profile then profile.equippedWeapon else "iron_shortsword"
	local mats = if profile then profile.materials else {}

	modalTitle.Text = "ITEMS & BACKPACK"
	modalSub.Text = "Equip owned weapons anytime. To forge new weapons or smelt alloys, visit Blacksmith Aldric & Kiln Master Kael on Ironforge Isle."

	local scroller = Instance.new("ScrollingFrame")
	scroller.Size = UDim2.fromScale(1, 1)
	scroller.BackgroundTransparency = 1
	scroller.ScrollBarThickness = 6
	scroller.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroller.CanvasSize = UDim2.fromOffset(0, 0)
	scroller.Parent = modalContent

	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.fromOffset(186, 118)
	grid.CellPadding = UDim2.fromOffset(10, 10)
	grid.Parent = scroller

	-- Owned Weapons Tiles (Rarity-colored like image_10!)
	for _, weaponId in ipairs(WeaponsAndForging.WEAPON_ORDER) do
		if owned[weaponId] then
			local wpn = WeaponsAndForging.WEAPONS[weaponId]
			local isEq = (equipped == weaponId)
			local tileCol = if wpn.damage >= 60
				then Color3.fromRGB(178, 42, 52)
				elseif wpn.damage >= 35 then Color3.fromRGB(142, 46, 188)
				else Color3.fromRGB(48, 86, 162)

			local tile = Instance.new("TextButton")
			tile.BackgroundColor3 = tileCol
			tile.Text = ""
			tile.Parent = scroller
			styleCorner(tile, 10)
			styleStroke(tile, if isEq then Color3.fromRGB(255, 232, 92) else Color3.fromRGB(230, 234, 248), if isEq then 3 else 1.5)

			local cat = Instance.new("TextLabel")
			cat.Position = UDim2.fromOffset(10, 6)
			cat.Size = UDim2.new(1, -20, 0, 18)
			cat.BackgroundTransparency = 1
			cat.TextXAlignment = Enum.TextXAlignment.Left
			cat.Font = Enum.Font.GothamBold
			cat.TextSize = 11
			cat.TextColor3 = Color3.fromRGB(245, 245, 255)
			cat.Text = wpn.category .. " · " .. tostring(wpn.damage) .. " DMG"
			cat.Parent = tile

			local name = Instance.new("TextLabel")
			name.Position = UDim2.fromOffset(10, 34)
			name.Size = UDim2.new(1, -20, 0, 44)
			name.BackgroundTransparency = 1
			name.TextWrapped = true
			name.Font = Enum.Font.GothamBlack
			name.TextSize = 15
			name.TextColor3 = Color3.fromRGB(255, 255, 255)
			name.TextStrokeTransparency = 0.35
			name.Text = wpn.name
			name.Parent = tile

			local foot = Instance.new("TextLabel")
			foot.Position = UDim2.fromOffset(10, 88)
			foot.Size = UDim2.new(1, -20, 0, 22)
			foot.BackgroundTransparency = 1
			foot.Font = Enum.Font.GothamBlack
			foot.TextSize = 12
			foot.TextColor3 = if isEq then Color3.fromRGB(255, 238, 112) else Color3.fromRGB(224, 236, 255)
			foot.Text = if isEq then "★ EQUIPPED" else "CLICK TO EQUIP"
			foot.Parent = tile

			tile.MouseButton1Click:Connect(function()
				Remotes.getEvent("ForgeAction"):FireServer({ action = "Equip", weaponId = weaponId })
			end)
		end
	end

	-- Material Tiles
	for _, matName in ipairs(WeaponsAndForging.MATERIALS) do
		local qty = mats[matName] or 0
		if qty > 0 then
			local tile = Instance.new("Frame")
			tile.BackgroundColor3 = Color3.fromRGB(42, 46, 58)
			tile.Parent = scroller
			styleCorner(tile, 10)
			styleStroke(tile, Color3.fromRGB(168, 178, 202), 1.5)

			local cat = Instance.new("TextLabel")
			cat.Position = UDim2.fromOffset(10, 8)
			cat.Size = UDim2.new(1, -20, 0, 18)
			cat.BackgroundTransparency = 1
			cat.TextXAlignment = Enum.TextXAlignment.Left
			cat.Font = Enum.Font.GothamBold
			cat.TextSize = 11
			cat.TextColor3 = Color3.fromRGB(192, 202, 222)
			cat.Text = "Material"
			cat.Parent = tile

			local name = Instance.new("TextLabel")
			name.Position = UDim2.fromOffset(10, 38)
			name.Size = UDim2.new(1, -20, 0, 36)
			name.BackgroundTransparency = 1
			name.Font = Enum.Font.GothamBlack
			name.TextSize = 16
			name.TextColor3 = Color3.fromRGB(252, 222, 128)
			name.Text = matName
			name.Parent = tile

			local count = Instance.new("TextLabel")
			count.Position = UDim2.fromOffset(10, 84)
			count.Size = UDim2.new(1, -20, 0, 24)
			count.BackgroundTransparency = 1
			count.Font = Enum.Font.GothamBlack
			count.TextSize = 14
			count.TextColor3 = Color3.fromRGB(255, 255, 255)
			count.Text = "x" .. tostring(qty)
			count.Parent = tile
		end
	end
end

-- =========================================================================
-- 4. PROXIMITY-GATED BLACKSMITH FORGE, SMELTERY KILN, AND HARBOR MODALS
-- =========================================================================
local function renderForgeModal()
	clearChildren(modalContent)
	local profile = latestState and latestState.profile
	local gold = if profile then profile.gold else 0
	local owned = if profile then profile.ownedWeapons else {}
	local equipped = if profile then profile.equippedWeapon else "iron_shortsword"

	modalTitle.Text = "BLACKSMITH ALDRIC · WEAPON FORGE"
	modalSub.Text = string.format("Gold: %dg  ·  Forge weapons right at the Ironforge Anvil (closes if you walk away)", gold)

	local scroller = Instance.new("ScrollingFrame")
	scroller.Size = UDim2.fromScale(1, 1)
	scroller.BackgroundTransparency = 1
	scroller.ScrollBarThickness = 6
	scroller.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroller.CanvasSize = UDim2.fromOffset(0, 0)
	scroller.Parent = modalContent
	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, 8)
	list.Parent = scroller

	for _, weaponId in ipairs(WeaponsAndForging.WEAPON_ORDER) do
		local wpn = WeaponsAndForging.WEAPONS[weaponId]
		local isOwned = owned[weaponId] == true
		local isEquipped = (equipped == weaponId)

		local reqParts: { string } = {}
		if wpn.goldCost > 0 then table.insert(reqParts, tostring(wpn.goldCost) .. "g") end
		for matName, qty in pairs(wpn.materials) do
			table.insert(reqParts, string.format("%dx %s", qty, matName))
		end

		local card = Instance.new("Frame")
		card.Size = UDim2.new(1, -8, 0, 64)
		card.BackgroundColor3 = Color3.fromRGB(24, 26, 36)
		card.Parent = scroller
		styleCorner(card, 8)
		styleStroke(card, if isEquipped then Color3.fromRGB(248, 212, 82) else Color3.fromRGB(64, 68, 86), 1.5)

		local lbl = Instance.new("TextLabel")
		lbl.Position = UDim2.fromOffset(14, 6)
		lbl.Size = UDim2.new(0.72, -16, 0, 22)
		lbl.BackgroundTransparency = 1
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.Font = Enum.Font.GothamBlack
		lbl.TextSize = 14
		lbl.TextColor3 = Color3.fromRGB(248, 248, 252)
		lbl.Text = string.format("%s  (%d DMG · %s)", wpn.name, wpn.damage, wpn.category)
		lbl.Parent = card

		local sub = Instance.new("TextLabel")
		sub.Position = UDim2.fromOffset(14, 28)
		sub.Size = UDim2.new(0.72, -16, 0, 30)
		sub.BackgroundTransparency = 1
		sub.TextXAlignment = Enum.TextXAlignment.Left
		sub.TextWrapped = true
		sub.Font = Enum.Font.Gotham
		sub.TextSize = 12
		sub.TextColor3 = Color3.fromRGB(196, 202, 218)
		sub.Text = wpn.desc .. (if #reqParts > 0 and not isOwned then "  |  " .. table.concat(reqParts, ", ") else "")
		sub.Parent = card

		local btn = Instance.new("TextButton")
		btn.Position = UDim2.new(0.75, 0, 0.5, -16)
		btn.Size = UDim2.new(0.23, -8, 0, 32)
		btn.Font = Enum.Font.GothamBlack
		btn.TextSize = 12
		btn.Parent = card
		styleCorner(btn, 6)

		if isEquipped then
			btn.BackgroundColor3 = Color3.fromRGB(62, 162, 98)
			btn.TextColor3 = Color3.fromRGB(255, 255, 255)
			btn.Text = "EQUIPPED"
		elseif isOwned then
			btn.BackgroundColor3 = Color3.fromRGB(68, 122, 212)
			btn.TextColor3 = Color3.fromRGB(255, 255, 255)
			btn.Text = "EQUIP"
			btn.MouseButton1Click:Connect(function()
				Remotes.getEvent("ForgeAction"):FireServer({ action = "Equip", weaponId = weaponId })
			end)
		else
			btn.BackgroundColor3 = Color3.fromRGB(232, 152, 46)
			btn.TextColor3 = Color3.fromRGB(16, 16, 22)
			btn.Text = "FORGE"
			btn.MouseButton1Click:Connect(function()
				Remotes.getEvent("ForgeAction"):FireServer({ action = "Forge", weaponId = weaponId })
			end)
		end
	end
end

local function renderKilnModal()
	clearChildren(modalContent)
	local profile = latestState and latestState.profile
	local gold = if profile then profile.gold else 0

	modalTitle.Text = "KILN MASTER KAEL · ALLOY SMELTERY KILN"
	modalSub.Text = string.format("Gold: %dg  ·  Smelt raw ores into high-tier forging alloys (closes if you walk away)", gold)

	local scroller = Instance.new("ScrollingFrame")
	scroller.Size = UDim2.fromScale(1, 1)
	scroller.BackgroundTransparency = 1
	scroller.ScrollBarThickness = 6
	scroller.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroller.CanvasSize = UDim2.fromOffset(0, 0)
	scroller.Parent = modalContent
	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, 8)
	list.Parent = scroller

	for _, recipeId in ipairs(WeaponsAndForging.KILN_RECIPE_ORDER) do
		local rec = WeaponsAndForging.KILN_RECIPES[recipeId]
		local reqParts: { string } = { tostring(rec.goldCost) .. "g" }
		for matName, qty in pairs(rec.inputs) do
			table.insert(reqParts, string.format("%dx %s", qty, matName))
		end

		local card = Instance.new("Frame")
		card.Size = UDim2.new(1, -8, 0, 68)
		card.BackgroundColor3 = Color3.fromRGB(32, 22, 22)
		card.Parent = scroller
		styleCorner(card, 8)
		styleStroke(card, Color3.fromRGB(255, 118, 42), 1.5)

		local lbl = Instance.new("TextLabel")
		lbl.Position = UDim2.fromOffset(14, 8)
		lbl.Size = UDim2.new(0.72, -16, 0, 22)
		lbl.BackgroundTransparency = 1
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.Font = Enum.Font.GothamBlack
		lbl.TextSize = 14
		lbl.TextColor3 = Color3.fromRGB(255, 206, 128)
		lbl.Text = string.format("%s  ->  +%d %s", rec.name, rec.outputQty, rec.outputMat)
		lbl.Parent = card

		local sub = Instance.new("TextLabel")
		sub.Position = UDim2.fromOffset(14, 30)
		sub.Size = UDim2.new(0.72, -16, 0, 30)
		sub.BackgroundTransparency = 1
		sub.TextXAlignment = Enum.TextXAlignment.Left
		sub.TextWrapped = true
		sub.Font = Enum.Font.Gotham
		sub.TextSize = 12
		sub.TextColor3 = Color3.fromRGB(214, 198, 192)
		sub.Text = rec.desc .. "  |  Requires: " .. table.concat(reqParts, ", ")
		sub.Parent = card

		local btn = Instance.new("TextButton")
		btn.Position = UDim2.new(0.75, 0, 0.5, -16)
		btn.Size = UDim2.new(0.23, -8, 0, 32)
		btn.BackgroundColor3 = Color3.fromRGB(242, 108, 38)
		btn.Font = Enum.Font.GothamBlack
		btn.TextSize = 12
		btn.TextColor3 = Color3.fromRGB(255, 250, 245)
		btn.Text = "SMELT"
		btn.Parent = card
		styleCorner(btn, 6)
		btn.MouseButton1Click:Connect(function()
			Remotes.getEvent("KilnAction"):FireServer({ action = "Smelt", recipeId = recipeId })
		end)
	end
end

local function renderHarborModal()
	clearChildren(modalContent)
	local player = Players.LocalPlayer
	local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local curIsland = if hrp then Islands.getNearestIsland(hrp.Position) else Islands.LIST[1]

	modalTitle.Text = "HARBOR NAVIGATOR · 5-ISLAND ARCHIPELAGO"
	modalSub.Text = "Launch a wooden sailboat at the dock or sail directly to any of the 5 islands."

	local scroller = Instance.new("ScrollingFrame")
	scroller.Size = UDim2.fromScale(1, 1)
	scroller.BackgroundTransparency = 1
	scroller.ScrollBarThickness = 6
	scroller.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroller.CanvasSize = UDim2.fromOffset(0, 0)
	scroller.Parent = modalContent
	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, 8)
	list.Parent = scroller

	-- Spawn Boat Card
	local boatCard = Instance.new("Frame")
	boatCard.Size = UDim2.new(1, -8, 0, 58)
	boatCard.BackgroundColor3 = Color3.fromRGB(22, 46, 72)
	boatCard.Parent = scroller
	styleCorner(boatCard, 8)
	styleStroke(boatCard, Color3.fromRGB(98, 224, 255), 1.8)

	local bLbl = Instance.new("TextLabel")
	bLbl.Position = UDim2.fromOffset(14, 0)
	bLbl.Size = UDim2.new(0.68, -16, 1, 0)
	bLbl.BackgroundTransparency = 1
	bLbl.TextXAlignment = Enum.TextXAlignment.Left
	bLbl.Font = Enum.Font.GothamBlack
	bLbl.TextSize = 14
	bLbl.TextColor3 = Color3.fromRGB(228, 248, 255)
	bLbl.Text = "Launch Wooden Sailboat at " .. curIsland.name .. " Pier"
	bLbl.Parent = boatCard

	local bBtn = Instance.new("TextButton")
	bBtn.Position = UDim2.new(0.72, 0, 0.5, -16)
	bBtn.Size = UDim2.new(0.26, -8, 0, 32)
	bBtn.BackgroundColor3 = Color3.fromRGB(78, 210, 255)
	bBtn.Font = Enum.Font.GothamBlack
	bBtn.TextSize = 12
	bBtn.TextColor3 = Color3.fromRGB(12, 22, 34)
	bBtn.Text = "SPAWN BOAT"
	bBtn.Parent = boatCard
	styleCorner(bBtn, 6)
	bBtn.MouseButton1Click:Connect(function()
		Remotes.getEvent("HarborAction"):FireServer({ action = "SpawnBoat", islandId = curIsland.id })
		HudAndMenus.closeModal()
	end)

	-- List of all 5 Fixed Islands
	for idx, isl in ipairs(Islands.LIST) do
		local card = Instance.new("Frame")
		card.Size = UDim2.new(1, -8, 0, 62)
		card.BackgroundColor3 = Color3.fromRGB(24, 26, 38)
		card.Parent = scroller
		styleCorner(card, 8)
		styleStroke(card, isl.accentColor, 1.5)

		local lbl = Instance.new("TextLabel")
		lbl.Position = UDim2.fromOffset(14, 8)
		lbl.Size = UDim2.new(0.70, -16, 0, 22)
		lbl.BackgroundTransparency = 1
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.Font = Enum.Font.GothamBlack
		lbl.TextSize = 14
		lbl.TextColor3 = isl.accentColor
		lbl.Text = string.format("%d. %s", idx, isl.name)
		lbl.Parent = card

		local sub = Instance.new("TextLabel")
		sub.Position = UDim2.fromOffset(14, 30)
		sub.Size = UDim2.new(0.70, -16, 0, 22)
		sub.BackgroundTransparency = 1
		sub.TextXAlignment = Enum.TextXAlignment.Left
		sub.Font = Enum.Font.Gotham
		sub.TextSize = 12
		sub.TextColor3 = Color3.fromRGB(198, 206, 224)
		sub.Text = isl.subtitle
		sub.Parent = card

		local wBtn = Instance.new("TextButton")
		wBtn.Position = UDim2.new(0.74, 0, 0.5, -16)
		wBtn.Size = UDim2.new(0.24, -8, 0, 32)
		wBtn.BackgroundColor3 = if isl.id == curIsland.id then Color3.fromRGB(58, 72, 92) else Color3.fromRGB(224, 174, 48)
		wBtn.Font = Enum.Font.GothamBlack
		wBtn.TextSize = 12
		wBtn.TextColor3 = if isl.id == curIsland.id then Color3.fromRGB(198, 208, 226) else Color3.fromRGB(16, 16, 22)
		wBtn.Text = if isl.id == curIsland.id then "HERE" else "SAIL TO"
		wBtn.Parent = card
		styleCorner(wBtn, 6)
		if isl.id ~= curIsland.id then
			wBtn.MouseButton1Click:Connect(function()
				Remotes.getEvent("HarborAction"):FireServer({ action = "WarpIsland", islandId = isl.id })
				HudAndMenus.closeModal()
			end)
		end
	end
end

-- =========================================================================
-- MODAL CONTROL & PROXIMITY AUTO-CLOSE
-- =========================================================================
function HudAndMenus.openModal(name: string, stationPos: Vector3?)
	if activeModalName == name and modalBackdrop.Visible then
		HudAndMenus.closeModal()
		return
	end
	activeModalName = name
	activeStationPos = stationPos
	modalBackdrop.Visible = true

	if name == "Pathways" then
		renderPathwaysModal()
	elseif name == "SkillTree" then
		renderSkillTreeModal()
	elseif name == "Items" then
		renderItemsModal()
	elseif name == "Forge" then
		renderForgeModal()
	elseif name == "Kiln" then
		renderKilnModal()
	elseif name == "Harbor" then
		renderHarborModal()
	end
end

function HudAndMenus.closeModal()
	activeModalName = nil
	activeStationPos = nil
	if modalBackdrop then
		modalBackdrop.Visible = false
	end
end

function HudAndMenus.isModalOpen(): boolean
	return modalBackdrop ~= nil and modalBackdrop.Visible
end

function HudAndMenus.updateState(state: any)
	latestState = state
	if not screenGui or typeof(state) ~= "table" or typeof(state.profile) ~= "table" then
		return
	end

	local hp = tonumber(state.hp) or 100
	local maxHp = math.max(1, tonumber(state.maxHp) or 100)
	local stam = tonumber(state.stamina) or 100
	local maxStam = math.max(1, tonumber(state.maxStamina) or 100)
	local spirit = tonumber(state.spirit) or 100
	local maxSpirit = math.max(1, tonumber(state.maxSpirit) or 100)
	local xpForNext = math.max(1, tonumber(state.xpForNext) or 80)
	local profile = state.profile
	local pal = Pathways.getPalette(profile.pathway)
	local pInfo = Pathways.getInfo(profile.pathway)

	goldLabel.Text = "$ " .. tostring(profile.gold)
	spLabel.Text = "SP " .. tostring(profile.skillPoints)
	levelValueLabel.Text = tostring(profile.level)

	energyFill.Size = UDim2.fromScale(math.clamp(spirit / maxSpirit, 0, 1), 1)
	energyFill.BackgroundColor3 = if profile.pathway == "Unawakened Mortal" then Color3.fromRGB(28, 206, 245) else pal.emissive
	energyText.Text = string.format("Spirit %d/%d", spirit, maxSpirit)

	xpFill.Size = UDim2.fromScale(math.clamp(profile.xp / xpForNext, 0, 1), 1)
	xpText.Text = string.format("XP %d/%d", profile.xp, xpForNext)

	hpFill.Size = UDim2.fromScale(math.clamp(hp / maxHp, 0, 1), 1)
	hpText.Text = string.format("Health %d/%d", hp, maxHp)

	stamFill.Size = UDim2.fromScale(math.clamp(stam / maxStam, 0, 1), 1)
	stamText.Text = string.format("Stamina %d/%d", stam, maxStam)

	-- Bottom-Right Blox Fruits Moveset Panel
	moveSeqLabel.Text = string.format("[SEQUENCE %d]", profile.sequence)
	movePathLabel.Text = string.upper(profile.pathway)
	movePathLabel.TextColor3 = pal.emissive
	moveZLabel.Text = "[Z] " .. pInfo.boltName
	moveXLabel.Text = "[X] " .. pInfo.distortionName
	moveCLabel.Text = "[C] " .. pInfo.domainName
	moveAuraLabel.Text = if state.auraActive then "[H] Armament Aura (ON)" else "[H] Armament Aura (OFF)"
	moveAuraLabel.TextColor3 = if state.auraActive then pal.emissive else Color3.fromRGB(215, 220, 232)

	-- Live refresh open modal
	if modalBackdrop.Visible and activeModalName then
		if activeModalName == "Pathways" then
			renderPathwaysModal()
		elseif activeModalName == "SkillTree" then
			renderSkillTreeModal()
		elseif activeModalName == "Items" then
			renderItemsModal()
		elseif activeModalName == "Forge" then
			renderForgeModal()
		elseif activeModalName == "Kiln" then
			renderKilnModal()
		elseif activeModalName == "Harbor" then
			renderHarborModal()
		end
	end
end

function HudAndMenus.updateBoss(payload: any)
	if not bossFrame then return end
	if typeof(payload) ~= "table" or not payload.active then
		bossFrame.Visible = false
		return
	end
	bossFrame.Visible = true
	local hp = tonumber(payload.hp) or 0
	local maxHp = math.max(1, tonumber(payload.maxHp) or 1)
	local phase = tonumber(payload.phase) or 1
	local stag = if payload.staggered then "  [STAGGERED!]" else ""
	bossTitle.Text = string.format("%s  ·  PHASE %d%s", tostring(payload.name or "BOSS"), phase, stag)
	bossHpFill.Size = UDim2.fromScale(math.clamp(hp / maxHp, 0, 1), 1)
	bossHpFill.BackgroundColor3 = if phase >= 2 then Color3.fromRGB(255, 86, 36) else Color3.fromRGB(218, 48, 58)
	bossHpText.Text = string.format("%d / %d", hp, maxHp)
end

local toastToken = 0
function HudAndMenus.showToast(text: string, color: Color3?)
	if not toastLabel then return end
	toastToken += 1
	local myToken = toastToken
	toastLabel.Text = text
	toastLabel.TextColor3 = color or Color3.fromRGB(245, 206, 98)
	toastLabel.Visible = true
	task.delay(3.4, function()
		if toastToken == myToken and toastLabel then
			toastLabel.Visible = false
		end
	end)
end

local function makeHudBar(parent: Instance, pos: UDim2, size: UDim2, color: Color3, text: string): (Frame, TextLabel)
	local bg = Instance.new("Frame")
	bg.Position = pos
	bg.Size = size
	bg.BackgroundColor3 = Color3.fromRGB(16, 18, 24)
	bg.BorderSizePixel = 0
	bg.Parent = parent
	styleCorner(bg, 5)
	styleStroke(bg, Color3.fromRGB(12, 12, 16), 2)

	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = color
	fill.BorderSizePixel = 0
	fill.Parent = bg
	styleCorner(fill, 4)

	local txt = Instance.new("TextLabel")
	txt.Size = UDim2.fromScale(1, 1)
	txt.BackgroundTransparency = 1
	txt.Font = Enum.Font.GothamBlack
	txt.TextSize = 13
	txt.TextColor3 = Color3.fromRGB(255, 255, 255)
	txt.TextStrokeTransparency = 0.25
	txt.Text = text
	txt.Parent = bg

	return fill, txt
end

function HudAndMenus.init()
	local player = Players.LocalPlayer
	local playerGui = player:WaitForChild("PlayerGui")

	local old = playerGui:FindFirstChild("TarosHud")
	if old then old:Destroy() end

	screenGui = Instance.new("ScreenGui")
	screenGui.Name = "TarosHud"
	screenGui.ResetOnSpawn = false
	screenGui.Parent = playerGui

	-- 1. Top Island Compass Banner
	islandBanner = Instance.new("TextLabel")
	islandBanner.Size = UDim2.fromOffset(360, 28)
	islandBanner.Position = UDim2.new(0.5, -180, 0, 8)
	islandBanner.BackgroundColor3 = Color3.fromRGB(14, 16, 24)
	islandBanner.BackgroundTransparency = 0.3
	islandBanner.Font = Enum.Font.GothamBlack
	islandBanner.TextSize = 13
	islandBanner.TextColor3 = Color3.fromRGB(245, 212, 102)
	islandBanner.Text = "Dawnlight Starter Island"
	islandBanner.Parent = screenGui
	styleCorner(islandBanner, 6)

	-- 2. Boss Bar (under island banner)
	bossFrame = Instance.new("Frame")
	bossFrame.Size = UDim2.fromOffset(460, 48)
	bossFrame.Position = UDim2.new(0.5, -230, 0, 42)
	bossFrame.BackgroundColor3 = Color3.fromRGB(16, 16, 24)
	bossFrame.BackgroundTransparency = 0.15
	bossFrame.Visible = false
	bossFrame.Parent = screenGui
	styleCorner(bossFrame, 8)
	styleStroke(bossFrame, Color3.fromRGB(245, 168, 52), 1.5)

	bossTitle = Instance.new("TextLabel")
	bossTitle.Size = UDim2.new(1, -16, 0, 20)
	bossTitle.Position = UDim2.fromOffset(8, 2)
	bossTitle.BackgroundTransparency = 1
	bossTitle.Font = Enum.Font.GothamBlack
	bossTitle.TextSize = 13
	bossTitle.TextColor3 = Color3.fromRGB(255, 212, 102)
	bossTitle.Text = "TAROS ELEMENT TITAN"
	bossTitle.Parent = bossFrame

	bossHpFill, bossHpText = makeHudBar(bossFrame, UDim2.fromOffset(10, 24), UDim2.new(1, -20, 0, 18), Color3.fromRGB(218, 48, 58), "620 / 620")

	-- 3. Toast Banner
	toastLabel = Instance.new("TextLabel")
	toastLabel.Size = UDim2.fromOffset(540, 32)
	toastLabel.Position = UDim2.new(0.5, -270, 0, 96)
	toastLabel.BackgroundColor3 = Color3.fromRGB(14, 15, 22)
	toastLabel.BackgroundTransparency = 0.22
	toastLabel.Font = Enum.Font.GothamBold
	toastLabel.TextSize = 14
	toastLabel.TextColor3 = Color3.fromRGB(245, 206, 98)
	toastLabel.Visible = false
	toastLabel.Parent = screenGui
	styleCorner(toastLabel, 6)

	-- 4. Bottom-Left Blox Fruits-style HUD (image_7 & image_9!)
	local leftHud = Instance.new("Frame")
	leftHud.Size = UDim2.fromOffset(350, 200)
	leftHud.Position = UDim2.new(0, 14, 1, -214)
	leftHud.BackgroundTransparency = 1
	leftHud.Parent = screenGui

	spLabel = Instance.new("TextLabel")
	spLabel.Position = UDim2.fromOffset(6, 0)
	spLabel.Size = UDim2.fromOffset(160, 20)
	spLabel.BackgroundTransparency = 1
	spLabel.TextXAlignment = Enum.TextXAlignment.Left
	spLabel.Font = Enum.Font.GothamBlack
	spLabel.TextSize = 15
	spLabel.TextColor3 = Color3.fromRGB(186, 112, 255)
	spLabel.TextStrokeTransparency = 0.3
	spLabel.Text = "SP 3"
	spLabel.Parent = leftHud

	goldLabel = Instance.new("TextLabel")
	goldLabel.Position = UDim2.fromOffset(6, 20)
	goldLabel.Size = UDim2.fromOffset(180, 22)
	goldLabel.BackgroundTransparency = 1
	goldLabel.TextXAlignment = Enum.TextXAlignment.Left
	goldLabel.Font = Enum.Font.GothamBlack
	goldLabel.TextSize = 17
	goldLabel.TextColor3 = Color3.fromRGB(64, 232, 92)
	goldLabel.TextStrokeTransparency = 0.3
	goldLabel.Text = "$ 40"
	goldLabel.Parent = leftHud

	-- Blox Fruits Gold Action Buttons (NO Forge/Kiln here — strictly NPC proximity!)
	local btnSpecs = {
		{ text = "Skills [K]",  key = "SkillTree", x = 6,   y = 48, w = 104 },
		{ text = "Items [I]",   key = "Items",     x = 116, y = 48, w = 104 },
		{ text = "Pathway [P]", key = "Pathways",  x = 226, y = 48, w = 116 },
	}
	for _, b in ipairs(btnSpecs) do
		local btn = Instance.new("TextButton")
		btn.Position = UDim2.fromOffset(b.x, b.y)
		btn.Size = UDim2.fromOffset(b.w, 28)
		btn.BackgroundColor3 = Color3.fromRGB(216, 174, 34)
		btn.Font = Enum.Font.GothamBlack
		btn.TextSize = 13
		btn.TextColor3 = Color3.fromRGB(255, 255, 255)
		btn.TextStrokeTransparency = 0.35
		btn.Text = b.text
		btn.Parent = leftHud
		styleCorner(btn, 4)
		styleStroke(btn, Color3.fromRGB(16, 16, 20), 2)
		btn.MouseButton1Click:Connect(function()
			HudAndMenus.openModal(b.key)
		end)
	end

	-- Stacked Bars (Energy/Spirit, XP, Health, Stamina) + Diamond Level Badge
	energyFill, energyText = makeHudBar(leftHud, UDim2.fromOffset(58, 86),  UDim2.fromOffset(250, 24), Color3.fromRGB(28, 206, 245), "Spirit 100/100")
	xpFill, xpText         = makeHudBar(leftHud, UDim2.fromOffset(58, 114), UDim2.fromOffset(266, 16), Color3.fromRGB(156, 72, 242), "XP 0/80")
	hpFill, hpText         = makeHudBar(leftHud, UDim2.fromOffset(58, 134), UDim2.fromOffset(250, 24), Color3.fromRGB(48, 204, 62),  "Health 100/100")
	stamFill, stamText     = makeHudBar(leftHud, UDim2.fromOffset(58, 162), UDim2.fromOffset(220, 18), Color3.fromRGB(238, 168, 42), "Stamina 100/100")

	local diamond = Instance.new("Frame")
	diamond.AnchorPoint = Vector2.new(0.5, 0.5)
	diamond.Position = UDim2.fromOffset(42, 134)
	diamond.Size = UDim2.fromOffset(66, 66)
	diamond.Rotation = 45
	diamond.BackgroundColor3 = Color3.fromRGB(112, 122, 138)
	diamond.ZIndex = 5
	diamond.Parent = leftHud
	styleStroke(diamond, Color3.fromRGB(18, 20, 28), 3)

	local lvCap = Instance.new("TextLabel")
	lvCap.Position = UDim2.fromOffset(10, 108)
	lvCap.Size = UDim2.fromOffset(64, 16)
	lvCap.BackgroundTransparency = 1
	lvCap.Font = Enum.Font.GothamBold
	lvCap.TextSize = 11
	lvCap.TextColor3 = Color3.fromRGB(238, 242, 250)
	lvCap.Text = "Level"
	lvCap.ZIndex = 6
	lvCap.Parent = leftHud

	levelValueLabel = Instance.new("TextLabel")
	levelValueLabel.Position = UDim2.fromOffset(10, 122)
	levelValueLabel.Size = UDim2.fromOffset(64, 30)
	levelValueLabel.BackgroundTransparency = 1
	levelValueLabel.Font = Enum.Font.GothamBlack
	levelValueLabel.TextSize = 24
	levelValueLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
	levelValueLabel.TextStrokeTransparency = 0.25
	levelValueLabel.Text = "1"
	levelValueLabel.ZIndex = 6
	levelValueLabel.Parent = leftHud

	-- 5. Bottom-Right Blox Fruits Moveset Panel (image_7!)
	local moveBox = Instance.new("Frame")
	moveBox.Size = UDim2.fromOffset(230, 232)
	moveBox.Position = UDim2.new(1, -244, 1, -246)
	moveBox.BackgroundColor3 = Color3.fromRGB(18, 22, 32)
	moveBox.BackgroundTransparency = 0.16
	moveBox.Parent = screenGui
	styleCorner(moveBox, 8)
	styleStroke(moveBox, Color3.fromRGB(78, 88, 118), 1.5)

	moveSeqLabel = Instance.new("TextLabel")
	moveSeqLabel.Position = UDim2.fromOffset(8, 6)
	moveSeqLabel.Size = UDim2.new(1, -16, 0, 18)
	moveSeqLabel.BackgroundTransparency = 1
	moveSeqLabel.Font = Enum.Font.GothamBlack
	moveSeqLabel.TextSize = 12
	moveSeqLabel.TextColor3 = Color3.fromRGB(245, 206, 98)
	moveSeqLabel.Text = "[SEQUENCE 10]"
	moveSeqLabel.Parent = moveBox

	movePathLabel = Instance.new("TextLabel")
	movePathLabel.Position = UDim2.fromOffset(8, 24)
	movePathLabel.Size = UDim2.new(1, -16, 0, 22)
	movePathLabel.BackgroundTransparency = 1
	movePathLabel.Font = Enum.Font.GothamBlack
	movePathLabel.TextSize = 14
	movePathLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
	movePathLabel.Text = "UNAWAKENED MORTAL"
	movePathLabel.Parent = moveBox

	local function makeMoveRow(y: number, text: string): TextLabel
		local row = Instance.new("TextLabel")
		row.Position = UDim2.fromOffset(8, y)
		row.Size = UDim2.new(1, -16, 0, 24)
		row.BackgroundColor3 = Color3.fromRGB(34, 42, 58)
		row.Font = Enum.Font.GothamBold
		row.TextSize = 12
		row.TextColor3 = Color3.fromRGB(240, 244, 252)
		row.Text = text
		row.Parent = moveBox
		styleCorner(row, 4)
		return row
	end

	moveZLabel = makeMoveRow(52, "[Z] Spirit Bolt")
	moveXLabel = makeMoveRow(80, "[X] Arcane Pulse")
	moveCLabel = makeMoveRow(108, "[C] Astral Burst")
	makeMoveRow(136, "[F] Parry  ·  [Q] Dodge")
	moveAuraLabel = makeMoveRow(164, "[H] Armament Aura (OFF)")
	makeMoveRow(192, "[LMB] Combo · [Shift] Sprint")

	-- 6. Center Modal Window (Wider 860x530 for Radial Constellation & Sacred Pathway Tree!)
	modalBackdrop = Instance.new("Frame")
	modalBackdrop.Size = UDim2.fromScale(1, 1)
	modalBackdrop.BackgroundColor3 = Color3.fromRGB(6, 8, 14)
	modalBackdrop.BackgroundTransparency = 0.42
	modalBackdrop.Visible = false
	modalBackdrop.ZIndex = 10
	modalBackdrop.Parent = screenGui

	modalFrame = Instance.new("Frame")
	modalFrame.AnchorPoint = Vector2.new(0.5, 0.5)
	modalFrame.Position = UDim2.fromScale(0.5, 0.5)
	modalFrame.Size = UDim2.fromOffset(860, 530)
	modalFrame.BackgroundColor3 = Color3.fromRGB(16, 18, 26)
	modalFrame.ZIndex = 11
	modalFrame.Parent = modalBackdrop
	styleCorner(modalFrame, 12)
	styleStroke(modalFrame, Color3.fromRGB(238, 194, 78), 2)

	modalTitle = Instance.new("TextLabel")
	modalTitle.Position = UDim2.fromOffset(18, 12)
	modalTitle.Size = UDim2.new(1, -74, 0, 26)
	modalTitle.BackgroundTransparency = 1
	modalTitle.TextXAlignment = Enum.TextXAlignment.Left
	modalTitle.Font = Enum.Font.GothamBlack
	modalTitle.TextSize = 18
	modalTitle.TextColor3 = Color3.fromRGB(252, 218, 108)
	modalTitle.Text = "MENU"
	modalTitle.ZIndex = 12
	modalTitle.Parent = modalFrame

	modalSub = Instance.new("TextLabel")
	modalSub.Position = UDim2.fromOffset(18, 40)
	modalSub.Size = UDim2.new(1, -36, 0, 22)
	modalSub.BackgroundTransparency = 1
	modalSub.TextXAlignment = Enum.TextXAlignment.Left
	modalSub.Font = Enum.Font.GothamBold
	modalSub.TextSize = 12
	modalSub.TextColor3 = Color3.fromRGB(196, 204, 224)
	modalSub.Text = ""
	modalSub.ZIndex = 12
	modalSub.Parent = modalFrame

	local closeBtn = Instance.new("TextButton")
	closeBtn.Size = UDim2.fromOffset(32, 32)
	closeBtn.Position = UDim2.new(1, -44, 0, 10)
	closeBtn.BackgroundColor3 = Color3.fromRGB(178, 48, 58)
	closeBtn.Font = Enum.Font.GothamBlack
	closeBtn.TextSize = 16
	closeBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	closeBtn.Text = "X"
	closeBtn.ZIndex = 12
	closeBtn.Parent = modalFrame
	styleCorner(closeBtn, 6)
	closeBtn.MouseButton1Click:Connect(function()
		HudAndMenus.closeModal()
	end)

	modalContent = Instance.new("Frame")
	modalContent.Position = UDim2.fromOffset(16, 70)
	modalContent.Size = UDim2.new(1, -32, 1, -84)
	modalContent.BackgroundTransparency = 1
	modalContent.ZIndex = 12
	modalContent.Parent = modalFrame

	-- Background tracker: updates Top Island Compass & auto-closes Forge/Kiln if player walks away
	task.spawn(function()
		while screenGui and screenGui.Parent do
			task.wait(0.35)
			local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if hrp then
				local nearest = Islands.getNearestIsland(hrp.Position)
				islandBanner.Text = nearest.name .. "  ·  " .. nearest.subtitle
				islandBanner.TextColor3 = nearest.accentColor

				if modalBackdrop.Visible and activeStationPos and (activeModalName == "Forge" or activeModalName == "Kiln") then
					if (hrp.Position - activeStationPos).Magnitude > 26 then
						HudAndMenus.closeModal()
						HudAndMenus.showToast("Walked away from the crafter station.", Color3.fromRGB(235, 178, 92))
					end
				end
			end
		end
	end)
end

return HudAndMenus
