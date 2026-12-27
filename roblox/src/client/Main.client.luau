--!strict
-- Unified First Sea Client Bootstrap:
--   * Boots ChatAndOverheadTitleController (TextChatService + OverheadTitleGui + Banner) & HudAndMenus (4-Slot Sea Action RPG UX)
--   * Boots ThermalFpsGovernor (28ms EMA visual tiering) & ProceduralIkHook (R15 IKControl compat hook)
--   * Wires 1-4 Hotbar, Screen-Tap/LMB M1, Z/X/C/V/F/G Skills, R Parry, Q Dash, Shift Sprint, J/K Aura & Foresight, M JourneyMap

local CollectionService = game:GetService("CollectionService")
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CombatConfig = require(Shared:WaitForChild("CombatConfig"))
local CooldownConfig = require(Shared:WaitForChild("CooldownConfig"))
local DevArsenalConfig = require(Shared:WaitForChild("DevArsenalConfig"))
local GamepadComfortConfig = require(Shared:WaitForChild("GamepadComfortConfig"))
local TarosInputRegistry = require(Shared:WaitForChild("TarosInputRegistry"))
local Islands = require(Shared:WaitForChild("Islands"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local Herbs = Shared:WaitForChild("Herbs")
local SpiritHerbRegistry = require(Herbs:WaitForChild("SpiritHerbRegistry"))

local ThermalFpsGovernor = require(script.Parent:WaitForChild("ThermalFpsGovernor"))
local ProceduralIkHook = require(script.Parent:WaitForChild("ProceduralIkHook"))
local VfxController = require(script.Parent:WaitForChild("VfxController"))
local CooldownHUDController = require(script.Parent:WaitForChild("CooldownHUDController"))
local HudAndMenus = require(script.Parent:WaitForChild("HudAndMenus"))
local ChatAndOverheadTitleController = require(script.Parent:WaitForChild("ChatAndOverheadTitleController"))
local NavalTurretHUD = require(script.Parent:WaitForChild("NavalTurretHUD"))
local SocialAndCodexUI = require(script.Parent:WaitForChild("SocialAndCodexUI"))
local GamepadSmartAssist = require(script.Parent:WaitForChild("GamepadSmartAssist"))
local EasyGamepadUINavigator = require(script.Parent:WaitForChild("EasyGamepadUINavigator"))
local EasyGamepadController = require(script.Parent:WaitForChild("EasyGamepadController"))
local animationControllerRef: any = nil
do
	local animMod = script.Parent:FindFirstChild("AnimationController")
	if animMod then
		local ok, ctrl = pcall(require, animMod)
		if ok then
			animationControllerRef = ctrl
		end
	end
end

local player = Players.LocalPlayer
local combatEvent = Remotes.getEvent("CombatAction")
local sprintHeld = false
local blockHeld = false
local lastFovSprint = false
local localIsAuthDev = false
local localFogBlurResist = 0
local stasisBound = false
local localActiveStyleId = "combat"
local localEquippedWeaponId = "none"
local localActivePathwayId = "none"
local localStunUntil = 0
local lastInputDispatchAt: { [string]: number } = {}

local function canDispatchInputKey(key: string): boolean
	local t = os.clock()
	if (t - (lastInputDispatchAt[key] or -10)) < 0.04 then
		return false
	end
	lastInputDispatchAt[key] = t
	return true
end

-- Flat sibling 2026 InputContext hierarchy (1000 CoreHud, 2000 CoreCombat, 2200 SkillPalette, 2500 Naval in NavalTurretHUD, 3000 Menu, 5000 Stasis)
local inputContextsFolder: Folder? = nil
local function ensureFlatInputContexts()
	inputContextsFolder = TarosInputRegistry.ensureContexts()
end
task.defer(ensureFlatInputContexts)
ensureFlatInputContexts()

CooldownHUDController.init()
CooldownHUDController.setHapticHandler(function(kind: string)
	if VfxController and type(VfxController.playHaptic) == "function" then
		VfxController.playHaptic(kind)
	end
end)
for _, widgetName in ipairs({ "MarqueeSetPieceVfx", "CombatRecapWidget", "WorldPulseWidget" }) do
	local mod = script.Parent:FindFirstChild(widgetName)
	if mod then
		local ok, widget = pcall(require, mod)
		if ok and type(widget) == "table" and type(widget.init) == "function" then
			pcall(widget.init)
		end
	end
end

local function setStasisInputSink(active: boolean)
	if inputContextsFolder then
		local st = inputContextsFolder:FindFirstChild("StasisInputContext") :: any
		if st then
			pcall(function() st.Enabled = active end)
		end
	end
	if active and not stasisBound then
		stasisBound = true
		pcall(function()
			ContextActionService:BindActionAtPriority(
				"ShinmeiStasisLockContext",
				function()
					return Enum.ContextActionResult.Sink
				end,
				false,
				5000,
				Enum.KeyCode.W, Enum.KeyCode.A, Enum.KeyCode.S, Enum.KeyCode.D,
				Enum.KeyCode.Space, Enum.KeyCode.Q, Enum.KeyCode.R, Enum.KeyCode.T,
				Enum.KeyCode.Z, Enum.KeyCode.X, Enum.KeyCode.C, Enum.KeyCode.V,
				Enum.KeyCode.F, Enum.KeyCode.G, Enum.KeyCode.One, Enum.KeyCode.Two,
				Enum.KeyCode.Three, Enum.KeyCode.Four, Enum.UserInputType.MouseButton1
			)
		end)
	elseif not active and stasisBound then
		stasisBound = false
		pcall(function()
			ContextActionService:UnbindAction("ShinmeiStasisLockContext")
		end)
	end
end

local function setSprintFov(active: boolean)
	if active == lastFovSprint then return end
	lastFovSprint = active
	local cam = Workspace.CurrentCamera
	if cam then
		TweenService:Create(cam, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			FieldOfView = if active then 78 else 70,
		}):Play()
	end
end

local function stopSprintIfHeld()
	if sprintHeld then
		sprintHeld = false
		combatEvent:FireServer({ action = "SprintStop" })
	end
end

local function stopBlockIfHeld()
	if blockHeld then
		blockHeld = false
		combatEvent:FireServer({ action = "BlockStop" })
	end
end

local function getCrosshairAimPos(maxRange: number): Vector3?
	local ch = player.Character
	local hrp = if ch then ch:FindFirstChild("HumanoidRootPart") else nil
	local cam = Workspace.CurrentCamera
	if not hrp or not hrp:IsA("BasePart") or not cam then
		return nil
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = if ch then { ch } else {}
	local hit = Workspace:Raycast(cam.CFrame.Position, cam.CFrame.LookVector * maxRange, params)
	if hit then
		return hit.Position
	end
	return hrp.Position + cam.CFrame.LookVector * maxRange
end

local localEnergy = 100
local localInstinctActive = false
local localActiveFruitId: string? = nil
local localEquippedSlot = 1
local grappleControllerRef: any = nil

-- Boot Unified Client Controllers
ThermalFpsGovernor.init()
ProceduralIkHook.init()
if animationControllerRef and type(animationControllerRef.init) == "function" then
	pcall(animationControllerRef.init)
end
ChatAndOverheadTitleController.init()
HudAndMenus.init()
NavalTurretHUD.init()

do
	local grappleMod = script.Parent:FindFirstChild("GrappleController")
	if grappleMod then
		local ok, GrappleController = pcall(require, grappleMod)
		if ok and GrappleController and type(GrappleController.init) == "function" then
			grappleControllerRef = GrappleController
			GrappleController.init()
		end
	end
end

GamepadSmartAssist.init()
GamepadSmartAssist.setGrappleController(grappleControllerRef)
EasyGamepadUINavigator.init({
	cycleMenuTab = HudAndMenus.cycleMenuTab,
	cycleSubTab = HudAndMenus.cycleModalSubTab,
	closeModal = HudAndMenus.closeModal,
})
HudAndMenus.setControllerSettingsCallback(function(sm: string, am: string, hs: number)
	EasyGamepadController.setSkillMode(sm)
	GamepadSmartAssist.setAssistMode(am)
	VfxController.setHapticStrength(hs)
end)

-- Remote listeners
Remotes.getEvent("StateSync").OnClientEvent:Connect(function(state)
	HudAndMenus.updateState(state)
	if typeof(state) == "table" then
		setSprintFov(state.sprinting == true)
		if typeof(state.energy) == "number" then
			localEnergy = state.energy
		end
		if typeof(state.fastMode) == "boolean" then
			VfxController.setFastMode(state.fastMode)
		end
		if typeof(state.aggregatedEquip) == "table" and typeof(state.aggregatedEquip.fogBlurResist) == "number" then
			localFogBlurResist = state.aggregatedEquip.fogBlurResist
		end
		if typeof(state.foresightActive) == "boolean" then
			localInstinctActive = state.foresightActive
		elseif typeof(state.instinctActive) == "boolean" then
			localInstinctActive = state.instinctActive
		end
		if typeof(state.activeHotbarSlot) == "number" then
			localEquippedSlot = state.activeHotbarSlot
			player:SetAttribute("EquippedSlot", state.activeHotbarSlot)
			local ch = player.Character
			if ch then
				ch:SetAttribute("EquippedSlot", state.activeHotbarSlot)
			end
		end
		if typeof(state.isAuthorizedDev) == "boolean" then
			localIsAuthDev = state.isAuthorizedDev
		end
		if typeof(state.devTrueStunRemaining) == "number" then
			setStasisInputSink(state.devTrueStunRemaining > 0)
		end
		local pTbl = if typeof(state.profile) == "table" then state.profile else nil
		if state.controllerSkillMode ~= nil or (pTbl and pTbl.controllerSkillMode ~= nil) then
			local rawSm = if state.controllerSkillMode ~= nil then state.controllerSkillMode else pTbl.controllerSkillMode
			EasyGamepadController.setSkillMode(GamepadComfortConfig.sanitizeSkillMode(rawSm))
		end
		if state.controllerAssistMode ~= nil or (pTbl and pTbl.controllerAssistMode ~= nil) then
			local rawAm = if state.controllerAssistMode ~= nil then state.controllerAssistMode else pTbl.controllerAssistMode
			GamepadSmartAssist.setAssistMode(GamepadComfortConfig.sanitizeAssistMode(rawAm))
		end
		if state.hapticStrength ~= nil or (pTbl and pTbl.hapticStrength ~= nil) then
			local rawHs = if state.hapticStrength ~= nil then state.hapticStrength else pTbl.hapticStrength
			VfxController.setHapticStrength(GamepadComfortConfig.sanitizeHapticStrength(rawHs))
		end
		if pTbl then
			local p = pTbl
			if typeof(p.ownedGrapple) == "boolean" then
				player:SetAttribute("OwnedGrapple", p.ownedGrapple)
			end
			if typeof(p.equippedWeapon) == "string" then
				player:SetAttribute("EquippedWeapon", p.equippedWeapon)
			end
			if typeof(p.homeIslandId) == "string" then
				player:SetAttribute("HomeIslandId", p.homeIslandId)
			end
			localActiveFruitId = if typeof(p.activeHerbId) == "string" and p.activeHerbId ~= ""
				then p.activeHerbId
				else nil
			localActiveStyleId = if typeof(p.activeCombatStyleId) == "string" and p.activeCombatStyleId ~= ""
				then p.activeCombatStyleId
				else "combat"
			localEquippedWeaponId = if typeof(p.equippedWeapon) == "string" and p.equippedWeapon ~= ""
				then p.equippedWeapon
				else "none"
			localActivePathwayId = if typeof(p.activePathwayId) == "string" and p.activePathwayId ~= ""
				then p.activePathwayId
				else "none"
		end
		if pTbl or typeof(state.activeHotbarSlot) == "number" then
			EasyGamepadController.updateSkillLabels()
		end
	end
end)

player:GetAttributeChangedSignal("DevTrueStunned"):Connect(function()
	setStasisInputSink(player:GetAttribute("DevTrueStunned") == true)
end)

Remotes.getEvent("DevArsenalSync").OnClientEvent:Connect(function(snap)
	if typeof(snap) == "table" then
		localIsAuthDev = snap.authorized == true
		CooldownHUDController.updateDevState(snap)
		HudAndMenus.updateDevArsenal(snap)
	end
end)

player:GetAttributeChangedSignal("InstinctActive"):Connect(function()
	local attr = player:GetAttribute("InstinctActive")
	localInstinctActive = attr == true
	if not localInstinctActive then
		VfxController.updateFakeWallShimmer(false)
	end
end)

Remotes.getEvent("ClockSync").OnClientEvent:Connect(function(snap)
	HudAndMenus.updateClock(snap)
end)

Remotes.getEvent("WeatherSync").OnClientEvent:Connect(function(payload)
	VfxController.handleWeatherSync(payload, localFogBlurResist)
	NavalTurretHUD.updateWeather(payload)
end)

Remotes.getEvent("SocialCodexSync").OnClientEvent:Connect(function(snap)
	SocialAndCodexUI.updateSync(snap)
	HudAndMenus.refreshSocialCodexModal()
end)

Remotes.getEvent("BossState").OnClientEvent:Connect(function(payload)
	HudAndMenus.updateBoss(payload)
end)

Remotes.getEvent("CombatFeedback").OnClientEvent:Connect(function(payload)
	if typeof(payload) == "table" then
		local tUid = tonumber(payload.targetUserId)
		if payload.kind == "ShinmeiStasisLock" and (not tUid or tUid == player.UserId) then
			setStasisInputSink(true)
		elseif payload.kind == "ShinmeiStasisRelease" and (not tUid or tUid == player.UserId) then
			setStasisInputSink(false)
		elseif payload.kind == "BufferedStun" then
			local dur = tonumber(payload.duration) or CombatConfig.BUFFERED_STUN_SEC
			localStunUntil = math.max(localStunUntil, os.clock() + dur)
			EasyGamepadController.setBufferedCounterKey(payload.bufferedCounterKey or payload.skillKey or payload.key, dur)
		elseif payload.kind == "CounterQueued" then
			local dur = tonumber(payload.duration) or CombatConfig.BUFFERED_STUN_SEC
			EasyGamepadController.setBufferedCounterKey(payload.bufferedCounterKey or payload.skillKey or payload.key, dur)
		elseif payload.kind == "BufferCleared" then
			EasyGamepadController.setBufferedCounterKey(nil, 0)
		elseif payload.kind == "BufferRejected" then
			HudAndMenus.showToast(string.format("[%s] STILL ON COOLDOWN (%.1fs)", tostring(payload.key or "SKILL"), tonumber(payload.remaining) or 0), Color3.fromRGB(214, 72, 76))
		end
		if animationControllerRef then
			if payload.kind == "ParryDeflect" or payload.kind == "Parry" then
				if type(animationControllerRef.triggerHitStop) == "function" then
					animationControllerRef.triggerHitStop(0.05)
				end
				if type(animationControllerRef.triggerCameraImpulse) == "function" then
					animationControllerRef.triggerCameraImpulse(Vector3.new(0, 0.35, 1), 0.75)
				end
			elseif payload.kind == "GuardBreak" or payload.kind == "PostureBreak" then
				if type(animationControllerRef.triggerHitStop) == "function" then
					animationControllerRef.triggerHitStop(0.065)
				end
				if type(animationControllerRef.triggerCameraImpulse) == "function" then
					animationControllerRef.triggerCameraImpulse(Vector3.new(0, -0.5, 1), 1.05)
				end
			elseif payload.kind == "BufferedStun" or payload.kind == "PowerBomb" then
				if type(animationControllerRef.triggerHitStop) == "function" then
					animationControllerRef.triggerHitStop(0.055)
				end
				if type(animationControllerRef.triggerCameraImpulse) == "function" then
					animationControllerRef.triggerCameraImpulse(Vector3.new(0.25, -0.45, 1), 1.15)
				end
			end
		end
	end
	VfxController.handleFeedback(payload)
end)

-- Unreliable VFX pulse channel (binary buffer dispatched to VfxController.handleVfxPulseBuffer)
if type((Remotes :: any).getUnreliableEvent) == "function" then
	local okVfx, vfxUnrel = pcall((Remotes :: any).getUnreliableEvent, "VfxPulseUnreliable")
	if okVfx and vfxUnrel and vfxUnrel.OnClientEvent then
		vfxUnrel.OnClientEvent:Connect(function(buf: any)
			local vc: any = VfxController
			if vc and type(vc.handleVfxPulseBuffer) == "function" then
				vc.handleVfxPulseBuffer(buf)
			end
		end)
	end
end

Remotes.getEvent("OpenStation").OnClientEvent:Connect(function(payload)
	if typeof(payload) == "table" and typeof(payload.station) == "string" then
		stopSprintIfHeld()
		stopBlockIfHeld()
		HudAndMenus.openModal(payload.station, payload)
	elseif typeof(payload) == "string" then
		stopSprintIfHeld()
		stopBlockIfHeld()
		HudAndMenus.openModal(payload)
	end
end)

Remotes.getEvent("ToastMessage").OnClientEvent:Connect(function(payload)
	if typeof(payload) == "table" and typeof(payload.text) == "string" then
		HudAndMenus.showToast(payload.text, payload.color)
	end
end)

-- Notify server that all client listeners are ready
Remotes.getEvent("ClientReady"):FireServer()

-- Smooth client-side Dash impulse (Q)
local lastLocalDodge = 0
local function performDodgeDash()
	local now = os.clock()
	local stunArg = if now < localStunUntil then localStunUntil else nil
	if not CooldownHUDController.canAttemptUse("Footwork_Dodge", stunArg) then return end
	if not CooldownHUDController.isDeveloperExempt() and (now - lastLocalDodge) < 0.15 then return end
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hum or not hrp or hum.Health <= 0 then return end

	lastLocalDodge = now
	combatEvent:FireServer({ action = "Dodge" })

	local dir = hum.MoveDirection
	if dir.Magnitude < 0.1 then dir = hrp.CFrame.LookVector end
	local flatDir = Vector3.new(dir.X, 0, dir.Z).Unit

	local att = Instance.new("Attachment")
	att.Parent = hrp
	local lv = Instance.new("LinearVelocity")
	lv.Attachment0 = att
	lv.MaxForce = 50000
	lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
	lv.PrimaryTangentAxis = Vector3.new(1, 0, 0)
	lv.SecondaryTangentAxis = Vector3.new(0, 0, 1)
	lv.PlaneVelocity = Vector2.new(flatDir.X, flatDir.Z) * CombatConfig.DODGE_SPEED
	lv.Parent = hrp

	task.delay(CombatConfig.DODGE_DURATION_SEC, function()
		lv:Destroy()
		att:Destroy()
	end)
end

-- Screen-Tap M1 support on Mobile touchscreens (dispatches Harbor Grapple M1 when equipped in Slot 3!)
UserInputService.TouchTapInWorld:Connect(function(_pos, processedByUI)
	if processedByUI or HudAndMenus.isModalOpen() then return end
	if localEquippedSlot == 3 and grappleControllerRef and type(grappleControllerRef.isEquipped) == "function" and grappleControllerRef.isEquipped() then
		grappleControllerRef.triggerMobile("M1")
		return
	end
	if localEquippedSlot == 3 then
		combatEvent:FireServer({ action = "Melee", targetPos = getCrosshairAimPos(220) })
	else
		combatEvent:FireServer({ action = "Melee" })
	end
end)

local function hasActiveBeastHerb(): boolean
	local activeHerbAttr = player:GetAttribute("ActiveHerbId")
	local activeHerb = if typeof(activeHerbAttr) == "string" and activeHerbAttr ~= ""
		then activeHerbAttr
		else localActiveFruitId
	if typeof(activeHerb) ~= "string" or activeHerb == "" then
		return false
	end
	local hDef = SpiritHerbRegistry.get(activeHerb)
	return hDef ~= nil and (hDef.family == "Beast" or hDef.family == "Prime Beast" or hDef.family == "Mythic Beast")
end

local function activeItemIdForSlot(): string
	if localEquippedSlot == 1 then
		return localActiveStyleId
	elseif localEquippedSlot == 2 then
		return localActiveFruitId or "none"
	elseif localEquippedSlot == 3 then
		return localEquippedWeaponId
	end
	return localActivePathwayId
end

EasyGamepadController.init({
	getSkillSlots = HudAndMenus.getCurrentSkillSlots,
	onM1 = function(aimPos: Vector3?)
		if localEquippedSlot == 3 then
			combatEvent:FireServer({ action = "Melee", targetPos = aimPos or getCrosshairAimPos(220) })
		else
			combatEvent:FireServer({ action = "Melee" })
		end
	end,
	onSkillBegin = function(key: string, aimPos: Vector3?)
		local isGrapple = localEquippedSlot == 3
			and ((grappleControllerRef and type(grappleControllerRef.isEquipped) == "function" and grappleControllerRef.isEquipped())
				or player:GetAttribute("EquippedWeapon") == "harbor_grapple")
		if isGrapple and (key == "Z" or key == "X") then
			if grappleControllerRef and type(grappleControllerRef.triggerMobile) == "function" then
				grappleControllerRef.triggerMobile(key :: any)
			end
			return
		end
		local stunArg = if os.clock() < localStunUntil then localStunUntil else nil
		if not CooldownHUDController.canAttemptUse(CooldownConfig.forSlotSkill(localEquippedSlot, activeItemIdForSlot(), key), stunArg) then
			return
		end
		combatEvent:FireServer({ action = "SkillBegin", key = key, targetPos = aimPos or getCrosshairAimPos(320) })
	end,
	onSkillEnd = function(key: string, aimPos: Vector3?)
		local isGrapple = localEquippedSlot == 3
			and ((grappleControllerRef and type(grappleControllerRef.isEquipped) == "function" and grappleControllerRef.isEquipped())
				or player:GetAttribute("EquippedWeapon") == "harbor_grapple")
		if isGrapple and (key == "Z" or key == "X") then
			return
		end
		combatEvent:FireServer({ action = "Skill", key = key, targetPos = aimPos or getCrosshairAimPos(320) })
	end,
	onDash = performDodgeDash,
	onParry = function()
		local stunArg = if os.clock() < localStunUntil then localStunUntil else nil
		if not CooldownHUDController.canAttemptUse("Footwork_Parry", stunArg) then return end
		combatEvent:FireServer({ action = "Parry" })
	end,
	onBlockStart = function()
		if not blockHeld then
			blockHeld = true
			combatEvent:FireServer({ action = "BlockStart" })
		end
	end,
	onBlockEnd = stopBlockIfHeld,
	onSprintStart = function()
		if not sprintHeld then
			sprintHeld = true
			combatEvent:FireServer({ action = "SprintStart" })
		end
	end,
	onSprintEnd = stopSprintIfHeld,
	onFlashStep = function(aimPos: Vector3?)
		local stunArg = if os.clock() < localStunUntil then localStunUntil else nil
		if not CooldownHUDController.canAttemptUse("Footwork_FlashStep", stunArg) then return end
		local ch = player.Character
		local hrp = if ch then ch:FindFirstChild("HumanoidRootPart") else nil
		local cam = Workspace.CurrentCamera
		local targetPos = aimPos
		if not targetPos and hrp and hrp:IsA("BasePart") and cam then
			targetPos = hrp.Position + cam.CFrame.LookVector * 65
		end
		if targetPos then
			Remotes.getEvent("FeatureAction"):FireServer({ action = "FlashStep", targetPos = targetPos })
		end
	end,
	onCycleSlot = function(dir: number)
		local step = if dir >= 0 then 1 else -1
		local nextSlot = ((localEquippedSlot - 1 + step) % 4) + 1
		localEquippedSlot = nextSlot
		combatEvent:FireServer({ action = "SelectHotbar", slot = nextSlot })
	end,
	onToggleAura = function()
		VfxController.playFoley("AuraHum")
		combatEvent:FireServer({ action = "ToggleAura" })
	end,
	onToggleBeastForm = function()
		if hasActiveBeastHerb() and CooldownHUDController.canAttemptUse("Footwork_BeastTransform", nil) then
			Remotes.getEvent("FeatureAction"):FireServer({ action = "ToggleBeastForm" })
		end
	end,
	onToggleInstinct = function()
		VfxController.playFoley("AuraHum")
		combatEvent:FireServer({ action = "ToggleInstinct" })
	end,
	onRaceActive = function()
		if CooldownHUDController.canAttemptUse("Footwork_RaceActive", nil) then
			Remotes.getEvent("FeatureAction"):FireServer({ action = "RaceActive" })
		end
	end,
	onToggleJourneyMap = function()
		stopSprintIfHeld()
		stopBlockIfHeld()
		HudAndMenus.openModal("JourneyMap")
	end,
	onRepeatOrMenu = function()
		if HudAndMenus.isRepeatQuestAvailable() then
			HudAndMenus.triggerRepeatQuest()
		else
			HudAndMenus.toggleMenuDrawer()
		end
	end,
	onPreferredInputChanged = HudAndMenus.setGamepadSkillHudVisible,
	grappleController = grappleControllerRef,
	smartAssist = GamepadSmartAssist,
	uiNavigator = EasyGamepadUINavigator,
	cooldownHud = CooldownHUDController,
	vfxController = VfxController,
})

-- Keyboard & Mouse Input Handling
UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
	if gameProcessed then return end
	if player:GetAttribute("BootScreenActive") == true then return end

	if input.KeyCode == Enum.KeyCode.Escape then
		stopBlockIfHeld()
		HudAndMenus.closeModal()
		return
	elseif input.KeyCode == Enum.KeyCode.M then
		stopSprintIfHeld()
		stopBlockIfHeld()
		HudAndMenus.openModal("JourneyMap")
		return
	elseif input.KeyCode == Enum.KeyCode.I then
		stopSprintIfHeld()
		stopBlockIfHeld()
		HudAndMenus.openModal("Items")
		return
	elseif input.KeyCode == Enum.KeyCode.F8 then
		if localIsAuthDev then
			stopSprintIfHeld()
			stopBlockIfHeld()
			HudAndMenus.openModal("DevArsenal")
		end
		return
	end

	if HudAndMenus.isModalOpen() then return end

	-- 4-Slot Hotbar (1-4)
	if input.KeyCode == Enum.KeyCode.One then
		combatEvent:FireServer({ action = "SelectHotbar", slot = 1 })
	elseif input.KeyCode == Enum.KeyCode.Two then
		combatEvent:FireServer({ action = "SelectHotbar", slot = 2 })
	elseif input.KeyCode == Enum.KeyCode.Three then
		combatEvent:FireServer({ action = "SelectHotbar", slot = 3 })
	elseif input.KeyCode == Enum.KeyCode.Four then
		combatEvent:FireServer({ action = "SelectHotbar", slot = 4 })

	-- Combat, HoldBlock (B), Parry (R), Dash (Q), Sprint (Shift), Aura/Foresight (J/K), Skills (Z-G)
	elseif input.KeyCode == Enum.KeyCode.LeftShift or input.KeyCode == Enum.KeyCode.RightShift then
		sprintHeld = true
		combatEvent:FireServer({ action = "SprintStart" })
	elseif input.KeyCode == Enum.KeyCode.B then
		if not blockHeld then
			blockHeld = true
			combatEvent:FireServer({ action = "BlockStart" })
		end
	elseif input.UserInputType == Enum.UserInputType.MouseButton1 then
		if localEquippedSlot == 3 then
			combatEvent:FireServer({ action = "Melee", targetPos = getCrosshairAimPos(220) })
		else
			combatEvent:FireServer({ action = "Melee" })
		end
	elseif input.KeyCode == Enum.KeyCode.R then
		local stunArg = if os.clock() < localStunUntil then localStunUntil else nil
		if not CooldownHUDController.canAttemptUse("Footwork_Parry", stunArg) then return end
		combatEvent:FireServer({ action = "Parry" })
	elseif input.KeyCode == Enum.KeyCode.Q then
		performDodgeDash()
	elseif input.KeyCode == Enum.KeyCode.J then
		VfxController.playFoley("AuraHum")
		combatEvent:FireServer({ action = "ToggleAura" })
	elseif input.KeyCode == Enum.KeyCode.K then
		VfxController.playFoley("AuraHum")
		combatEvent:FireServer({ action = "ToggleInstinct" })
	elseif input.KeyCode == Enum.KeyCode.T then
		-- #6 Flash Step (T) toward camera/crosshair direction
		local stunArg = if os.clock() < localStunUntil then localStunUntil else nil
		if not CooldownHUDController.canAttemptUse("Footwork_FlashStep", stunArg) then return end
		local ch = player.Character
		local hrp = if ch then ch:FindFirstChild("HumanoidRootPart") else nil
		local cam = Workspace.CurrentCamera
		if hrp and hrp:IsA("BasePart") and cam then
			local targetPos = hrp.Position + cam.CFrame.LookVector * 65
			Remotes.getEvent("FeatureAction"):FireServer({ action = "FlashStep", targetPos = targetPos })
		end
	elseif input.KeyCode == Enum.KeyCode.H then
		-- #31 Conqueror's Aura Shockwave Burst (H)
		local stunArg = if os.clock() < localStunUntil then localStunUntil else nil
		if not CooldownHUDController.canAttemptUse("Footwork_Conqueror", stunArg) then return end
		Remotes.getEvent("FeatureAction"):FireServer({ action = "ConquerorBurst" })
	elseif input.KeyCode == Enum.KeyCode.Z then
		if localEquippedSlot == 3 and ((grappleControllerRef and type(grappleControllerRef.isEquipped) == "function" and grappleControllerRef.isEquipped()) or player:GetAttribute("EquippedWeapon") == "harbor_grapple") then
			return
		end
		local itemId = if localEquippedSlot == 1 then localActiveStyleId elseif localEquippedSlot == 2 then (localActiveFruitId or "none") elseif localEquippedSlot == 3 then localEquippedWeaponId else localActivePathwayId
		local stunArg = if os.clock() < localStunUntil then localStunUntil else nil
		if not CooldownHUDController.canAttemptUse(CooldownConfig.forSlotSkill(localEquippedSlot, itemId, "Z"), stunArg) then return end
		combatEvent:FireServer({ action = "Skill", key = "Z", targetPos = getCrosshairAimPos(320) })
	elseif input.KeyCode == Enum.KeyCode.X then
		if localEquippedSlot == 3 and ((grappleControllerRef and type(grappleControllerRef.isEquipped) == "function" and grappleControllerRef.isEquipped()) or player:GetAttribute("EquippedWeapon") == "harbor_grapple") then
			return
		end
		local itemId = if localEquippedSlot == 1 then localActiveStyleId elseif localEquippedSlot == 2 then (localActiveFruitId or "none") elseif localEquippedSlot == 3 then localEquippedWeaponId else localActivePathwayId
		local stunArg = if os.clock() < localStunUntil then localStunUntil else nil
		if not CooldownHUDController.canAttemptUse(CooldownConfig.forSlotSkill(localEquippedSlot, itemId, "X"), stunArg) then return end
		combatEvent:FireServer({ action = "Skill", key = "X", targetPos = getCrosshairAimPos(320) })
	elseif input.KeyCode == Enum.KeyCode.C then
		local itemId = if localEquippedSlot == 1 then localActiveStyleId elseif localEquippedSlot == 2 then (localActiveFruitId or "none") elseif localEquippedSlot == 3 then localEquippedWeaponId else localActivePathwayId
		local stunArg = if os.clock() < localStunUntil then localStunUntil else nil
		if not CooldownHUDController.canAttemptUse(CooldownConfig.forSlotSkill(localEquippedSlot, itemId, "C"), stunArg) then return end
		combatEvent:FireServer({ action = "Skill", key = "C", targetPos = getCrosshairAimPos(320) })
	elseif input.KeyCode == Enum.KeyCode.V then
		local itemId = if localEquippedSlot == 1 then localActiveStyleId elseif localEquippedSlot == 2 then (localActiveFruitId or "none") elseif localEquippedSlot == 3 then localEquippedWeaponId else localActivePathwayId
		local stunArg = if os.clock() < localStunUntil then localStunUntil else nil
		if not CooldownHUDController.canAttemptUse(CooldownConfig.forSlotSkill(localEquippedSlot, itemId, "V"), stunArg) then return end
		combatEvent:FireServer({ action = "Skill", key = "V", targetPos = getCrosshairAimPos(320) })
	elseif input.KeyCode == Enum.KeyCode.F then
		local itemId = if localEquippedSlot == 1 then localActiveStyleId elseif localEquippedSlot == 2 then (localActiveFruitId or "none") elseif localEquippedSlot == 3 then localEquippedWeaponId else localActivePathwayId
		local stunArg = if os.clock() < localStunUntil then localStunUntil else nil
		if not CooldownHUDController.canAttemptUse(CooldownConfig.forSlotSkill(localEquippedSlot, itemId, "F"), stunArg) then return end
		combatEvent:FireServer({ action = "Skill", key = "F", targetPos = getCrosshairAimPos(320) })
	elseif input.KeyCode == Enum.KeyCode.G then
		local itemId = if localEquippedSlot == 1 then localActiveStyleId elseif localEquippedSlot == 2 then (localActiveFruitId or "none") elseif localEquippedSlot == 3 then localEquippedWeaponId else localActivePathwayId
		local stunArg = if os.clock() < localStunUntil then localStunUntil else nil
		if not CooldownHUDController.canAttemptUse(CooldownConfig.forSlotSkill(localEquippedSlot, itemId, "G"), stunArg) then return end
		combatEvent:FireServer({ action = "Skill", key = "G", targetPos = getCrosshairAimPos(320) })
	elseif input.KeyCode == Enum.KeyCode.Y then
		if hasActiveBeastHerb() then
			if not CooldownHUDController.canAttemptUse("Footwork_BeastTransform", nil) then return end
			Remotes.getEvent("FeatureAction"):FireServer({ action = "ToggleBeastForm" })
		end
	elseif input.KeyCode == Enum.KeyCode.U then
		-- Sea 2+ Race Active [U] (separate from Desktop Beast Form [Y])
		if not CooldownHUDController.canAttemptUse("Footwork_RaceActive", nil) then return end
		Remotes.getEvent("FeatureAction"):FireServer({ action = "RaceActive" })
	end
end)

