--!strict
-- Beast Morph, Mobility & Naval Pose Clip Kernel
-- Extracted from HeadlessPoseSolver.luau so all solver modules stay < 600 LOC.
-- Provides zero-allocation track clock stepping, marker queueing, priority/additive
-- blending, forward kinematics, and beast spline/wing/digitigrade pose helpers.

local PoseClips_Combat = require(script.Parent:WaitForChild("PoseClips_Combat"))

local PoseClips_BeastAndNav = {}

local EPSILON = PoseClips_Combat.EPSILON
local MAX_CATCHUP_LOOPS = 32

local ALLOWED_WINDOWS: { [string]: boolean } = {
	HitFrame = true,
	ParryWindow = true,
	Footstep = true,
	GuardBreak = true,
}

PoseClips_BeastAndNav.BEAST_AND_NAV_CLIP_IDS = {
	dash_burst = true,
	air_step = true,
	swim_stroke = true,
	turret_reload = true,
	beast_idle = true,
	beast_sprint = true,
	beast_roar = true,
	beast_claw_slash = true,
} :: { [string]: boolean }

function PoseClips_BeastAndNav.isBeastOrNavClip(clipId: string): boolean return PoseClips_BeastAndNav.BEAST_AND_NAV_CLIP_IDS[clipId] == true end

-- Serpentine spline wave helper (used by v750 Bone.Transform & BindToAnimation fallback)
@native
function PoseClips_BeastAndNav.sampleSerpentineSegmentAngles(segIndex: number, totalSegs: number, phaseRad: number, ampDeg: number?): (number, number, number)
	local amp = math.rad(ampDeg or 18)
	local t = segIndex / math.max(1, totalSegs)
	local waveYaw = math.sin(phaseRad - segIndex * 0.72) * amp * (0.55 + t * 0.65)
	local wavePitch = math.cos(phaseRad * 0.5 - segIndex * 0.45) * amp * 0.25
	return wavePitch, waveYaw, 0
end

-- Winged Raptor 3-segment fold angles (inner spar, forearm, primary feathers)
@native
function PoseClips_BeastAndNav.sampleRaptorWingFold(foldAlpha: number, flapPhaseRad: number): (number, number, number)
	local f = math.clamp(foldAlpha, 0, 1)
	local flap = math.sin(flapPhaseRad) * (1 - f) * math.rad(28)
	local inner = math.rad(-12 + f * 56) + flap
	local mid = math.rad(-8 - f * 72) + flap * 0.65
	local tip = math.rad(4 + f * 94) + flap * 0.4
	return inner, mid, tip
end

local function enqueueMarker(rig: any, qCount: number, clipId: string, marker: any, trackCb: any): number
	local n = qCount + 1
	rig.pendingClipId[n] = clipId
	rig.pendingName[n] = marker.name
	rig.pendingValue[n] = marker.value
	rig.pendingTime[n] = marker.time
	rig.pendingCb[n] = trackCb
	return n
end

local function collectMarkersInRange(rig: any, qCount: number, clip: any, lo: number, hi: number, includeLo: boolean, trackCb: any): number
	local markers = clip.markers
	for i = 1, #markers do
		local m = markers[i]
		local mt = m.time
		local inRange = if includeLo then (mt >= lo and mt <= hi) else (mt > lo and mt <= hi)
		if inRange then qCount = enqueueMarker(rig, qCount, clip.id, m, trackCb) end
	end
	return qCount
end

function PoseClips_BeastAndNav.flushMarkerQueue(rig: any, qCount: number)
	if qCount <= 0 then return end
	local globalListeners = rig.markerListeners
	local windowMap = rig.windowListeners
	for i = 1, qCount do
		local cId = rig.pendingClipId[i]
		local mName = rig.pendingName[i]
		local mVal = rig.pendingValue[i]
		local mTime = rig.pendingTime[i]
		local trCb: unknown = rig.pendingCb[i]
		rig.pendingCb[i] = nil

		if type(trCb) == "function" then (trCb :: (string, string, string, number) -> ())(cId, mName, mVal, mTime) end
		for j = 1, #globalListeners do
			globalListeners[j](cId, mName, mVal, mTime)
		end
		if ALLOWED_WINDOWS[mName] then
			local wList = windowMap[mName]
			if wList then
				for j = 1, #wList do
					wList[j](cId, mName, mVal, mTime)
				end
			end
		end
	end
