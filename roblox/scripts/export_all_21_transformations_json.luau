--!strict
-- Lune exporter: emits reports/transformations/transformations_manifest.json (21 Beast morphs, 4 rig families)
-- Run: lune run roblox/scripts/export_all_21_transformations_json.luau

local fs = require("@lune/fs")
local serde = require("@lune/serde")

local function ensureDir(path: string)
	if not fs.isDir(path) then
		fs.writeDir(path)
	end
end

local base = if fs.isDir("roblox") then "roblox/" else ""

type MorphEntry = {
	index: number,
	id: string,
	name: string,
	rigFamily: string,
	heightStuds: number,
	hipHeight: number,
	dorsalMounts: number,
}

-- Locked Q18 counts: Colossal=9, Serpentine=4, Digitigrade=4, Raptor=4 (total = 21)
local SPECS: { { id: string, rigFamily: string, height: number } } = {
	-- Colossal (9)
	{ id = "beast_morph_behemoth", rigFamily = "Colossal", height = 20 },
	{ id = "beast_morph_mammoth", rigFamily = "Colossal", height = 22 },
	{ id = "beast_morph_bison", rigFamily = "Colossal", height = 16 },
	{ id = "beast_morph_rhino", rigFamily = "Colossal", height = 17 },
	{ id = "beast_morph_elephant", rigFamily = "Colossal", height = 21 },
	{ id = "beast_morph_turtle", rigFamily = "Colossal", height = 14 },
	{ id = "beast_morph_crab_juggernaut", rigFamily = "Colossal", height = 15 },
	{ id = "beast_morph_golem_colossus", rigFamily = "Colossal", height = 24 },
	{ id = "beast_morph_giraffe_warden", rigFamily = "Colossal", height = 26 },
	-- Serpentine (4)
	{ id = "beast_morph_leviathan", rigFamily = "Serpentine", height = 18 },
	{ id = "beast_morph_serpent", rigFamily = "Serpentine", height = 16 },
	{ id = "beast_morph_basilisk", rigFamily = "Serpentine", height = 17 },
	{ id = "beast_morph_wyrm", rigFamily = "Serpentine", height = 20 },
	-- Digitigrade (4)
	{ id = "beast_morph_lion", rigFamily = "Digitigrade", height = 13 },
	{ id = "beast_morph_wolf_alpha", rigFamily = "Digitigrade", height = 12 },
	{ id = "beast_morph_jackal_reaper", rigFamily = "Digitigrade", height = 13 },
	{ id = "beast_morph_hound_ashen", rigFamily = "Digitigrade", height = 12 },
	-- Raptor (4)
	{ id = "beast_morph_falcon", rigFamily = "Raptor", height = 14 },
	{ id = "beast_morph_griffin", rigFamily = "Raptor", height = 16 },
	{ id = "beast_morph_phoenix_sovereign", rigFamily = "Raptor", height = 17 },
	{ id = "beast_morph_storm_albatross", rigFamily = "Raptor", height = 15 },
}

local items: { MorphEntry } = {}
for i, sp in ipairs(SPECS) do
	table.insert(items, {
		index = i,
		id = sp.id,
		name = string.gsub(sp.id, "beast_morph_", ""),
		rigFamily = sp.rigFamily,
		heightStuds = sp.height,
		hipHeight = math.floor(sp.height * 0.28 * 100) / 100,
		dorsalMounts = 4,
	})
end

local reportsDir = base .. "reports"
local outDir = reportsDir .. "/transformations"
ensureDir(reportsDir)
ensureDir(outDir)

local payload = {
	pillar = "Transformations",
	totalTransformations = #items,
	rigFamilyCounts = { Colossal = 9, Serpentine = 4, Digitigrade = 4, Raptor = 4 },
	angles = { "01_three_quarter", "02_side_profile", "03_rear_dorsal" },
	expectedFrames = #items * 3,
	items = items,
}

fs.writeFile(outDir .. "/transformations_manifest.json", serde.encode("json", payload, true))
print(string.format("[export_all_21_transformations_json] wrote %d morphs (%d frames) -> %s/transformations_manifest.json", #items, #items * 3, outDir))
