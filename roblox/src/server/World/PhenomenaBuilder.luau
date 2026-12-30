--!strict
-- Vaulted Timed Phenomena Builder (#21-#26) inside ServerStorage.VaultedPhenomena:
--   * #21 floating_market       (gilded floating bazaar pavilions)
--   * #22 sunken_graveyard      (tilted ghost-ship hull ribs & crypt arch)
--   * #23 boiling_salt_flats    (salt crust disc & steam mirage pillars)
--   * #24 sunken_sea_ribs       (curved pale ribcage arches & crimson orbs)
--   * #25 northern_ice_ribbon   (ascending corkscrew prismatic ice highway)
--   * #26 grand_clock_isle      (1,085-stud rising golden clocktower, matte RGB <= 217)

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Islands = require(Shared:WaitForChild("Islands"))
local PbrPalette = require(Shared:WaitForChild("PbrPalette"))
local QuestGiverAtlas = require(Shared:WaitForChild("QuestGiverAtlas"))
local NpcRigBuilder = require(script.Parent.Parent:WaitForChild("NpcRigBuilder"))
local ShorelineSwashBuilder = require(script.Parent:WaitForChild("ShorelineSwashBuilder"))

export type WorldCtx = {
	makePart: (parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material) -> Part,
	addPrompt: (parent: BasePart, actionText: string, objectText: string, stationKey: string, extra: { [string]: any }?) -> (),
	addMarketStall: (parent: Instance, name: string, cf: CFrame, awningColor: Color3) -> (),
	sculptOrganicLobe: (parent: Instance, center: Vector3, baseRadius: number, seed: number, topColor: Color3, shoreColor: Color3, topMat: Enum.Material) -> (),
}

local PhenomenaBuilder = {}

local function buildFloatingMarket(ctx: WorldCtx, model: Model, ph: Islands.PhenomenonDef)
	local c = ph.center
	for i = 1, 4 do
		local ang = ((i - 1) / 4) * math.pi * 2 + math.rad(45)
		local stallPos = c + Vector3.new(math.cos(ang) * 28, 2.5, math.sin(ang) * 28)
		ctx.addMarketStall(model, "MarketBazaarStall_" .. tostring(i), CFrame.lookAt(stallPos, c + Vector3.new(0, 2.5, 0)), ph.accentColor)
		local mast = ctx.makePart(model, "MarketLanternMast_" .. tostring(i), Vector3.new(1.1, 22, 1.1), CFrame.new(stallPos + Vector3.new(0, 11, 0)), Color3.fromRGB(92, 64, 42), Enum.Material.WoodPlanks)
		mast.CastShadow = false
		local lantern = ctx.makePart(model, "MarketPaperLantern_" .. tostring(i), Vector3.new(3.2, 3.8, 3.2), CFrame.new(stallPos + Vector3.new(0, 22, 0)), Color3.fromRGB(212, 178, 72), Enum.Material.SmoothPlastic)
		lantern.CastShadow = false
	end
	local dais = ctx.makePart(model, "AuctionDais", Vector3.new(2.2, 22, 22), CFrame.new(c + Vector3.new(0, 2.0, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(168, 134, 58), Enum.Material.Marble)
	dais.Shape = Enum.PartType.Cylinder
	PbrPalette.applySurface(dais, "TarosMarbleTemple", Color3.fromRGB(196, 186, 162))
end

local function buildSunkenGraveyard(ctx: WorldCtx, model: Model, ph: Islands.PhenomenonDef)
	local c = ph.center
	for i = 1, 6 do
		local ang = ((i - 1) / 6) * math.pi * 2
		local ribPos = c + Vector3.new(math.cos(ang) * 42, 14, math.sin(ang) * 42)
		local rib = ctx.makePart(model, "GhostHullRib_" .. tostring(i), Vector3.new(3.4, 34, 4.8), CFrame.lookAt(ribPos, c + Vector3.new(0, 14, 0)) * CFrame.Angles(math.rad(-22), 0, 0), Color3.fromRGB(72, 68, 62), Enum.Material.WoodPlanks)
		rib.CastShadow = false
	end
	for _, side in ipairs({ -1, 1 }) do
		ctx.makePart(model, "CryptArchPillar_" .. tostring(side), Vector3.new(4.2, 22, 4.2), CFrame.new(c + Vector3.new(side * 12, 12, -24)), Color3.fromRGB(74, 82, 86), Enum.Material.Slate)
	end
	ctx.makePart(model, "CryptArchLintel", Vector3.new(30, 4.2, 4.8), CFrame.new(c + Vector3.new(0, 23, -24)), Color3.fromRGB(74, 82, 86), Enum.Material.Slate)
end

local function buildBoilingSaltFlats(ctx: WorldCtx, model: Model, ph: Islands.PhenomenonDef)
	local saltCrust =
		ctx.makePart(model, "SaltCrustFloor", Vector3.new(2.2, ph.radius * 1.45, ph.radius * 1.45), CFrame.new(ph.center + Vector3.new(0, 1.8, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(217, 212, 202), Enum.Material.Limestone)
	saltCrust.Shape = Enum.PartType.Cylinder
	for v = 1, 5 do
		local ang = (v / 5) * math.pi * 2 + 0.25
		local dist = ph.radius * (0.28 + (v % 2) * 0.18)
		local ventPos = ph.center + Vector3.new(math.cos(ang) * dist, 2.5, math.sin(ang) * dist)
		ctx.makePart(model, "SteamVentBase_" .. tostring(v), Vector3.new(7, 2.6, 7), CFrame.new(ventPos), Color3.fromRGB(214, 156, 86), Enum.Material.SmoothPlastic)
		local pillar = ctx.makePart(model, "SteamMiragePillar_" .. tostring(v), Vector3.new(5.5, 58 + (v % 3) * 16, 5.5), CFrame.new(ventPos + Vector3.new(0, 32, 0)), Color3.fromRGB(204, 212, 217), Enum.Material.Ice)
		pillar.Transparency = 0.58
		pillar.CanCollide = false
		pillar.CastShadow = false
	end
end

local function buildSunkenSeaRibs(ctx: WorldCtx, model: Model, ph: Islands.PhenomenonDef)
	for rIdx = 1, 5 do
		local zOff = (rIdx - 3) * 26
		local archH = 56 - math.abs(rIdx - 3) * 8
		local spanX = 36 - math.abs(rIdx - 3) * 4
		for _, side in ipairs({ -1, 1 }) do
			local ribPos = ph.center + Vector3.new(side * spanX, archH * 0.5, zOff)
			local rib = ctx.makePart(
				model,
				"LeviathanRib_" .. tostring(rIdx) .. "_" .. tostring(side),
				Vector3.new(5.5, archH, 6.5),
				CFrame.new(ribPos) * CFrame.Angles(0, 0, side * math.rad(28)),
				Color3.fromRGB(204, 194, 178),
				Enum.Material.Limestone
			)
			rib.CastShadow = false
		end
		local orb =
			ctx.makePart(model, "BloodOrb_" .. tostring(rIdx), Vector3.new(7.5, 7.5, 7.5), CFrame.new(ph.center + Vector3.new((rIdx % 2 - 0.5) * 16, 22 + (rIdx % 3) * 8, zOff)), Color3.fromRGB(186, 48, 72), Enum.Material.SmoothPlastic)
		orb.Shape = Enum.PartType.Ball
		orb.Transparency = 0.15
		orb.CanCollide = false
		orb.CastShadow = false
	end
end

local function buildNorthernIceRibbon(ctx: WorldCtx, model: Model, ph: Islands.PhenomenonDef)
	local ribbonColors = {
		Color3.fromRGB(84, 217, 192),
		Color3.fromRGB(108, 178, 217),
		Color3.fromRGB(168, 128, 217),
	}
	local segments = 14
	local prevPos: Vector3? = nil
	for sIdx = 1, segments do
		local frac = (sIdx - 1) / (segments - 1)
		local ang = frac * math.pi * 2.4
		local rad = ph.radius * 0.56 * (1 - frac * 0.35)
		local curPos = ph.center + Vector3.new(math.cos(ang) * rad, 6 + frac * 110, math.sin(ang) * rad)
		if prevPos then
			local mid = (prevPos + curPos) * 0.5
			local len = (curPos - prevPos).Magnitude
			local seg = ctx.makePart(model, "AuroraIceRibbon_" .. tostring(sIdx), Vector3.new(12, 1.4, len + 2.5), CFrame.lookAt(mid, curPos), ribbonColors[((sIdx - 1) % #ribbonColors) + 1], Enum.Material.Ice)
			seg.Transparency = 0.22
			seg.CastShadow = false
		end
		prevPos = curPos
	end
end

local function buildGrandClockTower(ctx: WorldCtx, model: Model, ph: Islands.PhenomenonDef)
	local c = ph.center
	local goldDark = Color3.fromRGB(168, 128, 36)
	local goldBright = Color3.fromRGB(217, 180, 62)
	local bronze = Color3.fromRGB(112, 82, 34)
	local dialGlow = Color3.fromRGB(217, 204, 148)

	ctx.makePart(model, "ClockPlinthLower", Vector3.new(112, 28, 112), CFrame.new(c + Vector3.new(0, 14, 0)), bronze, Enum.Material.Cobblestone)
	ctx.makePart(model, "ClockPlinthUpper", Vector3.new(90, 32, 90), CFrame.new(c + Vector3.new(0, 44, 0)), goldDark, Enum.Material.Metal)
	ctx.makePart(model, "ClockShaftLower", Vector3.new(72, 260, 72), CFrame.new(c + Vector3.new(0, 190, 0)), goldBright, Enum.Material.Metal)

	local band1 = ctx.makePart(model, "ClockBand1", Vector3.new(84, 14, 84), CFrame.new(c + Vector3.new(0, 320, 0)), bronze, Enum.Material.Metal)
	band1.CastShadow = false
	local shaftMid = ctx.makePart(model, "ClockShaftMid", Vector3.new(60, 300, 60), CFrame.new(c + Vector3.new(0, 470, 0)), goldDark, Enum.Material.Metal)
	shaftMid.CastShadow = false

	for _, sx in ipairs({ -1, 1 }) do
		for _, sz in ipairs({ -1, 1 }) do
			local buttress = ctx.makePart(model, "ClockButtress", Vector3.new(14, 520, 14), CFrame.new(c + Vector3.new(sx * 36, 300, sz * 36)), bronze, Enum.Material.Metal)
			buttress.CastShadow = false
		end
	end

	local housing = ctx.makePart(model, "ClockDialHousing", Vector3.new(82, 110, 82), CFrame.new(c + Vector3.new(0, 675, 0)), goldBright, Enum.Material.Metal)
	PbrPalette.applySurface(housing, "TarosBrushedBrass", goldBright)
	CollectionService:AddTag(housing, "PbrHeroMetal")
	housing.CastShadow = false

	local faceDirs = {
		CFrame.new(0, 675, -42),
		CFrame.new(0, 675, 42) * CFrame.Angles(0, math.pi, 0),
		CFrame.new(42, 675, 0) * CFrame.Angles(0, -math.pi / 2, 0),
		CFrame.new(-42, 675, 0) * CFrame.Angles(0, math.pi / 2, 0),
	}
	for fIdx, relCF in ipairs(faceDirs) do
		local faceBaseCF = CFrame.new(c) * relCF
		local dial = ctx.makePart(model, "ClockDial_" .. tostring(fIdx), Vector3.new(54, 54, 2.2), faceBaseCF, dialGlow, Enum.Material.SmoothPlastic)
		dial.Reflectance = 0.14
		dial.CanCollide = false
		dial.CastShadow = false
		local hourHand = ctx.makePart(model, "ClockHourHand_" .. tostring(fIdx), Vector3.new(3.5, 22, 1.4), faceBaseCF * CFrame.new(0, 7, -1.6) * CFrame.Angles(0, 0, math.rad(-25)), Color3.fromRGB(28, 22, 18), Enum.Material.Metal)
		hourHand.CanCollide = false
		hourHand.CastShadow = false
		local minHand = ctx.makePart(model, "ClockMinHand_" .. tostring(fIdx), Vector3.new(2.2, 30, 1.4), faceBaseCF * CFrame.new(6, 8, -1.8) * CFrame.Angles(0, 0, math.rad(35)), Color3.fromRGB(28, 22, 18), Enum.Material.Metal)
		minHand.CanCollide = false
		minHand.CastShadow = false
	end

	local belfry = ctx.makePart(model, "ClockBelfry", Vector3.new(52, 120, 52), CFrame.new(c + Vector3.new(0, 790, 0)), bronze, Enum.Material.Metal)
	belfry.CastShadow = false
	local spireBase = ctx.makePart(model, "ClockSpireTier", Vector3.new(34, 110, 34), CFrame.new(c + Vector3.new(0, 905, 0)), goldBright, Enum.Material.Metal)
	spireBase.CastShadow = false
	local needle = ctx.makePart(model, "ClockNeedlePinnacle", Vector3.new(12, 120, 12), CFrame.new(c + Vector3.new(0, 1020, 0)), goldBright, Enum.Material.Metal)
	needle.CanCollide = false
	needle.CastShadow = false
	local crownOrb = ctx.makePart(model, "ClockChronosOrb", Vector3.new(22, 22, 22), CFrame.new(c + Vector3.new(0, 1085, 0)), PbrPalette.clampAlbedo(dialGlow, false), Enum.Material.SmoothPlastic)
	crownOrb.Shape = Enum.PartType.Ball
	crownOrb.Reflectance = 0.12
	crownOrb.CanCollide = false
	crownOrb.CastShadow = false
end

function PhenomenaBuilder.buildVaultedPhenomena(ctx: WorldCtx)
	local vault = ServerStorage:FindFirstChild("VaultedPhenomena") :: Folder?
	if vault then vault:Destroy() end
	vault = Instance.new("Folder")
	vault.Name = "VaultedPhenomena"
	vault.Parent = ServerStorage

	for _, ph in ipairs(Islands.PHENOMENA) do
		local model = Instance.new("Model")
		model.Name = "Phenomenon_" .. ph.id
		ctx.sculptOrganicLobe(model, ph.center, ph.radius, ph.index * 17, Color3.fromRGB(58, 52, 72), Color3.fromRGB(42, 38, 52), Enum.Material.Basalt)
		ShorelineSwashBuilder.addFlaredPlinth(ctx, model, ph.id, CFrame.new(ph.center), 28, 28, 5.2, Enum.Material.Basalt, Color3.fromRGB(62, 58, 72))
		ShorelineSwashBuilder.buildCoastalSwashCollar(ctx, model, ph.center, ph.radius, Color3.fromRGB(72, 68, 82), ph.index * 17)
		ShorelineSwashBuilder.applyHeroSlimLod(model)

		if ph.index == 21 then
			buildFloatingMarket(ctx, model, ph :: any)
		elseif ph.index == 22 then
			buildSunkenGraveyard(ctx, model, ph :: any)
		elseif ph.index == 23 then
			buildBoilingSaltFlats(ctx, model, ph :: any)
		elseif ph.index == 24 then
			buildSunkenSeaRibs(ctx, model, ph :: any)
		elseif ph.index == 25 then
			buildNorthernIceRibbon(ctx, model, ph :: any)
		elseif ph.index == 26 then
			buildGrandClockTower(ctx, model, ph :: any)
		end

		local stationKey = if ph.index == 22 then "PathwayEraser" elseif ph.index == 24 then "FruitEraser" elseif ph.index == 21 then "BlackMarket" else "PhenomenonVault"

		local npc = NpcRigBuilder.buildRig({
			name = ph.specialNpc or ph.name,
			title = "TIMED PHENOMENON [E]",
			position = ph.center + Vector3.new(0, 3, 0),
			scale = 1.25,
			skinColor = Color3.fromRGB(206, 198, 214),
			torsoColor = Color3.fromRGB(34, 24, 48),
			limbColor = Color3.fromRGB(24, 18, 36),
			accentColor = ph.accentColor,
			eyeColor = ph.accentColor,
			hasCrown = true,
			anchored = true,
		})
		npc.Parent = model
		if npc.PrimaryPart then ctx.addPrompt(npc.PrimaryPart, "Interact", ph.specialNpc or ph.name, stationKey, { phenomenonId = ph.id }) end

		local phAtlas = QuestGiverAtlas.getByFirstSeaIndex(ph.index)
		if phAtlas then
			local wNpc = NpcRigBuilder.buildRig({
				name = phAtlas.NPCDisplayName,
				title = phAtlas.NPCRoleTitle .. " [E]",
				position = ph.center + Vector3.new(12, 3, 6),
				scale = 1.05,
				skinColor = Color3.fromRGB(214, 192, 168),
				torsoColor = Color3.fromRGB(42, 48, 68),
				limbColor = Color3.fromRGB(32, 36, 52),
				accentColor = ph.accentColor,
				eyeColor = ph.accentColor,
				anchored = true,
			})
			wNpc.Parent = model
			if wNpc.PrimaryPart then ctx.addPrompt(wNpc.PrimaryPart, "Accept Quest", phAtlas.IslandDisplayName .. " Quests", "QuestGiver", {
				islandIndex = ph.index,
				islandId = phAtlas.IslandId,
			}) end
		end

		model.Parent = vault
	end
end

return PhenomenaBuilder
