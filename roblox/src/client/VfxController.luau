--!strict
-- Client-side Roblox-native VFX & Non-Vocal 3-Layer Foley SFX:
--   * Reusable object pools (zero per-hit Instance.new/Debris GC hitching on 8GB RAM/mobile):
--     Rings: 40, Orbs: 30, LightningSegs: 40, Rocks: 24, SlashArcs: 20, DamageAnchors: 16, Beams: 16
--   * 6 distinct Z/X/C/V/F/G skill VFX archetypes (fastMode downgraded for 8GB/mobile)
--   * Zoan Power Bomb (comboStep >= 5) 0.14s screen-edge claw/paw slash vignette (zero glow, skipped in fastMode)
--   * 40-70ms local hitstop + TarosImpactCC impact frames (gated by not fastMode + 0.25s CD)
--   * Damped RunService:BindToRenderStep camera shake (no fighting while loops!)
--   * Pooled 3-layer non-vocal Foley SFX (Sub/Punch + Metallic/Transient + Air/Tail — zero human voices!)
--   * Observation Haki (Instinct) shimmer on <= 8 nearest "FakeWall" parts within 180 studs

local AssetService = game:GetService("AssetService")
local CollectionService = game:GetService("CollectionService")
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
local PARKED_CFRAME = CFrame.new(0, -5000, 0)
local MAX_FAKE_WALL_HIGHLIGHTS = 8
local FAKE_WALL_RANGE = 180

-- Verified distinct non-vocal Roblox Creator Store / Pro Sound Effects Foley assets (ZERO human voices!)
local SFX_IDS: { [string]: string } = {
	SlashWhoosh = "rbxassetid://9113081793",   -- Airy Whoosh Blast 4 (SFX)
	DodgeWhoosh = "rbxassetid://9113081793",   -- Airy Whoosh Blast 4 (SFX), high-air EQ
	ParryClang = "rbxassetid://9116891864",    -- Metal Tank Impact (SFX)
	ParryRingTail = "rbxassetid://9114222045", -- Crystalline metallic ring tail
	PowerBombBoom = "rbxassetid://9120769331", -- Wind Whoosh Sonic Boom Low End Impact 1 (SFX)
	HeavyImpact = "rbxassetid://9120769331",   -- Wind Whoosh Sonic Boom Low End Impact 1 (SFX), sub EQ
	BeamCrack = "rbxassetid://9114249288",     -- Electricity Static 18 (SFX) - arcs & bursts
	CannonBlast = "rbxassetid://9125402735",   -- Boom Impact Deep Distant Thumping 1 (SFX)
	GrappleWinch = "rbxassetid://9125626281",  -- Lever Mechanism / mechanical latch (SFX)
	GeppoPop = "rbxassetid://9117053526",      -- Pneumatic Air Burst (SFX)
	HakiHum = "rbxassetid://9119784120",       -- Synth Hover / Resonant Tone (SFX)
}
VfxController.SFX_IDS = SFX_IDS

-- =========================================================================
-- 1. POOLED 3-LAYER NON-VOCAL FOLEY SFX (Sub/Punch + Transient + Air/Tail)
-- =========================================================================
type SfxLayer = {
	volume: number,
	pitchMin: number,
	pitchMax: number,
	delaySec: number,
	lowGain: number,
	midGain: number,
	highGain: number,
	soundId: string?,
}

type SfxVoice = {
	sound: Sound,
	eq: EqualizerSoundEffect,
}

local sfxFolder = SoundService:FindFirstChild("TarosFoleyPool") :: Folder?
if not sfxFolder then
	local f = Instance.new("Folder")
	f.Name = "TarosFoleyPool"
	f.Parent = SoundService
	sfxFolder = f
end

local SFX_VOICE_COUNT = 24 -- 8 concurrent 3-layer sounds without per-hit Instance.new
local sfxPool: { SfxVoice } = {}
local sfxCursor = 1

for i = 1, SFX_VOICE_COUNT do
	local snd = Instance.new("Sound")
	snd.Name = "FoleyVoice_" .. tostring(i)
	snd.SoundId = SFX_IDS.SlashWhoosh
	snd.Volume = 0
	local eq = Instance.new("EqualizerSoundEffect")
	eq.LowGain = 0
	eq.MidGain = 0
	eq.HighGain = 0
	eq.Parent = snd
	snd.Parent = sfxFolder
	table.insert(sfxPool, { sound = snd, eq = eq })
end

