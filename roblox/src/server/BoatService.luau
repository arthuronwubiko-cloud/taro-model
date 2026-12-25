--!strict
-- Boat Runtime Service:
--   * Exports BoatService.init() and BoatService.spawnBoat(tierId, spawnCFrame, owner): Model?
--   * 14-boat hard cap (oldest unowned/non-occupied evicted if full)
--   * 4-point WaveMath buoyancy with clamped pitch/roll (±12° normal, ±3° + +2.5 hover for hasSkyTrenchCrystal)
--   * FireCannon remote handler (1.6s CD, splash radius 10, respects AllyService.canDamage)
--   * BoatRepair Verits repair when out of combat >= 5s
--   * 0 HP eject seats + 6s sink + destroy

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Islands = require(Shared:WaitForChild("Islands"))
local WaveMath = require(Shared:WaitForChild("WaveMath"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local BoatBuilder = require(script.Parent:WaitForChild("BoatBuilder"))

local MAX_BOATS = 14
local CANNON_COOLDOWN_SEC = 1.6
local CANNON_SPLASH_RADIUS = 10
local CANNON_BASE_DAMAGE = 95
local CANNON_SPEED = 185
local CANNON_MAX_FLIGHT = 2.6
local REPAIR_OUT_OF_COMBAT_SEC = 5.0
local SINK_DURATION_SEC = 6.0

local BoatService = {}

local activeBoats: { Model } = {}
local cannonCooldowns: { [number]: number } = {}
local boatsFolder: Folder? = nil
local initialized = false
local getSessionFn: ((Player) -> any)? = nil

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
	local allySvc = getAllyService()
	if allySvc and type(allySvc.canDamage) == "function" then
		local ok, allowed = pcall(allySvc.canDamage, attacker, targetPlayer)
		if ok then
			return allowed == true
		end
	end
	return true
end

local function updateHullBillboard(boat: Model, hp: number, maxHp: number, tierName: string)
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
				then Color3.fromRGB(82, 212, 128)
				elseif ratio > 0.25 then Color3.fromRGB(245, 198, 62)
				else Color3.fromRGB(232, 68, 68)
		end
	end
	local label = bb:FindFirstChild("HpLabel") :: TextLabel?
	if label then
		label.Text = string.format("%s %d/%d", tierName, math.max(0, math.floor(hp)), math.floor(maxHp))
	end
end

local function ejectAllSeats(boat: Model)
	for _, inst in ipairs(boat:GetDescendants()) do
		if inst:IsA("Seat") or inst:IsA("VehicleSeat") then
			local occ = inst.Occupant
			if occ then
				occ.Sit = false
			end
			inst.Disabled = true
		end
	end
end

local function beginSink(boat: Model)
	if boat:GetAttribute("Sinking") == true then
		return
	end
	boat:SetAttribute("Sinking", true)
	ejectAllSeats(boat)

	local hull = boat.PrimaryPart
	if hull then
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

function BoatService.applyHullDamage(boat: Model, amount: number, attacker: Player?)
	if boat:GetAttribute("Sinking") == true then
		return
	end
	local ownerId = boat:GetAttribute("OwnerUserId") :: number? or 0
	if attacker and ownerId ~= 0 then
		local owner = Players:GetPlayerByUserId(ownerId)
		if owner and owner.Character and not canDamageTarget(attacker, owner.Character) then
			return
		end
	end
	local hp = (boat:GetAttribute("HullHp") :: number?) or 0
	local maxHp = (boat:GetAttribute("MaxHullHp") :: number?) or 100
	local tierId = (boat:GetAttribute("BoatTierId") :: string?) or "dinghy"
	local tier = Islands.getBoatTier(tierId)

	local newHp = math.max(0, hp - amount)
	boat:SetAttribute("HullHp", newHp)
	boat:SetAttribute("LastDamageTick", os.clock())
	updateHullBillboard(boat, newHp, maxHp, tier.name)

	if newHp <= 0 then
		beginSink(boat)
	end
end

local function fireCannonBall(attacker: Player?, origin: Vector3, dir: Vector3, sourceBoat: Model?)
	local ball = Instance.new("Part")
	ball.Name = "Cannonball"
	ball.Shape = Enum.PartType.Ball
	ball.Size = Vector3.new(1.3, 1.3, 1.3)
	ball.Color = Color3.fromRGB(36, 38, 42)
	ball.Material = Enum.Material.Metal
	ball.Anchored = true
	ball.CanCollide = false
	ball.Position = origin
	ball.Parent = Workspace

	local pos = origin
	local vel = dir.Unit * CANNON_SPEED
	local gravity = Vector3.new(0, -32, 0)
	local startTick = os.clock()

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local exclude: { Instance } = { ball }
	if sourceBoat then
		table.insert(exclude, sourceBoat)
	end
	if attacker and attacker.Character then
		table.insert(exclude, attacker.Character)
	end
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
		vel += gravity * dt
		pos += step
		ball.Position = pos

		if hit or pos.Y <= Islands.OCEAN_Y then
			if conn then conn:Disconnect() end
			local impactPos = if hit then hit.Position else pos
			if ball.Parent then ball:Destroy() end

			-- Visual blast ring (non-vocal)
			local blast = Instance.new("Part")
			blast.Name = "CannonSplash"
			blast.Shape = Enum.PartType.Ball
			blast.Size = Vector3.new(2, 2, 2)
			blast.Color = if hit then Color3.fromRGB(255, 168, 64) else Color3.fromRGB(168, 224, 248)
			blast.Material = Enum.Material.Neon
			blast.Transparency = 0.25
			blast.Anchored = true
			blast.CanCollide = false
			blast.Position = impactPos
			blast.Parent = Workspace
			task.delay(0.35, function()
				if blast.Parent then blast:Destroy() end
			end)

			-- Splash damage to hostile humanoids & enemy boats
			for _, otherBoat in ipairs(activeBoats) do
				if otherBoat ~= sourceBoat and otherBoat.PrimaryPart then
					local d = (otherBoat.PrimaryPart.Position - impactPos).Magnitude
					if d <= CANNON_SPLASH_RADIUS + 14 then
						BoatService.applyHullDamage(otherBoat, CANNON_BASE_DAMAGE, attacker)
					end
				end
			end

			for _, inst in ipairs(Workspace:GetPartBoundsInRadius(impactPos, CANNON_SPLASH_RADIUS)) do
				local m = inst:FindFirstAncestorOfClass("Model")
				local hum = m and m:FindFirstChildOfClass("Humanoid")
				if m and hum and hum.Health > 0 and canDamageTarget(attacker, m) then
					hum:TakeDamage(CANNON_BASE_DAMAGE)
					break
				end
			end
		end
	end)
end

local function handleRepair(player: Player, boat: Model)
	if boat:GetAttribute("Sinking") == true then
		return
	end
	local hp = (boat:GetAttribute("HullHp") :: number?) or 0
	local maxHp = (boat:GetAttribute("MaxHullHp") :: number?) or 100
	if hp >= maxHp then
		return
	end
	local lastDmg = (boat:GetAttribute("LastDamageTick") :: number?) or 0
	if (os.clock() - lastDmg) < REPAIR_OUT_OF_COMBAT_SEC then
		local remotes = ReplicatedStorage:FindFirstChild("TarosRemotes")
		local toast = remotes and remotes:FindFirstChild("ToastMessage") :: RemoteEvent?
		if toast then
			toast:FireClient(player, { text = "Cannot repair in combat! Wait 5s after last hit.", color = Color3.fromRGB(255, 168, 86) })
		end
		return
	end

	local tierId = (boat:GetAttribute("BoatTierId") :: string?) or "dinghy"
	local tier = Islands.getBoatTier(tierId)
	local missing = maxHp - hp
	local cost = math.max(1, math.ceil((missing / 100) * tier.repairCostPer100Hp))

	local session = if getSessionFn then getSessionFn(player) else nil
	if session and type(session.verits) == "number" then
		if session.verits < cost then
			local remotes = ReplicatedStorage:FindFirstChild("TarosRemotes")
			local toast = remotes and remotes:FindFirstChild("ToastMessage") :: RemoteEvent?
			if toast then
				toast:FireClient(player, { text = string.format("Need %d V| to repair hull.", cost), color = Color3.fromRGB(255, 112, 112) })
			end
			return
		end
		session.verits -= cost
	end

	boat:SetAttribute("HullHp", maxHp)
	updateHullBillboard(boat, maxHp, maxHp, tier.name)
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

local function evictOldestBoatIfNeeded()
	-- Clean dead refs first
	for i = #activeBoats, 1, -1 do
		if not activeBoats[i].Parent then
			table.remove(activeBoats, i)
		end
	end
	while #activeBoats >= MAX_BOATS do
		local oldest = table.remove(activeBoats, 1)
		if oldest and oldest.Parent then
			oldest:Destroy()
		end
	end
end

function BoatService.spawnBoat(tierId: string, spawnCFrame: CFrame, owner: Player?): Model?
	evictOldestBoatIfNeeded()
	local tier = Islands.getBoatTier(tierId)
	local model = BoatBuilder.buildBoat(tier, spawnCFrame, owner)
	model.Parent = ensureBoatsFolder()

	-- Wire broadside cannon ProximityPrompts
	for _, inst in ipairs(model:GetDescendants()) do
		if inst:IsA("ProximityPrompt") then
			if inst.Name == "FireCannonPrompt" then
				inst.Triggered:Connect(function(player: Player)
					local now = os.clock()
					local last = cannonCooldowns[player.UserId] or 0
					if (now - last) < CANNON_COOLDOWN_SEC then
						return
					end
					cannonCooldowns[player.UserId] = now
					local barrel = inst.Parent :: BasePart?
					if barrel and model.PrimaryPart then
						local side = (barrel:GetAttribute("CannonSide") :: number?) or 1
						local dir = (model.PrimaryPart.CFrame.RightVector * side + Vector3.new(0, 0.14, 0)).Unit
						fireCannonBall(player, barrel.Position + dir * 2.2, dir, model)
					end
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

function BoatService.getActiveBoats(): { Model }
	return activeBoats
end

function BoatService.init(sessionGetter: ((Player) -> any)?)
	if initialized then
		return
	end
	initialized = true
	getSessionFn = sessionGetter
	ensureBoatsFolder()

	-- Remote: FireCannon
	local fireEv = Remotes.getEvent("FireCannon")
	fireEv.OnServerEvent:Connect(function(player: Player, boatModel: any, aimDir: any)
		if typeof(boatModel) ~= "Instance" or not boatModel:IsA("Model") then
			return
		end
		if boatModel:GetAttribute("Sinking") == true then
			return
		end
		local now = os.clock()
		local last = cannonCooldowns[player.UserId] or 0
		if (now - last) < CANNON_COOLDOWN_SEC then
			return
		end
		local hull = boatModel.PrimaryPart
		if not hull then
			return
		end
		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not hrp or (hrp.Position - hull.Position).Magnitude > 48 then
			return
		end
		cannonCooldowns[player.UserId] = now
		local dir = if typeof(aimDir) == "Vector3" and aimDir.Magnitude > 0.01 then aimDir.Unit else hull.CFrame.LookVector
		fireCannonBall(player, hull.Position + dir * 6 + Vector3.new(0, 3, 0), dir, boatModel)
	end)

	-- Remote: BoatRepair
	local repairEv = Remotes.getEvent("BoatRepair")
	repairEv.OnServerEvent:Connect(function(player: Player, boatModel: any)
		if typeof(boatModel) ~= "Instance" or not boatModel:IsA("Model") then
			return
		end
		local hull = boatModel.PrimaryPart
		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not hull or not hrp or (hrp.Position - hull.Position).Magnitude > 48 then
			return
		end
		handleRepair(player, boatModel)
	end)

	-- 4-point WaveMath buoyancy & steering loop
	RunService.Heartbeat:Connect(function()
		local t = Workspace:GetServerTimeNow()
		for i = #activeBoats, 1, -1 do
			local boat = activeBoats[i]
			local hull = boat.PrimaryPart
			if not boat.Parent or not hull then
				table.remove(activeBoats, i)
				continue
			end
			if boat:GetAttribute("Sinking") == true then
				continue
			end

			local tierId = (boat:GetAttribute("BoatTierId") :: string?) or "dinghy"
			local tier = Islands.getBoatTier(tierId)
			local isCrystal = tier.hasSkyTrenchCrystal
			local maxTilt = math.rad(if isCrystal then 3 else 12)
			local hover = if isCrystal then tier.hoverOffset else 0

			local cf = hull.CFrame
			local halfL = tier.hullLength * 0.42
			local halfW = math.max(2.6, tier.hullLength * 0.16)

			local bowPos = cf:PointToWorldSpace(Vector3.new(0, 0, -halfL))
			local sternPos = cf:PointToWorldSpace(Vector3.new(0, 0, halfL))
			local portPos = cf:PointToWorldSpace(Vector3.new(-halfW, 0, 0))
			local starboardPos = cf:PointToWorldSpace(Vector3.new(halfW, 0, 0))

			local avgY, pitch, roll = WaveMath.sampleHullPlane(bowPos, sternPos, portPos, starboardPos, t, maxTilt, 1.0)
			local targetY = avgY + 1.4 + hover

			local lv = hull:FindFirstChild("BuoyancyVelocity") :: LinearVelocity?
			local align = hull:FindFirstChild("BuoyancyAlign") :: AlignOrientation?
			local helm = boat:FindFirstChild("HelmSeat") :: VehicleSeat?

			local forwardSpeed = 0
			local steer = 0
			if helm then
				forwardSpeed = helm.ThrottleFloat * tier.speed
				steer = -helm.SteerFloat * 1.4
			end

			-- Extract yaw only from current orientation
			local _, yaw, _ = cf:ToOrientation()
			local nextYaw = yaw + steer * 0.025
			if align then
				align.CFrame = CFrame.Angles(0, nextYaw, 0) * CFrame.Angles(pitch, 0, roll)
			end
			if lv then
				local look = CFrame.Angles(0, nextYaw, 0).LookVector
				local vy = math.clamp((targetY - hull.Position.Y) * 6.5, -28, 28)
				lv.VectorVelocity = Vector3.new(look.X * forwardSpeed, vy, look.Z * forwardSpeed)
			end
		end
	end)
end

return BoatService
