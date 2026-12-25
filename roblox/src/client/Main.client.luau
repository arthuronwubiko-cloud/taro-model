--!strict
-- Unified First Sea Client Bootstrap:
--   * Boots ChatAndOverheadTitleController (TextChatService + OverheadTitleGui + Banner) & HudAndMenus (4-Slot Blox-Fruits UX)
--   * Wires 1-4 Hotbar, Screen-Tap/LMB M1, Z/X/C/V/F/G Skills, R Parry, Q Dash, Shift Sprint, J/K Haki, M JourneyMap

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CombatConfig = require(Shared:WaitForChild("CombatConfig"))
local Islands = require(Shared:WaitForChild("Islands"))
local Remotes = require(Shared:WaitForChild("Remotes"))

local VfxController = require(script.Parent:WaitForChild("VfxController"))
local HudAndMenus = require(script.Parent:WaitForChild("HudAndMenus"))
local ChatAndOverheadTitleController = require(script.Parent:WaitForChild("ChatAndOverheadTitleController"))

local player = Players.LocalPlayer
local combatEvent = Remotes.getEvent("CombatAction")
local sprintHeld = false
local lastFovSprint = false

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

local localEnergy = 100
local localInstinctActive = false

-- Boot Unified Client Controllers
ChatAndOverheadTitleController.init()
HudAndMenus.init()

do
	local grappleMod = script.Parent:FindFirstChild("GrappleController")
	if grappleMod then
		local ok, GrappleController = pcall(require, grappleMod)
		if ok and GrappleController and type(GrappleController.init) == "function" then
			GrappleController.init()
		end
	end
end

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
		if typeof(state.instinctActive) == "boolean" then
			localInstinctActive = state.instinctActive
		end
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

Remotes.getEvent("BossState").OnClientEvent:Connect(function(payload)
	HudAndMenus.updateBoss(payload)
end)

Remotes.getEvent("CombatFeedback").OnClientEvent:Connect(function(payload)
	VfxController.handleFeedback(payload)
end)

Remotes.getEvent("OpenStation").OnClientEvent:Connect(function(payload)
	if typeof(payload) == "table" and typeof(payload.station) == "string" then
		stopSprintIfHeld()
		HudAndMenus.openModal(payload.station, payload)
	elseif typeof(payload) == "string" then
		stopSprintIfHeld()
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
	if now - lastLocalDodge < CombatConfig.DODGE_COOLDOWN_SEC then return end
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
	combatEvent:FireServer({ action = "Melee" })
end)

-- Keyboard & Mouse Input Handling
UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
	if gameProcessed then return end

	if input.KeyCode == Enum.KeyCode.Escape then
		HudAndMenus.closeModal()
		return
	elseif input.KeyCode == Enum.KeyCode.M then
		stopSprintIfHeld()
		HudAndMenus.openModal("JourneyMap")
		return
	elseif input.KeyCode == Enum.KeyCode.I then
		stopSprintIfHeld()
		HudAndMenus.openModal("Items")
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

	-- Combat, Parry (R), Dash (Q), Sprint (Shift), Haki (J/K), Skills (Z-G)
	elseif input.KeyCode == Enum.KeyCode.LeftShift or input.KeyCode == Enum.KeyCode.RightShift then
		sprintHeld = true
		combatEvent:FireServer({ action = "SprintStart" })
	elseif input.UserInputType == Enum.UserInputType.MouseButton1 then
		combatEvent:FireServer({ action = "Melee" })
	elseif input.KeyCode == Enum.KeyCode.R then
		combatEvent:FireServer({ action = "Parry" })
	elseif input.KeyCode == Enum.KeyCode.Q then
		performDodgeDash()
	elseif input.KeyCode == Enum.KeyCode.J then
		combatEvent:FireServer({ action = "ToggleBuso" })
	elseif input.KeyCode == Enum.KeyCode.K then
		combatEvent:FireServer({ action = "ToggleInstinct" })
	elseif input.KeyCode == Enum.KeyCode.T then
		-- #6 Flash-Step (Soru / T) toward camera/crosshair direction
		local ch = player.Character
		local hrp = if ch then ch:FindFirstChild("HumanoidRootPart") else nil
		local cam = Workspace.CurrentCamera
		if hrp and hrp:IsA("BasePart") and cam then
			local targetPos = hrp.Position + cam.CFrame.LookVector * 65
			Remotes.getEvent("FeatureAction"):FireServer({ action = "FlashStep", targetPos = targetPos })
		end
	elseif input.KeyCode == Enum.KeyCode.H then
		-- #31 Conqueror's Aura Shockwave Burst (H)
		Remotes.getEvent("FeatureAction"):FireServer({ action = "ConquerorBurst" })
	elseif input.KeyCode == Enum.KeyCode.Z then
		combatEvent:FireServer({ action = "Skill", key = "Z" })
	elseif input.KeyCode == Enum.KeyCode.X then
		combatEvent:FireServer({ action = "Skill", key = "X" })
	elseif input.KeyCode == Enum.KeyCode.C then
		combatEvent:FireServer({ action = "Skill", key = "C" })
	elseif input.KeyCode == Enum.KeyCode.V then
		combatEvent:FireServer({ action = "Skill", key = "V" })
	elseif input.KeyCode == Enum.KeyCode.F then
		combatEvent:FireServer({ action = "Skill", key = "F" })
	elseif input.KeyCode == Enum.KeyCode.G then
		combatEvent:FireServer({ action = "Skill", key = "G" })
	end
