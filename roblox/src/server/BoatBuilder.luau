--!strict
-- Procedural 6-Tier Boat Sculptor (Blender-free Part/WedgePart/Cylinder assembly)
-- Uses ONLY Part-safe Enum.Material values (never Rock/Mud).
-- Orientation: -Z = bow, +Z = stern. Welds everything to Hull PrimaryPart via WeldConstraint.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Islands = require(Shared:WaitForChild("Islands"))
local PbrPalette = require(Shared:WaitForChild("PbrPalette"))

local BoatBuilder = {}

local function makePart(
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material,
	parent: Instance,
	className: string?
): BasePart
	local p = Instance.new(className or "Part") :: BasePart
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.Anchored = false
	p.CanCollide = true
	p.Massless = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function weldTo(root: BasePart, part: BasePart)
	local w = Instance.new("WeldConstraint")
	w.Part0 = root
	w.Part1 = part
	w.Parent = part
end

local function createBeamRigging(parent: Instance, att0: Attachment, att1: Attachment, color: Color3)
	local beam = Instance.new("Beam")
	beam.Attachment0 = att0
	beam.Attachment1 = att1
	beam.Width0 = 0.14
	beam.Width1 = 0.14
	beam.FaceCamera = true
	beam.Color = ColorSequence.new(color)
	beam.Transparency = NumberSequence.new(0.15)
	beam.LightEmission = 0
	beam.Parent = parent
end

local function addHullHpBillboard(hull: BasePart, tier: Islands.BoatTier): BillboardGui
	local bb = Instance.new("BillboardGui")
	bb.Name = "HullHpBillboard"
	bb.Size = UDim2.new(0, 140, 0, 26)
	bb.StudsOffset = Vector3.new(0, 6.5 + tier.mastCount * 2.5, 0)
	bb.AlwaysOnTop = false
	bb.Enabled = false -- Shown only when damaged (HP < MaxHullHp)
	bb.Parent = hull

	local bg = Instance.new("Frame")
	bg.Name = "BarBg"
	bg.Size = UDim2.new(1, 0, 0, 10)
	bg.Position = UDim2.new(0, 0, 0.5, -5)
	bg.BackgroundColor3 = Color3.fromRGB(22, 24, 30)
	bg.BorderSizePixel = 0
	bg.Parent = bb

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(245, 206, 98)
	stroke.Thickness = 1
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = bg

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 4)
	corner.Parent = bg

	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.new(1, 0, 1, 0)
	fill.BackgroundColor3 = Color3.fromRGB(82, 212, 128)
	fill.BorderSizePixel = 0
	fill.Parent = bg

	local fillCorner = Instance.new("UICorner")
	fillCorner.CornerRadius = UDim.new(0, 4)
	fillCorner.Parent = fill

	local label = Instance.new("TextLabel")
	label.Name = "HpLabel"
	label.Size = UDim2.new(1, 0, 0, 14)
	label.Position = UDim2.new(0, 0, 0, -2)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextSize = 11
	label.TextColor3 = Color3.fromRGB(248, 246, 240)
	label.TextStrokeTransparency = 0.4
	label.Text = string.format("%s %d/%d", tier.name, tier.maxHullHp, tier.maxHullHp)
	label.Parent = bb

	return bb
end

local function buildBroadsideCannon(
	model: Model,
	hull: BasePart,
	rootCF: CFrame,
	localOffset: Vector3,
	sideSign: number, -- -1 = port (-X), +1 = starboard (+X)
	cannonIndex: number
)
	local baseCF = rootCF * CFrame.new(localOffset)
	local yaw = if sideSign < 0 then math.pi / 2 else -math.pi / 2

	local carriage = makePart(
		"CannonCarriage_" .. cannonIndex,
		Vector3.new(1.5, 0.9, 1.8),
		baseCF * CFrame.Angles(0, yaw, 0),
		Color3.fromRGB(88, 58, 36),
		Enum.Material.WoodPlanks,
		model
	)
	PbrPalette.applySurface(carriage, "TarosAgedTimber", Color3.fromRGB(88, 58, 36))
	carriage.CanCollide = false
	weldTo(hull, carriage)

	local barrel = makePart(
		"CannonBarrel_" .. cannonIndex,
		Vector3.new(3.2, 0.95, 0.95),
		baseCF * CFrame.new(sideSign * 0.7, 0.55, 0) * CFrame.Angles(0, 0, if sideSign < 0 then 0 else math.pi),
		Color3.fromRGB(52, 56, 64),
		Enum.Material.Metal,
		model
	)
	PbrPalette.applySurface(barrel, "TarosForgedSteel", Color3.fromRGB(52, 56, 64))
	barrel.Shape = Enum.PartType.Cylinder
	barrel.CanCollide = false
	barrel:SetAttribute("IsBoatCannon", true)
	barrel:SetAttribute("CannonSide", sideSign)
	barrel:SetAttribute("CannonIndex", cannonIndex)
	weldTo(hull, barrel)

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "FireCannonPrompt"
	prompt.ActionText = "Fire Cannon"
	prompt.ObjectText = if sideSign < 0 then "Port Broadside" else "Starboard Broadside"
	prompt.KeyboardCode = Enum.KeyCode.F
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.Parent = barrel
end

