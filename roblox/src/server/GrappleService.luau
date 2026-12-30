--!strict
-- Server-authoritative Harbor Grapple Service:
--   * Exports GrappleService.init(getSessionFn) & GrappleService.releaseGrapple(player)
--   * Handles GrappleCast remote (<= 245 stud check)
--   * Tracks player:SetAttribute("GrappleGraceUntil", ...) for 0.6s seawater rescue grace
--   * [Z] Pneumatic Zip-Blitz: 34 dmg + +15% Forge Savant bonus
--   * [X] Whiplash Sky-Slam: 52 dmg anti-air yank + guard chip + +15% Forge Savant bonus
--   * Guarantees clean release on Humanoid.Died, CharacterRemoving, PlayerRemoving, and unequip
--   * Respects AllyService.canDamage
--   * Broadcasts GrappleSync to all clients for pooled cable visuals

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))
local GrappleConfig = require(Shared:WaitForChild("HarborGrappleConfig"))
local StatConfig = require(Shared:WaitForChild("StatConfig"))
local MasteryConfig = require(Shared:WaitForChild("MasteryConfig"))
local PathwayRegistry = require(Shared:WaitForChild("Pathways"):WaitForChild("PathwayRegistry"))

local GrappleService = {}

local cooldowns: { [number]: { m1: number, z: number, x: number } } = {}
local activeGrapples: { [number]: boolean } = {}
local activeAnchorParts: { [number]: { part: BasePart, localOffset: Vector3 } } = {}
local charConns: { [number]: { RBXScriptConnection } } = {}
local getSessionFn: ((Player) -> any)? = nil
local initialized = false

local function findMovingPlatformAncestor(inst: Instance?): Instance?
	local cur = inst
	while cur and cur ~= Workspace do
		if cur:GetAttribute("HasMotionRig") == true or cur:GetAttribute("IsMotionShrine") == true or cur:GetAttribute("IsVessel") == true then return cur end
		if cur:IsA("Model") and cur.Parent and cur.Parent.Name == "TarosBoats" then return cur end
		cur = cur.Parent
	end
	return nil
end

local function validateMovingAnchor(anchorPart: unknown, localOffset: unknown, fallbackPos: Vector3): (BasePart?, Vector3?, Vector3)
	if typeof(anchorPart) == "Instance" and typeof(localOffset) == "Vector3" then
		local inst: Instance = anchorPart
		local offset: Vector3 = localOffset
		if inst:IsA("BasePart") and inst:IsDescendantOf(Workspace) and offset.Magnitude <= 128 then
			local movingAncestor = findMovingPlatformAncestor(inst)
			if movingAncestor then
				local worldPos = inst.CFrame:PointToWorldSpace(offset)
				if (worldPos - fallbackPos).Magnitude <= 18.0 then return inst, offset, worldPos end
			end
		end
	end
	return nil, nil, fallbackPos
end

local function getCooldownBucket(userId: number): { m1: number, z: number, x: number }
	local b = cooldowns[userId]
	if not b then
		b = { m1 = 0, z = 0, x = 0 }
		cooldowns[userId] = b
	end
	return b
end

local function getAllyService(): any?
	local mod = script.Parent:FindFirstChild("AllyService")
	if not mod then return nil end
	local ok, svc = pcall(require, mod)
	if ok then return svc end
	return nil
end

local function getEnemyAIServer(): any?
	local mod = script.Parent:FindFirstChild("EnemyAIServer")
	if not mod then return nil end
	local ok, svc = pcall(require, mod)
	if ok then return svc end
	return nil
end

local function getAbilityCooldownService(): any?
	local mod = script.Parent and script.Parent:FindFirstChild("AbilityCooldownService")
	if not mod then return nil end
	local ok, svc = pcall(require, mod)
	if ok then return svc end
	return nil
end

local function canDamagePlayer(attacker: Player, targetPlayer: Player): boolean
	if attacker == targetPlayer then return false end
	local allySvc = getAllyService()
	if allySvc and type(allySvc.canDamage) == "function" then
		local ok, allowed = pcall(allySvc.canDamage, attacker, targetPlayer)
		if ok then return allowed == true end
	end
	return true
end

