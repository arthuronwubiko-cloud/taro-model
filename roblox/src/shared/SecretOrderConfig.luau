--!strict
-- Secret Orders (Crews) & Aura Bounty Contracts Configuration (Checkpoint 5A/5B)
-- Pure leaf module: 0 requires, all RGB <= 217.

export type HeraldryColorDef = {
	id: string,
	name: string,
	color: Color3,
}

export type DummyModeId = "Unarmored" | "BossArmor" | "Blocking"

export type DummyModeDef = {
	id: DummyModeId,
	label: string,
	damageReduction: number,
	postureMax: number,
	desc: string,
}

local SecretOrderConfig = {}

SecretOrderConfig.CREATION_FEE_VERITS = 5000
SecretOrderConfig.MAX_MEMBERS = 30
SecretOrderConfig.MIN_NAME_LEN = 3
SecretOrderConfig.MAX_NAME_LEN = 24

-- 15-minute PvP Mercy Shield (900s) + 10% Aura Bounty Contract bonus
SecretOrderConfig.PVP_MERCY_SHIELD_SEC = 900
SecretOrderConfig.BOUNTY_AURA_BONUS_PCT = 0.10
SecretOrderConfig.BOUNTY_BASE_VERITS = 1800
SecretOrderConfig.BOUNTY_COOLDOWN_SEC = 120

SecretOrderConfig.HERALDRY_COLORS = {
	{ id = "tarot_gold", name = "Tarot Gold", color = Color3.fromRGB(208, 176, 82) },
	{ id = "crimson_moon", name = "Crimson Moon", color = Color3.fromRGB(186, 52, 68) },
	{ id = "evernight_violet", name = "Evernight Violet", color = Color3.fromRGB(124, 78, 178) },
	{ id = "storm_azure", name = "Storm Azure", color = Color3.fromRGB(64, 152, 206) },
	{ id = "emerald_verdant", name = "Verdant Seal", color = Color3.fromRGB(62, 172, 112) },
	{ id = "obsidian_iron", name = "Obsidian Iron", color = Color3.fromRGB(54, 58, 68) },
	{ id = "alabaster_fog", name = "Gray Fog Alabaster", color = Color3.fromRGB(196, 192, 184) },
	{ id = "copper_foundry", name = "Foundry Copper", color = Color3.fromRGB(188, 112, 58) },
} :: { HeraldryColorDef }

SecretOrderConfig.HERALDRY_BY_ID = {} :: { [string]: HeraldryColorDef }
for _, h in ipairs(SecretOrderConfig.HERALDRY_COLORS) do
	SecretOrderConfig.HERALDRY_BY_ID[h.id] = h
end

SecretOrderConfig.DUMMY_MODES = {
	Unarmored = {
		id = "Unarmored",
		label = "0% DR (Raw DPS)",
		damageReduction = 0,
		postureMax = 0,
		desc = "Standard unarmored humanoid target for raw combo & Tri-Tag Resonance testing.",
	},
	BossArmor = {
		id = "BossArmor",
		label = "30% Boss Armor",
		damageReduction = 0.30,
		postureMax = 0,
		desc = "Simulates Apex Boss mitigation to benchmark penetration and Buso Haki.",
	},
	Blocking = {
		id = "Blocking",
		label = "Blocking Posture",
		damageReduction = 0.70,
		postureMax = 100,
		desc = "Holds guard with 100 Posture to test guard-break and Power Bomb posture chip.",
	},
} :: { [string]: DummyModeDef }

SecretOrderConfig.DUMMY_MODE_ORDER = { "Unarmored", "BossArmor", "Blocking" } :: { DummyModeId }

function SecretOrderConfig.getHeraldry(id: string?): HeraldryColorDef
	if typeof(id) == "string" and SecretOrderConfig.HERALDRY_BY_ID[id] then
		return SecretOrderConfig.HERALDRY_BY_ID[id]
	end
	return SecretOrderConfig.HERALDRY_COLORS[1]
end

function SecretOrderConfig.sanitizeOrderName(raw: any): string?
	if typeof(raw) ~= "string" then
		return nil
	end
	local trimmed = string.gsub(raw, "^%s*(.-)%s*$", "%1")
	trimmed = string.gsub(trimmed, "[^%w%s%-']", "")
	if #trimmed < SecretOrderConfig.MIN_NAME_LEN then
		return nil
	end
	if #trimmed > SecretOrderConfig.MAX_NAME_LEN then
		trimmed = string.sub(trimmed, 1, SecretOrderConfig.MAX_NAME_LEN)
	end
	return trimmed
end

function SecretOrderConfig.nextDummyMode(cur: string?): DummyModeId
	local idx = 1
	for i, id in ipairs(SecretOrderConfig.DUMMY_MODE_ORDER) do
		if id == cur then
			idx = i
			break
		end
	end
	return SecretOrderConfig.DUMMY_MODE_ORDER[(idx % #SecretOrderConfig.DUMMY_MODE_ORDER) + 1]
end

return SecretOrderConfig
