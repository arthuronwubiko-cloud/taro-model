--!strict
-- Blender-Free Procedural Roblox-Style 3D Zoan Transformation Builder
-- Applies chunky Blox-Fruits-inspired Hybrid/Beast overlays (horns, wings, tails, claws/paws,
-- layered scales/plates, glowing eyes & aura ribbons) onto any R15/R6 Roblox avatar cleanly.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Fruits = Shared:WaitForChild("Fruits")
local DevilFruitRegistry = require(Fruits:WaitForChild("DevilFruitRegistry"))

local ZoanRigBuilder = {}

local WINGED_ZOANS = {
	phoenix = true,
	falcon = true,
	pteranodon = true,
	azure_dragon = true,
}

local HORNED_OR_TUSKED = {
	azure_dragon = true,
	mammoth = true,
	elephant = true,
	bison = true,
	rhino = true,
	allosaurus = true,
	brachiosaurus = true,
	buddha = true,
}

local function addWeldPart(parent: Instance, anchor: BasePart, name: string, size: Vector3, offset: CFrame, color: Color3, material: Enum.Material): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = material
	p.CanCollide = false
	p.Massless = true
	p.CFrame = anchor.CFrame * offset
	p.Parent = parent

	local w = Instance.new("WeldConstraint")
	w.Part0 = anchor
	w.Part1 = p
	w.Parent = p
	return p
end

function ZoanRigBuilder.clearTransformation(character: Model)
	local old = character:FindFirstChild("TarosZoanOverlay")
	if old then
		old:Destroy()
	end
	local hl = character:FindFirstChild("ZoanHighlight")
	if hl then
		hl:Destroy()
	end
end

function ZoanRigBuilder.applyTransformation(character: Model, fruitId: string): boolean
	local def = DevilFruitRegistry.get(fruitId)
	if not def or def.family ~= "Zoan" then
		return false
	end

	ZoanRigBuilder.clearTransformation(character)

	local torso = (character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso")) :: BasePart?
	local head = character:FindFirstChild("Head") :: BasePart?
	local rHand = (character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm")) :: BasePart?
	local lHand = (character:FindFirstChild("LeftHand") or character:FindFirstChild("Left Arm")) :: BasePart?
	if not torso or not head then
		return false
	end

	local overlay = Instance.new("Model")
	overlay.Name = "TarosZoanOverlay"

	local isMythical = (def.rarity == "Mythical" or def.id == "buddha" or def.id == "phoenix")
	local mat = if def.id == "buddha" then Enum.Material.Metal else Enum.Material.SmoothPlastic
	local glowMat = Enum.Material.Neon

	-- Glowing Beast Eyes
	addWeldPart(overlay, head, "BeastEyeL", Vector3.new(0.22, 0.14, 0.08), CFrame.new(-0.24, 0.14, -0.58), def.accentColor, glowMat)
	addWeldPart(overlay, head, "BeastEyeR", Vector3.new(0.22, 0.14, 0.08), CFrame.new(0.24, 0.14, -0.58), def.accentColor, glowMat)

	-- Layered Chunky Shoulder Armor / Scales / Mane
	addWeldPart(overlay, torso, "ZoanShoulderL", Vector3.new(1.4, 1.0, 1.4), CFrame.new(-1.45, 0.65, 0), def.color, mat)
	addWeldPart(overlay, torso, "ZoanShoulderR", Vector3.new(1.4, 1.0, 1.4), CFrame.new(1.45, 0.65, 0), def.color, mat)
	addWeldPart(overlay, torso, "ZoanChestPlate", Vector3.new(2.2, 1.6, 1.3), CFrame.new(0, 0.1, 0), def.color, mat)

	-- Horns / Tusks / Golden Crown
	if HORNED_OR_TUSKED[def.id] then
		local hornColor = if def.id == "mammoth" or def.id == "elephant" then Color3.fromRGB(246, 240, 224) else def.accentColor
		addWeldPart(overlay, head, "HornL", Vector3.new(0.32, 1.35, 0.32), CFrame.new(-0.48, 0.72, -0.15) * CFrame.Angles(math.rad(-22), 0, math.rad(20)), hornColor, glowMat)
		addWeldPart(overlay, head, "HornR", Vector3.new(0.32, 1.35, 0.32), CFrame.new(0.48, 0.72, -0.15) * CFrame.Angles(math.rad(-22), 0, math.rad(-20)), hornColor, glowMat)
	end

	-- Articulated Winged Zoans (Phoenix, Falcon, Pteranodon, Azure Dragon)
	if WINGED_ZOANS[def.id] then
		local wingMat = if def.id == "phoenix" or def.id == "azure_dragon" then glowMat else mat
		addWeldPart(overlay, torso, "WingL", Vector3.new(4.2, 2.2, 0.32), CFrame.new(-2.4, 0.6, 0.85) * CFrame.Angles(0, math.rad(22), math.rad(14)), def.color, wingMat)
		addWeldPart(overlay, torso, "WingR", Vector3.new(4.2, 2.2, 0.32), CFrame.new(2.4, 0.6, 0.85) * CFrame.Angles(0, math.rad(-22), math.rad(-14)), def.color, wingMat)
	end

	-- Articulated Beast Tail
	if def.id ~= "buddha" and def.id ~= "human" then
		addWeldPart(overlay, torso, "TailBase", Vector3.new(0.55, 0.55, 2.4), CFrame.new(0, -0.75, 1.55) * CFrame.Angles(math.rad(-18), 0, 0), def.color, mat)
		addWeldPart(overlay, torso, "TailTip", Vector3.new(0.42, 0.42, 2.0), CFrame.new(0, -1.15, 3.2) * CFrame.Angles(math.rad(12), 0, 0), def.accentColor, if isMythical then glowMat else mat)
	end

	-- Claws/Talons vs. Heavy Paws/Palms on Hands
	local function attachHandGear(hand: BasePart?, side: string)
		if not hand then return end
		if def.m1Style == "ZoanClaw" then
			for i = -1, 1 do
				addWeldPart(overlay, hand, "Claw_" .. side .. tostring(i), Vector3.new(0.14, 0.14, 1.35), CFrame.new(i * 0.24, -0.25, -0.85), def.accentColor, glowMat)
			end
		else
			addWeldPart(overlay, hand, "HeavyPaw_" .. side, Vector3.new(1.25, 1.25, 1.25), CFrame.new(0, -0.2, 0), def.color, mat)
		end
	end
	attachHandGear(rHand, "R")
	attachHandGear(lHand, "L")

	-- Flowing Aura Highlight
	local hl = Instance.new("Highlight")
	hl.Name = "ZoanHighlight"
	hl.FillColor = def.color
	hl.OutlineColor = def.accentColor
	hl.FillTransparency = if def.id == "buddha" then 0.35 else 0.78
	hl.OutlineTransparency = 0.1
	hl.Parent = character

	overlay.Parent = character
	return true
end

return ZoanRigBuilder
