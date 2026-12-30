--!strict
-- Radiometric Lighting Calibration & Oklab Interpolation Controller (Client)
-- Enforces the matte dark-Victorian lighting envelope across all lighting states:
--   * Deduplicates Lighting post-effects (1 BloomEffect, 1 ColorCorrectionEffect, 1 Atmosphere)
--   * pcall-guarded LightingStyle = Realistic, PrioritizeLightingQuality = true, AO = 0.65
--   * ExposureCompensation = -0.12 (<= 0.0), BloomEffect.Threshold = 2.40 (>= 2.35 envelope)
--   * Perceptual Oklab interpolation on RunService.Heartbeat
--   * Indoor EnvironmentSpecularScale = 0.18 via QuickBvhZone query (0.55 outdoors)
--   * pcall-guarded v750 ColorCorrectionEffect.ColorLutContent hook

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local QuickBvhZone = require(Shared:WaitForChild("QuickBvhZone"))
local LightingFolder = script.Parent:FindFirstChild("Lighting")
local lutMod = if LightingFolder then LightingFolder:FindFirstChild("RuntimeFilmicLut") else nil
local bindRuntimeLut: ((ColorCorrectionEffect) -> boolean)? = nil
if lutMod then
	local okLut, mod = pcall(require :: any, lutMod)
	if okLut and type(mod) == "table" and type(mod.bindToColorCorrection) == "function" then bindRuntimeLut = mod.bindToColorCorrection :: (ColorCorrectionEffect) -> boolean end
end

export type LightingPresetName = "day" | "dusk" | "night" | "storm" | "cave"

export type LightingState = {
	brightness: number,
	exposure: number,
	ambient: Color3,
	outdoorAmbient: Color3,
	envDiffuse: number,
	envSpecular: number,
	aoIntensity: number,
	bloomThreshold: number,
	bloomIntensity: number,
	bloomSize: number,
	atmoStartDistance: number,
	atmoDensity: number,
	atmoHaze: number,
	atmoGlare: number,
	atmoOffset: number,
	atmoColor: Color3,
	atmoDecay: Color3,
	ccTint: Color3,
	ccSaturation: number,
	ccContrast: number,
	ccBrightness: number,
}

local BLOOM_NAME = "TarosBloom"
local CC_NAME = "TarosColorCorrection"
local ATMO_NAME = "TarosAtmosphere"

-- Locked radiometric matte envelope constants
local BLOOM_THRESHOLD_LOCK = 2.40
local BLOOM_INTENSITY_LOCK = 0.18
local BLOOM_SIZE_LOCK = 16
local EXPOSURE_LOCK = -0.12
local OUTDOOR_SPECULAR = 0.55
local INDOOR_SPECULAR = 0.18
local DEFAULT_DIFFUSE = 0.45
local DEFAULT_AO = 0.65