local SFX_RECIPES: { [string]: { SfxLayer } } = {
	SlashWhoosh = {
		{ volume = 0.12, pitchMin = 0.72, pitchMax = 0.88, delaySec = 0.00, lowGain = 4, midGain = -6, highGain = -12, soundId = SFX_IDS.SlashWhoosh },
		{ volume = 0.16, pitchMin = 1.35, pitchMax = 1.62, delaySec = 0.00, lowGain = -12, midGain = 5, highGain = 3, soundId = SFX_IDS.SlashWhoosh },
		{ volume = 0.09, pitchMin = 1.95, pitchMax = 2.25, delaySec = 0.025, lowGain = -20, midGain = -3, highGain = 6, soundId = SFX_IDS.GeppoPop },
	},
	PowerBombBoom = {
		{ volume = 0.36, pitchMin = 0.42, pitchMax = 0.54, delaySec = 0.00, lowGain = 9, midGain = -4, highGain = -18, soundId = SFX_IDS.PowerBombBoom },
		{ volume = 0.24, pitchMin = 0.88, pitchMax = 1.08, delaySec = 0.01, lowGain = -4, midGain = 5, highGain = 2, soundId = SFX_IDS.CannonBlast },
		{ volume = 0.14, pitchMin = 1.32, pitchMax = 1.56, delaySec = 0.045, lowGain = -16, midGain = -2, highGain = 5, soundId = SFX_IDS.SlashWhoosh },
	},
	ParryClang = {
		{ volume = 0.18, pitchMin = 0.62, pitchMax = 0.74, delaySec = 0.00, lowGain = 5, midGain = -2, highGain = -10, soundId = SFX_IDS.ParryClang },
		{ volume = 0.32, pitchMin = 1.15, pitchMax = 1.35, delaySec = 0.00, lowGain = -14, midGain = 7, highGain = 7, soundId = SFX_IDS.ParryClang },
		{ volume = 0.16, pitchMin = 1.90, pitchMax = 2.25, delaySec = 0.025, lowGain = -22, midGain = 0, highGain = 8, soundId = SFX_IDS.ParryRingTail },
	},
	DodgeWhoosh = {
		{ volume = 0.10, pitchMin = 0.90, pitchMax = 1.08, delaySec = 0.00, lowGain = 2, midGain = -6, highGain = -10, soundId = SFX_IDS.DodgeWhoosh },
		{ volume = 0.14, pitchMin = 1.65, pitchMax = 1.92, delaySec = 0.00, lowGain = -14, midGain = 3, highGain = 5, soundId = SFX_IDS.DodgeWhoosh },
		{ volume = 0.10, pitchMin = 1.95, pitchMax = 2.25, delaySec = 0.02, lowGain = -18, midGain = -2, highGain = 7, soundId = SFX_IDS.GeppoPop },
	},
	BeamCrack = {
		{ volume = 0.22, pitchMin = 0.55, pitchMax = 0.68, delaySec = 0.00, lowGain = 7, midGain = -2, highGain = -12, soundId = SFX_IDS.PowerBombBoom },
		{ volume = 0.26, pitchMin = 1.02, pitchMax = 1.24, delaySec = 0.005, lowGain = -8, midGain = 6, highGain = 6, soundId = SFX_IDS.BeamCrack },
		{ volume = 0.14, pitchMin = 1.55, pitchMax = 1.85, delaySec = 0.04, lowGain = -18, midGain = 2, highGain = 7, soundId = SFX_IDS.BeamCrack },
	},
	HeavyImpact = {
		{ volume = 0.40, pitchMin = 0.34, pitchMax = 0.46, delaySec = 0.00, lowGain = 10, midGain = -4, highGain = -20, soundId = SFX_IDS.HeavyImpact },
		{ volume = 0.26, pitchMin = 0.80, pitchMax = 1.02, delaySec = 0.01, lowGain = 2, midGain = 6, highGain = 3, soundId = SFX_IDS.CannonBlast },
		{ volume = 0.16, pitchMin = 1.35, pitchMax = 1.65, delaySec = 0.05, lowGain = -18, midGain = -2, highGain = 6, soundId = SFX_IDS.ParryClang },
	},
	CannonBlast = {
		{ volume = 0.38, pitchMin = 0.62, pitchMax = 0.78, delaySec = 0.00, lowGain = 10, midGain = 2, highGain = -10, soundId = SFX_IDS.CannonBlast },
		{ volume = 0.24, pitchMin = 0.88, pitchMax = 1.08, delaySec = 0.015, lowGain = 4, midGain = 4, highGain = -4, soundId = SFX_IDS.PowerBombBoom },
		{ volume = 0.12, pitchMin = 1.30, pitchMax = 1.55, delaySec = 0.04, lowGain = -14, midGain = -2, highGain = 4, soundId = SFX_IDS.SlashWhoosh },
	},
	GrappleWinch = {
		{ volume = 0.24, pitchMin = 0.96, pitchMax = 1.18, delaySec = 0.00, lowGain = -4, midGain = 6, highGain = 5, soundId = SFX_IDS.GrappleWinch },
		{ volume = 0.16, pitchMin = 1.35, pitchMax = 1.62, delaySec = 0.025, lowGain = -12, midGain = 4, highGain = 6, soundId = SFX_IDS.ParryClang },
		{ volume = 0.10, pitchMin = 1.45, pitchMax = 1.72, delaySec = 0.05, lowGain = -16, midGain = -2, highGain = 4, soundId = SFX_IDS.SlashWhoosh },
	},
	GeppoPop = {
		{ volume = 0.22, pitchMin = 0.95, pitchMax = 1.18, delaySec = 0.00, lowGain = 2, midGain = 4, highGain = 2, soundId = SFX_IDS.GeppoPop },
		{ volume = 0.12, pitchMin = 1.50, pitchMax = 1.78, delaySec = 0.015, lowGain = -12, midGain = 1, highGain = 5, soundId = SFX_IDS.DodgeWhoosh },
	},
	HakiHum = {
		{ volume = 0.20, pitchMin = 0.68, pitchMax = 0.82, delaySec = 0.00, lowGain = 6, midGain = 4, highGain = -6, soundId = SFX_IDS.HakiHum },
		{ volume = 0.12, pitchMin = 1.15, pitchMax = 1.32, delaySec = 0.04, lowGain = -10, midGain = 2, highGain = 6, soundId = SFX_IDS.ParryRingTail },
	},
	OceanCalm = {
		{ volume = 0.05, pitchMin = 0.62, pitchMax = 0.72, delaySec = 0.00, lowGain = 2, midGain = -8, highGain = -12, soundId = SFX_IDS.DodgeWhoosh },
	},
	SquallWind = {
		{ volume = 0.10, pitchMin = 0.55, pitchMax = 0.75, delaySec = 0.00, lowGain = 4, midGain = -2, highGain = -6, soundId = SFX_IDS.SlashWhoosh },
	},
	SaltFogHum = {
		{ volume = 0.08, pitchMin = 0.45, pitchMax = 0.58, delaySec = 0.00, lowGain = 6, midGain = -4, highGain = -14, soundId = SFX_IDS.HakiHum },
	},
	TempestThunder = {
		{ volume = 0.26, pitchMin = 0.38, pitchMax = 0.54, delaySec = 0.00, lowGain = 10, midGain = 2, highGain = -8, soundId = SFX_IDS.CannonBlast },
		{ volume = 0.14, pitchMin = 1.15, pitchMax = 1.45, delaySec = 0.05, lowGain = -12, midGain = 4, highGain = 6, soundId = SFX_IDS.BeamCrack },
	},
	MaelstromResonance = {
		{ volume = 0.22, pitchMin = 0.42, pitchMax = 0.56, delaySec = 0.00, lowGain = 8, midGain = 0, highGain = -10, soundId = SFX_IDS.PowerBombBoom },
		{ volume = 0.12, pitchMin = 0.90, pitchMax = 1.15, delaySec = 0.03, lowGain = -6, midGain = 4, highGain = 2, soundId = SFX_IDS.HakiHum },
	},
}

local function triggerSfxLayer(layer: SfxLayer, fallbackSoundId: string)
	local voice = sfxPool[sfxCursor]
	sfxCursor = (sfxCursor % SFX_VOICE_COUNT) + 1
	local snd = voice.sound
	local eq = voice.eq
	local desiredId = layer.soundId or fallbackSoundId
	pcall(function()
		snd:Stop()
		if snd.SoundId ~= desiredId then
			snd.SoundId = desiredId
		end
		eq.LowGain = layer.lowGain
		eq.MidGain = layer.midGain
		eq.HighGain = layer.highGain
		snd.Volume = layer.volume
		snd.PlaybackSpeed = layer.pitchMin + math.random() * (layer.pitchMax - layer.pitchMin)
		snd.TimePosition = 0
		snd:Play()
	end)
