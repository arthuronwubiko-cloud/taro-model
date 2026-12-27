--!strict
-- 3-Layer Hybrid R15 Animation Controller
--   Layer 1 ("Override"):        Artist-uploaded rbxassetid:// in AnimationRegistry.ASSET_ID_OVERRIDES
--   Layer 2 ("ProceduralClip"):  KeyframeSequence registered via AnimationClipProvider:RegisterAnimationClip
--                                with GetMarkerReachedSignal("HitFrame" | "ParryWindow" | "Footstep")
--   Layer 3 ("Motor6DFallback"): Headless / R6 / pcall fallback applying Motor6D C0/Transform offsets
--                                + task.delay marker callbacks
-- Also provides 0.04-0.065s micro-hitstop & spring-damped directional camera impulse.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

export type ActiveMode = "Override" | "ProceduralClip" | "Motor6DFallback"

export type MarkerCallback = (markerName: string, value: string) -> ()

export type PlayOptions = {
	speed: number?,
	fadeIn: number?,
	fadeOut: number?,
	weight: number?,
	looped: boolean?,
	onMarker: MarkerCallback?,
}

type ActiveFallback = {
	clipId: string,
	token: number,
	timers: { thread },
	restores: { { motor: Motor6D, origC0: CFrame } },
}

type CharTrackState = {
	tracks: { [string]: AnimationTrack },
	markerConns: { [string]: { RBXScriptConnection } },
	fallbacks: { [string]: ActiveFallback },
	tokenCounter: number,
}

local AnimationController = {}

local initialized = false
local animRegistry: any = nil
local clipProvider: any = nil
local registeredClipIds: { [string]: string } = {}
local charStates: { [Model]: CharTrackState } = {}
local activeMode: ActiveMode = "Motor6DFallback"

-- Spring-damped directional camera impulse state
local impulsePos = Vector3.zero
local impulseVel = Vector3.zero
local impulseBound = false
local IMPULSE_STEP_NAME = "TarosAnimCameraImpulse"
local SPRING_STIFFNESS = 190
local SPRING_DAMPING = 18

local function resolveRegistry(): any
	if animRegistry ~= nil then
		return animRegistry
	end
	pcall(function()
		local shared = ReplicatedStorage:FindFirstChild("Shared")
		local mod = shared and shared:FindFirstChild("AnimationRegistry")
		if mod then
			animRegistry = require(mod)
		end
	end)
	return animRegistry
end

local function resolveClipProvider(): any
	if clipProvider ~= nil then
		return clipProvider
	end
	local ok, svc = pcall(function()
		return game:GetService("AnimationClipProvider")
	end)
	if ok and svc then
		clipProvider = svc
	end
	return clipProvider
end

local function getOrCreateState(character: Model): CharTrackState
	local state = charStates[character]
	if not state then
		state = {
			tracks = {},
			markerConns = {},
			fallbacks = {},
			tokenCounter = 0,
		}
		charStates[character] = state
	end
	return state
end

local function ensureAnimator(character: Model): Animator?
	local hum = character:FindFirstChildOfClass("Humanoid")
	if not hum then
		return nil
	end
	local anim = hum:FindFirstChildOfClass("Animator")
	if anim then
		return anim
	end
	local ok, created = pcall(function()
		local a = Instance.new("Animator")
		a.Parent = hum
		return a
	end)
	if ok and created then
		return created
	end
	return nil
end

local function disconnectMarkers(state: CharTrackState, clipId: string)
	local list = state.markerConns[clipId]
	if not list then
		return
	end
	for _, conn in ipairs(list) do
		pcall(function()
			conn:Disconnect()
		end)
	end
	state.markerConns[clipId] = nil
end

local function clearFallback(state: CharTrackState, clipId: string)
	local fb = state.fallbacks[clipId]
	if not fb then
		return
	end
	fb.token += 1
	for _, thr in ipairs(fb.timers) do
		pcall(function()
			task.cancel(thr)
		end)
	end
	for _, entry in ipairs(fb.restores) do
		pcall(function()
			if entry.motor and entry.motor.Parent then
				entry.motor.C0 = entry.origC0
			end
		end)
	end
	state.fallbacks[clipId] = nil
end

local function getMotorByJointName(character: Model, jointName: string): Motor6D?
	for _, desc in ipairs(character:GetDescendants()) do
		if desc:IsA("Motor6D") then
			if desc.Name == jointName or (desc.Part1 and desc.Part1.Name == jointName) then
				return desc
			end
		end
	end
	return nil