-- #5 Multi-Jump Air Step with Crisp Expanding Air-Step Rings!
local airJumpsUsed = 0
local MAX_AIR_JUMPS = 6
local lastAirJump = 0
local AIR_STEP_ENERGY_COST = (CombatConfig :: any).AIR_STEP_ENERGY_COST or 8
local airStepStateConn: RBXScriptConnection? = nil
local airStepDestroyConn: RBXScriptConnection? = nil

local function bindAirStepReset(char: Model?)
	if airStepStateConn then
		pcall(function() airStepStateConn:Disconnect() end)
		airStepStateConn = nil
	end
	if airStepDestroyConn then
		pcall(function() airStepDestroyConn:Disconnect() end)
		airStepDestroyConn = nil
	end
	if not char or not char.Parent then
		return
	end
	local hum = char:FindFirstChildOfClass("Humanoid") or (char:WaitForChild("Humanoid", 5) :: Humanoid?)
	if not hum or not char.Parent or hum.Health <= 0 then
		return
	end
	airStepStateConn = hum.StateChanged:Connect(function(_oldState: Enum.HumanoidStateType, newState: Enum.HumanoidStateType)
		if newState == Enum.HumanoidStateType.Landed
			or newState == Enum.HumanoidStateType.Running
			or newState == Enum.HumanoidStateType.RunningNoPhysics
			or newState == Enum.HumanoidStateType.Swimming
		then
			airJumpsUsed = 0
		end
	end)
	airStepDestroyConn = char.Destroying:Connect(function()
		if airStepStateConn then
			pcall(function() airStepStateConn:Disconnect() end)
			airStepStateConn = nil
		end
		airJumpsUsed = 0
	end)
