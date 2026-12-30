--!strict
-- 3-Layer Hybrid R15 Animation Controller (HeadlessPoseSolver-Integrated)
--   Layer 1 ("Override"):        Artist-uploaded rbxassetid:// in AnimationRegistry.ASSET_ID_OVERRIDES
--                                (when populated) via Animator:LoadAnimation
--   Layer 2 ("ProceduralClip"):  HeadlessPoseSolver driving Motor6D.Transform directly across
--                                5-hit M1 combos, blade/polearm, parry/guard/dash/Air-Step,
--                                Boss windups, and 21 Beast morphs (with zero Animator:LoadAnimation
--                                or rbxassetid:// dependency; KeyframeSequence RegisterAnimationClip
--                                helper preserved for optional Studio clip inspection)
--   Layer 3 ("Motor6DFallback"): Headless / R6 pure-math HeadlessPoseSolver evaluation &
--                                loop-safe marker dispatch
-- Also provides 0.0s immediate hit-stop freezes (40-65ms parry/Power-Bomb freezes with zero
-- Roblox Animator 0.05s fade floor) & spring-damped directional camera impulse.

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
	additive: boolean?,
	jointMask: { [string]: boolean }?,
	priority: (string | number)?,
	onMarker: MarkerCallback?,
	useKeyframeSequence: boolean?,
}

type CharTrackState = {
	tracks: { [string]: AnimationTrack },
	markerConns: { [string]: { RBXScriptConnection } },
	poseRig: any?,
	motors: { [string]: Motor6D },
	motorsIndexed: boolean,
	activePoseClips: { [string]: boolean },
}

local AnimationController = {}

local initialized = false
local animRegistry: any = nil
local animGraphBuilder: any = nil
local combatGraphDescriptor: any = nil
local poseSolver: any = nil
local poseRegistryLoaded = false
local clipProvider: any = nil
local registeredClipIds: { [string]: string } = {}
local charStates: { [Model]: CharTrackState } = {}
local activeMode: ActiveMode = "Motor6DFallback"

local poseStepConn: RBXScriptConnection? = nil

-- Sakurai Asymmetrical Tiered Hit-Stop windows (seconds)
export type HitStopTier = "flurry" | "finisher" | "parry" | "heavy"
local HIT_STOP_TIERS: { [HitStopTier]: { minSec: number, maxSec: number, defaultSec: number, targetVibStuds: number } } = {
	flurry = { minSec = 0.0, maxSec = 0.016, defaultSec = 0.012, targetVibStuds = 0.0 },
	finisher = { minSec = 0.045, maxSec = 0.065, defaultSec = 0.055, targetVibStuds = 0.15 },
	parry = { minSec = 0.045, maxSec = 0.065, defaultSec = 0.060, targetVibStuds = 0.18 },
	heavy = { minSec = 0.085, maxSec = 0.110, defaultSec = 0.095, targetVibStuds = 0.22 },
}
AnimationController.HIT_STOP_TIERS = HIT_STOP_TIERS

type VibrationEntry = {
	hrp: BasePart,
	baseCF: CFrame,
	amp: number,
	endsAt: number,
	token: number,
}
local activeVibrations: { [Model]: VibrationEntry } = {}
local vibrationSeq = 0

-- Spring-damped directional camera impulse state
local impulsePos = Vector3.zero
local impulseVel = Vector3.zero
local impulseBound = false
local IMPULSE_STEP_NAME = "TarosAnimCameraImpulse"
local SPRING_STIFFNESS = 190
local SPRING_DAMPING = 18

local function safeRequireChild(mod: Instance?): any?
	if not mod then return nil end
	local ok, res = pcall(require :: any, mod)
	if ok then return res end
	return nil
end

local function resolveRegistry(): any
	if animRegistry ~= nil then return animRegistry end
	pcall(function()
		local shared = ReplicatedStorage:FindFirstChild("Shared")
		local mod = shared and shared:FindFirstChild("AnimationRegistry")
		animRegistry = safeRequireChild(mod)
	end)
	return animRegistry
end

local function resolveAnimGraphBuilder(): any
	if animGraphBuilder ~= nil then return animGraphBuilder end
	pcall(function()
		local shared = ReplicatedStorage:FindFirstChild("Shared")
		local animFolder = shared and shared:FindFirstChild("Animation")
		local mod = animFolder and animFolder:FindFirstChild("CombatAnimGraphBuilder")
		animGraphBuilder = safeRequireChild(mod)
	end)
	return animGraphBuilder
