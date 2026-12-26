--!strict
-- Pillar I 200ms (12-Tick) CFrame Ring-Buffer Lag-Compensated Hit Validator
-- Feature-detects RunService:BindToSimulation when Workspace.UseFixedSimulation is true,
-- falling back cleanly to RunService.Heartbeat on all standard Studio/server configs.
-- Uses @native SIMD vector math for distance & linear interpolation.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CombatConfig = require(Shared:WaitForChild("CombatConfig"))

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

local LagCompService = {}

local rings: { [Player]: PlayerRing } = {}
local initialized = false
local accumulator = 0
local simMode = "Uninitialized"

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
			(RunService :: any):BindToSimulation(function(dt: number)
				accumulator += dt
				if accumulator >= SAMPLE_INTERVAL_SEC then
					accumulator = accumulator % SAMPLE_INTERVAL_SEC
					recordAllPlayers()
				end
			end, Enum.StepFrequency.Hz60)
		end)
		if ok then
			simMode = "BindToSimulation"
			return
		end
	end

	simMode = "Heartbeat"
	RunService.Heartbeat:Connect(function(dt: number)
		accumulator += dt
		if accumulator >= SAMPLE_INTERVAL_SEC then
			accumulator = accumulator % SAMPLE_INTERVAL_SEC
			recordAllPlayers()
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
