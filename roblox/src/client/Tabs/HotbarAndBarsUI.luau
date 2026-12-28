--!strict
-- Core HUD Chrome, 4-Slot Hotbar, Status Bars, Drawer, Foresight Pips, Skill Stack & Mobile Cluster
-- Tagged purely via TarosStyleSheet classes (.BarHealth, .BarEnergy, .BarExp, .BarMastery, .TarosPanel,
-- .TarosCard, .TarosButton) for instant live re-skinning. Uses matte SmoothPlastic for Air Step ring.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CombatConfig = require(Shared:WaitForChild("CombatConfig"))
local CombatStyleRegistry = require(Shared:WaitForChild("CombatStyleRegistry"))
local CooldownConfig = require(Shared:WaitForChild("CooldownConfig"))
local DevArsenalConfig = require(Shared:WaitForChild("DevArsenalConfig"))
local HarborGrappleConfig = require(Shared:WaitForChild("HarborGrappleConfig"))
local SpiritHerbRegistry = require(Shared:WaitForChild("Herbs"):WaitForChild("SpiritHerbRegistry"))
local PathwayRegistry = require(Shared:WaitForChild("Pathways"):WaitForChild("PathwayRegistry"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local WeaponsCatalog = require(Shared:WaitForChild("WeaponsCatalog"))
local CooldownHUDController = require(script.Parent.Parent:WaitForChild("CooldownHUDController"))
local TarosStyleSheet: any = nil
do
	local mod = script.Parent and script.Parent.Parent and script.Parent.Parent:FindFirstChild("TarosStyleSheet")
	if mod then
		local ok, loaded = pcall(require, mod)
		if ok then
			TarosStyleSheet = loaded
		end
	end
end

local AIM_CLASSES = { "TarosStateActiveSoft", "TarosStateIdleGreen" }
local SHIFT_LOCK_CLASSES = { "TarosStateActive", "TarosStateIdleGreen" }
local QUEUED_CLASSES = { "TarosStateQueued", "TarosStateUnqueued" }
local HOTBAR_CLASSES = { "TarosStateSelected", "TarosStateIdle" }
local AURA_CLASSES = { "TarosStateAura", "TarosStatePillIdle" }
local INSTINCT_CLASSES = { "TarosStateBroken", "TarosStateInstinct", "TarosStatePillIdle" }
local PIP_CLASSES = { "TarosPipBroken", "TarosPipReady", "TarosPipEmpty" }
local SPRINT_CLASSES = { "TarosStateSprintOn", "TarosStateSprintOff" }
local BLOCK_CLASSES = { "TarosStateBlockOn", "TarosStateBlockOff" }

local function styleSetClass(inst: Instance?, cls: string, group: { string }?)
	if TarosStyleSheet and type(TarosStyleSheet.setClass) == "function" then
		pcall(TarosStyleSheet.setClass, inst, cls, group)
	end
end

local function styleSetInk(inst: Instance?, color: Color3?)
	if TarosStyleSheet and type(TarosStyleSheet.setSemanticInk) == "function" then
		pcall(TarosStyleSheet.setSemanticInk, inst, color)
	end
end

local function styleSetFill(inst: Instance?, color: Color3?)
	if TarosStyleSheet and type(TarosStyleSheet.setSemanticFill) == "function" then
		pcall(TarosStyleSheet.setSemanticFill, inst, color)
	end
end

local HotbarAndBarsUI = {}

-- Cached UI references
local islandBanner: TextLabel; local clockBanner: TextLabel
local bossFrame: Frame; local bossSizeLimit: UISizeConstraint; local bossTitle: TextLabel; local bossHpFill: Frame; local bossHpText: TextLabel
local toastLabel: TextLabel; local tradeInviteBanner: Frame; local tradeInviteLabel: TextLabel; local crosshairFrame: Frame
local leftCol: Frame; local currencyCard: Frame; local menuToggleBtn: TextButton
local veritsLabel: TextLabel; local tarotsLabel: TextLabel; local auraLabel: TextLabel
local devArsenalBtn: TextButton?; local menuDrawer: Frame; local drawerGrid: UIGridLayout; local drawerPadding: UIPadding
local questCard: Frame; local questText: TextLabel; local questProgFill: Frame; local questRepeatBtn: TextButton
local controlsLegendLabel: TextLabel
local bottomCenter: Frame; local bcLimit: UISizeConstraint; local statusStrip: Frame
local furyBg: Frame; local furyFill: Frame; local furyText: TextLabel
local elementalBg: Frame; local elementalFill: Frame; local elementalText: TextLabel
local postureBg: Frame; local postureFill: Frame; local postureText: TextLabel
local resonanceBadge: TextLabel; local selfDuoBadge: TextLabel; local suppressionBadge: TextLabel
local barsArea: Frame; local hpBgFrame: Frame; local energyBgFrame: Frame; local xpBgFrame: Frame; local masteryBgFrame: Frame
local hpFill: Frame; local hpText: TextLabel; local energyFill: Frame; local energyText: TextLabel
local xpFill: Frame; local xpText: TextLabel; local masteryFill: Frame; local masteryText: TextLabel
local diamondBadge: Frame; local levelValueLabel: TextLabel; local hotbarRow: Frame; local hbLayout: UIListLayout
local hotbarButtons: { TextButton } = {}; local potionReadyBadge: TextLabel
local rightTop: Frame; local busoPill: TextButton; local instinctPill: TextButton; local aimBtn: TextButton; local desktopBeastBtn: TextButton
local skillStackFrame: Frame; local mobileCluster: Frame
local mobileSprintBtn: TextButton?; local mobileBeastBtn: TextButton?; local mobileBlockBtn: TextButton?; local mobileShiftLockBtn: TextButton?

-- Internal transient HUD state
local crosshairEnabled = false; local hasActiveQuest = false; local lastSkillSig = ""; local localEnergy = 100
local mobileSprintOn = false; local mobileBlockHeld = false; local mobileAirJumpsUsed = 0
local mobileLastAirJump = 0; local mobileLastDodge = 0; local MAX_MOBILE_AIR_JUMPS = 6
local localStunUntil = 0; local bufferedCounterKey: string? = nil; local stunResetToken = 0; local toastToken = 0
local skillButtonsByKey: { [string]: TextButton } = {}; local skillBaseTextByKey: { [string]: string } = {}
local latestSkillDescriptors: { { key: string, name: string, skillUid: string?, locked: boolean? } } = {}

local function getSiblingController(modName: string): any
	local mod = script.Parent.Parent and script.Parent.Parent:FindFirstChild(modName)
	if not mod then return nil end
	local ok, ctrl = pcall(require, mod)
	return if ok then ctrl else nil
end

local function mk(className: string, parent: Instance, props: { [string]: any }): any
	local inst: any = Instance.new(className)
	for k, v in pairs(props) do inst[k] = v end
	inst.Parent = parent
	return inst
end

local function makeBar(ctx: any, parent: Instance, pos: UDim2, size: UDim2, barClass: string, fallbackCol: Color3, txt: string): (Frame, TextLabel)
	local bg = mk("Frame", parent, { Position = pos, Size = size, BorderSizePixel = 0 })
	ctx.styleCorner(bg, 5); ctx.styleStroke(bg, Color3.fromRGB(10, 10, 14), 1.8); ctx.tag(bg, "TarosPanelAlt")
	local fill = mk("Frame", bg, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = ctx.clampMatteInk(fallbackCol), BorderSizePixel = 0 })
	ctx.styleCorner(fill, 4); if barClass ~= "" then ctx.tag(fill, barClass) end
	local t = mk("TextLabel", bg, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, TextSize = 11, TextTruncate = Enum.TextTruncate.AtEnd, TextStrokeTransparency = 1, Text = txt })
	ctx.tag(t, "TarosBody")
	return fill, t
end

local function spawnMobileAirStepRing(pos: Vector3)
	local ring = mk("Part", Workspace, {
		Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.18, 3.2, 3.2),
		Color = Color3.fromRGB(204, 214, 217), Material = Enum.Material.SmoothPlastic,
		Transparency = 0.25, Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false,
		CFrame = CFrame.new(pos - Vector3.new(0, 2.8, 0)) * CFrame.Angles(0, 0, math.rad(90)),
	})
	local tw = TweenService:Create(ring, TweenInfo.new(0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.new(0.08, 8.5, 8.5), Transparency = 1 })
	tw.Completed:Connect(function() if ring.Parent then ring:Destroy() end end)
	tw:Play()
end

function HotbarAndBarsUI.getRefs(): { [string]: any }
	return {
		islandBanner = islandBanner, clockBanner = clockBanner, currencyCard = currencyCard,
		tradeInviteBanner = tradeInviteBanner, tradeInviteLabel = tradeInviteLabel,
		menuDrawer = menuDrawer, devArsenalBtn = devArsenalBtn, questRepeatBtn = questRepeatBtn,
		skillStackFrame = skillStackFrame, mobileCluster = mobileCluster,
	}
end
function HotbarAndBarsUI.isCrosshairEnabled(): boolean return crosshairEnabled end
function HotbarAndBarsUI.getCurrentSkillSlots(): { { key: string, name: string, skillUid: string?, locked: boolean? } } return latestSkillDescriptors end
function HotbarAndBarsUI.resetMobileAirJumps() mobileAirJumpsUsed = 0 end

function HotbarAndBarsUI.showToast(ctx: any, text: string, color: Color3?)
	if not toastLabel then return end
	toastToken += 1; local myToken = toastToken
	toastLabel.Text = text
	if TarosStyleSheet then
		styleSetInk(toastLabel, if color then ctx.clampMatteInk(color) else Color3.fromRGB(214, 186, 92))
	else
		toastLabel.TextColor3 = if color then ctx.clampMatteInk(color) else Color3.fromRGB(214, 186, 92)
	end
	toastLabel.Visible = true
	task.delay(3.5, function() if toastToken == myToken and toastLabel then toastLabel.Visible = false end end)
end

function HotbarAndBarsUI.updateClock(snap: any)
	if not clockBanner or typeof(snap) ~= "table" then return end
	clockBanner.Text = string.format("Day %d/20 (%s · %dm left) | %s", snap.daySlot or 0, if snap.isNight then "Night" else "Day", math.floor((tonumber(snap.secondsRemainingInDay) or 0) / 60), snap.activePhenomenonName or "Calm Seas")
end