end

local function ensureCombatGraph(): any
	if combatGraphDescriptor ~= nil then return combatGraphDescriptor end
	local builder = resolveAnimGraphBuilder()
	if builder and type(builder.buildCombatGraph) == "function" then
		local ok, desc = pcall(builder.buildCombatGraph)
		if ok and desc then combatGraphDescriptor = desc end
	end
	return combatGraphDescriptor
end

local function resolveTrackPriority(clipId: string, clipDef: any, opts: PlayOptions?): Enum.AnimationPriority | string
	if opts and opts.priority ~= nil then
		if typeof(opts.priority) == "EnumItem" or type(opts.priority) == "string" then return opts.priority :: any end
	end
	if clipDef and clipDef.priority ~= nil then
		if typeof(clipDef.priority) == "EnumItem" or type(clipDef.priority) == "string" then return clipDef.priority :: any end
	end
	local graph = ensureCombatGraph()
	if graph and type(graph.priorityBuckets) == "table" then
		for tier, list in pairs(graph.priorityBuckets :: { [string]: { string } }) do
			if type(list) == "table" then
				for _, cid in ipairs(list) do
					if cid == clipId then return tostring(tier) end
				end
			end
		end
	end
	return "Action2"
end

local function resolvePoseSolver(): any
	if poseSolver == nil then pcall(function()
		local shared = ReplicatedStorage:FindFirstChild("Shared")
		local mod = shared and shared:FindFirstChild("HeadlessPoseSolver")
		poseSolver = safeRequireChild(mod)
	end) end
	if poseSolver and not poseRegistryLoaded then
		local reg = resolveRegistry()
		local loadRegFn: ((any) -> number)? = if reg and type(poseSolver.loadRegistry) == "function" then poseSolver.loadRegistry else nil
		if loadRegFn then
			local loaded = loadRegFn(reg)
			if loaded > 0 then poseRegistryLoaded = true end
		end
	end
	return poseSolver
end

local function resolveClipProvider(): any
	if clipProvider ~= nil then return clipProvider end
	local ok, svc = pcall(function() return game:GetService("AnimationClipProvider") end)
	if ok and svc then clipProvider = svc end
	return clipProvider
end

local function indexCharacterMotors(character: Model, state: CharTrackState)
	if state.motorsIndexed then return end
	state.motorsIndexed = true
	pcall(function()
		for _, desc in ipairs(character:GetDescendants()) do
			if desc:IsA("Motor6D") then
				state.motors[desc.Name] = desc
				if desc.Part1 and desc.Part1.Name ~= "" and not state.motors[desc.Part1.Name] then state.motors[desc.Part1.Name] = desc end
			end
		end
	end)
end

local function getOrCreateState(character: Model): CharTrackState
	local state = charStates[character]
	if not state then
		local solver = resolvePoseSolver()
		local createRigFn: (() -> any)? = if solver and type(solver.createRig) == "function" then solver.createRig else nil
		local rig = if createRigFn then createRigFn() else nil
		state = {
			tracks = {},
			markerConns = {},
			poseRig = rig,
			motors = {},
			motorsIndexed = false,
			activePoseClips = {},
		}
		charStates[character] = state
	end
	return state
end

local function ensureAnimator(character: Model): Animator?
	local hum = character:FindFirstChildOfClass("Humanoid")
	if not hum then return nil end
	local anim = hum:FindFirstChildOfClass("Animator")
	if anim then return anim end
	local ok, created = pcall(function()
		local a = Instance.new("Animator")
		a.Parent = hum
		return a
	end)
	if ok and created then return created end
	return nil
end

local function disconnectMarkers(state: CharTrackState, clipId: string)
	local list = state.markerConns[clipId]
	if not list then return end
	for _, conn in ipairs(list) do
		pcall(function() conn:Disconnect() end)
	end
	state.markerConns[clipId] = nil
end

