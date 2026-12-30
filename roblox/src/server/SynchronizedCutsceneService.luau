--!strict
-- 3-Phase Synchronized Grab & Boss Cutscene Protocol (Server-Authoritative).
-- P1: LagComp 200ms rewind, reject Safe-Zone/Y<SEA+2/Sparring 3rd-party, vault Herb Pods, CutsceneToolLock=true.
-- P2: Anchored CutsceneStagePart (no victim SetNetworkOwner), WasCanCollideEnabledBeforeWeld, DR 0.85 PvP / 1.00 PvE.
-- P3: Died/AncestryChanged/PlayerRemoving/delay(dur+0.15) unanchor before knockback + commit AbilityCooldownService.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local IslandCoordinateAtlas = require(Shared:WaitForChild("IslandCoordinateAtlas"))

export type CutsceneMode = "pvp_grab" | "pve_boss_intro"
export type GrabOpts = {
	skillUid: string?,
	effectiveCd: number?,
	durationSec: number?,
	maxReachStuds: number?,
	latencySec: number?,
	knockbackVelocity: Vector3?,
	stageCFrame: CFrame?,
	curveControlPoints: { Vector3 }?,
	inSafeZoneFn: ((player: any) -> boolean)?,
	sparringMatchIdFn: ((player: any) -> string?)?,
	vaultHerbPodFn: ((player: any) -> ())?,
}
export type BossTransitionOpts = { bossId: string?, bossName: string?, durationSec: number?, skippable: boolean?, stageCFrame: CFrame?, curveControlPoints: { Vector3 }? }
type ParticipantState = { player: any, userId: number, role: "attacker" | "victim" | "viewer", character: any?, hrp: any?, humanoid: any?, wasCanCollide: boolean, wasAnchored: boolean, weld: any?, conns: { any } }
export type ActiveCutscene = {
	id: string,
	mode: CutsceneMode,
	startedAt: number,
	durationSec: number,
	externalDr: number,
	skippable: boolean,
	attackerUserId: number?,
	skillUid: string?,
	effectiveCd: number,
	knockbackVelocity: Vector3?,
	stagePart: any?,
	participants: { [number]: ParticipantState },
	released: boolean,
}
export type Deps = {
	players: any?,
	workspace: any?,
	remotes: any?,
	lagCompService: any?,
	abilityCooldownService: any?,
	sparringService: any?,
	herbPodService: any?,
	islands: any?,
	clockFn: (() -> number)?,
	delayFn: ((sec: number, fn: () -> ()) -> any)?,
}

local SynchronizedCutsceneService = {}
SynchronizedCutsceneService.PVP_EXTERNAL_DR, SynchronizedCutsceneService.PVE_BOSS_EXTERNAL_DR = 0.85, 1.00
SynchronizedCutsceneService.MIN_FLOOR_MARGIN_Y, SynchronizedCutsceneService.FAILSAFE_GRACE_SEC = 2.0, 0.15
SynchronizedCutsceneService.DEFAULT_GRAB_DURATION_SEC, SynchronizedCutsceneService.DEFAULT_BOSS_INTRO_SEC = 1.35, 3.20
SynchronizedCutsceneService.MAX_GRAB_REACH_STUDS, SynchronizedCutsceneService.MAX_LAG_COMP_REWIND_SEC = 20.0, 0.20

local initialized = false
local depsPlayers: any, depsWorkspace: any, depsRemotes: any, depsLagComp: any = Players, Workspace, nil, nil
local depsCooldown: any, depsSparring: any, depsHerbPod: any, depsIslands: any = nil, nil, nil, nil
local clockFn: () -> number = os.clock
local delayFn: (number, () -> ()) -> any = function(sec: number, fn: () -> ()) return task.delay(sec, fn) end
local seq = 0
local activeCutscenes: { [string]: ActiveCutscene } = {}
local userToCutsceneId: { [number]: string } = {}
local playerRemovingConn: any, actionRemoteConn: any = nil, nil

local function safeRequireChild(parent: Instance?, childName: string): any
	local mod = if parent then parent:FindFirstChild(childName) else nil
	if not mod then return nil end
	local ok, loaded = pcall(require, mod)
	return if ok then loaded else nil
