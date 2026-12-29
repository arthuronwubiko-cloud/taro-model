--!strict
-- Shoreline Swash, Flared Building Plinths, Cliff-Base Scree Aprons & Weathering Decals.
-- Implements 3-zone coastal collar:
--   * Wet Zone   (Y <= +1.4):        -28% albedo, Roughness = 0.36
--   * Moist Zone (+1.4 < Y <= +2.8): -14% albedo, Roughness = 0.52 + driftwood wrack
--   * Dry Zone   (Y > +2.8):          full matte, Roughness = 0.78
-- Zero Neon, all RGB <= 217, strictly non-destructive matte PBR.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local PbrPalette = require(Shared:WaitForChild("PbrPalette"))

export type WorldCtx = {
	makePart: (parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material) -> Part,
}

export type CoastalZoneDef = {
	id: string,
	maxY: number,
	albedoMult: number,
	roughness: number,
}

local ShorelineSwashBuilder = {}

ShorelineSwashBuilder.WET_MAX_Y = 1.4
ShorelineSwashBuilder.MOIST_MAX_Y = 2.8
ShorelineSwashBuilder.WET_ALBEDO_MULT = 0.72 -- -28% albedo
ShorelineSwashBuilder.MOIST_ALBEDO_MULT = 0.86 -- -14% albedo
ShorelineSwashBuilder.WET_ROUGHNESS = 0.36
ShorelineSwashBuilder.MOIST_ROUGHNESS = 0.52
ShorelineSwashBuilder.DRY_ROUGHNESS = 0.78

ShorelineSwashBuilder.ZONES = {
	{ id = "Wet", maxY = 1.4, albedoMult = 0.72, roughness = 0.36 },
	{ id = "Moist", maxY = 2.8, albedoMult = 0.86, roughness = 0.52 },
	{ id = "Dry", maxY = math.huge, albedoMult = 1.0, roughness = 0.78 },
} :: { CoastalZoneDef }

local function darkenColor(col: Color3, mult: number): Color3
	local clamped = PbrPalette.clampAlbedo(col, false)
	local m = math.clamp(mult, 0.1, 1.0)
	return PbrPalette.clampAlbedo(Color3.new(clamped.R * m, clamped.G * m, clamped.B * m), false)
end

function ShorelineSwashBuilder.classifyHeightZone(y: number): CoastalZoneDef
	if y <= ShorelineSwashBuilder.WET_MAX_Y then
		return ShorelineSwashBuilder.ZONES[1]
	elseif y <= ShorelineSwashBuilder.MOIST_MAX_Y then
		return ShorelineSwashBuilder.ZONES[2]
	else
		return ShorelineSwashBuilder.ZONES[3]
	end
end

-- 4-8 stud flared stepped building foundation plinth so walls seat flush into sloped ground
function ShorelineSwashBuilder.addFlaredPlinth(ctx: WorldCtx, parent: Instance, name: string, cf: CFrame, width: number, depth: number, height: number?, material: Enum.Material?, baseColor: Color3?): Part
	local h = math.clamp(height or 5.2, 4.0, 8.0)
	local mat = material or Enum.Material.Cobblestone
	local col = PbrPalette.clampAlbedo(baseColor or Color3.fromRGB(88, 90, 98), false)

	local upper = ctx.makePart(parent, name .. "_PlinthUpper", Vector3.new(width + 1.8, h * 0.48, depth + 1.8), cf * CFrame.new(0, h * 0.24, 0), col, mat)
	local lower = ctx.makePart(parent, name .. "_PlinthLower", Vector3.new(width + 4.2, h * 0.62, depth + 4.2), cf * CFrame.new(0, -h * 0.18, 0), darkenColor(col, ShorelineSwashBuilder.MOIST_ALBEDO_MULT), Enum.Material.Slate)
	lower:SetAttribute("CoastalRoughness", ShorelineSwashBuilder.MOIST_ROUGHNESS)
	lower:SetAttribute("IsFoundationPlinth", true)
	upper:SetAttribute("CoastalRoughness", ShorelineSwashBuilder.DRY_ROUGHNESS)
	upper:SetAttribute("IsFoundationPlinth", true)
	lower.CastShadow = false
	CollectionService:AddTag(lower, "FoundationPlinth")
	return upper
end

