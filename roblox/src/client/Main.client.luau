--!strict
-- Unified First Sea Client Bootstrap (< 850 LOC after MainClientInputBindings split):
--   * Boots ChatAndOverheadTitleController, HudAndMenus, NavalTurretHUD, MarqueeSetPieceVfx
--   * Boots ThermalFpsGovernor, ProceduralIkHook, AnimationController (Sakurai tiered hit-stop)
--   * Delegates input bindings, Air-Step, Flight, and PreRender Motor6D animation to MainClientInputBindings
--   * Wires remotes, ocean surface/swimming, 3D compass, LOD culler, WildFruit bob, BoatSail sway, deck carry
--   * ZERO client PostSimulation visual bindings!

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CombatConfig = require(Shared:WaitForChild("CombatConfig"))
local DevArsenalConfig = require(Shared:WaitForChild("DevArsenalConfig"))
local GamepadComfortConfig = require(Shared:WaitForChild("GamepadComfortConfig"))
local Islands = require(Shared:WaitForChild("Islands"))
local Remotes = require(Shared:WaitForChild("Remotes"))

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
local MainClientInputBindings = require(script.Parent:WaitForChild("MainClientInputBindings"))

local animationControllerRef: any = nil
do
	local animMod = script.Parent:FindFirstChild("AnimationController")
	if animMod then
		local ok, ctrl = pcall(require, animMod)
		if ok then animationControllerRef = ctrl end
	end
end

local player = Players.LocalPlayer
local combatEvent = Remotes.getEvent("CombatAction")
local lastFovSprint = false
local localIsAuthDev = false
local localFogBlurResist = 0
local localActiveStyleId = "combat"
local localEquippedWeaponId = "none"
local localActivePathwayId = "none"
local localStunUntil = 0
local localEnergy = 100
local localInstinctActive = false
local localActiveFruitId: string? = nil
local localEquippedSlot = 1
local grappleControllerRef: any = nil

CooldownHUDController.init()
CooldownHUDController.setHapticHandler(function(kind: string)
	if VfxController and type(VfxController.playHaptic) == "function" then
		if kind == "LightHit" or kind == "HeavyImpact" or kind == "Parry" or kind == "PowerBomb" or kind == "UIClick" then VfxController.playHaptic(kind) end
	end
end)
for _, widgetName in ipairs({ "MarqueeSetPieceVfx", "CombatRecapWidget", "WorldPulseWidget" }) do
	local mod = script.Parent:FindFirstChild(widgetName)
	if mod then
		local ok, widget = pcall(require, mod)
		if ok and type(widget) == "table" and type(widget.init) == "function" then pcall(widget.init) end
	end
end

local function setSprintFov(active: boolean)
	if active == lastFovSprint then return end
	lastFovSprint = active
	local camCtrl = (_G :: any).TarosCombatCamera
	if type(camCtrl) == "table" and type(camCtrl.setSprintState) == "function" then
		pcall(camCtrl.setSprintState, active)
		return
	end
	local cam = Workspace.CurrentCamera
	if cam then TweenService:Create(cam, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		FieldOfView = if active then 78 else 72,
	}):Play() end
end

-- Boot Unified Client Controllers
ThermalFpsGovernor.init()
ProceduralIkHook.init()
if animationControllerRef and type(animationControllerRef.init) == "function" then pcall(animationControllerRef.init) end
ChatAndOverheadTitleController.init()
HudAndMenus.init()
NavalTurretHUD.init()

do
	local grappleMod = script.Parent:FindFirstChild("GrappleController")
	if grappleMod then
		local ok, GrappleController = pcall(require, grappleMod)
		if ok and GrappleController and type(GrappleController.init) == "function" then
			grappleControllerRef = GrappleController
			local initFn: () -> () = GrappleController.init
			initFn()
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