end

if player.Character and player.Character.Parent then
	task.spawn(bindAirStepReset, player.Character)
end
player.CharacterAdded:Connect(function(newChar: Model)
	task.defer(function()
		if newChar and newChar.Parent and player.Character == newChar then
			bindAirStepReset(newChar)
		end
	end)
end)

local function spawnAirStepRing(pos: Vector3)
	local ring = Instance.new("Part")
	ring.Shape = Enum.PartType.Cylinder
	ring.Size = Vector3.new(0.18, 3.2, 3.2)
	ring.Color = Color3.fromRGB(204, 212, 217)
	ring.Material = Enum.Material.SmoothPlastic
	ring.Transparency = 0.25
	ring.Anchored = true
	ring.CanCollide = false
	ring.CFrame = CFrame.new(pos - Vector3.new(0, 2.8, 0)) * CFrame.Angles(0, 0, math.rad(90))
	ring.Parent = Workspace
	TweenService:Create(ring, TweenInfo.new(0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.08, 8.5, 8.5),
		Transparency = 1,
	}):Play()
	task.delay(0.35, function()
		if ring.Parent then ring:Destroy() end
	end)
end

UserInputService.JumpRequest:Connect(function()
	local ch = player.Character
	if not ch or not ch.Parent then return end
	local hum = ch:FindFirstChildOfClass("Humanoid")
	local hrp = ch:FindFirstChild("HumanoidRootPart")
	if not hum or not hrp or not hrp:IsA("BasePart") or hum.Health <= 0 then return end
	-- Skip Air Step while actively flying (Space climbs vertically during flight!)
	if player:GetAttribute("IsFlying") == true or ch:GetAttribute("IsFlying") == true then return end
	local st = hum:GetState()
	if st == Enum.HumanoidStateType.Freefall or st == Enum.HumanoidStateType.Jumping then
		if player:GetAttribute("AirJumpUnlocked") ~= true then return end
		local now = os.clock()
		if airJumpsUsed < MAX_AIR_JUMPS and (now - lastAirJump) > 0.22 and localEnergy >= AIR_STEP_ENERGY_COST then
			airJumpsUsed += 1
			lastAirJump = now
			localEnergy = math.max(0, localEnergy - AIR_STEP_ENERGY_COST)
			combatEvent:FireServer({ action = "AirStep" })
			hrp.AssemblyLinearVelocity = Vector3.new(hrp.AssemblyLinearVelocity.X, 54, hrp.AssemblyLinearVelocity.Z)
			hum:ChangeState(Enum.HumanoidStateType.Jumping)
			VfxController.playFoley("AirStepPop")
			spawnAirStepRing(hrp.Position)
		end
	elseif st == Enum.HumanoidStateType.Landed or st == Enum.HumanoidStateType.Running then
		airJumpsUsed = 0
	end
end)

