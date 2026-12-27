--!strict
-- Shared PBR Surface Palette & Albedo Calibration Discipline (Coloring-First Pipeline)
-- Ensures every BasePart stays within linear-safe Roblox Future Lighting albedos:
--   * Dielectrics strictly clamped to [0.04, 0.85] (RGB 10..217)
--   * Metallic conductors calibrated to [0.06, 0.85] with tuned Reflectance
--   * Zero Terrain-only materials (Rock / Mud / Ground / Water) on BaseParts
--   * Zero PluginSecurity MaterialVariant writes; MaterialVariant applied ONLY when already present in MaterialService

export type PresetDef = {
	name: string,
	baseMaterial: Enum.Material,
	defaultColor: Color3,
	reflectance: number,
	isMetal: boolean,
	studsPerTile: number,
	isEmissive: boolean?,
}

local PbrPalette = {}

-- Strictly linear-safe albedo ceilings for Roblox Future Lighting (Brightness=2.4)
PbrPalette.DIELECTRIC_MIN = 0.04 -- ~RGB 10
PbrPalette.DIELECTRIC_MAX = 0.85 -- ~RGB 217
PbrPalette.METAL_MIN = 0.06      -- ~RGB 15
PbrPalette.METAL_MAX = 0.85      -- ~RGB 217

local FORBIDDEN_BASEPART_MATERIALS: { [string]: boolean } = {
	Rock = true,
	Mud = true,
	Ground = true,
	Water = true,
}

local function makePresets(): { [string]: PresetDef }
	return {
		-- === 12 Core PBR Surface Presets ===
		TarosAgedTimber = {
			name = "TarosAgedTimber",
			baseMaterial = Enum.Material.WoodPlanks,
			defaultColor = Color3.fromRGB(104, 72, 46),
			reflectance = 0.00,
			isMetal = false,
			studsPerTile = 6,
		},
		TarosWeatheredSlate = {
			name = "TarosWeatheredSlate",
			baseMaterial = Enum.Material.Slate,
			defaultColor = Color3.fromRGB(72, 76, 86),
			reflectance = 0.02,
			isMetal = false,
			studsPerTile = 8,
		},
		TarosCarvedStone = {
			name = "TarosCarvedStone",
			baseMaterial = Enum.Material.Cobblestone,
			defaultColor = Color3.fromRGB(96, 98, 102),
			reflectance = 0.00,
			isMetal = false,
			studsPerTile = 6,
		},
		TarosForgedSteel = {
			name = "TarosForgedSteel",
			baseMaterial = Enum.Material.Metal,
			defaultColor = Color3.fromRGB(168, 176, 188),
			reflectance = 0.24,
			isMetal = true,
			studsPerTile = 4,
		},
		TarosBrushedBrass = {
			name = "TarosBrushedBrass",
			baseMaterial = Enum.Material.Metal,
			defaultColor = Color3.fromRGB(194, 152, 62),
			reflectance = 0.28,
			isMetal = true,
			studsPerTile = 4,
		},
		TarosObsidianAura = {
			name = "TarosObsidianAura",
			baseMaterial = Enum.Material.Metal,
			defaultColor = Color3.fromRGB(22, 18, 32),
			reflectance = 0.30,
			isMetal = true,
			studsPerTile = 4,
		},
		TarosSailCanvas = {
			name = "TarosSailCanvas",
			baseMaterial = Enum.Material.Fabric,
			defaultColor = Color3.fromRGB(214, 206, 188),
			reflectance = 0.00,
			isMetal = false,
			studsPerTile = 6,
		},
		TarosMarbleTemple = {
			name = "TarosMarbleTemple",
			baseMaterial = Enum.Material.Marble,
			defaultColor = Color3.fromRGB(212, 206, 194),
			reflectance = 0.08,
			isMetal = false,
			studsPerTile = 8,
		},
		TarosVictorianBrick = {
			name = "TarosVictorianBrick",
			baseMaterial = Enum.Material.Brick,
			defaultColor = Color3.fromRGB(124, 76, 62),
			reflectance = 0.00,
			isMetal = false,
			studsPerTile = 6,
		},
		TarosBiomeLeaf = {
			name = "TarosBiomeLeaf",
			baseMaterial = Enum.Material.LeafyGrass,
			defaultColor = Color3.fromRGB(62, 112, 68),
			reflectance = 0.00,
			isMetal = false,
			studsPerTile = 6,
		},
		TarosVolcanicBasalt = {
			name = "TarosVolcanicBasalt",
			baseMaterial = Enum.Material.Basalt,
			defaultColor = Color3.fromRGB(48, 42, 46),
			reflectance = 0.04,
			isMetal = false,
			studsPerTile = 8,
		},
		TarosGlacierIce = {
			name = "TarosGlacierIce",
			baseMaterial = Enum.Material.Ice,
			defaultColor = Color3.fromRGB(162, 202, 217),
			reflectance = 0.22,
			isMetal = false,
			studsPerTile = 6,
		},

		-- === Shared Architectural & Character Trim Helpers ===
		TarosWarmPlaster = {
			name = "TarosWarmPlaster",
			baseMaterial = Enum.Material.SmoothPlastic,
			defaultColor = Color3.fromRGB(196, 188, 170),
			reflectance = 0.02,
			isMetal = false,
			studsPerTile = 6,
		},
		TarosLeatherWrap = {
			name = "TarosLeatherWrap",
			baseMaterial = Enum.Material.Fabric,
			defaultColor = Color3.fromRGB(48, 36, 30),
			reflectance = 0.00,
			isMetal = false,
			studsPerTile = 4,
		},
		TarosEmissiveCore = {
			name = "TarosEmissiveCore",
			baseMaterial = Enum.Material.Glass,
			defaultColor = Color3.fromRGB(217, 188, 118),
			reflectance = 0.08,
			isMetal = false,
			studsPerTile = 2,
			isEmissive = true,
		},
	}
