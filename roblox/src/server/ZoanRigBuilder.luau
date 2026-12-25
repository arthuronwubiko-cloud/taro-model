--!strict
-- Blender-Free Procedural Roblox-Style 3D Transformation Builder
--   * Zoan Form Toggle: "Base" | "Hybrid" | "FullBeast" with per-fruit ZOAN_PROFILES & R15/R6 scale restore
--   * Logia Elemental Weapon Limbs: LogiaSword, LogiaSpear, LogiaBigFist
--   * Busoshoku Haki Stage 1-5 Progressive Limb Coating (caches & restores OrigColor/OrigMat/OrigRefl)
--   * Pathway Sequence 4 Demigod & Sequence 1 Arch-Sequence Aura Rings/Ribbons
-- Strictly player-avatar transforms (ZERO wild world creatures/animals, ZERO Rock/Mud on BaseParts).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Fruits = Shared:WaitForChild("Fruits")
local DevilFruitRegistry = require(Fruits:WaitForChild("DevilFruitRegistry"))
local DevilFruitTypes = require(Fruits:WaitForChild("DevilFruitTypes"))

export type ZoanForm = "Base" | "Hybrid" | "FullBeast"

export type ZoanProfile = {
	hybridScale: number,
	beastScale: number,
	preservesWeapons: boolean?,
	m1ReachMult: number?,
	drBonus: number?,
	flightBoost: boolean?,
	regenMult: number?,
	speedMult: number?,
}

local ZoanRigBuilder = {}

ZoanRigBuilder.ZOAN_PROFILES = {
	buddha = { hybridScale = 1.65, beastScale = 3.2, preservesWeapons = true, m1ReachMult = 2.6, drBonus = 0.35 },
	mammoth = { hybridScale = 1.30, beastScale = 2.35, drBonus = 0.30 },
	azure_dragon = { hybridScale = 1.25, beastScale = 2.6, flightBoost = true },
	phoenix = { hybridScale = 1.15, beastScale = 1.9, flightBoost = true, regenMult = 1.35 },
	leopard = { hybridScale = 1.18, beastScale = 1.55, speedMult = 1.28 },
	allosaurus = { hybridScale = 1.22, beastScale = 2.1 },
	lion = { hybridScale = 1.18, beastScale = 1.65 },
	bison = { hybridScale = 1.25, beastScale = 2.0 },
} :: { [string]: ZoanProfile }

local DEFAULT_ZOAN_PROFILE: ZoanProfile = {
	hybridScale = 1.18,
	beastScale = 1.75,
	drBonus = 0.12,
}

local WINGED_ZOANS = {
	phoenix = true,
	falcon = true,
	pteranodon = true,
	azure_dragon = true,
}

local R15_SCALE_NAMES = { "BodyHeightScale", "BodyWidthScale", "BodyDepthScale", "HeadScale" }
local R6_PART_NAMES = { "Torso", "Head", "Left Arm", "Right Arm", "Left Leg", "Right Leg" }

local savedR15Scales: { [Model]: { [string]: number } } = setmetatable({}, { __mode = "k" }) :: any
local savedR6Sizes: { [Model]: { [string]: Vector3 } } = setmetatable({}, { __mode = "k" }) :: any
local savedHipHeight: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
local savedBusoParts: { [BasePart]: { color: Color3, material: Enum.Material, reflectance: number } } = setmetatable({}, { __mode = "k" }) :: any

local function hexToColor3(hex: string?): Color3
	if typeof(hex) ~= "string" then
		return Color3.fromRGB(168, 112, 255)
	end
	local clean = string.gsub(hex, "#", "")
	if #clean ~= 6 then
		return Color3.fromRGB(168, 112, 255)
	end
	local r = tonumber(string.sub(clean, 1, 2), 16) or 168
	local g = tonumber(string.sub(clean, 3, 4), 16) or 112
	local b = tonumber(string.sub(clean, 5, 6), 16) or 255
	return Color3.fromRGB(r, g, b)
end

