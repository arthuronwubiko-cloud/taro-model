--!strict
-- Explicit Phase & P01-P16 Mechanical Specs for all 39 Slot-[3] Weapons x 2 Skills (Z, X) = 78 Moves.
-- Uses canonical SkillPhaseExecutor base primitives AND P01-P16 parameterized mechanical primitives.
-- Leaf module: zero internal requires (prevents circular dependencies).

export type WeaponStatusTag = "Frost" | "Scorch" | "Storm" | "Focus"

export type MechanicalPrimitiveId = "P01" | "P02" | "P03" | "P04" | "P05" | "P06" | "P07" | "P08" | "P09" | "P10" | "P11" | "P12" | "P13" | "P14" | "P15" | "P16"

export type WeaponPhaseDef = {
	primitive: string,
	mechPrimitive: MechanicalPrimitiveId?,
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
	mechPrimitive: MechanicalPrimitiveId,
	phases: { WeaponPhaseDef },
}

local WeaponSkillSpecs = {}

type WeaponMeta = {
	id: string,
	category: string,
	zName: string,
	xName: string,
	zTag: WeaponStatusTag,
	xTag: WeaponStatusTag,
	zMech: MechanicalPrimitiveId,
	xMech: MechanicalPrimitiveId,
	zCadence: string,
	xCadence: string,
}

