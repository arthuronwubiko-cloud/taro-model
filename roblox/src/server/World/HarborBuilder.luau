--!strict
-- World Harbor Builder:
--   * WoodenPier (PIER_DECK_Y = 6.5), pilings, dock lanterns, Home Point Anchor & Boat Dealer
--   * Harbor Cargo Broker stall (tagged "HarborCargoBroker" for Wave 2 NavalCargoAndScrollService)
--   * #1 North Docks starter arrival spawn & Harbor Gaslamp Archway
--   * Consensual Sparring Ring pads on #0 Tarot Sanctuary & Sea2_00 (tagged "SparringRingPad")
--   * Fallback boat spawner delegating to BoatService

local CollectionService = game:GetService("CollectionService")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local IslandCoordinateAtlas = require(Shared:WaitForChild("IslandCoordinateAtlas"))
local Islands = require(Shared:WaitForChild("Islands"))
local PbrPalette = require(Shared:WaitForChild("PbrPalette"))
local NpcRigBuilder = require(script.Parent.Parent:WaitForChild("NpcRigBuilder"))
local ShorelineSwashBuilder = require(script.Parent:WaitForChild("ShorelineSwashBuilder"))

export type WorldCtx = {
	makePart: (parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material) -> Part,
	makeWedge: (parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material, presetOverride: string?) -> WedgePart,
	addPrompt: (parent: BasePart, actionText: string, objectText: string, stationKey: string, extra: { [string]: any }?) -> (),
	attachBudgetLight: (parent: BasePart, color: Color3, range: number, brightness: number) -> (),
	addStreetLamp: (parent: Instance, pos: Vector3, glowColor: Color3) -> (),
	addMarketStall: (parent: Instance, name: string, cf: CFrame, awningColor: Color3) -> (),
}

local HarborBuilder = {}

local CARGO_BROKER_ISLANDS: { [number]: boolean } = {
	[0] = true,
	[1] = true,
	[2] = true,
	[3] = true,
	[6] = true,
	[12] = true,
	[20] = true,
}