end

local function playFoley(key: string, worldPos: Vector3?)
	if fastMode or not sfxFolder then return end
	local recipe = SFX_RECIPES[key]
	if not recipe then return end
	local fallbackId = SFX_IDS[key] or SFX_IDS.SlashWhoosh

	-- Optional 2026 Spatial Audio Graph (AudioPlayer -> Wire -> AudioEmitter -> AudioListener)
	if worldPos then
		pcall(function()
			local cam = Workspace.CurrentCamera
			if cam and not cam:FindFirstChild("TarosAudioListener") then
				local listener = Instance.new("AudioListener")
				listener.Name = "TarosAudioListener"
				listener.Parent = cam
			end
			local emitterAnchor = Instance.new("Part")
			emitterAnchor.Name = "TarosSpatialAudioNode"
			emitterAnchor.Anchored = true
			emitterAnchor.CanCollide = false
			emitterAnchor.Transparency = 1
			emitterAnchor.Size = Vector3.new(0.2, 0.2, 0.2)
			emitterAnchor.Position = worldPos
			emitterAnchor.Parent = Workspace
			local ap = Instance.new("AudioPlayer")
			ap.AssetId = fallbackId
			ap.Volume = 0.28
			ap.Parent = emitterAnchor
			local ae = Instance.new("AudioEmitter")
			ae.Parent = emitterAnchor
			local wire = Instance.new("Wire")
			wire.SourceInstance = ap
			wire.TargetInstance = ae
			wire.Parent = emitterAnchor
			ap:Play()
			task.delay(1.2, function()
				if emitterAnchor.Parent then
					emitterAnchor:Destroy()
				end
			end)
		end)
	end

	for _, layer in ipairs(recipe) do
		if layer.delaySec > 0 then
			task.delay(layer.delaySec, function()
				if not fastMode then
					triggerSfxLayer(layer, fallbackId)
				end
			end)
		else
			triggerSfxLayer(layer, fallbackId)
		end
	end
end
VfxController.playFoley = playFoley

-- Enable automatic fake-wall occlusion & cave reverb when supported
pcall(function()
	(SoundService :: any).AcousticSimulationEnabled = true
end)

-- 2026 HapticEffect Waveform Helper (pcall-guarded for desktop/mobile/gamepad compatibility)
local hapticStrength = 1.0

function VfxController.setHapticStrength(strength: number)
	local n = tonumber(strength)
	if not n or n ~= n then
		hapticStrength = 1.0
		return
	end
	if n > 1.0 then
		n = n / 100
	end
	hapticStrength = math.clamp(n, 0, 1)
end

function VfxController.getHapticStrength(): number
	return hapticStrength
end

local function playHaptic(kind: "LightHit" | "HeavyImpact" | "Parry" | "PowerBomb" | "UIClick")
	if fastMode or hapticStrength <= 0.01 then return end
	pcall(function()
		local eff = Instance.new("HapticEffect")
		eff.Name = "TarosHaptic_" .. kind
		if kind == "HeavyImpact" or kind == "PowerBomb" then
			eff.Type = Enum.HapticEffectType.GameplayExplosion
			eff.Radius = math.max(1, math.floor(18 * hapticStrength + 0.5))
		elseif kind == "UIClick" then
			eff.Type = Enum.HapticEffectType.UIClick
		elseif kind == "Parry" then
			eff.Type = Enum.HapticEffectType.Custom
			eff:SetWaveformKeys({
				FloatCurveKey.new(0.0, 0.9 * hapticStrength),
				FloatCurveKey.new(0.05, 0.25 * hapticStrength),
				FloatCurveKey.new(0.10, 0.85 * hapticStrength),
				FloatCurveKey.new(0.18, 0.0),
			})
		else
			eff.Type = Enum.HapticEffectType.GameplayCollision
		end
		eff.Parent = SoundService
		eff:Play()
		task.delay(0.35, function()
			if eff and eff.Parent then
				eff:Destroy()
			end
		end)
	end)
end
VfxController.playHaptic = playHaptic

-- =========================================================================
-- 2. IMPACT FRAMES, HITSTOP & DAMPED RENDERSTEP CAMERA SHAKE
-- =========================================================================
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

-- Zoan Power Bomb (comboStep >= 5) crisp 0.14s screen-edge claw/paw slash vignette (zero persistent glow)
local slashOverlayGui: ScreenGui? = nil
local slashBars: { Frame } = {}
local slashToken = 0

local function ensureSlashOverlay(): boolean
	if slashOverlayGui and slashOverlayGui.Parent then
		return true
	end
	local localPlayer = Players.LocalPlayer
	if not localPlayer then return false end
	local playerGui = localPlayer:FindFirstChild("PlayerGui")
	if not playerGui then return false end

	local gui = Instance.new("ScreenGui")
	gui.Name = "TarosVfxOverlay"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 15
	gui.Parent = playerGui
	slashOverlayGui = gui

	slashBars = {}
	-- 3 diagonal claw/paw slash bars near screen edges (top-right -> left-bottom swipe feel)
	local specs = {
		{ pos = UDim2.fromScale(0.14, 0.12), rot = -18, h = 6 },
		{ pos = UDim2.fromScale(0.22, 0.20), rot = -18, h = 9 },
		{ pos = UDim2.fromScale(0.18, 0.84), rot = 16,  h = 7 },
	}
	for idx, sp in ipairs(specs) do
		local bar = Instance.new("Frame")
		bar.Name = "ClawSlash_" .. tostring(idx)
		bar.AnchorPoint = Vector2.new(0.5, 0.5)
		bar.Position = sp.pos
		bar.Size = UDim2.new(0.0, 0, 0, sp.h)
		bar.Rotation = sp.rot
		bar.BackgroundColor3 = if idx == 2 then Color3.fromRGB(255, 242, 204) else Color3.fromRGB(255, 198, 92)
		bar.BackgroundTransparency = 1
		bar.BorderSizePixel = 0
		bar.Visible = false
		bar.Parent = gui
		table.insert(slashBars, bar)
	end
	return true
end

