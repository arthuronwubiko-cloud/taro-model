--!strict
-- Sea Danger Zones Service (Levels 0..6, updated at 1 Hz):
--   * Sets player:SetAttribute("SeaDangerLevel", lvl)
--   * Tier 0 (Safe Harbor): < 450 studs from any permanent island (#0..#20)
--   * Tier 1-2 (Rough Waters): 450..1400 studs offshore
--   * Tier 3-4 (Abyssal Squall): 1400..2800 studs offshore (currents/whirlpool drag + humanoid Corsair gunboats)
--   * Tier 5-6 (Astral Rim): > 2800 studs offshore (strongest currents + Ghost Ship humanoid patrols)
--   * 100% immune to currents/whirlpool drag when riding a boat with hasSkyTrenchCrystal = true
--   * ZERO wild creatures/animals — 100% humanoid crews only!

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Islands = require(Shared:WaitForChild("Islands"))

local UPDATE_INTERVAL_SEC = 1.0
local MAX_ACTIVE_PATROLS = 6
local PATROL_DESPAWN_DIST = 650

local SeaDangerService = {}

local activePatrols: { Model } = {}
local patrolsFolder: Folder? = nil
local initialized = false

local function computeDangerLevel(pos: Vector3): number
	local nearest = Islands.getNearestIsland(pos)
	local flatPos = Vector3.new(pos.X, 0, pos.Z)
	local flatCenter = Vector3.new(nearest.center.X, 0, nearest.center.Z)
	local distFromEdge = math.max(0, (flatPos - flatCenter).Magnitude - nearest.radius)

	if distFromEdge < 450 then
		return 0
	elseif distFromEdge < 900 then
		return 1
	elseif distFromEdge < 1400 then
		return 2
	elseif distFromEdge < 2100 then
		return 3
	elseif distFromEdge < 2800 then
		return 4
	elseif distFromEdge < 4200 then
		return 5
	else
		return 6
	end
end

local function isRidingCrystalBoat(player: Player): boolean
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum then
		return false
	end
	local seat = hum.SeatPart
	if not seat then
		return false
	end
	local boatModel = seat:FindFirstAncestorOfClass("Model")
	if not boatModel then
		return false
	end
	return boatModel:GetAttribute("HasSkyTrenchCrystal") == true
end

-- Build a 100% humanoid Corsair or Ghost Ship patrol NPC boat (ZERO creatures/animals)
local function buildHumanoidPatrol(pos: Vector3, isGhostShip: boolean): Model
	local m = Instance.new("Model")
	m.Name = if isGhostShip then "GhostShipCorsairPatrol" else "CorsairGunboatPatrol"
	m:SetAttribute("IsSeaDangerPatrol", true)
	m:SetAttribute("IsGhostShip", isGhostShip)

	local hullColor = if isGhostShip then Color3.fromRGB(58, 78, 92) else Color3.fromRGB(74, 48, 36)
	local sailColor = if isGhostShip then Color3.fromRGB(118, 224, 212) else Color3.fromRGB(186, 48, 48)
	local hullMat = if isGhostShip then Enum.Material.Slate else Enum.Material.WoodPlanks

	local hull = Instance.new("Part")
	hull.Name = "Hull"
	hull.Size = Vector3.new(9.5, 3.2, 22)
	hull.Position = Vector3.new(pos.X, Islands.OCEAN_Y + 1.5, pos.Z)
	hull.Color = hullColor
	hull.Material = hullMat
	hull.Anchored = true
	hull.Parent = m
	m.PrimaryPart = hull

	local mast = Instance.new("Part")
	mast.Name = "Mast"
	mast.Size = Vector3.new(14, 0.85, 0.85)
	mast.CFrame = hull.CFrame * CFrame.new(0, 8.5, -1.5) * CFrame.Angles(0, 0, math.pi / 2)
	mast.Shape = Enum.PartType.Cylinder
	mast.Color = hullColor:Lerp(Color3.new(0, 0, 0), 0.25)
	mast.Material = hullMat
	mast.Anchored = true
	mast.CanCollide = false
	mast.Parent = m

	local sail = Instance.new("Part")
	sail.Name = "Sail"
	sail.Size = Vector3.new(9, 8.5, 0.3)
	sail.CFrame = hull.CFrame * CFrame.new(0, 9.5, -2.2)
	sail.Color = sailColor
	sail.Material = if isGhostShip then Enum.Material.Neon else Enum.Material.Fabric
	sail.Transparency = if isGhostShip then 0.35 else 0
	sail.Anchored = true
	sail.CanCollide = false
	sail.Parent = m

	-- Humanoid Captain Rig standing on deck (strictly humanoid — zero creatures!)
	local cap = Instance.new("Model")
	cap.Name = if isGhostShip then "PhantomCaptain" else "CorsairCaptain"
	cap.Parent = m

	local torso = Instance.new("Part")
	torso.Name = "HumanoidRootPart"
	torso.Size = Vector3.new(2, 2, 1)
	torso.CFrame = hull.CFrame * CFrame.new(0, 4.6, 2)
	torso.Color = if isGhostShip then Color3.fromRGB(82, 198, 212) else Color3.fromRGB(48, 42, 62)
	torso.Material = if isGhostShip then Enum.Material.Neon else Enum.Material.SmoothPlastic
	torso.Anchored = true
	torso.Parent = cap
	cap.PrimaryPart = torso

	local head = Instance.new("Part")
	head.Name = "Head"
	head.Size = Vector3.new(1.2, 1.2, 1.2)
	head.CFrame = torso.CFrame * CFrame.new(0, 1.7, 0)
	head.Color = if isGhostShip then Color3.fromRGB(168, 245, 232) else Color3.fromRGB(218, 178, 142)
	head.Material = if isGhostShip then Enum.Material.Neon else Enum.Material.SmoothPlastic
	head.Anchored = true
	head.Parent = cap

	local hum = Instance.new("Humanoid")
	hum.MaxHealth = if isGhostShip then 1200 else 650
	hum.Health = hum.MaxHealth
	hum.DisplayName = if isGhostShip then "Ghost Ship Captain" else "Corsair Gunboat Captain"
	hum.Parent = cap

	return m
end

local function ensurePatrolsFolder(): Folder
	if patrolsFolder and patrolsFolder.Parent then
		return patrolsFolder
	end
	local existing = Workspace:FindFirstChild("SeaDangerPatrols") :: Folder?
	if existing then
		patrolsFolder = existing
		return existing
	end
	local f = Instance.new("Folder")
	f.Name = "SeaDangerPatrols"
	f.Parent = Workspace
	patrolsFolder = f
	return f
end

function SeaDangerService.init()
	if initialized then
		return
	end
	initialized = true
	ensurePatrolsFolder()

	task.spawn(function()
		while true do
			local isFullMoon = Workspace:GetAttribute("IsFullMoon") == true
			local spawnChance = if isFullMoon then 0.25 else 0.16

			-- Prune destroyed or abandoned patrols
			for i = #activePatrols, 1, -1 do
				local patrol = activePatrols[i]
				local hull = patrol.PrimaryPart
				if not patrol.Parent or not hull then
					table.remove(activePatrols, i)
					continue
				end
				local keep = false
				for _, plr in ipairs(Players:GetPlayers()) do
					local hrp = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
					if hrp and (hrp.Position - hull.Position).Magnitude <= PATROL_DESPAWN_DIST then
						keep = true
						break
					end
				end
				if not keep then
					patrol:Destroy()
					table.remove(activePatrols, i)
				end
			end

			for _, player in ipairs(Players:GetPlayers()) do
				local char = player.Character
				local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
				if not hrp then
					player:SetAttribute("SeaDangerLevel", 0)
					continue
				end

				local lvl = computeDangerLevel(hrp.Position)
				player:SetAttribute("SeaDangerLevel", lvl)

				-- Tier 3..6: Apply current/whirlpool drag UNLESS riding a Sky-Trench Crystal boat
				if lvl >= 3 and hrp.Position.Y <= Islands.OCEAN_Y + 28 then
					if not isRidingCrystalBoat(player) then
						local pullStrength = (lvl - 2) * 4.5
						local angle = Workspace:GetServerTimeNow() * 0.45 + player.UserId
						local drift = Vector3.new(math.cos(angle) * pullStrength, 0, math.sin(angle) * pullStrength)
						hrp.AssemblyLinearVelocity = hrp.AssemblyLinearVelocity + drift * 0.18
					end

					-- Chance to spawn humanoid Corsair/Ghost Ship patrol near player
					if #activePatrols < MAX_ACTIVE_PATROLS and math.random() < spawnChance then
						local spawnAngle = math.random() * math.pi * 2
						local spawnOffset = Vector3.new(math.cos(spawnAngle) * 145, 0, math.sin(spawnAngle) * 145)
						local patrol = buildHumanoidPatrol(hrp.Position + spawnOffset, lvl >= 5 or isFullMoon)
						patrol.Parent = ensurePatrolsFolder()
						table.insert(activePatrols, patrol)
					end
				end
			end

			task.wait(UPDATE_INTERVAL_SEC)
		end
	end)
end

return SeaDangerService
