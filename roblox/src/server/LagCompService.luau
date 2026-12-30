--!strict
-- Hybrid Server Authority & 200ms (12-Tick) CFrame Ring-Buffer Lag-Compensated Hit Validator.
-- When Workspace.UseFixedSimulation is true and RunService:BindToSimulation is available:
--   * BindToSimulation performs rollback-safe velocity clamping & 60 Hz sampling (zero yields, zero GUI writes)
--   * PostSimulation syncs LagCompSimMode attribute cleanly
-- Falls back seamlessly to RunService.Heartbeat + 200ms CFrame rewind on standard configs.
-- Uses @native SIMD vector math and optional BinaryPacketCodec (< 64B buffer packets).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CombatConfig = require(Shared:WaitForChild("CombatConfig"))
local Remotes = require(Shared:WaitForChild("Remotes"))

local BinaryPacketCodec: any = nil
do
	local codecMod = Shared:FindFirstChild("BinaryPacketCodec")
	if codecMod then
		local ok, mod = pcall(require, codecMod)
		if ok then BinaryPacketCodec = mod end
	end
end

local HeadlessPoseSolver: any = nil
do
	local psMod = Shared:FindFirstChild("HeadlessPoseSolver")
	if psMod then
		local ok, mod = pcall(require, psMod)
		if ok then HeadlessPoseSolver = mod end
	end
end

local RemoteSanitizer: any = nil
do
	local rsMod = Shared:FindFirstChild("RemoteSanitizer")
	if rsMod then
		local ok, mod = pcall(require, rsMod)
		if ok then RemoteSanitizer = mod end
	end
end

local function assertBinaryBuf(buf: any, maxBytes: number): boolean
	local fn: ((any, number) -> boolean)? = if RemoteSanitizer and type(RemoteSanitizer.assertBinaryBuffer) == "function" then RemoteSanitizer.assertBinaryBuffer else nil
	if fn then return fn(buf, maxBytes) end
	if typeof(buf) ~= "buffer" then return false end
	local ok, n = pcall(buffer.len, buf)
	return ok and type(n) == "number" and n > 0 and n <= maxBytes
end

local function getUnreliableLagCompEvent(): any?
	local fn = (Remotes :: any).getUnreliableEvent
	if type(fn) ~= "function" then return nil end
	local ok, ev = pcall(fn, "LagCompUnreliable")
	if ok then return ev end
	return nil
end

type RingSample = {
	t: number,
	pos: any, -- SIMD vector from vector.create(x, y, z)
}

type PlayerRing = {
	samples: { RingSample },
	head: number,
	count: number,
}

-- Fixed-slot quantized int16 pose ring buffer (zero per-tick table allocations)
local TRACKED_LIMBS: { string } = {
	"UpperTorso",
	"Head",
	"LeftHand",
	"RightHand",
	"LeftFoot",
	"RightFoot",
}
local LIMB_INDEX: { [string]: number } = {}
for i, name in ipairs(TRACKED_LIMBS) do
	LIMB_INDEX[name] = i
end
local LIMB_COUNT = #TRACKED_LIMBS
local LIMB_STRIDE_BYTES = 6 -- 3 x int16 (x, y, z)
local SLOT_STRIDE_BYTES = LIMB_COUNT * LIMB_STRIDE_BYTES -- 36 bytes per tick
local POSE_QUANT_SCALE = 256 -- 1/256 stud precision (±127.99 studs)
local MAX_LIMB_OFFSET_STUDS = 16.0

type PoseRing = {
	times: { number },
	buf: buffer, -- RING_SIZE * SLOT_STRIDE_BYTES fixed-size binary buffer
	head: number,
	count: number,
}

local RING_SIZE = CombatConfig.LAG_COMP_TICKS or 12
local MAX_WINDOW_SEC = CombatConfig.LAG_COMP_WINDOW_SEC or 0.20
local LAG_SWITCH_WINDOW_SEC = 0.35
local DEFAULT_GRAVITY = 196.2
local MAX_REWIND_STUDS = CombatConfig.LAG_COMP_MAX_REWIND_STUDS or 18
local SAMPLE_INTERVAL_SEC = 1 / 60
local SNAPSHOT_BROADCAST_SEC = 1 / 15
local MAX_SIM_LINEAR_SPEED = 450 -- Rollback-safe horizontal/total impulse clamp (studs/s)