end

local function resolveDefaultDeps()
	local srv = if script and script.Parent then script.Parent else nil
	if not depsRemotes then depsRemotes = safeRequireChild(Shared, "Remotes") end
	if not depsIslands then depsIslands = safeRequireChild(Shared, "Islands") end
	if not depsLagComp then depsLagComp = safeRequireChild(srv, "LagCompService") end
	if not depsCooldown then depsCooldown = safeRequireChild(srv, "AbilityCooldownService") end
	if not depsSparring then depsSparring = safeRequireChild(srv, "SparringAndPresetsService") end
	if not depsHerbPod then depsHerbPod = safeRequireChild(srv, "HerbPodAndAwakeningService") end
end

local function setAttrSafe(inst: any, key: string, val: any)
	if inst and type(inst.SetAttribute) == "function" then
		local o: any = inst
		pcall(function() o:SetAttribute(key, val) end)
	end
end

local function getAttrSafe(inst: any, key: string): any
	if inst and type(inst.GetAttribute) == "function" then
		local o: any = inst
		local ok, v = pcall(function() return o:GetAttribute(key) end)
		if ok then return v end
	end
	return nil
end

local function setPairAttrs(plr: any, ch: any?, attrs: { [string]: any })
	for k, v in pairs(attrs) do
		setAttrSafe(plr, k, v)
		if ch then setAttrSafe(ch, k, v) end
	end
end

local function getCharParts(player: any): (any?, any?, any?)
	local char = if player then player.Character else nil
	if not char then return nil, nil, nil end
	local hrp = if type(char.FindFirstChild) == "function" then char:FindFirstChild("HumanoidRootPart") else nil
	local hum = if type(char.FindFirstChildOfClass) == "function" then char:FindFirstChildOfClass("Humanoid") elseif type(char.FindFirstChild) == "function" then char:FindFirstChild("Humanoid") else nil
	return char, hrp, hum
end

local function isInSafeZone(player: any, pos: Vector3?, overrideFn: ((any) -> boolean)?): boolean
	if overrideFn ~= nil then
		local ok, res = pcall(overrideFn, player)
		if ok and res == true then return true end
	end
	if getAttrSafe(player, "InSafeZone") == true then return true end
	if player and player.Character and getAttrSafe(player.Character, "InSafeZone") == true then return true end
	local islMod: any = depsIslands
	if pos and islMod then
		if type(islMod.isPointInSafeZone) == "function" then
			local ok, res = pcall(islMod.isPointInSafeZone, pos)
			if ok and res == true then return true end
		elseif type(islMod.LIST) == "table" then
			for _, islRaw in ipairs(islMod.LIST) do
				local isl: any = islRaw
				if isl and isl.isSafeZone == true and typeof(isl.center) == "Vector3" and (pos - isl.center).Magnitude <= (tonumber(isl.safeRadius) or tonumber(isl.radius) or 120) then return true end
			end
		end
	end
	return false
end

local function getSparringMatchId(player: any, overrideFn: ((any) -> string?)?): string?
	if overrideFn ~= nil then
		local ok, id = pcall(overrideFn, player)
		if ok and type(id) == "string" and id ~= "" then return id :: string end
	end
	local attrId = getAttrSafe(player, "SparringMatchId")
	if type(attrId) == "string" and attrId ~= "" then return attrId :: string end
	local spar: any = depsSparring
	if spar and type(spar.getPlayerMatchId) == "function" then
		local ok, id = pcall(spar.getPlayerMatchId, player.UserId)
		if ok and type(id) == "string" and id ~= "" then return id :: string end
	end
	return nil
end

local function autoVaultHerbPod(player: any, overrideFn: ((any) -> ())?)
	if overrideFn ~= nil then pcall(overrideFn, player) end
	if depsHerbPod and type(depsHerbPod.vaultHeldPod) == "function" then pcall(depsHerbPod.vaultHeldPod, player) end
	local ch = if player then player.Character else nil
	if getAttrSafe(player, "HoldingHerbPod") == true or (ch and getAttrSafe(ch, "HoldingHerbPod") == true) then setPairAttrs(player, ch, { HoldingHerbPod = false, HeldHerbPodId = "" }) end