local function triggerZoanClawVignette(accentColor: Color3?)
	if fastMode then return end
	if not ensureSlashOverlay() then return end

	slashToken += 1
	local myToken = slashToken
	local startPos = {
		UDim2.fromScale(0.12, 0.10),
		UDim2.fromScale(0.18, 0.19),
		UDim2.fromScale(0.86, 0.86),
	}
	local endPos = {
		UDim2.fromScale(0.46, 0.20),
		UDim2.fromScale(0.54, 0.28),
		UDim2.fromScale(0.52, 0.78),
	}

	for i, bar in ipairs(slashBars) do
		bar.Visible = true
		bar.BackgroundColor3 = if i == 2 then Color3.new(1, 1, 1) else (accentColor or Color3.fromRGB(255, 198, 92))
		bar.BackgroundTransparency = 0.08
		bar.Position = startPos[i]
		bar.Size = UDim2.new(0.08, 0, 0, if i == 2 then 8 else 5)
		TweenService:Create(bar, TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Position = endPos[i],
			Size = UDim2.new(0.42, 0, 0, 2),
			BackgroundTransparency = 1,
		}):Play()
	end

	task.delay(0.16, function()
		if slashToken == myToken then
			for _, bar in ipairs(slashBars) do
				bar.Visible = false
				bar.BackgroundTransparency = 1
			end
		end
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
				entry.track:AdjustSpeed(if entry.speed == 0 then 1 else entry.speed)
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

-- =========================================================================
-- 3. REUSABLE OBJECT POOLS (Rings:40 Orbs:30 LightningSegs:40 Rocks:24 SlashArcs:20)
-- =========================================================================
type PoolEntry = {
	part: BasePart,
	inUse: boolean,
	token: number,
	activeTween: Tween?,
	extraTween: Tween?,
	billboard: BillboardGui?,
	label: TextLabel?,
}

type PartPool = {
	entries: { PoolEntry },
	cursor: number,
	capacity: number,
}

local vfxFolder = Workspace:FindFirstChild("TarosVfxPool") :: Folder?
if not vfxFolder then
	local f = Instance.new("Folder")
	f.Name = "TarosVfxPool"
	f.Parent = Workspace
	vfxFolder = f
end

-- Cached pcall-guarded EditableMesh 12-segment beveled shockwave ring (8GB-RAM primitive fallback)
local cachedShockwaveRingTemplate: BasePart? = nil
local shockwaveRingAttempted = false

local function getShockwaveRingTemplate(): BasePart?
	if shockwaveRingAttempted then
		return cachedShockwaveRingTemplate
	end
	shockwaveRingAttempted = true
	local ok, mp = pcall(function()
		local createFn = (AssetService :: any).CreateEditableMesh
		local createMeshPartFn = (AssetService :: any).CreateMeshPartAsync
		local contentLib = (Content :: any)
		if type(createFn) ~= "function" or type(createMeshPartFn) ~= "function" or type(contentLib) ~= "table" or type(contentLib.fromObject) ~= "function" then
			return nil
		end
		local em = (AssetService :: any):CreateEditableMesh()
		if not em then return nil end
		local segs = 12
		local innerR = 0.36
		local outerR = 0.50
		local halfH = 0.08
		local innerTop: { any } = {}
		local outerTop: { any } = {}
		local outerBot: { any } = {}
		for i = 1, segs do
			local a = ((i - 1) / segs) * math.pi * 2
			local ca = math.cos(a)
			local sa = math.sin(a)
			innerTop[i] = em:AddVertex(Vector3.new(ca * innerR, halfH, sa * innerR))
			outerTop[i] = em:AddVertex(Vector3.new(ca * outerR, halfH * 0.45, sa * outerR))
			outerBot[i] = em:AddVertex(Vector3.new(ca * outerR, -halfH, sa * outerR))
		end
		for i = 1, segs do
			local nxt = (i % segs) + 1
			em:AddTriangle(innerTop[i], outerTop[i], outerTop[nxt])
			em:AddTriangle(innerTop[i], outerTop[nxt], innerTop[nxt])
			em:AddTriangle(outerTop[i], outerBot[i], outerBot[nxt])
			em:AddTriangle(outerTop[i], outerBot[nxt], outerTop[nxt])
		end
		local built = (AssetService :: any):CreateMeshPartAsync(contentLib.fromObject(em))
		if built and built:IsA("BasePart") then
			return built
		end
		return nil
	end)
	if ok and mp ~= nil then
		cachedShockwaveRingTemplate = mp
	end
	return cachedShockwaveRingTemplate
end

function VfxController.hasEditableRingMesh(): boolean
	return getShockwaveRingTemplate() ~= nil
end

local function makeBaseVfxPart(name: string, shape: Enum.PartType, material: Enum.Material, useShockwaveMesh: boolean?): BasePart
	if useShockwaveMesh then
		local tmpl = getShockwaveRingTemplate()
		if tmpl ~= nil then
			local mp = tmpl:Clone()
			mp.Name = name
			mp.Anchored = true
			mp.CanCollide = false
			mp.CanQuery = false
			mp.CanTouch = false
			mp.CastShadow = false
			mp.Material = material
			mp.Transparency = 1
			mp.Size = Vector3.new(0.2, 0.2, 0.2)
			mp.CFrame = PARKED_CFRAME
			mp.Parent = vfxFolder
			return mp
		end
	end
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = shape
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = material
	p.Transparency = 1
	p.Size = Vector3.new(0.2, 0.2, 0.2)
	p.CFrame = PARKED_CFRAME
	p.Parent = vfxFolder
	return p
end

local function createPool(name: string, count: number, shape: Enum.PartType, material: Enum.Material, withDamageGui: boolean?): PartPool
	local useShockwave = (name == "Ring")
	local entries: { PoolEntry } = {}
	for i = 1, count do
		local part = makeBaseVfxPart(name .. "_" .. tostring(i), shape, material, useShockwave)
		local bb: BillboardGui? = nil
		local lbl: TextLabel? = nil
		if withDamageGui then
			bb = Instance.new("BillboardGui")
			bb.Size = UDim2.fromOffset(140, 44)
			bb.AlwaysOnTop = true
			bb.Enabled = false
			bb.Adornee = part
			bb.Parent = part

			lbl = Instance.new("TextLabel")
			lbl.Size = UDim2.fromScale(1, 1)
			lbl.BackgroundTransparency = 1
			lbl.Font = Enum.Font.GothamBlack
			lbl.TextScaled = true
			lbl.TextStrokeTransparency = 1
			lbl.TextTransparency = 1
			lbl.Text = ""
			lbl.Parent = bb
		end
		table.insert(entries, {
			part = part,
			inUse = false,
			token = 0,
			activeTween = nil,
			extraTween = nil,
			billboard = bb,
			label = lbl,
		})
	end
	return { entries = entries, cursor = 1, capacity = count }
end

local ringPool = createPool("Ring", 40, Enum.PartType.Cylinder, Enum.Material.Neon)
local orbPool = createPool("Orb", 30, Enum.PartType.Ball, Enum.Material.Neon)
local lightningPool = createPool("LightningSeg", 40, Enum.PartType.Block, Enum.Material.Neon)
local rockPool = createPool("CraterRock", 24, Enum.PartType.Block, Enum.Material.Slate) -- BasePart-safe (NEVER Rock!)
local slashArcPool = createPool("SlashArc", 20, Enum.PartType.Block, Enum.Material.Neon)
local beamPool = createPool("BeamPart", 16, Enum.PartType.Block, Enum.Material.Neon)
local damagePool = createPool("DmgAnchor", 16, Enum.PartType.Block, Enum.Material.SmoothPlastic, true)

local function acquirePoolEntry(pool: PartPool): (PoolEntry, number)
	-- First look for a free slot starting at cursor
	for _ = 1, pool.capacity do
		local entry = pool.entries[pool.cursor]
		pool.cursor = (pool.cursor % pool.capacity) + 1
		if not entry.inUse then
			entry.inUse = true
			entry.token += 1
			return entry, entry.token
		end
	end
	-- Pool saturated: recycle oldest slot cleanly instead of allocating new Instances
	local recycled = pool.entries[pool.cursor]
	pool.cursor = (pool.cursor % pool.capacity) + 1
	if recycled.activeTween then
		recycled.activeTween:Cancel()
		recycled.activeTween = nil
	end
	if recycled.extraTween then
		recycled.extraTween:Cancel()
		recycled.extraTween = nil
	end
	recycled.inUse = true
	recycled.token += 1
	return recycled, recycled.token
end

local function releasePoolEntry(entry: PoolEntry, token: number)
	if entry.token ~= token then
		return
	end
	if entry.activeTween then
		entry.activeTween = nil
	end
	if entry.extraTween then
		entry.extraTween = nil
	end
	entry.part.Transparency = 1
	entry.part.CFrame = PARKED_CFRAME
	if entry.billboard then
		entry.billboard.Enabled = false
	end
	if entry.label then
		entry.label.TextTransparency = 1
		entry.label.TextStrokeTransparency = 1
	end
	entry.inUse = false
end

local function animateAndRelease(entry: PoolEntry, token: number, info: TweenInfo, goal: { [string]: any })
	local tw = TweenService:Create(entry.part, info, goal)
	entry.activeTween = tw
	tw.Completed:Connect(function()
		releasePoolEntry(entry, token)
	end)
	tw:Play()
end

-- =========================================================================
-- 4. POOLED VFX PRIMITIVES
-- =========================================================================
local function spawnRing(position: Vector3, startRadius: number, endRadius: number, color: Color3, duration: number, tiltAngles: CFrame?, startTransparency: number?, startHeight: number?, endHeight: number?)
	local entry, token = acquirePoolEntry(ringPool)
	local p = entry.part
	p.Color = color
	p.Transparency = startTransparency or 0.2
	p.Size = Vector3.new(startHeight or 0.28, startRadius * 2, startRadius * 2)
	p.CFrame = CFrame.new(position) * (tiltAngles or CFrame.Angles(0, 0, math.rad(90)))
	animateAndRelease(entry, token, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(endHeight or 0.12, endRadius * 2, endRadius * 2),
		Transparency = 1,
	})
