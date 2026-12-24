--!strict
-- 45-Node Astral Constellation Skill Tree (5 Pillars x 9 Nodes)
-- Authentic DAG structure ported to Luau from Legends of the Taros

export type SkillNode = {
	id: string,
	branch: string,
	tier: number,
	name: string,
	cost: number,
	requires: { string },
	keystone: boolean,
	desc: string,
}

export type SkillBonuses = {
	meleeMult: number,
	heavyFinisherMult: number,
	arcaneMult: number,
	maxHpBonus: number,
	maxSpiritBonus: number,
	parryWindowBonus: number,
	parryReflectMult: number,
	dodgeStaminaMult: number,
	dodgeCounterBonus: number,
	dodgeHeals: boolean,
	moveSpeedMult: number,
	auraDamageBonus: number,
	damageReduction: number,
	cooldownMult: number,
	siphonSpiritOnHit: number,
	heavyShockwave: boolean,
	parryResetsCooldowns: boolean,
	goldMult: number,
}

local SkillTree = {}

SkillTree.BRANCH_ORDER = { "combat", "grapple", "waypoint", "arcane", "aura" }

SkillTree.BRANCH_TITLES = {
	combat = "I. Vanguard & Brawler",
	grapple = "II. Grapple & Acrobatics",
	waypoint = "III. Waypoint & Astral Mobility",
	arcane = "IV. Arcane Pathway & Spell-Weaving",
	aura = "V. Aura (Haki), Bloodline & Survival",
}

SkillTree.LEAF_REFUND_GOLD = 15
SkillTree.FULL_RESPEC_GOLD = 50
SkillTree.STARTING_SKILL_POINTS = 3

