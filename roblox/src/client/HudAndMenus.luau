--!strict
-- Roblox-native HUD + Boss Bar + 3 Interactive Modals:
--   1. 31 Arcane Pathways & Sequence Ascension [P]
--   2. 45-Node Astral Constellation Skill Tree [K]
--   3. Inventory & Blacksmith Forge [B]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Pathways = require(Shared:WaitForChild("Pathways"))
local SkillTree = require(Shared:WaitForChild("SkillTree"))
local WeaponsAndForging = require(Shared:WaitForChild("WeaponsAndForging"))
local Remotes = require(Shared:WaitForChild("Remotes"))

local HudAndMenus = {}

local latestState: any = nil
local activeModalName: string? = nil
local activeSkillBranch = "combat"

-- UI References
local screenGui: ScreenGui
local hpFill: Frame
local hpText: TextLabel
local stamFill: Frame
local stamText: TextLabel
local spiritFill: Frame
local spiritText: TextLabel
local statusLine: TextLabel
local weaponLine: TextLabel
local auraBadge: TextLabel

local bossFrame: Frame
local bossTitle: TextLabel
local bossHpFill: Frame
local bossHpText: TextLabel

local toastLabel: TextLabel
local modalFrame: Frame
local modalTitle: TextLabel
local modalSub: TextLabel
local modalBody: ScrollingFrame
local modalTabs: Frame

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

local function makeBar(parent: Instance, yOffset: number, fillColor: Color3, labelText: string): (Frame, TextLabel)
	local bg = Instance.new("Frame")
	bg.Size = UDim2.new(1, -20, 0, 22)
	bg.Position = UDim2.fromOffset(10, yOffset)
	bg.BackgroundColor3 = Color3.fromRGB(20, 22, 30)
	bg.BorderSizePixel = 0
	bg.Parent = parent
	styleCorner(bg, 6)

	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = fillColor
	fill.BorderSizePixel = 0
	fill.Parent = bg
	styleCorner(fill, 6)

	local txt = Instance.new("TextLabel")
	txt.Size = UDim2.fromScale(1, 1)
	txt.BackgroundTransparency = 1
	txt.Font = Enum.Font.GothamBold
	txt.TextSize = 13
	txt.TextColor3 = Color3.fromRGB(248, 248, 252)
	txt.TextStrokeTransparency = 0.45
	txt.Text = labelText
	txt.Parent = bg

	return fill, txt
end

local function clearChildren(container: Instance)
	for _, child in ipairs(container:GetChildren()) do
		if not child:IsA("UIListLayout") and not child:IsA("UIGridLayout") and not child:IsA("UIPadding") then
			child:Destroy()
		end
	end
end