function HarborBuilder.addDockAndHomeAnchor(ctx: WorldCtx, parent: Instance, isl: Islands.IslandDef)
	local dockPos = Islands.getDockPosition(isl)
	local boatPos = Islands.getBoatSpawnPosition(isl)
	local dir = Vector3.new(boatPos.X - dockPos.X, 0, boatPos.Z - dockPos.Z).Unit
	local rightDir = Vector3.new(-dir.Z, 0, dir.X)

	-- Raise WoodenPier deck cleanly to PIER_DECK_Y = SeaLevelY + 6.5 studs
	local pierTopY = IslandCoordinateAtlas.SEA_LEVEL_Y + IslandCoordinateAtlas.PIER_DECK_Y
	local pierHeight = 1.6
	local pierCenterY = pierTopY - pierHeight * 0.5
	local pierCenter = Vector3.new(dockPos.X + dir.X * 4, pierCenterY, dockPos.Z + dir.Z * 4)
	local pierLook = Vector3.new(boatPos.X, pierCenterY, boatPos.Z)

	-- Wide wooden pier extending seamlessly from solid island beach out into the water
	local pier = ctx.makePart(parent, "WoodenPier", Vector3.new(14, pierHeight, 36), CFrame.lookAt(pierCenter, pierLook), Color3.fromRGB(104, 72, 46), Enum.Material.WoodPlanks)
	CollectionService:AddTag(pier, "PbrHeroTimber")
	pier.CastShadow = true

	-- Pier pilings extending below SeaLevelY & dock lanterns seated atop pier deck
	for _, along in ipairs({ -10, 4, 16 }) do
		for _, side in ipairs({ -6.4, 6.4 }) do
			local postPos = Vector3.new(dockPos.X + dir.X * along + rightDir.X * side, pierCenterY - 8.5, dockPos.Z + dir.Z * along + rightDir.Z * side)
			ctx.makePart(parent, "PierPiling", Vector3.new(1.4, 19, 1.4), CFrame.new(postPos), Color3.fromRGB(78, 52, 32), Enum.Material.WoodPlanks)
		end
	end
	ctx.addStreetLamp(parent, Vector3.new(dockPos.X - dir.X * 10 + rightDir.X * 7, pierTopY, dockPos.Z - dir.Z * 10 + rightDir.Z * 7), Color3.fromRGB(214, 182, 112))
	ctx.addStreetLamp(parent, Vector3.new(dockPos.X - dir.X * 10 - rightDir.X * 7, pierTopY, dockPos.Z - dir.Z * 10 - rightDir.Z * 7), Color3.fromRGB(214, 182, 112))

	-- Persistent Home Point Anchor Stone (matte RGB <= 217 with brushed brass cap)
	local onLandDock = Vector3.new(dockPos.X - dir.X * 14, pierTopY, dockPos.Z - dir.Z * 14)
	local anchorBase = ctx.makePart(parent, "HomePointAnchorBase", Vector3.new(3.6, 1.2, 3.6), CFrame.new(onLandDock - rightDir * 8 + Vector3.new(0, 0.6, 0)), Color3.fromRGB(168, 134, 58), Enum.Material.Metal)
	PbrPalette.applySurface(anchorBase, "TarosBrushedBrass")
	local anchorCrystal = ctx.makePart(parent, "HomePointAnchor", Vector3.new(2.4, 6.4, 2.4), CFrame.new(onLandDock - rightDir * 8 + Vector3.new(0, 4.4, 0)), Color3.fromRGB(82, 168, 188), Enum.Material.SmoothPlastic)
	anchorCrystal.Reflectance = 0.08
	ctx.addPrompt(anchorCrystal, "Set Home Point", "Home Anchor (" .. isl.name .. ")", "SetHomePoint", {
		islandId = isl.id,
		islandName = isl.name,
	})

	-- Dockside Boat Dealer NPC (standing on solid dock entrance)
	local dealer = NpcRigBuilder.buildRig({
		name = "Boat Dealer",
		title = "6-TIER BOATS & SAILING [E]",
		position = onLandDock + rightDir * 8,
		skinColor = Color3.fromRGB(204, 164, 132),
		torsoColor = Color3.fromRGB(28, 72, 118),
		limbColor = Color3.fromRGB(24, 48, 78),
		accentColor = Color3.fromRGB(86, 178, 204),
		eyeColor = Color3.fromRGB(142, 196, 212),
		anchored = true,
	})
	dealer.Parent = parent
	if dealer.PrimaryPart then ctx.addPrompt(dealer.PrimaryPart, "Open Boat Dealer", "Boats & Chart (" .. isl.name .. ")", "BoatDealer", {
		islandId = isl.id,
	}) end

	-- Harbor Cargo Broker stall (Wave 2 NavalCargoAndScrollService contract)
	if CARGO_BROKER_ISLANDS[isl.index] then HarborBuilder.buildCargoBrokerStall(ctx, parent, isl, onLandDock - dir * 10 - rightDir * 15, dir) end
end

function HarborBuilder.buildCargoBrokerStall(ctx: WorldCtx, parent: Instance, isl: Islands.IslandDef, pos: Vector3, facingDir: Vector3)
	local stallModel = Instance.new("Model")
	stallModel.Name = "HarborCargoBrokerStall_" .. isl.id
	stallModel:SetAttribute("IslandId", isl.id)
	stallModel:SetAttribute("IslandIndex", isl.index)

	local stallCF = CFrame.lookAt(pos, pos + facingDir)
	ShorelineSwashBuilder.addFlaredPlinth(ctx, stallModel, "CargoBroker", stallCF, 12, 8, 4.4, Enum.Material.Cobblestone, Color3.fromRGB(92, 90, 96))
	ctx.addMarketStall(stallModel, "CargoBrokerCanopy", stallCF, Color3.fromRGB(168, 122, 54))

	-- Stacked riveted cargo crates & manifest lectern beside broker stall
	local crate1 = ctx.makePart(stallModel, "CargoCrateA", Vector3.new(3.2, 2.8, 3.2), stallCF * CFrame.new(-3.8, 1.4, -1.6), Color3.fromRGB(112, 78, 48), Enum.Material.WoodPlanks)
	ctx.makePart(stallModel, "CargoStrapA", Vector3.new(3.4, 0.35, 3.4), stallCF * CFrame.new(-3.8, 1.9, -1.6), Color3.fromRGB(154, 122, 52), Enum.Material.Metal)
	ctx.makePart(stallModel, "CargoCrateB", Vector3.new(2.4, 2.2, 2.4), stallCF * CFrame.new(-3.4, 3.9, -1.6) * CFrame.Angles(0, 0.3, 0), Color3.fromRGB(96, 68, 42), Enum.Material.WoodPlanks)

	local broker = NpcRigBuilder.buildRig({
		name = "Harbor Cargo Broker",
		title = "CARGO CONTRACTS & CHARTS [E]",
		position = pos + facingDir * 2.2,
		skinColor = Color3.fromRGB(198, 162, 134),
		torsoColor = Color3.fromRGB(72, 54, 36),
		limbColor = Color3.fromRGB(48, 38, 28),
		accentColor = Color3.fromRGB(196, 152, 64),
		eyeColor = Color3.fromRGB(204, 178, 102),
		anchored = true,
	})
	broker.Parent = stallModel

	local promptTarget: BasePart = if broker.PrimaryPart then broker.PrimaryPart else crate1
	ctx.addPrompt(promptTarget, "Harbor Cargo Run", "Cargo Broker (" .. isl.name .. ")", "HarborCargo", {
		islandId = isl.id,
		islandIndex = isl.index,
	})

	stallModel.PrimaryPart = crate1
	CollectionService:AddTag(stallModel, "HarborCargoBroker")
	stallModel.Parent = parent
