--!strict
-- Combat Pose Clip Compiler, @native Quaternion Math & Track Sampler
-- Extracted from HeadlessPoseSolver.luau so all solver modules stay < 600 LOC.
-- Hardened for Feb 2027 AJU: enforces CubicV2 easing metadata and clamps markers
-- strictly before the final keyframe (duration - 0.016s) with zero deprecated Cubic.

export type PoseSpec = {
	jointName: string,
	parentName: string,
	cframe: { number },
}

export type MarkerSpec = {
	name: string,
	value: string?,
}

export type KeyframeSpec = {
	time: number,
	poses: { PoseSpec },
	markers: { MarkerSpec }?,
	easingStyle: string?,
}

export type ClipDef = {
	id: string,
	label: string?,
	category: string?,
	duration: number,
	looped: boolean?,
	priority: (string | number)?,
	fadeIn: number?,
	fadeOut: number?,
	easingStyle: string?,
	keyframes: { KeyframeSpec },
}

export type CompiledMarker = {
	time: number,
	name: string,
	value: string,
}

export type CompiledJointTrack = {
	jointIndex: number,
	jointName: string,
	times: { number },
	px: { number },
	py: { number },
	pz: { number },
	qx: { number },
	qy: { number },
	qz: { number },
	qw: { number },
}

export type CompiledClip = {
	id: string,
	duration: number,
	looped: boolean,
	priority: number,
	fadeIn: number,
	fadeOut: number,
	easingStyle: string,
	jointTracks: { CompiledJointTrack },
	markers: { CompiledMarker },
	hasZeroMarker: boolean,
}

export type RegisterJointFn = (name: string, parentName: string, rx: number, ry: number, rz: number) -> number

local PoseClips_Combat = {}

local EPSILON = 1e-6
local DEG_TO_RAD = math.pi / 180
local MARKER_END_MARGIN = 0.016

PoseClips_Combat.EPSILON = EPSILON
PoseClips_Combat.MARKER_END_MARGIN = MARKER_END_MARGIN

PoseClips_Combat.PRIORITY_MAP = {
	Core = 0,
	Idle = 1,
	Movement = 2,
	Action = 3,
	Action2 = 4,
	Action3 = 5,
	Action4 = 6,
} :: { [string]: number }

-- Canonical combat & defense clip IDs owned by this catalog slice
PoseClips_Combat.COMBAT_CLIP_IDS = {
	m1_melee_1 = true,
	m1_melee_2 = true,
	m1_melee_3 = true,
	m1_melee_4 = true,
	m1_melee_5 = true,
	m1_blade_1 = true,
	m1_blade_2 = true,
	m1_blade_3 = true,
	m1_polearm_1 = true,
	m1_polearm_2 = true,
	parry_stance = true,
	parry_deflect = true,
	guard_brace = true,
	guard_break = true,
	boss_bulwark_slam = true,
	boss_trickster_blink = true,
	boss_umbral_sweep = true,
	boss_verdant_bloom = true,
	boss_cataclysm_charge = true,
	boss_psionic_verdict = true,
} :: { [string]: boolean }

function PoseClips_Combat.isCombatClip(clipId: string): boolean return PoseClips_Combat.COMBAT_CLIP_IDS[clipId] == true end

function PoseClips_Combat.resolveSafeEasing(styleName: string?): string
	if styleName == nil or styleName == "" or styleName == "Cubic" then return "CubicV2" end
	return styleName
end

@native
function PoseClips_Combat.eulerDegToQuat(rxDeg: number, ryDeg: number, rzDeg: number): (number, number, number, number)
	local hx = rxDeg * DEG_TO_RAD * 0.5
	local hy = ryDeg * DEG_TO_RAD * 0.5
	local hz = rzDeg * DEG_TO_RAD * 0.5
	local sx, cx = math.sin(hx), math.cos(hx)
	local sy, cy = math.sin(hy), math.cos(hy)
	local sz, cz = math.sin(hz), math.cos(hz)

	local qx = sx * cy * cz + cx * sy * sz
	local qy = cx * sy * cz - sx * cy * sz
	local qz = cx * cy * sz + sx * sy * cz
	local qw = cx * cy * cz - sx * sy * sz
	local invLen = 1 / math.sqrt(qx * qx + qy * qy + qz * qz + qw * qw)
	return qx * invLen, qy * invLen, qz * invLen, qw * invLen