UserInputService.InputEnded:Connect(function(input: InputObject)
	if input.KeyCode == Enum.KeyCode.LeftShift or input.KeyCode == Enum.KeyCode.RightShift then
		stopSprintIfHeld()
	elseif input.KeyCode == Enum.KeyCode.B then
		stopBlockIfHeld()
	elseif input.UserInputType == Enum.UserInputType.Touch then
		if grappleControllerRef and type(grappleControllerRef.releaseMobile) == "function" then
			grappleControllerRef.releaseMobile()
		end
	end
end)

-- Deep-sea anti-void floor (sits well below ocean surface so players sink in and SWIM!)
local clientOceanFloor = Instance.new("Part")
clientOceanFloor.Name = "ClientOceanFloor"
clientOceanFloor.Size = Vector3.new(2048, 4, 2048)
clientOceanFloor.Anchored = true
clientOceanFloor.CanCollide = true
clientOceanFloor.Transparency = 1
clientOceanFloor.CFrame = CFrame.new(0, Islands.OCEAN_Y - 14, 0)
clientOceanFloor.Parent = Workspace

-- Player-centered vivid turquoise-blue ocean surface + dark navy seabed
-- (Always stays centered near the player in 512-stud snaps so Roblox NEVER frustum-culls the water 8,500+ studs from origin!)
local clientOceanVisual = Instance.new("Part")
clientOceanVisual.Name = "ClientOceanVisual"
clientOceanVisual.Size = Vector3.new(2048, 2, 2048)
clientOceanVisual.Color = Color3.fromRGB(16, 124, 186)
clientOceanVisual.Material = Enum.Material.SmoothPlastic
clientOceanVisual.Reflectance = 0.12
clientOceanVisual.Transparency = 0.24
clientOceanVisual.Anchored = true
clientOceanVisual.CanCollide = false
clientOceanVisual.CastShadow = false
clientOceanVisual.CFrame = CFrame.new(0, Islands.OCEAN_Y - 1, 0)
clientOceanVisual.Parent = Workspace
local oceanVisualMesh = Instance.new("SpecialMesh")
oceanVisualMesh.MeshType = Enum.MeshType.Brick
oceanVisualMesh.Scale = Vector3.new(12, 1, 12)
oceanVisualMesh.Parent = clientOceanVisual

local clientSeabed = Instance.new("Part")
clientSeabed.Name = "ClientSeabed"
clientSeabed.Size = Vector3.new(2048, 2, 2048)
clientSeabed.Color = Color3.fromRGB(6, 36, 74)
clientSeabed.Material = Enum.Material.SmoothPlastic
clientSeabed.Transparency = 0
clientSeabed.Anchored = true
clientSeabed.CanCollide = false
clientSeabed.CastShadow = false
clientSeabed.CFrame = CFrame.new(0, Islands.OCEAN_Y - 10, 0)
clientSeabed.Parent = Workspace
local seabedMesh = Instance.new("SpecialMesh")
seabedMesh.MeshType = Enum.MeshType.Brick
seabedMesh.Scale = Vector3.new(12, 1, 12)
seabedMesh.Parent = clientSeabed

-- Subtle translucent seafoam water-ripple ring when swimming
local swimRipple = Instance.new("Part")
swimRipple.Name = "SwimRippleRing"
swimRipple.Shape = Enum.PartType.Cylinder
swimRipple.Size = Vector3.new(0.08, 4.6, 4.6)
swimRipple.Color = Color3.fromRGB(186, 214, 217)
swimRipple.Material = Enum.Material.SmoothPlastic
swimRipple.Transparency = 1
swimRipple.Anchored = true
swimRipple.CanCollide = false
swimRipple.CastShadow = false
swimRipple.Parent = Workspace

