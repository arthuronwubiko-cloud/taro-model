--!strict
-- Lune exporter: emits reports/effects/vfx_suites_manifest.json (32 layered 3D VFX suites)
-- Run: lune run roblox/scripts/export_all_32_vfx_suites_json.luau

local fs = require("@lune/fs")
local serde = require("@lune/serde")

local function ensureDir(path: string)
	if not fs.isDir(path) then
		fs.writeDir(path)
	end
end

local base = if fs.isDir("roblox") then "roblox/" else ""

type VfxEntry = {
	index: number,
	id: string,
	name: string,
	family: string,
	archetype: string,
	radiusStuds: number,
}

local FAMILIES = {
	"kinetic_slash", "earth_shatter", "thermal_plume", "tempest_arc",
	"frost_crystal", "void_sigil", "maritime_surge", "brass_salvo",
}

local ARCHETYPES = { "cone", "annular_ring", "beam", "impact_crater", "dome", "pillar" }

local SUITE_NAMES = {
	"gale_crescent_slash", "iron_bastion_slam", "ember_furnace_erupt", "voltaic_coil_chain",
	"glacier_fang_burst", "obsidian_seal_collapse", "tidal_mwall_breaker", "clockwork_mortar_salvo",
	"crimson_lance_pierce", "sandstone_fault_rift", "cinder_column_rise", "storm_bell_shockwave",
	"hoarfrost_ring_sweep", "astral_tether_beam", "abyssal_whirlpool_eye", "brass_flak_curtain",
	"saber_ribbon_flurry", "basalt_pillar_volley", "sulfur_vent_geyser", "arc_compass_pulse",
	"rime_spire_prison", "eclipse_halo_nova", "brine_cannon_wake", "steam_piston_uppercut",
	"tarot_card_fan_arc", "anchor_crater_drop", "phosphor_flare_bloom", "thunderhead_anvil",
	"iceberg_sheer_wedge", "cipher_sigil_bind", "monsoon_funnel_cone", "dreadnought_broadside",
}

local items: { VfxEntry } = {}
for i = 1, 32 do
	local id = SUITE_NAMES[i] or string.format("vfx_suite_%02d", i)
	local family = FAMILIES[((i - 1) % #FAMILIES) + 1]
	local archetype = ARCHETYPES[((i - 1) % #ARCHETYPES) + 1]
	table.insert(items, {
		index = i,
		id = id,
		name = string.gsub(id, "_", " "),
		family = family,
		archetype = archetype,
		radiusStuds = 10 + ((i * 5) % 24),
	})
end

local reportsDir = base .. "reports"
local outDir = reportsDir .. "/effects"
ensureDir(reportsDir)
ensureDir(outDir)

local payload = {
	pillar = "VFX_Suites",
	totalSuites = #items,
	angles = { "01_peak_frame", "02_hitbox_overlay", "03_action_angle" },
	expectedFrames = #items * 3,
	items = items,
}

fs.writeFile(outDir .. "/vfx_suites_manifest.json", serde.encode("json", payload, true))
print(string.format("[export_all_32_vfx_suites_json] wrote %d suites (%d frames) -> %s/vfx_suites_manifest.json", #items, #items * 3, outDir))