local inputCtrl = MainClientInputBindings.init({
	player = player,
	combatEvent = combatEvent,
	VfxController = VfxController,
	CooldownHUDController = CooldownHUDController,
	HudAndMenus = HudAndMenus,
	GamepadSmartAssist = GamepadSmartAssist,
	EasyGamepadUINavigator = EasyGamepadUINavigator,
	EasyGamepadController = EasyGamepadController,
	grappleControllerRef = grappleControllerRef,
	getLocalEnergy = function() return localEnergy end,
	setLocalEnergy = function(val: number) localEnergy = val end,
	getEquippedSlot = function() return localEquippedSlot end,
	setEquippedSlot = function(slot: number) localEquippedSlot = slot end,
	getActiveFruitId = function() return localActiveFruitId end,
	getActiveStyleId = function() return localActiveStyleId end,
	getEquippedWeaponId = function() return localEquippedWeaponId end,
	getActivePathwayId = function() return localActivePathwayId end,
	getIsAuthDev = function() return localIsAuthDev end,
	getLocalStunUntil = function() return localStunUntil end,
})

local function resolveModelByUserId(userId: number?): Model?
	if not userId then return nil end
	local plr = Players:GetPlayerByUserId(userId)
	return if plr then plr.Character else nil
end

-- Remote listeners
Remotes.getEvent("StateSync").OnClientEvent:Connect(function(state)
	HudAndMenus.updateState(state)
	if typeof(state) == "table" then
		setSprintFov(state.sprinting == true)
		if typeof(state.energy) == "number" then localEnergy = state.energy end
		if typeof(state.fastMode) == "boolean" then VfxController.setFastMode(state.fastMode) end
		if typeof(state.aggregatedEquip) == "table" and typeof(state.aggregatedEquip.fogBlurResist) == "number" then localFogBlurResist = state.aggregatedEquip.fogBlurResist end
		if typeof(state.foresightActive) == "boolean" then
			localInstinctActive = state.foresightActive
		elseif typeof(state.instinctActive) == "boolean" then
			localInstinctActive = state.instinctActive
		end
		if typeof(state.activeHotbarSlot) == "number" then
			localEquippedSlot = state.activeHotbarSlot
			player:SetAttribute("EquippedSlot", state.activeHotbarSlot)
			local ch = player.Character
			if ch then ch:SetAttribute("EquippedSlot", state.activeHotbarSlot) end
		end
		if typeof(state.isAuthorizedDev) == "boolean" then localIsAuthDev = state.isAuthorizedDev end
		if typeof(state.devTrueStunRemaining) == "number" then inputCtrl.setStasisInputSink(state.devTrueStunRemaining > 0) end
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
			if typeof(p.ownedGrapple) == "boolean" then player:SetAttribute("OwnedGrapple", p.ownedGrapple) end
			if typeof(p.equippedWeapon) == "string" then player:SetAttribute("EquippedWeapon", p.equippedWeapon) end
			if typeof(p.homeIslandId) == "string" then player:SetAttribute("HomeIslandId", p.homeIslandId) end
			localActiveFruitId = if typeof(p.activeHerbId) == "string" and p.activeHerbId ~= "" then p.activeHerbId else nil
			localActiveStyleId = if typeof(p.activeCombatStyleId) == "string" and p.activeCombatStyleId ~= "" then p.activeCombatStyleId else "combat"
			localEquippedWeaponId = if typeof(p.equippedWeapon) == "string" and p.equippedWeapon ~= "" then p.equippedWeapon else "none"
			localActivePathwayId = if typeof(p.activePathwayId) == "string" and p.activePathwayId ~= "" then p.activePathwayId else "none"
		end
		if pTbl or typeof(state.activeHotbarSlot) == "number" then EasyGamepadController.updateSkillLabels() end
	end
end)

player:GetAttributeChangedSignal("DevTrueStunned"):Connect(function() inputCtrl.setStasisInputSink(player:GetAttribute("DevTrueStunned") == true) end)

Remotes.getEvent("DevArsenalSync").OnClientEvent:Connect(function(snap)
	if typeof(snap) == "table" then
		localIsAuthDev = snap.authorized == true
		CooldownHUDController.updateDevState(snap)
		HudAndMenus.updateDevArsenal(snap)
	end
end)

player:GetAttributeChangedSignal("InstinctActive"):Connect(function()
	localInstinctActive = player:GetAttribute("InstinctActive") == true
	if not localInstinctActive then VfxController.updateFakeWallShimmer(false) end
end)

Remotes.getEvent("ClockSync").OnClientEvent:Connect(function(snap) HudAndMenus.updateClock(snap) end)

Remotes.getEvent("WeatherSync").OnClientEvent:Connect(function(payload)
	VfxController.handleWeatherSync(payload, localFogBlurResist)
	NavalTurretHUD.updateWeather(payload)
end)

