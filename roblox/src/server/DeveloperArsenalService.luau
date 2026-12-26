--!strict
-- Zero-Trust RBAC Developer Arsenal Service:
--   * Slot [2] Shinmei Fruit (DevFruit_Shinmei)
--   * Slot [4] Pathway #31 Pillar of the Gray Fog (DevPathway_GrayFogPillar, Sequence 0)
--   * 30.0s Unbreakable DeveloperTrueStun (overrides HitStunDecay & 1.75s Power Bomb counter-buffer)
--   * Profile-safe [C] Server Kick with Creator & peer-rank immunity guard
-- Strictly acyclic: depends only on Shared/* + AdminRBACService, PlayerDataService, TradingService, EnemyAIServer, TitleService.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CooldownConfig = require(Shared:WaitForChild("CooldownConfig"))
local DevArsenalConfig = require(Shared:WaitForChild("DevArsenalConfig"))
local MasteryConfig = require(Shared:WaitForChild("MasteryConfig"))
local Remotes = require(Shared:WaitForChild("Remotes"))

local AbilityCooldownService = require(script.Parent:WaitForChild("AbilityCooldownService"))
local AdminRBACService = require(script.Parent:WaitForChild("AdminRBACService"))
local EnemyAIServer = require(script.Parent:WaitForChild("EnemyAIServer"))
local PlayerDataService = require(script.Parent:WaitForChild("PlayerDataService"))
local TitleService = require(script.Parent:WaitForChild("TitleService"))
local TradingService = require(script.Parent:WaitForChild("TradingService"))

local DeveloperArsenalService = {}

local function fireVfxNearby(pos: Vector3, radius: number, payload: { [string]: any })
	EnemyAIServer.fireCombatFeedbackNearby(pos, radius, payload, {})
end

local function isTargetProtected(caster: Player, targetPlayer: Player): boolean
	if caster == targetPlayer then
		return true
	end
	if game.CreatorId > 0 and targetPlayer.UserId == game.CreatorId then
		return true
	end
	return AdminRBACService.getRankWeight(caster) <= AdminRBACService.getRankWeight(targetPlayer)
end

local function findNearestPlayerTarget(caster: Player, aimPos: Vector3, maxRange: number, maxConeDist: number): Player?
	local casterChar = caster.Character
	local cHrp = casterChar and casterChar:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not cHrp then return nil end

	local best: Player? = nil
	local bestScore = math.huge
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= caster and p.Character then
			local hrp = p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local hum = p.Character:FindFirstChildOfClass("Humanoid")
			if hrp and hum and hum.Health > 0 then
				local fromCaster = (hrp.Position - cHrp.Position).Magnitude
				local fromAim = (hrp.Position - aimPos).Magnitude
				if fromCaster <= maxRange and fromAim <= maxConeDist and fromAim < bestScore then
					bestScore = fromAim
					best = p
				end
			end
		end
	end
	return best
end

local function findPlayersInRadius(caster: Player, center: Vector3, radius: number): { Player }
	local out: { Player } = {}
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= caster and p.Character then
			local hrp = p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local hum = p.Character:FindFirstChildOfClass("Humanoid")
			if hrp and hum and hum.Health > 0 and (hrp.Position - center).Magnitude <= radius then
				table.insert(out, p)
			end
		end
	end
	return out
end

function DeveloperArsenalService.getDevStatus(player: Player): { [string]: any }?
	if not AdminRBACService.isAuthorizedDeveloper(player) then
		return nil
	end
	local sess = PlayerDataService.getSession(player)
	if not sess then
		return nil
	end
	return {
		authorized = true,
		role = AdminRBACService.getRole(player),
		shinmeiEquipped = DevArsenalConfig.isDeveloperFruit(sess.profile.activeDevilFruitId),
		devPathwayEquipped = DevArsenalConfig.isDeveloperPathway(sess.profile.activePathwayId),
		pathwaySequence = sess.profile.pathwaySequence or 9,
		devFlags = sess.devFlags,
		simulatePlayerCooldowns = AbilityCooldownService.isDevSimulatingCooldowns(player),
		devCooldownExempt = AbilityCooldownService.isDeveloperExempt(player),
	}
end

local function pushDevStatus(player: Player)
	local snap = DeveloperArsenalService.getDevStatus(player)
	if snap then
		Remotes.getEvent("DevArsenalSync"):FireClient(player, snap)
	end
end

function DeveloperArsenalService.equipShinmei(actor: Player, target: Player?): (boolean, string)
	if not AdminRBACService.isAuthorizedDeveloper(actor) then
		return false, "[RBAC GUARD] Requires LeadDev+ role."
	end
	local t = target or actor
	if not AdminRBACService.isAuthorizedDeveloper(t) then
		return false, "[RBAC GUARD] Shinmei Fruit can only be equipped by authorized Developers."
	end
	local sess = PlayerDataService.getSession(t)
	if not sess then
		return false, "Target session not loaded."
	end
	local p = sess.profile
	if DevArsenalConfig.isDeveloperFruit(p.activeDevilFruitId) then
		-- Toggle OFF -> restore archived normal Devil Fruit
		p.activeDevilFruitId = p.archivedDevPrevFruitId
		p.archivedDevPrevFruitId = nil
		sess.dirty = true
		PlayerDataService.updateVisuals(t)
		PlayerDataService.syncClient(t)
		pushDevStatus(t)
		return true, "Shinmei Fruit unequipped (previous Fruit restored)."
	end

	p.archivedDevPrevFruitId = p.activeDevilFruitId
	p.activeDevilFruitId = DevArsenalConfig.SHINMEI_FRUIT_ID
	sess.activeHotbarSlot = 2
	sess.dirty = true
	TitleService.unlock(t, p :: any, DevArsenalConfig.SHINMEI_TITLE_ID)
	PlayerDataService.updateVisuals(t)
	PlayerDataService.syncClient(t)
	pushDevStatus(t)
	return true, "Equipped Shinmei Fruit [Slot 2] (previous Fruit archived)."
end

function DeveloperArsenalService.equipDevPathway(actor: Player, target: Player?): (boolean, string)
	if not AdminRBACService.isAuthorizedDeveloper(actor) then
		return false, "[RBAC GUARD] Requires LeadDev+ role."
	end
	local t = target or actor
	if not AdminRBACService.isAuthorizedDeveloper(t) then
		return false, "[RBAC GUARD] Pathway #31 can only be equipped by authorized Developers."
	end
	local sess = PlayerDataService.getSession(t)
	if not sess then
		return false, "Target session not loaded."
	end
	local p = sess.profile
	if DevArsenalConfig.isDeveloperPathway(p.activePathwayId) then
		-- Toggle OFF -> restore archived normal Pathway & Sequence
		p.activePathwayId = p.archivedDevPrevPathwayId
		p.pathwaySequence = p.archivedDevPrevSeq or 9
		p.archivedDevPrevPathwayId = nil
		p.archivedDevPrevSeq = nil
		sess.dirty = true
		PlayerDataService.updateVisuals(t)
		PlayerDataService.syncClient(t)
		pushDevStatus(t)
		return true, "Pathway #31 unequipped (previous Pathway & Sequence restored)."
	end

	p.archivedDevPrevPathwayId = p.activePathwayId
	p.archivedDevPrevSeq = p.pathwaySequence or 9
	p.activePathwayId = DevArsenalConfig.GRAY_FOG_PATHWAY_ID
	p.pathwaySequence = 0
	p.masteryArchive["pathway:" .. DevArsenalConfig.GRAY_FOG_PATHWAY_ID] = 600
	sess.activeHotbarSlot = 4
	sess.dirty = true
	TitleService.unlock(t, p :: any, DevArsenalConfig.SHINMEI_TITLE_ID)
	PlayerDataService.updateVisuals(t)
	PlayerDataService.syncClient(t)
	pushDevStatus(t)
	return true, "Equipped Pathway #31: Pillar of the Gray Fog (Sequence 0) [Slot 4]."
end

function DeveloperArsenalService.setSequence(actor: Player, target: Player, seq: number): (boolean, string)
	if not AdminRBACService.isAuthorizedDeveloper(actor) then
		return false, "[RBAC GUARD] Requires LeadDev+ role."
	end
	local sess = PlayerDataService.getSession(target)
	if not sess then
		return false, "Target session not loaded."
	end
	local clamped = math.clamp(math.floor(seq), 0, 9)
	if clamped == 0 and not AdminRBACService.isAuthorizedDeveloper(target) then
		return false, "[RBAC GUARD] Sequence 0 is strictly restricted to authorized Developers."
	end
	if clamped == 0 then
		sess.profile.pathwaySequence = 0
		TitleService.unlock(target, sess.profile :: any, DevArsenalConfig.SHINMEI_TITLE_ID)
	else
		local seaMin = MasteryConfig.SEA_PLAYER_MIN_SEQ[sess.profile.currentSeaId or 1] or 7
		if not AdminRBACService.isAuthorizedDeveloper(target) then
			clamped = math.max(seaMin, clamped)
		end
		sess.profile.pathwaySequence = clamped
	end
	sess.dirty = true
	PlayerDataService.syncClient(target)
	pushDevStatus(target)
	return true, string.format("Set %s Pathway Sequence -> %d.", target.Name, clamped)
end

function DeveloperArsenalService.setDevCooldownSim(actor: Player, enabled: boolean): (boolean, string)
	if not AdminRBACService.isAuthorizedDeveloper(actor) then
		return false, "[RBAC GUARD] Requires LeadDev+ role."
	end
	local sess = PlayerDataService.getSession(actor)
	if not sess then
		return false, "Session unavailable."
	end
	local flag = enabled == true
	sess.devFlags.simulatePlayerCooldowns = flag
	sess.devFlags.zeroCooldown = not flag
	AbilityCooldownService.setDevSimulateCooldowns(actor, flag)
	PlayerDataService.syncClient(actor)
	pushDevStatus(actor)
	return true, if flag
		then "QA Mode: Simulating Normal Player Cooldowns [ON]"
		else "Developer Zero-Cooldown Exemption RESTORED [0.0s CD]"
end

function DeveloperArsenalService.setDevFlags(actor: Player, patch: { [string]: any }): (boolean, string)
	if not AdminRBACService.isAuthorizedDeveloper(actor) then
		return false, "[RBAC GUARD] Requires LeadDev+ role."
	end
	local sess = PlayerDataService.getSession(actor)
	if not sess then
		return false, "Session unavailable."
	end
	local merged: { [string]: any } = {
		m1OneShot = if typeof(patch.m1OneShot) == "boolean" then patch.m1OneShot else sess.devFlags.m1OneShot,
		infiniteEnergy = if typeof(patch.infiniteEnergy) == "boolean" then patch.infiniteEnergy else sess.devFlags.infiniteEnergy,
		seq0Suppression = if typeof(patch.seq0Suppression) == "boolean" then patch.seq0Suppression else sess.devFlags.seq0Suppression,
		flightPhase = if typeof(patch.flightPhase) == "boolean" then patch.flightPhase else sess.devFlags.flightPhase,
		flightSpeed = if typeof(patch.flightSpeed) == "number" then patch.flightSpeed else sess.devFlags.flightSpeed,
	}
	if typeof(patch.simulatePlayerCooldowns) == "boolean" then
		merged.simulatePlayerCooldowns = patch.simulatePlayerCooldowns
		merged.zeroCooldown = not patch.simulatePlayerCooldowns
	elseif typeof(patch.zeroCooldown) == "boolean" then
		merged.zeroCooldown = patch.zeroCooldown
		merged.simulatePlayerCooldowns = not patch.zeroCooldown
	else
		merged.simulatePlayerCooldowns = sess.devFlags.simulatePlayerCooldowns == true
		merged.zeroCooldown = not merged.simulatePlayerCooldowns
	end
	sess.devFlags = DevArsenalConfig.sanitizeDevFlags(merged)
	AbilityCooldownService.setDevSimulateCooldowns(actor, sess.devFlags.simulatePlayerCooldowns)
	actor:SetAttribute("FlightPhase", sess.devFlags.flightPhase)
	PlayerDataService.syncClient(actor)
	pushDevStatus(actor)
	return true, string.format(
		"Flags: M1OneShot=%s ZeroCD=%s SimCD=%s InfEnergy=%s Seq0Supp=%s Phase=%s",
		tostring(sess.devFlags.m1OneShot),
		tostring(sess.devFlags.zeroCooldown),
		tostring(sess.devFlags.simulatePlayerCooldowns),
		tostring(sess.devFlags.infiniteEnergy),
		tostring(sess.devFlags.seq0Suppression),
		tostring(sess.devFlags.flightPhase)
	)
end

function DeveloperArsenalService.releaseDeveloperTrueStun(_actor: Player?, target: Player): (boolean, string)
	local sess = PlayerDataService.getSession(target)
	if not sess then
		return false, "Target session not loaded."
	end
	sess.devTrueStunUntil = 0
	sess.devTrueStunCasterId = nil
	sess.stunUntil = 0
	target:SetAttribute("DevTrueStunned", false)
	PlayerDataService.applyDerivedStats(target, false)
	local char = target.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if hrp then
		fireVfxNearby(hrp.Position, 160, {
			kind = "ShinmeiStasisRelease",
			targetUserId = target.UserId,
			position = hrp.Position,
		})
	end
	PlayerDataService.syncClient(target)
	return true, "Released Shinmei Stasis on " .. target.Name
end

-- Unbreakable 30.0s DeveloperTrueStun: overrides HitStunDecay, clears 1.75s counter-buffer, blocks cleanses/mobility.
-- Recasting on an already-sealed target acts as an early-release toggle!
function DeveloperArsenalService.applyDeveloperTrueStun(target: Player, durationSec: number, caster: Player): (boolean, string)
	if not AdminRBACService.isAuthorizedDeveloper(caster) then
		return false, "[RBAC GUARD] Unauthorized True Stun."
	end
	local tSess = PlayerDataService.getSession(target)
	if not tSess then
		return false, "Target session not loaded."
	end
	local now = os.clock()
	if now < (tSess.devTrueStunUntil or 0) then
		return DeveloperArsenalService.releaseDeveloperTrueStun(caster, target)
	end
	if isTargetProtected(caster, target) then
		return false, "[RBAC GUARD] Cannot seal Universe Creator or equal/higher-tier Developer."
	end
	local dur = math.max(1.0, durationSec)
	tSess.devTrueStunUntil = now + dur
	tSess.devTrueStunCasterId = caster.UserId
	tSess.stunUntil = now + dur
	tSess.bufferedCounterKey = nil
	(tSess :: any).bufferedCounterPayload = nil
	tSess.sprinting = false
	(tSess :: any).blocking = false
	target:SetAttribute("DevTrueStunned", true)
	target:SetAttribute("IsBlocking", false)

	local char = target.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if hum then
		hum.WalkSpeed = 0
		hum.JumpHeight = 0
	end
	if hrp then
		hrp.AssemblyLinearVelocity = Vector3.zero
		hrp.AssemblyAngularVelocity = Vector3.zero
		fireVfxNearby(hrp.Position, 200, {
			kind = "ShinmeiStasisLock",
			targetUserId = target.UserId,
			position = hrp.Position,
			duration = dur,
		})
	end
	PlayerDataService.syncClient(target)
	return true, string.format("Sealed %s in Shinmei Stasis (%.1fs).", target.Name, dur)
end

local function executeErasureOnHumanoid(hum: Humanoid, pos: Vector3, isPlayer: boolean)
	if hum.Health <= 0 then return end
	if isPlayer then
		pcall(function()
			hum.BreakJointsOnDeath = false
		end)
	end
	hum.Health = 0
	fireVfxNearby(pos, 260, {
		kind = "ShinmeiErasure",
		position = pos,
		color = DevArsenalConfig.SHINMEI_FRUIT_DEF.primaryColor,
	})
end

function DeveloperArsenalService.handleDevM1(player: Player, session: any, aimPos: Vector3, isSlot4: boolean): boolean
	if not AdminRBACService.isAuthorizedDeveloper(player) then
		return false
	end
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp then return false end

	local oneShot = session.devFlags and session.devFlags.m1OneShot == true
	local hitPos = hrp.Position + (if (aimPos - hrp.Position).Magnitude > 0.1 then (aimPos - hrp.Position).Unit else hrp.CFrame.LookVector) * 14
	local col = if isSlot4 then DevArsenalConfig.GRAY_FOG_PATHWAY_DEF.accentColor else DevArsenalConfig.SHINMEI_FRUIT_DEF.primaryColor
	fireVfxNearby(hitPos, 140, {
		kind = "SkillVfx",
		key = "Z",
		position = hrp.Position,
		targetPos = hitPos,
		color = col,
		radius = 12,
	})

	-- NPC targets
	for _, m in ipairs(EnemyAIServer.getEnemiesFolder():GetChildren()) do
		if m:IsA("Model") then
			local e = EnemyAIServer.getEnemyFromModel(m)
			if e and e.alive and (e.root.Position - hitPos).Magnitude <= 16 then
				if oneShot then
					executeErasureOnHumanoid(e.humanoid, e.root.Position, false)
				else
					local dmg = math.max(0, e.humanoid.Health - 1)
					if dmg > 0 then
						e.humanoid.Health = 1
					end
				end
			end
		end
	end

	-- Player targets (default 1 HP Inspect mode; True One-Shot only when toggled ON)
	for _, tp in ipairs(findPlayersInRadius(player, hitPos, 16)) do
		if not isTargetProtected(player, tp) then
			local tHum = tp.Character and tp.Character:FindFirstChildOfClass("Humanoid")
			local tHrp = tp.Character and tp.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if tHum and tHrp then
				if oneShot then
					executeErasureOnHumanoid(tHum, tHrp.Position, true)
				else
					tHum.Health = math.max(1, tHum.Health - math.min(tHum.Health - 1, math.max(1, tHum.MaxHealth * 0.25)))
				end
			end
		end
	end
	return true
end

function DeveloperArsenalService.handleDevSkill(
	player: Player,
	session: any,
	slot: number,
	key: string,
	payload: any,
	setFlyingFn: (Player, any, boolean, number?) -> ()
): boolean
	if not AdminRBACService.isAuthorizedDeveloper(player) then
		AdminRBACService.recordAudit(player, "None", "UnauthorizedDevSkill", player.UserId, "slot=" .. tostring(slot) .. " key=" .. key)
		return false
	end
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp then return false end

	local devItemId = if slot == 4 then DevArsenalConfig.GRAY_FOG_PATHWAY_ID else DevArsenalConfig.SHINMEI_FRUIT_ID
	local skillUid = CooldownConfig.forSlotSkill(slot, devItemId, key)
	if not AbilityCooldownService.beginUse(player, skillUid) then
		return false
	end
	local simCd = (CooldownConfig.SIM_DEV_SKILL_CDS :: any)[string.upper(key)] or 5.0
	local function finishDevCast(): boolean
		AbilityCooldownService.commitPostUse(player, skillUid, simCd)
		return true
	end

	local aimPos = if typeof(payload.targetPos) == "Vector3"
		then payload.targetPos
		elseif typeof(payload.aimPos) == "Vector3"
		then payload.aimPos
		else (hrp.Position + hrp.CFrame.LookVector * 60)
	local isHold = (tonumber(payload.chargeDuration) or 0) >= 0.35
	local isPathway = (slot == 4)

	if key == "Z" then
		-- [Z] Absolute Erasure / Decree of Termination (True One-Shot)
		local rad = if isHold then (if isPathway then DevArsenalConfig.DECREE_HOLD_RADIUS else DevArsenalConfig.ERASURE_HOLD_RADIUS) else 22
		local targetCenter = aimPos
		if (targetCenter - hrp.Position).Magnitude > DevArsenalConfig.ERASURE_RANGE then
			targetCenter = hrp.Position + (targetCenter - hrp.Position).Unit * DevArsenalConfig.ERASURE_RANGE
		end
		fireVfxNearby(targetCenter, 280, {
			kind = "ShinmeiErasure",
			position = targetCenter,
			radius = rad,
			color = if isPathway then DevArsenalConfig.GRAY_FOG_PATHWAY_DEF.accentColor else DevArsenalConfig.SHINMEI_FRUIT_DEF.primaryColor,
		})
		for _, m in ipairs(EnemyAIServer.getEnemiesFolder():GetChildren()) do
			if m:IsA("Model") then
				local e = EnemyAIServer.getEnemyFromModel(m)
				if e and e.alive and (e.root.Position - targetCenter).Magnitude <= rad then
					executeErasureOnHumanoid(e.humanoid, e.root.Position, false)
				end
			end
		end
		for _, tp in ipairs(findPlayersInRadius(player, targetCenter, rad)) do
			if not isTargetProtected(player, tp) then
				local tHum = tp.Character and tp.Character:FindFirstChildOfClass("Humanoid")
				local tHrp = tp.Character and tp.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
				if tHum and tHrp then
					executeErasureOnHumanoid(tHum, tHrp.Position, true)
				end
			end
		end
		return finishDevCast()

	elseif key == "X" then
		-- [X] Thirty-Second Stasis / Concealment Tarot Seal (30.0s Unbreakable True Stun + early-release toggle)
		local targets: { Player } = {}
		if isHold then
			targets = findPlayersInRadius(player, aimPos, DevArsenalConfig.STASIS_AOE_RADIUS)
		else
			local single = findNearestPlayerTarget(player, aimPos, DevArsenalConfig.STASIS_RANGE, 40)
			if single then
				table.insert(targets, single)
			end
		end
		for _, tp in ipairs(targets) do
			local ok, msg = DeveloperArsenalService.applyDeveloperTrueStun(tp, DevArsenalConfig.TRUE_STUN_DURATION_SEC, player)
			PlayerDataService.notify(player, msg, if ok then Color3.fromRGB(240, 212, 112) else Color3.fromRGB(255, 132, 132))
		end
		if #targets == 0 then
			PlayerDataService.notify(player, "Shinmei Stasis: no player target in range.", Color3.fromRGB(220, 210, 178))
		end
		return finishDevCast()

	elseif key == "C" then
		-- [C] Divine Banishment / Sefirah Rift Eviction (Profile-Safe Single-Session Kick)
		local target = findNearestPlayerTarget(player, aimPos, DevArsenalConfig.BANISHMENT_RANGE, 42)
		if not target then
			PlayerDataService.notify(player, "Divine Banishment: aim at a Player target within 280 studs.", Color3.fromRGB(245, 206, 98))
			AbilityCooldownService.cancelUse(player, skillUid)
			return true
		end
		local canKick, reason = AdminRBACService.canEvictTarget(player, target)
		if not canKick then
			PlayerDataService.notify(player, reason, Color3.fromRGB(255, 128, 128))
			AbilityCooldownService.cancelUse(player, skillUid)
			return true
		end
		local tHrp = target.Character and target.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if tHrp then
			fireVfxNearby(tHrp.Position, 260, {
				kind = "ShinmeiBanishment",
				position = tHrp.Position,
				targetUserId = target.UserId,
			})
		end
		local casterRole = AdminRBACService.getRole(player)
		local casterId = player.UserId
		local targetId = target.UserId
		local kickMsg = if isPathway
			then "You have been evicted from this server by the Pillar of the Gray Fog."
			else "You have been banished from this server by the Shinmei Fruit."
		task.delay(DevArsenalConfig.KICK_WITNESS_DELAY_SEC, function()
			if not target or not target.Parent then return end
			TradingService.cancelActiveTradeFor(target, "Trade cancelled: partner was removed from the server.")
			PlayerDataService.endSessionAndSave(target)
			AdminRBACService.recordAudit(player, casterRole, "ShinmeiServerKick", targetId, "ModeratorId=" .. tostring(casterId))
			target:Kick(kickMsg)
		end)
		PlayerDataService.notify(player, string.format("Banishing %s (profile-safe single-session kick)...", target.Name), Color3.fromRGB(248, 212, 118))
		return finishDevCast()

	elseif key == "V" then
		if isPathway then
			if isHold then
				local newState = not (session.devFlags and session.devFlags.seq0Suppression == true)
				DeveloperArsenalService.setDevFlags(player, { seq0Suppression = newState })
				PlayerDataService.notify(player, "Sequence 0 Presence Suppression: " .. (if newState then "ON" else "OFF"), Color3.fromRGB(206, 186, 240))
			else
				for _, tp in ipairs(Players:GetPlayers()) do
					local tHrp = tp.Character and tp.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
					local tHum = tp.Character and tp.Character:FindFirstChildOfClass("Humanoid")
					if tHrp and tHum and (tHrp.Position - hrp.Position).Magnitude <= DevArsenalConfig.RESTORATION_RADIUS then
						tHum.Health = tHum.MaxHealth
						local ts = PlayerDataService.getSession(tp)
						if ts then
							ts.energy = ts.maxEnergy
							table.clear(ts.skillCooldowns)
							AbilityCooldownService.clearAll(tp)
							PlayerDataService.syncClient(tp)
						end
					end
				end
				PlayerDataService.notify(player, "Pillar's Restoration: healed & reset cooldowns within 120 studs.", Color3.fromRGB(168, 242, 206))
			end
		else
			local count = EnemyAIServer.purgeNear(hrp.Position, DevArsenalConfig.HORIZON_PURGE_RADIUS)
			PlayerDataService.notify(player, string.format("Shinmei Horizon Purge: cleared %d hostile NPC(s) within 250 studs.", count), Color3.fromRGB(248, 214, 128))
		end
		return finishDevCast()

	elseif key == "F" then
		if isPathway then
			-- Historical Void Step: instant zero-CD teleport to cursor
			local dest = aimPos + Vector3.new(0, 4, 0)
			if (dest - hrp.Position).Magnitude > 600 then
				dest = hrp.Position + (dest - hrp.Position).Unit * 600
			end
			hrp.CFrame = CFrame.new(dest)
			fireVfxNearby(dest, 160, { kind = "DodgeFlash", position = dest })
		else
			local speed = (session.devFlags and session.devFlags.flightSpeed) or DevArsenalConfig.FLIGHT_SPEED_DEFAULT
			local currentlyFlying = (session :: any).isFlying == true
			setFlyingFn(player, session, not currentlyFlying, speed)
			player:SetAttribute("FlightPhase", (not currentlyFlying) and session.devFlags.flightPhase == true)
		end
		return finishDevCast()

	elseif key == "G" then
		if isPathway then
			fireVfxNearby(hrp.Position + Vector3.new(0, 18, 0), 280, {
				kind = "GrayFogCathedral",
				position = hrp.Position + Vector3.new(0, 18, 0),
				radius = DevArsenalConfig.CATHEDRAL_CANOPY_RADIUS,
			})
			PlayerDataService.notify(player, "Throne Above the Gray Fog manifested (180-stud canopy).", Color3.fromRGB(217, 206, 174))
		else
			local frozen = EnemyAIServer.freezeDome(hrp.Position, DevArsenalConfig.CHRONOS_DOME_RADIUS, DevArsenalConfig.CHRONOS_DOME_DURATION)
			fireVfxNearby(hrp.Position, 360, {
				kind = "ShinmeiChronosDome",
				position = hrp.Position,
				radius = DevArsenalConfig.CHRONOS_DOME_RADIUS,
				duration = DevArsenalConfig.CHRONOS_DOME_DURATION,
			})
			PlayerDataService.notify(player, string.format("Chronos Freeze Dome: paused %d NPC(s) for %.0fs.", frozen, DevArsenalConfig.CHRONOS_DOME_DURATION), Color3.fromRGB(240, 212, 138))
		end
		return finishDevCast()
	end

	AbilityCooldownService.cancelUse(player, skillUid)
	return false
end

return DeveloperArsenalService
