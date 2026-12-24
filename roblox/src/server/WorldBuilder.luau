--!strict
-- Procedurally builds Dawnlight Hub Plaza, Stations (Shrine, Forge, Constellation Pillar),
-- Training Arena, and Boss Trial Circle using Roblox-native parts & ProximityPrompts.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))
local NpcRigBuilder = require(script.Parent:WaitForChild("NpcRigBuilder"))

local WorldBuilder = {}

WorldBuilder.TRAINING_SPAWNS = {
	Vector3.new(-22, 2, -64),
	Vector3.new(22, 2, -64),
}

WorldBuilder.BOSS_SPAWN = Vector3.new(0, 2, -135)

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

local function addPrompt(parent: BasePart, actionText: string, objectText: string, stationKey: string)
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = actionText
	prompt.ObjectText = objectText
	prompt.KeyboardCode = Enum.KeyCode.E
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.Parent = parent

	prompt.Triggered:Connect(function(player: Player)
		Remotes.getEvent("OpenStation"):FireClient(player, stationKey)
	end)
end

function WorldBuilder.build()
	-- Clean existing world folder if re-run
	local old = Workspace:FindFirstChild("TarosWorld")
	if old then
		old:Destroy()
	end

	-- Remove default Roblox Baseplate so Dawnlight Plaza sits cleanly
	local baseplate = Workspace:FindFirstChild("Baseplate")
	if baseplate and baseplate:IsA("BasePart") then
		baseplate.Color = Color3.fromRGB(48, 66, 52)
		baseplate.Material = Enum.Material.Grass
		baseplate.Position = Vector3.new(0, -10, 0)
	end

	local world = Instance.new("Folder")
	world.Name = "TarosWorld"
	world.Parent = Workspace

	-- 1. Dawnlight Hub Plaza (Z: +30 to -30)
	addPart(world, "DawnlightPlazaFloor", Vector3.new(90, 2, 70), Vector3.new(0, -1, 0), Color3.fromRGB(64, 68, 82), Enum.Material.Cobblestone)

	local spawnLoc = Instance.new("SpawnLocation")
	spawnLoc.Name = "DawnlightSpawn"
	spawnLoc.Size = Vector3.new(10, 1, 10)
	spawnLoc.Position = Vector3.new(0, 0.5, 18)
	spawnLoc.Anchored = true
	spawnLoc.Color = Color3.fromRGB(215, 172, 68)
	spawnLoc.Material = Enum.Material.SmoothPlastic
	spawnLoc.Neutral = true
	spawnLoc.Parent = world

	-- Decorative plaza pillars & lanterns
	for _, x in ipairs({ -32, 32 }) do
		for _, z in ipairs({ -22, 0, 22 }) do
			addPart(world, "PlazaPillar", Vector3.new(4, 14, 4), Vector3.new(x, 7, z), Color3.fromRGB(82, 86, 104), Enum.Material.Marble)
			local orb = addPart(world, "LanternOrb", Vector3.new(2.2, 2.2, 2.2), Vector3.new(x, 15.2, z), Color3.fromRGB(255, 206, 102), Enum.Material.Neon)
			orb.Shape = Enum.PartType.Ball
			local light = Instance.new("PointLight")
			light.Color = Color3.fromRGB(255, 208, 120)
			light.Range = 28
			light.Brightness = 1.6
			light.Parent = orb
		end
	end

	-- 2. Pathway Awakening Shrine (Left side of plaza)
	local shrineBase = addPart(world, "PathwayShrineBase", Vector3.new(10, 1.5, 10), Vector3.new(-22, 0.75, -8), Color3.fromRGB(48, 42, 74), Enum.Material.Marble)
	local shrineCrystal = addPart(world, "PathwayShrineCrystal", Vector3.new(2.8, 7.5, 2.8), Vector3.new(-22, 5.5, -8), Color3.fromRGB(158, 102, 255), Enum.Material.Neon)
	addPrompt(shrineCrystal, "Awaken Pathway", "Pathway Shrine (31 Paths)", "Pathways")
	local shrineLight = Instance.new("PointLight")
	shrineLight.Color = Color3.fromRGB(168, 118, 255)
	shrineLight.Range = 24
	shrineLight.Brightness = 2
	shrineLight.Parent = shrineCrystal

	local oracleNpc = NpcRigBuilder.buildRig({
		name = "Oracle Vespera",
		title = "PATHWAY SHRINE [E]",
		position = Vector3.new(-16, 0, -5),
		skinColor = Color3.fromRGB(228, 208, 200),
		torsoColor = Color3.fromRGB(54, 34, 88),
		limbColor = Color3.fromRGB(36, 26, 62),
		accentColor = Color3.fromRGB(186, 134, 255),
		eyeColor = Color3.fromRGB(210, 175, 255),
		cloakColor = Color3.fromRGB(32, 20, 56),
		hasCrown = true,
		anchored = true,
	})
	oracleNpc.Parent = world
	if oracleNpc.PrimaryPart then
		oracleNpc:PivotTo(CFrame.lookAt(oracleNpc.PrimaryPart.Position, Vector3.new(0, 3, 12)))
		addPrompt(oracleNpc.PrimaryPart, "Open 31 Pathways", "Oracle Vespera", "Pathways")
	end

	-- 3. Blacksmith Forge (Right side of plaza)
	addPart(world, "ForgeBase", Vector3.new(10, 1.5, 10), Vector3.new(22, 0.75, -8), Color3.fromRGB(62, 52, 48), Enum.Material.Slate)
	local anvil = addPart(world, "BlacksmithAnvil", Vector3.new(3.5, 2.4, 2.2), Vector3.new(22, 2.7, -8), Color3.fromRGB(48, 52, 60), Enum.Material.Metal)
	local embers = addPart(world, "ForgeEmbers", Vector3.new(4.2, 1.2, 3.0), Vector3.new(25, 2.1, -10), Color3.fromRGB(255, 118, 32), Enum.Material.Neon)
	addPrompt(anvil, "Open Forge", "Blacksmith Forge", "Forge")
	local forgeLight = Instance.new("PointLight")
	forgeLight.Color = Color3.fromRGB(255, 132, 48)
	forgeLight.Range = 22
	forgeLight.Brightness = 2
	forgeLight.Parent = embers

	local smithNpc = NpcRigBuilder.buildRig({
		name = "Blacksmith Aldric",
		title = "WEAPON FORGE [E]",
		position = Vector3.new(16, 0, -5),
		skinColor = Color3.fromRGB(178, 126, 94),
		torsoColor = Color3.fromRGB(72, 44, 34),
		limbColor = Color3.fromRGB(54, 48, 46),
		accentColor = Color3.fromRGB(255, 148, 52),
		eyeColor = Color3.fromRGB(255, 190, 95),
		weaponColor = Color3.fromRGB(235, 142, 46),
		anchored = true,
	})
	smithNpc.Parent = world
	if smithNpc.PrimaryPart then
		smithNpc:PivotTo(CFrame.lookAt(smithNpc.PrimaryPart.Position, Vector3.new(0, 3, 12)))
		addPrompt(smithNpc.PrimaryPart, "Forge Weapons", "Blacksmith Aldric", "Forge")
	end

	-- 4. Astral Constellation Pillar (Center-north of plaza)
	addPart(world, "ConstellationBase", Vector3.new(8, 1.2, 8), Vector3.new(0, 0.6, -14), Color3.fromRGB(36, 44, 68), Enum.Material.Marble)
	local starPillar = addPart(world, "ConstellationObelisk", Vector3.new(2.2, 6.5, 2.2), Vector3.new(0, 4.4, -14), Color3.fromRGB(245, 206, 98), Enum.Material.Neon)
	addPrompt(starPillar, "Open Skill Tree", "45-Node Constellation", "SkillTree")

	local sageNpc = NpcRigBuilder.buildRig({
		name = "Sage Orin",
		title = "SKILL CONSTELLATION [E]",
		position = Vector3.new(4.8, 0, -11),
		skinColor = Color3.fromRGB(115, 76, 52),
		torsoColor = Color3.fromRGB(30, 46, 78),
		limbColor = Color3.fromRGB(26, 32, 54),
		accentColor = Color3.fromRGB(248, 208, 92),
		eyeColor = Color3.fromRGB(112, 224, 255),
		cloakColor = Color3.fromRGB(22, 34, 62),
		anchored = true,
	})
	sageNpc.Parent = world
	if sageNpc.PrimaryPart then
		sageNpc:PivotTo(CFrame.lookAt(sageNpc.PrimaryPart.Position, Vector3.new(0, 3, 12)))
		addPrompt(sageNpc.PrimaryPart, "Open Skill Tree", "Sage Orin", "SkillTree")
	end

	-- 5. Stone Bridge to Training Arena
	addPart(world, "ArenaBridge", Vector3.new(18, 2, 24), Vector3.new(0, -1, -40), Color3.fromRGB(76, 78, 92), Enum.Material.Slate)

	-- 6. Training Arena (Ashen Marauders)
	addPart(world, "TrainingArenaFloor", Vector3.new(74, 2, 50), Vector3.new(0, -1, -72), Color3.fromRGB(58, 56, 66), Enum.Material.Slate)

	-- 7. Bridge to Boss Trial Circle
	addPart(world, "BossBridge", Vector3.new(16, 2, 24), Vector3.new(0, -1, -104), Color3.fromRGB(68, 54, 62), Enum.Material.Basalt)

	-- 8. Boss Trial Circle (Taros Element Titan)
	local bossFloor = addPart(world, "BossArenaFloor", Vector3.new(88, 2, 74), Vector3.new(0, -1, -142), Color3.fromRGB(44, 38, 48), Enum.Material.Basalt)
	local bossRing = addPart(world, "BossArcaneRing", Vector3.new(46, 0.25, 46), Vector3.new(0, 0.12, -138), Color3.fromRGB(235, 120, 36), Enum.Material.Neon)
	bossRing.Transparency = 0.72
	bossRing.CanCollide = false

	-- Boss Arena Brazier Pillars
	for _, x in ipairs({ -36, 36 }) do
		for _, z in ipairs({ -114, -166 }) do
			addPart(world, "BossPillar", Vector3.new(5, 18, 5), Vector3.new(x, 9, z), Color3.fromRGB(54, 44, 58), Enum.Material.Basalt)
			local flame = addPart(world, "BossBrazier", Vector3.new(3.2, 3.2, 3.2), Vector3.new(x, 19.6, z), Color3.fromRGB(255, 96, 36), Enum.Material.Neon)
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