local function renderPathwaysModal()
	clearChildren(modalBody)
	clearChildren(modalTabs)
	modalTabs.Visible = false
	modalBody.Position = UDim2.fromOffset(14, 72)
	modalBody.Size = UDim2.new(1, -28, 1, -86)

	local profile = latestState and latestState.profile
	local curPath = if profile then profile.pathway else "Unawakened Mortal"
	local curSeq = if profile then profile.sequence else 10
	local curXp = if profile then profile.xp else 0
	local nextCost = Pathways.getBreakthroughXp(curSeq)

	modalTitle.Text = "31 ARCANE PATHWAYS & ASCENSION"
	modalSub.Text = string.format("Current: %s · %s · XP: %d", curPath, Pathways.SEQUENCE_TIERS[curSeq] or ("Seq " .. tostring(curSeq)), curXp)

	-- Ascension Card at top
	local ascCard = Instance.new("Frame")
	ascCard.Size = UDim2.new(1, -8, 0, 62)
	ascCard.BackgroundColor3 = Color3.fromRGB(34, 28, 52)
	ascCard.Parent = modalBody
	styleCorner(ascCard, 8)
	styleStroke(ascCard, Color3.fromRGB(245, 206, 98), 1.5)

	local ascInfo = Instance.new("TextLabel")
	ascInfo.Position = UDim2.fromOffset(12, 8)
	ascInfo.Size = UDim2.new(0.68, -16, 1, -16)
	ascInfo.BackgroundTransparency = 1
	ascInfo.TextXAlignment = Enum.TextXAlignment.Left
	ascInfo.Font = Enum.Font.GothamBold
	ascInfo.TextSize = 14
	ascInfo.TextWrapped = true
	ascInfo.TextColor3 = Color3.fromRGB(245, 238, 220)
	if curSeq <= 0 then
		ascInfo.Text = "MAX ASCENSION REACHED: Sequence 0 · True Sovereign (+100% Power)"
	else
		ascInfo.Text = string.format("Breakthrough Seq %d -> Seq %d  |  Cost: %d XP  |  Grants +10%% Power, +6 HP, +8 Spirit & +1 Skill Point", curSeq, curSeq - 1, nextCost)
	end
	ascInfo.Parent = ascCard

	local ascBtn = Instance.new("TextButton")
	ascBtn.Position = UDim2.new(0.70, 0, 0.5, -18)
	ascBtn.Size = UDim2.new(0.28, -10, 0, 36)
	ascBtn.BackgroundColor3 = if curSeq > 0 and curXp >= nextCost then Color3.fromRGB(224, 174, 48) else Color3.fromRGB(68, 68, 84)
	ascBtn.Font = Enum.Font.GothamBlack
	ascBtn.TextSize = 14
	ascBtn.TextColor3 = Color3.fromRGB(16, 16, 22)
	ascBtn.Text = if curSeq <= 0 then "SOVEREIGN" else "ASCEND"
	ascBtn.Parent = ascCard
	styleCorner(ascBtn, 6)
	ascBtn.MouseButton1Click:Connect(function()
		Remotes.getEvent("PathwayAction"):FireServer({ action = "Ascend" })
	end)

	-- List all 31 Pathways
	for idx, pathName in ipairs(Pathways.ORDER) do
		local pal = Pathways.getPalette(pathName)
		local isSelected = (pathName == curPath)

		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, -8, 0, 44)
		row.BackgroundColor3 = if isSelected then Color3.fromRGB(44, 40, 66) else Color3.fromRGB(24, 26, 36)
		row.Parent = modalBody
		styleCorner(row, 6)
		if isSelected then
			styleStroke(row, pal.emissive, 2)
		end

		local swatch = Instance.new("Frame")
		swatch.Size = UDim2.fromOffset(18, 28)
		swatch.Position = UDim2.fromOffset(10, 8)
		swatch.BackgroundColor3 = pal.emissive
		swatch.BorderSizePixel = 0
		swatch.Parent = row
		styleCorner(swatch, 4)

		local nameLbl = Instance.new("TextLabel")
		nameLbl.Position = UDim2.fromOffset(38, 0)
		nameLbl.Size = UDim2.new(0.65, -40, 1, 0)
		nameLbl.BackgroundTransparency = 1
		nameLbl.TextXAlignment = Enum.TextXAlignment.Left
		nameLbl.Font = Enum.Font.GothamBold
		nameLbl.TextSize = 14
		nameLbl.TextColor3 = Color3.fromRGB(242, 244, 250)
		nameLbl.Text = string.format("%02d. %s", idx, pathName)
		nameLbl.Parent = row

		local pickBtn = Instance.new("TextButton")
		pickBtn.Position = UDim2.new(0.74, 0, 0.5, -14)
		pickBtn.Size = UDim2.new(0.24, -10, 0, 28)
		pickBtn.BackgroundColor3 = if isSelected then Color3.fromRGB(72, 168, 108) else Color3.fromRGB(64, 58, 92)
		pickBtn.Font = Enum.Font.GothamBold
		pickBtn.TextSize = 13
		pickBtn.TextColor3 = Color3.fromRGB(250, 250, 255)
		pickBtn.Text = if isSelected then "ACTIVE" else "AWAKEN"
		pickBtn.Parent = row
		styleCorner(pickBtn, 5)

		pickBtn.MouseButton1Click:Connect(function()
			Remotes.getEvent("PathwayAction"):FireServer({ action = "Select", pathway = pathName })
		end)
	end
end

