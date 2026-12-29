--!strict
-- Unique Architectural Hero Silhouettes per Progression Island (#1-#20)
-- Every island reads unmistakably from the horizon (matte PBR RGB <= 217, ZERO Neon, ZERO PointLight spam).
-- Uses crisp beveled part/wedge geometry + optional lightweight EditableMesh diamond crest.

local AssetService = game:GetService("AssetService")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Islands = require(Shared:WaitForChild("Islands"))
local PbrPalette = require(Shared:WaitForChild("PbrPalette"))
local ShorelineSwashBuilder = require(script.Parent:WaitForChild("ShorelineSwashBuilder"))

export type WorldCtx = {
	makePart: (parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material) -> Part,
	makeWedge: (parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material, presetOverride: string?) -> WedgePart,
}

local IslandLandmarksBuilder = {}

local function safeCol(col: Color3, isMetal: boolean?): Color3 return PbrPalette.clampAlbedo(col, isMetal == true) end

local function partNoShadow(ctx: WorldCtx, parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material): Part
	local p = ctx.makePart(parent, name, size, cf, safeCol(color, mat == Enum.Material.Metal), mat)
	p.CastShadow = false
	return p
end

local function tryEditableCrest(parent: Instance, name: string, cf: CFrame, scale: Vector3, color: Color3): Instance?
	local ok, created = pcall(function()
		local em = (AssetService :: any):CreateEditableMesh()
		if not em then return nil end
		local vTop = em:AddVertex(Vector3.new(0, 1.0, 0))
		local vBot = em:AddVertex(Vector3.new(0, -1.0, 0))
		local vN = em:AddVertex(Vector3.new(0, 0, -0.55))
		local vS = em:AddVertex(Vector3.new(0, 0, 0.55))
		local vE = em:AddVertex(Vector3.new(0.55, 0, 0))
		local vW = em:AddVertex(Vector3.new(-0.55, 0, 0))
		em:AddTriangle(vTop, vN, vE)
		em:AddTriangle(vTop, vE, vS)
		em:AddTriangle(vTop, vS, vW)
		em:AddTriangle(vTop, vW, vN)
		em:AddTriangle(vBot, vE, vN)
		em:AddTriangle(vBot, vS, vE)
		em:AddTriangle(vBot, vW, vS)
		em:AddTriangle(vBot, vN, vW)
		local mp = (AssetService :: any):CreateMeshPartAsync(Content.fromObject(em))
		if mp and mp:IsA("BasePart") then
			mp.Name = name
			mp.Size = scale
			mp.CFrame = cf
			mp.Anchored = true
			mp.CanCollide = false
			mp.CastShadow = false
			mp.Material = Enum.Material.Metal
			mp.Color = safeCol(color, true)
			mp.Parent = parent
			return mp
		end
		return nil
	end)
	if ok then return created end
	return nil
end

function IslandLandmarksBuilder.buildHeroLandmark(ctx: WorldCtx, parent: Instance, isl: Islands.IslandDef, basePos: Vector3, dockDir: Vector3)
	local model = Instance.new("Model")
	model.Name = string.format("HeroLandmark_%02d_%s", isl.index, isl.id)
	model:SetAttribute("IslandIndex", isl.index)
	model:SetAttribute("IslandId", isl.id)

	local cf = CFrame.lookAt(basePos, basePos + dockDir)
	local accent = safeCol(isl.accentColor, false)
	local brass = Color3.fromRGB(192, 152, 62)
	local stone = Color3.fromRGB(108, 110, 118)
	local slate = Color3.fromRGB(58, 62, 72)
	local idx = isl.index
	ShorelineSwashBuilder.addFlaredPlinth(ctx, model, "HeroLandmark", cf, 36, 36, 6.2, Enum.Material.Cobblestone, stone)

	if idx == 1 then
		-- #1 North Docks: Harbor Crane Towers & Quay Signal Arch
		for _, s in ipairs({ -1, 1 }) do
			partNoShadow(ctx, model, "CraneTower_" .. tostring(s), Vector3.new(9, 92, 9), cf * CFrame.new(s * 18, 46, 0), slate, Enum.Material.Metal)
			partNoShadow(ctx, model, "CraneBoom_" .. tostring(s), Vector3.new(4, 4, 38), cf * CFrame.new(s * 18, 86, -16) * CFrame.Angles(math.rad(-18), 0, 0), brass, Enum.Material.Metal)
		end
		partNoShadow(ctx, model, "HarborSignalBridge", Vector3.new(42, 6, 8), cf * CFrame.new(0, 74, 0), Color3.fromRGB(112, 82, 54), Enum.Material.WoodPlanks)
	elseif idx == 2 then
		-- #2 Seagull Lighthouse: Banded Cylindrical Lighthouse Spire & Fresnel Crown
		local bands = {
			{ y = 20, h = 40, d = 24, col = Color3.fromRGB(204, 198, 186), mat = Enum.Material.Cobblestone },
			{ y = 55, h = 30, d = 20, col = Color3.fromRGB(168, 56, 52), mat = Enum.Material.Brick },
			{ y = 84, h = 28, d = 17, col = Color3.fromRGB(204, 198, 186), mat = Enum.Material.Cobblestone },
			{ y = 110, h = 24, d = 14, col = Color3.fromRGB(168, 56, 52), mat = Enum.Material.Brick },
		}
		for bIdx, b in ipairs(bands) do
			local seg = partNoShadow(ctx, model, "LighthouseBand_" .. tostring(bIdx), Vector3.new(b.h, b.d, b.d), cf * CFrame.new(0, b.y, 0) * CFrame.Angles(0, 0, math.rad(90)), b.col, b.mat)
			seg.Shape = Enum.PartType.Cylinder
		end
		local gallery = partNoShadow(ctx, model, "LighthouseGallery", Vector3.new(3.5, 22, 22), cf * CFrame.new(0, 123, 0) * CFrame.Angles(0, 0, math.rad(90)), brass, Enum.Material.Metal)
		gallery.Shape = Enum.PartType.Cylinder
		local glass = partNoShadow(ctx, model, "LighthouseGlass", Vector3.new(12, 11, 11), cf * CFrame.new(0, 130, 0), Color3.fromRGB(214, 196, 128), Enum.Material.Glass)
		glass.Transparency = 0.25
		local dome = partNoShadow(ctx, model, "LighthouseDome", Vector3.new(14, 12, 14), cf * CFrame.new(0, 138, 0), brass, Enum.Material.Metal)
		dome.Shape = Enum.PartType.Ball
	elseif idx == 3 then
		-- #3 Iron Foundry: Blast-Furnace Twin Stacks & Overhead Gantry Truss
		partNoShadow(ctx, model, "BlastFurnaceCore", Vector3.new(32, 48, 26), cf * CFrame.new(0, 24, 0), Color3.fromRGB(78, 52, 48), Enum.Material.Brick)
		for _, s in ipairs({ -1, 1 }) do
			local stack = partNoShadow(ctx, model, "BlastStack_" .. tostring(s), Vector3.new(120, 11, 11), cf * CFrame.new(s * 14, 80, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(58, 52, 54), Enum.Material.Metal)
			stack.Shape = Enum.PartType.Cylinder
			local collar = partNoShadow(ctx, model, "BlastCollar_" .. tostring(s), Vector3.new(5, 13.5, 13.5), cf * CFrame.new(s * 14, 132, 0) * CFrame.Angles(0, 0, math.rad(90)), accent, Enum.Material.Metal)
			collar.Shape = Enum.PartType.Cylinder
		end
		partNoShadow(ctx, model, "GantryBeam", Vector3.new(38, 5, 7), cf * CFrame.new(0, 96, 0), brass, Enum.Material.Metal)
	elseif idx == 4 then
		-- #4 Whisper Marsh: Giant Mossy Stone Arch
		for _, s in ipairs({ -1, 1 }) do
			partNoShadow(ctx, model, "MarshArchPillar_" .. tostring(s), Vector3.new(14, 86, 16), cf * CFrame.new(s * 28, 42, 0) * CFrame.Angles(0, 0, s * math.rad(10)), Color3.fromRGB(64, 78, 66), Enum.Material.Slate)
			ctx.makeWedge(
				model,
				"MarshArchHaunch_" .. tostring(s),
				Vector3.new(14, 18, 22),
				cf * CFrame.new(s * 15, 86, 0) * CFrame.Angles(0, if s < 0 then math.pi / 2 else -math.pi / 2, 0),
				Color3.fromRGB(64, 78, 66),
				Enum.Material.Slate,
				nil
			)
		end
		partNoShadow(ctx, model, "MarshArchCrown", Vector3.new(58, 12, 16), cf * CFrame.new(0, 94, 0), Color3.fromRGB(54, 92, 62), Enum.Material.LeafyGrass)
	elseif idx == 5 then
		-- #5 Compass Atoll: Giant Brushed-Brass Astrolabe Ring & Sandstone Plinth
		partNoShadow(ctx, model, "AstrolabePlinth", Vector3.new(26, 22, 26), cf * CFrame.new(0, 11, 0), Color3.fromRGB(194, 182, 148), Enum.Material.Marble)
		partNoShadow(ctx, model, "AstrolabeShaft", Vector3.new(10, 46, 10), cf * CFrame.new(0, 42, 0), brass, Enum.Material.Metal)
		for seg = 1, 12 do
			local ang = (seg / 12) * math.pi * 2
			local rRing = 34
			local p = cf * CFrame.new(math.cos(ang) * rRing, 86 + math.sin(ang) * rRing, 0) * CFrame.Angles(0, 0, ang)
			partNoShadow(ctx, model, "AstrolabeRing_" .. tostring(seg), Vector3.new(4.2, 19, 4.2), p, brass, Enum.Material.Metal)
		end
		tryEditableCrest(model, "AstrolabeCrest", cf * CFrame.new(0, 86, 0), Vector3.new(16, 24, 16), accent)
	elseif idx == 6 then
		-- #6 Wrecked Galley: Mast-Galley Wreck Silhouetted at 22 deg heel
		local wreckCF = cf * CFrame.new(0, 18, 0) * CFrame.Angles(math.rad(14), math.rad(18), math.rad(22))
		partNoShadow(ctx, model, "GalleyHullWreck", Vector3.new(22, 20, 68), wreckCF, Color3.fromRGB(98, 66, 44), Enum.Material.WoodPlanks)
		partNoShadow(ctx, model, "GalleyMainMast", Vector3.new(4.5, 96, 4.5), wreckCF * CFrame.new(0, 52, -4), Color3.fromRGB(78, 52, 34), Enum.Material.WoodPlanks)
		partNoShadow(ctx, model, "GalleyYardarm", Vector3.new(42, 3.2, 3.2), wreckCF * CFrame.new(0, 74, -4) * CFrame.Angles(0, 0, math.rad(-10)), Color3.fromRGB(78, 52, 34), Enum.Material.WoodPlanks)
		partNoShadow(ctx, model, "GalleySailBanner", Vector3.new(34, 24, 1.2), wreckCF * CFrame.new(0, 62, -6), Color3.fromRGB(196, 184, 162), Enum.Material.Fabric)
	elseif idx == 7 then
		-- #7 White Sand Dunes: Twin Sandstone Obelisks with Pyramidion Tips
		for _, s in ipairs({ -1, 1 }) do
			local h = if s < 0 then 128 else 98
			partNoShadow(ctx, model, "ObeliskBase_" .. tostring(s), Vector3.new(20, 14, 20), cf * CFrame.new(s * 20, 7, 0), Color3.fromRGB(186, 158, 112), Enum.Material.Sandstone)
			partNoShadow(ctx, model, "ObeliskShaft_" .. tostring(s), Vector3.new(12, h, 12), cf * CFrame.new(s * 20, 14 + h * 0.5, 0), Color3.fromRGB(204, 178, 132), Enum.Material.Sandstone)
			partNoShadow(ctx, model, "ObeliskCollar_" .. tostring(s), Vector3.new(13.5, 4, 13.5), cf * CFrame.new(s * 20, 14 + h, 0), brass, Enum.Material.Metal)
			ctx.makeWedge(model, "ObeliskTipA_" .. tostring(s), Vector3.new(12, 16, 6), cf * CFrame.new(s * 20, 24 + h, -3), brass, Enum.Material.Metal, "TarosBrushedBrass")
			ctx.makeWedge(model, "ObeliskTipB_" .. tostring(s), Vector3.new(12, 16, 6), cf * CFrame.new(s * 20, 24 + h, 3) * CFrame.Angles(0, math.pi, 0), brass, Enum.Material.Metal, "TarosBrushedBrass")
		end
	elseif idx == 8 then
		-- #8 Stonewall Fort: Crenellated Bastion Keep with Four Corner Turrets
		partNoShadow(ctx, model, "BastionKeep", Vector3.new(44, 78, 44), cf * CFrame.new(0, 39, 0), Color3.fromRGB(84, 90, 104), Enum.Material.Cobblestone)
		for _, sx in ipairs({ -1, 1 }) do
			for _, sz in ipairs({ -1, 1 }) do
				local tur = partNoShadow(
					ctx,
					model,
					"BastionTurret_" .. tostring(sx) .. "_" .. tostring(sz),
					Vector3.new(98, 14, 14),
					cf * CFrame.new(sx * 22, 49, sz * 22) * CFrame.Angles(0, 0, math.rad(90)),
					Color3.fromRGB(72, 78, 92),
					Enum.Material.Slate
				)
				tur.Shape = Enum.PartType.Cylinder
				partNoShadow(ctx, model, "TurretCrown_" .. tostring(sx) .. "_" .. tostring(sz), Vector3.new(16, 4.5, 16), cf * CFrame.new(sx * 22, 99, sz * 22), accent, Enum.Material.Metal)
			end
		end
	elseif idx == 9 then
		-- #9 Hanging Woods: Suspended Canopy Viaduct
		for _, s in ipairs({ -1, 1 }) do
			partNoShadow(ctx, model, "ViaductTreePier_" .. tostring(s), Vector3.new(14, 102, 14), cf * CFrame.new(s * 34, 51, 0), Color3.fromRGB(76, 52, 38), Enum.Material.WoodPlanks)
			local cap = partNoShadow(ctx, model, "ViaductCrown_" .. tostring(s), Vector3.new(34, 18, 34), cf * CFrame.new(s * 34, 104, 0), Color3.fromRGB(58, 96, 56), Enum.Material.LeafyGrass)
			cap.Shape = Enum.PartType.Ball
		end
		partNoShadow(ctx, model, "ViaductSpanDeck", Vector3.new(72, 4.5, 10), cf * CFrame.new(0, 74, 0), Color3.fromRGB(98, 68, 44), Enum.Material.WoodPlanks)
		for seg = -2, 2 do
			partNoShadow(ctx, model, "ViaductCable_" .. tostring(seg), Vector3.new(1.1, 24, 1.1), cf * CFrame.new(seg * 12, 86, 4.6), Color3.fromRGB(168, 56, 54), Enum.Material.Fabric)
		end
	elseif idx == 10 then
		-- #10 Puppet Stage Isle: Opera Amphitheater Proscenium Arch
		for _, s in ipairs({ -1, 1 }) do
			partNoShadow(ctx, model, "OperaPillar_" .. tostring(s), Vector3.new(14, 96, 16), cf * CFrame.new(s * 30, 48, 0), Color3.fromRGB(92, 44, 56), Enum.Material.Marble)
		end
		partNoShadow(ctx, model, "OperaProscenium", Vector3.new(78, 18, 18), cf * CFrame.new(0, 96, 0), Color3.fromRGB(196, 168, 108), Enum.Material.Metal)
		partNoShadow(ctx, model, "OperaCurtain", Vector3.new(48, 72, 2.5), cf * CFrame.new(0, 44, 4), Color3.fromRGB(132, 34, 48), Enum.Material.Fabric)
		for tier = 1, 3 do
			partNoShadow(ctx, model, "OperaTier_" .. tostring(tier), Vector3.new(54 + tier * 10, 6, 8), cf * CFrame.new(0, tier * 6 - 2, -16 - tier * 8), Color3.fromRGB(82, 74, 86), Enum.Material.Cobblestone)
		end
	elseif idx == 11 then
		-- #11 Stone Turtle Isle: Shell-Arch Dome Carapace
		local shell = partNoShadow(ctx, model, "TurtleShellDome", Vector3.new(68, 46, 84), cf * CFrame.new(0, 14, 0), Color3.fromRGB(72, 88, 78), Enum.Material.Slate)
		shell.Shape = Enum.PartType.Ball
		for r = 1, 4 do
			local z = -22 + (r - 1) * 14
			partNoShadow(ctx, model, "CarapaceRidge_" .. tostring(r), Vector3.new(44 - math.abs(r - 2.5) * 8, 8, 8), cf * CFrame.new(0, 38 - math.abs(r - 2.5) * 4, z), accent, Enum.Material.Metal)
		end
		partNoShadow(ctx, model, "TurtleMonolith", Vector3.new(8, 78, 8), cf * CFrame.new(0, 56, 0), Color3.fromRGB(74, 152, 186), Enum.Material.Glass)
	elseif idx == 12 then
		-- #12 Storm Cathedral: Storm-Chapel Belltower & Flying Buttresses
		partNoShadow(ctx, model, "CathedralNave", Vector3.new(28, 88, 28), cf * CFrame.new(0, 44, 0), Color3.fromRGB(48, 58, 78), Enum.Material.Basalt)
		for _, s in ipairs({ -1, 1 }) do
			ctx.makeWedge(
				model,
				"FlyingButtress_" .. tostring(s),
				Vector3.new(8, 52, 22),
				cf * CFrame.new(s * 24, 28, 0) * CFrame.Angles(0, if s < 0 then math.pi / 2 else -math.pi / 2, 0),
				Color3.fromRGB(62, 74, 96),
				Enum.Material.Slate,
				nil
			)
		end
		partNoShadow(ctx, model, "CathedralBelfry", Vector3.new(18, 32, 18), cf * CFrame.new(0, 104, 0), Color3.fromRGB(72, 84, 108), Enum.Material.Slate)
		partNoShadow(ctx, model, "LightningSpire", Vector3.new(4, 48, 4), cf * CFrame.new(0, 140, 0), brass, Enum.Material.Metal)
	elseif idx == 13 then
		-- #13 Ash Crater Isle: Jagged Basalt Caldera Ring
		for i = 1, 8 do
			local ang = ((i - 1) / 8) * math.pi * 2
			local h = 56 + (i % 3) * 22
			partNoShadow(
				ctx,
				model,
				"CalderaTooth_" .. tostring(i),
				Vector3.new(14, h, 14),
				cf * CFrame.new(math.cos(ang) * 28, h * 0.45, math.sin(ang) * 28) * CFrame.Angles(0, ang, math.rad(-14)),
				Color3.fromRGB(48, 36, 36),
				Enum.Material.Basalt
			)
		end
		local core = partNoShadow(ctx, model, "CalderaEmberCore", Vector3.new(22, 18, 22), cf * CFrame.new(0, 12, 0), Color3.fromRGB(192, 58, 44), Enum.Material.SmoothPlastic)
		core.Shape = Enum.PartType.Ball
	elseif idx == 14 then
		-- #14 Crystal Glacier: Fan of Tilted Ice-Prism Spires
		local spires = {
			{ x = 0, h = 132, w = 16, tilt = 4 },
			{ x = -18, h = 98, w = 13, tilt = -18 },
			{ x = 18, h = 104, w = 13, tilt = 16 },
			{ x = -32, h = 68, w = 10, tilt = -28 },
			{ x = 32, h = 72, w = 10, tilt = 26 },
		}
		for i, sp in ipairs(spires) do
			local prism = partNoShadow(
				ctx,
				model,
				"IcePrismSpire_" .. tostring(i),
				Vector3.new(sp.w, sp.h, sp.w),
				cf * CFrame.new(sp.x, sp.h * 0.42, 0) * CFrame.Angles(0, math.rad(i * 22), math.rad(sp.tilt)),
				Color3.fromRGB(154, 198, 214),
				Enum.Material.Ice
			)
			prism.Transparency = 0.22
		end
	elseif idx == 15 then
		-- #15 Red Moon Reef: Crimson Reef Gate & Carved Crescent Disc
		for _, s in ipairs({ -1, 1 }) do
			partNoShadow(ctx, model, "ReefGatePillar_" .. tostring(s), Vector3.new(12, 92, 14), cf * CFrame.new(s * 24, 46, 0), Color3.fromRGB(108, 40, 56), Enum.Material.Slate)
		end
		partNoShadow(ctx, model, "ReefGateBeam", Vector3.new(64, 10, 14), cf * CFrame.new(0, 94, 0), Color3.fromRGB(168, 44, 72), Enum.Material.Slate)
		local moon = partNoShadow(ctx, model, "CrimsonMoonDisc", Vector3.new(3.5, 42, 42), cf * CFrame.new(0, 118, 0) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(192, 46, 76), Enum.Material.SmoothPlastic)
		moon.Shape = Enum.PartType.Cylinder
	elseif idx == 16 then
		-- #16 Skyfall Trench: Multi-Arch Stone Aqueduct & Glass Cascade
		for _, s in ipairs({ -1, 0, 1 }) do
			partNoShadow(ctx, model, "AqueductPier_" .. tostring(s), Vector3.new(10, 108, 14), cf * CFrame.new(s * 24, 54, 0), Color3.fromRGB(64, 58, 92), Enum.Material.Slate)
		end
		partNoShadow(ctx, model, "AqueductChannel", Vector3.new(72, 12, 16), cf * CFrame.new(0, 110, 0), Color3.fromRGB(78, 72, 112), Enum.Material.Cobblestone)
		local fall = partNoShadow(ctx, model, "SkyfallCascade", Vector3.new(16, 108, 3.2), cf * CFrame.new(0, 54, -9), Color3.fromRGB(48, 186, 174), Enum.Material.Glass)
		fall.Transparency = 0.34
		fall.CanCollide = false
	elseif idx == 17 then
		-- #17 Iron Lock Prison: Octagonal Panopticon Tower with Riveted Bands
		local tower = partNoShadow(ctx, model, "PrisonTowerCore", Vector3.new(136, 30, 30), cf * CFrame.new(0, 68, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(44, 48, 56), Enum.Material.Metal)
		tower.Shape = Enum.PartType.Cylinder
		for b = 1, 4 do
			local band = partNoShadow(ctx, model, "PrisonBand_" .. tostring(b), Vector3.new(4, 34, 34), cf * CFrame.new(0, 26 + b * 24, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(112, 118, 128), Enum.Material.Metal)
			band.Shape = Enum.PartType.Cylinder
		end
		partNoShadow(ctx, model, "PrisonCapDome", Vector3.new(28, 16, 28), cf * CFrame.new(0, 140, 0), accent, Enum.Material.Metal)
	elseif idx == 18 then
		-- #18 Sky Pagodas: 4-Tier Stepped Jade Pagoda
		local tiers = {
			{ y = 16, w = 36, h = 28 },
			{ y = 46, w = 29, h = 24 },
			{ y = 72, w = 22, h = 22 },
			{ y = 96, w = 16, h = 20 },
		}
		for tIdx, t in ipairs(tiers) do
			partNoShadow(ctx, model, "PagodaWalls_" .. tostring(tIdx), Vector3.new(t.w, t.h, t.w), cf * CFrame.new(0, t.y, 0), Color3.fromRGB(154, 48, 42), Enum.Material.WoodPlanks)
			partNoShadow(ctx, model, "PagodaEave_" .. tostring(tIdx), Vector3.new(t.w + 14, 4.5, t.w + 14), cf * CFrame.new(0, t.y + t.h * 0.5 + 2, 0), Color3.fromRGB(54, 134, 98), Enum.Material.Slate)
		end
		partNoShadow(ctx, model, "PagodaSpire", Vector3.new(3.6, 36, 3.6), cf * CFrame.new(0, 128, 0), brass, Enum.Material.Metal)
	elseif idx == 19 then
		-- #19 Glow Trench Isle: Biolume Lantern Arch
		for _, s in ipairs({ -1, 1 }) do
			partNoShadow(ctx, model, "LanternArchPillar_" .. tostring(s), Vector3.new(10, 96, 10), cf * CFrame.new(s * 28, 48, 0) * CFrame.Angles(0, 0, s * math.rad(14)), Color3.fromRGB(40, 32, 58), Enum.Material.Basalt)
			local lantern = partNoShadow(ctx, model, "BiolumeLantern_" .. tostring(s), Vector3.new(10, 14, 10), cf * CFrame.new(s * 18, 66, -4), Color3.fromRGB(168, 128, 212), Enum.Material.Glass)
			lantern.Transparency = 0.22
		end
		partNoShadow(ctx, model, "LanternArchSpan", Vector3.new(44, 9, 10), cf * CFrame.new(0, 94, 0), Color3.fromRGB(52, 42, 74), Enum.Material.Basalt)
	elseif idx == 20 then
		-- #20 Starlight Throne: 7-Prong Celestial Marble & Brass Crown
		local dais = partNoShadow(ctx, model, "ThroneCrownDais", Vector3.new(16, 64, 64), cf * CFrame.new(0, 8, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(204, 198, 210), Enum.Material.Marble)
		dais.Shape = Enum.PartType.Cylinder
		for i = 1, 7 do
			local ang = ((i - 1) / 7) * math.pi * 2
			local h = if i == 1 then 148 else 96 + (i % 2) * 28
			partNoShadow(
				ctx,
				model,
				"CrownProng_" .. tostring(i),
				Vector3.new(7, h, 7),
				cf * CFrame.new(math.cos(ang) * 26, 16 + h * 0.5, math.sin(ang) * 26) * CFrame.Angles(0, ang, math.rad(-8)),
				Color3.fromRGB(204, 198, 210),
				Enum.Material.Marble
			)
			partNoShadow(ctx, model, "CrownTip_" .. tostring(i), Vector3.new(8.5, 8.5, 8.5), cf * CFrame.new(math.cos(ang) * 22, 18 + h, math.sin(ang) * 22), brass, Enum.Material.Metal)
		end
		tryEditableCrest(model, "StarlightCrownCrest", cf * CFrame.new(0, 128, 0), Vector3.new(22, 34, 22), accent)
	end

	CollectionService:AddTag(model, "IslandHeroLandmark")
	pcall(function() (model :: any).LevelOfDetail = Enum.ModelLevelOfDetail.SLIM end)
	model:SetAttribute("LodPolicy", "SLIM_HERO")
	model.Parent = parent
	return model
end

return IslandLandmarksBuilder
