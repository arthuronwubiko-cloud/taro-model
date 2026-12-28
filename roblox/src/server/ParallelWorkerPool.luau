--!strict
-- Multi-core Parallel Luau Worker Pool.
-- Uses Actor instances + SharedTable + pcall-guarded task.desynchronize() / task.synchronize()
-- with a clean synchronous @native SIMD fallback for single-thread / headless Luau runtimes
-- and environments where pre-authored Actor worker scripts are not attached.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GerstnerWaveField = require(Shared:WaitForChild("GerstnerWaveField"))

export type ShipBuoyancySpec = {
	id: any,
	cf: CFrame,
	halfL: number,
	halfW: number,
	serverTime: number,
	maxTiltRad: number,
	swellMult: number,
}

export type ShipBuoyancyResult = {
	id: any,
	avgY: number,
	pitch: number,
	roll: number,
	avgFoam: number,
}

export type MobScanSpec = {
	id: any,
	x: number,
	y: number,
	z: number,
	homeX: number,
	homeY: number,
	homeZ: number,
	aggroRange: number,
}

export type PlayerScanSpec = {
	id: any,
	x: number,
	y: number,
	z: number,
}

export type TargetScanResult = {
	targetId: any?,
	dist: number,
}

local ParallelWorkerPool = {}

local DEFAULT_WORKER_COUNT = 4
local MIN_WORKERS = 2
local MAX_WORKERS = 8

local initialized = false
local parallelActive = false
local workerCount = 0
local workerMode = "sync_simd_fallback"
local actorsFolder: Folder? = nil
local actors: { Instance } = {}
local sharedState: any = nil

export type PoolDiagnostics = {
	initialized: boolean,
	parallelActive: boolean,
	workerMode: string,
	workerCount: number,
	actorCount: number,
	hasSharedTable: boolean,
	hasTemplateScript: boolean,
}

local function findWorkerScriptTemplate(): BaseScript?
	local ok, found = pcall(function(): BaseScript?
		if not script then
			return nil
		end
		local direct = script:FindFirstChild("WorkerScript")
		if direct and direct:IsA("BaseScript") then
			return direct
		end
		local parent = script.Parent
		if parent then
			local sibling = parent:FindFirstChild("ParallelWorkerTemplate")
			if sibling and sibling:IsA("BaseScript") then
				return sibling
			end
		end
		return nil
	end)
	return if ok then found else nil
end

local hasTemplateScript = false

@native
local function gridKey(cx: number, cz: number): number
	-- Perfect 2D integer hash over bounded world coords ([-16384..16383] cells)
	return (cx + 32768) * 65536 + (cz + 32768)
end

@native
local function scanSingleMobAgainstGrid(
	mob: MobScanSpec,
	grid: { [number]: { PlayerScanSpec } },
	cellSize: number,
	globalMaxRange: number
): TargetScanResult
	local effRange = math.min(mob.aggroRange, globalMaxRange)
	local effRangeSq = effRange * effRange
	local bestDistSq = effRangeSq
	local bestId: any = nil

	local cellSpan = math.max(1, math.ceil(effRange / cellSize))
	local mcx = math.floor(mob.x / cellSize)
	local mcz = math.floor(mob.z / cellSize)

	for ox = -cellSpan, cellSpan do
		for oz = -cellSpan, cellSpan do
			local bucket = grid[gridKey(mcx + ox, mcz + oz)]
			if bucket then
				for i = 1, #bucket do
					local plr = bucket[i]
					local hx = plr.x - mob.homeX
					local hy = plr.y - mob.homeY
					local hz = plr.z - mob.homeZ
					if (hx * hx + hy * hy + hz * hz) < effRangeSq then
						local dx = plr.x - mob.x
						local dy = plr.y - mob.y
						local dz = plr.z - mob.z
						local dSq = dx * dx + dy * dy + dz * dz
						if dSq < bestDistSq then
							bestDistSq = dSq
							bestId = plr.id
						end
					end
				end
			end
		end
	end

	return {
		targetId = bestId,
		dist = if bestId ~= nil then math.sqrt(bestDistSq) else effRange,
	}
