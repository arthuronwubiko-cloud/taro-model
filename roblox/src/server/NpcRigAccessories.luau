--!strict
-- NPC & Boss Accessory Builders, Armor Shell Offsets, Dirty-Slot Gear Swaps & SmartBone-2 Coat Physics
-- Extracted from NpcRigBuilder.luau so both modules stay strictly < 850 LOC.
-- Standards:
--   * +0.035 / +0.070 / +0.105-stud layered armor shell offsets (zero Z-fighting)
--   * Dirty-slot gear swap tracker (rebuilds only mutated Headgear / Coat / Weapon / Pauldron slots)
--   * SmartBone-2 coat/cape tail sway (active <= 110 studs, paused when frame dt > 22 ms)
--   * ZERO Neon, ZERO RGB > 217, ZERO branching-node terms.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local PbrPalette = require(Shared:WaitForChild("PbrPalette"))

export type BossWeaponType = "Greatsword" | "Katana" | "Halberd" | "TwinBlade" | "Staff" | "Scepter"
export type BossHeadgear = "Crown" | "Halo" | "VisorHelm" | "Tricorne" | "ConicalHat" | "Hood"
export type BossCoatStyle = "AdmiralCoat" | "Mantle" | "SplitCape" | "Trenchcoat"
export type GearSlot = "Pauldrons" | "Coat" | "Headgear" | "Weapon"

local NpcRigAccessories = {}

-- Layered non-Z-fighting armor shell inflation offsets (studs)
NpcRigAccessories.ARMOR_SHELL_OFFSETS = {
	inner = 0.035,
	mid = 0.070,
	outer = 0.105,
}

-- SmartBone-2 coat/cape simulation envelope
NpcRigAccessories.SMARTBONE_MAX_DIST_STUDS = 110.0
NpcRigAccessories.SMARTBONE_PAUSE_FRAME_MS = 22.0

local dirtySlotsByModel: { [Model]: { [GearSlot]: boolean } } = setmetatable({}, { __mode = "k" }) :: any

function NpcRigAccessories.markSlotDirty(model: Model, slot: GearSlot)
	local map = dirtySlotsByModel[model]
	if not map then
		map = {}
		dirtySlotsByModel[model] = map
	end
	map[slot] = true
end

function NpcRigAccessories.consumeDirtySlots(model: Model): { GearSlot }
	local map = dirtySlotsByModel[model]
	if not map then return {} end
	local out: { GearSlot } = {}
	for slot, dirty in pairs(map) do
		if dirty then table.insert(out, slot) end
	end
	dirtySlotsByModel[model] = nil
	return out
end

function NpcRigAccessories.shouldSimulateSmartBoneCoat(distStuds: number, frameDtSec: number): boolean
	if distStuds > NpcRigAccessories.SMARTBONE_MAX_DIST_STUDS then return false end
	if frameDtSec * 1000.0 > NpcRigAccessories.SMARTBONE_PAUSE_FRAME_MS then return false end
	return true
end

function NpcRigAccessories.stepSmartBoneCoat(model: Model, timeSec: number, windDir: Vector3, distStuds: number, frameDtSec: number): boolean
	if not NpcRigAccessories.shouldSimulateSmartBoneCoat(distStuds, frameDtSec) then
		model:SetAttribute("SmartBonePaused", true)
		return false
	end
	model:SetAttribute("SmartBonePaused", false)
	local windMag = math.clamp(windDir.Magnitude, 0.15, 2.0)
	local swayAmp = math.rad(6 + windMag * 7)
	pcall(function()
		for _, child in ipairs(model:GetDescendants()) do
			if child:IsA("Motor6D") and string.find(child.Name, "^CoatStripMotor_") then
				local idx = tonumber(string.match(child.Name, "(%d+)$")) or 1
				local baseC0 = (child:GetAttribute("BaseC0") :: CFrame?) or child.C0
				local pitch = math.sin(timeSec * 3.1 + idx * 0.85) * swayAmp
				local roll = math.cos(timeSec * 2.3 + idx * 1.1) * swayAmp * 0.35
				child.C0 = baseC0 * CFrame.Angles(pitch, 0, roll)
			end
		end
	end)
	return true