local isSwimming = false
local lastWaterJump = 0
local WATER_WALK_FRUITS: { [string]: Color3 } = {
	magma = Color3.fromRGB(217, 92, 24),
	ice = Color3.fromRGB(168, 214, 217),
	dark = Color3.fromRGB(78, 36, 128),
	snow = Color3.fromRGB(212, 215, 217),
	ocean = Color3.fromRGB(36, 178, 217),
}

RunService.Heartbeat:Connect(function()
	local ch = player.Character
	local hrp = if ch then ch:FindFirstChild("HumanoidRootPart") else nil
	local hum = if ch then ch:FindFirstChildOfClass("Humanoid") else nil
	if not hrp or not hrp:IsA("BasePart") or not hum or hum.Health <= 0 then
		swimRipple.Transparency = 1
		return
	end

	-- Update Foresight shimmer on tagged FakeWalls
	if localInstinctActive then
		VfxController.updateFakeWallShimmer(true)
	end

	local p = hrp.Position
	local snapX = math.floor(p.X / 512 + 0.5) * 512
	local snapZ = math.floor(p.Z / 512 + 0.5) * 512
	if math.abs(clientOceanVisual.Position.X - snapX) > 1 or math.abs(clientOceanVisual.Position.Z - snapZ) > 1 then
		clientOceanFloor.CFrame = CFrame.new(snapX, Islands.OCEAN_Y - 14, snapZ)
		clientOceanVisual.CFrame = CFrame.new(snapX, Islands.OCEAN_Y - 1, snapZ)
		clientSeabed.CFrame = CFrame.new(snapX, Islands.OCEAN_Y - 10, snapZ)
	end

	-- Do not swim while seated in a boat
	if hum.SeatPart then
		isSwimming = false
		swimRipple.Transparency = 1
		return
	end

	-- Respect 0.6s Grapple seawater rescue grace strictly in server-time clock domain
	-- (Removing os.clock() < graceUntil prevents permanent swim/water-walk lockout after first grapple!)
	local graceUntil = player:GetAttribute("GrappleGraceUntil")
	if typeof(graceUntil) == "number" and Workspace:GetServerTimeNow() < graceUntil then
		isSwimming = false
		swimRipple.Transparency = 1
		player:SetAttribute("InSeawaterPenalty", false)
		return
	end

	-- Low-HP Flight Speed Scaling: 0.65 + 0.35 * clamp(hp / maxHp, 0, 1)
	local hpRatio = math.clamp(hum.Health / math.max(1, hum.MaxHealth), 0, 1)
	local flightSpeedScale = 0.65 + 0.35 * hpRatio
	player:SetAttribute("FlightSpeedScale", flightSpeedScale)
	local isFlying = player:GetAttribute("IsFlying") == true or ch:GetAttribute("IsFlying") == true
	if isFlying then
		local baseFlight = player:GetAttribute("BaseFlightSpeed")
		local baseSpeed = if typeof(baseFlight) == "number" then baseFlight else 90
		local targetFlightSpeed = baseSpeed * flightSpeedScale
		local curVel = hrp.AssemblyLinearVelocity
		if curVel.Magnitude > targetFlightSpeed and curVel.Magnitude > 1 then
			hrp.AssemblyLinearVelocity = curVel.Unit * targetFlightSpeed
		end
	end

	local activeHerbAttr = player:GetAttribute("ActiveHerbId")
	local activeHerb = if typeof(activeHerbAttr) == "string" and activeHerbAttr ~= "" then activeHerbAttr else localActiveFruitId
	local isShinmeiFruit = DevArsenalConfig.isDeveloperFruit(activeHerb)
	if player:GetAttribute("FlightPhase") == true and localIsAuthDev then
		for _, part in ipairs(char:GetDescendants()) do
			if part:IsA("BasePart") then
				part.CanCollide = false
			end
		end
	end
	local waterWalkCol = if typeof(activeHerb) == "string" then WATER_WALK_FRUITS[activeHerb] else nil
	local isNonWalkerHerb = (not isShinmeiFruit) and typeof(activeHerb) == "string" and activeHerb ~= "" and waterWalkCol == nil
	local inWater = p.Y <= Islands.OCEAN_Y + 0.3

	if inWater then
		local now = os.clock()
		if waterWalkCol then
			-- Passive Water-Walker Spirit Herbs (Magma, Ice, Dark, Snow, Ocean) glide cleanly over ocean waves
			isSwimming = false
			player:SetAttribute("InSeawaterPenalty", false)
			local targetY = Islands.OCEAN_Y + 2.8
			local vel = hrp.AssemblyLinearVelocity
			hrp.AssemblyLinearVelocity = Vector3.new(vel.X, (targetY - p.Y) * 14, vel.Z)
			swimRipple.Color = waterWalkCol
			swimRipple.Material = Enum.Material.SmoothPlastic
			swimRipple.Transparency = 0.35
			swimRipple.Size = Vector3.new(0.18, 6.2, 6.2)
			swimRipple.CFrame = CFrame.new(p.X, Islands.OCEAN_Y + 0.08, p.Z) * CFrame.Angles(0, 0, math.rad(90))
		else
			-- Real Swimming Motion: chest-deep buoyancy + Roblox Swimming arm-stroke animation + jump-out hop
			player:SetAttribute("InSeawaterPenalty", isNonWalkerHerb)
			if not isSwimming then
				isSwimming = true
				hum:ChangeState(Enum.HumanoidStateType.Swimming)
			elseif hum:GetState() ~= Enum.HumanoidStateType.Swimming and (now - lastWaterJump) > 0.35 then
				hum:ChangeState(Enum.HumanoidStateType.Swimming)
			end

			if hum.Jump and (now - lastWaterJump) > 0.45 then
				-- Crisp jump out of water onto docks or shores (reduced lift when Spirit Herb weakened by seawater)
				lastWaterJump = now
				isSwimming = false
				hum:ChangeState(Enum.HumanoidStateType.Jumping)
				local jumpY = if isNonWalkerHerb then 38 else 48
				hrp.AssemblyLinearVelocity = Vector3.new(hrp.AssemblyLinearVelocity.X, jumpY, hrp.AssemblyLinearVelocity.Z)
				swimRipple.Transparency = 1
			else
				local moveDir = hum.MoveDirection
				local swimBonusAttr = player:GetAttribute("SwimBonus")
				local swimBonus = if typeof(swimBonusAttr) == "number" then swimBonusAttr else 0
				local rawSwimSpeed = if moveDir.Magnitude > 0.05 then (24 + swimBonus) else 0
				-- Spirit Herb non-Water-Walker seawater slowdown (50% swim speed penalty)
				local swimSpeed = if isNonWalkerHerb then rawSwimSpeed * 0.5 else rawSwimSpeed
				local bobY = Islands.OCEAN_Y - (if isNonWalkerHerb then 1.85 else 1.35) + math.sin(now * 3.4) * 0.24
				local vy = math.clamp((bobY - p.Y) * 10, -18, 22)
				hrp.AssemblyLinearVelocity = Vector3.new(moveDir.X * swimSpeed, vy, moveDir.Z * swimSpeed)

				-- Subtle translucent seafoam water-ripple ring on ocean surface (tinted darker blue when Spirit Herb weakened)
				local pulse = 4.2 + math.sin(now * 5.2) * 0.8 + (if swimSpeed > 0 then 0.9 else 0)
				swimRipple.Color = if isNonWalkerHerb then Color3.fromRGB(92, 136, 188) else Color3.fromRGB(186, 217, 217)
				swimRipple.Material = Enum.Material.SmoothPlastic
				swimRipple.Transparency = 0.68
				swimRipple.Size = Vector3.new(0.08, pulse, pulse)
				swimRipple.CFrame = CFrame.new(p.X, Islands.OCEAN_Y + 0.04, p.Z) * CFrame.Angles(0, 0, math.rad(90))
			end
		end
	else
		player:SetAttribute("InSeawaterPenalty", false)
		if isSwimming then
			isSwimming = false
			if hum:GetState() == Enum.HumanoidStateType.Swimming then
				hum:ChangeState(Enum.HumanoidStateType.Running)
			end
		end
		swimRipple.Transparency = 1
	end
end)

-- Procedural R15 & R6 Swimming Limb Animation (arms stroke, legs kick, torso pitches forward while swimming)
RunService.Stepped:Connect(function()
	if not isSwimming then return end
	local ch = player.Character
	local hum = if ch then ch:FindFirstChildOfClass("Humanoid") else nil
	if not ch or not hum or hum.Health <= 0 then return end

	local t = os.clock()
	local moving = hum.MoveDirection.Magnitude > 0.08
	local freq = if moving then 6.5 else 2.6
	local stroke = math.sin(t * freq)
	local oppStroke = math.sin(t * freq + math.pi)
	local kick = math.sin(t * (freq * 1.4))

	-- Pitch torso forward while swimming (R15 LowerTorso.Root or R6 HumanoidRootPart.RootJoint)
	local lowerTorso = ch:FindFirstChild("LowerTorso")
	local r15Root = if lowerTorso then lowerTorso:FindFirstChild("Root") else nil
	local hrp = ch:FindFirstChild("HumanoidRootPart")
	local r6Root = if hrp then hrp:FindFirstChild("RootJoint") else nil
	local pitchRad = if moving then math.rad(-52) else math.rad(-14)
	if r15Root and r15Root:IsA("Motor6D") then
		r15Root.Transform = CFrame.Angles(pitchRad, 0, math.sin(t * freq) * 0.08)
	elseif r6Root and r6Root:IsA("Motor6D") then
		r6Root.Transform = CFrame.Angles(pitchRad, 0, math.sin(t * freq) * 0.08)
	end

	-- Animate R15 Shoulders & Hips (or R6 Torso joints)
	local function applyMotor(partName: string, motorName: string, cf: CFrame)
		local part = ch:FindFirstChild(partName)
		local m = if part then part:FindFirstChild(motorName) else nil
		if m and m:IsA("Motor6D") then
			m.Transform = cf
		end
	end

	if moving then
		-- Freestyle swimming arm strokes & flutter kicks
		applyMotor("RightUpperArm", "RightShoulder", CFrame.Angles(math.rad(135) + stroke * 0.95, 0, math.rad(18)))
		applyMotor("LeftUpperArm", "LeftShoulder", CFrame.Angles(math.rad(135) + oppStroke * 0.95, 0, math.rad(-18)))
		applyMotor("RightUpperLeg", "RightHip", CFrame.Angles(math.rad(-25) + kick * 0.45, 0, 0))
		applyMotor("LeftUpperLeg", "LeftHip", CFrame.Angles(math.rad(-25) - kick * 0.45, 0, 0))
		-- R6 fallback
		applyMotor("Torso", "Right Shoulder", CFrame.Angles(0, 0, math.rad(120) + stroke * 0.85))
		applyMotor("Torso", "Left Shoulder", CFrame.Angles(0, 0, math.rad(-120) - oppStroke * 0.85))
		applyMotor("Torso", "Right Hip", CFrame.Angles(0, 0, kick * 0.45))
		applyMotor("Torso", "Left Hip", CFrame.Angles(0, 0, -kick * 0.45))
	else
		-- Treading water idle motion
		applyMotor("RightUpperArm", "RightShoulder", CFrame.Angles(math.rad(25) + stroke * 0.28, 0, math.rad(42) + stroke * 0.25))
		applyMotor("LeftUpperArm", "LeftShoulder", CFrame.Angles(math.rad(25) + stroke * 0.28, 0, math.rad(-42) - stroke * 0.25))
		applyMotor("RightUpperLeg", "RightHip", CFrame.Angles(kick * 0.28, 0, 0))
		applyMotor("LeftUpperLeg", "LeftHip", CFrame.Angles(-kick * 0.28, 0, 0))
		-- R6 fallback
		applyMotor("Torso", "Right Shoulder", CFrame.Angles(0, 0, math.rad(35) + stroke * 0.35))
		applyMotor("Torso", "Left Shoulder", CFrame.Angles(0, 0, math.rad(-35) - stroke * 0.35))
		applyMotor("Torso", "Right Hip", CFrame.Angles(0, 0, kick * 0.25))
		applyMotor("Torso", "Left Hip", CFrame.Angles(0, 0, -kick * 0.25))
	end
end)