local LagCompService = {}
LagCompService.LAG_SWITCH_WINDOW_SEC = LAG_SWITCH_WINDOW_SEC
LagCompService.MAX_WINDOW_SEC = MAX_WINDOW_SEC

local rings: { [Player]: PlayerRing } = {}
local poseRings: { [Player]: PoseRing } = {}
local poseRigs: { [Player]: any } = {}
local lastSampleMeta: { [Player]: { t: number, pos: Vector3, vel: Vector3 } } = {}
local initialized = false
local accumulator = 0
local broadcastAccum = 0
local simMode = "Uninitialized"
local pendingSimModeSync = false

@native
local function quantizeI16(v: number): number
	local fn: ((number) -> number)? = if HeadlessPoseSolver and type(HeadlessPoseSolver.quantizeScalar) == "function" then HeadlessPoseSolver.quantizeScalar else nil
	if fn then return fn(v) end
	local q = math.floor(v * POSE_QUANT_SCALE + 0.5)
	if q > 32767 then
		return 32767
	elseif q < -32767 then
		return -32767
	end
	return q
end

@native
local function dequantizeI16(q: number): number
	local fn: ((number) -> number)? = if HeadlessPoseSolver and type(HeadlessPoseSolver.dequantizeScalar) == "function" then HeadlessPoseSolver.dequantizeScalar else nil
	if fn then return fn(q) end
	return q / POSE_QUANT_SCALE
end

local function getOrCreatePoseRing(target: Player): PoseRing
	local pr = poseRings[target]
	if not pr then
		pr = {
			times = table.create(RING_SIZE, 0),
			buf = buffer.create(RING_SIZE * SLOT_STRIDE_BYTES),
			head = 0,
			count = 0,
		}
		poseRings[target] = pr
	end
	return pr
end

@native
local function makeVec(x: number, y: number, z: number): any
	if vector and type(vector.create) == "function" then return vector.create(x, y, z) end
	return Vector3.new(x, y, z)
end

@native
local function vecDistSq(ax: number, ay: number, az: number, bx: number, by: number, bz: number): number
	local dx = ax - bx
	local dy = ay - by
	local dz = az - bz
	return dx * dx + dy * dy + dz * dz
end

@native
local function clampSpeedSq(vx: number, vy: number, vz: number, maxSpeed: number): (boolean, number, number, number)
	local magSq = vx * vx + vy * vy + vz * vz
	local maxSq = maxSpeed * maxSpeed
	if magSq > maxSq and magSq > 0.0001 then
		local inv = maxSpeed / math.sqrt(magSq)
		return true, vx * inv, vy * inv, vz * inv
	end
	return false, vx, vy, vz
end

-- Zero-yield, zero-GUI rollback-safe velocity/impulse clamp for BindToSimulation
local function clampSimulationVelocities()
	for _, p in ipairs(Players:GetPlayers()) do
		local char = p.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if hrp and not hrp.Anchored then
			local v = hrp.AssemblyLinearVelocity
			local clamped, cx, cy, cz = clampSpeedSq(v.X, v.Y, v.Z, MAX_SIM_LINEAR_SPEED)
			if clamped then hrp.AssemblyLinearVelocity = Vector3.new(cx, cy, cz) end
		end
	end
end