local function applySolvedPoseToMotors(character: Model, state: CharTrackState)
	local solver = poseSolver
	local rig = state.poseRig
	if not solver or not rig then return end
	if not state.motorsIndexed then indexCharacterMotors(character, state) end
	local jointNames = rig.jointNames
	local jointCount = rig.jointCount
	local localPx = rig.localPx
	local localPy = rig.localPy
	local localPz = rig.localPz
	local localQx = rig.localQx
	local localQy = rig.localQy
	local localQz = rig.localQz
	local localQw = rig.localQw

	for j = 1, jointCount do
		local jName = jointNames[j]
		local motor = state.motors[jName]
		if motor and motor.Parent then
			local px, py, pz = localPx[j], localPy[j], localPz[j]
			local qx, qy, qz, qw = localQx[j], localQy[j], localQz[j], localQw[j]
			pcall(function() motor.Transform = CFrame.new(px, py, pz, qx, qy, qz, qw) end)
		end
	end
end

local function resetMotorsToIdentity(state: CharTrackState)
	for _, motor in pairs(state.motors) do
		if motor and motor.Parent then pcall(function() motor.Transform = CFrame.identity end) end
	end
end

local function stepTargetVibrations(now: number)
	for model, vib in pairs(activeVibrations) do
		if not model or not model.Parent or not vib.hrp or not vib.hrp.Parent or now >= vib.endsAt then
			if vib.hrp and vib.hrp.Parent then pcall(function() vib.hrp.CFrame = vib.baseCF end) end
			activeVibrations[model] = nil
		else
			local jitter = if math.floor(now * 90) % 2 == 0 then vib.amp else -vib.amp
			pcall(function() vib.hrp.CFrame = vib.baseCF * CFrame.new(jitter, 0, jitter * 0.35) end)
		end
	end
end

local function stepAllPoseRigs(dt: number)
	stepTargetVibrations(os.clock())
	local solver = poseSolver
	if not solver then return end
	local safeDt = math.clamp(tonumber(dt) or 0.016, 0, 0.25)
	for character, state in pairs(charStates) do
		if not character or not character.Parent then
			charStates[character] = nil
		elseif state.poseRig and next(state.activePoseClips) ~= nil then
			local wasInHitStop = solver.getHitStopRemaining(state.poseRig) > 0
			local stepped = solver.stepRig(state.poseRig, safeDt)
			local inHitStop = solver.getHitStopRemaining(state.poseRig) > 0
			if wasInHitStop and stepped == 0 and not inHitStop then
				stepped = solver.stepRig(state.poseRig, 0)
				inHitStop = solver.getHitStopRemaining(state.poseRig) > 0
			end
			applySolvedPoseToMotors(character, state)
			if stepped == 0 and not inHitStop then
				local liveCountFn: ((any) -> number)? = if type(solver.getActiveTrackCount) == "function" then solver.getActiveTrackCount else nil
				local liveTracks = if liveCountFn then liveCountFn(state.poseRig) else 0
				if liveTracks == 0 then
					table.clear(state.activePoseClips)
					resetMotorsToIdentity(state)
				end
			end
		end
	end
end

local function ensurePoseStepperBound()
	if poseStepConn then return end
	pcall(function()
		local sig = RunService.Heartbeat or RunService.PreRender
		if sig then poseStepConn = sig:Connect(function(dt: number) stepAllPoseRigs(dt) end) end
	end)
end

-- Resolves Layer 1 artist override asset ID or optional Layer 2 KeyframeSequence via AnimationClipProvider
local function resolveLayerAssetId(clipId: string, allowKeyframeSequence: boolean?): (string?, ActiveMode)
	local reg = resolveRegistry()
	if not reg then return nil, "Motor6DFallback" end

	-- Layer 1: Artist override ID
	local overrides = reg.ASSET_ID_OVERRIDES
	if type(overrides) == "table" then
		local overrideId = overrides[clipId]
		if type(overrideId) == "string" and overrideId ~= "" and string.find(overrideId, "rbxassetid://", 1, true) == 1 then return overrideId, "Override" end
	end

	-- Optional legacy KeyframeSequence registration (disabled by default in favor of HeadlessPoseSolver)
	if allowKeyframeSequence then
		local cached = registeredClipIds[clipId]
		if cached and cached ~= "" then return cached, "ProceduralClip" end
		local cp = resolveClipProvider()
		local buildSeqFn: ((string) -> any)? = if cp and type(reg.buildKeyframeSequence) == "function" then reg.buildKeyframeSequence else nil
		if cp and buildSeqFn then
			local seq = buildSeqFn(clipId)
			if seq then
				local regOk, contentId = pcall(function()
					local cpAny: any = cp
					return cpAny:RegisterAnimationClip(seq)
				end)
				if regOk and type(contentId) == "string" and contentId ~= "" then
					registeredClipIds[clipId] = contentId
					return contentId, "ProceduralClip"
				end
				pcall(function() seq:Destroy() end)
			end
		end
	end

	-- Layer 2/3: HeadlessPoseSolver driving Motor6D.Transform directly (zero Animator:LoadAnimation dependency)
	return nil, "ProceduralClip"
