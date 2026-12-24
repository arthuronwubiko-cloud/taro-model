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

-- Boot Unified Client Controllers
ChatAndOverheadTitleController.init()
HudAndMenus.init()

-- Remote listeners
Remotes.getEvent("StateSync").OnClientEvent:Connect(function(state)
	HudAndMenus.updateState(state)
	if typeof(state) == "table" then
		setSprintFov(state.sprinting == true)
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

UserInputService.InputEnded:Connect(function(input: InputObject)
	if input.KeyCode == Enum.KeyCode.LeftShift or input.KeyCode == Enum.KeyCode.RightShift then
		stopSprintIfHeld()
	end
end)

-- Seamless infinite ocean collision floor following the player X/Z across the expanded First Sea
local clientOceanFloor = Instance.new("Part")
clientOceanFloor.Name = "ClientOceanFloor"
clientOceanFloor.Size = Vector3.new(2048, 4, 2048)
clientOceanFloor.Anchored = true
clientOceanFloor.CanCollide = true
clientOceanFloor.Transparency = 1
clientOceanFloor.CFrame = CFrame.new(0, Islands.OCEAN_Y - 2, 0)
clientOceanFloor.Parent = Workspace

RunService.Heartbeat:Connect(function()
	local ch = player.Character
	local hrp = if ch then ch:FindFirstChild("HumanoidRootPart") else nil
	if hrp and hrp:IsA("BasePart") then
		local p = hrp.Position
		if (Vector2.new(p.X, p.Z) - Vector2.new(clientOceanFloor.Position.X, clientOceanFloor.Position.Z)).Magnitude > 512 then
			clientOceanFloor.CFrame = CFrame.new(p.X, Islands.OCEAN_Y - 2, p.Z)
		end
	end
end)

