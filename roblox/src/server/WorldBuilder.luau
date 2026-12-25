--!strict
-- Organic Non-Square 21-Island First Sea Builder + 6 Vaulted Phenomena in ServerStorage.VaultedPhenomena
-- Features:
--   * Multi-octave Perlin/Simplex jagged coastlines & multi-part split-gorge/chained-islet layouts
--   * Selective handcrafted caves ONLY on #5, #7, #11, #13, #14, #15, #19
--   * Walk-through Fake Walls (CanCollide = false, tagged "FakeWall") hiding secret teachers/sellers/sanctuaries
--   * Dockside Persistent Home Point Anchors + 6-Tier Boat Dealers on EVERY permanent island (#0..#20)
--   * PBR Future Lighting & Atmosphere calibration

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Islands = require(Shared:WaitForChild("Islands"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local NpcRigBuilder = require(script.Parent:WaitForChild("NpcRigBuilder"))

local WorldBuilder = {}

-- Populated at build time for EnemyAIServer & WildFruitTreeService
WorldBuilder.ISLAND_MOB_SPAWNS = {} :: { [number]: { Vector3 } }
WorldBuilder.ISLAND_BOSS_SPAWNS = {} :: { [number]: Vector3 }
WorldBuilder.FRUIT_SPAWN_TREES = {} :: { Vector3 }

local function makePart(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function addPrompt(parent: BasePart, actionText: string, objectText: string, stationKey: string, extra: { [string]: any }?)
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = actionText
	prompt.ObjectText = objectText
	prompt.KeyboardCode = Enum.KeyCode.E
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 15
	prompt.RequiresLineOfSight = false
	prompt.Parent = parent

	prompt.Triggered:Connect(function(player: Player)
		local payload: { [string]: any } = {
			station = stationKey,
			stationPos = parent.Position,
		}
		if extra then
			for k, v in pairs(extra) do
				payload[k] = v
			end
		end
		Remotes.getEvent("OpenStation"):FireClient(player, payload)
	end)
end

-- Sculpt an organic non-square "circle-ish" landmass using radial Perlin noise lobes
local function sculptOrganicLobe(parent: Instance, center: Vector3, baseRadius: number, seed: number, topColor: Color3, shoreColor: Color3, topMat: Enum.Material)
	local segments = 14
	for i = 1, segments do
		local ang = (i / segments) * math.pi * 2
		local n1 = math.noise(math.cos(ang) * 1.4, math.sin(ang) * 1.4, seed * 0.13)
		local n2 = math.noise(math.cos(ang) * 3.1, math.sin(ang) * 3.1, seed * 0.37)
		local r = baseRadius * (0.78 + n1 * 0.24 + n2 * 0.10)
		local lobeR = r * 0.48
		local offset = Vector3.new(math.cos(ang) * (r * 0.56), 0, math.sin(ang) * (r * 0.56))

		-- Shore wedge
		local shore = makePart(
			parent,
			"ShoreLobe_" .. tostring(i),
			Vector3.new(6, lobeR * 2.2, lobeR * 2.2),
			CFrame.new(center + offset + Vector3.new(0, -3.0, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			shoreColor,
			Enum.Material.Sand
		)
		shore.Shape = Enum.PartType.Cylinder

		-- Elevated jagged turf lobe
		local elev = 0.8 + math.abs(n1) * 3.2
		local turf = makePart(
			parent,
			"TurfLobe_" .. tostring(i),
			Vector3.new(2.6 + elev, lobeR * 1.9, lobeR * 1.9),
			CFrame.new(center + offset + Vector3.new(0, elev * 0.4, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			topColor,
			topMat
		)
		turf.Shape = Enum.PartType.Cylinder
	end

	-- Core plateau so center combat area is smooth & playable
	local core = makePart(
		parent,
		"CorePlateau",
		Vector3.new(4.2, baseRadius * 1.25, baseRadius * 1.25),
		CFrame.new(center + Vector3.new(0, 0.2, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		topColor,
		topMat
	)
	core.Shape = Enum.PartType.Cylinder
end

-- Build a FruitSpawnTree (tagged for WildFruitTreeService 3/day spawner, max 1 fruit per tree)
local function addFruitTree(parent: Instance, pos: Vector3, leafColor: Color3)
	makePart(parent, "FruitTreeTrunk", Vector3.new(2.4, 13, 2.4), CFrame.new(pos + Vector3.new(0, 6.5, 0)), Color3.fromRGB(96, 62, 38), Enum.Material.Wood)
	local canopy = makePart(parent, "FruitSpawnTree", Vector3.new(12, 8.5, 12), CFrame.new(pos + Vector3.new(0, 14.5, 0)), leafColor, Enum.Material.Grass)
	canopy.Shape = Enum.PartType.Ball
	CollectionService:AddTag(canopy, "FruitSpawnTree")
	table.insert(WorldBuilder.FRUIT_SPAWN_TREES, pos + Vector3.new(0, 2.2, 0))
end

-- Selective Handcrafted Cave (ONLY on flagged islands #5, #7, #11, #13, #14, #15, #19)
local function addSelectiveCave(parent: Instance, center: Vector3, radius: number, rockColor: Color3, accentColor: Color3)
	local cavePos = center + Vector3.new(radius * 0.42, 4, -radius * 0.35)
	makePart(parent, "CaveArchLeft", Vector3.new(6, 16, 18), CFrame.new(cavePos + Vector3.new(-8, 6, 0)), rockColor, Enum.Material.Slate)
	makePart(parent, "CaveArchRight", Vector3.new(6, 16, 18), CFrame.new(cavePos + Vector3.new(8, 6, 0)), rockColor, Enum.Material.Slate)
	makePart(parent, "CaveRoof", Vector3.new(22, 5, 20), CFrame.new(cavePos + Vector3.new(0, 15, 0)), rockColor, Enum.Material.Slate)
	makePart(parent, "CaveBack", Vector3.new(22, 16, 4), CFrame.new(cavePos + Vector3.new(0, 6, -9)), rockColor, Enum.Material.Slate)
	local crystal = makePart(parent, "CaveCrystal", Vector3.new(2.4, 5.5, 2.4), CFrame.new(cavePos + Vector3.new(0, 2.8, -4)), accentColor, Enum.Material.Neon)
	local pl = Instance.new("PointLight")
	pl.Color = accentColor
	pl.Range = 28
	pl.Brightness = 1.8
	pl.Parent = crystal
end

-- Flush Walk-Through Fake Wall (CanCollide = false, shimmers under Observation Haki K)
local function addFakeWallChamber(parent: Instance, isl: Islands.IslandDef)
	if not isl.fakeWallSecret then
		return
	end
	local chamberPos = isl.center + Vector3.new(-isl.radius * 0.42, 4, -isl.radius * 0.32)
	-- Solid outer walls
	makePart(parent, "SecretWallL", Vector3.new(2, 12, 14), CFrame.new(chamberPos + Vector3.new(-7, 5, 0)), isl.shoreColor, Enum.Material.Slate)
	makePart(parent, "SecretWallR", Vector3.new(2, 12, 14), CFrame.new(chamberPos + Vector3.new(7, 5, 0)), isl.shoreColor, Enum.Material.Slate)
	makePart(parent, "SecretWallB", Vector3.new(16, 12, 2), CFrame.new(chamberPos + Vector3.new(0, 5, -7)), isl.shoreColor, Enum.Material.Slate)
	makePart(parent, "SecretRoof", Vector3.new(16, 2, 16), CFrame.new(chamberPos + Vector3.new(0, 11.5, 0)), isl.shoreColor, Enum.Material.Slate)

	-- Flush illusory walk-through front wall!
	local fakeWall = makePart(parent, "FakeWall", Vector3.new(12, 11, 1.4), CFrame.new(chamberPos + Vector3.new(0, 5, 7)), isl.shoreColor, Enum.Material.Slate)
	fakeWall.CanCollide = false
	CollectionService:AddTag(fakeWall, "FakeWall")

	-- Secret Master / Awakener NPC inside the chamber
	local npc = NpcRigBuilder.buildRig({
		name = if isl.sanctuaryId then ("Awakener Sanctuary " .. tostring(isl.sanctuaryId)) else "Secret Master",
		title = isl.fakeWallSecret,
		position = chamberPos + Vector3.new(0, 0.5, -2),
		skinColor = Color3.fromRGB(206, 184, 174),
		torsoColor = Color3.fromRGB(38, 28, 62),
		limbColor = Color3.fromRGB(26, 22, 44),
		accentColor = isl.accentColor,
		eyeColor = isl.accentColor,
		cloakColor = Color3.fromRGB(22, 18, 38),
		hasCrown = isl.sanctuaryId ~= nil,
		anchored = true,
	})
	npc.Parent = parent
	if npc.PrimaryPart then
		local stationKey = if isl.sanctuaryId then "PathwayAwakener" else "SwordSeller"
		addPrompt(npc.PrimaryPart, "Speak to Secret Master", isl.fakeWallSecret, stationKey, {
			islandIndex = isl.index,
			sanctuaryId = isl.sanctuaryId,
		})
	end
end

-- Build Dock + Persistent Home Point Anchor + 6-Tier Boat Dealer on EVERY island (#0..#20)
local function addDockAndHomeAnchor(parent: Instance, isl: Islands.IslandDef)
	local dockPos = Islands.getDockPosition(isl)
	local boatPos = Islands.getBoatSpawnPosition(isl)
	local dir = Vector3.new(boatPos.X - dockPos.X, 0, boatPos.Z - dockPos.Z).Unit

	local pier = makePart(
		parent,
		"WoodenPier",
		Vector3.new(12, 1.4, 24),
		CFrame.lookAt(dockPos + dir * 10, boatPos),
		Color3.fromRGB(118, 82, 48),
		Enum.Material.WoodPlanks
	)

	-- Persistent Home Point Anchor Crystal
	local anchorCrystal = makePart(
		parent,
		"HomePointAnchor",
		Vector3.new(2.2, 6.2, 2.2),
		CFrame.new(dockPos + Vector3.new(-5, 4.2, 0)),
		Color3.fromRGB(98, 232, 255),
		Enum.Material.Neon
	)
	addPrompt(anchorCrystal, "Set Home Point", "Home Anchor (" .. isl.name .. ")", "SetHomePoint", {
		islandId = isl.id,
		islandName = isl.name,
	})

	-- Dockside Boat Dealer NPC
	local dealer = NpcRigBuilder.buildRig({
		name = "Boat Dealer",
		title = "6-TIER BOATS & SAILING [E]",
		position = dockPos + Vector3.new(5, 1.5, 0),
		skinColor = Color3.fromRGB(214, 168, 134),
		torsoColor = Color3.fromRGB(28, 72, 118),
		limbColor = Color3.fromRGB(24, 48, 78),
		accentColor = Color3.fromRGB(98, 224, 255),
		eyeColor = Color3.fromRGB(160, 240, 255),
		anchored = true,
	})
	dealer.Parent = parent
	if dealer.PrimaryPart then
		addPrompt(dealer.PrimaryPart, "Open Boat Dealer", "Boats & Chart (" .. isl.name .. ")", "BoatDealer", {
			islandId = isl.id,
		})
	end

	-- Keep pier referenced cleanly
	pier.CastShadow = true
end

-- Spawn a drivable boat from the 6-Tier Boat Catalog
function WorldBuilder.spawnBoat(islandId: string, boatId: string): Model?
	local isl = Islands.getById(islandId)
	if not isl then
		return nil
	end
	local tier = Islands.getBoatTier(boatId)

	local boatsFolder = Workspace:FindFirstChild("TarosBoats")
	if not boatsFolder then
		boatsFolder = Instance.new("Folder")
		boatsFolder.Name = "TarosBoats"
		boatsFolder.Parent = Workspace
	end

	local children = boatsFolder:GetChildren()
	if #children >= 10 then
		children[1]:Destroy()
	end

	local boat = Instance.new("Model")
	boat.Name = "Boat_" .. tier.id

	local spawnPos = Islands.getBoatSpawnPosition(isl)
	local hull = Instance.new("Part")
	hull.Name = "Hull"
	hull.Size = Vector3.new(8.5, 2.4, tier.hullLength)
	hull.Color = tier.hullColor
	hull.Material = Enum.Material.WoodPlanks
	hull.CFrame = CFrame.new(spawnPos + Vector3.new(0, 1.4, 0))
	hull.Parent = boat

	local seat = Instance.new("VehicleSeat")
	seat.Name = "DriverSeat"
	seat.Size = Vector3.new(2.4, 1, 2.4)
	seat.Color = Color3.fromRGB(48, 36, 28)
	seat.MaxSpeed = tier.speed
	seat.Torque = 28
	seat.TurnSpeed = 2.6
	seat.CFrame = hull.CFrame * CFrame.new(0, 1.7, 2)
	seat.Parent = boat

	local mast = Instance.new("Part")
	mast.Name = "Mast"
	mast.Size = Vector3.new(0.9, 13, 0.9)
	mast.Color = Color3.fromRGB(92, 58, 34)
	mast.Material = Enum.Material.Wood
	mast.CFrame = hull.CFrame * CFrame.new(0, 7.5, -1)
	mast.Parent = boat

	local sail = Instance.new("Part")
	sail.Name = "Sail"
	sail.Size = Vector3.new(8.5, 7.5, 0.35)
	sail.Color = tier.sailColor
	sail.Material = Enum.Material.Fabric
	sail.CFrame = hull.CFrame * CFrame.new(0, 8.8, -1.6)
	sail.Parent = boat

	for _, p in ipairs({ seat, mast, sail }) do
		local w = Instance.new("WeldConstraint")
		w.Part0 = hull
		w.Part1 = p
		w.Parent = p
	end

	local att = Instance.new("Attachment")
	att.Parent = hull
	local alignOrient = Instance.new("AlignOrientation")
	alignOrient.Mode = Enum.OrientationAlignmentMode.OneAttachment
	alignOrient.Attachment0 = att
	alignOrient.MaxTorque = 120000
	alignOrient.Responsiveness = 12
	alignOrient.Parent = hull

	task.spawn(function()
		local yaw = 0
		while boat.Parent and hull.Parent do
			local dt = task.wait(0.05)
			if seat.Occupant then
				yaw -= seat.SteerFloat * 1.9 * dt
				alignOrient.CFrame = CFrame.Angles(0, yaw, 0)
				local fwd = hull.CFrame.LookVector
				local spd = seat.ThrottleFloat * tier.speed
				hull.AssemblyLinearVelocity = Vector3.new(fwd.X * spd, (Islands.OCEAN_Y + 1.4 - hull.Position.Y) * 6, fwd.Z * spd)
			else
				alignOrient.CFrame = CFrame.Angles(0, yaw, 0)
				hull.AssemblyLinearVelocity = Vector3.new(hull.AssemblyLinearVelocity.X * 0.88, (Islands.OCEAN_Y + 1.4 - hull.Position.Y) * 6, hull.AssemblyLinearVelocity.Z * 0.88)
			end
		end
	end)

	boat.PrimaryPart = hull
	boat.Parent = boatsFolder
	return boat
end

-- Build #0 Sanctuary of the Tarot (Peaceful Center Hub NPCs)
local function populateSanctuaryHub(hubFolder: Folder, isl: Islands.IslandDef)
	local npcSpecs = {
		{ name = "Fruit Gacha Dealer", title = "RANDOM DEVIL FRUIT (V|)", pos = Vector3.new(-28, 3, -18), station = "FruitGacha", col = Color3.fromRGB(192, 102, 255) },
		{ name = "Pathway Gacha Oracle", title = "1/30 EQUAL-ODDS PATHWAY", pos = Vector3.new(28, 3, -18), station = "PathwayGacha", col = Color3.fromRGB(102, 232, 248) },
		{ name = "Devil Fruit Trader", title = "STOCK (V|) & PERM ROBUX", pos = Vector3.new(-28, 3, 22), station = "FruitTrader", col = Color3.fromRGB(255, 198, 62) },
		{ name = "Stat Refund Mystic", title = "REFUND STATS (2,500 TAROTS)", pos = Vector3.new(28, 3, 22), station = "StatRefund", col = Color3.fromRGB(255, 132, 48) },
		{ name = "Safe-Zone Trading Table", title = "TRADE FRUITS & CATALYSTS", pos = Vector3.new(0, 3, 30), station = "TradingTable", col = Color3.fromRGB(82, 232, 138) },
		{ name = "Title Specialist", title = "EQUIP TITLES (105+) [E]", pos = Vector3.new(0, 3, -30), station = "TitleSpecialist", col = Color3.fromRGB(245, 206, 98) },
	}
	for _, spec in ipairs(npcSpecs) do
		local rig = NpcRigBuilder.buildRig({
			name = spec.name,
			title = spec.title,
			position = isl.center + spec.pos,
			skinColor = Color3.fromRGB(224, 202, 188),
			torsoColor = Color3.fromRGB(36, 32, 56),
			limbColor = Color3.fromRGB(26, 24, 42),
			accentColor = spec.col,
			eyeColor = spec.col,
			cloakColor = Color3.fromRGB(24, 20, 44),
			hasCrown = true,
			anchored = true,
		})
		rig.Parent = hubFolder
		if rig.PrimaryPart then
			addPrompt(rig.PrimaryPart, "Interact", spec.name, spec.station, { islandIndex = 0 })
		end
	end

	-- Top-Aura Leaderboard Statue Plinth in Center
	local statueBase = makePart(hubFolder, "TopAuraPlinth", Vector3.new(16, 4, 16), CFrame.new(isl.center + Vector3.new(0, 3.5, 0)), Color3.fromRGB(218, 178, 68), Enum.Material.Marble)
	local statue = NpcRigBuilder.buildRig({
		name = "Top Aura Sovereign",
		title = "GLOBAL AURA LEADERBOARD",
		position = isl.center + Vector3.new(0, 6, 0),
		scale = 1.65,
		skinColor = Color3.fromRGB(245, 212, 112),
		torsoColor = Color3.fromRGB(224, 178, 52),
		limbColor = Color3.fromRGB(198, 152, 42),
		accentColor = Color3.fromRGB(255, 236, 132),
		eyeColor = Color3.fromRGB(255, 255, 255),
		hasCrown = true,
		anchored = true,
	})
	statue.Parent = hubFolder
	statueBase.CastShadow = true
end

-- Build all 6 Vaulted Phenomena inside ServerStorage.VaultedPhenomena
local function buildVaultedPhenomena()
	local vault = ServerStorage:FindFirstChild("VaultedPhenomena") :: Folder?
	if vault then
		vault:Destroy()
	end
	vault = Instance.new("Folder")
	vault.Name = "VaultedPhenomena"
	vault.Parent = ServerStorage

	for _, ph in ipairs(Islands.PHENOMENA) do
		local model = Instance.new("Model")
		model.Name = "Phenomenon_" .. ph.id
		sculptOrganicLobe(model, ph.center, ph.radius, ph.index * 17, Color3.fromRGB(58, 52, 72), Color3.fromRGB(42, 38, 52), Enum.Material.Basalt)

		-- Landmark Beacon / Special NPC (Pathway Eraser on #22, Fruit Eraser on #24, Grand Clocktower on #26)
		if ph.index == 26 then
			makePart(model, "GrandClocktower", Vector3.new(36, 360, 36), CFrame.new(ph.center + Vector3.new(0, 180, 0)), Color3.fromRGB(212, 175, 55), Enum.Material.Metal)
		end

		local stationKey = if ph.index == 22
			then "PathwayEraser"
			elseif ph.index == 24 then "FruitEraser"
			elseif ph.index == 21 then "BlackMarket"
			else "PhenomenonVault"

		local npc = NpcRigBuilder.buildRig({
			name = ph.specialNpc or ph.name,
			title = "TIMED PHENOMENON [E]",
			position = ph.center + Vector3.new(0, 3, 0),
			scale = 1.25,
			skinColor = Color3.fromRGB(214, 206, 224),
			torsoColor = Color3.fromRGB(34, 24, 48),
			limbColor = Color3.fromRGB(24, 18, 36),
			accentColor = ph.accentColor,
			eyeColor = ph.accentColor,
			hasCrown = true,
			anchored = true,
		})
		npc.Parent = model
		if npc.PrimaryPart then
			addPrompt(npc.PrimaryPart, "Interact", ph.specialNpc or ph.name, stationKey, { phenomenonId = ph.id })
		end

		model.Parent = vault
	end
end

function WorldBuilder.build()
	table.clear(WorldBuilder.ISLAND_MOB_SPAWNS)
	table.clear(WorldBuilder.ISLAND_BOSS_SPAWNS)
	table.clear(WorldBuilder.FRUIT_SPAWN_TREES)

	-- Atmosphere (Lighting.Technology is set via default.project.json because it is not scriptable at runtime)
	if not Lighting:FindFirstChildOfClass("Atmosphere") then
		local atmo = Instance.new("Atmosphere")
		atmo.Density = 0.22
		atmo.Offset = 0.2
		atmo.Glare = 0.08
		atmo.Haze = 0.9
		atmo.Parent = Lighting
	end

	local old = Workspace:FindFirstChild("TarosWorld")
	if old then
		old:Destroy()
	end

	local baseplate = Workspace:FindFirstChild("Baseplate")
	if baseplate and baseplate:IsA("BasePart") then
		baseplate.Transparency = 1
		baseplate.CanCollide = false
		baseplate.Position = Vector3.new(0, -180, 0)
	end
	local defaultSpawn = Workspace:FindFirstChild("SpawnLocation")
	if defaultSpawn and defaultSpawn:IsA("SpawnLocation") then
		defaultSpawn.Enabled = false
		defaultSpawn.Transparency = 1
		defaultSpawn.CanCollide = false
		defaultSpawn.Position = Vector3.new(0, -180, 0)
	end

	local world = Instance.new("Folder")
	world.Name = "TarosWorld"
	world.Parent = Workspace

	-- Vast First Sea Ocean Surface (SpecialMesh bypasses Roblox's 2,048-stud Part.Size limit -> 143,360 x 143,360 studs)
	local ocean = makePart(world, "FirstSeaOcean", Vector3.new(2048, 4, 2048), CFrame.new(0, Islands.OCEAN_Y - 2, 0), Color3.fromRGB(22, 102, 164), Enum.Material.Glass)
	ocean.CanCollide = false
	ocean.Transparency = 0.20
	local oceanMesh = Instance.new("SpecialMesh")
	oceanMesh.MeshType = Enum.MeshType.Brick
	oceanMesh.Scale = Vector3.new(70, 1, 70)
	oceanMesh.Parent = ocean

	-- Build all 21 Permanent Islands (#0..#20)
	for _, isl in ipairs(Islands.LIST) do
		local folder = Instance.new("Folder")
		folder.Name = string.format("Island_%02d_%s", isl.index, isl.id)
		folder.Parent = world

		-- Organic non-square coastline sculpting (plus multi-part split-gorge / chained islets)
		if isl.shape == "SplitGorge" then
			sculptOrganicLobe(folder, isl.center + Vector3.new(-isl.radius * 0.45, 0, 0), isl.radius * 0.65, isl.seed, isl.topColor, isl.shoreColor, isl.topMaterial)
			sculptOrganicLobe(folder, isl.center + Vector3.new(isl.radius * 0.45, 0, 0), isl.radius * 0.65, isl.seed + 7, isl.topColor, isl.shoreColor, isl.topMaterial)
			makePart(folder, "GorgeBridge", Vector3.new(isl.radius * 0.6, 1.5, 14), CFrame.new(isl.center + Vector3.new(0, 3, 0)), Color3.fromRGB(118, 86, 54), Enum.Material.WoodPlanks)
		elseif isl.shape == "ChainedIslets" then
			sculptOrganicLobe(folder, isl.center, isl.radius * 0.85, isl.seed, isl.topColor, isl.shoreColor, isl.topMaterial)
			sculptOrganicLobe(folder, isl.center + Vector3.new(isl.radius * 0.78, 0, isl.radius * 0.35), isl.radius * 0.42, isl.seed + 11, isl.topColor, isl.shoreColor, isl.topMaterial)
			sculptOrganicLobe(folder, isl.center + Vector3.new(-isl.radius * 0.72, 0, -isl.radius * 0.32), isl.radius * 0.38, isl.seed + 19, isl.topColor, isl.shoreColor, isl.topMaterial)
		else
			sculptOrganicLobe(folder, isl.center, isl.radius, isl.seed, isl.topColor, isl.shoreColor, isl.topMaterial)
		end

		-- Persistent Home Anchor + 6-Tier Boat Dealer on EVERY island
		addDockAndHomeAnchor(folder, isl)

		-- Selective caves ONLY on flagged islands (#5, #7, #11, #13, #14, #15, #19)
		if isl.hasCaves then
			addSelectiveCave(folder, isl.center, isl.radius, isl.shoreColor, isl.accentColor)
		end

		-- Walk-through Fake Walls
		addFakeWallChamber(folder, isl)

		-- Island #0 Hub vs Progression Islands #1..#20
		if isl.index == 0 then
			populateSanctuaryHub(folder, isl)
		else
			-- True Lv 1 Default SpawnLocation on Island #1 Tethered Docks of Tingen!
			if isl.index == 1 then
				local sp = Instance.new("SpawnLocation")
				sp.Name = "TingenStarterSpawn"
				sp.Size = Vector3.new(12, 1, 12)
				sp.Position = Islands.getHomeSpawnPosition(isl)
				sp.Anchored = true
				sp.Neutral = true
				sp.Color = Color3.fromRGB(218, 176, 68)
				sp.Parent = folder
			end

			-- Quest Giver NPC (STRICT Quest-Only Verits V| & Boss Tarots!)
			local qNpc = NpcRigBuilder.buildRig({
				name = string.format("Quest Giver (#%d)", isl.index),
				title = string.format("LV %d-%d QUESTS [E]", isl.minLevel, isl.maxLevel),
				position = isl.center + Vector3.new(0, 3, isl.radius * 0.36),
				skinColor = Color3.fromRGB(218, 182, 152),
				torsoColor = Color3.fromRGB(48, 62, 92),
				limbColor = Color3.fromRGB(36, 44, 66),
				accentColor = Color3.fromRGB(245, 206, 98),
				eyeColor = Color3.fromRGB(255, 232, 128),
				anchored = true,
			})
			qNpc.Parent = folder
			if qNpc.PrimaryPart then
				addPrompt(qNpc.PrimaryPart, "Accept Quest", string.format("%s Quests (Lv %d-%d)", isl.name, isl.minLevel, isl.maxLevel), "QuestGiver", {
					islandIndex = isl.index,
				})
			end

			-- Second Safe-Zone Title Specialist NPC on #6 Baratie Wreck Galley
			if isl.index == 6 then
				local tsNpc = NpcRigBuilder.buildRig({
					name = "Title Specialist",
					title = "EQUIP TITLES (105+) [E]",
					position = isl.center + Vector3.new(18, 3, isl.radius * 0.32),
					skinColor = Color3.fromRGB(224, 202, 188),
					torsoColor = Color3.fromRGB(36, 32, 56),
					limbColor = Color3.fromRGB(26, 24, 42),
					accentColor = Color3.fromRGB(245, 206, 98),
					eyeColor = Color3.fromRGB(255, 224, 112),
					cloakColor = Color3.fromRGB(24, 20, 44),
					hasCrown = true,
					anchored = true,
				})
				tsNpc.Parent = folder
				if tsNpc.PrimaryPart then
					addPrompt(tsNpc.PrimaryPart, "Equip Titles", "Title Specialist (Baratie Safe Zone)", "TitleSpecialist", { islandIndex = 6 })
				end
			end

			-- 2 FruitSpawnTrees per progression island for the 3/day Wild Fruit Tree Spawner
			addFruitTree(folder, isl.center + Vector3.new(isl.radius * 0.52, 2, isl.radius * 0.22), Color3.fromRGB(58, 136, 72))
			addFruitTree(folder, isl.center + Vector3.new(-isl.radius * 0.52, 2, isl.radius * 0.25), Color3.fromRGB(68, 146, 82))

			-- Record Mob & Boss Spawn Positions
			WorldBuilder.ISLAND_MOB_SPAWNS[isl.index] = {
				isl.center + Vector3.new(-28, 3, -10),
				isl.center + Vector3.new(28, 3, -10),
				isl.center + Vector3.new(0, 3, -28),
			}
			WorldBuilder.ISLAND_BOSS_SPAWNS[isl.index] = isl.center + Vector3.new(0, 3, -isl.radius * 0.48)
		end

		-- Floating Island Sky-Sign Beacon
		local beacon = makePart(folder, "SkyBeacon", Vector3.new(1, 1, 1), CFrame.new(isl.center + Vector3.new(0, 58, 0)), isl.accentColor, Enum.Material.Neon)
		beacon.Transparency = 1
		beacon.CanCollide = false
		local bb = Instance.new("BillboardGui")
		bb.Size = UDim2.fromOffset(320, 56)
		bb.MaxDistance = 1200
		bb.Adornee = beacon
		bb.Parent = beacon

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.fromScale(1, 0.58)
		lbl.BackgroundTransparency = 1
		lbl.Font = Enum.Font.GothamBlack
		lbl.TextScaled = true
		lbl.TextColor3 = isl.accentColor
		lbl.TextStrokeTransparency = 0.2
		lbl.Text = string.format("#%d %s", isl.index, isl.name)
		lbl.Parent = bb

		local sub = Instance.new("TextLabel")
		sub.Position = UDim2.fromScale(0, 0.58)
		sub.Size = UDim2.fromScale(1, 0.42)
		sub.BackgroundTransparency = 1
		sub.Font = Enum.Font.GothamBold
		sub.TextScaled = true
		sub.TextColor3 = Color3.fromRGB(240, 244, 252)
		sub.TextStrokeTransparency = 0.25
		sub.Text = if isl.index == 0 then "PEACEFUL CENTER SAFE HUB" else string.format("Lv %d - %d · Boss: %s", isl.minLevel, isl.maxLevel, isl.bossName or "Guardian")
		sub.Parent = bb
	end

	-- Build 6 Vaulted Phenomena in ServerStorage.VaultedPhenomena
	buildVaultedPhenomena()
end

return WorldBuilder