local function addWeldPart(
	parent: Instance,
	anchor: BasePart,
	name: string,
	size: Vector3,
	offset: CFrame,
	color: Color3,
	material: Enum.Material,
	shape: Enum.PartType?,
	isWedge: boolean?
): BasePart
	local p: BasePart
	if isWedge then
		p = Instance.new("WedgePart")
	else
		local bp = Instance.new("Part")
		if shape then bp.Shape = shape end
		p = bp
	end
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

local function restoreCharacterScale(character: Model)
	local hum = character:FindFirstChildOfClass("Humanoid")
	local r15 = savedR15Scales[character]
	if hum and r15 then
		for name, val in pairs(r15) do
			local nv = hum:FindFirstChild(name)
			if nv and nv:IsA("NumberValue") then
				nv.Value = val
			end
		end
		savedR15Scales[character] = nil
	end

	local r6 = savedR6Sizes[character]
	if r6 then
		for name, origSize in pairs(r6) do
			local part = character:FindFirstChild(name)
			if part and part:IsA("BasePart") then
				part.Size = origSize
			end
		end
		savedR6Sizes[character] = nil
	end

	local hh = savedHipHeight[character]
	if hum and hh ~= nil then
		hum.HipHeight = hh
		savedHipHeight[character] = nil
	end
end

local function applyCharacterScale(character: Model, scaleMult: number)
	if math.abs(scaleMult - 1.0) < 0.02 then
		restoreCharacterScale(character)
		return
	end
	local hum = character:FindFirstChildOfClass("Humanoid")
	if not hum then return end

	if savedHipHeight[character] == nil then
		savedHipHeight[character] = hum.HipHeight
	end

	-- Prefer R15 Humanoid scale NumberValues when present
	local hasR15 = false
	for _, sName in ipairs(R15_SCALE_NAMES) do
		local nv = hum:FindFirstChild(sName)
		if nv and nv:IsA("NumberValue") then
			hasR15 = true
			if not savedR15Scales[character] then
				savedR15Scales[character] = {}
			end
			if savedR15Scales[character][sName] == nil then
				savedR15Scales[character][sName] = nv.Value
			end
			nv.Value = savedR15Scales[character][sName] * scaleMult
		end
	end

	if not hasR15 then
		-- R6 fallback: scale core parts gently & bump HipHeight
		if not savedR6Sizes[character] then
			savedR6Sizes[character] = {}
		end
		for _, pName in ipairs(R6_PART_NAMES) do
			local part = character:FindFirstChild(pName)
			if part and part:IsA("BasePart") then
				if savedR6Sizes[character][pName] == nil then
					savedR6Sizes[character][pName] = part.Size
				end
				part.Size = savedR6Sizes[character][pName] * scaleMult
			end
		end
		hum.HipHeight = (savedHipHeight[character] or 0) + (scaleMult - 1.0) * 2.1
	end
end

function ZoanRigBuilder.getProfile(fruitId: string): ZoanProfile
	return ZoanRigBuilder.ZOAN_PROFILES[fruitId] or DEFAULT_ZOAN_PROFILE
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
	restoreCharacterScale(character)
	character:SetAttribute("ZoanForm", "Base")
end