end

@native
function PoseClips_BeastAndNav.stepTracksAndBlend(rig: any, safeDt: number, maxTracks: number): (number, number)
	local jointCount = rig.jointCount
	local tracks = rig.tracks
	local qCount = 0
	local activeCount = 0

	for i = 1, maxTracks do
		local tr = tracks[i]
		if tr.active and tr.clip then
			local clip = tr.clip
			local dur = clip.duration

			if tr.stopping then
				local stepW = if tr.fadeOut > EPSILON then (safeDt / tr.fadeOut) else 1
				tr.weight -= stepW
				if tr.weight <= 0 then
					tr.weight = 0
					tr.active = false
					tr.clip = nil
					tr.onMarker = nil
					if tr.clipId ~= "" and rig.clipToSlot[tr.clipId] == i then rig.clipToSlot[tr.clipId] = nil end
				end
			elseif tr.weight < tr.targetWeight then
				local stepW = if tr.fadeIn > EPSILON then (safeDt / tr.fadeIn) else 1
				tr.weight = math.min(tr.targetWeight, tr.weight + stepW)
			elseif tr.weight > tr.targetWeight then
				local stepW = if tr.fadeOut > EPSILON then (safeDt / tr.fadeOut) else 1
				tr.weight = math.max(tr.targetWeight, tr.weight - stepW)
			end

			if tr.active then
				local prevTime = tr.time
				local advance = safeDt * tr.speed
				local newTime = prevTime + advance

				if tr.justStarted then
					tr.justStarted = false
					if clip.hasZeroMarker then qCount = collectMarkersInRange(rig, qCount, clip, 0, EPSILON, true, tr.onMarker) end
				end

				if tr.looped then
					local remaining = advance
					local cursor = prevTime
					local loopsHandled = 0
					if remaining > 0 then
						local toEnd = dur - cursor
						if remaining >= toEnd and toEnd >= 0 then
							qCount = collectMarkersInRange(rig, qCount, clip, cursor, dur, false, tr.onMarker)
							remaining -= toEnd
							cursor = 0
							tr.loopCount += 1
							loopsHandled += 1
							if clip.hasZeroMarker then qCount = collectMarkersInRange(rig, qCount, clip, 0, EPSILON, true, tr.onMarker) end
							while remaining >= dur and loopsHandled < MAX_CATCHUP_LOOPS do
								qCount = collectMarkersInRange(rig, qCount, clip, EPSILON, dur, false, tr.onMarker)
								remaining -= dur
								tr.loopCount += 1
								loopsHandled += 1
								if clip.hasZeroMarker then qCount = collectMarkersInRange(rig, qCount, clip, 0, EPSILON, true, tr.onMarker) end
							end
							if remaining >= dur then remaining = remaining % dur end
							if remaining > EPSILON then qCount = collectMarkersInRange(rig, qCount, clip, EPSILON, remaining, false, tr.onMarker) end
							tr.time = remaining
						else
							qCount = collectMarkersInRange(rig, qCount, clip, cursor, newTime, false, tr.onMarker)
							tr.time = newTime
						end
					end
				else
					local clampedNew = if newTime > dur then dur else newTime
					if clampedNew > prevTime then qCount = collectMarkersInRange(rig, qCount, clip, prevTime, clampedNew, false, tr.onMarker) end
					tr.time = clampedNew
					if newTime >= dur and not tr.stopping then
						if tr.fadeOut <= EPSILON then
							tr.active = false
							tr.clip = nil
							tr.weight = 0
							tr.onMarker = nil
							if tr.clipId ~= "" and rig.clipToSlot[tr.clipId] == i then rig.clipToSlot[tr.clipId] = nil end
						else
							tr.stopping = true
							tr.targetWeight = 0
						end
					end
				end

				if tr.active then
					activeCount += 1
					rig.sortedTrackIdx[activeCount] = i
				end
			end
		end
	end
	rig.activeTrackCount = activeCount

	local basePx, basePy, basePz = rig.basePx, rig.basePy, rig.basePz
	local baseQx, baseQy, baseQz, baseQw = rig.baseQx, rig.baseQy, rig.baseQz, rig.baseQw
	local remWeight = rig.remWeight
	local addPx, addPy, addPz = rig.addPx, rig.addPy, rig.addPz
	local addQx, addQy, addQz, addQw = rig.addQx, rig.addQy, rig.addQz, rig.addQw

	for j = 1, jointCount do
		basePx[j], basePy[j], basePz[j] = 0, 0, 0
		baseQx[j], baseQy[j], baseQz[j], baseQw[j] = 0, 0, 0, 1
		remWeight[j] = 1
		addPx[j], addPy[j], addPz[j] = 0, 0, 0
		addQx[j], addQy[j], addQz[j], addQw[j] = 0, 0, 0, 1
	end

	-- Insertion-sort active track indices by priority DESC, sortOrder DESC
	local sorted = rig.sortedTrackIdx
	for i = 2, activeCount do
		local keyIdx = sorted[i]
		local keyTr = tracks[keyIdx]
		local keyPrio, keySeq = keyTr.priority, keyTr.sortOrder
		local pos = i - 1
		while pos >= 1 do
			local cmpTr = tracks[sorted[pos]]
			if cmpTr.priority < keyPrio or (cmpTr.priority == keyPrio and cmpTr.sortOrder < keySeq) then
				sorted[pos + 1] = sorted[pos]
				pos -= 1
			else
				break
			end
		end
		sorted[pos + 1] = keyIdx
	end

	local sampleJoint = PoseClips_Combat.sampleJointTrack
	local quatSlerp = PoseClips_Combat.quatSlerp
	local quatMul = PoseClips_Combat.quatMul
	local quatNorm = PoseClips_Combat.quatNormalize

	for s = 1, activeCount do
		local tr = tracks[sorted[s]]
		local clip = tr.clip
		local trWeight = tr.weight
		if clip and trWeight > EPSILON then
			local jTracks = clip.jointTracks
			local sampleTime = tr.time
			local maskEnabled, maskFlags = tr.maskEnabled, tr.maskFlags
			local isAdditive = tr.additive

			for k = 1, #jTracks do
				local jt = jTracks[k]
				local jIdx = jt.jointIndex
				if (not maskEnabled) or maskFlags[jIdx] then
					local px, py, pz, qx, qy, qz, qw = sampleJoint(jt, sampleTime)
					if isAdditive then
						addPx[jIdx] += px * trWeight
						addPy[jIdx] += py * trWeight
						addPz[jIdx] += pz * trWeight
						local sQx, sQy, sQz, sQw = quatSlerp(0, 0, 0, 1, qx, qy, qz, qw, trWeight)
						local nQx, nQy, nQz, nQw = quatMul(addQx[jIdx], addQy[jIdx], addQz[jIdx], addQw[jIdx], sQx, sQy, sQz, sQw)
						addQx[jIdx], addQy[jIdx], addQz[jIdx], addQw[jIdx] = nQx, nQy, nQz, nQw
					else
						local rem = remWeight[jIdx]
						if rem > EPSILON then
							local eff = if trWeight < rem then trWeight else rem
							local totalClaimed = 1 - rem
							local blendAlpha = eff / (totalClaimed + eff)
							if totalClaimed <= EPSILON then
								basePx[jIdx], basePy[jIdx], basePz[jIdx] = px, py, pz
								baseQx[jIdx], baseQy[jIdx], baseQz[jIdx], baseQw[jIdx] = qx, qy, qz, qw
							else
								basePx[jIdx] += (px - basePx[jIdx]) * blendAlpha
								basePy[jIdx] += (py - basePy[jIdx]) * blendAlpha
								basePz[jIdx] += (pz - basePz[jIdx]) * blendAlpha
								local bQx, bQy, bQz, bQw = quatSlerp(baseQx[jIdx], baseQy[jIdx], baseQz[jIdx], baseQw[jIdx], qx, qy, qz, qw, blendAlpha)
								baseQx[jIdx], baseQy[jIdx], baseQz[jIdx], baseQw[jIdx] = bQx, bQy, bQz, bQw
							end
							remWeight[jIdx] = rem - eff
						end
					end
				end
			end
		end
	end

	local localPx, localPy, localPz = rig.localPx, rig.localPy, rig.localPz
	local localQx, localQy, localQz, localQw = rig.localQx, rig.localQy, rig.localQz, rig.localQw

	for j = 1, jointCount do
		local rem = remWeight[j]
		local bpx, bpy, bpz = basePx[j], basePy[j], basePz[j]
		local bqx, bqy, bqz, bqw = baseQx[j], baseQy[j], baseQz[j], baseQw[j]
		if rem >= 1 - EPSILON then
			bpx, bpy, bpz = 0, 0, 0
			bqx, bqy, bqz, bqw = 0, 0, 0, 1
		elseif rem > EPSILON then
			local keep = 1 - rem
			bpx *= keep
			bpy *= keep
			bpz *= keep
			bqx, bqy, bqz, bqw = quatSlerp(0, 0, 0, 1, bqx, bqy, bqz, bqw, keep)
		end

		localPx[j] = bpx + addPx[j]
		localPy[j] = bpy + addPy[j]
		localPz[j] = bpz + addPz[j]
		local fqx, fqy, fqz, fqw = quatMul(bqx, bqy, bqz, bqw, addQx[j], addQy[j], addQz[j], addQw[j])
		localQx[j], localQy[j], localQz[j], localQw[j] = quatNorm(fqx, fqy, fqz, fqw)
	end

	return activeCount, qCount