end

local function makePart(name: string, size: Vector3, color: Color3, material: Enum.Material, parent: Instance): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = PbrPalette.clampAlbedo(color, material == Enum.Material.Metal)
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
	p.Color = PbrPalette.clampAlbedo(color, material == Enum.Material.Metal)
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

local function makeMotor6D(name: string, part0: BasePart, part1: BasePart, c0: CFrame, c1: CFrame?, parentOverride: Instance?): Motor6D
	local resolvedC1 = c1 or CFrame.new()
	part1.CFrame = part0.CFrame * c0 * resolvedC1:Inverse()
	local m = Instance.new("Motor6D")
	m.Name = name
	m.Part0 = part0
	m.Part1 = part1
	m.C0 = c0
	m.C1 = resolvedC1
	m:SetAttribute("BaseC0", c0)
	m.Parent = parentOverride or part1
	return m
end

local function recordBaseVisuals(part: BasePart)
	if part:GetAttribute("BaseColor") == nil then part:SetAttribute("BaseColor", part.Color) end
	if part:GetAttribute("BaseSize") == nil then part:SetAttribute("BaseSize", part.Size) end
	if part:GetAttribute("BaseTransparency") == nil then part:SetAttribute("BaseTransparency", part.Transparency) end
end

local function tagSlotPart(part: BasePart, slot: GearSlot) part:SetAttribute("GearSlot", slot) end

function NpcRigAccessories.clearSlot(model: Model, slot: GearSlot)
	for _, child in ipairs(model:GetChildren()) do
		if child:GetAttribute("GearSlot") == slot then child:Destroy() end
	end
end

-- Layered beveled pauldrons using +0.035 / +0.070 / +0.105 armor shell offsets
function NpcRigAccessories.buildBeveledPauldron(model: Model, arm: BasePart, sideName: string, sideSign: number, s: number, armorColor: Color3, accentColor: Color3)
	local off = NpcRigAccessories.ARMOR_SHELL_OFFSETS
	local base = makePart("Pauldron" .. sideName .. "_Base", Vector3.new(1.38 * s + off.inner * 2, 0.56 * s + off.inner, 1.38 * s + off.inner * 2), armorColor, Enum.Material.Metal, model)
	PbrPalette.applySurface(base, "TarosForgedSteel", armorColor)
	tagSlotPart(base, "Pauldrons")
	base:SetAttribute("ArmorShellOffset", off.inner)
	weld(arm, base, CFrame.new(sideSign * 0.14 * s, 0.80 * s, 0) * CFrame.Angles(0, 0, math.rad(-sideSign * 18)))

	local cap = makeWedge("Pauldron" .. sideName .. "_Cap", Vector3.new(1.42 * s + off.mid * 2, 0.42 * s + off.mid, 1.18 * s + off.mid * 2), accentColor, Enum.Material.Metal, model)
	PbrPalette.applySurface(cap, "TarosBrushedBrass", accentColor)
	tagSlotPart(cap, "Pauldrons")
	cap:SetAttribute("ArmorShellOffset", off.mid)
	weld(arm, cap, CFrame.new(sideSign * 0.28 * s, 1.10 * s, 0) * CFrame.Angles(0, math.rad(sideSign * 90), math.rad(-sideSign * 18)))

	local trim = makePart("Pauldron" .. sideName .. "_Trim", Vector3.new(1.44 * s + off.outer * 2, 0.12 * s, 1.44 * s + off.outer * 2), accentColor, Enum.Material.Metal, model)
	PbrPalette.applySurface(trim, "TarosBrushedBrass", accentColor)
	trim.Transparency = 0.05
	recordBaseVisuals(trim)
	tagSlotPart(trim, "Pauldrons")
	trim:SetAttribute("ArmorShellOffset", off.outer)
	weld(arm, trim, CFrame.new(sideSign * 0.16 * s, 0.58 * s, 0) * CFrame.Angles(0, 0, math.rad(-sideSign * 18)))
end