local RAW_NODES: { [string]: { branch: string, tier: number, name: string, cost: number, requires: { string }, keystone: boolean, desc: string } } = {
	-- === BRANCH 1: VANGUARD & BRAWLER (9) ===
	c_root        = { branch = "combat", tier = 1, name = "Combat Stance",        cost = 1, requires = {},                         keystone = false, desc = "Unlocks [Z] Special mastery & +10% melee damage." },
	c_heavy       = { branch = "combat", tier = 2, name = "Crushing Cleave",      cost = 1, requires = { "c_root" },             keystone = false, desc = "+25% 3rd-Hit Heavy Finisher damage." },
	c_brawler     = { branch = "combat", tier = 2, name = "Claw & Fist Tempo",    cost = 1, requires = { "c_root" },             keystone = false, desc = "-18% melee combo cooldown." },
	c_breaker     = { branch = "combat", tier = 3, name = "Shield Shatterer",     cost = 1, requires = { "c_heavy" },            keystone = false, desc = "Enhances [X] Impact Surge & +45% Guard Break." },
	c_slam        = { branch = "combat", tier = 3, name = "Seismic Finisher",     cost = 1, requires = { "c_heavy" },            keystone = false, desc = "Enhances [C] Ground Slam AoE (+35% radius & knockback)." },
	c_parry       = { branch = "combat", tier = 3, name = "Iron Reflexes",        cost = 1, requires = { "c_brawler" },          keystone = false, desc = "Widens Critical Parry [F] window & +35% reflected damage." },
	c_dodge       = { branch = "combat", tier = 3, name = "Phantom Footwork",     cost = 1, requires = { "c_brawler" },          keystone = false, desc = "Dodge [Q] grants +50% next-hit counter damage." },
	c_key_titan   = { branch = "combat", tier = 4, name = "KEYSTONE: Juggernaut", cost = 2, requires = { "c_breaker", "c_slam" }, keystone = true,  desc = "Every 3rd combo hit unleashes an AoE shockwave (+40% DMG)." },
	c_key_duelist = { branch = "combat", tier = 4, name = "KEYSTONE: Blademaster",cost = 2, requires = { "c_parry", "c_dodge" },  keystone = true,  desc = "Parries reset [Z]/[X]/[C] cooldowns & boost crit +30%." },

	-- === BRANCH 2: GRAPPLE & ACROBATICS (9) ===
	g_root        = { branch = "grapple", tier = 1, name = "Tether Mastery",      cost = 1, requires = {},                         keystone = false, desc = "+10% agility & enhanced aerial control." },
	g_zip         = { branch = "grapple", tier = 2, name = "Kinetic Zip-Slam",    cost = 1, requires = { "g_root" },             keystone = false, desc = "+15% aerial & plunge attack power." },
	g_glide       = { branch = "grapple", tier = 2, name = "Thermal Aim-Glide",   cost = 1, requires = { "g_root" },             keystone = false, desc = "+12% sprint & movement speed." },
	g_cyclone     = { branch = "grapple", tier = 3, name = "Tether Cyclone",      cost = 1, requires = { "g_zip" },              keystone = false, desc = "Pulls nearby foes inward on [C] bursts." },
	g_snare       = { branch = "grapple", tier = 3, name = "Viper Hook-Break",    cost = 1, requires = { "g_zip" },              keystone = false, desc = "+20% stagger power against bosses." },
	g_reach       = { branch = "grapple", tier = 3, name = "Skyline Long-Line",   cost = 1, requires = { "g_glide" },            keystone = false, desc = "+15% jump power & mobility reach." },
	g_wall        = { branch = "grapple", tier = 3, name = "Shadow Acrobat",      cost = 1, requires = { "g_glide" },            keystone = false, desc = "-30% Dodge Roll [Q] stamina cost." },
	g_key_reaper  = { branch = "grapple", tier = 4, name = "KEYSTONE: Sky Reaper",cost = 2, requires = { "g_cyclone", "g_snare" },keystone = true,  desc = "+25% global melee & skill damage." },
	g_key_wind    = { branch = "grapple", tier = 4, name = "KEYSTONE: Gale King", cost = 2, requires = { "g_reach", "g_wall" },   keystone = true,  desc = "+25% global movement speed." },

	-- === BRANCH 3: WAYPOINT & ASTRAL MOBILITY (9) ===
	w_root        = { branch = "waypoint", tier = 1, name = "Waygate Attunement", cost = 1, requires = {},                         keystone = false, desc = "+20% Gold from defeating enemies & bosses." },
	w_blink       = { branch = "waypoint", tier = 2, name = "Astral Blink Art",   cost = 1, requires = { "w_root" },             keystone = false, desc = "Extends Dodge Roll dash burst distance." },
	w_anchor      = { branch = "waypoint", tier = 2, name = "Anchor Architect",   cost = 1, requires = { "w_root" },             keystone = false, desc = "+15% faster Stamina regeneration." },
	w_blink_cd    = { branch = "waypoint", tier = 3, name = "Phase Stride",       cost = 1, requires = { "w_blink" },            keystone = false, desc = "-15% global skill cooldowns." },
	w_blink_dmg   = { branch = "waypoint", tier = 3, name = "Rift Ambush",        cost = 1, requires = { "w_blink" },            keystone = false, desc = "+20% counter-attack bonus after Dodge [Q]." },
	w_compass     = { branch = "waypoint", tier = 3, name = "Compass Cartography",cost = 1, requires = { "w_anchor" },           keystone = false, desc = "+10% movement speed across Dawnlight Plaza." },
	w_recall      = { branch = "waypoint", tier = 3, name = "Quick Recall",       cost = 1, requires = { "w_anchor" },           keystone = false, desc = "+20 Max HP & faster out-of-combat recovery." },
	w_key_void    = { branch = "waypoint", tier = 4, name = "KEYSTONE: Rift Lord",cost = 2, requires = { "w_blink_cd", "w_blink_dmg" }, keystone = true, desc = "Skills deal +30% damage & restore Stamina." },
	w_key_omni    = { branch = "waypoint", tier = 4, name = "KEYSTONE: Omnipresent",cost = 2,requires = { "w_compass", "w_recall" },    keystone = true, desc = "+50% Gold rewards & +30 Max HP." },

	-- === BRANCH 4: ARCANE PATHWAY & SPELL-WEAVING (9) ===
	p_root        = { branch = "arcane", tier = 1, name = "Spirit Conduit",       cost = 1, requires = {},                         keystone = false, desc = "+25 Max Spirituality & empowers [Z] Pathway Bolt." },
	p_distort     = { branch = "arcane", tier = 2, name = "Arcane Distortion",    cost = 1, requires = { "p_root" },             keystone = false, desc = "+25% [X] Pathway Distortion AoE damage." },
	p_weave       = { branch = "arcane", tier = 2, name = "Spell-Weaver's Flow",  cost = 1, requires = { "p_root" },             keystone = false, desc = "+20% all Arcane skill damage." },
	p_domain      = { branch = "arcane", tier = 3, name = "Domain Expansion",     cost = 1, requires = { "p_distort" },          keystone = false, desc = "+35% [C] Pathway Domain Burst radius & damage." },
	p_overload    = { branch = "arcane", tier = 3, name = "Astral Overload",      cost = 1, requires = { "p_distort" },          keystone = false, desc = "-20% cooldown on [Z]/[X]/[C] Pathway Skills." },
	p_siphon      = { branch = "arcane", tier = 3, name = "Spirit Siphon",        cost = 1, requires = { "p_weave" },            keystone = false, desc = "Melee hits restore +8 Spirituality." },
	p_alchemy     = { branch = "arcane", tier = 3, name = "Ritual Savant",        cost = 1, requires = { "p_weave" },            keystone = false, desc = "+25 Max Spirituality." },
	p_key_cataclysm={ branch = "arcane", tier = 4, name = "KEYSTONE: Cataclysm",  cost = 2, requires = { "p_domain", "p_overload" }, keystone = true, desc = "[C] Domain Burst deals +60% damage." },
	p_key_archon  = { branch = "arcane", tier = 4, name = "KEYSTONE: Archon",     cost = 2, requires = { "p_siphon", "p_alchemy" },  keystone = true, desc = "+25% all Melee & Arcane damage." },

	-- === BRANCH 5: AURA (HAKI), BLOODLINE & SURVIVAL (9) ===
	a_root        = { branch = "aura", tier = 1, name = "Awakened Will",          cost = 1, requires = {},                         keystone = false, desc = "+10% Armament Aura [H] power." },
	a_arm_power   = { branch = "aura", tier = 2, name = "Obsidian Hardening",     cost = 1, requires = { "a_root" },             keystone = false, desc = "+15% Armament Aura [H] damage & +10% DR." },
	a_obs_sense   = { branch = "aura", tier = 2, name = "Sixth Sense",            cost = 1, requires = { "a_root" },             keystone = false, desc = "Wider Parry & Dodge windows." },
	a_arm_break   = { branch = "aura", tier = 3, name = "Conqueror's Impact",     cost = 1, requires = { "a_arm_power" },        keystone = false, desc = "Armament-coated strikes deal +20% bonus damage." },
	a_armor_mast  = { branch = "aura", tier = 3, name = "Forged Bastion",         cost = 1, requires = { "a_arm_power" },        keystone = false, desc = "+10% Damage Reduction & +40 Max HP." },
	a_blood_cd    = { branch = "aura", tier = 3, name = "Ancient Bloodline",      cost = 1, requires = { "a_obs_sense" },        keystone = false, desc = "+20 Max HP & +15 Max Spirituality." },
	a_diplomat    = { branch = "aura", tier = 3, name = "Silver-Tongue Envoy",    cost = 1, requires = { "a_obs_sense" },        keystone = false, desc = "+25% bonus Gold from enemies & bosses." },
	a_key_sovereign={ branch = "aura", tier = 4, name = "KEYSTONE: Aura Sovereign",cost = 2,requires = { "a_arm_break", "a_armor_mast" }, keystone = true, desc = "Armament Aura grants +25% bonus damage & +10% DR." },
	a_key_sage    = { branch = "aura", tier = 4, name = "KEYSTONE: Instinct Sage",cost = 2, requires = { "a_blood_cd", "a_diplomat" },    keystone = true, desc = "Dodging [Q] heals 10% Max HP." },
}