-- 2-tier cliff-base boulder & scree apron anchoring escarpments into flat ground
function ShorelineSwashBuilder.addCliffScreeApron(ctx: WorldCtx, parent: Instance, center: Vector3, radius: number, seed: number, rockColor: Color3, mat: Enum.Material?)
	local safeRock = PbrPalette.clampAlbedo(rockColor, false)
	local screeMat = mat or Enum.Material.Slate
	local tier1Count = 10
	local tier2Count = 14

	-- Tier 1: heavy grounded talus skirt boulders
	for i = 1, tier1Count do
		local ang = ((i - 1) / tier1Count) * math.pi * 2 + (seed * 0.17)
		local wobble = 0.88 + ((i * 31 + seed) % 7) * 0.035
		local dist = radius * wobble
		local sx = 6.5 + (i % 3) * 2.4
		local sy = 3.2 + (i % 2) * 1.4
		local sz = 5.2 + ((i + 1) % 3) * 2.0
		local pos = center + Vector3.new(math.cos(ang) * dist, sy * 0.35, math.sin(ang) * dist)
		local b = ctx.makePart(parent, "CliffTalus_" .. tostring(i), Vector3.new(sx, sy, sz), CFrame.new(pos) * CFrame.Angles(math.rad((i % 3) * 7), ang, math.rad(-8 + (i % 4) * 5)), darkenColor(safeRock, 0.86), screeMat)
		b.CastShadow = false
		b.CanQuery = false
		b:SetAttribute("ScreeTier", 1)
	end

	-- Tier 2: outer angular scree scatter apron
	for i = 1, tier2Count do
		local ang = ((i - 1) / tier2Count) * math.pi * 2 + (seed * 0.37) + 0.19
		local dist = radius * (1.02 + ((i * 19 + seed) % 5) * 0.045)
		local s = 2.0 + (i % 4) * 0.85
		local pos = center + Vector3.new(math.cos(ang) * dist, s * 0.25, math.sin(ang) * dist)
		local chip = ctx.makePart(parent, "CliffScree_" .. tostring(i), Vector3.new(s * 1.35, s * 0.65, s), CFrame.new(pos) * CFrame.Angles(math.rad(10), ang * 1.3, math.rad(-12 + (i % 5) * 6)), darkenColor(safeRock, 0.78), screeMat)
		chip.CanCollide = false
		chip.CanTouch = false
		chip.CanQuery = false
		chip.CastShadow = false
		chip:SetAttribute("ScreeTier", 2)
	end
end

-- Matte weathering overlay strip on base of walls/plinths (no Neon, zero high-RGB washout)
function ShorelineSwashBuilder.addWeatheringDecal(parent: BasePart, face: Enum.NormalId?, transparency: number?, tintColor: Color3?)
	local decal = Instance.new("Decal")
	decal.Name = "MatteWeatheringDecal"
	decal.Face = face or Enum.NormalId.Front
	decal.Transparency = math.clamp(transparency or 0.62, 0.35, 0.90)
	decal.Color3 = PbrPalette.clampAlbedo(tintColor or Color3.fromRGB(64, 66, 58), false)
	decal.Parent = parent
end

