--!strict
-- Spatial Audio Ring Pool (New Roblox Audio API Only — ZERO legacy Sound instances!)
-- Graph per slot: AudioPlayer -> Wire -> AudioEqualizer -> Wire -> AudioEmitter
-- Shared buses: 1 shared indoor AudioReverb bus (TarosIndoorReverbBus) + per-squad Lowpass12dB AudioFilter
-- Sprite-sheet PlaybackRegion slicing via Shared.GeneratedAssets.audio (fallback to AudioCatalog IDs)
-- Attenuation: SetDistanceAttenuation({ [10] = 1.0, [55] = 0.35, [200] = 0.0 })
-- SoundService.CharacterSoundsUseNewApi = true (pcall-guarded), +-0.05 PlaybackSpeed jitter, HapticEffect

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

export type SfxLayer = {
	volume: number,
	pitchMin: number,
	pitchMax: number,
	delaySec: number,
	lowGain: number,
	midGain: number,
	highGain: number,
	soundId: string?,
	rapidJitter: number?,
	toneProfile: string?,
	cueId: string?,
}
export type ToneEq = { lowGain: number, midGain: number, highGain: number }
export type SquadBus = { squadId: string, filter: any?, occluded: boolean, cutoffHz: number }
type AudioSlot = { anchor: Part, player: AudioPlayer, emitter: AudioEmitter, wire: Wire, eq: any? }
export type PoolStats = {
	slotCount: number,
	cursor: number,
	hasIndoorReverbBus: boolean,
	indoorReverbActive: boolean,
	squadBusCount: number,
	hasGeneratedAudio: boolean,
	activeHapticStrength: number,
}

local SpatialAudioPool = {}
local SLOT_COUNT = 24
local DEFAULT_JITTER = 0.05
local OCCLUDED_HZ = 500
local CLEAR_HZ = 22000
local PARKED_CF = CFrame.new(0, -5000, 0)
local ATTENUATION_CURVE: { [number]: number } = { [10] = 1.0, [55] = 0.35, [200] = 0.0 }

pcall(function() (SoundService :: any).CharacterSoundsUseNewApi = true end)
pcall(function() (SoundService :: any).AcousticSimulationEnabled = true end)

local SFX_IDS: { [string]: string } = {
	SlashWhoosh = "rbxassetid://9113081793",
	DodgeWhoosh = "rbxassetid://9113081793",
	ParryClang = "rbxassetid://9116891864",
	ParryRingTail = "rbxassetid://9114222045",
	PowerBombBoom = "rbxassetid://9120769331",
	HeavyImpact = "rbxassetid://9120769331",
	BeamCrack = "rbxassetid://9114249288",
	CannonBlast = "rbxassetid://9125402735",
	GrappleWinch = "rbxassetid://9125626281",
	AirStepPop = "rbxassetid://9117053526",
	AuraHum = "rbxassetid://9119784120",
}
SpatialAudioPool.SFX_IDS = SFX_IDS

local TONE_PROFILES: { [string]: ToneEq } = {
	MetallicParry = { lowGain = -6, midGain = 2, highGain = 6 },
	SubmergedHull = { lowGain = 6, midGain = -3, highGain = -8 },
	Neutral = { lowGain = 0, midGain = 0, highGain = 0 },
}
SpatialAudioPool.TONE_PROFILES = TONE_PROFILES

local RECIPE_META: { [string]: { rapidJitter: number, toneProfile: string } } = {
	SlashWhoosh = { rapidJitter = DEFAULT_JITTER, toneProfile = "Neutral" },
	DodgeWhoosh = { rapidJitter = DEFAULT_JITTER, toneProfile = "Neutral" },
	ParryClang = { rapidJitter = 0, toneProfile = "MetallicParry" },
	GrappleWinch = { rapidJitter = 0, toneProfile = "MetallicParry" },
	CannonBlast = { rapidJitter = 0, toneProfile = "SubmergedHull" },
	OceanCalm = { rapidJitter = 0, toneProfile = "SubmergedHull" },
	SaltFogHum = { rapidJitter = 0, toneProfile = "SubmergedHull" },
	TempestThunder = { rapidJitter = 0, toneProfile = "SubmergedHull" },
	MaelstromResonance = { rapidJitter = 0, toneProfile = "SubmergedHull" },
}