function NpcRigAccessories.buildCoatStrips(model: Model, torso: BasePart, s: number, coatColor: Color3, accentColor: Color3, coatStyle: BossCoatStyle)
	local off = NpcRigAccessories.ARMOR_SHELL_OFFSETS
	local mantle = makePart("CoatMantle", Vector3.new(2.45 * s + off.mid, 0.58 * s, 1.28 * s + off.mid), coatColor, Enum.Material.Fabric, model)
	PbrPalette.applySurface(mantle, "TarosSailCanvas", coatColor)
	tagSlotPart(mantle, "Coat")
	weld(torso, mantle, CFrame.new(0, 0.72 * s, 0.16 * s))

	local mantleTrim = makePart("CoatMantleTrim", Vector3.new(2.50 * s + off.outer, 0.12 * s, 1.32 * s + off.outer), accentColor, Enum.Material.Metal, model)
	PbrPalette.applySurface(mantleTrim, "TarosBrushedBrass", accentColor)
	tagSlotPart(mantleTrim, "Coat")
	weld(torso, mantleTrim, CFrame.new(0, 0.96 * s, 0.16 * s))

	local stripHeights: { number }
	local stripOffsets: { number }
	local stripYaws: { number }
	local zBack: number
	local yPivot: number
	local basePitch: number
	local hasHem = false

	if coatStyle == "AdmiralCoat" or coatStyle == "SplitCape" then
		stripHeights = if coatStyle == "AdmiralCoat" then { 2.65, 2.95, 2.65 } else { 2.35, 3.15, 2.35 }
		stripOffsets = { -0.78, 0, 0.78 }
		stripYaws = { math.rad(8), 0, math.rad(-8) }
		zBack, yPivot, basePitch, hasHem = 0.66, 0.45, 10, true
	elseif coatStyle == "Trenchcoat" then
		stripHeights = { 2.75, 2.75, 2.75 }
		stripOffsets = { -0.76, 0, 0.76 }
		stripYaws = { 0, 0, 0 }
		zBack, yPivot, basePitch = 0.62, 0.495, 8
	else
		stripHeights = { 2.5, 3.1, 2.5 }
		stripOffsets = { -0.86, 0, 0.86 }
		stripYaws = { math.rad(7), 0, math.rad(-7) }
		zBack, yPivot, basePitch = 0.70, 0.3, 14
	end

	for i = 1, 3 do
		local h = stripHeights[i] * s
		local w = (if i == 2 then 0.88 else 0.76) * s
		local strip = makePart("CoatStrip_" .. tostring(i), Vector3.new(w, h, 0.16 * s), coatColor, Enum.Material.Fabric, model)
		PbrPalette.applySurface(strip, "TarosSailCanvas", coatColor)
		strip:SetAttribute("SwayStripIndex", i)
		strip:SetAttribute("SmartBoneMaxDist", NpcRigAccessories.SMARTBONE_MAX_DIST_STUDS)
		tagSlotPart(strip, "Coat")
		makeMotor6D("CoatStripMotor_" .. tostring(i), torso, strip, CFrame.new(stripOffsets[i] * s, yPivot * s, zBack * s) * CFrame.Angles(math.rad(basePitch + (i % 2) * 3), stripYaws[i], 0), CFrame.new(0, h * 0.5, 0))
		if hasHem then
			local hem = makePart("CoatHem_" .. tostring(i), Vector3.new(w + 0.04 * s, 0.14 * s, 0.19 * s), accentColor, Enum.Material.Metal, model)
			PbrPalette.applySurface(hem, "TarosBrushedBrass", accentColor)
			tagSlotPart(hem, "Coat")
			weld(strip, hem, CFrame.new(0, -h * 0.48, 0))
		end
	end
end