local PRESETS: { [LightingPresetName]: LightingState } = {
	day = {
		brightness = 1.75,
		exposure = EXPOSURE_LOCK,
		ambient = Color3.fromRGB(28, 30, 38),
		outdoorAmbient = Color3.fromRGB(78, 82, 94),
		envDiffuse = DEFAULT_DIFFUSE,
		envSpecular = OUTDOOR_SPECULAR,
		aoIntensity = DEFAULT_AO,
		bloomThreshold = BLOOM_THRESHOLD_LOCK,
		bloomIntensity = BLOOM_INTENSITY_LOCK,
		bloomSize = BLOOM_SIZE_LOCK,
		atmoStartDistance = 320,
		atmoDensity = 0.25,
		atmoHaze = 1.65,
		atmoGlare = 0.14,
		atmoOffset = 0.20,
		atmoColor = Color3.fromRGB(168, 178, 192),
		atmoDecay = Color3.fromRGB(108, 118, 136),
		ccTint = Color3.fromRGB(214, 210, 204),
		ccSaturation = -0.06,
		ccContrast = 0.06,
		ccBrightness = -0.02,
	},
	dusk = {
		brightness = 1.15,
		exposure = EXPOSURE_LOCK,
		ambient = Color3.fromRGB(28, 26, 36),
		outdoorAmbient = Color3.fromRGB(74, 62, 76),
		envDiffuse = 0.42,
		envSpecular = OUTDOOR_SPECULAR,
		aoIntensity = DEFAULT_AO,
		bloomThreshold = BLOOM_THRESHOLD_LOCK,
		bloomIntensity = BLOOM_INTENSITY_LOCK,
		bloomSize = BLOOM_SIZE_LOCK,
		atmoStartDistance = 320,
		atmoDensity = 0.28,
		atmoHaze = 1.75,
		atmoGlare = 0.16,
		atmoOffset = 0.22,
		atmoColor = Color3.fromRGB(164, 132, 128),
		atmoDecay = Color3.fromRGB(92, 72, 86),
		ccTint = Color3.fromRGB(216, 198, 184),
		ccSaturation = -0.04,
		ccContrast = 0.08,
		ccBrightness = -0.03,
	},
	night = {
		brightness = 0.55,
		exposure = EXPOSURE_LOCK,
		ambient = Color3.fromRGB(22, 24, 34),
		outdoorAmbient = Color3.fromRGB(48, 54, 72),
		envDiffuse = 0.38,
		envSpecular = OUTDOOR_SPECULAR,
		aoIntensity = 0.70,
		bloomThreshold = BLOOM_THRESHOLD_LOCK,
		bloomIntensity = BLOOM_INTENSITY_LOCK,
		bloomSize = BLOOM_SIZE_LOCK,
		atmoStartDistance = 320,
		atmoDensity = 0.30,
		atmoHaze = 1.80,
		atmoGlare = 0.08,
		atmoOffset = 0.24,
		atmoColor = Color3.fromRGB(58, 68, 92),
		atmoDecay = Color3.fromRGB(36, 42, 62),
		ccTint = Color3.fromRGB(194, 202, 214),
		ccSaturation = -0.10,
		ccContrast = 0.08,
		ccBrightness = -0.04,
	},
	storm = {
		brightness = 0.85,
		exposure = EXPOSURE_LOCK,
		ambient = Color3.fromRGB(26, 28, 36),
		outdoorAmbient = Color3.fromRGB(58, 64, 76),
		envDiffuse = 0.40,
		envSpecular = 0.48,
		aoIntensity = 0.72,
		bloomThreshold = BLOOM_THRESHOLD_LOCK,
		bloomIntensity = BLOOM_INTENSITY_LOCK,
		bloomSize = BLOOM_SIZE_LOCK,
		atmoStartDistance = 280,
		atmoDensity = 0.34,
		atmoHaze = 1.95,
		atmoGlare = 0.06,
		atmoOffset = 0.26,
		atmoColor = Color3.fromRGB(82, 92, 106),
		atmoDecay = Color3.fromRGB(48, 54, 68),
		ccTint = Color3.fromRGB(196, 202, 208),
		ccSaturation = -0.16,
		ccContrast = 0.10,
		ccBrightness = -0.04,
	},
	cave = {
		brightness = 0.25,
		exposure = EXPOSURE_LOCK,
		ambient = Color3.fromRGB(20, 22, 28),
		outdoorAmbient = Color3.fromRGB(32, 34, 42),
		envDiffuse = 0.30,
		envSpecular = INDOOR_SPECULAR,
		aoIntensity = 0.75,
		bloomThreshold = BLOOM_THRESHOLD_LOCK,
		bloomIntensity = 0.12,
		bloomSize = 12,
		atmoStartDistance = 120,
		atmoDensity = 0.38,
		atmoHaze = 1.40,
		atmoGlare = 0.00,
		atmoOffset = 0.18,
		atmoColor = Color3.fromRGB(44, 46, 56),
		atmoDecay = Color3.fromRGB(28, 30, 38),
		ccTint = Color3.fromRGB(204, 198, 190),
		ccSaturation = -0.12,
		ccContrast = 0.08,
		ccBrightness = -0.02,
	},
}

-- =========================================================================
-- Perceptual Oklab Color Space Conversion & Interpolation
-- =========================================================================
local function srgbToLinear(c: number): number
	if c <= 0.04045 then return c / 12.92 end
	return ((c + 0.055) / 1.055) ^ 2.4
end

local function linearToSrgb(c: number): number
	local v = math.clamp(c, 0, 1)
	if v <= 0.0031308 then return 12.92 * v end
	return 1.055 * (v ^ (1 / 2.4)) - 0.055
end

local function cbrt(x: number): number
	if x < 0 then return -((-x) ^ (1 / 3)) end
	return x ^ (1 / 3)
end

local function rgbToOklab(color: Color3): (number, number, number)
	local r = srgbToLinear(color.R)
	local g = srgbToLinear(color.G)
	local b = srgbToLinear(color.B)

	local l = 0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b
	local m = 0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b
	local s = 0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b

	local l_ = cbrt(l)
	local m_ = cbrt(m)
	local s_ = cbrt(s)

	local L = 0.2104542553 * l_ + 0.7936177850 * m_ - 0.0040720468 * s_
	local A = 1.9779984951 * l_ - 2.4285922050 * m_ + 0.4505937099 * s_
	local B = 0.0259040371 * l_ + 0.7827717662 * m_ - 0.8086757660 * s_
	return L, A, B