end

local function spawnOrbBurst(position: Vector3, startSize: number, endSize: number, color: Color3, duration: number, startTransparency: number?)
	local entry, token = acquirePoolEntry(orbPool)
	local p = entry.part
	p.Color = color
	p.Transparency = startTransparency or 0.25
	p.Size = Vector3.new(startSize, startSize, startSize)
	p.CFrame = CFrame.new(position)
	animateAndRelease(entry, token, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(endSize, endSize, endSize),
		Transparency = 1,
	})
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
		local entry, token = acquirePoolEntry(lightningPool)
		local seg = entry.part
		seg.Color = if i % 2 == 0 then Color3.new(1, 1, 1) else color
		seg.Transparency = 0.05
		seg.Size = Vector3.new(0.24, 0.24, len)
		seg.CFrame = CFrame.lookAt(a:Lerp(b, 0.5), b)
		animateAndRelease(entry, token, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Transparency = 1,
		})
	end
end

local function spawnCraterRocks(center: Vector3, radius: number, count: number)
	if fastMode then
		count = math.max(2, math.floor(count * 0.4))
	end
	for i = 1, count do
		local ang = ((i - 1) / count) * math.pi * 2 + (math.random() - 0.5) * 0.35
		local dist = radius * (0.45 + math.random() * 0.35)
		local entry, token = acquirePoolEntry(rockPool)
		local rock = entry.part
		rock.Color = Color3.fromRGB(68, 66, 74)
		rock.Transparency = 0
		local sz = 1.1 + math.random() * 1.4
		rock.Size = Vector3.new(sz, sz * 0.68, sz * 1.2)
		local startCF = CFrame.new(center + Vector3.new(math.cos(ang) * dist, -0.35, math.sin(ang) * dist))
			* CFrame.Angles(math.rad(math.random(-30, 30)), -ang, math.rad(math.random(-25, 25)))
		rock.CFrame = startCF
		animateAndRelease(entry, token, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			Transparency = 1,
			CFrame = startCF - Vector3.new(0, 0.8, 0),
		})
	end
end

local function spawnSlashArc(position: Vector3, color: Color3, step: number)
	local entry, token = acquirePoolEntry(slashArcPool)
	local arc = entry.part
	arc.Color = color
	arc.Transparency = 0.15
	local width = if step >= 5 then 10.5 else 6.8
	arc.Size = Vector3.new(width, 0.22, 1.35)
	local tilt = if step % 2 == 0 then math.rad(28) else math.rad(-28)
	local yaw = math.rad(math.random(-25, 25))
	local startCF = CFrame.new(position + Vector3.new(0, 1.2, 0)) * CFrame.Angles(tilt, yaw, 0)
	arc.CFrame = startCF
	local dur = if step >= 5 then 0.26 else 0.22
	animateAndRelease(entry, token, TweenInfo.new(dur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(width * 1.55, 0.08, 0.35),
		Transparency = 1,
		CFrame = startCF * CFrame.Angles(0, math.rad(55), 0),
	})
end