local function L(v: number, pMin: number, pMax: number, d: number, lg: number, mg: number, hg: number, id: string, cue: string): SfxLayer
	return {
		volume = v,
		pitchMin = pMin,
		pitchMax = pMax,
		delaySec = d,
		lowGain = lg,
		midGain = mg,
		highGain = hg,
		soundId = id,
		cueId = cue,
	}
end

local SFX_RECIPES: { [string]: { SfxLayer } } = {
	SlashWhoosh = {
		L(0.12, 0.72, 0.88, 0.00, 4, -6, -12, SFX_IDS.SlashWhoosh, "slash_whoosh_light"),
		L(0.16, 1.35, 1.62, 0.00, -12, 5, 3, SFX_IDS.SlashWhoosh, "slash_whoosh_light"),
		L(0.09, 1.95, 2.25, 0.025, -20, -3, 6, SFX_IDS.AirStepPop, "slash_whoosh_light"),
	},
	PowerBombBoom = {
		L(0.36, 0.42, 0.54, 0.00, 9, -4, -18, SFX_IDS.PowerBombBoom, "power_bomb_boom"),
		L(0.24, 0.88, 1.08, 0.01, -4, 5, 2, SFX_IDS.CannonBlast, "power_bomb_boom"),
		L(0.14, 1.32, 1.56, 0.045, -16, -2, 5, SFX_IDS.SlashWhoosh, "power_bomb_boom"),
	},
	ParryClang = {
		L(0.18, 0.62, 0.74, 0.00, 5, -2, -10, SFX_IDS.ParryClang, "parry_clang"),
		L(0.32, 1.15, 1.35, 0.00, -14, 7, 7, SFX_IDS.ParryClang, "parry_clang"),
		L(0.16, 1.90, 2.25, 0.025, -22, 0, 8, SFX_IDS.ParryRingTail, "parry_ring_tail"),
	},
	DodgeWhoosh = {
		L(0.10, 0.90, 1.08, 0.00, 2, -6, -10, SFX_IDS.DodgeWhoosh, "dodge_whoosh"),
		L(0.14, 1.65, 1.92, 0.00, -14, 3, 5, SFX_IDS.DodgeWhoosh, "dodge_whoosh"),
		L(0.10, 1.95, 2.25, 0.02, -18, -2, 7, SFX_IDS.AirStepPop, "dodge_whoosh"),
	},
	BeamCrack = {
		L(0.22, 0.55, 0.68, 0.00, 7, -2, -12, SFX_IDS.PowerBombBoom, "herb_cast_flare"),
		L(0.26, 1.02, 1.24, 0.005, -8, 6, 6, SFX_IDS.BeamCrack, "powder_ignite"),
		L(0.14, 1.55, 1.85, 0.04, -18, 2, 7, SFX_IDS.BeamCrack, "powder_ignite"),
	},
	HeavyImpact = {
		L(0.40, 0.34, 0.46, 0.00, 10, -4, -20, SFX_IDS.HeavyImpact, "melee_strike_heavy"),
		L(0.26, 0.80, 1.02, 0.01, 2, 6, 3, SFX_IDS.CannonBlast, "melee_strike_heavy"),
		L(0.16, 1.35, 1.65, 0.05, -18, -2, 6, SFX_IDS.ParryClang, "blade_clash"),
	},
	CannonBlast = {
		L(0.38, 0.62, 0.78, 0.00, 10, 2, -10, SFX_IDS.CannonBlast, "cannon_blast_heavy"),
		L(0.24, 0.88, 1.08, 0.015, 4, 4, -4, SFX_IDS.PowerBombBoom, "cannon_blast_light"),
		L(0.12, 1.30, 1.55, 0.04, -14, -2, 4, SFX_IDS.SlashWhoosh, "shell_splash"),
	},
	GrappleWinch = {
		L(0.24, 0.96, 1.18, 0.00, -4, 6, 5, SFX_IDS.GrappleWinch, "clockwork_latch"),
		L(0.16, 1.35, 1.62, 0.025, -12, 4, 6, SFX_IDS.ParryClang, "anchor_chain_drop"),
		L(0.10, 1.45, 1.72, 0.05, -16, -2, 4, SFX_IDS.SlashWhoosh, "turret_reload_latch"),
	},
	AirStepPop = {
		L(0.22, 0.95, 1.18, 0.00, 2, 4, 2, SFX_IDS.AirStepPop, "dodge_whoosh"),
		L(0.12, 1.50, 1.78, 0.015, -12, 1, 5, SFX_IDS.DodgeWhoosh, "dodge_whoosh"),
	},
	AuraHum = {
		L(0.20, 0.68, 0.82, 0.00, 6, 4, -6, SFX_IDS.AuraHum, "herb_aura_pulse"),
		L(0.12, 1.15, 1.32, 0.04, -10, 2, 6, SFX_IDS.ParryRingTail, "herb_bloom_chime"),
	},
	OceanCalm = { L(0.05, 0.62, 0.72, 0.00, 2, -8, -12, SFX_IDS.DodgeWhoosh, "ocean_calm_swell") },
	SquallWind = { L(0.10, 0.55, 0.75, 0.00, 4, -2, -6, SFX_IDS.SlashWhoosh, "squall_wind_gust") },
	SaltFogHum = { L(0.08, 0.45, 0.58, 0.00, 6, -4, -14, SFX_IDS.AuraHum, "salt_fog_hum") },
	TempestThunder = {
		L(0.26, 0.38, 0.54, 0.00, 10, 2, -8, SFX_IDS.CannonBlast, "tempest_thunder"),
		L(0.14, 1.15, 1.45, 0.05, -12, 4, 6, SFX_IDS.BeamCrack, "tempest_thunder"),
	},
	MaelstromResonance = {
		L(0.22, 0.42, 0.56, 0.00, 8, 0, -10, SFX_IDS.PowerBombBoom, "maelstrom_resonance"),
		L(0.12, 0.90, 1.15, 0.03, -6, 4, 2, SFX_IDS.AuraHum, "maelstrom_resonance"),
	},
}

