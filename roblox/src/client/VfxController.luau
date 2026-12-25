--!strict
-- Client-side Roblox-native VFX & Non-Vocal Foley SFX:
--   * 6 distinct Z/X/C/V/F/G skill VFX archetypes (fastMode downgraded for 8GB/mobile)
--   * 40-70ms local hitstop + TarosImpactCC impact frames (gated by not fastMode + 0.25s CD)
--   * Damped RunService:BindToRenderStep camera shake (no fighting while loops!)
--   * Non-vocal Foley SFX pool (zero human voices)
--   * Observation Haki (Instinct) shimmer on CollectionService "FakeWall" parts

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local VfxController = {}

local fastMode = false
local lastImpactFrame = 0
local IMPACT_FRAME_CD = 0.25

-- Verified non-vocal crystalline/air Foley asset (ZERO human voices!)
local NON_VOCAL_SFX_ID = "rbxassetid://9114222045"

local sfxFolder = SoundService:FindFirstChild("TarosFoleyPool") :: Folder?
if not sfxFolder then
	local f = Instance.new("Folder")
	f.Name = "TarosFoleyPool"
	f.Parent = SoundService
	sfxFolder = f
end

local SFX_PRESETS: { [string]: { volume: number, pitchMin: number, pitchMax: number } } = {
	SlashWhoosh = { volume = 0.16, pitchMin = 1.45, pitchMax = 1.72 },
	PowerBombBoom = { volume = 0.34, pitchMin = 0.55, pitchMax = 0.68 },
	ParryClang = { volume = 0.36, pitchMin = 1.65, pitchMax = 1.88 },
	DodgeWhoosh = { volume = 0.14, pitchMin = 1.8, pitchMax = 2.0 },
	BeamCrack = { volume = 0.28, pitchMin = 0.92, pitchMax = 1.08 },
	HeavyImpact = { volume = 0.36, pitchMin = 0.45, pitchMax = 0.56 },
}

local function playFoley(key: string)
	if fastMode or not sfxFolder then return end
	local preset = SFX_PRESETS[key]
	if not preset then return end
	local sound = Instance.new("Sound")
	sound.SoundId = NON_VOCAL_SFX_ID
	sound.Volume = preset.volume
	sound.PlaybackSpeed = preset.pitchMin + math.random() * (preset.pitchMax - preset.pitchMin)
	sound.Parent = sfxFolder
	sound:Play()
	Debris:AddItem(sound, 1.2)
end

-- Singleton ColorCorrectionEffect for anime impact frames
local impactCC = Lighting:FindFirstChild("TarosImpactCC") :: ColorCorrectionEffect?
if not impactCC then
	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "TarosImpactCC"
	cc.Enabled = false
	cc.Parent = Lighting
	impactCC = cc
end

local function triggerImpactFrame()
	if fastMode or not impactCC then return end
	local now = os.clock()
	if now - lastImpactFrame < IMPACT_FRAME_CD then return end
	lastImpactFrame = now

	task.spawn(function()
		impactCC.Contrast = 1.6
		impactCC.Saturation = -1.0
		impactCC.Brightness = 0.18
		impactCC.TintColor = Color3.new(1, 1, 1)
		impactCC.Enabled = true
		task.wait(0.045)
		impactCC.Contrast = 1.15
		impactCC.TintColor = Color3.fromRGB(205, 226, 255)
		task.wait(0.03)
		impactCC.Enabled = false
	end)
end

-- Local 40-70ms micro-hitstop via AnimationTrack:AdjustSpeed(0)
local function triggerHitstop(durationSec: number)
	local dur = math.clamp(durationSec, 0.04, 0.07)
	local char = Players.LocalPlayer and Players.LocalPlayer.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local animator = hum and hum:FindFirstChildOfClass("Animator")
	if not animator then return end

	local paused: { { track: AnimationTrack, speed: number } } = {}
	for _, track in ipairs(animator:GetPlayingAnimationTracks()) do
		table.insert(paused, { track = track, speed = track.Speed })
		track:AdjustSpeed(0)
	end
	if #paused == 0 then return end
	task.delay(dur, function()
		for _, entry in ipairs(paused) do
			if entry.track.IsPlaying then
				entry.track:AdjustSpeed(entry.speed == 0 and 1 or entry.speed)
			end
		end
	end)