end

@native
function PoseClips_Combat.quatMul(ax: number, ay: number, az: number, aw: number, bx: number, by: number, bz: number, bw: number): (number, number, number, number)
	return aw * bx + ax * bw + ay * bz - az * by, aw * by - ax * bz + ay * bw + az * bx, aw * bz + ax * by - ay * bx + az * bw, aw * bw - ax * bx - ay * by - az * bz
end

@native
function PoseClips_Combat.quatNormalize(qx: number, qy: number, qz: number, qw: number): (number, number, number, number)
	local magSq = qx * qx + qy * qy + qz * qz + qw * qw
	if magSq < EPSILON then return 0, 0, 0, 1 end
	local inv = 1 / math.sqrt(magSq)
	return qx * inv, qy * inv, qz * inv, qw * inv
end

@native
function PoseClips_Combat.quatSlerp(ax: number, ay: number, az: number, aw: number, bx: number, by: number, bz: number, bw: number, t: number): (number, number, number, number)
	local dot = ax * bx + ay * by + az * bz + aw * bw
	if dot < 0 then
		dot = -dot
		bx, by, bz, bw = -bx, -by, -bz, -bw
	end
	if dot > 0.9995 then return PoseClips_Combat.quatNormalize(ax + (bx - ax) * t, ay + (by - ay) * t, az + (bz - az) * t, aw + (bw - aw) * t) end
	if dot > 1 then dot = 1 end
	local theta0 = math.acos(dot)
	local theta = theta0 * t
	local invSin = 1 / math.sin(theta0)
	local s0 = math.cos(theta) - dot * math.sin(theta) * invSin
	local s1 = math.sin(theta) * invSin
	return PoseClips_Combat.quatNormalize(s0 * ax + s1 * bx, s0 * ay + s1 * by, s0 * az + s1 * bz, s0 * aw + s1 * bw)
end

@native
function PoseClips_Combat.rotatePointByQuat(qx: number, qy: number, qz: number, qw: number, vx: number, vy: number, vz: number): (number, number, number)
	local qv = vector.create(qx, qy, qz)
	local vv = vector.create(vx, vy, vz)
	local uv = vector.cross(qv, vv)
	local uuv = vector.cross(qv, uv + vv * qw)
	local res = vv + uuv * 2
	return res.x, res.y, res.z
end

@native
function PoseClips_Combat.resolvePriority(prio: (string | number)?): number
	if type(prio) == "number" then return prio end
	if type(prio) == "string" then return PoseClips_Combat.PRIORITY_MAP[prio] or PoseClips_Combat.PRIORITY_MAP.Action end
	return PoseClips_Combat.PRIORITY_MAP.Action
end