end

local function specToCFrame(cfArr: { number }): CFrame
	local px = cfArr[1] or 0
	local py = cfArr[2] or 0
	local pz = cfArr[3] or 0
	local rx = math.rad(cfArr[4] or 0)
	local ry = math.rad(cfArr[5] or 0)
	local rz = math.rad(cfArr[6] or 0)
	return CFrame.new(px, py, pz) * CFrame.Angles(rx, ry, rz)
end

local function resolveLayerAssetId(clipId: string): (string?, ActiveMode)
	local reg = resolveRegistry()
	if not reg then
		return nil, "Motor6DFallback"
	end

	-- Layer 1: Artist override ID
	local overrides = reg.ASSET_ID_OVERRIDES
	if type(overrides) == "table" then
		local overrideId = overrides[clipId]
		if type(overrideId) == "string" and overrideId ~= "" and string.find(overrideId, "rbxassetid://", 1, true) == 1 then
			return overrideId, "Override"
		end
	end

	-- Layer 2: Procedural KeyframeSequence registered via AnimationClipProvider
	local cached = registeredClipIds[clipId]
	if cached and cached ~= "" then
		return cached, "ProceduralClip"
	end

	local cp = resolveClipProvider()
	if cp and type(reg.buildKeyframeSequence) == "function" then
		local seq = reg.buildKeyframeSequence(clipId)
		if seq then
			local regOk, contentId = pcall(function()
				local cpAny: any = cp
				return cpAny:RegisterAnimationClip(seq)
			end)
			if regOk and type(contentId) == "string" and contentId ~= "" then
				registeredClipIds[clipId] = contentId
				return contentId, "ProceduralClip"
			end
			pcall(function()
				seq:Destroy()
			end)
		end
	end

	-- Layer 3: Motor6D C0/Transform fallback
	return nil, "Motor6DFallback"
end

local function bindTrackMarkers(state: CharTrackState, clipId: string, track: AnimationTrack, onMarker: MarkerCallback?)
	disconnectMarkers(state, clipId)
	if not onMarker then
		return
	end
	local conns: { RBXScriptConnection } = {}
	local markerNames = { "HitFrame", "ParryWindow", "Footstep", "GuardBreak" }
	for _, mName in ipairs(markerNames) do
		local ok, conn = pcall(function()
			local trackAny: any = track
			return trackAny:GetMarkerReachedSignal(mName):Connect(function(val: any)
				onMarker(mName, if type(val) == "string" then val else tostring(val or ""))
			end)
		end)
		if ok and conn then
			table.insert(conns, conn)
		end
	end
	state.markerConns[clipId] = conns
end

local function playMotor6DFallback(character: Model, clipId: string, clipDef: any, opts: PlayOptions?): boolean
	local state = getOrCreateState(character)
	clearFallback(state, clipId)
	state.tokenCounter += 1
	local myToken = state.tokenCounter

	local speed = math.max(0.1, (opts and opts.speed) or 1.0)
	local onMarker = opts and opts.onMarker
	local fb: ActiveFallback = {
		clipId = clipId,
		token = myToken,
		timers = {},
		restores = {},
	}
	local restoreSeen: { [Motor6D]: boolean } = {}
	state.fallbacks[clipId] = fb

	local keyframes = clipDef and clipDef.keyframes or {}
	for _, kf in ipairs(keyframes) do
		local delaySec = math.max(0, (tonumber(kf.time) or 0) / speed)
		local thr = task.delay(delaySec, function()
			if state.fallbacks[clipId] ~= fb or fb.token ~= myToken then
				return
			end
			if type(kf.poses) == "table" then
				for _, poseSpec in ipairs(kf.poses) do
					local motor = getMotorByJointName(character, poseSpec.jointName)
					if motor then
						if not restoreSeen[motor] then
							restoreSeen[motor] = true
							table.insert(fb.restores, { motor = motor, origC0 = motor.C0 })
						end
						pcall(function()
							local offset = specToCFrame(poseSpec.cframe)
							motor.Transform = offset
							local orig = motor.C0
							for _, r in ipairs(fb.restores) do
								if r.motor == motor then
									orig = r.origC0
									break
								end
							end
							motor.C0 = orig * offset
						end)
					end
				end
			end
			if onMarker and type(kf.markers) == "table" then
				for _, mSpec in ipairs(kf.markers) do
					pcall(onMarker, mSpec.name, mSpec.value or "")
				end
			end
		end)
		table.insert(fb.timers, thr)
	end

	local totalDur = (clipDef and tonumber(clipDef.duration) or 0.35) / speed
	local endThr = task.delay(totalDur + 0.02, function()
		if state.fallbacks[clipId] == fb and fb.token == myToken then
			clearFallback(state, clipId)
		end
	end)
	table.insert(fb.timers, endThr)
	activeMode = "Motor6DFallback"
	return true
