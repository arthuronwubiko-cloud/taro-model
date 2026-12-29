--!strict
-- Explicit Phase Specs for all 39 Slot-[3] Weapons x 2 Skills (Z, X) = 78 Moves.
-- Uses canonical SkillPhaseExecutor primitive names:
--   windup, dash, hitbox, aoeBurst, projectile, beam, cone, tether, trap, buff, debuff, heal, knockback, detonate.
-- Leaf module: zero internal requires (prevents circular dependencies).

export type WeaponStatusTag = "Frost" | "Scorch" | "Storm" | "Focus"

export type WeaponPhaseDef = {
	primitive: string,
	duration: number,
	range: number?,
	radius: number?,
	angleDeg: number?,
	dmgRatio: number?,
	speed: number?,
	impulse: number?,
	statusTag: WeaponStatusTag?,
	buffStat: string?,
	debuffStat: string?,
	healPct: number?,
}

export type WeaponMoveSpec = {
	weaponId: string,
	key: "Z" | "X",
	category: string,
	name: string,
	energy: number,
	cooldown: number,
	guardBreak: boolean,
	statusTag: WeaponStatusTag?,
	phases: { WeaponPhaseDef },
}

local WeaponSkillSpecs = {}

-- Exact 39 Weapon IDs & categories mirroring WeaponsCatalog.ORDER
local WEAPON_META: { { id: string, category: string, zName: string, xName: string, tag: WeaponStatusTag } } = {
	{ id = "iron_shortsword", category = "Sword", zName = "Steel Lunge", xName = "Cross-Slash", tag = "Focus" },
	{ id = "longsword", category = "Sword", zName = "Knight's Thrust", xName = "Cleaving Arc", tag = "Focus" },
	{ id = "katana", category = "Sword", zName = "Draw Cut", xName = "Petal Flurry", tag = "Focus" },
	{ id = "nguni_assegai", category = "Spear", zName = "Thrust Volley", xName = "Sky Vault", tag = "Storm" },
	{ id = "yoruba_ida", category = "Sword", zName = "Sun Cleave", xName = "Wide Arc", tag = "Scorch" },
	{ id = "brass_gauntlets", category = "Gauntlet", zName = "Knuckle Rush", xName = "Breaker Slam", tag = "Scorch" },
	{ id = "greatsword", category = "Sword", zName = "Heavy Sweep", xName = "Titan Guillotine", tag = "Scorch" },
	{ id = "shadow_reaper_claws", category = "Claw", zName = "Umbral Rend", xName = "Shadow Rake", tag = "Frost" },
	{
		id = "dragonsteel_astral_blade",
		category = "Sword",
		zName = "Astral Fang",
		xName = "Starlight Sever",
		tag = "Storm",
	},
	{ id = "cutlass", category = "Sword", zName = "Boarding Slash", xName = "Sea Cleave", tag = "Focus" },
	{ id = "dual_katana", category = "Sword", zName = "Twin Fang", xName = "Cross Hurricane", tag = "Storm" },
	{ id = "iron_mace", category = "Sword", zName = "Crushing Blow", xName = "Iron Shockwave", tag = "Scorch" },
	{ id = "triple_katana", category = "Sword", zName = "Tri-Slash", xName = "Tempest Coil", tag = "Storm" },
	{ id = "pipe", category = "Sword", zName = "Iron Swing", xName = "Steam Burst", tag = "Scorch" },
	{ id = "dual_headed_blade", category = "Sword", zName = "Twin Lance", xName = "Reaper Spin", tag = "Focus" },
	{ id = "soul_cane", category = "Sword", zName = "Frost Thrust", xName = "Glacial Waltzing", tag = "Frost" },
	{ id = "bisento", category = "Spear", zName = "Polearm Breaker", xName = "Earthsplitter", tag = "Scorch" },
	{ id = "eclipse_katana", category = "Sword", zName = "Dusk Sever", xName = "Eclipse Nova", tag = "Frost" },
	{
		id = "mythical_pagoda_triblade",
		category = "Sword",
		zName = "Pagoda Arc",
		xName = "Tri-Blade Judgement",
		tag = "Storm",
	},
	{ id = "flintlock", category = "Gun", zName = "Lead Snap", xName = "Powder Blast", tag = "Scorch" },
	{ id = "musket", category = "Gun", zName = "Piercing Ball", xName = "Bayonet Lunge", tag = "Focus" },
	{ id = "harbor_revolver", category = "Gun", zName = "Quick Draw", xName = "Fan the Hammer", tag = "Scorch" },
	{ id = "harbor_blunderbuss", category = "Gun", zName = "Buckshot Cone", xName = "Cannon Kick", tag = "Scorch" },
	{ id = "astral_rifle", category = "Gun", zName = "Starlight Shot", xName = "Rail Beam", tag = "Storm" },
	{ id = "starter_iron_cutlass", category = "Sword", zName = "Dockside Slash", xName = "Anchor Arc", tag = "Focus" },
	{ id = "harbor_brass_katana", category = "Sword", zName = "Brass Draw", xName = "Gilded Flurry", tag = "Focus" },
	{ id = "foundry_steam_pipe", category = "Spear", zName = "Valve Jab", xName = "Boiler Vent", tag = "Scorch" },
	{
		id = "high_port_officer_sabre",
		category = "Sword",
		zName = "Officer Parry-Step",
		xName = "Broadside Cut",
		tag = "Focus",
	},
	{ id = "aegis_twin_halberd", category = "Spear", zName = "Halberd Sweep", xName = "Bastion Impale", tag = "Frost" },
	{
		id = "tempest_storm_trident",
		category = "Spear",
		zName = "Lightning Prong",
		xName = "Maelstrom Surge",
		tag = "Storm",
	},
	{
		id = "carmilla_crimson_rapier",
		category = "Sword",
		zName = "Needle Lunge",
		xName = "Crimson Waltz",
		tag = "Frost",
	},
	{ id = "ferryman_soul_scythe", category = "Spear", zName = "Soul Reap", xName = "Tide of Ash", tag = "Frost" },
	{ id = "sky_pagoda_katana", category = "Sword", zName = "Cloud Cleave", xName = "Zenith Cyclone", tag = "Storm" },
	{
		id = "starlight_astral_greatsword",
		category = "Sword",
		zName = "Comet Edge",
		xName = "Astral Crater",
		tag = "Storm",
	},
	{
		id = "harbor_gaslamp_flintlock",
		category = "Gun",
		zName = "Lamp-Flare Shot",
		xName = "Oil Ignition",
		tag = "Scorch",
	},
	{ id = "foundry_rivet_carbine", category = "Gun", zName = "Rivet Burst", xName = "Pressure Slug", tag = "Scorch" },
	{
		id = "alabaster_jezail_rifle",
		category = "Gun",
		zName = "Marksman Bolt",
		xName = "Piercing Volley",
		tag = "Focus",
	},
	{
		id = "cathedral_voltaic_coilgun",
		category = "Gun",
		zName = "Voltaic Arc",
		xName = "Overcharge Beam",
		tag = "Storm",
	},
	{
		id = "starlight_arquebus",
		category = "Gun",
		zName = "Starlight Lance",
		xName = "Celestial Volley",
		tag = "Storm",
	},
}