local function renderSkillTreeModal()
	clearChildren(modalBody)
	clearChildren(modalTabs)
	modalTabs.Visible = true
	modalBody.Position = UDim2.fromOffset(14, 114)
	modalBody.Size = UDim2.new(1, -28, 1, -128)

	local profile = latestState and latestState.profile
	local sp = if profile then profile.skillPoints else 0
	local gold = if profile then profile.gold else 0
	local unlocked = if profile then profile.unlockedSkills else {}

	local unlockedCount = 0
	for _, v in pairs(unlocked) do
		if v then unlockedCount += 1 end
	end

	modalTitle.Text = "ASTRAL CONSTELLATION SKILL TREE (45 NODES)"
	modalSub.Text = string.format("Skill Points: %d  ·  Unlocked: %d / 45  ·  Gold: %d  ·  Leaf Refund: 15g  |  Full Respec: 50g", sp, unlockedCount, gold)

	-- Branch Tabs + Full Respec Button
	for _, branchId in ipairs(SkillTree.BRANCH_ORDER) do
		local tab = Instance.new("TextButton")
		tab.Size = UDim2.new(0.165, -4, 1, 0)
		tab.BackgroundColor3 = if branchId == activeSkillBranch then Color3.fromRGB(224, 174, 48) else Color3.fromRGB(36, 38, 52)
		tab.Font = Enum.Font.GothamBold
		tab.TextSize = 12
		tab.TextColor3 = if branchId == activeSkillBranch then Color3.fromRGB(16, 16, 22) else Color3.fromRGB(225, 228, 240)
		tab.Text = string.upper(branchId)
		tab.Parent = modalTabs
		styleCorner(tab, 5)
		tab.MouseButton1Click:Connect(function()
			activeSkillBranch = branchId
			renderSkillTreeModal()
		end)
	end

	local respecBtn = Instance.new("TextButton")
	respecBtn.Size = UDim2.new(0.17, -4, 1, 0)
	respecBtn.BackgroundColor3 = Color3.fromRGB(152, 46, 56)
	respecBtn.Font = Enum.Font.GothamBold
	respecBtn.TextSize = 11
	respecBtn.TextColor3 = Color3.fromRGB(255, 244, 244)
	respecBtn.Text = "RESPEC (50g)"
	respecBtn.Parent = modalTabs
	styleCorner(respecBtn, 5)
	respecBtn.MouseButton1Click:Connect(function()
		Remotes.getEvent("SkillTreeAction"):FireServer({ action = "FullRespec" })
	end)

	-- Pillar Header
	local hdr = Instance.new("TextLabel")
	hdr.Size = UDim2.new(1, -8, 0, 26)
	hdr.BackgroundTransparency = 1
	hdr.TextXAlignment = Enum.TextXAlignment.Left
	hdr.Font = Enum.Font.GothamBlack
	hdr.TextSize = 15
	hdr.TextColor3 = Color3.fromRGB(245, 206, 98)
	hdr.Text = SkillTree.BRANCH_TITLES[activeSkillBranch] or activeSkillBranch
	hdr.Parent = modalBody

	-- Nodes in selected pillar
	for _, node in ipairs(SkillTree.getNodesByBranch(activeSkillBranch)) do
		local isUnlocked = unlocked[node.id] == true
		local canUnlock, reason = SkillTree.canUnlock(node.id, unlocked, sp)

		local card = Instance.new("Frame")
		card.Size = UDim2.new(1, -8, 0, 64)
		card.BackgroundColor3 = if isUnlocked
			then Color3.fromRGB(38, 54, 48)
			elseif canUnlock then Color3.fromRGB(36, 38, 58)
			else Color3.fromRGB(22, 24, 32)
		card.Parent = modalBody
		styleCorner(card, 7)
		if node.keystone then
			styleStroke(card, Color3.fromRGB(248, 206, 86), 2)
		elseif isUnlocked then
			styleStroke(card, Color3.fromRGB(98, 224, 148), 1.5)
		end

		local titleLbl = Instance.new("TextLabel")
		titleLbl.Position = UDim2.fromOffset(12, 6)
		titleLbl.Size = UDim2.new(0.72, -16, 0, 22)
		titleLbl.BackgroundTransparency = 1
		titleLbl.TextXAlignment = Enum.TextXAlignment.Left
		titleLbl.Font = Enum.Font.GothamBlack
		titleLbl.TextSize = 14
		titleLbl.TextColor3 = if node.keystone then Color3.fromRGB(255, 218, 92) else Color3.fromRGB(242, 244, 250)
		titleLbl.Text = string.format("[Tier %d · %d SP] %s", node.tier, node.cost, node.name)
		titleLbl.Parent = card

		local descLbl = Instance.new("TextLabel")
		descLbl.Position = UDim2.fromOffset(12, 28)
		descLbl.Size = UDim2.new(0.72, -16, 0, 30)
		descLbl.BackgroundTransparency = 1
		descLbl.TextXAlignment = Enum.TextXAlignment.Left
		descLbl.TextWrapped = true
		descLbl.Font = Enum.Font.Gotham
		descLbl.TextSize = 12
		descLbl.TextColor3 = Color3.fromRGB(196, 202, 218)
		descLbl.Text = node.desc
		descLbl.Parent = card

		local btn = Instance.new("TextButton")
		btn.Position = UDim2.new(0.74, 0, 0.5, -16)
		btn.Size = UDim2.new(0.24, -10, 0, 32)
		btn.Font = Enum.Font.GothamBold
		btn.TextSize = 12
		btn.Parent = card
		styleCorner(btn, 6)

		if isUnlocked then
			local canRefund = SkillTree.canRefundLeaf(node.id, unlocked)
			btn.BackgroundColor3 = if canRefund then Color3.fromRGB(132, 72, 48) else Color3.fromRGB(58, 128, 86)
			btn.TextColor3 = Color3.fromRGB(250, 250, 255)
			btn.Text = if canRefund then "REFUND (15g)" else "UNLOCKED"
			if canRefund then
				btn.MouseButton1Click:Connect(function()
					Remotes.getEvent("SkillTreeAction"):FireServer({ action = "RefundLeaf", nodeId = node.id })
				end)
			end
		elseif canUnlock then
			btn.BackgroundColor3 = Color3.fromRGB(224, 174, 48)
			btn.TextColor3 = Color3.fromRGB(16, 16, 22)
			btn.Text = "UNLOCK"
			btn.MouseButton1Click:Connect(function()
				Remotes.getEvent("SkillTreeAction"):FireServer({ action = "Unlock", nodeId = node.id })
			end)
		else
			btn.BackgroundColor3 = Color3.fromRGB(48, 48, 60)
			btn.TextColor3 = Color3.fromRGB(156, 160, 176)
			btn.Text = "LOCKED"
			descLbl.Text = node.desc .. "  (" .. reason .. ")"
		end
	end
