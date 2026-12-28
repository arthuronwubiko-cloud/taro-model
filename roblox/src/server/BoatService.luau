--!strict
-- Boat Runtime Service (14 Bespoke Niche Vessels):
--   * Permanent profile.ownedBoats unlocks, 0 V| dock launch/recall, 0 V| OOC (5s) deck repair
--   * 15s sink dock respawn cooldown (zero permanent ship loss)
--   * 6-point GerstnerWaveField buoyancy + SeaWeatherConfig swell/crosswind + #16 90-deg waterfall spline lock
--   * Clean AlignOrientation level exit transition on waterfall exit, unseat, sink, or disconnect
--   * EquipmentStatAggregator buffs (shipHullMult, shipSpeedMult, cannonDmgMult)
--   * Safe-Harbor (Danger 0) PvP shield + Mutual-Ally immunity + open-sea Aura sink rewards
--   * Per-player atomic tx mutex (RemoteSanitizer.withPlayerTxLock) on BuyBoat + full remote sanitization
--   * Zero leaking maps: cleans lastDriver, cannonCooldowns, phaseSlipCooldowns, damagedModels on PlayerRemoving & Destroying

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Islands = require(Shared:WaitForChild("Islands"))
local NavalVesselRegistry = require(Shared:WaitForChild("NavalVesselRegistry"))
local GerstnerWaveField = require(Shared:WaitForChild("GerstnerWaveField"))
local SeaWeatherConfig = require(Shared:WaitForChild("SeaWeatherConfig"))
local EquipmentStatAggregator = require(Shared:WaitForChild("EquipmentStatAggregator"))
local GamepadComfortConfig = require(Shared:WaitForChild("GamepadComfortConfig"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local BinaryPacketCodec = require(Shared:WaitForChild("BinaryPacketCodec"))
local BoatBuilder = require(script.Parent:WaitForChild("BoatBuilder"))
local ParallelWorkerPool = require(script.Parent:WaitForChild("ParallelWorkerPool"))

local ProceduralShipBuilder: any = nil
do
	local psbMod = Shared:FindFirstChild("ProceduralShipBuilder")
	if psbMod then
		local ok, mod = pcall(require, psbMod)
		if ok then
			ProceduralShipBuilder = mod
		end
	end
end

local NavalCargoAndModsConfig: any = nil
do
	local cfgMod = Shared:FindFirstChild("NavalCargoAndModsConfig")
	if cfgMod then
		local ok, mod = pcall(require, cfgMod)
		if ok then
			NavalCargoAndModsConfig = mod
		end
	end
end

-- Load RemoteSanitizer safely (pcall-guarded fallback for isolated headless tests)
local RemoteSanitizer: any = nil
do
	local rsMod = Shared:FindFirstChild("RemoteSanitizer")
	if rsMod then
		local ok, mod = pcall(require, rsMod)
		if ok then
			RemoteSanitizer = mod
		end
	end
end

local function isFinite(v: any): boolean
	if RemoteSanitizer and type(RemoteSanitizer.isFiniteNumber) == "function" then
		return RemoteSanitizer.isFiniteNumber(v)
	end
	return type(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge
end

local function cleanStr(v: any, maxBytes: number): string?
	if RemoteSanitizer and type(RemoteSanitizer.cleanString) == "function" then
		return RemoteSanitizer.cleanString(v, maxBytes)
	end
	if type(v) ~= "string" or #v == 0 or #v > maxBytes then
		return nil
	end
	if utf8.len(v) == nil then
		return nil
	end
	return v
end

local function intInRange(v: any, minVal: number, maxVal: number): number?
	if RemoteSanitizer and type(RemoteSanitizer.intRange) == "function" then
		return RemoteSanitizer.intRange(v, minVal, maxVal)
	end
	if not isFinite(v) then
		return nil
	end
	local n = math.floor(v :: number)
	if n < minVal or n > maxVal then
		return nil
	end
	return n
end

local function safeTable(t: any): boolean
	if RemoteSanitizer and type(RemoteSanitizer.assertSafeTable) == "function" then
		return RemoteSanitizer.assertSafeTable(t, 3, 24)
	end
	return type(t) == "table"
end

local function checkRate(bucket: string, userId: number, maxCalls: number, windowSec: number): boolean
	if RemoteSanitizer and type(RemoteSanitizer.checkRateLimit) == "function" then
		return RemoteSanitizer.checkRateLimit(bucket, userId, maxCalls, windowSec)
	end
	return true
end

local function assertBinaryBuf(buf: any, maxBytes: number): boolean
	if RemoteSanitizer and type(RemoteSanitizer.assertBinaryBuffer) == "function" then
		return RemoteSanitizer.assertBinaryBuffer(buf, maxBytes)
	end
	if typeof(buf) ~= "buffer" then
		return false
	end
	local ok, n = pcall(buffer.len, buf)
	return ok and type(n) == "number" and n > 0 and n <= maxBytes
end

local function checkUnrelRate(channel: string, userId: number, maxPerSec: number): boolean
	if RemoteSanitizer and type(RemoteSanitizer.checkUnreliableLimit) == "function" then
		return RemoteSanitizer.checkUnreliableLimit(channel, userId, maxPerSec)
	end
	return checkRate(channel, userId, maxPerSec, 1.0)
end

local function withTxLock(userId: number, txName: string, fn: () -> (boolean, string)): (boolean, string)
	if RemoteSanitizer and type(RemoteSanitizer.withPlayerTxLock) == "function" then
		local okLock, a, b = RemoteSanitizer.withPlayerTxLock(userId, txName, fn)
		if not okLock then
			return false, "Transaction busy"
		end
		return a == true, if type(b) == "string" then b else ""
	end
	return fn()
end

local MAX_BOATS = 14
local REPAIR_OUT_OF_COMBAT_SEC = 5.0
local SINK_DURATION_SEC = 6.0
local SINK_RESPAWN_COOLDOWN_SEC = 15.0
local PHASE_SLIP_DURATION_SEC = 2.5
local PHASE_SLIP_COOLDOWN_SEC = 18.0
local CANNON_GRAVITY = Vector3.new(0, -30, 0)
local CANNON_MAX_FLIGHT = 2.8

local BoatService = {}

local activeBoats: { Model } = {}
local lastDriver: { [Model]: Player? } = {}
local cannonCooldowns: { [number]: number } = {}
local phaseSlipCooldowns: { [number]: number } = {}
local damagedModels: { [Model]: number } = {}
local waterfallActiveBoats: { [Model]: boolean } = {}
local boatsFolder: Folder? = nil
local initialized = false
local getSessionFn: ((Player) -> any)? = nil

local function lazyService(name: string): any?
	local mod = script.Parent:FindFirstChild(name)
	if not mod then
		return nil
	end
	local ok, svc = pcall(require, mod)
	if ok then
		return svc
	end
	return nil
end

local function notify(player: Player, text: string, color: Color3?)
	local pds = lazyService("PlayerDataService")
	if pds and type(pds.notify) == "function" then
		pds.notify(player, text, color)
		return
	end
	local remotes = ReplicatedStorage:FindFirstChild("TarosRemotes")
	local toast = remotes and remotes:FindFirstChild("ToastMessage") :: RemoteEvent?
	if toast then
		toast:FireClient(player, { text = text, color = color or Color3.fromRGB(214, 186, 98) })
	end
end

local function getSession(player: Player): any?
	if getSessionFn then
		return getSessionFn(player)
	end
	local pds = lazyService("PlayerDataService")
	if pds and type(pds.getSession) == "function" then
		return pds.getSession(player)
	end
	return nil
end

local function syncPlayer(player: Player)
	local pds = lazyService("PlayerDataService")
	if not pds then
		return
	end
	if type(pds.syncClient) == "function" then
		pds.syncClient(player)
	elseif type(pds.syncPlayer) == "function" then
		pds.syncPlayer(player)
	end
end

local function resetWaterfallOrientation(boat: Model, zeroVelocity: boolean)
	waterfallActiveBoats[boat] = nil
	if boat.Parent then
		boat:SetAttribute("InWaterfallClimb", false)
	end
	local hull = boat.PrimaryPart
	if not hull then
		return
	end
	local _, yaw, _ = hull.CFrame:ToOrientation()
	local align = hull:FindFirstChild("BuoyancyAlign") :: AlignOrientation?
	if align then
		align.CFrame = CFrame.Angles(0, yaw, 0)
	end
	if zeroVelocity then
		local lv = hull:FindFirstChild("BuoyancyVelocity") :: LinearVelocity?
		if lv then
			lv.VectorVelocity = Vector3.zero
		end
	end
end

local function cleanupBoatState(boat: Model)
	if waterfallActiveBoats[boat] then
		resetWaterfallOrientation(boat, true)
	end
	lastDriver[boat] = nil
	waterfallActiveBoats[boat] = nil
	damagedModels[boat] = nil
end

local function cleanupPlayerState(userId: number)
	cannonCooldowns[userId] = nil
	phaseSlipCooldowns[userId] = nil
	if BoatService._clearDeckhandState then
		BoatService._clearDeckhandState(userId)
	end

	for m in pairs(damagedModels) do
		local ownerId = m:GetAttribute("OwnerUserId")
		if not m.Parent or ownerId == userId then
			damagedModels[m] = nil
		end
	end

	for boat, drv in pairs(lastDriver) do
		if drv and drv.UserId == userId then
			lastDriver[boat] = nil
			if waterfallActiveBoats[boat] then
				resetWaterfallOrientation(boat, true)
			end
			local hull = boat.PrimaryPart
			if hull and not hull.Anchored then
				pcall(function()
					hull:SetNetworkOwner(nil)
				end)
			end
		end
	end

	if RemoteSanitizer and type(RemoteSanitizer.clearPlayer) == "function" then
		pcall(RemoteSanitizer.clearPlayer, userId)
	end
end

local function canDamageTarget(attacker: Player?, target: Instance): boolean
	if not attacker then
		return true
	end
	local targetPlayer = Players:GetPlayerFromCharacter(target)
	if not targetPlayer then
		return true
	end
	if targetPlayer == attacker then
		return false
	end
	local allySvc = lazyService("AllyService")
	if allySvc and type(allySvc.canDamage) == "function" then
		local ok, allowed = pcall(allySvc.canDamage, attacker, targetPlayer)
		if ok then
			return allowed == true
		end
	end
	return true
end

local function updateHullBillboard(boat: Model, hp: number, maxHp: number, vesselName: string)
	local hull = boat.PrimaryPart
	if not hull then
		return
	end
	local bb = hull:FindFirstChild("HullHpBillboard") :: BillboardGui?
	if not bb then
		return
	end
	local ratio = math.clamp(hp / math.max(1, maxHp), 0, 1)
	bb.Enabled = hp < maxHp and hp > 0
	local bg = bb:FindFirstChild("BarBg")
	if bg then
		local fill = bg:FindFirstChild("Fill") :: Frame?
		if fill then
			fill.Size = UDim2.new(ratio, 0, 1, 0)
			fill.BackgroundColor3 = if ratio > 0.5
				then Color3.fromRGB(78, 198, 122)
				elseif ratio > 0.25 then Color3.fromRGB(214, 178, 62)
				else Color3.fromRGB(208, 68, 68)
		end
	end
	local label = bb:FindFirstChild("HpLabel") :: TextLabel?
	if label then
		label.Text = string.format("%s %d/%d", vesselName, math.max(0, math.floor(hp)), math.floor(maxHp))
		label.TextStrokeTransparency = 1
	end
end

local function ejectAllSeatsSafely(boat: Model)
	for _, inst in ipairs(boat:GetDescendants()) do
		if inst:IsA("Seat") or inst:IsA("VehicleSeat") then
			local occ = inst.Occupant
			if occ then
				occ.Sit = false
				local char = occ.Parent
				local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
				if hrp and hrp.Position.Y < Islands.OCEAN_Y + 3 then
					hrp.CFrame = CFrame.new(hrp.Position.X, Islands.OCEAN_Y + 5.5, hrp.Position.Z)
				end
			end
			inst.Disabled = true
		end
	end
end

local function beginSink(boat: Model, attacker: Player?, inSafeHarbor: boolean)
	if boat:GetAttribute("Sinking") == true then
		return
	end
	boat:SetAttribute("Sinking", true)
	resetWaterfallOrientation(boat, true)
	cleanupBoatState(boat)
	ejectAllSeatsSafely(boat)

	local ownerId = (boat:GetAttribute("OwnerUserId") :: number?) or 0
	local vesselId = (boat:GetAttribute("BoatTierId") :: string?) or "Ship_Dinghy"
	local vessel = NavalVesselRegistry.get(vesselId)

	-- Record 15s dock respawn cooldown (zero permanent ship loss)
	if ownerId ~= 0 then
		local cargoSvc = lazyService("NavalCargoAndScrollService")
		if cargoSvc and type(cargoSvc.onBoatDestroyedOrRecalled) == "function" then
			pcall(cargoSvc.onBoatDestroyedOrRecalled, ownerId, boat, "sunk")
		end
		local owner = Players:GetPlayerByUserId(ownerId)
		if owner then
			local s = getSession(owner)
			if s then
				s.lastShipSinkTime = os.clock()
			end
			notify(owner, string.format("%s sunk! Safe recall ready in %ds (0 V| — permanently owned).", vessel.name, SINK_RESPAWN_COOLDOWN_SEC), Color3.fromRGB(214, 152, 76))
		end
	end

	-- Open-sea Danger 1+ PvP sink Aura reward
	if attacker and ownerId ~= 0 and ownerId ~= attacker.UserId and not inSafeHarbor then
		local atkSession = getSession(attacker)
		if atkSession and atkSession.profile then
			local auraReward = if vessel.seaId >= 3 then 4500 elseif vessel.veritPrice >= 32000 then 3000 elseif vessel.veritPrice >= 4000 then 2200 else 1500
			atkSession.profile.aura = math.min(2500000, (atkSession.profile.aura or 0) + auraReward)
			atkSession.dirty = true
			notify(attacker, string.format("NAVAL VICTORY: Sunk %s! +%d Aura", vessel.name, auraReward), Color3.fromRGB(108, 212, 148))
			syncPlayer(attacker)
		end
	end

	local hull = boat.PrimaryPart
	if hull then
		pcall(function()
			hull:SetNetworkOwner(nil)
		end)
		local align = hull:FindFirstChild("BuoyancyAlign") :: AlignOrientation?
		if align then align.Enabled = false end
		local lv = hull:FindFirstChild("BuoyancyVelocity") :: LinearVelocity?
		if lv then lv.Enabled = false end
		hull.Anchored = true
		local startCF = hull.CFrame
		local startTick = os.clock()
		task.spawn(function()
			while boat.Parent and (os.clock() - startTick) < SINK_DURATION_SEC do
				local alpha = (os.clock() - startTick) / SINK_DURATION_SEC
				local sinkCF = startCF * CFrame.new(0, -alpha * 18, 0) * CFrame.Angles(math.rad(alpha * 22), 0, math.rad(alpha * 12))
				boat:PivotTo(sinkCF)
				task.wait(0.05)
			end
			if boat.Parent then
				boat:Destroy()
			end
		end)
	else
		boat:Destroy()
	end

	for i = #activeBoats, 1, -1 do
		if activeBoats[i] == boat then
			table.remove(activeBoats, i)
		end
	end
end

function BoatService.applyHullDamage(
	boat: Model,
	amount: number,
	attacker: Player?,
	isChain: boolean?,
	_isStorm: boolean?
): boolean
	if boat:GetAttribute("Sinking") == true or not isFinite(amount) or amount <= 0 then
		return false
	end
	local hull = boat.PrimaryPart
	if not hull then
		return false
	end

	-- Phase-Slip evasion (Mirror-Glass Dhow [Z])
	local slipUntil = (boat:GetAttribute("PhaseSlipUntil") :: number?) or 0
	if os.clock() < slipUntil then
		return false
	end

	local t = Workspace:GetServerTimeNow()
	local weather = SeaWeatherConfig.sampleWeatherAt(hull.Position, t)
	local ownerId = (boat:GetAttribute("OwnerUserId") :: number?) or 0

	if attacker and ownerId ~= 0 and ownerId ~= attacker.UserId then
		if weather.inSafeHarbor then
			notify(attacker, "Safe Harbor Shield active — sail offshore (Danger 1+) for naval combat!", Color3.fromRGB(118, 198, 214))
			return false
		end
		local owner = Players:GetPlayerByUserId(ownerId)
		if owner and owner.Character and not canDamageTarget(attacker, owner.Character) then
			return false
		end
	end

	local vesselId = (boat:GetAttribute("BoatTierId") :: string?) or "Ship_Dinghy"
	local vessel = NavalVesselRegistry.get(vesselId)
	local armorPct = (boat:GetAttribute("ArmorPct") :: number?) or vessel.armorPct
	local mitigated = math.max(1, amount * (1.0 - math.clamp(armorPct, 0, 0.5)))

	local hp = (boat:GetAttribute("HullHp") :: number?) or 0
	local maxHp = (boat:GetAttribute("MaxHullHp") :: number?) or vessel.maxHullHp
	local newHp = math.max(0, hp - mitigated)
	boat:SetAttribute("HullHp", newHp)
	boat:SetAttribute("LastDamageTick", os.clock())
	damagedModels[boat] = os.clock()

	if isChain then
		boat:SetAttribute("RudderSlowUntil", os.clock() + 4.0)
	end

	updateHullBillboard(boat, newHp, maxHp, vessel.name)
	if newHp <= 0 then
		beginSink(boat, attacker, weather.inSafeHarbor)
	end
	return true
end

function BoatService.damageBoatsInRadius(center: Vector3, radius: number, amount: number, attacker: Player?): boolean
	local hitAny = false
	for _, boat in ipairs(activeBoats) do
		if boat.Parent and boat.PrimaryPart and boat:GetAttribute("Sinking") ~= true then
			local ownerId = (boat:GetAttribute("OwnerUserId") :: number?) or 0
			if not attacker or ownerId ~= attacker.UserId then
				local vessel = NavalVesselRegistry.get((boat:GetAttribute("BoatTierId") :: string?) or "Ship_Dinghy")
				local hitR = radius + math.max(6, vessel.hullLength * 0.45)
				if (boat.PrimaryPart.Position - center).Magnitude <= hitR then
					if BoatService.applyHullDamage(boat, amount, attacker, false, false) then
						hitAny = true
					end
				end
			end
		end
	end
	return hitAny
end

local function isPlayerInGunnerSeat(player: Player, boat: Model): boolean
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local seat = hum and hum.SeatPart
	if seat and seat:IsDescendantOf(boat) and seat:GetAttribute("IsGunnerSeat") == true then
		return true
	end
	return false
end

local function isAuthorizedForBoat(player: Player, boat: Model): boolean
	local ownerId = tonumber(boat:GetAttribute("OwnerUserId")) or 0
	if ownerId == 0 or ownerId == player.UserId then
		return true
	end
	local socSvc = lazyService("SocialCodexService")
	if socSvc then
		if type(socSvc.areAllies) == "function" then
			local ok, res = pcall(socSvc.areAllies, player.UserId, ownerId)
			if ok and res == true then
				return true
			end
		end
		if type(socSvc.isInSameCrew) == "function" then
			local ok, res = pcall(socSvc.isInSameCrew, player.UserId, ownerId)
			if ok and res == true then
				return true
			end
		end
	end
	local ownerPlr = Players:GetPlayerByUserId(ownerId)
	if ownerPlr then
		local pCrew = player:GetAttribute("CrewId")
		if pCrew ~= nil and pCrew ~= "" and ownerPlr:GetAttribute("CrewId") == pCrew then
			return true
		end
	end
	return false
end

local function getSeatedOrNearbyBoat(player: Player): Model?
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local seat = hum and hum.SeatPart
	if seat then
		local bm = seat:FindFirstAncestorOfClass("Model")
		if bm and bm:GetAttribute("BoatTierId") ~= nil and isAuthorizedForBoat(player, bm) then
			return bm
		end
	end
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp then
		return nil
	end
	local best: Model? = nil
	local bestD = 52
	for _, b in ipairs(activeBoats) do
		if b.Parent and b.PrimaryPart and b:GetAttribute("Sinking") ~= true and isAuthorizedForBoat(player, b) then
			local d = (b.PrimaryPart.Position - hrp.Position).Magnitude
			if d < bestD then
				bestD = d
				best = b
			end
		end
	end
	return best
end

local function launchTurretProjectile(
	attacker: Player?,
	origin: Vector3,
	dir: Vector3,
	sourceBoat: Model?,
	turretId: string,
	ammoId: string
)
	local tDef = NavalVesselRegistry.getTurret(turretId)
	local ammo = NavalVesselRegistry.getAmmo(ammoId)
	local session = if attacker then getSession(attacker) else nil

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

				-- Non-vocal impact ring/splash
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

				-- 1. Damage hostile player vessels
				for _, otherBoat in ipairs(activeBoats) do
					if otherBoat ~= sourceBoat and otherBoat.PrimaryPart then
						local otherVessel = NavalVesselRegistry.get((otherBoat:GetAttribute("BoatTierId") :: string?) or "Ship_Dinghy")
						local hitRadius = splashR + math.max(8, otherVessel.hullLength * 0.5)
						if (otherBoat.PrimaryPart.Position - impactPos).Magnitude <= hitRadius then
							BoatService.applyHullDamage(otherBoat, hullDmg / pellets, attacker, isChain, false)
							if tDef.rudderStallSec > 0 then
								otherBoat:SetAttribute("RudderSlowUntil", os.clock() + tDef.rudderStallSec)
							end
						end
					end
				end

				-- 2. Damage humanoid SeaDangerService enemy fleet hulls
				local sdSvc = lazyService("SeaDangerService")
				if sdSvc and type(sdSvc.damagePatrolsInRadius) == "function" then
					sdSvc.damagePatrolsInRadius(impactPos, splashR + 10, hullDmg / pellets, attacker)
				end

				-- 3. Splash damage to hostile humanoids (200ms LagComp for PvP targets)
				local enemyAISvc = lazyService("EnemyAIServer")
				local hitThisBlast: { [Model]: boolean } = {}
				for _, inst in ipairs(Workspace:GetPartBoundsInRadius(impactPos, splashR)) do
					local m = inst:FindFirstAncestorOfClass("Model")
					if m and not hitThisBlast[m] then
						local hum = m:FindFirstChildOfClass("Humanoid")
						if hum and hum.Health > 0 and canDamageTarget(attacker, m) then
							local tp = Players:GetPlayerFromCharacter(m)
							if tp and attacker and lagSvc and type(lagSvc.validateHitSphere) == "function" then
								local ok, valid = pcall(lagSvc.validateHitSphere, attacker, tp, impactPos, splashR + 6)
								if ok and not valid then
									continue
								end
							end
							hitThisBlast[m] = true
							damagedModels[m] = os.clock()
							local enemyInst = if attacker and enemyAISvc and type(enemyAISvc.getEnemyFromModel) == "function"
								then enemyAISvc.getEnemyFromModel(m)
								else nil
							if attacker and enemyInst and type(enemyAISvc.damageEnemy) == "function" then
								enemyAISvc.damageEnemy(enemyInst, attacker, crewDmg / pellets, "cannon:naval", false, ammo.name)
							else
								hum:TakeDamage(crewDmg / pellets)
							end
							if tDef.grapplePull and attacker and attacker.Character and attacker.Character.PrimaryPart then
								local mRoot = m.PrimaryPart
								if mRoot and not mRoot.Anchored then
									local pullDir = (attacker.Character.PrimaryPart.Position - mRoot.Position)
									if pullDir.Magnitude > 1 then
										mRoot.AssemblyLinearVelocity = pullDir.Unit * 55 + Vector3.new(0, 14, 0)
									end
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

local function handleRepair(player: Player, boat: Model)
	if boat:GetAttribute("Sinking") == true then
		return
	end
	local hp = (boat:GetAttribute("HullHp") :: number?) or 0
	local maxHp = (boat:GetAttribute("MaxHullHp") :: number?) or 100
	if hp >= maxHp then
		notify(player, "Hull is already at 100% integrity.", Color3.fromRGB(148, 204, 164))
		return
	end
	local lastDmg = (boat:GetAttribute("LastDamageTick") :: number?) or 0
	if (os.clock() - lastDmg) < REPAIR_OUT_OF_COMBAT_SEC then
		notify(player, "Cannot repair in combat! Wait 5s after last hit.", Color3.fromRGB(214, 152, 76))
		return
	end
	local vessel = NavalVesselRegistry.get((boat:GetAttribute("BoatTierId") :: string?) or "Ship_Dinghy")
	boat:SetAttribute("HullHp", maxHp)
	damagedModels[boat] = nil
	updateHullBillboard(boat, maxHp, maxHp, vessel.name)
	notify(player, string.format("%s repaired to 100%% (0 V| — Free Deck Repair)!", vessel.name), Color3.fromRGB(108, 212, 148))
end

local DECKHAND_PATCH_COOLDOWN_SEC = 2.5
local DECKHAND_PATCH_RANGE_STUDS = 48
local DECKHAND_PATCH_RESTORE_PCT = 0.18
local DECKHAND_PATCH_KIT_MAX = 5
local DEALER_DOCK_PROXIMITY_STUDS = 60
local deckhandPatchCooldowns: { [number]: number } = {}
local deckhandPatchKits: { [number]: number } = {}

local function isPlayerNearAnyDock(player: Player, maxDist: number): boolean
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp then
		return false
	end
	local nearest = Islands.getNearestIsland(hrp.Position)
	if not nearest then
		return false
	end
	local dockPos = Islands.getDockPosition(nearest)
	if (hrp.Position - dockPos).Magnitude <= maxDist then
		return true
	end
	local dx = hrp.Position.X - nearest.center.X
	local dz = hrp.Position.Z - nearest.center.Z
	return math.sqrt(dx * dx + dz * dz) <= (nearest.radius + maxDist)
end

function BoatService.claimTimberPatchKit(player: Player): (boolean, string)
	local okTx, msg = withTxLock(player.UserId, "ClaimPatchKit", function(): (boolean, string)
		if not isPlayerNearAnyDock(player, DEALER_DOCK_PROXIMITY_STUDS) then
			return false, "Visit a Boat Dealer at a harbor dock (within 60 studs) to claim Timber Patch Kits."
		end
		local kits = deckhandPatchKits[player.UserId] or 0
		if kits >= DECKHAND_PATCH_KIT_MAX then
			return false, string.format("Timber Patch Kits full (%d/%d).", kits, DECKHAND_PATCH_KIT_MAX)
		end
		deckhandPatchKits[player.UserId] = DECKHAND_PATCH_KIT_MAX
		player:SetAttribute("TimberPatchKits", DECKHAND_PATCH_KIT_MAX)
		return true, string.format("Claimed %d free Timber Patch Kits from Boat Dealer!", DECKHAND_PATCH_KIT_MAX)
	end)
	notify(player, msg, if okTx then Color3.fromRGB(108, 212, 148) else Color3.fromRGB(214, 178, 96))
	return okTx, msg
end

function BoatService.getTimberPatchKits(userId: number): number
	return deckhandPatchKits[userId] or 0
end

function BoatService.deckhandPatchPlank(player: Player, boat: Model): (boolean, string)
	local okTx, msg = withTxLock(player.UserId, "DeckhandPatch", function(): (boolean, string)
		local char = player.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if not hum or hum.Health <= 0 then
			return false, "Cannot patch planks while defeated."
		end
		if boat:GetAttribute("Sinking") == true then
			return false, "Ship is already sinking!"
		end
		local now = os.clock()
		local readyAt = deckhandPatchCooldowns[player.UserId] or 0
		if now < readyAt then
			return false, string.format("Plank patch on cooldown (%.1fs).", readyAt - now)
		end
		local hull = boat.PrimaryPart
		local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not hull or not hrp or (hrp.Position - hull.Position).Magnitude > DECKHAND_PATCH_RANGE_STUDS then
			return false, "Move closer to the hull to patch planks."
		end
		local hp = (boat:GetAttribute("HullHp") :: number?) or 0
		local maxHp = (boat:GetAttribute("MaxHullHp") :: number?) or 100
		if hp >= maxHp then
			return false, "Hull is already at 100% integrity."
		end
		local kits = deckhandPatchKits[player.UserId] or 0
		if kits <= 0 then
			return false, "Need a free Timber Patch Kit from any Boat Dealer!"
		end
		deckhandPatchKits[player.UserId] = kits - 1
		player:SetAttribute("TimberPatchKits", kits - 1)
		deckhandPatchCooldowns[player.UserId] = now + DECKHAND_PATCH_COOLDOWN_SEC
		local restore = math.max(1, math.floor(maxHp * DECKHAND_PATCH_RESTORE_PCT + 0.5))
		local nextHp = math.min(maxHp, hp + restore)
		boat:SetAttribute("HullHp", nextHp)
		local vessel = NavalVesselRegistry.get((boat:GetAttribute("BoatTierId") :: string?) or "Ship_Dinghy")
		updateHullBillboard(boat, nextHp, maxHp, vessel.name)
		return true, string.format("Plank patched! +%d HP (%d/%d kits left)", nextHp - hp, kits - 1, DECKHAND_PATCH_KIT_MAX)
	end)
	notify(player, msg, if okTx then Color3.fromRGB(108, 212, 148) else Color3.fromRGB(214, 152, 76))
	return okTx, msg
end

function BoatService._clearDeckhandState(userId: number)
	deckhandPatchCooldowns[userId] = nil
	deckhandPatchKits[userId] = nil
end

local function ensureBoatsFolder(): Folder
	if boatsFolder and boatsFolder.Parent then
		return boatsFolder
	end
	local existing = Workspace:FindFirstChild("SpawnedBoats") :: Folder?
	if existing then
		boatsFolder = existing
		return existing
	end
	local f = Instance.new("Folder")
	f.Name = "SpawnedBoats"
	f.Parent = Workspace
	boatsFolder = f
	return f
end

local function evictPlayerPreviousBoat(owner: Player?)
	if not owner then return end
	for i = #activeBoats, 1, -1 do
		local b = activeBoats[i]
		if not b.Parent or b:GetAttribute("OwnerUserId") == owner.UserId then
			if b:GetAttribute("OwnerUserId") == owner.UserId then
				local cargoSvc = lazyService("NavalCargoAndScrollService")
				if cargoSvc and type(cargoSvc.onBoatDestroyedOrRecalled) == "function" then
					pcall(cargoSvc.onBoatDestroyedOrRecalled, owner.UserId, b, "recalled")
				end
			end
			cleanupBoatState(b)
			if b.Parent then
				b:Destroy()
			end
			table.remove(activeBoats, i)
		end
	end
end

local function evictOldestBoatIfNeeded()
	for i = #activeBoats, 1, -1 do
		local b = activeBoats[i]
		if not b.Parent then
			cleanupBoatState(b)
			table.remove(activeBoats, i)
		end
	end
	while #activeBoats >= MAX_BOATS do
		local oldest = table.remove(activeBoats, 1)
		if oldest then
			local ownerId = tonumber(oldest:GetAttribute("OwnerUserId")) or 0
			if ownerId ~= 0 then
				local cargoSvc = lazyService("NavalCargoAndScrollService")
				if cargoSvc and type(cargoSvc.onBoatDestroyedOrRecalled) == "function" then
					pcall(cargoSvc.onBoatDestroyedOrRecalled, ownerId, oldest, "recalled")
				end
			end
			cleanupBoatState(oldest)
			if oldest.Parent then
				oldest:Destroy()
			end
		end
	end
end

function BoatService.buyVessel(player: Player, boatId: string): (boolean, string)
	local cleanId = cleanStr(boatId, 64)
	if not cleanId then
		return false, "Invalid vessel ID."
	end
	return withTxLock(player.UserId, "BuyBoat", function(): (boolean, string)
		local session = getSession(player)
		if not session or not session.profile then
			return false, "Profile unavailable."
		end
		local vessel = NavalVesselRegistry.get(cleanId)
		local profile = session.profile
		profile.ownedBoats = profile.ownedBoats or { Ship_Dinghy = true }
		profile.ownedBoats.Ship_Dinghy = true

		if profile.ownedBoats[vessel.id] then
			return true, vessel.name .. " is already permanently owned!"
		end
		local curSea = profile.currentSeaId or 1
		if vessel.seaId > curSea then
			notify(player, string.format("Unlocks in Sea %d! Reach Sea %d to purchase %s.", vessel.seaId, vessel.seaId, vessel.name), Color3.fromRGB(214, 148, 76))
			return false, "Sea locked"
		end
		if profile.verits < vessel.veritPrice then
			notify(player, string.format("Need %d V| to unlock %s!", vessel.veritPrice, vessel.name), Color3.fromRGB(208, 92, 92))
			return false, "Insufficient Verits"
		end
		if vessel.tarotPrice > 0 and profile.tarots < vessel.tarotPrice then
			notify(player, string.format("Need %d Tarots to unlock %s!", vessel.tarotPrice, vessel.name), Color3.fromRGB(208, 92, 92))
			return false, "Insufficient Tarots"
		end

		profile.verits -= vessel.veritPrice
		local tel = lazyService("TelemetryService")
		if vessel.veritPrice > 0 and tel and type(tel.logEconomy) == "function" then
			tel.logEconomy(player, "Sink", "Verits", vessel.veritPrice, profile.verits, "Shop", "boat_" .. vessel.id)
		end
		if vessel.tarotPrice > 0 then
			profile.tarots -= vessel.tarotPrice
			if tel and type(tel.logEconomy) == "function" then
				tel.logEconomy(player, "Sink", "Tarots", vessel.tarotPrice, profile.tarots, "Shop", "boat_" .. vessel.id)
			end
		end
		profile.ownedBoats[vessel.id] = true
		session.dirty = true

		local titleSvc = lazyService("TitleService")
		if titleSvc then
			if vessel.veritPrice >= 15000 and type(titleSvc.unlock) == "function" then
				titleSvc.unlock(player, profile, "t071")
			end
			if type(titleSvc.checkFeatureUnlocks) == "function" then
				local ownedCount = 0
				for _, owned in pairs(profile.ownedBoats) do
					if owned then ownedCount += 1 end
				end
				titleSvc.checkFeatureUnlocks(player, profile, {
					ownedShipsCount = ownedCount,
					launchedArmedShip = vessel.isArmed == true,
				})
			end
		end
		notify(player, string.format("UNLOCKED: %s! Launch & repair free (0 V|) at every dock.", vessel.name), Color3.fromRGB(108, 212, 148))
		syncPlayer(player)
		return true, "Unlocked " .. vessel.id
	end)
end

function BoatService.findBoatFolder(): Folder?
	local existing = Workspace:FindFirstChild("SpawnedBoats")
	if existing and existing:IsA("Folder") then
		return existing
	end
	return nil
end

function BoatService.getShipModStats(boatModel: Model): {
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

function BoatService.applyRamImpact(attackerBoat: Model, targetBoat: Model, impactSpeed: number, attacker: Player?): (boolean, number)
	if not attackerBoat or not targetBoat or attackerBoat == targetBoat then
		return false, 0
	end
	if impactSpeed <= 8 then
		return false, 0
	end
	local ramMult = (attackerBoat:GetAttribute("RamDamageMult") :: number?) or 1.0
	local rawDmg = math.max(10, impactSpeed * 2.2) * ramMult
	local ok = BoatService.applyHullDamage(targetBoat, rawDmg, attacker, false, false)
	return ok, if ok then rawDmg else 0
end

function BoatService.applyShipMod(boatModel: Model, slot: string, modId: string?): boolean
	local applied = true
	if ProceduralShipBuilder and type(ProceduralShipBuilder.applyShipMod) == "function" then
		local ok, res = pcall(ProceduralShipBuilder.applyShipMod, boatModel, slot, modId)
		applied = ok and res == true
	else
		boatModel:SetAttribute("ShipMod_" .. slot, modId or "")
	end
	if applied then
		local def = if modId and NavalCargoAndModsConfig and type(NavalCargoAndModsConfig.getShipMod) == "function"
			then NavalCargoAndModsConfig.getShipMod(modId)
			else nil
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
			updateHullBillboard(boatModel, newHp, newMax, vessel.name)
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
						-- Strict matte HDR cap: Range <= 20, Brightness <= 1.15
						desc.Range = math.min(20, if isLantern then 20 else 14)
						desc.Brightness = math.min(1.15, if isLantern then 1.05 else 0.85)
					end
				end
			end)
		end
	end
	return applied
end

function BoatService.clearShipMod(boatModel: Model, slot: string): boolean
	return BoatService.applyShipMod(boatModel, slot, nil)
end

function BoatService.spawnBoat(tierId: string, spawnCFrame: CFrame, owner: Player?): Model?
	if owner then
		local podSvc = lazyService("HerbPodAndAwakeningService")
		if podSvc and type(podSvc.enforceSafeZonePodGuard) == "function" then
			pcall(podSvc.enforceSafeZonePodGuard, owner, "boat_seat")
		end
		if deckhandPatchKits[owner.UserId] == nil then
			deckhandPatchKits[owner.UserId] = DECKHAND_PATCH_KIT_MAX
			owner:SetAttribute("TimberPatchKits", DECKHAND_PATCH_KIT_MAX)
		end
	end
	evictPlayerPreviousBoat(owner)
	evictOldestBoatIfNeeded()
	local vessel = NavalVesselRegistry.get(tierId)
	local tier = Islands.getBoatTier(vessel.id)

	local maxHp = vessel.maxHullHp
	local speedMult = 1.0
	local cannonMult = 1.0
	local ammoType = "Iron"
	local savedMods: { [string]: string }? = nil
	if owner then
		local session = getSession(owner)
		if session and session.profile then
			local equip = EquipmentStatAggregator.recalculate(session.profile, {
				isNight = Workspace:GetAttribute("IsNight") == true,
			})
			maxHp = math.floor(vessel.maxHullHp * equip.shipHullMult + 0.5)
			speedMult = equip.shipSpeedMult
			cannonMult = equip.cannonDmgMult
			ammoType = session.profile.selectedAmmoType or "Iron"
			if type(session.profile.shipMods) == "table" then
				savedMods = session.profile.shipMods
			end
		end
	end

	local model = BoatBuilder.buildBoat(tier, spawnCFrame, owner, maxHp)
	model:SetAttribute("BaseMaxHullHp", maxHp)
	model:SetAttribute("ShipSpeedMult", speedMult)
	model:SetAttribute("CannonDmgMult", cannonMult)
	model:SetAttribute("AmmoType", ammoType)
	model:SetAttribute("InWaterfallClimb", false)
	if savedMods then
		for slot, modId in pairs(savedMods) do
			if type(slot) == "string" and type(modId) == "string" and modId ~= "" then
				BoatService.applyShipMod(model, slot, modId)
			end
		end
	end
	local socSvc = lazyService("SocialCodexService")
	if socSvc and type(socSvc.applyHeraldryTintToShip) == "function" then
		socSvc.applyHeraldryTintToShip(owner, model)
	end
	model.Parent = ensureBoatsFolder()

	-- Explicit cleanup when boat Model is destroyed
	pcall(function()
		model.Destroying:Connect(function()
			local ownerId = tonumber(model:GetAttribute("OwnerUserId")) or 0
			if ownerId ~= 0 then
				local cargoSvc = lazyService("NavalCargoAndScrollService")
				if cargoSvc and type(cargoSvc.onBoatDestroyedOrRecalled) == "function" then
					local reason = if model:GetAttribute("Sinking") == true then "sunk" else "recalled"
					pcall(cargoSvc.onBoatDestroyedOrRecalled, ownerId, model, reason)
				end
			end
			cleanupBoatState(model)
			for i = #activeBoats, 1, -1 do
				if activeBoats[i] == model then
					table.remove(activeBoats, i)
				end
			end
		end)
	end)

	local spawnedHull = model.PrimaryPart
	if spawnedHull then
		local mass = math.max(1, spawnedHull.AssemblyMass)
		local lv = spawnedHull:FindFirstChild("BuoyancyVelocity") :: LinearVelocity?
		if lv then lv.MaxForce = math.max(360000, mass * 140) end
		local align = spawnedHull:FindFirstChild("BuoyancyAlign") :: AlignOrientation?
		if align then align.MaxTorque = math.max(260000, mass * 240) end
	end

	for _, inst in ipairs(model:GetDescendants()) do
		if inst:IsA("ProximityPrompt") then
			if inst.Name == "FireCannonPrompt" then
				inst.Triggered:Connect(function(player: Player)
					local barrel = inst.Parent :: BasePart?
					if not barrel or not model.PrimaryPart then return end
					local turretId = (barrel:GetAttribute("TurretArchetype") :: string?) or "OperaCulverin"
					local tDef = NavalVesselRegistry.getTurret(turretId)
					local haste = if isPlayerInGunnerSeat(player, model) then 0.75 else 1.0
					local cdMod = script.Parent and script.Parent:FindFirstChild("AbilityCooldownService")
					local cdSvc: any = nil
					if cdMod then
						local okC, svc = pcall(require, cdMod)
						if okC then cdSvc = svc end
					end
					if cdSvc and type(cdSvc.beginUse) == "function" then
						if not cdSvc.beginUse(player, "Naval_FireTurret") then return end
						cdSvc.commitPostUse(player, "Naval_FireTurret", tDef.cooldownSec * haste)
					else
						local now = os.clock()
						if (now - (cannonCooldowns[player.UserId] or 0)) < (tDef.cooldownSec * haste) then
							return
						end
						cannonCooldowns[player.UserId] = now
					end
					local side = (barrel:GetAttribute("CannonSide") :: number?) or 0
					local dir = if side ~= 0
						then (model.PrimaryPart.CFrame.RightVector * side + Vector3.new(0, 0.12, 0)).Unit
						else (model.PrimaryPart.CFrame.LookVector + Vector3.new(0, 0.12, 0)).Unit
					local ammo = (model:GetAttribute("AmmoType") :: string?) or "Iron"
					launchTurretProjectile(player, barrel.Position + dir * 2.4, dir, model, turretId, ammo)
				end)
			elseif inst.Name == "BoatRepairPrompt" then
				inst.Triggered:Connect(function(player: Player)
					handleRepair(player, model)
				end)
			end
		end
	end

	table.insert(activeBoats, model)
	return model
end

function BoatService.spawnOwnedBoat(player: Player, boatId: string, islandId: string): (boolean, string)
	local cleanId = cleanStr(boatId, 64)
	if not cleanId then
		return false, "Invalid vessel ID."
	end
	local session = getSession(player)
	if not session or not session.profile then
		return false, "Profile unavailable."
	end
	local vessel = NavalVesselRegistry.get(cleanId)
	session.profile.ownedBoats = session.profile.ownedBoats or { Ship_Dinghy = true }
	session.profile.ownedBoats.Ship_Dinghy = true

	if not session.profile.ownedBoats[vessel.id] then
		notify(player, string.format("Unlock %s first before launching!", vessel.name), Color3.fromRGB(214, 152, 76))
		return false, "Not owned"
	end

	local lastSink = session.lastShipSinkTime or 0
	local rem = SINK_RESPAWN_COOLDOWN_SEC - (os.clock() - lastSink)
	if rem > 0 then
		notify(player, string.format("Dock recall recharging (%.1fs after sink)!", rem), Color3.fromRGB(214, 152, 76))
		return false, "Sink cooldown"
	end

	-- Enforce 5s OOC combat-repair lock so players cannot recall a damaged ship mid-combat for a free full heal
	for _, b in ipairs(activeBoats) do
		if b.Parent and b:GetAttribute("OwnerUserId") == player.UserId and b:GetAttribute("Sinking") ~= true then
			local lastDmg = (b:GetAttribute("LastDamageTick") :: number?) or 0
			local combatRem = REPAIR_OUT_OF_COMBAT_SEC - (os.clock() - lastDmg)
			if lastDmg > 0 and combatRem > 0 then
				notify(player, string.format("Cannot recall vessel in combat (wait %.1fs out of combat)!", combatRem), Color3.fromRGB(214, 152, 76))
				return false, "Combat lock"
			end
		end
	end

	local isl = Islands.getById(islandId) or Islands.getByIndex(1)
	if not isl then
		return false, "Invalid dock"
	end
	BoatService.spawnBoat(vessel.id, CFrame.new(Islands.getBoatSpawnPosition(isl)), player)
	notify(player, string.format("Launched %s (0 V| Recall) at %s!", vessel.name, isl.name), Color3.fromRGB(108, 206, 214))
	syncPlayer(player)
	return true, "Launched " .. vessel.id
end

function BoatService.getActiveBoats(): { Model }
	return activeBoats
end

local function handleFireSalvo(player: Player, aimDir: Vector3?, sideFilter: string?)
	local boat = getSeatedOrNearbyBoat(player)
	if not boat or not boat.PrimaryPart or boat:GetAttribute("Sinking") == true then
		return
	end
	local vessel = NavalVesselRegistry.get((boat:GetAttribute("BoatTierId") :: string?) or "Ship_Dinghy")
	if not vessel.isArmed or #vessel.turrets == 0 then
		notify(player, vessel.name .. " is unarmed!", Color3.fromRGB(214, 176, 98))
		return
	end
	local haste = if isPlayerInGunnerSeat(player, boat) then 0.75 else 1.0
	local cdMod = script.Parent and script.Parent:FindFirstChild("AbilityCooldownService")
	local cdSvc: any = nil
	if cdMod then
		local okC, svc = pcall(require, cdMod)
		if okC then cdSvc = svc end
	end
	local effSalvoCd = 1.25 * haste
	if cdSvc and type(cdSvc.beginUse) == "function" then
		if not cdSvc.beginUse(player, "Naval_FireSalvo") then return end
	else
		local now = os.clock()
		if (now - (cannonCooldowns[player.UserId] or 0)) < effSalvoCd then
			return
		end
		cannonCooldowns[player.UserId] = now
	end
	local selectedTurrets: { any } = {}
	if sideFilter == "Bow" or sideFilter == "Port" or sideFilter == "Starboard" then
		for _, spec in ipairs(vessel.turrets) do
			local sign = spec.sideSign or 0
			if (sideFilter == "Bow" and sign == 0)
				or (sideFilter == "Port" and sign < 0)
				or (sideFilter == "Starboard" and sign > 0)
			then
				table.insert(selectedTurrets, spec)
			end
		end
	end
	if #selectedTurrets == 0 then
		selectedTurrets = vessel.turrets
	end
	local ammo = (boat:GetAttribute("AmmoType") :: string?) or "Iron"
	local baseDir = if aimDir and isFinite(aimDir.X) and isFinite(aimDir.Y) and isFinite(aimDir.Z) and aimDir.Magnitude > 0.01
		then aimDir.Unit
		else boat.PrimaryPart.CFrame.LookVector
	local salvoCount = math.min(4, #selectedTurrets)

	for i = 1, salvoCount do
		local spec = selectedTurrets[i]
		task.delay((i - 1) * 0.08, function()
			if boat.Parent and boat.PrimaryPart and boat:GetAttribute("Sinking") ~= true then
				local origin = boat.PrimaryPart.CFrame:PointToWorldSpace(spec.localOffset) + baseDir * 3.0
				launchTurretProjectile(player, origin, baseDir, boat, spec.archetype, ammo)
			end
		end)
	end
	if cdSvc and type(cdSvc.commitPostUse) == "function" then
		task.delay(math.max(0, (salvoCount - 1) * 0.08), function()
			if player.Parent then
				cdSvc.commitPostUse(player, "Naval_FireSalvo", effSalvoCd)
			end
		end)
	end
end

local function handleFireTurret(player: Player, turretIndex: number, aimDir: Vector3?)
	local boat = getSeatedOrNearbyBoat(player)
	if not boat or not boat.PrimaryPart or boat:GetAttribute("Sinking") == true then return end
	local vessel = NavalVesselRegistry.get((boat:GetAttribute("BoatTierId") :: string?) or "Ship_Dinghy")
	if not vessel.isArmed or #vessel.turrets == 0 then return end
	local tIdx = math.clamp(turretIndex, 1, #vessel.turrets)
	local spec = vessel.turrets[tIdx]
	local tDef = NavalVesselRegistry.getTurret(spec.archetype)
	local haste = if isPlayerInGunnerSeat(player, boat) then 0.75 else 1.0
	local cdMod = script.Parent and script.Parent:FindFirstChild("AbilityCooldownService")
	local cdSvc: any = nil
	if cdMod then
		local okC, svc = pcall(require, cdMod)
		if okC then cdSvc = svc end
	end
	if cdSvc and type(cdSvc.beginUse) == "function" then
		if not cdSvc.beginUse(player, "Naval_FireTurret") then return end
		cdSvc.commitPostUse(player, "Naval_FireTurret", tDef.cooldownSec * haste)
	else
		local now = os.clock()
		if (now - (cannonCooldowns[player.UserId] or 0)) < (tDef.cooldownSec * haste) then
			return
		end
		cannonCooldowns[player.UserId] = now
	end
	local dir = if aimDir and isFinite(aimDir.X) and isFinite(aimDir.Y) and isFinite(aimDir.Z) and aimDir.Magnitude > 0.01
		then aimDir.Unit
		else boat.PrimaryPart.CFrame.LookVector
	local origin = boat.PrimaryPart.CFrame:PointToWorldSpace(spec.localOffset) + dir * 2.8
	launchTurretProjectile(player, origin, dir, boat, spec.archetype, (boat:GetAttribute("AmmoType") :: string?) or "Iron")
end

local function handleNavalAction(player: Player, payload: any)
	if not checkRate("NavalAction", player.UserId, 16, 1.0) then
		return
	end

	-- Optional compact binary packet support for FireTurret (< 64B buffer)
	if typeof(payload) == "buffer" then
		if not assertBinaryBuf(payload, BinaryPacketCodec.TURRET_FIRE_SIZE or 24) then
			return
		end
		local pkt = BinaryPacketCodec.unpackTurretFire(payload)
		if pkt and isFinite(pkt.aimX) and isFinite(pkt.aimY) and isFinite(pkt.aimZ) then
			local tIdx = intInRange(pkt.turretIdx, 1, 32)
			if tIdx then
				handleFireTurret(player, tIdx, Vector3.new(pkt.aimX, pkt.aimY, pkt.aimZ))
			end
		end
		return
	end

	if not safeTable(payload) then
		return
	end
	local action = cleanStr(payload.action, 32)
	if not action then
		return
	end
	local session = getSession(player)
	if not session or not session.profile then
		return
	end

	if action == "BuyBoat" then
		local boatId = cleanStr(payload.boatId, 64)
		if not boatId then return end
		local ok = BoatService.buyVessel(player, boatId)
		if ok then
			local islId = cleanStr(payload.islandId, 64)
			if islId then
				BoatService.spawnOwnedBoat(player, boatId, islId)
			end
		end
	elseif action == "SpawnBoat" then
		local boatId = cleanStr(payload.boatId, 64)
		if not boatId then return end
		local islId = cleanStr(payload.islandId, 64) or "north_docks"
		BoatService.spawnOwnedBoat(player, boatId, islId)
	elseif action == "SwitchAmmo" then
		local reqAmmo = cleanStr(payload.ammoType, 16)
		local nextAmmo = if reqAmmo == "Iron" or reqAmmo == "Chain" or reqAmmo == "Grape"
			then reqAmmo
			else NavalVesselRegistry.nextAmmo(session.profile.selectedAmmoType)
		session.profile.selectedAmmoType = nextAmmo
		session.dirty = true
		local boat = getSeatedOrNearbyBoat(player)
		if boat then
			boat:SetAttribute("AmmoType", nextAmmo)
		end
		local spec = NavalVesselRegistry.getAmmo(nextAmmo)
		notify(player, string.format("Ammo: %s — %s", spec.name, spec.desc), spec.accentColor)
		syncPlayer(player)
	elseif action == "SetCruiseMode" then
		local boat = getSeatedOrNearbyBoat(player)
		if boat then
			local mode = if payload.mode ~= nil and isFinite(payload.mode)
				then GamepadComfortConfig.sanitizeCruiseMode(payload.mode)
				else GamepadComfortConfig.nextCruiseMode(tonumber(boat:GetAttribute("CruiseThrottle")) or 0)
			boat:SetAttribute("CruiseThrottle", mode)
			notify(player, GamepadComfortConfig.CRUISE_LABELS[mode] or "CRUISE: OFF", Color3.fromRGB(214, 186, 98))
		end
	elseif action == "FireSalvo" then
		local dir = if typeof(payload.aimDir) == "Vector3" then payload.aimDir else nil
		local sf = cleanStr(payload.sideFilter, 16)
		handleFireSalvo(player, dir, sf)
	elseif action == "FireTurret" then
		local tIdx = intInRange(payload.turretIndex or 1, 1, 32)
		if not tIdx then return end
		local dir = if typeof(payload.aimDir) == "Vector3" then payload.aimDir else nil
		handleFireTurret(player, tIdx, dir)
	elseif action == "RepairHull" then
		local boat = getSeatedOrNearbyBoat(player)
		if boat then
			handleRepair(player, boat)
		end
	elseif action == "ClaimPatchKit" then
		BoatService.claimTimberPatchKit(player)
	elseif action == "DeckhandPatch" then
		local targetBoat = getSeatedOrNearbyBoat(player)
		if targetBoat then
			BoatService.deckhandPatchPlank(player, targetBoat)
		end
	elseif action == "ActivatePhaseSlip" then
		local boat = getSeatedOrNearbyBoat(player)
		if not boat then return end
		local vessel = NavalVesselRegistry.get((boat:GetAttribute("BoatTierId") :: string?) or "Ship_Dinghy")
		if not vessel.hasPhaseSlip then return end
		local now = os.clock()
		local cdMod = script.Parent and script.Parent:FindFirstChild("AbilityCooldownService")
		local cdSvc: any = nil
		if cdMod then
			local okC, svc = pcall(require, cdMod)
			if okC then cdSvc = svc end
		end
		if cdSvc and type(cdSvc.beginUse) == "function" then
			local allowed, rem = cdSvc.canStart(player, "Naval_PhaseSlip")
			if not allowed then
				if rem > 0 then
					notify(player, string.format("Wake Phase-Slip recharging (%.1fs)!", rem), Color3.fromRGB(172, 148, 214))
				end
				return
			end
			cdSvc.beginUse(player, "Naval_PhaseSlip")
			cdSvc.commitPostUse(player, "Naval_PhaseSlip", PHASE_SLIP_COOLDOWN_SEC)
		else
			local readyAt = phaseSlipCooldowns[player.UserId] or 0
			if now < readyAt then
				notify(player, string.format("Wake Phase-Slip recharging (%.1fs)!", readyAt - now), Color3.fromRGB(172, 148, 214))
				return
			end
			phaseSlipCooldowns[player.UserId] = now + PHASE_SLIP_COOLDOWN_SEC
		end
		boat:SetAttribute("PhaseSlipUntil", now + PHASE_SLIP_DURATION_SEC)
		notify(player, "MIST-VEIL WAKE PHASE-SLIP ACTIVE (2.5s hull immunity)!", Color3.fromRGB(172, 148, 214))
	end
end

local function handleTurretAimUnreliable(player: Player, payload: any)
	if not checkUnrelRate("TurretAimUnreliable", player.UserId, 20) then
		return
	end
	if not assertBinaryBuf(payload, BinaryPacketCodec.TURRET_FIRE_SIZE or 24) then
		return
	end
	local pkt = BinaryPacketCodec.unpackTurretFire(payload)
	if not pkt or not isFinite(pkt.aimX) or not isFinite(pkt.aimY) or not isFinite(pkt.aimZ) then
		return
	end
	local tIdx = intInRange(pkt.turretIdx, 1, 32)
	if not tIdx then
		return
	end
	local aimDir = Vector3.new(pkt.aimX, pkt.aimY, pkt.aimZ)
	-- ammoType == 15 is reserved for aim-only turret slewing without firing
	if pkt.ammoType == 15 then
		local boat = getSeatedOrNearbyBoat(player)
		if boat and boat:GetAttribute("Sinking") ~= true then
			boat:SetAttribute("LastTurretAimDir", aimDir)
		end
		return
	end
	handleFireTurret(player, tIdx, aimDir)
end

function BoatService.init(sessionGetter: ((Player) -> any)?)
	if initialized then
		return
	end
	initialized = true
	getSessionFn = sessionGetter
	ensureBoatsFolder()
	pcall(function()
		ParallelWorkerPool.init()
	end)

	pcall(function()
		Players.PlayerRemoving:Connect(function(player: Player)
			cleanupPlayerState(player.UserId)
		end)
	end)

	Remotes.getEvent("NavalAction").OnServerEvent:Connect(handleNavalAction)

	local getUnrelFn = (Remotes :: any).getUnreliableEvent
	if type(getUnrelFn) == "function" then
		local okUnrel, unrelEv = pcall(getUnrelFn, "TurretAimUnreliable")
		if okUnrel and unrelEv and unrelEv.OnServerEvent then
			unrelEv.OnServerEvent:Connect(handleTurretAimUnreliable)
		end
	end

	-- Backward-compatible FireCannon remote (sanitized)
	Remotes.getEvent("FireCannon").OnServerEvent:Connect(function(player: Player, boatModel: any, aimDir: any)
		if not checkRate("FireCannon", player.UserId, 10, 1.0) then return end
		if typeof(boatModel) ~= "Instance" or not boatModel:IsA("Model") then return end
		local dir = if typeof(aimDir) == "Vector3" then aimDir else nil
		handleFireSalvo(player, dir)
	end)

	-- Backward-compatible BoatRepair remote (0 V| OOC 5s, sanitized)
	Remotes.getEvent("BoatRepair").OnServerEvent:Connect(function(player: Player, boatModel: any)
		if not checkRate("BoatRepair", player.UserId, 4, 1.0) then return end
		if typeof(boatModel) ~= "Instance" or not boatModel:IsA("Model") then return end
		local hull = boatModel.PrimaryPart
		local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not hull or not hrp or (hrp.Position - hull.Position).Magnitude > 52 then return end
		handleRepair(player, boatModel)
	end)

	-- 6-Point GerstnerWaveField buoyancy (batched via ParallelWorkerPool), weather swell/crosswind, OOC regen & #16 90-deg waterfall spline
	RunService.Heartbeat:Connect(function(dt: number)
		local safeDt = math.clamp(dt, 0.001, 0.1)
		local t = Workspace:GetServerTimeNow()
		local isNight = Workspace:GetAttribute("IsNight") == true
		local clockNow = os.clock()

		-- Periodic stale cleanup on damagedModels (prevents unbounded growth for NPCs)
		for m, tickAt in pairs(damagedModels) do
			if not m.Parent or (clockNow - tickAt) > 120 then
				damagedModels[m] = nil
			end
		end

		local buoyancySpecs: { ParallelWorkerPool.ShipBuoyancySpec } = {}
		local liveEntries: { { boat: Model, hull: BasePart, vessel: any, weather: any, isCrystal: boolean } } = {}
		for i = #activeBoats, 1, -1 do
			local boat = activeBoats[i]
			local hull = boat.PrimaryPart
			if not boat.Parent or not hull then
				cleanupBoatState(boat)
				table.remove(activeBoats, i)
				continue
			end
			if boat:GetAttribute("Sinking") == true then
				continue
			end
			local vessel = NavalVesselRegistry.get((boat:GetAttribute("BoatTierId") :: string?) or "Ship_Dinghy")
			local isCrystal = vessel.hasSkyTrenchCrystal
			local maxTilt = math.rad(if isCrystal then 3.5 else 12)
			local weather = SeaWeatherConfig.sampleWeatherAt(hull.Position, t)
			table.insert(buoyancySpecs, {
				id = boat,
				cf = hull.CFrame,
				halfL = vessel.hullLength * 0.44,
				halfW = math.max(2.6, vessel.hullBeam * 0.46),
				serverTime = t,
				maxTiltRad = maxTilt,
				swellMult = weather.cell.swellMult,
			})
			table.insert(liveEntries, {
				boat = boat,
				hull = hull,
				vessel = vessel,
				weather = weather,
				isCrystal = isCrystal,
			})
		end

		local buoyancyResults = ParallelWorkerPool.runBatchBuoyancy(buoyancySpecs)

		for idx = 1, #liveEntries do
			local entry = liveEntries[idx]
			local boat = entry.boat
			local hull = entry.hull
			local vessel = entry.vessel
			local weather = entry.weather
			local isCrystal = entry.isCrystal
			local bRes = buoyancyResults[idx]
			local avgY = if bRes then bRes.avgY else Islands.OCEAN_Y
			local pitch = if bRes then bRes.pitch else 0
			local roll = if bRes then bRes.roll else 0

			-- Passive OOC hull regeneration on flagship tiers (Grand Clock Clipper, Bastion, Mirror-Glass, Starlight)
			local lastDmg = (boat:GetAttribute("LastDamageTick") :: number?) or 0
			if vessel.oocRegenPctPerSec > 0 and (clockNow - lastDmg) >= REPAIR_OUT_OF_COMBAT_SEC then
				local hp = (boat:GetAttribute("HullHp") :: number?) or vessel.maxHullHp
				local maxHp = (boat:GetAttribute("MaxHullHp") :: number?) or vessel.maxHullHp
				if hp < maxHp then
					local healed = math.min(maxHp, hp + maxHp * vessel.oocRegenPctPerSec * safeDt)
					boat:SetAttribute("HullHp", healed)
					updateHullBillboard(boat, healed, maxHp, vessel.name)
				end
			end

			local cf = hull.CFrame
			local lv = hull:FindFirstChild("BuoyancyVelocity") :: LinearVelocity?
			local align = hull:FindFirstChild("BuoyancyAlign") :: AlignOrientation?
			local helm = boat:FindFirstChild("HelmSeat") :: VehicleSeat?

			local forwardSpeed = 0
			local steer = 0
			local driver: Player? = nil
			local throttle = 0
			if helm then
				local occ = helm.Occupant
				if occ and occ.Parent then
					driver = Players:GetPlayerFromCharacter(occ.Parent)
				end
				throttle = helm.ThrottleFloat
				local cruise = tonumber(boat:GetAttribute("CruiseThrottle")) or 0
				if not driver then
					if cruise ~= 0 then
						boat:SetAttribute("CruiseThrottle", 0)
						cruise = 0
					end
				elseif throttle < -0.15 then
					if cruise ~= 0 then
						boat:SetAttribute("CruiseThrottle", 0)
						cruise = 0
					end
				elseif cruise > 0 and math.abs(throttle) <= 0.1 then
					throttle = cruise
				end
				local equipSpd = (boat:GetAttribute("ShipSpeedMult") :: number?) or 1.0
				local nightMult = if isNight then (1.0 + vessel.nightSpeedBonus) else 1.0
				local stormBonusMod = (boat:GetAttribute("StormSpeedBonusMod") :: number?) or 0
				local stormMult = if weather.cell.swellMult >= 1.35 then (1.0 + vessel.stormSpeedBonus + stormBonusMod) else 1.0
				local slowMult = if clockNow < ((boat:GetAttribute("RudderSlowUntil") :: number?) or 0) then 0.60 else 1.0
				forwardSpeed = throttle * vessel.speed * equipSpd * nightMult * stormMult * slowMult
				steer = -helm.SteerFloat * 1.5 * vessel.rudderAgilityMult
			end

			if driver ~= lastDriver[boat] then
				local prevDriver = lastDriver[boat]
				lastDriver[boat] = driver
				if driver then
					local podSvc = lazyService("HerbPodAndAwakeningService")
					if podSvc and type(podSvc.enforceSafeZonePodGuard) == "function" then
						pcall(podSvc.enforceSafeZonePodGuard, driver, "boat_seat")
					end
				end
				-- Unseat / driver exit during waterfall climb cleanly resets pitch/roll
				if prevDriver and not driver and waterfallActiveBoats[boat] then
					resetWaterfallOrientation(boat, true)
				end
				if not hull.Anchored then
					pcall(function()
						hull:SetNetworkOwner(driver)
					end)
				end
			end

			local _, yaw, _ = cf:ToOrientation()
			local nextYaw = yaw + steer * safeDt

			-- #16 Skyfall Trench 90-degree vertical waterfall spline lock with clean exit transition
			local inWaterfall, wfAlpha, _wfPos, wfTan = GerstnerWaveField.evaluateWaterfallSpline(hull.Position)
			if inWaterfall and driver and math.abs(throttle) > 0.1 then
				waterfallActiveBoats[boat] = true
				boat:SetAttribute("InWaterfallClimb", true)
				local climbDir = if throttle > 0 then 1 else -1
				local climbSpeed = math.max(36, math.abs(forwardSpeed) * 0.65)
				if align then
					local climbPitch = math.rad(if climbDir > 0 then (68 - wfAlpha * 18) else -48)
					align.CFrame = CFrame.Angles(0, nextYaw, 0) * CFrame.Angles(climbPitch, 0, 0)
				end
				if lv then
					lv.VectorVelocity = wfTan * (climbSpeed * climbDir)
				end
				continue
			elseif waterfallActiveBoats[boat] then
				-- Clean level AlignOrientation exit transition upon leaving spline or releasing helm
				resetWaterfallOrientation(boat, not driver)
			end

			local hydroLift = if vessel.hullStyle == "ClockworkHydroVane" and math.abs(forwardSpeed) > 40 then 1.1 else 0
			local targetY = avgY + 1.4 + vessel.hoverOffset + hydroLift

			if align then
				align.CFrame = CFrame.Angles(0, nextYaw, 0) * CFrame.Angles(pitch, 0, roll)
			end
			if lv then
				local look = CFrame.Angles(0, nextYaw, 0).LookVector
				local vy = math.clamp((targetY - hull.Position.Y) * 6.5, -28, 28)
				local driftVel = Vector3.zero
				if not isCrystal then
					local attr = boat:GetAttribute("CurrentDriftVel")
					if typeof(attr) == "Vector3" then
						driftVel = attr
					end
					local crosswindDragMult = (boat:GetAttribute("CrosswindDragMult") :: number?) or 1.0
					driftVel += weather.crosswindVec * (0.45 * crosswindDragMult)
				end
				lv.VectorVelocity = Vector3.new(look.X * forwardSpeed + driftVel.X, vy, look.Z * forwardSpeed + driftVel.Z)
			end
		end
	end)
end

return BoatService
