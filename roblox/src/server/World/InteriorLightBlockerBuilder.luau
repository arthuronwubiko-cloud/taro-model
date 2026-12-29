--!strict
-- Interior Light-Blocker Shell, Dogleg Corridor & Offset Attachment Light Builder
-- Eliminates light leakage into sanctums, cauldron vaults, and caves under Realistic lighting:
--   * >= 6.5-7.0 stud thick solid BasePart blocker walls/roof/floor
--   * >= 12.0 stud dogleg entrance baffle corridor so direct sunlight cannot penetrate
--   * Offset Attachment PointLights with Range <= 20, Brightness <= 1.15, 90%+ Shadows = false
--   * Tags indoor bounding volumes with "TarosIndoorZone" for QuickBvhZone specular switch (0.18)

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local PbrPalette = require(Shared:WaitForChild("PbrPalette"))

export type LightBlockerSpec = {
	name: string,
	center: Vector3,
	innerSize: Vector3,
	forwardDir: Vector3?,
	wallThickness: number?,
	doglegLength: number?,
	wallColor: Color3?,
	materialPreset: string?,
	addDogleg: boolean?,
	buildCeiling: boolean?,
}

export type OffsetLightSpec = {
	name: string,
	parent: BasePart,
	localOffset: Vector3,
	color: Color3?,
	range: number?,
	brightness: number?,
	shadows: boolean?,
}

local InteriorLightBlockerBuilder = {}

InteriorLightBlockerBuilder.MIN_WALL_THICKNESS = 6.5
InteriorLightBlockerBuilder.DEFAULT_WALL_THICKNESS = 7.0
InteriorLightBlockerBuilder.MIN_DOGLEG_LENGTH = 12.0
InteriorLightBlockerBuilder.MAX_LIGHT_RANGE = 20.0
InteriorLightBlockerBuilder.MAX_LIGHT_BRIGHTNESS = 1.15
InteriorLightBlockerBuilder.INDOOR_SPECULAR_SCALE = 0.18

local _shadowBudgetCounter = 0

local function makeBlockerPart(parent: Instance, name: string, size: Vector3, cf: CFrame, presetName: string, color: Color3): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Anchored = true
	p.CanCollide = true
	p.CanQuery = true
	p.CanTouch = false
	p.CastShadow = true
	p.Reflectance = 0
	p.Material = Enum.Material.Slate
	p.Color = PbrPalette.clampAlbedo(color, false)
	PbrPalette.applySurface(p, presetName, color)
	p.Reflectance = 0
	p.Parent = parent
	CollectionService:AddTag(p, "TarosLightBlocker")
	return p
end

local function bumpIndoorZonesVersion()
	pcall(function()
		local cur = tonumber(Workspace:GetAttribute("TarosIndoorZonesVersion")) or 0
		Workspace:SetAttribute("TarosIndoorZonesVersion", cur + 1)
	end)
end

-- Creates an indoor QuickBvhZone trigger volume so LightingCalibrationController
-- drops EnvironmentSpecularScale from 0.55 -> 0.18 while the camera is inside.
function InteriorLightBlockerBuilder.registerIndoorZoneVolume(parent: Instance, name: string, innerSize: Vector3, originCf: CFrame): Part
	local zone = Instance.new("Part")
	zone.Name = name .. "_IndoorZone"
	zone.Size = innerSize
	zone.CFrame = originCf
	zone.Anchored = true
	zone.CanCollide = false
	zone.CanQuery = false
	zone.CanTouch = false
	zone.CastShadow = false
	zone.Transparency = 1
	zone.Parent = parent
	CollectionService:AddTag(zone, "TarosIndoorZone")
	bumpIndoorZonesVersion()
	return zone
end