end

local function ensureImpulseBound()
	if impulseBound then
		return
	end
	impulseBound = true
	pcall(function()
		RunService:BindToRenderStep(IMPULSE_STEP_NAME, Enum.RenderPriority.Camera.Value + 2, function(dt: number)
			local safeDt = math.clamp(tonumber(dt) or 0.016, 0.001, 0.05)
			if impulsePos.Magnitude < 0.001 and impulseVel.Magnitude < 0.001 then
				impulsePos = Vector3.zero
				impulseVel = Vector3.zero
				return
			end
			-- Critically damped spring restoring directional kick back to zero
			local acc = (-impulsePos * SPRING_STIFFNESS) - (impulseVel * SPRING_DAMPING)
			impulseVel = impulseVel + acc * safeDt
			impulsePos = impulsePos + impulseVel * safeDt
			local cam = Workspace.CurrentCamera
			if cam then
				cam.CFrame = cam.CFrame * CFrame.new(impulsePos)
			end
		end)
	end)
end

function AnimationController.init()
	if initialized then
		return
	end
	initialized = true
	resolveRegistry()
	resolveClipProvider()
	ensureImpulseBound()
end

function AnimationController.getActiveMode(): ActiveMode
	return activeMode
end

function AnimationController.play(character: Model, clipId: string, opts: PlayOptions?): boolean
	if not character or typeof(clipId) ~= "string" or clipId == "" then
		return false
	end
	local reg = resolveRegistry()
	local clipDef = if reg and type(reg.getClip) == "function" then reg.getClip(clipId) else nil
	if not clipDef then
		return false
	end

	local assetId, mode = resolveLayerAssetId(clipId)
	local animator = ensureAnimator(character)
	if assetId and animator then
		local ok, track = pcall(function()
			local animObj = Instance.new("Animation")
			animObj.Name = "TarosAnim_" .. clipId
			animObj.AnimationId = assetId
			local loaded = animator:LoadAnimation(animObj)
			animObj:Destroy()
			return loaded
		end)
		if ok and track then
			local state = getOrCreateState(character)
			disconnectMarkers(state, clipId)
			local oldTrack = state.tracks[clipId]
			if oldTrack then
				pcall(function()
					oldTrack:Stop(0.05)
				end)
			end
			pcall(function()
				if opts and opts.looped ~= nil then
					track.Looped = opts.looped
				else
					track.Looped = clipDef.looped == true
				end
				local fadeIn = (opts and opts.fadeIn) or clipDef.fadeIn or 0.05
				local weight = (opts and opts.weight) or 1.0
				local speed = (opts and opts.speed) or 1.0
				track:Play(fadeIn, weight, speed)
			end)
			bindTrackMarkers(state, clipId, track, opts and opts.onMarker)
			state.tracks[clipId] = track
			activeMode = mode
			return true
		end
	end

	-- Layer 3 fallback (headless, R6, or Animator unavailable)
	return playMotor6DFallback(character, clipId, clipDef, opts)
end

function AnimationController.stop(character: Model, clipId: string?): boolean
	local state = charStates[character]
	if not state then
		return false
	end
	if clipId then
		disconnectMarkers(state, clipId)
		clearFallback(state, clipId)
		local track = state.tracks[clipId]
		if track then
			pcall(function()
				track:Stop(0.08)
			end)
			state.tracks[clipId] = nil
		end
		return true
	end

	for id, track in pairs(state.tracks) do
		disconnectMarkers(state, id)
		pcall(function()
			track:Stop(0.08)
		end)
	end
	table.clear(state.tracks)
	for id in pairs(state.fallbacks) do
		clearFallback(state, id)
	end
	return true
end

function AnimationController.triggerHitStop(durationSec: number)
	local dur = math.clamp(tonumber(durationSec) or 0.05, 0.04, 0.065)
	for _, state in pairs(charStates) do
		for _, track in pairs(state.tracks) do
			local origSpeed = 1
			pcall(function()
				if track.IsPlaying then
					origSpeed = if track.Speed == 0 then 1 else track.Speed
					track:AdjustSpeed(0)
				end
			end)
			task.delay(dur, function()
				pcall(function()
					if track.IsPlaying then
						track:AdjustSpeed(origSpeed)
					end
				end)
			end)
		end
	end
