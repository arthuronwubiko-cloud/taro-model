--!strict
-- #2 Seagull Lighthouse Consolidated Path & Apothecary Sanctum Builder:
--   * Safe plaza stone pad & perimeter lanterns (WorldBuilder.SAFE_PIER_ZONES[2])
--   * Alchemist Reid + 3-Retort Brass Alembic Cauldron
--   * Madam Clara (5,000 V| Initiation / 30,000 V| or 150 T Reroll)
--   * Council of Six Order Mentors (from PathwaySanctumConfig.COUNCIL_MENTORS)
--   * Air Step Teacher (10,000 V|)

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local PathwaySanctumConfig = require(Shared:WaitForChild("PathwaySanctumConfig"))
local PbrPalette = require(Shared:WaitForChild("PbrPalette"))
local NpcRigBuilder = require(script.Parent.Parent:WaitForChild("NpcRigBuilder"))
local InteriorLightBlockerBuilder = require(script.Parent:WaitForChild("InteriorLightBlockerBuilder"))

export type WorldCtx = {
	makePart: (parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material) -> Part,
	addPrompt: (parent: BasePart, actionText: string, objectText: string, stationKey: string, extra: { [string]: any }?) -> (),
	addStreetLamp: (parent: Instance, pos: Vector3, glowColor: Color3) -> (),
}

local LighthouseSanctumBuilder = {}

