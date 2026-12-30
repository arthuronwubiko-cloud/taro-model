--!strict
-- Boat Boarding, Combat, Repairs, Ship Mods & Maritime Anti-Cheese Helpers
-- Extracted from BoatService.luau so both modules remain cleanly under 1,100 LOC.
-- Enforces:
--   * 12.0s OOC 0 V| deck repair + 5.0s recall lock
--   * Owner/ally/crew auth, dealer dock proximity on claimTimberPatchKit, Health > 0 on deckhandPatchPlank
--   * All 6 SHIP_MODS statDelta fields (ramDamageMult, hullHpBonusPct, stormSpeedBonus,
--     crosswindDragMult, fogVisibilityBonus, hazardDetectRange)
--   * Dock-berth OverlapParams AABB shift + live wave-Y spawn
--   * DockedHull Safe-Zone CollisionGroup (pcall-guarded PhysicsService)
--   * Wake repulsion (> 65% speed & > 40% HP)
--   * Swimming non-morph skill lock helper
--   * 1.0x / 1.5x / 2.0x warship hull weak-points

local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GerstnerWaveField = require(Shared:WaitForChild("GerstnerWaveField"))
local Islands = require(Shared:WaitForChild("Islands"))
local NavalVesselRegistry = require(Shared:WaitForChild("NavalVesselRegistry"))
local SeaWeatherConfig = require(Shared:WaitForChild("SeaWeatherConfig"))

local ProceduralShipBuilder: any = nil
do
	local psbMod = Shared:FindFirstChild("ProceduralShipBuilder")
	if psbMod then
		local ok, mod = pcall(require, psbMod)
		if ok then ProceduralShipBuilder = mod end
	end
end

local NavalCargoAndModsConfig: any = nil
do
	local cfgMod = Shared:FindFirstChild("NavalCargoAndModsConfig")
	if cfgMod then
		local ok, mod = pcall(require, cfgMod)
		if ok then NavalCargoAndModsConfig = mod end
	end
end

local RemoteSanitizer: any = nil
do
	local rsMod = Shared:FindFirstChild("RemoteSanitizer")
	if rsMod then
		local ok, mod = pcall(require, rsMod)
		if ok then RemoteSanitizer = mod end
	end
end

local BoatBoardingAndCombat = {}

BoatBoardingAndCombat.REPAIR_OUT_OF_COMBAT_SEC = 12.0
BoatBoardingAndCombat.RECALL_COMBAT_LOCK_SEC = 5.0
BoatBoardingAndCombat.DECKHAND_PATCH_COOLDOWN_SEC = 2.5
BoatBoardingAndCombat.DECKHAND_PATCH_RANGE_STUDS = 48
BoatBoardingAndCombat.DECKHAND_PATCH_RESTORE_PCT = 0.18
BoatBoardingAndCombat.DECKHAND_PATCH_KIT_MAX = 5
BoatBoardingAndCombat.DEALER_DOCK_PROXIMITY_STUDS = 60
BoatBoardingAndCombat.WAKE_SPEED_RATIO_THRESHOLD = 0.65
BoatBoardingAndCombat.WAKE_HP_RATIO_THRESHOLD = 0.40
BoatBoardingAndCombat.DOCKED_HULL_GROUP = "DockedHull"
BoatBoardingAndCombat.MOTION_RIG_HZ = 120
BoatBoardingAndCombat.MOTION_RIG_DT = 1 / 120

local CANNON_GRAVITY = Vector3.new(0, -30, 0)
local CANNON_MAX_FLIGHT = 2.8

local deckhandPatchCooldowns: { [number]: number } = {}
local deckhandPatchKits: { [number]: number } = {}
local dockedGroupReady = false

local function ensureDockedHullGroup()
	if dockedGroupReady then return end
	dockedGroupReady = true
	pcall(function()
		PhysicsService:RegisterCollisionGroup(BoatBoardingAndCombat.DOCKED_HULL_GROUP)
		PhysicsService:CollisionGroupSetCollidable(BoatBoardingAndCombat.DOCKED_HULL_GROUP, BoatBoardingAndCombat.DOCKED_HULL_GROUP, false)
	end)
end

function BoatBoardingAndCombat.applyDockedHullCollisionGroup(boat: Model, inSafeHarbor: boolean)
	ensureDockedHullGroup()
	local targetGroup = if inSafeHarbor then BoatBoardingAndCombat.DOCKED_HULL_GROUP else "Default"
	boat:SetAttribute("CollisionGroupState", targetGroup)
	pcall(function()
		for _, desc in ipairs(boat:GetDescendants()) do
			if desc:IsA("BasePart") then desc.CollisionGroup = targetGroup end
		end
	end)
end