local function readLimbRawFromSource(source: any, limbName: string): (number, number, number)
	if source == nil then return 0, 0, 0 end
	if type(source) == "table" then
		-- HeadlessPoseSolver rig table
		if source.jointIndex ~= nil and HeadlessPoseSolver and type(HeadlessPoseSolver.getLimbOffsetRaw) == "function" then
			local fn: (any, string) -> (number, number, number) = HeadlessPoseSolver.getLimbOffsetRaw
			return fn(source, limbName)
		end
		-- Direct { [limbName]: Vector3 | vector } offset map
		local v = source[limbName]
		if v ~= nil then
			local vx = (v :: any).X or (v :: any).x or 0
			local vy = (v :: any).Y or (v :: any).y or 0
			local vz = (v :: any).Z or (v :: any).z or 0
			return vx, vy, vz
		end
	end
	return 0, 0, 0
end

function LagCompService.registerPoseRig(target: Player, rig: any) poseRigs[target] = rig end

function LagCompService.unregisterPoseRig(target: Player) poseRigs[target] = nil end

-- Records quantized int16 rig/hitbox limb offsets into the fixed-slot ring buffer
-- (zero per-tick table allocations after initial ring allocation).
function LagCompService.recordPoseSnapshot(target: Player, rigOrOffsets: any?, timestamp: number?): boolean
	if not target then return false end
	local source = if rigOrOffsets ~= nil then rigOrOffsets else poseRigs[target]
	local pr = getOrCreatePoseRing(target)
	local now = if type(timestamp) == "number" then timestamp else os.clock()
	pr.head = (pr.head % RING_SIZE) + 1
	pr.times[pr.head] = now

	local slotBase = (pr.head - 1) * SLOT_STRIDE_BYTES
	local buf = pr.buf
	for li = 1, LIMB_COUNT do
		local x, y, z = readLimbRawFromSource(source, TRACKED_LIMBS[li])
		-- Clamp anti-spoof reach envelope before int16 quantization
		local magSq = x * x + y * y + z * z
		if magSq > MAX_LIMB_OFFSET_STUDS * MAX_LIMB_OFFSET_STUDS then
			local inv = MAX_LIMB_OFFSET_STUDS / math.sqrt(magSq)
			x *= inv
			y *= inv
			z *= inv
		end
		local off = slotBase + (li - 1) * LIMB_STRIDE_BYTES
		buffer.writei16(buf, off, quantizeI16(x))
		buffer.writei16(buf, off + 2, quantizeI16(y))
		buffer.writei16(buf, off + 4, quantizeI16(z))
	end

	if pr.count < RING_SIZE then
		pr.count += 1
	end
	return true
end

local function recordAllPlayers()
	local now = os.clock()
	for _, p in ipairs(Players:GetPlayers()) do
		local hrp = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if hrp then
			local ring = rings[p]
			if not ring then
				ring = { samples = {}, head = 0, count = 0 }
				rings[p] = ring
			end
			ring.head = (ring.head % RING_SIZE) + 1
			local pos = hrp.Position
			local vel = hrp.AssemblyLinearVelocity
			ring.samples[ring.head] = {
				t = now,
				pos = makeVec(pos.X, pos.Y, pos.Z),
			}
			lastSampleMeta[p] = { t = now, pos = pos, vel = vel }
			if ring.count < RING_SIZE then
				ring.count += 1
			end
			if poseRigs[p] ~= nil then LagCompService.recordPoseSnapshot(p, poseRigs[p], now) end
		end
	end
end

local function toVector3(v: any): Vector3 return Vector3.new(v.x or v.X or 0, v.y or v.Y or 0, v.z or v.Z or 0) end

function LagCompService.getSimulationMode(): string return simMode end

-- Optional compact <64B binary packet helper via BinaryPacketCodec
function LagCompService.packSnapshot(userId: number, pos: Vector3, yaw: number, flags: number): buffer?
	if not BinaryPacketCodec or type(BinaryPacketCodec.packLagCompSnapshot) ~= "function" then return nil end
	local now = os.clock()
	pcall(function() now = Workspace:GetServerTimeNow() end)
	local ok, buf = pcall(BinaryPacketCodec.packLagCompSnapshot, now, userId, pos.X, pos.Y, pos.Z, yaw, flags)
	if ok then return buf end
	return nil
end

