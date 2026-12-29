--!strict
-- Foundry & Fortress Siege Builder:
--   * #3 Iron Foundry forge hearth, twin smokestacks, anvil pad & Master Blacksmith
--   * Fortress Armory Siege vault gate (tagged "FortressSiegeGate" on #3 & #13 for Wave 2!)

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Islands = require(Shared:WaitForChild("Islands"))
local PbrPalette = require(Shared:WaitForChild("PbrPalette"))
local NpcRigBuilder = require(script.Parent.Parent:WaitForChild("NpcRigBuilder"))
local ShorelineSwashBuilder = require(script.Parent:WaitForChild("ShorelineSwashBuilder"))

export type WorldCtx = {
	makePart: (parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material) -> Part,
	addPrompt: (parent: BasePart, actionText: string, objectText: string, stationKey: string, extra: { [string]: any }?) -> (),
	attachBudgetLight: (parent: BasePart, color: Color3, range: number, brightness: number) -> (),
}

local FoundryBuilder = {}

function FoundryBuilder.buildFoundryDistrict(ctx: WorldCtx, folder: Instance, plazaPos: Vector3, dockDir: Vector3, rightDir: Vector3)
	local smithPos = plazaPos - dockDir * 14
	local forgeBasePos = smithPos - rightDir * 9

	-- Blacksmith stone anvil pad with 4.5-stud flared foundation plinth
	local pad = ctx.makePart(folder, "BlacksmithAnvilPad", Vector3.new(12, 0.8, 12), CFrame.lookAt(forgeBasePos, smithPos), Color3.fromRGB(72, 68, 70), Enum.Material.Cobblestone)
	PbrPalette.applySurface(pad, "TarosCarvedStone", Color3.fromRGB(72, 68, 70))
	ShorelineSwashBuilder.addFlaredPlinth(ctx, folder, "BlacksmithPad", CFrame.lookAt(forgeBasePos, smithPos), 12, 12, 4.5, Enum.Material.Cobblestone, Color3.fromRGB(72, 68, 70))

	-- Heavy forged anvil + quench trough
	ctx.makePart(folder, "AnvilPedestal", Vector3.new(2.2, 1.8, 2.2), CFrame.new(forgeBasePos + Vector3.new(0, 1.2, 0)), Color3.fromRGB(78, 56, 38), Enum.Material.WoodPlanks)
	local anvil = ctx.makePart(folder, "BlacksmithAnvil", Vector3.new(3.6, 1.4, 1.8), CFrame.new(forgeBasePos + Vector3.new(0, 2.7, 0)), Color3.fromRGB(48, 50, 56), Enum.Material.Metal)
	PbrPalette.applySurface(anvil, "TarosForgedSteel", Color3.fromRGB(48, 50, 56))
	CollectionService:AddTag(anvil, "PbrHeroMetal")

	local trough = ctx.makePart(folder, "QuenchTrough", Vector3.new(4.0, 1.6, 2.0), CFrame.new(forgeBasePos + rightDir * 3.8 + Vector3.new(0, 1.0, 0)), Color3.fromRGB(62, 54, 48), Enum.Material.Metal)
	local water = ctx.makePart(folder, "QuenchWater", Vector3.new(3.4, 0.4, 1.4), CFrame.new(trough.Position + Vector3.new(0, 0.65, 0)), Color3.fromRGB(62, 118, 134), Enum.Material.Glass)
	water.Transparency = 0.25
	water.CanCollide = false

	-- Brick forge hearth with warm matte ember bed (zero Neon!)
	local hearthPos = forgeBasePos - dockDir * 5.5
	local hearth = ctx.makePart(folder, "FoundryForgeHearth", Vector3.new(9.5, 5.2, 6.2), CFrame.lookAt(hearthPos + Vector3.new(0, 2.6, 0), smithPos + Vector3.new(0, 2.6, 0)), Color3.fromRGB(82, 52, 46), Enum.Material.Brick)
	PbrPalette.applySurface(hearth, "TarosVictorianBrick", Color3.fromRGB(82, 52, 46))
	ShorelineSwashBuilder.addWeatheringDecal(hearth, Enum.NormalId.Front, 0.62, Color3.fromRGB(52, 44, 42))
	local embers =
		ctx.makePart(folder, "ForgeEmberBed", Vector3.new(5.6, 1.1, 2.8), CFrame.lookAt(hearthPos + dockDir * 1.4 + Vector3.new(0, 2.4, 0), smithPos + Vector3.new(0, 2.4, 0)), Color3.fromRGB(204, 102, 44), Enum.Material.SmoothPlastic)
	embers.Reflectance = 0.08
	embers.CanCollide = false
	ctx.attachBudgetLight(embers, Color3.fromRGB(214, 132, 68), 20, 1.10)

	-- Twin industrial foundry brick smokestacks behind the forge
	for _, side in ipairs({ -1, 1 }) do
		local stackPos = hearthPos - dockDir * 4 + rightDir * (side * 4.2)
		local stack = ctx.makePart(folder, "FoundrySmokestack_" .. tostring(side), Vector3.new(32, 4.6, 4.6), CFrame.new(stackPos + Vector3.new(0, 16, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(72, 58, 56), Enum.Material.Brick)
		stack.Shape = Enum.PartType.Cylinder
		local rim = ctx.makePart(folder, "FoundryStackRim_" .. tostring(side), Vector3.new(1.8, 5.4, 5.4), CFrame.new(stackPos + Vector3.new(0, 32, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(54, 52, 58), Enum.Material.Metal)
		rim.Shape = Enum.PartType.Cylinder
		rim.CastShadow = false
	end

	-- Foundry Master Blacksmith NPC (Deterministic Star-Tempering +1..+3/+5)
	local smithNpc = NpcRigBuilder.buildRig({
		name = "Foundry Master Blacksmith",
		title = "STAR-TEMPER WEAPONS (+1..+3) [E]",
		position = smithPos,
		skinColor = Color3.fromRGB(192, 152, 126),
		torsoColor = Color3.fromRGB(68, 42, 34),
		limbColor = Color3.fromRGB(48, 36, 32),
		accentColor = Color3.fromRGB(214, 134, 52),
		eyeColor = Color3.fromRGB(217, 184, 88),
		weaponColor = Color3.fromRGB(196, 146, 56),
		anchored = true,
	})
	smithNpc.Parent = folder
	if smithNpc.PrimaryPart then ctx.addPrompt(smithNpc.PrimaryPart, "Star-Temper Weapons", "Foundry Master Blacksmith (#3)", "BlacksmithForge", { islandIndex = 3 }) end
end

-- Fortress Armory Siege Vault Gate (tagged "FortressSiegeGate" on #3 & #13 for Wave 2!)
function FoundryBuilder.buildFortressSiegeGate(ctx: WorldCtx, folder: Instance, isl: Islands.IslandDef, plazaPos: Vector3, dockDir: Vector3, rightDir: Vector3): Model
	local gatePos = plazaPos - dockDir * 24 + rightDir * (if isl.index == 3 then 18 else -18)
	local gateCF = CFrame.lookAt(gatePos, gatePos + dockDir)

	local model = Instance.new("Model")
	model.Name = "FortressSiegeGate_" .. isl.id
	model:SetAttribute("IslandId", isl.id)
	model:SetAttribute("IslandIndex", isl.index)
	model:SetAttribute("GateState", "Sealed")

	local frameColor = if isl.index == 13 then Color3.fromRGB(52, 42, 42) else Color3.fromRGB(64, 66, 72)
	local trimColor = if isl.index == 13 then Color3.fromRGB(178, 62, 58) else Color3.fromRGB(182, 142, 58)

	-- Stepped stone siege apron + 5.6-stud flared plinth
	ctx.makePart(model, "SiegeApron", Vector3.new(20, 1.4, 12), gateCF * CFrame.new(0, 0.7, 0), Color3.fromRGB(82, 80, 86), Enum.Material.Cobblestone)
	ShorelineSwashBuilder.addFlaredPlinth(ctx, model, "SiegeGate", gateCF, 20, 12, 5.6, Enum.Material.Cobblestone, Color3.fromRGB(82, 80, 86))

	-- Twin fortified iron pilasters + heavy lintel beam
	for _, side in ipairs({ -1, 1 }) do
		local pilaster = ctx.makePart(model, "SiegePilaster_" .. tostring(side), Vector3.new(3.8, 16, 4.4), gateCF * CFrame.new(side * 7.8, 8.6, 0), frameColor, Enum.Material.Metal)
		PbrPalette.applySurface(pilaster, "TarosForgedSteel", frameColor)
		CollectionService:AddTag(pilaster, "PbrHeroMetal")
		ctx.makePart(model, "SiegeCap_" .. tostring(side), Vector3.new(4.6, 1.6, 5.2), gateCF * CFrame.new(side * 7.8, 17.2, 0), trimColor, Enum.Material.Metal)
	end
	local lintel = ctx.makePart(model, "SiegeLintel", Vector3.new(20.6, 3.4, 4.8), gateCF * CFrame.new(0, 16.4, 0), frameColor, Enum.Material.Metal)
	PbrPalette.applySurface(lintel, "TarosForgedSteel", frameColor)

	-- Heavy sealed vault door slab + brushed brass locking wheel
	local door = ctx.makePart(model, "VaultDoorSlab", Vector3.new(12.2, 13.8, 2.2), gateCF * CFrame.new(0, 8.1, -0.4), Color3.fromRGB(48, 48, 54), Enum.Material.Metal)
	PbrPalette.applySurface(door, "TarosForgedSteel", Color3.fromRGB(48, 48, 54))
	model.PrimaryPart = door

	local wheel = ctx.makePart(model, "VaultLockWheel", Vector3.new(0.65, 5.2, 5.2), gateCF * CFrame.new(0, 8.2, -1.8) * CFrame.Angles(0, math.rad(90), 0), trimColor, Enum.Material.Metal)
	wheel.Shape = Enum.PartType.Cylinder
	PbrPalette.applySurface(wheel, "TarosBrushedBrass", trimColor)

	-- Riveted portcullis crossbars across the sealed vault door
	for b = 1, 3 do
		local bar = ctx.makePart(model, "SiegeCrossbar_" .. tostring(b), Vector3.new(12.6, 0.7, 0.6), gateCF * CFrame.new(0, 3.5 + b * 3.0, -1.55), trimColor, Enum.Material.Metal)
		bar.CastShadow = false
	end

	ctx.addPrompt(door, "Inspect Siege Vault", "Fortress Armory (" .. isl.name .. ")", "FortressSiegeGate", {
		islandId = isl.id,
		islandIndex = isl.index,
	})

	CollectionService:AddTag(model, "FortressSiegeGate")
	CollectionService:AddTag(door, "FortressSiegeGate")
	model.Parent = folder
	return model
end

return FoundryBuilder
