--!strict
-- Client-side Roblox-native VFX Dispatcher & Feedback Orchestrator
--   * Delegates non-vocal spatial audio & haptics to SpatialAudioPool.luau
--   * Delegates reusable part pools & EditableMesh templates to VfxParticlePools.luau
--   * Forwards camera shake trauma to CombatCameraController (with rotational fallback)
--   * 6 distinct Z/X/C/V/F/G skill VFX archetypes (fastMode downgraded for 8GB/mobile)
--   * Beast Power Bomb (comboStep >= 5) 0.14s screen-edge claw/paw slash vignette
--   * Impact frames (TarosImpactCC, matte RGB <= 217, gated by fastMode + 0.25s CD)
--   * Foresight shimmer on <= 8 nearest "FakeWall" parts within 180 studs
--   * Matte AmberRing / CrimsonWedge boss ground telegraphs (0 Neon, RGB <= 217)
--   * ZERO PostSimulation visual bindings, ZERO legacy Sound instances!

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local SpatialAudioPool = require(script.Parent:WaitForChild("SpatialAudioPool"))
local VfxParticlePools = require(script.Parent:WaitForChild("VfxParticlePools"))

local TarosStyleSheet: any = nil
do
	local mod = script.Parent and script.Parent:FindFirstChild("TarosStyleSheet")
	if mod then
		local ok, loaded = pcall(require, mod)
		if ok then TarosStyleSheet = loaded end
	end
end

local VfxController = {}

local SLASH_CLASSES = { "TarosSlashLight", "TarosSlashGold" }
local IMPACT_FRAME_CD = 0.25
local MAX_FAKE_WALL_HIGHLIGHTS = 8
local FAKE_WALL_RANGE = 180

local fastMode = false
local lastImpactFrame = 0

local function styleTag(inst: Instance?, cls: string)
	if TarosStyleSheet and type(TarosStyleSheet.tag) == "function" then pcall(TarosStyleSheet.tag, inst, cls) end
end

local function styleSetClass(inst: Instance?, cls: string, group: { string }?)
	if TarosStyleSheet and type(TarosStyleSheet.setClass) == "function" then pcall(TarosStyleSheet.setClass, inst, cls, group) end
end

local function styleSetFill(inst: Instance?, color: Color3?)
	if TarosStyleSheet and type(TarosStyleSheet.setSemanticFill) == "function" then pcall(TarosStyleSheet.setSemanticFill, inst, color) end
end

local function clampMatteRgb(c: Color3): Color3 return Color3.fromRGB(math.clamp(math.floor(c.R * 255 + 0.5), 0, 217), math.clamp(math.floor(c.G * 255 + 0.5), 0, 217), math.clamp(math.floor(c.B * 255 + 0.5), 0, 217)) end

-- =========================================================================
-- 1. AUDIO & POOL RE-EXPORTS (preserves 100% API compatibility)
-- =========================================================================
VfxController.getAudioCatalog = SpatialAudioPool.getAudioCatalog
VfxController.SFX_IDS = SpatialAudioPool.SFX_IDS
VfxController.TONE_PROFILES = SpatialAudioPool.TONE_PROFILES
VfxController.playFoley = SpatialAudioPool.playFoley
VfxController.playHaptic = SpatialAudioPool.playHaptic
VfxController.setHapticStrength = SpatialAudioPool.setHapticStrength
VfxController.getHapticStrength = SpatialAudioPool.getHapticStrength

VfxController.flushBulkMoves = VfxParticlePools.flushBulkMoves
VfxController.spawnImpactCrater = VfxParticlePools.spawnImpactCrater
VfxController.buildFacetedHerbPod = VfxParticlePools.buildFacetedHerbPod
VfxController.hasEditableRingMesh = VfxParticlePools.hasEditableRingMesh

local playFoley = SpatialAudioPool.playFoley
local playHaptic = SpatialAudioPool.playHaptic
local spawnRing = VfxParticlePools.spawnRing
local spawnOrbBurst = VfxParticlePools.spawnOrbBurst
local spawnLightningSegments = VfxParticlePools.spawnLightningSegments
local spawnCraterRocks = VfxParticlePools.spawnCraterRocks
local spawnSlashArc = VfxParticlePools.spawnSlashArc
local spawnBeamBlock = VfxParticlePools.spawnBeamBlock
local spawnDamageNumber = VfxParticlePools.spawnDamageNumber
local spawnImpactCrater = VfxParticlePools.spawnImpactCrater

