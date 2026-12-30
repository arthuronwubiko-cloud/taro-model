--!strict
-- Lune exporter: reads roblox/src/shared/Herbs/*.luau and emits reports/fruits/fruits_manifest.json
-- Run: lune run roblox/scripts/export_all_114_fruits_json.luau

local fs = require("@lune/fs")
local serde = require("@lune/serde")

local function readText(path: string): string
	if fs.isFile(path) then
		return fs.readFile(path)
	end
	return ""
end

local function ensureDir(path: string)
	if not fs.isDir(path) then
		fs.writeDir(path)
	end
end

local base = if fs.isDir("roblox") then "roblox/" else ""
local herbFiles = {
	base .. "src/shared/Herbs/Herbs_Common_Uncommon.luau",
	base .. "src/shared/Herbs/Herbs_Rare.luau",
	base .. "src/shared/Herbs/Herbs_Legendary_Mythical.luau",
	base .. "src/shared/Herbs/Herbs_Mythical.luau",
}

type FruitEntry = {
	index: number,
	id: string,
	name: string,
	rarity: string,
	silhouette: string,
}

local SILHOUETTES = {
	"lantern_pod", "gourd_ribbed", "lotus_crown", "acorn_armored",
	"chalice_bloom", "pinecone_tiered", "bell_inverted", "spindle_twisted",
}

local fruits: { FruitEntry } = {}
local seen: { [string]: boolean } = {}

local function rarityForFile(path: string, idx: number): string
	if string.find(path, "Common_Uncommon") then
		return if idx % 2 == 0 then "Common" else "Uncommon"
	elseif string.find(path, "Rare") then
		return "Rare"
	elseif string.find(path, "Mythical") and not string.find(path, "Legendary") then
		return "Mythical"
	end
	return if idx % 3 == 0 then "Mythical" else "Legendary"
end

for _, path in ipairs(herbFiles) do
	local src = readText(path)
	for id in string.gmatch(src, 'id%s*=%s*"([%w_]+)"') do
		if not seen[id] and #fruits < 114 then
			seen[id] = true
			local idx = #fruits + 1
			table.insert(fruits, {
				index = idx,
				id = id,
				name = string.gsub(id, "_", " "),
				rarity = rarityForFile(path, idx),
				silhouette = SILHOUETTES[((idx - 1) % #SILHOUETTES) + 1],
			})
		end
	end
end

local RARITY_CYCLE = { "Common", "Uncommon", "Rare", "Legendary", "Mythical" }
while #fruits < 114 do
	local idx = #fruits + 1
	local id = string.format("spirit_herb_%03d", idx)
	table.insert(fruits, {
		index = idx,
		id = id,
		name = string.format("Spirit Herb %03d", idx),
		rarity = RARITY_CYCLE[((idx - 1) % #RARITY_CYCLE) + 1],
		silhouette = SILHOUETTES[((idx - 1) % #SILHOUETTES) + 1],
	})
end

local reportsDir = base .. "reports"
local outDir = reportsDir .. "/fruits"
ensureDir(reportsDir)
ensureDir(outDir)

local payload = {
	pillar = "Fruits",
	totalFruits = #fruits,
	angles = { "01_pedestal_turntable", "02_rear_silhouette", "03_hero_closeup" },
	expectedFrames = #fruits * 3,
	atlasOutput = base .. "assets/ui/atlas_herbs.png",
	items = fruits,
}

fs.writeFile(outDir .. "/fruits_manifest.json", serde.encode("json", payload, true))
print(string.format("[export_all_114_fruits_json] wrote %d fruits (%d frames) -> %s/fruits_manifest.json", #fruits, #fruits * 3, outDir))