local function getForgeSavantMultiplier(player: Player): number
	local session = if getSessionFn then getSessionFn(player) else nil
	if session then
		local pathId = (if session.profile then session.profile.activePathwayId else nil) or session.pathwayId
		if pathId == "forge_savant" then return 1 + GrappleConfig.zMove.forgeSavantBonus end
	end
	return 1.0
end

local function hasLineOfSight(caster: Player, origin: Vector3, targetPos: Vector3, anchorPart: BasePart?): boolean
	local delta = targetPos - origin
	if delta.Magnitude <= 6.0 then return true end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local exclude: { Instance } = {}
	if caster.Character then table.insert(exclude, caster.Character) end
	local cableFolder = Workspace:FindFirstChild("GrappleCablePool")
	if cableFolder then table.insert(exclude, cableFolder) end
	params.FilterDescendantsInstances = exclude

	local hit = Workspace:Raycast(origin, delta, params)
	if not hit then return true end
	if anchorPart and hit.Instance then
		local anchorRig = findMovingPlatformAncestor(anchorPart)
		if anchorRig and (hit.Instance == anchorPart or hit.Instance:IsDescendantOf(anchorRig)) then return true end
	end
	-- Allow ±6 stud tolerance for moving masts/characters & latency
	return (hit.Position - targetPos).Magnitude <= 6.0
end

local function resolveTargetHumanoid(caster: Player, targetPos: Vector3, targetUserId: number?, maxRadius: number): (Model?, Humanoid?, BasePart?)
	if targetUserId and targetUserId > 0 then
		local targetPlr = Players:GetPlayerByUserId(targetUserId)
		if targetPlr and targetPlr ~= caster and canDamagePlayer(caster, targetPlr) then
			local char = targetPlr.Character
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
			if char and hum and hrp and hum.Health > 0 then return char, hum, hrp end
		end
		return nil, nil, nil
	end

	-- Fallback: nearest hostile humanoid inside impact sphere
	for _, inst in ipairs(Workspace:GetPartBoundsInRadius(targetPos, maxRadius)) do
		local m = inst:FindFirstAncestorOfClass("Model")
		if m and m ~= caster.Character then
			local hum = m:FindFirstChildOfClass("Humanoid")
			local hrp = m:FindFirstChild("HumanoidRootPart") :: BasePart?
			if hum and hrp and hum.Health > 0 then
				local targetPlr = Players:GetPlayerFromCharacter(m)
				if not targetPlr or canDamagePlayer(caster, targetPlr) then return m, hum, hrp end
			end
		end
	end
	return nil, nil, nil
end

local function getCombatService(): any?
	local mod = script.Parent and script.Parent:FindFirstChild("CombatService")
	if not mod then return nil end
	local ok, svc = pcall(require, mod)
	if ok then return svc end
	return nil
end

local function callCdBegin(cdSvc: any, player: Player, key: string): boolean?
	if cdSvc and type(cdSvc.beginUse) == "function" then
		local fn: (Player, string) -> boolean = cdSvc.beginUse
		return fn(player, key)
	end
	return nil
end

local function callCdCancel(cdSvc: any, player: Player, key: string)
	if cdSvc and type(cdSvc.cancelUse) == "function" then
		local fn: (Player, string) -> () = cdSvc.cancelUse
		fn(player, key)
	end
end

local function callCdCommit(cdSvc: any, player: Player, key: string, cooldown: number)
	if cdSvc and type(cdSvc.commitPostUse) == "function" then
		local fn: (Player, string, number) -> () = cdSvc.commitPostUse
		fn(player, key, cooldown)
	end
end

local function callCdClearLocks(cdSvc: any, player: Player, prefix: string)
	if cdSvc and type(cdSvc.clearInUseLocks) == "function" then
		local fn: (Player, string) -> () = cdSvc.clearInUseLocks
		fn(player, prefix)
	end
end

