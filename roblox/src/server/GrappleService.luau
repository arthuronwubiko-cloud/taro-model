--!strict
-- Server-authoritative Tingen Harbor Grapple Service:
--   * Exports GrappleService.init(getSessionFn)
--   * Handles GrappleCast remote (<= 245 stud check)
--   * Tracks player:SetAttribute("GrappleGraceUntil", ...) for 0.6s seawater rescue grace
--   * [Z] Pneumatic Zip-Blitz: 34 dmg + +15% Forge Savant bonus
--   * [X] Whiplash Sky-Slam: 52 dmg anti-air yank + guard chip + +15% Forge Savant bonus
--   * Respects AllyService.canDamage
--   * Broadcasts GrappleSync to all clients for pooled cable visuals

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))
local GrappleConfig = require(Shared:WaitForChild("TingenHarborGrapple"))
local StatConfig = require(Shared:WaitForChild("StatConfig"))
local MasteryConfig = require(Shared:WaitForChild("MasteryConfig"))
local PathwayRegistry = require(Shared:WaitForChild("Pathways"):WaitForChild("PathwayRegistry"))

local GrappleService = {}

local cooldowns: { [number]: { m1: number, z: number, x: number } } = {}
local getSessionFn: ((Player) -> any)? = nil
local initialized = false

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
	if not mod then
		return nil
	end
	local ok, svc = pcall(require, mod)
	if ok then
		return svc
	end
	return nil
end

local function getEnemyAIServer(): any?
	local mod = script.Parent:FindFirstChild("EnemyAIServer")
	if not mod then
		return nil
	end
	local ok, svc = pcall(require, mod)
	if ok then
		return svc
	end
	return nil
end

local function getAbilityCooldownService(): any?
	local mod = script.Parent and script.Parent:FindFirstChild("AbilityCooldownService")
	if not mod then
		return nil
	end
	local ok, svc = pcall(require, mod)
	if ok then
		return svc
	end
	return nil
end

local function canDamagePlayer(attacker: Player, targetPlayer: Player): boolean
	if attacker == targetPlayer then
		return false
	end
	local allySvc = getAllyService()
	if allySvc and type(allySvc.canDamage) == "function" then
		local ok, allowed = pcall(allySvc.canDamage, attacker, targetPlayer)
		if ok then
			return allowed == true
		end
	end
	return true
end

local function getForgeSavantMultiplier(player: Player): number
	local session = if getSessionFn then getSessionFn(player) else nil
	if session then
		local pathId = (if session.profile then session.profile.activePathwayId else nil) or session.pathwayId
		if pathId == "forge_savant" then
			return 1 + GrappleConfig.zMove.forgeSavantBonus
		end
	end
	return 1.0
end

local function hasLineOfSight(caster: Player, origin: Vector3, targetPos: Vector3): boolean
	local delta = targetPos - origin
	if delta.Magnitude <= 6.0 then
		return true
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local exclude: { Instance } = {}
	if caster.Character then
		table.insert(exclude, caster.Character)
	end
	local cableFolder = Workspace:FindFirstChild("GrappleCablePool")
	if cableFolder then
		table.insert(exclude, cableFolder)
	end
	params.FilterDescendantsInstances = exclude

	local hit = Workspace:Raycast(origin, delta, params)
	if not hit then
		return true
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
			if char and hum and hrp and hum.Health > 0 then
				return char, hum, hrp
			end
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
				if not targetPlr or canDamagePlayer(caster, targetPlr) then
					return m, hum, hrp
				end
			end
		end
	end
	return nil, nil, nil
end