local function buildZPhases(category: string, tag: WeaponStatusTag): { WeaponPhaseDef }
	if category == "Gun" then
		return {
			{ primitive = "windup", duration = 0.08 },
			{
				primitive = "projectile",
				duration = 0.14,
				range = 98,
				radius = 4.5,
				speed = 220,
				dmgRatio = 0.85,
				statusTag = tag,
			},
			{ primitive = "debuff", duration = 0.05, range = 98, radius = 5.0, debuffStat = "slow" },
		}
	elseif category == "Spear" then
		return {
			{ primitive = "windup", duration = 0.10 },
			{ primitive = "dash", duration = 0.14, range = 20 },
			{ primitive = "hitbox", duration = 0.12, range = 16, radius = 8.5, dmgRatio = 1.0, statusTag = tag },
		}
	elseif category == "Gauntlet" or category == "Claw" then
		return {
			{ primitive = "windup", duration = 0.07 },
			{ primitive = "dash", duration = 0.12, range = 16 },
			{ primitive = "cone", duration = 0.14, range = 14, angleDeg = 68, dmgRatio = 0.95, statusTag = tag },
		}
	else
		return {
			{ primitive = "windup", duration = 0.08 },
			{ primitive = "dash", duration = 0.12, range = 18 },
			{ primitive = "hitbox", duration = 0.12, range = 14, radius = 9.0, dmgRatio = 1.0, statusTag = tag },
		}
	end