function HotbarAndBarsUI.updateBoss(payload: any)
	if not bossFrame then return end
	if typeof(payload) ~= "table" or not payload.active then bossFrame.Visible = false; return end
	bossFrame.Visible = true
	local hp, maxHp = tonumber(payload.hp) or 0, math.max(1, tonumber(payload.maxHp) or 1)
	local archTag = if typeof(payload.archetype) == "string" and payload.archetype ~= "" then (" " .. payload.archetype) else ""
	bossTitle.Text = string.format("%s%s · PHASE %d%s", tostring(payload.name or "BOSS"), archTag, tonumber(payload.phase) or 1, if payload.staggered then " [STAGGERED!]" else "")
	bossHpFill.Size = UDim2.fromScale(math.clamp(hp / maxHp, 0, 1), 1)
	bossHpText.Text = string.format("%d / %d", hp, maxHp)
end

function HotbarAndBarsUI.toggleCrosshair()
	crosshairEnabled = not crosshairEnabled
	if crosshairFrame then crosshairFrame.Visible = crosshairEnabled end
	if aimBtn then
		if TarosStyleSheet then
			styleSetClass(aimBtn, if crosshairEnabled then "TarosStateActiveSoft" else "TarosStateIdleGreen", AIM_CLASSES)
		else
			aimBtn.BackgroundColor3 = if crosshairEnabled then Color3.fromRGB(40, 96, 54) else Color3.fromRGB(28, 48, 34)
		end
		aimBtn.Text = if crosshairEnabled then "AIM: ON" else "AIM"
	end
	if mobileShiftLockBtn then
		if TarosStyleSheet then
			styleSetClass(mobileShiftLockBtn, if crosshairEnabled then "TarosStateActive" else "TarosStateIdleGreen", SHIFT_LOCK_CLASSES)
		else
			mobileShiftLockBtn.BackgroundColor3 = if crosshairEnabled then Color3.fromRGB(40, 128, 68) else Color3.fromRGB(36, 48, 42)
		end
		mobileShiftLockBtn.Text = if crosshairEnabled then "LOCK\nON" else "LOCK\nAIM"
		local st = mobileShiftLockBtn:FindFirstChildOfClass("UIStroke")
		if st then st.Color = if crosshairEnabled then Color3.fromRGB(68, 214, 118) else Color3.fromRGB(16, 16, 24) end
	end
end

function HotbarAndBarsUI.syncQuestCardVisibility(ctx: any)
	local compact, drawerOpen, helmSeated = ctx.isCompactLayout(), ctx.isMenuDrawerOpen(), ctx.isNavalHelmSeated()
	if skillStackFrame then skillStackFrame.Visible = (not helmSeated) and (not (compact and drawerOpen)) end
	if rightTop then rightTop.Visible = not (compact and drawerOpen) end
	if not questCard then return end
	local devVis = ctx.isAuthDev() and devArsenalBtn ~= nil and devArsenalBtn.Visible
	if questRepeatBtn then
		questRepeatBtn.Visible = ctx.isRepeatQuestAvailable() and not hasActiveQuest and not helmSeated and (not compact or not drawerOpen)
		questRepeatBtn.Position = if compact then UDim2.fromOffset(if devVis then 50 else 0, 48) else UDim2.fromOffset(0, if drawerOpen then 424 else 122)
		questRepeatBtn.Size = if compact then UDim2.fromOffset(if devVis then 120 else 170, 44) else UDim2.fromOffset(220, 44)
	end
	if not hasActiveQuest or helmSeated then questCard.Visible = false; return end
	questCard.Position = if compact then UDim2.fromOffset(if devVis then 50 else 0, 48) else UDim2.fromOffset(0, if drawerOpen then 424 else 122)
	questCard.Size = if compact then UDim2.fromOffset(if devVis then 120 else 170, 48) else UDim2.fromOffset(220, 56)
	questCard.Visible = if compact then not drawerOpen else true
end

function HotbarAndBarsUI.refreshSkillStunVisuals()
	local stunned = os.clock() < localStunUntil
	for key, btn in pairs(skillButtonsByKey) do
		if btn and btn.Parent then
			local st = btn:FindFirstChildOfClass("UIStroke")
			local queued = stunned and bufferedCounterKey == key
			btn.Text = if queued then string.format("[%s]\n[COUNTER QUEUED]", key) else (skillBaseTextByKey[key] or ("[" .. key .. "]"))
			if TarosStyleSheet then
				styleSetClass(btn, if queued then "TarosStateQueued" else "TarosStateUnqueued", QUEUED_CLASSES)
			else
				btn.TextColor3 = if queued then Color3.fromRGB(64, 198, 216) else Color3.fromRGB(214, 214, 216)
				btn.BackgroundColor3 = if queued then Color3.fromRGB(16, 44, 58) else Color3.fromRGB(22, 26, 38)
			end
			if st then st.Color = if queued then Color3.fromRGB(64, 198, 216) else Color3.fromRGB(98, 112, 148); st.Thickness = if queued then 2.2 else 1.4 end
		end
	end
end

function HotbarAndBarsUI.setBufferedCounterState(key: string?, stunDur: number?)
	local dur = math.clamp(tonumber(stunDur) or 1.75, 0.25, 3.0)
	localStunUntil = os.clock() + dur
	if key and key ~= "" then bufferedCounterKey = string.upper(key) end
	stunResetToken += 1; local myTok = stunResetToken
	HotbarAndBarsUI.refreshSkillStunVisuals()
	task.delay(dur + 0.05, function()
		if stunResetToken == myTok then localStunUntil = 0; bufferedCounterKey = nil; HotbarAndBarsUI.refreshSkillStunVisuals() end
	end)
end

