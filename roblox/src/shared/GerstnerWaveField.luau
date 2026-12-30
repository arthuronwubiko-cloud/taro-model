--!strict
-- 4-Octave SIMD Gerstner Wave Field, 6-Point Hull Buoyancy Sampler,
-- and #16 Skyfall Trench 90-Degree Vertical Waterfall Spline Evaluator.
-- Uses function-level @native strictly on hot math functions (zero file-wide --!native).

local Islands = require(script.Parent:WaitForChild("Islands"))
local SeaWeatherConfig = require(script.Parent:WaitForChild("SeaWeatherConfig"))

export type GerstnerOctave = {
	dirX: number,
	dirZ: number,
	freq: number,
	amp: number,
	steep: number,
	speed: number,
	phase: number,
}

local GerstnerWaveField = {}

local OCTAVES: { GerstnerOctave } = {
	{ dirX = 0.894427, dirZ = 0.447214, freq = 0.038, amp = 1.25, steep = 0.34, speed = 1.25, phase = 0.0 },
	{ dirX = -0.554700, dirZ = 0.832050, freq = 0.079, amp = 0.65, steep = 0.28, speed = 1.95, phase = 1.6 },
	{ dirX = 0.316228, dirZ = -0.948683, freq = 0.142, amp = 0.32, steep = 0.22, speed = 2.65, phase = 3.4 },
	{ dirX = -0.780869, dirZ = -0.624695, freq = 0.228, amp = 0.16, steep = 0.18, speed = 3.40, phase = 5.1 },
}

local HARBOR_DAMP_MARGIN = 80
local FULL_SWELL_EXTRA = 160 -- Radius + 80 .. Radius + 240
local HARBOR_MIN_DAMP = 0.22
local OCEAN_Y = Islands.OCEAN_Y
local OCTAVE_PEAK_FACTOR = 0.84 -- max(sin(t) + 0.16 * (cos^2(t) - sin^2(t))) on [-1, 1]
local MAELSTROM_SWELL_MULT = 2.05
local TOTAL_OCTAVE_AMP = 0.0
for _, o in ipairs(OCTAVES) do
	TOTAL_OCTAVE_AMP += o.amp
end
local EVAC_RAFT_WAVE_CLEARANCE = 1.60
local EVAC_RAFT_Y_OFFSET = TOTAL_OCTAVE_AMP * OCTAVE_PEAK_FACTOR * MAELSTROM_SWELL_MULT + EVAC_RAFT_WAVE_CLEARANCE -- peak-crest-safe above 2.05x Maelstrom swell
local SKY_TRENCH_BASE_Y = OCEAN_Y + 1.5
local SKY_TRENCH_CREST_Y = 18.0
local SKY_TRENCH_LOCK_RADIUS = 58.0

GerstnerWaveField.EVAC_RAFT_Y_OFFSET = EVAC_RAFT_Y_OFFSET
GerstnerWaveField.EVAC_RAFT_WAVE_CLEARANCE = EVAC_RAFT_WAVE_CLEARANCE
GerstnerWaveField.MAELSTROM_SWELL_MULT = MAELSTROM_SWELL_MULT
GerstnerWaveField.HARBOR_MIN_DAMP = HARBOR_MIN_DAMP

-- Cache #16 Skyfall Trench waterfall entry coordinates once
local skyTrenchCenter = Vector3.new(-16300, 0, 13600)
local skyTrenchRadius = 130
local skyTrenchDockDir = Vector3.new(1, 0, 0)
do
	local isl16 = Islands.getByIndex(16)
	if isl16 then
		skyTrenchCenter = isl16.center
		skyTrenchRadius = isl16.radius
		local toOrigin = Vector3.new(-isl16.center.X, 0, -isl16.center.Z)
		if toOrigin.Magnitude > 1 then skyTrenchDockDir = toOrigin.Unit end
	end