function LagCompService.unpackSnapshot(buf: any): any?
	local maxBytes = if BinaryPacketCodec and BinaryPacketCodec.LAG_COMP_SIZE then BinaryPacketCodec.LAG_COMP_SIZE else 24
	if not assertBinaryBuf(buf, maxBytes) then return nil end
	if not BinaryPacketCodec or type(BinaryPacketCodec.unpackLagCompSnapshot) ~= "function" then return nil end
	local ok, pkt = pcall(BinaryPacketCodec.unpackLagCompSnapshot, buf)
	if ok then return pkt end
	return nil
end

local function broadcastSnapshots()
	local ev = getUnreliableLagCompEvent()
	if not ev or not BinaryPacketCodec or type(BinaryPacketCodec.packLagCompSnapshot) ~= "function" then return end
	local playerList = Players:GetPlayers()
	if #playerList < 2 then return end
	local maxDist = CombatConfig.SPATIAL_VFX_RADIUS or 220
	for _, subject in ipairs(playerList) do
		local hrp = subject.Character and subject.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if hrp then
			local _, yaw, _ = hrp.CFrame:ToOrientation()
			local flags = if subject.Character and subject.Character:GetAttribute("IsParrying") == true then 1 else 0
			local buf = LagCompService.packSnapshot(subject.UserId, hrp.Position, yaw, flags)
			if buf and assertBinaryBuf(buf, 24) then
				for _, listener in ipairs(playerList) do
					if listener ~= subject then
						local lHrp = listener.Character and listener.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
						if lHrp and (lHrp.Position - hrp.Position).Magnitude <= maxDist then pcall(function() ev:FireClient(listener, buf) end) end
					end
				end
			end
		end
	end
end

function LagCompService.init()
	if initialized then return end
	initialized = true

	Players.PlayerRemoving:Connect(function(leaving: Player)
		rings[leaving] = nil
		poseRings[leaving] = nil
		poseRigs[leaving] = nil
		lastSampleMeta[leaving] = nil
	end)

	local fixedEnabled = false
	pcall(function() fixedEnabled = (Workspace :: any).UseFixedSimulation == true end)

	if fixedEnabled and type((RunService :: any).BindToSimulation) == "function" then
		local ok = pcall(function()
			local rsAny: any = RunService
			local stepFreq = if Enum and Enum.StepFrequency then Enum.StepFrequency.Hz60 else nil
			rsAny:BindToSimulation(function(dt: number)
				-- Strictly pure simulation math: zero yields, zero GUI writes, zero remotes
				clampSimulationVelocities()
				accumulator += dt
				if accumulator >= SAMPLE_INTERVAL_SEC then
					accumulator = accumulator % SAMPLE_INTERVAL_SEC
					recordAllPlayers()
				end
			end, stepFreq)
		end)
		if ok then
			simMode = "BindToSimulation"
			pendingSimModeSync = true
			local rsPost: any = RunService
			if rsPost.PostSimulation then
				rsPost.PostSimulation:Connect(function(dt: number)
					if pendingSimModeSync then
						pendingSimModeSync = false
						pcall(function() Workspace:SetAttribute("LagCompSimMode", simMode) end)
					end
					broadcastAccum += (tonumber(dt) or SAMPLE_INTERVAL_SEC)
					if broadcastAccum >= SNAPSHOT_BROADCAST_SEC then
						broadcastAccum = broadcastAccum % SNAPSHOT_BROADCAST_SEC
						broadcastSnapshots()
					end
				end)
			end
			return
		end
	end

	simMode = "Heartbeat"
	pcall(function() Workspace:SetAttribute("LagCompSimMode", simMode) end)
	RunService.Heartbeat:Connect(function(dt: number)
		accumulator += dt
		if accumulator >= SAMPLE_INTERVAL_SEC then
			accumulator = accumulator % SAMPLE_INTERVAL_SEC
			recordAllPlayers()
		end
		broadcastAccum += dt
		if broadcastAccum >= SNAPSHOT_BROADCAST_SEC then
			broadcastAccum = broadcastAccum % SNAPSHOT_BROADCAST_SEC
			broadcastSnapshots()
		end
	end)