end

local function resolveUserId(p: any): number?
	if type(p) == "number" then return p end
	return if p ~= nil and type(p.UserId) == "number" then p.UserId else nil
end

local function getMinCutsceneY(): number return (if type(IslandCoordinateAtlas.SEA_LEVEL_Y) == "number" then IslandCoordinateAtlas.SEA_LEVEL_Y else 0) + SynchronizedCutsceneService.MIN_FLOOR_MARGIN_Y end

local function clampStageCf(rawCf: CFrame): CFrame
	local minY = getMinCutsceneY()
	return if rawCf.Position.Y < minY then CFrame.new(rawCf.Position.X, minY, rawCf.Position.Z) else rawCf
end

local function broadcastCutsceneSync(participants: { [number]: ParticipantState }, payload: { [string]: any })
	if not depsRemotes or type(depsRemotes.getEvent) ~= "function" then return end
	local ok, ev = pcall(depsRemotes.getEvent, "CutsceneSync")
	if not ok or not ev then return end
	for _, ps in pairs(participants) do
		if ps.player then pcall(function() ev:FireClient(ps.player, payload) end) end
	end
end

local function commitCooldown(attacker: any?, skillUid: string?, effectiveCd: number)
	if not attacker or not skillUid or skillUid == "" or not depsCooldown then return end
	if type(depsCooldown.commitPostUseCooldown) == "function" then
		pcall(depsCooldown.commitPostUseCooldown, attacker, skillUid, effectiveCd)
	elseif type(depsCooldown.commitPostUse) == "function" then
		pcall(depsCooldown.commitPostUse, attacker, skillUid, effectiveCd)
	end
end

local function defaultCurve(cf: CFrame, mode: CutsceneMode): { Vector3 }
	local o = cf.Position
	if mode == "pve_boss_intro" then return { o + Vector3.new(24, 14, 24), o + Vector3.new(12, 9, -18), o + Vector3.new(-14, 6, -12), o + Vector3.new(-8, 5, 16) } end
	return { o + Vector3.new(14, 7, 14), o + Vector3.new(6, 5, -10), o + Vector3.new(-10, 6, -6), o + Vector3.new(-8, 4, 10) }
end

local function createStagePart(stageCf: CFrame): any?
	local ok, part = pcall(function()
		local p = Instance.new("Part")
		p.Name = "CutsceneStagePart"
		p.Size = Vector3.new(2, 1, 2)
		p.CFrame = stageCf
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.Transparency = 1
		p.Parent = depsWorkspace
		return p
	end)
	return if ok then part else nil
end

local function releaseCutsceneInternal(cutsceneId: string, reason: string): boolean
	local cs = activeCutscenes[cutsceneId]
	if not cs or cs.released then return false end
	cs.released = true
	activeCutscenes[cutsceneId] = nil

	local attackerPlayer: any? = nil
	-- Phase 3 step A: unanchor, destroy welds & restore CanCollide BEFORE knockback
	for uid, ps in pairs(cs.participants) do
		for i = #ps.conns, 1, -1 do
			local c: any = ps.conns[i]
			ps.conns[i] = nil
			local discFn: any = if c then c.Disconnect else nil
			if type(discFn) == "function" then pcall(discFn, c) end
		end
		if userToCutsceneId[uid] == cutsceneId then userToCutsceneId[uid] = nil end
		if ps.role == "attacker" then attackerPlayer = ps.player end
		if ps.weld then
			pcall(function() ps.weld:Destroy() end)
			ps.weld = nil
		end
		if ps.hrp then
			pcall(function()
				ps.hrp.Anchored = ps.wasAnchored
				ps.hrp.CanCollide = ps.wasCanCollide
			end)
			setAttrSafe(ps.hrp, "WasCanCollideEnabledBeforeWeld", nil)
		end
		setPairAttrs(ps.player, ps.character, { CutsceneToolLock = false, InCutscene = false, CutsceneExternalDR = 0, CutsceneShieldActive = false })
	end
	if cs.stagePart then
		pcall(function() cs.stagePart:Destroy() end)
		cs.stagePart = nil
	end
	-- Phase 3 step B: post-grab knockback AFTER unanchoring & weld teardown
	if cs.knockbackVelocity ~= nil then
		local kb = cs.knockbackVelocity
		for _, ps in pairs(cs.participants) do
			if ps.role == "victim" and ps.hrp then pcall(function() ps.hrp.AssemblyLinearVelocity = kb end) end
		end
	end
	-- Phase 3 step C: commit post-use cooldown
	commitCooldown(attackerPlayer, cs.skillUid, cs.effectiveCd)
	broadcastCutsceneSync(cs.participants, { kind = "End", cutsceneId = cs.id, mode = cs.mode, reason = reason })
	return true