end

function HarborBuilder.buildNorthDocksArrival(ctx: WorldCtx, folder: Instance, isl: Islands.IslandDef, dockDir: Vector3, rightDir: Vector3, safePierZones: { [number]: { center: Vector3, radius: number } })
	local spawnPos = Islands.getHomeSpawnPosition(isl)
	local sp = Instance.new("SpawnLocation")
	sp.Name = "NorthDocksStarterSpawn"
	sp.Size = Vector3.new(14, 1, 14)
	sp.Position = spawnPos - Vector3.new(0, 3.8, 0)
	sp.Anchored = true
	sp.Neutral = true
	sp.Color = Color3.fromRGB(204, 168, 66)
	sp.Material = Enum.Material.Marble
	PbrPalette.applySurface(sp, "TarosMarbleTemple", Color3.fromRGB(204, 168, 66))
	CollectionService:AddTag(sp, "PbrHeroStone")
	sp.Parent = folder

	safePierZones[1] = { center = spawnPos, radius = 42 }

	-- Harbor Gaslamp Archway framing Captain Cole 18 studs ahead
	local archPos = spawnPos - dockDir * 10
	for _, s in ipairs({ -1, 1 }) do
		ctx.makePart(folder, "HarborArchPillar_" .. tostring(s), Vector3.new(1.8, 12, 1.8), CFrame.new(archPos + rightDir * (s * 7.5) + Vector3.new(0, 2.5, 0)), Color3.fromRGB(68, 64, 72), Enum.Material.Metal)
		ctx.makePart(folder, "HarborArchPlinth_" .. tostring(s), Vector3.new(2.8, 2.0, 2.8), CFrame.new(archPos + rightDir * (s * 7.5) - Vector3.new(0, 2.5, 0)), Color3.fromRGB(98, 96, 102), Enum.Material.Cobblestone)
	end
	local archBar = ctx.makePart(folder, "HarborArchBeam", Vector3.new(17, 1.6, 2.2), CFrame.lookAt(archPos + Vector3.new(0, 8.8, 0), spawnPos + Vector3.new(0, 8.8, 0)), Color3.fromRGB(194, 152, 62), Enum.Material.Metal)
	PbrPalette.applySurface(archBar, "TarosBrushedBrass")
end