end

-- Damped RenderStep camera shaker (smoothly composes overlapping hits)
local shakeTrauma = 0
local shakeMaxIntensity = 0.85
local shakeBound = false

local function ensureShakeBound()
	if shakeBound then return end
	shakeBound = true
	RunService:BindToRenderStep("TarosCameraShake", Enum.RenderPriority.Camera.Value + 1, function(dt: number)
		if shakeTrauma <= 0.001 then
			shakeTrauma = 0
			return
		end
		local cam = Workspace.CurrentCamera
		if cam then
			local mag = shakeTrauma * shakeTrauma * shakeMaxIntensity
			local t = os.clock() * 48
			local ox = math.sin(t * 1.3) * mag
			local oy = math.cos(t * 1.7) * mag
			cam.CFrame = cam.CFrame * CFrame.new(ox, oy, 0)
		end
		shakeTrauma = math.max(0, shakeTrauma - dt * 3.2)
	end)
end

local function addCameraShake(intensity: number, _duration: number?)
	ensureShakeBound()
	local scaled = math.clamp(intensity, 0.05, 1.0)
	shakeTrauma = math.min(1.0, shakeTrauma + scaled)
end

local function spawnRing(position: Vector3, startRadius: number, endRadius: number, color: Color3, duration: number, tiltAngles: CFrame?)
	local part = Instance.new("Part")
	part.Name = "TarosVfxRing"
	part.Shape = Enum.PartType.Cylinder
	part.Anchored = true
	part.CanCollide = false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.Color = color
	part.Transparency = 0.2
	part.Size = Vector3.new(0.28, startRadius * 2, startRadius * 2)
	part.CFrame = CFrame.new(position) * (tiltAngles or CFrame.Angles(0, 0, math.rad(90)))
	part.Parent = Workspace

	TweenService:Create(part, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.12, endRadius * 2, endRadius * 2),
		Transparency = 1,
	}):Play()
	Debris:AddItem(part, duration + 0.05)
end

local function spawnOrbBurst(position: Vector3, startSize: number, endSize: number, color: Color3, duration: number, startTransparency: number?)
	local part = Instance.new("Part")
	part.Name = "TarosVfxOrb"
	part.Shape = Enum.PartType.Ball
	part.Anchored = true
	part.CanCollide = false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.Color = color
	part.Transparency = startTransparency or 0.25
	part.Size = Vector3.new(startSize, startSize, startSize)
	part.Position = position
	part.Parent = Workspace

	TweenService:Create(part, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(endSize, endSize, endSize),
		Transparency = 1,
	}):Play()
	Debris:AddItem(part, duration + 0.05)
end

local function spawnLightningSegments(origin: Vector3, targetPos: Vector3, color: Color3, count: number)
	if fastMode then return end
	local segments = math.clamp(count, 3, 5)
	local pts: { Vector3 } = { origin }
	for i = 1, segments - 1 do
		local t = i / segments
		local jitter = Vector3.new((math.random() - 0.5) * 3.2, (math.random() - 0.5) * 2.4, (math.random() - 0.5) * 3.2)
		table.insert(pts, origin:Lerp(targetPos, t) + jitter)
	end
	table.insert(pts, targetPos)

	for i = 1, #pts - 1 do
		local a, b = pts[i], pts[i + 1]
		local len = math.max(0.2, (b - a).Magnitude)
		local seg = Instance.new("Part")
		seg.Name = "TarosLightningSeg"
		seg.Anchored = true
		seg.CanCollide = false
		seg.CastShadow = false
		seg.Material = Enum.Material.Neon
		seg.Color = if i % 2 == 0 then Color3.new(1, 1, 1) else color
		seg.Size = Vector3.new(0.24, 0.24, len)
		seg.CFrame = CFrame.lookAt(a:Lerp(b, 0.5), b)
		seg.Parent = Workspace
		TweenService:Create(seg, TweenInfo.new(0.22), { Transparency = 1 }):Play()
		Debris:AddItem(seg, 0.25)
	end
end

