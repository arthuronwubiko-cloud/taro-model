--!strict
-- Main Client Bootstrap: Combat Controls (LMB/F/Q/H/Z/X/C), Dodge Physics, HUD & Modal Wiring

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CombatConfig = require(Shared:WaitForChild("CombatConfig"))
local Remotes = require(Shared:WaitForChild("Remotes"))

local VfxController = require(script.Parent:WaitForChild("VfxController"))
local HudAndMenus = require(script.Parent:WaitForChild("HudAndMenus"))

local player = Players.LocalPlayer
local combatEvent = Remotes.getEvent("CombatAction")

HudAndMenus.init()

-- Remote listeners
Remotes.getEvent("StateSync").OnClientEvent:Connect(function(state)
	HudAndMenus.updateState(state)
end)

Remotes.getEvent("BossState").OnClientEvent:Connect(function(payload)
	HudAndMenus.updateBoss(payload)
end)

Remotes.getEvent("CombatFeedback").OnClientEvent:Connect(function(payload)
	VfxController.handleFeedback(payload)
end)

Remotes.getEvent("OpenStation").OnClientEvent:Connect(function(stationKey)
	if typeof(stationKey) == "string" then
		HudAndMenus.openModal(stationKey)
	end
end)

Remotes.getEvent("ToastMessage").OnClientEvent:Connect(function(payload)
	if typeof(payload) == "table" and typeof(payload.text) == "string" then
		HudAndMenus.showToast(payload.text, payload.color)
	end
end)

-- Smooth client-side Dodge Roll impulse on player's own Roblox avatar
local lastLocalDodge = 0
local function performDodgeDash()
	local now = os.clock()
	if now - lastLocalDodge < CombatConfig.DODGE_COOLDOWN_SEC then
		return
	end
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hum or not hrp or hum.Health <= 0 then
		return
	end

	lastLocalDodge = now
	combatEvent:FireServer({ action = "Dodge" })

	local dir = hum.MoveDirection
	if dir.Magnitude < 0.1 then
		dir = hrp.CFrame.LookVector
	end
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

-- Input Handling
UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
	if gameProcessed then
		return
	end

	-- Menu Hotkeys
	if input.KeyCode == Enum.KeyCode.P then
		HudAndMenus.openModal("Pathways")
		return
	elseif input.KeyCode == Enum.KeyCode.K then
		HudAndMenus.openModal("SkillTree")
		return
	elseif input.KeyCode == Enum.KeyCode.B then
		HudAndMenus.openModal("Forge")
		return
	elseif input.KeyCode == Enum.KeyCode.Escape then
		HudAndMenus.closeModal()
		return
	end

	-- Block combat inputs while a modal UI is open
	if HudAndMenus.isModalOpen() then
		return
	end

	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		combatEvent:FireServer({ action = "Melee" })
	elseif input.KeyCode == Enum.KeyCode.F then
		combatEvent:FireServer({ action = "Parry" })
	elseif input.KeyCode == Enum.KeyCode.Q then
		performDodgeDash()
	elseif input.KeyCode == Enum.KeyCode.H then
		combatEvent:FireServer({ action = "ToggleAura" })
	elseif input.KeyCode == Enum.KeyCode.Z then
		combatEvent:FireServer({ action = "SkillZ" })
	elseif input.KeyCode == Enum.KeyCode.X then
		combatEvent:FireServer({ action = "SkillX" })
	elseif input.KeyCode == Enum.KeyCode.C then
		combatEvent:FireServer({ action = "SkillC" })
	end
end)