local function applyDamageWithGuardChip(attacker: Player, hum: Humanoid, targetModel: Model, rawDamage: number, guardChip: boolean, moveLabel: string)
	local blocking = targetModel:GetAttribute("IsBlocking") == true
	local finalDmg = if blocking then (if guardChip then rawDamage * 0.35 else rawDamage * 0.1) else rawDamage
	local enemyAISvc = getEnemyAIServer()
	local enemyInst = if enemyAISvc and type(enemyAISvc.getEnemyFromModel) == "function"
		then enemyAISvc.getEnemyFromModel(targetModel)
		else nil
	if enemyInst and type(enemyAISvc.damageEnemy) == "function" then
		enemyAISvc.damageEnemy(enemyInst, attacker, finalDmg, "weapon:tingen_harbor_grapple", false, moveLabel)
	else
		hum:TakeDamage(finalDmg)
	end
end

function GrappleService.init(sessionGetter: ((Player) -> any)?)
	if initialized then
		return
	end
	initialized = true
	getSessionFn = sessionGetter

	local castEv = Remotes.getEvent("GrappleCast")
	local syncEv = Remotes.getEvent("GrappleSync")

	Players.PlayerRemoving:Connect(function(plr: Player)
		cooldowns[plr.UserId] = nil
	end)

	castEv.OnServerEvent:Connect(function(player: Player, payload: any)
		if type(payload) ~= "table" then
			return
		end
		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not hrp then
			return
		end

		local action = payload.action
		local targetPos = payload.targetPos
		local now = os.clock()
		local bucket = getCooldownBucket(player.UserId)

		if action == "SwingEnd" then
			local cdSvc = getAbilityCooldownService()
			if cdSvc and type(cdSvc.commitPostUse) == "function" then
				cdSvc.commitPostUse(player, "Weapon_Grapple_Swing", GrappleConfig.m1.cooldown)
			end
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

		-- Server ownership & equip verification
		local session = if getSessionFn then getSessionFn(player) else nil
		if getSessionFn then
			if not session or not session.profile then
				return
			end
			if session.profile.ownedGrapple ~= true or session.profile.equippedWeapon ~= GrappleConfig.id then
				return
			end
		end

		if typeof(targetPos) ~= "Vector3" then
			return
		end

		local dist = (targetPos - hrp.Position).Magnitude
		if dist > GrappleConfig.serverMaxRange then
			return
		end

		-- Server line-of-sight verification (±6 stud tolerance for moving targets)
		if not hasLineOfSight(player, hrp.Position, targetPos) then
			return
		end

		local cdSvc = getAbilityCooldownService()

		if action == "SwingStart" then
			if cdSvc and type(cdSvc.beginUse) == "function" then
				if not cdSvc.beginUse(player, "Weapon_Grapple_Swing") then
					return
				end
			else
				if (now - bucket.m1) < GrappleConfig.m1.cooldown * 0.75 then
					return
				end
				bucket.m1 = now
			end
			player:SetAttribute("GrappleGraceUntil", Workspace:GetServerTimeNow() + GrappleConfig.m1.seawaterRescueGraceSec)
			syncEv:FireAllClients({
				casterUserId = player.UserId,
				action = "SwingStart",
				originPos = hrp.Position,
				targetPos = targetPos,
				active = true,
			})

		elseif action == "ZipBlitz" then
			if cdSvc and type(cdSvc.beginUse) == "function" then
				if not cdSvc.beginUse(player, "Weapon_Grapple_Z") then
					return
				end
			else
				if (now - bucket.z) < GrappleConfig.zMove.cooldown then
					return
				end
			end
			if session and type(session.energy) == "number" then
				if session.energy < GrappleConfig.zMove.energyCost then
					if cdSvc and type(cdSvc.cancelUse) == "function" then
						cdSvc.cancelUse(player, "Weapon_Grapple_Z")
					end
					return
				end
				session.energy -= GrappleConfig.zMove.energyCost
			end
			bucket.z = now
			player:SetAttribute("GrappleGraceUntil", Workspace:GetServerTimeNow() + GrappleConfig.m1.seawaterRescueGraceSec)

			local bonus = getForgeSavantMultiplier(player)
			local swordMult = 1.0
			local splitBonus = 0.0
			local m1ModBonus = 0.0
			if session and session.profile then
				if session.profile.stats then
					local okD, derived = pcall(StatConfig.computeDerived, session.profile.stats)
					if okD and derived and typeof(derived.swordMult) == "number" then
						swordMult = derived.swordMult
					end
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
				active = true,
			})

			-- Delay [Z] damage by travel time and commit post-use cooldown on arrival
			task.delay(travelTime, function()
				if not player.Parent then
					return
				end
				if cdSvc and type(cdSvc.commitPostUse) == "function" then
					cdSvc.commitPostUse(player, "Weapon_Grapple_Z", GrappleConfig.zMove.cooldown)
				end
				local curChar = player.Character
				local curHrp = curChar and curChar:FindFirstChild("HumanoidRootPart") :: BasePart?
				if not curHrp then
					return
				end
				local targetModel, hum, targetHrp = resolveTargetHumanoid(player, targetPos, targetUserId, 14)
				if targetModel and hum and targetHrp then
					if (curHrp.Position - targetHrp.Position).Magnitude <= 22 then
						applyDamageWithGuardChip(player, hum, targetModel, dmg, false, "Zip-Blitz")
					end
				end
			end)

			task.delay(math.max(0.45, travelTime + 0.1), function()
				if player.Parent then
					syncEv:FireAllClients({
						casterUserId = player.UserId,
						action = "SwingEnd",
						originPos = hrp.Position,
						targetPos = targetPos,
						active = false,
					})
				end
			end)

		elseif action == "SkySlam" then
			if dist > GrappleConfig.xMove.antiAirYankRange + 8 then
				return
			end
			if session and session.profile then
				local curMas = (session.profile.masteryArchive and session.profile.masteryArchive["weapon:" .. GrappleConfig.id]) or 1
				if curMas < GrappleConfig.xMove.masteryUnlock then
					return
				end
			end
			if cdSvc and type(cdSvc.beginUse) == "function" then
				if not cdSvc.beginUse(player, "Weapon_Grapple_X") then
					return
				end
			else
				if (now - bucket.x) < GrappleConfig.xMove.cooldown then
					return
				end
			end
			if session and type(session.energy) == "number" then
				if session.energy < GrappleConfig.xMove.energyCost then
					if cdSvc and type(cdSvc.cancelUse) == "function" then
						cdSvc.cancelUse(player, "Weapon_Grapple_X")
					end
					return
				end
				session.energy -= GrappleConfig.xMove.energyCost
			end
			bucket.x = now
			player:SetAttribute("GrappleGraceUntil", Workspace:GetServerTimeNow() + GrappleConfig.m1.seawaterRescueGraceSec)

			local bonus = getForgeSavantMultiplier(player)
			local swordMult = 1.0
			local splitBonus = 0.0
			local m1ModBonus = 0.0
			if session and session.profile then
				if session.profile.stats then
					local okD, derived = pcall(StatConfig.computeDerived, session.profile.stats)
					if okD and derived and typeof(derived.swordMult) == "number" then
						swordMult = derived.swordMult
					end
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
			local targetModel, hum, targetHrp = resolveTargetHumanoid(player, targetPos, payload.targetUserId, 14)
			if targetModel and hum and targetHrp then
				-- Anti-air yank downward slam
				targetHrp.AssemblyLinearVelocity = Vector3.new(0, -88, 0)
				applyDamageWithGuardChip(player, hum, targetModel, dmg, GrappleConfig.xMove.guardChip, "Sky-Slam")
			end
			if cdSvc and type(cdSvc.commitPostUse) == "function" then
				cdSvc.commitPostUse(player, "Weapon_Grapple_X", GrappleConfig.xMove.cooldown)
			end

			syncEv:FireAllClients({
				casterUserId = player.UserId,
				action = "SkySlam",
				originPos = hrp.Position,
				targetPos = targetPos,
				active = true,
			})
			task.delay(0.45, function()
				if player.Parent then
					syncEv:FireAllClients({
						casterUserId = player.UserId,
						action = "SwingEnd",
						originPos = hrp.Position,
						targetPos = targetPos,
						active = false,
					})
				end
			end)
		end
	end)
end

return GrappleService
