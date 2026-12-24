--!strict
-- Blox Fruits-style Fixed 5-Island Ocean World Builder
-- Zero infinite generation: builds a shimmering ocean + exactly 5 distinct themed islands,
-- wooden docks, Harbor Navigators, proximity-gated Blacksmith Forge & Smeltery Kiln, and Spawn Boat helper.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Islands = require(Shared:WaitForChild("Islands"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local NpcRigBuilder = require(script.Parent:WaitForChild("NpcRigBuilder"))

local WorldBuilder = {}

WorldBuilder.TRAINING_SPAWNS = {
	Vector3.new(-165, 2, -360),
	Vector3.new(-125, 2, -360),
	Vector3.new(-145, 2, -385),
}

WorldBuilder.BOSS_SPAWN = Vector3.new(145, 2, -372)
WorldBuilder.FORGE_POS = Vector3.new(224, 2, -158)
WorldBuilder.KILN_POS = Vector3.new(258, 2, -158)
WorldBuilder.SHRINE_POS = Vector3.new(-240, 2, -156)

local function addPart(parent: Instance, name: string, size: Vector3, pos: Vector3, color: Color3, material: Enum.Material): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Position = pos
	p.Color = color
	p.Material = material
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function addCylinder(parent: Instance, name: string, height: number, radius: number, pos: Vector3, color: Color3, material: Enum.Material): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = Enum.PartType.Cylinder
	p.Size = Vector3.new(height, radius * 2, radius * 2)
	p.CFrame = CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90))
	p.Color = color
	p.Material = material
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function addStationPrompt(parent: BasePart, actionText: string, objectText: string, stationKey: string, stationPos: Vector3?)
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = actionText
	prompt.ObjectText = objectText
	prompt.KeyboardCode = Enum.KeyCode.E
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 14
	prompt.RequiresLineOfSight = false
	prompt.Parent = parent

	prompt.Triggered:Connect(function(player: Player)
		Remotes.getEvent("OpenStation"):FireClient(player, {
			station = stationKey,
			stationPos = stationPos or parent.Position,
		})
	end)
end

local function addTree(parent: Instance, pos: Vector3, leafColor: Color3)
	addPart(parent, "Trunk", Vector3.new(2.2, 11, 2.2), pos + Vector3.new(0, 5.5, 0), Color3.fromRGB(98, 66, 42), Enum.Material.Wood)
	local canopy = addPart(parent, "Canopy", Vector3.new(10, 7, 10), pos + Vector3.new(0, 12.5, 0), leafColor, Enum.Material.Grass)
	canopy.Shape = Enum.PartType.Ball
end