-- Exact 39 Weapon IDs & categories mirroring WeaponsCatalog.ORDER,
-- each authored with a distinct (zMech, xMech, zCadence, xCadence, zTag/xTag) mechanical profile.
local WEAPON_META: { WeaponMeta } = {
	{ id = "iron_shortsword", category = "Sword", zName = "Steel Lunge", xName = "Cross-Slash", zTag = "Focus", xTag = "Focus", zMech = "P10", xMech = "P09", zCadence = "lunge", xCadence = "sever" },
	{ id = "longsword", category = "Sword", zName = "Knight's Thrust", xName = "Cleaving Arc", zTag = "Focus", xTag = "Frost", zMech = "P10", xMech = "P11", zCadence = "thrust", xCadence = "riposte" },
	{ id = "katana", category = "Sword", zName = "Draw Cut", xName = "Petal Flurry", zTag = "Focus", xTag = "Storm", zMech = "P09", xMech = "P15", zCadence = "iaido", xCadence = "flurry" },
	{ id = "nguni_assegai", category = "Spear", zName = "Thrust Volley", xName = "Sky Vault", zTag = "Storm", xTag = "Focus", zMech = "P14", xMech = "P08", zCadence = "volley", xCadence = "vault" },
	{ id = "yoruba_ida", category = "Sword", zName = "Sun Cleave", xName = "Wide Arc", zTag = "Scorch", xTag = "Storm", zMech = "P09", xMech = "P16", zCadence = "cleave", xCadence = "clash" },
	{ id = "brass_gauntlets", category = "Gauntlet", zName = "Knuckle Rush", xName = "Breaker Slam", zTag = "Scorch", xTag = "Focus", zMech = "P03", xMech = "P16", zCadence = "rush", xCadence = "slam" },
	{ id = "greatsword", category = "Sword", zName = "Heavy Sweep", xName = "Titan Guillotine", zTag = "Scorch", xTag = "Frost", zMech = "P15", xMech = "P16", zCadence = "sweep", xCadence = "guillotine" },
	{ id = "shadow_reaper_claws", category = "Claw", zName = "Umbral Rend", xName = "Shadow Rake", zTag = "Frost", xTag = "Scorch", zMech = "P12", xMech = "P02", zCadence = "ambush", xCadence = "rake" },
	{ id = "dragonsteel_astral_blade", category = "Sword", zName = "Astral Fang", xName = "Starlight Sever", zTag = "Storm", xTag = "Scorch", zMech = "P05", xMech = "P09", zCadence = "blink", xCadence = "sever" },
	{ id = "cutlass", category = "Sword", zName = "Boarding Slash", xName = "Sea Cleave", zTag = "Focus", xTag = "Storm", zMech = "P10", xMech = "P06", zCadence = "board", xCadence = "synergy" },
	{ id = "dual_katana", category = "Sword", zName = "Twin Fang", xName = "Cross Hurricane", zTag = "Storm", xTag = "Focus", zMech = "P06", xMech = "P08", zCadence = "twin", xCadence = "cyclone" },
	{ id = "iron_mace", category = "Sword", zName = "Crushing Blow", xName = "Iron Shockwave", zTag = "Scorch", xTag = "Focus", zMech = "P15", xMech = "P01", zCadence = "crush", xCadence = "ring" },
	{ id = "triple_katana", category = "Sword", zName = "Tri-Slash", xName = "Tempest Coil", zTag = "Storm", xTag = "Scorch", zMech = "P09", xMech = "P01", zCadence = "trislash", xCadence = "vortex" },
	{ id = "pipe", category = "Sword", zName = "Iron Swing", xName = "Steam Burst", zTag = "Scorch", xTag = "Frost", zMech = "P03", xMech = "P13", zCadence = "swing", xCadence = "vent" },
	{ id = "dual_headed_blade", category = "Sword", zName = "Twin Lance", xName = "Reaper Spin", zTag = "Focus", xTag = "Frost", zMech = "P14", xMech = "P09", zCadence = "lance", xCadence = "spin" },
	{ id = "soul_cane", category = "Sword", zName = "Frost Thrust", xName = "Glacial Waltzing", zTag = "Frost", xTag = "Focus", zMech = "P04", xMech = "P12", zCadence = "thrust", xCadence = "waltz" },
	{ id = "bisento", category = "Spear", zName = "Polearm Breaker", xName = "Earthsplitter", zTag = "Scorch", xTag = "Storm", zMech = "P15", xMech = "P01", zCadence = "breaker", xCadence = "quakeline" },
	{ id = "eclipse_katana", category = "Sword", zName = "Dusk Sever", xName = "Eclipse Nova", zTag = "Frost", xTag = "Scorch", zMech = "P04", xMech = "P16", zCadence = "iaido", xCadence = "nova" },
	{ id = "mythical_pagoda_triblade", category = "Sword", zName = "Pagoda Arc", xName = "Tri-Blade Judgement", zTag = "Storm", xTag = "Frost", zMech = "P05", xMech = "P16", zCadence = "arc", xCadence = "judgement" },
	{ id = "flintlock", category = "Gun", zName = "Lead Snap", xName = "Powder Blast", zTag = "Scorch", xTag = "Focus", zMech = "P06", xMech = "P11", zCadence = "snap", xCadence = "blast" },
	{ id = "musket", category = "Gun", zName = "Piercing Ball", xName = "Bayonet Lunge", zTag = "Focus", xTag = "Scorch", zMech = "P07", xMech = "P10", zCadence = "snipe", xCadence = "bayonet" },
	{ id = "harbor_revolver", category = "Gun", zName = "Quick Draw", xName = "Fan the Hammer", zTag = "Scorch", xTag = "Storm", zMech = "P11", xMech = "P03", zCadence = "quickdraw", xCadence = "fan" },
	{ id = "harbor_blunderbuss", category = "Gun", zName = "Buckshot Cone", xName = "Cannon Kick", zTag = "Scorch", xTag = "Frost", zMech = "P02", xMech = "P15", zCadence = "buckshot", xCadence = "recoil" },
	{ id = "astral_rifle", category = "Gun", zName = "Starlight Shot", xName = "Rail Beam", zTag = "Storm", xTag = "Focus", zMech = "P05", xMech = "P07", zCadence = "snipe", xCadence = "railbeam" },
	{ id = "starter_iron_cutlass", category = "Sword", zName = "Dockside Slash", xName = "Anchor Arc", zTag = "Focus", xTag = "Scorch", zMech = "P10", xMech = "P14", zCadence = "board", xCadence = "anchor" },
	{ id = "harbor_brass_katana", category = "Sword", zName = "Brass Draw", xName = "Gilded Flurry", zTag = "Focus", xTag = "Storm", zMech = "P11", xMech = "P06", zCadence = "iaido", xCadence = "flurry" },
	{ id = "foundry_steam_pipe", category = "Spear", zName = "Valve Jab", xName = "Boiler Vent", zTag = "Scorch", xTag = "Frost", zMech = "P03", xMech = "P02", zCadence = "jab", xCadence = "vent" },
	{ id = "high_port_officer_sabre", category = "Sword", zName = "Officer Parry-Step", xName = "Broadside Cut", zTag = "Focus", xTag = "Frost", zMech = "P11", xMech = "P09", zCadence = "parrystep", xCadence = "cleave" },
	{ id = "aegis_twin_halberd", category = "Spear", zName = "Halberd Sweep", xName = "Bastion Impale", zTag = "Frost", xTag = "Focus", zMech = "P13", xMech = "P10", zCadence = "sweep", xCadence = "impale" },
	{ id = "tempest_storm_trident", category = "Spear", zName = "Lightning Prong", xName = "Maelstrom Surge", zTag = "Storm", xTag = "Frost", zMech = "P14", xMech = "P01", zCadence = "prong", xCadence = "vortex" },
	{ id = "carmilla_crimson_rapier", category = "Sword", zName = "Needle Lunge", xName = "Crimson Waltz", zTag = "Frost", xTag = "Scorch", zMech = "P10", xMech = "P04", zCadence = "needle", xCadence = "waltz" },
	{ id = "ferryman_soul_scythe", category = "Spear", zName = "Soul Reap", xName = "Tide of Ash", zTag = "Frost", xTag = "Scorch", zMech = "P14", xMech = "P13", zCadence = "reap", xCadence = "ashwave" },
	{ id = "sky_pagoda_katana", category = "Sword", zName = "Cloud Cleave", xName = "Zenith Cyclone", zTag = "Storm", xTag = "Focus", zMech = "P08", xMech = "P09", zCadence = "vault", xCadence = "cyclone" },
	{ id = "starlight_astral_greatsword", category = "Sword", zName = "Comet Edge", xName = "Astral Crater", zTag = "Storm", xTag = "Scorch", zMech = "P08", xMech = "P16", zCadence = "comet", xCadence = "crater" },
	{ id = "harbor_gaslamp_flintlock", category = "Gun", zName = "Lamp-Flare Shot", xName = "Oil Ignition", zTag = "Scorch", xTag = "Storm", zMech = "P02", xMech = "P01", zCadence = "flare", xCadence = "oiltrap" },
	{ id = "foundry_rivet_carbine", category = "Gun", zName = "Rivet Burst", xName = "Pressure Slug", zTag = "Scorch", xTag = "Focus", zMech = "P03", xMech = "P15", zCadence = "burst", xCadence = "slug" },
	{ id = "alabaster_jezail_rifle", category = "Gun", zName = "Marksman Bolt", xName = "Piercing Volley", zTag = "Focus", xTag = "Frost", zMech = "P12", xMech = "P07", zCadence = "snipe", xCadence = "railbeam" },
	{ id = "cathedral_voltaic_coilgun", category = "Gun", zName = "Voltaic Arc", xName = "Overcharge Beam", zTag = "Storm", xTag = "Scorch", zMech = "P14", xMech = "P07", zCadence = "arcshot", xCadence = "overcharge" },
	{ id = "starlight_arquebus", category = "Gun", zName = "Starlight Lance", xName = "Celestial Volley", zTag = "Storm", xTag = "Frost", zMech = "P07", xMech = "P05", zCadence = "lancebeam", xCadence = "volley" },
}