function ZoanRigBuilder.applyTransformation(character: Model, fruitId: string, form: ZoanForm?): boolean
	local targetForm: ZoanForm = form or "Hybrid"
	if targetForm == "Base" then
		ZoanRigBuilder.clearTransformation(character)
		return true
	end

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

	local profile = ZoanRigBuilder.getProfile(def.id)
	local isFullBeast = (targetForm == "FullBeast")
	local scaleMult = if isFullBeast then profile.beastScale else profile.hybridScale
	applyCharacterScale(character, scaleMult)
	character:SetAttribute("ZoanForm", targetForm)

	local overlay = Instance.new("Model")
	overlay.Name = "TarosZoanOverlay"

	local isMythical = (def.rarity == "Mythical" or def.id == "buddha" or def.id == "phoenix")
	local mat = if def.id == "buddha" then Enum.Material.Metal else Enum.Material.SmoothPlastic
	local glowMat = Enum.Material.Neon
	local g = if isFullBeast then 1.25 else 1.0 -- overlay geometry emphasis

	-- Glowing Beast Eyes
	addWeldPart(overlay, head, "BeastEyeL", Vector3.new(0.22 * g, 0.14 * g, 0.08), CFrame.new(-0.24, 0.14, -0.58), def.accentColor, glowMat)
	addWeldPart(overlay, head, "BeastEyeR", Vector3.new(0.22 * g, 0.14 * g, 0.08), CFrame.new(0.24, 0.14, -0.58), def.accentColor, glowMat)

	-- Layered Chunky Shoulder Armor / Scales
	local shL = addWeldPart(overlay, torso, "ZoanShoulderL", Vector3.new(1.4 * g, 0.95 * g, 1.4 * g), CFrame.new(-1.45, 0.65, 0) * CFrame.Angles(0, 0, math.rad(14)), def.color, mat)
	local shR = addWeldPart(overlay, torso, "ZoanShoulderR", Vector3.new(1.4 * g, 0.95 * g, 1.4 * g), CFrame.new(1.45, 0.65, 0) * CFrame.Angles(0, 0, math.rad(-14)), def.color, mat)
	local chest = addWeldPart(overlay, torso, "ZoanChestPlate", Vector3.new(2.2 * g, 1.6 * g, 1.3 * g), CFrame.new(0, 0.1, 0), def.color, mat)
	if def.id == "buddha" then
		shL.Reflectance = 0.35
		shR.Reflectance = 0.35
		chest.Reflectance = 0.35
	end

	-- Per-fruit signature silhouettes
	if def.id == "buddha" then
		-- Floating golden halo ring behind torso
		local haloPivot = addWeldPart(overlay, torso, "BuddhaHaloPivot", Vector3.new(0.1, 0.1, 0.1), CFrame.new(0, 0.7, 1.15), def.accentColor, mat)
		haloPivot.Transparency = 1
		local rad = 1.95 * g
		for i = 1, 10 do
			local ang = ((i - 1) / 10) * math.pi * 2
			addWeldPart(overlay, haloPivot, "BuddhaHalo_" .. tostring(i), Vector3.new(1.25 * g, 0.16 * g, 0.16 * g), CFrame.new(math.cos(ang) * rad, math.sin(ang) * rad, 0) * CFrame.Angles(0, 0, ang + math.pi * 0.5), def.accentColor, glowMat)
		end
	elseif def.id == "mammoth" then
		local tuskColor = Color3.fromRGB(246, 240, 224)
		addWeldPart(overlay, head, "TuskL", Vector3.new(0.32 * g, 1.75 * g, 0.32 * g), CFrame.new(-0.62, -0.35, -0.95) * CFrame.Angles(math.rad(-68), 0, math.rad(16)), tuskColor, Enum.Material.SmoothPlastic)
		addWeldPart(overlay, head, "TuskR", Vector3.new(0.32 * g, 1.75 * g, 0.32 * g), CFrame.new(0.62, -0.35, -0.95) * CFrame.Angles(math.rad(-68), 0, math.rad(-16)), tuskColor, Enum.Material.SmoothPlastic)
		addWeldPart(overlay, head, "TrunkBase", Vector3.new(0.55 * g, 0.55 * g, 1.35 * g), CFrame.new(0, -0.22, -1.05) * CFrame.Angles(math.rad(18), 0, 0), def.color, mat)
		addWeldPart(overlay, head, "TrunkTip", Vector3.new(0.42 * g, 0.42 * g, 1.15 * g), CFrame.new(0, -0.78, -1.65) * CFrame.Angles(math.rad(48), 0, 0), def.color, mat)
	elseif def.id == "azure_dragon" then
		addWeldPart(overlay, head, "AntlerL", Vector3.new(0.24 * g, 1.75 * g, 0.24 * g), CFrame.new(-0.5, 0.85, 0.1) * CFrame.Angles(math.rad(-26), 0, math.rad(28)), def.accentColor, glowMat)
		addWeldPart(overlay, head, "AntlerR", Vector3.new(0.24 * g, 1.75 * g, 0.24 * g), CFrame.new(0.5, 0.85, 0.1) * CFrame.Angles(math.rad(-26), 0, math.rad(-28)), def.accentColor, glowMat)
		for i = 1, 3 do
			addWeldPart(overlay, torso, "SpineScale_" .. tostring(i), Vector3.new(0.24, 0.58 * g, 0.48), CFrame.new(0, 0.7 - i * 0.55, 0.72), def.accentColor, glowMat, nil, true)
		end
	elseif def.id == "phoenix" then
		addWeldPart(overlay, head, "CrestPlume", Vector3.new(0.26 * g, 1.15 * g, 0.9 * g), CFrame.new(0, 0.85, 0.25) * CFrame.Angles(math.rad(-24), 0, 0), def.accentColor, glowMat, nil, true)
		local ember = Instance.new("ParticleEmitter")
		ember.Name = "PhoenixEmbers"
		ember.Rate = 10
		ember.Lifetime = NumberRange.new(0.5, 1.0)
		ember.Speed = NumberRange.new(2, 4)
		ember.Color = ColorSequence.new(def.color, def.accentColor)
		ember.Size = NumberSequence.new(0.35, 0.05)
		ember.LightEmission = 0.8
		ember.Parent = torso
	elseif def.id == "lion" then
		-- 8 angled wedge radial mane
		for i = 1, 8 do
			local ang = ((i - 1) / 8) * math.pi * 2
			addWeldPart(overlay, head, "ManeSpike_" .. tostring(i), Vector3.new(0.55 * g, 0.85 * g, 0.55 * g), CFrame.new(math.cos(ang) * 0.82 * g, math.sin(ang) * 0.82 * g, 0.15) * CFrame.Angles(0, 0, ang - math.pi * 0.5), def.accentColor, mat, nil, true)
		end
	elseif def.id == "allosaurus" then
		addWeldPart(overlay, head, "DinoCrest", Vector3.new(0.34 * g, 0.52 * g, 1.35 * g), CFrame.new(0, 0.72, -0.15), def.accentColor, mat, nil, true)
		addWeldPart(overlay, head, "JawVisor", Vector3.new(1.38 * g, 0.42 * g, 1.15 * g), CFrame.new(0, -0.35, -0.35), def.color, Enum.Material.Metal)
	elseif def.id == "bison" then
		addWeldPart(overlay, torso, "ShoulderHump", Vector3.new(2.55 * g, 1.15 * g, 1.55 * g), CFrame.new(0, 0.65, 0.15), def.color, mat)
		addWeldPart(overlay, head, "BisonHornL", Vector3.new(0.28 * g, 1.15 * g, 0.28 * g), CFrame.new(-0.78, 0.45, -0.3) * CFrame.Angles(math.rad(-48), 0, math.rad(42)), Color3.fromRGB(238, 228, 206), Enum.Material.SmoothPlastic)
		addWeldPart(overlay, head, "BisonHornR", Vector3.new(0.28 * g, 1.15 * g, 0.28 * g), CFrame.new(0.78, 0.45, -0.3) * CFrame.Angles(math.rad(-48), 0, math.rad(-42)), Color3.fromRGB(238, 228, 206), Enum.Material.SmoothPlastic)
	end

	-- Articulated Winged Zoans (Phoenix, Falcon, Pteranodon, Azure Dragon)
	if WINGED_ZOANS[def.id] then
		local wingMat = if def.id == "phoenix" or def.id == "azure_dragon" then glowMat else mat
		local span = if isFullBeast then 5.2 else 4.0
		addWeldPart(overlay, torso, "WingL", Vector3.new(span, 2.2 * g, 0.32), CFrame.new(-span * 0.55, 0.6, 0.85) * CFrame.Angles(0, math.rad(22), math.rad(14)), def.color, wingMat)
		addWeldPart(overlay, torso, "WingR", Vector3.new(span, 2.2 * g, 0.32), CFrame.new(span * 0.55, 0.6, 0.85) * CFrame.Angles(0, math.rad(-22), math.rad(-14)), def.color, wingMat)
	end

	-- Articulated Beast Tail
	if def.id ~= "buddha" and def.id ~= "human" then
		local tailLen = if def.id == "leopard" or def.id == "allosaurus" then 2.8 else 2.2
		addWeldPart(overlay, torso, "TailBase", Vector3.new(0.55 * g, 0.55 * g, tailLen), CFrame.new(0, -0.75, 1.55) * CFrame.Angles(math.rad(-18), 0, 0), def.color, mat)
		addWeldPart(overlay, torso, "TailTip", Vector3.new(0.42 * g, 0.42 * g, tailLen * 0.82), CFrame.new(0, -1.15, 3.2) * CFrame.Angles(math.rad(12), 0, 0), def.accentColor, if isMythical then glowMat else mat)
	end

	-- Claws/Talons vs. Heavy Paws/Palms on Hands
	local function attachHandGear(hand: BasePart?, side: string)
		if not hand then return end
		if def.m1Style == "ZoanClaw" then
			for i = -1, 1 do
				addWeldPart(overlay, hand, "Claw_" .. side .. tostring(i), Vector3.new(0.14 * g, 0.14 * g, 1.35 * g), CFrame.new(i * 0.24, -0.25, -0.85), def.accentColor, glowMat)
			end
		else
			addWeldPart(overlay, hand, "HeavyPaw_" .. side, Vector3.new(1.25 * g, 1.25 * g, 1.25 * g), CFrame.new(0, -0.2, 0), def.color, mat)
		end
	end
	attachHandGear(rHand, "R")
	attachHandGear(lHand, "L")

	-- Flowing Aura Highlight
	local hl = Instance.new("Highlight")
	hl.Name = "ZoanHighlight"
	hl.FillColor = def.color
	hl.OutlineColor = def.accentColor
	hl.FillTransparency = if def.id == "buddha" then 0.35 else (if isFullBeast then 0.68 else 0.80)
	hl.OutlineTransparency = 0.08
	hl.DepthMode = Enum.HighlightDepthMode.Occluded
	hl.Parent = character

	overlay.Parent = character
	return true