function PoseClips_Combat.compileClip(def: ClipDef, registerJoint: RegisterJointFn): CompiledClip
	local duration = math.max(0.001, tonumber(def.duration) or 0.35)
	local maxMarkerTime = math.max(0, duration - MARKER_END_MARGIN)
	local trackMap: { [string]: CompiledJointTrack } = {}
	local jointTracks: { CompiledJointTrack } = {}
	local markers: { CompiledMarker } = {}
	local hasZeroMarker = false

	local kfList = def.keyframes
	local kfCount = #kfList
	local order: { number } = table.create(kfCount) :: { number }
	for i = 1, kfCount do
		order[i] = i
	end
	table.sort(order, function(a: number, b: number) return (tonumber(kfList[a].time) or 0) < (tonumber(kfList[b].time) or 0) end)

	for _, oi in ipairs(order) do
		local kf = kfList[oi]
		local t = math.clamp(tonumber(kf.time) or 0, 0, duration)
		if type(kf.poses) == "table" then
			for _, ps in ipairs(kf.poses) do
				local jName = ps.jointName
				if type(jName) == "string" and jName ~= "" then
					local pName = if type(ps.parentName) == "string" then ps.parentName else "HumanoidRootPart"
					local jIdx = registerJoint(jName, pName, 0, 0, 0)
					local jt: CompiledJointTrack? = trackMap[jName]
					if not jt then
						local created: CompiledJointTrack = {
							jointIndex = jIdx,
							jointName = jName,
							times = {},
							px = {},
							py = {},
							pz = {},
							qx = {},
							qy = {},
							qz = {},
							qw = {},
						}
						jt = created
						trackMap[jName] = created
						table.insert(jointTracks, created)
					end
					local jtValid = jt :: CompiledJointTrack
					local cf = ps.cframe
					local qx, qy, qz, qw = PoseClips_Combat.eulerDegToQuat(tonumber(cf[4]) or 0, tonumber(cf[5]) or 0, tonumber(cf[6]) or 0)
					local n = #jtValid.times + 1
					jtValid.times[n] = t
					jtValid.px[n] = tonumber(cf[1]) or 0
					jtValid.py[n] = tonumber(cf[2]) or 0
					jtValid.pz[n] = tonumber(cf[3]) or 0
					jtValid.qx[n], jtValid.qy[n], jtValid.qz[n], jtValid.qw[n] = qx, qy, qz, qw
				end
			end
		end

		if type(kf.markers) == "table" then
			local markerTime = if t >= duration - 1e-4 then maxMarkerTime else t
			for _, ms in ipairs(kf.markers) do
				if type(ms.name) == "string" and ms.name ~= "" then
					table.insert(markers, {
						time = markerTime,
						name = ms.name,
						value = if type(ms.value) == "string" then ms.value else "",
					})
					if markerTime <= EPSILON then hasZeroMarker = true end
				end
			end
		end
	end

	return {
		id = def.id,
		duration = duration,
		looped = def.looped == true,
		priority = PoseClips_Combat.resolvePriority(def.priority),
		fadeIn = math.max(0, tonumber(def.fadeIn) or 0.04),
		fadeOut = math.max(0, tonumber(def.fadeOut) or 0.08),
		easingStyle = PoseClips_Combat.resolveSafeEasing(def.easingStyle),
		jointTracks = jointTracks,
		markers = markers,
		hasZeroMarker = hasZeroMarker,
	}
end

@native
function PoseClips_Combat.sampleJointTrack(jt: CompiledJointTrack, sampleTime: number): (number, number, number, number, number, number, number)
	local times = jt.times
	local count = #times
	if count == 0 then return 0, 0, 0, 0, 0, 0, 1 end
	if count == 1 or sampleTime <= times[1] then return jt.px[1], jt.py[1], jt.pz[1], jt.qx[1], jt.qy[1], jt.qz[1], jt.qw[1] end
	if sampleTime >= times[count] then return jt.px[count], jt.py[count], jt.pz[count], jt.qx[count], jt.qy[count], jt.qz[count], jt.qw[count] end

	local hi = 2
	while hi < count and times[hi] < sampleTime do
		hi += 1
	end
	local lo = hi - 1
	local t0, t1 = times[lo], times[hi]
	local span = t1 - t0
	local alpha = if span > EPSILON then (sampleTime - t0) / span else 0

	local px = jt.px[lo] + (jt.px[hi] - jt.px[lo]) * alpha
	local py = jt.py[lo] + (jt.py[hi] - jt.py[lo]) * alpha
	local pz = jt.pz[lo] + (jt.pz[hi] - jt.pz[lo]) * alpha
	local qx, qy, qz, qw = PoseClips_Combat.quatSlerp(jt.qx[lo], jt.qy[lo], jt.qz[lo], jt.qw[lo], jt.qx[hi], jt.qy[hi], jt.qz[hi], jt.qw[hi], alpha)
	return px, py, pz, qx, qy, qz, qw
end

return PoseClips_Combat