local function buildZPhases(meta: WeaponMeta): { WeaponPhaseDef }
	local m = meta.zMech
	local tag = meta.zTag
	local c = meta.zCadence
	if meta.category == "Gun" then
		if c == "buckshot" then
			return {
				{ primitive = "windup", duration = 0.09 },
				{ primitive = "cone", mechPrimitive = m, duration = 0.14, range = 26, angleDeg = 66, dmgRatio = 0.90, statusTag = tag },
				{ primitive = "knockback", duration = 0.06, range = 20, impulse = 28 },
			}
		elseif c == "flare" then
			return {
				{ primitive = "windup", duration = 0.08 },
				{ primitive = "projectile", mechPrimitive = m, duration = 0.14, range = 92, radius = 6.0, speed = 205, dmgRatio = 0.70, statusTag = tag },
				{ primitive = "trap", mechPrimitive = m, duration = 2.6, range = 92, radius = 10.0, dmgRatio = 0.30, statusTag = tag },
			}
		elseif c == "quickdraw" then
			return {
				{ primitive = "windup", duration = 0.05 },
				{ primitive = "buff", mechPrimitive = m, duration = 0.35, buffStat = "counter_riposte" },
				{ primitive = "projectile", mechPrimitive = m, duration = 0.12, range = 88, radius = 4.2, speed = 240, dmgRatio = 0.95, statusTag = tag },
			}
		elseif c == "arcshot" or c == "lancebeam" then
			return {
				{ primitive = "windup", duration = 0.09 },
				{ primitive = "beam", mechPrimitive = m, duration = 0.16, range = 106, radius = 5.5, dmgRatio = 0.95, statusTag = tag },
				{ primitive = "tether", mechPrimitive = m, duration = 0.10, range = 26, radius = 8.0, dmgRatio = 0.15 },
			}
		elseif c == "burst" then
			return {
				{ primitive = "windup", duration = 0.07 },
				{ primitive = "projectile", mechPrimitive = m, duration = 0.12, range = 94, radius = 4.5, speed = 225, dmgRatio = 0.55, statusTag = tag },
				{ primitive = "detonate", mechPrimitive = m, duration = 0.10, range = 94, radius = 7.5, dmgRatio = 0.45, statusTag = tag },
			}
		else
			return {
				{ primitive = "windup", duration = 0.08 },
				{ primitive = "projectile", mechPrimitive = m, duration = 0.14, range = 102, radius = 4.5, speed = 230, dmgRatio = 0.90, statusTag = tag },
				{ primitive = "debuff", duration = 0.05, range = 102, radius = 5.0, debuffStat = "slow" },
			}
		end
	elseif c == "parrystep" then
		return {
			{ primitive = "windup", duration = 0.05 },
			{ primitive = "buff", mechPrimitive = m, duration = 0.45, buffStat = "directional_riposte" },
			{ primitive = "hitbox", mechPrimitive = m, duration = 0.12, range = 15, radius = 8.5, dmgRatio = 1.0, statusTag = tag },
		}
	elseif c == "ambush" or c == "blink" then
		return {
			{ primitive = "windup", duration = 0.07 },
			{ primitive = "dash", mechPrimitive = m, duration = 0.12, range = 24 },
			{ primitive = "cone", mechPrimitive = m, duration = 0.14, range = 15, angleDeg = 72, dmgRatio = 0.95, statusTag = tag },
		}
	elseif c == "reap" or c == "volley" or c == "prong" or c == "lance" then
		return {
			{ primitive = "windup", duration = 0.09 },
			{ primitive = "tether", mechPrimitive = m, duration = 0.14, range = 24, radius = 9.0, dmgRatio = 0.40, statusTag = tag },
			{ primitive = "hitbox", mechPrimitive = m, duration = 0.12, range = 16, radius = 9.5, dmgRatio = 0.65, statusTag = tag },
		}
	elseif c == "sweep" or c == "cleave" or c == "trislash" or c == "arc" then
		return {
			{ primitive = "windup", duration = 0.09 },
			{ primitive = "cone", mechPrimitive = m, duration = 0.16, range = 19, angleDeg = 75, dmgRatio = 1.0, statusTag = tag },
		}
	elseif c == "vault" or c == "comet" then
		return {
			{ primitive = "windup", duration = 0.08 },
			{ primitive = "dash", mechPrimitive = m, duration = 0.16, range = 26 },
			{ primitive = "aoeBurst", mechPrimitive = m, duration = 0.14, range = 14, radius = 12.0, dmgRatio = 0.95, statusTag = tag },
		}
	elseif c == "crush" or c == "breaker" or c == "rush" then
		return {
			{ primitive = "windup", duration = 0.10 },
			{ primitive = "dash", mechPrimitive = m, duration = 0.12, range = 16 },
			{ primitive = "hitbox", mechPrimitive = m, duration = 0.14, range = 14, radius = 10.5, dmgRatio = 0.85, statusTag = tag },
			{ primitive = "debuff", duration = 0.06, range = 14, radius = 10.5, debuffStat = "posture" },
		}
	else
		return {
			{ primitive = "windup", duration = 0.08 },
			{ primitive = "dash", mechPrimitive = m, duration = 0.12, range = 18 },
			{ primitive = "hitbox", mechPrimitive = m, duration = 0.12, range = 15, radius = 9.0, dmgRatio = 1.0, statusTag = tag },
		}
	end
