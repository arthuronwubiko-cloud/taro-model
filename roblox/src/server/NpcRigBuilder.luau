--!strict
-- Builds Roblox-native R6-style Humanoid NPC / Enemy / Boss rigs with custom Legends of the Taros skins
-- Boss rigs (isBoss == true) use layered metallic armor, 3-strip coats/capes, distinct headgear,
-- multi-part oversized weapons (1.6x-2.2x), glowing eye visors (Phase 2 red shift), aura Trail ribbons,
-- and a subtle ground rune ring. Strictly 100% humanoid; ZERO Rock/Mud materials on BaseParts.

export type BossArchetype = "Sentinel" | "Duelist" | "Magister" | "Colossus" | "Monarch"
export type BossWeaponType = "Greatsword" | "Katana" | "Halberd" | "TwinBlade" | "Staff" | "Scepter"
export type BossHeadgear = "Crown" | "Halo" | "VisorHelm" | "Tricorne" | "ConicalHat" | "Hood"
export type BossCoatStyle = "AdmiralCoat" | "Mantle" | "SplitCape" | "Trenchcoat"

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
	archetype: BossArchetype?,
	bossWeaponType: BossWeaponType?,
	headgear: BossHeadgear?,
	coatStyle: BossCoatStyle?,
	bossWeaponScale: number?,
}

local NpcRigBuilder = {}

local PHASE2_EYE_COLOR = Color3.fromRGB(255, 40, 56) -- #FF2838

local ARCHETYPE_CYCLE: { BossArchetype } = { "Sentinel", "Duelist", "Magister", "Colossus", "Monarch" }
local ARCHETYPE_PRESETS: { [BossArchetype]: { weapon: BossWeaponType, headgear: BossHeadgear, coat: BossCoatStyle, weaponScale: number } } = {
	Sentinel = { weapon = "Halberd", headgear = "VisorHelm", coat = "AdmiralCoat", weaponScale = 1.95 },
	Duelist = { weapon = "Katana", headgear = "ConicalHat", coat = "SplitCape", weaponScale = 1.85 },
	Magister = { weapon = "Staff", headgear = "Halo", coat = "Mantle", weaponScale = 1.75 },
	Colossus = { weapon = "Greatsword", headgear = "Hood", coat = "Trenchcoat", weaponScale = 2.15 },
	Monarch = { weapon = "Scepter", headgear = "Crown", coat = "AdmiralCoat", weaponScale = 1.9 },
}

local function makePart(name: string, size: Vector3, color: Color3, material: Enum.Material, parent: Instance): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = material
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CanCollide = false
	p.Massless = true
	p.Parent = parent
	return p
end

local function makeWedge(name: string, size: Vector3, color: Color3, material: Enum.Material, parent: Instance): WedgePart
	local p = Instance.new("WedgePart")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = material
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CanCollide = false
	p.Massless = true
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