end

PbrPalette.PRESETS = makePresets()
PbrPalette.MATTE_ROUGHNESS_MIN = 0.42

PbrPalette.PRESET_NAMES = {
	"TarosAgedTimber",
	"TarosWeatheredSlate",
	"TarosCarvedStone",
	"TarosForgedSteel",
	"TarosBrushedBrass",
	"TarosObsidianAura",
	"TarosSailCanvas",
	"TarosMarbleTemple",
	"TarosVictorianBrick",
	"TarosBiomeLeaf",
	"TarosVolcanicBasalt",
	"TarosGlacierIce",
	"TarosWarmPlaster",
	"TarosLeatherWrap",
	"TarosEmissiveCore",
}

local _materialServiceRef: Instance? = nil
local _materialServiceChecked = false

local function getMaterialService(): Instance?
	if _materialServiceChecked then
		return _materialServiceRef
	end
	_materialServiceChecked = true
	local ok, svc = pcall(function()
		return game:GetService("MaterialService")
	end)
	if ok and svc then
		_materialServiceRef = svc
	end
	return _materialServiceRef
end

function PbrPalette.isSafeBasePartMaterial(mat: Enum.Material): boolean
	local ok, matName = pcall(function()
		return mat.Name
	end)
	if not ok or typeof(matName) ~= "string" then
		return true
	end
	return FORBIDDEN_BASEPART_MATERIALS[matName] ~= true
end

function PbrPalette.clampAlbedo(color: Color3, isMetal: boolean?): Color3
	local minVal = if isMetal then PbrPalette.METAL_MIN else PbrPalette.DIELECTRIC_MIN
	local maxVal = if isMetal then PbrPalette.METAL_MAX else PbrPalette.DIELECTRIC_MAX
	local r = math.clamp(color.R, minVal, maxVal)
	local g = math.clamp(color.G, minVal, maxVal)
	local b = math.clamp(color.B, minVal, maxVal)
	return Color3.new(r, g, b)