local function applyDamageWithGuardChip(attacker: Player, hum: Humanoid, targetModel: Model, rawDamage: number, guardChip: boolean, moveLabel: string): boolean
	local enemyAISvc = getEnemyAIServer()
	local enemyInst: any = nil
	if enemyAISvc and type(enemyAISvc.getEnemyFromModel) == "function" then
		local getEnemy: (Model) -> any = enemyAISvc.getEnemyFromModel
		enemyInst = getEnemy(targetModel)
	end
	if enemyInst and enemyAISvc and type(enemyAISvc.damageEnemy) == "function" then
		local blocking = targetModel:GetAttribute("IsBlocking") == true
		local finalDmg = if blocking then (if guardChip then rawDamage * 0.35 else rawDamage * 0.1) else rawDamage
		local dmgEnemy: (any, Player, number, string, boolean, string) -> () = enemyAISvc.damageEnemy
		dmgEnemy(enemyInst, attacker, finalDmg, "weapon:harbor_grapple", false, moveLabel)
		return true
	end
	local targetPlr = Players:GetPlayerFromCharacter(targetModel)
	if targetPlr then
		local combatSvc = getCombatService()
		if combatSvc and type(combatSvc.applyPvpDamage) == "function" then
			local applyPvp: (Player, Player, number, string, boolean, boolean, string, boolean) -> boolean = combatSvc.applyPvpDamage
			local hitOk = applyPvp(attacker, targetPlr, rawDamage, "weapon:harbor_grapple", false, guardChip, moveLabel, false) == true
			if hitOk then
				local pdsMod = script.Parent and script.Parent:FindFirstChild("PlayerDataService")
				if pdsMod then
					local okPds, pds = pcall(require, pdsMod)
					if okPds and pds and type(pds.tagPvpCombat) == "function" then
						pcall(pds.tagPvpCombat, attacker)
						pcall(pds.tagPvpCombat, targetPlr)
					end
				end
			end
			return hitOk
		end
	end
	local blocking = targetModel:GetAttribute("IsBlocking") == true
	local finalDmg = if blocking then (if guardChip then rawDamage * 0.35 else rawDamage * 0.1) else rawDamage
	hum:TakeDamage(finalDmg)
	return true
end

local function disconnectPlayerConns(userId: number)
	local list = charConns[userId]
	if list then
		for _, conn in ipairs(list) do
			conn:Disconnect()
		end
		charConns[userId] = nil
	end
end

function GrappleService.releaseGrapple(player: Player)
	local uid = player.UserId
	local wasActive = activeGrapples[uid] == true
	activeGrapples[uid] = nil
	activeAnchorParts[uid] = nil
	local cdSvc = getAbilityCooldownService()
	callCdClearLocks(cdSvc, player, "Weapon_Grapple_")
	if wasActive then
		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local pos = if hrp then hrp.Position else Vector3.zero
		local ok, syncEv = pcall(Remotes.getEvent, "GrappleSync")
		if ok and syncEv then syncEv:FireAllClients({
			casterUserId = uid,
			action = "SwingEnd",
			originPos = pos,
			targetPos = pos,
			active = false,
		}) end
	end
end

local function bindPlayerLifecycle(player: Player)
	disconnectPlayerConns(player.UserId)
	local list: { RBXScriptConnection } = {}
	charConns[player.UserId] = list

	local function onCharacter(char: Model)
		local hum = char:FindFirstChildOfClass("Humanoid") or char:WaitForChild("Humanoid", 3)
		if hum and hum:IsA("Humanoid") and hum.Parent then table.insert(list, hum.Died:Connect(function() GrappleService.releaseGrapple(player) end)) end
	end

	if player.Character then task.spawn(onCharacter, player.Character) end
	if player.CharacterAdded then table.insert(list, player.CharacterAdded:Connect(onCharacter)) end
	if player.CharacterRemoving then table.insert(list, player.CharacterRemoving:Connect(function() GrappleService.releaseGrapple(player) end)) end
end

