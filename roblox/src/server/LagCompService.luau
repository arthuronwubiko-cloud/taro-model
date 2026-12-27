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
		if ok then
			BinaryPacketCodec = mod
		end
	end
end

local RemoteSanitizer: any = nil
do
	local rsMod = Shared:FindFirstChild("RemoteSanitizer")
	if rsMod then
		local ok, mod = pcall(require, rsMod)
		if ok then
			RemoteSanitizer = mod
		end
	end
end

local function assertBinaryBuf(buf: any, maxBytes: number): boolean
	if RemoteSanitizer and type(RemoteSanitizer.assertBinaryBuffer) == "function" then
		return RemoteSanitizer.assertBinaryBuffer(buf, maxBytes)
	end
	if typeof(buf) ~= "buffer" then
		return false
	end
	local ok, n = pcall(buffer.len, buf)
	return ok and type(n) == "number" and n > 0 and n <= maxBytes
end

local function getUnreliableLagCompEvent(): any?
	local fn = (Remotes :: any).getUnreliableEvent
	if type(fn) ~= "function" then
		return nil
	end
	local ok, ev = pcall(fn, "LagCompUnreliable")
	if ok then
		return ev
	end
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

local RING_SIZE = CombatConfig.LAG_COMP_TICKS or 12
local MAX_WINDOW_SEC = CombatConfig.LAG_COMP_WINDOW_SEC or 0.20
local MAX_REWIND_STUDS = CombatConfig.LAG_COMP_MAX_REWIND_STUDS or 18
local SAMPLE_INTERVAL_SEC = 1 / 60
local SNAPSHOT_BROADCAST_SEC = 1 / 15
local MAX_SIM_LINEAR_SPEED = 450 -- Rollback-safe horizontal/total impulse clamp (studs/s)

local LagCompService = {}

local rings: { [Player]: PlayerRing } = {}
local initialized = false
local accumulator = 0
local broadcastAccum = 0
local simMode = "Uninitialized"
local pendingSimModeSync = false

@native
local function makeVec(x: number, y: number, z: number): any
	if vector and type(vector.create) == "function" then
		return vector.create(x, y, z)
	end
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
			if clamped then
				hrp.AssemblyLinearVelocity = Vector3.new(cx, cy, cz)
			end
		end
	end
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
			ring.samples[ring.head] = {
				t = now,
				pos = makeVec(pos.X, pos.Y, pos.Z),
			}
			if ring.count < RING_SIZE then
				ring.count += 1
			end
		end
	end
end

local function toVector3(v: any): Vector3
	return Vector3.new(v.x or v.X or 0, v.y or v.Y or 0, v.z or v.Z or 0)
end

function LagCompService.getSimulationMode(): string
	return simMode
end

-- Optional compact <64B binary packet helper via BinaryPacketCodec
function LagCompService.packSnapshot(userId: number, pos: Vector3, yaw: number, flags: number): buffer?
	if not BinaryPacketCodec or type(BinaryPacketCodec.packLagCompSnapshot) ~= "function" then
		return nil
	end
	local now = os.clock()
	pcall(function()
		now = Workspace:GetServerTimeNow()
	end)
	local ok, buf = pcall(BinaryPacketCodec.packLagCompSnapshot, now, userId, pos.X, pos.Y, pos.Z, yaw, flags)
	if ok then
		return buf
	end
	return nil
end

function LagCompService.unpackSnapshot(buf: any): any?
	local maxBytes = if BinaryPacketCodec and BinaryPacketCodec.LAG_COMP_SIZE then BinaryPacketCodec.LAG_COMP_SIZE else 24
	if not assertBinaryBuf(buf, maxBytes) then
		return nil
	end
	if not BinaryPacketCodec or type(BinaryPacketCodec.unpackLagCompSnapshot) ~= "function" then
		return nil
	end
	local ok, pkt = pcall(BinaryPacketCodec.unpackLagCompSnapshot, buf)
	if ok then
		return pkt
	end
	return nil
end

local function broadcastSnapshots()
	local ev = getUnreliableLagCompEvent()
	if not ev or not BinaryPacketCodec or type(BinaryPacketCodec.packLagCompSnapshot) ~= "function" then
		return
	end
	local playerList = Players:GetPlayers()
	if #playerList < 2 then
		return
	end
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
						if lHrp and (lHrp.Position - hrp.Position).Magnitude <= maxDist then
							pcall(function()
								ev:FireClient(listener, buf)
							end)
						end
					end
				end
			end
		end
	end
end

function LagCompService.init()
	if initialized then
		return
	end
	initialized = true

	Players.PlayerRemoving:Connect(function(leaving: Player)
		rings[leaving] = nil
	end)

	local fixedEnabled = false
	pcall(function()
		fixedEnabled = (Workspace :: any).UseFixedSimulation == true
	end)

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
						pcall(function()
							Workspace:SetAttribute("LagCompSimMode", simMode)
						end)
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
	pcall(function()
		Workspace:SetAttribute("LagCompSimMode", simMode)
	end)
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
	if not hrp then
		return nil
	end
	local livePos = hrp.Position
	local ring = rings[target]
	if not ring or ring.count == 0 then
		return livePos
	end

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
	if delta.Magnitude > MAX_REWIND_STUDS then
		rewound = livePos + delta.Unit * MAX_REWIND_STUDS
	end
	return rewound
end

function LagCompService.validateHitSphere(
	attacker: Player,
	target: Player,
	strikeCenter: Vector3,
	hitRadius: number,
	clientTimestamp: number?
): boolean
	local hrp = target.Character and target.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp then
		return false
	end
	local spoofRejectSec = CombatConfig.LAG_COMP_SPOOF_REJECT_SEC or 0.22
	local ping = 0
	pcall(function()
		ping = attacker:GetNetworkPing()
	end)
	local oneWay = ping * 0.5
	if oneWay > spoofRejectSec then
		return false
	end
	if typeof(clientTimestamp) == "number" then
		local now = Workspace:GetServerTimeNow()
		if (now - clientTimestamp) > spoofRejectSec or clientTimestamp > (now + 0.05) then
			return false
		end
	end

	local rSq = hitRadius * hitRadius
	local livePos = hrp.Position
	if vecDistSq(livePos.X, livePos.Y, livePos.Z, strikeCenter.X, strikeCenter.Y, strikeCenter.Z) <= rSq then
		return true
	end

	local lat = math.clamp(oneWay, 0, MAX_WINDOW_SEC)
	if lat <= 0.005 then
		return false
	end
	local rewound = LagCompService.getRewoundPosition(target, lat)
	if not rewound then
		return false
	end
	return vecDistSq(rewound.X, rewound.Y, rewound.Z, strikeCenter.X, strikeCenter.Y, strikeCenter.Z) <= rSq
end

return LagCompService