end

local function buildXPhases(meta: WeaponMeta): { WeaponPhaseDef }
	local m = meta.xMech
	local tag = meta.xTag
	local c = meta.xCadence
	if c == "railbeam" or c == "overcharge" then
		return {
			{ primitive = "windup", duration = 0.14 },
			{ primitive = "beam", mechPrimitive = m, duration = 0.22, range = 125, radius = 7.0, dmgRatio = 1.15, statusTag = tag },
			{ primitive = "knockback", duration = 0.08, range = 28, impulse = 38 },
		}
	elseif c == "oiltrap" or c == "vortex" or c == "ring" or c == "quakeline" then
		return {
			{ primitive = "windup", duration = 0.14 },
			{ primitive = "trap", mechPrimitive = m, duration = 3.2, range = 24, radius = 16.5, dmgRatio = 0.72, statusTag = tag },
			{ primitive = "detonate", mechPrimitive = m, duration = 0.14, range = 24, radius = 16.5, dmgRatio = 0.48, statusTag = tag },
		}
	elseif c == "waltz" or c == "riposte" or c == "synergy" then
		return {
			{ primitive = "windup", duration = 0.10 },
			{ primitive = "buff", mechPrimitive = m, duration = 0.55, buffStat = "counter_riposte" },
			{ primitive = "cone", mechPrimitive = m, duration = 0.16, range = 18, angleDeg = 82, dmgRatio = 0.85, statusTag = tag },
			{ primitive = "detonate", mechPrimitive = m, duration = 0.10, range = 18, radius = 12.0, dmgRatio = 0.35, statusTag = tag },
		}
	elseif c == "ashwave" or c == "vent" then
		return {
			{ primitive = "windup", duration = 0.12 },
			{ primitive = "buff", mechPrimitive = m, duration = 2.5, buffStat = "ash_shield" },
			{ primitive = "aoeBurst", mechPrimitive = m, duration = 0.18, range = 16, radius = 16.0, dmgRatio = 1.05, statusTag = tag },
		}
	elseif c == "guillotine" or c == "clash" or c == "nova" or c == "judgement" or c == "crater" or c == "slam" then
		return {
			{ primitive = "windup", duration = 0.18 },
			{ primitive = "aoeBurst", mechPrimitive = m, duration = 0.20, range = 20, radius = 17.5, dmgRatio = 0.85, statusTag = tag },
			{ primitive = "detonate", mechPrimitive = m, duration = 0.12, range = 20, radius = 15.0, dmgRatio = 0.35, statusTag = tag },
			{ primitive = "knockback", duration = 0.08, range = 18, impulse = 50 },
		}
	elseif c == "bayonet" or c == "impale" or c == "anchor" then
		return {
			{ primitive = "windup", duration = 0.12 },
			{ primitive = "dash", mechPrimitive = m, duration = 0.15, range = 24 },
			{ primitive = "tether", mechPrimitive = m, duration = 0.14, range = 20, radius = 9.0, dmgRatio = 0.45, statusTag = tag },
			{ primitive = "hitbox", mechPrimitive = m, duration = 0.12, range = 14, radius = 10.0, dmgRatio = 0.70, statusTag = tag },
		}
	elseif c == "vault" or c == "cyclone" or c == "spin" or c == "rake" then
		return {
			{ primitive = "windup", duration = 0.12 },
			{ primitive = "dash", mechPrimitive = m, duration = 0.16, range = 22 },
			{ primitive = "cone", mechPrimitive = m, duration = 0.16, range = 20, angleDeg = 88, dmgRatio = 0.78, statusTag = tag },
			{ primitive = "aoeBurst", mechPrimitive = m, duration = 0.14, range = 16, radius = 14.0, dmgRatio = 0.42, statusTag = tag },
		}
	elseif c == "fan" or c == "slug" or c == "volley" or c == "blast" or c == "recoil" then
		return {
			{ primitive = "windup", duration = 0.12 },
			{ primitive = "projectile", mechPrimitive = m, duration = 0.16, range = 104, radius = 6.0, speed = 220, dmgRatio = 0.80, statusTag = tag },
			{ primitive = "detonate", mechPrimitive = m, duration = 0.12, range = 104, radius = 11.0, dmgRatio = 0.40, statusTag = tag },
			{ primitive = "knockback", duration = 0.08, range = 22, impulse = 36 },
		}
	else
		return {
			{ primitive = "windup", duration = 0.14 },
			{ primitive = "cone", mechPrimitive = m, duration = 0.16, range = 19, angleDeg = 75, dmgRatio = 0.80, statusTag = tag },
			{ primitive = "detonate", mechPrimitive = m, duration = 0.12, range = 18, radius = 13.0, dmgRatio = 0.45, statusTag = tag },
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
		statusTag = meta.zTag,
		mechPrimitive = meta.zMech,
		phases = buildZPhases(meta),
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
		statusTag = meta.xTag,
		mechPrimitive = meta.xMech,
		phases = buildXPhases(meta),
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