end

local function oklabToRgb(L: number, A: number, B: number): Color3
	local l_ = L + 0.3963377774 * A + 0.2158037573 * B
	local m_ = L - 0.1055613458 * A - 0.0638541728 * B
	local s_ = L - 0.0894841775 * A - 1.2914855480 * B

	local l = l_ * l_ * l_
	local m = m_ * m_ * m_
	local s = s_ * s_ * s_

	local r = 4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s
	local g = -1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s
	local b = -0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s

	local sr = math.clamp(linearToSrgb(r), 0, 217 / 255)
	local sg = math.clamp(linearToSrgb(g), 0, 217 / 255)
	local sb = math.clamp(linearToSrgb(b), 0, 217 / 255)
	return Color3.new(sr, sg, sb)
end

local function lerpOklab(c0: Color3, c1: Color3, t: number): Color3
	local l0, a0, b0 = rgbToOklab(c0)
	local l1, a1, b1 = rgbToOklab(c1)
	return oklabToRgb(l0 + (l1 - l0) * t, a0 + (a1 - a0) * t, b0 + (b1 - b0) * t)
end

local function lerpNum(a: number, b: number, t: number): number return a + (b - a) * t end

local function cloneState(s: LightingState): LightingState
	return {
		brightness = s.brightness,
		exposure = s.exposure,
		ambient = s.ambient,
		outdoorAmbient = s.outdoorAmbient,
		envDiffuse = s.envDiffuse,
		envSpecular = s.envSpecular,
		aoIntensity = s.aoIntensity,
		bloomThreshold = s.bloomThreshold,
		bloomIntensity = s.bloomIntensity,
		bloomSize = s.bloomSize,
		atmoStartDistance = s.atmoStartDistance,
		atmoDensity = s.atmoDensity,
		atmoHaze = s.atmoHaze,
		atmoGlare = s.atmoGlare,
		atmoOffset = s.atmoOffset,
		atmoColor = s.atmoColor,
		atmoDecay = s.atmoDecay,
		ccTint = s.ccTint,
		ccSaturation = s.ccSaturation,
		ccContrast = s.ccContrast,
		ccBrightness = s.ccBrightness,
	}
end

-- =========================================================================
-- Post-Effect Deduplication & v750 ColorLutContent Hook
-- =========================================================================
local function deduplicatePostEffects(): (BloomEffect, ColorCorrectionEffect, Atmosphere)
	local keptBloom: BloomEffect? = nil
	local keptCC: ColorCorrectionEffect? = nil
	local keptAtmo: Atmosphere? = nil

	for _, child in ipairs(Lighting:GetChildren()) do
		if child:IsA("BloomEffect") then
			if child.Name == BLOOM_NAME and not keptBloom then
				keptBloom = child
			else
				pcall(function() child:Destroy() end)
			end
		elseif child:IsA("ColorCorrectionEffect") then
			if child.Name == CC_NAME and not keptCC then
				keptCC = child
			else
				pcall(function() child:Destroy() end)
			end
		elseif child:IsA("Atmosphere") then
			if child.Name == ATMO_NAME and not keptAtmo then
				keptAtmo = child
			else
				pcall(function() child:Destroy() end)
			end
		elseif child:IsA("SunRaysEffect") then
			pcall(function() child:Destroy() end)
		end
	end

	local bloom: BloomEffect
	if keptBloom then
		bloom = keptBloom
	else
		bloom = Instance.new("BloomEffect")
		bloom.Name = BLOOM_NAME
		bloom.Parent = Lighting
	end

	local cc: ColorCorrectionEffect
	if keptCC then
		cc = keptCC
	else
		cc = Instance.new("ColorCorrectionEffect")
		cc.Name = CC_NAME
		cc.Parent = Lighting
	end

	local atmo: Atmosphere
	if keptAtmo then
		atmo = keptAtmo
	else
		atmo = Instance.new("Atmosphere")
		atmo.Name = ATMO_NAME
		atmo.Parent = Lighting
	end

	-- v750 ColorLutContent hook via RuntimeFilmicLut (silently ignored on older engines/mocks)
	local lutFn = bindRuntimeLut
	if lutFn then
		pcall(function() lutFn(cc) end)
	else
		pcall(function()
			local lutAttr = Workspace:GetAttribute("TarosColorLutUri")
			if typeof(lutAttr) == "string" and lutAttr ~= "" then
				local ccObj = cc :: any
				local contentLib = Content :: any
				local fromUri: ((string) -> any)? = if type(contentLib) == "table" and type(contentLib.fromUri) == "function" then contentLib.fromUri else nil
				if fromUri then
					ccObj.ColorLutContent = fromUri(lutAttr)
				else
					ccObj.ColorLutContent = lutAttr
				end
			end
		end)
	end

	return bloom, cc, atmo