-- Wraps an interior chamber (sanctum, cauldron vault, or cave) with >= 6.5-7.0 stud
-- thick solid BasePart shells plus an optional >= 12 stud dogleg light-baffle corridor.
function InteriorLightBlockerBuilder.buildShell(parent: Instance, spec: LightBlockerSpec): Model
	local t = math.max(spec.wallThickness or InteriorLightBlockerBuilder.DEFAULT_WALL_THICKNESS, InteriorLightBlockerBuilder.MIN_WALL_THICKNESS)
	local doglegLen = math.max(spec.doglegLength or InteriorLightBlockerBuilder.MIN_DOGLEG_LENGTH, InteriorLightBlockerBuilder.MIN_DOGLEG_LENGTH)
	local inner = spec.innerSize
	local preset = spec.materialPreset or "TarosWeatheredSlate"
	local wallColor = PbrPalette.clampAlbedo(spec.wallColor or Color3.fromRGB(58, 60, 68), false)

	local forward = spec.forwardDir or Vector3.new(0, 0, 1)
	local flatFwd = Vector3.new(forward.X, 0, forward.Z)
	if flatFwd.Magnitude < 1e-4 then
		flatFwd = Vector3.new(0, 0, 1)
	else
		flatFwd = flatFwd.Unit
	end
	local originCf = CFrame.lookAt(spec.center, spec.center + flatFwd)

	local model = Instance.new("Model")
	model.Name = spec.name .. "_LightBlockerShell"
	model.Parent = parent

	local halfX = inner.X * 0.5
	local halfY = inner.Y * 0.5
	local halfZ = inner.Z * 0.5
	local doorWidth = math.min(math.max(inner.X * 0.36, 10), 18)

	-- Floor slab
	makeBlockerPart(model, "FloorBlocker", Vector3.new(inner.X + t * 2, t, inner.Z + t * 2), originCf * CFrame.new(0, -(halfY + t * 0.5), 0), preset, wallColor)

	-- Ceiling slab
	if spec.buildCeiling ~= false then makeBlockerPart(model, "CeilingBlocker", Vector3.new(inner.X + t * 2, t, inner.Z + t * 2), originCf * CFrame.new(0, halfY + t * 0.5, 0), preset, wallColor) end

	-- Back wall (local +Z is behind lookAt? lookAt puts forward at -Z)
	makeBlockerPart(model, "BackWallBlocker", Vector3.new(inner.X + t * 2, inner.Y, t), originCf * CFrame.new(0, 0, halfZ + t * 0.5), preset, wallColor)

	-- Left & Right walls
	makeBlockerPart(model, "LeftWallBlocker", Vector3.new(t, inner.Y, inner.Z + t * 2), originCf * CFrame.new(-(halfX + t * 0.5), 0, 0), preset, wallColor)
	makeBlockerPart(model, "RightWallBlocker", Vector3.new(t, inner.Y, inner.Z + t * 2), originCf * CFrame.new(halfX + t * 0.5, 0, 0), preset, wallColor)

	-- Front wall split around doorway opening (local -Z face)
	local sideWidth = math.max((inner.X - doorWidth) * 0.5, 2)
	local frontZ = -(halfZ + t * 0.5)
	makeBlockerPart(model, "FrontLeftBlocker", Vector3.new(sideWidth + t, inner.Y, t), originCf * CFrame.new(-(doorWidth * 0.5 + sideWidth * 0.5 + t * 0.5), 0, frontZ), preset, wallColor)
	makeBlockerPart(model, "FrontRightBlocker", Vector3.new(sideWidth + t, inner.Y, t), originCf * CFrame.new(doorWidth * 0.5 + sideWidth * 0.5 + t * 0.5, 0, frontZ), preset, wallColor)

	-- Optional >= 12-stud dogleg light-baffle corridor outside the doorway
	if spec.addDogleg ~= false then
		local corrStartZ = -(halfZ + t)
		local corrMidZ = corrStartZ - doglegLen * 0.5
		-- Outer baffle wall blocking direct line-of-sight sunlight into chamber
		makeBlockerPart(model, "DoglegOuterBaffle", Vector3.new(doorWidth + t * 2, inner.Y, t), originCf * CFrame.new(0, 0, corrStartZ - doglegLen - t * 0.5), preset, wallColor)
		-- Closed side wall forcing right-hand turn into dogleg
		makeBlockerPart(model, "DoglegSideBaffle", Vector3.new(t, inner.Y, doglegLen), originCf * CFrame.new(-(doorWidth * 0.5 + t * 0.5), 0, corrMidZ), preset, wallColor)
		-- Corridor roof & floor seal
		if spec.buildCeiling ~= false then makeBlockerPart(model, "DoglegCeilingBlocker", Vector3.new(doorWidth + t * 2, t, doglegLen + t), originCf * CFrame.new(0, halfY + t * 0.5, corrMidZ - t * 0.5), preset, wallColor) end
		makeBlockerPart(model, "DoglegFloorBlocker", Vector3.new(doorWidth + t * 2, t, doglegLen + t), originCf * CFrame.new(0, -(halfY + t * 0.5), corrMidZ - t * 0.5), preset, wallColor)
	end

	InteriorLightBlockerBuilder.registerIndoorZoneVolume(model, spec.name, inner, originCf)
	model:SetAttribute("WallThickness", t)
	model:SetAttribute("DoglegLength", doglegLen)
	model:SetAttribute("IndoorSpecularScale", InteriorLightBlockerBuilder.INDOOR_SPECULAR_SCALE)
	return model
end

-- Creates an offset Attachment PointLight clamped to Range <= 20, Brightness <= 1.15.
-- At least 90% of lights default to Shadows = false unless explicitly budgeted.
function InteriorLightBlockerBuilder.addOffsetAttachmentLight(spec: OffsetLightSpec): PointLight
	local att = Instance.new("Attachment")
	att.Name = spec.name .. "_LightAtt"
	att.Position = spec.localOffset
	att.Parent = spec.parent

	local light = Instance.new("PointLight")
	light.Name = spec.name .. "_Light"
	light.Range = math.clamp(spec.range or 18, 4, InteriorLightBlockerBuilder.MAX_LIGHT_RANGE)
	light.Brightness = math.clamp(spec.brightness or 0.95, 0.1, InteriorLightBlockerBuilder.MAX_LIGHT_BRIGHTNESS)
	light.Color = PbrPalette.clampAlbedo(spec.color or Color3.fromRGB(214, 184, 128), false)

	_shadowBudgetCounter += 1
	-- Only honor Shadows=true if explicitly requested AND within 10% hero budget
	local allowShadow = (spec.shadows == true) and (_shadowBudgetCounter % 10 == 1)
	light.Shadows = allowShadow
	light.Parent = att
	return light
end

function InteriorLightBlockerBuilder.resetShadowBudget() _shadowBudgetCounter = 0 end

return InteriorLightBlockerBuilder