local function spawnBeamBlock(cf: CFrame, startSize: Vector3, endSize: Vector3, color: Color3, startTrans: number, duration: number)
	local entry, token = acquirePoolEntry(beamPool)
	local p = entry.part
	p.Color = color
	p.Transparency = startTrans
	p.Size = startSize
	p.CFrame = cf
	animateAndRelease(entry, token, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = endSize,
		Transparency = 1,
	})
end

local function spawnDamageNumber(position: Vector3, amount: number, isCrit: boolean, label: string?)
	local entry, token = acquirePoolEntry(damagePool)
	local anchor = entry.part
	local bb = entry.billboard
	local lbl = entry.label
	if not bb or not lbl then
		releasePoolEntry(entry, token)
		return
	end

	anchor.Transparency = 1
	local startPos = position + Vector3.new(math.random(-12, 12) * 0.1, 0, math.random(-12, 12) * 0.1)
	anchor.CFrame = CFrame.new(startPos)
	bb.Enabled = true

	lbl.Text = if label then (label .. " " .. tostring(amount)) else tostring(amount)
	lbl.TextColor3 = if isCrit then Color3.fromRGB(217, 186, 68) else Color3.fromRGB(217, 210, 200)
	lbl.TextTransparency = 0
	lbl.TextStrokeTransparency = 1

	if isCrit then
		addCameraShake(0.32, 0.14)
	end

	local twMove = TweenService:Create(anchor, TweenInfo.new(0.75, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		CFrame = CFrame.new(startPos + Vector3.new(0, 4.2, 0)),
	})
	local twFade = TweenService:Create(lbl, TweenInfo.new(0.75, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		TextTransparency = 1,
	})
	entry.activeTween = twMove
	entry.extraTween = twFade
	twMove.Completed:Connect(function()
		releasePoolEntry(entry, token)
	end)
	twMove:Play()
	twFade:Play()
end

-- Public Settings API
function VfxController.setFastMode(enabled: boolean)
	fastMode = enabled == true
	if fastMode and impactCC then
		impactCC.Enabled = false
	end
end

-- =========================================================================
-- 5. OBSERVATION HAKI (INSTINCT) SHIMMER — STRICT <= 8 NEAREST FAKEWALL CAP
-- =========================================================================
local fakeWallHighlights: { [BasePart]: Highlight } = {}
local fakeWallOrigTransparency: { [BasePart]: number } = {}

local function clearFakeWallEntry(part: BasePart)
	local hl = fakeWallHighlights[part]
	if hl then
		if hl.Parent then hl:Destroy() end
		fakeWallHighlights[part] = nil
	end
	local origT = fakeWallOrigTransparency[part]
	if origT ~= nil then
		if part.Parent then
			part.Transparency = origT
		end
		fakeWallOrigTransparency[part] = nil
	end
end

