--!strict
-- Client-side Roblox-native VFX: Floating Damage Numbers, Melee Arcs, Parry/Dodge Flashes, Pathway Skills

local Debris = game:GetService("Debris")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local VfxController = {}

local function spawnRing(position: Vector3, startRadius: number, endRadius: number, color: Color3, duration: number)
	local part = Instance.new("Part")
	part.Name = "TarosVfxRing"
	part.Shape = Enum.PartType.Cylinder
	part.Anchored = true
	part.CanCollide = false
	part.Material = Enum.Material.Neon
	part.Color = color
	part.Transparency = 0.2
	part.Size = Vector3.new(0.28, startRadius * 2, startRadius * 2)
	part.CFrame = CFrame.new(position) * CFrame.Angles(0, 0, math.rad(90))
	part.Parent = Workspace

	TweenService:Create(part, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.12, endRadius * 2, endRadius * 2),
		Transparency = 1,
	}):Play()

	Debris:AddItem(part, duration + 0.05)
end

local function spawnOrbBurst(position: Vector3, startSize: number, endSize: number, color: Color3, duration: number)
	local part = Instance.new("Part")
	part.Name = "TarosVfxOrb"
	part.Shape = Enum.PartType.Ball
	part.Anchored = true
	part.CanCollide = false
	part.Material = Enum.Material.Neon
	part.Color = color
	part.Transparency = 0.25
	part.Size = Vector3.new(startSize, startSize, startSize)
	part.Position = position
	part.Parent = Workspace

	TweenService:Create(part, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(endSize, endSize, endSize),
		Transparency = 1,
	}):Play()

	Debris:AddItem(part, duration + 0.05)
end

local function cameraShake(intensity: number, duration: number)
	local cam = Workspace.CurrentCamera
	if not cam then return end
	task.spawn(function()
		local elapsed = 0
		while elapsed < duration do
			local dt = task.wait()
			elapsed += dt
			local decay = math.max(0, 1 - (elapsed / duration))
			local ox = (math.random() - 0.5) * 2 * intensity * decay
			local oy = (math.random() - 0.5) * 2 * intensity * decay
			cam.CFrame = cam.CFrame * CFrame.new(ox, oy, 0)
		end
	end)
end

local function spawnSlashArc(position: Vector3, color: Color3, step: number)
	local arc = Instance.new("Part")
	arc.Name = "TarosSlashArc"
	arc.Anchored = true
	arc.CanCollide = false
	arc.Material = Enum.Material.Neon
	arc.Color = color
	arc.Transparency = 0.15
	local width = if step >= 5 then 10.5 else 6.8
	arc.Size = Vector3.new(width, 0.22, 1.35)
	local tilt = if step % 2 == 0 then math.rad(28) else math.rad(-28)
	local yaw = math.rad(math.random(-25, 25))
	arc.CFrame = CFrame.new(position + Vector3.new(0, 1.2, 0)) * CFrame.Angles(tilt, yaw, 0)
	arc.Parent = Workspace

	TweenService:Create(arc, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(width * 1.55, 0.08, 0.35),
		Transparency = 1,
		CFrame = arc.CFrame * CFrame.Angles(0, math.rad(55), 0),
	}):Play()
	Debris:AddItem(arc, 0.26)
end

local function spawnDamageNumber(position: Vector3, amount: number, isCrit: boolean, label: string?)
	local anchor = Instance.new("Part")
	anchor.Name = "DmgAnchor"
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.Transparency = 1
	anchor.Size = Vector3.new(0.2, 0.2, 0.2)
	anchor.Position = position + Vector3.new(math.random(-12, 12) * 0.1, 0, math.random(-12, 12) * 0.1)
	anchor.Parent = Workspace

	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(140, 44)
	bb.AlwaysOnTop = true
	bb.Adornee = anchor
	bb.Parent = anchor

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.GothamBlack
	lbl.TextScaled = true
	lbl.TextStrokeTransparency = 0.65
	if label then
		lbl.Text = label .. " " .. tostring(amount)
	else
		lbl.Text = tostring(amount)
	end
	lbl.TextColor3 = if isCrit then Color3.fromRGB(255, 218, 76) else Color3.fromRGB(255, 244, 232)
	lbl.Parent = bb

	if isCrit then
		cameraShake(0.32, 0.14)
	end

	TweenService:Create(anchor, TweenInfo.new(0.75, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Position = anchor.Position + Vector3.new(0, 4.2, 0),
	}):Play()
	TweenService:Create(lbl, TweenInfo.new(0.75, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		TextTransparency = 1,
		TextStrokeTransparency = 1,
	}):Play()

	Debris:AddItem(anchor, 0.8)