end

local function attachCleanupHooks(cs: ActiveCutscene, ps: ParticipantState)
	local hum: any = ps.humanoid
	local diedSig: any = if hum then hum.Died else nil
	local diedConnFn: any = if diedSig then diedSig.Connect else nil
	if type(diedConnFn) == "function" then
		local okD, connD = pcall(diedConnFn, diedSig, function() releaseCutsceneInternal(cs.id, "HUMANOID_DIED") end)
		if okD and connD then table.insert(ps.conns, connD) end
	end
	local ch: any = ps.character
	local ancSig: any = if ch then ch.AncestryChanged else nil
	local ancConnFn: any = if ancSig then ancSig.Connect else nil
	if type(ancConnFn) == "function" then
		local okA, connA = pcall(ancConnFn, ancSig, function(_c: any, parent: any)
			if parent == nil then releaseCutsceneInternal(cs.id, "CHARACTER_ANCESTRY_CHANGED") end
		end)
		if okA and connA then table.insert(ps.conns, connA) end
	end
end

function SynchronizedCutsceneService.validateGrabEligibility(attacker: any, victim: any, opts: GrabOpts?): (boolean, string?)
	if not attacker or not victim then return false, "MISSING_PARTICIPANT" end
	if attacker == victim or attacker.UserId == victim.UserId then return false, "SELF_GRAB" end
	if userToCutsceneId[attacker.UserId] ~= nil then return false, "ATTACKER_BUSY" end
	if userToCutsceneId[victim.UserId] ~= nil then return false, "VICTIM_BUSY" end
	local _aChar, aHrp, aHum = getCharParts(attacker)
	local _vChar, vHrp, vHum = getCharParts(victim)
	if not aHrp or not vHrp then return false, "MISSING_HRP" end
	if aHum and (tonumber(aHum.Health) or 0) <= 0 then return false, "ATTACKER_DEAD" end
	if vHum and (tonumber(vHum.Health) or 0) <= 0 then return false, "VICTIM_DEAD" end
	local aPos: Vector3, liveVPos: Vector3 = aHrp.Position, vHrp.Position
	local vPos: Vector3 = liveVPos
	local lat = if opts and type(opts.latencySec) == "number" then math.clamp(opts.latencySec, 0, SynchronizedCutsceneService.MAX_LAG_COMP_REWIND_SEC) else SynchronizedCutsceneService.MAX_LAG_COMP_REWIND_SEC
	if depsLagComp and type(depsLagComp.getRewoundPosition) == "function" then
		local okRew, rewPos = pcall(depsLagComp.getRewoundPosition, victim, lat)
		if okRew and typeof(rewPos) == "Vector3" then vPos = rewPos end
	end
	local reach = if opts and type(opts.maxReachStuds) == "number" then opts.maxReachStuds else SynchronizedCutsceneService.MAX_GRAB_REACH_STUDS
	if (aPos - vPos).Magnitude > reach then return false, "OUT_OF_RANGE" end
	local minY = getMinCutsceneY()
	if aPos.Y < minY or liveVPos.Y < minY or vPos.Y < minY then return false, "BELOW_SEA_LEVEL_FLOOR" end
	local safeFn = if opts then opts.inSafeZoneFn else nil
	if isInSafeZone(attacker, aPos, safeFn) or isInSafeZone(victim, vPos, safeFn) then return false, "SAFE_ZONE_REJECTED" end
	local sparFn = if opts then opts.sparringMatchIdFn else nil
	if getSparringMatchId(attacker, sparFn) ~= getSparringMatchId(victim, sparFn) then return false, "SPARRING_BOUNDARY_REJECTED" end
	return true, nil
