--!strict
-- Deterministic 3-octave Gerstner-lite wave sampling synced via Workspace:GetServerTimeNow()
-- Zero per-sample sqrt/division for 8GB-RAM & 14-boat buoyancy budgets.
-- Includes calm-harbor damping near permanent islands (#0..#20).

local Islands = require(script.Parent:WaitForChild("Islands"))

export type WaveOctave = {
	dirX: number,
	dirZ: number,
	freq: number,
	amp: number,
	speed: number,
	phase: number,
}

local WaveMath = {}

-- Precomputed normalized wave directions (no per-sample sqrt)
local OCTAVES: { WaveOctave } = {
	{ dirX = 0.894427, dirZ = 0.447214, freq = 0.042, amp = 1.15, speed = 1.35, phase = 0.0 },
	{ dirX = -0.554700, dirZ = 0.832050, freq = 0.089, amp = 0.55, speed = 2.05, phase = 1.7 },
	{ dirX = 0.316228, dirZ = -0.948683, freq = 0.165, amp = 0.25, speed = 2.85, phase = 3.9 },
}

local HARBOR_DAMP_MARGIN = 120 -- Calm water extends radius + 120 studs beyond each island center
local FULL_SWELL_EXTRA = 260   -- Ramp smoothly from calm to full swell over 260 studs

-- Returns damping factor in [0.12, 1.0] without using sqrt
@native
function WaveMath.getHarborDamping(x: number, z: number): number
	local minFactor = 1.0
	for _, isl in ipairs(Islands.LIST) do
		local dx = x - isl.center.X
		local dz = z - isl.center.Z
		local distSq = dx * dx + dz * dz
		local innerR = isl.radius + HARBOR_DAMP_MARGIN
		local outerR = innerR + FULL_SWELL_EXTRA
		if distSq <= innerR * innerR then
			return 0.12
		elseif distSq < outerR * outerR then
			local invSpan = 1 / (outerR * outerR - innerR * innerR)
			local alpha = (distSq - innerR * innerR) * invSpan
			local factor = 0.12 + alpha * 0.88
			if factor < minFactor then
				minFactor = factor
			end
		end
	end
	return minFactor
end

-- Deterministic ocean surface Y at world (x, z) and server timestamp t
@native
function WaveMath.sampleHeight(x: number, z: number, t: number, seaMultiplier: number?): number
	local mult = seaMultiplier or 1.0
	local damp = WaveMath.getHarborDamping(x, z)
	local h = 0
	for i = 1, 3 do
		local o = OCTAVES[i]
		local arg = (x * o.dirX + z * o.dirZ) * o.freq + t * o.speed + o.phase
		-- Slight trochoidal sharpening via sin + 0.18*cos(2*arg)
		h += (math.sin(arg) + 0.18 * math.cos(arg + arg)) * o.amp
	end
	return Islands.OCEAN_Y + h * damp * mult
end

-- Fast 4-point boat buoyancy plane sample: returns average Y, pitch angle (rad), roll angle (rad)
@native
function WaveMath.sampleHullPlane(
	bowPos: Vector3,
	sternPos: Vector3,
	portPos: Vector3,
	starboardPos: Vector3,
	t: number,
	maxTiltRad: number,
	seaMultiplier: number?
): (number, number, number)
	local yBow = WaveMath.sampleHeight(bowPos.X, bowPos.Z, t, seaMultiplier)
	local yStern = WaveMath.sampleHeight(sternPos.X, sternPos.Z, t, seaMultiplier)
	local yPort = WaveMath.sampleHeight(portPos.X, portPos.Z, t, seaMultiplier)
	local yStarboard = WaveMath.sampleHeight(starboardPos.X, starboardPos.Z, t, seaMultiplier)

	local avgY = (yBow + yStern + yPort + yStarboard) * 0.25

	local lengthSpan = math.max(1, (bowPos - sternPos).Magnitude)
	local beamSpan = math.max(1, (starboardPos - portPos).Magnitude)

	local pitch = math.clamp(math.atan2(yBow - yStern, lengthSpan), -maxTiltRad, maxTiltRad)
	local roll = math.clamp(math.atan2(yPort - yStarboard, beamSpan), -maxTiltRad, maxTiltRad)

	return avgY, pitch, roll
end

return WaveMath