-- =========================================================================
-- 2. IMPACT FRAMES, HITSTOP & ROTATIONAL CAMERA TRAUMA
-- =========================================================================
pcall(function()
	local cam = Workspace.CurrentCamera
	if cam then
		for _, child in ipairs(cam:GetChildren()) do
			if child:IsA("BloomEffect") or child:IsA("SunRaysEffect") or (child:IsA("ColorCorrectionEffect") and child.Name ~= "TarosImpactCC" and child.Name ~= "TarosLunarCC" and child.Name ~= "TarosMarqueeTintCC") then child:Destroy() end
		end
	end
end)

local impactCC = Lighting:FindFirstChild("TarosImpactCC") :: ColorCorrectionEffect?
if not impactCC then
	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "TarosImpactCC"
	cc.Enabled = false
	cc.Parent = Lighting
	impactCC = cc
end

local function triggerImpactFrame()
	local cc = impactCC
	if fastMode or not cc then return end
	local now = os.clock()
	if now - lastImpactFrame < IMPACT_FRAME_CD then return end
	lastImpactFrame = now

	task.spawn(function()
		cc.Contrast = 0.85
		cc.Saturation = -0.85
		cc.Brightness = 0.02
		cc.TintColor = Color3.fromRGB(217, 217, 217)
		cc.Enabled = true
		task.wait(0.045)
		cc.Contrast = 0.45
		cc.Brightness = 0.01
		cc.TintColor = Color3.fromRGB(205, 212, 217)
		task.wait(0.03)
		cc.Brightness = 0
		cc.Enabled = false
	end)
end

-- Beast Power Bomb (comboStep >= 5) crisp 0.14s screen-edge claw/paw slash vignette
local slashOverlayGui: ScreenGui? = nil
local slashBars: { Frame } = {}
local slashToken = 0

local function ensureSlashOverlay(): boolean
	if slashOverlayGui and slashOverlayGui.Parent then return true end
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
	local specs = {
		{ pos = UDim2.fromScale(0.14, 0.12), rot = -18, h = 6 },
		{ pos = UDim2.fromScale(0.22, 0.20), rot = -18, h = 9 },
		{ pos = UDim2.fromScale(0.18, 0.84), rot = 16, h = 7 },
	}
	for idx, sp in ipairs(specs) do
		local bar = Instance.new("Frame")
		bar.Name = "ClawSlash_" .. tostring(idx)
		bar.AnchorPoint = Vector2.new(0.5, 0.5)
		bar.Position = sp.pos
		bar.Size = UDim2.new(0.0, 0, 0, sp.h)
		bar.Rotation = sp.rot
		bar.BackgroundTransparency = 1
		bar.BorderSizePixel = 0
		bar.Visible = false
		bar.Parent = gui
		if TarosStyleSheet then
			styleSetClass(bar, if idx == 2 then "TarosSlashLight" else "TarosSlashGold", SLASH_CLASSES)
		else
			bar.BackgroundColor3 = if idx == 2 then Color3.fromRGB(217, 212, 198) else Color3.fromRGB(217, 186, 92)
		end
		table.insert(slashBars, bar)
	end
	return true
end

local function triggerBeastClawVignette(accentColor: Color3?)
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
		if TarosStyleSheet then
			if i == 2 then
				styleSetClass(bar, "TarosSlashLight", SLASH_CLASSES)
			elseif accentColor then
				styleSetFill(bar, accentColor)
			else
				styleSetClass(bar, "TarosSlashGold", SLASH_CLASSES)
			end
		else
			bar.BackgroundColor3 = if i == 2 then Color3.fromRGB(217, 217, 217) else (accentColor or Color3.fromRGB(217, 186, 92))
		end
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

-- Local micro-hitstop fallback (forwards to AnimationController when loaded)
local function triggerHitstop(durationSec: number)
	local dur = math.clamp(durationSec, 0.008, 0.11)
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
			if entry.track.IsPlaying then entry.track:AdjustSpeed(if entry.speed == 0 then 1 else entry.speed) end
		end
	end)
end

-- Rotational Perlin fallback shaker (used only if CombatCameraController global handle is unavailable)
local shakeTrauma = 0
local shakeBound = false
local shakeLastClock = os.clock()

