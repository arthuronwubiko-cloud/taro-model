--!strict
--!native
-- 16-Slot Context Steering Solver (Pure Math, Zero Roblox Instance Dependencies)
-- Runs cleanly inside Parallel Luau Actor VMs via SharedTable AND in headless Luau.
-- Features:
--   * 16 radial bins (22.5 deg step)
--   * Combat ring bands: 8.5 Melee / 15.5 Polearm / 34.0 Rifleman
--   * Danger masks: hazards, cliffs/dropoffs, ally separation, safe-pier zones
--   * 0.70 / 0.30 temporal hysteresis smoothing
--   * Parabolic peak interpolation across (best-1, best, best+1) for continuous heading

export type CombatRingKind = "Melee" | "Polearm" | "Rifleman"

export type ObstaclePoint = {
	x: number,
	z: number,
	radius: number,
	weight: number?,
}

export type SafeZoneCircle = {
	x: number,
	z: number,
	radius: number,
}

export type SteeringInput = {
	id: any,
	x: number,
	z: number,
	targetX: number,
	targetZ: number,
	ringKind: CombatRingKind?,
	desiredRange: number?,
	strafeSign: number?,
	allyPositions: { ObstaclePoint }?,
	hazards: { ObstaclePoint }?,
	cliffs: { ObstaclePoint }?,
	safePiers: { SafeZoneCircle }?,
	prevWeights: { number }?,
}

export type SteeringResult = {
	id: any,
	dirX: number,
	dirZ: number,
	score: number,
	bestBin: number,
	weights: { number },
	inRingBand: boolean,
}

local BIN_COUNT = 16
local STEP_RAD = (math.pi * 2) / BIN_COUNT
local HYSTERESIS_PREV = 0.70
local HYSTERESIS_NEW = 0.30
local RING_BAND_HALF_WIDTH = 2.25
local DANGER_MASK_THRESHOLD = 0.65

local RING_RADIUS: { [string]: number } = {
	Melee = 8.5,
	Polearm = 15.5,
	Rifleman = 34.0,
}

-- Precomputed unit direction table for the 16 radial 22.5-degree bins
local BIN_COS: { number } = table.create(BIN_COUNT, 0.0)
local BIN_SIN: { number } = table.create(BIN_COUNT, 0.0)
for i = 1, BIN_COUNT do
	local ang = (i - 1) * STEP_RAD
	BIN_COS[i] = math.cos(ang)
	BIN_SIN[i] = math.sin(ang)
end

local ContextSteeringSolver = {}
ContextSteeringSolver.BIN_COUNT = BIN_COUNT
ContextSteeringSolver.STEP_DEG = 22.5
ContextSteeringSolver.HYSTERESIS_PREV = HYSTERESIS_PREV
ContextSteeringSolver.HYSTERESIS_NEW = HYSTERESIS_NEW
ContextSteeringSolver.DANGER_MASK_THRESHOLD = DANGER_MASK_THRESHOLD
ContextSteeringSolver.RING_RADIUS = RING_RADIUS

local function isFinite(v: number): boolean return v == v and v ~= math.huge and v ~= -math.huge end

function ContextSteeringSolver.getRingRadius(ringKind: CombatRingKind?, overrideRange: number?): number
	if overrideRange ~= nil and isFinite(overrideRange) and overrideRange > 0 then return overrideRange end
	if ringKind and RING_RADIUS[ringKind] then return RING_RADIUS[ringKind] end
	return RING_RADIUS.Melee
end

function ContextSteeringSolver.getBinDirection(binIndex: number): (number, number)
	local idx = ((math.floor(binIndex) - 1) % BIN_COUNT) + 1
	return BIN_COS[idx], BIN_SIN[idx]
end