local fastMode = false
local hapticStrength = 1.0
local indoorReverbActive = false
local initialized = false
local sfxFolder: Folder? = nil
local slotPool: { AudioSlot } = {}
local slotCursor = 1
local sharedIndoorReverb: any? = nil
local squadBuses: { [string]: SquadBus } = {}
local audioCatalogRef: any = nil
local audioCatalogChecked = false
local generatedAudioRef: any = nil
local generatedAudioChecked = false

local function safeRequireChild(mod: Instance?): any?
	if not mod then return nil end
	local ok, res = pcall(require :: any, mod)
	if ok then return res end
	return nil
end

local function getAudioCatalog(): any?
	if not audioCatalogChecked then
		audioCatalogChecked = true
		pcall(function()
			local sh = ReplicatedStorage:FindFirstChild("Shared")
			local mod = sh and sh:FindFirstChild("AudioCatalog")
			audioCatalogRef = safeRequireChild(mod)
		end)
	end
	return audioCatalogRef
end
SpatialAudioPool.getAudioCatalog = getAudioCatalog

local function getGeneratedAudio(): any?
	if not generatedAudioChecked then
		generatedAudioChecked = true
		pcall(function()
			local sh = ReplicatedStorage:FindFirstChild("Shared")
			local gen = sh and sh:FindFirstChild("GeneratedAssets")
			local mod = gen and gen:FindFirstChild("audio")
			generatedAudioRef = safeRequireChild(mod)
		end)
	end
	return generatedAudioRef
end

local function ensureFolder(): Folder?
	if sfxFolder and sfxFolder.Parent then return sfxFolder end
	local existing = Workspace:FindFirstChild("TarosFoleyPool")
	if existing and existing:IsA("Folder") then
		sfxFolder = existing
		return existing
	end
	local ok, created = pcall(function()
		local f = Instance.new("Folder")
		f.Name = "TarosFoleyPool"
		f.Parent = Workspace
		return f
	end)
	if ok and created then
		sfxFolder = created
		return created
	end
	return nil
