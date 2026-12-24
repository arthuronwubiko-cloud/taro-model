--!strict
-- Builds Roblox-native R6-style Humanoid NPC / Enemy / Boss rigs with custom Legends of the Taros skins

export type NpcSkinConfig = {
	name: string,
	title: string,
	position: Vector3,
	scale: number?,
	maxHp: number?,
	walkSpeed: number?,
	skinColor: Color3,
	torsoColor: Color3,
	limbColor: Color3,
	accentColor: Color3,
	eyeColor: Color3,
	cloakColor: Color3?,
	hasCrown: boolean?,
	weaponColor: Color3?,
	anchored: boolean?,
	isBoss: boolean?,
}

local NpcRigBuilder = {}

local function makePart(name: string, size: Vector3, color: Color3, material: Enum.Material, parent: Instance): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = material
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CanCollide = false
	p.Parent = parent
	return p
end

local function weld(a: BasePart, b: BasePart, offset: CFrame)
	b.CFrame = a.CFrame * offset
	local w = Instance.new("WeldConstraint")
	w.Part0 = a
	w.Part1 = b
	w.Parent = b
end

function NpcRigBuilder.buildRig(cfg: NpcSkinConfig): Model
	local s = cfg.scale or 1.0
	local model = Instance.new("Model")
	model.Name = cfg.name

	-- Core Roblox-native Humanoid parts
	local root = makePart("HumanoidRootPart", Vector3.new(2 * s, 2 * s, 1 * s), cfg.torsoColor, Enum.Material.SmoothPlastic, model)
	root.Transparency = 1
	root.CanCollide = true
	root.Anchored = if cfg.anchored ~= nil then cfg.anchored else false
	root.CFrame = CFrame.new(cfg.position + Vector3.new(0, 3 * s, 0))

	local torso = makePart("Torso", Vector3.new(2 * s, 2 * s, 1 * s), cfg.torsoColor, Enum.Material.SmoothPlastic, model)
	local head = makePart("Head", Vector3.new(1.25 * s, 1.25 * s, 1.25 * s), cfg.skinColor, Enum.Material.SmoothPlastic, model)
	local leftArm = makePart("Left Arm", Vector3.new(1 * s, 2 * s, 1 * s), cfg.limbColor, Enum.Material.SmoothPlastic, model)
	local rightArm = makePart("Right Arm", Vector3.new(1 * s, 2 * s, 1 * s), cfg.limbColor, Enum.Material.SmoothPlastic, model)
	local leftLeg = makePart("Left Leg", Vector3.new(1 * s, 2 * s, 1 * s), cfg.limbColor, Enum.Material.SmoothPlastic, model)
	local rightLeg = makePart("Right Leg", Vector3.new(1 * s, 2 * s, 1 * s), cfg.limbColor, Enum.Material.SmoothPlastic, model)

	local headMesh = Instance.new("SpecialMesh")
	headMesh.MeshType = Enum.MeshType.Head
	headMesh.Scale = Vector3.new(1.18, 1.18, 1.18)
	headMesh.Parent = head

	weld(root, torso, CFrame.new(0, 0, 0))
	weld(torso, head, CFrame.new(0, 1.62 * s, 0))
	weld(torso, leftArm, CFrame.new(-1.52 * s, 0, 0))
	weld(torso, rightArm, CFrame.new(1.52 * s, 0, 0))
	weld(torso, leftLeg, CFrame.new(-0.52 * s, -2.0 * s, 0))
	weld(torso, rightLeg, CFrame.new(0.52 * s, -2.0 * s, 0))

	-- Custom Skin Layer: Glowing Eyes, Shoulder Pauldrons, Chest Trim, Optional Cloak & Crown
	local leftEye = makePart("LeftEye", Vector3.new(0.20 * s, 0.16 * s, 0.08 * s), cfg.eyeColor, Enum.Material.Neon, model)
	local rightEye = makePart("RightEye", Vector3.new(0.20 * s, 0.16 * s, 0.08 * s), cfg.eyeColor, Enum.Material.Neon, model)
	weld(head, leftEye, CFrame.new(-0.26 * s, 0.12 * s, -0.62 * s))
	weld(head, rightEye, CFrame.new(0.26 * s, 0.12 * s, -0.62 * s))

	local chestEmblem = makePart("ChestEmblem", Vector3.new(0.9 * s, 0.9 * s, 0.15 * s), cfg.accentColor, Enum.Material.Neon, model)
	weld(torso, chestEmblem, CFrame.new(0, 0.2 * s, -0.52 * s))

	local belt = makePart("Belt", Vector3.new(2.1 * s, 0.32 * s, 1.1 * s), cfg.accentColor, Enum.Material.Metal, model)
	weld(torso, belt, CFrame.new(0, -0.82 * s, 0))

	local pauldronL = makePart("PauldronL", Vector3.new(1.22 * s, 0.65 * s, 1.22 * s), cfg.accentColor, Enum.Material.Metal, model)
	local pauldronR = makePart("PauldronR", Vector3.new(1.22 * s, 0.65 * s, 1.22 * s), cfg.accentColor, Enum.Material.Metal, model)
	weld(leftArm, pauldronL, CFrame.new(0, 0.78 * s, 0))
	weld(rightArm, pauldronR, CFrame.new(0, 0.78 * s, 0))

	if cfg.cloakColor then
		local cloak = makePart("Cloak", Vector3.new(2.15 * s, 2.8 * s, 0.2 * s), cfg.cloakColor, Enum.Material.Fabric, model)
		weld(torso, cloak, CFrame.new(0, -0.45 * s, 0.62 * s) * CFrame.Angles(math.rad(8), 0, 0))
	end

	if cfg.hasCrown then
		local crown = makePart("Crown", Vector3.new(1.55 * s, 0.45 * s, 1.55 * s), cfg.accentColor, Enum.Material.Neon, model)
		weld(head, crown, CFrame.new(0, 0.78 * s, 0))
	end

	if cfg.weaponColor then
		local blade = makePart("NpcWeapon", Vector3.new(0.26 * s, 0.45 * s, 3.8 * s), cfg.weaponColor, Enum.Material.Neon, model)
		weld(rightArm, blade, CFrame.new(0, -0.95 * s, -1.85 * s))
	end

	-- Subtle Roblox Highlight rim for readability
	local hl = Instance.new("Highlight")
	hl.Name = "SkinHighlight"
	hl.FillTransparency = 0.92
	hl.OutlineTransparency = 0.35
	hl.OutlineColor = cfg.accentColor
	hl.FillColor = cfg.torsoColor
	hl.Parent = model

	-- Humanoid
	local hum = Instance.new("Humanoid")
	hum.MaxHealth = cfg.maxHp or 100
	hum.Health = hum.MaxHealth
	hum.WalkSpeed = cfg.walkSpeed or 14
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	hum.Parent = model

	-- Clean BillboardGui Nameplate
	local bb = Instance.new("BillboardGui")
	bb.Name = "Nameplate"
	bb.Size = UDim2.fromOffset(220, 48)
	bb.StudsOffset = Vector3.new(0, 1.8 * s + 1.2, 0)
	bb.AlwaysOnTop = true
	bb.MaxDistance = 85
	bb.Adornee = head
	bb.Parent = head

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Size = UDim2.new(1, 0, 0.45, 0)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Text = cfg.title
	titleLbl.TextColor3 = cfg.accentColor
	titleLbl.TextStrokeTransparency = 0.2
	titleLbl.Font = Enum.Font.GothamBold
	titleLbl.TextScaled = true
	titleLbl.Parent = bb

	local nameLbl = Instance.new("TextLabel")
	nameLbl.Position = UDim2.new(0, 0, 0.45, 0)
	nameLbl.Size = UDim2.new(1, 0, 0.55, 0)
	nameLbl.BackgroundTransparency = 1
	nameLbl.Text = cfg.name
	nameLbl.TextColor3 = if cfg.isBoss then Color3.fromRGB(255, 196, 86) else Color3.fromRGB(245, 246, 250)
	nameLbl.TextStrokeTransparency = 0.15
	nameLbl.Font = Enum.Font.GothamBlack
	nameLbl.TextScaled = true
	nameLbl.Parent = bb

	model.PrimaryPart = root
	return model
end

return NpcRigBuilder