end
local skyTrenchBaseEntry = Vector3.new(skyTrenchCenter.X + skyTrenchDockDir.X * (skyTrenchRadius + 24), SKY_TRENCH_BASE_Y, skyTrenchCenter.Z + skyTrenchDockDir.Z * (skyTrenchRadius + 24))

@noinline
local function fallbackZeroNormal(): vector return vector.create(0.0, 1.0, 0.0) end

@native
local function applyDampingForCenter(x: number, z: number, cx: number, cz: number, radius: number, minFactor: number): number
	local dx = x - cx
	local dz = z - cz
	local distSq = dx * dx + dz * dz
	local innerR = radius + HARBOR_DAMP_MARGIN
	local outerR = innerR + FULL_SWELL_EXTRA
	if distSq <= innerR * innerR then
		return HARBOR_MIN_DAMP
	elseif distSq < outerR * outerR then
		local dist = math.sqrt(distSq)
		local t = math.clamp((dist - innerR) / FULL_SWELL_EXTRA, 0.0, 1.0)
		local smooth = t * t * (3.0 - 2.0 * t)
		local factor = HARBOR_MIN_DAMP + smooth * (1.0 - HARBOR_MIN_DAMP)
		if factor < minFactor then return factor end
	end
	return minFactor
end

@native
function GerstnerWaveField.getHarborDamping(x: number, z: number): number
	local minFactor = 1.0
	for _, isl in ipairs(Islands.LIST) do
		minFactor = applyDampingForCenter(x, z, isl.center.X, isl.center.Z, isl.radius, minFactor)
		if minFactor <= HARBOR_MIN_DAMP then return HARBOR_MIN_DAMP end
	end
	-- Safe-harbor wave damping for all 6 Phenomenon islands (#21-#26)
	local phenomena = Islands.PHENOMENA
	if phenomena then
		for _, ph in ipairs(phenomena) do
			minFactor = applyDampingForCenter(x, z, ph.center.X, ph.center.Z, ph.radius, minFactor)
			if minFactor <= HARBOR_MIN_DAMP then return HARBOR_MIN_DAMP end
		end
	end
	return minFactor
end

-- SIMD hot kernel: returns (surfaceY, unitNormalVec: vector, foamFactor in [0, 1])
@native
local function sampleWaveKernel(x: number, z: number, serverTime: number, ampScale: number, mult: number): (number, vector, number)
	local h = 0.0
	local dHdx = 0.0
	local dHdz = 0.0
	local crestSum = 0.0

	for i = 1, 4 do
		local o = OCTAVES[i]
		local arg = (x * o.dirX + z * o.dirZ) * o.freq + serverTime * o.speed + o.phase
		local s = math.sin(arg)
		local c = math.cos(arg)
		local a = o.amp * ampScale
		h += (s + 0.16 * (c * c - s * s)) * a
		local slope = c * o.freq * a
		dHdx += slope * o.dirX
		dHdz += slope * o.dirZ
		if s > 0.35 then
			crestSum += (s - 0.35) * o.steep * mult
		end
	end

	local nv: vector = vector.create(-dHdx, 1.0, -dHdz)
	local len = math.sqrt(nv.x * nv.x + nv.y * nv.y + nv.z * nv.z)
	if len <= 1e-6 then
		nv = fallbackZeroNormal()
	else
		local invLen = 1.0 / len
		nv = vector.create(nv.x * invLen, nv.y * invLen, nv.z * invLen)
	end
	local foam = math.clamp(crestSum, 0.0, 1.0)
	return OCEAN_Y + h, nv, foam
end

-- Exported SIMD wave sampler returning (surfaceY, unitNormalVec: vector, foamFactor)
@native
function GerstnerWaveField.sampleWave(x: number, z: number, serverTime: number, swellMult: number?): (number, vector, number)
	local mult = swellMult or 1.0
	local damp = GerstnerWaveField.getHarborDamping(x, z)
	return sampleWaveKernel(x, z, serverTime, damp * mult, mult)
end

-- Exported Vector3 wrapper matching (surfaceY, unitNormal: Vector3)
@native
function GerstnerWaveField.sampleHeightAndNormal(x: number, z: number, serverTime: number, swellMult: number?): (number, Vector3)
	local mult = swellMult or 1.0
	local damp = GerstnerWaveField.getHarborDamping(x, z)
	local y, nv = sampleWaveKernel(x, z, serverTime, damp * mult, mult)
	return y, Vector3.new(nv.x, nv.y, nv.z)
end

-- Returns (surfaceY, unitNormal: Vector3, foamFactor in [0, 1])
@native
function GerstnerWaveField.samplePoint(x: number, z: number, serverTime: number, swellMult: number?): (number, Vector3, number)
	local mult = swellMult or 1.0
	local damp = GerstnerWaveField.getHarborDamping(x, z)
	local y, nv, foam = sampleWaveKernel(x, z, serverTime, damp * mult, mult)
	return y, Vector3.new(nv.x, nv.y, nv.z), foam
end

@native
function GerstnerWaveField.sampleHeight(x: number, z: number, serverTime: number, swellMult: number?): number
	local mult = swellMult or 1.0
	local damp = GerstnerWaveField.getHarborDamping(x, z)
	local y = sampleWaveKernel(x, z, serverTime, damp * mult, mult)
	return y
end

-- Dynamic phenomenon evacuation raft height: peak-crest-safe above 2.05x Maelstrom swell (never submerged in a trough)
@native
function GerstnerWaveField.getEvacRaftY(x: number?, z: number?, serverTime: number?, swellMult: number?): number
	if x ~= nil and z ~= nil then
		local t = serverTime or 0.0
		local mult = swellMult or MAELSTROM_SWELL_MULT
		local damp = GerstnerWaveField.getHarborDamping(x, z)
		local peakCrestY = OCEAN_Y + TOTAL_OCTAVE_AMP * OCTAVE_PEAK_FACTOR * damp * mult
		local waveY = GerstnerWaveField.sampleHeight(x, z, t, mult)
		return math.max(waveY, peakCrestY) + EVAC_RAFT_WAVE_CLEARANCE
	end
	return OCEAN_Y + EVAC_RAFT_Y_OFFSET
end

-- Helper to transform local offset to world XZ without relying on PointToWorldSpace in headless VM
local function transformOffset(cf: CFrame, localOff: Vector3): Vector3
	if typeof(cf) == "CFrame" then
		local worldPos: Vector3 = (cf:PointToWorldSpace(localOff))
		return worldPos
	end
	local pos = cf.Position or Vector3.new(0, 0, 0)
	return Vector3.new(pos.X + localOff.X, pos.Y + localOff.Y, pos.Z + localOff.Z)
end

-- 6-Point Hull Buoyancy Sampler:
--   Bow, Stern, Port-Fore, Port-Aft, Starboard-Fore, Starboard-Aft
-- Returns: (avgY, pitchRad, rollRad, avgFoam)
@native
function GerstnerWaveField.sample6PointHull(cf: CFrame, halfL: number, halfW: number, serverTime: number, maxTiltRad: number, swellMult: number?): (number, number, number, number)
	local pBow = transformOffset(cf, Vector3.new(0, 0, -halfL))
	local pStern = transformOffset(cf, Vector3.new(0, 0, halfL))
	local pPortFore = transformOffset(cf, Vector3.new(-halfW, 0, -halfL * 0.45))
	local pPortAft = transformOffset(cf, Vector3.new(-halfW, 0, halfL * 0.45))
	local pStbdFore = transformOffset(cf, Vector3.new(halfW, 0, -halfL * 0.45))
	local pStbdAft = transformOffset(cf, Vector3.new(halfW, 0, halfL * 0.45))

	local yBow, _, fBow = GerstnerWaveField.sampleWave(pBow.X, pBow.Z, serverTime, swellMult)
	local yStern, _, fStern = GerstnerWaveField.sampleWave(pStern.X, pStern.Z, serverTime, swellMult)
	local yPF, _, fPF = GerstnerWaveField.sampleWave(pPortFore.X, pPortFore.Z, serverTime, swellMult)
	local yPA, _, fPA = GerstnerWaveField.sampleWave(pPortAft.X, pPortAft.Z, serverTime, swellMult)
	local ySF, _, fSF = GerstnerWaveField.sampleWave(pStbdFore.X, pStbdFore.Z, serverTime, swellMult)
	local ySA, _, fSA = GerstnerWaveField.sampleWave(pStbdAft.X, pStbdAft.Z, serverTime, swellMult)

	local avgY = (yBow + yStern + yPF + yPA + ySF + ySA) / 6.0
	local avgFoam = (fBow + fStern + fPF + fPA + fSF + fSA) / 6.0

	local foreY = (yBow + (yPF + ySF) * 0.5) * 0.5
	local aftY = (yStern + (yPA + ySA) * 0.5) * 0.5
	local portY = (yPF + yPA) * 0.5
	local stbdY = (ySF + ySA) * 0.5

	local pitch = math.clamp(math.atan2(foreY - aftY, math.max(1.0, halfL * 1.45)), -maxTiltRad, maxTiltRad)
	local roll = math.clamp(math.atan2(portY - stbdY, math.max(1.0, halfW * 2.0)), -maxTiltRad, maxTiltRad)

	return avgY, pitch, roll, avgFoam
end

-- #16 Skyfall Trench 90-degree vertical waterfall spline lock
-- Returns (inWaterfall, progressAlpha in [0,1], splinePos, tangentDir)
@native
function GerstnerWaveField.evaluateWaterfallSpline(pos: Vector3): (boolean, number, Vector3, Vector3)
	local dx = pos.X - skyTrenchBaseEntry.X
	local dz = pos.Z - skyTrenchBaseEntry.Z
	local horizDist = math.sqrt(dx * dx + dz * dz)

	if horizDist > SKY_TRENCH_LOCK_RADIUS or pos.Y < OCEAN_Y - 8.0 or pos.Y > SKY_TRENCH_CREST_Y + 14.0 then return false, 0, Vector3.new(0, 0, 0), Vector3.new(0, 0, -1) end

	local heightSpan = math.max(1.0, SKY_TRENCH_CREST_Y - SKY_TRENCH_BASE_Y)
	local alpha = math.clamp((pos.Y - SKY_TRENCH_BASE_Y) / heightSpan, 0.0, 1.0)
	local inwardOffset = alpha * 22.0
	local sp = Vector3.new(skyTrenchBaseEntry.X - skyTrenchDockDir.X * inwardOffset, SKY_TRENCH_BASE_Y + alpha * heightSpan, skyTrenchBaseEntry.Z - skyTrenchDockDir.Z * inwardOffset)
	-- Steep vertical tangent curving smoothly inward near the upper lock crest
	local rawTan: vector = vector.create(-skyTrenchDockDir.X * (0.28 + 0.45 * alpha), 1.0 - 0.35 * alpha, -skyTrenchDockDir.Z * (0.28 + 0.45 * alpha))
	local tLen = math.sqrt(rawTan.x * rawTan.x + rawTan.y * rawTan.y + rawTan.z * rawTan.z)
	local invT = if tLen > 1e-6 then 1.0 / tLen else 1.0
	local tangentDir = Vector3.new(rawTan.x * invT, rawTan.y * invT, rawTan.z * invT)

	return true, alpha, sp, tangentDir
end

function GerstnerWaveField.getWeatherAdjustedSwell(pos: Vector3, serverTime: number): (number, SeaWeatherConfig.WeatherSample)
	local sample = SeaWeatherConfig.sampleWeatherAt(pos, serverTime)
	return sample.cell.swellMult, sample
end

function GerstnerWaveField.getSkyTrenchEntry(): Vector3 return skyTrenchBaseEntry end

return GerstnerWaveField