end

local function ensureCameraAudioListener()
	pcall(function()
		local cam = Workspace.CurrentCamera
		if cam and not cam:FindFirstChild("TarosAudioListener") then
			local listener = Instance.new("AudioListener")
			listener.Name = "TarosAudioListener"
			listener.Parent = cam
		end
	end)
end

local function ensureIndoorReverbBus(): any?
	if sharedIndoorReverb then return sharedIndoorReverb end
	local folder = ensureFolder()
	if not folder then return nil end
	pcall(function()
		local existing = folder:FindFirstChild("TarosIndoorReverbBus")
		if existing then
			sharedIndoorReverb = existing
			return
		end
		local rev = Instance.new("AudioReverb")
		rev.Name = "TarosIndoorReverbBus"
		local rAny: any = rev
		rAny.DecayTime = 1.65
		rAny.Density = 0.72
		rAny.Diffusion = 0.68
		rAny.WetLevel = -80
		rAny.DryLevel = 0
		rev.Parent = folder
		sharedIndoorReverb = rev
		local outOk, outObj = pcall(function()
			local devOut = Instance.new("AudioDeviceOutput")
			devOut.Name = "TarosIndoorReverbOutput"
			devOut.Parent = folder
			return devOut
		end)
		if outOk and outObj then
			local w = Instance.new("Wire")
			w.Name = "IndoorReverbOutWire"
			w.SourceInstance = rev
			w.TargetInstance = outObj
			w.Parent = folder
		end
	end)
	return sharedIndoorReverb
end

local function ensureSquadBus(squadId: string): SquadBus
	local key = if squadId ~= "" then squadId else "default"
	local existing = squadBuses[key]
	if existing then return existing end
	local folder = ensureFolder()
	local filterInst: any = nil
	if folder then
		pcall(function()
			local flt = Instance.new("AudioFilter")
			flt.Name = "SquadFilter_" .. key
			local fAny: any = flt
			if Enum and (Enum :: any).AudioFilterType and (Enum :: any).AudioFilterType.Lowpass12dB then fAny.FilterType = (Enum :: any).AudioFilterType.Lowpass12dB end
			fAny.Frequency = CLEAR_HZ
			fAny.Q = 0.707
			flt.Parent = folder
			filterInst = flt
		end)
	end
	local bus: SquadBus = { squadId = key, filter = filterInst, occluded = false, cutoffHz = CLEAR_HZ }
	squadBuses[key] = bus
	return bus
end

local function buildSlots()
	if #slotPool > 0 then return end
	local folder = ensureFolder()
	if not folder then return end
	ensureIndoorReverbBus()
	for i = 1, SLOT_COUNT do
		local ok, slot = pcall(function(): AudioSlot
			local anchor = Instance.new("Part")
			anchor.Name = "FoleyNode_" .. tostring(i)
			anchor.Anchored = true
			anchor.CanCollide = false
			anchor.CanQuery = false
			anchor.CanTouch = false
			anchor.CastShadow = false
			anchor.Transparency = 1
			anchor.Size = Vector3.new(0.2, 0.2, 0.2)
			anchor.CFrame = PARKED_CF
			anchor.Parent = folder

			local ap = Instance.new("AudioPlayer")
			ap.Name = "FoleyPlayer_" .. tostring(i)
			local apAny: any = ap
			apAny.AssetId = SFX_IDS.SlashWhoosh
			ap.Volume = 0
			ap.Parent = anchor

			local ae = Instance.new("AudioEmitter")
			ae.Name = "FoleyEmitter_" .. tostring(i)
			ae.Parent = anchor
			pcall(function()
				local aeAny: any = ae
				local setAtten: ((any, { [number]: number }) -> ())? = if type(aeAny.SetDistanceAttenuation) == "function" then aeAny.SetDistanceAttenuation else nil
				if setAtten then setAtten(aeAny, ATTENUATION_CURVE) end
			end)

			local eq: any = nil
			local eqOk, eqInst = pcall(function()
				local inst = Instance.new("AudioEqualizer")
				inst.Name = "FoleyEq_" .. tostring(i)
				inst.Parent = anchor
				return inst
			end)
			local tailWire: Wire
			if eqOk and eqInst then
				eq = eqInst
				local w1 = Instance.new("Wire")
				w1.SourceInstance = ap
				w1.TargetInstance = eq
				w1.Parent = anchor
				local w2 = Instance.new("Wire")
				w2.SourceInstance = eq
				w2.TargetInstance = ae
				w2.Parent = anchor
				tailWire = w2
			else
				local w = Instance.new("Wire")
				w.SourceInstance = ap
				w.TargetInstance = ae
				w.Parent = anchor
				tailWire = w
			end
			return { anchor = anchor, player = ap, emitter = ae, wire = tailWire, eq = eq }
		end)
		if ok and slot then table.insert(slotPool, slot) end
	end