end

function LagCompService.getRewoundPosition(target: Player, latencySec: number): Vector3?
	local hrp = target.Character and target.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp then return nil end
	local livePos = hrp.Position
	local ring = rings[target]
	if not ring or ring.count == 0 then return livePos end

	local clampedLat = math.clamp(tonumber(latencySec) or 0, 0, MAX_WINDOW_SEC)
	local targetTime = os.clock() - clampedLat

	-- Scan newest -> oldest to bracket targetTime
	local newer: RingSample? = nil
	local older: RingSample? = nil
	for i = 0, ring.count - 1 do
		local idx = ((ring.head - i - 1) % RING_SIZE) + 1
		local s = ring.samples[idx]
		if s then
			if s.t >= targetTime then
				newer = s
			else
				older = s
				break
			end
		end
	end

	local rewound = livePos
	if newer and older and newer.t > older.t then
		local alpha = math.clamp((targetTime - older.t) / (newer.t - older.t), 0, 1)
		local pOld = toVector3(older.pos)
		local pNew = toVector3(newer.pos)
		rewound = pOld:Lerp(pNew, alpha)
	elseif newer then
		rewound = toVector3(newer.pos)
	elseif older then
		rewound = toVector3(older.pos)
	end

	-- Anti-ping-spoof deviation clamp relative to live HumanoidRootPart
	local delta = rewound - livePos
	if delta.Magnitude > MAX_REWIND_STUDS then rewound = livePos + delta.Unit * MAX_REWIND_STUDS end
	return rewound
end

@native
local function readQuantizedLimb(buf: buffer, slotIdx: number, limbIdx: number): (number, number, number)
	local off = (slotIdx - 1) * SLOT_STRIDE_BYTES + (limbIdx - 1) * LIMB_STRIDE_BYTES
	return dequantizeI16(buffer.readi16(buf, off)), dequantizeI16(buffer.readi16(buf, off + 2)), dequantizeI16(buffer.readi16(buf, off + 4))
end

-- Returns interpolated root-space limb offset rewound across the 200ms fixed-slot quantized buffer
function LagCompService.getRewoundLimbOffset(target: Player, limbName: string, latencySec: number): Vector3?
	local limbIdx = LIMB_INDEX[limbName]
	if not limbIdx then return nil end
	local pr = poseRings[target]
	if not pr or pr.count == 0 then return Vector3.zero end

	local clampedLat = math.clamp(tonumber(latencySec) or 0, 0, MAX_WINDOW_SEC)
	local targetTime = os.clock() - clampedLat
	local times = pr.times
	local buf = pr.buf

	local newerIdx: number? = nil
	local newerT = 0
	local olderIdx: number? = nil
	local olderT = 0
	for i = 0, pr.count - 1 do
		local idx = ((pr.head - i - 1) % RING_SIZE) + 1
		local t = times[idx]
		if t >= targetTime then
			newerIdx = idx
			newerT = t
		else
			olderIdx = idx
			olderT = t
			break
		end
	end

	local ox, oy, oz = 0, 0, 0
	if newerIdx and olderIdx and newerT > olderT then
		local alpha = math.clamp((targetTime - olderT) / (newerT - olderT), 0, 1)
		local ax, ay, az = readQuantizedLimb(buf, olderIdx, limbIdx)
		local bx, by, bz = readQuantizedLimb(buf, newerIdx, limbIdx)
		ox = ax + (bx - ax) * alpha
		oy = ay + (by - ay) * alpha
		oz = az + (bz - az) * alpha
	elseif newerIdx then
		ox, oy, oz = readQuantizedLimb(buf, newerIdx, limbIdx)
	elseif olderIdx then
		ox, oy, oz = readQuantizedLimb(buf, olderIdx, limbIdx)
	end

	local magSq = ox * ox + oy * oy + oz * oz
	if magSq > MAX_LIMB_OFFSET_STUDS * MAX_LIMB_OFFSET_STUDS then
		local inv = MAX_LIMB_OFFSET_STUDS / math.sqrt(magSq)
		ox *= inv
		oy *= inv
		oz *= inv
	end
	return Vector3.new(ox, oy, oz)
