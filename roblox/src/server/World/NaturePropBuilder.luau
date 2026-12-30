--!strict
-- Nature, Caves & Fake-Wall Secret Builder:
--   * Stylized biome foliage (oasis palm, frost pine, sakura, crystal spore, temperate)
--   * Low-LOD biome shrubs, slate outcrops, hanging vines
--   * Tagged HerbSpawnTree markers (also keeps FruitSpawnTree tag & FRUIT_SPAWN_TREES array for compatibility)
--   * Selective caves (#5, #7, #11, #13, #14, #15, #19) with basalt ribs & CaveCrystalChest
--   * Walk-through Fake Wall chambers (CanCollide = false, tagged "FakeWall")

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Islands = require(Shared:WaitForChild("Islands"))
local PbrPalette = require(Shared:WaitForChild("PbrPalette"))
local NpcRigBuilder = require(script.Parent.Parent:WaitForChild("NpcRigBuilder"))
local ShorelineSwashBuilder = require(script.Parent:WaitForChild("ShorelineSwashBuilder"))

export type WorldCtx = {
	makePart: (parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material) -> Part,
	makeWedge: (parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material, presetOverride: string?) -> WedgePart,
	addPrompt: (parent: BasePart, actionText: string, objectText: string, stationKey: string, extra: { [string]: any }?) -> (),
	attachBudgetLight: (parent: BasePart, color: Color3, range: number, brightness: number) -> (),
	getOnChestOpened: () -> ((player: Player, tier: string, verits: number, tarots: number) -> ())?,
}

local NaturePropBuilder = {}

function NaturePropBuilder.getBiomeLeafColor(isl: Islands.IslandDef): Color3
	if isl.index == 0 then
		return Color3.fromRGB(62, 138, 86)
	elseif isl.index == 14 then
		return Color3.fromRGB(162, 202, 217)
	elseif isl.index == 15 then
		return Color3.fromRGB(172, 44, 72)
	elseif isl.index == 13 then
		return Color3.fromRGB(142, 52, 38)
	elseif isl.index == 18 then
		return Color3.fromRGB(212, 126, 166)
	elseif isl.index == 19 then
		return Color3.fromRGB(136, 88, 206)
	elseif isl.index == 7 then
		return Color3.fromRGB(114, 140, 66)
	elseif isl.index == 20 then
		return Color3.fromRGB(212, 186, 108)
	else
		return Color3.fromRGB(62, 112, 68)
	end
end

function NaturePropBuilder.addHangingVines(ctx: WorldCtx, parent: Instance, anchorPos: Vector3, count: number, spread: number, color: Color3, maxLen: number)
	for i = 1, count do
		local frac = if count > 1 then (i - 1) / (count - 1) - 0.5 else 0
		local len = maxLen * (0.55 + ((i * 37) % 10) * 0.045)
		local vine = ctx.makePart(parent, "HangingVine_" .. tostring(i), Vector3.new(0.45, len, 0.35), CFrame.new(anchorPos + Vector3.new(frac * spread, -len * 0.5, 0)), color, Enum.Material.Grass)
		vine.CanCollide = false
		vine.CastShadow = false
	end
end

function NaturePropBuilder.addScenicTree(ctx: WorldCtx, parent: Instance, pos: Vector3, leafColor: Color3, scale: number, islIndex: number?)
	local s = scale
	local idx = islIndex or 0

	if idx == 7 then
		local cur = pos
		local lean = Vector3.new(1.1 * s, 0, 0.5 * s)
		for seg = 1, 3 do
			local nextPos = cur + Vector3.new(0, 4.2 * s, 0) + lean * (seg * 0.45)
			local segPart = ctx.makePart(parent, "PalmTrunk", Vector3.new(1.8 * s, 4.6 * s, 1.8 * s), CFrame.lookAt((cur + nextPos) * 0.5, nextPos) * CFrame.Angles(math.rad(90), 0, 0), Color3.fromRGB(108, 76, 48), Enum.Material.WoodPlanks)
			segPart.CastShadow = false
			cur = nextPos
		end
		for f = 1, 5 do
			local ang = (f / 5) * math.pi * 2
			local frond = ctx.makePart(
				parent,
				"PalmFrond",
				Vector3.new(2.2 * s, 0.45 * s, 7.6 * s),
				CFrame.new(cur) * CFrame.Angles(0, ang, 0) * CFrame.new(0, 0.2 * s, -3.4 * s) * CFrame.Angles(math.rad(-22), 0, 0),
				leafColor,
				Enum.Material.LeafyGrass
			)
			frond.CanCollide = false
			frond.CastShadow = false
		end
	elseif idx == 14 then
		local trunk = ctx.makePart(parent, "PineTrunk", Vector3.new(10 * s, 2.0 * s, 2.0 * s), CFrame.new(pos + Vector3.new(0, 5 * s, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(68, 52, 42), Enum.Material.WoodPlanks)
		trunk.Shape = Enum.PartType.Cylinder
		local tiers = {
			{ y = 7.5, w = 9.5, h = 3.2, col = Color3.fromRGB(58, 108, 118) },
			{ y = 11.2, w = 7.2, h = 3.2, col = Color3.fromRGB(78, 138, 152) },
			{ y = 14.5, w = 4.6, h = 3.0, col = leafColor },
		}
		for _, t in ipairs(tiers) do
			local tier = ctx.makePart(parent, "PineTier", Vector3.new(t.h * s, t.w * s, t.w * s), CFrame.new(pos + Vector3.new(0, t.y * s, 0)) * CFrame.Angles(0, 0, math.rad(90)), t.col, Enum.Material.LeafyGrass)
			tier.Shape = Enum.PartType.Cylinder
			tier.CastShadow = false
		end
	elseif idx == 18 then
		local trunk = ctx.makePart(parent, "SakuraTrunk", Vector3.new(12.5 * s, 2.2 * s, 2.2 * s), CFrame.new(pos + Vector3.new(0.4 * s, 5.8 * s, 0)) * CFrame.Angles(0, 0, math.rad(82)), Color3.fromRGB(62, 42, 44), Enum.Material.WoodPlanks)
		trunk.Shape = Enum.PartType.Cylinder
		local clusters: { { off: Vector3, sz: Vector3, tint: number } } = {
			{ off = Vector3.new(0.8, 12.2, 0), sz = Vector3.new(13.5, 4.6, 12.5), tint = 0.0 },
			{ off = Vector3.new(-3.8, 11.2, 2.4), sz = Vector3.new(9.2, 3.8, 8.8), tint = 0.14 },
			{ off = Vector3.new(4.2, 13.6, -1.8), sz = Vector3.new(8.6, 3.6, 8.4), tint = 0.22 },
		}
		for _, c in ipairs(clusters) do
			local part = ctx.makePart(parent, "SakuraCanopy", c.sz * s, CFrame.new(pos + c.off * s), leafColor:Lerp(Color3.fromRGB(217, 198, 208), c.tint), Enum.Material.LeafyGrass)
			part.Shape = Enum.PartType.Ball
			part.CastShadow = false
		end
	elseif idx == 13 or idx == 19 then
		ctx.makePart(parent, "SporeTrunk", Vector3.new(2.0 * s, 11 * s, 2.0 * s), CFrame.new(pos + Vector3.new(0, 5.2 * s, 0)) * CFrame.Angles(math.rad(10), 0, math.rad(-8)), Color3.fromRGB(48, 42, 46), Enum.Material.Basalt)
		local branch =
			ctx.makePart(parent, "SporeBranch", Vector3.new(1.2 * s, 6.5 * s, 1.2 * s), CFrame.new(pos + Vector3.new(2.2 * s, 8.5 * s, 0.8 * s)) * CFrame.Angles(0, 0, math.rad(-32)), Color3.fromRGB(48, 42, 46), Enum.Material.Basalt)
		branch.CastShadow = false
		local cap = ctx.makePart(parent, "SporeCap", Vector3.new(8.5 * s, 3.6 * s, 8.5 * s), CFrame.new(pos + Vector3.new(-0.4 * s, 11.8 * s, 0)), PbrPalette.clampAlbedo(leafColor, false), Enum.Material.SmoothPlastic)
		cap.Shape = Enum.PartType.Ball
		cap.Transparency = 0.24
		cap.CastShadow = false
		local sideCap = ctx.makePart(
			parent,
			"SporeCapSmall",
			Vector3.new(4.8 * s, 2.6 * s, 4.8 * s),
			CFrame.new(pos + Vector3.new(4.2 * s, 11.2 * s, 1.2 * s)),
			PbrPalette.clampAlbedo(leafColor:Lerp(Color3.fromRGB(214, 210, 216), 0.16), false),
			Enum.Material.SmoothPlastic
		)
		sideCap.Shape = Enum.PartType.Ball
		sideCap.Transparency = 0.28
		sideCap.CastShadow = false
	else
		local tilt = if math.floor(pos.X + pos.Z) % 2 == 0 then 84 else 96
		local trunk = ctx.makePart(parent, "TreeTrunk", Vector3.new(12 * s, 2.3 * s, 2.3 * s), CFrame.new(pos + Vector3.new(0, 6 * s, 0)) * CFrame.Angles(0, 0, math.rad(tilt)), Color3.fromRGB(98, 64, 38), Enum.Material.WoodPlanks)
		trunk.Shape = Enum.PartType.Cylinder

		local mainCanopy = ctx.makePart(parent, "TreeCanopyMain", Vector3.new(11 * s, 7.5 * s, 11 * s), CFrame.new(pos + Vector3.new(0, 12.5 * s, 0)), leafColor, Enum.Material.LeafyGrass)
		mainCanopy.Shape = Enum.PartType.Ball
		mainCanopy.CastShadow = false
		local topCanopy = ctx.makePart(parent, "TreeCanopyTop", Vector3.new(7.5 * s, 5.5 * s, 7.5 * s), CFrame.new(pos + Vector3.new(0, 16.5 * s, 0)), leafColor:Lerp(Color3.fromRGB(214, 216, 206), 0.14), Enum.Material.LeafyGrass)
		topCanopy.Shape = Enum.PartType.Ball
		topCanopy.CastShadow = false
		local sideCanopy = ctx.makePart(parent, "TreeCanopySide", Vector3.new(7 * s, 5.5 * s, 7 * s), CFrame.new(pos + Vector3.new(3.2 * s, 11.5 * s, 2.2 * s)), leafColor:Lerp(Color3.new(0, 0, 0), 0.08), Enum.Material.LeafyGrass)
		sideCanopy.Shape = Enum.PartType.Ball
		sideCanopy.CastShadow = false
	end
end

function NaturePropBuilder.addBiomeFloraProps(ctx: WorldCtx, parent: Instance, isl: Islands.IslandDef, groundY: number, avoidPos: Vector3)
	local leafCol = NaturePropBuilder.getBiomeLeafColor(isl)
	local rockCol = isl.shoreColor:Lerp(Color3.fromRGB(68, 72, 82), 0.5)
	for i = 1, 6 do
		local ang = (i / 6) * math.pi * 2 + (isl.seed * 0.43)
		local dist = isl.radius * (0.42 + (i % 3) * 0.13)
		local p = isl.center + Vector3.new(math.cos(ang) * dist, groundY + 1.0, math.sin(ang) * dist)
		if (p - avoidPos).Magnitude > 22 then
			local bush = ctx.makePart(parent, "BiomeShrub_" .. tostring(i), Vector3.new(4.2, 2.6, 3.8), CFrame.new(p), leafCol:Lerp(Color3.fromRGB(28, 34, 24), 0.18), Enum.Material.LeafyGrass)
			bush.Shape = Enum.PartType.Ball
			bush.CanCollide = false
			bush.CastShadow = false
			local bushSub = ctx.makePart(parent, "BiomeShrubB_" .. tostring(i), Vector3.new(2.8, 2.0, 2.6), CFrame.new(p + Vector3.new(2.0, -0.3, 1.2)), leafCol, Enum.Material.LeafyGrass)
			bushSub.Shape = Enum.PartType.Ball
			bushSub.CanCollide = false
			bushSub.CastShadow = false
		end
	end
	for i = 1, 4 do
		local ang = (i / 4) * math.pi * 2 + (isl.seed * 0.67)
		local dist = isl.radius * (0.48 + (i % 2) * 0.14)
		local rp = isl.center + Vector3.new(math.cos(ang) * dist, groundY + 0.9, math.sin(ang) * dist)
		if (rp - avoidPos).Magnitude > 24 then
			local r1 = ctx.makePart(parent, "SlateOutcrop_" .. tostring(i), Vector3.new(3.8, 2.4, 3.2), CFrame.new(rp) * CFrame.Angles(0, ang, math.rad(12)), rockCol, Enum.Material.Slate)
			r1.CastShadow = false
			local r2 = ctx.makePart(parent, "SlateOutcropB_" .. tostring(i), Vector3.new(2.4, 1.8, 2.2), CFrame.new(rp + Vector3.new(1.8, -0.3, -1.0)) * CFrame.Angles(0, ang + 0.6, math.rad(-8)), rockCol, Enum.Material.Slate)
			r2.CastShadow = false
		end
	end
end

-- Tagged HerbSpawnTree (also keeps FruitSpawnTree tag & tree list for compatibility with WildHerbTreeService)
function NaturePropBuilder.addHerbSpawnTree(ctx: WorldCtx, parent: Instance, pos: Vector3, leafColor: Color3, islIndex: number?, treePositions: { Vector3 })
	NaturePropBuilder.addScenicTree(ctx, parent, pos, leafColor, 1.15, islIndex)
	local marker = ctx.makePart(parent, "HerbSpawnTree", Vector3.new(13, 8.5, 13), CFrame.new(pos + Vector3.new(0, 14.5, 0)), leafColor, Enum.Material.Grass)
	marker.Shape = Enum.PartType.Ball
	marker.Transparency = 1
	marker.CanCollide = false
	marker.CastShadow = false
	CollectionService:AddTag(marker, "HerbSpawnTree")
	CollectionService:AddTag(marker, "FruitSpawnTree")
	table.insert(treePositions, pos + Vector3.new(0, 2.6, 0))
end

function NaturePropBuilder.addSelectiveCave(ctx: WorldCtx, parent: Instance, isl: Islands.IslandDef, plateauGroundY: number?)
	local center = isl.center
	local radius = isl.radius
	local groundY = plateauGroundY or 2.3
	local rockColor = isl.shoreColor:Lerp(Color3.fromRGB(58, 62, 70), 0.48)
	local basaltColor = Color3.fromRGB(48, 42, 46)
	local accentColor = isl.accentColor
	local cavePos = center + Vector3.new(radius * 0.36, groundY - 0.1, -radius * 0.30)

	for _, side in ipairs({ -1, 1 }) do
		ctx.makeWedge(
			parent,
			if side < 0 then "CaveButtressL" else "CaveButtressR",
			Vector3.new(7, 15, 22),
			CFrame.new(cavePos + Vector3.new(side * 9.8, 7.2, 0)) * CFrame.Angles(0, 0, side * math.rad(16)),
			rockColor,
			Enum.Material.Slate,
			"TarosWeatheredSlate"
		)
		ctx.makeWedge(
			parent,
			if side < 0 then "CaveArchCrownL" else "CaveArchCrownR",
			Vector3.new(12, 8.5, 11.5),
			CFrame.new(cavePos + Vector3.new(side * 5.2, 15.2, 0.4)) * CFrame.Angles(0, if side < 0 then math.pi / 2 else -math.pi / 2, math.rad(-side * 12)),
			rockColor:Lerp(basaltColor, 0.35),
			Enum.Material.Slate,
			"TarosWeatheredSlate"
		)
	end
	for rIdx = 1, 4 do
		local zOff = 7.5 - (rIdx - 1) * 5.2
		local archW = 24 - rIdx * 1.8
		local archH = 19.2 - rIdx * 1.2
		local rib = ctx.makePart(
			parent,
			"CaveBasaltRib_" .. tostring(rIdx),
			Vector3.new(archW, 3.8 + (rIdx % 2) * 1.2, 4.4),
			CFrame.new(cavePos + Vector3.new(0, archH, zOff)) * CFrame.Angles(math.rad(-8 + rIdx * 3), 0, math.rad(if rIdx % 2 == 0 then 4 else -4)),
			basaltColor,
			Enum.Material.Basalt
		)
		PbrPalette.applySurface(rib, "TarosVolcanicBasalt", basaltColor)
		rib.CastShadow = (rIdx <= 2)
		for _, side in ipairs({ -1, 1 }) do
			local flankRib = ctx.makePart(
				parent,
				"CaveSideRib_" .. tostring(rIdx) .. "_" .. tostring(side),
				Vector3.new(4.2, 16 - rIdx * 0.9, 4.6),
				CFrame.new(cavePos + Vector3.new(side * (9.6 - rIdx * 0.6), 7.8 - rIdx * 0.4, zOff)) * CFrame.Angles(0, side * math.rad(10), side * math.rad(14)),
				basaltColor,
				Enum.Material.Basalt
			)
			PbrPalette.applySurface(flankRib, "TarosVolcanicBasalt", basaltColor)
			flankRib.CastShadow = false
		end
	end
	ctx.makeWedge(parent, "CaveBackCap", Vector3.new(20, 17, 9.5), CFrame.new(cavePos + Vector3.new(0, 8.2, -11.5)) * CFrame.Angles(0, math.pi, 0), rockColor, Enum.Material.Slate, "TarosWeatheredSlate")

	local crystal = ctx.makePart(parent, "CaveCrystal", Vector3.new(2.4, 5.5, 2.4), CFrame.new(cavePos + Vector3.new(0, 2.8, -5.5)), PbrPalette.clampAlbedo(accentColor, false), Enum.Material.SmoothPlastic)
	crystal.Reflectance = 0.12
	ctx.attachBudgetLight(crystal, PbrPalette.clampAlbedo(accentColor, false), 20, 1.10)

	local stalagmites = {
		{ off = Vector3.new(-4.2, 2.0, -5.0), sz = Vector3.new(1.8, 4.4, 1.8), tilt = 12 },
		{ off = Vector3.new(4.4, 2.4, -4.5), sz = Vector3.new(2.0, 5.2, 2.0), tilt = -14 },
		{ off = Vector3.new(-3.6, 1.4, 2.2), sz = Vector3.new(1.4, 3.0, 1.4), tilt = 8 },
	}
	for sIdx, st in ipairs(stalagmites) do
		local isBasalt = (sIdx % 2 == 1)
		local stoneCol = if isBasalt then Color3.fromRGB(48, 42, 46) else Color3.fromRGB(72, 76, 86)
		local sm = ctx.makePart(parent, "CaveStalagmite_" .. tostring(sIdx), st.sz, CFrame.new(cavePos + st.off) * CFrame.Angles(0, sIdx * 0.8, math.rad(st.tilt)), stoneCol, if isBasalt then Enum.Material.Basalt else Enum.Material.Slate)
		PbrPalette.applySurface(sm, if isBasalt then "TarosVolcanicBasalt" else "TarosWeatheredSlate", stoneCol)
		sm.CastShadow = false
	end

	NaturePropBuilder.addHangingVines(ctx, parent, cavePos + Vector3.new(0, 14.2, 9.2), 4, 10, Color3.fromRGB(48, 112, 62), 6.2)

	local caveVerits = 1600 + isl.index * 520
	local caveTarots = 12 + isl.index
	local chestPos = cavePos + Vector3.new(0, 1.2, -1.5)
	local chest = ctx.makePart(parent, "CaveCrystalChest", Vector3.new(3.8, 2.5, 2.8), CFrame.new(chestPos), accentColor, Enum.Material.Metal)
	local lid = ctx.makePart(parent, "CaveCrystalChestLid", Vector3.new(4.0, 0.55, 3.0), CFrame.new(chestPos + Vector3.new(0, 1.15, 0)), Color3.fromRGB(42, 34, 52), Enum.Material.WoodPlanks)
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Open Cave Crystal Chest"
	prompt.ObjectText = string.format("+%d V| +%d Tarots", caveVerits, caveTarots)
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonY
	prompt.HoldDuration = 0.3
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.Parent = chest
	local onCooldown = false
	prompt.Triggered:Connect(function(player: Player)
		if onCooldown then return end
		onCooldown = true
		chest.Transparency = 0.85
		lid.Transparency = 0.85
		prompt.Enabled = false
		local cb = ctx.getOnChestOpened()
		if cb then cb(player, "Crystal", caveVerits, caveTarots) end
		task.delay(180, function()
			if chest.Parent then
				chest.Transparency = 0
				lid.Transparency = 0
				prompt.Enabled = true
				onCooldown = false
			end
		end)
	end)
end

function NaturePropBuilder.addFakeWallChamber(ctx: WorldCtx, parent: Instance, isl: Islands.IslandDef, plateauGroundY: number?)
	if not isl.fakeWallSecret then return end
	local groundY = plateauGroundY or 2.3
	local isFloating = isl.shape == "FloatingArchipelago"
	local offsetScale = if isFloating then 0.34 else 0.42
	local chamberPos = isl.center + Vector3.new(-isl.radius * offsetScale, groundY + 0.7, -isl.radius * (if isFloating then 0.24 else 0.32))
	ctx.makePart(parent, "SecretWallL", Vector3.new(2, 12, 14), CFrame.new(chamberPos + Vector3.new(-7, 5, 0)), isl.shoreColor, Enum.Material.Slate)
	ctx.makePart(parent, "SecretWallR", Vector3.new(2, 12, 14), CFrame.new(chamberPos + Vector3.new(7, 5, 0)), isl.shoreColor, Enum.Material.Slate)
	ctx.makePart(parent, "SecretWallB", Vector3.new(16, 12, 2), CFrame.new(chamberPos + Vector3.new(0, 5, -7)), isl.shoreColor, Enum.Material.Slate)
	ctx.makePart(parent, "SecretRoof", Vector3.new(16, 2, 16), CFrame.new(chamberPos + Vector3.new(0, 11.5, 0)), isl.shoreColor, Enum.Material.Slate)

	local fakeWall = ctx.makePart(parent, "FakeWall", Vector3.new(12, 11, 1.4), CFrame.new(chamberPos + Vector3.new(0, 5, 7)), isl.shoreColor, Enum.Material.Slate)
	fakeWall.CanCollide = false
	CollectionService:AddTag(fakeWall, "FakeWall")

	local npc = NpcRigBuilder.buildRig({
		name = if isl.index == 5 then "Foresight Master" elseif isl.index == 20 then "Preview Archivist" else "Secret Master",
		title = isl.fakeWallSecret,
		position = chamberPos + Vector3.new(0, 1.0, -2),
		skinColor = Color3.fromRGB(206, 184, 174),
		torsoColor = Color3.fromRGB(38, 28, 62),
		limbColor = Color3.fromRGB(26, 22, 44),
		accentColor = isl.accentColor,
		eyeColor = isl.accentColor,
		cloakColor = Color3.fromRGB(22, 18, 38),
		hasCrown = isl.index == 20,
		anchored = true,
	})
	npc.Parent = parent
	if npc.PrimaryPart then
		local stationKey = if isl.index == 20 then "Sea2PreviewChamber" else "SwordSeller"
		ctx.addPrompt(npc.PrimaryPart, "Speak to Secret Master", isl.fakeWallSecret, stationKey, {
			islandIndex = isl.index,
		})
	end
end

function NaturePropBuilder.sculptOrganicLobe(ctx: WorldCtx, parent: Instance, center: Vector3, baseRadius: number, seed: number, topColor: Color3, shoreColor: Color3, topMat: Enum.Material)
	for i = 1, 14 do
		local ang = (i / 14) * math.pi * 2
		local n1 = math.noise(math.cos(ang) * 1.4, math.sin(ang) * 1.4, seed * 0.13)
		local n2 = math.noise(math.cos(ang) * 3.1, math.sin(ang) * 3.1, seed * 0.37)
		local r = baseRadius * (0.78 + n1 * 0.24 + n2 * 0.10)
		local lobeR = r * 0.48
		local offset = Vector3.new(math.cos(ang) * (r * 0.56), 0, math.sin(ang) * (r * 0.56))
		local shore = ctx.makePart(parent, "ShoreLobe_" .. tostring(i), Vector3.new(6.5, lobeR * 2.25, lobeR * 2.25), CFrame.new(center + offset + Vector3.new(0, -3.2, 0)) * CFrame.Angles(0, 0, math.rad(90)), shoreColor, Enum.Material.Sand)
		shore.Shape = Enum.PartType.Cylinder
		local elev = 0.8 + math.abs(n1) * 3.4
		local turf = ctx.makePart(parent, "TurfLobe_" .. tostring(i), Vector3.new(2.8 + elev, lobeR * 1.9, lobeR * 1.9), CFrame.new(center + offset + Vector3.new(0, elev * 0.4, 0)) * CFrame.Angles(0, 0, math.rad(90)), topColor, topMat)
		turf.Shape = Enum.PartType.Cylinder
	end
	local core = ctx.makePart(parent, "CorePlateau", Vector3.new(4.6, baseRadius * 1.32, baseRadius * 1.32), CFrame.new(center) * CFrame.Angles(0, 0, math.rad(90)), topColor, topMat)
	core.Shape = Enum.PartType.Cylinder
end

local function addBridgeSpan(ctx: WorldCtx, parent: Instance, name: string, posA: Vector3, posB: Vector3, width: number, isGlowing: boolean)
	local delta = posB - posA
	if delta.Magnitude < 1 then return end
	local cf = CFrame.lookAt((posA + posB) * 0.5, posB)
	local deck = ctx.makePart(parent, name, Vector3.new(width, 1.3, delta.Magnitude), cf, if isGlowing then Color3.fromRGB(156, 198, 216) else Color3.fromRGB(108, 76, 48), if isGlowing then Enum.Material.Ice else Enum.Material.WoodPlanks)
	if isGlowing then
		PbrPalette.applySurface(deck, "TarosGlacierIce", Color3.fromRGB(156, 198, 216))
		deck.Transparency = 0.24
	else
		CollectionService:AddTag(deck, "PbrHeroTimber")
	end
	for _, side in ipairs({ -1, 1 }) do
		local rail = ctx.makePart(
			parent,
			name .. "_Rail",
			Vector3.new(0.45, 0.45, delta.Magnitude),
			cf * CFrame.new(side * (width * 0.46), 2.2, 0),
			if isGlowing then Color3.fromRGB(104, 196, 214) else Color3.fromRGB(152, 124, 82),
			if isGlowing then Enum.Material.Ice else Enum.Material.Fabric
		)
		rail.CanCollide = false
		rail.CastShadow = false
	end
end

function NaturePropBuilder.buildIslandShape(ctx: WorldCtx, parent: Instance, isl: Islands.IslandDef)
	local toCenter = Vector3.new(-isl.center.X, 0, -isl.center.Z)
	local dockDir = if toCenter.Magnitude > 1 then toCenter.Unit else Vector3.new(0, 0, -1)
	local backDir, rightDir = -dockDir, Vector3.new(-dockDir.Z, 0, dockDir.X)
	local r = isl.radius
	local cliffColor = isl.shoreColor:Lerp(Color3.fromRGB(54, 58, 66), 0.45)

	if isl.shape == "CrescentLagoon" then
		NaturePropBuilder.sculptOrganicLobe(ctx, parent, isl.center + backDir * (r * 0.12) - rightDir * (r * 0.50), r * 0.62, isl.seed, isl.topColor, isl.shoreColor, isl.topMaterial)
		NaturePropBuilder.sculptOrganicLobe(ctx, parent, isl.center + backDir * (r * 0.44), r * 0.66, isl.seed + 5, isl.topColor, isl.shoreColor, isl.topMaterial)
		NaturePropBuilder.sculptOrganicLobe(ctx, parent, isl.center + backDir * (r * 0.12) + rightDir * (r * 0.50), r * 0.62, isl.seed + 11, isl.topColor, isl.shoreColor, isl.topMaterial)
		local cove = ctx.makePart(
			parent,
			"LagoonCoveWater",
			Vector3.new(1.2, r * 0.68, r * 0.68),
			CFrame.new(isl.center + dockDir * (r * 0.08) + Vector3.new(0, -0.5, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			Color3.fromRGB(52, 186, 198),
			Enum.Material.Ice
		)
		cove.Shape, cove.Transparency, cove.CanCollide, cove.CastShadow = Enum.PartType.Cylinder, 0.35, false, false
		local padW = if isl.index == 0 then r * 1.18 else r * 0.56
		local padOff = if isl.index == 0 then 0.34 else 0.58
		local frontPad = ctx.makePart(parent, "CrescentDockApron", Vector3.new(4.6, padW, padW), CFrame.new(isl.center + dockDir * (r * padOff)) * CFrame.Angles(0, 0, math.rad(90)), isl.topColor, isl.topMaterial)
		frontPad.Shape = Enum.PartType.Cylinder
		if isl.index == 0 then
			local hubFloor = ctx.makePart(parent, "SanctuaryLagoonSupport", Vector3.new(4.6, 128, 128), CFrame.new(isl.center) * CFrame.Angles(0, 0, math.rad(90)), isl.topColor, isl.topMaterial)
			hubFloor.Shape = Enum.PartType.Cylinder
		end
	elseif isl.shape == "ChainedIslets" then
		NaturePropBuilder.sculptOrganicLobe(ctx, parent, isl.center, r * 0.88, isl.seed, isl.topColor, isl.shoreColor, isl.topMaterial)
		local sats = {
			{ offset = rightDir * (r * 0.86) + backDir * (r * 0.24), rad = r * 0.42, seed = 11 },
			{ offset = -rightDir * (r * 0.82) - backDir * (r * 0.16), rad = r * 0.38, seed = 19 },
			{ offset = backDir * (r * 0.90) + rightDir * (r * 0.18), rad = r * 0.34, seed = 29 },
		}
		for idx, sat in ipairs(sats) do
			local sc = isl.center + sat.offset
			NaturePropBuilder.sculptOrganicLobe(ctx, parent, sc, sat.rad, isl.seed + sat.seed, isl.topColor, isl.shoreColor, isl.topMaterial)
			local d = sat.offset.Unit
			addBridgeSpan(ctx, parent, "IsletBridge_" .. tostring(idx), isl.center + d * (r * 0.56) + Vector3.new(0, 2.8, 0), sc - d * (sat.rad * 0.56) + Vector3.new(0, 2.8, 0), 8.5, false)
		end
	elseif isl.shape == "JaggedPeninsula" then
		local tiers = {
			{ dist = -0.34, rad = 0.78, y = 1.6, seed = 0 },
			{ dist = -0.02, rad = 0.68, y = 0.9, seed = 7 },
			{ dist = 0.28, rad = 0.58, y = 0.3, seed = 13 },
			{ dist = 0.54, rad = 0.46, y = 0.0, seed = 21 },
		}
		for idx, tier in ipairs(tiers) do
			local pos = isl.center + dockDir * (r * tier.dist) + Vector3.new(0, tier.y, 0)
			NaturePropBuilder.sculptOrganicLobe(ctx, parent, pos, r * tier.rad, isl.seed + tier.seed, isl.topColor, isl.shoreColor, isl.topMaterial)
			if idx <= 3 then
				for _, side in ipairs({ -1, 1 }) do
					local fp = pos + rightDir * (side * r * tier.rad * 0.62) + Vector3.new(0, 5.5 + (4 - idx) * 2.5, 0)
					local fl = ctx.makePart(
						parent,
						"PeninsulaFlank_" .. tostring(idx) .. "_" .. tostring(side),
						Vector3.new(12 + (4 - idx) * 3.5, 16, 12),
						CFrame.lookAt(fp, fp + dockDir) * CFrame.Angles(math.rad((idx % 2) * 5), side * math.rad(14), 0),
						cliffColor,
						Enum.Material.Slate
					)
					fl.CastShadow = true
				end
			end
		end
	elseif isl.shape == "SplitGorge" then
		NaturePropBuilder.sculptOrganicLobe(ctx, parent, isl.center - rightDir * (r * 0.45), r * 0.65, isl.seed, isl.topColor, isl.shoreColor, isl.topMaterial)
		NaturePropBuilder.sculptOrganicLobe(ctx, parent, isl.center + rightDir * (r * 0.45), r * 0.65, isl.seed + 7, isl.topColor, isl.shoreColor, isl.topMaterial)
		addBridgeSpan(ctx, parent, "GorgeBridge", isl.center - rightDir * (r * 0.30) + Vector3.new(0, 3.0, 0), isl.center + rightDir * (r * 0.30) + Vector3.new(0, 3.0, 0), 14, false)
		local ac = isl.center + backDir * (r * 0.14)
		for _, side in ipairs({ -1, 1 }) do
			ctx.makePart(
				parent,
				"GorgeArchPillar_" .. tostring(side),
				Vector3.new(9, 28, 12),
				CFrame.lookAt(ac + rightDir * (side * r * 0.24) + Vector3.new(0, 12, 0), ac + dockDir * 10 + Vector3.new(0, 12, 0)),
				cliffColor,
				Enum.Material.Slate
			)
		end
		ctx.makePart(parent, "GorgeStoneArch", Vector3.new(r * 0.56, 6.5, 11), CFrame.lookAt(ac + Vector3.new(0, 26, 0), ac + dockDir * 10 + Vector3.new(0, 26, 0)), cliffColor, Enum.Material.Slate)
		local ps = ctx.makePart(parent, "GorgePlazaPad", Vector3.new(4.6, 62, 62), CFrame.new(isl.center + dockDir * (r * 0.44)) * CFrame.Angles(0, 0, math.rad(90)), isl.topColor, isl.topMaterial)
		ps.Shape = Enum.PartType.Cylinder
	elseif isl.shape == "RingAtoll" then
		for i = 1, 7 do
			local ang = (i / 7) * math.pi * 2
			NaturePropBuilder.sculptOrganicLobe(ctx, parent, isl.center + Vector3.new(math.cos(ang) * (r * 0.60), 0.6, math.sin(ang) * (r * 0.60)), r * 0.44, isl.seed + i * 5, isl.topColor, isl.shoreColor, isl.topMaterial)
		end
		local bf = ctx.makePart(parent, "AtollBasinFloor", Vector3.new(2.4, r * 0.78, r * 0.78), CFrame.new(isl.center + Vector3.new(0, -1.2, 0)) * CFrame.Angles(0, 0, math.rad(90)), isl.shoreColor, Enum.Material.Sand)
		bf.Shape = Enum.PartType.Cylinder
		local bw = ctx.makePart(parent, "AtollBasinWater", Vector3.new(0.8, r * 0.56, r * 0.56), CFrame.new(isl.center + Vector3.new(0, -0.2, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(48, 178, 198), Enum.Material.Ice)
		bw.Shape, bw.Transparency, bw.CanCollide, bw.CastShadow = Enum.PartType.Cylinder, 0.42, false, false
		local fa = ctx.makePart(parent, "AtollPlazaPad", Vector3.new(4.6, 66, 66), CFrame.new(isl.center + dockDir * (r * 0.44)) * CFrame.Angles(0, 0, math.rad(90)), isl.topColor, isl.topMaterial)
		fa.Shape = Enum.PartType.Cylinder
	elseif isl.shape == "FloatingArchipelago" then
		local skyElev = 18
		NaturePropBuilder.sculptOrganicLobe(ctx, parent, isl.center + Vector3.new(0, skyElev, 0), r * 0.78, isl.seed, isl.topColor, isl.shoreColor, isl.topMaterial)
		for i = 1, 5 do
			local ang = (i / 5) * math.pi * 2 + 0.3
			local sp = isl.center + Vector3.new(math.cos(ang) * (if i == 1 then 0 else r * 0.34), skyElev - (if i == 1 then 34 else 22 + (i % 3) * 6) * 0.5 - 1.5, math.sin(ang) * (if i == 1 then 0 else r * 0.34))
			local spike = ctx.makePart(
				parent,
				"FloatingUndersideSpike_" .. tostring(i),
				Vector3.new(if i == 1 then r * 0.48 else r * 0.24, if i == 1 then 34 else 22 + (i % 3) * 6, if i == 1 then r * 0.48 else r * 0.24),
				CFrame.new(sp) * CFrame.Angles(math.rad((i % 2) * 8), ang, math.rad(180)),
				Color3.fromRGB(46, 44, 54),
				Enum.Material.Basalt
			)
			spike.CastShadow = false
		end
		local landing = isl.center + dockDir * (r * 0.56)
		NaturePropBuilder.sculptOrganicLobe(ctx, parent, landing, r * 0.52, isl.seed + 53, isl.topColor, isl.shoreColor, isl.topMaterial)
		local sStart, sEnd = landing + backDir * (r * 0.16), isl.center + dockDir * (r * 0.18)
		for step = 1, 10 do
			local frac = (step - 1) / 9
			local p = sStart:Lerp(sEnd, frac) + Vector3.new(0, 2.2 + frac * skyElev, 0)
			ctx.makePart(parent, "SkyStair_" .. tostring(step), Vector3.new(12, 1.6, 4.2), CFrame.lookAt(p, sEnd + Vector3.new(0, p.Y - isl.center.Y, 0)), Color3.fromRGB(192, 188, 206), Enum.Material.Marble)
		end
		local dg = ctx.makePart(parent, "FloatingDockGround", Vector3.new(4.6, r * 1.12, r * 1.12), CFrame.new(isl.center + dockDir * (r * 0.42)) * CFrame.Angles(0, 0, math.rad(90)), isl.topColor, isl.topMaterial)
		dg.Shape = Enum.PartType.Cylinder
	else
		NaturePropBuilder.sculptOrganicLobe(ctx, parent, isl.center, r, isl.seed, isl.topColor, isl.shoreColor, isl.topMaterial)
	end
end

function NaturePropBuilder.addTerrainHillsAndCliffs(ctx: WorldCtx, parent: Instance, isl: Islands.IslandDef, groundY: number)
	local r, elevOffset, isFloating = isl.radius, groundY - 2.3, isl.shape == "FloatingArchipelago"
	local cliffColor = isl.shoreColor:Lerp(Color3.fromRGB(58, 62, 70), 0.45)
	local toCenter = Vector3.new(-isl.center.X, 0, -isl.center.Z)
	local dockDir = if toCenter.Magnitude > 1 then toCenter.Unit else Vector3.new(0, 0, -1)
	local backDir, rightDir = -dockDir, Vector3.new(-dockDir.Z, 0, dockDir.X)

	if isl.index > 0 then
		local rDist = if isFloating then r * 0.34 else r * 0.42
		local rScale = if isFloating then 0.56 else 0.72
		local rc = isl.center + backDir * rDist
		local ridge = ctx.makePart(parent, "BossRidgeTerrace", Vector3.new(10, r * rScale, r * rScale), CFrame.new(rc + Vector3.new(0, 5.2 + elevOffset, 0)) * CFrame.Angles(0, 0, math.rad(90)), cliffColor, Enum.Material.Slate)
		ridge.Shape = Enum.PartType.Cylinder
		ShorelineSwashBuilder.addCliffScreeApron(ctx, parent, rc + Vector3.new(0, groundY, 0), math.min(260, r * rScale * 0.5), isl.seed + 3, cliffColor, Enum.Material.Slate)
		local rt = ctx.makePart(parent, "BossRidgeTop", Vector3.new(2.2, r * (rScale - 0.04), r * (rScale - 0.04)), CFrame.new(rc + Vector3.new(0, 10.6 + elevOffset, 0)) * CFrame.Angles(0, 0, math.rad(90)), isl.topColor, isl.topMaterial)
		rt.Shape = Enum.PartType.Cylinder
		local stStart = rc + dockDir * (r * rScale * 0.5)
		for step = 1, 7 do
			local frac = (step - 1) / 6
			local sp = stStart + backDir * (frac * 14) + Vector3.new(0, 2.2 + elevOffset + frac * 9.0, 0)
			ctx.makePart(parent, "RidgeStair_" .. tostring(step), Vector3.new(14, 1.8, 3.2), CFrame.lookAt(sp, sp + backDir), Color3.fromRGB(132, 134, 142), Enum.Material.Cobblestone)
		end
		for _, side in ipairs({ -1, 1 }) do
			local hp = isl.center + backDir * (r * (if isFloating then 0.22 else 0.28)) + rightDir * (side * r * (if isFloating then 0.42 else 0.52))
			local hRad = r * (if isFloating then 0.28 else 0.36)
			local hill = ctx.makePart(parent, "SideHill_" .. tostring(side), Vector3.new(18, hRad, hRad), CFrame.new(hp + Vector3.new(0, 8.5 + elevOffset, 0)) * CFrame.Angles(0, 0, math.rad(90)), cliffColor, Enum.Material.Slate)
			hill.Shape = Enum.PartType.Cylinder
			local cap =
				ctx.makePart(parent, "SideHillCap_" .. tostring(side), Vector3.new(3.0, hRad * 0.88, hRad * 0.88), CFrame.new(hp + Vector3.new(0, 18.0 + elevOffset, 0)) * CFrame.Angles(0, 0, math.rad(90)), isl.topColor, isl.topMaterial)
			cap.Shape = Enum.PartType.Cylinder
			if isl.index ~= 7 and isl.index ~= 13 and isl.index ~= 14 then NaturePropBuilder.addHangingVines(ctx, parent, hp + dockDir * (hRad * 0.48) + Vector3.new(0, 16.8 + elevOffset, 0), 3, 12, Color3.fromRGB(52, 118, 62), 9) end
		end
	end

	for i = 1, 8 do
		local ang = (i / 8) * math.pi * 2 + (isl.seed * 0.31)
		local dist = r * ((if isFloating then 0.44 else 0.58) + (i % 3) * 0.09)
		local bs = 4.5 + (i % 4) * 2.2
		local rock = ctx.makePart(
			parent,
			"Boulder_" .. tostring(i),
			Vector3.new(bs * 1.2, bs * 0.85, bs),
			CFrame.new(isl.center + Vector3.new(math.cos(ang) * dist, 2.5 + elevOffset, math.sin(ang) * dist)) * CFrame.Angles(0, ang, math.rad((i % 3) * 8)),
			cliffColor,
			Enum.Material.Slate
		)
		rock.Shape, rock.CastShadow = Enum.PartType.Ball, false
	end
end

return NaturePropBuilder