local function accumulateDangerCircle(danger: { number }, selfX: number, selfZ: number, obsX: number, obsZ: number, obsRadius: number, weight: number)
	local dx = obsX - selfX
	local dz = obsZ - selfZ
	local distSq = dx * dx + dz * dz
	local maxCheck = obsRadius + 10.0
	if distSq > maxCheck * maxCheck then return end
	local dist = math.sqrt(distSq)
	local nx = if dist > 0.001 then (dx / dist) else 1.0
	local nz = if dist > 0.001 then (dz / dist) else 0.0
	local proximity = math.clamp(1.0 - (dist / math.max(0.5, maxCheck)), 0.0, 1.0)
	local hardFactor = if dist < obsRadius then 1.0 else proximity
	local peak = math.clamp(hardFactor * weight, 0.0, 1.5)
	if peak <= 0.001 then return end
	for i = 1, BIN_COUNT do
		local d = BIN_COS[i] * nx + BIN_SIN[i] * nz
		if d > 0 then
			local pen = peak * d * d
			if pen > danger[i] then danger[i] = pen end
		end
	end
end

local function applyInterest(interest: { number }, prefX: number, prefZ: number, tangentX: number, tangentZ: number, radialWeight: number, strafeWeight: number)
	for i = 1, BIN_COUNT do
		local bx = BIN_COS[i]
		local bz = BIN_SIN[i]
		local rDot = bx * prefX + bz * prefZ
		local tDot = bx * tangentX + bz * tangentZ
		local val = math.max(0, rDot) * radialWeight + math.max(0, tDot) * strafeWeight
		interest[i] = math.clamp(val, 0.0, 1.25)
	end
end

local function parabolicInterpolateBin(weights: { number }, bestIdx: number): number
	local prevIdx = if bestIdx == 1 then BIN_COUNT else (bestIdx - 1)
	local nextIdx = if bestIdx == BIN_COUNT then 1 else (bestIdx + 1)
	local yL = weights[prevIdx]
	local yC = weights[bestIdx]
	local yR = weights[nextIdx]
	local denom = yL - 2.0 * yC + yR
	if math.abs(denom) < 1e-6 then return (bestIdx - 1) * STEP_RAD end
	local offset = math.clamp(0.5 * (yL - yR) / denom, -0.5, 0.5)
	return ((bestIdx - 1) + offset) * STEP_RAD
end

function ContextSteeringSolver.blendWeights(prevWeights: { number }?, rawNet: { number }): { number }
	local out = table.create(BIN_COUNT, 0.0)
	if prevWeights and #prevWeights == BIN_COUNT then
		for i = 1, BIN_COUNT do
			local p = prevWeights[i]
			local r = rawNet[i]
			out[i] = (if isFinite(p) then p else 0.0) * HYSTERESIS_PREV + (if isFinite(r) then r else 0.0) * HYSTERESIS_NEW
		end
	else
		for i = 1, BIN_COUNT do
			local r = rawNet[i]
			out[i] = if isFinite(r) then r else 0.0
		end
	end
	return out
end