local function ensureShakeBound()
	if shakeBound then return end
	shakeBound = true
	pcall(function()
		RunService:BindToRenderStep("TarosCameraShake", Enum.RenderPriority.Camera.Value + 1, function(_dt: number)
			local now = os.clock()
			local wallDt = math.clamp(now - shakeLastClock, 0, 0.1)
			shakeLastClock = now
			if shakeTrauma <= 0.001 then
				shakeTrauma = 0
				return
			end
			local cam = Workspace.CurrentCamera
			if cam then
				local mag = shakeTrauma * shakeTrauma
				local t = now * 24
				local rx = math.rad(math.noise(t, 1.3, 0.1) * 2.8 * mag)
				local ry = math.rad(math.noise(t, 7.9, 2.5) * 2.8 * mag)
				local rz = math.rad(math.noise(t, 13.4, 5.2) * 2.0 * mag)
				cam.CFrame = cam.CFrame * CFrame.Angles(rx, ry, rz)
			end
			shakeTrauma = math.max(0, shakeTrauma - wallDt * 1.5)
		end)
	end)
end

local function addCameraShake(intensity: number, _duration: number?)
	local scaled = math.clamp(intensity, 0.05, 1.0)
	local camCtrl = (_G :: any).TarosCombatCamera
	if type(camCtrl) == "table" and type(camCtrl.addTrauma) == "function" then
		pcall(camCtrl.addTrauma, scaled)
		return
	end
	ensureShakeBound()
	shakeTrauma = math.min(1.0, shakeTrauma + scaled)
end

VfxParticlePools.setCameraShakeCallback(addCameraShake)

function VfxController.setFastMode(enabled: boolean)
	fastMode = enabled == true
	SpatialAudioPool.setFastMode(fastMode)
	VfxParticlePools.setFastMode(fastMode)
	if fastMode and impactCC then impactCC.Enabled = false end
end

-- =========================================================================
-- 3. FORESIGHT SHIMMER — STRICT <= 8 NEAREST FAKEWALL CAP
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
		if part.Parent then part.Transparency = origT end
		fakeWallOrigTransparency[part] = nil
	end
end

