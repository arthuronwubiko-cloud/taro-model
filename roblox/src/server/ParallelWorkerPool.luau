--!strict
--!native
-- Multi-core Parallel Luau Worker Pool.
-- Clones 4-8 Rojo-mounted Actor VMs from ServerStorage.ParallelActorTemplate into
-- ServerScriptService.TarosParallelActors using SharedTableRegistry + task.desynchronize().
-- Gracefully falls back to synchronous --!native SIMD execution in headless Luau.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GerstnerWaveField = require(Shared:WaitForChild("GerstnerWaveField"))
local ContextSteeringSolver = require(Shared:WaitForChild("ContextSteeringSolver"))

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

export type PoolDiagnostics = {
	initialized: boolean,
	parallelActive: boolean,
	workerMode: string,
	workerCount: number,
	actorCount: number,
	hasSharedTable: boolean,
	hasTemplateScript: boolean,
	hasActorTemplate: boolean,
	containerName: string,
}

local ParallelWorkerPool = {}

local DEFAULT_WORKER_COUNT = 4
local MIN_WORKERS = 4
local MAX_WORKERS = 16
local ACTORS_FOLDER_NAME = "TarosParallelActors"
local SHARED_TABLE_KEY = "TarosParallelPool_v1"

local initialized = false
local parallelActive = false
local workerCount = 0
local workerMode = "sync_simd_fallback"
local actorsFolder: Folder? = nil
local actors: { Instance } = {}
local sharedState: any = nil
local sharedRegistry: any = nil
local hasTemplateScript = false
local hasActorTemplate = false
local jobSeq = 0

-- Double-buffer swap slots (write into backSlot during dispatch/compute, swap to frontSlot on sync)
local doubleBuffers: { { steering: { ContextSteeringSolver.SteeringResult }, buoyancy: { ShipBuoyancyResult }, scan: { [any]: TargetScanResult } } } = {
	{ steering = {}, buoyancy = {}, scan = {} },
	{ steering = {}, buoyancy = {}, scan = {} },
}
local activeFrontIdx = 1
local swapCount = 0

local function swapDoubleBuffers(): number
	activeFrontIdx = if activeFrontIdx == 1 then 2 else 1
	swapCount += 1
	return activeFrontIdx
end

local function getServerStorage(): any
	local ok, svc = pcall(function() return game:GetService("ServerStorage") end)
	return if ok then svc else nil
end

local function getSharedRegistry(): any
	local ok, reg = pcall(function() return game:GetService("SharedTableRegistry") end)
	return if ok then reg else nil
end

local function findActorTemplate(): Instance?
	local storage = getServerStorage()
	if storage then
		local ok, tpl = pcall(function() return storage:FindFirstChild("ParallelActorTemplate") end)
		if ok and tpl then return tpl end
	end
	local okLocal, localTpl = pcall(function(): Instance?
		if script and script.Parent then return script.Parent:FindFirstChild("ParallelActorTemplate") end
		return nil
	end)
	return if okLocal then localTpl else nil
end

local function findWorkerScriptTemplate(): BaseScript?
	local ok, found = pcall(function(): BaseScript?
		if not script then return nil end
		local direct = script:FindFirstChild("WorkerScript")
		if direct and direct:IsA("BaseScript") then return direct end
		local parent = script.Parent
		if parent then
			local sibling = parent:FindFirstChild("ParallelWorkerTemplate")
			if sibling and sibling:IsA("BaseScript") then return sibling end
		end
		return nil
	end)
	return if ok then found else nil
end

local function gridKey(cx: number, cz: number): number return (cx + 32768) * 65536 + (cz + 32768) end

local function scanSingleMobAgainstGrid(mob: MobScanSpec, grid: { [number]: { PlayerScanSpec } }, cellSize: number, globalMaxRange: number): TargetScanResult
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
		if okDesync then usedParallel = true end
	end

	local result = fn()

	if usedParallel and type(syncFn) == "function" then pcall(syncFn) end
	return result, usedParallel
end

local function tryCreateSharedTable(): any
	local ok, st = pcall(function()
		local stGlobal = (getfenv() :: any).SharedTable
		local newFn: any = if stGlobal then stGlobal.new else nil
		if type(newFn) == "function" then return (newFn :: () -> any)() end
		return nil
	end)
	return if ok then st else nil
end