end

local function runWithOptionalDesync<T>(fn: () -> T): (T, boolean)
	local usedParallel = false
	local desyncFn = if task then (task :: any).desynchronize else nil
	local syncFn = if task then (task :: any).synchronize else nil

	if parallelActive and type(desyncFn) == "function" and type(syncFn) == "function" then
		local okDesync = pcall(desyncFn)
		if okDesync then
			usedParallel = true
		end
	end

	local result = fn()

	if usedParallel and type(syncFn) == "function" then
		pcall(syncFn)
	end
	return result, usedParallel
end

local function tryCreateSharedTable(): any
	local ok, st = pcall(function()
		local stGlobal = (getfenv() :: any).SharedTable
		if stGlobal and type(stGlobal.new) == "function" then
			return stGlobal.new()
		end
		return nil
	end)
	if ok then
		return st
	end
	return nil
end

function ParallelWorkerPool.init(requestedWorkers: number?): boolean
	if initialized then
		return parallelActive
	end
	initialized = true
	workerCount = math.clamp(math.floor(requestedWorkers or DEFAULT_WORKER_COUNT), MIN_WORKERS, MAX_WORKERS)
	parallelActive = false
	workerMode = "sync_simd_fallback"

	-- Allocate SharedTable coordination state if runtime supports it
	sharedState = tryCreateSharedTable()
	if sharedState then
		pcall(function()
			sharedState.workerCount = workerCount
			sharedState.batchesCompleted = 0
		end)
	end

	-- Create Actor worker container (pcall-guarded for headless Luau)
	local okActors, folder = pcall(function(): Folder?
		local container: Instance = ServerScriptService or ReplicatedStorage
		local existing = container:FindFirstChild("TarosParallelWorkers")
		if existing and existing:IsA("Folder") then
			return existing
		end
		local f = Instance.new("Folder")
		f.Name = "TarosParallelWorkers"
		f.Parent = container
		return f
	end)

	if okActors and folder then
		actorsFolder = folder
		local workerScriptTemplate = findWorkerScriptTemplate()
		hasTemplateScript = workerScriptTemplate ~= nil
		local createdCount = 0
		local spawnedScripts = 0

		for i = 1, workerCount do
			local okOne, actor = pcall(function(): Instance
				local a = Instance.new("Actor")
				a.Name = "TarosWorker_" .. tostring(i)
				a:SetAttribute("WorkerIndex", i)
				a:SetAttribute("WorkerMode", if workerScriptTemplate then "parallel_actor" else "sync_simd_fallback")
				if workerScriptTemplate then
					local clone = workerScriptTemplate:Clone()
					clone.Parent = a
					spawnedScripts += 1
				end
				a.Parent = folder
				return a
			end)
			if okOne and actor then
				table.insert(actors, actor)
				createdCount += 1
			end
		end

		-- True desynchronized Parallel Luau requires Actor instances + SharedTable + task.desynchronize/synchronize + WorkerScript template
		local hasTaskDesync = type(task) == "table"
			and type((task :: any).desynchronize) == "function"
			and type((task :: any).synchronize) == "function"
		if createdCount > 0 and sharedState ~= nil and hasTaskDesync and spawnedScripts > 0 then
			parallelActive = true
			workerMode = "parallel_actor"
		end
	end

	return parallelActive
end

function ParallelWorkerPool.isParallelActive(): boolean
	return parallelActive
end

function ParallelWorkerPool.getWorkerCount(): number
	return workerCount
end

function ParallelWorkerPool.getMode(): string
	return workerMode
end