local function addIslandBase(world: Instance, isl: Islands.IslandDef)
	local folder = Instance.new("Folder")
	folder.Name = "Island_" .. isl.id
	folder.Parent = world

	-- Underwater rocky shelf + sandy/rocky beach + elevated turf
	addCylinder(folder, "Shelf", 10, isl.radius + 10, isl.center + Vector3.new(0, -8, 0), isl.shoreColor, Enum.Material.Rock)
	addCylinder(folder, "Shore", 4, isl.radius + 3, isl.center + Vector3.new(0, -2, 0), isl.shoreColor, Enum.Material.Sand)
	addCylinder(folder, "Turf", 2.2, isl.radius - 4, isl.center + Vector3.new(0, 0.2, 0), isl.topColor, isl.topMaterial)

	-- Floating Island Name Sign Beacon
	local beacon = addPart(folder, "IslandBeacon", Vector3.new(1, 1, 1), isl.center + Vector3.new(0, 32, 0), isl.accentColor, Enum.Material.Neon)
	beacon.Transparency = 1
	beacon.CanCollide = false
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(280, 54)
	bb.MaxDistance = 420
	bb.AlwaysOnTop = false
	bb.Adornee = beacon
	bb.Parent = beacon

	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, 0, 0.58, 0)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.GothamBlack
	title.TextScaled = true
	title.TextColor3 = isl.accentColor
	title.TextStrokeTransparency = 0.2
	title.Text = isl.name
	title.Parent = bb

	local sub = Instance.new("TextLabel")
	sub.Position = UDim2.new(0, 0, 0.58, 0)
	sub.Size = UDim2.new(1, 0, 0.42, 0)
	sub.BackgroundTransparency = 1
	sub.Font = Enum.Font.GothamBold
	sub.TextScaled = true
	sub.TextColor3 = Color3.fromRGB(238, 240, 248)
	sub.TextStrokeTransparency = 0.25
	sub.Text = isl.subtitle
	sub.Parent = bb

	-- Wooden Pier / Dock + Harbor Navigator NPC
	local dockDir = (isl.boatSpawnPos - isl.dockPos)
	local flatDir = Vector3.new(dockDir.X, 0, dockDir.Z).Unit
	local pierCenter = isl.dockPos + flatDir * 7
	local pier = Instance.new("Part")
	pier.Name = "WoodenPier"
	pier.Size = Vector3.new(10, 1.2, 18)
	pier.CFrame = CFrame.lookAt(Vector3.new(pierCenter.X, 0.2, pierCenter.Z), Vector3.new(isl.boatSpawnPos.X, 0.2, isl.boatSpawnPos.Z))
	pier.Color = Color3.fromRGB(118, 82, 50)
	pier.Material = Enum.Material.WoodPlanks
	pier.Anchored = true
	pier.Parent = folder

	local navPos = isl.dockPos - flatDir * 3
	local nav = NpcRigBuilder.buildRig({
		name = "Harbor Navigator",
		title = "BOATS & ISLANDS [E]",
		position = Vector3.new(navPos.X, 1.3, navPos.Z),
		skinColor = Color3.fromRGB(214, 168, 134),
		torsoColor = Color3.fromRGB(28, 72, 118),
		limbColor = Color3.fromRGB(24, 48, 78),
		accentColor = Color3.fromRGB(98, 224, 255),
		eyeColor = Color3.fromRGB(160, 240, 255),
		cloakColor = Color3.fromRGB(22, 46, 82),
		anchored = true,
	})
	nav.Parent = folder
	if nav.PrimaryPart then
		nav:PivotTo(CFrame.lookAt(nav.PrimaryPart.Position, Vector3.new(isl.center.X, 4, isl.center.Z)))
		addStationPrompt(nav.PrimaryPart, "Sail / Fast Travel", "Harbor Navigator", "Harbor", nav.PrimaryPart.Position)
	end

	return folder
end