Remotes.getEvent("SocialCodexSync").OnClientEvent:Connect(function(snap)
	SocialAndCodexUI.updateSync(snap)
	HudAndMenus.refreshSocialCodexModal()
end)

Remotes.getEvent("BossState").OnClientEvent:Connect(function(payload) HudAndMenus.updateBoss(payload) end)

Remotes.getEvent("CombatFeedback").OnClientEvent:Connect(function(payload)
	if typeof(payload) == "table" then
		local tUid = tonumber(payload.targetUserId)
		local aUid = tonumber(payload.attackerUserId)
		local victimModel = resolveModelByUserId(tUid)
		local attackerModel = resolveModelByUserId(aUid)
		if payload.kind == "ShinmeiStasisLock" and (not tUid or tUid == player.UserId) then
			inputCtrl.setStasisInputSink(true)
		elseif payload.kind == "ShinmeiStasisRelease" and (not tUid or tUid == player.UserId) then
			inputCtrl.setStasisInputSink(false)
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
			local tieredFn = animationControllerRef.triggerTieredHitStop
			if payload.kind == "ParryDeflect" or payload.kind == "Parry" then
				if type(tieredFn) == "function" then
					tieredFn("parry", attackerModel or player.Character, victimModel)
				elseif type(animationControllerRef.triggerHitStop) == "function" then
					animationControllerRef.triggerHitStop(0.06, attackerModel or player.Character, victimModel)
				end
				if type(animationControllerRef.triggerCameraImpulse) == "function" then animationControllerRef.triggerCameraImpulse(Vector3.new(0, 0.35, 1), 0.75) end
			elseif payload.kind == "GuardBreak" or payload.kind == "PostureBreak" then
				if type(tieredFn) == "function" then
					tieredFn("heavy", attackerModel, victimModel or player.Character)
				elseif type(animationControllerRef.triggerHitStop) == "function" then
					animationControllerRef.triggerHitStop(0.095, attackerModel, victimModel or player.Character)
				end
				if type(animationControllerRef.triggerCameraImpulse) == "function" then animationControllerRef.triggerCameraImpulse(Vector3.new(0, -0.5, 1), 1.05) end
			elseif payload.kind == "BufferedStun" or payload.kind == "PowerBomb" then
				if type(tieredFn) == "function" then
					tieredFn("heavy", attackerModel, victimModel or player.Character)
				elseif type(animationControllerRef.triggerHitStop) == "function" then
					animationControllerRef.triggerHitStop(0.09, attackerModel, victimModel or player.Character)
				end
				if type(animationControllerRef.triggerCameraImpulse) == "function" then animationControllerRef.triggerCameraImpulse(Vector3.new(0.25, -0.45, 1), 1.15) end
			elseif payload.kind == "MeleeSwing" and payload.isFlurry == true and type(tieredFn) == "function" then
				tieredFn("flurry", attackerModel, victimModel)
			end
		end
	end
	VfxController.handleFeedback(payload)
end)

if type((Remotes :: any).getUnreliableEvent) == "function" then
	local okVfx, vfxUnrel = pcall((Remotes :: any).getUnreliableEvent, "VfxPulseUnreliable")
	if okVfx and vfxUnrel and vfxUnrel.OnClientEvent then
		vfxUnrel.OnClientEvent:Connect(function(buf: any)
			local vc: any = VfxController
			local fn: ((any) -> ())? = if vc and type(vc.handleVfxPulseBuffer) == "function" then vc.handleVfxPulseBuffer else nil
			if fn then fn(buf) end
		end)
	end
end

Remotes.getEvent("OpenStation").OnClientEvent:Connect(function(payload)
	if typeof(payload) == "table" and typeof(payload.station) == "string" then
		inputCtrl.stopSprintIfHeld()
		inputCtrl.stopBlockIfHeld()
		HudAndMenus.openModal(payload.station, payload)
	elseif typeof(payload) == "string" then
		inputCtrl.stopSprintIfHeld()
		inputCtrl.stopBlockIfHeld()
		HudAndMenus.openModal(payload)
	end
end)

Remotes.getEvent("ToastMessage").OnClientEvent:Connect(function(payload)
	if typeof(payload) == "table" and typeof(payload.text) == "string" then HudAndMenus.showToast(payload.text, payload.color) end
end)