-- Consensual Sparring Ring Pad (tagged "SparringRingPad" for Wave 2 SparringAndPresetsService)
function HarborBuilder.buildSparringRingPad(ctx: WorldCtx, parent: Instance, centerPos: Vector3, islandId: string, seaId: number, ringLabel: string): Model
	local ring = Instance.new("Model")
	ring.Name = "SparringRing_" .. islandId
	ring:SetAttribute("IslandId", islandId)
	ring:SetAttribute("SeaId", seaId)
	ring:SetAttribute("RingLabel", ringLabel)
	ring:SetAttribute("Radius", 18)

	local base = ctx.makePart(ring, "SparringRingBase", Vector3.new(1.2, 36, 36), CFrame.new(centerPos + Vector3.new(0, 0.4, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(142, 138, 130), Enum.Material.Marble)
	base.Shape = Enum.PartType.Cylinder
	PbrPalette.applySurface(base, "TarosMarbleTemple", Color3.fromRGB(142, 138, 130))
	CollectionService:AddTag(base, "PbrHeroStone")
	ring.PrimaryPart = base

	local matFloor = ctx.makePart(ring, "SparringRingMat", Vector3.new(1.3, 28, 28), CFrame.new(centerPos + Vector3.new(0, 0.46, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(68, 76, 92), Enum.Material.Slate)
	matFloor.Shape = Enum.PartType.Cylinder
	matFloor.CanCollide = true

	-- Brushed brass perimeter ring segments & 8 corner stanchions
	local stanchionCount = 8
	for i = 1, stanchionCount do
		local ang = ((i - 1) / stanchionCount) * math.pi * 2
		local nextAng = (i / stanchionCount) * math.pi * 2
		local pA = centerPos + Vector3.new(math.cos(ang) * 16.5, 2.4, math.sin(ang) * 16.5)
		local pB = centerPos + Vector3.new(math.cos(nextAng) * 16.5, 2.4, math.sin(nextAng) * 16.5)

		local post = ctx.makePart(ring, "RingPost_" .. tostring(i), Vector3.new(0.85, 4.2, 0.85), CFrame.new(pA), Color3.fromRGB(178, 142, 58), Enum.Material.Metal)
		PbrPalette.applySurface(post, "TarosBrushedBrass")

		local mid = (pA + pB) * 0.5 + Vector3.new(0, 1.0, 0)
		local ropeLen = (pB - pA).Magnitude
		local rope = ctx.makePart(ring, "RingRail_" .. tostring(i), Vector3.new(0.32, 0.32, ropeLen), CFrame.lookAt(mid, pB + Vector3.new(0, 1.0, 0)), Color3.fromRGB(168, 64, 62), Enum.Material.Fabric)
		rope.CanCollide = false
		rope.CastShadow = false
	end

	-- Challenge pedestal at the ring entrance
	local ped = ctx.makePart(ring, "SparringPedestal", Vector3.new(2.2, 3.8, 2.2), CFrame.new(centerPos + Vector3.new(0, 1.9, -18.5)), Color3.fromRGB(178, 142, 58), Enum.Material.Metal)
	PbrPalette.applySurface(ped, "TarosBrushedBrass")
	ctx.addPrompt(ped, "Challenge / Spar", ringLabel .. " (Consensual PvP)", "SparringRing", {
		islandId = islandId,
		seaId = seaId,
	})

	CollectionService:AddTag(ring, "SparringRingPad")
	CollectionService:AddTag(base, "SparringRingPad")
	ring.Parent = parent
	return ring
end

-- Place Sea2_00 Sparring Ring Pad cleanly in TarosWorld when TargetSeaId == 2, else store blueprint in ServerStorage
function HarborBuilder.ensureSea2SparringPad(ctx: WorldCtx, worldModel: Model)
	local sea2Entry = IslandCoordinateAtlas.getById("Sea2_00")
	local centerPos = if sea2Entry then (sea2Entry.center + Vector3.new(44, 2.3, -28)) else Vector3.new(44, 2.3, -28)
	local targetSeaId = Workspace:GetAttribute("TargetSeaId")
	if targetSeaId == 2 then
		HarborBuilder.buildSparringRingPad(ctx, worldModel, centerPos, "Sea2_00", 2, "Grand Port Sparring Ring")
		return
	end
	local vault = ServerStorage:FindFirstChild("Sea2HorizonPads") :: Folder?
	if vault then vault:Destroy() end
	vault = Instance.new("Folder")
	vault.Name = "Sea2HorizonPads"
	vault.Parent = ServerStorage
	HarborBuilder.buildSparringRingPad(ctx, vault, centerPos, "Sea2_00", 2, "Grand Port Sparring Ring")
end

-- Local fallback boat builder if BoatService is not yet loaded
function HarborBuilder.buildFallbackBoat(tier: Islands.BoatTier, spawnCFrame: CFrame): Model
	local existingFolder = Workspace:FindFirstChild("SpawnedBoats")
	local boatsFolder: Instance
	if existingFolder then
		boatsFolder = existingFolder
	else
		local created = Instance.new("Folder")
		created.Name = "SpawnedBoats"
		created.Parent = Workspace
		boatsFolder = created
	end

	local children = boatsFolder:GetChildren()
	if #children >= 14 then children[1]:Destroy() end

	local boat = Instance.new("Model")
	boat.Name = tier.name

	local hull = Instance.new("Part")
	hull.Name = "Hull"
	hull.Size = Vector3.new(math.max(7, tier.hullLength * 0.34), 2.2, tier.hullLength)
	PbrPalette.applySurface(hull, "TarosAgedTimber", tier.hullColor)
	hull.CFrame = spawnCFrame
	hull.Parent = boat

	local seat = Instance.new("VehicleSeat")
	seat.Name = "HelmSeat"
	seat.Size = Vector3.new(2.2, 1, 2.2)
	PbrPalette.applySurface(seat, "TarosLeatherWrap", Color3.fromRGB(58, 42, 32))
	seat.CFrame = hull.CFrame * CFrame.new(0, 1.6, 2)
	seat.MaxSpeed = tier.speed
	seat.Torque = 0
	seat.TurnSpeed = 0
	seat.Parent = boat
	local sw = Instance.new("WeldConstraint")
	sw.Part0 = hull
	sw.Part1 = seat
	sw.Parent = seat

	local mast = Instance.new("Part")
	mast.Size = Vector3.new(0.8, tier.hullLength * 0.72, 0.8)
	PbrPalette.applySurface(mast, "TarosAgedTimber", Color3.fromRGB(92, 60, 34))
	mast.CFrame = hull.CFrame * CFrame.new(0, tier.hullLength * 0.36 + 1, -1.5)
	mast.Parent = boat
	local mw = Instance.new("WeldConstraint")
	mw.Part0 = hull
	mw.Part1 = mast
	mw.Parent = mast

	local sail = Instance.new("Part")
	sail.Size = Vector3.new(tier.hullLength * 0.56, tier.hullLength * 0.48, 0.35)
	PbrPalette.applySurface(sail, "TarosSailCanvas", tier.sailColor)
	sail.CFrame = hull.CFrame * CFrame.new(0, tier.hullLength * 0.42 + 1, -2.0)
	sail.Parent = boat
	local saw = Instance.new("WeldConstraint")
	saw.Part0 = hull
	saw.Part1 = sail
	saw.Parent = sail

	local att = Instance.new("Attachment")
	att.Parent = hull
	local alignOrient = Instance.new("AlignOrientation")
	alignOrient.Mode = Enum.OrientationAlignmentMode.OneAttachment
	alignOrient.Attachment0 = att
	alignOrient.MaxTorque = 1e6
	alignOrient.Responsiveness = 14
	alignOrient.Parent = hull

	local yaw = 0
	task.spawn(function()
		while boat.Parent and hull.Parent and seat.Parent do
			task.wait(0.05)
			if seat.Occupant then
				yaw -= seat.SteerFloat * 0.055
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

function HarborBuilder.spawnBoat(serverFolder: Instance, tierIdOrIslandId: string, spawnCFrameOrBoatId: any, owner: Player?): Model?
	local tierId: string
	local spawnCFrame: CFrame
	if typeof(spawnCFrameOrBoatId) == "CFrame" then
		tierId = tierIdOrIslandId
		spawnCFrame = spawnCFrameOrBoatId
	else
		local isl = Islands.getById(tierIdOrIslandId)
		if not isl then return nil end
		tierId = tostring(spawnCFrameOrBoatId)
		spawnCFrame = CFrame.new(Islands.getBoatSpawnPosition(isl))
	end

	local boatServiceMod = serverFolder:FindFirstChild("BoatService")
	if boatServiceMod then
		local ok, boatService = pcall(require, boatServiceMod)
		if ok and type(boatService) == "table" and type((boatService :: any).spawnBoat) == "function" then
			local spawned = (boatService :: any).spawnBoat(tierId, spawnCFrame, owner)
			if spawned then return spawned end
		end
	end

	local tier = Islands.getBoatTier(tierId)
	return HarborBuilder.buildFallbackBoat(tier, spawnCFrame)
end

return HarborBuilder
