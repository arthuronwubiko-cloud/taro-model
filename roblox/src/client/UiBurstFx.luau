--!strict
-- Late-2026 UI Burst VFX Helper (pcall-guarded ParticleEmitter2D with zero-glow matte Frame fallback)
-- Strict UI laws: RGB <= 217, TextStrokeTransparency = 1, ApplyStrokeMode.Border.
-- Scales particle counts dynamically through ThermalFpsGovernor.getVfxScale().

local TweenService = game:GetService("TweenService")

local ThermalFpsGovernor = require(script.Parent:WaitForChild("ThermalFpsGovernor"))
local TarosStyleSheet = require(script.Parent:WaitForChild("TarosStyleSheet"))

local UiBurstFx = {}

local MATTE_MAX = 217 / 255
local function clampMatte(c: Color3): Color3 return Color3.new(math.min(c.R, MATTE_MAX), math.min(c.G, MATTE_MAX), math.min(c.B, MATTE_MAX)) end

local function scaledCount(baseCount: number): number
	local scale = ThermalFpsGovernor.getVfxScale()
	return math.max(2, math.floor(baseCount * scale + 0.5))
end

local function tryEmit2D(parent: GuiObject, color: Color3, count: number, speedPx: number, lifetimeSec: number): boolean
	local ok = pcall(function()
		local emitter: any = Instance.new("ParticleEmitter2D")
		emitter.Name = "UiBurstEmitter2D"
		emitter.Rate = 0
		emitter.Color = ColorSequence.new(clampMatte(color))
		emitter.Lifetime = NumberRange.new(lifetimeSec * 0.65, lifetimeSec)
		emitter.Speed = NumberRange.new(speedPx * 0.5, speedPx)
		emitter.SpreadAngle = Vector2.new(180, 180)
		emitter.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.08),
			NumberSequenceKeypoint.new(1, 1.0),
		})
		emitter.Parent = parent
		emitter:Emit(count)
		task.delay(lifetimeSec + 0.25, function()
			if emitter and emitter.Parent then emitter:Destroy() end
		end)
	end)
	return ok
end

local function spawnMatteDiamondParticles(parent: GuiObject, color: Color3, count: number, radiusPx: number, durationSec: number)
	if not parent or not parent.Parent then return end
	local col = clampMatte(color)
	local container = Instance.new("Frame")
	container.Name = "UiBurstFallbackContainer"
	container.AnchorPoint = Vector2.new(0.5, 0.5)
	container.Position = UDim2.fromScale(0.5, 0.5)
	container.Size = UDim2.fromScale(1, 1)
	container.BackgroundTransparency = 1
	container.BorderSizePixel = 0
	container.Active = false
	container.ClipsDescendants = false
	container.ZIndex = parent.ZIndex + 8
	container.Parent = parent

	for i = 1, count do
		local angle = ((i - 1) / math.max(1, count)) * math.pi * 2 + ((i % 2) * 0.19)
		local dist = radiusPx * (0.68 + ((i % 3) * 0.16))
		local sz = 5 + (i % 3) * 2
		local chip = Instance.new("Frame")
		chip.Name = "Spark_" .. tostring(i)
		chip.AnchorPoint = Vector2.new(0.5, 0.5)
		chip.Position = UDim2.fromScale(0.5, 0.5)
		chip.Size = UDim2.fromOffset(sz, sz)
		chip.Rotation = 45 + (i * 15)
		TarosStyleSheet.setSemanticFill(chip, col)
		chip.BackgroundTransparency = 0.08
		chip.BorderSizePixel = 0
		chip.Active = false
		chip.ZIndex = container.ZIndex
		chip.Parent = container

		local goalPos = UDim2.new(0.5, math.floor(math.cos(angle) * dist), 0.5, math.floor(math.sin(angle) * dist))
		pcall(
			function()
				TweenService:Create(chip, TweenInfo.new(durationSec, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
					Position = goalPos,
					BackgroundTransparency = 1,
					Size = UDim2.fromOffset(2, 2),
					Rotation = chip.Rotation + 90,
				}):Play()
			end
		)
	end

	task.delay(durationSec + 0.08, function()
		if container and container.Parent then container:Destroy() end
	end)