end

local function bindTrackMarkers(state: CharTrackState, clipId: string, track: AnimationTrack, onMarker: MarkerCallback?)
	disconnectMarkers(state, clipId)
	if not onMarker then return end
	local conns: { RBXScriptConnection } = {}
	local markerNames = { "HitFrame", "ParryWindow", "Footstep", "GuardBreak" }
	for _, mName in ipairs(markerNames) do
		local ok, conn = pcall(function()
			local trackAny: any = track
			return trackAny:GetMarkerReachedSignal(mName):Connect(function(val: any) onMarker(mName, if type(val) == "string" then val else tostring(val or "")) end)
		end)
		if ok and conn then table.insert(conns, conn) end
	end
	state.markerConns[clipId] = conns
end

local function playWithPoseSolver(character: Model, clipId: string, clipDef: any, opts: PlayOptions?): boolean
	local solver = resolvePoseSolver()
	if not solver then return false end
	if not solver.getClip(clipId) and clipDef then solver.loadClip(clipDef) end

	local state = getOrCreateState(character)
	if not state.poseRig then state.poseRig = solver.createRig() end
	indexCharacterMotors(character, state)
	ensurePoseStepperBound()

	local userCb = opts and opts.onMarker
	local wrappedCb = if userCb then function(_cId: string, markerName: string, value: string, _markerTime: number) pcall(userCb, markerName, value) end else nil

	local played = solver.playTrack(state.poseRig, clipId, {
		speed = if opts and opts.speed ~= nil then math.max(0.05, opts.speed) else 1.0,
		fadeIn = opts and opts.fadeIn,
		fadeOut = opts and opts.fadeOut,
		weight = opts and opts.weight,
		looped = opts and opts.looped,
		additive = opts and opts.additive,
		jointMask = opts and opts.jointMask,
		priority = opts and opts.priority,
		onMarker = wrappedCb,
		restart = true,
	})
	if not played then return false end

	state.activePoseClips[clipId] = true
	-- Evaluate frame 0 immediately so zero-time markers and initial pose take effect with zero latency
	solver.stepRig(state.poseRig, 0)
	local hasMotors = next(state.motors) ~= nil
	if hasMotors then
		applySolvedPoseToMotors(character, state)
		activeMode = "ProceduralClip"
	else
		activeMode = "Motor6DFallback"
	end
	return true
end

local function ensureImpulseBound()
	if impulseBound then return end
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
			if cam then cam.CFrame = cam.CFrame * CFrame.new(impulsePos) end
		end)
	end)
end

function AnimationController.init()
	if initialized then return end
	initialized = true
	resolveRegistry()
	ensureCombatGraph()
	resolvePoseSolver()
	resolveClipProvider()
	ensurePoseStepperBound()
	ensureImpulseBound()
end

function AnimationController.getCombatGraph(): any? return combatGraphDescriptor end

function AnimationController.getActiveMode(): ActiveMode return activeMode end

function AnimationController.getPoseRig(character: Model): any?
	local state = charStates[character]
	return if state then state.poseRig else nil
end

function AnimationController.getLimbOffset(character: Model, limbName: string): Vector3
	local solver = poseSolver
	local state = charStates[character]
	if solver and state and state.poseRig then
		local x, y, z = solver.getLimbOffsetRaw(state.poseRig, limbName)
		return Vector3.new(x, y, z)
	end
	return Vector3.zero
end

function AnimationController.step(dt: number) stepAllPoseRigs(dt) end