end)

-- #5 Multi-Jump Air-Walk (Geppo) with Glowing Expanding Air-Step Rings!
local airJumpsUsed = 0
local MAX_AIR_JUMPS = 6
local lastAirJump = 0
local GEPPO_ENERGY_COST = 6

local function bindGeppoReset(char: Model)
	local hum = char:FindFirstChildOfClass("Humanoid") or char:WaitForChild("Humanoid", 5) :: Humanoid?
	if not hum then return end
	hum.StateChanged:Connect(function(_oldState: Enum.HumanoidStateType, newState: Enum.HumanoidStateType)
		if newState == Enum.HumanoidStateType.Landed
			or newState == Enum.HumanoidStateType.Running
			or newState == Enum.HumanoidStateType.RunningNoPhysics
			or newState == Enum.HumanoidStateType.Swimming
		then
			airJumpsUsed = 0
		end
	end)
end

if player.Character then
	task.spawn(bindGeppoReset, player.Character)
end
player.CharacterAdded:Connect(bindGeppoReset)

local function spawnGeppoRing(pos: Vector3)
	local ring = Instance.new("Part")
	ring.Shape = Enum.PartType.Cylinder
	ring.Size = Vector3.new(0.18, 3.2, 3.2)
	ring.Color = Color3.fromRGB(224, 244, 255)
	ring.Material = Enum.Material.Neon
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
	local hum = if ch then ch:FindFirstChildOfClass("Humanoid") else nil
	local hrp = if ch then ch:FindFirstChild("HumanoidRootPart") else nil
	if not hum or not hrp or not hrp:IsA("BasePart") or hum.Health <= 0 then return end
	local st = hum:GetState()
	if st == Enum.HumanoidStateType.Freefall or st == Enum.HumanoidStateType.Jumping then
		local now = os.clock()
		if airJumpsUsed < MAX_AIR_JUMPS and (now - lastAirJump) > 0.22 and localEnergy >= GEPPO_ENERGY_COST then
			airJumpsUsed += 1
			lastAirJump = now
			localEnergy = math.max(0, localEnergy - GEPPO_ENERGY_COST)
			hrp.AssemblyLinearVelocity = Vector3.new(hrp.AssemblyLinearVelocity.X, 54, hrp.AssemblyLinearVelocity.Z)
			hum:ChangeState(Enum.HumanoidStateType.Jumping)
			spawnGeppoRing(hrp.Position)
		end
	elseif st == Enum.HumanoidStateType.Landed or st == Enum.HumanoidStateType.Running then
		airJumpsUsed = 0
	end
end)