end

function SynchronizedCutsceneService.startGrabCutscene(attacker: any, victim: any, opts: GrabOpts?): (boolean, string)
	local ok, err = SynchronizedCutsceneService.validateGrabEligibility(attacker, victim, opts)
	if not ok then return false, tostring(err) end
	local vaultFn = if opts then opts.vaultHerbPodFn else nil
	autoVaultHerbPod(attacker, vaultFn)
	autoVaultHerbPod(victim, vaultFn)
	local aChar, aHrp, aHum = getCharParts(attacker)
	local vChar, vHrp, vHum = getCharParts(victim)
	-- Phase 1: lock tools BEFORE creating any stage/weld constraints
	setPairAttrs(attacker, aChar, { CutsceneToolLock = true })
	setPairAttrs(victim, vChar, { CutsceneToolLock = true })
	-- Phase 2: server-owned anchored CutsceneStagePart (never raw victim SetNetworkOwner to attacker)
	seq += 1
	local cutsceneId = string.format("cs_grab_%d", seq)
	local dur = if opts and type(opts.durationSec) == "number" and opts.durationSec > 0 then opts.durationSec else SynchronizedCutsceneService.DEFAULT_GRAB_DURATION_SEC
	local stageCf = clampStageCf(if opts and typeof(opts.stageCFrame) == "CFrame" then opts.stageCFrame else CFrame.new((aHrp.Position + vHrp.Position) * 0.5))
	local stagePart = createStagePart(stageCf)
	local dr = SynchronizedCutsceneService.PVP_EXTERNAL_DR
	local participants: { [number]: ParticipantState } = {}
	local function addParticipant(plr: any, role: "attacker" | "victim", ch: any?, hrp: any?, hum: any?)
		local wasCC, wasAnch = if hrp then hrp.CanCollide == true else true, if hrp then hrp.Anchored == true else false
		if hrp then
			setAttrSafe(hrp, "WasCanCollideEnabledBeforeWeld", true)
			pcall(function() hrp.CanCollide = false end)
		end
		setPairAttrs(plr, ch, { InCutscene = true, CutsceneExternalDR = dr, CutsceneShieldActive = true })
		local weld: any? = nil
		if stagePart and hrp then
			local okW, w = pcall(function()
				local wc = Instance.new("WeldConstraint")
				wc.Name = "CutsceneStageWeld"
				wc.Part0, wc.Part1, wc.Parent = stagePart, hrp, stagePart
				return wc
			end)
			if okW then weld = w end
		end
		participants[plr.UserId] = { player = plr, userId = plr.UserId, role = role, character = ch, hrp = hrp, humanoid = hum, wasCanCollide = wasCC, wasAnchored = wasAnch, weld = weld, conns = {} }
		userToCutsceneId[plr.UserId] = cutsceneId
	end
	addParticipant(attacker, "attacker", aChar, aHrp, aHum)
	addParticipant(victim, "victim", vChar, vHrp, vHum)
	local cs: ActiveCutscene = {
		id = cutsceneId,
		mode = "pvp_grab",
		startedAt = clockFn(),
		durationSec = dur,
		externalDr = dr,
		skippable = false,
		attackerUserId = attacker.UserId,
		skillUid = if opts then opts.skillUid else nil,
		effectiveCd = if opts and type(opts.effectiveCd) == "number" then opts.effectiveCd else 0,
		knockbackVelocity = if opts then opts.knockbackVelocity else Vector3.new(0, 14, -24),
		stagePart = stagePart,
		participants = participants,
		released = false,
	}
	activeCutscenes[cutsceneId] = cs
	for _, ps in pairs(participants) do
		attachCleanupHooks(cs, ps)
	end
	broadcastCutsceneSync(participants, {
		kind = "Start",
		cutsceneId = cutsceneId,
		mode = cs.mode,
		durationSec = dur,
		stageCFrame = stageCf,
		curveControlPoints = if opts and opts.curveControlPoints then opts.curveControlPoints else defaultCurve(stageCf, cs.mode),
		skippable = false,
		shieldDr = dr,
		attackerUserId = attacker.UserId,
		victimUserId = victim.UserId,
	})
	delayFn(dur + SynchronizedCutsceneService.FAILSAFE_GRACE_SEC, function() releaseCutsceneInternal(cutsceneId, "FAILSAFE_TIMEOUT") end)
	return true, cutsceneId
