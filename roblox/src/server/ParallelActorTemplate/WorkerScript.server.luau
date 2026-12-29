--!strict
--!native
-- Parallel Luau Actor WorkerScript (mounted inside ServerStorage.ParallelActorTemplate).
-- Cloned into ServerScriptService.TarosParallelActors with Disabled = false at runtime.
-- Executes pure-math steering & Gerstner buoyancy batches inside task.desynchronize().

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")

local ContextSteeringSolver = require(Shared:WaitForChild("ContextSteeringSolver"))
local GerstnerWaveField = require(Shared:WaitForChild("GerstnerWaveField"))

local actor = script.Parent
if not actor or not actor:IsA("Actor") then return end

local function getSharedRegistry(): any
	local ok, reg = pcall(function() return game:GetService("SharedTableRegistry") end)
	return if ok then reg else nil
end

local function tryWriteShared(tableKey: string, jobId: string, value: any)
	local reg = getSharedRegistry()
	if not reg then return end
	pcall(function()
		local st = reg:GetSharedTable(tableKey)
		if st then st[jobId] = value end
	end)
end

local function bindSteering()
	local ok = pcall(function()
		actor:BindToMessageParallel("TarosSteeringBatch", function(tableKey: string, jobId: string, batch: any)
			if type(batch) ~= "table" then return end
			local results = table.create(#batch)
			for i = 1, #batch do
				local spec = batch[i]
				if type(spec) == "table" then
					local res = ContextSteeringSolver.solve(spec)
					results[i] = {
						id = res.id,
						dirX = res.dirX,
						dirZ = res.dirZ,
						score = res.score,
						bestBin = res.bestBin,
						inRingBand = res.inRingBand,
					}
				end
			end
			task.synchronize()
			tryWriteShared(tableKey, jobId, results)
		end)
	end)
	return ok
end

local function bindBuoyancy()
	local ok = pcall(function()
		actor:BindToMessageParallel("TarosBuoyancyBatch", function(tableKey: string, jobId: string, batch: any)
			if type(batch) ~= "table" then return end
			local results = table.create(#batch)
			for i = 1, #batch do
				local spec = batch[i]
				if type(spec) == "table" and spec.cf then
					local avgY, pitch, roll, avgFoam = GerstnerWaveField.sample6PointHull(spec.cf, spec.halfL, spec.halfW, spec.serverTime, spec.maxTiltRad, spec.swellMult)
					results[i] = {
						id = spec.id,
						avgY = avgY,
						pitch = pitch,
						roll = roll,
						avgFoam = avgFoam,
					}
				end
			end
			task.synchronize()
			tryWriteShared(tableKey, jobId, results)
		end)
	end)
	return ok
end

bindSteering()
bindBuoyancy()
actor:SetAttribute("WorkerReady", true)