function BoatBuilder.buildBoat(tier: Islands.BoatTier, spawnCFrame: CFrame, owner: Player?): Model
	local isSpeedboat = tier.id == "sentinel_speedboat"
	local length = tier.hullLength
	local width = math.clamp(length * 0.36, 5.2, 13.5)
	local hullHeight = if isSpeedboat then 2.2 else math.clamp(length * 0.13, 2.2, 4.4)
	local halfW = width * 0.5

	local hullPreset = if isSpeedboat then "TarosWarmPlaster" else "TarosAgedTimber"
	local hullColor = if isSpeedboat then PbrPalette.clampAlbedo(tier.hullColor, true) else PbrPalette.clampAlbedo(tier.hullColor, false)
	local hullMat = if isSpeedboat then Enum.Material.SmoothPlastic else Enum.Material.WoodPlanks
	local trimColor = if isSpeedboat then Color3.fromRGB(68, 182, 214) else Color3.fromRGB(184, 142, 60)
	local trimPreset = if isSpeedboat then "TarosForgedSteel" else "TarosBrushedBrass"
	local trimMat = Enum.Material.Metal
	local deckColor = if isSpeedboat
		then Color3.fromRGB(206, 212, 217)
		else PbrPalette.clampAlbedo(tier.hullColor:Lerp(Color3.fromRGB(196, 168, 126), 0.35), false)
	local tarredKeelColor = if isSpeedboat
		then Color3.fromRGB(52, 58, 68)
		else tier.hullColor:Lerp(Color3.fromRGB(28, 22, 18), 0.35)

	local model = Instance.new("Model")
	model.Name = "Boat_" .. tier.id .. (if owner then "_" .. owner.Name else "")
	model:SetAttribute("BoatTierId", tier.id)
	model:SetAttribute("HullHp", tier.maxHullHp)
	model:SetAttribute("MaxHullHp", tier.maxHullHp)
	model:SetAttribute("HasSkyTrenchCrystal", tier.hasSkyTrenchCrystal)
	model:SetAttribute("OwnerUserId", if owner then owner.UserId else 0)
	model:SetAttribute("LastDamageTick", 0)
	model:SetAttribute("Sinking", false)

	-- PrimaryPart: main hull block
	local hull = makePart("Hull", Vector3.new(width, hullHeight, length * 0.72), spawnCFrame, hullColor, hullMat, model)
	PbrPalette.applySurface(hull, hullPreset, hullColor)
	if isSpeedboat then
		hull.Reflectance = 0.18
		CollectionService:AddTag(hull, "PbrHeroMetal")
	else
		CollectionService:AddTag(hull, "PbrHeroTimber")
	end
	hull.Massless = false
	hull.CustomPhysicalProperties = PhysicalProperties.new(0.65, 0.35, 0.0, 1.0, 1.0)
	model.PrimaryPart = hull

	-- Recessed keel spine under hull (tarred oak on wooden tiers, gunmetal on speedboat)
	local keel = makePart(
		"Keel",
		Vector3.new(math.max(1.2, width * 0.22), hullHeight * 0.65, length * 0.8),
		spawnCFrame * CFrame.new(0, -hullHeight * 0.65, 0),
		tarredKeelColor,
		if isSpeedboat then Enum.Material.Metal else Enum.Material.WoodPlanks,
		model
	)
	PbrPalette.applySurface(keel, if isSpeedboat then "TarosForgedSteel" else "TarosAgedTimber", tarredKeelColor)
	keel.CanCollide = false
	weldTo(hull, keel)

	-- Planked main deck slab
	local deck = makePart(
		"MainDeck",
		Vector3.new(width - 0.6, 0.45, length * 0.72),
		spawnCFrame * CFrame.new(0, hullHeight * 0.5 + 0.15, 0),
		deckColor,
		hullMat,
		model
	)
	PbrPalette.applySurface(deck, hullPreset, deckColor)
	if isSpeedboat then
		deck.Reflectance = 0.18
	else
		CollectionService:AddTag(deck, "PbrHeroTimber")
	end
	weldTo(hull, deck)

	-- Gunwales (port & starboard brushed brass / anodized metal raised rails)
	local railHeight = if isSpeedboat then 0.75 else 1.25
	local railWidth = 0.55
	for _, side in ipairs({ -1, 1 }) do
		local rail = makePart(
			if side < 0 then "PortGunwale" else "StarboardGunwale",
			Vector3.new(railWidth, railHeight, length * 0.74),
			spawnCFrame * CFrame.new(side * (halfW - railWidth * 0.5), hullHeight * 0.5 + railHeight * 0.5 + 0.2, 0),
			trimColor,
			trimMat,
			model
		)
		PbrPalette.applySurface(rail, trimPreset, trimColor)
		weldTo(hull, rail)
	end

	-- V-tapered Bow using paired mirrored WedgeParts (-Z forward, rolled ±90° on Z)
	local bowLength = math.max(3.8, length * 0.26)
	local bowZ = -(length * 0.36 + bowLength * 0.5)
	for _, side in ipairs({ -1, 1 }) do
		local bowWedge = makePart(
			if side < 0 then "BowWedgePort" else "BowWedgeStarboard",
			Vector3.new(hullHeight * 1.05, halfW, bowLength),
			spawnCFrame * CFrame.new(side * halfW * 0.5, hullHeight * 0.025, bowZ) * CFrame.Angles(0, 0, if side < 0 then math.pi / 2 else -math.pi / 2),
			hullColor,
			hullMat,
			model,
			"WedgePart"
		)
		PbrPalette.applySurface(bowWedge, hullPreset, hullColor)
		if isSpeedboat then
			bowWedge.Reflectance = 0.18
		end
		weldTo(hull, bowWedge)
	end

	-- Bowsprit spar protruding from the prow (brushed brass trim)
	local bowspritLen = math.max(3.0, length * 0.22)
	local bowsprit = makePart(
		"Bowsprit",
		Vector3.new(0.48, 0.48, bowspritLen),
		spawnCFrame * CFrame.new(0, hullHeight * 0.58, -(length * 0.36 + bowLength + bowspritLen * 0.32)) * CFrame.Angles(math.rad(16), 0, 0),
		trimColor,
		trimMat,
		model
	)
	PbrPalette.applySurface(bowsprit, trimPreset, trimColor)
	bowsprit.CanCollide = false
	weldTo(hull, bowsprit)

	local bowAtt = Instance.new("Attachment")
	bowAtt.Name = "BowspritRigAttachment"
	bowAtt.Position = Vector3.new(0, 0, -bowspritLen * 0.45)
	bowAtt.Parent = bowsprit

	-- Sky-Trench Crystal prow emblem for crystal tiers (Neon ONLY on this small levitation gem!)
	if tier.hasSkyTrenchCrystal then
		local crystal = makePart(
			"SkyTrenchCrystal",
			Vector3.new(1.3, 2.8, 1.3),
			spawnCFrame * CFrame.new(0, hullHeight * 0.45, -(length * 0.36 + bowLength * 0.92)) * CFrame.Angles(math.rad(28), math.rad(45), 0),
			Color3.fromRGB(42, 202, 180),
			Enum.Material.Neon,
			model
		)
		PbrPalette.applySurface(crystal, "TarosEmissiveCore", Color3.fromRGB(42, 202, 180))
		crystal.CanCollide = false
		weldTo(hull, crystal)

		local cLight = Instance.new("PointLight")
		cLight.Color = Color3.fromRGB(42, 202, 180)
		cLight.Range = 18
		cLight.Brightness = 1.4
		cLight.Shadows = false
		cLight.Parent = crystal

		-- Sleek metallic hydro-fins on Sentinel Speedboat (no blown-out Neon trim!)
		if isSpeedboat then
			for _, side in ipairs({ -1, 1 }) do
				local fin = makePart(
					if side < 0 then "HydroFinPort" else "HydroFinStarboard",
					Vector3.new(2.2, 0.28, length * 0.42),
					spawnCFrame * CFrame.new(side * (halfW + 0.9), -hullHeight * 0.35, 1.0) * CFrame.Angles(0, 0, side * math.rad(-12)),
					trimColor,
					trimMat,
					model
				)
				PbrPalette.applySurface(fin, "TarosForgedSteel", trimColor)
				fin.CanCollide = false
				weldTo(hull, fin)
			end
		end
	end

	-- Tapered transom + elevated quarterdeck at stern (+Z)
	local sternZ = length * 0.36 + 0.8
	local transom = makePart(
		"Transom",
		Vector3.new(width * 0.94, hullHeight * 1.12, 1.6),
		spawnCFrame * CFrame.new(0, 0.25, sternZ),
		hullColor,
		hullMat,
		model
	)
	PbrPalette.applySurface(transom, hullPreset, hullColor)
	if isSpeedboat then
		transom.Reflectance = 0.18
	end
	weldTo(hull, transom)

	local hasQuarterdeck = tier.mastCount >= 2 or tier.hullLength >= 22
	local deckTopY = hullHeight * 0.5 + 0.4
	local helmY = deckTopY + 1.0
	local helmZ = sternZ - 3.2

	if hasQuarterdeck and not isSpeedboat then
		local qdLen = length * 0.26
		local qdH = 2.2
		local quarterdeck = makePart(
			"Quarterdeck",
			Vector3.new(width - 0.8, qdH, qdLen),
			spawnCFrame * CFrame.new(0, deckTopY + qdH * 0.5, sternZ - qdLen * 0.5 - 0.4),
			deckColor,
			hullMat,
			model
		)
		PbrPalette.applySurface(quarterdeck, hullPreset, deckColor)
		weldTo(hull, quarterdeck)
		helmY = deckTopY + qdH + 0.9
		helmZ = sternZ - qdLen * 0.55 - 0.4

		-- Stern lanterns (warm harbor core bulbs + non-shadow PointLights)
		for _, side in ipairs({ -1, 1 }) do
			local lantern = makePart(
				if side < 0 then "SternLanternPort" else "SternLanternStarboard",
				Vector3.new(0.65, 0.95, 0.65),
				spawnCFrame * CFrame.new(side * (halfW - 1.0), deckTopY + qdH + 2.4, sternZ - 0.2),
				Color3.fromRGB(217, 188, 118),
				Enum.Material.Neon,
				model
			)
			PbrPalette.applySurface(lantern, "TarosEmissiveCore", Color3.fromRGB(217, 188, 118))
			lantern.CanCollide = false
			weldTo(hull, lantern)
			local lLight = Instance.new("PointLight")
			lLight.Color = Color3.fromRGB(217, 188, 118)
			lLight.Range = 16
			lLight.Brightness = 1.1
			lLight.Shadows = false
			lLight.Parent = lantern
		end
	end

	-- Helm Seat (VehicleSeat for driver steering)
	local helmSeat = Instance.new("VehicleSeat")
	helmSeat.Name = "HelmSeat"
	helmSeat.Size = Vector3.new(2.2, 1.0, 2.2)
	helmSeat.CFrame = spawnCFrame * CFrame.new(0, helmY, helmZ)
	PbrPalette.applySurface(helmSeat, "TarosLeatherWrap", Color3.fromRGB(58, 42, 32))
	helmSeat.MaxSpeed = tier.speed
	helmSeat.Torque = 18
	helmSeat.TurnSpeed = 2.6
	helmSeat.HeadsUpDisplay = false
	helmSeat.Massless = true
	helmSeat.Parent = model
	weldTo(hull, helmSeat)

	-- Helm wheel stand in front of driver
	local wheelStand = makePart(
		"HelmWheelStand",
		Vector3.new(0.6, 2.2, 0.6),
		spawnCFrame * CFrame.new(0, helmY + 0.6, helmZ - 2.0),
		Color3.fromRGB(72, 48, 30),
		Enum.Material.WoodPlanks,
		model
	)
	PbrPalette.applySurface(wheelStand, "TarosAgedTimber", Color3.fromRGB(72, 48, 30))
	wheelStand.CanCollide = false
	weldTo(hull, wheelStand)

	local wheel = makePart(
		"HelmWheel",
		Vector3.new(0.28, 2.1, 2.1),
		spawnCFrame * CFrame.new(0, helmY + 1.5, helmZ - 2.3) * CFrame.Angles(0, math.pi / 2, 0),
		trimColor,
		Enum.Material.Metal,
		model
	)
	PbrPalette.applySurface(wheel, trimPreset, trimColor)
	wheel.Shape = Enum.PartType.Cylinder
	wheel.CanCollide = false
	weldTo(hull, wheel)

	-- Passenger Seats arranged along port/starboard benches
	local numPass = tier.passengerSeats
	local benchStartZ = -length * 0.22
	local benchEndZ = length * 0.16
	local rows = math.max(1, math.ceil(numPass / 2))
	for i = 1, numPass do
		local side = if i % 2 == 1 then -1 else 1
		local row = math.ceil(i / 2)
		local alpha = if rows > 1 then (row - 1) / (rows - 1) else 0.5
		local zPos = benchStartZ + (benchEndZ - benchStartZ) * alpha
		local seat = Instance.new("Seat")
		seat.Name = "PassengerSeat_" .. i
		seat.Size = Vector3.new(2.0, 0.85, 2.0)
		seat.CFrame = spawnCFrame * CFrame.new(side * (halfW - 1.6), deckTopY + 0.55, zPos)
		PbrPalette.applySurface(seat, if isSpeedboat then "TarosLeatherWrap" else "TarosAgedTimber", if isSpeedboat then Color3.fromRGB(48, 54, 66) else Color3.fromRGB(82, 54, 34))
		seat.Massless = true
		seat.Parent = model
		weldTo(hull, seat)
	end

	-- Masts, yardarms, Fabric sails, and Beam rigging
	local mastCount = tier.mastCount
	local mastSpacing = (length * 0.48) / math.max(1, mastCount)
	local firstMastTopAtt: Attachment? = nil
	local prevMastTopAtt: Attachment? = nil

	for m = 1, mastCount do
		local mastZ = if mastCount == 1
			then (if isSpeedboat then 2.5 else -length * 0.05)
			else (-length * 0.20 + (m - 1) * mastSpacing)
		local mastHeight = if isSpeedboat then 7.5 else (11.5 + tier.hullLength * 0.22 + (if m == 1 then 1.5 else 0))

		local mast = makePart(
			"Mast_" .. m,
			Vector3.new(mastHeight, 0.85, 0.85),
			spawnCFrame * CFrame.new(0, deckTopY + mastHeight * 0.5, mastZ) * CFrame.Angles(0, 0, math.pi / 2),
			if isSpeedboat then Color3.fromRGB(52, 56, 64) else Color3.fromRGB(96, 66, 40),
			if isSpeedboat then Enum.Material.Metal else Enum.Material.WoodPlanks,
			model
		)
		PbrPalette.applySurface(mast, if isSpeedboat then "TarosForgedSteel" else "TarosAgedTimber", if isSpeedboat then Color3.fromRGB(52, 56, 64) else Color3.fromRGB(96, 66, 40))
		mast.Shape = Enum.PartType.Cylinder
		mast.CanCollide = false
		weldTo(hull, mast)

		local topAtt = Instance.new("Attachment")
		topAtt.Name = "MastTopAtt_" .. m
		topAtt.Position = Vector3.new(mastHeight * 0.46, 0, 0)
		topAtt.Parent = mast

		if m == 1 then
			firstMastTopAtt = topAtt
			createBeamRigging(mast, topAtt, bowAtt, Color3.fromRGB(196, 184, 158))
		elseif prevMastTopAtt then
			createBeamRigging(mast, prevMastTopAtt, topAtt, Color3.fromRGB(196, 184, 158))
		end
		prevMastTopAtt = topAtt

		if not isSpeedboat then
			local yardW = width * (0.95 + (if m == 1 then 0.25 else 0.1))
			local yardY = deckTopY + mastHeight * 0.62
			local yardarm = makePart(
				"Yardarm_" .. m,
				Vector3.new(yardW, 0.42, 0.42),
				spawnCFrame * CFrame.new(0, yardY, mastZ - 0.55),
				Color3.fromRGB(88, 60, 38),
				Enum.Material.WoodPlanks,
				model
			)
			PbrPalette.applySurface(yardarm, "TarosAgedTimber", Color3.fromRGB(88, 60, 38))
			yardarm.CanCollide = false
			weldTo(hull, yardarm)

			local sailH = mastHeight * 0.44
			local sail = makePart(
				"Sail_" .. m,
				Vector3.new(yardW * 0.94, sailH, 0.28),
				spawnCFrame * CFrame.new(0, yardY - sailH * 0.52, mastZ - 0.72) * CFrame.Angles(math.rad(-6), 0, 0),
				tier.sailColor,
				Enum.Material.Fabric,
				model
			)
			PbrPalette.applySurface(sail, "TarosSailCanvas", tier.sailColor)
			sail.CanCollide = false
			sail.CastShadow = false
			sail:SetAttribute("BaseSize", sail.Size)
			sail:SetAttribute("BaseOffsetCF", spawnCFrame:ToObjectSpace(sail.CFrame))
			CollectionService:AddTag(sail, "BoatSail")
			weldTo(hull, sail)
		else
			-- Sleek translucent glacier/metal dorsal fin sail on Sentinel Speedboat (no blown-out Neon wall)
			local finSail = makePart(
				"EnergyFin",
				Vector3.new(0.28, 5.2, 6.5),
				spawnCFrame * CFrame.new(0, deckTopY + 3.2, mastZ + 0.8),
				tier.sailColor,
				Enum.Material.Ice,
				model,
				"WedgePart"
			)
			PbrPalette.applySurface(finSail, "TarosGlacierIce", tier.sailColor)
			finSail.Transparency = 0.22
			finSail.CanCollide = false
			finSail.CastShadow = false
			weldTo(hull, finSail)
		end
	end

	-- Rigging stays from foremast top to port/starboard gunwales
	if firstMastTopAtt then
		for _, side in ipairs({ -1, 1 }) do
			local railAtt = Instance.new("Attachment")
			railAtt.Position = Vector3.new(side * (halfW - 0.3), hullHeight * 0.5 + railHeight, 0)
			railAtt.Parent = hull
			createBeamRigging(hull, firstMastTopAtt, railAtt, Color3.fromRGB(190, 178, 152))
		end
	end

	-- Broadside Cannons (pairs: port + starboard)
	local cannonIdx = 0
	for p = 1, tier.cannonPairs do
		local alpha = if tier.cannonPairs > 1 then (p - 1) / (tier.cannonPairs - 1) else 0.5
		local cZ = -length * 0.18 + alpha * (length * 0.34)
		for _, side in ipairs({ -1, 1 }) do
			cannonIdx += 1
			buildBroadsideCannon(model, hull, spawnCFrame, Vector3.new(side * (halfW - 0.7), deckTopY + 0.35, cZ), side, cannonIdx)
		end
	end

	-- Portable Deck Repair Prompt on Hull (Verits repair when out of combat >= 5s)
	local repairPrompt = Instance.new("ProximityPrompt")
	repairPrompt.Name = "BoatRepairPrompt"
	repairPrompt.ActionText = string.format("Repair Hull (%d V| / 100 HP)", tier.repairCostPer100Hp)
	repairPrompt.ObjectText = tier.name
	repairPrompt.KeyboardCode = Enum.KeyCode.G
	repairPrompt.HoldDuration = 0.5
	repairPrompt.MaxActivationDistance = 14
	repairPrompt.RequiresLineOfSight = false
	repairPrompt.Parent = deck

	-- Hull HP BillboardGui (visible only when damaged)
	addHullHpBillboard(hull, tier)

	-- Buoyancy BodyMovers (AlignOrientation + LinearVelocity driven by BoatService)
	local estHullMass = math.max(hull.AssemblyMass, hull.Size.X * hull.Size.Y * hull.Size.Z * 0.65)
	local rootAtt = Instance.new("Attachment")
	rootAtt.Name = "BuoyancyAttachment"
	rootAtt.Parent = hull

	local alignOri = Instance.new("AlignOrientation")
	alignOri.Name = "BuoyancyAlign"
	alignOri.Mode = Enum.OrientationAlignmentMode.OneAttachment
	alignOri.Attachment0 = rootAtt
	alignOri.RigidityEnabled = false
	alignOri.MaxTorque = math.max(240000, estHullMass * 220)
	alignOri.Responsiveness = 14
	alignOri.CFrame = spawnCFrame
	alignOri.Parent = hull

	local linVel = Instance.new("LinearVelocity")
	linVel.Name = "BuoyancyVelocity"
	linVel.Attachment0 = rootAtt
	linVel.RelativeTo = Enum.ActuatorRelativeTo.World
	linVel.MaxForce = math.max(320000, estHullMass * 120)
	linVel.VectorVelocity = Vector3.zero
	linVel.Parent = hull

	return model
end

return BoatBuilder