local function spawnCraterRocks(center: Vector3, radius: number, count: number)
	if fastMode then
		count = math.max(2, math.floor(count * 0.4))
	end
	for i = 1, count do
		local ang = ((i - 1) / count) * math.pi * 2 + (math.random() - 0.5) * 0.35
		local dist = radius * (0.45 + math.random() * 0.35)
		local rock = Instance.new("Part")
		rock.Name = "TarosCraterRock"
		rock.Anchored = true
		rock.CanCollide = false
		rock.CastShadow = false
		rock.Material = Enum.Material.Slate -- BasePart-safe (NEVER Rock!)
		rock.Color = Color3.fromRGB(68, 66, 74)
		local sz = 1.1 + math.random() * 1.4
		rock.Size = Vector3.new(sz, sz * 0.68, sz * 1.2)
		rock.CFrame = CFrame.new(center + Vector3.new(math.cos(ang) * dist, -0.35, math.sin(ang) * dist))
			* CFrame.Angles(math.rad(math.random(-30, 30)), -ang, math.rad(math.random(-25, 25)))
		rock.Parent = Workspace

		TweenService:Create(rock, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			Transparency = 1,
			CFrame = rock.CFrame - Vector3.new(0, 0.8, 0),
		}):Play()
		Debris:AddItem(rock, 0.95)
	end
end

local function spawnSlashArc(position: Vector3, color: Color3, step: number)
	local arc = Instance.new("Part")
	arc.Name = "TarosSlashArc"
	arc.Anchored = true
	arc.CanCollide = false
	arc.CastShadow = false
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
		addCameraShake(0.32, 0.14)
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

-- Public Settings API
function VfxController.setFastMode(enabled: boolean)
	fastMode = enabled == true
	if fastMode and impactCC then
		impactCC.Enabled = false
	end
end

-- Observation Haki (Instinct) shimmer on CollectionService "FakeWall" parts within 180 studs
local fakeWallHighlights: { [BasePart]: Highlight } = {}
local fakeWallOrigTransparency: { [BasePart]: number } = {}