-- #53 Server-Wide Boss Kill & Event Ticker
Remotes.getEvent("ServerTicker").OnClientEvent:Connect(function(payload: any)
	if typeof(payload) == "table" and typeof(payload.text) == "string" then
		HudAndMenus.showToast(payload.text, payload.color)
	end
end)

-- #1/#52 Floating 3D Quest Compass Arrow + #2 Island Discovery Banner + #25 Sea Danger Level (0..6)
local compassArrow = Instance.new("WedgePart")
compassArrow.Name = "QuestCompassArrow"
compassArrow.Size = Vector3.new(1.1, 0.35, 2.2)
compassArrow.Color = Color3.fromRGB(214, 190, 68)
compassArrow.Material = Enum.Material.SmoothPlastic
compassArrow.Transparency = 0.25
compassArrow.Anchored = true
compassArrow.CanCollide = false
compassArrow.CastShadow = false
compassArrow.Parent = Workspace

local lastVisitedIslandId: string? = nil
local lastDangerLevel = 0

RunService.Heartbeat:Connect(function()
	local ch = player.Character
	local hrp = if ch then ch:FindFirstChild("HumanoidRootPart") else nil
	if not hrp or not hrp:IsA("BasePart") then
		compassArrow.Transparency = 1
		return
	end

	local pos = hrp.Position
	local nearest = Islands.getNearestIsland(pos)
	local distToIsland = (Vector3.new(pos.X, 0, pos.Z) - Vector3.new(nearest.center.X, 0, nearest.center.Z)).Magnitude

	-- #2 Island Discovery Banner when sailing into a new island!
	if distToIsland <= nearest.radius + 80 and lastVisitedIslandId ~= nearest.id then
		lastVisitedIslandId = nearest.id
		local sub = if nearest.index == 0 then "PEACEFUL SAFE HUB" else string.format("Lv %d-%d", nearest.minLevel, nearest.maxLevel)
		HudAndMenus.showToast(string.format("DISCOVERED: #%d %s (%s)", nearest.index, nearest.name, sub), nearest.accentColor)
		Remotes.getEvent("SocialCodexAction"):FireServer({ action = "RecordIslandDiscovery", islandId = nearest.id })
	end

	-- #25 Sea Danger Level (0..6) when sailing far into open ocean
	local radial = Vector2.new(pos.X, pos.Z).Magnitude
	local danger = if distToIsland <= nearest.radius + 180 then 0 else math.clamp(math.floor(radial / 4500), 1, 6)
	if danger ~= lastDangerLevel then
		lastDangerLevel = danger
		if danger >= 2 then
			HudAndMenus.showToast(string.format("SEA DANGER LEVEL %d — Uncharted Waters!", danger), Color3.fromRGB(217, 118, 92))
		end
	end

	-- #1 3D Compass Arrow points toward the nearest island center (or recommended island when out at sea)
	local target = Vector3.new(nearest.center.X, pos.Y + 4.8, nearest.center.Z)
	if (target - Vector3.new(pos.X, pos.Y + 4.8, pos.Z)).Magnitude > 28 then
		compassArrow.Transparency = 0.22
		compassArrow.CFrame = CFrame.lookAt(pos + Vector3.new(0, 4.8, 0), target)
	else
		compassArrow.Transparency = 1
	end
end)

-- =========================================================================
-- CLIENT PERFORMANCE & WORLD POLISH:
--   1. Distance LOD Culler (0.5 Hz): LowLodProp (> 450 st) & IslandLampLight (> 220 st)
--   2. Client-side WildFruitPickup Bobbing (BulkMoveTo, < 260 st)
--   3. Client-side BoatSail CFrame Sway (BulkMoveTo <= 30 Hz, < 400 st, proxy clones)
--   4. Moving-Deck Passenger Carry (PreSimulation relative-frame carry)
-- =========================================================================
local LOD_PROP_DIST = 450
local LOD_LIGHT_DIST = 220
local WILD_FRUIT_ANIMATE_DIST = 260
local SAIL_SWAY_DIST = 400

local lowLodProps: { [Instance]: boolean } = {}
local islandLights: { [PointLight]: boolean } = {}
local wildFruits: { [Model]: boolean } = {}

local function registerLowLod(inst: Instance)
	lowLodProps[inst] = true
end
for _, inst in ipairs(CollectionService:GetTagged("LowLodProp")) do
	registerLowLod(inst)
end
CollectionService:GetInstanceAddedSignal("LowLodProp"):Connect(registerLowLod)
CollectionService:GetInstanceRemovedSignal("LowLodProp"):Connect(function(inst: Instance)
	lowLodProps[inst] = nil
end)

local function registerIslandLight(inst: Instance)
	if inst:IsA("PointLight") then
		inst.Shadows = false
		islandLights[inst] = true
	end
end
for _, inst in ipairs(CollectionService:GetTagged("IslandLampLight")) do
	registerIslandLight(inst)
end
CollectionService:GetInstanceAddedSignal("IslandLampLight"):Connect(registerIslandLight)
CollectionService:GetInstanceRemovedSignal("IslandLampLight"):Connect(function(inst: Instance)
	if inst:IsA("PointLight") then
		islandLights[inst] = nil
	end
end)

-- 1. Distance LOD Culler (0.5 Hz)
task.spawn(function()
	while true do
		local cam = Workspace.CurrentCamera
		local ch = player.Character
		local hrp = ch and ch:FindFirstChild("HumanoidRootPart") :: BasePart?
		local refPos = if hrp then hrp.Position elseif cam then cam.CFrame.Position else nil

		if refPos then
			for inst in pairs(lowLodProps) do
				if not inst.Parent then
					lowLodProps[inst] = nil
					continue
				end
				if inst:IsA("BasePart") then
					local hidden = (inst.Position - refPos).Magnitude > LOD_PROP_DIST
					local targetMod = if hidden then 1 else 0
					if inst.LocalTransparencyModifier ~= targetMod then
						inst.LocalTransparencyModifier = targetMod
					end
				elseif inst:IsA("Model") and inst.PrimaryPart then
					local hidden = (inst.PrimaryPart.Position - refPos).Magnitude > LOD_PROP_DIST
					local targetMod = if hidden then 1 else 0
					for _, desc in ipairs(inst:GetDescendants()) do
						if desc:IsA("BasePart") and desc.LocalTransparencyModifier ~= targetMod then
							desc.LocalTransparencyModifier = targetMod
						end
					end
				end
			end

			for pl in pairs(islandLights) do
				if not pl.Parent then
					islandLights[pl] = nil
					continue
				end
				local parentPart = pl.Parent
				if parentPart and parentPart:IsA("BasePart") then
					local enable = (parentPart.Position - refPos).Magnitude <= LOD_LIGHT_DIST
					if pl.Enabled ~= enable then
						pl.Enabled = enable
					end
				end
			end
		end

		task.wait(2.0) -- 0.5 Hz
	end
end)

-- 2. Client-side WildFruitPickup Bobbing (BulkMoveTo)
local function registerWildFruit(inst: Instance)
	if inst:IsA("Model") then
		wildFruits[inst] = true
	end
end
for _, inst in ipairs(CollectionService:GetTagged("WildFruitPickup")) do
	registerWildFruit(inst)
end
CollectionService:GetInstanceAddedSignal("WildFruitPickup"):Connect(registerWildFruit)
CollectionService:GetInstanceRemovedSignal("WildFruitPickup"):Connect(function(inst: Instance)
	if inst:IsA("Model") then
		wildFruits[inst] = nil
	end
end)

RunService.Heartbeat:Connect(function()
	local ch = player.Character
	local hrp = ch and ch:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp then
		return
	end
	local refPos = hrp.Position
	local t = Workspace:GetServerTimeNow()
	local moveParts: { BasePart } = {}
	local moveCFs: { CFrame } = {}

	for fruit in pairs(wildFruits) do
		if not fruit.Parent then
			wildFruits[fruit] = nil
			continue
		end
		local body = fruit:FindFirstChild("FruitBody") :: BasePart?
		if not body then
			continue
		end
		local basePosAttr = fruit:GetAttribute("BasePos")
		local basePos = if typeof(basePosAttr) == "Vector3" then basePosAttr else body.Position
		if (basePos - refPos).Magnitude > WILD_FRUIT_ANIMATE_DIST then
			continue
		end
		local bobY = math.sin(t * 2.2 + basePos.X * 0.05) * 0.45
		local rotY = t * 0.9
		table.insert(moveParts, body)
		table.insert(moveCFs, CFrame.new(basePos + Vector3.new(0, bobY, 0)) * CFrame.Angles(0, rotY, 0))
		local stem = (fruit:FindFirstChild("HerbStem") or fruit:FindFirstChild("PodStem")) :: BasePart?
		if stem then
			table.insert(moveParts, stem)
			table.insert(moveCFs, CFrame.new(basePos + Vector3.new(0, 1.35 + bobY, 0)) * CFrame.Angles(0, rotY * 1.4, math.rad(10)))
		end
	end

	if #moveParts > 0 then
		Workspace:BulkMoveTo(moveParts, moveCFs, Enum.BulkMoveMode.FireCFrameChanged)
	end
end)