function AnimationController.play(character: Model, clipId: string, opts: PlayOptions?): boolean
	if not character or typeof(clipId) ~= "string" or clipId == "" then return false end
	local reg = resolveRegistry()
	local getClipFn: ((string) -> any)? = if reg and type(reg.getClip) == "function" then reg.getClip else nil
	local clipDef = if getClipFn then getClipFn(clipId) else nil
	if not clipDef then return false end

	-- Layer 1: Artist override IDs (or opt-in KeyframeSequence registration)
	local allowKs = opts ~= nil and opts.useKeyframeSequence == true
	local assetId, mode = resolveLayerAssetId(clipId, allowKs)
	if assetId then
		local animator = ensureAnimator(character)
		if animator then
			local ok, track = pcall(function()
				local builder = resolveAnimGraphBuilder()
				local loaderFn = function(animInst: Instance, animId: string): unknown
					local animObj = Instance.new("Animation")
					animObj.Name = "TarosAnim_" .. clipId
					animObj.AnimationId = animId
					local loaded = (animInst :: Animator):LoadAnimation(animObj)
					animObj:Destroy()
					return loaded
				end
				if builder and type(builder.getOrLoadTrack) == "function" then
					local prio = resolveTrackPriority(clipId, clipDef, opts)
					local getOrLoad: (Instance, string, Enum.AnimationPriority | string, (Instance, string) -> unknown) -> unknown = builder.getOrLoadTrack
					local got = getOrLoad(animator, assetId, prio, loaderFn)
					return got :: AnimationTrack
				end
				return loaderFn(animator, assetId) :: AnimationTrack
			end)
			if ok and track then
				local state = getOrCreateState(character)
				disconnectMarkers(state, clipId)
				local oldTrack = state.tracks[clipId]
				if oldTrack then pcall(function() oldTrack:Stop(0.05) end) end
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
	end

	-- Layer 2/3: HeadlessPoseSolver driving Motor6D.Transform (zero Animator:LoadAnimation dependency)
	return playWithPoseSolver(character, clipId, clipDef, opts)
end

function AnimationController.stop(character: Model, clipId: string?): boolean
	local state = charStates[character]
	if not state then return false end
	local solver = poseSolver
	if clipId then
		disconnectMarkers(state, clipId)
		state.activePoseClips[clipId] = nil
		if solver and state.poseRig then solver.stopTrack(state.poseRig, clipId, 0.08) end
		local track = state.tracks[clipId]
		if track then
			pcall(function() track:Stop(0.08) end)
			state.tracks[clipId] = nil
		end
		return true
	end

	for id, track in pairs(state.tracks) do
		disconnectMarkers(state, id)
		pcall(function() track:Stop(0.08) end)
	end
	table.clear(state.tracks)
	table.clear(state.activePoseClips)
	if solver and state.poseRig then solver.stopTrack(state.poseRig, nil, 0) end
	resetMotorsToIdentity(state)
	return true
end

local function pauseCharacterForHitStop(character: Model, dur: number, targetVibAmp: number, applyVibration: boolean)
	local state = charStates[character]
	local solver = poseSolver
	if state then
		if solver and state.poseRig then solver.setHitStop(state.poseRig, dur) end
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
					if track.IsPlaying then track:AdjustSpeed(origSpeed) end
				end)
			end)
		end
	end
	if applyVibration and targetVibAmp > 0.001 then
		local hrp = character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if hrp and hrp:IsA("BasePart") then
			vibrationSeq += 1
			local amp = math.clamp(targetVibAmp, 0.15, 0.25)
			activeVibrations[character] = {
				hrp = hrp,
				baseCF = hrp.CFrame,
				amp = amp,
				endsAt = os.clock() + dur,
				token = vibrationSeq,
			}
		end
	end
end

-- Sakurai Asymmetrical Tiered Hit-Stop:
--   "flurry"   -> 0-16 ms rapid flurries
--   "finisher" -> 45-65 ms M1 finishers
--   "parry"    -> 45-65 ms (0.28s Parry window)
--   "heavy"    -> 85-110 ms Heavy Clashes / Guard-Breaks / Power Bombs
-- Pauses attacker + victim ONLY when provided, with 0.15-0.25-stud target-only micro-vibration.
function AnimationController.triggerTieredHitStop(tier: HitStopTier, attacker: Model?, victim: Model?, durationOverride: number?, targetVibStuds: number?)
	local cfg = HIT_STOP_TIERS[tier] or HIT_STOP_TIERS.finisher
	local rawDur = if durationOverride ~= nil then durationOverride else cfg.defaultSec
	local dur = math.clamp(tonumber(rawDur) or cfg.defaultSec, cfg.minSec, cfg.maxSec)
	if dur <= 0 then return end
	local vibAmp = if targetVibStuds ~= nil then targetVibStuds else cfg.targetVibStuds
	if attacker or victim then
		if attacker then pauseCharacterForHitStop(attacker, dur, 0, false) end
		if victim then pauseCharacterForHitStop(victim, dur, vibAmp, vibAmp > 0) end
		return
	end
	for character in pairs(charStates) do
		pauseCharacterForHitStop(character, dur, 0, false)
	end