-- 3-Zone Coastal Swash Collar + Driftwood Wrack + Foam Ring Loop Anchors
function ShorelineSwashBuilder.buildCoastalSwashCollar(ctx: WorldCtx, parent: Instance, center: Vector3, radius: number, shoreColor: Color3, seed: number): Model
	local collar = Instance.new("Model")
	collar.Name = "CoastalSwashCollar"
	collar:SetAttribute("WetMaxY", ShorelineSwashBuilder.WET_MAX_Y)
	collar:SetAttribute("MoistMaxY", ShorelineSwashBuilder.MOIST_MAX_Y)

	local safeShore = PbrPalette.clampAlbedo(shoreColor, false)
	local wetCol = darkenColor(safeShore, ShorelineSwashBuilder.WET_ALBEDO_MULT)
	local moistCol = darkenColor(safeShore, ShorelineSwashBuilder.MOIST_ALBEDO_MULT)
	local dryCol = safeShore

	-- Cap cylinder diameter at Roblox 2048-stud max part size
	local wetDiam = math.min(2048, radius * 2.08)
	local moistDiam = math.min(2048, radius * 1.98)
	local dryDiam = math.min(2048, radius * 1.88)

	local wetBand = ctx.makePart(collar, "CoastalWetBand", Vector3.new(1.1, wetDiam, wetDiam), CFrame.new(center.X, 0.55, center.Z) * CFrame.Angles(0, 0, math.rad(90)), wetCol, Enum.Material.Slate)
	wetBand.Shape = Enum.PartType.Cylinder
	wetBand.CanCollide = false
	wetBand.CanTouch = false
	wetBand.CanQuery = false
	wetBand.CastShadow = false
	wetBand.Reflectance = 0.08
	wetBand:SetAttribute("CoastalZone", "Wet")
	wetBand:SetAttribute("CoastalRoughness", ShorelineSwashBuilder.WET_ROUGHNESS)

	local moistBand = ctx.makePart(collar, "CoastalMoistBand", Vector3.new(1.2, moistDiam, moistDiam), CFrame.new(center.X, 1.85, center.Z) * CFrame.Angles(0, 0, math.rad(90)), moistCol, Enum.Material.Sand)
	moistBand.Shape = Enum.PartType.Cylinder
	moistBand.CanCollide = false
	moistBand.CanTouch = false
	moistBand.CanQuery = false
	moistBand.CastShadow = false
	moistBand.Reflectance = 0.04
	moistBand:SetAttribute("CoastalZone", "Moist")
	moistBand:SetAttribute("CoastalRoughness", ShorelineSwashBuilder.MOIST_ROUGHNESS)

	local dryTrim = ctx.makePart(collar, "CoastalDryTrim", Vector3.new(0.8, dryDiam, dryDiam), CFrame.new(center.X, 3.05, center.Z) * CFrame.Angles(0, 0, math.rad(90)), dryCol, Enum.Material.Sand)
	dryTrim.Shape = Enum.PartType.Cylinder
	dryTrim.CanCollide = false
	dryTrim.CanTouch = false
	dryTrim.CanQuery = false
	dryTrim.CastShadow = false
	dryTrim:SetAttribute("CoastalZone", "Dry")
	dryTrim:SetAttribute("CoastalRoughness", ShorelineSwashBuilder.DRY_ROUGHNESS)

	-- Driftwood wrack line resting cleanly in the Moist Swash Zone (+1.4 < Y <= +2.8)
	local wrackCount = 12
	local driftCol = PbrPalette.clampAlbedo(Color3.fromRGB(92, 72, 52), false)
	for i = 1, wrackCount do
		local ang = ((i - 1) / wrackCount) * math.pi * 2 + (seed * 0.29)
		local rWrack = math.min(980, radius * 0.96)
		local wx = center.X + math.cos(ang) * rWrack
		local wz = center.Z + math.sin(ang) * rWrack
		local logLen = 5.5 + (i % 4) * 2.1
		local log = ctx.makePart(collar, "DriftwoodWrack_" .. tostring(i), Vector3.new(0.85, 0.72, logLen), CFrame.new(wx, 2.05, wz) * CFrame.Angles(0, ang + 0.4, math.rad(-4 + (i % 3) * 4)), driftCol, Enum.Material.WoodPlanks)
		log.CanCollide = false
		log.CanTouch = false
		log.CanQuery = false
		log.CastShadow = false
		log:SetAttribute("CoastalZone", "Moist")
	end

	-- Tag shoreline foam ring anchor marker for ClientIslandDressingController Beam ribbon
	local foamNode = ctx.makePart(collar, "ShorelineFoamAnchor", Vector3.new(1, 1, 1), CFrame.new(center.X, 0.15, center.Z), Color3.fromRGB(194, 202, 208), Enum.Material.SmoothPlastic)
	foamNode.Transparency = 1
	foamNode.CanCollide = false
	foamNode.CanTouch = false
	foamNode.CanQuery = false
	foamNode.CastShadow = false
	foamNode:SetAttribute("FoamRadius", math.min(1020, radius * 1.03))
	foamNode:SetAttribute("FoamSeed", seed)
	foamNode:SetAttribute("FoamY", 0.15)
	CollectionService:AddTag(foamNode, "ShorelineFoamRing")

	collar.PrimaryPart = foamNode
	collar.Parent = parent
	return collar
end

-- Apply Model.LevelOfDetail.SLIM strictly on macro Hero Landmark Models (pcall-guarded)
function ShorelineSwashBuilder.applyHeroSlimLod(model: Model)
	pcall(function() (model :: any).LevelOfDetail = Enum.ModelLevelOfDetail.SLIM end)
	model:SetAttribute("LodPolicy", "SLIM_HERO")
end

-- Disable LOD overhead on repeated props
function ShorelineSwashBuilder.disablePropLod(model: Model)
	pcall(function() model.LevelOfDetail = Enum.ModelLevelOfDetail.Disabled end)
	model:SetAttribute("LodPolicy", "Disabled")
end

return ShorelineSwashBuilder