end

local function renderForgeModal()
	clearChildren(modalBody)
	clearChildren(modalTabs)
	modalTabs.Visible = false
	modalBody.Position = UDim2.fromOffset(14, 72)
	modalBody.Size = UDim2.new(1, -28, 1, -86)

	local profile = latestState and latestState.profile
	local gold = if profile then profile.gold else 0
	local mats = if profile then profile.materials else {}
	local owned = if profile then profile.ownedWeapons else {}
	local equipped = if profile then profile.equippedWeapon else "iron_shortsword"

	local matParts: { string } = {}
	for _, matName in ipairs(WeaponsAndForging.MATERIALS) do
		local qty = mats[matName] or 0
		if qty > 0 then
			table.insert(matParts, string.format("%s: %d", matName, qty))
		end
	end

	modalTitle.Text = "BLACKSMITH FORGE & INVENTORY"
	modalSub.Text = string.format("Gold: %dg  |  Materials: %s", gold, if #matParts > 0 then table.concat(matParts, " · ") else "Defeat enemies for ores")

	for _, weaponId in ipairs(WeaponsAndForging.WEAPON_ORDER) do
		local wpn = WeaponsAndForging.WEAPONS[weaponId]
		local isOwned = owned[weaponId] == true
		local isEquipped = (equipped == weaponId)

		local reqParts: { string } = {}
		if wpn.goldCost > 0 then
			table.insert(reqParts, tostring(wpn.goldCost) .. "g")
		end
		for matName, qty in pairs(wpn.materials) do
			table.insert(reqParts, string.format("%dx %s", qty, matName))
		end

		local card = Instance.new("Frame")
		card.Size = UDim2.new(1, -8, 0, 68)
		card.BackgroundColor3 = if isEquipped then Color3.fromRGB(44, 42, 62) else Color3.fromRGB(24, 26, 36)
		card.Parent = modalBody
		styleCorner(card, 7)
		if isEquipped then
			styleStroke(card, wpn.bladeColor, 2)
		end

		local swatch = Instance.new("Frame")
		swatch.Size = UDim2.fromOffset(14, 44)
		swatch.Position = UDim2.fromOffset(10, 12)
		swatch.BackgroundColor3 = wpn.bladeColor
		swatch.BorderSizePixel = 0
		swatch.Parent = card
		styleCorner(swatch, 4)

		local nameLbl = Instance.new("TextLabel")
		nameLbl.Position = UDim2.fromOffset(34, 6)
		nameLbl.Size = UDim2.new(0.68, -36, 0, 22)
		nameLbl.BackgroundTransparency = 1
		nameLbl.TextXAlignment = Enum.TextXAlignment.Left
		nameLbl.Font = Enum.Font.GothamBlack
		nameLbl.TextSize = 14
		nameLbl.TextColor3 = Color3.fromRGB(245, 245, 250)
		nameLbl.Text = string.format("%s  (%d DMG · %s)", wpn.name, wpn.damage, wpn.category)
		nameLbl.Parent = card

		local descLbl = Instance.new("TextLabel")
		descLbl.Position = UDim2.fromOffset(34, 28)
		descLbl.Size = UDim2.new(0.68, -36, 0, 34)
		descLbl.BackgroundTransparency = 1
		descLbl.TextXAlignment = Enum.TextXAlignment.Left
		descLbl.TextWrapped = true
		descLbl.Font = Enum.Font.Gotham
		descLbl.TextSize = 12
		descLbl.TextColor3 = Color3.fromRGB(194, 200, 216)
		descLbl.Text = wpn.desc .. (if #reqParts > 0 and not isOwned then "  |  Recipe: " .. table.concat(reqParts, ", ") else "")
		descLbl.Parent = card

		local btn = Instance.new("TextButton")
		btn.Position = UDim2.new(0.74, 0, 0.5, -16)
		btn.Size = UDim2.new(0.24, -10, 0, 32)
		btn.Font = Enum.Font.GothamBlack
		btn.TextSize = 13
		btn.Parent = card
		styleCorner(btn, 6)

		if isEquipped then
			btn.BackgroundColor3 = Color3.fromRGB(68, 162, 102)
			btn.TextColor3 = Color3.fromRGB(250, 255, 250)
			btn.Text = "EQUIPPED"
		elseif isOwned then
			btn.BackgroundColor3 = Color3.fromRGB(72, 118, 212)
			btn.TextColor3 = Color3.fromRGB(250, 252, 255)
			btn.Text = "EQUIP"
			btn.MouseButton1Click:Connect(function()
				Remotes.getEvent("ForgeAction"):FireServer({ action = "Equip", weaponId = weaponId })
			end)
		else
			btn.BackgroundColor3 = Color3.fromRGB(224, 152, 48)
			btn.TextColor3 = Color3.fromRGB(16, 16, 22)
			btn.Text = "FORGE"
			btn.MouseButton1Click:Connect(function()
				Remotes.getEvent("ForgeAction"):FireServer({ action = "Forge", weaponId = weaponId })
			end)
		end
	end
end

function HudAndMenus.openModal(name: string)
	if activeModalName == name and modalFrame.Visible then
		HudAndMenus.closeModal()
		return
	end
	activeModalName = name
	modalFrame.Visible = true
	if name == "Pathways" then
		renderPathwaysModal()
	elseif name == "SkillTree" then
		renderSkillTreeModal()
	elseif name == "Forge" then
		renderForgeModal()
	end
end

function HudAndMenus.closeModal()
	activeModalName = nil
	if modalFrame then
		modalFrame.Visible = false
	end
end

function HudAndMenus.isModalOpen(): boolean
	return modalFrame ~= nil and modalFrame.Visible
end

function HudAndMenus.updateState(state: any)
	latestState = state
	if not screenGui then
		return
	end

	local hp = tonumber(state.hp) or 100
	local maxHp = math.max(1, tonumber(state.maxHp) or 100)
	local stam = tonumber(state.stamina) or 100
	local maxStam = math.max(1, tonumber(state.maxStamina) or 100)
	local spirit = tonumber(state.spirit) or 100
	local maxSpirit = math.max(1, tonumber(state.maxSpirit) or 100)
	local profile = state.profile
	local pal = Pathways.getPalette(profile.pathway)

	hpFill.Size = UDim2.fromScale(math.clamp(hp / maxHp, 0, 1), 1)
	hpText.Text = string.format("HP  %d / %d", hp, maxHp)

	stamFill.Size = UDim2.fromScale(math.clamp(stam / maxStam, 0, 1), 1)
	stamText.Text = string.format("STAMINA  %d / %d", stam, maxStam)

	spiritFill.Size = UDim2.fromScale(math.clamp(spirit / maxSpirit, 0, 1), 1)
	spiritFill.BackgroundColor3 = pal.emissive
	spiritText.Text = string.format("SPIRITUALITY  %d / %d", spirit, maxSpirit)

	statusLine.Text = string.format(
		"Lv.%d (%d/%d XP)  ·  %dg  ·  %s (Seq %d)  ·  %d SP",
		profile.level,
		profile.xp,
		tonumber(state.xpForNext) or 80,
		profile.gold,
		profile.pathway,
		profile.sequence,
		profile.skillPoints
	)
	local wpn = WeaponsAndForging.getWeapon(profile.equippedWeapon)
	weaponLine.Text = string.format("Weapon: %s (%d DMG)", wpn.name, wpn.damage)
	auraBadge.Text = if state.auraActive then "AURA: ACTIVE [H]" else "AURA: OFF [H]"
	auraBadge.TextColor3 = if state.auraActive then pal.emissive else Color3.fromRGB(165, 170, 188)

	-- Refresh open modal live
	if modalFrame.Visible and activeModalName then
		if activeModalName == "Pathways" then
			renderPathwaysModal()
		elseif activeModalName == "SkillTree" then
			renderSkillTreeModal()
		elseif activeModalName == "Forge" then
			renderForgeModal()
		end
	end
end

function HudAndMenus.updateBoss(payload: any)
	if not bossFrame then
		return
	end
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
	if not toastLabel then
		return
	end
	toastToken += 1
	local myToken = toastToken
	toastLabel.Text = text
	toastLabel.TextColor3 = color or Color3.fromRGB(245, 206, 98)
	toastLabel.Visible = true
	task.delay(3.2, function()
		if toastToken == myToken and toastLabel then
			toastLabel.Visible = false
		end
	end)
end

function HudAndMenus.init()
	local player = Players.LocalPlayer
	local playerGui = player:WaitForChild("PlayerGui")

	local old = playerGui:FindFirstChild("TarosHud")
	if old then
		old:Destroy()
	end

	screenGui = Instance.new("ScreenGui")
	screenGui.Name = "TarosHud"
	screenGui.ResetOnSpawn = false
	screenGui.Parent = playerGui

	-- 1. Boss Bar (Top Center)
	bossFrame = Instance.new("Frame")
	bossFrame.Size = UDim2.fromOffset(480, 52)
	bossFrame.Position = UDim2.new(0.5, -240, 0, 14)
	bossFrame.BackgroundColor3 = Color3.fromRGB(16, 16, 24)
	bossFrame.BackgroundTransparency = 0.15
	bossFrame.Visible = false
	bossFrame.Parent = screenGui
	styleCorner(bossFrame, 8)
	styleStroke(bossFrame, Color3.fromRGB(245, 168, 52), 1.5)

	bossTitle = Instance.new("TextLabel")
	bossTitle.Size = UDim2.new(1, -16, 0, 22)
	bossTitle.Position = UDim2.fromOffset(8, 3)
	bossTitle.BackgroundTransparency = 1
	bossTitle.Font = Enum.Font.GothamBlack
	bossTitle.TextSize = 14
	bossTitle.TextColor3 = Color3.fromRGB(255, 212, 102)
	bossTitle.Text = "TAROS ELEMENT TITAN"
	bossTitle.Parent = bossFrame

	bossHpFill, bossHpText = makeBar(bossFrame, 25, Color3.fromRGB(218, 48, 58), "620 / 620")

	-- 2. Toast Banner
	toastLabel = Instance.new("TextLabel")
	toastLabel.Size = UDim2.fromOffset(520, 32)
	toastLabel.Position = UDim2.new(0.5, -260, 0, 74)
	toastLabel.BackgroundColor3 = Color3.fromRGB(14, 15, 22)
	toastLabel.BackgroundTransparency = 0.25
	toastLabel.Font = Enum.Font.GothamBold
	toastLabel.TextSize = 14
	toastLabel.TextColor3 = Color3.fromRGB(245, 206, 98)
	toastLabel.Visible = false
	toastLabel.Parent = screenGui
	styleCorner(toastLabel, 6)

	-- 3. Vital Bars Panel (Bottom Left)
	local vitals = Instance.new("Frame")
	vitals.Size = UDim2.fromOffset(330, 146)
	vitals.Position = UDim2.new(0, 16, 1, -162)
	vitals.BackgroundColor3 = Color3.fromRGB(16, 18, 26)
	vitals.BackgroundTransparency = 0.15
	vitals.Parent = screenGui
	styleCorner(vitals, 10)
	styleStroke(vitals, Color3.fromRGB(212, 168, 68), 1.5)

	statusLine = Instance.new("TextLabel")
	statusLine.Position = UDim2.fromOffset(10, 6)
	statusLine.Size = UDim2.new(1, -20, 0, 20)
	statusLine.BackgroundTransparency = 1
	statusLine.TextXAlignment = Enum.TextXAlignment.Left
	statusLine.Font = Enum.Font.GothamBold
	statusLine.TextSize = 12
	statusLine.TextColor3 = Color3.fromRGB(248, 220, 128)
	statusLine.Text = "Lv.1 · Unawakened Mortal (Seq 10)"
	statusLine.Parent = vitals

	hpFill, hpText = makeBar(vitals, 30, Color3.fromRGB(212, 54, 66), "HP 100 / 100")
	stamFill, stamText = makeBar(vitals, 58, Color3.fromRGB(54, 186, 112), "STAMINA 100 / 100")
	spiritFill, spiritText = makeBar(vitals, 86, Color3.fromRGB(148, 96, 248), "SPIRITUALITY 100 / 100")

	weaponLine = Instance.new("TextLabel")
	weaponLine.Position = UDim2.fromOffset(10, 114)
	weaponLine.Size = UDim2.new(0.60, -10, 0, 22)
	weaponLine.BackgroundTransparency = 1
	weaponLine.TextXAlignment = Enum.TextXAlignment.Left
	weaponLine.Font = Enum.Font.GothamBold
	weaponLine.TextSize = 12
	weaponLine.TextColor3 = Color3.fromRGB(212, 220, 236)
	weaponLine.Text = "Weapon: Iron Shortsword (18 DMG)"
	weaponLine.Parent = vitals

	auraBadge = Instance.new("TextLabel")
	auraBadge.Position = UDim2.new(0.60, 0, 0, 114)
	auraBadge.Size = UDim2.new(0.40, -10, 0, 22)
	auraBadge.BackgroundTransparency = 1
	auraBadge.TextXAlignment = Enum.TextXAlignment.Right
	auraBadge.Font = Enum.Font.GothamBlack
	auraBadge.TextSize = 11
	auraBadge.TextColor3 = Color3.fromRGB(165, 170, 188)
	auraBadge.Text = "AURA: OFF [H]"
	auraBadge.Parent = vitals

	-- 4. Bottom-Right Controls & Menu Buttons
	local bar = Instance.new("Frame")
	bar.Size = UDim2.fromOffset(470, 74)
	bar.Position = UDim2.new(1, -486, 1, -90)
	bar.BackgroundColor3 = Color3.fromRGB(16, 18, 26)
	bar.BackgroundTransparency = 0.18
	bar.Parent = screenGui
	styleCorner(bar, 10)
	styleStroke(bar, Color3.fromRGB(92, 96, 122), 1.2)

	local keysHint = Instance.new("TextLabel")
	keysHint.Position = UDim2.fromOffset(10, 6)
	keysHint.Size = UDim2.new(1, -20, 0, 22)
	keysHint.BackgroundTransparency = 1
	keysHint.Font = Enum.Font.GothamBold
	keysHint.TextSize = 11
	keysHint.TextColor3 = Color3.fromRGB(205, 212, 228)
	keysHint.Text = "[Shift] Sprint · [LMB] Combo · [F] Parry · [Q] Dodge · [H] Aura · [Z/X/C] Skills"
	keysHint.Parent = bar

	local buttonsRow = Instance.new("Frame")
	buttonsRow.Position = UDim2.fromOffset(10, 32)
	buttonsRow.Size = UDim2.new(1, -20, 0, 34)
	buttonsRow.BackgroundTransparency = 1
	buttonsRow.Parent = bar
	local rowLayout = Instance.new("UIListLayout")
	rowLayout.FillDirection = Enum.FillDirection.Horizontal
	rowLayout.Padding = UDim.new(0, 8)
	rowLayout.Parent = buttonsRow

	local menuSpecs = {
		{ label = "[P] 31 Pathways", key = "Pathways", col = Color3.fromRGB(118, 72, 212) },
		{ label = "[K] Skill Tree", key = "SkillTree", col = Color3.fromRGB(208, 158, 42) },
		{ label = "[B] Forge & Gear", key = "Forge", col = Color3.fromRGB(208, 96, 42) },
	}
	for _, spec in ipairs(menuSpecs) do
		local b = Instance.new("TextButton")
		b.Size = UDim2.new(0.333, -6, 1, 0)
		b.BackgroundColor3 = spec.col
		b.Font = Enum.Font.GothamBlack
		b.TextSize = 12
		b.TextColor3 = Color3.fromRGB(252, 252, 255)
		b.Text = spec.label
		b.Parent = buttonsRow
		styleCorner(b, 6)
		b.MouseButton1Click:Connect(function()
			HudAndMenus.openModal(spec.key)
		end)
	end

	-- 5. Shared Center Modal Window
	modalFrame = Instance.new("Frame")
	modalFrame.Size = UDim2.fromOffset(660, 470)
	modalFrame.Position = UDim2.new(0.5, -330, 0.5, -235)
	modalFrame.BackgroundColor3 = Color3.fromRGB(16, 17, 25)
	modalFrame.Visible = false
	modalFrame.Parent = screenGui
	styleCorner(modalFrame, 12)
	styleStroke(modalFrame, Color3.fromRGB(235, 192, 82), 2)

	modalTitle = Instance.new("TextLabel")
	modalTitle.Position = UDim2.fromOffset(16, 12)
	modalTitle.Size = UDim2.new(1, -90, 0, 26)
	modalTitle.BackgroundTransparency = 1
	modalTitle.TextXAlignment = Enum.TextXAlignment.Left
	modalTitle.Font = Enum.Font.GothamBlack
	modalTitle.TextSize = 18
	modalTitle.TextColor3 = Color3.fromRGB(252, 218, 108)
	modalTitle.Text = "MENU"
	modalTitle.Parent = modalFrame

	modalSub = Instance.new("TextLabel")
	modalSub.Position = UDim2.fromOffset(16, 40)
	modalSub.Size = UDim2.new(1, -32, 0, 22)
	modalSub.BackgroundTransparency = 1
	modalSub.TextXAlignment = Enum.TextXAlignment.Left
	modalSub.Font = Enum.Font.GothamBold
	modalSub.TextSize = 12
	modalSub.TextColor3 = Color3.fromRGB(196, 202, 220)
	modalSub.Text = ""
	modalSub.Parent = modalFrame

	local closeBtn = Instance.new("TextButton")
	closeBtn.Size = UDim2.fromOffset(32, 32)
	closeBtn.Position = UDim2.new(1, -44, 0, 10)
	closeBtn.BackgroundColor3 = Color3.fromRGB(168, 48, 58)
	closeBtn.Font = Enum.Font.GothamBlack
	closeBtn.TextSize = 16
	closeBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	closeBtn.Text = "X"
	closeBtn.Parent = modalFrame
	styleCorner(closeBtn, 6)
	closeBtn.MouseButton1Click:Connect(function()
		HudAndMenus.closeModal()
	end)

	modalTabs = Instance.new("Frame")
	modalTabs.Position = UDim2.fromOffset(14, 70)
	modalTabs.Size = UDim2.new(1, -28, 0, 34)
	modalTabs.BackgroundTransparency = 1
	modalTabs.Visible = false
	modalTabs.Parent = modalFrame
	local tabLayout = Instance.new("UIListLayout")
	tabLayout.FillDirection = Enum.FillDirection.Horizontal
	tabLayout.Padding = UDim.new(0, 6)
	tabLayout.Parent = modalTabs

	modalBody = Instance.new("ScrollingFrame")
	modalBody.Position = UDim2.fromOffset(14, 72)
	modalBody.Size = UDim2.new(1, -28, 1, -86)
	modalBody.BackgroundTransparency = 1
	modalBody.ScrollBarThickness = 6
	modalBody.AutomaticCanvasSize = Enum.AutomaticSize.Y
	modalBody.CanvasSize = UDim2.fromOffset(0, 0)
	modalBody.Parent = modalFrame

	local bodyLayout = Instance.new("UIListLayout")
	bodyLayout.Padding = UDim.new(0, 8)
	bodyLayout.Parent = modalBody
end

return HudAndMenus