function VfxController.updateFakeWallShimmer(foresightActive: boolean)
	local char = Players.LocalPlayer and Players.LocalPlayer.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?

	if not foresightActive or not hrp then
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
			if dist <= FAKE_WALL_RANGE then table.insert(candidates, { part = inst, dist = dist }) end
		end
	end

	table.sort(candidates, function(a: { part: BasePart, dist: number }, b: { part: BasePart, dist: number }): boolean return a.dist < b.dist end)

	local allowed: { [BasePart]: boolean } = {}
	local cap = math.min(MAX_FAKE_WALL_HIGHLIGHTS, #candidates)
	for i = 1, cap do
		allowed[candidates[i].part] = true
	end

	for part in pairs(fakeWallHighlights) do
		if not allowed[part] or not part.Parent then clearFakeWallEntry(part) end
	end
	for part in pairs(fakeWallOrigTransparency) do
		if not allowed[part] or not part.Parent then clearFakeWallEntry(part) end
	end

	local pulse = 0.22 + (math.sin(os.clock() * 4.5) * 0.5 + 0.5) * 0.26
	for i = 1, cap do
		local inst = candidates[i].part
		if fakeWallOrigTransparency[inst] == nil then fakeWallOrigTransparency[inst] = inst.Transparency end
		inst.Transparency = pulse
		if not fakeWallHighlights[inst] then
			local hl = Instance.new("Highlight")
			hl.Name = "TarosFakeWallShimmer"
			hl.FillTransparency = 0.85
			hl.FillColor = Color3.fromRGB(110, 206, 217)
			hl.OutlineColor = Color3.fromRGB(110, 206, 217)
			hl.OutlineTransparency = 0.1
			hl.DepthMode = Enum.HighlightDepthMode.Occluded
			hl.Parent = inst
			fakeWallHighlights[inst] = hl
		end
	end
end

-- =========================================================================
-- 4. MARKER-DRIVEN MATTE PBR BOSS GROUND TELEGRAPHS (SmoothPlastic, RGB<=217, 0 Neon)
-- =========================================================================
VfxController.TELEGRAPH_COLORS = {
	AmberRing = Color3.fromRGB(214, 168, 52),
	CrimsonWedge = Color3.fromRGB(204, 54, 62),
}

local function scheduleTelegraphDebris(inst: Instance, lifetime: number)
	local life = math.max(0.1, lifetime)
	local ok = pcall(function() Debris:AddItem(inst, life) end)
	if not ok then task.delay(life, function()
		if inst and inst.Parent then inst:Destroy() end
	end) end
end

local function makeMatteTelegraphPart(parent: Instance, name: string, color: Color3, transparency: number, isWedge: boolean?): BasePart
	local p: BasePart = if isWedge then Instance.new("WedgePart") else Instance.new("Part")
	p.Name = name
	p.Archivable = false
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.SmoothPlastic
	p.Color = clampMatteRgb(color)
	p.Transparency = transparency
	p.Parent = parent
	return p
end

function VfxController.renderGroundTelegraph(groundPos: Vector3, radius: number, duration: number, markerName: string?, telegraphShape: string?, direction: Vector3?, customColor: Color3?): Model?
	local vfxFolder = VfxParticlePools.getFolder()
	if not vfxFolder then return nil end
	local isCrimson = (markerName == "GuardBreak") or (telegraphShape == "CrimsonWedge")
	local col = clampMatteRgb(customColor or (if isCrimson then VfxController.TELEGRAPH_COLORS.CrimsonWedge else VfxController.TELEGRAPH_COLORS.AmberRing))
	local safeRad = math.clamp(radius, 3, 36)
	local safeDur = math.clamp(duration, 0.18, 2.5)
	local segCount = if fastMode then 8 else 12

	local model = Instance.new("Model")
	model.Name = if isCrimson then "TarosTelegraph_CrimsonWedge" else "TarosTelegraph_AmberRing"
	model.Archivable = false
	model:SetAttribute("MarkerName", if isCrimson then "GuardBreak" else "ParryWindow")
	model:SetAttribute("TelegraphShape", if isCrimson then "CrimsonWedge" else "AmberRing")

	local segLen = (2 * math.pi * safeRad / segCount) * 1.06
	local borderThickness = if isCrimson then 0.55 else 0.48
	for i = 1, segCount do
		local ang = ((i - 1) / segCount) * math.pi * 2
		local px = groundPos.X + math.cos(ang) * safeRad
		local pz = groundPos.Z + math.sin(ang) * safeRad
		local seg = makeMatteTelegraphPart(model, "BorderSeg_" .. tostring(i), col, if isCrimson then 0.22 else 0.18, false)
		seg.Size = Vector3.new(segLen, 0.14, borderThickness)
		seg.CFrame = CFrame.new(px, groundPos.Y + 0.04, pz) * CFrame.Angles(0, -ang + math.pi * 0.5, 0)
	end

	local fill = makeMatteTelegraphPart(model, "FillExpansion", col, if isCrimson then 0.72 else 0.76, false)
	if fill:IsA("Part") then fill.Shape = Enum.PartType.Cylinder end
	local startDiam = math.max(0.6, safeRad * 0.28)
	local endDiam = math.max(0.8, safeRad * 1.96)
	fill.Size = Vector3.new(0.10, startDiam, startDiam)
	fill.CFrame = CFrame.new(groundPos.X, groundPos.Y + 0.01, groundPos.Z) * CFrame.Angles(0, 0, math.rad(90))
	pcall(function()
		TweenService:Create(fill, TweenInfo.new(safeDur, Enum.EasingStyle.Linear), {
			Size = Vector3.new(0.10, endDiam, endDiam),
			Transparency = if isCrimson then 0.34 else 0.42,
		}):Play()
	end)

	if isCrimson and direction ~= nil then
		local flatDir = Vector3.new(direction.X, 0, direction.Z)
		if flatDir.Magnitude > 0.05 then
			local unitDir = flatDir.Unit
			local wedgeLen = math.clamp(safeRad * 1.45, 6, 30)
			local wedgeWidth = math.clamp(safeRad * 0.68, 3, 14)
			local wedgeHalf = makeMatteTelegraphPart(model, "DirectionalWedge", col, 0.54, true)
			wedgeHalf.Size = Vector3.new(wedgeWidth, 0.18, math.max(1.0, wedgeLen * 0.22))
			local startCenter = Vector3.new(groundPos.X, groundPos.Y + 0.06, groundPos.Z) + unitDir * (wedgeLen * 0.11)
			local endCenter = Vector3.new(groundPos.X, groundPos.Y + 0.06, groundPos.Z) + unitDir * (wedgeLen * 0.5)
			wedgeHalf.CFrame = CFrame.lookAt(startCenter, startCenter + unitDir)
			pcall(
				function()
					TweenService:Create(wedgeHalf, TweenInfo.new(safeDur, Enum.EasingStyle.Linear), {
						Size = Vector3.new(wedgeWidth, 0.18, wedgeLen),
						CFrame = CFrame.lookAt(endCenter, endCenter + unitDir),
						Transparency = 0.26,
					}):Play()
				end
			)
		end
	end

	model.Parent = vfxFolder
	scheduleTelegraphDebris(model, safeDur + 0.08)
	return model
end

-- =========================================================================
-- 5. FEEDBACK DISPATCHER
-- =========================================================================
local function handlePathwaySkill(payload: { [string]: any })
	local col = if typeof(payload.color) == "Color3" then payload.color else Color3.fromRGB(168, 112, 214)
	local key = payload.skillKey
	local rad = tonumber(payload.radius) or 10
	local origin: Vector3? = if typeof(payload.origin) == "Vector3" then payload.origin else nil
	local targetPos: Vector3 = payload.targetPos

	if key == "Z" and origin then
		playFoley("SlashWhoosh", origin)
		local projEntry, projTok = VfxParticlePools.acquireOrb()
		local proj = projEntry.part
		proj.Color = col
		proj.Transparency = 0.05
		proj.Size = Vector3.new(2.0, 2.0, 2.0)
		VfxParticlePools.queueBulkMove(proj, CFrame.new(origin))
		VfxParticlePools.animateAndRelease(projEntry, projTok, TweenInfo.new(0.16, Enum.EasingStyle.Linear), {
			CFrame = CFrame.new(targetPos),
			Size = Vector3.new(1.0, 1.0, 1.0),
			Transparency = 0.35,
		})
		local delta = targetPos - origin
		local dist = math.max(1, delta.Magnitude)
		spawnBeamBlock(CFrame.lookAt(origin + delta * 0.5, targetPos), Vector3.new(0.45, 0.45, dist), Vector3.new(0.1, 0.1, dist), col, 0.35, 0.24)
		task.delay(0.14, function() spawnOrbBurst(targetPos, 1.5, rad * 1.1, col, 0.3) end)
	elseif key == "X" and origin then
		playFoley("DodgeWhoosh", origin)
		local delta = targetPos - origin
		local dist = math.max(1, delta.Magnitude)
		spawnBeamBlock(CFrame.lookAt(origin + delta * 0.5, targetPos), Vector3.new(2.2, 0.35, dist), Vector3.new(0.4, 0.1, dist), col, 0.28, 0.32)
		local ghostCount = if fastMode then 1 else 3
		for i = 1, ghostCount do
			spawnRing(origin:Lerp(targetPos, i / (ghostCount + 1)), 1.1, 1.2, col, 0.28 + i * 0.05, CFrame.Angles(0, 0, math.rad(90)), 0.48, 4.8, 4.4)
		end
		spawnRing(targetPos, 1.8, rad * 0.85, col, 0.35)
	elseif key == "C" and origin then
		playFoley("BeamCrack", origin)
		addCameraShake(0.38, 0.2)
		local delta = targetPos - origin
		local dist = math.max(1, delta.Magnitude)
		local cf = CFrame.lookAt(origin + delta * 0.5, targetPos)
		spawnBeamBlock(cf, Vector3.new(2.2, 2.2, dist), Vector3.new(0.4, 0.4, dist), col, 0.25, 0.34)
		spawnBeamBlock(cf, Vector3.new(0.85, 0.85, dist), Vector3.new(0.15, 0.15, dist), Color3.fromRGB(217, 217, 217), 0.1, 0.28)
		spawnLightningSegments(origin, targetPos, col, 4)
		spawnOrbBurst(targetPos, 2.0, rad * 1.15, col, 0.38)
	elseif key == "V" then
		playFoley("PowerBombBoom", targetPos)
		addCameraShake(0.48, 0.22)
		spawnRing(targetPos, 2.0, rad, col, 0.42)
		spawnCraterRocks(targetPos, rad * 0.65, 6)
		spawnImpactCrater(targetPos, rad * 0.72, col)
		spawnRing(targetPos + Vector3.new(0, 4, 0), rad * 0.25, rad * 0.75, col, 0.38, CFrame.Angles(0, 0, math.rad(90)), 0.32, 10, 14)
	elseif key == "F" then
		playFoley("BeamCrack", targetPos)
		spawnRing(targetPos, 1.8, rad, col, 0.36)
		if not fastMode then task.delay(0.06, function() spawnRing(targetPos, 2.2, rad * 1.25, Color3.fromRGB(217, 217, 217), 0.34) end) end
		spawnOrbBurst(targetPos, 2.0, rad * 1.2, col, 0.38, 0.55)
	elseif key == "G" then
		playFoley("HeavyImpact", targetPos)
		triggerHitstop(0.095)
		triggerImpactFrame()
		addCameraShake(0.85, 0.32)
		spawnRing(targetPos + Vector3.new(0, 15, 0), rad * 0.3, rad * 1.05, col, 0.65, CFrame.Angles(0, 0, math.rad(90)), 0.35, 34, 40)
		spawnRing(targetPos + Vector3.new(0, 15, 0), rad * 0.14, rad * 0.55, Color3.fromRGB(217, 217, 217), 0.55, CFrame.Angles(0, 0, math.rad(90)), 0.15, 38, 44)
		spawnRing(targetPos, 2.5, rad * 1.2, col, 0.6)
		if not fastMode then spawnRing(targetPos + Vector3.new(0, 4, 0), 2.5, rad * 1.3, Color3.fromRGB(217, 217, 217), 0.55, CFrame.Angles(math.rad(16), 0, math.rad(78))) end
		spawnCraterRocks(targetPos, rad * 0.72, 8)
		spawnImpactCrater(targetPos, rad * 0.85, col)
	end
end

function VfxController.handleFeedback(payload: any)
	if typeof(payload) ~= "table" then return end
	local kind = payload.kind

	if kind == "DamageNumber" and typeof(payload.position) == "Vector3" then
		spawnDamageNumber(payload.position, tonumber(payload.amount) or 0, payload.isCrit == true, payload.label)
	elseif kind == "MeleeSwing" and typeof(payload.position) == "Vector3" then
		local col = if typeof(payload.color) == "Color3" then payload.color else Color3.fromRGB(217, 198, 136)
		local step = tonumber(payload.comboStep) or 1
		local rad = if step >= 5 then 8.0 else 4.2
		spawnSlashArc(payload.position, col, step)
		spawnRing(payload.position, 1.4, rad, col, 0.24)
		if payload.shockwave or step >= 5 then
			playFoley("PowerBombBoom", payload.position)
			playHaptic("PowerBomb")
			triggerHitstop(0.09)
			triggerImpactFrame()
			triggerBeastClawVignette(col)
			addCameraShake(0.55, 0.22)
			spawnRing(payload.position, 2.0, 14.5, Color3.fromRGB(217, 186, 72), 0.42)
			spawnImpactCrater(payload.position, 7.5, col)
		else
			playFoley("SlashWhoosh", payload.position)
			playHaptic("LightHit")
		end
	elseif kind == "AirSlam" and typeof(payload.position) == "Vector3" then
		local col = if typeof(payload.color) == "Color3" then payload.color else Color3.fromRGB(168, 136, 98)
		local rad = tonumber(payload.radius) or 10
		playFoley("PowerBombBoom", payload.position)
		playHaptic("PowerBomb")
		triggerHitstop(0.06)
		addCameraShake(0.58, 0.24)
		spawnRing(payload.position, 2.0, rad, col, 0.42)
		spawnCraterRocks(payload.position, rad * 0.6, 6)
		spawnImpactCrater(payload.position, rad * 0.72, col)
	elseif kind == "TelegraphCue" and typeof(payload.position) == "Vector3" then
		local markerName = if payload.markerName == "GuardBreak" or payload.markerName == "ParryWindow"
			then payload.markerName
			elseif payload.telegraphCue == "Unblockable" or payload.telegraphShape == "CrimsonWedge" then "GuardBreak"
			else "ParryWindow"
		local telegraphShape = if payload.telegraphShape == "CrimsonWedge" or payload.telegraphShape == "AmberRing" then payload.telegraphShape elseif markerName == "GuardBreak" then "CrimsonWedge" else "AmberRing"
		local isUnblockable = (markerName == "GuardBreak" or telegraphShape == "CrimsonWedge")
		local baseCol = if isUnblockable then VfxController.TELEGRAPH_COLORS.CrimsonWedge else VfxController.TELEGRAPH_COLORS.AmberRing
		local col = if typeof(payload.color) == "Color3" then clampMatteRgb(payload.color) else baseCol
		local rad = math.clamp(tonumber(payload.radius) or (if isUnblockable then 11 else 10), 3, 36)
		local dur = math.clamp(tonumber(payload.duration) or (if isUnblockable then 0.65 else 0.72), 0.18, 2.5)
		local dirVec: Vector3? = if typeof(payload.direction) == "Vector3" then payload.direction else nil
		local groundY = if payload.isGround == true then payload.position.Y else math.max(1.6, payload.position.Y - 2.6)
		VfxController.renderGroundTelegraph(Vector3.new(payload.position.X, groundY, payload.position.Z), rad, dur, markerName, telegraphShape, dirVec, col)
		spawnOrbBurst(payload.position, 0.8, if isUnblockable then 4.2 else 3.0, col, 0.25)
	elseif kind == "ParryStance" and typeof(payload.position) == "Vector3" then
		spawnRing(payload.position, 2.5, 4.8, Color3.fromRGB(217, 198, 92), 0.35)
	elseif kind == "ParryFlash" and typeof(payload.position) == "Vector3" then
		playFoley("ParryClang", payload.position)
		playHaptic("Parry")
		triggerHitstop(0.06)
		triggerImpactFrame()
		addCameraShake(0.65, 0.25)
		spawnOrbBurst(payload.position, 2.0, 12.0, Color3.fromRGB(217, 206, 108), 0.38)
		spawnRing(payload.position, 2.0, 14.0, Color3.fromRGB(217, 186, 72), 0.42)
	elseif kind == "DodgeFlash" and typeof(payload.position) == "Vector3" then
		playFoley("DodgeWhoosh", payload.position)
		spawnOrbBurst(payload.position, 1.5, 6.5, Color3.fromRGB(98, 206, 217), 0.28)
	elseif (kind == "ImpactBurst" or kind == "BossHeavySlam") and typeof(payload.position) == "Vector3" then
		local col = if typeof(payload.color) == "Color3" then payload.color else Color3.fromRGB(217, 96, 48)
		local rad = tonumber(payload.radius) or 10
		playHaptic("HeavyImpact")
		spawnRing(payload.position, 2.0, rad, col, 0.36)
		if not fastMode then spawnOrbBurst(payload.position, 2.0, rad * 0.7, col, 0.3) end
		if kind == "BossHeavySlam" or payload.isBossSlam == true or payload.isHeavy == true or rad >= 12 then
			spawnCraterRocks(payload.position, rad * 0.65, 6)
			spawnImpactCrater(payload.position, rad * 0.72, col)
		end
	elseif kind == "PathwaySkill" and typeof(payload.targetPos) == "Vector3" then
		handlePathwaySkill(payload)
	elseif kind == "CannonBlast" or kind == "SiegeMortarImpact" then
		playFoley("CannonBlast")
		if typeof(payload.position) == "Vector3" then
			local rad = tonumber(payload.radius) or 10.5
			local col = if typeof(payload.color) == "Color3" then payload.color else Color3.fromRGB(217, 118, 48)
			addCameraShake(0.35, 0.16)
			spawnOrbBurst(payload.position, 1.5, 8.5, Color3.fromRGB(217, 168, 72), 0.30)
			spawnRing(payload.position, 1.5, rad, col, 0.36)
			if kind == "SiegeMortarImpact" or payload.isMortar == true or payload.isSiege == true or rad >= 12 then
				spawnCraterRocks(payload.position, rad * 0.65, 6)
				spawnImpactCrater(payload.position, rad * 0.75, col)
			end
		end
	elseif kind == "GrappleWinch" then
		playFoley("GrappleWinch")
	elseif kind == "AirStepPop" then
		playFoley("AirStepPop")
	elseif kind == "AuraHum" then
		playFoley("AuraHum")
	elseif kind == "PotionAscension" then
		playFoley("AuraHum", if typeof(payload.position) == "Vector3" then payload.position else nil)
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
		if pos then spawnRing(pos, 1.5, 14, Color3.fromRGB(217, 198, 112), 0.85) end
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
				bb.Brightness = 1.0
				bb.LightInfluence = 0.85
				bb.Parent = head
				local lbl = Instance.new("TextLabel")
				lbl.Size = UDim2.fromScale(1, 1)
				lbl.BackgroundTransparency = 0.2
				lbl.TextSize = 12
				lbl.TextStrokeTransparency = 1
				lbl.Text = string.format("[SHINMEI SEAL: %.1fs]", dur)
				lbl.Parent = bb
				if TarosStyleSheet then
					styleTag(lbl, "TarosSealBanner")
				else
					lbl.BackgroundColor3 = Color3.fromRGB(22, 18, 30)
					lbl.Font = Enum.Font.GothamBlack
					lbl.TextColor3 = Color3.fromRGB(217, 206, 112)
				end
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
		playFoley("AuraHum", pos)
		if pos then
			spawnOrbBurst(pos, 8.0, math.min(180, (tonumber(payload.radius) or 350) * 0.45), Color3.fromRGB(217, 206, 174), 1.2, 0.82)
			spawnRing(pos, 4.0, math.min(200, (tonumber(payload.radius) or 350) * 0.5), Color3.fromRGB(192, 168, 96), 1.1)
		end
	elseif kind == "StarlightCathedral" then
		local pos = if typeof(payload.position) == "Vector3" then payload.position else nil
		playFoley("AuraHum", pos)
		if pos then
			spawnOrbBurst(pos, 6.0, 86, Color3.fromRGB(143, 123, 168), 1.1, 0.78)
			spawnRing(pos, 3.0, 96, Color3.fromRGB(217, 206, 174), 1.2)
		end
	elseif kind == "NavalTelegraph" then
		local pos = if typeof(payload.position) == "Vector3" then payload.position else nil
		if pos then spawnRing(pos, 2.0, tonumber(payload.radius) or 12, Color3.fromRGB(208, 92, 68), 0.65) end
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
	if atmo then pcall(function() atmo.Density = effFog end) end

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

local VFX_PULSE_KINDS: { [number]: string } = {
	[1] = "MeleeSwing",
	[2] = "ParryFlash",
	[3] = "DodgeFlash",
	[4] = "ImpactBurst",
	[5] = "DamageNumber",
	[6] = "CannonBlast",
	[7] = "AirStepPop",
	[8] = "AuraHum",
	[9] = "TelegraphCue",
	[10] = "StarlightCathedral",
}

function VfxController.handleVfxPulseBuffer(buf: buffer): boolean
	if typeof(buf) ~= "buffer" then return false end
	local len = buffer.len(buf)
	if len < 16 then return false end
	local kindCode = buffer.readu8(buf, 0)
	local kind = VFX_PULSE_KINDS[kindCode]
	if not kind then return false end
	local flags = buffer.readu8(buf, 1)
	local flag0 = bit32.band(flags, 1) == 1
	local mag = buffer.readu16(buf, 2)
	local px = buffer.readf32(buf, 4)
	local py = buffer.readf32(buf, 8)
	local pz = buffer.readf32(buf, 12)
	local pos = Vector3.new(px, py, pz)

	local col: Color3? = nil
	if len >= 19 then
		local r = math.clamp(buffer.readu8(buf, 16), 0, 217)
		local g = math.clamp(buffer.readu8(buf, 17), 0, 217)
		local b = math.clamp(buffer.readu8(buf, 18), 0, 217)
		col = Color3.fromRGB(r, g, b)
	end
	local comboStep = if len >= 20 then math.max(1, buffer.readu8(buf, 19)) else 1

	VfxController.handleFeedback({
		kind = kind,
		position = pos,
		color = col,
		radius = mag,
		amount = mag,
		isCrit = flag0,
		shockwave = flag0,
		comboStep = comboStep,
		telegraphCue = if flag0 then "Unblockable" else "Blockable",
		markerName = if flag0 then "GuardBreak" else "ParryWindow",
		telegraphShape = if flag0 then "CrimsonWedge" else "AmberRing",
	})
	return true
end

return VfxController