end

local function applyQualityFlags(aoIntensity: number)
	pcall(function()
		local lightingObj = Lighting :: any
		lightingObj.LightingStyle = Enum.LightingStyle.Realistic
	end)
	pcall(function()
		local lightingObj = Lighting :: any
		lightingObj.PrioritizeLightingQuality = true
	end)
	pcall(function()
		local lightingObj = Lighting :: any
		lightingObj.AmbientOcclusionIntensity = math.clamp(aoIntensity, 0, 1)
	end)
end

-- =========================================================================
-- Indoor Zone Detection via QuickBvhZone
-- =========================================================================
local _indoorBvh: QuickBvhZone.QuickBvhZoneIndex? = nil
local _lastIndoorRebuild = -999
local _indoorZonesVersion = -1

local function rebuildIndoorZonesIfNeeded()
	local now = os.clock()
	local ver = tonumber(Workspace:GetAttribute("TarosIndoorZonesVersion")) or 0
	if _indoorBvh and ver == _indoorZonesVersion and (now - _lastIndoorRebuild) < 10.0 then return end
	_lastIndoorRebuild = now
	_indoorZonesVersion = ver

	local ok, index = pcall(function(): QuickBvhZone.QuickBvhZoneIndex?
		local CollectionService = game:GetService("CollectionService")
		local tagged = CollectionService:GetTagged("TarosIndoorZone")
		if #tagged == 0 then return nil end
		local idx = QuickBvhZone.new()
		local count = 0
		for _, inst in ipairs(tagged) do
			if inst:IsA("BasePart") then
				local half = inst.Size * 0.5
				local pos = inst.Position
				idx:addAABB(inst.Name, pos - half, pos + half)
				count += 1
			end
		end
		if count == 0 then return nil end
		idx:build()
		return idx
	end)
	if ok and index ~= nil then
		_indoorBvh = index
		return
	end
	_indoorBvh = nil
end

local function isCameraIndoors(): boolean
	local cam = Workspace.CurrentCamera
	local probePos: Vector3? = if cam then cam.CFrame.Position else nil
	if not probePos then
		local lp = Players.LocalPlayer
		local char = if lp then lp.Character else nil
		local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
		if hrp and hrp:IsA("BasePart") then probePos = hrp.Position end
	end
	if not probePos then return false end
	local pos: Vector3 = probePos

	rebuildIndoorZonesIfNeeded()
	local bvh = _indoorBvh
	if bvh then
		local ok, hit = pcall(function() return bvh:queryFirst(pos.X, pos.Y, pos.Z) end)
		if ok and hit ~= nil then return true end
	end
	return false
end

local function detectTargetPreset(indoors: boolean): LightingPresetName
	if indoors then return "cave" end
	local weather = Workspace:GetAttribute("SeaWeather")
	if typeof(weather) == "string" then
		local lower = string.lower(weather)
		if string.find(lower, "storm", 1, true) or string.find(lower, "tempest", 1, true) then return "storm" end
	end
	local ct = Lighting.ClockTime
	if ct >= 19.5 or ct < 5.5 then
		return "night"
	elseif (ct >= 17.0 and ct < 19.5) or (ct >= 5.5 and ct < 7.2) then
		return "dusk"
	end
	return "day"
end

-- =========================================================================
-- State Application Loop (RunService.Heartbeat)
-- =========================================================================
local _bloom: BloomEffect
local _cc: ColorCorrectionEffect
local _atmo: Atmosphere
local _currentState: LightingState = cloneState(PRESETS.day)
local _activePreset: LightingPresetName = "day"
local _blendAccum = 0
local BLEND_RATE = 2.2
local CHECK_INTERVAL = 0.25