end

function ZoanRigBuilder.clearLogiaWeaponLimb(character: Model)
	local old = character:FindFirstChild("TarosLogiaWeaponLimb")
	if old then
		old:Destroy()
	end
end

function ZoanRigBuilder.applyLogiaWeaponLimb(character: Model, fruitDef: DevilFruitTypes.DevilFruitDef?): boolean
	ZoanRigBuilder.clearLogiaWeaponLimb(character)
	if not fruitDef or fruitDef.family ~= "Logia" then
		return false
	end
	local style = fruitDef.m1Style
	if style ~= "LogiaSword" and style ~= "LogiaSpear" and style ~= "LogiaBigFist" then
		return false
	end

	local rHand = (character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm")) :: BasePart?
	local lHand = (character:FindFirstChild("LeftHand") or character:FindFirstChild("Left Arm")) :: BasePart?
	if not rHand then
		return false
	end

	local model = Instance.new("Model")
	model.Name = "TarosLogiaWeaponLimb"

	if style == "LogiaSword" then
		local core = addWeldPart(model, rHand, "LogiaBladeCore", Vector3.new(0.16, 0.34, 4.2), CFrame.new(0, -0.2, -2.5), Color3.new(1, 1, 1), Enum.Material.Neon)
		local sheath = addWeldPart(model, rHand, "LogiaBladeSheath", Vector3.new(0.28, 0.56, 4.6), CFrame.new(0, -0.2, -2.65), fruitDef.color, Enum.Material.Neon)
		sheath.Transparency = 0.38
		addWeldPart(model, core, "LogiaBladeTip", Vector3.new(0.24, 0.52, 1.1), CFrame.new(0, 0, -2.65) * CFrame.Angles(0, math.rad(180), 0), fruitDef.accentColor, Enum.Material.Neon, nil, true)
	elseif style == "LogiaSpear" then
		addWeldPart(model, rHand, "LogiaSpearShaft", Vector3.new(0.22, 0.22, 6.2), CFrame.new(0, -0.2, -2.4), fruitDef.color, Enum.Material.Neon)
		addWeldPart(model, rHand, "LogiaSpearHead", Vector3.new(0.32, 0.72, 1.65), CFrame.new(0, -0.2, -5.85) * CFrame.Angles(0, math.rad(180), 0), fruitDef.accentColor, Enum.Material.Neon, nil, true)
	elseif style == "LogiaBigFist" then
		for _, pair in ipairs({ { rHand, "R" }, { lHand, "L" } }) do
			local hand = pair[1] :: BasePart?
			if hand then
				local fist = addWeldPart(model, hand, "LogiaBigFist_" .. (pair[2] :: string), Vector3.new(2.1, 2.1, 2.1), CFrame.new(0, -0.45, -0.2), fruitDef.color, Enum.Material.Neon, Enum.PartType.Ball)
				fist.Transparency = 0.2
				addWeldPart(model, hand, "LogiaWristRing_" .. (pair[2] :: string), Vector3.new(0.35, 1.65, 1.65), CFrame.new(0, 0.15, 0) * CFrame.Angles(0, 0, math.rad(90)), fruitDef.accentColor, Enum.Material.Neon, Enum.PartType.Cylinder)
				local emitter = Instance.new("ParticleEmitter")
				emitter.Rate = 8
				emitter.Lifetime = NumberRange.new(0.35, 0.7)
				emitter.Speed = NumberRange.new(1, 3)
				emitter.Color = ColorSequence.new(fruitDef.color, fruitDef.accentColor)
				emitter.Size = NumberSequence.new(0.3, 0.05)
				emitter.LightEmission = 0.8
				emitter.Parent = fist
			end
		end
	end

	model.Parent = character
	return true
end

local function getBusoLimbNames(stage: number): { string }
	local out: { string } = {}
	if stage >= 1 then
		for _, n in ipairs({ "LeftHand", "RightHand" }) do table.insert(out, n) end
	end
	if stage >= 2 then
		for _, n in ipairs({ "LeftLowerArm", "RightLowerArm", "LeftUpperArm", "RightUpperArm", "Left Arm", "Right Arm", "LeftFoot", "RightFoot", "LeftLowerLeg", "RightLowerLeg" }) do
			table.insert(out, n)
		end
	end
	if stage >= 3 then
		for _, n in ipairs({ "LeftUpperLeg", "RightUpperLeg", "Left Leg", "Right Leg" }) do
			table.insert(out, n)
		end
	end
	if stage >= 4 then
		for _, n in ipairs({ "LowerTorso", "UpperTorso", "Torso" }) do
			table.insert(out, n)
		end
	end
	if stage >= 5 then
		table.insert(out, "Head")
	end
	return out
end

local function restoreBusoPart(part: BasePart)
	local cached = savedBusoParts[part]
	if cached then
		part.Color = cached.color
		part.Material = cached.material
		part.Reflectance = cached.reflectance
		savedBusoParts[part] = nil
	end
end

function ZoanRigBuilder.applyBusoCoating(character: Model, stage: number, auraColor: Color3?)
	-- First restore any previously coated parts so toggling off / downgrading is always clean
	for _, child in ipairs(character:GetChildren()) do
		if child:IsA("BasePart") then
			restoreBusoPart(child)
		end
	end

	local oldRim = character:FindFirstChild("TarosBusoStage5Rim")
	if oldRim then oldRim:Destroy() end

	if stage <= 0 then
		return
	end

	local clamped = math.clamp(math.floor(stage), 1, 5)
	local baseColor = auraColor or Color3.fromRGB(22, 18, 32)
	local coatColor = Color3.fromRGB(22, 18, 32):Lerp(baseColor, 0.35)
	local targets: { [string]: boolean } = {}
	for _, n in ipairs(getBusoLimbNames(clamped)) do
		targets[n] = true
	end

	for _, child in ipairs(character:GetChildren()) do
		if child:IsA("BasePart") and targets[child.Name] then
			if not savedBusoParts[child] then
				savedBusoParts[child] = {
					color = child.Color,
					material = child.Material,
					reflectance = child.Reflectance,
				}
			end
			child.Color = coatColor
			child.Material = Enum.Material.Metal
			child.Reflectance = 0.25
		end
	end

	if clamped >= 5 then
		local rim = Instance.new("Highlight")
		rim.Name = "TarosBusoStage5Rim"
		rim.DepthMode = Enum.HighlightDepthMode.Occluded
		rim.FillColor = coatColor
		rim.FillTransparency = 0.72
		rim.OutlineColor = baseColor
		rim.OutlineTransparency = 0.05
		rim.Parent = character
	end
end

function ZoanRigBuilder.applyPathwayAura(character: Model, sequenceNum: number?, hexColor: string?)
	local old = character:FindFirstChild("TarosPathwayAura")
	if old then old:Destroy() end

	if not sequenceNum or sequenceNum > 4 then
		return
	end

	local torso = (character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso")) :: BasePart?
	if not torso then return end

	local col = hexToColor3(hexColor)
	local model = Instance.new("Model")
	model.Name = "TarosPathwayAura"

	-- Seq 4 Demigod: floating back ring + subtle ascending rune motes
	local isArch = (sequenceNum == 1)
	local ringCount = if isArch then 3 else 1
	local ringRadii = if isArch then { 1.65, 2.35, 3.05 } else { 1.95 }
	local segs = 12
	for rIdx = 1, ringCount do
		local rad = ringRadii[rIdx]
		local tilt = if isArch then math.rad((rIdx - 2) * 24) else math.rad(12)
		local pivot = addWeldPart(model, torso, "PathwayHaloPivot_" .. tostring(rIdx), Vector3.new(0.1, 0.1, 0.1), CFrame.new(0, 0.55, 1.05 + rIdx * 0.18) * CFrame.Angles(tilt, 0, math.rad(rIdx * 15)), col, Enum.Material.SmoothPlastic)
		pivot.Transparency = 1
		local segLen = (2 * math.pi * rad / segs) * 1.12
		for i = 1, segs do
			local ang = ((i - 1) / segs) * math.pi * 2
			local seg = addWeldPart(model, pivot, "HaloSeg_" .. tostring(rIdx) .. "_" .. tostring(i), Vector3.new(segLen, 0.09, 0.09), CFrame.new(math.cos(ang) * rad, math.sin(ang) * rad, 0) * CFrame.Angles(0, 0, ang + math.pi * 0.5), col, Enum.Material.Neon)
			seg.Transparency = if rIdx == 1 then 0.15 else 0.35
		end
	end

	local motes = Instance.new("ParticleEmitter")
	motes.Name = "PathwayRuneMotes"
	motes.Rate = if isArch then 12 else 6
	motes.Lifetime = NumberRange.new(0.8, 1.5)
	motes.Speed = NumberRange.new(1.5, 3.2)
	motes.Color = ColorSequence.new(col)
	motes.Size = NumberSequence.new(0.24, 0.04)
	motes.LightEmission = 0.85
	motes.Parent = torso

	if isArch then
		-- Seq 1 Arch-Sequence vertical shoulder Trail ribbons & subtle PointLight
		for _, side in ipairs({ -1.3, 1.3 }) do
			local a0 = Instance.new("Attachment")
			a0.Position = Vector3.new(side, 0.8, 0.4)
			a0.Parent = torso
			local a1 = Instance.new("Attachment")
			a1.Position = Vector3.new(side, -0.8, 0.4)
			a1.Parent = torso
			local tr = Instance.new("Trail")
			tr.Attachment0 = a0
			tr.Attachment1 = a1
			tr.Lifetime = 0.5
			tr.LightEmission = 0.9
			tr.Color = ColorSequence.new(col)
			tr.Transparency = NumberSequence.new(0.35, 1.0)
			tr.Parent = torso
		end

		local pl = Instance.new("PointLight")
		pl.Name = "ArchSequenceLight"
		pl.Color = col
		pl.Brightness = 0.9
		pl.Range = 14
		pl.Parent = torso
	end

	model.Parent = character
end

return ZoanRigBuilder