end

@native
function PoseClips_BeastAndNav.ensureForwardKinematics(rig: any)
	if not rig.fkDirty then return end
	rig.fkDirty = false
	local n = rig.jointCount
	local parentIndex = rig.parentIndex
	local restPx, restPy, restPz = rig.restPx, rig.restPy, rig.restPz
	local localPx, localPy, localPz = rig.localPx, rig.localPy, rig.localPz
	local localQx, localQy, localQz, localQw = rig.localQx, rig.localQy, rig.localQz, rig.localQw
	local worldPx, worldPy, worldPz = rig.worldPx, rig.worldPy, rig.worldPz
	local worldQx, worldQy, worldQz, worldQw = rig.worldQx, rig.worldQy, rig.worldQz, rig.worldQw
	local rotatePt = PoseClips_Combat.rotatePointByQuat
	local quatMul = PoseClips_Combat.quatMul
	local quatNorm = PoseClips_Combat.quatNormalize

	for j = 1, n do
		local pIdx = parentIndex[j]
		local lx, ly, lz = restPx[j] + localPx[j], restPy[j] + localPy[j], restPz[j] + localPz[j]
		if pIdx == 0 then
			worldPx[j], worldPy[j], worldPz[j] = lx, ly, lz
			worldQx[j], worldQy[j], worldQz[j], worldQw[j] = localQx[j], localQy[j], localQz[j], localQw[j]
		else
			local rx, ry, rz = rotatePt(worldQx[pIdx], worldQy[pIdx], worldQz[pIdx], worldQw[pIdx], lx, ly, lz)
			worldPx[j], worldPy[j], worldPz[j] = worldPx[pIdx] + rx, worldPy[pIdx] + ry, worldPz[pIdx] + rz
			local wx, wy, wz, ww = quatMul(worldQx[pIdx], worldQy[pIdx], worldQz[pIdx], worldQw[pIdx], localQx[j], localQy[j], localQz[j], localQw[j])
			worldQx[j], worldQy[j], worldQz[j], worldQw[j] = quatNorm(wx, wy, wz, ww)
		end
	end
end

return PoseClips_BeastAndNav