local NODES: { [string]: SkillNode } = {}
for id, data in pairs(RAW_NODES) do
	NODES[id] = {
		id = id,
		branch = data.branch,
		tier = data.tier,
		name = data.name,
		cost = data.cost,
		requires = data.requires,
		keystone = data.keystone,
		desc = data.desc,
	}
end
SkillTree.NODES = NODES

function SkillTree.getNodesByBranch(branchId: string): { SkillNode }
	local list: { SkillNode } = {}
	for _, node in pairs(NODES) do
		if node.branch == branchId then
			table.insert(list, node)
		end
	end
	table.sort(list, function(a, b)
		if a.tier ~= b.tier then
			return a.tier < b.tier
		end
		return a.id < b.id
	end)
	return list
end

function SkillTree.canUnlock(nodeId: string, unlocked: { [string]: boolean }, skillPoints: number): (boolean, string)
	local node = NODES[nodeId]
	if not node then
		return false, "Unknown skill node."
	end
	if unlocked[nodeId] then
		return false, "Already unlocked."
	end
	for _, reqId in ipairs(node.requires) do
		if not unlocked[reqId] then
			local reqNode = NODES[reqId]
			return false, "Requires [" .. (reqNode and reqNode.name or reqId) .. "] first."
		end
	end
	if skillPoints < node.cost then
		return false, string.format("Need %d Skill Point(s) (have %d).", node.cost, skillPoints)
	end
	return true, "Ready to unlock."
end