local function pickArchetype(cfg: NpcSkinConfig): BossArchetype
	if cfg.archetype then
		return cfg.archetype
	end
	local hash = 0
	for i = 1, #cfg.name do
		hash += string.byte(cfg.name, i) * (i % 7 + 1)
	end
	return ARCHETYPE_CYCLE[(hash % #ARCHETYPE_CYCLE) + 1]
end

local function buildBeveledPauldron(model: Model, arm: BasePart, sideName: string, sideSign: number, s: number, armorColor: Color3, accentColor: Color3)
	-- Base plate angled ±18°
	local base = makePart("Pauldron" .. sideName .. "_Base", Vector3.new(1.38 * s, 0.56 * s, 1.38 * s), armorColor, Enum.Material.Metal, model)
	base.Reflectance = 0.25
	weld(arm, base, CFrame.new(sideSign * 0.14 * s, 0.80 * s, 0) * CFrame.Angles(0, 0, math.rad(-sideSign * 18)))

	-- Upper stacked bevel plate
	local cap = makeWedge("Pauldron" .. sideName .. "_Cap", Vector3.new(1.42 * s, 0.42 * s, 1.18 * s), accentColor, Enum.Material.Metal, model)
	cap.Reflectance = 0.25
	weld(arm, cap, CFrame.new(sideSign * 0.28 * s, 1.10 * s, 0) * CFrame.Angles(0, math.rad(sideSign * 90), math.rad(-sideSign * 18)))

	-- Trim ridge
	local trim = makePart("Pauldron" .. sideName .. "_Trim", Vector3.new(1.44 * s, 0.12 * s, 1.44 * s), accentColor, Enum.Material.Neon, model)
	trim.Transparency = 0.2
	weld(arm, trim, CFrame.new(sideSign * 0.16 * s, 0.58 * s, 0) * CFrame.Angles(0, 0, math.rad(-sideSign * 18)))
end

local function buildCoatStrips(model: Model, torso: BasePart, s: number, coatColor: Color3, accentColor: Color3, coatStyle: BossCoatStyle)
	-- Upper mantle collar
	local mantle = makePart("CoatMantle", Vector3.new(2.45 * s, 0.58 * s, 1.28 * s), coatColor, Enum.Material.Fabric, model)
	weld(torso, mantle, CFrame.new(0, 0.72 * s, 0.16 * s))

	local mantleTrim = makePart("CoatMantleTrim", Vector3.new(2.50 * s, 0.12 * s, 1.32 * s), accentColor, Enum.Material.Metal, model)
	mantleTrim.Reflectance = 0.25
	weld(torso, mantleTrim, CFrame.new(0, 0.96 * s, 0.16 * s))

	if coatStyle == "AdmiralCoat" or coatStyle == "SplitCape" then
		-- 3 articulated trailing strips (center + left + right)
		local stripHeights = if coatStyle == "AdmiralCoat" then { 2.65, 2.95, 2.65 } else { 2.35, 3.15, 2.35 }
		local stripOffsets = { -0.78, 0, 0.78 }
		local stripYaws = { math.rad(8), 0, math.rad(-8) }
		for i = 1, 3 do
			local h = stripHeights[i] * s
			local w = (if i == 2 then 0.88 else 0.72) * s
			local strip = makePart("CoatStrip_" .. tostring(i), Vector3.new(w, h, 0.16 * s), coatColor, Enum.Material.Fabric, model)
			strip:SetAttribute("SwayStripIndex", i)
			weld(torso, strip, CFrame.new(stripOffsets[i] * s, 0.45 * s - h * 0.5, 0.66 * s) * CFrame.Angles(math.rad(10 + i % 2 * 3), stripYaws[i], 0))

			local hem = makePart("CoatHem_" .. tostring(i), Vector3.new(w + 0.04 * s, 0.14 * s, 0.19 * s), accentColor, Enum.Material.Metal, model)
			hem.Reflectance = 0.22
			weld(strip, hem, CFrame.new(0, -h * 0.48, 0))
		end
	elseif coatStyle == "Trenchcoat" then
		for i = 1, 3 do
			local ox = (i - 2) * 0.76 * s
			local panel = makePart("CoatStrip_" .. tostring(i), Vector3.new(0.76 * s, 2.75 * s, 0.2 * s), coatColor, Enum.Material.Fabric, model)
			panel:SetAttribute("SwayStripIndex", i)
			weld(torso, panel, CFrame.new(ox, -0.88 * s, 0.62 * s) * CFrame.Angles(math.rad(8), 0, 0))
		end
	else
		-- Mantle: wide flowing shoulder cape split in 3
		for i = 1, 3 do
			local ox = (i - 2) * 0.86 * s
			local h = (if i == 2 then 3.1 else 2.5) * s
			local strip = makePart("CoatStrip_" .. tostring(i), Vector3.new(0.84 * s, h, 0.14 * s), coatColor, Enum.Material.Fabric, model)
			strip:SetAttribute("SwayStripIndex", i)
			weld(torso, strip, CFrame.new(ox, 0.3 * s - h * 0.5, 0.70 * s) * CFrame.Angles(math.rad(14), math.rad((2 - i) * 7), 0))
		end
	end
end

local function buildHeadgear(model: Model, head: BasePart, s: number, headgear: BossHeadgear, armorColor: Color3, accentColor: Color3, eyeColor: Color3)
	if headgear == "Crown" then
		local ring = makePart("CrownRing", Vector3.new(1.56 * s, 0.34 * s, 1.56 * s), accentColor, Enum.Material.Metal, model)
		ring.Reflectance = 0.32
		weld(head, ring, CFrame.new(0, 0.74 * s, 0))
		for i = 1, 5 do
			local ang = ((i - 1) / 5) * math.pi * 2
			local spike = makeWedge("CrownSpike_" .. tostring(i), Vector3.new(0.24 * s, 0.56 * s, 0.24 * s), accentColor, Enum.Material.Neon, model)
			weld(head, spike, CFrame.new(math.cos(ang) * 0.68 * s, 1.08 * s, math.sin(ang) * 0.68 * s) * CFrame.Angles(0, -ang + math.pi * 0.5, 0))
		end
	elseif headgear == "Halo" then
		-- 12-segment neon halo ring tilted behind the head
		local haloPivot = makePart("HaloPivot", Vector3.new(0.1, 0.1, 0.1), accentColor, Enum.Material.SmoothPlastic, model)
		haloPivot.Transparency = 1
		weld(head, haloPivot, CFrame.new(0, 0.65 * s, 0.78 * s) * CFrame.Angles(math.rad(18), 0, 0))
		local radius = 1.25 * s
		local segCount = 12
		for i = 1, segCount do
			local ang = ((i - 1) / segCount) * math.pi * 2
			local segLen = (2 * math.pi * radius / segCount) * 1.12
			local seg = makePart("HaloSeg_" .. tostring(i), Vector3.new(segLen, 0.12 * s, 0.12 * s), accentColor, Enum.Material.Neon, model)
			weld(haloPivot, seg, CFrame.new(math.cos(ang) * radius, math.sin(ang) * radius, 0) * CFrame.Angles(0, 0, ang + math.pi * 0.5))
		end
	elseif headgear == "VisorHelm" then
		local dome = makePart("HelmDome", Vector3.new(1.52 * s, 0.68 * s, 1.52 * s), armorColor, Enum.Material.Metal, model)
		dome.Reflectance = 0.28
		weld(head, dome, CFrame.new(0, 0.52 * s, 0))
		local crest = makeWedge("HelmCrest", Vector3.new(0.24 * s, 0.58 * s, 1.48 * s), accentColor, Enum.Material.Metal, model)
		crest.Reflectance = 0.28
		weld(head, crest, CFrame.new(0, 0.96 * s, 0.08 * s))
		local cheekL = makePart("HelmCheekL", Vector3.new(0.22 * s, 0.74 * s, 0.85 * s), armorColor, Enum.Material.Metal, model)
		local cheekR = makePart("HelmCheekR", Vector3.new(0.22 * s, 0.74 * s, 0.85 * s), armorColor, Enum.Material.Metal, model)
		cheekL.Reflectance = 0.25
		cheekR.Reflectance = 0.25
		weld(head, cheekL, CFrame.new(-0.72 * s, -0.04 * s, -0.22 * s) * CFrame.Angles(0, math.rad(12), 0))
		weld(head, cheekR, CFrame.new(0.72 * s, -0.04 * s, -0.22 * s) * CFrame.Angles(0, math.rad(-12), 0))
		local visorBar = makePart("VisorBar", Vector3.new(1.16 * s, 0.14 * s, 0.1 * s), eyeColor, Enum.Material.Neon, model)
		weld(head, visorBar, CFrame.new(0, 0.14 * s, -0.68 * s))
	elseif headgear == "Tricorne" then
		local brim = makePart("TricorneBrim", Vector3.new(2.25 * s, 0.18 * s, 2.05 * s), armorColor, Enum.Material.Fabric, model)
		weld(head, brim, CFrame.new(0, 0.62 * s, -0.08 * s))
		local crown = makePart("TricorneCrown", Vector3.new(1.45 * s, 0.52 * s, 1.38 * s), armorColor, Enum.Material.Fabric, model)
		weld(head, crown, CFrame.new(0, 0.88 * s, 0))
		local band = makePart("TricorneBand", Vector3.new(1.52 * s, 0.14 * s, 1.44 * s), accentColor, Enum.Material.Metal, model)
		band.Reflectance = 0.28
		weld(head, band, CFrame.new(0, 0.72 * s, 0))
	elseif headgear == "ConicalHat" then
		local brim = makePart("ConicalBrim", Vector3.new(2.9 * s, 0.14 * s, 2.9 * s), armorColor, Enum.Material.Wood, model)
		brim.Shape = Enum.PartType.Cylinder
		weld(head, brim, CFrame.new(0, 0.62 * s, 0) * CFrame.Angles(0, 0, math.rad(90)))
		local mid = makePart("ConicalMid", Vector3.new(2.05 * s, 0.26 * s, 2.05 * s), accentColor, Enum.Material.Metal, model)
		mid.Shape = Enum.PartType.Cylinder
		weld(head, mid, CFrame.new(0, 0.84 * s, 0) * CFrame.Angles(0, 0, math.rad(90)))
		local peak = makePart("ConicalPeak", Vector3.new(1.05 * s, 0.34 * s, 1.05 * s), armorColor, Enum.Material.Wood, model)
		peak.Shape = Enum.PartType.Cylinder
		weld(head, peak, CFrame.new(0, 1.08 * s, 0) * CFrame.Angles(0, 0, math.rad(90)))
	else
		-- Hood
		local hoodBack = makePart("HoodBack", Vector3.new(1.62 * s, 1.48 * s, 1.36 * s), armorColor, Enum.Material.Fabric, model)
		weld(head, hoodBack, CFrame.new(0, 0.14 * s, 0.24 * s))
		local hoodRim = makePart("HoodRim", Vector3.new(1.68 * s, 0.18 * s, 0.32 * s), accentColor, Enum.Material.Metal, model)
		hoodRim.Reflectance = 0.25
		weld(head, hoodRim, CFrame.new(0, 0.80 * s, -0.45 * s))
	end
end

local function buildBossWeaponAssembly(model: Model, handArm: BasePart, s: number, ws: number, weaponType: BossWeaponType, weaponColor: Color3, sideName: string)
	local hiltColor = Color3.fromRGB(48, 36, 32)
	local metalColor = Color3.fromRGB(196, 202, 214)

	local gripOffset = CFrame.new(0, -0.95 * s, -0.25 * s)
	local hiltLen = 1.2 * s * (0.7 + ws * 0.15)
	local hilt = makePart("WeaponHilt" .. sideName, Vector3.new(0.22 * s, 0.22 * s, hiltLen), hiltColor, Enum.Material.Fabric, model)
	weld(handArm, hilt, gripOffset)

	local pommel = makePart("WeaponPommel" .. sideName, Vector3.new(0.36 * s, 0.36 * s, 0.36 * s), weaponColor, Enum.Material.Metal, model)
	pommel.Shape = Enum.PartType.Ball
	pommel.Reflectance = 0.28
	weld(hilt, pommel, CFrame.new(0, 0, hiltLen * 0.56))

	if weaponType == "Staff" or weaponType == "Scepter" then
		local shaftLen = 4.2 * s * ws * 0.72
		local shaft = makePart("NpcWeapon" .. sideName, Vector3.new(0.22 * s, 0.22 * s, shaftLen), metalColor, Enum.Material.Metal, model)
		shaft.Reflectance = 0.3
		weld(hilt, shaft, CFrame.new(0, 0, -shaftLen * 0.45))

		local headRing = makePart("WeaponHeadRing" .. sideName, Vector3.new(0.95 * s, 0.95 * s, 0.26 * s), weaponColor, Enum.Material.Metal, model)
		headRing.Reflectance = 0.32
		weld(shaft, headRing, CFrame.new(0, 0, -shaftLen * 0.5 - 0.35 * s))

		local orb = makePart("WeaponCore" .. sideName, Vector3.new(0.62 * s, 0.62 * s, 0.62 * s), weaponColor, Enum.Material.Neon, model)
		orb.Shape = Enum.PartType.Ball
		weld(headRing, orb, CFrame.new(0, 0, 0))
	elseif weaponType == "Halberd" then
		local shaftLen = 4.6 * s * ws * 0.68
		local shaft = makePart("WeaponShaft" .. sideName, Vector3.new(0.22 * s, 0.22 * s, shaftLen), metalColor, Enum.Material.Metal, model)
		shaft.Reflectance = 0.25
		weld(hilt, shaft, CFrame.new(0, 0, -shaftLen * 0.42))

		local axeBlade = makeWedge("NpcWeapon" .. sideName, Vector3.new(0.18 * s, 1.35 * s * ws * 0.55, 1.55 * s), weaponColor, Enum.Material.Metal, model)
		axeBlade.Reflectance = 0.3
		weld(shaft, axeBlade, CFrame.new(0, -0.58 * s, -shaftLen * 0.45) * CFrame.Angles(math.rad(180), 0, 0))

		local spearTip = makeWedge("WeaponTip" .. sideName, Vector3.new(0.16 * s, 0.36 * s, 1.35 * s), weaponColor, Enum.Material.Neon, model)
		weld(shaft, spearTip, CFrame.new(0, 0, -shaftLen * 0.5 - 0.6 * s) * CFrame.Angles(0, math.rad(180), 0))
	else
		-- Greatsword / Katana / TwinBlade
		local isHeavy = weaponType == "Greatsword"
		local isKatana = weaponType == "Katana"
		local bladeLen = (if isHeavy then 3.2 elseif isKatana then 2.9 else 2.4) * s * ws * 0.72
		local bladeW = (if isHeavy then 0.28 elseif isKatana then 0.14 else 0.18) * s * (0.85 + ws * 0.1)
		local bladeH = (if isHeavy then 0.85 elseif isKatana then 0.36 else 0.44) * s * (0.85 + ws * 0.1)

		local guard = makePart("WeaponGuard" .. sideName, Vector3.new(0.45 * s, bladeH * 1.9, 0.26 * s), metalColor, Enum.Material.Metal, model)
		guard.Reflectance = 0.3
		weld(hilt, guard, CFrame.new(0, 0, -hiltLen * 0.5))

		local mainLen = bladeLen * 0.8
		local blade = makePart("NpcWeapon" .. sideName, Vector3.new(bladeW, bladeH, mainLen), metalColor, Enum.Material.Metal, model)
		blade.Reflectance = 0.32
		weld(guard, blade, CFrame.new(0, 0, -0.14 * s - mainLen * 0.5))

		local fuller = makePart("WeaponFuller" .. sideName, Vector3.new(bladeW + 0.04 * s, bladeH * 0.26, mainLen * 0.92), weaponColor, Enum.Material.Neon, model)
		weld(blade, fuller, CFrame.new(0, 0, 0))

		local tip = makeWedge("WeaponTip" .. sideName, Vector3.new(bladeW, bladeH, bladeLen * 0.28), weaponColor, Enum.Material.Metal, model)
		tip.Reflectance = 0.32
		weld(blade, tip, CFrame.new(0, 0, -mainLen * 0.5 - bladeLen * 0.14) * CFrame.Angles(0, math.rad(180), 0))
	end
end

function NpcRigBuilder.setBossPhase2Visuals(model: Model, active: boolean)
	local targetColor = if active then PHASE2_EYE_COLOR else (model:GetAttribute("BaseEyeColor") :: Color3? or Color3.fromRGB(255, 112, 48))
	for _, name in ipairs({ "LeftEye", "RightEye", "VisorBar" }) do
		local part = model:FindFirstChild(name)
		if part and part:IsA("BasePart") then
			part.Color = targetColor
		end
	end
	local rune = model:FindFirstChild("BossGroundRune")
	if rune and rune:IsA("BasePart") then
		rune.Color = if active then PHASE2_EYE_COLOR else (model:GetAttribute("BaseAccentColor") :: Color3? or targetColor)
	end
end

function NpcRigBuilder.buildRig(cfg: NpcSkinConfig): Model
	local s = cfg.scale or 1.0
	local isBoss = cfg.isBoss == true
	local model = Instance.new("Model")
	model.Name = cfg.name
	model:SetAttribute("BaseEyeColor", cfg.eyeColor)
	model:SetAttribute("BaseAccentColor", cfg.accentColor)

	-- Core Roblox-native Humanoid parts
	local root = makePart("HumanoidRootPart", Vector3.new(2 * s, 2 * s, 1 * s), cfg.torsoColor, Enum.Material.SmoothPlastic, model)
	root.Transparency = 1
	root.CanCollide = true
	root.Massless = false
	root.Anchored = if cfg.anchored ~= nil then cfg.anchored else false
	root.CFrame = CFrame.new(cfg.position + Vector3.new(0, 3 * s, 0))

	local torso = makePart("Torso", Vector3.new(2 * s, 2 * s, 1 * s), cfg.torsoColor, Enum.Material.Slate, model)
	local head = makePart("Head", Vector3.new(1.25 * s, 1.25 * s, 1.25 * s), cfg.skinColor, Enum.Material.SmoothPlastic, model)
	local leftArm = makePart("Left Arm", Vector3.new(1 * s, 2 * s, 1 * s), cfg.limbColor, Enum.Material.SmoothPlastic, model)
	local rightArm = makePart("Right Arm", Vector3.new(1 * s, 2 * s, 1 * s), cfg.limbColor, Enum.Material.SmoothPlastic, model)
	local leftLeg = makePart("Left Leg", Vector3.new(1 * s, 2 * s, 1 * s), cfg.limbColor, Enum.Material.Slate, model)
	local rightLeg = makePart("Right Leg", Vector3.new(1 * s, 2 * s, 1 * s), cfg.limbColor, Enum.Material.Slate, model)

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

	-- Glowing Eye Visors
	local eyeW = if isBoss then 0.28 * s else 0.20 * s
	local eyeH = if isBoss then 0.11 * s else 0.16 * s
	local leftEye = makePart("LeftEye", Vector3.new(eyeW, eyeH, 0.08 * s), cfg.eyeColor, Enum.Material.Neon, model)
	local rightEye = makePart("RightEye", Vector3.new(eyeW, eyeH, 0.08 * s), cfg.eyeColor, Enum.Material.Neon, model)
	weld(head, leftEye, CFrame.new(-0.26 * s, 0.13 * s, -0.63 * s) * CFrame.Angles(0, 0, math.rad(isBoss and -10 or 0)))
	weld(head, rightEye, CFrame.new(0.26 * s, 0.13 * s, -0.63 * s) * CFrame.Angles(0, 0, math.rad(isBoss and 10 or 0)))

	-- Chest Emblem & Belt
	local chestEmblem = makePart("ChestEmblem", Vector3.new(0.9 * s, 0.9 * s, 0.15 * s), cfg.accentColor, Enum.Material.Neon, model)
	weld(torso, chestEmblem, CFrame.new(0, 0.2 * s, -0.52 * s))

	local belt = makePart("Belt", Vector3.new(2.14 * s, 0.34 * s, 1.14 * s), cfg.accentColor, Enum.Material.Metal, model)
	belt.Reflectance = 0.25
	weld(torso, belt, CFrame.new(0, -0.82 * s, 0))

	if isBoss then
		local arch = pickArchetype(cfg)
		local preset = ARCHETYPE_PRESETS[arch]
		local weaponType = cfg.bossWeaponType or preset.weapon
		local headgear = cfg.headgear or preset.headgear
		local coatStyle = cfg.coatStyle or preset.coat
		local ws = math.clamp(cfg.bossWeaponScale or preset.weaponScale, 1.6, 2.2)
		model:SetAttribute("BossArchetype", arch)

		-- Gorget + Waist Tassets
		local gorget = makePart("Gorget", Vector3.new(1.92 * s, 0.34 * s, 1.24 * s), cfg.torsoColor, Enum.Material.Metal, model)
		gorget.Reflectance = 0.25
		weld(torso, gorget, CFrame.new(0, 0.95 * s, 0))

		local tassetL = makeWedge("TassetL", Vector3.new(0.88 * s, 0.78 * s, 0.24 * s), cfg.torsoColor, Enum.Material.Metal, model)
		local tassetR = makeWedge("TassetR", Vector3.new(0.88 * s, 0.78 * s, 0.24 * s), cfg.torsoColor, Enum.Material.Metal, model)
		tassetL.Reflectance = 0.25
		tassetR.Reflectance = 0.25
		weld(torso, tassetL, CFrame.new(-0.72 * s, -1.25 * s, -0.44 * s) * CFrame.Angles(math.rad(-12), 0, math.rad(12)))
		weld(torso, tassetR, CFrame.new(0.72 * s, -1.25 * s, -0.44 * s) * CFrame.Angles(math.rad(-12), 0, math.rad(-12)))

		-- Layered beveled metallic pauldrons
		buildBeveledPauldron(model, leftArm, "L", -1, s, cfg.torsoColor, cfg.accentColor)
		buildBeveledPauldron(model, rightArm, "R", 1, s, cfg.torsoColor, cfg.accentColor)

		-- 3-strip Coat / SplitCape / AdmiralCoat / Mantle
		buildCoatStrips(model, torso, s, cfg.cloakColor or cfg.torsoColor, cfg.accentColor, coatStyle)

		-- Distinct Boss Headgear
		buildHeadgear(model, head, s, headgear, cfg.torsoColor, cfg.accentColor, cfg.eyeColor)

		-- Oversized multi-part weapon (1.6x-2.2x)
		local wCol = cfg.weaponColor or cfg.accentColor
		buildBossWeaponAssembly(model, rightArm, s, ws, weaponType, wCol, "")
		if weaponType == "TwinBlade" then
			buildBossWeaponAssembly(model, leftArm, s, ws * 0.92, "Katana", wCol, "L")
		end

		-- Subtle aura Trail ribbon behind Torso
		local attTop = Instance.new("Attachment")
		attTop.Position = Vector3.new(0, 0.9 * s, 0.75 * s)
		attTop.Parent = torso
		local attBot = Instance.new("Attachment")
		attBot.Position = Vector3.new(0, -0.9 * s, 0.75 * s)
		attBot.Parent = torso
		local trail = Instance.new("Trail")
		trail.Name = "BossAuraTrail"
		trail.Attachment0 = attTop
		trail.Attachment1 = attBot
		trail.Lifetime = 0.45
		trail.LightEmission = 0.8
		trail.Color = ColorSequence.new(cfg.accentColor, cfg.eyeColor)
		trail.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.45),
			NumberSequenceKeypoint.new(1, 1.0),
		})
		trail.Parent = torso

		-- Subtle ground rune ring disc (bosses only)
		local rune = makePart("BossGroundRune", Vector3.new(0.12, 7.6 * s, 7.6 * s), cfg.accentColor, Enum.Material.Neon, model)
		rune.Shape = Enum.PartType.Cylinder
		rune.Transparency = 0.76
		rune.CastShadow = false
		weld(root, rune, CFrame.new(0, -2.92 * s, 0) * CFrame.Angles(0, 0, math.rad(90)))
	else
		-- Standard humanoid mob silhouette
		local pauldronL = makePart("PauldronL", Vector3.new(1.22 * s, 0.65 * s, 1.22 * s), cfg.accentColor, Enum.Material.Metal, model)
		local pauldronR = makePart("PauldronR", Vector3.new(1.22 * s, 0.65 * s, 1.22 * s), cfg.accentColor, Enum.Material.Metal, model)
		pauldronL.Reflectance = 0.2
		pauldronR.Reflectance = 0.2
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
			local blade = makePart("NpcWeapon", Vector3.new(0.24 * s, 0.42 * s, 3.8 * s), cfg.weaponColor, Enum.Material.Metal, model)
			blade.Reflectance = 0.25
			weld(rightArm, blade, CFrame.new(0, -0.95 * s, -1.85 * s))
		end
	end

	-- Subtle Roblox Highlight rim for readability
	local hl = Instance.new("Highlight")
	hl.Name = "SkinHighlight"
	hl.FillTransparency = 0.92
	hl.OutlineTransparency = if isBoss then 0.2 else 0.35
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
	bb.Size = UDim2.fromOffset(if isBoss then 260 else 220, if isBoss then 54 else 48)
	bb.StudsOffset = Vector3.new(0, 1.8 * s + (if isBoss then 1.6 else 1.2), 0)
	bb.AlwaysOnTop = true
	bb.MaxDistance = if isBoss then 140 else 85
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
	nameLbl.TextColor3 = if isBoss then Color3.fromRGB(255, 196, 86) else Color3.fromRGB(245, 246, 250)
	nameLbl.TextStrokeTransparency = 0.15
	nameLbl.Font = Enum.Font.GothamBlack
	nameLbl.TextScaled = true
	nameLbl.Parent = bb

	model.PrimaryPart = root
	return model
end

return NpcRigBuilder