Remotes.getEvent("ServerTicker").OnClientEvent:Connect(function(payload: any)
	if typeof(payload) == "table" and typeof(payload.text) == "string" then HudAndMenus.showToast(payload.text, payload.color) end
end)

-- Notify server that all client listeners are ready
Remotes.getEvent("ClientReady"):FireServer()

-- =========================================================================
-- OCEAN SURFACE, SWIMMING PHYSICS & WATER-WALKING HERBS
-- =========================================================================
local clientOceanFloor = Instance.new("Part")
clientOceanFloor.Name = "ClientOceanFloor"
clientOceanFloor.Size = Vector3.new(2048, 4, 2048)
clientOceanFloor.Anchored = true
clientOceanFloor.CanCollide = true
clientOceanFloor.Transparency = 1
clientOceanFloor.CFrame = CFrame.new(0, Islands.OCEAN_Y - 14, 0)
clientOceanFloor.Parent = Workspace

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
	if not ch or not hrp or not hrp:IsA("BasePart") or not hum or hum.Health <= 0 then
		swimRipple.Transparency = 1
		return
	end

	if localInstinctActive then VfxController.updateFakeWallShimmer(true) end

	local p = hrp.Position
	local snapX = math.floor(p.X / 512 + 0.5) * 512
	local snapZ = math.floor(p.Z / 512 + 0.5) * 512
	if math.abs(clientOceanVisual.Position.X - snapX) > 1 or math.abs(clientOceanVisual.Position.Z - snapZ) > 1 then
		clientOceanFloor.CFrame = CFrame.new(snapX, Islands.OCEAN_Y - 14, snapZ)
		clientOceanVisual.CFrame = CFrame.new(snapX, Islands.OCEAN_Y - 1, snapZ)
		clientSeabed.CFrame = CFrame.new(snapX, Islands.OCEAN_Y - 10, snapZ)
	end

	local seatedInBoat = hum.SeatPart ~= nil
	player:SetAttribute("InNavalMode", seatedInBoat)
	local camCtrl = (_G :: any).TarosCombatCamera
	if type(camCtrl) == "table" and type(camCtrl.setNavalMode) == "function" then pcall(camCtrl.setNavalMode, seatedInBoat) end

	if seatedInBoat then
		isSwimming = false
		swimRipple.Transparency = 1
		return
	end

	local graceUntil = player:GetAttribute("GrappleGraceUntil")
	if typeof(graceUntil) == "number" and Workspace:GetServerTimeNow() < graceUntil then
		isSwimming = false
		swimRipple.Transparency = 1
		player:SetAttribute("InSeawaterPenalty", false)
		return
	end

	local hpRatio = math.clamp(hum.Health / math.max(1, hum.MaxHealth), 0, 1)
	local flightSpeedScale = 0.65 + 0.35 * hpRatio
	player:SetAttribute("FlightSpeedScale", flightSpeedScale)
	local isFlying = player:GetAttribute("IsFlying") == true or ch:GetAttribute("IsFlying") == true
	if isFlying then
		local baseFlight = player:GetAttribute("BaseFlightSpeed")
		local targetFlightSpeed = (if typeof(baseFlight) == "number" then baseFlight else 90) * flightSpeedScale
		local curVel = hrp.AssemblyLinearVelocity
		if curVel.Magnitude > targetFlightSpeed and curVel.Magnitude > 1 then hrp.AssemblyLinearVelocity = curVel.Unit * targetFlightSpeed end
	end

	local activeHerbAttr = player:GetAttribute("ActiveHerbId")
	local activeHerb = if typeof(activeHerbAttr) == "string" and activeHerbAttr ~= "" then activeHerbAttr else localActiveFruitId
	local isShinmeiFruit = DevArsenalConfig.isDeveloperFruit(activeHerb)
	if player:GetAttribute("FlightPhase") == true and localIsAuthDev then
		for _, part in ipairs(ch:GetDescendants()) do
			if part:IsA("BasePart") then part.CanCollide = false end
		end
	end
	local waterWalkCol = if typeof(activeHerb) == "string" then WATER_WALK_FRUITS[activeHerb] else nil
	local isNonWalkerHerb = not isShinmeiFruit and typeof(activeHerb) == "string" and activeHerb ~= "" and waterWalkCol == nil
	local inWater = p.Y <= Islands.OCEAN_Y + 0.3

	if inWater then
		local now = os.clock()
		if waterWalkCol then
			isSwimming = false
			player:SetAttribute("InSeawaterPenalty", false)
			local vel = hrp.AssemblyLinearVelocity
			hrp.AssemblyLinearVelocity = Vector3.new(vel.X, (Islands.OCEAN_Y + 2.8 - p.Y) * 14, vel.Z)
			swimRipple.Color = waterWalkCol
			swimRipple.Material = Enum.Material.SmoothPlastic
			swimRipple.Transparency = 0.35
			swimRipple.Size = Vector3.new(0.18, 6.2, 6.2)
			swimRipple.CFrame = CFrame.new(p.X, Islands.OCEAN_Y + 0.08, p.Z) * CFrame.Angles(0, 0, math.rad(90))
		else
			player:SetAttribute("InSeawaterPenalty", isNonWalkerHerb)
			if not isSwimming then
				isSwimming = true
				hum:ChangeState(Enum.HumanoidStateType.Swimming)
			elseif hum:GetState() ~= Enum.HumanoidStateType.Swimming and (now - lastWaterJump) > 0.35 then
				hum:ChangeState(Enum.HumanoidStateType.Swimming)
			end
			if hum.Jump and (now - lastWaterJump) > 0.45 then
				lastWaterJump = now
				isSwimming = false
				hum:ChangeState(Enum.HumanoidStateType.Jumping)
				hrp.AssemblyLinearVelocity = Vector3.new(hrp.AssemblyLinearVelocity.X, if isNonWalkerHerb then 38 else 48, hrp.AssemblyLinearVelocity.Z)
				swimRipple.Transparency = 1
			else
				local moveDir = hum.MoveDirection
				local swimBonusAttr = player:GetAttribute("SwimBonus")
				local swimBonus = if typeof(swimBonusAttr) == "number" then swimBonusAttr else 0
				local rawSwimSpeed = if moveDir.Magnitude > 0.05 then (24 + swimBonus) else 0
				local swimSpeed = if isNonWalkerHerb then rawSwimSpeed * 0.5 else rawSwimSpeed
				local bobY = Islands.OCEAN_Y - (if isNonWalkerHerb then 1.85 else 1.35) + math.sin(now * 3.4) * 0.24
				local vy = math.clamp((bobY - p.Y) * 10, -18, 22)
				hrp.AssemblyLinearVelocity = Vector3.new(moveDir.X * swimSpeed, vy, moveDir.Z * swimSpeed)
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
			if hum:GetState() == Enum.HumanoidStateType.Swimming then hum:ChangeState(Enum.HumanoidStateType.Running) end
		end
		swimRipple.Transparency = 1
	end