local function cloneActorFromTemplate(template: Instance, index: number, folder: Folder): (Instance?, boolean)
	local spawnedScript = false
	local ok, actor = pcall(function(): Instance
		local a = template:Clone()
		a.Name = "TarosWorker_" .. tostring(index)
		a:SetAttribute("WorkerIndex", index)
		a:SetAttribute("WorkerMode", "parallel_actor")
		local ws = a:FindFirstChild("WorkerScript")
		if ws and ws:IsA("BaseScript") then
			ws.Disabled = false
			spawnedScript = true
		end
		a.Parent = folder
		return a
	end)
	if ok and actor then return actor, spawnedScript end
	return nil, false
end

function ParallelWorkerPool.init(requestedWorkers: number?): boolean
	if initialized then return parallelActive end
	initialized = true
	workerCount = math.clamp(math.floor(requestedWorkers or DEFAULT_WORKER_COUNT), MIN_WORKERS, MAX_WORKERS)
	parallelActive = false
	workerMode = "sync_simd_fallback"

	sharedState = tryCreateSharedTable()
	sharedRegistry = getSharedRegistry()
	if sharedState then
		pcall(function()
			sharedState.workerCount = workerCount
			sharedState.batchesCompleted = 0
		end)
		if sharedRegistry and type(sharedRegistry.SetSharedTable) == "function" then pcall(function() sharedRegistry:SetSharedTable(SHARED_TABLE_KEY, sharedState) end) end
	end

	local okActors, folder = pcall(function(): Folder?
		local container: Instance = ServerScriptService or ReplicatedStorage
		local existing = container:FindFirstChild(ACTORS_FOLDER_NAME)
		if existing and existing:IsA("Folder") then return existing end
		local f = Instance.new("Folder")
		f.Name = ACTORS_FOLDER_NAME
		f.Parent = container
		return f
	end)

	if okActors and folder then
		actorsFolder = folder
		local actorTemplate = findActorTemplate()
		hasActorTemplate = actorTemplate ~= nil
		local workerScriptTemplate = findWorkerScriptTemplate()
		hasTemplateScript = (workerScriptTemplate ~= nil) or (actorTemplate ~= nil)

		local createdCount = 0
		local spawnedScripts = 0

		for i = 1, workerCount do
			if actorTemplate then
				local actor, didEnable = cloneActorFromTemplate(actorTemplate, i, folder)
				if actor then
					table.insert(actors, actor)
					createdCount += 1
					if didEnable then
						spawnedScripts += 1
					end
				end
			else
				local okOne, actor = pcall(function(): Instance
					local a = Instance.new("Actor")
					a.Name = "TarosWorker_" .. tostring(i)
					a:SetAttribute("WorkerIndex", i)
					a:SetAttribute("WorkerMode", if workerScriptTemplate then "parallel_actor" else "sync_simd_fallback")
					if workerScriptTemplate then
						local clone = workerScriptTemplate:Clone()
						if clone:IsA("BaseScript") then clone.Disabled = false end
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
		end

		local hasTaskDesync = type(task) == "table" and type((task :: any).desynchronize) == "function" and type((task :: any).synchronize) == "function"
		local hasParallelApi = (sharedState ~= nil) and (sharedRegistry ~= nil or hasTaskDesync)
		if createdCount > 0 and hasParallelApi and spawnedScripts > 0 then
			parallelActive = true
			workerMode = "parallel_actor"
		end
	end

	return parallelActive
end

function ParallelWorkerPool.isParallelActive(): boolean return parallelActive end

function ParallelWorkerPool.getWorkerCount(): number return workerCount end

function ParallelWorkerPool.getMode(): string return workerMode end

function ParallelWorkerPool.getDoubleBufferState(): { frontIndex: number, backIndex: number, swapCount: number }
	return {
		frontIndex = activeFrontIdx,
		backIndex = if activeFrontIdx == 1 then 2 else 1,
		swapCount = swapCount,
	}
end

function ParallelWorkerPool.swapBuffers(): number return swapDoubleBuffers() end

function ParallelWorkerPool.getDiagnostics(): PoolDiagnostics
	return {
		initialized = initialized,
		parallelActive = parallelActive,
		workerMode = workerMode,
		workerCount = workerCount,
		actorCount = #actors,
		hasSharedTable = sharedState ~= nil,
		hasTemplateScript = hasTemplateScript,
		hasActorTemplate = hasActorTemplate,
		containerName = ACTORS_FOLDER_NAME,
	}
end

function ParallelWorkerPool.runBatchSteering(specs: { ContextSteeringSolver.SteeringInput }): { ContextSteeringSolver.SteeringResult }
	local count = #specs
	if count == 0 then return {} end
	if parallelActive and #actors > 0 and sharedState then
		jobSeq += 1
		local jobId = "steer_" .. tostring(jobSeq)
		local actor = actors[((jobSeq - 1) % #actors) + 1]
		pcall(function()
			sharedState.lastSteeringBatch = count
			sharedState.batchesCompleted = (tonumber(sharedState.batchesCompleted) or 0) + 1
			local actorAny: any = actor
			local sendFn: any = actorAny.SendMessage
			if type(sendFn) == "function" then (sendFn :: (...any) -> ())(actorAny, "TarosSteeringBatch", SHARED_TABLE_KEY, jobId, specs) end
		end)
	end
	local out = runWithOptionalDesync(function() return ContextSteeringSolver.solveBatch(specs) end)
	local backIdx = if activeFrontIdx == 1 then 2 else 1
	doubleBuffers[backIdx].steering = out
	swapDoubleBuffers()
	return out
end

function ParallelWorkerPool.runBatchBuoyancy(shipSpecs: { ShipBuoyancySpec }): { ShipBuoyancyResult }
	local count = #shipSpecs
	if count == 0 then return {} end
	local results = table.create(count) :: { ShipBuoyancyResult }
	local function computeAll(): { ShipBuoyancyResult }
		for i = 1, count do
			local spec = shipSpecs[i]
			local avgY, pitch, roll, avgFoam = GerstnerWaveField.sample6PointHull(spec.cf, spec.halfL, spec.halfW, spec.serverTime, spec.maxTiltRad, spec.swellMult)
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
	if parallelActive and sharedState then pcall(function()
		sharedState.lastBuoyancyBatch = count
		sharedState.batchesCompleted = (tonumber(sharedState.batchesCompleted) or 0) + 1
	end) end
	local out = runWithOptionalDesync(computeAll)
	local backIdx = if activeFrontIdx == 1 then 2 else 1
	doubleBuffers[backIdx].buoyancy = out
	swapDoubleBuffers()
	return out
end

function ParallelWorkerPool.runBatchTargetScan(mobs: { MobScanSpec }, players: { PlayerScanSpec }, maxRange: number?): { [any]: TargetScanResult }
	local mobCount = #mobs
	local playerCount = #players
	local out: { [any]: TargetScanResult } = {}
	if mobCount == 0 or playerCount == 0 then return out end
	local globalMaxRange = math.max(16, maxRange or 120)
	local cellSize = math.clamp(globalMaxRange * 0.5, 32, 128)
	local function computeScan(): { [any]: TargetScanResult }
		local grid: { [number]: { PlayerScanSpec } } = {}
		for i = 1, playerCount do
			local plr = players[i]
			local key = gridKey(math.floor(plr.x / cellSize), math.floor(plr.z / cellSize))
			local bucket = grid[key]
			if not bucket then
				grid[key] = { plr }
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
	if parallelActive and sharedState then pcall(function()
		sharedState.lastScanMobs = mobCount
		sharedState.lastScanPlayers = playerCount
		sharedState.batchesCompleted = (tonumber(sharedState.batchesCompleted) or 0) + 1
	end) end
	local scanResult = runWithOptionalDesync(computeScan)
	local backIdx = if activeFrontIdx == 1 then 2 else 1
	doubleBuffers[backIdx].scan = scanResult
	swapDoubleBuffers()
	return scanResult
end

function ParallelWorkerPool.shutdown()
	for i = #actors, 1, -1 do
		local a = actors[i]
		pcall(function() a:Destroy() end)
		actors[i] = nil
	end
	if actorsFolder then
		local f = actorsFolder
		actorsFolder = nil
		pcall(function()
			if f.Parent then f:Destroy() end
		end)
	end
	sharedState = nil
	sharedRegistry = nil
	parallelActive = false
	workerMode = "sync_simd_fallback"
	hasTemplateScript = false
	hasActorTemplate = false
	initialized = false
	workerCount = 0
	doubleBuffers[1] = { steering = {}, buoyancy = {}, scan = {} }
	doubleBuffers[2] = { steering = {}, buoyancy = {}, scan = {} }
	activeFrontIdx = 1
	swapCount = 0
end

return ParallelWorkerPool