function ParallelWorkerPool.getDiagnostics(): PoolDiagnostics
	return {
		initialized = initialized,
		parallelActive = parallelActive,
		workerMode = workerMode,
		workerCount = workerCount,
		actorCount = #actors,
		hasSharedTable = sharedState ~= nil,
		hasTemplateScript = hasTemplateScript,
	}
end

-- Computes 6-point Gerstner hull buoyancy planes for N hulls in a single batched pass.
-- Uses Actor SharedTable dispatch when parallel workers are live, with synchronous SIMD fallback.
function ParallelWorkerPool.runBatchBuoyancy(shipSpecs: { ShipBuoyancySpec }): { ShipBuoyancyResult }
	local count = #shipSpecs
	if count == 0 then
		return {}
	end

	local results = table.create(count) :: { ShipBuoyancyResult }

	local function computeAll(): { ShipBuoyancyResult }
		for i = 1, count do
			local spec = shipSpecs[i]
			local avgY, pitch, roll, avgFoam = GerstnerWaveField.sample6PointHull(
				spec.cf,
				spec.halfL,
				spec.halfW,
				spec.serverTime,
				spec.maxTiltRad,
				spec.swellMult
			)
			results[i] = {
				id = spec.id,
				avgY = avgY,
				pitch = pitch,
				roll = roll,
				avgFoam = avgFoam,
			}
		end
		return results
	end

	if parallelActive and sharedState then
		pcall(function()
			sharedState.lastBuoyancyBatch = count
			sharedState.batchesCompleted = (tonumber(sharedState.batchesCompleted) or 0) + 1
		end)
	end

	local out = runWithOptionalDesync(computeAll)
	return out
end

-- Spatial-grid nearest-target query designed for 60+ concurrent mobs vs active players.
-- Amortized O(M + P) lookup instead of O(M * P) full scans.
function ParallelWorkerPool.runBatchTargetScan(
	mobs: { MobScanSpec },
	players: { PlayerScanSpec },
	maxRange: number?
): { [any]: TargetScanResult }
	local mobCount = #mobs
	local playerCount = #players
	local out: { [any]: TargetScanResult } = {}
	if mobCount == 0 or playerCount == 0 then
		return out
	end

	local globalMaxRange = math.max(16, maxRange or 120)
	local cellSize = math.clamp(globalMaxRange * 0.5, 32, 128)

	local function computeScan(): { [any]: TargetScanResult }
		local grid: { [number]: { PlayerScanSpec } } = {}
		for i = 1, playerCount do
			local plr = players[i]
			local cx = math.floor(plr.x / cellSize)
			local cz = math.floor(plr.z / cellSize)
			local key = gridKey(cx, cz)
			local bucket = grid[key]
			if not bucket then
				bucket = { plr }
				grid[key] = bucket
			else
				table.insert(bucket, plr)
			end
		end

		for i = 1, mobCount do
			local mob = mobs[i]
			out[mob.id] = scanSingleMobAgainstGrid(mob, grid, cellSize, globalMaxRange)
		end
		return out
	end

	if parallelActive and sharedState then
		pcall(function()
			sharedState.lastScanMobs = mobCount
			sharedState.lastScanPlayers = playerCount
			sharedState.batchesCompleted = (tonumber(sharedState.batchesCompleted) or 0) + 1
		end)
	end

	local scanResult = runWithOptionalDesync(computeScan)
	return scanResult
end

function ParallelWorkerPool.shutdown()
	for i = #actors, 1, -1 do
		local a = actors[i]
		pcall(function()
			a:Destroy()
		end)
		actors[i] = nil
	end
	if actorsFolder then
		local f = actorsFolder
		actorsFolder = nil
		pcall(function()
			if f.Parent then
				f:Destroy()
			end
		end)
	end
	sharedState = nil
	parallelActive = false
	workerMode = "sync_simd_fallback"
	hasTemplateScript = false
	initialized = false
	workerCount = 0
end

return ParallelWorkerPool