end)

-- Procedural R15 & R6 Swimming Limb Animation (PreSimulation-adjacent Stepped; zero PostSimulation)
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

	local function applyMotor(partName: string, motorName: string, cf: CFrame)
		local part = ch:FindFirstChild(partName)
		local m = if part then part:FindFirstChild(motorName) else nil
		if m and m:IsA("Motor6D") then m.Transform = cf end
	end
	if moving then
		applyMotor("RightUpperArm", "RightShoulder", CFrame.Angles(math.rad(135) + stroke * 0.95, 0, math.rad(18)))
		applyMotor("LeftUpperArm", "LeftShoulder", CFrame.Angles(math.rad(135) + oppStroke * 0.95, 0, math.rad(-18)))
		applyMotor("RightUpperLeg", "RightHip", CFrame.Angles(math.rad(-25) + kick * 0.45, 0, 0))
		applyMotor("LeftUpperLeg", "LeftHip", CFrame.Angles(math.rad(-25) - kick * 0.45, 0, 0))
		applyMotor("Torso", "Right Shoulder", CFrame.Angles(0, 0, math.rad(120) + stroke * 0.85))
		applyMotor("Torso", "Left Shoulder", CFrame.Angles(0, 0, math.rad(-120) - oppStroke * 0.85))
		applyMotor("Torso", "Right Hip", CFrame.Angles(0, 0, kick * 0.45))
		applyMotor("Torso", "Left Hip", CFrame.Angles(0, 0, -kick * 0.45))
	else
		applyMotor("RightUpperArm", "RightShoulder", CFrame.Angles(math.rad(25) + stroke * 0.28, 0, math.rad(42) + stroke * 0.25))
		applyMotor("LeftUpperArm", "LeftShoulder", CFrame.Angles(math.rad(25) + stroke * 0.28, 0, math.rad(-42) - stroke * 0.25))
		applyMotor("RightUpperLeg", "RightHip", CFrame.Angles(kick * 0.28, 0, 0))
		applyMotor("LeftUpperLeg", "LeftHip", CFrame.Angles(-kick * 0.28, 0, 0))
		applyMotor("Torso", "Right Shoulder", CFrame.Angles(0, 0, math.rad(35) + stroke * 0.35))
		applyMotor("Torso", "Left Shoulder", CFrame.Angles(0, 0, math.rad(-35) - stroke * 0.35))
		applyMotor("Torso", "Right Hip", CFrame.Angles(0, 0, kick * 0.25))
		applyMotor("Torso", "Left Hip", CFrame.Angles(0, 0, -kick * 0.25))
	end