function HotbarAndBarsUI.rebuildContextualSkills(ctx: any, slot: number, profile: any)
	local compact = ctx.isCompactLayout()
	local sig = string.format("%d|%s|%s|%s|%s", slot, tostring(profile.activeHerbId or ""), tostring(profile.equippedWeapon or ""), tostring(profile.activePathwayId or ""), tostring(compact))
	if sig == lastSkillSig then HotbarAndBarsUI.refreshSkillStunVisuals(); return end
	lastSkillSig = sig

	ctx.clearChildren(skillStackFrame); CooldownHUDController.clearBindings(); table.clear(latestSkillDescriptors)
	skillButtonsByKey = {}; skillBaseTextByKey = {}

	local skills: { { key: string, label: string } } = {}
	if slot == 1 then
		local style = CombatStyleRegistry.get(profile.activeCombatStyleId)
		local styleMas = (profile.masteryArchive and profile.masteryArchive["melee:" .. style.id]) or 1
		for _, mv in ipairs(style.moves) do
			table.insert(skills, { key = mv.key, label = mv.name .. (if styleMas < mv.masteryReq then (" (M" .. tostring(mv.masteryReq) .. ")") else "") })
		end
	elseif slot == 2 and profile.activeHerbId then
		local hDef = SpiritHerbRegistry.get(profile.activeHerbId)
		local m: any = if DevArsenalConfig.isDeveloperFruit(profile.activeHerbId) then DevArsenalConfig.SHINMEI_FRUIT_DEF.moves elseif hDef then hDef.moves else nil
		if m then skills = { { key = "Z", label = m.z }, { key = "X", label = m.x }, { key = "C", label = m.c }, { key = "V", label = m.v }, { key = "F", label = m.f }, { key = "G", label = m.g } } end
	elseif slot == 3 then
		if profile.equippedWeapon == HarborGrappleConfig.id and profile.ownedGrapple then
			skills = { { key = "Z", label = HarborGrappleConfig.zMove.name }, { key = "X", label = HarborGrappleConfig.xMove.name } }
		else
			local w = WeaponsCatalog.getWeapon(profile.equippedWeapon)
			skills = { { key = "Z", label = w.zMoveName }, { key = "X", label = w.xMoveName } }
		end
	elseif slot == 4 and profile.activePathwayId then
		if DevArsenalConfig.isDeveloperPathway(profile.activePathwayId) then
			local m = DevArsenalConfig.GRAY_FOG_PATHWAY_DEF.moves
			skills = { { key = "Z", label = m.Z }, { key = "X", label = m.X }, { key = "C", label = m.C }, { key = "V", label = m.V }, { key = "F", label = m.F }, { key = "G", label = m.G } }
		else
			local path = PathwayRegistry.get(profile.activePathwayId)
			if path then
				local pMas = (profile.masteryArchive and profile.masteryArchive["pathway:" .. path.id]) or 1
				local u: any = PathwayRegistry.SEA1_SKILL_UNLOCKS
				local function lk(k: string, rn: string): string return if pMas < (u[k] or 1) then (rn .. " (M" .. tostring(u[k] or 1) .. ")") else rn end
				skills = {
					{ key = "Z", label = lk("Z", path.ranks[9].moves.Z) }, { key = "X", label = lk("X", path.ranks[9].moves.X) },
					{ key = "C", label = lk("C", path.ranks[8].moves.C) }, { key = "V", label = lk("V", path.ranks[8].moves.V) },
					{ key = "F", label = lk("F", path.ranks[7].moves.F) }, { key = "G", label = lk("G", path.ranks[7].moves.G) },
				}
			end
		end
	end

	if compact then
		mk("UIGridLayout", skillStackFrame, { CellSize = UDim2.fromOffset(60, 44), CellPadding = UDim2.fromOffset(4, 4), FillDirection = Enum.FillDirection.Horizontal, FillDirectionMaxCells = 3, HorizontalAlignment = Enum.HorizontalAlignment.Right, SortOrder = Enum.SortOrder.LayoutOrder })
	else
		mk("UIListLayout", skillStackFrame, { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder })
	end

	local latestState = ctx.getLatestState()
	local triData = if latestState then latestState.triTagResonance else nil
	local rimColor = if triData and triData.tier and triData.tier ~= "None" and triData.color then ctx.clampMatteInk(triData.color) else Color3.fromRGB(98, 112, 148)
	local rimThick = if triData and triData.tier and triData.tier ~= "None" then 1.7 else 1.4

	for idx, sk in ipairs(skills) do
		local displayText = if compact then string.format("[%s]\n%s", sk.key, string.sub(sk.label, 1, 8)) else string.format("[%s] %s", sk.key, sk.label)
		local btn = mk("TextButton", skillStackFrame, {
			Name = "SkillSlotBtn_" .. sk.key, LayoutOrder = idx, Size = if compact then UDim2.fromOffset(60, 44) else UDim2.new(1, 0, 0, 44),
			BackgroundTransparency = 0.14, ClipsDescendants = true, TextSize = if compact then 10 else 12,
			TextWrapped = true, TextTruncate = Enum.TextTruncate.AtEnd, TextStrokeTransparency = 1, Text = displayText, AutoButtonColor = false, ZIndex = 2,
		})
		ctx.styleCorner(btn, 6); ctx.styleStroke(btn, rimColor, rimThick); ctx.tag(btn, "TarosButton")

		local activeSlotItemId = if slot == 1 then (profile.activeCombatStyleId or "combat") elseif slot == 2 then (profile.activeHerbId or "none") elseif slot == 3 then (profile.equippedWeapon or "none") else (profile.activePathwayId or "none")
		local isGrappleSlot = (slot == 3 and profile.equippedWeapon == HarborGrappleConfig.id and profile.ownedGrapple)
		local skillUid = if isGrappleSlot then CooldownConfig.forGrapple(sk.key) else CooldownConfig.forSlotSkill(slot, activeSlotItemId, sk.key)
		CooldownHUDController.registerButton(skillUid, btn)
		table.insert(latestSkillDescriptors, { key = sk.key, name = sk.label, skillUid = skillUid, locked = (string.find(sk.label, "(M", 1, true) ~= nil) })

		local chargeFill = mk("Frame", btn, { Name = "ChargeFill", Size = UDim2.fromScale(0, 1), BackgroundColor3 = Color3.fromRGB(214, 172, 48), BackgroundTransparency = 0.62, BorderSizePixel = 0, ZIndex = 1 })
		ctx.styleCorner(chargeFill, 5)
		local holding, holdStart, chargeTween, activeInput = false, 0, nil :: Tween?, nil :: InputObject?
		local function cancelCharge()
			holding = false; activeInput = nil
			if chargeTween then chargeTween:Cancel(); chargeTween = nil end
			if chargeFill.Parent then chargeFill.Size = UDim2.fromScale(0, 1) end
		end
		btn.InputBegan:Connect(function(input: InputObject)
			if (input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch) or holding then return end
			if not CooldownHUDController.canAttemptUse(skillUid, if os.clock() < localStunUntil then localStunUntil else nil) then return end
			holding = true; activeInput = input; holdStart = os.clock()
			if not (isGrappleSlot and (sk.key == "Z" or sk.key == "X")) then Remotes.getEvent("CombatAction"):FireServer({ action = "SkillBegin", key = sk.key }) end
			chargeFill.Size = UDim2.fromScale(0, 1)
			local tw = TweenService:Create(chargeFill, TweenInfo.new(1.2, Enum.EasingStyle.Linear), { Size = UDim2.fromScale(1, 1) })
			chargeTween = tw; tw:Play()
		end)
		btn.InputEnded:Connect(function(input: InputObject)
			if holding and (input == activeInput or input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
				local elapsed = math.clamp(os.clock() - holdStart, 0, 1.2)
				cancelCharge()
				if isGrappleSlot and (sk.key == "Z" or sk.key == "X") then
					local gc = getSiblingController("GrappleController")
					if gc and type(gc.triggerMobile) == "function" then gc.triggerMobile(sk.key); return end
				end
				if os.clock() < localStunUntil then bufferedCounterKey = sk.key; HotbarAndBarsUI.refreshSkillStunVisuals() end
				Remotes.getEvent("CombatAction"):FireServer({ action = "Skill", key = sk.key, chargeDuration = elapsed })
			end
		end)
		btn.Destroying:Connect(cancelCharge)
		skillButtonsByKey[sk.key] = btn; skillBaseTextByKey[sk.key] = displayText
	end
	HotbarAndBarsUI.refreshSkillStunVisuals()
end

function HotbarAndBarsUI.applyResponsiveLayout(ctx: any)
	local compact = ctx.isCompactLayout()
	islandBanner.Position = if compact then UDim2.new(0.485, 0, 0, 2) else UDim2.new(0.5, 0, 0, 2)
	islandBanner.Size = if compact then UDim2.fromOffset(192, 18) else UDim2.fromOffset(332, 22)
	islandBanner.TextSize = if compact then 11 else 12
	clockBanner.Position = if compact then UDim2.new(0.485, 0, 0, 21) else UDim2.new(0.5, 0, 0, 25)
	clockBanner.Size = if compact then UDim2.fromOffset(192, 15) else UDim2.fromOffset(332, 16)
	bossFrame.Position = if compact then UDim2.new(0.485, 0, 0, 38) else UDim2.new(0.5, 0, 0, 44)
	bossFrame.Size = if compact then UDim2.new(0.34, 0, 0, 36) else UDim2.fromScale(0.56, 0.08)
	bossSizeLimit.MinSize = if compact then Vector2.new(180, 36) else Vector2.new(240, 38)
	bossSizeLimit.MaxSize = if compact then Vector2.new(192, 36) else Vector2.new(440, 46)

	leftCol.Position = if compact then UDim2.fromOffset(4, 2) else UDim2.fromOffset(14, 16)
	leftCol.Size = if compact then UDim2.fromOffset(170, 96) else UDim2.fromOffset(220, 500)
	currencyCard.Size = if compact then UDim2.fromOffset(108, 44) else UDim2.fromOffset(180, 66)
	veritsLabel.Position = if compact then UDim2.fromOffset(6, 2) else UDim2.fromOffset(8, 3); veritsLabel.Size = if compact then UDim2.new(1, -12, 0, 14) else UDim2.new(1, -16, 0, 18); veritsLabel.TextSize = if compact then 11 else 14
	tarotsLabel.Position = if compact then UDim2.fromOffset(6, 15) else UDim2.fromOffset(8, 21); tarotsLabel.Size = if compact then UDim2.new(1, -12, 0, 14) else UDim2.new(1, -16, 0, 17); tarotsLabel.TextSize = if compact then 10 else 13
	auraLabel.Position = if compact then UDim2.fromOffset(6, 29) else UDim2.fromOffset(8, 38); auraLabel.Size = if compact then UDim2.new(1, -12, 0, 13) else UDim2.new(1, -16, 0, 16); auraLabel.TextSize = if compact then 10 else 11
	menuToggleBtn.Position = if compact then UDim2.fromOffset(112, 0) else UDim2.fromOffset(0, 72); menuToggleBtn.Size = if compact then UDim2.fromOffset(58, 44) else UDim2.fromOffset(104, 44)
	if devArsenalBtn then devArsenalBtn.Position = if compact then UDim2.fromOffset(0, 48) else UDim2.fromOffset(110, 72); devArsenalBtn.Size = if compact then UDim2.fromOffset(46, 44) else UDim2.fromOffset(70, 44) end

	menuDrawer.AnchorPoint = if compact then Vector2.new(0.5, 0) else Vector2.new(0, 0)
	menuDrawer.Position = if compact then UDim2.new(0.5, 0, 0, 2) else UDim2.fromOffset(14, 138)
	menuDrawer.Size = if compact then UDim2.fromOffset(518, 96) else UDim2.fromOffset(220, 294)
	drawerPadding.PaddingLeft = UDim.new(0, 4); drawerPadding.PaddingRight = UDim.new(0, 4)
	drawerPadding.PaddingTop = UDim.new(0, if compact then 2 else 4); drawerPadding.PaddingBottom = UDim.new(0, if compact then 2 else 4)
	drawerGrid.CellSize = if compact then UDim2.fromOffset(82, 44) else UDim2.fromOffset(102, 44)
	drawerGrid.CellPadding = if compact then UDim2.fromOffset(3, 2) else UDim2.fromOffset(4, 4)
	drawerGrid.FillDirectionMaxCells = if compact then 6 else 2
	HotbarAndBarsUI.syncQuestCardVisibility(ctx)

	bottomCenter.Position = if compact then UDim2.new(0.44, 0, 1, -4) else UDim2.new(0.5, 0, 1, -8)
	bottomCenter.Size = if compact then UDim2.new(0.34, 0, 0, 82) else UDim2.new(0.52, 0, 0, 112)
	bcLimit.MinSize = if compact then Vector2.new(196, 82) else Vector2.new(340, 108); bcLimit.MaxSize = if compact then Vector2.new(290, 86) else Vector2.new(540, 120)
	statusStrip.Position = if compact then UDim2.new(0.5, 0, 0, -18) else UDim2.new(0.5, 30, 0, -19); statusStrip.Size = if compact then UDim2.new(1, 0, 0, 16) else UDim2.new(1, -60, 0, 16)
	barsArea.Position = if compact then UDim2.fromOffset(38, 0) else UDim2.fromOffset(60, 0); barsArea.Size = if compact then UDim2.new(1, -42, 0, 34) else UDim2.new(1, -60, 0, 40)
	local bPad, topH, botY = if compact then 2 else 3, if compact then 17 else 20, if compact then 19 else 23
	hpBgFrame.Position = UDim2.new(0, 0, 0, 0); hpBgFrame.Size = UDim2.new(0.5, -bPad, 0, topH)
	energyBgFrame.Position = UDim2.new(0.5, bPad, 0, 0); energyBgFrame.Size = UDim2.new(0.5, -bPad, 0, topH)
	xpBgFrame.Position = UDim2.new(0, 0, 0, botY); xpBgFrame.Size = UDim2.new(0.5, -bPad, 0, 13)
	masteryBgFrame.Position = UDim2.new(0.5, bPad, 0, botY); masteryBgFrame.Size = UDim2.new(0.5, -bPad, 0, 13)
	diamondBadge.Size = if compact then UDim2.fromOffset(22, 22) else UDim2.fromOffset(40, 40)
	diamondBadge.Position = if compact then UDim2.fromOffset(18, 16) else UDim2.fromOffset(26, 18)
	levelValueLabel.Position = diamondBadge.Position; levelValueLabel.Size = if compact then UDim2.fromOffset(30, 20) else UDim2.fromOffset(44, 28); levelValueLabel.TextSize = if compact then 12 else 16
	hotbarRow.Position = if compact then UDim2.fromOffset(0, 36) else UDim2.fromOffset(0, 48); hotbarRow.Size = if compact then UDim2.new(1, 0, 0, 44) else UDim2.new(1, 0, 0, 62)
	hbLayout.Padding = if compact then UDim.new(0, 4) else UDim.new(0, 6)
	for i = 1, 4 do if hotbarButtons[i] then hotbarButtons[i].Size = if compact then UDim2.new(0.25, -3, 1, 0) else UDim2.new(0.25, -4.5, 1, 0); hotbarButtons[i].TextSize = if compact then 10 else 11 end end

	rightTop.Position = if compact then UDim2.new(1, -4, 0, 2) else UDim2.new(1, -14, 0, 48); rightTop.Size = if compact then UDim2.fromOffset(192, 44) else UDim2.fromOffset(212, 144)
	busoPill.Position = UDim2.fromOffset(0, 0); busoPill.Size = if compact then UDim2.fromOffset(94, 44) else UDim2.fromOffset(212, 44)
	instinctPill.Position = if compact then UDim2.fromOffset(98, 0) else UDim2.fromOffset(0, 48); instinctPill.Size = if compact then UDim2.fromOffset(94, 44) else UDim2.fromOffset(142, 44)
	aimBtn.Visible = not compact
	if not compact then
		aimBtn.Position = UDim2.fromOffset(146, 48); aimBtn.Size = UDim2.fromOffset(66, 44)
		desktopBeastBtn.Position = UDim2.fromOffset(0, 96); desktopBeastBtn.Size = UDim2.fromOffset(212, 44)
		local s = ctx.getLatestState(); local activeFDef = if s and s.profile and s.profile.activeHerbId then SpiritHerbRegistry.get(s.profile.activeHerbId) else nil
		desktopBeastBtn.Visible = (activeFDef ~= nil and activeFDef.family == "Beast")
	else desktopBeastBtn.Visible = false end

	skillStackFrame.Visible = (not ctx.isNavalHelmSeated()) and (not (compact and ctx.isMenuDrawerOpen()))
	skillStackFrame.Position = if compact then UDim2.new(1, -4, 0, 50) else UDim2.new(1, -14, 0, 200)
	skillStackFrame.Size = if compact then UDim2.fromOffset(192, 92) else UDim2.fromOffset(212, 294)
	CooldownHUDController.updateLayout(compact)
	rightTop.Visible = not (compact and ctx.isMenuDrawerOpen())
	if ctx.getMobilePreviewOverride() == nil then mobileCluster.Visible = (not ctx.isGamepadHideMobile()) and ctx.isTouchPreferred() end
	controlsLegendLabel.Visible = not compact
	local st = ctx.getLatestState()
	if st and st.profile then HotbarAndBarsUI.rebuildContextualSkills(ctx, tonumber(st.activeHotbarSlot) or 1, st.profile) end
end

function HotbarAndBarsUI.updateState(ctx: any, state: any)
	local p = state.profile; local uiExtras = ctx.getUiExtras()
	if typeof(state.isAuthorizedDev) == "boolean" and devArsenalBtn then devArsenalBtn.Visible = state.isAuthorizedDev end
	veritsLabel.Text = "V| " .. tostring(p.verits); tarotsLabel.Text = "𝕋 " .. tostring(p.tarots) .. " Tarots"
	auraLabel.Text = "Aura " .. tostring(p.aura); levelValueLabel.Text = tostring(p.level)

	local hp, maxHp = tonumber(state.hp) or 100, math.max(1, tonumber(state.maxHp) or 100)
	local en, maxEn = tonumber(state.energy) or 100, math.max(1, tonumber(state.maxEnergy) or 100)
	local xpNext = math.max(1, tonumber(state.xpForNext) or 80); localEnergy = en
	hpFill.Size = UDim2.fromScale(math.clamp(hp / maxHp, 0, 1), 1); hpText.Text = string.format("Health %d / %d", hp, maxHp)
	energyFill.Size = UDim2.fromScale(math.clamp(en / maxEn, 0, 1), 1); energyText.Text = string.format("Energy %d / %d", en, maxEn)
	xpFill.Size = UDim2.fromScale(math.clamp(p.xp / xpNext, 0, 1), 1); xpText.Text = string.format("XP %d / %d", p.xp, xpNext)

	local slot = tonumber(state.activeHotbarSlot) or 1
	local mKey = if slot == 2 and p.activeHerbId then ("fruit:" .. p.activeHerbId) elseif slot == 3 then ("weapon:" .. p.equippedWeapon) elseif slot == 4 and p.activePathwayId then ("pathway:" .. p.activePathwayId) else "melee:combat"
	local mas = p.masteryArchive[mKey] or 1
	masteryFill.Size = UDim2.fromScale(math.clamp((mas % 50) / 50, 0.08, 1), 1); masteryText.Text = "Mastery Lv " .. tostring(mas)

	local slot3Name = if p.equippedWeapon == HarborGrappleConfig.id and p.ownedGrapple then "Harbor Grapple" else WeaponsCatalog.getWeapon(p.equippedWeapon).name
	local activeFDef = if p.activeHerbId then SpiritHerbRegistry.get(p.activeHerbId) else nil
	local herbName = if DevArsenalConfig.isDeveloperFruit(p.activeHerbId) then DevArsenalConfig.SHINMEI_FRUIT_DEF.name elseif activeFDef then activeFDef.name else "No Herb"
	local pathName = if DevArsenalConfig.isDeveloperPathway(p.activePathwayId) then "Sky Crown" elseif p.activePathwayId and PathwayRegistry.get(p.activePathwayId) then (PathwayRegistry.get(p.activePathwayId) :: any).name else "Mortal"
	local labels = { "[1] Melee", "[2] " .. herbName, "[3] " .. slot3Name, "[4] " .. pathName }
	for i = 1, 4 do
		local b = hotbarButtons[i]
		if b then
			b.Text = labels[i]
			if TarosStyleSheet then
				styleSetClass(b, if i == slot then "TarosStateSelected" else "TarosStateIdle", HOTBAR_CLASSES)
			else
				b.BackgroundColor3 = if i == slot then Color3.fromRGB(58, 48, 22) else Color3.fromRGB(18, 20, 30)
			end
			local st = b:FindFirstChildOfClass("UIStroke")
			if st then st.Color = if i == slot then Color3.fromRGB(214, 184, 72) else Color3.fromRGB(72, 78, 98); st.Thickness = if i == slot then 2.4 else 1.4 end
		end
	end

	local showFury = (activeFDef ~= nil and activeFDef.family == "Beast")
	local showElem = (activeFDef ~= nil and activeFDef.family == "Elemental")
	local postureVal, postureMax = tonumber(state.posture) or 0, math.max(1, tonumber(state.postureMax) or CombatConfig.HOLD_BLOCK_POSTURE_MAX or 100)
	local showPosture = (state.blocking == true) or (postureVal > 0.5)
	local stripAny = showFury or showElem or showPosture
	statusStrip.Visible = stripAny; furyBg.Visible = showFury; elementalBg.Visible = showElem; postureBg.Visible = showPosture
	if showFury then local fv, fmax = tonumber(state.furyMeter) or tonumber(state.fury) or 0, math.max(1, tonumber(state.furyMax) or 100); furyFill.Size = UDim2.fromScale(math.clamp(fv / fmax, 0, 1), 1); furyText.Text = string.format("FURY %d/%d", math.floor(fv + 0.5), math.floor(fmax + 0.5)) end
	if showElem then local lv, lmax = tonumber(state.elementalCharges) or tonumber(state.elementalBar) or 0, math.max(1, tonumber(state.elementalMax) or tonumber(state.elementalBarMax) or 1); elementalFill.Size = UDim2.fromScale(math.clamp(lv / lmax, 0, 1), 1); elementalText.Text = string.format("ELEM %d/%d", math.floor(lv + 0.5), math.floor(lmax + 0.5)) end
	if showPosture then postureFill.Size = UDim2.fromScale(math.clamp(postureVal / postureMax, 0, 1), 1); postureText.Text = string.format("POSTURE %d/%d", math.floor(postureVal + 0.5), math.floor(postureMax + 0.5)) end

	local badgeY = if stripAny then -21 else -4
	local triData = state.triTagResonance
	local triOn = (triData ~= nil and triData.tier ~= nil and triData.tier ~= "None" and triData.label ~= "")
	local dualOn, allyOn = triOn or (state.dualTagResonance == true), (state.selfDuoResonance == true)
	resonanceBadge.Visible = dualOn; selfDuoBadge.Visible = allyOn
	if triOn and triData then
		resonanceBadge.Text = triData.label
		if triData.color then
			if TarosStyleSheet then
				styleSetInk(resonanceBadge, ctx.clampMatteInk(triData.color))
			else
				resonanceBadge.TextColor3 = ctx.clampMatteInk(triData.color)
			end
			local rs = resonanceBadge:FindFirstChildOfClass("UIStroke")
			if rs then rs.Color = ctx.clampMatteInk(triData.color) end
		end
	elseif state.dualTagResonance == true then resonanceBadge.Text = "[DUAL-TAG RESONANCE +5%]" end
	if allyOn then
		local totPct, stacks = math.floor(((tonumber(state.duoTotalBonus) or 0.06) * 100) + 0.5), tonumber(state.duoRadiatedStacks) or 0
		selfDuoBadge.Text = if stacks > 0 then string.format("[ALLY DUO +%d%% (%dx)]", totPct, stacks) else string.format("[ALLY DUO +%d%%]", totPct)
	end
	resonanceBadge.Position = if dualOn and allyOn then UDim2.new(0.5, -108, 0, badgeY) else UDim2.new(0.5, 0, 0, badgeY)
	selfDuoBadge.Position = if dualOn and allyOn then UDim2.new(0.5, 108, 0, badgeY) else UDim2.new(0.5, 0, 0, badgeY)
	local sup = state.presenceSuppression; local supOn = (sup ~= nil and sup.active == true); suppressionBadge.Visible = supOn
	if supOn and sup then
		suppressionBadge.Text = string.format("[SUPPRESSED · -%d%% SPD / -%d%% POSTURE REGEN]", math.floor(((tonumber(sup.speedPenalty) or 0) * 100) + 0.5), math.floor(((tonumber(sup.postureRegenPenalty) or 0) * 100) + 0.5))
		suppressionBadge.Position = UDim2.new(0.5, 0, 0, if (dualOn or allyOn) then (badgeY - 19) else badgeY)
	end

	if typeof(state.bufferedCounterKey) == "string" and state.bufferedCounterKey ~= "" then HotbarAndBarsUI.setBufferedCounterState(state.bufferedCounterKey, tonumber(state.stunRemaining) or 1.75) end
	HotbarAndBarsUI.rebuildContextualSkills(ctx, slot, p)

	local compact = ctx.isCompactLayout()
	busoPill.Text = if compact then (if state.auraActive then "[J] Aura: ON" else "[J] Aura: OFF") else (if state.auraActive then "[J] Armoring Aura: ON" else "[J] Armoring Aura: OFF")
	if TarosStyleSheet then
		styleSetClass(busoPill, if state.auraActive then "TarosStateAura" else "TarosStatePillIdle", AURA_CLASSES)
	else
		busoPill.BackgroundColor3 = if state.auraActive then Color3.fromRGB(118, 42, 186) else Color3.fromRGB(26, 28, 40)
	end

	local maxDodges = math.clamp(math.floor(tonumber(state.maxForesightDodges or state.maxInstinctDodges) or 4), 1, 8)
	local curDodges = math.clamp(math.floor(tonumber(state.foresightDodges or state.instinctDodges) or 0), 0, maxDodges)
	local brokenUntil = tonumber(state.foresightBrokenUntil or state.instinctBrokenUntil) or 0
	local nowServer = if Workspace and type((Workspace :: any).GetServerTimeNow) == "function" then Workspace:GetServerTimeNow() else os.clock()
	local isBroken, breakRem = brokenUntil > nowServer, math.max(0, brokenUntil - nowServer)
	local iStroke = instinctPill:FindFirstChildOfClass("UIStroke")
	instinctPill.Text = if isBroken then string.format("[K] BREAK %.1fs", math.min(3.5, breakRem)) else string.format("[K] Foresight %d/%d", curDodges, maxDodges)
	if TarosStyleSheet then
		styleSetClass(instinctPill, if isBroken then "TarosStateBroken" elseif (state.foresightActive or state.instinctActive) then "TarosStateInstinct" else "TarosStatePillIdle", INSTINCT_CLASSES)
	else
		instinctPill.BackgroundColor3 = if isBroken then Color3.fromRGB(98, 30, 36) elseif (state.foresightActive or state.instinctActive) then Color3.fromRGB(32, 132, 186) else Color3.fromRGB(26, 28, 40)
	end
	if iStroke then iStroke.Color = if isBroken then Color3.fromRGB(214, 72, 76) else Color3.fromRGB(82, 194, 216) end
	if uiExtras.foresightBreakCrack then uiExtras.foresightBreakCrack.Visible = isBroken end
	for idx, pip in ipairs(uiExtras.foresightPips) do
		pip.Visible = idx <= maxDodges
		if TarosStyleSheet then
			styleSetClass(pip, if isBroken then "TarosPipBroken" elseif idx <= curDodges then "TarosPipReady" else "TarosPipEmpty", PIP_CLASSES)
		else
			pip.BackgroundColor3 = if isBroken then Color3.fromRGB(196, 58, 62) elseif idx <= curDodges then Color3.fromRGB(82, 204, 216) else Color3.fromRGB(48, 56, 72)
		end
	end
	if uiExtras.foresightRegenFill then
		local regenFrac = math.clamp(tonumber(state.foresightRegenProgress or state.instinctRegenProgress) or (if curDodges >= maxDodges then 1 else 0), 0, 1)
		if TarosStyleSheet then
			styleSetClass(uiExtras.foresightRegenFill, if isBroken then "TarosPipBroken" else "TarosPipReady", PIP_CLASSES)
		else
			uiExtras.foresightRegenFill.BackgroundColor3 = if isBroken then Color3.fromRGB(208, 68, 72) else Color3.fromRGB(82, 204, 216)
		end
		uiExtras.foresightRegenFill.Size = UDim2.fromScale(if isBroken then math.clamp(breakRem / 3.5, 0, 1) else regenFrac, 1)
	end

	if p.activeQuest then
		hasActiveQuest = true
		local qProg, qReq = tonumber(p.activeQuest.progress) or 0, math.max(1, tonumber(p.activeQuest.required) or 1)
		questText.Text = string.format("%s (%d / %d)", p.activeQuest.title or p.activeQuest.targetName or "Quest", qProg, qReq)
		questProgFill.Size = UDim2.fromScale(math.clamp(qProg / qReq, 0, 1), 1)
	else hasActiveQuest = false; questProgFill.Size = UDim2.fromScale(0, 1) end

	local nowPotionReady = (state.potionReady == true); potionReadyBadge.Visible = nowPotionReady
	if nowPotionReady and not uiExtras.prevPotionReady then uiExtras.uiBurst.playPotionReadyPulse(potionReadyBadge) end
	uiExtras.prevPotionReady = nowPotionReady
	local curRankNum = tonumber(p.pathwayRank)
	if curRankNum ~= nil then
		if uiExtras.prevPathwayRank ~= nil and curRankNum < uiExtras.prevPathwayRank and islandBanner then uiExtras.uiBurst.playRankUpReveal(islandBanner) end
		uiExtras.prevPathwayRank = curRankNum
	end
	HotbarAndBarsUI.syncQuestCardVisibility(ctx)

	local isBeast = (activeFDef ~= nil and activeFDef.family == "Beast")
	local srvForm = if typeof(state.beastForm) == "string" then state.beastForm elseif state.beastTransformed == true then "Hybrid" else "Base"
	local bCol = if srvForm == "FullBeast" then Color3.fromRGB(204, 56, 36) elseif srvForm == "Hybrid" then Color3.fromRGB(214, 138, 42) else Color3.fromRGB(142, 74, 38)
	if mobileBeastBtn then
		mobileBeastBtn.Visible = isBeast
		if isBeast then
			mobileBeastBtn.Text = if srvForm == "FullBeast" then "BEAST\nFULL" elseif srvForm == "Hybrid" then "BEAST\nHYBRID" else "BEAST\nBASE"
			if TarosStyleSheet then
				styleSetFill(mobileBeastBtn, bCol)
			else
				mobileBeastBtn.BackgroundColor3 = bCol
			end
		end
	end
	if desktopBeastBtn then
		desktopBeastBtn.Visible = (not compact) and isBeast
		if isBeast then
			desktopBeastBtn.Text = if srvForm == "FullBeast" then "[Y] BEAST: BEAST" elseif srvForm == "Hybrid" then "[Y] BEAST: HYBRID" else "[Y] BEAST: BASE"
			if TarosStyleSheet then
				styleSetFill(desktopBeastBtn, bCol)
			else
				desktopBeastBtn.BackgroundColor3 = bCol
			end
		end
	end
end

function HotbarAndBarsUI.build(ctx: any, screenGui: ScreenGui)
	local player = Players.LocalPlayer; local uiExtras = ctx.getUiExtras()
	islandBanner = mk("TextLabel", screenGui, { Name = "IslandBanner", AnchorPoint = Vector2.new(0.5, 0), Size = UDim2.fromOffset(332, 22), Position = UDim2.new(0.5, 0, 0, 2), BackgroundTransparency = 0.16, TextSize = 12, TextTruncate = Enum.TextTruncate.AtEnd, TextStrokeTransparency = 1, Text = "#1 North Docks" })
	ctx.styleCorner(islandBanner, 6); ctx.styleStroke(islandBanner, Color3.fromRGB(56, 62, 82), 1.0); ctx.tag(islandBanner, "TarosCard"); ctx.tag(islandBanner, "TarosTitle")
	clockBanner = mk("TextLabel", screenGui, { Name = "ClockBanner", AnchorPoint = Vector2.new(0.5, 0), Size = UDim2.fromOffset(332, 16), Position = UDim2.new(0.5, 0, 0, 25), BackgroundTransparency = 0.36, TextSize = 10, TextTruncate = Enum.TextTruncate.AtEnd, TextStrokeTransparency = 1, Text = "Day 0/20 (Daylight) | First Sea" })
	ctx.styleCorner(clockBanner, 4); ctx.tag(clockBanner, "TarosCard"); ctx.tag(clockBanner, "TarosCaption")

	bossFrame = mk("Frame", screenGui, { Name = "BossFrame", AnchorPoint = Vector2.new(0.5, 0), Size = UDim2.fromScale(0.56, 0.08), Position = UDim2.new(0.5, 0, 0, 44), Visible = false })
	ctx.styleCorner(bossFrame, 8); ctx.styleStroke(bossFrame, Color3.fromRGB(214, 162, 52), 1.5); ctx.tag(bossFrame, "TarosPanel")
	bossSizeLimit = mk("UISizeConstraint", bossFrame, { MinSize = Vector2.new(240, 38), MaxSize = Vector2.new(440, 46) })
	bossTitle = mk("TextLabel", bossFrame, { Size = UDim2.new(1, -12, 0, 16), Position = UDim2.fromOffset(6, 2), BackgroundTransparency = 1, TextSize = 11, TextTruncate = Enum.TextTruncate.AtEnd, TextStrokeTransparency = 1, Text = "BOSS" }); ctx.tag(bossTitle, "TarosTitle")
	bossHpFill, bossHpText = makeBar(ctx, bossFrame, UDim2.fromOffset(8, 19), UDim2.new(1, -16, 0, 15), "", Color3.fromRGB(208, 48, 58), "100 / 100")

	toastLabel = mk("TextLabel", screenGui, { Name = "ToastLabel", AnchorPoint = Vector2.new(0.5, 0), Size = UDim2.fromScale(0.68, 0.05), Position = UDim2.new(0.5, 0, 0, 94), BackgroundTransparency = 0.16, TextSize = 12, TextStrokeTransparency = 1, TextWrapped = true, Visible = false })
	ctx.styleCorner(toastLabel, 6); ctx.styleStroke(toastLabel, Color3.fromRGB(64, 72, 96), 1.2); ctx.tag(toastLabel, "TarosPanelAlt"); ctx.tag(toastLabel, "TarosBody")
	mk("UISizeConstraint", toastLabel, { MinSize = Vector2.new(240, 26), MaxSize = Vector2.new(500, 34) })

	tradeInviteBanner = mk("Frame", screenGui, { Name = "TradeInviteBanner", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 94), Size = UDim2.fromOffset(330, 52), Visible = false, ZIndex = 12 })
	ctx.styleCorner(tradeInviteBanner, 7); ctx.styleStroke(tradeInviteBanner, Color3.fromRGB(82, 206, 216), 1.6); ctx.tag(tradeInviteBanner, "TarosPanelAlt")
	tradeInviteLabel = mk("TextLabel", tradeInviteBanner, { Position = UDim2.fromOffset(10, 0), Size = UDim2.new(1, -172, 1, 0), BackgroundTransparency = 1, TextXAlignment = Enum.TextXAlignment.Left, TextSize = 11, TextStrokeTransparency = 1, TextTruncate = Enum.TextTruncate.AtEnd, Text = "Trade Invite", ZIndex = 13 }); ctx.tag(tradeInviteLabel, "TarosBody")
	local bAcc = mk("TextButton", tradeInviteBanner, { Position = UDim2.new(1, -160, 0.5, -22), Size = UDim2.fromOffset(76, 44), TextSize = 11, TextStrokeTransparency = 1, Text = "ACCEPT", ZIndex = 13 }); ctx.styleCorner(bAcc, 5); ctx.styleStroke(bAcc, Color3.fromRGB(24, 30, 40), 1.0); ctx.tag(bAcc, "TarosButtonPrimary"); bAcc.MouseButton1Click:Connect(function() ctx.acceptBannerTrade() end)
	local bDec = mk("TextButton", tradeInviteBanner, { Position = UDim2.new(1, -80, 0.5, -22), Size = UDim2.fromOffset(76, 44), TextSize = 11, TextStrokeTransparency = 1, Text = "DECLINE", ZIndex = 13 }); ctx.styleCorner(bDec, 5); ctx.styleStroke(bDec, Color3.fromRGB(24, 30, 40), 1.0); ctx.tag(bDec, "TarosButtonDanger"); bDec.MouseButton1Click:Connect(function() ctx.declineBannerTrade() end)

	crosshairFrame = mk("Frame", screenGui, { Name = "CrosshairReticle", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(22, 22), BackgroundTransparency = 1, Visible = false })
	ctx.styleCorner(crosshairFrame, 11); ctx.styleStroke(crosshairFrame, Color3.fromRGB(68, 214, 118), 2.5)

	leftCol = mk("Frame", screenGui, { Name = "LeftCol", Position = UDim2.fromOffset(4, 2), Size = UDim2.fromOffset(170, 96), BackgroundTransparency = 1 })
	currencyCard = mk("Frame", leftCol, { Name = "CurrencyCard", Size = UDim2.fromOffset(108, 44), BackgroundTransparency = 0.16 }); ctx.styleCorner(currencyCard, 6); ctx.styleStroke(currencyCard, Color3.fromRGB(64, 72, 96), 1.2); ctx.tag(currencyCard, "TarosCard")
	local function mkCurr(pos: UDim2, sz: UDim2, col: Color3, txt: string, ts: number): TextLabel
		local l = mk("TextLabel", currencyCard, { Position = pos, Size = sz, BackgroundTransparency = 1, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, TextSize = ts, TextStrokeTransparency = 1, Text = txt })
		ctx.tag(l, "TarosBody")
		if TarosStyleSheet then
			styleSetInk(l, col)
		else
			l.TextColor3 = col
		end
		return l
	end
	veritsLabel = mkCurr(UDim2.fromOffset(6, 2), UDim2.new(1, -12, 0, 14), Color3.fromRGB(82, 212, 112), "V| 250", 11)
	tarotsLabel = mkCurr(UDim2.fromOffset(6, 15), UDim2.new(1, -12, 0, 14), Color3.fromRGB(192, 146, 216), "𝕋 0 Tarots", 10)
	auraLabel = mkCurr(UDim2.fromOffset(6, 29), UDim2.new(1, -12, 0, 13), Color3.fromRGB(214, 186, 98), "Aura 0", 10)

	menuToggleBtn = mk("TextButton", leftCol, { Name = "MenuToggleBtn", Position = UDim2.fromOffset(112, 0), Size = UDim2.fromOffset(58, 44), TextSize = 12, TextStrokeTransparency = 1, Text = "Menu" })
	ctx.styleCorner(menuToggleBtn, 5); ctx.styleStroke(menuToggleBtn, Color3.fromRGB(16, 16, 20), 1.5); ctx.tag(menuToggleBtn, "TarosButtonPrimary")
	menuToggleBtn.MouseButton1Click:Connect(function() ctx.toggleMenuDrawer() end)

	menuDrawer = mk("Frame", screenGui, { Name = "MenuDrawer", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 2), Size = UDim2.fromOffset(518, 96), BackgroundTransparency = 0.06, Visible = false, ZIndex = 15 })
	ctx.styleCorner(menuDrawer, 8); ctx.styleStroke(menuDrawer, Color3.fromRGB(208, 174, 62), 1.5); ctx.tag(menuDrawer, "TarosPanel")
	drawerPadding = mk("UIPadding", menuDrawer, { PaddingLeft = UDim.new(0, 4), PaddingRight = UDim.new(0, 4), PaddingTop = UDim.new(0, 2), PaddingBottom = UDim.new(0, 2) })
	drawerGrid = mk("UIGridLayout", menuDrawer, { CellSize = UDim2.fromOffset(82, 44), CellPadding = UDim2.fromOffset(3, 2), FillDirection = Enum.FillDirection.Horizontal, FillDirectionMaxCells = 6, SortOrder = Enum.SortOrder.LayoutOrder })
	for idx, item in ipairs({
		{ label = "Stats (9/Lv)", key = "Stats" }, { label = "Items / Bag", key = "Items" }, { label = "Pathway", key = "Pathways" },
		{ label = "Titles", key = "Titles" }, { label = "Powers/Daily", key = "Powers" }, { label = "Allies", key = "Allies" },
		{ label = "Order/Bounty", key = "SecretOrder" }, { label = "Codex", key = "Codex" }, { label = "Codes", key = "Codes" },
		{ label = "JourneyMap", key = "JourneyMap" }, { label = "Settings", key = "Settings" },
	}) do
		local b = mk("TextButton", menuDrawer, { Name = "DrawerItem_" .. item.key, LayoutOrder = idx, TextSize = 11, TextWrapped = true, TextStrokeTransparency = 1, Text = item.label, ZIndex = 16 })
		ctx.styleCorner(b, 5); ctx.styleStroke(b, Color3.fromRGB(214, 174, 52), 1.3); ctx.tag(b, "TarosButton")
		b.MouseButton1Click:Connect(function() if ctx.isCompactLayout() then ctx.setMenuDrawerOpen(false) end; ctx.openModal(item.key) end)
	end
	local closeDrawerBtn = mk("TextButton", menuDrawer, { Name = "DrawerCloseBtn", LayoutOrder = 12, TextSize = 11, TextWrapped = true, TextStrokeTransparency = 1, Text = "CLOSE [X]", ZIndex = 16 })
	ctx.styleCorner(closeDrawerBtn, 5); ctx.styleStroke(closeDrawerBtn, Color3.fromRGB(196, 86, 94), 1.3); ctx.tag(closeDrawerBtn, "TarosButtonDanger")
	closeDrawerBtn.MouseButton1Click:Connect(function() ctx.setMenuDrawerOpen(false) end)

	devArsenalBtn = mk("TextButton", leftCol, { Name = "DevArsenalBtn", Position = UDim2.fromOffset(0, 48), Size = UDim2.fromOffset(46, 44), TextSize = 10, TextStrokeTransparency = 1, Text = "[DEV]", Visible = ctx.isAuthDev() })
	ctx.styleCorner(devArsenalBtn, 5); ctx.styleStroke(devArsenalBtn, Color3.fromRGB(217, 206, 174), 1.3); ctx.tag(devArsenalBtn, "TarosButton")
	devArsenalBtn.MouseButton1Click:Connect(function() if ctx.isAuthDev() then ctx.openModal("DevArsenal") end end)

	questCard = mk("Frame", leftCol, { Name = "QuestCard", Position = UDim2.fromOffset(0, 48), Size = UDim2.fromOffset(170, 48), BackgroundTransparency = 0.14, Visible = false })
	ctx.styleCorner(questCard, 6); ctx.styleStroke(questCard, Color3.fromRGB(214, 174, 48), 1.4); ctx.tag(questCard, "TarosCard")
	questText = mk("TextLabel", questCard, { Position = UDim2.fromOffset(6, 3), Size = UDim2.new(1, -54, 1, -12), BackgroundTransparency = 1, TextWrapped = true, TextTruncate = Enum.TextTruncate.AtEnd, TextXAlignment = Enum.TextXAlignment.Left, TextSize = 10, TextStrokeTransparency = 1, Text = "" }); ctx.tag(questText, "TarosTitle")
	local qBg = mk("Frame", questCard, { Position = UDim2.new(0, 6, 1, -7), Size = UDim2.new(1, -54, 0, 4), BorderSizePixel = 0 }); ctx.styleCorner(qBg, 2); ctx.tag(qBg, "TarosPanelAlt")
	questProgFill = mk("Frame", qBg, { Size = UDim2.fromScale(0, 1), BorderSizePixel = 0 }); ctx.styleCorner(questProgFill, 2); ctx.tag(questProgFill, "BarMastery")
	local ab = mk("TextButton", questCard, { Name = "QuestAbandonBtn", Position = UDim2.new(1, -46, 0.5, -22), Size = UDim2.fromOffset(44, 44), TextSize = 12, TextStrokeTransparency = 1, Text = "X" }); ctx.styleCorner(ab, 5); ctx.styleStroke(ab, Color3.fromRGB(204, 86, 94), 1.0); ctx.tag(ab, "TarosButtonDanger"); ab.MouseButton1Click:Connect(function() Remotes.getEvent("QuestAction"):FireServer({ action = "Abandon" }) end)
	questRepeatBtn = mk("TextButton", leftCol, { Name = "QuestRepeatBtn", Position = UDim2.fromOffset(0, 48), Size = UDim2.fromOffset(170, 44), TextSize = 11, TextWrapped = true, TextStrokeTransparency = 1, Text = "[REPEAT QUEST]", Visible = false }); ctx.styleCorner(questRepeatBtn, 6); ctx.styleStroke(questRepeatBtn, Color3.fromRGB(112, 212, 152), 1.4); ctx.tag(questRepeatBtn, "TarosButtonPrimary"); questRepeatBtn.MouseButton1Click:Connect(function() ctx.triggerRepeatQuest() end)

	bottomCenter = mk("Frame", screenGui, { Name = "BottomCenter", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.44, 0, 1, -4), Size = UDim2.new(0.34, 0, 0, 82), BackgroundTransparency = 1 })
	bcLimit = mk("UISizeConstraint", bottomCenter, { MinSize = Vector2.new(196, 82), MaxSize = Vector2.new(290, 86) })
	statusStrip = mk("Frame", bottomCenter, { Name = "StatusStrip", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, -18), Size = UDim2.new(1, 0, 0, 16), BackgroundTransparency = 1, Visible = false })
	mk("UIListLayout", statusStrip, { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, Padding = UDim.new(0, 6) })
	local function mkMicro(col: Color3, txt: string): (Frame, Frame, TextLabel)
		local bg = mk("Frame", statusStrip, { Size = UDim2.new(0.32, 0, 1, 0), BorderSizePixel = 0, Visible = false }); ctx.styleCorner(bg, 4); ctx.styleStroke(bg, Color3.fromRGB(54, 60, 78), 1.0); ctx.tag(bg, "TarosPanelAlt")
		local fill = mk("Frame", bg, { Size = UDim2.fromScale(0, 1), BackgroundColor3 = ctx.clampMatteInk(col), BorderSizePixel = 0 }); ctx.styleCorner(fill, 3)
		local lbl = mk("TextLabel", bg, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, TextSize = 10, TextTruncate = Enum.TextTruncate.AtEnd, TextStrokeTransparency = 1, Text = txt }); ctx.tag(lbl, "TarosBody")
		return bg, fill, lbl
	end
	furyBg, furyFill, furyText = mkMicro(Color3.fromRGB(214, 128, 36), "FURY 0/100")
	elementalBg, elementalFill, elementalText = mkMicro(Color3.fromRGB(56, 196, 216), "ELEM 0/0")
	postureBg, postureFill, postureText = mkMicro(Color3.fromRGB(208, 72, 72), "POSTURE 0/100")
	local function mkBadge(name: string, sz: UDim2, pos: UDim2, bg: Color3, col: Color3, st: Color3, txt: string): TextLabel
		local b = mk("TextLabel", bottomCenter, { Name = name, AnchorPoint = Vector2.new(0.5, 1), Position = pos, Size = sz, BackgroundColor3 = bg, TextSize = 10, TextStrokeTransparency = 1, Text = txt, Visible = false })
		ctx.styleCorner(b, 4); ctx.styleStroke(b, st, 1.0); ctx.tag(b, "TarosBody")
		if TarosStyleSheet then
			styleSetInk(b, col)
		else
			b.TextColor3 = col
		end
		return b
	end
	resonanceBadge = mkBadge("ResonanceBadge", UDim2.fromOffset(204, 17), UDim2.new(0.5, 0, 0, -4), Color3.fromRGB(16, 44, 48), Color3.fromRGB(72, 212, 198), Color3.fromRGB(72, 198, 186), "[DUAL-TAG RESONANCE +5%]")
	selfDuoBadge = mkBadge("SelfDuoBadge", UDim2.fromOffset(204, 17), UDim2.new(0.5, 0, 0, -4), Color3.fromRGB(18, 42, 32), Color3.fromRGB(82, 212, 138), Color3.fromRGB(82, 212, 138), "[ALLY DUO +6%]")
	suppressionBadge = mkBadge("SuppressionBadge", UDim2.fromOffset(296, 17), UDim2.new(0.5, 0, 0, -23), Color3.fromRGB(48, 22, 34), Color3.fromRGB(214, 148, 168), Color3.fromRGB(198, 72, 108), "[SUPPRESSED]")

	barsArea = mk("Frame", bottomCenter, { Name = "BarsArea", Position = UDim2.fromOffset(38, 0), Size = UDim2.new(1, -42, 0, 34), BackgroundTransparency = 1 })
	hpFill, hpText = makeBar(ctx, barsArea, UDim2.new(0, 0, 0, 0), UDim2.new(0.5, -2, 0, 17), "BarHealth", Color3.fromRGB(48, 204, 62), "Health 100 / 100")
	energyFill, energyText = makeBar(ctx, barsArea, UDim2.new(0.5, 2, 0, 0), UDim2.new(0.5, -2, 0, 17), "BarEnergy", Color3.fromRGB(28, 178, 214), "Energy 100 / 100")
	xpFill, xpText = makeBar(ctx, barsArea, UDim2.new(0, 0, 0, 19), UDim2.new(0.5, -2, 0, 13), "BarExp", Color3.fromRGB(156, 72, 214), "XP 0 / 80")
	masteryFill, masteryText = makeBar(ctx, barsArea, UDim2.new(0.5, 2, 0, 19), UDim2.new(0.5, -2, 0, 13), "BarMastery", Color3.fromRGB(214, 172, 48), "Mastery Lv 1")
	hpBgFrame = hpFill.Parent :: Frame; energyBgFrame = energyFill.Parent :: Frame; xpBgFrame = xpFill.Parent :: Frame; masteryBgFrame = masteryFill.Parent :: Frame

	diamondBadge = mk("Frame", bottomCenter, { Name = "LevelDiamondBadge", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(18, 16), Size = UDim2.fromOffset(22, 22), Rotation = 45, ZIndex = 4 })
	ctx.styleStroke(diamondBadge, Color3.fromRGB(14, 16, 24), 2.2); ctx.tag(diamondBadge, "TarosPanelAlt")
	levelValueLabel = mk("TextLabel", bottomCenter, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(18, 16), Size = UDim2.fromOffset(30, 20), BackgroundTransparency = 1, TextSize = 12, TextStrokeTransparency = 1, Text = "1", ZIndex = 5 }); ctx.tag(levelValueLabel, "TarosTitle")

	hotbarRow = mk("Frame", bottomCenter, { Name = "HotbarRow", Position = UDim2.fromOffset(0, 36), Size = UDim2.new(1, 0, 0, 44), BackgroundTransparency = 1 })
	hbLayout = mk("UIListLayout", hotbarRow, { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 4) }); hotbarButtons = {}
	for i = 1, 4 do
		local b = mk("TextButton", hotbarRow, { Name = "HotbarSlot_" .. tostring(i), Size = UDim2.new(0.25, -3, 1, 0), TextWrapped = true, TextTruncate = Enum.TextTruncate.AtEnd, TextSize = 10, TextStrokeTransparency = 1, Text = "[" .. tostring(i) .. "]" })
		ctx.styleCorner(b, 7); ctx.styleStroke(b, Color3.fromRGB(72, 78, 98), 1.5); ctx.tag(b, "TarosButton")
		b.MouseButton1Click:Connect(function() Remotes.getEvent("CombatAction"):FireServer({ action = "SelectHotbar", slot = i }) end)
		if i == 4 then
			potionReadyBadge = mk("TextLabel", b, { Name = "PotionReadyBadge", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0, -2), Size = UDim2.new(1, 4, 0, 16), BackgroundColor3 = Color3.fromRGB(36, 118, 92), TextSize = 10, TextStrokeTransparency = 1, Text = "POTION READY!", Visible = false, ZIndex = 6 })
			ctx.styleCorner(potionReadyBadge, 4); ctx.styleStroke(potionReadyBadge, Color3.fromRGB(118, 212, 176), 1.0); ctx.tag(potionReadyBadge, "TarosBody")
		end
		hotbarButtons[i] = b
	end
	controlsLegendLabel = mk("TextLabel", screenGui, { Name = "ControlsLegendLabel", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 14, 1, -8), Size = UDim2.fromOffset(396, 22), BackgroundTransparency = 0.28, TextSize = 10, TextStrokeTransparency = 1, Text = "[B] BLOCK · [R] PARRY · [Q] DASH · [Z-G] SKILLS · [Y] BEAST · [U] RACE (SEA 2+)", Visible = false })
	ctx.styleCorner(controlsLegendLabel, 5); ctx.styleStroke(controlsLegendLabel, Color3.fromRGB(56, 62, 82), 1.0); ctx.tag(controlsLegendLabel, "TarosCard"); ctx.tag(controlsLegendLabel, "TarosCaption")

	rightTop = mk("Frame", screenGui, { Name = "RightTop", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -4, 0, 2), Size = UDim2.fromOffset(192, 44), BackgroundTransparency = 1 })
	busoPill = mk("TextButton", rightTop, { Name = "AuraPill", Size = UDim2.fromOffset(94, 44), TextSize = 10, TextWrapped = true, TextStrokeTransparency = 1, Text = "[J] Aura: OFF" })
	ctx.styleCorner(busoPill, 10); ctx.styleStroke(busoPill, Color3.fromRGB(168, 92, 214), 1.4); ctx.tag(busoPill, "TarosButton")
	busoPill.MouseButton1Click:Connect(function() Remotes.getEvent("CombatAction"):FireServer({ action = "ToggleAura" }) end)

	instinctPill = mk("TextButton", rightTop, { Name = "ForesightPill", Position = UDim2.fromOffset(98, 0), Size = UDim2.fromOffset(94, 44), TextSize = 10, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, TextStrokeTransparency = 1, Text = "[K] Foresight 4/4" })
	ctx.styleCorner(instinctPill, 10); ctx.styleStroke(instinctPill, Color3.fromRGB(82, 194, 216), 1.4); ctx.tag(instinctPill, "TarosButton")
	instinctPill.MouseButton1Click:Connect(function() Remotes.getEvent("CombatAction"):FireServer({ action = "ToggleInstinct" }) end)
	mk("UIPadding", instinctPill, { PaddingTop = UDim.new(0, 5) })
	local pipContainer = mk("Frame", instinctPill, { Name = "ForesightPips", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -8), Size = UDim2.new(1, -12, 0, 6), BackgroundTransparency = 1, Active = false })
	mk("UIListLayout", pipContainer, { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, Padding = UDim.new(0, 2) })
	uiExtras.foresightPipFrame = pipContainer; table.clear(uiExtras.foresightPips)
	for i = 1, 8 do
		local pip = mk("Frame", pipContainer, { Name = "Pip_" .. tostring(i), Size = UDim2.fromOffset(7, 5), BackgroundColor3 = Color3.fromRGB(82, 204, 216), BorderSizePixel = 0, Active = false, Visible = i <= 4 })
		ctx.styleCorner(pip, 2); table.insert(uiExtras.foresightPips, pip)
	end
	local regenTrack = mk("Frame", instinctPill, { Name = "ForesightRegenTrack", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -3), Size = UDim2.new(1, -14, 0, 3), BackgroundColor3 = Color3.fromRGB(20, 24, 34), BorderSizePixel = 0, Active = false }); ctx.styleCorner(regenTrack, 2)
	local rFill = mk("Frame", regenTrack, { Name = "Fill", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(82, 204, 216), BorderSizePixel = 0, Active = false }); ctx.styleCorner(rFill, 2); uiExtras.foresightRegenFill = rFill
	uiExtras.foresightBreakCrack = mk("Frame", instinctPill, { Name = "ForesightBreakCrack", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(0.86, 0, 0, 2), Rotation = -18, BackgroundColor3 = Color3.fromRGB(214, 72, 76), BorderSizePixel = 0, Visible = false, Active = false, ZIndex = instinctPill.ZIndex + 2 })

	aimBtn = mk("TextButton", rightTop, { Name = "AimBtn", Position = UDim2.fromOffset(146, 48), Size = UDim2.fromOffset(66, 44), TextSize = 11, TextStrokeTransparency = 1, Text = "AIM" })
	ctx.styleCorner(aimBtn, 10); ctx.styleStroke(aimBtn, Color3.fromRGB(68, 212, 118), 1.4); ctx.tag(aimBtn, "TarosBody")
	if TarosStyleSheet then
		styleSetClass(aimBtn, "TarosStateIdleGreen", AIM_CLASSES)
		styleSetInk(aimBtn, Color3.fromRGB(98, 214, 138))
	else
		aimBtn.BackgroundColor3 = Color3.fromRGB(28, 48, 34)
		aimBtn.TextColor3 = Color3.fromRGB(98, 214, 138)
	end
	aimBtn.MouseButton1Click:Connect(HotbarAndBarsUI.toggleCrosshair)
	desktopBeastBtn = mk("TextButton", rightTop, { Name = "DesktopBeastFormBtn", Position = UDim2.fromOffset(0, 96), Size = UDim2.fromOffset(212, 44), BackgroundColor3 = Color3.fromRGB(142, 74, 38), TextSize = 11, TextStrokeTransparency = 1, Text = "[Y] BEAST: BASE", Visible = false })
	ctx.styleCorner(desktopBeastBtn, 10); ctx.styleStroke(desktopBeastBtn, Color3.fromRGB(214, 168, 78), 1.4); ctx.tag(desktopBeastBtn, "TarosBody"); desktopBeastBtn.MouseButton1Click:Connect(function() Remotes.getEvent("FeatureAction"):FireServer({ action = "ToggleBeastForm" }) end)
	skillStackFrame = mk("Frame", screenGui, { Name = "SkillStackFrame", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -4, 0, 50), Size = UDim2.fromOffset(192, 92), BackgroundTransparency = 1 })

	mobileCluster = mk("Frame", screenGui, { Name = "MobileCluster", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -4, 1, -4), Size = UDim2.fromOffset(192, 96), BackgroundTransparency = 1, Visible = ctx.isTouchPreferred() })
	local function mkCircle(name: string, txt: string, x: number, y: number, col: Color3): TextButton
		local b = mk("TextButton", mobileCluster, { Name = name, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(44, 44), BackgroundColor3 = ctx.clampMatteInk(col), TextSize = 10, TextWrapped = true, TextStrokeTransparency = 1, Text = txt })
		ctx.styleCorner(b, 22); ctx.styleStroke(b, Color3.fromRGB(16, 16, 24), 2); ctx.tag(b, "TarosBody"); return b
	end
	mkCircle("MobileJumpAirBtn", "JUMP\nAIR", 146, 50, Color3.fromRGB(58, 152, 198)).InputBegan:Connect(function(input: InputObject)
		if input.UserInputType ~= Enum.UserInputType.Touch and input.UserInputType ~= Enum.UserInputType.MouseButton1 then return end
		local ch = player.Character; local hum = if ch then ch:FindFirstChildOfClass("Humanoid") else nil; local hrp = if ch then ch:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		if not hum or not hrp or hum.Health <= 0 then return end
		local st = hum:GetState()
		if st == Enum.HumanoidStateType.Freefall or st == Enum.HumanoidStateType.Jumping then
			if player:GetAttribute("AirJumpUnlocked") ~= true then return end
			local now, cost = os.clock(), CombatConfig.AIR_STEP_ENERGY_COST or 8
			if mobileAirJumpsUsed < MAX_MOBILE_AIR_JUMPS and (now - mobileLastAirJump) > 0.22 and localEnergy >= cost then
				mobileAirJumpsUsed += 1; mobileLastAirJump = now; localEnergy = math.max(0, localEnergy - cost)
				Remotes.getEvent("CombatAction"):FireServer({ action = "AirStep" })
				hrp.AssemblyLinearVelocity = Vector3.new(hrp.AssemblyLinearVelocity.X, 54, hrp.AssemblyLinearVelocity.Z); hum:ChangeState(Enum.HumanoidStateType.Jumping)
				local vfx = getSiblingController("VfxController"); if vfx and type(vfx.playFoley) == "function" then vfx.playFoley("AirStepPop") end
				spawnMobileAirStepRing(hrp.Position)
			end
		else hum.Jump = true end
	end)
	mkCircle("MobileParryBtn", "PARRY\n[R]", 50, 50, Color3.fromRGB(214, 172, 48)).MouseButton1Click:Connect(function() Remotes.getEvent("CombatAction"):FireServer({ action = "Parry" }) end)
	mkCircle("MobileDashBtn", "DASH\n[Q]", 2, 50, Color3.fromRGB(48, 148, 214)).MouseButton1Click:Connect(function()
		local now = os.clock(); if now - mobileLastDodge < CombatConfig.DODGE_COOLDOWN_SEC then return end
		local ch = player.Character; local hum = ch and ch:FindFirstChildOfClass("Humanoid"); local hrp = if ch then ch:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		if not hum or not hrp or hum.Health <= 0 then return end
		mobileLastDodge = now; Remotes.getEvent("CombatAction"):FireServer({ action = "Dodge" })
		local dir = if hum.MoveDirection.Magnitude < 0.1 then hrp.CFrame.LookVector else hum.MoveDirection
		local flat = Vector3.new(dir.X, 0, dir.Z); local flatDir = if flat.Magnitude > 0.001 then flat.Unit else Vector3.new(0, 0, -1)
		local att = mk("Attachment", hrp, {})
		local lv = mk("LinearVelocity", hrp, { Attachment0 = att, MaxForce = 50000, VelocityConstraintMode = Enum.VelocityConstraintMode.Plane, PrimaryTangentAxis = Vector3.new(1, 0, 0), SecondaryTangentAxis = Vector3.new(0, 0, 1), PlaneVelocity = Vector2.new(flatDir.X, flatDir.Z) * CombatConfig.DODGE_SPEED })
		task.delay(CombatConfig.DODGE_DURATION_SEC, function() if lv.Parent then lv:Destroy() end; if att.Parent then att:Destroy() end end)
	end)
	mkCircle("MobileFlashBtn", "FLASH\n[T]", 98, 50, Color3.fromRGB(132, 78, 214)).MouseButton1Click:Connect(function()
		local ch = player.Character; local hrp = if ch then ch:FindFirstChild("HumanoidRootPart") :: BasePart? else nil; local cam = Workspace.CurrentCamera
		if hrp and cam then Remotes.getEvent("FeatureAction"):FireServer({ action = "FlashStep", targetPos = hrp.Position + cam.CFrame.LookVector * 65 }) end
	end)
	mobileSprintBtn = mkCircle("MobileSprintBtn", "SPRINT:\nOFF", 98, 2, Color3.fromRGB(58, 128, 86))
	mobileSprintBtn.MouseButton1Click:Connect(function()
		mobileSprintOn = not mobileSprintOn
		if mobileSprintBtn then
			mobileSprintBtn.Text = if mobileSprintOn then "SPRINT:\nON" else "SPRINT:\nOFF"
			if TarosStyleSheet then
				styleSetClass(mobileSprintBtn, if mobileSprintOn then "TarosStateSprintOn" else "TarosStateSprintOff", SPRINT_CLASSES)
			else
				mobileSprintBtn.BackgroundColor3 = if mobileSprintOn then Color3.fromRGB(68, 208, 112) else Color3.fromRGB(58, 128, 86)
			end
		end
		Remotes.getEvent("CombatAction"):FireServer({ action = if mobileSprintOn then "SprintStart" else "SprintStop" })
	end)
	mobileShiftLockBtn = mkCircle("MobileShiftLockBtn", "LOCK\nAIM", 50, 2, Color3.fromRGB(36, 48, 42))
	if TarosStyleSheet then
		styleSetInk(mobileShiftLockBtn, Color3.fromRGB(108, 214, 146))
	else
		mobileShiftLockBtn.TextColor3 = Color3.fromRGB(108, 214, 146)
	end
	mobileShiftLockBtn.MouseButton1Click:Connect(HotbarAndBarsUI.toggleCrosshair)
	mobileBlockBtn = mkCircle("MobileBlockBtn", "BLOCK\n[B]", 2, 2, Color3.fromRGB(82, 92, 118))
	mobileBlockBtn.InputBegan:Connect(function(input: InputObject)
		if (input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1) and not mobileBlockHeld then
			mobileBlockHeld = true
			if mobileBlockBtn then
				if TarosStyleSheet then
					styleSetClass(mobileBlockBtn, "TarosStateBlockOn", BLOCK_CLASSES)
				else
					mobileBlockBtn.BackgroundColor3 = Color3.fromRGB(132, 156, 212)
				end
				mobileBlockBtn.Text = "HOLD\nBLOCK"
			end
			Remotes.getEvent("CombatAction"):FireServer({ action = "BlockStart" })
		end
	end)
	mobileBlockBtn.InputEnded:Connect(function(input: InputObject)
		if (input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1) and mobileBlockHeld then
			mobileBlockHeld = false
			if mobileBlockBtn then
				if TarosStyleSheet then
					styleSetClass(mobileBlockBtn, "TarosStateBlockOff", BLOCK_CLASSES)
				else
					mobileBlockBtn.BackgroundColor3 = Color3.fromRGB(82, 92, 118)
				end
				mobileBlockBtn.Text = "BLOCK\n[B]"
			end
			Remotes.getEvent("CombatAction"):FireServer({ action = "BlockStop" })
		end
	end)
	mobileBeastBtn = mkCircle("MobileBeastBtn", "BEAST\nBASE", 146, 2, Color3.fromRGB(142, 74, 38)); mobileBeastBtn.Visible = false
	mobileBeastBtn.MouseButton1Click:Connect(function() Remotes.getEvent("FeatureAction"):FireServer({ action = "ToggleBeastForm" }) end)
end

return HotbarAndBarsUI