end

local function resolveToneEq(profileName: string?): ToneEq
	if profileName and TONE_PROFILES[profileName] then return TONE_PROFILES[profileName] end
	local catalog = getAudioCatalog()
	if catalog and type(catalog.getToneProfileEq) == "function" then
		local ok, eq = pcall(catalog.getToneProfileEq, profileName)
		if ok and type(eq) == "table" then return eq end
	end
	return TONE_PROFILES.Neutral
end

local function resolveAssetAndRegion(cueId: string?, fallbackId: string): (string, number?, number?)
	local catalog = getAudioCatalog()
	if cueId and catalog and type(catalog.resolveCuePlayback) == "function" then
		local ok, assetId, sStart, sEnd = pcall(catalog.resolveCuePlayback, cueId, fallbackId, getGeneratedAudio())
		if ok and type(assetId) == "string" and assetId ~= "" then return assetId, sStart, sEnd end
	end
	return fallbackId, nil, nil
end

local function isOccludedFromCamera(worldPos: Vector3?): boolean
	if not worldPos then return false end
	local cam = Workspace.CurrentCamera
	if not cam then return false end
	local delta = worldPos - cam.CFrame.Position
	if delta.Magnitude < 8 then return false end
	local occ = false
	pcall(function()
		local rp = RaycastParams.new()
		rp.FilterType = Enum.RaycastFilterType.Exclude
		rp.FilterDescendantsInstances = if sfxFolder then { sfxFolder } else {}
		rp.IgnoreWater = true
		local hit = Workspace:Raycast(cam.CFrame.Position, delta, rp)
		if hit and hit.Instance and hit.Instance.CanCollide and hit.Instance.Transparency < 0.5 then occ = true end
	end)
	return occ
end

function SpatialAudioPool.setIndoorReverbActive(active: boolean)
	indoorReverbActive = active == true
	local rev = ensureIndoorReverbBus()
	if rev then pcall(function() rev.WetLevel = if indoorReverbActive then -6 else -80 end) end
end

function SpatialAudioPool.setSquadOccluded(squadId: string, occluded: boolean)
	local bus = ensureSquadBus(squadId)
	bus.occluded = occluded == true
	bus.cutoffHz = if bus.occluded then OCCLUDED_HZ else CLEAR_HZ
	if bus.filter then pcall(function() bus.filter.Frequency = bus.cutoffHz end) end
end

local function cancelAudioPlayer(ap: AudioPlayer)
	local ok = pcall(function()
		local apAny = ap :: any
		local cancelFn: ((any) -> ())? = if type(apAny.Cancel) == "function" then apAny.Cancel else nil
		if cancelFn then
			cancelFn(apAny)
		else
			ap:Stop()
		end
	end)
	if not ok then pcall(function() ap:Stop() end) end
end

local function getSlotWorldCFrame(slot: AudioSlot): CFrame
	local ok, cf = pcall(function(): CFrame
		local emAny = slot.emitter :: any
		local getWorldFn: ((any) -> any)? = if type(emAny.GetWorldCFrame) == "function" then emAny.GetWorldCFrame else nil
		if getWorldFn then
			local res = getWorldFn(emAny)
			if typeof(res) == "CFrame" then return res end
		end
		return slot.anchor.CFrame
	end)
	if ok and typeof(cf) == "CFrame" then return cf end
	return slot.anchor.CFrame