end

function SynchronizedCutsceneService.startBossTransition(bossModel: any, playersInArena: { any }, opts: BossTransitionOpts?): (boolean, string)
	if type(playersInArena) ~= "table" or #playersInArena == 0 then return false, "NO_PLAYERS" end
	local valid: { any } = {}
	for _, plr in ipairs(playersInArena) do
		if plr and type(plr.UserId) == "number" and userToCutsceneId[plr.UserId] == nil then table.insert(valid, plr) end
	end
	if #valid == 0 then return false, "ALL_BUSY" end
	seq += 1
	local cutsceneId = string.format("cs_boss_%d", seq)
	local dur = if opts and type(opts.durationSec) == "number" and opts.durationSec > 0 then opts.durationSec else SynchronizedCutsceneService.DEFAULT_BOSS_INTRO_SEC
	local skippable = (#valid == 1) and (if opts and opts.skippable ~= nil then opts.skippable else true)
	local origin = Vector3.new(0, getMinCutsceneY() + 2, 0)
	local bm: any = bossModel
	local pivotFn: any = if bm then bm.GetPivot else nil
	if type(pivotFn) == "function" then
		local okPiv, piv = pcall(pivotFn, bm)
		if okPiv and typeof(piv) == "CFrame" then origin = piv.Position end
	elseif bm and bm.PrimaryPart then
		origin = bm.PrimaryPart.Position
	end
	local stageCf = clampStageCf(if opts and typeof(opts.stageCFrame) == "CFrame" then opts.stageCFrame else CFrame.new(origin))
	local stagePart = createStagePart(stageCf)
	local dr = SynchronizedCutsceneService.PVE_BOSS_EXTERNAL_DR
	local participants: { [number]: ParticipantState } = {}
	for _, plr in ipairs(valid) do
		autoVaultHerbPod(plr, nil)
		local ch, hrp, hum = getCharParts(plr)
		setPairAttrs(plr, ch, { CutsceneToolLock = true, InCutscene = true, CutsceneExternalDR = dr, CutsceneShieldActive = true })
		if hrp then setAttrSafe(hrp, "WasCanCollideEnabledBeforeWeld", true) end
		participants[plr.UserId] = {
			player = plr,
			userId = plr.UserId,
			role = "viewer",
			character = ch,
			hrp = hrp,
			humanoid = hum,
			wasCanCollide = if hrp then hrp.CanCollide == true else true,
			wasAnchored = if hrp then hrp.Anchored == true else false,
			weld = nil,
			conns = {},
		}
		userToCutsceneId[plr.UserId] = cutsceneId
	end
	local cs: ActiveCutscene = {
		id = cutsceneId,
		mode = "pve_boss_intro",
		startedAt = clockFn(),
		durationSec = dur,
		externalDr = dr,
		skippable = skippable,
		attackerUserId = nil,
		skillUid = nil,
		effectiveCd = 0,
		knockbackVelocity = nil,
		stagePart = stagePart,
		participants = participants,
		released = false,
	}
	activeCutscenes[cutsceneId] = cs
	for _, ps in pairs(participants) do
		attachCleanupHooks(cs, ps)
	end
	broadcastCutsceneSync(participants, {
		kind = "Start",
		cutsceneId = cutsceneId,
		mode = cs.mode,
		bossId = if opts then opts.bossId else nil,
		bossName = if opts then opts.bossName else nil,
		durationSec = dur,
		stageCFrame = stageCf,
		curveControlPoints = if opts and opts.curveControlPoints then opts.curveControlPoints else defaultCurve(stageCf, cs.mode),
		skippable = skippable,
		shieldDr = dr,
	})
	delayFn(dur + SynchronizedCutsceneService.FAILSAFE_GRACE_SEC, function() releaseCutsceneInternal(cutsceneId, "FAILSAFE_TIMEOUT") end)
	return true, cutsceneId
end

function SynchronizedCutsceneService.skipSoloBossIntro(player: any, cutsceneId: string?): boolean
	local uid = resolveUserId(player)
	local activeId = if uid then userToCutsceneId[uid] else nil
	if not activeId or (cutsceneId ~= nil and cutsceneId ~= activeId) then return false end
	local cs = activeCutscenes[activeId]
	if not cs or cs.mode ~= "pve_boss_intro" or not cs.skippable then return false end
	return releaseCutsceneInternal(activeId, "SOLO_SKIP")
end

function SynchronizedCutsceneService.isPlayerInCutscene(p: any): boolean
	local uid = resolveUserId(p)
	return uid ~= nil and userToCutsceneId[uid] ~= nil
end

function SynchronizedCutsceneService.getExternalDr(p: any): number
	local uid = resolveUserId(p)
	local id = if uid then userToCutsceneId[uid] else nil
	local cs = if id then activeCutscenes[id] else nil
	return if cs then cs.externalDr else 0
end

function SynchronizedCutsceneService.getActiveCutscene(p: any): ActiveCutscene?
	local uid = resolveUserId(p)
	local id = if uid then userToCutsceneId[uid] else nil
	return if id then activeCutscenes[id] else nil
end

function SynchronizedCutsceneService.forceRelease(p: any, reason: string?): boolean
	local uid = resolveUserId(p)
	local id = if uid then userToCutsceneId[uid] else nil
	return if id then releaseCutsceneInternal(id, reason or "FORCE_RELEASE") else false
end

function SynchronizedCutsceneService.cleanupPlayer(p: any) SynchronizedCutsceneService.forceRelease(p, "PLAYER_REMOVING") end

local function handleRemoteAction(player: any, payload: any)
	if player and type(payload) == "table" and payload.action == "Skip" then SynchronizedCutsceneService.skipSoloBossIntro(player, if type(payload.cutsceneId) == "string" then payload.cutsceneId else nil) end
end

function SynchronizedCutsceneService.init(deps: Deps?)
	if deps then
		depsPlayers = deps.players or depsPlayers
		depsWorkspace = deps.workspace or depsWorkspace
		depsRemotes = deps.remotes or depsRemotes
		depsLagComp = deps.lagCompService or depsLagComp
		depsCooldown = deps.abilityCooldownService or depsCooldown
		depsSparring = deps.sparringService or depsSparring
		depsHerbPod = deps.herbPodService or depsHerbPod
		depsIslands = deps.islands or depsIslands
		clockFn = deps.clockFn or clockFn
		delayFn = deps.delayFn or delayFn
	end
	resolveDefaultDeps()
	if not initialized then
		initialized = true
		local plrs: any = depsPlayers
		local prem: any = if plrs then plrs.PlayerRemoving else nil
		local pconn: any = if prem then prem.Connect else nil
		if type(pconn) == "function" then
			local okP, connP = pcall(pconn, prem, function(leaving: any) SynchronizedCutsceneService.cleanupPlayer(leaving) end)
			if okP then playerRemovingConn = connP end
		end
		local rem: any = depsRemotes
		local getEv: any = if rem then rem.getEvent else nil
		if type(getEv) == "function" then
			local ok, ev = pcall(getEv, "CutsceneSync")
			local sig: any = if ok and ev then ev.OnServerEvent else nil
			local sconn: any = if sig then sig.Connect else nil
			if type(sconn) == "function" then
				local okS, connS = pcall(sconn, sig, handleRemoteAction)
				if okS then actionRemoteConn = connS end
			end
		end
	end
	local _ = playerRemovingConn
	local _ = actionRemoteConn
end

return SynchronizedCutsceneService