end)

-- =========================================================================
-- 3D QUEST COMPASS, ISLAND DISCOVERY, LOD CULLER, WILD FRUIT & BOAT SAIL
-- =========================================================================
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
	if distToIsland <= nearest.radius + 80 and lastVisitedIslandId ~= nearest.id then
		lastVisitedIslandId = nearest.id
		local sub = if nearest.index == 0 then "PEACEFUL SAFE HUB" else string.format("Lv %d-%d", nearest.minLevel, nearest.maxLevel)
		HudAndMenus.showToast(string.format("DISCOVERED: #%d %s (%s)", nearest.index, nearest.name, sub), nearest.accentColor)
		Remotes.getEvent("SocialCodexAction"):FireServer({ action = "RecordIslandDiscovery", islandId = nearest.id })
	end
	local radial = Vector2.new(pos.X, pos.Z).Magnitude
	local danger = if distToIsland <= nearest.radius + 180 then 0 else math.clamp(math.floor(radial / 4500), 1, 6)
	if danger ~= lastDangerLevel then
		lastDangerLevel = danger
		if danger >= 2 then HudAndMenus.showToast(string.format("SEA DANGER LEVEL %d — Uncharted Waters!", danger), Color3.fromRGB(217, 118, 92)) end
	end
	local target = Vector3.new(nearest.center.X, pos.Y + 4.8, nearest.center.Z)
	if (target - Vector3.new(pos.X, pos.Y + 4.8, pos.Z)).Magnitude > 28 then
		compassArrow.Transparency = 0.22
		compassArrow.CFrame = CFrame.lookAt(pos + Vector3.new(0, 4.8, 0), target)
	else
		compassArrow.Transparency = 1
	end
end)

local LOD_PROP_DIST = 450
local LOD_LIGHT_DIST = 220
local WILD_FRUIT_ANIMATE_DIST = 260
local SAIL_SWAY_DIST = 400

local lowLodProps: { [Instance]: boolean } = {}
local islandLights: { [PointLight]: boolean } = {}
local wildFruits: { [Model]: boolean } = {}

for _, inst in ipairs(CollectionService:GetTagged("LowLodProp")) do
	lowLodProps[inst] = true
end
CollectionService:GetInstanceAddedSignal("LowLodProp"):Connect(function(inst: Instance) lowLodProps[inst] = true end)
CollectionService:GetInstanceRemovedSignal("LowLodProp"):Connect(function(inst: Instance) lowLodProps[inst] = nil end)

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
	if inst:IsA("PointLight") then islandLights[inst] = nil end
end)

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
					local targetMod = if (inst.Position - refPos).Magnitude > LOD_PROP_DIST then 1 else 0
					if inst.LocalTransparencyModifier ~= targetMod then inst.LocalTransparencyModifier = targetMod end
				elseif inst:IsA("Model") and inst.PrimaryPart then
					local targetMod = if (inst.PrimaryPart.Position - refPos).Magnitude > LOD_PROP_DIST then 1 else 0
					for _, desc in ipairs(inst:GetDescendants()) do
						if desc:IsA("BasePart") and desc.LocalTransparencyModifier ~= targetMod then desc.LocalTransparencyModifier = targetMod end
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
					if pl.Enabled ~= enable then pl.Enabled = enable end
				end
			end
		end
		task.wait(2.0)
	end