function GrappleService.init(sessionGetter: ((Player) -> any)?)
	if initialized then return end
	initialized = true
	getSessionFn = sessionGetter

	local castEv = Remotes.getEvent("GrappleCast")
	local syncEv = Remotes.getEvent("GrappleSync")

	if type(Players.GetPlayers) == "function" then
		for _, plr in ipairs(Players:GetPlayers()) do
			bindPlayerLifecycle(plr)
		end
	end
	if Players.PlayerAdded then Players.PlayerAdded:Connect(function(plr: Player) bindPlayerLifecycle(plr) end) end

	Players.PlayerRemoving:Connect(function(plr: Player)
		GrappleService.releaseGrapple(plr)
		disconnectPlayerConns(plr.UserId)
		cooldowns[plr.UserId] = nil
		activeAnchorParts[plr.UserId] = nil
	end)

	castEv.OnServerEvent:Connect(function(player: Player, payload: any)
		if type(payload) ~= "table" then return end
		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if not hrp or (hum and hum.Health <= 0) then
			GrappleService.releaseGrapple(player)
			return
		end

		local action = payload.action
		local targetPos = payload.targetPos
		local now = os.clock()
		local bucket = getCooldownBucket(player.UserId)

		if action == "SwingEnd" then
			local wasActive = activeGrapples[player.UserId] == true
			activeGrapples[player.UserId] = nil
			activeAnchorParts[player.UserId] = nil
			if not wasActive then return end
			if getSessionFn then
				local endSession = getSessionFn(player)
				if not endSession or not endSession.profile or endSession.profile.ownedGrapple ~= true or endSession.profile.equippedWeapon ~= GrappleConfig.id then return end
			end
			local cdSvc = getAbilityCooldownService()
			callCdCommit(cdSvc, player, "Weapon_Grapple_Swing", GrappleConfig.m1.cooldown)
			player:SetAttribute("GrappleGraceUntil", Workspace:GetServerTimeNow() + GrappleConfig.m1.seawaterRescueGraceSec)
			syncEv:FireAllClients({
				casterUserId = player.UserId,
				action = "SwingEnd",
				originPos = hrp.Position,
				targetPos = hrp.Position,
				active = false,
			})
			return
		end

		-- Server ownership & equip verification (releases cleanly on unequip)
		local session = if getSessionFn then getSessionFn(player) else nil
		if getSessionFn then
			if not session or not session.profile then
				GrappleService.releaseGrapple(player)
				return
			end
			if session.profile.ownedGrapple ~= true or session.profile.equippedWeapon ~= GrappleConfig.id then
				GrappleService.releaseGrapple(player)
				return
			end
		end

		if typeof(targetPos) ~= "Vector3" then return end

		-- Validate optional HasMotionRig / vessel object-space anchor offset
		local validPart, validLocalOffset, resolvedTargetPos = validateMovingAnchor(payload.anchorPart, payload.anchorLocalOffset, targetPos)
		targetPos = resolvedTargetPos

		local dist = (targetPos - hrp.Position).Magnitude
		if dist > GrappleConfig.serverMaxRange then return end

		-- Server line-of-sight verification (moving-platform aware + ±6 stud tolerance)
		if not hasLineOfSight(player, hrp.Position, targetPos, validPart) then return end

		-- Auto-vault any held 3D Spirit Herb pod on grapple cast (prevents hotbar collisions)
		local podMod = script.Parent and script.Parent:FindFirstChild("HerbPodAndAwakeningService")
		if podMod then
			local okPod, podSvc = pcall(require, podMod)
			if okPod and podSvc and type(podSvc.enforceSafeZonePodGuard) == "function" then pcall(podSvc.enforceSafeZonePodGuard, player, "grapple") end
		end

		local cdSvc = getAbilityCooldownService()

		if action == "SwingStart" then
			local beginRes = callCdBegin(cdSvc, player, "Weapon_Grapple_Swing")
			if beginRes ~= nil then
				if not beginRes then return end
			else
				if (now - bucket.m1) < GrappleConfig.m1.cooldown * 0.75 then return end
				bucket.m1 = now
			end
			player:SetAttribute("GrappleGraceUntil", Workspace:GetServerTimeNow() + GrappleConfig.m1.seawaterRescueGraceSec)
			activeGrapples[player.UserId] = true
			if validPart and validLocalOffset then
				activeAnchorParts[player.UserId] = { part = validPart, localOffset = validLocalOffset }
			else
				activeAnchorParts[player.UserId] = nil
			end
			syncEv:FireAllClients({
				casterUserId = player.UserId,
				action = "SwingStart",
				originPos = hrp.Position,
				targetPos = targetPos,
				anchorPart = validPart,
				anchorLocalOffset = validLocalOffset,
				active = true,
			})
		elseif action == "ZipBlitz" then
			local beginZ = callCdBegin(cdSvc, player, "Weapon_Grapple_Z")
			if beginZ ~= nil then
				if not beginZ then return end
			else
				if (now - bucket.z) < GrappleConfig.zMove.cooldown then return end
			end
			if session and type(session.energy) == "number" then
				if session.energy < GrappleConfig.zMove.energyCost then
					callCdCancel(cdSvc, player, "Weapon_Grapple_Z")
					return
				end
				session.energy -= GrappleConfig.zMove.energyCost
			end
			bucket.z = now
			activeGrapples[player.UserId] = true
			if validPart and validLocalOffset then
				activeAnchorParts[player.UserId] = { part = validPart, localOffset = validLocalOffset }
			else
				activeAnchorParts[player.UserId] = nil
			end
			player:SetAttribute("GrappleGraceUntil", Workspace:GetServerTimeNow() + GrappleConfig.m1.seawaterRescueGraceSec)

			local bonus = getForgeSavantMultiplier(player)
			local swordMult = 1.0
			local splitBonus = 0.0
			local m1ModBonus = 0.0
			if session and session.profile then
				if session.profile.stats then
					local okD, derived = pcall(StatConfig.computeDerived, session.profile.stats)
					if okD and derived and typeof(derived.swordMult) == "number" then swordMult = derived.swordMult end
				end
				local mas = (session.profile.masteryArchive and session.profile.masteryArchive["weapon:" .. GrappleConfig.id]) or 1
				local profPct = (session.profile.moveProficiency and session.profile.moveProficiency["weapon:" .. GrappleConfig.id .. ":Z"]) or 0
				local tLv = (session.profile.weaponTemperLevel and session.profile.weaponTemperLevel[GrappleConfig.id]) or 0
				local split = MasteryConfig.computeSplitScalingBonus(mas, profPct, tLv)
				splitBonus = split.totalSplitBonus
				if GrappleConfig.zMove.inheritsPathwayM1 and session.profile.activePathwayId then
					local pDef = PathwayRegistry.get(session.profile.activePathwayId)
					if pDef and typeof(pDef.m1Mod) == "table" then
						m1ModBonus += (tonumber(pDef.m1Mod.dmgBonus) or 0) + (tonumber(pDef.m1Mod.pveBonus) or 0)
					end
				end
			end
			local dmg = GrappleConfig.zMove.baseDamage * bonus * swordMult * (1 + splitBonus + m1ModBonus)
			local travelTime = math.clamp(dist / GrappleConfig.zMove.zipSpeed, 0.05, 0.75)
			local targetUserId = payload.targetUserId

			syncEv:FireAllClients({
				casterUserId = player.UserId,
				action = "ZipBlitz",
				originPos = hrp.Position,
				targetPos = targetPos,
				anchorPart = validPart,
				anchorLocalOffset = validLocalOffset,
				active = true,
			})

			-- Delay [Z] damage by travel time and track moving anchor in world space on arrival
			task.delay(travelTime, function()
				if not player.Parent then return end
				callCdCommit(cdSvc, player, "Weapon_Grapple_Z", GrappleConfig.zMove.cooldown)
				local curChar = player.Character
				local curHrp = curChar and curChar:FindFirstChild("HumanoidRootPart") :: BasePart?
				if not curHrp then return end
				local arrivalTarget = if validPart and validPart.Parent and validLocalOffset then validPart.CFrame:PointToWorldSpace(validLocalOffset) else targetPos
				local targetModel, targetHum, targetHrp = resolveTargetHumanoid(player, arrivalTarget, targetUserId, 14)
				if targetModel and targetHum and targetHrp then
					if (curHrp.Position - targetHrp.Position).Magnitude <= 22 then applyDamageWithGuardChip(player, targetHum, targetModel, dmg, false, "Zip-Blitz") end
				end
			end)

			task.delay(math.max(0.45, travelTime + 0.1), function()
				activeGrapples[player.UserId] = nil
				activeAnchorParts[player.UserId] = nil
				if player.Parent then syncEv:FireAllClients({
					casterUserId = player.UserId,
					action = "SwingEnd",
					originPos = hrp.Position,
					targetPos = targetPos,
					active = false,
				}) end
			end)
		elseif action == "SkySlam" then
			if dist > GrappleConfig.xMove.antiAirYankRange + 8 then return end
			if session and session.profile then
				local curMas = (session.profile.masteryArchive and session.profile.masteryArchive["weapon:" .. GrappleConfig.id]) or 1
				if curMas < GrappleConfig.xMove.masteryUnlock then return end
			end
			local beginX = callCdBegin(cdSvc, player, "Weapon_Grapple_X")
			if beginX ~= nil then
				if not beginX then return end
			else
				if (now - bucket.x) < GrappleConfig.xMove.cooldown then return end
			end
			if session and type(session.energy) == "number" then
				if session.energy < GrappleConfig.xMove.energyCost then
					callCdCancel(cdSvc, player, "Weapon_Grapple_X")
					return
				end
				session.energy -= GrappleConfig.xMove.energyCost
			end
			bucket.x = now
			activeGrapples[player.UserId] = true
			if validPart and validLocalOffset then
				activeAnchorParts[player.UserId] = { part = validPart, localOffset = validLocalOffset }
			else
				activeAnchorParts[player.UserId] = nil
			end
			player:SetAttribute("GrappleGraceUntil", Workspace:GetServerTimeNow() + GrappleConfig.m1.seawaterRescueGraceSec)

			local bonus = getForgeSavantMultiplier(player)
			local swordMult = 1.0
			local splitBonus = 0.0
			local m1ModBonus = 0.0
			if session and session.profile then
				if session.profile.stats then
					local okD, derived = pcall(StatConfig.computeDerived, session.profile.stats)
					if okD and derived and typeof(derived.swordMult) == "number" then swordMult = derived.swordMult end
				end
				local mas = (session.profile.masteryArchive and session.profile.masteryArchive["weapon:" .. GrappleConfig.id]) or 1
				local profPct = (session.profile.moveProficiency and session.profile.moveProficiency["weapon:" .. GrappleConfig.id .. ":X"]) or 0
				local tLv = (session.profile.weaponTemperLevel and session.profile.weaponTemperLevel[GrappleConfig.id]) or 0
				local split = MasteryConfig.computeSplitScalingBonus(mas, profPct, tLv)
				splitBonus = split.totalSplitBonus
				if GrappleConfig.xMove.inheritsPathwayM1 and session.profile.activePathwayId then
					local pDef = PathwayRegistry.get(session.profile.activePathwayId)
					if pDef and typeof(pDef.m1Mod) == "table" then
						m1ModBonus += (tonumber(pDef.m1Mod.dmgBonus) or 0) + (tonumber(pDef.m1Mod.pveBonus) or 0)
					end
				end
			end
			local dmg = GrappleConfig.xMove.baseDamage * bonus * swordMult * (1 + splitBonus + m1ModBonus)
			local targetModel, targetHum, targetHrp = resolveTargetHumanoid(player, targetPos, payload.targetUserId, 14)
			if targetModel and targetHum and targetHrp then
				local dealt = applyDamageWithGuardChip(player, targetHum, targetModel, dmg, GrappleConfig.xMove.guardChip, "Sky-Slam")
				if dealt then
					-- Anti-air yank downward slam (only if hit connected through Safe-Zone/Parry/i-Frames/Foresight)
					targetHrp.AssemblyLinearVelocity = Vector3.new(0, -88, 0)
				end
			end
			callCdCommit(cdSvc, player, "Weapon_Grapple_X", GrappleConfig.xMove.cooldown)

			syncEv:FireAllClients({
				casterUserId = player.UserId,
				action = "SkySlam",
				originPos = hrp.Position,
				targetPos = targetPos,
				anchorPart = validPart,
				anchorLocalOffset = validLocalOffset,
				active = true,
			})
			task.delay(0.45, function()
				activeGrapples[player.UserId] = nil
				activeAnchorParts[player.UserId] = nil
				if player.Parent then syncEv:FireAllClients({
					casterUserId = player.UserId,
					action = "SwingEnd",
					originPos = hrp.Position,
					targetPos = targetPos,
					active = false,
				}) end
			end)
		end
	end)
end

return GrappleService