local function buildHaloRing(model: Model, anchor: BasePart, pivotName: string, motorName: string, segPrefix: string, offset: CFrame, radius: number, segCount: number, thickness: number, color: Color3, spinDir: number)
	local haloPivot = makePart(pivotName, Vector3.new(0.1, 0.1, 0.1), color, Enum.Material.SmoothPlastic, model)
	haloPivot.Transparency = 1
	haloPivot:SetAttribute("SpinDir", spinDir)
	tagSlotPart(haloPivot, "Headgear")
	makeMotor6D(motorName, anchor, haloPivot, offset, CFrame.new())
	local segLen = (2 * math.pi * radius / segCount) * 1.12
	for i = 1, segCount do
		local ang = ((i - 1) / segCount) * math.pi * 2
		local seg = makePart(segPrefix .. tostring(i), Vector3.new(segLen, thickness, thickness), color, Enum.Material.Metal, model)
		PbrPalette.applySurface(seg, "TarosBrushedBrass", color)
		recordBaseVisuals(seg)
		tagSlotPart(seg, "Headgear")
		weld(haloPivot, seg, CFrame.new(math.cos(ang) * radius, math.sin(ang) * radius, 0) * CFrame.Angles(0, 0, ang + math.pi * 0.5))
	end
end

function NpcRigAccessories.buildHeadgear(model: Model, head: BasePart, s: number, headgear: BossHeadgear, variant: string?, armorColor: Color3, accentColor: Color3, eyeColor: Color3, extraHalo: boolean?, dualHalo: boolean?)
	if headgear == "Crown" then
		local ring = makePart("CrownRing", Vector3.new(1.56 * s, 0.34 * s, 1.56 * s), accentColor, Enum.Material.Metal, model)
		PbrPalette.applySurface(ring, "TarosBrushedBrass", accentColor)
		tagSlotPart(ring, "Headgear")
		weld(head, ring, CFrame.new(0, 0.74 * s, 0))
		local spikeCount = if variant == "crescent_spikes" then 3 elseif variant == "heavy_forged" then 6 else 5
		local spikeH = if variant == "desert_spikes" then 0.72 elseif variant == "lightning_spikes" then 0.78 elseif variant == "heavy_forged" then 0.48 else 0.56
		for i = 1, spikeCount do
			local ang = ((i - 1) / spikeCount) * math.pi * 2
			local spike = makeWedge("CrownSpike_" .. tostring(i), Vector3.new(0.24 * s, spikeH * s, 0.24 * s), accentColor, Enum.Material.Metal, model)
			PbrPalette.applySurface(spike, "TarosBrushedBrass", accentColor)
			recordBaseVisuals(spike)
			tagSlotPart(spike, "Headgear")
			local tilt = if variant == "crescent_spikes" then math.rad(16) else 0
			weld(head, spike, CFrame.new(math.cos(ang) * 0.68 * s, (0.94 + spikeH * 0.25) * s, math.sin(ang) * 0.68 * s) * CFrame.Angles(tilt, -ang + math.pi * 0.5, 0))
		end
		if dualHalo then
			buildHaloRing(model, head, "HaloPivot", "HaloPivotMotor", "HaloSeg_", CFrame.new(0, 0.65 * s, 0.92 * s) * CFrame.Angles(math.rad(18), 0, math.rad(18)), 1.48 * s, 10, 0.11 * s, accentColor, 1)
			buildHaloRing(model, head, "HaloPivot2", "HaloPivotMotor2", "Halo2Seg_", CFrame.new(0, 0.65 * s, 1.18 * s) * CFrame.Angles(math.rad(-20), 0, math.rad(-22)), 1.92 * s, 10, 0.10 * s, Color3.fromRGB(168, 102, 216), -1)
		end
	elseif headgear == "Halo" then
		local segCount = if variant == "thorn_segments" or variant == "prism_ice" then 8 else 12
		local rad = if variant == "prism_ice" then 1.38 * s else 1.25 * s
		buildHaloRing(model, head, "HaloPivot", "HaloPivotMotor", "HaloSeg_", CFrame.new(0, 0.65 * s, 0.78 * s) * CFrame.Angles(math.rad(18), 0, 0), rad, segCount, 0.12 * s, accentColor, 1)
		if dualHalo or variant == "twin_brass" then
			buildHaloRing(model, head, "HaloPivot2", "HaloPivotMotor2", "Halo2Seg_", CFrame.new(0, 0.65 * s, 1.06 * s) * CFrame.Angles(math.rad(-16), 0, math.rad(14)), 1.72 * s, 10, 0.10 * s, Color3.fromRGB(208, 178, 86), -1)
		end
	elseif headgear == "VisorHelm" then
		local dome = makePart("HelmDome", Vector3.new(1.52 * s, 0.68 * s, 1.52 * s), armorColor, Enum.Material.Metal, model)
		PbrPalette.applySurface(dome, "TarosForgedSteel", armorColor)
		tagSlotPart(dome, "Headgear")
		weld(head, dome, CFrame.new(0, 0.52 * s, 0))
		local crestH = if variant == "tall_plume" then 0.88 elseif variant == "brass_crest" then 0.68 else 0.58
		local crest = makeWedge("HelmCrest", Vector3.new(0.24 * s, crestH * s, 1.48 * s), accentColor, Enum.Material.Metal, model)
		PbrPalette.applySurface(crest, "TarosBrushedBrass", accentColor)
		tagSlotPart(crest, "Headgear")
		weld(head, crest, CFrame.new(0, (0.72 + crestH * 0.42) * s, 0.08 * s))
		if variant == "horned_crest" then
			for _, side in ipairs({ -1, 1 }) do
				local horn = makeWedge("HelmHorn_" .. (if side < 0 then "L" else "R"), Vector3.new(0.22 * s, 0.88 * s, 0.28 * s), accentColor, Enum.Material.Metal, model)
				PbrPalette.applySurface(horn, "TarosBrushedBrass", accentColor)
				tagSlotPart(horn, "Headgear")
				weld(head, horn, CFrame.new(side * 0.78 * s, 0.86 * s, -0.05 * s) * CFrame.Angles(math.rad(-22), 0, math.rad(-side * 28)))
			end
		end
		local cheekL = makePart("HelmCheekL", Vector3.new(0.22 * s, 0.74 * s, 0.85 * s), armorColor, Enum.Material.Metal, model)
		local cheekR = makePart("HelmCheekR", Vector3.new(0.22 * s, 0.74 * s, 0.85 * s), armorColor, Enum.Material.Metal, model)
		PbrPalette.applySurface(cheekL, "TarosForgedSteel", armorColor)
		PbrPalette.applySurface(cheekR, "TarosForgedSteel", armorColor)
		tagSlotPart(cheekL, "Headgear")
		tagSlotPart(cheekR, "Headgear")
		weld(head, cheekL, CFrame.new(-0.72 * s, -0.04 * s, -0.22 * s) * CFrame.Angles(0, math.rad(12), 0))
		weld(head, cheekR, CFrame.new(0.72 * s, -0.04 * s, -0.22 * s) * CFrame.Angles(0, math.rad(-12), 0))
		local visorBar = makePart("VisorBar", Vector3.new(1.16 * s, 0.14 * s, 0.1 * s), PbrPalette.clampAlbedo(eyeColor, false), Enum.Material.SmoothPlastic, model)
		visorBar.Reflectance = 0.08
		recordBaseVisuals(visorBar)
		tagSlotPart(visorBar, "Headgear")
		weld(head, visorBar, CFrame.new(0, 0.14 * s, -0.68 * s))
		if extraHalo then buildHaloRing(model, head, "HaloPivot", "HaloPivotMotor", "HaloSeg_", CFrame.new(0, 0.65 * s, 0.90 * s) * CFrame.Angles(math.rad(14), 0, 0), 1.48 * s, 10, 0.11 * s, accentColor, 1) end
	elseif headgear == "Tricorne" then
		local brim = makePart("TricorneBrim", Vector3.new(2.25 * s, 0.18 * s, 2.05 * s), armorColor, Enum.Material.Fabric, model)
		PbrPalette.applySurface(brim, "TarosSailCanvas", armorColor)
		local crown = makePart("TricorneCrown", Vector3.new(1.45 * s, 0.52 * s, 1.38 * s), armorColor, Enum.Material.Fabric, model)
		PbrPalette.applySurface(crown, "TarosSailCanvas", armorColor)
		local bandCol = if variant == "silver_band" then Color3.fromRGB(204, 210, 216) elseif variant == "iron_warden" then Color3.fromRGB(112, 122, 134) else accentColor
		local band = makePart("TricorneBand", Vector3.new(1.52 * s, 0.14 * s, 1.44 * s), bandCol, Enum.Material.Metal, model)
		PbrPalette.applySurface(band, "TarosBrushedBrass", bandCol)
		tagSlotPart(brim, "Headgear")
		tagSlotPart(crown, "Headgear")
		tagSlotPart(band, "Headgear")
		weld(head, brim, CFrame.new(0, 0.62 * s, -0.08 * s))
		weld(head, crown, CFrame.new(0, 0.88 * s, 0))
		weld(head, band, CFrame.new(0, 0.72 * s, 0))
	elseif headgear == "ConicalHat" then
		local brim = makePart("ConicalBrim", Vector3.new(2.9 * s, 0.14 * s, 2.9 * s), armorColor, Enum.Material.WoodPlanks, model)
		PbrPalette.applySurface(brim, "TarosAgedTimber", armorColor)
		brim.Shape = Enum.PartType.Cylinder
		local mid = makePart("ConicalMid", Vector3.new(2.05 * s, 0.26 * s, 2.05 * s), accentColor, Enum.Material.Metal, model)
		PbrPalette.applySurface(mid, "TarosBrushedBrass", accentColor)
		mid.Shape = Enum.PartType.Cylinder
		local peak = makePart("ConicalPeak", Vector3.new(1.05 * s, 0.34 * s, 1.05 * s), armorColor, Enum.Material.WoodPlanks, model)
		PbrPalette.applySurface(peak, "TarosAgedTimber", armorColor)
		peak.Shape = Enum.PartType.Cylinder
		tagSlotPart(brim, "Headgear")
		tagSlotPart(mid, "Headgear")
		tagSlotPart(peak, "Headgear")
		weld(head, brim, CFrame.new(0, 0.62 * s, 0) * CFrame.Angles(0, 0, math.rad(90)))
		weld(head, mid, CFrame.new(0, 0.84 * s, 0) * CFrame.Angles(0, 0, math.rad(90)))
		weld(head, peak, CFrame.new(0, 1.08 * s, 0) * CFrame.Angles(0, 0, math.rad(90)))
		if extraHalo or variant == "star_rim" then buildHaloRing(model, head, "HaloPivot", "HaloPivotMotor", "HaloSeg_", CFrame.new(0, 0.75 * s, 0.85 * s) * CFrame.Angles(math.rad(20), 0, 0), 1.38 * s, 8, 0.10 * s, accentColor, 1) end
	else
		local hoodBack = makePart("HoodBack", Vector3.new(1.62 * s, 1.48 * s, 1.36 * s), armorColor, Enum.Material.Fabric, model)
		PbrPalette.applySurface(hoodBack, "TarosSailCanvas", armorColor)
		local hoodRim = makePart("HoodRim", Vector3.new(1.68 * s, 0.18 * s, 0.32 * s), accentColor, Enum.Material.Metal, model)
		PbrPalette.applySurface(hoodRim, "TarosBrushedBrass", accentColor)
		tagSlotPart(hoodBack, "Headgear")
		tagSlotPart(hoodRim, "Headgear")
		weld(head, hoodBack, CFrame.new(0, 0.14 * s, 0.24 * s))
		weld(head, hoodRim, CFrame.new(0, 0.80 * s, -0.45 * s))
		if variant == "monocle" then
			local monocle = makePart("HoodMonocleRim", Vector3.new(0.10 * s, 0.42 * s, 0.42 * s), accentColor, Enum.Material.Metal, model)
			PbrPalette.applySurface(monocle, "TarosBrushedBrass", accentColor)
			monocle.Shape = Enum.PartType.Cylinder
			tagSlotPart(monocle, "Headgear")
			weld(head, monocle, CFrame.new(0.28 * s, 0.14 * s, -0.68 * s) * CFrame.Angles(0, math.rad(90), 0))
		elseif variant == "spiked_iron" then
			for _, ox in ipairs({ -0.58, 0, 0.58 }) do
				local spike = makeWedge("HoodSpike", Vector3.new(0.18 * s, 0.46 * s, 0.22 * s), accentColor, Enum.Material.Metal, model)
				PbrPalette.applySurface(spike, "TarosForgedSteel", accentColor)
				tagSlotPart(spike, "Headgear")
				weld(head, spike, CFrame.new(ox * s, 1.05 * s, -0.44 * s))
			end
		elseif variant == "rift_visor" then
			local visorBar = makePart("VisorBar", Vector3.new(1.12 * s, 0.10 * s, 0.10 * s), PbrPalette.clampAlbedo(eyeColor, false), Enum.Material.SmoothPlastic, model)
			visorBar.Reflectance = 0.08
			recordBaseVisuals(visorBar)
			tagSlotPart(visorBar, "Headgear")
			weld(head, visorBar, CFrame.new(0, 0.14 * s, -0.68 * s))
		end
	end