-- Spawn a drivable Roblox-native Wooden Sailboat at an island's dock
function WorldBuilder.spawnBoat(islandId: string): Model?
	local isl = Islands.getById(islandId)
	if not isl then
		return nil
	end

	local boatsFolder = Workspace:FindFirstChild("TarosBoats")
	if not boatsFolder then
		boatsFolder = Instance.new("Folder")
		boatsFolder.Name = "TarosBoats"
		boatsFolder.Parent = Workspace
	end

	-- Keep at most 6 boats active so ocean stays clean
	local children = boatsFolder:GetChildren()
	if #children >= 6 then
		children[1]:Destroy()
	end

	local boat = Instance.new("Model")
	boat.Name = "TarosSailboat"

	local hull = Instance.new("Part")
	hull.Name = "Hull"
	hull.Size = Vector3.new(8, 2.2, 16)
	hull.Color = Color3.fromRGB(122, 80, 44)
	hull.Material = Enum.Material.WoodPlanks
	hull.CFrame = CFrame.new(isl.boatSpawnPos + Vector3.new(0, 1.5, 0))
	hull.Parent = boat

	local seat = Instance.new("VehicleSeat")
	seat.Name = "DriverSeat"
	seat.Size = Vector3.new(2.4, 1, 2.4)
	seat.Color = Color3.fromRGB(58, 42, 32)
	seat.MaxSpeed = 68
	seat.Torque = 24
	seat.TurnSpeed = 2.4
	seat.CFrame = hull.CFrame * CFrame.new(0, 1.6, 2)
	seat.Parent = boat

	local mast = Instance.new("Part")
	mast.Name = "Mast"
	mast.Size = Vector3.new(0.8, 12, 0.8)
	mast.Color = Color3.fromRGB(96, 62, 36)
	mast.Material = Enum.Material.Wood
	mast.CFrame = hull.CFrame * CFrame.new(0, 7, -1)
	mast.Parent = boat

	local sail = Instance.new("Part")
	sail.Name = "Sail"
	sail.Size = Vector3.new(7.5, 7, 0.3)
	sail.Color = Color3.fromRGB(246, 238, 222)
	sail.Material = Enum.Material.Fabric
	sail.CFrame = hull.CFrame * CFrame.new(0, 8.2, -1.6)
	sail.Parent = boat

	for _, p in ipairs({ seat, mast, sail }) do
		local w = Instance.new("WeldConstraint")
		w.Part0 = hull
		w.Part1 = p
		w.Parent = p
	end

	-- Keep boat floating smoothly on the ocean plane
	local att = Instance.new("Attachment")
	att.Parent = hull
	local alignOrient = Instance.new("AlignOrientation")
	alignOrient.Mode = Enum.OrientationAlignmentMode.OneAttachment
	alignOrient.Attachment0 = att
	alignOrient.MaxTorque = 100000
	alignOrient.Responsiveness = 12
	alignOrient.Parent = hull

	-- Simple rudder & propulsion loop driven by VehicleSeat throttle/steer
	task.spawn(function()
		local yaw = 0
		while boat.Parent and hull.Parent do
			local dt = task.wait(0.05)
			if seat.Occupant then
				yaw -= seat.SteerFloat * 1.9 * dt
				alignOrient.CFrame = CFrame.Angles(0, yaw, 0)
				local fwd = hull.CFrame.LookVector
				local speed = seat.ThrottleFloat * 62
				hull.AssemblyLinearVelocity = Vector3.new(fwd.X * speed, (Islands.OCEAN_Y + 1.4 - hull.Position.Y) * 6, fwd.Z * speed)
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

function WorldBuilder.build()
	local old = Workspace:FindFirstChild("TarosWorld")
	if old then
		old:Destroy()
	end

	-- Hide default Baseplate beneath the ocean
	local baseplate = Workspace:FindFirstChild("Baseplate")
	if baseplate and baseplate:IsA("BasePart") then
		baseplate.Transparency = 1
		baseplate.CanCollide = false
		baseplate.Position = Vector3.new(0, -120, 0)
	end

	local world = Instance.new("Folder")
	world.Name = "TarosWorld"
	world.Parent = Workspace

	-- Shimmering Ocean Surface (Blox Fruits style)
	local ocean = addPart(world, "TarosOcean", Vector3.new(1800, 4, 1800), Vector3.new(0, Islands.OCEAN_Y - 2, -200), Color3.fromRGB(24, 108, 168), Enum.Material.Glass)
	ocean.Transparency = 0.22
	-- Solid seabed floor slightly underneath so players can wade/walk if they fall off a boat
	addPart(world, "OceanBed", Vector3.new(1800, 4, 1800), Vector3.new(0, Islands.OCEAN_Y - 5, -200), Color3.fromRGB(18, 66, 108), Enum.Material.Sand)

	-- Build all 5 Fixed Islands
	local islandFolders: { [string]: Folder } = {}
	for _, isl in ipairs(Islands.LIST) do
		islandFolders[isl.id] = addIslandBase(world, isl)
	end

	-- === ISLAND 1: DAWNLIGHT STARTER ISLAND ===
	local hub = islandFolders["dawnlight_hub"]
	addPart(hub, "PlazaStone", Vector3.new(44, 0.8, 44), Vector3.new(0, 1.5, 0), Color3.fromRGB(76, 80, 96), Enum.Material.Cobblestone)

	local spawnLoc = Instance.new("SpawnLocation")
	spawnLoc.Name = "DawnlightSpawn"
	spawnLoc.Size = Vector3.new(10, 1, 10)
	spawnLoc.Position = Vector3.new(0, 2.2, 20)
	spawnLoc.Anchored = true
	spawnLoc.Color = Color3.fromRGB(224, 178, 66)
	spawnLoc.Material = Enum.Material.SmoothPlastic
	spawnLoc.Neutral = true
	spawnLoc.Parent = hub

	-- Astral Constellation Pillar & Sage Orin
	local starPillar = addPart(hub, "ConstellationObelisk", Vector3.new(2.6, 8, 2.6), Vector3.new(0, 5.5, -8), Color3.fromRGB(245, 206, 98), Enum.Material.Neon)
	addStationPrompt(starPillar, "Open Constellation Tree", "45-Node Skill Tree", "SkillTree", starPillar.Position)

	local sageNpc = NpcRigBuilder.buildRig({
		name = "Sage Orin",
		title = "SKILL CONSTELLATION [E]",
		position = Vector3.new(6, 1.8, -5),
		skinColor = Color3.fromRGB(115, 76, 52),
		torsoColor = Color3.fromRGB(30, 46, 78),
		limbColor = Color3.fromRGB(26, 32, 54),
		accentColor = Color3.fromRGB(248, 208, 92),
		eyeColor = Color3.fromRGB(112, 224, 255),
		cloakColor = Color3.fromRGB(22, 34, 62),
		anchored = true,
	})
	sageNpc.Parent = hub
	if sageNpc.PrimaryPart then
		sageNpc:PivotTo(CFrame.lookAt(sageNpc.PrimaryPart.Position, Vector3.new(0, 4, 20)))
		addStationPrompt(sageNpc.PrimaryPart, "Open Skill Tree", "Sage Orin", "SkillTree", sageNpc.PrimaryPart.Position)
	end

	-- Trees on Dawnlight Starter Island
	for _, offset in ipairs({ Vector3.new(-32, 1.3, 18), Vector3.new(32, 1.3, 18), Vector3.new(-36, 1.3, -20), Vector3.new(36, 1.3, -20) }) do
		addTree(hub, offset, Color3.fromRGB(58, 138, 68))
	end

	-- === ISLAND 2: ISLE OF THE 30 PATHS (PATHWAY SHRINE) ===
	local shrineIsle = islandFolders["pathway_shrine"]
	local sc = WorldBuilder.SHRINE_POS
	addPart(shrineIsle, "ShrinePlinth", Vector3.new(18, 1.6, 18), sc, Color3.fromRGB(50, 42, 78), Enum.Material.Marble)
	local shrineCrystal = addPart(shrineIsle, "PathwayCrystal", Vector3.new(3.4, 10, 3.4), sc + Vector3.new(0, 5.8, 0), Color3.fromRGB(168, 108, 255), Enum.Material.Neon)
	addStationPrompt(shrineCrystal, "Awaken / Develop Pathway", "Pathway Shrine", "Pathways", sc)
	local sl = Instance.new("PointLight")
	sl.Color = Color3.fromRGB(178, 122, 255)
	sl.Range = 36
	sl.Brightness = 2.2
	sl.Parent = shrineCrystal

	local oracleNpc = NpcRigBuilder.buildRig({
		name = "Oracle Vespera",
		title = "PATHWAY AWAKENING [E]",
		position = sc + Vector3.new(7, 1, 7),
		skinColor = Color3.fromRGB(228, 208, 200),
		torsoColor = Color3.fromRGB(54, 34, 88),
		limbColor = Color3.fromRGB(36, 26, 62),
		accentColor = Color3.fromRGB(186, 134, 255),
		eyeColor = Color3.fromRGB(210, 175, 255),
		cloakColor = Color3.fromRGB(32, 20, 56),
		hasCrown = true,
		anchored = true,
	})
	oracleNpc.Parent = shrineIsle
	if oracleNpc.PrimaryPart then
		oracleNpc:PivotTo(CFrame.lookAt(oracleNpc.PrimaryPart.Position, Vector3.new(-240, 4, -122)))
		addStationPrompt(oracleNpc.PrimaryPart, "Awaken Pathway", "Oracle Vespera", "Pathways", sc)
	end

	-- === ISLAND 3: IRONFORGE & KILN ISLE (PROXIMITY-GATED FORGE & KILN) ===
	local forgeIsle = islandFolders["ironforge_isle"]

	-- Blacksmith Forge Station
	local fp = WorldBuilder.FORGE_POS
	addPart(forgeIsle, "ForgePlatform", Vector3.new(16, 1.4, 16), fp, Color3.fromRGB(64, 52, 48), Enum.Material.Slate)
	local anvil = addPart(forgeIsle, "BlacksmithAnvil", Vector3.new(3.8, 2.6, 2.4), fp + Vector3.new(0, 2.0, 0), Color3.fromRGB(48, 52, 62), Enum.Material.Metal)
	addStationPrompt(anvil, "Open Blacksmith Forge", "Weapon Forge", "Forge", fp)

	local smithNpc = NpcRigBuilder.buildRig({
		name = "Blacksmith Aldric",
		title = "BLACKSMITH FORGE [E]",
		position = fp + Vector3.new(5, 0.8, 5),
		skinColor = Color3.fromRGB(178, 126, 94),
		torsoColor = Color3.fromRGB(72, 44, 34),
		limbColor = Color3.fromRGB(54, 48, 46),
		accentColor = Color3.fromRGB(255, 148, 52),
		eyeColor = Color3.fromRGB(255, 190, 95),
		weaponColor = Color3.fromRGB(235, 142, 46),
		anchored = true,
	})
	smithNpc.Parent = forgeIsle
	if smithNpc.PrimaryPart then
		smithNpc:PivotTo(CFrame.lookAt(smithNpc.PrimaryPart.Position, Vector3.new(240, 4, -122)))
		addStationPrompt(smithNpc.PrimaryPart, "Open Weapon Forge", "Blacksmith Aldric", "Forge", fp)
	end

	-- Smeltery Kiln Station
	local kp = WorldBuilder.KILN_POS
	addPart(forgeIsle, "KilnPlatform", Vector3.new(16, 1.4, 16), kp, Color3.fromRGB(58, 44, 42), Enum.Material.Basalt)
	local kilnDome = addPart(forgeIsle, "SmelteryKiln", Vector3.new(6.5, 6.5, 6.5), kp + Vector3.new(0, 3.8, 0), Color3.fromRGB(92, 54, 44), Enum.Material.Brick)
	local kilnCore = addPart(forgeIsle, "KilnCore", Vector3.new(3.2, 3.2, 1.0), kp + Vector3.new(0, 3.2, 3.2), Color3.fromRGB(255, 118, 28), Enum.Material.Neon)
	addStationPrompt(kilnDome, "Open Smeltery Kiln", "Alloy Kiln", "Kiln", kp)
	local kl = Instance.new("PointLight")
	kl.Color = Color3.fromRGB(255, 124, 36)
	kl.Range = 28
	kl.Brightness = 2.4
	kl.Parent = kilnCore

	local kilnNpc = NpcRigBuilder.buildRig({
		name = "Kiln Master Kael",
		title = "SMELTERY KILN [E]",
		position = kp + Vector3.new(-5, 0.8, 5),
		skinColor = Color3.fromRGB(142, 98, 72),
		torsoColor = Color3.fromRGB(86, 36, 28),
		limbColor = Color3.fromRGB(48, 38, 36),
		accentColor = Color3.fromRGB(255, 108, 36),
		eyeColor = Color3.fromRGB(255, 168, 56),
		cloakColor = Color3.fromRGB(64, 24, 20),
		anchored = true,
	})
	kilnNpc.Parent = forgeIsle
	if kilnNpc.PrimaryPart then
		kilnNpc:PivotTo(CFrame.lookAt(kilnNpc.PrimaryPart.Position, Vector3.new(240, 4, -122)))
		addStationPrompt(kilnNpc.PrimaryPart, "Smelt Alloys", "Kiln Master Kael", "Kiln", kp)
	end

	-- === ISLAND 4: ASHEN OUTPOST (TRAINING) ===
	local outpost = islandFolders["ashen_outpost"]
	addPart(outpost, "RuinedTower", Vector3.new(12, 18, 12), Vector3.new(-145, 10, -372), Color3.fromRGB(68, 62, 66), Enum.Material.Cobblestone)
	for _, offset in ipairs({ Vector3.new(-175, 1.3, -345), Vector3.new(-115, 1.3, -345) }) do
		addTree(outpost, offset, Color3.fromRGB(132, 74, 48))
	end

	-- === ISLAND 5: TITAN'S SANCTUM (BOSS ISLAND) ===
	local bossIsle = islandFolders["titan_sanctum"]
	local bossRing = addCylinder(bossIsle, "BossArcaneRing", 0.3, 28, Vector3.new(145, 1.45, -372), Color3.fromRGB(245, 118, 32), Enum.Material.Neon)
	bossRing.Transparency = 0.68
	bossRing.CanCollide = false

	for _, dx in ipairs({ -30, 30 }) do
		for _, dz in ipairs({ -30, 30 }) do
			local px = 145 + dx
			local pz = -372 + dz
			addPart(bossIsle, "BossPillar", Vector3.new(5, 18, 5), Vector3.new(px, 10, pz), Color3.fromRGB(54, 44, 58), Enum.Material.Basalt)
			local flame = addPart(bossIsle, "BossBrazier", Vector3.new(3.2, 3.2, 3.2), Vector3.new(px, 20.6, pz), Color3.fromRGB(255, 96, 36), Enum.Material.Neon)
			flame.Shape = Enum.PartType.Ball
			local pl = Instance.new("PointLight")
			pl.Color = Color3.fromRGB(255, 112, 42)
			pl.Range = 36
			pl.Brightness = 2.2
			pl.Parent = flame
		end
	end
end

return WorldBuilder
