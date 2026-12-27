--!strict
-- Adaptive Thermal & Frame-Time Governor (Client Visual Scaling Only)
-- Tracks a rolling EMA frame time targeting <= 28ms (Balanced/Low hysteresis) and
-- exposes visual-only scaling budgets. Never modifies gameplay hitboxes or timing.

local RunService = game:GetService("RunService")

export type QualityTier = "High" | "Balanced" | "Low"

local ThermalFpsGovernor = {}

local TARGET_FRAME_MS = 28.0
local LOW_ENTER_MS = 38.0
local LOW_EXIT_MS = 31.0
local BALANCED_ENTER_MS = TARGET_FRAME_MS
local BALANCED_EXIT_MS = 22.0
local EMA_ALPHA = 0.08
local MIN_HOLD_SEC = 1.5
local MAX_SAMPLE_DT = 0.25

local VFX_SCALE_BY_TIER: { [QualityTier]: number } = {
	High = 1.0,
	Balanced = 0.65,
	Low = 0.35,
}

local SHIP_CULL_BY_TIER: { [QualityTier]: number } = {
	High = 420,
	Balanced = 310,
	Low = 200,
}

local emaFrameMs: number = 16.67
local currentTier: QualityTier = "High"
local manualOverride: QualityTier? = nil
local lastTierChangeAt: number = 0
local initialized = false
local renderConn: RBXScriptConnection? = nil
local listeners: { (tier: QualityTier, vfxScale: number, cullDist: number) -> () } = {}

local function notifyListeners(tier: QualityTier)
	local scale = VFX_SCALE_BY_TIER[tier]
	local cull = SHIP_CULL_BY_TIER[tier]
	for _, fn in ipairs(listeners) do
		pcall(fn, tier, scale, cull)
	end
end

local function evaluateTier(now: number)
	if manualOverride then
		if currentTier ~= manualOverride then
			currentTier = manualOverride
			lastTierChangeAt = now
			notifyListeners(currentTier)
		end
		return
	end

	if (now - lastTierChangeAt) < MIN_HOLD_SEC then
		return
	end

	local nextTier: QualityTier = currentTier
	if currentTier == "High" then
		if emaFrameMs >= LOW_ENTER_MS then
			nextTier = "Low"
		elseif emaFrameMs >= BALANCED_ENTER_MS then
			nextTier = "Balanced"
		end
	elseif currentTier == "Balanced" then
		if emaFrameMs >= LOW_ENTER_MS then
			nextTier = "Low"
		elseif emaFrameMs <= BALANCED_EXIT_MS then
			nextTier = "High"
		end
	else
		-- Low
		if emaFrameMs <= BALANCED_EXIT_MS then
			nextTier = "High"
		elseif emaFrameMs <= LOW_EXIT_MS then
			nextTier = "Balanced"
		end
	end

	if nextTier ~= currentTier then
		currentTier = nextTier
		lastTierChangeAt = now
		notifyListeners(currentTier)
	end
end

function ThermalFpsGovernor.step(dt: number)
	local safeDt = if typeof(dt) == "number" and dt == dt and dt > 0
		then math.min(dt, MAX_SAMPLE_DT)
		else 0.01667
	local sampleMs = safeDt * 1000
	emaFrameMs = emaFrameMs + (sampleMs - emaFrameMs) * EMA_ALPHA
	evaluateTier(os.clock())
end

function ThermalFpsGovernor.getTier(): QualityTier
	return currentTier
end

function ThermalFpsGovernor.getEmaFrameMs(): number
	return emaFrameMs
end

function ThermalFpsGovernor.getTargetFrameMs(): number
	return TARGET_FRAME_MS
end

function ThermalFpsGovernor.getVfxScale(): number
	return VFX_SCALE_BY_TIER[currentTier]
end

function ThermalFpsGovernor.getShipAnimCullDistance(): number
	return SHIP_CULL_BY_TIER[currentTier]
end

function ThermalFpsGovernor.setManualOverride(tier: QualityTier?)
	manualOverride = tier
	evaluateTier(os.clock())
end

function ThermalFpsGovernor.onTierChanged(fn: (tier: QualityTier, vfxScale: number, cullDist: number) -> ())
	table.insert(listeners, fn)
end

function ThermalFpsGovernor.init()
	if initialized then
		return
	end
	initialized = true
	lastTierChangeAt = os.clock()
	local sig = RunService.PreRender or RunService.RenderStepped
	if sig then
		renderConn = sig:Connect(function(dt: number)
			ThermalFpsGovernor.step(dt)
		end)
	end
end

function ThermalFpsGovernor.destroy()
	if renderConn then
		pcall(function()
			renderConn:Disconnect()
		end)
		renderConn = nil
	end
	table.clear(listeners)
	initialized = false
end

return ThermalFpsGovernor
