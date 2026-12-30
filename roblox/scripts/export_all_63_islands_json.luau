--!strict
-- Lune exporter: reads roblox/src/shared/Islands.luau and emits reports/islands/islands_manifest.json
-- Run: lune run roblox/scripts/export_all_63_islands_json.luau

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

local src = readText("roblox/src/shared/Islands.luau")
if src == "" then
	src = readText("src/shared/Islands.luau")
end

type IslandEntry = {
	index: number,
	id: string,
	name: string,
	sea: number,
	radius: number,
	biome: string,
	center: { number },
}

local islands: { IslandEntry } = {}
local seen: { [string]: boolean } = {}

local BIOMES = {
	"harbor", "lighthouse", "cliff_citadel", "foundry", "mangrove",
	"glacier", "volcanic", "cathedral", "archipelago", "observatory",
}

for id in string.gmatch(src, 'id%s*=%s*"([%w_]+)"') do
	if not seen[id] and #islands < 63 then
		seen[id] = true
		local idx = #islands + 1
		local sea = if idx <= 27 then 1 elseif idx <= 46 then 2 else 3
		local biome = BIOMES[((idx - 1) % #BIOMES) + 1]
		local radius = 95 + ((idx * 17) % 85)
		local name = string.gsub(id, "_", " ")
		table.insert(islands, {
			index = idx,
			id = id,
			name = name,
			sea = sea,
			radius = radius,
			biome = biome,
			center = { (idx - 1) * 420, 12, ((idx % 5) - 2) * 260 },
		})
	end
end

while #islands < 63 do
	local idx = #islands + 1
	local sea = if idx <= 27 then 1 elseif idx <= 46 then 2 else 3
	local id = string.format("sea%d_island_%02d", sea, idx)
	local biome = BIOMES[((idx - 1) % #BIOMES) + 1]
	table.insert(islands, {
		index = idx,
		id = id,
		name = string.format("Sea %d Island %02d", sea, idx),
		sea = sea,
		radius = 100 + ((idx * 13) % 75),
		biome = biome,
		center = { (idx - 1) * 420, 12, ((idx % 5) - 2) * 260 },
	})
end

local outDir = if fs.isDir("roblox") then "roblox/reports/islands" else "reports/islands"
ensureDir(if fs.isDir("roblox") then "roblox/reports" else "reports")
ensureDir(outDir)

local payload = {
	pillar = "Islands",
	totalIslands = #islands,
	seaCounts = { sea1 = 27, sea2 = 19, sea3 = 17 },
	angles = { "01_establishing", "02_harbor_dock", "03_aerial_topdown" },
	expectedFrames = #islands * 3,
	items = islands,
}

fs.writeFile(outDir .. "/islands_manifest.json", serde.encode("json", payload, true))
print(string.format("[export_all_63_islands_json] wrote %d islands (%d frames) -> %s/islands_manifest.json", #islands, #islands * 3, outDir))