function LighthouseSanctumBuilder.buildSanctum(ctx: WorldCtx, folder: Instance, plazaPos: Vector3, dockDir: Vector3, rightDir: Vector3, safePierZones: { [number]: { center: Vector3, radius: number } })
	local sanctumPos = plazaPos - dockDir * 24 + rightDir * 4
	safePierZones[2] = { center = sanctumPos, radius = 46 }

	-- Safe plaza paving disc anchoring the sanctum courtyard
	local safePad = ctx.makePart(folder, "SeagullSafePlazaPad", Vector3.new(1.0, 56, 56), CFrame.new(sanctumPos - Vector3.new(0, 0.2, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(162, 156, 144), Enum.Material.Cobblestone)
	safePad.Shape = Enum.PartType.Cylinder
	PbrPalette.applySurface(safePad, "TarosCarvedStone", Color3.fromRGB(162, 156, 144))
	safePad.Reflectance = 0
	CollectionService:AddTag(safePad, "PbrHeroStone")

	-- Subtle perimeter safe-zone brass marker bollards
	for i = 1, 6 do
		local ang = ((i - 1) / 6) * math.pi * 2
		local bPos = sanctumPos + Vector3.new(math.cos(ang) * 26, 0, math.sin(ang) * 26)
		local bollard = ctx.makePart(folder, "SanctumBollard_" .. tostring(i), Vector3.new(1.4, 3.2, 1.4), CFrame.new(bPos + Vector3.new(0, 1.6, 0)), Color3.fromRGB(178, 142, 58), Enum.Material.Metal)
		PbrPalette.applySurface(bollard, "TarosBrushedBrass")
		bollard.Reflectance = 0
	end

	-- Lighthouse Tower Shell & Brass Lantern Crown
	local towerBase = ctx.makePart(folder, "SeagullSanctumBase", Vector3.new(28, 22, 28), CFrame.new(sanctumPos + Vector3.new(0, 10, 0)), Color3.fromRGB(178, 172, 158), Enum.Material.Cobblestone)
	PbrPalette.applySurface(towerBase, "TarosCarvedStone")
	towerBase.Reflectance = 0
	towerBase.Transparency = 0.25
	towerBase.CanCollide = false

	-- Solid >= 7.0-stud light-blocker chamber & >= 12-stud dogleg corridor sealing Sanctum interior
	InteriorLightBlockerBuilder.buildShell(folder, {
		name = "SeagullSanctumVault",
		center = sanctumPos + Vector3.new(0, 10, 0) - dockDir * 14,
		innerSize = Vector3.new(28, 20, 24),
		forwardDir = dockDir,
		wallThickness = 7.0,
		doglegLength = 12.0,
		wallColor = Color3.fromRGB(64, 66, 74),
		materialPreset = "TarosWeatheredSlate",
		addDogleg = true,
		buildCeiling = true,
	})

	local lanternCrown = ctx.makePart(folder, "SeagullLanternCrown", Vector3.new(18, 8, 18), CFrame.new(sanctumPos + Vector3.new(0, 28, 0)), Color3.fromRGB(194, 152, 62), Enum.Material.Metal)
	PbrPalette.applySurface(lanternCrown, "TarosBrushedBrass")
	lanternCrown.Reflectance = 0
	lanternCrown.CanCollide = false

	local beaconCore = ctx.makePart(folder, "SeagullBeaconCore", Vector3.new(8, 5, 8), CFrame.new(sanctumPos + Vector3.new(0, 28, 0)), Color3.fromRGB(214, 194, 124), Enum.Material.SmoothPlastic)
	beaconCore.Reflectance = 0
	beaconCore.CanCollide = false
	beaconCore.CastShadow = false
	InteriorLightBlockerBuilder.addOffsetAttachmentLight({
		name = "SanctumBeacon",
		parent = beaconCore,
		localOffset = Vector3.new(0, -1.5, 0),
		color = Color3.fromRGB(214, 188, 128),
		range = 20,
		brightness = 1.05,
		shadows = false,
	})

	-- Ground-Floor: Alchemist Reid + 3-Retort Brass Alembic Cauldron (light-blocked alcove + offset fill)
	local reidPos = sanctumPos + rightDir * -8 + dockDir * 6
	local cauldron = ctx.makePart(folder, "AlembicCauldron", Vector3.new(4.2, 3.2, 4.2), CFrame.new(reidPos + dockDir * 4 + Vector3.new(0, 1.4, 0)), Color3.fromRGB(48, 36, 56), Enum.Material.Metal)
	PbrPalette.applySurface(cauldron, "TarosBrushedBrass", Color3.fromRGB(194, 152, 62))
	cauldron.Reflectance = 0
	InteriorLightBlockerBuilder.addOffsetAttachmentLight({
		name = "AlembicCauldronFill",
		parent = cauldron,
		localOffset = Vector3.new(0, 2.2, 0),
		color = Color3.fromRGB(98, 196, 186),
		range = 16,
		brightness = 0.85,
		shadows = false,
	})
	local reidNpc = NpcRigBuilder.buildRig({
		name = "Alchemist Reid",
		title = "RANK POTIONS & 3:1 TRANSMUTE [E]",
		position = reidPos,
		skinColor = Color3.fromRGB(206, 186, 168),
		torsoColor = Color3.fromRGB(54, 42, 36),
		limbColor = Color3.fromRGB(38, 30, 26),
		accentColor = Color3.fromRGB(98, 204, 198),
		eyeColor = Color3.fromRGB(98, 204, 198),
		cloakColor = Color3.fromRGB(44, 34, 28),
		anchored = true,
	})
	reidNpc.Parent = folder
	if reidNpc.PrimaryPart then ctx.addPrompt(reidNpc.PrimaryPart, "Open Apothecary Cauldron", "Alchemist Reid", "ApothecaryCauldron", { islandIndex = 2 }) end

	-- Mid-Tower: Madam Clara, Path Guide (5,000 V| Initiation / 30,000 V| or 150 T Reroll)
	local claraPos = sanctumPos + rightDir * 8 + dockDir * 6
	local claraNpc = NpcRigBuilder.buildRig({
		name = "Madam Clara",
		title = "PATH GUIDE (5,000 V| INIT) [E]",
		position = claraPos,
		skinColor = Color3.fromRGB(214, 192, 186),
		torsoColor = Color3.fromRGB(48, 28, 68),
		limbColor = Color3.fromRGB(32, 20, 48),
		accentColor = Color3.fromRGB(172, 112, 214),
		eyeColor = Color3.fromRGB(196, 152, 217),
		cloakColor = Color3.fromRGB(28, 18, 42),
		hasCrown = true,
		anchored = true,
	})
	claraNpc.Parent = folder
	if claraNpc.PrimaryPart then ctx.addPrompt(claraNpc.PrimaryPart, "Awaken / Reroll Path", "Madam Clara (5,000 V| Init)", "PathwaySanctum", { islandIndex = 2 }) end

	-- Upper Stained-Glass Cloister: Council of Six Order Mentors
	for mi, mentor in ipairs(PathwaySanctumConfig.COUNCIL_MENTORS) do
		local ang = ((mi - 1) / 6) * math.pi * 2
		local mPos = sanctumPos + Vector3.new(math.cos(ang) * 14, 0, math.sin(ang) * 14) - dockDir * 10
		local mNpc = NpcRigBuilder.buildRig({
			name = mentor.mentorName,
			title = mentor.title .. " [E]",
			position = mPos,
			skinColor = Color3.fromRGB(204, 188, 174),
			torsoColor = Color3.fromRGB(36, 32, 48),
			limbColor = Color3.fromRGB(26, 22, 36),
			accentColor = mentor.accentColor,
			eyeColor = mentor.accentColor,
			anchored = true,
		})
		mNpc.Parent = folder
		if mNpc.PrimaryPart then ctx.addPrompt(mNpc.PrimaryPart, "Consult Order Mentor", mentor.mentorName, "OrderMentor", {
			islandIndex = 2,
			mentorFamily = mentor.family,
		}) end
	end

	-- Exterior Stair Gallery: Air Step Teacher (10,000 V|)
	local airStepPos = sanctumPos + rightDir * 20
	local airStepNpc = NpcRigBuilder.buildRig({
		name = "Air Step Teacher",
		title = "AIR STEP (10,000 V|) [E]",
		position = airStepPos,
		skinColor = Color3.fromRGB(206, 184, 166),
		torsoColor = Color3.fromRGB(34, 62, 72),
		limbColor = Color3.fromRGB(24, 44, 52),
		accentColor = Color3.fromRGB(108, 208, 188),
		eyeColor = Color3.fromRGB(156, 214, 198),
		anchored = true,
	})
	airStepNpc.Parent = folder
	if airStepNpc.PrimaryPart then ctx.addPrompt(airStepNpc.PrimaryPart, "Learn Air Step", "Air Step Teacher (10,000 V|)", "PathwaySanctum", { islandIndex = 2 }) end
end

return LighthouseSanctumBuilder