end

local function spawnMatteRingPulse(parent: GuiObject, color: Color3, durationSec: number)
	if not parent or not parent.Parent then return end
	local col = clampMatte(color)
	local ring = Instance.new("Frame")
	ring.Name = "UiBurstRing"
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	ring.Position = UDim2.fromScale(0.5, 0.5)
	ring.Size = UDim2.fromScale(0.96, 0.96)
	ring.BackgroundTransparency = 1
	ring.BorderSizePixel = 0
	ring.Active = false
	ring.ZIndex = parent.ZIndex + 7
	ring.Parent = parent

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = ring

	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = col
	stroke.Thickness = 2.4
	stroke.Transparency = 0.1
	stroke.Parent = ring

	pcall(function()
		TweenService:Create(ring, TweenInfo.new(durationSec, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Size = UDim2.fromScale(1.18, 1.28),
		}):Play()
		TweenService:Create(stroke, TweenInfo.new(durationSec, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Transparency = 1,
			Thickness = 0.6,
		}):Play()
	end)

	task.delay(durationSec + 0.06, function()
		if ring and ring.Parent then ring:Destroy() end
	end)
end

-- 1. Signature Moment: Power Bomb counter / heavy slash
function UiBurstFx.playPowerBombSlash(parent: GuiObject?)
	if not parent or not parent.Parent then return end
	local crimson = Color3.fromRGB(206, 68, 72)
	local ivory = Color3.fromRGB(216, 206, 184)
	local count = scaledCount(10)

	if not tryEmit2D(parent, crimson, count, 140, 0.36) then spawnMatteDiamondParticles(parent, crimson, count, 48, 0.34) end

	local slash = Instance.new("Frame")
	slash.Name = "PowerBombSlashBar"
	slash.AnchorPoint = Vector2.new(0.5, 0.5)
	slash.Position = UDim2.fromScale(0.15, 0.85)
	slash.Size = UDim2.fromOffset(10, 4)
	slash.Rotation = -28
	TarosStyleSheet.setSemanticFill(slash, ivory)
	slash.BackgroundTransparency = 0.05
	slash.BorderSizePixel = 0
	slash.Active = false
	slash.ZIndex = parent.ZIndex + 9
	slash.Parent = parent

	pcall(
		function()
			TweenService:Create(slash, TweenInfo.new(0.24, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
				Position = UDim2.fromScale(0.55, 0.45),
				Size = UDim2.fromOffset(116, 3),
				BackgroundTransparency = 1,
			}):Play()
		end
	)

	spawnMatteRingPulse(parent, crimson, 0.28)
	task.delay(0.32, function()
		if slash and slash.Parent then slash:Destroy() end
	end)
end

-- 2. Signature Moment: Potion Ready / Apothecary Brew Pulse
function UiBurstFx.playPotionReadyPulse(parent: GuiObject?)
	if not parent or not parent.Parent then return end
	local teal = Color3.fromRGB(78, 194, 178)
	local brass = Color3.fromRGB(212, 180, 84)
	local count = scaledCount(8)

	if not tryEmit2D(parent, teal, count, 90, 0.48) then spawnMatteDiamondParticles(parent, teal, count, 34, 0.44) end
	spawnMatteRingPulse(parent, brass, 0.48)
end

-- 3. Signature Moment: Rank-Up / Pathway Ascension Reveal
function UiBurstFx.playRankUpReveal(parent: GuiObject?)
	if not parent or not parent.Parent then return end
	local gold = Color3.fromRGB(214, 178, 68)
	local pearl = Color3.fromRGB(214, 212, 204)
	local count = scaledCount(14)

	if not tryEmit2D(parent, gold, count, 165, 0.62) then
		spawnMatteDiamondParticles(parent, gold, count, 62, 0.56)
		spawnMatteDiamondParticles(parent, pearl, math.max(2, math.floor(count * 0.5)), 42, 0.48)
	end
	spawnMatteRingPulse(parent, gold, 0.58)
end

return UiBurstFx