local function applyState(s: LightingState, indoors: boolean)
	Lighting.Brightness = s.brightness
	Lighting.ExposureCompensation = math.min(s.exposure, 0.0)
	Lighting.Ambient = s.ambient
	Lighting.OutdoorAmbient = s.outdoorAmbient
	Lighting.EnvironmentDiffuseScale = s.envDiffuse
	Lighting.EnvironmentSpecularScale = if indoors then INDOOR_SPECULAR else s.envSpecular

	applyQualityFlags(s.aoIntensity)

	_bloom.Enabled = true
	_bloom.Threshold = math.max(s.bloomThreshold, BLOOM_THRESHOLD_LOCK)
	_bloom.Intensity = math.min(s.bloomIntensity, BLOOM_INTENSITY_LOCK)
	_bloom.Size = math.min(s.bloomSize, BLOOM_SIZE_LOCK)

	_atmo.Density = s.atmoDensity
	_atmo.Haze = s.atmoHaze
	_atmo.Glare = s.atmoGlare
	_atmo.Offset = s.atmoOffset
	_atmo.Color = s.atmoColor
	_atmo.Decay = s.atmoDecay
	pcall(function() (_atmo :: any).StartDistance = s.atmoStartDistance end)

	_cc.Enabled = true
	_cc.TintColor = s.ccTint
	_cc.Saturation = s.ccSaturation
	_cc.Contrast = s.ccContrast
	_cc.Brightness = math.min(s.ccBrightness, 0.0)
end

local function init()
	_bloom, _cc, _atmo = deduplicatePostEffects()
	local indoors = isCameraIndoors()
	_activePreset = detectTargetPreset(indoors)
	_currentState = cloneState(PRESETS[_activePreset])
	applyState(_currentState, indoors)

	-- Guard against late-replicated duplicate post-effects
	Lighting.ChildAdded:Connect(function(child: Instance)
		if child ~= _bloom and child ~= _cc and child ~= _atmo then
			if child:IsA("BloomEffect") or child:IsA("ColorCorrectionEffect") or child:IsA("Atmosphere") or child:IsA("SunRaysEffect") then
				task.defer(function()
					if child.Parent == Lighting then pcall(function() child:Destroy() end) end
				end)
			end
		end
	end)

	RunService.Heartbeat:Connect(function(dt: number)
		_blendAccum += dt
		local safeDt = math.min(math.max(dt, 0), 0.1)
		local indoorsNow = isCameraIndoors()
		if _blendAccum >= CHECK_INTERVAL then
			_blendAccum = 0
			_activePreset = detectTargetPreset(indoorsNow)
		end

		local target = PRESETS[_activePreset]
		local alpha = 1 - math.exp(-BLEND_RATE * safeDt)
		local cur = _currentState

		cur.brightness = lerpNum(cur.brightness, target.brightness, alpha)
		cur.exposure = math.min(lerpNum(cur.exposure, target.exposure, alpha), 0.0)
		cur.ambient = lerpOklab(cur.ambient, target.ambient, alpha)
		cur.outdoorAmbient = lerpOklab(cur.outdoorAmbient, target.outdoorAmbient, alpha)
		cur.envDiffuse = lerpNum(cur.envDiffuse, target.envDiffuse, alpha)
		cur.envSpecular = lerpNum(cur.envSpecular, if indoorsNow then INDOOR_SPECULAR else target.envSpecular, alpha)
		cur.aoIntensity = lerpNum(cur.aoIntensity, target.aoIntensity, alpha)
		cur.bloomThreshold = BLOOM_THRESHOLD_LOCK
		cur.bloomIntensity = lerpNum(cur.bloomIntensity, target.bloomIntensity, alpha)
		cur.bloomSize = lerpNum(cur.bloomSize, target.bloomSize, alpha)
		cur.atmoStartDistance = lerpNum(cur.atmoStartDistance, target.atmoStartDistance, alpha)
		cur.atmoDensity = lerpNum(cur.atmoDensity, target.atmoDensity, alpha)
		cur.atmoHaze = lerpNum(cur.atmoHaze, target.atmoHaze, alpha)
		cur.atmoGlare = lerpNum(cur.atmoGlare, target.atmoGlare, alpha)
		cur.atmoOffset = lerpNum(cur.atmoOffset, target.atmoOffset, alpha)
		cur.atmoColor = lerpOklab(cur.atmoColor, target.atmoColor, alpha)
		cur.atmoDecay = lerpOklab(cur.atmoDecay, target.atmoDecay, alpha)
		cur.ccTint = lerpOklab(cur.ccTint, target.ccTint, alpha)
		cur.ccSaturation = lerpNum(cur.ccSaturation, target.ccSaturation, alpha)
		cur.ccContrast = lerpNum(cur.ccContrast, target.ccContrast, alpha)
		cur.ccBrightness = math.min(lerpNum(cur.ccBrightness, target.ccBrightness, alpha), 0.0)

		applyState(cur, indoorsNow)
	end)
end

pcall(init)
