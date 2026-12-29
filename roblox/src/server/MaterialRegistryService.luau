--!strict
-- Startup MaterialVariant Registry & Verification Service
-- Scans MaterialService for optional edit-time MaterialVariant instances matching PbrPalette.PRESETS
-- (including faceted/ribbed botanical herb pod presets with linear seams)
-- and publishes MaterialVariantsReady on MaterialService.
-- ZERO PluginSecurity writes, ZERO Use2022Materials / Use2022MaterialsXml writes, ZERO runtime Lighting.Technology writes.

local MaterialService = game:GetService("MaterialService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local PbrPalette = require(Shared:WaitForChild("PbrPalette"))

local MaterialRegistryService = {}

local _initialized = false
local _registeredVariants: { [string]: boolean } = {}
local _registeredCount = 0

-- Faceted/ribbed botanical Spirit Herb pod preset alias (matte RGB <= 217, strictly linear ribs)
local HERB_POD_PRESET_NAME = "TarosHerbPodRibbed"

function MaterialRegistryService.init(): number
	if _initialized then return _registeredCount end
	_initialized = true
	table.clear(_registeredVariants)
	_registeredCount = 0

	for _, presetName in ipairs(PbrPalette.PRESET_NAMES) do
		local found = MaterialService:FindFirstChild(presetName)
		if found and found:IsA("MaterialVariant") then
			_registeredVariants[presetName] = true
			_registeredCount += 1
		end
	end

	-- Optional faceted herb pod MaterialVariant lookup (fallback handled cleanly via PbrMaterialInit)
	local podVariant = MaterialService:FindFirstChild(HERB_POD_PRESET_NAME)
	if podVariant and podVariant:IsA("MaterialVariant") and not _registeredVariants[HERB_POD_PRESET_NAME] then
		_registeredVariants[HERB_POD_PRESET_NAME] = true
		_registeredCount += 1
	end

	pcall(function()
		MaterialService:SetAttribute("MaterialVariantsReady", true)
		MaterialService:SetAttribute("TarosRegisteredVariantCount", _registeredCount)
		MaterialService:SetAttribute("TarosHerbPodStyle", "FacetedRibbed")
		MaterialService:SetAttribute("TarosNormalConvention", PbrPalette.NORMAL_MAP_CONVENTION)
		MaterialService:SetAttribute("TarosVariantTileMinStuds", PbrPalette.MATERIAL_VARIANT_TILE_MIN)
		MaterialService:SetAttribute("TarosVariantTileMaxStuds", PbrPalette.MATERIAL_VARIANT_TILE_MAX)
		MaterialService:SetAttribute("TarosSubstanceSrgbRange", "35-217")
	end)

	return _registeredCount
end

function MaterialRegistryService.isReady(): boolean return _initialized end

function MaterialRegistryService.hasVariant(presetName: string): boolean return _registeredVariants[presetName] == true end

function MaterialRegistryService.getHerbPodPresetName(): string return HERB_POD_PRESET_NAME end

function MaterialRegistryService.getRegisteredVariants(): { [string]: boolean }
	local copy: { [string]: boolean } = {}
	for k, v in pairs(_registeredVariants) do
		copy[k] = v
	end
	return copy
end

return MaterialRegistryService