end

-- 0.0s immediate hit-stop freeze via HeadlessPoseSolver (0-110ms tiered windows with zero
-- Roblox Animator 0.05s fade floor); pauses attacker+victim only when specified.
function AnimationController.triggerHitStop(durationSec: number, attacker: Model?, victim: Model?, targetVibStuds: number?)
	local raw = tonumber(durationSec) or 0.055
	local dur = math.clamp(raw, 0.0, 0.110)
	if dur <= 0 then return end
	local vibAmp = if targetVibStuds ~= nil then targetVibStuds elseif dur >= 0.085 then 0.22 elseif dur >= 0.045 then 0.16 else 0.0
	if attacker or victim then
		if attacker then pauseCharacterForHitStop(attacker, dur, 0, false) end
		if victim then pauseCharacterForHitStop(victim, dur, vibAmp, vibAmp > 0) end
		return
	end
	for character in pairs(charStates) do
		pauseCharacterForHitStop(character, dur, 0, false)
	end
end

function AnimationController.triggerCameraImpulse(direction: Vector3, magnitude: number)
	ensureImpulseBound()
	local mag = math.clamp(tonumber(magnitude) or 0.25, 0.02, 1.5)
	local dir = if direction.Magnitude > 0.001 then direction.Unit else Vector3.new(0, 0, -1)
	impulseVel = impulseVel + dir * (mag * 18)
end

function AnimationController.getCachedTrackCount(character: Model): number
	local hum = character and character:FindFirstChildOfClass("Humanoid")
	local anim = hum and hum:FindFirstChildOfClass("Animator")
	if not anim then return 0 end
	local builder = resolveAnimGraphBuilder()
	if builder and type(builder.getAnimatorCacheStats) == "function" then
		local ok, stats = pcall(builder.getAnimatorCacheStats, anim)
		if ok and stats and type(stats.count) == "number" then return stats.count end
	end
	return 0
end

function AnimationController.clearCharacter(character: Model)
	if not character then return end
	local vib = activeVibrations[character]
	if vib and vib.hrp and vib.hrp.Parent then pcall(function() vib.hrp.CFrame = vib.baseCF end) end
	activeVibrations[character] = nil
	local hum = character:FindFirstChildOfClass("Humanoid")
	local anim = hum and hum:FindFirstChildOfClass("Animator")
	if anim then
		local builder = resolveAnimGraphBuilder()
		if builder and type(builder.clearAnimatorCache) == "function" then pcall(builder.clearAnimatorCache, anim) end
	end
	AnimationController.stop(character, nil)
	charStates[character] = nil
end

function AnimationController.destroy()
	for char in pairs(charStates) do
		AnimationController.clearCharacter(char)
	end
	local builder = animGraphBuilder
	if builder and type(builder.clearAnimatorCache) == "function" then pcall(builder.clearAnimatorCache, nil) end
	combatGraphDescriptor = nil
	local psc = poseStepConn
	if psc then
		pcall(function() psc:Disconnect() end)
		poseStepConn = nil
	end
	if impulseBound then
		pcall(function() RunService:UnbindFromRenderStep(IMPULSE_STEP_NAME) end)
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
			if ok then def = got end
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
				for _, rawKf in ipairs(kfs) do
					local kf = rawKf :: { [string]: any }
					local t = tonumber(kf.time)
					if t == nil or t < prevTime or t > dur + 0.001 then
						fallbackOk = false
						reason = "non-monotonic keyframe time"
						break
					end
					prevTime = t
					if type(kf.poses) == "table" then
						for _, rawPose in ipairs(kf.poses) do
							local poseSpec = rawPose :: { [string]: any }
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
					if not fallbackOk then break end
					if type(kf.markers) == "table" then
						for _, rawMarker in ipairs(kf.markers) do
							local mSpec = rawMarker :: { [string]: any }
							if type(mSpec.name) ~= "string" or not ALLOWED_MARKERS[mSpec.name] then
								fallbackOk = false
								reason = "invalid marker name: " .. tostring(mSpec.name)
								break
							end
							markerCount += 1
						end
					end
					if not fallbackOk then break end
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