-- 3. Client-side BoatSail CFrame Sway (<= 30 Hz, < 400 studs, unwelded visual proxy so WeldConstraints stay untouched!)
type SailProxyEntry = {
	source: BasePart,
	hull: BasePart,
	proxy: Part,
	baseOffsetCF: CFrame,
	baseSize: Vector3,
	phase: number,
}
local sailProxyFolder = Instance.new("Folder")
sailProxyFolder.Name = "ClientSailProxies"
sailProxyFolder.Parent = Workspace
local sailEntries: { [BasePart]: SailProxyEntry } = {}

local function registerBoatSail(inst: Instance)
	if not inst:IsA("BasePart") or sailEntries[inst] then
		return
	end
	local boatModel = inst:FindFirstAncestorOfClass("Model")
	local hull = boatModel and boatModel.PrimaryPart
	if not hull then
		task.delay(0.25, function()
			if inst.Parent and not sailEntries[inst] then
				registerBoatSail(inst)
			end
		end)
		return
	end
	local baseOffAttr = inst:GetAttribute("BaseOffsetCF")
	local baseOff = if typeof(baseOffAttr) == "CFrame" then baseOffAttr else hull.CFrame:ToObjectSpace(inst.CFrame)
	local baseSzAttr = inst:GetAttribute("BaseSize")
	local baseSz = if typeof(baseSzAttr) == "Vector3" then baseSzAttr else inst.Size

	local proxy = Instance.new("Part")
	proxy.Name = "SailProxy"
	proxy.Size = baseSz
	proxy.Color = inst.Color
	proxy.Material = inst.Material
	proxy.Transparency = inst.Transparency
	proxy.Anchored = true
	proxy.CanCollide = false
	proxy.CastShadow = false
	proxy.CFrame = hull.CFrame * baseOff
	proxy.Parent = sailProxyFolder

	inst.LocalTransparencyModifier = 1
	sailEntries[inst] = {
		source = inst,
		hull = hull,
		proxy = proxy,
		baseOffsetCF = baseOff,
		baseSize = baseSz,
		phase = (inst.Position.X + inst.Position.Z) * 0.05,
	}
end

for _, inst in ipairs(CollectionService:GetTagged("BoatSail")) do
	registerBoatSail(inst)
end
CollectionService:GetInstanceAddedSignal("BoatSail"):Connect(registerBoatSail)
CollectionService:GetInstanceRemovedSignal("BoatSail"):Connect(function(inst: Instance)
	if inst:IsA("BasePart") then
		local entry = sailEntries[inst]
		if entry then
			entry.proxy:Destroy()
			sailEntries[inst] = nil
		end
	end
end)

local sailAccum = 0
RunService.Heartbeat:Connect(function(dt: number)
	sailAccum += dt
	if sailAccum < (1 / 30) then
		return
	end
	sailAccum = 0

	local ch = player.Character
	local hrp = ch and ch:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp then
		return
	end
	local refPos = hrp.Position
	local t = Workspace:GetServerTimeNow()
	local moveParts: { BasePart } = {}
	local moveCFs: { CFrame } = {}

	for src, entry in pairs(sailEntries) do
		if not src.Parent or not entry.hull.Parent then
			entry.proxy:Destroy()
			sailEntries[src] = nil
			continue
		end
		local dist = (entry.hull.Position - refPos).Magnitude
		if dist > SAIL_SWAY_DIST then
			if entry.proxy.Transparency ~= 1 then
				entry.proxy.Transparency = 1
			end
			continue
		end
		if entry.proxy.Transparency ~= src.Transparency then
			entry.proxy.Transparency = src.Transparency
		end
		local speed = entry.hull.AssemblyLinearVelocity.Magnitude
		local billowAmp = 0.04 + math.clamp(speed / 120, 0, 1) * 0.14
		local sway = math.sin(t * 2.6 + entry.phase) * billowAmp
		local yawSway = math.cos(t * 1.9 + entry.phase) * (billowAmp * 0.35)
		local cf = entry.hull.CFrame * entry.baseOffsetCF * CFrame.Angles(sway, yawSway, 0)
		table.insert(moveParts, entry.proxy)
		table.insert(moveCFs, cf)
	end

	if #moveParts > 0 then
		Workspace:BulkMoveTo(moveParts, moveCFs, Enum.BulkMoveMode.FireCFrameChanged)
	end
end)

-- 4. Moving-Deck Passenger Carry (PreSimulation relative-frame carry + jump momentum preservation)
local lastDeckHull: BasePart? = nil
local lastDeckCF: CFrame? = nil

RunService.PreSimulation:Connect(function()
	local ch = player.Character
	local hrp = ch and ch:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = ch and ch:FindFirstChildOfClass("Humanoid")
	if not ch or not hrp or not hum or hum.Health <= 0 or hum.SeatPart or isSwimming then
		lastDeckHull = nil
		lastDeckCF = nil
		return
	end

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { ch }
	local hit = Workspace:Raycast(hrp.Position, Vector3.new(0, -6.2, 0), params)
	local deckHull: BasePart? = nil
	if hit and hit.Instance then
		local m = hit.Instance:FindFirstAncestorOfClass("Model")
		if m and m:GetAttribute("BoatTierId") ~= nil and m.PrimaryPart and not m.PrimaryPart.Anchored then
			deckHull = m.PrimaryPart
		end
	end

	if deckHull then
		local currentDeckCF = deckHull.CFrame
		if lastDeckHull == deckHull and lastDeckCF then
			local posDelta = (currentDeckCF.Position - lastDeckCF.Position).Magnitude
			if posDelta > 0.002 or not currentDeckCF:FuzzyEq(lastDeckCF, 0.0005) then
				local relCF = lastDeckCF:Inverse() * hrp.CFrame
				hrp.CFrame = currentDeckCF * relCF
			end
		end
		lastDeckHull = deckHull
		lastDeckCF = currentDeckCF
	else
		if lastDeckHull then
			-- Preserve deck velocity when jumping off a moving ship
			local st = hum:GetState()
			if st == Enum.HumanoidStateType.Jumping or st == Enum.HumanoidStateType.Freefall then
				local deckVel = lastDeckHull:GetVelocityAtPosition(hrp.Position)
				hrp.AssemblyLinearVelocity = hrp.AssemblyLinearVelocity + Vector3.new(deckVel.X, 0, deckVel.Z)
			end
			lastDeckHull = nil
			lastDeckCF = nil
		end
	end
end)

-- =========================================================================
-- 5. 22-FLYER CLIENT FLIGHT CONTROLLER (Camera-Steered LinearVelocity)
--    Scales by Low-HP anti-flee curve: 0.65 + 0.35 * clamp(hp/maxHp, 0, 1)
-- =========================================================================
local flightAttachment: Attachment? = nil
local flightLinearVel: LinearVelocity? = nil
local flightOwnerHrp: BasePart? = nil

local function stopClientFlight()
	if flightLinearVel then
		flightLinearVel:Destroy()
		flightLinearVel = nil
	end
	if flightAttachment then
		flightAttachment:Destroy()
		flightAttachment = nil
	end
	flightOwnerHrp = nil
end

local function ensureClientFlight(hrp: BasePart): LinearVelocity
	if flightLinearVel and flightOwnerHrp == hrp and flightLinearVel.Parent == hrp then
		return flightLinearVel
	end
	stopClientFlight()
	local att = Instance.new("Attachment")
	att.Name = "TarosFlightAttachment"
	att.Parent = hrp

	local lv = Instance.new("LinearVelocity")
	lv.Name = "TarosFlightVelocity"
	lv.Attachment0 = att
	lv.MaxForce = 120000
	lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
	lv.VectorVelocity = Vector3.zero
	lv.Parent = hrp

	flightAttachment = att
	flightLinearVel = lv
	flightOwnerHrp = hrp
	return lv
end

player:GetAttributeChangedSignal("IsFlying"):Connect(function()
	if player:GetAttribute("IsFlying") ~= true then
		stopClientFlight()
	end
end)

player.CharacterRemoving:Connect(function()
	stopClientFlight()
end)

RunService.Heartbeat:Connect(function()
	local ch = player.Character
	local hum = if ch then ch:FindFirstChildOfClass("Humanoid") else nil
	local hrp = if ch then ch:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	local cam = Workspace.CurrentCamera
	local isFlying = ch ~= nil and (player:GetAttribute("IsFlying") == true or ch:GetAttribute("IsFlying") == true)
	local isStunned = player:GetAttribute("IsStunned") == true or (ch ~= nil and ch:GetAttribute("IsStunned") == true)

	if not isFlying or isStunned or not hum or not hrp or hum.Health <= 0 or hum.SeatPart or not cam then
		if flightLinearVel then
			stopClientFlight()
		end
		return
	end

	local lv = ensureClientFlight(hrp)
	local hpRatio = math.clamp(hum.Health / math.max(1, hum.MaxHealth), 0, 1)
	local flightSpeedScale = 0.65 + 0.35 * hpRatio
	local baseFlightAttr = player:GetAttribute("BaseFlightSpeed")
	local baseSpeed = if typeof(baseFlightAttr) == "number" then baseFlightAttr else 90
	local effSpeed = baseSpeed * flightSpeedScale

	local moveVec = Vector3.zero
	if not UserInputService:GetFocusedTextBox() then
		local camCF = cam.CFrame
		if UserInputService:IsKeyDown(Enum.KeyCode.W) then
			moveVec += camCF.LookVector
		end
		if UserInputService:IsKeyDown(Enum.KeyCode.S) then
			moveVec -= camCF.LookVector
		end
		if UserInputService:IsKeyDown(Enum.KeyCode.D) then
			moveVec += camCF.RightVector
		end
		if UserInputService:IsKeyDown(Enum.KeyCode.A) then
			moveVec -= camCF.RightVector
		end
		if UserInputService:IsKeyDown(Enum.KeyCode.Space) then
			moveVec += Vector3.yAxis
		end
		if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then
			moveVec -= Vector3.yAxis
		end
	end

	-- Mobile thumbstick fallback (steer toward camera look pitch when moving)
	if moveVec.Magnitude < 0.05 and hum.MoveDirection.Magnitude > 0.05 then
		local flatMove = Vector3.new(hum.MoveDirection.X, 0, hum.MoveDirection.Z)
		local lookY = math.clamp(cam.CFrame.LookVector.Y, -0.75, 0.75)
		moveVec = Vector3.new(flatMove.X, lookY * flatMove.Magnitude, flatMove.Z)
	end

	if moveVec.Magnitude > 0.05 then
		lv.VectorVelocity = moveVec.Unit * effSpeed
	else
		-- Gentle hover hold
		lv.VectorVelocity = Vector3.zero
	end
end)