end

local function buildXPhases(category: string, tag: WeaponStatusTag): { WeaponPhaseDef }
	if category == "Gun" then
		return {
			{ primitive = "windup", duration = 0.14 },
			{ primitive = "beam", duration = 0.20, range = 112, radius = 6.5, dmgRatio = 1.15, statusTag = tag },
			{ primitive = "knockback", duration = 0.08, range = 28, impulse = 36 },
		}
	elseif category == "Spear" then
		return {
			{ primitive = "windup", duration = 0.14 },
			{ primitive = "cone", duration = 0.16, range = 20, angleDeg = 82, dmgRatio = 0.72, statusTag = tag },
			{ primitive = "aoeBurst", duration = 0.18, range = 18, radius = 15.0, dmgRatio = 0.58, statusTag = tag },
			{ primitive = "knockback", duration = 0.08, range = 18, impulse = 42 },
		}
	elseif category == "Gauntlet" or category == "Claw" then
		return {
			{ primitive = "windup", duration = 0.14 },
			{ primitive = "aoeBurst", duration = 0.18, range = 14, radius = 15.5, dmgRatio = 1.15, statusTag = tag },
			{ primitive = "knockback", duration = 0.08, range = 16, impulse = 48 },
			{ primitive = "detonate", duration = 0.10, range = 16, radius = 14.0, dmgRatio = 0.25 },
		}
	else
		return {
			{ primitive = "windup", duration = 0.14 },
			{ primitive = "cone", duration = 0.16, range = 18, angleDeg = 90, dmgRatio = 0.80, statusTag = tag },
			{ primitive = "detonate", duration = 0.12, range = 18, radius = 13.0, dmgRatio = 0.45, statusTag = tag },
		}
	end
end

local SPECS: { [string]: WeaponMoveSpec } = {}
local ALL_LIST: { WeaponMoveSpec } = {}

for _, meta in ipairs(WEAPON_META) do
	local zKey = meta.id .. ":Z"
	local zSpec: WeaponMoveSpec = {
		weaponId = meta.id,
		key = "Z",
		category = meta.category,
		name = meta.zName,
		energy = 18,
		cooldown = if meta.category == "Gun" then 3.2 else 3.8,
		guardBreak = false,
		statusTag = meta.tag,
		phases = buildZPhases(meta.category, meta.tag),
	}
	SPECS[zKey] = zSpec
	table.insert(ALL_LIST, zSpec)

	local xKey = meta.id .. ":X"
	local xSpec: WeaponMoveSpec = {
		weaponId = meta.id,
		key = "X",
		category = meta.category,
		name = meta.xName,
		energy = 28,
		cooldown = if meta.category == "Gun" then 5.8 else 6.4,
		guardBreak = true,
		statusTag = meta.tag,
		phases = buildXPhases(meta.category, meta.tag),
	}
	SPECS[xKey] = xSpec
	table.insert(ALL_LIST, xSpec)
end

WeaponSkillSpecs.WEAPON_COUNT = #WEAPON_META
WeaponSkillSpecs.MOVE_COUNT = #ALL_LIST

function WeaponSkillSpecs.getSpec(weaponId: string, key: string): WeaponMoveSpec?
	if type(weaponId) ~= "string" or type(key) ~= "string" then return nil end
	return SPECS[weaponId .. ":" .. string.upper(key)]
end

function WeaponSkillSpecs.getAllSpecs(): { WeaponMoveSpec } return ALL_LIST end

function WeaponSkillSpecs.count(): number return #ALL_LIST end

return WeaponSkillSpecs