end

function LagCompService.validateHitSphere(attacker: Player, target: Player, strikeCenter: Vector3, hitRadius: number, clientTimestamp: number?, limbName: string?): boolean
	local hrp = target.Character and target.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp then return false end
	local spoofRejectSec = CombatConfig.LAG_COMP_SPOOF_REJECT_SEC or 0.22
	local ping = 0
	pcall(function() ping = attacker:GetNetworkPing() end)
	local oneWay = ping * 0.5
	if oneWay > spoofRejectSec then return false end
	if typeof(clientTimestamp) == "number" then
		local now = Workspace:GetServerTimeNow()
		if (now - clientTimestamp) > spoofRejectSec or clientTimestamp > (now + 0.05) then return false end
	end

	local rSq = hitRadius * hitRadius
	local livePos = hrp.Position
	if vecDistSq(livePos.X, livePos.Y, livePos.Z, strikeCenter.X, strikeCenter.Y, strikeCenter.Z) <= rSq then return true end

	local lat = math.clamp(oneWay, 0, MAX_WINDOW_SEC)
	if limbName then
		local liveLimbOffset = LagCompService.getRewoundLimbOffset(target, limbName, 0)
		if liveLimbOffset then
			local lWorld = livePos + hrp.CFrame:VectorToWorldSpace(liveLimbOffset)
			if vecDistSq(lWorld.X, lWorld.Y, lWorld.Z, strikeCenter.X, strikeCenter.Y, strikeCenter.Z) <= rSq then return true end
		end
	end

	if lat <= 0.005 then return false end
	local rewound = LagCompService.getRewoundPosition(target, lat)
	if not rewound then return false end
	if vecDistSq(rewound.X, rewound.Y, rewound.Z, strikeCenter.X, strikeCenter.Y, strikeCenter.Z) <= rSq then return true end
	if limbName then
		local rewoundLimbOffset = LagCompService.getRewoundLimbOffset(target, limbName, lat)
		if rewoundLimbOffset then
			local rWorld = rewound + hrp.CFrame:VectorToWorldSpace(rewoundLimbOffset)
			if vecDistSq(rWorld.X, rWorld.Y, rWorld.Z, strikeCenter.X, strikeCenter.Y, strikeCenter.Z) <= rSq then return true end
		end
	end
	return false
end

function LagCompService.isLagSwitchSuspected(target: Player, nowSec: number?): boolean
	local meta = lastSampleMeta[target]
	if not meta then return false end
	local now = if typeof(nowSec) == "number" then nowSec else os.clock()
	local gap = now - meta.t
	return gap > MAX_WINDOW_SEC and gap <= LAG_SWITCH_WINDOW_SEC
end

-- 350ms PvP lag-switch gravity extrapolation: prevents stalled/frozen airborne hover exploits.
function LagCompService.getExtrapolatedPosition(target: Player, nowSec: number?): Vector3?
	local hrp = target.Character and target.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp then return nil end
	local meta = lastSampleMeta[target]
	if not meta then return hrp.Position end
	local now = if typeof(nowSec) == "number" then nowSec else os.clock()
	local dt = math.clamp(now - meta.t, 0, LAG_SWITCH_WINDOW_SEC)
	if dt <= MAX_WINDOW_SEC then return hrp.Position end
	local g = DEFAULT_GRAVITY
	pcall(function()
		if type(Workspace.Gravity) == "number" and Workspace.Gravity > 0 then g = Workspace.Gravity end
	end)
	local gravDrop = 0.5 * g * dt * dt
	local predicted = meta.pos + meta.vel * dt - Vector3.new(0, gravDrop, 0)
	local delta = predicted - meta.pos
	if delta.Magnitude > MAX_REWIND_STUDS * 2 then predicted = meta.pos + delta.Unit * (MAX_REWIND_STUDS * 2) end
	return predicted
end

return LagCompService