end
SpatialAudioPool.getSlotWorldCFrame = getSlotWorldCFrame

local function triggerLayer(layer: SfxLayer, fallbackId: string, worldPos: Vector3?, jitterArg: number?, toneArg: string?, squadId: string?)
	if #slotPool == 0 then buildSlots() end
	if #slotPool == 0 then return end
	local slot = slotPool[slotCursor]
	slotCursor = (slotCursor % #slotPool) + 1
	local ap = slot.player
	local desiredId, rStart, rEnd = resolveAssetAndRegion(layer.cueId, layer.soundId or fallbackId)
	local eqOff = resolveToneEq(toneArg or layer.toneProfile)
	local bus = ensureSquadBus(squadId or "default")
	local occ = bus.occluded or isOccludedFromCamera(worldPos)
	local targetHz = if occ then OCCLUDED_HZ else CLEAR_HZ
	if bus.filter and math.abs(bus.cutoffHz - targetHz) > 1 then
		bus.cutoffHz = targetHz
		pcall(function() bus.filter.Frequency = targetHz end)
	end
	ensureCameraAudioListener()
	pcall(function()
		local cam = Workspace.CurrentCamera
		slot.anchor.Position = worldPos or (if cam then cam.CFrame.Position else Vector3.zero)
		cancelAudioPlayer(ap)
		local apAny: any = ap
		if apAny.AssetId ~= desiredId then apAny.AssetId = desiredId end
		if rStart ~= nil and rEnd ~= nil and rEnd > rStart then
			local rsNum: number = rStart
			local reNum: number = rEnd
			if NumberRange and type(NumberRange.new) == "function" then pcall(function() apAny.PlaybackRegion = NumberRange.new(rsNum, reNum) end) end
			ap.TimePosition = rsNum
		else
			ap.TimePosition = 0
		end
		if slot.eq then
			slot.eq.LowGain = math.clamp(layer.lowGain + eqOff.lowGain, -24, 10)
			slot.eq.MidGain = math.clamp(layer.midGain + eqOff.midGain + (if occ then -4 else 0), -24, 10)
			slot.eq.HighGain = math.clamp(layer.highGain + eqOff.highGain + (if occ then -10 else 0), -24, 10)
		end
		ap.Volume = layer.volume
		local jitter = if jitterArg and jitterArg > 0 then jitterArg else DEFAULT_JITTER
		local speed = layer.pitchMin + math.random() * (layer.pitchMax - layer.pitchMin) + (math.random() * 2 - 1) * jitter
		ap.PlaybackSpeed = math.max(0.25, speed)
		ap:Play()
	end)
end

function SpatialAudioPool.playFoley(key: string, worldPos: Vector3?, toneOverride: string?, squadId: string?)
	if fastMode then return end
	if not sfxFolder then ensureFolder() end
	if #slotPool == 0 then buildSlots() end
	local recipe = SFX_RECIPES[key]
	if recipe then
		local fb = SFX_IDS[key] or SFX_IDS.SlashWhoosh
		local meta = RECIPE_META[key]
		local jit = if meta then meta.rapidJitter else DEFAULT_JITTER
		local tone = toneOverride or (if meta then meta.toneProfile else "Neutral")
		for _, layer in ipairs(recipe) do
			if layer.delaySec > 0 then
				task.delay(layer.delaySec, function()
					if not fastMode then triggerLayer(layer, fb, worldPos, jit, tone, squadId) end
				end)
			else
				triggerLayer(layer, fb, worldPos, jit, tone, squadId)
			end
		end
		return
	end
	local catalog = getAudioCatalog()
	local getCueFn: ((string) -> any)? = if catalog and type(catalog.getCue) == "function" then catalog.getCue else nil
	if getCueFn then
		local def = getCueFn(key)
		if def and type(def.layers) == "table" then
			local jit = tonumber(def.rapidJitter) or DEFAULT_JITTER
			local tone = toneOverride or (if type(def.toneProfile) == "string" then def.toneProfile else "Neutral")
			for _, rawCl in ipairs(def.layers) do
				local cl = rawCl :: { [string]: any }
				local assetId = tostring(cl.assetId or "")
				local mapped: SfxLayer = {
					volume = tonumber(cl.volume) or 0.2,
					pitchMin = tonumber(cl.pitchMin) or 1.0,
					pitchMax = tonumber(cl.pitchMax) or 1.0,
					delaySec = tonumber(cl.delaySec) or 0,
					lowGain = tonumber(cl.lowGain) or 0,
					midGain = tonumber(cl.midGain) or 0,
					highGain = tonumber(cl.highGain) or 0,
					soundId = assetId,
					rapidJitter = jit,
					toneProfile = tone,
					cueId = key,
				}
				if mapped.delaySec > 0 then
					task.delay(mapped.delaySec, function()
						if not fastMode then triggerLayer(mapped, assetId, worldPos, jit, tone, squadId) end
					end)
				else
					triggerLayer(mapped, assetId, worldPos, jit, tone, squadId)
				end
			end
		end
	end
end
SpatialAudioPool.playCue = SpatialAudioPool.playFoley

function SpatialAudioPool.setFastMode(enabled: boolean) fastMode = enabled == true end
function SpatialAudioPool.setHapticStrength(strength: number)
	local n = tonumber(strength)
	if not n or n ~= n then
		hapticStrength = 1.0
		return
	end
	hapticStrength = math.clamp(if n > 1.0 then n / 100 else n, 0, 1)
end
function SpatialAudioPool.getHapticStrength(): number return hapticStrength end

function SpatialAudioPool.playHaptic(kind: "LightHit" | "HeavyImpact" | "Parry" | "PowerBomb" | "UIClick")
	if fastMode or hapticStrength <= 0.01 then return end
	pcall(function()
		local eff = Instance.new("HapticEffect")
		eff.Name = "TarosHaptic_" .. kind
		if kind == "HeavyImpact" or kind == "PowerBomb" then
			eff.Type = Enum.HapticEffectType.GameplayExplosion
			eff.Radius = math.max(1, math.floor(18 * hapticStrength + 0.5))
		elseif kind == "UIClick" then
			eff.Type = Enum.HapticEffectType.UIClick
		elseif kind == "Parry" then
			eff.Type = Enum.HapticEffectType.Custom
			eff:SetWaveformKeys({
				FloatCurveKey.new(0.0, 0.9 * hapticStrength, Enum.KeyInterpolationMode.Linear),
				FloatCurveKey.new(0.05, 0.25 * hapticStrength, Enum.KeyInterpolationMode.Linear),
				FloatCurveKey.new(0.10, 0.85 * hapticStrength, Enum.KeyInterpolationMode.Linear),
				FloatCurveKey.new(0.18, 0.0, Enum.KeyInterpolationMode.Linear),
			})
		else
			eff.Type = Enum.HapticEffectType.GameplayCollision
		end
		eff.Parent = SoundService
		eff:Play()
		task.delay(0.35, function()
			if eff and eff.Parent then eff:Destroy() end
		end)
	end)
end

function SpatialAudioPool.getPoolStats(): PoolStats
	local n = 0
	for _ in pairs(squadBuses) do
		n += 1
	end
	return {
		slotCount = #slotPool,
		cursor = slotCursor,
		hasIndoorReverbBus = sharedIndoorReverb ~= nil,
		indoorReverbActive = indoorReverbActive,
		squadBusCount = n,
		hasGeneratedAudio = generatedAudioRef ~= nil,
		activeHapticStrength = hapticStrength,
	}
end

function SpatialAudioPool.init()
	if initialized then return end
	initialized = true
	ensureFolder()
	ensureIndoorReverbBus()
	buildSlots()
	ensureCameraAudioListener()
end

function SpatialAudioPool.destroy()
	for _, slot in ipairs(slotPool) do
		cancelAudioPlayer(slot.player)
	end
	table.clear(slotPool)
	table.clear(squadBuses)
	sharedIndoorReverb = nil
	local folder = sfxFolder
	if folder then
		pcall(function() folder:Destroy() end)
		sfxFolder = nil
	end
	initialized = false
end

SpatialAudioPool.init()
return SpatialAudioPool