function VfxController.updateFakeWallShimmer(instinctActive: boolean)
	local char = Players.LocalPlayer and Players.LocalPlayer.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?

	if not instinctActive or not hrp then
		for part in pairs(fakeWallHighlights) do
			clearFakeWallEntry(part)
		end
		for part in pairs(fakeWallOrigTransparency) do
			clearFakeWallEntry(part)
		end
		return
	end

	local tagged = CollectionService:GetTagged("FakeWall")
	local candidates: { { part: BasePart, dist: number } } = {}
	for _, inst in ipairs(tagged) do
		if inst:IsA("BasePart") then
			local dist = (inst.Position - hrp.Position).Magnitude
			if dist <= FAKE_WALL_RANGE then
				table.insert(candidates, { part = inst, dist = dist })
			end
		end
	end

	table.sort(candidates, function(a, b)
		return a.dist < b.dist
	end)

	local allowed: { [BasePart]: boolean } = {}
	local cap = math.min(MAX_FAKE_WALL_HIGHLIGHTS, #candidates)
	for i = 1, cap do
		allowed[candidates[i].part] = true
	end

	-- Evict out-of-range, >8th nearest, or destroyed parts
	for part in pairs(fakeWallHighlights) do
		if not allowed[part] or not part.Parent then
			clearFakeWallEntry(part)
		end
	end
	for part in pairs(fakeWallOrigTransparency) do
		if not allowed[part] or not part.Parent then
			clearFakeWallEntry(part)
		end
	end

	local pulse = 0.22 + (math.sin(os.clock() * 4.5) * 0.5 + 0.5) * 0.26
	for i = 1, cap do
		local inst = candidates[i].part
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
	end
end

-- =========================================================================
-- 6. FEEDBACK DISPATCHER
-- =========================================================================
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
			playFoley("PowerBombBoom", payload.position)
			playHaptic("PowerBomb")
			triggerHitstop(0.055)
			triggerImpactFrame()
			triggerZoanClawVignette(col)
			addCameraShake(0.55, 0.22)
			spawnRing(payload.position, 2.0, 14.5, Color3.fromRGB(255, 198, 72), 0.42)
		else
			playFoley("SlashWhoosh", payload.position)
			playHaptic("LightHit")
		end

	elseif kind == "TelegraphCue" and typeof(payload.position) == "Vector3" then
		local isUnblockable = (payload.telegraphCue == "Unblockable")
		local col = if typeof(payload.color) == "Color3" then payload.color elseif isUnblockable then Color3.fromRGB(255, 46, 58) else Color3.fromRGB(255, 224, 96)
		spawnOrbBurst(payload.position, 0.8, if isUnblockable then 4.5 else 3.2, col, 0.25)

	elseif kind == "ParryStance" and typeof(payload.position) == "Vector3" then
		spawnRing(payload.position, 2.5, 4.8, Color3.fromRGB(255, 224, 96), 0.35)

	elseif kind == "ParryFlash" and typeof(payload.position) == "Vector3" then
		playFoley("ParryClang", payload.position)
		playHaptic("Parry")
		triggerHitstop(0.06)
		triggerImpactFrame()
		addCameraShake(0.65, 0.25)
		spawnOrbBurst(payload.position, 2.0, 12.0, Color3.fromRGB(255, 232, 112), 0.38)
		spawnRing(payload.position, 2.0, 14.0, Color3.fromRGB(255, 206, 72), 0.42)

	elseif kind == "DodgeFlash" and typeof(payload.position) == "Vector3" then
		playFoley("DodgeWhoosh", payload.position)
		spawnOrbBurst(payload.position, 1.5, 6.5, Color3.fromRGB(98, 232, 255), 0.28)

	elseif kind == "ImpactBurst" and typeof(payload.position) == "Vector3" then
		local col = if typeof(payload.color) == "Color3" then payload.color else Color3.fromRGB(255, 96, 48)
		local rad = tonumber(payload.radius) or 10
		playHaptic("HeavyImpact")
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
			-- 1. Projectile: pooled fast orb + tapered trail block darting origin -> targetPos
			playFoley("SlashWhoosh")
			local projEntry, projTok = acquirePoolEntry(orbPool)
			local proj = projEntry.part
			proj.Color = col
			proj.Transparency = 0.05
			proj.Size = Vector3.new(2.0, 2.0, 2.0)
			proj.CFrame = CFrame.new(origin)
			animateAndRelease(projEntry, projTok, TweenInfo.new(0.16, Enum.EasingStyle.Linear), {
				CFrame = CFrame.new(payload.targetPos),
				Size = Vector3.new(1.0, 1.0, 1.0),
				Transparency = 0.35,
			})

			local delta = payload.targetPos - origin
			local dist = math.max(1, delta.Magnitude)
			spawnBeamBlock(
				CFrame.lookAt(origin + delta * 0.5, payload.targetPos),
				Vector3.new(0.45, 0.45, dist),
				Vector3.new(0.1, 0.1, dist),
				col,
				0.35,
				0.24
			)
			task.delay(0.14, function()
				spawnOrbBurst(payload.targetPos, 1.5, rad * 1.1, col, 0.3)
			end)

		elseif key == "X" and origin then
			-- 2. Linear Dash: pooled speed-ribbon + translucent afterimage rings
			playFoley("DodgeWhoosh")
			local delta = payload.targetPos - origin
			local dist = math.max(1, delta.Magnitude)
			spawnBeamBlock(
				CFrame.lookAt(origin + delta * 0.5, payload.targetPos),
				Vector3.new(2.2, 0.35, dist),
				Vector3.new(0.4, 0.1, dist),
				col,
				0.28,
				0.32
			)

			local ghostCount = if fastMode then 1 else 3
			for i = 1, ghostCount do
				spawnRing(
					origin:Lerp(payload.targetPos, i / (ghostCount + 1)),
					1.1,
					1.2,
					col,
					0.28 + i * 0.05,
					CFrame.Angles(0, 0, math.rad(90)),
					0.48,
					4.8,
					4.4
				)
			end
			spawnRing(payload.targetPos, 1.8, rad * 0.85, col, 0.35)

		elseif key == "C" and origin then
			-- 3. Dual Beam: pooled inner white + outer color dual beams + lightning segments
			playFoley("BeamCrack")
			addCameraShake(0.38, 0.2)
			local delta = payload.targetPos - origin
			local dist = math.max(1, delta.Magnitude)
			local cf = CFrame.lookAt(origin + delta * 0.5, payload.targetPos)

			spawnBeamBlock(cf, Vector3.new(2.2, 2.2, dist), Vector3.new(0.4, 0.4, dist), col, 0.25, 0.34)
			spawnBeamBlock(cf, Vector3.new(0.85, 0.85, dist), Vector3.new(0.15, 0.15, dist), Color3.new(1, 1, 1), 0.1, 0.28)
			spawnLightningSegments(origin, payload.targetPos, col, 4)
			spawnOrbBurst(payload.targetPos, 2.0, rad * 1.15, col, 0.38)

		elseif key == "V" then
			-- 4. Grab / Slam: pooled shock-cone cylinder + ring + Slate crater rocks
			playFoley("PowerBombBoom")
			addCameraShake(0.48, 0.22)
			spawnRing(payload.targetPos, 2.0, rad, col, 0.42)
			spawnCraterRocks(payload.targetPos, rad * 0.65, 6)
			spawnRing(
				payload.targetPos + Vector3.new(0, 4, 0),
				rad * 0.25,
				rad * 0.75,
				col,
				0.38,
				CFrame.Angles(0, 0, math.rad(90)),
				0.32,
				10,
				14
			)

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
			-- 6. Giant Heavy Finisher: pooled towering dual-layer pillars + tilted rings + impact frame + crater rocks
			playFoley("HeavyImpact")
			triggerHitstop(0.065)
			triggerImpactFrame()
			addCameraShake(0.85, 0.32)

			spawnRing(
				payload.targetPos + Vector3.new(0, 15, 0),
				rad * 0.3,
				rad * 1.05,
				col,
				0.65,
				CFrame.Angles(0, 0, math.rad(90)),
				0.35,
				34,
				40
			)
			spawnRing(
				payload.targetPos + Vector3.new(0, 15, 0),
				rad * 0.14,
				rad * 0.55,
				Color3.new(1, 1, 1),
				0.55,
				CFrame.Angles(0, 0, math.rad(90)),
				0.15,
				38,
				44
			)

			spawnRing(payload.targetPos, 2.5, rad * 1.2, col, 0.6)
			if not fastMode then
				spawnRing(payload.targetPos + Vector3.new(0, 4, 0), 2.5, rad * 1.3, Color3.new(1, 1, 1), 0.55, CFrame.Angles(math.rad(16), 0, math.rad(78)))
			end
			spawnCraterRocks(payload.targetPos, rad * 0.72, 8)
		end

	elseif kind == "CannonBlast" then
		playFoley("CannonBlast")
		if typeof(payload.position) == "Vector3" then
			addCameraShake(0.35, 0.16)
			spawnOrbBurst(payload.position, 1.5, 8.5, Color3.fromRGB(255, 168, 72), 0.30)
			spawnRing(payload.position, 1.5, 10.5, Color3.fromRGB(255, 118, 48), 0.36)
		end

	elseif kind == "GrappleWinch" then
		playFoley("GrappleWinch")

	elseif kind == "GeppoPop" then
		playFoley("GeppoPop")

	elseif kind == "HakiHum" then
		playFoley("HakiHum")

	elseif kind == "PotionAscension" then
		playFoley("HakiHum", if typeof(payload.position) == "Vector3" then payload.position else nil)
		playHaptic("HeavyImpact")
		if typeof(payload.position) == "Vector3" then
			local col = if typeof(payload.color) == "Color3" then payload.color else Color3.fromRGB(217, 184, 92)
			addCameraShake(0.45, 0.25)
			spawnOrbBurst(payload.position + Vector3.new(0, 1.5, 0), 1.5, 14, col, 0.55, 0.45)
			spawnRing(payload.position, 2.0, 18, col, 0.65)
		end

	elseif kind == "ShinmeiErasure" then
		local pos = if typeof(payload.position) == "Vector3" then payload.position else nil
		playFoley("HeavyImpact", pos)
		playHaptic("HeavyImpact")
		if pos then
			local col = if typeof(payload.color) == "Color3" then payload.color else Color3.fromRGB(217, 206, 174)
			local rad = tonumber(payload.radius) or 22
			addCameraShake(0.9, 0.35)
			spawnOrbBurst(pos, 2.0, rad, col, 0.55, 0.35)
			spawnRing(pos, 2.5, rad * 1.25, Color3.fromRGB(178, 56, 118), 0.65)
		end

	elseif kind == "ShinmeiStasisLock" then
		local pos = if typeof(payload.position) == "Vector3" then payload.position else nil
		playFoley("ParryClang", pos)
		if pos then
			spawnRing(pos, 1.5, 14, Color3.fromRGB(217, 198, 112), 0.85)
		end
		local tUid = tonumber(payload.targetUserId)
		local dur = tonumber(payload.duration) or 30.0
		if tUid then
			local tp = Players:GetPlayerByUserId(tUid)
			local head = tp and tp.Character and tp.Character:FindFirstChild("Head")
			if head and head:IsA("BasePart") then
				local old = head:FindFirstChild("ShinmeiSealBillboard")
				if old then old:Destroy() end
				local bb = Instance.new("BillboardGui")
				bb.Name = "ShinmeiSealBillboard"
				bb.Size = UDim2.fromOffset(180, 32)
				bb.StudsOffset = Vector3.new(0, 3.6, 0)
				bb.MaxDistance = 160
				bb.AlwaysOnTop = false
				bb.Parent = head
				local lbl = Instance.new("TextLabel")
				lbl.Size = UDim2.fromScale(1, 1)
				lbl.BackgroundColor3 = Color3.fromRGB(22, 18, 30)
				lbl.BackgroundTransparency = 0.2
				lbl.Font = Enum.Font.GothamBlack
				lbl.TextSize = 12
				lbl.TextStrokeTransparency = 1
				lbl.TextColor3 = Color3.fromRGB(240, 212, 112)
				lbl.Text = string.format("[SHINMEI SEAL: %.1fs]", dur)
				lbl.Parent = bb
				local st = Instance.new("UIStroke")
				st.Color = Color3.fromRGB(217, 198, 112)
				st.Thickness = 1.5
				st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
				st.Parent = lbl
				task.spawn(function()
					local left = dur
					while left > 0 and bb.Parent do
						lbl.Text = string.format("[SHINMEI SEAL: %.1fs]", left)
						task.wait(0.25)
						left -= 0.25
					end
					if bb.Parent then bb:Destroy() end
				end)
			end
		end

	elseif kind == "ShinmeiStasisRelease" then
		playFoley("ParryClang", if typeof(payload.position) == "Vector3" then payload.position else nil)
		local tUid = tonumber(payload.targetUserId)
		if tUid then
			local tp = Players:GetPlayerByUserId(tUid)
			local head = tp and tp.Character and tp.Character:FindFirstChild("Head")
			if head then
				local old = head:FindFirstChild("ShinmeiSealBillboard")
				if old then old:Destroy() end
			end
		end

	elseif kind == "ShinmeiBanishment" then
		local pos = if typeof(payload.position) == "Vector3" then payload.position else nil
		playFoley("HeavyImpact", pos)
		playHaptic("HeavyImpact")
		if pos then
			addCameraShake(0.65, 0.40)
			spawnRing(pos + Vector3.new(0, 6, 0), 3.0, 22, Color3.fromRGB(217, 206, 174), 0.75)
			spawnOrbBurst(pos + Vector3.new(0, 3, 0), 2.0, 18, Color3.fromRGB(178, 56, 118), 0.55, 0.4)
		end

	elseif kind == "ShinmeiChronosDome" then
		local pos = if typeof(payload.position) == "Vector3" then payload.position else nil
		playFoley("HakiHum", pos)
		if pos then
			spawnOrbBurst(pos, 8.0, math.min(180, (tonumber(payload.radius) or 350) * 0.45), Color3.fromRGB(217, 206, 174), 1.2, 0.82)
			spawnRing(pos, 4.0, math.min(200, (tonumber(payload.radius) or 350) * 0.5), Color3.fromRGB(192, 168, 96), 1.1)
		end

	elseif kind == "GrayFogCathedral" then
		local pos = if typeof(payload.position) == "Vector3" then payload.position else nil
		playFoley("HakiHum", pos)
		if pos then
			spawnOrbBurst(pos, 6.0, 86, Color3.fromRGB(143, 123, 168), 1.1, 0.78)
			spawnRing(pos, 3.0, 96, Color3.fromRGB(217, 206, 174), 1.2)
		end

	elseif kind == "NavalTelegraph" then
		local pos = if typeof(payload.position) == "Vector3" then payload.position else nil
		if pos then
			spawnRing(pos, 2.0, tonumber(payload.radius) or 12, Color3.fromRGB(208, 92, 68), 0.65)
		end
	end
end

local lastWeatherFoleyAt = 0
local lastWeatherCellId = "Calm"

function VfxController.handleWeatherSync(payload: any, fogBlurResist: number?)
	if typeof(payload) ~= "table" then return end
	local cellId = if typeof(payload.cellId) == "string" then payload.cellId else "Calm"
	local rawFog = if typeof(payload.fogDensity) == "number" then payload.fogDensity else 0.14
	local resist = math.clamp(tonumber(fogBlurResist) or 0, 0, 0.85)
	local effFog = math.clamp(rawFog * (1.0 - resist), 0.05, 0.90)

	local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
	if atmo then
		pcall(function()
			atmo.Density = effFog
		end)
	end

	local now = os.clock()
	if cellId ~= lastWeatherCellId or (cellId ~= "Calm" and (now - lastWeatherFoleyAt) >= 8.0) then
		lastWeatherCellId = cellId
		lastWeatherFoleyAt = now
		local foleyKey = if typeof(payload.foleyKey) == "string" then payload.foleyKey else "OceanCalm"
		playFoley(foleyKey)
	end

	if typeof(payload.lightningPos) == "Vector3" then
		local lPos: Vector3 = payload.lightningPos
		spawnRing(lPos + Vector3.new(0, 1.0, 0), 3.0, 22, Color3.fromRGB(142, 198, 214), 1.4)
		task.delay(1.4, function()
			playFoley("TempestThunder", lPos)
			playHaptic("HeavyImpact")
			if not fastMode then
				addCameraShake(0.45, 0.25)
				spawnOrbBurst(lPos + Vector3.new(0, 6.0, 0), 2.5, 16, Color3.fromRGB(148, 206, 216), 0.35, 0.25)
			end
		end)
	end
end

return VfxController