end

function AnimationController.triggerCameraImpulse(direction: Vector3, magnitude: number)
	ensureImpulseBound()
	local mag = math.clamp(tonumber(magnitude) or 0.25, 0.02, 1.5)
	local dir = if direction.Magnitude > 0.001 then direction.Unit else Vector3.new(0, 0, -1)
	impulseVel = impulseVel + dir * (mag * 18)
end

function AnimationController.clearCharacter(character: Model)
	if not character then
		return
	end
	AnimationController.stop(character, nil)
	charStates[character] = nil
end

function AnimationController.destroy()
	for char in pairs(charStates) do
		AnimationController.clearCharacter(char)
	end
	if impulseBound then
		pcall(function()
			RunService:UnbindFromRenderStep(IMPULSE_STEP_NAME)
		end)
		impulseBound = false
	end
	impulsePos = Vector3.zero
	impulseVel = Vector3.zero
	initialized = false
end

export type BeastClipEntryReport = {
	exists: boolean,
	keyframes: number,
	markers: number,
	hasFallback: boolean,
}

export type BeastClipBindingResult = {
	total: number,
	passed: number,
	failed: { string },
	clips: { [string]: BeastClipEntryReport },
}

local BEAST_CLIP_IDS = { "beast_idle", "beast_sprint", "beast_roar", "beast_claw_slash" }
local ALLOWED_MARKERS: { [string]: boolean } = {
	HitFrame = true,
	ParryWindow = true,
	Footstep = true,
	GuardBreak = true,
}

function AnimationController.verifyBeastClipBindings(): BeastClipBindingResult
	local reg = resolveRegistry()
	local clipsTable = if reg and type(reg.CLIPS) == "table" then reg.CLIPS else nil
	local failed: { string } = {}
	local reports: { [string]: BeastClipEntryReport } = {}
	local passed = 0

	for _, clipId in ipairs(BEAST_CLIP_IDS) do
		local def = if clipsTable then clipsTable[clipId] else nil
		if not def and reg and type(reg.getClip) == "function" then
			local ok, got = pcall(reg.getClip, clipId)
			if ok then
				def = got
			end
		end

		local exists = (def ~= nil)
		local kfCount = 0
		local markerCount = 0
		local fallbackOk = false
		local reason: string? = nil

		if not exists then
			reason = "missing in AnimationRegistry.CLIPS"
		else
			local kfs = def.keyframes
			local dur = tonumber(def.duration) or 0
			if type(kfs) ~= "table" or #kfs < 2 or dur <= 0 then
				reason = "invalid keyframes or duration"
			else
				kfCount = #kfs
				fallbackOk = true
				local prevTime = -0.001
				for _, kf in ipairs(kfs) do
					local t = tonumber(kf.time)
					if t == nil or t < prevTime or t > dur + 0.001 then
						fallbackOk = false
						reason = "non-monotonic keyframe time"
						break
					end
					prevTime = t
					if type(kf.poses) == "table" then
						for _, poseSpec in ipairs(kf.poses) do
							if type(poseSpec.jointName) ~= "string" or poseSpec.jointName == "" then
								fallbackOk = false
								reason = "invalid pose jointName"
								break
							end
							if type(poseSpec.cframe) ~= "table" or #poseSpec.cframe < 6 then
								fallbackOk = false
								reason = "invalid pose cframe array"
								break
							end
						end
					else
						fallbackOk = false
						reason = "missing poses table"
					end
					if not fallbackOk then
						break
					end
					if type(kf.markers) == "table" then
						for _, mSpec in ipairs(kf.markers) do
							if type(mSpec.name) ~= "string" or not ALLOWED_MARKERS[mSpec.name] then
								fallbackOk = false
								reason = "invalid marker name: " .. tostring(mSpec.name)
								break
							end
							markerCount += 1
						end
					end
					if not fallbackOk then
						break
					end
				end
			end
		end

		reports[clipId] = {
			exists = exists,
			keyframes = kfCount,
			markers = markerCount,
			hasFallback = fallbackOk,
		}

		if exists and fallbackOk and reason == nil then
			passed += 1
		else
			table.insert(failed, clipId .. ": " .. (reason or "binding failed"))
		end
	end

	return {
		total = #BEAST_CLIP_IDS,
		passed = passed,
		failed = failed,
		clips = reports,
	}
end

return AnimationController