end)

for _, inst in ipairs(CollectionService:GetTagged("WildFruitPickup")) do
	if inst:IsA("Model") then wildFruits[inst] = true end
end
CollectionService:GetInstanceAddedSignal("WildFruitPickup"):Connect(function(inst: Instance)
	if inst:IsA("Model") then wildFruits[inst] = true end
end)
CollectionService:GetInstanceRemovedSignal("WildFruitPickup"):Connect(function(inst: Instance)
	if inst:IsA("Model") then wildFruits[inst] = nil end
end)

RunService.Heartbeat:Connect(function()
	local ch = player.Character
	local hrp = ch and ch:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp then return end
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
		if not body then continue end
		local basePosAttr = fruit:GetAttribute("BasePos")
		local basePos = if typeof(basePosAttr) == "Vector3" then basePosAttr else body.Position
		if (basePos - refPos).Magnitude > WILD_FRUIT_ANIMATE_DIST then continue end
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
	if #moveParts > 0 then Workspace:BulkMoveTo(moveParts, moveCFs, Enum.BulkMoveMode.FireCFrameChanged) end
end)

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
	if not inst:IsA("BasePart") or sailEntries[inst] then return end
	local boatModel = inst:FindFirstAncestorOfClass("Model")
	local hull = boatModel and boatModel.PrimaryPart
	if not hull then
		task.delay(0.25, function()
			if inst.Parent and not sailEntries[inst] then registerBoatSail(inst) end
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
	if inst:IsA("BasePart") and sailEntries[inst] then
		sailEntries[inst].proxy:Destroy()
		sailEntries[inst] = nil
	end
end)

local sailAccum = 0
RunService.Heartbeat:Connect(function(dt: number)
	sailAccum += dt
	if sailAccum < (1 / 30) then return end
	sailAccum = 0
	local ch = player.Character
	local hrp = ch and ch:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp then return end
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
		if (entry.hull.Position - refPos).Magnitude > SAIL_SWAY_DIST then
			if entry.proxy.Transparency ~= 1 then entry.proxy.Transparency = 1 end
			continue
		end
		if entry.proxy.Transparency ~= src.Transparency then entry.proxy.Transparency = src.Transparency end
		local speed = entry.hull.AssemblyLinearVelocity.Magnitude
		local billowAmp = 0.04 + math.clamp(speed / 120, 0, 1) * 0.14
		local sway = math.sin(t * 2.6 + entry.phase) * billowAmp
		local yawSway = math.cos(t * 1.9 + entry.phase) * (billowAmp * 0.35)
		table.insert(moveParts, entry.proxy)
		table.insert(moveCFs, entry.hull.CFrame * entry.baseOffsetCF * CFrame.Angles(sway, yawSway, 0))
	end
	if #moveParts > 0 then Workspace:BulkMoveTo(moveParts, moveCFs, Enum.BulkMoveMode.FireCFrameChanged) end
end)

-- Moving-Deck Passenger Carry (PreSimulation relative-frame carry + jump momentum preservation)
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
		if m and m:GetAttribute("BoatTierId") ~= nil and m.PrimaryPart and not m.PrimaryPart.Anchored then deckHull = m.PrimaryPart end
	end
	if deckHull then
		local currentDeckCF = deckHull.CFrame
		if lastDeckHull == deckHull and lastDeckCF then
			if (currentDeckCF.Position - lastDeckCF.Position).Magnitude > 0.002 or not currentDeckCF:FuzzyEq(lastDeckCF, 0.0005) then hrp.CFrame = currentDeckCF * (lastDeckCF:Inverse() * hrp.CFrame) end
		end
		lastDeckHull = deckHull
		lastDeckCF = currentDeckCF
	elseif lastDeckHull then
		local st = hum:GetState()
		if st == Enum.HumanoidStateType.Jumping or st == Enum.HumanoidStateType.Freefall then
			local deckVel = lastDeckHull:GetVelocityAtPosition(hrp.Position)
			hrp.AssemblyLinearVelocity = hrp.AssemblyLinearVelocity + Vector3.new(deckVel.X, 0, deckVel.Z)
		end
		lastDeckHull = nil
		lastDeckCF = nil
	end
end)