UserInputService.InputEnded:Connect(function(input: InputObject)
	if input.KeyCode == Enum.KeyCode.LeftShift or input.KeyCode == Enum.KeyCode.RightShift then
		stopSprintIfHeld()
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
swimRipple.Color = Color3.fromRGB(186, 232, 255)
swimRipple.Material = Enum.Material.SmoothPlastic
swimRipple.Transparency = 1
swimRipple.Anchored = true
swimRipple.CanCollide = false
swimRipple.CastShadow = false
swimRipple.Parent = Workspace

local isSwimming = false
local lastWaterJump = 0
local WATER_WALK_FRUITS: { [string]: Color3 } = {
	magma = Color3.fromRGB(255, 92, 24),
	ice = Color3.fromRGB(168, 232, 255),
	dark = Color3.fromRGB(78, 36, 128),
	snow = Color3.fromRGB(238, 246, 255),
	ocean = Color3.fromRGB(36, 182, 255),
}

RunService.Heartbeat:Connect(function()
	local ch = player.Character
	local hrp = if ch then ch:FindFirstChild("HumanoidRootPart") else nil
	local hum = if ch then ch:FindFirstChildOfClass("Humanoid") else nil
	if not hrp or not hrp:IsA("BasePart") or not hum or hum.Health <= 0 then
		swimRipple.Transparency = 1
		return
	end

	-- Update Observation Haki (Instinct) shimmer on tagged FakeWalls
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

	-- Respect 0.6s Grapple seawater rescue grace
	local graceUntil = player:GetAttribute("GrappleGraceUntil")
	if typeof(graceUntil) == "number" and (Workspace:GetServerTimeNow() < graceUntil or os.clock() < graceUntil) then
		isSwimming = false
		swimRipple.Transparency = 1
		return
	end

	local activeFruit = player:GetAttribute("ActiveDevilFruitId")
	local waterWalkCol = if typeof(activeFruit) == "string" then WATER_WALK_FRUITS[activeFruit] else nil
	local inWater = p.Y <= Islands.OCEAN_Y + 0.3

	if inWater then
		local now = os.clock()
		if waterWalkCol then
			-- Passive Water-Walker Devil Fruits (Magma, Ice, Dark, Snow, Ocean) glide cleanly over ocean waves
			isSwimming = false
			local targetY = Islands.OCEAN_Y + 2.8
			local vel = hrp.AssemblyLinearVelocity
			hrp.AssemblyLinearVelocity = Vector3.new(vel.X, (targetY - p.Y) * 14, vel.Z)
			swimRipple.Color = waterWalkCol
			swimRipple.Material = Enum.Material.Neon
			swimRipple.Transparency = 0.35
			swimRipple.Size = Vector3.new(0.18, 6.2, 6.2)
			swimRipple.CFrame = CFrame.new(p.X, Islands.OCEAN_Y + 0.08, p.Z) * CFrame.Angles(0, 0, math.rad(90))
		else
			-- Real Swimming Motion: chest-deep buoyancy + Roblox Swimming arm-stroke animation + jump-out hop
			if not isSwimming then
				isSwimming = true
				hum:ChangeState(Enum.HumanoidStateType.Swimming)
			elseif hum:GetState() ~= Enum.HumanoidStateType.Swimming and (now - lastWaterJump) > 0.35 then
				hum:ChangeState(Enum.HumanoidStateType.Swimming)
			end

			if hum.Jump and (now - lastWaterJump) > 0.45 then
				-- Crisp jump out of water onto docks or shores
				lastWaterJump = now
				isSwimming = false
				hum:ChangeState(Enum.HumanoidStateType.Jumping)
				hrp.AssemblyLinearVelocity = Vector3.new(hrp.AssemblyLinearVelocity.X, 48, hrp.AssemblyLinearVelocity.Z)
				swimRipple.Transparency = 1
			else
				local moveDir = hum.MoveDirection
				local swimBonusAttr = player:GetAttribute("SwimBonus")
				local swimBonus = if typeof(swimBonusAttr) == "number" then swimBonusAttr else 0
				local swimSpeed = if moveDir.Magnitude > 0.05 then (24 + swimBonus) else 0
				local bobY = Islands.OCEAN_Y - 1.35 + math.sin(now * 3.4) * 0.24
				local vy = math.clamp((bobY - p.Y) * 10, -18, 22)
				hrp.AssemblyLinearVelocity = Vector3.new(moveDir.X * swimSpeed, vy, moveDir.Z * swimSpeed)

				-- Subtle translucent seafoam water-ripple ring on ocean surface
				local pulse = 4.2 + math.sin(now * 5.2) * 0.8 + (if swimSpeed > 0 then 0.9 else 0)
				swimRipple.Color = Color3.fromRGB(186, 232, 255)
				swimRipple.Material = Enum.Material.SmoothPlastic
				swimRipple.Transparency = 0.68
				swimRipple.Size = Vector3.new(0.08, pulse, pulse)
				swimRipple.CFrame = CFrame.new(p.X, Islands.OCEAN_Y + 0.04, p.Z) * CFrame.Angles(0, 0, math.rad(90))
			end
		end
	else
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
compassArrow.Color = Color3.fromRGB(255, 212, 68)
compassArrow.Material = Enum.Material.Neon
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
	end

	-- #25 Sea Danger Level (0..6) when sailing far into open ocean
	local radial = Vector2.new(pos.X, pos.Z).Magnitude
	local danger = if distToIsland <= nearest.radius + 180 then 0 else math.clamp(math.floor(radial / 4500), 1, 6)
	if danger ~= lastDangerLevel then
		lastDangerLevel = danger
		if danger >= 2 then
			HudAndMenus.showToast(string.format("SEA DANGER LEVEL %d — Uncharted Waters!", danger), Color3.fromRGB(255, 118, 92))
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