end

function VfxController.handleFeedback(payload: any)
	if typeof(payload) ~= "table" then
		return
	end
	local kind = payload.kind

	if kind == "DamageNumber" and typeof(payload.position) == "Vector3" then
		spawnDamageNumber(payload.position, tonumber(payload.amount) or 0, payload.isCrit == true, payload.label)

	elseif kind == "MeleeSwing" and typeof(payload.position) == "Vector3" then
		local col = if typeof(payload.color) == "Color3" then payload.color else Color3.fromRGB(235, 210, 140)
		local step = tonumber(payload.comboStep) or 1
		local rad = if step >= 5 then 7.5 else 4.2
		spawnSlashArc(payload.position, col, step)
		spawnRing(payload.position, 1.4, rad, col, 0.24)
		if payload.shockwave then
			cameraShake(0.45, 0.18)
			spawnRing(payload.position, 2.0, 14.0, Color3.fromRGB(255, 198, 72), 0.42)
		end

	elseif kind == "ParryStance" and typeof(payload.position) == "Vector3" then
		spawnRing(payload.position, 2.5, 4.8, Color3.fromRGB(255, 224, 96), 0.35)

	elseif kind == "ParryFlash" and typeof(payload.position) == "Vector3" then
		cameraShake(0.55, 0.22)
		spawnOrbBurst(payload.position, 2.0, 12.0, Color3.fromRGB(255, 232, 112), 0.38)
		spawnRing(payload.position, 2.0, 14.0, Color3.fromRGB(255, 206, 72), 0.42)

	elseif kind == "DodgeFlash" and typeof(payload.position) == "Vector3" then
		spawnOrbBurst(payload.position, 1.5, 6.5, Color3.fromRGB(98, 232, 255), 0.28)

	elseif kind == "ImpactBurst" and typeof(payload.position) == "Vector3" then
		local col = if typeof(payload.color) == "Color3" then payload.color else Color3.fromRGB(255, 96, 48)
		local rad = tonumber(payload.radius) or 10
		spawnRing(payload.position, 2.0, rad, col, 0.36)
		spawnOrbBurst(payload.position, 2.0, rad * 0.7, col, 0.3)

	elseif kind == "PathwaySkill" and typeof(payload.targetPos) == "Vector3" then
		local col = if typeof(payload.color) == "Color3" then payload.color else Color3.fromRGB(168, 112, 255)
		local key = payload.skillKey
		local rad = tonumber(payload.radius) or 10

		if key == "Z" and typeof(payload.origin) == "Vector3" then
			local delta = payload.targetPos - payload.origin
			local dist = math.max(1, delta.Magnitude)
			local beam = Instance.new("Part")
			beam.Anchored = true
			beam.CanCollide = false
			beam.Material = Enum.Material.Neon
			beam.Color = col
			beam.Size = Vector3.new(0.85, 0.85, dist)
			beam.CFrame = CFrame.lookAt(payload.origin + delta * 0.5, payload.targetPos)
			beam.Parent = Workspace
			TweenService:Create(beam, TweenInfo.new(0.28), { Transparency = 1, Size = Vector3.new(0.15, 0.15, dist) }):Play()
			Debris:AddItem(beam, 0.32)
			spawnOrbBurst(payload.targetPos, 1.5, rad * 1.4, col, 0.35)

		elseif key == "X" then
			spawnRing(payload.targetPos, 2.0, rad, col, 0.45)
			spawnOrbBurst(payload.targetPos, 2.0, rad * 0.9, col, 0.38)

		elseif key == "C" then
			-- Towering Domain Burst Pillar
			local pillar = Instance.new("Part")
			pillar.Shape = Enum.PartType.Cylinder
			pillar.Anchored = true
			pillar.CanCollide = false
			pillar.Material = Enum.Material.Neon
			pillar.Color = col
			pillar.Transparency = 0.35
			pillar.Size = Vector3.new(28, rad * 0.6, rad * 0.6)
			pillar.CFrame = CFrame.new(payload.targetPos + Vector3.new(0, 12, 0)) * CFrame.Angles(0, 0, math.rad(90))
			pillar.Parent = Workspace
			TweenService:Create(pillar, TweenInfo.new(0.65, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Size = Vector3.new(32, rad * 2, rad * 2),
				Transparency = 1,
			}):Play()
			Debris:AddItem(pillar, 0.7)
			spawnRing(payload.targetPos, 2.5, rad, col, 0.6)
		end
	end
end

return VfxController