function ContextSteeringSolver.solve(input: SteeringInput): SteeringResult
	local sx = if isFinite(input.x) then input.x else 0
	local sz = if isFinite(input.z) then input.z else 0
	local tx = if isFinite(input.targetX) then input.targetX else sx
	local tz = if isFinite(input.targetZ) then input.targetZ else sz

	local toTargetX = tx - sx
	local toTargetZ = tz - sz
	local dist = math.sqrt(toTargetX * toTargetX + toTargetZ * toTargetZ)
	local fwdX = if dist > 0.001 then (toTargetX / dist) else 0.0
	local fwdZ = if dist > 0.001 then (toTargetZ / dist) else -1.0
	local sSign = if (input.strafeSign or 1) < 0 then -1.0 else 1.0
	local tanX = -fwdZ * sSign
	local tanZ = fwdX * sSign

	local desiredRange = ContextSteeringSolver.getRingRadius(input.ringKind, input.desiredRange)
	local ringDiff = dist - desiredRange
	local inRingBand = math.abs(ringDiff) <= RING_BAND_HALF_WIDTH

	local interest = table.create(BIN_COUNT, 0.0)
	if ringDiff > RING_BAND_HALF_WIDTH then
		-- Outside ring: approach strongly with mild tangential weave
		applyInterest(interest, fwdX, fwdZ, tanX, tanZ, 1.0, 0.22)
	elseif ringDiff < -RING_BAND_HALF_WIDTH then
		-- Inside ring: step back toward preferred band while orbiting
		applyInterest(interest, -fwdX, -fwdZ, tanX, tanZ, 0.82, 0.45)
	else
		-- Inside band: crisp tangential strafe around target
		applyInterest(interest, fwdX * (ringDiff / RING_BAND_HALF_WIDTH), fwdZ * (ringDiff / RING_BAND_HALF_WIDTH), tanX, tanZ, 0.25, 0.95)
	end

	local danger = table.create(BIN_COUNT, 0.0)

	local allies = input.allyPositions
	if allies then
		for i = 1, #allies do
			local a = allies[i]
			accumulateDangerCircle(danger, sx, sz, a.x, a.z, math.max(3.5, a.radius), a.weight or 0.90)
		end
	end

	local hazards = input.hazards
	if hazards then
		for i = 1, #hazards do
			local h = hazards[i]
			accumulateDangerCircle(danger, sx, sz, h.x, h.z, math.max(2.0, h.radius), h.weight or 1.35)
		end
	end

	local cliffs = input.cliffs
	if cliffs then
		for i = 1, #cliffs do
			local c = cliffs[i]
			accumulateDangerCircle(danger, sx, sz, c.x, c.z, math.max(3.0, c.radius), c.weight or 1.45)
		end
	end

	local piers = input.safePiers
	if piers then
		for i = 1, #piers do
			local p = piers[i]
			accumulateDangerCircle(danger, sx, sz, p.x, p.z, p.radius + 8.0, 1.50)
		end
	end

	local rawNet = table.create(BIN_COUNT, 0.0)
	for i = 1, BIN_COUNT do
		if danger[i] > DANGER_MASK_THRESHOLD then
			rawNet[i] = -0.25
		else
			local net = interest[i] - danger[i]
			rawNet[i] = if net > -0.25 then net else -0.25
		end
	end

	local blended = ContextSteeringSolver.blendWeights(input.prevWeights, rawNet)
	local bestIdx = 1
	local bestVal = blended[1]
	for i = 2, BIN_COUNT do
		if blended[i] > bestVal then
			bestVal = blended[i]
			bestIdx = i
		end
	end

	-- Fallback: if every direction is heavily blocked, steer strictly opposite mean danger
	if bestVal <= 0.0 then
		local dxSum, dzSum = 0.0, 0.0
		for i = 1, BIN_COUNT do
			dxSum -= BIN_COS[i] * danger[i]
			dzSum -= BIN_SIN[i] * danger[i]
		end
		local mag = math.sqrt(dxSum * dxSum + dzSum * dzSum)
		if mag > 0.001 then return {
			id = input.id,
			dirX = dxSum / mag,
			dirZ = dzSum / mag,
			score = bestVal,
			bestBin = bestIdx,
			weights = blended,
			inRingBand = inRingBand,
		} end
	end

	local smoothAngle = parabolicInterpolateBin(blended, bestIdx)
	return {
		id = input.id,
		dirX = math.cos(smoothAngle),
		dirZ = math.sin(smoothAngle),
		score = bestVal,
		bestBin = bestIdx,
		weights = blended,
		inRingBand = inRingBand,
	}
end

function ContextSteeringSolver.solveBatch(inputs: { SteeringInput }): { SteeringResult }
	local n = #inputs
	local out = table.create(n) :: { SteeringResult }
	for i = 1, n do
		out[i] = ContextSteeringSolver.solve(inputs[i])
	end
	return out
end

return ContextSteeringSolver