function VfxController.updateFakeWallShimmer(instinctActive: boolean)
	local char = Players.LocalPlayer and Players.LocalPlayer.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?

	if not instinctActive or not hrp then
		for part, hl in pairs(fakeWallHighlights) do
			if hl and hl.Parent then hl:Destroy() end
			fakeWallHighlights[part] = nil
		end
		for part, origT in pairs(fakeWallOrigTransparency) do
			if part and part.Parent then
				part.Transparency = origT
			end
			fakeWallOrigTransparency[part] = nil
		end
		return
	end

	local tagged = CollectionService:GetTagged("FakeWall")
	local pulse = 0.22 + (math.sin(os.clock() * 4.5) * 0.5 + 0.5) * 0.26
	for _, inst in ipairs(tagged) do
		if inst:IsA("BasePart") then
			local dist = (inst.Position - hrp.Position).Magnitude
			if dist <= 180 then
				if fakeWallOrigTransparency[inst] == nil then
					fakeWallOrigTransparency[inst] = inst.Transparency
				end
				inst.Transparency = pulse
				if not fakeWallHighlights[inst] then
					local hl = Instance.new("Highlight")
					hl.Name = "TarosFakeWallShimmer"
					hl.FillTransparency = 0.85
					hl.FillColor = Color3.fromRGB(110, 232, 255)
					hl.OutlineColor = Color3.fromRGB(110, 232, 255)
					hl.OutlineTransparency = 0.1
					hl.DepthMode = Enum.HighlightDepthMode.Occluded
					hl.Parent = inst
					fakeWallHighlights[inst] = hl
				end
			else
				local hl = fakeWallHighlights[inst]
				if hl then
					hl:Destroy()
					fakeWallHighlights[inst] = nil
				end
				if fakeWallOrigTransparency[inst] ~= nil then
					inst.Transparency = fakeWallOrigTransparency[inst]
					fakeWallOrigTransparency[inst] = nil
				end
			end
		end
	end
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
		local rad = if step >= 5 then 8.0 else 4.2
		spawnSlashArc(payload.position, col, step)
		spawnRing(payload.position, 1.4, rad, col, 0.24)
		if payload.shockwave or step >= 5 then
			playFoley("PowerBombBoom")
			triggerHitstop(0.055)
			triggerImpactFrame()
			addCameraShake(0.55, 0.22)
			spawnRing(payload.position, 2.0, 14.5, Color3.fromRGB(255, 198, 72), 0.42)
		else
			playFoley("SlashWhoosh")
		end

	elseif kind == "TelegraphCue" and typeof(payload.position) == "Vector3" then
		local isUnblockable = (payload.telegraphCue == "Unblockable")
		local col = if typeof(payload.color) == "Color3" then payload.color elseif isUnblockable then Color3.fromRGB(255, 46, 58) else Color3.fromRGB(255, 224, 96)
		spawnOrbBurst(payload.position, 0.8, if isUnblockable then 4.5 else 3.2, col, 0.25)

	elseif kind == "ParryStance" and typeof(payload.position) == "Vector3" then
		spawnRing(payload.position, 2.5, 4.8, Color3.fromRGB(255, 224, 96), 0.35)

	elseif kind == "ParryFlash" and typeof(payload.position) == "Vector3" then
		playFoley("ParryClang")
		triggerHitstop(0.06)
		triggerImpactFrame()
		addCameraShake(0.65, 0.25)
		spawnOrbBurst(payload.position, 2.0, 12.0, Color3.fromRGB(255, 232, 112), 0.38)
		spawnRing(payload.position, 2.0, 14.0, Color3.fromRGB(255, 206, 72), 0.42)

	elseif kind == "DodgeFlash" and typeof(payload.position) == "Vector3" then
		playFoley("DodgeWhoosh")
		spawnOrbBurst(payload.position, 1.5, 6.5, Color3.fromRGB(98, 232, 255), 0.28)

	elseif kind == "ImpactBurst" and typeof(payload.position) == "Vector3" then
		local col = if typeof(payload.color) == "Color3" then payload.color else Color3.fromRGB(255, 96, 48)
		local rad = tonumber(payload.radius) or 10
		spawnRing(payload.position, 2.0, rad, col, 0.36)
		if not fastMode then
			spawnOrbBurst(payload.position, 2.0, rad * 0.7, col, 0.3)
		end

	elseif kind == "PathwaySkill" and typeof(payload.targetPos) == "Vector3" then
		local col = if typeof(payload.color) == "Color3" then payload.color else Color3.fromRGB(168, 112, 255)
		local key = payload.skillKey
		local rad = tonumber(payload.radius) or 10
		local origin: Vector3? = if typeof(payload.origin) == "Vector3" then payload.origin else nil

		if key == "Z" and origin then
			-- 1. Projectile: fast Neon sphere + tapered trail beam darting origin -> targetPos
			playFoley("SlashWhoosh")
			local proj = Instance.new("Part")
			proj.Name = "TarosProjZ"
			proj.Shape = Enum.PartType.Ball
			proj.Anchored = true
			proj.CanCollide = false
			proj.CastShadow = false
			proj.Material = Enum.Material.Neon
			proj.Color = col
			proj.Size = Vector3.new(2.0, 2.0, 2.0)
			proj.Position = origin
			proj.Parent = Workspace

			local delta = payload.targetPos - origin
			local dist = math.max(1, delta.Magnitude)
			local trail = Instance.new("Part")
			trail.Name = "TarosProjTrail"
			trail.Anchored = true
			trail.CanCollide = false
			trail.CastShadow = false
			trail.Material = Enum.Material.Neon
			trail.Color = col
			trail.Transparency = 0.35
			trail.Size = Vector3.new(0.45, 0.45, dist)
			trail.CFrame = CFrame.lookAt(origin + delta * 0.5, payload.targetPos)
			trail.Parent = Workspace

			TweenService:Create(proj, TweenInfo.new(0.16, Enum.EasingStyle.Linear), { Position = payload.targetPos, Size = Vector3.new(1.0, 1.0, 1.0) }):Play()
			TweenService:Create(trail, TweenInfo.new(0.24), { Transparency = 1, Size = Vector3.new(0.1, 0.1, dist) }):Play()
			Debris:AddItem(proj, 0.2)
			Debris:AddItem(trail, 0.28)
			task.delay(0.14, function()
				spawnOrbBurst(payload.targetPos, 1.5, rad * 1.1, col, 0.3)
			end)

		elseif key == "X" and origin then
			-- 2. Linear Dash: horizontal speed-ribbon + 3 translucent afterimage ghost cylinders
			playFoley("DodgeWhoosh")
			local delta = payload.targetPos - origin
			local dist = math.max(1, delta.Magnitude)
			local ribbon = Instance.new("Part")
			ribbon.Name = "TarosDashRibbon"
			ribbon.Anchored = true
			ribbon.CanCollide = false
			ribbon.CastShadow = false
			ribbon.Material = Enum.Material.Neon
			ribbon.Color = col
			ribbon.Transparency = 0.28
			ribbon.Size = Vector3.new(2.2, 0.35, dist)
			ribbon.CFrame = CFrame.lookAt(origin + delta * 0.5, payload.targetPos)
			ribbon.Parent = Workspace
			TweenService:Create(ribbon, TweenInfo.new(0.32), { Transparency = 1, Size = Vector3.new(0.4, 0.1, dist) }):Play()
			Debris:AddItem(ribbon, 0.35)

			local ghostCount = if fastMode then 1 else 3
			for i = 1, ghostCount do
				local ghost = Instance.new("Part")
				ghost.Name = "TarosDashGhost"
				ghost.Shape = Enum.PartType.Cylinder
				ghost.Anchored = true
				ghost.CanCollide = false
				ghost.CastShadow = false
				ghost.Material = Enum.Material.Neon
				ghost.Color = col
				ghost.Transparency = 0.48
				ghost.Size = Vector3.new(4.8, 2.2, 2.2)
				ghost.CFrame = CFrame.new(origin:Lerp(payload.targetPos, i / (ghostCount + 1))) * CFrame.Angles(0, 0, math.rad(90))
				ghost.Parent = Workspace
				TweenService:Create(ghost, TweenInfo.new(0.28 + i * 0.05), { Transparency = 1 }):Play()
				Debris:AddItem(ghost, 0.48)
			end
			spawnRing(payload.targetPos, 1.8, rad * 0.85, col, 0.35)

		elseif key == "C" and origin then
			-- 3. Dual Beam: inner white + outer color dual cylinder + jagged lightning bolts
			playFoley("BeamCrack")
			addCameraShake(0.38, 0.2)
			local delta = payload.targetPos - origin
			local dist = math.max(1, delta.Magnitude)
			local cf = CFrame.lookAt(origin + delta * 0.5, payload.targetPos)

			local outer = Instance.new("Part")
			outer.Name = "TarosBeamOuter"
			outer.Anchored = true
			outer.CanCollide = false
			outer.CastShadow = false
			outer.Material = Enum.Material.Neon
			outer.Color = col
			outer.Transparency = 0.25
			outer.Size = Vector3.new(2.2, 2.2, dist)
			outer.CFrame = cf
			outer.Parent = Workspace

			local inner = Instance.new("Part")
			inner.Name = "TarosBeamInner"
			inner.Anchored = true
			inner.CanCollide = false
			inner.CastShadow = false
			inner.Material = Enum.Material.Neon
			inner.Color = Color3.new(1, 1, 1)
			inner.Transparency = 0.1
			inner.Size = Vector3.new(0.85, 0.85, dist)
			inner.CFrame = cf
			inner.Parent = Workspace

			TweenService:Create(outer, TweenInfo.new(0.34), { Transparency = 1, Size = Vector3.new(0.4, 0.4, dist) }):Play()
			TweenService:Create(inner, TweenInfo.new(0.28), { Transparency = 1, Size = Vector3.new(0.15, 0.15, dist) }):Play()
			Debris:AddItem(outer, 0.38)
			Debris:AddItem(inner, 0.32)

			spawnLightningSegments(origin, payload.targetPos, col, 4)
			spawnOrbBurst(payload.targetPos, 2.0, rad * 1.15, col, 0.38)

		elseif key == "V" then
			-- 4. Grab / Slam: expanding shock-cone + ground crack radial wedges + debris puffs
			playFoley("PowerBombBoom")
			addCameraShake(0.48, 0.22)
			spawnRing(payload.targetPos, 2.0, rad, col, 0.42)
			spawnCraterRocks(payload.targetPos, rad * 0.65, 6)
			local cone = Instance.new("Part")
			cone.Name = "TarosSlamCone"
			cone.Shape = Enum.PartType.Cylinder
			cone.Anchored = true
			cone.CanCollide = false
			cone.CastShadow = false
			cone.Material = Enum.Material.Neon
			cone.Color = col
			cone.Transparency = 0.32
			cone.Size = Vector3.new(10, rad * 0.5, rad * 0.5)
			cone.CFrame = CFrame.new(payload.targetPos + Vector3.new(0, 4, 0)) * CFrame.Angles(0, 0, math.rad(90))
			cone.Parent = Workspace
			TweenService:Create(cone, TweenInfo.new(0.38), { Size = Vector3.new(14, rad * 1.5, rad * 1.5), Transparency = 1 }):Play()
			Debris:AddItem(cone, 0.42)

		elseif key == "F" then
			-- 5. AoE Burst: rapid double expanding ring + translucent inner dome sphere
			playFoley("BeamCrack")
			spawnRing(payload.targetPos, 1.8, rad, col, 0.36)
			if not fastMode then
				task.delay(0.06, function()
					spawnRing(payload.targetPos, 2.2, rad * 1.25, Color3.new(1, 1, 1), 0.34)
				end)
			end
			spawnOrbBurst(payload.targetPos, 2.0, rad * 1.2, col, 0.38, 0.55)

		elseif key == "G" then
			-- 6. Giant Heavy Finisher: towering dual-layer pillar + tilted rings + impact frame + crater rocks
			playFoley("HeavyImpact")
			triggerHitstop(0.065)
			triggerImpactFrame()
			addCameraShake(0.85, 0.32)

			local outerPillar = Instance.new("Part")
			outerPillar.Name = "TarosHeavyPillarOuter"
			outerPillar.Shape = Enum.PartType.Cylinder
			outerPillar.Anchored = true
			outerPillar.CanCollide = false
			outerPillar.CastShadow = false
			outerPillar.Material = Enum.Material.Neon
			outerPillar.Color = col
			outerPillar.Transparency = 0.35
			outerPillar.Size = Vector3.new(34, rad * 0.6, rad * 0.6)
			outerPillar.CFrame = CFrame.new(payload.targetPos + Vector3.new(0, 15, 0)) * CFrame.Angles(0, 0, math.rad(90))
			outerPillar.Parent = Workspace

			local innerPillar = Instance.new("Part")
			innerPillar.Name = "TarosHeavyPillarInner"
			innerPillar.Shape = Enum.PartType.Cylinder
			innerPillar.Anchored = true
			innerPillar.CanCollide = false
			innerPillar.CastShadow = false
			innerPillar.Material = Enum.Material.Neon
			innerPillar.Color = Color3.new(1, 1, 1)
			innerPillar.Transparency = 0.15
			innerPillar.Size = Vector3.new(38, rad * 0.28, rad * 0.28)
			innerPillar.CFrame = outerPillar.CFrame
			innerPillar.Parent = Workspace

			TweenService:Create(outerPillar, TweenInfo.new(0.65, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Size = Vector3.new(40, rad * 2.1, rad * 2.1),
				Transparency = 1,
			}):Play()
			TweenService:Create(innerPillar, TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Size = Vector3.new(44, rad * 1.1, rad * 1.1),
				Transparency = 1,
			}):Play()
			Debris:AddItem(outerPillar, 0.7)
			Debris:AddItem(innerPillar, 0.6)

			spawnRing(payload.targetPos, 2.5, rad * 1.2, col, 0.6)
			if not fastMode then
				spawnRing(payload.targetPos + Vector3.new(0, 4, 0), 2.5, rad * 1.3, Color3.new(1, 1, 1), 0.55, CFrame.Angles(math.rad(16), 0, math.rad(78)))
			end
			spawnCraterRocks(payload.targetPos, rad * 0.72, 8)
		end
	end
end

return VfxController