-- =========================================================================
-- 6. THROTTLED PROCEDURAL MOTOR6D ANIMATOR (< 180 studs, RenderStepped)
--    Animates: AnimatedNpcRig, AnimatedBeastOverlay, AnimatedPathwayAura
-- =========================================================================
local ANIM_MAX_DIST = 180
local ANIM_MIN_DT = 1 / 60

type CachedMotor = {
	motor: Motor6D,
	baseC0: CFrame,
	name: string,
	stripIndex: number,
}

type RigAnimEntry = {
	model: Model,
	kind: "Npc" | "Beast" | "Pathway",
	root: BasePart?,
	motors: { CachedMotor },
	phaseOffset: number,
}

local animatedRigs: { [Model]: RigAnimEntry } = {}

local function cacheMotor(list: { CachedMotor }, inst: Instance)
	if not inst:IsA("Motor6D") then return end
	local baseAttr = inst:GetAttribute("BaseC0")
	local baseC0 = if typeof(baseAttr) == "CFrame" then baseAttr else inst.C0
	local idx = 1
	local p1 = inst.Part1
	if p1 then
		local sIdx = p1:GetAttribute("SwayStripIndex")
		if typeof(sIdx) == "number" then
			idx = sIdx
		end
	end
	if idx == 1 then
		local tailNum = tonumber(string.match(inst.Name, "(%d+)$"))
		if tailNum then
			idx = tailNum
		end
	end
	table.insert(list, {
		motor = inst,
		baseC0 = baseC0,
		name = inst.Name,
		stripIndex = idx,
	})
end

local function findRigRoot(model: Model): BasePart?
	local hrp = model:FindFirstChild("HumanoidRootPart")
	if hrp and hrp:IsA("BasePart") then return hrp end
	if model.PrimaryPart then return model.PrimaryPart end
	local parent = model.Parent
	if parent and parent:IsA("Model") then
		local pHrp = parent:FindFirstChild("HumanoidRootPart")
		if pHrp and pHrp:IsA("BasePart") then return pHrp end
		local pTorso = parent:FindFirstChild("UpperTorso") or parent:FindFirstChild("Torso")
		if pTorso and pTorso:IsA("BasePart") then return pTorso end
	end
	local firstPart = model:FindFirstChildWhichIsA("BasePart", true)
	return firstPart
end

local function registerAnimatedRig(inst: Instance, kind: "Npc" | "Beast" | "Pathway")
	if not inst:IsA("Model") then return end
	if animatedRigs[inst] then return end
	local motors: { CachedMotor } = {}
	for _, desc in ipairs(inst:GetDescendants()) do
		cacheMotor(motors, desc)
	end
	local phase = (string.byte(inst.Name, 1) or 17) * 0.37
	local entry: RigAnimEntry = {
		model = inst,
		kind = kind,
		root = findRigRoot(inst),
		motors = motors,
		phaseOffset = phase,
	}
	animatedRigs[inst] = entry
end

local function bindRigTag(tag: string, kind: "Npc" | "Beast" | "Pathway")
	for _, inst in ipairs(CollectionService:GetTagged(tag)) do
		registerAnimatedRig(inst, kind)
	end
	CollectionService:GetInstanceAddedSignal(tag):Connect(function(inst: Instance)
		task.defer(registerAnimatedRig, inst, kind)
	end)
	CollectionService:GetInstanceRemovedSignal(tag):Connect(function(inst: Instance)
		if inst:IsA("Model") then
			animatedRigs[inst] = nil
		end
	end)
end

bindRigTag("AnimatedNpcRig", "Npc")
bindRigTag("AnimatedBeastOverlay", "Beast")
bindRigTag("AnimatedPathwayAura", "Pathway")

local animAccum = 0
RunService.RenderStepped:Connect(function(dt: number)
	animAccum += dt
	if animAccum < ANIM_MIN_DT then
		return
	end
	animAccum = 0

	local cam = Workspace.CurrentCamera
	local ch = player.Character
	local myHrp = ch and ch:FindFirstChild("HumanoidRootPart") :: BasePart?
	local refPos = if myHrp then myHrp.Position elseif cam then cam.CFrame.Position else nil
	if not refPos then
		return
	end

	local t = os.clock()

	for model, entry in pairs(animatedRigs) do
		if not model.Parent then
			animatedRigs[model] = nil
			continue
		end

		local root = entry.root
		if not root or not root.Parent then
			root = findRigRoot(model)
			entry.root = root
		end
		if not root then
			continue
		end
		if (root.Position - refPos).Magnitude > ANIM_MAX_DIST then
			continue
		end

		if #entry.motors == 0 then
			for _, desc in ipairs(model:GetDescendants()) do
				cacheMotor(entry.motors, desc)
			end
		end

		local ph = entry.phaseOffset
		local vel = root.AssemblyLinearVelocity
		local horizSpeed = Vector2.new(vel.X, vel.Z).Magnitude
		local walkAlpha = math.clamp(horizSpeed / 16, 0, 1)

		local haloMultAttr = model:GetAttribute("HaloSpinMult")
		local haloMult = if typeof(haloMultAttr) == "number" then haloMultAttr else 1.0

		if entry.kind == "Npc" then
			local strideFreq = 6.5 + walkAlpha * 3.5
			local stride = math.sin(t * strideFreq + ph) * 0.62 * walkAlpha
			local breath = math.sin(t * 2.2 + ph)

			for _, cm in ipairs(entry.motors) do
				local m = cm.motor
				if not m.Parent then continue end
				local nm = cm.name

				if nm == "LeftHip" or nm == "Left Hip" then
					m.C0 = cm.baseC0 * CFrame.Angles(stride, 0, 0)
				elseif nm == "RightHip" or nm == "Right Hip" then
					m.C0 = cm.baseC0 * CFrame.Angles(-stride, 0, 0)
				elseif nm == "LeftShoulder" or nm == "Left Shoulder" then
					local idleSway = breath * 0.045
					m.C0 = cm.baseC0 * CFrame.Angles(-stride * 0.8 + idleSway, 0, math.rad(-2) + breath * 0.02)
				elseif nm == "RightShoulder" or nm == "Right Shoulder" then
					local idleSway = breath * 0.045
					m.C0 = cm.baseC0 * CFrame.Angles(stride * 0.8 - idleSway, 0, math.rad(2) - breath * 0.02)
				elseif nm == "Root" or nm == "RootJoint" or nm == "Torso" then
					local bob = (1 - walkAlpha) * breath * 0.08 + walkAlpha * math.abs(math.sin(t * strideFreq + ph)) * 0.14
					m.C0 = cm.baseC0 * CFrame.new(0, bob, 0)
				elseif string.sub(nm, 1, 14) == "CoatStripMotor" then
					local sIdx = cm.stripIndex
					local windAmp = 0.08 + walkAlpha * 0.24
					local swayX = math.sin(t * (2.8 + walkAlpha * 3.2) + ph + sIdx * 0.75) * windAmp
					local swayZ = math.cos(t * 2.1 + ph + sIdx * 0.6) * (windAmp * 0.45)
					m.C0 = cm.baseC0 * CFrame.Angles(swayX + walkAlpha * 0.22, 0, swayZ)
				elseif nm == "HaloPivotMotor" then
					m.C0 = cm.baseC0 * CFrame.Angles(0, 0, t * 0.9 * haloMult + ph)
				elseif nm == "HaloPivotMotor2" then
					m.C0 = cm.baseC0 * CFrame.Angles(0, 0, -t * 1.25 * haloMult + ph)
				elseif nm == "Neck" then
					m.C0 = cm.baseC0 * CFrame.Angles(breath * 0.03, math.sin(t * 1.1 + ph) * 0.06, 0)
				end
			end
		else
			-- AnimatedBeastOverlay & AnimatedPathwayAura
			local flapFreq = 4.2 + walkAlpha * 3.4
			local flapAmp = 0.28 + walkAlpha * 0.22
			local flap = math.sin(t * flapFreq + ph) * flapAmp
			local flapLag = math.sin(t * flapFreq + ph - 0.55) * (flapAmp * 0.65)
			local jawPulse = (math.sin(t * 3.0 + ph) * 0.5 + 0.5) * 0.16

			for _, cm in ipairs(entry.motors) do
				local m = cm.motor
				if not m.Parent then continue end
				local nm = cm.name

				if nm == "WingL1" or nm == "WingBudL" then
					m.C0 = cm.baseC0 * CFrame.Angles(0, flap * 0.45, flap)
				elseif nm == "WingR1" or nm == "WingBudR" then
					m.C0 = cm.baseC0 * CFrame.Angles(0, -flap * 0.45, -flap)
				elseif nm == "WingL2" then
					m.C0 = cm.baseC0 * CFrame.Angles(0, flapLag * 0.3, flapLag)
				elseif nm == "WingR2" then
					m.C0 = cm.baseC0 * CFrame.Angles(0, -flapLag * 0.3, -flapLag)
				elseif string.sub(nm, 1, 4) == "Tail" then
					local idx = cm.stripIndex
					local swish = math.sin(t * (3.2 + walkAlpha * 2.5) + ph - idx * 0.55) * (0.18 + idx * 0.04)
					m.C0 = cm.baseC0 * CFrame.Angles(0, swish, swish * 0.35)
				elseif string.sub(nm, 1, 5) == "Trunk" then
					local idx = cm.stripIndex
					local sway = math.sin(t * 2.4 + ph - idx * 0.5) * (0.14 + idx * 0.05)
					m.C0 = cm.baseC0 * CFrame.Angles(sway * 0.7, sway, 0)
				elseif nm == "EarL" or nm == "EarFlapL" then
					local earWave = math.sin(t * 2.8 + ph) * 0.14
					m.C0 = cm.baseC0 * CFrame.Angles(0, earWave, earWave * 0.6)
				elseif nm == "EarR" or nm == "EarFlapR" then
					local earWave = math.sin(t * 2.8 + ph) * 0.14
					m.C0 = cm.baseC0 * CFrame.Angles(0, -earWave, -earWave * 0.6)
				elseif nm == "Jaw" then
					m.C0 = cm.baseC0 * CFrame.Angles(jawPulse, 0, 0)
				elseif string.sub(nm, 1, 9) == "HaloPivot" or string.sub(nm, 1, 11) == "PathwayHalo" then
					local spinAttr = m:GetAttribute("SpinDir") or (m.Part1 and m.Part1:GetAttribute("SpinDir"))
					local dir = if typeof(spinAttr) == "number" then spinAttr elseif cm.stripIndex % 2 == 0 then -1 else 1
					m.C0 = cm.baseC0 * CFrame.Angles(0, 0, dir * t * (0.75 + cm.stripIndex * 0.25) * haloMult + ph)
				end
			end
		end
	end
end)