function SkillTree.canRefundLeaf(nodeId: string, unlocked: { [string]: boolean }): (boolean, string)
	if not unlocked[nodeId] then
		return false, "Node is not unlocked."
	end
	for otherId, isUnlocked in pairs(unlocked) do
		if isUnlocked and otherId ~= nodeId then
			local other = NODES[otherId]
			if other then
				for _, reqId in ipairs(other.requires) do
					if reqId == nodeId then
						return false, "Required by [" .. other.name .. "]."
					end
				end
			end
		end
	end
	return true, "Can refund."
end

function SkillTree.computeBonuses(unlocked: { [string]: boolean }): SkillBonuses
	local b: SkillBonuses = {
		meleeMult = 1.0,
		heavyFinisherMult = 1.0,
		arcaneMult = 1.0,
		maxHpBonus = 0,
		maxSpiritBonus = 0,
		parryWindowBonus = 0,
		parryReflectMult = 1.0,
		dodgeStaminaMult = 1.0,
		dodgeCounterBonus = 0,
		dodgeHeals = false,
		moveSpeedMult = 1.0,
		auraDamageBonus = 0,
		damageReduction = 0,
		cooldownMult = 1.0,
		siphonSpiritOnHit = 0,
		heavyShockwave = false,
		parryResetsCooldowns = false,
		goldMult = 1.0,
	}

	if unlocked["c_root"] then b.meleeMult += 0.10 end
	if unlocked["c_heavy"] then b.heavyFinisherMult += 0.25 end
	if unlocked["c_brawler"] then b.cooldownMult *= 0.85 end
	if unlocked["c_parry"] then
		b.parryWindowBonus += 0.12
		b.parryReflectMult += 0.35
	end
	if unlocked["c_dodge"] then b.dodgeCounterBonus += 0.50 end
	if unlocked["c_key_titan"] then
		b.heavyShockwave = true
		b.heavyFinisherMult += 0.40
	end
	if unlocked["c_key_duelist"] then b.parryResetsCooldowns = true end

	if unlocked["g_glide"] then b.moveSpeedMult += 0.12 end
	if unlocked["g_wall"] then b.dodgeStaminaMult *= 0.70 end
	if unlocked["g_key_reaper"] then
		b.meleeMult += 0.25
		b.arcaneMult += 0.25
	end
	if unlocked["g_key_wind"] then b.moveSpeedMult += 0.25 end

	if unlocked["w_root"] then b.goldMult += 0.20 end
	if unlocked["w_blink_cd"] then b.cooldownMult *= 0.85 end
	if unlocked["w_blink_dmg"] then b.dodgeCounterBonus += 0.20 end
	if unlocked["w_compass"] then b.moveSpeedMult += 0.10 end
	if unlocked["w_recall"] then b.maxHpBonus += 20 end
	if unlocked["w_key_void"] then b.arcaneMult += 0.30 end
	if unlocked["w_key_omni"] then
		b.goldMult += 0.50
		b.maxHpBonus += 30
	end

	if unlocked["p_root"] then b.maxSpiritBonus += 25 end
	if unlocked["p_distort"] then b.arcaneMult += 0.25 end
	if unlocked["p_weave"] then b.arcaneMult += 0.20 end
	if unlocked["p_domain"] then b.arcaneMult += 0.35 end
	if unlocked["p_overload"] then b.cooldownMult *= 0.80 end
	if unlocked["p_siphon"] then b.siphonSpiritOnHit += 8 end
	if unlocked["p_alchemy"] then b.maxSpiritBonus += 25 end
	if unlocked["p_key_cataclysm"] then b.arcaneMult += 0.60 end
	if unlocked["p_key_archon"] then
		b.meleeMult += 0.25
		b.arcaneMult += 0.25
	end

	if unlocked["a_root"] then b.auraDamageBonus += 0.10 end
	if unlocked["a_arm_power"] then
		b.auraDamageBonus += 0.15
		b.damageReduction += 0.10
	end
	if unlocked["a_obs_sense"] then b.parryWindowBonus += 0.08 end
	if unlocked["a_arm_break"] then b.auraDamageBonus += 0.20 end
	if unlocked["a_armor_mast"] then
		b.damageReduction += 0.10
		b.maxHpBonus += 40
	end
	if unlocked["a_blood_cd"] then
		b.maxHpBonus += 20
		b.maxSpiritBonus += 15
	end
	if unlocked["a_diplomat"] then b.goldMult += 0.25 end
	if unlocked["a_key_sovereign"] then
		b.auraDamageBonus += 0.25
		b.damageReduction += 0.10
	end
	if unlocked["a_key_sage"] then b.dodgeHeals = true end

	b.damageReduction = math.min(b.damageReduction, 0.55)
	return b
end

return SkillTree