local function isFinite(v: unknown): boolean
	local rs = RemoteSanitizer
	local fn = if type(rs) == "table" then (rs :: { isFiniteNumber: ((unknown) -> boolean)? }).isFiniteNumber else nil
	if type(fn) == "function" then return fn(v) end
	return type(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge
end

local function withTxLock(userId: number, txName: string, fn: () -> (boolean, string)): (boolean, string)
	local rs = RemoteSanitizer
	local lockFn = if type(rs) == "table" then (rs :: { withPlayerTxLock: ((number, string, () -> (boolean, string)) -> (boolean, boolean, string))? }).withPlayerTxLock else nil
	if type(lockFn) == "function" then
		local okLock, a, b = lockFn(userId, txName, fn)
		if not okLock then return false, "Transaction busy" end
		return a == true, if type(b) == "string" then b else ""
	end
	return fn()
end

local function lazyService(name: string): { [string]: unknown }?
	local parent = script.Parent
	if not parent then return nil end
	local mod = parent:FindFirstChild(name)
	if not mod then return nil end
	local ok, svc = pcall(require, mod)
	if ok and type(svc) == "table" then return svc :: { [string]: unknown } end
	return nil
end

local function getServiceFn<T>(svc: { [string]: unknown }?, key: string): T?
	if not svc then return nil end
	local member = svc[key]
	if type(member) == "function" then return member :: any end
	return nil
end

function BoatBoardingAndCombat.isSwimmingNonMorphLocked(player: Player): boolean
	local char = player.Character
	if not char then return false end
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not hum then return false end
	local hrp = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local isMorph = player:GetAttribute("ActiveMorph") == true or char:GetAttribute("IsBeastMorph") == true
	if isMorph then return false end
	local inWater = false
	pcall(function() inWater = hum:GetState() == Enum.HumanoidStateType.Swimming end)
	if not inWater and hrp and not hum.SeatPart then inWater = hrp.Position.Y <= (Islands.OCEAN_Y + 0.5) end
	return inWater
end

-- Warship Hull Weak-Point Multiplier:
--   * 2.0x magazine / powder-keg midship low-deck hit
--   * 1.5x stern rudder hit
--   * 1.0x standard broadside hit
function BoatBoardingAndCombat.computeHullWeakPointMult(targetBoat: Model, hitPos: Vector3): (number, string)
	local hull = targetBoat.PrimaryPart
	if not hull then return 1.0, "broadside" end
	local rel = hull.CFrame:PointToObjectSpace(hitPos)
	local halfL = math.max(1.0, hull.Size.Z * 0.5)
	local normZ = rel.Z / halfL
	-- Stern rudder section (+Z aft)
	if normZ >= 0.58 then return 1.5, "stern" end
	-- Magazine / powder-keg amidships near waterline
	if math.abs(normZ) <= 0.22 and math.abs(rel.Y) <= math.max(1.8, hull.Size.Y * 0.55) then return 2.0, "magazine" end
	return 1.0, "broadside"
end

-- Wake Repulsion between active ships (> 65% speed & > 40% HP)
function BoatBoardingAndCombat.applyWakeRepulsion(sourceBoat: Model, targetBoat: Model, sourceSpeedRatio: number, sourceHpRatio: number): boolean
	if sourceBoat == targetBoat then return false end
	if sourceSpeedRatio <= BoatBoardingAndCombat.WAKE_SPEED_RATIO_THRESHOLD or sourceHpRatio <= BoatBoardingAndCombat.WAKE_HP_RATIO_THRESHOLD then return false end
	local srcHull = sourceBoat.PrimaryPart
	local dstHull = targetBoat.PrimaryPart
	if not srcHull or not dstHull then return false end
	local delta = dstHull.Position - srcHull.Position
	local flat = Vector3.new(delta.X, 0, delta.Z)
	local dist = flat.Magnitude
	if dist < 1.0 or dist > 38.0 then return false end
	local pushDir = flat.Unit
	local strength = (1.0 - dist / 38.0) * 14.0 * sourceSpeedRatio
	pcall(function()
		if not dstHull.Anchored then
			dstHull.AssemblyLinearVelocity += pushDir * strength
		end
	end)
	return true
end

-- Dock-berth OverlapParams AABB shift + live GerstnerWaveField wave-Y spawn
function BoatBoardingAndCombat.findClearDockBerth(baseSpawnCF: CFrame, hullLength: number, hullBeam: number, excludeBoats: { Model }): CFrame
	local basePos = baseSpawnCF.Position
	local rot = baseSpawnCF - basePos
	local rightVec = baseSpawnCF.RightVector
	local shifts = { 0, 1, -1, 2, -2, 3, -3 }
	local stepDist = math.max(18.0, hullBeam * 1.45 + 6.0)
	local boxSize = Vector3.new(math.max(8, hullBeam * 1.15), 10, math.max(14, hullLength * 1.15))

	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	local liveBoatsFolder = Workspace:FindFirstChild("SpawnedBoats")
	params.FilterDescendantsInstances = if liveBoatsFolder then { liveBoatsFolder } else {}

	local chosenPos = basePos
	for _, sIdx in ipairs(shifts) do
		local cand = basePos + rightVec * (sIdx * stepDist)
		local occupied = false
		local okOv, hits = pcall(function() return Workspace:GetPartBoundsInBox(CFrame.new(cand) * rot, boxSize, params) end)
		if okOv and hits then
			for _, part in ipairs(hits) do
				local m = part:FindFirstAncestorOfClass("Model")
				if m and m:GetAttribute("BoatTierId") ~= nil then
					local skip = false
					for _, ex in ipairs(excludeBoats) do
						if ex == m then
							skip = true
							break
						end
					end
					if not skip then
						occupied = true
						break
					end
				end
			end
		end
		if not occupied then
			chosenPos = cand
			break
		end
	end

	local nowT = Workspace:GetServerTimeNow()
	local weather = SeaWeatherConfig.sampleWeatherAt(chosenPos, nowT)
	local waveY = GerstnerWaveField.sampleHeight(chosenPos.X, chosenPos.Z, nowT, weather.cell.swellMult)
	local targetPos = Vector3.new(chosenPos.X, waveY + 1.4, chosenPos.Z)
	local okMul, outCF = pcall(function() return CFrame.new(targetPos) * rot end)
	if okMul and outCF ~= nil and (outCF :: any).Position ~= nil then return outCF end
	return CFrame.new(targetPos)
end

function BoatBoardingAndCombat.canDamageTarget(attacker: Player?, target: Instance): boolean
	if not attacker then return true end
	if not target:IsA("Model") then return true end
	local targetPlayer = Players:GetPlayerFromCharacter(target)
	if not targetPlayer then return true end
	if targetPlayer == attacker then return false end
	local allySvc = lazyService("AllyService")
	local canDmgFn = getServiceFn(allySvc, "canDamage") :: ((Player, Player) -> boolean)?
	if canDmgFn then
		local ok, allowed = pcall(canDmgFn, attacker, targetPlayer)
		if ok then return allowed == true end
	end
	return true
end

function BoatBoardingAndCombat.updateHullBillboard(boat: Model, hp: number, maxHp: number, vesselName: string)
	local hull = boat.PrimaryPart
	if not hull then return end
	local bb = hull:FindFirstChild("HullHpBillboard") :: BillboardGui?
	if not bb then return end
	local ratio = math.clamp(hp / math.max(1, maxHp), 0, 1)
	bb.Enabled = hp < maxHp and hp > 0
	local bg = bb:FindFirstChild("BarBg")
	if bg then
		local fill = bg:FindFirstChild("Fill") :: Frame?
		if fill then
			fill.Size = UDim2.new(ratio, 0, 1, 0)
			fill.BackgroundColor3 = if ratio > 0.5 then Color3.fromRGB(78, 198, 122) elseif ratio > 0.25 then Color3.fromRGB(214, 178, 62) else Color3.fromRGB(208, 68, 68)
		end
	end
	local label = bb:FindFirstChild("HpLabel") :: TextLabel?
	if label then
		label.Text = string.format("%s %d/%d", vesselName, math.max(0, math.floor(hp)), math.floor(maxHp))
		label.TextStrokeTransparency = 1
	end
end

function BoatBoardingAndCombat.ejectAllSeatsSafely(boat: Model)
	for _, inst in ipairs(boat:GetDescendants()) do
		if inst:IsA("Seat") or inst:IsA("VehicleSeat") then
			local occ = inst.Occupant
			if occ then
				occ.Sit = false
				local char = occ.Parent
				local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
				if hrp and hrp.Position.Y < Islands.OCEAN_Y + 3 then hrp.CFrame = CFrame.new(hrp.Position.X, Islands.OCEAN_Y + 5.5, hrp.Position.Z) end
			end
			inst.Disabled = true
		end
	end
end

function BoatBoardingAndCombat.isPlayerInGunnerSeat(player: Player, boat: Model): boolean
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local seat = hum and hum.SeatPart
	if seat and seat:IsDescendantOf(boat) and seat:GetAttribute("IsGunnerSeat") == true then return true end
	return false
end

function BoatBoardingAndCombat.isAuthorizedForBoat(player: Player, boat: Model): boolean
	local ownerId = tonumber(boat:GetAttribute("OwnerUserId")) or 0
	if ownerId == 0 or ownerId == player.UserId then return true end
	local socSvc = lazyService("SocialCodexService")
	local areAlliesFn = getServiceFn(socSvc, "areAllies") :: ((number, number) -> boolean)?
	local sameCrewFn = getServiceFn(socSvc, "isInSameCrew") :: ((number, number) -> boolean)?
	if areAlliesFn then
		local ok, res = pcall(areAlliesFn, player.UserId, ownerId)
		if ok and res == true then return true end
	end
	if sameCrewFn then
		local ok, res = pcall(sameCrewFn, player.UserId, ownerId)
		if ok and res == true then return true end
	end
	local ownerPlr = Players:GetPlayerByUserId(ownerId)
	if ownerPlr then
		local pCrew = player:GetAttribute("CrewId")
		if pCrew ~= nil and pCrew ~= "" and ownerPlr:GetAttribute("CrewId") == pCrew then return true end
	end
	return false
end

function BoatBoardingAndCombat.getSeatedOrNearbyBoat(player: Player, activeBoats: { Model }): Model?
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local seat = hum and hum.SeatPart
	if seat then
		local bm = seat:FindFirstAncestorOfClass("Model")
		if bm and bm:GetAttribute("BoatTierId") ~= nil and BoatBoardingAndCombat.isAuthorizedForBoat(player, bm) then return bm end
	end
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp then return nil end
	local best: Model? = nil
	local bestD = 52
	for _, b in ipairs(activeBoats) do
		if b.Parent and b.PrimaryPart and b:GetAttribute("Sinking") ~= true and BoatBoardingAndCombat.isAuthorizedForBoat(player, b) then
			local d = (b.PrimaryPart.Position - hrp.Position).Magnitude
			if d < bestD then
				bestD = d
				best = b
			end
		end
	end
	return best
end

function BoatBoardingAndCombat.launchTurretProjectile(
	attacker: Player?,
	origin: Vector3,
	dir: Vector3,
	sourceBoat: Model?,
	turretId: string,
	ammoId: string,
	activeBoats: { Model },
	damagedModels: { [Model]: number },
	getSessionFn: (Player) -> any?,
	applyHullDamageFn: (Model, number, Player?, boolean?, boolean?) -> boolean
)
	local tDef = NavalVesselRegistry.getTurret(turretId)
	local ammo = NavalVesselRegistry.getAmmo(ammoId)
	local session = if attacker then getSessionFn(attacker) else nil

	local cannonMult = if sourceBoat then ((sourceBoat:GetAttribute("CannonDmgMult") :: number?) or 1.0) else 1.0
	local auraBonus = if session and session.auraActive then 1.15 else 1.0
	local pathwayBonus = if session and session.profile and session.profile.activePathwayId then 1.10 else 1.0
	local totalMult = cannonMult * auraBonus * pathwayBonus

	local hullDmg = tDef.baseDamage * ammo.hullDmgMult * totalMult
	local crewDmg = tDef.baseDamage * ammo.crewDmgMult * totalMult
	local pellets = math.max(1, tDef.pelletCount + ammo.pelletBonus)
	local isChain = ammo.id == "Chain"
	local baseDir = if dir.Magnitude > 0.01 then dir.Unit else Vector3.new(0, 0, -1)

	for pIdx = 1, pellets do
		local spreadRad = math.rad(ammo.spreadDeg * (if pIdx == 1 then 0.25 else 1.0))
		local yawJitter = (math.random() - 0.5) * 2 * spreadRad
		local pitchJitter = (math.random() - 0.5) * spreadRad
		local shotDir = (CFrame.lookAt(Vector3.zero, baseDir) * CFrame.Angles(pitchJitter, yawJitter, 0)).LookVector

		local ball = Instance.new("Part")
		ball.Name = "NavalShell_" .. tDef.id
		ball.Shape = Enum.PartType.Ball
		ball.Size = if tDef.id == "ArmillaryMortar" then Vector3.new(1.8, 1.8, 1.8) else Vector3.new(1.2, 1.2, 1.2)
		ball.Color = if tDef.id == "TeslaRailLance" then Color3.fromRGB(78, 194, 214) else ammo.accentColor
		ball.Material = if tDef.id == "TeslaRailLance" then Enum.Material.Glass else Enum.Material.Metal
		ball.Transparency = if tDef.id == "TeslaRailLance" then 0.2 else 0
		ball.Anchored = true
		ball.CanCollide = false
		ball.CastShadow = false
		ball.Position = origin
		ball.Parent = Workspace

		local pos = origin
		local hullVel = if sourceBoat and sourceBoat.PrimaryPart then sourceBoat.PrimaryPart.AssemblyLinearVelocity else Vector3.zero
		local arcLift = if tDef.id == "ArmillaryMortar" then 26 else 7
		local vel = hullVel * 0.35 + shotDir * tDef.projectileSpeed + Vector3.new(0, arcLift, 0)
		local startTick = os.clock()

		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		local exclude: { Instance } = { ball }
		if sourceBoat then table.insert(exclude, sourceBoat) end
		if attacker and attacker.Character then table.insert(exclude, attacker.Character) end
		params.FilterDescendantsInstances = exclude

		local conn: RBXScriptConnection? = nil
		conn = RunService.Heartbeat:Connect(function(dt: number)
			if (os.clock() - startTick) >= CANNON_MAX_FLIGHT or not ball.Parent then
				if conn then conn:Disconnect() end
				if ball.Parent then ball:Destroy() end
				return
			end
			local step = vel * dt
			local hit = Workspace:Raycast(pos, step, params)
			vel += CANNON_GRAVITY * dt
			pos += step
			ball.Position = pos

			if hit or pos.Y <= Islands.OCEAN_Y then
				if conn then conn:Disconnect() end
				local impactPos = if hit then hit.Position else pos
				if ball.Parent then ball:Destroy() end

				local blast = Instance.new("Part")
				blast.Name = "NavalSplash"
				blast.Shape = Enum.PartType.Ball
				blast.Size = Vector3.new(2.2, 2.2, 2.2)
				blast.Color = if hit then Color3.fromRGB(214, 152, 68) else Color3.fromRGB(154, 204, 216)
				blast.Material = Enum.Material.Glass
				blast.Transparency = 0.34
				blast.Anchored = true
				blast.CanCollide = false
				blast.CastShadow = false
				blast.Position = impactPos
				blast.Parent = Workspace
				task.delay(0.32, function()
					if blast.Parent then blast:Destroy() end
				end)

				local splashR = tDef.splashRadius
				local lagSvc = lazyService("LagCompService")

				-- 1. Damage hostile player vessels with 1x / 1.5x / 2x hull weak-point multiplier
				for _, otherBoat in ipairs(activeBoats) do
					if otherBoat ~= sourceBoat and otherBoat.PrimaryPart then
						local otherVessel = NavalVesselRegistry.get((otherBoat:GetAttribute("BoatTierId") :: string?) or "Ship_Dinghy")
						local hitRadius = splashR + math.max(8, otherVessel.hullLength * 0.5)
						if (otherBoat.PrimaryPart.Position - impactPos).Magnitude <= hitRadius then
							local wpMult = BoatBoardingAndCombat.computeHullWeakPointMult(otherBoat, impactPos)
							applyHullDamageFn(otherBoat, (hullDmg / pellets) * wpMult, attacker, isChain, false)
							if tDef.rudderStallSec > 0 then otherBoat:SetAttribute("RudderSlowUntil", os.clock() + tDef.rudderStallSec) end
						end
					end
				end

				-- 2. Damage humanoid SeaDangerService enemy fleet hulls
				local sdSvc = lazyService("SeaDangerService")
				local dmgPatrolsFn = getServiceFn(sdSvc, "damagePatrolsInRadius") :: ((Vector3, number, number, Player?) -> boolean)?
				if dmgPatrolsFn then dmgPatrolsFn(impactPos, splashR + 10, hullDmg / pellets, attacker) end

				-- 3. Splash damage to hostile humanoids (200ms LagComp for PvP targets)
				local enemyAISvc = lazyService("EnemyAIServer")
				local getEnemyFn = getServiceFn(enemyAISvc, "getEnemyFromModel") :: ((Model) -> unknown)?
				local dmgEnemyFn = getServiceFn(enemyAISvc, "damageEnemy") :: ((unknown, Player, number, string, boolean, string) -> ())?
				local validateSphereFn = getServiceFn(lagSvc, "validateHitSphere") :: ((Player, Player, Vector3, number) -> boolean)?
				local hitThisBlast: { [Model]: boolean } = {}
				for _, inst in ipairs(Workspace:GetPartBoundsInRadius(impactPos, splashR)) do
					local m = inst:FindFirstAncestorOfClass("Model")
					if m and not hitThisBlast[m] then
						local hum = m:FindFirstChildOfClass("Humanoid")
						if hum and hum.Health > 0 and BoatBoardingAndCombat.canDamageTarget(attacker, m) then
							local tp = Players:GetPlayerFromCharacter(m)
							if tp and attacker and validateSphereFn then
								local ok, valid = pcall(validateSphereFn, attacker, tp, impactPos, splashR + 6)
								if ok and not valid then continue end
							end
							hitThisBlast[m] = true
							damagedModels[m] = os.clock()
							local enemyInst = if attacker and getEnemyFn then getEnemyFn(m) else nil
							if attacker and enemyInst and dmgEnemyFn then
								dmgEnemyFn(enemyInst, attacker, crewDmg / pellets, "cannon:naval", false, ammo.name)
							else
								hum:TakeDamage(crewDmg / pellets)
							end
							if tDef.grapplePull and attacker and attacker.Character and attacker.Character.PrimaryPart then
								local mRoot = m.PrimaryPart
								if mRoot and not mRoot.Anchored then
									local pullDir = (attacker.Character.PrimaryPart.Position - mRoot.Position)
									if pullDir.Magnitude > 1 then mRoot.AssemblyLinearVelocity = pullDir.Unit * 55 + Vector3.new(0, 14, 0) end
								end
							end
						end
					end
				end
				table.clear(hitThisBlast)
			end
		end)
	end
end

function BoatBoardingAndCombat.handleRepair(player: Player, boat: Model, damagedModels: { [Model]: number }, notifyFn: (Player, string, Color3?) -> ())
	if boat:GetAttribute("Sinking") == true then return end
	local hp = (boat:GetAttribute("HullHp") :: number?) or 0
	local maxHp = (boat:GetAttribute("MaxHullHp") :: number?) or 100
	if hp >= maxHp then
		notifyFn(player, "Hull is already at 100% integrity.", Color3.fromRGB(148, 204, 164))
		return
	end
	local lastDmg = (boat:GetAttribute("LastDamageTick") :: number?) or 0
	if (os.clock() - lastDmg) < BoatBoardingAndCombat.REPAIR_OUT_OF_COMBAT_SEC then
		notifyFn(player, string.format("Cannot repair in combat! Wait %ds after last hit.", BoatBoardingAndCombat.REPAIR_OUT_OF_COMBAT_SEC), Color3.fromRGB(214, 152, 76))
		return
	end
	local vessel = NavalVesselRegistry.get((boat:GetAttribute("BoatTierId") :: string?) or "Ship_Dinghy")
	boat:SetAttribute("HullHp", maxHp)
	damagedModels[boat] = nil
	BoatBoardingAndCombat.updateHullBillboard(boat, maxHp, maxHp, vessel.name)
	notifyFn(player, string.format("%s repaired to 100%% (0 V| — Free Deck Repair)!", vessel.name), Color3.fromRGB(108, 212, 148))
end

local function isPlayerNearAnyDock(player: Player, maxDist: number): boolean
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp then return false end
	local nearest = Islands.getNearestIsland(hrp.Position)
	if not nearest then return false end
	local dockPos = Islands.getDockPosition(nearest)
	if (hrp.Position - dockPos).Magnitude <= maxDist then return true end
	local dx = hrp.Position.X - nearest.center.X
	local dz = hrp.Position.Z - nearest.center.Z
	return math.sqrt(dx * dx + dz * dz) <= (nearest.radius + maxDist)
end

function BoatBoardingAndCombat.ensureStarterKits(player: Player)
	if deckhandPatchKits[player.UserId] == nil then
		deckhandPatchKits[player.UserId] = BoatBoardingAndCombat.DECKHAND_PATCH_KIT_MAX
		player:SetAttribute("TimberPatchKits", BoatBoardingAndCombat.DECKHAND_PATCH_KIT_MAX)
	end
end

function BoatBoardingAndCombat.claimTimberPatchKit(player: Player, notifyFn: (Player, string, Color3?) -> ()): (boolean, string)
	local okTx, msg = withTxLock(player.UserId, "ClaimPatchKit", function(): (boolean, string)
		if not isPlayerNearAnyDock(player, BoatBoardingAndCombat.DEALER_DOCK_PROXIMITY_STUDS) then return false, "Visit a Boat Dealer at a harbor dock (within 60 studs) to claim Timber Patch Kits." end
		local kits = deckhandPatchKits[player.UserId] or 0
		if kits >= BoatBoardingAndCombat.DECKHAND_PATCH_KIT_MAX then return false, string.format("Timber Patch Kits full (%d/%d).", kits, BoatBoardingAndCombat.DECKHAND_PATCH_KIT_MAX) end
		deckhandPatchKits[player.UserId] = BoatBoardingAndCombat.DECKHAND_PATCH_KIT_MAX
		player:SetAttribute("TimberPatchKits", BoatBoardingAndCombat.DECKHAND_PATCH_KIT_MAX)
		return true, string.format("Claimed %d free Timber Patch Kits from Boat Dealer!", BoatBoardingAndCombat.DECKHAND_PATCH_KIT_MAX)
	end)
	notifyFn(player, msg, if okTx then Color3.fromRGB(108, 212, 148) else Color3.fromRGB(214, 178, 96))
	return okTx, msg
end

function BoatBoardingAndCombat.getTimberPatchKits(userId: number): number return deckhandPatchKits[userId] or 0 end

function BoatBoardingAndCombat.deckhandPatchPlank(player: Player, boat: Model, notifyFn: (Player, string, Color3?) -> ()): (boolean, string)
	local okTx, msg = withTxLock(player.UserId, "DeckhandPatch", function(): (boolean, string)
		local char = player.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if not hum or hum.Health <= 0 then return false, "Cannot patch planks while defeated." end
		if boat:GetAttribute("Sinking") == true then return false, "Ship is already sinking!" end
		local now = os.clock()
		local readyAt = deckhandPatchCooldowns[player.UserId] or 0
		if now < readyAt then return false, string.format("Plank patch on cooldown (%.1fs).", readyAt - now) end
		local hull = boat.PrimaryPart
		local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not hull or not hrp or (hrp.Position - hull.Position).Magnitude > BoatBoardingAndCombat.DECKHAND_PATCH_RANGE_STUDS then return false, "Move closer to the hull to patch planks." end
		local hp = (boat:GetAttribute("HullHp") :: number?) or 0
		local maxHp = (boat:GetAttribute("MaxHullHp") :: number?) or 100
		if hp >= maxHp then return false, "Hull is already at 100% integrity." end
		local kits = deckhandPatchKits[player.UserId] or 0
		if kits <= 0 then return false, "Need a free Timber Patch Kit from any Boat Dealer!" end
		deckhandPatchKits[player.UserId] = kits - 1
		player:SetAttribute("TimberPatchKits", kits - 1)
		deckhandPatchCooldowns[player.UserId] = now + BoatBoardingAndCombat.DECKHAND_PATCH_COOLDOWN_SEC
		local restore = math.max(1, math.floor(maxHp * BoatBoardingAndCombat.DECKHAND_PATCH_RESTORE_PCT + 0.5))
		local nextHp = math.min(maxHp, hp + restore)
		boat:SetAttribute("HullHp", nextHp)
		local vessel = NavalVesselRegistry.get((boat:GetAttribute("BoatTierId") :: string?) or "Ship_Dinghy")
		BoatBoardingAndCombat.updateHullBillboard(boat, nextHp, maxHp, vessel.name)
		return true, string.format("Plank patched! +%d HP (%d/%d kits left)", nextHp - hp, kits - 1, BoatBoardingAndCombat.DECKHAND_PATCH_KIT_MAX)
	end)
	notifyFn(player, msg, if okTx then Color3.fromRGB(108, 212, 148) else Color3.fromRGB(214, 152, 76))
	return okTx, msg
end

function BoatBoardingAndCombat.clearDeckhandState(userId: number)
	deckhandPatchCooldowns[userId] = nil
	deckhandPatchKits[userId] = nil
end

function BoatBoardingAndCombat.getShipModStats(boatModel: Model): {
	ramDamageMult: number,
	hullHpBonusPct: number,
	stormSpeedBonus: number,
	crosswindDragMult: number,
	fogVisibilityBonus: number,
	hazardDetectRange: number,
}
	return {
		ramDamageMult = (boatModel:GetAttribute("RamDamageMult") :: number?) or 1.0,
		hullHpBonusPct = (boatModel:GetAttribute("HullHpBonusPct") :: number?) or 0.0,
		stormSpeedBonus = (boatModel:GetAttribute("StormSpeedBonusMod") :: number?) or 0.0,
		crosswindDragMult = (boatModel:GetAttribute("CrosswindDragMult") :: number?) or 1.0,
		fogVisibilityBonus = (boatModel:GetAttribute("FogVisibilityBonus") :: number?) or 0.0,
		hazardDetectRange = (boatModel:GetAttribute("HazardDetectRange") :: number?) or 0,
	}
end

function BoatBoardingAndCombat.applyShipMod(boatModel: Model, slot: string, modId: string?): boolean
	local applied = true
	if ProceduralShipBuilder and type(ProceduralShipBuilder.applyShipMod) == "function" then
		local ok, res = pcall(ProceduralShipBuilder.applyShipMod, boatModel, slot, modId)
		applied = ok and res == true
	else
		boatModel:SetAttribute("ShipMod_" .. slot, modId or "")
	end
	if applied then
		local cfg = NavalCargoAndModsConfig
		local getShipModFn = if type(cfg) == "table" then (cfg :: { getShipMod: ((string) -> { statDelta: { [string]: number }? }?)? }).getShipMod else nil
		local def = if modId and type(getShipModFn) == "function" then getShipModFn(modId) else nil
		local delta = if def and type(def.statDelta) == "table" then def.statDelta else nil

		if slot == "prow" then
			local isRam = modId == "ArmoredRamProw"
			local ramMult = if delta and type(delta.ramDamageMult) == "number" then delta.ramDamageMult elseif isRam then 1.35 else 1.0
			local hpBonusPct = if delta and type(delta.hullHpBonusPct) == "number" then delta.hullHpBonusPct elseif isRam then 0.08 else 0.0
			boatModel:SetAttribute("RamDamageMult", ramMult)
			boatModel:SetAttribute("HullHpBonusPct", hpBonusPct)
			local baseMax = (boatModel:GetAttribute("BaseMaxHullHp") :: number?) or (boatModel:GetAttribute("MaxHullHp") :: number?) or 100
			boatModel:SetAttribute("BaseMaxHullHp", baseMax)
			local oldMax = math.max(1, (boatModel:GetAttribute("MaxHullHp") :: number?) or baseMax)
			local oldHp = (boatModel:GetAttribute("HullHp") :: number?) or oldMax
			local newMax = math.floor(baseMax * (1.0 + hpBonusPct) + 0.5)
			local ratio = math.clamp(oldHp / oldMax, 0, 1)
			local newHp = math.min(newMax, math.floor(newMax * ratio + 0.5))
			boatModel:SetAttribute("MaxHullHp", newMax)
			boatModel:SetAttribute("HullHp", newHp)
			local vessel = NavalVesselRegistry.get((boatModel:GetAttribute("BoatTierId") :: string?) or "Ship_Dinghy")
			BoatBoardingAndCombat.updateHullBillboard(boatModel, newHp, newMax, vessel.name)
		elseif slot == "sails" then
			local isStorm = modId == "StormWeaveSails"
			local stormBonus = if delta and type(delta.stormSpeedBonus) == "number" then delta.stormSpeedBonus elseif isStorm then 0.14 else 0.0
			local crosswindDrag = if delta and type(delta.crosswindDragMult) == "number" then delta.crosswindDragMult elseif isStorm then 0.72 else 1.0
			boatModel:SetAttribute("StormSpeedBonusMod", stormBonus)
			boatModel:SetAttribute("CrosswindDragMult", crosswindDrag)
		elseif slot == "lantern" then
			local isLantern = modId == "BrassLanternTint"
			local fogBonus = if delta and type(delta.fogVisibilityBonus) == "number" then delta.fogVisibilityBonus elseif isLantern then 0.25 else 0.0
			local hazardRange = if delta and type(delta.hazardDetectRange) == "number" then delta.hazardDetectRange elseif isLantern then 45 else 0
			boatModel:SetAttribute("LanternTint", if isLantern then "AmberVerdigris" else "")
			boatModel:SetAttribute("FogVisibilityBonus", fogBonus)
			boatModel:SetAttribute("HazardDetectRange", hazardRange)
			pcall(function()
				for _, desc in ipairs(boatModel:GetDescendants()) do
					if desc:IsA("PointLight") then
						desc.Range = math.min(20, if isLantern then 20 else 14)
						desc.Brightness = math.min(1.15, if isLantern then 1.05 else 0.85)
					end
				end
			end)
		end
	end
	return applied
end

function BoatBoardingAndCombat.applyRamImpact(attackerBoat: Model, targetBoat: Model, impactSpeed: number, attacker: Player?, applyHullDamageFn: (Model, number, Player?, boolean?, boolean?) -> boolean): (boolean, number)
	if not attackerBoat or not targetBoat or attackerBoat == targetBoat or impactSpeed <= 8 then return false, 0 end
	local ramMult = (attackerBoat:GetAttribute("RamDamageMult") :: number?) or 1.0
	local rawDmg = math.max(10, impactSpeed * 2.2) * ramMult
	local ok = applyHullDamageFn(targetBoat, rawDmg, attacker, false, false)
	return ok, if ok then rawDmg else 0
end

-- 120 Hz object-space pendulum solver for moving ships and HasMotionRig platforms
-- Prevents world-space grapple/lantern drift when decks pitch, roll, or translate.
function BoatBoardingAndCombat.computeObjectSpacePendulumCF(pivotCF: CFrame, localOffset: Vector3, swayAngleRad: number, axis: Vector3?): CFrame
	local rotAxis = axis or Vector3.new(0, 0, 1)
	local safeAxis = if rotAxis.Magnitude > 1e-4 then rotAxis.Unit else Vector3.new(0, 0, 1)
	local swingRot = CFrame.fromAxisAngle(safeAxis, swayAngleRad)
	return pivotCF * swingRot * CFrame.new(localOffset)
end

function BoatBoardingAndCombat.sampleMotionRigPendulum(platform: Instance, localOffset: Vector3, phase: number, timeSec: number, maxAngleRad: number?): CFrame?
	if platform:GetAttribute("HasMotionRig") ~= true then return nil end
	local pivotCF: CFrame? = nil
	if platform:IsA("Model") then
		pivotCF = if platform.PrimaryPart then platform.PrimaryPart.CFrame else platform:GetPivot()
	elseif platform:IsA("BasePart") then
		pivotCF = platform.CFrame
	end
	if not pivotCF then return nil end
	local quantT = math.floor(timeSec * BoatBoardingAndCombat.MOTION_RIG_HZ) * BoatBoardingAndCombat.MOTION_RIG_DT
	local maxAng = math.clamp(maxAngleRad or math.rad(14), 0, math.rad(45))
	local omega = 2.65
	local damping = math.exp(-0.04 * (quantT % 10.0))
	local sway = math.sin(quantT * omega + phase) * maxAng * damping
	return BoatBoardingAndCombat.computeObjectSpacePendulumCF(pivotCF, localOffset, sway, Vector3.new(0, 0, 1))
end

local _ = isFinite -- exported helper sanity linkage
return BoatBoardingAndCombat