end

function NpcRigAccessories.buildBossWeaponAssembly(model: Model, handArm: BasePart, s: number, ws: number, weaponType: BossWeaponType, variant: string?, weaponColor: Color3, sideName: string)
	local hiltColor = Color3.fromRGB(48, 36, 30)
	local metalColor = Color3.fromRGB(168, 176, 188)
	local hiltLen = 1.2 * s * (0.7 + ws * 0.15)
	local hilt = makePart("WeaponHilt" .. sideName, Vector3.new(0.22 * s, 0.22 * s, hiltLen), hiltColor, Enum.Material.Fabric, model)
	PbrPalette.applySurface(hilt, "TarosLeatherWrap", hiltColor)
	tagSlotPart(hilt, "Weapon")
	makeMotor6D("WeaponGripMotor" .. sideName, handArm, hilt, CFrame.new(0, -0.95 * s, -0.25 * s), CFrame.new())

	local pommel = makePart("WeaponPommel" .. sideName, Vector3.new(0.36 * s, 0.36 * s, 0.36 * s), weaponColor, Enum.Material.Metal, model)
	PbrPalette.applySurface(pommel, "TarosBrushedBrass", weaponColor)
	pommel.Shape = Enum.PartType.Ball
	tagSlotPart(pommel, "Weapon")
	weld(hilt, pommel, CFrame.new(0, 0, hiltLen * 0.56))

	if weaponType == "Staff" or weaponType == "Scepter" then
		local shaftLen = 4.2 * s * ws * 0.72
		local shaft = makePart("NpcWeapon" .. sideName, Vector3.new(0.22 * s, 0.22 * s, shaftLen), metalColor, Enum.Material.Metal, model)
		PbrPalette.applySurface(shaft, "TarosForgedSteel", metalColor)
		local headRing = makePart("WeaponHeadRing" .. sideName, Vector3.new(0.95 * s, 0.95 * s, 0.26 * s), weaponColor, Enum.Material.Metal, model)
		PbrPalette.applySurface(headRing, "TarosBrushedBrass", weaponColor)
		local orbSize = if variant == "lantern_orb" then 0.54 else 0.58
		local orb = makePart("WeaponCore" .. sideName, Vector3.new(orbSize * s, orbSize * s, orbSize * s), PbrPalette.clampAlbedo(weaponColor, false), Enum.Material.SmoothPlastic, model)
		orb.Reflectance = 0.12
		if variant == "frost_crystal" then
			orb.Size = Vector3.new(0.48 * s, 0.90 * s, 0.48 * s)
		elseif variant == "clockwork_star" then
			orb.Size = Vector3.new(0.72 * s, 0.72 * s, 0.26 * s)
		else
			orb.Shape = Enum.PartType.Ball
		end
		recordBaseVisuals(orb)
		tagSlotPart(shaft, "Weapon")
		tagSlotPart(headRing, "Weapon")
		tagSlotPart(orb, "Weapon")
		weld(hilt, shaft, CFrame.new(0, 0, -shaftLen * 0.45))
		weld(shaft, headRing, CFrame.new(0, 0, -shaftLen * 0.5 - 0.35 * s))
		weld(headRing, orb, CFrame.new(0, 0, 0))
	elseif weaponType == "Halberd" then
		local shaftLen = 4.6 * s * ws * 0.68
		local shaft = makePart("WeaponShaft" .. sideName, Vector3.new(0.22 * s, 0.22 * s, shaftLen), metalColor, Enum.Material.Metal, model)
		PbrPalette.applySurface(shaft, "TarosForgedSteel", metalColor)
		local axeBlade = makeWedge("NpcWeapon" .. sideName, Vector3.new(0.18 * s, 1.35 * s * ws * 0.55, 1.55 * s), weaponColor, Enum.Material.Metal, model)
		PbrPalette.applySurface(axeBlade, "TarosBrushedBrass", weaponColor)
		local spearTip = makeWedge("WeaponTip" .. sideName, Vector3.new(0.16 * s, 0.36 * s, 1.35 * s), weaponColor, Enum.Material.Metal, model)
		PbrPalette.applySurface(spearTip, "TarosForgedSteel", weaponColor)
		recordBaseVisuals(spearTip)
		tagSlotPart(shaft, "Weapon")
		tagSlotPart(axeBlade, "Weapon")
		tagSlotPart(spearTip, "Weapon")
		weld(hilt, shaft, CFrame.new(0, 0, -shaftLen * 0.42))
		weld(shaft, axeBlade, CFrame.new(0, -0.58 * s, -shaftLen * 0.45) * CFrame.Angles(math.rad(180), 0, 0))
		weld(shaft, spearTip, CFrame.new(0, 0, -shaftLen * 0.5 - 0.6 * s) * CFrame.Angles(0, math.rad(180), 0))
	else
		local isHeavy, isKatana = weaponType == "Greatsword", weaponType == "Katana"
		local bladeLen = (if isHeavy then 3.2 elseif isKatana then 2.9 else 2.4) * s * ws * 0.72
		local bladeW = (if isHeavy then 0.28 elseif isKatana then 0.14 else 0.18) * s * (0.85 + ws * 0.1)
		local bladeH = (if isHeavy then 0.85 elseif isKatana then 0.36 else 0.44) * s * (0.85 + ws * 0.1)
		local guard = makePart("WeaponGuard" .. sideName, Vector3.new(0.45 * s, bladeH * 1.9, 0.26 * s), metalColor, Enum.Material.Metal, model)
		PbrPalette.applySurface(guard, "TarosBrushedBrass", weaponColor)
		local mainLen = bladeLen * 0.8
		local blade = makePart("NpcWeapon" .. sideName, Vector3.new(bladeW, bladeH, mainLen), metalColor, Enum.Material.Metal, model)
		PbrPalette.applySurface(blade, "TarosForgedSteel", metalColor)
		local fullerH = if variant == "twin_fuller_slab" then bladeH * 0.34 else bladeH * 0.22
		local fuller = makePart("WeaponFuller" .. sideName, Vector3.new(bladeW + 0.04 * s, fullerH, mainLen * 0.88), PbrPalette.clampAlbedo(weaponColor, true), Enum.Material.Metal, model)
		PbrPalette.applySurface(fuller, "TarosBrushedBrass", weaponColor)
		recordBaseVisuals(fuller)
		local tip = makeWedge("WeaponTip" .. sideName, Vector3.new(bladeW, bladeH, bladeLen * 0.28), metalColor, Enum.Material.Metal, model)
		PbrPalette.applySurface(tip, "TarosForgedSteel", metalColor)
		recordBaseVisuals(tip)
		tagSlotPart(guard, "Weapon")
		tagSlotPart(blade, "Weapon")
		tagSlotPart(fuller, "Weapon")
		tagSlotPart(tip, "Weapon")
		weld(hilt, guard, CFrame.new(0, 0, -hiltLen * 0.5))
		weld(guard, blade, CFrame.new(0, 0, -0.14 * s - mainLen * 0.5))
		weld(blade, fuller, CFrame.new(0, 0, 0))
		weld(blade, tip, CFrame.new(0, 0, -mainLen * 0.5 - bladeLen * 0.14) * CFrame.Angles(0, math.rad(180), 0))
	end
end

return NpcRigAccessories
