--!strict
-- Extracted Client Input Bindings, Air-Step, 22-Flyer Flight Controller & Throttled Motor6D Animator
-- Keeps Main.client.luau strictly < 1,050 LOC.
-- ZERO PostSimulation bindings (uses PreRender / Heartbeat only).

local CollectionService = game:GetService("CollectionService")
local ContextActionService = game:GetService("ContextActionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CombatConfig = require(Shared:WaitForChild("CombatConfig"))
local CooldownConfig = require(Shared:WaitForChild("CooldownConfig"))
local TarosInputRegistry = require(Shared:WaitForChild("TarosInputRegistry"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local Herbs = Shared:WaitForChild("Herbs")
local SpiritHerbRegistry = require(Herbs:WaitForChild("SpiritHerbRegistry"))

export type BindDeps = {
	player: Player,
	combatEvent: RemoteEvent,
	VfxController: any,
	CooldownHUDController: any,
	HudAndMenus: any,
	GamepadSmartAssist: any,
	EasyGamepadUINavigator: any,
	EasyGamepadController: any,
	grappleControllerRef: any?,
	getLocalEnergy: () -> number,
	setLocalEnergy: (val: number) -> (),
	getEquippedSlot: () -> number,
	setEquippedSlot: (slot: number) -> (),
	getActiveFruitId: () -> string?,
	getActiveStyleId: () -> string,
	getEquippedWeaponId: () -> string,
	getActivePathwayId: () -> string,
	getIsAuthDev: () -> boolean,
	getLocalStunUntil: () -> number,
}

export type InputController = {
	setStasisInputSink: (active: boolean) -> (),
	stopSprintIfHeld: () -> (),
	stopBlockIfHeld: () -> (),
	canDispatchInputKey: (key: string) -> boolean,
	performDodgeDash: () -> (),
	getCrosshairAimPos: (maxRange: number) -> Vector3?,
}

local MainClientInputBindings = {}

function MainClientInputBindings.init(deps: BindDeps): InputController
	local player = deps.player
	local combatEvent = deps.combatEvent
	local VfxController = deps.VfxController
	local CooldownHUDController = deps.CooldownHUDController
	local HudAndMenus = deps.HudAndMenus
	local GamepadSmartAssist = deps.GamepadSmartAssist
	local EasyGamepadUINavigator = deps.EasyGamepadUINavigator
	local EasyGamepadController = deps.EasyGamepadController
	local grappleControllerRef = deps.grappleControllerRef

	local sprintHeld = false
	local blockHeld = false
	local stasisBound = false
	local lastInputDispatchAt: { [string]: number } = {}

	local function canDispatchInputKey(key: string): boolean
		local t = os.clock()
		if (t - (lastInputDispatchAt[key] or -10)) < 0.04 then return false end
		lastInputDispatchAt[key] = t
		return true
	end

	local inputContextsFolder: Folder? = nil
	local function ensureFlatInputContexts() inputContextsFolder = TarosInputRegistry.ensureContexts() end
	task.defer(ensureFlatInputContexts)
	ensureFlatInputContexts()

	local function setStasisInputSink(active: boolean)
		if inputContextsFolder then
			local st = inputContextsFolder:FindFirstChild("StasisInputContext") :: any
			if st then pcall(function() st.Enabled = active end) end
		end
		if active and not stasisBound then
			stasisBound = true
			pcall(function()
				ContextActionService:BindActionAtPriority(
					"ShinmeiStasisLockContext",
					function() return Enum.ContextActionResult.Sink end,
					false,
					5000,
					Enum.KeyCode.W,
					Enum.KeyCode.A,
					Enum.KeyCode.S,
					Enum.KeyCode.D,
					Enum.KeyCode.Space,
					Enum.KeyCode.Q,
					Enum.KeyCode.R,
					Enum.KeyCode.T,
					Enum.KeyCode.Z,
					Enum.KeyCode.X,
					Enum.KeyCode.C,
					Enum.KeyCode.V,
					Enum.KeyCode.F,
					Enum.KeyCode.G,
					Enum.KeyCode.One,
					Enum.KeyCode.Two,
					Enum.KeyCode.Three,
					Enum.KeyCode.Four,
					Enum.UserInputType.MouseButton1
				)
			end)
		elseif not active and stasisBound then
			stasisBound = false
			pcall(function() ContextActionService:UnbindAction("ShinmeiStasisLockContext") end)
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
		if not hrp or not hrp:IsA("BasePart") or not cam then return nil end
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = if ch then { ch } else {}
		local hit = Workspace:Raycast(cam.CFrame.Position, cam.CFrame.LookVector * maxRange, params)
		if hit then return hit.Position end
		return hrp.Position + cam.CFrame.LookVector * maxRange
	end

	local function hasActiveBeastHerb(): boolean
		local activeHerbAttr = player:GetAttribute("ActiveHerbId")
		local activeHerb = if typeof(activeHerbAttr) == "string" and activeHerbAttr ~= "" then activeHerbAttr else deps.getActiveFruitId()
		if typeof(activeHerb) ~= "string" or activeHerb == "" then return false end
		local hDef = SpiritHerbRegistry.get(activeHerb)
		return hDef ~= nil and (hDef.family == "Beast" or hDef.family == "Prime Beast" or hDef.family == "Mythic Beast")
	end

	local function activeItemIdForSlot(): string
		local slot = deps.getEquippedSlot()
		if slot == 1 then
			return deps.getActiveStyleId()
		elseif slot == 2 then
			return deps.getActiveFruitId() or "none"
		elseif slot == 3 then
			return deps.getEquippedWeaponId()
		end
		return deps.getActivePathwayId()
	end

	local function isGrappleEquippedInSlot3(): boolean
		if deps.getEquippedSlot() ~= 3 then return false end
		local isEqFn: (() -> boolean)? = if grappleControllerRef and type(grappleControllerRef.isEquipped) == "function" then grappleControllerRef.isEquipped else nil
		if isEqFn and isEqFn() == true then return true end
		return player:GetAttribute("EquippedWeapon") == "harbor_grapple"
	end

	local function getStunArg(): number?
		local stunUntil = deps.getLocalStunUntil()
		return if os.clock() < stunUntil then stunUntil else nil
	end

	-- Smooth client-side Dash impulse (Q)
	local lastLocalDodge = 0
	local function performDodgeDash()
		local now = os.clock()
		if not CooldownHUDController.canAttemptUse("Footwork_Dodge", getStunArg()) then return end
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

	-- Screen-Tap M1 support on Mobile touchscreens
	UserInputService.TouchTapInWorld:Connect(function(_pos, processedByUI)
		if processedByUI or HudAndMenus.isModalOpen() then return end
		local trigFn: ((string) -> ())? = if grappleControllerRef and type(grappleControllerRef.triggerMobile) == "function" then grappleControllerRef.triggerMobile else nil
		if isGrappleEquippedInSlot3() and trigFn then
			trigFn("M1")
			return
		end
		if deps.getEquippedSlot() == 3 then
			combatEvent:FireServer({ action = "Melee", targetPos = getCrosshairAimPos(220) })
		else
			combatEvent:FireServer({ action = "Melee" })
		end
	end)

	EasyGamepadController.init({
		getSkillSlots = HudAndMenus.getCurrentSkillSlots,
		onM1 = function(aimPos: Vector3?)
			if deps.getEquippedSlot() == 3 then
				combatEvent:FireServer({ action = "Melee", targetPos = aimPos or getCrosshairAimPos(220) })
			else
				combatEvent:FireServer({ action = "Melee" })
			end
		end,
		onSkillBegin = function(key: string, aimPos: Vector3?)
			if isGrappleEquippedInSlot3() and (key == "Z" or key == "X") then
				local trigFn: ((string) -> ())? = if grappleControllerRef and type(grappleControllerRef.triggerMobile) == "function" then grappleControllerRef.triggerMobile else nil
				if trigFn then trigFn(key) end
				return
			end
			if not CooldownHUDController.canAttemptUse(CooldownConfig.forSlotSkill(deps.getEquippedSlot(), activeItemIdForSlot(), key), getStunArg()) then return end
			combatEvent:FireServer({ action = "SkillBegin", key = key, targetPos = aimPos or getCrosshairAimPos(320) })
		end,
		onSkillEnd = function(key: string, aimPos: Vector3?)
			if isGrappleEquippedInSlot3() and (key == "Z" or key == "X") then return end
			combatEvent:FireServer({ action = "Skill", key = key, targetPos = aimPos or getCrosshairAimPos(320) })
		end,
		onDash = performDodgeDash,
		onParry = function()
			if not CooldownHUDController.canAttemptUse("Footwork_Parry", getStunArg()) then return end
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
			if not CooldownHUDController.canAttemptUse("Footwork_FlashStep", getStunArg()) then return end
			local ch = player.Character
			local hrp = if ch then ch:FindFirstChild("HumanoidRootPart") else nil
			local cam = Workspace.CurrentCamera
			local targetPos = aimPos
			if not targetPos and hrp and hrp:IsA("BasePart") and cam then targetPos = hrp.Position + cam.CFrame.LookVector * 65 end
			if targetPos then Remotes.getEvent("FeatureAction"):FireServer({ action = "FlashStep", targetPos = targetPos }) end
		end,
		onCycleSlot = function(dir: number)
			local step = if dir >= 0 then 1 else -1
			local nextSlot = ((deps.getEquippedSlot() - 1 + step) % 4) + 1
			deps.setEquippedSlot(nextSlot)
			combatEvent:FireServer({ action = "SelectHotbar", slot = nextSlot })
		end,
		onToggleAura = function()
			VfxController.playFoley("AuraHum")
			combatEvent:FireServer({ action = "ToggleAura" })
		end,
		onToggleBeastForm = function()
			if hasActiveBeastHerb() and CooldownHUDController.canAttemptUse("Footwork_BeastTransform", nil) then Remotes.getEvent("FeatureAction"):FireServer({ action = "ToggleBeastForm" }) end
		end,
		onToggleInstinct = function()
			VfxController.playFoley("AuraHum")
			combatEvent:FireServer({ action = "ToggleInstinct" })
		end,
		onRaceActive = function()
			if CooldownHUDController.canAttemptUse("Footwork_RaceActive", nil) then Remotes.getEvent("FeatureAction"):FireServer({ action = "RaceActive" }) end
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

	local function dispatchSkillKey(skillKey: string)
		if (skillKey == "Z" or skillKey == "X") and isGrappleEquippedInSlot3() then return end
		if not CooldownHUDController.canAttemptUse(CooldownConfig.forSlotSkill(deps.getEquippedSlot(), activeItemIdForSlot(), skillKey), getStunArg()) then return end
		combatEvent:FireServer({ action = "Skill", key = skillKey, targetPos = getCrosshairAimPos(320) })
	end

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
			if deps.getIsAuthDev() then
				stopSprintIfHeld()
				stopBlockIfHeld()
				HudAndMenus.openModal("DevArsenal")
			end
			return
		end

		if HudAndMenus.isModalOpen() then return end

		if input.KeyCode == Enum.KeyCode.One then
			combatEvent:FireServer({ action = "SelectHotbar", slot = 1 })
		elseif input.KeyCode == Enum.KeyCode.Two then
			combatEvent:FireServer({ action = "SelectHotbar", slot = 2 })
		elseif input.KeyCode == Enum.KeyCode.Three then
			combatEvent:FireServer({ action = "SelectHotbar", slot = 3 })
		elseif input.KeyCode == Enum.KeyCode.Four then
			combatEvent:FireServer({ action = "SelectHotbar", slot = 4 })
		elseif input.KeyCode == Enum.KeyCode.LeftShift or input.KeyCode == Enum.KeyCode.RightShift then
			sprintHeld = true
			combatEvent:FireServer({ action = "SprintStart" })
		elseif input.KeyCode == Enum.KeyCode.B then
			if not blockHeld then
				blockHeld = true
				combatEvent:FireServer({ action = "BlockStart" })
			end
		elseif input.UserInputType == Enum.UserInputType.MouseButton1 then
			if deps.getEquippedSlot() == 3 then
				combatEvent:FireServer({ action = "Melee", targetPos = getCrosshairAimPos(220) })
			else
				combatEvent:FireServer({ action = "Melee" })
			end
		elseif input.KeyCode == Enum.KeyCode.R then
			if not CooldownHUDController.canAttemptUse("Footwork_Parry", getStunArg()) then return end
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
			if not CooldownHUDController.canAttemptUse("Footwork_FlashStep", getStunArg()) then return end
			local ch = player.Character
			local hrp = if ch then ch:FindFirstChild("HumanoidRootPart") else nil
			local cam = Workspace.CurrentCamera
			if hrp and hrp:IsA("BasePart") and cam then Remotes.getEvent("FeatureAction"):FireServer({ action = "FlashStep", targetPos = hrp.Position + cam.CFrame.LookVector * 65 }) end
		elseif input.KeyCode == Enum.KeyCode.H then
			if not CooldownHUDController.canAttemptUse("Footwork_Conqueror", getStunArg()) then return end
			Remotes.getEvent("FeatureAction"):FireServer({ action = "ConquerorBurst" })
		elseif input.KeyCode == Enum.KeyCode.Z then
			dispatchSkillKey("Z")
		elseif input.KeyCode == Enum.KeyCode.X then
			dispatchSkillKey("X")
		elseif input.KeyCode == Enum.KeyCode.C then
			dispatchSkillKey("C")
		elseif input.KeyCode == Enum.KeyCode.V then
			dispatchSkillKey("V")
		elseif input.KeyCode == Enum.KeyCode.F then
			dispatchSkillKey("F")
		elseif input.KeyCode == Enum.KeyCode.G then
			dispatchSkillKey("G")
		elseif input.KeyCode == Enum.KeyCode.Y then
			if hasActiveBeastHerb() and CooldownHUDController.canAttemptUse("Footwork_BeastTransform", nil) then Remotes.getEvent("FeatureAction"):FireServer({ action = "ToggleBeastForm" }) end
		elseif input.KeyCode == Enum.KeyCode.U then
			if CooldownHUDController.canAttemptUse("Footwork_RaceActive", nil) then Remotes.getEvent("FeatureAction"):FireServer({ action = "RaceActive" }) end
		end
	end)

	UserInputService.InputEnded:Connect(function(input: InputObject)
		if input.KeyCode == Enum.KeyCode.LeftShift or input.KeyCode == Enum.KeyCode.RightShift then
			stopSprintIfHeld()
		elseif input.KeyCode == Enum.KeyCode.B then
			stopBlockIfHeld()
		elseif input.UserInputType == Enum.UserInputType.Touch then
			local relFn: (() -> ())? = if grappleControllerRef and type(grappleControllerRef.releaseMobile) == "function" then grappleControllerRef.releaseMobile else nil
			if relFn then relFn() end
		end
	end)

	-- #5 Multi-Jump Air Step
	local airJumpsUsed = 0
	local MAX_AIR_JUMPS = 6
	local lastAirJump = 0
	local AIR_STEP_ENERGY_COST = (CombatConfig :: any).AIR_STEP_ENERGY_COST or 8
	local airStepStateConn: RBXScriptConnection? = nil
	local airStepDestroyConn: RBXScriptConnection? = nil

	local function bindAirStepReset(char: Model?)
		local prevState = airStepStateConn
		if prevState then
			pcall(function() prevState:Disconnect() end)
			airStepStateConn = nil
		end
		local prevDestroy = airStepDestroyConn
		if prevDestroy then
			pcall(function() prevDestroy:Disconnect() end)
			airStepDestroyConn = nil
		end
		if not char or not char.Parent then return end
		local hum = char:FindFirstChildOfClass("Humanoid") or (char:WaitForChild("Humanoid", 5) :: Humanoid?)
		if not hum or not char.Parent or hum.Health <= 0 then return end
		airStepStateConn = hum.StateChanged:Connect(function(_oldState: Enum.HumanoidStateType, newState: Enum.HumanoidStateType)
			if newState == Enum.HumanoidStateType.Landed or newState == Enum.HumanoidStateType.Running or newState == Enum.HumanoidStateType.RunningNoPhysics or newState == Enum.HumanoidStateType.Swimming then airJumpsUsed = 0 end
		end)
		airStepDestroyConn = char.Destroying:Connect(function()
			local sc = airStepStateConn
			if sc then
				pcall(function() sc:Disconnect() end)
				airStepStateConn = nil
			end
			airJumpsUsed = 0
		end)
	end

	if player.Character and player.Character.Parent then task.spawn(bindAirStepReset, player.Character) end
	player.CharacterAdded:Connect(function(newChar: Model)
		task.defer(function()
			if newChar and newChar.Parent and player.Character == newChar then bindAirStepReset(newChar) end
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
		if player:GetAttribute("IsFlying") == true or ch:GetAttribute("IsFlying") == true then return end
		local st = hum:GetState()
		if st == Enum.HumanoidStateType.Freefall or st == Enum.HumanoidStateType.Jumping then
			if player:GetAttribute("AirJumpUnlocked") ~= true then return end
			local now = os.clock()
			local energy = deps.getLocalEnergy()
			if airJumpsUsed < MAX_AIR_JUMPS and (now - lastAirJump) > 0.22 and energy >= AIR_STEP_ENERGY_COST then
				airJumpsUsed += 1
				lastAirJump = now
				deps.setLocalEnergy(math.max(0, energy - AIR_STEP_ENERGY_COST))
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

	-- 22-Flyer Client Flight Controller (Camera-Steered LinearVelocity)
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
		if flightLinearVel and flightOwnerHrp == hrp and flightLinearVel.Parent == hrp then return flightLinearVel end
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
		if player:GetAttribute("IsFlying") ~= true then stopClientFlight() end
	end)
	player.CharacterRemoving:Connect(stopClientFlight)

	RunService.Heartbeat:Connect(function()
		local ch = player.Character
		local hum = if ch then ch:FindFirstChildOfClass("Humanoid") else nil
		local hrp = if ch then ch:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		local cam = Workspace.CurrentCamera
		local isFlying = ch ~= nil and (player:GetAttribute("IsFlying") == true or ch:GetAttribute("IsFlying") == true)
		local isStunned = player:GetAttribute("IsStunned") == true or (ch ~= nil and ch:GetAttribute("IsStunned") == true)

		if not isFlying or isStunned or not hum or not hrp or hum.Health <= 0 or hum.SeatPart or not cam then
			if flightLinearVel then stopClientFlight() end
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

		if moveVec.Magnitude < 0.05 and hum.MoveDirection.Magnitude > 0.05 then
			local flatMove = Vector3.new(hum.MoveDirection.X, 0, hum.MoveDirection.Z)
			local lookY = math.clamp(cam.CFrame.LookVector.Y, -0.75, 0.75)
			moveVec = Vector3.new(flatMove.X, lookY * flatMove.Magnitude, flatMove.Z)
		end

		lv.VectorVelocity = if moveVec.Magnitude > 0.05 then moveVec.Unit * effSpeed else Vector3.zero
	end)

	-- Throttled Procedural Motor6D Animator (< 180 studs, PreRender — ZERO PostSimulation!)
	local ANIM_MAX_DIST = 180
	local ANIM_MIN_DT = 1 / 60

	type CachedMotor = { motor: Motor6D, baseC0: CFrame, name: string, stripIndex: number }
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
			if typeof(sIdx) == "number" then idx = sIdx end
		end
		if idx == 1 then
			local tailNum = tonumber(string.match(inst.Name, "(%d+)$"))
			if tailNum then idx = tailNum end
		end
		table.insert(list, { motor = inst, baseC0 = baseC0, name = inst.Name, stripIndex = idx })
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
		return model:FindFirstChildWhichIsA("BasePart", true)
	end

	local function registerAnimatedRig(inst: Instance, kind: "Npc" | "Beast" | "Pathway")
		if not inst:IsA("Model") or animatedRigs[inst] then return end
		local motors: { CachedMotor } = {}
		for _, desc in ipairs(inst:GetDescendants()) do
			cacheMotor(motors, desc)
		end
		animatedRigs[inst] = {
			model = inst,
			kind = kind,
			root = findRigRoot(inst),
			motors = motors,
			phaseOffset = (string.byte(inst.Name, 1) or 17) * 0.37,
		}
	end

	local function bindRigTag(tag: string, kind: "Npc" | "Beast" | "Pathway")
		for _, inst in ipairs(CollectionService:GetTagged(tag)) do
			registerAnimatedRig(inst, kind)
		end
		CollectionService:GetInstanceAddedSignal(tag):Connect(function(inst: Instance) task.defer(registerAnimatedRig, inst, kind) end)
		CollectionService:GetInstanceRemovedSignal(tag):Connect(function(inst: Instance)
			if inst:IsA("Model") then animatedRigs[inst] = nil end
		end)
	end

	bindRigTag("AnimatedNpcRig", "Npc")
	bindRigTag("AnimatedBeastOverlay", "Beast")
	bindRigTag("AnimatedPathwayAura", "Pathway")

	local animAccum = 0
	local animSig = RunService.PreRender or RunService.RenderStepped
	if animSig then
		animSig:Connect(function(dt: number)
			animAccum += dt
			if animAccum < ANIM_MIN_DT then return end
			animAccum = 0
			local cam = Workspace.CurrentCamera
			local ch = player.Character
			local myHrp = ch and ch:FindFirstChild("HumanoidRootPart") :: BasePart?
			local refPos = if myHrp then myHrp.Position elseif cam then cam.CFrame.Position else nil
			if not refPos then return end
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
				if not root or (root.Position - refPos).Magnitude > ANIM_MAX_DIST then continue end
				if #entry.motors == 0 then
					for _, desc in ipairs(model:GetDescendants()) do
						cacheMotor(entry.motors, desc)
					end
				end

				local ph = entry.phaseOffset
				local vel = root.AssemblyLinearVelocity
				local walkAlpha = math.clamp(Vector2.new(vel.X, vel.Z).Magnitude / 16, 0, 1)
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
							m.C0 = cm.baseC0 * CFrame.Angles(-stride * 0.8 + breath * 0.045, 0, math.rad(-2) + breath * 0.02)
						elseif nm == "RightShoulder" or nm == "Right Shoulder" then
							m.C0 = cm.baseC0 * CFrame.Angles(stride * 0.8 - breath * 0.045, 0, math.rad(2) - breath * 0.02)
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
	end

	return {
		setStasisInputSink = setStasisInputSink,
		stopSprintIfHeld = stopSprintIfHeld,
		stopBlockIfHeld = stopBlockIfHeld,
		canDispatchInputKey = canDispatchInputKey,
		performDodgeDash = performDodgeDash,
		getCrosshairAimPos = getCrosshairAimPos,
	}
end

return MainClientInputBindings