end

function PbrPalette.getPreset(presetName: string): PresetDef?
	return PbrPalette.PRESETS[presetName]
end

local function sanitizeSurfaceAppearanceEmissive(part: BasePart)
	local okFind, sa = pcall(function()
		return (part :: any):FindFirstChildOfClass("SurfaceAppearance")
	end)
	if not okFind or not sa then
		return
	end
	pcall(function()
		local saAny: any = sa
		local mask = saAny.EmissiveMaskContent
		if mask == nil or mask == Content.none or tostring(mask) == "" then
			saAny.EmissiveStrength = 0
		end
	end)
end

function PbrPalette.applySurface(part: BasePart, presetName: string, overrideColor: Color3?): boolean
	local preset = PbrPalette.PRESETS[presetName]
	if not preset then
		return false
	end

	local mat = preset.baseMaterial
	if not PbrPalette.isSafeBasePartMaterial(mat) then
		mat = Enum.Material.Slate
	end

	local rawColor = overrideColor or preset.defaultColor
	local finalColor: Color3
	if preset.isEmissive then
		finalColor = Color3.new(
			math.clamp(rawColor.R, PbrPalette.DIELECTRIC_MIN, PbrPalette.DIELECTRIC_MAX),
			math.clamp(rawColor.G, PbrPalette.DIELECTRIC_MIN, PbrPalette.DIELECTRIC_MAX),
			math.clamp(rawColor.B, PbrPalette.DIELECTRIC_MIN, PbrPalette.DIELECTRIC_MAX)
		)
	else
		finalColor = PbrPalette.clampAlbedo(rawColor, preset.isMetal)
	end

	part.Material = mat
	part.Color = finalColor
	part.Reflectance = if preset.isMetal then preset.reflectance else math.min(preset.reflectance, 0.14)
	sanitizeSurfaceAppearanceEmissive(part)

	-- Attach MaterialVariant ONLY if an edit-time MaterialVariant with matching name exists in MaterialService
	local ms = getMaterialService()
	if ms then
		local variant = ms:FindFirstChild(presetName)
		if variant and variant:IsA("MaterialVariant") then
			part.MaterialVariant = presetName
		end
	end

	return true
end

export type PrebakedSurfaceAsset = {
	resolution: number,
	enabled: boolean,
	colorMap: string,
	normalMap: string,
	metalnessMap: string,
	roughnessMap: string,
}

PbrPalette.PREBAKED_SURFACE_ASSETS = {
	Timber = { resolution = 512, enabled = false, colorMap = "", normalMap = "", metalnessMap = "", roughnessMap = "" },
	Stone = { resolution = 512, enabled = false, colorMap = "", normalMap = "", metalnessMap = "", roughnessMap = "" },
	Metal = { resolution = 512, enabled = false, colorMap = "", normalMap = "", metalnessMap = "", roughnessMap = "" },
	Brass = { resolution = 512, enabled = false, colorMap = "", normalMap = "", metalnessMap = "", roughnessMap = "" },
	Canvas = { resolution = 512, enabled = false, colorMap = "", normalMap = "", metalnessMap = "", roughnessMap = "" },
	HerbPod = { resolution = 512, enabled = false, colorMap = "", normalMap = "", metalnessMap = "", roughnessMap = "" },
} :: { [string]: PrebakedSurfaceAsset }

function PbrPalette.getPrebakedPreloadIds(): { string }
	local seen: { [string]: boolean } = {}
	local out: { string } = {}
	for _, desc in pairs(PbrPalette.PREBAKED_SURFACE_ASSETS) do
		if desc.enabled then
			for _, id in ipairs({ desc.colorMap, desc.normalMap, desc.metalnessMap, desc.roughnessMap }) do
				if id ~= "" and not seen[id] then
					seen[id] = true
					table.insert(out, id)
				end
			end
		end
	end
	table.sort(out)
	return out
end

return PbrPalette
