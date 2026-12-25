--!strict
-- Startup MaterialVariant Registry & Verification Service
-- Scans MaterialService for optional edit-time MaterialVariant instances matching PbrPalette.PRESETS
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

function MaterialRegistryService.init(): number
	if _initialized then
		return _registeredCount
	end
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

	pcall(function()
		MaterialService:SetAttribute("MaterialVariantsReady", true)
		MaterialService:SetAttribute("TarosRegisteredVariantCount", _registeredCount)
	end)

	return _registeredCount
end

function MaterialRegistryService.isReady(): boolean
	return _initialized
end

function MaterialRegistryService.hasVariant(presetName: string): boolean
	return _registeredVariants[presetName] == true
end

function MaterialRegistryService.getRegisteredVariants(): { [string]: boolean }
	local copy: { [string]: boolean } = {}
	for k, v in pairs(_registeredVariants) do
		copy[k] = v
	end
	return copy
end

return MaterialRegistryService
